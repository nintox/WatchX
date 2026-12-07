# The whole game dark by its list (DarkList.lua): each grey picture of the game's frames by its place, recorded in the
# game – gone to directly, no frame searched. A picture in the list is still judged (an icon there now: kept); a
# window that loads late is taken from the list as it does, one that builds its rows as it opens as it opens; a party
# member's frame as it's built. What the list hasn't got at all (a window never recorded, a bar it never met) is
# searched as before; while recording everything is searched (to find more). And the list itself: what it holds.
import sys
from harness import load, errors

STUBS = r'''
WatchXDB = { theme = "dark", wizardSeen = true }
function methods:SetDesaturated(v) self.__desat = v and true or false end
function methods:IsDesaturated() return self.__desat or false end
function methods:GetParentKey() return self.__key end
function methods:IsObjectType(k) return self.__kind == k end
function methods:IsVisible() local f = self while f do if f.__shown == false then return false end f = f.__parent end return true end
local REGION = { Texture = true, FontString = true, MaskTexture = true }
function methods:GetRegions() local t = {} for _, f in ipairs(FRAMES) do if f.__parent == self and REGION[f.__kind] then t[#t + 1] = f end end return unpack(t) end
function methods:GetChildren() local t = {} for _, f in ipairs(FRAMES) do if f.__parent == self and not REGION[f.__kind] then t[#t + 1] = f end end return unpack(t) end
function hooksecurefunc(a, b, c)
    local t, k, fn = a, b, c
    if type(a) == "string" then t, k, fn = _G, a, b end
    local orig = type(t) == "table" and t[k]
    if type(orig) ~= "function" then return end
    t[k] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
function tex(parent, key, atlas, file, w, h)
    local t = parent:CreateTexture()
    t.__key = key
    if key then parent[key] = t end
    if atlas then t:SetAtlas(atlas) end
    if file then t:SetTexture(file) end
    t:SetDrawLayer("ARTWORK")
    t.__w, t.__h = w or 40, h or 40
    return t
end
function frame(kind, name, parent, key) local f = CreateFrame(kind, name, parent); f.__key = key; if key then parent[key] = f end return f end
-- the player frame: its ring (in the list), another ring the list hasn't got, a portrait put in the list by mistake
PlayerFrame = frame("Frame", "PlayerFrame", UIParent)
local pc = frame("Frame", nil, PlayerFrame, "PlayerFrameContainer")
P_FRAME = tex(pc, "FrameTexture", "UI-HUD-UnitFrame-Player-PortraitOn")
P_OTHER = tex(pc, "VehicleFrameTexture", "UI-HUD-UnitFrame-Player-PortraitOn-Vehicle")
P_PORTRAIT = tex(pc, "PlayerPortrait", nil, 136243)
-- the action bar: a picture with no name or key (by its place: its 2nd), a frame with none (its 1st) and its edge
MainActionBar = frame("Frame", "MainActionBar", UIParent)
tex(MainActionBar, "BorderArt", "UI-HUD-ActionBar-Frame")
GRYPHON = tex(MainActionBar, nil, "UI-HUD-ActionBar-Gryphon-Left")
local anon = frame("Frame", nil, MainActionBar)
DIV_CENTER = tex(anon, "Center", "UI-HUD-ActionBar-Divider")
-- a picture with a name of its own (a root of the list)
local b1 = frame("CheckButton", "ActionButton1", MainActionBar)
ActionButton1NormalTexture = tex(b1, nil, "UI-HUD-ActionBar-IconFrame"); ActionButton1NormalTexture.__name = "ActionButton1NormalTexture"
-- the target: not in the list at all – searched as before
TargetFrame = frame("Frame", "TargetFrame", UIParent)
T_FRAME = tex(TargetFrame, "FrameTexture", "UI-HUD-UnitFrame-Target-PortraitOn")
-- the party: its 2nd member's frame built later
PartyFrame = frame("Frame", "PartyFrame", UIParent)
P1 = tex(frame("Button", nil, PartyFrame, "MemberFrame1"), "Texture", "UI-HUD-UnitFrame-Party-PortraitOn")
-- the merchant (in the list): its rows built as it opens
MerchantFrame = frame("Frame", "MerchantFrame", UIParent); MerchantFrame:Hide()
M_EDGE = tex(MerchantFrame, "TopEdge", "UI-Frame-Metal-EdgeTop")
local rows = frame("Frame", nil, MerchantFrame, "Rows")
-- the mail (not in the list): searched as it opens
MailFrame = frame("Frame", "MailFrame", UIParent); MailFrame:Hide()
MAIL_EDGE = tex(MailFrame, "TopEdge", "UI-Frame-Metal-EdgeTop")
function issecurevariable() return true end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function grey(t) local r, g, b = t:GetVertexColor() return t.__desat == true and math.abs(r - 0.36) < 0.01 end
function plain(t) local r, g, b = t:GetVertexColor() return not t.__desat and r == 1 and g == 1 and b == 1 end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
''')
def grey(n): return ev('grey(%s)' % n)
def plain(n): return ev('plain(%s)' % n)

