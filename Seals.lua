-- WatchX – Seals (paladins): the seal on you as an icon of its own, with its name and the time left – and "No seal" in
-- a fight when none is on you. In a fight the game hides your buffs from addons, so it draws the seal itself, in its
-- AuraContainer, told to show only seals (as Class procs does). "No seal" lies right under that icon: seen only when
-- no seal covers it – nothing guessed, a seal Judgement used up too. Moves with Unlock bars.
local _, ns = ...
local K = ns.Kit
local S = {}
ns.Seals = S
local Plain = ns.Plain
local function db() return ns.db end
local SIZE, GROUP = 44, "wxseals"
local FALLBACK = "Interface\\Icons\\Ability_ThunderBolt"
-- every rank of each seal in Forever
S.IDS = {}
for _, id in ipairs({ 20154, 21084, 20287, 20288, 20289, 20290, 20291, 20292, 20293,   -- Righteousness
    21082, 20162, 20305, 20306, 20307, 20308,                                          -- the Crusader
    20375, 20915, 20918, 20919, 20920,                                                 -- Command
    20165, 20347, 20348, 20349, 20166, 20356, 20357, 20164,                            -- Light, Wisdom, Justice
    1311649, 1311656, 20163, 20419, 20421, 20422, 20423, 407798 }) do                  -- Fury, Martyrdom
    S.IDS[id] = true
end
local fr, label

local function Paladin()
    if S.isPaladin == nil then
        local _, c = UnitClass("player")
        c = Plain(c)
        if c then S.isPaladin = c == "PALADIN" end
    end
    return S.isPaladin == true
end
local function On() return db() ~= nil and Paladin() and db().seals ~= false end
S.On = On
local function Sample() return (ns.IsMoving and ns.IsMoving()) or S.preview end
local function Title() return "|cffffd100Seal|r · drag to move · wheel: size (" .. K.Pct(fr:GetScale()) .. ")" end

