-- Chat: your whispers, your guild's chat and your friends in one window. On the left: your guild on top, then who
-- you've whispered with – the newest first, a dot for one not read yet, KOS / Good / Avoid by the name, the last line
-- under it – then your friends (online first). On the right: the talk, each line with its time, a line to write in at
-- the bottom (Enter sends it: a whisper, or to your guild). Emoji: :) :D <3 :fire: … as pictures (and the picker
-- by the line). An icon on screen to open it, with how many are new; a small note on screen for a new whisper (click
-- it: the window), with a sound if you pick one – never a sound in a fight. Kept a month (or a week, 3 months,
-- always), the last 200 lines with each one; one for each character (WatchXDB.whispers["Name-Realm"]) – through
-- Start over, out of the profiles.  /wx w
-- They stay in the game's chat too: this is a second place for them, not instead.
local _, ns = ...
local W = {}
ns.Whispers = W

local function db() return ns.db end
local function Opt(k, def) local d = db() if not d or d[k] == nil then return def end return d[k] end
local function Plain(v)
    if issecretvalue and v ~= nil and issecretvalue(v) then return nil end
    return v
end
local function Now() return (time and time()) or 0 end
local function Fight() return InCombatLockdown and InCombatLockdown() and true or false end
local function Date(fmt, t) return date and tostring(date(fmt, t)) or "" end

W.LINES = 200       -- kept with each one
W.GUILD_LINES = 300 -- of your guild's chat
W.PEOPLE = 100      -- this many talks at most (the oldest go)
W.NOTE_SEC = 6      -- the note on screen this long
W.GUILD = "#guild"  -- (your guild's chat on the left: its key)
W.ICON = "Interface\\Icons\\INV_Letter_15"
W.KEEP = { { "week", "A week", 7 }, { "month", "A month", 30 }, { "3months", "3 months", 90 }, { "always", "Always" } }
ns.SOUND_DEFAULTS = ns.SOUND_DEFAULTS or {}
ns.SOUND_DEFAULTS.whispers = "off"   -- (the game plays its own for a whisper)

function W.On() return Opt("whispersOn", true) ~= false end
function W.GuildOn() return Opt("whispersGuild", true) ~= false end
-- how many days they're kept (nil: always)
function W.Days()
    local v = Opt("whispersKeep", "month")
    for _, o in ipairs(W.KEEP) do if o[1] == v then return o[3] end end
    return 30
end

-- ---------------------------------------------------------------- emoji
-- Twemoji's pictures (Media/Emoji, CC-BY 4.0): what you type (:) <3 :fire:) – or the emoji itself, sent from
-- elsewhere – shown as the picture. What you send stays the words: others read ":)" in their chat.
W.EMOJI = {
    { "1f642", ":)", ":-)" }, { "1f600", ":D", ":-D" }, { "1f602", "xD", "XD", ":lol:" }, { "1f923", ":rofl:" },
    { "1f609", ";)", ";-)" }, { "1f61b", ":P", ":p", ":-P", ":-p" }, { "1f60a", "^^", ":blush:" }, { "1f60d", ":love:" },
    { "1f60e", ":cool:" }, { "1f914", ":think:", ":hmm:" }, { "1f62e", ":O", ":o", ":-O" }, { "1f641", ":(", ":-(" },
    { "1f622", ":'(", ":cry:" }, { "1f620", ">:(", ":angry:" }, { "1f634", ":zzz:", "zzz" }, { "1f926", ":facepalm:" },
    { "1f973", ":party:" }, { "2764", "<3", ":heart:" }, { "1f44d", ":+1:", "(y)", ":thumbsup:" }, { "1f44e", ":-1:", "(n)" },
    { "1f44b", ":wave:", "o/" }, { "1f44f", ":clap:" }, { "1f64f", ":pray:", ":ty:" }, { "1f525", ":fire:" },
    { "1f480", ":skull:" }, { "2694", ":pvp:", ":swords:" }, { "1f6e1", ":shield:" }, { "1f4b0", ":gold:", ":money:" },
    { "2b50", ":star:" }, { "1f3c6", ":gg:", ":trophy:" }, { "1f37a", ":beer:" }, { "1f440", ":eyes:" },
}
W.EMOJI_PATH = "Interface\\AddOns\\WatchX\\Media\\Emoji\\"
local function U8(cp)
    if cp < 0x80 then return string.char(cp) end
    if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40) end
    if cp < 0x10000 then return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40) end
    return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40, 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end
