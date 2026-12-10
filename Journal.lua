-- Journal: your dungeon runs, and every copper in and out.
-- Dungeons: each run of a dungeon or raid – when, how long, the gold and the items you looted (and what they fetch at a
-- vendor), your XP, your deaths. One run a copy of it: back in the same one (a corpse run, out to a vendor) goes on with
-- it; another copy (it was reset – the mobs in it say so), or an hour later, is a new run. How many of the 5 an hour
-- the game lets you into you've been in (all your characters), and when the next one is free.
-- Gold: each change of your money, put down to what was open or just happened – a vendor, repairs, the mail, the
-- auction house, a trade, a quest, a flight, a trainer … – loot in a dungeon, "other" when nothing was. By day, so today,
-- 7 and 30 days add up; the latest list; each trade with who, the gold and the items each way.
-- One per character (WatchXDB.journal["Name-Realm"]) – kept through Start over and out of the profiles.
local _, ns = ...
local J = {}
ns.Journal = J

local function db() return ns.db end
local function Opt(k, def) local d = db() if not d or d[k] == nil then return def end return d[k] end
local function Plain(v)
    if issecretvalue and v ~= nil and issecretvalue(v) then return nil end
    return v
end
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
function J.SellPrice(id)
    if not id then return nil end
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not f then return nil end
    local r = { pcall(f, id) }
    if not r[1] then return nil end
    return tonumber(Plain(r[12]))   -- (its 11th: the vendor's price for one)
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
local function Snap(r) return { g = r.g or 0, xp = r.xp or 0, dead = r.dead or 0, items = #(r.items or {}), e = r.e, out = r.out or 0 } end
local function Counted(r)
    if not Opt("journalCount", true) then return end
    local n, free = J.Hour()
    local line = ("|cffffd100%s|r – %s %d of %d this hour"):format(r.n, r.kind == "raid" and "instance" or "dungeon", n, J.LIMIT)
    if n >= J.LIMIT and free then
        line = line .. "  |cffff4040– the last one: the next at " .. Date(free, "%H:%M") .. "|r"
    elseif n == J.LIMIT - 1 then
        line = line .. "  |cffff9040– one more this hour|r"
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
    local parts = { "|cffffd100" .. tostring(r.n) .. "|r: " .. Dur(J.Length(r)) }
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
    return table.concat(parts, "  ·  ")
end
-- how long a run took: in it, not the time out of it
function J.Length(r) return math.max(0, (r.e or Now()) - (r.t or 0) - (r.out or 0)) end
local function Leave(now)
    local r = J.run
    J.run, J.visit = nil, nil
    if not r then return end
    r.e = now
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
function J.Died() if J.run then J.run.dead = (J.run.dead or 0) + 1; J.Changed() end end
-- "You receive loot: [Item]x2.": in a run, its items
local function Pat(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
    p = p:gsub("%%%%%d%%%$s", "(.+)"):gsub("%%%%s", "(.+)"):gsub("%%%%%d%%%$d", "(%%d+)"):gsub("%%%%d", "(%%d+)")
    return "^" .. p
end
function J.Loot(msg)
    local r = J.run
    msg = Plain(msg)
    if not r or type(msg) ~= "string" then return end
    if not J.lootPats then
        J.lootPats = {}
        for _, n in ipairs({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF" }) do
            local p = Pat(_G[n])
            if p then J.lootPats[#J.lootPats + 1] = p end
        end
    end
    for _, p in ipairs(J.lootPats) do
        local link, n = msg:match(p)
        if link then
            local id = tonumber(link:match("item:(%d+)"))
            if not id then return end
            r.items[#r.items + 1] = { id = id, n = tonumber(n) or 1, name = link:match("%[(.-)%]"), q = J.Quality(id), v = J.SellPrice(id) }
            r.seen = Now()
            J.Changed()
            return
        end
    end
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
    if not t then return end
    t.gi = tonumber((Call(GetTargetTradeMoney))) or t.gi
    t.go = tonumber((Call(GetPlayerTradeMoney))) or t.go
    t.ii = TradeItems(GetTradeTargetItemInfo, GetTradeTargetItemLink)
    t.io = TradeItems(GetTradePlayerItemInfo, GetTradePlayerItemLink)
end
function J.TradeDone()
    local t = J.trade
    J.trade = nil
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
    J.trade = nil
end
-- the mail: gold from a sale at the auction house, or from someone
function J.MailTake(i)
    local _, _, sender, subject = Call(GetInboxHeaderInfo, i)
    local ah = (type(sender) == "string" and sender:find("Auction")) or (type(subject) == "string" and subject:find("^Auction"))
    J.Mark(ah and "ah" or "mail", 3, (not ah and type(sender) == "string") and sender or nil, 1)
end

-- ---------------------------------------------------------------- the window: Dungeons · Gold · Trades
local W, H, ROWS, ROW_H = 580, 486, 15, 18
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
local function ItemLine(it)
    return J.QualityHex(it.q or J.Quality(it.id)) .. tostring(it.name or ("item " .. tostring(it.id))) .. "|r" .. ((it.n or 1) > 1 and (" ×" .. it.n) or "")
end
local function Text(parent, font, x, y, w, justify)
    local t = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    t:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if w then t:SetWidth(w) end
    t:SetJustifyH(justify or "LEFT")
    t:SetWordWrap(false)
    return t
end
-- rows of columns: { x, width, justify } each – a row's .c[i]; its .data, hovered and right-clicked
local function Rows(parent, y, cols, onEnter, onMenu, n)
    local rows = {}
    for i = 1, n or ROWS do
        local r = CreateFrame("Button", nil, parent)
        r:SetHeight(ROW_H - 1)
        r:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, y - (i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, y - (i - 1) * ROW_H)
        r:RegisterForClicks("AnyUp")
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.035 or 0.06)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.12)
        r.c = {}
        for j, c in ipairs(cols) do r.c[j] = Text(r, "GameFontHighlightSmall", c[1], -3, c[2], c[3]) end
        if onEnter then r:SetScript("OnEnter", onEnter); r:SetScript("OnLeave", GameTooltip_Hide) end
        if onMenu then r:SetScript("OnClick", function(self, button) if button == "RightButton" and self.data then onMenu(self) end end) end
        r:EnableMouseWheel(true)
        r:SetScript("OnMouseWheel", function(_, d) J.top = math.max(0, J.top - d * 3); J.Paint() end)
        r:Hide()
        rows[i] = r
    end
    return rows
end
local function Head(parent, text, x, y)
    local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    h:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    local E = ns.Kit and ns.Kit.EDGE or { 1, 0.82, 0 }
    h:SetTextColor(E[1], E[2], E[3])
    h:SetText(text)
    return h
end
local function Cols(parent, y, list)
    for _, c in ipairs(list) do
        local t = Text(parent, "GameFontDisableSmall", 12 + c[2], y, c[3], c[4])
        t:SetText(c[1])
    end
end

local function RunTip(self)
    local r = self.data
    if not r then return end
    local worth = J.Worth(r)
    local lines = { When(r.t) .. (r.lv and ("  ·  level " .. r.lv) or "") .. (r.e and "" or "  ·  |cff40ff40now|r"),
        "Time in it: " .. Dur(J.Length(r)) .. ((r.out or 0) > 60 and ("  |cff999999(" .. Dur(r.out) .. " out of it)|r") or "") }
    lines[#lines + 1] = "Gold looted: " .. Money(r.g or 0)
    lines[#lines + 1] = "Items: worth " .. Money(worth) .. " at a vendor"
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
    -- the tabs
    f.tabs = {}
    local tx = 18
    for _, t in ipairs({ { "runs", "DUNGEONS" }, { "gold", "GOLD" }, { "trades", "TRADES" } }) do
        local b = CreateFrame("Button", nil, f)
        b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        b.fs:SetPoint("LEFT")
        b.fs:SetText(t[2])
        local w = (b.fs:GetStringWidth() or 80) + 4
        b:SetSize(w, 18)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", tx, -40)
        tx = tx + w + 22
        b.key = t[1]
        b:SetScript("OnClick", function(self) J.view = self.key; J.top = 0; J.Paint() end)
        f.tabs[#f.tabs + 1] = b
    end
    f.views = {}
    for _, k in ipairs({ "runs", "gold", "trades" }) do
        local v = CreateFrame("Frame", nil, f)
        v:SetAllPoints(f)
        v:Hide()
        f.views[k] = v
    end
    -- DUNGEONS: this hour, now, the runs
    local v = f.views.runs
    v.hour = Text(v, "GameFontHighlight", 18, -66, W - 36)
    v.now = Text(v, "GameFontHighlightSmall", 18, -86, W - 36)
    Cols(v, -106, { { "Dungeon", 6, 170 }, { "When", 180, 110 }, { "Time", 292, 64 }, { "Gold looted", 358, 80, "RIGHT" },
        { "Items' worth", 440, 72, "RIGHT" }, { "XP", 494, 56, "RIGHT" } })
    v.rows = Rows(v, -120, { { 6, 170 }, { 180, 110 }, { 292, 64 }, { 344, 94, "RIGHT" }, { 440, 72, "RIGHT" }, { 494, 56, "RIGHT" } }, RunTip, RunMenu)
    v.none = Text(v, "GameFontDisableSmall", 24, -124, W - 48)
    v.none:SetWordWrap(true)
    v.none:SetText("No run yet – go into a dungeon: each run shows here, with its time, the gold and items you looted and your XP.")
    -- GOLD: a period's in and out, gold now, the latest
    v = f.views.gold
    local pick = K.Button(v, "", 170, 22)
    pick:SetPoint("TOPLEFT", v, "TOPLEFT", 18, -64)
    if ns.PickButton then
        ns.PickButton(pick, "Gold in and out", J.PERIODS, function() return J.period end, function(p) J.period = p; J.top = 0 end, function() J.Paint() end)
    end
    v.pick = pick
    v.have = Text(v, "GameFontHighlightSmall", 200, -69, W - 218, "RIGHT")
    Head(v, "IN", 18, -98)
    Head(v, "OUT", 300, -98)
    v.inn, v.out = {}, {}
    for i = 1, 9 do
        v.inn[i] = { Text(v, "GameFontHighlightSmall", 18, -116 - (i - 1) * 15, 170), Text(v, "GameFontHighlightSmall", 188, -116 - (i - 1) * 15, 92, "RIGHT") }
        v.out[i] = { Text(v, "GameFontHighlightSmall", 300, -116 - (i - 1) * 15, 170), Text(v, "GameFontHighlightSmall", 470, -116 - (i - 1) * 15, 92, "RIGHT") }
    end
    v.sumIn = Text(v, "GameFontNormal", 18, -254, 262)
    v.sumOut = Text(v, "GameFontNormal", 300, -254, 262)
    v.net = Text(v, "GameFontHighlight", 18, -274, W - 36)
    Head(v, "LATEST", 18, -302)
    v.rows = Rows(v, -320, { { 6, 110 }, { 118, 100, "RIGHT" }, { 230, 310 } }, LogTip, nil, 8)
    v.none = Text(v, "GameFontDisableSmall", 24, -324, W - 48)
    v.none:SetText("Nothing yet – each change of your gold shows here, and what it was.")
    -- TRADES: each one, who, the gold and the items
    v = f.views.trades
    Cols(v, -66, { { "When", 6, 110 }, { "With", 118, 150 }, { "Gold", 270, 120, "RIGHT" }, { "Items", 400, 150 } })
    v.rows = Rows(v, -80, { { 6, 110 }, { 118, 150 }, { 270, 120, "RIGHT" }, { 400, 150 } }, TradeTip)
    v.none = Text(v, "GameFontDisableSmall", 24, -84, W - 48)
    v.none:SetText("No trade yet – each one shows here: who, the gold and the items each way.")
    f.foot = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.foot:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
    f.foot:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 16)
    f.foot:SetJustifyH("LEFT")
    f:SetScript("OnShow", function() J.Paint() end)
    f:Hide()
    return f
end

local function PaintRuns(v)
    local me = J.Me()
    local n, free = J.Hour()
    local col = n >= J.LIMIT and "|cffff4040" or n == J.LIMIT - 1 and "|cffff9040" or "|cff40ff40"
    v.hour:SetText("This hour: " .. col .. n .. " of " .. J.LIMIT .. "|r dungeons"
        .. ((n > 0 and free) and ("  ·  " .. (n >= J.LIMIT and "the next one at " or "the oldest counts until ") .. Date(free, "%H:%M")) or "  ·  go ahead")
        .. "  |cff999999(all your characters)|r")
    local r = J.run
    v.now:SetText(r and ("|cff40ff40Now:|r " .. tostring(r.n) .. " – " .. Dur(J.Length(r)) .. ", " .. Money(r.g or 0) .. " looted, "
        .. #(r.items or {}) .. " items") or (Opt("journalRuns", true) and "" or "|cffff9040The dungeon journal is off (Settings > Journal).|r"))
    local list = {}
    for i = #((me and me.runs) or {}), 1, -1 do list[#list + 1] = me.runs[i] end
    J.top = math.max(0, math.min(J.top, #list - ROWS))
    for i, row in ipairs(v.rows) do
        local x = list[J.top + i]
        row.data = x
        if x then
            local worth = J.Worth(x)
            row.c[1]:SetText((x.e and "" or "|cff40ff40") .. tostring(x.n) .. (x.e and "" or "|r"))
            row.c[2]:SetText(When(x.t))
            row.c[3]:SetText(Dur(J.Length(x)))
            row.c[4]:SetText((x.g or 0) > 0 and Money(x.g) or "|cff666666–|r")
            row.c[5]:SetText(worth > 0 and Money(worth) or "|cff666666–|r")
            row.c[6]:SetText((x.xp or 0) > 0 and Big(x.xp) or "|cff666666–|r")
            row:Show()
        else row:Hide() end
    end
    v.none:SetShown(#list == 0)
    return #list > ROWS and "Mouse wheel: more  ·  point at a run: its items  ·  right-click: take it off" or "Point at a run: its items  ·  right-click: take it off"
end
local function PaintGold(v)
    local me = J.Me()
    if v.pick.Paint then v.pick.Paint() end
    local all = 0
    local d = db()
    for _, o in pairs(type(d and d.journal) == "table" and d.journal or {}) do if type(o) == "table" then all = all + (tonumber(o.money) or 0) end end
    v.have:SetText("Gold now: " .. Money(J.money or (me and me.money) or 0) .. "  ·  all your characters: " .. Money(all))
    local inn, out = J.Totals(J.period)
    local si, so = 0, 0
    for side, rows in pairs({ [1] = v.inn, [2] = v.out }) do
        local l = Sorted(side == 1 and inn or out)
        for i, pair in ipairs(rows) do
            local e = l[i]
            if e then
                pair[1]:SetText(J.Label(e[1], side == 1 and 1 or -1))
                pair[2]:SetText(Money(e[2]))
            else pair[1]:SetText(""); pair[2]:SetText("") end
        end
        for _, e in ipairs(l) do if side == 1 then si = si + e[2] else so = so + e[2] end end
    end
    v.sumIn:SetText("In: " .. Money(si))
    v.sumOut:SetText("Out: " .. Money(so))
    v.net:SetText("Net: " .. Signed(si - so))
    local list = {}
    for i = #((me and me.log) or {}), 1, -1 do list[#list + 1] = me.log[i] end
    J.top = math.max(0, math.min(J.top, #list - #v.rows))
    for i, row in ipairs(v.rows) do
        local e = list[J.top + i]
        row.data = e
        if e then
            row.c[1]:SetText(When(e.t))
            row.c[2]:SetText(Signed(e.c))
            row.c[3]:SetText(J.Label(e.k, e.c) .. (e.x and ("  |cff999999" .. tostring(e.x) .. "|r") or "") .. ((e.n or 1) > 1 and ("  |cff999999×" .. e.n .. "|r") or ""))
            row:Show()
        else row:Hide() end
    end
    v.none:SetShown(#list == 0)
    return Opt("journalGold", true) and "Mouse wheel: more of the latest" or "|cffff9040The gold ledger is off (Settings > Journal).|r"
end
local function PaintTrades(v)
    local me = J.Me()
    local list = {}
    for i = #((me and me.trades) or {}), 1, -1 do list[#list + 1] = me.trades[i] end
    J.top = math.max(0, math.min(J.top, #list - ROWS))
    for i, row in ipairs(v.rows) do
        local t = list[J.top + i]
        row.data = t
        if t then
            local g = {}
            if (t.gi or 0) > 0 then g[#g + 1] = "|cff40ff40+|r" .. Money(t.gi) end
            if (t.go or 0) > 0 then g[#g + 1] = "|cffff6060-|r" .. Money(t.go) end
            local it = {}
            if #(t.ii or {}) > 0 then it[#it + 1] = "got " .. #t.ii end
            if #(t.io or {}) > 0 then it[#it + 1] = "gave " .. #t.io end
            row.c[1]:SetText(When(t.t))
            row.c[2]:SetText(tostring(t.w))
            row.c[3]:SetText(#g > 0 and table.concat(g, " ") or "|cff666666–|r")
            row.c[4]:SetText(#it > 0 and table.concat(it, " · ") or "|cff666666–|r")
            row:Show()
        else row:Hide() end
    end
    v.none:SetShown(#list == 0)
    return "Point at a trade: the items each way"
end
function J.Paint()
    if not (win and win:IsShown()) then return end
    for _, b in ipairs(win.tabs) do
        local on = b.key == J.view
        if on then b.fs:SetTextColor(1, 0.82, 0) else b.fs:SetTextColor(0.6, 0.6, 0.6) end
    end
    for k, v in pairs(win.views) do v:SetShown(k == J.view) end
    local v = win.views[J.view]
    local foot = (J.view == "gold" and PaintGold(v)) or (J.view == "trades" and PaintTrades(v)) or PaintRuns(v)
    win.foot:SetText(foot or "")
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
    "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" }) do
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
    elseif e == "CHAT_MSG_SYSTEM" then J.System(a1)
    elseif e == "QUEST_TURNED_IN" then J.Mark("quest", 3)
    elseif e == "CONFIRM_TALENT_WIPE" then J.Mark("talents", 60, nil, -1)
    elseif e == "TRADE_SHOW" then J.TradeShow(); J.TradeRead()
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
    sub:SetText("your dungeon runs, and every copper in and out")
    local y = -50
    local function Switch(key, label, hint)
        local cb, _, h = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            if key == "journalRuns" then ns.Safe("journal", J.Check) end
            J.Paint()
            if ns.PaintNav then ns.PaintNav() end
        end)
        cb.key = key
        y = y - h
        return cb
    end
    page.switches = {
        Switch("journalRuns", "Dungeon journal", "each dungeon or raid run: its time, the gold and items you looted, your XP – and how many this hour of the 5 the game lets you into  ·  /wx journal"),
        Switch("journalCount", "…how many this hour, as you go in", "a line in the chat: \"Deadmines – dungeon 2 of 5 this hour\" – at the 5th, when the next one's free"),
        Switch("journalSay", "…what a run brought, as you leave", "a line in the chat: its time, the gold you looted, what the items fetch, your XP"),
        Switch("journalGold", "Gold ledger", "every change of your gold and what it was – vendors, repairs, trades, the mail, the auction house, quests, flights … – by day; each trade with who and the items  ·  /wx gold"),
    }
    y = y - 8
    local openB = K.Button(page, "Open the journal", 160, 24, function() J.Show() end)
    openB:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    page.open = openB
    y = y - 40
    local note = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    note:SetWidth(580)
    note:SetJustifyH("LEFT")
    note:SetText("|cffffd100Dungeons:|r one run for each copy of a dungeon – back in the same one (a corpse run, out to a vendor) goes on with it; "
        .. "reset, or an hour later, it's a new run. The game lets an account into 5 an hour: the count is all your characters'.\n"
        .. "|cffffd100Gold:|r what was open or just happened says what each change was – loot in a dungeon, \"Other\" when nothing was. "
        .. "|cffffd100/wx journal|r · |cffffd100/wx gold|r · |cffffd100/wx trades|r")
    page.contentH = -y + 70
    page:SetScript("OnShow", function()
        for _, cb in ipairs(page.switches) do cb:SetChecked(Opt(cb.key, true) ~= false) end
    end)
    ns.AddTab("journal", page, true)
end
