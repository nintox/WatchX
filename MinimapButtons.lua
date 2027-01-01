-- WatchX – Minimap buttons in one: a button of its own on the minimap (WatchX's icon) that gathers the other addons'
-- minimap buttons (WatchX's own too). Click it: they open beside it, in WatchX's look, a few in a row (closed again
-- 10 s after the mouse left them); right-click:
-- the settings. All of them to begin with; one you want on the minimap again: Shift-drag it out of there (it follows
-- the mouse; on the minimap where you let go). Shift-drag one on the minimap onto the panel or this button: in it again. Ctrl-click: each of them, ticked while it's in here – a click
-- moves it, and "Gather them all".
-- A button another addon has already taken off the minimap is left to that addon.
local _, ns = ...
local M = {}
ns.MapButtons = M

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
function M.On() local d = db() return d ~= nil and d.mapGather == true end
local function Nop() end
local OWN = "LibDBIcon10_WatchXButtons"   -- (this one: never gathered)

-- ---------------------------------------------------------------- which are minimap buttons
-- an addon's minimap button: one made with the usual minimap-icon library, or named like one (…MinimapButton,
-- …_Minimap …); not the game's own, not a map pin (named with a number at the end, or a pin library's)
local NAMED = { "^LibDBIcon10_", "MinimapButton", "MinimapFrame", "MinimapIcon", "[-_]Minimap[-_]", "Minimap$" }
local PINS = { "^HandyNotes", "^TomTom", "^HereBeDragons", "^GatherMate", "^pin", "^Pin" }
local function Name(b)
    local ok, n = pcall(b.GetName, b)
    n = ok and Plain(n) or nil
    return type(n) == "string" and n or nil
end
function M.IsButton(b)
    if type(b) ~= "table" or not b.IsObjectType or not b:IsObjectType("Frame") then return false end
    local n = Name(b)
    if not n or n == OWN then return false end
    if (b.IsForbidden and b:IsForbidden()) or (b.IsProtected and b:IsProtected()) then return false end
    if issecurevariable and issecurevariable(_G, n) then return false end   -- (the game's own)
    if n:match("^LibDBIcon10_") then return true end
    if n:match("%d$") then return false end
    for _, p in ipairs(PINS) do if n:match(p) then return false end end
    for _, p in ipairs(NAMED) do if n:match(p) then return true end end
    return false
end
-- its name to show: the addon's, without the library's or "minimap button"
function M.Label(b)
    local n = Name(b) or "?"
    n = n:gsub("^LibDBIcon10_", ""):gsub("_?[Mm]ini[Mm]ap_?[Bb]utton$", ""):gsub("_?[Mm]inimap[Ii]con$", ""):gsub("_?Minimap$", "")
    return n ~= "" and n or (Name(b) or "?")
end

-- ---------------------------------------------------------------- gathered: moved by WatchX alone
M.held, M.list = {}, {}
-- a frame's own method (the one set on it – to do nothing while it's here – passed by)
local function Call(b, k, ...)
    local mt = getmetatable(b)
    local i = mt and mt.__index
    local f = type(i) == "table" and i[k] or (type(i) == "function" and i(b, k)) or nil
    if f then return f(b, ...) end
end
local BLOCK = { "ClearAllPoints", "SetPoint", "SetParent", "SetScale", "SetAlpha" }
local panel, glow
function M.Take(b)
    if M.held[b] or not M.IsButton(b) then return false end
    local p = b:GetParent()
    if p ~= Minimap and p ~= MinimapBackdrop and p ~= MinimapCluster then return false end   -- (another addon has it)
    local h = { parent = p, points = {}, scale = b:GetScale(), alpha = b:GetAlpha(), strata = b:GetFrameStrata(), level = b:GetFrameLevel(),
        fixedStrata = b.HasFixedFrameStrata and b:HasFixedFrameStrata() or false, fixedLevel = b.HasFixedFrameLevel and b:HasFixedFrameLevel() or false,
        mouseover = b.showOnMouseover,
        start = b:GetScript("OnDragStart"), stop = b:GetScript("OnDragStop"), own = {} }
    for i = 1, b:GetNumPoints() do h.points[i] = { b:GetPoint(i) } end
    for _, k in ipairs(BLOCK) do h.own[k] = rawget(b, k) or false; b[k] = Nop end
    M.held[b] = h
    M.list[#M.list + 1] = b
    Call(b, "SetParent", M.Panel())
    Call(b, "SetScale", 1)
    Call(b, "SetAlpha", 1)
    M.Lift(b)
    M.HoverMark(b)
    if b.RegisterForDrag then b:RegisterForDrag("LeftButton") end
    b:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then M.StartDrag(self) end end)
    b:SetScript("OnDragStop", function(self) if M.dragging == self then M.StopDrag(self) end end)
    if not b.watxHooked and hooksecurefunc then   -- (shown or hidden by its addon: laid out again)
        b.watxHooked = true
        pcall(hooksecurefunc, b, "Show", function() if M.held[b] then M.Layout() end end)
        pcall(hooksecurefunc, b, "Hide", function() if M.held[b] then M.Layout() end end)
    end
    return true