-- an icon's parts, the same on WatchX's own and on the game's: a dark rim, the picture, the sweep, the time, the name
local function Face(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints(parent)
    f.back = f:CreateTexture(nil, "BACKGROUND")
    f.back:SetAllPoints()
    f.back:SetColorTexture(0, 0, 0, 1)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", 2, -2)
    f.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.cd:SetAllPoints(f.icon)
    pcall(f.cd.SetReverse, f.cd, true)
    pcall(f.cd.SetDrawEdge, f.cd, false)
    pcall(f.cd.SetDrawBling, f.cd, false)
    pcall(f.cd.SetHideCountdownNumbers, f.cd, true)
    pcall(f.cd.SetSwipeColor, f.cd, 0, 0, 0, 0.6)
    f.top = CreateFrame("Frame", nil, f)   -- (the words over the sweep)
    f.top:SetAllPoints(f)
    f.top:SetFrameLevel((f.cd:GetFrameLevel() or 1) + 2)
    f.time = f.top:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    ns.BarFont(f.time, "GameFontHighlightLarge", true)
    f.time:SetPoint("CENTER", f, "CENTER", 1, 0)
    f.name = f.top:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ns.BarFont(f.name, "GameFontHighlightSmall", true)
    f.name:SetPoint("TOP", f, "BOTTOM", 0, -3)
    return f
end
local function Words(f)   -- (its name and seconds, each if wanted; the game may have locked its own)
    pcall(f.name.SetShown, f.name, db().sealName ~= false)
    pcall(f.time.SetShown, f.time, db().sealTime ~= false)
end

-- one of the game's buttons, dressed once: it draws the seal's picture, time and name in WatchX's parts
local function Dress(b)
    if b.wxSeal then return end
    b.wxSeal = true
    pcall(b.EnableMouse, b, false)
    pcall(b.SetSize, b, SIZE, SIZE)
    local f = Face(b)
    if b.SetIcon then pcall(b.SetIcon, b, f.icon) end
    if b.SetDurationCooldown then pcall(b.SetDurationCooldown, b, f.cd) end
    if b.SetDurationText then
        local ok = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and pcall(function()
            local fmt = C_StringUtil.CreateNumericRuleFormatter()
            fmt:AddBreakpoint({ threshold = 0, step = 1, rounding = Enum.NumericRuleFormatRounding.Up, format = "%.0f" })
            b:SetDurationText(f.time, { textFormatter = fmt })
        end)
        if not ok then pcall(b.SetDurationText, b, f.time) end
    end
    if b.SetSpellName then pcall(b.SetSpellName, b, f.name) end
    S.faces[#S.faces + 1] = f
    Words(f)
end
-- the game's container (made out of a fight only): your helpful buffs, only the seals. S.box: false – it can't be had
local function Box()
    if S.box ~= nil or InCombatLockdown() then return end
    S.box = false
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then pcall(load, "Blizzard_AuraContainer") end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, fr, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" or type(c.AddAuraGroup) ~= "function" then
        ns.Log("seals", "no container", tostring(c))
        return
    end
    pcall(c.SetUnit, c, "player")
    if CustomAuraContainerAuraProcessingPolicy then
        pcall(c.SetAuraProcessingPolicy, c, CustomAuraContainerAuraProcessingPolicy.None)
    end
    pcall(c.SetEnabled, c, true)
    local okG, err = pcall(c.AddAuraGroup, c, GROUP, "HELPFUL", {
        maxFrameCount = 2, candidateFilters = { includeSpellIDs = S.IDS },
        initializeFrame = function(b) ns.Safe("seals", Dress, b) end,
    })
    if not okG then
        ns.Log("seals", "no group", tostring(err))
        pcall(c.Hide, c)
        return
    end
    local AU = AnchorUtil
    if AU and AU.FlowLayoutAxis and AU.FlowDirection then
        pcall(function()
            c:SetFlowLayoutAxis(AU.FlowLayoutAxis.Horizontal)
            c:SetFlowLayoutAnchorPoint("TOPLEFT")
            c:SetFlowLayoutGrowthDirection(AU.FlowDirection.Right, AU.FlowDirection.Down)
        end)
    end
    pcall(c.SetAuraGroupLayout, c, GROUP, { elementWidth = SIZE, elementHeight = SIZE, elementSpacing = 6, lineSpacing = 6 })
    pcall(c.SetAuraGroupEnabled, c, GROUP, true)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", fr, "TOPLEFT", 0, 0)
    pcall(c.SetFrameLevel, c, (fr:GetFrameLevel() or 1) + 10)   -- (over "No seal")
    pcall(c.Show, c)
    S.box = c
end

local function Build()
    fr = CreateFrame("Frame", "WatchXSeals", UIParent)
    fr:SetSize(SIZE, SIZE)
    fr:SetFrameStrata("MEDIUM")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(K.ClampScale(db().sealScale))
    K.LoadPoint(fr, "sealPoint", { "CENTER", "CENTER", -170, -170 })
    S.faces = {}
    -- "No seal": a grey seal in a red rim. Its words are on the icon, so a seal over it hides all of it
    local n = CreateFrame("Frame", nil, fr)
    n:SetAllPoints(fr)
    n:SetFrameLevel((fr:GetFrameLevel() or 1) + 1)
    n.back = n:CreateTexture(nil, "BACKGROUND")
    n.back:SetAllPoints()
    n.back:SetColorTexture(0.85, 0.12, 0.1, 1)
    n.icon = n:CreateTexture(nil, "ARTWORK")
    n.icon:SetPoint("TOPLEFT", 2, -2)
    n.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    n.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    n.icon:SetTexture(FALLBACK)
    n.icon:SetDesaturated(true)
    n.icon:SetVertexColor(0.45, 0.45, 0.45)
    n.text = n:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ns.BarFont(n.text, "GameFontHighlightSmall", true)
    n.text:SetPoint("CENTER", n, "CENTER", 0, 0)
    n.text:SetText("No\nseal")
    n.text:SetTextColor(1, 0.4, 0.35)
    n:Hide()
    fr.none = n
    -- WatchX's own icon: the example (unlocked, the page open), and the seal itself where the game's container can't be had
    local o = CreateFrame("Frame", nil, fr)
    o:SetAllPoints(fr)
    o:SetFrameLevel((fr:GetFrameLevel() or 1) + 30)
    o.face = Face(o)
    S.faces[1] = o.face
    o:Hide()
    fr.own = o
    fr:RegisterForDrag("LeftButton")
    ns.MoveHover(fr)
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "sealPoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        K.Rescale(self, "sealScale", delta)
        K.SavePoint(self, "sealPoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)
    fr:EnableMouseWheel(false)
end

-- without the game's container: the seal on you as far as WatchX can read it. nil: none, or not known
local function Read()
    local A = C_UnitAuras
    if not (A and A.GetPlayerAuraBySpellID) then return nil end
    for id in pairs(S.IDS) do
        local ok, a = pcall(A.GetPlayerAuraBySpellID, id)
        a = ok and type(a) == "table" and a or nil
        local h = not a and ns.AuraHeld and ns.AuraHeld("player", id, 35)
        if a or h then
            return id, tonumber(Plain(a and a.expirationTime or h and h.ends)), tonumber(Plain(a and a.duration)) or 30
        end
    end
end
local function ShowOwn(id, ends, dur)
    local f = fr.own.face
    local get, nameOf = C_Spell and C_Spell.GetSpellTexture, C_Spell and C_Spell.GetSpellName
    local ok, tex = pcall(get or GetSpellTexture, id)
    f.icon:SetTexture(ok and Plain(tex) or FALLBACK)
    local okN, n = pcall(nameOf or GetSpellInfo, id)
    f.name:SetText(okN and Plain(n) or "Seal")
    local left = ends and ends > 0 and ends - GetTime()
    if left and left > 0 then
        f.cd:Show()
        f.cd:SetCooldown(ends - dur, dur)
        f.time:SetText(tostring(math.ceil(left)))
    else
        f.cd:Hide()
        f.time:SetText("")
    end
    fr.own:Show()
end
function S.Update()
    if not On() then
        if fr then
            fr.none:Hide(); fr.own:Hide()
            if S.box then pcall(S.box.SetAlpha, S.box, 0) end
        end
        if S.ticker then S.ticker:Cancel(); S.ticker = nil end   -- (off: nothing left to count)
        return
    end
    if not fr then Build() end
    Box()
    for _, f in ipairs(S.faces) do Words(f) end
    local fight = S.fight
    if fight == nil then fight = InCombatLockdown() end
    local show = fight or db().sealFight ~= true   -- (Only in a fight: nothing out of one)
    if S.box then pcall(S.box.SetAlpha, S.box, show and 1 or 0) end
    if Sample() then
        fr.none:Hide()
        if not (S.sampleEnds and S.sampleEnds > GetTime()) then S.sampleEnds = GetTime() + 24 end
        ShowOwn(20375, S.sampleEnds, 30)
    else
        S.sampleEnds = nil
        local id, ends, dur
        if not S.box and show then id, ends, dur = Read() end
        if id then ShowOwn(id, ends, dur) else fr.own:Hide() end
        -- (no container, in a fight: the game won't say for sure that there's none – then nothing is claimed)
        fr.none:SetShown(fight and db().sealNone ~= false and S.box and true or false)
    end
    -- its seconds, twice a second, only while WatchX's own icon is up (the game counts its own)
    if fr.own:IsShown() and not S.ticker and C_Timer and C_Timer.NewTicker then
        S.ticker = C_Timer.NewTicker(0.5, function() ns.Safe("seals", S.Update) end)
    elseif not fr.own:IsShown() and S.ticker then
        S.ticker:Cancel(); S.ticker = nil
    end
end
function S.Set(v) db().seals = v and true or false; ns.Safe("seals", S.Update) end
function ns.SealMove(on)
    if on then
        if not On() then return end
        S.Update()
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or K.MakeLabel("WatchXSealsLabel")
        label:Set(fr, Title())
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        S.Update()
    end
end

function ns.InitSeals()
    if S.ev or not Paladin() then return end
    S.ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do S.ev:RegisterEvent(e) end
    if S.ev.RegisterUnitEvent then pcall(S.ev.RegisterUnitEvent, S.ev, "UNIT_AURA", "player") end
    S.ev:SetScript("OnEvent", function(_, e)
        if e == "UNIT_AURA" and S.box then return end   -- (the game draws it: nothing to look at)
        if e == "PLAYER_REGEN_DISABLED" then S.fight = true
        elseif e == "PLAYER_REGEN_ENABLED" then S.fight = false
        elseif e == "PLAYER_ENTERING_WORLD" then S.fight = nil end
        ns.Safe("seals", S.Update)
    end)
    ns.Safe("seals", S.Update)
end

-- ---------------------------------------------------------------- its settings page
function ns.BuildSealSettings()
    if not Paladin() then return end
    local page = CreateFrame("Frame", "WatchXSealOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Seals")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("The seal you have on. While it's on, this page shows a preview")
    local y, refresh = -50, {}
    local function changed()
        S.Update()
        for _, fn in ipairs(refresh) do fn() end
    end
    local function heading(text)
        y = y - 8
        ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    local function check(lab, hint, key, off)   -- (off: not on to start)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, lab, hint)
        cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; changed() end)
        refresh[#refresh + 1] = function() if off then cb:SetChecked(db()[key] == true) else cb:SetChecked(db()[key] ~= false) end end
        y = y - rowH
    end
    heading("SHOW")
    check("Seal icon", "The seal on you as an icon with the seconds left", "seals")
    check("Only in a fight", "Hides the seal icon when you're out of a fight", "sealFight", true)
    check("Warn when you have none", "A grey icon with No seal on it in a fight", "sealNone")
    check("Seconds left", "The number on the icon. Off, the dark sweep still shows how it runs out", "sealTime")
    check("Its name", "The seal's name under the icon", "sealName")
    heading("SIZE")
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Size", "Or scroll on it while bars are unlocked", 108)
        local function get() return tonumber(db().sealScale) or 1 end
        local st = ns.Stepper(page, function(d)
            db().sealScale = math.floor(math.max(0.6, math.min(3, get() + d * 0.1)) * 100 + 0.5) / 100
            if fr then fr:SetScale(K.ClampScale(db().sealScale)) end
            changed()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() st.val:SetText(K.Pct(get())) end
        y = y - rowH
    end
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Position", "Move it with Unlock bars at the top", 110)
        local b = K.Button(page, "Put it back", 110, 26, function()
            db().sealPoint = nil
            if fr then K.LoadPoint(fr, "sealPoint", { "CENTER", "CENTER", -170, -170 }) end
        end)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end
    page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; S.preview = true; S.Update() end)
    page:SetScript("OnHide", function() S.preview = nil; S.Update() end)
    page.contentH = -y + 40
    ns.AddTab("seals", page, true)
end
