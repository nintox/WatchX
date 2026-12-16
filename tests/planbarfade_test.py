# The PvP planner bar on top of the Enemies list follows the list: as faded as it (no enemy near a while, a dungeon or
# raid where the list is faded), and away in a dungeon or raid where the list hides (Hide in dungeons / Hide in raids).
# Off the list it's its own: full, and shown everywhere. Unlock bars: shown and full to move.
import sys
from harness import load, errors

lua, ex, ev = load('''
function UnitLevel(u) return 60 end
INST = "none"
function IsInInstance() return INST ~= "none", INST end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def a(): return round(ev('WatchXPlanBar:GetAlpha()'), 3)
def la(): return round(ev('WatchXNearby:GetAlpha()'), 3)

ex('''NS.db.nearby = true; NS.db.nearbyQuiet = 0.6
local now = time()
NS.nearby["Neil-X"] = { key = "Neil-X", name = "Neil Goldman", first = "Neil", class = "PRIEST", level = 55, last = now, firstSeen = now - 60 }
NS.db.planBar = true; NS.db.nearbyAttach = false; NS.RefreshPlanBar(); NS.RefreshUI(); NS.RefreshNearby()''')
check(ev('WatchXPlanBar:IsShown()') and a() == 1, "the planner bar on its own: full")
ex('NS.SetPlanBarOnList(true); NS.RefreshUI(); NS.RefreshNearby()')
check(a() == la() == 1, "on the list, an enemy near: both full")
# no enemy near a while: the list quiet, the bar with it
ex('NS.nearby["Neil-X"].last = time() - 120; NS.RefreshUI(); NS.RefreshNearby()')
check(la() == 0.6 and a() == 0.6, "no enemy near: the bar as faded as the list (%s, %s)" % (a(), la()))
# a dungeon: the list faded there (as standard), the bar too
ex('INST = "party"; NS.RefreshUI(); NS.RefreshNearby(); NS.RefreshPlanBar()')
check(ev('WatchXPlanBar:IsShown()') and a() == la() and a() < 0.6, "in a dungeon: faded as the list is (%s, %s)" % (a(), la()))
# Hide in dungeons: away with the list
ex('NS.db.nearbyHideDungeon = true; NS.RefreshUI(); NS.RefreshNearby(); NS.RefreshPlanBar()')
check(not ev('WatchXPlanBar:IsShown()'), "Hide in dungeons: the bar away too")
ex('INST = "raid"; NS.RefreshUI(); NS.RefreshNearby(); NS.RefreshPlanBar()')
check(ev('WatchXPlanBar:IsShown()'), "a raid, Hide in raids off: shown (faded)")
ex('NS.db.nearbyHideRaid = true; NS.RefreshUI(); NS.RefreshNearby(); NS.RefreshPlanBar()')
check(not ev('WatchXPlanBar:IsShown()'), "Hide in raids: the bar away too")
# Unlock bars: shown and full to move
ex('NS.StartMove(); tick(0.2, 0.1); NS.RefreshUI(); NS.RefreshNearby()')
check(ev('WatchXPlanBar:IsShown()') and a() == 1, "Unlock bars: shown, full, to move")
ex('NS.StopMove(); tick(0.2, 0.1); NS.RefreshUI(); NS.RefreshNearby()')
check(not ev('WatchXPlanBar:IsShown()'), "…locked again in the raid: away")
# a battleground: the list's own choice there isn't the bar's
ex('INST = "pvp"; NS.RefreshUI(); NS.RefreshNearby(); NS.RefreshPlanBar()')
check(ev('WatchXPlanBar:IsShown()'), "a battleground: the bar shown (your games to go)")
# off the list: its own, full, shown in a raid
ex('INST = "raid"; NS.RefreshUI(); NS.RefreshNearby(); NS.SetPlanBarOnList(false); NS.RefreshUI(); NS.RefreshNearby()')
check(ev('WatchXPlanBar:IsShown()') and a() == 1, "off the list: its own again, full, in a raid too")
# the list off: the bar on it not faded by it
ex('INST = "none"; NS.SetPlanBarOnList(true); NS.db.nearby = false; NS.RefreshUI(); NS.RefreshNearby()')
check(ev('WatchXPlanBar:IsShown()') and a() == 1, "the Enemies list off: the bar full")
check(not errors(ev), "no errors (%s)" % errors(ev)[:3])
if fails:
    print("%d FAILED" % len(fails)); raise SystemExit(1)
print("all planner bar fade checks passed")
