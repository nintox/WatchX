-- Chat: your whispers, your guild's chat and your friends in one window. On the left three tabs: Chats – your guild's
-- chat on top, then who you've whispered with (the newest first, how many new, KOS / Good / Avoid by the name, the last
-- line under it: theirs bright, yours grey, a gold dot while they wait for your answer); Guild – who's online in it; Friends – yours and your Battle.net friends, online first. On the right:
-- the talk, each line with its time, a line to write in at the bottom (Enter sends it: a whisper, or to your guild).
-- Any size (drag its corner), big at a click, as see-through as you like. Emoji: :) :D <3 :fire: … as pictures (and the picker
-- by the line). An icon on screen to open it, with how many are new; a small note on screen for a new whisper (click
-- it: the window), with a sound if you pick one – never a sound in a fight. Kept a month (or a week, 3 months,
-- always), the last 500 lines with each one; one for each character (WatchXDB.whispers["Name-Realm"]) – through
-- Start over, out of the profiles.  /wx w
-- They stay in the game's chat too: this is a second place for them, not instead.
local _, ns = ...
local W = {}
ns.Whispers = W

local function db() return ns.db end
local function Opt(k, def) local d = db() if not d or d[k] == nil then return def end return d[k] end
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Now() return (time and time()) or 0 end
local function Fight() return InCombatLockdown and InCombatLockdown() and true or false end
local function Date(fmt, t) return date and tostring(date(fmt, t)) or "" end