# 0) the list itself (DarkList.lua, recorded in the game): big, in its form, what keeps its colour left out
stats = ev(r'''(function()
    local L, n, bad = NS.DARK_LIST, 0, 0
    local function walk(t) for k, v in pairs(t) do
        if type(k) == "number" and (k == 0 or k ~= math.floor(k)) then bad = bad + 1 end
        if type(k) ~= "number" and type(k) ~= "string" then bad = bad + 1 end
        if v == 1 then n = n + 1 elseif type(v) == "table" then walk(v) else bad = bad + 1 end
    end end
    if type(L) ~= "table" then return "none" end
    walk(L)
    local p = L.PlayerFrame and L.PlayerFrame.PlayerFrameContainer and L.PlayerFrame.PlayerFrameContainer.FrameTexture
    return n .. " " .. bad .. " " .. tostring(p)
end)()''')
print("    the list: %s (pictures, wrong entries, the player frame's ring)" % stats)
n, bad, ring = stats.split()
check(int(n) > 5000 and int(bad) == 0 and ring == "1", "DarkList.lua: over 5000 pictures, all in form, the player frame's ring in it")
check("L.ContainerFrameCombinedBags=" in open("../DarkList.lua", encoding="utf-8").read() and "L.BankFrame=" in open("../DarkList.lua", encoding="utf-8").read(),
      "…the game's own bags and bank in it")
src = open("../DarkList.lua", encoding="utf-8").read()
for word in ["ReadyCheck", "AutoCastOverlay", "AbsorbOverlay", "isDead", "Disconnect", "JumpHint", "AvailableTraitFrame",
             "BattlepayItemTexture"]:
    check(word not in src, "…no %s (keeps its colour)" % word)
check("ProfessionMicroButton={" not in src or "ProfessionMicroButton={[-" not in src, "…no micro menu button's symbol")

# 1) the list (a small one of these frames): logged in – from it, at once; nothing searched
ex(r'''
NS.DARK_LIST = {
    PlayerFrame = { PlayerFrameContainer = { FrameTexture = 1, PlayerPortrait = 1 } },
    MainActionBar = { BorderArt = 1, [-2] = 1, [1] = { Center = 1 } },
    ActionButton1NormalTexture = 1,
    PartyFrame = { MemberFrame1 = { Texture = 1 }, MemberFrame2 = { Texture = 1 } },
    MerchantFrame = { TopEdge = 1, Rows = { [2] = { Edge = 1 } } },
    ProfessionsFrame = { NineSlice = { TopEdge = 1 } },
}
NS.DarkGame.Restore(); fire("PLAYER_ENTERING_WORLD", false, true)
''')
check(grey("P_FRAME") and grey("GRYPHON") and grey("DIV_CENTER") and grey("ActionButton1NormalTexture") and grey("P1"),
      "a /reload: from the list at once – by key, by place (a picture, a frame), by its own name")