local CODE, UNI = {}, {}
function W.EmojiTex(cp, size) return ("|T%s%s:%d:%d|t"):format(W.EMOJI_PATH, cp, size or 16, size or 16) end
for _, e in ipairs(W.EMOJI) do
    local tex = W.EmojiTex(e[1])
    for i = 2, #e do CODE[e[i]] = tex end
    UNI[#UNI + 1] = { U8(tonumber(e[1], 16)), tex }
end
-- the words of a line, emoji as pictures (and the game's {star} {skull} marks as its own)
function W.Pretty(s)
    if type(s) ~= "string" then return s end
    if C_ChatInfo and C_ChatInfo.ReplaceIconAndGroupExpressions then
        local ok, r = pcall(C_ChatInfo.ReplaceIconAndGroupExpressions, s)
        if ok and type(r) == "string" then s = r end
    end
    s = s:gsub("%S+", function(tok)
        if CODE[tok] then return CODE[tok] end
        local core, tail = tok:match("^(.-)([%.,!%?]+)$")   -- (":)!" – the sign after it kept)
        if core and CODE[core] then return CODE[core] .. tail end
    end)
    if s:find("[\226\240]") then   -- (an emoji sent from elsewhere: its bytes)
        for _, u in ipairs(UNI) do s = s:gsub(u[1], u[2]) end
        s = s:gsub("\239\184\143", "")   -- (the "as a picture" mark after one)
    end
    return s
end

-- ---------------------------------------------------------------- what's kept: this character's
function W.Key() return ns.CharKey and ns.CharKey() or "?" end
function W.Store()
    local d = db()
    if not d then return nil end
    local key = W.Key()
    if key:sub(1, 1) == "?" then return nil end   -- (its name not readable yet)
    if type(d.whispers) ~= "table" then d.whispers = {} end
    local me = d.whispers[key]
    if type(me) ~= "table" then me = {}; d.whispers[key] = me end
    if type(me.talks) ~= "table" then
        local talks = {}
        for k, c in pairs(me) do   -- (the first build kept the talks right here)
            if type(c) == "table" and type(c.lines) == "table" and k ~= "guild" then talks[k] = c; me[k] = nil end
        end
        me.talks = talks
    end
    if type(me.guild) ~= "table" or type(me.guild.lines) ~= "table" then me.guild = { lines = {}, unread = 0 } end
    return me
end
function W.All() local me = W.Store() return me and me.talks end
function W.GuildLog() local me = W.Store() return me and me.guild end
-- the name as the game gives it ("Kari-Heal", or with the realm after) -> "Kari Heal"
function W.Show(who)
    local s = tostring(who or "?")
    s = s:match("^([^%-]+%-[^%-]+)%-") or s
    return (s:gsub("%-", " "))
end
local function Same(name) return (W.Show(name):gsub("%s+", "-"):lower()) end
-- their record in WatchX (KOS, Good, Avoid, a note, their class and level), if there is one
function W.Record(who)
    local d = db()
    if not (d and type(d.enemies) == "table" and type(who) == "string" and who ~= W.GUILD) then return nil end
    local k = W.Show(who):gsub("%s+", "-")
    if ns.ProperName then k = ns.ProperName(k) end
    return d.enemies[k], k
end
-- a talk with one (any way their name is written); make: a new one if there's none
function W.Find(who)
    local all = W.All()
    if not all or type(who) ~= "string" or who == "" or who == W.GUILD then return nil end
    if type(all[who]) == "table" then return all[who], who end
    local low = Same(who)
    for k, c in pairs(all) do
        if type(c) == "table" and Same(k) == low then return c, k end
    end
end
function W.Get(who, make)
    local c, k = W.Find(who)
    if c or not make then return c, k end
    local all = W.All()
    if not all or type(who) ~= "string" or who == W.GUILD then return nil end
    k = who:match("^%s*(.-)%s*$")
    if k == "" then return nil end
    if ns.ProperName then k = ns.ProperName(k) end
    k = k:gsub("%s+", "-")
    c = { lines = {}, last = Now(), unread = 0 }
    all[k] = c
    return c, k
end

-- the oldest lines off: before cut (a time), and more than max
local function Cut(list, cut, max)
    local n, drop = #list, 0
    if cut then while list[drop + 1] and (tonumber(list[drop + 1].t) or 0) < cut do drop = drop + 1 end end
    drop = math.max(drop, n - max)
    if drop <= 0 then return end
    for i = 1, n - drop do list[i] = list[i + drop] end
    for i = n - drop + 1, n do list[i] = nil end
end
-- as long as you keep them, 200 lines each, 100 talks
function W.Prune(now)
    local all = W.All()
    if not all then return end
    now = now or Now()
    local days = W.Days()
    local cut = days and (now - days * 86400) or nil
    local keys = {}
    for k, c in pairs(all) do
        if type(c) ~= "table" or type(c.lines) ~= "table" then all[k] = nil
        else
            Cut(c.lines, cut, W.LINES)
            -- (none left: gone – one opened and never written in, a day later)
            if #c.lines == 0 and (tonumber(c.last) or 0) < math.min(cut or now, now - 86400) then all[k] = nil
            else keys[#keys + 1] = k end
        end
    end
    if #keys > W.PEOPLE then
        table.sort(keys, function(a, b) return (all[a].last or 0) < (all[b].last or 0) end)
        for i = 1, #keys - W.PEOPLE do
            if keys[i] ~= W.sel then all[keys[i]] = nil end
        end
    end
    local g = W.GuildLog()
    if g then Cut(g.lines, cut, W.GUILD_LINES) end
end
-- every talk, the newest first
function W.List()
    local list = {}
    for k, c in pairs(W.All() or {}) do list[#list + 1] = { k = k, c = c } end
    table.sort(list, function(a, b)
        local x, y = a.c.last or 0, b.c.last or 0
        if x ~= y then return x > y end
        return a.k < b.k
    end)
    return list
end
-- whispers not read yet (your guild's chat not counted)
function W.Unread()
    local n = 0
    for _, c in pairs(W.All() or {}) do n = n + (tonumber(c.unread) or 0) end
    return n
end
-- KOS, Good or Avoid by their name
function W.Mark(k)
    if k == W.GUILD then return nil end
    local name = W.Show(k)
    if ns.Good and ns.Good(name) then return "|cff40ff40Good|r", "good" end
    if ns.Avoided and ns.Avoided(name) then return "|cffffa040Avoid|r", "avoid" end
    local r = W.Record(k)
    if r and r.kos then return "|cffff3030KOS|r", "kos" end
    return nil
end
local function ClassOfGuid(guid)
    if type(guid) ~= "string" or guid == "" or not GetPlayerInfoByGUID then return nil end
    local ok, _, cls = pcall(GetPlayerInfoByGUID, guid)
    cls = ok and Plain(cls)
    return type(cls) == "string" and cls:find("^%u+$") and cls or nil
end

-- a whisper in or out. mine: one you wrote; sys: the game's word (away, not online)
function W.Add(who, msg, mine, guid, sys)
    if not W.On() then return nil end
    who, msg, guid = Plain(who), Plain(msg), Plain(guid)
    if type(who) ~= "string" or who == "" or type(msg) ~= "string" or msg == "" then return nil end
    local c, k = W.Get(who, not sys)
    if not c then return nil end
    local now = Now()
    c.lines[#c.lines + 1] = { t = now, m = msg, me = mine or nil, sys = sys or nil }
    Cut(c.lines, nil, W.LINES)
    if not sys then c.last = now; c.to = who end   -- (the name as the game gave it: what a whisper back goes to)
    c.class = ClassOfGuid(guid) or c.class
    local open = W.Showing(k)
    if mine then c.unread = 0   -- (you wrote back: read)
    elseif not sys and not open then c.unread = (tonumber(c.unread) or 0) + 1 end
    if not mine and not sys then
        if not open then W.Note(k, msg) end
        W.Sound()
    end
    W.Changed()
    return c, k
end
-- a line in your guild's chat (yours too)
function W.AddGuild(who, msg, guid)
    if not (W.On() and W.GuildOn()) then return nil end
    who, msg, guid = Plain(who), Plain(msg), Plain(guid)
    if type(who) ~= "string" or who == "" or type(msg) ~= "string" or msg == "" then return nil end
    local g = W.GuildLog()
    if not g then return nil end
    local mine = ns.IsMe and ns.IsMe(who) and true or nil
    local t = Now()
    g.lines[#g.lines + 1] = { t = t, m = msg, w = who, me = mine }
    Cut(g.lines, nil, W.GUILD_LINES)
    g.last = t
    local cls = ClassOfGuid(guid)
    if cls then
        if type(g.cls) ~= "table" then g.cls = {} end
        g.cls[who] = cls
    end
    if not mine and not W.Showing(W.GUILD) then g.unread = (tonumber(g.unread) or 0) + 1 end
    W.Changed()
    return g
end

-- write: Enter in the window's line – to them, or to your guild
function W.Send(k, text)
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    if text == "" or type(k) ~= "string" or k == "" then return false end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if type(send) ~= "function" then return false end
    if k == W.GUILD then return (pcall(send, text, "GUILD")) end
    return (pcall(send, text, "WHISPER", nil, k))   -- (your line comes back from the game, as it went out)
end

-- a sound for a new one, if you picked one – not in a fight, one every 2 seconds at most
function W.Sound()
    if Fight() or not (ns.SoundChoice and ns.PlayChoice) then return false end
    local t = GetTime and GetTime() or 0
    if t - (W.soundAt or -99) < 2 then return false end
    local key = ns.SoundChoice("whispers")
    if key == "off" then return false end
    W.soundAt = t
    return ns.PlayChoice(key)
end

-- ---------------------------------------------------------------- your friends
local CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID", "DEATHKNIGHT", "MONK", "DEMONHUNTER", "EVOKER" }
local classOf
local function ClassFile(name)
    if type(name) ~= "string" or name == "" then return nil end
    if not classOf then
        classOf = {}
        for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE or false, LOCALIZED_CLASS_NAMES_FEMALE or false }) do
            if type(t) == "table" then for k, v in pairs(t) do classOf[v] = k end end
        end
    end
    if classOf[name] then return classOf[name] end
    local up = name:upper():gsub("%s+", "")
    for _, c in ipairs(CLASSES) do if c == up then return c end end
    return nil
end
-- your friends list (the game's), online first – asked again 5 seconds later at most
function W.Friends()
    local t = GetTime and GetTime() or 0
    if W.friends and t - (W.friendsAt or -99) < 5 then return W.friends end
    W.friendsAt = t
    local list = {}
    local F = C_FriendList
    if F and F.GetNumFriends and F.GetFriendInfoByIndex then
        local ok, n = pcall(F.GetNumFriends)
        n = ok and tonumber(Plain(n)) or 0
        for i = 1, n do
            local ok2, info = pcall(F.GetFriendInfoByIndex, i)
            local name = ok2 and type(info) == "table" and Plain(info.name)
            if type(name) == "string" and name ~= "" then
                list[#list + 1] = { name = name, online = Plain(info.connected) == true, level = tonumber(Plain(info.level)),
                    class = ClassFile(Plain(info.className)), area = Plain(info.area), afk = Plain(info.afk) == true,
                    dnd = Plain(info.dnd) == true }
            end
        end
    end
    table.sort(list, function(a, b)
        if a.online ~= b.online then return a.online end
        return a.name:lower() < b.name:lower()
    end)
    W.friends = list
    return list
end
function W.Friend(k)
    if type(k) ~= "string" or k == W.GUILD then return nil end
    local low = Same(k)
    for _, f in ipairs(W.Friends()) do if Same(f.name) == low then return f end end
end
-- what's on the left: your guild, the talks (newest first), then your friends you've no talk with (online first)
function W.Entries()
    local out = {}
    if W.GuildOn() and IsInGuild and IsInGuild() then out[#out + 1] = { kind = "guild", k = W.GUILD } end
    local have = {}
    for _, e in ipairs(W.List()) do
        out[#out + 1] = { kind = "talk", k = e.k, c = e.c }
        have[Same(e.k)] = true
    end
    if Opt("whispersFriends", true) ~= false then
        local fr, on = {}, 0
        for _, f in ipairs(W.Friends()) do
            if not have[Same(f.name)] then fr[#fr + 1] = f; if f.online then on = on + 1 end end
        end
        if #fr > 0 then
            out[#out + 1] = { kind = "head", text = "FRIENDS  |cff808080" .. on .. " online|r" }
            for _, f in ipairs(fr) do out[#out + 1] = { kind = "friend", k = f.name, f = f } end
        end
    end
    return out
end

-- ---------------------------------------------------------------- the window
local win, note, button, picker, noteLabel, buttonLabel
local WIDTH, PAD = 640, 12
local LIST_W, ROW_H, HEAD_H, FIT = 200, 34, 20, 11
local LIST_H = FIT * ROW_H
local HEIGHT = 40 + LIST_H + 12
local RX = PAD + LIST_W + 10            -- where the right side starts
local RW = WIDTH - RX - PAD             -- its width
W.top = 0

local function Kit() return ns.Kit end
local function Edge() return (ns.Kit and ns.Kit.EDGE) or { 0.8, 0.64, 0.3, 1 } end
local function Tex(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetColorTexture(r, g, b, a)
    return t
end
local function Color(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return c.r, c.g, c.b end
    return 1, 0.82, 0
end
local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
local function ClassOf(k, c)
    local r = W.Record(k)
    local f = W.Friend(k)
    return (c and c.class) or (f and f.class) or (r and r.class)
end
local function ClassName(cls) return cls and ((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls) or nil end
-- "21:40" today, "Yesterday", "8 Dec" before
function W.When(t, now)
    now = now or Now()
    t = tonumber(t) or 0
    local day = Date("%Y-%m-%d", t)
    if day == Date("%Y-%m-%d", now) then return Date("%H:%M", t) end
    if day == Date("%Y-%m-%d", now - 86400) then return "Yesterday" end
    return (Date("%d %b", t):gsub("^0", ""))
end
local function ChatColor(kind, def)
    local c = ChatTypeInfo and ChatTypeInfo[kind]
    return c and { c.r or 1, c.g or 1, c.b or 1 } or def
end
local function GuildName()
    local ok, g = pcall(GetGuildInfo, "player")
    g = ok and Plain(g)
    return type(g) == "string" and g ~= "" and g or "Guild"
end

function W.Showing(k)
    return win and win:IsShown() and k ~= nil and W.sel == k and true or false
end

-- the day apart, before its first line ("— Yesterday —")
local function Lines(f, lines, each)
    local lastDay
    local today = Date("%Y-%m-%d", Now())
    for _, l in ipairs(lines) do
        local day = Date("%Y-%m-%d", l.t)
        if day ~= lastDay then
            if lastDay or today ~= day then
                f.msg:AddMessage("|cff707070— " .. (day == today and "Today" or W.When(l.t)) .. " —|r", 1, 1, 1)
            end
            lastDay = day
        end
        each(l, "|cff808080" .. Date("%H:%M", l.t) .. "|r  ")
    end
end

-- the talk on the right, again
local function PaintTalk()
    local f = win
    local k = W.sel
    f.msg:Clear()
    local has = k ~= nil
    f.head:SetShown(has); f.sub:SetShown(has); f.input:SetShown(has); f.smile:SetShown(has)
    f.empty:SetShown(not has)
    for _, b in ipairs(f.buttons) do b:SetShown(has and k ~= W.GUILD) end
    if not has then return end
    if k == W.GUILD then
        local g = W.GuildLog() or { lines = {} }
        f.head:SetText("|cff40ff40" .. GuildName() .. "|r")
        local okN, total, online = pcall(GetNumGuildMembers)
        online = okN and tonumber(Plain(online)) or nil
        f.sub:SetText("Your guild's chat" .. (online and ("  ·  " .. online .. " online") or ""))
        f.input.hint:SetText("Write to your guild – Enter sends it")
        local col, cls = ChatColor("GUILD", { 0.25, 1, 0.25 }), g.cls or {}
        Lines(f, g.lines, function(l, stamp)
            local who = l.me and "|cffffd100You|r" or (Hex(Color(cls[l.w])) .. (W.Show(l.w):match("^(%S+)") or "?") .. "|r")
            f.msg:AddMessage(stamp .. who .. ": " .. W.Pretty(l.m), col[1], col[2], col[3])
        end)
        if #g.lines == 0 then f.msg:AddMessage("|cff808080Nothing said in your guild since you came on – what's said shows here.|r", 1, 1, 1) end
        if f.msg.ScrollToBottom then f.msg:ScrollToBottom() end
        return
    end
    local c = W.Find(k)
    local fr = W.Friend(k)
    local cls = ClassOf(k, c)
    local r, g, b = Color(cls)
    local mark = W.Mark(k)
    f.head:SetText(Hex(r, g, b) .. W.Show(k) .. "|r" .. (mark and ("  " .. mark) or ""))
    local rec = W.Record(k)
    local bits = {}
    local lvl = (fr and fr.online and fr.level) or (rec and tonumber(rec.level))
    if lvl and lvl > 0 then bits[#bits + 1] = "Level " .. lvl end
    if cls then bits[#bits + 1] = ClassName(cls) end
    if fr then
        if not fr.online then bits[#bits + 1] = "|cff999999Friend, offline|r"
        elseif fr.area and fr.area ~= "" then bits[#bits + 1] = fr.area end
    end
    if rec and rec.note then bits[#bits + 1] = "|cffffff99" .. rec.note .. "|r" end
    f.sub:SetText(table.concat(bits, "  ·  "))
    f.card:SetEnabled(rec ~= nil and ns.ShowPlayerCard ~= nil)
    ns.Kit.SetText(f.good, (rec and rec.good) and "|cffa0ffa0Off Good|r" or "|cff40ff40Good|r")
    f.input.hint:SetText("Write to " .. (W.Show(k):match("^(%S+)") or "them") .. " – Enter sends it")
    local them, me = ChatColor("WHISPER", { 1, 0.5, 1 }), ChatColor("WHISPER_INFORM", { 1, 0.5, 1 })
    local nameHex = Hex(r, g, b)
    local first = W.Show(k):match("^(%S+)") or "?"
    Lines(f, c and c.lines or {}, function(l, stamp)
        if l.sys then f.msg:AddMessage(stamp .. "|cffa0a0a0" .. l.m .. "|r", 1, 1, 1)
        elseif l.me then f.msg:AddMessage(stamp .. "|cffffd100You:|r " .. W.Pretty(l.m), me[1], me[2], me[3])
        else f.msg:AddMessage(stamp .. nameHex .. first .. ":|r " .. W.Pretty(l.m), them[1], them[2], them[3]) end
    end)
    if not (c and #c.lines > 0) then f.msg:AddMessage("|cff808080No whispers with " .. first .. " yet – write below.|r", 1, 1, 1) end
    if f.msg.ScrollToBottom then f.msg:ScrollToBottom() end
end

-- the list on the left, again: each one its row, a heading thinner
local function PaintList(entries)
    local f = win
    W.top = math.max(0, math.min(W.top, #entries - FIT))
    local now = Now()
    local y, used = 0, 0
    for i = W.top + 1, #entries do
        local e = entries[i]
        local h = e.kind == "head" and HEAD_H or ROW_H
        if y + h > LIST_H then break end
        used = used + 1
        local row = f.rows[used]
        if not row then break end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", f.left, "TOPLEFT", 0, -y)
        row:SetHeight(h)
        row.k, row.kind = e.k, e.kind
        row.hl:SetShown(e.kind ~= "head")
        row.sel:SetShown(e.kind ~= "head" and e.k == W.sel)
        row.dot:Hide()
        row.mark:SetText(""); row.when:SetText(""); row.prev:SetText("")
        if e.kind == "head" then
            row.name:SetText(e.text)
            local ed = Edge()
            row.name:SetTextColor(ed[1], ed[2], ed[3])
            row.name:SetFontObject(GameFontNormalSmall)
        else
            row.name:SetFontObject(GameFontNormal)
        end
        if e.kind == "guild" then
            local g = W.GuildLog() or { lines = {} }
            row.name:SetText(GuildName())
            row.name:SetTextColor(0.25, 1, 0.25)
            local last = g.lines[#g.lines]
            row.when:SetText(last and W.When(last.t, now) or "")
            row.prev:SetText(last and W.Pretty((last.me and "You" or (W.Show(last.w):match("^(%S+)") or "?")) .. ": " .. tostring(last.m)) or "Your guild's chat")
            local n = tonumber(g.unread) or 0
            row.dot:SetTexture("Interface\\COMMON\\Indicator-Yellow"); row.dot:SetShown(n > 0)
            row.mark:SetText(n > 0 and ("|cffffd100" .. (n > 99 and "99+" or n) .. "|r") or "")
            row.prev:SetTextColor(n > 0 and 0.95 or 0.55, n > 0 and 0.95 or 0.55, n > 0 and 0.95 or 0.55)
        elseif e.kind == "talk" then
            local c = e.c
            local fr = W.Friend(e.k)
            local r, g, b = Color(ClassOf(e.k, c))
            row.name:SetText(W.Show(e.k))
            row.name:SetTextColor(r, g, b)
            row.mark:SetText(W.Mark(e.k) or "")
            row.when:SetText(W.When(c.last, now))
            local last = c.lines[#c.lines]
            row.prev:SetText(last and W.Pretty((last.me and "You: " or "") .. tostring(last.m)) or "–")
            local unread = (tonumber(c.unread) or 0) > 0
            if unread then row.dot:SetTexture("Interface\\COMMON\\Indicator-Yellow"); row.dot:Show()
            elseif fr and fr.online then row.dot:SetTexture("Interface\\COMMON\\Indicator-Green"); row.dot:Show() end
            if unread then row.prev:SetTextColor(0.95, 0.95, 0.95) else row.prev:SetTextColor(0.55, 0.55, 0.55) end
        elseif e.kind == "friend" then
            local fr = e.f
            row.name:SetText(W.Show(fr.name))
            if fr.online then
                row.name:SetTextColor(Color(fr.class))
                row.dot:SetTexture("Interface\\COMMON\\Indicator-Green"); row.dot:Show()
                row.prev:SetText(((fr.level and fr.level > 0) and ("Level " .. fr.level) or "Online") .. ((fr.area and fr.area ~= "") and ("  ·  " .. fr.area) or ""))
                row.mark:SetText(fr.afk and "|cffffd100AFK|r" or fr.dnd and "|cffff8040DND|r" or W.Mark(fr.name) or "")
            else
                row.name:SetTextColor(0.5, 0.5, 0.5)
                row.prev:SetText("Offline")
                row.mark:SetText(W.Mark(fr.name) or "")
            end
            row.prev:SetTextColor(0.55, 0.55, 0.55)
        end
        row:Show()
        y = y + h
    end
    for i = used + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].k = nil end
    f.none:SetShown(#entries == 0)
    local n = W.Unread()
    f.count:SetText(n > 0 and ("|cffffd100" .. n .. " new|r") or "")
end

function W.Paint()
    W.RefreshButton()
    if not (win and win:IsShown()) then return end
    local entries = W.Entries()
    if W.sel and W.sel ~= W.GUILD and not W.Find(W.sel) and not W.Friend(W.sel) then W.sel = nil end
    if W.sel == W.GUILD and not (W.GuildOn() and IsInGuild and IsInGuild()) then W.sel = nil end
    if not W.sel then   -- (the first with something new, else the first)
        for _, e in ipairs(entries) do
            if e.kind == "talk" and (tonumber(e.c.unread) or 0) > 0 then W.sel = e.k break end
        end
        if not W.sel then   -- (the newest talk, else your guild)
            for _, e in ipairs(entries) do if e.kind == "talk" then W.sel = e.k break end end
        end
        if not W.sel and entries[1] and entries[1].kind == "guild" then W.sel = W.GUILD end
    end
    if W.sel == W.GUILD then local g = W.GuildLog(); if g then g.unread = 0 end
    elseif W.sel then local c = W.Find(W.sel); if c then c.unread = 0 end end
    PaintList(entries)
    PaintTalk()
    W.RefreshButton()
end
-- something changed: the window again a moment later (once, however much changed); the icon's number now
function W.Changed()
    W.RefreshButton()
    if not (win and win:IsShown()) or W.soon then return end
    W.soon = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.1, function() W.soon = nil; ns.Safe("whispers", W.Paint) end)
    else W.soon = nil; W.Paint() end
end

local function RowTip(self)
    if not self.k or self.kind == "head" then return end
    if self.kind == "guild" then ns.Kit.Tip(self, GuildName(), "Your guild's chat – click: read it, write to them") return end
    ns.Kit.Tip(self, W.Show(self.k), W.Mark(self.k),
        self.kind == "talk" and "Click: the talk  ·  Right-click: forget it" or "A friend – click: write to them")
end
-- the emoji to pick: click one – its words in the line
local function BuildPicker(f)
    local p = CreateFrame("Frame", "WatchXEmojiPicker", f)
    picker = p
    local COLS, CELL = 8, 26
    p:SetSize(COLS * CELL + 12, math.ceil(#W.EMOJI / COLS) * CELL + 12)
    p:SetFrameStrata("DIALOG")
    p:EnableMouse(true)
    Kit().Flat(p, 0.97)
    for i, e in ipairs(W.EMOJI) do
        local b = CreateFrame("Button", nil, p)
        b:SetSize(CELL, CELL)
        b:SetPoint("TOPLEFT", p, "TOPLEFT", 6 + ((i - 1) % COLS) * CELL, -6 - math.floor((i - 1) / COLS) * CELL)
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetSize(20, 20)
        t:SetPoint("CENTER")
        t:SetTexture(W.EMOJI_PATH .. e[1])
        Tex(b, "HIGHLIGHT", 1, 1, 1, 0.12):SetAllPoints()
        b.code = e[2]
        b:SetScript("OnClick", function(self)
            local box = f.input
            local cur = box:GetText() or ""
            if box.Insert then box:Insert(((cur ~= "" and not cur:find("%s$")) and " " or "") .. self.code .. " ")
            else box:SetText(cur .. ((cur ~= "" and not cur:find("%s$")) and " " or "") .. self.code .. " ") end
            p:Hide()
            box:SetFocus()
        end)
        b:SetScript("OnEnter", function(self) ns.Kit.Tip(self, W.EmojiTex(e[1], 20) .. "  " .. table.concat(e, "  ", 2)) end)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
    p:SetPoint("BOTTOMRIGHT", f.smile, "TOPRIGHT", 0, 4)
    p:Hide()
    return p
end
local function Build()
    local K = Kit()
    local f = CreateFrame("Frame", "WatchXWhispers", UIParent)
    win = f
    f:SetSize(WIDTH, HEIGHT)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "whispersPoint")
    end)
    K.LoadPoint(f, "whispersPoint", { "CENTER", "CENTER", 0, 60 })
    K.Window(f, "Chat")
    tinsert(UISpecialFrames, "WatchXWhispers")   -- (Esc shuts it)
    K.CloseX(f)
    f:SetScript("OnShow", function() W.Paint() end)
    f:SetScript("OnHide", function() if picker then picker:Hide() end; W.RefreshButton() end)
    f.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -34, -16)
    local e = Edge()
    -- the left: your guild, who, your friends
    local left = CreateFrame("Frame", nil, f)
    f.left = left
    left:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -40)
    left:SetSize(LIST_W, LIST_H)
    Tex(left, "BACKGROUND", 0, 0, 0, 0.25):SetAllPoints()
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel", function(_, d) W.top = math.max(0, W.top - d * 2); PaintList(W.Entries()) end)
    local line = Tex(f, "BORDER", e[1], e[2], e[3], 0.3)
    line:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + LIST_W + 4, -40)
    line:SetSize(1, LIST_H)
    f.rows = {}
    for i = 1, math.ceil(LIST_H / HEAD_H) do
        local row = CreateFrame("Button", nil, left)
        row:SetSize(LIST_W, ROW_H)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.sel = Tex(row, "BACKGROUND", e[1], e[2], e[3], 0.18)
        row.sel:SetAllPoints()
        row.hl = Tex(row, "HIGHLIGHT", 1, 1, 1, 0.06)
        row.hl:SetAllPoints()
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetSize(12, 12)
        row.dot:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -4)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 16, -4)
        row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
        row.when = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.when:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
        row.mark = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.mark:SetPoint("RIGHT", row.when, "LEFT", -6, 0)
        row.name:SetPoint("RIGHT", row.mark, "LEFT", -4, 0)
        row.prev = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.prev:SetPoint("TOPLEFT", row, "TOPLEFT", 16, -19)
        row.prev:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.prev:SetJustifyH("LEFT"); row.prev:SetWordWrap(false)
        row:SetScript("OnClick", function(self, button)
            if not self.k or self.kind == "head" then return end
            if button == "RightButton" then
                if self.kind == "talk" then StaticPopup_Show("WATCHX_WHISPERS_FORGET", W.Show(self.k), nil, self.k) end
                return
            end
            W.sel = self.k
            W.Paint()
            if self.kind == "friend" and f.input.SetFocus then f.input:SetFocus() end
        end)
        row:SetScript("OnEnter", RowTip)
        row:SetScript("OnLeave", GameTooltip_Hide)
        row:Hide()
        f.rows[i] = row
    end
    f.none = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.none:SetPoint("TOPLEFT", left, "TOPLEFT", 8, -10)
    f.none:SetWidth(LIST_W - 16)
    f.none:SetJustifyH("LEFT")
    f.none:SetText("No whispers yet, no friends on your list.")
    -- the right: the talk
    f.head = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.head:SetPoint("TOPLEFT", f, "TOPLEFT", RX, -42)
    f.head:SetJustifyH("LEFT"); f.head:SetWordWrap(false)
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -3)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.sub:SetJustifyH("LEFT"); f.sub:SetWordWrap(false)
    f.invite = K.Button(f, "|cff40ff40Invite|r", 56, 20, function()
        local inv = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
        local c = W.sel and W.Find(W.sel)
        if inv and W.sel then pcall(inv, c and c.to or W.sel) end
    end)
    f.card = K.Button(f, "Card", 50, 20, function()
        local rec, key = W.Record(W.sel)
        if rec and ns.ShowPlayerCard then ns.ShowPlayerCard(key) end
    end)
    f.good = K.Button(f, "Good", 66, 20, function()
        if not (W.sel and ns.SetGood) then return end
        local rec = W.Record(W.sel)
        ns.SetGood(W.Show(W.sel), not (rec and rec.good))
        W.Paint()
    end)
    f.good:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -44)
    f.card:SetPoint("RIGHT", f.good, "LEFT", -4, 0)
    f.invite:SetPoint("RIGHT", f.card, "LEFT", -4, 0)
    f.head:SetPoint("RIGHT", f, "RIGHT", -(PAD + 190), 0)
    f.buttons = { f.invite, f.card, f.good }
    local sep = Tex(f, "BORDER", e[1], e[2], e[3], 0.3)
    sep:SetPoint("TOPLEFT", f, "TOPLEFT", RX, -78)
    sep:SetSize(RW, 1)
    local msg = CreateFrame("ScrollingMessageFrame", nil, f)
    msg:SetPoint("TOPLEFT", f, "TOPLEFT", RX, -84)
    msg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 42)
    msg:SetFontObject(ChatFontNormal or GameFontHighlight)
    msg:SetJustifyH("LEFT")
    msg:SetFading(false)
    msg:SetMaxLines(W.GUILD_LINES + 60)
    msg:SetHyperlinksEnabled(true)
    msg:SetScript("OnHyperlinkClick", function(self, link, text, button)
        if SetItemRef then pcall(SetItemRef, link, text, button, self) end
    end)
    msg:EnableMouseWheel(true)
    msg:SetScript("OnMouseWheel", function(self, d)
        if d > 0 then self:ScrollUp() else self:ScrollDown() end
    end)
    f.msg = msg
    local input = CreateFrame("EditBox", "WatchXWhispersInput", f, "InputBoxTemplate")
    input:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", RX + 6, 12)
    input:SetSize(RW - 36, 22)
    input:SetAutoFocus(false)
    input:SetMaxLetters(255)
    input.hint = input:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    input.hint:SetPoint("LEFT", input, "LEFT", 2, 0)
    input.hint:SetText("Write here – Enter sends it")
    input:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    input:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    input:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    input:SetScript("OnEnterPressed", function(self)
        local text = self:GetText()
        local c = W.sel and W.Find(W.sel)
        if W.Send(c and c.to or W.sel, text) then self:SetText("") end
        self:ClearFocus()
    end)
    f.input = input
    -- the emoji: a smile by the line – the picker
    local smile = CreateFrame("Button", nil, f)
    smile:SetSize(24, 24)
    smile:SetPoint("LEFT", input, "RIGHT", 4, 0)
    smile.icon = smile:CreateTexture(nil, "ARTWORK")
    smile.icon:SetSize(20, 20)
    smile.icon:SetPoint("CENTER")
    smile.icon:SetTexture(W.EMOJI_PATH .. "1f642")
    Tex(smile, "HIGHLIGHT", 1, 1, 1, 0.15):SetAllPoints()
    smile:SetScript("OnClick", function() local p = picker or BuildPicker(f); p:SetShown(not p:IsShown()) end)
    smile:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Emoji", "Click: pick one – or type :) :D <3 :fire: …", "Others read the words in their chat") end)
    smile:SetScript("OnLeave", GameTooltip_Hide)
    f.smile = smile
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.empty:SetPoint("TOPLEFT", f, "TOPLEFT", RX + 4, -50)
    f.empty:SetWidth(RW - 8)
    f.empty:SetJustifyH("LEFT")
    f.empty:SetText("When someone whispers you, or you them, the talk is here.\n\n"
        .. "|cffffd100/wx w Name|r – write to someone")
    f:Hide()
end

function W.Open(who)
    if not win then Build() end
    if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end   -- (who's online, fresh)
    W.friendsAt = nil
    if type(who) == "string" and who ~= "" then
        if who == W.GUILD then W.sel = W.GUILD
        else
            local _, k = W.Get(who, true)
            W.sel = k or W.sel
        end
    end
    win:Show()
    if win.Raise then win:Raise() end
    W.Paint()
    if type(who) == "string" and who ~= "" and win.input and win.input.SetFocus then win.input:SetFocus() end
end
function W.Toggle()
    if win and win:IsShown() then win:Hide() return end
    W.Open()
end
function W.Window() return win end

-- (only a key of the game's own table: StaticPopupDialogs itself written anew is the game's no longer – tainted,
-- Esc then blocked from stopping a cast)
StaticPopupDialogs["WATCHX_WHISPERS_FORGET"] = {
    text = "Forget the talk with %s?",
    button1 = YES, button2 = NO,
    OnAccept = function(_, k)
        local all = W.All()
        if all and k then all[k] = nil end
        if W.sel == k then W.sel = nil end
        W.Paint()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- ---------------------------------------------------------------- the icon on screen: click it, the window
function W.ButtonOn() return W.On() and Opt("whispersButton", true) ~= false end
local function BuildButton()
    local K = Kit()
    local b = CreateFrame("Button", "WatchXChatButton", UIParent)
    button = b
    b:SetSize(34, 34)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    b:SetMovable(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    K.Flat(b, 0.9)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 4, -4); b.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    b.icon:SetTexture(W.ICON)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    Tex(b, "HIGHLIGHT", 1, 1, 1, 0.15):SetAllPoints()
    -- how many new: a red badge on its corner
    b.badge = CreateFrame("Frame", nil, b)
    b.badge:SetSize(18, 18)
    b.badge:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
    b.badge:SetFrameLevel((b:GetFrameLevel() or 1) + 3)
    local dot = b.badge:CreateTexture(nil, "ARTWORK")
    dot:SetAllPoints()
    dot:SetTexture("Interface\\COMMON\\Indicator-Red")
    b.badge.text = b.badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.badge.text:SetPoint("CENTER", 0, 0)
    b.badge:Hide()
    if ns.MoveHover then ns.MoveHover(b) end
    b:SetScript("OnDragStart", function(self)
        if self.unlocked and not Fight() then self.dragging = true; self:StartMoving() end
    end)
    b:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "whispersButtonPoint")
    end)
    b:SetScript("OnMouseWheel", function(self, delta)
        if not self.unlocked or Fight() then return end
        K.Rescale(self, "whispersButtonScale", delta)
        K.SavePoint(self, "whispersButtonPoint")
        if buttonLabel then buttonLabel:Set(self, "|cffffd100Chat button|r (" .. math.floor((self:GetScale() or 1) * 100 + 0.5) .. "%)") end
    end)
    b:EnableMouseWheel(false)
    b:SetScript("OnClick", function(self, which)
        if self.unlocked then return end
        if which == "RightButton" then if ns.OpenWindow then ns.OpenWindow("whispers") end return end
        W.Toggle()
    end)
    b:SetScript("OnEnter", function(self)
        if self.unlocked then return end
        local n = W.Unread()
        ns.Kit.Tip(self, "Chat", n > 0 and ("|cffffd100" .. n .. " new whisper" .. (n == 1 and "" or "s") .. "|r") or nil,
            "Click: whispers, your guild, your friends  ·  Right-click: its settings")
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    K.LoadPoint(b, "whispersButtonPoint", { "BOTTOMLEFT", "BOTTOMLEFT", 8, 226 })
    b:SetScale(K.ClampScale(db() and db().whispersButtonScale))
    b:Hide()
end
-- shown (or not), and how many are new
function W.RefreshButton()
    if not db() or not ns.Kit then return end
    if not W.ButtonOn() then if button then button:Hide() end return end
    if not button then BuildButton() end
    local n = W.Unread()
    button.badge:SetShown(n > 0)
    button.badge.text:SetText(n > 9 and "9+" or tostring(n))
    button.icon:SetDesaturated(n == 0 and not (win and win:IsShown()))
    button.icon:SetAlpha((n > 0 or (win and win:IsShown())) and 1 or 0.8)
    button:Show()
end
function W.Button() return button end

-- ---------------------------------------------------------------- the note on screen for a new whisper
local function BuildNote()
    local K = Kit()
    local n = CreateFrame("Button", "WatchXWhisperNote", UIParent)
    note = n
    n:SetSize(280, 42)
    n:SetFrameStrata("HIGH")
    n:SetClampedToScreen(true)
    n:SetMovable(true)
    n:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    n:RegisterForDrag("LeftButton")
    K.Flat(n)
    n.edge = Tex(n, "BORDER", 1, 0.5, 1, 0.9)
    n.edge:SetPoint("TOPLEFT", 4, -4); n.edge:SetPoint("BOTTOMLEFT", 4, 4)
    n.edge:SetWidth(3)
    n.icon = n:CreateTexture(nil, "ARTWORK")
    n.icon:SetSize(28, 28)
    n.icon:SetPoint("LEFT", n, "LEFT", 11, 0)
    n.icon:SetTexture(W.ICON)
    n.head = n:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    n.head:SetPoint("TOPLEFT", n, "TOPLEFT", 46, -7)
    n.head:SetPoint("RIGHT", n, "RIGHT", -8, 0)
    n.head:SetJustifyH("LEFT"); n.head:SetWordWrap(false)
    n.text = n:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    n.text:SetPoint("TOPLEFT", n.head, "BOTTOMLEFT", 0, -3)
    n.text:SetPoint("RIGHT", n, "RIGHT", -8, 0)
    n.text:SetJustifyH("LEFT"); n.text:SetWordWrap(false)
    n.fade = n:CreateAnimationGroup()
    local a = n.fade:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(0.6)
    n.fade:SetScript("OnFinished", function() n:Hide() end)
    if ns.MoveHover then ns.MoveHover(n) end
    n:SetScript("OnDragStart", function(self)
        if self.sample and not Fight() then self.dragging = true; self:StartMoving() end
    end)
    n:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "whispersNotePoint")
    end)
    n:SetScript("OnMouseWheel", function(self, delta)
        if not self.sample or Fight() then return end
        K.Rescale(self, "whispersNoteScale", delta)
        K.SavePoint(self, "whispersNotePoint")
        if noteLabel then noteLabel:Set(self, "|cffffd100Whisper note|r (" .. math.floor((self:GetScale() or 1) * 100 + 0.5) .. "%)") end
    end)
    n:EnableMouseWheel(false)
    n:SetScript("OnClick", function(self, which)
        if self.sample then return end
        local k = self.k
        self:Hide()
        if which ~= "RightButton" then W.Open(k) end
    end)
    n:SetScript("OnEnter", function(self)
        if self.sample then return end
        ns.Kit.Tip(self, "Whisper", "Click: the chat window  ·  Right-click: away")
    end)
    n:SetScript("OnLeave", GameTooltip_Hide)
    n:Hide()
    K.LoadPoint(n, "whispersNotePoint", { "BOTTOMLEFT", "BOTTOMLEFT", 48, 222 })
    n:SetScale(K.ClampScale(db() and db().whispersNoteScale))
end
local function ShowNote(k, head, text)
    if not note then BuildNote() end
    note.k = k
    note.head:SetText(head)
    note.text:SetText(text)
    note.gen = (note.gen or 0) + 1
    if note.fade.Stop then note.fade:Stop() end
    note:SetAlpha(1)
    note:Show()
    if note.sample then return end
    local gen = note.gen
    local function Later()
        if not note or note.gen ~= gen or note.sample then return end
        if note.IsMouseOver and note:IsMouseOver() then C_Timer.After(2, Later) return end
        note.fade:Play()
        C_Timer.After(0.7, function() if note and note.gen == gen and not note.sample then note:Hide() end end)
    end
    if C_Timer and C_Timer.After then C_Timer.After(W.NOTE_SEC, Later) end
end
function W.Note(k, msg)
    if Opt("whispersNote", true) == false or not W.On() then return false end
    local c = W.Find(k)
    local r, g, b = Color(ClassOf(k, c))
    local mark = W.Mark(k)
    ShowNote(k, Hex(r, g, b) .. W.Show(k) .. "|r" .. (mark and ("  " .. mark) or "") .. "  |cff808080whispers|r", W.Pretty(msg))
    return true
end
function W.NoteFrame() return note end

-- Unlock bars: the icon and a sample note to move (the wheel: their size)
function ns.WhispersMove(on)
    if on then
        if not W.On() then return end
        local MakeLabel = ns.Kit and ns.Kit.MakeLabel
        if W.ButtonOn() then
            W.RefreshButton()
            button.unlocked = true
            button:EnableMouseWheel(true)
            if MakeLabel then
                buttonLabel = buttonLabel or MakeLabel("WatchXChatButtonLabel")
                buttonLabel:Set(button, "|cffffd100Chat button|r (" .. math.floor((button:GetScale() or 1) * 100 + 0.5) .. "%) · click it: whispers, your guild, your friends")
            end
        end
        if Opt("whispersNote", true) ~= false then
            if not note then BuildNote() end
            note.sample = true
            ShowNote(nil, "|cffffd100Kari Heal|r  |cff808080whispers|r", W.Pretty("see you at the gate in 5? :)"))
            note:EnableMouseWheel(true)
            if MakeLabel then
                noteLabel = noteLabel or MakeLabel("WatchXWhisperNoteLabel")
                noteLabel:Set(note, "|cffffd100Whisper note|r (" .. math.floor((note:GetScale() or 1) * 100 + 0.5) .. "%) · a new whisper shows here · click it: the window")
            end
        end
    else
        if button then
            if button.dragging then button.dragging = nil; button:StopMovingOrSizing() end
            button.unlocked = nil
            button:EnableMouseWheel(false)
        end
        if buttonLabel then buttonLabel:Hide() end
        if note then
            if note.dragging then note.dragging = nil; note:StopMovingOrSizing() end
            note:EnableMouseWheel(false)
            if note.sample then note.sample = nil; note:Hide() end
        end
        if noteLabel then noteLabel:Hide() end
        W.RefreshButton()
    end
end

-- ---------------------------------------------------------------- the game's events
local NOT_FOUND
local function NotFound(msg)
    if type(msg) ~= "string" or type(ERR_CHAT_PLAYER_NOT_FOUND_S) ~= "string" then return nil end
    if not NOT_FOUND then
        NOT_FOUND = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
    end
    return msg:match(NOT_FOUND)
end
local ev = CreateFrame("Frame")
W.ev = ev
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_AFK", "CHAT_MSG_DND",
    "CHAT_MSG_SYSTEM", "CHAT_MSG_GUILD", "FRIENDLIST_UPDATE", "GUILD_ROSTER_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
function W.OnEvent(e, msg, who, _, _, _, flag, _, _, _, _, _, guid)
    if not db() then return end
    if e == "CHAT_MSG_WHISPER" then
        local c = W.Add(who, msg, false, guid)
        if c and Plain(flag) == "GM" then c.gm = true end
    elseif e == "CHAT_MSG_WHISPER_INFORM" then W.Add(who, msg, true, guid)
    elseif e == "CHAT_MSG_GUILD" then W.AddGuild(who, msg, guid)
    elseif e == "CHAT_MSG_AFK" or e == "CHAT_MSG_DND" then
        msg = Plain(msg)
        if type(msg) == "string" then W.Add(who, (e == "CHAT_MSG_AFK" and "Away" or "Busy") .. (msg ~= "" and (": " .. msg) or ""), false, nil, true) end
    elseif e == "CHAT_MSG_SYSTEM" then
        local name = NotFound(Plain(msg))
        if name then W.Add(name, "Not online – your whisper didn't reach them", false, nil, true) end
    elseif e == "FRIENDLIST_UPDATE" then
        W.friendsAt = nil
        W.Changed()
    elseif e == "GUILD_ROSTER_UPDATE" then
        if W.sel == W.GUILD then W.Changed() end
    elseif e == "PLAYER_ENTERING_WORLD" then
        W.Prune()
        W.RefreshButton()
    end
end
ev:SetScript("OnEvent", function(_, ...) ns.Safe("whispers", W.OnEvent, ...) end)

-- ---------------------------------------------------------------- its page in the settings
function ns.BuildWhispersSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXWhispersOptions", UIParent)
    page:Hide()
    page:SetSize(640, 400)
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Chat")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("your whispers, your guild's chat and your friends in one window")
    local y = -50
    local function Switch(key, label, hint)
        local cb, _, h = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            if key == "whispersOn" and not self:GetChecked() and win then win:Hide() end
            if (key == "whispersOn" or key == "whispersNote") and not self:GetChecked() and note and not note.sample then note:Hide() end
            W.friendsAt = nil
            W.RefreshButton()
            W.Paint()
            if ns.PaintNav then ns.PaintNav() end
        end)
        cb.key = key
        y = y - h
        return cb
    end
    page.switches = {
        Switch("whispersOn", "Chat window", "your whispers kept in a window of their own – who, when, a line to write back, emoji  ·  /wx w"),
        Switch("whispersButton", "…an icon on screen to open it", "with how many whispers are new – move it with Unlock bars  ·  right-click it: here"),
        Switch("whispersNote", "…a note on screen for a new whisper", "who and what, a few seconds – click it: the window  ·  move it with Unlock bars"),
        Switch("whispersGuild", "…your guild's chat in it", "on top of the list: read what's said in your guild, write to them"),
        Switch("whispersFriends", "…your friends in it", "your friends list under the talks, online first – click one: write to them"),
    }
    y = y - 6
    local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
    lab:SetText("Keep them")
    local keep = K.Button(page, "", 150, 20)
    keep:SetPoint("TOPLEFT", page, "TOPLEFT", 210, y - 1)
    ns.PickButton(keep, "Keep the chat", W.KEEP, function() return Opt("whispersKeep", "month") end,
        function(v) db().whispersKeep = v end, function() W.Prune() end)
    local kh = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    kh:SetPoint("LEFT", keep, "RIGHT", 10, 0)
    kh:SetText("the last 200 lines with each one, 300 of your guild's")
    page.keep = keep
    y = y - 30
    page.sound = ns.SoundRow(page, L + 4, 210, y, "whispers", "Sound", "a new whisper – never in a fight (the game plays its own too)")
    y = y - 34
    local openB = K.Button(page, "Open the chat", 150, 24, function() W.Open() end)
    openB:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    page.open = openB
    y = y - 40
    local text = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    text:SetWidth(580)
    text:SetJustifyH("LEFT")
    text:SetText("They stay in the game's chat too. In the window: |cffffd100Invite|r, their |cffffd100Card|r, |cffffd100Good|r – "
        .. "KOS, Good and Avoid by their names. Right-click a name on the left: forget the talk.\n"
        .. "Emoji: " .. W.EmojiTex("1f642", 14) .. " :)  " .. W.EmojiTex("1f600", 14) .. " :D  " .. W.EmojiTex("2764", 14) .. " <3  "
        .. W.EmojiTex("1f44d", 14) .. " (y)  " .. W.EmojiTex("1f525", 14) .. " :fire:  … – or the smile by the line. Others read the words.\n"
        .. "|cffffd100/wx w|r – the window · |cffffd100/wx w Name|r – write to someone")
    page.contentH = -y + 90
    page:SetScript("OnShow", function()
        for _, cb in ipairs(page.switches) do cb:SetChecked(Opt(cb.key, true) ~= false) end
        if page.sound and page.sound.Paint then page.sound.Paint() end
        if keep.Paint then keep.Paint() end
    end)
    ns.AddTab("whispers", page, true)
end
