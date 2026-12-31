-- WatchX – Potion alert: an enemy drinks one of the important ones (Free Action, Living Action, Invulnerability – your
-- "glow" list, Settings > Nameplates), and it's big mid-screen: its icon, its name, who drank it.
-- And on their nameplate, where Potions they drink go: the short buffs on them. In a battleground the game hides enemies' buffs from addons,
-- so WatchX can't say FREE ACTION there – but the game draws them itself, in its AuraContainer. On an enemy it won't
-- pick a buff by its spell, only by its sort: magic, 30 seconds at most, and not one of those it shows on raid frames
-- in a fight (heals over time). So the potions are there, and a few others like Blessing of Freedom. (The potion's
-- sound there: PlateBox.lua.)
local _, ns = ...
local PA = {}
ns.PotionAlerts = PA
local K = ns.Kit
local Plain = ns.Plain
local function db() return ns.db end
local GROUP, MAX_SECS, PALADIN_SECS = "wxshort", 30, 16

function PA.On() local d = db() return d ~= nil and d.potionAlert ~= false end
function PA.PlateOn() local d = db() return d ~= nil and d.potionPlate ~= false end
function PA.WhoOn() local d = db() return d ~= nil and d.potionWho == true end   -- (who used it, over the icon; the plate says whose it is)
function PA.Size() local d = db() return math.max(14, math.min(80, d and tonumber(d.potionPlateSize) or 24)) end