check(plain("P_OTHER"), "…one the list hasn't got, in a frame it has: not searched for (plain)")
check(not grey("P_PORTRAIT"), "…a portrait in the list by mistake: still kept (each judged as it's met)")
check(grey("T_FRAME"), "…a frame the list hasn't got at all (the target): searched as before – grey")
ex('tick(4, 0.1)')

# 2) the game puts one back white: grey again (it watches itself)
ex('GRYPHON:SetVertexColor(1, 1, 1)')
check(grey("GRYPHON"), "the game puts one from the list back white: grey again at once")

# 3) a window that loads late (the professions): from the list as its addon loads
ex(r'''
ProfessionsFrame = frame("Frame", "ProfessionsFrame", UIParent); ProfessionsFrame:Hide()
PROF_EDGE = tex(frame("Frame", nil, ProfessionsFrame, "NineSlice"), "TopEdge", "UI-Frame-Metal-EdgeTop")
fire("ADDON_LOADED", "Blizzard_Professions")
''')
check(grey("PROF_EDGE"), "a window that loads late (not open yet): from the list as it loads")

# 4) the merchant opens: its rows, built as it opens, from the list then
ex(r'''
local r1 = frame("Button", nil, MerchantFrame.Rows); R1 = tex(r1, "Edge", "UI-Frame-Metal-EdgeTop")
local r2 = frame("Button", nil, MerchantFrame.Rows); R2 = tex(r2, "Edge", "UI-Frame-Metal-EdgeTop")
MerchantFrame:Show(); tick(0.2, 0.05)
''')
check(grey("M_EDGE") and grey("R2"), "the merchant opened: its edge and the row in the list (built as it opened) grey")
check(plain("R1"), "…a row the list hasn't got: not searched for")

# 5) a window the list hasn't got (the mail): searched as it opens
ex('MailFrame:Show(); tick(0.3, 0.05)')
check(grey("MAIL_EDGE"), "a window the list hasn't got (the mail): searched as it opens – grey")

# 6) a party member's frame the game builds: from the list as it's there
ex(r'''
local m2 = frame("Button", nil, PartyFrame, "MemberFrame2"); P2 = tex(m2, "Texture", "UI-HUD-UnitFrame-Party-PortraitOn")
fire("GROUP_ROSTER_UPDATE"); tick(0.2, 0.05)
''')
check(grey("P2"), "a party member's frame built later: from the list as it's there")

# 7) off: all back; on: from the list again
ex('CHATLINES = {}; SlashCmdList.WATCHX("dark off")')
check(plain("P_FRAME") and plain("GRYPHON") and plain("PROF_EDGE") and plain("R2") and plain("P2"), "/wx dark off: every one back")
ex('SlashCmdList.WATCHX("dark on"); tick(0.3, 0.05)')
check(grey("P_FRAME") and grey("GRYPHON") and grey("PROF_EDGE") and grey("P2") and plain("P_OTHER"), "/wx dark on: from the list again")

# 8) recording: everything searched (to find more) – what the list hasn't got is found and kept in the recording
ex('CHATLINES = {}; SlashCmdList.WATCHX("dark record"); tick(0.5, 0.05)')
check(grey("P_OTHER") and grey("R1"), "recording: searched – what the list hasn't got grey too")
rec = ev('NS.db.darkRecord')
check(rec is not None and rec["PlayerFrame.PlayerFrameContainer.VehicleFrameTexture"] == "grey", "…and in the recording")
ex('SlashCmdList.WATCHX("dark record")')

# 9) no list (darkWalk): searched as before
ex('NS.DarkGame.Restore(); NS.db.darkWalk = true; NS.DarkGame.All(); tick(0.5, 0.05)')
check(grey("P_OTHER") and grey("P_FRAME"), "darkWalk: every frame searched, as before")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("dark list:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
