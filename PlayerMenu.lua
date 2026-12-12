-- WatchX – The game's own right-click menu on a player (their frame, the target, party, raid, a name in chat): "Avoid –
-- don't play with" for a friendly player (who you group with), and KOS for one you can attack.

local _, ns = ...
local Readable = ns.Plain

if not (Menu and Menu.ModifyMenu) then return end
local function KeyOf(ctx)
    if type(ctx) ~= "table" then return nil end
    local unit = Readable(ctx.unit)
    if type(unit) == "string" and Readable(UnitExists(unit)) and Readable(UnitIsPlayer(unit)) then
        local key, full = ns.PlayerKey(unit)
        if key then return key, full, unit end
    end
    -- a name (from chat): the game can give it hidden (a secret – not even to be compared): nothing then
    local name, server = Readable(ctx.name), Readable(ctx.server)
    if type(name) ~= "string" or name == "" then return nil end
    if not name:find("-", 1, true) and type(server) == "string" and server ~= "" then name = name .. "-" .. server end
    local key = ns.KeyFromName((name:gsub("%-", " ")))
    return key, (name:gsub("%-", " "))   -- (gsub's count would have come back as the unit)
end
local function Add(owner, root, ctx)
    local key, full, unit = KeyOf(ctx)
    if not key or (ns.IsMe and ns.IsMe(key)) then return end
    local r = ns.db and ns.db.enemies[key]
    root:CreateDivider()
    root:CreateTitle("WatchX")
    local avoid = r and r.avoid
    local good = r and r.good
    local hostile = unit and Readable(UnitCanAttack("player", unit)) == true
    -- one in your group: Liminal Passage to them first (Liminal.lua – a secure button over the entry), apart from
    -- the rest – a slip onto Avoid shouldn't be one row away
    if unit and not hostile and ns.Liminal and ns.Liminal.MenuEntry and ns.Liminal.MenuEntry(root, unit) then root:CreateDivider() end
    -- Avoid: friendly players (who you'd group with) – not an enemy, unless already on it (to take them off)
    local enemy = hostile or (not unit and r and ns.IsEnemyRecord(key, r))
    -- Good: the other way round – one you'd gladly play with again
    if good or not enemy then
        root:CreateButton(good and "Take off Good" or "|cff40ff40Good|r – good to play with", function()
            ns.EnemyRecord(key, full)
            ns.SetGood(key, not good)
            if not good then StaticPopup_Show("WATCHX_NOTE", full, nil, key) end   -- why: a note right away
            if ns.RefreshGoodCount then ns.RefreshGoodCount() end
            if ns.RefreshAvoidCount then ns.RefreshAvoidCount() end
        end)
    end
    if avoid or not enemy then
        root:CreateButton(avoid and "Take off Avoid" or "|cffff8040Avoid|r – don't play with", function()
            ns.EnemyRecord(key, full)
            ns.SetAvoid(key, not avoid)
            if not avoid then StaticPopup_Show("WATCHX_NOTE", full, nil, key) end   -- why: a note right away
            if ns.RefreshAvoidCount then ns.RefreshAvoidCount() end
        end)
    end
    if hostile or (r and r.kos) then
        root:CreateButton((r and r.kos) and "No longer KOS" or "|cffff3030KOS|r – kill on sight", function()
            ns.EnemyRecord(key, full)
            ns.SetKOS(key, not (r and r.kos))
        end)
    end
end
for _, tag in ipairs({ "MENU_UNIT_PLAYER", "MENU_UNIT_TARGET", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
        "MENU_UNIT_FRIEND", "MENU_UNIT_FOCUS", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER" }) do
    pcall(Menu.ModifyMenu, tag, function(owner, root, ctx) ns.Safe("player menu", Add, owner, root, ctx) end)
end
