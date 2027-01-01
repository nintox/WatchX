-- WatchX – the PvP planner (/wx plan): what the Honor gear for your class costs, what you have, what's still missing,
-- and how many battlegrounds that is.
--
-- Read from the game: your Honor (currency 1792) and its cap, the battleground marks in your bags and bank, your rank
-- and Rank Points (WoW Forever keeps the rank as a renown track, faction 2800), your level and the gear you own.
-- Learned: after each battleground, the Honor, Rank Points and marks it gave, whether you won and how long it took –
-- the averages of your last 20 say how many more you need.
-- Told once: the season's week (it moves on by itself at the weekly reset). The weekly cap for each week and the Rank
-- Points each rank above yours takes are the guides' numbers (datamined), not the game's.
-- The gear (item IDs, prices): Data/PvPGear.lua.
local _, ns = ...

local GEAR = ns.PVP_GEAR or { marks = {}, slotCost = {}, seals = {}, sets = {}, ranks = {}, weapons = {} }
local HONOR_ID, HONOR_CAP, RANK_FACTION = 1792, 25000, 2800
local MARK_ORDER = { "WSG", "AB", "AV", "DI" }
local MARK_NAME = { WSG = "Warsong Gulch", AB = "Arathi Basin", AV = "Alterac Valley", DI = "Darkspear Islands" }
local MARK_HEX = { WSG = "7bd66a", AB = "f0c04a", AV = "8fc8ff", DI = "ee8fd0" }
local SLOT_NAME = { [1] = "Head", [3] = "Shoulders", [5] = "Chest", [6] = "Waist", [7] = "Legs", [8] = "Feet", [9] = "Wrist",
    [10] = "Hands" }
