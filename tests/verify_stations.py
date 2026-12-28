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
                if name.endswith(b'.xsd'):
                    dest=root/name.decode()
                    dest.parent.mkdir(exist_ok=True,parents=True)
                    data.seek(pos)
                    dest.write_bytes(data.read(int(n)))
                pos+=int(n)
    for doc,schema in [('md/kaelith_stations.xml','md/md.xsd'),('ui.xml','ui/core/addon.xsd')]:
        E.XMLSchema(E.parse(str(root/schema))).assertValid(E.parse(str(mod/doc)))
        print('Schema OK:',doc)
    E.parse(str(mod/'content.xml'))
lua=c.CDLL(str(game/'lua51_64.dll'))
lua.luaL_newstate.restype=c.c_void_p
lua.lua_tolstring.restype=c.c_char_p
for case in ('station_cases.lua', 'station_clear.lua', 'station_reserves.lua'):
    state=c.c_void_p(lua.luaL_newstate())
    try:
        lua.luaL_openlibs(state)
        for part in [Path('tests/station_stub.lua'),mod/'ui/stations.lua',Path('tests')/case]:
            if lua.luaL_loadstring(state,part.read_bytes()) or lua.lua_pcall(state,0,0,0):
                raise RuntimeError(part,lua.lua_tolstring(state,-1,None))
    finally:
        lua.lua_close(state)
print('Station management simulations passed')
