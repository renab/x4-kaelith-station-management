"""Validate SWI merge and optionally inspect active pickup orders in a save, read-only."""
from pathlib import Path
import gzip
import re
import sys
import tempfile
from lxml import etree as ET

mod = Path('kaelith_stations')
game = Path(sys.argv[1])
swi = game / 'extensions/starwarsmod_m1'
scripts = ['fight.attack.object.station', 'order.trade.routine', 'trade.find.commander']
names = ['aiscripts/' + n + '.xml' for n in scripts]


def extract(folder, files):
    result = {}
    for cat in sorted(folder.glob('*.cat')):
        if 'sig' in cat.name:
            continue
        offset = 0
        with cat.with_suffix('.dat').open('rb') as stream:
            for line in cat.read_text(encoding='utf-8-sig').splitlines():
                name, size, *_ = line.rsplit(' ', 3)
                if files(name):
                    stream.seek(offset)
                    result[name] = stream.read(int(size))
                offset += int(size)
    return result


def merge(doc, diff):
    for op in diff:
        if not isinstance(op.tag, str):
            continue
        assert op.tag == 'add'
        nodes = doc.xpath(op.get('sel'))
        assert len(nodes) == 1, op.get('sel')
        node = nodes[0]
        for child in list(op):
            if op.get('pos') == 'before':
                node.addprevious(child)
            elif op.get('pos') == 'after':
                node.addnext(child)
                node = child
            else:
                node.append(child)


base = extract(game, lambda n: n in names or n.endswith('.xsd'))
patches = extract(swi, lambda n: n in names)
with tempfile.TemporaryDirectory() as tmp:
    for name, data in base.items():
        if name.endswith('.xsd'):
            path = Path(tmp, name)
            path.parent.mkdir(exist_ok=True, parents=True)
            path.write_bytes(data)
    ai = ET.XMLSchema(ET.parse(str(Path(tmp, 'aiscripts/aiscripts.xsd'))))
    md = ET.XMLSchema(ET.parse(str(Path(tmp, 'md/md.xsd'))))
    diff_schema = ET.XMLSchema(ET.parse(str(Path(tmp, 'libraries/diff.xsd'))))
    recovery = ET.parse(str(mod / 'md/ksm_pickup_recovery.xml'))
    md.assertValid(recovery)
    # Compare against the installed baseline. Some game scripts have
    # existing schema errors unrelated to the inserts (e.g. find_module).
    def errors(tree):
        ai.validate(tree)
        return [(e.path, e.message) for e in ai.error_log]

    for name in names:
        doc = ET.ElementTree(ET.fromstring(base[name]))
        if name in patches:
            merge(doc, ET.fromstring(patches[name]))
        original = errors(doc)
        patch = ET.parse(str(mod / name))
        diff_schema.assertValid(patch)
        merge(doc, patch.getroot())
        assert errors(doc) == original, list(ai.error_log)
        print(name, 'unchanged baseline diagnostics:', len(original))
        if name == names[2]:
            guards = doc.xpath("//do_for_each[@name='$ksmCandidate']")
            assert len(guards) == 3
            for guard in guards:
                assert guard.get('reverse') == 'true'
                assert 'this.ship.order == this.ship.defaultorder' in guard.getparent().get('value')
                assert '.isplayerowned' in guard[0].get('value')
                assert guard[0][0].get('name') == guard.get('in') + '.{loop.index}'
        elif name == names[1]:
            sort = doc.xpath("//sort_collectables_by_value[@collectables='$Drops']")[0]
            guard = sort.getparent().getprevious()
            assert 'this.ship.isplayerowned' in guard.get('value')
            assert guard.xpath(".//remove_from_list[@name='$Drops']")
            assert '$KSMTrackedDrops.indexof' in ET.tostring(guard, encoding='unicode')
            assert len(sort.getparent().xpath(".//create_order")) == 1
        else:
            pickup, = doc.xpath("//handler[conditions/event_object_destroyed[@group='$droppedcontainers'][@method='killmethod.collected']]")
            native, = pickup.xpath("actions/do_if[@value='$collector']")
            assert native.getprevious().xpath(".//set_value[@name='$collector'][@exact='null']")
            assert len(native.xpath(".//set_relation_boost")) == 2
            assert native.xpath("add_to_group[@groupname='$enemies'][@object='$collector']")
            assert len(doc.xpath("//set_value[@name='this.$KSMTrackedDrops'][@exact='$droppedcontainers']")) == 2
            assert doc.xpath("//handler[conditions/event_game_loaded]/actions//set_value[@name='this.$KSMTrackedDrops']")
        print('Merged AI OK', name)

checks = ' '.join(recovery.xpath('//do_if/@value'))
for term in ('istemporary', 'isoverride', 'isinloop', 'hasorderloop', 'orderstate.started',
             'player.controlled', 'player.occupiedship', 'TradeRoutine', 'canplayercancel',
             'istradecomputer', 'isplayerowned', '$ship.order == $job', '$KSMTrackedDrops.indexof'):
    assert term in checks
assert recovery.xpath('//cancel_order/@order') == ['$job']


def candidates(drops, protected, player=True):
    return [item for item in drops if not player or item not in protected]


def cancel(order, drops, protected):
    return (order.get('order') == 'Collect' and order.get('temp') == '1'
            and order.get('state') == 'started' and not order.get('override')
            and bool(set(drops) & protected))


auto = dict(order='Collect', temp='1', state='started')
assert candidates([1, 2, 3], {1, 3}) == [2]
assert candidates([1], {1}, False) == [1]
assert cancel(auto, [1, 2], {2})
assert not cancel(auto, [1], {2})
for update in (dict(temp=None), dict(override='1'), dict(state='critical'), dict(order='Attack')):
    assert not cancel({**auto, **update}, [1], {1})
print('Pickup guard cases OK')

if len(sys.argv) > 2:
    data = gzip.open(sys.argv[2]).read()
    groups = {m[1]: set(re.findall(rb'<member id="([^"]+)"', m[2]))
              for m in re.finditer(rb'<ref id="(\d+)">\n<members>\n((?:<member [^\n]*\n)+)</members>', data)}
    tracked = {}
    for entity in re.finditer(rb'<entity id="([^"]+)">\n((?:<script [\s\S]*?</script>\n)+)</entity>', data):
        g = re.search(rb'name="\$droppedcontainers" type="group" value="(\d+)"', entity[2])
        if g and g[1] in groups:
            tracked[entity[1]] = groups[g[1]]
    for match in re.finditer(rb'<order [^>]*order="Collect"[^>]*>', data):
        before = data.rfind(b'<component class="ship_', 0, match.start())
        ship = ET.fromstring(data[before:data.index(b'>', before)] + b'/>')
        if ship.get('owner') != 'player' or b'order="TradeRoutine"' not in data[before:match.start()]:
            continue
        order = ET.fromstring(data[match.start():data.index(b'</order>', match.end())+8])
        ref = order.find("param[@name='targetlist']").get('value').encode()
        start = data.index(b'<ref id="'+ref+b'">\n<value type="component"')
        drops = re.findall(rb'<value type="component" value="([^"]+)"', data[start:data.index(b'</ref>', start)])
        for officer, group in tracked.items():
            if cancel(order, drops, group):
                post = data.index(b'<post id="defence" component="'+officer+b'"')
                station = data.rfind(b'<component class="station"', 0, post)
                code = re.search(rb'code="([^"]+)"', data[station:station+800])[1]
                print(ship.get('code'), 'protected', len(set(drops) & group), '/', len(drops), code.decode())
