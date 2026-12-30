# The wait: a box on screen while you're in a queue says how long is likely left, from how long your queues (and your guildmates')
# really took. Only waits longer than yours so far count; the game's average is one of them.
import sys
from harness import load, errors

lua, ex, ev = load(r'''
Q1 = { "none" }
GetMaxBattlefieldID = function() return 3 end
GetBattlefieldStatus = function(i) if i == 1 then return Q1[1], Q1[2] end return "none" end
GetBattlefieldPortExpiration = function() return 85 end
GetBattlefieldTimeWaited = function(i) return Q1.at and (GetTime() - Q1.at) * 1000 or 0 end
GetBattlefieldEstimatedWaitTime = function(i) return AVG or 0 end
SENT = {}
C_ChatInfo.SendAddonMessage = function(p, t, c) if p == "WatchXQ" then SENT[#SENT + 1] = t end end
IsInGuild = function() return true end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def shown(): return bool(ev('WatchXQueueWait ~= nil and WatchXQueueWait:IsShown()'))
def text(): return ev('WatchXQueueWait.rows[1].line')
def event(): ex('fire("UPDATE_BATTLEFIELD_STATUS")')
def est(waited, avg="nil"): return ev('NS.Queue.Estimate("Warsong Gulch", %s, %s)' % (waited, avg))
def add(age, w): ex('table.insert(NS.db.bgWaits, { m = "Warsong Gulch", w = %d, t = time() - %d, f = UnitFactionGroup("player") or "?", b = math.floor((UnitLevel("player") or 0) / 10) })' % (w, age))

event()
check(not shown(), "in no queue: no box")

# the first queue: the game's average, less what you've waited
ex('AVG = 19 * 60000; Q1 = { "queued", "Warsong Gulch", at = GetTime() - 182 }')
event()
check(shown() and "about 15:5" in text() and "avg queue time 19:00 (game)" in text(), "19 min average, 3:02 waited: 16 left (%s)" % text())
ex('tick(120, 0.5)')
check("about 13:5" in text(), "it runs down while shown (%s)" % text())

# the pop: the wait kept, told to the guild, once
ex('SENT = {}; Q1[1] = "confirm"')
event(); event()
check(ev('#NS.db.bgWaits') == 1 and 300 <= ev('NS.db.bgWaits[1].w') <= 304, "the pop: the wait kept, once (%s)" % ev('NS.db.bgWaits[1].w'))
check(len([s for s in ev('SENT').values() if s.startswith("WAIT;Warsong Gulch;30")]) == 1, "the guild told, once")
check(not shown(), "popped: the box gone")
ex('Q1 = { "none" }')
event()

# left without a pop: not kept
ex('Q1 = { "queued", "Warsong Gulch", at = GetTime() }'); event()
ex('tick(30, 0.5); Q1 = { "none" }'); event()
check(ev('#NS.db.bgWaits') == 1, "left the queue without a pop: not kept")

# a guildmate's wait: kept; your own back, or nonsense: not
ex('local b = NS.db.bgWaits[1].b; fire("CHAT_MSG_ADDON", "WatchXQ", "WAIT;Warsong Gulch;600;" .. b, "GUILD", "Kari-Stormhelm"); fire("CHAT_MSG_ADDON", "WatchXQ", "WAIT;Warsong Gulch;900;" .. b, "GUILD", "Rikerud"); fire("CHAT_MSG_ADDON", "WatchXQ", "WAIT;Warsong Gulch;999999;" .. b, "GUILD", "Ola-Brenn")')
check(ev('#NS.db.bgWaits') == 2 and ev('NS.db.bgWaits[2].w') == 600, "a guildmate's wait kept, your own back and nonsense not")

# the estimate
ex('NS.db.bgWaits = {}')
check(est(60) is None, "nothing to go by: nothing said")
for w in (300, 400, 500, 600, 700): add(600, w)
e = est(0)
check(e.left == 500 and e.n == 5 and e.low == 400 and e.high == 600, "five waits: the middle one, and the usual range")
e = est(550)
check(e.left == 50 and e.n == 2, "waited 550 s: only the longer ones count")
check(est(800).left is None, "longer than all: longer than usual")
ex('NS.db.bgWaits = {}')
for _ in range(3): add(20 * 86400, 1200)
add(600, 300)
check(est(0).left == 300, "tonight's wait counts more than three old ones")
ex('NS.db.bgWaits = {}')
add(31 * 86400, 1200)
check(est(0) is None, "older than 30 days: not used")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("queue wait:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
