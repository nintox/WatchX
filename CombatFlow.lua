-- WatchX – Combat text: what you take, what you do and what you get, in three lanes of words that rise and fade, each
-- line with its icon and its colour.
--   To you (left): hits on you in red (crits big), heals in green, mana / rage / energy, dodged and missed in blue.
--   From you (right): your hits on your target in white – a spell's in its school's colour, with the spell's icon (the
--     one you just cast) – crits gold and big, your heals light green, misses grey. After a fight: your damage and DPS.
--   What you get (top): loot with the item's icon, how many and how many you have now; money in and out; XP and how
--     much to the next level; reputation and where you stand; honor; skill ups; a new level.
-- Forever has no combat log for addons: it's what the game says of you and your target (UNIT_COMBAT – the numbers
-- may be hidden in a fight; the game still draws them), the chat's loot / reputation / honor / skill lines, and your
-- XP and money as they change. The game's own combat text is switched off while this is on, and back after.
-- Each frame only while lines are up: one small mover sets each line's place and fade (the game hides your target's
-- numbers in a fight, and those words don't follow an animation – their place they do follow).
local _, ns = ...

local F = {}
ns.Flow = F

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
F.DEF = { flowOn = false, flowBlizz = true, flowIn = true, flowPower = true, flowMiss = true, flowAuras = false,
    flowOut = true, flowGroupAll = false, flowSummary = true, flowNote = true, flowLoot = true, flowMoney = true,
    flowXP = true, flowRep = true, flowHonor = true, flowSkill = true, flowIcons = true, flowOnTarget = true, flowPet = true, flowAoe = true, flowLand = true, flowGame = false, flowSize = 18, flowCrit = 1.75 }
local function Opt(k)
    local d = db()
    local v = d and d[k]
    if v == nil then return F.DEF[k] end
    return v
