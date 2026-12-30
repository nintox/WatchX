# Nameplates: the buffs on an enemy player you follow (Blessing of Freedom …) on his nameplate while they last – whoever
# gave it, in a fight too, gone at once when the game says so; and the drawn nameplate in Settings > Nameplates where
# each group of WatchX's icons is dragged, sized with the wheel, and turned (which way it grows).
import sys
from harness import load, errors, ui_source

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.nearby = true; NS.db.plateIcons = true; NS.db.plateSize = 30
C_Texture = C_Texture or {}
C_Texture.GetAtlasInfo = function(a)
    if a == "UI-HUD-ActionBar-Proc-Loop-Flipbook" then return { file = 4, leftTexCoord = 0.1, rightTexCoord = 0.6, topTexCoord = 0, bottomTexCoord = 0.6 } end
    if a == "UI-HUD-RotationHelper-ProcAltGlow" then return { file = 5, width = 72, height = 72 } end
end
NS.atlasInfo = {}   -- (asked again: the game has them)
ENEMY = { nameplate1 = { "Gorm", "WARRIOR" }, nameplate2 = { "Pala", "PALADIN" } }
local oN, oC, oE, oP, oA, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], nil end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitIsUnit = function(a, b) return a == b end
UnitLevel = function() return 40 end
SPELLS = { [1044] = "Blessing of Freedom", [1459] = "Arcane Intellect", [1022] = "Blessing of Protection" }
C_Spell.GetSpellName = function(id) return SPELLS[id] or ("Spell" .. id) end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
PLATES = {}
C_NamePlate.GetNamePlateForUnit = function(u)
    if not ENEMY[u] then return nil end
    if not PLATES[u] then
        local p = CreateFrame("Frame", nil, UIParent)
        p.UnitFrame = CreateFrame("Frame", nil, p); p.UnitFrame.healthBar = CreateFrame("StatusBar", nil, p.UnitFrame)
        PLATES[u] = p
    end
    return PLATES[u]
end
local pe = NS.PaintPlateExtras; NS.PaintPlateExtras = function(f, u, ...) PF = PF or {}; PF[u] = f; return pe(f, u, ...) end
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
function key(u) return (NS.PlayerKey(u)) end
function aura(u, id, inst, src, dur)
    local now = GetTime()
    fire("UNIT_AURA", u, { addedAuras = { { name = SPELLS[id], spellId = id, isHelpful = true, auraInstanceID = inst,
        sourceUnit = src, duration = dur or 10, expirationTime = now + (dur or 10) } } })
