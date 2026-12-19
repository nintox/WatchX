-- WatchX – Alterac Valley: its towers and bunkers and its bosses' health, in a small bar (asked for: "in AV we should
-- get towers, bunkers and boss healths").
-- Towers and bunkers: from the game's map pins (the battleground's own map): each one's icon as the map has it, its
-- short name, and while it's under attack the time till it burns – the game's own count where it gives one
-- (C_AreaPoiInfo.GetAreaPOISecondsLeft), else from when WatchX saw the attack start (4 minutes, or as long as the
-- last one here took). The Alliance's bunkers on the left in the order the Horde comes to them, the Horde's towers
-- on the right in the order the Alliance comes to them. A pin's state: its icon in the map's icon sheet (the tower
-- icons: 9 the Alliance taking one, 10 the Horde's, 11 the Alliance's, 12 the Horde taking one, 6 burnt), or its
-- description's words. /wx bg check there says what the game gives, to put right what doesn't fit.
-- Bosses: the two generals and the two captains, each side's under its towers, their health from whoever shows
-- them: your target, focus, mouseover, the nameplates and your team's targets (a light ticker, a second, only in
-- Alterac Valley). Not seen for a while: dimmed, the last health kept. Hidden values go straight to the bar and its
-- % (the game draws them).

local _, ns = ...
local K = ns.Kit
local db = function() return ns.db end
local A = {}
ns.AV = A
local Plain = function(v) if ns.Plain then return ns.Plain(v) end return v end

