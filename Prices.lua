-- WatchX – Prices: where an item brings you most, in its tooltip, in one line: SELL ON AH or VENDOR, with the auction
-- house's lowest price for one and how old it is (the game shows the vendor's itself). Kept that short on purpose (asked for).
-- And a tab of its own at the auction house, beside the game's: Scan prices, Buy (so many of what you need) and Sell (what's in your bags). Nothing is
-- bought or put up without your click on a button that says how many and for how much.
-- Where the prices come from: the auction house itself, when you're there – the Scan button on WatchX's tab reads it
-- all, and what you search for is noted too.
-- The auction house counts after its 5% cut, and only as better when it's a fifth over the vendor (you may lose the
-- deposit). The goblins' auction houses have other prices: not noted.
-- Kept in WatchXPrices[realm-faction] = { full = time, rows = listings then, it = { [item ID] = "price:listed:time" },
-- h = { [item ID] = "day=price;day=price" } }: the lowest as last seen each day, the last ten days it was seen.
-- d = { [item ID] = "minute=price;minute=price" }: each look at it, two days back.
local _, ns = ...
local P = {}
ns.Prices = P
local Plain = ns.Plain
local CUT, MARGIN = 0.05, 1.2

function P.On() return ns.db ~= nil and ns.db.priceTips ~= false end
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a = pcall(f, ...)
    if ok then return Plain(a) end
end

