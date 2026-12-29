-- WatchX – the farm bar: one line while you farm. What you've looted (gold, and what the items fetch at a vendor), that
-- an hour, how many of the 5 dungeons an hour you've been in and when the next is free, and how long you've been at it.
--
-- When it shows: by itself as you go into a dungeon (not a raid or a battleground), and it stays 15 minutes after you're
-- out, so a trip to a vendor and a reset are part of it – back in within that goes on with the same count. Anywhere else:
-- /wx farm starts it, and stays till you stop it (/wx farm again, or right-click it).
-- Only loot counts: not what you sell (it was counted as it dropped), nor quests, mail or repairs. The Journal says which
-- gold was loot (Journal.lua). Kept over a /reload, or a logout of under 15 minutes. A second's timer while it shows,
-- nothing otherwise.
local _, ns = ...
local K = ns.Kit
local J = ns.Journal
local F = {}
ns.Farm = F
local db = function() return ns.db end

F.KEEP = 900    -- out of the dungeon (or logged out) this long: over
F.SOON = 120    -- too early to say an hour's worth before this
local f, label, shown

local function Now() return (time and time()) or math.floor(GetTime()) end
local function On() local d = db() return d ~= nil and d.farmBar ~= false end
-- this character's count (nil: none going): { who, t = started, seen = last looked at, inAt = last in a dungeon,
-- hand = started with /wx farm, g = copper looted, it = { [item] = how many } }
function F.Now()
    local d = db()
    local s = d and d.farm
    return type(s) == "table" and s.who == J.Key() and s or nil
end
function F.Start(hand)
    local d, who = db(), J.Key()
    if not d or who:sub(1, 1) == "?" then return nil end   -- (its name not readable yet)
    local now = Now()
    d.farm = { who = who, t = now, seen = now, inAt = now, hand = hand and true or nil, g = 0, it = {} }
    shown = nil
    return d.farm
end

-- ---------------------------------------------------------------- what came in
function F.Coins(c)   -- (from the Journal: copper that was loot)
    local s = F.Now()
    if s and (tonumber(c) or 0) > 0 then s.g = (s.g or 0) + c; F.Paint() end