A.IDS = { [30] = true, [2197] = true }
A.NAMES = { ["Alterac Valley"] = true, ["Korrak's Revenge"] = true }
A.W, A.ROW, A.TOP, A.BAR = 236, 17, 22, 15
A.DUR = 240      -- (seconds a tower is under attack before it burns)
A.STALE = 10     -- (seconds without a look at a boss: dimmed)
A.SIDES = { "Alliance", "Horde" }
A.TOWERS = {
    Alliance = { { "Stonehearth Bunker", "Stonehearth" }, { "Icewing Bunker", "Icewing" },
                 { "Dun Baldar South Bunker", "DB South" }, { "Dun Baldar North Bunker", "DB North" } },
    Horde = { { "Iceblood Tower", "Iceblood" }, { "Tower Point", "Tower Point" },
              { "East Frostwolf Tower", "East FW" }, { "West Frostwolf Tower", "West FW" } },
}
A.BOSSES = {
    Alliance = { { "Vanndar Stormpike", "Vanndar" }, { "Captain Balinda Stonehearth", "Balinda" } },
    Horde = { { "Drek'Thar", "Drek'Thar" }, { "Captain Galvangar", "Galvangar" } },
}
A.TAKING = { [9] = "Alliance", [12] = "Horde" }   -- (a tower's icon while it's being taken: by whom)
A.BURNT = { [6] = true }
A.RGB = { Alliance = { 0.35, 0.6, 1 }, Horde = { 1, 0.32, 0.32 } }
A.POI = "Interface\\Minimap\\POIIcons"
A.ICON = { Alliance = 11, Horde = 10 }   -- (each side's own: shown till the map gives its pin)
-- the example (Show example, /wx bg, Unlock bars): a tower's state and seconds left, a boss's health or dead
A.SAMPLE = {
    towers = { ["Stonehearth Bunker"] = { "gone" }, ["Icewing Bunker"] = { "attacked", 161 }, ["Iceblood Tower"] = { "gone" },
               ["Tower Point"] = { "attacked", 65 } },
    bosses = { ["Vanndar Stormpike"] = { 100 }, ["Captain Balinda Stonehearth"] = { 0, true }, ["Drek'Thar"] = { 72 },
               ["Captain Galvangar"] = { 35, false, true } },
}

A.st, A.boss = {}, {}
A.byBoss = {}
for _, side in ipairs(A.SIDES) do for _, b in ipairs(A.BOSSES[side]) do A.byBoss[b[1]] = b end end
A.UNITS = { "target", "focus", "mouseover" }
for i = 1, 40 do A.UNITS[#A.UNITS + 1] = "nameplate" .. i end
A.RAID = {}
for i = 1, 40 do A.RAID[i] = "raid" .. i .. "target" end

function A.On() return db() and db().bgAvStatus ~= false end
function A.InAV()
    if not GetInstanceInfo then return false end
    local name, itype, _, _, _, _, _, id = GetInstanceInfo()
    if Plain(itype) ~= "pvp" then return false end
    id = tonumber(Plain(id))
    return (id and A.IDS[id]) or A.NAMES[Plain(name) or ""] or false
end
local function Clock(s)
    s = math.max(0, math.floor(s + 0.5))
    return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end
local function Text(parent, obj, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj and ns.FontObj(obj) or obj)
    fs.wxFont = true
    fs:SetWordWrap(false)
    fs:SetJustifyH(justify or "LEFT")
    return fs
end

-- ---------------------------------------------------------------- the towers, from the map
-- one pin's state: "gone" (burnt), "attacked" (and by whom), or "held"
function A.StateOf(p, owner)
    local d = type(p.desc) == "string" and p.desc:lower() or ""
    if A.BURNT[p.tex or -1] or d:find("destroy") then return "gone" end
    local by = A.TAKING[p.tex or -1]
    if by or (p.left and p.left > 0) or d:find("conflict") or d:find("contest") or d:find("attack") or d:find("assault") then
        return "attacked", by or (owner == "Alliance" and "Horde" or "Alliance")
    end
    return "held"
end
function A.SecondsLeft(id)
    if not (id and C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOISecondsLeft) then return nil end
    local ok, s = pcall(C_AreaPoiInfo.GetAreaPOISecondsLeft, id)
    s = ok and tonumber(Plain(s)) or nil
    return (s and s > 0) and s or nil
end
-- the map read again: each tower's state; an attack seen starting starts its clock, one burnt says how long it took
function A.ReadMap()
    local pois = ns.BG and ns.BG.MapPois and ns.BG.MapPois() or {}
    local now = GetTime()
    for _, side in ipairs(A.SIDES) do
        for _, t in ipairs(A.TOWERS[side]) do
            local p = pois[t[1]]
            local s = A.st[t[1]] or {}
            A.st[t[1]] = s
            if p then
                p.left = A.SecondsLeft(p.id)
                local state, by = A.StateOf(p, side)
                if state == "attacked" and s.state ~= "attacked" then s.since = s.state and now or nil end   -- (not seen start: no clock)
                if state == "gone" and s.state == "attacked" and s.since then
                    local took = now - s.since
                    if took > 150 and took < 400 and db() then db().avDur = math.floor(took + 0.5) end
                end
                if state ~= "attacked" then s.since = nil end
                s.state, s.by, s.tex, s.desc, s.id, s.left = state, by, p.tex, p.desc, p.id, p.left
                if p.left then s.leftAt = now end
            end
        end
    end
end
-- the time a tower has left (nil: not known)
function A.Left(s, now)
    if s.state ~= "attacked" then return nil end
    local game = A.SecondsLeft(s.id)
    if game then return game end
    if s.since then
        local left = (tonumber(db() and db().avDur) or A.DUR) - (now - s.since)
        if left > 0 then return left end
    end
    return nil
end

-- ---------------------------------------------------------------- the bosses, from whoever shows them
function A.ReadBoss(unit, now, seen)
    local ok, there = pcall(UnitExists, unit)
    if not (ok and Plain(there)) or Plain(UnitIsPlayer(unit)) == true then return end
    local name = Plain(UnitName(unit))
    local b = name and A.byBoss[name]
    if not b or seen[name] then return end
    seen[name] = true
    local e = A.boss[name] or {}
    A.boss[name] = e
    e.seen = now
    local cur, max = UnitHealth(unit), UnitHealthMax(unit)
    local c, m = tonumber(Plain(cur)), tonumber(Plain(max))
    local dead = Plain(UnitIsDeadOrGhost(unit)) == true or (c ~= nil and c <= 0)
    e.dead = dead
    local r = A.bossRow and A.bossRow[name]
    if c and m and m > 0 then
        e.pct = dead and 0 or math.floor(c / m * 100 + 0.5)
        if r then r.bar:SetMinMaxValues(0, 100); r.bar:SetValue(e.pct) end
    else   -- (hidden: the game fills the bar and writes the %)
        e.pct = nil
        if r then
            pcall(r.bar.SetMinMaxValues, r.bar, 0, max)
            pcall(r.bar.SetValue, r.bar, cur)
            local scale = CurveConstants and CurveConstants.ScaleTo100
            e.hidden = scale and UnitHealthPercent and pcall(function()
                r.pct:SetFormattedText("%.0f%%", UnitHealthPercent(unit, false, scale))
            end) or nil
        end
    end
end
function A.Scan(now)
    local seen = {}
    for i = 1, #A.UNITS do A.ReadBoss(A.UNITS[i], now, seen) end
    local n = tonumber(Plain(GetNumGroupMembers and GetNumGroupMembers())) or 0
    if IsInRaid and IsInRaid() then for i = 1, math.min(n, 40) do A.ReadBoss(A.RAID[i], now, seen) end end
end

-- ---------------------------------------------------------------- the bar
local function TowerTip(self)
    if ns.IsMoving and ns.IsMoving() then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(self.name, 1, 0.82, 0)
    GameTooltip:AddLine(self.what or "", 1, 1, 1)
    GameTooltip:Show()
end
local function Title()
    return "|cffffd100Alterac Valley|r, drag to move and use the wheel for its size (" .. K.Pct(A.fr:GetScale()) .. ")"
end
function A.Build()
    local d = db()
    local f = CreateFrame("Frame", "WatchXAV", UIParent)
    local rows = #A.TOWERS.Alliance
    local nb = #A.BOSSES.Alliance
    f:SetSize(A.W, A.TOP + rows * A.ROW + 6 + nb * (A.BAR + 2) + 6)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetScale(K.ClampScale(d.bgAvScale))
    local call = type(d.bgCallPoint) == "table" and d.bgCallPoint   -- (at first where your call-outs sit: none here)
    K.LoadPoint(f, "bgAvPoint", call and { call[1], call[2], call[3], call[4] } or { "RIGHT", "RIGHT", -60, 140 })
    K.Flat(f)
    if ns.PanelAlpha then ns.PanelAlpha(f, ns.BGAlpha and ns.BGAlpha() or 1) end
    f.wxName = "Alterac Valley"
    f.title = Text(f, "GameFontNormalSmall")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -6)
    f.title:SetText("Alterac Valley")
    local a = ns.C and ns.C.accent
    if a then f.title:SetTextColor(a[1], a[2], a[3]) end
    local half = (A.W - 16) / 2
    f.towers, A.bossRow = {}, {}
    for col, side in ipairs(A.SIDES) do
        local x = 8 + (col - 1) * (half + 4)
        for i, t in ipairs(A.TOWERS[side]) do
            local r = CreateFrame("Frame", nil, f)
            r:SetSize(half - 4, A.ROW - 1)
            r:SetPoint("TOPLEFT", f, "TOPLEFT", x, -A.TOP - (i - 1) * A.ROW)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(14, 14)
            r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
            r.icon:SetTexture(A.POI)
            r.label = Text(r, "GameFontHighlightSmall")
            r.label:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
            r.label:SetText(t[2])
            r.left = Text(r, "GameFontHighlightSmall", "RIGHT")
            r.left:SetPoint("RIGHT", r, "RIGHT", 0, 0)
            r.name, r.side = t[1], side
            r:EnableMouse(true)
            r:SetScript("OnEnter", TowerTip)
            r:SetScript("OnLeave", GameTooltip_Hide)
            f.towers[#f.towers + 1] = r
        end
        for i, b in ipairs(A.BOSSES[side]) do
            local r = CreateFrame("Frame", nil, f)
            r:SetSize(half - 4, A.BAR)
            r:SetPoint("TOPLEFT", f, "TOPLEFT", x, -A.TOP - rows * A.ROW - 6 - (i - 1) * (A.BAR + 2))
            r.bg = r:CreateTexture(nil, "BACKGROUND")
            r.bg:SetAllPoints()
            r.bg:SetColorTexture(0.08, 0.08, 0.08, 0.85)
            r.bar = CreateFrame("StatusBar", nil, r)
            r.bar:SetAllPoints()
            r.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
            local c = A.RGB[side]
            r.bar:SetStatusBarColor(c[1] * 0.7, c[2] * 0.7, c[3] * 0.7)
            r.bar:SetMinMaxValues(0, 100)
            r.bar:SetValue(0)
            local top = CreateFrame("Frame", nil, r)
            top:SetAllPoints()
            top:SetFrameLevel(r.bar:GetFrameLevel() + 2)
            r.label = Text(top, "GameFontHighlightSmall")
            r.label:SetPoint("LEFT", r, "LEFT", 4, 0)
            r.label:SetText(b[2])
            r.pct = Text(top, "GameFontHighlightSmall", "RIGHT")
            r.pct:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            r.name, r.side = b[1], side
            A.bossRow[b[1]] = r
        end
    end
    f:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(f) end
    f:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "bgAvPoint")
    end)
    f:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        K.Rescale(self, "bgAvScale", delta)
        K.SavePoint(self, "bgAvPoint")
        if A.label then A.label:Set(self, Title()) end
    end)
    f:EnableMouse(false)
    f:Hide()
    A.fr = f