-- ---------------------------------------------------------------- what's kept
local DAYS = 10
local function Day(t) return math.floor(((t or time()) - 1767225600) / 86400) end   -- (from 1 January 2026)
local function Keep(m, id, price, day)
    local h = m.h[id]
    local cut = "^(.-);?" .. day .. "=%d+$"
    h = h and (h:match(cut) or h) or ""   -- (today's: this one instead)
    h = (h ~= "" and h .. ";" or "") .. day .. "=" .. price
    local _, n = h:gsub("=", "=")
    if n > DAYS then h = h:gsub("^[^;]*;", "") end
    m.h[id] = h
end
local mine
-- each look at it: a new price at once (two minutes apart), the same one every half hour
local LOOKS = 16
local function Look(m, id, price, now)
    local min = math.floor((now - 1767225600) / 60)
    local h = m.d[id] or ""
    local at, was = h:match("(%d+)=(%d+)$")
    at = tonumber(at)
    if at and tonumber(was) == price and min - at < 30 then return end
    if at and min - at < 2 then h = h:gsub(";?%d+=%d+$", ""); min = at end
    h = (h ~= "" and h .. ";" or "") .. min .. "=" .. price
    local _, n = h:gsub("=", "=")
    while n > 1 and tonumber(h:match("^%d+")) < min - 2880 do h = h:gsub("^[^;]*;", ""); n = n - 1 end
    if n > LOOKS then   -- (too many: the one closest to those around it goes, never the oldest – the day stays whole)
        local t = {}
        for a, p in h:gmatch("(%d+)=(%d+)") do t[#t + 1] = { tonumber(a), p } end
        while #t > LOOKS do
            local at, gap = 2, math.huge
            for i = 2, #t - 1 do
                local g = t[i + 1][1] - t[i - 1][1]
                if g < gap then at, gap = i, g end
            end
            table.remove(t, at)
        end
        for i, e in ipairs(t) do t[i] = e[1] .. "=" .. e[2] end
        h = table.concat(t, ";")
    end
    m.d[id] = h
end
function P.Looks(id)
    local m, out = mine, {}
    for t, p in tostring(m and m.d[id] or ""):gmatch("(%d+)=(%d+)") do out[#out + 1] = { tonumber(t), tonumber(p) } end
    return out
end
local function Market()
    if mine then return mine end
    local faction = Call(UnitFactionGroup, "player")
    if not faction then return nil end
    if type(WatchXPrices) ~= "table" then WatchXPrices = {} end
    local key = tostring(Call(GetRealmName) or "?") .. "-" .. faction
    local m = WatchXPrices[key]
    if type(m) ~= "table" then m = {}; WatchXPrices[key] = m end
    if type(m.it) ~= "table" then m.it = {} end
    if type(m.h) ~= "table" then   -- (begun with what the scans before it saw)
        m.h = {}
        for id, e in pairs(m.it) do
            local p, t = tostring(e):match("^(%d+):%d+:(%d+)$")
            if p then Keep(m, id, p, Day(tonumber(t))) end
        end
    end
    if type(m.d) ~= "table" then
        m.d = {}
        for id, e in pairs(m.it) do
            local p, t = tostring(e):match("^(%d+):%d+:(%d+)$")
            if p then Look(m, id, tonumber(p), tonumber(t)) end
        end
    end
    mine = m
    return m
end
-- the days it was seen, the oldest first: { day, price } each
function P.History(id)
    local m, out = Market(), {}
    for d, p in tostring(m and m.h[id] or ""):gmatch("(%-?%d+)=(%d+)") do out[#out + 1] = { tonumber(d), tonumber(p) } end
    return out
end
-- the usual price: the middle one of the days before today, and how many days that is (nil: none yet)
function P.Usual(id)
    local m, today, t = Market(), Day(), {}
    for d, p in tostring(m and m.h[id] or ""):gmatch("(%-?%d+)=(%d+)") do
        if tonumber(d) ~= today then t[#t + 1] = tonumber(p) end
    end
    if #t == 0 then return nil, 0 end
    table.sort(t)
    return t[math.ceil(#t / 2)], #t
end
-- the lowest price for one, how many are listed, when it was seen
function P.Get(id)
    local m = Market()
    local s = m and id and m.it[id]
    if type(s) ~= "string" then return nil end
    local p, n, t = s:match("^(%d+):(%d+):(%d+)$")
    return tonumber(p), tonumber(n), tonumber(t)
end

-- ---------------------------------------------------------------- reading the auction house
-- the goblins' (Booty Bay, Gadgetzan, Everlook), by their zones
local GOBLIN = { [1434] = true, [1446] = true, [1452] = true }
local function Neutral()
    local map = C_Map and Call(C_Map.GetBestMapForUnit, "player")
    return map ~= nil and GOBLIN[map] == true
end
local fresh = {}  -- [item ID] = the same, with .key and .at: all seen since you logged in (Deals goes by it)
local pass = {}   -- [item ID] = { price, listed }: this search's (an item with several versions: the cheapest)
local function Note(list)
    local m = Market()
    if not m or type(list) ~= "table" then return end
    local now, day, got = time(), Day(), {}
    for _, x in ipairs(list) do
        local key = x.itemKey
        local id = type(key) == "table" and tonumber(Plain(key.itemID))
        local price, n = tonumber(Plain(x.minPrice)), tonumber(Plain(x.totalQuantity)) or 0
        if id and price and price > 0 then
            local e = pass[id]
            if not e then e = { price, 0, key = key, old = fresh[id] }; pass[id] = e; fresh[id] = e end
            if price < e[1] then e[1], e.key = price, key end
            e.at = now
            e[2] = e[2] + n
            got[id] = e
        end
    end
    for id, e in pairs(got) do   -- (once an item, however many versions of it there are)
        local old = e.old
        e.old = nil
        if old and old[1] == e[1] then e.cheap, e.next = old.cheap, old.next end   -- (the same price: what was found as it was opened still holds)
        m.it[id] = ("%d:%d:%d"):format(e[1], e[2], now)
        Keep(m, id, e[1], day)
        Look(m, id, e[1], now)
    end
end

-- What nobody has had for sale for 30 days: forgotten (its price, its days and its looks) – right after a whole scan, which
-- has just seen everything that is for sale now. Else the saved prices only grow, and are read at every login. Only this
-- realm's and faction's; one whose time can't be read is left alone.
local FORGET = 30 * 86400
function P.Forget(m, now)
    if type(m) ~= "table" or type(m.it) ~= "table" then return 0 end
    now = now or time()
    local n = 0
    for id, e in pairs(m.it) do
        local t = tonumber(tostring(e):match("^%d+:%d+:(%d+)$"))
        if t and now - t > FORGET then
            m.it[id] = nil
            if type(m.h) == "table" then m.h[id] = nil end
            if type(m.d) == "table" then m.d[id] = nil end
            n = n + 1
        end
    end
    return n
end
local scan, btn   -- scan: { want = "start"/"more" (to send), waiting = the same (sent), seen = rows, at = when }
local ours        -- (the search being sent is the scan's)
local trade       -- { win, mode, sel, … }: Buy and Sell, further down
local function Label()   -- the button fills as it reads (against how many there were last time)
    if not btn then return end
    btn.fill:SetShown(scan ~= nil)
    if not scan then   -- (watching: how far it is through those it looks up, over and over; the whole scan's countdown is in the tooltip)
        local n = trade and trade.watch and trade.NextIn()
        local all, done = trade and trade.roundAll or 0, trade and trade.roundDone or 0
        if n and n ~= "paused" and all > 0 then
            btn:SetText("Checking " .. done .. " of " .. all)
            btn.fill:SetColorTexture(0.2, 0.4, 0.65, 0.8)
            btn.fill:SetWidth(math.max(1, (btn:GetWidth() - 4) * math.min(1, done / all)))
            btn.fill:Show()
        else btn:SetText(n == "paused" and "Paused" or n and "Watching" or "Scan prices") end
        return
    end
    btn.fill:SetColorTexture(0.2, 0.6, 0.25, 0.9)
    local m = Market()
    local total = m and tonumber(m.rows)
    local part
    if total and scan.seen < total then
        part = scan.seen / total
        btn:SetText("Scanning " .. math.floor(part * 100) .. "%")
    else   -- (the first scan, or more than last time: how many there are isn't known – the count, never a false 99%)
        part = scan.seen / (scan.seen + 5000)
        if total then part = 0.99 end
        btn:SetText("Scanning: " .. scan.seen)
    end
    btn.fill:SetWidth(math.max(1, (btn:GetWidth() - 4) * part))
end
local function Finish(ok, why)
    local s = scan
    scan = nil
    Label()
    if not s then return end
    if ok and Market() then Market().took = math.floor((GetTime() - s.from) * 10) / 10 end   -- (seconds)
    if ok then   -- (what wasn't there any more: gone)
        for id, e in pairs(fresh) do if e.at < s.began then fresh[id] = nil end end
        P.Forget(Market())
    end
    if P.Scanned then ns.Safe("prices", P.Scanned, ok, s.began) end
    if P.quiet then   -- (Deals looking by itself: no line in chat each time)
        local m = ok and Market()
        if m then m.full, m.rows = time(), s.seen end
        return
    end
    if ok then
        local m = Market()
        if m then m.full, m.rows = time(), s.seen end
        ns.Print("Auction house scanned: " .. s.seen .. " listings, " .. math.max(1, math.floor(GetTime() - s.from + 0.5)) .. " seconds. The prices are in the tooltips.")
    else ns.Print("Scan stopped" .. (why and (": " .. why) or "") .. ". The prices read so far are kept.") end
end
-- you're looking at something, or buying or selling it: the scan waits, and goes on where it was
local function Hold()
    local t = trade
    if not (t and t.win and t.win:IsShown() and t.sel) then return false end
    if t.want or t.asked or t.buying or t.bid or t.posting then return true end
    if scan and scan.by or t.deals and not t.whole then return t.quote ~= nil end   -- (you asked for it, or nothing read yet: an open item doesn't stop it)
    if t.deals and t.watch then return true end
    return GetTime() - (t.touched or -100) < (t.quote and 20 or 6)
end
local function Send()
    local A = C_AuctionHouse
    if not (scan and scan.want) then return end
    if Hold() then scan.at = GetTime(); if btn then btn:SetText("Scan paused") end return end
    if scan.want == "start" and trade and trade.asking then return end   -- (another answer is on its way: not to be taken for the scan's)
    if A.IsThrottledMessageSystemReady and Call(A.IsThrottledMessageSystemReady) == false then return end   -- (its event, or the tick)
    local what = scan.want
    scan.want, scan.waiting, scan.at = nil, what, GetTime()
    ours = true
    local ok
    if what == "start" then
        ok = pcall(A.SendBrowseQuery, { searchString = "", sorts = {}, filters = {}, itemClassFilters = {} })
    else ok = pcall(A.RequestMoreBrowseResults) end
    ours = false
    if not ok then Finish(false, "the game refused the search") end
end
local function Tick()
    if not scan then return end
    -- a page that never came (another search went in between): asked for again
    if scan.waiting == "more" and GetTime() - scan.at > 5 and (scan.tries or 0) < 3 then
        scan.want, scan.waiting, scan.tries = "more", nil, (scan.tries or 0) + 1
    end
    if GetTime() - scan.at > 20 then Finish(false, "no answer from the auction house") return end
    Send()
    if scan then C_Timer.After(1, Tick) end
end
function P.Scan(by)   -- by: your click
    local A = C_AuctionHouse
    if scan then Finish(false); if trade then trade.scanned = GetTime() end return end   -- (your click: not again in a minute)
    if not (A and A.SendBrowseQuery and A.GetBrowseResults and A.RequestMoreBrowseResults and A.HasFullBrowseResults) then
        ns.Print("This auction house can't be scanned.") return
    end
    if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then ns.Print("Open the auction house first, then scan.") return end
    if Neutral() then ns.Print("This is a goblin auction house, with prices of its own. Scan at your faction's.") return end
    scan = { by = by, want = "start", seen = 0, at = GetTime(), from = GetTime(), began = time() }
    Label()
    Tick()
end
local function Results(e, added)
    if Neutral() then return end
    local A = C_AuctionHouse
    local new = e == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" and type(added) == "table" and added or nil
    if not new then   -- (a new search: from the top)
        new = A.GetBrowseResults() or {}
        pass = {}
        if scan and scan.waiting then scan.seen = 0 end
    end
    Note(new)
    if not (scan and scan.waiting) then return end
    scan.seen, scan.at, scan.waiting, scan.tries = scan.seen + #new, GetTime(), nil, nil
    Label()
    if A.HasFullBrowseResults() then
        -- far fewer than last time: another search's answer, not the scan's. Once more from the top
        local m = Market()
        if m and tonumber(m.rows) and scan.seen < m.rows * 0.3 and not scan.again then
            scan.again, scan.want, scan.seen = true, "start", 0
            return
        end
        if scan.seen == 0 then Finish(false, "the auction house gave no listings") else Finish(true) end
        return
    end
    scan.want = "more"
    Send()
end
local function Button(f)
    btn = ns.Kit.Button(f, "Scan prices", 140, 24, function() ns.Safe("prices", P.Scan, true) end)
    btn:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -8)
    btn.fill = btn:CreateTexture(nil, "BORDER", nil, 2)
    btn.fill:SetPoint("TOPLEFT", 2, -2); btn.fill:SetPoint("BOTTOMLEFT", 2, 2)
    btn.fill:SetColorTexture(0.2, 0.6, 0.25, 0.9)
    btn.fill:Hide()
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(scan and "Click: stop" or "Read all the prices (about 40 seconds, the game may stutter)")
        local m = Market()
        if m and m.full then GameTooltip:AddLine("Last: " .. P.Age(m.full) .. " ago", 0.7, 0.7, 0.7) end
        local n = not scan and trade and trade.watch and trade.NextIn()
        if type(n) == "number" then GameTooltip:AddLine(n > 0 and ("By itself in " .. math.ceil(n / 60) .. "m") or "By itself as you close the item", 0.7, 0.7, 0.7) end
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED",
    "AUCTION_HOUSE_BROWSE_FAILURE", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" }) do pcall(ev.RegisterEvent, ev, e) end
local hooked
ev:SetScript("OnEvent", function(_, e, arg)
    ns.Safe("prices", function()
        if e == "AUCTION_HOUSE_SHOW" then
            C_Timer.After(0, function() ns.Safe("prices", function()
                if P.On() then trade.Tab() end
                P.ShowButtons()
                local first = ns.db.ahOpen or "sell"   -- (Settings: which one opens by itself)
                if P.On() and first ~= "none" and not (trade.win and trade.win:IsShown()) then P.Open(first) end
            end) end)
            if not hooked and C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then   -- (you search while it scans: yours goes first)
                hooked = true
                hooksecurefunc(C_AuctionHouse, "SendBrowseQuery", function(q)
                    if scan and not ours then Finish(false, "you searched") end
                    if trade.Query then ns.Safe("prices", trade.Query, not ours and type(q) == "table" and q.searchString or nil) end
                end)
            end
        elseif e == "AUCTION_HOUSE_CLOSED" then
            if scan then Finish(false, "the auction house closed") end
        elseif e == "AUCTION_HOUSE_BROWSE_FAILURE" then
            if scan then Finish(false, "the auction house said no") end
        elseif e == "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED" then if trade then trade.dropped = true end
        elseif e == "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" then Send(); if trade then trade.Ready() end
        elseif P.On() then
            Results(e, arg)
            if trade and trade.Found then trade.Found(e, arg) end
            if trade and trade.Snipes then trade.Snipes(e, arg) end
            if trade and trade.Answered and not (scan and scan.waiting) then trade.Answered() end
        end
    end)
end)

-- ---------------------------------------------------------------- the tooltip
function P.Age(t)
    local s = math.max(0, time() - (tonumber(t) or 0))
    if s < 3600 then return math.max(1, math.floor(s / 60)) .. "m" end
    if s < 86400 then return math.floor(s / 3600) .. "h" end
    return math.floor(s / 86400) .. "d"
end
-- bound to you (or it will be as you loot it), or a quest's: no auction house for it
local NOT_SOLD = {}
for _, s in ipairs({ ITEM_SOULBOUND or false, ITEM_BIND_ON_PICKUP or false, ITEM_BIND_QUEST or false, ITEM_ACCOUNTBOUND or false,
    ITEM_BIND_TO_ACCOUNT or false, ITEM_CONJURED or false }) do if s then NOT_SOLD[s] = true end end
local function Bound(data)
    for _, l in ipairs(type(data.lines) == "table" and data.lines or {}) do
        local s = Plain(l.leftText)
        if type(s) == "string" and NOT_SOLD[s] then return true end
    end
    return false
end
-- what the quests in your log want: an item's name -> { how many, the quest }. By name: the game gives no item with
-- an objective ("3/10 Clam Meat"). Kept until you hand it in; read again only after your quest log changed.
local wants
local function Fold(t) return (t:lower():gsub("\226\128[\152\153]", "'"):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")) end
local function Wants()
    if wants then return wants end
    local C, out = C_QuestLog, {}
    if not (C and C.GetNumQuestLogEntries and C.GetInfo and C.GetQuestObjectives) then return out end
    for i = 1, tonumber(Call(C.GetNumQuestLogEntries)) or 0 do
        local info = Call(C.GetInfo, i)
        local id = type(info) == "table" and not Plain(info.isHeader) and tonumber(Plain(info.questID))
        local list = id and Call(C.GetQuestObjectives, id)
        for _, o in ipairs(type(list) == "table" and list or {}) do
            local t, kind = Plain(o.text), Plain(o.type)
            if type(t) == "string" and (kind == nil or kind == "item") then
                local name = Fold((t:gsub("%d+%s*/%s*%d+", ""):gsub("%s*:%s*$", ""):gsub("^%s*:%s*", ""):gsub("%s*:%s*$", "")))
                if name ~= "" then
                    local w = out[name] or { 0, Plain(info.title) or "a quest" }
                    w[1] = w[1] + (tonumber(Plain(o.numRequired)) or tonumber(t:match("/%s*(%d+)")) or 1)
                    out[name] = w
                end
            end
        end
    end
    wants = out
    return out
end
-- how many your quests want of it (0: none), which quest, and whether it's a quest's kind of item at all
function P.Quest(id, name)
    if not name then name = Call((C_Item and C_Item.GetItemInfo) or GetItemInfo, id) end
    local w = type(name) == "string" and Wants()[Fold(name)] or nil
    local ok, _, _, _, _, _, class = pcall((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
    return w and w[1] or 0, w and w[2] or nil, ok and tonumber(Plain(class)) == 12
end
local qe = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN" }) do pcall(qe.RegisterEvent, qe, e) end
qe:SetScript("OnEvent", function() wants = nil end)
-- what you never sell (a mining pick, a fishing pole …): right-click in Sell, db.ahKeep = { [item ID] = true }
function P.Kept(id) return id ~= nil and ns.db ~= nil and type(ns.db.ahKeep) == "table" and ns.db.ahKeep[id] == true end
-- which pays you most: "ah", "vendor" or nil (only one known: that one, when it's all there is)
function P.Best(vendor, ah)
    if not ah then return nil end
    if vendor <= 0 or ah * (1 - CUT) >= vendor * MARGIN then return "ah" end
    return "vendor"
end
-- food that gives XP from kills, while you can still level
function P.XPFood(id)
    if not (ns.IsXPFood and ns.MaxLevel) or (tonumber(Call(UnitLevel, "player")) or 0) >= ns.MaxLevel() then return false end
    local ok, yes = pcall(ns.IsXPFood, id)
    return ok and yes and true or false
end
-- is the mouse over something for sale: in the auction house's window (not our Sell: that's your own); and what the
-- game's own row under it costs each (nil: not on such a row)
local function Buying(tip)
    local o, price = tip.GetOwner and tip:GetOwner(), nil
    for _ = 1, 15 do
        if type(o) ~= "table" or not o.GetParent then return false end
        if trade and o == trade.win then return trade.mode ~= "sell" end
        if o == AuctionHouseFrame then return true, price end
        if not price then
            local row = o.rowData
            if type(row) ~= "table" and type(o.GetRowData) == "function" then row = Call(o.GetRowData, o) end
            if type(row) == "table" then
                price = tonumber(Plain(row.unitPrice)) or tonumber(Plain(row.buyoutAmount)) or tonumber(Plain(row.minPrice))
                if price and price <= 0 then price = nil end
            end
        end
        o = o:GetParent()
    end
    return false
end
-- what it went for the last 24 hours: the lowest, the highest, the middle one, how many looks
function P.Today(id)
    if not Market() then return nil end
    local from, t = (time() - 1767225600) / 60 - 1440, {}
    for _, e in ipairs(P.Looks(id)) do
        if e[1] >= from then t[#t + 1] = e[2] end
    end
    if #t == 0 then return nil end
    table.sort(t)
    return t[1], t[#t], t[math.ceil(#t / 2)], #t
end
local function Lines(tip, data)
    if not P.On() or (tip ~= GameTooltip and tip ~= ItemRefTooltip) or type(data) ~= "table" then return end
    local id = tonumber(Plain(data.id))
    if not id then return end
    local vendor = ns.Journal and ns.Journal.SellPrice and ns.Journal.SellPrice(id) or 0
    local ah, n, at, bound = nil, nil, nil, Bound(data)
    if not bound then ah, n, at = P.Get(id) end
    if P.XPFood(id) then tip:AddLine("XP FOOD", 0.75, 0.5, 1); tip:Show() end
    if bound then return end   -- (the game says it itself)
    local need, quest, kind = P.Quest(id)
    if need > 0 then
        tip:AddDoubleLine("QUEST: KEEP " .. need, quest, 1, 0.5, 0.15, 1, 1, 1)
        if (tonumber(Call((C_Item and C_Item.GetItemCount) or GetItemCount, id)) or 0) <= need then tip:Show() return end   -- (more than that: where to sell the rest)
    elseif kind then tip:AddLine("QUEST ITEM", 1, 0.5, 0.15) end
    local buying, row = Buying(tip)
    if not ah and not row then   -- (the vendor's price is the game's own line)
        if need > 0 or kind then tip:Show() end
        return
    end
    if buying then   -- (the price is in the list: whether it's a good one – that row's own price, not the lowest of its kind)
        local ok, _, _, _, _, _, class = pcall((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
        class = ok and tonumber(Plain(class))
        local gear = class == 2 or class == 4   -- ("of the Monkey", "of Healing": one item ID, so what's kept is the cheapest of them all)
        local price = row or not gear and ah or nil
        if not price then return end
        local usual, days = P.Usual(id)
        local word = "normally "
        if gear or days < 2 then usual = nil end
        local lo, hi, mid, looks
        if row and not gear then lo, hi, mid, looks = P.Today(id) end
        if not usual and looks and looks >= 3 then usual, word = mid, "normal today: " end   -- (no days to go by yet: today's looks)
        if vendor > price then tip:AddDoubleLine("GOOD PRICE: a vendor pays more", ns.Money(vendor), 0.25, 1, 0.25, 1, 1, 1)
        elseif usual and price <= usual * 0.85 then tip:AddDoubleLine("GOOD PRICE", word .. ns.Money(usual), 0.25, 1, 0.25, 1, 1, 1)
        elseif usual and price >= usual * 1.25 then tip:AddDoubleLine("EXPENSIVE", word .. ns.Money(usual), 1, 0.5, 0.3, 1, 1, 1)
        elseif not row then return
        elseif usual then tip:AddDoubleLine("OK PRICE", word .. ns.Money(usual), 1, 0.82, 0, 1, 1, 1)
        elseif vendor > 0 then tip:AddDoubleLine("Usual price not known", "a vendor pays " .. ns.Money(vendor), 0.7, 0.7, 0.7, 1, 1, 1)
        else tip:AddLine("Usual price not known", 0.7, 0.7, 0.7) end
        if looks and looks > 1 then
            tip:AddDoubleLine("Last 24 hours", lo == hi and ns.Money(lo) or ns.Money(lo) .. " - " .. ns.Money(hi), 0.7, 0.7, 0.7, 1, 1, 1)
        end
        tip:Show()
        return
    end
    local when = " |cffffffff(" .. P.Age(at) .. " ago" .. (n <= 2 and (", only " .. n .. " listed") or "") .. ")|r"
    if (tonumber(Call((C_Item and C_Item.GetItemCount) or GetItemCount, id)) or 0) == 0 then   -- (not yours to sell: just the price)
        tip:AddDoubleLine("AH price", ns.Money(ah) .. when, 1, 0.82, 0, 1, 1, 1)
    elseif P.Best(vendor, ah) == "ah" then tip:AddDoubleLine("SELL ON AH", ns.Money(ah) .. when, 0.25, 1, 0.25, 1, 1, 1)
    else tip:AddDoubleLine("VENDOR", "AH " .. ns.Money(ah) .. when, 1, 0.82, 0, 0.7, 0.7, 0.7) end
    tip:Show()
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data) ns.Safe("prices", Lines, tip, data) end)
end
function P.Set(v)
    ns.db.priceTips = v
    if not v and scan then Finish(false) end
    P.ShowButtons()
end
function P.ShowButtons()
    if trade and trade.tab then trade.tab:SetShown(P.On()) end
    if not P.On() and trade and trade.win then trade.win:Hide() end
end

-- ---------------------------------------------------------------- Buy and Sell
-- A page over the auction house's own, on a tab beside the game's (those are as they were). Sell: what's in your bags, the most valuable first; pick one, its price is asked
-- for again right then, and the button says what it's put up for (1c under the lowest; as your own when that's the
-- lowest). Buy: what you've ticked for the bar and what you open in the auction house; pick how many, the game says
-- what they cost, and the button buys them for that.
(function()
    local K = ns.Kit
    local T = { sel = nil }
    trade = T
    local ROWH, PAD = 32, 14
    local ROWS, LW = 12, 440        -- (the list's rows and width: from the auction house's size, as it's built)
    local RW, IW = 290, 270         -- (the one picked, on the right: its card and what's inside)
    local HOURS = { 2, 8, 24 }      -- (Forever's: the game's 1, 2 and 3)
    local function Long() local v = tonumber(ns.db.ahLong) return v and HOURS[v] and v or 3 end
    local FRESH = 60                -- a price older than this is asked for again before it's put up
    local A = C_AuctionHouse
    local function Coins(c) return ns.Money(c) end
    local function Say(t, r, g, b) if T.win then
        T.win.note:ClearAllPoints(); T.win.note:SetPoint("TOPLEFT", 10, T.sel and -178 or -14)   -- (nothing picked: at the top)
        T.win.note:SetText(t or ""); T.win.note:SetTextColor(r or 0.75, g or 0.75, b or 0.75) end end
    local function Idle() return not (A.IsThrottledMessageSystemReady and Call(A.IsThrottledMessageSystemReady) == false) end
    local function Loc(bag, slot) return ItemLocation:CreateFromBagAndSlot(bag, slot) end

    -- ------------------------------ the lists
    local deals = {}   -- (what Deals found: filled in further down)
    -- what a deal must bring to be shown: so much in all (20 of it at most), and so much of what you pay (ahGain, ahPct), and cost no more than ahMax
    local function MinGain() return tonumber(ns.db.ahGain) or 500 end
    local function MinPct() return tonumber(ns.db.ahPct) or 30 end
    -- what one brings: a vendor's price, or its usual price here less the 5%
    local function Net(why, worth) return why == "vendor" and worth or math.floor(worth * (1 - CUT)) end
    local function Pays(gain, price) return gain > 0 and gain * 100 >= price * MinPct() end
    local function MaxPrice() return tonumber(ns.db.ahMax) or 0 end   -- (for one; 0: no limit)
    local function Worth(d) return (MaxPrice() == 0 or d.ah <= MaxPrice()) and d.sort >= MinGain() and Pays(d.gain, d.ah) end
    local function GoodDeals()
        local out = {}
        for _, d in ipairs(deals) do if Worth(d) then out[#out + 1] = d end end
        return out
    end
    local function BagList()
        local by, out = {}, {}
        for bag = 0, tonumber(NUM_TOTAL_EQUIPPED_BAG_SLOTS) or 5 do
            for slot = 1, Call(C_Container.GetContainerNumSlots, bag) or 0 do
                local i = Call(C_Container.GetContainerItemInfo, bag, slot)
                local id = type(i) == "table" and tonumber(Plain(i.itemID))
                if id and not i.isBound then
                    local ok, valid = pcall(A.IsSellItemValid or function() return true end, Loc(bag, slot), false)
                    if ok and valid ~= false then
                        local link = Plain(i.hyperlink)
                        local key = link and link:match("item:[%-%d:]+") or id
                        local x = by[key]
                        if not x then
                            x = { id = id, name = link and link:match("%[(.-)%]") or ("Item " .. id), link = link, icon = i.iconFileID,
                                bag = bag, slot = slot, count = 0, vendor = ns.Journal.SellPrice(id) or 0, ah = P.Get(id) }
                            x.best = P.Best(x.vendor, x.ah)
                            by[key] = x; out[#out + 1] = x
                        end
                        x.count = x.count + (tonumber(Plain(i.stackCount)) or 1)
                    end
                end
            end
        end
        for _, x in ipairs(out) do
            x.need, x.quest, x.kind = P.Quest(x.id, x.name)
            x.xp = P.XPFood(x.id)
            x.keep = P.Kept(x.id)
            x.free = x.keep and 0 or math.max(0, x.count - x.need)   -- (your quests' stay, and what you never sell)
        end
        for _, x in ipairs(out) do   -- the auction house's first, then those without a price, the vendor's last
            x.sort = x.keep and -3 or (x.free == 0 or x.kind) and -2 or x.best == "ah" and x.ah * x.free + 1 or (x.best == nil and 0 or -1)
        end
        table.sort(out, function(a, b) if a.sort ~= b.sort then return a.sort > b.sort end return a.name < b.name end)
        return out
    end
    -- Sell's filter (T.only; nil: all of it), by the game's own class of the item
    local ONLY = { { nil, "All", 34 }, { "use", "Consumes", 72 }, { "mats", "Mats", 44 }, { "gear", "Gear", 44 }, { "other", "Other", 48 } }
    local SORT = { [0] = "use", [2] = "gear", [4] = "gear", [3] = "mats", [5] = "mats", [7] = "mats" }
    local function SortOf(id)
        local ok, _, _, _, _, _, class = pcall((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
        return SORT[ok and tonumber(Plain(class)) or -1] or "other"
    end
    local function SellList()
        local all = BagList()
        if not T.only then return all end
        local out = {}
        for _, x in ipairs(all) do if SortOf(x.id) == T.only then out[#out + 1] = x end end
        return out
    end
    -- what you searched for (in the window's own field or the auction house's): the listings, as they come
    function T.Query(text)
        T.query = type(text) == "string" and text ~= "" and text or nil
        T.found = nil
        if T.query and T.mode == "sell" and T.win and T.win:IsShown() then T.mode, T.sel, T.said, T.deals = "buy", nil, nil, nil end   -- (Shift-click on an XP boost)
        if T.win and T.mode == "buy" then
            if T.query and not T.win.find:HasFocus() then T.win.find:SetText(T.query) end
            T.top = 0
            T.Paint()
        end
    end
    function T.Found(e, added)
        if not T.query or scan or T.mode ~= "buy" then return end
        local list
        if e == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" and type(added) == "table" then list = added
        else list = Call(A.GetBrowseResults) or {}; T.found = nil end
        T.found, T.more = T.found or {}, nil
        T.full = Call(A.HasFullBrowseResults) ~= false
        for _, x in ipairs(list) do
            local id = type(x.itemKey) == "table" and tonumber(Plain(x.itemKey.itemID))
            if id then T.found[#T.found + 1] = { id = id, key = x.itemKey, ah = tonumber(Plain(x.minPrice)), listed = tonumber(Plain(x.totalQuantity)) } end
        end
        T.Paint()
    end
    -- its name and icon (the game may have to fetch them first: painted again as they come)
    local function Named(x)
        if x.name then return end
        T.names = T.names or {}   -- (told once: kept, however often the list is made anew)
        local k = x.key
        local id = type(k) == "table" and table.concat({ tostring(Plain(k.itemID)), tostring(Plain(k.itemLevel)), tostring(Plain(k.itemSuffix)), tostring(Plain(k.battlePetSpeciesID)) }, ":") or "i" .. tostring(x.id)
        local was = T.names[id]
        if was then x.name, x.icon = was[1], x.icon or was[2] return end
        local i = k and Call(A.GetItemKeyInfo, k)
        if type(i) == "table" then x.name, x.icon = Plain(i.itemName), Plain(i.iconFileID) or x.icon end
        if not x.name and x.id then x.name, x.icon = ns.ItemName(x.id, nil), x.icon or ns.ItemIcon(x.id) end
        if x.name then T.names[id] = { x.name, x.icon } end
    end
    -- your favourites: { name, icon, key } by the item (and its "of the …": its own each)
    local function FavKey(x)
        local suffix = type(x.key) == "table" and tonumber(Plain(x.key.itemSuffix)) or 0
        return suffix ~= 0 and (x.id .. ":" .. suffix) or tostring(x.id)
    end
    local function Favs()
        if type(ns.db.ahFavs) ~= "table" then ns.db.ahFavs = {} end
        return ns.db.ahFavs
    end
    -- its page on wowfah.com (a price history of Forever's auction houses): your region, kind of realm and faction in the
    -- link. An addon can't open a browser or fill the clipboard: the link comes up marked, to copy.
    function T.WebLink(id)
        local where = ({ "us", "kr", "eu", "tw" })[tonumber(Call(GetCurrentRegion)) or 0]
        local R, E = C_GameRules and C_GameRules.IsGameRuleActive, Enum and Enum.GameRule
        local side = Call(UnitFactionGroup, "player")
        side = Neutral() and "blackwater" or side == "Alliance" and "alliance" or side == "Horde" and "horde" or nil
        if not (where and side and R and E and E.PvPRuleset and E.RPRuleset) then return "https://wowfah.com/item/" .. id end
        local pvp, rp = Call(R, E.PvPRuleset) == true, Call(R, E.RPRuleset) == true
        local kind = pvp and rp and "rp-pvp" or pvp and "pvp" or rp and "rp" or "normal"
        return ("https://wowfah.com/%s/%s/%s/item/%d"):format(where, kind, side, id)
    end
    function T.Web(x)
        if not (x and x.id and ns.Whispers and ns.Whispers.Copy) then return end
        local link = T.WebLink(x.id)
        if ns.db.ahWeb and ns.OpenWeb then   -- (/wx web: the bridge opens it. Twice in a moment: once)
            if GetTime() - (T.webAt or -10) < 2 then return end
            T.webAt = GetTime()
            if ns.OpenWeb(link:gsub("^https://wowfah%.com/", ""), function() T.WebBox(link) end) then return end
        end
        T.WebBox(link)
    end
    function T.WebBox(link)
        local mac = IsMacClient and Call(IsMacClient)
        local c = ns.Whispers.Copy(link, "Price history on wowfah.com: " .. (mac and "Cmd+C" or "Ctrl+C") .. " copies the link, then paste it in your browser")
        if c then c:SetSize(520, 120) end
    end
    function P.Fav(x)   -- on or off
        local all, k = Favs(), FavKey(x)
        if all[k] then all[k] = nil
        else
            local key = type(x.key) == "table" and {} or nil
            if key then for n, v in pairs(x.key) do key[n] = Plain(v) end end
            all[k] = { id = x.id, name = x.name or ns.ItemName(x.id, "Item " .. x.id), icon = x.icon, key = key }
        end
        T.Paint()
    end
    local function FavList()
        local out = {}
        for k, e in pairs(Favs()) do
            local own = k:find(":", 1, true)   -- (a price kept by the item alone isn't this one's)
            out[#out + 1] = { id = e.id, name = e.name, icon = e.icon or ns.ItemIcon(e.id), key = e.key, ah = not own and P.Get(e.id) or nil,
                count = tonumber(Call((C_Item and C_Item.GetItemCount) or GetItemCount, e.id)) or 0 }
        end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out
    end
    -- what you've bought (stacks of things: herbs, potions …; here or in the game's own list), the newest first, and how
    -- many of it are still in the mail: counted down as more of it comes into your bags
    local function Mine(key)
        if type(ns.db[key]) ~= "table" then ns.db[key] = {} end
        local me = ns.CharKey()
        if type(ns.db[key][me]) ~= "table" then ns.db[key][me] = {} end
        return ns.db[key][me]
    end
    local function Have(id) return tonumber(Call((C_Item and C_Item.GetItemCount) or GetItemCount, id)) or 0 end
    -- Snipe: { [FavKey] = { id, name, icon, key, max = the most you pay for one } }; hits: those for sale for that or
    -- less as last read ({ price, listed, key, at }). Read from whatever comes in (a scan, Sell's prices), and asked for
    -- by themselves every six seconds while Deals watches.
    local hits, told = {}, {}
    local function SnipeSet()
        if type(ns.db.ahSnipe) ~= "table" then ns.db.ahSnipe = {} end
        return ns.db.ahSnipe
    end
    local function InMail(id) local e = Mine("ahMail")[id] return e and e.n or 0 end
    local function Bought(id, n, total)
        local log, mail = Mine("ahLog"), Mine("ahMail")
        table.insert(log, 1, { id = id, name = ns.ItemName(id, "Item " .. id), n = n, total = total, t = time() })
        while #log > 50 do table.remove(log) end
        local e = mail[id] or { n = 0 }
        e.n, e.had, e.t = e.n + n, Have(id), time()
        mail[id] = e
        T.Won(ns.ItemName(id, "Item " .. id), n, total, id)
    end
    -- You won an auction (bought it, or your bid held): a small box, a line in chat and a sound. What's bought in one
    -- go is told by Bought, with its price; the game's own word on it (a bid won, too) only when that didn't come.
    local won = {}
    -- the box: the battleground queue's look – the item's picture, what and how many, the price on the right, a thin line
    -- that runs out. Drag it anywhere (kept); a right-click puts it back at the top of the screen. The mouse on it: it stays.
    local SHOW = 6   -- (seconds)
    local function PlaceCard(c)
        local p = ns.db.ahWonPoint
        c:ClearAllPoints()
        if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) then c:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", p[1], p[2])
        else c:SetPoint("TOP", UIParent, "TOP", 0, -180) end
    end
    local function BuildCard()
        local c = CreateFrame("Frame", "WatchXAuctionWon", UIParent)
        c:Hide()
        c:SetSize(260, 52)
        c:SetFrameStrata("DIALOG")
        c:SetClampedToScreen(true)
        K.Flat(c)
        if ns.PanelAlpha then ns.PanelAlpha(c, 0.8) end   -- (over the world and the chat: its words must read)
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetSize(32, 32); c.icon:SetPoint("TOPLEFT", 9, -8); c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local function Word(weight, size, y, justify)
            local t = c:CreateFontString(nil, "OVERLAY")
            ns.Font(t, weight, size)
            t.wxFont = true
            t:SetJustifyH(justify); t:SetWordWrap(false)
            t:SetPoint(justify == "RIGHT" and "TOPRIGHT" or "TOPLEFT", justify == "RIGHT" and -10 or 50, y)
            t:SetShadowColor(0, 0, 0, 0.9); t:SetShadowOffset(1, -1)
            return t
        end
        c.name, c.sub = Word("semibold", 14, -9, "LEFT"), Word("medium", 11, -27, "LEFT")
        c.price, c.each = Word("semibold", 14, -9, "RIGHT"), Word("medium", 11, -27, "RIGHT")
        c.sub:SetTextColor(0.25, 1, 0.25); c.sub:SetText("Auction won, in your mail")
        c.each:SetTextColor(0.8, 0.8, 0.8)
        c.line = c:CreateTexture(nil, "ARTWORK")
        c.line:SetHeight(2); c.line:SetPoint("BOTTOMLEFT", 9, 5); c.line:SetColorTexture(0.25, 1, 0.25, 0.85)
        c:EnableMouse(true); c:SetMovable(true); c:RegisterForDrag("LeftButton")
        c:SetScript("OnDragStart", c.StartMoving)
        c:SetScript("OnDragStop", function(self)
            self:StopMovingOrSizing()
            local left, top = self:GetLeft(), self:GetTop()
            if left and top then ns.db.ahWonPoint = { left, top } end
            PlaceCard(self)
        end)
        c:SetScript("OnMouseUp", function(self, button) if button == "RightButton" then ns.db.ahWonPoint = nil; PlaceCard(self) end end)
        c:SetScript("OnUpdate", function(self, dt)   -- (only while it shows)
            if self:IsMouseOver() then self.left = math.max(self.left, 2) else self.left = self.left - dt end
            if self.left <= 0 then self:Hide() return end
            self.line:SetWidth(math.max(1, (self:GetWidth() - 18) * math.min(1, self.left / SHOW)))
            self:SetAlpha(math.min(1, self.left / 0.5))
        end)
        PlaceCard(c)
        return c
    end
    function T.WonCard(name, n, total, id)
        local c = T.card or BuildCard()
        T.card = c
        n = n or 1
        c.icon:SetTexture(id and ns.ItemIcon(id) or "Interface\\Icons\\INV_Misc_Coin_01")
        local J = ns.Journal
        local q = id and J and J.Quality(id)
        c.name:SetText((n > 1 and (n .. " ") or "") .. (q and J.QualityHex(q) or "|cffffffff") .. name .. "|r")
        c.price:SetText(total and Coins(total) or "")
        c.each:SetText(total and n > 1 and (Coins(math.floor(total / n + 0.5)) .. " each") or "")
        local function W(t) return tonumber(t:GetStringWidth()) or 0 end
        c:SetWidth(math.max(240, math.ceil(50 + math.max(W(c.name), W(c.sub)) + 22 + math.max(W(c.price), W(c.each)) + 10)))
        c.left = SHOW
        c:SetAlpha(1)
        c:Show()
    end
    function T.Won(name, n, total, id)
        won[name:lower()] = GetTime()
        if T.mute then return end   -- (one of several: told once, when they're all bought)
        local msg = "Auction won: " .. ((n or 1) > 1 and (n .. " ") or "") .. name .. (total and (" for " .. Coins(total)) or "") .. "!"
        ns.Print("|cff40ff40" .. msg .. "|r It's in your mail.")
        T.WonCard(name, n, total, id)
        if ns.db.sound ~= false then pcall(PlaySound, SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE or 878, "Master") end
    end
    local we, pattern = CreateFrame("Frame"), nil
    for _, e in ipairs({ "CHAT_MSG_SYSTEM", "AUCTION_HOUSE_SHOW_COMMODITY_WON_NOTIFICATION" }) do pcall(we.RegisterEvent, we, e) end
    we:SetScript("OnEvent", function(_, e, a, b)
        if not (ns.db and P.On()) then return end
        local name, n = Plain(a), nil
        if type(name) ~= "string" then return end
        if e == "CHAT_MSG_SYSTEM" then
            if not pattern then   -- ("You won an auction for %s", in the game's language)
                local t = type(ERR_AUCTION_WON_S) == "string" and ERR_AUCTION_WON_S or "You won an auction for %s"
                pattern = "^" .. t:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$"
            end
            name = name:match(pattern)
            if not name then return end
            name = name:match("%[(.-)%]") or name
        else n = tonumber(Plain(b)) end
        name = name:gsub("%s*%(%d+%)$", "")
        C_Timer.After(1.5, function()
            if GetTime() - (won[name:lower()] or -100) > 10 then ns.Safe("prices", T.Won, name, n) end
        end)
    end)
    local function MailCame()
        if GetTime() - (T.inAt or GetTime()) < 15 then return end   -- (just logged in: your bags are still being read)
        local mail = Mine("ahMail")
        for id, e in pairs(mail) do
            local now = Have(id)
            if now > e.had then e.n = e.n - (now - e.had) end
            e.had = now
            if e.n <= 0 or time() - e.t > 30 * 86400 then mail[id] = nil end
        end
    end
    local function BoughtList()
        local out = {}
        for _, e in ipairs(Mine("ahLog")) do
            out[#out + 1] = { id = e.id, name = e.name, icon = ns.ItemIcon(e.id), n = e.n, when = P.Age(e.t) .. " ago", ah = e.total and math.floor(e.total / e.n + 0.5) }
        end
        return out
    end
    local function SnipeList()
        local out = {}
        for _, e in pairs(SnipeSet()) do
            out[#out + 1] = { id = e.id, name = e.name, icon = e.icon or ns.ItemIcon(e.id), key = e.key, max = e.max, ah = P.Get(e.id) }
        end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out
    end
    local function HitList()
        local out = {}
        for k, h in pairs(hits) do
            local e = SnipeSet()[k]
            if e and h.price <= e.max then
                out[#out + 1] = { id = e.id, name = e.name, icon = e.icon or ns.ItemIcon(e.id), key = h.key, ah = h.price, listed = h.listed, why = "snipe", worth = e.max }
            end
        end
        table.sort(out, function(a, b) return a.name < b.name end)
        return out
    end
    local function Plainly(c)   -- (for the phone: letters, no coins)
        local g, s, b = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
        return ((g > 0 and g .. "g " or "") .. (s > 0 and s .. "s " or "") .. ((b > 0 or c == 0) and b .. "c" or "")):gsub("%s+$", "")
    end
    function T.Snipes(e, added)   -- each answer of the auction house: is something on the list in it?
        local set = SnipeSet()
        if not next(set) or Neutral() then return end
        local list = e == "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" and type(added) == "table" and added or Call(A.GetBrowseResults) or {}
        local best = {}
        for _, x in ipairs(list) do
            local id = type(x.itemKey) == "table" and tonumber(Plain(x.itemKey.itemID))
            local price = tonumber(Plain(x.minPrice))
            local k = id and FavKey({ id = id, key = x.itemKey })
            if k and set[k] and price and price > 0 and (not best[k] or price < best[k].price) then
                best[k] = { price = price, listed = tonumber(Plain(x.totalQuantity)) or 1, key = x.itemKey, at = time() }
            end
        end
        local new, seen
        for k, b in pairs(best) do
            seen = true
            if b.price <= set[k].max then
                local t = told[k]
                if not hits[k] and not (t and t.price <= b.price and GetTime() - t.at < 120) or t and b.price < t.price then
                    told[k] = { price = b.price, at = GetTime() }
                    new = new or k
                    local name, each = set[k].name, (Plainly(b.price))
                    ns.Alert("SNIPE", name, name .. " for " .. each .. " in the auction house!",
                        name .. " " .. each .. ", " .. b.listed .. " for sale")
                end
                hits[k] = b
            else hits[k] = nil end
        end
        if seen and T.deals then T.Paint() end
        if new then T.Open(new) end
    end
    function T.Open(k)   -- one came while Deals watches and nothing else is picked: opened, ready to buy
        if not (T.deals and T.watch and T.win and T.win:IsShown()) or T.sel or T.bid or T.buying then return end
        for _, x in ipairs(T.deals and HitList() or {}) do
            if FavKey(x) == k then P.Pick(x); if T.sel then T.sel.auto = true end return end
        end
    end
    function T.SnipeCheck()
        if not A.SearchForItemKeys or scan or T.keys or T.asking or Neutral() then return end
        local keys = {}
        for _, e in pairs(SnipeSet()) do
            local k = type(e.key) == "table" and e.key or Call(A.MakeItemKey, e.id)
            if type(k) == "table" then
                if #keys == 0 or #keys[#keys] >= 50 then keys[#keys + 1] = {} end
                table.insert(keys[#keys], k)
            end
        end
        T.sniped = GetTime()
        if #keys > 0 then T.keys = keys; T.Ready() end
    end
    function T.Snipe(x, max)   -- on the list for that much (copper), or off it (nil)
        local k = FavKey(x)
        hits[k], told[k] = nil, nil
        if not max then SnipeSet()[k] = nil
        else
            local key = type(x.key) == "table" and {} or nil
            if key then for n, v in pairs(x.key) do key[n] = Plain(v) end end
            SnipeSet()[k] = { id = x.id, name = x.name or ns.ItemName(x.id, "Item " .. x.id), icon = x.icon, key = key, max = max }
        end
        T.Paint()
    end
    -- under the chart, for the one picked: "Snipe at [gold] [silver] [copper]" and its button
    local function SnipeBox(d)
        local c = CreateFrame("Frame", nil, d)
        c:SetSize(IW, 22); c:SetPoint("BOTTOMLEFT", 10, 74)
        c.label = T.Text(c, "GameFontDisableSmall")
        c.label:SetPoint("LEFT", 0, 0); c.label:SetText("Snipe at")
        local box, after = {}, c.label
        for i, w in ipairs({ 42, 28, 28 }) do   -- gold, silver, copper
            local e = CreateFrame("EditBox", nil, c)
            e:SetSize(w, 20); e:SetPoint("LEFT", after, "RIGHT", i == 1 and 6 or 5, 0)
            ns.Panel(e, 5, ns.C.btn, ns.C.btnEdge, 1)
            e:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
            e:SetTextColor(1, 0.82, 0); e:SetTextInsets(2, 2, 0, 0); e:SetJustifyH("CENTER")
            e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(i == 1 and 5 or 2)
            local coin = T.Text(c, "GameFontDisableSmall")
            coin:SetPoint("LEFT", e, "RIGHT", 1, 0); coin:SetText(T.COIN[i])
            box[i], after = e, coin
        end
        local function Fill(v)   -- (copper; nil: empty)
            local n = v and { math.floor(v / 10000), math.floor(v / 100) % 100, v % 100 }
            for i, e in ipairs(box) do e:ClearFocus(); e:SetText(n and n[i] > 0 and tostring(n[i]) or "") end
        end
        local function Typed()   -- copper; nil: nothing
            local v = 0
            for i, e in ipairs(box) do v = v + (tonumber(e:GetText()) or 0) * (i == 1 and 10000 or i == 2 and 100 or 1) end
            return v > 0 and v or nil
        end
        local function Label()
            local on = T.sel and SnipeSet()[FavKey(T.sel)]
            c.go:SetText(on and (not Typed() or Typed() == on.max) and "|cffff8060Remove|r" or on and "Change" or "Snipe")
        end
        local function Done()
            local s, v = T.sel, Typed()
            for _, e in ipairs(box) do e:ClearFocus() end
            if not s then return end
            local on = SnipeSet()[FavKey(s)]
            if on and (not v or v == on.max) then T.Snipe(s, nil); Fill(nil); Say("Off your snipe list.")
            elseif v then
                T.Snipe(s, v)
                Say("On your snipe list. Watch in Deals looks for it.", 0.25, 1, 0.25)
            else Say("Type the most you'd pay for one: gold, silver and copper.", 1, 0.82, 0) end
            Label()
        end
        c.go = K.Button(c, "Snipe", 62, 20, function() ns.Safe("prices", Done) end)
        c.go:SetPoint("RIGHT", 0, 0)
        for i, e in ipairs(box) do
            e:SetScript("OnTextChanged", Label)
            e:SetScript("OnEscapePressed", e.ClearFocus)
            e:SetScript("OnEnterPressed", function() ns.Safe("prices", Done) end)
            e:SetScript("OnTabPressed", function() box[i % 3 + 1]:SetFocus() end)
            e:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
            e:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0) end)
        end
        function c.Set(s)   -- (its price filled in once, as it's picked)
            c:SetShown(s ~= nil and s.mode == "buy")
            if c.s == s then return end
            c.s = s
            local on = s and SnipeSet()[FavKey(s)]
            Fill(on and on.max)
            Label()
        end
        return c
    end
    -- Buy's list: your favourites, what your class uses at your level, or what you've bought
    local function BuyTab() return ns.db.ahList or (next(Favs()) and "favs" or "use") end
    local function NeedList()
        if T.query then return T.found or {} end
        if T.deals then   -- (your own first)
            local out = HitList()
            for _, d in ipairs(GoodDeals()) do out[#out + 1] = d end
            return out
        end
        if BuyTab() == "favs" then return FavList() end
        if BuyTab() == "log" then return BoughtList() end
        if BuyTab() == "snipe" then return SnipeList() end
        local out, seen = {}, {}
        for _, x in ipairs(ns.Consumables and ns.Consumables.BuyList() or {}) do
            if not seen[x.id] then
                seen[x.id] = true
                out[#out + 1] = { id = x.id, name = x.name, icon = ns.ItemIcon(x.id), count = x.count, ah = P.Get(x.id) }
            end
        end
        local s = T.sel   -- (one opened in the game's own list: here too, first; one of these stays at its place)
        if s and s.mode == "buy" and not seen[s.id] then table.insert(out, 1, s) end
        return out
    end

    -- Deals: for sale for less than it brings. "vendor": under what a vendor pays (sure: buy it, sell it to him).
    -- "resell": under its usual price here (not gear: each is its own), what's left after the 5%. From what was read since you logged in. A few hundred at a time, so the game doesn't stutter;
    -- an item the game hasn't loaded yet (no vendor price) is asked for and looked at again.
    local Drop
    local known, round = {}, 0
    -- the usual price: the middle one of the days before today; not two of them yet: of the last 24 hours, when it was
    -- looked at four times or more over an hour: the middle one by how long each lasted, so a short jump doesn't count
    -- (the last look isn't in it: that's the price now); then also true
    -- rough: for Sell, where nothing is bought on it: three looks over half an hour will do
    local function Work(id, rough)
        local usual, days = P.Usual(id)
        if usual and days >= 2 then return usual end
        local now, t, all, last = math.floor((time() - 1767225600) / 60), {}, 0, nil
        for _, l in ipairs(P.Looks(id)) do
            if now - l[1] <= 1440 then
                if last then
                    t[#t + 1] = { last[2], l[1] - last[1] }   -- (a price, and how long it lasted)
                    all = all + l[1] - last[1]
                end
                last = l
            end
        end
        if #t < (rough and 2 or 4) or all < (rough and 30 or 60) then return nil end
        table.sort(t, function(a, b) return a[1] < b[1] end)
        local sum = 0
        for _, e in ipairs(t) do
            sum = sum + e[2]
            if sum * 2 >= all then return e[1], true end
        end
    end
    -- worked out once for each item, and again when something new was seen of it (or half an hour later)
    local kept = { [true] = {}, [false] = {} }
    local function UsualNow(id, rough)
        local m, by, now = Market(), kept[rough == true], GetTime()
        local d, h, e = m and m.d[id], m and m.h[id], by[id]
        if e and e.d == d and e.h == h and now - e.t < 1800 then return e.usual, e.today end
        local usual, today = Work(id, rough)
        if e then e.d, e.h, e.t, e.usual, e.today = d, h, now, usual, today
        else by[id] = { d = d, h = h, t = now, usual = usual, today = today } end
        return usual, today
    end
    function T.Known(id) local e = kept[false][id] return e and e.usual end   -- (as last worked out: nothing done now)
    -- what a vendor pays, remembered. One the game hasn't loaded: asking makes it fetch the item from the server (and
    -- tells every addon as it comes), so only T.room of them at a time, each three times at most, half a minute apart.
    local pays, tried = {}, {}
    function T.Vendor(id)
        local v = pays[id]
        if v then return v end
        local C = C_Item
        if not (C and C.IsItemDataCachedByID and Call(C.IsItemDataCachedByID, id)) then
            local t, now = tried[id], GetTime()
            if (T.room or 0) <= 0 or t and (t.n >= 3 or now - t.at < 30) then return nil end
            T.room = T.room - 1
            if t then t.n, t.at = t.n + 1, now else tried[id] = { n = 1, at = now } end
        end
        v = ns.Journal.SellPrice(id)
        if v then pays[id] = v end
        return v
    end
    local function DealOf(id, e)
        local vendor = T.Vendor(id)
        local d
        if vendor and vendor > e[1] then d = { gain = vendor - e[1], why = "vendor", worth = vendor } end
        local ok, _, _, _, _, _, class = pcall((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
        class = ok and tonumber(Plain(class))
        if class == 2 or class == 4 then return d end   -- (gear: each its own, no usual price)
        local usual, today = UsualNow(id)
        local gain = usual and Net("resell", math.min(usual, e.next or usual)) - e[1] or 0
        if gain > (d and d.gain or 0) then d = { gain = gain, why = "resell", worth = usual, today = today } end
        return d, not vendor, usual ~= nil
    end
    local function Filled(d, id, e)
        d.id, d.key, d.ah, d.listed = id, e.key, e[1], e[2]
        d.sort = d.gain * math.min(e.cheap or d.listed, 20)
        if Worth(d) then d.name, d.icon = ns.ItemName(id, nil), ns.ItemIcon(id) end   -- (the rest: as they're shown)
        return d
    end
    local function Shown(out)   -- the deals now: a new one is heard and opened
        table.sort(out, function(a, b) if a.sort ~= b.sort then return a.sort > b.sort end return a.id < b.id end)
        local new = nil
        for _, d in ipairs(out) do
            if Worth(d) then
                if not known[d.id] and d.sort >= 100 then new = new or d end   -- (a silver or more in it)
                known[d.id] = true
            end
        end
        deals = out
        if new and T.watch then pcall(PlaySound, SOUNDKIT and SOUNDKIT.MAP_PING or 3175) end
        T.Paint()
        if new and T.watch and not T.sel and not T.bid and not T.buying then P.Pick(new); if T.sel then T.sel.auto = true end end   -- (the best new one: opened)
    end
    function T.Some(ids)   -- only these have changed: the rest stay as they are (never all 7,700 for a few)
        if not (T.win and T.win:IsShown()) then return end
        local out = {}
        T.room = 5
        for _, d in ipairs(deals) do if not ids[d.id] then out[#out + 1] = d end end
        for id in pairs(ids) do
            local e = fresh[id]
            local d = e and DealOf(id, e)
            if d then out[#out + 1] = Filled(d, id, e) end
        end
        Shown(out)
    end
    function T.Deals(again)
        round = round + 1
        local mine, ids, out, wait, i, usuals = round, {}, {}, false, 0, 0
        for id in pairs(fresh) do ids[#ids + 1] = id end
        T.busy = true
        local function Step()
            if mine ~= round then return end
            if not (T.win and T.win:IsShown()) then T.busy = nil return end
            T.room = 3
            local began = debugprofilestop and debugprofilestop() or 0
            for k = 1, 300 do   -- (3 ms at a time: no jerk)
                if k % 10 == 0 and debugprofilestop and debugprofilestop() - began > 3 then break end
                i = i + 1
                local id = ids[i]
                if not id then break end
                local e = fresh[id]
                local d, unknown, usual = nil, nil, nil
                if e then d, unknown, usual = DealOf(id, e) end
                if usual then usuals = usuals + 1 end
                if unknown then wait = true end
                if d then out[#out + 1] = Filled(d, id, e) end
            end
            if i < #ids then C_Timer.After(0.02, function() ns.Safe("prices", Step) end) return end
            T.usuals, T.ran, T.busy = usuals, true, nil
            Shown(out)
            if wait and (again or 0) < 4 then C_Timer.After(5, function() if mine == round then ns.Safe("prices", T.Deals, (again or 0) + 1) end end) end
        end
        Step()
    end
    function P.Scanned(ok, began)
        T.scanned, T.ran = GetTime() - (ok and 0 or 540), nil   -- (cut short: again in a minute)
        if ok then T.whole = true end
        if ok then for k, h in pairs(hits) do if h.at < began then hits[k] = nil end end end   -- (sold meanwhile)
        if T.deals and T.win and T.win:IsShown() then T.Deals() end
    end
    -- "Keep looking": reads the auction house again a few seconds after the last time (a scan takes one or two), while Deals is in front – not
    -- while you're looking at one of them
    -- A whole scan is 28,000 rows and 40 seconds, and the game stutters all the while: one as you turn Watch on, then one
    -- every ten minutes. Between them only what could be a deal is looked up, 50 at a time: known usual price (or
    -- near what a vendor pays), enough in it for your limits, the nearest to a deal first.
    local FULL, GAP, MOST = 600, 1.5, 500   -- (seconds between whole scans, and between two look-ups; so many items a round)
    function T.Busy()   -- buying, or the one picked not answered yet: nothing else is asked for meanwhile
        return (T.want or T.asked or T.quote or T.buying or T.bid or T.posting or T.sel and not T.sel.at) and true or false
    end
    function T.NextIn()
        if T.asked or T.quote or T.buying or T.bid or T.posting then return "paused" end
        return math.max(0, math.ceil(FULL - (GetTime() - (T.scanned or -1000))))
    end
    function T.Likely()   -- { those keys, 50 in each }
        local list, out = {}, {}
        for id, e in pairs(fresh) do
            if type(e.key) == "table" and (MaxPrice() == 0 or e[1] <= MaxPrice() * 2) then
                local vendor = pays[id] or 0
                local near
                if vendor > 0 and e[1] <= vendor * 1.5 and vendor * 20 >= MinGain() then near = e[1] / vendor end
                local usual = T.Known(id)
                if usual then   -- (never gear: DealOf asks for none)
                    if Net("resell", usual) * 20 >= MinGain() and (MaxPrice() == 0 or usual <= MaxPrice() * 3) then
                        near = math.min(near or 99, e[1] / usual)
                    end
                end
                if near then list[#list + 1] = { key = e.key, near = near, id = id } end
            end
        end
        table.sort(list, function(a, b) if a.near ~= b.near then return a.near < b.near end return a.id < b.id end)
        for i = 1, math.min(#list, MOST) do
            if (i - 1) % 50 == 0 then out[#out + 1] = {} end
            table.insert(out[#out], list[i].key)
        end
        return out
    end
    local round50
    local function Round()   -- the next 50, your snipe list's between them
        if not T.ran or T.busy or scan or T.Busy() or T.keys or T.asking or Neutral() or not A.SearchForItemKeys then return end
        local now = GetTime()
        if now - (T.sniped or -100) > 5 and next(SnipeSet()) then T.SnipeCheck() return end
        if now - (T.asked50 or -100) < GAP then return end
        if not round50 or #round50 == 0 then
            round50 = T.Likely()
            T.roundAll, T.roundDone = 0, 0
            for _, p in ipairs(round50) do T.roundAll = T.roundAll + #p end
        end
        local part = table.remove(round50, 1)
        if not part then T.asked50 = now + 10 - GAP return end   -- (none could be a deal: worked out again in ten seconds, not twice a second)
        T.roundDone = T.roundDone + #part
        T.asked50, T.keys, T.look = now, { part }, true
        T.Ready()
    end
    local function Watch()
        if not (T.watch and T.deals and T.win and T.win:IsShown()) then T.watch, P.quiet, T.ticking, round50, T.roundAll = nil, nil, nil, nil, nil; Label() return end
        if T.sel and GetTime() - (T.touched or 0) > (T.sel.auto and 20 or 60) then   -- (opened by itself: not for long)
            Drop(); T.sel = nil; T.Paint()
        end
        if not scan and not (T.sel and T.whole) and not T.Busy() and not T.keys and not T.asking and GetTime() - (T.scanned or -1000) > FULL then P.Scan()
        else Round() end
        if not scan then Label() end
        C_Timer.After(0.5, function() ns.Safe("prices", Watch) end)
    end
    function T.Watching()
        if not T.watch and Neutral() then   -- (said once here: the watch would say it twice a second)
            ns.Print("This is a goblin auction house, with prices of its own. Scan at your faction's.") return
        end
        T.watch = not T.watch or nil
        P.quiet = T.watch
        if T.watch and not T.ticking then T.ticking = true; Watch() end
        Label()
        T.Paint()
    end

    -- ------------------------------ the one picked: its price, asked for now
    function Drop()   -- a purchase priced but not bought
        if T.quote or T.asked then if A.CancelCommoditiesPurchase then pcall(A.CancelCommoditiesPurchase) end end
        T.quote, T.asked = nil, nil
    end
    local function Search()
        local s = T.sel
        if not s then return end
        s.low, s.mine, s.at, s.listed = nil, nil, nil, nil
        if not s.key then
            if s.mode == "sell" and A.GetItemKeyFromItem then s.key = Call(A.GetItemKeyFromItem, Loc(s.bag, s.slot)) end
            if not s.key and (s.mode == "buy" or s.stacks) then s.key = Call(A.MakeItemKey, s.id) end
        end
        if not s.key then Say("Can't look this one up. Use the game's own Sell tab.", 1, 0.5, 0.3) return end
        T.want = s
        Say("Checking the price…")
        T.Ready()
        -- no answer (one asked for right after a scan can get lost): sent as soon as there's room, and again after
        -- a second and a half, for 15 seconds (at once when the game says it dropped it)
        local w, began = s, GetTime()
        w.began = began
        local function Still()
            if T.sel ~= w or w.at or w.began ~= began or not T.win:IsShown() then return end
            if GetTime() - began > 15 then T.want = nil; Say("No answer from the auction house. Click it again.", 1, 0.5, 0.3) return end
            if T.want ~= w and GetTime() - (w.sent or 0) > (T.dropped and 0.2 or 1.5) then T.want, T.dropped = w, nil end
            if T.want == w then T.Ready() end
            C_Timer.After(0.1, function() ns.Safe("prices", Still) end)
        end
        C_Timer.After(0.1, function() ns.Safe("prices", Still) end)
    end
    function T.Ready()
        if T.type then ns.Safe("prices", T.Ask) end
        local s = T.want
        if not Idle() then return end
        if not s then if not scan then T.SendKeys() end return end
        T.want, s.sent, T.dropped = nil, GetTime(), nil
        T.ours = true
        local O = Enum and Enum.AuctionHouseSortOrder
        pcall(A.SendSearchQuery, s.key, O and { { sortOrder = O.Price, reverseSort = false } } or {}, true)
        T.ours = false
    end
    -- Sell: the price of everything in the list, asked for in one go (50 a time) as you open it, and again every other
    -- minute it's in front. T.keys: { those to ask for … }; T.asking: { id = true }, sent and not answered.
    function T.SendKeys()
        if not (T.mode == "sell" or T.deals and T.watch) or not T.keys or T.asking or T.type then return end
        local part = table.remove(T.keys, 1)
        if not part then T.keys = nil return end
        local ask = { ids = {}, at = GetTime(), t = time() }
        ask.was = {}
        for _, k in ipairs(part) do
            local id = tonumber(Plain(k.itemID)) or 0
            ask.ids[id], ask.was[id] = true, fresh[id] and fresh[id][1]
        end
        T.asking = ask
        if not pcall(A.SearchForItemKeys, part, {}) then T.asking, T.keys = nil, nil return end
        C_Timer.After(10, function() if T.asking == ask then T.asking, T.keys, T.look = nil, nil, nil; ns.Safe("prices", T.Paint) end end)
    end
    function T.Answered()   -- (its prices are noted already)
        local ask = T.asking
        if not ask then return end
        local list, got = Call(A.GetBrowseResults) or {}, {}
        for _, x in ipairs(list) do
            local id = type(x.itemKey) == "table" and tonumber(Plain(x.itemKey.itemID))
            if id then got[id] = true end
        end
        local ours = #list == 0 and GetTime() - ask.at > 0.3
        for id in pairs(got) do if not ask.ids[id] then return end ours = true end   -- (another search's answer)
        if not ours then return end
        T.none = T.none or {}
        for id in pairs(ask.ids) do T.none[id] = not got[id] or nil end
        for k, e in pairs(SnipeSet()) do if ask.ids[e.id] and not got[e.id] then hits[k] = nil end end
        T.asking = nil
        if T.keys and #T.keys == 0 then T.keys = nil end
        if T.look then   -- (Deals' own look-up: what's sold out is gone, and what's cheap now shows)
            T.look = nil
            local new
            for id in pairs(ask.ids) do
                if not got[id] then fresh[id] = nil end
                if (fresh[id] and fresh[id][1]) ~= ask.was[id] then new = new or {}; new[id] = true end
            end
            if not new then T.Ready() return end   -- (nothing changed: nothing to work out)
            if T.deals then T.Some(new) end
            T.Ready()
            return
        end
        T.Paint()
        T.Ready()
    end
    function T.Check()
        if not A.SearchForItemKeys or Neutral() or scan or T.keys or T.asking then return end
        T.checked = GetTime()
        local keys, seen = {}, {}
        for _, x in ipairs(BagList()) do
            local k = A.GetItemKeyFromItem and Call(A.GetItemKeyFromItem, Loc(x.bag, x.slot)) or Call(A.MakeItemKey, x.id)
            if type(k) == "table" and not seen[x.id] then
                seen[x.id] = true
                if #keys == 0 or #keys[#keys] >= 50 then keys[#keys + 1] = {} end
                table.insert(keys[#keys], k)
            end
        end
        if #keys == 0 then return end
        T.keys = keys
        T.Ready()
    end
    local function Again()
        if not (T.win and T.win:IsShown() and T.mode == "sell") then T.again = nil return end
        if T.keys and not T.asking then T.Ready()
        elseif GetTime() - (T.checked or -1000) > 120 and not T.posting then T.Check() end
        if GetTime() - (T.aged or 0) > 20 then T.aged = GetTime(); T.Paint() end   -- (how old they are)
        C_Timer.After(2, function() ns.Safe("prices", Again) end)
    end
    function T.Selling()
        T.keys, T.asking = nil, nil
        if GetTime() - (T.checked or -1000) > 20 then T.Check() end
        if not T.again then T.again = true; Again() end
    end
    function P.Keep(x)   -- never sold, on or off
        if T.posting then Say("One is on its way up. Right-click again in a moment.", 1, 0.5, 0.3) return end
        if type(ns.db.ahKeep) ~= "table" then ns.db.ahKeep = {} end
        local on = not ns.db.ahKeep[x.id]
        ns.db.ahKeep[x.id] = on or nil
        if on and T.sel and T.sel.id == x.id then Drop(); T.sel, T.want = nil, nil end
        T.Told(x, on)
        T.Paint()
    end
    function P.Pick(x)
        T.touched = GetTime()
        if T.mode == "sell" and x.keep then
            Say("You never sell this one. Right-click it to sell it after all.", 1, 0.82, 0)
            return
        end
        if T.mode == "sell" and x.free == 0 then
            Say("You need these for a quest: " .. tostring(x.quest) .. ".", 1, 0.5, 0.15)
            return
        end
        Drop()
        T.posting, T.doneAt = nil, nil
        if not x.name and x.key then Named(x) end
        local s = { mode = T.mode, unnamed = not x.name or nil, id = x.id, name = x.name or ns.ItemName(x.id, "Item " .. x.id), icon = x.icon, count = x.count, vendor = x.vendor, bag = x.bag, slot = x.slot, key = x.key, ah = x.ah, worth = x.worth, why = x.why, today = x.today }
        if T.mode == "sell" then
            local st = Enum and Enum.ItemCommodityStatus
            s.stacks = st and Call(A.GetItemCommodityStatus, Loc(x.bag, x.slot)) == st.Commodity or false
            local most = tonumber(Call(A.GetAvailablePostCount, Loc(x.bag, x.slot))) or 0
            s.max = s.stacks and (most > 0 and math.min(most, x.free) or x.free) or 1
            s.qty = s.max
        end
        T.sel = s
        Search()
        T.Paint()
        if T.deals then T.Follow(s) end
    end
    -- a deal that's open is looked up again every three seconds, and closed when it's gone
    function T.Follow(s)
        C_Timer.After(3, function() ns.Safe("prices", function()
            if T.sel ~= s or not (T.deals and T.win and T.win:IsShown()) then return end
            if s.at and not (scan and not T.watch or T.want or T.bid or T.buying or T.quote or T.asked) and GetTime() > (s.hold or 0)
                and not (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then
                T.want = s
                T.Ready()
            end
            T.Follow(s)
        end) end)
    end
    function T.Gone(s, low)   -- true: it was a deal and isn't any more (closed)
        if not (T.deals and s.why and s.worth) or s.lost then return false end
        local each, good = s.auction and s.auction.price or low, false
        if each and s.why == "snipe" then good = each <= s.worth
        elseif each then good = Pays(Net(s.why, s.why == "resell" and math.min(s.worth, s.after or s.worth) or s.worth) - each, each) end
        if good then s.good = true return false end
        if each and not (s.auto or s.good) then return false end   -- (you picked it yourself: it says CAREFUL)
        if s.good or not each then known[s.id] = nil end   -- (one as cheap can come again)
        if s.why == "snipe" then hits[FavKey(s)] = nil end
        fresh[s.id] = nil
        T.sel, T.want, T.said = nil, nil, true
        T.Some({ [s.id] = true })
        Say(s.name .. (s.bought and ": no more at that price." or each and not s.good and ": no gain in it after all." or ": gone, someone was faster."), 1, 0.5, 0.3)
        return true
    end
    -- the listings are in: the lowest that isn't yours, and your own lowest
    -- What isn't sold loose by the piece: gear, one an auction (quantity: how many just like it), and what does stack but
    -- isn't pooled (oils with charges): an auction is bought whole, its price is for each. s.lots: the cheapest auction
    -- of each size, four of them at most, the smallest first; s.auction: the one to buy.
    local function MaxStack(id) return tonumber(Call(C_Item and C_Item.GetItemMaxStackSizeByID, id)) end
    local function Lots(s, all)
        table.sort(all, function(a, b) if a.price ~= b.price then return a.price < b.price end return a.lot < b.lot end)
        s.lots, s.auction, s.all = {}, all[1], all
        local seen = {}
        for _, a in ipairs(all) do
            if not seen[a.lot] and #s.lots < 4 then seen[a.lot] = true; s.lots[#s.lots + 1] = a end
        end
        table.sort(s.lots, function(a, b) return a.lot < b.lot end)
        s.ones = s.single == false and #s.lots == 1 and s.lots[1].lot == 1   -- (sold one by one: a click each)
        s.plan = s.goal and T.Plan(all, s.goal - (s.done or 0)) or nil
        if s.goal then s.auction = s.plan and s.plan[1] or nil end
    end
    -- The cheapest auctions that make n together, never more than n (as near under it as there is, if none make it):
    -- { auctions, the cheapest each first; n = how many, total = what they come to, most = the dearest each }, or nil
    function T.Plan(all, n)
        if n < 1 then return nil end
        local best, used = { [0] = { cost = 0 } }, {}
        for _, a in ipairs(all) do   -- (the cheapest each first: no more of a size than could be in it)
            used[a.lot] = (used[a.lot] or 0) + 1
            if a.lot <= n and used[a.lot] * a.lot <= n then
                for c = n, a.lot, -1 do
                    local from = best[c - a.lot]
                    if from and (not best[c] or from.cost + a.total < best[c].cost) then
                        best[c] = { cost = from.cost + a.total, a = a, from = from }
                    end
                end
            end
        end
        for c = n, 1, -1 do
            if best[c] then
                local out, e = { n = c, total = best[c].cost, most = 0 }, best[c]
                while e.a do
                    out[#out + 1] = e.a
                    out.most = math.max(out.most, e.a.price)
                    e = e.from
                end
                table.sort(out, function(a, b) if a.price ~= b.price then return a.price < b.price end return a.id < b.id end)
                return out
            end
        end
    end
    -- who sells it: { names, n } from the game's result (your own name left out); the game doesn't always say
    function T.Who(row)
        local out, o = { n = tonumber(Plain(row.totalNumberOfOwners)) or 0 }, row.owners
        if type(o) == "table" then
            out.n = math.max(out.n, #o)
            for _, v in ipairs(o) do
                v = Plain(v)
                if v == "player" then out.n = out.n - 1 elseif type(v) == "string" and v ~= "" then out[#out + 1] = v end
            end
        end
        return out
    end
    -- n of what's sold loose, the cheapest first: { { n, price, who, part = not all of it } …; total }, nil: not that many seen
    function T.Parts(s, n)
        local out, left = { total = 0 }, n
        for _, t in ipairs(s.tiers or {}) do
            if left <= 0 then break end
            local k = math.min(left, t[2])
            out[#out + 1] = { n = k, price = t[1], who = t.who, part = k < t[2] }
            out.total, left = out.total + k * t[1], left - k
        end
        return left <= 0 and out or nil
    end
    function T.Sellers(parts)   -- "one seller", "3 sellers"; nil: the game doesn't say
        local seen, n, about = {}, 0, false
        for _, p in ipairs(parts) do
            if not p.who or p.who.n < 1 then return nil end
            for _, name in ipairs(p.who) do if not seen[name] then seen[name] = true; n = n + 1 end end
            if p.who.n > #p.who then n = n + p.who.n - #p.who; about = true end
            if p.part and p.who.n > 1 then about = true end
        end
        if n < 1 then return nil end
        return n == 1 and "one seller" or (about and "up to " or "") .. n .. " sellers"
    end
    function T.Each(parts)   -- "1s each", "1s to 1s 20c each", and who from
        local lo, hi = parts[1].price, parts[1].price
        for _, p in ipairs(parts) do lo, hi = math.min(lo, p.price), math.max(hi, p.price) end
        local who = T.Sellers(parts)
        return (lo == hi and Coins(lo) or Coins(lo) .. " to " .. Coins(hi)) .. " each" .. (who and (", " .. who) or "")
    end
    -- so many of what's sold as auctions of their own: each notch of the wheel over the button buys the next, as a click does. One
    -- at a time (a notch while the last one isn't answered does nothing), until you have them all or the price is more
    -- than a tenth over the dearest of those you said yes to: then it takes a click.
    function T.Wheel(go)
        local s, b = T.sel, T.win.go
        local a = s and s.auction
        if not (a and s.mode == "buy" and s.single == false and s.goal and s.plan) or T.bid or not (b:IsShown() and b:IsEnabled()) or not Idle() then return end
        s.first = s.first or s.plan.most
        if a.price * 10 > s.first * 11 then Say("The next costs more: " .. Coins(a.price) .. ". Click to go on.", 1, 0.5, 0.3) return end
        go()
    end
    function T.Another(s, q)   -- one of them bought: the next cheapest is ready for the next click
        s.gone = s.gone or {}
        s.gone[tonumber(q.auction) or 0] = true
        s.done, s.spent = (s.done or 0) + q.n, (s.spent or 0) + q.total
        local rest = {}
        for _, a in ipairs(s.all or {}) do if not s.gone[a.id] then rest[#rest + 1] = a end end
        Lots(s, rest)
        local a, msg = s.auction, "Bought " .. s.done .. (s.goal and (" of " .. s.goal) or "") .. " for " .. Coins(s.spent) .. ". In your mail."
        if s.goal and (s.done >= s.goal or not s.plan) then
            if s.done < s.goal then msg = msg .. " No more that fit." end
            T.Won(s.name, s.done, s.spent, s.id)
            s.goal, s.done, s.spent, s.plan = nil, nil, nil, nil
            s.auction = rest[1]
            a = rest[1]
            T.win.much:SetText("")
            s.changed = GetTime() + 1   -- (all of them: a click too many does nothing)
        elseif a and a.price * 10 > (s.first or q.total / q.n) * 11 then
            s.changed = GetTime()
            msg = msg .. " The next costs more."
        end
        if a then s.low = a.price; T.JudgeBuy(s, a.price) else s.at, msg = GetTime() - 100, msg .. " No more for now." end
        Say(msg, 0.25, 1, 0.25)
    end
    local function Read(stacks)
        local s = T.sel
        local low, mine, listed, under, after = nil, nil, 0, 0, nil
        local tiers = {}
        local most, all = not stacks and MaxStack(s.id) or nil, {}
        local n = tonumber(Call(stacks and A.GetNumCommoditySearchResults or A.GetNumItemSearchResults, stacks and s.id or s.key)) or 0
        for i = 1, n do
            local r = Call(stacks and A.GetCommoditySearchResultInfo or A.GetItemSearchResultInfo, stacks and s.id or s.key, i)
            if type(r) == "table" then
                local p, q = tonumber(Plain(stacks and r.unitPrice or r.buyoutAmount)), tonumber(Plain(r.quantity)) or 1
                local own = stacks and (tonumber(Plain(r.numOwnerItems)) or 0) or (Plain(r.containsOwnerItem) and q or 0)
                if p and p > 0 then
                    if q - own > 0 then
                        listed = listed + q - own
                        local who = T.Who(r)
                        tiers[#tiers + 1] = { p, q - own, who = who }
                        if s.worth and (s.why == "snipe" and p <= s.worth or s.why ~= "snipe" and Pays(Net(s.why, s.worth) - p, p)) then under = under + q - own
                        elseif s.worth and (not after or p < after) then after = p end
                        if not low or p < low then low = p end
                        local aid = not stacks and most and own == 0 and tonumber(Plain(r.auctionID))
                        if aid and not (s.gone and s.gone[aid]) then
                            local lot = most > 1 and q or 1
                            all[#all + 1] = { id = aid, price = p, lot = lot, total = p * lot, who = who }
                        end
                    end
                    if own > 0 and (not mine or p < mine) then mine = p end
                end
            end
        end
        local first, was = s.at == nil, s.auction and s.auction.id or s.low
        s.low, s.mine, s.listed, s.at, s.stacks, s.under = low, mine, listed, GetTime(), stacks, under
        table.sort(tiers, function(a, b) return a[1] < b[1] end)
        s.tiers = tiers
        if s.why == "resell" and under > 20 then   -- (more of them that cheap than you'd buy: those are who you sell against)
            local n = 0
            for _, t in ipairs(tiers) do
                n = n + t[2]
                if n > 20 then after = t[1] break end
            end
        end
        s.after = after   -- (a deal: the cheapest of the rest, the one you sell against)
        s.single = not stacks and most == 1 and SortOf(s.id) == "gear"   -- (gear: each its own; a recipe or a scroll is like any other of it)
        Lots(s, all)
        if (s.auto or not first) and was ~= (s.auction and s.auction.id or low) then s.changed = GetTime() end
        if T.Gone(s, low) then return end
        local e = s.mode == "buy" and fresh[s.id]
        if e and (stacks or T.deals and s.single == false or T.deals and not low) and e[1] ~= low then   -- (bought by someone else, or cheaper: Deals knows)
            if low then e[1], e[2] = low, listed else fresh[s.id] = nil end
            if T.deals then T.Some({ [s.id] = true }) end
        end
        if e and T.deals and s.worth and s.why ~= "snipe" then   -- (opened: how many are that cheap and what the next costs is known now, for the list too)
            local cheap, next = stacks and under or nil, s.why == "resell" and after or nil
            if e.cheap ~= cheap or e.next ~= next then e.cheap, e.next = cheap, next; T.Some({ [s.id] = true }) end
        end
        if (stacks or s.single == false and most) and low and not Neutral() then   -- (the list and the tooltip: this price from now on)
            local m = Market()
            if m then m.it[s.id] = ("%d:%d:%d"):format(low, listed, time()); Keep(m, s.id, low, Day()); Look(m, s.id, low, time()) end
        end
        if s.mode == "sell" then
            s.price = (mine and (not low or mine <= low)) and mine or (low and math.max(1, low - 1)) or nil
            if not s.price then T.Verdict(); Say("None for sale now, so no price to go by. Use the game's own Sell tab.", 1, 0.82, 0)
            end   -- (else what Paint says of it: T.Judge)
        elseif not low then T.Verdict(); Say("None for sale now.", 1, 0.82, 0)
        else
            T.JudgeBuy(s, s.auction and s.auction.price or low)
        end
        if s.lost then   -- (the last try: still said, over the new price)
            Say(s.lost .. (s.auction and " This is the cheapest now." or " None left."), 1, 0.5, 0.3)
            s.lost, s.hold = nil, GetTime() + 5
        end
        T.Paint()
    end

    -- is it worth it: a word or two in a coloured band, and the numbers under it: { label, copper or text } each
    function T.Verdict(t, r, g, b)
        local v = T.win.verdict
        v:SetText(t or "")
        v:SetTextColor(r or 1, g or 1, b or 1)
        T.win.band:SetShown(t ~= nil)
        T.win.band:SetColorTexture(r or 1, g or 1, b or 1, 0.14)
    end
    function T.Stats(list)
        for i, l in ipairs(T.win.stats) do
            local x = list and list[i]
            l.label:SetText(x and x[1] or "")
            local n = x and type(x[2]) == "number"
            l.coins:SetShown(n and true or false)
            if n then l.coins.Set(x[2]) end
            l.text:SetText(x and not n and tostring(x[2] or "") or "")
        end
    end
    local function UsualOf(id)
        local usual, days = P.Usual(id)
        return usual, days, usual or "no history yet"
    end
    -- buying: each = what you'd pay for one
    function T.JudgeBuy(s, each)
        local usual, days, said = UsualOf(s.id)
        if s.single then usual, days, said = nil, 0, "each is its own" end
        local vendor = ns.Journal.SellPrice(s.id) or 0
        if s.why == "snipe" and s.worth then
            if each <= s.worth then T.Verdict("SNIPE: within your price", 0.25, 1, 0.25)
            else T.Verdict("OVER your price", 1, 0.5, 0.3) end
            T.Stats({ { T.PayLabel(s, each), each }, { "Your price", s.worth }, { "Usual price", said },
                { "In your bags", tostring(Have(s.id)) }, { "Just bought, in the mail", tostring(InMail(s.id)) } })
            Say("")
            return
        end
        if s.why == "resell" and s.worth then
            local sell = math.min(s.worth, s.after or s.worth)
            local gain = Net("resell", sell) - each
            if Pays(gain, each) then T.Verdict("RESELL: under its usual price", 0.25, 1, 0.25)
            else T.Verdict("CAREFUL: others sell about as low", 1, 0.5, 0.3) end
            T.Stats({ { T.PayLabel(s, each), each }, { s.today and "Usual price, today only" or "Usual price", s.worth }, { "The next one costs", s.after or "none left" },
                { "You gain, each" .. (gain > 0 and (" " .. T.Pct(gain, each)) or ""), gain > 0 and gain or "nothing" }, { "In your bags", tostring(Have(s.id)) } })
            Say("")
            return
        end
        if vendor > 0 and s.low and s.low < vendor and each >= vendor then T.Verdict("FEWER: a vendor pays less than that", 1, 0.5, 0.3)
        elseif vendor > 0 and each < vendor then T.Verdict("GOOD PRICE: a vendor pays more", 0.25, 1, 0.25)
        elseif s.low and each > s.low * 1.3 then T.Verdict("FEWER: so many cost more each", 1, 0.5, 0.3)
        elseif s.single then T.Verdict("THE CHEAPEST ONE", 0.75, 0.75, 0.75)
        elseif not usual or days < 2 then T.Verdict("NO PRICE HISTORY YET", 0.75, 0.75, 0.75)
        elseif each <= usual * 0.85 then T.Verdict("GOOD PRICE", 0.25, 1, 0.25)
        elseif each >= usual * 1.25 then T.Verdict("EXPENSIVE: wait if you can", 1, 0.5, 0.3)
        else T.Verdict("NORMAL PRICE", 1, 0.82, 0) end
        T.Stats({ { "Lowest now", s.low or each }, { (T.quote or not s.stacks) and T.PayLabel(s, each) or "You pay, each", (T.quote or not s.stacks) and each or "pick how many" },
            vendor > each and { "Vendor pays, each", vendor } or { "Usual price", said },
            { "In your bags", tostring(Have(s.id)) }, { "Just bought, in the mail", (InMail(s.id) > 0 and "|cff40ff40" or "") .. InMail(s.id) .. (InMail(s.id) > 0 and "|r" or "") } })
        Say("")
    end
    -- selling: how far the price is over (+) or under (-) its usual one, in percent; nil: not known, or gear (each its own)
    function T.Over(id, price)
        if not price or SortOf(id) == "gear" then return nil end
        local usual, today = UsualNow(id, true)
        if not usual or usual <= 0 then return nil end
        return math.floor((price / usual - 1) * 100 + 0.5), usual, today
    end
    function T.Judge(s, dep)
        local get = math.floor(s.price * (1 - CUT))
        local over, usual, today = T.Over(s.id, s.low or s.price)
        local lost = dep and dep / s.qty or 0
        if s.vendor > 0 and get <= s.vendor * MARGIN then T.Verdict("VENDOR", 1, 0.82, 0)
        elseif over and over <= -10 then T.Verdict("WAIT: " .. -over .. "% under its usual price", 1, 0.5, 0.3)
        elseif not usual and s.ah and s.price < s.ah * 0.5 then T.Verdict("WAIT: far under your last scan", 1, 0.5, 0.3)
        elseif lost > (get - s.vendor) * 0.4 then T.Verdict("RISKY: high deposit, fewer hours", 1, 0.82, 0)
        elseif over and over >= 10 then T.Verdict("GOOD TIME TO SELL: +" .. over .. "%", 0.25, 1, 0.25)
        elseif over then T.Verdict("SELL ON AH: normal price", 0.25, 1, 0.25)
        else T.Verdict("SELL ON AH", 0.25, 1, 0.25) end
        T.Stats({ { s.mine and s.mine == s.price and "Lowest now (yours)" or "Lowest now", s.low or s.mine }, { today and "Usual price, today only" or "Usual price", usual or "no history yet" },
            { "You get, each", get }, { "Vendor pays, each", s.vendor > 0 and s.vendor or "nothing" }, { "Deposit, lost if unsold", dep or 0 } })
        Say("")
    end
    -- a stack of it; the Stack button: one stack, and one more each click
    local function StackOf(id)
        local n = tonumber(Call(C_Item and C_Item.GetItemMaxStackSizeByID, id))
        return n and n > 1 and n or 20
    end
    -- how many that is: "48 = 2 stacks + 8" (less than one: just the number)
    local function InStacks(id, n)
        local one = StackOf(id)
        local full, rest = math.floor(n / one), n % one
        if full == 0 then return tostring(n) end
        return n .. " = " .. full .. (full == 1 and " stack" or " stacks") .. (rest > 0 and (" + " .. rest) or "")
    end
    local function NextStack(s)
        local one = StackOf(s.id)
        local now = s.mode == "sell" and s.qty or (T.quote and T.quote.qty) or 0
        if s.mode == "sell" and now >= s.max then return one end
        return (math.floor(now / one) + 1) * one
    end

    -- ------------------------------ the clicks that cost something
    local function Many(n)   -- Sell: so many; Buy: ask the game what so many cost (straight from the click)
        local s = T.sel
        if not s then return end
        if s.mode == "sell" then s.qty = math.max(1, math.min(n or s.max, s.max)); T.Paint() return end
        T.touched = GetTime()
        if s.typed ~= n then s.typed = nil; T.win.much:SetText("") end
        if not s.stacks then   -- (auctions of their own: the cheapest of them that make so many)
            if T.bid or not s.all then return end
            s.goal, s.done, s.spent = not (s.ones and n == 1) and math.min(n, 200) or nil, nil, nil
            Lots(s, s.all)
            s.first = s.plan and s.plan.most or nil
            if s.goal and not s.plan then
                s.goal = nil
                Lots(s, s.all)
                Say(#s.lots > 0 and ("None that small: the smallest is " .. s.lots[1].lot .. " at a time.") or "None for sale now.", 1, 0.82, 0)
            elseif s.auction then
                T.JudgeBuy(s, s.plan and math.floor(s.plan.total / s.plan.n + 0.5) or s.auction.price)
                if s.plan and s.plan.n < s.goal then Say("Not " .. s.goal .. " to be had: " .. s.plan.n .. " is the nearest.", 1, 0.82, 0) end
            end
            T.Paint()
            return
        end
        if not s.low then return end
        if n > s.listed then Say("Only " .. s.listed .. " for sale.", 1, 0.5, 0.3) return end
        Drop()
        if not Idle() then Say("The auction house is busy. Click again in a moment.", 1, 0.5, 0.3) T.Paint() return end
        local ask = { id = s.id, qty = n }
        T.asked = ask
        if not pcall(A.StartCommoditiesPurchase, s.id, n) then T.asked = nil; Say("The game refused it.", 1, 0.5, 0.3) T.Paint() return end
        Say("Asking what " .. n .. " cost…")
        T.Paint()
        C_Timer.After(8, function() if T.asked == ask then Drop(); Say("No price came. Click again.", 1, 0.5, 0.3); T.Paint() end end)
    end
    -- a bid that didn't get it: why, and what's for sale now looked up at once. The last ten are kept (db.ahLost), with
    -- the game's own code: whether someone was faster or something else is wrong shows there.
    local WHY = { ItemNotFound = "Too late: someone else got it.", NotEnoughMoney = "Not enough gold.", HigherBid = "Too late: someone bid higher.",
        BidOwn = "That one is your own auction.", IsBusy = "The auction house was busy.", Unavailable = "The auction house isn't answering.",
        DatabaseError = "The auction house had an error.", HasRestriction = "Your account can't buy this.", RestrictedAccountTrial = "Your account can't buy this." }
    function T.Lost(code)
        local bid, s = T.bid, T.sel
        if not bid then return end
        T.bid, T.late = nil, bid   -- (a yes can still come)
        local name
        for k, v in pairs(Enum and Enum.AuctionHouseError or {}) do if v == code then name = k end end
        local log = ns.db.ahLost or {}
        ns.db.ahLost = log
        table.insert(log, 1, { t = time(), id = bid.id, name = bid.name, total = bid.total, code = code, why = name, ui = bid.ui,
            took = math.floor((GetTime() - bid.at) * 100) / 100, age = math.floor((bid.at - (bid.seen or bid.at)) * 10) / 10 })
        log[11] = nil
        local msg = code == nil and "No answer from the auction house: look in your mail before you try again."
            or WHY[name] or ("Not bought: " .. (bid.ui or name or ("error " .. tostring(code))) .. ".")
        ns.Print("|cffff8060" .. bid.name .. ":|r " .. msg)
        if s and s.id == bid.id and s.mode == "buy" then
            if name == "ItemNotFound" then s.gone = s.gone or {}; s.gone[bid.auction] = true end
            s.lost, s.auction = msg, nil
            Search()
        end
        Say(msg, 1, 0.5, 0.3)
        T.Paint()
    end
    local function Go()
        local s = T.sel
        if not s then return end
        T.touched = GetTime()
        if GetTime() - (s.changed or 0) < 0.7 then return end   -- (it opened by itself, or became another one, right under your click)
        if s.mode == "buy" and not s.stacks then   -- (gear and oils: that one auction, whole; the game takes the price for each)
            local a = s.auction
            if not a or T.bid then return end
            if GetTime() - (s.at or 0) > FRESH then Search(); T.Paint() return end
            if not Idle() then Say("The auction house is busy. Click again in a moment.", 1, 0.5, 0.3) return end
            local bid = { auction = a.id, id = s.id, name = s.name, n = a.lot, total = a.total, at = GetTime(), seen = s.at, gold = GetMoney() or 0 }
            if not pcall(A.PlaceBid, a.id, a.price) then Say("The game refused it.", 1, 0.5, 0.3) return end
            T.bid = bid
            Say("Buying…")
            T.Paint()
            C_Timer.After(5, function() if T.bid ~= bid then return end
                -- (no word from the game: your gold tells whether it went through)
                if (GetMoney() or 0) <= bid.gold - bid.total then T.te:GetScript("OnEvent")(T.te, "AUCTION_HOUSE_PURCHASE_COMPLETED", bid.auction)
                else ns.Safe("prices", T.Lost) end
            end)
            return
        end
        if s.mode == "buy" then
            local q = T.quote
            if s.typed and not (q and q.qty == s.typed) then if not T.asked then Many(s.typed) end return end   -- (typed, its price not asked for yet)
            if not q or q.id ~= s.id or GetTime() - q.at < 0.5 then return end   -- (a price that changed under your click)
            T.quote, T.asked, T.buying = nil, nil, q
            if not pcall(A.ConfirmCommoditiesPurchase, q.id, q.qty) then T.buying = nil; Say("The game refused it.", 1, 0.5, 0.3)
            else
                Say("Buying " .. q.qty .. "…")
                C_Timer.After(15, function()   -- (no answer at all: not held up for good)
                    if T.buying ~= q then return end
                    T.buying = nil
                    if T.win and T.win:IsShown() then
                        Say("No answer from the auction house: look in your mail before you try again.", 1, 0.5, 0.3)
                        ns.Safe("prices", T.Paint)
                    end
                end)
            end
            T.Paint()
            return
        end
        if T.posting or not s.price then return end
        if GetTime() - (s.at or 0) > FRESH then Search(); T.Paint() return end   -- (old: looked up again, then your click)
        local i = Call(C_Container.GetContainerItemInfo, s.bag, s.slot)
        if type(i) ~= "table" or tonumber(Plain(i.itemID)) ~= s.id or i.isLocked then
            Say("It has moved in your bags. Pick it again.", 1, 0.5, 0.3)
            T.sel, T.said = nil, true; T.Paint() return
        end
        if not Idle() then Say("The auction house is busy. Click again in a moment.", 1, 0.5, 0.3) return end
        local ok, confirm
        if s.stacks then ok, confirm = pcall(A.PostCommodity, Loc(s.bag, s.slot), Long(), s.qty, s.price)
        else ok, confirm = pcall(A.PostItem, Loc(s.bag, s.slot), Long(), 1, nil, s.price) end
        if not ok then Say("The game refused it.", 1, 0.5, 0.3) return end
        if confirm == true then Say("The game wants you to confirm this one: use its own Sell tab.", 1, 0.5, 0.3) return end
        local post = { name = s.name, qty = s.qty, price = s.price, line = T.Line(s) }
        T.posting = post
        Say("Putting it up…")
        T.Paint()
        C_Timer.After(6, function()
            if T.posting == post then T.posting = nil; Say("No answer: look under Auctions before you try again.", 1, 0.5, 0.3); T.Paint() end
        end)
    end

    -- Sell, one after the other: put one up (or skip it) and the next in the list that's for the auction house opens at
    -- the same place, its price looked up. What's left of the same one comes first.
    function T.Line(s)   -- the list as it is now: { keys …, at = this one's place }
        local out = { at = 0 }
        for i, x in ipairs(T.Sorted(SellList(), "sell")) do
            out[i] = x.link or x.id
            if x.bag == s.bag and x.slot == s.slot then out.at = i end
        end
        return out
    end
    function T.NextUp(line, same)
        if T.mode ~= "sell" or T.sel or not (T.win and T.win:IsShown()) then return end
        local by = {}
        for i, x in ipairs(T.Sorted(SellList(), "sell")) do
            if x.free > 0 and not x.kind and x.best ~= "vendor" then by[x.link or x.id] = { x = x, i = i } end
        end
        for i = same and line.at or line.at + 1, #line do
            local e = by[line[i]]
            if e then
                if e.i <= (T.top or 0) or e.i > (T.top or 0) + ROWS then T.top = math.max(0, e.i - math.floor(ROWS / 2)) end
                P.Pick(e.x)
                if T.sel then T.sel.auto = true end   -- (no click meant for the last one sells this one)
                return
            end
        end
        T.said = true
        Say("That was the last one for the auction house.", 0.25, 1, 0.25)
        T.Paint()
    end
    function T.Skip()
        local s = T.sel
        if not s or T.posting then return end
        local line = T.Line(s)
        T.sel, T.want = nil, nil
        T.NextUp(line)
    end
    -- the button's words: what it does and the sum; under it, smaller, what each costs and who from
    function T.Face(top, under)
        local f = T.win
        f.go:SetText(under and "" or top)
        f.goTop:SetText(under and top or "")
        f.goSub:SetText(under or "")
    end
    function T.BuyFace(s, on)   -- on: it can be clicked; parts: for the tooltip, each price and seller
        local f, gold = T.win, GetMoney() or 0
        local parts, total, n, top, under = nil, nil, nil, nil, nil
        if not s.stacks then
            local a, p = s.auction, s.plan
            parts = {}
            for i, x in ipairs(p or { a }) do parts[i] = { n = x.lot, price = x.price, who = x.who } end
            total, n = p and p.total or a.total, p and p.n or a.lot
            top = (s.done and s.goal and (s.done .. " of " .. s.goal .. " bought, " .. n .. " more for ") or n > 1 and ("Buy " .. n .. " for ") or "Buy it for ") .. Coins(total)
            under = (#parts > 1 and (#parts .. " clicks or scrolls: ") or "") .. T.Each(parts)
            on = on and total <= gold
        else
            local q = T.quote
            local asked = not (s.typed and not (q and q.qty == s.typed))
            n = asked and q.qty or s.typed
            parts = T.Parts(s, n)
            if asked then
                total = q.total
                if parts and parts.total ~= total then parts = nil end   -- (it changed since the list was read)
                top = "Buy " .. n .. " for " .. Coins(total)
                under = parts and T.Each(parts) or Coins(math.floor(total / n + 0.5)) .. " each on average"
            else
                total = parts and parts.total or 0
                top = T.asked and "Asking the price…" or n > s.listed and ("Only " .. s.listed .. " for sale") or "Get the price of " .. n
                under = parts and ("about " .. Coins(total) .. ": " .. T.Each(parts)) or nil
                on = not T.asked and n <= s.listed
            end
            if asked then f.sub:SetText(InStacks(s.id, n)) end
        end
        if total > gold then top = "Not enough gold: " .. Coins(total); if s.stacks then on = false end end
        T.Face(top, under)
        f.go:SetEnabled(on and true or false)
        f.goTop:SetAlpha(on and 1 or 0.5); f.goSub:SetAlpha(on and 1 or 0.6)
        f.go.parts, f.go.total, f.go.n = parts, total, n
        f.go:Show()
    end
    function T.Tip(b)   -- over the button: what's bought, price by price, and from whom
        if not (b.parts and b.total and b.n and b.n > 0) then return end
        GameTooltip:SetOwner(b, "ANCHOR_TOP")
        GameTooltip:SetText(b.n .. " for " .. Coins(b.total))
        local rows = {}
        for _, p in ipairs(b.parts) do
            local who = p.who and p.who[1] and (p.who[1] .. (p.who.n > 1 and (" and " .. p.who.n - 1 .. " more") or "")) or "seller not told"
            local last = rows[#rows]
            if last and last.price == p.price and last.who == who then last.n = last.n + p.n
            else rows[#rows + 1] = { n = p.n, price = p.price, who = who } end
        end
        for i, x in ipairs(rows) do
            if i > 12 then GameTooltip:AddLine("and " .. #rows - 12 .. " more", 0.6, 0.6, 0.6) break end
            GameTooltip:AddDoubleLine(x.n .. " at " .. Coins(x.price), x.who, 1, 1, 1, 0.7, 0.7, 0.7)
        end
        if b.n > 1 then GameTooltip:AddDoubleLine("Each, on average", Coins(math.floor(b.total / b.n + 0.5)), 1, 0.82, 0, 1, 1, 1) end
        GameTooltip:Show()
    end
    function T.HowMany(d)   -- the field beside 1, 5, 10: so many
        local e = CreateFrame("EditBox", nil, d)
        e:SetSize(58, 22)
        ns.Panel(e, 5, ns.C.btn, ns.C.btnEdge, 1)
        e:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
        e:SetTextColor(1, 0.82, 0); e:SetTextInsets(3, 3, 0, 0); e:SetJustifyH("CENTER")
        e:SetAutoFocus(false); e:SetNumeric(true); e:SetMaxLetters(4)
        e.hint = T.Text(e, "GameFontDisableSmall", "CENTER")
        e.hint:SetPoint("CENTER"); e.hint:SetText("Amount")
        local function Hint() e.hint:SetShown(e:GetText() == "" and not e:HasFocus()) end
        e:SetScript("OnTextChanged", function(self, user)
            Hint()
            local s, n = T.sel, tonumber(self:GetText())
            if not user or not s or s.mode ~= "buy" then return end
            n = n and n > 0 and n or nil
            s.typed = n
            if s.stacks then
                if T.quote and T.quote.qty ~= n then Drop() end
                ns.Safe("prices", T.Paint)
            else ns.Safe("prices", Many, n or 1) end
        end)
        e:SetScript("OnEditFocusGained", function(self) self:HighlightText(); Hint() end)
        e:SetScript("OnEditFocusLost", function(self) self:HighlightText(0, 0); Hint() end)
        e:SetScript("OnEscapePressed", e.ClearFocus)
        e:SetScript("OnEnterPressed", function(self)
            self:ClearFocus()
            local s = T.sel
            if s and s.typed and s.stacks and not T.asked and not (T.quote and T.quote.qty == s.typed) then ns.Safe("prices", Many, s.typed) end
        end)
        return e
    end

    -- ------------------------------ the window
    local function Text(f, font, justify)
        local t = f:CreateFontString(nil, "OVERLAY")
        t:SetFontObject(ns.FontObj(font)); t.wxFont = true
        t:SetJustifyH(justify or "LEFT"); t:SetWordWrap(false)
        return t
    end
    -- money in columns: gold, silver and copper each at its own place, so the prices line up under each other
    local COIN = { "|TInterface\\MoneyFrame\\UI-GoldIcon:12:12:2:0|t", "|TInterface\\MoneyFrame\\UI-SilverIcon:12:12:2:0|t", "|TInterface\\MoneyFrame\\UI-CopperIcon:12:12:2:0|t" }
    T.Text, T.COIN = Text, COIN
    function T.Pct(gain, price)   -- grey: little; yellow: fine; green: good; orange: twice your money or more
        local p = math.floor(gain * 100 / math.max(1, price))
        local c = p >= 100 and "ffff8000" or p >= 50 and "ff40ff40" or p >= 20 and "ffffd100" or "ffaaaaaa"
        return "|c" .. c .. (p > 999 and ">999" or p) .. "%|r"
    end
    local function Coinage(f, font)
        local c = CreateFrame("Frame", nil, f)
        c:SetSize(116, 16)
        local t = {}
        for i, at in ipairs({ -72, -36, 0 }) do
            t[i] = Text(c, font, "RIGHT")
            t[i]:SetPoint("RIGHT", at, 0); t[i]:SetWidth(i == 1 and 44 or 36)
        end
        function c.Set(v, r, g, b)
            v = math.max(0, math.floor(v or 0))
            local n = { math.floor(v / 10000), math.floor(v / 100) % 100, v % 100 }
            for i = 1, 3 do
                t[i]:SetText((i == 3 or v >= (i == 1 and 10000 or 100)) and (n[i] .. COIN[i]) or "")
                t[i]:SetTextColor(r or 1, g or 1, b or 1)
            end
        end
        return c
    end
    local function Row(f, i)
        local r = CreateFrame("Button", nil, f)
        r:SetSize(LW, ROWH - 2)
        r:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -64 - (i - 1) * ROWH)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(26, 26); r.icon:SetPoint("LEFT", 2, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.right = Text(r, "GameFontHighlight", "RIGHT")
        r.right:SetPoint("RIGHT", -6, 0); r.right:SetWidth(100)
        r.price = Coinage(r, "GameFontHighlight")
        r.price:SetPoint("RIGHT", -6, 0)
        r.pct = Text(r, "GameFontHighlightSmall", "RIGHT")   -- (Deals: the gain in percent, beside it)
        r.pct:SetPoint("RIGHT", -4, 0); r.pct:SetWidth(42)
        r.age = Text(r, "GameFontDisableSmall", "RIGHT")   -- (Sell: how old the price is, and how far from the usual, under it)
        r.age:SetPoint("RIGHT", -8, -8); r.age:SetWidth(110)
        r.mid = Text(r, "GameFontDisable", "RIGHT")
        r.mid:SetPoint("RIGHT", -128, 0); r.mid:SetWidth(60)
        r.all = Coinage(r, "GameFontDisable")
        r.all:SetPoint("RIGHT", -128, 0)
        if i % 2 == 1 then
            local z = r:CreateTexture(nil, "BACKGROUND", nil, -1); z:SetAllPoints(); z:SetColorTexture(1, 1, 1, 0.025)
        end
        r.name = Text(r, "GameFontHighlight")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.tail = Text(r, "GameFontHighlight")
        r.tail:SetPoint("LEFT", r.name, "RIGHT", 0, 0)
        r.fav = r:CreateTexture(nil, "OVERLAY")
        r.fav:SetSize(12, 12); r.fav:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 3, -2)
        r.fav:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")   -- (the star)
        r.on = r:CreateTexture(nil, "BACKGROUND"); r.on:SetAllPoints(); r.on:SetColorTexture(1, 0.82, 0, 0.14)
        local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.06)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r:SetScript("OnClick", function(self, button)
            if not self.x then return end
            local web = button == "LeftButton" and (IsAltKeyDown() or IsMetaKeyDown and IsMetaKeyDown())
            ns.Safe("prices", web and T.Web or button == "RightButton" and (T.mode == "sell" and P.Keep or P.Fav) or P.Pick, self.x)
        end)
        r:SetScript("OnEnter", function(self)
            if not self.x then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.x.id)) then GameTooltip:SetText(self.x.name) end
            GameTooltip:AddLine("|cffffd100Right-click:|r " .. (T.mode == "sell" and (self.x.keep and "can be sold again" or "never sell this") or Favs()[FavKey(self.x)] and "not a favorite any more" or "add to your favorites"), 1, 1, 1)
            GameTooltip:AddLine("|cffffd100" .. (IsMacClient and Call(IsMacClient) and "Alt- or Cmd-click" or "Alt-click") .. ":|r price history on the web (wowfah.com)", 1, 1, 1)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        return r
    end
    -- the price as it went: the last 24 hours, each look at it, or the last ten days, the lowest of each. A line from
    -- the lowest to the highest seen (written at its edges, not from nothing); across it in yellow the usual price.
    local CH_H = 120
    local BASE = 1767225600
    local function Chart(f)
        local c = CreateFrame("Frame", nil, f)
        c:SetSize(IW, CH_H)
        c:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -224)
        local bg = c:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, 0.04)
        c.day = K.Button(c, "24 hours", 66, 18, function() ns.db.ahChart = "day"; ns.Safe("prices", T.Paint) end)
        c.day:SetPoint("BOTTOMLEFT", c, "TOPLEFT", 0, 4)
        c.days = K.Button(c, "10 days", 62, 18, function() ns.db.ahChart = "days"; ns.Safe("prices", T.Paint) end)
        c.days:SetPoint("LEFT", c.day, "RIGHT", 6, 0)
        c.sale = K.Button(c, "For sale", 66, 18, function() ns.db.ahChart = "sale"; ns.Safe("prices", T.Paint) end)
        c.sale:SetPoint("LEFT", c.days, "RIGHT", 6, 0)
        c.rows = {}   -- (For sale: how many at each price, and from how many)
        for i = 1, math.max(3, math.floor((CH_H - 6) / 15)) do   -- (as many as there's room for; the wheel for the rest)
            local y = -3 - (i - 0.5) * 15
            local t = { n = Text(c, "GameFontHighlightSmall", "RIGHT"), coins = Coinage(c, "GameFontHighlightSmall"), who = Text(c, "GameFontDisableSmall", "RIGHT") }
            t.n:SetPoint("RIGHT", c, "TOPLEFT", 34, y); t.n:SetWidth(32)
            t.coins:SetPoint("RIGHT", c, "TOPLEFT", 146, y)
            t.who:SetPoint("RIGHT", c, "TOPRIGHT", -6, y); t.who:SetWidth(IW - 158)
            c.rows[i] = t
        end
        c:SetScript("OnMouseWheel", function(self, d)
            self.top = (self.top or 0) - d
            ns.Safe("prices", T.Paint)
        end)
        c:SetScript("OnEnter", function(self) if self.sales then ns.Safe("prices", T.SaleTip, self) end end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        c.change = Text(c, "GameFontHighlightSmall", "RIGHT")
        c.change:SetPoint("BOTTOMRIGHT", c, "TOPRIGHT", 0, 7)
        c.line = c:CreateTexture(nil, "BORDER"); c.line:SetHeight(1); c.line:SetColorTexture(1, 0.82, 0, 0.7)
        c.hi, c.lo = Text(c, "GameFontDisableSmall"), Text(c, "GameFontDisableSmall")
        c.hi:SetPoint("TOPLEFT", 4, -3); c.lo:SetPoint("BOTTOMLEFT", 4, 3)
        c.first, c.last = Text(c, "GameFontDisableSmall"), Text(c, "GameFontDisableSmall", "RIGHT")
        c.first:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -3); c.last:SetPoint("TOPRIGHT", c, "BOTTOMRIGHT", 0, -3)
        c.soon = Text(c, "GameFontDisableSmall", "CENTER")
        c.soon:SetPoint("CENTER", 0, -CH_H / 4); c.soon:SetWidth(IW - 40); c.soon:SetWordWrap(true)
        c.ticks = {}   -- (24 hours: the clock under it, a thin line up from each)
        for i = 1, 4 do
            local t = c:CreateTexture(nil, "BORDER"); t:SetSize(1, CH_H); t:SetColorTexture(1, 1, 1, 0.07)
            t.text = Text(c, "GameFontDisableSmall", "CENTER")
            t.text:SetPoint("TOP", t, "BOTTOM", 0, -3)
            c.ticks[i] = t
        end
        c.dots, c.lines = {}, {}
        for i = 1, LOOKS + 1 do
            local b = CreateFrame("Frame", nil, c)
            b:SetSize(12, CH_H)
            b.dot = b:CreateTexture(nil, "OVERLAY")
            b.dot:SetTexture(ns.UIM .. "circle"); b.dot:SetSize(7, 7)
            b:EnableMouse(true)
            b:SetScript("OnEnter", function(self)
                if not self.e then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(self.when)
                GameTooltip:AddLine(Coins(self.e[2]), 1, 1, 1)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", GameTooltip_Hide)
            c.dots[i] = b
            if c.CreateLine then
                local l = c:CreateLine(nil, "ARTWORK")
                l:SetThickness(2); l:SetColorTexture(0.35, 0.75, 1, 0.8)
                c.lines[i] = l
            end
        end
        return c
    end
    function T.Ladder(s)   -- what's for sale (yours aside), the cheapest first: { price, n, sellers } for each price
        local out = {}
        for _, t in ipairs(s.tiers or {}) do
            local e = out[#out]
            if not e or e.price ~= t[1] then e = { price = t[1], n = 0, parts = {} }; out[#out + 1] = e end
            e.n = e.n + t[2]
            e.parts[#e.parts + 1] = { who = t.who }
        end
        for _, e in ipairs(out) do
            local one = #e.parts == 1 and e.parts[1].who
            e.sellers = one and one.n == 1 and one[1] or T.Sellers(e.parts) or ""
        end
        return out
    end
    function T.PayLabel(s, each)   -- "You pay (3 at this price)"
        local n = 0
        for _, t in ipairs(s.tiers or {}) do if t[1] == each then n = n + t[2] end end
        return n > 0 and ("You pay (" .. n .. " at this price)") or "You pay, each"
    end
    function T.SaleTip(c)   -- all of it at once, over the list
        local list, all = c.sales, 0
        if not list or #list == 0 then return end
        for _, e in ipairs(list) do all = all + e.n end
        GameTooltip:SetOwner(c, "ANCHOR_LEFT")
        GameTooltip:SetText(all .. " for sale")
        local n = 0
        for i, e in ipairs(list) do
            n = n + e.n
            if i > 30 then GameTooltip:AddLine((all - n + e.n) .. " more, up to " .. Coins(list[#list].price), 0.6, 0.6, 0.6) break end
            GameTooltip:AddDoubleLine("|cffffd100" .. e.n .. "x|r  " .. Coins(e.price), e.sellers, 1, 1, 1, 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end
    function T.Told(x, on)   -- what the right-click did: in a bar over the list for some seconds, with a way back
        local f = T.told
        if not f then
            f = CreateFrame("Frame", nil, T.win)
            f:SetSize(LW, 40)
            f:SetPoint("BOTTOMLEFT", T.win, "BOTTOMLEFT", PAD, 8)
            f:SetFrameLevel((T.win:GetFrameLevel() or 0) + 40)
            f:EnableMouse(true)
            local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.13, 0.3, 0.15, 1)
            f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(26, 26); f.icon:SetPoint("LEFT", 8, 0)
            f.text = Text(f, "GameFontHighlight")
            f.text:SetPoint("LEFT", 42, 0); f.text:SetWidth(LW - 126); f.text:SetWordWrap(false)
            f.undo = K.Button(f, "Undo", 66, 22, function() if f.x then ns.Safe("prices", P.Keep, f.x) end end)
            f.undo:SetPoint("RIGHT", -8, 0)
            T.told = f
        end
        f.x = x
        f.icon:SetTexture(x.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        f.text:SetText((on and "|cff40ff40Never sold:|r " or "|cffffd100Can be sold again:|r ") .. (x.name or "it"))
        f:Show()
        local n = (f.n or 0) + 1
        f.n = n
        C_Timer.After(6, function() if f.n == n then f:Hide() end end)
    end
    function T.PaintSale(c, s)   -- true: shown in the chart's place
        local on = s.single or ns.db.ahChart == "sale"   -- (gear: each its own, no history to draw – what's for sale instead)
        c.day:SetShown(not s.single); c.days:SetShown(not s.single)
        c.sale:ClearAllPoints()
        if s.single then c.sale:SetPoint("BOTTOMLEFT", c, "TOPLEFT", 0, 4) else c.sale:SetPoint("LEFT", c.days, "RIGHT", 6, 0) end
        c.sale:SetText((on and "|cffffd100" or "|cffaaaaaa") .. "For sale|r")
        local list = on and T.Ladder(s) or {}
        if c.of ~= s then c.of, c.top = s, 0 end
        c.top = math.max(0, math.min(c.top or 0, #list - #c.rows))
        c.sales = on and list or nil
        c:EnableMouse(on and true or false); c:EnableMouseWheel(on and #list > #c.rows or false)
        for i, t in ipairs(c.rows) do
            local e = list[i + c.top]
            t.n:SetText(e and ("|cffffd100" .. e.n .. "x|r") or "")
            t.coins:SetShown(e ~= nil)
            if e then t.coins.Set(e.price) end
            t.who:SetText(e and e.sellers or "")
        end
        if GameTooltip:IsOwned(c) then if on then T.SaleTip(c) else GameTooltip:Hide() end end
        if not on then return false end
        c.day:SetText("|cffaaaaaa24 hours|r"); c.days:SetText("|cffaaaaaa10 days|r")
        for _, l in ipairs({ c.dots, c.lines, c.ticks }) do for _, x in ipairs(l) do x:Hide(); if x.text then x.text:Hide() end end end
        c.line:Hide()
        for _, t in ipairs({ c.hi, c.lo, c.first, c.last, c.change }) do t:SetText("") end
        if #list > #c.rows then c.first:SetText((c.top + 1) .. "-" .. (c.top + #c.rows) .. " of " .. #list .. " prices, scroll for more") end
        c.soon:SetText(#list == 0 and "None for sale now" or "")
        return true
    end
    local function PaintChart(c, s)
        local on = s and s.at and true or false
        c:SetShown(on)
        if not on or T.PaintSale(c, s) then return end
        local short = ns.db.ahChart ~= "days"
        c.day:SetText((short and "|cffffd100" or "|cffaaaaaa") .. "24 hours|r")
        c.days:SetText((short and "|cffaaaaaa" or "|cffffd100") .. "10 days|r")
        local h, from, to = {}, nil, nil
        if short then
            to = math.floor((time() - BASE) / 60)
            from = to - 1440
            local before
            for _, e in ipairs(P.Looks(s.id)) do
                if e[1] >= from then h[#h + 1] = e else before = e end
            end
            if before and #h > 0 then table.insert(h, 1, { from, before[2] }) end   -- (what it was as the day began)
            if not before and #h > 0 then from = math.max(from, math.min(h[1][1], to - 60)) end   -- (not a day of looks yet: from the first, an hour at least)
            if s.low and #h > 0 and to - h[#h][1] >= 2 then h[#h + 1] = { to, s.low } end
            while #h > #c.dots do table.remove(h, 1) end
        else
            to = Day()
            from = to - DAYS + 1
            for _, e in ipairs(P.History(s.id)) do if e[1] >= from then h[#h + 1] = e end end
        end
        local usual = not short and P.Usual(s.id) or nil
        local hi, lo = usual, usual
        for _, e in ipairs(h) do hi, lo = math.max(hi or e[2], e[2]), math.min(lo or e[2], e[2]) end
        local function X(t) return 8 + (t - from) / (to - from) * (IW - 16) end
        local function Y(p) return hi == lo and CH_H / 2 or 20 + (p - lo) / (hi - lo) * (CH_H - 40) end
        for i, b in ipairs(c.dots) do
            local e, last = h[i], h[i - 1]
            b.e = e
            b:SetShown(e ~= nil)
            local l = c.lines[i]
            if l then l:SetShown(e ~= nil and last ~= nil) end
            if e then
                local x, y = X(e[1]), Y(e[2])
                b:ClearAllPoints(); b:SetPoint("BOTTOM", c, "BOTTOMLEFT", x, 0)
                b.dot:ClearAllPoints(); b.dot:SetPoint("CENTER", b, "BOTTOM", 0, y)
                if i == #h then b.dot:SetVertexColor(1, 1, 1) else b.dot:SetVertexColor(0.35, 0.75, 1) end
                b.when = short and date("%H:%M", BASE + e[1] * 60) or e[1] == Day() and "Today" or date("%d %b", BASE + e[1] * 86400 + 43200)
                if l and last then
                    l:SetStartPoint("BOTTOMLEFT", c, X(last[1]), Y(last[2]))
                    l:SetEndPoint("BOTTOMLEFT", c, x, y)
                end
            end
        end
        c.hi:SetText(hi and Coins(hi) or "")
        c.lo:SetText(lo and lo ~= hi and Coins(lo) or "")
        -- whole hours (or halves, quarters) between the first look and now, four at most, clear of the two at the ends
        local n = 0
        if short then
            local d, step = date("*t", BASE + from * 60), 360
            for _, m in ipairs({ 15, 30, 60, 120, 180, 240 }) do if (to - from) / m <= 4 then step = m break end end
            local past = (d.hour * 60 + d.min) % step
            for t = from + (step - past) % step, to, step do
                local x = X(t)
                if n < #c.ticks and x > 52 and x < IW - 44 then
                    n = n + 1
                    c.ticks[n]:ClearAllPoints(); c.ticks[n]:SetPoint("BOTTOM", c, "BOTTOMLEFT", x, 0)
                    c.ticks[n].text:SetText(date("%H:%M", BASE + t * 60))
                end
            end
        end
        for i, t in ipairs(c.ticks) do t:SetShown(i <= n); t.text:SetShown(i <= n) end
        c.first:SetText(short and date("%H:%M", BASE + from * 60) or date("%d %b", BASE + from * 86400 + 43200))
        c.last:SetText(short and "Now" or "Today")
        c.soon:SetText(#h < 2 and (short and "A new point each time it's looked at" or "A new point each day you scan") or "")
        local pct = #h > 1 and T.Over(s.id, s.low or h[#h][2]) or nil   -- (against its usual price, as in the list and the verdict; not the first dot)
        c.change:SetText(pct and (pct > 0 and ("|cff40ff40+" .. pct .. "%|r") or pct < 0 and ("|cffff6060" .. pct .. "%|r") or "|cffaaaaaaas usual|r") or "")
        c.line:SetShown(usual ~= nil)
        if usual then
            c.line:ClearAllPoints()
            c.line:SetPoint("BOTTOMLEFT", 0, Y(usual)); c.line:SetPoint("BOTTOMRIGHT", 0, Y(usual))
        end
    end
    -- As you type (three letters or more, a moment after the last one): the auction house is asked for what has that in
    -- its name. One question at a time: the newest waits until it takes the next.
    function T.Typed(text, wait)
        text = text:gsub("^%s+", ""):gsub("%s+$", "")
        T.type = #text >= 3 and { text = text, at = GetTime() + wait } or nil
        if T.type then C_Timer.After(wait, function() ns.Safe("prices", T.Ask) end) end
    end
    function T.Ask()
        local q = T.type
        if not q or GetTime() < q.at - 0.01 or not (T.win and T.win:IsShown()) then return end
        if scan then Finish(false, "you searched") end   -- (a search by name takes its place)
        if not Idle() then return end   -- (asked again as it's ready: T.Ready)
        T.type = nil
        if T.query == q.text and T.found then return end
        Drop()
        if T.mode == "sell" then T.mode = "buy" end
        T.deals = nil
        T.sel, T.want, T.said, T.more = nil, nil, nil, nil
        local O = Enum and Enum.AuctionHouseSortOrder
        A.SendBrowseQuery({ searchString = q.text, sorts = { { sortOrder = O and O.Name or 1, reverseSort = false } }, filters = {}, itemClassFilters = {} })
    end
    local function Finder(f)
        local e = CreateFrame("EditBox", nil, f)
        e:SetHeight(24)
        e:SetPoint("TOPLEFT", f, "TOPLEFT", 278, -8)
        e:SetPoint("RIGHT", btn, "LEFT", -10, 0)
        ns.Panel(e, 6, ns.C.btn, ns.C.btnEdge, 1)
        e:SetFontObject(ns.FontObj("GameFontHighlight"))
        e:SetTextInsets(10, 28, 0, 0)
        e:SetJustifyH("LEFT")
        local x = CreateFrame("Button", nil, e)   -- (clears it, and what was found)
        x:SetSize(22, 22); x:SetPoint("RIGHT", -3, 0)
        x.t = Text(x, "GameFontDisable", "CENTER")
        x.t:SetPoint("CENTER"); x.t:SetText("x")
        x:Hide()
        x:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 0.4, 0.3) end)
        x:SetScript("OnLeave", function(self) self.t:SetTextColor(0.5, 0.5, 0.5) end)
        x:SetScript("OnClick", function()
            e:SetText("")
            e:ClearFocus()
            Drop()
            T.sel, T.want, T.query, T.found, T.type, T.top = nil, nil, nil, nil, nil, 0
            ns.Safe("prices", T.Paint)
        end)
        e:SetAutoFocus(false)
        e:SetMaxLetters(60)
        e.hint = Text(e, "GameFontDisable")
        e.hint:SetPoint("LEFT", 10, 0)
        e.hint:SetText("Search: type, and it finds as you go")
        e:SetScript("OnTextChanged", function(self, user)
            self.hint:SetShown(self:GetText() == "")
            x:SetShown(self:GetText() ~= "")
            if user and self:GetText() == "" and T.query then T.query, T.found, T.top, T.type = nil, nil, 0, nil; ns.Safe("prices", T.Paint)
            elseif user then T.Typed(self:GetText(), 0.4) end
        end)
        e:SetScript("OnEscapePressed", e.ClearFocus)
        e:SetScript("OnEnterPressed", function(self)
            local text = self:GetText():gsub("^%s+", ""):gsub("%s+$", "")
            self:ClearFocus()
            if text ~= "" then T.Typed(text, 0) end
        end)
        return e
    end
    -- the game's own tabs, left to right
    local function GameTabs()
        local F, out = AuctionHouseFrame, {}
        for _, b in ipairs(type(F.Tabs) == "table" and F.Tabs or { F.BuyTab or false, F.SellTab or false, F.AuctionsTab or false }) do
            if b and b ~= T.tab and b.HookScript then out[#out + 1] = b end
        end
        return out
    end
    local function Front(tab, on)   -- a tab as the one in front, or not
        local f = on and PanelTemplates_SelectTab or PanelTemplates_DeselectTab
        if tab and f then pcall(f, tab) end
    end
    function T.Tab()
        if T.tab then return end
        local tabs = GameTabs()
        local last = tabs[#tabs]
        local ok, b
        if last then ok, b = pcall(CreateFrame, "Button", "WatchXAuctionTab", AuctionHouseFrame, "PanelTabButtonTemplate") end
        if ok and b then
            b:SetText("WatchX")
            if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 0) end
            b:SetPoint("TOPLEFT", last, "TOPRIGHT", 3, 0)
            Front(b, false)
        else   -- (no tabs like the ones known: a plain button at the same edge)
            b = K.Button(AuctionHouseFrame, "WatchX", 90, 24)
            b:SetPoint("TOPRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -10, -2)
        end
        b:SetScript("OnClick", function() ns.Safe("prices", P.Open, T.deals and "deals" or T.mode or "sell") end)
        T.tab = b
        for _, t in ipairs(tabs) do   -- one of the game's: its own page again
            t:HookScript("OnClick", function(self)
                if not (T.win and T.win:IsShown()) then return end
                if self ~= T.was then T.was = nil end
                T.win:Hide()
            end)
        end
    end
    -- Deals' limits: "Min [5s] Max [5g] [30] %"; all must hold. Each picked from a menu under it, or typed: money as
    -- 5g, 1g 50s, 20c (a number alone: silver)
    local function Short(c)
        if c <= 0 then return "" end
        return (Plainly(c):gsub(" ", ""))
    end
    local function Money(text)
        text = text:lower():gsub(",", ".")
        local v, any = 0, false
        for n, u in text:gmatch("([%d%.]+)%s*([gsc]?)") do
            n = tonumber(n)
            if n then any = true; v = v + n * (u == "g" and 10000 or u == "c" and 1 or 100) end
        end
        return any and math.floor(v + 0.5) or 0
    end
    local function Percent(text) return math.floor(tonumber(text:match("%d+")) or 0) end
    -- show(value): as it stands in the field; read(text): the value typed; picks: the menu's values
    local function Limit(f, w, title, text, get, set, show, read, picks, name)
        local e = CreateFrame("EditBox", nil, f)
        e:SetSize(w, 19)
        ns.Panel(e, 5, ns.C.btn, ns.C.btnEdge, 1)
        e:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
        e:SetTextColor(1, 0.82, 0)
        e:SetTextInsets(2, 2, 0, 0)
        e:SetJustifyH("CENTER")
        e:SetAutoFocus(false); e:SetMaxLetters(10)
        e:SetText(show(get()))
        local m = CreateFrame("Frame", nil, e)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetSize(80, #picks * 20 + 8)
        m:SetPoint("TOP", e, "BOTTOM", 0, -3)
        m:EnableMouse(true)
        ns.Panel(m, 6, ns.C.win, ns.C.btnEdge, 1)
        m:Hide()
        m.rows = {}
        local function Again() T.top = 0; ns.Safe("prices", T.Paint) end
        for i, v in ipairs(picks) do
            local b = K.Button(m, name(v), 72, 18, function()
                set(v)
                e:ClearFocus()
                e:SetText(show(get()))
                m:Hide()
                Again()
            end)
            b:SetPoint("TOP", 0, -5 - (i - 1) * 20)
            m.rows[i] = b
        end
        m:SetScript("OnShow", function()
            GameTooltip:Hide()
            for i, b in ipairs(m.rows) do b:SetText((get() == picks[i] and "|cffffd100" or "|cffffffff") .. name(picks[i]) .. "|r") end
        end)
        pcall(m.RegisterEvent, m, "GLOBAL_MOUSE_DOWN")   -- (a click anywhere else closes it)
        m:SetScript("OnEvent", function(self)
            if self:IsShown() and not self:IsMouseOver() and not e:IsMouseOver() then e:ClearFocus(); self:Hide() end
        end)
        e:SetScript("OnTextChanged", function(self, user) if user then set(read(self:GetText())); Again() end end)
        e:SetScript("OnEditFocusGained", function(self) self:HighlightText(); m:Show() end)
        e:SetScript("OnEditFocusLost", function(self)   -- (a click in the menu takes the focus first: it stays for the pick)
            self:HighlightText(0, 0); self:SetText(show(get()))
            if not m:IsMouseOver() then m:Hide() end
        end)
        e:SetScript("OnHide", function(self) self:ClearFocus(); m:Hide() end)
        e:SetScript("OnEscapePressed", e.ClearFocus)
        e:SetScript("OnEnterPressed", function(self) self:ClearFocus(); m:Hide() end)
        e:SetScript("OnEnter", function(self)
            if m:IsShown() then return end
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(title)
            GameTooltip:AddLine(text, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        e:SetScript("OnLeave", GameTooltip_Hide)
        return e
    end
    function T.Limits(f)
        local function Word(text, after, gap)
            local t = T.Text(f, "GameFontDisableSmall")
            t:SetText(text); t:SetPoint("LEFT", after, "RIGHT", gap, 0)
            return t
        end
        local how = " Click to pick, or type it: 5g, 1g 50s, 20c. A number alone is silver."
        f.minT = Word("Min", f.watchB, 6)
        f.gainB = Limit(f, 48, "Least you gain", "In all, for up to 20 of it." .. how, MinGain, function(v) ns.db.ahGain = v end, Short, Money,
            { 0, 100, 500, 1000, 2500, 5000, 10000, 50000, 100000 }, function(v) return v == 0 and "Any" or Short(v) end)
        f.gainB:SetPoint("LEFT", f.minT, "RIGHT", 4, 0)
        f.maxW = Word("Max", f.gainB, 6)
        f.maxB = Limit(f, 48, "Most you pay for one", "Empty: no limit." .. how, MaxPrice, function(v) ns.db.ahMax = v end, Short, Money,
            { 0, 500, 1000, 5000, 10000, 20000, 50000, 100000, 500000, 1000000 }, function(v) return v == 0 and "No limit" or Short(v) end)
        f.maxB:SetPoint("LEFT", f.maxW, "RIGHT", 4, 0)
        f.pctB = Limit(f, 30, "Least you gain, in percent", "Of what you pay. Click to pick, or type your own.", MinPct, function(v) ns.db.ahPct = v end,
            tostring, Percent, { 10, 20, 30, 40, 50, 60, 70, 80, 90, 100 }, function(v) return v .. "%" end)
        f.pctB:SetPoint("LEFT", f.maxB, "RIGHT", 6, 0)
        f.pctT = Word("%", f.pctB, 3)
    end
    local function Build()
        local F = AuctionHouseFrame
        local f = CreateFrame("Frame", "WatchXTrade", F)
        f:Hide()
        f:SetPoint("TOPLEFT", F, "TOPLEFT", 4, -22)
        f:SetPoint("BOTTOMRIGHT", F, "BOTTOMRIGHT", -4, 28)   -- (your gold stays in sight under it)
        f:EnableMouse(true)
        local bg = f:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(ns.C.win[1], ns.C.win[2], ns.C.win[3], 1)
        local wide, high = (F:GetWidth() or 800) - 8, (F:GetHeight() or 538) - 50
        if wide < 700 then wide = 792 end
        if high < 400 then high = 488 end
        LW = wide - RW - 3 * PAD
        ROWS = math.max(6, math.floor((high - 74) / ROWH))
        Button(f)
        f.sellB = K.Button(f, "Sell", 62, 24, function() ns.Safe("prices", P.Open, "sell") end)
        f.sellB:SetPoint("TOPLEFT", 68, -8)   -- (past the portrait)
        f.buyB = K.Button(f, "Buy", 62, 24, function() ns.Safe("prices", P.Open, "buy") end)
        f.buyB:SetPoint("LEFT", f.sellB, "RIGHT", 6, 0)
        f.dealB = K.Button(f, "Deals", 62, 24, function() ns.Safe("prices", P.Open, "deals") end)
        f.dealB:SetPoint("LEFT", f.buyB, "RIGHT", 6, 0)
        f.watchB = K.Button(f, "Watch", 50, 19, function() ns.Safe("prices", T.Watching) end)
        f.watchB:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(T.watch and "Watching: click to stop" or "Watch for deals")
            GameTooltip:AddLine("Green: on. Scans the auction house, then keeps looking up the ones that could be a deal while Deals is open. The whole auction house again every ten minutes: that one waits while you have an item open. Up right: how far it is, and looks for your snipe list every few seconds in between. A sound, and the item opened, when something comes. You click to buy: the game doesn't let an addon do that.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        f.watchB:SetScript("OnLeave", GameTooltip_Hide)
        f.watchB:SetPoint("TOPLEFT", PAD, -39)
        T.Limits(f)
        f.find = Finder(f)
        f.h2 = Text(f, "GameFontDisableSmall", "RIGHT")
        f.h2:SetPoint("TOPRIGHT", f, "TOPLEFT", PAD + LW - 130, -43)
        f.h3 = Text(f, "GameFontDisableSmall", "RIGHT")
        f.h3:SetPoint("TOPRIGHT", f, "TOPLEFT", PAD + LW - 8, -43)
        f.favB = K.Button(f, "Favorites", 66, 19, function() T.List("favs") end)
        f.favB:SetPoint("TOPLEFT", PAD, -39)
        f.useB = K.Button(f, "Consumables", 92, 19, function() T.List("use") end)
        f.useB:SetPoint("LEFT", f.favB, "RIGHT", 4, 0)
        f.logB = K.Button(f, "Bought", 52, 19, function() T.List("log") end)
        f.logB:SetPoint("LEFT", f.useB, "RIGHT", 4, 0)
        f.snipeB = K.Button(f, "Snipe", 46, 19, function() T.List("snipe") end)
        f.snipeB:SetPoint("LEFT", f.logB, "RIGHT", 4, 0)
        f.only = {}
        for i, o in ipairs(ONLY) do
            local b = K.Button(f, o[2], o[3], 19, function() T.only = o[1]; T.top = 0; ns.Safe("prices", T.Paint) end)
            if i == 1 then b:SetPoint("TOPLEFT", PAD, -39) else b:SetPoint("LEFT", f.only[i - 1], "RIGHT", 4, 0) end
            f.only[i] = b
        end
        f.rows = {}
        for i = 1, ROWS do f.rows[i] = Row(f, i) end
        f:EnableMouseWheel(true)
        f:SetScript("OnMouseWheel", function(_, d)
            T.top = math.max(0, (T.top or 0) - d * 3)
            T.Paint()
            -- (near the end of what was found, and there's more: the next ones)
            if T.mode == "buy" and T.query and T.found and not T.full and not T.more and not scan and T.top + 2 * ROWS >= #T.found and Idle() then
                T.more = true
                pcall(A.RequestMoreBrowseResults)
            end
        end)
        local rule = f:CreateTexture(nil, "ARTWORK")
        rule:SetPoint("TOPLEFT", PAD, -61); rule:SetSize(LW, 1); rule:SetColorTexture(1, 1, 1, 0.12)
        for i = 1, 3 do T.Header(f, i) end
        f.h1 = Text(f, "GameFontDisableSmall")
        f.h1:SetPoint("TOPLEFT", PAD + 36, -46)
        -- the one picked
        local d = CreateFrame("Frame", nil, f)
        d:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -42)
        d:SetSize(RW, high - 52)
        ns.Panel(d, 8, ns.C.card, ns.C.line, 1)
        f.icon = d:CreateTexture(nil, "ARTWORK")
        f.icon:SetSize(36, 36); f.icon:SetPoint("TOPLEFT", 10, -10); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.pick = Text(d, "GameFontHighlight")
        f.pick:SetPoint("TOPLEFT", 54, -12); f.pick:SetWidth(IW - 68)
        f.sub = Text(d, "GameFontDisableSmall")
        f.sub:SetPoint("TOPLEFT", 54, -31); f.sub:SetWidth(IW - 112)
        -- its price history on the web: a button under the star, and the picture
        f.web = K.Button(d, "wowfah", 62, 18, function() if T.sel then ns.Safe("prices", T.Web, T.sel) end end)
        f.web:SetPoint("TOPRIGHT", -10, -31)
        f.pic = CreateFrame("Button", nil, d)
        f.pic:SetAllPoints(f.icon)
        f.pic:SetScript("OnClick", function() if T.sel then ns.Safe("prices", T.Web, T.sel) end end)
        for _, b in ipairs({ f.web, f.pic }) do
            b:HookScript("OnEnter", function(self)
                if not T.sel then return end
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText("Price history on the web")
                GameTooltip:AddLine("Click: its page on wowfah.com" .. (ns.db.ahWeb and ", in your browser." or ", a link to copy. /wx web: opened by the bridge."), 1, 1, 1)
                GameTooltip:Show()
            end)
            b:HookScript("OnLeave", GameTooltip_Hide)
        end
        f.star = CreateFrame("Button", nil, d)
        f.star:SetSize(20, 20); f.star:SetPoint("TOPRIGHT", -8, -8)
        f.star.tex = f.star:CreateTexture(nil, "ARTWORK")
        f.star.tex:SetAllPoints(); f.star.tex:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
        f.star:SetScript("OnClick", function() if T.sel then ns.Safe("prices", P.Fav, T.sel) end end)
        f.star:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(T.sel and Favs()[FavKey(T.sel)] and "Not a favorite any more" or "Add to your favorites")
            GameTooltip:Show()
        end)
        f.star:SetScript("OnLeave", GameTooltip_Hide)
        f.empty = Text(d, "GameFontDisable", "CENTER")
        f.empty:SetPoint("CENTER", 0, 20); f.empty:SetWidth(IW - 40); f.empty:SetWordWrap(true)
        f.band = d:CreateTexture(nil, "BORDER")
        f.band:SetPoint("TOPLEFT", 10, -54); f.band:SetSize(IW, 24)
        f.verdict = Text(d, "GameFontNormal")
        f.verdict:SetPoint("LEFT", f.band, "LEFT", 8, 0); f.verdict:SetWidth(IW - 16)
        f.stats = {}
        for i = 1, 5 do
            local l = { label = Text(d, "GameFontDisableSmall"), text = Text(d, "GameFontHighlightSmall", "RIGHT"), coins = Coinage(d, "GameFontHighlightSmall") }
            local y = -86 - (i - 1) * 18
            l.label:SetPoint("TOPLEFT", 10, y)
            l.text:SetPoint("TOPRIGHT", d, "TOPLEFT", 10 + IW, y)
            l.coins:SetPoint("RIGHT", d, "TOPLEFT", 10 + IW, y - 6)
            f.stats[i] = l
        end
        f.note = Text(d, "GameFontHighlightSmall")
        f.note:SetPoint("TOPLEFT", 10, -178); f.note:SetSize(IW, 26)
        f.note:SetWordWrap(true); f.note:SetJustifyV("TOP")
        CH_H = math.max(50, math.min(150, high - 52 - 224 - 122))
        f.chart = Chart(d)
        f.many = {}
        local x = 10
        for i, w in ipairs({ 45, 45, 81, 81 }) do
            f.many[i] = K.Button(d, "1", w, 22, function(self) ns.Safe("prices", Many, self.stack and T.sel and NextStack(T.sel) or self.n) end)
            f.many[i]:SetPoint("BOTTOMLEFT", x, 48)
            x = x + w + 6
        end
        f.much = T.HowMany(d)
        f.much:SetPoint("BOTTOMLEFT", 10 + 212, 48)
        f.snipe = SnipeBox(d)
        f.long = {}
        for i = 1, 3 do
            local w = (IW - 12) / 3
            f.long[i] = K.Button(d, HOURS[i] .. " hours", w, 22, function() ns.db.ahLong = i; ns.Safe("prices", T.Paint) end)
            f.long[i]:SetPoint("BOTTOMLEFT", 10 + (i - 1) * (w + 6), 74)
        end
        f.go = K.Button(d, "", IW, 36, function()
            local s = T.sel
            f.much:ClearFocus()
            if s then s.first = s.plan and s.plan.most or nil end   -- (your own click: these prices are fine)
            ns.Safe("prices", Go)
        end)
        f.goTop, f.goSub = Text(f.go, "GameFontHighlight", "CENTER"), Text(f.go, "GameFontHighlightSmall", "CENTER")
        f.goTop:SetPoint("TOP", 0, -4)
        f.goSub:SetPoint("BOTTOM", 0, 4); f.goSub:SetWidth(IW - 10); f.goSub:SetTextColor(0.85, 0.85, 0.85)
        f.go:HookScript("OnEnter", function(self) ns.Safe("prices", T.Tip, self) end)
        f.go:HookScript("OnLeave", GameTooltip_Hide)
        f.skip = K.Button(d, "Skip", 52, 36, function() ns.Safe("prices", T.Skip) end)
        f.skip:SetPoint("BOTTOMRIGHT", d, "BOTTOMLEFT", 10 + IW, 8)
        f.go:EnableMouseWheel(true)
        f.go:SetScript("OnMouseWheel", function() ns.Safe("prices", T.Wheel, Go) end)
        f.go:SetPoint("BOTTOMLEFT", 10, 8)
        local gf = f.go:CreateTexture(nil, "BORDER", nil, 2)
        gf:SetPoint("TOPLEFT", 2, -2); gf:SetPoint("BOTTOMRIGHT", -2, 2); gf:SetColorTexture(0.2, 0.5, 0.22, 0.75)
        f.go:HookScript("OnDisable", function() gf:Hide() end)   -- (green only when it can be clicked)
        f.go:HookScript("OnEnable", function() gf:Show() end)
        f:SetScript("OnHide", function(self)   -- (gone with the auction house, too)
            T.Under(false)
            Drop()
            T.want, T.sel, T.watch, P.quiet = nil, nil, nil, nil
            T.keys, T.asking, T.look = nil, nil, nil   -- (a look-up not sent yet would stop the next watch and the next check)
            self:Hide()
            Front(T.tab, false)
            if T.was then Front(T.was, true); T.was = nil end
        end)
        T.win = f
    end
    function T.List(which)   -- Buy's Favorites or Consumables
        ns.db.ahList = which
        Drop()
        T.sel, T.want, T.said, T.query, T.found, T.type, T.top = nil, nil, nil, nil, nil, nil, 0
        T.win.find:SetText("")
        ns.Safe("prices", T.Paint)
    end
    local function Knows()   -- (what RESELL has to go by)
        local n = T.usuals or 0
        return n == 0 and "\n\nRESELL: no usual prices known yet. It takes a few scans over an hour, better two days."
            or "\n\nRESELL: goes by the usual price of " .. n .. " items."
    end
    -- a click on a list's header sorts by it: the most first, the least first, then as it was. Kept for each list
    -- (db.ahSort: { sell/deal/buy/snipe/log = { column, up[, second column, up] } }). Column 1, 2: the two headers, 3: the percent.
    function T.Kind()
        if T.mode == "sell" then return "sell" end
        if T.query then return "buy" end
        if T.deals then return "deal" end
        local tab = BuyTab()
        return (tab == "log" or tab == "snipe") and tab or "buy"
    end
    function T.Value(kind, col, x)   -- nil: nothing to sort by (last, both ways)
        if kind == "sell" then
            if not x.ah or x.best == "vendor" or x.free == 0 or x.kind then return nil end
            if col == 1 then return x.ah * x.free elseif col == 2 then return x.ah end
            return (T.Over(x.id, x.ah))
        elseif kind == "deal" then
            if col == 1 then return x.ah elseif col == 2 then return x.gain end
            return x.gain and x.ah and x.ah > 0 and x.gain / x.ah or nil
        end
        if col == 2 then return x.ah end
        if kind == "snipe" then return x.max end
        return tonumber(x.listed or (select(2, P.Get(x.id))))
    end
    function T.Sorted(list, kind)
        kind = kind or T.Kind()
        local by = ns.db.ahSort and ns.db.ahSort[kind]
        if not by then return list end
        local t = {}
        for i, x in ipairs(list) do t[i] = { x = x, i = i, v = T.Value(kind, by[1], x) } end
        if by[3] then   -- (by two at once: each one's place by the first and by the second, added up; the lowest sum first)
            local sum = {}
            for c = 1, 3, 2 do
                local o = {}
                for i, x in ipairs(list) do o[i] = { i = i, v = T.Value(kind, by[c], x) } end
                table.sort(o, function(a, b)
                    if a.v == b.v then return a.i < b.i end
                    if a.v == nil or b.v == nil then return b.v == nil end
                    if by[c + 1] then return a.v < b.v end
                    return a.v > b.v
                end)
                local place = 0
                for n, e in ipairs(o) do
                    if n == 1 or e.v ~= o[n - 1].v then place = n end   -- (alike: the same place)
                    sum[e.i] = (sum[e.i] or 0) + place + (e.v == nil and #list * 2 or 0)
                end
            end
            table.sort(t, function(a, b) if sum[a.i] ~= sum[b.i] then return sum[a.i] < sum[b.i] end return a.i < b.i end)
            for i, e in ipairs(t) do t[i] = e.x end
            return t
        end
        table.sort(t, function(a, b)
            if a.v ~= b.v then
                if a.v == nil or b.v == nil then return b.v == nil end
                if by[2] then return a.v < b.v end
                return a.v > b.v
            end
            return a.i < b.i
        end)
        for i, e in ipairs(t) do t[i] = e.x end
        return t
    end
    function T.SortBy(col, both)   -- both (Shift): this one too, beside the one it's sorted by
        local kind = T.Kind()
        ns.db.ahSort = ns.db.ahSort or {}
        local by = ns.db.ahSort[kind]
        if both and by and kind ~= "log" then
            local low = kind == "deal" and col == 1   -- (a deal's price: the cheapest first, to begin with)
            if by[1] == col then by = { col, not by[2], by[3], by[4] }
            elseif by[3] ~= col then by = { by[1], by[2] or false, col, low }
            elseif (by[4] or false) == low then by = { by[1], by[2] or false, col, not low }
            else by = { by[1], by[2] or nil } end
        elseif kind == "log" and col == 1 then by = nil   -- (when: that's how it lies)
        elseif not by or by[1] ~= col then by = { col }
        elseif not by[2] then by = { col, true }
        else by = nil end
        ns.db.ahSort[kind] = by
        T.top = 0
        T.Paint()
    end
    function T.Header(f, i)   -- the i-th one, to be clicked
        local h = i == 3 and Text(f, "GameFontDisableSmall", "RIGHT") or f["h" .. i + 1]
        if i == 3 then f.h4 = h; h:SetText("%") end
        local b = CreateFrame("Button", nil, f)
        b:SetPoint("TOPLEFT", h, "TOPLEFT", -4, 4); b:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", 4, -4)
        b:SetScript("OnClick", function() ns.Safe("prices", T.SortBy, i, IsShiftKeyDown()) end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(i == 3 and (T.mode == "sell" and "Over or under its usual price" or "What you gain, of what you pay") or "Sort by this")
            GameTooltip:AddLine("Click: the most first. Again: the least first. Once more: as it was.", 1, 1, 1, true)
            GameTooltip:AddLine("Shift-click a second one: by both at once, those that do well in both first.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        f.heads = f.heads or {}
        f.heads[i] = { text = h, button = b }
    end
    function T.Heads(f)   -- the one it's sorted by: gold, with an arrow
        local kind = T.Kind()
        local by, pct = ns.db.ahSort and ns.db.ahSort[kind], kind == "sell" or kind == "deal"
        f.h4:SetPoint("TOPRIGHT", f, "TOPLEFT", PAD + LW - (kind == "deal" and 6 or 102), -43)
        f.h4:SetText("%")
        f.h4:SetShown(pct); f.heads[3].button:SetShown(pct)
        for i, h in ipairs(f.heads) do
            local at = by and (by[1] == i and 2 or by[3] == i and 4)
            if at then
                h.text:SetText("|cffffd100" .. (h.text:GetText() or "") .. "|r|TInterface\\Buttons\\Arrow-" .. (by[at] and "Up" or "Down") .. "-Up:10:10:1:-2|t")
            end
        end
    end
    function T.Later(missing)   -- names or colors the game hadn't yet: painted again as they come (asked ten times, no more)
        if not missing then T.tries = nil return end
        if T.again2 or (T.tries or 0) >= 10 then return end
        T.again2, T.tries = true, (T.tries or 0) + 1
        C_Timer.After(0.5, function() T.again2 = nil; ns.Safe("prices", T.Paint) end)
    end
    function T.Paint()
        local f, s = T.win, T.sel
        if not (f and f:IsShown()) then return end
        local sell = T.mode == "sell"
        f.sellB:SetText((sell and "|cffffd100" or "|cffaaaaaa") .. "Sell|r")
        local deal = not sell and T.deals and not T.query
        f.buyB:SetText(((sell or T.deals) and "|cffaaaaaa" or "|cffffd100") .. "Buy|r")
        f.dealB:SetText((T.deals and "|cffffd100" or "|cffaaaaaa") .. "Deals|r")
        for _, b in ipairs({ f.watchB, f.minT, f.gainB, f.pctB, f.pctT, f.maxW, f.maxB }) do b:SetShown(deal and true or false) end
        f.watchB:SetText(T.watch and "|cff40ff40Watch|r" or "|cffaaaaaaWatch|r")
        f.h1:SetText("")
        for i, b in ipairs(f.only) do
            b:SetShown(sell)
            b:SetText((T.only == ONLY[i][1] and "|cffffd100" or "|cffaaaaaa") .. ONLY[i][2] .. "|r")
        end
        for _, b in ipairs({ f.favB, f.useB, f.logB, f.snipeB }) do b:SetShown(not sell and not deal) end
        local tab = not T.query and not deal and BuyTab() or nil
        f.favB:SetText((tab == "favs" and "|cffffd100" or "|cffaaaaaa") .. "Favorites|r")
        f.useB:SetText((tab == "use" and "|cffffd100" or "|cffaaaaaa") .. "Consumables|r")
        f.logB:SetText((tab == "log" and "|cffffd100" or "|cffaaaaaa") .. "Bought|r")
        f.snipeB:SetText((tab == "snipe" and "|cffffd100" or "|cffaaaaaa") .. "Snipe|r")
        f.h2:SetText(sell and "All of them" or deal and "Price" or tab == "log" and not sell and "When" or tab == "snipe" and not sell and "Your price" or "For sale")
        f.h2:SetPoint("TOPRIGHT", f, "TOPLEFT", PAD + LW - (deal and 148 or 130), -43)
        f.h3:SetPoint("TOPRIGHT", f, "TOPLEFT", PAD + LW - (deal and 48 or 8), -43)
        f.h3:SetText(deal and "Gain" or not sell and tab == "log" and "Paid each" or "Price each")
        T.Heads(f)
        local list = T.Sorted(sell and SellList() or NeedList())
        T.top = math.min(T.top or 0, math.max(0, #list - ROWS))
        local missing = false
        for i, r in ipairs(f.rows) do
            local x = list[i + T.top]
            r.x = x
            r:SetShown(x ~= nil)
            if x then
                if not x.name then Named(x) end
                if x.hex == nil then
                    local J = ns.Journal
                    local q = J.Quality(x.id)
                    if q then x.hex = J.QualityHex(q) or "" end
                end
                if not x.name or x.hex == nil then missing = true end
                if x.xp == nil then x.xp = P.XPFood(x.id) end
                r.icon:SetTexture(x.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                r.name:SetText((x.xp and "|cffbf80ffXP|r " or "") .. (x.hex or "") .. (x.name or "…") .. "|r")
                r.tail:SetText(((sell and x.count > 1) and (" |cffaaaaaax" .. x.count .. "|r") or (not sell and x.count and x.count > 0) and (" |cffaaaaaa(have " .. x.count .. ")|r") or x.n and (" |cffaaaaaax" .. x.n .. "|r") or "")
                    .. ((not sell and not x.n and InMail(x.id) > 0) and (" |cff40ff40+" .. InMail(x.id) .. " bought|r") or "")
                    )
                local wide = sell or x.gain or x.max
                r.name:SetWidth(0)   -- (a long name is cut, never how many)
                local room = LW - 36 - (x.why and not sell and 252 or wide and 246 or 192) - (r.tail:GetStringWidth() or 0)
                r.name:SetWidth(math.max(40, math.min(math.ceil(r.name:GetStringWidth() or 0) + 1, room)))
                local all = sell and x.ah and x.best ~= "vendor" and x.free > 1
                r.all:SetShown(all and true or false)
                if all then r.all.Set(x.ah * x.free, 0.6, 0.6, 0.6) end
                if x.gain and not sell then r.all:Show(); r.all.Set(x.gain, 0.25, 1, 0.25) end
                if x.max and not sell then r.all:Show(); r.all.Set(x.max, 1, 0.82, 0) end
                r.pct:SetText(x.gain and not sell and T.Pct(x.gain, x.ah) or "")
                r.mid:SetText((wide or x.why) and "" or x.when or tostring(x.listed or select(2, P.Get(x.id)) or ""))
                r.price:Hide()
                local when = sell and x.free > 0 and not x.kind and select(3, P.Get(x.id)) or nil
                local up = (x.why and not sell or sell and (when or T.asking and T.asking.ids[x.id])) and 7 or 0
                local dl = x.why and not sell   -- (Deals: the price first, what it is under it; then the gain and its percent)
                r.price:SetPoint("RIGHT", dl and -146 or -6, up)
                r.all:SetPoint("RIGHT", dl and -46 or -128, dl and 0 or up)
                r.age:SetPoint("RIGHT", dl and -148 or -8, -8)
                r.right:SetPoint("RIGHT", -6, up)
                local over = when and x.best ~= "vendor" and T.Over(x.id, x.ah) or nil   -- (how far from its usual price: beside its age, stronger from 10%)
                over = over and ((over >= 10 and "|cff40ff40+" or over > 0 and "|cff8fbf8f+" or over <= -10 and "|cffff8060" or over < 0 and "|cffc09a90" or "|cffaaaaaa") .. over .. "%|r  ") or ""
                r.age:SetText(up == 0 and "" or not sell and (x.why == "vendor" and "|cffffd100VENDOR|r" or x.why == "snipe" and "|cffff66ccSNIPE|r" or "|cff59bfffRESELL|r") or T.asking and T.asking.ids[x.id] and "|cffffd100checking…|r" or T.none and T.none[x.id] and "none for sale now"
                    or over .. (time() - when < 120 and "|cff40ff40now|r" or P.Age(when) .. " ago"))
                r.fav:SetShown(Favs()[FavKey(x)] ~= nil)
                if sell and (x.free == 0 or x.kind) then r.right:SetText(x.keep and "|cffaaaaaaNEVER SELL|r" or "|cffff8026QUEST|r")
                elseif x.best == "vendor" then r.right:SetText("|cffffd100VENDOR|r")
                else
                    r.right:SetText(x.ah and "" or "|cff808080no price|r")
                    if x.ah then
                        local usual, days
                        if not sell and not x.n then usual, days = P.Usual(x.id) end   -- (Buy: green under the usual price, red well over)
                        r.price:Show()
                        if usual and days >= 2 and x.ah <= usual * 0.85 then r.price.Set(x.ah, 0.25, 1, 0.25)
                        elseif usual and days >= 2 and x.ah >= usual * 1.25 then r.price.Set(x.ah, 1, 0.4, 0.3)
                        else r.price.Set(x.ah) end
                    end
                end
                r.on:SetShown(s ~= nil and (sell and s.bag == x.bag and s.slot == x.slot or not sell and s.id == x.id))
            end
        end
        if s and s.unnamed and s.key then   -- (the game hadn't its name as it was opened)
            local k = { key = s.key }
            Named(k)
            if k.name then s.name, s.icon, s.unnamed = k.name, s.icon or k.icon, nil end
        end
        f.pick:SetText(s and s.name or "")
        T.Later(missing)
        f.sub:SetText("")
        f.icon:SetShown(s ~= nil)
        if s then f.icon:SetTexture(s.icon or ns.ItemIcon(s.id) or "Interface\\Icons\\INV_Misc_QuestionMark") end
        f.empty:SetText(s and "" or sell and (#list == 0 and T.only and "None of that kind in your bags." or "Pick what to sell.") or T.query and (T.found and (#T.found == 0 and "Nothing found." or (#T.found .. (T.full and "" or "+") .. " found. Pick one.")) or "Searching…")
            or deal and (scan and "Reading the auction house…" or #list > 0 and (#list .. " for sale for less than they bring.\n\n|cffff66ccSNIPE|r: from your own list, at your price.\n|cffffd100VENDOR|r: buy it, sell it to a vendor.\n|cff59bfffRESELL|r: under its usual price here, sell it again.")
                or not T.whole and "The auction house isn't read yet since you logged in.\nClick Scan prices, or Watch."
                or #deals > 0 and (#deals .. " found, but none within your limits.\nChange the limits above the list." .. Knows())
                or next(fresh) and "No deals right now.\nTurn on Watch, and you hear it when one comes." .. Knows() or "Click Scan prices to look for deals.")
            or tab == "favs" and (#list == 0 and "No favorites yet.\nSearch for something, then right-click it or click its star." or "Your favorites.\nPick one, or search for anything.")
            or tab == "snipe" and (#list == 0 and "Nothing to snipe yet.\nSearch for something, pick it, and type the most you'd pay under its chart." or "Watch in Deals looks for these, and opens one that comes at your price.")
            or tab == "log" and (#list == 0 and "Nothing bought yet.\nWhat you buy from now on is listed here." or "What you've bought.\nPick one to buy more.")
            or "What your class uses at your level.\nPick one, or search for anything.")
        f.star:SetShown(s ~= nil)
        f.web:SetShown(s ~= nil)
        f.snipe.Set(s)
        if s then
            local fav = Favs()[FavKey(s)] ~= nil
            f.star.tex:SetDesaturated(not fav); f.star.tex:SetAlpha(fav and 1 or 0.4)
        end
        if not s and not T.said then Say("") end
        if not (s and s.at and (s.price or not sell)) or (s and not sell and not s.low) then T.Verdict(); T.Stats() end
        PaintChart(f.chart, s)
        for i, b in ipairs(f.long) do
            b:SetShown(s ~= nil and sell and s.at ~= nil and s.price ~= nil)
            b:SetText((i == Long() and "|cffffd100" or "|cffaaaaaa") .. HOURS[i] .. " hours|r")
        end
        f.much:SetShown(s ~= nil and not sell and s.at ~= nil and s.low ~= nil and (s.stacks or s.single == false) and true or false)
        if f.much.s ~= s then f.much.s = s; f.much:SetText("") end
        f.skip:SetShown(s ~= nil and sell)
        f.go:SetWidth(sell and IW - 58 or IW)
        local left = 10
        for i, w in ipairs(sell and { 45, 45, 81, 81 } or { 28, 28, 56, 76 }) do
            f.many[i]:SetWidth(w)
            f.many[i]:SetPoint("BOTTOMLEFT", left, 48)
            left = left + w + 6
        end
        local steps = sell and { 1, 5, "stack" } or { 1, 5, 10, "stack" }
        for i, b in ipairs(f.many) do
            b.stack = steps[i] == "stack"
            b.n = not b.stack and steps[i] or nil
            local every = s and not sell and s.why and (s.under or 0) > 0 and b.n == 10   -- (a deal: as many as are that cheap)
            if every and s.why ~= "vendor" and s.under > 20 then every = nil end   -- (never thousands to sell again)
            if every then b.n = s.under end
            b:SetText(b.stack and ("Stack (" .. (s and StackOf(s.id) or 20) .. ")") or b.n and ((s and (sell and s.qty or T.quote and T.quote.qty) == b.n and "|cffffd100" or "|cffffffff") .. (every and ("All (" .. b.n .. ")") or b.n) .. "|r") or ("All" .. (s and s.max and (" (" .. s.max .. ")") or "")))
            local lot = s and not sell and s.at and s.stacks == false and s.single == false and s.lots[i]
            if lot and #s.lots == 1 and lot.lot == 1 then lot = nil end   -- (one at a time: nothing to choose)
            if lot then
                b.stack, b.n = nil, lot.lot
                b:SetText(((s.goal and s.goal == lot.lot or not s.goal and lot == s.auction) and "|cffffd100" or "|cffffffff") .. lot.lot .. "|r")
            end
            if s and not sell and s.at and s.ones then   -- (so many clicks)
                lot, b.stack, b.n = true, nil, ({ 1, 5, 10, 20 })[i]
                b:SetText(((s.goal or 1) == b.n and "|cffffd100" or "|cffffffff") .. b.n .. "|r")
            end
            b:SetShown(lot and true or s ~= nil and s.at ~= nil and s.stacks and (sell and s.price ~= nil or not sell and s.low ~= nil) and true or false)
        end
        local go = f.go
        go:Hide()
        go.parts = nil
        if s and sell and s.at and s.price then
            local ok, dep
            if s.stacks then ok, dep = pcall(A.CalculateCommodityDeposit, s.id, Long(), s.qty)
            else ok, dep = pcall(A.CalculateItemDeposit, Loc(s.bag, s.slot), Long(), 1) end
            dep = ok and tonumber(Plain(dep))
            if s.stacks then f.sub:SetText(InStacks(s.id, s.qty)) end
            if not T.posting then
                T.Judge(s, dep)
                if P.XPFood(s.id) then f.verdict:SetText((f.verdict:GetText() or "") .. "  |cffbf80ffXP FOOD|r") end
            end
            T.Face("Sell " .. s.qty .. " for " .. Coins(s.price * s.qty))
            go:SetEnabled(not T.posting and (not dep or dep <= (GetMoney() or 0)))
            go:Show()
        elseif s and not sell and not s.stacks and s.auction then
            T.BuyFace(s, not T.bid)
        elseif s and not sell and s.stacks and s.at and s.low and (T.quote and T.quote.id == s.id or s.typed) then
            T.BuyFace(s, true)
        end
        if GameTooltip:IsOwned(go) then if go:IsShown() and go.parts then T.Tip(go) else GameTooltip:Hide() end end
    end
    -- the game's own list is still open under WatchX's tab, and took in every row of a scan where nobody sees it: while
    -- the tab is in front it isn't told of answers. What it listened to is given back as the tab goes.
    function T.Under(on)
        local b = AuctionHouseFrame and AuctionHouseFrame.BrowseResultsFrame
        if not (b and b.IsEventRegistered) then return end
        if on then
            T.under = T.under or {}
            for _, e in ipairs({ "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED" }) do
                local ok, was = pcall(b.IsEventRegistered, b, e)
                if ok and was then T.under[e] = true; pcall(b.UnregisterEvent, b, e) end
            end
        elseif T.under then
            for e in pairs(T.under) do pcall(b.RegisterEvent, b, e) end
            T.under = nil
        end
    end
    function P.Open(mode)
        if not T.win then Build() end
        local want = mode == "deals" or nil
        if want then mode = "buy" end
        if T.win:IsShown() and T.mode == mode and T.deals == want then return end
        Drop()
        T.deals = want
        T.keys, T.asking, T.look = nil, nil, nil   -- (the other page's look-up: not this one's)
        if T.told then T.told:Hide() end
        T.mode, T.sel, T.want, T.top, T.said, T.query, T.found, T.type = mode, nil, nil, 0, nil, nil, nil, nil
        T.win.find:SetText("")
        if not T.win:IsShown() then
            T.was = nil
            for _, t in ipairs(GameTabs()) do   -- (the one in front can't be clicked: let go of, so it can)
                if not t:IsEnabled() then T.was = t; Front(t, false) end
            end
            Front(T.tab, true)
            T.win:SetFrameLevel((AuctionHouseFrame:GetFrameLevel() or 0) + 300)   -- (over the game's page, under its frame and portrait)
            T.win:Show()
            T.Under(true)
        end
        Say("")
        T.Paint()
        if T.deals then T.Deals() end
        if mode == "sell" then T.Selling() end
    end

    -- Shift-click on something in your bags with WatchX's tab in front: picked in Sell; what isn't in your bags (a link):
    -- searched for in Buy. Not while you're writing in chat: the link goes there.
    function P.Clicked(link)
        if not (T.win and T.win:IsShown()) or type(link) ~= "string" then return end
        if ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() then return end
        if ns.Whispers and ns.Whispers.Writing and ns.Whispers.Writing() then return end   -- (WatchX's own chat line, or its quick reply)
        local key, id = link:match("item:[%-%d:]+"), tonumber(link:match("item:(%d+)"))
        if not id then return end
        C_Timer.After(0, function()   -- (the box for splitting a stack opens on the same click)
            if StackSplitFrame and StackSplitFrame:IsShown() then StackSplitFrame:Hide() end
        end)
        local found, at
        if T.only and SortOf(id) ~= T.only then T.only = nil end   -- (hidden by the filter: all of it again)
        for i, x in ipairs(T.Sorted(SellList(), "sell")) do
            if x.link and x.link:match("item:[%-%d:]+") == key then found, at = x, i break end
            if x.id == id and not found then found, at = x, i end
        end
        if found then
            P.Open("sell")
            if at <= (T.top or 0) or at > (T.top or 0) + ROWS then T.top = math.max(0, at - math.floor(ROWS / 2)) end
            T.sel, T.said = nil, true
            P.Pick(found)
            T.Paint()
        elseif (tonumber(Call((C_Item and C_Item.GetItemCount) or GetItemCount, id)) or 0) > 0 then
            P.Open("sell")
            Drop()
            T.sel, T.said = nil, true
            Say("That one can't be sold here: it's bound to you, or the auction house doesn't take it.", 1, 0.5, 0.3)
            T.Paint()
        else
            local name = link:match("%[(.-)%]")
            if name then P.Open("buy"); T.win.find:SetText(name); T.Typed(name, 0) end
        end
    end
    if hooksecurefunc and HandleModifiedItemClick then
        hooksecurefunc("HandleModifiedItemClick", function(link) if IsShiftKeyDown() then ns.Safe("prices", P.Clicked, link) end end)
    end

    -- ------------------------------ what the auction house answers
    if not (A and A.SendSearchQuery and hooksecurefunc) then return end
    hooksecurefunc(A, "SendSearchQuery", function(key)   -- (an item you open in the game's own list: here too)
        if T.ours or T.mode ~= "buy" or not (T.win and T.win:IsShown()) then return end
        ns.Safe("prices", function()
            local id = type(key) == "table" and tonumber(Plain(key.itemID))
            if not id or (T.sel and T.sel.id == id and T.quote) then return end
            Drop()
            T.want, T.doneAt = nil, nil
            T.sel = { mode = "buy", id = id, key = key, name = ns.ItemName(id, "Item " .. id), icon = ns.ItemIcon(id), ah = P.Get(id),
                count = tonumber(Call((C_Item and C_Item.GetItemCount) or GetItemCount, id)) or 0 }
            Say("Checking the price…")
            T.Paint()
        end)
    end)
    local te = CreateFrame("Frame")
    T.te = te
    for _, e in ipairs({ "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED", "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE",
        "PLAYER_ENTERING_WORLD", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED", "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR", "UI_ERROR_MESSAGE", "AUCTION_HOUSE_AUCTION_CREATED", "BAG_UPDATE_DELAYED", "ITEM_KEY_ITEM_INFO_RECEIVED" }) do pcall(te.RegisterEvent, te, e) end
    hooksecurefunc(A, "ConfirmCommoditiesPurchase", function(id, n) T.paid = { id = tonumber(id), n = tonumber(n), total = T.total } end)
    te:SetScript("OnEvent", function(_, e, a, b)
        if e == "PLAYER_ENTERING_WORLD" then T.inAt = GetTime()
        elseif e == "COMMODITY_PRICE_UPDATED" then T.total = tonumber(Plain(b))
        elseif e == "COMMODITY_PURCHASE_SUCCEEDED" and T.paid and T.paid.id and T.paid.n then
            local p = T.paid
            T.paid = nil
            ns.Safe("prices", Bought, p.id, p.n, p.total)
        elseif e == "COMMODITY_PURCHASE_FAILED" then T.paid = nil
        elseif e == "AUCTION_HOUSE_SHOW_ERROR" then
            if T.bid then ns.Safe("prices", T.Lost, tonumber(Plain(a)) or -1) end
            return
        elseif e == "UI_ERROR_MESSAGE" then   -- (its words, kept with the bid)
            local m = T.bid and Plain(b)
            if type(m) == "string" then T.bid.ui = m end
            return
        elseif e == "BAG_UPDATE_DELAYED" and ns.db then ns.Safe("prices", MailCame) end
        if not (T.win and T.win:IsShown()) then
            -- (the window shut before the answer came: the buy is over all the same, or nothing could be bought till a reload)
            if e == "COMMODITY_PURCHASE_SUCCEEDED" or e == "COMMODITY_PURCHASE_FAILED" then T.buying = nil
            elseif e == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
                local id, q = tonumber(Plain(a)), T.bid
                if not q or id ~= tonumber(q.auction) then q = T.late end
                if q and id == tonumber(q.auction) then
                    if q == T.late then T.late = nil else T.bid = nil end
                    ns.Safe("prices", Bought, q.id, q.n, q.total)
                    if T.deals then fresh[q.id] = nil end
                end
            end
            return
        end
        ns.Safe("prices", function()
            local s = T.sel
            if e == "BAG_UPDATE_DELAYED" then T.Paint()
            elseif e == "ITEM_KEY_ITEM_INFO_RECEIVED" then   -- (names come one by one: painted once for them all)
                if (T.query or T.tries) and not T.soon then
                    T.soon = true
                    C_Timer.After(0.2, function() T.soon = nil; ns.Safe("prices", T.Paint) end)
                end
            elseif e == "COMMODITY_SEARCH_RESULTS_UPDATED" then
                if s and tonumber(Plain(a)) == s.id and not (T.asked or T.quote or T.buying or T.posting)
                    and GetTime() - (T.doneAt or -10) > 5 then Read(true) end
            elseif e == "ITEM_SEARCH_RESULTS_UPDATED" then
                if s and type(a) == "table" and tonumber(Plain(a.itemID)) == s.id and not (T.posting or T.bid) then Read(false) end
            elseif e == "COMMODITY_PRICE_UPDATED" then
                local q = T.asked or T.quote
                local total = tonumber(Plain(b))
                if q and total and s and q.id == s.id then
                    T.asked, T.quote = nil, { id = q.id, qty = q.qty, total = total, at = GetTime() }
                    T.JudgeBuy(s, math.floor(total / q.qty + 0.5))
                    T.Paint()
                end
            elseif e == "COMMODITY_PRICE_UNAVAILABLE" then
                if T.asked or T.quote then T.asked, T.quote = nil, nil; Say("They're gone. Click again for a new price.", 1, 0.5, 0.3); T.Paint() end
            elseif e == "COMMODITY_PURCHASE_SUCCEEDED" or e == "COMMODITY_PURCHASE_FAILED" then
                local q = T.buying
                T.buying = nil
                if not q then return end
                T.doneAt = GetTime()   -- (what's said about it stays a moment)
                if e == "COMMODITY_PURCHASE_SUCCEEDED" then
                    if s and s.id == q.id then s.bought, s.typed = true, nil; T.win.much:SetText("") end
                    if s and s.id == q.id and s.low then T.JudgeBuy(s, s.low) end
                    Say("Bought " .. q.qty .. " for " .. Coins(q.total) .. ". It's in your mail.", 0.25, 1, 0.25)
                else Say("Not bought: the price changed, or they're gone. Click again.", 1, 0.5, 0.3) end
                T.Paint()
            elseif e == "AUCTION_HOUSE_PURCHASE_COMPLETED" then
                local id, q = tonumber(Plain(a)), T.bid
                if not q or id ~= tonumber(q.auction) then q = T.late end
                if not q or id ~= tonumber(q.auction) then return end
                if q == T.late then T.late = nil else T.bid = nil end
                T.mute = s and s.id == q.id and s.goal and s.single == false or nil
                Bought(q.id, q.n, q.total)
                T.mute = nil
                if T.deals then fresh[q.id] = nil end   -- (the next one like it: on the next scan)
                if s and s.id == q.id and s.mode == "buy" and s.single == false and (s.goal or not T.deals) then T.Another(s, q); T.Paint() return end
                T.sel, T.said = nil, true
                Say("Bought " .. (q.n > 1 and (q.n .. " ") or "") .. q.name .. " for " .. Coins(q.total) .. ". It's in your mail.", 0.25, 1, 0.25)
                if T.deals then T.Some({ [q.id] = true }) end
                T.Paint()
            elseif e == "AUCTION_HOUSE_AUCTION_CREATED" then
                local p = T.posting
                if not p then return end
                T.posting, T.sel, T.said = nil, nil, true
                C_Timer.After(0.8, function() ns.Safe("prices", T.NextUp, p.line, true) end)   -- (your bags have changed by then)
                Say(p.qty .. " " .. p.name .. " up for " .. Coins(p.price * p.qty) .. ".", 0.25, 1, 0.25)
                T.Paint()
            end
        end)
    end)
end)()
