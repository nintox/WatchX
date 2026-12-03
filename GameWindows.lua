-- WatchX – move the game's own windows. With Settings > WatchX: Move the game's windows on, the game's windows
-- (Character, Spellbook & Talents, Professions, Social, the quest giver, merchant, trainer, mail, bank …) can be
-- dragged anywhere and stay there, after a reload too. Snap back puts one where the game had it: Shift-right-click
-- it, or Snap back in the settings and /wx snapback for all of them.
--
-- Nothing of the game's is replaced, set or called: a window gets SetMovable and its drag (its scripts hooked, not
-- set), and its SetPoint is hooked (hooksecurefunc, as ClassicUI Forever does on this client). The game puts a
-- window in its place each time one opens or closes; right after, the hook puts it back where you left it. No field
-- is written into the game's frames (weak tables here instead), so the window code stays clean. A window the game
-- guards (one with spell buttons) can't be moved in a fight: it waits for the fight's end. Off at the start; off
-- again, the windows are in the game's places at once (where you put them is kept for next time). Another addon
-- that moves the game's windows (ClassicUI Forever, BlizzMove, MoveAny): WatchX leaves them to it.
local _, ns = ...
local G = {}
ns.GameWin = G

-- the game's windows by name (one this client hasn't got is passed over; those that load later are taken then).
-- Not the world map (it goes full screen), the game menu, the settings, bags or popups.
local NAMES = {
    "CharacterFrame", "PlayerSpellsFrame", "SpellBookFrame", "PlayerTalentFrame", "TalentFrame", "ClassTalentFrame",
    "ProfessionsBookFrame", "ProfessionsFrame", "TradeSkillFrame", "CraftFrame", "FriendsFrame", "CommunitiesFrame",
    "GuildFrame", "LFGParentFrame", "PVEFrame", "PVPFrame", "HonorFrame", "QuestLogFrame", "QuestFrame", "GossipFrame",
    "MerchantFrame", "ClassTrainerFrame", "MailFrame", "OpenMailFrame", "BankFrame", "GuildBankFrame", "AuctionHouseFrame",
    "AuctionFrame", "TaxiFrame", "InspectFrame", "DressUpFrame", "TradeFrame", "MacroFrame", "ItemTextFrame", "TabardFrame",
    "PetStableFrame", "GuildRegistrarFrame", "PetitionFrame", "TimeManagerFrame", "AchievementFrame", "CollectionsJournal",
    "EncounterJournal", "ItemSocketingFrame", "AddonList",
}
G.NAMES = NAMES
local OTHERS = { "ClassicUIForever", "BlizzMove", "MoveAny", "BlizzMoveAll" }

