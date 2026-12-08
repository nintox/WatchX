# /wx mem: WatchX's own clock, and the game's own measure – stutters you see (a picture over 50 ms), the pictures
# WatchX took over 10 ms of, all addons' – and whose the stutter is.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('''
SAID = {}
local add = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m, ...) SAID[#SAID + 1] = tostring(m) end
function said() return table.concat(SAID, "\\n") end
Enum = Enum or {}
Enum.AddOnProfilerMetric = { SessionAverageTime = 0, RecentAverageTime = 1, EncounterAverageTime = 2, LastTime = 3, PeakTime = 4,
    CountTimeOver1Ms = 5, CountTimeOver5Ms = 6, CountTimeOver10Ms = 7, CountTimeOver50Ms = 8 }
APP, WX, ALL = 0, 0, 0
C_AddOnProfiler = {
    GetApplicationMetric = function(m) if m == 8 then return APP end return 0 end,
    GetAddOnMetric = function(name, m) if name ~= "WatchX" then return 0 end if m == 7 then return WX elseif m == 4 then return 3.2 end return 0 end,
    GetOverallMetric = function(m) if m == 7 then return ALL end return 0 end,
}
function mem() SAID = {} SlashCmdList.WATCHX("mem") return said() end
''')
out = ev('mem()')
check("The game's measure since login: " in out and "no stutter measured" in out, "no stutter yet: said so")
ex('APP, ALL = 12, 0')
out = ev('mem()')
check("12|r stutters" in out and "not WatchX, not addons" in out, "stutters, no addon over 10 ms: the game itself")
ex('ALL = 7')
out = ev('mem()')
check("not WatchX|r – another addon" in out, "stutters, addons over 10 ms but not WatchX: another addon")
ex('WX = 2')
out = ev('mem()')
check("WatchX may be in it" in out and "longest 3.2 ms" in out, "WatchX over 10 ms: may be in it, its longest")
ex('SAID = {} SlashCmdList.WATCHX("mem reset")')
out = ev('mem()')
check("since /wx mem reset: |cffffd1000|r stutters" in out and "no stutter measured" in out, "/wx mem reset: counted from then")
ex('APP = 15')
out = ev('mem()')
check("3|r stutters" in out and "not WatchX" in out and "WatchX may" not in out, "…3 more since: not WatchX")
ex('C_AddOnProfiler = nil; tick(1)')
out = ev('mem()')
check("The game's measure" not in out and "CPU (WatchX's own clock)" in out, "a game without it: WatchX's own clock only")

errs = errors(ev)
check(not errs, "no Lua errors " + str(errs))
print("FAILS:", len(fails))
sys.exit(1 if fails else 0)
