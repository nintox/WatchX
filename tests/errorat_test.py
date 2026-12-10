# An error WatchX catches names where it came from: the game's own messages ("Attempt to access forbidden object", a
# block) say no file or line – WatchX adds the first of its lines in the stack (read by the error handler, the game's
# xpcall passing the arguments on); one that says it already is left as it is. A stack's text: "UI.lua:22405".
import sys
from harness import load, errors

lua, ex, ev = load(extra_stubs=r'''
-- the game's xpcall: the arguments passed on (Lua 5.1's own doesn't)
local oX = xpcall
xpcall = function(f, h, ...)
    local args, n = { ... }, select("#", ...)
    return oX(function() return f(unpack(args, 1, n)) end, h)
end
-- (the handler's own line first – as the game gave it: "at WatchX.lua:355" was the handler, not the error's place)
HERE = "[Interface/AddOns/WatchX/WatchX.lua]:359: in function <Interface/AddOns/WatchX/WatchX.lua:355>"
STACK = HERE .. "\n[C]: in function 'SetSize'\n[Interface/AddOns/WatchX/UI.lua]:22405: in function <Interface/AddOns/WatchX/UI.lua:22400>\n[Interface/AddOns/WatchX/WatchX.lua]:380: in function 'Safe'"
debugstack = function(start) if start == 1 then return HERE end return STACK end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAID = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) SAID[#SAID + 1] = tostring(m) return oAdd(self, m) end
function said(s) for _, l in ipairs(SAID) do if l:find(s, 1, true) then return l end end end
''')
check(ev('NS.ErrorAt(STACK)') == "WatchX.lua:359" and ev('NS.ErrorAt(STACK, "WatchX.lua:359")') == "UI.lua:22405",
      "a stack's text: the first of WatchX's lines – the handler's own skipped (UI.lua:22405)")
check(ev('NS.ErrorAt("[C]: ?")') is None, "…none of WatchX's: nothing")
ok = ev('NS.Safe("procs", function(a, b) if a == 1 and b == 2 then error("Attempt to access forbidden object from code tainted by an AddOn", 0) end end, 1, 2)')
line = str(ev('said("Attempt to access forbidden object")'))
check(ok is False and "(at UI.lua:22405)" in line, "the game's own error (no file, no line): where it came from, after it (%s)" % line[:160])
log = str(ev('(function() for i = #(NS.db.log or {}), 1, -1 do local e = NS.db.log[i]; local t = type(e) == "table" and table.concat((function() local x = {} for _, v in pairs(e) do x[#x + 1] = tostring(v) end return x end)(), " ") or tostring(e); if t:find("forbidden", 1, true) then return t end end end)()'))
check("UI.lua:22405 < WatchX.lua:380" in log, "…and in /wx log the way there: UI.lua:22405 < WatchX.lua:380 (%s)" % log[:200])
ev('NS.Safe("x", function() error("Interface/AddOns/WatchX/UI.lua:19552: attempt to compare", 0) end)')
line = str(ev('said("attempt to compare")'))
check("(at " not in line, "one that says where already: as it is")
check(ev('NS.Safe("y", function(a) return a end, 5)') is True, "no error: fine, the arguments passed")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("error at:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