end
function A.Alpha() if A.fr and ns.PanelAlpha then ns.PanelAlpha(A.fr, ns.BGAlpha and ns.BGAlpha() or 1) end end

function A.Paint()
    local f = A.fr
    if not (f and f:IsShown()) then return end
    local now, sample = GetTime(), (A.test or A.moving) and not A.InAV()
    for _, r in ipairs(f.towers) do
        local s = A.st[r.name] or {}
        local state, by, left = s.state, s.by, nil
        if sample then
            local x = A.SAMPLE.towers[r.name]
            state, left = x and x[1] or "held", x and x[2]
            by = state == "attacked" and (r.side == "Alliance" and "Horde" or "Alliance") or nil
        else
            left = A.Left(s, now)
        end
        local tex = (not sample and s.tex) or (state == "gone" and 6) or (state == "attacked" and (by == "Alliance" and 9 or 12)) or A.ICON[r.side]
        if r.tex ~= tex and ns.BG and ns.BG.PoiCoords then r.tex = tex; r.icon:SetTexCoord(ns.BG.PoiCoords(tex)) end
        r.icon:SetDesaturated(state == "gone")
        if state == "gone" then
            r.label:SetTextColor(0.45, 0.45, 0.45)
            r.left:SetText("")
            r.what = "Burnt"
        elseif state == "attacked" then
            local c = A.RGB[by or "Horde"]
            r.label:SetTextColor(c[1], c[2], c[3])
            r.left:SetText(left and Clock(left) or "")
            r.left:SetTextColor(c[1], c[2], c[3])
            r.what = "Under attack by the " .. (by or "enemy") .. (left and (", it burns in " .. Clock(left)) or "")
        else
            r.label:SetTextColor(1, 1, 1)
            r.left:SetText("")
            r.what = (s.state and ("The " .. r.side .. " holds it")) or (sample and ("The " .. r.side .. " holds it")) or "Not on the map yet"
        end
    end
    for name, r in pairs(A.bossRow) do
        local e = A.boss[name]
        local pct, dead, stale, known
        if sample then
            local x = A.SAMPLE.bosses[name]
            pct, dead, stale, known = x[1], x[2], x[3], true
        elseif e then
            pct, dead, stale, known = e.pct, e.dead, now - (e.seen or 0) > A.STALE, true
        end
        if not known then
            r.pct:SetText("?")
            r.pct:SetTextColor(0.62, 0.62, 0.62)
            r.bar:SetMinMaxValues(0, 100)
            r.bar:SetValue(0)
            r:SetAlpha(0.55)
        else
            if dead then
                r.pct:SetText("Dead")
                r.pct:SetTextColor(1, 0.3, 0.25)
                r.bar:SetMinMaxValues(0, 100)
                r.bar:SetValue(0)
            elseif pct then
                r.pct:SetText(pct .. "%")
                r.pct:SetTextColor(1, 1, 1)
                if sample then r.bar:SetMinMaxValues(0, 100); r.bar:SetValue(pct) end
            end   -- (hidden: the bar and its % as the game last wrote them)
            r:SetAlpha(stale and 0.55 or 1)
        end
    end
