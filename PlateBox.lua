-- WatchX – Buffs on them, in battlegrounds and arenas: there the game hides enemy players' buffs from addons for the
-- whole game (seen in game: no Divine Shield or Ice Block on their nameplates). The game still draws them itself, in
-- its AuraContainer, as the class procs do in a fight, and puts up the buff's icon with its time left while it lasts.
-- WatchX can't see them and doesn't need to. On an enemy the game won't test a hidden buff's spell ID (its own code:
-- such a buff fails a spell ID filter there), only its own sorts of buff: big defensives (Divine Shield, Ice Block …),
-- external ones (Blessing of Protection …) and the ones it calls important. Those groups first, then one by spell ID
-- for the buffs you follow (Settings > Nameplates > Buffs on them) that the game never hides.
-- One for each of the game's nameplates, a child of the plate, made out of a fight (in one, a ready one is moved onto
-- a new plate: PB.SPARES). The game pairs its plates and unit tokens as it likes, and a token's player changes under
-- it, so each time a plate comes up its container is pointed at that unit, in a fight too, then hidden and shown: the
-- game reads a unit's buffs afresh only when its container is shown. An enemy player's plate shows it, a friend's
-- or a mob's doesn't. The game wants spell IDs, so each buff has its ranks here, checked against the game's names,
-- and those WatchX sees on enemies where the game shows their buffs are learnt.

local _, ns = ...
local PB = { boxes = {}, spares = {}, ids = nil, idsKey = nil }   -- boxes: nameplate frame -> the game's container (false: failed)
PB.SPARES = 6   -- (containers kept ready in a battleground, for plates that first come in a fight)
ns.PlateBox = PB
local Plain = ns.Plain
local GROUP = "wxbuffs"
-- The game places its buttons but gives them no size of their own (its CustomAuraButtonTemplate: 0 wide, nothing to
-- see), and once buffs are hidden it lets no addon touch them. So each is made this big, and the container scaled.
PB.BASE = 32
local function db() return ns.db end

-- every rank of each buff PlateLayout.lua knows (PL.BUFFS), by its name in the game
PB.IDS = {
    ["Blessing of Freedom"] = { 1044 }, ["Blessing of Protection"] = { 1022, 5599, 10278 },
    ["Divine Shield"] = { 642, 1020 }, ["Divine Protection"] = { 498, 5573 }, ["Blessing of Sacrifice"] = { 6940, 20729, 27147, 27148 },
    ["Ice Block"] = { 11958, 45438 }, ["Presence of Mind"] = { 12043 }, ["Arcane Power"] = { 12042 },
    Combustion = { 11129, 28682 }, ["Ice Barrier"] = { 11426, 13031, 13032, 13033, 27134, 33405 },
    ["Mana Shield"] = { 1463, 8494, 8495, 10191, 10192, 10193, 27131 },
    Evasion = { 5277, 26669 }, Sprint = { 2983, 8696, 11305 }, ["Adrenaline Rush"] = { 13750 }, ["Blade Flurry"] = { 13877 },
    ["Cold Blood"] = { 14177 },
    ["Berserker Rage"] = { 18499 }, Recklessness = { 1719 }, ["Shield Wall"] = { 871 }, Retaliation = { 20230 },
    ["Death Wish"] = { 12328 }, ["Last Stand"] = { 12975, 12976 }, ["Sweeping Strikes"] = { 12292, 12723 },
    Barkskin = { 22812 }, Innervate = { 29166 }, ["Nature's Swiftness"] = { 17116 }, Dash = { 1850, 9821, 33357 },
    ["Frenzied Regeneration"] = { 22842, 22895, 22896, 26999 },
    ["Power Infusion"] = { 10060 }, ["Fear Ward"] = { 6346 }, ["Inner Focus"] = { 14751 },
    ["Power Word: Shield"] = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901, 25217, 25218 },
    Deterrence = { 19263 }, ["Bestial Wrath"] = { 19574, 34471 }, ["Rapid Fire"] = { 3045 },
    ["Elemental Mastery"] = { 16166 }, ["Grounding Totem Effect"] = { 8178 },
    ["Shadow Ward"] = { 6229, 11739, 11740, 28610 }, Sacrifice = { 7812, 19438, 19440, 19441, 19442, 19443, 27273 },
    ["Will of the Forsaken"] = { 7744 }, Stoneform = { 20594 }, Perception = { 20600 }, Berserking = { 20554, 26296, 26297 },
    ["Blood Fury"] = { 20572, 33697, 33702 },
}

local function SpellName(id)
    local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    if not get then return nil end
    local ok, n = pcall(get, id)
    return ok and Plain(n) or nil
end
-- one WatchX saw on an enemy (where the game shows their buffs): its spell ID kept, for battlegrounds
function PB.Learn(name, id)
    id = tonumber(id)
    if type(name) ~= "string" or not id or not PB.IDS[name] then return end
    for _, k in ipairs(PB.IDS[name]) do if k == id then return end end
    local d = db()
    if not d then return end
    if type(d.plateBuffIds) ~= "table" then d.plateBuffIds = {} end
    local t = d.plateBuffIds[name]
    if type(t) ~= "table" then t = {}; d.plateBuffIds[name] = t end
    if t[id] then return end
    t[id] = true
    PB.idsKey = nil   -- (the groups told again, out of a fight)
