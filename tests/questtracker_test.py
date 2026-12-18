# Hide the objective tracker – off unless ticked. On: the game's All Objectives list hidden, and hidden again each
# time the game shows it. In a fight only see-through (hiding it lays out the game's right-hand frames, where the arena
# and boss frames hang), hidden after it. Shown in Edit Mode and when the switch goes off. In the settings, the setup
# guide, What's new and the README.
import sys
from harness import load, errors, ui_source, ROOT

STUBS = r'''
COMBAT = false
function InCombatLockdown() return COMBAT end
function hooksecurefunc(a, b, c)
    if type(a) == "table" then
        local old = a[b]
        a[b] = function(...) local r = { old(...) } c(...) return unpack(r) end
    else
        local old = _G[a]
        _G[a] = function(...) local r = { old(...) } b(...) return unpack(r) end
    end
end
ObjectiveTrackerFrame = CreateFrame("Frame", "ObjectiveTrackerFrame", UIParent)
ObjectiveTrackerFrame:SetAlpha(1)
ObjectiveTrackerFrame:Show()
EditModeManagerFrame = { active = false }
function EditModeManagerFrame:IsEditModeActive() return self.active end
function EditModeManagerFrame:EnterEditMode() self.active = true; ObjectiveTrackerFrame:Show() end
function EditModeManagerFrame:ExitEditMode() self.active = false end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

OT = 'ObjectiveTrackerFrame'
check(ev('NS.db.questTrackerHide') is None and ev(OT + ':IsShown()'), "off unless ticked: the game's tracker left alone")
# on
ex('NS.QuestZones.SetTracker(true)')
check(not ev(OT + ':IsShown()'), "ticked: the tracker hidden")
ex(OT + ':Show()')
check(not ev(OT + ':IsShown()'), "…the game shows it again: hidden again")
ex('fire("PLAYER_ENTERING_WORLD", false, true)')
check(not ev(OT + ':IsShown()'), "…a /reload or a new zone: still hidden")
# in a fight: see-through only, hidden after
ex('COMBAT = true; ' + OT + ':Show()')
check(ev(OT + ':IsShown()') and ev(OT + ':GetAlpha()') == 0, "in a fight the game shows it: not hidden, only see-through")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(not ev(OT + ':IsShown()') and ev(OT + ':GetAlpha()') == 1, "…the fight over: hidden, its alpha whole again")
# Edit Mode
ex('EditModeManagerFrame:EnterEditMode()')
check(ev(OT + ':IsShown()') and ev(OT + ':GetAlpha()') == 1, "Edit Mode: shown, so it can still be placed")
ex('EditModeManagerFrame:ExitEditMode()')
check(not ev(OT + ':IsShown()'), "…Edit Mode closed: hidden again")
# off again
ex('NS.QuestZones.SetTracker(false)')
check(ev(OT + ':IsShown()') and ev(OT + ':GetAlpha()') == 1, "switched off: shown again")
ex(OT + ':Hide(); ' + OT + ':Show()')
check(ev(OT + ':IsShown()'), "…the game shows it: left shown")
# switched off in a fight while see-through
ex('NS.QuestZones.SetTracker(true); COMBAT = true; ' + OT + ':Show()')
ex('NS.QuestZones.SetTracker(false)')
check(ev(OT + ':GetAlpha()') == 1, "switched off in a fight: whole again at once")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev(OT + ':IsShown()') and ev(OT + ':GetAlpha()') == 1, "…after it: still shown")
# hidden by the game (nothing to track): nothing to do, nothing shown by WatchX
ex('NS.QuestZones.SetTracker(true); NS.QuestZones.SetTracker(false); ' + OT + ':Hide(); NS.QuestZones.SetTracker(true); NS.QuestZones.SetTracker(false)')
check(not ev(OT + ':IsShown()'), "hidden by the game: WatchX never shows it")

src = ui_source()
guide = open(ROOT + "/SetupGuide.lua", encoding="utf-8").read()
news = open(ROOT + "/WhatsNew.lua", encoding="utf-8").read()
check('"Hide the objective tracker"' in src and "questTrackerHide" in src, "in the settings")
check('"Hide the objective tracker"' in guide and "questTrackerHide" in guide, "in the setup guide")
check('{ "Hide the objective tracker"' in news, "in What's new")
check("Hide the objective tracker" in open(ROOT + "/README.md", encoding="utf-8").read(), "in the README")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("quest tracker:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
