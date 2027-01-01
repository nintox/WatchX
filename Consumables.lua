-- WatchX – Consumables: what your class can use at your level – elixirs, oils and stones, food, potions, bandages and
-- scrolls – and what to buy for your next levels (asked for). For attack, for defence, and to eat and drink.
-- In a window (/wx buy), and as an icon on the XP boosts (WatchX.lua, UI.lua): what you carry and don't have on, a click uses it.
--
-- The items and their levels: Forever's item tooltips (Dec 2026). The level the game itself says goes before ours.
-- Of one kind only the strongest counts, different kinds go together.
local _, ns = ...
local U = {}
ns.Consumables = U
local K = ns.Kit
local Plain = ns.Plain

local function db() return ns.db end
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d, e = pcall(f, ...)
    if not ok then return nil end
    return Plain(a), Plain(b), Plain(c), Plain(d), Plain(e)
end
local function Level() return tonumber(Plain(UnitLevel("player"))) or 1 end
local function Class() local _, c = UnitClass("player") return Plain(c) or "" end

-- ---------------------------------------------------------------- the kinds
-- each: its items { item ID, name, from level, what it gives }, the weakest first
U.KINDS = {
    str = { "Strength", { 954, "Scroll of Strength", 10, "+5 Strength" }, { 2289, "Scroll of Strength II", 25, "+9 Strength" }, { 4426, "Scroll of Strength III", 40, "+13 Strength" }, { 10310, "Scroll of Strength IV", 55, "+17 Strength" },
        { 2454, "Elixir of Minor Strength", 1, "+4 Strength" }, { 3391, "Elixir of Ogre Strength", 20, "+8 Strength" },
        { 9206, "Elixir of Greater Strength", 48, "+25 Strength" }, { 250351, "Elixir of the Grizzly", 55, "+25 Strength, +2% crit" } },
    agi = { "Agility", { 3012, "Scroll of Agility", 10, "+5 Agility" }, { 1477, "Scroll of Agility II", 25, "+9 Agility" }, { 4425, "Scroll of Agility III", 40, "+13 Agility" }, { 10309, "Scroll of Agility IV", 55, "+17 Agility" },
        { 2457, "Elixir of Minor Agility", 2, "+4 Agility" }, { 3390, "Elixir of Lesser Agility", 18, "+8 Agility" },
        { 8949, "Elixir of Agility", 27, "+15 Agility" }, { 9187, "Elixir of Greater Agility", 38, "+25 Agility" },
        { 13452, "Elixir of the Mongoose", 46, "+25 Agility, +2% crit" } },
    ap = { "Attack power", { 246948, "Distilled Firewater", 45, "+35 attack power" } },
    spell = { "Spell damage", { 247754, "Minor Arcane Elixir", 1, "+5 spell damage" }, { 250342, "Lesser Arcane Elixir", 25, "+15 spell damage" },
        { 9155, "Arcane Elixir", 37, "+20 spell damage" }, { 13454, "Greater Arcane Elixir", 47, "+35 spell damage" } },
    fire = { "Fire damage", { 6373, "Elixir of Fire Power", 18, "+10 fire damage" } },
    frost = { "Frost damage", { 17708, "Elixir of Frost Power", 28, "+15 frost damage" } },
    shadow = { "Shadow damage", { 9264, "Elixir of Shadow Power", 40, "+40 shadow damage" } },
    heal = { "Healing", { 250330, "Minor Cleric's Elixir", 5, "+10 healing" }, { 250331, "Lesser Cleric's Elixir", 25, "+20 healing" },
        { 250332, "Cleric's Elixir", 45, "+30 healing" }, { 250333, "Greater Cleric's Elixir", 55, "+40 healing" } },
    int = { "Intellect", { 955, "Scroll of Intellect", 5, "+4 Intellect" }, { 2290, "Scroll of Intellect II", 20, "+8 Intellect" }, { 4419, "Scroll of Intellect III", 35, "+12 Intellect" }, { 10308, "Scroll of Intellect IV", 50, "+16 Intellect" },
        { 3383, "Elixir of Wisdom", 10, "+3 Intellect" }, { 250353, "Elixir of Lesser Intellect", 25, "+6 Intellect" },
        { 9179, "Elixir of Greater Intellect", 37, "+25 Intellect" }, { 250337, "Elixir of the Owl", 55, "+25 Intellect, +2% crit" } },
    mp5 = { "Mana regen", { 250339, "Minor Mageblood Elixir", 5, "3 mana every 5 s" }, { 250340, "Lesser Mageblood Elixir", 25, "6 mana every 5 s" },
        { 20007, "Mageblood Elixir", 40, "12 mana every 5 s" }, { 250341, "Greater Mageblood Elixir", 55, "20 mana every 5 s" } },
    wizoil = { "Wizard oil", weapon = true, { 20744, "Minor Wizard Oil", 5, "+8 spell damage and healing" }, { 20746, "Lesser Wizard Oil", 30, "+16 spell damage and healing" },
        { 20750, "Wizard Oil", 40, "+24 spell damage and healing" }, { 20749, "Brilliant Wizard Oil", 45, "+36 spell damage and healing, +1% crit" } },
    manaoil = { "Mana oil", weapon = true, { 20745, "Minor Mana Oil", 20, "5 mana every 5 s, +10 healing" }, { 20747, "Lesser Mana Oil", 40, "10 mana every 5 s, +20 healing" },
        { 20748, "Brilliant Mana Oil", 45, "15 mana every 5 s, +30 healing" } },
    sharp = { "Weapon stone", weapon = true, { 2862, "Rough Sharpening Stone", 1, "+2 weapon damage" }, { 2863, "Coarse Sharpening Stone", 5, "+3 weapon damage" },
        { 2871, "Heavy Sharpening Stone", 15, "+4 weapon damage" }, { 7964, "Solid Sharpening Stone", 25, "+6 weapon damage" },
        { 12404, "Dense Sharpening Stone", 35, "+8 weapon damage" } },
    blunt = { "Weapon stone", weapon = true, { 3239, "Rough Weightstone", 1, "+2 weapon damage" }, { 3240, "Coarse Weightstone", 5, "+3 weapon damage" },
        { 3241, "Heavy Weightstone", 15, "+4 weapon damage" }, { 7965, "Solid Weightstone", 25, "+6 weapon damage" },
        { 12643, "Dense Weightstone", 35, "+8 weapon damage" } },
    health = { "Health", { 2458, "Elixir of Minor Fortitude", 2, "+27 health" }, { 3825, "Elixir of Lesser Fortitude", 25, "+120 health" },
        { 250334, "Elixir of Fortitude", 45, "+200 health" }, { 250335, "Elixir of Greater Fortitude", 55, "+400 health" } },
    armor = { "Armor", { 3013, "Scroll of Protection", 1, "+60 armor" }, { 1478, "Scroll of Protection II", 15, "+120 armor" }, { 4421, "Scroll of Protection III", 30, "+180 armor" }, { 10305, "Scroll of Protection IV", 45, "+240 armor" },
        { 5997, "Elixir of Minor Defense", 1, "+50 armor" }, { 3389, "Elixir of Lesser Defense", 16, "+150 armor" },
        { 8951, "Elixir of Defense", 29, "+250 armor" }, { 13445, "Elixir of Greater Defense", 43, "+450 armor" },
        { 250329, "Elixir of the Phalanx", 55, "+500 armor, +400 health" } },
    regen = { "Health regen", { 3382, "Minor Troll's Blood Elixir", 1, "2 health every 5 s" }, { 3388, "Lesser Troll's Blood Elixir", 15, "6 health every 5 s" },
        { 3826, "Troll's Blood Elixir", 26, "12 health every 5 s" }, { 20004, "Major Troll's Blood Elixir", 53, "20 health every 5 s" } },
    -- bandages: by your First Aid, not your level
    bandage = { "Bandage", potion = true, skill = "First Aid", { 1251, "Linen Bandage", 1, "Bandage" }, { 2581, "Heavy Linen Bandage", 20, "Bandage" },
        { 3530, "Wool Bandage", 50, "Bandage" }, { 3531, "Heavy Wool Bandage", 75, "Bandage" }, { 6450, "Silk Bandage", 100, "Bandage" },
        { 6451, "Heavy Silk Bandage", 125, "Bandage" }, { 8544, "Mageweave Bandage", 150, "Bandage" }, { 8545, "Heavy Mageweave Bandage", 175, "Bandage" },
        { 14529, "Runecloth Bandage", 200, "Bandage" }, { 14530, "Heavy Runecloth Bandage", 225, "Bandage" } },
    -- food: each of these gives +5% XP from kills too (its tooltip says so)
    foodstr = { "XP food", food = true, { 2681, "Roasted Boar Meat", 1, "+5% kill XP, +1 Strength" }, { 2687, "Dry Pork Ribs", 5, "+5% kill XP, +3 Strength" },
        { 5480, "Lean Venison", 15, "+5% kill XP, +5 Strength" }, { 250074, "Bear Brisket", 25, "+5% kill XP, +10 Strength" },
        { 13932, "Poached Sunscale Salmon", 35, "+5% kill XP, +40 attack power" } },
    foodagi = { "XP food", food = true, { 2680, "Spiced Wolf Meat", 1, "+5% kill XP, +1 Agility" }, { 4592, "Longjaw Mud Snapper", 5, "+5% kill XP, +10 attack power" },
        { 12209, "Lean Wolf Steak", 15, "+5% kill XP, +5 Agility" }, { 8364, "Mithril Head Trout", 25, "+5% kill XP, +20 attack power" },
        { 13932, "Poached Sunscale Salmon", 35, "+5% kill XP, +40 attack power" }, { 250072, "Swiftstrike Steak", 45, "+5% kill XP, +20 Agility" } },
    foodsta = { "XP food", food = true, { 6888, "Herb Baked Egg", 1, "+5% kill XP, +1 Stamina" }, { 3665, "Curiously Tasty Omelet", 15, "+5% kill XP, +5 Stamina" },
        { 12215, "Heavy Kodo Stew", 25, "+5% kill XP, +10 Stamina" }, { 12218, "Monster Omelet", 35, "+5% kill XP, +15 Stamina" },
        { 250068, "Savory Turtle Stew", 45, "+5% kill XP, +20 Stamina" } },
    foodint = { "XP food", food = true, { 6888, "Herb Baked Egg", 1, "+5% kill XP, +1 Stamina" }, { 1082, "Redridge Goulash", 5, "+5% kill XP, +3 Intellect" },
        { 12210, "Roast Raptor", 15, "+5% kill XP, +5 Intellect" }, { 12216, "Spiced Chili Crab", 25, "+5% kill XP, +10 Intellect" },
        { 18254, "Runn Tum Tuber Surprise", 35, "+5% kill XP, +15 Intellect" }, { 249870, "Sage's Tea", 45, "+5% kill XP, +44 healing" } },
    foodspell = { "XP food", food = true, { 6888, "Herb Baked Egg", 1, "+5% kill XP, +1 Stamina" }, { 1082, "Redridge Goulash", 5, "+5% kill XP, +3 Intellect" },
        { 21072, "Smoked Sagefish", 10, "+5% kill XP, +4 spell damage" }, { 12210, "Roast Raptor", 15, "+5% kill XP, +5 Intellect" },
        { 274971, "Briny Seafood Stew", 25, "+5% kill XP, +14 spell damage" }, { 13931, "Nightfin Soup", 35, "+5% kill XP, +22 spell damage" },
        { 13933, "Lobster Stew", 45, "+5% kill XP, +28 spell damage" } },
    hpot = { "Healing potion", potion = true, { 118, "Minor Healing Potion", 1, "88 to 113 health" }, { 858, "Lesser Healing Potion", 3, "175 to 225 health" },
        { 929, "Healing Potion", 12, "350 to 450 health" }, { 1710, "Greater Healing Potion", 21, "569 to 731 health" },
        { 3928, "Superior Healing Potion", 35, "875 to 1125 health" }, { 13446, "Major Healing Potion", 45, "1313 to 2188 health" } },
    mpot = { "Mana potion", potion = true, { 2455, "Minor Mana Potion", 5, "140 to 180 mana" }, { 3385, "Lesser Mana Potion", 14, "280 to 360 mana" },
        { 3827, "Mana Potion", 22, "455 to 585 mana" }, { 6149, "Greater Mana Potion", 31, "700 to 900 mana" },
        { 13443, "Superior Mana Potion", 41, "900 to 1500 mana" }, { 13444, "Major Mana Potion", 49, "1350 to 2250 mana" } },
    -- (the other scrolls are with the elixirs for the same stat: only the strongest of the two counts)
    ssta = { "Scroll", scroll = true, { 1180, "Scroll of Stamina", 5, "+4 Stamina" }, { 1711, "Scroll of Stamina II", 20, "+8 Stamina" },
        { 4422, "Scroll of Stamina III", 35, "+12 Stamina" }, { 10307, "Scroll of Stamina IV", 50, "+16 Stamina" } },
}
for _, k in pairs(U.KINDS) do   -- (the elixirs and scrolls of a stat together: by level)
    local list = {}
    for i = 2, #k do list[#list + 1] = k[i] end
    table.sort(list, function(a, b) if a[3] ~= b[3] then return a[3] < b[3] end return a[1] < b[1] end)
    for i, e in ipairs(list) do k[i + 1] = e end
