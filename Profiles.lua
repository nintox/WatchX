-- WatchX – profiles: all of the settings and bars, kept by name. Each character has its own (named after it, made the
-- first time it logs in: a copy of the settings as they were then). They're in WatchXDB with the rest, so the
-- bridge's sync takes them to your other PCs.
-- Settings, top of the window ("Profile: <name>"): use another one on this character (shared then: what you change
-- goes to all that use it), copy one into yours (the same to begin with, to change from there), a new one (a copy of
-- this one, or from scratch), delete one. Using or copying one reloads the UI: every part starts again from it.
-- Not in a profile: what WatchX gathers (Enemies, KOS, bounties, logs, the rare watch list …), your phone links, the
-- alert profiles (their own menu, on Alerts & scan), the rebuff icons' places (each character's already) and where
-- the windows are.

local ADDON, ns = ...
local P = {}
ns.Setups = P

local MAX_NAME = 20
local BIG = 300   -- a table this big is something gathered, never a setting: it stays out of a profile (and is kept)

-- account data besides Start over's list (ns.KEEP_KEYS) and the alert profiles' own (ns.PROFILE_KEYS)
local EXTRA = { "wanted", "exitAt", "exitWhy", "chatlogOn", "sellEvents", "sellBook", "sellLog", "sellBlock",
    "sellRuneAt", "charLayout", "charProfile", "procLong", "procIds", "flowWas", "plateFarWas", "blizzSwingWas",
    "instantOK", "rankKeep", "rankKnown", "farm", "mapBtnAt", "spyCards", "sendMethod", "winTipSeen", "liminalDest", "levelPick", "locked",
    "rebuffSpots", "rebuffGroupPts", "rebuffPick", "rebuffPickID", "rebuffPoint", "rebuffScale", "rebuffGap",
    "rebuffVertical", "settingsPoint", "liminalPoint", "planWinPoint", "panelPoint", "sellBookPoint", "winPos",
    "setups", "setupChar", "gameCvars", "gameSync", "gearChars",
    "mapGather", "mapGatherIcon", "mapFree", "mapSpot", "mapCols",
    "ahWeb",   -- (the bridge opens web pages: this computer's)
    "taxiKnown",   -- (each character's flight paths: found in game, not a setting)
    "rebuffKeep", "bgFlagSave" }   -- (the last two: what a /reload in a game keeps, not settings)
local account
local function Account()
    if account then return account end
    account = {}
    for k in pairs(ns.KEEP_KEYS or {}) do account[k] = true end
    for _, k in ipairs(ns.PROFILE_KEYS or {}) do account[k] = true end
    for _, k in ipairs(EXTRA) do account[k] = true end
    return account
end

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end
local function Size(v, n)
    if type(v) ~= "table" then return n + 1 end
    for _, x in pairs(v) do
        n = Size(x, n + 1)
        if n > BIG then return n end
    end
    return n
end
-- one of the settings (in a profile), not the account's
function P.InProfile(k, v)
    return type(k) == "string" and not Account()[k] and Size(v, 0) <= BIG
end

function P.Snapshot(d)
    local t = {}
    for k, v in pairs(d) do if P.InProfile(k, v) then t[k] = Copy(v) end end
    return t
end
-- the profile's settings in place of the live ones; what it hasn't: WatchX's own to begin with
function P.Apply(d, snap)
    for k, v in pairs(d) do if P.InProfile(k, v) then d[k] = nil end end
    -- (only where there's none: what's still live is the account's, or something gathered grown past a profile – an
    -- older, smaller copy kept in a profile never takes its place; an account key a profile kept from before it was
    -- one is taken when there's none)
    for k, v in pairs(snap) do
        if d[k] == nil and (P.InProfile(k, v) or (type(k) == "string" and Account()[k])) then d[k] = Copy(v) end
    end
    for k, v in pairs(ns.DEFAULTS or {}) do
        if d[k] == nil then d[k] = Copy(v) end
    end
end

-- "Name-Realm" and "Name" of this character (nil while the game hasn't told)
local function Me()
    local n = UnitName and UnitName("player")
    if n == nil or (issecretvalue and issecretvalue(n)) or n == "" or n == UNKNOWNOBJECT then return nil end
    return ns.CharKey(), n
end

local function Names(d)
    local t = {}
    for name in pairs(type(d.setups) == "table" and d.setups or {}) do t[#t + 1] = name end
    table.sort(t, function(a, b) return a:lower() < b:lower() end)
    return t
end
function P.Names() return ns.db and Names(ns.db) or {} end

local function Taken(d, name)
    for n in pairs(d.setups) do if n:lower() == name:lower() then return n end end
end
local function FreeName(d, base)
    base = tostring(base):sub(1, MAX_NAME - 3)
    if not Taken(d, base) then return base end
    local i = 2
    while Taken(d, base .. " " .. i) do i = i + 1 end
    return base .. " " .. i
end

-- At login, right after the defaults: this character's profile in place – or one of its own, the first time.
function P.Init(d)
    if type(d.setups) ~= "table" then d.setups = {} end
    if type(d.setupChar) ~= "table" then d.setupChar = {} end
    P.live, P.hold = nil, nil
    local me, name = Me()
    if not me then return end
    local want = d.setupChar[me]
    if type(want) == "string" and type(d.setups[want]) == "table" then
        P.Apply(d, d.setups[want])
    else   -- new here (or its profile was deleted): its own, as the settings are now
        want = FreeName(d, name)
        d.setups[want] = P.Snapshot(d)
        d.setupChar[me] = want
    end
    P.live = want
end

-- At logout (and before a switch): what you changed, into this character's profile.
function P.Save()
    local d = ns.db
    if not (d and P.live and type(d.setups) == "table") or P.hold then return end
    d.setups[P.live] = P.Snapshot(d)
end

-- The characters that use it: "Kim, Bob" (another realm's with its realm)
function P.Who(name)
    local d = ns.db
    local realm = "-" .. tostring((GetRealmName and GetRealmName()) or "")
    local out = {}
    for key, n in pairs(d and type(d.setupChar) == "table" and d.setupChar or {}) do
        if n == name and type(key) == "string" then
            out[#out + 1] = (key:sub(-#realm) == realm) and key:sub(1, -#realm - 1) or key
        end
    end
    table.sort(out)
    return table.concat(out, ", ")
end

-- Use another profile on this character: this one keeps what you changed; the UI reloads into the other.
function P.Use(name)
    local d, me = ns.db, Me()
    if not (d and me and type(d.setups) == "table" and d.setups[name]) or name == P.live then return false end
    P.Save()
    d.setupChar[me] = name
    ReloadUI()
    return true
end

-- Copy another profile into this character's: the same settings and bars; the UI reloads with them.
function P.CopyInto(from)
    local d = ns.db
    if not (d and P.live and type(d.setups) == "table" and d.setups[from]) or from == P.live then return false end
    d.setups[P.live] = Copy(d.setups[from])
    P.hold = true   -- (the reload's logout mustn't put the old settings back over it)
    ReloadUI()
    return true
end

-- A new profile, a copy of this one – or from scratch (fresh: WatchX's own settings and bars, the UI reloads into
-- it); this character uses it from now. Returns true, or false + why.
function P.New(name, fresh)
    local d, me = ns.db, Me()
    if not (d and me and type(d.setups) == "table") then return false, "WatchX isn't ready yet. Try again in a moment." end
    name = tostring(name or ""):gsub("|", ""):match("^%s*(.-)%s*$")
    if name == "" then return false, "Enter a name." end
    if #name > MAX_NAME then return false, "A profile name can be at most " .. MAX_NAME .. " letters." end
    local n = Taken(d, name)
    if n then return false, "There is already a profile called '" .. n .. "'." end
    local was = P.live
    P.Save()
    if fresh then   -- (this one keeps what you have: the reload's logout saves it, as now)
        local t = {}
        if ns.SeedLayout then ns.SeedLayout(t) end
        d.setups[name] = t
        d.setupChar[me] = name
        ns.Print("Made the profile |cffffd100" .. name .. "|r with WatchX's own settings and bars. The UI reloads now.")
        ReloadUI()
        return true
    end
    d.setups[name] = P.Snapshot(d)
    d.setupChar[me] = name
    P.live, P.hold = name, nil
    ns.Print("Made the profile |cffffd100" .. name .. "|r" .. (was and (" as a copy of " .. was) or "")
        .. ". This character uses it now, so change what you like.")
    P.PaintButton()
    return true
end

-- Delete one (not this character's): those that used it get their own again at their next login.
function P.Delete(name)
    local d = ns.db
    if not (d and type(d.setups) == "table" and d.setups[name]) or name == P.live then return false end
    d.setups[name] = nil
    for k, v in pairs(d.setupChar) do if v == name then d.setupChar[k] = nil end end
    ns.Print("Deleted the profile '" .. name .. "'.")
    return true
end

-- An import put new settings in: this character stays on its profile (the reload's logout keeps them in it).
function P.AfterImport()
    local d, me = ns.db, Me()
    if not (d and me and P.live) then return end
    if type(d.setups) ~= "table" then d.setups = {} end
    if type(d.setupChar) ~= "table" then d.setupChar = {} end
    d.setupChar[me] = P.live
    P.hold = nil
end

-- ---------------------------------------------------------------- the popups
StaticPopupDialogs["WATCHX_SETUP_USE"] = {
    text = "Use the profile %s on this character?\nIt's shared then: what you change goes to all that use it. The UI reloads.",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) P.Use(data) end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs["WATCHX_SETUP_COPY"] = {
    text = "Copy %s into your profile %s?\nYours becomes the same – then change what you like. The UI reloads.",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) P.CopyInto(data) end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs["WATCHX_SETUP_DEL"] = {
    text = "Delete the profile %s?%s",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) P.Delete(data) end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
local function NewAccept(self, fresh)
    local eb = ns.Kit and ns.Kit.PopupEditBox(self)
    local ok, err = P.New(eb and eb:GetText() or "", fresh)
    if not ok then ns.Print(err) return true end   -- (true: the box stays open with the name to fix)
end
-- the name box: a copy of this one (WATCHX_SETUP_NEW), or from scratch (WATCHX_SETUP_FRESH)
for which, fresh in pairs({ WATCHX_SETUP_NEW = false, WATCHX_SETUP_FRESH = true }) do
    StaticPopupDialogs[which] = {
        text = fresh and "Name of the new profile.\nIt starts from scratch: WatchX's own settings and bars. The UI reloads."
            or "Name of the new profile.\nIt starts as a copy of this one (%s):",
        button1 = OKAY, button2 = CANCEL,
        hasEditBox = true, maxLetters = MAX_NAME,
        OnShow = function(self) local eb = ns.Kit and ns.Kit.PopupEditBox(self); if eb then eb:SetText(""); eb:SetFocus() end end,
        OnAccept = function(self) return NewAccept(self, fresh) end,
        EditBoxOnEnterPressed = function(self)
            local parent = self:GetParent()
            if not NewAccept(parent, fresh) then parent:Hide() end
        end,
        EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
end

-- ---------------------------------------------------------------- the button and its menu (top of the settings)
local function Short(s) s = tostring(s or "–") return #s > 14 and (s:sub(1, 13) .. "…") or s end

function P.PaintButton(b)
    b = b or (_G.WatchXSettings and _G.WatchXSettings.prof)
    if not (b and ns.Kit) then return end
    local a = ns.C.accent
    ns.Kit.SetText(b, ("Profile: |cff%02x%02x%02x"):format(a[1] * 255, a[2] * 255, a[3] * 255) .. Short(P.live) .. "|r")
end

function P.Tip(owner)
    ns.Kit.Tip(owner, "Profile: " .. tostring(P.live or "–"),
        "This character's settings and bars. Each character has its own, and the cloud sync takes them to your other PCs.",
        "Click to copy another one into yours, use one here too, or make a new one (a copy or from scratch).",
        "|cff999999Shared by all characters, not in a profile: your lists (Enemies, KOS, bounties), the phone links and the alert profiles.|r")
end

local menu
local function Row(m, i)
    local K = ns.Kit
    local r
    r = K.MenuRow(m, 250, function(self, button)
        local name = self.profile
        if not name or name == P.live then return end
        m:Hide()
        if button == "RightButton" then
            local who = P.Who(name)
            StaticPopup_Show("WATCHX_SETUP_DEL", name, who ~= "" and ("\nUsed by " .. who .. ": each gets a profile of its own again at its next login.") or "", name)
        else
            StaticPopup_Show("WATCHX_SETUP_USE", name, nil, name)
        end
    end)
    if r.RegisterForClicks then r:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    local A = ns.C.accent
    r.sel = ns.RoundBox(r, 4, "BACKGROUND")   -- (yours: lit in the accent)
    r.sel:Fill(A[1], A[2], A[3], 0.13)
    r.sel:SetShown(false)
    local fs = r:GetFontString()
    if fs then
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", r, "LEFT", 6, 0)
        fs:SetPoint("RIGHT", r, "RIGHT", -118, 0)
    end
    r.who = r:CreateFontString(nil, "OVERLAY")
    r.who:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    r.who.wxFont = true
    r.who:SetPoint("RIGHT", r, "RIGHT", -4, 0)
    r.who:SetWidth(112)
    r.who:SetJustifyH("RIGHT")
    r.who:SetWordWrap(false)
    r.copy = K.Button(m, "Copy", 54, 18, function()
        m:Hide()
        StaticPopup_Show("WATCHX_SETUP_COPY", r.profile, P.live, r.profile)
    end)
    r.copy:SetPoint("LEFT", r, "RIGHT", 6, 0)
    r.copy:SetScript("OnEnter", function(self)
        K.Tip(self, "Copy " .. tostring(r.profile), "Your profile (" .. tostring(P.live) .. ") becomes the same as this one: "
            .. "every setting and bar. Then change what you like. The UI reloads.")
    end)
    r.copy:SetScript("OnLeave", GameTooltip_Hide)
    r:SetScript("OnEnter", function(self)
        if self.profile == P.live then
            K.Tip(self, self.profile, "This character's profile: what you change is kept in it.")
        else
            K.Tip(self, self.profile, "Used by: " .. (P.Who(self.profile) ~= "" and P.Who(self.profile) or "nobody"),
                "Click: use it on this character too (shared – what you change goes to all that use it). Right-click: delete it.")
        end
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    m.rows[i] = r
    return r
end

local function BuildMenu()
    local K = ns.Kit
    local m = CreateFrame("Frame", "WatchXSetupMenu", UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetClampedToScreen(true)
    m:EnableMouse(true)
    m:SetWidth(330)
    K.Flat(m, 1)
    -- (in the look's fonts from the start: the hint's height is read before the menu first shows)
    m.title = m:CreateFontString(nil, "OVERLAY")
    m.title:SetFontObject(ns.FontObj("GameFontNormalSmall"))
    m.title.wxFont = true
    m.title:SetPoint("TOPLEFT", m, "TOPLEFT", 10, -8)
    m.title:SetText("PROFILES")
    m.title:SetTextColor(K.ACCENT[1], K.ACCENT[2], K.ACCENT[3])
    m.hint = m:CreateFontString(nil, "OVERLAY")
    m.hint:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    m.hint.wxFont = true
    m.hint:SetPoint("TOPLEFT", m.title, "BOTTOMLEFT", 0, -3)
    m.hint:SetWidth(310)
    m.hint:SetJustifyH("LEFT")
    m.hint:SetText("All of WatchX's settings and bars. Each character has its own; they go to your other PCs with "
        .. "the cloud sync.\nCopy: make yours the same · Click one: use it here too · Right-click: delete")
    m.rows = {}
    m.new = K.Button(m, "+ New profile – a copy of this one", 310, 20, function()
        m:Hide()
        StaticPopup_Show("WATCHX_SETUP_NEW", tostring(P.live))
    end)
    m.fresh = K.Button(m, "+ New profile – from scratch", 310, 20, function()
        m:Hide()
        StaticPopup_Show("WATCHX_SETUP_FRESH")
    end)
    m.fresh:SetScript("OnEnter", function(self)
        K.Tip(self, "New profile from scratch", "WatchX's own settings, the bars where a new install puts them. "
            .. "This character uses it; the one you have now keeps what's in it. The UI reloads.")
    end)
    m.fresh:SetScript("OnLeave", GameTooltip_Hide)
    tinsert(UISpecialFrames, "WatchXSetupMenu")   -- Esc closes it
    if ns.MenuAutoClose then ns.MenuAutoClose(m) end
    m:Hide()
    return m
end

function P.ToggleMenu(anchor)
    if not (ns.db and ns.Kit) then return end
    menu = menu or BuildMenu()
    local m = menu
    if m:IsShown() and m.anchor == anchor then m:Hide() return end
    m.anchor = anchor
    local names = P.Names()
    local y = -(31 + math.ceil(tonumber(m.hint:GetStringHeight()) or 24))
    for i, name in ipairs(names) do
        local r = m.rows[i] or Row(m, i)
        r.profile = name
        r:SetText(name)
        r.sel:SetShown(name == P.live)
        r.who:SetText(P.Who(name))
        r.copy:SetShown(name ~= P.live)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
        r:Show()
        y = y - 21
    end
    for i = #names + 1, #m.rows do m.rows[i]:Hide(); m.rows[i].copy:Hide() end
    y = y - 6
    m.new:ClearAllPoints()
    m.new:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
    y = y - 22
    m.fresh:ClearAllPoints()
    m.fresh:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
    y = y - 22
    m:SetHeight(-y + 8)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    m:Show()
end
P.Menu = function() return menu end   -- (a test)
