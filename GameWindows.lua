-- WatchX – move the game's own windows. With Settings > WatchX: Move the game's windows on, the game's windows
-- (Character, Spellbook & Talents, Professions, Social, the quest giver, merchant, trainer, mail, bank …) can be
-- dragged anywhere and stay there, after a reload too – those an NPC opens (talk, merchant, quest, trainer …) share one place. Snap back puts one where the game had it: Shift-right-click
-- it, or Snap back in the settings and /wx snapback for all of them.
--
-- Nothing of the game's is replaced, set or called: a window gets SetMovable and its drag (its scripts hooked, not
-- set), and its SetPoint is hooked (hooksecurefunc). The game puts a
-- window in its place each time one opens or closes; right after, the hook puts it back where you left it. No field
-- is written into the game's frames (weak tables here instead), so the window code stays clean. A window the game
-- guards (one with spell buttons) can't be moved in a fight: it waits for the fight's end. Off at the start; off
-- again, the windows are in the game's places at once (where you put them is kept for next time). Another addon
-- that moves every window (BlizzMove, MoveAny): WatchX leaves them all to it. ClassicUI Forever places only its few
-- (Character, Social, the map, the NPC windows …): those are left to it, the rest WatchX's – all of them WatchX's when
-- it leaves the game's windows to others (its own setting, read). Two never move the same window.
--
-- Where to take hold: the window itself, and a strip of WatchX's own over its title bar (left of the close button,
-- right of the portrait) – Forever's windows are often filled to the edge by what's in them (talents, the map), so
-- the window never hears the mouse; ClassicUI Forever takes hold the same way. The map: not while it's full screen.
local _, ns = ...
local G = {}
ns.GameWin = G

-- the game's windows by name (one this client hasn't got is passed over; those that load later are taken then) –
-- and any other window of the game's opened the usual way (ShowUIPanel), but those below and full-screen ones.
-- Forever's own: Legacy (LegacySystemFrame), Talents & Spellbook (PlayerSpellsFrame), the quest log (on the map).
local NAMES = {
    "LegacySystemFrame", "WorldMapFrame",
    "CharacterFrame", "PlayerSpellsFrame", "SpellBookFrame", "PlayerTalentFrame", "TalentFrame", "ClassTalentFrame",
    "ProfessionsBookFrame", "ProfessionsFrame", "TradeSkillFrame", "CraftFrame", "FriendsFrame", "CommunitiesFrame",
    "GuildFrame", "LFGParentFrame", "PVEFrame", "PVPFrame", "HonorFrame", "QuestLogFrame", "QuestFrame", "GossipFrame",
    "MerchantFrame", "ClassTrainerFrame", "MailFrame", "OpenMailFrame", "BankFrame", "GuildBankFrame", "AuctionHouseFrame",
    "AuctionFrame", "TaxiFrame", "InspectFrame", "DressUpFrame", "TradeFrame", "MacroFrame", "ItemTextFrame", "TabardFrame",
    "PetStableFrame", "GuildRegistrarFrame", "PetitionFrame", "TimeManagerFrame", "AchievementFrame", "CollectionsJournal",
    "EncounterJournal", "ItemSocketingFrame", "AddonList",
}
G.NAMES = NAMES
local NOT = { GameMenuFrame = true, SettingsPanel = true, InterfaceOptionsFrame = true, VideoOptionsFrame = true,
    KeyBindingFrame = true, CinematicFrame = true, MovieFrame = true, BarberShopFrame = true, StaticPopup1 = true }
local GRIP_H, GRIP_LEFT, GRIP_RIGHT, GRIP_LIFT = 24, 60, 90, 20   -- the title bar strip: high, kept off each side, above
local OTHERS = { "BlizzMove", "MoveAny", "BlizzMoveAll" }   -- (they move every window: all left to them)
-- ClassicUI Forever places only these itself (its window list): the rest stay WatchX's
local CUI = "ClassicUIForever"
local CUI_WINDOWS = { CharacterFrame = true, ProfessionsFrame = true, ProfessionsBookFrame = true, WorldMapFrame = true,
    FriendsFrame = true, LFGParentFrame = true, QuestFrame = true, GossipFrame = true, MerchantFrame = true,
    ClassTrainerFrame = true }

