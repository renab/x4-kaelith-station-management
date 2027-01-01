"""Generic yard invariants. Simulate MD expressions without a save or game session."""
from pathlib import Path
import xml.etree.ElementTree as ET

root = ET.parse(Path(__file__).resolve().parents[1]/'kaelith_stations/md/kaelith_stations.xml')
cue = root.find(".//cue[@name='Dispatch']")
xml = ET.tostring(cue, encoding="unicode")
rank = root.find(".//library[@name='RankYard']")
assert '$hub.builds.inprogress, $hub.builds.queued' in xml
assert '$task.iscancelled or $task.isrecycleshipbuild' in xml
assert '$hub.buildresources.{$task}.table' in xml
assert '$hub.canbuildships' in xml and '$yard and $pricing == 8' in xml
assert '$yardBid.ware' in xml and '$hub.resources.list' in xml
assert len(cue.findall(".//include_actions[@ref='RankYard']")) == 2
assert "$chosen.$gap" in xml and "$chosen.$projected" in xml
assert "$hub.isblacklisted." in xml and "$seller.isblacklisted." in xml
assert 'not $need.$yard and not $need.$relay and $seller.tradewares' in xml
assert '$t.order != $t.defaultorder or $t.orders.count or $t.hasorderloop' in xml
assert '$t.subordinategroupdockoverride' in xml and '$t == player.controlled' in xml
assert '$bid.restriction.inverted then @$bid.restriction.factions.indexof.{faction.player}' in xml
assert '$sale.cantradewith.{$t}' in xml and '$allowances.{$sourceKey}' in xml
assert all(t.get('order')=='$delivery' for t in cue.iter('cancel_order'))
gap = cue.find(".//do_if[@value='$yardInput']/set_value[@name='$gap']")
assert gap.get('exact') == '[$bid.desiredamount, $hub.cargo.{$ware}.free].min - $reserved'
assert rank.find(".//set_value[@name='$after']").get('exact')=='$line.$projected - $line.$required'
score = rank.find(".//set_value[@name='$line.$score']").get('exact')
assert score == ('if $after lt 0 then -2.0 + ($line.$projected)f / [1, $line.$required].max '
                 'else if $after lt $line.$buffer then -1.0 + ($after)f / [1, $line.$buffer].max '
                 'else ($after)f / [1, $line.$capacity].max')

def priority(projected, required, buffer, capacity):
    after = projected-required
    if after < 0:
        return -2 + projected/max(1,required)
    if after < buffer:
        return -1 + after/max(1,buffer)
    return after/max(1,capacity)

assert priority(90,100,10,100) < priority(0,0,10,100)
assert priority(5,0,10,100) < priority(200,0,150,1000)
assert priority(80,0,10,100) < priority(900,0,100,1000)
# A build bottleneck gets two trips before the next low ware. Count
# inbound cargo, share the sale allowance and never dispatch past full.
stock = [10+10, 10]
gap = [100-v for v in stock]
allowance = [int((400-60-20)*.25), 25]
sent = []
for _ in range(20):
    candidates = [i for i in (0,1) if min(allowance[i],gap[i])>0]
    if not candidates:
        break
    i = min(candidates,key=lambda i:priority(stock[i], [45,0][i],15,100))
    qty = min(20,allowance[i],gap[i])
    stock[i] += qty
    gap[i] -= qty
    allowance[i] -= qty
    sent.append(i)
assert sent[:3] == [0,0,1] and stock == [100,35]
print('PASS yard queue, replenishment ranking, parallel trips, limits and protected orders')
