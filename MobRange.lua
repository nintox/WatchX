-- WatchX – Ranged mobs marked: a small mark right in front of a mob's name on its nameplate, on its line, when it fights
-- from afar – WatchX's own: an amber sight for one that shoots or throws, a violet spark for one that casts – the ones
-- that won't come to you when you pull. (Not right of the health bar: the game's own marks sit there.)
-- The game has no "ranged" on a mob, so WatchX goes by what it can see:
--   its kind – a mob the game makes a caster (its class: mage) is one from the start;
--   its name – Archer, Rifleman, Mystic, Shaman, Necromancer …;
--   what it does – one seen shooting or throwing, or casting a spell at you from afar (Shoot, Fireball … – one that
--   reaches 15 yards or more) is marked from then on, and every one of its kind after (kept by its NPC ID, for all
--   your characters). Not: a roar, a breath, a stomp, a bite (on itself or at arm's length), a heal or a buff at its
--   side – nor a cast the game hides (what it was can't be told: no guess).
--   In a fight the game can hide who a mob is (its GUID, its name): what its nameplate said as it came is used then.
-- Light: once as a nameplate comes; a cast looked at only for a mob not known yet; nothing in battlegrounds and arenas.
local _, ns = ...
local M = {}
ns.MobRange = M

local BOW = "Interface\\AddOns\\WatchX\\Media\\Icons\\ranged"    -- (WatchX's own: an amber sight – not a game icon)
local CAST = "Interface\\AddOns\\WatchX\\Media\\Icons\\caster"   -- (a violet spark)
local SIZE = 15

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

local Plain = ns.Plain   -- (a hidden value -> nil)
local function On() return ns.db and ns.db.mobRange ~= false end
local function Learned()
    local d = ns.db
    if not d then return {} end
    -- (learned before 2.51.4 – a hidden cast bar on a melee mob was taken for a shot, a beast's roar for a spell:
    -- forgotten once, learned again the stricter way)
    if type(d.mobRanged) ~= "table" or d.mobRangedV ~= 2 then d.mobRanged, d.mobRangedV = {}, 2 end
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
    local okF, forbidden = true, false
    if plate.IsForbidden then okF, forbidden = pcall(plate.IsForbidden, plate) end   -- (no new function each time)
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
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    marks[plate] = f
    return f
end
-- right in front of its name's words, on their line: the name's box is as wide as the bar, its words in its middle –
-- so from the words' width (its name hidden by the game: the box's left edge)
local function Place(f, name, bar, plate)
    local w
    if name then
        local ok, sw = pcall(name.GetStringWidth, name)
        w = ok and tonumber(Plain(sw)) or nil
        local okB, bw = pcall(name.GetWidth, name)
        bw = okB and tonumber(Plain(bw)) or nil
        if w and bw and bw > 0 and w > bw then w = bw end
    end
    local j = "CENTER"
    if name and name.GetJustifyH then
        local ok, v = pcall(name.GetJustifyH, name)
        if ok and type(Plain(v)) == "string" then j = Plain(v) end
    end
    local at = name and ((w and w > 0) and (j .. math.floor(w + 0.5)) or "edge") or (bar and "bar") or "plate"
    if f.on == (name or bar or plate) and f.at == at then return end
    f.on, f.at = name or bar or plate, at
    f:SetSize(SIZE, SIZE)
    f:ClearAllPoints()
    if name and w and w > 0 then
        if j == "LEFT" then f:SetPoint("RIGHT", name, "LEFT", -3, 0)
        elseif j == "RIGHT" then f:SetPoint("RIGHT", name, "RIGHT", -w - 3, 0)
        else f:SetPoint("RIGHT", name, "CENTER", -w / 2 - 3, 0) end
    elseif name then f:SetPoint("RIGHT", name, "LEFT", -3, 0)
    elseif bar then f:SetPoint("RIGHT", bar, "LEFT", -4, 0)
    else f:SetPoint("RIGHT", plate, "CENTER", -60, 0) end
end

-- a nameplate: its mark, or none
function M.Show(unit)
    local plate = PlateFor(unit)
    if not plate then return end
    -- ("Test on your target" in Settings > Nameplates: a caster's mark on it too, where you've put it)
    local demo = On() and ns.PlateDemoFor and ns.PlateDemoFor(unit) and "cast" or nil
    local kind = demo or (On() and Mob(unit) and M.Kind(unit)) or nil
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
    local bar = uf and ((type(uf.healthBar) == "table" and uf.healthBar) or (type(uf.HealthBar) == "table" and uf.HealthBar)
        or (type(uf.HealthBarsContainer) == "table" and type(uf.HealthBarsContainer.healthBar) == "table" and uf.HealthBarsContainer.healthBar)) or nil
    -- where you've put it in Settings > Nameplates (dragged or sized: from the health bar) – else before its name
    local PL = ns.PlateLayout
    local L = PL and PL.Get and PL.Get("ranged")
    if L and L.m and (bar or plate) then
        PL.Place(f, "ranged", 1, 1, bar, plate)
        f.on, f.at = nil, nil   -- (back to normal: placed by its name again)
    else
        f.wxPlace = nil   -- (placed by its name: PL.Place moves it again next time)
        Place(f, name, bar, plate)
    end
    f.kind = kind
    f.icon:SetTexture(kind == "bow" and BOW or CAST)
    f:Show()
end
function M.Hide(unit)
    local plate = PlateFor(unit)
    if plate and marks[plate] then marks[plate]:Hide() end
end

-- your target changed: its name can grow (and the last one's shrink) – those two marks in front of it again
function M.TargetMoved()
    local old = M.tgtUnit
    local p = PlateFor("target")
    local u = p and Plain(p.namePlateUnitToken)
    M.tgtUnit = type(u) == "string" and u or nil
    if old and old ~= M.tgtUnit then M.Show(old) end
    if M.tgtUnit then M.Show(M.tgtUnit) end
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

local function SpellID(spellID, castGUID)
    local id = Plain(spellID)
    if type(id) ~= "number" then   -- (hidden: read from the cast's GUID, "Cast-3-4170-0-7-<spell>-…")
        local g = Plain(castGUID)
        id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
    end
    return id
end
local function SpellName(id)
    if not id then return nil end
    local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    local ok, n = pcall(get or function() end, id)
    n = ok and Plain(n)
    return type(n) == "string" and n or nil
end
-- how far the spell reaches (yards; nil: not known) – a shot or a bolt 20 and more; a bite, a roar, a breath, a stomp
-- (on itself, or at arm's length) 0 to 10
local function Reach(id)
    local r
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        r = ok and type(info) == "table" and Plain(info.maxRange) or nil
    elseif GetSpellInfo then
        local ok, _, _, _, _, _, maxR = pcall(GetSpellInfo, id)
        r = ok and Plain(maxR) or nil
    end
    return tonumber(r)
end
-- a spell at you (not a heal or a buff at its side): true / false – nil: not known
local function Harmful(id)
    if not (C_Spell and C_Spell.IsSpellHarmful) then return nil end
    local ok, v = pcall(C_Spell.IsSpellHarmful, id)
    v = ok and Plain(v)
    if type(v) == "boolean" then return v end
    return nil
end
M.FAR = 15
M.near = {}   -- spell id -> true: it doesn't reach far, or isn't at you (this session)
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
    -- only what can be seen: the spell itself (hidden – nothing learned: a guess took a beast's cast bar for a shot),
    -- and that it reaches far (a roar, a breath, a stomp, a bite – on itself or at arm's length – don't) and is at you
    local id = SpellID(spellID, castGUID)
    if id and M.near[id] then return end   -- (seen before: a bite, a roar, a heal – not asked about again this session)
    local name = SpellName(id)
    if not name then return end
    local far = Reach(id)
    if far and far < M.FAR then M.near[id] = true return end
    if Harmful(id) == false then M.near[id] = true return end   -- (a heal or a buff, at its side)
    local kind
    if Shot(name) then kind = "bow"
    elseif bar then
        if Class(unit) == "PALADIN" then return end   -- (a heal, at your side)
        if not far then return end   -- (how far it reaches not known: not taken for a spell from afar)
        kind = "cast"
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
        say(("WatchX forgot the %d kinds of mob it had seen cast. Mobs it knows by their kind or name are still marked."):format(n))
        return
    end
    local n = 0
    for _ in pairs(Learned()) do n = n + 1 end
    say("Ranged mobs marked is " .. (On() and "|cff40ff40on|r" or "|cffff6060off|r") .. ". Before a mob's name, "
        .. "|T" .. BOW .. ":0|t means it shoots or throws and |T" .. CAST .. ":0|t that it casts. WatchX knows them by their kind, "
        .. "their name, or from seeing one cast (" .. n .. " kinds so far).")
    say("Commands: /wx ranged on, /wx ranged off, /wx ranged forget.")
    local st = M.stats
    say(("  This session WatchX saw %d mob casts and learned %d new kinds.%s"):format(st.casts, st.learned,
        st.hidden > 0 and (" The game hid who cast %d of them."):format(st.hidden) or ""))
end

for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_TARGET_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, unit, a2, a3)
    if e == "NAME_PLATE_UNIT_ADDED" then
        -- (off, or in a battleground or an arena: nothing looked at – a plate there is a player's mostly)
        if not listening and not ns.plateDemo then M.Hide(unit) return end
        if type(unit) == "string" then ns.Safe("ranged mobs", Note, unit) end
        if On() then
            ns.Safe("ranged mobs", M.Show, unit)
            -- (the game may write its name just after us: in front of its words once they're there)
            if C_Timer then C_Timer.After(0, function() if On() then ns.Safe("ranged mobs", M.Show, unit) end end) end
        else M.Hide(unit) end
    elseif e == "PLAYER_TARGET_CHANGED" then   -- (a target's name can grow: in front of it again)
        if listening and On() then ns.Safe("ranged mobs", M.TargetMoved) end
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