end
local function On() return Opt("flowOn") == true end
F.On = On
local function Want(k) return On() and Opt(k) ~= false end
-- Where your hits show – one of three, kept as you chose it: over your target (WatchX's own numbers rising from its
-- nameplate, an icon by each – the first choice), the game's own numbers over the mob (they land with the bolt) with
-- WatchX's icon beside them, or in your own place (the right lane, anywhere you drag it).
-- (For a while the game's numbers took the place of WatchX's over your target: once, WatchX's are back.)
function F.Where()
    local d = db()
    if d and not d.flowTargetBack then
        d.flowTargetBack = true
        if d.flowGame == true then d.flowGame = nil end
    end
    if Opt("flowGame") == true then return "game" end
    return Opt("flowOnTarget") ~= false and "target" or "lane"
end
function F.SetWhere(m)
    local d = db()
    d.flowGame = m == "game"
    d.flowOnTarget = m == "target"
    F.Refresh()
end
-- the game's numbers chosen: WatchX's icon by each (Icons off: the game's numbers alone)
function F.GameIcons() return Opt("flowGame") == true and Opt("flowIcons") ~= false end
-- how far left of the mob's middle the icon rises (Settings: Icon beside the number) – the game's number is in the middle
function F.IconSide() return math.max(0, math.min(120, tonumber(Opt("flowIconSide")) or 40)) end
local function Big(n)
    n = math.floor(n + 0.5)
    if BreakUpLargeNumbers then local ok, s = pcall(BreakUpLargeNumbers, n); if ok and s then return s end end
    return tostring(n)
end
local function Icon(name) return "Interface\\Icons\\" .. name end

-- the colours: to you warm (red hurt, green healed), from you bright (white, gold crits), what you get its own
F.C = {
    hurt = { 1, 0.25, 0.25 }, hurtCrit = { 1, 0.08, 0.08 }, healIn = { 0.3, 1, 0.4 }, dodgeIn = { 0.55, 0.8, 1 },
    hit = { 1, 1, 1 }, crit = { 1, 0.82, 0.15 }, healOut = { 0.6, 1, 0.55 }, missOut = { 0.62, 0.62, 0.62 },
    xp = { 0.72, 0.55, 1 }, rep = { 0.4, 0.68, 1 }, repDown = { 1, 0.42, 0.3 }, honor = { 1, 0.55, 0.2 },
    skill = { 0.4, 0.85, 1 }, money = { 1, 0.85, 0.3 }, spend = { 0.88, 0.48, 0.42 }, level = { 1, 0.85, 0.2 },
    buff = { 0.7, 0.9, 1 }, debuff = { 1, 0.55, 0.55 }, sum = { 1, 0.93, 0.7 },
    pet = { 1, 0.74, 0.45 }, petCrit = { 1, 0.62, 0.2 },
}
-- a spell school: its colour and an icon (a hit the game names no spell for)
F.SCHOOL = {
    [1] = { 1, 1, 1, "Ability_MeleeDamage" }, [2] = { 1, 0.9, 0.5, "Spell_Holy_HolyBolt" },
    [4] = { 1, 0.5, 0.1, "Spell_Fire_FlameBolt" }, [8] = { 0.4, 1, 0.35, "Spell_Nature_Lightning" },
    [16] = { 0.45, 0.8, 1, "Spell_Frost_FrostBolt02" }, [32] = { 0.72, 0.45, 1, "Spell_Shadow_ShadowBolt" },
    [64] = { 1, 0.5, 1, "Spell_Nature_StarFall" },
}
local MELEE = Icon("Ability_MeleeDamage")
local MISSES = { MISS = true, DODGE = true, PARRY = true, BLOCK = true, RESIST = true, IMMUNE = true, EVADE = true,
    ABSORB = true, DEFLECT = true, REFLECT = true }
local function Word(action)
    local w = _G[action]
    if type(w) == "string" and w ~= "" then return w end
    return action:sub(1, 1) .. action:sub(2):lower()
end

-- ---------------------------------------------------------------- the lanes
F.LANES = {
    ["in"] = { name = "WatchXFlowIn", title = "Combat text: to you", point = { "CENTER", "CENTER", -260, 30 },
        rise = 120, dur = 1.8, sample = "-1 234" },
    out = { name = "WatchXFlowOut", title = "Combat text: from you", point = { "CENTER", "CENTER", 260, 30 },
        rise = 120, dur = 1.8, sample = "2 468" },
    note = { name = "WatchXFlowNote", title = "Combat text: what you get", point = { "CENTER", "CENTER", 0, 210 },
        rise = 70, dur = 3.4, sample = "Silk Cloth ×2" },
}
F.ORDER = { "in", "out", "note" }
F.MAX = 16                    -- lines up at once in a lane
-- the words' size (Settings: Text size; what you get a little smaller) and how much bigger a crit is (Settings: Crits)
local function SIZE() return math.max(10, math.min(40, tonumber(Opt("flowSize")) or 18)) end
-- (a crit on you its own: Crits: to you – unset, as yours; down to 100 %, as big as a hit and no pop)
local function CRIT(k)
    local v = tonumber(Opt("flowCrit")) or 1.75
    if k == "in" then return math.max(1, math.min(2.6, tonumber(Opt("flowCritIn")) or v)) end
    return math.max(1.2, math.min(2.6, v))
end
F.CRIT = CRIT
local lanes = {}
function F.Lane(k) return lanes[k] end
local function LaneOn(k)
    if not On() then return false end
    if k == "in" then return Opt("flowIn") ~= false or Opt("flowAuras") == true end
    if k == "out" then return Opt("flowOut") ~= false end
    return Opt("flowNote") ~= false
end
local function Scale(k)
    local t = db() and db().flowScale
    return type(t) == "table" and tonumber(t[k]) or 1
end
-- its font (Settings: Font): like the bars (nil – the normal), or one of its own from the same list. Set straight from
-- the font's file – read back from the words after a font object, the game gave WoW text instead of the bars' font.
function F.FontKey()
    local k = Opt("flowFont")
    if type(k) == "string" and k ~= "bars" and ns.BarFontEntry and ns.BarFontEntry(k) then return k end
    return nil
end
function F.FontEntry() return ns.BarFontEntry and ns.BarFontEntry(F.FontKey() or ns.BarFontKey()) end
function F.FontName()
    local k = F.FontKey()
    if k then return ns.BarFontName(k) end
    return "Like the bars  |cff9d9d9d(" .. (ns.BarFontName and ns.BarFontName() or "the game's") .. ")|r"
end
function F.SetFont(k)
    db().flowFont = (k ~= "bars" and ns.BarFontEntry(k)) and k or nil
    if ns.RefreshFlowPage then ns.RefreshFlowPage() end
    F.Sample()
end
local function Font(fs, size)
    local e = F.FontEntry()
    local file = e and ns.BarFontFile(e)
    -- (a font that runs small: its points more, as on the bars – there for their 12, here for this size)
    local ok, set = false, false
    if file then ok, set = pcall(fs.SetFont, fs, file, math.floor(size * (1 + (e.plus or 0) / 12) + 0.5), "OUTLINE") end
    if not ok or set == false then   -- (one this client lacks: the game's text font)
        fs:SetFontObject("GameFontNormalLarge")
        pcall(fs.SetFont, fs, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "OUTLINE")
    end
    if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
end
-- Each line is moved by its place (SetPoint), not by an animation: in a fight the game hides your target's numbers
-- from addons, and such words don't follow an animation – the icon rose and the number stayed where it began. One
-- small mover, only while lines are up: per line a SetPoint, its fade and a crit's pop – no tables, nothing else.
local live, nLive = {}, 0
local mover = CreateFrame("Frame")
mover:Hide()
local POP, POPZ = 0.18, 1.5   -- (a crit: 1.5 times its size, down to it in 0.18 s)
local function Finish(l)   -- its time over, or put away early: hidden, back in its lane's pool
    l:Hide()
    l.gone = true
    local lane = l.lane
    if l.plate then l.plate = nil; lane.onPlates = math.max(0, (lane.onPlates or 1) - 1) end
    if not lane.busy[l] then return end
    lane.busy[l] = nil
    lane.n = math.max(0, lane.n - 1)
    lane.free[#lane.free + 1] = l
end
F.Finish = Finish
local function Place(l, t)
    local z = 1
    if l.big and t < POP then local p = 1 - t / POP; z = 1 + (POPZ - 1) * p * p end   -- (quick at first, then settles)
    if z ~= l.z then l.z = z; l:SetScale(z) end
    l:SetPoint("CENTER", l.anchor, l.rel, (l.x0 + l.vx * t) / z, (l.y0 + l.vy * t + l.bump) / z)   -- (offsets are in its own scale)
    local a = t > l.fadeAt and math.max(0, 1 - (t - l.fadeAt) / l.fadeT) or 1
    if a ~= l.a then l.a = a; l.fs:SetAlpha(a); l.icon:SetAlpha(a) end
end
mover:SetScript("OnUpdate", function()
    local now, i = GetTime(), 1
    while i <= nLive do
        local l = live[i]
        local t = now - l.t0
        if l.gone or t >= l.dur then
            if not l.gone then Finish(l) end
            l.live = nil
            live[i] = live[nLive]; live[nLive] = nil; nLive = nLive - 1
        else
            Place(l, t)
            i = i + 1
        end
    end
    if nLive == 0 then mover:Hide() end
end)
function F.Busy() return mover:IsShown() end
-- every line away at once (combat text off, the tests)
function F.Clear()
    for i = 1, nLive do local l = live[i]; if not l.gone then Finish(l) end; l.live = nil; live[i] = nil end
    nLive = 0
    mover:Hide()
end
local function NewLine(lane)
    local l = CreateFrame("Frame", nil, lane)
    l:SetSize(2, 2)
    l.lane = lane
    l.fs = l:CreateFontString(nil, "OVERLAY")
    l.fs:SetWordWrap(false)
    l.icon = l:CreateTexture(nil, "ARTWORK")   -- (placed on the line itself, beside the words: F.Layout)
    l.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    l.size = 0
    return l
end
local function BuildLane(k)
    if lanes[k] then return lanes[k] end
    local K, def = ns.Kit, F.LANES[k]
    local f = CreateFrame("Frame", def.name, UIParent)
    f:SetSize(190, 28)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(false)
    f.key, f.free, f.busy, f.n = k, {}, {}, 0
    K.LoadPoint(f, "flow" .. k .. "Point", def.point)
    f:SetScale(Scale(k))
    -- unlocked: a box to drag, with a line of it in it
    f.box = CreateFrame("Frame", nil, f)
    f.box:SetAllPoints()
    K.Flat(f.box, 0.55)
    f.box.text = f.box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.box.text:SetPoint("CENTER")
    f.box:Hide()
    f:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(f) end
    f:SetScript("OnDragStart", function(self)
        if ns.IsMoving and ns.IsMoving() then self.dragging = true; self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "flow" .. k .. "Point")
    end)
    f:SetScript("OnMouseWheel", function(self, delta)   -- unlocked: its size
        if not (ns.IsMoving and ns.IsMoving()) then return end
        F.SetLaneScale(k, Scale(k) + (delta > 0 and 0.1 or -0.1))
        K.SavePoint(self, "flow" .. k .. "Point")
    end)
    lanes[k] = f
    return f
end
-- a lane's own size (50 – 200 %): the wheel in Unlock, or the settings' steppers – to you, from you, what you get
function F.LaneScale(k) return Scale(k) end
function F.SetLaneScale(k, v)
    local d = db()
    d.flowScale = type(d.flowScale) == "table" and d.flowScale or {}
    d.flowScale[k] = math.floor(math.max(0.5, math.min(2, v)) * 100 + 0.5) / 100
    local f = lanes[k]
    if f then f:SetScale(d.flowScale[k]); F.Label(f) end
    if ns.RefreshFlowPage then ns.RefreshFlowPage() end
end
function F.Label(f)
    if not f.label then return end
    f.label:Set(f, "|cffffd100" .. F.LANES[f.key].title .. "|r · drag to move · wheel: size (" .. math.floor(Scale(f.key) * 100 + 0.5) .. "%)")
end

-- Over your target: your hits rise from its nameplate (not one the game keeps from addons), one over the other – the
-- newest at the bottom, the older ones pushed up – crits big. No nameplate: the lane.
-- The game's numbers chosen: just your spell's icon rises there, beside the game's number. No nameplate: none.
function F.PlateOf(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit or "target")
    if not ok or type(plate) ~= "table" then return end
    local okF, forbidden = pcall(function() return plate.IsForbidden and plate:IsForbidden() end)
    if not okF or forbidden then return end
    if plate.IsShown and not plate:IsShown() then return end
    return plate
end
-- a nameplate gone (the mob out of sight, dead): the lines on it with it
-- Your target's (over your target): where it fell kept a moment, for the killing blow the game tells of just after its
-- nameplate goes. The icons by the game's numbers: gone with it (the game's own numbers see to the killing blow).
function F.PlateGone(unit)
    local lane = lanes.out
    local mine = F.Where() == "target" and Plain(UnitIsUnit(unit, "target")) == true
    if not (mine or (lane and lane.onPlates and lane.onPlates > 0)) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or not plate then return end
    local pin
    if mine then
        pin = F.Pin(plate)
        F.fell = pin and { pin = pin, at = GetTime(), guid = Plain(UnitGUID(unit)) } or nil
    end
    if not lane then return end
    for l in pairs(lane.busy) do
        if l.plate == plate then
            if not l.only then pin = pin or F.Pin(plate) end
            if pin and not l.only then   -- (the killing blow too: left to rise and fade where the mob fell)
                l.plate = nil; lane.onPlates = math.max(0, (lane.onPlates or 1) - 1)
                l.anchor, l.rel = pin, "CENTER"
                l.dur, l.fadeAt = l.dur + F.HOLD, l.fadeAt + F.HOLD   -- (a moment longer before it fades: the last one seen)
                l:ClearAllPoints()
                Place(l, GetTime() - l.t0)
            else
                Finish(l)
            end
        end
    end
end
F.HOLD = 0.25
-- where your target fell, if just now (and it's still the one you have, or none): the killing blow goes there
function F.Fell()
    local f = F.fell
    if not f or GetTime() - f.at > 1.5 then return nil end
    local g = Plain(UnitGUID("target"))
    if g and f.guid and g ~= f.guid then return nil end
    return f.pin
end
-- where a nameplate's top was, on the screen: a spot of our own the lines on it go on from (a few, taken in turn)
F.pins, F.pinN = {}, 0
function F.Pin(plate)
    local ok, x, top = pcall(function() local cx = plate:GetCenter(); return cx, plate:GetTop() end)
    local es = ok and plate.GetEffectiveScale and plate:GetEffectiveScale()
    x, top, es = Plain(x), Plain(top), Plain(es)
    if type(x) ~= "number" or type(top) ~= "number" or type(es) ~= "number" then return nil end
    F.pinN = F.pinN % 16 + 1   -- (16: an AoE pull's mobs all dying at once keep their own spots)
    local pin = F.pins[F.pinN]
    if not pin then pin = CreateFrame("Frame", nil, UIParent); pin:SetSize(1, 1); F.pins[F.pinN] = pin end
    local u = Plain(UIParent:GetEffectiveScale())
    if type(u) ~= "number" or u <= 0 then u = 1 end
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * es / u, top * es / u)
    return pin
end

-- The icon and the words side by side, the two centred on the line – both placed on the line itself (a hidden number's
-- width is hidden too: an icon hung on such words lands anywhere). Words that can be read: their own width; a hidden
-- number: about four figures.
function F.Layout(l, plain, icon, size)
    l.fs:ClearAllPoints()
    l.icon:ClearAllPoints()
    local iw = icon and (size + 2 + 5) or 0
    local w = plain and tonumber(Plain(l.fs:GetStringWidth())) or nil
    if not w or w <= 0 then w = size * 2.2 end
    local left = -(w + iw) / 2
    if icon then l.icon:SetPoint("LEFT", l, "CENTER", left, 0) end
    l.fs:SetPoint("LEFT", l, "CENTER", left + iw, 0)
end

-- A line in a lane: o = { text | pre, n (a number – hidden ones too), post; rgb; icon (portrait: a unit's face); big;
-- small; only (just the icon, over the mob: by the game's own number); unit (whose nameplate – your target's unless
-- said); plate (the Test's stand-in) }. Each new
-- line starts at the bottom and pushes the ones still up over it, so they never sit on each other. Returns the line.
function F.Add(k, o)
    if not LaneOn(k) then return nil end
    local lane = BuildLane(k)
    if not lane:IsShown() then lane:Show() end
    local l = table.remove(lane.free)
    if not l then
        if lane.n >= F.MAX and not o.big then return nil end   -- (a flood: the newest wait for room – crits don't)
        l = NewLine(lane)
    end
    local def = F.LANES[k]
    local size = math.floor(SIZE() * (k == "note" and 0.85 or 1) * (o.big and CRIT(k) or o.small and 0.8 or 1) + 0.5)
    -- (its two parts kept apart: no text made for every line shown)
    local fk, fb = F.FontKey() or "bars", ns.BarFontKey and ns.BarFontKey() or ""
    if l.size ~= size or l.fontKey ~= fk or l.fontBar ~= fb then Font(l.fs, size); l.size, l.fontKey, l.fontBar = size, fk, fb end
    local shown, plain
    if o.only then
        l.fs:SetText("")
        shown, plain = true, true
    elseif o.text then
        l.fs:SetText(o.text)
        shown, plain = true, true
    else
        local v = Plain(o.n)
        if type(v) == "number" then
            if v == 0 and not o.zero then lane.free[#lane.free + 1] = l return nil end
            l.fs:SetText((o.pre or "") .. Big(v) .. (o.post or ""))
            shown, plain = true, true
        else   -- a number the game hides from addons in a fight: it still draws it
            shown = pcall(l.fs.SetFormattedText, l.fs, "%s%d%s", o.pre or "", o.n, o.post or "")
        end
    end
    if not shown then lane.free[#lane.free + 1] = l return nil end
    local c = o.rgb or F.C.hit
    l.fs:SetTextColor(c[1], c[2], c[3])
    local icon = (o.icon or o.portrait) and Opt("flowIcons") ~= false
    if icon then
        if not (o.portrait and SetPortraitTexture and pcall(SetPortraitTexture, l.icon, o.portrait)) then l.icon:SetTexture(o.icon) end
        l.icon:SetSize(size + 2, size + 2)
        l.icon:Show()
    else
        l.icon:Hide()
    end
    F.Layout(l, plain, icon, size)
    l.plainLine = plain and icon or nil
    -- where it starts: at the bottom – the newest always there – and the ones still up over the same place pushed up
    -- as far as needed, so the order reads from the top: the first, then the next … the last at the bottom
    local now, h = GetTime(), size + 6
    local onTarget = k == "out" and not o.only and F.Where() == "target"
    local plate = (o.only or onTarget) and (o.plate or F.PlateOf(o.unit or "target")) or nil
    if o.only and not plate then lane.free[#lane.free + 1] = l return nil end   -- (no nameplate: the game's number alone)
    local fell = not plate and onTarget and (o.unit or "target") == "target" and F.Fell()
    if l.plate then lane.onPlates = math.max(0, (lane.onPlates or 1) - 1) end
    l.plate, l.only = plate, o.only
    local anchor = plate or fell or lane
    if plate then lane.onPlates = (lane.onPlates or 0) + 1 end
    l.anchor, l.rel = anchor, plate and "TOP" or "CENTER"
    local over = plate or fell
    l.y0 = over and (h * 0.5 - 8) or 0   -- (on a nameplate: from its top edge, rising a little – the game's own way)
    l.vy = def.rise * (over and 0.45 or 1) / def.dur   -- (all as fast: none overtakes another)
    -- another mob than your target: scattered to a side and drifting out a little, as the game's own do – mobs in a
    -- heap (their nameplates on each other) don't put their numbers on each other; your target's: one column
    l.x0, l.vx = 0, 0
    if plate and o.only then l.x0 = -F.IconSide() end   -- (beside the game's number, not on it)
    if plate and o.unit and o.unit ~= "target" then
        local side = math.random() < 0.5 and -1 or 1
        l.x0 = side * (8 + math.random() * 34)
        l.vx = side * 22
        l.y0 = l.y0 + math.random() * 6
    end
    l.bump, l.h, l.big, l.t0 = 0, h, o.big and CRIT(k) > 1.05, now
    l.dur = def.dur * (o.big and 1.25 or 1)   -- (a crit stays a little longer)
    l.fadeT = math.min(0.7, l.dur / 3)
    l.fadeAt = l.dur - l.fadeT
    if fell then l.dur, l.fadeAt = l.dur + F.HOLD, l.fadeAt + F.HOLD end
    local low, lowY
    for i = 1, nLive do
        local m = live[i]
        if m ~= l and not m.gone and m.anchor == anchor then
            local my = m.y0 + m.vy * (now - m.t0) + m.bump - m.h * 0.5   -- (its bottom edge)
            if not lowY or my < lowY then low, lowY = m, my end
        end
    end
    local need = low and (l.y0 + h * 0.5 + 1 - lowY) or 0
    if need > 0 then
        for i = 1, nLive do
            local m = live[i]
            if m ~= l and not m.gone and m.anchor == anchor then m.bump = m.bump + need; Place(m, now - m.t0) end
        end
    end
    l.gone, l.z, l.a = false, nil, nil
    l:ClearAllPoints()
    Place(l, 0)
    l:Show()
    if not lane.busy[l] then lane.busy[l] = true; lane.n = lane.n + 1 end
    if not l.live then l.live = true; nLive = nLive + 1; live[nLive] = l end
    mover:Show()
    l.item = o.item
    return l
end

-- ---------------------------------------------------------------- to you, from you
-- Your casts, the last few (oldest first): each waits for its one hit on your target, in the order you cast them –
-- a Frostbolt and an Ice Lance right after it: the first frost hit the Frostbolt's, the next the Ice Lance's, each
-- with its icon (a later cast never takes an earlier one's place)
F.casts = {}
function F.Cast(spellID)
    local id = Plain(spellID)
    if type(id) ~= "number" or id == 6603 then return end   -- (Attack: the swings themselves)
    local S = C_Spell
    local function Ask(fn)
        if not (S and S[fn]) then return nil end
        local ok, v = pcall(S[fn], id)
        if not ok then return nil end
        return Plain(v)
    end
    local harm, help = Ask("IsSpellHarmful"), Ask("IsSpellHelpful")
    if harm == false and help == false then return end   -- (neither: a stance, a shout's buff on you – not a hit)
    local icon = S and S.GetSpellTexture and Plain(S.GetSpellTexture(id)) or (GetSpellTexture and Plain(GetSpellTexture(id)))
    F.Seed(id)
    local q = F.casts
    q[#q + 1] = { id = id, icon = icon, at = GetTime(), hits = 0, harm = harm, help = help, max = 1, travel = F.Travel(id) }
    if harm ~= false and not F.oneMob[id] then F.lastHarm = { id = id, icon = icon, at = q[#q].at, travel = q[#q].travel } end   -- (its hits on other mobs too)
    if #q > 6 then table.remove(q, 1) end
end
-- A spell that flies (Frostbolt, Fireball, Shadow Bolt, Wrath, shots, a wand): the game tells of its hit as it's
-- cast, the bolt lands later – how much later: how far your target is (the Range measure) over how fast it flies
-- (yards a second; any rank – by its name). Shown as it lands; a server that tells of it as it lands: at once.
F.SPEED = { [116] = 28, [133] = 24, [11366] = 24, [686] = 20, [6353] = 24, [5176] = 20, [75] = 35, [3044] = 35,
    [1978] = 35, [19434] = 35, [2643] = 35, [5116] = 35, [5019] = 30, [3018] = 35, [2764] = 30 }
local speedByName
local function SpellName(id)
    local f = C_Spell and C_Spell.GetSpellName
    if not f then return nil end
    local ok, n = pcall(f, id)
    return ok and Plain(n) or nil
end
-- The usual spells' schools, known from the start (by name: any rank) – a hit in another school is never theirs, even
-- the first (a shaman's Magma Totem pulsing as your Blizzard begins); the rest are learnt from their hits. The ones
-- that hit one mob only (a Frostbolt) never take a hit on another.
F.SCHOOL_BY_NAME = {
    -- area: theirs on every mob they hit
    ["Blizzard"] = 16, ["Arcane Explosion"] = 64, ["Flamestrike"] = 4, ["Cone of Cold"] = 16, ["Frost Nova"] = 16,
    ["Blast Wave"] = 4, ["Dragon's Breath"] = 4, ["Hellfire"] = 4, ["Hellfire Effect"] = 4, ["Rain of Fire"] = 4,
    ["Seed of Corruption"] = 32, ["Shadowfury"] = 32, ["Holy Nova"] = 2, ["Hurricane"] = 8, ["Swipe"] = 1,
    ["Chain Lightning"] = 8, ["Consecration"] = 2, ["Holy Wrath"] = 2, ["Volley"] = 64, ["Multi-Shot"] = 1,
    ["Explosive Trap Effect"] = 4, ["Whirlwind"] = 1, ["Cleave"] = 1, ["Thunder Clap"] = 1,
    -- one mob
    ["Frostbolt"] = 16, ["Fireball"] = 4, ["Fire Blast"] = 4, ["Scorch"] = 4, ["Pyroblast"] = 4, ["Ice Lance"] = 16,
    ["Arcane Missiles"] = 64, ["Shadow Bolt"] = 32, ["Immolate"] = 4, ["Corruption"] = 32, ["Curse of Agony"] = 32,
    ["Searing Pain"] = 4, ["Shadowburn"] = 32, ["Soul Fire"] = 4, ["Conflagrate"] = 4, ["Death Coil"] = 32,
    ["Drain Life"] = 32, ["Drain Soul"] = 32, ["Smite"] = 2, ["Holy Fire"] = 2, ["Mind Blast"] = 32, ["Mind Flay"] = 32,
    ["Shadow Word: Pain"] = 32, ["Wrath"] = 8, ["Starfire"] = 64, ["Moonfire"] = 64, ["Insect Swarm"] = 8,
    ["Lightning Bolt"] = 8, ["Earth Shock"] = 8, ["Flame Shock"] = 4, ["Frost Shock"] = 16, ["Exorcism"] = 2,
    ["Hammer of Wrath"] = 2, ["Holy Shock"] = 2, ["Arcane Shot"] = 64, ["Serpent Sting"] = 8,
}
F.fixed, F.oneMob = {}, {}   -- spell ID -> its school is the table's / it hits one mob only
do
    local one = {}
    for _, n in ipairs({ "Frostbolt", "Fireball", "Fire Blast", "Scorch", "Pyroblast", "Ice Lance", "Arcane Missiles",
        "Shadow Bolt", "Immolate", "Corruption", "Curse of Agony", "Searing Pain", "Shadowburn", "Soul Fire", "Conflagrate",
        "Death Coil", "Drain Life", "Drain Soul", "Smite", "Holy Fire", "Mind Blast", "Mind Flay", "Shadow Word: Pain",
        "Wrath", "Starfire", "Moonfire", "Insect Swarm", "Lightning Bolt", "Earth Shock", "Flame Shock", "Frost Shock",
        "Exorcism", "Hammer of Wrath", "Holy Shock", "Arcane Shot", "Serpent Sting" }) do one[n] = true end
    F.ONE_MOB = one
end
-- a spell of yours seen (cast, channelled, a DoT of yours): its school, if its name is one of the above
function F.Seed(id)
    if type(id) ~= "number" or F.fixed[id] then return end
    local n = SpellName(id)
    local s = n and F.SCHOOL_BY_NAME[n]
    if not s then return end
    F.fixed[id] = true
    F.schoolOf[id] = s
    if F.ONE_MOB[n] then F.oneMob[id] = true end
end
function F.Speed(id)
    if F.SPEED[id] then return F.SPEED[id] end
    if not speedByName then
        speedByName = {}
        for sid, v in pairs(F.SPEED) do local n = SpellName(sid); if n then speedByName[n] = v end end
    end
    local n = SpellName(id)
    return n and speedByName[n] or nil
end
function F.Yards()
    if not ns.MeasureRange then return nil end
    local ok, melee, lo, hi = pcall(ns.MeasureRange)
    if not ok then return nil end
    if melee == true then return 3 end
    if tonumber(hi) and tonumber(lo) then return (lo + hi) / 2 end
    if tonumber(lo) and lo > 0 then return lo + 5 end
    return nil
end
function F.Travel(id)
    if Opt("flowLand") == false then return nil end
    local sp = F.Speed(id)
    if not sp then return nil end
    return math.min(2.5, (F.Yards() or 25) / sp)
end
-- which school a spell hits in: the first hit after each cast is a vote – the most votes win (a stray hit that came
-- first once is outvoted by the next casts)
F.votes = {}
function F.Vote(id, school)
    if not (id and school) or F.fixed[id] then return end   -- (its school known by name: no vote changes it)
    local v = F.votes[id] or {}
    F.votes[id] = v
    v[school] = (v[school] or 0) + 1
    local cur = F.schoolOf[id]
    if not cur or v[school] > (v[cur] or 0) then F.schoolOf[id] = school end
end
-- a channel of yours (Arcane Missiles, Blizzard, Drain Life …): its ticks are yours while it lasts
function F.Channel(spellID, stop)
    if stop then
        if F.channel then F.channel.stop = GetTime() end
        return
    end
    local id = Plain(spellID)
    if type(id) ~= "number" then return end
    local S = C_Spell
    local ok, harm = pcall(function() return S and S.IsSpellHarmful and Plain(S.IsSpellHarmful(id)) end)
    if ok and harm == false then F.channel = nil return end
    F.Seed(id)
    F.channel = { id = id, icon = S and S.GetSpellTexture and Plain(S.GetSpellTexture(id)) or nil, at = GetTime() }
end
-- one of its ticks? Its school known: a hit in that school. Not known yet: alone, any but a physical one; in a group,
-- only one that comes as a tick would (about a whole second after it began – the first never before 0.7 s) – each
-- such a vote, the school with the most of them its (a stray hit outvoted by the next ticks)
function F.ChannelTick(school, now)
    local ch = F.channel
    if not (ch and school) or (ch.stop and now - ch.stop >= 0.6) then return nil end
    local known = F.schoolOf[ch.id]
    if F.fixed[ch.id] then return known == school and ch or nil end
    if school == 1 then return nil end
    if IsInGroup and IsInGroup() then
        local t = now - (ch.at or now)
        local ph = t % 1
        if t < 0.7 or (ph > 0.3 and ph < 0.7) then return nil end
    end
    F.Vote(ch.id, school)
    return F.schoolOf[ch.id] == school and ch or nil
end

-- Your pet: its casts (Firebolt, Claw …) – the next hit in a moment is its, with the spell's icon; its swings: a
-- physical hit on what it attacks while you don't swing yourself (in a group: only if no one else there is on it).
function F.PetCast(spellID)
    local id = Plain(spellID)
    if type(id) ~= "number" then return end
    local S = C_Spell
    local ok, harm = pcall(function() return S and S.IsSpellHarmful and Plain(S.IsSpellHarmful(id)) end)
    if ok and harm == false then return end
    local icon = S and S.GetSpellTexture and Plain(S.GetSpellTexture(id)) or nil
    F.petCast = { icon = icon, at = GetTime(), hits = 0 }
end
function F.PetOn(unit)
    if Plain(UnitExists("pet")) ~= true then return false end
    if UnitIsDead and Plain(UnitIsDead("pet")) == true then return false end
    return Plain(UnitIsUnit("pettarget", unit)) == true
end
-- (unit names made once, not on every hit: "raid7", and a unit's target "nameplate3" -> "nameplate3target")
local GU = { raid = {}, party = {} }
for i = 1, 40 do GU.raid[i] = "raid" .. i end
for i = 1, 4 do GU.party[i] = "party" .. i end
local TT = {}
local function TargetOf(u) local t = TT[u]; if not t then t = u .. "target"; TT[u] = t end return t end
-- someone else in your group on it (their target)?
function F.OthersOn(unit)
    if not (IsInGroup and IsInGroup()) then return F.Crowd(unit) end
    local raid = IsInRaid and IsInRaid()
    local n = raid and math.min(40, tonumber(Plain(GetNumGroupMembers())) or 0) or 4
    local names = raid and GU.raid or GU.party
    for i = 1, n do
        local u = names[i]
        if Plain(UnitExists(u)) == true and Plain(UnitIsUnit(u, "player")) ~= true and Plain(UnitIsUnit(TargetOf(u), unit)) == true then return true end
    end
    return false
end
-- out of a group, someone else on it all the same: a mob another has tagged, or one fighting another player than you
-- (the game says nothing of who hit it: then only what's surely yours shows, as in a group)
-- the nameplates on screen (nil: the game can't say) – one function, not a new one made at each ask
function F.Plates()
    local f = C_NamePlate and C_NamePlate.GetNamePlates
    if not f then return nil end
    local ok, plates = pcall(f)
    return ok and type(plates) == "table" and plates or nil
end
function F.Crowd(unit)
    if Plain(UnitIsTapDenied and UnitIsTapDenied(unit)) == true then return true end
    local t = TargetOf(unit)
    if Plain(UnitIsPlayer(t)) == true and Plain(UnitIsUnit(t, "player")) ~= true then return true end
    -- another player's nameplate whose target it is
    local plates = F.Plates()
    if plates then
        for _, p in ipairs(plates) do
            local u = p.namePlateUnitToken or (type(p.UnitFrame) == "table" and p.UnitFrame.unit)
            if type(u) == "string" and Plain(UnitIsPlayer(u)) == true and Plain(UnitIsUnit(u, "player")) ~= true
                and Plain(UnitIsUnit(TargetOf(u), unit)) == true then return true end
        end
    end
    return false
end
-- your pet's? (for a hit on unit): its cast just now, or its swing
function F.PetHit(unit, school)
    if not F.PetOn(unit) then return false end
    local pc = F.petCast
    if pc and GetTime() - pc.at < 1.6 and pc.hits < 2 then
        pc.hits = pc.hits + 1
        return true, pc.icon, "Shown, it's your pet's cast"
    end
    if (school == nil or school == 1) and not F.OthersOn(unit) then return true, nil, "Shown, it's your pet" end
    return false
end

-- Your DoTs on your target: their ticks are yours – in a group too – with the spell's icon. Which school a spell hits
-- in is learnt from your casts (F.Vote); one not learnt yet (a pure DoT) takes any spell's hit that isn't physical.
F.dots = {}       -- auraInstanceID -> { id, icon }
F.schoolOf = {}   -- spell ID -> the school its hits came in
-- a field of one aura (or of the game's news of them): in a fight the game can hand over one that can't even be read –
-- nil then, and the rest of the news (what went, too) is still taken (as AuraNews.lua reads them)
local function Index(t, k) return t[k] end
local function Field(a, k)
    local ok, v = pcall(Index, a, k)
    if ok then return Plain(v) end
end
local function MineAura(a)
    if Field(a, "isHarmful") == false then return false end
    local src = Field(a, "sourceUnit")
    if src then return src == "player" or src == "pet" end
    local inst, f = Field(a, "auraInstanceID"), C_UnitAuras and C_UnitAuras.IsAuraFilteredOutByInstanceID
    if inst and f then
        local ok, out = pcall(f, "target", inst, "HARMFUL|PLAYER")
        return ok and Plain(out) == false
    end
    return false
end
function F.ScanTarget()
    F.dots = {}
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not (get and UnitExists("target")) then return end
    for i = 1, 40 do
        local ok, a = pcall(get, "target", i, "HARMFUL|PLAYER")
        if not ok or type(a) ~= "table" then break end
        local inst = Field(a, "auraInstanceID")
        if inst then F.dots[inst] = { id = Field(a, "spellId"), icon = Field(a, "icon") }; F.Seed(F.dots[inst].id) end
    end
end
function F.TargetAuras(info)
    if type(info) ~= "table" or Field(info, "isFullUpdate") == true then return F.ScanTarget() end
    local added = Field(info, "addedAuras")
    if type(added) == "table" then
        for _, a in ipairs(added) do
            local inst = Field(a, "auraInstanceID")
            if inst and MineAura(a) then F.dots[inst] = { id = Field(a, "spellId"), icon = Field(a, "icon") }; F.Seed(F.dots[inst].id) end
        end
    end
    local gone = Field(info, "removedAuraInstanceIDs")
    if type(gone) == "table" then
        for _, inst in ipairs(gone) do inst = Plain(inst); if inst then F.dots[inst] = nil end end
    end
end
local function SchoolIcon(school)
    local sc = F.SCHOOL[school or 1]
    return sc and Icon(sc[4]) or MELEE
end
-- a DoT of yours on your target that hits in this school: its icon
function F.Dot(school)
    local loose
    for _, d in pairs(F.dots) do
        local s = d.id and F.schoolOf[d.id]
        if s then
            if s == school then return d.icon or SchoolIcon(school) end
        elseif school and school ~= 1 then
            loose = loose or d
        end
    end
    return loose and (loose.icon or SchoolIcon(school)) or nil
end
-- one of yours? Just after your cast: that spell. A DoT of yours on it: that one. Alone: yes (a pet's too). In a
-- group: your melee while you swing – others' hits on your target only if you want them. (and why, for /wx flow why)
-- Your swings: auto-attack on (the game says when it starts and stops – the swing timer's way; the old question for
-- it is gone from this client), shown with the weapon in your main hand
F.autoOn = false
function F.Swinging()
    if F.autoOn then return true end
    local f = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
    if not f then return false end
    local ok, v = pcall(f, 6603)
    return ok and Plain(v) == true
end
function F.SwingIcon()
    local t = GetInventoryItemTexture and Plain(GetInventoryItemTexture("player", 16))
    return t or MELEE
end
function F.Mine(school, heal)
    local now = GetTime()
    local physical = school == nil or school == 1
    local swing = F.Swinging()
    -- your casts: each its one hit (a spell lands once on your target), the oldest waiting first – one known to hit in
    -- this school before one whose school isn't known yet (a Frostbolt never takes a fire hit); used and old ones
    -- dropped as we go.
    local q, c, ci, guess, gi, voter = F.casts, nil, nil, nil, nil, nil
    local i = 1
    while i <= #q do
        local e = q[i]
        if e.hits >= (e.max or 1) or now - e.at >= 1.6 + (e.travel or 0) then
            table.remove(q, i)
        else
            if (heal and e.help ~= false) or (not heal and e.harm ~= false) then
                if not heal and not e.voted and not voter then voter = e end
                local known = (not heal) and e.id and F.schoolOf[e.id]
                if heal or not school or known == school then c, ci = e, i break end
                if not known and not guess then guess, gi = e, i end
            end
            i = i + 1
        end
    end
    if not c then c, ci = guess, gi end
    -- the vote: the cast this hit is given to; none – the oldest that hasn't voted (a school learnt wrong is outvoted)
    if not heal and c and not c.voted then voter = c elseif c then voter = nil end
    if voter and school and voter.id then voter.voted = true; F.Vote(voter.id, school) end
    if c then
        c.hits = c.hits + 1
        if c.hits >= (c.max or 1) then table.remove(q, ci) end
        local wait = c.travel and (c.travel - (now - c.at)) or 0
        if wait > 0.05 then   -- (its words only for /wx flow why: not made for every hit)
            return true, c.icon or SchoolIcon(school), F.why and F.why > 0 and ("Shown as your cast lands, %.1f s later"):format(wait) or nil, nil, wait
        end
        return true, c.icon or SchoolIcon(school), "Shown, it came just after your cast"
    end
    if not heal then
        -- your channel (Arcane Missiles, Blizzard …): its ticks while it lasts
        local ch = F.ChannelTick(school, now)
        if ch then return true, ch.icon, "Shown, it's your channel" end
        local pc = F.petCast
        if pc and now - pc.at < 1.6 and pc.hits < 2 and F.PetOn("target") then
            pc.hits = pc.hits + 1
            return true, pc.icon, "Shown, it's your pet's cast", true
        end
        local icon = F.Dot(school)
        if icon then return true, icon, "Shown, it's your DoT on it" end
        if physical and not swing and F.PetOn("target") and not F.OthersOn("target") then return true, nil, "Shown, it's your pet", true end
    end
    -- the rest: no icon (it could be any spell – only one WatchX knows gets its icon); your swing: your weapon
    local icon = (physical and swing) and F.SwingIcon() or nil
    local group = IsInGroup and IsInGroup()
    local pvp = Plain(UnitIsPlayer("target")) == true   -- (a player: anyone about may be hitting them – the game won't say)
    if not group and not pvp and not F.Crowd("target") then return true, icon, "Shown, you're alone on it" end
    if Opt("flowGroupAll") == true then return true, icon, "Shown, as your setting Others' hits too is on" end
    if physical and swing then return true, F.SwingIcon(), "Shown, it's your swing" end
    if not (F.why and F.why > 0) then return false end   -- (the words only for /wx flow why)
    return false, nil, ("Not shown. %s, it didn't come just after your cast, and no DoT of yours hits in its school"):format(group and "You're in a group" or pvp and "It's a player others may hit too" or "Someone else is on it")
end
-- /wx flow why: the next hits the game tells of on your target, and whether they were shown
F.SCHOOLNAME = { [1] = "physical", [2] = "holy", [4] = "fire", [8] = "nature", [16] = "frost", [32] = "shadow", [64] = "arcane" }
function F.Why(unit, action, amount, school, why)
    if not F.why or F.why <= 0 then return end
    F.why = F.why - 1
    local v = Plain(amount)
    ns.Print(("On %s, %s %s (%s). %s."):format(unit == "target" and "your target" or unit == "pet's target" and "your pet's target" or unit,
        action, v ~= nil and tostring(v) or "hidden", F.SCHOOLNAME[school or 1] or tostring(school), why))
    if F.why == 0 then ns.Print("That's all 12. Type /wx flow why again for more.") end
end
F.fight = { dmg = 0, start = nil }
-- mana in the blue of WatchX's mana bar (yours, if you picked one – the game's own is too dark to read), a little
-- lighter for words; rage, energy … in the game's colour
function F.ManaRGB()
    local R = ns.Res
    local c = R and R.OwnColor and R.OwnColor("resMpColor", { 0.2, 0.5, 1 }) or { 0.2, 0.5, 1 }
    return { c[1] + (1 - c[1]) * 0.25, c[2] + (1 - c[2]) * 0.25, c[3] + (1 - c[3]) * 0.25 }
end
local function PowerWord()
    local _, tok = UnitPowerType("player")
    tok = Plain(tok)
    local c = tok and tok ~= "MANA" and PowerBarColor and PowerBarColor[tok]
    return (tok and type(_G[tok]) == "string" and _G[tok]) or "Mana", c and { c.r, c.g, c.b } or F.ManaRGB()
end
-- the game's word on a hit, a heal, a miss – on you, or on your target
-- ---------------------------------------------------------------- what hit you
-- A hit on you shows what did it – a Shadow Bolt as a Shadow Bolt:
--   an enemy's spell cast at you a moment before (a bolt in flight up to 3 s, a strike at once) – several: the one
--     whose hits came in this school before, else the newest; each spell's school learnt from its hits;
--   a DoT on you ticking (Corruption …): the debuff whose ticks came in this school before, else the only one on you;
--   else the one hitting you – its face: your target first, then an enemy nameplate whose target you are;
--   else the world: a fall (a feather), drowning (the breath), fire, lava and the rest in their school's icon.
-- Your target's and the enemy nameplates' casts are heard for it (only while hits on you are on).
-- (TargetOf, above: "nameplate3" -> "nameplate3target", no string made per event)
F.foeCasts, F.foeSchool = {}, {}   -- the last few casts at you (newest first); spell ID -> the school its hits came in
function F.FoeCast(unit, spellID)
    if Plain(UnitCanAttack("player", unit)) ~= true or Plain(UnitIsUnit(TargetOf(unit), "player")) ~= true then return end
    local id = Plain(spellID)
    local icon = id and C_Spell and C_Spell.GetSpellTexture and Plain(C_Spell.GetSpellTexture(id))
    if not icon then return end
    table.insert(F.foeCasts, 1, { at = GetTime(), icon = icon, id = id })
    F.foeCasts[5] = nil
end
function F.Attacker()
    if Plain(UnitCanAttack("player", "target")) == true and Plain(UnitIsUnit("targettarget", "player")) == true then return "target" end
    local plates = F.Plates()
    if not plates then return nil end
    for _, p in ipairs(plates) do
        local u = p.namePlateUnitToken or (type(p.UnitFrame) == "table" and p.UnitFrame.unit)
        if type(u) == "string" and Plain(UnitCanAttack("player", u)) == true and Plain(UnitIsUnit(TargetOf(u), "player")) == true then
            return u
        end
    end
end
-- a DoT on you: the icon of one whose ticks came in this school before; else the only timed debuff on you (its id too)
function F.DotOnMe(school)
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return nil end
    local only, onlyId, n = nil, nil, 0
    for i = 1, 40 do
        local ok, a = pcall(get, "player", i, "HARMFUL")
        if not ok or type(a) ~= "table" then break end
        local id, icon, dur = Field(a, "spellId"), Field(a, "icon"), Field(a, "duration")
        if id and icon then
            if F.foeSchool[id] == school then return icon end
            if F.foeSchool[id] == nil and type(dur) == "number" and dur > 0 then only, onlyId, n = icon, id, n + 1 end
        end
    end
    if n == 1 then return nil, only, onlyId end
end
-- the icon (or a face: its unit) for a hit on you in this school: what's known to hit in it first (a spell cast at
-- you, a DoT on you), then what isn't known yet (the newest cast, the only DoT) – learnt from this hit
function F.Source(school)
    school = school or 1
    local now, known, kn, guess, gi = GetTime(), nil, nil, nil, nil
    for i, c in ipairs(F.foeCasts) do
        local sc = F.foeSchool[c.id]
        if now - c.at < (school == 1 and 0.4 or 3) then
            if sc == school then known, kn = c, i break end
            if sc == nil and not guess then guess, gi = c, i end
        end
    end
    if known then table.remove(F.foeCasts, kn); return known.icon end
    local dot, onlyDot, onlyId
    if school ~= 1 then
        dot, onlyDot, onlyId = F.DotOnMe(school)
        if dot then return dot end
    end
    if guess then
        table.remove(F.foeCasts, gi)
        F.foeSchool[guess.id] = school
        return guess.icon
    end
    if onlyDot then F.foeSchool[onlyId] = school; return onlyDot end
    local u = F.Attacker()
    if u then return nil, u end
    if school == 1 then
        if IsSwimming and Plain(IsSwimming()) == true then return Icon("Spell_Shadow_DemonBreath") end
        return Icon("Spell_Magic_FeatherFall")
    end
end

function F.Combat(unit, action, flag, amount, school)
    if not On() then return end
    action, flag, school = Plain(action), Plain(flag), Plain(school)
    if type(action) ~= "string" then return end
    local crit = flag == "CRITICAL" or flag == "CRUSHING"
    local small = flag == "GLANCING"
    if unit == "player" then
        if action == "WOUND" then
            if Opt("flowIn") == false then return end
            local sc = F.SCHOOL[school or 1]
            local icon, face = F.Source(school)
            F.Add("in", { pre = "-", n = amount, rgb = crit and F.C.hurtCrit or F.C.hurt, big = crit, small = small,
                icon = icon or (sc and Icon(sc[4])) or MELEE, portrait = face })
        elseif action == "HEAL" then
            if Opt("flowIn") == false or F.Eating("hp") then return end   -- (eating: its ticks from your health)
            F.Add("in", { pre = "+", n = amount, rgb = F.C.healIn, icon = Icon("Spell_Holy_Heal") })   -- (a crit heal: not big – a hit on you is what counts)
        elseif action == "ENERGIZE" then
            if Opt("flowPower") == false or Opt("flowIn") == false or F.Eating("mp") then return end
            local word, rgb = PowerWord()
            F.Add("in", { pre = "+", n = amount, post = " " .. word, rgb = rgb })
        elseif MISSES[action] then
            if Opt("flowMiss") == false or Opt("flowIn") == false then return end
            F.Add("in", { text = Word(action), rgb = F.C.dodgeIn, small = true })
        end
        return
    end
    if unit ~= "target" or Opt("flowOut") == false then return end
    if Plain(UnitIsUnit("target", "player")) == true then return end   -- (you: the lane to you has it)
    if Opt("flowGame") == true then   -- (the game's own numbers on your target: it draws them, WatchX the spell's icon by
        -- each – as the bolt lands, the game's number with it; your damage still summed)
        if action == "WOUND" or MISSES[action] then
            local mine, icon, why, pet, wait = F.Mine(school)
            F.Why("target", action, amount, school, mine and "Shown, the game's own number shows it" or why)
            local v = Plain(amount)
            if action == "WOUND" and mine and F.fight.start and type(v) == "number" then
                if pet then F.fight.pet = (F.fight.pet or 0) + v else F.fight.dmg = F.fight.dmg + v end
            end
            if mine and not pet and F.GameIcons() then
                local crit = action == "WOUND" and (flag == "CRITICAL" or flag == "CRUSHING")
                local sc = F.SCHOOL[school or 1]
                icon = icon or (action == "WOUND" and sc and Icon(sc[4])) or nil
                if icon then F.Later(wait, "out", { only = true, icon = icon, big = crit, small = action ~= "WOUND" }) end
            end
        end
        return
    end
    if action == "WOUND" then
        local mine, icon, why, pet, wait = F.Mine(school)
        F.Why("target", action, amount, school, why)
        if not mine then return end
        if pet then return F.PetLine("target", amount, crit, small, school, icon) end
        local sc = F.SCHOOL[school or 1]
        local rgb = crit and F.C.crit or (sc and { sc[1], sc[2], sc[3] }) or F.C.hit
        F.Later(wait, "out", { n = amount, post = crit and "!" or "", rgb = rgb, big = crit, small = small, icon = icon })
        local v = Plain(amount)
        if F.fight.start and type(v) == "number" then F.fight.dmg = F.fight.dmg + v end
    elseif action == "HEAL" then
        local mine, icon = F.Mine(2, true)
        if not mine then return end
        F.Add("out", { pre = "+", n = amount, rgb = F.C.healOut, big = crit, icon = icon })
    elseif MISSES[action] then
        local mine, icon, why, pet, wait = F.Mine(school)
        F.Why("target", action, amount, school, why)
        if not mine or (pet and Opt("flowPet") == false) then return end
        F.Later(wait, "out", { text = Word(action), rgb = F.C.missOut, small = true, icon = icon or (pet and Icon("Ability_Hunter_BeastCall")) or nil,
            portrait = pet and not icon and "pet" or nil })
    end
end
-- a line now, or as your bolt lands
function F.Later(wait, k, o)
    if not (wait and wait > 0.05 and C_Timer) then return F.Add(k, o) end
    -- (the mob it was cast at: with another target by the time it lands, the number stays with the first one's
    --  nameplate – or goes to the lane when that's gone – and never rises from the new target)
    local guid = not o.unit and UnitGUID and Plain(UnitGUID("target")) or nil
    local plate = guid and not o.plate and F.PlateOf("target") or nil
    C_Timer.After(wait, function()
        if guid and Plain(UnitGUID("target")) ~= guid then
            if plate and plate.IsShown and not plate:IsShown() then plate = nil end
            if plate then o.plate = plate else o.unit = "none" end
        end
        ns.Safe("combat text", F.Add, k, o)
    end)
end
-- your pet's hit: a little smaller, its face beside it (its spell's icon for a cast), physical in its own colour
function F.PetLine(unit, amount, crit, small, school, icon)
    if Opt("flowPet") == false then return end
    local sc = F.SCHOOL[school or 1]
    local rgb = crit and F.C.petCrit or ((school == nil or school == 1) and F.C.pet) or (sc and { sc[1], sc[2], sc[3] }) or F.C.pet
    F.Add("out", { n = amount, post = crit and "!" or "", rgb = rgb, small = not crit, icon = icon or Icon("Ability_Hunter_BeastCall"),
        portrait = not icon and "pet" or nil, unit = unit })
    local v = Plain(amount)
    if F.fight.start and type(v) == "number" then F.fight.pet = (F.fight.pet or 0) + v end
end
-- your pet on another than your target: what the game says of that one (its nameplate's unit) – its hits only
function F.PetCombat(unit, action, flag, amount, school)
    if not On() or Opt("flowOut") == false or Opt("flowPet") == false or Opt("flowGame") == true then return end
    action, flag, school = Plain(action), Plain(flag), Plain(school)
    if action ~= "WOUND" and not MISSES[action] then return end
    if Plain(UnitIsUnit(unit, "target")) == true then return end   -- (your target: heard as such)
    local mine, icon, why = F.PetHit(unit, school)
    F.Why("pet's target", action, amount, school, why or "Not shown, it isn't your pet's")
    if not mine then return end
    F.petShown = true   -- (taken: not asked again as an area hit of yours, so it's never shown and counted twice)
    if action == "WOUND" then
        F.PetLine(unit, amount, flag == "CRITICAL" or flag == "CRUSHING", flag == "GLANCING", school, icon)
    else
        F.Add("out", { text = Word(action), rgb = F.C.missOut, small = true, icon = icon or Icon("Ability_Hunter_BeastCall"),
            portrait = not icon and "pet" or nil, unit = unit })
    end
end
-- which unit your pet's target is, when it isn't yours: its nameplate – heard on a frame of its own
F.petUnit = nil
local pw = CreateFrame("Frame")
pw:SetScript("OnEvent", function(_, _, unit, ...)
    if unit and unit == F.petUnit then
        F.petShown = nil
        ns.Safe("combat text", F.PetCombat, unit, ...)
        -- (not your pet's: it can still be your own area hit – asked here, after the pet, and not on the other frame)
        if not F.petShown and F.hearingAoe then ns.Safe("combat text", F.AoeCombat, unit, ...) end
    end
end)
function F.PetAway()
    return On() and Opt("flowOut") ~= false and Opt("flowPet") ~= false and Opt("flowGame") ~= true and Plain(UnitExists("pettarget")) == true
        and Plain(UnitIsUnit("pettarget", "target")) ~= true
end
function F.PetWatch()
    local unit
    if F.PetAway() and C_NamePlate and C_NamePlate.GetNamePlates then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        for _, p in ipairs(ok and type(plates) == "table" and plates or {}) do
            local u = p.namePlateUnitToken or (p.UnitFrame and p.UnitFrame.unit)
            if u and Plain(UnitIsUnit(u, "pettarget")) == true then unit = u break end
        end
    end
    if unit == F.petUnit then return end
    F.petUnit = unit
    pw:UnregisterEvent("UNIT_COMBAT")
    if unit and not pcall(pw.RegisterUnitEvent, pw, "UNIT_COMBAT", unit) then F.petUnit = nil end
end

-- Your hits on other mobs than your target (Arcane Explosion, Blizzard, Whirlwind, Multi-Shot, Consecration …): what
-- the game says of each nameplate. Yours: just after a cast of yours that hits in that school (any number of them – an
-- area spell hits them all), your channel's ticks, or – alone – any on a mob that has you on its threat list. In a
-- group, others' hits on those are left out. Over your target: each rises from its own mob; else the right lane.
F.lastHarm = nil   -- { id, icon, at, travel }: your last harmful cast
function F.AoeOn()
    return On() and Opt("flowOut") ~= false and (Opt("flowGame") ~= true or F.GameIcons()) and Opt("flowAoe") ~= false
end
local function Threat(unit)   -- has it you on its threat list (a mob you're fighting)?
    if not UnitThreatSituation then return false end
    local ok, v = pcall(UnitThreatSituation, "player", unit)
    return ok and Plain(v) ~= nil
end
function F.AoeMine(unit, school)
    local now = GetTime()
    local physical = school == nil or school == 1
    local h = F.lastHarm
    local grouped = IsInGroup and IsInGroup()
    if h and now - h.at <= 1.2 + (h.travel or 0) then
        local known = F.schoolOf[h.id]
        if (known and known == school) or (not known and not grouped) then
            return true, h.icon or SchoolIcon(school), "Shown, your cast hits more than your target"
        end
    end
    local ch = F.ChannelTick(school, now)
    if ch then return true, ch.icon, "Shown, it's your channel" end
    if not grouped and unit ~= F.petUnit and Threat(unit) then
        return true, (physical and F.Swinging()) and F.SwingIcon() or nil, "Shown, you're alone and it's fighting you"
    end
    return false, nil, "Not shown. It isn't your target, it didn't come just after your cast in its school, and it isn't your channel's tick"
end
function F.AoeCombat(unit, action, flag, amount, school)
    if not F.AoeOn() then return end
    action, flag, school = Plain(action), Plain(flag), Plain(school)
    if action ~= "WOUND" and not MISSES[action] then return end
    if Plain(UnitIsUnit(unit, "target")) == true then return end   -- (your target: heard as such)
    if Plain(UnitCanAttack("player", unit)) ~= true then return end
    local mine, icon, why = F.AoeMine(unit, school)
    F.Why(unit, action, amount, school, why)
    if not mine then return end
    if Opt("flowGame") == true then   -- (the game's numbers: just the icon by each, on its mob)
        local v = Plain(amount)
        if action == "WOUND" and F.fight.start and type(v) == "number" then F.fight.dmg = F.fight.dmg + v end
        local sc = F.SCHOOL[school or 1]
        icon = icon or (action == "WOUND" and sc and Icon(sc[4])) or nil
        if icon then F.Add("out", { only = true, icon = icon, small = true, unit = unit }) end
        return
    end
    if action == "WOUND" then
        local crit = flag == "CRITICAL" or flag == "CRUSHING"
        local sc = F.SCHOOL[school or 1]
        local rgb = crit and F.C.crit or (sc and { sc[1], sc[2], sc[3] }) or F.C.hit
        F.Add("out", { n = amount, post = crit and "!" or "", rgb = rgb, small = not crit, icon = icon, unit = unit })   -- (a little smaller than your target's; a crit not big)
        local v = Plain(amount)
        if F.fight.start and type(v) == "number" then F.fight.dmg = F.fight.dmg + v end
    else
        F.Add("out", { text = Word(action), rgb = F.C.missOut, small = true, icon = icon, unit = unit })
    end
end
-- heard on a frame of its own, only while it's on: the game's news of every unit's hits – nameplates only
local aoeEv = CreateFrame("Frame")
aoeEv:SetScript("OnEvent", function(_, _, unit, ...)
    if type(unit) ~= "string" or unit:byte(1) ~= 110 or not unit:find("^nameplate%d") then return end   -- (110: "n")
    if unit == F.petUnit then return end   -- (your pet's mob: heard on the pet's frame, which asks here when the hit isn't the pet's)
    ns.Safe("combat text", F.AoeCombat, unit, ...)
end)
function F.HearAoe()
    local on = F.AoeOn()
    if on == F.hearingAoe then return end
    F.hearingAoe = on
    if on then pcall(aoeEv.RegisterEvent, aoeEv, "UNIT_COMBAT") else pcall(aoeEv.UnregisterEvent, aoeEv, "UNIT_COMBAT") end
end

-- Eating, drinking: each tick – "+61" with the food's icon, "+120 Mana" with the drink's – read from your health and
-- mana as they rise (the game tells addons of a food's tick only now and then). Its own word on them is skipped
-- meanwhile (F.Combat), so none shows twice. Out of a fight only (you can't eat in one).
F.vitals = {}
function F.Eating(what)
    if InCombatLockdown() or not ns.EatingNow then return nil end
    local ok, e = pcall(ns.EatingNow)
    return ok and type(e) == "table" and e[what] or nil
end
function F.Prime()   -- (where they are now: the first tick after a fight or a load is a rise from here)
    F.vitals = { hp = tonumber(Plain(UnitHealth("player"))), mp = tonumber(Plain(UnitPower("player", 0))) }
end
-- /wx flow why: each eating or drinking tick too – what WatchX saw, and what it did
function F.EatWhy(fmt, ...)
    if not F.why or F.why <= 0 then return end
    F.why = F.why - 1
    ns.Print(fmt:format(...))
end
function F.Vitals(what)
    if InCombatLockdown() then F.vitals[what] = nil return end
    local raw
    if what == "hp" then raw = UnitHealth("player") else raw = UnitPower("player", 0) end
    local cur = tonumber(Plain(raw))
    local was = F.vitals[what]
    F.vitals[what] = cur
    if Opt("flowIn") == false or (what == "mp" and Opt("flowPower") == false) then return end
    local icon = F.Eating(what)
    if not icon then return end   -- (not eating or drinking: regen isn't shown)
    local word = what == "hp" and "health" or "mana"
    local gain
    if cur and was then
        if cur <= was then return F.EatWhy("Eating, and your %s went from %d to %d. It didn't rise, so nothing is shown.", word, was, cur) end
        gain = cur - was
        F.EatWhy("Eating, and your %s went from %d to %d, so +%d is shown.", word, was, cur, gain)
    elseif raw ~= nil and cur == nil then
        -- the game hides the number from addons: one tick's worth from the food's or drink's own words, once a tick
        local t = ns.EatingTicks and ns.EatingTicks()
        local tk = t and t[what]
        if not tk then return F.EatWhy("Eating, but the game hides your %s and the %s's tooltip names no tick, so nothing is shown.", word, what == "hp" and "food" or "drink") end
        local now = GetTime()
        if now - (F.vitals[what .. "At"] or 0) < tk.period * 0.7 then return end   -- (its regen between ticks)
        F.vitals[what .. "At"] = now
        gain = tk.amount
        F.EatWhy("Eating, but the game hides your %s, so +%d from the %s's tooltip is shown.", word, gain, what == "hp" and "food" or "drink")
    else
        return   -- (the first reading: the next tick is a rise from it)
    end
    if gain <= 0 then return end
    if what == "hp" then
        F.Add("in", { pre = "+", n = gain, rgb = F.C.healIn, icon = icon })
    else
        F.Add("in", { pre = "+", n = gain, post = " " .. ((type(MANA) == "string" and MANA) or "Mana"), rgb = F.ManaRGB(), icon = icon })
    end
end

-- a fight: started, over – then your damage and DPS (what the game let WatchX read of it)
function F.FightStart() F.fight.dmg, F.fight.pet, F.fight.start = 0, 0, GetTime() end
function F.FightEnd()
    local f = F.fight
    local start = f.start
    f.start = nil
    local pet = f.pet or 0
    local all = f.dmg + pet
    if not start or all <= 0 or not Want("flowSummary") then return end
    local secs = math.max(1, math.floor(GetTime() - start + 0.5))
    F.Add("note", { text = ("%s damage%s  ·  %s DPS  ·  %d:%02d"):format(Big(all), pet > 0 and ("  |cffffbd73(pet " .. Big(pet) .. ")|r") or "",
        Big(all / secs), math.floor(secs / 60), secs % 60), rgb = F.C.sum, icon = Icon("Ability_DualWield") })
end

-- your buffs and debuffs coming and going (off unless ticked): the game's news of them – a new one; one cast again
-- while you still have it (Arcane Intellect, Mark of the Wild … renewed: the game calls that a change, not a new one –
-- shown when its end moved on); one going. What you had already (a reload, a zone): read once, quietly, so its
-- renewal and its going show too.
F.auras = {}   -- instance -> { name, icon, helpful, ends }
local function AuraEntry(a)
    local nm, icon, help, dur, ends = Field(a, "name"), Field(a, "icon"), Field(a, "isHelpful"), Field(a, "duration"), Field(a, "expirationTime")
    if type(nm) ~= "string" or type(dur) ~= "number" or dur <= 0 then return nil end
    return { nm, icon, help ~= false, type(ends) == "number" and ends or 0 }
end
local function AuraLine(e, plus)
    F.Add("in", { text = (plus and "+" or "-") .. e[1], rgb = plus and (e[3] and F.C.buff or F.C.debuff) or { 0.6, 0.6, 0.6 },
        icon = e[2], small = true })
end
function F.ReadAuras()   -- (what you have now, quietly)
    F.auras = {}
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get then return end
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        for i = 1, 40 do
            local ok, a = pcall(get, "player", i, filter)
            if not ok or type(a) ~= "table" then break end
            local inst, e = Field(a, "auraInstanceID"), AuraEntry(a)
            if inst and e then F.auras[inst] = e end
        end
    end
end
function F.Auras(info)
    if not Want("flowAuras") or type(info) ~= "table" then return end
    if Field(info, "isFullUpdate") == true then return F.ReadAuras() end
    local added = Field(info, "addedAuras")
    if type(added) == "table" then
        for _, a in ipairs(added) do
            local inst, e = Field(a, "auraInstanceID"), AuraEntry(a)
            if inst and e then F.auras[inst] = e; AuraLine(e, true) end
        end
    end
    local changed, by = Field(info, "updatedAuraInstanceIDs"), C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
    if type(changed) == "table" and by then
        for _, inst in ipairs(changed) do
            inst = Plain(inst)
            local ok, a = false, nil
            if inst then ok, a = pcall(by, "player", inst) end
            local e = ok and type(a) == "table" and AuraEntry(a) or nil
            if e then
                local was = F.auras[inst]
                F.auras[inst] = e
                if was and e[4] > was[4] + 2 then AuraLine(e, true) end   -- (renewed; a stack more alone: not)
            end
        end
    end
    local gone = Field(info, "removedAuraInstanceIDs")
    if type(gone) == "table" then
        for _, inst in ipairs(gone) do
            inst = Plain(inst)
            local e = inst and F.auras[inst]
            if e then F.auras[inst] = nil; AuraLine(e, false) end
        end
    end
end

-- ---------------------------------------------------------------- what you get
-- a pattern from the game's own words ("You receive loot: %sx%d." -> its parts), the rest of the line free
local function Pat(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
    p = p:gsub("%%%%%d%%%$s", "(.+)"):gsub("%%%%s", "(.+)"):gsub("%%%%%d%%%$d", "(%%d+)"):gsub("%%%%d", "(%%d+)")
        :gsub("%%%%%%%.1f", "([%%d%%.]+)")
    return "^" .. p
end
local function Pats(names)
    local out = {}
    for _, n in ipairs(names) do local p = Pat(_G[n]); if p then out[#out + 1] = p end end
    return out
end
function F.ItemInfo(id)
    local CI = C_Item
    local icon = CI and CI.GetItemIconByID and Plain(CI.GetItemIconByID(id)) or (GetItemIcon and Plain(GetItemIcon(id)))
    local q = CI and CI.GetItemQualityByID and Plain(CI.GetItemQualityByID(id))
    local r, g, b = 1, 1, 1
    if q and CI.GetItemQualityColor then
        local ok, rr, gg, bb = pcall(CI.GetItemQualityColor, q)
        if ok and tonumber(rr) then r, g, b = rr, gg, bb end
    elseif q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
        local c = ITEM_QUALITY_COLORS[q]
        r, g, b = c.r, c.g, c.b
    end
    return icon, { r, g, b }
end
local function Have(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not f then return nil end
    local ok, n = pcall(f, id)
    return ok and tonumber(Plain(n)) or nil
end
-- "You receive loot: [Silk Cloth]x2." – yours only (the group's loot lines aren't)
function F.Loot(msg)
    if not Want("flowLoot") or Opt("flowNote") == false then return end
    msg = Plain(msg)
    if type(msg) ~= "string" then return end
    F.lootPats = F.lootPats or Pats({ "LOOT_ITEM_SELF_MULTIPLE", "LOOT_ITEM_PUSHED_SELF_MULTIPLE", "LOOT_ITEM_CREATED_SELF_MULTIPLE",
        "LOOT_ITEM_SELF", "LOOT_ITEM_PUSHED_SELF", "LOOT_ITEM_CREATED_SELF" })
    for _, p in ipairs(F.lootPats) do
        local link, n = msg:match(p)
        if link then
            local id = tonumber(link:match("item:(%d+)"))
            if not id then return end
            local name = link:match("%[(.-)%]") or link
            n = tonumber(n) or 1
            local icon, rgb = F.ItemInfo(id)
            local text = name .. (n > 1 and (" ×" .. n) or "")
            local l = F.Add("note", { text = text, rgb = rgb, icon = icon, item = id })
            -- a moment later (the bags have it then): how many you have
            if l and C_Timer then
                C_Timer.After(0.4, function()
                    local have = Have(id)
                    if l.item == id and l:IsShown() and have and have > n then
                        l.fs:SetText(text .. "  |cffaaaaaa(" .. have .. ")|r")
                        F.Layout(l, true, l.icon:IsShown(), l.size)
                    end
                end)
            end
            return
        end
    end
end
-- money in words: "1g 23s 45c", each letter in its coin's colour (the game's coin pictures read as a 0 at this size)
function F.Coins(c)
    c = math.floor(c)
    local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if g > 0 then t[#t + 1] = Big(g) .. "|cffffd700g|r" end
    if s > 0 then t[#t + 1] = s .. "|cffc7c7cfs|r" end
    if k > 0 or #t == 0 then t[#t + 1] = k .. "|cffeda55fc|r" end
    return table.concat(t, " ")
end
function F.CoinIcon(c)
    return Icon(c >= 10000 and "INV_Misc_Coin_01" or c >= 100 and "INV_Misc_Coin_03" or "INV_Misc_Coin_05")
end
-- money in and out, from what you have (loot, quests, sales – and what you pay)
function F.Money()
    local now = Plain(GetMoney and GetMoney())
    if type(now) ~= "number" then return end
    local was = F.money
    F.money = now
    if not was or not Want("flowMoney") or Opt("flowNote") == false then return end
    local d = now - was
    if d == 0 then return end
    F.Add("note", { text = (d > 0 and "+" or "-") .. F.Coins(math.abs(d)), rgb = d > 0 and F.C.money or F.C.spend, icon = F.CoinIcon(math.abs(d)) })
end
-- experience, from what you have: + how much, how much to the next level
function F.XP()
    local xp, max, lvl = Plain(UnitXP("player")), Plain(UnitXPMax("player")), Plain(UnitLevel("player"))
    if type(xp) ~= "number" or type(max) ~= "number" then return end
    local was = F.xp
    F.xp = { xp, max, lvl }
    if not was or not Want("flowXP") or Opt("flowNote") == false then return end
    local d = (lvl ~= was[3]) and (was[2] - was[1] + xp) or (xp - was[1])
    if d <= 0 then return end
    F.Add("note", { text = "+" .. Big(d) .. " XP  |cffaaaaaa(" .. Big(max - xp) .. " to go)|r", rgb = F.C.xp, icon = Icon("Spell_Holy_SurgeOfLight") })
end
function F.Level(lvl)
    lvl = Plain(lvl)
    if not Want("flowXP") or Opt("flowNote") == false or type(lvl) ~= "number" then return end
    F.Add("note", { text = "Level " .. lvl .. "!", rgb = F.C.level, big = true, icon = Icon("Spell_Holy_SurgeOfLight") })
end
-- where you stand with a faction: "Honored 38%" (when the game says)
function F.Standing(name)
    local get = C_Reputation and C_Reputation.GetFactionDataByIndex
    local n = (C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetNumFactions()) or (GetNumFactions and GetNumFactions()) or 0
    for i = 1, math.min(tonumber(Plain(n)) or 0, 200) do
        local nm, standing, lo, hi, val
        if get then
            local ok, d = pcall(get, i)
            if ok and type(d) == "table" then nm, standing, lo, hi, val = d.name, d.reaction, d.currentReactionThreshold, d.nextReactionThreshold, d.currentStanding end
        elseif GetFactionInfo then
            local ok, a, _, s, l, h, v = pcall(GetFactionInfo, i)
            if ok then nm, standing, lo, hi, val = a, s, l, h, v end
        end
        if Plain(nm) == name and tonumber(lo) and tonumber(hi) and tonumber(val) then
            local word = _G["FACTION_STANDING_LABEL" .. tostring(standing)]
            local pct = hi > lo and math.floor((val - lo) / (hi - lo) * 100) or 100
            return (type(word) == "string" and (word .. " ") or "") .. pct .. "%"
        end
    end
end
function F.Rep(msg)
    if not Want("flowRep") or Opt("flowNote") == false then return end
    msg = Plain(msg)
    if type(msg) ~= "string" then return end
    F.upPats = F.upPats or Pats({ "FACTION_STANDING_INCREASED_DOUBLE_BONUS", "FACTION_STANDING_INCREASED_ACH_BONUS",
        "FACTION_STANDING_INCREASED_BONUS", "FACTION_STANDING_INCREASED" })
    F.downPats = F.downPats or Pats({ "FACTION_STANDING_DECREASED" })
    F.nowPats = F.nowPats or Pats({ "FACTION_STANDING_CHANGED" })
    local icon = Icon("Achievement_Reputation_01")
    for _, set in ipairs({ { F.upPats, "+", F.C.rep }, { F.downPats, "-", F.C.repDown } }) do
        for _, p in ipairs(set[1]) do
            local name, n = msg:match(p)
            if name and tonumber(n) then
                local where = F.Standing(name)
                F.Add("note", { text = set[2] .. n .. " " .. name .. (where and ("  |cffaaaaaa(" .. where .. ")|r") or ""), rgb = set[3], icon = icon })
                return
            end
        end
    end
    for _, p in ipairs(F.nowPats) do
        local standing, name = msg:match(p)
        if standing then F.Add("note", { text = standing .. " with " .. name .. "!", rgb = F.C.level, big = true, icon = icon }) return end
    end
end
function F.Honor(msg)
    if not Want("flowHonor") or Opt("flowNote") == false then return end
    msg = Plain(msg)
    if type(msg) ~= "string" then return end
    local n = tonumber(msg:match("(%d+)%D*$"))
    if not n or n <= 0 then return end
    local who = msg:match("^(.-) dies")
    local side = Plain(UnitFactionGroup("player"))
    F.Add("note", { text = "+" .. n .. " Honor" .. (who and ("  |cffaaaaaa" .. who .. "|r") or ""), rgb = F.C.honor,
        icon = Icon(side == "Horde" and "INV_BannerPVP_01" or "INV_BannerPVP_02") })
end
function F.Skill(msg)
    if not Want("flowSkill") or Opt("flowNote") == false then return end
    msg = Plain(msg)
    if type(msg) ~= "string" then return end
    F.skillPats = F.skillPats or Pats({ "SKILL_RANK_UP" })
    for _, p in ipairs(F.skillPats) do
        local skill, rank = msg:match(p)
        if skill and rank then
            local icon = C_Spell and C_Spell.GetSpellTexture and Plain(C_Spell.GetSpellTexture(skill))
            F.Add("note", { text = skill .. " " .. rank, rgb = F.C.skill, icon = icon or Icon("INV_Misc_Book_09") })
            return
        end
    end
end

-- ---------------------------------------------------------------- the game's own combat text: off while this is on
-- The numbers over your target (damage, DoTs, your pet's, healing) and the words over you. Forever's client names
-- most of them "…_v2" (the old names are gone there): each is tried by both names, the ones the game has switched.
F.CVARS = { "enableFloatingCombatText", "floatingCombatTextCombatDamage", "floatingCombatTextCombatLogPeriodicSpells",
    "floatingCombatTextPetMeleeDamage", "floatingCombatTextPetSpellDamage", "floatingCombatTextCombatHealing",
    "floatingCombatTextCombatHealingAbsorbTarget" }
local function GameHas(k)
    local ok, v = pcall(GetCVar, k)
    if ok and v ~= nil then return tostring(v) end
end
function F.Blizz()
    if not (GetCVar and SetCVar) then return end
    if InCombatLockdown() then F.blizzLater = true return end
    F.blizzLater = nil
    local d = db()
    -- (always while ours is on – both at once is every number twice; "The game's own numbers": those left to it.
    -- An old "The game's own off" unticked no longer counts: the switch is gone, it was too easy to read the wrong way)
    local off = On()
    if off then
        -- "The game's numbers": those the game's, and switched ON – each login, on every PC (the game keeps them per
        -- computer: a new one, or one where they were off, had none) – only the words over you off. What it was before
        -- is kept, to put back when WatchX's combat text goes off.
        local game = Opt("flowGame") == true
        d.flowWas = type(d.flowWas) == "table" and d.flowWas or {}
        for _, base in ipairs(F.CVARS) do
            local mine = base == "enableFloatingCombatText" or not game
            local want = mine and "0" or "1"
            for _, k in ipairs({ base, base .. "_v2" }) do
                local v = GameHas(k)
                if v and v ~= want then
                    if d.flowWas[k] == nil then d.flowWas[k] = v end
                    pcall(SetCVar, k, want)
                end
            end
        end
    elseif type(d.flowWas) == "table" then
        for k, v in pairs(d.flowWas) do pcall(SetCVar, k, v) end
        -- the words over you back on, but the game never loaded them (they were off at login): loaded now
        if d.flowWas.enableFloatingCombatText == "1" and not _G.CombatText then
            local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
            if load then pcall(load, "Blizzard_CombatText") end
        end
        d.flowWas = nil
    end
    -- the words over you: the game's own frame for them hidden too (it may not hear the setting until a reload)
    local ct = _G.CombatText
    if ct and ct.Hide then
        if off then
            if ct:IsShown() then F.hidCT = true; ct:Hide() end
        elseif F.hidCT then
            F.hidCT = nil
            ct:Show()
        end
    end
end

-- ---------------------------------------------------------------- on, off, unlocked, a test
function F.Refresh()
    if F.HearBusy then F.HearBusy() end
    F.Where()   -- (once: over your target again, after the game's numbers had taken its place)
    F.PetWatch()
    if F.HearFoes then F.HearFoes() end
    if F.HearAoe then F.HearAoe() end
    if Want("flowAuras") then F.ReadAuras() end
    for _, k in ipairs(F.ORDER) do
        if LaneOn(k) then BuildLane(k):Show()
        elseif lanes[k] then lanes[k]:Hide() end
    end
    if ns.IsMoving and ns.IsMoving() then F.Move(true) end
    F.Blizz()
    if ns.RefreshFlowPage then ns.RefreshFlowPage() end
end
function F.Set(v)
    db().flowOn = v and true or false
    if v then F.Money(); F.XP() end
    F.Refresh()
end
function F.Move(on)
    for _, k in ipairs(F.ORDER) do
        local f = lanes[k]
        if on and LaneOn(k) then
            f = BuildLane(k)
            f:Show()
            f.box.text:SetText(F.LANES[k].sample)
            f.box:Show()
            f:EnableMouse(true)
            f:EnableMouseWheel(true)
            f.label = f.label or ns.Kit.MakeLabel(F.LANES[k].name .. "Label")
            F.Label(f)
        elseif f then
            if f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
            f.box:Hide()
            f:EnableMouse(false)
            f:EnableMouseWheel(false)
            if f.label then f.label:Hide() end
        end
    end
end
ns.FlowMove = F.Move
-- a hit and a crit in each lane: what a size looks like (the settings' steppers)
function F.Sample()
    if not On() then return end
    local s = F.SCHOOL
    local P = (F.Where() == "target" or F.GameIcons()) and Opt("flowOut") ~= false and F.TestPlate(4) or nil   -- (over your target / the game's numbers' icons: there)
    local G = F.Where() == "game" or nil
    F.Add("out", { n = 482, rgb = { s[16][1], s[16][2], s[16][3] }, icon = Icon("Spell_Frost_FrostBolt02"), plate = P, only = G })
    F.Add("in", { pre = "-", n = 213, rgb = F.C.hurt, icon = MELEE })
    if C_Timer then
        C_Timer.After(0.35, function()
            ns.Safe("combat text", F.Add, "out", { n = 1206, post = "!", rgb = F.C.crit, big = true, icon = Icon("Spell_Fire_FlameBolt"), plate = P, only = G })
            ns.Safe("combat text", F.Add, "in", { pre = "-", n = 480, rgb = F.C.hurtCrit, big = true, icon = Icon("Spell_Fire_FlameBolt") })
        end)
    end
end
-- The test over your target: your target's nameplate – none, a stand-in mob a little over your head for the test's
-- time (its name and health bar, the bar going down as you hit it)
function F.TestPlate(hold)
    local real = F.PlateOf("target")
    if real then return real end
    local d = F.dummy
    if not d then
        d = CreateFrame("Frame", "WatchXFlowDummy", UIParent)
        d:SetSize(130, 24)
        d:SetFrameStrata("MEDIUM")
        d:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
        d.name = d:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        d.name:SetPoint("TOP", d, "TOP", 0, 0)
        d.name:SetText("Test target")
        d.name:SetTextColor(1, 0.32, 0.26)
        d.bar = CreateFrame("StatusBar", nil, d)
        d.bar:SetPoint("BOTTOMLEFT", d, "BOTTOMLEFT", 0, 0)
        d.bar:SetPoint("BOTTOMRIGHT", d, "BOTTOMRIGHT", 0, 0)
        d.bar:SetHeight(10)
        d.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        d.bar:SetStatusBarColor(0.85, 0.12, 0.1)
        d.bar:SetMinMaxValues(0, 100)
        local edge = d.bar:CreateTexture(nil, "BACKGROUND", nil, -1)
        edge:SetPoint("TOPLEFT", d.bar, "TOPLEFT", -1, 1)
        edge:SetPoint("BOTTOMRIGHT", d.bar, "BOTTOMRIGHT", 1, -1)
        edge:SetColorTexture(0, 0, 0, 1)
        local bg = d.bar:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.2, 0.03, 0.03, 0.9)
        F.dummy = d
    end
    d.hp = 100
    d.bar:SetValue(100)
    d:Show()
    local token = {}
    d.token = token
    C_Timer.After(hold or 8, function() if d.token == token then d:Hide() end end)
    return d
end
-- /wx flow test and the Test button: a little of each, one after another – your hits where you chose (the game's own
-- numbers: just WatchX's icons, on your target or a stand-in), hits on you, what you get
function F.Demo()
    if not On() then ns.Print("Combat text is off. Turn it on in Settings > Combat text, or type /wx flow on.") return end
    local C, s = F.C, F.SCHOOL
    local where = F.Where()
    local P = (where == "target" or F.GameIcons()) and Opt("flowOut") ~= false and F.TestPlate(7.5) or nil
    local function out(o)
        if where == "game" then
            if not P or not o.icon then return end
            o.only = true
        end
        o.plate = P
        F.Add("out", o)
        local d = F.dummy
        if P and P == d and not o.text then d.hp = math.max(6, d.hp - 7); d.bar:SetValue(d.hp) end
    end
    local function sch(n) return { s[n][1], s[n][2], s[n][3] } end
    local steps = {
        function() out({ n = 482, rgb = sch(16), icon = Icon("Spell_Frost_FrostBolt02") }) end,
        function() F.Add("in", { pre = "-", n = 213, rgb = C.hurt, icon = MELEE }) end,
        function() out({ n = 156, rgb = C.hit, icon = MELEE }) end,
        function() out({ n = 1206, post = "!", rgb = C.crit, big = true, icon = Icon("Spell_Fire_FlameBolt") }) end,
        function() out({ n = 88, rgb = sch(32), icon = Icon("Spell_Shadow_AbominationExplosion") }) end,
        function() F.Add("in", { text = Word("DODGE"), rgb = C.dodgeIn, small = true }) end,
        function() out({ n = 64, rgb = C.pet, small = true, icon = Icon("Spell_Fire_FireBolt") }) end,
        function() F.Add("in", { pre = "-", n = 512, rgb = C.hurtCrit, big = true, icon = Icon("Spell_Fire_FlameBolt") }) end,
        function() out({ n = 497, rgb = sch(16), icon = Icon("Spell_Frost_FrostBolt02") }) end,
        function() F.Add("in", { pre = "+", n = 640, rgb = C.healIn, icon = Icon("Spell_Holy_Heal") }) end,
        function() out({ n = 91, rgb = sch(32), icon = Icon("Spell_Shadow_AbominationExplosion") }) end,
        function() out({ text = Word("RESIST"), rgb = C.missOut, small = true, icon = Icon("Spell_Frost_FrostBolt02") }) end,
        function() F.Add("note", { text = "Silk Cloth ×2  |cffaaaaaa(14)|r", rgb = { 1, 1, 1 }, icon = Icon("INV_Fabric_Silk_01") }) end,
        function() F.Add("note", { text = "+" .. F.Coins(12345), rgb = C.money, icon = F.CoinIcon(12345) }) end,
        function() F.Add("note", { text = "+340 XP  |cffaaaaaa(2 450 to go)|r", rgb = C.xp, icon = Icon("Spell_Holy_SurgeOfLight") }) end,
        function() F.Add("note", { text = "+25 Stormwind  |cffaaaaaa(Honored 38%)|r", rgb = C.rep, icon = Icon("Achievement_Reputation_01") }) end,
        function() F.Add("note", { text = "4 120 damage  ·  156 DPS  ·  0:26", rgb = C.sum, icon = Icon("Ability_DualWield") }) end,
    }
    for i, fn in ipairs(steps) do C_Timer.After((i - 1) * 0.35, function() ns.Safe("combat text", fn) end) end
    if where == "target" then
        ns.Print("Here's a combat text test. Your hits show over " .. ((P and P ~= F.dummy) and "your target." or "a stand-in. Target a mob to see them on it.")
            .. " Hits on you show on the left and what you get on top.")
    elseif where == "game" then
        ns.Print("Here's a combat text test. Your hits are the game's own numbers over the mob, with WatchX's icon by each"
            .. (P and (P ~= F.dummy and " on your target." or ". The icons show on a stand-in, so target a mob and hit it to see the game's numbers too.") or ".")
            .. " Hits on you show on the left and what you get on top.")
    else
        ns.Print("Here's a combat text test. Hits on you show on the left, your hits on the right and what you get on top. In Unlock bars, drag each part to move it and use the mouse wheel to size it.")
    end
end
function F.Command(rest)
    rest = (rest or ""):lower()
    if rest == "on" or rest == "off" then
        F.Set(rest == "on")
        ns.Print(On() and "Combat text is |cff40ff40on|r and replaces the game's own." or "Combat text is off, and the game's own is back.")
    elseif rest == "why" then
        F.why = 12
        ns.Print("The next 12 hits on your target or other mobs (or ticks while you eat or drink) are listed here, each with why it shows or not."
            .. (On() and "" or " |cffff8040Combat text is off, so type /wx flow on first.|r"))
        C_Timer.After(30, function()
            if F.why == 12 then F.why = nil; ns.Print("The game reported no hit on your target in 30 s, so the list stopped.") end
        end)
    elseif rest == "test" or rest == "" then
        if rest == "" and not On() then F.Set(true); ns.Print("Combat text is |cff40ff40on|r. Type /wx flow off to turn it off.") end
        F.Demo()
    else
        ns.Print("Type /wx flow to turn combat text on and play a test, or /wx flow test, on or off.")
        ns.Print("Type /wx flow why to list the next hits and why each shows or not.")
    end
end

-- ---------------------------------------------------------------- its page in the settings
function ns.BuildFlowSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXFlowOptions", UIParent)
    page:Hide()
    local L, y, refresh = 20, -50, {}
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Combat text")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("What hits you, what you hit and what you get, rising on screen with icons")
    local function check(lab, hint, key, after)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, lab, hint)
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            if after then after() end
            F.Refresh()
        end)
        refresh[#refresh + 1] = function() cb:SetChecked(Opt(key) ~= false) end
        y = y - rowH
    end
    local function heading(text)
        y = y - 8
        local h = ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    -- a button: its name and what it does on the left, the button on the right
    local function action(lab, hint, text, onClick)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, lab, hint, 90)
        local b = K.Button(page, text, 90, 26, onClick)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
        return b
    end
    heading("SHOW")
    check("Combat text", "Replaces the game's combat text, which comes back when you turn this off. Move each part with Unlock bars", "flowOn",
        function() if Opt("flowOn") then F.Money(); F.XP() end end)
    -- the test, up here: what you chose below, as it'll look
    page.test = action("Test", "Plays hits, a crit, a DoT, pet hits, hits on you and loot. Turns combat text on if it's off", "Test", function()
        if not On() then F.Set(true) end
        F.Demo()
    end)
    heading("WHERE YOUR HITS SHOW")
    do   -- one of three, kept as you chose it (what it does under it: up to three lines, as it changes with the choice)
        local right, name = ns.CtrlRow(page, L - 4, y + 2, "Your hits on a mob", " ", 180)
        local b = K.Button(page, "", 180, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, y - 14)   -- (level with the middle of the name and its lines)
        F.WHERE = {
            { "target", "Over your target", "WatchX's numbers rise from it, with icons" },
            { "game", "The game's numbers", "The game's own numbers, with WatchX's icons" },
            { "lane", "In your own place", "A lane you can move with Unlock bars" },
        }
        ns.PickButton(b, "Your hits on a mob", F.WHERE, F.Where, F.SetWhere, function() for _, f in ipairs(refresh) do f() end end)
        page.where = b
        local h = name.hint
        if h.SetMaxLines then h:SetMaxLines(3) end
        refresh[#refresh + 1] = function()
            b.Paint()
            local m = F.Where()
            h:SetText(m == "target" and "WatchX's own numbers rise from the mob's nameplate, newest at the bottom, with an icon by each and big crits. With nameplates off (V) they use the right lane"
                or m == "game" and "The game's own numbers over the mob, landing with the bolt, with the spell's icon beside each. WatchX turns them on for you on every PC"
                or "The right lane, which you can drag anywhere with Unlock bars and size with the mouse wheel")
        end
        y = y - 68
    end
    heading("TO YOU  |cff999999(the left lane)|r")
    check("Hits and heals on you", "Hits in red with the school's icon, heals in green, crits big", "flowIn")
    check("Mana, rage and energy", "Power you gain, in its own colour. Needs Hits and heals on you", "flowPower")
    check("Dodged, parried, missed", "In blue, with blocks, resists and absorbs too. Needs Hits and heals on you", "flowMiss")
    check("Buffs and debuffs", "Your buffs and debuffs coming (+) and going (-), with their icons", "flowAuras")
    heading("FROM YOU")
    check("Your hits and heals", "On your target. Spells in their school's colour with icons, heals green, crits big and gold, misses grey", "flowOut")
    check("As your spells land", "A Frostbolt's number shows when it hits, not when you cast it, timed by your target's distance", "flowLand")
    check("Your pet's hits", "A little smaller, with your pet's face or its spell's icon. On your target and on another mob it fights", "flowPet")
    check("Your hits on other mobs too", "Area spells and cleaves like Arcane Explosion, Blizzard and Whirlwind, on every mob they hit", "flowAoe")
    check("Others' hits too", "Everyone's hits on your target. When off and others are hitting it, only hits WatchX can tie to you show (/wx flow why)", "flowGroupAll")
    heading("WHAT YOU GET  |cff999999(the top lane)|r")
    check("Top lane", "The lane for everything below. Turn it off to hide them all", "flowNote")
    check("Loot", "With the item's icon and quality colour, and how many you now have", "flowLoot")
    check("Money", "Money in (gold) and out (red), from loot, quests, sales and repairs", "flowMoney")
    check("Experience", "+340 XP and how much to the next level. A new level shows big", "flowXP")
    check("Reputation", "+25 Stormwind and where you stand, like Honored 38%", "flowRep")
    check("Honor", "The honor you get and for which kill", "flowHonor")
    check("Skill ups", "Like Cooking 75, with its icon", "flowSkill")
    check("After a fight: damage and DPS", "Your damage, your DPS and how long the fight took", "flowSummary")
    heading("LOOK")
    check("Icons", "An icon beside each line, and beside the game's numbers when you use those", "flowIcons")
    local function stepper(lab, hint, key, def, step, lo, hi, fmt, getf, setf)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, lab, hint, 108)
        local function get() if getf then return getf() end return tonumber(db()[key]) or def end
        local st = ns.Stepper(page, function(d)
            local v = math.floor(math.max(lo, math.min(hi, get() + d * step)) * 100 + 0.5) / 100
            if setf then setf(v) else db()[key] = v end
            for _, fn in ipairs(refresh) do fn() end
            F.Sample()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() st.val:SetText(fmt and fmt(get()) or tostring(get())) end
        y = y - rowH
    end
    do   -- Font: like the bars, or its own – the list under it, each written in itself
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Font", "Like the bars to start with", 230)
        local b = K.Button(page, "", 230, 26, function(self)
            ns.ToggleFontMenu(self, { get = function() return F.FontKey() or "bars" end, set = F.SetFont,
                follow = "Like the bars", sample = "-1 206!" })
        end)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() ns.DropText(b, F.FontName()) end
        page.font = b
        y = y - rowH
    end
    stepper("Text size", "10 to 40, for all three parts", "flowSize", 18, 2, 10, 40)
    local function pct(v) return math.floor(v * 100 + 0.5) .. "%" end
    for _, s in ipairs({ { "in", "Size: to you", "Hits and heals on you, 50% to 200%" },
        { "out", "Size: from you", "Your hits wherever they show, 50% to 200%" },
        { "note", "Size: what you get", "The top lane, 50% to 200%" } }) do
        stepper(s[2], s[3], nil, 1, 0.1, 0.5, 2, pct, function() return F.LaneScale(s[1]) end, function(v) F.SetLaneScale(s[1], v) end)
    end
    stepper("Crits: from you", "How much bigger your crits pop, default 175%", "flowCrit", 1.75, 0.15, 1.2, 2.6, pct)
    stepper("Crits: to you", "Set to 100% for no pop. Default matches yours", nil, 1.75, 0.15, 1, 2.6, pct,
        function() return F.CRIT("in") end, function(v) db().flowCritIn = v end)
    stepper("Icon beside the number", "How far left of the game's number its icon sits", nil, 40, 5, 0, 120,
        function(v) return v .. " px" end, F.IconSide, function(v) db().flowIconSide = v end)
    local key = page:CreateFontString(nil, "OVERLAY")
    key:SetFontObject(ns.FontObj("GameFontHighlight"))   -- (Inter now: their heights right as they're measured)
    key.wxFont = true
    key:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 6)
    key:SetWidth(592)
    key:SetJustifyH("LEFT")
    key:SetSpacing(4)
    key:SetText("|cffff4040-213 a hit on you|r   |cffff1414-480 a crit|r   |cff4dff66+640 a heal on you|r   |cff8cccffDodge|r\n"
        .. "|cffffffff482 your hit|r   |cffffd126 1 206! your crit|r   |cffff8019fire|r |cff73ccfffrost|r |cffb873ffshadow|r |cff66ff59nature|r   |cff99ff8c+410 your heal|r   |cff9e9e9eResist|r\n"
        .. "|cffb88cffXP|r   |cff66adffreputation|r   |cffff8c33honor|r   |cffffd94dmoney|r   |cff66d9ffskill|r   loot in its quality's colour")
    y = y - 6 - math.max(56, ns.TextH(key) or 0) - 14
    local note = page:CreateFontString(nil, "OVERLAY")
    note:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    note.wxFont = true
    note:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
    note:SetWidth(592)
    note:SetJustifyH("LEFT")
    note:SetText("WoW Forever gives addons no combat log. What you see comes from what the game reports about you and your target, "
        .. "plus the chat's loot, reputation, honor and skill lines. In a fight the game may hide the numbers from addons, but they still show.")
    y = y - math.max(44, ns.TextH(note) or 0) - 10
    -- the fight's other words on screen – their own switches, with combat text on or off (once on the PvP pages)
    heading("IN A FIGHT  |cff999999(on screen, with combat text on or off)|r")
    local function own(lab, hint, key, def, after)   -- (a switch with its own normal: on, or off)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, lab, hint)
        cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; if after then after() end end)
        refresh[#refresh + 1] = function() local v = db()[key] if v == nil then v = def end cb:SetChecked(v == true) end
        y = y - rowH
    end
    local function sound(kind, lab, hint)
        local b, rowH = ns.SoundRow(page, L + 4, 220, y, kind, lab, hint)
        refresh[#refresh + 1] = b.Paint
        y = y - (rowH or 27)
    end
    own("+Combat / -Combat", "A red +Combat when a fight starts and a green -Combat when it ends, in place of the game's own", "combatText", false,
        function() if ns.GameCombatState then ns.GameCombatState(true) end end)
    sound("combatStart", "Sound: +Combat")
    sound("combatEnd", "Sound: -Combat")
    own("Killing blow", "A big KILLING BLOW when you land one on an enemy player (/wx kb to test)", "kbSplash", true)
    sound("kb", "Sound: killing blow")
    own("Dispels", "A line when you dispel something or an enemy dispels one of your buffs (/wx dispel to test)", "dispels", true)
    own("    Your dispels", "Yours and your pet's, with what went and off whom", "dispelMine", true)
    own("    Dispelled off you", "Which buff an enemy took off you, and who did it", "dispelOffMe", true)
    sound("dispel", "Sound: your dispel")
    sound("dispelled", "Sound: dispelled off you")
    page.fightTest = action("Test", "Shows +Combat, then -Combat. /wx kb and /wx dispel test the others", "Test", function()
        if ns.ShowCombatText then ns.ShowCombatText(true); C_Timer.After(2, function() ns.ShowCombatText(false) end) end
    end)
    y = y - 6
    page.contentH = -y + 20
    function ns.RefreshFlowPage()
        if not page:IsShown() then return end
        for _, fn in ipairs(refresh) do fn() end
    end
    page:SetScript("OnShow", ns.RefreshFlowPage)
    ns.AddTab("flow", page, true)
end

-- ---------------------------------------------------------------- the game's news
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_MONEY",
    "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "CHAT_MSG_LOOT", "CHAT_MSG_COMBAT_FACTION_CHANGE", "CHAT_MSG_COMBAT_HONOR_GAIN",
    "CHAT_MSG_SKILL", "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT" }) do
    pcall(ev.RegisterEvent, ev, e)
end
pcall(ev.RegisterEvent, ev, "ADDON_LOADED")
-- the busy ones (each hit, each tick of mana, each buff): heard only while it's on (off by default)
local BUSY = { { "UNIT_COMBAT", "player", "target" }, { "UNIT_SPELLCAST_SUCCEEDED", "player", "pet" },
    { "UNIT_SPELLCAST_CHANNEL_START", "player" }, { "UNIT_SPELLCAST_CHANNEL_STOP", "player" }, { "UNIT_TARGET", "pet" },
    { "UNIT_PET" }, { "UNIT_HEALTH", "player" }, { "UNIT_POWER_UPDATE", "player" }, { "NAME_PLATE_UNIT_ADDED" },
    { "UNIT_AURA", "player", "target" }, { "PLAYER_TARGET_CHANGED" }, { "NAME_PLATE_UNIT_REMOVED" } }
function F.HearBusy()
    local on = On()
    if on == F.busyOn then return end
    F.busyOn = on
    for _, b in ipairs(BUSY) do
        if not on then pcall(ev.UnregisterEvent, ev, b[1])
        else
            local ok = b[3] and pcall(ev.RegisterUnitEvent, ev, b[1], b[2], b[3]) or (not b[3] and b[2] and pcall(ev.RegisterUnitEvent, ev, b[1], b[2]))
            if not ok then pcall(ev.RegisterEvent, ev, b[1]) end
        end
    end
end
-- the enemies' casts at you (your target, the enemy nameplates) – heard only while hits on you are shown
local foeEv = CreateFrame("Frame")
foeEv:SetScript("OnEvent", function(_, _, unit, _, spellID)
    if unit == "target" or (type(unit) == "string" and unit:find("^nameplate")) then ns.Safe("combat text", F.FoeCast, unit, spellID) end
end)
function F.HearFoes()
    local on = On() and Opt("flowIn") ~= false
    if on == F.hearing then return end
    F.hearing = on
    for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_START" }) do
        if on then pcall(foeEv.RegisterEvent, foeEv, e) else pcall(foeEv.UnregisterEvent, foeEv, e) end
    end
end
ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4, a5)
    if e == "PLAYER_ENTER_COMBAT" or e == "PLAYER_LEAVE_COMBAT" then F.autoOn = e == "PLAYER_ENTER_COMBAT" return end
    if not db() then return end
    if e == "ADDON_LOADED" then
        if a1 == "Blizzard_CombatText" and On() then ns.Safe("combat text", F.Blizz) end
        return
    end
    if e == "PLAYER_ENTERING_WORLD" then
        F.money, F.xp, F.autoOn = nil, nil, false
        F.Money(); F.XP(); ns.Safe("combat text", F.Prime)
        ns.Safe("combat text", F.Refresh)
        return
    end
    if e == "PLAYER_REGEN_ENABLED" and F.blizzLater then ns.Safe("combat text", F.Blizz) end
    if not On() then
        if e == "PLAYER_MONEY" then F.Money() elseif e == "PLAYER_XP_UPDATE" then F.XP() end   -- (kept current for when it's on)
        return
    end
    if e == "UNIT_HEALTH" then
        if a1 == "player" and not InCombatLockdown() then ns.Safe("combat text", F.Vitals, "hp") end
    elseif e == "UNIT_POWER_UPDATE" then
        if a1 == "player" and a2 == "MANA" and not InCombatLockdown() then ns.Safe("combat text", F.Vitals, "mp") end
    elseif e == "UNIT_COMBAT" then
        if a1 == "player" or a1 == "target" then ns.Safe("combat text", F.Combat, a1, a2, a3, a4, a5) end
    elseif e == "UNIT_SPELLCAST_SUCCEEDED" then
        if a1 == "player" then ns.Safe("combat text", F.Cast, a3)
        elseif a1 == "pet" then ns.Safe("combat text", F.PetCast, a3) end
    elseif e == "UNIT_SPELLCAST_CHANNEL_START" then
        if a1 == "player" then ns.Safe("combat text", F.Channel, a3) end
    elseif e == "UNIT_SPELLCAST_CHANNEL_STOP" then
        if a1 == "player" then ns.Safe("combat text", F.Channel, a3, true) end
    elseif e == "UNIT_TARGET" then
        if a1 == "pet" then ns.Safe("combat text", F.PetWatch) end
    elseif e == "UNIT_PET" then
        if a1 == "player" then ns.Safe("combat text", F.PetWatch) end
    elseif e == "NAME_PLATE_UNIT_ADDED" then
        if not F.petUnit and F.PetAway() then ns.Safe("combat text", F.PetWatch) end
    elseif e == "UNIT_AURA" then
        if a1 == "player" and Opt("flowAuras") == true then ns.Safe("combat text", F.Auras, a2)
        elseif a1 == "target" and Opt("flowOut") ~= false then ns.Safe("combat text", F.TargetAuras, a2) end
    elseif e == "NAME_PLATE_UNIT_REMOVED" then
        ns.Safe("combat text", F.PlateGone, a1)
        if a1 == F.petUnit then F.petUnit = nil; pw:UnregisterEvent("UNIT_COMBAT"); C_Timer.After(0, function() ns.Safe("combat text", F.PetWatch) end) end
    elseif e == "PLAYER_TARGET_CHANGED" then
        if Opt("flowOut") ~= false then ns.Safe("combat text", F.ScanTarget); ns.Safe("combat text", F.PetWatch) end
    elseif e == "PLAYER_REGEN_DISABLED" then F.FightStart()
    elseif e == "PLAYER_REGEN_ENABLED" then ns.Safe("combat text", F.FightEnd); ns.Safe("combat text", F.Prime)
    elseif e == "PLAYER_MONEY" then ns.Safe("combat text", F.Money)
    elseif e == "PLAYER_XP_UPDATE" then if a1 == "player" or a1 == nil then ns.Safe("combat text", F.XP) end
    elseif e == "PLAYER_LEVEL_UP" then ns.Safe("combat text", F.Level, a1)
    elseif e == "CHAT_MSG_LOOT" then ns.Safe("combat text", F.Loot, a1)
    elseif e == "CHAT_MSG_COMBAT_FACTION_CHANGE" then ns.Safe("combat text", F.Rep, a1)
    elseif e == "CHAT_MSG_COMBAT_HONOR_GAIN" then ns.Safe("combat text", F.Honor, a1)
    elseif e == "CHAT_MSG_SKILL" then ns.Safe("combat text", F.Skill, a1)
    end
end)
