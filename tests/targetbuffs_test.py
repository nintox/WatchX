# Their buffs on top (PlateBox.lua): off to begin with; one of the game's containers on each enemy player's nameplate,
# pointed at its unit, in a row over their debuffs (over the potions and cooldowns when those stand there). Every buff,
# or only the magic ones; on every enemy, or only on your target. The game fills it; with every buff on every enemy,
# the game's own two buff icons on them go.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
LATER = NS.PlateBox.Later; NS.PlateBox.Later = function(_, fn) fn() end   -- (made at once here; one a frame: plateboxbg_test)
NS.db.potionPlate, NS.db.plateBuffs = false, false
-- the plates: token -> { its plate, a player, an enemy }
U = {}
TGT = nil   -- your target's token
local function plate(tok, player, enemy)
    local p = CreateFrame("Frame", nil, UIParent)
    p.namePlateUnitToken = tok
    U[tok] = { p, player, enemy }
    return p
end
P1, P2, P3 = plate("nameplate1", true, true), plate("nameplate2", true, true), plate("nameplate3", false, true)
P4 = plate("nameplate4", true, false)
local function who(u) if u == "target" then u = TGT end return u and U[u] end
local oE, oP = UnitExists, UnitIsPlayer
UnitExists = function(u) if who(u) then return true end return oE(u) end
UnitIsPlayer = function(u) local w = who(u) if w then return w[2] end return oP(u) end
UnitIsEnemy = function(a, u) local w = who(u) return w ~= nil and w[3] end
UnitCanAttack = UnitIsEnemy
UnitFactionGroup = function() return "Alliance" end
C_NamePlate.GetNamePlateForUnit = function(u) local w = who(u) return w and w[1] end
C_NamePlate.GetNamePlates = function() return { P1, P2, P3, P4 } end
C_Secrets = { GetSpellAuraSecrecy = function() return 2 end }
C_AddOns = C_AddOns or {}; C_AddOns.LoadAddOn = function() return true end
MADE = {}
Enum = Enum or {}; Enum.CustomAuraButtonDispelTypeTextureStyle = { CustomAsset = 3 }
CreateColor = CreateColor or function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
-- one of the game's aura buttons, as it hands it to WatchX: what it's told to show by dispel type
function BUTTON()
    local b = CreateFrame("Frame", nil, UIParent)
    b.AddDispelTypeTexture = function(self, tex, o) self.dispel = { tex = tex, o = o } end
    b.AddAuraShownAnimation = function(self, ag) self.anim = ag end
    return b
