-- WatchX – Resurrection timer: dead in a battleground, how long until the spirit healer brings you back. A small bar
-- that runs down to the next wave (they come every 30 seconds) with the seconds on it. The game says it
-- (GetAreaSpiritHealerTime) once you're a ghost in the spirit healer's queue. Only while you're dead in a
-- battleground: a light ticker then, nothing at all the rest of the time. Moves with Unlock bars.

local _, ns = ...
local K = ns.Kit
local db = function() return ns.db end
local R = {}
ns.Rez = R
R.WAVE = 30   -- (seconds between the spirit healer's waves in a battleground)

local fr, label, ticker
function R.On() return db() and db().rezTimer ~= false end
function R.InBG()
    local inside, kind = IsInInstance()
    return inside and kind == "pvp"
end
function R.Alpha() if fr then fr:SetAlpha(ns.BGAlpha and ns.BGAlpha() or 1) end end
local function Dead() return UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") and true or false end
-- the seconds to the next wave, from the game (nil: not in its queue, or not told)
function R.Left()
    if not GetAreaSpiritHealerTime then return nil end
    local ok, t = pcall(GetAreaSpiritHealerTime)
    if not ok then return nil end
    t = tonumber(ns.Plain and ns.Plain(t) or t)
    if not t or t <= 0 then return nil end
    return t
end

local function Title() return "|cffffd100Resurrection timer|r · drag to move · wheel: size (" .. K.Pct(fr:GetScale()) .. ")" end
local function Build()
    fr = CreateFrame("Frame", "WatchXRezTimer", UIParent)
    fr:SetSize(220, 24)
    fr:SetFrameStrata("HIGH")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(K.ClampScale(db().rezScale))
    fr:SetAlpha(ns.BGAlpha and ns.BGAlpha() or 1)   -- (the battleground bars' opacity)
    K.LoadPoint(fr, "rezPoint", { "CENTER", "CENTER", 0, 140 })
    K.Flat(fr)
    fr.icon = fr:CreateTexture(nil, "ARTWORK")
    fr.icon:SetSize(16, 16)
    fr.icon:SetPoint("LEFT", fr, "LEFT", 5, 0)
    fr.icon:SetTexture("Interface\\Icons\\Spell_Holy_Resurrection")
    fr.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    fr.text = fr:CreateFontString(nil, "OVERLAY")
    fr.text:SetFontObject(ns.FontObj and ns.FontObj("GameFontHighlightSmall") or "GameFontHighlightSmall")
    fr.text.wxFont = true
    fr.text:SetPoint("LEFT", fr.icon, "RIGHT", 6, 0)
    fr.text:SetWordWrap(false)
    fr.text:SetText("Resurrection")
    fr.num = fr:CreateFontString(nil, "OVERLAY")
    fr.num:SetFontObject(ns.FontObj and ns.FontObj("GameFontNormal") or "GameFontNormal")
    fr.num.wxFont = true
    fr.num:SetPoint("RIGHT", fr, "RIGHT", -7, 0)
    fr.num:SetJustifyH("RIGHT")
    fr.num:SetWordWrap(false)
    -- the bar between the words and the seconds: full at a new wave, empty when it comes
    fr.sb = CreateFrame("StatusBar", nil, fr)
    fr.sb:SetHeight(8)
    fr.sb:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    fr.sb:SetStatusBarColor(0.55, 0.8, 1)
    fr.sb:SetMinMaxValues(0, 1)
    fr.sb:SetValue(1)
    local bg = fr.sb:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    local l = ns.C and ns.C.line or { 0.25, 0.25, 0.25 }
    bg:SetColorTexture(l[1], l[2], l[3], 1)
    fr.sb:SetPoint("LEFT", fr.text, "RIGHT", 8, 0)
    fr.sb:SetPoint("RIGHT", fr.num, "LEFT", -8, 0)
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
-- left: seconds to the wave; span: how long a wave is (the bar's full length)
local function Paint(left, span)
    if not fr then Build() end
    fr.sb:SetValue(math.max(0, math.min(1, left / math.max(1, span))))
    local s = math.max(0, math.ceil(left - 0.05))
    fr.num:SetText(s .. "s")
    fr.num:SetJustifyH("RIGHT")
    if not fr:IsShown() then fr:Show() end
end
local function Hide()
    R.endAt, R.span = nil, nil
    if fr and fr:IsShown() and not fr.moving then fr:Hide() end
end

-- every tenth of a second while you're dead in a battleground (and for a test): the seconds the game gives,
-- run down smoothly between its whole numbers
function R.Tick()
    if fr and fr.moving then return end
    local now = GetTime()
    if R.testEnd then
        local left = R.testEnd - now
        if left > 0 then Paint(left, R.WAVE) return end
        R.testEnd = nil
        Hide()
        R.Check()
        return
    end
    if not (R.On() and R.InBG() and Dead()) then R.Check() return end
    local t = R.Left()
    if not t then Hide() return end
    local shown = R.endAt and (R.endAt - now)
    if not shown or math.abs(shown - t) > 1.05 then   -- a new wave, or the game's count moved on from ours
        R.endAt = now + t
        if not R.span or t > R.span then R.span = math.max(R.WAVE, t) end
    end
    Paint(math.max(0, R.endAt - now), R.span or R.WAVE)
end
local function Start()
    if ticker then return end
    ticker = C_Timer.NewTicker(0.1, function() ns.Safe("resurrection timer", R.Tick) end)
end
local function Stop()
    if ticker then ticker:Cancel(); ticker = nil end
end
-- dead in a battleground: the ticker on; otherwise off and the bar gone
function R.Check()
    if R.testEnd or (fr and fr.moving) then Start() return end
    if R.On() and R.InBG() and Dead() then
        Start()
        R.Tick()
    else
        Stop()
        Hide()
    end
end
R.Ticking = function() return ticker ~= nil end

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
        Paint(R.WAVE, R.WAVE)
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
ev:SetScript("OnEvent", function()
    if not db() then return end
    ns.Safe("resurrection timer", R.Check)
end)
