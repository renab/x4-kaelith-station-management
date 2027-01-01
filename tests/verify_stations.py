"""Run from the project root with Python 3 and lxml. No game files are changed."""
import ctypes as c
import sys
import tempfile
from pathlib import Path
from lxml import etree as E
game=Path(sys.argv[1] if len(sys.argv)>1 else r'D:\SteamLibrary\steamapps\common\X4 Foundations')
mod=Path('kaelith_stations')
with tempfile.TemporaryDirectory() as tmp:
    root=Path(tmp)
    for cat in sorted(game.glob('??.cat')):
        pos=0
        with cat.with_suffix('.dat').open('rb') as data:
            for row in cat.read_bytes().splitlines():
                name,n,*_=row.rsplit(b' ',3)
                if name.endswith(b'.xsd') or name == b'libraries/scriptproperties.xml':
                    dest=root/name.decode()
                    dest.parent.mkdir(exist_ok=True,parents=True)
                    data.seek(pos)
                    dest.write_bytes(data.read(int(n)))
                pos+=int(n)
    for doc,schema in [('md/kaelith_stations.xml','md/md.xsd'),('ui.xml','ui/core/addon.xsd')]:
        E.XMLSchema(E.parse(str(root/schema))).assertValid(E.parse(str(mod/doc)))
        print('Schema OK:',doc)
    E.parse(str(mod/'content.xml'))
    # XSD validates expression syntax only. Also check the installed engine's
    # return type and operators used for iterating station trade wares.
    properties=E.parse(str(root/'libraries/scriptproperties.xml'))
    kind=properties.find(".//property[@name='tradewares']").get('type')
    operators={n.get('name'):n.get('type') for n in properties.findall(
        f".//datatype[@name='{kind}']/property")}
    assert kind=='warelist' and operators['list']=='list' and operators['{$ware}.exists']=='boolean'
    dispatch=E.parse(str(mod/'md/kaelith_stations.xml')).find(".//cue[@name='Dispatch']")
    loop=dispatch.find(".//do_for_each[@name='$ware']").get('in')
    assert loop=='$pool' and any(p.get('type')==kind for p in properties.findall(".//property[@name='resources']"))
    assert properties.find(".//datatype[@name='list']/property[@name='clone']").get('type')=='list'
    assert dispatch.find(".//do_for_each[@name='$input']").get('in')=='$hub.resources.list'
    assert '$seller.tradewares.{$ware}.exists' in E.tostring(dispatch,encoding='unicode')
    print('Trade ware property types OK')
# Exercise the contract between the scheduled scan, the manual scan and Lua.
md=E.parse(str(mod/'md/kaelith_stations.xml'))
market=md.find(".//library[@name='Market']")
assert len(md.findall(".//include_actions[@ref='Market']"))==2
assert market.find('.//find_sector_in_range').get('maxdistance')=='$factory.tradenpc.skill.management / 3'
assert market.find('.//find_station_by_true_owner').get('faction')=='faction.player'
stock=market.find(".//do_for_each[@name='$ware']")
assert stock.find("do_if[@value='$pricing != 6 and $pricing != 7 and $pricing != 8']/continue") is not None
assert stock.get('in')=='$factory.cargo.list'
assert stock.find('find_sell_offer').attrib == dict(seller='$factory',wares='$ware',result='$sale',excludeempty='false')
assert not market.findall('.//find_sell_offer[@unbundle]')
assert stock.find("set_value[@name='$key']").get('exact')=="$prefix + 'w_' + $ware.id + '_'"
assert stock.find("set_value[@name='$book.{$key}']") is not None
assert any('nosale' in node.get('name') for node in stock.iter('set_value'))
searches=stock.findall('.//find_buy_offer')
assert len(searches)==2
for search in searches:
    buyer=search.find('match_buyer')
    assert buyer.get('tradesknownto')=='faction.player' and buyer.get('excluded')=='$factory'
    assert search.get('space')=='$marketSector' and search.get('wares')=='$ware' and 'tradepartner' not in search.attrib
assert searches[0].find('match_buyer').get('negateownerfilter')=='$sale.restriction.inverted'
assert searches[1].find('match_buyer').get('owner') is None
guard=market.find(".//do_for_each[@name='$bid']/do_if").get('value')
for gate in ('$bid.available','$bid.amount gt 0','$bid.unitprice gt $best','not $bid.buyer.isplayerowned',
             'not $bid.ismission','$bid.cantradewith.{$factory}'):
    assert gate in guard
assert market.find(".//set_value[@name='$book.{$key}']").get('exact')=='($best / 1Cr)i'
print('Market scan contract passed')
lua=c.CDLL(str(game/'lua51_64.dll'))
lua.luaL_newstate.restype=c.c_void_p
lua.lua_tolstring.restype=c.c_char_p
for case in ('station_cases.lua', 'station_clear.lua', 'station_reserves.lua','station_market.lua', 'station_pages.lua', 'station_distribution.lua', 'station_factory.lua', 'station_regional.lua', 'station_yard.lua'):
    state=c.c_void_p(lua.luaL_newstate())
    try:
        lua.luaL_openlibs(state)
        for part in [Path('tests/station_stub.lua'),mod/'ui/stations.lua',Path('tests')/case]:
            if lua.luaL_loadstring(state,part.read_bytes()) or lua.lua_pcall(state,0,0,0):
                raise RuntimeError(part,lua.lua_tolstring(state,-1,None))
    finally:
        lua.lua_close(state)
print('Station management simulations passed')
