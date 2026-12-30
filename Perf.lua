-- WatchX – the performance graph (/wx perf): frame rate, WatchX's own time and every addon's, over time, so a stutter can
-- be looked up afterwards: when it was, where you were, and what WatchX was doing.
--
-- Off to begin with, and off means nothing: no timer, no events, no memory. On: once a second a few numbers the game and
-- WatchX already have are read and kept (no lists made, nothing drawn), once a minute they're put together in one line
-- that is saved. The graph's bars are made the first time the window opens, and drawn only while it's open.
-- The last hour is kept second by second (gone at a /reload), 7 days minute by minute (saved, db.perfLog).
-- What it can't say: a stutter in the same second as WatchX worked isn't proof WatchX made it.
local _, ns = ...
local P = {}
ns.Perf = P
local K = ns.Kit
local Plain = ns.Plain
local db = function() return ns.db end

P.SECS = 3600            -- so many seconds kept one by one
P.MAX, P.DAYS = 4000, 7  -- so many minutes saved at most (67 hours of play), and how old
if ns.KEEP_KEYS then ns.KEEP_KEYS.perfLog = true end   -- (gathered, not a setting: not in a profile)
local COLS, COLW, GH = 200, 3, 84   -- (the graph's bars, how wide each is, how high a graph)

function P.On() local d = db() return d ~= nil and d.perfOn == true end
local function Num(v) return tonumber(Plain(v)) or 0 end

-- ---------------------------------------------------------------- the seconds
-- a ring of P.SECS places in plain lists (a table for each second would be 3600 of them): time, frame rate, WatchX's ms,
-- all addons' ms a frame, stutters, what in WatchX took most, where, in a fight
local live, at, n, ticker
local last = {}      -- WatchX's time by part, as it was a second ago
local base = {}      -- the counters as they were a second ago
local minute         -- the one being put together
local where = ""

local function Game(fn, ...)   -- (one of the game's own measures; 0: it has none)
    if not fn then return 0 end
    local ok, v = pcall(fn, ...)
    return ok and Num(v) or 0
end
local function Counters()
    local A, E = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if not (A and E) then return 0, 0 end
    return E.CountTimeOver50Ms and Game(A.GetApplicationMetric, E.CountTimeOver50Ms) or 0,
        E.RecentAverageTime and Game(A.GetOverallMetric, E.RecentAverageTime) or 0
end
local function Place()
    local z = Plain(GetRealZoneText and GetRealZoneText())
    where = type(z) == "string" and (z:gsub("[;|\n]", " ")) or ""
end
-- the counters from now (as it starts, and after a loading screen: what that took isn't play)
local function Rebase()
    base.ms, base.stut = ns.cpu.ms, (Counters())
    base.t = GetTime()
    wipe(last)
    for k, v in pairs(ns.cpu.by) do last[k] = v end
end
-- a minute done: one line of text, saved: time; lowest and average frame rate; WatchX's worst second and average (ms);
-- addons' worst; stutters; part; in a fight; where
local function Save()
    local m = minute
    minute = nil
    if not m or m.n < 5 then return end
    local d = db()
    if type(d.perfLog) ~= "table" then d.perfLog = {} end
    local log = d.perfLog
    log[#log + 1] = ("%d;%d;%d;%.1f;%.1f;%.2f;%d;%s;%d;%s"):format(m.t, m.low, m.fps / m.n + 0.5, m.wx, m.sum / m.n, m.all, m.stut,
        m.part or "", m.fight and 1 or 0, m.where)
end
function P.Tick()
    if ns.loadingScreen then base.t = nil return end
    if not base.t then Rebase(); Place() return end
    local now = time()
    local fps = Num(GetFramerate())
    local stut, all = Counters()
    local C = ns.cpu
    local secs = math.max(0.5, GetTime() - base.t)
    local wx = C.ms - base.ms
    if wx < 0 then Rebase() return end   -- (/wx mem reset)
    wx = wx / secs
    local part, most = nil, 0
    for k, v in pairs(C.by) do
        local spent = v - (last[k] or 0)
        if spent > most then part, most = k, spent end
        last[k] = v
    end
    local s = math.max(0, stut - base.stut)
    base.ms, base.stut, base.t = C.ms, stut, GetTime()
    local fight = InCombatLockdown() and true or false

    at = at % P.SECS + 1
    n = math.min(P.SECS, n + 1)
    live.t[at], live.fps[at], live.wx[at], live.all[at] = now, fps, wx, all
    live.stut[at], live.part[at], live.where[at], live.fight[at] = s, part or "", where, fight

    local m = minute
    if m and now - m.t >= 60 then Save(); m = nil end
    if not m then
        m = { t = now, n = 0, low = fps, fps = 0, wx = 0, sum = 0, all = 0, stut = 0, where = where }
        minute = m
    end
    m.n, m.fps, m.sum, m.stut = m.n + 1, m.fps + fps, m.sum + wx, m.stut + s
    m.low, m.all = math.min(m.low, fps), math.max(m.all, all)
    if wx > m.wx then m.wx, m.part = wx, part end
    m.fight = m.fight or fight
    if P.win and P.win:IsShown() then
        P.since = (P.since or 0) + 1
        if P.since >= 2 then P.since = 0; P.Paint() end
    end
end

-- the saved minutes too old, or too many: the oldest go (as it starts)
function P.Prune()
    local log = db() and db().perfLog
    if type(log) ~= "table" then return end
    local cut, from = time() - P.DAYS * 86400, math.max(1, #log - P.MAX + 1)
    while log[from] and (tonumber(tostring(log[from]):match("^%d+")) or 0) < cut do from = from + 1 end
    if from == 1 then return end
    local keep = {}
    for i = from, #log do keep[#keep + 1] = log[i] end
    db().perfLog = keep
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_LOGOUT" then ns.Safe("performance graph", Save) else ns.Safe("performance graph", Place) end
end)
local EVENTS = { "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT" }
function P.Start()
    if ticker or not P.On() then return end
    P.Prune()
    live = { t = {}, fps = {}, wx = {}, all = {}, stut = {}, part = {}, where = {}, fight = {} }
    at, n = 0, 0
    base.t = nil
    Place()
    for _, e in ipairs(EVENTS) do pcall(ev.RegisterEvent, ev, e) end
    ticker = C_Timer.NewTicker(1, function() ns.Safe("performance graph", P.Tick) end)
end
function P.Stop()
    if ticker then ticker:Cancel(); ticker = nil end
    ev:UnregisterAllEvents()
    Save()
    live, minute = nil, nil
    wipe(last)
end
function P.Running() return ticker ~= nil end
function P.Set(on)
    db().perfOn = on and true or nil
    if on then P.Start() else P.Stop() end
    if P.win and P.win:IsShown() then P.Paint() end
end

-- ---------------------------------------------------------------- what's shown
P.RANGES = { { "10m", "10 minutes", 600, true }, { "1h", "1 hour", 3600, true }, { "1d", "24 hours", 86400 }, { "7d", "7 days", 7 * 86400 } }
P.range = "10m"
local function Range() for _, r in ipairs(P.RANGES) do if r[1] == P.range then return r end end return P.RANGES[1] end
-- one moment into its bar: the worst of what falls in it (the lowest frame rate, the most time)
local function Put(cols, from, span, t, fps, wx, all, stut, part, place, fight)
    local i = math.floor((t - from) / span * COLS) + 1
    if i < 1 or i > COLS then return end
    local c = cols[i]
    if not c then c = { t = t, fps = fps, wx = -1, all = 0, stut = 0 }; cols[i] = c end
    if fps <= c.fps then c.fps, c.t, c.where = fps, t, place end
    if wx > c.wx then c.wx, c.part = wx, part end
    c.all, c.stut, c.fight = math.max(c.all, all), c.stut + stut, c.fight or fight
end
-- the bars: [1 … COLS] (nil: nothing measured then), and the sums: how many moments, average and lowest frame rate,
-- stutters, WatchX's average ms a second
function P.Cols()
    local r, now = Range(), time()
    local from, cols = now - r[3], {}
    local s = { n = 0, fps = 0, low = nil, stut = 0, wx = 0 }
    local function Sum(fps, low, stut, wx)
        s.n, s.fps, s.stut, s.wx = s.n + 1, s.fps + fps, s.stut + stut, s.wx + wx
        s.low = math.min(s.low or low, low)
    end
    if r[4] then
        for i = 1, live and n or 0 do
            local t = live.t[i]
            if t > from then
                Put(cols, from, r[3], t, live.fps[i], live.wx[i], live.all[i], live.stut[i], live.part[i], live.where[i], live.fight[i])
                Sum(live.fps[i], live.fps[i], live.stut[i], live.wx[i])
            end
        end
    else
        for _, line in ipairs(db().perfLog or {}) do
            local t, low, fps, wx, avg, all, stut, part, fight, place = tostring(line):match(
                "^(%d+);(%d+);(%d+);([%d.]+);([%d.]+);([%d.]+);(%d+);([^;]*);(%d);(.*)$")
            t = tonumber(t)
            if t and t > from then
                low, fps, stut = tonumber(low), tonumber(fps), tonumber(stut)
                Put(cols, from, r[3], t, low, tonumber(wx) or 0, tonumber(all) or 0, stut, part, place, fight == "1")
                Sum(fps, low, stut, tonumber(avg) or 0)
            end
        end
    end
    if s.n > 0 then s.fps, s.wx = s.fps / s.n, s.wx / s.n end
    return cols, s, from, r[3]
end

-- ---------------------------------------------------------------- the window
local GRAPHS = {
    { key = "fps", title = "Frame rate", unit = "%d FPS", least = 60, color = { 0.35, 0.78, 0.55 } },
    { key = "wx", title = "WatchX", unit = "%.1f ms a second", least = 5, color = { 0.91, 0.73, 0.29 } },
    { key = "all", title = "All addons", unit = "%.2f ms a frame", least = 2, color = { 0.45, 0.65, 0.95 } },
}
local PAD, TOP = 18, 92
local W, H = COLS * COLW + 2 * PAD, TOP + #GRAPHS * (GH + 34) + 52
local function Text(parent, font)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj(font))
    fs.wxFont = true
    return fs
end
-- pointed at a bar: when, where and what
local function ShowTip(g)
    local x = GetCursorPosition()
    local i = math.floor(((tonumber(x) or 0) / g:GetEffectiveScale() - (g:GetLeft() or 0)) / COLW) + 1
    if i == g.over then return end
    g.over = i
    local c = P.cols and P.cols[i]
    if not c then GameTooltip:Hide() return end
    GameTooltip:SetOwner(g, "ANCHOR_CURSOR")
    GameTooltip:SetText(date(Range()[3] > 86400 and "%d.%m %H:%M" or Range()[4] and "%H:%M:%S" or "%H:%M", c.t))
    local function line(a, b) GameTooltip:AddDoubleLine(a, b, 0.8, 0.8, 0.8, 1, 1, 1) end
    line("Frame rate, lowest", ("%d FPS"):format(c.fps + 0.5))
    line("Stutters", tostring(c.stut))
    line("WatchX, most", ("%.1f ms a second"):format(math.max(0, c.wx)))
    if c.part and c.part ~= "" then line("Most of it", c.part) end
    line("All addons, most", ("%.2f ms a frame"):format(c.all))
    if c.where and c.where ~= "" then line("Where", c.where .. (c.fight and ", in a fight" or "")) end
    GameTooltip:Show()
end
local function Graph(f, spec, y)
    local g = CreateFrame("Frame", nil, f)
    g:SetSize(COLS * COLW, GH)
    g:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y - 20)
    g.spec = spec
    g.title = Text(f, "GameFontHighlight")
    g.title:SetPoint("BOTTOMLEFT", g, "TOPLEFT", 0, 5)
    g.title:SetText(spec.title)
    g.top = Text(f, "GameFontDisableSmall")
    g.top:SetPoint("BOTTOMRIGHT", g, "TOPRIGHT", 0, 5)
    local back = g:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(1, 1, 1, 0.04)
    g.bars = {}
    for i = 1, COLS do
        local b = g:CreateTexture(nil, "ARTWORK")
        b:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", (i - 1) * COLW, 0)
        b:SetSize(COLW, 1)
        b:Hide()
        g.bars[i] = b
    end
    g:EnableMouse(true)
    g:SetScript("OnEnter", function(self) self.over = nil; self:SetScript("OnUpdate", ShowTip) end)
    g:SetScript("OnLeave", function(self) self:SetScript("OnUpdate", nil); GameTooltip:Hide() end)
    return g
end
local function Build()
    local f = CreateFrame("Frame", "WatchXPerf", UIParent)
    P.win = f
    f:Hide()
    f:SetSize(W, H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); K.SavePoint(self, "perfPoint") end)
    K.LoadPoint(f, "perfPoint", { "CENTER", "CENTER", 0, 20 })
    K.Window(f, "Performance")
    tinsert(UISpecialFrames, "WatchXPerf")   -- (Esc shuts it)
    K.CloseX(f)
    f.ranges = {}
    for i, r in ipairs(P.RANGES) do
        local b = K.Button(f, r[2], 84, 24, function() P.range = r[1]; P.Paint() end)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + (i - 1) * 90, -40)
        f.ranges[r[1]] = b
    end
    f.switch = K.Button(f, "Start", 110, 24, function() P.Set(not P.On()) end)
    f.switch:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -40)
    f.sum = Text(f, "GameFontHighlightSmall")
    f.sum:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -73)
    f.graphs = {}
    for i, spec in ipairs(GRAPHS) do f.graphs[i] = Graph(f, spec, -TOP - (i - 1) * (GH + 34)) end
    f.from = Text(f, "GameFontDisableSmall")
    f.from:SetPoint("TOPLEFT", f.graphs[#GRAPHS], "BOTTOMLEFT", 0, -5)
    f.now = Text(f, "GameFontDisableSmall")
    f.now:SetPoint("TOPRIGHT", f.graphs[#GRAPHS], "BOTTOMRIGHT", 0, -5)
    f.now:SetText("now")
    f.note = Text(f, "GameFontDisableSmall")
    f.note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 14)
    f.note:SetText("Red bars had a stutter. Point at a bar for when, where and what.")
    f.copy = K.Button(f, "Copy report", 100, 24, function() ns.ShowCopy(P.Report(), "The report, marked. Ctrl+C (Cmd+C on a Mac) copies it to send on") end)
    f.copy:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 8)
    f.clear = K.Button(f, "Clear", 64, 24, function() P.Clear() end)
    f.clear:SetPoint("RIGHT", f.copy, "LEFT", -6, 0)
    f:SetScript("OnShow", function() ns.Safe("performance graph", P.Paint) end)
end
function P.Clear()
    db().perfLog, minute = nil, nil
    if live then
        for _, l in pairs(live) do wipe(l) end
        at, n = 0, 0
    end
    if P.win and P.win:IsShown() then P.Paint() end
end
function P.Paint()
    local f = P.win
    if not f then return end
    local cols, s, from = P.Cols()
    P.cols = cols
    for k, b in pairs(f.ranges) do b:SetAlpha(k == P.range and 1 or 0.55) end
    K.SetText(f.switch, P.On() and "Stop measuring" or "Start measuring")
    if s.n == 0 then
        f.sum:SetText(P.On() and "Measuring. The first bars come in a few seconds, and the longer views after a minute."
            or "Not measuring. Click Start measuring, play a while and look here again.")
    else
        f.sum:SetText(("Average %d FPS, lowest %d. %d %s. WatchX used %.2f%% of one CPU core.%s"):format(s.fps + 0.5, s.low + 0.5, s.stut,
            s.stut == 1 and "stutter" or "stutters", s.wx / 10, P.On() and "" or " Not measuring now."))
    end
    f.from:SetText(date(Range()[3] > 86400 and "%d.%m %H:%M" or "%H:%M", from))
    for _, g in ipairs(f.graphs) do
        local key, c = g.spec.key, g.spec.color
        local max = g.spec.least
        for i = 1, COLS do if cols[i] and cols[i][key] > max then max = cols[i][key] end end
        g.top:SetText("top " .. g.spec.unit:format(max))
        for i = 1, COLS do
            local b, v = g.bars[i], cols[i]
            if v then
                b:SetHeight(math.max(1, v[key] / max * GH))
                if v.stut > 0 then b:SetColorTexture(0.95, 0.3, 0.25, 1) else b:SetColorTexture(c[1], c[2], c[3], 0.9) end
            end
            b:SetShown(v ~= nil)
        end
        g.over = nil
    end
end
-- in words, to send on: the range you look at, its worst moments, and the heaviest addons now
function P.Report()
    local cols, s = P.Cols()
    local out = { ("WatchX %s, performance, last %s, %s"):format(ns.GetVersion and ns.GetVersion() or "?", Range()[2], date("%Y-%m-%d %H:%M")) }
    if s.n == 0 then out[2] = "Nothing measured." return table.concat(out, "\n") end
    out[#out + 1] = ("Average %d FPS, lowest %d, %d stutters. WatchX %.2f%% of one CPU core."):format(s.fps + 0.5, s.low + 0.5, s.stut, s.wx / 10)
    local list = {}
    for i = 1, COLS do list[#list + 1] = cols[i] end
    table.sort(list, function(a, b) if a.stut ~= b.stut then return a.stut > b.stut end if a.fps ~= b.fps then return a.fps < b.fps end return a.t < b.t end)
    out[#out + 1] = "The worst moments:"
    for i = 1, math.min(15, #list) do
        local c = list[i]
        out[#out + 1] = ("%s  %d FPS, %d stutters, WatchX %.1f ms a second (%s), all addons %.2f ms a frame, %s%s"):format(date("%d.%m %H:%M:%S", c.t),
            c.fps + 0.5, c.stut, math.max(0, c.wx), c.part ~= nil and c.part ~= "" and c.part or "nothing", c.all, c.where or "?", c.fight and ", in a fight" or "")
    end
    local heavy = ns.HeavyAddOns and ns.HeavyAddOns(5)
    if heavy and #heavy > 0 then
        out[#out + 1] = "The heaviest addons now:"
        for _, e in ipairs(heavy) do out[#out + 1] = ("%s  %.2f ms a frame, %.1f at most"):format(e[1], e[2], e[3]) end
    end
    return table.concat(out, "\n")
end
-- /wx perf: the window; /wx perf on, off
function P.Command(rest)
    if rest == "on" or rest == "off" then
        P.Set(rest == "on")
        ns.Print("The performance graph is " .. (P.On() and "|cff40ff40measuring|r. Type /wx perf to see it." or "off."))
        return
    end
    if not P.win then Build() end
    P.win:SetShown(not P.win:IsShown())
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:SetScript("OnEvent", function(self)
    self:UnregisterAllEvents()
    C_Timer.After(1, function() if db() then ns.Safe("performance graph", P.Start) end end)
end)
