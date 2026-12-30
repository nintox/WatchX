# The performance graph (Perf.lua): off, nothing runs; on, a few numbers a second in plain lists, a line a minute saved;
# the window's bars (the worst of what falls in each), what a bar says, the report, a loading screen left out.
import sys
from harness import load, errors
lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
ex(r'''
NOW = 1765400000 - math.floor(GetTime())
time = function() return NOW + math.floor(GetTime()) end
date = function(fmt, t) return os.date(fmt, t or time()) end
FPS, STUT, ALL = 100, 0, 0.5
GetFramerate = function() return FPS end
GetRealZoneText = function() return "Warsong; Gulch" end
Enum = Enum or {}
Enum.AddOnProfilerMetric = { RecentAverageTime = 1, PeakTime = 4, CountTimeOver10Ms = 7, CountTimeOver50Ms = 8 }
C_AddOnProfiler = { GetApplicationMetric = function(m) return m == 8 and STUT or 0 end,
    GetAddOnMetric = function() return 0 end, GetOverallMetric = function(m) return m == 1 and ALL or 0 end }
NS.loadingScreen = false
NS.cpu.Spent = NS.cpu.Spent
function spend(label, ms) NS.cpu.Spent(label, ms) end
P = NS.Perf
''')
T0 = ev('#TIMERS')
check(not ev('P.On()') and not ev('P.Running()') and ev('NS.db.perfLog') is None and ev('P.win') is None, "off to begin with: no timer, nothing kept, no window")

ex('P.Set(true); tick(12)')
check(ev('P.Running()') and ev('select(2, P.Cols()).n') >= 9, "on: a look each second (%s)" % ev('select(2, P.Cols()).n'))
check(ev('P.win') is None, "...nothing drawn: no window made")
ex('FPS = 20; STUT = 2; spend("procs", 30); COMBAT = true; tick(1); FPS = 100; COMBAT = false; tick(3)')
s = ev('(select(2, P.Cols()))')
check(s.low == 20 and s.stut == 2, "a stutter: the lowest rate and how many (%s, %s)" % (s.low, s.stut))
ex('for _, c in pairs((P.Cols())) do if c.stut > 0 then HIT = c end end')
check(ev('HIT.part') == "procs" and ev('HIT.wx') >= 25 and ev('HIT.fight') is True and ev('HIT.where') == "Warsong  Gulch", "...with what WatchX did, in a fight, where")

ex('NS.loadingScreen = true; FPS = 1; STUT = 50; tick(5); NS.loadingScreen = false; FPS = 100; tick(3)')
s = ev('(select(2, P.Cols()))')
check(s.low == 20 and s.stut == 2, "a loading screen: not counted")

ex('tick(130)')
check(ev('#NS.db.perfLog') >= 2 and ev('type(NS.db.perfLog[1])') == "string" and len(ev('NS.db.perfLog[1]')) < 90, "a line a minute saved (%s)" % ev('NS.db.perfLog[1]'))
ex('P.range = "1d"')
s = ev('(select(2, P.Cols()))')
check(s.n == ev('#NS.db.perfLog') and s.low == 20 and s.stut == 2, "24 hours: from the saved minutes")
ex('P.range = "10m"')

ex('SlashCmdList.WATCHX("perf")')
check(ev('WatchXPerf:IsShown() and #WatchXPerf.graphs') == 3, "/wx perf: the window, three graphs")
check(ev('(function() local n = 0 for _, b in ipairs(WatchXPerf.graphs[1].bars) do if b:IsShown() then n = n + 1 end end return n end)()') > 20, "...its bars")
check("lowest 20" in ev('WatchXPerf.sum:GetText()') and "2 stutters" in ev('WatchXPerf.sum:GetText()'), "...summed up (%s)" % ev('WatchXPerf.sum:GetText()'))
r = ev('P.Report()')
check("20 FPS, 2 stutters" in r and "(procs)" in r and "in a fight" in r, "the report: the worst moments")
ex('PAINTS = 0; local o = P.Paint; P.Paint = function() PAINTS = PAINTS + 1 return o() end; tick(10)')
check(4 <= ev('PAINTS') <= 6, "open: drawn every other second (%s in 10)" % ev('PAINTS'))
ex('SlashCmdList.WATCHX("perf"); PAINTS = 0; tick(10)')
check(ev('PAINTS') == 0 and not ev('WatchXPerf:IsShown()'), "shut: not drawn")

ex('for i = 1, 5000 do NS.db.perfLog[i] = ("%d;60;60;1.0;1.0;1.00;0;x;0;Y"):format(time() - 60 * (5000 - i)) end; P.Set(false); P.Set(true)')
check(ev('#NS.db.perfLog') <= 4000, "too many saved: the oldest go (%s)" % ev('#NS.db.perfLog'))
ex('NS.db.perfLog = { ("%d;60;60;1.0;1.0;1.00;0;x;0;Y"):format(time() - 8 * 86400) }; P.Prune()')
check(ev('#NS.db.perfLog') == 0, "older than 7 days: gone")
ex('SlashCmdList.WATCHX("mem reset"); tick(5)')

ex('SlashCmdList.WATCHX("perf off"); N = select(2, P.Cols()).n; CALLS = 0; GetFramerate = function() CALLS = CALLS + 1 return 100 end; tick(10)')
check(not ev('P.Running()') and ev('CALLS') == 0 and ev('N') == 0, "off again: nothing runs, the seconds let go")
check(ev('NS.db.perfOn') is None and ev('NS.KEEP_KEYS.perfLog') is True, "...the minutes kept, out of the profiles")
# what one look costs
ex('P.Set(true); tick(2); local c = os.clock(); for i = 1, 5000 do P.Tick() end; COST = (os.clock() - c) / 5000 * 1000')
print("     one look a second: %.4f ms" % ev('COST'))
check(ev('COST') < 0.2, "a look costs next to nothing")
ex('P.Clear()')
errs = errors(ev)
check(not errs, "no Lua errors " + "; ".join(errs[:3]))
print("performance graph:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
