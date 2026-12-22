# The whole game dark (DarkGame.lua): with the Dark look, the game's own frames take its grey – bars, unit frames,
# the minimap, windows as they open. Icons, portraits, bar fills, glows, highlights, what the game coloured, class
# power, cooldowns, parchment and big pictures keep their colour; another addon's frame isn't touched. The game puts
# one back white: grey again. Off: every one back as it was, at once. Not the Dark look: nothing. /wx dark, /wx dark here.
import sys
from harness import load, errors

STUBS = r'''
WatchXDB = { theme = "dark", wizardSeen = true, darkWalk = true }   -- (the frames searched: the rules; the list – darklist_test)
-- a real post-hook (the game's way): the hooked one runs, then the hook with the same arguments
function hooksecurefunc(a, b, c)
    local t, k, fn = a, b, c
    if type(a) == "string" then t, k, fn = _G, a, b end
    local orig = type(t) == "table" and t[k]
    if type(orig) ~= "function" then return end
    t[k] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
-- this client gives a picture's number, not its path (the coins here, as in game)
local FILEID = { ["interface\\moneyframe\\ui-goldicon"] = 237618, ["interface\\moneyframe\\ui-silvericon"] = 237620,
    ["interface\\moneyframe\\ui-coppericon"] = 237617 }
function methods:SetTexture(t) self.__tex = type(t) == "string" and FILEID[t:lower()] or t end
function methods:SetDesaturated(v) self.__desat = v and true or false end
function methods:IsDesaturated() return self.__desat or false end
function methods:GetParentKey() return self.__key end
function methods:IsObjectType(k) return self.__kind == k end
local REGION = { Texture = true, FontString = true, MaskTexture = true }
function methods:GetRegions() local t = {} for _, f in ipairs(FRAMES) do if f.__parent == self and REGION[f.__kind] then t[#t + 1] = f end end return unpack(t) end
function methods:GetChildren() local t = {} for _, f in ipairs(FRAMES) do if f.__parent == self and not REGION[f.__kind] then t[#t + 1] = f end end return unpack(t) end
local function tex(parent, key, atlas, file, layer, w, h)
    local t = parent:CreateTexture()
    t.__key = key
    if key then parent[key] = t end
    if atlas then t:SetAtlas(atlas) end
    if file then t:SetTexture(file) end
    t:SetDrawLayer(layer or "ARTWORK")
    t.__w, t.__h = w or 40, h or 40
    return t
end
local function frame(kind, name, parent, key) local f = CreateFrame(kind, name, parent); f.__key = key; if key then parent[key] = f end return f end
-- the player frame: its ring, the portrait, the resting glow, the health bar, combo points
PlayerFrame = frame("Frame", "PlayerFrame", UIParent)
local pc = frame("Frame", nil, PlayerFrame, "PlayerFrameContainer")
P_FRAME = tex(pc, "FrameTexture", "UI-HUD-UnitFrame-Player-PortraitOn")
P_PORTRAIT = tex(pc, "PlayerPortrait", nil, 136243)
P_STATUS = tex(pc, "StatusTexture", "UI-HUD-UnitFrame-Player-PortraitOn-Status")
local hb = frame("StatusBar", nil, PlayerFrame, "HealthBar")
P_FILL = hb:GetStatusBarTexture(); P_FILL:SetAtlas("UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health")
P_HBG = tex(hb, "Background", nil, "Interface\\Buttons\\WHITE8X8")
local cp = frame("Frame", "RogueComboPointBarFrame", PlayerFrame)
CP_TEX = tex(cp, "Point1", "ClassOverlay-ComboPoint")
-- the target: its ring grey, the reaction colour the game set kept
TargetFrame = frame("Frame", "TargetFrame", UIParent)
T_FRAME = tex(TargetFrame, "FrameTexture", "UI-HUD-UnitFrame-Target-PortraitOn")
T_REP = tex(TargetFrame, "ReputationColor", "UI-HUD-UnitFrame-Target-PortraitOn-Type"); T_REP:SetVertexColor(1, 0, 0)
T_LATE = tex(TargetFrame, "EliteFrame")   -- (empty as you log in: the game gives it its art for an elite)
-- the party: a member's frame
PartyFrame = frame("Frame", "PartyFrame", UIParent)
P1_EDGE = tex(frame("Button", "PartyMemberFrame1", PartyFrame), "Texture", "UI-HUD-UnitFrame-Party-PortraitOn")
-- the action bar: the gryphon, a button's edge; its icon, highlight, flash, a green (equipped) edge, the cooldown
MainActionBar = frame("Frame", "MainActionBar", UIParent)
GRYPHON = tex(MainActionBar, "LeftEndCap", "UI-HUD-ActionBar-Gryphon-Left")
local b = frame("CheckButton", "ActionButton1", MainActionBar)
AB_ICON = tex(b, "icon", nil, 135808)
AB_BORDER = tex(b, "NormalTexture", "UI-HUD-ActionBar-IconFrame")
AB_HL = tex(b, nil, "UI-HUD-ActionBar-IconFrame-Mouseover", nil, "HIGHLIGHT")
AB_FLASH = tex(b, "Flash", "UI-HUD-ActionBar-IconFrame-Flash")
AB_EQUIP = tex(b, "Border", "UI-HUD-ActionBar-IconFrame-Border"); AB_EQUIP:SetVertexColor(0, 1, 0)
local cd = frame("Cooldown", "ActionButton1Cooldown", b)
CD_TEX = tex(cd, nil, nil, "Interface\\Cooldown\\star4")
-- the minimap: its edge; an addon's button on it – its ring grey, its icon kept
MinimapCluster = frame("Frame", "MinimapCluster", UIParent)
MM_BORDER = tex(MinimapCluster, "BorderTop", "UI-HUD-Minimap-Frame-Top")
local lb = frame("Button", "LibDBIcon10_Questie", Minimap)
LDB_BORDER = tex(lb, "border", nil, "Interface\\Minimap\\MiniMap-TrackingBorder")
LDB_ICON = tex(lb, "icon", nil, "Interface\\Icons\\INV_Misc_Book_09")
-- the micro menu: the frame round its buttons (it stayed brown)
MicroMenuContainer = frame("Frame", "MicroMenuContainer", UIParent)
MICRO_EDGE = tex(MicroMenuContainer, "Background", nil, "Interface\\MainMenuBar\\UI-MicroMenu-Frame", "BACKGROUND", 330, 44)
-- its buttons: their backgrounds grey, their symbols in colour (a picture file or an atlas, any size – they went grey)
local mb = frame("Button", "ProfessionMicroButton", MicroMenuContainer); mb.__w, mb.__h = 28, 58
MB_BG = tex(mb, "Background", "UI-HUD-MicroMenu-ButtonBG-Up", nil, "BACKGROUND", 28, 58)
MB_ICON = tex(mb, nil, nil, "Interface\\Buttons\\UI-MicroButton-Professions-Up", "ARTWORK", 28, 58); mb.__nt = MB_ICON
local qb = frame("Button", "QuestLogMicroButton", MicroMenuContainer); qb.__w, qb.__h = 32, 41
MB_ICON2 = tex(qb, nil, "UI-HUD-MicroMenu-Questlog-Up", nil, "ARTWORK", 32, 41); qb.__nt = MB_ICON2
-- a bag's button outside the bags' bar (this client): its gold edge (it stayed gold), its icon kept
local bag = frame("Button", "CharacterBag0Slot", UIParent)
BAGBTN_EDGE = tex(bag, "NormalTexture", "bag-border", nil, "ARTWORK", 30, 30)
BAGBTN_ICON = tex(bag, "icon", nil, 133639, "ARTWORK", 30, 30)
-- windows (closed now): the character window, a quest giver's – parchment kept
CharacterFrame = frame("Frame", "CharacterFrame", UIParent); CharacterFrame:Hide()
local nine = frame("Frame", nil, CharacterFrame, "NineSlice")
WIN_EDGE = tex(nine, "TopEdge", "UI-Frame-Metal-EdgeTop")
WIN_CORNER = tex(nine, "TopLeftCorner", "UI-Frame-PortraitMetal-CornerTopLeft")
WIN_PORTRAIT = tex(CharacterFrame, "portrait", nil, 136243)
WIN_BG = tex(CharacterFrame, "Bg", nil, "Interface\\FrameGeneral\\UI-Background-Rock", "BACKGROUND", 338, 424)
local model = frame("PlayerModel", "CharacterModelScene", CharacterFrame)
MODEL_TEX = tex(model, "BackgroundTopLeft", nil, 131074)
-- the trade window: its edge grey; the green light on your side (and theirs) once Trade is pressed: kept
TradeFrame = frame("Frame", "TradeFrame", UIParent); TradeFrame:Hide()
TR_EDGE = tex(TradeFrame, "TopEdge", "UI-Frame-Metal-EdgeTop")
local thp = frame("Frame", "TradeHighlightPlayer", TradeFrame)
TR_LIGHT = thp:CreateTexture(); TR_LIGHT.__name = "TradeHighlightPlayerTop"; TR_LIGHT:SetTexture("Interface\\TradeFrame\\UI-TradeFrame-Highlight")
TR_LIGHT:SetDrawLayer("BACKGROUND"); TR_LIGHT.__w, TR_LIGHT.__h = 170, 14
local thr = frame("Frame", "TradeHighlightRecipient", TradeFrame)
TR_THEIRS = thr:CreateTexture(); TR_THEIRS.__name = "TradeHighlightRecipientMiddle"; TR_THEIRS:SetTexture("Interface\\TradeFrame\\UI-TradeFrame-Highlight")
-- the Equipment Manager in it: a set's button – its edge grey, the light on the one you picked kept
local pane = frame("Frame", nil, CharacterFrame, "EquipmentManagerPane")
local setb = frame("Button", nil, pane); setb.__w, setb.__h = 169, 46
SET_BG = tex(setb, "BgMiddle", "Char-Stat-Middle")
SET_PICKED = tex(setb, "SelectedBar", nil, 136245)
SET_PICKED2 = tex(setb, nil, "Options_List_Selected")
QuestFrame = frame("Frame", "QuestFrame", UIParent); QuestFrame:Hide()
Q_EDGE = tex(QuestFrame, "TopEdge", "UI-Frame-Metal-EdgeTop")
Q_PARCH = tex(QuestFrame, "Background", "QuestBG-Parchment", nil, "BACKGROUND", 300, 400)
Q_PAGE = tex(QuestFrame, nil, nil, 383588, "BACKGROUND", 300, 400)
-- another addon's mark on the best reward: a coin on a frame of its own (keyed by it) – its gold kept, by its key or
-- by the coin's number (no path on this client)
local reward = frame("Button", "QuestInfoRewardsFrameQuestInfoItem1", QuestFrame); reward.__w, reward.__h = 147, 41
local mark = frame("Frame", nil, reward, "STBU_BestValueOverlay"); mark:EnableMouse(false)
COIN_TEX = tex(mark, "CoinTex", nil, "Interface\\MoneyFrame\\UI-GoldIcon", "OVERLAY", 14, 14)
COIN_BADGE = tex(mark, "Badge", nil, "Interface\\MoneyFrame\\UI-SilverIcon", "OVERLAY", 14, 14)
-- another addon's frame: not the game's – untouched
SomeAddonFrame = frame("Frame", "SomeAddonFrame", UIParent)
OTHER = tex(SomeAddonFrame, "Edge", "UI-Frame-Metal-EdgeTop")
-- the game's XP bar: its frame art grey (a piece with no name too, by its atlas); WatchX's quest colours on it kept –
-- a plain white picture coloured by a gradient (no name, no atlas), and one WatchX says is its own
MainStatusTrackingBarContainer = frame("Frame", "MainStatusTrackingBarContainer", UIParent)
local xsb = frame("StatusBar", nil, MainStatusTrackingBarContainer, "StatusBar")
XP_ART = tex(xsb, "BarFrameTexture", "UI-HUD-ExperienceBar-Frame")
XP_DIV = tex(xsb, nil, "UI-HUD-ExperienceBar-Divider")
XP_SEG = tex(xsb, nil, nil, "Interface\\Buttons\\WHITE8X8")
XP_OWN = tex(xsb, "Mine", nil, "Interface\\Common\\Common-Input-Border")
-- another addon's pin on the minimap (no name, a picture file of its own): untouched
local pin = frame("Frame", nil, Minimap)
PIN_TEX = tex(pin, nil, nil, "Interface\\AddOns\\Questie\\Icons\\available.blp")
-- the bags: Clean Up Bags (a small button, its picture a symbol) kept; a symbol button by a picture file too; the
-- window's edge and a wide tab grey
ContainerFrameCombinedBags = frame("Frame", "ContainerFrameCombinedBags", UIParent); ContainerFrameCombinedBags:Hide()
BAG_EDGE = tex(ContainerFrameCombinedBags, "TopEdge", "UI-Frame-Metal-EdgeTop")
local sort = frame("Button", nil, ContainerFrameCombinedBags, "SortButton"); sort.__w, sort.__h = 28, 26
SORT_TEX = tex(sort, nil, "bags-button-autosort-up"); sort.__nt = SORT_TEX
local sym = frame("Button", nil, ContainerFrameCombinedBags); sym.__w, sym.__h = 24, 24
SYM_TEX = tex(sym, nil, nil, 130838); sym.__nt = SYM_TEX
local tab = frame("Button", nil, ContainerFrameCombinedBags, "Tab1"); tab.__w, tab.__h = 90, 32
TAB_TEX = tex(tab, nil, nil, 130841); tab.__nt = TAB_TEX
-- the minimap's mail and calendar (the game's art – but symbols): kept
MAIL_TEX = tex(MinimapCluster, "MailFrame", "UI-HUD-Minimap-Mail-Up")
CAL_TEX = tex(MinimapCluster, "CalendarButton", "UI-HUD-Calendar-1-Up")
-- the colour picker (closed now): its edge grey, its wheel and brightness in colour (the colour wheel came out grey)
ColorPickerFrame = frame("Frame", "ColorPickerFrame", UIParent); ColorPickerFrame:Hide()
CP_EDGE = tex(frame("Frame", nil, ColorPickerFrame, "Border"), "TopEdge", "UI-Frame-Metal-EdgeTop")
local cpc = frame("Frame", nil, ColorPickerFrame, "Content")
local sel = frame("ColorSelect", nil, cpc, "ColorPicker")
CP_WHEEL = tex(sel, "Wheel", nil, 131080, "ARTWORK", 128, 128)
CP_VALUE = tex(sel, "Value", nil, 131081, "ARTWORK", 32, 128)
CP_SWATCH = tex(cpc, "ColorSwatchCurrent", nil, 131082, "ARTWORK", 47, 25)
-- the game's names are its own; an addon's aren't
function issecurevariable(name) name = tostring(name) return not (name:find("^LibDBIcon") or name:find("^SomeAddon")) end
FOCI = nil
function GetMouseFoci() return FOCI and { FOCI } or {} end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function grey(t) local r, g, b = t:GetVertexColor() return t.__desat == true and math.abs(r - 0.36) < 0.01 and math.abs(b - 0.375) < 0.01 end
function plain(t) local r, g, b = t:GetVertexColor() return not t.__desat and r == 1 and g == 1 and b == 1 end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
''')
def grey(n): return ev('grey(%s)' % n)
def plain(n): return ev('plain(%s)' % n)