end
-- back on the minimap, where it was. kept: it stays there (until you put it back in)
function M.Free(b, kept)
    local h = M.held[b]
    if not h then return end
    for _, k in ipairs(BLOCK) do if h.own[k] then b[k] = h.own[k] else b[k] = nil end end
    M.held[b] = nil
    for i = #M.list, 1, -1 do if M.list[i] == b then table.remove(M.list, i) end end
    b:SetParent(h.parent)
    b:ClearAllPoints()
    for _, pt in ipairs(h.points) do b:SetPoint(unpack(pt)) end
    b:SetScale(h.scale or 1)
    b:SetAlpha(h.alpha or 1)
    if b.SetFrameStrata and h.strata then b:SetFrameStrata(h.strata) end
    if h.level and b.SetFrameLevel then b:SetFrameLevel(h.level) end
    if h.fixedStrata and b.SetFixedFrameStrata then b:SetFixedFrameStrata(true) end
    if h.fixedLevel and b.SetFixedFrameLevel then b:SetFixedFrameLevel(true) end
    b.showOnMouseover = h.mouseover
    b:SetScript("OnDragStart", h.start)
    b:SetScript("OnDragStop", h.stop)
    M.Watch(b)
    if kept then
        local d = db()
        d.mapFree = type(d.mapFree) == "table" and d.mapFree or {}
        d.mapFree[Name(b) or "?"] = true
        ns.Print("That button is back on the minimap. Shift-drag it onto WatchX's button to put it in again.")
    end
    M.Layout()
end
-- one on the minimap: Shift-drag it – it follows the mouse, the panel opens – and let go on the panel or this
-- button: in again (anywhere else: back where it was). Without Shift: its addon's own drag, as before.
function M.Watch(b)
    if b.watxWatched or not b.SetScript then return end
    b.watxWatched = true
    local start, stop = b:GetScript("OnDragStart"), b:GetScript("OnDragStop")
    if not start and b.RegisterForDrag then b:RegisterForDrag("LeftButton") end
    b:SetScript("OnDragStart", function(self, ...)
        if M.On() and IsShiftKeyDown() and not M.held[self] then M.StartDrag(self)
        elseif start then return start(self, ...) end
    end)
    b:SetScript("OnDragStop", function(self, ...)
        if M.dragging == self then M.StopDrag(self)
        elseif stop then return stop(self, ...) end
    end)
end

-- ---------------------------------------------------------------- on the minimap: where you let go of it
-- the way from the minimap's middle to the mouse (in degrees, as the minimap-icon library keeps it)
function M.CursorAngle()
    if not (Minimap and Minimap.GetCenter) then return nil end
    local mx, my = Minimap:GetCenter()
    if not (mx and my) then return nil end
    local px, py = GetCursorPosition()
    local s = Minimap:GetEffectiveScale() or 1
    if s <= 0 then s = 1 end
    local atan2 = math.atan2 or math.atan
    return math.deg(atan2((py or 0) / s - my, (px or 0) / s - mx)) % 360
end
-- round the minimap's edge to that side: the library's own way for its buttons (kept by their addon); another one
-- as far out as it was (kept by WatchX, set again at login)
function M.PutAt(b, a)
    if not a then return end
    local I = LibStub and LibStub("LibDBIcon-1.0", true)
    local n = Name(b) or "?"
    if n:match("^LibDBIcon10_") and I and I.SetButtonToPosition then
        if type(b.db) == "table" then b.db.minimapPos = a else b.minimapPos = a end
        pcall(I.SetButtonToPosition, I, b, a)
        return
    end
    local r
    local mx, my = Minimap:GetCenter()
    local bx, by = b:GetCenter()
    local ms, bs = Minimap:GetEffectiveScale() or 1, b:GetEffectiveScale() or 1
    if mx and bx and ms > 0 then
        local dx, dy = bx * bs / ms - mx, by * bs / ms - my
        r = math.sqrt(dx * dx + dy * dy)
    end
    if not r or r < 10 then r = (Minimap:GetWidth() or 140) / 2 + 10 end
    local d = db()
    d.mapSpot = type(d.mapSpot) == "table" and d.mapSpot or {}
    d.mapSpot[n] = { a = a, r = r }
    M.Spot(b, a, r)