end
-- the spell IDs of the buffs you follow: { [id] = true }, and a key that changes with them
function PB.Ids()
    local PL = ns.PlateLayout
    local set, list = {}, {}
    local learnt = type(db().plateBuffIds) == "table" and db().plateBuffIds or {}
    for name, ids in pairs(PB.IDS) do
        if PL and PL.Wanted(name) then
            local all = {}
            for _, id in ipairs(ids) do all[#all + 1] = id end
            if type(learnt[name]) == "table" then for id in pairs(learnt[name]) do all[#all + 1] = id end end
            for _, id in ipairs(all) do
                local n = SpellName(id)
                if (n == nil or n == name) and not set[id] then set[id] = true; list[#list + 1] = id end   -- (another spell under that number in this game: not it)
            end
        end
    end
    table.sort(list)
    return set, table.concat(list, ",")
end

-- the groups on each plate: { key, filter, ids (the one by spell ID) }, the game's sorts it knows first, none twice
function PB.Groups()
    local F = AuraUtil and AuraUtil.AuraFilters or {}
    local out, nots = {}, ""
    for _, s in ipairs({ { "wxbig", F.BigDefensive }, { "wxext", F.ExternalDefensive }, { "wximp", F.Important } }) do
        if type(s[2]) == "string" then
            out[#out + 1] = { key = s[1], filter = "HELPFUL" .. nots .. "|" .. s[2] }
            nots = nots .. "|!" .. s[2]
        end
    end
    -- Blessing of Protection and Blessing of Freedom: seen in game only in the row of every buff on top, so likely
    -- with none of the game's marks (PB.LogMarks tells). So known by their kind: magic, 10 seconds at most (a Renew or Rejuvenation lasts longer). One of
    -- them, the longest left; now and then another short magic buff.
    out[#out + 1] = { key = "wxshort", filter = "HELPFUL" .. nots, short = true }
    -- Divine Shield, Ice Block …: no dispel takes them, 12 seconds at most. On paladins and mages only (PB.HardFor): on a
    -- warrior it was a bandage, seen in game. (Theirs still comes now and then.)
    for _, v in pairs(F) do
        if v == "DISPELLABLE" then
            out[#out + 1] = { key = "wxhard", filter = "HELPFUL" .. nots .. "|!DISPELLABLE", hard = true }
            break
        end
    end
    out[#out + 1] = { key = GROUP, filter = "HELPFUL" .. nots, ids = true }
    return out
end
PB.HARD_SECS = 12.5
PB.HARD = { "Divine Shield", "Divine Protection", "Ice Block" }
function PB.HardIs(test)
    for _, n in ipairs(PB.HARD) do if test(n) then return true end end
    return false
end
-- someone who may have one: a paladin or a mage (or a class the game won't say)
function PB.HardFor(unit)
    local cls = UnitClass and Plain((select(2, UnitClass(unit)))) or (ns.ClassOf and ns.ClassOf(unit)) or nil
    return cls == nil or cls == "PALADIN" or cls == "MAGE"
end
-- a group there for what you follow only: on when one of its buffs is ticked
function PB.GroupOn(key)
    if key == "wxshort" then return PB.ShortOn() end
    if key == "wxhard" then return ns.PlateLayout ~= nil and PB.HardIs(ns.PlateLayout.Wanted) end
    return true
end
PB.SHORT_SECS = 10.5
function PB.ShortOn()
    local PL = ns.PlateLayout
    return PL ~= nil and (PL.Wanted("Blessing of Protection") or PL.Wanted("Blessing of Freedom"))
end
-- A group's size on the plate: bigger when one you've made BIG comes in it (which buff it is the game won't say, only
-- its sort). Set as the container is made: later the game lets no addon touch its buttons.
function PB.GroupSize(key)
    local PL = ns.PlateLayout
    if not (PL and PL.Big) then return PB.BASE end
    local fn
    if key == "wxbig" then fn = C_UnitAuras and C_UnitAuras.AuraIsBigDefensive
    elseif key == "wxext" then fn = C_Spell and C_Spell.IsExternalDefensive
    elseif key == "wximp" then fn = C_Spell and C_Spell.IsSpellImportant end
    local big = key == "wxshort" and (PL.Big("Blessing of Protection") or PL.Big("Blessing of Freedom"))
        or key == "wxhard" and PB.HardIs(PL.Big)
    if fn then
        for name, ids in pairs(PB.IDS) do
            if PL.Big(name) then
                for _, id in ipairs(ids) do
                    local ok, v = pcall(fn, id)
                    if ok and Plain(v) == true then big = true break end
                end
            end
            if big then break end
        end
    end
    return big and math.floor(PB.BASE * PL.BigPct() / 100 + 0.5) or PB.BASE
end
-- for the log, once: how the game marks the big ones (which group each comes in)
function PB.LogMarks()
    if PB.logged or not ns.Log then return end
    PB.logged = true
    local C, U = C_Spell or {}, C_UnitAuras or {}
    local function Is(fn, id)
        if not fn then return "?" end
        local ok, v = pcall(fn, id)
        if not ok then return "e" end   -- (the game refused)
        if v == nil then return "n" end   -- (no answer: a spell it doesn't know)
        if Plain(v) == nil then return "h" end   -- (hidden)
        return Plain(v) == true and "1" or "0"
    end
    -- every buff WatchX knows, by its marks: big defensive, external, important ("000": the game marks it as none)
    local by = {}
    for name, ids in pairs(PB.IDS) do
        local id = ids[#ids]
        for i = #ids, 1, -1 do if SpellName(ids[i]) == name then id = ids[i] break end end
        local m = Is(U.AuraIsBigDefensive, id) .. Is(C.IsExternalDefensive, id) .. Is(C.IsSpellImportant, id)
        by[m] = by[m] or {}
        by[m][#by[m] + 1] = name
    end
    local f = {}
    for _, v in pairs(AuraUtil and AuraUtil.AuraFilters or {}) do f[#f + 1] = tostring(v) end
    table.sort(f)
    ns.Log("plate marks", "filters", table.concat(f, " "))
    for m, list in pairs(by) do table.sort(list); ns.Log("plate marks", m, table.concat(list, ", ")) end
end
-- for /wx plates check: which of the buffs you follow the game counts as big defensives, and which it never hides
function PB.Report()
    local big, never = {}, {}
    local U, S = C_UnitAuras, C_Secrets
    for name, ids in pairs(PB.IDS) do
        if ns.PlateLayout and ns.PlateLayout.Wanted(name) then
            local isBig, isOpen = false, false
            for _, id in ipairs(ids) do
                if U and U.AuraIsBigDefensive then local ok, v = pcall(U.AuraIsBigDefensive, id) if ok and Plain(v) == true then isBig = true end end
                if S and S.GetSpellAuraSecrecy then local ok, v = pcall(S.GetSpellAuraSecrecy, id) if ok and Plain(v) == 0 then isOpen = true end end
            end
            if isBig then big[#big + 1] = name end
            if isOpen then never[#never + 1] = name end
        end
    end
    table.sort(big); table.sort(never)
    return big, never
end

-- in a battleground or arena, with the nameplate icons and Buffs on them on
function PB.Want()
    local d = db()
    if not (d and d.plateIcons and ns.PlateLayout and ns.PlateLayout.On()) then return false end
    local kind = IsInInstance and select(2, IsInInstance())
    return kind == "pvp" or kind == "arena"
end
-- the game's containers at work here (WatchX's own buff icons then leave the buffs to them)
function PB.On() return PB.Want() and PB.ready == true end

function PB.Ready()
    if PB.ready ~= nil then return PB.ready end
    if not (C_Secrets and C_Secrets.GetSpellAuraSecrecy) then return false end   -- (asked again later)
    PB.ready = false
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then
        local ok, loaded, why = pcall(load, "Blizzard_AuraContainer")
        if not ok or (not loaded and why ~= "ALREADY_LOADED") then PB.why = "The game's aura container didn't load, " .. tostring(why or loaded) return false end
    end
    PB.ready = true
    return true
end

-- one of the game's buttons WatchX may touch (not one it has locked away)
local function Open(o)
    if type(o) ~= "table" then return false end
    local ok, no = pcall(function() return o.IsForbidden and o:IsForbidden() end)
    return ok and not no
end
-- a button the game puts up: WatchX's buff look (the green edge of Buffs on them), the game's icon and time in it
function PB.Dress(b)
    if not Open(b) or b.wxDressed then return end
    b.wxDressed = true
    pcall(b.EnableMouse, b, false)
    pcall(b.SetSize, b, PB.BASE, PB.BASE)
    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", b, "TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0.35, 1, 0.45, 1)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(b)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    if b.SetIcon then pcall(b.SetIcon, b, icon) end
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then
        cd:SetAllPoints(b)
        pcall(cd.SetReverse, cd, true)
        pcall(cd.SetDrawEdge, cd, false)
        pcall(cd.SetDrawBling, cd, false)
        if cd.SetCountdownFont then pcall(cd.SetCountdownFont, cd, "NumberFontNormal") end
        if b.SetDurationCooldown then pcall(b.SetDurationCooldown, b, cd) end
    end
    b.wxIcon, b.wxEdge, b.wxCd = icon, edge, cd
end

-- where its icons go: as WatchX's own Buffs on them (Settings > Nameplates), from the plate's health bar as those hang
-- (from the plate's top, with the bar as wide as it's drawn, they stood far off to the right: seen in game), the first
-- where one of them would be, the rest the way the group grows
function PB.Layout(c, plate)
    local PL = ns.PlateLayout
    local L = PL.Get("buffs")
    local s = L.s
    local left = L.g == "l"
    local k = s / PB.BASE
    local AU = AnchorUtil
    if AU and AU.FlowLayoutAxis and AU.FlowDirection then
        pcall(function()
            c:SetFlowLayoutAxis(AU.FlowLayoutAxis.Horizontal)
            c:SetFlowLayoutAnchorPoint(left and "TOPRIGHT" or "TOPLEFT")
            c:SetFlowLayoutGrowthDirection(left and AU.FlowDirection.Left or AU.FlowDirection.Right, AU.FlowDirection.Down)
        end)
    end
    for _, key in ipairs(c.wxGroups or { GROUP }) do
        local w = c.wxSizes and c.wxSizes[key] or PB.BASE
        pcall(c.SetAuraGroupLayout, c, key, { elementWidth = w, elementHeight = w, elementSpacing = PL.GAP / k, lineSpacing = PL.GAP / k })
    end
    local px, py = PL.PointXY(L.p)
    local x, y = px + L.x, py - PL.BAR_TOP - PL.BAR_H / 2 + L.y
    local bar = ns.TargetBuffs and ns.TargetBuffs.BarOf and ns.TargetBuffs.BarOf(plate) or nil
    c.wxBar = bar
    pcall(function()
        c:SetScale(k)
        c:ClearAllPoints()
        if bar and left then c:SetPoint("TOPRIGHT", bar, L.p, (L.x + s / 2) / k, (L.y + s / 2) / k)
        elseif bar then c:SetPoint("TOPLEFT", bar, L.p, (L.x - s / 2) / k, (L.y + s / 2) / k)
        elseif left then c:SetPoint("TOPRIGHT", plate, "TOP", (x + s / 2) / k, (y + s / 2) / k)
        else c:SetPoint("TOPLEFT", plate, "TOP", (x - s / 2) / k, (y + s / 2) / k) end
    end)
    c.wxVer = PL.ver
end

-- Containers are made one a frame, not all at once: each has many buttons, and ten enemies coming into view would
-- cost a dropped frame. id: what it's for (asked for twice, made once); fn: makes it.
PB.jobs, PB.waiting = {}, {}
local function RunJob()
    local id = table.remove(PB.jobs, 1)
    if id == nil then PB.running = nil return end
    local fn = PB.waiting[id]
    PB.waiting[id] = nil
    if fn then ns.Safe("nameplate icons made", fn) end
    if #PB.jobs > 0 then C_Timer.After(0, RunJob) else PB.running = nil end
end
function PB.Later(id, fn)
    if not (C_Timer and C_Timer.After) then fn() return end
    if PB.waiting[id] then return end
    PB.waiting[id] = fn
    PB.jobs[#PB.jobs + 1] = id
    if not PB.running then PB.running = true; C_Timer.After(0, RunJob) end
end
-- the plate's one, soon: made (made: makes it), then shown on whoever has the plate by then. kind: whose it is
function PB.Soon(kind, plate, make, show)
    PB.Later(kind .. tostring(plate), function()
        local u = plate.namePlateUnitToken or (type(plate.UnitFrame) == "table" and plate.UnitFrame.unit)
        if type(u) ~= "string" then return end   -- (gone again: made when it's next used)
        make(plate)
        show(u, true)
    end)
end
-- spares, one a frame until there are enough
function PB.Fill(kind, list, most, make)
    if #list >= most then return end
    PB.Later(kind, function()
        if InCombatLockdown() or #list >= most then return end
        local c = make(UIParent)
        if not c then return end
        list[#list + 1] = c
        PB.Fill(kind, list, most, make)
    end)
end

-- the plate's unit, as the game has it
local function UnitOf(plate)
    local u = plate and (plate.namePlateUnitToken or (type(plate.UnitFrame) == "table" and plate.UnitFrame.unit))
    return type(u) == "string" and u or nil
end
local function PlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" or not Open(plate) then return nil end
    return plate
end
-- one of the game's containers with WatchX's groups, hidden (out of a fight only): shown before its groups were
-- there, the game would keep that first read
function PB.Make(parent)
    if InCombatLockdown() or not PB.Ready() then return nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" or type(c.AddAuraGroup) ~= "function" then
        PB.why = ok and "The game's container has no aura groups" or ("The game's container failed, " .. tostring(c))
        return false
    end
    pcall(c.Hide, c)
    if CustomAuraContainerAuraProcessingPolicy then pcall(c.SetAuraProcessingPolicy, c, CustomAuraContainerAuraProcessingPolicy.None) end
    pcall(c.SetEnabled, c, true)
    local set, key = PB.Ids()
    local M, D = AuraContainerSortMethod, AuraContainerSortDirection
    c.wxGroups = {}
    c.wxSizes = {}
    c.wxShortMax = nil   -- (its groups made anew: PB.Show tells the short one its class again)
    PB.LogMarks()
    local err
    for _, g in ipairs(PB.Groups()) do
        local size = PB.GroupSize(g.key)
        c.wxSizes[g.key] = size
        local okG, e = pcall(c.AddAuraGroup, c, g.key, g.filter, {
            maxFrameCount = g.short and 1 or g.hard and 2 or ns.PlateLayout.MAX_BUFFS or 4,
            candidateFilters = g.ids and { includeSpellIDs = set }
                or g.short and { maxDuration = PB.SHORT_SECS, includeDispelTypes = { Magic = true } }
                or g.hard and { maxDuration = PB.HARD_SECS } or nil,
            sortMethod = g.short and M and D and M.ExpirationOnly or nil,
            sortDirection = g.short and M and D and M.ExpirationOnly and D.Reverse or nil,
            initializeFrame = function(b) ns.Safe("nameplate buffs", function()
                PB.Dress(b)
                -- the edge and glow you picked for Buffs on them, as outside a battleground (now: later the game lets
                -- no addon touch its buttons)
                if b.wxEdge and ns.PlateLayout.Effect then
                    b.edge = b.wxEdge
                    if size ~= PB.BASE and Open(b) then pcall(b.SetSize, b, size, size) end
                    ns.PlateLayout.Effect(b, "buffs", size)
                end
            end) end,
        })
        if okG and not PB.GroupOn(g.key) then pcall(c.SetAuraGroupEnabled, c, g.key, false) end
        if okG then c.wxGroups[#c.wxGroups + 1] = g.key else err = err or e end
    end
    if #c.wxGroups == 0 then PB.why = "The game's aura group failed, " .. tostring(err) return false end
    if err then PB.why = "Some of the game's aura groups failed, " .. tostring(err) end
    c.wxKey = key
    PB.made = (PB.made or 0) + 1
    return c
end
-- the plate's container: made on it out of a fight, in one a ready one moved onto it
-- (one way for both kinds – T: PB or TB, its boxes and spares; make, place: its own; level: how far over the plate)
function PB.BoxOn(T, plate, make, level, place)
    local c = T.boxes[plate]
    if c ~= nil then return c end
    if InCombatLockdown() then
        c = table.remove(T.spares)
        if not (c and pcall(c.SetParent, c, plate)) then return nil end
    else
        c = make(plate)
        if c == false then T.boxes[plate] = false end
        if not c then return c end
    end
    pcall(c.SetFrameLevel, c, (plate:GetFrameLevel() or 0) + level)
    place(c, plate)
    T.boxes[plate] = c
    return c
end
function PB.Box(plate) return PB.BoxOn(PB, plate, PB.Make, 25, PB.Layout) end
-- a plate up on someone: its container pointed at them (in a fight too), hidden, and shown again on an enemy player
-- (the game then reads their buffs afresh: the plate may have been on someone else, under the same token too)
function PB.Show(unit, made)
    if type(unit) ~= "string" then return end
    local plate = PlateFor(unit)
    if not plate then return end
    local want = PB.Want()
    local c = PB.boxes[plate]
    if c == nil and want and not made and not InCombatLockdown() then
        PB.Soon("big", plate, PB.Box, PB.Show)
        return
    end
    if c == nil and want then
        c = PB.Box(plate)
        if c == nil then PB.stale = true end   -- (none ready in a fight: its own after it)
    end
    if not c then return end
    if c.wxUnit ~= unit then pcall(c.SetUnit, c, unit); c.wxUnit = unit end
    pcall(c.Hide, c)
    if want and Plain(UnitIsPlayer(unit)) == true and ns.IsHostilePlayer and ns.IsHostilePlayer(unit) then
        local bar = ns.TargetBuffs and ns.TargetBuffs.BarOf and ns.TargetBuffs.BarOf(plate) or nil
        if c.wxBar ~= bar then PB.Layout(c, plate) end   -- (the plate has another bar now)
        for _, g in ipairs(c.wxGroups or {}) do
            if g == "wxshort" and c.SetAuraGroupMaxFrameCount then   -- (a paladin's Vengeance is short and magic too: room for Freedom beside it)
                local cls = UnitClass and Plain((select(2, UnitClass(unit)))) or (ns.ClassOf and ns.ClassOf(unit)) or nil
                -- (not on a warlock: their Nightfall is short and magic too, and up all the time – seen in game)
                local en = PB.GroupOn(g) and cls ~= "WARLOCK"
                local max = cls == "PALADIN" and 2 or 1
                -- (Freedom with its talent: 16 seconds, on a paladin only – on others a Renew or Rejuvenation would come too)
                local secs = cls == "PALADIN" and 16.5 or PB.SHORT_SECS
                -- (told again only when one of the three differs from what this container was last told: the same
                -- class on the plate again is the usual thing; PB.Sync's own word for the group forgets it)
                if c.wxShortMax ~= max or c.wxShortSecs ~= secs or c.wxShortOn ~= (en and true or false) then
                    local o1 = pcall(c.SetAuraGroupEnabled, c, g, en)
                    local o2 = pcall(c.SetAuraGroupMaxFrameCount, c, g, max)
                    local o3 = pcall(c.SetAuraGroupCandidateFilters, c, g, { maxDuration = secs, includeDispelTypes = { Magic = true } })
                    if o1 and o2 and o3 then c.wxShortOn, c.wxShortMax, c.wxShortSecs = en and true or false, max, secs
                    else c.wxShortMax = nil end
                end
            end
            if g == "wxhard" then pcall(c.SetAuraGroupEnabled, c, g, PB.GroupOn(g) and PB.HardFor(unit)) end
        end
        pcall(c.SetAlpha, c, 1)
        pcall(c.Show, c)
    end
end
-- out of a fight: every plate's container made, told the buffs you follow again and placed as you've put them;
-- out of a battleground the groups switched off (nothing for the game to do)
function PB.Sync()
    if InCombatLockdown() then PB.stale = true return end
    PB.stale = nil
    local want = PB.Want()
    local set, key
    if want then set, key = PB.Ids() end
    local function Tell(c)
        if want and c.wxKey ~= key then
            pcall(c.SetAuraGroupCandidateFilters, c, GROUP, { includeSpellIDs = set })
            c.wxKey = key
        end
        for _, g in ipairs(c.wxGroups or { GROUP }) do pcall(c.SetAuraGroupEnabled, c, g, want and PB.GroupOn(g)) end
        c.wxShortMax = nil   -- (the short group switched here, whatever the class: PB.Show tells it its own again)
        if not want then pcall(c.Hide, c) end
    end
    for plate, c in pairs(PB.boxes) do
        if c then
            Tell(c)
            if want and c.wxVer ~= ns.PlateLayout.ver then PB.Layout(c, plate) end
        end
    end
    for _, c in ipairs(PB.spares) do Tell(c) end
    if want then PB.Fill("big spare", PB.spares, PB.SPARES, PB.Make) end   -- (ready for plates that come in a fight)
    if want and C_NamePlate and C_NamePlate.GetNamePlates then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if ok and type(plates) == "table" then
            for _, plate in ipairs(plates) do
                local u = UnitOf(plate)
                if u then PB.Show(u) end
            end
        end
    end
end
-- ---------------------------------------------------------------- a sound when they get one
-- The game plays a sound itself when a spell lands on a unit (C_UnitAuras.AddAuraSound), a hidden one too: WatchX
-- tells it, for each enemy player's nameplate, the spell IDs of the buffs you follow, and the game plays WatchX's own
-- sound when one of them gets one. WatchX never sees it. In a battleground or arena the game takes them in a fight
-- too. A nameplate keeps its sounds while it holds enemies (the same list whoever has it); one that comes on a friend
-- or a mob loses them, and out of a battleground they all go.
PB.SOUND = "Interface\\AddOns\\WatchX\\Media\\Sounds\\defensive.ogg"
PB.POTION = "Interface\\AddOns\\WatchX\\Media\\Sounds\\potion.ogg"   -- (the important potions: a sound of their own)
PB.sounds = {}   -- nameplate unit -> the game's handles
local function BuffSound() return db().plateBuffSound ~= false and PB.Want() end
-- the important potions (your glow list): with the potion alert or their big icons on and the sound not off, nameplate icons or not
local function PotionSound()
    local kind = IsInInstance and select(2, IsInInstance())
    return (kind == "pvp" or kind == "arena") and ns.PotionAlerts ~= nil and (ns.PotionAlerts.On() or ns.PotionAlerts.PlateOn()) and ns.SoundChoice("potion") ~= "off"
end
-- an enemy's Grounding Totem: the game hides the totem and the cast there (seen in game: two up, neither seen), so its
-- alert is this sound alone, as the totem's buff lands on one of them
local function GroundingSound()
    local kind = IsInInstance and select(2, IsInInstance())
    return (kind == "pvp" or kind == "arena") and ns.Grounding ~= nil and ns.Grounding.On() and ns.SoundChoice("grounding") ~= "off"
end
function PB.SoundOn()
    return db() ~= nil and C_UnitAuras ~= nil and C_UnitAuras.AddAuraSound ~= nil and (BuffSound() or PotionSound() or GroundingSound()) and true or false
end
-- { [spell ID] = its sound file }, and a key that changes with it
function PB.SoundList()
    local out, keys = {}, {}
    if BuffSound() then for id in pairs((PB.Ids())) do out[id] = PB.SOUND end end
    if GroundingSound() then for _, id in ipairs(PB.IDS["Grounding Totem Effect"]) do out[id] = PB.SOUND end end
    if PotionSound() then
        for id, spell in pairs(ns.POTION_IDS or {}) do
            local pot = ns.POTIONS[spell]
            if pot and ns.PotionGlows(pot[1]) then out[id] = PB.POTION end
        end
    end
    for id, file in pairs(out) do keys[#keys + 1] = id .. (file == PB.POTION and "p" or "") end
    table.sort(keys)
    return out, table.concat(keys, ",")
end
function PB.Unsound(unit)
    local list = PB.sounds[unit]
    if not list then return end
    for _, h in ipairs(list) do pcall(C_UnitAuras.RemoveAuraSound, h) end
    PB.soundN = math.max(0, (PB.soundN or 0) - #list)
    PB.sounds[unit] = nil
end
function PB.UnsoundAll() for u in pairs(PB.sounds) do PB.Unsound(u) end end
function PB.Sound(unit)
    if PB.sounds[unit] then return end
    -- (the list kept for a second: in a team fight plates turn from friend to enemy and back many times a second,
    --  and each list is every rank of every buff asked of the game again. PB.SoundSync, on a change, makes it anew.)
    local now = GetTime()
    local set = PB.soundSet
    if not set or now - (PB.soundSetAt or -10) > 1 then
        set = PB.SoundList()
        PB.soundSet, PB.soundSetAt = set, now
    end
    local added = Enum and Enum.UnitAuraSoundTrigger and Enum.UnitAuraSoundTrigger.Added or 0
    local list = {}
    for id, file in pairs(set) do
        local ok, h = pcall(C_UnitAuras.AddAuraSound, added, { unitToken = unit, spellID = id, soundFileName = file,
            outputChannel = "Master", throttleSeconds = 1 })
        if ok and h then list[#list + 1] = h
        elseif not PB.soundWhy then PB.soundWhy = ok and "the game took no sound" or tostring(h) end
    end
    PB.sounds[unit] = list
    PB.soundN = (PB.soundN or 0) + #list
end
-- a nameplate on someone: an enemy player's gets the sounds, any other loses them
function PB.SoundFor(unit)
    if type(unit) ~= "string" then return end
    if not PB.SoundOn() then PB.Unsound(unit) return end
    local enemy = Plain(UnitIsPlayer(unit)) == true and ns.IsHostilePlayer and ns.IsHostilePlayer(unit)
    if enemy then PB.Sound(unit) else PB.Unsound(unit) end
end
-- (out of a fight) the buffs you follow changed, or the switch: the sounds told again
function PB.SoundSync()
    local on = PB.SoundOn()
    local set, key
    if on then set, key = PB.SoundList() end
    PB.soundSet, PB.soundSetAt = set, set and GetTime() or nil   -- (PB.Sound's copy: this one, never an older one)
    if not on or key ~= PB.soundKey then PB.UnsoundAll() end
    PB.soundKey = key
    if not on or not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(plates) ~= "table" then return end
    for _, plate in ipairs(plates) do
        local u = UnitOf(plate)
        if u then PB.SoundFor(u) end
    end
end

-- a change on the Nameplates page (a buff ticked, the group moved): the containers again, out of a fight
function PB.Changed()
    if ns.TargetBuffs then ns.Safe("target buffs", ns.TargetBuffs.Paint) end
    if ns.PotionAlerts then ns.Safe("potion alert", ns.PotionAlerts.Sync) end   -- (theirs stand where the potions go)
    if next(PB.sounds) ~= nil or PB.SoundOn() then
        if C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Safe("nameplate buffs", PB.SoundSync) end) else PB.SoundSync() end
    end
    if next(PB.boxes) == nil and not PB.Want() then return end
    if C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Safe("nameplate buffs", PB.Sync) end) else PB.Sync() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "NAME_PLATE_UNIT_ADDED" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, unit)
    if not ns.db then return end
    if event == "NAME_PLATE_UNIT_ADDED" then
        if PB.Want() or next(PB.boxes) ~= nil then ns.Safe("nameplate buffs", PB.Show, unit) end
        if PB.SoundOn() or next(PB.sounds) ~= nil then ns.Safe("nameplate buffs", PB.SoundFor, unit) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if PB.stale or PB.Want() then ns.Safe("nameplate buffs", PB.Sync) end
    else   -- (a new place: in a battleground made for its plates, out of one switched off)
        if C_Timer and C_Timer.After then
            C_Timer.After(1, function() ns.Safe("nameplate buffs", PB.Sync); ns.Safe("nameplate buffs", PB.SoundSync); ns.Safe("nameplate buffs", PB.LogMarks) end)
        end
    end
end)

-- ---------------------------------------------------------------- their buffs on top
-- Off to begin with. Every buff on an enemy player (Fortitude, Mark of the Wild, Arcane Intellect, armors, blessings …)
-- in a row of its own at the top of their nameplate, over the game's debuffs (and over the potions and cooldowns when
-- those stand there), the longest left first. Asked in game: "all the buffs they have, on top, over the debuffs" – the
-- game's own shows 2 at most, left of the health bar; with every buff on every enemy here, that one is hidden on
-- enemy players (UI.lua). Or only the magic ones (a dispel or purge takes those), or only on your target: as it began
-- in 2.52.33, the magic buffs on your target (its switch the same: on, it's every buff on every enemy now).
-- The game draws them, in its containers, in a fight and a battleground too, and won't let an addon pick single ones
-- there. One container for each nameplate, a child of the plate, made out of a fight (in one, a ready one is moved onto
-- a new plate), pointed at the plate's unit as it comes up, hidden and shown (the game reads the buffs afresh only then).
-- Each has two groups, every buff and only magic ones, and the one you picked is on. Where they go and how big: their
-- group in Settings > Nameplates, dragged like the others ("top", PlateLayout.lua; asked in game: "I can't move them"),
-- so many in a row and the next row over it. Those a dispel or purge takes glow (the game knows which, WatchX doesn't).
-- db: targetMagic (on), topBuffsMagic, topBuffsTarget, topBuffsRow, topBuffsGlow.
do
    local TB = { MAX = 16, boxes = {}, spares = {}, SPARES = 4, at = 0 }
    ns.TargetBuffs = TB
    local GROUPS = { { "wxtop", nil, { 0.05, 0.05, 0.05 } }, { "wxmagic", { includeDispelTypes = { Magic = true } }, { 0.25, 0.6, 1 } } }
    function TB.On() local d = db() return d ~= nil and d.targetMagic == true end
    function TB.Magic() local d = db() return d ~= nil and d.topBuffsMagic == true end
    function TB.TargetOnly() local d = db() return d ~= nil and d.topBuffsTarget == true end
    -- every buff on every enemy: the game's own two then only say the same again
    function TB.HidesGame() return TB.On() and not TB.Magic() and not TB.TargetOnly() end
    -- a glow on those a dispel or purge takes (asked in game: "the ones that can be dispelled could glow")
    function TB.Glow() local d = db() return d ~= nil and d.topBuffsGlow ~= false end
    -- so many in a row, then another row over it (asked in game: "they grow up past 6, or what you set")
    function TB.PerRow() local d = db() return math.max(2, math.min(16, math.floor(tonumber(d and d.topBuffsRow) or 6))) end
    -- the group you picked on, the other off (made the first time it's picked: sixteen buttons each, out of a fight)
    local AddGroup
    local function Tell(c)
        local magic = TB.Magic()
        AddGroup(c, magic and "wxmagic" or "wxtop")
        for _, k in ipairs(c.wxGroups or {}) do pcall(c.SetAuraGroupEnabled, c, k, (k == "wxmagic") == magic) end
        c.wxMagic, c.wxGap = magic, nil
    end
    -- The glow: the game shows it on a button only while that button's buff is Magic (its dispel type), so WatchX
    -- never reads which. The action button's glow, gold, pulsing while it shows; in its own frame, hidden if you'd rather.
    TB.glows = setmetatable({}, { __mode = "k" })
    local GLOW = "Interface\\Buttons\\UI-ActionButton-Border"
    local function DispelGlow(b)
        local style = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
        if b.wxDispel ~= nil or type(b.AddDispelTypeTexture) ~= "function" or not (style and style.CustomAsset) or not CreateColor then return end
        b.wxDispel = false
        local host = CreateFrame("Frame", nil, b)
        host:SetAllPoints(b)
        host:SetFrameLevel((b:GetFrameLevel() or 1) + 2)
        local t = host:CreateTexture(nil, "OVERLAY")
        t:SetPoint("TOPLEFT", b, "TOPLEFT", -12, 12)
        t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 12, -12)
        t:SetTexture(GLOW)
        if t.SetDesaturated then t:SetDesaturated(true) end
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        t:Hide()
        local ok = pcall(b.AddDispelTypeTexture, b, t, { showWhenHelpful = true, showWhenHarmful = false, showWithoutDispelType = false,
            style = style.CustomAsset, customDispelAssetMap = { Magic = { asset = GLOW } },
            customDispelColorMap = { Magic = CreateColor(1, 0.82, 0.2, 1) } })
        if not ok then host:Hide() return end
        if host.CreateAnimationGroup then
            local ag = host:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(1); a:SetToAlpha(0.35); a:SetDuration(0.6)
            if b.AddAuraShownAnimation then pcall(b.AddAuraShownAnimation, b, ag) else ag:Play() end   -- (the game plays it while it shows one)
        end
        host:SetShown(TB.Glow())
        b.wxDispel = host
        TB.glows[host] = true
    end
    function AddGroup(c, key)
        for _, k in ipairs(c.wxGroups) do if k == key then return end end
        local M, D = AuraContainerSortMethod, AuraContainerSortDirection
        for _, g in ipairs(GROUPS) do
            if g[1] == key then
                local edge = g[3]
                local okG, e = pcall(c.AddAuraGroup, c, g[1], "HELPFUL", {
                    maxFrameCount = TB.MAX,
                    sortMethod = M and D and M.ExpirationOnly or nil,
                    sortDirection = M and D and M.ExpirationOnly and D.Reverse or nil,
                    candidateFilters = g[2],
                    initializeFrame = function(b) ns.Safe("their buffs", function()
                        PB.Dress(b)
                        if b.wxEdge then b.wxEdge:SetColorTexture(edge[1], edge[2], edge[3], 1) end   -- (magic: blue, as the game has it)
                        DispelGlow(b)
                    end) end,
                })
                if okG then
                    c.wxGroups[#c.wxGroups + 1] = g[1]
                    pcall(c.SetAuraGroupLayout, c, g[1], { elementWidth = PB.BASE, elementHeight = PB.BASE, elementSpacing = 4, lineSpacing = 4 })
                else
                    TB.why = tostring(e)
                end
            end
        end
    end
    local function Make(parent)
        if InCombatLockdown() or not PB.Ready() then return nil end
        local ok, c = pcall(CreateFrame, "AuraContainer", nil, parent, "CustomAuraContainerTemplate")
        if not ok or type(c) ~= "table" or type(c.AddAuraGroup) ~= "function" then
            TB.why = ok and "no aura groups" or tostring(c)
            return false
        end
        pcall(c.Hide, c)   -- (its groups first: the game keeps its first read)
        if CustomAuraContainerAuraProcessingPolicy then pcall(c.SetAuraProcessingPolicy, c, CustomAuraContainerAuraProcessingPolicy.None) end
        pcall(c.SetEnabled, c, true)
        c.wxGroups = {}
        Tell(c)
        if #c.wxGroups == 0 then return false end
        TB.made = (TB.made or 0) + 1
        return c
    end
    -- the plate's health bar (the game's own: lent to whoever has the plate, so asked again each time it comes up)
    local function BarOf(plate)
        local uf = type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
        if not uf then return nil end
        local hb = (type(uf.healthBar) == "table" and uf.healthBar) or (type(uf.HealthBar) == "table" and uf.HealthBar)
            or (type(uf.HealthBarsContainer) == "table" and type(uf.HealthBarsContainer.healthBar) == "table" and uf.HealthBarsContainer.healthBar) or nil
        return Open(hb) and hb or nil
    end
    TB.BarOf = BarOf
    -- As their group is put (Settings > Nameplates): from the health bar, as WatchX's own icons hang (the game's bar is
    -- narrower or wider than the drawn one, and the row keeps its place by it – from the plate's top it ran off to the
    -- side, seen in game). Grown right from its first, left from its first, or from its middle; so many in a row, the
    -- next row over it.
    local function Place(c, plate)
        local PL = ns.PlateLayout
        local L = PL.Get("top")
        local s = L.s
        local k = s / PB.BASE
        local gap = PL.GAP / k
        local row = TB.PerRow()
        local left = L.g == "l"
        local AU = AnchorUtil
        if AU and AU.FlowLayoutAxis and AU.FlowDirection then
            pcall(function()
                c:SetFlowLayoutAxis(AU.FlowLayoutAxis.Horizontal)
                c:SetFlowLayoutAnchorPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT")
                c:SetFlowLayoutGrowthDirection(left and AU.FlowDirection.Left or AU.FlowDirection.Right, AU.FlowDirection.Up)
            end)
        end
        if c.SetFlowLayoutMaximumLineSize then pcall(c.SetFlowLayoutMaximumLineSize, c, row * PB.BASE + (row - 1) * gap + 0.5) end
        if c.wxGap ~= gap then
            for _, key in ipairs(c.wxGroups or {}) do
                pcall(c.SetAuraGroupLayout, c, key, { elementWidth = PB.BASE, elementHeight = PB.BASE, elementSpacing = gap, lineSpacing = gap })
            end
            c.wxGap = gap
        end
        local bar = BarOf(plate)
        local point = (left and "BOTTOMRIGHT") or (L.g == "r" and "BOTTOMLEFT") or "BOTTOM"
        local x, y = L.x + ((left and s / 2) or (L.g == "r" and -s / 2) or 0), L.y - s / 2
        pcall(function()
            c:SetScale(k)
            c:ClearAllPoints()
            if bar then
                c:SetPoint(point, bar, L.p, x / k, y / k)
            else   -- (a bar it won't say: from the plate's top, where the game's bar would be)
                local px, py = PL.PointXY(L.p)
                c:SetPoint(point, plate, "TOP", (px + x) / k, (py - PL.BAR_TOP - PL.BAR_H / 2 + y) / k)
            end
        end)
        c.wxAt, c.wxBar = TB.at, bar
    end
    -- the plate's container: made on it out of a fight, in one a ready one moved onto it
    function TB.Box(plate) return PB.BoxOn(TB, plate, Make, 28, Place) end
    -- a plate up on someone (or your target changed): its container pointed at them, hidden, and shown again on an
    -- enemy player (on your target's only, if so)
    function TB.Show(unit, made)
        if type(unit) ~= "string" then return end
        local plate = PlateFor(unit)
        if not plate then return end
        local want = TB.On() and Plain(UnitIsPlayer(unit)) == true and ns.IsHostilePlayer ~= nil and ns.IsHostilePlayer(unit) == true
        if want and TB.TargetOnly() then want = plate == PlateFor("target") end
        local c = TB.boxes[plate]
        if c == nil and want and not made and not InCombatLockdown() then
            PB.Soon("top", plate, TB.Box, TB.Show)
            return
        end
        if c == nil and want then
            c = TB.Box(plate)
            if c == nil then TB.stale = true end   -- (none ready in a fight: its own after it)
        end
        if not c then return end
        if c.wxUnit ~= unit then pcall(c.SetUnit, c, unit); c.wxUnit = unit end
        pcall(c.Hide, c)
        if not want then return end
        if c.wxMagic ~= TB.Magic() then
            if InCombatLockdown() then TB.stale = true else Tell(c) end
        end
        if c.wxAt ~= TB.at or c.wxBar ~= BarOf(plate) then Place(c, plate) end
        pcall(c.Show, c)
    end
    local function EachPlate(f)
        if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        if not ok or type(plates) ~= "table" then return end
        for _, plate in ipairs(plates) do
            local u = UnitOf(plate)
            if u then f(u) end
        end
    end
    -- a switch, its size or place changed (or out of a fight after one): every plate again, containers kept ready
    function TB.Paint()
        TB.at = TB.at + 1
        if ns.PlateLayout and ns.PlateLayout.EditorTop then ns.Safe("their buffs", ns.PlateLayout.EditorTop) end
        local glow = TB.Glow()
        for host in pairs(TB.glows) do pcall(host.SetShown, host, glow) end
        if not TB.On() then
            for _, c in pairs(TB.boxes) do if c then pcall(c.Hide, c) end end
            return
        end
        if InCombatLockdown() then
            TB.stale = true
        else
            TB.stale = nil
            for _, c in pairs(TB.boxes) do if c and c.wxMagic ~= TB.Magic() then Tell(c) end end
            for _, c in ipairs(TB.spares) do if c.wxMagic ~= TB.Magic() then Tell(c) end end
            PB.Fill("top spare", TB.spares, TB.SPARES, Make)   -- (ready for plates that first come in a fight)
        end
        EachPlate(TB.Show)
    end
    -- your target changed: on your target's plate only, if so
    function TB.Target()
        if not TB.TargetOnly() then return end
        for _, c in pairs(TB.boxes) do if c and c.wxUnit then pcall(c.Hide, c) end end
        local plate = PlateFor("target")
        local u = plate and UnitOf(plate)
        if u then TB.Show(u) end
    end
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do pcall(f.RegisterEvent, f, e) end
    f:SetScript("OnEvent", function(_, event, unit)
        if not ns.db then return end
        if not (TB.On() or next(TB.boxes) ~= nil) then return end
        if event == "NAME_PLATE_UNIT_ADDED" then
            ns.Safe("their buffs", TB.Show, unit)
        elseif event == "PLAYER_TARGET_CHANGED" then
            ns.Safe("their buffs", TB.Target)
        elseif event == "PLAYER_REGEN_ENABLED" then
            if TB.stale then ns.Safe("their buffs", TB.Paint) end
        elseif C_Timer and C_Timer.After then   -- (a new place: its plates first)
            C_Timer.After(1, function() ns.Safe("their buffs", TB.Paint) end)
        else
            ns.Safe("their buffs", TB.Paint)
        end
    end)
end
