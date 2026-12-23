-- WatchX – Killing blow: you landed the last hit on an enemy player (the game's PARTY_KILL names you) – a big KILLING
-- BLOW mid-screen with who it was, in their class colour, and a sound; yours only, not shared. Moves with Unlock bars.
-- In a battleground the game can hide who killed whom: then your own killing blows on the scoreboard tell it (asked for
-- a moment after a kill), without a name.

local _, ns = ...
local K = ns.Kit
local ClampScale, ClassColor, LoadPoint, MakeLabel, Pct = K.ClampScale, K.ClassColor, K.LoadPoint, K.MakeLabel, K.Pct
local Rescale, SavePoint = K.Rescale, K.SavePoint
local db = function() return ns.db end

local fr, label
local function On() return db() and db().kbSplash ~= false end
local function Title() return "|cffffd100Killing blow|r · drag to move · wheel: size (" .. Pct(fr:GetScale()) .. ")" end
local function Build()
    fr = CreateFrame("Frame", "WatchXKillingBlow", UIParent)
    fr:SetSize(360, 80)
    fr:SetFrameStrata("HIGH")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(ClampScale(db().kbScale))
    LoadPoint(fr, "kbPoint", { "CENTER", "CENTER", 0, 190 })
    fr.skull = fr:CreateTexture(nil, "ARTWORK")
    fr.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    fr.skull:SetSize(34, 34)
    fr.title = fr:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    local tf = fr.title:GetFont()
    if tf then fr.title:SetFont(tf, 30, "THICKOUTLINE") end
    fr.title:SetTextColor(1, 0.82, 0)
    fr.title:SetText("KILLING BLOW")
    fr.title:SetPoint("TOP", fr, "TOP", 18, -6)
    fr.skull:SetPoint("RIGHT", fr.title, "LEFT", -8, 1)
    fr.who = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    local wf = fr.who:GetFont()
    if wf then fr.who:SetFont(wf, 17, "OUTLINE") end
    fr.who:SetPoint("TOP", fr.title, "BOTTOM", -9, -6)
    fr.count = fr:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fr.count:SetPoint("TOP", fr.who, "BOTTOM", 0, -3)
    -- in big and settling, held, then fading (the game's animation)
    local ag = fr:CreateAnimationGroup()
    local a0 = ag:CreateAnimation("Alpha"); a0:SetFromAlpha(0); a0:SetToAlpha(1); a0:SetDuration(0.15); a0:SetOrder(1)
    local sc = ag:CreateAnimation("Scale"); sc:SetDuration(0.22); sc:SetOrder(1)
    if sc.SetScaleFrom then sc:SetScaleFrom(1.6, 1.6); sc:SetScaleTo(1, 1) elseif sc.SetScale then sc:SetScale(0.625, 0.625) end
    if sc.SetOrigin then sc:SetOrigin("CENTER", 0, 0) end
    if sc.SetSmoothing then sc:SetSmoothing("OUT") end
    local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(1); a1:SetToAlpha(0); a1:SetDuration(0.7); a1:SetStartDelay(1.9); a1:SetOrder(2)
    ag:SetScript("OnFinished", function() if not fr.moving then fr:Hide() end end)
    fr.anim = ag
    fr:RegisterForDrag("LeftButton")
    ns.MoveHover(fr)
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        SavePoint(self, "kbPoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, "kbScale", delta)
        SavePoint(self, "kbPoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)
    fr:Hide()
end
local function Fill(name, class, line)
    local cr, cg, cb = ClassColor(class)
    fr.who:SetText(name or "?")
    fr.who:SetTextColor(cr, cg, cb)
    fr.count:SetText(line or "")
end
-- key: the enemy player (History's record); nil: a test, or (n, total) from the scoreboard: how many new, how many this game
function ns.ShowKillingBlow(key, n, total)
    if not On() and (key or n) then return end
    if not fr then Build() end
    if ns.IsMoving() then return end
    local r = key and db().enemies[key]
    if r then
        Fill(r.name or key, r.class, "your killing blow #" .. (tonumber(db().killingBlows) or 1)
            .. ((r.kbs or 0) > 1 and ("  ·  " .. r.kbs .. " on " .. (r.name or key):gsub(" .*$", "")) or ""))
    elseif n then
        Fill(n > 1 and (n .. " enemies") or "An enemy player", nil, "your killing blow #" .. (tonumber(db().killingBlows) or n)
            .. "  ·  " .. total .. " this game")
    else
        Fill("Vexmor Ashblade", "ROGUE", "a test – your killing blows show like this")
    end
    fr.anim:Stop()
    fr:SetAlpha(1)
    fr:Show()
    fr.anim:Play()
    local snd = ns.SoundChoice("kb")
    if snd ~= "off" then ns.PlayChoice(snd) end
end
function ns.KBMove(on)
    if on then
        if not On() then return end
        if not fr then Build() end
        fr.anim:Stop()
        Fill("Killing blow", "ROGUE", "where it shows")
        fr.moving = true
        fr:SetAlpha(1)
        fr:Show()
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or MakeLabel("WatchXKillingBlowLabel")
        label:Set(fr, Title())
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr.moving = nil
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        fr:Hide()
    end
end

-- ---------------------------------------------------------------- battlegrounds: from the scoreboard
local ASK_GAP = 3   -- (seconds between two askings, however many die)
local askedAt, asking = 0, false
local function InBG() return IsInInstance and ns.Plain((select(2, IsInInstance()))) == "pvp" end
-- someone died to your side: the scoreboard asked for (its answer comes to the planner's MyScore, then ScoreKB)
function ns.KBAsk()
    if asking or not On() or not RequestBattlefieldScoreData or not InBG() then return end
    asking = true
    C_Timer.After(math.max(0.3, ASK_GAP - (GetTime() - askedAt)), function()
        asking = false
        if not InBG() then return end
        askedAt = GetTime()
        pcall(RequestBattlefieldScoreData)
    end)
end
-- your killing blows on the scoreboard (game: the planner's record of this one): those not already told by PARTY_KILL
function ns.ScoreKB(game, kb)
    local n = kb - (tonumber(game.kbTold) or 0)
    if n <= 0 then return end
    game.kbTold = kb
    db().killingBlows = (tonumber(db().killingBlows) or 0) + n
    ns.ShowKillingBlow(nil, n, kb)
end
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "CHAT_MSG_COMBAT_HONOR_GAIN")   -- (Honor for a kill: what the line says isn't read)
ev:SetScript("OnEvent", function() if db() then ns.Safe("killing blow", ns.KBAsk) end end)
