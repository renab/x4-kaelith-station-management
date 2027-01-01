"""Exercise the pickup predicate from the shipped diff, including cargo drones."""
from pathlib import Path
from types import SimpleNamespace as Obj
from xml.etree import ElementTree as ET

doc = ET.parse(Path('kaelith_stations/aiscripts/fight.attack.object.station.xml'))
patch, = [n for n in doc.getroot() if 'Illegal cargo collection' in n.get('sel','')]
assert patch.get('pos') == 'before' and patch.get('sel').endswith("do_if[@value='$collector']")
assert "handler[@comment=" in patch.get('sel')
assert {n.tag for n in patch.iter()} == {'add','do_if','set_value','remove_value'}
outer, = patch
assert outer.find('set_value').attrib == {'name':'$KSMTrader','exact':'$collector'}
unit, trade = outer.findall('do_if')
assert unit.find('set_value').get('exact') == 'null'
assert unit.find('do_if/set_value').get('exact') == '$collector.commander'
assert trade.find('do_if/set_value').attrib == {'name':'$collector','exact':'null'}

def protected(player=True, reputation=10, threshold=10, civilian=True, trading=True,
              cover=False, disguised=False, operational=True, drone=False,
              transport=True, verified=True, same_owner=True, parent_cover=False,
              hostile=False, attacker=False, enemy=False, parent_enemy=False):
    collector = Obj(coverowner=cover, owner=1, trueowner=2 if disguised else 1,
                    isoperational=operational, isclass=Obj(ship=True), isunit=drone,
                    unitcategory='transport' if transport else 'defence')
    trader = Obj(isoperational=True, isunit=False, isclass=Obj(ship=True),
                 coverowner=parent_cover, owner=1 if same_owner else 2, trueowner=1,
                 primarypurpose='trade' if trading else 'mine', ismilitary=not civilian)
    collector.commander=trader
    collector.primarypurpose, collector.ismilitary=trader.primarypurpose,trader.ismilitary
    def gate(node):
        expr=node.get('value').replace('@','').replace('$','').replace(' ge ',' >= ')
        for name in ('collector','KSMTrader'):
            for key,val in [('this.station.ishostileto',hostile),('attackers.indexof',attacker),
                            ('enemies.indexof',enemy or (name=='KSMTrader' and parent_enemy))]:
                expr=expr.replace(key+'.{'+name+'}',str(val))
        expr=expr.replace('this.station.owner.relationto.{collector.owner}','rep')
        expr=expr.replace('this.station.owner.relation.friend.min','limit')
        expr=expr.replace('collector.commander.hasunitdrone.{collector}','verified')
        expr=expr.replace('this.station.isplayerowned','player')
        return eval(expr,{'__builtins__':{}},dict(collector=collector,KSMTrader=trader if drone else collector,
                    rep=reputation,limit=threshold,player=player,verified=verified,
                    unitcategory=Obj(transport='transport'),purpose=Obj(trade='trade')))
    if not gate(outer) or (gate(unit) and not gate(unit.find('do_if'))):
        return False
    return gate(trade) and gate(trade.find('do_if'))

for drone in (True,False):
    assert protected(drone=drone) and protected(drone=drone,reputation=30)
    assert protected(drone=drone,reputation=4,threshold=4)
    for changes in (dict(player=False),dict(reputation=9),dict(reputation=-30),dict(civilian=False),
                    dict(trading=False),dict(cover=True),dict(disguised=True),dict(operational=False),
                    dict(hostile=True),dict(attacker=True),dict(enemy=True)):
        assert not protected(drone=drone,**changes), changes
for changes in (dict(transport=False),dict(verified=False),dict(same_owner=False),
                dict(parent_enemy=True),dict(parent_cover=True)):
    assert not protected(drone=True,**changes)
print('PASS dynamic friendship, civilian trader, verified cargo drone and combat exclusions')
