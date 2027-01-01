"""Check the shipped MD contract and model trade hubs and manufacturing stations."""
from pathlib import Path
from xml.etree import ElementTree as ET
from zipfile import ZipFile

root = Path(__file__).resolve().parents[1]
rel = 'kaelith_stations/md/kaelith_stations.xml'
doc = ET.parse(root / rel)
conditions = [node.get('value', '') for node in doc.iter('do_if')]
assert any(all("@global.$v1024_logGuideTradeDirectionTable.{%s} == 'export'" % key in c
               for key in ('$t', '$hub')) for c in conditions)
assert not any('TradeRangeTable' in c and "'export'" in c for c in conditions)
assert any("TradeRangeTable.{$hub} == 'sector'" in node.get('exact', '') for node in doc.iter('set_value'))
with ZipFile(root / 'Kaelith-Station-Management-0.16.zip') as previous:
    old = ET.fromstring(previous.read("extensions/" + rel))
    for query in (".//library[@name='Market']", ".//cue[@name='Review']", ".//cue[@name='ReviewNow']"):
        expected = ET.tostring(old.find(query)).strip()
        # Only extend the market scanner to cover mixed yard sale lines.
        expected = expected.replace(b'$pricing != 6 and $pricing != 7"', b'$pricing != 6 and $pricing != 7 and $pricing != 8"')
        assert expected == ET.tostring(doc.find(query)).strip()

dispatch = doc.find(".//cue[@name='Dispatch']")
body = ET.tostring(dispatch, encoding='unicode')
def expr(key):
    return dispatch.find(f".//set_value[@name='${key}']").get('exact')

# 0.17 accepted a bare warelist, which is not an iterable MD script list.
# Exercise both ends of the selection, including empty-stock trade wares.
loop = dispatch.find(".//do_for_each[@name='$ware']")
assert loop.get('in') == '$pool' and expr('pool') == '$hub.tradewares.list.clone'
assert dispatch.find(".//do_for_each[@in='$hub.resources.list']/do_if/append_to_list").get('name') == '$pool'
assert expr('rates') == '@player.entity.$KaelithConsumption_v1'
assert expr('stock') == '$hub.cargo.{$ware}.count + $reserved'
assert expr('score') == 'if $rate gt 0 then ($stock)f / $rate else ($stock)f / ($stock + $gap)f'
assert '$need.$score ge $priority' in body and '$pricing == 6 and $rate gt 0' in body
assert loop.find("do_if[@value='$rate gt 0']/set_value[@name='$gap']").get('exact') == '[$bid.desiredamount, $hub.cargo.{$ware}.free].min - $reserved'
assert loop.find("find_buy_offer").get('wares') == '$ware'
assert loop.find("append_to_list[@name='$needs']") is not None
assert '$seller.tradewares.{$ware}.exists' in body
assert '.tradewares.indexof' not in body
for counter in ('eligible','bids','shortfalls','idle','routes','matches','offers','deliveries','sent'):
    assert dispatch.find(f".//set_value[@name='$stats.${counter}'][@operation='add']") is not None
with ZipFile(root / 'Kaelith-Station-Management-0.17.zip') as archive:
    old = ET.fromstring(archive.read('extensions/' + rel))
    def pricing(lua):
        body = lua[lua.index(b'local function marketQuote'):lua.index(b'local status=')]
        # The optional yard bid is tested separately in station_yard.lua.
        yard = body.find(b'        elseif buy and mode==yardMode')
        if yard >= 0:
            body = body[:yard] + body[body.index(b'        elseif ask and price then', yard):]
        return body
    assert pricing(archive.read('extensions/kaelith_stations/ui/stations.lua')) == pricing((root/'kaelith_stations/ui/stations.lua').read_bytes())
    for key in ('reserved','gap','keep','surplus','cap','amount'):
        assert expr(key) == old.find(f".//cue[@name='Dispatch']//set_value[@name='${key}']").get('exact')

assert loop.find('find_buy_offer').get('excludeempty') == 'false'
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

# Two production modules per factory. Rank feasible loads by hours left
# after reservations, even if the lowest stock by unit count differs.
def first(inputs):
    return min((w for w in inputs if inputs[w][3]),
               key=lambda w: sum(inputs[w][:2]) / inputs[w][2])

energy = (12849, 0, 160*8, True)
plate = dict(graphene=(0, 0, 120*8, True), refinedmetals=(3869, 0, 840*8, True), energycells=energy)
assert first(plate) == 'graphene'
plate['graphene'] = (0, 600, 120*8, True)
assert first(plate) == 'refinedmetals'
plate['graphene'] = (0, 0, 120*8, False)
assert first(plate) == 'refinedmetals'
assert first(dict(refinedmetals=(1194, 0, 288*8, True), antimattercells=(7256, 3440, 450*8, True),
                  energycells=(15640, 0, 180*8, True))) == 'refinedmetals'
assert first(dict(siliconwafers=(678, 0, 600*12, True), energycells=(15700, 0, 150*12, True))) == 'siliconwafers'
print('PASS factory coverage, inbound shipments and unavailable sources')

# Construction priority applies only to live requests and non-urgent needs.
assert expr('build') == '@global.$JFDConstructionFirst'
guard = dispatch.find(".//do_if[@value='@$build.{$ware} and @$build.$until gt player.age and (not $need.$input or $need.$score ge 1 or ($need.$yard and $need.$score ge 0))']")
assert guard is not None
assert any('+ 90s le player.age' in c.get('value') for c in guard.iter('do_if'))
assert guard.find("do_if[@value='global.$KaelithBuildWindow.{$ware} + 15s gt player.age']/continue") is not None
assert guard.find('.//create_trade_order') is None
print('PASS construction priority expiry, cooldown and urgent input bypass')

# Regional offers override the funded gap only on configured trade lines.
relay = loop.find("do_if[@value='$relay']/set_value[@name='$gap']")
assert relay.get('exact') == '[$target - $hub.cargo.{$ware}.count, $bid.desiredamount, $hub.cargo.{$ware}.free].min - $reserved'
assert dispatch.find(".//do_if[@value='$need.$relay']/set_value[@name='$sources']").get('exact') == '[$parentHub]'
assert dispatch.find(".//do_for_each[@name='$seller']").get('in') == '$sources'
assert 'not $need.$relay and $seller.tradewares' in body
assert 'not $parentHub' in body and "$prefix + 'from_' + $codes.{$site}" in body
assert '$need.$score gt 0' in body and '$size == 2 and not $large' in body
assert expr('relay').startswith('$pricing == 7 and ')
print('PASS directional sourcing, relay reservations, size and batch guards')
