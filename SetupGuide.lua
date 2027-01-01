-- WatchX – The setup guide (first start; /wx setup)
-- A page for each part of WatchX: a picture, what it does, how to find and use it, and ticks to switch each piece
-- on or off (the settings' own – they work at once). A new install starts with only the Enemies list on: what you
-- tick here (or later in the settings) comes on too, and Skip leaves it at the list. Shown once by itself, after the first login;
-- again from the settings or /wx setup.

local _, ns = ...
local K = ns.Kit
local CloseX, FlatButton, LOGO, SetButtonText, TH, Window = K.CloseX, K.Button, K.LOGO, K.SetText, K.TH, K.Window
local db = function() return ns.db end

local W, H, IMG_W, IMG_H, RX, RW = 820, 720, 384, 192, 424, 376   -- (as tall as the settings: every page's ticks a line apart)
local IMG = "Interface\\AddOns\\WatchX\\Media\\Wizard\\"
local wz, page = nil, 1
local function Mage() local _, c = UnitClass("player"); return c == "MAGE" end
-- at: where it is in the settings, when not on the page's own one (AT)
local function Tick(label, hint, get, set, shown, at) return { label, hint, get, set, shown, at } end
local function RogueDruid() local _, c = UnitClass("player"); return c == "ROGUE" or c == "DRUID" end
local function Druid() return select(2, UnitClass("player")) == "DRUID" end
local function Res() if ns.RefreshResources then ns.RefreshResources() end end
-- quests taken and handed in for you: one mode (off, accept, turnin, both) as two ticks
local function AutoHas(part)
    local m = ns.QuestAuto and ns.QuestAuto.Mode() or "off"
    return m == "both" or m == part
end
local function AutoGet(part) return function() return AutoHas(part) end end
local function AutoSet(part)
    return function(v)
        if not ns.QuestAuto then return end
        local acc, turn = AutoHas("accept"), AutoHas("turnin")
        if part == "accept" then acc = v and true or false else turn = v and true or false end
        ns.QuestAuto.SetMode((acc and turn) and "both" or acc and "accept" or turn and "turnin" or "off")
    end
end
-- where your hits show: one of three, ticked only while Combat text is on (ticking one turns it on; on stays on)
local function Where(m) return function() return ns.Flow ~= nil and db().flowOn == true and ns.Flow.Where() == m end end
local function SetWhere(m)
    return function(v)
        if not (v and ns.Flow) then return end
        ns.Flow.SetWhere(m)
        if db().flowOn ~= true then ns.Flow.Set(true) end
    end
end
-- the settings page each page's ticks are on later (a tick on another page says its own: Tick's at)
local AT = { ["The Enemies list"] = "Enemies list", ["Warning cards"] = "Enemies list",
    ["KOS, bounties and the Killboard"] = "KOS & bounties", ["Battlegrounds"] = "Battlegrounds", ["The map"] = "Guild on the map",
    ["Your bars"] = "WatchX", ["Health & power"] = "Health & power", ["Combat text"] = "Combat text",
    ["Your class"] = "Procs & cooldowns", ["Leveling and more"] = "WatchX",
    ["Teleports and portals"] = "WatchX", ["Rare scan and phone alerts"] = "Alerts & scan",
    ["Invites, summons and res"] = "Auto accept", ["All set"] = "WatchX",
    ["Welcome to WatchX"] = "WatchX", ["Quests"] = "XP boosts", ["Auction house and vendors"] = "WatchX" }
local PAGES = {
    { title = "Welcome to WatchX", logo = true,
      text = "An all-round PvP addon for World of Warcraft: Forever.\n\nWatchX keeps an eye on the players around you, warns you about the ones that matter (kill on sight, bounties, stealth) and shares what you see with your guild and friends.\n\nThis guide takes a minute. Each page covers one part of WatchX, with a picture and ticks to switch things on or off. On a new install only the Enemies list is on, and everything else is off until you tick it. You can change all of it later in the settings.",
      how = { "|cffffd100Start|r takes you through the parts so you can pick what you want", "|cffffd100Skip setup|r changes nothing, so on a new install you get only the Enemies list until you turn on more in the settings",
              "|cffffd100/wx setup|r brings this guide back any time", "|cffffd100/wx|r opens the settings, and |cffffd100/wx find <words>|r searches them",
              "Pick gold, silver or dark in |cffffd100Settings > WatchX: Look|r", "|cffffd100/wx dark|r turns the rest of the game dark too when you use the Dark look" },
      ticks = {
        Tick("Silver look", "Silver in place of gold, after a reload", function() return ns.ThemeName() == "era" end,
            function(v) ns.SetTheme(v and "era" or "forever", page) end),
        Tick("Dark look", "Gold on black, and the game darker if you like, after a reload", function() return ns.ThemeName() == "dark" end,
            function(v) ns.SetTheme(v and "dark" or nil, page) end),
        Tick("…the whole game dark too", "With the Dark look, the game's own frames turn grey too", function() return db().darkGame ~= false end,
            function(v) if ns.SetDarkGame then ns.SetDarkGame(v) else db().darkGame = v end end),
        Tick("WatchX's own icons", "KOS, bounty and kill icons in WatchX's style, not the game's", function() return db().gameIcons ~= true end,
            function(v) db().gameIcons = (not v) or nil; ns.UseIcons(); if ns.RefreshHistory then ns.RefreshHistory() end end),
        Tick("Performance graph", "Frame rate and addon time over time, seen with /wx perf", function() return db().perfOn == true end,
            function(v) if ns.Perf then ns.Perf.Set(v) else db().perfOn = v or nil end end),
        Tick("Clear view", "Turns off the game's weather, fog, glow and camera shake",
            function() return db().clearView == true end,
            function(v) if ns.GameSync then ns.GameSync.SetClear(v) else db().clearView = v or nil end end),
        Tick("Settings open where you left them", "Back on the same page and spot, even after a reload", function() return db().settingsResume ~= false end,
            function(v) db().settingsResume = v end) } },
    { title = "The Enemies list", img = "enemies",
      text = "Every enemy player around you in their class colour, the latest at the top. It shows who has you targeted, who went into stealth, who heals, and who is KOS or WANTED. A separate bar shows the cooldowns they've used, like Ice Block, Blind or Kick, until each one is back.",
      how = { "|cffffd100Click a row|r to target that player, or right-click it for KOS, a note or a bounty",
              "|cffffd100Click the title|r to open the Enemies window with everyone you've met, KOS, Wanted, the Killboard and your own page",
              "|cffffd100Right-click a button in the title|r to swap it for another, and the settings button always stays",
              "|cffffd100Right-click the title or its settings button|r to unlock the bars and move them",
              "|cffffd100Hover a row|r to see everything WatchX knows about that player",
              "|cffffd100/wx cds|r tests the enemy cooldowns bar, and |cffffd100Settings > Enemy cooldowns|r sets which ones show, their times and how long they stay",
              "|cffffd100/wx plates test|r shows the nameplate icons on your target, and in |cffffd100Settings > Nameplates|r you drag them into place or right-click one for a glow",
              "|cffffd100/wx plates check|r says what the game hides of your target, in a battleground healers are known by their buffs" },
      ticks = {
        Tick("Show the Enemies list", "The enemy players around you", function() return db().nearby end, function(v) ns.SetNearby(v) end),
        Tick("Under the mini bar", "The list hangs under the mini bar and moves with it", function() return db().nearbyAttach ~= false end,
            function(v) db().nearbyAttach = v; if ns.AttachNearby then ns.AttachNearby() end end),
        Tick("Buttons in its title", "Your own buttons and settings, or ping and fps when off",
            function() return ns.NearbyTitleMode() == "buttons" end, function(v) db().nearbyTitle = v and "buttons" or "stats" end),
        Tick("Icons on enemy nameplates", "Class, healer and KOS icons, potions and cooldowns", function() return db().plateIcons == true end,
            function(v) db().plateIcons = v; if ns.UpdatePlates then ns.UpdatePlates() end end, nil, "Nameplates"),
        Tick("…over friendly players too", "Needs friendly nameplates, which Shift+V turns on", function() return db().plateFriendly == true end,
            function(v) db().plateFriendly = v; if ns.UpdatePlates then ns.UpdatePlates() end end, nil, "Nameplates"),
        Tick("…and the buffs on them", "Like Blessing of Freedom or Ice Block, while they last", function() return db().plateBuffs ~= false end,
            function(v) db().plateBuffs = v; if ns.UpdatePlates then ns.UpdatePlates() end end, nil, "Nameplates"),
        Tick("Hide the game's buffs on enemy players", "The game's buff icons left of their health bar", function() return db().plateHideBuffs == true end,
            function(v) db().plateHideBuffs = v; if ns.UpdatePlates then ns.UpdatePlates() end end, nil, "Nameplates"),
        Tick("Hide the game's stun icon", "The game's stun, root or silence icon by the health bar", function() return db().plateHideCC == true end,
            function(v) db().plateHideCC = v or nil; if ns.UpdatePlates then ns.UpdatePlates() end end, nil, "Nameplates"),
        Tick("Nameplates from farther away", "As far as the game allows, so you see enemies sooner", function() return db().plateFar ~= false end,
            function(v) db().plateFar = v; ns.Safe("far plates", ns.FarPlates) end, nil, "Nameplates"),
        Tick("Enemy cooldowns bar", "Their cooldowns, like Ice Block or Blind, until they're back", function() return db().enemyCds ~= false end,
            function(v) if ns.EnemyCds then ns.EnemyCds.Set(v) else db().enemyCds = v end end, nil, "Enemy cooldowns") } },
    { title = "Warning cards", img = "cards",
      text = "A card pops up on screen with a sound when an enemy player shows up. KOS players get a red card and WANTED players a gold one. You also get a card when an enemy near you goes into stealth or a rogue saps you, in a fight too.",
      how = { "|cffffd100Click the card|r to target that player, which works only out of a fight", "|cffffd100/wx cards|r shows a test of each card and what WatchX has seen",
              "|cffffd100Unlock bars|r at the top of the settings lets you drag the card where you want it" },
      ticks = {
        Tick("A card for every enemy", "When off, only KOS, WANTED and stealth get a card", function() return db().newEnemyCard == true end, function(v) db().newEnemyCard = v end),
        Tick("Kill on sight card", "When a KOS player shows up", function() return db().kosAlert ~= false end, function(v) db().kosAlert = v end),
        Tick("WANTED card", "When a player with a bounty shows up", function() return db().wantedAlert ~= false end, function(v) db().wantedAlert = v end,
            nil, "KOS & bounties"),
        Tick("Stealth card", "An enemy near you stealths, or a rogue saps you", function() return db().stealthWarn ~= false end, function(v) db().stealthWarn = v end),
        Tick("…guess stealth too", "From a nameplate that vanishes after a hidden cast, so it can be wrong", function() return db().stealthGuess == true end, function(v) db().stealthGuess = v; if ns.StealthGuessEvents then ns.StealthGuessEvents() end end),
        Tick("Sounds", "Each card has its own sound, set in Settings > Enemies list", function() return db().stealthSound ~= false end, function(v) db().stealthSound = v end),
        Tick("Their buffs on top", "Every buff on enemy players, in a row over their debuffs", function() return db().targetMagic == true end,
            function(v) db().targetMagic = v or nil; if ns.TargetBuffs then ns.TargetBuffs.Paint() end; if ns.UpdatePlates then ns.UpdatePlates() end end, nil, "Nameplates"),
        Tick("Your target marked", "A frame and arrows on its nameplate when you tab. More in Target mark",
            function() local TM = ns.TargetMark return TM ~= nil and (TM.Drawn() or TM.On("tmDim") or TM.On("tmBig")) end,
            function(v) local TM = ns.TargetMark if not TM then return end
                if v then TM.Set("tmFrame", true); TM.Set("tmArrows", true)
                else for _, m in ipairs(TM.MARKS) do TM.Set(m[1], false) end end
            end, nil, "Target mark"),
        Tick("No level on players at 60", "The game's level box beside a 60's health bar, hidden", function() return ns.TargetMark and ns.TargetMark.HideMaxOn() end,
            function(v) if ns.TargetMark then ns.TargetMark.SetHideMax(v) end end, nil, "Target mark"),
        Tick("A sound when they get a big buff", "Divine Shield or Ice Block near you in a battleground", function() return db().plateBuffSound ~= false end,
            function(v) db().plateBuffSound = v; if ns.PlateBox then ns.PlateBox.Changed() end end, nil, "Nameplates"),
        Tick("Grounding Totem alert", "An icon mid-screen while an enemy's totem is up", function() return db().grounding ~= false end,
            function(v) db().grounding = v; if ns.Grounding then ns.Grounding.Changed() end end, nil, "Nameplates"),
        Tick("Tell my guild what I spot", "A line in guild chat with who and where, not in battlegrounds", function() return db().shareGuild == true end,
            function(v) db().shareGuild = v end) } },
    { title = "KOS, bounties and the Killboard", img = "killboard",
      text = "Put players, or whole guilds, on kill on sight, and put a bounty on a player's head to make them WANTED. Your KOS list and bounties go to your guild and friends who run WatchX, and theirs come to you.\n\nThe Killboard ranks you, your guild and your friends by KOS kills, then bounties.",
      how = { "|cffffd100Right-click a player|r (their frame, your target or a row in the list) for KOS, Avoid, Good or a note",
              "|cffffd100The Killboard|r is the crown in the Enemies list's title, or type |cffffd100/wx standings|r",
              "|cffffd100/wx me|r opens your own page, and |cffffd100/wx kos|r shows who your KOS list reached",
              "|cffffd100/wx death|r shows who was on you when you died and how much each one dealt",
              "|cffffd100At a mailbox|r one button pays every bounty you owe",
              "|cffffd100/wx plan|r opens the PvP planner, where Ctrl-click tries on a piece of rank gear" },
      ticks = {
        Tick("Share my KOS list", "With your guild and friends", function() return db().kosShare ~= false end, function(v) db().kosShare = v end),
        Tick("…take theirs", "Their KOS players become yours, marked with who sent them", function() return db().kosTake ~= false end, function(v) db().kosTake = v end),
        Tick("WANTED bounties", "Post bounties, claim them and get paid", function() return db().wantedOn ~= false end, function(v) db().wantedOn = v end),
        Tick("Avoid list", "A warning when one of them invites you or is in your group", function() return db().avoidGroup ~= false end, function(v) db().avoidGroup = v end,
            nil, "Avoid & Good"),
        Tick("Good list", "A green [Good] before their chat lines", function() return db().goodChat ~= false end, function(v) db().goodChat = v end,
            nil, "Avoid & Good"),
        Tick("PvP planner bar", "Your rank and battlegrounds left, from level 55 or a rank", function() return db().planBar ~= false end,
            function(v) db().planBar = v; if ns.RefreshPlanBar then ns.RefreshPlanBar() end end, nil, "PvP planner"),
        Tick("Planner bar on the Enemies list", "As wide as the list, and moves and fades with it", function() return db().planBarOnList == true end,
            function(v) if ns.SetPlanBarOnList then ns.SetPlanBarOnList(v) else db().planBarOnList = v end end, nil, "PvP planner"),
        Tick("Enemy team under the planner bar", "In battlegrounds, where the Enemies list is hidden",
            function() return db().bgEnemiesOnBar == true end, function(v) if ns.BGE then ns.BGE.SetOnBar(v) else db().bgEnemiesOnBar = v end end, nil, "Battlegrounds"),
        Tick("Enemy grid in Alterac Valley", "A square in class colour for each enemy, under the planner bar", function() return db().bgEnemyGrid ~= false end,
            function(v) db().bgEnemyGrid = v; if ns.BGE then ns.BGE.GridRefresh() end end, nil, "Battlegrounds"),
        Tick("Enemy team list in Alterac Valley", "The whole list there too, all 40 of them", function() return db().bgEnemiesBig == true end,
            function(v) db().bgEnemiesBig = v; if ns.BGE then ns.BGE.Refresh() end end, nil, "Battlegrounds") } },
    { title = "Battlegrounds", img = "bg",
      text = "Call-outs for your team by each base in Arathi Basin and Darkspear Islands and the enemy flag carrier in Warsong Gulch, with a ping. You also see the whole enemy team with their health, about how long is left in the queue, how long you have left to enter and who in your guild popped with you.",
      how = { "|cffffd100Click a button|r to send its line to battleground chat, like 2-3 INC Stables, with a ping on you",
              "|cffffd100Click a flag carrier's name|r or one in the enemy team's list to target them, in a fight too",
              "|cffffd100/wx bg|r shows them all for 30 seconds, and |cffffd100Unlock bars|r moves them (Show picks one group)",
              "|cffffd100Shift-click the queue box|r to tell your party the time left, or let WatchX do it by itself in |cffffd100Settings > Battlegrounds|r",
              "|cffffd100Settings > Battlegrounds|r switches each one on or off and sets their opacity",
              "|cffffd100/wx games|r lists each game with the Honor and Rank Points it gave" },
      ticks = {
        Tick("Arathi Basin call-outs", "1, 2-3, BIG and SAFE by each base's map icon", function() return db().bgAbCalls ~= false end,
            function(v) db().bgAbCalls = v; if ns.BG then ns.BG.Refresh() end end),
        Tick("Warsong Gulch call-outs", "Where their flag carrier is, FC to focus them, Assist FC, a tactic", function() return db().bgWsgCalls ~= false end,
            function(v) db().bgWsgCalls = v; if ns.BG then ns.BG.Refresh() end end),
        Tick("Darkspear Islands call-outs", "A row for each base and one for the flag", function() return db().bgDiCalls ~= false end,
            function(v) db().bgDiCalls = v; if ns.BG then ns.BG.Refresh() end end),
        Tick("Ping with the call-outs", "A warning ping on you, or on the flag carrier", function() return db().bgPing ~= false end,
            function(v) db().bgPing = v; if ns.BG then ns.BG.Refresh() end end),
        Tick("Who carries the flags", "Their names in class colour, click to target", function() return db().bgCarriers ~= false end,
            function(v) db().bgCarriers = v; if ns.BG then ns.BG.Refresh() end end),
        Tick("Win timer", "Who wins and when in Arathi Basin, shift-click to tell your team", function() return db().bgWinTimer ~= false end,
            function(v) db().bgWinTimer = v; if ns.BG then ns.BG.Refresh() end end),
        Tick("Resurrection timer", "The seconds to the next wave, the enemies' in red", function() return db().rezTimer ~= false end,
            function(v) db().rezTimer = v; if ns.Rez then ns.Rez.Check() end end),
        Tick("Invite timer", "How long you have left to enter, under the invite", function() return db().bgInvite ~= false end,
            function(v) db().bgInvite = v; if ns.Queue then ns.Queue.Check() end end),
        Tick("Time left in the queue", "A box with about how long is left, from how long your queues took", function() return db().bgWait ~= false end,
            function(v) db().bgWait = v; if ns.Queue then ns.Queue.PaintWait() end end),
        Tick("Enemy team list", "Their whole team with health, click to target", function() return db().bgEnemies ~= false end,
            function(v) db().bgEnemies = v; if ns.BGE then ns.BGE.Refresh() end end),
        Tick("Check the pop with your guild", "Who in your guild popped with you", function() return db().bgQueueSync ~= false end,
            function(v) db().bgQueueSync = v end),
        Tick("Alterac Valley towers and bosses", "Its towers and bunkers with the time till they burn, and its bosses' health",
            function() return db().bgAvStatus ~= false end, function(v) db().bgAvStatus = v; if ns.AV then ns.AV.Refresh() end end) } },
    { title = "The map", img = "map",
      text = "A KOS or WANTED player seen by you, your guild or a friend is pinned on your maps where they were last seen, for 10 to 30 minutes. Hover the pin to see who saw them, when, and where they usually are.\n\nGuild members who run WatchX show as dots in their class colour on your map, and you on theirs.\n\nA mark floats over the herb, ore or quest thing near you, in gold or the game's colour for your skill-up. Things you can't use, like herbs without Herbalism, get no mark.",
      how = { "|cffffd100The WatchX button on the world map|r shows how many are on it, and a click picks what's shown",
              "|cffffd100Every one's last spot|r on that button shows all of them, however old",
              "|cffffd100/wx guild|r shows who in your guild shares where they are, and more is in |cffffd100Settings > Guild on the map|r",
              "|cffffd100Who's online|r beside it lists your guild and friends with WatchX, and a click on a name turns the map to them" },
      ticks = {
        Tick("KOS and WANTED on the map", "On the world map and minimap", function() return db().kosMap ~= false end,
            function(v) db().kosMap = v; if ns.RefreshSeenPins then ns.RefreshSeenPins() end end, nil, "KOS & bounties"),
        Tick("Guild on the map", "Dots for guild members with WatchX, and you on their maps", function() return db().guildMap ~= false end,
            function(v) if ns.SetGuildMap then ns.SetGuildMap(v) else db().guildMap = v end end),
        Tick("…share my position", "Off hides you from your guild, but you still see them", function() return db().guildShare ~= false end,
            function(v) if ns.SetGuildShare then ns.SetGuildShare(v) else db().guildShare = v end end),
        Tick("Who's online on the map", "Guild and friends with WatchX, and a click shows where they are", function() return db().whoButton ~= false end,
            function(v) if ns.SetWhoButton then ns.SetWhoButton(v) else db().whoButton = v end end),
        Tick("Herbs and ores near you", "A mark over the herb, ore or quest thing near you, if you can use it",
            function() return db().nearGlow ~= false end,
            function(v) if ns.GameSync then ns.GameSync.SetNear(v) else db().nearGlow = v and true or false end end, nil, "WatchX"),
        Tick("Arrows over quest mobs", "The same arrow over each mob your quests need", function() return db().questMobMarks ~= false end,
            function(v) if ns.GameSync then ns.GameSync.SetQuestMobs(v) else db().questMobMarks = v and true or false end end, nil, "WatchX"),
        Tick("The whole map", "The world map shows the parts you haven't explored yet too", function() return db().mapReveal ~= false end,
            function(v) if ns.MapReveal then ns.MapReveal.Set(v) else db().mapReveal = v end end, nil, "WatchX"),
        Tick("Flight masters on the map", "Your side's flight masters, grey where you haven't found them yet", function() return db().mapTaxi ~= false end,
            function(v) if ns.MapReveal then ns.MapReveal.SetTaxi(v) else db().mapTaxi = v end end, nil, "WatchX") } },
    { title = "Your bars", img = "combat",
      text = "Small bars for a fight that you can put anywhere. They show your casts, your next swing or wand shot, how much your shield still soaks up and how far away your target is, plus a warning when your health gets low.",
      how = { "|cffffd100Unlock bars|r at the top of the settings lets you drag them into line, and the mouse wheel sizes them",
              "|cffffd100/wx cast|r, |cffffd100/wx swing|r, |cffffd100/wx shield|r, |cffffd100/wx range demo|r and |cffffd100/wx hp|r test each one",
              "|cffffd100/wx gear|r opens the gear and trinket settings, and |cffffd100/wx gear <set>|r puts a set on",
              "|cffffd100Settings > Gear & trinkets|r can also give your race's spells buttons, like Stoneform or War Stomp, that line up with your trinkets when you drag them side by side",
              "Each bar has its own page in the settings for what it shows, its look and its size",
              "|cffffd100/wx font|r switches the font on all of WatchX's bars, or pick one on any bar's page" },
      ticks = {
        Tick("Cast bar", "Your casts with icon, time and latency", function() return db().castBar == true end,
            function(v) db().castBar = v; if ns.RefreshCast then ns.RefreshCast() end end, nil, "Cast bar"),
        Tick("…ticks on channels", "A mark for each tick of Blizzard, Drain Life or Arcane Missiles", function() return db().castTicks ~= false end,
            function(v) db().castTicks = v; if ns.RefreshCast then ns.RefreshCast() end end, nil, "Cast bar"),
        Tick("…your wand shots too", "The cast bar times your wand shots, and the wand timer goes off", function() return db().castWand == true end,
            function(v) if ns.SetCastWand then ns.SetCastWand(v) else db().castWand = v end end, nil, "Cast bar"),
        Tick("…your melee swings too", "The cast bar times your swings, and the swing timer goes off", function() return db().castSwing == true end,
            function(v) if ns.SetCastSwing then ns.SetCastSwing(v) else db().castSwing = v end end, nil, "Cast bar"),
        Tick("Swing timer", "Your next melee swing, and Heroic Strike or Maul waiting for it", function() return db().swingTimer ~= false end,
            function(v) db().swingTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end, nil, "Swing & wand timer"),
        Tick("Wand timer", "Your next wand shot, or a hunter's Auto Shot", function() return db().wandTimer ~= false end,
            function(v) db().wandTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end, nil, "Swing & wand timer"),
        Tick("Shield", "How much your shields still soak up, like Ice Barrier or a ward", function() return db().shieldBar ~= false end,
            function(v) db().shieldBar = v; if ns.UpdateShield then ns.UpdateShield() end end, nil, "Shield"),
        Tick("Range", "How far away your target is, in yards", function() return db().plateRange ~= false end,
            function(v) db().plateRange = v; if ns.StartRange then ns.StartRange() end end, nil, "Range"),
        Tick("Low health", "A pulsing icon under 20% health, red under 10%", function() return db().lowHp ~= false end,
            function(v) db().lowHp = v; if ns.UpdateLowHP then ns.UpdateLowHP() end end),
        Tick("…as text", "The words LOW HEALTH 18% instead of the icon", function() return db().lowHpStyle == "text" end,
            function(v) if ns.LowHPStyle then ns.LowHPStyle(v and "text" or "icon") else db().lowHpStyle = v and "text" or nil end end),
        Tick("Gear & trinkets", "Swap gear and trinkets with a click, with sets and a trinket queue", function() return db().gearOn == true end,
            function(v) if ns.Gear then ns.Gear.Set(v) else db().gearOn = v end end, nil, "Gear & trinkets"),
        Tick("…swaps wait while you ride", "Armour and trinkets you pick on a mount go on when you get off", function() return db().gearMountWait == true end,
            function(v) db().gearMountWait = v or nil; if not v and ns.Gear and ns.Gear.mountWait then ns.Gear.AfterFight() end end, nil, "Gear & trinkets") } },
    { title = "Health & power", img = "resources",
      text = "Your health and mana mid-screen, where your eyes are in a fight. A white spark runs across the mana bar to the next regen tick every 2 seconds, and across energy for rogues and cat druids. After you spend mana, a blue spark counts down the 5-second rule. While you cast, the mana the spell will cost lights up on the bar.",
      how = { "|cffffd100Unlock bars|r at the top of the settings lets you drag it into line with the others, and the wheel sizes it",
              "|cffffd100Settings > Health & power|r sets which bars show, the numbers on them, and their width and height",
              "|cffffd100/wx res|r runs a 10-second test" },
      ticks = {
        Tick("Health & power", "Mid-screen in a fight or when you're not full", function() return db().resBar == true end,
            function(v) db().resBar = v; Res() end),
        Tick(function() return (ns.Res and ns.Res.PowerWord and ns.Res.PowerWord() or "Mana") .. " on top" end,
            "Above your health bar instead of below it", function() return db().resOrder == "mp" end,
            function(v) db().resOrder = v and "mp" or nil; Res() end),
        Tick("…faded out of a fight", "Always shown, but see-through when you're not fighting",
            function() return db().resShow == "fade" end,
            function(v) db().resShow = v and "fade" or nil; Res() end),
        Tick("Mana in forms", "A small mana bar while you're in a form", function() return db().druidMana ~= false end,
            function(v) db().druidMana = v; Res() end, Druid),
        Tick("Regen ticks", "A spark runs to the next mana or energy tick", function() return db().resTicks ~= false end,
            function(v) db().resTicks = v; Res() end),
        Tick("The 5-second rule", "A blue spark counts it down after you spend mana", function() return db().resFSR ~= false end,
            function(v) db().resFSR = v; Res() end),
        Tick("What your cast will cost", "The mana it takes lights up while you cast", function() return db().resCost ~= false end,
            function(v) db().resCost = v; Res() end),
        Tick("While you eat or drink", "Lights up how far your food or drink will fill the bar", function() return db().resEat ~= false end,
            function(v) db().resEat = v; Res() end),
        Tick("Glow at low health", "The health bar's edge pulses amber under 20%, red under 10%", function() return db().resLowHp ~= false end,
            function(v) db().resLowHp = v; Res() end),
        Tick("Shields on the health bar", "A thin strip over it, full when new, in place of the shield bar", function()
                local w = db().shieldWhere
                return w == "health" or w == "both"
            end, function(v)
                db().shieldWhere = v and "health" or "bar"
                if ns.UpdateShield then ns.UpdateShield() end
                Res()
            end),
        Tick("Heals on their way", "A turquoise field shows the heals being cast on you", function() return db().resHeal ~= false end,
            function(v) db().resHeal = v; Res() end),
        Tick("Shield time on the health bar", "A thin line along its top that shrinks as your shield runs out",
            function() return db().shieldTimeLine ~= false end, function(v) db().shieldTimeLine = v; Res() end,
            function() return not Druid() end, "Shield") } },
    { title = "Combat text", img = "combat",
      text = "Your hits, heals, loot, XP, reputation and honour rise on screen, each with its icon, in place of the game's own numbers. You pick how your hits on a mob show. WatchX's numbers can rise over it, the game's numbers can get WatchX's icon beside each, or they can go in a spot of your own.\n\nWith or without it, you can also have +Combat and -Combat, a big KILLING BLOW and a line when a buff is dispelled.",
      how = { "|cffffd100Settings > Combat text|r sets where your hits show, each lane, the font and the size",
              "|cffffd100/wx flow test|r runs a test, and |cffffd100/wx kb|r and |cffffd100/wx dispel|r test the others",
              "|cffffd100Unlock bars|r lets you move each lane, and the wheel sizes it" },
      ticks = {
        Tick("Combat text", "Hits, heals, loot and XP with icons, in place of the game's", function() return db().flowOn == true end,
            function(v) if ns.Flow then ns.Flow.Set(v) else db().flowOn = v end end),
        Tick("…your hits over your target", "WatchX's numbers rise from the mob, each with an icon", Where("target"), SetWhere("target")),
        Tick("…the game's numbers", "The game draws your hits and WatchX adds each spell's icon", Where("game"), SetWhere("game")),
        Tick("…your hits in your own place", "A lane you can drag anywhere with Unlock bars", Where("lane"), SetWhere("lane")),
        Tick("…your pet's hits", "A little smaller, with its face beside them", function() return db().flowPet ~= false end,
            function(v) db().flowPet = v; if ns.Flow and ns.Flow.Refresh then ns.Flow.Refresh() end end),
        Tick("…your hits on other mobs too", "Area spells and cleaves on each mob they hit", function() return db().flowAoe ~= false end,
            function(v) db().flowAoe = v; if ns.Flow and ns.Flow.Refresh then ns.Flow.Refresh() end end),
        Tick("+Combat / -Combat", "On screen when a fight starts and ends, in place of the game's own", function() return db().combatText == true end,
            function(v) db().combatText = v; if ns.GameCombatState then ns.GameCombatState(true) end end),
        Tick("Killing blow", "A big KILLING BLOW when you kill an enemy player", function() return db().kbSplash ~= false end, function(v) db().kbSplash = v end),
        Tick("Dispels", "When you dispel something, or an enemy dispels your buff", function() return db().dispels ~= false end,
            function(v) db().dispels = v end) } },
    { title = "Your class", img = "combat",
      text = "Helpers for your class. A glowing icon shows when a proc comes up (Overpower, Clearcasting, Fingers of Frost), a spell's icon shows when its cooldown is back, and WatchX buys your reagents at a vendor up to the amount you keep.",
      how = { "|cffffd100/wx procs|r and |cffffd100/wx pulse|r test each one",
              "|cffffd100Settings > Procs & cooldowns|r sets the sound, size and look, and suggests more to watch (your racial, trinkets, potions)",
              "|cffffd100Settings > Combo points|r lets rogues and druids pick where they go and their colours",
              "|cffffd100Settings > Restock|r sets how many of each to keep, your own items and a rogue's poisons" },
      ticks = {
        Tick("Class procs", "A glowing icon for Overpower, Fingers of Frost and the like", function() return db().procs ~= false end,
            function(v) db().procs = v; if ns.ProcScan then ns.Safe("procs", ns.ProcScan) end end),
        Tick("The game's proc art", "The game's own proc pictures instead of icons", function() return db().procLook == "art" end,
            function(v) if ns.ProcLookSet then ns.ProcLookSet(v and "art" or nil) else db().procLook = v and "art" or nil end end),
        Tick("Buffs & procs", "Gear procs, your racial and buffs you add, as icons of their own",
            function() return db().procBuffs ~= false end,
            function(v) if v then db().procBuffs = nil else db().procBuffs = false end; if ns.ProcRewatch then ns.ProcRewatch() end; if ns.ProcLayout then ns.ProcLayout() end end),
        Tick("Cooldown ready", "A spell's icon mid-screen when its cooldown is back", function() return db().cdPulse ~= false end,
            function(v) db().cdPulse = v; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end),
        Tick("Buffs from others", "Their icon mid-screen when someone gives you Innervate, Blessing of Protection and the like",
            function() return db().bigBuffs ~= false end, function(v) db().bigBuffs = v end),
        Tick("Trinket ready", "Its icon mid-screen when a trinket is ready, even with gear bars off", function() return db().gearReady ~= false end,
            function(v) db().gearReady = v; if ns.Gear and ns.Gear.WatchReady then ns.Gear.WatchReady() end end, nil, "Gear & trinkets"),
        Tick("Red on your action buttons", "The icon turns red when the spell can't reach your target", function() return db().rangeButtons ~= false end,
            function(v) if ns.ActionRange then ns.ActionRange.Set(v) else db().rangeButtons = v end end, nil, "Range"),
        Tick("Seals", "The seal you have on and its time left, and No seal in a fight", function() return db().seals ~= false end,
            function(v) db().seals = v; if ns.Seals then ns.Seals.Update() end end,
            function() return select(2, UnitClass("player")) == "PALADIN" end, "Seals"),
        Tick("Combo points on your target", "On its nameplate, for players and mobs", function() return db().plateCombo ~= false end,
            function(v) db().plateCombo = v; if ns.UpdateCombo then ns.UpdateCombo() end end, RogueDruid, "Combo points"),
        Tick("Combo points with your bars", "With the Health & power bars, which need to be on", function() return db().resCombo == true end,
            function(v) db().resCombo = v; Res() end, RogueDruid, "Combo points"),
        Tick("Restock", "Buys your reagents at a vendor, up to the amount you keep", function() return db().restockOn == true end,
            function(v) db().restockOn = v end, nil, "Restock"),
        Tick("Right-click lockboxes", "Casts Pick Lock on a locked box in your bags", function() return db().pickLockClick ~= false end,
            function(v) db().pickLockClick = v end, function() local _, c = UnitClass("player"); return c == "ROGUE" end, "WatchX") } },
    { title = "Leveling and more", img = "leveling",
      text = "An XP bar that tells you when you'll level, your XP boosts (rested, food, sleeping bag, campfire), an icon for each buff of yours that's missing, and a warning before an elixir or food buff runs out. Learned a new rank? WatchX offers to put it on your action bars.",
      how = { "|cffffd100Shift-click the XP bar|r to count XP an hour again from now",
              "|cffffd100Click a rebuff icon|r to cast that buff",
              "|cffffd100/wx spells|r looks for new ranks of the spells on your bars",
              "|cffffd100/wx liminal|r finds someone resting in a town and asks them for an invite, for the Scroll of Liminal Passage",
              "|cffffd100Right-click someone in your group|r to use Liminal Passage on them" },
      ticks = {
        Tick("XP bar", "With XP an hour and when you'll level, below max level", function() return db().xpBar ~= false end, function(v) db().xpBar = v; if ns.RefreshXPBar then ns.RefreshXPBar() end end,
            nil, "XP boosts"),
        Tick("Hide the game's honor bar", "It only shows Honor 0 / 5500 in a battleground", function() return db().bgHideHonor ~= false end,
            function(v) db().bgHideHonor = v; if ns.BG then ns.BG.HideHonor() end end, nil, "Battlegrounds"),
        Tick("XP boosts", "Rested, XP food, sleeping bag and the like", function() return db().levelHelper ~= false end,
            function(v) db().levelHelper = v; if ns.RefreshLevel then ns.RefreshLevel() end end, nil, "XP boosts"),
        Tick("Rebuff icons", "Icons for your own missing buffs, which cast them when clicked", function() return db().rebuffOn ~= false end,
            function(v) db().rebuffOn = v; if ns.RefreshRebuff then ns.Safe("rebuff icons", ns.RefreshRebuff) end end, nil, "Rebuff icons"),
        Tick("Buff warnings", "Before an elixir or food buff runs out", function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end,
            nil, "Buff warnings"),
        Tick("…with a sound", "A sound with each warning", function() return db().buffSound ~= false end, function(v) db().buffSound = v end,
            nil, "Buff warnings"),
        Tick("Eating and drinking timer", "Time left and the health or mana you'll get", function() return db().eatTimer ~= false end,
            function(v) db().eatTimer = v; if ns.RefreshEating then ns.RefreshEating() end end),
        Tick("Well Fed timer", "\"Well Fed in 7s\" while you eat, even with the eating timer off", function() return db().eatFedTimer ~= false end,
            function(v) db().eatFedTimer = v; if ns.RefreshEating then ns.RefreshEating() end end),
        Tick("Sleeping bag & campfire", "While you camp, the bag's stacks and the fire's time left", function() return db().campTimer ~= false end,
            function(v) db().campTimer = v; if ns.RefreshEating then ns.RefreshEating() end end),
        Tick("Spell ranks", "Asks to put a new rank on your bars when you learn one", function() return db().rankCheck ~= false end,
            function(v)
                db().rankCheck = v
                if v and ns.Ranks and ns.Ranks.Check then ns.Safe("spell ranks", ns.Ranks.Check, "learn") end
            end, nil, "Spell ranks"),
        Tick("Liminal Passage helper", "Finds someone resting in a town and asks for an invite", function() return db().liminalOn ~= false end,
            function(v) db().liminalOn = v; if not v and WatchXLiminal then WatchXLiminal:Hide() end end) } },
    { title = "Quests", img = "leveling",
      text = "The quests you track on your screen, with each quest's item as a button to click, in a fight too. Click a quest and an arrow points the way to it. WatchX can also take and hand in quests for you.",
      how = { "|cffffd100Click a quest|r on the panel for the arrow, again to stop, and |cffffd100right-click|r it for more",
              "|cffffd100Hold Shift|r as you talk to an NPC to take or hand in a quest yourself",
              "|cffffd100The quest log|r on the map shows each zone's quests and XP, green when one is ready" },
      ticks = {
        Tick("Quests on screen", "The quests you track, each with its quest item to click",
            function() return db().questList == true end, function(v) if ns.QuestList then ns.QuestList.Set(v) else db().questList = v end end, nil, "XP boosts"),
        Tick("…arrow to the quest", "Click a quest and an arrow points the way, with the yards to go",
            function() return db().questArrow ~= false end, function(v) if ns.QuestList then ns.QuestList.SetArrow(v) else db().questArrow = v end end, nil, "XP boosts"),
        Tick("Take quests for you", "As you talk to the NPC. Hold Shift to do it yourself", AutoGet("accept"), AutoSet("accept"), nil, "XP boosts"),
        Tick("Hand quests in for you", "Done ones handed in. A reward to choose is left to you", AutoGet("turnin"), AutoSet("turnin"), nil, "XP boosts"),
        Tick("Quest log: XP by zone", "Your quest count, and each zone's quests and XP",
            function() return db().questZones ~= false end, function(v) if ns.QuestZones then ns.QuestZones.Set(v) else db().questZones = v end end, nil, "XP boosts"),
        Tick("Quest log: zones collapsed", "Each zone stays collapsed until you open it",
            function() return db().questShut ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetShut(v) else db().questShut = v end end, nil, "XP boosts"),
        Tick("Quest log: ready to hand in", "In the quest log, it lists only those and who to take them to",
            function() return db().questReady ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetReady(v) else db().questReady = v end end, nil, "XP boosts"),
        Tick("Quest log: collapse and expand all", "Two buttons in the search box collapse or expand every zone",
            function() return db().questFold ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetFold(v) else db().questFold = v end end, nil, "XP boosts"),
        Tick("Quest log: untrack all", "A button in the search box takes every quest off your tracker",
            function() return db().questUntrack ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetUntrack(v) else db().questUntrack = v end end, nil, "XP boosts"),
        Tick("Hide the objective tracker", "Keeps the game's All Objectives list off your screen",
            function() return db().questTrackerHide == true end, function(v) if ns.QuestZones then ns.QuestZones.SetTracker(v) else db().questTrackerHide = v end end, nil, "XP boosts") } },
    { title = "Teleports and portals", img = "portals", show = Mage,
      text = "Mages get one button for every teleport and portal they know. Click it, then the town. Forever's Scroll of Liminal Passage is there too, for anyone in your party.\n\nSelling portals? WatchX spots who wants one in chat (\"WTB port to IF\"), whispers your price and invites them. It also lists them, and a click on one casts the portal.",
      how = { "|cffffd100/wx ports macro|r makes a macro for your action bars", "|cffffd100Shift-drag the list|r to choose which side of the button it opens on",
              "|cffffd100Sell portals|r in the teleports list starts selling, and so do a right-click on the button and |cffffd100/wx sell|r",
              "|cffffd100Settings > Portal seller|r sets your price",
              "|cffffd100/wx sell log|r opens the ledger with who's waiting, who paid and every trade, and |cffffd100/wx sell test|r sends a pretend buyer" },
      ticks = {
        Tick("The teleports button", "Click it, then the town", function() return db().portsButton ~= false end,
            function(v) db().portsButton = v; if ns.RefreshPorts then ns.RefreshPorts() end end),
        Tick("Portal seller", "Lists who asks for a portal in chat, and one click casts it", function() return db().sellOn ~= false end,
            function(v)
                db().sellOn = v
                if not v and ns.Sell then ns.Sell.SetSelling(false, true) end
                if ns.Sell and ns.Sell.Refresh then ns.Safe("portal seller", ns.Sell.Refresh) end
            end, nil, "Portal seller"),
        Tick("…open the ledger when you start", "A window with who's waiting and who paid", function() return db().sellBookOpen == true end,
            function(v) db().sellBookOpen = v end, nil, "Portal seller"),
        Tick("…sounds for invites and joins", "When you invite a buyer or one joins, while you sell", function()
                return ns.SoundChoice("sellInvite") ~= "off" or ns.SoundChoice("sellJoin") ~= "off" end,
            function(v)
                if type(db().sounds) ~= "table" then db().sounds = {} end
                for _, k in ipairs({ "sellInvite", "sellJoin" }) do   -- (on: the one you picked stays – only "off" goes)
                    if not v then db().sounds[k] = "off" elseif db().sounds[k] == "off" then db().sounds[k] = nil end
                end
            end, nil, "Portal seller"),
        Tick("Right-click scrolls", "Casts Comprehend Scroll on a \"Scroll: …\" in your bags", function() return db().comprehendClick ~= false end,
            function(v) db().comprehendClick = v end),
        Tick("Purple scrolls in your bags", "Every \"Scroll: …\" gets a light purple edge", function() return db().scrollMark ~= false end,
            function(v) db().scrollMark = v; if ns.MarkScrolls then ns.Safe("scrolls", ns.MarkScrolls) end end) } },
    { title = "Rare scan and phone alerts", img = "me",
      text = "The rare scan looks for the rares you pick, from a list of " .. #(ns.RARES or {}) .. ", and the names you add. You get a big target button when one is up, plus respawn timers and spots to stand on the map. It's off unless you tick it.\n\nWoW addons can't reach the internet, so phone alerts go through a small helper called the bridge, from GitHub Releases. It tells you about an enemy player, a rare, or being attacked while AFK.",
      how = { "|cffffd100Settings > Alerts & scan|r holds the rares and names you watch",
              "Set up your phone link (ntfy or Discord) and send a test under Phone in |cffffd100Settings > Alerts & scan|r" },
      ticks = {
        Tick("Rare scan", "Rare mobs and the names you add", function() return db().scanOn ~= false end, function(v) if ns.SetScan then ns.SetScan(v) else db().scanOn = v end end),
        Tick("Spots on the map", "Where to stand for the rares you watch", function() return db().mapSpots ~= false end,
            function(v) db().mapSpots = v; if ns.UpdateMapPins then ns.Safe("map pins", ns.UpdateMapPins) end end),
        Tick("Mini bar", "The scan's bar on screen, with the Enemies list under it", function() return db().show ~= false end,
            function(v) if ns.SetMiniShown then ns.SetMiniShown(v) else db().show = v end end),
        Tick("Phone alerts", "Sent to ntfy or Discord by the bridge", function() return db().whisper == true end,
            function(v) db().whisper = v end),
        Tick("Alert on any enemy player", "On screen and to your phone, outside instances", function() return db().enemyPlayers == true end,
            function(v) if ns.SetEnemyPlayers then ns.SetEnemyPlayers(v) else db().enemyPlayers = v end end),
        Tick("Attacked while idle or AFK", "A phone alert", function() return db().attackAlert == true end,
            function(v) db().attackAlert = v end),
        Tick("AFK logout warning", "A phone alert 5 minutes before the game logs you out", function() return db().afkWarn == true end,
            function(v) db().afkWarn = v end),
        Tick("Your queue pops", "A phone alert with the time left to enter the battleground", function() return db().notifyQueue ~= false end,
            function(v) db().notifyQueue = v end) } },
    { title = "Invites, summons and res",
      text = "WatchX can take a group invite from your friends and guild for you, and invite a friend or guildmate who whispers inv. Summons and resurrection can go without a click too. Each one is off until you tick it.",
      how = { "|cffffd100Settings > Auto accept|r has your own word in place of inv",
              "|cffffd100Settings > Auto accept|r also says if a res in a fight or a battleground is taken",
              "An invite that could drop a queue, a battleground queue too, is left to you",
              "No one on your Avoid list is invited, and their invites are never taken",
              "Each invite, summon and res WatchX takes is said in the chat" },
      ticks = {
        Tick("Accept invites", "From your friends and guild, unless you're in a queue",
            function() return db().autoInvite == true end, function(v) db().autoInvite = v end),
        Tick("Invite on a word", "Friends and guildmates who whisper inv get an invite",
            function() return db().autoInvWord == true end, function(v) db().autoInvWord = v end),
        Tick("Accept summons", "At once, or as soon as a fight is over",
            function() return db().autoSummon == true end, function(v) db().autoSummon = v end),
        Tick("Accept resurrection", "As soon as the game lets you take it",
            function() return db().autoRes == true end, function(v) db().autoRes = v end) } },
    { title = "Auction house and vendors",
      text = "The auction house gets a WatchX tab. Sell lists what's in your bags with its price, Buy finds things as you type, and Deals shows what's for sale for less than it usually brings. Item tooltips say where a thing sells best, and a vendor's window gets a list of what's better sold there.",
      how = { "|cffffd100Scan prices|r in the WatchX tab reads the whole auction house, and the usual prices get better with each day you do",
              "|cffffd100Watch|r in Deals keeps looking while the auction house is open",
              "|cffffd100Right-click|r something in Sell or the vendor's list to never sell it" },
      ticks = {
        Tick("Prices in tooltips", "SELL ON AH or VENDOR, and the WatchX tab at the auction house", function() return db().priceTips ~= false end,
            function(v) if ns.Prices then ns.Prices.Set(v) else db().priceTips = v end end),
        Tick("What to vendor", "A button at a vendor with what's better sold there, to tick and sell", function() return db().vendorList ~= false end,
            function(v) if ns.BagSets then ns.BagSets.Vendor.Set(v) else db().vendorList = v end end, nil, "Gear & trinkets"),
        Tick("Gear sets in your bags", "Set icons on their items, and a vendor asks before you sell one",
            function() return db().bagSets ~= false end, function(v) if ns.BagSets then ns.BagSets.Set(v) else db().bagSets = v end end, nil, "Gear & trinkets"),
        Tick("Ask before selling quest items", "A vendor asks before you sell something a quest needs",
            function() return db().bagQuest ~= false end, function(v) if ns.BagSets then ns.BagSets.SetQuest(v) else db().bagQuest = v end end, nil, "Gear & trinkets"),
        Tick("One bag", "All your bags in one window, with item level on gear and a colour for each kind",
            function() return db().bagOne == true end, function(v) if ns.Bags then ns.Bags.Set(v) else db().bagOne = v end end) } },
    { title = "All set", logo = true,
      text = "WatchX is ready. You can change all of this later. Each part has its own page in the settings, and the first page switches whole parts on or off.",
      how = { "|cffffd100/wx|r opens the settings, which are also under Esc > Options > AddOns > WatchX",
              "|cffffd100Unlock bars|r at the top of the settings lets you drag anything, its Lock bar too, and |cffffd100To the middle|r brings it all back after a new resolution",
              "|cffffd100Profile|r at the top of the settings gives each character its own, and |cffffd100Copy|r makes yours the same as another to start from",
              "|cffffd100/wx standings|r opens the Killboard, |cffffd100/wx me|r your page, |cffffd100/wx plan|r the PvP planner and |cffffd100/wx legacy|r the Legacy guide",
              "|cffffd100/wx w|r opens the chat, and Settings > Chat has a key for it and a reply key that pops up a small box to answer in",
              "|cffffd100/wx commands|r lists every command, and |cffffd100/wx setup|r brings this guide back" },
      ticks = {
        Tick("Dungeon and gold journal", "Each run's time, loot and XP, and every copper in and out", function() return db().journalRuns ~= false or db().journalGold ~= false end,
            function(v) db().journalRuns = v; db().journalGold = v; if ns.Journal then ns.Safe("journal", ns.Journal.Check) end end, nil, "Journal"),
        Tick("Farm bar", "What you loot and that an hour, by itself in dungeons", function() return db().farmBar ~= false end,
            function(v) db().farmBar = v; if ns.Farm then ns.Farm.Check() end end, nil, "Journal"),
        Tick("Chat window", "Whispers, guild chat and friends in one window, with emoji", function() return db().whispersOn ~= false end,
            function(v) db().whispersOn = v; if not v and WatchXWhispers then WatchXWhispers:Hide() end; if ns.Whispers then ns.Whispers.RefreshButton() end end, nil, "Chat"),
        Tick("…its icon on screen", "Click it for the chat, and a red number shows new whispers", function() return db().whispersButton ~= false end,
            function(v) db().whispersButton = v; if ns.Whispers then ns.Whispers.RefreshButton() end end, nil, "Chat"),
        Tick("WatchX's minimap button", "Click for the Enemies window, right-click for the settings", function() return not (db().minimap and db().minimap.hide) end,
            function(v) if ns.SetMinimapShown then ns.SetMinimapShown(v) end end),
        Tick("Minimap buttons in one", "Gathers the other minimap buttons under one WatchX icon",
            function() return db().mapGather == true end,
            function(v) if ns.MapButtons then ns.MapButtons.Set(v) else db().mapGather = v end end),
        Tick("Move the game's windows", "Drag Character, Talents and the like by the title, and they stay",
            function() return db().moveWindows == true end,
            function(v) if ns.SetMoveWindows then ns.SetMoveWindows(v) else db().moveWindows = v end end),
        Tick("Bags where you put them", "Drag a bag by its title, and it opens there from then on",
            function() return db().bagMove == true end, function(v) if ns.BagsSet then ns.BagsSet(v) else db().bagMove = v end end),
        Tick("Potion alert", "FREE ACTION big mid-screen when an enemy drinks one", function() return db().potionAlert ~= false end,
            function(v) db().potionAlert = v; if ns.PotionAlerts then ns.PotionAlerts.Changed() end end, nil, "Nameplates"),
        Tick("Ranged mobs marked", "An amber or violet mark by the name of a mob that fights from range",
            function() return db().mobRange ~= false end, function(v) if ns.MobRange then ns.MobRange.Set(v) else db().mobRange = v end end, nil, "Nameplates"),
        Tick("The game's settings follow you", "Combat text, nameplates, camera and more, the same on all your PCs",
            function() return db().gameSync ~= false end,
            function(v) if ns.GameSync then ns.GameSync.Set(v) else db().gameSync = v end end) } },
}
ns.WizardPages = function() return PAGES end   -- (a test: every part of the settings has its tick here)
-- A new install: every part the guide has a tick for but the Enemies list (KEEP_TICK) starts off, each by its own tick (so it's off as the settings
-- turn it off) – what you tick is what's on. The look's ticks pick a look, not a part, and a choice of one of several
-- (where your hits show) stays as it is: both left alone.
local LOOK_TICK = { ["Silver look"] = true, ["Dark look"] = true }
local KEEP_TICK = { ["Show the Enemies list"] = true, ["Buttons in its title"] = true }
function ns.WizardAllOff()
    ns.quiet = true   -- (no "… is off" lines in the chat for what nobody switched)
    for _, p in ipairs(PAGES) do
        for _, spec in ipairs(p.ticks or {}) do
            local label = type(spec[1]) == "string" and spec[1] or ""
            if not LOOK_TICK[label] and not KEEP_TICK[label] and spec[3] and spec[4] then
                local ok, on = pcall(spec[3])
                if ok and on then pcall(spec[4], false) end
            end
        end
    end
    ns.quiet = nil
end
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
    wz:SetPoint("CENTER", 0, 10)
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
    -- the picture (or the logo), and how to use it under it: each on a card
    local C = ns.C
    wz.pic = CreateFrame("Frame", nil, wz)
    ns.Panel(wz.pic, 6, C.card, C.line)
    wz.pic:SetSize(IMG_W + 4, IMG_H + 4)
    wz.pic:SetPoint("TOPLEFT", wz, "TOPLEFT", 20, -50)
    wz.img = wz.pic:CreateTexture(nil, "ARTWORK")
    wz.img:SetPoint("TOPLEFT", 2, -2); wz.img:SetPoint("BOTTOMRIGHT", -2, 2)
    wz.logo = wz.pic:CreateTexture(nil, "ARTWORK")
    wz.logo:SetSize(150, 150)
    wz.logo:SetPoint("CENTER")
    wz.logo:SetTexture(ns.Logo and ns.Logo() or LOGO)   -- (in the look's colour)
    wz.howBox = CreateFrame("Frame", nil, wz)
    ns.Panel(wz.howBox, 8, C.card, C.line)
    wz.howBox:SetPoint("TOPLEFT", wz.pic, "BOTTOMLEFT", 0, -10)
    wz.howBox:SetPoint("BOTTOMLEFT", wz, "BOTTOMLEFT", 20, 52)
    wz.howBox:SetWidth(IMG_W + 4)
    wz.howTitle = wz.howBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    wz.howTitle:SetPoint("TOPLEFT", 10, -8)
    wz.howTitle:SetText("HOW TO")
    wz.howTitle:SetTextColor(TH.head[1], TH.head[2], TH.head[3])
    -- (how to use it: its lines on the card, each set with ns.HelpLines as the page shows)
    -- what it is, and the ticks
    wz.title = wz:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    ns.TitleFont(wz.title, 19)
    wz.title:SetTextColor(C.text[1], C.text[2], C.text[3])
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
            ns.Print("WatchX is set up. Type |cffffd100/wx|r for the settings, or |cffffd100/wx setup|r to see this guide again.")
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
        d:SetSize(7, 7)
        d:SetTexture(ns.UIM .. "circle")
        wz.dots[i] = d
    end
end
local function TickRow(i)
    local t = wz.ticks[i]
    if t then return t end
    t = CreateFrame("Frame", nil, wz)
    t:SetSize(RW, 34)
    -- as a settings row: the name and what it does on the left, the switch on the right
    t.cb = ns.OnOff(t)
    t.cb:SetPoint("TOPRIGHT", t, "TOPRIGHT", 0, -2)
    t.label = t:CreateFontString(nil, "OVERLAY")
    t.label:SetFontObject(ns.FontObj("GameFontHighlight"))
    t.label:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
    t.label:SetWidth(RW - 52)
    t.label:SetJustifyH("LEFT")
    t.label:SetWordWrap(false)
    t.hint = t:CreateFontString(nil, "OVERLAY")
    t.hint:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    t.hint:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -3)
    t.hint:SetWidth(RW - 52)   -- (one line, inside the window)
    t.hint:SetJustifyH("LEFT")
    t.hint:SetWordWrap(false)
    t.label.wxFont, t.hint.wxFont = true, true
    -- pointed at: all of what it does (the line under it may be cut short), and where it is in the settings
    local function tip(self)
        local r = self.row or self
        GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
        GameTooltip:AddLine(r.label:GetText() or "", 1, 0.82, 0)
        if (r.hint:GetText() or "") ~= "" then GameTooltip:AddLine(r.hint:GetText(), 1, 1, 1, true) end
        if r.at then GameTooltip:AddLine("Find it later in Settings > " .. r.at, 0.6, 0.6, 0.6, true) end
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
    local how, A = {}, ns.C.accent
    local a = ("|cff%02x%02x%02x"):format(A[1] * 255, A[2] * 255, A[3] * 255)   -- (what to click or type: the look's accent)
    for _, l in ipairs(p.how or {}) do how[#how + 1] = "|cffaaaaaa•|r  " .. l:gsub("|cffffd100", a) end
    wz.howLines = ns.HelpLines(wz.howLines, wz.howBox, 10, -26, IMG_W - 16, how, "GameFontHighlightSmall")
    -- the ticks under the text
    local th = ns.TextH(wz.text) or 60
    local y = -52 - 26 - th - 18
    local ticks = {}   -- (one for a class only: not for the others)
    for _, spec in ipairs(p.ticks or {}) do if not spec[5] or spec[5]() then ticks[#ticks + 1] = spec end end
    local nt = #ticks
    local step = 38
    if nt > 1 then step = math.max(36, math.min(40, math.floor((H - 56 - 34 + y) / (nt - 1)))) end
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
    wz.more:SetText(AT[p.title] and nt > 0 and "Point at a tick to learn more and where to find it later" or "")
    -- where you are
    local n = #P
    for i, d in ipairs(wz.dots) do
        if i <= n then
            d:ClearAllPoints()
            d:SetPoint("BOTTOM", wz, "BOTTOM", (i - (n + 1) / 2) * 16, 24)
            local c = i == page and A or ns.C.btnEdge   -- (this page in the accent)
            d:SetVertexColor(c[1], c[2], c[3], 1)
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
    if InCombatLockdown() then ns.Print("The setup guide can't open in a fight. Try again after it.") return end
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
