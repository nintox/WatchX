# Settings > Nameplates: "Hide the game's buffs on enemy players" – the game's own buff icons left of an enemy player's
# health bar (an Arcane Intellect …) at alpha 0; mobs and friends keep theirs; a plate used for someone else gets them
# back; WatchX never touches what it didn't hide.
import sys
from harness import load, errors

STUBS = r'''
PLATE = CreateFrame("Frame", nil, UIParent); PLATE.UnitFrame = CreateFrame("Frame", nil, PLATE)
PLATE.UnitFrame.healthBar = CreateFrame("StatusBar", nil, PLATE.UnitFrame)
PLATE.UnitFrame.AurasFrame = CreateFrame("Frame", nil, PLATE.UnitFrame)
BUFFS = CreateFrame("Frame", nil, PLATE.UnitFrame.AurasFrame); PLATE.UnitFrame.AurasFrame.BuffListFrame = BUFFS
DEBUFFS = CreateFrame("Frame", nil, PLATE.UnitFrame.AurasFrame); PLATE.UnitFrame.AurasFrame.DebuffListFrame = DEBUFFS
C_NamePlate.GetNamePlateForUnit = function(u) if u == "nameplate1" then return PLATE end end
PLAYER, ENEMY = true, true
function UnitIsPlayer(u) if u == "nameplate1" then return PLAYER end return u == "player" end
function UnitIsEnemy(a, u) return u == "nameplate1" and ENEMY end
function UnitCanAttack(a, u) return u == "nameplate1" and ENEMY end
function UnitClass(u) if u == "nameplate1" then return "Paladin", "PALADIN" end return "Mage", "MAGE" end
function UnitName(u) if u == "nameplate1" then return "Fans", nil end if u == "player" then return "Rikerud", nil end end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.db.plateIcons = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); tick(0.5)')
check(ev('BUFFS:GetAlpha()') == 1, "off (to start): the game's buffs stay")
ex('NS.db.plateHideBuffs = true; NS.UpdatePlates()')
check(ev('BUFFS:GetAlpha()') == 0, "on: hidden on an enemy player")
check(ev('DEBUFFS:GetAlpha()') == 1, "their debuffs stay")
# the plate used for a mob next: they come back
ex('fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); PLAYER = false; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('BUFFS:GetAlpha()') == 1, "the plate on a mob next: its buffs show")
# a friendly player: stay
ex('fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); PLAYER, ENEMY = true, false; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('BUFFS:GetAlpha()') == 1, "a friendly player: their buffs show")
# an enemy player again, then switched off: back
ex('fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); ENEMY = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('BUFFS:GetAlpha()') == 0, "an enemy player again: hidden")
ex('NS.db.plateHideBuffs = false; NS.UpdatePlates()')
check(ev('BUFFS:GetAlpha()') == 1, "switched off: back at once")
# what WatchX didn't hide, it leaves alone (another addon's alpha)
ex('BUFFS:SetAlpha(0.5); NS.UpdatePlates()')
check(ev('BUFFS:GetAlpha()') == 0.5, "never touches an alpha it didn't set")
# a plate without the game's aura lists (an older client, another nameplate addon): nothing happens
ex('PLATE.UnitFrame.AurasFrame = nil; NS.db.plateHideBuffs = true; NS.UpdatePlates()')
check(ev('BUFFS:GetAlpha()') == 0.5, "no aura lists: nothing done, no error")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("plate buffs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