end
function gone(u, inst) fire("UNIT_AURA", u, { removedAuraInstanceIDs = { inst } }) end
function E() return NS.nearby[key("nameplate1")] end
function B1() return PF.nameplate1.buffs and PF.nameplate1.buffs[1] end
HB = PLATES.nameplate1.UnitFrame.healthBar
InCombatLockdown = function() return true end   -- (in a fight: the news of their buffs still comes)
''')

# 1) Blessing of Freedom on him from a paladin: on his nameplate while it lasts
ex('aura("nameplate1", 1044, 77, "nameplate2", 10); tick(0.2)')
check(ev('E() and E().buffs and E().buffs["Blessing of Freedom"] ~= nil'), "Blessing of Freedom on him (from a paladin), in a fight: kept")
check(ev('B1() and B1():IsShown()'), "…its icon on his nameplate")
check(ev('B1() and select(2, B1():GetPoint(1)) == HB') and ev('(select(3, B1():GetPoint(1)))') == "RIGHT",
      "…right of his health bar, normally")
check(ev('B1().cd and B1().cd.__cd and true or (B1().key ~= nil)'), "…with the time it has left")
check(ev('B1().icon:GetTexture()') == 5000 + 1044, "…its own icon")
check(not ev('E().cds and E().cds["Blessing of Freedom"]'), "not his cooldown (he didn't give it)")
ex('aura("nameplate1", 1459, 78, "nameplate1", 1800); tick(0.2)')
check(ev('E().buffs["Arcane Intellect"] == nil'), "a buff you don't follow (Arcane Intellect): not kept")
# 2) dispelled: gone at once
ex('gone("nameplate1", 77); tick(0.1)')
check(ev('E().buffs["Blessing of Freedom"] == nil') and not ev('B1():IsShown()'), "the game's news of it going: off his nameplate at once")
# 3) runs out by itself
ex('aura("nameplate1", 1044, 79, "nameplate2", 10); tick(0.2)')
check(ev('B1():IsShown()'), "on again")
ex('tick(11, 1)')
check(not ev('B1():IsShown()'), "after its 10 s: gone")
# 4) unticked, or the switch off: not shown
ex('NS.PlateLayout.SetWanted("Blessing of Freedom", false); aura("nameplate1", 1044, 80, "nameplate2", 10); tick(0.2)')
check(not ev('B1():IsShown()'), "unticked in Settings > Nameplates: not shown")
check(ev('NS.db.plateBuffsOn and NS.db.plateBuffsOn["Blessing of Freedom"]') is False, "…saved as yours")
ex('NS.PlateLayout.SetWanted("Blessing of Freedom", true)')
check(ev('NS.db.plateBuffsOn == nil'), "ticked again: back to the start (nothing of yours kept)")
check(ev('B1():IsShown()'), "…and shown again")
ex('NS.db.plateBuffs = false; NS.UpdatePlates()')
check(not ev('B1():IsShown()'), "\"Buffs on them\" off: none")
ex('NS.db.plateBuffs = nil; NS.UpdatePlates(); gone("nameplate1", 80)')

# 5) the drawn nameplate in Settings > Nameplates
ex('NS.OpenSettings(); NS.OpenWindow("plates")')
check(ev('WatchXPlateEditor ~= nil and #WatchXPlateEditor.groups') == 7, "Settings > Nameplates: the drawn nameplate with WatchX's four groups, the game's stun icon, the ranged mobs' mark and their buffs on top")
check("caster" in str(ev('(function() for _, g in ipairs(WatchXPlateEditor.groups) do if g.name == "ranged" then return g.icons[1].tex:GetTexture() end end end)()')),
      "…the ranged mark: WatchX's violet spark, to drag like the others")
check(ev('NS.PlateLayout.boxes and NS.PlateLayout.boxes["Blessing of Freedom"]:GetChecked()') is True, "…and which buffs, Blessing of Freedom ticked")
check(ev('(function() for _, g in ipairs(WatchXPlateEditor.groups) do if g.name == "class" then return g.icons[1].stanceTex and g.icons[1].stanceTex:GetTexture() end end end)()')
      == "Interface\\Icons\\Ability_Warrior_DefensiveStance", "…the class icon with a stance in it, as a warrior's shows")
ex(r'''
function G(name) for _, g in ipairs(WatchXPlateEditor.groups) do if g.name == name then return g end end end
CX, CY = 0, 0
GetCursorPosition = function() return CX, CY end
local g = G("buffs")
g:GetScript("OnMouseDown")(g, "LeftButton")
CX = -353.5 * 1.25                           -- the box's middle from 173.5 to -180 (units), left of the bar
g:GetScript("OnUpdate")(g)
g:GetScript("OnMouseUp")(g, "LeftButton")
''')
L = 'NS.db.plateLayout and NS.db.plateLayout.buffs'
check(ev(L + ' and ' + L + '.p') == "LEFT" and ev(L + '.g') == "l", "dragged left of the bar: it hangs from the bar's left, grows to the left")
check(ev(L + '.x') == -60 and ev(L + '.y') == 0, "…where it was dropped, on whole units (%s, %s)" % (ev(L + '.x'), ev(L + '.y')))
ex('aura("nameplate1", 1044, 81, "nameplate2", 10); tick(0.2)')
check(ev('(select(3, B1():GetPoint(1)))') == "LEFT" and ev('(select(4, B1():GetPoint(1)))') == -60, "on the real nameplate at once")
ex('local g = G("buffs"); g:GetScript("OnMouseWheel")(g, 1)')
check(ev(L + '.s') == 32 and ev('B1():GetWidth()') == 32, "the wheel: 2 bigger, on the nameplate too")
ex(r'''
MENU = nil; NS.ShowMenu = function(a, t, items) MENU = items end
function RC(name) local g = G(name); g:GetScript("OnMouseUp")(g, "RightButton") end
function ITEM(text) for _, it in ipairs(MENU or {}) do if not it.head and it[1]:find(text, 1, true) then return it end end end
function CLICK(name, text) RC(name); local it = ITEM(text); if it then it[2]() return true end end
RC("buffs")
''')
check(ev('ITEM("Grows from the middle") and ITEM("Back to normal") and ITEM("An edge and a glow") and ITEM("Red") and true'),
      "right-click: a glow round it, its colour, which way it grows, or back to normal")
ex('CLICK("buffs", "Grows from the middle")')
check(ev(L + '.g') == "c", "…grows from the middle")
check(abs(ev('G("buffs").box[1]') - (-214)) < 0.01, "…the group stays where it is (%s)" % ev('G("buffs").box[1]'))
ex('CLICK("buffs", "Back to normal")')
check(ev(L + '.x') == 54 and ev(L + '.g') == "r", "back to normal: as on a new install")
ex('NS.db.plateLayout = nil; NS.PlateLayout.Changed(); WatchXPlateEditor.Refresh()')
# round them: an edge, a glow, a pulsing glow – the colour you pick
ex('aura("nameplate1", 1044, 82, "nameplate2", 10); tick(0.2)')
check(ev('B1().edge:IsShown() and B1().glow:IsShown() and B1().glowAnim:IsPlaying() and not B1().glow.still:IsShown()'), "the buffs as always: an edge and a pulsing glow")
check(ev('B1().glow:GetAtlas()') == "UI-HUD-ActionBar-Proc-Loop-Flipbook" and ev('B1().glow.host:GetFrameLevel() > (B1():GetFrameLevel() or 0)'),
      "…the game's own proc glow (the old button glow isn't in this game), over the icon and its shade")
check(ev('PF.nameplate1.edge == nil or not PF.nameplate1.edge:IsShown()'), "the class icon as always: nothing round it")
ex('CLICK("class", "An edge and a pulsing glow")')
check(ev('NS.db.plateLayout.class.fx') == "pulse", "class icon, right-click: an edge and a pulsing glow – kept")
check(ev('PF.nameplate1.edge:IsShown() and PF.nameplate1.glow:IsShown() and PF.nameplate1.glowAnim:IsPlaying()'), "…on the real nameplate at once")
check(ev('PF.nameplate1.glow:GetTexture()') == "Interface\\Calendar\\EventNotificationGlow", "…a round glow round the round icon")
check(ev('G("class").icons[1].glow and G("class").icons[1].glow:IsShown()'), "…and on the drawn one")
ex('CLICK("buffs", "Nothing round them")')
check(not ev('B1().edge:IsShown() or B1().glow:IsShown() or B1().glow.still:IsShown()') and not ev('B1().glowAnim:IsPlaying()'), "the buffs: nothing round them – no edge, no glow")
ex('CLICK("buffs", "An edge and a glow"); CLICK("buffs", "Red")')
check(ev('B1().glow.still:IsShown()') and not ev('B1().glowAnim:IsPlaying()'), "…an edge and a glow: still, not pulsing")
check(ev('B1().glow.still:IsShown() and not B1().glow:IsShown()') and ev('B1().glow.still:GetAtlas()') == "UI-HUD-RotationHelper-ProcAltGlow"
      and ev('(B1().glow.still:GetWidth())') == 48, "…the game's still glow round a button (not a picture of the moving one), as much bigger as the icon (%s)" % ev('(B1().glow.still:GetWidth())'))
check(ev('{B1().edge:GetVertexColor()}') is not None and ev('(B1().edge:GetVertexColor())') == 1 and ev('(select(2, B1().edge:GetVertexColor()))') == 0.25
      and ev('(select(2, B1().glow:GetVertexColor()))') == 0.25 and ev('(select(2, B1().glow.still:GetVertexColor()))') == 0.25, "…red, edge and glow")
check(ev(L + '.fc') == "red" and ev(L + '.fx') == "glow", "…both kept")
ex('CLICK("buffs", "Normal (green edge")')
check(ev('(select(2, B1().edge:GetVertexColor()))') == 1 and ev('(select(3, B1().edge:GetVertexColor()))') == 0.45
      and ev('(select(2, B1().glow:GetVertexColor()))') == 1, "normal colour: green edge, the glow's own gold")
ex('CLICK("buffs", "Back to normal"); CLICK("class", "Back to normal"); gone("nameplate1", 82)')
check(ev(L + '.x') == 54 and ev(L + '.fc') == "gold" and ev('NS.db.plateLayout.class.x') == -20 and not ev('PF.nameplate1.edge:IsShown()'), "back to normal: as on a new install")
ex('NS.db.plateLayout = nil; NS.PlateLayout.Changed()')
# snapping: a box near the bar's left edge goes onto it
check(ev('(NS.PlateLayout.Snap({ -101, -71, 20, 50 }, {}))') == -2, "near the bar's left edge: snapped onto it")
check(ev('(NS.PlateLayout.Snap({ -90, -60, 20, 50 }, {}))') == 0, "farther: left where it is")
check(ev('(NS.PlateLayout.Snap({ 10, 40, 20, 50 }, { { 40, 70, 20, 50 } }))') == -3, "beside another: the icons' gap between, not on top of it")
# put beside another group: exactly beside it, its middle on the other's, hung from the same point of the bar
ex(r'''
CX, CY = 0, 0
local g = G("cds")
g:GetScript("OnMouseDown")(g, "LeftButton")
CX, CY = -178 * 1.25, -59.5 * 1.25            -- its right 2 short of the class icon's left less the gap, its middle 1.5 off
g:GetScript("OnUpdate")(g)
g:GetScript("OnMouseUp")(g, "LeftButton")
''')
check(ev('G("cds").box[2]') == ev('G("class").box[1]') - 3, "dropped near the class icon: exactly beside it, the gap between (%s, %s)" % (ev('G("cds").box[2]'), ev('G("class").box[1]')))
check(ev('(G("cds").box[3] + G("cds").box[4]) / 2') == ev('(G("class").box[3] + G("class").box[4]) / 2'), "…its middle on the class icon's")
C = 'NS.db.plateLayout.cds'
check(ev(C + '.p') == ev('NS.PlateLayout.Get("class").p') == "TOPLEFT", "…hung from the same point of the bar: on a wider bar in the game they stay together")
check(ev(C + '.g') == "l", "…left of the bar: grows to the left, away from it")
ex('NS.PlateLayout.Set("cds", nil); WatchXPlateEditor.Refresh()')
ex('NS.PlateLayout.Set("cds", { p = "TOP", x = 0, y = 70, s = 20, g = "c" }); WatchXPlateEditor.Refresh()')
ex('WatchXPlateEditor.reset:GetScript("OnClick")(WatchXPlateEditor.reset)')
check(ev('G("cds").L.y') == 29 and ev('NS.db.plateLayout.pots.y') == 55, "All back to normal: as on a new install")
ex('NS.db.plateLayout = nil; NS.PlateLayout.Changed(); WatchXPlateEditor.Refresh()')
# the game's stun icon (its own frames on the plate): left where the game puts it until you move it; then yours, again each
# time the game places or fills it; an edge / glow behind it; hidden if you choose; back where the game puts it
ex(r'''
hooksecurefunc = function(t, name, fn) local o = t[name]; t[name] = function(...) local r = { o(...) }; fn(...); return unpack(r) end end
local uf = PLATES.nameplate1.UnitFrame
uf.HealthBarsContainer = CreateFrame("Frame", nil, uf)
AF = CreateFrame("Frame", nil, uf); uf.AurasFrame = AF
AF.auraItemScale = 1
LOC = CreateFrame("Frame", nil, AF); AF.LossOfControlFrame = LOC; LOC:SetSize(30, 30)
LOC.AuraItemFrame = CreateFrame("Frame", nil, LOC); LOC.AuraItemFrame:SetSize(30, 30); LOC.AuraItemFrame:SetFrameLevel(10)
LIST = CreateFrame("Frame", nil, AF); AF.CrowdControlListFrame = LIST
DEBL = CreateFrame("Frame", nil, AF)
CCI = CreateFrame("Frame", nil, LIST); CCI:SetSize(25, 25); CCI:SetFrameLevel(10)
CCI:SetParent(LIST)
LIST.GetChildren = function() if CCI:GetParent() == LIST then return CCI end end
DEBL.GetChildren = function() if CCI:GetParent() == DEBL then return CCI end end
function uf:UpdateControlAnchors(off)
    LIST:ClearAllPoints(); LIST:SetPoint("LEFT", uf.HealthBarsContainer, "RIGHT", 5 + (off or 0), 0)
    LOC:SetPoint("LEFT", uf.HealthBarsContainer, "RIGHT", 5 + (off or 0), 0)
