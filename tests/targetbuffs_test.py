# The magic buffs on your target (PlateBox.lua): off to begin with; one of the game's containers, on "target", moved
# onto the nameplate of the enemy player you have targeted, over the potions and cooldowns. The game fills it.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.potionPlate, NS.db.plateBuffs = false, false
TGT = nil   -- your target: { its plate, a player, an enemy }
P1, P2 = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
local oE, oP = UnitExists, UnitIsPlayer
UnitExists = function(u) if u == "target" then return TGT ~= nil end return oE(u) end
UnitIsPlayer = function(u) if u == "target" then return TGT ~= nil and TGT[2] end return oP(u) end
UnitIsEnemy = function(a, u) return u == "target" and TGT ~= nil and TGT[3] end
UnitCanAttack = UnitIsEnemy
UnitFactionGroup = function() return "Alliance" end
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TGT then return TGT[1] end end
C_NamePlate.GetNamePlates = function() return {} end
C_Secrets = { GetSpellAuraSecrecy = function() return 2 end }
C_AddOns = C_AddOns or {}; C_AddOns.LoadAddOn = function() return true end
MADE = {}
local oCF = CreateFrame
CreateFrame = function(kind, name, parent, tmpl)
    local f = oCF(kind, name, parent, tmpl)
    if kind == "AuraContainer" then
        f.SetUnit = function(self, u) self.unit = u end
        f.SetEnabled, f.SetAuraGroupEnabled, f.SetAuraGroupCandidateFilters = function() end, function() end, function() end
        f.SetAuraGroupLayout = function(self, _, l) self.lay = l end
        f.AddAuraGroup = function(self, key, filter, o) if key == "wxmagic" then MADE[#MADE + 1] = self; self.o, self.early = o, self:IsShown() end end
        local oS = f.Show; f.Show = function(self) self.reads = (self.reads or 0) + 1; oS(self) end
    end
    return f
end
function UP() local c = NS.TargetBuffs.box return c ~= nil and c:IsShown() and c:GetParent() or nil end
''')
ex('fire("PLAYER_ENTERING_WORLD"); tick(1.5); TGT = { P1, true, true }; fire("PLAYER_TARGET_CHANGED")')
check(ev('#MADE') == 0, "off to begin with: nothing made")
ex('NS.db.targetMagic = true; NS.TargetBuffs.Paint()')
check(ev('#MADE == 1 and UP() == P1 and MADE[1].unit') == "target" and not ev('MADE[1].early'), "on: the game's container on your target's nameplate")
check(ev('MADE[1].o.candidateFilters.includeDispelTypes.Magic and MADE[1].o.candidateFilters.maxDuration == nil and MADE[1].o.maxFrameCount') == 8, "…magic buffs of any length, 8 at most")
check(abs(ev('MADE[1]:GetScale() * NS.PlateBox.BASE') - 20) < 0.01, "…20 big")
top = ev('''(function() local PL, L = NS.PlateLayout, NS.PlateLayout.Get("cds") local _, py = PL.PointXY(L.p) return py + L.y + L.s / 2 - PL.BAR_TOP - PL.BAR_H / 2 end)()''')
check(ev('select(5, MADE[1]:GetPoint()) * MADE[1]:GetScale()') >= top, "…over the potions and cooldowns, not on them")
ex('COMBAT = true; R = MADE[1].reads; TGT = { P2, true, true }; fire("PLAYER_TARGET_CHANGED")')
check(ev('UP() == P2 and MADE[1].reads == R + 1 and #MADE == 1'), "another target, in a fight too: moved onto its plate and read afresh")
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate9")')
check(ev('MADE[1].reads == R + 1'), "someone else's plate comes up: left alone")
ex('TGT[1] = nil; fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('UP() == nil'), "your target's plate gone and given to another: hidden")
ex('TGT[1] = P1; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('UP() == P1'), "…its plate back: there again")
ex('TGT = { P1, true, false }; UnitFactionGroup = function() return "Alliance" end; fire("PLAYER_TARGET_CHANGED")')
check(ev('UP() == nil'), "a friend: none")
ex('TGT = { P1, false, true }; fire("PLAYER_TARGET_CHANGED")')
check(ev('UP() == nil'), "a mob: none")
ex('TGT = nil; fire("PLAYER_TARGET_CHANGED")')
check(ev('UP() == nil'), "no target: none")
ex('COMBAT = false; TGT = { P1, true, true }; NS.db.targetMagicSize = 32; NS.db.targetMagicY = 12; Y0 = NS.TargetBuffs.Y(); NS.TargetBuffs.Paint()')
check(abs(ev('MADE[1]:GetScale() * NS.PlateBox.BASE') - 32) < 0.01 and ev('(function() NS.db.targetMagicY = nil; return Y0 - NS.TargetBuffs.Y() end)()') == 12, "its size, and up or down")
ex('NS.db.targetMagic = nil; NS.TargetBuffs.Paint()')
check(ev('UP() == nil'), "switched off: gone")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("targetbuffs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