end
AnchorUtil = { FlowLayoutAxis = { Horizontal = "H", Vertical = "V" }, FlowDirection = { Left = "L", Right = "R", Up = "U", Down = "D" } }
local oCF = CreateFrame
CreateFrame = function(kind, name, parent, tmpl)
    local f = oCF(kind, name, parent, tmpl)
    if kind == "AuraContainer" then
        f.groups, f.on = {}, {}
        f.SetUnit = function(self, u) self.unit = u end
        f.SetEnabled, f.SetAuraGroupCandidateFilters = function() end, function() end
        f.SetAuraGroupEnabled = function(self, k, v) self.on[k] = v end
        f.SetAuraGroupLayout = function(self, _, l) self.lay = l end
        f.AddAuraGroup = function(self, key, filter, o)
            if key == "wxtop" then MADE[#MADE + 1] = self end
            self.groups[key] = { filter = filter, o = o }
            self.early = self.early or self:IsShown()
        end
        f.SetFlowLayoutAxis = function(self, a) self.axis = a end
        f.SetFlowLayoutAnchorPoint = function(self, a) self.corner = a end
        f.SetFlowLayoutGrowthDirection = function(self, a, b) self.grow = a .. b end
        f.SetFlowLayoutMaximumLineSize = function(self, v) self.line = v end
        local oS = f.Show; f.Show = function(self) self.reads = (self.reads or 0) + 1; oS(self) end
    end
    return f
end
-- the container shown on a plate, and its unit
function ON(p) local c = NS.TargetBuffs.boxes[p] return c and c:IsShown() and c:GetParent() == p and c or nil end
function SHOWN() local n = 0 for _, p in ipairs({ P1, P2, P3, P4 }) do if ON(p) then n = n + 1 end end return n end
''')
ex('fire("PLAYER_ENTERING_WORLD"); tick(1.5); TGT = "nameplate1"; fire("PLAYER_TARGET_CHANGED"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('#MADE') == 0, "off to begin with: nothing made")

ex('NS.db.targetMagic = true; NS.TargetBuffs.Paint()')
check(ev('ON(P1) ~= nil and ON(P2) ~= nil and ON(P1).unit') == "nameplate1" and ev('ON(P2).unit') == "nameplate2",
      "on: on every enemy player's nameplate, pointed at its unit")
check(ev('ON(P3) == nil and ON(P4) == nil'), "…not on a mob's, not on a friend's")
c = 'ON(P1)'
check(ev(c + '.groups.wxtop.filter') == "HELPFUL" and ev(c + '.groups.wxtop.o.candidateFilters') is None and ev(c + '.groups.wxtop.o.maxFrameCount') == 16,
      "…every buff, 16 at most")
check(ev(c + '.corner') == "BOTTOMLEFT" and ev(c + '.grow') == "RU" and abs(ev(c + '.line') - (6 * 32 + 5 * 3 / (20 / 32) + 0.5)) < 0.01,
      "…from the bar's left growing right, 6 in a row, the next row over it")
check(ev(c + '.on.wxtop') is True and ev(c + '.groups.wxmagic == nil'), "…the every-buff group on, the magic one not made till it's picked")
check(not ev('MADE[1].early'), "…its groups before it was first shown")
ex('B = BUTTON(); ON(P1).groups.wxtop.o.initializeFrame(B)')
check(ev('B.dispel ~= nil and B.dispel.o.customDispelAssetMap.Magic ~= nil and B.dispel.o.customDispelAssetMap.Poison == nil')
      and ev('B.dispel.o.showWhenHelpful') is True and ev('B.dispel.o.showWithoutDispelType') is False,
      "…a glow the game shows on a buff a dispel or purge takes (Magic), none on the others")
check(ev('B.wxDispel ~= nil and B.wxDispel:IsShown() and B.anim ~= nil'), "…pulsing while it shows, on to begin with")
check(abs(ev(c + ':GetScale() * NS.PlateBox.BASE') - 20) < 0.01, "…20 big")
check(ev('NS.TargetBuffs.HidesGame()') is True, "…the game's own two buff icons go")
top = ev('''(function() local PL, L = NS.PlateLayout, NS.PlateLayout.Get("cds") local _, py = PL.PointXY(L.p) return py + L.y + L.s / 2 - PL.BAR_TOP - PL.BAR_H / 2 end)()''')
check(ev('select(5, ' + c + ':GetPoint()) * ' + c + ':GetScale()') >= top, "…over the potions and cooldowns, not on them")
ex('for _, n in ipairs({ "pots", "cds" }) do local L = NS.PlateLayout.Get(n); NS.PlateLayout.Set(n, { p = "RIGHT", x = 60, y = 0, s = L.s, g = "r" }) end')
check(abs(ev('select(5, ON(P1):GetPoint()) * ON(P1):GetScale()')) < 0.01, "…with them moved off the top: right over the plate's top, the debuffs under it")

ex('COMBAT = true; P5 = CreateFrame("Frame", nil, UIParent); P5.namePlateUnitToken = "nameplate5"; U.nameplate5 = { P5, true, true }; fire("NAME_PLATE_UNIT_ADDED", "nameplate5")')
check(ev('ON(P5) ~= nil and ON(P5).unit') == "nameplate5", "a new enemy in a fight: a ready one moved onto their plate")
ex('U.nameplate2 = { P2, false, true }; R = ON(P2).reads; fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('ON(P2) == nil'), "a plate given to a mob: hidden")
ex('U.nameplate2 = { P2, true, true }; fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('ON(P2) ~= nil and ON(P2).reads') == ev('R') + 1, "…an enemy on it again: shown and read afresh")
ex('COMBAT = false')

ex('NS.db.topBuffsMagic = true; NS.TargetBuffs.Paint()')
check(ev('ON(P1).on.wxmagic') is True and ev('ON(P1).on.wxtop') is False, "only magic ones: the magic group on, the other off")
check(ev('ON(P1).groups.wxmagic.o.candidateFilters.includeDispelTypes.Magic') is True, "…magic by the game's own filter")
check(ev('NS.TargetBuffs.HidesGame()') is False, "…the game's own two kept")

ex('NS.db.topBuffsGlow = false; NS.TargetBuffs.Paint()')
check(not ev('B.wxDispel:IsShown()'), "no glow, if so")
ex('NS.db.topBuffsGlow = nil; NS.TargetBuffs.Paint()')
check(ev('B.wxDispel:IsShown()'), "…and back")
ex('NS.db.topBuffsMagic = nil; NS.db.topBuffsTarget = true; NS.TargetBuffs.Paint()')
check(ev('ON(P1) ~= nil and ON(P2) == nil and SHOWN()') == 1, "only on your target: on your target's plate alone")
ex('COMBAT = true; TGT = "nameplate2"; fire("PLAYER_TARGET_CHANGED")')
check(ev('ON(P2) ~= nil and ON(P1) == nil and SHOWN()') == 1, "…another target, in a fight too: moved with it")
ex('TGT = "nameplate4"; fire("PLAYER_TARGET_CHANGED")')
check(ev('SHOWN()') == 0, "…a friend targeted: none")
ex('TGT = nil; fire("PLAYER_TARGET_CHANGED")')
check(ev('SHOWN()') == 0, "…no target: none")
ex('COMBAT = false; NS.db.topBuffsTarget = nil')

ex('NS.PlateLayout.Set("top", { p = "TOP", x = 40, y = 60, s = 32, g = "r", m = true })')
pt = ev('{ ON(P1):GetPoint() }')
check(abs(ev('ON(P1):GetScale() * NS.PlateBox.BASE') - 32) < 0.01 and pt[1] == "BOTTOMLEFT" and pt[3] == "TOP" and abs(pt[4] - 24) < 0.01 and abs(pt[5] - 6) < 0.01,
      "moved and sized in the editor: there on every plate, growing to the right %s" % ([pt[i] for i in (1, 3, 4, 5)],))
ex('P1.UnitFrame = { healthBar = CreateFrame("Frame", nil, P1) }; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
pt = ev('{ ON(P1):GetPoint() }')
check(ev('select(2, ON(P1):GetPoint()) == P1.UnitFrame.healthBar') and pt[1] == "BOTTOMLEFT" and pt[3] == "TOP" and abs(pt[4] - 24) < 0.01 and abs(pt[5] - 44) < 0.01,
      "…hung from the plate's own health bar, as WatchX's icons are (its width the game's) %s" % ([pt[i] for i in (1, 3, 4, 5)],))
ex('NS.db.topBuffsRow = 4; NS.TargetBuffs.Paint()')
check(abs(ev('ON(P1).line') - (4 * 32 + 3 * 3 + 0.5)) < 0.01, "…4 in a row, if so")
ex('NS.db.topBuffsRow = nil; NS.PlateLayout.Set("top", { p = "TOP", x = 0, y = 60, s = 32, g = "l", m = true })')
check(ev('ON(P1).corner') == "BOTTOMRIGHT" and ev('ON(P1).grow') == "LU" and ev('(ON(P1):GetPoint())') == "BOTTOMRIGHT", "…grown to the left: from its right")
ex('P1.UnitFrame = nil')
ex('NS.PlateLayout.Set("top", nil)')
check(abs(ev('select(5, ON(P1):GetPoint()) * ON(P1):GetScale()')) < 0.01, "…back to normal: right over the plate's top again")
ex('NS.db.targetMagic = nil; NS.TargetBuffs.Paint()')
check(ev('SHOWN()') == 0 and ev('NS.TargetBuffs.HidesGame()') is False, "switched off: gone, the game's own back")

import os
here = os.path.dirname(os.path.abspath(__file__))
ui = open(os.path.join(here, "..", "UI.lua"), encoding="utf-8").read()
check('check("Their buffs on top"' in ui and 'check("  Only those that can be dispelled"' in ui and 'check("  A glow on those that can be dispelled"' in ui and 'check("  Only on your target"' in ui
      and "ns.TargetBuffs.HidesGame()" in ui and "targetMagicSize" not in ui, "the settings, and the game's own buffs hidden with it; no steppers (dragged now)")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("targetbuffs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