end
function A.Tick()
    if not (A.fr and A.fr:IsShown()) then return end
    local now = GetTime()
    if A.InAV() then
        A.Scan(now)
        if now - (A.readAt or 0) >= 5 then A.readAt = now; A.ReadMap() end   -- (the map: on its own news, and every 5 s)
    end
    A.Paint()
end
local ticker
local function Ticker(on)
    if on and not ticker then
        ticker = C_Timer.NewTicker(1, function() ns.Safe("alterac valley", A.Tick) end)
    elseif not on and ticker then
        ticker:Cancel()
        ticker = nil
    end
end
A.Ticking = function() return ticker ~= nil end
-- shown in Alterac Valley (and an example, or Unlock bars); else away
function A.Refresh()
    if not db() then return end
    local inAV = A.InAV()
    local want = A.On() and (inAV or A.test or A.moving) and true or false
    if want and not A.fr then A.Build() end
    if A.fr then A.fr:SetShown(want) end
    Ticker(want)
    if want then
        if inAV then A.readAt = GetTime(); A.ReadMap(); A.Scan(GetTime()) end
        A.Paint()
    end
end
function A.Reset() A.st, A.boss = {}, {} end
function A.Test()
    A.test = true
    if A.testTimer then A.testTimer:Cancel() end
    A.testTimer = C_Timer.NewTimer(30, function() A.test = nil; ns.Safe("alterac valley", A.Refresh) end)
    A.Refresh()
