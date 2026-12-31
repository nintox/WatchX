<img src="https://raw.githubusercontent.com/nintox/WatchX/main/Media/logo.png" width="128" alt="WatchX logo">

# WatchX

An all-round PvP addon for World of Warcraft: Forever. WatchX shows you the enemy players around you and what they're
up to, gives you a full set of bars for the fight, keeps track of your honour and rank, and shares what you see with
your guild and friends. It also helps with the rest of your day, from questing and leveling to chat, gear and bags.
Type `/wx` to open it.

> WatchX is in active development, so bugs can happen. Please report them on
> [GitHub Issues](https://github.com/nintox/WatchX/issues).

## Why WatchX
- See every enemy player near you, who targets you and who just went into stealth
- Know who matters, with kill on sight and WANTED bounties shared with your guild and friends
- Read their cooldowns, buffs and potions right on their nameplates
- Fight with clear bars for your casts, swings, health, mana, shields, range and procs
- Plan your rank with a PvP planner that counts the battlegrounds you have left
- Get a phone alert within a second when an enemy or a rare shows up
- Start clean, since a new install has everything off and the setup guide lets you pick

## Know your enemy
<img src="https://raw.githubusercontent.com/nintox/WatchX/main/Media/Shots/enemies.png" width="348" alt="The Enemies list with a kill on sight card">

- **Enemies list**. Every enemy player around you in their class colour with their class icon, the latest at the top.
  It shows who targets you, who went into stealth, who heals and who drinks a potion, and fades the ones out of sight.
  Its settings say what each icon means. Click a row to target them. The buttons in its title are yours to pick and each has its own colour. You can
  right-click one to change it, and choose how many in its settings. Its background can be see-through, and the whole
  list fades when no enemy has been near for a while.
- **Warning cards**. A card and a sound when a KOS or WANTED player shows up, when an enemy near you stealths, or when
  a rogue saps you. They come in battlegrounds too, with the Enemies list hidden there.
- **Potion alert**. FREE ACTION big mid-screen, with who drank it. Their short magic buffs, potions among them, show
  on the nameplate, in battlegrounds too: the game hides them from addons there, but draws them
  itself. A sound plays at the important ones.
- **Grounding Totem alert**. An icon mid-screen with a sound while an enemy's Grounding Totem is up. With nameplates on
  enemy totems it goes when the totem does.
- **Nameplate icons**. Class, healer and KOS icons, potions, stances, the cooldowns they've used and buffs like
  Blessing of Freedom or Ice Block. Drag each group where you want it on a drawn nameplate. In a battleground the
  class comes from the scoreboard when the game hides it, healers from its talent spec or role and from buffs only
  healers give, like Riptide, and
  the game draws their big defensives and other buffs it counts as important itself, as it hides them from addons
  there. A sound plays when an enemy near you gets one of the buffs you follow, there too (`/wx plates check`). If you like, every buff
  on enemy players shows too, in rows over their debuffs, the ones a dispel or purge takes with a glow.
- **Your target marked**. When you tab to an enemy, its nameplate stands out: a frame round its health bar in your
  colour, arrows, a glow, a mark over the name, the others faded or yours bigger. The level box is hidden on players
  at 60, where it says nothing.
- **Enemy cooldowns**. A bar of what they've used, like Ice Block, Blind or Kick, until it's back.
  You pick which ones, their time with talents and how long they stay.
- **Player cards**. Everything WatchX knows about a player.
- **Who killed you**. Who was on you, and how much each one dealt (`/wx death`).
- **Dispels**. What you dispelled, and what an enemy dispelled off you.

## In the fight
<img src="https://raw.githubusercontent.com/nintox/WatchX/main/Media/Shots/bars.png" width="640" alt="Enemy cooldowns, cast bar, swing timer, shield, health and range">

- **Health and power**. Mid-screen, with the regen tick, the 5-second rule, what your cast will cost, the heals
  on their way to you and your shields on a thin strip over the health bar.
- **Cast bar**. With latency and ticks on channels, in many styles. Your wand shots and melee swings can fill it too.
- **Swing and wand timer**. Your next swing, wand shot or Auto Shot. Heroic Strike, Cleave, Maul or Raptor Strike waiting for
  your next swing gives the bar its name and a colour of its own.
- **Shield**. How much your Ice Barrier or ward still soaks up. A thin line along the top of your health bar shows
  how long it lasts, shrinking as it runs out and red in its last 5 seconds. Its own bar can be straight, or curved
  blocks with a thin line beside them for the time left (Settings > Shield > Shape).
- **Range to your target**. One block in a colour with the yards on it, or only the yards in that colour. Your action
  buttons turn red when a spell can't reach.
- **Seals**. For paladins, the seal you have on with its time left, and a warning in a fight when you have none.
- **Class procs**. Overpower, Clearcasting, Fingers of Frost and your own picks, as icons or as the game's proc art.
- **Cooldown and trinket ready**. The icon mid-screen when it's back.
- **Buffs from others**. Blessing of Protection, Innervate, Power Infusion and the like, with who it's from and a sound.
- **Combo points**. On your target's nameplate, or with your bars. Drag them on the drawn nameplate in
  Settings > Nameplates, right under the target's name or by the target's cast bar.
- **Combat text**. Hits, heals, loot, XP, reputation and honour with icons, over the mob or in a lane of your own,
  and your area spells on every mob they hit. Or the game's own numbers over the mob, with WatchX's spell icon by each
  (`/wx flow`).
- **Killing blow**. Big on screen when the kill is yours, in battlegrounds too.
- **Resurrection timer**. In a battleground, a small icon counts down to your spirit healer's next wave (a grey ? until
  the time is known). A small red
  number counts down to the enemies' wave, learnt from seeing them die and come back (a grey ? until then).
