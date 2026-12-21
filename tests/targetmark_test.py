# Target mark (TargetMark.lua): your target's nameplate easy to see when you tab – each mark its own switch (a frame
# round the health bar, arrows at its sides, a glow, a mark over the name, the others faded, yours bigger), any
# together; one colour and one size; arrows' distance, mark's height, how faint, how big. Only on what you can attack
# (Test: anything). The bigger plate is the game's own scale, put back when off, never changed in a fight.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
TARGET, HOSTILE = true, true
local oE, oA = UnitExists, UnitCanAttack
UnitExists = function(u) if u == "target" then return TARGET end return oE(u) end
UnitCanAttack = function(a, u) if u == "target" then return HOSTILE end return oA(a, u) end
local function NewPlate()
    local p = CreateFrame("Frame", nil, UIParent)
    p.UnitFrame = CreateFrame("Frame", nil, p)
    p.UnitFrame.healthBar = CreateFrame("StatusBar", nil, p.UnitFrame)
    p.UnitFrame.healthBar.__w, p.UnitFrame.healthBar.__h = 206, 12
    p.UnitFrame.healthBar:SetFrameLevel(10)
    p.icons = CreateFrame("Frame", nil, p)   -- (WatchX's icons: a frame of the plate's own)
    p.GetChildren = function(self)
        local t = { self.UnitFrame, self.icons }
        for _, f in ipairs({ NS.TargetMark.front, NS.TargetMark.back }) do if f and f:GetParent() == self then t[#t + 1] = f end end
        return unpack(t)
    end
    return p
end
PLATE, PLATE2 = NewPlate(), NewPlate()
ONTARGET = PLATE
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return ONTARGET end end
C_NamePlate.GetNamePlates = function() return { PLATE, PLATE2 } end
CVARS = { nameplateSelectedScale = "1" }
local oG = GetCVar
GetCVar = function(k) if CVARS[k] ~= nil then return CVARS[k] end return oG(k) end
SETS = {}
SetCVar = function(k, v) CVARS[k] = tostring(v); SETS[#SETS + 1] = k .. "=" .. tostring(v) end
function shown(t) return t ~= nil and t:IsShown() and NS.TargetMark.front:IsShown() end
''')
TM = 'NS.TargetMark'
ex('fire("PLAYER_TARGET_CHANGED")')
check(ev('NS.TargetMark.front and NS.TargetMark.front:IsShown() and NS.TargetMark.front:GetParent() == PLATE'),
      "an enemy targeted: marked on its nameplate")
check(ev('shown(NS.TargetMark.front.edge[1]) and shown(NS.TargetMark.front.left) and shown(NS.TargetMark.front.right)'),
      "…from the start: a frame round the health bar and the arrows")
check(ev('not NS.TargetMark.back.glow:IsShown() and not NS.TargetMark.front.mark:IsShown()'), "…the glow and the mark: off at first")
check(ev('NS.TargetMark.front:GetFrameLevel() > PLATE.UnitFrame.healthBar:GetFrameLevel() and NS.TargetMark.back:GetFrameLevel() < PLATE.UnitFrame.healthBar:GetFrameLevel()'),
      "…the frame over the bar, the glow under it")
r, g, b = ev('NS.TargetMark.front.left:GetVertexColor()')[:3]
check(abs(r - 1) < 0.01 and abs(g - 0.82) < 0.01 and b == 0, "…in gold")
ex('HOSTILE = false; fire("PLAYER_TARGET_CHANGED")')
check(not ev('NS.TargetMark.front:IsShown()'), "a friend targeted: nothing")
ex('HOSTILE = true; TARGET = false; fire("PLAYER_TARGET_CHANGED")')
check(not ev('NS.TargetMark.front:IsShown()'), "no target: nothing")
ex('TARGET = true; fire("PLAYER_TARGET_CHANGED")')
# each its own switch, together
ex(TM + '.Set("tmGlow", true); ' + TM + '.Set("tmMark", true)')
check(ev('NS.TargetMark.back.glow:IsShown() and shown(NS.TargetMark.front.mark) and shown(NS.TargetMark.front.edge[2]) and shown(NS.TargetMark.front.left)'),
      "the glow and the mark switched on: all four at once")
ex(TM + '.Set("tmFrame", false); ' + TM + '.Set("tmArrows", false)')
check(ev('not NS.TargetMark.front.edge[1]:IsShown() and not NS.TargetMark.front.left:IsShown() and NS.TargetMark.back.glow:IsShown()'),
      "the frame and arrows off: only those go")
ex(TM + '.Set("tmGlow", false); ' + TM + '.Set("tmMark", false)')
check(not ev('NS.TargetMark.front:IsShown()'), "every drawn mark off: nothing on the plate")
ex(TM + '.Set("tmFrame", true); ' + TM + '.Set("tmArrows", true)')
# colour, size, distance, height
ex(TM + '.SetColor(0.2, 0.6, 1)')
r, g, b = ev('NS.TargetMark.front.edge[1]:GetVertexColor()')[:3]
check(abs(r - 0.2) < 0.01 and abs(b - 1) < 0.01, "a colour picked: the frame in it")
r, g, b = ev('NS.TargetMark.front.right:GetVertexColor()')[:3]
check(abs(g - 0.6) < 0.01, "…the arrows too")
ex(TM + '.SetColor(nil)')
check(ev('NS.TargetMark.Color()[2]') == 0.82, "Gold: back to gold")
for _ in range(5): ex(TM + '.Step("size", 1)')
check(ev(TM + '.Num("size")') == 150 and ev('NS.TargetMark.front.left:GetWidth()') == 24, "size 150%: the arrows 24 px (16 at 100%)")
check(ev('(select(5, NS.TargetMark.front.left:GetPoint(1)))') == 0 and ev('(select(4, NS.TargetMark.front.left:GetPoint(1)))') == -30,
      "the arrows 30 px out from the bar's ends at first")
ex(TM + '.Step("gap", 1)')
check(ev('(select(4, NS.TargetMark.front.left:GetPoint(1)))') == -32 and ev('(select(4, NS.TargetMark.front.right:GetPoint(1)))') == 32,
      "…a step farther: 32 px, both sides")
for _ in range(100): ex(TM + '.Step("gap", 1)')
check(ev(TM + '.Num("gap")') == 120, "…no farther than 120")
ex(TM + '.Set("tmMark", true); ' + TM + '.Step("markY", 1)')
check(ev('(select(5, NS.TargetMark.front.mark:GetPoint(1)))') == 32, "the mark's height a step up: 32 px over the bar")
for _ in range(20): ex(TM + '.Step("size", -1)')
check(ev(TM + '.Num("size")') == 50 and ev('NS.db.tmSize') == 50, "size no smaller than 50%")
for _ in range(5): ex(TM + '.Step("size", 1)')
check(ev('NS.db.tmSize') is None, "back at 100%: out of the saved settings")
# the others faded
ex(TM + '.Set("tmDim", true)')
check(ev('PLATE2.UnitFrame:GetAlpha()') == 0.45 and ev('PLATE2.icons:GetAlpha()') == 0.45, "the others faded: the other plate at 45%, WatchX's icons on it too")
check(ev('PLATE.UnitFrame:GetAlpha() ~= 0.45') and ev('NS.TargetMark.front:GetAlpha()') == 1, "…your target's not")
ex('ONTARGET = PLATE2; fire("PLAYER_TARGET_CHANGED")')
check(ev('PLATE.UnitFrame:GetAlpha()') == 0.45 and ev('PLATE2.UnitFrame:GetAlpha()') == 1 and ev('NS.TargetMark.front:GetParent() == PLATE2'),
      "tab to the other: it's full and marked, the first faded")
ex(TM + '.Step("dim", -1)')
check(ev('PLATE.UnitFrame:GetAlpha()') == 0.4, "fainter a step: 40%")
ex('TARGET = false; fire("PLAYER_TARGET_CHANGED")')
check(ev('PLATE.UnitFrame:GetAlpha()') == 1 and ev('PLATE2.UnitFrame:GetAlpha()') == 1, "no target: every plate full again")
ex('TARGET = true; fire("PLAYER_TARGET_CHANGED"); ' + TM + '.Set("tmDim", false)')
check(ev('PLATE.UnitFrame:GetAlpha()') == 1 and ev('PLATE.icons:GetAlpha()') == 1, "fading off: full again")
# yours bigger: the game's own scale, put back; never in a fight
ex('SETS = {}; ' + TM + '.Set("tmBig", true)')
check(ev('CVARS.nameplateSelectedScale') == "1.15" and ev('NS.db.tmScaleWas') == "1", "bigger: the game's scale for your target 115% (its own kept)")
ex('COMBAT = true; ' + TM + '.Step("big", 1)')
check(ev('CVARS.nameplateSelectedScale') == "1.15", "in a fight: not changed")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('CVARS.nameplateSelectedScale') == "1.20", "…the fight over: 120% then")
ex(TM + '.Set("tmBig", false)')
check(ev('CVARS.nameplateSelectedScale') == "1" and ev('NS.db.tmScaleWas') is None, "bigger off: the game's own back")
ex('CVARS.nameplateSelectedScale = nil; ' + TM + '.Set("tmBig", true)')
check(ev('NS.db.tmScaleWas') is None, "a game without that setting: nothing changed")
ex(TM + '.Set("tmBig", false)')
# Test: on a friend too, for 8 seconds
ex('HOSTILE = false; fire("PLAYER_TARGET_CHANGED"); ' + TM + '.Demo()')
check(ev('NS.TargetMark.front:IsShown()'), "Test on a friend: shown")
ex('tick(9, 0.5)')
check(not ev('NS.TargetMark.front:IsShown()'), "…gone after 8 seconds")
ex('TARGET = false; CHATLINES = {}; ' + TM + '.Demo()')
check(any("Target something" in str(v) for v in (ev('CHATLINES') or {}).values()), "Test with no target: says what to do")
# the settings page
check(ev('WatchXTargetOptions ~= nil'), "Settings: a Target mark page")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("target mark:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
