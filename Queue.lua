-- WatchX – Invite timer: your battleground's queue has popped, and a small bar right under the game's invite says
-- how long you have left to enter (it counts down, with a line that runs out under it: white, gold at 30 seconds,
-- red at 10). The game says the seconds (GetBattlefieldPortExpiration, whole ones): ours runs down smoothly between
-- them. Two invites at once: the one that runs out first. Fixed under the invite (the game's ready dialog, or its
-- StaticPopup), as wide as it, and only while it shows: hidden with its Hide button, the bar goes with it (and comes
-- back with it). Never moved, not in Unlock bars. A light ticker only while an invite is open.
-- The pop, checked with your guild: the game gives no number for a game (not to addons, not on the screen), but groups
-- that pop into the same game get their invite in the same second, with the same time left to enter. So when your
-- queue pops, WatchX tells guildmates who run it (a hidden addon message: the battleground and the seconds left), and
-- they tell you theirs. Under the bar: who popped with you (green), or who popped a little before or after you
-- (orange, another game). /wx queue check says all the game tells about your queues.
-- The wait: a box on screen all the while you're in a queue (at the top of the screen, drag it where you want it) says
-- how long is likely left, worked out from how long your queues, and your guildmates', really took. See the end.

local _, ns = ...
local K = ns.Kit
local db = function() return ns.db end
local Q = {}
ns.Queue = Q
Q.WHICH = "CONFIRM_BATTLEFIELD_ENTRY"   -- (the game's popup for a battleground's invite)
Q.TEST = { name = "Arathi Basin", left = 40, total = 90 }

local fr, ticker
Q.ends, Q.total = {}, {}
Q.PREFIX, Q.SAME, Q.HEARD = "WatchXQ", 2, 120   -- (the message's prefix; within 2 s: the same pop; heard: kept 2 minutes)
Q.guild, Q.told = {}, {}
Q.TEST_MATES = { "Kari", "Ola" }
function Q.On() return db() and db().bgInvite ~= false end
function Q.Alpha() if fr and ns.PanelAlpha then ns.PanelAlpha(fr, math.max(0.35, ns.BGAlpha and ns.BGAlpha() or 1)) end end   -- (the battleground bars' background, but never less than the queue box's: it holds the lines together)
local function Num(v) return tonumber(ns.Plain and ns.Plain(v) or v) end
local function Clock(sec)
    sec = math.max(0, math.ceil(sec - 0.05))
    return ("%d:%02d"):format(math.floor(sec / 60), sec % 60)
end

-- your phone (Settings > Alerts & scan > Phone): the queue popped, and how long you have to enter – once a pop
function Q.ToPhone(map, left)
    if not ns.Phone then return end
    map = (type(map) == "string" and map ~= "") and map or "Battleground"
    local secs = math.floor((tonumber(left) or 0) + 0.5)
    -- (the time left as on the bar, and the clock time it ends: right even when the alert comes a little late)
    local text = "Your queue popped."
    if secs > 0 then
        text = ("%d:%02d left to enter – by %s."):format(math.floor(secs / 60), secs % 60, date("%H:%M:%S", time() + secs))
    end
    ns.Phone("QUEUE", map, text)
end
-- the invite that runs out first: { i, name, left, total } (nil: none known), and whether one is open at all
function Q.Invite(now)
    if not (GetBattlefieldStatus and GetBattlefieldPortExpiration) then return nil end
    local n = tonumber(GetMaxBattlefieldID and GetMaxBattlefieldID()) or MAX_BATTLEFIELD_QUEUES or 3
    local best, open
    for i = 1, n do
        local ok, status, name = pcall(GetBattlefieldStatus, i)
        if ok and (ns.Plain and ns.Plain(status) or status) == "confirm" then
            open = true
            local ok2, t = pcall(GetBattlefieldPortExpiration, i)
            t = ok2 and Num(t)
            if t and t > 600 then t = t / 1000 end   -- (a client that says it in milliseconds)
            if t and t > 0 then
                local shown = Q.ends[i] and (Q.ends[i] - now)
                if not shown or shown < 0 or math.abs(shown - t) > 1.05 then Q.ends[i] = now + t end
                Q.total[i] = math.max(Q.total[i] or 0, t)
                if not Q.told[i] then
                    Q.told[i] = true
                    local map = ns.Plain and ns.Plain(name) or name
                    Q.Tell(map, t)
                    Q.ToPhone(map, t)
                end
                local left = math.max(0, Q.ends[i] - now)
                if not best or left < best.left then
                    best = { i = i, name = ns.Plain and ns.Plain(name) or name, left = left, total = Q.total[i] }
                end
            end
        else
            Q.ends[i], Q.total[i], Q.told[i] = nil, nil, nil
        end
    end
    return best, open
end

-- the game's invite on the screen, for that battleground if it says (nil: hidden)
function Q.Popup(i)
    local d = PVPReadyDialog
    if d and d.IsShown and d:IsShown() then return d end
    local any
    for n = 1, (STATICPOPUP_NUMDIALOGS or 4) do
        local p = _G["StaticPopup" .. n]
        if p and p:IsShown() and p.which == Q.WHICH then
            if p.data == i then return p end
            any = any or p
        end
    end
    return any
end

local function Text(obj, justify)
    local fs = fr:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj and ns.FontObj(obj) or obj)
    fs.wxFont = true
    fs:SetWordWrap(false)
    fs:SetJustifyH(justify or "LEFT")
    return fs