# 1) the Dark look, logged in: the game's frames grey
check(ev('NS.DarkGame.On()'), "the Dark look: the whole game dark – on by itself")
for n, what in [("P_FRAME", "the player frame's ring"), ("T_FRAME", "the target's ring"), ("GRYPHON", "the action bar's gryphon"),
                ("AB_BORDER", "an action button's edge"), ("MM_BORDER", "the minimap's edge"),
                ("XP_ART", "the XP bar's frame"), ("MICRO_EDGE", "the micro menu's frame"), ("MB_BG", "a micro menu button's background"), ("BAGBTN_EDGE", "a bag button's edge"), ("XP_DIV", "the XP bar's divider (no name, the game's atlas)")]:
    check(grey(n), "grey: " + what)
# after a loading screen: all of it at once, behind it (nothing left for later)
ex('NS.DarkGame.Restore(); fire("PLAYER_ENTERING_WORLD", false, true)')
check(grey("P_FRAME") and grey("GRYPHON") and grey("AB_BORDER") and grey("MICRO_EDGE") and grey("BAGBTN_EDGE") and grey("MM_BORDER"),
      "a loading screen: dark at once, while it's still up – no time passed")
ex('fire("LOADING_SCREEN_DISABLED"); tick(4, 0.1)')
# a loading screen after that (an instance, a portal): nothing gone through at all – the frames stay as they were
ex('NS.DarkGame.Restore(); fire("PLAYER_ENTERING_WORLD", false, false); fire("LOADING_SCREEN_DISABLED"); tick(4, 0.1)')
check(plain("P_FRAME") and plain("GRYPHON") and plain("AB_BORDER") and plain("MICRO_EDGE") and plain("MM_BORDER"),
      "an instance's loading screen: no work at all (not at once, not as it goes, not at 3 s)")
