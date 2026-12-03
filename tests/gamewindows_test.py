# Move the game's windows: with the switch on, the game's own windows (Character, Talents …) can be dragged and stay
# where they're left – the game putting them in their place again (a window opens or closes) puts them back there,
# a reload too. Shift-right-click one, Snap back or /wx snapback: back where the game had it. A window the game
# guards waits out a fight. Off at the start; off again: the game's places, yours kept. Nothing written into the
# game's frames but the hooks; another addon that moves them: left to it.
import sys
from harness import load, errors

STUBS = r'''
-- a real hooksecurefunc (the harness's does nothing): the original first, then the hook
function hooksecurefunc(a, b, c)
  if type(a) == "table" then
    local orig = a[b]
    rawset(a, b, function(...) local r = { orig(...) }; c(...); return unpack(r) end)
  else
    local orig = _G[a]
    _G[a] = function(...) local r = { orig(...) }; b(...); return unpack(r) end
  end
end
OTHER = nil
C_AddOns.IsAddOnLoaded = function(n) return OTHER == n end
SHIFT = false
function IsShiftKeyDown() return SHIFT end
DRAG_X, DRAG_Y = 600, 800
-- one of the game's windows: the game puts it in its panel spot; the mouse drags it to DRAG_X, DRAG_Y
function GameWindow(name)
  local f = NewFrame("Frame", name, UIParent)
  f.__w, f.__h = 384, 512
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
-- the game's panel manager: a window opens or closes – each one put in its spot again
function GamePlace(f) f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116) end
function Pt(f) local p = f.__points; return #p .. " " .. tostring(p[1] and p[1][3]) .. " " .. tostring(p[1] and p[1][4]) .. " " .. tostring(p[1] and p[1][5]) end
function Said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
function Drag(f) f:GetScript("OnDragStart")(f); local m = f.__moving; f:GetScript("OnDragStop")(f); return m end
'''

lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

C = 'CharacterFrame'
check(ev('NS.db.moveWindows') is None and ev('NS.GameWin.Taken(CharacterFrame)') is None and ev('CharacterFrame.__movable') is None,
      "off at the start: the game's windows not touched")
check(ev('CharacterFrame:GetScript("OnDragStart")') is None, "…no drag on them")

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

# a window the game guards: not in a fight
ex('Drag(CharacterFrame); CharacterFrame.__protected = true; COMBAT = true; CHATLINES = {}')
check(ev('Drag(CharacterFrame)') is not True, "guarded, in a fight: no drag")
check(ev('Said("can\'t move in a fight")'), "…it says why")
ex('GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116", "the game re-places it in a fight: left there (the game won't let addons)")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800", "the fight over: back where you left it")
ex('CharacterFrame.__protected = false')

# a window that loads later (talents)
ex('GameWindow("PlayerSpellsFrame"); fire("ADDON_LOADED", "Blizzard_PlayerSpells")')
check(ev('NS.GameWin.Taken(PlayerSpellsFrame)') == "PlayerSpellsFrame", "a window that loads later: taken then")
ex('DRAG_X, DRAG_Y = 900, 700; PlayerSpellsFrame:Show(); GamePlace(PlayerSpellsFrame); Drag(PlayerSpellsFrame); DRAG_X, DRAG_Y = 600, 800')
check(ev('Pt(PlayerSpellsFrame)') == "1 BOTTOMLEFT 900 700", "…and dragged")

# switched off: the game's spots (yours kept); on: yours again
ex('SW:SetChecked(false); SW:GetScript("OnClick")(SW)')
check(ev('NS.db.moveWindows') == False and ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116" and ev('Pt(PlayerSpellsFrame)') == "1 TOPLEFT 16 -116",
      "off: every window in the game's spot at once")
check(ev('NS.db.winPos.CharacterFrame ~= nil'), "…where you put them kept")
check(ev('Drag(FriendsFrame)') is not True, "…no drags")
ex('GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116", "…the game's spots stay")
ex('SW:SetChecked(true); SW:GetScript("OnClick")(SW)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 800" and ev('Pt(PlayerSpellsFrame)') == "1 BOTTOMLEFT 900 700", "on again: where you put them")

# off-screen after a smaller resolution: kept inside
ex('UIParent.__w, UIParent.__h = 1280, 720; GamePlace(CharacterFrame)')
check(ev('Pt(CharacterFrame)') == "1 BOTTOMLEFT 600 720", "a smaller screen: kept inside it")
ex('UIParent.__w, UIParent.__h = 1920, 1080; GamePlace(CharacterFrame)')

# /wx snapback: all back
ex('CHATLINES = {}; SlashCmdList["WATCHX"]("snapback")')
check(ev('Pt(CharacterFrame)') == "1 TOPLEFT 16 -116" and ev('Pt(PlayerSpellsFrame)') == "1 TOPLEFT 16 -116" and ev('next(NS.db.winPos) == nil'),
      "/wx snapback: every window back, nothing kept")
check(ev('Said("2 windows back")'), "…it says how many")
ex('CHATLINES = {}; SlashCmdList["WATCHX"]("snapback")')
check(ev('Said("no window moved")'), "again: none moved")
ex('SlashCmdList["WATCHX"]("windows off")')
check(ev('NS.db.moveWindows') == False, "/wx windows off")
ex('SlashCmdList["WATCHX"]("windows")')
check(ev('NS.db.moveWindows') == True, "/wx windows: on again")

# nothing written into the game's frames but the two hooks
extra = ev('''(function()
  local out = {}
  for _, f in ipairs({ CharacterFrame, FriendsFrame, PlayerSpellsFrame }) do
    for k in pairs(f) do
      if not KEYS[f][k] and not tostring(k):match("^__") and k ~= "SetPoint" and k ~= "ClearAllPoints" then out[#out + 1] = f:GetName() .. "." .. tostring(k) end
    end
  end
  return table.concat(out, ", ")
end)()''')
check(extra == "", "no field of WatchX's on the game's frames" + (": " + extra if extra else ""))

# another addon moves them: left to it
ex('SlashCmdList["WATCHX"]("windows off"); OTHER = "ClassicUIForever"; NS.GameWin.Recheck(); CHATLINES = {}; GameWindow("MerchantFrame"); NS.SetMoveWindows(true)')
check(ev('NS.GameWin.Taken(MerchantFrame)') is None and ev('Said("ClassicUIForever moves them already")'), "ClassicUI Forever loaded: left to it, and it says so")
ex('OTHER = nil; NS.GameWin.Recheck()')

# a reload: where you left it, from the start
lua2, ex2, ev2 = load(STUBS + '\nWatchXDB = { moveWindows = true, winPos = { CharacterFrame = { 500, 900 } } }\n')
check(ev2('Pt(CharacterFrame)') == "1 BOTTOMLEFT 500 900", "after a reload: where you left it")
ex2('CharacterFrame:Show(); GamePlace(CharacterFrame)')
check(ev2('Pt(CharacterFrame)') == "1 BOTTOMLEFT 500 900", "…the game opening it: still there")

errs = errors(ev) + errors(ev2)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
if fails:
    sys.exit(1)
print("game windows: all checks passed")