end

-- ---------------------------------------------------------------- your class, and how you play it
-- { key, label, attack = its kinds, food, the attack kinds that matter most (a star) }. The first is used until you pick another (in the window).
-- "stone": a sharpening stone or a weightstone, by the weapon in your main hand.
U.STYLES = {
    WARRIOR = { { "dps", "Damage", { "str", "agi", "ap", "stone" }, "foodstr", { "str", "agi", "ap", "stone" } }, { "tank", "Tank", { "str", "stone" }, "foodsta", { "stone" } } },
    PALADIN = { { "dps", "Damage", { "str", "agi", "ap", "stone" }, "foodstr", { "str", "agi", "ap", "stone" } }, { "heal", "Healer", { "heal", "int", "mp5", "manaoil" }, "foodint", { "heal", "manaoil" } },
        { "tank", "Tank", { "str", "spell", "wizoil" }, "foodsta", { "wizoil" } } },
    HUNTER = { { "dps", "Damage", { "agi", "mp5" }, "foodagi", { "agi" } } },
    ROGUE = { { "dps", "Damage", { "agi", "str", "ap", "stone" }, "foodagi", { "agi", "ap", "stone" } } },
    PRIEST = { { "dps", "Damage", { "spell", "shadow", "int", "mp5", "wizoil" }, "foodspell", { "spell", "shadow", "wizoil" } }, { "heal", "Healer", { "heal", "int", "mp5", "manaoil" }, "foodint", { "heal", "manaoil" } } },
    SHAMAN = { { "dps", "Melee", { "str", "agi", "ap", "mp5" }, "foodstr", { "str", "agi", "ap" } }, { "caster", "Caster", { "spell", "int", "mp5", "wizoil" }, "foodspell", { "spell", "wizoil" } },
        { "heal", "Healer", { "heal", "int", "mp5", "manaoil" }, "foodint", { "heal", "manaoil" } } },
    MAGE = { { "frost", "Frost", { "spell", "frost", "int", "mp5", "wizoil" }, "foodspell", { "spell", "frost", "wizoil" } }, { "fire", "Fire", { "spell", "fire", "int", "mp5", "wizoil" }, "foodspell", { "spell", "fire", "wizoil" } },
        { "arcane", "Arcane", { "spell", "int", "mp5", "wizoil" }, "foodspell", { "spell", "wizoil" } } },
    WARLOCK = { { "dps", "Damage", { "spell", "shadow", "fire", "int", "wizoil" }, "foodspell", { "spell", "shadow", "wizoil" } } },
    DRUID = { { "cat", "Cat", { "agi", "str", "ap" }, "foodagi", { "agi", "str", "ap" } }, { "bear", "Bear", { "agi", "str" }, "foodsta", { "agi" } },
        { "caster", "Caster", { "spell", "int", "mp5", "wizoil" }, "foodspell", { "spell", "wizoil" } }, { "heal", "Healer", { "heal", "int", "mp5", "manaoil" }, "foodint", { "heal", "manaoil" } } },
}
U.DEFENCE = { "health", "armor", "regen", "ssta" }
-- what a class's own buff makes useless: Power Word: Fortitude over a Stamina scroll (not over the health elixirs: health,
-- not Stamina), Arcane Intellect over the Intellect elixirs and scrolls. Not shown for that class at all.
U.OWN = { PRIEST = { ssta = true }, MAGE = { int = true } }
local function Useless(key) return U.OWN[Class()] ~= nil and U.OWN[Class()][key] == true end
-- The star: food for its XP, your main damage or healing, and what keeps you standing. Not the weakest ones, that give
-- next to nothing.
U.STAR_DEFENCE = { health = true, armor = true, regen = true }
-- (from level 15 they aren't shown either, unless you carry one)
U.WEAK_FROM = 15
U.WEAK = { [3383] = true, [2454] = true, [2457] = true, [247754] = true, [250330] = true, [2458] = true, [5997] = true, [3382] = true }
function U.Main(s, key)
    for _, k in ipairs(s[5]) do if k == key then return true end end
    return false
end
function U.Star(l, it)
    if not it or U.WEAK[it.id] then return false end
    local s = U.Style()
    return l.food == true or U.STAR_DEFENCE[l.key] == true or (s ~= nil and U.Main(s, l.key))
end
local NO_MANA = { WARRIOR = true, ROGUE = true }

function U.Style()
    local list = U.STYLES[Class()]
    if not list then return nil end
    local t = type(db().consStyle) == "table" and db().consStyle[Class()]
    for _, s in ipairs(list) do if s[1] == t then return s end end
    return list[1]
end
function U.SetStyle(key)
    if type(db().consStyle) ~= "table" then db().consStyle = {} end
    db().consStyle[Class()] = key
    if ns.LevelDirty then ns.LevelDirty() end
    U.Paint()
end

-- the main hand: a mace or a staff takes a weightstone, the rest a sharpening stone
local function StoneKind()
    local id = Call(GetInventoryItemID, "player", 16)
    if not id then return "sharp" end
    local ok, _, _, _, _, _, cls, sub = pcall((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
    cls, sub = ok and tonumber(Plain(cls)), ok and tonumber(Plain(sub))
    if cls == 2 and (sub == 4 or sub == 5 or sub == 10) then return "blunt" end
    return "sharp"
end

-- ---------------------------------------------------------------- the items
-- its name and level as the game says them (asked for when not loaded yet: ours meanwhile)
local asked = {}
local named = {}   -- [item ID] = { name, level }: once the game has said them (they don't change; the list is built several times a second)
local function NameLevel(e)
    local c = named[e[1]]
    if c then return c[1], c[2] end
    local n, _, _, _, lvl = Call((C_Item and C_Item.GetItemInfo) or GetItemInfo, e[1])
    if type(n) ~= "string" or n == "" then
        if GetTime() - (asked[e[1]] or -100) > 30 then
            asked[e[1]] = GetTime()
            Call(C_Item and C_Item.RequestLoadItemDataByID, e[1])
        end
        return e[2], e[3]
    end
    lvl = tonumber(lvl)
    lvl = (lvl and lvl > 0) and lvl or e[3]
    named[e[1]] = { n, lvl }
    return n, lvl
end
local function Count(id) return tonumber((Call((C_Item and C_Item.GetItemCount) or GetItemCount, id))) or 0 end
local function One(e, skill)
    local name, lvl = NameLevel(e)
    if skill then lvl = e[3] end
    return { id = e[1], name = name, level = lvl, gives = e[4], count = Count(e[1]), n = tonumber(e[4]:match("%d+")) or 0 }
end
-- your skill in a profession; nil: you don't have it
local function Skill(want)
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local idx = { GetProfessions() }
    for i = 1, 7 do   -- (nil where you have none)
        if idx[i] then
            local name, _, n = Call(GetProfessionInfo, idx[i])
            if name == want then return tonumber(n) end
        end
    end
end
-- one kind for you now: { kind, label, now = the best you can use, have = the best you can use that you carry, next = the one after }
function U.Line(kind, at)   -- (at: as it is at that level; nil: yours)
    local key = kind
    if kind == "stone" then kind = StoneKind() end
    local k = U.KINDS[kind]
    if not k then return nil end
    local you = at or Level()
    if k.skill then
        you = Skill(k.skill)
        if not you then return nil end
    end
    local line = { key = key, skill = k.skill, kind = kind, label = k[1], you = you, weapon = k.weapon, food = k.food, potion = k.potion, scroll = k.scroll }
    local function Better(it, than) return not than or it.n > than.n or (it.n == than.n and it.level >= than.level) end
    local later = {}
    for i = 2, #k do
        local it = One(k[i], k.skill)
        if it.level > you then later[#later + 1] = it
        else
            if Better(it, line.now) then line.now = it end
            if it.count > 0 and Better(it, line.have) then line.have = it end
        end
    end
    for _, it in ipairs(later) do   -- (the first one that beats what you can use now)
        if Better(it, line.now) and (not line.next or it.level < line.next.level) then line.next = it end
    end
    if line.now and U.WEAK[line.now.id] and (at or Level()) >= U.WEAK_FROM and not line.have and not U.OnBar(key) then line.now = nil end
    return line
end
-- the attack kinds for how you play, and any you've ticked for the bar besides (a healing elixir while you play damage).
-- An oil or a stone ticked: that one, not the style's own.
function U.Attack(s)
    local out, has, oil = {}, {}, nil
    for key in pairs(U.WEAPON) do if U.OnBar(key) then oil = key end end
    local function Add(key)
        if not has[key] and not (oil and U.WEAPON[key] and key ~= oil) then has[key] = true; out[#out + 1] = key end
    end
    for _, key in ipairs(s[3]) do Add(key) end
    for _, o in ipairs(U.STYLES[Class()] or {}) do
        for _, key in ipairs(o[3]) do if U.OnBar(key) then Add(key) end end
    end
    return out
end
-- all of yours: { { head, lines } … }
function U.Groups()
    local s = U.Style()
    if not s then return {} end
    local function Lines(list)
        local out = {}
        for _, kind in ipairs(list) do
            local l = not Useless(kind) and U.Line(kind)
            if l and (l.now or l.next) then out[#out + 1] = l end
        end
        return out
    end
    local eat = { s[4], "hpot" }
    if not NO_MANA[Class()] then eat[#eat + 1] = "mpot" end
    eat[#eat + 1] = "bandage"
    return { { "ATTACK", Lines(U.Attack(s)) }, { "DEFENCE", Lines(U.DEFENCE) }, { "FOOD AND HEALING", Lines(eat) } }
end

-- ---------------------------------------------------------------- what you have on
-- your buffs, by spell ID and name; kept from the last sure look (hidden in a fight)
local on = { ids = {}, names = {} }
local function ReadOn()
    if ns.AurasUnsure and ns.AurasUnsure() then return end
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    local ids, names = {}, {}
    for i = 1, 60 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or type(a) ~= "table" then break end
        local id, name = Plain(a.spellId), Plain(a.name)
        local ends = tonumber(Plain(a.expirationTime))
        ends = ends and ends > 0 and ends or true   -- (when it runs out; true: it doesn't)
        if id then ids[id] = ends end
        if type(name) == "string" then names[name] = ends end
    end
    on.ids, on.names = ids, names
end
-- an item's spell: its name and ID, kept once the game gives the ID (it doesn't change)
local spells = {}
function U.ItemSpell(item)
    local c = spells[item]
    if c then return c[1], c[2] end
    local name, id = Call((C_Item and C_Item.GetItemSpell) or GetItemSpell, item)
    if type(name) == "string" and id then spells[item] = { name, id } end
    return name, id
end
-- is it on you, when it runs out (nil: not known), and how much it gives (nil: not known – an oil or a stone)
local function IsOn(line)
    local yes, till, most = false, nil, nil
    local function Yes(ends, e)   -- (the strongest of them)
        local n = tonumber(e[4]:match("%d+")) or 0
        if not yes or n > most then yes, till, most = true, type(ends) == "number" and ends or nil, n end
    end
    if line.weapon then
        local has, ms = Call(GetWeaponEnchantInfo)
        ms = tonumber(ms)
        return has == true, has == true and ms and ms > 0 and GetTime() + ms / 1000 or nil
    end
    if line.food then return ns.levelBonus ~= nil and (ns.levelBonus.food or 0) > 0 end   -- (Well Fed, as the XP boosts see it)
    local k = U.KINDS[line.kind]
    for i = 2, #k do
        local name, id = U.ItemSpell(k[i][1])
        -- (by its name only when its spell isn't known: a scroll's buff and an elixir's can share one)
        if id then
            if on.ids[id] then Yes(on.ids[id], k[i]) end
        else
            local e = (type(name) == "string" and on.names[name]) or on.names[k[i][2]]
            if e then Yes(e, k[i]) end
        end
    end
    return yes, till, most
end
-- a better one than you're on, or carry: that you carry it already ("use"), or to buy ("buy"); nil: you're on the best
local function Better(l, isOn, n)
    if not l.now then return nil end
    if isOn and n then
        if l.have and l.have.n > n then return "use" end
        return l.now.n > n and "buy" or nil
    end
    return l.have and l.now.n > l.have.n and "buy" or nil
end

-- ---------------------------------------------------------------- the icon on the XP boosts
local function Names(list)
    local t = {}
    for i = 1, math.min(3, #list) do t[i] = list[i] end
    return table.concat(t, ", ") .. (#list > 3 and (" and " .. #list - 3 .. " more") or "")
end
-- one oil or stone on a weapon at a time: with one of them ticked the others can't be
U.WEAPON = { wizoil = true, manaoil = true, stone = true }
function U.Blocked(key)
    if not U.WEAPON[key] or U.OnBar(key) then return false end
    for k in pairs(U.WEAPON) do if U.OnBar(k) then return true end end
    return false
end
-- what you've ticked for the bar (Settings > XP boosts), each class its own: an icon of its own for each
function U.OnBar(key)
    if key == "hpot" or key == "mpot" or key == "bandage" then return false end   -- (not for the bar)
    local t = type(db().consBar) == "table" and db().consBar[Class()]
    return type(t) == "table" and t[key] == true
end
function U.SetOnBar(key, v)
    if type(db().consBar) ~= "table" then db().consBar = {} end
    local t = db().consBar
    if type(t[Class()]) ~= "table" then t[Class()] = {} end
    t = t[Class()]
    if v and U.WEAPON[key] then for k in pairs(U.WEAPON) do t[k] = nil end end   -- (one of them at a time)
    t[key] = v and true or nil
    if ns.LevelDirty then ns.LevelDirty() end
end
-- what your class can tick, however you play it: { key, label, hint } – not food, it has its icon already, nor potions and bandages
function U.Choices()
    local out, seen = {}, {}
    local function Add(key, star)
        if Useless(key) then return end
        if seen[key] then
            if star then seen[key].star = true end
            return
        end
        local k = U.KINDS[key == "stone" and "sharp" or key]
        local c = { key = key, label = k.scroll and k[2][2] or k[1], star = star }
        c.first, c.last = k[2], k[#k]
        seen[key], out[#out + 1] = c, c
    end
    for _, s in ipairs(U.STYLES[Class()] or {}) do for _, key in ipairs(s[3]) do Add(key, U.Main(s, key)) end end
    for _, key in ipairs(U.DEFENCE) do Add(key, U.STAR_DEFENCE[key]) end
    for _, c in ipairs(out) do
        c.hint = (c.star and "One of the most important. " or "") .. (c.first == c.last and c.first[2] or (c.first[2] .. " to " .. c.last[2]))
        if U.WEAPON[c.key] then c.hint = c.hint .. ". One oil or stone at a time" end
    end
    return out
end
local function Option(l)
    local h = l.have
    if not h then return nil end
    -- (an oil or a stone: on your main hand)
    return { id = h.id, name = h.name, count = h.count, macro = l.weapon and ("/use item:" .. h.id .. "\n/use 16") or nil }
end
-- one of your own icons: green with its clock, red when you carry it and don't have it on, grey when you're out of it
local function OwnRow(l)
    local isOn, ends, n = IsOn(l)
    if l.potion then isOn = false end
    local better = Better(l, isOn, n)
    local left = ends and ends - GetTime() or nil
    if left and left <= 0 then left = nil end
    local use, t = Option(l), {}
    if better == "use" then t[1] = "You have a weaker one on, and carry this."
    elseif isOn then t[1] = "You have it on." elseif l.potion then t[1] = use and "You have " .. use.count .. "." or "You have none."
    else t[1] = use and "You carry it, but don't have it on." or "You have none." end
    if not use then t[#t + 1] = "To buy: " .. l.now.name .. " (" .. l.now.gives .. ")." end
    if use and better == "buy" then t[#t + 1] = "|cffffd100Better for your level: " .. l.now.name .. " (" .. l.now.gives .. ").|r" end
    if l.next then t[#t + 1] = "Next: " .. l.next.name .. ", " .. (l.skill or "level") .. " " .. l.next.level .. "." end
    if not use then t[#t + 1] = "Click: the whole list (/wx buy)." end
    local it = l.have or l.now
    local state = "info"
    if better == "use" then state = "todo"
    elseif isOn or (use and l.potion) then state = (better or (left and left < 120)) and "wait" or "ok"   -- (yellow till you've changed to the better one)
    elseif use then state = "todo" end
    return { state = state,
        name = it.name, slot = "cons:" .. l.key, icon = ns.ItemIcon(it.id) or "Interface\\Icons\\INV_Potion_61",
        text = table.concat(t, "\n"), timer = left, ends = left and ends or nil,
        count = use and use.count > 1 and tostring(use.count) or nil,
        buy = l.now, use = use, options = use and { use } or {}, picks = isOn and not better and use and { [use.id] = true } or {} }
end
-- Yours first, then the rest in one icon. Food isn't there (it has its own), nor in that one potions and bandages
-- (for when you need them) or scrolls to buy (one may be an elixir's double).
function U.StripRows()
    ReadOn()
    local rows = {}
    local options, missing, buy, soon, active, marks = {}, {}, {}, {}, 0, {}
    local pick = type(db().levelPick) == "table" and db().levelPick.cons
    local use, first
    for g, group in ipairs(U.Groups()) do
        for _, l in ipairs(group[2]) do
            if l.food then   -- (its own icon)
            elseif U.OnBar(l.key) then
                if l.now then rows[#rows + 1] = OwnRow(l) end
            elseif g <= 2 then
                local isOn, _, n = IsOn(l)
                local better = Better(l, isOn, n)
                if better == "use" then isOn = false end
                if isOn then active = active + 1 end
                local o = Option(l)
                if o then
                    options[#options + 1] = o
                    if isOn then marks[o.id] = true
                    else
                        missing[#missing + 1] = o.name
                        if not use or pick == o.id then use = o end
                    end
                end
                if l.now and not l.scroll and (better == "buy" or (not o and not isOn)) then
                    buy[#buy + 1] = l.now.name
                    first = first or l.now
                end
                if l.next and l.next.level - Level() <= 3 and l.next.count == 0 and not l.scroll then
                    soon[#soon + 1] = l.next.name .. " (" .. l.next.level .. ")"
                end
            end
        end
    end
    if db().levelCons == false then return rows end
    local t = {}
    if #missing > 0 then t[#t + 1] = "You carry, but don't have on: " .. Names(missing) .. "." end
    if #buy > 0 then t[#t + 1] = "To buy for your level: " .. Names(buy) .. "." end
    if #soon > 0 then t[#t + 1] = "To buy for your next levels: " .. Names(soon) .. "." end
    if #t == 0 then t[1] = "You have on all you can use." end
    if not use then t[#t + 1] = "Click: the whole list (/wx buy)." end
    rows[#rows + 1] = { state = #missing > 0 and "wait" or (active > 0 and "ok" or "info"), name = "Elixirs and oils", slot = "cons",
        icon = ns.ItemIcon((use and use.id) or (options[1] and options[1].id) or 3391) or "Interface\\Icons\\INV_Potion_61",
        text = table.concat(t, "\n"), count = #missing > 0 and tostring(#missing) or nil,
        buy = first, use = use, options = options, picks = marks }
    return rows
end

-- ---------------------------------------------------------------- the auction house
-- Shift-click an icon on the XP boosts, or click one in the window: its name in the auction house's own search, and
-- the search started. You buy it there yourself.
function U.AuctionOpen()
    for _, f in ipairs({ AuctionHouseFrame or false, AuctionFrame or false }) do
        if f and f.IsShown and f:IsShown() then return f end
    end
end
-- what a bar icon is for buying: an elixir's or oil's best for you, the best XP food, a tent
function U.ToBuy(row)
    if not row then return nil end
    if row.buy then return row.buy end
    if row.slot == "food" then
        local s = U.Style()
        local l = s and U.Line(s[4])
        return l and l.now
    elseif row.slot == "tent" then return { id = 279978, name = ns.ItemName and ns.ItemName(279978, "Camp Tent") or "Camp Tent" } end
end
-- The search finds the name inside others too: "Recipe: Minor Mageblood Elixir". When something of another type than
-- the item came along, the same search once more for its type only (the game's own filter) – as soon as it takes one.
local only
local function TypeOf(id)
    local ok, _, _, _, _, _, cls = pcall((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
    return ok and tonumber(Plain(cls)) or nil
end
local function OnlyItsType()
    local A, f = C_AuctionHouse, U.AuctionOpen()
    if not (only and A and A.SendBrowseQuery and A.GetBrowseResults) then return end
    local box = f and f.SearchBar and f.SearchBar.SearchBox
    -- (too long ago, the auction house shut, or you've typed something else since)
    if not box or GetTime() - only.at > 10 or box:GetText() ~= only.name then only = nil return end
    if not only.mixed then
        local list = Call(A.GetBrowseResults)
        if type(list) ~= "table" or #list == 0 then return end
        for _, x in ipairs(list) do
            local id = type(x.itemKey) == "table" and tonumber(Plain(x.itemKey.itemID))
            local cls = id and TypeOf(id)
            if cls and cls ~= only.cls then only.mixed = true end
        end
        if not only.mixed then only = nil return end
    end
    if A.IsThrottledMessageSystemReady and Call(A.IsThrottledMessageSystemReady) == false then return end   -- (its event comes)
    local q = { searchString = only.name, filters = {}, itemClassFilters = { { classID = only.cls } },
        sorts = { { sortOrder = Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Name or 1, reverseSort = false } } }
    only = nil
    A.SendBrowseQuery(q)
end
local ahEv = CreateFrame("Frame")
for _, e in ipairs({ "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_THROTTLED_SYSTEM_READY" }) do pcall(ahEv.RegisterEvent, ahEv, e) end
ahEv:SetScript("OnEvent", function(_, e)
    if not only then return end
    if e == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or only.mixed then ns.Safe("consumables", OnlyItsType) end
end)
function U.Find(it)
    if not (it and it.name) then return end
    local f = U.AuctionOpen()
    if not f then ns.Print("Open the auction house first, then shift-click finds " .. it.name .. " there.") return end
    if f == AuctionHouseFrame then
        local bar = f.SearchBar
        -- (on another of its tabs: to the buying one)
        local mode = AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy
        if mode and f.SetDisplayMode and bar and not bar:IsVisible() then pcall(f.SetDisplayMode, f, mode) end
        local box = bar and bar.SearchBox
        if box and box.SetText then
            box:SetText(it.name)
            if box.ClearFocus then box:ClearFocus() end
            local cls = it.id and TypeOf(it.id)
            only = cls and { name = it.name, cls = cls, at = GetTime() } or nil
            if bar.StartSearch then if pcall(bar.StartSearch, bar) then return end end
            if bar.SearchButton and bar.SearchButton.Click then bar.SearchButton:Click() return end
        end
    elseif BrowseName and BrowseName.SetText then   -- (the old one)
        if AuctionFrameTab1 and AuctionFrameBrowse and not AuctionFrameBrowse:IsShown() then AuctionFrameTab1:Click() end
        BrowseName:SetText(it.name)
        if BrowseSearchButton and BrowseSearchButton.Click then BrowseSearchButton:Click() return end
    end
    ns.Print("Couldn't search the auction house by itself. Type " .. it.name .. " in its search.")
end
-- for the auction house's Buy (Prices.lua): the best for you of what you've ticked, has a star, or is your XP food
function U.BuyList()
    local out = {}
    for _, group in ipairs(U.Groups()) do
        for _, l in ipairs(group[2]) do
            local xp = l.food and Level() < ((ns.MaxLevel and ns.MaxLevel()) or 60)   -- (XP food: not at the top)
            if l.now and (xp or not l.food and U.OnBar(l.key) or not l.food and U.Star(l, l.now)) then out[#out + 1] = l.now end
        end
    end
    return out
end
function U.FindTip(it)
    if it and U.AuctionOpen() then GameTooltip:AddLine("|cffffd100Shift-click:|r find " .. it.name .. " in the auction house", 1, 1, 1, true) end
end

-- ---------------------------------------------------------------- the window
local W, PAD, ROW, COL = 640, 16, 32, 300
local win
local function Text(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj(font))
    fs.wxFont = true
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end
local function Cell(f)
    local c = CreateFrame("Frame", nil, f)
    c:SetSize(COL, ROW - 2)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(24, 24)
    c.icon:SetPoint("LEFT", c, "LEFT", 0, 0)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.right = Text(c, "GameFontHighlightSmall", "RIGHT")
    c.right:SetPoint("TOPRIGHT", c, "TOPRIGHT", -8, -2)
    c.right:SetWidth(84)
    c.name = Text(c, "GameFontHighlight")
    c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 8, 1)
    c.name:SetPoint("RIGHT", c.right, "LEFT", -4, 0)
    c.gives = Text(c, "GameFontDisableSmall")
    c.gives:SetPoint("BOTTOMLEFT", c.icon, "BOTTOMRIGHT", 8, -1)
    c.gives:SetWidth(COL - 40)
    c:EnableMouse(true)
    c:SetScript("OnEnter", function(self)
        if not self.it then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.it.id)) then GameTooltip:SetText(self.it.name) end
        if self.line.weapon then
            GameTooltip:AddLine("Goes on your weapon, in place of another oil or stone.", 0.7, 0.7, 0.7, true)
        end
        if U.AuctionOpen() then GameTooltip:AddLine("|cffffd100Click:|r find it in the auction house", 1, 1, 1) end
        GameTooltip:Show()
    end)
    c:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" and self.it and (U.AuctionOpen() or IsShiftKeyDown()) then ns.Safe("consumables", U.Find, self.it) end
    end)
    c:SetScript("OnLeave", GameTooltip_Hide)
    return c
end
local function Fill(c, line, it, right)
    c.line, c.it = line, it
    c.icon:SetTexture(it and (ns.ItemIcon(it.id) or "Interface\\Icons\\INV_Misc_QuestionMark") or nil)
    c.name:SetText(it and ((U.Star(line, it) and "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:14:14|t " or "") .. it.name) or "|cff808080Nothing worth it yet|r")
    c.gives:SetText(it and it.gives or line.label)
    c.right:SetText(right or "")
    c:Show()
end
local function Build()
    local f = CreateFrame("Frame", "WatchXConsumables", UIParent)
    win = f
    f:Hide()
    f:SetSize(W, 400)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); K.SavePoint(self, "consPoint") end)
    K.LoadPoint(f, "consPoint", { "CENTER", "CENTER", 0, 40 })
    K.Window(f, "What to use and buy")
    tinsert(UISpecialFrames, "WatchXConsumables")   -- (Esc shuts it)
    K.CloseX(f)
    f.sub = Text(f, "GameFontDisableSmall")
    f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -40)
    f.style = K.Button(f, "", 130, 22)
    f.style:SetPoint("TOPRIGHT", f, "TOPRIGHT", -44, -34)
    ns.PickButton(f.style, "How you play", function() return U.STYLES[Class()] or { { "", "?" } } end,
        function() local s = U.Style() return s and s[1] or "" end, U.SetStyle)
    f.nowHead, f.nextHead = Text(f, "GameFontNormal"), Text(f, "GameFontNormal")
    f.nowHead:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -64)
    f.nextHead:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + COL + 8, -64)
    f.nowHead:SetText("Use now")
    f.nextHead:SetText("Buy next")
    f.note = Text(f, "GameFontDisableSmall")
    f.note:SetText("A star: matters most. Of one kind only the strongest counts. Pick what goes on the bar in Settings > XP boosts.")
    f.heads, f.now, f.next = {}, {}, {}
end
function U.Paint()
    local f = win
    if not (f and f:IsShown()) then return end
    ReadOn()
    local you, y, n = Level(), -84, 0
    f.sub:SetText("Level " .. you .. ". Green is on you now, orange is what you're out of.")
    for g, group in ipairs(U.Groups()) do
        local h = f.heads[g] or Text(f, "GameFontDisableSmall")
        f.heads[g] = h
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y - 4)
        h:SetText(group[1])
        y = y - 20
        for _, l in ipairs(group[2]) do
            n = n + 1
            local a, b = f.now[n] or Cell(f), f.next[n] or Cell(f)
            f.now[n], f.next[n] = a, b
            a:ClearAllPoints(); a:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + COL + 8, y)
            local have = l.now and l.now.count or 0
            local isOn = not l.potion and l.now and IsOn(l)
            Fill(a, l, l.now, l.now and (isOn and "|cff40ff40on you|r" or have > 0 and ("you have " .. have) or "|cffff9933buy|r"))
            if l.next then
                local far = l.next.level - l.you
                Fill(b, l, l.next, l.next.count > 0 and ("|cff40ff40you have " .. l.next.count .. "|r")
                    or ((far <= 3 and "|cffffd100" or "|cff999999") .. (l.skill or "level") .. " " .. l.next.level .. "|r"))
            else b.it = nil; b:Hide() end
            y = y - ROW
        end
    end
    for i = n + 1, #f.now do f.now[i]:Hide(); f.next[i]:Hide() end
    f.note:ClearAllPoints(); f.note:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y - 8)
    f:SetHeight(-y + 32)
end
function U.Open()
    if not win then Build() end
    win:SetShown(not win:IsShown())
    U.Paint()
end

-- ---------------------------------------------------------------- a new level: something better
-- After the fight, once: what you can use now that you couldn't, and what it's instead of. Of the kinds you've ticked
-- for the bar (none: the ones with a star) and food. Use: when you carry it; Find: in the auction house.
local function Me() return tostring(Plain(UnitName("player")) or "?") .. "-" .. tostring(GetRealmName and Plain(GetRealmName()) or "") end
local function Seen(v)
    if type(db().consSeen) ~= "table" then db().consSeen = {} end
    if v then db().consSeen[Me()] = v end
    return tonumber(db().consSeen[Me()])
end
function U.News(from, to)
    local s, out = U.Style(), {}
    if not s then return out end
    local keys, any = {}, false
    for _, list in ipairs({ U.Attack(s), U.DEFENCE }) do
        for _, key in ipairs(list) do
            if not Useless(key) then
                keys[#keys + 1] = key
                if U.OnBar(key) then any = true end
            end
        end
    end
    keys[#keys + 1] = s[4]
    for _, key in ipairs(keys) do
        local l = U.Line(key, to)
        if l and l.now and (l.food or U.OnBar(key) or (not any and U.Star(l, l.now))) then
            local was = U.Line(key, from).now
            if not was or was.id ~= l.now.id then out[#out + 1] = { line = l, it = l.now, was = was } end
        end
    end
    return out
end
local ask
local AW, AROW = 430, 40
local function AskBox()
    ask = CreateFrame("Frame", "WatchXNewConsumables", UIParent)
    ask:Hide()
    ask:SetSize(AW, 120)
    ask:SetFrameStrata("HIGH")
    ask:SetToplevel(true)
    ask:SetClampedToScreen(true)
    ask:SetMovable(true)
    ask:EnableMouse(true)
    ask:RegisterForDrag("LeftButton")
    ask:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
    ask:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if not InCombatLockdown() then K.SavePoint(self, "consAskPoint") end
    end)
    K.LoadPoint(ask, "consAskPoint", { "CENTER", "CENTER", 0, 160 })
    ask.title = K.Window(ask, "")
    K.CloseX(ask, function() U.AskDone() end)
    ask.rows = {}
    ask.ok = K.Button(ask, "OK", 80, 24, function() U.AskDone() end)
    ask.ok:SetPoint("BOTTOMRIGHT", ask, "BOTTOMRIGHT", -PAD, 14)
    ask.all = K.Button(ask, "The whole list", 120, 24, function()
        U.AskDone()
        if not (win and win:IsShown()) then U.Open() end
    end)
    ask.all:SetPoint("RIGHT", ask.ok, "LEFT", -8, 0)
end
function U.AskDone()
    if InCombatLockdown() then return end   -- (it hides as a fight starts: its Use buttons are the game's)
    if ask then ask:Hide() end
    Seen(Level())
end
local function AskRow(i)
    local r = CreateFrame("Frame", nil, ask)
    r:SetSize(AW - 2 * PAD, AROW - 4)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(28, 28)
    r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.name, r.was = Text(r, "GameFontHighlight"), Text(r, "GameFontDisableSmall")
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, 0)
    r.name:SetWidth(AW - 2 * PAD - 116)
    r.was:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 0)
    r.was:SetWidth(AW - 2 * PAD - 116)
    r.find = K.Button(r, "Find", 70, 22, function() ns.Safe("consumables", U.Find, r.it) end)
    r.find:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    local b = CreateFrame("Button", "WatchXNewConsumable" .. i, r, "SecureActionButtonTemplate")
    b:SetSize(70, 22)
    b:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "macro")
    if ns.StyleButton then ns.StyleButton(b) end
    b:SetNormalFontObject(ns.FontObj("GameFontNormal"))
    b:SetHighlightFontObject(ns.FontObj("GameFontHighlight"))
    b:SetText("Use")
    r.use = b
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.it.id)) then GameTooltip:SetText(self.it.name) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end
function U.Ask(list, level)
    if InCombatLockdown() then return end
    if not ask then AskBox() end
    ask.title:SetText("New at level " .. level .. ": time to change")
    local y = -44
    for i, x in ipairs(list) do
        local r = ask.rows[i] or AskRow(i)
        ask.rows[i] = r
        r.it = x.it
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", ask, "TOPLEFT", PAD, y)
        r.icon:SetTexture(ns.ItemIcon(x.it.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
        r.name:SetText(x.it.name .. "  |cff40ff40" .. x.it.gives .. "|r")
        r.was:SetText((x.was and ("instead of " .. x.was.name) or "new for you") .. (x.it.count > 0 and (", you have " .. x.it.count) or ", none in your bags"))
        local has = x.it.count > 0
        r.use:SetAttribute("macrotext", has and ("/use item:" .. x.it.id .. (x.line.weapon and "\n/use 16" or "")) or "")
        r.use:SetShown(has and not x.line.potion)
        r.find:SetShown(not has)
        r:Show()
        y = y - AROW
    end
    for i = #list + 1, #ask.rows do ask.rows[i]:Hide() end
    ask:SetHeight(-y + 50)
    ask:Show()
end
local function InPvP()
    local _, kind = IsInInstance()
    return kind == "pvp" or kind == "arena"
end
-- is there something to say? Not in a fight, dead, or in a battleground: it comes after
function U.CheckLevel()
    if not db() then return end
    local seen, you = Seen(), Level()
    if not seen or seen > you or db().consAsk == false then Seen(you) return end
    if seen == you or InCombatLockdown() or (ns.AurasUnsure and ns.AurasUnsure()) or Plain(UnitIsDeadOrGhost("player")) == true then return end
    if InPvP() then return end
    local list = U.News(seen, you)
    if #list == 0 then Seen(you) return end
    U.Ask(list, you)
end
function U.Command(rest)
    if rest == "new" then   -- (to see it without a new level: what came in the last ten)
        if InCombatLockdown() then ns.Print("Not in a fight. Try again after it.") return end
        local list = U.News(math.max(1, Level() - 10), Level())
        if #list == 0 then ns.Print("Nothing new for you in the last ten levels.") return end
        return U.Ask(list, Level())
    end
    U.Open()
end
local lvEv = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD", "PLAYER_UNGHOST", "PLAYER_ALIVE", "BAG_UPDATE_DELAYED" }) do pcall(lvEv.RegisterEvent, lvEv, e) end
lvEv:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_REGEN_DISABLED" then
        if ask and ask:IsShown() then ask:Hide() end   -- (back after the fight: not said OK to yet)
        return
    end
    -- (open as you go into a battleground: gone, and back when you're out)
    if e == "PLAYER_ENTERING_WORLD" and InPvP() and ask and ask:IsShown() and not InCombatLockdown() then ask:Hide() end
    if not db() or (e == "BAG_UPDATE_DELAYED" and not (ask and ask:IsShown())) then return end   -- (bought: Find turns to Use)
    if Seen() == Level() and e ~= "PLAYER_LEVEL_UP" then return end
    C_Timer.After(e == "BAG_UPDATE_DELAYED" and 0.3 or 4, function() ns.Safe("consumables", U.CheckLevel) end)
end)

-- a name or level loaded, your bags, a new level: the open window again (once a moment, they come by the dozen)
local ev, queued = CreateFrame("Frame"), nil
for _, e in ipairs({ "GET_ITEM_INFO_RECEIVED", "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP", "PLAYER_EQUIPMENT_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") end
ev:SetScript("OnEvent", function()
    if queued or not (win and win:IsShown()) then return end
    queued = true
    C_Timer.After(0.5, function() queued = nil; ns.Safe("consumables", U.Paint) end)
end)
