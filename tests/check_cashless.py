"""Check the shipped MD contract and model the two Golden Saucer saves."""
from pathlib import Path
from xml.etree import ElementTree as ET
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
rel = 'kaelith_stations/md/kaelith_stations.xml'
doc = ET.parse(root / rel)
with ZipFile(root / 'Kaelith-Station-Management-0.16.zip') as previous:
    old = ET.fromstring(previous.read("extensions/" + rel))
    for query in (".//library[@name='Market']", ".//cue[@name='Review']", ".//cue[@name='ReviewNow']"):
        assert ET.tostring(old.find(query)).strip() == ET.tostring(doc.find(query)).strip()

dispatch = doc.find(".//cue[@name='Dispatch']")
body = ET.tostring(dispatch, encoding='unicode')
def expr(key):
    return dispatch.find(f".//set_value[@name='${key}']").get('exact')

# 0.17 accepted a bare warelist, which is not an iterable MD script list.
# Exercise both ends of the selection, including empty-stock trade wares.
loop = dispatch.find(".//do_for_each[@name='$ware']")
assert loop.get('in') == '$hub.tradewares.list'
assert loop.find("find_buy_offer").get('wares') == '$ware'
assert loop.find("append_to_list[@name='$needs']") is not None
assert '$seller.tradewares.{$ware}.exists' in body
assert '.tradewares.indexof' not in body
for counter in ('eligible','bids','shortfalls','idle','routes','matches','offers','deliveries','sent'):
    assert dispatch.find(f".//set_value[@name='$stats.${counter}'][@operation='add']") is not None
with ZipFile(root / 'Kaelith-Station-Management-0.17.zip') as archive:
    old = ET.fromstring(archive.read('extensions/' + rel))
    assert archive.read('extensions/kaelith_stations/ui/stations.lua') == (root/'kaelith_stations/ui/stations.lua').read_bytes()
    for key in ('reserved','gap','keep','surplus','cap','amount'):
        assert expr(key) == old.find(f".//cue[@name='Dispatch']//set_value[@name='${key}']").get('exact')

assert dispatch.find('.//find_buy_offer').get('excludeempty') == 'false'
for guard in ('@$cfg.$active == 1','cashless','$hub.tradewares','!= 7',
              '$bid.restriction.factions.indexof.{faction.player}', '$bid.restriction.inverted',
              '$seller.isplayerowned', '$seller == $hub', '$sale.cantradewith.{$t}',
              '$t.commander != $hub', '$t.assignment != assignment.trade', '$t.orders.count',
              '$t.order != $t.defaultorder', '$t.subordinategroupdockoverride',
              '$t == player.controlled', '$t.cargo.list.count', '$basket.indexof.{$ware}',
              'blacklisttype.objectactivity', 'blacklisttype.sectortravel', '$jumps gt $range',
              '$jumps lt $minimum', '$busy.{$ware}', '$sale.ismission'):
    assert guard in body, guard
assert expr('reserved') == '[0, $bid.offeramount - $bid.amount].max'
assert expr('gap') == '[$bid.desiredamount - $bid.offeramount, $hub.cargo.{$ware}.free - $reserved].min'
assert expr('surplus') == '$seller.cargo.{$ware}.count - $keep - [0, $sale.offeramount - $sale.amount].max'
assert expr('cap') == '[$surplus, $sale.amount, $need.$gap, $t.cargo.{$ware}.free].min'
assert expr('amount') == '[$cap, $fit].min'
offer, = dispatch.iter('create_trade_offer')
assert offer.get('buyer') == offer.get('object') == '$hub'
assert [offer.get(k) for k in ('price','virtual','virtualmoney','playeronly')] == ['0ct','false','true','true']
assert [x.get('tradeoffer') for x in dispatch.iter('create_trade_order')] == ['$localOffer','$source']
assert dispatch.find(".//cancel_order[@order='$delivery']") is not None
cleanup = doc.find(".//cue[@name='RetireTrips']")
assert cleanup.find(".//do_if[@value='@$trip.$delivery.exists']/continue") is not None
assert cleanup.find('.//remove_trade_offer').get('tradeoffer') == '$trip.$offer'
assert not any(n.tag in ('add_money','set_money','add_cargo','remove_cargo','update_trade') for n in doc.iter())

def quantity(desired, funded, inbound, space, available, stock, keep, outbound, hold):
    gap = min(desired - funded - inbound, space - inbound)
    return max(0, min(gap, available, stock - keep - outbound, hold))

assert quantity(2580,0,251,3000,1959,2184,0,225,225) == 225
assert quantity(2632,60,225,3000,1959,2184,0,225,26) == 26
assert quantity(2632,2407,225,3000,1959,2184,0,225,26) == 0
assert quantity(500,0,90,100,400,36000,35000,0,200) == 10
assert quantity(500,0,0,500,400,35100,35000,80,200) == 20
assert quantity(500,0,0,500,400,34999,35000,0,200) == 0
assert quantity(500,0,0,500,0,50000,35000,0,200) == 0
print('PASS cashless offer scope, dispatch, cleanup, funded demand, reserves and scanner parity')