local fr, label
local function Title() return "|cffffd100Potion alert|r · drag to move · wheel: size (" .. K.Pct(fr:GetScale()) .. ")" end
local function Build()
    if fr then return fr end
    fr = CreateFrame("Frame", "WatchXPotionAlert", UIParent)
    fr:SetSize(320, 56)
    fr:SetFrameStrata("HIGH")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(K.ClampScale(db().potionScale))
    K.LoadPoint(fr, "potionPoint", { "CENTER", "CENTER", 0, 270 })
    local b = CreateFrame("Frame", nil, fr)
    b:SetAllPoints(fr)
    fr.ban = b
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(48, 48)
    b.icon:SetPoint("LEFT", b, "LEFT", 4, 0)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.title = b:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    local f = b.title:GetFont()
    if f then b.title:SetFont(f, 28, "THICKOUTLINE") end
    b.title:SetTextColor(1, 0.82, 0)
    b.title:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 10, -2)
    b.who = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f = b.who:GetFont()
    if f then b.who:SetFont(f, 16, "OUTLINE") end
    b.who:SetPoint("TOPLEFT", b.title, "BOTTOMLEFT", 0, -3)
    local ag = b:CreateAnimationGroup()
    local a0 = ag:CreateAnimation("Alpha"); a0:SetFromAlpha(0); a0:SetToAlpha(1); a0:SetDuration(0.12); a0:SetOrder(1)
    local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(1); a1:SetToAlpha(0); a1:SetDuration(0.6); a1:SetStartDelay(2.6); a1:SetOrder(2)
    ag:SetScript("OnFinished", function() if not fr.moving then b:Hide(); PA.Shown() end end)
    b.anim = ag
    b:Hide()
    fr:RegisterForDrag("LeftButton")
    ns.MoveHover(fr)
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "potionPoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        K.Rescale(self, "potionScale", delta)
        K.SavePoint(self, "potionPoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)
    fr:Hide()
    return fr
end
-- there while the alert is, or it's being moved
function PA.Shown()
    if fr then fr:SetShown((fr.moving or fr.ban:IsShown()) and true or false) end
end
local function Fill(title, icon, who, class, secs)
    local b = fr.ban
    b.icon:SetTexture(icon or "Interface\\Icons\\INV_Potion_04")
    b.title:SetText(title:upper())
    b.who:SetText(who .. (secs and ("  |cffffffff" .. secs .. " s|r") or ""))
    b.who:SetTextColor(K.ClassColor(class))
end
-- e: who (their Enemies list entry), p: the potion { label, spell, untilT }; nil: a test
function PA.Show(e, p)
    if ns.IsMoving() or (e and not PA.On()) then return end
    Build()
    if e then
        local tex = C_Spell and C_Spell.GetSpellTexture
        local ok, icon = false, nil
        if tex then ok, icon = pcall(tex, p.spell) end
        Fill(p.label, ok and Plain(icon) or nil, e.name or "?", e.class, math.max(1, math.ceil(p.untilT - GetTime())))
    else
        Fill("Free Action", nil, "Vexmor Ashblade", "ROGUE", 30)
        ns.AlertSound("potion")
    end
    fr.ban.anim:Stop()
    fr.ban:SetAlpha(1)
    fr.ban:Show()
    fr.ban.anim:Play()
    PA.Shown()
end

-- ---------------------------------------------------------------- their short buffs, on the nameplate
-- As PlateBox.lua's containers: one for each nameplate an enemy player has had, made out of a fight (in one, a ready
-- one moved onto the plate), pointed at the plate's unit each time it comes up. The game fills and draws it.
local boxes, spares = {}, {}   -- nameplate -> its container
PA.boxes, PA.spares = boxes, spares
local SPARES = 6
-- one line of text the game writes on its button (WatchX can't read it): who used it
local function Line(b, y, size)
    local t = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    local f = t:GetFont()
    if f then t:SetFont(f, size, "OUTLINE") end
    t:SetPoint("BOTTOM", b, "TOP", 0, y)
    t:SetWidth(54)
    if t.SetWordWrap then t:SetWordWrap(false) end
    return t
end
-- The groups, as near your own ticks as the game lets them be. It won't pick an enemy's buff by its spell, but it has
-- its own marks on spells (important, a big defensive, an external one) and says which each spell has. So one group
-- for each set of marks the ones you've ticked have, no longer than the longest of them; what's marked otherwise or
-- lasts longer stays out.
-- A group with none of those marks is an open one: every short magic buff fits (seen in game: a priest's Renew, Power
-- Word: Shield, Focused Casting all at once). So it shows one buff, the one with the longest left, and only on the
-- classes with few such buffs of their own.
local OPEN = { WARRIOR = true, ROGUE = true, HUNTER = true, PALADIN = true }
local SHORT = { { 6615, "Free Action", 30 }, { 24364, "Living Action", 5 }, { 3169, "Invulnerability", 6 }, { 2379, "Swiftness", 15 },
    { 11359, "Restorative", 30 }, { 17528, "Mighty Rage", 20 }, { 1044, "Blessing of Freedom", 16, buff = true } }   -- (Freedom: with its talent)
local function Ticked(b)
    if b.buff then return ns.PlateLayout.On() and ns.PlateLayout.Wanted(b[2]) end
    return ns.PotionGlows(b[2])
end
local function Marks(id)
    local function Is(fn)
        if not fn then return false end
        local ok, v = pcall(fn, id)
        return ok and Plain(v) == true
    end
    local C, U = C_Spell or {}, C_UnitAuras or {}
    return Is(C.IsSpellImportant), Is(U.AuraIsBigDefensive), Is(C.IsExternalDefensive)
end
-- { { filter, longest } … }, and a key that changes with them
function PA.Filters()
    local F = AuraUtil and AuraUtil.AuraFilters or {}
    local base = "HELPFUL"
    if type(F.RaidInCombat) == "string" then base = base .. "|!" .. F.RaidInCombat end
    local out, seen, key = {}, {}, {}
    for _, b in ipairs(SHORT) do
        if Ticked(b) then
            local is, s = { Marks(b[1]) }, base
            for i, f in ipairs({ "Important", "BigDefensive", "ExternalDefensive" }) do
                if type(F[f]) == "string" then s = s .. (is[i] and "|" or "|!") .. F[f] end
            end
            if not seen[s] then seen[s] = { filter = s, secs = 0, open = not (is[1] or is[2] or is[3]) }; out[#out + 1] = seen[s] end
            seen[s].secs = math.max(seen[s].secs, b[3])
        end
    end
    for _, g in ipairs(out) do key[#key + 1] = g.filter .. ":" .. g.secs end
    key = table.concat(key, " ")
    if key ~= PA.told and ns.Log then PA.told = key; ns.Log("potions", "the game's buffs on nameplates", key ~= "" and key or "none ticked") end
    return out, key .. (PA.WhoOn() and " who" or "")
end
local function Make(parent)
    local PB = ns.PlateBox
    if PA.failed or InCombatLockdown() or not (PB and PB.Ready()) then return nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" or type(c.AddAuraGroup) ~= "function" then
        PA.failed = ok and "no aura groups" or tostring(c)
        return nil
    end
    local who = PA.WhoOn()
    c.wxWho = who
    pcall(c.Hide, c)   -- (its groups first: the game keeps its first read)
    if CustomAuraContainerAuraProcessingPolicy then pcall(c.SetAuraProcessingPolicy, c, CustomAuraContainerAuraProcessingPolicy.None) end
    pcall(c.SetEnabled, c, true)
    c.wxGroups = {}   -- (wxGroups: { its key, the longest it lets in, an open one })
    local err
    local filters, set = PA.Filters()
    c.wxKey = set
    for i, g in ipairs(filters) do
        local key = GROUP .. i
        local M, D = AuraContainerSortMethod, AuraContainerSortDirection
        local okG, e = pcall(c.AddAuraGroup, c, key, g.filter, {
            maxFrameCount = g.open and 1 or 3,
            sortMethod = g.open and M and D and M.ExpirationOnly or nil,   -- (the longest left first)
            sortDirection = g.open and M and D and M.ExpirationOnly and D.Reverse or nil,
            candidateFilters = { maxDuration = g.secs, includeDispelTypes = { Magic = true } },
            initializeFrame = function(b) ns.Safe("potion alert", function()
                PB.Dress(b)
                if not b.wxCd then return end
                b.wxEdge:SetColorTexture(1, 0.82, 0, 1)   -- (gold, as a potion that glows)
                if b.wxCd.SetCountdownFont then pcall(b.wxCd.SetCountdownFont, b.wxCd, "NumberFontNormalHuge") end
                if not who then return end
                -- (all of it now: once buffs are hidden the game lets no addon touch its buttons)
                if b.SetCasterName then pcall(b.SetCasterName, b, Line(b, 2, 11), { useClassColors = true }) end
            end) end,
        })
        if okG then c.wxGroups[#c.wxGroups + 1] = { key, g.secs, g.open } else err = e end
    end
    if err and #c.wxGroups == 0 then PA.failed = tostring(err) return nil end
    return c
end
local function BarOf(plate) return ns.TargetBuffs and ns.TargetBuffs.BarOf and ns.TargetBuffs.BarOf(plate) or nil end
-- where WatchX's own potion icons go (Settings > Nameplates, the drawn nameplate): in their row, standing on its foot,
-- from the plate's own health bar (from its top, with the bar as wide as it's drawn, they stood too far out)
local function Place(c, plate)
    local PL, base = ns.PlateLayout, ns.PlateBox.BASE   -- (the buttons' own size: the container scaled to yours)
    local L = PL.Get("pots")
    local k = PA.Size() / base
    local gap = c.wxWho and 24 or 4   -- (side by side; with the names room for a short one)
    for _, g in ipairs(c.wxGroups) do
        pcall(c.SetAuraGroupLayout, c, g[1], { elementWidth = base, elementHeight = base, elementSpacing = gap, lineSpacing = 4 })
    end
    local px, py = PL.PointXY(L.p)
    local x, y = px + L.x, py - PL.BAR_TOP - PL.BAR_H / 2 + L.y - L.s / 2
    local bar, on, point = BarOf(plate), plate, "TOP"
    c.wxBar = bar
    if bar then on, point, x, y = bar, L.p, L.x, L.y - L.s / 2 end
    pcall(function()
        c:SetFrameLevel((plate:GetFrameLevel() or 0) + 30)
        c:SetScale(k)
        c:ClearAllPoints()   -- (as wide as its icons, so it grows as the potions do)
        if L.g == "l" then c:SetPoint("BOTTOMRIGHT", on, point, (x + L.s / 2) / k, y / k)
        elseif L.g == "r" then c:SetPoint("BOTTOMLEFT", on, point, (x - L.s / 2) / k, y / k)
        else c:SetPoint("BOTTOM", on, point, x / k, y / k) end
    end)
    c.wxVer = PL.ver
end
-- out in the world WatchX sees the potions itself and its own icons stand there: then not these too
local function Wanted()
    if not PA.PlateOn() then return false end
    local d, kind = db(), IsInInstance and select(2, IsInInstance())
    if kind == "pvp" or kind == "arena" then return true end
    return not (d.plateIcons and d.platePotions ~= false)
end
-- a paladin's seals are magic and last 30 seconds as Free Action does, and one is always up: on them only the shorter
-- ones, no longer than Blessing of Freedom (their Free Action is heard all the same), and two of them, as Vengeance is
-- short and magic too and would push Freedom out. The game can hide a class in a battleground: then by their name on
-- the scoreboard, and tried again when that comes in ("?" till then: no open group). True when it's set so.
local function LongestFor(c, unit)
    local key, _, first = ns.PlayerKey(unit)
    local class = ns.ClassOf(unit, key, first) or "?"
    -- (a paladin's Freedom stands big among the buffs on them, the long one too: PlateBox.lua – then not here as well)
    local PB = ns.PlateBox
    local there = class == "PALADIN" and PB ~= nil and PB.On() and PB.ShortOn()
    if c.wxClass == class and c.wxThere == there then return true end
    local most = class == "PALADIN" and PALADIN_SECS or MAX_SECS
    for _, g in ipairs(c.wxGroups) do
        local secs = (g[3] and (there or not OPEN[class])) and 0 or math.min(most, g[2])   -- (0: the game lets none in)
        if not pcall(c.SetAuraGroupCandidateFilters, c, g[1], { maxDuration = secs, includeDispelTypes = { Magic = true } }) then
            c.wxClass = nil
            return false
        end
        if g[3] and c.SetAuraGroupMaxFrameCount then pcall(c.SetAuraGroupMaxFrameCount, c, g[1], class == "PALADIN" and 2 or 1) end
    end
    c.wxClass, c.wxThere = class, there
    return true
end
-- a nameplate up on someone: an enemy player's shows theirs (hidden and shown again: the game reads them afresh)
function PA.Plate(unit, now)
    if type(unit) ~= "string" or not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" or (plate.IsForbidden and plate:IsForbidden()) then return end
    local foe = Wanted() and Plain(UnitIsPlayer(unit)) == true and ns.IsHostilePlayer(unit) and true or false
    local c = boxes[plate]
    if not c and foe then
        if InCombatLockdown() then
            c = table.remove(spares)
            if not (c and pcall(c.SetParent, c, plate)) then return end   -- (none ready: its own after the fight)
        elseif not now then   -- (one a frame: PlateBox.lua)
            ns.PlateBox.Soon("potions", plate, function() end, PA.Plate)
            return
        else
            c = Make(plate)
            if not c then return end
        end
        boxes[plate] = c
        Place(c, plate)
    end
    if not c then return end
    pcall(c.Hide, c)
    if foe then
        if c.wxVer ~= ns.PlateLayout.ver or c.wxBar ~= BarOf(plate) then Place(c, plate) end   -- (the potions moved since)
        pcall(c.SetUnit, c, unit)
        c.wxUnit = unit
        if LongestFor(c, unit) then pcall(c.Show, c) end
    end
end
-- the scoreboard came in: the plates up on someone whose class wasn't known, asked again (in a fight too)
function PA.Classes()
    for _, c in pairs(boxes) do
        if c.wxClass == "?" and c.wxUnit and c:IsShown() then PA.Plate(c.wxUnit) end
    end
end
-- out of a fight: ready ones made, all placed again, and the plates that are up looked at
function PA.Sync()
    if InCombatLockdown() then return end
    -- your ticks changed, or the names on or off: new ones (a container's groups and buttons are settled when it's made)
    local _, set = PA.Filters()
    for plate, c in pairs(boxes) do if c.wxKey ~= set then pcall(c.Hide, c); boxes[plate] = nil end end
    for i = #spares, 1, -1 do if spares[i].wxKey ~= set then table.remove(spares, i) end end
    local kind = IsInInstance and select(2, IsInInstance())
    if Wanted() and kind ~= "party" and kind ~= "raid" then
        ns.PlateBox.Fill("potion spare", spares, SPARES, Make)
    end
    for plate, c in pairs(boxes) do Place(c, plate) end
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return end
    for _, plate in ipairs(plates) do
        local u = plate.namePlateUnitToken or (type(plate.UnitFrame) == "table" and plate.UnitFrame.unit)
        if type(u) == "string" then PA.Plate(u) end
    end
end

function PA.Move(on)
    if on then
        if not PA.On() then return end
        Build()
        fr.ban.anim:Stop()
        Fill("Potion alert", nil, "where it shows", "ROGUE")
        fr.moving = true
        fr.ban:SetAlpha(1)
        fr.ban:Show()
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or K.MakeLabel("WatchXPotionAlertLabel")
        label:Set(fr, Title())
    elseif fr and fr.moving then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr.moving = nil
        fr.ban:Hide()
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
    end
    PA.Shown()
end
-- a switch on the page changed
function PA.Changed()
    ns.Safe("potion alert", PA.Sync)
    if ns.PlateBox then ns.PlateBox.Changed() end   -- (the sound in battlegrounds)
end

-- ---------------------------------------------------------------- which potions (Settings > Nameplates)
-- Every potion WatchX knows and yours, ticked or not: a ticked one gets the glow, the sound and the alert, and comes
-- first on the nameplate. { its name, its item (for the icon) }, the ones that matter most in PvP first.
local PICKS = { { "Free Action", 5634 }, { "Living Action", 20008 }, { "Invulnerability", 3387 }, { "Restorative", 9030 },
    { "Swiftness", 2459 }, { "Invisibility", 9172 }, { "Lesser Invisibility", 3823 }, { "Mighty Rage", 13442 },
    { "Great Rage", 5633 }, { "Rage", 5631 }, { "Healing Potion", 13446 }, { "Mana Potion", 13444 },
    { "Purification", 13462 }, { "Magic Resistance", 9036 }, { "Fire Protection", 13457 }, { "Frost Protection", 13456 },
    { "Nature Protection", 13458 }, { "Shadow Protection", 13459 }, { "Arcane Protection", 13461 } }
local function PickList()
    local out, seen = {}, {}
    for _, p in ipairs(PICKS) do out[#out + 1] = p; seen[p[1]:lower()] = true end
    for _, n in ipairs(ns.PotionLabels()) do if not seen[n:lower()] then out[#out + 1] = { n, mine = true } end end
    return out
end
-- one the game can play a sound for in a battleground: it has a buff whose spell ID WatchX knows
local function HeardInBG(label)
    for _, spell in pairs(ns.POTION_IDS or {}) do
        if ns.POTIONS[spell] and ns.POTIONS[spell][1] == label then return true end
    end
    return false
end
-- the ticks, three a row; returns their height and a function that paints them as they are (there's room for a few of
-- yours: more than that show after a /reload)
function PA.BuildPicks(parent, x, y)
    local COLS, COLW, ROW = 3, 192, 24
    local rows = math.max(8, math.ceil(#PickList() / COLS))
    local cells = {}
    for i = 1, rows * COLS do
        local cb = ns.CheckBox(parent)
        cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x + ((i - 1) % COLS) * COLW, y - math.floor((i - 1) / COLS) * ROW)
        local icon = parent:CreateTexture(nil, "ARTWORK")
        icon:SetSize(18, 18)
        icon:SetPoint("LEFT", cb, "RIGHT", 2, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local t = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t:SetPoint("LEFT", icon, "RIGHT", 5, 0)
        cb:SetScript("OnClick", function(self) ns.PickPotion(self.label, self:GetChecked() and true or false) end)
        cb:HookScript("OnEnter", function(self)
            ns.Kit.Tip(self, self.label, HeardInBG(self.label) and "Ticked, it gets the glow, the sound and the big alert"
                or "Ticked, it gets the glow, the sound and the big alert. Not in battlegrounds, the game can't play a sound for this one there")
        end)
        cb:HookScript("OnLeave", GameTooltip_Hide)
        cells[i] = { cb = cb, icon = icon, t = t }
    end
    local function paint()
        local list = PickList()
        PA.picks = {}
        for i, c in ipairs(cells) do
            local p = list[i]
            c.cb:SetShown(p ~= nil); c.icon:SetShown(p ~= nil); c.t:SetShown(p ~= nil)
            if p then
                c.cb.label = p[1]
                c.cb:SetChecked(ns.PotionGlows(p[1]))
                c.t:SetText(p[1])
                local get = C_Item and C_Item.GetItemIconByID
                local ok, tex = false, nil
                if get and p[2] then ok, tex = pcall(get, p[2]) end
                c.icon:SetTexture(ok and tex or "Interface\\Icons\\INV_Potion_04")
                PA.picks[p[1]] = c.cb
            end
        end
    end
    paint()
    return rows * ROW, paint
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_SCORE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, unit)
    if not ns.db then return end
    if event == "NAME_PLATE_UNIT_ADDED" then
        if PA.PlateOn() or next(boxes) ~= nil then ns.Safe("potion alert", PA.Plate, unit) end
    elseif event == "PLAYER_REGEN_ENABLED" then ns.Safe("potion alert", PA.Sync)
    elseif event == "UPDATE_BATTLEFIELD_SCORE" then ns.Safe("potion alert", PA.Classes)
    elseif C_Timer and C_Timer.After then C_Timer.After(1, function() ns.Safe("potion alert", PA.Sync) end) end
end)

-- ---------------------------------------------------------------- an enemy's Grounding Totem
-- It takes the next spell cast at them. Its icon and GROUNDING mid-screen while it's up: seen by the totem's own
-- nameplate (there till the plate goes: used up, killed or too far away), and by the shaman's cast. With no nameplate
-- on the totem WatchX can't see when it goes, so the cast alone shows it a few seconds.
local G = { up = {}, SPELL = 8177, NPC = 5925, CAST_SECS = 8 }   -- (up: the totems' nameplates now)
ns.Grounding = G
ns.SOUND_DEFAULTS = ns.SOUND_DEFAULTS or {}
ns.SOUND_DEFAULTS.grounding = "alarm1"
local TOTEM_CVAR = "nameplateShowEnemyTotems"
function G.On() local d = db() return d ~= nil and d.grounding ~= false end
function G.PlatesOn() return GetCVar ~= nil and Plain(GetCVar(TOTEM_CVAR)) == "1" end
function G.SetPlates(on)
    if InCombatLockdown() then ns.Print("Nameplates can't be changed in a fight. Try again after it.") return end
    pcall(SetCVar, TOTEM_CVAR, on and "1" or "0")
end
local gf, gLabel
local function GTitle() return "|cffffd100Grounding Totem|r · drag to move · wheel: size (" .. K.Pct(gf:GetScale()) .. ")" end
local function GBuild()
    if gf then return end
    gf = CreateFrame("Frame", "WatchXGrounding", UIParent)
    gf:SetSize(270, 56)
    gf:SetFrameStrata("HIGH")
    gf:SetClampedToScreen(true)
    gf:SetMovable(true)
    gf:SetScale(K.ClampScale(db().groundingScale))
    K.LoadPoint(gf, "groundingPoint", { "CENTER", "CENTER", 0, 200 })
    gf.icon = gf:CreateTexture(nil, "ARTWORK")
    gf.icon:SetSize(48, 48)
    gf.icon:SetPoint("LEFT", gf, "LEFT", 4, 0)
    gf.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local ok, tex = false, nil
    if C_Spell and C_Spell.GetSpellTexture then ok, tex = pcall(C_Spell.GetSpellTexture, G.SPELL) end
    gf.icon:SetTexture(ok and Plain(tex) or "Interface\\Icons\\Spell_Nature_GroundingTotem")
    gf.title = gf:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    local f = gf.title:GetFont()
    if f then gf.title:SetFont(f, 28, "THICKOUTLINE") end
    gf.title:SetTextColor(0.35, 0.75, 1)
    gf.title:SetPoint("TOPLEFT", gf.icon, "TOPRIGHT", 10, -2)
    gf.title:SetText("GROUNDING")
    gf.sub = gf:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f = gf.sub:GetFont()
    if f then gf.sub:SetFont(f, 16, "OUTLINE") end
    gf.sub:SetPoint("TOPLEFT", gf.title, "BOTTOMLEFT", 0, -3)
    local ag = gf.icon:CreateAnimationGroup()   -- (the icon pulses while it's up)
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(1); a:SetToAlpha(0.45); a:SetDuration(0.45)
    gf.pulse = ag
    gf:RegisterForDrag("LeftButton")
    ns.MoveHover(gf)
    gf:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    gf:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "groundingPoint")
    end)
    gf:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        K.Rescale(self, "groundingScale", delta)
        K.SavePoint(self, "groundingPoint")
        if gLabel then gLabel:Set(self, GTitle()) end
    end)
    gf:EnableMouse(false)
    gf:Hide()
end
-- as things are now: shown or gone (a sound as it comes up)
function G.Paint()
    if gf and gf.moving then return end
    local now = GetTime()
    local test = G.testT ~= nil and G.testT > now
    local live = G.On() and (next(G.up) ~= nil or (G.castT ~= nil and G.castT > now))
    if not (live or test) then
        if gf and gf:IsShown() then gf.pulse:Stop(); gf:Hide() end
        return
    end
    GBuild()
    gf.sub:SetText(G.by and ("from " .. G.by) or "takes your next spell")
    if gf:IsShown() then return end
    gf:Show()
    gf.pulse:Play()
    if now - (G.soundAt or -99) > 1.5 then G.soundAt = now; ns.AlertSound("grounding") end
end
local function Enemy(unit)
    local can = UnitCanAttack and Plain(UnitCanAttack("player", unit))
    if can ~= nil then return can == true end
    return Plain(UnitIsFriend and UnitIsFriend("player", unit)) == false   -- (hidden too: not said)
end
local function IsTotem(unit)
    local g = Plain(UnitGUID(unit))
    if type(g) == "string" and tonumber(g:match("^Creature%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) == G.NPC then return true end
    local n = Plain((UnitName(unit)))
    if type(n) ~= "string" then return false end
    if not G.name and C_Spell and C_Spell.GetSpellName then   -- (its name in the game's language)
        local ok, s = pcall(C_Spell.GetSpellName, G.SPELL)
        G.name = ok and Plain(s) or nil
    end
    return n == "Grounding Totem" or n == G.name
end
function G.Later(secs) C_Timer.After(secs + 0.1, function() ns.Safe("grounding totem", G.Paint) end) end
-- what the game lets WatchX read of enemy totems, pets and mobs, and of enemies' casts (/wx grounding says it)
G.seen = { plates = 0, blind = 0, casts = 0, hidden = 0 }
function G.Plate(unit)
    if type(unit) ~= "string" then return end
    G.up[unit] = nil   -- (the game uses a nameplate's name again)
    if G.On() and Plain(UnitIsPlayer(unit)) ~= true and Enemy(unit) then
        G.seen.plates = G.seen.plates + 1
        if Plain(UnitGUID(unit)) == nil and Plain((UnitName(unit))) == nil then G.seen.blind = G.seen.blind + 1 end
    end
    if G.On() and IsTotem(unit) and Enemy(unit) then G.up[unit] = true; G.last = "its nameplate" end
    G.Paint()
end
function G.Gone(unit)
    if type(unit) ~= "string" or not G.up[unit] then return end
    G.up[unit] = nil
    if next(G.up) == nil then G.castT, G.by = nil, nil end
    G.Paint()
end
-- an enemy's cast (WatchX.lua)
function G.Cast(unit, id)
    if not G.On() or not Enemy(unit) then return end
    G.seen.casts = G.seen.casts + 1
    if Plain(id) == nil then G.seen.hidden = G.seen.hidden + 1 end
    if Plain(id) ~= G.SPELL then return end
    G.by = Plain((UnitName(unit)))
    G.castT, G.last = GetTime() + G.CAST_SECS, "the shaman's cast"
    G.Paint()
    G.Later(G.CAST_SECS)
end
function G.Reset() wipe(G.up); G.castT, G.by = nil, nil; G.Paint() end
function G.Changed()
    if not G.On() then G.Reset() end
    if ns.PlateBox then ns.PlateBox.Changed() end   -- (the sound in battlegrounds)
end
-- /wx grounding: it shows for 5 seconds, and what WatchX can see
function G.Test()
    if ns.IsMoving() then return end
    G.testT = GetTime() + 5
    G.Paint()
    G.Later(5)
    ns.Print("Grounding Totem alert: " .. (G.On() and "on" or "|cffff8040off|r, see Settings > Nameplates")
        .. ". Nameplates on enemy totems: " .. (G.PlatesOn() and "on" or "|cffff8040off|r, so it only shows for a few seconds after the cast")
        .. ". Last seen by: " .. (G.last or "none yet") .. ".")
    local s = G.seen
    ns.Print(("Since you logged in the game hid who it was on %d of %d enemy totems, pets and mobs, and the spell in %d of %d enemy casts."):format(
        s.blind, s.plates, s.hidden, s.casts))
    if ns.InPvPGame() then
        ns.Print("In battlegrounds, where WatchX can't read the totem, you get only a sound, as its buff lands on an enemy with a nameplate.")
    end
end
function G.Move(on)
    if on then
        if not G.On() then return end
        GBuild()
        gf.moving = true
        gf.pulse:Stop()
        gf.sub:SetText("where it shows")
        gf:Show()
        gf:EnableMouse(true)
        gf:EnableMouseWheel(true)
        gLabel = gLabel or K.MakeLabel("WatchXGroundingLabel")
        gLabel:Set(gf, GTitle())
    elseif gf and gf.moving then
        if gf.dragging then gf.dragging = nil; gf:StopMovingOrSizing() end
        gf.moving = nil
        gf:Hide()
        gf:EnableMouse(false)
        gf:EnableMouseWheel(false)
        if gLabel then gLabel:Hide() end
        G.Paint()
    end
end
local gev = CreateFrame("Frame")
for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD" }) do pcall(gev.RegisterEvent, gev, e) end
gev:SetScript("OnEvent", function(_, event, unit)
    if not ns.db then return end
    if event == "NAME_PLATE_UNIT_ADDED" then ns.Safe("grounding totem", G.Plate, unit)
    elseif event == "NAME_PLATE_UNIT_REMOVED" then ns.Safe("grounding totem", G.Gone, unit)
    else ns.Safe("grounding totem", G.Reset) end
end)
