-- WatchX – Cooldown ready (like Doom's Cooldown Pulse): when one of your spells with a real cooldown (not just the
-- global one) is back, its icon mid-screen – it grows in, stays a moment and fades – and its name under it. Watched
-- from your cast on: the game's cooldown, a timer to its end (in a fight, when the game hides it, its own timer on a
-- hidden cooldown frame says when). Nothing each frame; the pulse is the game's animation. Moves with Unlock bars.

local _, ns = ...
local K = ns.Kit
local ACCENT, Backdrop, EDGE, LoadPoint, MakeLabel = K.ACCENT, K.Backdrop, K.EDGE, K.LoadPoint, K.MakeLabel
local SavePoint = K.SavePoint
local db = function() return ns.db end

local fr, label, previewing
local queue, playing, shown = {}, false, 0
local watch = {}   -- spell id -> { at, known, timer, cd }
local function On() return db() and db().cdPulse ~= false end
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) or false end
local Plain = ns.Plain   -- (a hidden value -> nil)
function ns.CdPulseSize() return math.max(24, math.min(128, tonumber(db().cdPulseSize) or 56)) end
local function MinCd() return math.max(2, math.min(120, tonumber(db().cdPulseMin) or 5)) end
-- how long it stays, and how long it takes to fade (yours)
function ns.CdPulseHold() return math.max(0, math.min(5, tonumber(db().cdPulseHold) or 0.45)) end
function ns.CdPulseFade() return math.max(0.1, math.min(5, tonumber(db().cdPulseFade) or 0.6)) end
local function Look()
    if not fr then return end
    local s = ns.CdPulseSize()
    fr:SetSize(s, s)
    fr.halo:SetSize(s * 1.75, s * 1.75)
    fr.name:SetShown(db().cdPulseName ~= false)
    -- the frame round it: off unless ticked (the light and halo are enough)
    if fr.edge.SetBackdropBorderColor then fr.edge:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], db().cdPulseFrame == true and 1 or 0) end
    if fr.holdA then
        fr.holdA:SetDuration(math.max(0.01, ns.CdPulseHold()))
        fr.outA:SetDuration(ns.CdPulseFade()); fr.outS:SetDuration(ns.CdPulseFade())
    end