ex('fire("PLAYER_ENTERING_WORLD", false, true); fire("LOADING_SCREEN_DISABLED"); tick(4, 0.1)')
check(grey("P_FRAME") and grey("GRYPHON") and grey("MICRO_EDGE"), "…a /reload: dark again")
# 2) what keeps its colour
for n, what in [("P_PORTRAIT", "the portrait"), ("P_STATUS", "the resting glow"), ("P_FILL", "the health bar's fill"),
                ("P_HBG", "a colour (no picture)"), ("CP_TEX", "combo points"), ("T_REP", "the target's reaction colour (the game's)"),
                ("AB_ICON", "a spell's icon"), ("MB_ICON", "a micro menu button's symbol (a picture file)"),
                ("MB_ICON2", "a micro menu button's symbol (an atlas)"), ("BAGBTN_ICON", "a bag's picture"), ("AB_HL", "the highlight"), ("AB_FLASH", "the flash"),
                ("AB_EQUIP", "an equipped item's green edge"), ("CD_TEX", "the cooldown"), ("LDB_ICON", "an addon button's icon"),
                ("LDB_BORDER", "an addon's minimap button (its ring too)"), ("OTHER", "another addon's frame"),
                ("XP_SEG", "WatchX's quest colour on the game's XP bar (plain white, coloured by a gradient)"),
                ("PIN_TEX", "another addon's pin on the minimap")]:
    check(not grey(n), "kept: " + what)
check(ev('(T_REP:GetVertexColor())') == 1 and ev('(select(2, T_REP:GetVertexColor()))') == 0, "…the reaction colour still red")
# WatchX's own picture, said so: never grey – and one greyed before it was said: its colour back
check(grey("XP_OWN"), "(a named picture on the XP bar: grey – till WatchX says it's its own)")
ex('NS.DarkKeep(XP_OWN)')
check(not grey("XP_OWN"), "WatchX says it's its own: back at once, and kept")
ex('fire("PLAYER_LEVEL_UP"); tick(1, 0.1)')
check(not grey("XP_OWN"), "…and stays so")
# 3) a window: grey as it opens – its portrait, the model, a big picture and parchment kept
check(not grey("WIN_EDGE"), "the character window, closed: not yet")
ex('CharacterFrame:Show(); QuestFrame:Show(); tick(0.3, 0.05)')
ex('ColorPickerFrame:Show(); tick(0.3, 0.05)')
check(grey("CP_EDGE"), "the colour picker: its edge grey")
check(plain("CP_WHEEL") and plain("CP_VALUE") and plain("CP_SWATCH"), "…its colour wheel, brightness and colours in colour (not grey)")
ex('ColorPickerFrame:Hide()')
check(grey("WIN_EDGE") and grey("WIN_CORNER"), "opened: its edge and its corner (round the portrait) grey")
check(not grey("WIN_PORTRAIT") and not grey("MODEL_TEX") and not grey("WIN_BG"), "…its portrait, the 3D model, the big background kept")
check(not grey("SET_PICKED") and not grey("SET_PICKED2"), "the Equipment Manager: the light on the set you picked kept (its key, an atlas)")
check(grey("Q_EDGE") and not grey("Q_PARCH") and not grey("Q_PAGE"), "a quest giver's window: the edge grey, the parchment kept (atlas and page)")
ex('TradeFrame:Show(); tick(0.3, 0.05)')
check(grey("TR_EDGE") and not grey("TR_LIGHT") and not grey("TR_THEIRS"),
      "the trade window: its edge grey, the green light once Trade is pressed kept (yours and theirs)")