end
function F.Loot(msg)
    local s = F.Now()
    if not s then return end
    local id, n, _, pushed = J.LootItem(msg)
    if not id or pushed then return end   -- (pushed: bought, mailed, a quest's – not looted)
    s.it[id] = (s.it[id] or 0) + n
    F.Paint()
end
-- what the items fetch at a vendor, and how many there are
function F.Items(s)
    local worth, n = 0, 0
    for id, c in pairs(s.it or {}) do worth = worth + (J.SellPrice(id) or 0) * c; n = n + c end
    return worth, n
end
-- all of it, that an hour (nil: too early), how long
function F.Sum(s)
    local total, len = (s.g or 0) + (F.Items(s)), math.max(0, Now() - s.t)
    return total, len >= F.SOON and math.floor(total / len * 3600) or nil, len
end

-- ---------------------------------------------------------------- the line
local GOLD, SILVER, COPPER, GREY = "|cffffd100", "|cffc7c7cf", "|cffeda55f", "|cff9a9a9a"
local function Coins(c, tail)   -- 72g 05s 77c (tail: "/h")
    c = math.max(0, math.floor(c or 0))
    local g, s, r = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    tail = tail or ""
    if g > 0 then return ("%s%dg|r %s%02ds|r %s%02dc%s|r"):format(GOLD, g, SILVER, s, COPPER, r, tail) end
    if s > 0 then return ("%s%ds|r %s%02dc%s|r"):format(SILVER, s, COPPER, r, tail) end
    return ("%s%dc%s|r"):format(COPPER, r, tail)
end
local function Mins(sec)
    local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
    return h > 0 and ("%dh %02dm"):format(h, m) or m .. "m"
end
local function Clock(sec) sec = math.max(0, math.floor(sec)) return ("%d:%02d"):format(math.floor(sec / 60), sec % 60) end
-- the dungeons this hour (the Journal's count, all your characters), looked up every 5 seconds
local hour = {}
function F.Hour()
    local now = Now()
    if not hour.at or now < hour.at or now - hour.at >= 5 or (hour.free and now >= hour.free) then
        hour.at, hour.n, hour.free = now, J.Hour(now)
    end
    return hour.n, hour.free
end
function F.Line(total, rate, n, free, len)
    local t = { Coins(total), rate and Coins(rate, "/h") or GREY .. "–/h|r" }
    if (n or 0) > 0 and db().journalRuns ~= false then
        local full = n >= J.LIMIT
        t[#t + 1] = (full and "|cffff4040" or n == J.LIMIT - 1 and "|cffff9040" or "|cffffffff") .. n .. "/" .. J.LIMIT .. "|r"
            .. ((full and free) and " |cffffffff" .. Clock(free - Now()) .. "|r" or "")
    end
    t[#t + 1] = "|cffffffff" .. Mins(len) .. "|r"
    return table.concat(t, "  |cff606060·|r  ")
end

local function Tip(self)
    local s = F.Now()
    if not s or ns.IsMoving() then return end
    local worth, items = F.Items(s)
    local total, rate, len = F.Sum(s)
    local n, free = F.Hour()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Farm bar")
    local function line(a, b) GameTooltip:AddDoubleLine(a, b, 0.8, 0.8, 0.8, 1, 1, 1) end
    line("Gold looted", Coins(s.g))
    line(items == 1 and "1 item, at a vendor" or items .. " items, at a vendor", Coins(worth))
    line("Together", Coins(total))
    line("An hour", rate and Coins(rate) or "after 2 minutes")
    line("Time", Mins(len))
    if (n or 0) > 0 and db().journalRuns ~= false then
        line("Dungeons this hour", n .. " of " .. J.LIMIT)
        if free then line(n >= J.LIMIT and "The next one is free in" or "The first one drops off in", Clock(free - Now())) end
    end
    GameTooltip:AddLine(s.hand and "Stays until you stop it." or "Goes away 15 minutes after you leave the dungeon.", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Click: the gold journal. Right-click: start over or stop.", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function Build()
    f = CreateFrame("Frame", "WatchXFarm", UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetSize(200, 22)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    ns.Panel(f, 6, ns.C.win, false, 0.7)
    f.text = f:CreateFontString(nil, "OVERLAY")
    f.text:SetFontObject(ns.FontObj("GameFontHighlight"))
    f.text.wxFont = true
    f.text:SetPoint("CENTER", f, "CENTER", 0, 0)
    f.text:SetWordWrap(false)
    K.LoadPoint(f, "farmPoint", { "TOP", "TOP", 0, -115 })
    ns.MoveHover(f)
    f:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "farmPoint")
    end)
    f:SetScript("OnMouseUp", function(self, button)
        if ns.IsMoving() or not F.Now() then return end
        if button == "RightButton" then
            ns.ShowMenu(self, "Farm bar", { { "Start over from zero", function() F.Again() end }, { "Stop", function() F.Stop() end } })
        else
            J.Toggle("gold")
        end
    end)
    f:SetScript("OnEnter", Tip)
    f:SetScript("OnLeave", GameTooltip_Hide)
    local work = ns.Timed(function() ns.Safe("farm bar", F.Check) end, "farm bar")
    f:SetScript("OnShow", function(self) if not self.tick then self.tick = C_Timer.NewTicker(1, work) end end)
    f:SetScript("OnHide", function(self) if self.tick then self.tick:Cancel(); self.tick = nil end end)
    f:Hide()
end

function F.Paint()
    local s, moving = F.Now(), ns.IsMoving()
    if not s and not (moving and On()) then
        if f then f:Hide() end
        if label then label:Hide() end
        return
    end
    if not f then Build() end
    local text
    if s then
        local total, rate, len = F.Sum(s)
        local n, free = F.Hour()
        text = F.Line(total, rate, n, free, len)
    else   -- (unlocked: an example to place it by)
        text = F.Line(720577, 1110953, 3, nil, 2280)
    end
    if text ~= shown then
        shown = text
        f.text:SetText(text)
        f:SetWidth(math.ceil(f.text:GetStringWidth() or 180) + 20)
    end
    f:Show()
    if moving then
        label = label or K.MakeLabel("WatchXFarmLabel")
        label:Set(f, "|cffffd100Farm bar|r · drag to move")
    elseif label then
        label:Hide()
    end
end

-- ---------------------------------------------------------------- when
function F.Check()
    local d = db()
    if not d then return end
    local s, now = F.Now(), Now()
    local _, kind = J.Where()
    local inside = kind == "party"
    if not inside then F.off = nil end
    if s then
        local over = now - (s.seen or s.t) > F.KEEP   -- (logged out that long)
        if inside then s.inAt = now end
        if not s.hand and (not On() or now - (s.inAt or s.t) > F.KEEP) then over = true end
        if over then d.farm = nil; s = nil else s.seen = now end
    end
    if not s and inside and On() and not F.off then F.Start(false) end
    F.Paint()
end
function F.Again()
    local s = F.Now()
    F.Start(s and s.hand)
    F.Paint()
end
-- stopped by you: what it came to, in chat – and not started again by itself in this dungeon
function F.Stop(quiet)
    local s = F.Now()
    if s and not quiet then
        local total, rate, len = F.Sum(s)
        ns.Print("Farmed for " .. Mins(len) .. ": " .. Coins(total) .. (rate and " (" .. Coins(rate, "/h") .. ")" or "") .. ".")
    end
    db().farm = nil
    F.off = select(2, J.Where()) == "party"
    F.Paint()
end
-- /wx farm: start, or stop
function F.Command()
    if F.Now() then F.Stop() return end
    if F.Start(true) then
        F.Paint()
        ns.Print("The farm bar counts from now. Type /wx farm again or right-click it to stop.")
    end
end
function ns.FarmMove() F.Paint() end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "CHAT_MSG_LOOT" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, msg)
    if e == "CHAT_MSG_LOOT" then ns.Safe("farm bar", F.Loot, msg) else ns.Safe("farm bar", F.Check) end
end)