local weak = { __mode = "k" }
local taken = setmetatable({}, weak)     -- window -> its name (hooked)
local home = setmetatable({}, weak)      -- window -> the game's anchors: point -> { SetPoint's arguments }
local dragging = setmetatable({}, weak)
local backAfter = setmetatable({}, weak) -- window -> to the game's place when the fight is over
local placing = false                    -- (our own SetPoint: not the game's)
local waiting = false                    -- something to do when the fight is over
local warned = false

local function db() return ns.db end
local function Say(t) if ns.Print then ns.Print(t) end end
local function Plain(v)
    if issecretvalue and v ~= nil and issecretvalue(v) then return nil end
    return v
end
local function Fight() return InCombatLockdown and InCombatLockdown() and true or false end
local function Guarded(f) local ok, p = pcall(f.IsProtected, f); return ok and p and true or false end
local function Locked(f) return Fight() and Guarded(f) end
local function Loaded(name)
    local f = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(f) ~= "function" then return false end
    local ok, v = pcall(f, name)
    return ok and v and true or false
end
-- another addon that moves the game's windows (its name), or nil – known for good once logged in
local other   -- (nil: not looked yet; false: none)
function G.Other()
    if other ~= nil then return other or nil end
    local found = false
    for _, n in ipairs(OTHERS) do if Loaded(n) then found = n break end end
    if IsLoggedIn and IsLoggedIn() then other = found end
    return found or nil
end
function G.Recheck() other = nil end   -- (tests)
function G.On() local d = db(); return d ~= nil and d.moveWindows == true and not G.Other() end
local function Spots() local d = db(); d.winPos = type(d.winPos) == "table" and d.winPos or {}; return d.winPos end
local function Saved(f)
    local d, name = db(), taken[f]
    local p = d and type(d.winPos) == "table" and name and d.winPos[name]
    if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" then return p end
    return nil
end

-- ---------------------------------------------------------------- where the game has it
local function Points(f)
    local t, n = {}, 0
    local ok, count = pcall(f.GetNumPoints, f)
    for i = 1, (ok and tonumber(count) or 0) do
        local a = { pcall(f.GetPoint, f, i) }
        if not a[1] or not Plain(a[2]) then return nil end
        for j = 2, 6 do if a[j] ~= nil and Plain(a[j]) == nil then return nil end end   -- (a hidden value: don't know)
        t[a[2]] = { a[2], a[3], a[4], a[5], a[6], n = 5 }
        n = n + 1
    end
    return t, n
end
local function Count(t) local c = 0 for _ in pairs(t or {}) do c = c + 1 end return c end
-- one anchor only: a window sized by two (its size from them) is left to the game
local function OneAnchor(f) return Count(home[f]) <= 1 end

-- inside the screen (a smaller resolution since)
local function Fit(f, l, t)
    local ok, w, h = pcall(f.GetSize, f)
    w, h = ok and Plain(w) or 0, ok and Plain(h) or 0
    local fs, us = Plain(f:GetEffectiveScale()), Plain(UIParent:GetEffectiveScale())
    local k = (fs and us and us > 0) and fs / us or 1
    local W, H = UIParent:GetWidth() / k, UIParent:GetHeight() / k
    l = math.max(0, math.min(l, W - (w or 0)))
    t = math.min(H, math.max(t, h or 0))
    return l, t
end
local function Put(f)
    local p = Saved(f)
    if not p or not OneAnchor(f) then return end
    if Locked(f) then waiting = true return end
    local l, t = Fit(f, p[1], p[2])
    placing = true
    pcall(f.ClearAllPoints, f)
    pcall(f.SetPoint, f, "TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
    placing = false
end
-- the game's place again (as it last put it)
local function Back(f)
    local h = home[f]
    if not h or not next(h) then return end
    if Locked(f) then backAfter[f] = true; waiting = true return end
    backAfter[f] = nil
    placing = true
    pcall(f.ClearAllPoints, f)
    for _, a in pairs(h) do pcall(f.SetPoint, f, unpack(a, 1, a.n)) end
    placing = false
end

-- ---------------------------------------------------------------- the hooks
-- the game anchors it: noted as its place – and, moved by you, it's put back where you left it
local function Cleared(f)
    if placing then return end
    home[f] = {}
end
local function Placed(f, point, ...)
    if placing then return end
    point = Plain(point)
    if type(point) ~= "string" then return end
    local h = home[f] or {}
    home[f] = h
    local a = { point, ... }
    a.n = select("#", ...) + 1
    h[point] = a
    if G.On() and Saved(f) then
        if OneAnchor(f) then Put(f) else Back(f) end   -- (sized by two anchors now: the game's, whole)
    end
end
local function DragStart(f)
    if not G.On() or dragging[f] then return end
    if Locked(f) then
        if not warned then warned = true; Say("Move the game's windows: that one can't move in a fight (the game won't let it).") end
        return
    end
    if not OneAnchor(f) then return end
    dragging[f] = true
    pcall(f.SetMovable, f, true)
    pcall(f.StartMoving, f)
end
local function DragStop(f)
    if not dragging[f] then return end
    dragging[f] = nil
    pcall(f.StopMovingOrSizing, f)
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end   -- (kept by WatchX, not the game's layout file)
    local l, t = Plain(f:GetLeft()), Plain(f:GetTop())
    if not (l and t) then return end
    Spots()[taken[f]] = { math.floor(l + 0.5), math.floor(t + 0.5) }
    Put(f)
    if not db().winTipSeen then
        db().winTipSeen = true
        Say("Moved – it stays there. Shift-right-click it: back where the game had it · /wx snapback: all of them.")
    end
end
local function MouseUp(f, button)
    if button == "RightButton" and IsShiftKeyDown and IsShiftKeyDown() and G.On() and Saved(f) then G.SnapBack(f) end
end

-- a window: hooked once (out of a fight for one the game guards)
local function Take(f, name)
    if taken[f] then return true end
    if type(f) ~= "table" or not f.SetPoint or not f.HookScript then return false end
    local ok, forbidden = pcall(function() return f.IsForbidden and f:IsForbidden() end)
    if not ok or forbidden then return false end
    if Locked(f) then waiting = true return false end
    taken[f] = name
    home[f] = Points(f) or {}
    pcall(f.SetMovable, f, true)
    pcall(f.RegisterForDrag, f, "LeftButton")
    pcall(f.HookScript, f, "OnDragStart", DragStart)
    pcall(f.HookScript, f, "OnDragStop", DragStop)
    pcall(f.HookScript, f, "OnMouseUp", MouseUp)
    pcall(f.HookScript, f, "OnHide", DragStop)   -- (closed while dragged)
    if hooksecurefunc then
        pcall(hooksecurefunc, f, "ClearAllPoints", Cleared)
        pcall(hooksecurefunc, f, "SetPoint", Placed)
    end
    if Saved(f) then Put(f) end
    return true
end
function G.TakeAll()
    if not G.On() then return 0 end
    local c = 0
    for _, name in ipairs(NAMES) do
        local f = _G[name]
        if f and Take(f, name) then c = c + 1 end
    end
    return c
end
function G.Taken(f) return taken[f] end   -- (tests)

-- ---------------------------------------------------------------- snap back, on and off
function G.SnapBack(f)
    local name = taken[f]
    if not name then return false end
    local d = db()
    if d and type(d.winPos) == "table" then d.winPos[name] = nil end
    Back(f)
    return true
end
function G.SnapBackAll()
    local c = 0
    local d = db()
    local was = d and type(d.winPos) == "table" and d.winPos or {}
    for _ in pairs(was) do c = c + 1 end
    if d then d.winPos = {} end
    for f, name in pairs(taken) do if was[name] then Back(f) end end
    if c == 0 then Say("Snap back: no window moved – each one is where the game puts it.")
    else Say("Snap back: " .. c .. " window" .. (c == 1 and "" or "s") .. " back where the game had " .. (c == 1 and "it" or "them") .. ".") end
    return c
end
function ns.SnapBackWindows() return G.SnapBackAll() end
function ns.SetMoveWindows(v)
    local d = db()
    if not d then return end
    d.moveWindows = v and true or false
    if v then
        local other = G.Other()
        if other then
            Say("Move the game's windows: " .. other .. " moves them already – WatchX leaves them to it.")
            return
        end
        G.TakeAll()
        for f in pairs(taken) do Put(f) end
    else
        for f in pairs(taken) do if Saved(f) then Back(f) end end   -- (where you put them is kept)
    end
end
-- /wx snapback: every window back · /wx windows [on|off]: moving them on or off
function G.Command(rest, cmd)
    rest = (rest or ""):lower()
    if cmd == "windows" or cmd == "window" then
        if rest == "on" or rest == "off" then ns.SetMoveWindows(rest == "on")
        else ns.SetMoveWindows(not (db() and db().moveWindows == true)) end
        local on = db() and db().moveWindows == true
        Say("Move the game's windows: " .. (on and "|cff40ff40on|r – drag Character, Spellbook, Talents … where you like · Shift-right-click one: back"
            or "|cffff6060off|r – each window where the game puts it"))
        return
    end
    G.SnapBackAll()
end

-- ---------------------------------------------------------------- when
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then   -- what waited for the fight's end
        if not waiting then return end
        waiting = false
        warned = false
        ns.Safe("game windows", function()
            G.TakeAll()
            local on = G.On()
            for f in pairs(taken) do
                if backAfter[f] then Back(f) elseif on and Saved(f) then Put(f) end
            end
        end)
    elseif G.On() then   -- logged in, or a window of the game's that loads later (talents, professions, the auction house …)
        if event == "PLAYER_LOGIN" then G.Recheck() end
        ns.Safe("game windows", G.TakeAll)
    end
end)
