# Minimap buttons in one: the other addons' minimap buttons gathered in one (a bag on the minimap) – all of them to
# begin with; click the bag: they open beside it. Shift-drag one out (it follows the mouse): back on the minimap
# where it was (kept there); Shift-drag one on the minimap onto the panel or the bag: in again. The game's own and map pins are left alone, so is one another addon took.
# While one's in here its addon can't move it. Off: all of them back.
import sys
from harness import load, errors, ui_source

STUBS = r'''
Minimap = CreateFrame("Frame", "Minimap", UIParent); Minimap:SetSize(140, 140)
KIDS = {}
function Minimap:GetChildren() return unpack(KIDS) end
function Kid(name, parent)
  local b = CreateFrame("Button", name, parent or Minimap)
  b:SetSize(31, 31); b:SetPoint("CENTER", Minimap, "CENTER", 50, 20); b:Show()
  b.IsObjectType = function() return true end
  if not parent then KIDS[#KIDS + 1] = b end
  return b
end
local zed = Kid("ZedMinimapButton"); zed:SetScript("OnDragStart", function(s) s.ownDrag = true end); local al = Kid("AlphaMinimapButton")
-- (the minimap-icon library's: a layer of its own – "fixed": a new one asked for does nothing)
al.fixed, al.lvl = true, 2
al.HasFixedFrameLevel = function(s) return s.fixed end; al.SetFixedFrameLevel = function(s, v) s.fixed = v end
al.SetFrameLevel = function(s, l) if not s.fixed then s.lvl = l end end; al.GetFrameLevel = function(s) return s.lvl end
 local ga = Kid("LibDBIcon10_Gamma"); ga.db = { minimapPos = 225 }
 Kid("HandyNotesPin12"); Kid("MinimapZoomIn"); Kid("Beta_Minimap")
OTHER = CreateFrame("Frame", "SomeoneElsesBox", UIParent)
Kid("TakenMinimapButton", OTHER)
function issecurevariable(_, n) return n == "MinimapZoomIn" end
function IsControlKeyDown() return false end
CX, CY = 0, 0
function GetCursorPosition() return CX, CY end
function IsMouseButtonDown() return true end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond:
        fails.append(what)

M = 'NS.MapButtons'
check(ev('NS.MapButtons ~= nil') and not ev('NS.MapButtons.On()'), "loaded, off to begin with")
check("MinimapButtons.lua" in open("../WatchX.toc").read(), "in the TOC")
ex('NS.MapButtons.Set(true)')
held = ev('(function() local t = {} for _, b in ipairs(NS.MapButtons.list) do t[#t + 1] = NS.MapButtons.Label(b) end return table.concat(t, ",") end)()')
check(held == "Alpha,Beta,Gamma,Zed", "on: every addon's minimap button gathered, by name (%s)" % held)
check(ev('HandyNotesPin12:GetParent() == Minimap') and ev('MinimapZoomIn:GetParent() == Minimap'), "…a map pin and the game's own: left alone")
check(ev('TakenMinimapButton:GetParent() == SomeoneElsesBox'), "…one another addon took: left to it")
check(ev('AlphaMinimapButton:GetParent() == WatchXMapButtons'), "…in WatchX's panel")
ex('AlphaMinimapButton:ClearAllPoints(); AlphaMinimapButton:SetPoint("CENTER", Minimap, "CENTER", 99, 99)')
check(ev('(select(2, AlphaMinimapButton:GetPoint(1))) == WatchXMapButtons'), "while it's in here, its addon can't move it")

# the bag: click – they open beside it
check(ev('NS.MapButtons.button ~= nil') and ev('NS.MapButtons.button:GetName()') == "LibDBIcon10_WatchXButtons", "a bag of its own on the minimap")
check(not ev('NS.MapButtons.IsButton(NS.MapButtons.button)'), "…never gathered itself")
ex('NS.MapButtons.Toggle()')
check(ev('WatchXMapButtons:IsShown()'), "click it: they open")
check(ev('AlphaMinimapButton:GetFrameLevel() > WatchXMapButtons:GetFrameLevel()'), "…over the panel's background (not greyed or covered by it) – a layer of its own let go of")
ex('AlphaMinimapButton:GetScript("OnEnter")(AlphaMinimapButton)')
check(ev('AlphaMinimapButton.watxGlow') == True, "…pointed at: lit")
obj = 'LibStub("LibDataBroker-1.1"):GetDataObjectByName("WatchXButtons")'
check(ev(obj + '.icon') == "Interface\\AddOns\\WatchX\\Media\\logo", "…WatchX's own icon")
ex('SETTINGS = nil; NS.ToggleSettings = function(k) SETTINGS = k or "where you were" end; ' + obj + '.OnClick(UIParent, "RightButton")')
check(ev('SETTINGS') == "where you were", "right-click it: the settings, where you were")
ex('IsControlKeyDown = function() return true end; ' + obj + '.OnClick(UIParent, "LeftButton"); IsControlKeyDown = function() return false end')
check(ev('WatchXMenu and WatchXMenu:IsShown()'), "Ctrl-click: which ones are in it")
ex('WatchXMenu:Hide()')
check(ev('WatchXMapButtons:GetWidth()') == 2 * 8 + 4 * 34, "…side by side (%s)" % ev('WatchXMapButtons:GetWidth()'))
ex('NS.db.mapCols = 2; NS.MapButtons.Layout()')
check(ev('WatchXMapButtons:GetHeight()') == 2 * 8 + 2 * 34, "…two in a row: two rows")
ex('NS.db.mapCols = nil; NS.MapButtons.Layout(); NS.MapButtons.Toggle()')
check(not ev('WatchXMapButtons:IsShown()'), "click again: closed")
ex('NS.MapButtons.Toggle(); WatchXMapButtons.IsMouseOver = function() return true end; tick(12, 0.25)')
check(ev('WatchXMapButtons:IsShown()'), "the mouse on it: stays open")
check(ev('WatchXMapButtons:GetScript("OnUpdate")') is None, "…open: nothing run every frame (a timer)")
ex('WatchXMapButtons.IsMouseOver = function() return false end; tick(8, 0.25)')
check(ev('WatchXMapButtons:IsShown()'), "…the mouse off it a while: still open")
ex('tick(3, 0.25)')
check(not ev('WatchXMapButtons:IsShown()'), "…10 s without the mouse: closed by itself")
ex('NS.MapButtons.Toggle(); tick(5, 0.25); NS.MapButtons.Toggle(); tick(0.1); NS.MapButtons.Toggle(); tick(8, 0.25)')
check(ev('WatchXMapButtons:IsShown()'), "…closed and opened again: its 10 s from then, not from before")
ex('NS.MapButtons.Toggle()')

# Shift-drag one out of the panel: it follows the mouse; let go on the panel: still in; off it: on the minimap
P = 'WatchXMapButtons'
def drag_start(b):
    ex('IsShiftKeyDown = function() return true end; %s:GetScript("OnDragStart")(%s); IsShiftKeyDown = function() return false end' % (b, b))
def drag_stop(b):
    ex('%s:GetScript("OnDragStop")(%s)' % (b, b))
def over(panel=False, bag=False):
    ex('%s.IsMouseOver = function() return %s end; NS.MapButtons.button.IsMouseOver = function() return %s end'
       % (P, "true" if panel else "false", "true" if bag else "false"))
ex('NS.MapButtons.Toggle()')
drag_start('ZedMinimapButton')
check(ev('NS.MapButtons.dragging == ZedMinimapButton') and ev('ZedMinimapButton:GetParent() == UIParent'), "Shift-drag one in the panel: picked up")
ex('CX, CY = 300, 200; tick(0.1, 0.05)')
check(ev('(select(4, ZedMinimapButton:GetPoint(1)))') == 300 and ev('(select(5, ZedMinimapButton:GetPoint(1)))') == 200, "…it follows the mouse")
check(ev('WatchXMapDrag:IsShown()') and "minimap" in str(ev('WatchXMapDrag.text:GetText()')), "…a line under it: where it goes (%s)" % ev('WatchXMapDrag.text:GetText()'))
over(panel=True); ex('tick(0.1, 0.05)')
check("Stays in here" in str(ev('WatchXMapDrag.text:GetText()')), "…over the panel: it says it stays in")
check(ev('(select(4, AlphaMinimapButton:GetPoint(1)))') == 8 + 17, "…the others close the gap while it's out")
drag_stop('ZedMinimapButton')
check(ev('ZedMinimapButton:GetParent() == WatchXMapButtons') and ev('NS.MapButtons.held[ZedMinimapButton] ~= nil') and not ev('WatchXMapDrag:IsShown()'),
      "…let go on the panel: still in, in its place")
over()
drag_start('ZedMinimapButton'); ex('CX, CY = 250, 490; tick(0.1, 0.05)')
check("On the minimap" in str(ev('WatchXMapDrag.text:GetText()')), "…off the panel: it says on the minimap")
drag_stop('ZedMinimapButton')
pt = ev('(function() local p, r, q, x, y = ZedMinimapButton:GetPoint(1) return string.format("%s %s %.1f %.1f", p, r:GetName(), x, y) end)()')
check(ev('ZedMinimapButton:GetParent() == Minimap') and pt == "CENTER Minimap 80.0 0.0", "…let go off it: on the minimap's edge, on the side you let go (%s)" % pt)
check(ev('NS.db.mapSpot.ZedMinimapButton.a') == 0, "…that spot kept (set again at login)")
check(ev('NS.db.mapFree.ZedMinimapButton') == True, "…kept there")
ex('NS.MapButtons.Scan()')
check(ev('ZedMinimapButton:GetParent() == Minimap'), "…not gathered again")
ex('ZedMinimapButton:SetPoint("CENTER", Minimap, "CENTER", 10, 10)')
check(ev('(select(4, ZedMinimapButton:GetPoint(1)))') == 10, "…its addon moves it again")
ex('ZedMinimapButton.ownDrag = nil; ZedMinimapButton:GetScript("OnDragStart")(ZedMinimapButton)')
check(ev('ZedMinimapButton.ownDrag') == True and not ev('NS.MapButtons.dragging'), "…dragged without Shift: its addon's own drag")

# Shift-drag one on the minimap: it follows the mouse, the panel opens; let go anywhere: back; on the panel: in
ex('%s:Hide()' % P)
drag_start('ZedMinimapButton')
check(ev('ZedMinimapButton:GetParent() == UIParent') and ev('%s:IsShown()' % P), "Shift-drag one on the minimap: picked up, the panel opens to let go on")
ex('CX, CY = 640, 480; tick(0.1, 0.05)')
check(ev('(select(4, ZedMinimapButton:GetPoint(1)))') == 640, "…it follows the mouse")
ex('CX, CY = 150, 590; tick(0.1, 0.05)')
drag_stop('ZedMinimapButton')
pt = ev('(function() local p, r, q, x, y = ZedMinimapButton:GetPoint(1) return string.format("%s %s %.1f %.1f", p, r:GetName(), x, y) end)()')
check(ev('ZedMinimapButton:GetParent() == Minimap') and pt == "CENTER Minimap 0.0 80.0" and ev('NS.db.mapFree.ZedMinimapButton') == True,
      "…let go elsewhere: moved round the minimap to there, still on it (%s)" % pt)
# one made with the minimap-icon library: its own place kept as it keeps it
ex('IsShiftKeyDown = function() return true end; LibDBIcon10_Gamma:GetScript("OnDragStart")(LibDBIcon10_Gamma); IsShiftKeyDown = function() return false end')
ex('CX, CY = 50, 490; LibDBIcon10_Gamma:GetScript("OnDragStop")(LibDBIcon10_Gamma)')
check(ev('LibDBIcon10_Gamma:GetParent() == Minimap') and ev('LibDBIcon10_Gamma.db.minimapPos') == 180, "…a library icon: where you let go, kept by its addon (%s)" % ev('LibDBIcon10_Gamma.db.minimapPos'))
ex('NS.MapButtons.Gather(LibDBIcon10_Gamma)')
drag_start('ZedMinimapButton'); over(panel=True); ex('tick(0.1, 0.05)')
check("Into WatchX" in str(ev('WatchXMapDrag.text:GetText()')), "…over the panel: it says it goes in")
drag_stop('ZedMinimapButton'); over()
check(ev('ZedMinimapButton:GetParent() == WatchXMapButtons') and not ev('NS.db.mapFree.ZedMinimapButton'), "…let go on the panel: in again")
ex('NS.MapButtons.Free(ZedMinimapButton, true)')
drag_start('ZedMinimapButton'); over(bag=True); drag_stop('ZedMinimapButton'); over()
check(ev('ZedMinimapButton:GetParent() == WatchXMapButtons') and not ev('NS.db.mapFree.ZedMinimapButton'), "…or on WatchX's button: in again")
ex('%s:Hide()' % P)

# right-click: which ones – a click moves one; Gather them all
ex('NS.MapButtons.Menu(UIParent)')
rows = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, int(ev('#WatchXMenu.buttons')) + 1) if ev('WatchXMenu.buttons[%d]:IsShown()' % i)]
TICK = str(ev('NS.PICK_TICK')).strip()   # (the menus' own tick)
check(any("Alpha" in r and TICK in r for r in rows) and any("Gather them all" in r for r in rows), "right-click: each one ticked, Gather them all")
ex('for i = 1, #WatchXMenu.buttons do local b = WatchXMenu.buttons[i]; if b:IsShown() and tostring(b:GetText()):find("Alpha", 1, true) then b:GetScript("OnClick")(b) break end end')
check(ev('AlphaMinimapButton:GetParent() == Minimap'), "…a click: that one on the minimap")
ex('NS.MapButtons.Menu(UIParent); for i = 1, #WatchXMenu.buttons do local b = WatchXMenu.buttons[i]; if b:IsShown() and tostring(b:GetText()):find("Gather", 1, true) then b:GetScript("OnClick")(b) break end end')
check(ev('AlphaMinimapButton:GetParent() == WatchXMapButtons') and ev('NS.db.mapFree') is None, "…Gather them all: every one in again")

# off: all of them back where they were
ex('NS.MapButtons.Set(false)')
check(ev('AlphaMinimapButton:GetParent() == Minimap') and ev('Beta_Minimap:GetParent() == Minimap') and ev('#NS.MapButtons.list') == 0, "off: every one back on the minimap")
check(ev('AlphaMinimapButton.fixed') == True and ev('AlphaMinimapButton:GetFrameLevel()') < 5, "…its own layer again")
ex('Beta_Minimap:SetPoint("CENTER", Minimap, "CENTER", 7, 7)')
check(ev('(select(4, Beta_Minimap:GetPoint(1)))') == 7, "…their addons move them again")

ui = ui_source()
check('module("Minimap buttons in one"' in ui and 'Tick("Minimap buttons in one"' in ui and '{ "Minimap buttons in one",' in ui,
      "its switch in the settings, the setup guide and What's new")
check('"mapFree"' in open("../Profiles.lua").read(), "kept out of the profiles (the account's)")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("mapbuttons:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
