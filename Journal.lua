-- Journal: your dungeon runs, and every copper in and out.
-- Dungeons: each run of a dungeon or raid – when, how long, the gold and the items you looted (and what they fetch at a
-- vendor), your XP, your deaths. One run a copy of it: back in the same one (a corpse run, out to a vendor) goes on with
-- it; another copy (it was reset – the mobs in it say so), or an hour later, is a new run. How many of the 5 an hour
-- the game lets you into you've been in (all your characters), and when the next one is free.
-- Gold: each change of your money, put down to what was open or just happened – a vendor, repairs, the mail, the
-- auction house, a trade, a quest, a flight, a trainer … – loot in a dungeon, "other" when nothing was. By day, so today,
-- 7 and 30 days add up; the latest list; each trade with who, the gold and the items each way.
-- Battlegrounds: each game (the planner sees it start and end) – won, lost or left, the Honor, Rank Points and marks it
-- gave, your rank after it, and your own line on the scoreboard (honorable kills, killing blows, deaths).
-- One per character (WatchXDB.journal["Name-Realm"]) – kept through Start over and out of the profiles.
local _, ns = ...
local J = {}
ns.Journal = J

local function db() return ns.db end
local function Opt(k, def) local d = db() if not d or d[k] == nil then return def end return d[k] end
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Call(f, ...)
    if not f then return nil end
    local ok, a, b, c, d, e, g = pcall(f, ...)
    if not ok then return nil end
    return Plain(a), Plain(b), Plain(c), Plain(d), Plain(e), Plain(g)
end
local function Print(msg) if ns.Print then ns.Print(msg) else print(msg) end end
local function Now() return (time and time()) or math.floor(GetTime and GetTime() or 0) end
local function Clock() return GetTime and GetTime() or 0 end
local function Money(c) c = math.floor(math.abs(tonumber(c) or 0)) return ns.Money and ns.Money(c) or (c .. "c") end
local function Big(n)
    n = math.floor(tonumber(n) or 0)
    if BreakUpLargeNumbers then local ok, s = pcall(BreakUpLargeNumbers, n) if ok and s then return s end end
    return tostring(n)