ex('ContainerFrameCombinedBags:Show(); tick(0.3, 0.05)')
check(grey("BAG_EDGE") and grey("TAB_TEX"), "the bags opened: the window's edge and a wide tab grey")
check(not grey("COIN_TEX") and not grey("COIN_BADGE"), "another addon's coin on the best reward: gold kept (by its key, by the coin's number)")
check(not grey("SORT_TEX"), "…Clean Up Bags kept – easy to see")
check(not grey("SYM_TEX"), "…a small symbol button (a picture file) kept")
check(not grey("MAIL_TEX") and not grey("CAL_TEX"), "the minimap's mail and calendar: kept")
# 4) the game changes a grey one (in a fight too): that one alone, at once – no time, no frame gone through
check(grey("P1_EDGE"), "a party member's frame: grey")
ex('P_FRAME:SetVertexColor(1, 1, 1); P_FRAME:SetDesaturated(false)')
check(grey("P_FRAME"), "the game put the player frame's ring back white: grey again at once")
ex('GRYPHON:SetVertexColor(1, 0.2, 0.2)')
check(ev('(GRYPHON:GetVertexColor())') == 1 and ev('(select(2, GRYPHON:GetVertexColor()))') < 0.3 and not ev('GRYPHON.__desat'),
      "the game coloured the gryphon: its colour kept (not greyed)")
ex('AB_BORDER:SetVertexColor(0.5, 0.5, 1)')
check(ev('(AB_BORDER:GetVertexColor())') == 0.5 and not ev('AB_BORDER.__desat'), "a button's edge the game made blue (no mana): blue, not greyed")
ex('AB_BORDER:SetVertexColor(1, 1, 1)')
check(grey("AB_BORDER"), "…usable again (the game's white): grey at once")
ex('AB_BORDER:SetAtlas("UI-HUD-ActionBar-IconFrame-Glow")')
check(plain("AB_BORDER"), "the game puts a glow in a grey one: its colour, at once")
ex('AB_BORDER:SetAtlas("UI-HUD-ActionBar-IconFrame")')
check(grey("AB_BORDER"), "…the frame's picture back in it: grey at once")
check(not grey("T_LATE"), "(an empty picture as you log in: nothing to grey)")
ex('T_LATE:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold")')
check(grey("T_LATE"), "…the game gives it the frame's art (an elite target): grey at once")
# in a fight: a new target, the bar, a form, the party – no frame gone through at all
ex('T_NEW = TargetFrame:CreateTexture(); T_NEW.__key = "NewEdge"; T_NEW:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn"); T_NEW:SetDrawLayer("ARTWORK"); T_NEW.__w, T_NEW.__h = 40, 40')
ex('for i = 1, 20 do fire("PLAYER_TARGET_CHANGED"); fire("PLAYER_FOCUS_CHANGED"); fire("ACTIONBAR_SLOT_CHANGED", 1); fire("ACTIONBAR_PAGE_CHANGED"); fire("UPDATE_SHAPESHIFT_FORMS"); fire("UNIT_PET", "player"); fire("GROUP_ROSTER_UPDATE") end; tick(1, 0.1)')
check(plain("T_NEW"), "a new target, the bar, a form, a pet, the party (×20): no frame gone through – no work in a fight")
# a party member's frame the game builds: gone through then
ex('local m = CreateFrame("Button", "PartyMemberFrame2", PartyFrame); P2_EDGE = m:CreateTexture(); P2_EDGE.__key = "Texture"; P2_EDGE:SetAtlas("UI-HUD-UnitFrame-Party-PortraitOn"); P2_EDGE:SetDrawLayer("ARTWORK"); P2_EDGE.__w, P2_EDGE.__h = 40, 40')
ex('fire("GROUP_ROSTER_UPDATE"); tick(0.3, 0.05)')
check(grey("P2_EDGE"), "a party member's frame the game built: gone through as it's there")
# 5) off: every one back, at once; the one the game coloured left as the game made it
n_grey = ev('NS.DarkGame.Count()')
check(n_grey >= 9, "%d pictures grey" % n_grey)
ex('CHATLINES = {}; SlashCmdList.WATCHX("dark off")')
check(not ev('NS.DarkGame.On()') and ev('NS.db.darkGame') == False, "/wx dark off: off")
check(all(plain(n) for n in ["P_FRAME", "T_FRAME", "AB_BORDER", "MM_BORDER", "WIN_EDGE", "WIN_CORNER", "Q_EDGE", "XP_ART"]),
      "…every grey one back as it was (white, not greyed) – no reload")
check(ev('NS.DarkGame.Count()') == 0 and ev('said("the game\'s own colours are back")'), "…none left, and it says so")
check(ev('(select(2, GRYPHON:GetVertexColor()))') < 0.3, "…the gryphon the game coloured: still the game's colour")
# 6) a frame changes while it's off: nothing
ex('fire("PLAYER_TARGET_CHANGED"); tick(1, 0.1)')
check(plain("T_FRAME"), "off: a new target – nothing greyed")
ex('P_FRAME:SetVertexColor(1, 1, 1); AB_BORDER:SetAtlas("UI-HUD-ActionBar-IconFrame"); T_LATE:SetAtlas("UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold")')
check(plain("P_FRAME") and plain("AB_BORDER") and plain("T_LATE"), "off: the game changes one it greyed before – left as the game made it")
# 7) on again: grey again
ex('SlashCmdList.WATCHX("dark on"); tick(0.5, 0.05)')
check(grey("P_FRAME") and grey("WIN_EDGE") and grey("AB_BORDER"), "/wx dark on: grey again (the open windows too)")
# 8) the settings: Look – The whole game dark too; the switch off and on
ex('NS.OpenWindow("main"); tick(0.2, 0.1)')
found = ev('(function() for _, f in ipairs(FRAMES) do if f.__kind == "FontString" and tostring(f:GetText()):find("The whole game dark too", 1, true) then return true end end return false end)()')
check(found, "Settings > WatchX, Look: 'The whole game dark too'")
ex('NS.SetDarkGame(false)')
check(plain("P_FRAME"), "…switched off there: back at once")
ex('NS.SetDarkGame(true); tick(0.5, 0.05)')
check(grey("P_FRAME"), "…and on")
# 9) /wx dark here: what WatchX made of the frame under the mouse
ex('CHATLINES = {}; FOCI = PlayerFrame.PlayerFrameContainer; SlashCmdList.WATCHX("dark here")')
lines = "\n".join(str(v) for v in ev('CHATLINES').values())
print("    " + lines.replace("\n", "\n    ")[:900])
check("PlayerFrame" in lines and "grey" in lines and "kept (portrait)" in lines and "kept (statustexture)" in lines,
      "/wx dark here: the frame, each picture – grey or kept and why")
