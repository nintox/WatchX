-- WatchX – Your target, easy to see: when you tab to an enemy, its nameplate is marked so you see at once which one
-- it is. Each mark is its own choice (Settings > Target mark), and any of them go together: a frame round its health
-- bar, arrows at its sides, a glow round the bar, a mark over its name, the other plates faded, and your target's
-- plate bigger. One colour and one size for all of them; how far out the arrows sit, how high the mark, how faint the
-- others go and how big yours grows.
-- Players and mobs you can attack. Drawn on the plate the game gives your target, moved there on a new target or as
-- plates come and go (events only, nothing each frame). The bigger plate is the game's own (nameplateSelectedScale:
-- the game scales the plate and all on it), put back as it was when switched off, and never changed in a fight (then
-- as it ends). Fading sets each other plate's frames fainter, and back to full when it's your target or switched off.
local _, ns = ...
local TM = {}
ns.TargetMark = TM

local MEDIA = "Interface\\AddOns\\WatchX\\Media\\"
TM.GOLD = { 1, 0.82, 0 }
-- each mark: its setting, on from the start or not (a frame and the arrows: clear, and nothing else on the plate moves)
TM.MARKS = {
    { "tmFrame", true, "A frame round the health bar" },
    { "tmArrows", true, "Arrows at its sides" },
    { "tmGlow", false, "A glow round the health bar" },
    { "tmMark", false, "A mark over the name" },
    { "tmDim", false, "The other nameplates faded" },
    { "tmBig", false, "Your target's nameplate bigger" },
}
local START = {}
for _, m in ipairs(TM.MARKS) do START[m[1]] = m[2] end
-- the numbers you can set: { setting, normal, lowest, highest, step }
TM.NUM = {
    size = { "tmSize", 100, 50, 200, 10 },      -- % – the arrows, the mark, the frame's and glow's thickness
    gap = { "tmGap", 30, 0, 120, 2 },           -- px from the bar's ends to the arrows (farther clears the icons there)
    markY = { "tmMarkY", 30, 0, 80, 2 },        -- px from the bar's top to the mark's point
    dim = { "tmDimAlpha", 45, 15, 85, 5 },      -- % – how much of the other plates still shows
    big = { "tmBigScale", 115, 105, 150, 5 },   -- % – your target's plate
}

local function db() return ns.db end
local function R(v)   -- (a hidden value: not known)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

function TM.On(key)
    local d = db()
    if not d then return false end
    local v = d[key]
    if v == nil then return START[key] == true end
    return v == true
end
function TM.Set(key, v)
    local d = db()
    if not d then return end
    d[key] = (v and true or false)
    TM.Changed()
end
function TM.Num(name)
    local n = TM.NUM[name]
    local v = db() and tonumber(db()[n[1]]) or nil
    return math.max(n[3], math.min(n[4], v or n[2]))
end
-- one step up (+1) or down (-1); back at normal it's taken out of the saved settings
function TM.Step(name, dir)
    local n = TM.NUM[name]
    local v = math.max(n[3], math.min(n[4], TM.Num(name) + dir * n[5]))
    db()[n[1]] = (v ~= n[2]) and v or nil
    TM.Changed()
end
function TM.Color()
    local c = db() and db().tmColor
    if type(c) == "table" and tonumber(c[1]) and tonumber(c[2]) and tonumber(c[3]) then return c end
    return TM.GOLD
end
function TM.SetColor(r, g, b)
    if r == nil then db().tmColor = nil else db().tmColor = { r, g, b } end
    TM.Changed()