end
local function Dur(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
    if h > 0 then return ("%dh %02dm"):format(h, m) end
    return ("%dm %02ds"):format(m, sec % 60)
end
local function Date(t, fmt) return date and tostring(date(fmt, t)) or "" end
local function Day(t) return Date(t or Now(), "%Y-%m-%d") end

J.LIMIT = 5          -- dungeons an hour the game lets you into (Forever: 5, no limit a day)
J.HOUR = 3600
J.RESUME = 3600      -- back in the same one within this: the same run (unless it's another copy or it was reset)
J.RUNS_MAX = 150
J.LOG_MAX = 300
J.TRADES_MAX = 100
J.BGS_MAX = 300
J.DAYS_MAX = 120
J.MERGE = 120        -- the same kind of money this close together: one line in the list
J.AFTER = 2          -- a window shut a moment ago still counts (its money can come a moment late)

-- what each kind of money is called: in, and out
J.LABEL = {
    loot = { "Looted", "Looted" }, vendor = { "Sold to vendors", "Bought from vendors" }, repair = { "Repairs", "Repairs" },
    trade = { "Trades", "Trades" }, mail = { "Mail", "Mail (postage, sent, C.O.D.)" },
    ah = { "Auction house (sold)", "Auction house (deposits, bids)" }, quest = { "Quests", "Quests" },
    flight = { "Flights", "Flights" }, training = { "Training", "Training" },
    guildbank = { "From the guild bank", "To the guild bank" }, bank = { "Bank", "Bank (bag slots)" },
    barber = { "Barber", "Barber" }, stable = { "Stable", "Stable" }, talents = { "Talents reset", "Talents reset" },
    other = { "Other", "Other" },
}
function J.Label(k, c) local t = J.LABEL[k] or J.LABEL.other return t[(tonumber(c) or 0) < 0 and 2 or 1] end
-- the same, short: without its brackets ("Auction house", not "Auction house (deposits, bids)") – where it says in or out
function J.Brief(k, c) return (J.Label(k, c):gsub("%s*%b()", "")) end

-- ---------------------------------------------------------------- what's kept: one character's
function J.Key() return ns.CharKey and ns.CharKey() or "?" end
function J.Me()
    local d = db()
    if not d then return nil end
    local key = J.Key()
    if key:sub(1, 1) == "?" then return nil end   -- (its name not readable yet)
    if type(d.journal) ~= "table" then d.journal = {} end
    local me = d.journal[key]
    if type(me) ~= "table" then me = {}; d.journal[key] = me end
    for _, k in ipairs({ "runs", "days", "log", "trades" }) do if type(me[k]) ~= "table" then me[k] = {} end end
    return me
end
local function Trim(list, max) while #list > max do table.remove(list, 1) end end

-- ---------------------------------------------------------------- what an item fetches, its quality
J.prices = {}   -- item ID -> the vendor's price for one (it never changes: asked of the game once, not each second by the farm bar)
function J.SellPrice(id)
    if not id then return nil end
    if J.prices[id] then return J.prices[id] end
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not f then return nil end
    local r = { pcall(f, id) }
    if not r[1] then return nil end
    local v = tonumber(Plain(r[12]))   -- (its 11th: the vendor's price for one)
    if v then J.prices[id] = v end   -- (none yet – the item not read by the game: asked again)
    return v
end
function J.Quality(id)
    local CI = C_Item
    local q = id and CI and CI.GetItemQualityByID and Call(CI.GetItemQualityByID, id)
    if q == nil and id and GetItemInfo then q = select(3, Call(GetItemInfo, id)) end
    return tonumber(q)
end
function J.QualityHex(q)
    local c = ITEM_QUALITY_COLORS and q and ITEM_QUALITY_COLORS[q]
    if c and c.hex then return c.hex end
    return ({ [0] = "|cff9d9d9d", [1] = "|cffffffff", [2] = "|cff1eff00", [3] = "|cff0070dd", [4] = "|cffa335ee", [5] = "|cffff8000" })[q or 1] or "|cffffffff"
end
-- a run's items: what they fetch, how many of each quality
function J.Worth(r)
    local worth, q = 0, {}
    for _, it in ipairs(r.items or {}) do
        if it.v == nil then it.v = J.SellPrice(it.id) end
        if it.q == nil then it.q = J.Quality(it.id) end
        worth = worth + (it.v or 0) * (it.n or 1)
        if it.q then q[it.q] = (q[it.q] or 0) + (it.n or 1) end
    end
    return worth, q
end

-- ---------------------------------------------------------------- dungeons
J.run, J.visit = nil, nil   -- the run you're in; this time in it
-- in a dungeon or raid: its name, kind and id
function J.Where()
    local inside, kind = Call(IsInInstance)
    if not inside or (kind ~= "party" and kind ~= "raid") then return nil end
    local name, id
    if GetInstanceInfo then
        local r = { pcall(GetInstanceInfo) }
        if r[1] then name, id = Plain(r[2]), tonumber(Plain(r[9])) end
    end
    if type(name) ~= "string" or name == "" then name = Call(GetRealZoneText) or "A dungeon" end
    return name, kind, id or name
end
-- how many dungeons this hour (all your characters – the limit is the account's), and when the next one's free
function J.Hour(now)
    now = now or Now()
    local n, oldest = 0, nil
    local d = db()
    for _, me in pairs(type(d and d.journal) == "table" and d.journal or {}) do
        for _, r in ipairs(type(me) == "table" and type(me.runs) == "table" and me.runs or {}) do
            local t = tonumber(r.t) or 0
            if now - t < J.HOUR and now >= t then n = n + 1; if not oldest or t < oldest then oldest = t end end
        end
    end
    return n, oldest and (oldest + J.HOUR) or nil
end
-- the last 24 hours, all your characters: how many runs, the gold looted in them and the XP
J.DAY = 86400
function J.Day24(now)
    now = now or Now()
    local n, g, xp = 0, 0, 0
    local d = db()
    for _, me in pairs(type(d and d.journal) == "table" and d.journal or {}) do
        for _, r in ipairs(type(me) == "table" and type(me.runs) == "table" and me.runs or {}) do
            local t = tonumber(r.t) or 0
            if now - t < J.DAY and now >= t then n = n + 1; g = g + (tonumber(r.g) or 0); xp = xp + (tonumber(r.xp) or 0) end
        end
    end
    return n, g, xp
end
local function Snap(r) return { g = r.g or 0, xp = r.xp or 0, dead = r.dead or 0, items = #(r.items or {}), e = r.e, out = r.out or 0 } end
local function Counted(r)
    if not Opt("journalCount", true) then return end
    local n, free = J.Hour()
    local line = ("|cffffd100%s|r is %s %d of %d this hour |cff999999(%d in 24 hours)|r."):format(r.n,
        r.kind == "raid" and "instance" or "dungeon", n, J.LIMIT, (J.Day24()))
    if n >= J.LIMIT and free then
        line = line .. " |cffff4040That's the last one. The next one is free at " .. Date(free, "%H:%M") .. ".|r"
    elseif n == J.LIMIT - 1 then
        line = line .. " |cffff9040One more is left this hour.|r"
    end
    Print(line)
end
local function Begin(name, kind, id, now)
    local me = J.Me()
    if not me then return end
    local r = { n = name, kind = kind, id = id, t = now, lv = tonumber(Plain(UnitLevel and UnitLevel("player"))), g = 0, xp = 0, dead = 0, items = {} }
    me.runs[#me.runs + 1] = r
    Trim(me.runs, J.RUNS_MAX)
    J.run, J.visit = r, { t = now }
    Counted(r)
end
function J.Summary(r)
    local worth, q = J.Worth(r)
    if (r.g or 0) == 0 and #(r.items or {}) == 0 and (r.xp or 0) == 0 then return nil end
    local parts = { "|cffffd100" .. tostring(r.n) .. "|r took " .. Dur(J.Length(r)) }
    if (r.g or 0) > 0 then parts[#parts + 1] = Money(r.g) .. " looted" end
    if #(r.items or {}) > 0 then
        local qs = {}
        for _, k in ipairs({ 5, 4, 3, 2 }) do
            if q[k] then qs[#qs + 1] = J.QualityHex(k) .. q[k] .. " " .. (({ [2] = "green", [3] = "blue", [4] = "purple", [5] = "orange" })[k]) .. "|r" end
        end
        parts[#parts + 1] = "items worth " .. Money(worth) .. (#qs > 0 and (" (" .. table.concat(qs, ", ") .. ")") or "")
    end
    if (r.xp or 0) > 0 then parts[#parts + 1] = Big(r.xp) .. " XP" end
    if (r.dead or 0) > 0 then parts[#parts + 1] = r.dead .. (r.dead == 1 and " death" or " deaths") end
    if #parts == 1 then return parts[1] .. "." end
    local last = table.remove(parts)
    return parts[1] .. ", with " .. (#parts > 1 and (table.concat(parts, ", ", 2) .. " and ") or "") .. last .. "."
end
-- how long a run took: in it, not the time out of it
function J.Length(r) return math.max(0, (r.e or Now()) - (r.t or 0) - (r.out or 0)) end
-- gold an hour in a run: looted, and with its items' worth at a vendor (nil: under 5 minutes in it – too soon to say)
function J.PerHour(r)
    local len = J.Length(r)
    if len < 300 then return nil end
    local g, worth = r.g or 0, (J.Worth(r))
    return g / len * 3600, (g + worth) / len * 3600
end
local function Leave(now)
    local r = J.run
    J.run, J.visit = nil, nil
    if not r then return end
    r.e = now
    -- (each item once, its count summed: a long run is hundreds of loot lines, saved for good. Not during the run: J.Saw
    --  splits it by how many there were)
    if type(r.items) == "table" and #r.items > 1 then
        local by, out = {}, {}
        for _, it in ipairs(r.items) do
            local key = type(it) == "table" and (it.id or it.name) or nil
            local m = key and by[key]
            if m then m.n = (m.n or 1) + (it.n or 1)
            else
                if key then by[key] = it end
                out[#out + 1] = it
            end
        end
        r.items = out
    end
    if Opt("journalSay", true) then
        local s = J.Summary(r)
        if s then Print(s) end
    end
    J.Changed()
end
-- in or out of a dungeon (logging in, a loading screen, a new zone)
function J.Check()
    if not Opt("journalRuns", true) then if J.run then Leave(Now()) end return end
    local me = J.Me()
    if not me then return end
    local now = Now()
    local name, kind, id = J.Where()
    if not name then
        if J.run then Leave(now) end
        local last = me.runs[#me.runs]   -- (a run left open: logged out in it, the game shut)
        if last and not last.e then last.e = tonumber(last.seen) or last.t end
        return
    end
    if J.run and J.run.id == id then return end
    if J.run then Leave(now) end
    local last = me.runs[#me.runs]
    if last and last.id == id and not last.reset and now - (tonumber(last.e or last.seen) or last.t or 0) < J.RESUME then
        local snap = Snap(last)
        if last.e then last.out = (last.out or 0) + math.max(0, now - last.e) end
        last.e = nil
        J.run, J.visit = last, { t = now, snap = snap, resumed = true }
    else
        Begin(name, kind, id, now)
    end
    J.Party()
    J.XPStart()
    J.Changed()
end
-- a mob's GUID: which copy of the dungeon this is (its 5th part) – another than the run's: a new run from when you came in
function J.Saw(guid)
    local r, v = J.run, J.visit
    if not (r and v) or v.z or type(guid) ~= "string" then return end
    local kind, zone = guid:match("^(%a+)%-%d+%-%d+%-%d+%-(%d+)%-")
    if (kind ~= "Creature" and kind ~= "Vehicle") or not zone then return end
    zone = tonumber(zone)
    v.z = zone
    if not r.z then r.z = zone return end
    if r.z == zone or not (v.resumed and v.snap) then return end
    local s, me = v.snap, J.Me()
    if not me then return end
    local new = { n = r.n, kind = r.kind, id = r.id, t = v.t, lv = tonumber(Plain(UnitLevel and UnitLevel("player"))), z = zone,
        g = (r.g or 0) - s.g, xp = (r.xp or 0) - s.xp, dead = (r.dead or 0) - s.dead, items = {} }
    for i = s.items + 1, #r.items do new.items[#new.items + 1] = r.items[i] end
    for i = #r.items, s.items + 1, -1 do table.remove(r.items, i) end
    r.g, r.xp, r.dead, r.e, r.out = s.g, s.xp, s.dead, s.e or v.t, s.out
    me.runs[#me.runs + 1] = new
    Trim(me.runs, J.RUNS_MAX)
    J.run, J.visit = new, { t = v.t, z = zone }
    Counted(new)
    J.Changed()
end
-- "Deadmines has been reset.": the next time in is a new run
function J.System(msg)
    msg = Plain(msg)
    if type(msg) ~= "string" then return end
    if not J.resetPat then
        local f = type(INSTANCE_RESET_SUCCESS) == "string" and INSTANCE_RESET_SUCCESS or "%s has been reset."
        J.resetPat = "^" .. f:gsub("[%%%(%)%.%[%]%*%+%-%?%^%$]", "%%%0"):gsub("%%%%s", "(.+)") .. "$"
    end
    local name = msg:match(J.resetPat)
    local me = name and J.Me()
    if not me then return end
    for _, r in ipairs(me.runs) do if r.n == name and r ~= J.run then r.reset = true end end
end
-- XP: what you got in a run
function J.XPStart()
    J.xp = { x = tonumber(Plain(UnitXP and UnitXP("player"))), max = tonumber(Plain(UnitXPMax and UnitXPMax("player"))),
        lv = tonumber(Plain(UnitLevel and UnitLevel("player"))) }
end
function J.XP()
    local p = J.xp
    local x, max, lv = tonumber(Plain(UnitXP and UnitXP("player"))), tonumber(Plain(UnitXPMax and UnitXPMax("player"))),
        tonumber(Plain(UnitLevel and UnitLevel("player")))
    J.xp = { x = x, max = max, lv = lv }
    if not (p and p.x and x and J.run) then return end
    local got = (lv and p.lv and lv > p.lv) and ((p.max or p.x) - p.x + x) or (x - p.x)
    if got > 0 then J.run.xp = (J.run.xp or 0) + got; J.run.seen = Now() end
end
-- who was with you: "Name|CLASS" each (the game's class token), a name once
function J.AddWho(list, name, token)
    if type(list) ~= "table" or type(name) ~= "string" or name == "" or #list >= 80 then return end
    local key = name .. "|"
    for _, w in ipairs(list) do if w:sub(1, #key) == key then return end end
    list[#list + 1] = key .. (type(token) == "string" and token or "")
end
function J.Party()
    local r = J.run
    if not r then return end
    r.who = type(r.who) == "table" and r.who or {}
    local raid = Call(IsInRaid)
    local n = tonumber((Call(GetNumGroupMembers))) or 0
    for i = 1, raid and n or math.min(4, n) do
        local u = (raid and "raid" or "party") .. i
        if not Call(UnitIsUnit, u, "player") then
            local name, realm = Call(UnitName, u)
            local _, token = Call(UnitClass, u)
            if type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT then
                J.AddWho(r.who, (type(realm) == "string" and realm ~= "") and (name .. "-" .. realm) or name, token)
            end
        end
    end
end
-- the names, each in its class's colour: a line of them (max: then "and N more")
function J.Names(list, max)
    local out = {}
    for i, w in ipairs(type(list) == "table" and list or {}) do
        if i > (max or 40) then out[#out + 1] = "|cff999999and " .. (#list - i + 1) .. " more|r" break end
        local name, token = w:match("^(.-)|(.*)$")
        local c = token and RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
        name = name or w
        out[#out + 1] = c and ("|c" .. (c.colorStr or "ffffffff") .. name .. "|r") or name
    end
    return table.concat(out, ", ")
end
function J.Died() if J.run then J.run.dead = (J.run.dead or 0) + 1; J.Changed() end end
-- "You receive loot: [Item]x2.": in a run, its items
local function Pat(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
    p = p:gsub("%%%%%d%%%$s", "(.+)"):gsub("%%%%s", "(.+)"):gsub("%%%%%d%%%$d", "(%%d+)"):gsub("%%%%d", "(%%d+)")
    return "^" .. p
end
-- the line's item: id, how many, its link, and whether it was pushed to you (bought, mailed, a quest's) – nil: not yours
function J.LootItem(msg)
    msg = Plain(msg)
    if type(msg) ~= "string" then return nil end
    if not J.lootPats then
        J.lootPats = {}
        for _, n in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF" }) do
            local p = Pat(_G[n])
            if p then J.lootPats[#J.lootPats + 1] = { p, n:find("PUSHED", 1, true) ~= nil } end
        end
    end
    for _, p in ipairs(J.lootPats) do
        local link, n = msg:match(p[1])
        if link then
            local id = tonumber(link:match("item:(%d+)"))
            if not id then return nil end
            return id, tonumber(n) or 1, link, p[2]
        end
    end
end
function J.Loot(msg)
    local r = J.run
    if not r then return end
    local id, n, link, pushed = J.LootItem(msg)
    if not id or pushed then return end   -- (pushed: bought, mailed, a quest's – not looted; the farm bar leaves them out too)
    r.items[#r.items + 1] = { id = id, n = n, name = link:match("%[(.-)%]"), q = J.Quality(id), v = J.SellPrice(id) }
    r.seen = Now()
    J.Changed()
end

-- ---------------------------------------------------------------- gold: what each change of it was
local open, after, mark = {}, {}, nil   -- windows open; shut a moment ago (until); a thing that just happened
J.open, J.after = open, after
local ORDER = { "vendor", "mail", "ah", "flight", "training", "guildbank", "bank", "barber", "stable", "quest", "loot" }
-- (sign: only gold in (1) or out (-1); used once)
function J.Mark(k, sec, x, sign) mark = { k = k, untilT = Clock() + (sec or 3), x = x, sign = sign } end
function J.Opened(k) open[k] = true; after[k] = nil end
function J.Closed(k) if open[k] then open[k] = nil; after[k] = Clock() + J.AFTER end end
-- what a change of d copper was, and with whom
function J.Kind(d)
    local now = Clock()
    if open.trade or (J.tradeUntil and now < J.tradeUntil) then return "trade", J.tradeWho end
    if mark and now < mark.untilT and (not mark.sign or (d > 0) == (mark.sign > 0)) then
        local m = mark
        mark = nil
        return m.k, m.x
    end
    if open.vendor and d < 0 and InRepairMode and Call(InRepairMode) then return "repair" end
    for _, k in ipairs(ORDER) do if open[k] then return k end end
    for _, k in ipairs(ORDER) do if after[k] and now < after[k] then return k end end
    if J.lootUntil and now < J.lootUntil then return "loot" end
    if d > 0 and J.Where() then return "loot" end
    return "other"
end
-- put down: the day's totals, the list (merged with the same a moment ago), a run's gold
function J.Book(k, d, x)
    local me = J.Me()
    if not me or d == 0 then return end
    local now = Now()
    local day = Day(now)
    local dd = me.days[day]
    if type(dd) ~= "table" then
        dd = { i = {}, o = {} }
        me.days[day] = dd
        local keys = {}
        for k2 in pairs(me.days) do keys[#keys + 1] = k2 end
        if #keys > J.DAYS_MAX then
            table.sort(keys)
            for i = 1, #keys - J.DAYS_MAX do me.days[keys[i]] = nil end
        end
    end
    local side = d > 0 and dd.i or dd.o
    side[k] = (side[k] or 0) + math.abs(d)
    local last = me.log[#me.log]
    if last and last.k == k and last.x == x and now - (last.t or 0) < J.MERGE and (last.c > 0) == (d > 0) then
        last.c, last.t, last.n = last.c + d, now, (last.n or 1) + 1
    else
        me.log[#me.log + 1] = { t = now, k = k, c = d, x = x }
        Trim(me.log, J.LOG_MAX)
    end
end
J.money = nil
function J.Money()
    local m = tonumber((Call(GetMoney)))
    if not m then return end
    local me = J.Me()
    if me then me.money, me.at = m, Now() end
    local was = J.money
    J.money = m
    if was == nil or m == was then return end
    local d = m - was
    local k, x = J.Kind(d)
    if k == "loot" and J.run and Opt("journalRuns", true) then J.run.g = (J.run.g or 0) + d; J.run.seen = Now() end
    if Opt("journalGold", true) then J.Book(k, d, x) end
    if k == "loot" and ns.Farm then ns.Farm.Coins(d) end   -- (the farm bar)
    J.Changed()
end

-- a trade: who, the gold and the items each way – put down when it's done
local function TradeItems(info, link)
    local out = {}
    for i = 1, 6 do
        local name, _, n = Call(info, i)
        if type(name) == "string" and name ~= "" then
            local l = Call(link, i)
            out[#out + 1] = { id = type(l) == "string" and tonumber(l:match("item:(%d+)")) or nil, n = tonumber(n) or 1, name = name }
        end
    end
    return out
end
function J.TradeShow()
    local who
    if ns.PlayerKey then local _, full = ns.PlayerKey("NPC") who = full end
    J.trade = { w = who or "someone", gi = 0, go = 0, ii = {}, io = {} }
    J.tradeWho = J.trade.w
    open.trade = true
end
function J.TradeRead()
    local t = J.trade
    if not t or t.both then return end   -- (both said yes: as it was then, not the window emptied after)
    t.gi = tonumber((Call(GetTargetTradeMoney))) or t.gi
    t.go = tonumber((Call(GetPlayerTradeMoney))) or t.go
    t.ii = TradeItems(GetTradeTargetItemInfo, GetTradeTargetItemLink)
    t.io = TradeItems(GetTradePlayerItemInfo, GetTradePlayerItemLink)
end
function J.TradeDone()
    local t = J.trade
    if not t and J.tradeShut and Clock() - J.tradeShut.at <= 3 then t = J.tradeShut.t end   -- (the game says so after the window shut)
    J.trade, J.tradeShut = nil, nil
    open.trade = nil
    J.tradeUntil = Clock() + 3   -- (its gold can come a moment after)
    if not t then return end
    if t.gi == 0 and t.go == 0 and #t.ii == 0 and #t.io == 0 then return end
    local me = J.Me()
    if not me or not Opt("journalGold", true) then return end
    t.t = Now()
    me.trades[#me.trades + 1] = t
    Trim(me.trades, J.TRADES_MAX)
    J.Changed()
end
function J.TradeClosed()
    if open.trade then open.trade = nil; J.tradeUntil = Clock() + 3 end
    if J.trade then J.tradeShut = { t = J.trade, at = Clock() } end   -- (kept a moment: "Trade complete." comes after this)
    J.trade = nil
end
-- both said yes: read once more, and kept as it is
function J.TradeBoth(mine, theirs)
    if J.trade and Plain(mine) == 1 and Plain(theirs) == 1 then J.TradeRead(); J.trade.both = true end
end
-- the mail: gold from a sale at the auction house, or from someone
function J.MailTake(i)
    local _, _, sender, subject = Call(GetInboxHeaderInfo, i)
    local ah = (type(sender) == "string" and sender:find("Auction")) or (type(subject) == "string" and subject:find("^Auction"))
    J.Mark(ah and "ah" or "mail", 3, (not ah and type(sender) == "string") and sender or nil, 1)
end

-- ---------------------------------------------------------------- the window: Dungeons · Gold · Trades
-- One layout for all three: tiles up top with the numbers that matter; then the detail – the gold's in and out side by
-- side, each kind with its icon and a bar of its share; tables under a header band, every other row a shade lighter.
-- ---------------------------------------------------------------- battlegrounds: each game
-- the list (oldest first); the first time, the games the planner already knew (its last 30)
function J.BGs()
    local me = J.Me()
    if not me then return nil end
    if type(me.bgs) ~= "table" then
        me.bgs = {}
        local st = ns.Plan and ns.Plan.Store and ns.Plan.Store()
        for _, g in ipairs(type(st) == "table" and type(st.games) == "table" and st.games or {}) do
            if type(g) == "table" then
                me.bgs[#me.bgs + 1] = { t = g.t, secs = g.secs, bg = g.bg, won = g.won, honor = g.honor, rp = g.rp, marks = g.marks, mark = g.mark }
            end
        end
    end
    if not me.bgNames then J.FixNames(me.bgs); me.bgNames = 1 end
    return me.bgs
end
-- games kept with the zone you queued in for their name (read before the battleground's own came in): its marks
-- say which one it was; without any, not known
J.KEEP_WHO = 100   -- the players kept for this many of the latest games
function J.FixNames(list)
    local names = ns.Plan and ns.Plan.MARK_NAME or {}
    local known = {}
    for _, n in pairs(names) do known[n] = true end
    for _, g in ipairs(list) do
        if type(g) == "table" then
            if g.mark and names[g.mark] then g.bg = names[g.mark]
            elseif not known[g.bg] then g.bg = nil end
        end
    end
end
-- a game is over: { t, secs, bg, won (nil: left before the end), honor, rp, marks, mark, rank, hk, kb, deaths }
function J.AddBG(g)
    local list = type(g) == "table" and J.BGs()
    if not list then return end
    list[#list + 1] = g
    Trim(list, J.BGS_MAX)
    for i = 1, #list - J.KEEP_WHO do list[i].team, list[i].foes = nil, nil end
    J.Changed()
end

local W, H, PAD = 700, 566, 18
local IW = W - 2 * PAD
local ROWS, ROW_H, LROWS, LROW_H = 18, 20, 9, 18
local TILE_Y, TILE_H = -72, 58
local win
J.view, J.period, J.top = "runs", "today", 0
J.PERIODS = { { "today", "Today" }, { "yesterday", "Yesterday" }, { "week", "The last 7 days" }, { "month", "The last 30 days" }, { "all", "All kept" } }
-- the days a period adds up
function J.Days(period)
    local now = Now()
    local want = {}
    if period == "today" then want[Day(now)] = true
    elseif period == "yesterday" then want[Day(now - 86400)] = true
    elseif period == "week" or period == "month" then
        for i = 0, (period == "week" and 6 or 29) do want[Day(now - i * 86400)] = true end
    else return nil end
    return want
end
function J.Totals(period)
    local me = J.Me()
    local inn, out = {}, {}
    if not me then return inn, out end
    local want = J.Days(period)
    for day, dd in pairs(me.days) do
        if type(dd) == "table" and (not want or want[day]) then
            for k, v in pairs(dd.i or {}) do inn[k] = (inn[k] or 0) + v end
            for k, v in pairs(dd.o or {}) do out[k] = (out[k] or 0) + v end
        end
    end
    return inn, out
end
local function Sorted(t)
    local l = {}
    for k, v in pairs(t) do l[#l + 1] = { k, v } end
    table.sort(l, function(a, b) return a[2] > b[2] end)
    return l
end
local function When(t)
    if not t then return "" end
    if Day(t) == Day(Now()) then return "Today " .. Date(t, "%H:%M") end
    if Day(t) == Day(Now() - 86400) then return "Yesterday " .. Date(t, "%H:%M") end
    return Date(t, "%d %b %H:%M")
end
local function Signed(c)
    c = tonumber(c) or 0
    if c < 0 then return "|cffff6060-|r" .. Money(-c) end
    return "|cff40ff40+|r" .. Money(c)
end
-- an amount in a tile: gold and silver (copper only under a gold); 1000 gold and more: the gold
local function Short(c)
    c = math.floor(math.abs(tonumber(c) or 0))
    local g = math.floor(c / 10000)
    if g >= 1000 then return Money(g * 10000) end
    if g >= 1 then return Money(c - c % 100) end
    return Money(c)
end
-- in a tile's small line: the gold only (under a gold: as it is)
local function Golds(c)
    c = math.floor(math.abs(tonumber(c) or 0))
    return c >= 10000 and Money(c - c % 10000) or Money(c)
end
local function ItemLine(it)
    return J.QualityHex(it.q or J.Quality(it.id)) .. tostring(it.name or ("item " .. tostring(it.id))) .. "|r" .. ((it.n or 1) > 1 and (" ×" .. it.n) or "")
end
-- each kind's icon
J.ICON = { loot = "INV_Misc_Bag_10", vendor = "INV_Misc_Coin_01", repair = "Trade_BlackSmithing", trade = "Achievement_Reputation_01",
    mail = "INV_Letter_15", ah = "INV_Misc_Coin_02", quest = "INV_Misc_Note_01", flight = "Ability_Mount_Gryphon_01",
    training = "INV_Misc_Book_11", guildbank = "INV_Shirt_GuildTabard_01", bank = "INV_Misc_Bag_08", barber = "INV_Misc_Comb_02",
    stable = "Ability_Hunter_BeastCall", talents = "INV_Misc_Book_09", other = "INV_Misc_QuestionMark" }
function J.Icon(k) return "Interface\\Icons\\" .. (J.ICON[k] or J.ICON.other) end
local GREEN, RED = { 0.3, 0.85, 0.4 }, { 0.92, 0.36, 0.3 }
local function Tex(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetColorTexture(r, g, b, a)
    return t
end
local function Text(parent, font, x, y, w, justify)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if w then t:SetWidth(w) end
    t:SetJustifyH(justify or "LEFT")
    t:SetWordWrap(false)
    return t
end
-- the accent as a colour code, read as it's painted
local function Acc()
    local a = ns.C.accent
    return ("|cff%02x%02x%02x"):format(a[1] * 255, a[2] * 255, a[3] * 255)
end
-- a small heading: SemiBold 11, muted (a column's) or in the accent
local function Head(fs, accent)
    if ns.Font then ns.Font(fs, "semibold", 11) end
    fs.wxFont = true
    local c = accent and ns.C.accent or ns.C.muted
    fs:SetTextColor(c[1], c[2], c[3])
    return fs
end
-- a card: a shade lighter than the window, rounded, a thin line round it
local function Inset(parent, x, y, w, h)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    f:SetSize(w, h)
    local box, C = ns.RoundBox(f, 8), ns.C
    box:Fill(C.card[1], C.card[2], C.card[3], 1)
    box:Edge(C.line[1], C.line[2], C.line[3], 1)
    return f
end
-- the tiles: { key, LABEL } each – .label, .value (big), .sub (small, grey)
local function Tiles(parent, list)
    local gap = 8
    local w = math.floor((IW - gap * (#list - 1)) / #list)
    local out = {}
    for i, l in ipairs(list) do
        local t = Inset(parent, PAD + (i - 1) * (w + gap), TILE_Y, w, TILE_H)
        t.label = Head(Text(t, "GameFontNormalSmall", 10, -8, w - 20))
        t.label:SetText(l[2])
        t.value = Text(t, "GameFontHighlightLarge", 10, -23, w - 20)
        t.value.max = w - 20
        t.sub = Text(t, "GameFontDisableSmall", 10, -42, w - 20)
        if ns.Font then ns.Font(t.sub, "regular", 11) end   -- (a size down: the longest just fit)
        t.sub.wxFont = true
        local m = ns.C.muted
        t.sub:SetTextColor(m[1], m[2], m[3])
        t.w = w
        out[l[1]] = t
    end
    return out
end
-- a tile's number: big – a size smaller if it won't fit (never cut short); r, g, b: its colour
local function Font(name) return ns.FontObj and ns.FontObj(name) or name end
local function Fit(fs, text, r, g, b)
    fs:SetFontObject(Font("GameFontHighlightLarge"))
    fs.wxFont = true
    fs:SetText(text)
    local w = tonumber(fs:GetStringWidth())
    if w and fs.max and w > fs.max then fs:SetFontObject(Font("GameFontHighlight")) end
    local t = ns.C.text
    fs:SetTextColor(r or t[1], g or t[2], b or t[3])
end
-- a table's header: { title, x, width, justify } each, a line under it
local function Band(parent, y, cols)
    local b = CreateFrame("Frame", nil, parent)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y)
    b:SetSize(IW, 20)
    local e = ns.C.line
    local line = Tex(b, "BORDER", e[1], e[2], e[3], 1)
    line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
    for _, c in ipairs(cols) do
        local t = Head(Text(b, "GameFontNormalSmall", c[2], -4, c[3], c[4]))
        t:SetText(c[1])
    end
    return b
end
-- a table's rows: { x, width, justify } each a column (r.c[i]); { x, icon = true }: an icon (r.icon)
local function Rows(parent, y, n, h, cols, onEnter, onMenu)
    local rows = {}
    for i = 1, n do
        local r = CreateFrame("Button", nil, parent)
        r:SetSize(IW, h)
        r:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, y - (i - 1) * h)
        r:RegisterForClicks("AnyUp")
        if i % 2 == 0 then local c = ns.C.row; Tex(r, "BACKGROUND", c[1], c[2], c[3], 0.5):SetAllPoints() end
        Tex(r, "HIGHLIGHT", 1, 1, 1, 0.05):SetAllPoints()
        r.c = {}
        for _, c in ipairs(cols) do
            if c.icon then
                r.icon = r:CreateTexture(nil, "ARTWORK")
                r.icon:SetSize(h - 6, h - 6)
                r.icon:SetPoint("LEFT", r, "LEFT", c[1], 0)
                r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            else
                local t = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                t:SetPoint("LEFT", r, "LEFT", c[1], 0)
                t:SetWidth(c[2])
                t:SetJustifyH(c[3] or "LEFT")
                t:SetWordWrap(false)
                r.c[#r.c + 1] = t
            end
        end
        if onEnter then r:SetScript("OnEnter", onEnter); r:SetScript("OnLeave", GameTooltip_Hide) end
        if onMenu then r:SetScript("OnClick", function(self, button) if button == "RightButton" and self.data then onMenu(self) end end) end
        r:EnableMouseWheel(true)
        r:SetScript("OnMouseWheel", function(_, d) J.top = math.max(0, J.top - d * 3); J.Paint() end)
        r:Hide()
        rows[i] = r
    end
    return rows
end
-- money in or out: a panel – its title and total, then each kind: icon, name, its share, the amount, a bar of its share
local SIDE_ROWS, SIDE_RH = 6, 24
local function Side(parent, x, y, w, title, color)
    local p = Inset(parent, x, y, w, 26 + SIDE_ROWS * SIDE_RH + 8)
    p.title = Head(Text(p, "GameFontNormal", 10, -8, w - 20), true)
    p.title:SetText(title)
    p.total = Text(p, "GameFontHighlight", 10, -7, w - 20, "RIGHT")
    local e = ns.C.line
    local line = Tex(p, "BORDER", e[1], e[2], e[3], 1)
    line:SetPoint("TOPLEFT", p, "TOPLEFT", 8, -26); line:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -26); line:SetHeight(1)
    p.rows = {}
    local rw = w - 20
    for i = 1, SIDE_ROWS do
        local r = CreateFrame("Frame", nil, p)
        r:SetSize(rw, SIDE_RH)
        r:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -32 - (i - 1) * SIDE_RH)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 0, -1)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.amount = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.amount:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, -2)
        r.amount:SetJustifyH("RIGHT")
        r.amount:SetWordWrap(false)
        r.label = Text(r, "GameFontHighlightSmall", 22, -2)
        r.label:SetPoint("TOPRIGHT", r.amount, "TOPLEFT", -8, 0)
        r.track = Tex(r, "BACKGROUND", e[1], e[2], e[3], 1)
        r.track:SetPoint("TOPLEFT", r, "TOPLEFT", 22, -15)
        r.track:SetSize(rw - 22, 3)
        r.bar = Tex(r, "ARTWORK", color[1], color[2], color[3], 0.85)
        r.bar:SetPoint("TOPLEFT", r.track, "TOPLEFT")
        r.bar:SetSize(1, 3)
        r.trackW = rw - 22
        r:Hide()
        p.rows[i] = r
    end
    p.none = Text(p, "GameFontDisableSmall", 10, -36, w - 20)
    return p
end
local function PaintSide(p, t, sign)
    local l, total = Sorted(t), 0
    for _, e in ipairs(l) do total = total + e[2] end
    if #l > SIDE_ROWS then   -- (the smallest together: everything else)
        local rest = 0
        for i = SIDE_ROWS, #l do rest = rest + l[i][2] end
        for i = #l, SIDE_ROWS, -1 do l[i] = nil end
        l[SIDE_ROWS] = { "rest", rest }
    end
    p.total:SetText(total > 0 and Money(total) or "")
    for i, r in ipairs(p.rows) do
        local e = l[i]
        r.k = e and e[1]
        if e then
            local share = total > 0 and e[2] / total or 0
            r.icon:SetTexture(J.Icon(e[1] == "rest" and "other" or e[1]))
            r.label:SetText((e[1] == "rest" and "Everything else" or J.Brief(e[1], sign)) .. "  |cff808080" .. math.floor(share * 100 + 0.5) .. "%|r")
            r.amount:SetText(Money(e[2]))
            r.bar:SetWidth(math.max(1, math.floor(r.trackW * share + 0.5)))
            r:Show()
        else r:Hide() end
    end
    p.none:SetShown(#l == 0)
    return total, l[1] and l[1][1]
end
local function RunTip(self)
    local r = self.data
    if not r then return end
    local worth = J.Worth(r)
    local lines = { When(r.t) .. (r.lv and ("  ·  level " .. r.lv) or "") .. (r.e and "" or "  ·  |cff40ff40now|r"),
        "Time in it: " .. Dur(J.Length(r)) .. ((r.out or 0) > 60 and ("  |cff999999(" .. Dur(r.out) .. " out of it)|r") or "") }
    local gph, aph = J.PerHour(r)
    lines[#lines + 1] = "Gold looted: " .. Money(r.g or 0) .. (gph and ("  |cff999999(" .. Money(gph) .. " an hour)|r") or "")
    lines[#lines + 1] = "Items: worth " .. Money(worth) .. " at a vendor"
    lines[#lines + 1] = Acc() .. "In all: " .. Money((r.g or 0) + worth) .. (aph and ("  –  " .. Money(aph) .. " an hour") or "") .. "|r"
    local grey, greyN, shown = 0, 0, 0
    local merged, order = {}, {}
    for _, it in ipairs(r.items or {}) do
        local key = it.id or it.name
        if merged[key] then merged[key].n = merged[key].n + (it.n or 1)
        else merged[key] = { id = it.id, name = it.name, q = it.q, v = it.v, n = it.n or 1 }; order[#order + 1] = merged[key] end
    end
    for _, it in ipairs(order) do
        if (it.q or 1) <= 1 then greyN = greyN + it.n; grey = grey + (it.v or 0) * it.n
        elseif shown < 16 then lines[#lines + 1] = "   " .. ItemLine(it); shown = shown + 1 end
    end
    if greyN > 0 then lines[#lines + 1] = "   |cff9d9d9d" .. greyN .. " grey and white – " .. Money(grey) .. "|r" end
    if (r.xp or 0) > 0 then
        local len = J.Length(r)
        lines[#lines + 1] = "XP: " .. Big(r.xp) .. (len >= 300 and ("  |cff999999(" .. Big(r.xp / len * 3600) .. " an hour)|r") or "")
    end
    if (r.dead or 0) > 0 then lines[#lines + 1] = "|cffff6060Deaths: " .. r.dead .. "|r" end
    if type(r.who) == "table" and #r.who > 0 then lines[#lines + 1] = "With " .. J.Names(r.who) end
    lines[#lines + 1] = "|cff999999Right-click: take it off|r"
    ns.Kit.Tip(self, tostring(r.n), unpack(lines))
end
local function RunMenu(self)
    local r = self.data
    if not (r and ns.ShowMenu) then return end
    ns.ShowMenu(self, tostring(r.n), { { "Take this run off the journal", function()
        local me = J.Me()
        if not me then return end
        for i, o in ipairs(me.runs) do if o == r then table.remove(me.runs, i) break end end
        if J.run == r then J.run, J.visit = nil, nil end
        J.Paint()
    end } })
end
local function TradeTip(self)
    local t = self.data
    if not t then return end
    local lines = { When(t.t) }
    if (t.gi or 0) > 0 then lines[#lines + 1] = "|cff40ff40You got|r " .. Money(t.gi) end
    if (t.go or 0) > 0 then lines[#lines + 1] = "|cffff6060You gave|r " .. Money(t.go) end
    if #(t.ii or {}) > 0 then lines[#lines + 1] = "|cff40ff40You got:|r"; for _, it in ipairs(t.ii) do lines[#lines + 1] = "   " .. ItemLine(it) end end
    if #(t.io or {}) > 0 then lines[#lines + 1] = "|cffff6060You gave:|r"; for _, it in ipairs(t.io) do lines[#lines + 1] = "   " .. ItemLine(it) end end
    ns.Kit.Tip(self, "Trade with " .. tostring(t.w), unpack(lines))
end
local function LogTip(self)
    local e = self.data
    if not e then return end
    ns.Kit.Tip(self, J.Label(e.k, e.c), When(e.t) .. ((e.n or 1) > 1 and ("  ·  " .. e.n .. " times") or ""), Signed(e.c),
        e.x and ("|cff999999" .. tostring(e.x) .. "|r") or nil)
end
local function BGTip(self)
    local g = self.data
    if not g then return end
    local res = g.won == true and "|cff40ff40Won|r" or g.won == false and "|cffff6060Lost|r" or "|cff999999Left before the end|r"
    local lines = { When(g.t), res .. ((g.secs or 0) > 0 and ("  |cff999999" .. Dur(g.secs) .. " long|r") or "") }
    lines[#lines + 1] = Big(g.honor or 0) .. " Honor"
    lines[#lines + 1] = Big(g.rp or 0) .. " Rank Points"
    local names = ns.Plan and ns.Plan.MARK_NAME
    if (g.marks or 0) > 0 then
        lines[#lines + 1] = g.marks .. " " .. ((g.mark and names and names[g.mark]) or "battleground") .. (g.marks == 1 and " mark" or " marks")
    end
    if g.rank then lines[#lines + 1] = "Rank " .. g.rank .. " after it" end
    if g.hk then lines[#lines + 1] = g.hk .. (g.hk == 1 and " honorable kill" or " honorable kills") end
    if g.kb then lines[#lines + 1] = g.kb .. (g.kb == 1 and " killing blow" or " killing blows") end
    if g.deaths then lines[#lines + 1] = g.deaths .. (g.deaths == 1 and " death" or " deaths") end
    if type(g.team) == "table" and #g.team > 0 then lines[#lines + 1] = "|cff40ff40Your team|r " .. J.Names(g.team) end
    if type(g.foes) == "table" and #g.foes > 0 then lines[#lines + 1] = "|cffff6060Against you|r " .. J.Names(g.foes) end
    lines[#lines + 1] = "|cff999999Right-click to take it off|r"
    ns.Kit.Tip(self, tostring(g.bg or "Battleground"), unpack(lines))
end
local function BGMenu(self)
    local g = self.data
    if not (g and ns.ShowMenu) then return end
    ns.ShowMenu(self, tostring(g.bg or "Battleground"), { { "Take this game off the journal", function()
        local list = J.BGs() or {}
        for i, o in ipairs(list) do if o == g then table.remove(list, i) break end end
        J.Paint()
    end } })
end

local function Build()
    local K = ns.Kit
    local f = CreateFrame("Frame", "WatchXJournal", UIParent)
    win = f
    f:SetSize(W, H)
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
        K.SavePoint(self, "journalPoint")
    end)
    K.LoadPoint(f, "journalPoint", { "CENTER", "CENTER", 0, 40 })
    K.Window(f, "Journal")
    tinsert(UISpecialFrames, "WatchXJournal")   -- (Esc shuts it)
    K.CloseX(f)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d) J.top = math.max(0, J.top - d * 3); J.Paint() end)
    -- the tabs: the one shown lit, a line in the accent under it
    f.tabs = {}
    local tx = PAD
    local A = ns.C.accent
    for _, t in ipairs({ { "runs", "Dungeons" }, { "bgs", "Battlegrounds" }, { "gold", "Gold" }, { "trades", "Trades" } }) do
        local b = CreateFrame("Button", nil, f)
        b.fs = b:CreateFontString(nil, "OVERLAY")
        b.fs:SetFontObject(Font("GameFontNormal"))
        b.fs.wxFont = true
        b.fs:SetPoint("LEFT", b, "LEFT", 4, 0)
        b.fs:SetText(t[2])
        local w = (tonumber(b.fs:GetStringWidth()) or 60) + 8
        b:SetSize(w, 22)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", tx, -38)
        b.line = Tex(b, "ARTWORK", A[1], A[2], A[3], 1)
        b.line:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, -2); b.line:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, -2); b.line:SetHeight(2)
        if ns.RoundBox then ns.RoundBox(b, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.05) end
        tx = tx + w + 18
        b.key = t[1]
        b:SetScript("OnClick", function(self) J.view = self.key; J.top = 0; J.Paint() end)
        f.tabs[#f.tabs + 1] = b
    end
    local e = ns.C.line
    local strip = Tex(f, "BORDER", e[1], e[2], e[3], 1)
    strip:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -62); strip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -62); strip:SetHeight(1)
    f.views = {}
    for _, k in ipairs({ "runs", "bgs", "gold", "trades" }) do
        local v = CreateFrame("Frame", nil, f)
        v:SetAllPoints(f)
        v:Hide()
        f.views[k] = v
    end
    -- DUNGEONS: this hour, the next free, the one you're in, today – then every run
    local v = f.views.runs
    v.tiles = Tiles(v, { { "hour", "THIS HOUR" }, { "next", "NEXT ONE FREE" }, { "now", "NOW IN" }, { "day", "LAST 24 HOURS" } })
    v.pips = {}
    for i = 1, J.LIMIT do
        local pip = Tex(v.tiles.hour, "ARTWORK", 1, 1, 1, 0.12)
        pip:SetSize(9, 9)
        pip:SetPoint("TOPRIGHT", v.tiles.hour, "TOPRIGHT", -10 - (J.LIMIT - i) * 12, -29)
        v.pips[i] = pip
    end
    local RC = { { "Dungeon", 8, 170 }, { "When", 186, 110 }, { "Time", 304, 64 }, { "Gold looted", 372, 104, "RIGHT" },
        { "Items' worth", 486, 104, "RIGHT" }, { "XP", 598, 58, "RIGHT" } }
    Band(v, -142, RC)
    v.rows = Rows(v, -164, ROWS, ROW_H, { { 8, 170 }, { 186, 110 }, { 304, 64 }, { 372, 104, "RIGHT" }, { 486, 104, "RIGHT" }, { 598, 58, "RIGHT" } }, RunTip, RunMenu)
    v.none = Text(v, "GameFontDisableSmall", PAD + 8, -172, IW - 16)
    v.none:SetText("No runs yet. Each dungeon run shows here, with its time, your loot, gold and XP.")
    -- BATTLEGROUNDS: how many (won, lost), the Honor and Rank Points, the last 24 hours – then each game
    v = f.views.bgs
    v.tiles = Tiles(v, { { "games", "GAMES" }, { "honor", "HONOR" }, { "rp", "RANK POINTS" }, { "day", "LAST 24 HOURS" } })
    local BC = { { "Battleground", 8, 118 }, { "When", 134, 112 }, { "Time", 254, 46 }, { "Result", 306, 46 }, { "Honor", 354, 58, "RIGHT" },
        { "RP", 418, 44, "RIGHT" }, { "Marks", 466, 48, "RIGHT" }, { "HK", 520, 36, "RIGHT" }, { "KB", 562, 36, "RIGHT" }, { "Deaths", 602, 54, "RIGHT" } }
    Band(v, -142, BC)
    local brow = {}
    for i, c in ipairs(BC) do brow[i] = { c[2], c[3], c[4] } end
    v.rows = Rows(v, -164, ROWS, ROW_H, brow, BGTip, BGMenu)
    v.none = Text(v, "GameFontDisableSmall", PAD + 8, -172, IW - 16)
    v.none:SetText("No battlegrounds yet. Each one you play shows here, with the Honor, Rank Points and marks it gave you.")
    -- GOLD: the period; in, out, net, gold now; each kind in and out; the latest
    v = f.views.gold
    local pick = K.Button(v, "", 170, 22)
    pick:SetPoint("TOPRIGHT", v, "TOPRIGHT", -PAD, -38)
    if ns.PickButton then
        ns.PickButton(pick, "Gold in and out", J.PERIODS, function() return J.period end, function(p) J.period = p; J.top = 0 end, function() J.Paint() end)
    end
    v.pick = pick
    v.tiles = Tiles(v, { { "in", "IN" }, { "out", "OUT" }, { "net", "NET" }, { "now", "GOLD NOW" } })
    local half = math.floor((IW - 10) / 2)
    v.inSide = Side(v, PAD, -142, half, "MONEY IN", GREEN)
    v.outSide = Side(v, PAD + half + 10, -142, half, "MONEY OUT", RED)
    v.inSide.none:SetText("Nothing in yet.")
    v.outSide.none:SetText("Nothing out yet.")
    v.inn, v.out = v.inSide.rows, v.outSide.rows
    Band(v, -330, { { "Latest", 8, 118 }, { "What", 152, 320 }, { "Amount", 486, 170, "RIGHT" } })
    v.rows = Rows(v, -352, LROWS, LROW_H, { { 8, 118 }, { 132, icon = true }, { 152, 328 }, { 486, 170, "RIGHT" } }, LogTip)
    v.none = Text(v, "GameFontDisableSmall", PAD + 8, -358, IW - 16)
    v.none:SetText("Nothing yet. Every change to your gold shows here, and what caused it.")
    -- TRADES: how many, the gold each way, the last – then each one
    v = f.views.trades
    v.tiles = Tiles(v, { { "count", "TRADES" }, { "got", "GOLD YOU GOT" }, { "gave", "GOLD YOU GAVE" }, { "last", "LAST ONE" } })
    Band(v, -142, { { "When", 8, 118 }, { "With", 134, 200 }, { "Gold", 340, 170, "RIGHT" }, { "Items", 530, 126, "RIGHT" } })
    v.rows = Rows(v, -164, ROWS, ROW_H, { { 8, 118 }, { 134, 200 }, { 340, 170, "RIGHT" }, { 530, 126, "RIGHT" } }, TradeTip)
    v.none = Text(v, "GameFontDisableSmall", PAD + 8, -172, IW - 16)
    v.none:SetText("No trades yet. Each trade shows here, with who it was and what changed hands.")
    f.foot = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 16)
    f.foot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 16)
    f.foot:SetJustifyH("LEFT")
    f:HookScript("OnShow", function() J.Paint() end)   -- (hooked: the look's own OnShow stays)
    f:Hide()
    return f
end

local function Dim(t) return "|cff707070" .. t .. "|r" end
local function PaintRuns(v)
    local me = J.Me()
    local T, now = v.tiles, Now()
    local n, free = J.Hour()
    local col = n >= J.LIMIT and RED or n == J.LIMIT - 1 and { 1, 0.6, 0.2 } or GREEN
    Fit(T.hour.value, n .. " of " .. J.LIMIT, col[1], col[2], col[3])
    T.hour.sub:SetText("on all your characters")
    for i, pip in ipairs(v.pips) do
        if i <= n then pip:SetColorTexture(col[1], col[2], col[3], 0.9) else pip:SetColorTexture(1, 1, 1, 0.12) end
    end
    if n >= J.LIMIT and free then
        Fit(T.next.value, "|cffff6050" .. Date(free, "%H:%M") .. "|r")
        T.next.sub:SetText("in " .. Dur(free - now))
    else
        Fit(T.next.value, "|cff50e070Now|r")
        T.next.sub:SetText((n > 0 and free) and ("one more free at " .. Date(free, "%H:%M")) or "none yet this hour")
    end
    local r = J.run
    if r then
        Fit(T.now.value, tostring(r.n))
        local _, aph = J.PerHour(r)   -- (gold an hour: looted and the items' worth)
        T.now.sub:SetText(Dur(J.Length(r)) .. "  ·  " .. Short(r.g or 0) .. (aph and ("  ·  " .. Golds(aph) .. " an hour") or ""))
    else
        Fit(T.now.value, Dim("Not in one"))
        T.now.sub:SetText(Opt("journalRuns", true) and "go into an instance" or "|cffff9040off – Settings > Journal|r")
    end
    -- the last 24 hours, all your characters (as the hour): how many, the gold looted, the XP
    local day, gold, xp = J.Day24(now)
    Fit(T.day.value, day == 1 and "1 run" or (day .. " runs"))
    T.day.sub:SetText(day == 0 and "on all your characters" or (Golds(gold) .. (xp > 0 and ("  ·  " .. Big(xp) .. " XP") or "")))
    local list = {}
    for i = #((me and me.runs) or {}), 1, -1 do list[#list + 1] = me.runs[i] end
    J.top = math.max(0, math.min(J.top, #list - ROWS))
    for i, row in ipairs(v.rows) do
        local x = list[J.top + i]
        row.data = x
        if x then
            local worth = J.Worth(x)
            row.c[1]:SetText((x.e and "" or "|cff50e070") .. tostring(x.n) .. (x.e and "" or "|r"))
            row.c[2]:SetText(When(x.t))
            row.c[3]:SetText(Dur(J.Length(x)))
            row.c[4]:SetText((x.g or 0) > 0 and Money(x.g) or Dim("–"))
            row.c[5]:SetText(worth > 0 and Money(worth) or Dim("–"))
            row.c[6]:SetText((x.xp or 0) > 0 and Big(x.xp) or Dim("–"))
            row:Show()
        else row:Hide() end
    end
    v.none:SetShown(#list == 0)
    return (#list > ROWS and "Mouse wheel for more, point" or "Point") .. " at a run for its items and who was in it, right-click to take it off"
end
-- a game's length, short: "24m", "1h 05m"
local function Mins(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
    return h > 0 and ("%dh %02dm"):format(h, m) or (m .. "m")
end
local function PaintBGs(v)
    local T, now = v.tiles, Now()
    local list = J.BGs() or {}
    local won, lost, honor, rp, day, dh, dr = 0, 0, 0, 0, 0, 0, 0
    for _, g in ipairs(list) do
        if g.won == true then won = won + 1 elseif g.won == false then lost = lost + 1 end
        honor, rp = honor + (g.honor or 0), rp + (g.rp or 0)
        if (g.t or 0) > now - 86400 then day, dh, dr = day + 1, dh + (g.honor or 0), dr + (g.rp or 0) end
    end
    local n = #list
    Fit(T.games.value, tostring(n))
    T.games.sub:SetText(n == 0 and "none yet" or (won .. " won, " .. lost .. " lost"))
    Fit(T.honor.value, Big(honor))
    T.honor.sub:SetText(n > 0 and ("about " .. Big(honor / n) .. " a game") or "none yet")
    Fit(T.rp.value, Big(rp))
    T.rp.sub:SetText(n > 0 and ("about " .. Big(rp / n) .. " a game") or "none yet")
    Fit(T.day.value, day == 1 and "1 game" or (day .. " games"))
    T.day.sub:SetText(day == 0 and "none yet" or (Big(dh) .. " Honor, " .. Big(dr) .. " RP"))
    local rows = {}
    for i = n, 1, -1 do rows[#rows + 1] = list[i] end
    J.top = math.max(0, math.min(J.top, #rows - ROWS))
    local function Num(x) return x and Big(x) or Dim("–") end
    for i, row in ipairs(v.rows) do
        local g = rows[J.top + i]
        row.data = g
        if g then
            row.c[1]:SetText(tostring(g.bg or "Battleground"))
            row.c[2]:SetText(When(g.t))
            row.c[3]:SetText(Mins(g.secs))
            row.c[4]:SetText(g.won == true and "|cff50e070Won|r" or g.won == false and "|cffff6050Lost|r" or Dim("Left"))
            row.c[5]:SetText((g.honor or 0) > 0 and Big(g.honor) or Dim("–"))
            row.c[6]:SetText((g.rp or 0) > 0 and Big(g.rp) or Dim("–"))
            row.c[7]:SetText((g.marks or 0) > 0 and tostring(g.marks) or Dim("–"))
            row.c[8]:SetText(Num(g.hk))
            row.c[9]:SetText(Num(g.kb))
            row.c[10]:SetText(Num(g.deaths))
            row:Show()
        else row:Hide() end
    end
    v.none:SetShown(n == 0)
    return (#rows > ROWS and "Mouse wheel for more, point" or "Point") .. " at a game for all it gave you and who was in it, right-click to take it off"
end
local function PeriodName() for _, p in ipairs(J.PERIODS) do if p[1] == J.period then return p[2] end end return "" end
local function PaintGold(v)
    local me = J.Me()
    local T = v.tiles
    if v.pick.Paint then v.pick.Paint() end
    local inn, out = J.Totals(J.period)
    local si, topIn = PaintSide(v.inSide, inn, 1)
    local so, topOut = PaintSide(v.outSide, out, -1)
    Fit(T["in"].value, Short(si), GREEN[1], GREEN[2], GREEN[3])
    T["in"].sub:SetText(topIn and topIn ~= "rest" and ("most: " .. J.Brief(topIn, 1)) or PeriodName())
    Fit(T.out.value, Short(so), RED[1], RED[2], RED[3])
    T.out.sub:SetText(topOut and topOut ~= "rest" and ("most: " .. J.Brief(topOut, -1)) or PeriodName())
    Fit(T.net.value, (si - so < 0 and "|cffff6060-|r" or "|cff40ff40+|r") .. Short(si - so))
    T.net.sub:SetText(PeriodName())
    local all = 0
    local d = db()
    for _, o in pairs(type(d and d.journal) == "table" and d.journal or {}) do if type(o) == "table" then all = all + (tonumber(o.money) or 0) end end
    Fit(T.now.value, Short(J.money or (me and me.money) or 0))
    T.now.sub:SetText("all characters: " .. Golds(all))
    local list = {}
    for i = #((me and me.log) or {}), 1, -1 do list[#list + 1] = me.log[i] end
    J.top = math.max(0, math.min(J.top, #list - LROWS))
    for i, row in ipairs(v.rows) do
        local e = list[J.top + i]
        row.data = e
        if e then
            row.c[1]:SetText(When(e.t))
            row.icon:SetTexture(J.Icon(e.k))
            row.c[2]:SetText(J.Label(e.k, e.c) .. (e.x and ("  |cff999999" .. tostring(e.x) .. "|r") or "") .. ((e.n or 1) > 1 and ("  |cff808080×" .. e.n .. "|r") or ""))
            row.c[3]:SetText(Signed(e.c))
            row:Show()
        else row:Hide() end
    end
    v.none:SetShown(#list == 0)
    return Opt("journalGold", true) and "Mouse wheel: more of the latest  ·  point at one: when and with whom"
        or "|cffff9040The gold ledger is off (Settings > Journal).|r"
end
local function PaintTrades(v)
    local me = J.Me()
    local T = v.tiles
    local trades = (me and me.trades) or {}
    local got, gave, who = 0, 0, {}
    for _, t in ipairs(trades) do got = got + (t.gi or 0); gave = gave + (t.go or 0); if t.w then who[t.w] = true end end
    local people = 0
    for _ in pairs(who) do people = people + 1 end
    Fit(T.count.value, tostring(#trades))
    T.count.sub:SetText(people == 1 and "with 1 player" or ("with " .. people .. " players"))
    Fit(T.got.value, got > 0 and Short(got) or "0", GREEN[1], GREEN[2], GREEN[3])
    T.got.sub:SetText("in all your trades")
    Fit(T.gave.value, gave > 0 and Short(gave) or "0", RED[1], RED[2], RED[3])
    T.gave.sub:SetText("in all your trades")
    local last = trades[#trades]
    Fit(T.last.value, last and When(last.t) or Dim("None yet"))
    T.last.sub:SetText(last and ("with " .. tostring(last.w)) or "")
    local list = {}
    for i = #trades, 1, -1 do list[#list + 1] = trades[i] end
    J.top = math.max(0, math.min(J.top, #list - ROWS))
    for i, row in ipairs(v.rows) do
        local t = list[J.top + i]
        row.data = t
        if t then
            local g = {}
            if (t.gi or 0) > 0 then g[#g + 1] = "|cff50e070+|r" .. Money(t.gi) end
            if (t.go or 0) > 0 then g[#g + 1] = "|cffff6050-|r" .. Money(t.go) end
            local it = {}
            if #(t.ii or {}) > 0 then it[#it + 1] = "got " .. #t.ii end
            if #(t.io or {}) > 0 then it[#it + 1] = "gave " .. #t.io end
            row.c[1]:SetText(When(t.t))
            row.c[2]:SetText(tostring(t.w))
            row.c[3]:SetText(#g > 0 and table.concat(g, "  ") or Dim("–"))
            row.c[4]:SetText(#it > 0 and table.concat(it, ", ") or Dim("–"))
            row:Show()
        else row:Hide() end
    end
    v.none:SetShown(#list == 0)
    return "Point at a trade for the items each way"
end
function J.Paint()
    if not (win and win:IsShown()) then return end
    for _, b in ipairs(win.tabs) do
        local on = b.key == J.view
        local c = on and ns.C.text or ns.C.muted
        b.fs:SetTextColor(c[1], c[2], c[3])
        b.line:SetShown(on)
    end
    for k, v in pairs(win.views) do v:SetShown(k == J.view) end
    local v = win.views[J.view]
    local foot = (J.view == "gold" and PaintGold(v)) or (J.view == "trades" and PaintTrades(v)) or (J.view == "bgs" and PaintBGs(v)) or PaintRuns(v)
    win.foot:SetText(foot or "")
    for _, t in pairs(v.tiles or {}) do   -- (a tile's small line a size down where it won't fit: never cut short)
        if ns.Font then
            ns.Font(t.sub, "regular", 11)
            local w = tonumber(t.sub:GetStringWidth())
            if w and w > t.w - 20 then ns.Font(t.sub, "regular", 10) end
        end
    end
end
-- something changed: the window again a moment later (once, however much changed)
function J.Changed()
    if not (win and win:IsShown()) or J.soon then return end
    J.soon = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.3, function() J.soon = nil; ns.Safe("journal", J.Paint) end)
    else J.soon = nil; J.Paint() end
end
function J.Show(view)
    if not win then Build() end
    if view then J.view = view; J.top = 0 end
    win:Show()
    if win.Raise then win:Raise() end
    J.Paint()
end
function J.Toggle(view)
    if win and win:IsShown() and (not view or view == J.view) then win:Hide() return end
    J.Show(view)
end
function J.Window() return win end

-- ---------------------------------------------------------------- the game's events
local OPEN_EV = { MERCHANT_SHOW = "vendor", MAIL_SHOW = "mail", AUCTION_HOUSE_SHOW = "ah", TAXIMAP_OPENED = "flight",
    TRAINER_SHOW = "training", GUILDBANKFRAME_OPENED = "guildbank", BANKFRAME_OPENED = "bank", BARBER_SHOP_OPEN = "barber",
    PET_STABLE_SHOW = "stable", LOOT_OPENED = "loot", QUEST_COMPLETE = "quest" }
local CLOSE_EV = { MERCHANT_CLOSED = "vendor", MAIL_CLOSED = "mail", AUCTION_HOUSE_CLOSED = "ah", TAXIMAP_CLOSED = "flight",
    TRAINER_CLOSED = "training", GUILDBANKFRAME_CLOSED = "guildbank", BANKFRAME_CLOSED = "bank", BARBER_SHOP_CLOSE = "barber",
    PET_STABLE_CLOSED = "stable", LOOT_CLOSED = "loot", QUEST_FINISHED = "quest" }
-- (the game's newer way to say a vendor, the mail … opened)
local INTERACT = { Merchant = "vendor", MailInfo = "mail", Auctioneer = "ah", TaxiNode = "flight", Trainer = "training",
    GuildBanker = "guildbank", Banker = "bank", Barber = "barber", StableMaster = "stable" }
local function Interact(t)
    local E = Enum and Enum.PlayerInteractionType
    if not E then return nil end
    for name, k in pairs(INTERACT) do if E[name] ~= nil and E[name] == t then return k end end
end
-- hooked once the game has loaded: repairs, gold taken from a mail
function J.Hook()
    if J.hooked or not hooksecurefunc then return end
    J.hooked = true
    local function H(name, fn) if type(_G[name]) == "function" then pcall(hooksecurefunc, name, fn) end end
    H("RepairAllItems", function() J.Mark("repair", 3, nil, -1) end)
    H("TakeInboxMoney", function(i) ns.Safe("journal", J.MailTake, i) end)
    H("AutoLootMailItem", function(i) ns.Safe("journal", J.MailTake, i) end)
end
local ev = CreateFrame("Frame")
J.ev = ev
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_MONEY", "CHAT_MSG_LOOT", "CHAT_MSG_MONEY",
    "CHAT_MSG_SYSTEM", "PLAYER_XP_UPDATE", "PLAYER_DEAD", "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED",
    "UPDATE_MOUSEOVER_UNIT", "PLAYER_LOGOUT", "TRADE_SHOW", "TRADE_CLOSED", "TRADE_ACCEPT_UPDATE", "TRADE_MONEY_CHANGED",
    "TRADE_PLAYER_ITEM_CHANGED", "TRADE_TARGET_ITEM_CHANGED", "UI_INFO_MESSAGE", "QUEST_TURNED_IN", "CONFIRM_TALENT_WIPE",
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "GROUP_ROSTER_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
for e in pairs(OPEN_EV) do pcall(ev.RegisterEvent, ev, e) end
for e in pairs(CLOSE_EV) do pcall(ev.RegisterEvent, ev, e) end
function J.OnEvent(e, a1, a2)
    if not db() then return end
    if e == "PLAYER_MONEY" then J.Money()
    elseif OPEN_EV[e] then J.Opened(OPEN_EV[e])
    elseif CLOSE_EV[e] then J.Closed(CLOSE_EV[e]); if e == "LOOT_CLOSED" then J.lootUntil = Clock() + 1 end
    elseif e == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" then local k = Interact(a1) if k then J.Opened(k) end
    elseif e == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then local k = Interact(a1) if k then J.Closed(k) end
    elseif e == "CHAT_MSG_MONEY" then J.lootUntil = Clock() + 2   -- (your share of the loot)
    elseif e == "CHAT_MSG_LOOT" then if Opt("journalRuns", true) then J.Loot(a1) end
    elseif e == "NAME_PLATE_UNIT_ADDED" or e == "PLAYER_TARGET_CHANGED" or e == "UPDATE_MOUSEOVER_UNIT" then
        if J.visit and not J.visit.z then
            local unit = e == "PLAYER_TARGET_CHANGED" and "target" or e == "UPDATE_MOUSEOVER_UNIT" and "mouseover" or a1
            if unit then J.Saw(Plain(Call(UnitGUID, unit))) end
        end
    elseif e == "PLAYER_XP_UPDATE" then J.XP()
    elseif e == "PLAYER_DEAD" then J.Died()
    elseif e == "GROUP_ROSTER_UPDATE" then if J.run then J.Party() end
    elseif e == "CHAT_MSG_SYSTEM" then J.System(a1)
    elseif e == "QUEST_TURNED_IN" then J.Mark("quest", 3)
    elseif e == "CONFIRM_TALENT_WIPE" then J.Mark("talents", 60, nil, -1)
    elseif e == "TRADE_SHOW" then J.TradeShow(); J.TradeRead()
    elseif e == "TRADE_ACCEPT_UPDATE" and Plain(a1) == 1 and Plain(a2) == 1 then J.TradeBoth(a1, a2)
    elseif e == "TRADE_ACCEPT_UPDATE" or e == "TRADE_MONEY_CHANGED" or e == "TRADE_PLAYER_ITEM_CHANGED" or e == "TRADE_TARGET_ITEM_CHANGED" then J.TradeRead()
    elseif e == "TRADE_CLOSED" then J.TradeClosed()
    elseif e == "UI_INFO_MESSAGE" then
        local msg = Plain(a2) or Plain(a1)
        if ERR_TRADE_COMPLETE and msg == ERR_TRADE_COMPLETE then J.TradeDone() end
    elseif e == "PLAYER_LOGOUT" then
        if J.run then J.run.seen = Now() end
        local me = J.Me()
        if me and J.money then me.money = J.money end
    elseif e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED_NEW_AREA" then
        if e == "PLAYER_ENTERING_WORLD" then
            J.Hook()
            J.money = tonumber((Call(GetMoney))) or J.money   -- (what changed behind a loading screen isn't anyone's)
            local me = J.Me()
            if me and J.money then me.money = J.money end
            if not J.xp then J.XPStart() end
        end
        J.Check()
    end
end
ev:SetScript("OnEvent", function(_, e, a1, a2) ns.Safe("journal", J.OnEvent, e, a1, a2) end)

-- ---------------------------------------------------------------- its page in the settings
function ns.BuildJournalSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXJournalOptions", UIParent)
    page:Hide()
    page:SetSize(640, 400)
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Journal")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("Your dungeons, battlegrounds and every copper in and out")
    local y = -50
    local function Switch(key, label, hint)
        local cb, _, h = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            if key == "journalRuns" then ns.Safe("journal", J.Check) end
            if key == "farmBar" and ns.Farm then ns.Safe("farm bar", ns.Farm.Check) end
            J.Paint()
            if ns.PaintNav then ns.PaintNav() end
        end)
        cb.key = key
        y = y - h
        return cb
    end
    page.switches = {
        Switch("journalRuns", "Dungeon journal", "Your dungeon and raid runs with time, gold, loot and XP. Open it with /wx journal"),
        Switch("journalCount", "…dungeons this hour", "As you go in, a chat line with how many of your 5 an hour you've used"),
        Switch("journalSay", "…run summary", "As you leave, a chat line with the time, gold, what the loot is worth and XP"),
        Switch("journalGold", "Gold ledger", "Every change in your gold and what it was for, day by day. Open it with /wx gold"),
        Switch("farmBar", "Farm bar", "What you loot and that an hour, on screen by itself in dungeons. Anywhere else, /wx farm"),
    }
    local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Open the journal", "Or type /wx journal", 90)
    local openB = K.Button(page, "Open", 90, 26, function() J.Show() end)
    openB:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
    page.open = openB
    y = y - rowH - 12
    local a = Acc()
    local note = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    note:SetWidth(580)
    note:SetJustifyH("LEFT")
    note:SetText(a .. "Dungeons:|r Going back into the same copy (a corpse run, a trip to a vendor) carries on the same run. "
        .. "After a reset, or an hour later, it's a new run. The game lets an account into 5 dungeons an hour, so the count "
        .. "covers all your characters.\n"
        .. a .. "Battlegrounds:|r Each game you play, won, lost or left, with the Honor, Rank Points and marks it gave, "
        .. "your rank after it and your kills and deaths from the scoreboard.\n"
        .. a .. "Gold:|r Each change is put down to what was open or had just happened, like a vendor, the mail or loot in "
        .. "a dungeon. If nothing was, it goes under \"Other\".\n"
        .. a .. "/wx journal|r opens your runs, " .. a .. "/wx games|r your battlegrounds, " .. a .. "/wx gold|r the ledger and "
        .. a .. "/wx trades|r your trades.")
    page.contentH = -y + 100
    page:SetScript("OnShow", function()
        for _, cb in ipairs(page.switches) do cb:SetChecked(Opt(cb.key, true) ~= false) end
    end)
    ns.AddTab("journal", page, true)
end
