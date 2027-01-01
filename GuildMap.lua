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
local Plain = ns.Plain   -- (a hidden value -> nil)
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
    if Call(UnitInParty, name) or Call(UnitInRaid, name) then return true end
    local s = Short(name)   -- (no table for the two names: this runs for every position heard and every row)
    return s ~= name and (Call(UnitInParty, s) or Call(UnitInRaid, s)) and true or false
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
    f.ring:SetTexture(ns.UIM .. "circle")
    f.ring:SetPoint("CENTER")
    f.ring:SetSize(s + 3, s + 3)
    f.ring:SetVertexColor(0, 0, 0, 0.9)
    f.dot = f:CreateTexture(nil, "ARTWORK")
    f.dot:SetTexture(ns.UIM .. "circle")
    f.dot:SetAllPoints()
    -- a light rim, like the game's own group dots
    f.rim = f:CreateTexture(nil, "BORDER")
    f.rim:SetTexture(ns.UIM .. "circle")
    f.rim:SetPoint("CENTER")
    f.rim:SetSize(s + 1, s + 1)
    f.rim:SetVertexColor(1, 1, 1, 0.85)
    if not mini then
        f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        ns.Font(f.label, "semibold", 10, "OUTLINE")   -- (the look's font, outlined to read on the map)
        f.label:SetPoint("TOP", f, "BOTTOM", 0, -1)
    end
    f:SetScript("OnEnter", Tip)
    f:SetScript("OnLeave", GameTooltip_Hide)
    return f
end
local spare = {}   -- dots of members gone (an instance, a battleground): used again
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
    mb.pins = mb.pins or table.remove(spare) or { world = Pin(false), mini = Pin(true) }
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
    local ok, put = pcall(P.AddWorldMapIconMap, P, REF, mb.pins.world, mb.m, mb.x, mb.y, HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2)
    if ok and put == false then Unpin(mb) return end   -- (a map the library can't place: no dot, not the old one left at the last spot)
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
    if mb.pins then spare[#spare + 1] = mb.pins end   -- (its dots kept for the next one: not two new each time)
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

local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_ADDON", "PLAYER_ENTERING_WORLD", "PLAYER_GUILD_UPDATE", "GROUP_ROSTER_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, prefix, msg, channel, sender)
    if event == "CHAT_MSG_ADDON" then
        if Plain(prefix) ~= PREFIX or Plain(channel) ~= "GUILD" or not db() then return end   -- (every addon's messages come here)
        ns.Safe("guild map", G.Receive, msg, sender)
    elseif event == "GROUP_ROSTER_UPDATE" then   -- (joined a group: their dots go; left: back – a burst of news: once after)
        if not next(members) or G.rosterDue then return end
        G.rosterDue = true
        C_Timer.After(0.3, function() G.rosterDue = nil; if next(members) then ns.Safe("guild map", G.PlaceAll) end end)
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
        ns.Print("Share my position is " .. (v and ("|cff40ff40on|r. " .. (Wanted() and "Your guild sees where you are."
            or "Guild on the map is off, so nothing is sent until you type /wx guild on."))
            or "|cffff6060off|r. You're on nobody's map, but you still see theirs. /wx guild show turns it back on."))
        return
    end
    if rest == "on" or rest == "off" then
        ns.SetGuildMap(rest == "on")
        ns.Print("Guild on the map is " .. (rest == "on" and "|cff40ff40on|r."
            or "|cffff6060off|r. You don't show on their maps, and you see no one on yours."))
        return
    end
    if not Wanted() then ns.Print("Guild on the map is |cffff6060off|r. Type /wx guild on to turn it on.") return end
    if Call(IsInGuild) ~= true then ns.Print("You're not in a guild, so there's no one to show on the map.") return end
    local names = {}
    for name in pairs(members) do names[#names + 1] = name end
    table.sort(names)
    local m = G.Position()
    ns.Print((#names == 1 and "1 guild member shares" or (#names .. " guild members share")) .. " where they are on the map."
        .. (not Sharing() and " |cffaaaaaaYou're hidden (/wx guild show).|r"
        or m and "" or " |cffaaaaaaYour own spot isn't sent from here (an instance, or the game won't say).|r"))
    for _, name in ipairs(names) do
        local mb = members[name]
        ns.Print(("  %s was in %s %s.%s"):format(Shown(name), ZoneName(mb.m) or ("map " .. mb.m), Ago(mb.t),
            InGroup(name) and " |cffaaaaaaIn your group, so the game shows its own dot.|r" or ""))
    end
    if #names == 0 then ns.Print("  No one yet. Guild members with WatchX show up when they're online and out of instances.") end
end

-- ---------------------------------------------------------------- who's online: a list on the world map
-- A button beside WatchX's on the world map: your guild and your friends who are online now and run WatchX – their
-- name in their class colour, level, the zone (a search above: a name or a zone). Click one: the map turns to them. One with WatchX: their dot, which pulses a moment;
-- in your group: the game's own dot; anyone else: the zone the game says they're in ("somewhere here" – the game
-- gives no spot). Right-click: whisper. Read only while the list is open (the game's guild roster and friends list,
-- asked for fresh as it opens), at most once a second; the button's count when the map opens.
local W = {}
G.Who = W
local ROW_H, WIDTH = 18, 236
local list, rows, panel, btn, offset, readAt, note = {}, {}, nil, nil, 0, -99, nil
local TOP = 52   -- (the rows start under the title and the search)
W.others = 0     -- (online, but without WatchX: left out)
local function WhoOn() return Opt("whoButton") end
local function NameRGB(cls)
    if cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls] then return ClassRGB(cls) end
    return 1, 1, 1
end

local classOf   -- a class's name as the game writes it ("Mage") → its key (MAGE)
local function ClassFile(loc)
    if type(loc) ~= "string" or loc == "" then return nil end
    if not classOf then
        classOf = {}
        for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
            for k, v in pairs(t) do classOf[v] = k end
        end
    end
    if classOf[loc] then return classOf[loc] end
    local up = loc:upper()
    return RAID_CLASS_COLORS and RAID_CLASS_COLORS[up] and up or nil
end
-- runs WatchX: heard from this session (a hello, an answer to yours, anything of WatchX's), or their dot on the map
local function Member(name)   -- their WatchX spot, by their name (with or without the realm)
    if members[name] then return name, members[name] end
    local s = Short(name):lower()
    for k, mb in pairs(members) do if Short(k):lower() == s then return k, mb end end
end
function W.HasWatchX(name)
    return (Member(name)) ~= nil or (ns.HasWatchX ~= nil and ns.HasWatchX(name))
end
-- everyone online with WatchX: guild first, then friends (a friend in your guild once, in the guild)
function W.Read()
    wipe(list)
    local seen = {}
    W.others = 0
    -- who has a WatchX spot, by short name: made once a read (W.HasWatchX looks through them all for each name)
    local has = {}
    for k in pairs(members) do if type(k) == "string" then has[Short(k):lower()] = true end end
    local function Add(kind, name, lvl, cls, zone)
        name, zone = Plain(name), Plain(zone)
        if type(name) ~= "string" or name == "" or (ns.IsMe and ns.IsMe(name)) then return end
        local k = Short(name):lower()
        if seen[k] then return end
        seen[k] = true
        if not (has[k] or (ns.HasWatchX ~= nil and ns.HasWatchX(name))) then W.others = W.others + 1 return end
        lvl = tonumber(Plain(lvl))
        list[#list + 1] = { kind = kind, name = name, lvl = lvl and lvl > 0 and lvl or nil, cls = cls,
            zone = type(zone) == "string" and zone ~= "" and zone or nil }
    end
    if Call(IsInGuild) == true and type(GetGuildRosterInfo) == "function" then
        for i = 1, math.min(Call(GetNumGuildMembers) or 0, 1000) do
            local ok, name, _, _, lvl, _, zone, _, _, online, _, cls, _, _, mobile = pcall(GetGuildRosterInfo, i)
            if ok and Plain(online) == true and Plain(mobile) ~= true then
                cls = Plain(cls)
                Add("guild", name, lvl, type(cls) == "string" and cls or nil, zone)
            end
        end
    end
    local FL = C_FriendList
    if FL and FL.GetNumFriends and FL.GetFriendInfoByIndex then
        for i = 1, math.min(Call(FL.GetNumFriends) or 0, 200) do
            local info = Call(FL.GetFriendInfoByIndex, i)
            if type(info) == "table" and Plain(info.connected) == true then
                Add("friend", info.name, info.level, ClassFile(Plain(info.className)), info.area)
            end
        end
    end
    -- Battle.net friends playing this game
    local BN = C_BattleNet
    if BN and BN.GetFriendAccountInfo and type(BNGetNumFriends) == "function" then
        for i = 1, math.min(Call(BNGetNumFriends) or 0, 200) do
            local a = Call(BN.GetFriendAccountInfo, i)
            local g = type(a) == "table" and a.gameAccountInfo
            if type(g) == "table" and Plain(g.isOnline) == true and Plain(g.clientProgram) == (BNET_CLIENT_WOW or "WoW")
                    and (WOW_PROJECT_ID == nil or Plain(g.wowProjectID) == WOW_PROJECT_ID) then
                Add("friend", g.characterName, g.characterLevel, ClassFile(Plain(g.className)), g.areaName)
            end
        end
    end
    table.sort(list, function(a, b)
        if a.kind ~= b.kind then return a.kind == "guild" end
        return a.name:lower() < b.name:lower()
    end)
    readAt = GetTime()
    return list
end
local function Count()
    local g, f = 0, 0
    for _, e in ipairs(list) do if e.kind == "guild" then g = g + 1 else f = f + 1 end end
    return g, f
end
-- the game's fresh roster and friends list (it answers with an event: the list follows)
local function Ask()
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
    elseif type(GuildRoster) == "function" then pcall(GuildRoster) end
    if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end
end

-- a zone's name (as the guild roster and friends list give it) → its map: the zone first, a city, a continent; a
-- dungeon or a cave: the zone it's in. Looked up once, from the top of the world down.
local zoneIDs
function W.ZoneMap(zone)
    if type(zone) ~= "string" or zone == "" or not (C_Map and C_Map.GetMapInfo and C_Map.GetMapChildrenInfo) then return nil end
    if not zoneIDs then
        zoneIDs = {}
        local root = Call(C_Map.GetBestMapForUnit, "player") or 947
        for _ = 1, 8 do
            local info = Call(C_Map.GetMapInfo, root)
            local up = type(info) == "table" and Plain(info.parentMapID)
            if type(up) ~= "number" or up == 0 then break end
            root = up
        end
        local kids = Call(C_Map.GetMapChildrenInfo, root, nil, true)
        if (type(kids) ~= "table" or #kids == 0) and root ~= 947 then kids = Call(C_Map.GetMapChildrenInfo, 947, nil, true) end   -- (a battleground: no world above)
        local RANK, best = { [3] = 1, [2] = 2, [4] = 3, [5] = 4, [6] = 5 }, {}
        for _, k in ipairs(type(kids) == "table" and kids or {}) do
            local n, id, t = Plain(k.name), Plain(k.mapID), Plain(k.mapType)
            if type(n) == "string" and type(id) == "number" then
                local key, r = n:lower(), RANK[t] or 9
                if not best[key] or r < best[key] then best[key], zoneIDs[key] = r, id end
            end
        end
    end
    local id = zoneIDs[zone:lower()]
    for _ = 1, 4 do   -- (a dungeon, a cave: up to its zone)
        local info = id and Call(C_Map.GetMapInfo, id)
        local t, up = type(info) == "table" and Plain(info.mapType), type(info) == "table" and Plain(info.parentMapID)
        if not t or t <= 3 or type(up) ~= "number" or up == 0 then break end
        id = up
    end
    return id
end
function W.ForgetZones() zoneIDs = nil end

-- their WatchX dot pulses a moment (the game's animation: nothing each frame)
function G.Ping(name)
    local mb = members[name]
    local p = mb and mb.pins and mb.pins.world
    if not p then return end
    if not p.ping then
        local t = p:CreateTexture(nil, "OVERLAY")
        t:SetTexture(ns.UIM .. "circle")
        t:SetPoint("CENTER")
        t:SetSize(18, 18)
        t:SetBlendMode("ADD")
        t:SetAlpha(0)
        p.ping = t
        if t.CreateAnimationGroup then
            local ag = t:CreateAnimationGroup()
            ag:SetLooping("REPEAT")
            local s = ag:CreateAnimation("Scale")
            if s.SetScaleFrom then s:SetScaleFrom(1, 1); s:SetScaleTo(3, 3) else pcall(s.SetScale, s, 3, 3) end
            s:SetDuration(0.9)
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(0.9); a:SetToAlpha(0); a:SetDuration(0.9)
            p.pingAnim = ag
        end
    end
    local r, g, b = ClassRGB(mb.cls)
    p.ping:SetVertexColor(r, g, b)
    if p.pingAnim then
        p.pingAnim:Stop(); p.pingAnim:Play()
        local anim, at = p.pingAnim, GetTime()
        p.pingAt = at
        C_Timer.After(4, function() if p.pingAt == at then anim:Stop(); p.ping:SetAlpha(0) end end)   -- (clicked again since: that click's own timer ends it)
    end
end

-- where on the map: their WatchX dot, the game's own (your group), else their zone
function W.Where(e, quick)   -- (quick: their dot or your group only – no zone looked up)
    local key, mb = Member(e.name)
    if mb and mb.m and On() then return mb.m, InGroup(key) and "group" or "dot", key end
    if InGroup(e.name) then
        local m = Call(C_Map.GetBestMapForUnit, Short(e.name))
        if type(m) == "number" then return m, "group" end
    end
    if quick then return nil end
    local m = W.ZoneMap(e.zone)
    if m then return m, "zone" end
end
-- The world map turned to a map – never in a fight: the map's own pins are guarded then, and a turn from an addon
-- gets them blocked (the game said "Button:SetPassThroughButtons()", Dec 2026). In a fight it waits for the fight's
-- end, and turns then if the map's still open (then = what to do after it).
local turnAfter
function ns.TurnMap(m, thenDo)
    if not (WorldMapFrame and WorldMapFrame.SetMapID and type(m) == "number") then return false end
    if InCombatLockdown and InCombatLockdown() then turnAfter = { m = m, fn = thenDo } return false end
    turnAfter = nil
    if not WorldMapFrame:IsShown() then return false end
    ns.mapTurnedAt = GetTime()
    pcall(WorldMapFrame.SetMapID, WorldMapFrame, m)
    if thenDo then thenDo() end
    return true
end
function W.AfterFight()
    local t = turnAfter
    turnAfter = nil
    if t and WorldMapFrame and WorldMapFrame:IsShown() then ns.TurnMap(t.m, t.fn) end
end
function W.Go(e)
    local m, how, key = W.Where(e)
    local who = Shown(Short(e.name))
    if not m then
        note = who .. " – " .. (e.zone and (e.zone .. ": no map for it") or "where isn't known")
    elseif InCombatLockdown and InCombatLockdown() then
        ns.TurnMap(m, function() if how == "dot" then G.Ping(key) end end)
        note = who .. " – in a fight: the map turns to them when it's over"
    else
        ns.TurnMap(m)
        if how == "dot" then G.Ping(key); note = who .. " – here, the dot that pulses"
        elseif how == "group" then note = who .. " – in your group: the game's own dot"
        else note = who .. " – somewhere in " .. (e.zone or ZoneName(m) or "this zone") .. " (no spot shared)" end
    end
    W.Paint()
end
local function Whisper(name)
    local tell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
    if type(tell) == "function" then pcall(tell, name) end
end

local function RowTip(self)
    local e = self.e
    if not e then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    local r, g, b = NameRGB(e.cls)
    GameTooltip:AddLine(Shown(e.name), r, g, b)
    local cls = e.cls and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[e.cls]
    GameTooltip:AddLine(("Level %s%s"):format(e.lvl or "?", cls and (" " .. cls) or ""), 1, 1, 1)
    GameTooltip:AddLine(e.zone or "Zone not known", 0.8, 0.8, 0.8)
    local _, how = W.Where(e)
    GameTooltip:AddLine(how == "dot" and "WatchX: their exact spot" or how == "group" and "In your group: the game's dot"
        or how == "zone" and "The zone only – the game gives no spot" or "Not on a map", 0.25, 1, 0.25)
    GameTooltip:AddLine((e.kind == "guild" and "Guild" or "Friend") .. "   |cffffd100Click:|r on the map   |cffffd100Right-click:|r whisper", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end
local function Row(i)
    if rows[i] then return rows[i] end
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(WIDTH - 12, ROW_H)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local C = ns.C
    ns.RoundBox(b, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)   -- (under the mouse)
    b.dot = b:CreateTexture(nil, "ARTWORK")
    b.dot:SetTexture(ns.UIM .. "circle")
    b.dot:SetSize(7, 7)
    b.dot:SetPoint("LEFT", b, "LEFT", 4, 0)
    -- (rows are made while the list is open: in the look's fonts from the start)
    b.name = b:CreateFontString(nil, "OVERLAY")
    b.name:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
    b.name:SetPoint("LEFT", b, "LEFT", 15, 0)
    b.name:SetJustifyH("LEFT")
    b.name:SetWordWrap(false)
    b.zone = b:CreateFontString(nil, "OVERLAY")
    b.zone:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    b.zone:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    b.zone:SetPoint("LEFT", b, "LEFT", 118, 0)
    b.zone:SetJustifyH("RIGHT")
    b.zone:SetWordWrap(false)
    b.name:SetPoint("RIGHT", b.zone, "LEFT", -4, 0)
    b.head = b:CreateFontString(nil, "OVERLAY")
    b.head:SetFontObject(ns.FontObj("GameFontNormalSmall"))
    b.head:SetPoint("LEFT", b, "LEFT", 4, -2)
    b.name.wxFont, b.zone.wxFont, b.head.wxFont = true, true, true
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetHeight(1)
    b.line:SetPoint("LEFT", b.head, "RIGHT", 6, 0)
    b.line:SetPoint("RIGHT", b, "RIGHT", -4, -2)
    b.line:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
    b:SetScript("OnClick", function(self, button)
        if not self.e then return end
        if button == "RightButton" then Whisper(self.e.name) else ns.Safe("who's online", W.Go, self.e) end
    end)
    b:SetScript("OnEnter", RowTip)
    b:SetScript("OnLeave", GameTooltip_Hide)
    rows[i] = b
    return b
end
-- beside the button (where it is: down from it in the map's upper half, up from it in the lower) – not over the
-- game's own buttons in the map's corners; the room it has there
local function Anchor()
    local parent = panel:GetParent()
    panel:ClearAllPoints()
    local bt, bb = btn and btn:IsShown() and btn:GetTop(), btn and btn:GetBottom()
    local pt, pb = parent:GetTop(), parent:GetBottom()
    if bt and bb and pt and pb and pt > pb then
        if bt - pb >= (pt - pb) / 2 then
            panel:SetPoint("TOPLEFT", btn, "TOPRIGHT", 4, 0)
            return bt - pb - 8
        end
        panel:SetPoint("BOTTOMLEFT", btn, "BOTTOMRIGHT", 4, 0)
        return pt - bb - 8
    end
    panel:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -8, -8)
    return (parent:GetHeight() or 400) - 16
end
-- the lines: a heading for each group, then its people
local lines, found = {}, {}
local function Matches(e, q)
    return q == "" or e.name:lower():find(q, 1, true) ~= nil or (e.zone ~= nil and e.zone:lower():find(q, 1, true) ~= nil)
end
function W.Paint()
    if not (panel and panel:IsShown()) then return end
    wipe(lines); wipe(found)
    local g, f = Count()
    local q = (panel.search:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local n = { guild = 0, friend = 0 }
    for _, e in ipairs(list) do
        if Matches(e, q) then found[#found + 1] = e; n[e.kind] = n[e.kind] + 1 end
    end
    local last
    for _, e in ipairs(found) do
        if e.kind ~= last then
            last = e.kind
            lines[#lines + 1] = { head = (e.kind == "guild" and ("GUILD · " .. n.guild) or ("FRIENDS · " .. n.friend)) }
        end
        lines[#lines + 1] = e
    end
    local room = math.floor((Anchor() - TOP - 30) / ROW_H)
    local fit = math.max(3, math.min(room, #lines))
    offset = math.max(0, math.min(offset, #lines - fit))
    for i = 1, math.max(fit, #rows) do
        local b = i <= fit and Row(i) or rows[i]
        local it = i <= fit and lines[i + offset] or nil
        if b then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -TOP - (i - 1) * ROW_H)
            if not it then b:Hide(); b.e = nil
            elseif it.head then
                b.e = nil
                b.head:SetText(it.head); b.head:Show(); b.line:Show()
                b.name:SetText(""); b.zone:SetText(""); b.dot:Hide()
                b:EnableMouse(false); b:Show()
            else
                b.e = it
                b.head:Hide(); b.line:Hide()
                local r, gg, bb = NameRGB(it.cls)
                b.name:SetText(Shown(Short(it.name)) .. (it.lvl and ("  |cff9d9d9d" .. it.lvl .. "|r") or ""))
                b.name:SetTextColor(r, gg, bb)
                b.zone:SetText(it.zone or "")
                local _, how = W.Where(it, true)
                b.dot:SetShown(how == "dot" or how == "group")
                b.dot:SetVertexColor(0.25, 1, 0.25)
                b:EnableMouse(true); b:Show()
            end
        end
    end
    panel.title:SetText(("With WatchX  |cffaaaaaa%d guild · %d friends|r"):format(g, f))
    if #list == 0 then
        panel.empty:SetText("No one in your guild or on your friends list with WatchX is online"
            .. (W.others > 0 and (" (" .. W.others .. " online without it)") or "") .. ".")
    elseif #found == 0 then
        panel.empty:SetText("No one by that name or in that zone.")
    end
    panel.empty:SetShown(#found == 0)
    panel.foot:SetText(note or (#lines > fit and "Scroll for more · click a name: on the map" or "Click a name: on the map · right-click: whisper"))
    panel:SetHeight(TOP + fit * ROW_H + 30)
end
function W.Refresh()
    if not (panel and panel:IsShown()) then return end
    W.Read()
    W.Paint()
    if btn then btn.count:SetText(#list > 0 and #list or "") end
end
local function Panel()
    if panel then return panel end
    local parent = WorldMapFrame.ScrollContainer
    if type(parent) ~= "table" then parent = WorldMapFrame end
    panel = CreateFrame("Frame", "WatchXWhoList", parent)
    panel:SetWidth(WIDTH)
    if panel.SetFrameLevel and parent.GetFrameLevel then panel:SetFrameLevel((parent:GetFrameLevel() or 1) + 30) end
    panel:EnableMouse(true)
    panel:EnableMouseWheel(true)
    if ns.Kit and ns.Kit.Flat then ns.Kit.Flat(panel, 0.94) end
    panel.title = panel:CreateFontString(nil, "OVERLAY")
    ns.Font(panel.title, "semibold", 12)
    panel.title.wxFont = true
    panel.title:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
    panel.title:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -9)
    local x = ns.Kit.CloseX(panel)   -- (the round X: hides the list)
    x:SetSize(20, 20)
    x:ClearAllPoints()
    x:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -4, -4)
    panel.title:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -26, -9)   -- (never under the X)
    panel.title:SetJustifyH("LEFT")
    panel.title:SetWordWrap(false)
    -- the search: a name or a zone (as you type, a moment after the last letter)
    local sb = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
    sb:SetSize(WIDTH - 28, 20)
    sb:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -26)
    sb:SetAutoFocus(false)
    sb:SetMaxLetters(30)
    sb.hint = sb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sb.hint:SetPoint("LEFT", sb, "LEFT", 2, 0)
    sb.hint:SetText("Search a name or a zone...")
    local typed
    sb:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "" and not self:HasFocus())
        offset = 0
        if not (C_Timer and C_Timer.NewTimer) then W.Paint() return end
        if typed then typed:Cancel() end
        typed = C_Timer.NewTimer(0.15, function() typed = nil; ns.Safe("who's online", W.Paint) end)
    end)
    sb:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    sb:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    sb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    panel.search = sb
    panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.empty:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -TOP - 4)
    panel.empty:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
    panel.empty:SetJustifyH("LEFT")
    panel.foot = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.foot:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", 10, 9)
    panel.foot:SetPoint("RIGHT", panel, "RIGHT", -8, 0)
    panel.foot:SetJustifyH("LEFT")
    panel.foot:SetWordWrap(false)
    panel.foot:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
    panel:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 3; W.Paint() end)
    -- (shown with the map while it's open – the game hides it with the map, and shows it again)
    -- A click anywhere else closes it (its own button toggles it): the game says when the mouse goes down, only
    -- while it's open – nothing each frame.
    panel:SetScript("OnShow", function(self)
        note = nil
        pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN")
        Ask(); W.Refresh()
    end)
    panel:SetScript("OnHide", function(self)
        pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN")
        self.search:ClearFocus()
    end)
    panel:SetScript("OnEvent", function(self, event)
        if event ~= "GLOBAL_MOUSE_DOWN" or not self:IsVisible() or self:IsMouseOver() then return end
        if btn and btn:IsMouseOver() then return end
        self:Hide()
    end)
    panel:Hide()
    return panel
end
function W.Toggle()
    if not WorldMapFrame then return end
    local p = Panel()
    if p:IsShown() then p:Hide() else offset = 0; p.search:SetText(""); p:Show() end
end
-- the button: beside WatchX's own on the map (it goes where that one goes – Shift-drag that one)
function W.Button()
    if not WorldMapFrame then return end
    if not btn then
        local parent = WorldMapFrame.ScrollContainer
        if type(parent) ~= "table" then parent = WorldMapFrame end
        btn = ns.StyleButton(CreateFrame("Button", "WatchXWhoButton", parent))
        btn:SetSize(32, 32)
        if btn.SetFrameLevel and parent.GetFrameLevel then btn:SetFrameLevel((parent:GetFrameLevel() or 1) + 20) end
        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetSize(22, 22)
        btn.icon:SetPoint("CENTER")
        btn.icon:SetTexture("Interface\\Icons\\INV_Misc_GroupNeedMore")
        btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn.count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        btn.count:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
        btn:SetScript("OnClick", function() ns.Safe("who's online", W.Toggle) end)
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("Who's online", 1, 0.82, 0)
            local g, f = Count()
            GameTooltip:AddLine(g .. " in your guild · " .. f .. " friends – with WatchX", 1, 1, 1)
            GameTooltip:AddLine("Click: the list – click a name and the map turns to them", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", GameTooltip_Hide)
    end
    btn:ClearAllPoints()
    local by = _G.WatchXMapButton
    if by then btn:SetPoint("TOPLEFT", by, "TOPRIGHT", 4, 0)
    else
        local parent = btn:GetParent()
        btn:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -46)
    end
    btn:SetShown(WhoOn())
    if not WhoOn() and panel then panel:Hide() end
    if WhoOn() then
        if GetTime() - readAt > 10 then Ask(); W.Read() end
        btn.count:SetText(#list > 0 and #list or "")
    end
end
function ns.SetWhoButton(v)
    db().whoButton = v and true or false
    ns.Safe("who's online", W.Button)
    if ns.RefreshGuildMapPage then ns.RefreshGuildMapPage() end
end
-- the map opened: the button (after WatchX's own has found its spot)
local hooked
local function HookMap()
    if hooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return end
    hooked = true
    WorldMapFrame:HookScript("OnShow", function() C_Timer.After(0.2, function() ns.Safe("who's online", W.Button) end) end)
end
HookMap()
local wev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "GUILD_ROSTER_UPDATE", "FRIENDLIST_UPDATE", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE" }) do
    pcall(wev.RegisterEvent, wev, e)
end
local waiting
wev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then HookMap(); W.ForgetZones() return end
    if event == "PLAYER_REGEN_ENABLED" then
        if turnAfter then C_Timer.After(0.1, function() ns.Safe("who's online", W.AfterFight) end) end
        return
    end
    if waiting or not (panel and panel:IsShown()) then return end   -- (only while the list is open)
    waiting = true
    C_Timer.After(math.max(0.2, 1 - (GetTime() - readAt)), function() waiting = nil; ns.Safe("who's online", W.Refresh) end)
end)

-- /wx online: the same list in the chat
function W.Command()
    Ask()
    W.Read()
    local g, f = Count()
    ns.Print((#list > 0 and ("%d in your guild and %d %s are online with WatchX"):format(g, f, f == 1 and "friend" or "friends")
        or "No one in your guild or on your friends list is online with WatchX")
        .. (W.others > 0 and (" |cffaaaaaa(" .. W.others .. " online without it)|r") or "") .. ".")
    for i, e in ipairs(list) do
        if i > 40 then ns.Print("  And " .. (#list - 40) .. " more." .. (Opt("whoButton") and " The Who's online button on the world map lists them all." or "")) break end
        local r, gg, b = NameRGB(e.cls)
        local _, how = W.Where(e, true)
        ns.Print(("  |cff%02x%02x%02x%s|r%s, |cffaaaaaa%s%s|r."):format(r * 255, gg * 255, b * 255, Shown(Short(e.name)),
            e.lvl and (", level " .. e.lvl) or "", e.zone or "?", how == "dot" and " (a dot on your map)" or ""))
    end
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
    sub:SetText("Guild members who run WatchX as dots on your map, and you on theirs")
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
    check("Guild on the map", "See guild members who run WatchX on your map, and they see you. Off means neither", "guildMap",
        function() ns.Safe("guild map", G.Apply) end)
    check("Share my position", "Your guild sees where you are. Turn it off to hide and still see theirs",
        "guildShare", function() ns.SetGuildShare(Opt("guildShare")) end)
    check("On the minimap too", "Small dots for the ones near you", "guildMini", function() ns.Safe("guild map", G.PlaceAll) end)
    check("Names on the world map", "Their name under each dot", "guildNames", function() ns.Safe("guild map", G.PlaceAll) end)
    check("Who's online on the map", "A world map button listing guild and friends online with WatchX",
        "whoButton", function() ns.Safe("who's online", G.Who.Button) end)
    y = y - 8
    local head = ns.SectionHead(page, L, y, "SHARING NOW")
    y = y - 22
    local list = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    list:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    list:SetWidth(600)
    list:SetJustifyH("LEFT")
    list:SetSpacing(3)
    local how = ns.SectionHead(page, L, y, "HOW IT WORKS")   -- (put under the list as it grows: the refresh)
    local help = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    help:SetWidth(600)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    local A = ns.C.accent
    local a = ("|cff%02x%02x%02x"):format(A[1] * 255, A[2] * 255, A[3] * 255)   -- (the commands in the look's accent)
    help:SetText(table.concat({
        "WatchX sends your position to your guild, and only members who run WatchX get it. It goes out when you move "
            .. "(at most every 3 seconds) and every 30 seconds otherwise. Theirs reaches you the same way.",
        "Nothing is sent from inside a dungeon, raid or battleground. Your dot leaves their maps until you're out again.",
        "Rather not be seen? Turn off Share my position. Your dot leaves their maps and you still see theirs.",
        "Members in your party or raid get no WatchX dot, as the game already shows them.",
        "Hover a dot to see who it is, their level, class and zone. Dots on the same spot share one tooltip.",
        "Who's online is a button on the world map. It lists everyone in your guild and on your friends list who is "
            .. "online and runs WatchX, with their zone, and you can search for a name or zone. Click a name and the map "
            .. "turns to them and their dot pulses. For a friend outside your guild it shows the zone the game gives. "
            .. "Right-click a name to whisper. Click outside the list to close it.",
        a .. "/wx guild|r lists who is sharing and where, " .. a .. "/wx guild hide|r or " .. a .. "show|r hides or shows "
            .. "your own dot, and " .. a .. "/wx online|r lists who's online.",
    }, "\n"))
    function ns.RefreshGuildMapPage()
        if not page:IsShown() then return end
        for _, fn in ipairs(refresh) do fn() end
        local names = {}
        for name in pairs(members) do names[#names + 1] = name end
        table.sort(names)
        local lines = {}
        if not Wanted() then lines[1] = "|cff999999Guild on the map is off.|r"
        elseif Call(IsInGuild) ~= true then lines[1] = "|cff999999You're not in a guild.|r"
        elseif #names == 0 then lines[1] = "|cff999999No one yet. Guild members with WatchX show up when they're online and outside instances.|r" end
        for i, name in ipairs(names) do
            if i > 14 then lines[#lines + 1] = "|cff999999" .. (#names - 14) .. " more, type /wx guild to see them all|r" break end
            local mb = members[name]
            local r, g, b = ClassRGB(mb.cls)
            lines[#lines + 1] = ("|cff%02x%02x%02x%s|r  |cffaaaaaa%s, %s|r"):format(r * 255, g * 255, b * 255, Shown(name),
                ZoneName(mb.m) or "?", Ago(mb.t))
        end
        list:SetText(table.concat(lines, "\n"))
        local h = #lines * 15 + 6
        how:ClearAllPoints()
        how:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - h - 22)
        help:ClearAllPoints()
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - h - 44)
        -- as tall as what's on it (the last card ends with the text)
        page.contentH = -(y - h - 44) + math.max(120, ns.TextH(help) or 220) + 28
        page:SetHeight(page.contentH)
        ns.PageCards(page)
    end
    page:SetScript("OnShow", ns.RefreshGuildMapPage)
    page.contentH = 740
    ns.AddTab("guildmap", page, true)
end
