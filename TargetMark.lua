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
    gap = { "tmGap", 8, 0, 120, 2 },            -- px from the frame's ends to the arrows (farther clears the icons there)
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
-- the bar and the level box beside it as one (Forever's plate keeps the level, "60", in a box of its own to the
-- right of the bar, a little taller than it): how far past the bar each side of the two together goes – right, top,
-- bottom (0s: no box shown, or its place not known)
local function Num(v) v = R(v) return type(v) == "number" and v or nil end
-- the level box on the plate, if it shows: Forever's PlayerLevelDiffFrame (other names tried too)
TM.LEVEL_KEYS = { "PlayerLevelDiffFrame", "LevelFrame", "levelFrame" }
function TM.LevelBox(plate)
    local uf = T(plate and plate.UnitFrame)
    if not uf then return nil end
    for _, k in ipairs(TM.LEVEL_KEYS) do
        local lv = T(rawget(uf, k)) or T(uf[k])
        if lv and lv.IsShown and not lv.wxLvHidden then   -- (one WatchX hid at 60: not there to frame)
            local ok, on = pcall(lv.IsShown, lv)
            if ok and R(on) == true then return lv, k end
        end
    end
    return nil
end
-- how far in from its edges the frame's line lies (0: just outside the game's dark edge round the bar)
TM.IN = 0
-- the game's dark edge round the bar (Forever: bgTexture, 4 px out from the bar each side) – the frame round it
function TM.EdgeOf(bar)
    local bg = T(bar and bar.bgTexture)
    if bg and bg.IsShown then
        local ok, on = pcall(bg.IsShown, bg)
        if ok and R(on) == true then return bg end
    end
    return bar
