-- WatchX – The setup guide (first start; /wx setup)
-- A page for each part of WatchX: a picture, what it does, how to find and use it, and ticks to switch each piece
-- on or off (the settings' own – they work at once). Skip keeps what's set: on a new install the Enemies list is on
-- and the rare scan off. Shown once by itself, after the first login; again from the settings or /wx setup.

local _, ns = ...
local K = ns.Kit
local CloseX, FlatButton, LOGO, SetButtonText, TH, Window = K.CloseX, K.Button, K.LOGO, K.SetText, K.TH, K.Window
local db = function() return ns.db end

local W, H, IMG_W, IMG_H, RX, RW = 820, 548, 384, 192, 424, 376
local IMG = "Interface\\AddOns\\WatchX\\Media\\Wizard\\"
local wz, page = nil, 1
local function Mage() local _, c = UnitClass("player"); return c == "MAGE" end
-- at: where it is in the settings, when not on the page's own one (AT)
local function Tick(label, hint, get, set, shown, at) return { label, hint, get, set, shown, at } end
local function RogueDruid() local _, c = UnitClass("player"); return c == "ROGUE" or c == "DRUID" end
local function Druid() return select(2, UnitClass("player")) == "DRUID" end
local function Res() if ns.RefreshResources then ns.RefreshResources() end end
local function Where(m) return function() return ns.Flow ~= nil and ns.Flow.Where() == m end end
local function SetWhere(m) return function(v) if v and ns.Flow then ns.Flow.SetWhere(m) end end end   -- (one of three: on stays on)
-- where each page's ticks are in the settings later (with more choices there)
local AT = { ["The Enemies list"] = "Enemies list", ["Warning cards"] = "Enemies list › Warnings",
    ["KOS, bounties and the Killboard"] = "KOS & bounties", ["The map"] = "Guild on the map",
    ["Your bars"] = "WatchX (Your bars) – each its own page", ["Health & power"] = "Health & power", ["Combat text"] = "Combat text",
    ["Your class"] = "Procs & cooldowns", ["Leveling and more"] = "XP boosts, Buff warnings, Rebuff icons",
    ["Teleports and portals"] = "WatchX (Your class)", ["Rare scan and phone alerts"] = "Alerts & scan", ["All set"] = "WatchX (Minimap & the game)" }
local PAGES = {
    { title = "Welcome to WatchX", logo = true,
      text = "A PvP addon for World of Warcraft: Forever.\n\nWatchX keeps an eye on the players around you, warns you about the ones that matter – kill on sight, bounties, stealth – and shares what you see with your guild and friends.\n\nThis guide takes a minute: one page for each part, with a picture and ticks to switch it on or off. You can change all of it later in the settings.",
      how = { "|cffffd100Start|r – go through the parts and pick what you want", "|cffffd100Skip setup|r – keep it as it is: the Enemies list on, the rare scan off",
              "|cffffd100/wx setup|r – this guide again, any time", "|cffffd100/wx|r – the settings (a search box on top: |cffffd100/wx find <words>|r)",
              "|cffffd100The look|r – WoW Forever's gold, the old Classic Era UI's silver, or dark (settings: Look) · |cffffd100/wx dark|r – the whole game dark too, or not" },
      ticks = {
        Tick("Classic Era look", "silver edges, cool black – the old UI's (after a reload)", function() return ns.ThemeName() == "era" end,
            function(v) ns.SetTheme(v and "era" or "forever", page) end),
        Tick("Dark look", "near black, thin grey edges (after a reload)", function() return ns.ThemeName() == "dark" end,
            function(v) ns.SetTheme(v and "dark" or nil, page) end),
        Tick("…the whole game dark too", "with the Dark look: the game's own frames grey too", function() return db().darkGame ~= false end,
            function(v) if ns.SetDarkGame then ns.SetDarkGame(v) else db().darkGame = v end end),
        Tick("WatchX's own icons", "KOS, bounty, kill … in WatchX's style – off: the game's", function() return db().gameIcons ~= true end,
            function(v) db().gameIcons = (not v) or nil; ns.UseIcons(); if ns.RefreshHistory then ns.RefreshHistory() end end),
        Tick("Clear view", "the game's extras off: weather, fog, the screen's glow, sun shafts, the camera shaking",
            function() return db().clearView == true end,
            function(v) if ns.GameSync then ns.GameSync.SetClear(v) else db().clearView = v or nil end end),
        Tick("Settings open where you left them", "the page you were on, as far down – after a reload too", function() return db().settingsResume ~= false end,
            function(v) db().settingsResume = v end) } },
    { title = "The Enemies list", img = "enemies",
      text = "Every enemy player around you, newest first, in their class colour: who has you targeted, who went into stealth, healers, the potions they drink. KOS and WANTED in front of the name. And a bar of the cooldowns they've used – Ice Block, Blind, Kick … – each until it's back.",
      how = { "|cffffd100Click a row|r – target that player · |cffffd100right-click|r – KOS, note, bounty",
              "|cffffd100Click the title (Enemies)|r – the Enemies window: everyone you've met, KOS, Wanted, the Killboard and your own page",
              "|cffffd100The buttons in its title|r – right-click one: put another there (Settings always stays)",
              "|cffffd100Right-click the title, or its gear|r – Unlock bars, to move them all",
              "|cffffd100Hover a row|r – everything WatchX knows about them",
              "|cffffd100/wx cds|r – the enemy cooldowns bar: a test · |cffffd100Settings > Enemy cooldowns|r – which ones, their time, how long they stay",
              "|cffffd100/wx plates test|r – the nameplate icons on your target · |cffffd100Settings > Nameplates|r – drag them where you want them, right-click one: a glow round it" },
      ticks = {
        Tick("Show the Enemies list", "the enemy players around you", function() return db().nearby end, function(v) ns.SetNearby(v) end),
        Tick("Under the mini bar", "they move and grow together", function() return db().nearbyAttach ~= false end,
            function(v) db().nearbyAttach = v; if ns.AttachNearby then ns.AttachNearby() end end),
        Tick("Buttons in its title", "your four and the settings – off: ping and fps",
            function() return ns.NearbyTitleMode() == "buttons" end, function(v) db().nearbyTitle = v and "buttons" or "stats" end),
        Tick("Icons on enemy nameplates", "class, healers, KOS, potions, cooldowns", function() return db().plateIcons == true end,
            function(v) db().plateIcons = v; if ns.UpdatePlates then ns.UpdatePlates() end end),
        Tick("…over friendly players too", "needs friendly nameplates on (Shift+V)", function() return db().plateFriendly == true end,
            function(v) db().plateFriendly = v; if ns.UpdatePlates then ns.UpdatePlates() end end),
        Tick("Buffs on them, on their nameplates", "Blessing of Freedom, Ice Block, Evasion … while they last", function() return db().plateBuffs ~= false end,
            function(v) db().plateBuffs = v; if ns.UpdatePlates then ns.UpdatePlates() end end),
        Tick("Hide the game's buffs on enemy players", "the icons left of their health bar (Arcane Intellect …)", function() return db().plateHideBuffs == true end,
            function(v) db().plateHideBuffs = v; if ns.UpdatePlates then ns.UpdatePlates() end end),
        Tick("Hide the game's stun icon", "a stun or root on them, right of their health bar", function() return db().plateHideCC == true end,
            function(v) db().plateHideCC = v or nil; if ns.UpdatePlates then ns.UpdatePlates() end end),
        Tick("Nameplates from farther away", "as far as the game allows – you see them sooner", function() return db().plateFar ~= false end,
            function(v) db().plateFar = v; ns.Safe("far plates", ns.FarPlates) end),
        Tick("Enemy cooldowns bar", "the ones they've used – Ice Block, Blind, Kick … – each until it's back", function() return db().enemyCds ~= false end,
            function(v) if ns.EnemyCds then ns.EnemyCds.Set(v) else db().enemyCds = v end end) } },
    { title = "Warning cards", img = "cards",
      text = "A card mid-screen, with a sound, the moment an enemy player shows up – red for KOS, gold for WANTED – or someone near you goes into stealth (Stealth, Vanish, Prowl, Shadowmeld) or saps you, in a fight too.",
      how = { "|cffffd100Click the card|r – target them (out of a fight)", "|cffffd100/wx cards|r – a test of each card, and what WatchX has seen",
              "|cffffd100Unlock bars|r (top of the settings) – drag the card where you want it" },
      ticks = {
        Tick("A card for every enemy", "off: only KOS, WANTED and stealth – the others in the list", function() return db().newEnemyCard == true end, function(v) db().newEnemyCard = v end),
        Tick("Kill on sight card", "a KOS player shows up", function() return db().kosAlert ~= false end, function(v) db().kosAlert = v end),
        Tick("WANTED card", "a player with a bounty", function() return db().wantedAlert ~= false end, function(v) db().wantedAlert = v end),
        Tick("Stealth card", "someone near you stealths, or a rogue saps you", function() return db().stealthWarn ~= false end, function(v) db().stealthWarn = v end),
        Tick("…guess it too", "a nameplate gone after a hidden cast, close by – can be wrong", function() return db().stealthGuess == true end, function(v) db().stealthGuess = v end),
        Tick("Sounds", "each card its own (Settings > Enemies list: Sounds)", function() return db().stealthSound ~= false end, function(v) db().stealthSound = v end),
        Tick("Tell my guild what I spot", "a line in guild chat: who, where", function() return db().shareGuild == true end,
            function(v) db().shareGuild = v end) } },
    { title = "KOS, bounties and the Killboard", img = "killboard",
      text = "Put players – or whole guilds – on kill on sight, and gold on a player's head (WANTED). Your KOS list and bounties go to your guild and friends who run WatchX, and theirs come to you.\n\nThe Killboard ranks you, your guild and your friends by KOS kills, then bounties.",
      how = { "|cffffd100Right-click a player|r (their frame, the target, a row) – KOS, Avoid, Good, a note",
              "|cffffd100The Killboard|r – the crown in the Enemies list's title · or |cffffd100/wx standings|r",
              "|cffffd100Your own page|r – Me · or |cffffd100/wx me|r  ·  |cffffd100/wx kos|r – who your KOS list reached",
              "|cffffd100Killed?|r who was on you, and how much each dealt – |cffffd100/wx death|r",
              "|cffffd100At a mailbox|r – one button pays every bounty you owe",
              "|cffffd100/wx plan|r – the PvP planner: what your rank gear costs, what you have, how many battlegrounds are left · Ctrl-click a piece: try it on" },
      ticks = {
        Tick("Share my KOS list", "with my guild and friends", function() return db().kosShare ~= false end, function(v) db().kosShare = v end),
        Tick("…take theirs", "their KOS players become yours, marked who from", function() return db().kosTake ~= false end, function(v) db().kosTake = v end),
        Tick("WANTED bounties", "post them, claim them, get paid", function() return db().wantedOn ~= false end, function(v) db().wantedOn = v end),
        Tick("Avoid list", "a warning when one invites you or is in your group", function() return db().avoidGroup ~= false end, function(v) db().avoidGroup = v end),
        Tick("Good list", "a green [Good] before their chat lines – the ones you'd gladly play with again", function() return db().goodChat ~= false end, function(v) db().goodChat = v end),
        Tick("PvP planner bar", "your rank, the battlegrounds left · click: the planner", function() return db().planBar ~= false end,
            function(v) db().planBar = v; if ns.RefreshPlanBar then ns.RefreshPlanBar() end end) } },
    { title = "The map", img = "map",
      text = "When you, your guild or a friend sees a KOS or WANTED player, they're pinned on the world map and the minimap where they were last seen – fading as the sighting gets older. Hover a pin: who saw them, when, and where they usually are.\n\nYour guild too: guild members who run WatchX are dots in their class colour on your map, and you on theirs.",
      how = { "|cffffd100The WatchX button on the world map|r (top right) – how many are on it; click: what's shown",
              "|cffffd100Every one's last spot|r – all of them, however old (on that button)",
              "|cffffd100/wx guild|r – who in your guild shares where they are · |cffffd100Settings > Guild on the map|r",
              "|cffffd100Who's online|r – the button beside it: your guild and friends with WatchX, a search on top; click a name, the map turns to them · |cffffd100/wx online|r",
              "|cffffd100The quest log|r (on the map) – your quests of the most at its top; each zone: its quests, XP ready to hand in / in all (green: one to hand in)" },
      ticks = {
        Tick("KOS and WANTED on the map", "world map and minimap", function() return db().kosMap ~= false end,
            function(v) db().kosMap = v; if ns.RefreshSeenPins then ns.RefreshSeenPins() end end, nil, "KOS & bounties"),
        Tick("Guild on the map", "guild members with WatchX – not in instances", function() return db().guildMap ~= false end,
            function(v) if ns.SetGuildMap then ns.SetGuildMap(v) else db().guildMap = v end end),
        Tick("…share my position", "your guild sees where you are – off: you still see theirs", function() return db().guildShare ~= false end,
            function(v) if ns.SetGuildShare then ns.SetGuildShare(v) else db().guildShare = v end end),
        Tick("Who's online on the map", "guild and friends with WatchX – click a name: go there", function() return db().whoButton ~= false end,
            function(v) if ns.SetWhoButton then ns.SetWhoButton(v) else db().whoButton = v end end),
        Tick("Quest log: XP by zone", "your quests of the most (18/25) · each zone: its quests, XP ready / in all",
            function() return db().questZones ~= false end, function(v) if ns.QuestZones then ns.QuestZones.Set(v) else db().questZones = v end end, nil, "XP boosts"),
        Tick("…zones shut until you open them", "every zone shut as you log in, a new one as it comes",
            function() return db().questShut ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetShut(v) else db().questShut = v end end, nil, "XP boosts"),
        Tick("…ready to hand in: only those", "a gold ? in the quest log – the ones done, by zone, who to take each to",
            function() return db().questReady ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetReady(v) else db().questReady = v end end, nil, "XP boosts") } },
    { title = "Your bars", img = "combat",
      text = "Small bars for a fight, each where you put it: your casts, your next swing or wand shot, how much your shield still soaks up, the range to your target and theirs to you – and a warning at low health.",
      how = { "|cffffd100Unlock bars|r (top of the settings) – drag them; they line up with each other · the wheel sizes them",
              "|cffffd100/wx cast · /wx swing · /wx shield · /wx range demo · /wx hp|r – a test of each",
              "|cffffd100/wx gear|r – your gear & trinket bars, sets and the trinket queue · |cffffd100/wx gear <set>|r wears one",
              "|cffffd100Settings > Your bars|r – a page for each: what it shows, its look, its size",
              "|cffffd100Font|r – one for all of WatchX's bars, on each bar's page · |cffffd100/wx font|r" },
      ticks = {
        Tick("Cast bar", "your casts: icon, time, latency", function() return db().castBar == true end,
            function(v) db().castBar = v; if ns.RefreshCast then ns.RefreshCast() end end),
        Tick("…ticks on channels", "a notch where each tick lands – Blizzard, Drain Life, Arcane Missiles …", function() return db().castTicks ~= false end,
            function(v) db().castTicks = v; if ns.RefreshCast then ns.RefreshCast() end end),
        Tick("…your wand shots in it", "while you shoot your wand the cast bar fills to the next shot, in its own colour (a hunter: Auto Shot) – in place of the wand timer's own bar", function() return db().castWand == true end,
            function(v) if ns.SetCastWand then ns.SetCastWand(v) else db().castWand = v end end),
        Tick("Swing timer", "your next melee swing", function() return db().swingTimer ~= false end,
            function(v) db().swingTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end),
        Tick("Wand timer", "your next wand shot (a hunter's: Auto Shot)", function() return db().wandTimer ~= false end,
            function(v) db().wandTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end),
        Tick("Shield", "Ice Barrier, Power Word: Shield, wards, potions", function() return db().shieldBar ~= false end,
            function(v) db().shieldBar = v; if ns.UpdateShield then ns.UpdateShield() end end),
        Tick("Range", "how far your target is – melee, in range, the yards", function() return db().plateRange ~= false end,
            function(v) db().plateRange = v; if ns.StartRange then ns.StartRange() end end),
        Tick("Low health", "a pulsing icon – or the words", function() return db().lowHp ~= false end,
            function(v) db().lowHp = v; if ns.UpdateLowHP then ns.UpdateLowHP() end end),
        Tick("…as text", "LOW HEALTH 18% – the words in place of the icon", function() return db().lowHpStyle == "text" end,
            function(v) if ns.LowHPStyle then ns.LowHPStyle(v and "text" or "icon") else db().lowHpStyle = v and "text" or nil end end),
        Tick("Gear & trinkets", "gear and trinkets on bars: swap with a click, sets, a trinket queue, a key for each trinket", function() return db().gearOn == true end,
            function(v) if ns.Gear then ns.Gear.Set(v) else db().gearOn = v end end) } },
    { title = "Health & power", img = "resources",
      text = "Your health and mana mid-screen, where your eyes are in a fight. A white spark runs across the mana bar to the next regen tick (every 2 seconds) – energy too, for rogues and cat druids – and after you spend mana a blue one counts down the 5-second rule. While you cast, what the spell will cost lights up on it.",
      how = { "|cffffd100Unlock bars|r (top of the settings) – drag it, the wheel sizes it; it lines up with the others",
              "|cffffd100Settings > Health & power|r – which bars, the numbers on them, width and height",
              "|cffffd100/wx res|r – a test: 10 seconds of it, ticking" },
      ticks = {
        Tick("Health & power", "your health and mana mid-screen – in a fight, or when you're not full", function() return db().resBar == true end,
            function(v) db().resBar = v; Res() end),
        Tick(function() return (ns.Res and ns.Res.PowerWord and ns.Res.PowerWord() or "Mana") .. " on top" end,
            "above your health – off: health on top", function() return db().resOrder == "mp" end,
            function(v) db().resOrder = v and "mp" or nil; Res() end),
        Tick("…faded out of a fight", "always there, see-through out of a fight",
            function() return db().resShow == "fade" end,
            function(v) db().resShow = v and "fade" or nil; Res() end),
        Tick("Mana in bear & cat form", "a small bar with your mana while in a form", function() return db().druidMana ~= false end,
            function(v) db().druidMana = v; Res() end, Druid),
        Tick("Regen ticks", "a spark to the next mana or energy tick", function() return db().resTicks ~= false end,
            function(v) db().resTicks = v; Res() end),
        Tick("The 5-second rule", "after you spend mana", function() return db().resFSR ~= false end,
            function(v) db().resFSR = v; Res() end),
        Tick("What your cast will cost", "lit on the mana bar while you cast", function() return db().resCost ~= false end,
            function(v) db().resCost = v; Res() end),
        Tick("While you eat or drink", "how far it still takes you, lit on the bar", function() return db().resEat ~= false end,
            function(v) db().resEat = v; Res() end),
        Tick("Glow at low health", "the health bar's edge, amber then red, pulsing", function() return db().resLowHp ~= false end,
            function(v) db().resLowHp = v; Res() end),
        Tick("Shields on the health bar", "like Blizzard's: a striped field after your health", function()
                local w = db().shieldWhere
                return w == "health" or w == "both"
            end, function(v)
                db().shieldWhere = v and "health" or "bar"
                if ns.UpdateShield then ns.UpdateShield() end
                Res()
            end) } },
    { title = "Combat text", img = "combat",
      text = "Your hits, heals, loot, XP, reputation and honor rising on screen, each with its icon – in place of the game's own numbers. Your hits on a mob show one of three ways: WatchX's own numbers rising over it (each with its icon), the game's own numbers with WatchX's icon beside each, or in a place of your own.\n\nIn a fight too: +Combat / -Combat, a big KILLING BLOW, and a line when a buff is dispelled.",
      how = { "|cffffd100Settings > Combat text|r – where your hits show, each lane, the font and size",
              "|cffffd100/wx flow test|r – a test · |cffffd100/wx kb · /wx dispel|r – the others",
              "|cffffd100Unlock bars|r – move each lane, the wheel sizes it" },
      ticks = {
        Tick("Combat text", "hits, heals, loot, XP with icons – the game's own off", function() return db().flowOn == true end,
            function(v) if ns.Flow then ns.Flow.Set(v) else db().flowOn = v end end),
        Tick("…your hits over your target", "WatchX's numbers rising from the mob, an icon by each", Where("target"), SetWhere("target")),
        Tick("…the game's numbers", "the game draws your hits over the mob, WatchX the spell's icon by each", Where("game"), SetWhere("game")),
        Tick("…your hits in your own place", "a lane you drag anywhere (Unlock bars)", Where("lane"), SetWhere("lane")),
        Tick("…your pet's hits", "a little smaller, its face beside them", function() return db().flowPet ~= false end,
            function(v) db().flowPet = v; if ns.Flow and ns.Flow.Refresh then ns.Flow.Refresh() end end),
        Tick("…your hits on other mobs too", "area spells and cleaves: each mob they hit", function() return db().flowAoe ~= false end,
            function(v) db().flowAoe = v; if ns.Flow and ns.Flow.Refresh then ns.Flow.Refresh() end end),
        Tick("+Combat / -Combat", "on screen when a fight starts and ends", function() return db().combatText == true end,
            function(v) db().combatText = v end),
        Tick("Killing blow", "a big KILLING BLOW when you land one", function() return db().kbSplash ~= false end, function(v) db().kbSplash = v end),
        Tick("Dispels", "yours, and an enemy's off you", function() return db().dispels ~= false end,
            function(v) db().dispels = v end) } },
    { title = "Your class", img = "combat",
      text = "Your class's own helpers: a glowing icon when a proc comes up – Overpower, Clearcasting, Fingers of Frost … – a cooldown's icon when it's ready again, and your reagents bought at a vendor up to what you keep.",
      how = { "|cffffd100/wx procs · /wx pulse|r – a test of each",
              "|cffffd100Settings > Procs & cooldowns|r – suggestions (your racial, trinkets, potions), the sound, the size, the look",
              "|cffffd100Settings > Combo points|r – above the name or under the bar, colours",
              "|cffffd100Settings > Restock|r – how many of each to keep, your own items, a rogue's poisons" },
      ticks = {
        Tick("Class procs", "Overpower, Fingers of Frost, Clearcasting …", function() return db().procs ~= false end,
            function(v) db().procs = v; if ns.ProcScan then ns.Safe("procs", ns.ProcScan) end end),
        Tick("The game's proc art", "the game's own patterns round you, counting down, instead of icons", function() return db().procLook == "art" end,
            function(v) if ns.ProcLookSet then ns.ProcLookSet(v and "art" or nil) else db().procLook = v and "art" or nil end end),
        Tick("Buffs & procs", "your gear's procs (Mark of the Chosen, Crusader …), your race's own and buffs you add, as icons in a place of their own",
            function() return db().procBuffs ~= false end,
            function(v) if v then db().procBuffs = nil else db().procBuffs = false end; if ns.ProcRewatch then ns.ProcRewatch() end end),
        Tick("Cooldown ready", "a cooldown back: its icon mid-screen", function() return db().cdPulse ~= false end,
            function(v) db().cdPulse = v; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end),
        Tick("Trinket ready", "a trinket you wear off its cooldown: its icon mid-screen – with the gear bars off too", function() return db().gearReady ~= false end,
            function(v) db().gearReady = v; if ns.Gear and ns.Gear.WatchReady then ns.Gear.WatchReady() end end),
        Tick("Red on your action buttons", "a button whose spell can't reach your target: its icon red", function() return db().rangeButtons ~= false end,
            function(v) if ns.ActionRange then ns.ActionRange.Set(v) else db().rangeButtons = v end end),
        Tick("Combo points on your target", "on its nameplate – players and mobs", function() return db().plateCombo ~= false end,
            function(v) db().plateCombo = v; if ns.UpdateCombo then ns.UpdateCombo() end end, RogueDruid),
        Tick("Combo points with your bars", "under your health & power, or on top", function() return db().resCombo == true end,
            function(v) db().resCombo = v; Res() end, RogueDruid),
        Tick("Restock", "at a vendor: runes, powder, candles, Flash Powder … up to your max", function() return db().restockOn == true end,
            function(v) db().restockOn = v end),
        Tick("Right-click lockboxes", "Pick Lock on a locked box in your bags", function() return db().pickLockClick ~= false end,
            function(v) db().pickLockClick = v end, function() local _, c = UnitClass("player"); return c == "ROGUE" end) } },
    { title = "Leveling and more", img = "leveling",
      text = "An XP bar that says when you'll level, your XP boosts (rested, food, sleeping bag, campfire), an icon for each of your own buffs you're missing – click it to cast – and a warning before a buff runs out. Learned a new rank? WatchX offers to put it on your action bars.",
      how = { "|cffffd100Shift-click the XP bar|r – count XP an hour again from now",
              "|cffffd100Click a rebuff icon|r – cast that buff",
              "|cffffd100/wx spells|r – look for new ranks of the spells on your bars now",
              "|cffffd100/wx liminal|r – the scroll to a town: someone resting there invites you",
              "|cffffd100Right-click one in your group|r – Liminal Passage to them" },
      ticks = {
        Tick("XP bar", "below max level", function() return db().xpBar ~= false end, function(v) db().xpBar = v; if ns.RefreshXPBar then ns.RefreshXPBar() end end),
        Tick("XP boosts", "rested, XP food, sleeping bag …", function() return db().levelHelper ~= false end,
            function(v) db().levelHelper = v; if ns.RefreshLevel then ns.RefreshLevel() end end),
        Tick("Rebuff icons", "the buffs you're missing", function() return db().rebuffOn ~= false end,
            function(v) db().rebuffOn = v; if ns.RefreshRebuff then ns.Safe("rebuff icons", ns.RefreshRebuff) end end),
        Tick("Buff warnings", "before a buff runs out", function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end),
        Tick("…with a sound", "off: the warning without a sound", function() return db().buffSound ~= false end, function(v) db().buffSound = v end),
        Tick("Eating and drinking timer", "the food or drink you're on: time left, what you'll get", function() return db().eatTimer ~= false end,
            function(v) db().eatTimer = v; if ns.RefreshEating then ns.RefreshEating() end end),
        Tick("Well Fed timer", "a food that makes you Well Fed: \"Well Fed in 7s\" – with the eating timer off too", function() return db().eatFedTimer ~= false end,
            function(v) db().eatFedTimer = v; if ns.RefreshEating then ns.RefreshEating() end end),
        Tick("Sleeping bag & campfire", "while you camp: the bag's stacks, the fire's time", function() return db().campTimer ~= false end,
            function(v) db().campTimer = v; if ns.RefreshEating then ns.RefreshEating() end end),
        Tick("Spell ranks", "a new rank learned: put it on your bars? Yes or No", function() return db().rankCheck ~= false end,
            function(v)
                db().rankCheck = v
                if v and ns.Ranks and ns.Ranks.Check then ns.Safe("spell ranks", ns.Ranks.Check, "learn") end
            end),
        Tick("Liminal Passage helper", "someone resting in the town asked for an invite – thanks and out of their group once there", function() return db().liminalOn ~= false end,
            function(v) db().liminalOn = v; if not v and WatchXLiminal then WatchXLiminal:Hide() end end) } },
    { title = "Teleports and portals", img = "portals", show = Mage,
      text = "Mages: one button for every teleport and portal you know – click it, then the town. Forever's Scroll of Liminal Passage is there too, to each one in your party.\n\nSelling portals? WatchX hears who wants one in chat (\"WTB port to IF\"), whispers your price, invites them – and lists them: click one, the portal's cast.",
      how = { "|cffffd100/wx ports macro|r – a macro for your action bars", "|cffffd100Shift-drag the list|r – the side of the button it opens on",
              "|cffffd100Sell portals|r in the teleports list (or right-click the button, |cffffd100/wx sell|r) – start selling · |cffffd100Settings > Portal seller|r: your price",
              "|cffffd100/wx sell log|r – the ledger: who's waiting, who paid, every trade · |cffffd100/wx sell test|r – a pretend buyer" },
      ticks = {
        Tick("The teleports button", "click it, then the town", function() return db().portsButton ~= false end,
            function(v) db().portsButton = v; if ns.RefreshPorts then ns.RefreshPorts() end end),
        Tick("Portal seller", "/wx sell: requests from chat, one click casts", function() return db().sellOn ~= false end,
            function(v)
                db().sellOn = v
                if not v and ns.Sell then ns.Sell.SetSelling(false, true) end
                if ns.Sell and ns.Sell.Refresh then ns.Safe("portal seller", ns.Sell.Refresh) end
            end),
        Tick("…the ledger when you start", "who's waiting, who paid – a window of its own", function() return db().sellBookOpen == true end,
            function(v) db().sellBookOpen = v end),
        Tick("…a sound for an invite or a joiner", "while you sell", function()
                return ns.SoundChoice("sellInvite") ~= "off" or ns.SoundChoice("sellJoin") ~= "off" end,
            function(v)
                if type(db().sounds) ~= "table" then db().sounds = {} end
                for _, k in ipairs({ "sellInvite", "sellJoin" }) do   -- (on: the one you picked stays – only "off" goes)
                    if not v then db().sounds[k] = "off" elseif db().sounds[k] == "off" then db().sounds[k] = nil end
                end
            end),
        Tick("Right-click scrolls", "Comprehend Scroll on a \"Scroll: …\" in your bags", function() return db().comprehendClick ~= false end,
            function(v) db().comprehendClick = v end),
        Tick("…purple in your bags", "every \"Scroll: …\" with a light purple edge", function() return db().scrollMark ~= false end,
            function(v) db().scrollMark = v; if ns.MarkScrolls then ns.Safe("scrolls", ns.MarkScrolls) end end) } },
    { title = "Rare scan and phone alerts", img = "me",
      text = "The rare scan: the rares you pick (" .. #(ns.RARES or {}) .. " to choose from) and the names you add – a big target button when one is up, respawn timers and spots on the map. It's off unless you tick it.\n\nPhone alerts: WoW addons can't reach the internet, so a small helper (the bridge, from GitHub Releases) sends them – an enemy player, a rare, attacked while AFK.",
      how = { "|cffffd100Settings > Alerts & scan|r – the rares and names you watch",
              "|cffffd100Settings > Alerts & scan|r, Phone – your phone link (ntfy or Discord), and a test" },
      ticks = {
        Tick("Rare scan", "rare mobs and the names you add", function() return db().scanOn ~= false end, function(v) if ns.SetScan then ns.SetScan(v) else db().scanOn = v end end),
        Tick("Spots on the map", "where to stand for the rares you watch", function() return db().mapSpots ~= false end,
            function(v) db().mapSpots = v; if ns.UpdateMapPins then ns.Safe("map pins", ns.UpdateMapPins) end end),
        Tick("Mini bar", "the scan's line on screen – the Enemies list hangs under it", function() return db().show ~= false end,
            function(v) if ns.SetMiniShown then ns.SetMiniShown(v) else db().show = v end end),
        Tick("Phone alerts", "ntfy or Discord, sent by the bridge", function() return db().whisper == true end,
            function(v) db().whisper = v end),
        Tick("Alert on any enemy player", "phone and the red bar, outside instances", function() return db().enemyPlayers == true end,
            function(v) if ns.SetEnemyPlayers then ns.SetEnemyPlayers(v) else db().enemyPlayers = v end end),
        Tick("Attacked while idle or AFK", "a phone alert", function() return db().attackAlert == true end,
            function(v) db().attackAlert = v end),
        Tick("AFK logout warning", "a phone alert 5 minutes before", function() return db().afkWarn == true end,
            function(v) db().afkWarn = v end) } },
    { title = "All set", logo = true,
      text = "WatchX is ready. Everything here can be changed later – each part has its own page in the settings, and the first page switches whole parts on or off.",
      how = { "|cffffd100/wx|r – the settings (also Esc > Options > AddOns > WatchX)",
              "|cffffd100Unlock bars|r (top of the settings) – drag anything where you want it · |cffffd100To the middle|r after a new resolution",
              "|cffffd100Profile|r (top of the settings) – each character has its own · |cffffd100Copy|r one to start alike, then change what you like",
              "|cffffd100/wx standings|r – the Killboard · |cffffd100/wx me|r – your page · |cffffd100/wx plan|r – the PvP planner",
              "|cffffd100/wx w|r – the chat: a key for it, and a reply key: Settings > Chat · |cffffd100/wx setup|r – this guide again",
              "|cffffd100/wx commands|r – every command" },
      ticks = {
        Tick("Journal: dungeons and gold", "each run's time, loot, gold and XP, how many this hour – every copper in and out", function() return db().journalRuns ~= false or db().journalGold ~= false end,
            function(v) db().journalRuns = v; db().journalGold = v end),
        Tick("Chat window", "whispers, your guild's chat and your friends in one window, emoji", function() return db().whispersOn ~= false end,
            function(v) db().whispersOn = v; if ns.Whispers then ns.Whispers.RefreshButton() end end),
        Tick("…its icon on screen", "click it: the chat – a red number: new whispers", function() return db().whispersButton ~= false end,
            function(v) db().whispersButton = v; if ns.Whispers then ns.Whispers.RefreshButton() end end),
        Tick("WatchX's minimap button", "click: the Enemies window · right-click: settings", function() return not (db().minimap and db().minimap.hide) end,
            function(v) if ns.SetMinimapShown then ns.SetMinimapShown(v) end end),
        Tick("Minimap buttons in one", "the other addons' minimap buttons in one (WatchX's icon on the minimap)",
            function() return db().mapGather == true end,
            function(v) if ns.MapButtons then ns.MapButtons.Set(v) else db().mapGather = v end end),
        Tick("Move the game's windows", "drag Character, Talents … by the title – they stay",
            function() return db().moveWindows == true end,
            function(v) if ns.SetMoveWindows then ns.SetMoveWindows(v) else db().moveWindows = v end end),
        Tick("Bags where you put them", "the game's own bags: drag one by its title anywhere – they open there",
            function() return db().bagMove == true end, function(v) if ns.BagsSet then ns.BagsSet(v) else db().bagMove = v end end),
        Tick("Gear sets in your bags", "the set's icon on its items, its name in their tooltip – a vendor asks before one's sold",
            function() return db().bagSets ~= false end, function(v) if ns.BagSets then ns.BagSets.Set(v) else db().bagSets = v end end),
        Tick("Ranged mobs marked", "an amber sight or a violet spark before a mob's name when it fights from afar",
            function() return db().mobRange ~= false end, function(v) if ns.MobRange then ns.MobRange.Set(v) else db().mobRange = v end end),
        Tick("The game's settings follow you", "combat text, nameplates, camera … the same on all your PCs",
            function() return db().gameSync ~= false end,
            function(v) if ns.GameSync then ns.GameSync.Set(v) else db().gameSync = v end end) } },
}
ns.WizardPages = function() return PAGES end   -- (a test: every part of the settings has its tick here)
local function Pages()
    local t = {}
    for _, p in ipairs(PAGES) do if not p.show or p.show() then t[#t + 1] = p end end
    return t
end
local function Close()
    db().wizardSeen = true
    if wz then wz:Hide() end
end
local function Build()
    wz = CreateFrame("Frame", "WatchXWizard", UIParent)
    wz:SetSize(W, H)
    wz:SetPoint("CENTER", 0, 30)
    wz:SetFrameStrata("DIALOG")
    wz:SetToplevel(true)
    wz:SetMovable(true)
    wz:EnableMouse(true)
    wz:RegisterForDrag("LeftButton")
    wz:SetClampedToScreen(true)
    wz:SetScript("OnDragStart", wz.StartMoving)
    wz:SetScript("OnDragStop", wz.StopMovingOrSizing)
    Window(wz, "WatchX setup")
    tinsert(UISpecialFrames, "WatchXWizard")
    local x = CloseX(wz, Close)
    wz.step = wz:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    wz.step:SetPoint("RIGHT", x, "LEFT", -8, 0)
    -- the picture (or the logo), and how to use it under it
    wz.pic = ns.KBField(CreateFrame("Frame", nil, wz))
    wz.pic:SetSize(IMG_W + 4, IMG_H + 4)
    wz.pic:SetPoint("TOPLEFT", wz, "TOPLEFT", 20, -50)
    wz.img = wz.pic:CreateTexture(nil, "ARTWORK")
    wz.img:SetPoint("TOPLEFT", 2, -2); wz.img:SetPoint("BOTTOMRIGHT", -2, 2)
    wz.logo = wz.pic:CreateTexture(nil, "ARTWORK")
    wz.logo:SetSize(150, 150)
    wz.logo:SetPoint("CENTER")
    wz.logo:SetTexture(LOGO)
    wz.howBox = ns.KBField(CreateFrame("Frame", nil, wz))
    wz.howBox:SetPoint("TOPLEFT", wz.pic, "BOTTOMLEFT", 0, -10)
    wz.howBox:SetPoint("BOTTOMLEFT", wz, "BOTTOMLEFT", 20, 52)
    wz.howBox:SetWidth(IMG_W + 4)
    wz.howTitle = wz.howBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    wz.howTitle:SetPoint("TOPLEFT", 10, -8)
    wz.howTitle:SetText("HOW TO")
    wz.howTitle:SetTextColor(TH.head[1], TH.head[2], TH.head[3])
    wz.how = wz.howBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wz.how:SetPoint("TOPLEFT", 10, -26)
    wz.how:SetWidth(IMG_W - 16)
    wz.how:SetJustifyH("LEFT")
    wz.how:SetSpacing(4)
    -- what it is, and the ticks
    wz.title = wz:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ns.TitleFont(wz.title, 19)
    wz.title:SetTextColor(1, 0.82, 0)
    wz.title:SetPoint("TOPLEFT", wz, "TOPLEFT", RX, -52)
    wz.title:SetWidth(RW)
    wz.title:SetJustifyH("LEFT")
    wz.text = wz:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    wz.text:SetPoint("TOPLEFT", wz.title, "BOTTOMLEFT", 0, -10)
    wz.text:SetWidth(RW)
    wz.text:SetJustifyH("LEFT")
    wz.text:SetSpacing(3)
    wz.ticks = {}
    -- the buttons
    wz.skip = FlatButton(wz, "Skip setup", 110, 24, Close)
    wz.skip:SetPoint("BOTTOMLEFT", wz, "BOTTOMLEFT", 20, 16)
    wz.next = FlatButton(wz, "Next", 100, 24, function()
        local P = Pages()
        if page >= #P then
            Close()
            ns.Print("WatchX is set up – |cffffd100/wx|r for the settings, |cffffd100/wx setup|r for this guide again.")
            return
        end
        page = page + 1
        ns.ShowWizardPage()
    end)
    wz.next:SetPoint("BOTTOMRIGHT", wz, "BOTTOMRIGHT", -20, 16)
    wz.back = FlatButton(wz, "Back", 80, 24, function() page = math.max(1, page - 1); ns.ShowWizardPage() end)
    wz.back:SetPoint("RIGHT", wz.next, "LEFT", -6, 0)
    wz.dots = {}
    for i = 1, #PAGES do
        local d = wz:CreateTexture(nil, "ARTWORK")
        d:SetSize(8, 8)
        d:SetTexture("Interface\\Buttons\\WHITE8X8")
        wz.dots[i] = d
    end
end
local function TickRow(i)
    local t = wz.ticks[i]
    if t then return t end
    t = CreateFrame("Frame", nil, wz)
    t:SetSize(RW, 34)
    t.cb = ns.OnOff(t)   -- (green ON / red OFF, as on the settings' first page)
    t.cb:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
    t.label = t:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t.label:SetPoint("TOPLEFT", t.cb, "TOPRIGHT", 8, -3)
    t.hint = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    t.hint:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -2)
    t.hint:SetWidth(RW - 56)   -- (one line, inside the window)
    t.hint:SetJustifyH("LEFT")
    t.hint:SetWordWrap(false)
    -- pointed at: all of what it does (the line under it may be cut short), and where it is in the settings
    local function tip(self)
        local r = self.row or self
        GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
        GameTooltip:AddLine(r.label:GetText() or "", 1, 0.82, 0)
        if (r.hint:GetText() or "") ~= "" then GameTooltip:AddLine(r.hint:GetText(), 1, 1, 1, true) end
        if r.at then GameTooltip:AddLine("Later: Settings › " .. r.at, 0.6, 0.6, 0.6, true) end
        GameTooltip:Show()
    end
    t:EnableMouse(true)
    t:SetScript("OnEnter", tip)
    t:SetScript("OnLeave", GameTooltip_Hide)
    t.cb.row = t
    t.cb:HookScript("OnEnter", tip)
    t.cb:HookScript("OnLeave", GameTooltip_Hide)
    t.cb.onToggle = function(self)
        if self.set then self.set(self:GetChecked() and true or false) end
        -- every tick on the page again: one may change another (a look, where your hits show)
        for _, r in ipairs(wz.ticks) do
            if r:IsShown() and r.cb.get then r.cb:SetChecked(r.cb.get() and true or false) end
        end
        if ns.RefreshUI then ns.RefreshUI() end
    end
    wz.ticks[i] = t
    return t
end
function ns.ShowWizardPage()
    local P = Pages()
    page = math.max(1, math.min(page, #P))
    local p = P[page]
    wz.step:SetText("Step " .. page .. " of " .. #P)
    wz.title:SetText(p.title)
    wz.text:SetText(p.text or "")
    if p.img then
        wz.img:SetTexture(IMG .. p.img)
        wz.img:Show(); wz.logo:Hide()
    else
        wz.img:Hide(); wz.logo:Show()
    end
    local how = {}
    for _, l in ipairs(p.how or {}) do how[#how + 1] = "–  " .. l end
    wz.how:SetText(table.concat(how, "\n"))
    -- the ticks under the text
    local th = wz.text:GetStringHeight() or 60
    local y = -52 - 26 - th - 18
    local ticks = {}   -- (one for a class only: not for the others)
    for _, spec in ipairs(p.ticks or {}) do if not spec[5] or spec[5]() then ticks[#ticks + 1] = spec end end
    local nt = #ticks
    local step = 38
    if nt > 1 then step = math.max(30, math.min(38, math.floor((H - 56 - 34 + y) / (nt - 1)))) end
    for i, spec in ipairs(ticks) do
        local t = TickRow(i)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", wz, "TOPLEFT", RX, y)
        t.label:SetText(type(spec[1]) == "function" and spec[1]() or spec[1])   -- (a function: as things are now – Rage on top)
        t.hint:SetText(spec[2] or "")
        t.at = spec[6] or AT[p.title]
        t.cb.get, t.cb.set = spec[3], spec[4]
        t.cb:SetChecked(spec[3]() and true or false)
        t:Show()
        y = y - step
    end
    for i = nt + 1, #wz.ticks do wz.ticks[i]:Hide() end
    -- where these are in the settings, with more there
    if not wz.more then
        wz.more = wz:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        wz.more:SetPoint("BOTTOMLEFT", wz, "BOTTOMLEFT", RX, 44)
        wz.more:SetWidth(RW)
        wz.more:SetJustifyH("LEFT")
    end
    wz.more:SetText(AT[p.title] and nt > 0 and ("Point at a tick for more · later, and more choices: |cffffd100Settings › " .. AT[p.title] .. "|r") or "")
    -- where you are
    local n = #P
    for i, d in ipairs(wz.dots) do
        if i <= n then
            d:ClearAllPoints()
            d:SetPoint("BOTTOM", wz, "BOTTOM", (i - (n + 1) / 2) * 16, 24)
            if i == page then d:SetVertexColor(1, 0.82, 0, 1) else d:SetVertexColor(ns.Tone(0.4, 0.33, 0.2, 1)) end
            d:Show()
        else
            d:Hide()
        end
    end
    wz.back:SetShown(page > 1)
    wz.skip:SetShown(page < n)
    SetButtonText(wz.next, page == 1 and "Start" or page == n and "Done" or "Next")
end
function ns.ShowWizard(at)
    if InCombatLockdown() then ns.Print("The setup guide: after the fight.") return end
    if not wz then Build() end
    page = at or 1
    ns.ShowWizardPage()
    wz:Show()
    wz:Raise()
end
-- the first start: once, a moment after logging in (after a fight, if one's going on)
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(self, e)
    if e == "PLAYER_ENTERING_WORLD" then
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
        C_Timer.After(4, function()
            local at = db() and db().wizardAt   -- (reloaded for the look from the guide: back on that page)
            if at then
                db().wizardAt = nil
                if not InCombatLockdown() then ns.Safe("setup guide", ns.ShowWizard, tonumber(at)) end
                return
            end
            if not db() or db().wizardSeen then return end
            if InCombatLockdown() then pcall(self.RegisterEvent, self, "PLAYER_REGEN_ENABLED") return end
            ns.Safe("setup guide", ns.ShowWizard)
        end)
    elseif e == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent("PLAYER_REGEN_ENABLED")
        if db() and not db().wizardSeen then ns.Safe("setup guide", ns.ShowWizard) end
    end
end)
