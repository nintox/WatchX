# The game's own bags where you put them: off (the start) – the game's own place; /wx bags: on, the bags open, says to
# drag one by its title. Not in Unlock bars (a box over every bag open lay over the screen). Dragged by its title: they
# go there, and from then on they open there – the game places them, WatchX puts the first one on a box it never
# shows. Off: the game's place again (the place kept, for on again).
import sys
from harness import load, errors

STUBS = r'''
function hooksecurefunc(a, b, c)
    local t, k, fn = a, b, c
    if type(a) == "string" then t, k, fn = _G, a, b end
    local orig = type(t) == "table" and t[k]
    if type(orig) ~= "function" then return end
    t[k] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
-- the game's bags: one bag (the combined one), placed by the game as it opens (bottom right)
ContainerFrameCombinedBags = CreateFrame("Frame", "ContainerFrameCombinedBags", UIParent); ContainerFrameCombinedBags:Hide()
ContainerFrameCombinedBags:SetSize(300, 400)
ContainerFrameSettingsManager = { GetBagsShown = function(self)
    if ContainerFrameCombinedBags:IsShown() then return { ContainerFrameCombinedBags } end return {} end }
GAME_PLACED = 0
function UpdateContainerFrameAnchors()
    GAME_PLACED = GAME_PLACED + 1
    local f = ContainerFrameSettingsManager:GetBagsShown()[1]
    if f then f:ClearAllPoints(); f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -100, 100) end
end
function OpenAllBags() ContainerFrameCombinedBags:Show(); UpdateContainerFrameAnchors() end
function CloseAllBags() ContainerFrameCombinedBags:Hide() end
-- where a frame is, from its first point (on the screen, or on another frame by the same corner)
local function Box(f)
    local p, rel, rp, x, y = f:GetPoint(1)
    local w, h = f:GetWidth() or 0, f:GetHeight() or 0
    if not p then return 100, 200, 500, 480 end
    local ax, ay
    if rel == UIParent then
        ax = rp:find("LEFT") and 0 or rp:find("RIGHT") and 1920 or 960
        ay = rp:find("BOTTOM") and 0 or rp:find("TOP") and 1080 or 540
    elseif rel then
        local l, r, t, b = Box(rel)
        ax = rp:find("LEFT") and l or rp:find("RIGHT") and r or (l + r) / 2
        ay = rp:find("BOTTOM") and b or rp:find("TOP") and t or (t + b) / 2
    else return 100, 200, 500, 480 end
    local L = ax + x - (p:find("LEFT") and 0 or p:find("RIGHT") and w or w / 2)
    local B = ay + y - (p:find("BOTTOM") and 0 or p:find("TOP") and h or h / 2)
    return L, L + w, B + h, B
end
_G.BoxOf = Box
function methods:GetLeft() local l = Box(self) return l end
function methods:GetRight() local _, r = Box(self) return r end
function methods:GetTop() local _, _, t = Box(self) return t end
function methods:GetBottom() local _, _, _, b = Box(self) return b end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SNAPPED = 0
NS.Snap = function(f) SNAPPED = SNAPPED + 1 end
function on(f) local p, rel, rp, x, y = f:GetPoint(1) return (rel and rel.GetName and rel:GetName() or tostring(rel)) .. " " .. tostring(p) .. " " .. tostring(rp) end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
LOADED = {}
C_AddOns.IsAddOnLoaded = function(n) return LOADED[n] == true end
NS.GameWin.Recheck()
''')
B = "ContainerFrameCombinedBags"

# 1) off (the start): the game's own place
ex('OpenAllBags()')
check(ev('NS.db.bagMove') is not True and ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "off (the start): the bags in the game's own place")
ex('CloseAllBags()')

# 2) /wx bags: on, the bags open – says to drag one by its title; nothing over them
ex('CHATLINES = {}; SlashCmdList.WATCHX("bags")')
check(ev('NS.db.bagMove') is True and ev('%s:IsShown()' % B) and not ev('WatchXBags and WatchXBags:IsShown()'), "/wx bags: on, the bags open – nothing over them")
check(ev('said("Drag a bag by its title")'), "…and says what to do")
check(ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "…never moved: still the game's place (no jump)")

# 3) Unlock bars: no box over the bags (as big as every bag open, it lay over the screen) – the bags left as they are
ex('NS.StartMove(); tick(0.3, 0.1)')
check(not ev('WatchXBags and WatchXBags:IsShown()'), "Unlock bars: no box over the bags")
check(ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "…the bags left where the game has them")
ex('NS.StopMove()')
check(ev('%s:IsShown()' % B), "…locked again: the bags still open (you opened them)")

# 4) dragged by its title: the bags there; shut and opened later: there (the game places them, WatchX puts the first
# on the box); unlocked again: still there, nothing over them
ex(r'''
%s:GetScript("OnMouseDown")(%s, "LeftButton")
WatchXBags:ClearAllPoints(); WatchXBags:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 400, 900)
%s:GetScript("OnMouseUp")(%s, "LeftButton")
''' % (B, B, B, B))
l, r, t, b = ev('{ BoxOf(%s) }' % B).values()
check((l, r, t, b) == (400, 700, 900, 500), "dragged by its title: the bag went there (%s %s %s %s)" % (l, r, t, b))
ex('CloseAllBags(); OpenAllBags()')
l, r, t, b = ev('{ BoxOf(%s) }' % B).values()
check(ev('on(%s)' % B) == "WatchXBags BOTTOMRIGHT BOTTOMRIGHT" and (l, r, t, b) == (400, 700, 900, 500),
      "the bags opened later: where you put them (the game places them, WatchX puts them on the box)")