- **Invite timer**. When your battleground queue pops, a bar fixed right under the invite shows how long you have
  left to enter, and goes with the invite (`/wx queue`). Under it, who in your guild popped with you: groups in the same game get their invite in the
  same second (`/wx queue check`).
- **Time left in the queue**. A box on screen while you're in a battleground queue says about how long is left, from how
  long your own queues and your guildmates' took. Shift-click tells your party, and it can tell them by itself as you queue and at 20, 15,
  10, 5 and 1 minutes left. When the queue pops, you see how long it took and what was expected, and your party can too.
- **Enemy team**. In a battleground, everyone on the other team with class colours, their PvP rank, health, healers,
  the flag carrier and how many of your team target each one, in the Enemies list's look. Click a name to target them. Where the Enemies
  list is hidden in battlegrounds, it can hang under the PvP planner bar. In Alterac Valley, too many for a list, a small grid
  under the planner bar has a square in class colour for each enemy, faded when they're not near you and red when dead.
  A tick in Settings > Battlegrounds shows the whole list there too. The game hides who heals while the game is on, so
  the game itself draws the healer + from their talent spec. The scoreboard shows names in class colour, your own row in gold.
- **Alterac Valley**. A small bar with its towers and bunkers, the time till one under attack burns, and the health
  of its generals and captains from your target, the nameplates and your team's targets.
- **Battleground call-outs**. In Arathi Basin a row for each base with 1, 2-3, BIG and SAFE in the colour of how bad it
  is, each base shown by its icon from the map in the colour of who holds it. In Darkspear Islands the same for its
  four bases, and a row for the flag in the middle. In Warsong Gulch, where the enemy flag carrier is, each base's
  spots in its colour, and a Tactic button with the plan for your team, in your own words if you like. An FC button calls FOCUS FC, sets your focus on their flag carrier and pings them. An Assist FC button calls your team to your own flag carrier, pings them and targets who they have targeted; a right-click only takes the target. All three share one bar on screen in the enemy team list's look, each battleground's buttons
  in it. One click tells
  your team in battleground chat, with one of the game's pings: a warning on you with an INC, the flag carrier with a
  flag call.
