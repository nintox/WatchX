# The battleground's enemy team under the PvP planner bar (Settings > Battlegrounds, off unless ticked): where the
# Enemies list is hidden in a battleground, the enemy team hangs 1 px under the planner bar, as wide and as big as it,
# and follows it when the bar moves. Measured, not hung on it (its rows are secure buttons), and only out of a fight.
# Its own spot and size again when it's off, the bar is hidden or the Enemies list shows. And it has the Enemies
# list's look: the title in its font, the count in the accent colour, rows of 17 px, 1 px apart.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }
function GetInstanceInfo() return unpack(INST) end
INSIDE = "pvp"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
SCORES = {}
GetNumBattlefieldScores = function() return #SCORES end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SCORES[i] end
RequestBattlefieldScoreData = function() end
COMBAT = false
function InCombatLockdown() return COMBAT end
UnitLevel = function() return 60 end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.db.nearby = true; NS.db.nearbyNoBG = true; NS.db.planBar = true; NS.db.bgEnemies = true')
ex('fire("PLAYER_ENTERING_WORLD"); tick(1, 0.2)')
ex('NS.BGE.Test(); if NS.RefreshPlanBar then NS.RefreshPlanBar() end; tick(1, 0.2)')
check(ev('WatchXBGEnemies ~= nil and WatchXBGEnemies:IsShown()'), "in Warsong Gulch: the enemy team list")
check(ev('WatchXPlanBar ~= nil and WatchXPlanBar:IsShown()'), "…and the PvP planner bar")
check(not ev('WatchXNearby ~= nil and WatchXNearby:IsShown()'), "…the Enemies list hidden in battlegrounds")
# the look: the Enemies list's
check(ev('select(2, NS.BGE.rows[1]:GetPoint(1)) == WatchXBGEnemies') and ev('NS.BGE.RH') == 17 and ev('NS.BGE.GAP') == 1 and ev('NS.BGE.TOP') == 22,
      "the Enemies list's look: rows of 17 px, 1 px apart, under a 22 px title line")
check(ev('NS.BGE.rows[1]:GetNumPoints()') == 2, "…rows as wide as the list (left and right)")
A = ev('NS.C.accent[1]')
check(abs(ev('(WatchXBGEnemies.count:GetTextColor())') - A) < 0.01, "…the count in the accent colour")
# off unless ticked: its own spot
check(not ev('WatchXBGEnemies.onBar'), "off unless ticked: in its own spot")
w0 = ev('WatchXBGEnemies:GetWidth()')
# ticked: under the bar
ex('WatchXPlanBar:SetScale(1.2); WatchXPlanBar:SetWidth(206); NS.BGE.SetOnBar(true)')
check(ev('WatchXBGEnemies.onBar') is True, "ticked: under the PvP planner bar")
p = ev('{ WatchXBGEnemies:GetPoint(1) }')
check(p[1] == "TOPLEFT" and p[3] == "BOTTOMLEFT" and ev('select(2, WatchXBGEnemies:GetPoint(1)) == UIParent'),
      "…put at the bar's spot on the screen, not hung on it (%s %s)" % (p[1], p[3]))
check(ev('WatchXBGEnemies:GetWidth()') == 206 and ev('WatchXBGEnemies:GetScale()') == 1.2, "…as wide and as big as the bar")
# the bar dragged in Unlock bars: it follows
ex('NS.BGE.fr:ClearAllPoints(); NS.BGE.fr.onBar = true; WatchXPlanBar:GetScript("OnDragStart")(WatchXPlanBar)')
ex('NS.StartMove(); WatchXPlanBar:GetScript("OnDragStart")(WatchXPlanBar); WatchXPlanBar:GetScript("OnDragStop")(WatchXPlanBar); NS.StopMove()')
check(ev('WatchXBGEnemies:GetNumPoints()') >= 1 and ev('(WatchXBGEnemies:GetPoint(1))') == "TOPLEFT", "the bar moved: the list follows it")
# in a fight: never moved
ex('COMBAT = true; NS.BGE.SetOnBar(false)')
check(ev('WatchXBGEnemies.onBar') is True, "switched off in a fight: it waits (its rows are secure)")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(1, 0.2)')
check(not ev('WatchXBGEnemies.onBar') and ev('WatchXBGEnemies:GetWidth()') == w0, "…after it: back in its own spot, its own width")
# the Enemies list shown in battlegrounds: nothing to take the place of
ex('NS.BGE.SetOnBar(true); NS.db.nearbyNoBG = false; fire("PLAYER_ENTERING_WORLD"); tick(1, 0.2)')
if ev('WatchXNearby ~= nil and WatchXNearby:IsShown()'):
    check(not ev('WatchXBGEnemies.onBar'), "the Enemies list shown there: the enemy team keeps its own spot")
ex('NS.db.nearbyNoBG = true; fire("PLAYER_ENTERING_WORLD"); tick(1, 0.2)')
# the bar hidden: its own spot
ex('NS.db.planBar = false; NS.RefreshPlanBar(); tick(1, 0.2)')
check(not ev('WatchXBGEnemies.onBar'), "the planner bar hidden: its own spot")
# settings, guide, What's new, README
ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"Under the PvP planner bar"' in ui and "bgEnemiesOnBar" in ui, "in Settings > Battlegrounds")
check('"Enemy team under the planner bar"' in open(ROOT + "SetupGuide.lua", encoding="utf-8").read(), "in the setup guide")
check('{ "Enemy team under the planner bar"' in open(ROOT + "WhatsNew.lua", encoding="utf-8").read(), "in What's new")
check("hang under the PvP planner bar" in open(ROOT + "README.md", encoding="utf-8").read(), "in the README")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("bg on bar:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