end
function AF:RefreshLossOfControl() LOC:SetScale(1) end
function AF:RefreshList(lf) end
uf:UpdateControlAnchors(0)
NS.UpdatePlates()
''')
check(ev('(select(1, LOC:GetPoint(1)))') == "LEFT" and ev('select(2, LOC:GetPoint(1)) == PLATES.nameplate1.UnitFrame.HealthBarsContainer')
      and ev('LOC:GetAlpha() ~= 0'), "the game's stun icon: where the game puts it, untouched")
check(ev('#G("cc").icons') == 1 and ev('G("cc").box[1]') == 108, "…in the drawing: right of the bar, as the game has it (%s)" % ev('G("cc").box[1]'))
ex(r'''
CX, CY = 0, 0
local g = G("cc")
g:GetScript("OnMouseDown")(g, "LeftButton"); g:GetScript("OnMouseUp")(g, "LeftButton")
''')
check(ev('NS.db.plateLayout == nil') and ev('(select(1, LOC:GetPoint(1)))') == "LEFT", "a click on it: still the game's place")
ex(r'''
local g = G("cc")
CX, CY = 0, 0
g:GetScript("OnMouseDown")(g, "LeftButton"); CX, CY = 2, 2; g:GetScript("OnUpdate")(g); g:GetScript("OnMouseUp")(g, "LeftButton")
CX, CY = 0, 0
''')
check(ev('NS.db.plateLayout == nil') and ev('(select(1, LOC:GetPoint(1)))') == "LEFT",
      "a click that shakes a little (3 px): still a click – the game's place, not moved by a unit")
ex(r'''
local g = G("cc")
g:GetScript("OnMouseDown")(g, "LeftButton")
CY = 40 * 1.25
g:GetScript("OnUpdate")(g)
g:GetScript("OnMouseUp")(g, "LeftButton")
''')
C = 'NS.db.plateLayout.cc'
check(ev(C + '.m') is True and ev('(G("cc").box[3] + G("cc").box[4]) / 2') == 40, "dragged up: yours (%s)" % ev('(G("cc").box[3] + G("cc").box[4]) / 2'))
check(ev('(select(1, LOC:GetPoint(1)))') == "CENTER" and ev('select(2, LOC:GetPoint(1)) == HB') and ev('(select(3, LOC:GetPoint(1)))') == ev(C + '.p')
      and ev('(select(5, LOC:GetPoint(1)))') == ev(C + '.y') and ev('(select(4, LOC:GetPoint(1)))') == ev(C + '.x'), "…the game's icon on a player there at once")
check(ev('(select(1, LIST:GetPoint(1)))') == "LEFT" and abs(ev('(select(5, LIST:GetPoint(1)))') - ev(C + '.y') / 1.2) < 0.001
      and abs(ev('(select(4, LIST:GetPoint(1)))') - (ev(C + '.x') - 15) / 1.2) < 0.001 and abs(ev('LIST:GetScale()') - 1.2) < 0.001,
      "…the ones on a mob too (its first icon's middle there, the game's 25 made 30)")
ex('PLATES.nameplate1.UnitFrame:UpdateControlAnchors(0)')
check(ev('(select(1, LOC:GetPoint(1)))') == "CENTER" and ev('LOC:GetNumPoints()') == 1, "the game places it again: yours again at once")
ex('local g = G("cc"); g:GetScript("OnMouseWheel")(g, 1)')
check(ev('(LOC:GetWidth())') == 32 and abs(ev('LIST:GetScale()') - 32 / 25) < 0.001, "the wheel: bigger, on the plate too")
ex('CLICK("cc", "An edge and a pulsing glow")')
check(ev('LOC.AuraItemFrame.wxFx and LOC.AuraItemFrame.wxFx:IsShown() and LOC.AuraItemFrame.wxFx.glow:IsShown()'), "right-click: a pulsing glow round it")
check(ev('LOC.AuraItemFrame.wxFx:GetFrameLevel()') == 9, "…behind the icon, shown with it")
check(ev('LOC.AuraItemFrame.wxFx.glow.host:GetFrameLevel()') < ev('LOC.AuraItemFrame:GetFrameLevel()'),
      "…its glow behind the game's icon too, not over it (the icon clean, the glow round its edge)")
check(ev('G("pots").icons[1].glow == nil or G("pots").icons[1].glow.host == nil or G("pots").icons[1].glow.host:GetFrameLevel() > G("pots").icons[1]:GetFrameLevel()'),
      "…WatchX's own icons: the glow over them, as on your action bars")
check(ev('CCI.wxFx and CCI.wxFx:IsShown() and CCI.wxFx.edge:IsShown()'), "…a mob's too")
ex('CCI:SetParent(DEBL); AF:RefreshList(DEBL)')
check(not ev('CCI.wxFx:IsShown()'), "its icon a debuff now (the game reuses them): no glow on it")
ex('CCI:SetParent(LIST); AF:RefreshList(LIST)')
check(ev('CCI.wxFx:IsShown()'), "…a stun again: the glow again")
ex('CLICK("cc", "Hide the game\'s stun icon")')
check(ev('NS.db.plateHideCC') is True and ev('LOC:GetAlpha()') == 0 and ev('LIST:GetAlpha()') == 0, "right-click: hide it – gone, on players and mobs")
check(ev('G("cc").icons[1]:GetAlpha()') == 0.3, "…faint in the drawing")
ex('CLICK("cc", "Hide the game\'s stun icon")')
check(ev('NS.db.plateHideCC') is None and ev('LOC:GetAlpha()') == 1, "…and back")
ex(r'''
local o = C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" then return PLATES.nameplate1 end return o(u) end
SAID = {}; local op = NS.Print; NS.Print = function(m) SAID[#SAID + 1] = m end
NS.PlateLayout.StunReport()
NS.Print = op; C_NamePlate.GetNamePlateForUnit = o
''')
said = ev('table.concat(SAID, "\\n")') or ""
check("CrowdControlListFrame" in said and "1 icon is in it" in said and "LossOfControlFrame" in said and "has hooked" in said,
      "/wx stun: what WatchX finds of it on your target's nameplate")
ex('NS.PlateLayout.Set("cc", nil); WatchXPlateEditor.Refresh()')
check(ev('(select(1, LOC:GetPoint(1)))') == "LEFT" and ev('select(2, LOC:GetPoint(1)) == PLATES.nameplate1.UnitFrame.HealthBarsContainer')
      and ev('(LOC:GetWidth())') == 30 and ev('LIST:GetScale()') == 1 and not ev('LOC.AuraItemFrame.wxFx:IsShown()'),
      "back to normal: where the game puts it, its size, nothing round it")
# the game won't let its nameplate's frames be measured at times ("Can't measure restricted regions" – an error to
# whoever asks): no error out of WatchX – not from its hook, not in chat – and the icon still moved, sized and glowing
ex(r"""
RAWPOINT, RAWW = LOC.GetPoint, LOC.GetWidth
local function no() error("Action[FrameMeasurement] failed because[Can't measure restricted regions]: attempted from: Frame:GetPoint().") end
for _, f in ipairs({ LIST, LOC, CCI, LOC.AuraItemFrame, PLATES.nameplate1.UnitFrame.HealthBarsContainer }) do
    f.GetPoint = no; f.GetWidth = no; f.GetHeight = no; f.GetEffectiveScale = no; f.GetRect = no
end
CHAT = {}; local oa = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m, ...) CHAT[#CHAT + 1] = tostring(m) return oa(self, m, ...) end
OK1, ERR1 = pcall(PLATES.nameplate1.UnitFrame.UpdateControlAnchors, PLATES.nameplate1.UnitFrame, 0)
""")
check(ev('OK1') is True, "the game places it, its frames not to be measured: no error out of WatchX's hook (%s)" % ev('ERR1'))
ex(r"""
local g = G("cc")
g:GetScript("OnMouseDown")(g, "LeftButton"); CY = 20 * 1.25; g:GetScript("OnUpdate")(g); g:GetScript("OnMouseUp")(g, "LeftButton")
CLICK("cc", "An edge and a pulsing glow")
OK2, ERR2 = pcall(PLATES.nameplate1.UnitFrame.UpdateControlAnchors, PLATES.nameplate1.UnitFrame, 0)
OK3, ERR3 = pcall(AF.RefreshList, AF, LIST)
OK4, ERR4 = pcall(AF.RefreshList, AF, DEBL)
OK5, ERR5 = pcall(NS.PlateLayout.StunReport)
""")
check(ev('OK2 and OK3 and OK4 and OK5') is True, "…moved, glowing, filled, /wx stun: no error (%s %s %s %s)" % (ev('ERR2'), ev('ERR3'), ev('ERR4'), ev('ERR5')))
check(ev('(select(1, RAWPOINT(LOC, 1)))') == "CENTER" and ev('select(2, RAWPOINT(LOC, 1)) == HB') and ev('RAWW(LOC)') == ev(C + '.s'),
      "…still where you put it, as big (its scale the plate's)")
check(ev('CCI.wxFx and CCI.wxFx:IsShown() and LOC.AuraItemFrame.wxFx:IsShown()'), "…the glow round it")
check(not any("error" in str(m) for m in ev('CHAT').values()), "…nothing in chat")
ex('NS.PlateLayout.Set("cc", nil); WatchXPlateEditor.Refresh()')
check(ev('LIST:GetScale()') == 1 and ev('RAWW(LOC)') == 30, "back to normal: its size again, though it can't say where it was")
for f in ("LIST", "LOC", "CCI", "LOC.AuraItemFrame", "PLATES.nameplate1.UnitFrame.HealthBarsContainer"):
    ex('for _, k in ipairs({ "GetPoint", "GetWidth", "GetHeight", "GetEffectiveScale", "GetRect" }) do %s[k] = nil end' % f)
# the old settings are where it starts: your old class icon size and up / down
ex('NS.db.plateSize = 22; NS.db.plateY = 8')
d = 'NS.PlateLayout.Get("class")'
check(ev(d + '.p') == "TOPLEFT" and ev(d + '.x') == -15 and ev(d + '.y') == 18 and ev(d + '.s') == 22,
      "the class icon where it's always been: left of the bar and up, 22")
# the old button glow isn't in this game (it drew nothing): no glow of WatchX's uses it any more
import glob, os, re
here = os.path.dirname(os.path.abspath(__file__))
users = [os.path.basename(f) for f in glob.glob(os.path.join(here, "..", "*.lua"))
         if re.search(r'SetTexture\("Interface\\\\Buttons\\\\UI-ActionButton-Border"', open(f, encoding="utf-8", errors="replace").read())]
check(users == [], "no glow drawn with the old button glow (it isn't in this game): %s" % (users or "none"))
# the game's stun icon "moved" a unit or two by a click that shook (before 2.52.1 a click was a move – saved so): not
# yours, where the game puts it (past a level by the bar's end); its glow and colour kept. Moved for real: yours.
ex('NS.db.plateLayout = { cc = { p = "RIGHT", x = 21, y = 0, s = 30, m = true, fx = "pulse", fc = "gold" } }; NS.PlateLayout.ver = NS.PlateLayout.ver + 1')
check(not ev('NS.PlateLayout.Get("cc").m') and ev('NS.PlateLayout.Get("cc").fx') == "pulse" and ev('NS.PlateLayout.Get("cc").fc') == "gold",
      "the stun icon nudged a unit by a click (saved before 2.52.1): where the game puts it, its gold pulse kept")
ex('NS.db.plateLayout = { cc = { p = "RIGHT", x = 40, y = 0, s = 30, m = true } }; NS.PlateLayout.ver = NS.PlateLayout.ver + 1')
check(ev('NS.PlateLayout.Get("cc").m') is True, "…moved 20 units: yours")
ex('NS.db.plateLayout = { cc = { p = "RIGHT", x = 21, y = 0, s = 36, m = true } }; NS.PlateLayout.ver = NS.PlateLayout.ver + 1')
check(ev('NS.PlateLayout.Get("cc").m') is True, "…made bigger: yours")
ex('NS.db.plateLayout = { buffs = { p = "RIGHT", x = 51, y = 0, s = 22, m = true } }; NS.PlateLayout.ver = NS.PlateLayout.ver + 1')
check(ev('NS.PlateLayout.Get("buffs").x') == 51 and ev('NS.PlateLayout.Get("buffs").m') is True, "…another group a unit or two from its spot: as you put it")
ex('NS.db.plateLayout = nil; NS.PlateLayout.ver = NS.PlateLayout.ver + 1')
# combo points (a rogue's, a druid's) on the drawn nameplate: dragged by their cast bar (named there) – right under it
# they stay while the target casts; right under the bar they go down under the cast
ex('NS.OpenSettings(); NS.OpenWindow("plates"); WatchXPlateEditor.Refresh()')
check("cast bar" in ev('WatchXPlateEditor.castLabel:GetText()'), "the drawn nameplate: the game's cast bar named (%s)" % ev('WatchXPlateEditor.castLabel:GetText()'))
check(not ev('WatchXPlateEditor.combo:IsShown()'), "…a mage: no combo points on it")
ex('''local oC = UnitClass; UnitClass = function(u) if u == "player" then return "Rogue", "ROGUE" end return oC(u) end
NS.db.plateComboWhere, NS.db.plateComboX, NS.db.plateComboY = nil, nil, nil; WatchXPlateEditor.Refresh()''')
CB = 'WatchXPlateEditor.combo'
check(ev(CB + ':IsShown()') and [round(v, 1) for v in ev('{ NS.PlateLayout.ComboBox() }').values()] == [-106, 106, -21, -10],
      "…a rogue: the combo points, right under the bar (%s)" % list(ev('{ NS.PlateLayout.ComboBox() }').values()))
check(ev('NS.PlateLayout.ComboInCast()') is True, "…there: in the cast bar's way (down under it while they cast)")
ex('''local c = WatchXPlateEditor.combo; CX, CY = 0, 0
c:GetScript("OnMouseDown")(c, "LeftButton"); CX, CY = 3 * 1.25, -10 * 1.25; c:GetScript("OnUpdate")(c); c:GetScript("OnMouseUp")(c, "LeftButton")''')
check(ev('NS.db.plateComboY') == -12 and ev('NS.db.plateComboX') is None,
      "dragged down by 10: snapped right under the cast bar (-12), in the middle still (%s, %s)" % (ev('NS.db.plateComboY'), ev('NS.db.plateComboX')))
check(ev('NS.PlateLayout.ComboInCast()') is False, "…clear of the cast bar now: they stay while it casts")
ex('local c = WatchXPlateEditor.combo; c:GetScript("OnEnter")(c)')
check("clear of their cast bar" in ev('WatchXPlateEditor.status:GetText()'), "…pointed at: it says so (%s)" % ev('WatchXPlateEditor.status:GetText()'))
ex('''local c = WatchXPlateEditor.combo; CX, CY = 0, 0
c:GetScript("OnMouseDown")(c, "LeftButton"); CX, CY = 20 * 1.25, -30 * 1.25; c:GetScript("OnUpdate")(c); c:GetScript("OnMouseUp")(c, "LeftButton")''')
check(ev('NS.db.plateComboY') == -42 and ev('NS.db.plateComboX') == 20, "…anywhere: on whole units (20, -42)")
ex('''local c = WatchXPlateEditor.combo; CX, CY = 0, 0
c:GetScript("OnMouseDown")(c, "LeftButton"); CX, CY = 1, 1; c:GetScript("OnUpdate")(c); c:GetScript("OnMouseUp")(c, "LeftButton")''')
check(ev('NS.db.plateComboY') == -42 and ev('NS.db.plateComboX') == 20, "…a click that shakes: nothing moved")
ex('MENU = nil; NS.ShowMenu = function(a, t, items) MENU = items end; local c = WatchXPlateEditor.combo; c:GetScript("OnMouseUp")(c, "RightButton")')
def menu(text): return 'for _, it in ipairs(MENU) do if not it.head and it[1]:find(%r, 1, true) then it[2]() end end' % text
ex(menu("Above the name"))
check(ev('NS.db.plateComboWhere') == "over" and ev('NS.PlateLayout.ComboInCast()') is False, "right-click: Above the name")
ex('local c = WatchXPlateEditor.combo; c:GetScript("OnMouseUp")(c, "RightButton"); ' + menu("Back to normal"))
check(ev('NS.db.plateComboWhere') is None and ev('NS.db.plateComboX') is None and ev('NS.db.plateComboY') is None, "…Back to normal: right under the bar")
ex('local c = WatchXPlateEditor.combo; c:GetScript("OnMouseUp")(c, "RightButton"); ' + menu("On your target's nameplate"))
check(ev('NS.db.plateCombo') is False and ev(CB + ':GetAlpha()') < 0.5, "…switched off there: faint")
ex('NS.db.plateCombo = nil; UnitClass = function() return "Mage", "MAGE" end; WatchXPlateEditor.Refresh()')
ui = ui_source()
check("drag them on the nameplate in Settings > Nameplates" in ui, "the combo points' page: where to drag them")
news4 = ui[ui.index('{ v = "2.52.4"'):ui.index('{ v = "2.52.3"')]
check("Combo points: drag them by the cast bar" in news4, "What's new 2.52.4: the combo points by the cast bar")
check("by the target's cast bar" in open(os.path.join(here, "..", "README.md"), encoding="utf-8").read(), "README")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("plate layout:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
