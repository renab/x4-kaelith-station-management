"""Offline tests for shipyard manifest decisions and native order sequencing."""
from pathlib import Path
from xml.etree import ElementTree as ET
from types import SimpleNamespace as Obj

doc = ET.parse(Path(__file__).resolve().parents[1] / 'kaelith_stations/md/kaelith_stations.xml')
pack = doc.find(".//library[@name='PackYard']/actions")
dispatch = doc.find(".//cue[@name='Dispatch']/actions")
assert dispatch.find(".//include_actions[@ref='PackYard']") is not None
assert pack.find('sort_list').get('sortbyvalue') == 'loop.element.$score'
assert pack.find('sort_list').get('sortdescending') == 'false'
anchor = pack.find("do_for_each[@name='$anchor']")
inner = anchor.find("do_for_each[@name='$q']")
assert inner.find("set_value[@name='$units']").get('exact') == '[$q.$amount, (($hold - $load) / $item.volume)i].min'
assert inner.find("set_value[@name='$load']").get('exact') == '$units * $item.volume'
assert inner.find("set_value[@name='$load']").get('operation') == 'add'
assert anchor.find("set_value[@name='$hold']").get('exact') == '$t.cargo.{$anchor.$need.$ware}.free * $anchor.$need.$ware.volume'


def condition(node, action):
    """Evaluate the actual MD guards after replacing engine-only field syntax."""
    expr = next(n.get('value') for n in node.findall('do_if') if n.find(action) is not None)
    for src, dest in [('$q.$sale.seller', 'q.seller'), ('$q.$need.', 'q.'), ('$item.', 'q.'),
                      ('5min', '300'), ('player.age', 'now'), (' ge ', ' >= '), (' le ', ' <= '),
                      (' lt ', ' < '), ('(if $large then 2 else 4)', '(2 if large else 4)')]:
        expr = expr.replace(src, dest)
    rule = compile(expr.replace('$', ''), 'PackYard', 'eval')
    return lambda **facts: eval(rule, {'__builtins__': {}}, facts)


skip = condition(inner, 'continue')
urgent = condition(inner, "set_value[@name='$urgent']")
aged = condition(inner, "set_value[@name='$aged']")
full = condition(inner, 'break')
enough = condition(anchor, 'break')
release = condition(anchor, "append_to_list[@name='$later']")
fallback = condition(anchor.find("do_if[@value='$urgent or $aged']"), 'break')


def quote(units, volume=1, seller='a', tag='container', score=0, required=0, projected=0):
    return Obj(amount=units, volume=volume, seller=seller, transporttag=tag,
               score=score, required=required, projected=projected, since=0)


def manifest(quotes, capacity=1000, large=True, now=0, retry=False):
    quotes = sorted(quotes, key=lambda q: q.score)
    for first in quotes:
        hold = capacity // first.volume * first.volume
        load, lines, critical, expired = 0, [], False, False
        for q in quotes:
            if skip(q=q, origin=first.seller, tag=first.transporttag):
                continue
            units = min(q.amount, (hold - load) // q.volume)
            if units <= 0:
                continue
            lines.append(units)
            load += units * q.volume
            critical |= urgent(q=q)
            expired |= aged(q=q, now=now)
            if full(load=load, hold=hold):
                break
        assert load <= capacity
        if not lines:
            continue
        if enough(load=load, hold=hold, large=large):
            return lines
        if release(urgent=critical, aged=expired):
            return lines if fallback(large=large, retry=retry) else []
    return []


assert manifest([quote(200), quote(300)]) == [200, 300]
assert manifest([quote(200), quote(300, seller='b')]) == []
assert manifest([quote(200), quote(300, tag='solid')]) == []
assert manifest([quote(199), quote(555, seller='b')]) == [555]
assert manifest([quote(1000), quote(300, 2, score=-2)]) == [300, 400]
assert manifest([quote(899), quote(60, 3), quote(1)]) == [899, 33]
assert manifest([quote(900), quote(100)]) == [900]
assert manifest([quote(499)], now=299, retry=True) == []
assert manifest([quote(499)], now=300, retry=True) == [499]
assert manifest([quote(250)], large=False) == [250]
assert manifest([quote(249)], large=False) == []
small = [quote(1, required=10, projected=9)]
assert manifest(small) == [] and manifest(small, large=False) == [1]
assert manifest(small, retry=True) == [1]
assert manifest([quote(1, required=10, projected=10)], retry=True) == []

# X4 prepends immediate orders. All successful pickups must run before
# any unload, including when one reservation fails halfway through.
loops = dispatch.findall(".//do_for_each[@name='$part']")
reserve, pickup = [loop for loop in loops if loop.get('in') in ('$manifest', '$reservedLines')]
assert reserve.get('in') == '$manifest' and pickup.get('reverse') == 'true'
assert reserve.find(".//create_trade_order[@name='$delivery']").get('immediate') == 'true'
assert pickup.find(".//create_trade_order[@name='$pickup']").get('immediate') == 'true'
assert pickup.find(".//cancel_order[@order='$delivery']") is not None
assert pickup.find(".//do_if[@value='$chosen.$yard and $pickup']/set_value[@name='$allowances.{$sourceKey}']") is not None
assert not pack.findall('.//create_trade_order')
for failed in (None, 'a', 'b', 'c'):
    queue = []
    for key in 'abc':
        queue.insert(0, ('unload', key))
    for key in 'cba':
        if key == failed:
            queue.remove(('unload', key))
        else:
            queue.insert(0, ('load', key))
    expected = [k for k in 'abc' if k != failed]
    assert queue == [('load', k) for k in expected] + [('unload', k) for k in reversed(expected)]
print('PASS consolidated freight, storage, urgency, size, timeout, pickup failure and order sequence')