local weak = { __mode = "k" }
local taken = setmetatable({}, weak)     -- window -> its name (hooked)
local home = setmetatable({}, weak)      -- window -> the game's anchors: point -> { SetPoint's arguments }
local dragging = setmetatable({}, weak) -- window -> where it was when the mouse went down: { left, top, its anchors }
local backAfter = setmetatable({}, weak) -- window -> to the game's place when the fight is over
local grips = setmetatable({}, weak)     -- window -> its title bar strip
local BackShown                          -- (below: the strip's back button shown or not)
local Lay                                -- (below: the strip's place)
local placing = false                    -- (our own SetPoint: not the game's)
local waiting = false                    -- something to do when the fight is over
local warned = false

local function db() return ns.db end
local function Say(t) if ns.Print then ns.Print(t) end end
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Fight() return InCombatLockdown and InCombatLockdown() and true or false end
local function Guarded(f) local ok, p = pcall(f.IsProtected, f); return ok and p and true or false end
local function Locked(f) return Fight() and Guarded(f) end
local function Loaded(name)
    local f = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
    if type(f) ~= "function" then return false end
    local ok, v = pcall(f, name)
    return ok and v and true or false
end
-- another addon that moves every window of the game's (its name), or nil – known for good once logged in
local other   -- (nil: not looked yet; false: none)
local cui     -- ClassicUI Forever loaded (nil: not looked yet)
function G.Other()
    if other ~= nil then return other or nil end
    local found = false
    for _, n in ipairs(OTHERS) do if Loaded(n) then found = n break end end
    if IsLoggedIn and IsLoggedIn() then other = found end
    return found or nil
end
local function Cui()
    if cui ~= nil then return cui end
    local v = Loaded(CUI)
    if IsLoggedIn and IsLoggedIn() then cui = v end
    return v
end
-- its own settings (read, never written): it leaves the game's windows to others · bags hung over its bar
local function CuiSaid(key) local d = rawget(_G, "ForeverClassicUIDB"); return type(d) == "table" and d[key] == true end
-- the window left to another addon (its name), or nil: one that moves them all – or ClassicUI Forever for the few it
-- places itself (not when it leaves the game's windows to others: then they're WatchX's too)
function G.LeftTo(name)
    local o = G.Other()
    if o then return o end
    if type(name) == "string" and CUI_WINDOWS[name] and Cui() and not CuiSaid("leaveGameWindows") then return CUI end
    return nil
end
-- the bags left to another addon (its name), or nil: one that moves them all – or ClassicUI Forever with its bars on
-- and the bags set over them (otherwise it leaves a bag WatchX has moved where it is)
function G.BagsLeftTo()
    local o = G.Other()
    if o then return o end
    if Cui() and Loaded(CUI .. "_ActionBars") and CuiSaid("bagsAboveRow") then return CUI end
    return nil
end
-- ClassicUI Forever loaded with its settings: the game wears its classic look (WatchX's own look follows: silver)
function G.Classic() return Cui() and type(rawget(_G, "ForeverClassicUIDB")) == "table" end
function G.Recheck() other, cui = nil, nil end   -- (tests)
function G.On() local d = db(); return d ~= nil and d.moveWindows == true and not G.Other() end
-- this window: WatchX's to move now (on, and not left to another addon)
local function Ours(f) return G.On() and not G.LeftTo(taken[f]) end
local function Spots() local d = db(); d.winPos = type(d.winPos) == "table" and d.winPos or {}; return d.winPos end
-- the windows an NPC opens share one place: talk to the smith (where you put it), Browse – the merchant opens there
-- too, not on the other side; the quest giver, trainer, flight master, stable, bank … the same
local NPC = { GossipFrame = true, MerchantFrame = true, QuestFrame = true, ClassTrainerFrame = true, TaxiFrame = true,
    PetStableFrame = true, TabardFrame = true, GuildRegistrarFrame = true, PetitionFrame = true, BankFrame = true }
G.NPC = NPC
local function Key(name) return NPC[name] and "~npc" or name end
G.Key = Key
local function Saved(f)
    local d, name = db(), taken[f]
    local w = d and type(d.winPos) == "table" and d.winPos
    local p = w and name and (w[Key(name)] or (NPC[name] and w.GossipFrame))   -- (before: the talk window's place, for all)
    if type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" then return p end
    return nil
end

-- the map full screen: left where the game has it
local function Full(f)
    if f ~= _G.WorldMapFrame or type(f.IsMaximized) ~= "function" then return false end
    local ok, v = pcall(f.IsMaximized, f)
    return ok and Plain(v) == true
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

-- the window's size and the screen's, in the window's own units
local function Sizes(f)
    local ok, w, h = pcall(f.GetSize, f)
    w, h = ok and Plain(w) or 0, ok and Plain(h) or 0
    local fs, us = Plain(f:GetEffectiveScale()), Plain(UIParent:GetEffectiveScale())
    local k = (fs and us and us > 0) and fs / us or 1
    return w or 0, h or 0, UIParent:GetWidth() / k, UIParent:GetHeight() / k
end
G.Sizes = Sizes
-- inside the screen (a smaller resolution since)
local function Fit(f, l, t)
    local w, h, W, H = Sizes(f)
    l = math.max(0, math.min(l, W - w))
    t = math.min(H, math.max(t, h))
    return l, t
end
-- kept with the screen's size: on another size (the same settings on a laptop, another UI scale) a window moves by
-- its nearest part of the screen, like WatchX's own frames (in thirds each way: by an edge, a corner or the middle).
-- One kept before the screen's size was: this screen's, from now on.
local function Shift(f, p)
    local w, h, W, H = Sizes(f)
    if not (tonumber(p[3]) and tonumber(p[4])) then p[3], p[4] = W, H end
    local l, t, W0, H0 = p[1], p[2], p[3], p[4]
    local cx, cy = l + w / 2, t - h / 2
    l = l + (cx > W0 * 2 / 3 and W - W0 or cx >= W0 / 3 and (W - W0) / 2 or 0)
    t = t + (cy > H0 * 2 / 3 and H - H0 or cy >= H0 / 3 and (H - H0) / 2 or 0)
    return l, t
end
local function Put(f)
    local p = Saved(f)
    if not p or not OneAnchor(f) or Full(f) then return end
    if Locked(f) then waiting = true return end
    local l, t = Fit(f, Shift(f, p))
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
    if Ours(f) and Saved(f) and not Full(f) and not dragging[f] then   -- (held by the mouse now: left to it)
        if OneAnchor(f) then Put(f) else Back(f) end   -- (sized by two anchors now: the game's, whole)
    end
    if grips[f] then
        grips[f]:SetShown(Ours(f) and not Full(f))   -- (the map: full screen now, or not)
        if grips[f]:IsShown() and C_Timer then   -- (laid out anew: its title bar may sit elsewhere now)
            C_Timer.After(0.05, function() if grips[f] and grips[f]:IsShown() then pcall(Lay, f, grips[f]) end end)
        end
    end
end
local function DragStart(f)
    if not Ours(f) or dragging[f] then return end
    if Locked(f) then
        if not warned then warned = true; Say("That window can't move in a fight. The game won't let it.") end
        return
    end
    if not OneAnchor(f) or Full(f) then return end
    dragging[f] = { Plain(f:GetLeft()), Plain(f:GetTop()), (Points(f)) }
    pcall(f.SetMovable, f, true)
    pcall(f.StartMoving, f)
end
local function DragStop(f)
    local from = dragging[f]
    if not from then return end
    dragging[f] = nil
    pcall(f.StopMovingOrSizing, f)
    if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end   -- (kept by WatchX, not the game's layout file)
    local l, t = Plain(f:GetLeft()), Plain(f:GetTop())
    if not (l and t) then return end
    if from[1] and from[2] and math.abs(l - from[1]) < 2 and math.abs(t - from[2]) < 2 then   -- a click, not a move
        local was = from[3]
        if type(was) == "table" and next(was) and not Locked(f) then   -- (as it was, to the pixel: worked out anew for the screen it could jump)
            placing = true
            pcall(f.ClearAllPoints, f)
            for _, a in pairs(was) do pcall(f.SetPoint, f, unpack(a, 1, a.n)) end
            placing = false
        elseif Saved(f) then Put(f) else Back(f) end
        return
    end
    local _, _, W, H = Sizes(f)
    Spots()[Key(taken[f])] = { math.floor(l + 0.5), math.floor(t + 0.5), W, H }
    if NPC[taken[f]] then for n in pairs(NPC) do Spots()[n] = nil end end   -- (theirs one by one before: the shared one now)
    Put(f)
    for w in pairs(grips) do BackShown(w) end   -- (an NPC one: theirs all)
    if not db().winTipSeen then
        db().winTipSeen = true
        Say("Moved, and it stays there. To put it back where the game had it, click the arrow on its title bar or Shift-right-click it.")
        Say("Type /wx snapback to put every window back.")
    end
end
-- it moves as the mouse goes down (not after the game's few pixels of drag: it would trail the mouse)
local function MouseDown(f, button) if button == "LeftButton" then DragStart(f) end end
local function MouseUp(f, button)
    if button == "LeftButton" then DragStop(f) return end
    if button == "RightButton" and IsShiftKeyDown and IsShiftKeyDown() and Ours(f) and Saved(f) then G.SnapBack(f); BackShown(f) end
end

-- the back button at the strip's right end: shown on a window you've moved – a click, back where the game has it
function BackShown(f)
    local g = grips[f]
    if g and g.back then g.back:SetShown(Ours(f) and Saved(f) ~= nil and not Full(f)) end
end
G.BackShown = BackShown
-- the strip's place: over the top of the window – or, where its title bar sits lower (empty space above it: the map),
-- on that bar, beside its close button, in the widest stretch free of what takes the mouse there (a button stays a
-- button)
local function CloseOf(f)
    local c = rawget(f, "CloseButton")
    local b = rawget(f, "BorderFrame")
    if type(c) ~= "table" and type(b) == "table" then c = rawget(b, "CloseButton") end
    local n = Plain(f:GetName())
    if type(c) ~= "table" and type(n) == "string" then c = rawget(_G, n .. "CloseButton") end
    return type(c) == "table" and c.GetTop and c or nil
end
function Lay(f, g)
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", f, "TOPLEFT", GRIP_LEFT, 0)
    g:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -GRIP_RIGHT, -GRIP_H)
    local c = CloseOf(f)
    if not c or not Plain(c:IsShown()) then return end
    local ft, fl = Plain(f:GetTop()), Plain(f:GetLeft())
    local ct, cb, cl = Plain(c:GetTop()), Plain(c:GetBottom()), Plain(c:GetLeft())
    if not (ft and fl and ct and cb and cl) then return end
    local fs, cs = Plain(f:GetEffectiveScale()), Plain(c:GetEffectiveScale())
    if not (fs and cs) or math.abs(fs - cs) > 0.01 then return end
    if ft - ct < GRIP_H / 2 then return end   -- (its title bar at its top: over that, as ever)
    local mid = (ct + cb) / 2
    local top, bottom = math.max(ct, mid + GRIP_H / 2), math.min(cb, mid - GRIP_H / 2)
    local x0, x1 = fl + GRIP_LEFT, cl - 4
    local blocks, seen = {}, 0
    local function Walk(fr, depth)
        for _, ch in ipairs({ fr:GetChildren() }) do
            seen = seen + 1
            if seen > 400 then return end
            if ch ~= g and Plain(ch:IsShown()) then
                if Plain(ch:IsMouseEnabled()) then
                    local l, r, t, b = Plain(ch:GetLeft()), Plain(ch:GetRight()), Plain(ch:GetTop()), Plain(ch:GetBottom())
                    if l and r and t and b and math.min(t, top) - math.max(b, bottom) > (top - bottom) / 2 and r > x0 and l < x1 then
                        blocks[#blocks + 1] = { l, r }
                    end
                end
                if depth < 4 then Walk(ch, depth + 1) end
            end
        end
    end
    Walk(f, 1)
    table.sort(blocks, function(a, b) return a[1] < b[1] end)
    local bestL, bestR, at = x0, x0, x0
    for _, bl in ipairs(blocks) do
        if bl[1] - at > bestR - bestL then bestL, bestR = at, bl[1] end
        at = math.max(at, bl[2])
    end
    if x1 - at > bestR - bestL then bestL, bestR = at, x1 end
    if bestR - bestL < 40 then return end
    g:ClearAllPoints()
    g:SetPoint("TOPLEFT", f, "TOPLEFT", bestL - fl, top - ft)
    g:SetPoint("BOTTOMRIGHT", f, "TOPLEFT", bestR - fl, bottom - ft)
end
G.Lay = Lay
-- the strip over its title bar (shown while on; not on the full-screen map)
local function Grip(f)
    local g = grips[f]
    if not g then
        local w = Plain(f:GetWidth())
        if w and w > 0 and w < GRIP_LEFT + GRIP_RIGHT + 40 then return end   -- (too narrow for one)
        local ok, made = pcall(CreateFrame, "Frame", nil, f)
        if not ok or not made then return end
        g = made
        grips[f] = g
        g:EnableMouse(true)
        g:RegisterForDrag("LeftButton")
        g:SetScript("OnMouseDown", function(_, button) MouseDown(f, button) end)
        g:SetScript("OnMouseUp", function(_, button) MouseUp(f, button) end)
        g:SetScript("OnDragStart", function() DragStart(f) end)   -- (held already: nothing)
        g:SetScript("OnDragStop", function() DragStop(f) end)
        g:SetScript("OnHide", function() DragStop(f) end)
        local okB, b = pcall(CreateFrame, "Button", nil, g)
        if okB and b then
            b:SetSize(18, 18)
            b:SetPoint("RIGHT", g, "RIGHT", -2, 0)
            -- (WatchX's own on the game's title bar: the look's round arrow, lit under the mouse)
            local C = ns.C
            b.icon = ns.Icon(b, "refresh", 13, C.muted)
            b.icon:SetPoint("CENTER")
            ns.RoundBox(b, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.1)
            b:SetScript("OnClick", function() G.SnapBack(f); BackShown(f) end)
            b:SetScript("OnEnter", function(self)
                self.icon:SetVertexColor(C.text[1], C.text[2], C.text[3])
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText("Back where the game has it")
                GameTooltip:AddLine("You moved this window – a click puts it back (Shift-right-click it does too).", 1, 1, 1, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function(self)
                self.icon:SetVertexColor(C.muted[1], C.muted[2], C.muted[3])
                GameTooltip_Hide()
            end)
            b:Hide()
            g.back = b
        end
    end
    local lv = Plain(f:GetFrameLevel())
    if lv then pcall(g.SetFrameLevel, g, math.min(9000, lv + GRIP_LIFT)) end   -- (above what fills the window)
    pcall(Lay, f, g)
    if C_Timer then C_Timer.After(0.05, function() if g:IsShown() then pcall(Lay, f, g) end end) end   -- (laid out by then)
    g:SetShown(Ours(f) and not Full(f))
    BackShown(f)
end
G.Grip = function(f) return grips[f] end   -- (tests)

-- a window: hooked once (out of a fight for one the game guards)
local function Take(f, name)
    if taken[f] then return true end
    if G.LeftTo(name) then return false end   -- (another addon places this one: left to it)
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
    pcall(f.HookScript, f, "OnMouseDown", MouseDown)
    pcall(f.HookScript, f, "OnMouseUp", MouseUp)
    pcall(f.HookScript, f, "OnHide", DragStop)   -- (closed while dragged)
    pcall(f.HookScript, f, "OnShow", Grip)       -- (its strip above what's in it, as it opens)
    if hooksecurefunc then
        pcall(hooksecurefunc, f, "ClearAllPoints", Cleared)
        pcall(hooksecurefunc, f, "SetPoint", Placed)
    end
    Grip(f)
    if Saved(f) then Put(f) end
    return true
end
-- one of the game's: its name set by the game's own code, not an addon's
local function Games(name)
    if type(name) ~= "string" or Plain(name) == nil then return false end
    return not issecurevariable or issecurevariable(name) == true
end
local function FullArea(f, name)
    local ok, area = pcall(f.GetAttribute, f, "UIPanelLayout-area")
    area = ok and Plain(area) or nil
    if area == nil and type(UIPanelWindows) == "table" and type(UIPanelWindows[name]) == "table" then area = UIPanelWindows[name].area end
    return area == "full"
end
-- a window of the game's opened the usual way: taken too (Legacy and those this list hasn't got)
function G.Opened(f)
    if not G.On() or type(f) ~= "table" or taken[f] or not f.GetName then return end
    local ok, name = pcall(f.GetName, f)
    if not ok or NOT[name or ""] or not Games(name) or _G[name] ~= f or FullArea(f, name) then return end
    Take(f, name)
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
    if d and type(d.winPos) == "table" then
        d.winPos[Key(name)] = nil
        if NPC[name] then for n in pairs(NPC) do d.winPos[n] = nil end end
    end
    Back(f)
    for w in pairs(grips) do BackShown(w) end
    return true
end
function G.SnapBackAll()
    local c = 0
    local d = db()
    local was = d and type(d.winPos) == "table" and d.winPos or {}
    for _ in pairs(was) do c = c + 1 end
    if d then d.winPos = {} end
    for f, name in pairs(taken) do if was[name] or was[Key(name)] or (NPC[name] and was.GossipFrame) then Back(f) end end
    for w in pairs(grips) do BackShown(w) end
    if c == 0 then Say("You've moved no window, so each one is where the game puts it.")
    else Say(c .. " window" .. (c == 1 and " is" or "s are") .. " back where the game had " .. (c == 1 and "it" or "them") .. ".") end
    return c
end
function ns.SnapBackWindows() return G.SnapBackAll() end
function ns.SetMoveWindows(v)
    local d = db()
    if not d then return end
    d.moveWindows = v and true or false
    if v then
        if G.Other() then
            Say("Another addon moves the game's windows already, so WatchX leaves them to it.")
            return
        end
        G.TakeAll()
        for f in pairs(taken) do if Ours(f) then Put(f) end end
        if G.LeftTo("CharacterFrame") then
            Say("Moving the game's windows is on. Another addon places Character, Professions, Social, Looking for Group, "
                .. "the map and the NPC windows already, so WatchX leaves those to it and moves the rest.")
        end
    else
        for f in pairs(taken) do if Saved(f) then Back(f) end end   -- (where you put them is kept)
    end
    for f, g in pairs(grips) do g:SetShown(Ours(f) and not Full(f)); BackShown(f) end
end
-- /wx windows here: the window under the mouse – taken or not, and why it won't move
local function Label(f)
    if type(f) ~= "table" then return "?" end
    local ok, name = pcall(f.GetName, f)
    if ok and type(name) == "string" and Plain(name) then return name end
    local ok2, key = pcall(function() return f.GetParentKey and f:GetParentKey() end)
    if ok2 and type(key) == "string" and Plain(key) then return "." .. key end
    return "(" .. tostring(f.GetObjectType and f:GetObjectType() or "?") .. ")"
end
function G.Here()
    local foci = GetMouseFoci and GetMouseFoci()
    local f = (type(foci) == "table" and foci[1]) or (GetMouseFocus and GetMouseFocus())
    if type(f) ~= "table" or f == WorldFrame or f == UIParent then
        Say("Type /wx windows here, hold the mouse over the window and then press Enter.")
        return
    end
    local win, top, p = nil, nil, f
    for _ = 1, 25 do
        if type(p) ~= "table" or p == UIParent then break end
        for w, g in pairs(grips) do if g == p then win = win or w end end
        if taken[p] then win = win or p end
        top = p
        p = p.GetParent and p:GetParent()
    end
    local w = win or top
    Say("The mouse is on " .. Label(f) .. ", in " .. Label(w) .. "."
        .. (G.On() and "" or G.Other() and " Another addon moves the game's windows, so WatchX leaves them to it."
            or " |cffff6060Moving windows is off now. Type /wx windows to turn it on.|r"))
    if not win then
        local n = Label(w)
        Say("  WatchX doesn't move this one. " .. (G.LeftTo(n) and "Another addon places it, so WatchX leaves it to that."
            or "It isn't one WatchX knows yet."))
        return
    end
    local why = {}
    if Full(win) then why[#why + 1] = "It's full screen." end
    if not OneAnchor(win) then why[#why + 1] = "It's sized by two anchors, so WatchX leaves it to the game." end
    if Guarded(win) then why[#why + 1] = "It's protected, so it can't move in a fight." end
    local g = grips[win]
    Say("  WatchX moves this one, and it's " .. (Saved(win) and "moved" or "where the game puts it") .. ". Its title strip is "
        .. (g and (g:IsShown() and "shown" or "hidden") or "missing, as the window is too narrow") .. "." .. (#why > 0 and (" " .. table.concat(why, " ")) or ""))
end
-- /wx windows dump: where the map (or the window under the mouse) and its parts are – its frames two deep, each
-- one's edges, shown, mouse, its first picture – written into the saved settings (to see where its title bar is)
function G.Dump()
    local d = db()
    if not d then return end
    local foci = GetMouseFoci and GetMouseFoci()
    local f = (type(foci) == "table" and foci[1]) or (GetMouseFocus and GetMouseFocus())
    local win
    local p = f
    for _ = 1, 25 do
        if type(p) ~= "table" or p == UIParent then break end
        if taken[p] then win = p end
        p = p.GetParent and p:GetParent()
    end
    win = win or _G.WorldMapFrame
    if type(win) ~= "table" then Say("Open the window, hold the mouse over it and type /wx windows dump.") return end
    local out = {}
    local function N(v) v = Plain(v) return v and math.floor(v + 0.5) or "?" end
    local function Line(fr, path)
        local okE, l, r, t, b = pcall(function() return fr:GetLeft(), fr:GetRight(), fr:GetTop(), fr:GetBottom() end)
        local pic = ""
        if fr.GetRegions then
            for _, rg in ipairs({ fr:GetRegions() }) do
                if rg.GetObjectType and rg:GetObjectType() == "Texture" then
                    local a = Plain(rg:GetAtlas()); local file = Plain(rg:GetTexture())
                    pic = " | " .. tostring(a and a ~= "" and a or file)
                    break
                end
            end
        end
        out[#out + 1] = ("%s | %s,%s,%s,%s | %s%s%s"):format(path, okE and N(l) or "?", okE and N(r) or "?", okE and N(t) or "?",
            okE and N(b) or "?", Plain(fr:IsShown()) and "shown" or "hidden",
            (fr.IsMouseEnabled and Plain(fr:IsMouseEnabled())) and " | mouse" or "", pic)
    end
    local function Walk(fr, path, depth)
        if #out >= 200 then return end
        Line(fr, path)
        if depth >= 2 or not fr.GetChildren then return end
        for i, c in ipairs({ fr:GetChildren() }) do Walk(c, path .. "/" .. Label(c) .. "@" .. i, depth + 1) end
    end
    Walk(win, Label(win), 0)
    if grips[win] then Line(grips[win], "WatchX strip") end
    d.winDump = out
    Say(("Recorded %d parts of %s. Type /reload to save them."):format(#out, Label(win)))
end
-- /wx snapback: every window back · /wx windows [on|off]: moving them on or off
function G.Command(rest, cmd)
    rest = (rest or ""):lower()
    if cmd == "windows" or cmd == "window" then
        if rest == "here" or rest == "why" then G.Here() return end
        if rest == "dump" then G.Dump() return end
        if rest == "on" or rest == "off" then ns.SetMoveWindows(rest == "on")
        else ns.SetMoveWindows(not (db() and db().moveWindows == true)) end
        local on = db() and db().moveWindows == true
        if on and (G.Other() or G.LeftTo("CharacterFrame")) then return end   -- (SetMoveWindows said how it is)
        Say("Moving the game's windows is " .. (on and "|cff40ff40on|r. Drag Character, Spellbook, Talents and more where you like, and Shift-right-click one to put it back."
            or "|cffff6060off|r, so each window is where the game puts it."))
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
if hooksecurefunc and type(ShowUIPanel) == "function" then
    pcall(hooksecurefunc, "ShowUIPanel", function(f) if G.On() then ns.Safe("game windows", G.Opened, f) end end)
end
