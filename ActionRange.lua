-- Red on your action buttons: a button whose spell can't reach your target – the one you hit or shoot at – has its
-- icon red, not just its key (the game's own answer for that button: it colours the key red by the same). Nothing
-- each frame: the game's word for each button whose answer changes, and once over every button when your target
-- changes or a bar turns a page. A red tint over the icon (multiplied – the icon still shows through it), on the
-- game's own action bars; the game's own colours on the icon (no mana: blue, not usable: grey) are left alone.
-- In a fight the game may hide its answer (a secret): then the tint's shown by it all the same, as the game allows.
local _, ns = ...
local A = {}
ns.ActionRange = A

local function db() return ns.db end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) or false end
function A.On() return db() ~= nil and db().rangeButtons ~= false end

A.BARS = { "ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
    "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button" }
A.RED = { 1, 0.22, 0.22 }
A.tint = {}   -- button -> its red

-- every action button of the game's bars there is – looked up once (made again as you log in or a bar changes; the
-- game's word for one slot comes many times a second in a fight)
function A.Buttons()
    if A.list and A.list[1] then return A.list end   -- (none yet: looked again)
    local out = {}
    for _, pre in ipairs(A.BARS) do
        for i = 1, 12 do
            local b = _G[pre .. i]
            if b then out[#out + 1] = b end
        end
    end
    A.list = out
    return out
end
local function Tex(t) return type(t) == "table" and t.SetTexture ~= nil and t or nil end
local function Icon(b)
    local n = b.GetName and b:GetName()
    return Tex(rawget(b, "icon")) or Tex(rawget(b, "Icon")) or (type(n) == "string" and Tex(_G[n .. "Icon"])) or nil
end
-- the icon's own corners: round (the game's mask on it) or square (another addon took the mask off) – the red the same
A.masked = setmetatable({}, { __mode = "k" })   -- tint -> the mask on it (none: square)
local function IconMasked(icon, mask)
    if not (icon and icon.GetNumMaskTextures and icon.GetMaskTexture) then return true end
    local ok, n = pcall(icon.GetNumMaskTextures, icon)
    if not ok or type(n) ~= "number" then return true end   -- (can't tell: round, as the game has it)
    for i = 1, n do
        local ok2, m = pcall(icon.GetMaskTexture, icon, i)
        if ok2 and m == mask then return true end
    end
    return false
end
local function Corners(b, t)
    local mask = b.IconMask
    if not (mask and t.AddMaskTexture and t.RemoveMaskTexture) then return end
    local on = IconMasked(Icon(b), mask) and mask or nil
    local have = A.masked[t]
    if have == on then return end
    if have then pcall(t.RemoveMaskTexture, t, have) end
    if on then pcall(t.AddMaskTexture, t, on) end
    A.masked[t] = on
end
local function Tint(b)
    local t = A.tint[b]
    if t then return t end
    local icon = Icon(b)
    if not (icon and b.CreateTexture) then return nil end
    t = b:CreateTexture(nil, "ARTWORK")
    local layer, sub = "ARTWORK", 0
    if icon.GetDrawLayer then layer, sub = icon:GetDrawLayer() end
    t:SetDrawLayer(layer or "ARTWORK", math.min(7, (tonumber(sub) or 0) + 1))   -- (right over the icon, under the rest)
    t:SetAllPoints(icon)
    t:SetTexture("Interface\\Buttons\\WHITE8X8")
    t:SetVertexColor(A.RED[1], A.RED[2], A.RED[3], 1)
    t:SetBlendMode("MOD")
    Corners(b, t)   -- (the icon's corners)
    t:Hide()
    A.tint[b] = t
    return t
end
-- one button: red when its spell checks range and doesn't reach (inRange false)
function A.Paint(b, inRange, checks)
    if not A.On() then local t = A.tint[b]; if t then t:Hide() end return end
    if Secret(inRange) then
        local t = Tint(b)
        if t and t.SetAlphaFromBoolean then Corners(b, t); t:SetAlpha(1); t:SetAlphaFromBoolean(inRange, 0, 1); t:Show()
        elseif t then t:Hide() end
        return
    end
    local out = inRange == false and (Secret(checks) or checks ~= false)
    local t = out and Tint(b) or A.tint[b]
    if not t then return end
    if out then Corners(b, t); t:SetAlpha(1); t:Show() else t:Hide() end
end
local function Action(b)
    local a = b.action
    if a == nil and b.GetAttribute then a = b:GetAttribute("action") end
    return tonumber(a)
end
-- the game's answer for a button now: in range, out of it, or nothing to say (no target, a spell without a range)
local function Ask(slot)
    local f = (C_ActionBar and C_ActionBar.IsActionInRange) or IsActionInRange
    if not (f and slot) then return nil end
    local ok, v = pcall(f, slot)
    if not ok then return nil end
    if v == 1 then return true elseif v == 0 then return false end
    return v
end
local function HasTarget()
    local ok, v = pcall(UnitExists, "target")
    return ok and (Secret(v) or v == true)
end
-- every button, asked again (your target changed, a bar turned a page …)
function A.All()
    local on, has = A.On(), HasTarget()
    for _, b in ipairs(A.Buttons()) do
        if not (on and has) then
            local t = A.tint[b]
            if t then t:Hide() end
        else
            local v = Ask(Action(b))
            A.Paint(b, v, true)
        end
    end
end
-- the game's word for one action slot: every button showing it
function A.Slot(slot, inRange, checks)
    slot = tonumber(slot)
    if not slot or not A.On() then return end   -- (off: what was red went with A.All when it was switched off)
    for _, b in ipairs(A.Buttons()) do
        if Action(b) == slot then A.Paint(b, inRange, checks) end
    end
end
function A.Set(v)
    db().rangeButtons = v and true or false
    A.All()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "ACTION_RANGE_CHECK_UPDATE", "ACTIONBAR_SLOT_CHANGED",
        "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local soon
ev:SetScript("OnEvent", function(_, e, a1, a2, a3)
    if not db() then return end
    if e == "ACTION_RANGE_CHECK_UPDATE" then   -- (slot, isInRange, checksRange)
        ns.Safe("range on buttons", A.Slot, a1, a2, a3)
    elseif e == "PLAYER_ENTERING_WORLD" then
        A.list = nil
        if A.On() then for _, b in ipairs(A.Buttons()) do Tint(b) end end   -- (made now, out of a fight)
        ns.Safe("range on buttons", A.All)
    elseif not soon then   -- (a moment after: the game's buttons have their new spells then)
        if e ~= "PLAYER_TARGET_CHANGED" then A.list = nil end
        soon = true
        C_Timer.After(0.05, function() soon = nil; ns.Safe("range on buttons", A.All) end)
    end
end)
-- (an older client: the game paints each button's range itself – the same answer, as it does)
if type(ActionButton_UpdateRangeIndicator) == "function" and hooksecurefunc then
    hooksecurefunc("ActionButton_UpdateRangeIndicator", function(b, checks, inRange)
        if db() then ns.Safe("range on buttons", A.Paint, b, inRange, checks) end
    end)
end
