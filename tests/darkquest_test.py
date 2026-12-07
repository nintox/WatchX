# A quest's page in the whole game dark: its material (bronze, stone, marble) is four pictures – all four keep their
# colour alike, as parchment does. (Was: the top left one kept – it's big – and the other three grey, a bright block
# on a grey page; this client gives a picture's number, not its path, so the page's file didn't say so.) Each time the
# game puts the page again (the next quest) too, and searched (no list) the same.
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
-- a quest giver's window, its page bronze (the game's QuestFrame_SetMaterial): four pieces – the top left one big
QuestFrame = frame("Frame", "QuestFrame", UIParent); QuestFrame:Hide()
local ns9 = frame("Frame", nil, QuestFrame, "NineSlice")
Q_EDGE = tex(ns9, "TopEdge", "UI-Frame-Metal-EdgeTop")
local panel = frame("Frame", "QuestFrameDetailPanel", QuestFrame)
PIECES = {}
for _, p in ipairs({ { "TopLeft", 256, 256 }, { "TopRight", 64, 256 }, { "BotLeft", 256, 128 }, { "BotRight", 64, 128 } }) do
    local t = tex(panel, nil, nil, 136000, p[2], p[3])   -- (a file's number: no path to go by)
    t.__name = "QuestFrameDetailPanelMaterial" .. p[1]; _G[t.__name] = t
    PIECES[#PIECES + 1] = t
end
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
function greyPieces() local n = 0 for _, t in ipairs(PIECES) do if grey(t) then n = n + 1 end end return n end
function plainPieces() local n = 0 for _, t in ipairs(PIECES) do if plain(t) then n = n + 1 end end return n end
''')

# 1) the whole game dark, a quest giver's window opened: its edge grey, its page's four pieces all in their colour
ex('NS.DarkGame.Restore(); NS.DarkGame.All(); tick(0.5, 0.05); QuestFrame:Show(); tick(0.3, 0.05)')
check(ev('grey(Q_EDGE)'), "a quest giver's window: its edge grey")
check(ev('plainPieces()') == 4, "…its page (bronze) – all four pieces in their colour, not one bright and three grey: %d plain" % ev('plainPieces()'))

# 2) the next quest: the game puts its page's pictures again – still all four alike
ex('for i, t in ipairs(PIECES) do t:SetTexture(137000 + i) end; tick(0.1, 0.05)')
check(ev('plainPieces()') == 4, "the next quest (the page put again): still all four alike – %d plain" % ev('plainPieces()'))

# 3) searched instead of the list (darkWalk): the same
ex('QuestFrame:Hide(); NS.DarkGame.Restore(); NS.db.darkWalk = true; NS.DarkGame.All(); tick(0.5, 0.05); QuestFrame:Show(); tick(0.5, 0.05)')
check(ev('grey(Q_EDGE)') and ev('plainPieces()') == 4, "searched (no list): the edge grey, the page's four pieces alike")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("dark quest page:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
