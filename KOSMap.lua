-- WatchX – KOS and WANTED players on the map: where they were last seen – by you, your guild or your friends – on the
-- world map (with their name) and the minimap, in their class colour, the skull for KOS, gold for a bounty; fading as
-- it gets older, gone after an hour. A sighting moves the pin at once, the map open or not. Hover: when, by whom, where
-- they usually are.

local _, ns = ...
local K = ns.Kit
local ClassColor, ClassName, EDGE = K.ClassColor, K.ClassName, K.EDGE
local db = function() return ns.db end

local pins = {}   -- key -> { world, mini }
local shown = {}  -- the keys on the map now (tests, /wx)
-- how long a pin stays: 10, 20 or 30 minutes (10 unless picked). One in sight is seen again (and told) every
-- minute, so his pin stays as long as he's there.
function ns.MapPinMinutes()
    local m = db() and tonumber(db().kosMapMin)
    return (m == 20 or m == 30) and m or 10
end
local function On() return db() and db().kosMap ~= false end
local function Open(r) return r.wanted and ns.WantedState and ns.WantedState(r.wanted).open end
local function Tip(self)
    local r = db().enemies[self.key]
    local a = r and r.seenAt
    if not a then return end
    local cr, cg, cb = ClassColor(r.class)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(r.name or self.key, cr, cg, cb)
    local tags = {}
    if ns.IsKOS(self.key, nil, r.guild) then tags[#tags + 1] = "|cffff3030KOS|r" end
    if Open(r) then tags[#tags + 1] = "|cffffa000WANTED|r " .. (ns.WantedReward(r.wanted) or "") end
    GameTooltip:AddLine(ns.LvlPrefix(r.level) .. ClassName(r.class) .. (r.guild and ("  <" .. r.guild .. ">") or "")
        .. (#tags > 0 and ("   " .. table.concat(tags, "  ")) or ""), 1, 1, 1)
    GameTooltip:AddLine("Seen " .. ns.AgoLong(math.max(0, time() - (a.t or time()))) .. " ago"
        .. (a.by and (" by " .. (ns.IsMe(a.by) and "you" or a.by:gsub("%-", " "))) or " by you"), 1, 0.82, 0)
    GameTooltip:AddLine((a.z and (a.z .. "  ") or "") .. ("(%.1f, %.1f)"):format((a.x or 0) * 100, (a.y or 0) * 100), 0.8, 0.8, 0.8)
    local usual = ns.UsualPlaces and ns.UsualPlaces(self.key, 3) or {}
    if #usual > 0 then
        local t = {}
        for _, u in ipairs(usual) do t[#t + 1] = ns.ShortPlace(u[1]) .. " " .. u[2] .. "×" end
        GameTooltip:AddLine("Usually: " .. table.concat(t, " · "), 0.7, 0.7, 0.7, true)
    end
    if r.note then GameTooltip:AddLine("Note: " .. r.note, 1, 1, 0.6, true) end
    GameTooltip:Show()
end
local function Pin(mini)
    local f = CreateFrame("Button", nil, UIParent)
    local s = mini and 14 or 20
    f:SetSize(s, s)
    f.ring = f:CreateTexture(nil, "BACKGROUND")
    f.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    f.ring:SetPoint("CENTER")
    f.ring:SetSize(s + 4, s + 4)
    f.ring:SetVertexColor(0, 0, 0, 0.85)
    f.disc = f:CreateTexture(nil, "BORDER")
    f.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    f.disc:SetAllPoints()
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("CENTER")
    f.icon:SetSize(s - 6, s - 6)
    if not mini then
        f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        local lf = f.label:GetFont()
        if lf then f.label:SetFont(lf, 10, "OUTLINE") end
        f.label:SetPoint("TOP", f, "BOTTOM", 0, -1)
    end
    f:SetScript("OnEnter", Tip)
    f:SetScript("OnLeave", GameTooltip_Hide)
    return f
end
local function Refresh()
    local HBDP = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    wipe(shown)
    if HBDP then
        pcall(HBDP.RemoveAllWorldMapIcons, HBDP, "WatchX-seen")
        pcall(HBDP.RemoveAllMinimapIcons, HBDP, "WatchX-seen")
    end
    if not On() then if ns.PaintMapButton then ns.PaintMapButton() end return end
    -- "Every one's last spot" (the map's WatchX button): all of them on the world map, however old (a month at
    -- most), the older the fainter; the minimap keeps to the last minutes
    local all = db().kosMapAll == true
    local now, KEEP = time(), ns.MapPinMinutes() * 60
    local LIMIT = all and 30 * 86400 or KEEP
    for key, r in pairs(db().enemies) do
        local a = r.seenAt
        if a and a.m and a.x and now - (a.t or 0) < LIMIT and (ns.IsKOS(key, nil, r.guild) or Open(r)) then
            shown[#shown + 1] = key
            if HBDP then
                local p = pins[key] or { world = Pin(false), mini = Pin(true) }
                pins[key] = p
                local cr, cg, cb = ClassColor(r.class)
                local kos = ns.IsKOS(key, nil, r.guild)
                local secs = now - (a.t or now)
                local age = secs / KEEP
                for _, f in ipairs({ p.world, p.mini }) do
                    f.key = key
                    f.disc:SetVertexColor(cr, cg, cb, 1)
                    f.icon:SetTexture(kos and "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" or "Interface\\MoneyFrame\\UI-GoldIcon")
                    f:SetAlpha(secs < KEEP and (1 - 0.6 * math.min(1, age)) or 0.4)   -- (older: fainter)
                end
                p.world.label:SetText((r.name or key):gsub(" .*$", ""))
                p.world.label:SetTextColor(cr, cg, cb)
                pcall(HBDP.AddWorldMapIconMap, HBDP, "WatchX-seen", p.world, a.m, a.x, a.y, 3)
                if secs < KEEP then pcall(HBDP.AddMinimapIconMap, HBDP, "WatchX-seen", p.mini, a.m, a.x, a.y, true, true) end
            end
        end
    end
    if ns.PaintMapButton then ns.PaintMapButton() end
end
-- a button of its own on the world map (a free spot by the edge; Shift-drag it elsewhere): how many are on it, and a click for what's
-- shown – on or off, the last 10 / 20 / 30 minutes, or every one's last spot
local mapBtn
function ns.PaintMapButton()
    if not mapBtn then return end
    local on = On()
    mapBtn.icon:SetDesaturated(not on)
    mapBtn.count:SetText((on and #shown > 0) and #shown or "")
end
local function MapButton()
    if mapBtn or not WorldMapFrame then return end
    local parent = WorldMapFrame.ScrollContainer
    if type(parent) ~= "table" then parent = WorldMapFrame end   -- (the map's own area, else the whole map)
    local b = ns.StyleButton(CreateFrame("Button", "WatchXMapButton", parent))
    b:SetSize(32, 32)
    if b.SetFrameLevel and parent.GetFrameLevel then b:SetFrameLevel((parent:GetFrameLevel() or 1) + 20) end
    -- where: a free spot – the game's own and other addons' buttons sit in the corners (seen in game: on top of
    -- one, top right and then top left). Looked for each time the map opens: down the left edge, then along the
    -- bottom; the first spot no other button is on. Shift-drag it anywhere, and it stays there.
    local function Taken(x, y)
        local pl, pt = parent:GetLeft(), parent:GetTop()
        if not (pl and pt) then return false end
        local l, t = pl + x, pt + y
        local r, btm = l + 32, t - 32
        local function Any(f)
            if not (f and f.GetChildren) then return false end
            for _, c in ipairs({ f:GetChildren() }) do
                if c ~= b and c.IsShown and c:IsShown() and c.GetLeft then
                    local cl, cr, ct, cb = c:GetLeft(), c:GetRight(), c:GetTop(), c:GetBottom()
                    if cl and cr and ct and cb and (cr - cl) <= 90 and (ct - cb) <= 90
                            and cl < r and cr > l and ct > btm and cb < t then
                        return true
                    end
                end
            end
            return false
        end
        return Any(parent) or Any(WorldMapFrame) or Any(type(WorldMapFrame.BorderFrame) == "table" and WorldMapFrame.BorderFrame or nil)
    end
    local function Place()
        b:ClearAllPoints()
        local at = type(db().mapBtnAt) == "table" and db().mapBtnAt
        if at and tonumber(at[1]) and tonumber(at[2]) then b:SetPoint("TOPLEFT", parent, "TOPLEFT", at[1], at[2]) return end
        local h = parent:GetHeight() or 0
        local spots = {}
        for k = 0, 9 do spots[#spots + 1] = { 8, -8 - k * 38 } end                        -- down the left edge
        for k = 1, 8 do spots[#spots + 1] = { 8 + k * 38, -(math.max(80, h) - 44) } end   -- along the bottom
        for _, sp in ipairs(spots) do
            if not Taken(sp[1], sp[2]) then b:SetPoint("TOPLEFT", parent, "TOPLEFT", sp[1], sp[2]) return end
        end
        b:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -8)
    end
    Place()
    -- (the map laid out, the others' buttons in place: looked at again each time it opens)
    if WorldMapFrame.HookScript then
        WorldMapFrame:HookScript("OnShow", function() C_Timer.After(0.1, function() ns.Safe("map button", Place) end) end)
    end
    b:SetMovable(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self.dragging = true; self:StartMoving() end end)
    b:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        local l, t, pl, pt = self:GetLeft(), self:GetTop(), parent:GetLeft(), parent:GetTop()
        if l and t and pl and pt then
            local w, h = parent:GetWidth() or 0, parent:GetHeight() or 0
            local x = math.max(0, math.min(w - 32, l - pl))
            local y = math.min(0, math.max(-(h - 32), t - pt))
            db().mapBtnAt = { math.floor(x + 0.5), math.floor(y + 0.5) }
        end
        Place()
    end)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(22, 22)
    b.icon:SetPoint("CENTER")
    ns.SetIC(b.icon, ns.IC.skull)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("WatchX: KOS and WANTED", 1, 0.82, 0)
        local k, w = 0, 0
        for _, key in ipairs(shown) do
            local r = db().enemies[key]
            if r and ns.IsKOS(key, nil, r.guild) then k = k + 1 else w = w + 1 end
        end
        if not On() then GameTooltip:AddLine("Off", 0.6, 0.6, 0.6)
        else
            GameTooltip:AddLine(k .. " KOS · " .. w .. " WANTED on the map", 1, 1, 1)
            GameTooltip:AddLine(db().kosMapAll and "Every one's last spot – the older, the fainter"
                or ("Seen by you, your guild or friends the last " .. ns.MapPinMinutes() .. " minutes"), 0.7, 0.7, 0.7, true)
        end
        if ns.GuildMapCount then
            GameTooltip:AddLine(db().guildMap == false and "Guild on the map: off"
                or ("Guild on the map: " .. ns.GuildMapCount() .. " with WatchX"
                    .. (db().guildShare == false and " · you: hidden" or "")), 0.25, 1, 0.25)
        end
        GameTooltip:AddLine("|cffffd100Click:|r what's shown   |cffffd100Shift-drag:|r move it", 1, 1, 1)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetScript("OnClick", function(self)
        local d = db()
        local CHECK, NONE = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t ", "|T:14:14|t "
        local function Mark(on) return on and CHECK or NONE end
        local function Set(f) return function() f(); GameTooltip_Hide(); ns.RefreshSeenPins() end end
        local all, m = d.kosMapAll == true, ns.MapPinMinutes()
        ns.ShowMenu(self, "WatchX on the map", {
            { Mark(On()) .. "KOS and WANTED on the map", Set(function() d.kosMap = (not On()) and nil or false end) },
            { Mark(not all and m == 10) .. "Seen the last 10 minutes", Set(function() d.kosMapAll, d.kosMapMin = nil, nil; d.kosMap = nil end) },
            { Mark(not all and m == 20) .. "Seen the last 20 minutes", Set(function() d.kosMapAll, d.kosMapMin = nil, 20; d.kosMap = nil end) },
            { Mark(not all and m == 30) .. "Seen the last 30 minutes", Set(function() d.kosMapAll, d.kosMapMin = nil, 30; d.kosMap = nil end) },
            { Mark(all) .. "Every one's last spot", Set(function() d.kosMapAll = true; d.kosMap = nil end) },
            { Mark(d.guildMap ~= false) .. "Guild on the map", function()
                GameTooltip_Hide()
                if ns.SetGuildMap then ns.SetGuildMap(d.guildMap == false) end
            end },
            { Mark(d.guildShare ~= false) .. "Share my position", function()
                GameTooltip_Hide()
                if ns.SetGuildShare then ns.SetGuildShare(d.guildShare == false) end
            end },
        })
    end)
    mapBtn = b
    ns.PaintMapButton()
end
ns.MapButton = MapButton
function ns.SeenPins() return shown end
function ns.RefreshSeenPins() ns.Safe("map pins", Refresh) end
-- One player's last spot, from their card ("on the map »"): a pin that stands out (gold ring, a slow pulse) on the
-- world map and the minimap for 5 minutes, the game's own map pin too where it has one; the map turned to that
-- zone if it's open, or when you next open it (opening it from an addon would taint the game's windows: press M)
local focus, focusFor
local function FocusPin(mini)
    local p = Pin(mini)
    local s = mini and 18 or 26
    p:SetSize(s, s)
    p.ring:SetSize(s + 10, s + 10)
    p.ring:SetVertexColor(EDGE[1], EDGE[2], EDGE[3], 1)
    p.icon:SetSize(s - 8, s - 8)
    if p.CreateAnimationGroup then
        local ag = p:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.45); a:SetDuration(0.7)
        p:SetScript("OnShow", function() ag:Play() end)
        p:SetScript("OnHide", function() ag:Stop() end)
    end
    return p
end
function ns.ShowSeenOnMap(key)
    local r = db().enemies[key]
    local a = r and type(r.seenAt) == "table" and r.seenAt
    if not (a and a.m and a.x and a.y) then ns.Print("WatchX has no spot on the map for " .. ((r and r.name) or key) .. " yet.") return end
    focus = focus or { world = FocusPin(false), mini = FocusPin(true) }
    local kos = ns.IsKOS(key, nil, r.guild)
    local cr, cg, cb = ClassColor(r.class)
    for _, p in ipairs({ focus.world, focus.mini }) do
        p.key = key
        p.disc:SetVertexColor(cr, cg, cb, 1)
        p.icon:SetTexture(kos and "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" or "Interface\\MoneyFrame\\UI-GoldIcon")
        p:SetAlpha(1)
    end
    if focus.world.label then focus.world.label:SetText((r.name or key):gsub(" .*$", "")); focus.world.label:SetTextColor(cr, cg, cb) end
    local HBDP = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    if HBDP then
        pcall(HBDP.RemoveAllWorldMapIcons, HBDP, "WatchX-focus")
        pcall(HBDP.RemoveAllMinimapIcons, HBDP, "WatchX-focus")
        pcall(HBDP.AddWorldMapIconMap, HBDP, "WatchX-focus", focus.world, a.m, a.x, a.y, 3)
        pcall(HBDP.AddMinimapIconMap, HBDP, "WatchX-focus", focus.mini, a.m, a.x, a.y, true, true)
    end
    -- the game's own map pin, where it has one
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
        local ok, pt = pcall(UiMapPoint.CreateFromCoordinates, a.m, a.x, a.y)
        if ok and pt then pcall(C_Map.SetUserWaypoint, pt) end
    end
    local open = WorldMapFrame and WorldMapFrame:IsShown()
    if open and ns.TurnMap then ns.TurnMap(a.m) end   -- (never in a fight: after it)
    focusFor = { key = key, m = a.m, at = GetTime() }
    ns.Print((r.name or key) .. " was last seen " .. (a.z and ("in " .. ns.ShortPlace(a.z) .. " ") or "")
        .. ("at %.1f, %.1f. It's on your map"):format(a.x * 100, a.y * 100) .. (open and "." or " |cffaaaaaa(press M)|r."))
    local token = focusFor
    C_Timer.After(300, function()
        if focusFor ~= token then return end
        focusFor = nil
        if HBDP then pcall(HBDP.RemoveAllWorldMapIcons, HBDP, "WatchX-focus"); pcall(HBDP.RemoveAllMinimapIcons, HBDP, "WatchX-focus") end
    end)
end
-- the map opened (M) right after: turned to that zone
if WorldMapFrame and WorldMapFrame.HookScript then
    WorldMapFrame:HookScript("OnShow", function()
        local f = focusFor
        if f and GetTime() - f.at < 120 and ns.TurnMap then
            C_Timer.After(0, function() ns.TurnMap(f.m) end)
            f.at = 0   -- (once)
        end
    end)
end
local queued
function ns.SeenPinsChanged()
    if queued then return end
    queued = true
    C_Timer.After(0.5, function() queued = nil; ns.Safe("map pins", Refresh) end)
end
-- older ones fade and go: looked at once a minute (a timer – nothing each frame)
if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(60, function() if #shown > 0 then ns.Safe("map pins", Refresh) end end) end
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function()
    ns.Safe("map button", MapButton)
    C_Timer.After(3, ns.RefreshSeenPins)
end)