local SLOT_ORDER = { 1, 3, 5, 9, 10, 6, 7, 8 }
-- Rank Points it takes to reach each rank, from none (the guides'; the step to your next rank is the game's own)
local RP_TOTAL = { [0] = 0, 750, 1650, 2700, 3900, 5250, 6750, 8400, 10200, 12150, 14250, 16500, 18900, 21750, 24750 }
-- the highest rank each week of the season lets you reach (the guides'; datamined)
local WEEK_CAP = { 3, 5, 6, 7, 8, 9, 11, 12, 13, 14 }
local WEEK = 7 * 24 * 3600
local RANK_NAMES = {
    Alliance = { "Private", "Corporal", "Sergeant", "Master Sergeant", "Sergeant Major", "Knight", "Knight-Lieutenant",
        "Knight-Captain", "Knight-Champion", "Lieutenant Commander", "Commander", "Marshal", "Field Marshal", "Grand Marshal" },
    Horde = { "Scout", "Grunt", "Sergeant", "Senior Sergeant", "First Sergeant", "Stone Guard", "Blood Guard", "Legionnaire",
        "Centurion", "Champion", "Lieutenant General", "General", "Warlord", "High Warlord" },
}
local QUARTERMASTER = { Alliance = { "Captain Dirgehammer", "Champions' Hall in Stormwind" },
    Horde = { "Lady Palanseer", "Hall of Legends in Orgrimmar" } }
-- the weapon kinds each class can learn (the game's weapon subclasses), and who takes a shield or an off-hand book
local WEAPON_SKILL = {
    WARRIOR = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 13, 15, 16, 18, shield = true },
    PALADIN = { 0, 1, 4, 5, 6, 7, 8, shield = true, held = true },
    HUNTER = { 0, 1, 2, 3, 6, 7, 8, 10, 13, 15, 16, 18 },
    ROGUE = { 2, 3, 4, 7, 13, 15, 16, 18 },
    PRIEST = { 4, 10, 15, 19, held = true },
    SHAMAN = { 0, 1, 4, 5, 10, 13, 15, shield = true, held = true },
    MAGE = { 7, 10, 15, 19, held = true },
    WARLOCK = { 7, 10, 15, 19, held = true },
    DRUID = { 4, 5, 10, 13, 15, held = true },
}
local QHEX = { [2] = "1eff00", [3] = "0070dd", [4] = "a335ee", [5] = "ff8000" }
local TONE = { ready = "40ff40", short = "ff9a40", locked = "9d9d9d", owned = "9d9d9d" }

local P = {}
ns.Plan = P
P.RP_TOTAL, P.WEEK_CAP, P.MARK_ORDER, P.MARK_NAME = RP_TOTAL, WEEK_CAP, MARK_ORDER, MARK_NAME

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Pack(ok, ...) if ok then return ... end end
-- a game call that may be missing or fail: its answers, or nothing
local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    return Pack(pcall(fn, ...))
end
-- 14820 -> "14,820"
local function Num(n)
    n = math.floor((tonumber(n) or 0) + 0.5)
    local s = tostring(math.abs(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    s = s:gsub("^,", "")
    return (n < 0 and "-" or "") .. s
end
P.Num = Num

-- ---------------------------------------------------------------- what's kept (per character)
-- WatchXDB.pvpPlan[character] = { pick = { [item] = true/false }, owned = { [item] = true }, games = { … }, set = n,
-- cur = the battleground you're in }. The season's week is the same for all: WatchXDB.pvpSeason.
local function Store()
    local d = db()
    if not d then return { pick = {}, owned = {}, games = {} } end
    if type(d.pvpPlan) ~= "table" then d.pvpPlan = {} end
    local key = ns.CharKey and ns.CharKey() or "?"
    local s = d.pvpPlan[key]
    if type(s) ~= "table" then s = {}; d.pvpPlan[key] = s end
    if type(s.pick) ~= "table" then s.pick = {} end
    if type(s.owned) ~= "table" then s.owned = {} end
    if type(s.games) ~= "table" then s.games = {} end
    return s
end
P.Store = Store

-- ---------------------------------------------------------------- what the game says
function P.Honor()
    local info = C_CurrencyInfo and Call(C_CurrencyInfo.GetCurrencyInfo, HONOR_ID)
    if type(info) ~= "table" then return nil end
    local q, cap = tonumber(Plain(info.quantity)), tonumber(Plain(info.maxQuantity))
    return q or 0, (cap and cap > 0) and cap or HONOR_CAP, Plain(info.iconFileID)
end

-- your rank (0–14), the Rank Points into it, and how many that rank takes
function P.Rank()
    local MF = C_MajorFactions
    if not MF then return nil end
    local info = Call(MF.GetMajorFactionProgressionInfo, RANK_FACTION)
    if type(info) ~= "table" then info = Call(MF.GetMajorFactionData, RANK_FACTION) end
    if type(info) ~= "table" then return nil end
    local level = tonumber(Plain(info.renownLevel))
    if not level then return nil end
    return math.max(0, math.min(14, level)), tonumber(Plain(info.renownReputationEarned)) or 0,
        tonumber(Plain(info.renownLevelThreshold)) or 0
end

local function Count(id)   -- in your bags and bank
    return tonumber(Plain(Call((C_Item and C_Item.GetItemCount) or GetItemCount, id, true))) or 0
end
local function Equipped(id)
    return Plain(Call((C_Item and C_Item.IsEquippedItem) or IsEquippedItem, id)) == true
end
-- yours? (once seen it's remembered: the bank is only read while it's open)
function P.Has(id, st)
    if not id then return false end
    st = st or Store()
    if st.owned[id] then return true end
    if Count(id) > 0 or Equipped(id) then st.owned[id] = true return true end
    return false
end

function P.Marks()
    local m = {}
    for _, k in ipairs(MARK_ORDER) do m[k] = GEAR.marks[k] and Count(GEAR.marks[k]) or 0 end
    return m
end

local function SideClass()
    local side = Plain(Call(UnitFactionGroup, "player"))
    local className, class = Call(UnitClass, "player")
    if side ~= "Alliance" and side ~= "Horde" then side = nil end
    return side, Plain(class), Plain(className)
end

local function ItemName(id)
    local n = Plain(Call(C_Item and C_Item.GetItemNameByID, id))
    if type(n) ~= "string" or n == "" then n = Plain(Call(GetItemInfo, id)) end
    if type(n) == "string" and n ~= "" then return n end
    Call(C_Item and C_Item.RequestLoadItemDataByID, id)   -- (GET_ITEM_INFO_RECEIVED brings it)
    return nil
end
local function ItemQuality(id, fallback)
    local q = tonumber(Plain(Call(C_Item and C_Item.GetItemQualityByID, id)))
    if not q then local _, _, qq = Call(GetItemInfo, id); q = tonumber(Plain(qq)) end
    return q or fallback
end
local function ItemLink(id)
    local _, link = Call(GetItemInfo, id)
    link = Plain(link)
    if type(link) == "string" and link ~= "" then return link end
    return nil
end

-- the season's week: set once, then on by one at each weekly reset; a new season starts at week 1
local function NextReset()
    local s = C_DateAndTime and tonumber(Plain(Call(C_DateAndTime.GetSecondsUntilWeeklyReset)))
    if not s then return nil end
    return time() + math.floor(s + 0.5)
end
-- "1 d 14 h", "5 h 20 min", "12 min": how long to the weekly reset – or to one further on (weeks: how many after it)
function P.ResetIn(weeks)
    local s = C_DateAndTime and tonumber(Plain(Call(C_DateAndTime.GetSecondsUntilWeeklyReset)))
    if not s then return nil end
    s = math.max(0, math.floor(s)) + (weeks or 0) * WEEK
    local d, h, m = math.floor(s / 86400), math.floor(s % 86400 / 3600), math.floor(s % 3600 / 60)
    if d > 0 then return d .. " d " .. h .. " h" end
    if h > 0 then return h .. " h " .. m .. " min" end
    return m .. " min"
end
local function Season()
    local s = tonumber(Plain(Call(GetCurrentArenaSeason)))
    return (s and s > 0) and s or nil
end
function P.Week()
    local d = db()
    local w = d and d.pvpSeason
    if type(w) ~= "table" or not tonumber(w.week) then return nil end
    local season, nr = Season(), NextReset()
    if season and w.season and season ~= w.season then
        d.pvpSeason = { week = 1, reset = nr, season = season }
        return 1
    end
    local n = tonumber(w.week)
    if nr and tonumber(w.reset) then n = n + math.max(0, math.floor((nr - w.reset) / WEEK + 0.5)) end
    return math.max(1, n)
end
function P.SetWeek(n)
    local d = db()
    if not d then return end
    n = math.max(1, math.min(20, math.floor(tonumber(n) or 1)))
    d.pvpSeason = { week = n, reset = NextReset(), season = Season() }
end
local function CapRank(week) if not week then return nil end return WEEK_CAP[math.min(week, #WEEK_CAP)] end
-- the first week (from this one) whose cap reaches the rank
local function WeekFor(rank, week)
    if not week then return nil end
    for w = week, #WEEK_CAP do if WEEK_CAP[w] >= rank then return w end end
    return math.max(week, #WEEK_CAP)
end
P.CapRank, P.WeekFor = CapRank, WeekFor

function P.RankName(rank, side)
    if not rank or rank <= 0 then return "No rank yet" end
    local base = Enum and Enum.PvPRanks and tonumber(Enum.PvPRanks.Rank_1)
    if base and GetText then
        local sex = Plain(Call(UnitSex, "player")) or 2
        local key = "PVP_RANK_" .. (base + rank - 1) .. "_" .. (side == "Alliance" and 1 or 0)
        local t = Plain(Call(GetText, key, sex))
        if type(t) == "string" and t ~= "" and t ~= key then return t end
    end
    local list = RANK_NAMES[side or ""] or RANK_NAMES.Alliance
    return list[rank] or ("Rank " .. rank)
end

-- the last 20 battlegrounds: Honor and Rank Points a game, how often won, how long
function P.Averages(st)
    st = st or Store()
    local g = st.games
    local n, honor, rp, wins, secs, timed = 0, 0, 0, 0, 0, 0
    local wr, lr, ln = 0, 0, 0   -- (the Rank Points a win and a loss gave)
    for i = #g, math.max(1, #g - 19), -1 do
        local e = g[i]
        if type(e) == "table" then
            n = n + 1
            honor, rp = honor + (tonumber(e.honor) or 0), rp + (tonumber(e.rp) or 0)
            if e.won then wins = wins + 1; wr = wr + (tonumber(e.rp) or 0)
            else ln = ln + 1; lr = lr + (tonumber(e.rp) or 0) end
            local s = tonumber(e.secs)
            if s and s >= 180 and s <= 5400 then secs, timed = secs + s, timed + 1 end
        end
    end
    if n == 0 then return { n = 0, win = 0.5 } end
    return { n = n, honor = honor / n, rp = rp / n, win = wins / n, minutes = timed > 0 and secs / timed / 60 or nil,
        rpWin = wins > 0 and wr / wins or nil, rpLoss = ln > 0 and lr / ln or nil }
end

-- Rank Points between two readings { rank, earned, need } (ranked up between them: the rest of the old rank, the
-- ranks between, and into the new one)
local function RPDelta(a, b)
    if not (a and b and a.rank and b.rank) then return 0 end
    if b.rank == a.rank then return (b.earned or 0) - (a.earned or 0) end
    if b.rank < a.rank then return 0 end
    local d = math.max(0, (tonumber(a.need) or 0) - (a.earned or 0)) + (b.earned or 0)
    for r = a.rank + 1, b.rank - 1 do d = d + ((RP_TOTAL[r + 1] or 0) - (RP_TOTAL[r] or 0)) end
    return d
end
P.RPDelta = RPDelta

-- What came outside battlegrounds this week (quests, the weekly Field of Honor, kills): { honor, rp, quests = {
-- { id, title, honor, rp } } }. The week is named by its reset; the last 4 are kept.
local function WeekKey()
    local nr = NextReset()
    if nr then return "r" .. math.floor(nr / 3600 + 0.5) end
    return "w" .. tostring(P.Week() or 0)
end
local function WeekLog(st, make)
    if type(st.weeks) ~= "table" then st.weeks = {} end
    local k = WeekKey()
    local w = st.weeks[k]
    if not w and make then
        w = { honor = 0, rp = 0, quests = {}, t = time() }
        st.weeks[k] = w
        local keys = {}
        for key, v in pairs(st.weeks) do keys[#keys + 1] = { key, tonumber(type(v) == "table" and v.t) or 0 } end
        table.sort(keys, function(x, y) return x[2] > y[2] end)
        for i = 5, #keys do st.weeks[keys[i][1]] = nil end
    end
    return w
end
P.WeekLog = WeekLog

-- Field of Honor, the weekly PvP quests (Wizzik Dustfizz in Gadgetzan, level 60): one step opens each season week,
-- each its own quest, and a missed one stays open (done in order). What each asks is from Wowhead (weeks 1-6); the
-- later IDs are from a guide. Done: told by the game, or seen handed in (st.foh) in case the game doesn't say.
local FOH = {
    { 96912, "Win 10 duels" },
    { 96913, "Finish 3 Warsong Gulch battles" },
    { 96914, "Kill 25 enemy players in Warsong Gulch" },
    { 96915, "Finish 3 Arathi Basin battles" },
    { 96916, "Kill 25 enemy players in Arathi Basin" },
    { 96917, "Finish 3 Darkspear Islands battles" },
    { 96918 }, { 96919 }, { 96920 }, { 96921 },
}
local FOH_STEP = {}
for i, q in ipairs(FOH) do FOH_STEP[q[1]] = i end
P.FOH = FOH
local function FohDone(st, id)
    if type(st.foh) == "table" and st.foh[id] then return true end
    return Plain(Call(C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted, id)) == true
end
-- { step = the next one to do (nil: none open), left = how many open and not done (nil: the season's week not set),
--   task = what it asks (nil: not known) }
function P.Foh(st, week)
    week = tonumber(week)
    local open = week and math.min(#FOH, week) or #FOH
    local r = { left = week and 0 or nil }
    for i = 1, open do
        if not FohDone(st, FOH[i][1]) then
            if r.left then r.left = r.left + 1 end
            r.step = r.step or i
        end
    end
    r.task = r.step and FOH[r.step][2]
    return r
end

-- ---------------------------------------------------------------- the goals
local function Usable(class, id)
    local skill = WEAPON_SKILL[class or ""]
    if not skill then return false end
    local _, _, _, _, _, cls, sub = Call((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
    cls, sub = tonumber(Plain(cls)), tonumber(Plain(sub))
    if cls == 2 then
        for _, s in ipairs(skill) do if s == sub then return true end end
        return false
    elseif cls == 4 then
        if sub == 6 then return skill.shield == true end
        return skill.held == true
    end
    return false
end
P.Usable = Usable

function P.Sets(side, class)
    local t = GEAR.sets[side or ""]
    return t and t[class or ""] or {}
end

-- the groups of rows: the set's rare pieces, their epic seals, the rank rewards, the Rank 14 weapons your class uses
function P.Goals(side, class, setIndex)
    local groups = {}
    local sets = P.Sets(side, class)
    local set = sets[setIndex or 1] or sets[1]
    if set then
        local rare = { key = "set", title = "Premier " .. set[1] .. " (rare, no rank needed)", rows = {} }
        local seals = { key = "seals", title = "Epic upgrades (a seal and the rare piece)", rows = {} }
        local bySlot = {}
        for i = 2, #set do bySlot[set[i][1]] = set[i] end
        for _, slot in ipairs(SLOT_ORDER) do
            local e, c = bySlot[slot], GEAR.slotCost[slot]
            if e and c then
                rare.rows[#rare.rows + 1] = { id = e[2], epic = e[3], kind = "rare", slot = slot, honor = c[1], mark = c[2],
                    n = c[3], rank = 0, level = 55, q = 3, def = true }
                local s = GEAR.seals[slot]
                if s then
                    seals.rows[#seals.rows + 1] = { id = s[1], epic = e[3], needs = e[2], kind = "seal", slot = slot,
                        honor = s[3], rank = s[2], level = 60, q = 4, def = true }
                end
            end
        end
        groups[#groups + 1] = rare
        groups[#groups + 1] = seals
    end
    local ranks = { key = "ranks", title = "Rank rewards", rows = {} }
    for _, r in ipairs(GEAR.ranks[side or ""] or {}) do
        -- (two capes at rank 3: none ticked to start – pick the one for you)
        ranks.rows[#ranks.rows + 1] = { id = r[2], kind = "rank", honor = r[3], mark = r[4], n = r[5], rank = r[1], q = 3,
            def = r[1] ~= 3 }
    end
    if #ranks.rows > 0 then groups[#groups + 1] = ranks end
    local weapons = { key = "weapons", title = "Rank 14 weapons (tick the ones you want)", rows = {} }
    for _, w in ipairs(GEAR.weapons[side or ""] or {}) do
        if Usable(class, w[1]) then
            weapons.rows[#weapons.rows + 1] = { id = w[1], kind = "weapon", honor = w[2], mark = w[3], n = w[4], rank = 14,
                q = 4, def = false }
        end
    end
    if #weapons.rows > 0 then groups[#groups + 1] = weapons end
    return groups
end

local function Games(miss, per)
    if miss <= 0 then return 0 end
    if not per or per <= 0 then return nil end
    return math.ceil(miss / per - 1e-9)
end

-- the Rank Points left to this week's rank as games: "10 wins" at your RP a win, else "12 games" at your RP a game
-- (nil: no games to go by yet)
local function CapGames(out)
    local a = out.avg
    local w = Games(out.capLeft, a and a.rpWin)
    if w then return Num(w) .. (w == 1 and " win" or " wins") end
    local g = a and (a.n or 0) > 0 and Games(out.capLeft, a.rp)
    return g and (Num(g) .. (g == 1 and " game" or " games")) or nil
end

-- The sums. s: honor, rank, earned, need, week, marks, level, avg, has(id), picked(row). Pure: the tests call it.
function P.Compute(goals, s)
    local total = (RP_TOTAL[s.rank] or 0) + (s.earned or 0)
    local out = { groups = {} }
    local honorNeed, markNeed, goalRank, nextRow, unlock = 0, { WSG = 0, AB = 0, AV = 0, DI = 0 }, s.rank, nil, {}
    local markItems = { WSG = {}, AB = {}, AV = {}, DI = {} }
    for _, g in ipairs(goals) do
        local og = { key = g.key, title = g.title, rows = {}, owned = 0 }
        for _, r in ipairs(g.rows) do
            local owned = s.has(r.id) or (r.epic ~= nil and s.has(r.epic))
            local picked = s.picked(r) and true or false
            local on = picked and not owned
            local status, tone
            if owned then
                status = (r.kind == "seal" and not s.has(r.epic)) and "Have the seal" or "Owned"
                tone = "owned"
            elseif (r.level or 0) > (s.level or 60) then
                status, tone = "Level " .. r.level, "locked"
            elseif (r.rank or 0) > s.rank then
                local w = WeekFor(r.rank, s.week)
                status = "Rank " .. r.rank .. (w and (w == s.week and ", this week" or (", week " .. w)) or "")
                tone = "locked"
            elseif r.needs and not s.has(r.needs) then
                status, tone = "Rare piece first", "locked"
            else
                local hs = r.honor - s.honor
                local ms = r.mark and (r.n - (s.marks[r.mark] or 0)) or 0
                if hs <= 0 and ms <= 0 then status, tone = "Buy now", "ready"
                elseif ms > 0 then status, tone = "Need " .. ms .. " " .. r.mark, "short"
                else status, tone = "Need " .. Num(hs) .. " Honor", "short" end
            end
            if on then
                honorNeed = honorNeed + r.honor
                if r.mark then
                    markNeed[r.mark] = markNeed[r.mark] + r.n
                    local list = markItems[r.mark]
                    list[#list + 1] = r
                end
                if (r.rank or 0) > goalRank then goalRank = r.rank end
                if tone == "ready" and not nextRow then nextRow = r end
                if (r.rank or 0) == s.rank + 1 then unlock[#unlock + 1] = r end
            end
            if owned then og.owned = og.owned + 1 end
            og.rows[#og.rows + 1] = { row = r, owned = owned, picked = picked, on = on, status = status, tone = tone }
        end
        out.groups[#out.groups + 1] = og
    end
    local avg = s.avg or { n = 0, win = 0.5 }
    local marksPerGame = 3 * avg.win + (1 - avg.win)   -- a win gives 3 marks, a loss 1
    out.honorNeed = honorNeed
    out.honorMiss = math.max(0, honorNeed - s.honor)
    out.honorGames = Games(out.honorMiss, avg.n > 0 and avg.honor or nil)
    out.marks, out.markGames, out.markNeed, out.markItems = {}, 0, markNeed, markItems
    for _, k in ipairs(MARK_ORDER) do
        local miss = math.max(0, markNeed[k] - (s.marks[k] or 0))
        if miss > 0 then
            local g = Games(miss, marksPerGame)
            out.marks[#out.marks + 1] = { key = k, miss = miss, games = g }
            out.markGames = out.markGames + g
        end
    end
    out.goalRank = goalRank
    out.total = total
    out.rpMiss = goalRank > s.rank and math.max(0, (RP_TOTAL[goalRank] or 0) - total) or 0
    out.rpGames = Games(out.rpMiss, avg.n > 0 and avg.rp or nil)
    out.goalWeek = goalRank > s.rank and WeekFor(goalRank, s.week) or nil
    -- all of it: the most any one takes (the games for the marks give Honor and Rank Points too)
    if out.honorMiss > 0 and not out.honorGames then
        out.games = nil
    else
        out.games = math.max(out.honorGames or 0, out.markGames, out.rpGames or 0)
    end
    out.hours = (out.games and avg.minutes) and math.floor(out.games * avg.minutes / 60 + 0.5) or nil
    out.next, out.unlock = nextRow, unlock
    out.capRank = CapRank(s.week)
    -- (the step you're on is the game's own: its need can differ from the guides' table, so that part from it)
    if out.capRank and s.rank < out.capRank and s.need and s.need > 0 then
        out.capLeft = math.max(0, s.need - (s.earned or 0))
            + math.max(0, (RP_TOTAL[out.capRank] or 0) - (RP_TOTAL[s.rank + 1] or 0))
    else
        out.capLeft = out.capRank and math.max(0, (RP_TOTAL[out.capRank] or 0) - total) or nil
    end
    out.toNext = s.rank < 14 and math.max(0, (s.need or 0) - (s.earned or 0)) or 0
    out.avg = avg
    return out
end

-- everything as it is now: the state, and the sums
function P.State()
    local st = Store()
    local honor, cap, icon = P.Honor()
    local rank, earned, need = P.Rank()
    local side, class, className = SideClass()
    local s = { st = st, honor = honor or 0, honorKnown = honor ~= nil, cap = cap or HONOR_CAP, icon = icon,
        rank = rank or 0, rankKnown = rank ~= nil, earned = earned or 0, need = need, week = P.Week(), marks = P.Marks(),
        level = tonumber(Plain(Call(UnitLevel, "player"))) or 60, avg = P.Averages(st), side = side, class = class,
        className = className }
    if not s.need or s.need <= 0 then
        s.need = s.rank < 14 and ((RP_TOTAL[s.rank + 1] or 0) - (RP_TOTAL[s.rank] or 0)) or 0
    end
    local seen = {}
    s.has = function(id)
        if seen[id] == nil then seen[id] = P.Has(id, st) end
        return seen[id]
    end
    s.picked = function(r)
        local v = st.pick[r.id]
        if v == nil then return r.def end
        return v
    end
    return s
end
function P.Now()
    local s = P.State()
    local sets = P.Sets(s.side, s.class)
    local idx = tonumber(s.st.set) or 1
    if not sets[idx] then idx = 1 end
    s.setIndex, s.setCount, s.setName = idx, #sets, sets[idx] and sets[idx][1] or nil
    return s, P.Compute(P.Goals(s.side, s.class, idx), s)
end

-- a row's name: the item (for a seal, the epic piece it makes), else what it is
local function RowName(r)
    local id = r.kind == "seal" and r.epic or r.id
    local n = ItemName(id)
    if n then return (n:gsub("^Premier ", "")) end
    if r.kind == "rare" then return (SLOT_NAME[r.slot] or "Piece") .. " (rare)" end
    if r.kind == "seal" then return (SLOT_NAME[r.slot] or "Piece") .. " (epic)" end
    if r.kind == "weapon" then return "Rank 14 weapon" end
    return "Rank " .. (r.rank or "?") .. " reward"
end
local function RowColor(r)
    local id = r.kind == "seal" and r.epic or r.id
    return QHEX[ItemQuality(id, r.q)] or "ffffff"
end
function P.RowLink(r)
    local id = r.kind == "seal" and r.epic or r.id
    return ItemLink(id) or ("|cff" .. RowColor(r) .. RowName(r) .. "|r")
end
local function HonorText(r, icon)
    return Num(r.honor) .. (icon and (" |T" .. icon .. ":12:12|t") or " Honor")
end
local function MarkText(r)
    return r.mark and ("|cff" .. (MARK_HEX[r.mark] or "ffffff") .. r.n .. " " .. r.mark .. "|r") or ""
end

-- ---------------------------------------------------------------- the window
local win
local ROW_H, LIST_W = 20, 486
local RIGHT_X, RIGHT_W = 544, 362

-- in the look's font already (the rows are made after the window is shown)
local function FS(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj and ns.FontObj(font or "GameFontHighlightSmall") or (font or "GameFontHighlightSmall"))
    fs.wxFont = true
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end
-- a column's heading: small, muted
local function Head(parent, justify)
    local t = FS(parent, "GameFontDisableSmall", justify)
    if ns.Font then ns.Font(t, "semibold", 11) end
    local m = ns.C.muted
    t:SetTextColor(m[1], m[2], m[3])
    return t
end
-- the accent as a colour code, read as it's painted
local function Acc()
    local a = ns.C.accent
    return ("|cff%02x%02x%02x"):format(a[1] * 255, a[2] * 255, a[3] * 255)
end
local function Box(parent, x, y, w, h)
    local b = CreateFrame("Frame", nil, parent)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    b:SetSize(w, h)
    if ns.Panel then ns.Panel(b, 8, ns.C.card, ns.C.line, 1) end
    return b
end
local function Bar(parent, w, h, r, g, b)
    local sb = CreateFrame("StatusBar", nil, parent)
    sb:SetSize(w, h)
    sb:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    sb:SetStatusBarColor(r, g, b)
    sb:SetMinMaxValues(0, 1)
    sb:SetValue(0)
    local bg = sb:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local l = ns.C.line
    bg:SetColorTexture(l[1], l[2], l[3], 1)
    return sb
end
local function Tip(owner, title, ...)
    if ns.Kit and ns.Kit.Tip then return ns.Kit.Tip(owner, title, ...) end
end

local function RowTooltip(self)
    local item = self.item
    if not item then return end
    local r = item.row
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local id = r.kind == "seal" and r.epic or r.id
    local ok = GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, id)
    if not ok then GameTooltip:SetText(RowName(r)) end
    GameTooltip:AddLine(" ")
    local A = ns.C.accent
    if r.kind == "seal" then
        local seal = ItemName(r.id) or "the Emboldened Seal"
        GameTooltip:AddLine("Made from " .. seal .. " (" .. Num(r.honor) .. " Honor, Rank " .. r.rank .. ") and the rare piece.",
            A[1], A[2], A[3], true)
    else
        GameTooltip:AddLine("Costs " .. Num(r.honor) .. " Honor" .. (r.mark and (" and " .. r.n .. " " .. MARK_NAME[r.mark] .. " marks") or "")
            .. ((r.rank or 0) > 0 and (", from Rank " .. r.rank) or "") .. (r.level and (", at level " .. r.level) or "") .. ".", A[1], A[2], A[3], true)
    end
    GameTooltip:AddLine("Click to tick or untick it, Ctrl-click to try it on, Shift-click to link it", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

-- ---------------------------------------------------------------- trying it on (Ctrl-click)
-- Your character in a window of WatchX's own beside the planner, the piece on it – not the game's dressing room:
-- that's one of the game's windows, and opened from an addon it stops the game's windows working on Forever.
local tryWin
local function RowItem(r) return r.kind == "seal" and r.epic or r.id end
local function BuildTryOn()
    local K = ns.Kit
    local f = CreateFrame("Frame", "WatchXTryOn", UIParent)
    tryWin = f
    f:SetSize(270, 400)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    K.Window(f, "Try on")
    if f.SetBackdropColor and ns.STONE then f:SetBackdropColor(ns.STONE[1], ns.STONE[2], ns.STONE[3], 1) end
    tinsert(UISpecialFrames, "WatchXTryOn")
    K.CloseX(f)
    local well = CreateFrame("Frame", nil, f)   -- (a card under the model)
    well:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -38)
    well:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 44)
    if ns.Panel then ns.Panel(well, 8, ns.C.card, ns.C.line, 1) end
    local m = CreateFrame("DressUpModel", nil, f)
    m:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -38)
    m:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -12, 44)
    m:SetFrameLevel(well:GetFrameLevel() + 1)
    m:EnableMouse(true)
    m:EnableMouseWheel(true)
    m.facing = 0
    local function Turn(self, to)
        self.facing = to
        pcall(self.SetFacing, self, to)
    end
    m:SetScript("OnMouseWheel", function(self, d) Turn(self, (self.facing or 0) + d * 0.35) end)
    -- drag to turn round, like the game's dressing room (a Lua step per frame only while the button's held)
    m:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        self.dragX, self.dragFacing = GetCursorPosition(), self.facing or 0
        self:SetScript("OnUpdate", function(me)
            local x = GetCursorPosition()
            Turn(me, me.dragFacing + ((x or 0) - (me.dragX or 0)) / 90)
        end)
    end)
    m:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    m:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    m:SetScript("OnEnter", function(self) K.Tip(self, "Try on", "Ctrl-click a piece in the planner: on you here.", "Drag (or the wheel): turn round.") end)
    m:SetScript("OnLeave", GameTooltip_Hide)
    f.model = m
    local dress = K.Button(f, "Your gear", 84, 22, function() pcall(m.Dress, m) end)
    dress:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 12)
    local undress = K.Button(f, "Undress", 84, 22, function() pcall(m.Undress, m) end)
    undress:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
    local left = K.Button(f, "<", 26, 22, function() Turn(m, (m.facing or 0) - 0.5) end)
    left:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -2, 12)
    local right = K.Button(f, ">", 26, 22, function() Turn(m, (m.facing or 0) + 0.5) end)
    right:SetPoint("BOTTOMLEFT", f, "BOTTOM", 2, 12)
    f.left, f.right = left, right
    f:Hide()
end
-- these pieces on you (beside the planner; the first time with what you wear)
function P.TryOn(ids)
    if not tryWin then BuildTryOn() end
    local f = tryWin
    if not f:IsShown() then
        f:ClearAllPoints()
        if win and win:IsShown() then f:SetPoint("TOPLEFT", win, "TOPRIGHT", 4, 0)
        else f:SetPoint("CENTER", UIParent, "CENTER", 320, 0) end
        f:Show()
        pcall(f.model.SetUnit, f.model, "player")
        pcall(f.model.Dress, f.model)
    end
    local function On()
        for _, id in ipairs(ids) do pcall(f.model.TryOn, f.model, "item:" .. id) end
    end
    On()
    if C_Timer then C_Timer.After(0.1, On) end   -- (again once the model is in: the first time it may not be yet)
    f.tried = ids
end

local function ListRow()
    local r = CreateFrame("Button", nil, win.list)
    r:SetSize(LIST_W, ROW_H)
    if ns.RoundBox then ns.RoundBox(r, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.05) end
    r.check = ns.CheckBox(r)
    r.check:SetSize(22, ROW_H)
    r.check:SetPoint("LEFT", r, "LEFT", -2, 0)
    r.check:SetScript("OnClick", function(self)
        if not r.item then return end
        Store().pick[r.item.row.id] = self:GetChecked() and true or false
        P.Refresh()
    end)
    -- the columns (the headings over them in BuildWindow): the name, the Honor (right-aligned, the numbers lined up),
    -- the marks, the status
    r.name = FS(r, "GameFontHighlightSmall")
    r.name:SetPoint("LEFT", r, "LEFT", 24, 0)
    r.name:SetWidth(212)
    r.cost = FS(r, "GameFontHighlightSmall", "RIGHT")
    r.cost:SetPoint("LEFT", r, "LEFT", 240, 0)
    r.cost:SetWidth(66)
    r.marks = FS(r, "GameFontHighlightSmall")
    r.marks:SetPoint("LEFT", r, "LEFT", 314, 0)
    r.marks:SetWidth(50)
    r.status = FS(r, "GameFontHighlightSmall")
    r.status:SetPoint("LEFT", r, "LEFT", 368, 0)
    r.status:SetWidth(LIST_W - 368)
    r:RegisterForClicks("AnyUp")
    r:SetScript("OnClick", function(self)
        if not self.item then return end
        if IsControlKeyDown and IsControlKeyDown() then P.TryOn({ RowItem(self.item.row) }) return end
        if IsShiftKeyDown and IsShiftKeyDown() then
            local link = ItemLink(self.item.row.kind == "seal" and self.item.row.epic or self.item.row.id)
            if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
            return
        end
        if self.item.owned then return end
        local st = Store()
        st.pick[self.item.row.id] = not self.item.picked
        P.Refresh()
    end)
    r:SetScript("OnEnter", RowTooltip)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end
local function HeadRow()
    local h = CreateFrame("Button", nil, win.list)
    h:SetSize(LIST_W, 22)
    h.text = FS(h, "GameFontNormalSmall")   -- (the look's: SemiBold 11 in the accent)
    h.text:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 2, 4)
    h.count = FS(h, "GameFontDisableSmall", "RIGHT")
    h.count:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -2, 4)
    h.line = h:CreateTexture(nil, "BORDER")
    h.line:SetHeight(1)
    h.line:SetPoint("BOTTOMLEFT", h, "BOTTOMLEFT", 0, 1)
    h.line:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 0, 1)
    local E, A = ns.C.line, ns.C.accent
    h.line:SetColorTexture(E[1], E[2], E[3], 1)
    h.text:SetTextColor(A[1], A[2], A[3])
    -- Ctrl-click a heading: the whole lot on you (the set, its epic pieces, the weapons)
    h:RegisterForClicks("AnyUp")
    h:SetScript("OnClick", function(self)
        if not (IsControlKeyDown and IsControlKeyDown() and self.rows) then return end
        local ids = {}
        for _, it in ipairs(self.rows) do ids[#ids + 1] = RowItem(it.row) end
        P.TryOn(ids)
    end)
    h:SetScript("OnEnter", function(self) ns.Kit.Tip(self, self.text:GetText() or "", "Ctrl-click to try them all on") end)
    h:SetScript("OnLeave", GameTooltip_Hide)
    return h
end

local function BuildWindow()
    local K = ns.Kit
    local f = CreateFrame("Frame", "WatchXPlanner", UIParent)
    win = f
    f:SetSize(920, 700)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); K.SavePoint(self, "planWinPoint") end)
    K.LoadPoint(f, "planWinPoint", { "CENTER", "CENTER", 0, 30 })
    local title = K.Window(f, "PvP Planner")
    -- solid: the 3 % the windows usually let through shows a busy window behind this one (the settings')
    if f.SetBackdropColor and ns.STONE then f:SetBackdropColor(ns.STONE[1], ns.STONE[2], ns.STONE[3], 1) end
    tinsert(UISpecialFrames, "WatchXPlanner")
    K.CloseX(f)
    f.sub = FS(f, "GameFontDisableSmall")
    f.sub:SetPoint("LEFT", title, "RIGHT", 12, -1)
    f.setBtn = K.Button(f, "Other set", 80, 18, function()
        local st, s = Store(), P.State()
        local n = #P.Sets(s.side, s.class)
        if n > 1 then st.set = ((tonumber(st.set) or 1) % n) + 1 end
        P.Refresh()
    end)
    f.setBtn:SetPoint("LEFT", f.sub, "RIGHT", 8, 0)
    f.setBtn:Hide()
    -- the season's week, top right (set it by clicking this week's cap in the row under your rank)
    f.wk = CreateFrame("Frame", nil, f)
    f.wk:SetSize(220, 18)
    f.wk:SetPoint("TOPRIGHT", f, "TOPRIGHT", -36, -12)
    f.wk:EnableMouse(true)
    f.wkText = FS(f.wk, "GameFontNormalSmall", "RIGHT")
    f.wkText:SetAllPoints()
    f.wk:SetScript("OnEnter", function(self)
        Tip(self, "The season's week", "Click this week's cap in the row under your rank (R3 to R14). You only do it once, it moves on by itself at the weekly reset. Future weeks can't be picked.",
            "Each week lets you climb one step higher (the weekly cap): week 1 up to Rank 3 … week 10 up to Rank 14.",
            "|cff999999The caps are the guides' numbers (datamined), not the game's.|r")
    end)
    f.wk:SetScript("OnLeave", GameTooltip_Hide)

    -- the goals, left (the headings over the list's columns: see ListRow; the list starts 6 in)
    local L = Box(f, 14, -40, 520, 518)
    for _, c in ipairs({ { "ITEM", 30 }, { "HONOR", 246, 66, "RIGHT" }, { "MARKS", 320 }, { "STATUS", 374 } }) do
        local t = Head(L, c[4])
        t:SetPoint("TOPLEFT", L, "TOPLEFT", c[2], -8)
        if c[3] then t:SetWidth(c[3]) end
        t:SetText(c[1])
    end
    local sf = CreateFrame("ScrollFrame", "WatchXPlannerScroll", L, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", L, "TOPLEFT", 6, -22)
    sf:SetPoint("BOTTOMRIGHT", L, "BOTTOMRIGHT", -28, 6)
    f.list = CreateFrame("Frame", nil, sf)
    f.list:SetSize(LIST_W, 400)
    sf:SetScrollChild(f.list)
    f.rows, f.heads = {}, {}

    -- the weekly quest, under the list (Field of Honor: the next step, what it asks, where)
    local Q = Box(f, 14, -564, 520, 92)
    local qt = FS(Q, "GameFontNormal")
    qt:SetPoint("TOPLEFT", Q, "TOPLEFT", 10, -8)
    qt:SetText("Weekly quest")
    f.qState = FS(Q, "GameFontDisableSmall", "RIGHT")
    f.qState:SetPoint("TOPRIGHT", Q, "TOPRIGHT", -10, -10)
    f.qState:SetWidth(240)
    f.qName = FS(Q, "GameFontHighlight")
    f.qName:SetPoint("TOPLEFT", Q, "TOPLEFT", 10, -28)
    f.qName:SetWidth(300)
    f.qReward = FS(Q, "GameFontHighlightSmall", "RIGHT")
    f.qReward:SetPoint("TOPRIGHT", Q, "TOPRIGHT", -10, -30)
    f.qReward:SetWidth(190)
    f.qTask = FS(Q, "GameFontHighlightSmall")
    f.qTask:SetPoint("TOPLEFT", Q, "TOPLEFT", 10, -48)
    f.qTask:SetWidth(500)
    f.qWhere = FS(Q, "GameFontDisableSmall")
    f.qWhere:SetPoint("TOPLEFT", Q, "TOPLEFT", 10, -66)
    f.qWhere:SetWidth(500)
    Q:EnableMouse(true)
    Q:SetScript("OnEnter", function(self) if self.tip then Tip(self, self.tip[1], unpack(self.tip, 2)) end end)
    Q:SetScript("OnLeave", GameTooltip_Hide)
    f.questBox = Q

    -- your rank, right
    local R = Box(f, RIGHT_X, -40, RIGHT_W, 118)
    local A = ns.C.accent
    f.ring = R:CreateTexture(nil, "ARTWORK")   -- (a disc in the accent, the rank on it)
    f.ring:SetSize(44, 44)
    f.ring:SetPoint("TOPLEFT", R, "TOPLEFT", 8, -8)
    f.ring:SetTexture(ns.UIM .. "circle")
    f.ring:SetVertexColor(A[1], A[2], A[3], 0.16)
    f.rankNum = FS(R, "GameFontNormalLarge", "CENTER")
    f.rankNum:SetPoint("CENTER", f.ring, "CENTER", 0, 0)
    f.rankSmall = FS(R, "GameFontDisableSmall")
    f.rankSmall:SetPoint("TOPLEFT", R, "TOPLEFT", 62, -10)
    f.rankName = FS(R, "GameFontHighlightLarge")
    f.rankName:SetPoint("TOPLEFT", R, "TOPLEFT", 62, -24)
    f.rankName:SetWidth(RIGHT_W - 72)
    f.rankBar = Bar(R, RIGHT_W - 20, 14, A[1], A[2], A[3])
    f.rankBar:SetPoint("TOPLEFT", R, "TOPLEFT", 10, -54)
    f.rankBarText = FS(f.rankBar, "GameFontHighlightSmall", "CENTER")
    f.rankBarText:SetAllPoints()
    f.capLine = FS(R, "GameFontHighlightSmall")
    if ns.Font then ns.Font(f.capLine, "regular", 11) end   -- (one line: the longest just fits)
    f.capLine:SetPoint("TOPLEFT", R, "TOPLEFT", 10, -73)
    f.capLine:SetWidth(RIGHT_W - 20)
    f.cells = {}
    local step = (RIGHT_W - 18) / #WEEK_CAP
    for i = 1, #WEEK_CAP do
        local c = CreateFrame("Button", nil, R)
        c:SetSize(step - 2, 22)
        c:SetPoint("TOPLEFT", R, "TOPLEFT", 10 + (i - 1) * step, -88)
        c.bg = ns.RoundBox(c, 4)
        c.text = FS(c, "GameFontHighlightSmall", "CENTER")
        c.text:SetAllPoints()
        c.hl = ns.RoundBox(c, 4, "HIGHLIGHT")
        c.hl:Fill(1, 1, 1, 0.08)
        c:RegisterForClicks("AnyUp")
        c:SetScript("OnClick", function(self)   -- (this week, from now on; or the next one – one behind put right)
            if self.future and not self.next then return end
            P.SetWeek(i)
            P.Refresh()
        end)
        c:SetScript("OnEnter", function(self)   -- (under the row: over it, it hid the window's top)
            local cap = "Up to Rank " .. WEEK_CAP[i] .. " (" .. Num(RP_TOTAL[WEEK_CAP[i]]) .. " Rank Points) by the end of it."
            local lines
            if self.next then
                lines = { cap, Acc() .. "Click:|r if it's week " .. i .. " already. It moves on by itself at the weekly reset." }
            elseif self.future then
                local wait = i - (self.week or i)
                local left = P.ResetIn(math.max(0, wait - 1))   -- (the next reset, then a week for each after it)
                local when = wait <= 1 and ("Opens at the next weekly reset" .. (left and (" – in " .. left) or "") .. ".")
                    or ("Opens at a weekly reset" .. (left and (" – in " .. left) or (", " .. wait .. " from now")) .. ".")
                lines = { cap, when, "|cff999999Is it already? Settings > PvP planner, or /wx plan week " .. i .. ".|r" }
            else
                lines = { cap, Acc() .. "Click:|r it's week " .. i .. " now – it moves on by itself at the weekly reset." }
            end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText("Week " .. i)
            for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        f.cells[i] = c
    end

    -- Honor, and the marks: what you have / what your goals take
    local H = Box(f, RIGHT_X, -164, RIGHT_W, 88)
    local hl = FS(H, "GameFontNormal")
    hl:SetPoint("TOPLEFT", H, "TOPLEFT", 10, -8)
    hl:SetText("Honor")
    f.honorVal = FS(H, "GameFontHighlightSmall", "RIGHT")
    f.honorVal:SetPoint("TOPRIGHT", H, "TOPRIGHT", -10, -10)
    f.honorBar = Bar(H, RIGHT_W - 20, 8, 1, 0.48, 0.24)
    f.honorBar:SetPoint("TOPLEFT", H, "TOPLEFT", 10, -26)
    f.markCells = {}
    for i, k in ipairs(MARK_ORDER) do
        local c = CreateFrame("Frame", nil, H)
        c:SetSize(80, 44)
        c:SetPoint("TOPLEFT", H, "TOPLEFT", 10 + (i - 1) * 86, -38)
        c.label = FS(c, "GameFontNormalSmall")
        c.label:SetPoint("TOPLEFT", c, "TOPLEFT", 0, 0)
        c.label:SetText("|cff" .. MARK_HEX[k] .. k .. " marks|r")
        c.count = FS(c, "GameFontHighlight")
        c.count:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -13)
        c.count:SetWidth(80)
        c.sub = FS(c, "GameFontHighlightSmall")   -- (one line in its own column: "18 games")
        c.sub:SetPoint("TOPLEFT", c, "TOPLEFT", 0, -29)
        c.sub:SetWidth(80)
        c:EnableMouse(true)
        c:SetScript("OnEnter", function(self) if self.tip then Tip(self, self.tip[1], unpack(self.tip, 2)) end end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        f.markCells[k] = c
    end

    -- the sums
    local S = Box(f, RIGHT_X, -258, RIGHT_W, 300)
    f.sumBox = S
    local st = FS(S, "GameFontNormal")
    st:SetPoint("TOPLEFT", S, "TOPLEFT", 10, -8)
    st:SetText("To reach your goals")
    f.games = FS(S, "GameFontNormalLarge")
    if ns.TitleFont then ns.TitleFont(f.games, 26) end
    f.games:SetTextColor(A[1], A[2], A[3])
    f.games:SetPoint("TOPLEFT", S, "TOPLEFT", 10, -26)
    f.gamesLabel = FS(S, "GameFontHighlight")
    f.gamesLabel:SetPoint("BOTTOMLEFT", f.games, "BOTTOMRIGHT", 8, 3)
    f.hours = FS(S, "GameFontDisableSmall", "RIGHT")
    f.hours:SetPoint("TOPRIGHT", S, "TOPRIGHT", -10, -38)
    f.bottleneck = FS(S, "GameFontHighlightSmall")
    f.bottleneck:SetPoint("TOPLEFT", S, "TOPLEFT", 10, -58)
    f.bottleneck:SetWidth(RIGHT_W - 20)
    f.bottleneck:SetWordWrap(true)
    if f.bottleneck.SetMaxLines then f.bottleneck:SetMaxLines(2) end
    for _, c in ipairs({ { "MISSING", 200, 80 }, { "GAMES", 282, 70 } }) do
        local t = Head(S, "RIGHT")
        t:SetPoint("TOPLEFT", S, "TOPLEFT", c[2], -94)
        t:SetWidth(c[3])
        t:SetText(c[1])
    end
    -- the rows, a line between each (Honor, each battleground's marks, the rank, what came outside battlegrounds)
    f.lines = {}
    local E = ns.C.line
    for i = 1, 7 do
        local row = CreateFrame("Frame", nil, S)
        row:SetSize(RIGHT_W - 20, 18)
        row:SetPoint("TOPLEFT", S, "TOPLEFT", 10, -108 - (i - 1) * 18)
        row:EnableMouse(true)
        row.a, row.b, row.c = FS(row, "GameFontHighlightSmall"), FS(row, "GameFontHighlightSmall", "RIGHT"), FS(row, "GameFontNormalSmall", "RIGHT")
        row.a:SetPoint("LEFT", row, "LEFT", 0, 0); row.a:SetWidth(186)
        row.b:SetPoint("LEFT", row, "LEFT", 190, 0); row.b:SetWidth(80)
        row.c:SetPoint("LEFT", row, "LEFT", 272, 0); row.c:SetWidth(70)
        row.line = row:CreateTexture(nil, "BORDER")
        row.line:SetHeight(1)
        row.line:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
        row.line:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
        row.line:SetColorTexture(E[1], E[2], E[3], 1)
        row:SetScript("OnEnter", function(self) if self.tip then Tip(self, self.tip[1], unpack(self.tip, 2)) end end)
        row:SetScript("OnLeave", GameTooltip_Hide)
        f.lines[i] = row
    end
    f.extra = FS(S, "GameFontHighlightSmall")
    f.extra:SetWidth(RIGHT_W - 20)
    f.extra:SetWordWrap(true)
    f.extra:SetJustifyV("TOP")
    if f.extra.SetMaxLines then f.extra:SetMaxLines(3) end

    -- the next step
    local N = Box(f, RIGHT_X, -564, RIGHT_W, 92)
    local nt = FS(N, "GameFontNormal")
    nt:SetPoint("TOPLEFT", N, "TOPLEFT", 10, -8)
    nt:SetText("Next step")
    f.nextName = FS(N, "GameFontHighlight")
    f.nextName:SetPoint("TOPLEFT", N, "TOPLEFT", 10, -26)
    f.nextName:SetWidth(RIGHT_W - 100)
    f.nextBuy = FS(N, "GameFontNormalSmall", "RIGHT")
    f.nextBuy:SetPoint("TOPRIGHT", N, "TOPRIGHT", -10, -28)
    f.nextWhere = FS(N, "GameFontDisableSmall")
    if ns.Font then ns.Font(f.nextWhere, "regular", 11) end
    f.nextWhere:SetPoint("TOPLEFT", N, "TOPLEFT", 10, -42)
    f.nextWhere:SetWidth(RIGHT_W - 20)
    f.nextRank = FS(N, "GameFontHighlightSmall")
    f.nextRank:SetPoint("TOPLEFT", N, "TOPLEFT", 10, -58)
    f.nextRank:SetWidth(RIGHT_W - 20)
    f.nextRank:SetWordWrap(true)
    if f.nextRank.SetMaxLines then f.nextRank:SetMaxLines(2) end
    N:EnableMouse(true)
    N:SetScript("OnEnter", function(self) if self.tip then Tip(self, self.tip[1], unpack(self.tip, 2)) end end)
    N:SetScript("OnLeave", GameTooltip_Hide)
    f.nextBox = N

    -- under it all: what the guess is made from; the buttons
    f.avg = FS(f, "GameFontDisableSmall")
    f.avg:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 18)
    f.avg:SetWidth(680)
    local settings = K.Button(f, "Settings", 80, 22, function()
        f:Hide()   -- (the settings window opens under this one)
        if ns.OpenWindow then ns.OpenWindow("planner") end
    end)
    settings:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 12)
    local tick = K.Button(f, "Tick all", 80, 22, function() Store().pick = {} P.Refresh() end)
    tick:SetPoint("RIGHT", settings, "LEFT", -6, 0)
    tick:SetScript("OnEnter", function(self) Tip(self, "Tick all", "Back to the start: the set, its seals and the rank rewards ticked; the capes and weapons not.") end)
    tick:SetScript("OnLeave", GameTooltip_Hide)
    f:HookScript("OnShow", function() P.Refresh() end)   -- (hooked: the look's own OnShow stays)
    f:Hide()
end

local function PaintList(s, out)
    local f = win
    local y, nr, nh = 0, 0, 0
    for _, g in ipairs(out.groups) do
        nh = nh + 1
        local h = f.heads[nh] or HeadRow()
        f.heads[nh] = h
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", f.list, "TOPLEFT", 0, y)
        h.text:SetText(g.title)
        h.count:SetText(g.owned .. " of " .. #g.rows .. " owned")
        h.rows = g.rows
        h:Show()
        y = y - 24
        for _, it in ipairs(g.rows) do
            nr = nr + 1
            local r = f.rows[nr] or ListRow()
            f.rows[nr] = r
            r.item = it
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", f.list, "TOPLEFT", 0, y)
            r.check:SetChecked(it.owned or it.picked)
            if it.owned then r.check:Disable() else r.check:Enable() end
            r.name:SetText("|cff" .. RowColor(it.row) .. RowName(it.row) .. "|r")
            r.cost:SetText(HonorText(it.row, s.icon))
            r.marks:SetText(MarkText(it.row))
            r.status:SetText("|cff" .. (TONE[it.tone] or "ffffff") .. it.status .. "|r")
            r:SetAlpha(it.owned and 0.6 or (it.picked and 1 or 0.45))
            r:Show()
            y = y - ROW_H
        end
    end
    for i = nr + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].item = nil end
    for i = nh + 1, #f.heads do f.heads[i]:Hide() end
    f.list:SetHeight(math.max(40, -y + 6))
end

local function WeekText(s)
    local season = Season()
    if not s.week then return "|cffff9a40Season week: click it below|r" end
    return (season and ("Season " .. season .. ", ") or "") .. "week " .. s.week .. (s.week <= #WEEK_CAP and (" of " .. #WEEK_CAP) or "")
end
P.WeekText = WeekText

local function JoinAnd(list)
    if #list <= 2 then return table.concat(list, " and ") end
    return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
end

-- the right-hand side's words, also for the bar's tooltip and the chat line
function P.Lines(s, out)
    local L = {}
    -- the rank
    L.rank = s.rankKnown and (s.rank .. "") or "–"
    L.rankName = s.rankKnown and P.RankName(s.rank, s.side) or "Rank: not read"
    if s.rank >= 14 then
        L.rankBar = "Rank 14 – the top"
    else
        L.rankBar = Num(s.earned) .. " / " .. Num(s.need) .. " RP to Rank " .. (s.rank + 1)
    end
    if not s.week then
        L.cap = "|cffff9a40Click this week's cap below (week 1: R3 … week 10: R14).|r"
    elseif out.capLeft and out.capLeft > 0 then
        -- (how many wins that is too, at your RP a win: as Rank N+1's line below, on one line still)
        local g = CapGames(out)
        local more = g and (" (about " .. g .. ")") or ""
        L.cap = "|cff40ff40This week's cap is Rank " .. out.capRank .. ", " .. Num(out.capLeft) .. " RP left" .. more .. ".|r"
    else
        L.cap = "|cff9d9d9dYou've reached this week's cap (Rank " .. (out.capRank or "?") .. ").|r"
    end
    -- the sums
    local avg = out.avg
    if out.games == 0 then
        L.games, L.gamesLabel = "0", "battlegrounds"
        L.bottleneck = out.goalWeek and out.goalWeek > (s.week or 0) and "Nothing left to farm, only the weeks to wait for your rank."
            or "You have what it takes for everything you ticked."
    elseif out.games then
        L.games, L.gamesLabel = tostring(out.games), out.games == 1 and "battleground" or "battlegrounds"
        if out.games == (out.honorGames or -1) then
            L.bottleneck = "Honor takes the longest. Marks and Rank Points come along on the way."
        elseif out.games == out.markGames then
            L.bottleneck = "Marks take the longest, so pick battlegrounds by the marks below."
        else
            L.bottleneck = "Rank Points take the longest."
        end
    else
        L.games, L.gamesLabel = "?", "battlegrounds"
        L.bottleneck = "Play one battleground so WatchX learns how much Honor it gives."
    end
    L.hours = out.hours and ("about " .. out.hours .. " h of play") or ""
    -- the marks: what you have / what your ticked goals take, and the games for the rest
    local pct = math.floor(avg.win * 100 + 0.5)
    local missBy = {}
    for _, m in ipairs(out.marks) do missBy[m.key] = m end
    L.marks, L.markTips = {}, {}
    for _, k in ipairs(MARK_ORDER) do
        local need, have, m = out.markNeed[k] or 0, s.marks[k] or 0, missBy[k]
        local cell = {}
        if need > 0 then
            cell.count = (have >= need and "|cff40ff40" or "|cffffffff") .. have .. "|r|cff9d9d9d / " .. need .. "|r"
            cell.sub = m and ("|cffc0c5ce" .. m.games .. (m.games == 1 and " game|r" or " games|r")) or "|cff40ff40enough|r"
        else
            cell.count, cell.sub = tostring(have), "|cff9d9d9dnot needed|r"
        end
        L.marks[k] = cell
        local items = {}
        for _, r in ipairs(out.markItems[k] or {}) do items[#items + 1] = RowName(r) .. " " .. r.n end
        local tip = { MARK_NAME[k] .. " marks" }
        if need > 0 then
            tip[#tip + 1] = "What you ticked takes " .. need .. ": " .. table.concat(items, ", ") .. "."
            tip[#tip + 1] = "You have " .. have .. (m and (" – " .. m.miss .. " more.") or " – enough.")
            if m then
                local wins = Games(m.miss, 3)
                tip[#tip + 1] = "A win gives 3, a loss 1: " .. wins .. (wins == 1 and " win" or " wins") .. ", or about " .. m.games .. " games at " .. pct
                    .. "% won" .. (avg.n == 0 and " (a guess until you've played some)." or " (yours).")
            end
        else
            tip[#tip + 1] = "Nothing you ticked takes these. You have " .. have .. "."
        end
        tip[#tip + 1] = "|cff999999Only from " .. MARK_NAME[k] .. ". Quests that take marks (one takes 3 of each) use the same ones. Bags and bank counted.|r"
        L.markTips[k] = tip
    end
    -- the rows: what's missing, and how many games each takes (hover one: what it's made of)
    L.rows = {}
    local hTip = { "Honor", "You have " .. Num(s.honor) .. "; what you ticked costs " .. Num(out.honorNeed) .. " in all." }
    if avg.n > 0 then
        hTip[#hTip + 1] = "A battleground gives you about " .. Num(avg.honor) .. " (your last " .. avg.n .. ")."
    else
        hTip[#hTip + 1] = "How many games: after your first battleground (it learns what one gives you)."
    end
    hTip[#hTip + 1] = "|cff999999Quests, the weekly Field of Honor and kills outside battlegrounds count as they come in.|r"
    L.rows[#L.rows + 1] = { "|cffff7a3dHonor|r", out.honorMiss > 0 and (Num(out.honorMiss) .. " more") or "done",
        out.honorMiss > 0 and (out.honorGames and (out.honorGames .. " games") or "?") or "", tip = hTip }
    for _, m in ipairs(out.marks) do
        L.rows[#L.rows + 1] = { "|cff" .. MARK_HEX[m.key] .. MARK_NAME[m.key] .. " marks|r", m.miss .. " more",
            m.games .. (m.games == 1 and " game" or " games"), tip = L.markTips[m.key] }
    end
    if out.goalRank > s.rank then
        L.rows[#L.rows + 1] = { Acc() .. "Rank " .. out.goalRank .. " " .. P.RankName(out.goalRank, s.side) .. "|r",
            Num(out.rpMiss) .. " RP", out.goalWeek and (out.goalWeek == s.week and "this week" or ("week " .. out.goalWeek)) or "",
            tip = { "Rank " .. out.goalRank, "The highest rank what you ticked needs: " .. Num(out.rpMiss) .. " Rank Points more.",
                out.rpGames and ("About " .. out.rpGames .. " games at " .. Num(avg.rp) .. " RP a game.") or "Games: after your first battleground.",
                out.goalWeek and ("The weekly cap lets you reach it in week " .. out.goalWeek
                    .. ((s.week and out.goalWeek > s.week) and (", in " .. (out.goalWeek - s.week) .. (out.goalWeek - s.week == 1 and " week" or " weeks")) or "") .. ".")
                    or "Set the season's week to see when the cap lets you." } }
    end
    -- the weekly Field of Honor, in a box of its own: the next step, what it asks and gives, how many are open
    local fo = P.Foh(s.st, s.week)
    local at60 = (s.level or 0) >= 60
    local where = "From Wizzik Dustfizz by the arena in Gadgetzan, Tanaris"
    if fo.step then
        local known = fo.step <= 3   -- (what weeks 1-3 give, the later ones not known yet)
        local tip = { "Field of Honor, week " .. fo.step, (fo.task or "What this step asks isn't known yet, Wizzik tells you") .. ".", where .. "." }
        if not at60 then tip[#tip + 1] = "You can take it at level 60." end
        tip[#tip + 1] = known and "It gives 300 Honor and 500 Rank Points." or "What it gives shows under Outside battlegrounds once you hand it in."
        if fo.left and fo.left > 1 then tip[#tip + 1] = "You have " .. fo.left .. " steps open, missed weeks too. Do them in order." end
        tip[#tip + 1] = "|cff999999A new step opens each week at the reset, and a missed one stays open.|r"
        L.foh = { name = "Field of Honor, week " .. fo.step, task = fo.task or "Wizzik tells you what this step asks", where = where,
            reward = not at60 and "From level 60" or known and "|cffff7a3d300 Honor|r, " .. Acc() .. "500 RP|r" or "",
            state = fo.left and (fo.left == 1 and "1 step open" or (fo.left .. " steps open")) or "Set the season's week to see more",
            tip = tip }
    else
        local left = P.ResetIn()
        local all = (s.week or 0) >= #FOH
        L.foh = { name = "Field of Honor", reward = "", state = "|cff40ff40Done|r",
            task = all and "You've done every step this season." or "You've done every step open so far.",
            where = all and where or ("The next one opens at the weekly reset" .. (left and (", in " .. left) or "") .. "."),
            tip = { "Field of Honor", "A new step opens each week at the reset, and a missed one stays open.", where .. "." } }
    end
    -- what came outside battlegrounds this week (quests, the weekly one, kills)
    local w = WeekLog(s.st)
    if w and ((w.honor or 0) > 0 or (w.rp or 0) > 0) then
        local tip, qh, qr = { "This week, outside battlegrounds" }, 0, 0
        for _, q in ipairs(w.quests or {}) do
            if (q.honor or 0) > 0 or (q.rp or 0) > 0 then
                tip[#tip + 1] = tostring(q.title) .. ": +" .. Num(q.honor) .. " Honor" .. ((q.rp or 0) > 0 and (", +" .. Num(q.rp) .. " RP") or "")
                qh, qr = qh + (q.honor or 0), qr + (q.rp or 0)
            end
        end
        local oh, orp = (w.honor or 0) - qh, (w.rp or 0) - qr
        if oh > 0 or orp > 0 then
            tip[#tip + 1] = "Kills and the rest: +" .. Num(math.max(0, oh)) .. " Honor" .. (orp > 0 and (", +" .. Num(orp) .. " RP") or "")
        end
        L.rows[#L.rows + 1] = { "Outside battlegrounds", "+" .. Num(w.honor or 0) .. " Honor", "+" .. Num(w.rp or 0) .. " RP", tip = tip }
        L.outside = w
    end
    -- under them
    -- (how marks are counted is in their tooltips, and the week the rank comes on its row)
    local extra = {}
    if out.honorNeed > s.cap then
        extra[#extra + 1] = "|cffff9a40You need " .. Num(out.honorNeed) .. " Honor but can hold " .. Num(s.cap) .. ", so buy as you go.|r"
    end
    if L.outside and (L.outside.honor or 0) > 0 and out.games and avg.n > 0 and out.goalWeek and s.week and out.goalWeek > s.week then
        local more = L.outside.honor * (out.goalWeek - s.week)
        local g = math.max(Games(math.max(0, out.honorMiss - more), avg.honor) or 0, out.markGames, out.rpGames or 0)
        if g < out.games then
            extra[#extra + 1] = "With as much outside battlegrounds each week, about " .. g .. " battlegrounds."
        end
    end
    L.extra = table.concat(extra, "\n")
    -- the next step
    if out.next then
        L.next = "|cff" .. RowColor(out.next) .. RowName(out.next) .. "|r"
        L.nextBuy = "|cff40ff40Buy now|r"
        local r = out.next
        local qm = QUARTERMASTER[s.side or ""]
        L.nextWhere = Num(r.honor) .. " Honor" .. (r.mark and (" and " .. r.n .. " " .. r.mark .. " marks") or "")
            .. (r.kind == "seal" and ", then use the seal" or "") .. ", from " .. (qm and qm[1] or "the quartermaster")
        L.nextTip = { L.next, L.nextWhere .. ".", qm and (qm[1] .. " is in the " .. qm[2] .. ".") or nil }
    else
        L.next, L.nextBuy = "Nothing to buy yet", ""
        L.nextWhere = "Keep playing. The list shows what each piece still needs."
    end
    if s.rank < 14 then
        local t = "Rank " .. (s.rank + 1) .. " is " .. Num(out.toNext) .. " RP away"
        local w, l = Games(out.toNext, avg.rpWin), Games(out.toNext, avg.rpLoss)
        if w and l then t = t .. " (" .. w .. (w == 1 and " win" or " wins") .. " or " .. l .. (l == 1 and " loss" or " losses") .. ")"
        elseif w then t = t .. " (about " .. w .. (w == 1 and " win)" or " wins)")
        elseif avg.n > 0 and avg.rp and avg.rp > 0 then t = t .. " (about " .. Games(out.toNext, avg.rp) .. " games)" end
        if out.capRank then
            t = t .. ((s.rank + 1) <= out.capRank and ", inside this week's cap." or ", after this week's cap.")
        else
            t = t .. "."
        end
        if #out.unlock > 0 then
            local names = {}
            for _, r in ipairs(out.unlock) do
                names[#names + 1] = r.kind == "seal" and (SLOT_NAME[r.slot] or "") .. " seal" or RowName(r)
            end
            t = t .. " It unlocks " .. JoinAnd(names) .. "."
        end
        L.nextRank = t
    else
        L.nextRank = ""
    end
    if avg.n > 0 then
        L.avg = "From your last " .. avg.n .. " battleground" .. (avg.n == 1 and "" or "s") .. ": " .. Num(avg.honor) .. " Honor and "
            .. Num(avg.rp) .. " RP a game, " .. math.floor(avg.win * 100 + 0.5) .. "% won"
            .. (avg.minutes and (", " .. math.floor(avg.minutes + 0.5) .. " min each") or "") .. "."
    else
        L.avg = "No battlegrounds yet. After your first one, WatchX can say how many you need."
    end
    return L
end

local function PaintRight(s, out, L)
    local f = win
    f.rankNum:SetText(L.rank)
    f.rankSmall:SetText(s.rankKnown and ("Rank " .. s.rank) or "Your rank")
    f.rankName:SetText(L.rankName)
    f.rankBar:SetMinMaxValues(0, math.max(1, s.need or 1))
    f.rankBar:SetValue(s.rank >= 14 and math.max(1, s.need or 1) or (s.earned or 0))
    f.rankBarText:SetText(L.rankBar)
    f.capLine:SetText(L.cap)
    local A = ns.C.accent
    for i, c in ipairs(f.cells) do
        c.week, c.future = s.week, (s.week and i > s.week) and true or false
        c.next = (s.week and i == s.week + 1) and true or false   -- (clickable: the week may be one behind the game's)
        c.hl:SetShown(not c.future or c.next)
        local r, g, b, a, tc = 1, 1, 1, 0.04, "|cffc0c5ce"
        if s.week and i < s.week then r, g, b, a, tc = 1, 1, 1, 0.03, "|cff808080"
        elseif s.week and i == s.week then r, g, b, a, tc = A[1], A[2], A[3], 0.22, Acc()
        elseif out.goalWeek and i == out.goalWeek then r, g, b, a, tc = 0.25, 0.8, 0.25, 0.12, "|cff40c040"
        elseif c.future then r, g, b, a, tc = 1, 1, 1, 0.015, "|cff6a6a6a" end
        c.bg:Fill(r, g, b, a)
        c.text:SetText(tc .. "R" .. WEEK_CAP[i] .. "|r")
    end
    f.honorVal:SetText(s.honorKnown and (Num(s.honor) .. " / " .. Num(s.cap)) or "not read")
    f.honorBar:SetMinMaxValues(0, math.max(1, s.cap))
    f.honorBar:SetValue(s.honor)
    for _, k in ipairs(MARK_ORDER) do
        local c, m = f.markCells[k], L.marks[k]
        c.count:SetText(m.count)
        c.sub:SetText(m.sub)
        c.tip = L.markTips[k]
    end
    f.games:SetText(L.games)
    f.gamesLabel:SetText(L.gamesLabel)
    f.hours:SetText(L.hours)
    f.bottleneck:SetText(L.bottleneck)
    for i, line in ipairs(f.lines) do
        local row = L.rows[i]
        line.a:SetText(row and row[1] or "")
        line.b:SetText(row and row[2] or "")
        line.c:SetText(row and row[3] or "")
        line.tip = row and row.tip or nil
        line:SetShown(row ~= nil)
        line.line:SetShown(L.rows[i + 1] ~= nil and f.lines[i + 1] ~= nil)   -- (a line between rows, none under the last)
    end
    f.extra:ClearAllPoints()
    f.extra:SetPoint("TOPLEFT", f.sumBox, "TOPLEFT", 10, -114 - math.max(1, math.min(#f.lines, #L.rows)) * 18)
    f.extra:SetText(L.extra)
    local q = L.foh
    f.qName:SetText(q.name)
    f.qReward:SetText(q.reward)
    f.qState:SetText(q.state)
    f.qTask:SetText(q.task)
    f.qWhere:SetText(q.where)
    f.questBox.tip = q.tip
    f.nextBox.tip = L.nextTip
    f.nextName:SetText(L.next)
    f.nextBuy:SetText(L.nextBuy)
    f.nextWhere:SetText(L.nextWhere)
    f.nextRank:SetText(L.nextRank)
    f.avg:SetText(L.avg)
end

local function PaintWindow()
    if not (win and win:IsShown()) then return end
    local s, out = P.Now()
    local f = win
    f.sub:SetText((s.side and (s.side .. " ") or "") .. (s.className or "") .. (s.setName and (", Premier " .. s.setName) or ""))
    f.setBtn:SetShown((s.setCount or 0) > 1)
    f.wkText:SetText(WeekText(s))
    PaintList(s, out)
    PaintRight(s, out, P.Lines(s, out))
end

function P.Toggle()
    if not win then BuildWindow() end
    if win:IsShown() then win:Hide() else win:Show() end
end
ns.TogglePlanner = P.Toggle

-- ---------------------------------------------------------------- the bar (rank, and the battlegrounds left)
local bar, barLabel
local function BarOn()
    local d = db()
    if not d or d.planBar == false then return false end
    if P.ListHides() then return false end   -- (on the Enemies list: away where the list is, in a dungeon or raid)
    if (tonumber(Plain(Call(UnitLevel, "player"))) or 0) >= 55 then return true end
    local rank = P.Rank()
    return (rank or 0) > 0
end
-- on top of the Enemies list (Settings > PvP planner): as wide as the list, its size, 1 px over it, moving with it.
-- Measured and put at that spot on the screen, not hung on the list (it holds the game's guarded buttons: a frame
-- hung on it would be blocked in a fight); in a fight the list can't move, so neither does it.
function P.OnList() return db().planBarOnList == true and _G.WatchXNearby ~= nil end
-- On the list (and the list on): hidden in a dungeon or raid where the list is (its Hide in dungeons / Hide in raids),
-- and as faded as the list (there, and when no enemy has been near a while). Not in Unlock bars: shown to move.
function P.ListHides()
    if not (P.OnList() and db().nearby) or (ns.IsMoving and ns.IsMoving()) then return false end
    local inside, kind = Call(IsInInstance)
    if not inside or not (kind == "party" or kind == "scenario" or kind == "raid") then return false end
    return ns.NearbyZoneMode ~= nil and ns.NearbyZoneMode() == "hide"
end
-- the list's alpha as it's set (UI.lua): the bar the same while it's on it
function ns.PlanBarFollow(a)
    if not bar then return end
    local hides = P.ListHides()
    if hides ~= (bar.listHides or false) then bar.listHides = hides; P.RefreshBar() end
    a = (P.OnList() and db().nearby and tonumber(a)) or 1
    if bar.followA ~= a then bar.followA = a; bar:SetAlpha(a) end
end
function P.PlaceBar()
    if not bar or bar.dragging or InCombatLockdown() then return end
    local nb = _G.WatchXNearby
    if P.OnList() then
        local l, t, es = nb:GetLeft(), nb:GetTop(), nb:GetEffectiveScale()
        if not (l and t and es) then return end
        local sc = nb:GetScale() or 1
        if bar:GetScale() ~= sc then bar:SetScale(sc) end
        local bes = bar:GetEffectiveScale() or 1
        bar:ClearAllPoints()
        bar:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * es / bes, t * es / bes + 1)
        bar:SetWidth(nb:GetWidth() or 206)
        bar.onList = true
        P.Follow()
    elseif bar.onList then   -- (back to its own spot and size, not faded with the list)
        bar.onList = nil
        bar.followA = nil
        bar:SetAlpha(1)
        bar:SetScale(ns.Kit.ClampScale(db().planBarScale))
        bar:SetWidth(206)
        ns.Kit.LoadPoint(bar, "planBarPoint", { "TOP", "CENTER", 0, 380 })
        P.Follow()
    end
end
ns.PlacePlanBar = P.PlaceBar
-- the battleground's enemy team when it hangs under the bar (Settings > Battlegrounds): put where the bar is now
function P.Follow() if ns.BGE and ns.BGE.fr and ns.BGE.Place then ns.Safe("battleground enemies", ns.BGE.Place) end end
ns.SetPlanBarOnList = function(on) P.SetOnList(on) end
-- the room it takes over the list when the list hangs under the mini bar (the list goes down by it)
function ns.PlanBarSlot()
    if not (bar and bar:IsShown() and db().planBarOnList == true) then return 0 end
    return (bar:GetHeight() or 22) + 1
end
function P.SetOnList(on)
    db().planBarOnList = on and true or false
    if ns.AttachNearby then ns.AttachNearby() end
    P.PlaceBar()
    P.RefreshBar()
end
local function BarTitle()
    local pct = math.floor((bar and bar:GetScale() or 1) * 100 + 0.5) .. "%"
    return Acc() .. "PvP planner|r · drag to move · wheel: size (" .. pct .. ")"
end
local function BarTooltip(self)
    if ns.IsMoving and ns.IsMoving() then return end
    local s, out = P.Now()
    local L = P.Lines(s, out)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    local A = ns.C.accent
    GameTooltip:AddLine("PvP Planner", A[1], A[2], A[3])
    GameTooltip:AddDoubleLine((s.rankKnown and ("Rank " .. s.rank .. " · ") or "") .. L.rankName,
        s.rank < 14 and (Num(s.earned) .. " / " .. Num(s.need)) or "", 1, 1, 1, 1, 1, 1)
    GameTooltip:AddLine(L.cap, 1, 1, 1, true)
    GameTooltip:AddDoubleLine("Honor", s.honorKnown and (Num(s.honor) .. " / " .. Num(s.cap)) or "?", A[1], A[2], A[3], 1, 1, 1)
    local m = {}
    for _, k in ipairs(MARK_ORDER) do
        local need = out.markNeed[k] or 0
        m[#m + 1] = k .. " " .. (s.marks[k] or 0) .. (need > 0 and ("/" .. need) or "")
    end
    GameTooltip:AddDoubleLine("Marks (have/need)", table.concat(m, " · "), A[1], A[2], A[3], 1, 1, 1)
    GameTooltip:AddLine(" ")
    if out.next then GameTooltip:AddDoubleLine(L.next, "Buy now", 1, 1, 1, 0.25, 1, 0.25)
    else GameTooltip:AddLine(L.next, 0.7, 0.7, 0.7) end
    if out.games then
        GameTooltip:AddLine("Goals: " .. L.games .. " " .. L.gamesLabel .. (out.hours and (" (about " .. out.hours .. " h)") or ""), 1, 1, 1)
    else
        GameTooltip:AddLine(L.bottleneck, 0.8, 0.8, 0.8, true)
    end
    if L.foh then GameTooltip:AddDoubleLine(L.foh.name, L.foh.task, 1, 1, 1, 0.8, 0.8, 0.8) end   -- (the weekly quest)
    GameTooltip:AddLine("Click: the planner · Right-click: its settings", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end
local function BuildBar()
    local K = ns.Kit
    bar = CreateFrame("Button", "WatchXPlanBar", UIParent)
    bar:SetSize(206, 22)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:SetScale(K.ClampScale(db().planBarScale))
    K.LoadPoint(bar, "planBarPoint", { "TOP", "CENTER", 0, 380 })
    K.Flat(bar)
    bar.num = FS(bar, "GameFontNormal", "CENTER")
    bar.num:SetPoint("LEFT", bar, "LEFT", 5, 0)
    bar.num:SetWidth(20)
    local A = ns.C.accent
    bar.sb = Bar(bar, 96, 10, A[1], A[2], A[3])
    bar.right = FS(bar, "GameFontNormalSmall", "RIGHT")
    bar.right:SetPoint("RIGHT", bar, "RIGHT", -7, 0)
    bar.right:SetWordWrap(false)
    -- (the bar takes the room the words leave: as wide as the Enemies list on it, the words stay whole)
    bar.sb:SetPoint("LEFT", bar, "LEFT", 28, 0)
    bar.sb:SetPoint("RIGHT", bar.right, "LEFT", -6, 0)
    bar:RegisterForClicks("AnyUp")
    bar:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(bar) end
    bar:SetScript("OnClick", function(_, button)
        if ns.IsMoving and ns.IsMoving() then return end
        if button == "RightButton" then
            if ns.OpenWindow then ns.OpenWindow("planner") end
        else
            ns.Safe("pvp planner", P.Toggle)
        end
    end)
    bar:SetScript("OnDragStart", function(self)
        if ns.IsMoving and ns.IsMoving() then self.dragging = true; self:StartMoving() end
    end)
    bar:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if self.onList then   -- dragged off the Enemies list: its own spot from now on, at its own size
            self.onList = nil
            db().planBarOnList = false
            self:SetScale(K.ClampScale(db().planBarScale))
            self:SetWidth(206)
            if ns.AttachNearby then ns.AttachNearby() end
        end
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        K.SavePoint(self, "planBarPoint")
        P.Follow()
    end)
    bar:SetScript("OnMouseWheel", function(self, delta)
        if not (ns.IsMoving and ns.IsMoving()) or self.onList then return end   -- (on the list: the list's size)
        K.Rescale(self, "planBarScale", delta)
        K.SavePoint(self, "planBarPoint")
        if barLabel then barLabel:Set(self, BarTitle()) end
    end)
    bar:SetScript("OnEnter", BarTooltip)
    bar:SetScript("OnLeave", GameTooltip_Hide)
    bar:EnableMouseWheel(false)
    bar:Hide()
end
-- rank 14 and nothing left of your goals ("All set"): no bar (asked for) – back when you tick something new
local function BarDone(s, out)
    return (tonumber(s.rank) or 0) >= 14 and out.games == 0 and not (out.capLeft and out.capLeft > 0)
end
local function PaintBar()
    local moving = ns.IsMoving and ns.IsMoving()
    local on, s, out = BarOn(), nil, nil
    if on then
        s, out = P.Now()
        on = moving or not BarDone(s, out)   -- (Unlock bars: shown to move all the same)
    end
    if not on then
        if bar and bar:IsShown() then
            bar:Hide()
            if db().planBarOnList == true and ns.AttachNearby then ns.AttachNearby() end   -- (its room on the list given back)
            P.Follow()
        end
        return
    end
    if not bar then BuildBar() end
    bar.num:SetText(s.rankKnown and tostring(s.rank) or "–")
    bar.sb:SetMinMaxValues(0, math.max(1, s.need or 1))
    bar.sb:SetValue(s.rank >= 14 and math.max(1, s.need or 1) or (s.earned or 0))
    if out.games == 0 and out.capLeft and out.capLeft > 0 then   -- (your goals met, this week's rank not yet)
        bar.right:SetText((CapGames(out) or (Num(out.capLeft) .. " RP")) .. " to R" .. out.capRank)   -- (the RP: under the mouse)
    elseif out.games == 0 then bar.right:SetText("|cff40ff40All set|r")
    elseif out.games then bar.right:SetText(out.games .. (out.games == 1 and " BG to go" or " BGs to go"))
    elseif out.next then bar.right:SetText("|cff40ff40Buy now|r")
    else bar.right:SetText(Num(s.honor) .. " Honor") end
    local was = bar:IsShown()
    bar:Show()
    if moving then bar:EnableMouseWheel(true) end
    if db().planBarOnList == true and not was and ns.AttachNearby then ns.AttachNearby() end   -- (room made for it)
    P.PlaceBar()
end
function P.RefreshBar() ns.Safe("pvp planner", PaintBar) end
ns.RefreshPlanBar = P.RefreshBar
-- Unlock bars: shown (if it's on) to move and size; snaps like the others
function ns.PlanMove(on)
    if on then
        if not BarOn() then return end
        if not bar then BuildBar() end
        PaintBar()
        bar:Show()
        bar:EnableMouseWheel(true)
        if ns.Kit and ns.Kit.MakeLabel then
            barLabel = barLabel or ns.Kit.MakeLabel("WatchXPlanBarLabel")
            barLabel:Set(bar, BarTitle())
        end
    elseif bar then
        if bar.dragging then bar.dragging = nil; bar:StopMovingOrSizing() end
        bar:EnableMouseWheel(false)
        if barLabel then barLabel:Hide() end
        P.RefreshBar()
    end
end

-- ---------------------------------------------------------------- refreshing (at most once a second)
local pending
function P.Refresh()
    pending = nil
    ns.Safe("pvp planner", PaintWindow)
    P.RefreshBar()
end
function P.Soon()
    if pending then return end
    pending = true
    if C_Timer then C_Timer.After(1, function() if pending then P.Refresh() end end) else P.Refresh() end
end

-- ---------------------------------------------------------------- battlegrounds: what each one gave
local function InBG()
    local _, kind = Call(IsInInstance)
    return Plain(kind) == "pvp"
end
function P.ReadyIDs()
    local _, out = P.Now()
    local t = {}
    for _, g in ipairs(out.groups) do
        for _, r in ipairs(g.rows) do if r.on and r.tone == "ready" then t[#t + 1] = r.row.id end end
    end
    return t
end
-- Outside battlegrounds: Honor and Rank Points that come in while you're not in one (quests, the weekly Field of
-- Honor, kills) go in this week's log; a quest turned in just before or after gets them by name. Spending is not
-- counted. The starting point lives for the session only (nothing to compare with across a logout).
local base, lastQuest, pendingGain
local quietUntil = 0
function P.Outside()
    local st = Store()
    local honor = P.Honor()
    local rank, earned, need = P.Rank()
    local was = base
    base = { honor = honor, rank = rank, earned = earned, need = need }
    if not was or InBG() or st.cur or GetTime() < quietUntil then return end
    local dh = (honor and was.honor) and (honor - was.honor) or 0
    local dr = (rank and was.rank) and RPDelta(was, base) or 0
    if dh < 0 then dh = 0 end   -- (spent)
    if dr < 0 then dr = 0 end
    if dh == 0 and dr == 0 then return end
    local w = WeekLog(st, true)
    w.honor, w.rp = (w.honor or 0) + dh, (w.rp or 0) + dr
    local now = GetTime()
    if lastQuest and now - lastQuest.t <= 3 then
        lastQuest.rec.honor, lastQuest.rec.rp = lastQuest.rec.honor + dh, lastQuest.rec.rp + dr
    else
        pendingGain = { honor = dh, rp = dr, t = now }
    end
end
function P.Quest(id)
    local st = Store()
    P.Outside()   -- (what came in just before it)
    id = tonumber(Plain(id))
    if id and FOH_STEP[id] then
        if type(st.foh) ~= "table" then st.foh = {} end
        st.foh[id] = true
    end
    local title = id and Plain(Call(C_QuestLog and C_QuestLog.GetTitleForQuestID, id))
    local w = WeekLog(st, true)
    w.quests = type(w.quests) == "table" and w.quests or {}
    -- (quests that gave nothing are dropped)
    for i = #w.quests, 1, -1 do
        local q = w.quests[i]
        if (q.honor or 0) == 0 and (q.rp or 0) == 0 then table.remove(w.quests, i) end
    end
    local rec = { id = id, title = type(title) == "string" and title ~= "" and title or ("Quest " .. tostring(id or "?")), honor = 0, rp = 0 }
    local now = GetTime()
    if pendingGain and now - pendingGain.t <= 3 then
        rec.honor, rec.rp = pendingGain.honor, pendingGain.rp
    end
    pendingGain = nil
    w.quests[#w.quests + 1] = rec
    while #w.quests > 30 do table.remove(w.quests, 1) end
    lastQuest = { rec = rec, t = now }
end

-- into a battleground: what you have now; out of it: the difference is the game's
function P.Track()
    local st = Store()
    if InBG() then
        if not st.cur or (time() - (tonumber(st.cur.t) or 0)) > 3 * 3600 then
            local honor = P.Honor()
            local rank, earned, need = P.Rank()
            st.cur = { t = time(), honor = honor, marks = P.Marks(), rank = rank, earned = earned, need = need,
                bg = P.BGName(), ready = P.ReadyIDs() }
        end
        st.cur.bg = P.BGName() or st.cur.bg   -- (the zone's name can still be the one you queued in)
    elseif st.cur then
        local cur = st.cur
        st.cur = nil
        quietUntil = GetTime() + 5   -- (what the game gave as you left is the game's, not "outside")
        if C_Timer then
            C_Timer.After(2, function() ns.Safe("pvp planner", P.Finish, cur) end)   -- (the last marks and Honor in)
        else
            P.Finish(cur)
        end
    end
end
-- the battleground's name: the instance's own (the zone's text can still be the city you queued in)
function P.BGName()
    local n = GetInstanceInfo and Plain(Call(GetInstanceInfo))
    if type(n) ~= "string" or n == "" then n = Plain(Call(GetRealZoneText)) end
    return type(n) == "string" and n ~= "" and n or nil
end
-- who's in the game, by the scoreboard: each name, its class and team (kept: someone who left is still in it)
function P.Roster()
    local cur = Store().cur
    local rows = ns.score and ns.score.rows
    if not cur or type(rows) ~= "table" then return end
    cur.players = type(cur.players) == "table" and cur.players or {}
    for _, r in ipairs(rows) do
        if r.key and r.fac then cur.players[r.key] = (r.token or "") .. ":" .. r.fac end
    end
end
-- your team and theirs: "Name|CLASS" each, you left out
function P.Teams(cur)
    local mine = Plain(Call(UnitFactionGroup, "player")) == "Horde" and 0 or 1
    local me = Plain(Call(UnitName, "player"))
    local team, foes = {}, {}
    for key, v in pairs(type(cur.players) == "table" and cur.players or {}) do
        local token, fac = v:match("^(.-):(%d)$")
        if fac and key:match("^[^%-]+") ~= me then
            local list = tonumber(fac) == mine and team or foes
            list[#list + 1] = key .. "|" .. token
        end
    end
    table.sort(team); table.sort(foes)
    return team, foes
end
-- the game is over: who won (0 Horde, 1 Alliance)
function P.Winner()
    local cur = Store().cur
    if not cur or cur.won ~= nil then return end
    local w = tonumber(Plain(Call(GetBattlefieldWinner)))
    if not w then return end
    local side = Plain(Call(UnitFactionGroup, "player"))
    cur.won = (w == 1 and side == "Alliance") or (w == 0 and side == "Horde")
    cur.ended = time()
end
-- your own line on the scoreboard: honorable kills, killing blows, deaths (kept in the game you're in)
function P.MyScore()
    local cur = Store().cur
    if not cur then return end
    local n = tonumber(Plain(Call(GetNumBattlefieldScores)))
    if not n or n <= 0 then return end
    local me, guid = Plain(Call(UnitName, "player")), Plain(Call(UnitGUID, "player"))
    -- (your row where it was last time first: the board asked again every few seconds, you rarely move far)
    local last = P.myRow and P.myRow <= n and P.myRow or nil
    for k = last and 0 or 1, n do
        local i = k == 0 and last or k
        local name, g, kb, hk, dead
        local sc = C_PvP and C_PvP.GetScoreInfo and Call(C_PvP.GetScoreInfo, i)
        if type(sc) == "table" then
            name, g = Plain(sc.name), Plain(sc.guid)
            kb, hk, dead = Plain(sc.killingBlows), Plain(sc.honorableKills), Plain(sc.deaths)
        elseif GetBattlefieldScore then
            local r = { pcall(GetBattlefieldScore, i) }
            if r[1] then name, kb, hk, dead = Plain(r[2]), Plain(r[3]), Plain(r[4]), Plain(r[5]) end
        end
        local mine = (guid and g == guid) or (type(name) == "string" and me and name:match("^[^%-]+") == me)
        if mine then
            P.myRow = i
            cur.kb, cur.hk, cur.deaths = tonumber(kb) or cur.kb, tonumber(hk) or cur.hk, tonumber(dead) or cur.deaths
            if tonumber(kb) and ns.ScoreKB then ns.Safe("killing blow", ns.ScoreKB, cur, tonumber(kb)) end
            return
        end
    end
end
function P.Finish(cur)
    if type(cur) ~= "table" then return end
    local st = Store()
    local honor = P.Honor()
    local rank, earned = P.Rank()
    local marks = P.Marks()
    P.Outside()   -- (a new starting point for what comes outside: this game's is counted here)
    local dh = (honor and cur.honor) and math.max(0, honor - cur.honor) or 0
    local dm, mk = 0, nil
    for _, k in ipairs(MARK_ORDER) do
        local d = (marks[k] or 0) - ((cur.marks or {})[k] or 0)
        if d > dm then dm, mk = d, k end
    end
    local drp = 0
    if rank and cur.rank and earned and cur.earned then
        drp = math.max(0, RPDelta(cur, { rank = rank, earned = earned }))
    end
    local won = cur.won
    if won == nil and dm > 0 then won = dm >= 3 end   -- (a win gives 3 marks, a loss 1)
    if mk and MARK_NAME[mk] then cur.bg = MARK_NAME[mk] end   -- (its marks say which one it was)
    if ns.Journal and ns.Journal.AddBG then   -- (the journal keeps each one, left early too)
        local team, foes = P.Teams(cur)
        ns.Safe("journal", ns.Journal.AddBG, { t = time(), secs = (cur.ended or time()) - (tonumber(cur.t) or time()),
            bg = cur.bg, won = won, honor = dh, rp = drp, marks = dm, mark = mk, rank = rank, hk = cur.hk, kb = cur.kb, deaths = cur.deaths,
            team = #team > 0 and team or nil, foes = #foes > 0 and foes or nil })
    end
    if won == nil then return end                     -- left before the end: not a game to learn from
    local g = st.games
    g[#g + 1] = { t = time(), secs = (cur.ended or time()) - (tonumber(cur.t) or time()), honor = dh, rp = drp,
        marks = dm, mark = mk, won = won and true or false, bg = cur.bg }
    while #g > 30 do table.remove(g, 1) end
    if db() and db().planChat ~= false then P.Report(g[#g], cur.ready) end
    P.Soon()
end
-- the chat line after a game: what it gave, how many are left, and what you can buy now
function P.Report(g, readyBefore)
    local parts = {}
    if (g.honor or 0) > 0 then parts[#parts + 1] = "+" .. Num(g.honor) .. " Honor" end
    if (g.marks or 0) > 0 and g.mark then parts[#parts + 1] = "+" .. g.marks .. " " .. g.mark .. (g.marks == 1 and " mark" or " marks") end
    if (g.rp or 0) > 0 then parts[#parts + 1] = "+" .. Num(g.rp) .. " RP" end
    local _, out = P.Now()
    local left = ""
    if out.games == 0 then left = " Nothing is left to farm for your goals."
    elseif out.games then left = " " .. out.games .. (out.games == 1 and " battleground" or " battlegrounds") .. " left for your goals." end
    ns.Print((g.won and "You won " or "You lost ") .. (g.bg or "a battleground") .. (#parts > 0 and (" and got " .. JoinAnd(parts)) or "")
        .. "." .. left)
    local was, new = {}, {}
    for _, id in ipairs(readyBefore or {}) do was[id] = true end
    for _, gr in ipairs(out.groups) do
        for _, r in ipairs(gr.rows) do
            if r.on and r.tone == "ready" and not was[r.row.id] then new[#new + 1] = P.RowLink(r.row) end
        end
    end
    if #new > 0 then ns.Print("|cff40ff40Ready to buy:|r " .. table.concat(new, ", ") .. ". |cff999999Open the planner with /wx plan.|r") end
end

local events = { "PLAYER_ENTERING_WORLD", "CURRENCY_DISPLAY_UPDATE", "BAG_UPDATE_DELAYED", "UPDATE_FACTION",
    "MAJOR_FACTION_RENOWN_LEVEL_CHANGED", "UPDATE_BATTLEFIELD_SCORE", "PVP_MATCH_COMPLETE", "GET_ITEM_INFO_RECEIVED",
    "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED", "BANKFRAME_OPENED", "QUEST_TURNED_IN" }
function P.OnEvent(e, ...)
    if e == "CURRENCY_DISPLAY_UPDATE" or e == "UPDATE_FACTION" or e == "MAJOR_FACTION_RENOWN_LEVEL_CHANGED" then
        P.Outside()
    elseif e == "QUEST_TURNED_IN" then
        P.Quest(...)
    end
    if e == "PLAYER_ENTERING_WORLD" then P.Track()
    elseif e == "UPDATE_BATTLEFIELD_SCORE" or e == "PVP_MATCH_COMPLETE" then
        P.Winner()
        P.MyScore()
        P.Roster()
        if e == "PVP_MATCH_COMPLETE" then Call(RequestBattlefieldScoreData) end   -- (the last numbers)
        -- (the scoreboard alone changes nothing the window or the bar shows – its numbers are kept for after the game:
        --  not painted again for it, several times a second in a fight)
        if e == "UPDATE_BATTLEFIELD_SCORE" then return end
    elseif e == "GET_ITEM_INFO_RECEIVED" then   -- (names coming in: only the open window needs them)
        if win and win:IsShown() then P.Soon() end
        return
    end
    P.Soon()
end
function ns.InitPlanner()
    if P.ev then return end
    P.ev = CreateFrame("Frame")
    for _, e in ipairs(events) do pcall(P.ev.RegisterEvent, P.ev, e) end   -- (one the client lacks is skipped)
    P.ev:SetScript("OnEvent", function(_, e, ...) ns.Safe("pvp planner", P.OnEvent, e, ...) end)
    P.Track()   -- (logged in inside a battleground)
    P.Outside()   -- (where "outside battlegrounds" counts from)
    P.Soon()
end

-- ---------------------------------------------------------------- /wx plan
function ns.PlanCommand(rest)
    rest = (rest or ""):lower()
    local word, arg = rest:match("^(%S*)%s*(.-)$")
    if word == "week" then
        local n = tonumber(arg)
        if n then
            P.SetWeek(n)
            ns.Print("Your PvP season week is now " .. P.Week() .. ". It moves on by itself at each weekly reset.")
            P.Refresh()
        else
            local w, s = P.Week(), Season()
            ns.Print(w and ("It's week " .. w .. (w <= #WEEK_CAP and (" of " .. #WEEK_CAP) or "") .. (s and (" in PvP season " .. s) or " in the PvP season") .. ".")
                or "Your PvP season week isn't set yet.")
            ns.Print("Set it with /wx plan week 5, using your own week's number.")
        end
    elseif word == "reset" then
        Store().games = {}
        ns.Print("Your battlegrounds are forgotten. The averages start again from the next one.")
        P.Refresh()
    elseif word == "bar" then
        local d = db()
        d.planBar = d.planBar == false
        ns.Print("The PvP planner bar is " .. (d.planBar and "on" or "off") .. ".")
        P.RefreshBar()
    elseif word == "why" then
        local honor, cap = P.Honor()
        local rank, earned, need = P.Rank()
        local m = P.Marks()
        local avg = P.Averages()
        local nr = C_DateAndTime and Plain(Call(C_DateAndTime.GetSecondsUntilWeeklyReset))
        ns.Print("What the game tells the PvP planner:")
        ns.Print(honor and ("  You have " .. Num(honor) .. " Honor, and the cap is " .. Num(cap) .. ".")
            or ("  Your Honor couldn't be read (currency " .. HONOR_ID .. ")."))
        ns.Print(rank and ("  Rank " .. rank .. ", with " .. Num(earned) .. " of " .. Num(need) .. " RP into it.")
            or ("  Your rank couldn't be read (renown " .. RANK_FACTION .. ")."))
        ns.Print("  Marks in your bags and bank: WSG " .. m.WSG .. ", AB " .. m.AB .. ", AV " .. m.AV .. ", DI " .. m.DI .. ".")
        ns.Print("  Season " .. tostring(Season() or "?") .. ", week " .. tostring(P.Week() or "not set") .. ". The weekly reset comes in "
            .. (nr and (math.floor(nr / 3600) .. " h") or "?") .. ".")
        ns.Print("  Learned from " .. avg.n .. " battlegrounds" .. (Store().cur and ", and you're in one now." or "."))
        local MF = C_MajorFactions
        local info = MF and (Call(MF.GetMajorFactionProgressionInfo, RANK_FACTION) or Call(MF.GetMajorFactionData, RANK_FACTION))
        if type(info) == "table" then
            local keys = {}
            for k, v in pairs(info) do if type(v) ~= "table" and type(v) ~= "function" then keys[#keys + 1] = tostring(k) .. "=" .. tostring(Plain(v)) end end
            table.sort(keys)
            ns.Print("  |cff999999The rank's renown data: " .. table.concat(keys, ", ") .. ".|r")
        end
    else
        P.Toggle()
    end
end

-- ---------------------------------------------------------------- its settings page
function ns.BuildPlannerSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXPlannerOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("PvP planner")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("What your rank gear costs, what you have and how many battlegrounds are left")
    local y, refresh = -50, {}
    local function heading(text)
        y = y - 8
        local h = ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    local function check(label, hint, key, after)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; if after then after() end end)
        refresh[#refresh + 1] = function() cb:SetChecked(db()[key] ~= false) end
        y = y - rowH
    end

    heading("SHOW")
    check("PvP planner bar", "Your rank and battlegrounds left, shown from level 55 or once you have a rank", "planBar", P.RefreshBar)
    do   -- (off as standard: it stays where you put it)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, "On top of the Enemies list", "As wide as the list, and moves and fades with it. Drag it away to take it off")
        cb:SetScript("OnClick", function(self) P.SetOnList(self:GetChecked() and true or false) end)
        refresh[#refresh + 1] = function() cb:SetChecked(db().planBarOnList == true) end
        y = y - rowH
    end
    check("Battleground summary", "A chat line after each game with what you got, games left and anything new to buy", "planChat")
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Open the planner", "Or type /wx plan", 90)
        local b = K.Button(page, "Open", 90, 26, function() P.Toggle() end)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end

    heading("THE SEASON")
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Season week", "Set it once and it moves on at each weekly reset", 108)
        local st = ns.Stepper(page, function(d)
            if d < 0 then P.SetWeek((P.Week() or 2) - 1) else P.SetWeek((P.Week() or 0) + 1) end
            for _, fn in ipairs(refresh) do fn() end
            P.Refresh()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() local w = P.Week(); st.val:SetText(w and tostring(w) or "?") end
        y = y - rowH
    end

    heading("YOUR BATTLEGROUNDS")
    do
        local function Info()
            local a = P.Averages()
            if a.n > 0 then
                return "Based on " .. a.n .. (a.n == 1 and " game" or " games") .. ", about " .. Num(a.honor) .. " Honor and "
                    .. Num(a.rp) .. " RP a game, " .. math.floor(a.win * 100 + 0.5) .. "% won"
            end
            return "No games yet. The first battleground you finish starts the averages."
        end
        local right, name, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Your games", Info(), 130)
        StaticPopupDialogs["WATCHX_PLAN_FORGET"] = {
            text = "Forget your battlegrounds so far? The averages start over from your next game.",
            button1 = YES, button2 = NO,
            OnAccept = function()
                Store().games = {}
                for _, fn in ipairs(refresh) do fn() end
                P.Refresh()
            end,
            timeout = 0, whileDead = true, hideOnEscape = true,
        }
        local b = K.Button(page, "Forget my games", 130, 26, function() StaticPopup_Show("WATCHX_PLAN_FORGET") end)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() if name.hint then name.hint:SetText(Info()) end end
        y = y - math.max(rowH, 52)   -- (room for the averages on two lines)
    end

    heading("HOW IT KNOWS")
    local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 2)
    help:SetWidth(590)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "The game tells it your Honor, the marks in your bags and bank, your rank and Rank Points, your level and the gear "
            .. "you own (your bank's once you've opened it). Prices come from the quartermasters' lists for your class and faction.",
        "After each battleground it notes the Honor, Rank Points and marks you got and how long it took. How many more "
            .. "you need comes from the average of your last 20. Games you leave before the end don't count.",
        "The weekly cap (week 1 up to Rank 3, week 10 up to Rank 14) and the Rank Points for the ranks after your next "
            .. "come from guides, not the game, so they may be off.",
        "|cff808080/wx plan opens the planner, /wx plan week 5 sets the season's week, /wx plan why shows what the game "
            .. "reports and /wx plan reset forgets your games.|r",
    }, "\n"))
    page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end end)
    page.contentH = -y + 200   -- (the help: about ten lines)
    ns.AddTab("planner", page, true)
end