end
local function Build()
    if fr then return end
    fr = CreateFrame("Frame", "WatchXCdPulse", UIParent)
    fr:SetFrameStrata("HIGH")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    LoadPoint(fr, "cdPulsePoint", { "CENTER", "CENTER", 0, 140 })
    fr:RegisterForDrag("LeftButton")
    ns.MoveHover(fr)
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        SavePoint(self, "cdPulsePoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)   -- unlocked: its size
        if not ns.IsMoving() then return end
        db().cdPulseSize = math.max(24, math.min(128, ns.CdPulseSize() + (delta > 0 and 4 or -4)))
        Look()
        SavePoint(self, "cdPulsePoint")
        if label then label:Set(self, "|cffffd100Cooldown ready|r · drag to move · wheel: size (" .. ns.CdPulseSize() .. ")") end
    end)
    fr:EnableMouse(false)
    -- WatchX's look, as the procs': a black back, WoW Forever's gold edge, a quiet gold light inside and a faint
    -- halo round it
    -- a thin black frame (the icon's own dark corners don't show as a ragged edge), fading out round it
    local back = fr:CreateTexture(nil, "BACKGROUND", nil, -2)
    back:SetPoint("TOPLEFT", -2, 2); back:SetPoint("BOTTOMRIGHT", 2, -2)
    back:SetColorTexture(0, 0, 0, 1)
    local F = 7   -- how far the fade reaches
    -- (each side: above, below, left, right of it – dark next to the frame, nothing at its far side; true: the dark
    -- end is the gradient's first – bottom / left)
    for _, side in ipairs({ { "BOTTOMLEFT", "TOPLEFT", "BOTTOMRIGHT", "TOPRIGHT", "VERTICAL", true },
                            { "TOPLEFT", "BOTTOMLEFT", "TOPRIGHT", "BOTTOMRIGHT", "VERTICAL", false },
                            { "TOPRIGHT", "TOPLEFT", "BOTTOMRIGHT", "BOTTOMLEFT", "HORIZONTAL", false },
                            { "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT", "HORIZONTAL", true } }) do
        local t = fr:CreateTexture(nil, "BACKGROUND", nil, -3)
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetPoint(side[1], back, side[2], 0, 0); t:SetPoint(side[3], back, side[4], 0, 0)
        if side[5] == "VERTICAL" then t:SetHeight(F) else t:SetWidth(F) end
        if not ns.FXGradient(t, { 0, 0, 0 }, { 0, 0, 0 }, side[5], side[6] and 0.65 or 0, side[6] and 0 or 0.65) then t:SetVertexColor(0, 0, 0, 0.3) end
    end
    fr.halo = fr:CreateTexture(nil, "BACKGROUND", nil, 1)
    ns.GlowSoft(fr.halo)
    fr.halo:SetVertexColor(math.min(1, EDGE[1] + 0.15), math.min(1, EDGE[2] + 0.12), EDGE[3], 0.55)
    fr.halo:SetPoint("CENTER")
    fr.icon = fr:CreateTexture(nil, "ARTWORK")
    fr.icon:SetAllPoints()
    fr.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    fr.light = fr:CreateTexture(nil, "ARTWORK", nil, 2)
    fr.light:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    fr.light:SetBlendMode("ADD")
    fr.light:SetVertexColor(1, 0.85, 0.4, 0.45)
    fr.light:SetAllPoints()
    fr.edge = CreateFrame("Frame", nil, fr)
    fr.edge:SetPoint("TOPLEFT", -5, 5); fr.edge:SetPoint("BOTTOMRIGHT", 5, -5)
    fr.edge:SetFrameLevel(fr:GetFrameLevel() + 2)
    if Backdrop(fr.edge, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 }) then
        fr.edge:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
    end
    fr.name = fr.edge:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    fr.name:SetPoint("TOP", fr, "BOTTOM", 0, -9)
    local nf = fr.name:GetFont()
    if nf then fr.name:SetFont(nf, 16, "OUTLINE") end
    fr.name:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    -- in (grows), a moment, out (fades, grows a little more)
    if fr.CreateAnimationGroup then
        local ag = fr:CreateAnimationGroup()
        local function A(order, from, to, dur)
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(from); a:SetToAlpha(to); a:SetDuration(dur); a:SetOrder(order)
            return a
        end
        local function S(order, from, to, dur)
            local sc = ag:CreateAnimation("Scale")
            if sc.SetScaleFrom then pcall(sc.SetScaleFrom, sc, from, from); pcall(sc.SetScaleTo, sc, to, to)
            else pcall(sc.SetScale, sc, to / from, to / from) end
            sc:SetDuration(dur); sc:SetOrder(order)
            if sc.SetOrigin then sc:SetOrigin("CENTER", 0, 0) end
            return sc
        end
        A(1, 0, 1, 0.12); S(1, 0.6, 1, 0.12)
        fr.holdA = A(2, 1, 1, 0.45)
        fr.outA, fr.outS = A(3, 1, 0, 0.6), S(3, 1, 1.2, 0.6)
        ag:SetScript("OnFinished", function() ns.Safe("cooldown ready", ns.CdPulseDone) end)
        fr.ag = ag
    end
    fr:Hide()
    Look()
end
ns.CdPulseFrame = function() return fr end   -- (tests)
-- a pulse over: gone, the next one after it
function ns.CdPulseDone()
    playing = false
    if not fr then return end
    if fr.ag and fr.ag:IsPlaying() then fr.ag:Stop() end
    if not (ns.IsMoving() or previewing) then fr:Hide() end
    if #queue > 0 then
        local e = table.remove(queue, 1)
        C_Timer.After(0.05, function() ns.Safe("cooldown ready", ns.CdPulseShow, e) end)
    end
end
-- one pulse: { name, icon } – one after another
function ns.CdPulseShow(e)
    Build(); Look()
    if playing then
        for _, q in ipairs(queue) do if q.name == e.name then return end end
        queue[#queue + 1] = e
        return
    end
    fr.icon:SetTexture(e.icon or 134400)
    fr.name:SetText(e.name or "")
    fr:SetAlpha(1)
    fr:Show()
    playing = true
    if fr.ag then fr.ag:Stop(); fr.ag:Play() end
    -- (gone at its time all the same: the game can stop its animation half way and never say it's done – the
    -- screen hidden a moment – and the icon stayed till a /reload, every pulse after it waiting behind it)
    shown = shown + 1
    local n = shown
    C_Timer.After(0.12 + ns.CdPulseHold() + ns.CdPulseFade() + 0.4, function()
        if n == shown and playing then ns.Safe("cooldown ready", ns.CdPulseDone) end
    end)
    if db().cdPulseSound == true and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.UI_COOLDOWN_READY or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON, "Master") end