ex('CHATLINES = {}; FOCI = QuestInfoRewardsFrameQuestInfoItem1; SlashCmdList.WATCHX("dark here")')
lines = "\n".join(str(v) for v in ev('CHATLINES').values())
check("kept (a coin)" in lines, "/wx dark here over a reward: what lies on it too (an addon's coin – kept)")
# 10) not the Dark look: nothing, and back
ex('NS.db.theme = nil; NS.DarkGame.Refresh()')
check(not ev('NS.DarkGame.On()') and plain("P_FRAME") and plain("WIN_EDGE"), "not the Dark look: the game's own colours")
ex('CHATLINES = {}; SlashCmdList.WATCHX("dark on")')
check(ev('said("with the Dark look")'), "…/wx dark on: 'with the Dark look'")
ex('NS.db.theme = "dark"; NS.DarkGame.Refresh(); tick(0.5, 0.05)')
# 11) a little each frame: with a slow clock the work is spread over frames, and all done
ex('NS.DarkGame.Restore(); PROF = 0; debugprofilestop = function() PROF = PROF + 0.4; return PROF end; NS.DarkGame.All(); tick(0.05, 0.05)')
part = ev('NS.DarkGame.Count()')
ex('tick(1, 0.05)')
full = ev('NS.DarkGame.Count()')
check(part < full and grey("WIN_EDGE") and grey("P_FRAME"), "spread over frames: %d after one, %d after a few – all of them" % (part, full))

# 12) /wx dark record: each grey picture's place, as a hand-written list says it (kept ones not)
ex('debugprofilestop = function() return T * 1000 end; CHATLINES = {}; SlashCmdList.WATCHX("dark record")')
check(ev('said("Recording now")') and ev('NS.db.darkRecording') == True, "/wx dark record: recording, and says what to open")
ex('BankFrame = CreateFrame("Frame", "BankFrame", UIParent); BankFrame:Hide(); BANK_EDGE = BankFrame:CreateTexture(); BANK_EDGE.__key = "TopEdge"; BankFrame.TopEdge = BANK_EDGE; BANK_EDGE:SetAtlas("UI-Frame-Metal-EdgeTop"); BANK_EDGE:SetDrawLayer("ARTWORK")')
ex('NS.DarkGame.All(); tick(0.3, 0.05); BankFrame:Show(); tick(0.5, 0.05)')
rec = ev('NS.db.darkRecord')
paths = dict(rec.items()) if rec else {}
print("    %d recorded, e.g. %s" % (len(paths), sorted(paths)[:4]))
check(paths.get("PlayerFrame.PlayerFrameContainer.FrameTexture") == "grey", "the player frame's ring: by its keys")
check(paths.get("CharacterFrame.NineSlice.TopEdge") == "grey", "a window opened before: its edge")
check(paths.get("BankFrame.TopEdge") == "grey", "a window opened while recording: its edge")
div = [p for p in paths if p.startswith("MainStatusTrackingBarContainer.StatusBar#")]
check(len(div) >= 1 and ev('NS.DarkGame.Path(XP_DIV)') in div, "the XP bar's divider (no name, no key): by its place – " + str(div[:2]))
check("PlayerFrame.PlayerFrameContainer.PlayerPortrait" not in paths and not any("icon" in p.lower() for p in paths),
      "kept ones (the portrait, icons) not in it")
check(ev('NS.DarkGame.Path(LDB_BORDER)') is None or "LibDBIcon10_Questie.border" not in paths, "an addon's minimap button not in it")
ex('CHATLINES = {}; SlashCmdList.WATCHX("dark record")')
check(ev('said("pictures recorded")') and ev('NS.db.darkRecording') is None, "/wx dark record again: stopped, how many – /reload to save")
# the recording out of the saved settings a week after it stopped (the tool keeps it): read and written at each /reload
check(type(ev('NS.db.darkRecordDone')) in (int, float), "…stopped: when, kept")
ex('NS.DarkGame.Tidy()')
check(ev('NS.db.darkRecord') is not None, "…a login within the week: the recording still there (for the tool)")
ex('NS.db.darkRecordDone = time() - 8 * 24 * 3600; NS.DarkGame.Tidy()')
check(ev('NS.db.darkRecord') is None and ev('NS.db.darkRecordDone') is None, "…a login after it: gone from the saved settings")
ex('NS.db.darkRecord = { ["X.Y"] = "grey" }; NS.DarkGame.Tidy()')
check(ev('NS.db.darkRecord') is None, "…an old one with no date (from before): gone at the next login")
ex('NS.db.darkRecord = { ["X.Y"] = "grey" }; NS.db.darkRecording = true; NS.DarkGame.Tidy()')
check(ev('NS.db.darkRecord') is not None, "…recording still: kept")
ex('NS.db.darkRecording = nil; NS.db.darkRecord = nil')

# the raid panel's own art: its panel (gold edge, a big picture), its picked tab, the marker buttons' edges – dark;
# its icons and marks keep their colour
for at, want in [("GM-bgOpen-party-regulars", "frame"), ("GM-tab-selected", "frame"), ("GM-button-marker-disabled", "frame"),
                 ("GM-icon-readyCheck", "icon"), ("GM-raidMarker1", "art")]:
    check(ev('NS.DarkGame.AtlasKind("%s")' % at) == want, "the raid panel: %s %s (%s)" % (at, want, ev('NS.DarkGame.AtlasKind("%s")' % at)))
# /wx dark frame <Name>: every picture of a window written down (the raid panel's gold edge: what keeps it)
ex('''local f = CreateFrame("Frame", "WXTestPanel", UIParent); local t = f:CreateTexture(nil, "BORDER"); f.Edge = t
t:SetTexture("Interface\\RaidFrame\\RaidPanel-Border"); CHATLINES = {}; SlashCmdList.WATCHX("dark frame WXTestPanel")''')
fr = [str(v) for v in (ev('NS.db.darkFrame') or {}).values()]
check(len(fr) >= 2 and fr[0].startswith("frame WXTestPanel") and any(l.startswith("WXTestPanel#1 | file") for l in fr) and ev('said("Recorded")'),
      "/wx dark frame WXTestPanel: its pictures written down (%s)" % fr[:2])
