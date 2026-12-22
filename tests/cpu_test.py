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
check("By the game's own measure since login, " in out and "no stutter measured" in out, "no stutter yet: said so")
ex('APP, ALL = 12, 0')
out = ev('mem()')
check("12|r stutters" in out and "Not WatchX and not addons" in out, "stutters, no addon over 10 ms: the game itself")
ex('ALL = 7')
out = ev('mem()')
check("Not WatchX.|r It's another addon" in out, "stutters, addons over 10 ms but not WatchX: another addon")
ex('WX = 2')
out = ev('mem()')
check("WatchX may be in it" in out and "its longest 3.2 ms" in out, "WatchX over 10 ms: may be in it, its longest")
ex('SAID = {} SlashCmdList.WATCHX("mem reset")')
out = ev('mem()')
check("since /wx mem reset, you had |cffffd1000|r stutters" in out and "no stutter measured" in out, "/wx mem reset: counted from then")
ex('APP = 15')
out = ev('mem()')
check("3|r stutters" in out and "Not WatchX" in out and "WatchX may" not in out, "…3 more since: not WatchX")
# the heaviest addons lately: an addon in parts counted as one (its parts summed, its longest), the game's own left out,
# one not loaded left out, heaviest first
ex('''
ADDONS = { "WatchX", "ClassicUIForever", "ClassicUIForever_Bags", "ClassicUIForever_Chat", "Blizzard_Heavy", "Off", "Light" }
RECENT = { WatchX = 0.05, ClassicUIForever = 0.3, ClassicUIForever_Bags = 0.2, ClassicUIForever_Chat = 0.1, Blizzard_Heavy = 9, Off = 5, Light = 0.01 }
PEAK = { ClassicUIForever = 2, ClassicUIForever_Bags = 7, ClassicUIForever_Chat = 1 }
C_AddOns.GetNumAddOns = function() return #ADDONS end
C_AddOns.GetAddOnInfo = function(i) return ADDONS[i] end
C_AddOns.IsAddOnLoaded = function(i) return ADDONS[i] ~= "Off" end
local get = C_AddOnProfiler.GetAddOnMetric
C_AddOnProfiler.GetAddOnMetric = function(name, m)
    if m == 1 then return RECENT[name] or 0 elseif m == 4 and PEAK[name] then return PEAK[name] end
    return get(name, m)
end
''')
out = ev('mem()')
line = out.split("8.3 ms)|r:")[-1] if "Heaviest addons" in out else ""   # (the heading, then one line each)
rows = [l for l in line.split("\n") if " takes " in l]
check("ClassicUIForever (3 parts) takes |cffffd1000.60 ms|r a frame, 7.0 ms at most." in line, "heaviest: an addon in parts as one – summed, its longest (" + line + ")")
check(len(rows) == 3 and "ClassicUIForever" in rows[0] and "  WatchX takes" in rows[1] and "Light" in rows[2], "…heaviest first (" + " / ".join(rows) + ")")
check("Blizzard_" not in line and "Off" not in line, "…the game's own and one not loaded left out")
ex('C_AddOnProfiler = nil; tick(1)')
out = ev('mem()')
check("By the game's own measure" not in out and "By its own clock, WatchX used" in out, "a game without it: WatchX's own clock only")

# the calls over 4 ms: which part, how often, its longest – and if a loading screen hid it
ex('NS.loadingScreen = true; NS.cpu.Spent("dark game", 60); NS.loadingScreen = false; NS.cpu.Spent("procs", 5); NS.cpu.Spent("procs", 7)')
out = ev('mem()')
check("Those over 4 ms:" in out and "procs 2× (up to 7 ms)" in out and "dark game (loading screen) 1× (up to 60 ms)" in out,
      "the calls over 4 ms by part, those behind a loading screen said so")
# the report in a box to copy as well: all of it, without the game's colour codes, the version and time on top
ex('SAID = {} SlashCmdList.WATCHX("cpu")')
box = ev('WatchXChatCopy and WatchXChatCopy:IsShown() and WatchXChatCopy.text')
check(isinstance(box, str) and box.startswith("WatchX ") and "of CPU in" in box and "|c" not in box and "|r" not in box,
      "/wx cpu: the report in a box to copy, plain (%s)" % (str(box)[:120]))
errs = errors(ev)
check(not errs, "no Lua errors " + str(errs))
print("FAILS:", len(fails))
sys.exit(1 if fails else 0)
