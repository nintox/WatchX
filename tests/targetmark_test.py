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
check(ev('(select(4, NS.TargetMark.front:GetPoint(2)))') == 0 and ev('(select(5, NS.TargetMark.front:GetPoint(1)))') == 0,
      "…no level box: the frame round the bar alone")
# Forever's plate: the level ("60") in a box of its own right of the bar, a little taller – the frame round both
ex('''local hb = PLATE.UnitFrame.healthBar
hb.GetRect = function() return 100, 50, 206, 12 end; hb.GetEffectiveScale = function() return 1 end
local lv = CreateFrame("Frame", nil, PLATE.UnitFrame); PLATE.UnitFrame.PlayerLevelDiffFrame = lv
lv.GetRect = function() return 310, 47, 24, 17 end; lv.GetEffectiveScale = function() return 1 end
fire("PLAYER_TARGET_CHANGED")''')
pt = lambda i: [ev('(select(%d, NS.TargetMark.front:GetPoint(%d)))' % (n, i)) for n in (4, 5)]
check(pt(1) == [0, 2] and pt(2) == [28, -3], "the level box beside the bar: the frame round both, its top and bottom too (%s %s)" % (pt(1), pt(2)))
ex('PLATE.UnitFrame.PlayerLevelDiffFrame:Hide(); fire("PLAYER_TARGET_CHANGED")')
check(pt(1) == [0, 0] and pt(2) == [0, 0], "…the level box hidden: round the bar alone again")
# no level box at 60 (everyone is): see-through, the game setting it back made see-through again; the frame the bar's alone
ex('''HOOKS = {}; local oldHook = hooksecurefunc
hooksecurefunc = function(a, b, c) if type(a) == "table" then local o = a[b]; a[b] = function(...) local r = o(...); c(...); return r end else return oldHook(a, b, c) end end
OLDPLATEFOR = C_NamePlate.GetNamePlateForUnit; C_NamePlate.GetNamePlateForUnit = function() return PLATE end; UnitLevel = function() return 60 end
UnitIsPlayer = function() return true end
local lv = PLATE.UnitFrame.PlayerLevelDiffFrame; lv:Show(); lv:SetAlpha(1)
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("PLAYER_TARGET_CHANGED")''')
check(ev('PLATE.UnitFrame.PlayerLevelDiffFrame:GetAlpha()') == 0, "a 60's plate: its level box see-through (%s)" % ev('PLATE.UnitFrame.PlayerLevelDiffFrame:GetAlpha()'))
check(ev('(select(4, NS.TargetMark.front:GetPoint(2)))') == 0 and ev('(select(2, NS.TargetMark.front:GetPoint(2))) ~= PLATE.UnitFrame.PlayerLevelDiffFrame'), "…the frame round the bar alone")
ex('PLATE.UnitFrame.PlayerLevelDiffFrame:SetAlpha(1)')
check(ev('PLATE.UnitFrame.PlayerLevelDiffFrame:GetAlpha()') == 0, "…the game showing it again: see-through again")
ex('UnitLevel = function() return 58 end; fire("UNIT_LEVEL", "nameplate1")')
check(ev('PLATE.UnitFrame.PlayerLevelDiffFrame:GetAlpha()') == 1, "…a 58: its level shows")
ex('UnitLevel = function() return 60 end; UnitIsPlayer = function() return false end; fire("UNIT_LEVEL", "nameplate1")')
check(ev('PLATE.UnitFrame.PlayerLevelDiffFrame:GetAlpha()') == 1, "…a mob at 60: its level shows")
ex('UnitIsPlayer = function() return true end')
ex('UnitLevel = function() return 60 end; NS.TargetMark.SetHideMax(false); fire("UNIT_LEVEL", "nameplate1")')
check(ev('PLATE.UnitFrame.PlayerLevelDiffFrame:GetAlpha()') == 1 and ev('NS.db.plateHideMax') is False, "…switched off: a 60's level shows")
ex('NS.TargetMark.SetHideMax(true); UnitLevel = function() return 58 end; fire("UNIT_LEVEL", "nameplate1"); C_NamePlate.GetNamePlateForUnit = OLDPLATEFOR; fire("PLAYER_TARGET_CHANGED")')
# its place hidden from addons (the game's secret numbers): hung on the box's corner instead
ex('local lv = PLATE.UnitFrame.PlayerLevelDiffFrame; lv:Show(); lv.GetRect = function() return nil end; fire("PLAYER_TARGET_CHANGED")')
check(ev('(select(2, NS.TargetMark.front:GetPoint(2))) == PLATE.UnitFrame.PlayerLevelDiffFrame') and ev('(select(3, NS.TargetMark.front:GetPoint(2)))') == "BOTTOMRIGHT",
      "…its place hidden from addons: the frame hung on the box's corner")