end
local function Info(id)
    local name, icon
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, i = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(i) == "table" and not Secret(i) then name, icon = Plain(i.name), Plain(i.iconID) end
    end
    if not name and GetSpellInfo then local ok, n, _, ic = pcall(GetSpellInfo, id); if ok then name, icon = Plain(n), Plain(ic) end end
    return name, icon
end
local pool = {}   -- (hidden cooldown frames not in use)
local function Unwatch(id)
    local w = watch[id]
    if not w then return end
    if w.timer then w.timer:Cancel() end
    if w.cd then   -- (its hidden cooldown frame back in the pool: not one more made for each spell watched)
        local c = w.cd
        c.spell = nil
        if c.Clear then c:Clear() end
        c:Hide()
        pool[#pool + 1] = c
    end
    watch[id] = nil
end
local function Ready(id)
    Unwatch(id)
    if not On() then return end
    local name, icon = Info(id)
    if name then ns.CdPulseShow({ name = name, icon = icon }) end
end
-- its cooldown as the game has it from the spell itself (not the global one): seconds, or nil
local function BaseCd(id)
    local f = GetSpellBaseCooldown or (C_Spell and C_Spell.GetSpellBaseCooldown)
    if not f then return nil end
    local ok, ms = pcall(f, id)
    ms = ok and tonumber(Plain(ms))
    return ms and ms / 1000 or nil
end
local function CdFrame()
    local c = table.remove(pool)
    if not c then
        c = CreateFrame("Cooldown", nil, UIParent, "CooldownFrameTemplate")
        c:SetSize(1, 1)
        c:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", -10, -10)
        c:SetAlpha(0)
        if c.SetDrawSwipe then c:SetDrawSwipe(false) end
        if c.SetDrawEdge then c:SetDrawEdge(false) end
        if c.SetDrawBling then c:SetDrawBling(false) end
        if c.SetHideCountdownNumbers then c:SetHideCountdownNumbers(true) end
        c:SetScript("OnCooldownDone", function(self)
            local id = self.spell
            if not id then return end   -- (already back in the pool)
            self.spell = nil
            pool[#pool + 1] = self
            if id and watch[id] and watch[id].cd == self then watch[id].cd = nil; ns.Safe("cooldown ready", Ready, id) end
        end)
    end
    c:Show()
    return c
end
local function Recheck(id)
    local w = watch[id]
    if not w then return end
    local f = C_Spell and C_Spell.GetSpellCooldown
    local ok, c = false, nil
    if f then ok, c = pcall(f, id) end
    local st, du = ok and type(c) == "table" and Plain(c.startTime), ok and type(c) == "table" and Plain(c.duration)
    if type(st) == "number" and type(du) == "number" then
        if du > 1.6 and st > 0 then
            if du < MinCd() then Unwatch(id) return end
            -- (the same end as before: its timer kept – the game says the cooldowns changed many times a fight)
            if not (w.timer and w.ends and math.abs(w.ends - (st + du)) < 0.05) then
                if w.timer then w.timer:Cancel() end
                w.timer = C_Timer.NewTimer(math.max(0, st + du - GetTime()) + 0.05, function() ns.Safe("cooldown ready", Ready, id) end)
                w.ends = st + du
            end
            w.known = true
        elseif w.known then
            Ready(id)   -- (back before its time: reset)
        elseif GetTime() - w.at > 2 then
            Unwatch(id)   -- (only the global cooldown)
        end
        return
    end
    -- hidden (a fight): only for a spell with a real cooldown of its own – the game's timer says when it's done
    local base = BaseCd(id)
    if not (base and base >= MinCd()) then return end
    local get = C_Spell and C_Spell.GetSpellCooldownDuration
    if not get then return end
    local ok2, o = pcall(get, id, true)
    if not (ok2 and o) then return end
    w.cd = w.cd or CdFrame()
    w.cd.spell = id
    if w.cd.SetCooldownFromDurationObject and pcall(w.cd.SetCooldownFromDurationObject, w.cd, o, true) then w.known = true end
end
-- Stealth and Prowl: their cooldown starts when you come out of them – watched from then (from going in, it
-- said "ready" while you were still in it)
local STEALTHY = { [1784] = true, [1785] = true, [1786] = true, [1787] = true, [5215] = true, [6783] = true, [9913] = true }
local stealthed   -- the stealth spell you went in with, until you come out
local function Watch(id)
    if STEALTHY[id] then stealthed = id return end
    local base = BaseCd(id)
    if base and base < MinCd() then return end   -- (no cooldown of its own, or a short one)
    watch[id] = watch[id] or {}
    watch[id].at = GetTime()
    Recheck(id)
end
ns.CdPulseWatching = function() return watch end   -- (tests)
local ev = CreateFrame("Frame")
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player") else pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_SUCCEEDED") end
pcall(ev.RegisterEvent, ev, "SPELL_UPDATE_COOLDOWN")
pcall(ev.RegisterEvent, ev, "UPDATE_STEALTH")
ev:SetScript("OnEvent", function(_, e, unit, guid, id)
    if not (db() and On()) then return end
    if e == "UPDATE_STEALTH" then   -- out of stealth: its cooldown starts now
        local inIt = IsStealthed and IsStealthed()
        if stealthed and not (inIt == true or inIt == 1) then
            local sid = stealthed
            stealthed = nil
            C_Timer.After(0.1, function()
                ns.Safe("cooldown ready", function()
                    local base = BaseCd(sid)
                    if base and base < MinCd() then return end
                    Unwatch(sid)
                    watch[sid] = { at = GetTime() }
                    Recheck(sid)
                end)
            end)
        end
        return
    end
    if e == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit ~= "player" then return end
        id = Plain(id)
        if type(id) ~= "number" then
            local g = Plain(guid)
            id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
        end
        if id then C_Timer.After(0.1, function() ns.Safe("cooldown ready", Watch, id) end) end
    elseif next(watch) then
        for wid in pairs(watch) do ns.Safe("cooldown ready", Recheck, wid) end
    end
end)
-- an example (unlocked, or its settings open)
local function Example(on)
    if on and On() then
        Build(); Look()
        if fr.ag then fr.ag:Stop() end
        playing = false; wipe(queue)   -- (one showing as you open its settings: the example in its place)
        fr.icon:SetTexture("Interface\\Icons\\Spell_Frost_FrostNova")
        fr.name:SetText("Frost Nova")
        fr:SetAlpha(1)
        fr:Show()
    elseif fr and not playing then
        fr:Hide()
    end
end
function ns.CdPulsePreview(on) previewing = on and true or false; Example(on or ns.IsMoving()) end
function ns.CdPulseMove(on)
    if on then
        if not On() then return end
        Example(true)
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or MakeLabel("WatchXCdPulseLabel")
        label:Set(fr, "|cffffd100Cooldown ready|r · drag to move · wheel: size (" .. ns.CdPulseSize() .. ")")
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        Example(previewing)
    end
end
function ns.RefreshCdPulse()
    if not On() then
        for id in pairs(watch) do Unwatch(id) end
        playing = false; wipe(queue)
        if fr then if fr.ag then fr.ag:Stop() end; fr:Hide() end
        return
    end
    Look()
    if ns.IsMoving() or previewing then Example(true) end
end
-- /wx pulse: three of them, one after another
function ns.CdPulseDemo()
    if not On() then ns.Print("Cooldown ready is off. Turn it on in Settings > Procs & cooldowns.") return end
    if ns.IsMoving() then ns.StopMove() end
    previewing = false
    ns.CdPulseShow({ name = "Frost Nova", icon = "Interface\\Icons\\Spell_Frost_FrostNova" })
    ns.CdPulseShow({ name = "Blink", icon = "Interface\\Icons\\Spell_Arcane_Blink" })
    ns.CdPulseShow({ name = "Ice Block", icon = "Interface\\Icons\\Spell_Frost_Frost" })
    ns.Print("Cooldown ready runs a test with Frost Nova, Blink and Ice Block. Use Unlock bars to move it, and scroll on it to resize it.")
end
