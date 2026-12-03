-- WatchX – your guild on the map, like OpenMap: guild members who also run WatchX show where they are as dots in
-- their class colour on the world map (the zone and its continent) and the minimap; their name under the dot on the
-- world map, hover: who, level and class, the zone. One switch for both ways (Settings > Guild on the map): off, you
-- don't show on theirs and you see nobody either. "Share my position" (on to start) is yours alone: off, you're on
-- nobody's map, and you still see theirs.
--
-- Sent (an addon message to GUILD, prefix "WatchXPos"): your zone map and spot when you moved, at most every 3 s,
-- else every 30 s that you're still there. Nothing from inside a dungeon, raid or battleground – there "gone" is sent
-- once, and your dot goes from their maps. Switching it on (and logging in) asks the others once ("Q"); they answer
-- with their next send. Your own messages come back to you: a token per session tells them apart.
-- Kept: each member's last spot; one not heard from for 75 s is taken off. Members in your party or raid get no dot
-- (the game shows them). The dots are HereBeDragons pins (the same as WatchX's other map pins): nothing runs per frame.
local _, ns = ...

local G = {}
ns.GuildMap = G
local PREFIX = "WatchXPos"
local SEND_EVERY, ALIVE_EVERY, FORGET = 3, 30, 75
local MOVED = 0.0015                         -- (of the map's width: a few yards)
local TOKEN = string.format("%06x", math.random(0, 0xffffff))
local REF = "WatchX-guild"
local members = {}                           -- [sender] = { m, x, y, cls, lvl, t, pins = { world, mini } }
G.members = members

local function db() return ns.db end
local function Plain(v)
    if issecretvalue and v ~= nil and issecretvalue(v) then return nil end
    return v
end
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c = pcall(f, ...)
    if not ok then return nil end
    return Plain(a), Plain(b), Plain(c)
end
local function Opt(k) local d = db(); return d ~= nil and d[k] ~= false end
local function Wanted() return Opt("guildMap") end
local function On() return Wanted() and Call(IsInGuild) == true end
local function Sharing() return Opt("guildShare") end
local function HBDP() return LibStub and LibStub("HereBeDragons-Pins-2.0", true) end
local function Short(name) return (name:match("^[^-]+")) or name end
local function Shown(name) return (name:gsub("%-", " ")) end

-- ---------------------------------------------------------------- sending
local last = { t = -1000 }
local gone, force = true, false
local function Send(msg)
    if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD")
end
-- your zone map and spot (nil inside an instance, or when the game won't say)
function G.Position()
    if Call(IsInInstance) then return nil end
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
    local m = tonumber(Call(C_Map.GetBestMapForUnit, "player"))
    if not m then return nil end
    local pos = Call(C_Map.GetPlayerMapPosition, m, "player")
    if type(pos) ~= "table" then return nil end
    local x, y
    if pos.GetXY then
        local ok, a, b = pcall(pos.GetXY, pos)
        if ok then x, y = Plain(a), Plain(b) end
    else
        x, y = Plain(pos.x), Plain(pos.y)
    end
    x, y = tonumber(x), tonumber(y)
    if not (x and y) or (x == 0 and y == 0) or x < 0 or x > 1 or y < 0 or y > 1 then return nil end
    return m, x, y
end
function G.SendNow()
    if not On() then return end
    local m, x, y
    if Sharing() then m, x, y = G.Position() end   -- (not sharing: like an instance – "gone" once, then nothing)
    if not m then
        if not gone then Send("X\t" .. TOKEN); gone = true; last.m = nil end
        return
    end
    local now = GetTime()
    local moved = m ~= last.m or math.abs(x - last.x) > MOVED or math.abs(y - last.y) > MOVED
    if not (moved or force or now - last.t >= ALIVE_EVERY) then return end
    local _, cls = Call(UnitClass, "player")
    local lvl = tonumber(Call(UnitLevel, "player")) or 0
    Send(("P\t%d\t%d\t%d\t%s\t%d\t%s"):format(m, math.floor(x * 10000 + 0.5), math.floor(y * 10000 + 0.5),
        type(cls) == "string" and cls or "", lvl, TOKEN))
    last.m, last.x, last.y, last.t = m, x, y, now
    gone, force = false, false
end

-- ---------------------------------------------------------------- the dots
local function InGroup(name)
    if Call(IsInGroup) ~= true then return false end
    for _, n in ipairs({ name, Short(name) }) do
        if Call(UnitInParty, n) or Call(UnitInRaid, n) then return true end
    end
    return false
end
local function ClassRGB(cls)
    local c = RAID_CLASS_COLORS and cls and RAID_CLASS_COLORS[cls]
    if c then return c.r or 1, c.g or 1, c.b or 1 end
    return 0.25, 1, 0.25
end
local function ZoneName(m)
    local info = Call(C_Map and C_Map.GetMapInfo, m)
    return type(info) == "table" and Plain(info.name) or nil
end
local function Ago(t)
    local s = math.max(0, math.floor(GetTime() - (t or GetTime())))
    return s < 60 and (s .. " s ago") or (math.floor(s / 60) .. " min ago")
end
-- hover: everyone whose dot is under the mouse (dots on top of each other share one tooltip)
local function Tip(self)
    local list, cx, cy = {}, nil, nil
    if self.GetCenter then cx, cy = self:GetCenter() end
    for name, mb in pairs(members) do
        local p = mb.pins and (self.mini and mb.pins.mini or mb.pins.world)
        if p and p:IsShown() then
            local px, py
            if p.GetCenter then px, py = p:GetCenter() end
            if p == self or (cx and px and math.abs(px - cx) <= 10 and math.abs(py - cy) <= 10) then list[#list + 1] = name end
        end
    end
    if #list == 0 and self.who then list[1] = self.who end
    table.sort(list)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    for _, name in ipairs(list) do
        local mb = members[name]
        if mb then
            local r, g, b = ClassRGB(mb.cls)
            local what = ("Level %s %s"):format(mb.lvl and mb.lvl > 0 and mb.lvl or "?",
                (LOCALIZED_CLASS_NAMES_MALE and mb.cls and LOCALIZED_CLASS_NAMES_MALE[mb.cls]) or (mb.cls or ""):lower())
            if #list == 1 then
                GameTooltip:AddLine(Shown(name), r, g, b)
                GameTooltip:AddLine(what, 1, 1, 1)
            else
                GameTooltip:AddDoubleLine(Shown(name), what, r, g, b, 1, 1, 1)
            end
        end
    end
    local mb = members[list[1] or ""]
    if mb then
        local z = ZoneName(mb.m)
        GameTooltip:AddLine((z and (z .. "  ·  ") or "") .. Ago(mb.t), 0.8, 0.8, 0.8)
    end
    GameTooltip:AddLine("Guild · WatchX", 0.25, 1, 0.25)
    GameTooltip:Show()
end
local function Pin(mini)
    local f = CreateFrame("Button", nil, UIParent)
    local s = mini and 11 or 15
    f:SetSize(s, s)
    f.mini = mini
    f.ring = f:CreateTexture(nil, "BACKGROUND")
    f.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    f.ring:SetPoint("CENTER")
    f.ring:SetSize(s + 3, s + 3)
    f.ring:SetVertexColor(0, 0, 0, 0.9)
    f.dot = f:CreateTexture(nil, "ARTWORK")
    f.dot:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    f.dot:SetAllPoints()
    -- a light rim, like the game's own group dots
    f.rim = f:CreateTexture(nil, "BORDER")
    f.rim:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    f.rim:SetPoint("CENTER")
    f.rim:SetSize(s + 1, s + 1)
    f.rim:SetVertexColor(1, 1, 1, 0.85)
    if not mini then
        f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        local font = f.label:GetFont()
        if font then f.label:SetFont(font, 10, "OUTLINE") end
        f.label:SetPoint("TOP", f, "BOTTOM", 0, -1)
    end
    f:SetScript("OnEnter", Tip)
    f:SetScript("OnLeave", GameTooltip_Hide)
    return f
end
local function Unpin(mb)
    local P = HBDP()
    if not (P and mb.pins) then return end
    pcall(P.RemoveWorldMapIcon, P, REF, mb.pins.world)
    pcall(P.RemoveMinimapIcon, P, REF, mb.pins.mini)
    mb.pins.world:Hide(); mb.pins.mini:Hide()
end
-- one member's dots where they are now (or off: in your group, switched off)
function G.Place(name)
    local mb = members[name]
    if not mb then return end
    local P = HBDP()
    if not P then return end
    if not On() or InGroup(name) then Unpin(mb) return end
    mb.pins = mb.pins or { world = Pin(false), mini = Pin(true) }
    local r, g, b = ClassRGB(mb.cls)
    local stale = GetTime() - (mb.t or 0) > ALIVE_EVERY + 10
    for _, p in ipairs({ mb.pins.world, mb.pins.mini }) do
        p.who = name
        p.dot:SetVertexColor(r, g, b, 1)
        p:SetAlpha(stale and 0.55 or 1)
    end
    local lab = mb.pins.world.label
    lab:SetText(Opt("guildNames") and Short(name) or "")
    lab:SetTextColor(r, g, b)
    pcall(P.AddWorldMapIconMap, P, REF, mb.pins.world, mb.m, mb.x, mb.y, HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2)
    if Opt("guildMini") then
        pcall(P.AddMinimapIconMap, P, REF, mb.pins.mini, mb.m, mb.x, mb.y, true, false)
    else
        pcall(P.RemoveMinimapIcon, P, REF, mb.pins.mini)
        mb.pins.mini:Hide()
    end
end
function G.PlaceAll()
    for name in pairs(members) do G.Place(name) end
    if ns.PaintMapButton then ns.PaintMapButton() end
end
local function Forget(name)
    local mb = members[name]
    if not mb then return end
    Unpin(mb)
    members[name] = nil
    if ns.PaintMapButton then ns.PaintMapButton() end
end
-- how many guild members are on your map now
function ns.GuildMapCount()
    local n = 0
    if not On() then return 0 end
    for name in pairs(members) do if not InGroup(name) then n = n + 1 end end
    return n
end

-- ---------------------------------------------------------------- receiving
function G.Receive(msg, from)
    if not On() then return end
    msg, from = Plain(msg), Plain(from)
    if type(msg) ~= "string" or type(from) ~= "string" or from == "" or #msg > 120 or #from > 60 then return end
    local kind = msg:sub(1, 1)
    local tok = msg:match("\t(%x+)$")
    if tok == TOKEN then return end   -- (your own, back from the guild channel)
    if ns.IsMe and ns.IsMe(from) then return end
    if kind == "Q" then force = true return end
    if kind == "X" then Forget(from) return end
    if kind ~= "P" then return end
    local m, x, y, cls, lvl = msg:match("^P\t(%d+)\t(%d+)\t(%d+)\t(%u*)\t(%d*)")
    m, x, y = tonumber(m), tonumber(x), tonumber(y)
    if not (m and x and y) or x > 10000 or y > 10000 then return end
    local mb = members[from] or {}
    members[from] = mb
    local new = mb.m == nil
    mb.m, mb.x, mb.y, mb.t = m, x / 10000, y / 10000, GetTime()
    mb.cls = cls ~= "" and cls or mb.cls
    mb.lvl = tonumber(lvl) or mb.lvl
    G.Place(from)
    if new and ns.PaintMapButton then ns.PaintMapButton() end
end

-- ---------------------------------------------------------------- switching
local ticker, registered, asked
local function Tick()
    local now = GetTime()
    for name, mb in pairs(members) do
        if now - (mb.t or 0) > FORGET then Forget(name)
        elseif now - (mb.t or 0) > ALIVE_EVERY + 10 and mb.pins and mb.pins.world:GetAlpha() > 0.6 then G.Place(name) end   -- (fainter: late)
    end
    G.SendNow()
end
function G.Apply()
    if On() then
        if not registered and C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            registered = true
            pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
        end
        if not ticker and C_Timer and C_Timer.NewTicker then
            ticker = C_Timer.NewTicker(SEND_EVERY, function() ns.Safe("guild map", Tick) end)
        end
        if not asked then asked = true; Send("Q\t" .. TOKEN) end   -- (the others answer with their next send)
        force = true
        G.SendNow()
        G.PlaceAll()
    else
        if not gone then Send("X\t" .. TOKEN); gone = true; last.m = nil end
        if ticker then ticker:Cancel(); ticker = nil end
        asked = nil
        for name in pairs(members) do Forget(name) end
    end
    if ns.PaintMapButton then ns.PaintMapButton() end
end
function ns.SetGuildMap(v)
    db().guildMap = v and true or false
    ns.Safe("guild map", G.Apply)
    if ns.RefreshGuildMapPage then ns.RefreshGuildMapPage() end
end
-- your own spot to the guild, on or off (you still see theirs)
function ns.SetGuildShare(v)
    db().guildShare = v and true or false
    if v then force = true end
    ns.Safe("guild map", G.SendNow)
    if ns.RefreshGuildMapPage then ns.RefreshGuildMapPage() end
    if ns.PaintMapButton then ns.PaintMapButton() end
end
function ns.GuildSharing() return Sharing() end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_ADDON", "PLAYER_ENTERING_WORLD", "PLAYER_GUILD_UPDATE", "GROUP_ROSTER_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, prefix, msg, channel, sender)
    if event == "CHAT_MSG_ADDON" then
        if Plain(prefix) ~= PREFIX or Plain(channel) ~= "GUILD" or not db() then return end   -- (every addon's messages come here)
        ns.Safe("guild map", G.Receive, msg, sender)
    elseif event == "GROUP_ROSTER_UPDATE" then
        if next(members) then ns.Safe("guild map", G.PlaceAll) end   -- (joined a group: their dots go; left: back)
    elseif db() then
        ns.Safe("guild map", G.Apply)
    end
end)

-- /wx guild: who shares where they are · /wx guild on / off · /wx guild hide / show (your own spot)
function G.Command(rest)
    rest = (rest or ""):lower()
    if rest == "hide" or rest == "show" or rest == "share off" or rest == "share on" then
        local v = rest == "show" or rest == "share on"
        ns.SetGuildShare(v)
        ns.Print("Share my position: " .. (v and "|cff40ff40on|r – your guild sees where you are."
            or "|cffff6060off|r – you're on nobody's map; you still see theirs. /wx guild show"))
        return
    end
    if rest == "on" or rest == "off" then
        ns.SetGuildMap(rest == "on")
        ns.Print("Guild on the map: " .. (rest == "on" and "|cff40ff40on|r" or "|cffff6060off|r – you don't show on theirs, and you see nobody."))
        return
    end
    if not Wanted() then ns.Print("Guild on the map: |cffff6060off|r – /wx guild on") return end
    if Call(IsInGuild) ~= true then ns.Print("Guild on the map: you're not in a guild.") return end
    local names = {}
    for name in pairs(members) do names[#names + 1] = name end
    table.sort(names)
    local m = G.Position()
    ns.Print("Guild on the map: " .. #names .. " sharing" .. (not Sharing() and " · |cffaaaaaayou: hidden (/wx guild show)|r"
        or m and "" or " · |cffaaaaaayou: not sent here (an instance, or the game won't say)|r"))
    for _, name in ipairs(names) do
        local mb = members[name]
        ns.Print(("  %s – %s, %s%s"):format(Shown(name), ZoneName(mb.m) or ("map " .. mb.m), Ago(mb.t),
            InGroup(name) and " |cffaaaaaa(in your group: the game's own dot)|r" or ""))
    end
    if #names == 0 then ns.Print("  No one yet – guild members with WatchX show up when they're online and out of instances.") end
end

-- ---------------------------------------------------------------- Settings > Guild on the map
function ns.BuildGuildMapSettings()
    local K = ns.Kit
    local EDGE = K.EDGE
    local page = CreateFrame("Frame", "WatchXGuildMapOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Guild on the map")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("guild members with WatchX as dots on your map – like OpenMap")
    local y, refresh = -50, {}
    local function check(lab, hint, key, after)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, lab, hint)
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            if after then after() end
            ns.RefreshGuildMapPage()
        end)
        refresh[#refresh + 1] = function() cb:SetChecked(Opt(key)) end
        y = y - rowH
    end
    check("Guild on the map", "you see guild members who run WatchX, and they see you · off: neither", "guildMap",
        function() ns.Safe("guild map", G.Apply) end)
    check("Share my position", "your guild sees where you are · off: you're on nobody's map, you still see theirs",
        "guildShare", function() ns.SetGuildShare(Opt("guildShare")) end)
    check("On the minimap too", "the ones near you, as small dots", "guildMini", function() ns.Safe("guild map", G.PlaceAll) end)
    check("Names on the world map", "their first name under the dot", "guildNames", function() ns.Safe("guild map", G.PlaceAll) end)
    y = y - 8
    local head = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
    head:SetText("SHARING NOW")
    head:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
    y = y - 22
    local list = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    list:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    list:SetWidth(600)
    list:SetJustifyH("LEFT")
    list:SetSpacing(3)
    local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    help:SetWidth(600)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "|cffffd100HOW IT WORKS|r",
        "WatchX tells your guild where you are – only your guild, and only those who run WatchX hear it – when you've "
            .. "moved (at most every 3 seconds), else every 30 seconds. Theirs comes to you the same way.",
        "Not inside a dungeon, raid or battleground: there your dot goes from their maps until you're out again.",
        "Rather not be seen? Turn off Share my position: your dot goes from their maps, and you still see theirs.",
        "Members in your party or raid get no WatchX dot – the game shows them already.",
        "Hover a dot: who, level and class, the zone. Several on one spot share the tooltip.",
        "|cffffd100/wx guild|r – who's sharing now, and where  ·  |cffffd100/wx guild hide|r / |cffffd100show|r – your own spot",
    }, "\n"))
    function ns.RefreshGuildMapPage()
        if not page:IsShown() then return end
        for _, fn in ipairs(refresh) do fn() end
        local names = {}
        for name in pairs(members) do names[#names + 1] = name end
        table.sort(names)
        local lines = {}
        if not Wanted() then lines[1] = "|cff999999Off.|r"
        elseif Call(IsInGuild) ~= true then lines[1] = "|cff999999You're not in a guild.|r"
        elseif #names == 0 then lines[1] = "|cff999999No one yet – guild members with WatchX show up when they're online and out of instances.|r" end
        for i, name in ipairs(names) do
            if i > 14 then lines[#lines + 1] = "|cff999999+" .. (#names - 14) .. " more – /wx guild|r" break end
            local mb = members[name]
            local r, g, b = ClassRGB(mb.cls)
            lines[#lines + 1] = ("|cff%02x%02x%02x%s|r  |cffaaaaaa%s · %s|r"):format(r * 255, g * 255, b * 255, Shown(name),
                ZoneName(mb.m) or "?", Ago(mb.t))
        end
        list:SetText(table.concat(lines, "\n"))
        local h = #lines * 15 + 6
        help:ClearAllPoints()
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - h - 14)
    end
    page:SetScript("OnShow", ns.RefreshGuildMapPage)
    page.contentH = 640
    ns.AddTab("guildmap", page, true)
end