end
function M.Spot(b, a, r)
    local ms, bs = Minimap:GetEffectiveScale() or 1, b:GetEffectiveScale() or 1
    local k = bs > 0 and ms / bs or 1
    local rad = math.rad(a)
    b:ClearAllPoints()
    b:SetPoint("CENTER", Minimap, "CENTER", r * math.cos(rad) * k, r * math.sin(rad) * k)
end

-- ---------------------------------------------------------------- dragged: under the mouse, out or in
-- (moved only while one is dragged; a line under it says where it goes if you let go here)
local drag
local function Dragger()
    if drag then return drag end
    drag = CreateFrame("Frame", "WatchXMapDrag", UIParent)
    drag:SetFrameStrata("TOOLTIP")
    drag:SetSize(1, 1)
    drag:EnableMouse(false)
    drag.text = drag:CreateFontString(nil, "OVERLAY")
    drag.text:SetFontObject(ns.FontObj("GameFontNormalSmall"))
    drag.text:SetShadowOffset(1, -1)   -- (over the game: a shadow to read it by)
    drag:Hide()
    drag:SetScript("OnUpdate", function() M.Follow() end)
    return drag
end
-- let go here: in WatchX's button (on its panel, or on the button itself)
function M.Over()
    return (panel and panel:IsShown() and panel:IsMouseOver()) or (M.button and M.button:IsMouseOver()) or false
end
function M.Follow()
    local b = M.dragging
    if not b then if drag then drag:Hide() end return end
    if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then M.StopDrag(b) return end   -- (let go unseen)
    local x, y = GetCursorPosition()
    local s = b:GetEffectiveScale() or 1
    if s <= 0 then s = 1 end
    Call(b, "ClearAllPoints")
    Call(b, "SetPoint", "CENTER", UIParent, "BOTTOMLEFT", (x or 0) / s, (y or 0) / s)
    local over, inside = M.Over(), M.held[b] ~= nil
    local t = drag.text
    t:ClearAllPoints()
    t:SetPoint("TOP", b, "BOTTOM", 0, -2)
    if over then t:SetText(inside and "|cff40ff40Stays in here|r" or "|cff40ff40Into WatchX's button|r")
    else
        local A = ns.C.accent
        t:SetText(("|cff%02x%02x%02xOn the minimap, here|r"):format(A[1] * 255, A[2] * 255, A[3] * 255))
    end
end
function M.StartDrag(b)
    if M.dragging or not M.On() then return end
    if glow then glow:Hide() end
    if GameTooltip and GameTooltip.Hide then GameTooltip:Hide() end
    local es = b:GetEffectiveScale() or 1
    if not M.held[b] then   -- (on the minimap: kept as it was, to go back there)
        local f = { parent = b:GetParent(), points = {}, scale = b:GetScale(), alpha = b:GetAlpha(),
            strata = b:GetFrameStrata(), level = b:GetFrameLevel(),
            fixedStrata = b.HasFixedFrameStrata and b:HasFixedFrameStrata() or false,
            fixedLevel = b.HasFixedFrameLevel and b:HasFixedFrameLevel() or false }
        for i = 1, b:GetNumPoints() do f.points[i] = { b:GetPoint(i) } end
        b.watxFrom = f
        if f.fixedStrata then b:SetFixedFrameStrata(false) end
        if f.fixedLevel then b:SetFixedFrameLevel(false) end
        if b.fadeOut and b.fadeOut.Stop then b.fadeOut:Stop() end
    end
    M.dragging = b
    Call(b, "SetParent", UIParent)
    local us = UIParent:GetEffectiveScale() or 1
    if us > 0 and es > 0 then Call(b, "SetScale", es / us) end   -- (the same size as it was)
    Call(b, "SetAlpha", 1)
    if b.SetFrameStrata then b:SetFrameStrata("TOOLTIP") end
    local p = M.Panel()
    if not p:IsShown() then   -- (where to let go of it: shown)
        M.Layout(); M.Place(); p:Show()
    end
    Dragger():Show()
    M.Follow()
