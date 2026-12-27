"""Run from the root using Python 3 and lupa with its Lua 5.1 module."""
from pathlib import Path
import sys
import zipfile
from lupa.lua51 import LuaRuntime

lua = LuaRuntime(register_eval=False, register_builtins=False)
archive = zipfile.ZipFile(sys.argv[1]) if len(sys.argv)>1 else None
for target, name in [('inv','Inventory'), ('merchant','Merchant'), ('ui','ValoreScarti')]:
    src = 'ValoreScarti/'+name+'.lua'
    data = archive.read(src) if archive else Path(src).read_bytes()
    lua.globals()[target] = lua.compile(data.decode(),name='@'+src)
suites = ("cases", "controller", "matrix")
lua.execute("\n".join(Path(f"tests/{suite}.lua").read_text() for suite in suites))
