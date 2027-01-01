-- WatchX – What's new (once after an update; /wx new)
-- After an update, once, a moment after logging in: what's new in each version since the one you last saw – a line
-- for each, with a Show button where there's something to see. Not on a first start (the setup guide shows then).
-- Every new feature gets a line here, and a tick in the setup guide.

local _, ns = ...
local K = ns.Kit
local CloseX, FlatButton, IC_PATH, TH, Window = K.CloseX, K.Button, K.IC_PATH, K.TH, K.Window
local db = function() return ns.db end

local NEWS = {   -- newest first
    { v = "2.52.45", items = {
        { "One bag: empty slots in By kind", "By kind now shows your empty slots, last under Other, so you can drop a thing from your character window into the bag. "
            .. "A bag that takes only its own things, like a skinning bag or a quiver, has a line of its own, Profession, with what's in it and its empty slots in purple.",
          "Interface\\Icons\\INV_Misc_Bag_08" },
        { "One bag: Gear and tools", "Gear and prof is now called Gear and tools.",
          "Interface\\Icons\\INV_Misc_Note_01" },
    } },
    { v = "2.52.44", items = {
        { "One bag: say what a thing is", "Alt + right-click a thing in the bag (Cmd on a Mac) to show it under Gear and tools, Consumables, Reagents, Quest, Junk or Other. Your choice is kept. "
            .. "Gear and tools now holds what's in one of your equipment sets and what you put there yourself, like a mining pick. Other weapons and armour are under Other, still with their item level.",
          "Interface\\Icons\\INV_Misc_Bag_08" },
        { "One bag: BoE, BoP, and what's new", "Weapons and armour show BoE in green while they can still be sold or sent, SB in blue once they're bound to you, and BoP in grey. "
            .. "A yellow ! marks what you got since you last shut the bag.",
          "Interface\\Icons\\INV_Misc_Note_01" },
        { "Fixes", "On the world map, the unexplored parts from The whole map no longer cover what other addons put on the map, and a flight master's pin no longer takes the click from another addon's pin on the same town.",
          "Interface\\Icons\\INV_Misc_Map_01" },
    } },
    { v = "2.52.43", items = {
        { "One bag", "All your bags in one WatchX window, with the reagent bag and the key ring under their own line. Each slot has a frame in the colour of its kind, and gear shows its item level. "
            .. "By kind or By bag, a search, the game's sort, - and + for its size, and drag the corner for its width. Tick One bag in Settings to use it. It stays off while another bag addon is loaded.",
          "Interface\\Icons\\INV_Misc_Bag_08", function() ns.OpenSettings() end },
        { "Bank and your other characters", "Bank & alts in the bag window shows what's in your bank and on your other characters, and an item's tooltip says who else has it and how many. "
            .. "Point at your money for the gold of every character. At a mailbox, a button opens a letter to your other character; right-click picks which one. "
            .. "A character counts once it has logged in with One bag on, and a bank once it has been opened.",
          "Interface\\Icons\\INV_Misc_Coin_02" },
        { "Fixes", "A long list of small fixes and speed-ups from a review of the whole addon: less work in fights, in battlegrounds and each time your bags change.",
          "Interface\\Icons\\INV_Misc_Wrench_01" },
    } },
    { v = "2.52.42", items = {
        { "WatchX at the auction house", "The auction house has a WatchX tab. Sell lists what's in your bags with its price, Buy finds things as you type, and both show how the price has moved. Click Scan prices first: it reads the whole auction house in under a minute. "
            .. "The usual price gets better with each day you scan. Switch it off in Settings: Prices in tooltips.",
          "Interface\\Icons\\INV_Misc_Coin_01" },
        { "Deals and your snipe list", "Deals in the WatchX tab shows what's for sale for less than it usually brings, or than a vendor pays. Set your own limits, and sort by two columns at once with Shift-click. Put an item on your snipe list with the most you'd pay, and switch on Watch to be told when it's there.",
          "Interface\\Icons\\INV_Misc_Spyglass_03" },
        { "Is it a good price?", "Item tooltips say where a thing sells best. In the auction house's own lists they say GOOD PRICE, OK PRICE or EXPENSIVE, with the normal price and the lowest and highest of the last 24 hours. Weapons and armor can't be judged that way yet.",
          "Interface\\Icons\\INV_Misc_Note_01" },
        { "What to vendor", "A button at the top of a vendor's window lists what's better sold there. Only the junk is ticked to begin with. It sells 12 at most in one go, so Buyback holds them all. Switch it off in Gear & trinkets.",
          "Interface\\Icons\\INV_Misc_Bag_10", function() ns.OpenWindow("gear") end },
        { "Never sell this", "Right-click an item in Sell or in the vendor list, like your mining pick or fishing pole. It's no longer offered for sale, and a vendor asks before you sell it. A vendor now asks about quest items too.",
          "Interface\\Icons\\INV_Fishingpole_02" },
        { "Elixirs, oils, food and potions", "Type /wx buy to see what your class can use at your level and what to buy next, with a star on what matters most. The ones you carry can have an icon on the XP boosts, and a click uses it.",
          "Interface\\Icons\\INV_Potion_32", function() if ns.Consumables then ns.Consumables.Command("") end end },
        { "What killed you", "When you die, a link in chat opens a window with the last hits and all the damage you took, by spell. /wx death gives you the link again.",
          "Interface\\Icons\\Ability_Rogue_FeignDeath" },
        { "Fixes", "A Battle.net friend and the characters they play are now one chat. In battlegrounds, the Grounding Totem alert has a sound as the totem's buff lands on an enemy. The PvP planner bar goes away at rank 14 when nothing is left of your goals." },
    } },
    { v = "2.52.41", items = {
        { "Swap gear in the character window", "Point at a slot in your character window to see what you carry in your bags for it, and click one to wear it. It needs Gear & trinkets on, and has its own switch there: In the character window.",
          "Interface\\Icons\\INV_Pants_04", function() ns.OpenWindow("gear") end },
        { "Fixes", "In Alterac Valley the enemy grid now sits under the Enemies title bar, not on top of the list. In battlegrounds, the whispers you send now show in the chat window. Answers still come only in the game's chat there." },
    } },
    { v = "2.52.40", items = {
        { "Time left in the queue", "While you're in a battleground queue, a box on screen says about how long is left. It's worked out from how long your own queues took, and those of guildmates with this version, so it gets better with each one. The game's average fills in until then. "
            .. "Drag the box where you want it, right-click puts it back, and shift-click tells your party. When the queue pops, the invite timer says how long it took and what was expected. Switch it off in Settings > Battlegrounds.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01", function() if ns.QueueTest then ns.QueueTest() end end },
        { "Tell your party the time left", "Let WatchX tell your party about how long it will take as you queue, when there's about 20, 15, 10, 5 and 1 minutes left in the queue, and how long it took when it pops. Each has its own switch in Settings > Battlegrounds, off until you switch it on.",
          "Interface\\Icons\\INV_Letter_15", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Grounding Totem alert", "A pulsing icon and GROUNDING mid-screen, with a sound, while an enemy shaman's Grounding Totem is up. It goes when the totem does if nameplates on enemy totems are on, which you can switch in Settings > Nameplates. Move it with Unlock bars.",
          "Interface\\Icons\\Spell_Nature_GroundingTotem", function() if ns.Grounding then ns.Grounding.Test() end end },
        { "WATCHX in front of the lines", "The lines WatchX sends for you, like the battleground call-outs, the win timer, the queue time to your party and bounties to your guild, now start with WATCHX so others see where they come from." },
        { "Nameplates: a new starting layout", "New installs get a tidier nameplate: the class icon on the left, their buffs over your debuffs, and their potions, cooldowns and buffs in rows on the right. Yours stays as it is. To get it, click All back to normal in Settings > Nameplates.",
          "Interface\\Icons\\INV_Misc_Eye_01", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "The chat remembers more", "The chat window now keeps up to 500 people (it was 100) with 500 lines each, and 1000 lines of guild and group chat (it was 300). Click Show older lines at the top of a chat to see them all. The names line up under each other, and a long line goes on under its words.",
          "Interface\\AddOns\\WatchX\\Media\\Icons\\chat", function() if ns.Whispers then ns.Whispers.Open() end end },
        { "Performance graph", "Does the game stutter? Switch this on in Settings > WatchX or with /wx perf on, play a while, then type /wx perf. You see the frame rate, WatchX's time and all addons' time over the last 10 minutes up to 7 days, with stutters in red. "
            .. "Point at a bar for when it was, where you were and what WatchX did then. Copy report gives you text to send on. It's off until you switch it on, and nothing runs while it's off.",
          "Interface\\Icons\\INV_Misc_PocketWatch_02", function() if ns.Perf then ns.Perf.Command() end end },
        { "Legacy guide: what's left", "The Legacy guide now names every dungeon and raid boss you're missing for each challenge, right under the easiest ones.",
          "Interface\\Icons\\INV_Misc_Book_08", function() ns.OpenWindow("legacy") end },
        { "Fixes", "The shield's strip over the health bar is now full when the shield is new and gets shorter as it takes hits. Before, it was measured against your health, so a new shield looked nearly empty. In battlegrounds, Blessing of Protection and Blessing of Freedom now get a big icon by the enemy's nameplate, with the edge and glow you picked. And you choose which buffs are critical: click BIG by them in Settings > Nameplates and they show bigger and first. The icons on enemy nameplates are now made a few at a time, so many enemies coming into view cost less at once." },
    } },
    { v = "2.52.39", items = {
        { "Legacy guide", "All 65 Legacy Challenges on one page: which you have, what's left, and the easiest to get next in two lists: on the character you're on, from its level, professions and PvP rank, and on any of your characters, like the dungeons you're missing or another class. It also says how far you are from the next reward. Open it with /wx legacy or in Settings > Legacy guide.",
          "Interface\\Icons\\INV_Misc_Book_08", function() ns.OpenWindow("legacy") end },
        { "Chat window, tidied up", "Easier to read: a solid background, one font all through, every name starting on the same line and no stripes or lines between the chats. Favourite, Good, player card and copy are under one More button. The background goes no further than 92%, and the text is WatchX's own font unless you've picked one in Settings > Chat.",
          "Interface\\Icons\\INV_Letter_15", function() ns.OpenWindow("whispers") end },
        { "Chat window: see who wrote to you", "The list is sorted under headings: New, Favourites, Recent and History. History holds chats with nothing said for a week, and stays folded until you click it. The gold dot and the star are gone from the list. Guild chat shows only the guild you're in on this character.",
          "Interface\\Icons\\INV_Letter_15", function() ns.OpenWindow("whispers") end },
        { "Shield: curved blocks", "A new shape for the shield bar: blocks on a curve that empty from the top as you take hits, with the amount under them and a thin line for the time left. Pick it in Settings > Shield > Shape.",
          "Interface\\Icons\\Spell_Holy_PowerWordShield", function() ns.OpenWindow("shield") end },
        { "Farm bar", "One line on screen while you farm: what you've looted with the items' vendor price, how much that is an hour, how many of your 5 dungeons this hour you've used with a clock to the next one, and the time. It comes by itself in dungeons and stays 15 minutes after. Anywhere else, type /wx farm to start and stop it. Switch it off in Settings > Journal.",
          "Interface\\Icons\\INV_Misc_Coin_01", function() ns.OpenWindow("journal") end },
        { "Attacks waiting for your swing", "When Heroic Strike, Cleave, Maul or Raptor Strike waits for your next swing, the swing timer takes its name and a colour of its own until it goes off or you take it back. It works for swings in the cast bar too. Pick the colours or switch it off in Settings > Swing & wand timer.",
          "Interface\\Icons\\Ability_Rogue_Ambush", function() ns.OpenWindow("swing") end },
        { "Spell ranks and your second spec", "Changing talent spec no longer makes WatchX ask about the lower ranks on that spec's bars. It asks when you learn a new rank, and once after you log in.",
          "Interface\\Icons\\INV_Misc_Book_09", function() ns.OpenWindow("ranks") end },
    } },
    { v = "2.52.38", items = {
        { "Heals on their way", "The health bar in Health & power shows the heals being cast on you, yours and others', in turquoise after your health. What's more than you're missing lies over the end of the bar, so you see a heal coming at full health too. Switch it off in Settings > Health & power.",
          "Interface\\Icons\\Spell_Holy_FlashHeal", function() ns.OpenWindow("resources") end },
        { "Shields over the health bar", "If your shields show on the health bar, they now have a thin strip of their own right over it, so you can tell them from a heal. The strip is only there while you have a shield, and nothing moves when it comes or goes. To have them in the bar as before, turn off On a strip over the health bar in Settings > Shield.",
          "Interface\\Icons\\Spell_Holy_PowerWordShield", function() if ns.OpenShieldSettings then ns.OpenShieldSettings() end end },
        { "Seals", "For paladins: the seal you have on as an icon of its own, with its name and the seconds left, in a fight too. With no seal on in a fight you see a grey icon that says No seal. Move it with Unlock bars. In Settings > Seals you can show it only in a fight, or switch off the seconds, the name or the warning.",
          "Interface\\Icons\\Ability_ThunderBolt", function() ns.OpenWindow(select(2, UnitClass("player")) == "PALADIN" and "seals" or "main") end },
        { "Fixes", "Herbs and ores near you no longer marks what you can't use, like herbs without Herbalism, a node your skill is too low for or a locked chest. "
            .. "The whole map: the parts you haven't explored can be set darker again after you've picked Like the rest." },
    } },
    { v = "2.52.37", items = {
        { "The whole map", "The world map shows the parts of each zone you haven't explored yet too, drawn from the game's own map data. They're a little darker, so you can still see where you haven't been, or pick Like the rest in Settings > WatchX.",
          "Interface\\Icons\\INV_Misc_Map_01", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Flight masters on the map", "Your side's flight masters, and the ones both sides use, on the world map. Open a flight master's map once on each continent and WatchX learns which you have: the ones you haven't found yet turn grey. Hover one for its name.",
          "Interface\\Icons\\Ability_Mount_Wyvern_01" },
        { "Arrows over quest mobs", "The arrow from Herbs and ores near you, in gold, over each mob your quests need, so you see them from afar. It goes when the mob dies or your quest has enough, and isn't on the one you're fighting.",
          "Interface\\Icons\\INV_Misc_Note_01" },
        { "Swings in the cast bar", "Like Wand shots: turn on Swings in Settings > Cast bar and your melee swings fill the cast bar in their own colour, in place of the swing timer's bar. A spell you cast goes first.",
          "Interface\\Icons\\INV_Sword_04", function() if ns.SetCastSwing then ns.SetCastSwing(true) end; ns.OpenWindow("castbar") end },
        { "Sent to your phone", "Every kind of phone alert now has its own switch in one place, under Settings > Alerts & scan: a rare up or dead, a player or drop you watch, any enemy or friendly player, attacked while idle, the AFK logout, your queue. Phone alerts is in the main list of Settings > WatchX too.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01", function() ns.OpenWindow("alerts") end },
    } },
    { v = "2.52.36", items = {
        { "Their buffs on top", "Every buff on enemy players in a row over their debuffs, the longest first, up to 16. Past 6 the next row goes on top, or pick 4 to 10 in a row. The ones a dispel or purge takes glow gold, in battlegrounds too. Drag the row where you want it in Settings > Nameplates and scroll on it to resize. Right-click it to show only those that can be dispelled, only on your target, or no glow. While it shows every buff, the game's own two buff icons left of the bar go. This takes over from Magic buffs on your target: if you had that on, you now see every buff on every enemy.",
          "Interface\\Icons\\Spell_Holy_DispelMagic", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Fixes", "In some dungeons, like Ruins of Lordaeron, the quest panel showed every quest in your log, because the game marks them all as on its map there. It now shows only that dungeon's quests." },
    } },
    { v = "2.52.35", items = {
        { "Herbs and ores near you", "An arrow drops onto the herb, ore, chest or quest thing nearest you, within 15 yards, and a soft light on it flares each time the arrow lands. It's red when your Herbalism or Mining is too low to gather it, and otherwise in the game's colour for a skill-up: orange, yellow, green or grey. Quest things and chests are gold. It gets quicker and brighter once you're close enough to use it. It isn't drawn in a fight, and it steps aside if you use Lueur. Switch it off in Settings > WatchX: Herbs and ores near you.",
          "Interface\\Icons\\Trade_Herbalism", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Your own buffs, missing", "In Settings > Buff warnings, Your own list: a buff you can cast yourself, like Fortitude or Inner Fire, gets a Rebuff icon when it's missing. It pulses until you have it, and a click casts it. With the icon off you get a line in chat instead.",
          "Interface\\Icons\\Spell_Holy_WordFortitude", function() if ns.OpenBuffSettings then ns.OpenBuffSettings() end end },
        { "Fixes", "A buff that ran out or was used up in a fight, like Inner Fire's last charge, now shows as missing a few seconds after the fight, where it could wait for its full time. "
            .. "A Rebuff line with a colon in it, like Power Word: Fortitude, is found. /wx rebuff why no longer breaks on a buff with no end. "
            .. "The quest panel stays above the Trinkets, Racials, Gear sets and Rebuff bars, and loose items no longer push the quests in. An item you get when you take a quest stays with that quest." },
    } },
    { v = "2.52.34", items = {
        { "Quests on screen", "The quests you track in a small panel, with each quest's level, XP and what's left to do. When a quest gives you an item to use, it's a button right beside the quest, so you just click it, in a fight too. The All button shows every quest in your log, and a right-click opens a menu to follow a quest, open it, link it or stop tracking it. Click a quest's name and an arrow on screen points the way to it, with the yards to go. The quest you follow sits at the top of the panel with a gold arrow before its name, however far you scroll, and a click on it again stops following it. Once you die and release, the arrow points back to your corpse, and to the quest again once you're back to life. In a dungeon it shows only that dungeon's quests, or hides if you'd rather, and it hides in battlegrounds, arenas and raids. It never runs off your screen or over your action bars: a line at the bottom says how many more quests there are, and a click or the mouse wheel shows them. You can set how many quests show at once, and its top shows how full your quest log is, like 18/25. Ctrl-click opens its page in the quest log. Drag the top to move the panel, and the cog there opens its settings. The lock beside the cog keeps the panel and its arrow where they are. Tick Quests on screen in Settings > XP boosts, where you also set how solid it is.",
          "Interface\\Icons\\INV_Misc_Book_08", function() if ns.OpenLevelSettings then ns.OpenLevelSettings() end end },
        { "Auto accept and turn in", "Quests taken and handed in for you as you talk to the NPC. Pick a mode in Settings > XP boosts: Accept, Turn in, or both. Hold Shift when you want to do it yourself. When a quest has several rewards, you pick, or it takes the one worth the most gold if you choose that. A quest that asks for gold is never handed in for you.",
          "Interface\\GossipFrame\\ActiveQuestIcon", function() if ns.OpenLevelSettings then ns.OpenLevelSettings() end end },
        { "Shield time on the health bar", "A thin line along the top of your health bar shows how long your shield lasts. It shrinks as the shield runs out and turns red in its last 5 seconds. Switch it off in Settings > Shield: Time left on the health bar.",
          "Interface\\Icons\\Spell_Holy_PowerWordShield", function() if ns.OpenShieldSettings then ns.OpenShieldSettings() end end },
        { "Fixes", "An empty slot on the gear bar or in Trinkets you wear now looks like an empty action button, with no picture in it. "
            .. "Stop your cast in Settings > Gear & trinkets now counts for racials too. A racial pressed while you cast stops the cast and goes off at once, the same as a trinket. "
            .. "The setup guide has a Quests page for the new quest panel, its arrow and auto accept, and the shield's time on the health bar." },
    } },
    { v = "2.52.33", items = {
        { "Potion alert", "When an enemy drinks Free Action you see it big mid-screen with who drank it, and hear a sound of its own. In battlegrounds, where the game hides potions from addons, you get the sound, and the game draws their short magic buffs on the nameplate. "
            .. "It can't tell spells apart there, so another short buff may show, and some classes get only the sound. Tick the potions that matter to you in Settings > Nameplates. /wx fap tests it.",
          "Interface\\Icons\\INV_Potion_04", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Magic buffs on your target", "See every magic buff on the enemy player you target, like Arcane Intellect or an armor, in a small row of their own with the time left. Handy if you can dispel or purge. It's off until you switch it on in Settings > Nameplates.",
          "Interface\\Icons\\Spell_Holy_MagicalSentry", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "An Assist FC button in Warsong Gulch", "Beside Tactic, Assist FC calls your team to your own flag carrier, pings them and targets who they have targeted. A right-click only takes the target, with no chat.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Share WatchX", "A Share button at the top of the settings tells your guild, group or those near you about WatchX, with a link.",
          "Interface\\Icons\\INV_Letter_15", function() if ns.OpenWindow then ns.OpenWindow() end end },
        { "Fixes", "Killing blows show again, in battlegrounds too, from the scoreboard. The planner's bar says how many wins are left to this week's rank instead of Rank Points. "
            .. "The Liminal Passage window lines up, and long names no longer run into the text beside them. The buffs the game draws on nameplates in battlegrounds had no size, so they didn't show." },
    } },
    { v = "2.52.32", items = {
        { "An FC button in Warsong Gulch", "Beside Midfield an FC button tells your team FOCUS FC, sets your focus on their flag carrier and pings them, so they show on the map too.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Fixes", "The PvP planner's bar said All set while you still had Rank Points left to this week's rank. It now says how many, such as 25 RP to R12, and the cap is worked out from the game's own figure for your next rank. "
            .. "In the chat window and the quick reply the name shows on every line again, also when the same one writes several in a row. "
            .. "/wx cpu now lists which parts took longer than 4 ms, and how often." },
    } },
    { v = "2.52.31", items = {
        { "Your queue pops on your phone", "When your battleground queue pops, your phone gets an alert through ntfy or Discord with how long you have left to enter. Run the bridge's Install again to get it. Switch it off in Settings > Alerts & scan.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.OpenWindow then ns.OpenWindow("alerts") end end },
        { "A Tactic button in Warsong Gulch", "Under the call-outs a Tactic button tells your team the plan: rush and control the middle, kill healers first, watch for pings where the flag carrier is. Write your own words in Settings > Battlegrounds.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "The enemy team under the Enemies bar", "In battlegrounds the Enemies list keeps only its title bar, with the planner, the journal and your other buttons, and the enemy team list hangs right under it, as wide and with the same background. No more two lists of the same players.",
          "Interface\\Icons\\Ability_Stealth", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "Range: only the yards", "Pick Yards only in Settings > Range to show just the yards in the range's colour, with no block behind them.",
          "Interface\\Icons\\Ability_Hunter_SniperShot", function() if ns.OpenWindow then ns.OpenWindow("range") end end },
        { "Fixes", "The target frame is now the game's own line round the health bar, in your colour, so it fits the bar's round ends. The arrows sit closer, and the level box is hidden on players at 60 (Settings > Target mark). "
            .. "The chat list on the left is easier to read, and more Twitch emotes show as pictures. "
            .. "With the whole game dark, the raid panel's gold edge, tabs and marker buttons turn dark too. /wx dark frame writes down a window's pictures if something still stays gold. "
            .. "Logging in and /reload are much lighter: the settings are built the first time you open them, and the dark look does less after the loading screen. /wx cpu now opens its report in a box to copy. "
            .. "A healer's tooltip in the enemy team list could say Healer (nil). "
            .. "On a Mac the bridge's Install could fail with Input/output error when the bridge was already running." },
    } },
    { v = "2.52.30", items = {
        { "Fixes", "Chat is easier to read. Your own lines are now greyer than theirs, so you see at once who said what. A long line's next rows are indented, so you see where it ends, and lines have a little more space between them. A New line shows where the lines you hadn't read begin. It goes when you write back or leave the talk. The quick reply's line no longer turns fully the whisper's colour as it opens. /wx cards now also says how many enemy buffs and debuffs the game hid from WatchX, so we can see what the enemy cooldowns still miss." },
    } },
    { v = "2.52.29", items = {
        { "Your target, easy to see", "When you tab to an enemy, its nameplate is now marked so you see at once which one it is. Pick any of these in Settings > Target mark: a frame round its health bar, arrows at its sides, a glow, a mark over its name, the other nameplates faded, or your target's nameplate bigger. Pick the colour and size, how far out the arrows sit and more. The frame and the arrows are on at first.",
          "Interface\\Icons\\Ability_Hunter_SniperShot", function() if ns.OpenWindow then ns.OpenWindow("target") end end },
        { "Fixes", "With the whole game dark, the raid panel at the left edge, the raid frames and the Ready Check window stayed gold. Now they take the dark look too, while the ready check marks and role icons keep their colours." },
    } },
    { v = "2.52.28", items = {
        { "Fixes", "While a battleground is on, the game hides who heals from addons, so the enemy list only showed its healers once the game had ended. Now WatchX passes each healing class's talent spec to the game unread, and the game itself draws the green + for Holy, Discipline and Restoration. /wx bg check says if the game hides it. "
            .. "The PvP planner's line for this week's cap now also says about how many wins the RP left is. "
            .. "In a battleground, big defensives like Divine Shield and Ice Block could stay off a nameplate that came up in a fight or moved to another enemy until the fight ended. Now they show at once. "
            .. "In a battleground a buff cast from the spellbook now counts for its rebuff icon too, and /wx rebuff why lists your last casts there and what WatchX made of each. "
            .. "On the battleground scoreboard the class colours now come at once as it opens, not a moment later, and your own row has a gold band. If Esc doesn't close the scoreboard, /wx bg check says what took it. "
            .. "In Chat it's now easy to see who wrote last. Their last line is bright and yours is grey, and a gold dot shows who is waiting for your answer." },
    } },
    { v = "2.52.27", items = {
        { "Alterac Valley towers and bosses", "In Alterac Valley a small bar shows its towers and bunkers. Each is white while it's held. Under attack it turns the attacker's colour with the time till it burns, and grey once it has burnt. Under them is the health of Vanndar, Drek'Thar and their captains, from your target, the nameplates and your team's targets. A boss nobody has seen for a while is dimmed. /wx bg shows an example.",
          "Interface\\Icons\\Achievement_BG_winAV", function() if ns.BGTest then ns.BGTest() end end },
        { "Enemy team list in Alterac Valley", "Tick Enemy team list in Alterac Valley in Settings > Battlegrounds to have the whole list there too, all 40 of them, with the grid. It's off at first, so only the grid shows there.",
          "Interface\\Icons\\Ability_Stealth", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Fixes", "The resurrection timer now shows in every battleground from the start, with a grey ? until the time is known. Before, it could stay away until you died, as in Arathi Basin. /wx bg check says if the game tells how long the battleground has run. "
            .. "In a battleground, another mage's Arcane Brilliance now counts as your Arcane Intellect, and so does your own cast on a friend in your group. WatchX also remembers how long each buff lasts after you log out, so a 2 hour buff given there no longer counts as 30 minutes." },
    } },
    { v = "2.52.26", items = {
        { "Enemy grid in Alterac Valley", "In Alterac Valley, or any battleground of 40 a side, the enemy team is now a small grid in place of the list. Each enemy is a square in class colour, grouped by class, right under the PvP planner bar. A square is bright when they're near you, faded when they're not and red when they're dead. Point at a square to see who it is. Warsong Gulch, Arathi Basin and Darkspear Islands keep the list.",
          "Interface\\Icons\\Ability_Stealth", function() if ns.BGE and ns.BGE.GridTest then ns.BGE.GridTest() end end },
        { "Fixes", "In a battleground the game can hide which spell you cast, so Arcane Intellect cast from your bars kept its rebuff icon. Now WatchX goes by the button or /cast you used, and by the game's word that a buff came on you, from anyone." },
    } },
    { v = "2.52.25", items = {
        { "Fixes", "With the whole game dark, the marks and Honor icons in a vendor's prices were greyed too. Now they keep their colours. "
            .. "The flag carrier's name now starts after the game's flag, not on top of it. The enemy carrier's name could be missing when the game kept their side hidden. Now WatchX works it out from your own carrier or the scoreboard, and a /reload in the game keeps who carries the flags. "
            .. "The enemies' resurrection wave shows a grey ? until WatchX has seen theirs. Their graveyard keeps its own time, so your wave said nothing about theirs. "
            .. "In a battleground, a rebuff icon you click now goes once the buff is cast, even when the game hides which spell it was. A buff cast with an enemy targeted counts as on you, and a /reload there no longer forgets the buffs you have. "
            .. "Enemy healers in a battleground were only known once the game ended, as the game hides healing on the scoreboard till then. Now WatchX also goes by the talent spec or the role the scoreboard shows, where the game gives them. /wx bg check says what it gives." },
    } },
    { v = "2.52.24", items = {
        { "Who was in it, in the journal", "The journal now keeps who was with you. Point at a dungeon run to see your group, with anyone who joined later. Point at a battleground to see your team and the players you were up against, by the scoreboard.",
          "Interface\\Icons\\INV_Misc_Book_11", function() if ns.Journal and ns.Journal.Show then ns.Journal.Show("bgs") end end },
        { "Wins or losses to the next rank", "The PvP planner now says how many wins, or how many losses, the next rank takes, by what a win and a loss gave you of late.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.Plan and ns.Plan.Toggle then ns.Plan.Toggle() end end },
        { "Fixes", "Trades now show in the journal. The game says a trade is done only after its window shuts, and the journal had let go of it by then. Battlegrounds in the journal had the city you queued in for their name. Now they have their own, and older ones get theirs from the marks they gave. The journal is wider, so gold and Honor no longer get cut short. In the settings the list on the left has a line between its groups, and long names no longer run into their dot." },
    } },
    { v = "2.52.23", items = {
        { "Warnings in battlegrounds", "With the Enemies list hidden in battlegrounds, WatchX stopped watching enemies there at all, so KOS and WANTED cards, stealth warnings and your killing blows never came. Now only the list hides. The warnings and the big KILLING BLOW come as in the world, with no card or sound for each new enemy and no chat line for each of your team's kills. A killing blow on someone you never saw on a nameplate counts too.",
          "Interface\\Icons\\Ability_Stealth", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "Buffs on them in battlegrounds", "The game hides enemy players' buffs from addons for the whole battleground, so a Divine Shield or Ice Block never showed on their nameplate. Now the game draws them itself, in the same spot with their time left. It shows what it counts as big defensives, ones a friend gave, like Blessing of Protection, and other buffs it calls important. A nameplate that first comes in a fight gets them after it. Type /wx plates check in a battleground to see which of your buffs it counts.",
          "Interface\\Icons\\Spell_Holy_DivineIntervention", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "A sound when they get a big buff", "In battlegrounds a sound now plays when an enemy near you gets one of the buffs you follow, like Divine Shield, Ice Block or Blessing of Protection. The game plays it itself, as it hides their buffs from addons there, so it comes in a fight too. Switch it off in Settings > Nameplates.",
          "Interface\\Icons\\Spell_Holy_DivineIntervention", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Ranks in the enemy team", "Each player in the enemy team list now has their PvP rank badge next to their class icon. It comes from the scoreboard, which the game never hides. Your mouse on a row shows the rank's name.",
          "Interface\\PvPRankBadges\\PvPRank07", function() if ns.BGE and ns.BGE.Test then ns.BGE.Test() end end },
        { "Call-outs in the enemy team look", "The battleground call-outs now have the enemy team list's look, flat rows with white words. In Warsong Gulch each base's spots are in its colour, and the Pick up, Cap now and EFC low row is gone.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.BGTest then ns.BGTest() end end },
        { "Rebuff icons in battlegrounds", "The game hides your buffs from addons for the whole battleground. After a death the rebuff icons asked for buffs you had cast again. Now they go by what you cast there, so a buff you put on yourself quiets its icon. One cast on a friend doesn't count. A buff from someone else, like another mage's Arcane Intellect, is drawn by the game itself over its icon, grey with its time left.",
          "Interface\\Icons\\Spell_Holy_MagicalSentry" },
        { "Fixes", "Class procs no longer give an error in battlegrounds. The game sometimes locks the name or time left that it writes on a proc icon, and WatchX now leaves those alone and dresses the rest of the icon as before. A proc button the game locks once it's made is now given up quietly and made anew after the fight. The players from a battleground are no longer left in your Enemies list when you come out. Waiting for the scoreboard in the enemy team list now has a line of its own under the title, not over the team's name. In Warsong Gulch the flag carriers' names and health now also come by the game's flags when they sit under the minimap.",
          "Interface\\Icons\\INV_Misc_Gear_01" },
    } },
    { v = "2.52.22", items = {
        { "Hide the objective tracker", "A new switch hides the game's All Objectives list on the right of your screen, which the game keeps opening. It stays hidden when the game brings it back, and shows again in Edit Mode so you can still place it. In a fight it only goes see-through, and it's hidden properly after. Turn it on in Settings > XP boosts.",
          "Interface\\Icons\\INV_Misc_Book_08", function() if ns.OpenWindow then ns.OpenWindow("level") end end },
        { "Healers in battlegrounds", "The game hides damage and healing on the scoreboard until a battleground ends, so the green + on healers came too late. Now WatchX also knows a healer by the buffs only healers give, like Riptide, Earth Shield, Inspiration or Tree of Life, and the game shows those even in a fight. The + comes on their nameplate and in the Enemies list as soon as one is seen. Healers from earlier games are remembered for 30 days.",
          "Interface\\Icons\\Spell_Nature_HealingTouch" },
        { "Enemy team under the planner bar", "The enemy team list in battlegrounds now has the Enemies list's look, with the same title, rows in class colour and names in white. Their health is the coloured part of each row. Where the Enemies list is hidden in battlegrounds, the enemy team can hang under the PvP planner bar instead, as wide as the bar and moving with it. Turn it on in Settings > Battlegrounds.",
          "Interface\\Icons\\Achievement_BG_winWSG", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Fixes in battlegrounds", "In a battleground the game hides your buffs from addons for the whole game, not only in a fight. Class procs, the shield bar, dispels, rebuff icons and buff warnings took that as the buff being gone, so procs could go missing. Now they keep what they know, as in a fight. The game hides whispers there too, so WatchX counts them and tells you how many came when you leave.",
          "Interface\\Icons\\INV_BannerPVP_02" },
    } },
    { v = "2.52.21", items = {
        { "Fixes", "Center on a gear bar now puts your trinkets and racials in the middle together when they hang on each other, not only the bar you clicked. Clicked on the racials, the trinkets move with them.",
          "Interface\\Icons\\INV_Misc_Gear_01" },
    } },
    { v = "2.52.20", items = {
        { "Darkspear Islands call-outs", "The new battleground has call-outs of its own. There's a row for each of its four bases, Shipwreck Cove, Abandoned Tower, Camp and Ruins, with 1, 2-3, BIG and SAFE. A row for the flag in the middle has Pick up, Help FC and Kill EFC. Each base shows its icon from the game's map when the map has one, and your mouse on it shows its full name. Turn it off in Settings > Battlegrounds.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.BGTest then ns.BGTest() end end },
        { "One bar for the call-outs", "The call-outs for Arathi Basin, Warsong Gulch and Darkspear Islands share one bar on your screen now. Each battleground shows its own buttons in it, in the same place, so there's only one to move in Unlock bars. It starts where your Arathi Basin call-outs were.",
          "Interface\\Icons\\INV_BannerPVP_01", function() if ns.BGTest then ns.BGTest() end end },
        { "Pings with the call-outs", "A click on a call-out now sends one of the game's pings with its line. An INC puts a warning ping on you, so your team sees the base on their screen and minimap. A call about the enemy flag carrier pings them, and Help FC pings yours. SAFE and Pick up send no ping. Turn it off in Settings > Battlegrounds.",
          "Interface\\Icons\\Ability_Hunter_SniperShot", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Fixes", "Class procs shown with the game's proc art no longer go missing in long battlegrounds like Alterac Valley. The game sometimes locks their pictures, and then WatchX makes new ones. If it keeps happening, WatchX gets a fresh button from the game after the fight. The number by the Enemies list's title is now only how many players there are, with no +4 for the ones that don't fit.",
          "Interface\\Icons\\INV_Misc_Gear_01" },
    } },
    { v = "2.52.19", items = {
        { "Lighter in fights", "WatchX does much less work in fights and battlegrounds now. The shield, range and low health bars, the procs, the gear bars, the enemy list and the nameplates only redo what changed. The parts you have switched off no longer listen to the game's busy news at all. Type /wx mem to see what each part costs.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01" },
        { "Fixes", "Gear bars switched off in a fight are put away when it ends. The food or drink you take right after a fight is named right, as the bags the game hides in a fight no longer look like everything in them was used. The game's Who setting is put back after a portal search. Locking your bars in the middle of a size drag ends the drag there.",
          "Interface\\Icons\\INV_Misc_Gear_01" },
    } },
    { v = "2.52.18", items = {
        { "The honor bar in battlegrounds", "The game's own honor bar over your action bars is hidden in battlegrounds now. Forever has no honor levels, so it only ever showed Honor 0 / 5500 there. Your action bars don't make room for it either. It's back as soon as you leave, and in Edit Mode. Turn it back on in Settings > Battlegrounds.",
          "Interface\\Icons\\INV_BannerPVP_01", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Arathi Basin call-outs: icons", "Each base in the Arathi Basin call-outs now shows its icon from the game's map instead of its name, the horse, the mine, the anvil, the logs and the farm. It turns blue or red as the map does when a base is taken or held, and your mouse on it shows its name and who holds it.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.BGTest then ns.BGTest() end end },
        { "Quick reply", "The reply key now pops up a small box over the game instead of the whole chat window. It shows who wrote, their last lines and a line ready to write in. Enter sends and the box goes away, and Esc closes it. New lines from them show in it as they come, and Open chat takes you to the whole window. Drag it where you like it, or turn off Reply in a popup in Settings > Chat to get the window back.",
          "Interface\\Icons\\INV_Letter_15", function() if ns.OpenWindow then ns.OpenWindow("whispers") end end },
        { "Planner bar: with the Enemies list", "On top of the Enemies list, the PvP planner bar now fades with the list, in a dungeon or raid and when no enemy has been near a while. Where the list hides in a dungeon or raid, the bar hides too.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.OpenWindow then ns.OpenWindow("planner") end end },
        { "Racials on buttons", "Your race's spells, like Stoneform, Will of the Forsaken or War Stomp, can get buttons of their own, the same as your trinkets. Click one to use it, in a fight too, and its cooldown shows on it. Turn on Racials in Settings > Gear & trinkets, and move or size them in Unlock bars. Drag them next to your trinkets there and they line up with your trinkets, the same space apart, and move along with them. Put together like that, they go to the middle of the screen as one.",
          "Interface\\Icons\\Spell_Shadow_RaiseDead", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Auto accept", "A new page, Settings > Auto accept. WatchX can take group invites from your friends and guild, and invite a friend or guildmate who whispers inv or a word of your own. It can take a summon at once, or as soon as a fight is over, and a resurrection as soon as the game lets you. Turn off a res in a fight or in a battleground if you'd rather click those yourself. An invite that could drop a queue is left to you. Each part is off until you turn it on.",
          "Interface\\Icons\\INV_Misc_GroupNeedMore", function() if ns.OpenWindow then ns.OpenWindow("auto") end end },
        { "+Combat / -Combat: just once", "With WatchX's +Combat / -Combat on, the game's own +Combat and -Combat go off, so you don't see both. Turn ours off and the game's comes back. Switched mid-session, the game's follows after a /reload.",
          "Interface\\Icons\\Ability_DualWield", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Invite timer: with the invite", "The invite timer sits right under the game's invite now, as wide as it, and goes with it. Hide the invite and the timer hides too. It comes back when you open the invite again, and it no longer moves or shows in Unlock bars.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.QueueTest then ns.QueueTest() end end },
        { "Flag carriers: just the names", "In Warsong Gulch WatchX only adds the carrier's name in class colour and their health right after the game's own flags at the top. There's no box or flag of its own, and nothing to move in Unlock bars. If the names aren't there, type /wx bg check to see why.",
          "Interface\\Icons\\INV_BannerPVP_01" },
        { "The enemies' resurrection wave", "The resurrection timer has a small red number in its corner for the enemies' wave. The game only tells your own, so WatchX learns theirs. When your team sees an enemy die and then alive again, their wave came in between. It's grey until two sightings agree, and the enemy team's list uses it for when they're back. Before WatchX has seen any, it's there in grey with your own wave, as both teams' waves often come at once.",
          "Interface\\Icons\\Spell_Holy_Resurrection", function() if ns.RezTest then ns.RezTest() end end },
    } },
    { v = "2.52.17", items = {
        { "Battlegrounds: the enemy team", "A list of everyone on the other team, as long as their team is. Each row has the class icon, a bar in the class colour with their health and a thin mana bar under it, the green + on healers, the flag on its carrier and DEAD. A red number says how many of your team have them targeted, and your own target has a gold edge. Click a name to target them, in a fight too. Health shows while anyone in your team can see them, and a row dims when no one has for a while.",
          "Interface\\Icons\\INV_BannerPVP_01", function() if ns.BGTest then ns.BGTest() end end },
        { "Class colours on the scoreboard", "Each name on the game's battleground scoreboard is in its class colour now, so you see at a glance what they are.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Flag carriers by the game's flags", "In Warsong Gulch each carrier's name sits right after the game's own flag at the top of the screen, in class colour with their health, like Nearly (66.0%). Click a name to target them. Once you move them they stay where you put them. Right-click them while unlocked to put them back by the flags.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.BGTest then ns.BGTest() end end },
        { "Check the pop with your guild", "The game gives no number for a battleground game. Groups that pop into the same game get their invite in the same second, so when your queue pops, WatchX tells guildmates who run it and shows under the invite who popped with you. Green means the same pop, orange means another game. /wx queue check says all the game tells about your queue.",
          "Interface\\Icons\\INV_Misc_GroupNeedMore", function() if ns.QueueTest then ns.QueueTest() end end },
        { "Unlock bars: one group at a time", "Where many bars lie on top of each other, pick a group under Show on the Lock bar, like Battlegrounds. Its bars stay bright and the rest fade out and let the mouse through. Lock shows them all again.",
          "Interface\\Icons\\INV_Misc_Key_03", function() if ns.StartMove then ns.StartMove() end end },
    } },
    { v = "2.52.16", items = {
        { "Nameplates in battlegrounds", "The game hides enemies' class in a battleground, so their nameplates got no class icon there. Now the class comes from the scoreboard, like the Enemies list's. Healers get the green + from it too, once their healing is clearly more than their damage. If one still has none, target them and type /wx plates check to see what the game hides.",
          "Interface\\Icons\\INV_BannerPVP_01", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
    } },
    { v = "2.52.15", items = {
        { "Invite timer", "When your battleground queue pops, a small bar right under the invite counts down how long you have left to enter. It turns gold at 30 seconds and red at 10. If you hide the invite, the bar stays on screen at a place of its own that Unlock bars moves. Try it with /wx queue, or turn it off in Settings > Battlegrounds.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.QueueTest then ns.QueueTest() end end },
        { "Unlock bars: move the Lock bar", "The bar with Lock that shows at the top of the screen while the bars are unlocked can be dragged out of the way now. It stays where you put it.",
          "Interface\\Icons\\INV_Misc_Key_03", function() if ns.StartMove then ns.StartMove() end end },
    } },
    { v = "2.52.14", items = {
        { "Opacity: the background only", "The opacity in Settings > Battlegrounds and Settings > Enemies list is now the background's. Text, buttons and icons stay solid, and at 0% only they show.",
          "Interface\\Icons\\INV_Misc_Spyglass_03", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "Enemies list: quieter when no one's near", "When no enemy has been near you for 30 seconds, the whole list fades to 80%. It's back to full the moment one shows up. Set how far it fades in Settings > Enemies list.",
          "Interface\\Icons\\INV_Misc_Spyglass_03", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "Win timer: the whole line shows", "The win timer grows to fit its line, so who wins and when is never cut short.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01", function() if ns.BGTest then ns.BGTest() end end },
        { "Win timer: tell your team", "Shift-click the win timer to tell your team in battleground chat who wins and when, like Horde wins in about 4:10, 2000 to 1650. At 10 and 5 minutes left it lights up and says so in your chat, ready for that click. Pick the times in Settings > Battlegrounds. The game doesn't let addons send it on their own, and in a fight the click sends the line from just before it.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
    } },
    { v = "2.52.13", items = {
        { "Arathi Basin: 1, 2-3, BIG and SAFE", "The call-outs for each base now say how many are coming. 1, 2-3 and BIG go from yellow to orange to red, and SAFE is green, so your team sees at a glance how bad it is.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.BGTest then ns.BGTest() end end },
        { "Win timer in Arathi Basin", "A small bar shows who wins and when, worked out from the pace each side gets points at right now, and the score it ends at. It changes as bases change hands. Move it with Unlock bars, or turn it off in Settings > Battlegrounds.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01", function() if ns.BGTest then ns.BGTest() end end },
        { "Battlegrounds: opacity", "Settings > Battlegrounds has an opacity for the battleground bars and the resurrection timer, from 20% to 100%.",
          "Interface\\Icons\\Spell_Holy_Resurrection", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Resurrection timer: there all the time", "In a battleground the resurrection timer is now a small icon that counts down to the spirit healer's next wave all the time, not only when you're dead. The waves come every 30 seconds for everyone, so you also see when the enemies you killed come back. Once you've died in the game the time is exact. Before that it's worked out from how long the battleground has run, and its number is grey.",
          "Interface\\Icons\\Spell_Holy_Resurrection", function() if ns.RezTest then ns.RezTest() end end },
        { "Enemies list: opacity", "Settings > Enemies list has an opacity for the list, from 20% to 100%. In a dungeon or raid it still fades further, as before.",
          "Interface\\Icons\\INV_Misc_Spyglass_03", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
    } },
    { v = "2.52.12", items = {
        { "Battlegrounds: call-outs for your team", "In Arathi Basin a row for each base with Inc, 5+, Safe and Help. In Warsong Gulch where the enemy flag carrier is on either side, with Pick up, Cap now and EFC low. One click sends the line to battleground chat. They show only in their battleground, and /wx bg shows them anywhere for 30 seconds. Battlegrounds has its own page in the settings now.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.BGTest then ns.BGTest() end end },
        { "Warsong Gulch: who carries the flags", "A small bar shows who carries each flag, in their class colour. Click a name to target them, in a fight too. A dropped flag shows the seconds until it's back, and so do both flags after a capture.",
          "Interface\\Icons\\INV_BannerPVP_01", function() if ns.OpenWindow then ns.OpenWindow("bg") end end },
        { "Resurrection timer in battlegrounds", "Dead in a battleground, a small bar counts down the seconds until the spirit healer brings you back. It runs down to each wave, every 30 seconds, and is gone once you're alive. Move it with Unlock bars, test it with /wx rez, or turn it off in Settings > Battlegrounds.",
          "Interface\\Icons\\Spell_Holy_Resurrection", function() if ns.RezTest then ns.RezTest() end end },
        { "Journal: every battleground you play", "The journal has a Battlegrounds tab now. Each game shows whether you won, lost or left, how long it took, the Honor, Rank Points and marks it gave, and your honorable kills, killing blows and deaths. Up top are your games, the Honor and Rank Points in all and a game on average, and the last 24 hours. Point at a game to see your rank after it. Open it with /wx games.",
          "Interface\\Icons\\INV_Misc_Book_11", function() if ns.Journal then ns.Journal.Show("bgs") end end },
    } },
    { v = "2.52.11", items = {
        { "Enemies list: the class as its icon", "Each row now shows the player's class as its icon, not its name. The row's colour says the class too, and the name gets more room. The class icon and level sit in front of the name, so every name starts at the same place whatever the level. The time since you saw them sits at the right end. Every column is fixed and the same in every row, so nothing moves.",
          "Interface\\Icons\\INV_Misc_Spyglass_03", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "Enemies list: icons, not words", "KOS, WANTED, avoid, stealth and a player who has you targeted are now small icons, so the name keeps its room in a narrow list. A skull is KOS, a coin a bounty, a hood stealth and a red target one who has you targeted. Hover a row to read it in words.",
          "Interface\\Icons\\Ability_Stealth", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "Enemies list: what the icons mean", "Settings > Enemies list now has each icon from the rows on its own line, with what it means.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
    } },
    { v = "2.52.10", items = {
        { "Enemies list: buttons in colour, and as many as you want", "Each button in the list's title now has its own colour, so you can tell them apart at a glance. Settings stays grey. In Settings > Enemies list you can also choose how many buttons you want, from none to four. The ones you hide are kept for when you want them back.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "PvP planner bar on the Enemies list", "A new switch in Settings > PvP planner puts the planner bar on top of the Enemies list. It's as wide as the list, lines up with its edges and moves with it. Drag it away to take it off again.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.OpenWindow then ns.OpenWindow("planner") end end },
        { "Quest log: untrack all", "A new button in the quest log's search box, beside the ? and the collapse and expand buttons, takes every quest off your tracker at once. Right-click it to turn the game's automatic quest tracking off or on. You can switch the button off in Settings > XP boosts.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.OpenWindow then ns.OpenWindow("level") end end },
        { "Gear & trinkets: every stat in the tooltip", "The short tooltip on the gear and trinket buttons now shows every stat on the item, such as Stamina, Intellect and Spirit, before what it does. Before, some items showed only their Equip line.",
          "Interface\\Icons\\INV_Jewelry_Talisman_07", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Fixes", "In a battleground, where the game can hide a player's class, the Enemies list now finds it on the scoreboard, so the rows get their class colour again. Help text on the settings pages, in the setup guide and in How it works fits in its box again. A line that wraps now starts under its own words, not under the dot. Proc pictures show in battlegrounds and arenas again. The game hides how long your buffs last there, so the pictures show whole, without the count down, and they no longer stop with an error. The Friends list button by Friends to whisper now lists your Battle.net friends who are in WoW too, and it fills in when the game sends your friends a moment late. The range box on top of the target frame keeps its place and width when the game hides where the target's bars are, instead of spreading over the whole frame. In the Enemies list, level and class now line up down the list, with the time since you saw each one in a column of its own. In the PvP planner you can click next week's cap too, for when the planner is a week behind the game.",
          "Interface\\Icons\\INV_Misc_Wrench_01", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
    } },
    { v = "2.52.9", items = {
        { "Your layout on another screen", "Play with the same settings on a laptop, or with another UI scale, and every frame stays by its own part of the screen. One you put in a corner or by an edge stays there, and one in the middle stays in the middle. Before, everything was kept by the middle, so frames near an edge moved in or off the screen. The game windows WatchX moves, the alert and the rebuff icons do the same.",
          "Interface\\Icons\\INV_Misc_Spyglass_03", function() if ns.StartMove then ns.StartMove() end end },
        { "Fixes", "Rebuff icons count a group buff as the one on your list, so Arcane Brilliance from another mage no longer has Arcane Intellect asked for. The same goes for Prayer of Fortitude, Gift of the Wild and the greater blessings.",
          "Interface\\Icons\\INV_Misc_Wrench_01", function() if ns.OpenRebuffSettings then ns.OpenRebuffSettings() end end },
    } },
    { v = "2.52.8", items = {
        { "Gear & trinkets: swaps can wait till you get off your mount", "A new switch in Settings > Gear & trinkets, under On a mount, makes armour and trinkets you pick while you ride wait till you get off, so the carrot or your riding gear stays on for the whole ride. Weapons still change at once. In a fight, armour and trinkets already wait till it's over, as the game wants.",
          "Interface\\Icons\\INV_Jewelry_Talisman_07", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Buffs from others", "When someone gives you a big buff, like Blessing of Protection, Freedom or Sacrifice, Innervate, Power Infusion, Fear Ward or a Soulstone, its icon pops up mid-screen with their name under it, and you hear a sound. It sits where Cooldown ready does. Buffs you put on yourself don't count. Switch it off in Settings > WatchX under Your class.",
          "Interface\\Icons\\Spell_Nature_Lightning", function() if ns.BigBuffs then ns.BigBuffs.Show("Innervate", 136048, "a friend") end end },
        { "Quest log: collapse all and expand all", "Two new buttons in the quest log's search box collapse or expand every zone at once. They sit at its right end with the ?, which is now grey and turns gold when a quest is ready to hand in. What you type stops left of them. In a fight they wait till it's over, as the game wants.",
          "Interface\\GossipFrame\\ActiveQuestIcon", function() if ToggleQuestLog then pcall(ToggleQuestLog) end end },
        { "Fixes", "The chat's reply key no longer writes its own letter in the line, like a U each time you press Shift+U. The chat still opens as you press the key.",
          "Interface\\Icons\\INV_Misc_Wrench_01", function() if ns.OpenWindow then ns.OpenWindow("whispers") end end },
    } },
    { v = "2.52.7", items = {
        { "PvP planner: the weekly Field of Honor", "The planner now knows which steps of Field of Honor, the weekly PvP quest in Gadgetzan, you've done. A Weekly quest box shows the next one and what it asks, like Win 10 duels or 3 Arathi Basin battles, what it gives and how many are open if you missed a week. Once they're all done it says so, and when the next one opens. The planner is also wider and tidier, with Honor and marks in columns that line up and a line between each row of what you still need.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.TogglePlanner then ns.TogglePlanner() end end },
    } },
    { v = "2.52.6", items = {
        { "A new look", "WatchX has a new, cleaner look. Its windows are black and grey with round corners and the Inter font, and switches take the place of the old ON and OFF buttons. On every settings page the switch, list or button sits on the right of its row, with what it does under the name. The Enemies window and list, the chat, the planner, the journal, the portal button and the setup guide all match, and the buttons on the Enemies list are grey icons that light up under the mouse. Your look picks the colours: gold or silver on black (Dark is gold on black too, with the game darker if you like), or blue on a blue-grey with the new Slate look, and WatchX's logo and chat icon follow it.",
          "Interface\\Icons\\Spell_Holy_MindVision", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "A new install starts with everything off", "On a new install every part of WatchX starts off, and the setup guide shows you each one so you switch on only what you want. Skip setup leaves them all off, and you can turn any of them on later in the settings. If you already use WatchX, your settings stay as they are.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.ShowWizard then ns.ShowWizard() end end },
        { "Lighter in big fights", "WatchX does much less work in a battleground now. Nameplates are only redrawn when something on them changes, and an enemy seen many times a second is looked up just once. The gear buttons repaint once however often your bag cooldowns change, and the ranged mob marks rest in battlegrounds.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Easier settings", "The PvP pages now come right after the general ones, and Guild and Chat share one group. Every part with a page of its own has a Settings » button by its switch, and you set up your phone on Alerts & scan next to its alerts. Long hints wrap instead of being cut off, and What's new scrolls when there's a lot in it. Every hint and every line WatchX writes in the chat was checked against what it really does and written more plainly.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Fixes", "Dying no longer shows your buffs as dispelled, a quick second Liminal Passage search no longer breaks the game's Who window, and a ready quest you click in a fight is tracked right away. The enemy cooldowns bar keeps its second row on screen, its test no longer switches the bar on, and the swing timer's test works after a real swing. Start over keeps your bounties and the portal seller's ledger, the guild's message of the day shows once, and the target button puts its skull back on the same rare or enemy. The /wx commands list is no longer garbled, adding a weapon buff you already have no longer says it was added, /wx restock now tells you when Restock is off, and /wx windows no longer gives two answers that disagree.",
          "Interface\\Icons\\INV_Misc_Wrench_01", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "The silver look beside a classic game", "If another addon gives the whole game the old classic look, WatchX's windows, bars and menus switch to the silver look by themselves to match. Without it you get Forever's gold again, and a look you picked yourself in Settings > WatchX: Look always stays. /wx mem now also lists the addons that took the most time per frame lately, so you can see where lag comes from.",
          "Interface\\Icons\\INV_Misc_Gem_Pearl_04", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Clear view", "Settings > WatchX: Clear view turns off the game's extras, like weather, fog, the full-screen glow, sun shafts, the grey screen when you die and camera shake. It works in the open world, raids and battlegrounds, for a clearer view in a fight. Switch it off and each one goes back to how you had it.",
          "Interface\\Icons\\Spell_Nature_Cyclone", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Chat: snappier, the tabs up top", "The chat window now opens at once, because it's built a moment after you log in. The chat key and reply key work as you press them, not when you let go, and a chat with nothing new isn't redrawn every time your guild or friends list changes. The Chats, Friends and Guild tabs now sit on the title row, so one more name fits in the list.",
          "Interface\\Icons\\INV_Letter_15", function() if ns.OpenWindow then ns.OpenWindow("whispers") end end },
        { "Quest log: the gold ? on top again", "The gold ? for quests ready to hand in used to sit under the quest log's search bar. It's now on the search box itself and always drawn on top.",
          "Interface\\GossipFrame\\ActiveQuestIcon", function() if ToggleQuestLog then pcall(ToggleQuestLog) end end },
        { "Chat: [60:First Last] on every line", "Each line in the chat window now shows the level and full name, like [60:Kari Heal], with the name in its class colour and the level coloured the way the game does it. Your own lines show your name and level in gold instead of \"You\". You can switch back to first names in Settings > Chat.",
          "Interface\\Icons\\INV_Letter_15", function() if ns.OpenWindow then ns.OpenWindow("whispers") end end },
        { "Gear & trinkets: the stats in the tooltip", "Point at a trinket or gear slot and the short tooltip now shows the item's stats, like armour, damage and speed, +9 Stamina or resistances. They're in the game's colours, above what the item does and its cooldown.",
          "Interface\\Icons\\INV_Jewelry_Talisman_07", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Side by side with other addons", "WatchX and an addon that restyles the whole game (its own bars, windows and quest log) now share the work instead of one always giving way. With Move the game's windows on, that addon keeps only the few windows it places itself, and your bags stay where you put them unless it places them too. Links shift-clicked in its windows go into WatchX's chat line, the out of range red fits square action icons, and combo points find the cast bar on every kind of nameplate.",
          "Interface\\Icons\\INV_Misc_EngGizmos_01", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
    } },
    { v = "2.52.5", items = {
        { "Right-click a lockbox or a scroll: after a letter too", "Once you had opened Send Mail at a mailbox, right-clicking a locked box (a rogue's Pick Lock – Sturdy and Heavy Junkboxes too) or a scroll you can't read did nothing till you reloaded: WatchX still thought you were writing a letter, the mailbox long shut. It looks at whether the mailbox is open now.",
          "Interface\\Icons\\INV_Misc_Bag_10_Red", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
    } },
    { v = "2.52.4", items = {
        { "Combo points: drag them by the cast bar", "Settings > Nameplates: the drawn nameplate has your combo points on it now (a rogue's, a druid's), and the game's cast bar there is named. Drag them where you want them – they snap right under the cast bar, or right under the health bar. Right under the bar they still move down under the cast while the target casts; put them under the cast bar (or up over the bar) and they stay put – no jump. Right-click them: above the name, back to normal.",
          "Interface\\Icons\\Ability_Rogue_SliceDice", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Chat: your party and raid stand out", "Your party's or raid's chat on the left has a picture of its own now, as your guild's has its tabard – a party's, and a raid's (or the dungeon finder's group). Both have a stripe in their colour down the left and the row tinted in it – your guild green, a party blue, a raid orange – so they never blend in with the whispers under them.",
          "Interface\\Icons\\INV_Misc_GroupNeedMore", function() if ns.Whispers then ns.Whispers.Open() end end },
    } },
    { v = "2.52.3", items = {
        { "Chat: you see when you're writing", "Press Enter in the chat and the line you write in lights up in the talk's colour – a whisper's pink, your guild's green, Battle.net's blue, your party's or raid's – its edge bright and thick, your words in that colour, \"Writing – Enter sends\" while it's empty. Enter again: sent, the line quiet, and W A S D walk you again.",
          "Interface\\Icons\\INV_Letter_15", function() if ns.Whispers then ns.Whispers.Open() end end },
        { "Chat: opens on who wrote to you last – and a reply key", "Open the chat and it's on who wrote to you last – a whisper you haven't read first, or one that came while it was shut (nothing new: where you left it). A reply key too: press it and the chat opens on who wrote last, the line ready to write in – Enter sends. Set it in Settings > Chat: Reply key (click, press the key), or the game's Key Bindings > AddOns > WatchX.",
          "Interface\\Icons\\INV_Letter_15", function() if ns.OpenWindow then ns.OpenWindow("whispers") end end },
    } },
    { v = "2.52.2", items = {
        { "Chat: whispers, your guild and your friends in one window", "Like a messenger, three tabs on the left, a search over them (in your guild a name, class, zone, rank or level). Chats: your guild's chat fast on top – and your party's or raid's under it, always there – faded when you aren't in a group (a raid warning in red; Enter writes to your party, raid or instance group) – then your favourites (a star – right-click a name, or Favourite up top; right-click also has Invite and Add friend), then who you've whispered with – the newest first, how many new by the name, KOS, Good or Avoid, Guild for one in yours, the last line under it. Friends: yours and your Battle.net friends, online first, offline ones faded – a Battle.net friend in WoW has the class picture of the character they're on (its class up top in your talk), Battle.net's mark on it, and Invite (up top, or right-click them) asks them into your group; elsewhere Battle.net's logo. Guild: who's online in your guild – their level, where and rank. A round picture by each name (their class's) with a dot: green in WoW, blue on Battle.net, yellow away, red busy. On the right the talk, each line with its time, the days apart with their dates (Today · Thu 11 Dec, Yesterday · Wed 10 Dec …); write in the line at the bottom – it never takes your keys by itself (W A S D walk you, the window open): Enter, and you write in it; Enter again sends it and gives the keys back; one Esc shuts the window – a whisper, to your guild, or to a Battle.net friend. What the game's chat held from before you logged in comes in too. Links work as in the game's chat: point at an item for its tooltip, shift-click it into your line, click a name to write to them; a web address is blue – click it to copy it. Click a line's time to copy it – the line turns gold in the talk, a small box with it marked, \"Copied\" when you press Ctrl+C; or Copy up top for the whole talk – mark what you want of it with the mouse. Twitch's words – KEKW, Kappa, Pog, monkaS … – show as the emoji nearest them. Drag its corner to make it any size (kept), the square by the X makes it big and back; how see-through, and the talk's font and size: Settings > Chat. Scrolled up in a talk, you stay where you are as lines come – New lines takes you down. The right mouse button goes through the window – hold it to turn as you walk, as on the world (the names on the left keep their right-click menu). The icon on screen is WatchX's eye with a speech bubble: point at it for who's written and what – and how many new in your guild's, party's or raid's chat – and the note for a new one pops out of it – small, as wide as its words, a look at the whisper (the rest in the window). A key for it: Settings > Chat: Key (click, press the key), or the game's Key Bindings > AddOns > WatchX. Emoji: :) :D <3 (y) :fire: … show as pictures, or pick one by the line (others read the words). An icon on screen opens it, a red number on it for new whispers; a small note for a new one – shift-drag the icon anywhere, or move both with Unlock bars. Kept a month (or a week, 3 months, always – Settings > Chat), 200 lines with each one; they stay in the game's chat too. /wx w · /wx w Name: write to someone.",
          "Interface\\Icons\\INV_Letter_15", function() if ns.Whispers then ns.Whispers.Open() end end },
        { "Quest log: only the ones ready to hand in", "A gold ? in the quest log's search box: click it and the log shows only the quests ready to hand in, under the zones they're in – each with who to take it to (\"Return to …\") and its XP. Click one: its page, and it's tracked, so the map shows where to go; shift-click: its link. The search box narrows it too. Click the ? again: all your quests. Settings > XP boosts.",
          "Interface\\GossipFrame\\ActiveQuestIcon", function() if ToggleQuestLog then pcall(ToggleQuestLog) end end },
        { "Journal: gold an hour in a dungeon", "Point at a run in Journal > Dungeons: the gold looted, and how much an hour; then in all – the gold and what the items fetch at a vendor – and that an hour, for farming. In one now: the NOW IN tile says its gold an hour as you go.",
          "Interface\\Icons\\INV_Misc_Book_11", function() if ns.Journal and ns.Journal.Show then ns.Journal.Show("runs") end end },
        { "The game's stun icon: past the level again", "The game's stun icon on a nameplate could sit over the level by the bar's end: a click on it in Settings > Nameplates before 2.52.1 had moved it a unit, and from then it was placed by WatchX, by the bar's end. Moved a unit or two like that, it's where the game puts it again – past the level – its glow and colour kept. Moved for real (further, or made bigger): still yours.",
          "Interface\\Icons\\Spell_Frost_FrostNova", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Procs: no error in a fight", "The proc icons could give \"error (procs): Attempt to access forbidden object\" in a fight, many times a second: the game can hand back a buff's data locked away (seen with a trinket's buff, Mark of the Chosen), and WatchX read it. Now a locked one counts as hidden – and the game's own buttons, locked, are left alone too. And an error like it – the game's own words, no file or line – now says where in WatchX it came from (\"at UI.lua:…\"), so a screenshot tells it at once.",
          "Interface\\Icons\\Spell_Frost_FrostBolt02", nil },
        { "Good to play with: a list of your own", "The other way round from Avoid: players you'd gladly group with again – a great healer, a tank who knows the way. Right-click a player (their frame, the target, a name in chat): Good – a note right away, why. They're in the Enemies window's Good tab (beside Avoid) with Invite and Whisper on their card, \"Good to play with\" on their tooltip, and a green [Good] before their chat lines – spot them asking for a group. One list or the other: Good takes them off Avoid. Settings > Avoid & Good · /wx good Name: note.",
          "Interface\\Icons\\Spell_Holy_PrayerOfHealing02", function() if ns.ShowHistory then ns.ShowHistory("good") end end },
        { "Right-click on a name: no error", "Right-clicking a player's name – in chat, on a frame – could give an error from WatchX's part of the game's menu (\"attempt to compare … a secret string value\"): the game hides some names in a fight, and WatchX compared one before seeing it was hidden. Now it looks first: a hidden name gets nothing from WatchX, no error.",
          "Interface\\Icons\\INV_Misc_Note_01", nil },
        { "Journal: dungeons in the last 24 hours", "The journal's Dungeons shows how many runs in the last 24 hours on all your characters – the gold looted in them and the XP – beside this hour's of 5. And the line in the chat as you go in says it too: \"dungeon 2 of 5 this hour · 7 in 24 hours\".",
          "Interface\\Icons\\INV_Misc_Book_11", function() if ns.Journal then ns.Journal.Show("runs") end end },
        { "Ranged mobs' mark: put it where you want", "The mark on a mob that fights from afar – an amber sight (shoots) or a violet spark (casts) – is a group of its own in Settings > Nameplates now: drag it where it fits on your nameplates, the wheel for its size, right-click: back to normal (before its name) or switch it off. \"Test on your target\" shows it too.",
          "Interface\\Icons\\Ability_Hunter_SniperShot", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Enemies list: faded when they're gone", "An enemy who's out of sight a while – no longer near you – has a faded row in the Enemies list: their class's colour still, the whole row see-through, so the ones near stand out. Near: as before.",
          "Interface\\Icons\\INV_BannerPVP_02", nil },
        { "Journal: a cleaner look", "The journal (/wx journal) is laid out anew: the numbers that matter in tiles up top – this hour's dungeons and the next one free, gold in, out and net, your trades. Gold in and out side by side, each kind with its icon, its share and a bar of it; the latest and your runs in tidy tables.",
          "Interface\\Icons\\INV_Misc_Book_11", function() if ns.Journal then ns.Journal.Show("gold") end end },
    } },
    { v = "2.52.1", items = {
        { "The game's stun icon: its glow round it, not over it", "A glow you picked round the game's stun icon (Settings > Nameplates, right-click it) was drawn over the icon and washed it out – a Polymorph's sheep hard to see. Now it's behind: the glow round its edge, the icon clean.",
          "Interface\\Icons\\Spell_Nature_Polymorph", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Nameplates: a click isn't a move", "In Settings > Nameplates a click on a group – or the game's stun icon – that shook a little moved it a unit, and the stun icon was then yours to place: put by the bar's end, over a level shown there. A move is a drag now (4 px or more). Moved by a click before? Right-click it: Back to normal.",
          "Interface\\Icons\\INV_Misc_Head_Human_01", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Liminal Passage: a search shows at the left", "Searching a town in Where to: what it finds is at the left of the list, and the list only as wide as that – not off in its land's column far to the side.",
          "Interface\\Icons\\INV_Scroll_05", function() if ns.Liminal then ns.Liminal.Open() end end },
    } },
    { v = "2.52.0", items = {
        { "Journal: your dungeon runs", "Each dungeon or raid run in a list: when, how long, the gold you looted, what the items fetch at a vendor, your XP – point at one for its items, its deaths, XP an hour. Back in the same one (a corpse run, out to a vendor) it goes on; reset – the mobs in it say so – or an hour later, it's a new run. Up top: how many this hour of the 5 the game lets you into, on all your characters, and when the next one's free; a line in the chat as you go in (\"Deadmines – dungeon 2 of 5 this hour\") and what the run brought as you leave. /wx journal, or a button in the Enemies list's title.",
          "Interface\\Icons\\INV_Misc_Book_11", function() if ns.Journal then ns.Journal.Show("runs") end end },
        { "Journal: every copper in and out", "Each change of your gold, and what it was – looted, sold to or bought from vendors, repairs, trades, the mail, the auction house, quests, flights, training, the guild bank … – today, yesterday, the last 7 or 30 days: in, out and the net; the latest list; your gold on all your characters. Each trade too: who, the gold and the items each way. /wx gold · /wx trades. Settings > Journal to switch each part off.",
          "Interface\\Icons\\INV_Misc_Coin_02", function() if ns.Journal then ns.Journal.Show("gold") end end },
    } },
    { v = "2.51.5", items = {
        { "Fix: an error as a nameplate shows", "At times the game won't let addons measure a nameplate's frames, and WatchX asked where the game's stun icon was: an error (\"Can't measure restricted regions\"). It doesn't ask then any more – your stun icon stays where you put it, as big, with its glow.",
          "Interface\\Icons\\Ability_CheapShot", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
    } },
    { v = "2.51.4", items = {
        { "Nameplates: put the icons where you want", "Settings > Nameplates draws a nameplate with WatchX's icons on it – the class icon, the potions they drink, the cooldowns they've used and the buffs on them. Drag each group where you want it: put beside another, it sits right beside it, level with it. The wheel over it makes it bigger or smaller, right-click: a glow round it, its colour, which way it grows, or back to normal. The game's own parts are drawn grey round it, so you see what you'd cover. \"Test on your target\" shows them on a real nameplate. A warrior's stance and a druid's form now show on their class icon itself – a small round icon on its top right quarter, so you see the class and the stance at once.",
          "Interface\\Icons\\INV_Misc_Head_Human_01", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Nameplates: a glow round the icons you want", "Right-click a group in Settings > Nameplates – the class icon, the potions, the cooldowns or the buffs on them: nothing round its icons, an edge, an edge and a glow, or an edge and a pulsing glow. In their normal colours, or gold, red, green, blue or white. The glow is the game's own: when it pulses, the moving gold round a button that lights up; still, the quiet gold round a button the game points you to. The class icon gets a soft round one. (The glow WatchX used till now isn't in this game, so it never showed – on the buffs, an important potion, and also the halo round the low health warning, the cooldown pulse and the procs' icons: those glow now too.) A potion you've marked important still pulses gold.",
          "Interface\\Icons\\INV_Misc_Head_Human_01", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "/wx mem: whose a stutter is", "The game hitching? Type /wx mem just after: how many stutters the game had, whether WatchX took long in any picture, and so whose it is – WatchX's, another addon's or the game's own (the world loading, the graphics card, the server). /wx mem reset counts from then.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01" },
        { "Settings open where you left them", "The settings open on the page you were on, scrolled as far down as you were – after a reload too – so you don't have to find it again. /wx, the gear in the Enemies list's title, the minimap button and /wx settings all do. A link to a page (in What's new, a search) still opens that page. Off (Settings > Minimap & the game): the first page, at the top.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenSettingsLast then ns.OpenSettingsLast() end end },
        { "Guessed stealth: not for one far off", "With \"Guess stealth too\" on, a rogue's nameplate gone right after a hidden cast is a guessed stealth – but not any more when he's more than 30 yards off: there his nameplate goes as he walks out of its reach, and the card was wrong (\"back in sight – not in stealth after all\"). A stealth the game names (its cast or its buff) still gives the card wherever he is.",
          "Interface\\Icons\\Ability_Stealth" },
        { "The game's stun icon: move it, glow it or hide it", "The game's own icon of a stun, root or silence on them – right of their health bar, its seconds in red – is now in Settings > Nameplates with WatchX's icons: drag it where you want it, the wheel makes it bigger or smaller, right-click: an edge or a (pulsing) glow round it, or hide it. It's the game's own, so it knows in a fight too. Until you move it, it stays where the game puts it.",
          "Interface\\Icons\\Ability_CheapShot", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Buffs on them, on their nameplates", "A buff you follow on an enemy player – Blessing of Freedom, Blessing of Protection, Ice Block, Evasion, Barkskin … – shows big on their nameplate, with a glow and the seconds it has left, whoever gave it. In a fight too: the game still tells WatchX of their buffs then. Gone at once when it's dispelled. The game itself shows two of their buffs at most, small. Pick which in Settings > Nameplates.",
          "Interface\\Icons\\Spell_Holy_SealOfValor", function() if ns.OpenWindow then ns.OpenWindow("plates") end end },
        { "Trinkets stop your cast", "A trinket pressed while you cast – its button or its key – stops the cast and is used at once, as a /stopcasting macro would: the game won't use one mid-cast otherwise. A gear piece's Use: on the gear bar too (a Goblin Rocket Helmet). Off in Settings > Gear & trinkets (Stop your cast): the game's plain use again.",
          "Interface\\Icons\\INV_Jewelry_TrinketPVP_01", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Well Fed: a stat food's isn't XP", "A food that makes you Well Fed with stats (Clamlette Surprise: 12 Stamina and Spirit) no longer passes for your XP food: WatchX said \"Well Fed – +5% XP from kills\" as you ate it. A \"Well Fed\" only counts as the XP one when it is, or its words say so; one learned wrongly before is forgotten.",
          "Interface\\Icons\\INV_Misc_Food_64", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Range: red when you can't reach", "Your action buttons: one whose spell can't reach your target – the one you hit or shoot at – has its icon red, not just its key (the game's own answer for each button, as it changes – nothing each frame). And the cast bar: your target running out of the spell's reach while you cast at it – red over the bar and its icon, gone as it comes back in reach (a cast at someone else – a mouseover, your focus – not). Each its own switch: Settings > Range (Red on your action buttons), Settings > Cast bar (Red when out of range).",
          "Interface\\Icons\\Ability_Hunter_SniperShot", function() if ns.OpenRangeSettings then ns.OpenRangeSettings() end end },
        { "Range: one block, its colour says it", "The range box is one block in your reach's colour, the words and the yards big on it: blue MELEE RANGE, green IN RANGE (you can cast or shoot), red DEAD ZONE, grey OUT OF RANGE – nothing more. The second line, whether they can reach you, is gone: a guess more often than not. A hunter: in range only where your shots reach (not Hunter's Mark's 100 yards), and the dead zone – too close to shoot, too far to hit – when your target's that close (it's hitting you, or within your shots' reach while they can't). The old look, in WatchX's frame, is Classic: Settings > Range > Style. And the yards are finer, the same for every class: besides your spells' reach the game is asked whether your target's within reach of a handful of items (none carried, none used – their reach as the game has it), in a fight too for an enemy – \"10–15 yd\" where it said \"5–20\", and a hunter's dead zone sure in a fight. /wx range shows what each says. On the target frame the block is exactly as wide as its bars, its sides right over theirs.",
          "Interface\\Icons\\INV_Misc_Spyglass_03", function() if ns.RangeDemo then ns.RangeDemo() end end },
        { "Trinket ready: its icon mid-screen", "A trinket you wear off its cooldown: its icon mid-screen, as Cooldown ready's, with its name – the moment it's back, in a fight too, with the gear bars off too. Not for the 30 seconds after you put one on, nor one you took off meanwhile. Tick 30 seconds before too (its icon then as well, \"– 30 s\" with its name) and a line in chat (Ready: and its link – only you see it). Settings > Gear & trinkets: Trinket ready.",
          "Interface\\Icons\\INV_Jewelry_Talisman_07", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Gear & trinkets: big numbers, lists with Shift", "Big cooldown numbers: the time left large in the middle of each gear and trinket button – 2m, then the seconds, gold the last 10 – the game's small ones off on them. Lists only with Shift: the trinket menu and the gear bar's lists open only while you hold Shift (press it with the mouse on the button) – passing over the bar opens nothing. And on the settings page the Trinket keys' tip no longer lies over the rows round it each time the mouse passes – the line beside them says how.",
          "Interface\\Icons\\INV_Misc_PocketWatch_01", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "The whole game dark: a list of its own, no work in a fight", "With the Dark look the game's frames are darkened from a list of their own – each picture's place, recorded in the game – gone to directly as you log in or /reload (hidden behind the loading screen), nothing searched. Not again on every loading screen after (an instance, a battleground, a portal), and never in a fight: each grey picture watches itself – when the game puts one back gold or gives it another picture (an elite's dragon), that one alone is dark again at once. No stutter in PvP. The game's name plates go dark too – the edge round the health bar, the level box and the cast bar's edge – each plate once, the first time it's shown; the bar's colour, the target's yellow edge and raid marks keep theirs. On the minimap the sun and the zoom buttons keep their colours, and the north arrow its own on the grey ring. The micro menu's icons have their colours back (they'd gone grey), and a ready check, absorb shields, a pet's autocast, class icons and check marks keep theirs.",
          "Interface\\Icons\\INV_Misc_Bag_08", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Stealth warning: no false ones", "A rogue's or druid's nameplate gone close by no longer counts as a stealth – it was one taking a flight, right by the flight master, every time. Instead WatchX looks for their Stealth, Prowl, Vanish or Shadowmeld itself on their nameplate: as it goes on, or there already as their nameplate comes (one you see in stealth close by) – not a guess. Once in 30 seconds for the same player. And with Guess stealth too: a druid only from Cat Form (a moonkin's nameplate goes and comes as he shifts – he was taken for a Prowl), and one back in sight right after loses STEALTH in the list, and chat says so.",
          "Interface\\Icons\\Ability_Stealth", function() if ns.CardsTest then ns.CardsTest() end end },
        { "Bags where you put them", "The game's own bags can go anywhere on the screen: drag one by its title (or its edge) – they open there from then on. The one bag or the backpack with the others above it, as the game stacks them. Not in Unlock bars (a box the size of every bag open lay over the screen there). Off in Settings > WatchX (Bags where you put them): the game's own place again. /wx bags: on, the bags open – drag one.",
          "Interface\\Icons\\INV_Misc_Bag_10", function() if ns.BagsSlash then ns.BagsSlash() end end },
        { "Riding gear: the carrot comes off", "Off the mount, the trinket you wore goes back on every time: when the game still says you're mounted a moment after you got off, and when the swap back didn't take (it's tried again). Got off by casting with a fight straight after – the game says no to the swap then – it goes back on when the fight is over; put another trinket on yourself meanwhile and that one stays. Got on with the carrot on already? What you last wore there off a mount goes back. And on a flying mount where you can fly, no carrot (or riding gear) at all – it does nothing up there; one still on from the ride before comes off.",
          "Interface\\Icons\\INV_Misc_Food_54", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Procs under your bags, the map's strip on its title", "A proc or trinket icon no longer covers a bag or window you open – it sits under them (above while unlocked, to place it). And with Move the game's windows on, the map's strip to drag it by – and its back arrow – sit on its title bar, beside the close button, not floating above it. And in Unlock bars the trinket bars' panel (size, space, in a row) moves out of the way while you drag one, and sits beside it again where you let go – never on it.",
          "Interface\\Icons\\INV_Misc_Map_01", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "The quest log by zone", "The game's quest log (on the map) says at its top how many quests you have of the most you can – Quests: 18/25, orange with 3 places or fewer left, red when it's full. And each zone in it says what's in it: how many quests, then the XP of those ready to hand in and of all of them – 5 quests · 3.2k/9.6k – green when one there is ready to hand in. And every zone is shut as you log in, a new one too as it comes: open the ones you want. Each on its own in Settings > XP boosts.",
          "Interface\\Icons\\INV_Misc_Book_08", function() if ns.OpenWindow then ns.OpenWindow("level") end end },
        { "Gear sets in your bags", "An item in one of your gear sets (Character > Equipment Manager) has the set's icon on its bag slot – +1 with it when it's in more – and the sets' names in its tooltip. At a vendor a right-click on one asks first: Sell it? It's in your gear set pvp. Sell, and you're told – the vendor's Buyback tab has it back. And with the Dark look the gear set you pick in the Equipment Manager has its colour and a warm light on it. Off in Settings > Gear & trinkets.",
          "Interface\\Icons\\INV_Chest_Chain_15", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Ranged mobs marked", "A small mark of WatchX's own right before a mob's name on its nameplate, on its line, when it fights from afar – an amber sight for one that shoots or throws, a violet spark for one that casts – the ones that won't come to you when you pull. WatchX knows them by their kind (the game's casters), their name (Archer, Mystic, Necromancer …) or once it's seen one shoot, or cast a spell at you from afar – then every one of its kind, on all your characters. Never from a roar, a breath, a bite, a heal or buff at its side, or a cast the game hides (no guess – a beast like a Diemetradon was taken for a shooter; what it learned that way is forgotten once). Off in Settings > Nameplates. /wx ranged forget: what it learned, gone.",
          "Interface\\Icons\\INV_Weapon_Bow_07", function() if ns.OpenNearbySettings then ns.OpenNearbySettings("plates") end end },
        { "Cooldown ready: never left on screen", "The cooldown icon mid-screen goes at its time every time – the game could stop its fade half way (the screen hidden a moment, its settings opened while one showed) and the icon stayed there till a /reload, every cooldown after it waiting behind it.",
          "Interface\\Icons\\Spell_Frost_FrostNova", function() if ns.CdPulseDemo then ns.CdPulseDemo() end end },
        { "Liminal Passage: where they are", "In the Liminal Passage window, the one you asked who's in your group has Map on their row (where Ask was): the world map opens to their zone, a green ring with their name on their spot for a few seconds. Their spot not given (another continent, an instance): their zone. Not in a fight. /wx liminal map does the same.",
          "Interface\\Icons\\INV_Misc_Map_02", function() if ns.Liminal and ns.Liminal.Open then ns.Liminal.Open() end end },
        { "Trinkets you wear: all your others over it", "With All your trinkets off, point at one of the two trinkets you wear: every other trinket you carry opens over the bar as a grid (two in a row, more rows as you have more), each with its cooldown – left-click one: into your left slot, right-click: your right, whichever of the two you came from. It stays open while the mouse is on the bar or on it. Its tooltip sits on the bar's other side now – over it, it hid the list (only your two showed). Its look is yours, in Settings > Gear & trinkets: where (over or under by the bar's place, over, under, left or right of it), how many in a row (1: straight up) and its size – it opens over the bar a moment as you pick.",
          "Interface\\Icons\\INV_Misc_Gem_Variety_02", function() if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Gear bars: each moves in Unlock bars", "With Trinkets you wear off, All your trinkets and Gear sets had no box to drag in Unlock bars – they couldn't be moved. Now each bar you have on moves, whichever others are off. And a trinket's key pushes in its button on the gear bar with Trinkets you wear off too.",
          "Interface\\Icons\\INV_Jewelry_Talisman_07", function() if ns.StartMove then ns.StartMove() end end },
        { "Dark look: a quest's page all one colour", "With the whole game dark, a quest giver's page in bronze, stone or marble showed one bright block at its top left and the rest grey. Now the whole page keeps its colour, as a parchment one does – easy to read.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Raid warnings: no more errors", "WatchX's warnings mid-screen (a rare, a buff run out …) are a line of its own now, in the same place and the same look – not put on the game's raid warning frame. Put there, the next real raid warning could break in the game's own code (\"secret number value … tainted by WatchX\").",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.Notice then ns.Notice("A WatchX warning looks like this", { r = 1, g = 0.82, b = 0 }) end end },
        { "Eating: plain food isn't buff food", "With the eating timer off and the Well Fed timer on, only food that gives Well Fed shows – a plain one (Conjured Sourdough) no longer comes up as buff food. WatchX had learned Well Fed by the game's \"Food\" buff, which plain foods share; now it learns it by the food you ate, and what it had learned the old way is gone.",
          "Interface\\Icons\\Spell_Misc_Food", function() if ns.OpenSettings then ns.OpenSettings() end end },
    } },
    { v = "2.51.3", items = {
        { "The whole game dark: faster, and the bags and micro menu too", "With the Dark look the game's frames are dark the moment a loading screen or /reload is over – the work is done while it's still up, hidden behind it – instead of going dark bit by bit over several seconds. It only greys the game's own pictures (nothing new to load), and once through, nothing runs in the background. The frame round the micro menu's buttons and your bags' buttons (their gold edges) take the grey now too.",
          "Interface\\Icons\\INV_Misc_Bag_08", function() if ns.OpenSettings then ns.OpenSettings() end end },
    } },
    { v = "2.51.2", items = {
        { "Well Fed: only your food's", "A long buff – Might of Stormwind's hour – no longer passes for your XP food's Well Fed: WatchX said you were fed (and showed that buff's time) when you weren't. A buff counts as your food's only when it lasts about as long as one (up to 21 minutes in all), not because it had that little left while you ate. One learned wrongly before is forgotten the next time it's on you.",
          "Interface\\Icons\\Spell_Misc_Food", function() if ns.OpenSettings then ns.OpenSettings() end end },
    } },
    { v = "2.51.1", items = {
        { "Buffs & procs: your weapons and your race too", "Buffs & procs shows more by itself now: your weapon's procs – its Chance on hit: (Felstriker, Empyrean Demolisher's Haste …) and its enchant's (Crusader's Holy Strength) – and your race's own (Blood Fury, Berserking, Stoneform, Will of the Forsaken …) while it's on you, each with its time left, in a fight too. Nothing to add yourself; swap a weapon and its procs follow. Switch them off one by one: Settings > Procs & cooldowns: Your gear's procs, Your race's own.",
          "Interface\\Icons\\Spell_Holy_BlessingOfStrength", function() if ns.OpenProcSettings then ns.OpenProcSettings() end end },
        { "Gear: off the mount, always what you wore", "Carrot on a Stick (or your riding set) on when you mount – and off it, the trinket you wore before back on every time: also when you're up again before the swap back was done, and when a loading screen (a portal, an instance's door) took you off the mount.",
          "Interface\\Icons\\INV_Misc_Food_54", function() ns.OpenWindow("gear") end },
        { "Dark look: what you picked shows", "With the Dark look the game's lights keep their colour: the green on the trade window – your side once you've pressed Trade, theirs once they have – and the light on the set you picked in the Equipment Manager (and anything else picked in a list), so you see at a glance what's chosen.",
          "Interface\\Icons\\INV_Misc_Coin_01", function() if ns.OpenSettings then ns.OpenSettings() end end },
    } },
    { v = "2.51.0", items = {
        { "Buffs & procs: a place of their own", "Your trinkets' procs show by themselves now – Mark of the Chosen lighting up, the buff of a trinket you press – as icons in a place of their own, Buffs & procs, with the time left on each (in a fight too). Buffs you add yourself (Settings > Procs & cooldowns: Your own buffs) go there as well. With the game's proc art your class's procs stay round you, the buffs beside you as icons. Move it in Unlock bars; which way they line up, or send one to another spot: Settings > Procs & cooldowns.",
          "Interface\\Icons\\INV_Jewelry_Talisman_07", function() if ns.OpenProcSettings then ns.OpenProcSettings() end end },
        { "Gear: a key for each trinket you wear", "Use your left or right trinket with a key: Settings > Gear & trinkets: Trinket keys – click Left or Right and, the mouse still on it, press the key or Mouse 4 / 5 (Shift, Ctrl, Alt with it if you like; Esc: never mind; right-click: no key). A key that already does something – W walks – is only taken when you press it twice, and gets its job back when you take it off the trinket. /wx gear keys: what each key does now. Or the game's own Key Bindings > AddOns > WatchX. The key shows on the trinket's button, as on your action bars, and works in a fight – with the Trinkets you wear bar hidden too. Mouse 4 / 5 (the side buttons) are fine: a key presses a hidden button of its own, never one the mouse uses. Press it, or click the trinket, and its button pushes in and lights up a moment, as your action buttons do. A trinket with no Use: (Carrot on a Stick, Mark of the Chosen – what it does, it does by itself) isn't pressed at all, by its key or a click – there's nothing to ask the game for.",
          "Interface\\Icons\\INV_Misc_Key_03", function() ns.OpenWindow("gear") end },
        { "Gear: tooltips where the game has them, lists straight up", "Point at a gear or trinket button and its tooltip shows where the game puts its own tooltips (its corner, or where you moved it) – no longer over the buttons. What you carry for a slot goes straight up from its button, one over the other. Shift-click one there to hide it from the lists – any slot's, not just trinkets; Settings > Gear & trinkets: In the lists, to show it again. A trinket you used and took off keeps its cooldown on it in your bags, and every gear button has the time left written on it (unless the game's own cooldown numbers are on) – you see when it's ready again. On All your trinkets each one keeps its place (by name), worn or not: swap and nothing moves – L and R just move with them.",
          "Interface\\Icons\\INV_Chest_Chain_15", function() ns.OpenWindow("gear") end },
        { "Cast bar: a notch for each tick", "Blizzard, Drain Life, Arcane Missiles, Mind Flay, Hurricane, Rain of Fire …: while you channel one, a notch on the cast bar shows where each tick lands. Hit while you channel and it's cut short: the ticks past its new end go. Settings > Cast bar: Channel ticks – /wx cast shows one.",
          "Interface\\Icons\\Spell_Frost_IceStorm", function() ns.OpenWindow("castbar") end },
        { "Cast bar: the icon in the bar", "The spell's icon sits in the cast bar now, at its left end – as tall as the fill, the fill after it – and the bar keeps its middle where it was: one you had centred stays centred. A new width or icon keeps its middle too. Rather have the icon beside the bar, or none? Settings > Cast bar: Icon (or right-click the bar in Unlock bars).",
          "Interface\\Icons\\Spell_Frost_FrostBolt02", function() ns.OpenWindow("castbar") end },
        { "Settings: on or off at a glance", "The pages on the left have an icon each, and a dot for each part you switch on or off: green – on, grey – off. Point at a page for what it is. Every page's sections look alike now: a gold title with a line under it. Each part has one name – on the first page, on the left, in Unlock bars and in the setup guide: Health & power, Shield, Range, Nameplates, Restock, Spell ranks. Class procs: Cooldown ready is last on its page, after all of the proc icons. Rebuff icons: its quiet switch is now \"Pulse in cities and inns too\" – the same setting, said the way the others are (on: they pulse there too).",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Eating, Well Fed and the camp: a switch each", "The eating & drinking timer, the Well Fed timer and the sleeping bag & campfire are three switches now (Settings > WatchX). Switch the eating timer off – the Health & power bar shows what food and drink give – and a Well Fed food still says \"Well Fed in 7s\", the sleeping bag its stacks and the fire its time.",
          "Interface\\Icons\\INV_Misc_Fork&Knife", function() ns.OpenWindow("main") end },
        { "Cast bar: your wand shots in it", "Switch on Wand shots (Settings > Cast bar) and while you shoot your wand the cast bar fills to your next shot – a hunter's Auto Shot too – in a colour of its own: purple, or pick yours on the same page (the Wand swatch). A spell you cast goes first, the next shot after it. The wand timer's own bar goes off meanwhile – one place for your shots – and so does the game's own Ranged bar; both are back as they were when you switch Wand shots off.",
          "Interface\\Icons\\INV_Wand_07", function() if ns.SetCastWand then ns.SetCastWand(true) end; ns.OpenWindow("castbar") end },
        { "Combat text: the game's own numbers, if you like", "Your hits on a mob can now also be the game's own numbers – landing with the bolt, the killing blow too – with the spell's icon rising beside each. WatchX's own numbers over your target stay the first choice. Chosen, the game's numbers are switched on for you at every login, on every PC (they turned off on a new one), and kept as your choice. Settings > Combat text: Your hits on a mob; Icon beside the number moves the icon.",
          "Interface\\Icons\\Ability_Hunter_SniperShot", function() if ns.Flow then ns.Flow.SetWhere("game"); if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow") end end },
        { "Settings: every choice from a list", "A choice in the settings – a frame, a look, where something shows, your tooltips – is now a drop-down: what's chosen in a dark field, the game's own arrow beside it – click it and they're all listed, the one in use ticked; pick one. A button with » only ever takes you to another page. Things that were on the first page twice are on their own page only, and every hint says plainly what it does. The teleports & portals list got the same care – in the arcane's own violet, so it's never mistaken for a gear or trinket list: solid, violet edges round each icon, a line under each row's name.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Unlock bars: the settings out of the way", "Unlock bars in the settings and the window shrinks to its top line and fades while you move things – point at it to see it in full. Lock bars, and it's back as it was.",
          "Interface\\Icons\\INV_Misc_Key_03", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Setup guide: more on each tick", "Point at a tick in the setup guide for all of what it does, and where it is in the settings later – each page says where you'll find its ticks, with more choices there.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.ShowWizard then ns.ShowWizard() end end },
        { "Warning cards: only the ones that matter", "The card mid-screen can now be for KOS, WANTED and stealth alone – every other enemy goes in the Enemies list only, no card. Settings > Enemies list > Warnings: A card for every enemy – off: only KOS, WANTED and stealth.",
          "Interface\\Icons\\Ability_Stealth", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "Minimap buttons in one", "The other addons' minimap buttons – WatchX's too – gathered in one: WatchX's icon on the minimap. Click it and they open beside it, in WatchX's look (closed again 10 s after the mouse leaves them); right-click: the settings; Ctrl-click: which ones and how many in a row. Want one on the minimap again? Shift-drag it out of there – it follows the mouse, and lands on the minimap's edge where you let go (Shift-drag one on the minimap to move it round there too). To put one back in, Shift-drag it on the minimap: the panel opens – let go on it (or on WatchX's icon). Settings > WatchX: Minimap buttons in one (or /wx buttons).",
          "Interface\\AddOns\\WatchX\\Media\\logo", function() if ns.MapButtons then ns.MapButtons.Set(true); ns.MapButtons.Toggle() end end },
        { "The game's settings follow you", "The game keeps its own settings – combat text, nameplates, names over heads, camera, auto loot … – on each computer, out of the cloud sync's reach. WatchX now keeps them with its own: on another PC they're set the same at login. Graphics and sound stay each computer's own. Settings > WatchX: The game's settings follow you.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Gear & trinkets", "Swap gear without your bags. A gear bar – a button for each slot you choose: click to use the item, hover for what you carry for it, click one to wear it. Your two trinkets on a bar of their own (hover one: the others to swap in – unless every trinket is on screen already), and every trinket you have always open: left-click puts one in your left slot, right-click in your right, Ctrl-click: that slot's queue, Shift-click: hide it from the lists (Settings: In the lists, to show it again). Shift-right-click any of their buttons: their settings. Your gear sets – the game's own, made in its Equipment Manager (Character) and kept by the game on every PC – on one button on the screen: hover it for all of them, click one to wear it (or /wx gear <name>). A trinket queue that puts the next ready trinket on when you've used yours, and riding gear – a Carrot on a Stick, or a set – while you're mounted. Off to begin with: Settings > Gear & trinkets. Buttons the size of your action buttons, as far apart; in Unlock bars point at a bar for its own size, space and how many in a row, short tooltips (no big item tooltip) or none, and Center: to the middle of the screen.",
          "Interface\\Icons\\INV_Misc_Bone_ElfSkull_01", function() if ns.Gear then ns.Gear.Set(true) end; if ns.OpenWindow then ns.OpenWindow("gear") end end },
        { "Class procs: your racial, trinkets and weapon procs", "Watch more than your class's procs, picked from a list: Settings > Procs & cooldowns > Suggestions – your race's own (Blood Fury, Berserking, Stoneform …), what the trinkets and weapons you wear and carry give, Crusader's Holy Strength and other weapon procs, Nightfall on your target, potions like Free Action. A tick shows what's added; click it again to take it away.",
          "Interface\\Icons\\Spell_Holy_BlessingOfStrength", function() if ns.OpenWindow then ns.OpenWindow("procs") end end },
    } },
    { v = "2.50.1", items = {
        { "Combat text: the killing blow stays up", "Your last hit on a mob or a player that dies no longer vanishes with its nameplate: your numbers over it stay where it fell, rising and fading as the others do.",
          "Interface\\Icons\\Ability_Warrior_Decisivestrike", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Combat text: each part its own size", "Hits on you bigger or smaller than your own, without changing yours: Settings > Combat text, under Text size – Size: to you, Size: from you, Size: what you get (50 – 200 %). The same as the wheel on each part in Unlock bars. And a crit on you its own size too: Crits: to you (down to 100 % – as big as a hit, no pop).",
          "Interface\\Icons\\INV_Misc_Spyglass_02", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Combat text: others' hits stay theirs", "Out of a group, everyone's hits on your target showed as yours – in PvP too. Now, when others may hit it – an enemy player, a mob another player has tagged, or one fighting another player – only yours show, as in a group: just after your cast, your DoTs' ticks, your swings. Want them all? Settings > Combat text: Others' hits too.",
          "Interface\\Icons\\Ability_Warrior_Challange", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
    } },
    { v = "2.50.0", items = {
        { "Restock at vendors", "Talk to a vendor and WatchX lists what you're short of with the total price – click Buy – up to the max you set for your bags, never more: your class's reagents (Rune of Teleportation, Arcane Powder, Holy Candle, seeds, Ankh, Flash Powder …) and anything you add – drop an item on the page (arrows, food, vials …). Never more than Spend at most a visit. It's off until you switch it on: Settings > Restock.",
          "Interface\\Icons\\INV_Misc_Bag_10", function() if ns.OpenWindow then ns.OpenWindow("restock") end end },
        { "Class procs: the game's proc art", "Your procs can show as the game's own patterns round you – Fingers of Frost's ice on both sides, a frozen target's ice above, Nightfall, Sudden Death, Arcane Missiles … – instead of icons, in a fight too. Settings > Procs & cooldowns > Look: The game's proc art (or in the setup guide). As the game does it: in the middle of the screen, a side one on both sides, a top one above (its own place, apart from the icons' – move it in Unlock if you like). On the page: Proc art size and distance, a Picture button by each proc to pick its pattern yourself, and the ticks under What shows for which procs show at all. Fingers of Frost as the game: one stack the left one alone, two both sides, no number. The ones shown from so many stacks – Heating Up, Unsealed Wrath, Maelstrom Weapon – the game shows from them, in a fight too. And they count down: each picture empties toward its middle as its proc runs out, a faint copy showing what's gone (the game's own time left, in a fight too – Time left: Off for whole pictures). Test goes round all of yours, one in each place at a time, counting down; Unlock shows one in each place – the procs you've had last – round Class procs: their middle, the handle to move them by.",
          "Interface\\Icons\\Spell_Frost_FrostShock", function() if ns.OpenProcSettings then ns.OpenProcSettings() end end },
        { "XP bar: clearer colours", "Rested is now a light blue line along the top of the bar, shown over the quests ready to hand in instead of hidden under them. Quests in progress are a brighter gold line along the bottom, and the orange is lighter. The tooltip's keys match. On the game's bar and on WatchX's own.",
          "Interface\\Icons\\Spell_Holy_BorrowedTime" },
        { "Game windows: one place for an NPC's, a button to put them back", "Moved the talk window? Browse, and the merchant now opens where it was – not on the other side. The quest giver, trainer, flight master, stable and bank share that place too: move any one of them, they all go there. And a window you've moved has an arrow on its title bar: a click, back where the game has it (Shift-right-click does too). Settings > WatchX: Move the game's windows.",
          "Interface\\Icons\\INV_Misc_Bag_10", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Liminal Passage: thanks & leave by itself", "Used the scroll on one you asked? Once you're there, WatchX thanks them in a whisper and leaves their group for you – no button to press. The tick Thanks & leave when there, in the window (on at first). Passage now targets them first – the scroll goes to your target – and long names fit their buttons (Passage, and the town: Light's Hope Chapel alone when its zone has no room).",
          "Interface\\Icons\\INV_Scroll_05", function() if ns.Liminal then ns.Liminal.Open() end end },
        { "Liminal Passage: find the town, a chat, a friendlier whisper", "A chat on the right of the window: your whisper and their answer as bubbles – write back in its box (click a name for your talk with them). A house by the ones in the town itself, a speech bubble by the ones who answered. Where to: type a town or a zone and the list shows only those (Enter: the first). The towns are sorted by land – the cities and Forever's new lands, the Eastern Kingdoms, Kalimdor – A to Z, a neutral one marked. The whisper sounds like a person now, a little different each time; write your own under Your whisper in the window. Right-click someone in your group: Liminal Passage is first in the menu, set apart from Avoid; and the window's Passage button finds them by any name the game gives them.",
          "Interface\\Icons\\INV_Scroll_05", function() if ns.Liminal then ns.Liminal.Open() end end },
        { "Portal ledger: the money, Don't sell to, their words", "Hover a buyer – on the panel or in the ledger – and see what they wrote. The ledger's lower part has three tabs: What happened, Money (every gold in from buyers and out for Runes of Portals, today's and all of it, with the net) and Don't sell to (who and why).",
          "Interface\\Icons\\INV_Misc_Coin_02", function() if ns.SellBook then ns.SellBook() end end },
        { "Portal seller: the panel only", "Selling portals, the ledger doesn't open by itself any more – the panel is enough. The book on the panel (or /wx sell log) opens it; Settings > Portal seller: Open the ledger when you start, to have it back.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.OpenWindow then ns.OpenWindow("sell") end end },
        { "Health & power: the game's colours", "Your health & power bars now come in the game's own colours – its health green, mana blue, energy yellow, rage red – on a new Game bar drawn like the game's own: smooth, darker at its start, no shine (Plain on Flat or Matte moves onto it once). Settings > Health & power: The game's look puts it all back in one click; your own colours, Shiny, Matte and Flat are still there.",
          "Interface\\Icons\\INV_Potion_51", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Pouch of Violet Dust from your Toy Box", "In your Toy Box (not your bags), Pouch of Violet Dust is now in the tent button's list on the XP boosts too: right-click the tent, pick it – a click throws it on the fire (by the campfire), its 30-minute cooldown on the icon.",
          "Interface\\Icons\\INV_Misc_Dust_02", function() if ns.OpenWindow then ns.OpenWindow("level") end end },
        { "Rogues: right-click a lockbox", "A locked box in your bags: right-click it and Pick Lock is cast on it – one click, like a mage's scrolls (it lights up gold under the mouse). Picked, right-click opens it as usual. Settings > WatchX: Right-click lockboxes.",
          "Interface\\Icons\\Spell_Nature_MoonKey", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Rogues: poisons made for you", "Set how many of each poison to keep. Where a vendor sells them ready-made WatchX buys the best for your level; else their reagents, with the rest – then Make your poisons (under the vendor's window) opens your Poisons, and Make there makes each kind – one click each. Open your Poisons once so WatchX knows your best ranks.",
          "Interface\\Icons\\Ability_Poisons", function() if ns.OpenWindow then ns.OpenWindow("restock") end end },
    } },
    { v = "2.49.1", items = {
        { "Scrolls in purple", "Every \"Scroll: …\" in your bags now has a light purple edge, so you find it at a glance – right-click it for Comprehend Scroll as before. Settings > WatchX: Purple scrolls in your bags.",
          "Interface\\Icons\\INV_Scroll_03", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Combat text: your area spells on every mob", "Arcane Explosion, Blizzard, Flamestrike, Whirlwind, Multi-Shot … – your hits on the other mobs show too, not just on your target: just over each mob it hit, a little smaller and scattered to the sides like the game's own (with Over your target), or in your lane, with the spell's icon – and in your damage after the fight. In a group, only your cast's or your channel's own school (Blizzard: frost) – a totem's or another mage's hits stay out. Numbers over a nameplate now sit close to it, as the game's own do, and crits pop less. Settings > Combat text: Your hits on other mobs too.",
          "Interface\\Icons\\Spell_Nature_WispSplode", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Enemy cooldowns: yours to pick", "Settings > Enemy cooldowns: tick the ones you want to follow – each class's, the racials and the PvP trinket (a click on a class: all of it), and any other spell with a cooldown – on the bar and their nameplates. Click a time to set your own (talents make some shorter). Stay on the bar: till it's back, or at most 15 s to 10 min. Out of sight: how long theirs stay once they're gone (normal 10 s).",
          "Interface\\Icons\\Spell_Frost_Frost", function() if ns.OpenWindow then ns.OpenWindow("enemycds") end end },
    } },
    { v = "2.49.0", items = {
        { "Sell portals from the teleports list", "Mages: Sell portals under your portals in the teleports list – one click and you're selling; again to stop (it says Selling while you are). Or put Sell portals on one of the Enemies list's title buttons (right-click one).",
          "Interface\\Icons\\Spell_Arcane_PortalIronForge", function() if ns.TogglePorts and WatchXPorts and WatchXPorts:IsShown() then ns.TogglePorts(WatchXPorts) elseif ns.OpenWindow then ns.OpenWindow("sell") end end },
        { "Profiles for each character", "All of WatchX's settings and bars in a profile, and each character has its own – made the first time it logs in. Profile at the top of the settings: Copy another one into yours (the same, then change what you like), use one on more characters, or make a new one – a copy of yours, or from scratch. Your lists – Enemies, KOS, bounties – stay the same for all. Profiles go to your other PCs with the cloud sync.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.OpenWindow then ns.OpenWindow("main") end; local w = _G.WatchXSettings; if ns.Setups and w and w.prof then ns.Setups.ToggleMenu(w.prof) end end },
        { "A new start for the bars", "A new install – or Start over (Settings > WatchX) – puts the bars where they play well: the cast bar, health & power and the swing timer under you, procs and cooldowns to the sides, the kill feed and messages above.",
          "Interface\\Icons\\INV_Misc_Spyglass_03", function() if ns.StartMove then ns.StartMove() end end },
        { "Right-click the gear: Unlock bars", "The settings button at the right end of the Enemies list: click it for the settings, right-click it to unlock the bars – like a right-click on the list's title. Again: locked.",
          "Interface\\Icons\\INV_Misc_Key_03", function() if ns.StartMove then ns.StartMove() end end },
        { "Liminal Passage from the right-click menu", "Right-click one in your group – their frame, your target – and Liminal Passage to them: the scroll is used on them at once (the game's own item use). Out of a fight, with a scroll in your bags; both of you resting.",
          "Interface\\Icons\\INV_Scroll_05", function() if ns.Liminal then ns.Liminal.Open() end end },
        { "Enemy cooldowns", "A bar of the cooldowns enemy players have used – Ice Block, Divine Shield, Blind, Kick, Psychic Scream … – each with its time until it's back, the soonest first, the player's name over it in their class colour. Forever hides their casts, so WatchX reads the marks they leave: a buff on them (in a fight too), a stun, fear or silence on you (the one of that class in sight, else just the class), an interrupt on you (the game says who), a debuff on your group. Only those in sight (and the last 10 s) – Settings > Enemy cooldowns. Unlock bars to move it, the wheel for its size · /wx cds: a test.",
          "Interface\\Icons\\Spell_Frost_Frost", function() if ns.EnemyCds then ns.EnemyCds.Demo() end; if ns.OpenWindow then ns.OpenWindow("enemycds") end end },
        { "Liminal Passage: the ones in the town first", "Search now keeps everyone the game finds in the zone – before, those it named by a place in it (Kharanos, Amberstill Ranch) were left out, and they're often the ones resting in the town. The ones in the town come first now, their place in gold (the inn too: Thunderbrew Distillery). New in the list: Forever's own towns with an inn – Mount Hyjal, Riverglades, Zephras Isle, Shen'dralas, Azshara and Dalaran. The group finder's Who list no longer opens with each search. A whisper you write yourself to one in the list counts as asked too: 'asked just now' on their line, and Ask the next goes past them.",
          "Interface\\Icons\\INV_Scroll_05", function() if ns.Liminal then ns.Liminal.Open() end end },
    } },
    { v = "2.48.11", items = {
        { "A tidier WatchX", "The settings' first page is grouped like the list on the left (Your bars, Your class, PvP, Leveling, Alerts & scan, Guild). +Combat / -Combat, the killing blow and dispels – and their sounds – are together on the Combat text page (In a fight); the class procs' sound on its own page (Procs & cooldowns). Pages for another class (Combo points, Portal seller) are left out of the list. The same names everywhere: the Enemies window, Killboard, Guilds, Put on KOS, Post a bounty. The setup guide has a page for each group, with every part in it. /wx commands – all of them.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Your own buttons on the Enemies list", "The buttons in the Enemies list's title are yours to choose now: right-click one on the list – or Settings > Enemies list, Its buttons – and put another there: the Killboard, KOS, Wanted, Post a bounty, your last death, Who's online, Unlock bars … or nothing. Four places; Settings always stays at the right end.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenWindow then ns.OpenWindow("enemies") end end },
        { "Combat text: its own font", "The combat text now really is in the bars' font (it came out in WoW's text font) – and Font, under Look on its page, lets you pick another for it alone: any of the bars' list, each written in itself. Mana ticks in the blue of your mana bar, not the game's dark blue.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow") end end },
        { "Combat text: your white hits with your weapon", "Your auto-attack's hits now show with your main-hand weapon's icon – WatchX hears when your auto-attack starts and stops (the swing timer's way), so your swings are yours in a group too.",
          "Interface\\Icons\\INV_Sword_04", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Combat text: quick casts each with their icon", "A Frostbolt and an Ice Lance right after it: each hit now gets its own icon – WatchX keeps your last few casts and gives each its one hit, in the order you cast them (a Frostbolt never takes a fire hit). Before, the second cast took the first one's place and a hit was left without an icon.",
          "Interface\\Icons\\Spell_Frost_FrostBolt02", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow") end end },
        { "Combat text: eating and drinking ticks", "Each tick of food and drink shows on the left (+61 with the food's icon, +120 Mana with the drink's) – now also when the game hides your health or mana from addons: then a tick's worth is read from the food's or drink's own words. /wx flow why, while you eat: what WatchX sees of each tick.",
          "Interface\\Icons\\INV_Drink_18", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Combat text: what hit you", "A hit on you now shows what did it: a Shadow Bolt as a Shadow Bolt, a Fireball as a Fireball – the spell an enemy cast at you (two at once: each hit its own); a DoT ticking on you with its debuff's icon (Corruption …); a swing with the face of the one hitting you; and the world's own – a fall with a feather, drowning with the breath, fire and lava in theirs. No more sword for everything.",
          "Interface\\Icons\\Spell_Shadow_ShadowBolt", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Combat text: every buff you get", "With Buffs and debuffs ticked, a buff cast on you again while you still have it – Arcane Intellect, Mark of the Wild, Power Word: Fortitude … – now shows too (+Arcane Intellect): the game calls a renewal a change, not a new buff. And what you had before a reload shows its going (-) as well.",
          "Interface\\Icons\\Spell_Holy_MagicalSentry", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Combo points: above the name or below the bar, and by hand", "Settings > Combo points: …on the nameplate – Below the bar (as before, under its cast bar while it casts) or Above the name. Then up / down and left / right by hand with - and +, 2 at a time; each click shows all five on your target for a moment, so you see where they go.",
          "Interface\\Icons\\Ability_Rogue_Eviscerate", function() if ns.OpenWindow then ns.OpenWindow("combo") end end },
        { "Right-click the Enemies bar: Unlock bars", "A right-click on the Enemies bar's title now unlocks the bars, to move them all. Unlocked, right-click it again for its menu – Center, Hide, Settings…",
          "Interface\\Icons\\INV_Misc_Key_03", function() if ns.StartMove then ns.StartMove() end end },
        { "Combat text: the game's own numbers always off with it", "The switch \"The game's own off\" is gone – OFF on it read as \"off\", but meant the game's numbers stayed, so every hit showed twice. Now, while WatchX's combat text is on, the game's own is off, and back when you switch ours off. Want the game to draw your hits over the mob? Pick The game's numbers (no icons) under Where your hits show.",
          "Interface\\Icons\\Spell_Holy_Silence", function() if ns.OpenWindow then ns.OpenWindow("flow") end end },
        { "Combat text: each number rises with its icon", "In a fight the game hides your target's numbers from addons, and those didn't rise with their line: the icon went up while the number stayed by the nameplate. Now WatchX moves each line itself, number and icon together. Over your target they stand in one column – the newest hit at the bottom, the older ones pushed up, so it reads from the first on top to the last; crits big, with a pop. The lanes the same.",
          "Interface\\Icons\\Spell_Frost_FrostBolt02", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow"); ns.Flow.Demo() end end },
        { "Combat text: a Test button, and where your hits show", "Settings > Combat text has a Test button at the top now: it shows your hits, a crit, a DoT, your pet, hits on you and loot where you chose – on your target, or on a stand-in target if you have none. Where your hits show is one clear choice of three: Over your target (like the game's own, each icon beside its number), In your own place (a lane you drag anywhere), or The game's numbers (no icons) – its own damage numbers over the mob, as without WatchX, exactly as the bolt lands.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow"); ns.Flow.Demo() end end },
    } },
    { v = "2.48.10", items = {
        { "Combo points no longer cover the enemy's cast", "The game shows an enemy's cast bar right under the health bar on its nameplate – where your combo points were. Now, while your target casts, the points move down under the cast bar, and back up when the cast is over: you see both, and you can interrupt in time.",
          "Interface\\Icons\\Ability_Kick", function() if ns.OpenWindow then ns.OpenWindow("combo") end end },
    } },
    { v = "2.48.9", items = {
        { "Combat text: bigger crits, tidier over the mob", "Crits – yours and on you – are bigger now and pop: big for a moment, then down to their size, and they stay a little longer. Over your target, the numbers rise in three columns, each where there's room, so quick hits never land on each other; each icon stays beside its number in a fight too. Settings > Combat text: Text size and Crits (how much bigger) – and each lane's own size with Unlock bars and the wheel.",
          "Interface\\Icons\\Ability_CriticalStrike", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow"); ns.Flow.Sample() end end },
    } },
    { v = "2.48.8", items = {
        { "Combat text: every tick while you eat or drink", "Eating or drinking, each tick now rises in the combat text – \"+61\" with the food's icon, \"+120 Mana\" with the drink's – not just the first: WatchX reads them from your health and mana as they come back.",
          "Interface\\Icons\\INV_Drink_18", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow") end end },
    } },
    { v = "2.48.7", items = {
        { "Druids: your mana in bear and cat form", "A small bar of its own with your mana while a form shows rage or energy – so you know what's left for a heal when you shift out. In the Health & power bar's look; Unlock bars: drag it, it lines up with the others. On for druids (Settings > Health & power: Mana in forms). /wx res – a test.",
          "Interface\\Icons\\Ability_Racial_BearForm", function() if ns.ResDemo then ns.ResDemo() end end },
        { "Combat text: the game's own numbers on your target", "Rather have the game draw your hits over the mob? Tick The game's own numbers on your target: your hits and your pet's are the game's own again – they land exactly with the bolt – and WatchX keeps the rest: hits on you, what you get, your damage and DPS after a fight. Settings > Combat text.",
          "Interface\\Icons\\INV_Misc_Note_01", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow") end end },
        { "Combat text: as your spells land", "A Frostbolt's number now shows when the bolt hits your target, not as it leaves your hands – like the game's own: WatchX knows how far your target is and how fast the bolt flies (Fireball, Shadow Bolt, Wrath, shots and wands too). Settings > Combat text > As your spells land.",
          "Interface\\Icons\\Spell_Frost_FrostBolt02", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow") end end },
        { "Combat text: the right icon", "A spell's icon now goes on its own hit only – one Frostbolt, one hit with the Frostbolt icon (it learns which school each spell hits in). Another hit just then, or one WatchX can't put a name to, shows without an icon. A channel (Arcane Missiles, Blizzard) gets its icon on each tick.",
          "Interface\\Icons\\Spell_Frost_FrostBolt02", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.Flow.Demo() end end },
        { "Combat text: your pet's hits", "Your pet's damage shows too – a little smaller than yours, in its own colour, with its face beside it (its spell's icon for a Firebolt, a Claw …). On your target, and on another mob it fights (when that one has a nameplate) – over it too, with Over your target. After a fight: your pet's share of the damage. Settings > Combat text > Your pet's hits.",
          "Interface\\Icons\\Ability_Hunter_BeastCall", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow") end end },
    } },
    { v = "2.48.6", items = {
        { "Combat text: over your target", "Your hits can now rise from your target itself – from its nameplate, like the game's own numbers – with WatchX's twist: each with its icon and its school's colour, fanned out left and right as they rise, crits big in the middle. Settings > Combat text > Over your target (it needs enemy nameplates; without one: the right lane).",
          "Interface\\Icons\\Ability_Hunter_SniperShot", function() if ns.Flow then ns.Flow.SetWhere("target"); if not ns.Flow.On() then ns.Flow.Set(true) end ns.OpenWindow("flow") end end },
        { "Combat text: your DoTs' ticks", "Damage over time shows each tick, not only the first – in a group too – with the spell's own icon: WatchX keeps an eye on your DoTs on your target. /wx flow why: the next hits the game tells of on your target, and whether they're shown.",
          "Interface\\Icons\\Spell_Shadow_AbominationExplosion", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.Flow.Demo() end end },
    } },
    { v = "2.48.5", items = {
        { "Combat text: the game's own really off", "The game's own numbers over your target (damage, DoTs, your pet's, healing) are now switched off too while WatchX's combat text is on – WoW Forever names those settings differently – and the words over you with them. All of it back as it was when you switch ours off. Money reads 80c, 3s 45c, 1g – with a coin beside it.",
          "Interface\\Icons\\INV_Misc_Coin_05", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.Flow.Demo() end end },
        { "Search the settings: in the window", "What a search finds now shows inside the settings window, where the pages are – not in big letters across your screen.",
          "Interface\\Icons\\INV_Misc_Spyglass_02", function() if ns.SearchSettings then ns.SearchSettings("sound") end end },
    } },
    { v = "2.48.4", items = {
        { "Combat text", "WatchX's own combat text, in place of the game's: hits and heals on you rise on the left (red, crits big), yours on your target on the right (white – a spell in its school's colour with its icon, crits gold), and on top what you get – loot with its icon and how many you have, money, XP and how much to go, reputation and where you stand, honor, skill ups. After a fight: your damage and DPS. Each lane moves with Unlock bars. Off unless you switch it on – Settings > Combat text, or /wx flow.",
          "Interface\\Icons\\Spell_Fire_FlameBolt", function() if ns.Flow then if not ns.Flow.On() then ns.Flow.Set(true) end ns.Flow.Demo() end end },
        { "Search the settings", "A search box on top of the settings' list: a word or two (\"combo colour\", \"sound\", \"stealth\") and every place it's in shows, on any page. Click one – or Enter for the first – and its page opens there, scrolled to it, the line lit up a moment. /wx find <words> too.",
          "Interface\\Icons\\INV_Misc_Spyglass_02", function() if ns.SearchSettings then ns.SearchSettings("sound") end end },
    } },
    { v = "2.48.3", items = {
        { "Clearer words in the settings", "The settings, the setup guide and What's new say what each thing does, in WatchX's own words – the Enemies cards, the cast bar, Cooldown ready, the rare scan, Class procs.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.OpenNearbySettings then ns.OpenNearbySettings() end end },
    } },
    { v = "2.48.2", items = {
        { "Enemies: a card for each – and seen sooner", "Every new enemy player near you: the \"Enemy player detected!\" card at once, with a soft ping – name, level, class (both were off; Settings › Enemies › New enemy card). And they're seen sooner: enemy nameplates out as far as the game allows (See them sooner – a nameplate is where WatchX sees an enemy first; Forever has no combat log). /wx cards: how far.",
          "Interface\\Icons\\Ability_DualWield", function() if ns.OpenNearbySettings then ns.OpenNearbySettings() end end },
        { "Sapped: a warning", "A rogue already in stealth is never shown by the game – no nameplate, and on Forever no combat log – so no stealth warning could come before. Now his Sap on you brings the stealth card (\"Sapped!\"), its sound, and a line in chat with the rogues seen lately. When the game says who it was, it's his own card: click it, and he's your target once he's out.",
          "Interface\\Icons\\Ability_Sap", function() if ns.OpenNearbySettings then ns.OpenNearbySettings() end end },
        { "A tidier Enemies list", "The Enemies list shows the name, level, class and when – and STEALTH or \"> you\" when it matters. Their potions and stance (a Shadow Protection potion's hour …) pushed the name out of the row: they're on their nameplate, and in the tooltip when you hover their name in the list.",
          "Interface\\Icons\\Ability_Hunter_SniperShot", function() if ns.OpenNearbySettings then ns.OpenNearbySettings() end end },
        { "Liminal Passage: someone to go to", "Want to be in a town with your Scroll of Liminal Passage? /wx liminal (or Find someone there under the scroll, in the teleports list): pick a town with an inn, or a city, and Search – who's in it now. Ask one of them (a whisper, your words or WatchX's), and when they invite you it's accepted; Passage to them, and you're there. Thanks & leave at the end. One search a click, nobody asked twice.",
          "Interface\\Icons\\INV_Scroll_05", function() if ns.Liminal then ns.Liminal.Open() end end },
        { "More fonts for the bars", "The Font for WatchX's bars has a list now, each font written in itself: the game's own (the ones this client has – Arial Narrow, WoW text, Morpheus, Skurri, Rounded, Damage numbers …), nine that come with WatchX (PT Sans Narrow, Fira Sans Condensed, Barlow, Saira, Rajdhani, Titillium, Russo One, Bebas Neue, Cinzel) and the fonts your other addons share. Font, under Look on any bar's page – /wx font <name> too.",
          "Interface\\Icons\\INV_Inscription_Scroll", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Settings in groups, by what things are", "The list in the settings is grouped by what each thing is: Your bars (Health & power – it was Health & mana, and it's rage and energy too – the cast bar, the swing & wand timer, Shield, Range), Your class (Combo points, Class procs, Portal seller), PvP, Leveling, Guild.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Combo points: their own page, on top, one colour for all", "Combo points have a page of their own: Settings › Your class › Combo points – on your target's nameplate, with your health & power (under the bars or now on top of them), the charging glow and the colours: each point its own, All for one colour on every point, Normal for red to green.",
          "Interface\\Icons\\Ability_Rogue_Eviscerate", function() if ns.OpenWindow then ns.OpenWindow("combo") end end },
    } },
    { v = "2.48.1", items = {
        { "Portal seller: a sound for an invite and a joiner", "While you sell portals: a sound when someone invites you (a buyer often does) – Ready check – and when someone joins your group – Quest done. Each picked or switched off in Settings > Portal seller, with a button to hear it.",
          "Interface\\Icons\\Spell_Arcane_PortalIronForge", function() if ns.OpenWindow then ns.OpenWindow("sell") end end },
        { "A new font on the bars", "The numbers and names on WatchX's bars – health & power, cast bar, swing timer, shield – are now in the game's own bar font (Arial Narrow, as on its player frame) instead of WoW's text font, which looked out of place there. One choice for all of them: Font, under Look on each bar's page – the game's bars, WoW text (as before), Morpheus or Skurri. /wx font: the next one.",
          "Interface\\Icons\\INV_Inscription_Scroll", function() if ns.Res and ns.Res.Demo then ns.Res.Demo() end end },
        { "Who's online: only WatchX, and a search", "The Who's online list on the world map now shows only those in your guild and on your friends list who run WatchX (it said everyone before – 73 in a big guild). A search at the top finds a name or a zone as you type, and a click beside the list closes it. A friend who was online before you now shows too: WatchX answers a friend's hello the way it answers the guild's.",
          "Interface\\Icons\\INV_Misc_GroupNeedMore", function() if ns.OpenWindow then ns.OpenWindow("guildmap") end end },
        { "Portal seller: never the town you're in", "The portal seller knows which town you stand in, and doesn't sell a portal there: in Darnassus you sell Stormwind and Ironforge, in Ironforge Stormwind and Darnassus, in Stormwind Ironforge and Darnassus. \"Where to?\" names only those, a request for the town you're in is left alone, and the ledger says where you are. Fly on and it changes with you.",
          "Interface\\Icons\\Spell_Arcane_PortalDarnassus", function() if ns.OpenWindow then ns.OpenWindow("sell") end end },
    } },
    { v = "2.48.0", items = {
        { "Who's online on the map", "A button beside WatchX's on the world map: everyone in your guild and on your friends list who's online – name in their class colour, level, zone – with or without WatchX. Click a name and the map turns to them: their dot pulses if they run WatchX; otherwise the game only says the zone, so you see that zone. Right-click: whisper. /wx online: the same list in the chat. Settings > Guild on the map.",
          "Interface\\Icons\\INV_Misc_GroupNeedMore", function() if ns.OpenWindow then ns.OpenWindow("guildmap") end end },
    } },
    { v = "2.47.0", items = {
        { "New spell ranks on your bars", "Learned a new rank? WatchX looks at the spells on your action bars and asks: \"Frostbolt Rank 5 › Rank 6?\" – Yes puts it on those buttons (same place, same key), No keeps that rank and WatchX remembers it. A lower rank you keep next to the highest (a Frostbolt rank 1 for its slow) is left alone. /wx spells: look now. Settings > Spell ranks.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.OpenWindow then ns.OpenWindow("ranks") end end },
        { "Your guild on the map", "Guild members who run WatchX show as dots in their class colour on your world map and minimap (their name under it, hover for level and zone) – and you on theirs. Not inside dungeons, raids or battlegrounds. On to start. Rather not be seen? Turn off Share my position (Settings > Guild on the map, or the WatchX button on the world map) – you're on nobody's map then, and you still see theirs. /wx guild: who's sharing.",
          "Interface\\Icons\\INV_Misc_Map_01", function() if ns.OpenWindow then ns.OpenWindow("guildmap") end end },
        { "A dark look", "A third look beside Forever's gold and Classic Era's silver: Dark – near-black windows and bars, thin grey edges, light headings (the gold kept for keys and commands). Settings > WatchX: Look, or the setup guide's first page. After a reload.",
          "Interface\\Icons\\Spell_Shadow_Twilight", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "The whole game dark", "With the Dark look the game's own frames go dark too, like a dark-mode addon: the action bars, unit frames and cast bars, name plates, the minimap, chat, bags, the quest tracker and the windows. Icons, portraits, health and mana, class and item colours, parchment, maps and pictures keep theirs. Settings > WatchX: Look – The whole game dark too, or /wx dark. Off: the game's own colours back at once, no reload. Something greyed that shouldn't be? Hold the mouse over it: /wx dark here.",
          "Interface\\Icons\\Spell_Shadow_Shadowform", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Portal seller", "Mages: /wx sell (or right-click the teleports button) and WatchX hears who wants a portal in Say, Yell, whispers and your channels – \"WTB port to IF\", \"LF mage SW\". It whispers your price and where you are, invites them, and lists them in a small panel: click one and the portal's cast. After the portal, a trade notes what they paid. A \"Don't sell to\" list, test mode, and your sales: Settings > Portal seller.",
          "Interface\\Icons\\Spell_Arcane_PortalStormWind", function() if ns.OpenWindow then ns.OpenWindow("sell") end end },
        { "The portal ledger", "Selling portals, a window of its own opens beside the panel: every buyer – where to, how far (whispered, invited, in your group, ported) and what they paid. \"Ported · not paid\" in red, \"paid · no portal yet\" in gold, today's portals and gold at the top, and What happened: every request, whisper, invite, portal and trade (\"not a buyer\" when it isn't). A trade open now: a buyer or not. Right-click a buyer: paid by your word. The book on the panel, or /wx sell log.",
          "Interface\\Icons\\INV_Misc_Book_09", function() if ns.SellBook then ns.SellBook() end end },
        { "The teleports button on your bars", "Unlocked, let the teleports button go by your action buttons: it takes their size and a place in their grid – onto an empty slot, or beside one, as far off as the bar's buttons are. Its edge lines up with theirs.",
          "Interface\\Icons\\Spell_Arcane_PortalIronForge", function() if ns.StartMove then ns.StartMove() end end },
        { "Health & power: faded, or only in a fight", "Settings > Health & power: When – Faded out of a fight (there all the time, see-through till a fight starts; Faded: how much) or Only in a fight (gone out of one, full or not).",
          "Interface\\Icons\\INV_Potion_76", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Move the game's windows", "Switch it on (Settings > WatchX: Move the game's windows) and drag the game's own windows by their title where you like – Character, Spellbook & Talents, Legacy, the map & quest log, Professions, Social, the quest giver, a vendor, the trainer, mail, the bank … They stay there, after a reload too. Shift-right-click one: back where the game had it. Snap back in the settings, or /wx snapback: all of them back. A window with spell buttons can't move in a fight (the game won't let it), the map not while it's full screen. One won't move? Hold the mouse over it: /wx windows here.",
          "Interface\\Icons\\Ability_Rogue_Sprint", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Rebuff icons: no more false alarms", "Ice Armor and Arcane Intellect were asked for while both were on you (Forever can leave your buffs out when an addon reads them, in dungeons most). A buff seen with time left now counts until its time is up, the game says it went (a dispel too) or you die. And in a fight, a buff that comes on you quiets its icon at once.",
          "Interface\\Icons\\Spell_Frost_FrostArmor02", function() if ns.OpenRebuffSettings then ns.OpenRebuffSettings() end end },
    } },
    { v = "2.46.0", items = {
        { "Mana on top, if you like", "The health & power bar can be flipped: your mana (energy, rage) on top, your health under it. Settings > Health & power: Order – or unlocked, right-click it: Flip.",
          "Interface\\Icons\\INV_Potion_76", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
    } },
    { v = "2.45.0", items = {
        { "Potions and cooldowns in a fight", "In a fight Forever hides what enemies cast, but not the buffs they get: their potions (Free Action, Swiftness …) and the cooldowns that give a buff (Evasion, Ice Block, Divine Shield, Barkskin, Berserker Rage …) now show on their nameplates in a fight too – and in battlegrounds, with the Enemies list hidden there. One already on them when their nameplate comes counts too (from when they used it), and a debuff they put on you or your group (a Blind, a Kidney Shot, a Charge Stun) starts their cooldown. /wx cards: how each was seen.",
          "Interface\\Icons\\INV_Potion_04", function() if ns.OpenNearbySettings then ns.OpenNearbySettings("plates") end end },
        { "Druids' form on their nameplates", "Cat, Bear, Travel, Aquatic, Moonkin – by the class icon with an orange edge, like a warrior's stance, and in the list; gone when they're back in caster form. A warrior's stance in a fight too: from a buff only one stance gives (Shield Block, Recklessness …).",
          "Interface\\Icons\\Ability_Druid_CatForm", function() if ns.OpenNearbySettings then ns.OpenNearbySettings("plates") end end },
    } },
    { v = "2.44.0", items = {
        { "Warriors' stance, friends too", "A warrior's stance on friendly nameplates too (with their class icon on), and in battlegrounds with the Enemies list hidden there. It's seen the moment they change stance (Forever hides the stance buff, but says when it changes), or use an ability only one stance allows (Overpower, Charge, Shield Block, Whirlwind …). /wx stance: what WatchX can see of your target's.",
          "Interface\\Icons\\Ability_Warrior_DefensiveStance", function() if ns.OpenNearbySettings then ns.OpenNearbySettings("plates") end end },
        { "Low health as text", "Low health can be the words LOW HEALTH 18% in place of the icon – big, amber then red, pulsing. The main settings page: Low health – As icon / As text (or unlocked, right-click it).",
          "Interface\\Icons\\Spell_Holy_SealOfSacrifice", function() if ns.OpenWindow then ns.OpenWindow("main") end end },
        { "Low health on the health bar", "At low health the health & power bar's edge glows and pulses – amber, then red, at Low health's levels (20% / 10% to start) – where your eyes already are. /wx hp: a test. Off: Settings > Health & power.",
          "Interface\\Icons\\Spell_Holy_SealOfSacrifice", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Shields on the health bar, by kind", "The striped field shows what you have on, each as long as it soaks up: your shields for all damage (an Ice Barrier) in lavender, a Fire Ward red, a Frost Ward blue, a Shadow Protection potion purple … The amount sits right of the bar: one number for them all (\"+938\") – never over your health's numbers. No more \"+0\" without a shield. And the seconds on the food's or drink's icon are small, in its corner – the icon plain to see.",
          "Interface\\Icons\\Spell_Ice_Lament", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "The Enemies list's title", "With the buttons there: how many are near right after the title (\"Enemies 3\"), the buttons at the end of the line.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenNearbySettings then ns.OpenNearbySettings() end end },
    } },
    { v = "2.43.1", items = {
        { "Eating and drinking on the health & power bar", "The drink's (or food's) own icon beside the bar, the game counting its seconds down on it, and the part it still gives pulsing after the fill – plain with the eating timer's icons switched off.",
          "Interface\\Icons\\INV_Drink_18", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Turn round in Try on", "The PvP planner's Try on window: drag your character to turn round (like the game's dressing room), or the < > buttons.",
          "Interface\\Icons\\INV_Chest_Cloth_17", function() if ns.TogglePlanner then ns.TogglePlanner() end end },
    } },
    { v = "2.43.0", items = {
        { "Try on your rank gear", "The PvP planner: Ctrl-click a piece – your character wears it in a window beside the planner (the wheel turns you round). Ctrl-click a heading: the whole set, its epic pieces, the weapons.",
          "Interface\\Icons\\INV_Chest_Cloth_17", function() if ns.TogglePlanner then ns.TogglePlanner() end end },
        { "Food and drink on the health & power bar", "While you eat or drink, how far it still takes you is lit after the fill, and the % says where you'll end (54% » 95%) – the eating timer's own numbers. Settings > Health & power: While you eat or drink.",
          "Interface\\Icons\\INV_Drink_18", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
    } },
    { v = "2.42.0", items = {
        { "Health & power mid-screen", "Your health and mana (energy, rage) as bars mid-screen, with the regen ticks: a white spark runs to the next mana or energy tick, a blue one counts down the 5-second rule after you spend mana. Placed and sized like the other bars (Unlock bars). Off unless you switch it on: Settings > Health & power, or the setup guide. /wx res: a test.",
          "Interface\\Icons\\INV_Potion_76", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Shields on the health bar", "Your shields on the health & power bar, like Blizzard's own health bar: a striped field after your health as far as they'd soak up, the bar's end glowing when they'd take more than you're missing, the amount on it. Settings > Shield (or Health & power): Where – their own bar, the health bar, or both.",
          "Interface\\Icons\\Spell_Ice_Lament", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "What your cast will cost", "While you cast (a Frostbolt …), the part of your mana it will take lights up on the health & power bar, pulsing – the game's own cost. Off: Settings > Health & power.",
          "Interface\\Icons\\Spell_Frost_FrostBolt02", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Combo points under it", "Rogues and druids: the combo points on your target as pips under the health & power bar, if you like (Settings > Health & power).",
          "Interface\\Icons\\Ability_Rogue_Eviscerate", function() if ns.OpenWindow then ns.OpenWindow("resources") end end },
        { "Hide the game's buffs on enemy players", "The icons the game puts left of an enemy player's health bar (an Arcane Intellect, a blessing …) can go: Settings > Nameplates. Mobs and friends keep theirs; WatchX's own icons stay.",
          "Interface\\Icons\\Spell_Holy_MagicalSentry", function() if ns.OpenNearbySettings then ns.OpenNearbySettings("plates") end end },
    } },
    { v = "2.41.0", items = {
        { "Friends to whisper, from your friends list", "Settings > Enemies list, Tell your group: 'Friends list…' beside the names – click a friend to put them in or take them out (online first, in their class colour). No more typing names.",
          "Interface\\Icons\\Spell_Holy_PrayerOfHealing02", function() if ns.OpenNearbySettings then ns.OpenNearbySettings() end end },
        { "Buttons in the Enemies list", "Its title has buttons where ping and fps were: the PvP planner, the Killboard, your page and the settings. Ping and fps back (or nothing there): Settings > Enemies list, In the list's title. Ctrl-click the minimap button: the PvP planner.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenNearbySettings then ns.OpenNearbySettings() end end },
    } },
    { v = "2.40.0", items = {
        { "PvP planner", "Your rank gear, planned: every piece for your class (the Premier set, its epic seals, the rank rewards, the Rank 14 weapons) – what it costs, what you have, what's missing, and how many battlegrounds that is. The marks as have / need, and the games for each. It learns your Honor per game from each battleground, and counts what quests, the weekly Field of Honor and kills bring outside them. A small bar shows your rank and the battlegrounds left. /wx plan.",
          "Interface\\Icons\\INV_BannerPVP_02", function() if ns.TogglePlanner then ns.TogglePlanner() end end },
    } },
    { v = "2.39.2", items = {
        { "Enemy cooldowns and stances again", "The cooldowns enemies use (Blind, Vanish, Ice Block, a trinket …), a warrior's stance and the potions they drink: read from the cast itself when the game hides the spell – almost always on Forever, so they were hardly ever seen.",
          "Interface\\Icons\\Ability_Warrior_DefensiveStance", function() if ns.PlateDemo then ns.PlateDemo() end end },
        { "Stealth ready, from coming out of it", "Cooldown ready: Stealth's (and Prowl's) cooldown starts when you come out – it said 'ready' while you were still in it. Cutthroat's gone from the rogue procs (gone from Forever).",
          "Interface\\Icons\\Ability_Stealth", function() if ns.CdPulseDemo then ns.CdPulseDemo() end end },
    } },
    { v = "2.39.1", items = {
        { "Where they were seen, on the map", "A player's card: 'Where … on the map »' – a click puts their last spot on your map and minimap (press M). The lists' Last seen: your guild's and friends' sightings too, with who; a shared KOS fills in level, race and guild.",
          "Interface\\Icons\\INV_Misc_Map_01", function() if ns.ShowHistory then ns.ShowHistory("kos") end end },
    } },
    { v = "2.39.0", items = {
        { "Who runs WatchX", "The Enemies window: how many in your guild run WatchX, online now – hover for who and which version (an older one marked). /wx who.",
          "Interface\\Icons\\INV_Misc_GroupNeedMore", function() if ns.ShowHistory then ns.ShowHistory("all") end end },
        { "Stealth: only what the game names", "A stealth card for a stealth cast the game names (in a fight too, read from the cast) – no more guessing from a nameplate gone (a floor in between did it). Settings: 'Guess a stealth' to have the guesses back.",
          "Interface\\Icons\\Ability_Stealth", function() if ns.CardsTest then ns.CardsTest() end end },
        { "Lists: KOS and WANTED apart", "All players: KOS (whose, under it) and WANTED (the reward) in columns of their own; KOS: who added each one and when. Sort by any column, and Show: on KOS, WANTED, seen today, never seen – or on the KOS tab each friend's. No more '?? Hunter' for one never seen.",
          "Interface\\Icons\\INV_Misc_Note_02", function() if ns.ShowHistory then ns.ShowHistory("kos") end end },
        { "Start over", "Settings > WatchX: Reset bar layout, or Reset all settings – your lists stay. A new install puts the bars round the middle, ready to play.",
          "Interface\\Icons\\Spell_Holy_Restoration", function() if ns.OpenSettings then ns.OpenSettings() end end },
    } },
    { v = "2.38.1", items = {
        { "Like WatchX? Buy me a coffee", "Settings > WatchX, at the bottom (About): the link to copy – buymeacoffee.com/rikerud. Thank you!",
          "Interface\\Icons\\INV_Drink_04", function() if ns.OpenSettings then ns.OpenSettings() end end },
    } },
    { v = "2.38.0", items = {
        { "Cooldown ready", "One of your cooldowns back: its icon mid-screen, growing in and fading. Its size, how long it stays and fades, its name under it: Settings > Procs & cooldowns. /wx pulse: a test.",
          "Interface\\Icons\\Spell_Frost_FrostNova", function() if ns.CdPulseDemo then ns.CdPulseDemo() end end },
        { "Cast bar styles, bars that glow", "The cast bar: Blizzard (the game's new cast bar – its look, its flash when done), Solid, Flat, Matte, Shiny, or glowing (Glow, Ember, Frost, Arcane, Fel, Holy) – heating up as it runs; the shield bar glowing too, heating up as it's eaten.",
          "Interface\\Icons\\Spell_Fire_Incinerate", function() if ns.CastDemo then ns.CastDemo() end end },
        { "To the middle", "A new resolution or UI scale left your bars off to one side: they're now kept against the middle of the screen, and Unlock bars has a To the middle button that puts them back. Unlocked, click a bar: its settings – right-click: hide it.",
          "Interface\\Icons\\INV_Misc_Spyglass_03", function() if ns.StartMove then ns.StartMove() end end },
        { "Cast bar", "Your own casts: the spell's icon (its size yours), the time, and your latency in red at the end – cast the next one there. Its frame, bar, colours like the shield bar's. Off unless you switch it on: Settings > Cast bar.",
          "Interface\\Icons\\Spell_Frost_FrostBolt02", function() if ns.CastDemo then ns.CastDemo() end end },
        { "Buff warnings without the sound", "A buff running out still says so mid-screen and in chat – the sound can be switched off: Buff warnings, \"Sound with it\".",
          "Interface\\Icons\\Spell_Holy_Silence", function() if ns.OpenBuffSettings then ns.OpenBuffSettings() end end },
        { "Classic Era look", "WatchX in the old Classic Era UI's silver instead of Forever's gold – silver edges, cool black. Settings: Look, or the setup guide's first page.",
          "Interface\\Icons\\INV_Misc_Gem_Pearl_04", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "Who killed you – and who helped", "Killed by a player: the others on you too, and how much of the damage each dealt (from the game's damage meter) – \"62% · with Kari 30%\", in the Killboard, your page and theirs. /wx death: the last one.",
          "Interface\\Icons\\Ability_Rogue_FeignDeath", function() if ns.ShowHistory then ns.ShowHistory("standings") end end },
        { "Dispels", "A line mid-screen when you dispel something – what went, and off whom – and when an enemy dispels a buff off you, and who it was. Its own sounds; Unlock bars to move it.",
          "Interface\\Icons\\Spell_Holy_DispelMagic", function() if ns.DispelTest then ns.DispelTest() end end },
        { "Killboard: who's rising, who's falling", "A green arrow up or a red one down – how many places since a week ago – and what each did this week, or how long they've been quiet.",
          "up", function() if ns.ShowHistory then ns.ShowHistory("standings") end end },
        { "KOS: who, and both ways", "Each KOS player says whose they are – \"from Kari\" under KOS in the list (sort by Marks, or search a name) – and their card when. Your list now goes out when you log in too – not only to those who log in after you. /wx kos: what went out and what came.",
          "skull", function() if ns.ShowHistory then ns.ShowHistory("kos") end end },
        { "Shield bar in a fight", "A Fire or Frost Ward cast mid-fight shows in its own colour with what it holds – \"448 +175\", or \"623 · 175 Fire\" when the game only gives the total.",
          "Interface\\Icons\\Spell_Ice_Lament", function() if ns.ShieldDemo then ns.ShieldDemo() end end },
        { "ON / OFF switches", "Every setting is a green or red switch now, with what it does under it.",
          "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenSettings then ns.OpenSettings() end end },
        { "The map button finds a free spot", "The WatchX button on the world map steps around other addons' buttons. Shift-drag it to put it where you want.",
          "skull", nil },
        { "Every part in the setup guide", "The wand timer, +Combat / -Combat, the AFK alerts, rare spots and the minimap button have their switches in the guide too.",
          "note", function() if ns.ShowWizard then ns.ShowWizard() end end },
    } },
}
ns.NEWS = NEWS
local function Parts(v) local t = {} for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end return t end
local function Newer(a, b)   -- a later than b
    local x, y = Parts(a), Parts(b)
    for i = 1, math.max(#x, #y) do
        local p, q = x[i] or 0, y[i] or 0
        if p ~= q then return p > q end
    end
    return false
end
ns.VersionNewer = Newer
-- the versions to tell of: later than `seen`, up to this one – newest first, three at most
local function Since(seen, cur)
    local t = {}
    for _, n in ipairs(NEWS) do
        if (not seen or Newer(n.v, seen)) and not Newer(n.v, cur) and #t < 3 then t[#t + 1] = n end
    end
    return t
end
local nw
local W = 620
local function Build()
    nw = CreateFrame("Frame", "WatchXNews", UIParent)
    nw:SetSize(W, 300)
    nw:SetPoint("CENTER", 0, 40)
    nw:SetFrameStrata("DIALOG")
    nw:SetToplevel(true)
    nw:SetMovable(true)
    nw:EnableMouse(true)
    nw:RegisterForDrag("LeftButton")
    nw:SetClampedToScreen(true)
    nw:SetScript("OnDragStart", nw.StartMoving)
    nw:SetScript("OnDragStop", nw.StopMovingOrSizing)
    nw.head = Window(nw, "What's new in WatchX")
    tinsert(UISpecialFrames, "WatchXNews")
    CloseX(nw, function() nw:Hide() end)
    nw.rows, nw.heads = {}, {}
    -- the lines scroll when there are more than the screen holds (Got it and the guide stay on it)
    nw.scroll = CreateFrame("ScrollFrame", nil, nw, "UIPanelScrollFrameTemplate")
    nw.scroll:SetPoint("TOPLEFT", nw, "TOPLEFT", 20, -50)
    nw.scroll:SetPoint("BOTTOMRIGHT", nw, "BOTTOMRIGHT", -36, 52)
    nw.body = CreateFrame("Frame", nil, nw.scroll)
    nw.body:SetSize(W - 56, 1)
    nw.scroll:SetScrollChild(nw.body)
    nw.ok = FlatButton(nw, "Got it", 100, 24, function() nw:Hide() end)
    nw.ok:SetPoint("BOTTOMRIGHT", nw, "BOTTOMRIGHT", -20, 16)
    nw.guide = FlatButton(nw, "Setup guide", 110, 24, function() nw:Hide(); if ns.ShowWizard then ns.ShowWizard() end end)
    nw.guide:SetPoint("BOTTOMLEFT", nw, "BOTTOMLEFT", 20, 16)
    nw.hint = nw:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    nw.hint:SetPoint("BOTTOM", nw, "BOTTOM", 0, 22)
    nw.hint:SetText("/wx new shows this again")
end
local function Icon(tex, spec)
    if ns.IC[spec] then ns.SetIC(tex, ns.IC[spec]) return end
    if spec == "up" or spec == "down" then tex:SetTexture(IC_PATH .. spec); tex:SetTexCoord(0, 1, 0, 1) return end
    tex:SetTexture(spec)
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
end
local function Row(i)
    local r = nw.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, nw.body)
    r:SetSize(W - 56, 46)
    r.box = CreateFrame("Frame", nil, r)   -- (the icon on a small card)
    ns.Panel(r.box, 6, ns.C.card, ns.C.line)
    r.box:SetSize(36, 36)
    r.box:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    r.icon = r.box:CreateTexture(nil, "ARTWORK")
    r.icon:SetPoint("TOPLEFT", 3, -3); r.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    -- its name, and what it is under it (rows made while it's open: in the look's fonts from the start)
    r.name = r:CreateFontString(nil, "OVERLAY")
    ns.Font(r.name, "semibold", 13)
    r.name:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
    r.name:SetPoint("TOPLEFT", r.box, "TOPRIGHT", 10, -1)
    r.name:SetJustifyH("LEFT")
    r.text = r:CreateFontString(nil, "OVERLAY")
    r.text:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    r.name.wxFont, r.text.wxFont = true, true
    r.text:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
    r.text:SetWidth(W - 56 - 46 - 80)
    r.text:SetJustifyH("LEFT")
    r.text:SetSpacing(2)
    -- (this window shut first: what it opens would be under it)
    r.try = FlatButton(r, "Show", 64, 22, function() if r.fn then nw:Hide(); ns.Safe("what's new", r.fn) end end)
    r.try:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, -6)
    nw.rows[i] = r
    return r
end
local function Fill(list)
    nw.head:SetText("What's new in WatchX " .. list[1].v)
    local y, n = 0, 0
    for _, hd in ipairs(nw.heads) do hd:Hide() end
    for vi, ver in ipairs(list) do
        if #list > 1 then
            local hd = nw.heads[vi]
            if not hd then
                hd = nw.body:CreateFontString(nil, "OVERLAY")
                hd:SetFontObject(ns.FontObj("GameFontNormalSmall"))
                hd.wxFont = true
            end
            nw.heads[vi] = hd
            hd:ClearAllPoints()
            hd:SetPoint("TOPLEFT", nw.body, "TOPLEFT", 2, y)
            hd:SetText("VERSION " .. ver.v)
            hd:SetTextColor(TH.head[1], TH.head[2], TH.head[3])
            hd:Show()
            y = y - 20
        end
        for _, it in ipairs(ver.items) do
            n = n + 1
            local r = Row(n)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", nw.body, "TOPLEFT", 0, y)
            Icon(r.icon, it[3])
            r.name:SetText(it[1])
            r.text:SetText(it[2])
            r.fn = it[4]
            r.try:SetShown(it[4] ~= nil)
            local th = tonumber(r.text:GetStringHeight()) or 26
            local rh = math.max(46, 22 + th + 10)
            r:SetHeight(rh)
            r:Show()
            y = y - rh
        end
        y = y - 8
    end
    for i = n + 1, #nw.rows do nw.rows[i]:Hide() end
    -- as tall as the lines, at most the screen less a margin: more than that scrolls
    local need = -y
    nw.body:SetHeight(math.max(1, need))
    local room = (tonumber(UIParent:GetHeight()) or 768) - 80
    nw:SetHeight(math.min(need + 50 + 56, room))
    local bar = nw.scroll.ScrollBar
    if bar and bar.SetShown then bar:SetShown(need + 106 > room) end
    nw.scroll:SetVerticalScroll(0)
end
-- all: /wx new (the latest, whatever you've seen)
function ns.ShowNews(list)
    local cur = ns.GetVersion and ns.GetVersion() or "?"
    list = list or Since(nil, cur)
    if #list == 0 then list = { NEWS[1] } end
    if not nw then Build() end
    Fill(list)
    nw:Show()
    nw:Raise()
end
-- after logging in: new since you last saw it? (a first start: the setup guide instead)
local ev = CreateFrame("Frame")
function ns.NewsAuto()
    if not db() then return end
    local cur = ns.GetVersion and ns.GetVersion() or "?"
    local seen = db().newsSeen
    if seen == cur then return end
    if not db().wizardSeen or (WatchXWizard and WatchXWizard:IsShown()) then db().newsSeen = cur return end
    if InCombatLockdown() then pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED") return end
    local list = Since(seen, cur)
    db().newsSeen = cur
    if #list > 0 then ns.ShowNews(list) end
end
pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(self, e)
    self:UnregisterEvent(e)
    if e == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(6, function() ns.Safe("what's new", ns.NewsAuto) end)   -- (after the setup guide's moment)
    else
        ns.Safe("what's new", ns.NewsAuto)
    end
end)
