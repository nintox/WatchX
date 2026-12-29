# Seals (Seals.lua): a paladin's seal as an icon of its own, drawn by the game's AuraContainer (told only the seals), and
# "No seal" under it in a fight; without the container WatchX shows what it can read and claims nothing; other classes: none.
import sys
from harness import load, errors
STUBS = r'''
function UnitClass() return "Class", CLASS or "PALADIN" end
C_AddOns = C_AddOns or {}
C_AddOns.LoadAddOn = function() return true end
local oCF = CreateFrame
CreateFrame = function(kind, name, parent, tmpl)
    if kind == "AuraContainer" and NOBOX then error("no such frame") end
    local f = oCF(kind, name, parent, tmpl)
    if kind == "AuraContainer" then
        f.SetUnit = function(self, u) self.unit = u end
        f.AddAuraGroup = function(self, key, filter, o)
            local b = oCF("Button", nil, self)
            b.SetIcon = function(_, t) self.gotIcon = t end
            if key == "wxseals" then SEALBOX, FILTER, IDS = self, filter, o.candidateFilters.includeSpellIDs end
            o.initializeFrame(b)
        end
    end
    return f
end
'''
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

lua, ex, ev = load(STUBS)
N = 'WatchXSeals.none:IsShown()'
check(ev('WatchXSeals ~= nil and SEALBOX ~= nil and SEALBOX.unit == "player" and FILTER == "HELPFUL"'), "a paladin: the game's container, your buffs")
check(ev('IDS[20375] and IDS[20154] and IDS[1311649] and not IDS[1044]'), "...only the seals")
check(ev('SEALBOX.gotIcon ~= nil'), "...its picture drawn in WatchX's icon")
check(not ev(N), "out of a fight: no warning")
ex('COMBAT = true; fire("PLAYER_REGEN_DISABLED")')
check(ev(N), "a fight: No seal, under the game's icon")
ex('NS.db.sealNone = false; NS.Seals.Update()')
check(not ev(N), "...switched off: none")
ex('NS.db.sealNone = nil; COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(not ev(N), "the fight over: gone")
check(ev('SEALBOX:GetAlpha()') == 1, "out of a fight: the seal still shows")
ex('NS.db.sealFight = true; NS.Seals.Update()')
check(ev('SEALBOX:GetAlpha()') == 0, "Only in a fight: hidden out of one")
ex('COMBAT = true; fire("PLAYER_REGEN_DISABLED")')
check(ev('SEALBOX:GetAlpha()') == 1, "...shown in one")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); NS.db.sealFight = nil; NS.Seals.Update()')
ex('NS.SealMove(true); NS.Seals.preview = true; NS.Seals.Update()')
check(ev('WatchXSeals.own:IsShown()'), "the page open: an example")
ex('NS.db.sealTime = false; NS.Seals.Update()')
check(ev('not WatchXSeals.own.face.time:IsShown() and WatchXSeals.own.face.name:IsShown()'), "Seconds left off: no number, the name stays")
ex('NS.db.sealTime = nil; NS.Seals.Update()')
check(ev('WatchXSeals.own.face.time:IsShown()'), "...on again")
ex('NS.Seals.preview = nil; NS.SealMove(false)')
check(not ev('WatchXSeals.own:IsShown()'), "...closed: gone")
check(len(errors(ev)) == 0, "no Lua errors " + str(errors(ev)[:1])[:300])

lua, ex, ev = load("NOBOX = true\n" + STUBS)
ex('COMBAT = true; fire("PLAYER_REGEN_DISABLED")')
check(not ev(N), "no container: nothing claimed in a fight")
check(len(errors(ev)) == 0, "no Lua errors " + str(errors(ev)[:1])[:300])

lua, ex, ev = load('CLASS = "MAGE"\n' + STUBS)
check(ev('WatchXSeals == nil and WatchXSealOptions == nil'), "a mage: nothing made")

print("seals:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
