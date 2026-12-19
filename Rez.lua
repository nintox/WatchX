-- WatchX – Resurrection timer: in a battleground, the seconds to the spirit healer's next wave – yours when you're
-- dead, and the enemies' too (the waves come every 30 seconds, for everyone at once), so you know when they're back.
-- A small icon with the seconds on it and a cooldown sweep, there all the time in a battleground.
-- Dead and a ghost in the spirit healer's queue, the game says the seconds (GetAreaSpiritHealerTime): that's the
-- wave, exact, and the ones after it come every 30 seconds from it. Before you've died in the game, the time the
-- battleground has run says it (the waves count from its start): a guess, its number grey until the game says it.
-- Neither told: a grey "?", there all the same (seen in game: no icon at all in Arathi Basin before a death).
-- The enemies' wave, a small red number in the corner: the game says only yours, so it's learnt from the enemy team's
-- list. One of them seen dead, then alive again within 30 seconds: their graveyard's wave came in between. Each of
-- the wave's 30 seconds gets a weight from that (the newest sightings count most: another graveyard in Arathi Basin
-- takes over), and the seconds most of them agree on are theirs. Grey till two sightings agree on 5 seconds or less.
-- None seen yet (they're ghosts, out of sight, till they're back at their graveyard: it can take a while): a grey "?"
-- in the corner, there from the start. Not your own wave: their graveyard keeps its own time (seen in game: yours
-- in the corner was wrong for theirs).
-- A light ticker only in a battleground. Moves with Unlock bars.