W.LINES = 500       -- kept with each one
W.GUILD_LINES = 1000 -- of your guild's chat, and of your group's
W.PEOPLE = 500      -- this many talks at most (the oldest go)
W.DRAW = 300        -- lines written in the window at first: the older ones at a click on top (all of them each time a line comes: slow)
W.NOTE_SEC = 6      -- the note on screen this long
W.NOTE_PREVIEW = 40  -- its line: the first this many letters (…)
W.NOTE_MIN_W, W.NOTE_MAX_W = 130, 260   -- its width: as its words, between these
W.GUILD = "#guild"  -- (your guild's chat on the left: its key)
W.GROUP = "#group"  -- (your party's or raid's chat)
W.ICON = "Interface\\AddOns\\WatchX\\Media\\Icons\\chat"   -- (WatchX's eye with a speech bubble)
W.KEEP = { { "week", "A week", 7 }, { "month", "A month", 30 }, { "3months", "3 months", 90 }, { "always", "Always" } }
ns.SOUND_DEFAULTS = ns.SOUND_DEFAULTS or {}
ns.SOUND_DEFAULTS.whispers = "off"   -- (the game plays its own for a whisper)

function W.On() return Opt("whispersOn", true) ~= false end
function W.GuildOn() return Opt("whispersGuild", true) ~= false end
function W.GroupOn() return Opt("whispersGroup", true) ~= false end
-- your guild's or your group's chat (not a talk with one)
function W.IsRoom(k) return k == W.GUILD or k == W.GROUP end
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
function W.EmojiTex(cp, size) return ("|T%s%s:%d:%d|t"):format(W.EMOJI_PATH, cp, size or 0, size or 0) end   -- (0: as tall as the words)
for _, e in ipairs(W.EMOJI) do
    local tex = W.EmojiTex(e[1])
    for i = 2, #e do CODE[e[i]] = tex end
    UNI[#UNI + 1] = { U8(tonumber(e[1], 16)), tex }
end
-- Twitch's words (KEKW, Kappa, Pog, monkaS …) as the emoji nearest to them – Twemoji's pictures, not Twitch's own
-- (those aren't free to hand out). Written as on Twitch: "EZ", not "ez".
W.TWITCH = {
    { "1f602", "LUL", "LULW", "OMEGALUL" }, { "1f923", "KEKW", "KEK", "ICANT" }, { "1f606", "PepeLaugh" },
    { "1f60f", "Kappa", "Keepo" }, { "1f62e", "Pog", "PogU", "PogChamp", "POGGERS", "Poggers" }, { "1f630", "monkaS", "monkaW" },
    { "1f914", "monkaHmm", "HmmChamp" }, { "1f622", "Sadge", "PepeHands", "BibleThump", "FeelsBadMan", "peepoSad" },
    { "1f60a", "FeelsGoodMan", "peepoHappy", "widepeepoHappy" }, { "1f4aa", "FeelsStrongMan" }, { "1f60e", "EZ", "EZY" },
    { "1f44f", "Clap", "EZClap" }, { "1f9e0", "5Head" }, { "1f601", "4Head", "TriHard" }, { "1f634", "ResidentSleeper" },
    { "1f926", "NotLikeThis" }, { "1f44b", "HeyGuys", "peepoHey" }, { "1f631", "WutFace", "D:" }, { "1f3a3", "Jebaited" },
    { "1f431", "catJAM" }, { "1f972", "Copium" }, { "1f5ff", "GIGACHAD", "Chad" }, { "1f928", "WeirdChamp", "Weirdge" },
    { "1f643", "Clueless" }, { "1f440", "Stare" }, { "1f44d", "SeemsGood" },
    -- the frog's family by their mood; one with none (pepe, peepo …): Twemoji's own frog
    { "1f438", "pepe", "Pepe", "peepo", "Peepo", "widepeepo", "FeelsOkayMan" }, { "1f92a", "Pepega" },
    { "1f62f", "PauseChamp", "PausersHype" }, { "1f57a", "peepoGroovie", "pepeJAM", "peepoDance", "pepeD" },
    { "1f632", "PogO", "Pogey" }, { "1f633", "BOOBA" }, { "1f629", "TrollDespair" },
    { "1f5d1", "BinCat" }, { "1f480", "Deadge" }, { "1f620", "Madge", "MadgeClap" },
    { "1f44b", "worryWave", "peepoWave" }, { "1f602", "LOLW", "pepeLaugh" }, { "1f60e", "pepoEZ" },
    { "1f630", "monkaH" }, { "1f928", "ehWTF" },
}
local TW = {}
for _, e in ipairs(W.TWITCH) do
    local tex = W.EmojiTex(e[1])
    for i = 2, #e do TW[e[i]] = tex end
end
function W.TwitchOn() return Opt("whispersTwitch", true) ~= false end
-- the words of a line, emoji as pictures (and the game's {star} {skull} marks as its own)
function W.Pretty(s)
    if type(s) ~= "string" then return s end
    if C_ChatInfo and C_ChatInfo.ReplaceIconAndGroupExpressions then
        local ok, r = pcall(C_ChatInfo.ReplaceIconAndGroupExpressions, s)
        if ok and type(r) == "string" then s = r end
    end
    local tw = W.TwitchOn()
    s = s:gsub("%S+", function(tok)
        local t = CODE[tok] or (tw and TW[tok])
        if t then return t end
        local core, tail = tok:match("^(.-)([%.,!%?]+)$")   -- (":)!" – the sign after it kept)
        t = core and (CODE[core] or (tw and TW[core]))
        if t then return t .. tail end
    end)
    if s:find("[\226\240]") then   -- (an emoji sent from elsewhere: its bytes)
        for _, u in ipairs(UNI) do s = s:gsub(u[1], u[2]) end
        s = s:gsub("\239\184\143", "")   -- (the "as a picture" mark after one)
    end
    return s
end

-- the words as you'd write them: colours, pictures and links' codes away ([Item] kept)
-- the first n letters of plain words, "…" if there were more
function W.Short(s, n)
    s = tostring(s or "")
    local out, count = {}, 0
    for ch in s:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        count = count + 1
        if count > n then return (table.concat(out):gsub("%s+$", "")) .. "…" end
        out[count] = ch
    end
    return s
end
function W.Plain(s)
    s = tostring(s or "")
    s = s:gsub("|H.-|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:|]*:", ""):gsub("|r", "")
    s = s:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("||", "|")
    return s
end
-- a web address in a line: blue, click it – to copy (the game can't open it)
function W.Linkify(s)
    if type(s) ~= "string" or not (s:find("http", 1, true) or s:find("www.", 1, true)) then return s end
    return (s:gsub("%S+", function(tok)
        if tok:find("^https?://[^|]+$") or tok:find("^www%.[^|]+%.[^|]+$") then
            return "|cff66bbff|Haddon:WatchX:url:" .. tok .. "|h[" .. tok .. "]|h|r"
        end
    end))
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
    if type(me.group) ~= "table" or type(me.group.lines) ~= "table" then me.group = { lines = {}, unread = 0 } end
    if type(me.fav) ~= "table" then me.fav = {} end
    return me
end
function W.All() local me = W.Store() return me and me.talks end
function W.GuildLog() local me = W.Store() return me and me.guild end
-- the guild you're in now, by name (nil: none, or not known yet)
function W.MyGuild()
    local ok, g = pcall(function() return GetGuildInfo and (GetGuildInfo("player")) end)
    g = ok and Plain(g)
    return type(g) == "string" and g ~= "" and g or nil
end
-- your guild's lines to show: this guild's only. The game's chat windows can hold another character's guild's, and those
-- came in too: a line with its guild on it – that one; one without – yours, or by one who's in this guild (its list known)
function W.GuildLines()
    local g = W.GuildLog()
    local lines, mine, out = g and g.lines or {}, W.MyGuild(), {}
    W.Roster()
    local known = (W.rosterN or 0) > 0
    for _, l in ipairs(lines) do
        local show
        if l.g and mine then show = l.g == mine
        else show = l.me or not known or W.Guildmate(l.w) ~= nil end
        if show then out[#out + 1] = l end
    end
    return out
end
function W.GroupLog() local me = W.Store() return me and me.group end
function W.Favs() local me = W.Store() return me and me.fav or {} end
-- the name as the game gives it ("Kari-Heal", or with the realm after) -> "Kari Heal"
-- (each worked out once: the same names come again and again – your guild, every line)
local shown, shownN = {}, 0
function W.Show(who)
    local s = tostring(who or "?")
    local v = shown[s]
    if v then return v end
    if s:sub(1, 3) == "BN:" then v = (s:sub(4):gsub("#%d+$", ""))   -- (a Battle.net friend: their BattleTag's name)
    else v = ((s:match("^([^%-]+%-[^%-]+)%-") or s):gsub("%-", " ")) end
    if shownN > 5000 then shown, shownN = {}, 0 end
    shown[s], shownN = v, shownN + 1
    return v
end
-- a Battle.net friend's talk: "BN:" and their BattleTag
function W.IsBN(k) return type(k) == "string" and k:sub(1, 3) == "BN:" end
local same, sameN = {}, 0
local function Same(name)
    local v = same[name]
    if v then return v end
    if W.IsBN(name) then v = name:lower() else v = (W.Show(name):gsub("%s+", "-"):lower()) end
    if type(name) == "string" then
        if sameN > 5000 then same, sameN = {}, 0 end
        same[name], sameN = v, sameN + 1
    end
    return v
end
-- their record in WatchX (KOS, Good, Avoid, a note, their class and level), if there is one
function W.Record(who)
    local d = db()
    if not (d and type(d.enemies) == "table" and type(who) == "string" and not W.IsRoom(who) and not W.IsBN(who)) then return nil end
    local k = W.Show(who):gsub("%s+", "-")
    if ns.ProperName then k = ns.ProperName(k) end
    return d.enemies[k], k
end
-- a talk with one (any way their name is written); make: a new one if there's none
function W.Find(who)
    local all = W.All()
    if not all or type(who) ~= "string" or who == "" or W.IsRoom(who) then return nil end
    if type(all[who]) == "table" then return all[who], who end
    local low = Same(who)
    local bn = W.Chars()[low]   -- (a Battle.net friend's character: their one talk)
    if bn and type(all[bn]) == "table" then return all[bn], bn end
    for k, c in pairs(all) do
        if type(c) == "table" and Same(k) == low then return c, k end
    end
end
-- A Battle.net friend and the characters they play: one talk, the Battle.net one. Which characters are whose is the
-- game's own word (never a guess by name), kept from the times it was seen: { the character = "BN:" and their BattleTag }
function W.Chars()
    local me = W.Store()
    if not me then return {} end
    if type(me.chars) ~= "table" then me.chars = {} end
    return me.chars
end
function W.Learn(char, bn)
    if type(char) ~= "string" or char == "" or not W.IsBN(bn) or W.IsBN(char) then return end
    local chars, low = W.Chars(), Same(char)
    if chars[low] == bn then return end
    chars[low] = bn
    W.JoinSoon()
end
function W.JoinSoon()   -- (not in the middle of drawing the list)
    if W.joining or not (C_Timer and C_Timer.After) then return end
    W.joining = true
    C_Timer.After(0, function() W.joining = nil; ns.Safe("whispers", W.Join) end)
end
-- the talks there are with both: the character's lines into the Battle.net one's, by time (each marked: l.ch)
function W.Join()
    local all, chars, favs = W.All(), W.Chars(), W.Favs()
    if not all then return end
    local from = {}
    for k, c in pairs(all) do
        local bn = not W.IsBN(k) and type(c) == "table" and type(c.lines) == "table" and chars[Same(k)]
        if bn and type(all[bn]) == "table" and type(all[bn].lines) == "table" then from[#from + 1] = { k = k, c = c, bn = bn } end
    end
    for _, x in ipairs(from) do
        local to, k = all[x.bn], x.k
        local list = {}
        for _, l in ipairs(to.lines) do list[#list + 1] = { l = l, i = #list } end
        for _, l in ipairs(x.c.lines) do l.ch = true; list[#list + 1] = { l = l, i = #list } end
        table.sort(list, function(a, b)
            local t, u = tonumber(a.l.t) or 0, tonumber(b.l.t) or 0
            if t ~= u then return t < u end
            return a.i < b.i
        end)
        for i, e in ipairs(list) do to.lines[i] = e.l end
        to.last = math.max(tonumber(to.last) or 0, tonumber(x.c.last) or 0)
        to.unread = (tonumber(to.unread) or 0) + (tonumber(x.c.unread) or 0)
        to.char = x.c.to or k
        if favs[k] then favs[k] = nil; favs[x.bn] = true end
        if W.newAt[k] then W.newAt[x.bn] = W.newAt[x.bn] or W.newAt[k]; W.newAt[k] = nil end
        if W.sel == k then W.sel = x.bn end
        if W.quick and W.quick.k == k then W.quick.k = x.bn end
        all[k] = nil
    end
    if #from > 0 then W.Changed() end
end
function W.Get(who, make)
    local c, k = W.Find(who)
    if c or not make then return c, k end
    local all = W.All()
    if not all or type(who) ~= "string" or W.IsRoom(who) then return nil end
    k = who:match("^%s*(.-)%s*$")
    if k == "" then return nil end
    if not W.IsBN(k) then
        if ns.ProperName then k = ns.ProperName(k) end
        k = k:gsub("%s+", "-")
    end
    c = { lines = {}, last = Now(), unread = 0 }
    all[k] = c
    if W.IsBN(k) then W.JoinSoon() end   -- (you may have talked with their character already)
    return c, k
end

-- favourites: on top of your chats, kept however old (a talk made for one who's none yet)
function W.IsFav(k)
    local _, key = W.Find(k)
    return key ~= nil and W.Favs()[key] == true
end
function W.SetFav(k, on)
    local me = W.Store()
    if not me or type(k) ~= "string" or W.IsRoom(k) then return nil end
    local c, key = W.Get(k, on and true or false)
    if not key then return nil end
    me.fav[key] = on and true or nil
    if on and c and #c.lines == 0 and not c.to and not W.IsBN(key) then c.to = k end
    W.Changed()
    return key
end

local function Trim(m) return (tostring(m or ""):gsub("%s+$", "")) end
-- the same line twice in a minute (seen as it came, and again from the game's chat): once
local function Dedupe(list, whoOf)
    local seen, keep, n = {}, {}, #list
    for _, l in ipairs(list) do
        local id = whoOf(l) .. "\1" .. Trim(l.m)
        local t = tonumber(l.t) or 0
        if not (seen[id] and math.abs(t - seen[id]) <= 60) then keep[#keep + 1] = l end
        seen[id] = t
    end
    if #keep == n then return end
    for i = 1, n do list[i] = keep[i] end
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
-- as long as you keep them, 500 lines each, 500 talks
function W.Prune(now)
    local all = W.All()
    if not all then return end
    now = now or Now()
    local days = W.Days()
    local cut = days and (now - days * 86400) or nil
    local keys = {}
    local favs = W.Favs()
    for k, c in pairs(all) do
        if type(c) ~= "table" or type(c.lines) ~= "table" then all[k] = nil
        else
            Dedupe(c.lines, function(l) return l.me and "1" or "0" end)
            Cut(c.lines, cut, W.LINES)
            -- when: its newest line's (not when it was last looked at)
            local newest = 0
            for _, l in ipairs(c.lines) do if not l.sys and (tonumber(l.t) or 0) > newest then newest = tonumber(l.t) end end
            if newest > 0 then c.last = newest end
            -- (none left: gone – one opened and never written in, a day later – but a favourite's kept)
            if #c.lines == 0 and not favs[k] and (tonumber(c.last) or 0) < math.min(cut or now, now - 86400) then all[k] = nil
            else keys[#keys + 1] = k end
        end
    end
    if #keys > W.PEOPLE then
        table.sort(keys, function(a, b) return (all[a].last or 0) < (all[b].last or 0) end)
        for i = 1, #keys - W.PEOPLE do
            if keys[i] ~= W.sel and not favs[keys[i]] then all[keys[i]] = nil end
        end
    end
    for k in pairs(favs) do if not all[k] then favs[k] = nil end end
    for _, g in ipairs({ W.GuildLog() or false, W.GroupLog() or false }) do
        if g then
            Dedupe(g.lines, function(l) return Same(l.w or "?") end)
            Cut(g.lines, cut, W.GUILD_LINES)
            -- each name's class: kept only for the names still in it (a battleground's 40 a game would pile up for good)
            if type(g.cls) == "table" then
                local still = {}
                for _, l in ipairs(g.lines) do if l.w then still[l.w] = true end end
                for w in pairs(g.cls) do if not still[w] then g.cls[w] = nil end end
            end
        end
    end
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
-- who wrote to you last (a whisper – Battle.net too, never yours or the game's word): one not read yet first.
-- Their talk, when (time()), and whether it's new
function W.LastWriter()
    local bestK, bestT, newK, newT
    for _, e in ipairs(W.List()) do
        local c = e.c
        local lines = type(c.lines) == "table" and c.lines or {}
        for i = #lines, 1, -1 do
            local l = lines[i]
            if type(l) == "table" and not l.me and not l.sys then
                local t = tonumber(l.t) or 0
                if not bestT or t > bestT then bestK, bestT = e.k, t end
                if (tonumber(c.unread) or 0) > 0 and (not newT or t > newT) then newK, newT = e.k, t end
                break
            end
        end
    end
    if newK then return newK, newT, true end
    return bestK, bestT, false
end
-- the last line in a talk that's someone's (not the game's word, away or not online)
function W.LastSaid(c)
    local lines = type(c) == "table" and type(c.lines) == "table" and c.lines or {}
    for i = #lines, 1, -1 do
        local l = lines[i]
        if type(l) == "table" and not l.sys then return l end
    end
end
-- they wrote last: their turn's done, yours to answer
function W.Waits(c) local l = W.LastSaid(c) return l ~= nil and not l.me end
-- the first line not read yet: as many of theirs back from the end as are unread (the game's word, yours: not counted)
function W.FirstNew(c)
    local lines = type(c) == "table" and type(c.lines) == "table" and c.lines or {}
    local n = tonumber(c and c.unread) or 0
    if n <= 0 then return nil end
    local first
    for i = #lines, 1, -1 do
        local l = lines[i]
        if type(l) == "table" and not l.sys and not l.me then
            first = l
            n = n - 1
            if n <= 0 then break end
        end
    end
    return first
end
-- a talk read now: where its new lines began, a "New" line over them there till you write back or leave it
W.newAt = W.newAt or {}
function W.MarkRead(k, c)
    if not (k and c) then return end
    local l = W.FirstNew(c)
    if l then W.newAt[k] = l end
    c.unread = 0
end
-- whispers not read yet (your guild's chat not counted)
function W.Unread()
    local n = 0
    for _, c in pairs(W.All() or {}) do n = n + (tonumber(c.unread) or 0) end
    return n
end
-- KOS, Good or Avoid by their name
function W.Mark(k)
    if W.IsRoom(k) or W.IsBN(k) then return nil end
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
    if type(msg) == "string" then msg = Trim(msg) end
    if type(who) ~= "string" or who == "" or type(msg) ~= "string" or msg == "" then return nil end
    local c, k = W.Get(who, not sys)
    if not c then return nil end
    local now = Now()
    c.lines[#c.lines + 1] = { t = now, m = msg, me = mine or nil, sys = sys or nil, ch = W.IsBN(k) and not W.IsBN(who) or nil }
    Cut(c.lines, nil, W.LINES)
    if not sys then c.last = now; if W.IsBN(k) and not W.IsBN(who) then c.char = who else c.to = who end end   -- (the name as the game gave it: what a whisper back goes to)
    c.class = ClassOfGuid(guid) or c.class
    local open = W.Showing(k)
    if mine then c.unread = 0; W.newAt[k] = nil   -- (you wrote back: read, the "New" line gone)
    elseif not sys and not open then c.unread = (tonumber(c.unread) or 0) + 1 end
    if not mine and not sys then
        if not open then W.Note(k, msg) end
        W.Sound()
    end
    W.Changed()
    if W.quick and W.quick:IsShown() and W.quick.k == k then W.QuickPaint() end
    return c, k
end
-- a line in your guild's chat (yours too)
function W.AddGuild(who, msg, guid)
    if not (W.On() and W.GuildOn()) then return nil end
    who, msg, guid = Plain(who), Plain(msg), Plain(guid)
    if type(msg) == "string" then msg = Trim(msg) end
    if type(who) ~= "string" or who == "" or type(msg) ~= "string" or msg == "" then return nil end
    local g = W.GuildLog()
    if not g then return nil end
    local mine = ns.IsMe and ns.IsMe(who) and true or nil
    local t = Now()
    g.lines[#g.lines + 1] = { t = t, m = msg, w = who, me = mine, g = W.MyGuild() }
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

-- a line in your party's or raid's chat (yours too): kind – PARTY, RAID, RAID_LEADER, RAID_WARNING, INSTANCE_CHAT …
W.GROUP_EVENTS = { CHAT_MSG_PARTY = "PARTY", CHAT_MSG_PARTY_LEADER = "PARTY_LEADER", CHAT_MSG_RAID = "RAID",
    CHAT_MSG_RAID_LEADER = "RAID_LEADER", CHAT_MSG_RAID_WARNING = "RAID_WARNING", CHAT_MSG_INSTANCE_CHAT = "INSTANCE_CHAT",
    CHAT_MSG_INSTANCE_CHAT_LEADER = "INSTANCE_CHAT_LEADER" }
function W.AddGroup(kind, who, msg, guid)
    if not (W.On() and W.GroupOn()) then return nil end
    who, msg, guid = Plain(who), Plain(msg), Plain(guid)
    if type(msg) == "string" then msg = Trim(msg) end
    if type(who) ~= "string" or who == "" or type(msg) ~= "string" or msg == "" then return nil end
    local g = W.GroupLog()
    if not g then return nil end
    local mine = ns.IsMe and ns.IsMe(who) and true or nil
    local t = Now()
    g.lines[#g.lines + 1] = { t = t, m = msg, w = who, me = mine, c = kind }
    Cut(g.lines, nil, W.GUILD_LINES)
    g.last = t
    local cls = ClassOfGuid(guid)
    if cls then
        if type(g.cls) ~= "table" then g.cls = {} end
        g.cls[who] = cls
    end
    if not mine and not W.Showing(W.GROUP) then g.unread = (tonumber(g.unread) or 0) + 1 end
    W.Changed()
    return g
end
function W.InGroup() return (IsInGroup and IsInGroup()) and true or false end
-- your group's chat on the left, under your guild's: always (out of a group, faded)
function W.GroupTab() return W.GroupOn() end
-- where a line to your group goes: an instance's group (a dungeon finder's, a battleground's), a raid, a party
function W.GroupChannel()
    local inst = LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE)
    local home = LE_PARTY_CATEGORY_HOME and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_HOME)
    if inst and not home then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    return "PARTY"
end

-- your own whispers on their way (written in WatchX or the game's chat): in a battleground the game hides them too as
-- they come back, so the words are kept here till then, and go into the talk once the game says one went out – or a
-- second later there, if it says nothing
W.sent = {}
function W.SentBack(bn, hid)
    local now = GetTime()
    while W.sent[1] and now - W.sent[1].t > 10 do table.remove(W.sent, 1) end   -- (never went out)
    for i, s in ipairs(W.sent) do
        if s.bn == bn then
            table.remove(W.sent, i)
            if hid then W.Add(s.k, s.m, true) end
            return
        end
    end
end
local function Sending(k, text, bn)
    k, text = Plain(k), Plain(text)
    if type(k) ~= "string" or k == "" or type(text) ~= "string" or text == "" then return end
    local now, was = GetTime(), W.lastSent
    if was and was.t == now and was.m == text and was.bn == bn then return end   -- (WatchX's own, seen by the hook too)
    local s = { k = k, m = text, bn = bn, t = now }
    W.lastSent = s
    W.sent[#W.sent + 1] = s
    if not (ns.InPvPGame and ns.InPvPGame() and C_Timer and C_Timer.After) then return end
    C_Timer.After(1, function()
        for i, x in ipairs(W.sent) do
            if x == s then
                table.remove(W.sent, i)
                ns.Safe("whispers", W.Add, s.k, s.m, true)
                return
            end
        end
    end)
end
-- what's written in the game's own chat: its words as they go out (only looked at, after the game has sent them)
if hooksecurefunc then
    local function Chat(text, kind, _, to)
        if Plain(kind) == "WHISPER" then ns.Safe("whispers", Sending, to, text, false) end
    end
    local function BN(id, text) ns.Safe("whispers", function() Sending(W.BNKey(id), text, true) end) end
    if type(SendChatMessage) == "function" then pcall(hooksecurefunc, "SendChatMessage", Chat) end
    if C_ChatInfo and type(C_ChatInfo.SendChatMessage) == "function" then pcall(hooksecurefunc, C_ChatInfo, "SendChatMessage", Chat) end
    if type(BNSendWhisper) == "function" then pcall(hooksecurefunc, "BNSendWhisper", BN) end
    if C_BattleNet and type(C_BattleNet.SendWhisper) == "function" then pcall(hooksecurefunc, C_BattleNet, "SendWhisper", BN) end
end
-- write: Enter in the window's line – to them, or to your guild
function W.Send(k, text)
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    if text == "" or type(k) ~= "string" or k == "" then return false end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if type(send) ~= "function" then return false end
    if k == W.GUILD then return (pcall(send, text, "GUILD")) end
    if k == W.GROUP then
        if not W.InGroup() then return false end
        return (pcall(send, text, W.GroupChannel()))
    end
    if W.IsBN(k) then
        local id = W.BNAccount(k)
        -- (offline on Battle.net – or shown so – and it's their character you talk with: to that one)
        local fr, c = W.Friend(k), W.Find(k)
        local said = c and W.LastSaid(c)
        if c and c.char and said and (said.ch or not id) and not (fr and fr.online) then
            Sending(c.char, text, false)
            return (pcall(send, text, "WHISPER", nil, c.char))
        end
        if not (id and BNSendWhisper) then
            W.Add(k, "Not online – your whisper didn't reach them", false, nil, true)
            return false
        end
        Sending(k, text, true)
        return (pcall(BNSendWhisper, id, text))
    end
    Sending(k, text, false)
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
    -- Battle.net friends: in WoW first (their character, level, where), then online elsewhere, then offline
    local CB = C_BattleNet
    if BNGetNumFriends and CB and CB.GetFriendAccountInfo then
        local ok, n = pcall(BNGetNumFriends)
        n = ok and tonumber(Plain(n)) or 0
        for i = 1, n do
            local ok2, a = pcall(CB.GetFriendAccountInfo, i)
            local tag = ok2 and type(a) == "table" and Plain(a.battleTag)
            if type(tag) == "string" and tag ~= "" then
                local g = type(a.gameAccountInfo) == "table" and a.gameAccountInfo or {}
                local online = Plain(g.isOnline) == true
                local inWow = online and Plain(g.clientProgram) == (BNET_CLIENT_WOW or "WoW")
                local char = inWow and Plain(g.characterName)
                -- (this same WoW, not another one they play)
                local game = Plain(g.wowProjectID)
                if char and (game == nil or WOW_PROJECT_ID == nil or game == WOW_PROJECT_ID) then W.Learn(char, "BN:" .. tag) end
                list[#list + 1] = { name = "BN:" .. tag, bn = true, acct = Plain(a.bnetAccountID), online = online, inWow = inWow,
                    gid = inWow and Plain(g.gameAccountID) or nil, guid = inWow and Plain(g.playerGuid) or nil,
                    char = type(char) == "string" and char ~= "" and char or nil, realm = inWow and Plain(g.realmName) or nil,
                    level = inWow and tonumber(Plain(g.characterLevel)) or nil, class = inWow and ClassFile(Plain(g.className)) or nil,
                    area = inWow and Plain(g.areaName) or nil, afk = Plain(a.isAFK) == true or Plain(g.isGameAFK) == true,
                    dnd = Plain(a.isDND) == true or Plain(g.isGameBusy) == true }
            end
        end
    end
    local function Rank(f) return (f.online and (f.inWow or not f.bn)) and 0 or f.online and 1 or 2 end
    table.sort(list, function(a, b)
        local x, y = Rank(a), Rank(b)
        if x ~= y then return x < y end
        return W.Show(a.name):lower() < W.Show(b.name):lower()
    end)
    W.friends = list
    return list
end
-- online: in WoW (or a friend of this game's list online), or on Battle.net
function W.FriendsOnline()
    local n = 0
    for _, f in ipairs(W.Friends()) do if f.online then n = n + 1 end end
    return n
end
-- a Battle.net friend's account now (it's new each session): by their BattleTag
function W.BNAccount(k)
    for pass = 1, 2 do
        for _, f in ipairs(W.Friends()) do if f.bn and f.name == k then return f.acct end end
        W.friendsAt = nil
    end
end
-- who a Battle.net whisper is from or to: "BN:" and their BattleTag
function W.BNKey(id)
    id = Plain(id)
    if not id then return nil end
    local CB = C_BattleNet
    if CB and CB.GetAccountInfoByID then
        local ok, a = pcall(CB.GetAccountInfoByID, id)
        local tag = ok and type(a) == "table" and Plain(a.battleTag)
        if type(tag) == "string" and tag ~= "" then return "BN:" .. tag end
    end
    for _, f in ipairs(W.Friends()) do if f.bn and f.acct == id then return f.name end end
end
function W.Friend(k)
    if type(k) ~= "string" or W.IsRoom(k) then return nil end
    local low = Same(k)
    for _, f in ipairs(W.Friends()) do if Same(f.name) == low then return f end end
end
-- ---------------------------------------------------------------- your guild: who's online
-- (the game's guild list – asked for as the window or its Guild tab opens – read again 5 seconds later at most)
local function Status(s)
    s = Plain(s)
    if s == 1 or s == "<AFK>" or (CHAT_FLAG_AFK and s == CHAT_FLAG_AFK) then return "afk" end
    if s == 2 or s == "<DND>" or (CHAT_FLAG_DND and s == CHAT_FLAG_DND) then return "dnd" end
end
function W.InGuild() return (IsInGuild and IsInGuild()) and true or false end
function W.GuildTab() return W.GuildOn() and W.InGuild() end
function W.AskRoster()
    if C_GuildInfo and C_GuildInfo.GuildRoster then pcall(C_GuildInfo.GuildRoster)
    elseif GuildRoster then pcall(GuildRoster) end
end
-- who's online in your guild (not you), by name
function W.Roster()
    local t = GetTime and GetTime() or 0
    if W.roster and t - (W.rosterAt or -99) < 5 then return W.roster end
    W.rosterAt = t
    local list, by = {}, {}
    if W.InGuild() and GetNumGuildMembers and GetGuildRosterInfo then
        local ok, total = pcall(GetNumGuildMembers)
        total = ok and tonumber(Plain(total)) or 0
        for i = 1, math.min(total, 1000) do
            local ok2, name, rank, _, level, _, zone, note, _, online, status, cls = pcall(GetGuildRosterInfo, i)
            name = ok2 and Plain(name)
            if type(name) == "string" and name ~= "" and not (ns.IsMe and ns.IsMe(name)) then
                local st = Status(status)
                cls = Plain(cls)
                local m = { name = name, rank = Plain(rank), level = tonumber(Plain(level)), zone = Plain(zone), note = Plain(note),
                    class = type(cls) == "string" and cls:find("^%u+$") and cls or nil, afk = st == "afk", dnd = st == "dnd",
                    online = Plain(online) == true }
                if m.online then list[#list + 1] = m end
                by[Same(name)] = m   -- (offline too: who's in your guild)
            end
        end
    end
    table.sort(list, function(a, b) return W.Show(a.name):lower() < W.Show(b.name):lower() end)
    local n = 0
    for _ in pairs(by) do n = n + 1 end
    W.roster, W.rosterBy, W.rosterN = list, by, n
    return list
end
-- one in your guild (any way their name is written) – Member: online now
function W.Guildmate(k)
    if type(k) ~= "string" or W.IsRoom(k) or W.IsBN(k) then return nil end
    W.Roster()
    return W.rosterBy and W.rosterBy[Same(k)]
end
function W.Member(k)
    local m = W.Guildmate(k)
    return m and m.online and m or nil
end

-- what's on the left: Chats – your guild's chat (fast on top), then under a heading each: New, Favourites, Recent and
-- History (nothing said for W.OLD days: folded away, a click opens it), the newest first in each; Guild –
-- its chat, then who's online; Friends – your friends, online first
function W.FriendsTab() return Opt("whispersFriends", true) ~= false end
-- the search over the list: a name – in your guild also a class, a zone, a rank, a note or a level
local function Has(s, q) return type(s) == "string" and s:lower():find(q, 1, true) ~= nil end
function W.Match(e, q)
    if not q then return true end
    if Has(W.Show(e.k), q) or (e.c and e.c.char and Has(W.Show(e.c.char), q)) then return true end   -- (their character's name finds them too)
    local m = e.m or (e.kind == "friend" and e.f)
    if not m then return false end
    if m.level and tostring(m.level) == q then return true end
    return Has(m.class, q) or Has(m.zone, q) or Has(m.area, q) or Has(m.rank, q) or Has(m.note, q) or Has(m.char, q)
end
function W.Entries()
    local out = {}
    local q = W.query
    if W.tab == "friends" and W.FriendsTab() then
        for _, f in ipairs(W.Friends()) do
            local e = { kind = "friend", k = f.name, f = f }
            if W.Match(e, q) then out[#out + 1] = e end
        end
        return out
    end
    -- (searching: who's found, without your guild's and group's chat on top)
    if not q and W.GuildTab() then out[#out + 1] = { kind = "guild", k = W.GUILD, pin = true } end
    if W.tab == "guild" and W.GuildTab() then
        for _, m in ipairs(W.Roster()) do
            local e = { kind = "member", k = m.name, m = m }
            if W.Match(e, q) then out[#out + 1] = e end
        end
        return out
    end
    if not q and W.GroupTab() then out[#out + 1] = { kind = "group", k = W.GROUP, pin = true } end
    local favs, old = W.Favs(), Now() - W.OLD * 86400
    local new, fav, recent, history = {}, {}, {}, {}
    for _, e in ipairs(W.List()) do
        local x = { kind = "talk", k = e.k, c = e.c, fav = favs[e.k] and true or nil }
        if W.Match(x, q) then
            -- (new: not read yet – or the one you're reading now, there till you write back or leave it)
            local to = ((tonumber(e.c.unread) or 0) > 0 or (e.k == W.sel and W.newAt[e.k])) and new
                or x.fav and fav or (tonumber(e.c.last) or 0) < old and history or recent
            to[#to + 1] = x
        end
    end
    local function Section(text, list, folds)
        if #list == 0 then return end
        if not q then out[#out + 1] = { kind = "head", text = text, n = #list, folds = folds } end
        for _, x in ipairs(list) do
            if q or not folds or W.histOpen or x.k == W.sel then out[#out + 1] = x end
        end
    end
    Section("New", new); Section("Favourites", fav); Section("Recent", recent); Section("History", history, true)
    return out
end
W.OLD = 7   -- (days with nothing said: in History)

-- ---------------------------------------------------------------- what's in the chat already
-- What the game's chat windows hold when you open it – the lines kept from before you logged in too – your guild's
-- and whispers: in, each once. Their time from the chat's own time in front ("[22:47:17]"), else now.
local function LineTime(plain, now)
    local h, m, sec = plain:match("%[?(%d%d?):(%d%d):?(%d*)%]?")
    if not h or not date then return nil end
    local ok, d = pcall(date, "*t", now)
    if not ok or type(d) ~= "table" then return nil end
    d.hour, d.min, d.sec = tonumber(h), tonumber(m), tonumber(sec) or 0
    local ok2, t = pcall(time, d)
    if not ok2 or type(t) ~= "number" then return nil end
    if t > now + 60 then t = t - 86400 end   -- (yesterday's)
    return t
end
-- a class from the colour of a name in the game's chat ("|cffc69b6dAmi Zdamaru|r": a warrior's) – for those who
-- wrote before WatchX could ask the game who they are
local byHex
function W.ClassOfColour(text)
    if type(text) ~= "string" or type(RAID_CLASS_COLORS) ~= "table" then return nil end
    if not byHex or not next(byHex) then
        byHex = {}
        for cls, c in pairs(RAID_CLASS_COLORS) do
            if type(c) == "table" and tonumber(c.r) then
                if type(c.colorStr) == "string" then byHex[c.colorStr:sub(-6):lower()] = cls end
                byHex[("%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))] = cls
                byHex[("%02x%02x%02x"):format(math.floor(c.r * 255), math.floor(c.g * 255), math.floor(c.b * 255))] = cls
            end
        end
    end
    for hex in text:gmatch("|c%x%x(%x%x%x%x%x%x)") do
        local cls = byHex[hex:lower()]
        if cls then return cls end
    end
end
function W.Backfill(force)
    if (W.filled and not force) or not W.On() or not db() then return 0 end
    W.filled = true
    local now, n = Now(), 0
    local g = W.GuildLog()
    if not g then return 0 end
    local seen = {}
    for _, l in ipairs(g.lines) do seen[Same(l.w or "?") .. "\1" .. Trim(l.m)] = true end
    local addG, talks = {}, {}
    local pre = (type(CHAT_WHISPER_INFORM_GET) == "string" and CHAT_WHISPER_INFORM_GET:match("^(.-)%%s")) or "To "
    for i = 1, (tonumber(NUM_CHAT_WINDOWS) or 10) do
        local f = _G["ChatFrame" .. i]
        if f and f.GetNumMessages and f.GetMessageInfo then
            local ok, count = pcall(f.GetNumMessages, f)
            for j = 1, (ok and tonumber(Plain(count)) or 0) do
                local ok2, text = pcall(f.GetMessageInfo, f, j)
                text = ok2 and Plain(text)
                local who, kind = nil, nil
                if type(text) == "string" then who, kind = text:match("|Hplayer:([^:|]+):[^:|]*:(%u+)") end
                if who and (kind == "GUILD" or kind == "WHISPER") then
                    local cls = W.ClassOfColour(text:match("|Hplayer:[^|]*|h(.-)|h"))
                    if cls and kind == "GUILD" then
                        if type(g.cls) ~= "table" then g.cls = {} end
                        g.cls[who] = g.cls[who] or cls
                    end
                    local before, rest = text:match("^(.-)|Hplayer:[^|]*|h.-|h(.*)$")
                    local msg = rest and (rest:gsub("^|r", "")):match("^[^:]*:%s?(.*)$")
                    if msg then   -- (the line's own colour closed at its end: not the message's)
                        local _, opens = msg:gsub("|c%x%x%x%x%x%x%x%x", "")
                        local _, shuts = msg:gsub("|r", "")
                        if shuts > opens then msg = msg:gsub("|r$", "") end
                    end
                    if msg then msg = Trim(msg) end
                    local plain = msg and msg ~= "" and before:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                    local t = plain and LineTime(plain, now)
                    if t then   -- (one without its time in front: left out – it'd be put at now, out of order)
                        if kind == "GUILD" then
                            local id = Same(who) .. "\1" .. msg
                            if W.GuildOn() and not seen[id] then
                                seen[id] = true
                                addG[#addG + 1] = { t = t, m = msg, w = who, me = ns.IsMe and ns.IsMe(who) and true or nil }
                            end
                        else
                            local mine = plain:find(pre, 1, true) or (plain:find("%f[%a]To%f[%A]") and not plain:find("From", 1, true))
                            local c, k = W.Get(who, true)
                            if c and cls and not c.class then c.class = cls end   -- (a line already there too: its class)
                            if c then
                                local had = talks[k]
                                if not had then
                                    had = {}
                                    for _, l in ipairs(c.lines) do had[(l.me and "1" or "0") .. Trim(l.m)] = true end
                                    talks[k] = had
                                end
                                local id = (mine and "1" or "0") .. msg
                                if not had[id] then
                                    had[id] = true
                                    c.lines[#c.lines + 1] = { t = t, m = msg, me = mine and true or nil }
                                    c.sort = true
                                    if t > (c.last or 0) then c.last = t end
                                    if W.IsBN(k) then c.char = c.char or who else c.to = c.to or who end
                                    n = n + 1
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    local function ByTime(list)
        for i, l in ipairs(list) do l.i = i end
        table.sort(list, function(a, b) if (a.t or 0) ~= (b.t or 0) then return (a.t or 0) < (b.t or 0) end return a.i < b.i end)
        for _, l in ipairs(list) do l.i = nil end
    end
    for k in pairs(talks) do
        local c = W.All()[k]
        if c and c.sort then
            c.sort = nil; ByTime(c.lines); Cut(c.lines, nil, W.LINES)
            local newest = 0   -- (when: its newest line's – not now)
            for _, l in ipairs(c.lines) do if not l.sys and (tonumber(l.t) or 0) > newest then newest = tonumber(l.t) end end
            if newest > 0 then c.last = newest end
        end
    end
    if #addG > 0 then
        for _, l in ipairs(addG) do g.lines[#g.lines + 1] = l end
        ByTime(g.lines)
        Cut(g.lines, nil, W.GUILD_LINES)
        n = n + #addG
    end
    if n > 0 then W.Changed() end
    return n
end

-- ---------------------------------------------------------------- the window
-- Drag its lower right corner to size it (kept); the square by the X: as big as the screen allows, and back; its
-- background as see-through as you like (Settings > Chat). On the left the tabs – Chats, Guild (who's online), Friends
-- – a round picture by each name (their class's, a Battle.net friend's blue, your guild's tabard) with a dot: green
-- in WoW, blue on Battle.net, yellow away, red busy. On the right the talk, and a line to write in.
local win, note, button, picker, noteLabel, buttonLabel
local PAD, LIST_W, ROW_H = 12, 222, 46
local TABS_Y = -40                      -- under the title: the search (the tabs up on the title's row, beside it)
local SEARCH_Y = TABS_Y                 -- the search over the list
local LIST_Y = SEARCH_Y - 28            -- the list under that
local BOTTOM = 14                       -- room under the list and the line to write in
local RX = PAD + LIST_W + 12            -- where the right side starts
local W_DEF, H_DEF, W_MIN, H_MIN = 700, 500, 580, 340
local BN_HEX = "|cff82c5ff"             -- (Battle.net's blue)
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"   -- (a round white disc)
local CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
local GUILD_ICON = "Interface\\Icons\\INV_Shirt_GuildTabard_01"
-- your group's picture, as your guild has its tabard: a party's, a raid's (an instance group's – the dungeon finder's)
local GROUP_ICON = { Party = "Interface\\Icons\\INV_Misc_GroupNeedMore", Raid = "Interface\\Icons\\INV_Misc_GroupLooking",
    Instance = "Interface\\Icons\\INV_Misc_GroupLooking" }
W.GROUP_ICON = GROUP_ICON
-- Battle.net's own logo, the game's: the first this client has (an atlas, or a file) – none: their letter
local BN_ATLASES = { "Battlenet-ClientIcon-App", "Battlenet-ClientIcon-BSAp" }
local BN_FILES = { "Interface\\FriendsFrame\\Battlenet-Battleneticon", "Interface\\ChatFrame\\UI-ChatIcon-Battlenet" }
local bnLogo
function W.BNLogo(tex)
    if bnLogo == nil then
        bnLogo = false
        local A = C_Texture and C_Texture.GetAtlasInfo
        for _, at in ipairs(A and BN_ATLASES or {}) do
            local ok, info = pcall(A, at)
            if ok and type(info) == "table" then bnLogo = { atlas = at } break end
        end
        for _, file in ipairs((not bnLogo and GetFileIDFromPath) and BN_FILES or {}) do
            local ok, id = pcall(GetFileIDFromPath, file)
            if ok and id then bnLogo = { file = file } break end
        end
    end
    if not bnLogo then return false end
    if tex then
        if bnLogo.atlas and tex.SetAtlas then tex:SetAtlas(bnLogo.atlas) else tex:SetTexture(bnLogo.file); tex:SetTexCoord(0, 1, 0, 1) end
    end
    return true
end
local GEAR = "Interface\\AddOns\\WatchX\\Media\\Icons\\gear"
local STAR_TEX = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local STAR = "|T" .. STAR_TEX .. ":12:12|t "
local GAP = 8                           -- (between your guild's chat, fast on top, and the rest)
W.READ_A = 0.92   -- (how see-through it may go, at most: more, and the world's names show through the words)
W.ALPHAS = { { 1, "100%", "solid" }, { 0.96, "96%" }, { W.READ_A, "92%" } }
function W.Alpha() return math.max(W.READ_A, math.min(1, tonumber(Opt("whispersAlpha", 1)) or 1)) end
W.top = 0
W.tab = "chats"
W.fit = 0

local function Kit() return ns.Kit end
local function Tex(parent, layer, r, g, b, a, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
    t:SetColorTexture(r, g, b, a)
    return t
end
local function Clamp(v, lo, hi) v = tonumber(v) or lo; return math.max(lo, math.min(hi, v)) end
local function Color(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return c.r, c.g, c.b end
    local t = ns.C.text   -- (a name whose class isn't known: plain)
    return t[1], t[2], t[3]
end
local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
-- the look's accent as a colour code (read as it's painted: the look is set as WatchX loads)
local function AccentHex() local a = ns.C.accent return Hex(a[1], a[2], a[3]) end
local function ClassOf(k, c)
    local r = W.Record(k)
    local f = W.Friend(k)
    local m = W.Guildmate(k)   -- (offline too)
    return (c and c.class) or (f and f.class) or (m and m.class) or (r and r.class)
end
-- a Battle.net friend's class: the character they're on in WoW now
local function BNClass(fr) return fr and fr.online and fr.inWow and fr.class or nil end
local function ClassName(cls)
    if not cls then return nil end
    return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or (cls:sub(1, 1) .. cls:sub(2):lower())
end
-- the colour of their name: a Battle.net friend's blue, else their class's
local function NameHex(k, c)
    if W.IsBN(k) then return BN_HEX end
    return Hex(Color(ClassOf(k, c)))
end
-- by their name: KOS / Good / Avoid – and Guild, one in yours
local function Tags(k)
    if k == W.GUILD or W.IsBN(k) then return nil end
    local mark = W.Mark(k)
    if W.Guildmate(k) then mark = (mark and (mark .. " ") or "") .. "|cff40ff40Guild|r" end
    return mark
end
-- their name, a link: click it – write to them (right-click: the game's menu)
local function Who(name, text)
    if type(name) ~= "string" or name == "" or W.IsBN(name) or name:find("[|:]") then return text end
    return "|Hplayer:" .. name .. "|h" .. text .. "|h"
end
-- Names on the lines (Settings > Chat): [60:Kari Heal] – the level (in the game's colour for it against yours) and the
-- whole name in its class's colour; yours the same, in gold, not "You". Off: the first name, "You".
function W.FullNames() return Opt("whispersFullNames", true) ~= false end
W.ME_HEX = "|cffffd100"
-- your name as the others see it: "First-Surname"
function W.MyFull()
    if type(ns.myFull) == "string" then return ns.myFull end
    local ok, n, r = pcall(UnitName, "player")
    n, r = ok and Plain(n) or nil, ok and Plain(r) or nil
    if type(n) ~= "string" then return nil end
    if type(r) == "string" and r ~= "" then return n .. "-" .. r end
    return n
end
-- the levels known now, by name – your group's and your friends' (asked once for a talk shown; your guild's and
-- WatchX's records looked up by name)
function W.Levels()
    local by = {}
    local function Put(name, lvl)
        lvl = tonumber(Plain(lvl))
        if type(name) == "string" and name ~= "" and lvl and lvl > 0 then by[Same(name)] = lvl end
    end
    for _, f in ipairs(W.Friends()) do if f.online and not W.IsBN(f.name) then Put(f.name, f.level) end end
    local okR, raid = pcall(function() return IsInRaid and IsInRaid() end)
    local pre, n = (okR and raid) and "raid" or "party", (okR and raid) and 40 or 4
    for i = 1, n do
        local u = pre .. i
        local ok, nm, rl = pcall(UnitName, u)
        nm, rl = ok and Plain(nm) or nil, ok and Plain(rl) or nil
        if type(nm) == "string" then
            local okL, lv = pcall(UnitLevel, u)
            Put((type(rl) == "string" and rl ~= "") and (nm .. "-" .. rl) or nm, okL and lv)
        end
    end
    return by
end
function W.LevelOf(name, by)
    if type(name) ~= "string" then return nil end
    if ns.IsMe and ns.IsMe(name) then local ok, v = pcall(UnitLevel, "player") v = ok and tonumber(Plain(v)) return v and v > 0 and v or nil end
    if W.IsBN(name) then return nil end
    local v = by and by[Same(name)]
    if v then return v end
    local m = W.Guildmate(name)
    if m and m.level and m.level > 0 then return m.level end
    local r = W.Record(name)
    v = r and tonumber(r.level)
    return v and v > 0 and v or nil
end
local function LevelHex(lvl)
    local f = GetQuestDifficultyColor or GetCreatureDifficultyColor
    if f then
        local ok, c = pcall(f, lvl)
        if ok and type(c) == "table" and tonumber(c.r) then return Hex(c.r, c.g, c.b) end
    end
    return "|cffffd100"
end
-- [60:Kari Heal] (a link: click it – write to them) · plain: for copying
function W.Tag(name, nameHex, by, plain)
    local lvl = W.LevelOf(name, by)
    if plain then return "[" .. (lvl and (lvl .. ":") or "") .. W.Show(name) .. "]" end
    local inner = "[" .. (lvl and (LevelHex(lvl) .. lvl .. "|r:") or "") .. nameHex .. W.Show(name) .. "|r]"
    if ns.IsMe and ns.IsMe(name) then return inner end
    return Who(name, inner)
end
-- you on a line: [60:Rikerud Strand] in gold – or "You"
local function MeTag(by, plain)
    local me = W.FullNames() and W.MyFull()
    if not me then return plain and "You" or (W.ME_HEX .. "You|r") end
    return W.Tag(me, W.ME_HEX, by, plain)
end
-- "21:40" today, "Yesterday", "8 Dec" before
function W.When(t, now)
    now = now or Now()
    t = tonumber(t) or 0
    local day = Date("%Y-%m-%d", t)
    if day == Date("%Y-%m-%d", now) then return Date("%H:%M", t) end
    if day == Date("%Y-%m-%d", now - 86400) then return "Yesterday" end
    return (Date("%d %b", t):gsub("^0", ""))
end
-- a day apart in the talk: "Today · Thu 11 Dec", "Yesterday · Wed 10 Dec", "Mon 8 Dec" (another year: "… 2025")
function W.DayName(t, now)
    now = now or Now()
    t = tonumber(t) or 0
    local d = (Date("%a %d %b", t):gsub(" 0", " "))
    if Date("%Y", t) ~= Date("%Y", now) then d = d .. " " .. Date("%Y", t) end
    local day = Date("%Y-%m-%d", t)
    if day == Date("%Y-%m-%d", now) then return "Today  ·  " .. d end
    if day == Date("%Y-%m-%d", now - 86400) then return "Yesterday  ·  " .. d end
    return d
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
-- your group: "Raid", "Party" or "Instance" (a dungeon finder's, a battleground's) – out of one: as its last line was
local function GroupKind()
    if not W.InGroup() then return "Party / Raid" end
    local ch = W.GroupChannel()
    return ch == "INSTANCE_CHAT" and "Instance" or ch == "RAID" and "Raid" or "Party"
end
local GROUP_HEX = { Party = "|cffaaaaff", Raid = "|cffff7f00", Instance = "|cffff7f00" }
local function GroupHex() return GROUP_HEX[GroupKind()] or "|cffaaaaff" end
-- the line's colour while you write in it: the talk's own, as the game's chat has it – a whisper pink, Battle.net's
-- blue, your guild's green, your party's / raid's / instance group's
function W.WriteColor(k)
    k = k or W.sel
    if k == W.GUILD then return ChatColor("GUILD", { 0.25, 1, 0.25 }) end
    if k == W.GROUP then
        local ch = W.InGroup() and W.GroupChannel() or "PARTY"
        return ChatColor(ch, ch == "PARTY" and { 0.67, 0.67, 1 } or { 1, 0.5, 0 })
    end
    if W.IsBN(k) then return ChatColor("BN_WHISPER_INFORM", { 0, 1, 0.96 }) end
    return ChatColor("WHISPER_INFORM", { 1, 0.5, 1 })
end
local function MOTD()
    if not GetGuildRosterMOTD then return nil end
    local ok, m = pcall(GetGuildRosterMOTD)
    m = ok and Plain(m)
    return type(m) == "string" and m ~= "" and m or nil
end
-- a Battle.net friend in WoW: "Kari Heal, level 60 · Stormwind"; else online or offline
local function BNWhere(fr, long)
    if not fr then return "Battle.net friend" end
    if fr.inWow then
        local cls = BNClass(fr)
        local char = fr.char and W.Show(fr.char .. ((fr.realm and fr.realm ~= "") and ("-" .. fr.realm) or "")) or "In WoW"
        return (cls and (Hex(Color(cls)) .. char .. "|r") or char)
            .. ((fr.level and fr.level > 0) and (", level " .. fr.level) or "")
            .. ((long and cls) and (" " .. Hex(Color(cls)) .. ClassName(cls) .. "|r") or "")
            .. ((fr.area and fr.area ~= "") and ("  ·  " .. fr.area) or "")
    end
    return fr.online and "Online on Battle.net" or "Offline"
end
-- their dot: "wow" (in the game), "bn" (on Battle.net, not in WoW), "afk", "dnd" – nil: offline, or not known
local function State(fr, m)
    if fr and fr.online then
        if fr.afk then return "afk" elseif fr.dnd then return "dnd" end
        return (fr.inWow or not fr.bn) and "wow" or "bn"
    end
    if m then return m.afk and "afk" or m.dnd and "dnd" or "wow" end
end

function W.Showing(k)
    if k == nil then return false end
    if win and win:IsShown() and W.sel == k then return true end
    local q = W.quick   -- (the quick reply on them: the line shows there)
    return q ~= nil and q:IsShown() and q.k == k and true or false
end

-- ---- a round picture
local COORDS = {   -- (UI-Classes-Circles, if the game has no CLASS_ICON_TCOORDS)
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.49609375, 0, 0.25 }, ROGUE = { 0.49609375, 0.7421875, 0, 0.25 },
    DRUID = { 0.7421875, 0.98828125, 0, 0.25 }, HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
    PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 }, WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
    PALADIN = { 0, 0.25, 0.5, 0.75 }, DEATHKNIGHT = { 0.25, 0.49609375, 0.5, 0.75 },
}
local function Coords(cls) return cls and ((CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls]) or COORDS[cls]) or nil end
local function Avatar(parent, size)
    local a = CreateFrame("Frame", nil, parent)
    a:SetSize(size, size)
    a.disc = a:CreateTexture(nil, "ARTWORK", nil, 1)
    a.disc:SetAllPoints()
    a.disc:SetTexture(ROUND)
    a.icon = a:CreateTexture(nil, "ARTWORK", nil, 2)
    a.icon:SetAllPoints()
    local m = a.CreateMaskTexture and a:CreateMaskTexture()
    if m and m.SetTexture then   -- (round: a square icon cut to a circle)
        m:SetTexture(ROUND, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(a.icon)
        if a.icon.AddMaskTexture then a.icon:AddMaskTexture(m); a.round = true end
    end
    a.letter = a:CreateFontString(nil, "OVERLAY", size >= 32 and "GameFontHighlightLarge" or "GameFontHighlight")
    a.letter:SetPoint("CENTER", 0, 0)
    local d = math.max(8, math.floor(size * 0.3 + 0.5))
    a.ring = a:CreateTexture(nil, "OVERLAY", nil, 1)
    a.ring:SetSize(d + 4, d + 4)
    a.ring:SetPoint("CENTER", a, "BOTTOMRIGHT", -math.floor(d * 0.4), math.floor(d * 0.4))
    a.ring:SetTexture(ROUND)
    a.ring:SetVertexColor(ns.C.win[1], ns.C.win[2], ns.C.win[3], 1)   -- (the window's own: the dot cut out of the picture)
    a.dot = a:CreateTexture(nil, "OVERLAY", nil, 2)
    a.dot:SetSize(d, d)
    a.dot:SetPoint("CENTER", a.ring, "CENTER")
    a.dot:SetTexture(ROUND)
    a.bn = a:CreateTexture(nil, "OVERLAY", nil, 3)   -- (Battle.net's mark: a friend there, in WoW)
    a.bn:SetSize(d + 4, d + 4)
    a.bn:SetPoint("CENTER", a, "TOPLEFT", math.floor(d * 0.4), -math.floor(d * 0.4))
    a.bn:Hide()
    return a
end
local DOT = { wow = { 0.25, 0.9, 0.3 }, bn = { 0.35, 0.65, 1 }, afk = { 1, 0.78, 0.1 }, dnd = { 1, 0.25, 0.25 } }
-- kind: "guild", "bn" or nil (a player); cls: their class, if known; state: their dot (State); off: faded (offline)
local function SetAvatar(a, kind, name, cls, state, off)
    a.icon:SetTexCoord(0, 1, 0, 1)
    a.letter:SetText("")
    local co = (kind == nil or kind == "bn") and Coords(cls)
    a.bn:SetShown(kind == "bn" and co and W.BNLogo(a.bn) or false)
    if kind == "guild" and a.round then
        a.disc:SetVertexColor(0.1, 0.35, 0.12, 1)
        a.icon:SetTexture(GUILD_ICON)
        a.icon:Show()
    elseif kind == "group" and a.round then   -- (out of a group: the party's, faded)
        a.disc:SetVertexColor(0.12, 0.14, 0.35, 1)
        a.icon:SetTexture(GROUP_ICON[name] or GROUP_ICON.Party)
        a.icon:Show()
    elseif co then
        a.disc:SetVertexColor(0, 0, 0, 1)
        a.icon:SetTexture(CIRCLES)
        a.icon:SetTexCoord(co[1], co[2], co[3], co[4])
        a.icon:Show()
    elseif kind == "bn" and W.BNLogo(a.icon) then   -- (not in WoW: Battle.net's logo)
        a.disc:SetVertexColor(0.04, 0.12, 0.24, 1)
        a.icon:Show()
    else   -- a disc in their colour, their first letter on it
        local r, g, b = 0.12, 0.36, 0.6
        if kind == "guild" then r, g, b = 0.12, 0.42, 0.16
        elseif kind == "group" then
            if name == "Raid" or name == "Instance" then r, g, b = 0.6, 0.3, 0.04 else r, g, b = 0.24, 0.26, 0.6 end
        elseif kind ~= "bn" then
            if cls then r, g, b = Color(cls); r, g, b = r * 0.55, g * 0.55, b * 0.55 else r, g, b = ns.C.btnEdge[1], ns.C.btnEdge[2], ns.C.btnEdge[3] end
        end
        a.disc:SetVertexColor(r, g, b, 1)
        a.icon:Hide()
        local s = (kind == "guild" or kind == "group") and tostring(name or "G") or W.Show(name)
        local first = s:match("^[%z\1-\127\194-\244][\128-\191]*") or "?"
        a.letter:SetText(first:upper())
    end
    a.icon:SetDesaturated(off and true or false)
    local col = state and DOT[state]
    a.ring:SetShown(col ~= nil); a.dot:SetShown(col ~= nil)
    if col then a.dot:SetVertexColor(col[1], col[2], col[3], 1) end
    a:SetAlpha(off and 0.45 or 1)
    a.state = state
end

-- the day apart, before its first line ("— Yesterday —"); each line's time a link: click it – the line to copy
-- what a talk's lines are made of now: the same – nothing to write again (its lines, the last one, what's known of
-- the names on them, today, the switches that change how they read)
function W.TalkSig(k)
    if not k then return nil end
    local lines
    if k == W.GUILD then lines = W.GuildLines()
    elseif k == W.GROUP then local g = W.GroupLog(); lines = g and g.lines
    else local c = W.Find(k); lines = c and c.lines end
    lines = type(lines) == "table" and lines or {}
    local last = lines[#lines]
    local okG, gn = pcall(function() return GetNumGroupMembers and GetNumGroupMembers() end)
    local fr = 0
    for _, f in ipairs(W.Friends()) do if f.online then fr = fr + 1 end end
    return table.concat({ k, #lines, last and tostring(last.t) or "-", last and tostring(last.m) or "-", last and last.me and "1" or "0",
        tostring(W.mark), W.FullNames() and "1" or "0", W.TwitchOn() and "1" or "0", Date("%Y-%m-%d", Now()),
        tostring(W.rosterN or 0), tostring(fr), tostring(okG and Plain(gn) or 0), k == W.GUILD and MOTD() or "",
        W.newAt[k] and tostring(W.newAt[k].t) or "-", W.older == k and "1" or "0",
        win and win.msg and math.floor((tonumber(win.msg:GetWidth()) or 0) + 0.5) or 0, win and win.fontFile or "-", win and win.fontSize or 0 }, "\1")
end
-- the same one writing again soon after (3 min, the same day, nothing between): their name not again, only the words
W.RUN = 180
function W.SameRun(prev, l)
    return type(prev) == "table" and type(l) == "table" and not prev.sys and not l.sys and (prev.me and true) == (l.me and true)
        and prev.w == l.w and (tonumber(l.t) or 0) - (tonumber(prev.t) or 0) < W.RUN
        and Date("%Y-%m-%d", prev.t) == Date("%Y-%m-%d", l.t)
end
-- One line of a talk in two columns: the time (its digits aren't equally wide: a see-through picture fills it up to the
-- widest), then the words – a long line's next rows under the words, not under the time. The game can't do either, so
-- the words are measured and broken here.
local rulers = {}   -- the frame -> its measure (a text of its own font, never seen) and what's measured, by font
local function PadTex(w, k)   -- (k: how much wider the game draws a picture in a line than asked for)
    w = math.floor(w / (k or 1) + 0.5)
    return w >= 1 and ("|T%scircle:1:%d:0:0:64:64:0:1:0:1|t"):format(ns.UIM or "", w) or ""   -- (a circle's empty corner)
end
local function Width(R, text)
    local v = R.w[text]
    if v then return v end
    R.fs:SetText(text)
    v = tonumber(R.fs:GetStringWidth()) or 0
    if R.n > 4000 then R.w, R.n = {}, 0 end
    R.w[text], R.n = v, R.n + 1
    return v
end
local function Ruler(msg)
    local file, size, flags = msg:GetFont()
    local R = rulers[msg]
    if not R then
        R = { fs = msg:CreateFontString(nil, "BACKGROUND") }
        R.fs:Hide()
        rulers[msg] = R
    end
    local key = tostring(file) .. ":" .. tostring(size) .. ":" .. tostring(flags)
    if R.key ~= key then
        if not (file and size and pcall(R.fs.SetFont, R.fs, file, size, flags or "")) then return nil end
        R.key, R.w, R.n, R.time = key, {}, 0, 0
        local plain = Width(R, "00")
        local tex = (Width(R, "0" .. PadTex(100) .. "0") - plain) / 100
        R.k = tex > 1.02 and tex or 1.25   -- (seen in game: drawn a quarter wider; asked, it may not say so)
        if ns.Log then
            ns.Log("chat", "line measure", ("size %s, picture %.3f, 00 %.2f, scale %.3f"):format(tostring(size), tex, plain,
                tonumber(msg:GetEffectiveScale()) or 0))
        end
        for d = 0, 9 do R.time = math.max(R.time, Width(R, ("%d%d:%d%d"):format(d, d, d, d))) end
    end
    return R
end
local function Put(msg, stamp, body, r, g, b)
    local R = Ruler(msg)
    if not R then msg:AddMessage(stamp .. body, r, g, b) return end
    local gap = Width(R, "0  0") - Width(R, "00")
    -- (measured without its line's number in the copy link, which isn't drawn: else every line is a new text to measure
    --  each time the talk is written again, and the measures kept fill up and start over)
    local plain = stamp:gsub("(|Haddon:WatchX:copy:)%d+", "%10")
    local at = Width(R, plain .. "0") - Width(R, "0")   -- (with something after it: spaces at the end aren't measured)
    local pad = math.max(0, math.floor(R.time + gap - at + 0.5))   -- ("Yesterday", or an arrow by it: wider, no fill)
    local start, room = at + pad, (tonumber(msg:GetWidth()) or 0)
    local line = stamp .. PadTex(pad, R.k)
    room = room - start - 6
    if room < 80 or Width(R, body) <= room then msg:AddMessage(line .. body, r, g, b) return end
    -- its words, a link whole (its name may have spaces in it)
    local whole = body:gsub("|H.-|h.-|h", function(l) return (l:gsub(" ", "\2")) end)
    local space, used, first = gap / 2, 0, true
    local rows = { line }
    for word in whole:gmatch("[^ ]+") do
        word = word:gsub("\2", " ")
        local w = Width(R, word)
        if not first and used + space + w > room then
            rows[#rows + 1] = "\n" .. PadTex(start, R.k)
            used, first = 0, true
        end
        rows[#rows + 1] = (first and "" or " ") .. word
        used = used + (first and 0 or space) + w
        first = false
    end
    msg:AddMessage(table.concat(rows), r, g, b)
end
local function Lines(f, lines, each, whoOf)
    if f.same then return end   -- (the same talk, nothing new: its lines as they are)
    local lastDay, prev
    local today = Date("%Y-%m-%d", Now())
    local from = W.older ~= nil and W.older == W.sel and 1 or math.max(1, #lines - W.DRAW + 1)
    if from > 1 then
        f.msg:AddMessage("|Haddon:WatchX:older:1|h" .. AccentHex() .. "Show " .. (from - 1) .. " older lines|r|h", 1, 1, 1)
    end
    for i = from, #lines do
        local l = lines[i]
        local day = Date("%Y-%m-%d", l.t)
        if day ~= lastDay then
            if lastDay or today ~= day then
                f.msg:AddMessage("|cff707070— " .. W.DayName(l.t) .. " —|r", 1, 1, 1)
            end
            lastDay = day
        end
        local fresh = f.newL and l == f.newL
        if fresh then f.msg:AddMessage(AccentHex() .. "———  New  ———|r", 1, 1, 1) end
        local n = #f.copy + 1
        f.copy[n] = "[" .. Date("%H:%M", l.t) .. "] " .. ((whoOf and whoOf(l)) or "") .. W.Plain(l.m)
        local marked = W.mark == n   -- (the line in the copy box now: in the accent, an arrow by it)
        local run = not fresh and W.SameRun(prev, l)   -- (theirs again: its time quieter, the name kept on every line)
        each(l, "|Haddon:WatchX:copy:" .. n .. "|h" .. (marked and (AccentHex() .. "» ") or (run and "|cff4a4a4a" or "|cff707070"))
            .. Date("%H:%M", l.t) .. "|r|h  ", run)
        prev = l
    end
end
local function Words(m) return W.Linkify(W.Pretty(m)) end

-- the talk on the right, again
-- the talk at its end – or, scrolled up in it, kept where you were as lines come ("New lines" to go down)
local function Settle(f)
    local m, keep = f.msg, f.keep
    f.keep = nil
    if f.same then return end   -- (left as it was: where you were in it too)
    if keep and m.SetScrollOffset then
        -- (the new lines: after the last one you had – a full log lets its oldest go as one comes, so not by count)
        local added, copy = 0, f.copy or {}
        for j = #copy, 1, -1 do if copy[j] == keep.last then added = #copy - j break end end
        m:SetScrollOffset(keep.off + added)
        if added > 0 and f.newB then f.newB:Show() end
        return
    end
    if m.ScrollToBottom then m:ScrollToBottom() end
    if f.newB then f.newB:Hide() end
end
-- a whisper's colours: theirs and yours (Battle.net's blue, else the game's pink)
-- theirs in the whisper's colour, yours greyed toward it (the game gives both one colour: who said what, at a glance)
local function Greyed(c) return { c[1] * 0.18 + 0.64, c[2] * 0.18 + 0.64, c[3] * 0.18 + 0.66 } end   -- (a light grey, a hint of theirs)
W.Greyed = Greyed
function W.TalkColors(k)
    if W.IsBN(k) then return ChatColor("BN_WHISPER", { 0, 1, 0.96 }), Greyed(ChatColor("BN_WHISPER_INFORM", { 0, 1, 0.96 })) end
    return ChatColor("WHISPER", { 1, 0.5, 1 }), Greyed(ChatColor("WHISPER_INFORM", { 1, 0.5, 1 }))
end
-- who they are, over a talk (the window's and the quick reply's): their name (KOS / Good / Avoid, Guild by it) and the
-- line under it – level, class, where, your guild's rank, your note. av: their picture, set too
function W.About(k, c, av)
    local fr, mem = W.Friend(k), W.Member(k)
    if W.IsBN(k) then
        if av then SetAvatar(av, "bn", k, BNClass(fr), State(fr), fr and not fr.online) end
        return BN_HEX .. W.Show(k) .. "|r", "Battle.net friend  ·  " .. BNWhere(fr, true)
    end
    local cls = ClassOf(k, c)
    if av then SetAvatar(av, nil, k, cls, State(fr, mem), fr and not fr.online) end
    local mark = Tags(k)
    local rec = W.Record(k)
    local gm = W.Guildmate(k)
    local bits = {}
    local lvl = (fr and fr.online and fr.level) or (gm and gm.level) or (rec and tonumber(rec.level))
    if lvl and lvl > 0 then bits[#bits + 1] = "Level " .. lvl end
    if cls then bits[#bits + 1] = ClassName(cls) end
    local where = (fr and fr.online and fr.area) or (mem and mem.zone)
    if fr and not fr.online then bits[#bits + 1] = "|cff999999Friend, offline|r"
    elseif where and where ~= "" then bits[#bits + 1] = where end
    if gm then bits[#bits + 1] = "|cff40ff40" .. ((gm.rank and gm.rank ~= "") and gm.rank or "Your guild") .. "|r" .. (gm.online and "" or " |cff999999(offline)|r") end
    if rec and rec.note then bits[#bits + 1] = "|cffffff99" .. rec.note .. "|r" end
    return NameHex(k, c) .. W.Show(k) .. "|r" .. (mark and ("  " .. mark) or ""), table.concat(bits, "  ·  ")
end
local function PaintTalk()
    local f = win
    local k = W.sel
    if W.older ~= k then W.older = nil end   -- (another talk: its newest lines first again)
    local m = f.msg   -- (scrolled up in this same talk: where you were, kept)
    -- the same talk with nothing new in it (the guild's or friends' list changed, the window opened again): its lines
    -- not written again – only its top
    local sig = W.TalkSig(k)
    f.same = sig ~= nil and f.talkSig == sig and f.talkK == k
    f.talkSig = sig
    local off = (f.talkK == k and k ~= nil and m.GetScrollOffset) and (tonumber((m:GetScrollOffset())) or 0) or 0
    f.keep = off > 0 and { off = off, last = f.copy and f.copy[#f.copy] } or nil
    f.talkK = k
    f.newL = k and W.newAt[k] or nil
    if not f.same then
        f.msg:Clear()
        f.copy = {}
    end
    local has = k ~= nil
    f.head:SetShown(has); f.sub:SetShown(has); f.bar:SetShown(has); f.av:SetShown(has)
    f.well:SetShown(has)   -- (no talk: its card away too, the words in its place)
    f.empty:SetShown(not has)
    -- a person: Invite (a Battle.net friend's only while they're in WoW) and More; your guild's or group's chat: Copy
    local room = W.IsRoom(k)
    f.invite:SetShown(has and not room and (not W.IsBN(k) or W.BNInvitable(k)))
    f.more:SetShown(has and not room)
    f.copyB:SetShown(has and room)
    if not has then return end
    if k == W.GROUP then   -- your party's or raid's chat: each line in its own colour (a raid warning's red …)
        local g = W.GroupLog() or { lines = {} }
        local name = GroupKind()
        SetAvatar(f.av, "group", name)
        f.head:SetText(GroupHex() .. name .. "|r")
        local okN, n = pcall(GetNumGroupMembers)
        n = okN and tonumber(Plain(n)) or 0
        if W.InGroup() then
            f.sub:SetText("Your " .. name:lower() .. "'s chat" .. (n > 0 and ("  ·  " .. n .. " in it") or ""))
            f.input.hint:SetText("Enter: write to your " .. name:lower())
        else
            f.sub:SetText("You aren't in a group" .. (#g.lines > 0 and " – what was said before" or ""))
            f.input.hint:SetText("Not in a group. Join one to write here")
        end
        local cls = g.cls or {}
        local full = W.FullNames()
        local by = full and W.Levels() or nil
        Lines(f, g.lines, function(l, stamp, run)
            local col = ChatColor(l.c or "PARTY", { 0.67, 0.67, 1 })
            local m = not cls[l.w] and W.Guildmate(l.w)
            local lead = (tostring(l.c or ""):find("LEADER") and (AccentHex() .. "*|r") or "") .. (l.c == "RAID_WARNING" and "|cffff4040!|r " or "")
            local hex = Hex(Color(cls[l.w] or (m and m.class)))
            local who = l.me and MeTag(by) or (full and W.Tag(l.w, hex, by)) or Who(l.w, hex .. (W.Show(l.w):match("^(%S+)") or "?") .. "|r")
            Put(f.msg, stamp, lead .. (who .. ": ") .. Words(l.m), col[1], col[2], col[3])
        end, function(l) return (l.me and MeTag(by, true) or (full and W.Tag(l.w, "", by, true)) or (W.Show(l.w):match("^(%S+)") or "?")) .. ": " end)
        if #g.lines == 0 and not f.same then f.msg:AddMessage("|cff808080Nothing said in your group yet – what's said shows here.|r", 1, 1, 1) end
        Settle(f)
        return
    end
    if k == W.GUILD then
        local g = W.GuildLog() or { lines = {} }
        SetAvatar(f.av, "guild", GuildName())
        f.head:SetText("|cff40ff40" .. GuildName() .. "|r")
        local okN, _, online = pcall(GetNumGuildMembers)
        online = okN and tonumber(Plain(online)) or nil
        f.sub:SetText("Your guild's chat" .. (online and ("  ·  " .. online .. " online") or ""))
        f.input.hint:SetText("Enter: write to your guild")
        local col, cls = ChatColor("GUILD", { 0.25, 1, 0.25 }), g.cls or {}
        local motd = MOTD()
        if motd and not f.same then f.msg:AddMessage("|cff40ff40Message of the day:|r " .. Words(motd), 0.75, 0.75, 0.75) end
        local full = W.FullNames()
        local by = full and W.Levels() or nil
        local lines = W.GuildLines()
        Lines(f, lines, function(l, stamp, run)
            local m = not cls[l.w] and W.Guildmate(l.w)
            local hex = Hex(Color(cls[l.w] or (m and m.class)))
            local who = l.me and MeTag(by) or (full and W.Tag(l.w, hex, by)) or Who(l.w, hex .. (W.Show(l.w):match("^(%S+)") or "?") .. "|r")
            Put(f.msg, stamp, (who .. ": ") .. Words(l.m), col[1], col[2], col[3])
        end, function(l) return (l.me and MeTag(by, true) or (full and W.Tag(l.w, "", by, true)) or (W.Show(l.w):match("^(%S+)") or "?")) .. ": " end)
        if #lines == 0 and not f.same then f.msg:AddMessage("|cff808080Nothing said in your guild yet – what's said shows here.|r", 1, 1, 1) end
        Settle(f)
        return
    end
    local c = W.Find(k)
    local first = W.Show(k):match("^(%S+)") or "?"
    local nameHex = NameHex(k, c)
    local them, me = W.TalkColors(k)
    local head, sub = W.About(k, c, f.av)
    f.head:SetText((W.IsFav(k) and STAR or "") .. head); f.sub:SetText(sub)
    f.input.hint:SetText(W.GameHint() or ("Enter: write to " .. first))
    local to = c and c.to or k
    local full = W.FullNames()
    local by = full and W.Levels() or nil
    Lines(f, c and c.lines or {}, function(l, stamp, run)
        if l.sys then Put(f.msg, stamp, "|cffa0a0a0" .. l.m .. "|r", 1, 1, 1)
        elseif l.me then Put(f.msg, stamp, (MeTag(by) .. ": ") .. Words(l.m), me[1], me[2], me[3])
        else Put(f.msg, stamp, (((full and W.Tag(to, nameHex, by)) or Who(to, nameHex .. first .. "|r")) .. ": ")
            .. Words(l.m), them[1], them[2], them[3]) end
    end, function(l) return l.sys and "" or ((l.me and MeTag(by, true) or (full and W.Tag(to, "", by, true)) or first) .. ": ") end)
    if not (c and #c.lines > 0) and not f.same then f.msg:AddMessage("|cff808080No whispers with " .. first .. " yet – write below.|r", 1, 1, 1) end
    Settle(f)
end

-- the tabs: Chats (how many new), Friends and Guild (how many online) – as wide as the list, shared out
local function PaintTabs()
    local f = win
    local shown = {}
    for _, b in ipairs(f.tabs) do
        local on = b.key == "chats" or (b.key == "guild" and W.GuildTab()) or (b.key == "friends" and W.FriendsTab())
        b:SetShown(on and true or false)
        if on then shown[#shown + 1] = b end
    end
    local w = LIST_W / #shown
    for i, b in ipairs(shown) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", f.tabRow, "TOPLEFT", (i - 1) * w, 0)
        b:SetSize(w, 26)
        local n
        if b.key == "chats" then n = W.Unread(); b.fs:SetText("Chats" .. (n > 0 and ("  " .. AccentHex() .. n .. "|r") or ""))
        elseif b.key == "guild" then n = #W.Roster(); b.fs:SetText("Guild" .. (n > 0 and ("  |cff40ff40" .. n .. "|r") or ""))
        else n = W.FriendsOnline(); b.fs:SetText("Friends" .. (n > 0 and ("  |cff40ff40" .. n .. "|r") or "")) end
        local lit = b.key == W.tab   -- (the one shown: its words bright on the accent's tint; the others muted)
        local c = lit and ns.C.text or ns.C.muted
        b.fs:SetTextColor(c[1], c[2], c[3])
        b.lit:SetShown(lit)
    end
end

-- a row's (or a heading's) place: so far down the list
local HEAD_H = 24
local function Place(row, y)
    if row.y == y then return end
    row.y = y
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", win.left, "TOPLEFT", 0, -y)
    row:SetPoint("TOPRIGHT", win.left, "TOPRIGHT", 0, -y)
end
local function High(e) return e.kind == "head" and HEAD_H or ROW_H end
local PaintList
-- a heading over some of the chats: what they are, in words; History's folds (a click)
local function MakeHead(f)
    local h = CreateFrame("Button", nil, f.left)
    h:SetHeight(HEAD_H)
    h.fs = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h.fs:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 10, 5)
    h.act = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h.act:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -8, 5)
    ns.Modernize(h)
    ns.Font(h.fs, "semibold", 12); h.fs.wxFont = true
    h:SetScript("OnClick", function(self)
        if not self.folds then return end
        W.histOpen = not W.histOpen
        PaintList(W.Entries())
    end)
    return h
end
-- the list on the left, again
PaintList = function(entries)
    local f = win
    local fit = W.fit
    local pins = 0   -- (your guild's and group's chat: always there, on top – the rest scrolls under them)
    while entries[pins + 1] and entries[pins + 1].pin do pins = pins + 1 end
    -- how far it scrolls: till the last one's in view (the headings are lower than the rows)
    local high = (f:GetHeight() or H_DEF) + LIST_Y - BOTTOM
    local space, most = high - pins * ROW_H - GAP, #entries - pins
    while most > 0 and space >= High(entries[pins + most]) do
        space = space - High(entries[pins + most])
        most = most - 1
    end
    W.top = math.max(0, math.min(W.top, most))
    -- which are in view, and where: your guild's and group's chat, a gap, then the rest from where it's scrolled to
    local at, heads, y = {}, 0, 0
    for i = 1, #entries do
        local e = (i <= pins) and entries[i] or entries[W.top + i]
        if i == pins + 1 and pins > 0 then y = y + GAP end
        if not e or y + High(e) > high then break end
        if e.kind == "head" then
            heads = heads + 1
            local h = f.heads[heads] or MakeHead(f)
            f.heads[heads] = h
            Place(h, y)
            h.folds = e.folds
            h.fs:SetText(e.text .. (e.folds and ("  " .. e.n) or ""))
            local hc = e.text == "New" and ns.C.accent or ns.C.muted
            h.fs:SetTextColor(hc[1], hc[2], hc[3])
            h.act:SetText(e.folds and (W.histOpen and "Hide" or "Show") or "")
            h:EnableMouse(e.folds and true or false)
            h:Show()
        elseif #at < fit then
            at[#at + 1] = e
            Place(f.rows[#at], y)
        end
        y = y + High(e)
    end
    for i = heads + 1, #f.heads do f.heads[i]:Hide() end
    if f.pins ~= pins then
        f.pins = pins
        f.pinLine:ClearAllPoints()
        f.pinLine:SetPoint("TOPLEFT", f.left, "TOPLEFT", 6, -pins * ROW_H - math.floor(GAP / 2))
        f.pinLine:SetPoint("TOPRIGHT", f.left, "TOPRIGHT", -6, -pins * ROW_H - math.floor(GAP / 2))
    end
    f.pinLine:SetShown(pins > 0)
    local now = Now()
    for i, row in ipairs(f.rows) do
        local e = at[i]
        row.k, row.kind = e and e.k or nil, e and e.kind or nil
        if not e then row:Hide()
        else
            local on = e.k == W.sel
            row.sel:SetShown(on); row.bar:SetShown(on)
            local room = e.kind == "guild" or e.kind == "group"
            row.mark:SetText(""); row.when:SetText(""); row.prev:SetText("")
            row.prev:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
            local n = 0
            if e.kind == "guild" then
                local g = W.GuildLog() or { lines = {} }
                SetAvatar(row.av, "guild", GuildName())
                row.name:SetText("|cff40ff40" .. GuildName() .. "|r")
                local lines = W.GuildLines()
                local last = lines[#lines]
                row.when:SetText(last and W.When(last.t, now) or "")
                row.prev:SetText(last and W.Pretty((last.me and "You" or (W.Show(last.w):match("^(%S+)") or "?")) .. ": " .. tostring(last.m)) or "Your guild's chat")
                n = tonumber(g.unread) or 0
            elseif e.kind == "group" then   -- (out of a group: faded – "Not in a group", or its last line an hour on)
                local g = W.GroupLog() or { lines = {} }
                local name, inGroup = GroupKind(), W.InGroup()
                SetAvatar(row.av, "group", name, nil, nil, not inGroup)
                row.name:SetText((inGroup and GroupHex() or "|cff8a8aa8") .. name .. "|r")
                local last = g.lines[#g.lines]
                if last and not inGroup and now - (tonumber(last.t) or 0) >= 3600 then last = nil end
                row.when:SetText(last and W.When(last.t, now) or "")
                row.prev:SetText(last and W.Pretty((last.me and "You" or (W.Show(last.w):match("^(%S+)") or "?")) .. ": " .. tostring(last.m))
                    or (inGroup and ("Your " .. name:lower() .. "'s chat") or "Not in a group"))
                n = tonumber(g.unread) or 0
            elseif e.kind == "talk" then
                local c = e.c
                local fr, m = W.Friend(e.k), W.Member(e.k)
                SetAvatar(row.av, W.IsBN(e.k) and "bn" or nil, e.k, W.IsBN(e.k) and BNClass(fr) or ClassOf(e.k, c), State(fr, m))
                row.name:SetText(NameHex(e.k, c) .. W.Show(e.k) .. "|r")
                row.mark:SetText(Tags(e.k) or "")
                row.when:SetText(W.When(c.last, now))
                local last = c.lines[#c.lines]
                row.prev:SetText(last and W.Pretty((last.me and "You: " or "") .. tostring(last.m)) or "–")
                n = tonumber(c.unread) or 0
                if W.Waits(c) then   -- (they wrote last: their line bright, yours stays grey)
                    row.prev:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
                end
            elseif e.kind == "member" then
                local m = e.m
                local c = W.Find(m.name)
                SetAvatar(row.av, nil, m.name, m.class, State(nil, m))
                row.name:SetText(Hex(Color(m.class)) .. W.Show(m.name) .. "|r")
                row.prev:SetText(((m.level and m.level > 0) and ("Level " .. m.level) or "")
                    .. ((m.zone and m.zone ~= "") and (((m.level and m.level > 0) and "  ·  " or "") .. m.zone) or ""))
                row.mark:SetText(m.afk and "|cffffd100AFK|r" or m.dnd and "|cffff8040DND|r" or W.Mark(m.name) or "")
                row.when:SetText(m.rank or "")
                n = c and tonumber(c.unread) or 0
            else   -- a friend
                local fr = e.f
                local c = W.Find(fr.name)
                SetAvatar(row.av, fr.bn and "bn" or nil, fr.name, fr.bn and BNClass(fr) or fr.class, State(fr), not fr.online)
                if fr.bn then
                    row.name:SetText((fr.online and BN_HEX or "|cff808080") .. W.Show(fr.name) .. "|r")
                    row.prev:SetText(BNWhere(fr))
                else
                    row.name:SetText((fr.online and (Hex(Color(fr.class)) .. W.Show(fr.name) .. "|r") or ("|cff808080" .. W.Show(fr.name) .. "|r")))
                    row.prev:SetText(fr.online and (((fr.level and fr.level > 0) and ("Level " .. fr.level) or "Online")
                        .. ((fr.area and fr.area ~= "") and ("  ·  " .. fr.area) or "")) or "Offline")
                end
                row.mark:SetText(fr.online and (fr.afk and "|cffffd100AFK|r" or fr.dnd and "|cffff8040DND|r") or Tags(fr.name) or "")
                row.when:SetText(c and c.last and W.When(c.last, now) or "")
                n = c and tonumber(c.unread) or 0
            end
            row.badge:SetShown(n > 0)
            if n > 0 then
                row.badge.text:SetText(n > 99 and "99+" or tostring(n))
                row.badge:SetWidth(n > 9 and 26 or 18)
                -- (a whisper's in the accent; your guild's and group's, many a day, quiet)
                local bc, tc = room and ns.C.btnEdge or ns.C.accent, room and ns.C.text or ns.C.win
                row.badge.box:Fill(bc[1], bc[2], bc[3], 1)
                row.badge.text:SetTextColor(tc[1], tc[2], tc[3], 1)
                row.prev:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
            end
            -- the lower line: their words, then what they are to you (KOS / Good / Guild), then how many new
            local room4 = 8 + (n > 0 and (n > 9 and 26 or 18) + 6 or 0)
            row.mark:ClearAllPoints()
            row.mark:SetPoint("RIGHT", row, "BOTTOMRIGHT", -room4, 13)
            local mw = (row.mark:GetText() or "") ~= "" and (row.mark:GetStringWidth() or 0) + 6 or 0
            row.prev:SetWidth(math.max(40, LIST_W - 51 - room4 - mw))
            row:Show()
        end
    end
    f.none:SetText(W.tab == "friends" and "No friends yet – add them in the game's Friends list (O). Your Battle.net friends show here too."
        or W.tab == "guild" and "Nobody else in your guild is online."
        or "No whispers yet – when someone whispers you, or you them, they're here.")
    if f.search and not f.search:HasFocus() then
        f.search.hint:SetText(W.tab == "guild" and "Name, class, zone, rank…"
            or W.tab == "friends" and "Search your friends" or "Search your chats")
    end
    if W.query then f.none:SetText("Nobody found. Search by name" .. (W.tab == "guild" and ", class, zone, rank or level" or "") .. ".") end
    f.none:SetShown(#entries == pins)
    if pins > 0 then f.none:SetPoint("TOPLEFT", f.left, "TOPLEFT", 10, -pins * ROW_H - GAP - 10)
    else f.none:SetPoint("TOPLEFT", f.left, "TOPLEFT", 10, -10) end
    PaintTabs()
end

-- how many rows fit: more as it's made taller
local MakeRow
local function Layout()
    local f = win
    local h = f:GetHeight() or H_DEF
    local fit = math.max(1, math.floor((h + LIST_Y - BOTTOM - GAP) / ROW_H))
    for i = #f.rows + 1, fit do f.rows[i] = MakeRow(f, i) end
    if fit ~= W.fit or h ~= W.fitH then
        W.fit, W.fitH = fit, h
        if f:IsShown() then PaintList(W.Entries()) end
    end
end

function W.Paint()
    W.RefreshButton()
    if not (win and win:IsShown()) then return end
    if W.tab == "friends" and not W.FriendsTab() then W.tab = "chats" end
    if W.tab == "guild" and not W.GuildTab() then W.tab = "chats" end
    Layout()
    local entries = W.Entries()
    if W.sel and not W.IsRoom(W.sel) and not W.Find(W.sel) and not W.Friend(W.sel) and not W.Member(W.sel) then W.sel = nil end
    if W.sel == W.GUILD and not W.GuildTab() then W.sel = nil end
    if W.sel == W.GROUP and not W.GroupTab() then W.sel = nil end
    if not W.sel then   -- (the first with something new, else the newest talk, else your guild)
        local talks = W.List()
        for _, e in ipairs(talks) do if (tonumber(e.c.unread) or 0) > 0 then W.sel = e.k break end end
        if not W.sel and talks[1] and W.tab ~= "guild" then W.sel = talks[1].k end
        if not W.sel and W.GuildTab() then W.sel = W.GUILD end
    end
    if W.newK and W.newK ~= W.sel then W.newAt[W.newK] = nil end   -- (left that talk: its "New" line gone)
    W.newK = W.sel
    if W.sel == W.GUILD then W.MarkRead(W.sel, W.GuildLog())
    elseif W.sel == W.GROUP then W.MarkRead(W.sel, W.GroupLog())
    elseif W.sel then W.MarkRead(W.sel, W.Find(W.sel)) end
    PaintList(entries)
    PaintTalk()
    if win.bar and win.bar.lit and win.Lit then win.Lit(true) end   -- (another talk while you write: its colour)
    W.RefreshButton()
end
-- something changed: the window again a moment later (once, however much changed); the icon's number now
-- lists: only who's in your group, your friends or guild changed (a battleground's roster: all the time) – not what's
-- unread, so the button stays as it is
function W.Changed(lists)
    if not lists then W.RefreshButton() end
    if not (win and win:IsShown()) or W.soon then return end
    W.soon = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.1, function() W.soon = nil; ns.Safe("whispers", W.Paint) end)
    else W.soon = nil; W.Paint() end
end

local STATE_WORD = { wow = "|cff40ff40Online|r", bn = "On Battle.net, not in the game", afk = "|cffffd100Away|r", dnd = "|cffff8040Busy|r" }
local function RowTip(self)
    if not self.k then return end
    local K = ns.Kit
    if self.kind == "guild" then K.Tip(self, GuildName(), "Your guild's chat – click: read it, write to them") return end
    if self.kind == "group" then K.Tip(self, GroupKind(), "Your group's chat – click: read it, write to them", "there while you're in a group") return end
    if W.IsBN(self.k) then
        K.Tip(self, BN_HEX .. W.Show(self.k) .. "|r", self.k:sub(4), BNWhere(W.Friend(self.k)), "Click: write to them")
        return
    end
    local m = W.Member(self.k)
    if self.kind == "member" and m then
        K.Tip(self, Hex(Color(m.class)) .. W.Show(m.name) .. "|r",
            "|cff40ff40" .. (m.rank or "Your guild") .. "|r" .. ((m.level and m.level > 0) and ("  ·  Level " .. m.level) or "")
                .. (m.class and ("  " .. ClassName(m.class)) or ""),
            m.zone, (m.note and m.note ~= "") and ("|cffffff99" .. m.note .. "|r") or nil, W.Mark(m.name), "Click: write to them")
        return
    end
    K.Tip(self, W.Show(self.k), W.Mark(self.k), self.kind == "talk" and W.Waits(W.Find(self.k)) and "They wrote last, waiting for your answer" or nil,
        STATE_WORD[self.av.state or ""],
        self.kind == "talk" and "Click: the talk  ·  Right-click: forget it" or "A friend – click: write to them")
end
-- the emoji to pick: click one – its words in the line
local function BuildPicker(f)
    local p = CreateFrame("Frame", "WatchXEmojiPicker", f)
    picker = p
    local COLS, CELL, HEAD = 8, 26, 18
    local rows1, rows2 = math.ceil(#W.EMOJI / COLS), math.ceil(#W.TWITCH / COLS)
    p:SetSize(COLS * CELL + 12, (rows1 + rows2) * CELL + HEAD + 12)
    p:SetFrameStrata("DIALOG")
    p:EnableMouse(true)
    Kit().Flat(p, 0.97)
    -- the emoji, then Twitch's words (as the emoji nearest them)
    local cells = {}
    for _, e in ipairs(W.EMOJI) do cells[#cells + 1] = e end
    local tw = p:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    tw:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -8 - rows1 * CELL)
    tw:SetText("Twitch")
    for _, e in ipairs(W.TWITCH) do cells[#cells + 1] = e end
    for i, e in ipairs(cells) do
        local b = CreateFrame("Button", nil, p)
        b:SetSize(CELL, CELL)
        local j, y0 = i, 6
        if i > #W.EMOJI then j, y0 = i - #W.EMOJI, 6 + rows1 * CELL + HEAD end
        b:SetPoint("TOPLEFT", p, "TOPLEFT", 6 + ((j - 1) % COLS) * CELL, -y0 - math.floor((j - 1) / COLS) * CELL)
        local t = b:CreateTexture(nil, "ARTWORK")
        t:SetSize(20, 20)
        t:SetPoint("CENTER")
        t:SetTexture(W.EMOJI_PATH .. e[1])
        ns.RoundBox(b, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.08)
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
    p:SetPoint("BOTTOMRIGHT", f.smile, "TOPRIGHT", 0, 8)
    p:Hide()
    return p
end

-- a Battle.net friend you can ask into your group: in WoW now
function W.BNInvitable(k)
    local fr = W.IsBN(k) and W.Friend(k)
    return fr and fr.online and fr.inWow and (fr.gid ~= nil or fr.char ~= nil) and true or false
end
local function Invite(k)
    local inv = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
    if W.IsBN(k) then   -- (a Battle.net friend: through Battle.net, as the game's friends list does – else their character)
        local fr = W.Friend(k)
        if not (fr and fr.inWow) then return false end
        if fr.gid and BNInviteFriend then return (pcall(BNInviteFriend, fr.gid)) end
        if fr.char and inv then return (pcall(inv, fr.char)) end
        return false
    end
    local c = W.Find(k)
    if inv and k then return (pcall(inv, c and c.to or k)) end
    return false
end
W.Invite = Invite   -- (Auto accept's word: the same way)
-- one not on your friends list yet: onto it (the game's own list)
function W.AddFriend(k)
    if type(k) ~= "string" or W.IsRoom(k) or W.IsBN(k) then return false end
    local add = (C_FriendList and C_FriendList.AddFriend) or AddFriend
    if not add then return false end
    local c = W.Find(k)
    local ok = pcall(add, c and c.to or k)
    W.friendsAt = nil
    return ok
end
-- right-click a name: favourite, write, invite, add friend, forget
function W.RowMenu(row)
    local k = row.k
    if not k or W.IsRoom(k) or not ns.ShowMenu then return end
    local fav = W.IsFav(k)
    local items = {
        { fav and "Take off favourites" or (STAR .. AccentHex() .. "Favourite|r – on top of your chats"), function() W.SetFav(k, not fav) end },
        { "Write to them", function() W.sel = k; W.Paint(); if win.input.SetFocus then win.input:SetFocus() end end },
    }
    if not W.IsBN(k) or W.BNInvitable(k) then items[#items + 1] = { "|cff40ff40Invite|r", function() Invite(k) end } end
    if not W.IsBN(k) and not W.Friend(k) then items[#items + 1] = { "Add friend", function() W.AddFriend(k) end } end
    if row.kind == "talk" then
        items[#items + 1] = { "", head = true }
        items[#items + 1] = { "|cff909090Forget the talk...|r", function() StaticPopup_Show("WATCHX_WHISPERS_FORGET", W.Show(k), nil, k) end }
    end
    ns.ShowMenu(row, W.Show(k), items)
end

-- More, up top: the rest of what you can do with who you're talking to
function W.MoreMenu(anchor)
    local k = W.sel
    if not k or W.IsRoom(k) or not ns.ShowMenu then return end
    local fav, bn = W.IsFav(k), W.IsBN(k)
    local rec, key = nil, nil
    if not bn then rec, key = W.Record(k) end
    local items = { { fav and "Take off favourites" or "Favourite, on top of your chats", function() W.SetFav(k, not fav); W.Paint() end } }
    if not bn and ns.SetGood then
        local good = rec and rec.good
        items[#items + 1] = { good and "Take off your Good list" or "Put on your Good list", function() ns.SetGood(W.Show(k), not good); W.Paint() end }
    end
    if rec and ns.ShowPlayerCard then items[#items + 1] = { "Player card", function() ns.ShowPlayerCard(key) end } end
    if not bn and not W.Friend(k) then items[#items + 1] = { "Add friend", function() W.AddFriend(k) end } end
    items[#items + 1] = { "Copy the chat", function() W.CopyTalk() end }
    if W.Find(k) then
        items[#items + 1] = { "", head = true }
        items[#items + 1] = { "|cff909090Forget the talk...|r", function() StaticPopup_Show("WATCHX_WHISPERS_FORGET", W.Show(k), nil, k) end }
    end
    ns.ShowMenu(anchor, W.Show(k), items)
end

-- the talk drawn again where you are in it (not down to its end)
local function Repaint()
    local m = win and win:IsShown() and win.msg
    if not m then return end
    local off = m.GetScrollOffset and m:GetScrollOffset()
    W.Paint()
    if off and off > 0 and m.SetScrollOffset then m:SetScrollOffset(off) end
end
-- words to copy: in a box, marked – Ctrl+C (the game can't put them on the clipboard itself). line: a line of the
-- talk (its number) – marked there too while the box is up; Ctrl+C: "Copied", and the box goes
local copyBox
function W.Copy(text, title, line)
    text = tostring(text or "")
    if not copyBox then
        local K = Kit()
        local c = CreateFrame("Frame", "WatchXChatCopy", UIParent)
        copyBox = c
        c:SetSize(560, 320)
        c:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
        c:SetFrameStrata("DIALOG")
        c:SetToplevel(true)
        c:SetClampedToScreen(true)
        c:EnableMouse(true)
        c:SetMovable(true)
        c:RegisterForDrag("LeftButton")
        c:SetScript("OnDragStart", c.StartMoving)
        c:SetScript("OnDragStop", c.StopMovingOrSizing)
        c.title = K.Window(c, "Copy")
        K.CloseX(c)
        c.hint = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        c.hint:SetPoint("TOPLEFT", c, "TOPLEFT", 18, -40)
        local well = CreateFrame("Frame", nil, c)   -- (the words in a field)
        well:SetPoint("TOPLEFT", c, "TOPLEFT", 10, -56)
        well:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -10, 10)
        local box = ns.RoundBox(well, 6)
        box:Fill(ns.C.field[1], ns.C.field[2], ns.C.field[3], 1)
        box:Edge(ns.C.fieldEdge[1], ns.C.fieldEdge[2], ns.C.fieldEdge[3], 1)
        local sf = CreateFrame("ScrollFrame", nil, c, "UIPanelScrollFrameTemplate")
        sf:SetFrameLevel((well:GetFrameLevel() or 1) + 1)
        sf:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -60)
        sf:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -34, 16)
        local eb = CreateFrame("EditBox", "WatchXChatCopyText", sf)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetFontObject(ChatFontNormal or GameFontHighlight)
        eb:SetWidth(500)
        eb:SetScript("OnEscapePressed", function() c:Hide() end)
        eb:SetScript("OnKeyDown", function(_, key)   -- (Ctrl+C – Cmd+C on a Mac: copied – said so, then away)
            if key ~= "C" or not ((IsControlKeyDown and IsControlKeyDown()) or (IsMetaKeyDown and IsMetaKeyDown())) then return end
            c.hint:SetText("|cff40ff40Copied. Paste it where you like|r")
            c.gen = (c.gen or 0) + 1
            local gen = c.gen
            if C_Timer and C_Timer.After then C_Timer.After(0.8, function() if c.gen == gen then c:Hide() end end) end
        end)
        c:SetScript("OnHide", function() c.gen = (c.gen or 0) + 1; if W.mark then W.mark = nil; Repaint() end end)
        eb:SetScript("OnTextChanged", function(self, user)   -- (to copy, not to change)
            if user and self:GetText() ~= c.text then self:SetText(c.text); self:HighlightText() end
        end)
        sf:SetScrollChild(eb)
        c.eb = eb
        tinsert(UISpecialFrames, "WatchXChatCopy")
    end
    copyBox.text = text
    copyBox.gen = (copyBox.gen or 0) + 1
    copyBox.hint:SetText(title or (line and "This line, marked – Ctrl+C copies it (or mark a part of it with the mouse)")
        or "Marked – Ctrl+C copies it (Ctrl+A marks it all again)")
    copyBox.eb:SetText(text)
    copyBox:ClearAllPoints()
    if line and win and win:IsShown() then   -- (a line: small, over the talk)
        copyBox:SetSize(math.max(420, math.min(640, (win.msg:GetWidth() or 500))), 120)
        copyBox:SetPoint("TOP", win.msg, "TOP", 0, 0)
    else
        copyBox:SetSize(560, 320)
        copyBox:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    end
    copyBox.eb:SetWidth((copyBox:GetWidth() or 560) - 60)
    copyBox:Show()
    if line ~= W.mark then W.mark = line; Repaint() end
    if copyBox.Raise then copyBox:Raise() end
    copyBox.eb:SetFocus()
    copyBox.eb:HighlightText()
    return copyBox
end
function W.CopyFrame() return copyBox end
function W.CopyTalk()   -- (the whole talk)
    return W.Copy(table.concat(win and win.copy or {}, "\n"), "The whole talk – mark what you want with the mouse (or all of it: Ctrl+A), Ctrl+C copies it")
end

-- a link in the talk: an item, a spell, a quest … – its tooltip; a name – write to them; a time – copy the line;
-- a web address – copy it. Shift-click an item: it into your line.
local function LinkEnter(self, link)
    local kind = link:match("^addon:WatchX:(%a+)")
    GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
    if kind == "copy" then GameTooltip:SetText("Click: copy this line", 1, 1, 1)
    elseif kind == "url" then GameTooltip:SetText("Click: copy the link", 1, 1, 1); GameTooltip:AddLine("then paste it in your browser", 0.7, 0.7, 0.7)
    elseif link:find("^player:") then
        GameTooltip:SetText(W.Show(link:match("^player:([^:]+)") or "?"), ns.C.text[1], ns.C.text[2], ns.C.text[3])
        GameTooltip:AddLine("Click: write to them", 0.7, 0.7, 0.7)
    elseif not pcall(GameTooltip.SetHyperlink, GameTooltip, link) then GameTooltip:Hide() return end
    GameTooltip:Show()
end
function W.LinkClick(self, link, text, which)
    if type(link) ~= "string" then return end
    local kind, rest = link:match("^addon:WatchX:(%a+):(.*)$")
    if kind == "copy" then W.Copy(win and win.copy and win.copy[tonumber(rest)] or "", nil, tonumber(rest)) return end
    if kind == "older" then W.older = W.sel; W.Paint() return end
    if kind == "url" then W.Copy(rest, "The link, marked – Ctrl+C copies it, then paste it in your browser") return end
    local name = link:match("^player:([^:]+)")
    if name and which ~= "RightButton" then
        if not (ns.IsMe and ns.IsMe(name)) then W.Open(name) end
        return
    end
    if IsShiftKeyDown and IsShiftKeyDown() and not name and win and win.input and win.bar:IsShown() then
        win.input:Insert(text or "")
        win.input:SetFocus()
        return
    end
    if SetItemRef then pcall(SetItemRef, link, text, which, self) end
end
-- an item shift-clicked (in your bags, a link …) while you write in the window: it into your line. Both of the game's
-- ways caught – the old name and ChatFrameUtil's (other addons' windows call that one straight); one click through
-- both (one calls the other) puts it in once.
-- you're writing in the window's line or the quick reply's (the auction house tab asks: a shift-click is for your line then)
function W.Writing()
    local q = W.quick
    return ((q and q:IsShown() and q.input and q.input:HasFocus()) or (win and win:IsShown() and win.input and win.input:HasFocus())) and true or false
end
local lastLink, lastLinkAt
function W.InsertLink(text)
    local q = W.quick   -- (the quick reply's line, or the window's)
    local box = (q and q:IsShown() and q.input:HasFocus() and q.input) or (win and win:IsShown() and win.input:HasFocus() and win.input)
    if type(text) ~= "string" or not box then return false end
    local now = GetTime and GetTime() or 0
    if text == lastLink and now == lastLinkAt then return true end   -- (the same click, through the other way)
    lastLink, lastLinkAt = text, now
    box:Insert(text)
    return true
end
if hooksecurefunc and ChatEdit_InsertLink then hooksecurefunc("ChatEdit_InsertLink", function(text) W.InsertLink(text) end) end
if hooksecurefunc and type(ChatFrameUtil) == "table" and type(ChatFrameUtil.InsertLink) == "function" then
    pcall(hooksecurefunc, ChatFrameUtil, "InsertLink", function(text) W.InsertLink(text) end)
end

-- a row on the left: their picture, name, the last line (or level and where), when, how many new
MakeRow = function(f, i)
    local C = ns.C
    local A = C.accent
    local row = CreateFrame("Button", nil, f.left)
    row:SetHeight(ROW_H)
    Place(row, (i - 1) * ROW_H)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.sel = ns.RoundBox(row, 6, "BACKGROUND", 1)   -- (picked: the accent's tint, a short bar of it on the left)
    row.sel:Fill(A[1], A[2], A[3], 0.13)
    row.bar = Tex(row, "ARTWORK", A[1], A[2], A[3], 1)
    row.bar:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -9); row.bar:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 9)
    row.bar:SetWidth(2)
    ns.RoundBox(row, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)
    row.av = Avatar(row, 32)
    row.av:SetPoint("LEFT", row, "LEFT", 9, 0)
    row.when = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.when:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -9)
    row.mark = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.mark:SetPoint("RIGHT", row, "BOTTOMRIGHT", -8, 13)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetPoint("TOPLEFT", row.av, "TOPRIGHT", 10, 0)
    row.name:SetPoint("RIGHT", row.when, "LEFT", -6, 0)
    row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
    -- how many new: a pill in the accent on the right
    row.badge = CreateFrame("Frame", nil, row)
    row.badge:SetSize(18, 16)
    row.badge:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -8, 5)
    row.badge.box = ns.RoundBox(row.badge, 8, "ARTWORK")
    row.badge.box:Fill(A[1], A[2], A[3], 1)
    row.badge.text = row.badge:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.badge.text:SetPoint("CENTER", 0, 0)
    row.badge:Hide()
    row.prev = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    row.prev:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
    row.prev:SetWidth(LIST_W - 60)   -- (as wide as there's room for: PaintList)
    row.prev:SetJustifyH("LEFT"); row.prev:SetWordWrap(false)
    ns.Modernize(row)   -- (in the look now: a row made while the window shows isn't swapped till it shows again)
    -- who it is first: the name larger and heavier than the line under it, the time small and quiet
    ns.Font(row.name, "semibold", 14); row.name.wxFont = true
    ns.Font(row.when, "regular", 11); row.when.wxFont = true
    row.badge.text:SetTextColor(C.win[1], C.win[2], C.win[3], 1)
    row:SetScript("OnClick", function(self, which)
        if not self.k then return end
        if which == "RightButton" then W.RowMenu(self) return end
        W.sel = self.k
        W.Paint()
    end)
    row:SetScript("OnEnter", RowTip)
    row:SetScript("OnLeave", GameTooltip_Hide)
    row:Hide()
    return row
end

-- a square drawn in lines (the maximize button's)
local function Square(parent, size, x, y)
    local s = CreateFrame("Frame", nil, parent)
    s:SetSize(size, size)
    s:SetPoint("CENTER", parent, "CENTER", x or 0, y or 0)
    local c = ns.C.muted
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 1 }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = s:CreateTexture(nil, "ARTWORK")
        t:SetColorTexture(c[1], c[2], c[3], 1)
        t:SetPoint(side[1], s, side[1], 0, 0)
        t:SetPoint(side[2], s, side[2], 0, 0)
        if side[3] then t:SetHeight(side[3]) else t:SetWidth(1) end
    end
    return s
end
local function IconButton(f, tip)
    local b = CreateFrame("Button", nil, f)
    b:SetSize(26, 26)   -- (as big as the X beside it)
    ns.RoundBox(b, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.07)
    b:SetScript("OnEnter", function(self) ns.Kit.Tip(self, tip()) end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    return b
end

-- its background, as see-through as picked (the tabs', the search's, the talk's and the line's boxes with it)
function W.ApplyAlpha()
    local f = win
    if not f then return end
    local a = W.Alpha()
    local c = f.bgRGB
    if f.bg then f.bg:SetColorTexture(c[1], c[2], c[3], a)
    elseif f.SetBackdropColor then f:SetBackdropColor(c[1], c[2], c[3], a) end
    for _, p in ipairs(f.panels) do local pc = p[2] p[1]:Fill(pc[1], pc[2], pc[3], a) end   -- { box, colour }
    f.alpha = a
end
-- the talk's words (and the line you write in): the window's own font at the game's chat size – or a font and size you pick
-- (Settings > Chat; the fonts: WatchX's list, each written in itself)
W.FONT_SIZES = { { 0, "As the game's chat" }, { 11, "11" }, { 12, "12" }, { 13, "13" }, { 14, "14" }, { 15, "15" }, { 16, "16" },
    { 18, "18" }, { 20, "20" }, { 22, "22" } }
local function ChatFontOf()
    local o = ChatFontNormal or GameFontHighlight
    local ok, file, size, flags = false, nil, nil, nil
    if type(o) == "table" and o.GetFont then ok, file, size, flags = pcall(o.GetFont, o) end
    if ok and type(file) == "string" and file ~= "" then return file, tonumber(size) or 14, flags or "" end
    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, ""
end
function W.FontKey()
    local k = db() and db().whispersFont
    return (k and ns.BarFontEntry and ns.BarFontEntry(k)) and k or nil
end
function W.FontSize() return tonumber(db() and db().whispersFontSize) or 0 end
function W.FontName() local k = W.FontKey() return k and ns.BarFontName(k) or "WatchX's own" end
function W.ApplyFont()
    local f, q = win, W.quick
    if not (f or q) then return end
    local file, size, flags = ChatFontOf()
    local k = W.FontKey()
    if k then file = ns.BarFontFile(ns.BarFontEntry(k)) or file else file, flags = ns.FONTS.regular, "" end
    if W.FontSize() > 0 then size = W.FontSize() end
    for _, fs in ipairs({ f and f.msg or false, f and f.input or false, q and q.msg or false, q and q.input or false }) do
        if fs and fs.SetFont then
            local ok, set = pcall(fs.SetFont, fs, file, size, flags)
            if not ok or set == false then pcall(fs.SetFont, fs, ChatFontOf()) end   -- (one this client lacks: the game's)
        end
    end
    if f then f.fontFile, f.fontSize = file, size end
    if f and f:IsShown() and f.rows then W.Paint() end   -- (broken anew)
end
function W.SetFont(k)
    db().whispersFont = (k ~= "bars" and k) or nil   -- ("bars": the list's first line – the window's own)
    W.ApplyFont()
    if W.fontRow then W.fontRow() end
end
function W.SetFontSize(v)
    db().whispersFontSize = (tonumber(v) or 0) > 0 and tonumber(v) or nil
    W.ApplyFont()
end
-- the square by the X: as big as the screen allows (a little room round it) – and back
function W.Maximize(on)
    local f = win
    if not f then return end
    if on == nil then on = not f.max end
    local K = Kit()
    if on and not f.max then
        f.max = true
        local sw, sh = UIParent:GetWidth() or 1280, UIParent:GetHeight() or 800
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        f:SetSize(math.floor(sw * 0.86), math.floor(sh * 0.86))
    elseif not on and f.max then
        f.max = nil
        local s = db() and db().whispersSize
        f:SetSize(Clamp(type(s) == "table" and s[1] or W_DEF, W_MIN, 3000), Clamp(type(s) == "table" and s[2] or H_DEF, H_MIN, 2000))
        K.LoadPoint(f, "whispersPoint", { "CENTER", "CENTER", 0, 60 })
    end
    f.maxB.big:SetShown(not f.max); f.maxB.a:SetShown(f.max and true or false); f.maxB.b:SetShown(f.max and true or false)
    f.grip:SetShown(not f.max)
    Layout()
    W.Paint()
end

local function Build()
    local K = Kit()
    local f = CreateFrame("Frame", "WatchXWhispers", UIParent)
    win = f
    local s = db() and db().whispersSize
    f:SetSize(Clamp(type(s) == "table" and s[1] or W_DEF, W_MIN, 3000), Clamp(type(s) == "table" and s[2] or H_DEF, H_MIN, 2000))
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(W_MIN, H_MIN)
    elseif f.SetMinResize then f:SetMinResize(W_MIN, H_MIN) end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if self.max then return end   -- (big: where it was before kept)
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "whispersPoint")
    end)
    K.LoadPoint(f, "whispersPoint", { "CENTER", "CENTER", 0, 60 })
    K.Window(f, "Chat")
    local r, g, b = nil, nil, nil
    if f.GetBackdropColor then r, g, b = f:GetBackdropColor() end
    f.bgRGB = type(r) == "number" and { r, g, b } or { (ns.STONE or {})[1] or 0.1, (ns.STONE or {})[2] or 0.09, (ns.STONE or {})[3] or 0.07 }
    f.panels = {}
    tinsert(UISpecialFrames, "WatchXWhispers")   -- (Esc shuts it)
    f:HookScript("OnShow", function() W.Paint(); W.BindEnter(true) end)   -- (hooked: the look's own OnShow stays)
    f:SetScript("OnHide", function() W.shutAt = Now(); if W.newK and W.newK ~= (W.quick and W.quick:IsShown() and W.quick.k) then W.newAt[W.newK] = nil end; W.newK = nil; if picker then picker:Hide() end; if f.input then f.input:ClearFocus() end; W.BindEnter(false); W.RefreshButton() end)
    f:SetScript("OnSizeChanged", function()
        if f.rows then Layout() end
        -- the lines broken anew for the new width, once the dragging rests
        f.sizeN = (f.sizeN or 0) + 1
        local n = f.sizeN
        C_Timer.After(0.15, function() if f.sizeN == n and f:IsShown() and f.msg then ns.Safe("whispers", W.Paint) end end)
    end)
    -- up top: the settings, big / back, shut
    local close = K.CloseX(f)
    local maxB = IconButton(f, function() return f.max and "Back to its size" or "As big as the screen allows", "Drag its lower right corner: any size" end)
    maxB:SetPoint("RIGHT", close, "LEFT", -2, 0)
    maxB.big = Square(maxB, 11)
    maxB.a = Square(maxB, 8, 2, 2)
    maxB.b = Square(maxB, 8, -2, -2)
    maxB.a:Hide(); maxB.b:Hide()
    maxB:SetScript("OnClick", function() W.Maximize() end)
    f.maxB = maxB
    local gear = IconButton(f, function() return "Settings", "How long they're kept, how see-through, a sound …" end)
    gear:SetPoint("RIGHT", maxB, "LEFT", -4, 0)
    gear.icon = gear:CreateTexture(nil, "ARTWORK")
    gear.icon:SetSize(16, 16); gear.icon:SetPoint("CENTER")
    gear.icon:SetTexture(GEAR)
    gear:SetScript("OnClick", function() if ns.OpenWindow then ns.OpenWindow("whispers") end end)
    f.gear = gear
    local C, A = ns.C, ns.C.accent
    -- the tabs: Chats, Friends, Guild – up on the title's row, beside it; the one shown on
    -- the accent's tint
    f.tabRow = CreateFrame("Frame", nil, f)
    if f.plateText then f.tabRow:SetPoint("LEFT", f.plateText, "RIGHT", 16, 0)
    else f.tabRow:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 60, -8) end
    f.tabRow:SetSize(LIST_W, 26)
    f.tabs = {}
    for i, t in ipairs({ { "chats", "Chats" }, { "friends", "Friends" }, { "guild", "Guild" } }) do
        local b = CreateFrame("Button", nil, f.tabRow)
        b:SetSize(LIST_W / 3, 26)
        b:SetPoint("TOPLEFT", f.tabRow, "TOPLEFT", (i - 1) * LIST_W / 3, 0)
        b.lit = ns.RoundBox(b, 6, "BACKGROUND", 1)
        b.lit:Fill(A[1], A[2], A[3], 0.13)
        b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        b.fs:SetPoint("CENTER", b, "CENTER", 0, 0)
        b.fs:SetText(t[2])
        ns.RoundBox(b, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)
        b.key = t[1]
        b:SetScript("OnClick", function(self)
            W.tab = self.key; W.top = 0
            if f.search then f.search:SetText(""); f.search:ClearFocus() end
            W.query = nil
            if self.key == "friends" then W.friendsAt = nil; if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end end
            if self.key == "guild" then W.rosterAt = nil; W.AskRoster(); W.sel = W.GUILD end
            W.Paint()
        end)
        f.tabs[i] = b
    end
    -- the search: a name (in your guild also a class, a zone, a rank, a level) – the list shows who's found
    local sb = CreateFrame("EditBox", "WatchXWhispersSearch", f)
    sb:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, SEARCH_Y)
    sb:SetSize(LIST_W, 22)
    sb:SetFontObject(ChatFontNormal or GameFontHighlight)
    sb:SetAutoFocus(false)
    sb:SetMaxLetters(40)
    if sb.SetTextInsets then sb:SetTextInsets(24, 22, 0, 0) end
    local sbBox = ns.RoundBox(sb, 6)   -- (a field: dark, its thin edge)
    sbBox:Edge(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
    f.panels[#f.panels + 1] = { sbBox, C.field }
    sb.icon = ns.Icon(sb, "search", 13, C.muted)
    sb.icon:SetPoint("LEFT", sb, "LEFT", 7, 0)
    sb.hint = sb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sb.hint:SetPoint("LEFT", sb, "LEFT", 24, 0)
    sb.hint:SetPoint("RIGHT", sb, "RIGHT", -22, 0)   -- (kept inside the box: cut, not over the edge)
    sb.hint:SetJustifyH("LEFT")
    sb.hint:SetWordWrap(false)
    sb.hint:SetText("Search")
    sb.clear = CreateFrame("Button", nil, sb)   -- (a small x: empties it)
    sb.clear:SetSize(16, 16)
    sb.clear:SetPoint("RIGHT", sb, "RIGHT", -4, 0)
    local x = ns.Icon(sb.clear, "close", 11, C.muted)
    x:SetPoint("CENTER")
    ns.RoundBox(sb.clear, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.08)
    sb.clear:SetScript("OnClick", function() sb:SetText(""); sb:ClearFocus() end)
    sb.clear:Hide()
    sb:SetScript("OnTextChanged", function(self)
        local t = (self:GetText() or ""):match("^%s*(.-)%s*$"):lower()
        W.query = t ~= "" and t or nil
        self.hint:SetShown(t == "" and not self:HasFocus())
        self.clear:SetShown(t ~= "")
        W.top = 0
        PaintList(W.Entries())
    end)
    sb:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    sb:SetScript("OnEditFocusLost", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
    sb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); f:Hide() end)
    sb:SetScript("OnEnterPressed", function(self)   -- (one found: theirs)
        self:ClearFocus()
        local found = W.Entries()
        if #found == 1 then W.sel = found[1].k; W.Paint() end
    end)
    f.search = sb
    -- the left: the list
    local left = CreateFrame("Frame", nil, f)
    f.left = left
    left:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, LIST_Y)
    left:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, BOTTOM)
    left:SetWidth(LIST_W)
    -- its own box under the rows: the chats stay readable with the window see-through (Settings > Chat)
    local listBox = ns.RoundBox(left, 8, "BACKGROUND", -8)
    listBox:Fill(C.win[1], C.win[2], C.win[3], 1)
    f.panels[#f.panels + 1] = { listBox, C.win }
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel", function(_, d) W.top = math.max(0, W.top - d * 2); PaintList(W.Entries()) end)
    local line = Tex(f, "BORDER", C.line[1], C.line[2], C.line[3], 1)   -- (the list and the talk apart)
    line:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + LIST_W + 5, TABS_Y)
    line:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD + LIST_W + 5, BOTTOM)
    line:SetWidth(1)
    f.rows, f.heads = {}, {}
    f.pinLine = Tex(left, "ARTWORK", C.line[1], C.line[2], C.line[3], 1)
    f.pinLine:SetHeight(1)
    f.pinLine:Hide()
    f.none = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.none:SetPoint("TOPLEFT", left, "TOPLEFT", 10, -10)
    f.none:SetWidth(LIST_W - 20)
    f.none:SetJustifyH("LEFT")
    -- the right: who, the talk, the line to write in
    f.av = Avatar(f, 38)
    f.av:SetPoint("TOPLEFT", f, "TOPLEFT", RX, -40)
    f.head = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.head:SetPoint("TOPLEFT", f.av, "TOPRIGHT", 10, -1)
    f.head:SetJustifyH("LEFT"); f.head:SetWordWrap(false)
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -4)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -(PAD + 146), 0)
    f.sub:SetJustifyH("LEFT"); f.sub:SetWordWrap(false)
    -- on the right of it: Invite and More (their menu) – your guild's and group's chat: Copy
    f.more = K.Button(f, "More", 58, 24, function(self) W.MoreMenu(self) end)
    f.more:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -47)
    f.invite = K.Button(f, "Invite", 64, 24, function() if W.sel then Invite(W.sel) end end)
    f.invite:SetPoint("RIGHT", f.more, "LEFT", -6, 0)
    f.head:SetPoint("RIGHT", f.invite, "LEFT", -8, 0)
    local copyB = K.Button(f, "Copy", 58, 24, function() W.CopyTalk() end)
    copyB:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -47)
    copyB:HookScript("OnEnter", function(self) ns.Kit.Tip(self, "Copy the chat", "Puts it all in a box, selected. Then press Ctrl+C", "To copy one line, click its time") end)
    copyB:HookScript("OnLeave", GameTooltip_Hide)
    f.copyB = copyB
    local well = CreateFrame("Frame", nil, f)   -- (the talk on a card of its own)
    well:SetPoint("TOPLEFT", f, "TOPLEFT", RX, -88)
    well:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, BOTTOM + 40)
    local wellBox = ns.RoundBox(well, 8)
    wellBox:Edge(C.line[1], C.line[2], C.line[3], 1)
    f.panels[#f.panels + 1] = { wellBox, C.card }
    f.well = well
    local msg = CreateFrame("ScrollingMessageFrame", nil, f)
    msg:SetFrameLevel((well:GetFrameLevel() or 1) + 1)   -- (over its card)
    msg:SetPoint("TOPLEFT", f, "TOPLEFT", RX + 8, -94)
    msg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD - 8, BOTTOM + 46)
    msg:SetFontObject(ChatFontNormal or GameFontHighlight)
    msg:SetJustifyH("LEFT")
    msg:SetFading(false)
    if msg.SetSpacing then msg:SetSpacing(4) end   -- (a line apart from the next)
    if msg.SetIndentedWordWrap then msg:SetIndentedWordWrap(false) end   -- (a long one's next rows: Put breaks them)
    msg:SetMaxLines(W.GUILD_LINES + 60)
    msg:SetHyperlinksEnabled(true)
    msg:SetScript("OnHyperlinkClick", function(self, link, text, which) W.LinkClick(self, link, text, which) end)
    msg:SetScript("OnHyperlinkEnter", LinkEnter)
    msg:SetScript("OnHyperlinkLeave", GameTooltip_Hide)
    msg:EnableMouse(true)
    msg:EnableMouseWheel(true)
    msg:SetScript("OnMouseWheel", function(self, d)
        if d > 0 then self:ScrollUp() else self:ScrollDown() end
        if f.newB and (tonumber(self.GetScrollOffset and self:GetScrollOffset()) or 0) == 0 then f.newB:Hide() end
    end)
    f.msg = msg
    -- new lines below while you read further up: a button down to them
    local newB = K.Button(f, AccentHex() .. "New lines|r", 112, 22, function(self)
        msg:ScrollToBottom()
        self:Hide()
    end)
    local fs = newB:GetFontString()   -- (its words a little left: a down arrow after them)
    if fs then fs:ClearAllPoints(); fs:SetPoint("CENTER", newB, "CENTER", -8, 0) end
    local down = ns.Icon(newB, "chevron", 12, A, "OVERLAY")
    down:SetPoint("RIGHT", newB, "RIGHT", -12, 0)
    newB:SetPoint("BOTTOMRIGHT", msg, "BOTTOMRIGHT", 0, 0)
    newB:SetFrameLevel((msg:GetFrameLevel() or 1) + 5)
    newB:Hide()
    f.newB = newB
    -- the line to write in: a field, its edge lit while you write; the smile (emoji) and Send in it
    local bar = CreateFrame("Frame", nil, f)
    bar:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", RX, BOTTOM)
    bar:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, BOTTOM)
    bar:SetHeight(32)
    local barBox = ns.RoundBox(bar, 6)
    barBox:Edge(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
    f.panels[#f.panels + 1] = { barBox, C.field }
    bar.box = barBox
    bar.edges = barBox.edge   -- (the line round it)
    local glow = ns.RoundBox(bar, 6, "BACKGROUND", 1)   -- (while you write: the talk's colour through the field)
    glow:SetShown(false)
    bar.glow = glow
    f.bar = bar
    local send = K.Button(bar, "Send", 54, 24)
    send:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    f.send = send
    local smile = CreateFrame("Button", nil, bar)
    smile:SetSize(26, 26)
    smile:SetPoint("RIGHT", send, "LEFT", -4, 0)
    smile.icon = smile:CreateTexture(nil, "ARTWORK")
    smile.icon:SetSize(20, 20)
    smile.icon:SetPoint("CENTER")
    smile.icon:SetTexture(W.EMOJI_PATH .. "1f642")
    ns.RoundBox(smile, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.08)
    smile:SetScript("OnClick", function() local p = picker or BuildPicker(f); p:SetShown(not p:IsShown()) end)
    smile:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Emoji", "Click to pick one, or type :) :D <3 :fire: and so on", "Others see the words in their chat") end)
    smile:SetScript("OnLeave", GameTooltip_Hide)
    f.smile = smile
    local input = CreateFrame("EditBox", "WatchXWhispersInput", bar)
    input:SetPoint("TOPLEFT", bar, "TOPLEFT", 10, 0)
    input:SetPoint("BOTTOMRIGHT", smile, "BOTTOMLEFT", -6, -4)
    input:SetFontObject(ChatFontNormal or GameFontHighlight)
    input.wxFont = true   -- (its font is the talk's – W.ApplyFont – not swapped for the look's)
    input:SetAutoFocus(false)
    input:SetMaxLetters(255)
    input.hint = input:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    input.hint:SetPoint("LEFT", input, "LEFT", 0, 0)
    input.hint:SetPoint("RIGHT", input, "RIGHT", 0, 0)
    input.hint:SetJustifyH("LEFT")
    input.hint:SetWordWrap(false)
    input.hint:SetText("Enter: write here")
    input.live = input:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")   -- (while you write, nothing yet)
    input.live:SetPoint("RIGHT", input, "RIGHT", -2, 0)
    input.live:SetText("Writing. Enter sends")
    input.live:Hide()
    -- writing (the keys the chat's): the field in the talk's colour – its edge bright, the field tinted, your words in
    -- it; else its quiet edge, plain words
    local function Lit(on)
        local c = on and W.WriteColor() or C.fieldEdge
        local t = on and c or C.text
        barBox:Edge(c[1], c[2], c[3], 1)
        local fd = C.field   -- (the tint mixed in, drawn solid: a see-through one can come back full colour)
        glow:Fill(fd[1] * 0.88 + c[1] * 0.12, fd[2] * 0.88 + c[2] * 0.12, fd[3] * 0.88 + c[3] * 0.12, 1)
        glow:SetShown(on and true or false)
        input:SetTextColor(t[1], t[2], t[3])
        input.live:SetTextColor(c[1], c[2], c[3], 0.75)
        input.live:SetShown((on and input:GetText() == "") and true or false)
        bar.lit = on and true or nil
    end
    f.Lit = Lit
    local function Go(self)
        local text = self:GetText()
        local c = W.sel and W.Find(W.sel)
        if W.Send(c and c.to or W.sel, text) then self:SetText("") end
    end
    input:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "" and not self:HasFocus())
        self.live:SetShown(self:GetText() == "" and bar.lit == true)
    end)
    input:SetScript("OnEditFocusGained", function(self) self.hint:Hide(); Lit(true) end)
    input:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == ""); Lit(false) end)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus(); f:Hide() end)   -- (one Esc: out of the chat)
    input:SetScript("OnEnterPressed", function(self)   -- (Enter: sent if you wrote something – then the keys back: you walk again)
        if (self:GetText() or ""):match("^%s*$") then self:SetText("") else Go(self) end
        self:ClearFocus()
    end)
    send:SetScript("OnClick", function() Go(input) end)
    bar:EnableMouse(true)
    bar:SetScript("OnMouseDown", function() input:SetFocus() end)
    f.input = input
    -- its lower right corner: drag it – any size (kept)
    local grip = CreateFrame("Button", nil, f)
    grip:SetSize(14, 14)   -- (in the corner, clear of the line to write in)
    grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    for _, d in ipairs({ { 0, 0 }, { 4, 0 }, { 8, 0 }, { 0, 4 }, { 4, 4 }, { 0, 8 } }) do   -- (six dots in the corner; lit under the mouse)
        for _, l in ipairs({ { "ARTWORK", C.dim }, { "HIGHLIGHT", C.text } }) do
            local t = grip:CreateTexture(nil, l[1])
            t:SetColorTexture(l[2][1], l[2][2], l[2][3], 1)
            t:SetSize(2, 2)
            t:SetPoint("BOTTOMRIGHT", grip, "BOTTOMRIGHT", -3 - d[1], 3 + d[2])
        end
    end
    grip:SetScript("OnMouseDown", function() if not f.max then f:StartSizing("BOTTOMRIGHT") end end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        if f.max then return end
        db().whispersSize = { math.floor((f:GetWidth() or W_DEF) + 0.5), math.floor((f:GetHeight() or H_DEF) + 0.5) }
        K.SavePoint(f, "whispersPoint")
        Layout()
    end)
    f.grip = grip
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.empty:SetPoint("TOPLEFT", f, "TOPLEFT", RX + 4, -50)
    f.empty:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.empty:SetJustifyH("LEFT")
    local a = AccentHex()
    f.empty:SetText("When someone whispers you, or you them, the talk is here.\n\n"
        .. a .. "/wx w Name|r – write to someone · " .. a .. "Guild|r, " .. a .. "Friends|r – click one to write")
    W.ApplyAlpha()
    W.ApplyFont()
    W.PassRight()
    Layout()
    f:Hide()
end

function W.Open(who, write)
    if not win then Build() end
    if W.quick and W.quick:IsShown() then W.quick:Hide() end   -- (the whole window: the quick reply away)
    if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end   -- (who's online, fresh)
    W.friendsAt, W.rosterAt = nil, nil
    W.AskRoster()
    ns.Safe("whispers", W.Backfill)   -- (what the chat windows hold already: in, once)
    if type(who) == "string" and who ~= "" then
        if W.IsRoom(who) then W.sel = who
        else
            local _, k = W.Get(who, true)
            W.sel = k or W.sel
            if W.tab == "guild" then W.tab = "chats" end
        end
    else   -- (no one asked for: who wrote to you last – a new one first, or one who wrote while it was shut)
        local k, t, new = W.LastWriter()
        if k and (new or not W.sel or (t or 0) > (W.shutAt or 0)) then
            W.sel = k
            W.tab = "chats"
        end
    end
    win:Show()
    if win.Raise then win:Raise() end
    W.Paint()
    if write then W.Focus(true) end
end
-- the line at the bottom ready: type, Enter sends – only when asked (Enter while the window's open, Write to them,
-- /wx w Name): the keys you move with stay yours till then
function W.Focus(asked)
    if not (win and win:IsShown() and win.input and win.input.SetFocus) or not W.sel then return false end
    if Fight() and not asked then return false end
    win.input:SetFocus()
    return true
end
-- a fight starts: the line lets go of your keys – unless you're writing something
function W.FightStarts()
    local done = false
    for _, i in ipairs({ win and win.input or false, W.quick and W.quick.input or false }) do   -- (the quick reply's too)
        if i and i.HasFocus and i:HasFocus() and (i:GetText() or ""):match("^%s*$") then i:ClearFocus(); done = true end
    end
    return done
end
-- right-click through the window: the right button turns you as you walk (the game's) – the window's face, the talk
-- and the line's bar let it through; the names on the left keep theirs (their menu). Out of a fight only (the game's
-- rule) – else as it ends
function W.PassRight()
    if not win then return false end
    if InCombatLockdown and InCombatLockdown() then W.passLater = true return false end
    W.passLater = nil
    for _, fr in ipairs({ win, win.msg, win.bar }) do
        if fr and fr.SetPassThroughButtons then pcall(fr.SetPassThroughButtons, fr, "RightButton") end
    end
    win.passed = true
    return true
end
-- Enter while the window's open: its line (not the game's chat box) – the game's Enter key(s) for the chat, pointed
-- at a hidden button while the window shows (the game's override, out of a fight only: in one, as it ends). Shut in
-- a fight and still pointed: Enter opens the game's chat box all the same
do
    local eb = CreateFrame("Button", "WatchXChatEnter", UIParent)
    eb:SetSize(1, 1)
    eb:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)
    eb:EnableMouse(false)
    eb:RegisterForClicks("AnyUp")   -- (as the key comes up: the Enter isn't the line's)
    eb:SetScript("OnClick", function()
        if win and win:IsShown() then W.Focus(true)
        elseif ChatFrame_OpenChat then pcall(ChatFrame_OpenChat, "") end
    end)
end
function W.BindEnter(on)
    if not (win and SetOverrideBindingClick and ClearOverrideBindings) then return false end
    if InCombatLockdown and InCombatLockdown() then W.enterLater = on and 1 or 0 return false end
    W.enterLater = nil
    ClearOverrideBindings(win)
    if on then
        local keys = {}
        if GetBindingKey then
            local r = { pcall(GetBindingKey, "OPENCHAT") }
            if r[1] then for i = 2, #r do if type(r[i]) == "string" and r[i] ~= "" then keys[#keys + 1] = r[i] end end end
        end
        if #keys == 0 then keys = { "ENTER" } end
        for _, k in ipairs(keys) do pcall(SetOverrideBindingClick, win, false, k, "WatchXChatEnter") end
    end
    win.enterBound = on and true or nil
    return true
end
function W.Toggle()
    if win and win:IsShown() then win:Hide() return end
    W.Open()
end
function W.Window() return win end

-- ---------------------------------------------------------------- a key for the chat
-- Bindings.xml: the game's Key Bindings > AddOns > WatchX – or Settings > Chat: Key (click it, press the key). The key
-- presses a hidden button of its own (no mouse on it), as the key goes down. The reply key's line is made ready a
-- moment after: ready while the key went down, the key's own letter was written in it ("U" from Shift+U)
W.KEYCMD = "CLICK WatchXChatKey:Keybind"
_G["BINDING_NAME_" .. W.KEYCMD] = "Open / close the chat"
-- and one to answer: the chat on who wrote to you last, the line ready to write in
W.REPLYCMD = "CLICK WatchXChatReply:Keybind"
_G["BINDING_NAME_" .. W.REPLYCMD] = "Reply to who wrote last"
W.KEYDOES = { [W.KEYCMD] = "opens the chat", [W.REPLYCMD] = "answers who wrote to you last" }
-- the chat on who wrote to you last, the line ready (no one yet: said) – in the quick reply, unless that's off or the
-- window's open already
function W.Reply()
    if not W.On() then return false end
    local k = W.LastWriter()
    if not k then ns.Print("No one has written to you yet.") return false end
    if W.QuickOn() and not (win and win:IsShown()) then return W.QuickOpen(k) end
    W.Open(k)
    local sel, n = W.sel, (W.replyN or 0) + 1
    W.replyN = n
    C_Timer.After(0.05, function()   -- (the key's letter gone by: the line ready)
        if W.replyN == n and win and win:IsShown() and W.sel == sel then W.Focus(true) end
    end)
    return true
end
local function KeyBtn(name, fn)
    local kb = CreateFrame("Button", name, UIParent)
    kb:SetSize(1, 1)
    kb:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)   -- (off the screen, nothing on it)
    kb:EnableMouse(false)
    kb:RegisterForClicks("AnyDown")   -- (as the key goes down: at once, as the game's own keys do)
    kb:SetScript("OnClick", fn)
end
KeyBtn("WatchXChatKey", function() if W.On() then W.Toggle() end end)
KeyBtn("WatchXChatReply", function() W.Reply() end)

-- ---------------------------------------------------------------- the quick reply
-- The reply key (Settings > Chat: Reply in a popup, on as standard): a small box over the game, quick in – who wrote,
-- their last lines (new ones come in it) and a line ready to write in. Enter sends and it's gone, Esc too; Open chat:
-- the whole window on them. Dragged anywhere (kept)
W.QUICK_LINES = 40   -- (the last 6 or so show: the wheel goes back through the rest)
W.QUICK_FADE = 14    -- (the talk's top: this high a fade into its card)
function W.QuickOn() return Opt("whispersQuick", true) ~= false end
function W.QuickFrame() return W.quick end
function W.QuickBuild()
    if W.quick then return W.quick end
    local K = Kit()
    local C = ns.C
    local q = CreateFrame("Frame", "WatchXQuickReply", UIParent)
    W.quick = q
    q:SetSize(460, 236)
    q:SetFrameStrata("DIALOG")
    q:SetToplevel(true)
    q:SetClampedToScreen(true)
    q:SetMovable(true)
    q:EnableMouse(true)
    q:RegisterForDrag("LeftButton")
    q:SetScript("OnDragStart", function(self) self:StartMoving() end)
    q:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        K.SavePoint(self, "whispersQuickPoint")
    end)
    K.LoadPoint(q, "whispersQuickPoint", { "CENTER", "CENTER", 0, 150 })
    K.Flat(q, 1)
    tinsert(UISpecialFrames, "WatchXQuickReply")   -- (Esc shuts it, the line not in use too)
    -- quick in: from nothing and a little small
    q.pop = q:CreateAnimationGroup()
    local a = q.pop:CreateAnimation("Alpha")
    a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.12)
    local sc = q.pop:CreateAnimation("Scale")
    if sc and sc.SetScaleFrom then sc:SetScaleFrom(0.94, 0.94); sc:SetScaleTo(1, 1); sc:SetDuration(0.12) end
    q.pop:SetScript("OnFinished", function() if q.Lit and q.input and q.input:HasFocus() then q.Lit(true) end end)   -- (its colours again)
    -- up top: their picture, name and the line under it; Open chat and the X
    q.av = Avatar(q, 30)
    q.av:SetPoint("TOPLEFT", q, "TOPLEFT", 12, -10)
    local close = K.CloseX(q)
    close:SetPoint("TOPRIGHT", q, "TOPRIGHT", -6, -8)
    q.open = K.Button(q, "Open chat", 82, 20, function()
        local k = q.k
        q:Hide()
        W.Open(k, true)
    end)
    q.open:SetPoint("RIGHT", close, "LEFT", -4, 0)
    q.open:HookScript("OnEnter", function(self) ns.Kit.Tip(self, "Open chat", "The whole chat window on them") end)
    q.open:HookScript("OnLeave", GameTooltip_Hide)
    q.head = q:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    q.head:SetPoint("TOPLEFT", q.av, "TOPRIGHT", 8, -1)
    q.head:SetPoint("RIGHT", q.open, "LEFT", -8, 0)
    q.head:SetJustifyH("LEFT"); q.head:SetWordWrap(false)
    q.sub = q:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    q.sub:SetPoint("TOPLEFT", q.head, "BOTTOMLEFT", 0, -3)
    q.sub:SetPoint("RIGHT", q, "RIGHT", -12, 0)
    q.sub:SetJustifyH("LEFT"); q.sub:SetWordWrap(false)
    -- the talk, on a card
    local well = CreateFrame("Frame", nil, q)
    well:SetPoint("TOPLEFT", q, "TOPLEFT", 10, -48)
    well:SetPoint("BOTTOMRIGHT", q, "BOTTOMRIGHT", -10, 48)
    local wellBox = ns.RoundBox(well, 8)
    wellBox:Fill(C.card[1], C.card[2], C.card[3], 1)
    wellBox:Edge(C.line[1], C.line[2], C.line[3], 1)
    local msg = CreateFrame("ScrollingMessageFrame", nil, q)
    msg:SetFrameLevel((well:GetFrameLevel() or 1) + 1)
    msg:SetPoint("TOPLEFT", well, "TOPLEFT", 8, -6)
    msg:SetPoint("BOTTOMRIGHT", well, "BOTTOMRIGHT", -8, 6)
    msg:SetFontObject(ChatFontNormal or GameFontHighlight)
    msg:SetJustifyH("LEFT")
    msg:SetFading(false)
    if msg.SetSpacing then msg:SetSpacing(4) end   -- (a line apart from the next)
    if msg.SetIndentedWordWrap then msg:SetIndentedWordWrap(false) end   -- (a long one's next rows: Put breaks them)
    msg:SetMaxLines(W.QUICK_LINES + 5)
    msg:SetHyperlinksEnabled(true)
    msg:SetScript("OnHyperlinkClick", function(self, link, text, which) W.LinkClick(self, link, text, which) end)
    msg:SetScript("OnHyperlinkEnter", LinkEnter)
    msg:SetScript("OnHyperlinkLeave", GameTooltip_Hide)
    msg:EnableMouseWheel(true)
    msg:SetScript("OnMouseWheel", function(self, d) if d > 0 then self:ScrollUp() else self:ScrollDown() end end)
    q.msg = msg
    -- its top fades into the card: the line the game cuts there (it draws one more than fits) fades out, not cut off
    local veil = CreateFrame("Frame", nil, q)
    veil:SetFrameLevel((msg:GetFrameLevel() or 1) + 2)
    veil:SetPoint("TOPLEFT", msg, "TOPLEFT", -4, 0)
    veil:SetPoint("TOPRIGHT", msg, "TOPRIGHT", 4, 0)
    veil:SetHeight(W.QUICK_FADE)
    local vt = veil:CreateTexture(nil, "OVERLAY")
    vt:SetAllPoints()
    vt:SetColorTexture(1, 1, 1, 1)
    local cc = C.card
    local okG = CreateColor and pcall(vt.SetGradient, vt, "VERTICAL", CreateColor(cc[1], cc[2], cc[3], 0), CreateColor(cc[1], cc[2], cc[3], 1))
    veil:SetShown(okG and true or false)
    veil.tex = vt
    q.veil = veil
    -- the line to write in: lit in the whisper's colour while you write, Send in it
    local bar = CreateFrame("Frame", nil, q)
    bar:SetPoint("BOTTOMLEFT", q, "BOTTOMLEFT", 10, 10)
    bar:SetPoint("BOTTOMRIGHT", q, "BOTTOMRIGHT", -10, 10)
    bar:SetHeight(30)
    local barBox = ns.RoundBox(bar, 6)
    barBox:Fill(C.field[1], C.field[2], C.field[3], 1)
    barBox:Edge(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
    local glow = ns.RoundBox(bar, 6, "BACKGROUND", 1)
    glow:SetShown(false)
    local send = K.Button(bar, "Send", 54, 22)
    send:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    local input = CreateFrame("EditBox", "WatchXQuickReplyInput", bar)
    input:SetPoint("TOPLEFT", bar, "TOPLEFT", 10, 0)
    input:SetPoint("BOTTOMRIGHT", send, "BOTTOMLEFT", -6, -4)
    input:SetFontObject(ChatFontNormal or GameFontHighlight)
    input.wxFont = true
    input:SetAutoFocus(false)
    input:SetMaxLetters(255)
    input.hint = input:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    input.hint:SetPoint("LEFT", input, "LEFT", 0, 0)
    input.hint:SetPoint("RIGHT", input, "RIGHT", 0, 0)
    input.hint:SetJustifyH("LEFT")
    input.hint:SetWordWrap(false)
    input.hint:SetText("Enter sends, Esc closes")
    local function Lit(on)
        local c = on and W.WriteColor(q.k) or C.fieldEdge
        local t = on and c or C.text
        barBox:Edge(c[1], c[2], c[3], 1)
        -- the tint mixed into the field here, drawn solid: the box's fade-in puts its pictures' alpha back to 1 as it
        -- ends (a see-through tint would turn the whole field the talk's colour, your words lost in it)
        local fd = C.field
        glow:Fill(fd[1] * 0.88 + c[1] * 0.12, fd[2] * 0.88 + c[2] * 0.12, fd[3] * 0.88 + c[3] * 0.12, 1)
        glow:SetShown(on and true or false)
        input:SetTextColor(t[1], t[2], t[3])
        input.hint:SetTextColor(c[1], c[2], c[3], on and 0.75 or 1)
    end
    q.Lit = Lit
    local function Go()
        local text = input:GetText() or ""
        if text:match("^%s*$") then input:SetText(""); q:Hide() return end   -- (nothing written: away)
        local c = q.k and W.Find(q.k)
        if W.Send(c and c.to or q.k, text) then input:SetText(""); q:Hide() end   -- (not sent: kept, the talk says why)
    end
    input:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    input:SetScript("OnEditFocusGained", function() Lit(true) end)
    input:SetScript("OnEditFocusLost", function() Lit(false) end)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus(); q:Hide() end)
    input:SetScript("OnEnterPressed", function() Go() end)
    send:SetScript("OnClick", function() Go() end)
    bar:EnableMouse(true)
    bar:SetScript("OnMouseDown", function() input:SetFocus() end)
    q.input, q.bar, q.send = input, bar, send
    q:SetScript("OnShow", function(self) if self.pop then self.pop:Stop(); self.pop:Play() end end)
    q:SetScript("OnHide", function(self)
        if self.pop then self.pop:Stop() end
        if self.k and self.k ~= (win and win:IsShown() and W.sel) then W.newAt[self.k] = nil end   -- (read: its "New" line gone)
        input:ClearFocus()
        W.RefreshButton()
    end)
    q:Hide()
    W.ApplyFont()
    return q
end
-- in a battleground: where their answer comes (nil elsewhere)
function W.GameHint()
    return ns.InPvPGame and ns.InPvPGame() and "Answers come in the game's chat here" or nil
end
-- their name, the line under it and their last lines – now (a new one from them: again)
function W.QuickPaint()
    local q = W.quick
    if not (q and q:IsShown() and q.k) then return false end
    local k = q.k
    local c = W.Find(k)
    if c and (tonumber(c.unread) or 0) > 0 then W.MarkRead(k, c) end   -- (in front of you: read – where it began kept)
    local head, sub = W.About(k, c, q.av)
    q.head:SetText(head); q.sub:SetText(sub)
    q.input.hint:SetText(W.GameHint() or "Enter sends, Esc closes")
    local first = W.Show(k):match("^(%S+)") or "?"
    local nameHex = NameHex(k, c)
    local them, me = W.TalkColors(k)
    local to = c and c.to or k
    local full = W.FullNames()
    local by = full and W.Levels() or nil
    local lines = c and c.lines or {}
    local now = Now()
    q.msg:Clear()
    for i = math.max(1, #lines - W.QUICK_LINES + 1), #lines do
        local l = lines[i]
        local stamp = "|cff707070" .. W.When(l.t, now) .. "|r  "
        local fresh = l == W.newAt[k]
        if fresh then q.msg:AddMessage(AccentHex() .. "———  New  ———|r", 1, 1, 1) end
        local run = not fresh and i > math.max(1, #lines - W.QUICK_LINES + 1) and W.SameRun(lines[i - 1], l)
        if run then stamp = "|cff4a4a4a" .. W.When(l.t, now) .. "|r  " end
        if l.sys then Put(q.msg, stamp, "|cffa0a0a0" .. l.m .. "|r", 1, 1, 1)
        elseif l.me then Put(q.msg, stamp, (MeTag(by) .. ": ") .. Words(l.m), me[1], me[2], me[3])
        else Put(q.msg, stamp, (((full and W.Tag(to, nameHex, by)) or Who(to, nameHex .. first .. "|r")) .. ": ")
            .. Words(l.m), them[1], them[2], them[3]) end
    end
    if #lines == 0 then q.msg:AddMessage("|cff808080No whispers with " .. first .. " yet.|r", 1, 1, 1) end
    if q.msg.ScrollToBottom then q.msg:ScrollToBottom() end
    if q.input:HasFocus() then q.Lit(true) end
    W.RefreshButton()
    return true
end
-- the quick reply on them, the line ready a moment after (the key's own letter not in it)
function W.QuickOpen(k)
    if type(k) ~= "string" or k == "" or W.IsRoom(k) then return false end
    local q = W.QuickBuild()
    if q.k ~= k then q.input:SetText("") end   -- (another: what you began to them not sent to this one)
    q.k = k
    if note and note.k == k and not note.sample then note:Hide() end   -- (their note: here now)
    if q:IsShown() then W.QuickPaint() else q:Show(); W.QuickPaint() end
    if q.Raise then q:Raise() end
    local n = (W.replyN or 0) + 1
    W.replyN = n
    C_Timer.After(0.05, function()
        if W.replyN == n and q:IsShown() and q.k == k then q.input:SetFocus() end
    end)
    return true
end
local function KeysOf(cmd)
    local G = ns.Gear
    if G and G.KeysOf then return G.KeysOf(cmd) end
    if not GetBindingKey then return {} end
    local r = { pcall(GetBindingKey, cmd) }
    local out = {}
    if r[1] then for i = 2, #r do if type(r[i]) == "string" and r[i] ~= "" then out[#out + 1] = r[i] end end end
    return out
end
local function KeyAction(key)
    local G = ns.Gear
    if G and G.KeyAction then return G.KeyAction(key) end
    if not (key and GetBindingAction) then return nil end
    local ok, act = pcall(GetBindingAction, key)
    if ok and type(act) == "string" and act ~= "" then return act, act end
end
-- cmd: W.KEYCMD (open / close – the first) or W.REPLYCMD
function W.BoundKey(cmd) return KeysOf(cmd or W.KEYCMD)[1] end
-- key: "Y", "SHIFT-C" … (nil: none). Out of a fight only (the game's rule). A key that did something else: said,
-- and it does that again when it's taken off the chat
function W.SetKey(key, cmd)
    cmd = cmd or W.KEYCMD
    if not SetBinding then return false end
    if InCombatLockdown and InCombatLockdown() then ns.Print("Keys can't be set in a fight. Try again after it.") return false end
    local was = type(db().whispersKeyWas) == "table" and db().whispersKeyWas or {}
    db().whispersKeyWas = was
    for _, k in ipairs(KeysOf(cmd)) do
        if k ~= key then pcall(SetBinding, k, was[k]); was[k] = nil end   -- (back to what it did – or nothing)
    end
    if key then
        local act, nm = KeyAction(key)
        if act and act ~= cmd then
            was[key] = act
            ns.Print(("The key %s was %s. Now it %s, and it goes back to %s if you clear it."):format(key, nm, W.KEYDOES[cmd] or "opens the chat", nm))
        end
        pcall(SetBinding, key, cmd)
    end
    if SaveBindings and GetCurrentBindingSet then pcall(SaveBindings, GetCurrentBindingSet()) end
    return true
end
-- the settings' key button: click, then press the key – the mouse on it (Esc: never mind · right-click: none).
-- A key that already does something (W: Move Forward) only when pressed twice – never by mistake
local KEY_MODS = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, LMETA = 1, RMETA = 1 }
local KEY_MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
local function KeyButton(page, w, cmd, whose)
    cmd, whose = cmd or W.KEYCMD, whose or "the chat's key"
    local K = Kit()
    local kb = K.Button(page, "", w, 26)
    kb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    function kb.Paint()
        local k = W.BoundKey(cmd)
        if kb.sure then K.SetText(kb, "|cffff8040" .. kb.sure .. " again?|r")
        elseif kb.waiting then K.SetText(kb, AccentHex() .. "press a key…|r")
        else K.SetText(kb, k and ("|cffffffff" .. k .. "|r") or "|cff9d9d9dnone|r") end
    end
    local function stop()
        kb.waiting, kb.sure = nil, nil
        kb:EnableKeyboard(false)
        if kb.SetPropagateKeyboardInput then pcall(kb.SetPropagateKeyboardInput, kb, true) end
        kb.Paint()
    end
    local function set(key)
        local act, nm = KeyAction(key)
        if key and act and act ~= cmd and kb.sure ~= key then
            kb.sure = key
            kb.Paint()
            GameTooltip:SetOwner(kb, "ANCHOR_TOP")
            GameTooltip:SetText(key .. " is " .. tostring(nm), 1, 0.5, 0.25)
            GameTooltip:AddLine("Press it again to make it " .. whose .. " instead, or press another key.", 1, 1, 1, true)
            GameTooltip:Show()
            return
        end
        GameTooltip:Hide()
        stop()
        W.SetKey(key, cmd)
        kb.Paint()
    end
    local function Down(f) return f and f() and true or false end
    local function Mods() return (Down(IsAltKeyDown) and "ALT-" or "") .. (Down(IsControlKeyDown) and "CTRL-" or "") .. (Down(IsShiftKeyDown) and "SHIFT-" or "") end
    kb:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then set(nil) return end
        if InCombatLockdown and InCombatLockdown() then ns.Print("Keys can't be set in a fight. Try again after it.") return end
        if self.waiting then stop() return end
        self.waiting = true
        self:EnableKeyboard(true)
        if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, false) end
        self.Paint()
    end)
    kb:SetScript("OnKeyDown", function(self, key)
        if not self.waiting then return end
        if key == "ESCAPE" then stop() return end
        if KEY_MODS[key] then return end   -- (a modifier alone: waits for the key with it)
        set(Mods() .. key)
    end)
    kb:HookScript("OnMouseDown", function(self, btn)
        if self.waiting and KEY_MOUSE[btn] then set(Mods() .. KEY_MOUSE[btn]) end
    end)
    kb:SetScript("OnHide", function(self) if self.waiting then stop() end end)
    kb:HookScript("OnLeave", function(self) if self.waiting then stop(); GameTooltip:Hide() end end)   -- (waiting only while the mouse is on it: your keys stay yours)
    kb.stop = stop
    kb.Paint()
    return kb
end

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
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture(W.ICON .. (ns.LookSuffix and ns.LookSuffix() or ""))   -- (in the look's colours)
    Tex(b, "HIGHLIGHT", 1, 1, 1, 0.15):SetAllPoints()
    -- how many new: a red badge on its corner
    b.badge = CreateFrame("Frame", nil, b)
    b.badge:SetSize(18, 18)
    b.badge:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
    b.badge:SetFrameLevel((b:GetFrameLevel() or 1) + 3)
    local dot = b.badge:CreateTexture(nil, "ARTWORK")
    dot:SetAllPoints()
    dot:SetTexture(ns.UIM .. "circle")
    dot:SetVertexColor(ns.C.red[1], ns.C.red[2], ns.C.red[3], 1)
    b.badge.text = b.badge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ns.Font(b.badge.text, "semibold", 11)
    b.badge.text:SetTextColor(1, 1, 1)
    b.badge.text:SetPoint("CENTER", 0, 0)
    b.badge:Hide()
    if ns.MoveHover then ns.MoveHover(b) end
    b:SetScript("OnDragStart", function(self)   -- (shift-drag it anywhere – or with Unlock bars)
        if (self.unlocked or (IsShiftKeyDown and IsShiftKeyDown())) and not Fight() then
            self.dragging = true; self.tip = nil; GameTooltip:Hide(); self:StartMoving()
        end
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
        if buttonLabel then buttonLabel:Set(self, AccentHex() .. "Chat button|r (" .. math.floor((self:GetScale() or 1) * 100 + 0.5) .. "%)") end
    end)
    b:EnableMouseWheel(false)
    b:SetScript("OnClick", function(self, which)
        if self.unlocked then return end
        if which == "RightButton" then if ns.OpenWindow then ns.OpenWindow("whispers") end return end
        W.Toggle()
    end)
    -- point at it: who's written (the newest new ones, what they wrote)
    b:SetScript("OnEnter", function(self)
        if self.unlocked then return end
        local n = W.Unread()
        GameTooltip:SetOwner(self, "ANCHOR_NONE")
        local x = self:GetCenter()
        local right = x and (x * (self:GetEffectiveScale() or 1)) > ((UIParent:GetWidth() or 0) * (UIParent:GetEffectiveScale() or 1)) / 2
        GameTooltip:SetPoint(right and "TOPRIGHT" or "TOPLEFT", self, right and "BOTTOMLEFT" or "BOTTOMRIGHT", 0, 0)
        local A = ns.C.accent
        GameTooltip:SetText("Chat", A[1], A[2], A[3])
        if n > 0 then
            GameTooltip:AddLine(n .. " new whisper" .. (n == 1 and "" or "s"), A[1], A[2], A[3])
            local shown = 0
            for _, e in ipairs(W.List()) do
                if (tonumber(e.c.unread) or 0) > 0 and shown < 5 then
                    shown = shown + 1
                    local last = e.c.lines[#e.c.lines]
                    GameTooltip:AddDoubleLine(NameHex(e.k, e.c) .. W.Show(e.k) .. "|r" .. ((tonumber(e.c.unread) or 0) > 1 and ("  " .. AccentHex() .. e.c.unread .. "|r") or ""),
                        W.When(e.c.last), 1, 1, 1, 0.6, 0.6, 0.6)
                    if last then GameTooltip:AddLine(W.Pretty(last.m), 0.85, 0.85, 0.85, true) end
                end
            end
        else GameTooltip:AddLine("No new whispers", 0.6, 0.6, 0.6) end
        local g = W.GuildLog()
        local gn = g and tonumber(g.unread) or 0
        if gn > 0 and W.GuildTab() then GameTooltip:AddLine(gn .. " new in your guild's chat", 0.25, 1, 0.25) end
        local gr = W.GroupLog()   -- (your party's / raid's: in its colour)
        local grn = gr and tonumber(gr.unread) or 0
        if grn > 0 and W.GroupTab() then
            local name = GroupKind()
            GameTooltip:AddLine(GroupHex() .. grn .. " new in your " .. (name == "Party / Raid" and "party's or raid's" or (name:lower() .. "'s")) .. " chat|r")
        end
        GameTooltip:AddLine("Click: the chat  ·  Right-click: its settings", 0.5, 0.5, 0.5)
        local key, rk = W.BoundKey(), W.BoundKey(W.REPLYCMD)
        GameTooltip:AddLine("Shift-drag: move it" .. (key and ("  ·  Key: " .. key) or "") .. (rk and ("  ·  Reply: " .. rk) or ""), 0.5, 0.5, 0.5)
        GameTooltip:Show()
        self.tip = true
    end)
    b:SetScript("OnLeave", function(self) self.tip = nil; GameTooltip:Hide() end)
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
    button.icon:SetAlpha((n > 0 or (win and win:IsShown())) and 1 or 0.75)   -- (nothing new: faded a little, not grey)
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
    n.icon:SetTexture(W.ICON .. (ns.LookSuffix and ns.LookSuffix() or ""))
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
    n:SetScript("OnDragStart", function(self)   -- (by the icon: it follows the icon)
        if self.sample and not self.byIcon and not Fight() then self.dragging = true; self:StartMoving() end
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
        if noteLabel then noteLabel:Set(self, AccentHex() .. "Whisper note|r (" .. math.floor((self:GetScale() or 1) * 100 + 0.5) .. "%)") end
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
-- where the note shows: by the icon – it pops out of it, on the side with room – or its own place (Unlock bars)
W.NOTE_AT = { { "icon", "By the icon", "pops out next to it" }, { "own", "Its own place", "set it with Unlock bars" } }
function W.NoteByIcon()
    return Opt("whispersNoteAt", "icon") ~= "own" and W.ButtonOn() and button ~= nil and button:IsShown() and true or false
end
local function PlaceNote()
    if W.NoteByIcon() then
        local x = button:GetCenter()
        local right = x and (x * (button:GetEffectiveScale() or 1)) > ((UIParent:GetWidth() or 0) * (UIParent:GetEffectiveScale() or 1)) / 2
        note:ClearAllPoints()
        if right then note:SetPoint("RIGHT", button, "LEFT", -6, 0) else note:SetPoint("LEFT", button, "RIGHT", 6, 0) end
        note.byIcon = true
    elseif note.byIcon then
        note.byIcon = nil
        Kit().LoadPoint(note, "whispersNotePoint", { "BOTTOMLEFT", "BOTTOMLEFT", 48, 222 })
    end
end
local function Wide(fs)
    local f = fs.GetUnboundedStringWidth or fs.GetStringWidth
    local ok, w = pcall(f, fs)
    return ok and tonumber(w) or 0
end
local function ShowNote(k, head, text)
    if not note then BuildNote() end
    PlaceNote()
    note.k = k
    local x = note.byIcon and 14 or 46   -- (by the icon: no second icon in it)
    note.icon:SetShown(not note.byIcon)
    note.head:ClearAllPoints()
    note.head:SetPoint("TOPLEFT", note, "TOPLEFT", x, -7)
    note.head:SetPoint("RIGHT", note, "RIGHT", -10, 0)
    note.head:SetText(head)
    note.text:SetText(text)
    note:SetWidth(math.floor(math.min(W.NOTE_MAX_W, math.max(W.NOTE_MIN_W, math.max(Wide(note.head), Wide(note.text)) + x + 14)) + 0.5))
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
    local mark = W.Mark(k)
    ShowNote(k, NameHex(k, c) .. W.Show(k) .. "|r" .. (mark and ("  " .. mark) or "") .. "  |cff808080whispers|r",
        W.Pretty(W.Short(W.Plain(msg), W.NOTE_PREVIEW)))   -- (a look at it: the rest in the window)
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
                buttonLabel:Set(button, AccentHex() .. "Chat button|r (" .. math.floor((button:GetScale() or 1) * 100 + 0.5) .. "%) · click it: whispers, your guild, your friends")
            end
        end
        if Opt("whispersNote", true) ~= false then
            if not note then BuildNote() end
            note.sample = true
            ShowNote(nil, Hex(ns.C.text[1], ns.C.text[2], ns.C.text[3]) .. "Kari Heal|r  |cff808080whispers|r", W.Pretty("see you at the gate in 5? :)"))
            note:EnableMouseWheel(true)
            if MakeLabel then
                noteLabel = noteLabel or MakeLabel("WatchXWhisperNoteLabel")
                noteLabel:Set(note, AccentHex() .. "Whisper note|r (" .. math.floor((note:GetScale() or 1) * 100 + 0.5) .. "%) · a new whisper shows here"
                    .. (note.byIcon and " – by the icon, it follows it" or "") .. " · click it: the window")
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
    "CHAT_MSG_SYSTEM", "CHAT_MSG_GUILD", "FRIENDLIST_UPDATE", "GUILD_ROSTER_UPDATE", "GUILD_MOTD", "CHAT_MSG_BN_WHISPER",
    "CHAT_MSG_BN_WHISPER_INFORM", "BN_FRIEND_INFO_CHANGED", "BN_FRIEND_ACCOUNT_ONLINE", "BN_FRIEND_ACCOUNT_OFFLINE", "GROUP_ROSTER_UPDATE",
    "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
for e in pairs(W.GROUP_EVENTS) do pcall(ev.RegisterEvent, ev, e) end
-- a whisper's character: a Battle.net friend's, by the game's own id for it
function W.Whose(who, guid)
    who, guid = Plain(who), Plain(guid)
    if type(who) ~= "string" or type(guid) ~= "string" or guid == "" then return end
    for _, f in ipairs(W.Friends()) do if f.bn and f.guid == guid then W.Learn(who, f.name) return end end
end
function W.OnEvent(e, msg, who, _, _, _, flag, _, _, _, _, _, guid, bnID)
    if not db() then return end
    -- in a battleground the game hides chat from addons until it ends: a whisper only counted, told of after
    if (e == "CHAT_MSG_WHISPER" or e == "CHAT_MSG_BN_WHISPER") and msg ~= nil and Plain(msg) == nil then
        if W.On() then W.hidden = (W.hidden or 0) + 1 end
        return
    end
    if e == "CHAT_MSG_WHISPER_INFORM" or e == "CHAT_MSG_BN_WHISPER_INFORM" then   -- (yours: hidden, the words as you wrote them)
        local bn = e == "CHAT_MSG_BN_WHISPER_INFORM"
        local hid = Plain(msg) == nil
        if bn then hid = hid or W.BNKey(bnID) == nil else hid = hid or Plain(who) == nil end
        W.SentBack(bn, hid)
        if hid then return end
    end
    if e == "CHAT_MSG_BN_WHISPER" or e == "CHAT_MSG_BN_WHISPER_INFORM" then   -- (a Battle.net friend: by their BattleTag)
        local k = W.BNKey(bnID)
        if k then W.Add(k, msg, e == "CHAT_MSG_BN_WHISPER_INFORM") end
    elseif e == "CHAT_MSG_WHISPER" then
        W.Whose(who, guid)
        local c = W.Add(who, msg, false, guid)
        if c and Plain(flag) == "GM" then c.gm = true end
    elseif e == "CHAT_MSG_WHISPER_INFORM" then W.Whose(who, guid); W.Add(who, msg, true, guid)
    elseif e == "CHAT_MSG_GUILD" then W.AddGuild(who, msg, guid)
    elseif W.GROUP_EVENTS[e] then W.AddGroup(W.GROUP_EVENTS[e], who, msg, guid)
    elseif e == "GROUP_ROSTER_UPDATE" then W.Changed(true)   -- (only if the window's open)
    elseif e == "PLAYER_REGEN_DISABLED" then W.FightStarts()
    elseif e == "PLAYER_REGEN_ENABLED" then
        if W.passLater then W.PassRight() end
        if W.enterLater ~= nil then W.BindEnter(win ~= nil and win:IsShown()) end
    elseif e == "CHAT_MSG_AFK" or e == "CHAT_MSG_DND" then
        msg = Plain(msg)
        if type(msg) == "string" then W.Add(who, (e == "CHAT_MSG_AFK" and "Away" or "Busy") .. (msg ~= "" and (": " .. msg) or ""), false, nil, true) end
    elseif e == "CHAT_MSG_SYSTEM" then
        local name = NotFound(Plain(msg))
        if name then W.Add(name, "Not online – your whisper didn't reach them", false, nil, true) end
    elseif e == "FRIENDLIST_UPDATE" or e == "BN_FRIEND_INFO_CHANGED" or e == "BN_FRIEND_ACCOUNT_ONLINE" or e == "BN_FRIEND_ACCOUNT_OFFLINE" then
        W.friendsAt = nil
        W.Changed(true)
    elseif e == "GUILD_ROSTER_UPDATE" or e == "GUILD_MOTD" then
        W.rosterAt = nil
        W.Changed(true)   -- (only if the window's open: the Guild tab's number too)
    elseif e == "PLAYER_ENTERING_WORLD" then
        -- (as you log in, then at most every half hour: not at every loading screen – it walks every kept line)
        local at = GetTime and GetTime() or 0
        if not W.prunedAt or at - W.prunedAt > 1800 then W.prunedAt = at; W.Prune() end
        W.RefreshButton()
        W.TellHidden()
        -- (the chat windows' lines from before you logged in come back a moment after: then in, once)
        if not W.filled and C_Timer and C_Timer.After then C_Timer.After(8, function() ns.Safe("whispers", W.Backfill) end) end
        -- the window made a moment after you're in (out of a fight), not as you first open it: it opens at once
        if not win and C_Timer and C_Timer.After then
            C_Timer.After(4, function() if not win and W.On() and not Fight() then ns.Safe("whispers", Build) end end)
        end
    end
end
ev:SetScript("OnEvent", function(_, ...) ns.Safe("whispers", W.OnEvent, ...) end)
-- out of the battleground: how many whispers the game kept from WatchX there
function W.TellHidden()
    local n = tonumber(W.hidden) or 0
    if n == 0 or (ns.InPvPGame and ns.InPvPGame()) then return end
    W.hidden = 0
    ns.Print((n == 1 and "A whisper came" or (n .. " whispers came")) .. " in the battleground. The game hides whispers from addons there, so read "
        .. (n == 1 and "it" or "them") .. " in your chat window.")
end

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
    sub:SetText("Your whispers, guild chat and friends in one window")
    local y = -50
    local function Switch(key, label, hint)
        local cb, _, h = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            if key == "whispersOn" and not self:GetChecked() and win then win:Hide() end
            if (key == "whispersOn" or key == "whispersNote") and not self:GetChecked() and note and not note.sample then note:Hide() end
            if (key == "whispersOn" or key == "whispersQuick") and not self:GetChecked() and W.quick then W.quick:Hide() end
            W.friendsAt = nil
            W.RefreshButton()
            if key == "whispersTwitch" and win and win:IsShown() then W.Paint() end
            W.Paint()
            if ns.PaintNav then ns.PaintNav() end
        end)
        cb.key = key
        y = y - h
        return cb
    end
    page.switches = {
        Switch("whispersOn", "Chat window", "Keeps your whispers in their own window with a line to reply. Open it with /wx w"),
        Switch("whispersButton", "…chat icon", "Opens the chat and shows how many are new. Shift-drag to move it"),
        Switch("whispersNote", "…whisper note", "Who wrote and how it starts, for a few seconds. Click it to open the chat"),
        Switch("whispersGuild", "…your guild", "Guild chat at the top and a Guild tab with who's online"),
        Switch("whispersGroup", "…party and raid chat", "Your group's chat under your guild's, faded when you're not in a group"),
        Switch("whispersFriends", "…your friends", "A Friends tab with your friends and Battle.net friends, online first"),
        Switch("whispersFullNames", "…levels and full names", "Each line shows [60:Kari Heal] in class colour, and yours in gold"),
        Switch("whispersTwitch", "…Twitch emotes", "KEKW, Kappa, Pog and more as the nearest emoji. Others still see the words"),
    }
    local function heading(t)
        ns.SectionHead(page, L, y - 8, t)
        y = y - 30
    end
    heading("LOOK")
    -- a row with a drop-down on the right: its name and what it does on the left
    local function Drop(label, hint)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 180)
        local b = K.Button(page, "", 180, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
        return b
    end
    local alpha = Drop("Background", "How solid the chat window is")
    ns.PickButton(alpha, "The chat's background", W.ALPHAS, function() return W.Alpha() end,
        function(v) db().whispersAlpha = v end, function() W.ApplyAlpha() end)
    page.alpha = alpha
    local fontB = Drop("Font", "Chat lines and the reply line")
    fontB:SetScript("OnClick", function(self)
        ns.ToggleFontMenu(self, { get = function() return W.FontKey() or "bars" end, set = W.SetFont,
            follow = "WatchX's own", followEntry = { key = "chat", file = ns.FONTS.regular, plus = 0 }, sample = "hey :)" })
    end)
    W.fontRow = function() if ns.DropText then ns.DropText(fontB, W.FontName()) else K.SetText(fontB, W.FontName()) end end
    W.fontRow()
    local sizeB = Drop("Text size")
    ns.PickButton(sizeB, "Text size", W.FONT_SIZES, function() return W.FontSize() end, function(v) W.SetFontSize(v) end)
    page.font, page.fontSize = fontB, sizeB
    local noteAt = Drop("Note position", "With the chat icon off it uses its own place")
    ns.PickButton(noteAt, "Where the note shows", W.NOTE_AT, function() return Opt("whispersNoteAt", "icon") end,
        function(v) db().whispersNoteAt = v end)
    page.noteAt = noteAt
    heading("SOUND AND KEYS")
    do   -- the sound: its list, and > to play it
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Sound", "For a new whisper, never in a fight", 180)
        local b = K.Button(page, "", 148, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right - 32, cy)
        function b.Paint()
            local cur = ns.SoundChoice("whispers")
            ns.DropText(b, cur == "off" and "|cff808080Off|r" or ns.SoundLabel(cur))
        end
        b:SetScript("OnClick", function(self) ns.ToggleSoundMenu(self, "whispers", b.Paint) end)
        local play = K.Button(page, ">", 26, 26, function() ns.TrySound(ns.SoundChoice("whispers")) end)
        play:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        play:SetScript("OnEnter", function(self) K.Tip(self, "Play it", "Sound") end)
        play:SetScript("OnLeave", GameTooltip_Hide)
        b.Paint()
        page.sound = b
        y = y - rowH
    end
    local function Key(label, hint, cmd, whose)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 180)
        local kb = KeyButton(page, 180, cmd, whose)
        kb:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
        return kb
    end
    page.key = Key("Key", "Opens and closes the chat")
    page.reply = Key("Reply key", "Answers whoever wrote to you last", W.REPLYCMD, "the reply key")
    local keysH = page:CreateFontString(nil, "OVERLAY")
    keysH:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    keysH.wxFont = true
    keysH:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
    keysH:SetWidth(560)
    keysH:SetJustifyH("LEFT")
    keysH:SetText("Click, then press a key with the mouse still on it. Right-click clears it")
    y = y - 24
    page.quick = Switch("whispersQuick", "Reply in a popup", "The reply key opens a small box with their last lines, not the whole window")
    page.switches[#page.switches + 1] = page.quick
    heading("HISTORY")
    local keep = Drop("Keep chat", "500 lines a person, 1000 for guild and group chat")
    local keepOpts = {}   -- (the menu's grey word: the days, not the bare number W.Days reads)
    for _, o in ipairs(W.KEEP) do keepOpts[#keepOpts + 1] = { o[1], o[2], o[3] and (o[3] .. " days") or nil } end
    ns.PickButton(keep, "Keep the chat", keepOpts, function() return Opt("whispersKeep", "month") end,
        function(v) db().whispersKeep = v end, function() W.Prune() end)
    page.keep = keep
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Open the chat", "Or type /wx w", 90)
        local openB = K.Button(page, "Open", 90, 26, function() W.Open() end)
        openB:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        page.open = openB
        y = y - rowH - 10
    end
    local a = AccentHex()
    local text = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    text:SetWidth(580)
    text:SetJustifyH("LEFT")
    text:SetText("Whispers still show in the game's chat as well. In the window you can " .. a .. "Invite|r, open their "
        .. a .. "Card|r or mark them " .. a .. "Good|r, and KOS, Good and Avoid show by their names. Right-click a name "
        .. "on the left to favourite, invite, add as a friend or forget the chat.\n"
        .. "Emoji: " .. W.EmojiTex("1f642", 14) .. " :)  " .. W.EmojiTex("1f600", 14) .. " :D  " .. W.EmojiTex("2764", 14) .. " <3  "
        .. W.EmojiTex("1f44d", 14) .. " (y)  " .. W.EmojiTex("1f525", 14) .. " :fire:  and more, or pick one with the smiley by "
        .. "the line. Others see the words.\n"
        .. a .. "/wx w|r opens the window and " .. a .. "/wx w Name|r writes to someone.")
    page.contentH = -y + 100
    page:SetScript("OnShow", function()
        for _, cb in ipairs(page.switches) do cb:SetChecked(Opt(cb.key, true) ~= false) end
        if page.sound and page.sound.Paint then page.sound.Paint() end
        if page.key then page.key.Paint() end
        if keep.Paint then keep.Paint() end
        if alpha.Paint then alpha.Paint() end
        if sizeB.Paint then sizeB.Paint() end
        if W.fontRow then W.fontRow() end
        if noteAt.Paint then noteAt.Paint() end
    end)
    ns.AddTab("whispers", page, true)
end