ex('CHATLINES = {}; SlashCmdList.WATCHX("dark frame")')
check(ev('said("hold the mouse over the window") or said("Recorded")'), "…no name: the window under the mouse, or what to do (%s)" % ev("CHATLINES[#CHATLINES]"))
ex('NS.db.darkFrame = nil')

# 13) /wx dark plate: every picture of the target's name plate written down (no target: says what to do)
ex('CHATLINES = {}; SlashCmdList.WATCHX("dark plate")')
check(ev('said("No nameplate is shown")') and "0 plates shown" in str(list((ev('NS.db.darkPlate') or {}).values())), "/wx dark plate, no plate: says so, and writes that down")
ex(r"""
NamePlate1 = CreateFrame("Frame", "NamePlate1", UIParent)
local uf = CreateFrame("Frame", nil, NamePlate1); uf.__key = "UnitFrame"; NamePlate1.UnitFrame = uf
local hb = CreateFrame("StatusBar", nil, uf); hb.__key = "healthBar"; uf.healthBar = hb
local b = hb:CreateTexture(); b.__key = "border"; hb.border = b; b:SetAtlas("nameplates-border"); b:SetDrawLayer("OVERLAY")
local l = uf:CreateTexture(); l:SetTexture("Interface\\Tooltips\\Nameplate-Border"); l:SetDrawLayer("ARTWORK")
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" then return NamePlate1 end end
CHATLINES = {}; SlashCmdList.WATCHX("dark plate")
""")
lines = ev('NS.db.darkPlate') or {}
lines = [lines[k] for k in sorted(lines)] if hasattr(lines, "keys") else list(lines)
print("    " + "\n    ".join(str(l) for l in lines))
check(ev('said("2 pictures of the target")') and any(str(l).startswith("NamePlate1.UnitFrame.healthBar.border | atlas nameplates-border | OVERLAY") for l in lines)
      and any(str(l).startswith("NamePlate1.UnitFrame#1 | file Interface\\Tooltips\\Nameplate-Border") for l in lines),
      "/wx dark plate: each picture of the target's plate by its place, its art, its layer")
ex('C_NamePlate.GetNamePlateForUnit = function() return nil end; C_NamePlate.GetNamePlates = function() return { NamePlate1 } end; CHATLINES = {}; SlashCmdList.WATCHX("dark plate")')
print("    " + "\n    ".join(str(v) for v in (ev("NS.db.darkPlate") or {}).values()))
check(ev('said("pictures of a nameplate")'), "/wx dark plate, no target: the first plate shown")
ex('C_NamePlate.GetNamePlates = function() return {} end')

# 14) the game's name plates: the edge round the health bar, the level box, the cast bar's edge grey – the bar, the
# target's yellow edge, the raid mark keep theirs; each plate once (shown again: nothing done); the game puts one
# back: grey again; off: back; on: grey again
ex(r"""
NamePlate2 = CreateFrame("Frame", "NamePlate2", UIParent)
local uf = CreateFrame("Frame", nil, NamePlate2); uf.__key = "UnitFrame"; NamePlate2.UnitFrame = uf
local hc = CreateFrame("Frame", nil, uf); hc.__key = "HealthBarsContainer"; uf.HealthBarsContainer = hc
local hb = CreateFrame("StatusBar", nil, hc); hb.__key = "healthBar"; hc.healthBar = hb
local function T(parent, key, atlas, file, layer) local t = parent:CreateTexture(); t.__key = key; parent[key] = t
    if atlas then t:SetAtlas(atlas) end if file then t:SetTexture(file) end t:SetDrawLayer(layer or "ARTWORK") return t end
PL_BG = T(hb, "bgTexture", "UI-HUD-CoolDownManager-Bar-BG", nil, "BACKGROUND")
PL_FILL = T(hb, "barTexture", "UI-HUD-CoolDownManager-Bar"); PL_FILL:SetVertexColor(0, 1, 0)
PL_SEL = T(hb, "selectedBorder", "UI-HUD-CoolDownManager-Selected-yellow", nil, "OVERLAY")
local lv = CreateFrame("Frame", nil, uf); lv.__key = "PlayerLevelDiffFrame"; uf.PlayerLevelDiffFrame = lv
PL_LEVEL = T(lv, "playerLevelDiffIcon", "UI-HUD-Nameplates-LevelIndicator", nil, "BACKGROUND")
local cc = CreateFrame("Frame", nil, uf); cc.__key = "CastBarsContainer"; uf.CastBarsContainer = cc
local cb = CreateFrame("StatusBar", nil, cc); cb.__key = "castBar"; cc.castBar = cb
PL_CAST = T(cb, "Border", nil, 1026164, "OVERLAY")
PL_SHIELD = T(cb, "BorderShield", "nameplates-InterruptShield", nil, "OVERLAY")
local rt = CreateFrame("Frame", nil, uf); rt.__key = "RaidTargetFrame"; uf.RaidTargetFrame = rt
PL_MARK = T(rt, "RaidTargetIcon", nil, 137009)
C_NamePlate.GetNamePlateForUnit = function(u) if u == "nameplate2" then return NamePlate2 end end
fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
""")
check(grey("PL_BG") and grey("PL_LEVEL") and grey("PL_CAST"), "a name plate shown: the edge round its bar, its level box, its cast bar's edge grey")
r, g, b = ev('{PL_FILL:GetVertexColor()}').values()
check((r, g, b) == (0, 1, 0) and not ev('PL_FILL.__desat') and plain("PL_SEL") and plain("PL_SHIELD") and plain("PL_MARK"),
      "…its bar (green), the target's yellow edge, the shield, the raid mark keep theirs")
