-- WatchX – Ranged mobs marked: a small mark before a mob's name on its nameplate when it fights from afar – a bow for
-- one that shoots or throws, a bolt for one that casts – the ones that won't come to you when you pull. (Not right of
-- the health bar: the game's own marks sit there.)
-- The game has no "ranged" on a mob, so WatchX goes by what it can see:
--   its kind – a mob the game makes a caster (its class: mage) is one from the start;
--   its name – Archer, Rifleman, Mystic, Shaman, Necromancer …;
--   what it does – one seen with a cast bar (Shoot, Fireball …) or shooting is marked from then on, and every one of
--   its kind after (kept by its NPC ID, for all your characters). A paladin mob's cast is a heal at your side: not.
--   In a fight the game can hide who a mob is (its GUID, its name): what its nameplate said as it came is used then.
-- Light: once as a nameplate comes; a cast looked at only for a mob not known yet; nothing in battlegrounds and arenas.
local _, ns = ...
local M = {}
ns.MobRange = M

local BOW = "Interface\\Icons\\INV_Weapon_Bow_07"
local CAST = "Interface\\Icons\\Spell_Fire_FlameBolt"
local SIZE = 14

-- (whole words of a mob's name, lower case)
local BOW_WORDS = { "archer", "bowman", "rifleman", "gunner", "marksman", "sharpshooter", "sniper", "thrower",
    "spearthrower", "shooter", "ranger", "deadeye", "musketeer", "crossbowman" }
local CAST_WORDS = { "mage", "magus", "magician", "wizard", "sorcerer", "sorceress", "warlock", "necromancer",
    "necrolyte", "shaman", "priest", "priestess", "mystic", "oracle", "seer", "witch", "witchdoctor", "shadowcaster",
    "caster", "spellcaster", "geomancer", "pyromancer", "hydromancer", "cryomancer", "aquamancer", "conjurer",
    "summoner", "invoker", "enchanter", "enchantress", "arcanist", "spellbinder", "channeler", "druid", "augur",
    "diviner", "hexer", "shadowmage", "thaumaturge", "elementalist", "stormcaller", "tidecaller", "firecaller",
    "flamecaller", "earthcaller", "spiritcaller", "occultist", "ritualist", "evoker", "soothsayer", "illusionist",
    "spellweaver", "shadowweaver", "darkcaster", "warmage", "battlemage", "medicine" }
local CASTER_CLASS = { MAGE = true, PRIEST = true, WARLOCK = true, SHAMAN = true, DRUID = true }

local function Plain(v)
    if v ~= nil and type(issecretvalue) == "function" then
        local ok, s = pcall(issecretvalue, v)
        if not ok or s then return nil end
    end
    return v
end
local function On() return ns.db and ns.db.mobRange ~= false end
local function Learned()
    local d = ns.db
    if not d then return {} end
    if type(d.mobRanged) ~= "table" then d.mobRanged = {} end
    return d.mobRanged
end

-- what a nameplate's unit was as it came (unit token -> { key, mob }): in a fight the game may hide it after
local seen = {}
M.stats = { casts = 0, learned = 0, hidden = 0 }   -- (this session: /wx ranged says)

-- the mob's kind: its NPC ID (from its GUID) – what its nameplate said as it came, when the GUID is hidden – or its name
local function Key(unit, live)
    local ok, g = pcall(UnitGUID, unit)
    g = ok and Plain(g) or nil
    if type(g) == "string" then
        local kind, _, _, _, _, id = strsplit("-", g)
        if kind == "Creature" or kind == "Vehicle" then return tonumber(id) end
        return nil
    end
    if not live and seen[unit] and seen[unit].key then return seen[unit].key end
    local okN, n = pcall(UnitName, unit)
    n = okN and Plain(n) or nil
    return type(n) == "string" and n ~= "" and n or nil
end

-- a mob you could fight (not a player, not someone's pet): true / false – nil when the game hides it
local function Live(unit)
    local ok, p = pcall(UnitIsPlayer, unit)
    if not ok then return nil end
    p = Plain(p)
    if p == nil then return nil end
    if p then return false end
    local okC, c = pcall(UnitPlayerControlled, unit)
    if okC and Plain(c) == true then return false end
    local okA, a = pcall(UnitCanAttack, "player", unit)
    if not okA then return nil end
    a = Plain(a)
    if a == nil then return nil end
    return a == true
end
local function Mob(unit)
    local m = Live(unit)
    if m == nil and seen[unit] then m = seen[unit].mob end
    return m == true
end
-- a nameplate come: what it is, kept while it's up
local function Note(unit)
    local m, k = Live(unit), Key(unit, true)
    seen[unit] = (m ~= nil or k ~= nil) and { mob = m, key = k } or nil
end

local function Class(unit)
    local ok, _, c = pcall(UnitClass, unit)
    return ok and Plain(c) or nil
end

for _, list in ipairs({ BOW_WORDS, CAST_WORDS }) do
    for i, w in ipairs(list) do list[i] = "%f[%a]" .. w .. "%f[%A]" end
end
local function Words(name, list)
    for _, w in ipairs(list) do
        if name:find(w) then return true end
    end
    return false
end
local byName = {}   -- a name -> what it says ("bow", "cast" or false): each name read once
local function FromName(n)
    local k = byName[n]
    if k == nil then
        local low = n:lower()
        k = Words(low, BOW_WORDS) and "bow" or Words(low, CAST_WORDS) and "cast" or false
        byName[n] = k
    end
    return k or nil
end

-- "bow", "cast" or nil (melee, or not known)
function M.Kind(unit)
    local key = Key(unit)
    local k = key and Learned()[key]
    if k then return k end
    local ok, n = pcall(UnitName, unit)
    n = ok and Plain(n) or nil
    if type(n) == "string" and Learned()[n] then return Learned()[n] end   -- (learned by its name: its GUID hidden then)
    if CASTER_CLASS[Class(unit) or ""] then return "cast" end
    if type(n) == "string" then return FromName(n) end
    return nil
end

local function PlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" then return end
    local okF, forbidden = pcall(function() return plate.IsForbidden and plate:IsForbidden() end)
    if not okF or forbidden then return end
    return plate
end

local marks = setmetatable({}, { __mode = "k" })   -- nameplate -> its mark
local function Mark(plate)
    local f = marks[plate]
    if f then return f end
    f = CreateFrame("Frame", nil, plate)
    f:SetSize(SIZE, SIZE)
    pcall(f.SetFrameLevel, f, (plate:GetFrameLevel() or 0) + 20)
    f.edge = f:CreateTexture(nil, "BACKGROUND")
    f.edge:SetPoint("TOPLEFT", f, "TOPLEFT", -1, 1)
    f.edge:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 1, -1)
    f.edge:SetColorTexture(0, 0, 0, 0.9)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    marks[plate] = f
    return f
end

-- a nameplate: its mark, or none
function M.Show(unit)
    local plate = PlateFor(unit)
    if not plate then return end
    local kind = On() and Mob(unit) and M.Kind(unit) or nil
    local f = marks[plate]
    if not kind then
        if f then f:Hide() end
        return
    end
    f = Mark(plate)
    -- before its name (right of the health bar the game has its own marks – they lay over each other there); no name:
    -- left of the health bar
    local uf = type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
    local name = uf and ((type(uf.name) == "table" and uf.name) or (type(uf.Name) == "table" and uf.Name)) or nil
    local bar = uf and ((type(uf.healthBar) == "table" and uf.healthBar) or (type(uf.HealthBar) == "table" and uf.HealthBar)) or nil
    local on = name or bar or plate
    if f.on ~= on then
        f.on = on
        f:ClearAllPoints()
        if name then f:SetPoint("RIGHT", name, "LEFT", -3, 0)
        elseif bar then f:SetPoint("RIGHT", bar, "LEFT", -4, 0)
        else f:SetPoint("RIGHT", plate, "CENTER", -60, 0) end
    end
    f.kind = kind
    f.icon:SetTexture(kind == "bow" and BOW or CAST)
    f:Show()
end
function M.Hide(unit)
    local plate = PlateFor(unit)
    if plate and marks[plate] then marks[plate]:Hide() end
end

-- every nameplate up now
function M.Refresh()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, list = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(list) ~= "table" then return end
    for _, plate in ipairs(list) do
        local u = type(plate) == "table" and Plain(plate.namePlateUnitToken)
        if type(u) == "string" then M.Show(u) elseif marks[plate] then marks[plate]:Hide() end
    end
end

local function SpellName(spellID, castGUID)
    local id = Plain(spellID)
    if type(id) ~= "number" then   -- (hidden: read from the cast's GUID, "Cast-3-4170-0-7-<spell>-…")
        local g = Plain(castGUID)
        id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
    end
    if not id then return nil end
    local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    local ok, n = pcall(get or function() end, id)
    n = ok and Plain(n)
    return type(n) == "string" and n or nil
end
local function Shot(name)
    local s = name:lower()
    return s:find("shoot") or s:find("shot") or s:find("throw")
end

-- a mob's cast: with a cast bar (bar = true), or a shot (instant) – learned once for its kind
function M.Cast(unit, spellID, castGUID, bar)
    if not On() then return end
    M.stats.casts = M.stats.casts + 1
    local key = Key(unit)
    if not Mob(unit) or not key then
        if Live(unit) == nil or not key then M.stats.hidden = M.stats.hidden + 1 end
        return
    end
    if Learned()[key] then return end
    local name = SpellName(spellID, castGUID)
    local kind
    if name and Shot(name) then kind = "bow"
    elseif bar then
        local class = Class(unit)
        if class == "PALADIN" then return end   -- (a heal, at your side)
        if name then kind = "cast" else kind = (class == "WARRIOR" or class == "ROGUE") and "bow" or "cast" end
    end
    if not kind then return end
    Learned()[key] = kind
    M.stats.learned = M.stats.learned + 1
    M.Show(unit)
end

-- ---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
local CASTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_SUCCEEDED" }
local listening
local function Listen()
    local inType = select(2, IsInInstance())
    local want = On() and inType ~= "pvp" and inType ~= "arena"
    if want == listening then return end
    listening = want
    for _, e in ipairs(CASTS) do
        if want then pcall(ev.RegisterEvent, ev, e) else pcall(ev.UnregisterEvent, ev, e) end
    end
end

function M.Set(v)
    if ns.db then ns.db.mobRange = v end
    Listen()
    ns.Safe("ranged mobs", M.Refresh)
end
-- forget what was learned (a mob marked wrongly)
function M.Forget()
    if ns.db then ns.db.mobRanged = {} end
    ns.Safe("ranged mobs", M.Refresh)
end

-- /wx ranged: what the marks mean, and on or off · on / off · forget
function M.Slash(rest, say)
    rest = (rest or ""):lower()
    if rest == "on" or rest == "off" then M.Set(rest == "on")
    elseif rest == "forget" then
        local n = 0
        for _ in pairs(Learned()) do n = n + 1 end
        M.Forget()
        say(("Ranged mobs: the %d kinds WatchX had seen cast, forgotten – their kind and name still count."):format(n))
        return
    end
    local n = 0
    for _ in pairs(Learned()) do n = n + 1 end
    say("Ranged mobs marked " .. (On() and "|cff40ff40on|r" or "|cffff6060off|r") .. " – before a mob's name: "
        .. "|T" .. BOW .. ":0|t shoots or throws, |T" .. CAST .. ":0|t casts. Known by its kind, its name, or once seen "
        .. "casting (" .. n .. " kinds so far).  ·  /wx ranged on · off · forget")
    local st = M.stats
    say(("  This session: %d mob casts seen, %d new kinds learned%s."):format(st.casts, st.learned,
        st.hidden > 0 and (" – %d the game hid who cast"):format(st.hidden) or ""))
end

for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, unit, a2, a3)
    if e == "NAME_PLATE_UNIT_ADDED" then
        if type(unit) == "string" then ns.Safe("ranged mobs", Note, unit) end
        if On() then ns.Safe("ranged mobs", M.Show, unit) else M.Hide(unit) end
    elseif e == "NAME_PLATE_UNIT_REMOVED" then
        if type(unit) == "string" then seen[unit] = nil end
        M.Hide(unit)
    elseif e == "PLAYER_ENTERING_WORLD" then Listen()
    elseif type(unit) == "string" and (unit == "target" or unit:find("^nameplate")) then
        -- (a player's cast: not even looked at – hidden who it is: what its nameplate said as it came)
        local p = Plain(UnitIsPlayer(unit))
        if p == false or (p == nil and seen[unit] and seen[unit].mob == true) then
            ns.Safe("ranged mobs", M.Cast, unit, a3, a2, e ~= "UNIT_SPELLCAST_SUCCEEDED")
        end
    end
end)