end
local function Build()
    fr = CreateFrame("Frame", "WatchXBGInvite", UIParent)
    fr:SetSize(220, 26)
    fr:SetFrameStrata("DIALOG")
    fr:SetClampedToScreen(true)
    fr:SetPoint("TOP", UIParent, "TOP", 0, -250)
    fr.wxName = "Invite timer"
    K.Flat(fr)
    Q.Alpha()
    fr.icon = fr:CreateTexture(nil, "ARTWORK")
    fr.icon:SetSize(16, 16)
    fr.icon:SetPoint("TOPLEFT", fr, "TOPLEFT", 7, -4)
    fr.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    fr.right = Text("GameFontHighlightSmall", "RIGHT")
    fr.right:SetPoint("RIGHT", fr, "TOPRIGHT", -7, -12)
    fr.text = Text("GameFontHighlight")
    fr.text:SetPoint("LEFT", fr.icon, "RIGHT", 6, 0)
    fr.text:SetPoint("RIGHT", fr.right, "LEFT", -10, 0)
    -- the time left as a line that runs out, under the text
    fr.line = fr:CreateTexture(nil, "ARTWORK")
    fr.line:SetHeight(2)
    fr.line:SetPoint("TOPLEFT", fr, "TOPLEFT", 7, -22)
    fr.line:SetColorTexture(1, 1, 1, 0.85)
    -- how long the queue took and who popped with you: under the line, on the same ground
    fr.sync = CreateFrame("Frame", nil, fr)
    fr.sync:SetPoint("TOPLEFT", fr, "TOPLEFT", 0, -26)
    fr.sync:SetPoint("BOTTOMRIGHT", fr, "BOTTOMRIGHT", 0, 4)
    -- two texts, not one with a line break: without word wrap the game shows only the first line, and "..." for the rest
    for n, k in ipairs({ "text", "text2" }) do
        local t = fr.sync:CreateFontString(nil, "OVERLAY")
        t:SetFontObject(ns.FontObj and ns.FontObj("GameFontHighlightSmall") or "GameFontHighlightSmall")
        t.wxFont = true
        t:SetWordWrap(false)
        t:SetJustifyH("LEFT")
        t:SetPoint("TOPLEFT", fr.sync, "TOPLEFT", 7, -2 - (n - 1) * 16)
        fr.sync[k] = t
    end
    fr.sync:Hide()
    fr:EnableMouse(false)   -- (never in the way of the invite's buttons)
    fr:Hide()
end

-- where it sits: right under the invite (a test, with no invite up: where the invite would be)
local function Place(popup)
    if fr.wxOn == popup then return end
    fr.wxOn = popup
    fr:ClearAllPoints()
    if popup then fr:SetPoint("TOP", popup, "BOTTOM", 0, -4)
    else fr:SetPoint("TOP", UIParent, "TOP", 0, -250) end
end

-- inv: { name, left, total }; popup: the game's invite to sit under (nil: a test)
local function Paint(inv, popup)
    if not fr then Build() end
    Place(popup)
    local left = inv.left
    local r, g, b = 1, 1, 1
    if left <= 10 then r, g, b = 1, 0.3, 0.25 elseif left <= 30 then r, g, b = 1, 0.82, 0 end   -- (gold, then red: hurry)
    local hex = ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
    fr.text:SetText(hex .. "Enter in " .. Clock(left) .. "|r")
    fr.right:SetText("|cff999999" .. tostring(inv.name or "Battleground") .. "|r")
    fr.icon:SetTexture(Q.Logo(inv.name))
    local sync = Q.SyncLine(inv, GetTime())
    local took = Q.PopLine(inv)   -- (how long it took, over who popped with you)
    local under = took or sync
    local t1, t2 = fr.sync.text, fr.sync.text2
    t1:SetWidth(0); t2:SetWidth(0)   -- (their own width, to measure them)
    t1:SetText(under or "")
    t2:SetText(took and sync or "")
    -- as wide as the invite (220 at the least), or as its longest line: none cut short
    local tw = tonumber(fr.text:GetStringWidth()) or 0
    local rw = tonumber(fr.right:GetStringWidth()) or 0
    local pw = popup and tonumber(popup:GetWidth()) or 0
    local sw = under and math.max(tonumber(t1:GetStringWidth()) or 0, tonumber(t2:GetStringWidth()) or 0) or 0
    local w = math.max(220, math.ceil(pw), math.ceil(7 + 16 + 6 + math.max(tw, 90) + 10 + rw + 7), math.ceil(sw) + 18)
    if fr.wxW ~= w then fr.wxW = w; fr:SetWidth(w) end
    t1:SetWidth(w - 14); t2:SetWidth(w - 14)
    local full = w - 14
    local part = (inv.total and inv.total > 0) and math.max(0, math.min(1, left / inv.total)) or 1
    fr.line:SetWidth(math.max(1, full * part))
    fr.line:SetVertexColor(r, g, b)
    fr.line:SetShown(part > 0)
    fr:SetHeight(not under and 28 or took and sync and 62 or 46)
    fr.sync:SetShown(under ~= nil)
    fr.wxLeft, fr.wxName2 = math.ceil(left - 0.05), inv.name
    if not fr:IsShown() then fr:Show() end
end
local function Hide()
    if fr and fr:IsShown() then fr:Hide() end
end

-- five times a second while an invite is open (and for a test): the time left
function Q.Tick()
    local now = GetTime()
    if Q.testEnd then
        local left = Q.testEnd - now
        if left > 0 then
            Paint({ name = Q.TEST.name, left = left + Q.TEST.left - 30, total = Q.TEST.total, test = true }, nil)
            return
        end
        Q.testEnd = nil
        Hide()
        Q.Check()
        return
    end
    local inv, open
    if Q.On() then inv, open = Q.Invite(now) end
    if not inv then   -- (one open, its time not told now: hidden till it is)
        Hide()
        if not open then Q.Check() end
        return
    end
    local popup = Q.Popup(inv.i)
    if not popup then Hide() return end   -- (the invite hidden: the bar with it, back when it is)
    Paint(inv, popup)
end
local function Start()
    if ticker then return end
    ticker = C_Timer.NewTicker(0.2, function() ns.Safe("invite timer", Q.Tick) end)
end
local function Stop()
    if ticker then ticker:Cancel(); ticker = nil end
end
-- an invite open: the ticker on; otherwise off and the bar gone
function Q.Check()
    if Q.testEnd then Start() return end
    -- (read with the bar off too: the pop still goes to your phone and your guild, each by its own switch; no ticker then)
    local _, open = Q.Invite(GetTime())
    if Q.On() and open then
        Start()
        Q.Tick()
    else
        Stop()
        Hide()
    end
end
Q.Ticking = function() return ticker ~= nil end

-- /wx queue (and /wx bg): an invite that runs down for 30 seconds, to see it
function ns.QueueTest()
    if not fr then Build() end
    Q.testEnd = GetTime() + 30
    Q.waitTest = Q.testEnd
    ns.Safe("queue wait", Q.PaintWait)
    Q.Check()
    Q.Tick()
end

-- ---------------------------------------------------------------- the pop, checked with your guild
function Q.WaitOn() return db() and db().bgWait ~= false end          -- (the box with the time left, and how long it took)
function Q.PartyOn() return db() and db().bgWaitParty == true end     -- (the minutes left to your party: off to start)
function Q.PopPartyOn() return db() and db().bgPopParty == true end   -- (how long it took, to your party: off to start)
function Q.JoinPartyOn() return db() and db().bgJoinParty == true end   -- (the time left as you join, to your party: off to start)
function Q.SyncOn() return db() and db().bgQueueSync ~= false end
local function Plain(v) if ns.Plain then return ns.Plain(v) end return v end
-- your pop to your guild: the battleground and the seconds left to enter
function Q.Tell(map, left)
    if not (Q.SyncOn() and C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    if Plain(IsInGuild and IsInGuild()) ~= true then return end
    local text = ("POP;%s;%.1f"):format((tostring(map or "?"):gsub("[;|]", "")), tonumber(left) or 0)
    Q.sent, Q.sentAt = text, GetTime()
    pcall(C_ChatInfo.SendAddonMessage, Q.PREFIX, text, "GUILD")
end
-- a guildmate's pop (not your own, come back)
function Q.Heard(text, sender)
    text, sender = Plain(text), Plain(sender)
    if type(text) ~= "string" or type(sender) ~= "string" or sender == "" then return end
    if text:find("^WAIT;") then Q.HeardWait(text, sender) return end
    local map, left = text:match("^POP;([^;]*);([%d%.]+)$")
    left = tonumber(left)
    if not (map and left) then return end
    local now = GetTime()
    local _, _, me = ns.PlayerKey("player")
    local first = sender:match("^[^%-%s]+") or sender
    if text == Q.sent and now - (Q.sentAt or -99) < 5 and first == me then return end
    Q.guild[sender] = { map = map, ends = now + left, at = now, short = first }
    if fr and fr:IsShown() then Q.Tick() end
end
local function Names(list)
    if #list <= 3 then
        if #list == 1 then return list[1] end
        return table.concat(list, ", ", 1, #list - 1) .. " and " .. list[#list]
    end
    return table.concat(list, ", ", 1, 3) .. " and " .. (#list - 3) .. " more"
end
-- the line under the bar: who popped with you (the same second, the same battleground), or the nearest who didn't
function Q.SyncLine(inv, now)
    if not Q.SyncOn() then return nil end
    if inv.test then return "|cff40ff40Same pop as " .. Names(Q.TEST_MATES) .. "|r" end
    local mine = inv.i and Q.ends[inv.i]
    if not mine then return nil end
    local same, other = {}, {}
    for _, g in pairs(Q.guild) do
        if now - g.at < Q.HEARD and g.map == tostring(inv.name or "?") then
            local d = g.ends - mine
            if math.abs(d) <= Q.SAME then same[#same + 1] = g.short else other[#other + 1] = { g.short, d } end
        end
    end
    if #same > 0 then table.sort(same) return "|cff40ff40Same pop as " .. Names(same) .. "|r" end
    if #other == 0 then return nil end
    table.sort(other, function(a, b) return math.abs(a[2]) < math.abs(b[2]) end)
    local o = other[1]
    return ("|cffffa040%s popped %ds %s you, another game|r"):format(o[1], math.floor(math.abs(o[2]) + 0.5), o[2] < 0 and "before" or "after")
end
-- /wx queue check: all the game tells about your queues (a number for the game, if it has one anywhere)
function ns.QueueCheck()
    local n = tonumber(GetMaxBattlefieldID and GetMaxBattlefieldID()) or MAX_BATTLEFIELD_QUEUES or 3
    local any = false
    for i = 1, n do
        local r = { pcall(GetBattlefieldStatus, i) }
        if r[1] and Plain(r[2]) and Plain(r[2]) ~= "none" then
            any = true
            local parts = {}
            for j = 2, #r do
                local v = r[j]
                if v ~= nil and Plain(v) == nil then parts[#parts + 1] = "hidden" else parts[#parts + 1] = tostring(v) end
            end
            ns.Print("Queue " .. i .. " says " .. table.concat(parts, ", ") .. ".")
        end
    end
    if not any then ns.Print("You're in no queue now. Queue up, then type /wx queue check again.") end
    local now, heard = GetTime(), {}
    for who, g in pairs(Q.guild) do
        if now - g.at < 600 then heard[#heard + 1] = g.short .. " (" .. g.map .. ", " .. math.floor(now - g.at) .. "s ago)" end
    end
    for i = 1, n do
        local line = Q.WaitLine(i, now)
        if line then ns.Print((line:gsub("\n", " – ")) .. ".") end
    end
    ns.Safe("queue wait", Q.WaitLook)
    ns.Print(Q.WaitWhere())
    if #heard > 0 then ns.Print("Pops heard from your guild: " .. table.concat(heard, ", ") .. ".")
    elseif Q.SyncOn() then ns.Print("No pops heard from your guild in the last 10 minutes.") end
end

-- ---------------------------------------------------------------- how long is left to wait
-- The game's average is one number for everybody, and stays the same however long you've waited. Ours: every wait that
-- ended in a pop is kept (yours, and your guildmates' who run WatchX), by battleground, faction and level bracket.
-- Those from the last hours count most, then those from the same time of day, and old ones fade. Only waits longer than
-- yours so far can still be yours: the middle one of them, less what you've waited, is what's left. The game's average
-- counts as one of them, so there's an answer from the first queue.
Q.WAITS_MAX, Q.WAIT_DAYS = 200, 30
Q.since = {}   -- [i] = { map, at }: when you joined that queue (GetTime)
Q.joined = {}   -- [i] = true: just joined, your party not told yet (Q.WaitSay)
Q.said = {}   -- [i] = { map, last }: the lowest of the minutes (Q.SAY) reached
if ns.KEEP_KEYS then ns.KEEP_KEYS.bgWaits, ns.KEEP_KEYS.bgQueued = true, true end   -- (gathered, not a setting: not in a profile)
local function Bracket() return math.floor((Num(UnitLevel and UnitLevel("player")) or 0) / 10) end
local function Faction() return Plain(UnitFactionGroup and UnitFactionGroup("player")) or "?" end
local function Millis(fn, i)   -- (the game says both in milliseconds; 0: not known)
    if not fn then return nil end
    local ok, v = pcall(fn, i)
    v = ok and Num(v)
    return v and v > 0 and v / 1000 or nil
end

-- a wait that ended in a pop. A group pops together: the same wait at the same moment counts once
function Q.AddWait(map, secs, bracket, theirs)
    if not (db() and type(map) == "string" and map ~= "" and secs and secs >= 1 and secs <= 10800) then return false end
    db().bgWaits = db().bgWaits or {}
    local list, now, fac = db().bgWaits, time(), Faction()
    for _, w in ipairs(list) do
        if w.m == map and w.f == fac and w.b == bracket and math.abs(now - w.t) <= 10 and math.abs(w.w - secs) <= 10 then return false end
    end
    list[#list + 1] = { m = map, w = math.floor(secs + 0.5), t = now, f = fac, b = bracket, g = theirs and true or nil }
    while #list > Q.WAITS_MAX do table.remove(list, 1) end
    return true
end
function Q.HeardWait(text, sender)
    local map, secs, bracket = text:match("^WAIT;([^;]*);(%d+);(%d+)$")
    if not map then return end
    local _, _, me = ns.PlayerKey("player")
    if (sender:match("^[^%-%s]+") or sender) == me then return end
    Q.AddWait(map, tonumber(secs), tonumber(bracket), true)
end

-- a /reload in a queue: when you joined (by the clock) and what's been said to your party are kept, and taken up again
-- if it's the same character in the same queue, no more than 2 minutes since it was last seen there
local function Me() return Plain(UnitName and UnitName("player")) or "?" end
local function Kept(i, map)
    local k = db().bgQueued and db().bgQueued[i]
    if type(k) == "table" and k.m == map and k.c == Me() and math.abs(time() - (k.seen or 0)) <= 120 then return k end
end
local function Keep(i, s)
    db().bgQueued = db().bgQueued or {}
    db().bgQueued[i] = s and { m = s.map, c = Me(), t = time() - math.floor(GetTime() - s.at + 0.5), seen = time(), guess = s.guess,
        said = Q.said[i] and Q.said[i].last or nil } or nil
end

-- under the invite: how long the queue took, and what WatchX expected as you joined
Q.popped = {}   -- [i] = { map, took, guess }: while its invite is open
local function PopText(p)
    return "Popped after " .. Clock(p.took) .. (p.guess and ", expected " .. Clock(p.guess) or "")
end
function Q.PopLine(inv)
    if not Q.WaitOn() then return nil end
    if inv.test then return PopText({ took = 580, guess = 623 }) end
    local p = inv.i and Q.popped[inv.i]
    return p and PopText(p) or nil
end

-- Several in your party with WatchX telling it by itself: only one does. Each waits its turn, 1.5 seconds apart in the
-- order of your names, and says nothing when another has said the same by then. Whoever tells the minutes left goes on
-- doing it for that queue
Q.partySaid = {}   -- [kind .. map] = GetTime() another in your party last said it
Q.KINDS = { join = "about %d+:%d%d left", left = "about %d+ min left in the queue", pop = "popped after %d" }
local function Grouped() return IsInGroup and Plain(IsInGroup(LE_PARTY_CATEGORY_HOME or 1)) == true end
function Q.PartyHeard(text, sender)
    text, sender = Plain(text), Plain(sender)
    if type(text) ~= "string" or type(sender) ~= "string" then return end
    local _, _, me = ns.PlayerKey("player")
    if (sender:match("^[^%-%s]+") or sender) == me then return end
    if text:sub(1, #ns.TAG) == ns.TAG then text = text:sub(#ns.TAG + 1) end
    for kind, what in pairs(Q.KINDS) do
        local map = text:match("^(.-): " .. what)
        if map then Q.partySaid[kind .. map] = GetTime() end
    end
end
function Q.Turn()   -- (how many in your party come before you by name)
    local mine, n = Plain(UnitName("player")) or "", 0
    for i = 1, 4 do
        local other = Plain((UnitName("party" .. i)))
        if type(other) == "string" and other < mine then n = n + 1 end
    end
    return n
end
-- kind: one of Q.KINDS; from: said by another since then, it isn't said again; instead: what to do then
function Q.AutoParty(kind, map, from, text, instead)
    local function go()
        if Grouped() and (Q.partySaid[kind .. map] or -1) >= from then
            if instead then instead() end
        else
            Q.ToParty(text)
        end
    end
    local wait = Grouped() and Q.Turn() * 1.5 or 0
    if wait > 0 and C_Timer and C_Timer.After then C_Timer.After(wait, function() ns.Safe("queue wait", go) end) else go() end
end

-- on each change of your queues: when you joined, and at the pop how long it took
function Q.Watch()
    if not GetBattlefieldStatus then return end
    local now = GetTime()
    local n = tonumber(GetMaxBattlefieldID and GetMaxBattlefieldID()) or MAX_BATTLEFIELD_QUEUES or 3
    for i = 1, n do
        local ok, status, map = pcall(GetBattlefieldStatus, i)
        status, map = ok and Plain(status) or nil, Plain(map)
        local s = Q.since[i]
        if status == "queued" and type(map) == "string" then
            local guess = s and s.map == map and s.guess or nil
            Q.popped[i] = nil
            local at = now - (Millis(GetBattlefieldTimeWaited, i) or 0)
            if s and s.map == map then
                at = math.min(at, s.at)   -- (the game's own clock may start again at a /reload)
            else
                Q.said[i] = nil
                local k = not s and Kept(i, map)
                Q.joined[i] = not k and now - at < 15 or nil
                if k then
                    at = math.min(at, now - math.max(0, time() - (k.t or time())))
                    guess = k.guess
                    if k.said then Q.said[i] = { map = map, last = k.said } end
                end
            end
            if not guess then   -- (what it was thought to take in all, the first time there's something to go by)
                local e = Q.Estimate(map, math.max(0, now - at), Millis(GetBattlefieldEstimatedWaitTime, i))
                guess = e and e.left and math.max(0, now - at) + e.left or nil
            end
            Q.since[i] = { map = map, at = at, guess = guess }
            Keep(i, Q.since[i])
        elseif status == "confirm" and s then
            Q.since[i] = nil
            Keep(i, nil)
            local secs = now - s.at
            Q.popped[i] = { map = s.map, took = secs, guess = s.guess }
            local said = s.map .. ": " .. (PopText(Q.popped[i]):gsub("^P", "p")) .. "."
            local function own() if Q.WaitOn() then ns.Print(said) end end
            if Q.PopPartyOn() then Q.AutoParty("pop", s.map, now - 30, said, own) else own() end
            if s.map == map and Q.AddWait(map, secs, Bracket()) and Q.SyncOn()
                and C_ChatInfo and C_ChatInfo.SendAddonMessage and Plain(IsInGuild and IsInGuild()) == true then
                pcall(C_ChatInfo.SendAddonMessage, Q.PREFIX,
                    ("WAIT;%s;%d;%d"):format((map:gsub("[;|]", "")), math.floor(secs + 0.5), Bracket()), "GUILD")
            end
        elseif status ~= "confirm" then
            Q.popped[i] = nil
            if s then Keep(i, nil) end   -- (left it; at a /reload the game may say none at first: kept then)
            Q.since[i] = nil
        end
    end
end

-- the value a part of the way (0 to 1) through the list by weight; list: { value, weight }, sorted
local function At(list, total, part)
    local sum = 0
    for _, e in ipairs(list) do
        sum = sum + e[2]
        if sum >= total * part then return e[1] end
    end
    return list[#list][1]
end
-- { left, low, high, n } in seconds (left nil: longer than any wait known; low, high: from four waits on), nil: nothing
-- to go by. n: how many real waits it's worked out from; avg, all: the average of all the real ones, and how many
function Q.Estimate(map, waited, average)
    local now, fac, bracket = time(), Faction(), Bracket()
    local list, total, n, known = {}, 0, 0, average ~= nil
    local sum, all = 0, 0
    for _, w in ipairs(db() and db().bgWaits or {}) do
        local age = math.max(0, now - w.t)
        if w.m == map and w.f == fac and w.b == bracket and age <= Q.WAIT_DAYS * 86400 then
            known = true
            sum, all = sum + w.w, all + 1
            if w.w > waited then
                local weight = 4
                if age > 3 * 3600 then
                    local off = age % 86400
                    weight = (math.min(off, 86400 - off) <= 2 * 3600 and 2 or 1) * 0.5 ^ (age / (7 * 86400))
                end
                n, total = n + 1, total + weight
                list[#list + 1] = { w.w, weight }
            end
        end
    end
    if not known then return nil end
    if average and average > waited then list[#list + 1] = { average, 1 }; total = total + 1 end
    local avg = all > 0 and sum / all or average
    if #list == 0 then return { n = 0, avg = avg, all = all } end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local e = { left = At(list, total, 0.5) - waited, n = n, avg = avg, all = all }
    if n >= 4 then e.low, e.high = At(list, total, 0.25) - waited, At(list, total, 0.75) - waited end
    return e
end

local function Mins(sec) return math.max(1, math.floor(sec / 60 + 0.5)) end
-- two lines for queue i (nil: not waiting in it)
function Q.WaitLine(i, now)
    local s = Q.since[i]
    if not s then return nil end
    local waited = math.max(0, now - s.at)
    local function MS(sec) sec = math.max(0, math.floor(sec)); return ("%d:%02d"):format(math.floor(sec / 60), sec % 60) end
    local so = "Waited " .. MS(waited)
    local e = Q.Estimate(s.map, waited, Millis(GetBattlefieldEstimatedWaitTime, i))
    if not e then return s.map .. ": in the queue\n|cffbbbbbb" .. so .. "|r" end
    if e.left and e.n == 0 and e.all > 0 then   -- (longer than all we know: only the game's average is left to go by)
        so = so .. (", past the usual %s, game avg %s"):format(MS(e.avg), MS(waited + e.left))
    else
        so = so .. (", avg queue time %s (%s)"):format(MS(e.avg), e.all > 0 and e.all or "game")   -- (how many queues, or the game's own)
    end
    if not e.left then return s.map .. ": |cffffd100longer than usual|r\n|cffbbbbbb" .. so .. "|r" end
    local text = "about " .. MS(e.left) .. " left"
    if e.low and Mins(e.low) < Mins(e.high) then text = text .. (" (%d to %d min)"):format(Mins(e.low), Mins(e.high)) end
    return s.map .. ": |cff40ff40" .. text .. "|r\n|cffbbbbbb" .. so .. "|r"
end

-- to your party, switched on in Settings > Battlegrounds (on your own: only in your chat): 20, 15, 10, 5 and 1 minutes left, each once a queue, also when a
-- new estimate moves the time back up. What's passed already as you join isn't said
Q.SAY = { 1, 5, 10, 15, 20 }
function Q.ToParty(text)
    local grouped = IsInGroup and Plain(IsInGroup(LE_PARTY_CATEGORY_HOME or 1)) == true
    -- (not in a party, or the game held it back: in your own chat)
    if not (grouped and ns.SendChat and ns.SendChat(ns.TAG .. text, "PARTY")) then ns.Print(text) end
end
local function Clean(line)   -- (the box's two lines as one, no colours)
    return (line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("\n", ". "))
end
function Q.WaitSay()
    local now = GetTime()
    for i = 1, tonumber(GetMaxBattlefieldID and GetMaxBattlefieldID()) or MAX_BATTLEFIELD_QUEUES or 3 do
        local s, said = Q.since[i], Q.said[i]
        if not s or (said and said.map ~= s.map) then Q.said[i] = nil; said = nil end
        local e = s and Q.Estimate(s.map, math.max(0, now - s.at), Millis(GetBattlefieldEstimatedWaitTime, i))
        if not s or now - s.at > 30 then Q.joined[i] = nil end   -- (no estimate in time: not said)
        if e and e.left and Q.joined[i] then
            Q.joined[i] = nil
            if Q.JoinPartyOn() then Q.AutoParty("join", s.map, now - 30, Clean(Q.WaitLine(i, now))) end
        end
        if e and e.left then
            local at = 999
            for _, m in ipairs(Q.SAY) do
                if e.left <= m * 60 then at = m break end
            end
            if not said then
                Q.said[i] = { map = s.map, last = at }
            elseif at < said.last then
                said.last = at
                if Q.PartyOn() then
                    Q.AutoParty("left", s.map, s.at, ("%s: about %d min left in the queue."):format(s.map, Mins(e.left)))
                end
            end
        end
    end
end

-- the box: there while you wait in a queue, gone when it pops or you leave it. Drag it anywhere; a right-click puts it
-- back at the top of the screen, a shift-click tells your party the queue you point at (on your own: only in your chat).
-- A row for each queue, with its battleground's mark (one with none: your side's banner)
Q.MARKS = {   -- (the mark's item, and its icon where the game doesn't say)
    ["Warsong Gulch"] = { 20558, "Interface\\Icons\\INV_Misc_Rune_07" },
    ["Arathi Basin"] = { 20559, "Interface\\Icons\\INV_Jewelry_Amulet_07" },
    ["Alterac Valley"] = { 20560, "Interface\\Icons\\INV_Jewelry_Necklace_21" },
}
function Q.Logo(map)
    local m = Q.MARKS[map]
    if m then
        local fn = C_Item and C_Item.GetItemIconByID or GetItemIcon
        local ok, icon = pcall(fn or function() end, m[1])
        return ok and Plain(icon) or m[2]
    end
    local fac = ns.BG and ns.BG.Mine and ns.BG.Mine() or "Alliance"
    return ns.BG and ns.BG.BANNER and ns.BG.BANNER[fac] or "Interface\\Icons\\INV_BannerPVP_02"
end
function Q.TellParty(line)
    local now = GetTime()
    if now - (Q.toldAt or -99) < 2 then return end   -- (a double click: once)
    Q.toldAt = now
    Q.ToParty(Clean(line))
end
local wait
local function PlaceWait()
    local p = db().bgWaitPoint
    wait:ClearAllPoints()
    if type(p) == "table" and tonumber(p[1]) and tonumber(p[2]) then
        -- (by its left edge: that stays put when the width changes. One kept from before that: its right edge)
        wait:SetPoint(p[3] == "L" and "TOPLEFT" or "TOPRIGHT", UIParent, "BOTTOMLEFT", p[1], p[2])
    else
        wait:SetPoint("TOP", UIParent, "TOP", 0, -120)
    end
end
local PaintWait, WaitTip
local function BuildWait()
    wait = CreateFrame("Frame", "WatchXQueueWait", UIParent)
    wait:Hide()
    wait:SetSize(220, 44)
    wait:SetFrameStrata("HIGH")
    wait:SetClampedToScreen(true)
    K.Flat(wait)
    if ns.PanelAlpha then ns.PanelAlpha(wait, 0.35) end   -- (a light ground: the text is what counts)
    wait.rows = {}
    wait:EnableMouse(true)
    wait:SetMovable(true)
    wait:RegisterForDrag("LeftButton")
    wait:SetScript("OnDragStart", function(self) self:StartMoving() end)
    wait:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local left, top = self:GetLeft(), self:GetTop()
        if left and top then db().bgWaitPoint = { left, top, "L" } end
        PlaceWait()
    end)
    wait:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then db().bgWaitPoint = nil; PlaceWait() return end
        if button ~= "LeftButton" or not (IsShiftKeyDown and IsShiftKeyDown()) then return end
        for _, row in ipairs(wait.rows) do
            if row:IsShown() and row:IsMouseOver() then ns.Safe("queue wait", Q.TellParty, row.line) return end
        end
    end)
    wait:SetScript("OnEnter", function() ns.Safe("queue wait", WaitTip) end)
    wait:SetScript("OnLeave", GameTooltip_Hide)
    local since = 0
    wait:SetScript("OnUpdate", function(_, dt)   -- (only while it shows)
        since = since + dt
        if since >= 1 then since = 0; ns.Safe("queue wait", PaintWait) end
    end)
    PlaceWait()
end
-- what the box shows for queue i (nil: not waiting in it): the time left big on the right with its span under it, the
-- name and what you've waited on the left, and how far along you are (part: 0 to 1)
function Q.WaitParts(i, now)
    local s = Q.since[i]
    if not s then return nil end
    local waited = math.max(0, now - s.at)
    local function MS(sec) sec = math.max(0, math.floor(sec)); return ("%d:%02d"):format(math.floor(sec / 60), sec % 60) end
    local p = { map = s.map, waited = MS(waited), line = Q.WaitLine(i, now) }
    local e = Q.Estimate(s.map, waited, Millis(GetBattlefieldEstimatedWaitTime, i))
    if not e then p.time, p.under = "–", "no times yet" return p end
    p.avg, p.all = MS(e.avg), e.all
    p.past = e.all > 0 and waited > e.avg
    if not e.left then p.time, p.under, p.late, p.part = "Longer", "than usual", true, 1 return p end
    p.time, p.under = "~" .. MS(e.left), "left"
    if e.low and Mins(e.low) < Mins(e.high) then p.under = ("%d to %d min"):format(Mins(e.low), Mins(e.high)) end
    p.part = waited / math.max(1, waited + e.left)
    return p
end
-- every part has its own fixed place, so nothing moves as the digits change
local ROW_W, ROW_H, TIME_X = 286, 40, 212
local function WaitRow(n)
    local row = wait.rows[n]
    if row then return row end
    row = CreateFrame("Frame", nil, wait)
    row:SetSize(ROW_W, ROW_H)
    row:SetPoint("TOPLEFT", wait, "TOPLEFT", 9, -8 - (n - 1) * (ROW_H + 8))
    row:EnableMouse(false)   -- (the box takes the clicks and the drag)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(32, 32)
    row.icon:SetPoint("TOPLEFT", row, "TOPLEFT", 0, 0)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local function Text(weight, size, x, y, w, grey)
        local t = row:CreateFontString(nil, "OVERLAY")
        ns.Font(t, weight, size)
        t.wxFont = true
        t:SetJustifyH("LEFT")
        t:SetWordWrap(false)
        t:SetWidth(w)
        t:SetPoint("TOPLEFT", row, "TOPLEFT", x, y)
        t:SetShadowColor(0, 0, 0, 0.9)
        t:SetShadowOffset(1, -1)
        t:SetTextColor(grey or 1, grey or 1, grey or 1)
        return t
    end
    row.name = Text("semibold", 14, 42, -1, TIME_X - 48)
    row.sub = Text("medium", 11, 42, -19, 82, 0.8)
    row.avg = Text("medium", 11, 126, -19, TIME_X - 130, 0.8)
    row.time = Text("semibold", 17, TIME_X, 0, ROW_W - TIME_X)
    row.under = Text("medium", 11, TIME_X, -19, ROW_W - TIME_X, 0.8)
    -- how far along: a thin line under it all
    row.ground = row:CreateTexture(nil, "BACKGROUND")
    row.ground:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.ground:SetSize(ROW_W, 3)
    row.ground:SetColorTexture(1, 1, 1, 0.15)
    row.fill = row:CreateTexture(nil, "ARTWORK")
    row.fill:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 0)
    row.fill:SetHeight(3)
    wait.rows[n] = row
    return row
end
-- pointed at: what the time is worked out from, and what the box does
function WaitTip()
    for _, row in ipairs(wait.rows) do
        local p = row.p
        if row:IsShown() and p and row:IsMouseOver() then
            GameTooltip:SetOwner(wait, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(p.map, 1, 0.82, 0)
            if p.avg then
                GameTooltip:AddLine((p.all or 0) > 0 and ("The average is from %d %s that popped"):format(p.all, p.all == 1 and "queue" or "queues")
                    or "The average is the game's own, until WatchX has seen a queue pop", 1, 1, 1, true)
            end
            GameTooltip:AddLine("Shift-click tells your party. Drag to move, right-click puts it back", 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
            return
        end
    end
end
function PaintWait()
    local list, now = {}, GetTime()
    for i = 1, tonumber(GetMaxBattlefieldID and GetMaxBattlefieldID()) or MAX_BATTLEFIELD_QUEUES or 3 do
        local p = Q.WaitOn() and Q.WaitParts(i, now)
        if p then list[#list + 1] = p end
    end
    if Q.waitTest and now < Q.waitTest then
        list = { { map = "Warsong Gulch", waited = "2:19", avg = "10:23", all = 6, time = "~8:04", under = "5 to 12 min", part = 0.22,
            line = "Warsong Gulch: |cff40ff40about 8:04 left (5 to 12 min)|r\n|cffbbbbbbWaited 2:19, avg queue time 10:23 (6)|r" } }
    end
    if #list == 0 then
        if wait then wait:Hide() end
        return
    end
    if not wait then BuildWait() end
    for n, p in ipairs(list) do
        local row = WaitRow(n)
        row.p, row.line = p, p.line
        row.icon:SetTexture(Q.Logo(p.map))
        row.name:SetText(p.map)
        row.sub:SetText("Waited " .. p.waited)
        row.avg:SetText(p.avg and ("Avg " .. p.avg) or "")
        row.time:SetText(p.time)
        row.under:SetText(p.under)
        local r, g, b = 0.25, 1, 0.25
        if p.late or p.past then r, g, b = 1, 0.82, 0 elseif not p.avg then r, g, b = 0.8, 0.8, 0.8 end   -- (gold: past the average)
        row.time:SetTextColor(r, g, b)
        row.fill:SetColorTexture(r, g, b, 0.9)
        row.fill:SetWidth(math.max(1, ROW_W * math.min(1, p.part or 0)))
        row.fill:SetShown(p.part ~= nil)
        row:Show()
    end
    for n = #list + 1, #wait.rows do wait.rows[n]:Hide() end
    wait:SetSize(ROW_W + 18, #list * (ROW_H + 8) + 8)
    if not wait:IsShown() then wait:Show() end
    local p = db().bgWaitPoint
    if type(p) == "table" and p[3] ~= "L" and wait:GetLeft() and wait:GetTop() then   -- (kept by its right edge: by its left from now on)
        db().bgWaitPoint = { wait:GetLeft(), wait:GetTop(), "L" }
        PlaceWait()
    end
end
Q.PaintWait = PaintWait
-- looked at every 2 seconds too: a queue the game told of with no event, or not yet at a /reload
function Q.WaitLook() Q.Watch(); PaintWait(); Q.WaitSay() end
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(2, function() if db() then ns.Safe("queue wait", Q.WaitLook) end end)
end
-- for /wx queue check: is the box on screen, and where
function Q.WaitWhere()
    if not (wait and wait:IsShown()) then return "The queue box isn't on screen." end
    return ("The queue box is on screen, %d from the left and %d from the bottom%s."):format(
        tonumber(wait:GetLeft()) or -1, tonumber(wait:GetBottom()) or -1, wait:IsVisible() and "" or ", but hidden with the UI")
end

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, Q.PREFIX) end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_STATUS", "CHAT_MSG_ADDON", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, prefix, text, chan, sender)
    if not db() then return end
    if e == "CHAT_MSG_ADDON" then
        if Plain(prefix) == Q.PREFIX and Q.SyncOn() then ns.Safe("queue check", Q.Heard, text, sender) end
        return
    end
    if e == "CHAT_MSG_PARTY" or e == "CHAT_MSG_PARTY_LEADER" then ns.Safe("queue wait", Q.PartyHeard, prefix, text) return end
    ns.Safe("queue wait", Q.Watch)
    ns.Safe("queue wait", Q.PaintWait)
    ns.Safe("invite timer", Q.Check)
end)