end
function M.StopDrag(b)
    if M.dragging ~= b then return end
    local over = M.Over()
    M.dragging = nil
    if drag then drag:Hide() end
    if M.held[b] then
        if over then   -- (let go on the panel: stays in)
            Call(b, "SetParent", M.Panel()); Call(b, "SetScale", 1); M.Lift(b); M.Layout()
        else
            local a = M.CursorAngle()
            M.Free(b, true)
            M.PutAt(b, a)
        end
        return
    end
    local a = not over and M.CursorAngle() or nil
    local f = b.watxFrom
    b.watxFrom = nil
    if f then   -- (where it was on the minimap, first – in here from there)
        b:SetParent(f.parent)
        b:ClearAllPoints()
        for _, pt in ipairs(f.points) do b:SetPoint(unpack(pt)) end
        b:SetScale(f.scale or 1)
        b:SetAlpha(f.alpha or 1)
        if b.SetFrameStrata and f.strata then b:SetFrameStrata(f.strata) end
        if f.level and b.SetFrameLevel then b:SetFrameLevel(f.level) end
        if f.fixedStrata and b.SetFixedFrameStrata then b:SetFixedFrameStrata(true) end
        if f.fixedLevel and b.SetFixedFrameLevel then b:SetFixedFrameLevel(true) end
    end
    if over then
        M.Gather(b)
        if panel:IsShown() then M.Place() end
    else
        M.PutAt(b, a)
        M.Layout()
    end
end
function M.Gather(b)
    local d = db()
    if type(d.mapFree) == "table" then d.mapFree[Name(b) or "?"] = nil end
    if M.Take(b) then M.Sort(); M.Layout() end
end

-- over the panel's background, not under it (there they looked grey), and not faded (an icon that fades out until
-- you point at the minimap: shown in full here)
-- (many keep a layer of their own – "fixed": the game won't move them over anything – let go of while it's here)
function M.Lift(b)
    local p = M.Panel()
    if b.HasFixedFrameStrata and b:HasFixedFrameStrata() then b:SetFixedFrameStrata(false) end
    if b.HasFixedFrameLevel and b:HasFixedFrameLevel() then b:SetFixedFrameLevel(false) end
    if b.SetFrameStrata then b:SetFrameStrata(p:GetFrameStrata()) end
    if b.SetFrameLevel then b:SetFrameLevel(p:GetFrameLevel() + 5) end
    b.showOnMouseover = false
    if b.fadeOut and b.fadeOut.Stop then b.fadeOut:Stop() end
    Call(b, "SetAlpha", 1)
end
-- the one the mouse is on: lit, so you see where you are
function M.HoverMark(b)
    if b.watxGlow or not b.HookScript then return end
    b.watxGlow = true
    b:HookScript("OnEnter", function(self)
        if not M.held[self] then return end
        if not glow then
            glow = CreateFrame("Frame", nil, M.Panel())
            glow.box = ns.RoundBox(glow, 6, "OVERLAY")   -- (a faint light and a thin accent edge round it)
            glow.box:Fill(1, 1, 1, 0.08)
            glow.box:Edge(ns.C.accent[1], ns.C.accent[2], ns.C.accent[3], 0.9)
            glow:EnableMouse(false)
        end
        glow:SetFrameStrata(M.Panel():GetFrameStrata())
        glow:SetFrameLevel(self:GetFrameLevel() + 10)
        glow:ClearAllPoints()
        glow:SetPoint("TOPLEFT", self, "TOPLEFT", 1, -1)
        glow:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -1, 1)
        glow:Show()
    end)
    b:HookScript("OnLeave", function() if glow then glow:Hide() end end)
end