ex('PL_N = 0; local o = PL_BG.SetDesaturated; PL_BG.SetDesaturated = function(...) PL_N = PL_N + 1; return o(...) end; fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('PL_N') == 0, "the same plate shown again: nothing done")
ex('PL_BG:SetVertexColor(1, 1, 1); PL_LEVEL:SetAtlas("UI-HUD-Nameplates-LevelIndicator"); PL_LEVEL:SetDesaturated(false)')
check(grey("PL_BG") and grey("PL_LEVEL"), "the game puts its edge back white, its level box anew: grey again at once")
ex('PL_BG:SetVertexColor(1, 0, 0)')
r, g, b = ev('{PL_BG:GetVertexColor()}').values()
check((r, g, b) == (1, 0, 0) and not ev('PL_BG.__desat'), "…a colour of the game's own: kept (not greyed)")
ex('PL_BG:SetVertexColor(1, 1, 1)')
check(grey("PL_BG"), "…white again after: grey again")
ex('PL_BG:SetVertexColor(1, 1, 1); C_NamePlate.GetNamePlates = function() return { NamePlate2 } end; SlashCmdList.WATCHX("dark off")')
check(plain("PL_BG") and plain("PL_LEVEL") and plain("PL_CAST"), "/wx dark off: the plates back")
ex('PL_BG:SetVertexColor(1, 1, 1)')
check(plain("PL_BG"), "…and left alone then")
ex('SlashCmdList.WATCHX("dark on")')
check(grey("PL_BG") and grey("PL_LEVEL") and grey("PL_CAST"), "/wx dark on: the plates shown grey again")
ex('C_NamePlate.GetNamePlates = function() return {} end')

# 15) /wx dark map: every picture of the minimap written down – the ring, a global compass picture (with where it is),
# not an addon's button
ex(r"""
MinimapCompassTexture = MinimapCluster:CreateTexture(); MinimapCompassTexture.__name = "MinimapCompassTexture"
MinimapCompassTexture:SetAtlas("ui-hud-minimap-frame"); MinimapCompassTexture:SetDrawLayer("OVERLAY")
CHATLINES = {}; SlashCmdList.WATCHX("dark map")
""")
m = ev('NS.db.darkMap') or {}
m = [str(m[k]) for k in sorted(m)] if hasattr(m, "keys") else []
print("    " + "\n    ".join(m[:6]))
check(ev('said("pictures of the minimap")') and any(l.startswith("MinimapCluster.BorderTop | atlas UI-HUD-Minimap-Frame-Top") for l in m)
      and any(l.startswith("MinimapCompassTexture | atlas ui-hud-minimap-frame") and "| in MinimapCluster" in l for l in m),
      "/wx dark map: the minimap's pictures, a global one with where it is")
check(not any("LibDBIcon10_Questie" in l or "TrackingBorder" in l for l in m), "…not an addon's button")

# 16) the minimap: the sun (its day cycle) and the zoom buttons keep their colours, the ring round the sun grey
check(ev('NS.DarkGame.AtlasKind("UI-HUD-Minimap-DayCycle")') == "daycycle" and ev('NS.DarkGame.AtlasKind("UI-HUD-Minimap-Zoom-In")') == "zoom"
      and ev('NS.DarkGame.AtlasKind("UI-HUD-Minimap-Zoom-Out-Down")') == "zoom" and ev('NS.DarkGame.AtlasKind("UI-HUD-Minimap-Frame-Cycle")') == "frame",
      "the minimap's sun and zoom buttons keep their colours; the ring round the sun grey")

# 17) the minimap's north arrow: the ring grey, the strip above it (the arrow's tip) laid over in its own colour –
# WatchX's own, never greyed; not with a turning minimap; off: gone, on: back
ex(r"""
function methods:SetTexCoord(...) self.__tc = { ... } end
C_Texture = { GetAtlasInfo = function(a) if a == "UI-HUD-Minimap-Frame" then
    return { width = 215, height = 226, leftTexCoord = 0.1, rightTexCoord = 0.5, topTexCoord = 0.2, bottomTexCoord = 0.6 } end end }
MinimapBackdrop = CreateFrame("Frame", "MinimapBackdrop", MinimapCluster)
MinimapCompassTexture = MinimapBackdrop:CreateTexture(); MinimapCompassTexture.__name = "MinimapCompassTexture"
MinimapCompassTexture:SetAtlas("UI-HUD-Minimap-Frame"); MinimapCompassTexture:SetDrawLayer("OVERLAY", 2)
MinimapCompassTexture.__w, MinimapCompassTexture.__h = 253, 253
NS.DarkGame.All(); tick(0.5, 0.05)
""")
check(grey("MinimapCompassTexture"), "the minimap's ring (its north arrow in it): grey")
n = ev('NS.DarkGame.north')
tc = ev('{ unpack(NS.DarkGame.north.__tc) }')
tc = list(tc.values()) if tc else []
f = 11 / 226
check(n is not None and ev('NS.DarkGame.north:IsShown()') and len(tc) == 4 and abs(tc[3] - (0.2 + 0.4 * f)) < 1e-6 and tc[0] == 0.1 and tc[1] == 0.5 and tc[2] == 0.2
      and abs(ev('NS.DarkGame.north:GetHeight()') - 253 * f) < 1e-6 and ev('NS.DarkGame.north:GetAtlas()') == "UI-HUD-Minimap-Frame"
      and ev('select(2, NS.DarkGame.north:GetDrawLayer())') == 3,
      "…its north arrow: the strip above the ring laid over it (%s)" % [round(x, 3) for x in tc])
check(plain("NS.DarkGame.north") and ev('NS.DarkGame.Why(NS.DarkGame.north, MinimapBackdrop)') == "WatchX's own", "…in its own colour, WatchX's own (never greyed)")
ex('local f = CreateFrame("Button", "MerchantItem3AltCurrencyFrameItem1", UIParent); PRICE_ICON = f:CreateTexture("MerchantItem3AltCurrencyFrameItem1Texture"); PRICE_ICON:SetTexture(133784)')
check(ev('NS.DarkGame.Why(PRICE_ICON, PRICE_ICON:GetParent())') == "a price's icon", "a price's icon at a vendor (marks, Honor): keeps its colour (%s)" % ev('NS.DarkGame.Why(PRICE_ICON, PRICE_ICON:GetParent())'))
ex('local g = GetCVar; GetCVar = function(k) if k == "rotateMinimap" then return "1" end return g(k) end; fire("CVAR_UPDATE", "rotateMinimap")')
check(not ev('NS.DarkGame.north:IsShown()'), "a turning minimap: no arrow laid over (the ring turns)")
ex('GetCVar = function(k) if k == "rotateMinimap" then return "0" end return nil end; fire("CVAR_UPDATE", "rotateMinimap")')
check(ev('NS.DarkGame.north:IsShown()'), "…back to still: the arrow again")
ex('MinimapCompassTexture:Hide()')
check(not ev('NS.DarkGame.north:IsShown()'), "…the ring hidden: the arrow too")
ex('MinimapCompassTexture:Show(); SlashCmdList.WATCHX("dark off")')
check(not ev('NS.DarkGame.north:IsShown()') and plain("MinimapCompassTexture"), "/wx dark off: the ring back, no arrow laid over")
ex('SlashCmdList.WATCHX("dark on"); tick(0.5, 0.05)')
check(ev('NS.DarkGame.north:IsShown()') and grey("MinimapCompassTexture"), "/wx dark on: grey ring, the arrow in its colour again")

# 18) the Ready Check window: its edge and red buttons grey as it opens, the one who asked kept – all of it inside
# ReadyCheckListenerFrame (a "readycheck" in its name kept it all gold). A unit frame's ready check mark kept.
ex(r"""
local function T(parent, key, atlas, file, w, h, name)
    local t = parent:CreateTexture(); t.__key = key; t.__name = name
    if key then parent[key] = t end
    if atlas then t:SetAtlas(atlas) end
    if file then t:SetTexture(file) end
    t:SetDrawLayer("ARTWORK"); t.__w, t.__h = w or 40, h or 40
    return t
end
local function F(kind, name, parent, key) local f = CreateFrame(kind, name, parent); f.__key = key; if key then parent[key] = f end return f end
ReadyCheckFrame = F("Frame", "ReadyCheckFrame", UIParent); ReadyCheckFrame:Hide()
local rl = F("Frame", "ReadyCheckListenerFrame", ReadyCheckFrame)
local rn = F("Frame", nil, rl, "NineSlice")
RC_EDGE = T(rn, "TopEdge", "_UI-Frame-Metal-EdgeTop", nil, 300, 20)
RC_CORNER = T(rn, "TopLeftCorner", "UI-Frame-PortraitMetal-CornerTopLeft")
RC_PORTRAIT = T(rl, nil, nil, 136243, 60, 60, "ReadyCheckPortrait")
local yes = F("Button", "ReadyCheckFrameYesButton", rl); yes.__w, yes.__h = 120, 22
RC_YES = T(yes, "Left", "128-RedButton-Left", nil, 12, 22)
-- a party member's ready check mark (a frame keyed ReadyCheck), a raid frame's (its icon): kept
local mark = F("Frame", nil, PartyMemberFrame1, "ReadyCheck")
RC_MARK = T(mark, "Texture", "UI-LFG-ReadyMark", nil, 16, 16)
local crf = F("Button", "CompactRaidFrame1", UIParent)
RC_ICON = T(crf, "readyCheckIcon", nil, "Interface\\RaidFrame\\ReadyCheck-Waiting", 16, 16, "CompactRaidFrame1ReadyCheckIcon")
RC_NAMED = T(rl, "Border", nil, "Interface\\RaidFrame\\UI-ReadyCheckFrame", 323, 97, "ReadyCheckFrameBorder")
RC_WAIT = T(crf, "Status", nil, "Interface\\RaidFrame\\ReadyCheck-Ready", 16, 16)
-- the raid panel at the left edge, there as you log in: its edge, Leave Party, a role icon
CompactRaidFrameManager = F("Frame", "CompactRaidFrameManager", UIParent)
local mn = F("Frame", nil, CompactRaidFrameManager, "NineSlice")
RM_EDGE = T(mn, "TopEdge", "_UI-Frame-Metal-EdgeTop", nil, 200, 20)
local disp = F("Frame", "CompactRaidFrameManagerDisplayFrame", CompactRaidFrameManager, "displayFrame")
local leave = F("Button", "CompactRaidFrameManagerLeavePartyButton", disp, "LeavePartyButton"); leave.__w, leave.__h = 150, 22
RM_LEAVE = T(leave, "Left", "128-RedButton-Left", nil, 12, 22)
RM_ROLE = T(disp, "TankIcon", "roleicon-tiny-tank", nil, 14, 14)
NS.DarkGame.All(); tick(0.5, 0.05)
""")
check(grey("RM_EDGE") and grey("RM_LEAVE"), "the raid panel (CompactRaidFrameManager): its edge and Leave Party grey")
check(not grey("RM_ROLE"), "…its role icons kept")
check(not grey("RC_EDGE"), "the Ready Check window, closed: not yet")
ex('ReadyCheckFrame:Show(); tick(0.3, 0.05)')
check(grey("RC_EDGE") and grey("RC_CORNER"), "a ready check: the window's edge and corner grey (inside ReadyCheckListenerFrame)")
check(grey("RC_YES"), "…its Ready button grey, as every red button")
check(not grey("RC_PORTRAIT"), "…the one who asked (the portrait) kept")
check(grey("RC_NAMED"), "…its frame art (UI-ReadyCheckFrame) grey – a mark's file kept, not the window's")
check(ev('NS.DarkGame.Why(RC_WAIT, RC_WAIT:GetParent())') == "readycheck-", "a ready check mark's file (ReadyCheck-Ready): kept")
check(not grey("RC_MARK"), "a party member's ready check mark: kept")
ex('CompactRaidFrame1:Show(); NS.DarkGame.Queue(CompactRaidFrame1, true); tick(0.3, 0.05)')
check(not grey("RC_ICON"), "a raid frame's ready check mark: kept")
check(ev('NS.DarkGame.KeepFrame(PartyMemberFrame1.ReadyCheck, PartyMemberFrame1)') and not ev('NS.DarkGame.KeepFrame(ReadyCheckListenerFrame, ReadyCheckFrame)'),
      "the ready check mark's frame not gone into – the Ready Check window's is")
# the raid's frames built late (their addon loaded as you join a raid): gone through as they're there, once
ex(r"""
CompactRaidFrameContainer = CreateFrame("Frame", "CompactRaidFrameContainer", UIParent)
local g = CreateFrame("Frame", "CompactRaidGroup1", CompactRaidFrameContainer)
local bf = CreateFrame("Frame", "CompactRaidGroup1BorderFrame", g); g.borderFrame = bf; bf.__key = "borderFrame"
RG_EDGE = bf:CreateTexture(); RG_EDGE.__key = "BorderTop"; bf.BorderTop = RG_EDGE
RG_EDGE:SetTexture("Interface\\RaidFrame\\RaidBorder-UpperMiddle"); RG_EDGE:SetDrawLayer("BORDER"); RG_EDGE.__w, RG_EDGE.__h = 60, 8
fire("ADDON_LOADED", "Blizzard_CompactRaidFrames"); tick(0.3, 0.05)
""")
check(grey("RG_EDGE"), "the raid's frames built late (Blizzard_CompactRaidFrames loaded): gone through – a group's edge grey")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
# the looks after the first (the loading screen gone): only a part with more in it than at the first go – the rest is
# dark already; 3 s on all once more, slowly (1 ms a frame)
ex('''QN = {}; QORIG = NS.DarkGame.Queue; local q = QORIG
NS.DarkGame.Queue = function(f, now) QN[#QN + 1] = f; return q(f, now) end
fire("PLAYER_ENTERING_WORLD", false, true)''')
n_first = ev('#QN')
ex('QN = {}; fire("LOADING_SCREEN_DISABLED")')
n_again = ev('#QN')
check(n_first > 0 and n_again < n_first, "as the loading screen goes: fewer parts gone through again than at first (%s of %s)" % (n_again, n_first))
ex('QN = {}; tick(3.5, 0.1)')
check(ev('#QN') >= n_first - 2 and ev('NS.DarkGame.rushTo') is None, "3 s on: all once more, slowly (%s)" % ev('#QN'))
ex("NS.DarkGame.Queue = QORIG")
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("dark game:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
