# Move the game's windows: with the switch on, the game's own windows (Character, Talents …) can be dragged and stay
# where they're left – the game putting them in their place again (a window opens or closes) puts them back there,
# a reload too. Shift-right-click one, Snap back or /wx snapback: back where the game had it. A window the game
# guards waits out a fight. Off at the start; off again: the game's places, yours kept. Nothing written into the
# game's frames but the hooks; another addon that moves them: left to it.
import sys
from harness import load, errors, ui_source

STUBS = r'''
-- a real hooksecurefunc (the harness's does nothing): the original first, then the hook
function hooksecurefunc(a, b, c)
  if type(a) == "table" then
    local orig = a[b]
    HOOKED = HOOKED or {}
    HOOKED[a] = HOOKED[a] or {}
    HOOKED[a][b] = true
    rawset(a, b, function(...) local r = { orig(...) }; c(...); return unpack(r) end)
  else
    local orig = _G[a]
    _G[a] = function(...) local r = { orig(...) }; b(...); return unpack(r) end
  end
end
OTHER = nil
C_AddOns.IsAddOnLoaded = function(n) return OTHER == n or (type(OTHER) == "table" and OTHER[n] == true) end
SHIFT = false
function IsShiftKeyDown() return SHIFT end
DRAG_X, DRAG_Y = 600, 800
-- one of the game's windows: the game puts it in its panel spot; the mouse drags it to DRAG_X, DRAG_Y
function GameWindow(name) return Gamify(NewFrame("Frame", name, UIParent)) end
function Gamify(f)
  f.__w, f.__h = 384, 512
  f.__points = {}
  f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116)
  f:Hide()
  f.GetLeft = function(self) local p = self.__points[1]; if p and p[3] == "BOTTOMLEFT" then return p[4] end return 16 end
  f.GetTop = function(self) local p = self.__points[1]; if p and p[3] == "BOTTOMLEFT" then return p[5] end return 964 end
  f.StartMoving = function(self) self.__moving = true end
  f.StopMovingOrSizing = function(self) self.__moving = false; self.__points = { { "TOPLEFT", UIParent, "BOTTOMLEFT", DRAG_X, DRAG_Y } } end
  f.SetMovable = function(self, v) self.__movable = v end
  f.RegisterForDrag = function(self, b) self.__drag = b end
  f.IsProtected = function(self) return self.__protected or false end
  KEYS = KEYS or {}
  local k = {}
  for key in pairs(f) do k[key] = true end
  KEYS[f] = k
  return f
end
GameWindow("CharacterFrame")
GameWindow("FriendsFrame")
Gamify(WorldMapFrame)   -- (the quest log is on it)
MAX = false
WorldMapFrame.IsMaximized = function() return MAX end
KEYS[WorldMapFrame].IsMaximized = true
function ShowUIPanel(f) f:Show() end   -- (the game's: a window opened the usual way)
MOUSE = nil
function GetMouseFoci() return { MOUSE } end
-- the game's panel manager: a window opens or closes – each one put in its spot again
function GamePlace(f) f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116) end
function Pt(f) local p = f.__points; return #p .. " " .. tostring(p[1] and p[1][3]) .. " " .. tostring(p[1] and p[1][4]) .. " " .. tostring(p[1] and p[1][5]) end
function Said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
function Drag(f) f:GetScript("OnDragStart")(f); local m = f.__moving; f:GetScript("OnDragStop")(f); return m end
-- by the strip over its title bar (what fills the window hears the mouse, not the window)
function GripDrag(f) local g = NS.GameWin.Grip(f); g:GetScript("OnDragStart")(g); local m = f.__moving; g:GetScript("OnDragStop")(g); return m end
'''

lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

C = 'CharacterFrame'
check(ev('NS.db.moveWindows') is None and ev('NS.GameWin.Taken(CharacterFrame)') is None and ev('CharacterFrame.__movable') is None,
      "off at the start: the game's windows not touched")
check(ev('CharacterFrame:GetScript("OnDragStart")') is None and ev('NS.GameWin.Grip(CharacterFrame)') is None, "…no drag on them, no strip")

# the settings' first page: the switch, with Snap back beside it
ex('NS.OpenSettings(); tick(0.3, 0.1)')
ex('SW = nil for _, c in ipairs(FRAMES) do if c.nameFS and c.nameFS.GetText and c.nameFS:GetText() == "Move the game\'s windows" then SW = c end end')
check(ev('SW ~= nil'), "Settings > WatchX: a switch, Move the game's windows")
ex('SW:SetChecked(true); SW:GetScript("OnClick")(SW)')
check(ev('NS.db.moveWindows') == True and ev('NS.GameWin.Taken(CharacterFrame)') == "CharacterFrame" and ev('FriendsFrame.__movable') == True,
      "switched on: the game's windows taken, movable")