end
function ns.AVMove(on)
    A.moving = on and true or nil
    A.Refresh()
    local f = A.fr
    if not f then return end
    if on and f:IsShown() then
        f:EnableMouse(true)
        f:EnableMouseWheel(true)
        for _, r in ipairs(f.towers) do r:EnableMouse(false) end
        A.label = A.label or K.MakeLabel("WatchXAVLabel")
        A.label:Set(f, Title())
    else
        if f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
        f:EnableMouse(false)
        f:EnableMouseWheel(false)
        for _, r in ipairs(f.towers) do r:EnableMouse(true) end
        if A.label then A.label:Hide() end
    end
end
-- /wx bg check there: what the game's map gives for each tower, and the bosses seen
function A.Check()
    if not A.InAV() then return end
    local pois, have, parts = ns.BG and ns.BG.MapPois and ns.BG.MapPois() or {}, 0, {}
    for _, side in ipairs(A.SIDES) do
        for _, t in ipairs(A.TOWERS[side]) do
            local p = pois[t[1]]
            if p then
                have = have + 1
                local left = A.SecondsLeft(p.id)
                parts[#parts + 1] = ("%s %s%s%s"):format(t[2], tostring(p.tex or "?"), p.desc and (" " .. p.desc) or "",
                    left and (" " .. math.floor(left) .. "s") or "")
            end
        end
    end
    ns.Print(("Alterac Valley: the game's map has %d of its 8 towers and bunkers by name.%s"):format(have,
        #parts > 0 and (" Their icons: " .. table.concat(parts, ", ") .. ".") or ""))
    local seen = {}
    for name, e in pairs(A.boss) do seen[#seen + 1] = ("%s %ds ago"):format(A.byBoss[name][2], math.floor(GetTime() - (e.seen or 0))) end
    table.sort(seen)
    ns.Print(#seen > 0 and ("Bosses seen: " .. table.concat(seen, ", ") .. ".")
        or "No boss seen yet. Their health comes when you or your team target them or their nameplate shows.")
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "AREA_POIS_UPDATED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
    if not db() then return end
    if e == "AREA_POIS_UPDATED" then   -- (a tower attacked or burnt: read at once)
        if A.fr and A.fr:IsShown() and A.InAV() then ns.Safe("alterac valley", A.ReadMap); ns.Safe("alterac valley", A.Paint) end
        return
    end
    if e == "PLAYER_ENTERING_WORLD" then A.Reset() end   -- (a new game)
    ns.Safe("alterac valley", A.Refresh)
end)