- **Flag carriers**. In Warsong Gulch, each carrier's name and health, added right after the game's own flags at the
  top or under the minimap, wherever the game has them. Click a name to target them (`/wx bg check` says why if they're missing).
- **Win timer**. In Arathi Basin, who wins and when at the pace the points come in, and the score it ends at.
  Shift-click it to tell your team, and it lights up at the times you pick (10 and 5 minutes left …). One
  setting makes all the battleground bars' background see-through, their buttons and text stay solid.
- **The game's honor bar**. Hidden in battlegrounds, where it only ever shows Honor 0 / 5500 in Forever.
- **Low health**. A pulsing warning, or a glow round the health bar.
- **+Combat and -Combat**. On screen as a fight starts and ends. The game's own +Combat and -Combat go off while it's on.
- **Gear and trinkets**. A gear bar, your trinkets to click, the game's gear sets as buttons and a trinket queue.
  Armour and trinkets you pick in a fight go on after it, and weapons swap at once. Riding gear goes on while you're
  mounted, and swaps can wait till you get off. Big cooldown numbers on the buttons, and
  short tooltips with the item's stats and what it does (`/wx gear <name>`).
- **Racials on buttons**. Your race's spells, like Stoneform or War Stomp, on buttons of their own with their
  cooldown, the same as your trinkets. Drag them next to your trinkets in Unlock bars and they line up with your
  trinkets, the same space apart, and move along with them. A trinket or racial pressed while you cast stops the
  cast and goes off at once (Stop your cast, in Settings > Gear & trinkets).

## Your rank
<img src="https://raw.githubusercontent.com/nintox/WatchX/main/Media/Shots/planner.png" width="640" alt="The PvP planner">

- **PvP planner**. Your rank gear, what it costs, what you have and how many battlegrounds are left, learned from your
  own games. It says how many wins, or losses, the next rank takes, about how many wins are left to this week's cap,
  and shows the next step of the weekly Field of Honor quest (`/wx plan`).
- **The planner bar**. Your rank and the battlegrounds left, on screen, or on top of the Enemies list, where it
  fades and hides with the list.
- **Killboard**. Kills by you, your guild and friends, ranked.
- **Your page**. Your kills, deaths, bounties and KOS (`/wx me`).

## With your guild and friends
<img src="https://raw.githubusercontent.com/nintox/WatchX/main/Media/Shots/history.png" width="640" alt="Enemies you have met, with KOS and WANTED">

- **Kill on sight**. Players and whole guilds, shared with your guild and friends who run WatchX.
- **WANTED bounties**. Put gold on a player's head. The bounty is claimed by the kill and paid at the mailbox.
- **On the map**. KOS and WANTED players where they were last seen.
- **Tell your party, guild or friends**. A line in chat when you spot a stealther, a KOS or a WANTED player.
  Pick the friends from your friends list, Battle.net friends in WoW too.
- **Your guild on the map**. Members with WatchX as dots on your map and minimap (`/wx guild`).
- **Who's online**. Your guild and friends with WatchX, and where they are (`/wx online`).
- **Avoid and Good lists**. A warning when someone you'd rather not play with invites you, and a green [Good] before
  the chat lines of players you'd gladly group with again (`/wx good Name: note`).

## Alerts
- **Phone alerts**. Within a second, with a screenshot, to ntfy or Discord. For an enemy player, a rare, or an attack
  while you're AFK.
- **AFK logout warning**. Five minutes before the game logs you out.
- **Your queue pops**. A phone alert with the time you have left to enter the battleground.
- **Sent to your phone**. Every kind of phone alert on or off on its own, all in one place under *Alerts & scan*.
- **Rare scan**. 428 rares to pick from and names of your own, with a target button, respawn timers and spots on the
  map.
- **Alert profiles**. Camping, Leveling, PvP and your own.

## Leveling and questing
- **XP bar**. XP an hour and when you'll level, with rested and quest XP.
- **Quest log by zone**. Your quest count, and each zone's quests and XP, every zone shut until you open it. A ? in
  the search box shows only the ones ready to hand in, by zone, and who to take each to. Two buttons collapse or expand
  every zone, and one takes every quest off your tracker.
- **Hide the objective tracker**. Keeps the game's All Objectives list off your screen when the game opens it again,
  and shows it in Edit Mode. Off unless you tick it.
- **Quests on screen**. The quests you track in a small panel, with each quest's level, XP and what's left to do. A
  quest's item to use is a button beside it, so you click it there, in a fight too. The All button at its top shows
  every quest in your log by zone. Click a quest and an arrow on screen points the way to it, with the yards to go, and that quest gets a
  gold band on the panel. Once you die and release, the arrow points back to your corpse, then to the quest again
  when you're back to life. In a dungeon it shows only that dungeon's quests (or hides, as you choose), and it
  hides in battlegrounds, arenas and raids. It never runs off your screen or over your action bars: what doesn't
  fit waits below a "3 more quests" line you click, or you turn the mouse wheel over the panel. Set how many quests
  show at once if you want it shorter. Its top shows how full your quest log is, like 18/25.
  The quest you follow sits at the top with a gold arrow before its name, however far you scroll. Click it
  again to stop following it. Ctrl-click
  opens its page, right-click opens a menu (follow, its page, its link, stop tracking), and you drag the top to move it. The cog at its top
  opens its settings, and the lock beside it keeps the panel and its arrow from being dragged by accident. Off unless you tick it (Settings > XP boosts, where you also set how solid its background is).
- **Auto accept and turn in**. Pick a mode in Settings > XP boosts: quests taken for you, handed in for you,
  or both, as you talk to the NPC. Hold Shift to do it yourself. When a quest has several rewards, you pick, or it
  takes the one worth the most gold if you choose that. A quest that asks for gold is never handed in for you.
- **XP boosts**. Rested, XP food, sleeping bag, campfire and Pouch of Violet Dust. Elixirs and oils too: `/wx buy` lists what your class can use at your level and what to buy next. Tick the ones you want on the bar in Settings > XP boosts.
- **Rebuff icons**. The buffs you're missing, cast with a click. A group buff like Arcane Brilliance counts too. In a
  battleground, where the game hides your buffs, they go by what you cast (from an icon, your bars or a /cast) and the
  buffs the game says came on you, and the game draws a buff from someone else over its icon, grey with its time left.
- **Buff warnings**. Before an elixir or food buff runs out, and a Rebuff icon for a buff from your own list that's
  missing, like Fortitude or Inner Fire.
- **Eating and drinking timer**. Time left, and the health or mana you'll get.
- **New spell ranks**. Put on your action bars for you.
- **Ranged mobs marked**. A mark by the name of a mob that shoots or casts from afar (`/wx ranged`).
- **Journal**. Each dungeon run's time, loot, gold an hour and XP, how many runs you have left this hour, and every
  copper in and out (`/wx journal`, `/wx gold`). Each battleground too, won, lost or left, with the Honor, Rank Points
  and marks it gave and your kills and deaths (`/wx games`). Each run and game keeps who was in it, your group in a
  dungeon and both teams in a battleground, and each trade keeps who it was with and what changed hands.
- **Farm bar**. What you've looted, how much that is an hour, your dungeons this hour and the time, on one line. By
  itself in dungeons, anywhere else with `/wx farm`.
- **Performance graph**. Frame rate, WatchX's time and all addons' over time, with stutters in red, to look one up
  afterwards (`/wx perf`). Off until you switch it on.
- **Legacy guide**. All 65 Legacy Challenges, which you have, and the easiest ones to get next, on the character you're on
  and on any of your characters (`/wx legacy`).

## Everyday
<img src="https://raw.githubusercontent.com/nintox/WatchX/main/Media/Shots/chat.png" width="560" alt="The chat window">

- **Chat window**. Your whispers, your guild's chat, your group and your friends in one window, like a messenger,
  quick to open with tabs up top. Your guild's chat sits on top with its tabard, and your party's or raid's under it
  with a picture of its own. Each name shows as `[60:First Last]`, the level and the whole name in its class colour.
  The line to write in is lit in the talk's colour while you do, and emoji and Twitch emotes show as pictures. An icon
  on screen has a red number for new whispers, and the chat opens on who wrote to you last. In the list their last line
  is bright and yours grey. The chats are sorted under New, Favourites, Recent and History. History holds the ones with
  nothing said for a week, folded until you click it. In a talk your own lines
  are greyer than theirs, a long line's next rows are indented, and a New line shows where the lines you hadn't read
  begin. There's a key for it, and a reply key for a quick reply, a small box over the game with their last lines and the line ready. Enter sends it
  and the box goes (`/wx w`, `/wx w Name`).
- **Auto accept**. Group invites from your friends and guild, and an invite for a friend or guildmate who whispers
  `inv` or your own word. Summons as soon as a fight is over, and resurrection as soon as the game lets you, with a
  res in a fight or a battleground left to you if you like. An invite that could drop a queue is left to you.
- **Restock at vendors**. Reagents, poisons and anything you add, bought up to the amount you keep (`/wx restock`).
- **Move the game's windows**. Character, Talents, the map and more stay where you drag them, and the ones an NPC
  opens share one place. Another addon that places a few of them itself keeps those, and WatchX moves the rest.
- **Bags where you put them**. Drag a bag by its title, and it opens there from then on (`/wx bags`).
- **Prices in tooltips**. Where an item sells best: **SELL ON AH** or **VENDOR**. The auction house gets a **WatchX** tab: **Scan prices**, a price chart, **Deals** (for sale for less than they bring, and your own snipe list, on your phone too), and **Buy** and **Sell** as quick ways to buy what you need and sell from your bags.
- **Gear sets in your bags**. The set's icon on its items, and a vendor asks before you sell one, or something a quest needs.
- **What to vendor**. A button at a vendor lists what's better sold there: junk, what the auction house pays less for, gear bound to you. Tick and sell, up to 12 at a time, so Buyback holds them all. Right-click something to never sell it.
- **Minimap buttons in one**. The other minimap buttons gathered under the WatchX icon (`/wx buttons`).
- **Herbs and ores near you**. An arrow drops onto the herb, ore, chest or quest thing nearest you, with a soft light
  on it, in the game's colour for a skill-up, gold for quest things. None on what you can't gather or open.
- **Arrows over quest mobs**. The same arrow, gold, over each mob your quests need.
- **The whole map**. The world map shows the parts you haven't explored yet too, a little darker, drawn from the
  game's own map data.
- **Flight masters on the map**. Your side's flight masters on the world map, grey where you haven't found them yet.
- **Clear view**. The game's weather, fog, glow and camera shake switched off.
- **Liminal Passage**. Find someone resting in a town and go there with the scroll. Once there, a thank-you and out
  of their group by itself (`/wx liminal map` shows where the one in your group is).
- **The game's settings follow you**. Combat text, nameplates, camera and more, the same on all your PCs.

## Class helpers
- **Mages**. Every teleport and portal on one button. The portal seller, *Sell portals* in the teleports list, hears
  who wants one, whispers your price and keeps a ledger (`/wx sell`).
- **Scrolls**. Every scroll in your bags is marked purple, and a right-click casts Comprehend Scroll.
- **Rogues**. Poisons bought ready-made where a vendor sells them, or their reagents bought and made with a click.
- **Lockboxes**. A right-click on a locked box in your bags casts Pick Lock.

## Make it yours
<img src="https://raw.githubusercontent.com/nintox/WatchX/main/Media/Shots/settings.png" width="400" alt="Settings"> <img src="https://raw.githubusercontent.com/nintox/WatchX/main/Media/Shots/guide.png" width="400" alt="The setup guide">

- **Setup guide**. Opens on your first login, with a page for each part (`/wx setup`). A new install has everything
  off, so you only get what you tick.
- **Settings**. One window with a search box (`/wx`, `/wx find <words>`).
- **Unlock bars**. Drag anything, size it with the wheel, and it lines up with the rest. On another screen, each frame
  stays by its own edge, corner or the middle. The Lock bar at the top drags out of the way too, and its Show list
  brings one group of bars to the front where many overlap.
- **Looks**. Gold or silver on black, blue on blue-grey, or Dark with the whole game dark too. It's silver by itself
  when another addon gives the game the classic look.
- **Profiles**. One for each character. Copy one, share one or start from scratch.
- **Share WatchX**. The megaphone at the top of the settings tells others about WatchX in say, guild, party or raid.
- **Export and import**. Everything as one text, to keep or move to another PC (`/wx export`).
- **Cloud sync**. Your settings and profiles on all your PCs, through the bridge.
- **Light in a fight**. In a fight and a battleground it only redraws what changed, and the game's busy news isn't
  even heard by a part that's switched off. `/wx mem` shows what each part costs.
- **What's new**. Shown once after each update (`/wx new`).

## Install
- **CurseForge app**. Search for *WatchX*.
- **By hand**. Download the addon zip from [Releases](https://github.com/nintox/WatchX/releases) and put the `WatchX`
  folder in `World of Warcraft/_forever_/Interface/AddOns/`.

## Phone alerts and cloud sync (optional)
WoW addons can't use the internet, so a small helper called the *bridge* does it for them.
1. Download **WatchX-Bridge.zip** from [Releases](https://github.com/nintox/WatchX/releases) and unzip it.
2. Double-click `Install (Mac).command` or `Install (Windows).bat`. Pick 1 for phone alerts, 2 for cloud sync or 3 for
   both. 4 removes it.
3. In game, open `/wx` and go to *Alerts & scan*. Under Phone, paste your ntfy link or Discord webhook, then press
   *Save & reload* and *Send test*.

## Credits
- The rare catalogue (`Data/Rares.lua`) is generated from the [Questie](https://github.com/Questie/Questie) database
  for WoW Forever. Thanks to everyone who builds it.
- The PvP planner's gear list (`Data/PvPGear.lua`, item IDs and prices) was gathered from ForeverDungeonJournal's PvP
  data, by Exehn.
- The bundled fonts (`Media/Fonts`) are under the SIL Open Font License.
- The chat's emoji (`Media/Emoji`) are from [Twemoji](https://github.com/jdecked/twemoji). Graphics © Twitter, Inc and
  other contributors, licensed under [CC-BY 4.0](https://creativecommons.org/licenses/by/4.0/).

## License
WatchX is © Rikerud, all rights reserved. Don't copy or reuse its code, graphics or sounds without asking. The
libraries, fonts, emoji and rare data above keep their own terms. See [LICENSE](LICENSE).

## Support
Like WatchX? [Buy me a coffee](https://buymeacoffee.com/rikerud) ☕
