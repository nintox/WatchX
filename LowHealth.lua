-- WatchX – Low health: a quiet icon that pulses – amber under 20 %, red and quicker under 10 % (both can be set) – or
-- the words "LOW HEALTH 18%" in its place (the main settings page: Low health – As icon / As text). When the game hides
-- your health (a fight), it still works: the game runs your % through a curve that sets how visible each icon is, and
-- draws the % itself. The pulse is the game's own animation – no Lua every frame. Moves with Unlock bars.

local _, ns = ...
local K = ns.Kit
local Backdrop, ClampScale, LoadPoint, MakeLabel, Pct = K.Backdrop, K.ClampScale, K.LoadPoint, K.MakeLabel, K.Pct
local Rescale, SavePoint = K.Rescale, K.SavePoint
local db = function() return ns.db end

local fr, label, curves, curveKey, curveDanger
local Plain = ns.Plain   -- (a hidden value -> nil)
local function On() return db() and db().lowHp ~= false end
local function Style() return db() and db().lowHpStyle == "text" and "text" or "icon" end
local function Levels()
    local d = db()
    local warn = math.max(5, math.min(60, tonumber(d.lowHpWarn) or 20))
    local danger = math.max(1, math.min(warn - 1, tonumber(d.lowHpDanger) or 10))
    return warn / 100, danger / 100
end
-- the curves: % (0–1) -> how visible – the amber one between the two levels, the red one under the lower
local function Curves()
    local warn, danger = Levels()
    if curveKey == warn and curveDanger == danger then return curves end   -- (two numbers, no text made: this is asked 5 times a second)
    curveKey, curveDanger, curves = warn, danger, nil
    if not (C_CurveUtil and C_CurveUtil.CreateCurve) then return nil end
    local ok, c1, c2, c3 = pcall(function()
        local function Make(points)
            local c = C_CurveUtil.CreateCurve()
            if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then c:SetType(Enum.LuaCurveType.Step) end
            for _, p in ipairs(points) do c:AddPoint(p[1], p[2]) end
            return c
        end
        return Make({ { 0, 0 }, { 0.0001, 0 }, { danger + 0.0001, 1 }, { warn + 0.0001, 0 }, { 1, 0 } }),
            Make({ { 0, 0 }, { 0.0001, 1 }, { danger + 0.0001, 0 }, { 1, 0 } }),
            Make({ { 0, 0 }, { 0.0001, 1 }, { warn + 0.0001, 0 }, { 1, 0 } })   -- (the % under it: either level)
    end)
    if ok then curves = { c1, c2, c3 } end
    return curves
end
-- your % as 0–100, worked out by the game when it hides your health (its own scale, else a straight curve)
local pctCurve
local function PctCurve()
    if CurveConstants and CurveConstants.ScaleTo100 then return CurveConstants.ScaleTo100 end
    if pctCurve ~= nil then return pctCurve or nil end
    pctCurve = false
    if C_CurveUtil and C_CurveUtil.CreateCurve then
        local ok, c = pcall(function()
            local c = C_CurveUtil.CreateCurve()
            if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Linear then c:SetType(Enum.LuaCurveType.Linear) end
            c:AddPoint(0, 0); c:AddPoint(1, 100)
            return c
        end)
        if ok and c then pctCurve = c end
    end
    return pctCurve or nil
end
local function Title() return "|cffffd100Low health|r · drag to move · wheel: size (" .. Pct(fr:GetScale()) .. ")" end
local function Layer(r, g, b, speed, grow)
    local f = CreateFrame("Frame", nil, fr)
    f:SetAllPoints()
    -- f's alpha says if this level shows; the pulse plays on the inside (body), so the two don't fight
    local body = CreateFrame("Frame", nil, f)
    body:SetAllPoints()
    -- a wide soft halo behind, a tighter glow on the icon, a thick coloured edge
    f.halo = body:CreateTexture(nil, "BACKGROUND", nil, -1)
    ns.GlowSoft(f.halo)
    f.halo:SetVertexColor(r, g, b, 0.55)
    f.halo:SetPoint("CENTER")
    f.halo:SetSize(150, 150)
    f.glow = body:CreateTexture(nil, "BACKGROUND")
    f.glow:SetPoint("CENTER")
    ns.GlowStill(f.glow, 56, 56, r, g, b, 1)   -- (round its edge: the icon and 4 each side)
    f.icon = body:CreateTexture(nil, "ARTWORK")
    f.icon:SetTexture("Interface\\Icons\\Spell_Holy_SealOfSacrifice")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon:SetAllPoints()
    f.icon:SetVertexColor(1, 0.55 + g * 0.4, 0.5 + b * 0.3)
    f.edge = CreateFrame("Frame", nil, body)
    f.edge:SetPoint("TOPLEFT", -4, 4); f.edge:SetPoint("BOTTOMRIGHT", 4, -4)
    if Backdrop(f.edge, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 }) then
        f.edge:SetBackdropBorderColor(r, g, b, 1)
    end
    -- or the words in its place: "LOW HEALTH 18%", big, with a thick outline (clear on anything), in its colour
    f.text = body:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    f.text:SetPoint("CENTER")
    local tf, ts = f.text:GetFont()
    if tf then f.text:SetFont(tf, math.max(24, ts or 24), "THICKOUTLINE") end
    f.text:SetTextColor(1, grow and 0.25 or 0.75, 0.2)
    if f.text.SetWordWrap then f.text:SetWordWrap(false) end
    f.text:Hide()
    -- the pulse: fades a little and breathes (grows) – the game's own animation
    local ag = body:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(grow and 0.45 or 0.6)
    a:SetDuration(speed)
    a:SetSmoothing("IN_OUT")
    local sc = ag:CreateAnimation("Scale")   -- (a soft breath: a little bigger, slowly – no jump)
    if sc.SetScaleFrom then sc:SetScaleFrom(1, 1); sc:SetScaleTo(grow and 1.1 or 1.06, grow and 1.1 or 1.06)
    elseif sc.SetScale then sc:SetScale(grow and 1.1 or 1.06, grow and 1.1 or 1.06) end
    if sc.SetOrigin then sc:SetOrigin("CENTER", 0, 0) end
    sc:SetDuration(speed)
    sc:SetSmoothing("IN_OUT")
    f.pulse = ag
    return f