end
-- something to draw on the plate itself (fading and the bigger plate are the others')
local function Drawn() return TM.On("tmFrame") or TM.On("tmArrows") or TM.On("tmGlow") or TM.On("tmMark") end
TM.Drawn = Drawn

-- ---------------------------------------------------------------- the plate
local function PlateOf(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" then return nil end
    if plate.IsForbidden and plate:IsForbidden() then return nil end
    return plate
end
local function T(v) return type(v) == "table" and v or nil end
local function BarOf(plate)
    local uf = T(plate.UnitFrame)
    if not uf then return nil end
    return T(uf.healthBar) or T(uf.HealthBar) or (T(uf.HealthBarsContainer) and T(uf.HealthBarsContainer.healthBar))
end
TM.BarOf = BarOf
-- your target, if it's one to mark: you can attack it (or Test was pressed: anything targeted)
local function Wanted()
    if R(UnitExists("target")) ~= true then return false end
    if TM.demoUntil and GetTime() < TM.demoUntil then return true end
    return R(UnitCanAttack("player", "target")) == true
end

-- ---------------------------------------------------------------- what's drawn: made once, moved to each target
local front, back, built
local function Build()
    built = true
    back = CreateFrame("Frame", nil, UIParent)    -- (under the bar: the glow round it)
    front = CreateFrame("Frame", nil, UIParent)   -- (over it: the frame, the arrows, the mark)
    back:Hide(); front:Hide()
    back.glow = back:CreateTexture(nil, "BACKGROUND")
    back.glow:SetTexture(MEDIA .. "target_glow")
    back.glow:SetBlendMode("ADD")
    front.black, front.edge = {}, {}
    for i = 1, 4 do
        front.black[i] = front:CreateTexture(nil, "OVERLAY", nil, 1)
        front.black[i]:SetColorTexture(0, 0, 0, 1)
        front.edge[i] = front:CreateTexture(nil, "OVERLAY", nil, 2)
        front.edge[i]:SetTexture("Interface\\Buttons\\WHITE8X8")
    end
    front.left = front:CreateTexture(nil, "OVERLAY", nil, 3)
    front.left:SetTexture(MEDIA .. "target_arrow")
    front.right = front:CreateTexture(nil, "OVERLAY", nil, 3)
    front.right:SetTexture(MEDIA .. "target_arrow")
    front.right:SetTexCoord(1, 0, 0, 1)   -- (the same arrow, turned to point left)
    front.mark = front:CreateTexture(nil, "OVERLAY", nil, 3)
    front.mark:SetTexture(MEDIA .. "target_mark")
    if ns.DarkKeep then   -- (WatchX's own: the whole game dark never greys them)
        for _, t in ipairs({ back.glow, front.left, front.right, front.mark }) do ns.DarkKeep(t) end
        for i = 1, 4 do ns.DarkKeep(front.edge[i]); ns.DarkKeep(front.black[i]) end
    end
    TM.front, TM.back = front, back
end
-- a line of the frame round the bar: side 1 top, 2 bottom, 3 left, 4 right – from i px out to o px out
local function Line(t, side, i, o)
    t:ClearAllPoints()
    if side == 1 then
        t:SetPoint("TOPLEFT", front, "TOPLEFT", -o, o); t:SetPoint("BOTTOMRIGHT", front, "TOPRIGHT", o, i)
    elseif side == 2 then
        t:SetPoint("TOPLEFT", front, "BOTTOMLEFT", -o, -i); t:SetPoint("BOTTOMRIGHT", front, "BOTTOMRIGHT", o, -o)
    elseif side == 3 then
        t:SetPoint("TOPLEFT", front, "TOPLEFT", -o, i); t:SetPoint("BOTTOMRIGHT", front, "BOTTOMLEFT", -i, -i)
    else
        t:SetPoint("TOPLEFT", front, "TOPRIGHT", i, i); t:SetPoint("BOTTOMRIGHT", front, "BOTTOMRIGHT", o, -i)
    end
end
local function Paint(bar)
    local c, s = TM.Color(), TM.Num("size") / 100
    local r, g, b = c[1], c[2], c[3]
    -- the frame: a line in the colour with a black one each side of it (seen on a light ground and a dark one)
    local th = math.max(1, math.floor(2 * s + 0.5))
    local frame = TM.On("tmFrame")
    for i = 1, 4 do
        Line(front.black[i], i, 0, th + 2)
        Line(front.edge[i], i, 1, th + 1)
        front.edge[i]:SetVertexColor(r, g, b, 1)
        front.black[i]:SetShown(frame)
        front.edge[i]:SetShown(frame)
    end
    -- the arrows: at the bar's ends, out by the gap, pointing in
    local a, gap = 16 * s, TM.Num("gap")
    front.left:ClearAllPoints()
    front.left:SetPoint("RIGHT", front, "LEFT", -gap, 0)
    front.right:ClearAllPoints()
    front.right:SetPoint("LEFT", front, "RIGHT", gap, 0)
    for _, t in ipairs({ front.left, front.right }) do
        t:SetSize(a, a)
        t:SetVertexColor(r, g, b, 1)
        t:SetShown(TM.On("tmArrows"))
    end
    -- the mark: over the name, its point down
    front.mark:ClearAllPoints()
    front.mark:SetPoint("BOTTOM", front, "TOP", 0, TM.Num("markY"))
    front.mark:SetSize(20 * s, 15 * s)
    front.mark:SetVertexColor(r, g, b, 1)
    front.mark:SetShown(TM.On("tmMark"))
    -- the glow: round the bar, its brightest line on the bar's edge (the picture's is 18 px in of 256 × 64)
    local w, h = R(bar:GetWidth()), R(bar:GetHeight())
    w, h = tonumber(w) or 206, tonumber(h) or 12
    local ex, ey = w * 18 / 220 * s, h * 18 / 28 * s
    back.glow:ClearAllPoints()
    back.glow:SetPoint("TOPLEFT", back, "TOPLEFT", -ex, ey)
    back.glow:SetPoint("BOTTOMRIGHT", back, "BOTTOMRIGHT", ex, -ey)
    back.glow:SetVertexColor(r, g, b, 0.9)
    back.glow:SetShown(TM.On("tmGlow"))
end

-- ---------------------------------------------------------------- the other plates, fainter
local faded = setmetatable({}, { __mode = "k" })   -- plate -> faded now
local function Fade(plate, alpha)
    if not plate.GetChildren then return end
    for _, c in ipairs({ plate:GetChildren() }) do
        if c ~= front and c ~= back and not (c.IsForbidden and c:IsForbidden()) then pcall(c.SetAlpha, c, alpha) end
    end
end
local function FadeAll(target)
    local dim = target ~= nil and TM.On("tmDim")
    local alpha = TM.Num("dim") / 100
    local ok, all = false, nil
    if C_NamePlate and C_NamePlate.GetNamePlates then ok, all = pcall(C_NamePlate.GetNamePlates) end
    if ok and type(all) == "table" then
        for _, plate in ipairs(all) do
            if type(plate) == "table" and not (plate.IsForbidden and plate:IsForbidden()) then
                if dim and plate ~= target then
                    Fade(plate, alpha)
                    faded[plate] = true
                elseif faded[plate] then
                    Fade(plate, 1)
                    faded[plate] = nil
                end
            end
        end
    end
    for plate in pairs(faded) do   -- (a plate no longer shown: full again, for when it comes back)
        if not (dim and plate ~= target) then Fade(plate, 1); faded[plate] = nil end
    end
end
TM.faded = faded

-- ---------------------------------------------------------------- your target's plate bigger: the game's own scale
local CVAR = "nameplateSelectedScale"
function TM.Scale()
    local d = db()
    if not (d and GetCVar and SetCVar) then return end
    local cur = GetCVar(CVAR)
    if cur == nil then return end
    if InCombatLockdown and InCombatLockdown() then TM.scaleLater = true return end
    TM.scaleLater = nil
    if TM.On("tmBig") then
        if d.tmScaleWas == nil then d.tmScaleWas = cur end
        local want = TM.Num("big") / 100
        if math.abs((tonumber(cur) or 0) - want) > 0.001 then pcall(SetCVar, CVAR, ("%.2f"):format(want)) end
    elseif d.tmScaleWas ~= nil then
        pcall(SetCVar, CVAR, d.tmScaleWas)
        d.tmScaleWas = nil
    end
end

-- ---------------------------------------------------------------- now
function TM.Update()
    if not db() then return end
    local plate = Wanted() and PlateOf("target") or nil
    local bar = plate and BarOf(plate)
    if bar and Drawn() then
        if not built then Build() end
        if front:GetParent() ~= plate then
            front:SetParent(plate); back:SetParent(plate)
        end
        front:ClearAllPoints(); front:SetAllPoints(bar)
        back:ClearAllPoints(); back:SetAllPoints(bar)
        local lvl = tonumber(R(bar:GetFrameLevel())) or 1
        front:SetFrameLevel(lvl + 6)
        back:SetFrameLevel(math.max(0, lvl - 1))
        Paint(bar)
        front:Show(); back:Show()
        front:SetAlpha(1); back:SetAlpha(1)
    elseif built then
        front:Hide(); back:Hide()
    end
    FadeAll(plate)
end
-- a setting changed: drawn again, the game's scale set
function TM.Changed()
    ns.Safe("target mark", TM.Update)
    ns.Safe("target mark", TM.Scale)
end
-- Test: on what you have targeted (a friend too) for 8 seconds
function TM.Demo()
    if R(UnitExists("target")) ~= true then
        if ns.Print then ns.Print("Target something with a nameplate to see how your target is marked.") end
        return
    end
    TM.demoUntil = GetTime() + 8
    TM.Update()
    C_Timer.After(8.1, function()
        if TM.demoUntil and GetTime() >= TM.demoUntil then TM.demoUntil = nil; ns.Safe("target mark", TM.Update) end
    end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_ENABLED", "UNIT_FACTION" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_FACTION" and unit ~= "target" then return end
    if event == "PLAYER_REGEN_ENABLED" then
        if TM.scaleLater then ns.Safe("target mark", TM.Scale) end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then ns.Safe("target mark", TM.Scale) end
    ns.Safe("target mark", TM.Update)
end)