ex('NS.StartMove(); tick(0.3, 0.1)')
l, r, t, b = ev('{ BoxOf(%s) }' % B).values()
check(not ev('WatchXBags:IsShown()') and (l, r, t, b) == (400, 700, 900, 500), "unlocked: still there, nothing over them")
ex('NS.StopMove()')

# 6) off: the game's place at once; opened again: still the game's; the place kept; on: there again
ex('NS.BagsSet(false)')
check(ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT" and ev('NS.db.bagPoint') is not None, "off: the game's own place at once (the place kept)")
ex('CloseAllBags(); OpenAllBags()')
check(ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "…opened again: the game's place")
ex('NS.BagsSet(true); OpenAllBags()')
check(ev('on(%s)' % B) == "WatchXBags BOTTOMRIGHT BOTTOMRIGHT", "on again: where you put them")

# 7) another addon that moves every window (and the bags): WatchX leaves them to it – not named
ex('LOADED.BlizzMove = true; NS.GameWin.Recheck(); CloseAllBags(); OpenAllBags()')
check(ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "another addon moves every window: the bags left to it")
ex('CHATLINES = {}; SlashCmdList.WATCHX("bags")')
check(ev('said("Another addon")') and not ev('said("BlizzMove")'), "…/wx bags says so (without its name)")
ex('LOADED.BlizzMove = nil; NS.GameWin.Recheck()')
# ClassicUI Forever with its bars: it only nudges the bags where the game has them – one WatchX has moved stays
# WatchX's; with its bags set over its bar (its own setting) it places them itself: left to it
ex('LOADED.ClassicUIForever = true; LOADED.ClassicUIForever_ActionBars = true; NS.GameWin.Recheck(); CloseAllBags(); OpenAllBags()')
check(ev('on(%s)' % B) == "WatchXBags BOTTOMRIGHT BOTTOMRIGHT", "ClassicUI Forever's bars on: the bags still where you put them")
ex('ForeverClassicUIDB = { bagsAboveRow = true }; CloseAllBags(); OpenAllBags()')
check(ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "…its bags set over its bar: left to it")
ex('ForeverClassicUIDB = { bagsAboveRow = true }; LOADED.ClassicUIForever_ActionBars = nil; NS.GameWin.Recheck(); CloseAllBags(); OpenAllBags()')
check(ev('on(%s)' % B) == "WatchXBags BOTTOMRIGHT BOTTOMRIGHT", "…its bars not loaded: nobody else places them – WatchX's")
ex('LOADED.ClassicUIForever = nil; ForeverClassicUIDB = nil; NS.GameWin.Recheck()')

# 8) no Unlock: the bag itself held and dragged – the bags go there and stay; a click alone moves nothing; an item
# carried: no move
ex('NS.BagsSet(true); NS.db.bagPoint = nil; NS.db.bagTipSeen = nil; CloseAllBags(); OpenAllBags()')
check(ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "(never moved: the game's place)")
ex('%s:GetScript("OnMouseDown")(%s, "LeftButton"); %s:GetScript("OnMouseUp")(%s, "LeftButton")' % (B, B, B, B))
check(ev('NS.db.bagPoint') is None and ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "a click on the bag (no move): nothing kept, the game's place")
ex(r'''
CHATLINES = {}
%s:GetScript("OnMouseDown")(%s, "LeftButton")
WatchXBags:ClearAllPoints(); WatchXBags:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 200, 800)
%s:GetScript("OnMouseUp")(%s, "LeftButton")
''' % (B, B, B, B))
l, r, t, b = ev('{ BoxOf(%s) }' % B).values()
pt = ev('NS.db.bagPoint')
check((l, r, t, b) == (200, 500, 800, 400) and pt is not None and pt[1] == "BOTTOMRIGHT" and not ev('WatchXBags:IsShown()'),
      "dragged by itself (no Unlock): the bags there, the place kept (%s %s %s %s)" % (l, r, t, b))
check(ev('said("they open there from now on")'), "…says so the first time")
ex('CloseAllBags(); OpenAllBags()')
l, r, t, b = ev('{ BoxOf(%s) }' % B).values()
check((l, r, t, b) == (200, 500, 800, 400), "…opened again: there")
ex('CursorHasItem = function() return true end; %s:GetScript("OnMouseDown")(%s, "LeftButton")' % (B, B))
check(not ev('WatchXBags:IsShown()'), "an item carried: not a move")
ex('CursorHasItem = nil; NS.BagsSet(false); %s:GetScript("OnMouseDown")(%s, "LeftButton")' % (B, B))
check(not ev('WatchXBags:IsShown()') and ev('on(%s)' % B) == "UIParent BOTTOMRIGHT BOTTOMRIGHT", "off: the bag isn't moved by holding it")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("bags:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