end
local function Build()
    fr = CreateFrame("Frame", "WatchXLowHP", UIParent)
    fr:SetSize(48, 48)
    fr:SetFrameStrata("HIGH")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(ClampScale(db().lowHpScale))
    LoadPoint(fr, "lowHpPoint", { "CENTER", "CENTER", -150, -60 })
    fr.warn = Layer(1, 0.6, 0.1, 1.3)
    fr.danger = Layer(1, 0.12, 0.1, 0.7, true)
    fr.pct = fr:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    fr.pct:SetPoint("TOP", fr, "BOTTOM", 0, -8)
    local font, size = fr.pct:GetFont()
    if font then fr.pct:SetFont(font, math.max(18, size or 18), "THICKOUTLINE") end
    fr:RegisterForDrag("LeftButton")
    ns.MoveHover(fr)
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        SavePoint(self, "lowHpPoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, "lowHpScale", delta)
        SavePoint(self, "lowHpPoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)
    fr:Hide()
end
-- the icon (and the % under it), or the words alone; the frame as big as what shows (to drag it, to line it up)
local function Look()
    local style = Style()
    if fr.style == style then return end
    fr.style = style
    local text = style == "text"
    for _, l in ipairs({ fr.warn, fr.danger }) do
        l.halo:SetShown(not text); l.glow:SetShown(not text); l.icon:SetShown(not text); l.edge:SetShown(not text)
        l.text:SetShown(text)
    end
    fr.pct:SetShown(not text)
    fr:SetSize(text and 230 or 48, text and 36 or 48)
end
-- your % (a number): under the icon and in both levels' words
local function Words(p)
    fr.pct:SetText(p .. "%")
    fr.warn.text:SetText("LOW HEALTH " .. p .. "%")
    fr.danger.text:SetText("LOW HEALTH " .. p .. "%")
end
local function Pulse(layer, on)
    if on and not layer.pulse:IsPlaying() then layer.pulse:Play()
    elseif not on and layer.pulse:IsPlaying() then layer.pulse:Stop() end
end
-- show a level: "warn", "danger", or nil (hidden); pct is what to write under it (a number or the game's own)
local function Show(level)
    if not fr then Build() end
    Look()
    if not level then
        if not fr:IsShown() then return end   -- (already away: each change of your health, nothing more asked)
        Pulse(fr.warn, false); Pulse(fr.danger, false)
        fr:Hide()
        return
    end
    fr.warn:SetAlpha(level == "warn" and 1 or 0)
    fr.danger:SetAlpha(level == "danger" and 1 or 0)
    Pulse(fr.warn, level == "warn"); Pulse(fr.danger, level == "danger")
    fr:Show()
end
local demo
-- (in a fight, 5 times a second: made once, not anew each time)
local function Said(l, scale)   -- (the words: the game writes the % in them too)
    if not (scale and pcall(l.text.SetFormattedText, l.text, "LOW HEALTH %.0f%%", UnitHealthPercent("player", false, scale))) then
        l.text:SetText("LOW HEALTH")
    end
end
function ns.LowHPHidden(c)
    local a1 = UnitHealthPercent("player", false, c[1])
    local a2 = UnitHealthPercent("player", false, c[2])
    fr.warn:SetAlpha(a1)
    fr.danger:SetAlpha(a2)
    fr.pct:SetAlpha(1)
    local scale = PctCurve()
    if not (scale and pcall(fr.pct.SetFormattedText, fr.pct, "%.0f%%", UnitHealthPercent("player", false, scale))) then fr.pct:SetText("") end
    Said(fr.warn, scale); Said(fr.danger, scale)
    fr.pct:SetTextColor(1, 0.5, 0.2)
end
function ns.LowHPPctAlpha(c) fr.pct:SetAlpha(UnitHealthPercent("player", false, c[3])) end
local function Update()
    if ns.IsMoving() or demo then return end
    if not On() then if fr then Show(nil) end return end
    local dead = Plain(UnitIsDeadOrGhost("player"))
    if dead == true then if fr then Show(nil) end return end
    local cur, max = Plain(UnitHealth("player")), Plain(UnitHealthMax("player"))
    local warn, danger = Levels()
    if type(cur) == "number" and type(max) == "number" and max > 0 then
        local p = cur / max
        local level = (p <= danger and "danger") or (p <= warn and "warn") or nil
        Show(level)
        if level and fr then
            Words(math.floor(p * 100 + 0.5))
            fr.pct:SetAlpha(1)
            fr.pct:SetTextColor(1, level == "danger" and 0.25 or 0.75, 0.2)
        end
        return
    end
    -- hidden (a fight): the game sets how visible each icon is from your %, and writes the %
    local c = UnitHealthPercent and Curves()
    if not c then if fr then Show(nil) end return end
    if not fr then Build() end
    Look()
    local ok = pcall(ns.LowHPHidden, c)
    if not ok then Show(nil) return end
    -- the % under it must only show with an icon: it fades with the stronger of the two
    pcall(ns.LowHPPctAlpha, c)
    Pulse(fr.warn, true); Pulse(fr.danger, true)
    fr:Show()
end
ns.UpdateLowHP = Update
ns.LowHPLevels, ns.LowHPCurves = Levels, Curves   -- (the health & power bar's glow: the same levels)
-- As icon / As text (the main settings page, the setup guide, unlocked: right-click it)
function ns.LowHPStyle(style)
    db().lowHpStyle = style == "text" and "text" or nil
    if fr then
        Look()
        if ns.IsMoving() then Show("danger"); Words(9) else Update() end
    end
end
local function BarToo(level)   -- (/wx hp: the health & power bar's glow shows the test too)
    ns.lowHpDemo = level
    if ns.RefreshResources then ns.Safe("health & power", ns.RefreshResources) end
end
function ns.LowHPMove(on)
    if on then
        if not On() then return end
        if not fr then Build() end
        Show("danger")
        Words(9); fr.pct:SetAlpha(1); fr.pct:SetTextColor(1, 0.25, 0.2)
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or MakeLabel("WatchXLowHPLabel")
        label:Set(fr, Title())
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        Show(nil)
        Update()
    end
end
-- /wx hp: 4 s amber, then 4 s red
function ns.LowHPDemo()
    if ns.IsMoving() then ns.Print("Lock the bars first. While they're unlocked, the low health icon shows as an example to place.") return end
    if not fr then Build() end
    ns.Print("Low health runs a test, 4 s amber and then 4 s red." .. (On() and "" or " |cffff6060It's switched off. Turn on Low health in Settings > WatchX.|r"))
    demo = true
    local warn, danger = Levels()
    Show("warn"); Words(math.floor(warn * 100 - 2)); fr.pct:SetAlpha(1); fr.pct:SetTextColor(1, 0.75, 0.2)
    BarToo("warn")
    C_Timer.After(4, function()
        if not demo then return end
        Show("danger"); Words(math.max(1, math.floor(danger * 100 - 2))); fr.pct:SetTextColor(1, 0.25, 0.2)
        BarToo("danger")
        C_Timer.After(4, function() demo = nil; Show(nil); BarToo(nil); ns.Safe("low health", Update) end)
    end)
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
    pcall(ev.RegisterEvent, ev, e)
end
if ev.RegisterUnitEvent then
    pcall(ev.RegisterUnitEvent, ev, "UNIT_HEALTH", "player"); pcall(ev.RegisterUnitEvent, ev, "UNIT_MAXHEALTH", "player")
else
    pcall(ev.RegisterEvent, ev, "UNIT_HEALTH"); pcall(ev.RegisterEvent, ev, "UNIT_MAXHEALTH")
end
-- in a fight: looked at 5 times a second too (the game's word of your health doesn't always come then – seen in
-- game: the % stood still); a timer, nothing every frame
local ticker
local function Tick(on)
    if on and not ticker and C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(0.2, function() ns.Safe("low health", Update) end)
    elseif not on and ticker then
        ticker:Cancel(); ticker = nil
    end
end
local function IsMe(unit) return unit == "player" end   -- (asked in a pcall: the unit may be hidden)
ev:SetScript("OnEvent", function(_, e, unit)
    if e == "UNIT_HEALTH" or e == "UNIT_MAXHEALTH" then
        local ok, me = pcall(IsMe, unit)
        if ok and not me then return end
    end
    if e == "PLAYER_REGEN_DISABLED" then Tick(On()) elseif e == "PLAYER_REGEN_ENABLED" then Tick(false) end
    ns.Safe("low health", Update)
end)
