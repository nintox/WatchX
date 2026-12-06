-- WatchX – Class procs: suggestions for "Your own buffs" – what you'd want to see light up besides your class's procs,
-- picked from a menu instead of typed: your race's own (Blood Fury, Berserking, Stoneform …), what your trinkets and
-- weapons give (read from the items you wear and carry: their Use: or Chance on hit: spell), the weapon enchants and
-- famous weapon procs (Crusader's Holy Strength …), and potions for PvP (Free Action …). One already added: ticked –
-- a click takes it away again.
local _, ns = ...
local S = {}
ns.ProcSuggest = S

local function Plain(v)
    if issecretvalue and v ~= nil and issecretvalue(v) then return nil end
    return v
end
local function SpellName(id)
    local f = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    if not f then return nil end
    local ok, n = pcall(f, id)
    n = ok and Plain(n) or nil
    return type(n) == "string" and n ~= "" and n or nil
end
local function SpellIcon(id)
    local f = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
    if not f then return nil end
    local ok, t = pcall(f, id)
    return ok and Plain(t) or nil
end

-- your race's own (by the race's file name): { name, spell ID }
S.RACE = {
    Human = { { "Perception", 20600 } },
    Dwarf = { { "Stoneform", 20594 } },
    NightElf = { { "Shadowmeld", 20580 } },
    Orc = { { "Blood Fury", 20572 } },
    Scourge = { { "Will of the Forsaken", 7744 }, { "Cannibalize", 20577 } },
    Troll = { { "Berserking" } },   -- (its ID is the class's own: found by its name)
}
-- weapon enchants and well-known weapon procs: { buff's name, spell ID, what gives it, on your target? }
S.WEAPON = {
    { "Holy Strength", 20007, "Crusader enchant" },
    { "Haste", 21165, "Empyrean Demolisher" },
    { "Felstriker", 16551, "Felstriker" },
    { "Spell Vulnerability", 23605, "Nightfall – on your target", true },
    { "Armor Shatter", 16928, "Annihilator – on your target", true },
    { "Icy Chill", 20005, "Icy Chill enchant – on your target", true },
}
-- potions you'd drink in PvP: by name (the buff's)
S.POTION = {
    { "Free Action", 6615, "Free Action Potion" },
    { "Living Free Action", 24364, "Living Action Potion" },
    { "Invulnerability", 3169, "Limited Invulnerability Potion" },
    { "Speed", 2379, "Swiftness Potion" },
    { "Mighty Rage", 17528, "Mighty Rage Potion" },
    { "Restoration", 11359, "Restorative Potion" },
}

-- an item's own spell (its Use:, or a weapon's Chance on hit:): name, spell ID
local function ItemSpell(itemID)
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not (f and itemID) then return nil end
    local ok, name, id = pcall(f, itemID)
    name, id = ok and Plain(name) or nil, ok and Plain(id) or nil
    if type(name) ~= "string" or name == "" then return nil end
    return name, tonumber(id)
end
local function ItemName(itemID)
    local f = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
    if not f then return nil end
    local ok, n = pcall(f, itemID)
    n = ok and Plain(n) or nil
    return type(n) == "string" and n or nil
end
-- the trinkets and weapons you wear (13, 14: trinkets · 16, 17, 18: weapons) and carry (bags 0–4)
local WEAR = { 13, 14, 16, 17, 18 }
local KEEP = { INVTYPE_TRINKET = true, INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND = true, INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true,
    INVTYPE_HOLDABLE = true }
local function EquipLoc(itemID)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not f then return nil end
    local ok, _, _, _, loc = pcall(f, itemID)
    return ok and Plain(loc) or nil
end
function S.Items()
    local seen, out = {}, {}
    local function take(itemID)
        itemID = tonumber(Plain(itemID))
        if not itemID or seen[itemID] then return end
        seen[itemID] = true
        if not KEEP[EquipLoc(itemID) or ""] then return end
        local spell, id = ItemSpell(itemID)
        if spell then out[#out + 1] = { spell, id, ItemName(itemID) or spell, false, item = itemID } end
    end
    for _, slot in ipairs(WEAR) do
        local ok, id = pcall(GetInventoryItemID, "player", slot)
        if ok then take(id) end
    end
    local C = C_Container
    if C and C.GetContainerNumSlots and C.GetContainerItemInfo then
        for bag = 0, 4 do
            local okN, n = pcall(C.GetContainerNumSlots, bag)
            for slot = 1, (okN and tonumber(Plain(n)) or 0) do
                local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
                if ok and type(info) == "table" then take(info.itemID) end
            end
        end
    end
    table.sort(out, function(a, b) return a[3] < b[3] end)
    return out
end

-- the groups for the menu: { title, { { buff, id, source, target }, … } }
function S.Groups()
    local g = {}
    local _, race = UnitRace("player")
    local mine = S.RACE[Plain(race) or ""]
    if mine then
        local t = {}
        for _, r in ipairs(mine) do t[#t + 1] = { r[2] and SpellName(r[2]) or r[1], r[2], "your race" } end
        g[#g + 1] = { "YOUR RACE", t }
    end
    local items = S.Items()
    if #items > 0 then g[#g + 1] = { "YOUR TRINKETS & WEAPONS", items } end
    g[#g + 1] = { "WEAPON ENCHANTS & PROCS", S.WEAPON }
    g[#g + 1] = { "POTIONS", S.POTION }
    return g
end

-- added already? (by its name, as the list keeps it)
function S.Added(name)
    local list = ns.db and ns.db.procCustom
    if type(list) ~= "table" then return false end
    name = tostring(name):lower()
    for _, c in ipairs(list) do
        if type(c) == "table" and type(c.name) == "string" and c.name:lower() == name then return true end
    end
    return false
end
-- one picked: added by its spell ID when this client knows it (the name the game gives it), else by its name
function S.Pick(e, after)
    local name = e[2] and SpellName(e[2]) or e[1]
    if S.Added(name) or S.Added(e[1]) then
        if ns.RemoveProcBuff then ns.RemoveProcBuff(S.Added(name) and name or e[1]) end
    elseif ns.AddProcBuff then
        ns.AddProcBuff(e[2] and SpellName(e[2]) and tostring(e[2]) or e[1], e[4] and true or false)
    end
    if after then after() end
end
function S.Menu(anchor, after)
    local items = {}
    for _, grp in ipairs(S.Groups()) do
        items[#items + 1] = { grp[1], head = true }
        for _, e in ipairs(grp[2]) do
            local name = e[2] and SpellName(e[2]) or e[1]
            local icon = SpellIcon(e[2] or e[1])
            local tick = (S.Added(name) or S.Added(e[1])) and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or ""
            local src = e[3] and e[3] ~= name and ("  |cff9d9d9d" .. e[3] .. "|r") or ""
            items[#items + 1] = { tick .. (icon and ("|T" .. icon .. ":14:14:0:0:64:64:5:59:5:59|t ") or "") .. name .. src,
                function() S.Pick(e, after) end }
        end
    end
    ns.ShowMenu(anchor, "Add a buff to watch  ·  ticked: added – click to take away", items)
end