local _, ns = ...
local K = ns.Kit
local db = function() return ns.db end
local R = {}
ns.Rez = R
R.WAVE = 30   -- (seconds between the spirit healer's waves in a battleground)
R.SIZE = 36

local fr, label, ticker
function R.On() return db() and db().rezTimer ~= false end
function R.InBG()
    local inside, kind = IsInInstance()
    return inside and kind == "pvp"
end
function R.Alpha() if fr and ns.PanelAlpha then ns.PanelAlpha(fr, ns.BGAlpha and ns.BGAlpha() or 1) end end   -- (its edge; the icon stays)
local function Dead() return UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") and true or false end
local function Num(v) return tonumber(ns.Plain and ns.Plain(v) or v) end
-- the seconds to your wave, from the game (nil: not in its queue, or not told)
function R.Left()
    if not GetAreaSpiritHealerTime then return nil end
    local ok, t = pcall(GetAreaSpiritHealerTime)
    if not ok then return nil end
    t = Num(t)
    if not t or t <= 0 then return nil end
    return t
end
-- how long the battleground has run (seconds; nil: not told)
function R.RunTime()
    if not GetBattlefieldInstanceRunTime then return nil end
    local ok, ms = pcall(GetBattlefieldInstanceRunTime)
    ms = ok and Num(ms)
    if not ms or ms <= 0 then return nil end
    return ms / 1000
end
-- a new battleground: its waves not known yet
function R.Reset() R.waveAt, R.sure = nil, nil; R.FoeReset() end

-- the enemies' wave: foe[0..29], a weight for each second of it (GetTime() % 30), from what's been seen
R.FOE_KEEP, R.FOE_SURE, R.FOE_WIDE = 0.7, 1.5, 5   -- (older sightings count 70%; sure: two agree, within 5 seconds)
function R.FoeReset() R.foe, R.foeN = {}, 0 end
R.FoeReset()
-- an enemy last seen dead at deadAt, seen alive at aliveAt: their wave came in between
function R.FoeSaw(deadAt, aliveAt)
    deadAt, aliveAt = tonumber(deadAt), tonumber(aliveAt)
    if not (deadAt and aliveAt) or aliveAt <= deadAt or aliveAt - deadAt >= R.WAVE - 1 then return end   -- (longer: any wave)
    for s = 0, R.WAVE - 1 do R.foe[s] = (R.foe[s] or 0) * R.FOE_KEEP end
    for t = math.floor(deadAt), math.floor(aliveAt) do
        local s = t % R.WAVE
        R.foe[s] = R.foe[s] + 1
    end
    R.foeN = R.foeN + 1
end
-- the seconds to the enemies' next wave, and whether it's sure (nil: nothing seen yet)
function R.FoeNext(now)
    if R.foeN == 0 then return nil end
    local top = 0
    for s = 0, R.WAVE - 1 do top = math.max(top, R.foe[s] or 0) end
    if top <= 0 then return nil end
    local x, y, n = 0, 0, 0   -- (the middle of the seconds at the top, on the wave's circle)
    for s = 0, R.WAVE - 1 do
        if (R.foe[s] or 0) >= top - 0.01 then
            local a = (s + 0.5) / R.WAVE * 2 * math.pi
            x, y, n = x + math.cos(a), y + math.sin(a), n + 1
        end
    end
    local at = (math.atan2(y, x) / (2 * math.pi) * R.WAVE) % R.WAVE
    return (at - now) % R.WAVE, top >= R.FOE_SURE and n <= R.FOE_WIDE
end

-- the seconds to the next wave and whether the game said it (false: a guess from the time the game has run)
function R.Next(now)
    if Dead() then
        local t = R.Left()
        if t then   -- (the game's own count, in whole seconds: ours runs down smoothly between them)
            local shown = R.waveAt and (R.waveAt - now)
            if not shown or shown < 0 or math.abs(shown - t) > 1.05 then R.waveAt = now + t end
            R.sure = true
            return math.max(0, R.waveAt - now), true
        end
    end
    if R.waveAt then return (R.waveAt - now) % R.WAVE, R.sure and true or false end
    local run = R.RunTime()
    if run then return R.WAVE - run % R.WAVE, false end
    return nil
end

local function Title() return "|cffffd100Resurrection timer|r · drag to move · wheel: size (" .. K.Pct(fr:GetScale()) .. ")" end
local function Build()
    fr = CreateFrame("Frame", "WatchXRezTimer", UIParent)
    fr:SetSize(R.SIZE, R.SIZE)
    fr:SetFrameStrata("HIGH")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(K.ClampScale(db().rezScale))
    K.LoadPoint(fr, "rezPoint", { "CENTER", "CENTER", 0, 140 })
    K.Flat(fr)
    R.Alpha()   -- (the battleground bars' background)
    fr.icon = fr:CreateTexture(nil, "ARTWORK")
    fr.icon:SetPoint("TOPLEFT", fr, "TOPLEFT", 2, -2)
    fr.icon:SetPoint("BOTTOMRIGHT", fr, "BOTTOMRIGHT", -2, 2)
    fr.icon:SetTexture("Interface\\Icons\\Spell_Holy_Resurrection")
    fr.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    fr.shade = fr:CreateTexture(nil, "ARTWORK", nil, 1)   -- (a shade over it: the number reads on the bright icon)
    fr.shade:SetAllPoints(fr.icon)
    fr.shade:SetColorTexture(0, 0, 0, 0.45)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, fr, "CooldownFrameTemplate")   -- (the wave's sweep)
    if ok and cd then
        cd:SetAllPoints(fr.icon)
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end   -- (our own number)
        fr.cd = cd
    end
    local top = CreateFrame("Frame", nil, fr)   -- (the number over the sweep)
    top:SetAllPoints(fr)
    top:SetFrameLevel((fr.cd and fr.cd:GetFrameLevel() or fr:GetFrameLevel()) + 2)
    fr.num = top:CreateFontString(nil, "OVERLAY")
    fr.num:SetFontObject(ns.FontObj and ns.FontObj("GameFontNormalLarge") or "GameFontNormalLarge")
    fr.num.wxFont = true
    if ns.Font then ns.Font(fr.num, "bold", 16, "OUTLINE") end
    fr.num:SetPoint("CENTER", fr, "CENTER", 0, 0)
    fr.num:SetJustifyH("CENTER")
    fr.num:SetWordWrap(false)
    fr.foe = top:CreateFontString(nil, "OVERLAY")   -- (the enemies' wave, in the corner)
    fr.foe:SetFontObject(ns.FontObj and ns.FontObj("GameFontNormalSmall") or "GameFontNormalSmall")
    fr.foe.wxFont = true
    if ns.Font then ns.Font(fr.foe, "bold", 11, "OUTLINE") end
    fr.foe:SetPoint("BOTTOMRIGHT", fr, "BOTTOMRIGHT", 3, -3)
    fr.foe:SetJustifyH("RIGHT")
    fr.foe:SetWordWrap(false)
    fr:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(fr) end
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        K.SavePoint(self, "rezPoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        K.Rescale(self, "rezScale", delta)
        K.SavePoint(self, "rezPoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)
    fr:Hide()
end
-- left: seconds to the wave (nil: not told, a grey "?"); sure: the game said it (a guess is grey); foe, foeSure: the
-- enemies' (nil: not known, a grey "?")
local function Paint(left, sure, foe, foeSure)
    if not fr then Build() end
    -- (five times a second, the numbers change once: only drawn when they do)
    local fs, fsure = foe and math.max(0, math.ceil(foe - 0.05)) or nil, foeSure and true or false
    if fs ~= fr.wxFoe or fsure ~= fr.wxFoeSure or fr.wxFoeText == nil then
        fr.wxFoeText = true
        if fs then
            fr.foe:SetText(tostring(fs))
            if fsure then fr.foe:SetTextColor(1, 0.3, 0.25) else fr.foe:SetTextColor(0.62, 0.62, 0.62) end
        else   -- (theirs not learnt yet)
            fr.foe:SetText("?")
            fr.foe:SetTextColor(0.62, 0.62, 0.62)
        end
    end
    fr.wxFoe, fr.wxFoeSure = fs, fsure
    if not left then
        if fr.wxLeft ~= "?" then
            fr.num:SetText("?")
            fr.num:SetTextColor(0.62, 0.62, 0.62)
            if fr.cd then pcall(fr.cd.Clear, fr.cd) end
            fr.cdEnd, fr.wxLeft, fr.wxSure = nil, "?", false
        end
        if not fr:IsShown() then fr:Show() end
        return
    end
    local s = math.max(0, math.ceil(left - 0.05))
    local sb = sure and true or false
    if s ~= fr.wxLeft or sb ~= fr.wxSure then
        fr.num:SetText(tostring(s))
        if not sb then fr.num:SetTextColor(0.62, 0.62, 0.62)
        elseif s <= 5 then fr.num:SetTextColor(1, 0.82, 0)   -- (it's nearly here)
        else fr.num:SetTextColor(1, 1, 1) end
    end
    local ends = GetTime() + left
    if fr.cd and (not fr.cdEnd or math.abs(fr.cdEnd - ends) > 0.5) then   -- (a new wave: the sweep afresh)
        fr.cdEnd = ends
        local span = math.max(R.WAVE, left)
        pcall(fr.cd.SetCooldown, fr.cd, ends - span, span)
    end
    fr.wxLeft, fr.wxSure = s, sure and true or false
    if not fr:IsShown() then fr:Show() end
end
local function Hide()
    if fr and fr:IsShown() and not fr.moving then fr:Hide() end
end

-- five times a second in a battleground (and for a test): the seconds to the next wave
function R.Tick()
    if fr and fr.moving then return end
    local now = GetTime()
    if R.testEnd then
        local left = R.testEnd - now
        if left > 0 then Paint(left, true, (left + 9) % R.WAVE, true) return end   -- (theirs 9 seconds after)
        R.testEnd = nil
        Hide()
        R.Check()
        return
    end
    if not (R.On() and R.InBG()) then R.Check() return end
    local left, sure = R.Next(now)
    Paint(left, sure, R.FoeNext(now))   -- (neither known: a grey "?" for each)
end
local function Start()
    if ticker then return end
    ticker = C_Timer.NewTicker(0.2, function() ns.Safe("resurrection timer", R.Tick) end)
end
local function Stop()
    if ticker then ticker:Cancel(); ticker = nil end
end
-- in a battleground: the ticker on; otherwise off and the icon gone
function R.Check()
    if R.testEnd or (fr and fr.moving) then Start() return end
    if R.On() and R.InBG() then
        Start()
        R.Tick()
    else
        Stop()
        Hide()
    end
end
R.Ticking = function() return ticker ~= nil end
-- /wx bg check: what the game tells the timer
function R.CheckLine()
    if not R.InBG() then return end
    local run = R.RunTime()
    if run then
        ns.Print(("The game tells how long this battleground has run (%dm %02ds), so the resurrection timer knows the waves before you die.")
            :format(math.floor(run / 60), math.floor(run % 60)))
    else
        ns.Print("The game doesn't tell how long this battleground has run, so the resurrection timer shows ? until you die and the game tells your wave.")
    end
end

-- /wx rez: a wave of 10 seconds, to see it
function ns.RezTest()
    if not fr then Build() end
    if ns.IsMoving() then return end
    R.testEnd = GetTime() + 10
    R.Check()
    R.Tick()
end

function ns.RezMove(on)
    if on then
        if not R.On() then return end
        if not fr then Build() end
        R.testEnd = nil
        fr.moving = true
        Paint(R.WAVE, true, 21, true)
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or K.MakeLabel("WatchXRezTimerLabel")
        label:Set(fr, Title())
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr.moving = nil
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        fr:Hide()
        R.Check()
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST",
    "AREA_SPIRIT_HEALER_IN_RANGE", "AREA_SPIRIT_HEALER_OUT_OF_RANGE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
    if not db() then return end
    if e == "PLAYER_ENTERING_WORLD" then R.Reset() end   -- (another battleground: its own waves)
    ns.Safe("resurrection timer", R.Check)
end)
