# The whole game dark, the gear sets (Character > Equipment Manager): their cards grey alike – the one you pick keeps
# its colour, a warm light on it; picking another: that one, the one before grey again. The game putting it back
# (another picture, a colour): still in colour. Dark off: all back, no light.
import sys
from harness import load, errors

STUBS = r'''
WatchXDB = { theme = "dark", wizardSeen = true }
function methods:SetDesaturated(v) self.__desat = v and true or false end
function methods:IsDesaturated() return self.__desat or false end
function methods:GetParentKey() return self.__key end
function methods:IsObjectType(k) return self.__kind == k end
local REGION = { Texture = true, FontString = true, MaskTexture = true }
function methods:GetRegions() local t = {} for _, f in ipairs(FRAMES) do if f.__parent == self and REGION[f.__kind] then t[#t + 1] = f end end return unpack(t) end
function methods:GetChildren() local t = {} for _, f in ipairs(FRAMES) do if f.__parent == self and not REGION[f.__kind] then t[#t + 1] = f end end return unpack(t) end
function methods:SetBlendMode(m) self.__blend = m end
function hooksecurefunc(a, b, c)
    local t, k, fn = a, b, c
    if type(a) == "string" then t, k, fn = _G, a, b end
    local orig = type(t) == "table" and t[k]
    if type(orig) ~= "function" then return end
    t[k] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
function issecurevariable() return true end
-- Character > Equipment Manager: two sets, each a row – its card (no key), its selected bar, its icon
CharacterFrame = CreateFrame("Frame", "CharacterFrame", UIParent)
PaperDollFrame = CreateFrame("Frame", "PaperDollFrame", CharacterFrame)
local pane = CreateFrame("Frame", nil, PaperDollFrame); PaperDollFrame.EquipmentManagerPane = pane
pane.ScrollBox = CreateFrame("Frame", nil, pane)
ROWS = {}
for i = 1, 2 do
    local row = CreateFrame("Button", nil, pane.ScrollBox); row.setID = i
    local card = row:CreateTexture(); card:SetAtlas("UI-Character-Info-OutfitCard"); card:SetDrawLayer("BACKGROUND", 0); card.__w, card.__h = 120, 40
    row.SelectedBar = row:CreateTexture(); row.SelectedBar.__key = "SelectedBar"; row.SelectedBar:Hide()
    row.icon = row:CreateTexture(); row.icon.__key = "icon"; row.icon:SetTexture(134400)
    row.card = card
    ROWS[i] = row
end
pane.ScrollBox.EnumerateFrames = function() local i = 0 return function() i = i + 1; if ROWS[i] then return i, ROWS[i] end end end
function PaperDollEquipmentManagerPane_Update()
    for _, row in ipairs(ROWS) do row.SelectedBar:SetShown(row.setID == pane.selectedSetID) end
end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function grey(t) local r = t:GetVertexColor() return t.__desat == true and math.abs(r - 0.36) < 0.01 end
function plain(t) local r, g, b = t:GetVertexColor() return not t.__desat and r == 1 and g == 1 and b == 1 end
function lit(row) for _, f in ipairs(FRAMES) do if f.__parent == row and f.__blend == "ADD" and f:IsShown() then return f end end end
function pick(i) local pane = PaperDollFrame.EquipmentManagerPane; pane.selectedSetID = i; PaperDollEquipmentManagerPane_Update()
  local c = ROWS[i] and ROWS[i]:GetScript("OnClick"); if c then c(ROWS[i], "LeftButton") end end
NS.db.darkWalk = true
''')

# 1) the window opened: both cards grey, none lit
ex('NS.DarkGame.Restore(); NS.DarkGame.All(); tick(1, 0.05)')
check(ev('grey(ROWS[1].card) and grey(ROWS[2].card)'), "the gear sets: their cards grey")
check(not ev('lit(ROWS[1])') and not ev('lit(ROWS[2])'), "…none picked: no light")

# 2) pick one: its card in its colour, a warm light on it
ex('pick(1); tick(0.1, 0.05)')
check(ev('plain(ROWS[1].card)') and ev('grey(ROWS[2].card)'), "pick pvp: its card in its colour, the other grey")
l = ev('lit(ROWS[1])')
check(l is not None and ev('lit(ROWS[1]):GetAtlas()') == "UI-Character-Info-OutfitCard" and ev('(select(2, lit(ROWS[1]):GetVertexColor()))') < 0.9,
      "…a warm light on it (its card's shape)")
check(ev('(select(2, lit(ROWS[1]):GetDrawLayer()))') == 1, "…just over its card")

# 3) the game changes it (another picture, white again): still in colour
ex('ROWS[1].card:SetAtlas("UI-Character-Info-OutfitCard"); ROWS[1].card:SetVertexColor(1, 1, 1)')
check(ev('plain(ROWS[1].card)'), "the game puts its card back: still in its colour")

# 4) pick the other: that one lit, the one before grey again
ex('pick(2); tick(0.1, 0.05)')
check(ev('plain(ROWS[2].card)') and ev('grey(ROWS[1].card)') and ev('lit(ROWS[2])') and not ev('lit(ROWS[1])'),
      "pick another: that one in colour and lit – the one before grey again")

# 5) only its selected bar to go by (no set ID): the same
ex('PaperDollFrame.EquipmentManagerPane.selectedSetID = nil; ROWS[1].SelectedBar:Show(); ROWS[2].SelectedBar:Hide(); tick(0.1, 0.05)')
check(ev('plain(ROWS[1].card)') and ev('grey(ROWS[2].card)'), "by its selected bar alone (shown): the same")

# 6) dark off: all back, no light
ex('NS.SetDarkGame(false); tick(0.1, 0.05)')
check(ev('plain(ROWS[1].card) and plain(ROWS[2].card)') and not ev('lit(ROWS[1])') and not ev('lit(ROWS[2])'), "dark off: every card back, no light")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("dark gear sets:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