check(ev('CharacterFrame.__drag') == "LeftButton" and ev('CharacterFrame:GetScript("OnDragStart") ~= nil'), "…dragged with the left button")
btn = ev('(function() for _, c in ipairs(FRAMES) do if c.GetText and c:GetText() == "Snap back" and c.__kind == "Button" then return true end end return false end)()')
check(btn, "…a Snap back button beside it")

# open it, the game puts it in its spot; drag it
ex('CharacterFrame:Show(); GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116", "opened: in the game's spot")
moving = ev('Drag(CharacterFrame)')
check(moving == True, "dragged: it moves with the mouse")
check(ev('NS.db.winPos.CharacterFrame[1]') == 600 and ev('NS.db.winPos.CharacterFrame[2]') == 800, "let go: where it is, saved")
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800", "…and there it stays")
check(ev('Said("Shift-right-click it")'), "the first time: how to snap it back, in chat")
check(ev('NS.GameWin.Grip(CharacterFrame).back:IsShown()'), "moved: an arrow on its title bar, to put it back")
check(not ev('NS.GameWin.Grip(FriendsFrame) and NS.GameWin.Grip(FriendsFrame).back:IsShown()'), "…not on one not moved")
# the game places its windows again (another opens): put back where you left it
ex('FriendsFrame:Show(); GamePlace(FriendsFrame); GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800", "another window opens, the game re-places it: back where you left it")
check(ev('Pt(FriendsFrame)') == "1 TOPLEFT 16 -116", "…one not moved: in the game's spot")
ex('CharacterFrame:Hide(); CharacterFrame:Show(); GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800", "closed and opened again: where you left it")

# Shift-right-click: back where the game had it
ex('SHIFT = false; CharacterFrame:GetScript("OnMouseUp")(CharacterFrame, "RightButton")')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800", "a plain right-click: nothing")
ex('SHIFT = true; CharacterFrame:GetScript("OnMouseUp")(CharacterFrame, "RightButton"); SHIFT = false')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116" and ev('NS.db.winPos.CharacterFrame') is None, "Shift-right-click: back in the game's spot, forgotten")
ex('GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116", "…and the game's from then on")

# the windows an NPC opens share one place: the talk window moved – Browse, the merchant opens there too
ex('GameWindow("GossipFrame"); GameWindow("MerchantFrame"); GameWindow("QuestFrame"); NS.SetMoveWindows(false); NS.SetMoveWindows(true)')
ex('GossipFrame:Show(); GamePlace(GossipFrame); Drag(GossipFrame); GossipFrame:Hide(); MerchantFrame:Show(); GamePlace(MerchantFrame)')
check(ev('NS.db.winPos["~npc"] and NS.db.winPos["~npc"][1]') == 600 and ev('Pt(MerchantFrame)') == "1 BOTTOMLEFT 600 800",
      "the talk window moved, then Browse: the merchant opens in the same place")
ex('QuestFrame:Show(); GamePlace(QuestFrame)')
check(ev('Pt(QuestFrame)') == "1 BOTTOMLEFT 600 800", "…the quest giver's too")
ex('SHIFT = true; MerchantFrame:GetScript("OnMouseUp")(MerchantFrame, "RightButton"); SHIFT = false; GamePlace(QuestFrame)')
check(ev('NS.db.winPos["~npc"]') is None and ev('Pt(QuestFrame)') == "1 TOPLEFT 16 -116", "Shift-right-click one: all of them back in the game's spot")
ex('GossipFrame:Show(); GamePlace(GossipFrame); Drag(GossipFrame)')
check(ev('NS.GameWin.Grip(GossipFrame).back:IsShown()'), "the arrow on the moved talk window")
ex('NS.GameWin.Grip(GossipFrame).back:GetScript("OnClick")(NS.GameWin.Grip(GossipFrame).back)')
check(ev('NS.db.winPos["~npc"]') is None and ev('Pt(GossipFrame)') == "1 TOPLEFT 16 -116" and not ev('NS.GameWin.Grip(GossipFrame).back:IsShown()'),
      "a click on it: back where the game has it, the arrow gone")
ex('NS.db.winPos.GossipFrame = { 500, 700 }; GamePlace(MerchantFrame)')
check(ev('Pt(MerchantFrame)') == "1 BOTTOMLEFT 500 700", "moved before (the talk window alone): that place for all of them")
ex('NS.db.winPos.GossipFrame = nil; GossipFrame:Hide(); MerchantFrame:Hide(); QuestFrame:Hide()')

# a window the game guards: not in a fight
ex('Drag(CharacterFrame); CharacterFrame.__protected = true; COMBAT = true; CHATLINES = {}')
check(ev('Drag(CharacterFrame)') is not True, "guarded, in a fight: no drag")
check(ev('Said("can\'t move in a fight")'), "…it says why")
ex('GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116", "the game re-places it in a fight: left there (the game won't let addons)")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800", "the fight over: back where you left it")
ex('CharacterFrame.__protected = false')

# the strip over the title bar: above what fills the window, clear of the portrait and the close button
ex('G1 = NS.GameWin.Grip(CharacterFrame)')
check(ev('G1 ~= nil and G1:IsShown()') == True, "a strip over its title bar, shown")
check(ev('G1:GetFrameLevel() > CharacterFrame:GetFrameLevel()') == True, "…above what's in the window")
check(ev('G1.__points[1][1] == "TOPLEFT" and G1.__points[1][4] == 60 and G1.__points[2][1] == "BOTTOMRIGHT" and G1.__points[2][4] == -90 and G1.__points[2][5] == -24') == True,
      "…the title bar only: 24 high, clear of the portrait and the close button")
ex('DRAG_X, DRAG_Y = 640, 820')
check(ev('GripDrag(CharacterFrame)') == True and ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 640 820", "dragged by the strip: the window moves, and stays")
# it moves as the mouse goes down – not after the game's drag threshold (it would trail the mouse)
ex('DRAG_X, DRAG_Y = 700, 760; G1:GetScript("OnMouseDown")(G1, "LeftButton")')
check(ev('CharacterFrame.__moving') == True, "mouse down on the title: moving at once")
ex('GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116", "…the game re-placing it meanwhile: left to the mouse (no snapping back mid-drag)")
ex('G1:GetScript("OnMouseUp")(G1, "LeftButton")')
check(ev('CharacterFrame.__moving') == False and ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 700 760" and ev('NS.db.winPos.CharacterFrame[1]') == 700,
      "mouse up: let go there, saved")
ex('DRAG_X, DRAG_Y = 700, 760; G1:GetScript("OnMouseDown")(G1, "LeftButton"); G1:GetScript("OnMouseUp")(G1, "LeftButton")')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 700 760", "a click on the title: where it is")
ex('DRAG_X, DRAG_Y = 600, 800; Drag(CharacterFrame)')
ex('SHIFT = true; G1:GetScript("OnMouseUp")(G1, "RightButton"); SHIFT = false')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116", "Shift-right-click the strip: back")
ex('DRAG_X, DRAG_Y = 16, 964; CharacterFrame:GetScript("OnMouseDown")(CharacterFrame, "LeftButton"); CharacterFrame:GetScript("OnMouseUp")(CharacterFrame, "LeftButton")')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116" and ev('NS.db.winPos.CharacterFrame') is None, "a click in a window not moved: nothing saved, the game's spot kept")
ex('DRAG_X, DRAG_Y = 600, 800')
ex('Drag(CharacterFrame)')

# the map (the quest log is on it): moved like the others – not full screen
check(ev('NS.GameWin.Taken(WorldMapFrame)') == "WorldMapFrame", "the map and quest log: taken")
ex('WorldMapFrame:Show(); GamePlace(WorldMapFrame); DRAG_X, DRAG_Y = 300, 900')
check(ev('GripDrag(WorldMapFrame)') == True and ev('Pt(WorldMapFrame)') == "1 BOTTOMLEFT 300 900", "…dragged by its title")
ex('MAX = true; WorldMapFrame:ClearAllPoints(); WorldMapFrame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)')
check(ev('Pt(WorldMapFrame)') == "1 TOPLEFT 0 0" and ev('NS.GameWin.Grip(WorldMapFrame):IsShown()') == False, "full screen: where the game has it, no strip")
check(ev('GripDrag(WorldMapFrame)') is not True and ev('Drag(WorldMapFrame)') is not True, "…and no drag")
ex('MAX = false; GamePlace(WorldMapFrame); DRAG_X, DRAG_Y = 600, 800')
check(ev('Pt(WorldMapFrame)') == "1 BOTTOMLEFT 300 900" and ev('NS.GameWin.Grip(WorldMapFrame):IsShown()') == True, "small again: where you left it")

# windows of the game's opened the usual way: Legacy, and those not on the list
ex('GameWindow("LegacySystemFrame"); ShowUIPanel(LegacySystemFrame)')
check(ev('NS.GameWin.Taken(LegacySystemFrame)') == "LegacySystemFrame", "Legacy: taken as it opens")
ex('GameWindow("SomeNewGameFrame"); ShowUIPanel(SomeNewGameFrame)')
check(ev('NS.GameWin.Taken(SomeNewGameFrame)') == "SomeNewGameFrame", "a window of the game's not on the list, opened the usual way: taken")
ex('GameWindow("SomeFullFrame"); SomeFullFrame:SetAttribute("UIPanelLayout-area", "full"); ShowUIPanel(SomeFullFrame)')
ex('GameWindow("GameMenuFrame"); ShowUIPanel(GameMenuFrame)')
check(ev('NS.GameWin.Taken(SomeFullFrame)') is None and ev('NS.GameWin.Taken(GameMenuFrame)') is None, "…not a full-screen one, not the game menu")

# /wx windows here: what's under the mouse
ex('CHATLINES = {}; MOUSE = NS.GameWin.Grip(CharacterFrame); SlashCmdList["WATCHX"]("windows here")')
check(ev('Said("in CharacterFrame")') and ev('Said("WatchX moves this one, and it\'s moved")') and ev('Said("title strip is shown")'), "/wx windows here: the window, taken, moved, its strip")
ex('CHATLINES = {}; MOUSE = NewFrame("Frame", "SomeAddonFrame", UIParent); SlashCmdList["WATCHX"]("windows here")')
check(ev('Said("doesn\'t move this one")'), "…one it doesn't move: not taken")
ex('MOUSE = nil')

# a window that loads later (talents)
ex('GameWindow("PlayerSpellsFrame"); fire("ADDON_LOADED", "Blizzard_PlayerSpells")')
check(ev('NS.GameWin.Taken(PlayerSpellsFrame)') == "PlayerSpellsFrame", "a window that loads later: taken then")
ex('DRAG_X, DRAG_Y = 900, 700; PlayerSpellsFrame:Show(); GamePlace(PlayerSpellsFrame); Drag(PlayerSpellsFrame); DRAG_X, DRAG_Y = 600, 800')
check(ev('Pt(PlayerSpellsFrame)') == "1 BOTTOMLEFT 900 700", "…and dragged")

# switched off: the game's spots (yours kept); on: yours again
ex('SW:SetChecked(false); SW:GetScript("OnClick")(SW)')
check(ev('NS.db.moveWindows') == False and ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116" and ev('Pt(PlayerSpellsFrame)') == "1 TOPLEFT 16 -116",
      "off: every window in the game's spot at once")
check(ev('NS.GameWin.Grip(CharacterFrame):IsShown()') == False, "…the strips gone (the title bars as they were)")
check(ev('NS.db.winPos.CharacterFrame ~= nil'), "…where you put them kept")
check(ev('Drag(FriendsFrame)') is not True, "…no drags")
ex('GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116", "…the game's spots stay")
ex('SW:SetChecked(true); SW:GetScript("OnClick")(SW)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800" and ev('Pt(PlayerSpellsFrame)') == "1 BOTTOMLEFT 900 700", "on again: where you put them")
check(ev('NS.GameWin.Grip(CharacterFrame):IsShown()') == True, "…the strips back")

# another screen (the same settings on a laptop, another UI scale): by its nearest part of the screen. The
# character window (384 x 512) at 600, 800 on 1920 x 1080 is in the middle: as far from the middle on 1280 x 720
check(ev('table.concat(NS.db.winPos.CharacterFrame, " ")') == "600 800 1920 1080", "kept with the screen's size")
ex('UIParent.__w, UIParent.__h = 1280, 720; GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 280 620", "a smaller screen: as far from the middle as before (%s)" % ev('Pt(CharacterFrame)'))
ex('UIParent.__w, UIParent.__h = 1920, 1080; GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800", "…back on the big one: where you put it")
# one in the top right corner: as far from the right and the top
ex('DRAG_X, DRAG_Y = 1500, 1000; Drag(CharacterFrame); UIParent.__w, UIParent.__h = 1280, 720; GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 860 640", "the top right corner, a smaller screen: by that corner (%s)" % ev('Pt(CharacterFrame)'))
# one kept before the screen's size was: this screen's from now on (where it was)
ex('UIParent.__w, UIParent.__h = 1920, 1080; NS.db.winPos.CharacterFrame = { 600, 800 }; GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800" and ev('table.concat(NS.db.winPos.CharacterFrame, " ")') == "600 800 1920 1080",
      "one from before: where it was, this screen's size kept with it")
# off-screen after a smaller resolution: kept inside
ex('NS.db.winPos.CharacterFrame = { 1700, 1000, 1920, 1080 }; UIParent.__w, UIParent.__h = 1000, 600; GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 616 520", "a much smaller screen: kept inside it, as far from the top (%s)" % ev('Pt(CharacterFrame)'))
ex('UIParent.__w, UIParent.__h = 1920, 1080; DRAG_X, DRAG_Y = 600, 800; NS.db.winPos.CharacterFrame = { 600, 800, 1920, 1080 }; GamePlace(CharacterFrame)')

# /wx snapback: all back
ex('CHATLINES = {}; SlashCmdList["WATCHX"]("snapback")')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116" and ev('Pt(PlayerSpellsFrame)') == "1 TOPLEFT 16 -116" and ev('next(NS.db.winPos) == nil'),
      "/wx snapback: every window back, nothing kept")
check(ev('Said("3 windows are back")'), "…it says how many")
ex('CHATLINES = {}; SlashCmdList["WATCHX"]("snapback")')
check(ev('Said("moved no window")'), "again: none moved")
ex('SlashCmdList["WATCHX"]("windows off")')
check(ev('NS.db.moveWindows') == False, "/wx windows off")
ex('SlashCmdList["WATCHX"]("windows")')
check(ev('NS.db.moveWindows') == True, "/wx windows: on again")

# nothing written into the game's frames but the hooks (hooksecurefunc)
extra = ev('''(function()
  local out = {}
  for _, f in ipairs({ CharacterFrame, FriendsFrame, PlayerSpellsFrame, WorldMapFrame }) do
    for k in pairs(f) do
      if not KEYS[f][k] and not tostring(k):match("^__") and not (HOOKED[f] and HOOKED[f][k]) then out[#out + 1] = f:GetName() .. "." .. tostring(k) end
    end
  end
  return table.concat(out, ", ")
end)()''')
check(extra == "", "no field of WatchX's on the game's frames" + (": " + extra if extra else ""))
check(ev('HOOKED[CharacterFrame].SetPoint and HOOKED[CharacterFrame].ClearAllPoints') == True, "…its SetPoint and ClearAllPoints hooked")

# another addon that moves every window: all left to it – and it says so, without its name
ex('SlashCmdList["WATCHX"]("windows off"); OTHER = "BlizzMove"; NS.GameWin.Recheck(); CHATLINES = {}; GameWindow("MerchantFrame"); GameWindow("MailFrame"); NS.SetMoveWindows(true)')
check(ev('NS.GameWin.Taken(MerchantFrame)') is None and ev('NS.GameWin.Taken(MailFrame)') is None, "an addon that moves every window: all left to it")
check(ev('Said("Another addon moves the game\'s windows already")') and not ev('Said("BlizzMove")'), "…and it says so (without its name)")
ex('SlashCmdList["WATCHX"]("windows off"); CHATLINES = {}; SlashCmdList["WATCHX"]("windows on")')
check(ev('Said("already")') and not ev('Said("Drag Character")'), "/wx windows on: only that it's left to the other addon, not that WatchX moves them")
ex('OTHER = nil; NS.GameWin.Recheck()')

# ClassicUI Forever: only the few it places itself are left to it – the rest (mail, bank …) still WatchX's
ex('SlashCmdList["WATCHX"]("windows off"); OTHER = "ClassicUIForever"; NS.GameWin.Recheck(); CHATLINES = {}; NS.SetMoveWindows(true)')
check(ev('NS.GameWin.Taken(MerchantFrame)') is None, "ClassicUI Forever loaded: the merchant (one it places) left to it")
check(ev('NS.GameWin.Taken(MailFrame)') == "MailFrame", "…the mail window (one it doesn't) still moved by WatchX")
check(ev('Said("Another addon places")') and not ev('Said("ClassicUI")'), "…it says which are left (without its name)")
ex('NS.GameWin.Opened(MerchantFrame)')
check(ev('NS.GameWin.Taken(MerchantFrame)') is None, "…opened the usual way: still left to it")
# it leaves the game's windows to others (its own setting): then they're all WatchX's
ex('ForeverClassicUIDB = { leaveGameWindows = true }; NS.GameWin.Opened(MerchantFrame)')
check(ev('NS.GameWin.Taken(MerchantFrame)') == "MerchantFrame", "…it leaves the game's windows to others: the merchant WatchX's too")
ex('OTHER = nil; ForeverClassicUIDB = nil; NS.GameWin.Recheck()')
ui = ui_source()
check('"Side by side with other addons"' in ui and "keeps those, and WatchX moves the rest" in open("../README.md", encoding="utf-8").read(),
      "side by side: in What's new and the README")

# a reload: where you left it, from the start
lua2, ex2, ev2 = load(STUBS + '\nWatchXDB = { moveWindows = true, winPos = { CharacterFrame = { 500, 900 } } }\n')
check(ev2('Pt(CharacterFrame)') == "1 BOTTOMLEFT 500 900", "after a reload: where you left it")
ex2('CharacterFrame:Show(); GamePlace(CharacterFrame)')
check(ev2('Pt(CharacterFrame)') == "1 BOTTOMLEFT 500 900", "…the game opening it: still there")

# /wx windows dump: the map's parts and where they are, written into the saved settings
ex('MAX = false; CHATLINES = CHATLINES or {}; SlashCmdList.WATCHX("windows dump")')
dump = ev('NS.db.winDump')
dump = [str(dump[k]) for k in sorted(dump)] if dump else []
print("    " + "\n    ".join(dump[:3]))
check(len(dump) >= 2 and dump[0].startswith("WorldMapFrame |") and any(l.startswith("WatchX strip |") for l in dump),
      "/wx windows dump: the map's parts, with WatchX's strip, written down")

# the map's title bar lower down (empty space above it – Forever's map): the strip on that bar, beside the close
# button, in its widest stretch free of buttons (the map's own button there stays a button)
ex(r"""
function methods:GetChildren() local t = {} for _, c in ipairs(FRAMES) do if c.__parent == self and c.GetChildren then t[#t + 1] = c end end return unpack(t) end
function methods:EnableMouse(v) self.__mouse = v and true or false end
function methods:IsMouseEnabled() return self.__mouse == true end
function Rect(f, l, r, t, b) f.GetLeft = function() return l end; f.GetRight = function() return r end; f.GetTop = function() return t end
    f.GetBottom = function() return b end; f.GetEffectiveScale = function() return 1 end end
MAX = false
local W = WorldMapFrame
W:Hide(); Rect(W, 348, 1383, 756, 222)
local close = NewFrame("Button", "WorldMapFrameCloseButton", W); Rect(close, 1358, 1378, 710, 690); close:Show(); close:EnableMouse(true)
local btn = NewFrame("Button", nil, W); Rect(btn, 1023, 1043, 710, 690); btn:Show(); btn:EnableMouse(true)
local side = NewFrame("Frame", nil, W); Rect(side, 1050, 1380, 731, 225); side:Show(); side:EnableMouse(true)
local canvas = NewFrame("Frame", nil, W); Rect(canvas, 350, 1047, 689, 224); canvas:Show(); canvas:EnableMouse(true)
local text = NewFrame("Frame", nil, W); Rect(text, 394, 583, 710, 690); text:Show()
W:Show()
""")
pts = ev('(function() local g = NS.GameWin.Grip(WorldMapFrame); local o = {} for _, p in ipairs(g.__points) do o[#o + 1] = p[1] .. " " .. p[3] .. " " .. p[4] .. " " .. p[5] end return table.concat(o, " · ") end)()')
print("    the strip: " + str(pts))
check(pts == "TOPLEFT TOPLEFT 60 -44 · BOTTOMRIGHT TOPLEFT 675 -68",
      "the map's title bar lower down: the strip on it (beside the close button), left of the map's own button there")
ex(r"""
local W = WorldMapFrame
local close = WorldMapFrameCloseButton; Rect(close, 1358, 1378, 754, 734)
W:Hide(); W:Show()
""")
pts = ev('(function() local g = NS.GameWin.Grip(WorldMapFrame); local o = {} for _, p in ipairs(g.__points) do o[#o + 1] = p[1] .. " " .. p[3] .. " " .. p[4] .. " " .. p[5] end return table.concat(o, " · ") end)()')
check(pts == "TOPLEFT TOPLEFT 60 0 · BOTTOMRIGHT TOPRIGHT -90 -24", "a window with its title bar at its top: the strip over its top, as ever (%s)" % pts)

errs = errors(ev) + errors(ev2)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
if fails:
    sys.exit(1)
print("game windows: all checks passed")