-- every one not kept on the minimap: in here
function M.Found()
    local t, seen = {}, {}
    local function add(b) if b and not seen[b] and M.IsButton(b) then seen[b] = true; t[#t + 1] = b end end
    local I = LibStub and LibStub("LibDBIcon-1.0", true)
    if I and I.GetButtonList then
        for _, n in ipairs(I:GetButtonList() or {}) do add(I:GetMinimapButton(n)) end
    end
    for _, f in ipairs({ Minimap, MinimapBackdrop }) do
        if f and f.GetChildren then for _, c in ipairs({ f:GetChildren() }) do add(c) end end
    end
    for b in pairs(M.held) do add(b) end
    table.sort(t, function(a, b) return M.Label(a):lower() < M.Label(b):lower() end)
    return t
end
function M.Sort() table.sort(M.list, function(a, b) return M.Label(a):lower() < M.Label(b):lower() end) end
function M.Scan()
    if not M.On() then return end
    local free = type(db().mapFree) == "table" and db().mapFree or {}
    local n = 0
    for _, b in ipairs(M.Found()) do
        if not M.held[b] then
            if free[Name(b) or "?"] then
                M.Watch(b)
                local sp = type(db().mapSpot) == "table" and db().mapSpot[Name(b) or "?"]
                if sp and not b.watxSpot and not (Name(b) or ""):match("^LibDBIcon10_") then
                    b.watxSpot = true; M.Spot(b, sp.a, sp.r)
                end
            elseif M.Take(b) then n = n + 1 end
        end
    end
    if n > 0 then M.Sort(); M.Layout() end
    return n
end
function M.ReleaseAll()
    for i = #M.list, 1, -1 do M.Free(M.list[i]) end
end

-- ---------------------------------------------------------------- where they are: a panel beside the button
function M.Panel()
    if panel then return panel end
    panel = CreateFrame("Frame", "WatchXMapButtons", UIParent)
    panel:SetFrameStrata("DIALOG")
    panel:SetClampedToScreen(true)
    panel:EnableMouse(true)
    if ns.Kit then ns.Kit.Flat(panel, 0.92) end
    panel:SetSize(60, 60)
    panel:Hide()
    -- closes by itself 10 s after the mouse left it (and WatchX's button); a timer 4 times a second while it's
    -- open, nothing every frame
    panel:SetScript("OnShow", function(self)
        self.idle = 0
        if self.tick then self.tick:Cancel() end
        self.tick = C_Timer.NewTicker(0.25, function()
            if self:IsMouseOver() or (M.button and M.button:IsMouseOver()) or M.dragging then self.idle = 0
            else self.idle = (self.idle or 0) + 0.25 end
            if self.idle >= M.CLOSE then self:Hide() end
        end)
    end)
    panel:SetScript("OnHide", function(self) if self.tick then self.tick:Cancel(); self.tick = nil end end)
    tinsert(UISpecialFrames, "WatchXMapButtons")   -- (Esc closes it)
    return panel
end
M.CLOSE = 10   -- (seconds without the mouse on it: closed)
local STEP, PAD = 34, 8
function M.Cols() return math.max(1, math.min(12, tonumber(db() and db().mapCols) or 5)) end
function M.Layout()
    local p = M.Panel()
    local shown = {}
    for _, b in ipairs(M.list) do if b:IsShown() and b ~= M.dragging then shown[#shown + 1] = b end end
    local cols = math.min(M.Cols(), math.max(1, #shown))
    for i, b in ipairs(shown) do
        M.Lift(b)
        local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
        Call(b, "ClearAllPoints")
        Call(b, "SetPoint", "CENTER", p, "TOPLEFT", PAD + c * STEP + STEP / 2, -PAD - r * STEP - STEP / 2)
    end
    local rows = math.max(1, math.ceil(#shown / cols))
    p:SetSize(2 * PAD + cols * STEP, 2 * PAD + rows * STEP)
    if #shown == 0 and not M.dragging then p:Hide() end
end
-- beside the button, on the side with room (left of it on the right of the screen; down from it up high)
function M.Place()
    local p, b = M.Panel(), M.button
    if not b then return end
    local x, y = b:GetCenter()
    if not (x and y) then return end
    local k = b:GetEffectiveScale() / p:GetEffectiveScale()
    x, y = x * k, y * k
    local right, high = x > UIParent:GetWidth() / 2, y > UIParent:GetHeight() / 2
    local h = (b:GetHeight() or 30) * k / 2
    p:ClearAllPoints()
    p:SetPoint((high and "TOP" or "BOTTOM") .. (right and "RIGHT" or "LEFT"), UIParent, "BOTTOMLEFT",
        x + (right and -h or h), y + (high and -h or h))
end
function M.Toggle()
    if not M.On() then return end
    M.Scan()
    local p = M.Panel()
    if p:IsShown() then p:Hide() return end
    M.Layout()
    if #M.list == 0 then ns.Print("There are no minimap buttons to gather.") return end
    M.Place()
    p:Show()
end

-- right-click: each one, ticked while it's in here – a click moves it; all of them in again
function M.Menu(anchor)
    local items = {}
    local TICK, NONE = ns.PICK_TICK or "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t ", ns.PICK_NONE or "|T:14:14|t "   -- (the menus' own)
    for _, b in ipairs(M.Found()) do
        local inside = M.held[b] ~= nil
        items[#items + 1] = { (inside and TICK or NONE) .. M.Label(b), function()
            if M.held[b] then M.Free(b, true) else M.Gather(b) end
        end }
    end
    if #items == 0 then items[1] = { "|cff9d9d9dNone found|r", function() end } end
    items[#items + 1] = { "", head = true }
    items[#items + 1] = { "Gather them all", function() if db() then db().mapFree = nil end; M.Scan() end }
    for _, n in ipairs({ 4, 5, 6, 8 }) do
        items[#items + 1] = { (M.Cols() == n and TICK or NONE) .. n .. " in a row", function() db().mapCols = n ~= 5 and n or nil; M.Layout(); if panel:IsShown() then M.Place() end end }
    end
    ns.ShowMenu(anchor, "Minimap buttons  ·  ticked: in here", items)
end

-- ---------------------------------------------------------------- its own button on the minimap
function M.Button()
    if M.button then return M.button end
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    local I = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (LDB and I) then return nil end
    local d = db()
    d.mapGatherIcon = type(d.mapGatherIcon) == "table" and d.mapGatherIcon or { minimapPos = 200 }
    local obj = LDB:GetDataObjectByName("WatchXButtons") or LDB:NewDataObject("WatchXButtons", {
        type = "launcher", text = "WatchX", icon = "Interface\\AddOns\\WatchX\\Media\\logo",
        OnClick = function(self, btn)
            if IsControlKeyDown() then M.Menu(self)
            elseif btn == "RightButton" then
                if ns.ToggleSettings then ns.ToggleSettings() elseif ns.OpenSettings then ns.OpenSettings() end
            else M.Toggle() end
        end,
        OnTooltipShow = function(tt)
            tt:AddLine("WatchX")
            tt:AddLine("Your minimap buttons: " .. #M.list, 1, 1, 1)
            tt:AddLine("Click: open them · right-click: settings", 0.6, 0.6, 0.6)
            tt:AddLine("Ctrl-click: which ones are in here", 0.6, 0.6, 0.6)
            tt:AddLine("Shift-drag one out of the panel: on the minimap", 0.6, 0.6, 0.6)
            tt:AddLine("Shift-drag one on the minimap here: in again", 0.6, 0.6, 0.6)
        end,
    })
    if not I:IsRegistered("WatchXButtons") then I:Register("WatchXButtons", obj, d.mapGatherIcon) end
    M.button = I:GetMinimapButton("WatchXButtons")
    return M.button
end

-- a button another addon makes later: gathered too (listened for once; M.Scan does nothing while the switch is off)
function M.Listen()
    if M.listening then return end
    local I = LibStub and LibStub("LibDBIcon-1.0", true)
    if I and I.RegisterCallback then
        M.listening = true
        I.RegisterCallback(M, "LibDBIcon_IconCreated", function() C_Timer.After(0.1, function() ns.Safe("minimap buttons", M.Scan) end) end)
    end
end
function M.Set(v)
    local d = db()
    d.mapGather = v and true or false
    local I = LibStub and LibStub("LibDBIcon-1.0", true)
    if v then
        M.Button()
        if I and I.Show then pcall(I.Show, I, "WatchXButtons") end
        M.Scan()
        M.Listen()   -- (switched on in the middle of a session: the login's listening never began)
    else
        if panel then panel:Hide() end
        M.ReleaseAll()
        if I and I.Hide and M.button then pcall(I.Hide, I, "WatchXButtons") end
    end
end

-- ---------------------------------------------------------------- when: at login, again as addons make theirs
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function()
    if not db() or not M.On() or M.started then return end
    M.started = true
    ns.Safe("minimap buttons", M.Button)
    ns.Safe("minimap buttons", M.Scan)
    for _, s in ipairs({ 2, 6, 15 }) do C_Timer.After(s, function() ns.Safe("minimap buttons", M.Scan) end) end
    M.Listen()
end)