check(ev('NS.TargetMark.how') == "hung on its corner", "…/wx mark check says so")
ex('NS.TargetMark.Why()')
check("level box PlayerLevelDiffFrame hidden from addons" in ev('CHATLINES[#CHATLINES]'), "/wx mark check: what it found (%s)" % ev('CHATLINES[#CHATLINES]'))
# the line just outside the game's dark edge round the bar (bgTexture, 4 px out from the bar): round that, not the bar
ex('''local hb = PLATE.UnitFrame.healthBar; local bg = hb:CreateTexture(); hb.bgTexture = bg; bg:Show()
local sb = hb:CreateTexture(); hb.selectedBorder = sb; sb:SetAlpha(1); fire("PLAYER_TARGET_CHANGED")''')
check(ev('(select(2, NS.TargetMark.front:GetPoint(1))) == PLATE.UnitFrame.healthBar.bgTexture'), "the frame round the game's dark edge round the bar")
check(ev('(select(5, NS.TargetMark.front.edge[1]:GetPoint(1)))') == 3, "…its line just outside it (%s)" % ev('(select(5, NS.TargetMark.front.edge[1]:GetPoint(1)))'))
check(ev('PLATE.UnitFrame.healthBar.selectedBorder:GetAlpha()') == 1 and not ev('NS.TargetMark.front.edge[1]:IsShown()'),
      "…the game's own line round it (it fits the bar's round ends) is the frame: ours not drawn too")
ex('NS.TargetMark.SetColor(0.2, 0.6, 1)')
check(abs(ev('(PLATE.UnitFrame.healthBar.selectedBorder:GetVertexColor())') - 0.2) < 0.01, "…in your colour")
ex('PLATE.UnitFrame.healthBar.selectedBorder:SetVertexColor(1, 1, 0)')
check(abs(ev('(PLATE.UnitFrame.healthBar.selectedBorder:GetVertexColor())') - 0.2) < 0.01, "…the game colouring it again: yours again")
ex('NS.TargetMark.SetColor(nil); NS.TargetMark.Set("tmFrame", false)')
check(ev('(PLATE.UnitFrame.healthBar.selectedBorder:GetVertexColor())') == 1, "…frame off: the game's line as the game has it")
ex('NS.TargetMark.Set("tmFrame", true)')
ex('PLATE.UnitFrame.PlayerLevelDiffFrame = nil; fire("PLAYER_TARGET_CHANGED")')
r, g, b = ev('NS.TargetMark.front.left:GetVertexColor()')[:3]
check(abs(r - 1) < 0.01 and abs(g - 0.82) < 0.01 and b == 0, "…in gold")
ex('HOSTILE = false; fire("PLAYER_TARGET_CHANGED")')
check(not ev('NS.TargetMark.front:IsShown()'), "a friend targeted: nothing")
ex('HOSTILE = true; TARGET = false; fire("PLAYER_TARGET_CHANGED")')
check(not ev('NS.TargetMark.front:IsShown()'), "no target: nothing")
ex('TARGET = true; fire("PLAYER_TARGET_CHANGED")')
# each its own switch, together
ex(TM + '.Set("tmGlow", true); ' + TM + '.Set("tmMark", true)')
check(ev('NS.TargetMark.back.glow:IsShown() and shown(NS.TargetMark.front.mark) and (shown(NS.TargetMark.front.edge[2]) or NS.TargetMark.usingGame) and shown(NS.TargetMark.front.left)'),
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
check(ev('(select(5, NS.TargetMark.front.left:GetPoint(1)))') == 0 and ev('(select(4, NS.TargetMark.front.left:GetPoint(1)))') == -8,
      "the arrows 8 px out from the frame's ends at first")
ex(TM + '.Step("gap", 1)')
check(ev('(select(4, NS.TargetMark.front.left:GetPoint(1)))') == -10 and ev('(select(4, NS.TargetMark.front.right:GetPoint(1)))') == 10,
      "…a step farther: 10 px, both sides")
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
ex('NS.EnsureSettings()')
check(ev('WatchXTargetOptions ~= nil'), "Settings: a Target mark page")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("target mark:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