end
-- the game's own line round your target's bar (selectedBorder: drawn to fit the bar, its round ends too) – the frame
-- itself, in your colour, when the plate has one (WatchX's square lines only on a plate without it)
local gameBorder = setmetatable({}, { __mode = "k" })   -- the game's line in your colour -> true
local function Tint(sb)
    local c = TM.Color()
    local gold = math.abs(c[1] - TM.GOLD[1]) < 0.01 and math.abs(c[2] - TM.GOLD[2]) < 0.01 and math.abs(c[3] - TM.GOLD[3]) < 0.01
    sb.wxBusy = true
    pcall(sb.SetDesaturated, sb, not gold)   -- (gold: the game's own yellow as it is; another colour: true to it)
    if gold then pcall(sb.SetVertexColor, sb, 1, 1, 1, 1) else pcall(sb.SetVertexColor, sb, c[1], c[2], c[3], 1) end
    pcall(sb.SetAlpha, sb, 1)
    sb.wxBusy = nil
end
local function GameBorder(bar, use)
    local sb = T(bar and bar.selectedBorder)
    if not (sb and sb.SetAlpha) then return false end
    if use then
        gameBorder[sb] = true
        if hooksecurefunc and not sb.wxHooked then   -- (the game colouring or fading it again: yours again)
            sb.wxHooked = true
            local function again(self) if gameBorder[self] and not self.wxBusy then Tint(self) end end
            pcall(hooksecurefunc, sb, "SetVertexColor", again)
            pcall(hooksecurefunc, sb, "SetAlpha", again)
        end
        Tint(sb)
        pcall(sb.Show, sb)
        return true
    elseif gameBorder[sb] then
        gameBorder[sb] = nil
        sb.wxBusy = true
        pcall(sb.SetDesaturated, sb, false); pcall(sb.SetVertexColor, sb, 1, 1, 1, 1); pcall(sb.SetAlpha, sb, 1)
        sb.wxBusy = nil
    end
    return false
end
TM.gameBorder = gameBorder
function TM.Reach(plate, bar)
    local lv = TM.LevelBox(plate)
    if not lv then return 0, 0, 0 end
    local ok1, bl, bb, bw, bh = pcall(bar.GetRect, bar)
    local ok2, ll, lb, lw, lh = pcall(lv.GetRect, lv)
    bl, bb, bw, bh, ll, lb, lw, lh = Num(bl), Num(bb), Num(bw), Num(bh), Num(ll), Num(lb), Num(lw), Num(lh)
    if not (ok1 and ok2 and bl and bb and bw and bh and ll and lb and lw and lh) or bw <= 0 then return 0, 0, 0 end
    local sb = Num(bar:GetEffectiveScale()) or 1
    local sl = Num(lv:GetEffectiveScale()) or sb
    local k = sl / sb   -- (the box's sizes in the bar's own)
    ll, lb, lw, lh = ll * k, lb * k, lw * k, lh * k
    local right = (ll + lw) - (bl + bw)
    if right <= 0 or right > bw then return 0, 0, 0 end   -- (not beside it, to its right, near: not one with it)
    return right, math.max(0, (lb + lh) - (bb + bh)), math.max(0, bb - lb)
end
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
    local inn = TM.IN   -- (on the game's dark edge round the bar: close round it, not a gap away)
    for i = 1, 4 do
        Line(front.black[i], i, -inn, th + 2 - inn)
        Line(front.edge[i], i, 1 - inn, th + 1 - inn)
        front.edge[i]:SetVertexColor(r, g, b, 1)
        front.black[i]:SetShown(frame and not TM.usingGame)   -- (the game's line in your colour: not ours too)
        front.edge[i]:SetShown(frame and not TM.usingGame)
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
    front.mark:SetPoint("BOTTOM", back, "TOP", 0, TM.Num("markY"))   -- (the bar's own middle: the name's, not the level box's)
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
        local rx, top, bot = TM.Reach(plate, bar)   -- (the level box with it: the frame round both)
        local lv = TM.LevelBox(plate)
        local edge = TM.EdgeOf(bar)
        front:ClearAllPoints()
        if rx > 0 or not lv then
            front:SetPoint("TOPLEFT", edge, "TOPLEFT", 0, top)
            front:SetPoint("BOTTOMRIGHT", edge, "BOTTOMRIGHT", rx, -bot)
        else   -- (its place hidden from addons: hung on its corner instead – the game puts it there, as tall as the bar)
            front:SetPoint("TOPLEFT", edge, "TOPLEFT", 0, 0)
            front:SetPoint("BOTTOMRIGHT", lv, "BOTTOMRIGHT", 0, 0)
        end
        for b in pairs(gameBorder) do if b ~= T(bar.selectedBorder) then local p = b:GetParent(); GameBorder(p, false) end end
        TM.usingGame = GameBorder(bar, TM.On("tmFrame"))
        TM.bar = bar
        TM.how = (rx > 0 and "measured") or (lv and "hung on its corner") or "the bar alone"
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
    if not (bar and Drawn() and TM.On("tmFrame")) then   -- (no frame of ours: the game's own line back)
        for b in pairs(gameBorder) do local p = b:GetParent(); GameBorder(p, false) end
    end
    FadeAll(plate)
end
-- /wx mark check: what the frame was put round on your target's plate, and what the game lets WatchX read of it
function TM.Why()
    local say = ns.Print or print
    local plate = PlateOf("target")
    if not plate then say("Target mark: no nameplate for your target (target an enemy with its nameplate showing).") return end
    local bar = BarOf(plate)
    local function Rect(f)
        if not f then return "none" end
        local ok, l, b, w, h = pcall(f.GetRect, f)
        if not ok then return "hidden (error)" end
        l, b, w, h = R(l), R(b), R(w), R(h)
        if not (l and b and w and h) then return "hidden from addons" end
        return ("%d,%d %dx%d"):format(l, b, w, h)
    end
    local lv, key = TM.LevelBox(plate)
    local keys = {}
    local uf = T(plate.UnitFrame)
    for k, v in pairs(uf or {}) do
        if type(k) == "string" and type(v) == "table" and k:lower():find("level") then keys[#keys + 1] = k end
    end
    say(("Target mark: the bar %s; the level box %s%s; the frame %s."):format(Rect(bar),
        lv and (key .. " " .. Rect(lv)) or "not found", #keys > 0 and (" (on the plate: " .. table.concat(keys, ", ") .. ")") or "",
        TM.how or "not drawn yet"))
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

-- ---------------------------------------------------------------- no level box at the top level (Settings > Target mark)
-- Every player's 60 at the end: the game's level box ("60") beside their health bar says nothing then, so it's made
-- see-through (as BetterBlizzPlates does; it stays the game's, nothing moves) – a lower one, "??", and mobs still show.
-- The game setting it back: made see-through again (a hook on the box's own alpha).
function TM.HideMaxOn() return db() ~= nil and db().plateHideMax ~= false end
local function MaxLevel()
    local m = GetMaxPlayerLevel and R(GetMaxPlayerLevel())
    return type(m) == "number" and m > 0 and m or 60
end
local hooked = setmetatable({}, { __mode = "k" })
function TM.LevelHide(unit)
    if type(unit) ~= "string" or not unit:find("^nameplate%d+$") then return end
    local plate = PlateOf(unit)
    local uf = T(plate and plate.UnitFrame)
    if not uf then return end
    local lv
    for _, k in ipairs(TM.LEVEL_KEYS) do lv = lv or T(rawget(uf, k)) or T(uf[k]) end
    if not (lv and lv.SetAlpha) then return end
    local lvl = R(UnitLevel(unit))
    local player = UnitIsPlayer and R(UnitIsPlayer(unit)) == true   -- (players only: a mob's level still says something)
    local hide = TM.HideMaxOn() and player and type(lvl) == "number" and lvl >= MaxLevel() or false
    if hide == (lv.wxLvHidden or false) then
        if hide and lv.GetAlpha and R(lv:GetAlpha()) ~= 0 then pcall(lv.SetAlpha, lv, 0) end
        return
    end
    lv.wxLvHidden = hide or nil
    if hide and not hooked[lv] and hooksecurefunc then
        hooked[lv] = true
        pcall(hooksecurefunc, lv, "SetAlpha", function(self, a)
            if self.wxLvHidden and a ~= 0 and not self.wxLvBusy then
                self.wxLvBusy = true; pcall(self.SetAlpha, self, 0); self.wxLvBusy = nil
            end
        end)
    end
    pcall(lv.SetAlpha, lv, hide and 0 or 1)
end
-- every plate shown, again (the switch flipped)
function TM.LevelHideAll()
    local ok, all = false, nil
    if C_NamePlate and C_NamePlate.GetNamePlates then ok, all = pcall(C_NamePlate.GetNamePlates) end
    for _, plate in ipairs(ok and type(all) == "table" and all or {}) do
        local u = type(plate) == "table" and (rawget(plate, "namePlateUnitToken") or (plate.UnitFrame and plate.UnitFrame.unit))
        if type(u) == "string" then TM.LevelHide(u) end
    end
    ns.Safe("target mark", TM.Update)
end
function TM.SetHideMax(v)
    if db() then if v == false then db().plateHideMax = false else db().plateHideMax = nil end end
    ns.Safe("level at 60", TM.LevelHideAll)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD",
    "PLAYER_REGEN_ENABLED", "UNIT_FACTION", "UNIT_LEVEL" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, unit)
    if event == "NAME_PLATE_UNIT_ADDED" or event == "UNIT_LEVEL" then ns.Safe("level at 60", TM.LevelHide, unit) end
    if event == "UNIT_LEVEL" then return end
    if event == "UNIT_FACTION" and unit ~= "target" then return end
    if event == "PLAYER_REGEN_ENABLED" then
        if TM.scaleLater then ns.Safe("target mark", TM.Scale) end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then ns.Safe("target mark", TM.Scale) end
    -- a plate came or went with no target to mark, nothing of ours showing, no plate faded and none of the game's
    -- lines tinted: TM.Update would find nothing to do (it asks the game for every plate to learn that)
    if (event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED") and not Wanted()
            and not (built and (front:IsShown() or back:IsShown())) and next(faded) == nil and next(gameBorder) == nil then
        return
    end
    ns.Safe("target mark", TM.Update)
end)
