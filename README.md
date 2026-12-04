<img src="Media/logo.png" width="128" alt="WatchX logo">

# WatchX

A PvP addon for World of Warcraft: Forever, with a rare scan. `/wx`

> **Note:** WatchX is in active development. Not everything has been fully tested in game yet – the rare scan
> least of all – so bugs can happen. Please report them on
> [GitHub Issues](https://github.com/nintox/WatchX/issues).

## Getting started

The first time you log in, a **setup guide** opens: a page for each part of WatchX – a picture, what it does, how to
use it, and ticks to switch it on or off. Skip it and the Enemies list is on, the rare scan off. Again any time:
**Setup guide** at the top of the settings, or `/wx setup`.

After an update, **What's new** shows once when you log in: a line for each new part, with a Show button.
Again any time: **What's new** at the top of the settings, or `/wx new`.

**Profiles**: all of WatchX's settings and bars are kept in a profile, and each character has its own (made the first
time it logs in, as a copy of the settings then). **Profile** at the top of the settings: **Copy** another one into
yours – the same settings and bars, then change what you like – use one on more characters (shared), make a new one
(a copy of this one, or from scratch: WatchX's own settings), or right-click one to delete it. They're saved with the
rest of WatchX, so the cloud sync takes them to your other PCs. Not in a profile, the same for all: what WatchX gathers
(Enemies, KOS, bounties, logs), your phone links and the alert profiles. A new install puts the bars round the middle
of the screen, ready to play.

## PvP

- **Enemies** – the enemy players around you, newest first: who has you targeted, who went into Stealth or
  Vanish (with a warning card – also when the game hides the spell: their nameplate gone right after it), level,
  class, guild. Click a row to target. `/wx cards` shows the KOS, WANTED and stealth cards and what was seen. Its
  title has buttons – the PvP planner, the Killboard and your page unless you pick others (right-click one: KOS,
  Wanted, Post a bounty, your last death, Who's online, Unlock bars …), and the settings, always at the right end –
  or ping and fps, if you like.
  Right-click its title (or the settings gear at its right end): Unlock bars, to move them all (right-click it again then: its menu, with Settings…).
- **Kill on sight** – players and whole guilds; they get a red card and a skull on their nameplate.
- **On the map** – a KOS or WANTED player seen by you, your guild or friends gets a pin on the world map and
  minimap where they were last seen, fading for 10, 20 or 30 minutes (you pick); while someone keeps seeing them it
  stays. Hover a player in the lists: last seen (by whom, where), lately and where they usually are.
- **Killing blow** – a big KILLING BLOW mid-screen when you land the last hit on an enemy player (yours only).
- **Dispels** – a line mid-screen when you (or your pet) dispel something – what went and off whom – and when an
  enemy dispels a buff off you (Dispel Magic, Purge, Devour Magic, Shield Slam …) and who it was. No combat log on
  Forever, so it's read from which aura just went and who cast at that moment; a shield a hit broke doesn't count.
  `/wx dispel` shows both; `/wx dispel why` tells what it saw lately.
- **Killboard** (the Enemies window > Killboard, or the crown in the list's title, `/wx standings`) – every kill on an enemy player by you, your guild or friends,
  and every time one kills one of you, shared like KOS. You, your guild and your friends ranked by KOS kills, then
  bounties: KOS kills, bounties and gold, killed by KOS, top KOS target, GAMER #1; click one for their card, the
  latest under it.
- **PvP planner** (`/wx plan`) – your rank gear, planned: every piece for your class and side (the Premier set, its
  epic seals, the rank rewards, the Rank 14 weapons you can use), what each costs in Honor and marks, what you have,
  what's still missing – and how many battlegrounds that is, from the Honor and Rank Points your own last 20 gave.
  The marks as have / need (hover: which pieces take them, how many wins or games). What quests, the weekly Field of
  Honor and kills bring outside battlegrounds, by quest. Your rank, the weekly cap, what to buy next; a line after
  each battleground; a small bar with your rank and the battlegrounds left (click it). Tick only what you want.
  Ctrl-click a piece to try it on (a heading: the whole set).
- **Who killed you** – killed by a player: the others on you too, and how much of the damage each dealt (from the
  game's damage meter): "62% · with Kari 30%" in the Killboard, your page and theirs. `/wx death` – the last one.
- **Player cards** – click an enemy in any list: KOS (who added them, when) and bounty, last seen (by whom, where), lately, usual places,
  who they've killed and who's killed them, and their whole history. Right-click: the quick menu.
- **Me** – your own tab: kills, killing blows, deaths, KOS kills, bounties won / posted / owed, your lists, the
  cards you got, and everything in time (`/wx me`).
- **WANTED bounties** – put gold on a player's head, shared with your guild and friends who run WatchX. A
  reward for one kill or per kill (e.g. 1g a kill, up to 10). Kills are claimed by themselves; at a mailbox one
  button pays all you owe, and it can be announced in guild chat.
- **Tell your party / guild / friends** – a line in party or guild chat, or a whisper to the friends you list, when
  you spot a stealther, a KOS or WANTED player (or every enemy): who, level, class, guild, reward and where (zone and
  coordinates). Each of the three has its own ticks. Once a minute per player; not twice when a friend's WatchX said
  it first. The Enemies window remembers where you last saw each player, and a new bounty says it in guild chat.
- **Cooldown ready** – one of your cooldowns back: its icon mid-screen, growing in and fading, its name under it.
  `/wx pulse`
- **Cast bar** (off unless switched on) – your casts and channels: the spell's icon (its size yours),
  name, "1.2 / 2.5", and your latency in red at the end – cast the next one there. Hides the game's own. `/wx cast`
- **Styles** – the cast bar: Blizzard (the game's new cast bar, its flash when done), Solid, Flat, Matte, Shiny, or
  glowing (Glow, Ember, Frost, Arcane, Fel, Holy), heating up as it runs; the shield bar glowing too, as it's eaten.
- **Font on the bars** – one for all of WatchX's bars (health & power, cast bar, swing, shield), from a list where each
  is written in itself: the game's own (Arial Narrow as on its player frame – the normal –, WoW text, Morpheus, Skurri
  and the others this client has), nine that come with WatchX (PT Sans Narrow, Fira Sans Condensed, Barlow Condensed,
  Saira Condensed, Rajdhani, Titillium, Russo One, Bebas Neue, Cinzel – SIL Open Font License, Media/Fonts) and the
  fonts your other addons share through LibSharedMedia. Font, under Look on each bar's page · `/wx font <name>`.
- **Look** – WoW Forever's gold, the old Classic Era UI's silver (silver edges, cool black), or Dark (near black, thin
  grey edges, light headings): settings, Look, or
  the setup guide's first page. With Dark, the whole game dark too (`/wx dark`): the game's own action bars, unit
  frames, cast bars, minimap, chat, bags, quest tracker and windows in its grey, like a dark-mode addon – icons,
  portraits, health and mana, class and item colours, parchment, maps and pictures keep theirs. Off puts the game's
  colours back at once; `/wx dark here` tells what it made of the frame under your mouse.
- **Move the game's windows** (off unless switched on: settings, or `/wx windows`) – drag the game's own windows
  by their title where you like: Character, Spellbook & Talents, Legacy, the map & quest log, Professions, Social,
  the quest giver, a vendor, the trainer, mail, the bank … They stay there, after a reload too. Shift-right-click
  one: back where the game had it; **Snap back** in the settings or `/wx snapback`: all of them. A window with spell
  buttons can't move in a fight, the map not while it's full screen. One won't move? `/wx windows here` with the
  mouse over it. With another window mover loaded, WatchX leaves the windows to it.
- **Sounds** – pick your own for Stealth, Kill on sight, WANTED, a new enemy nearby, bounty news and dispels (or off).
- **Nameplate icons** – class, proven healers and KOS over enemy players; the potions they drink (Free Action,
  Invulnerability, Swiftness …, add your own, choose which come first) while they last, and a warrior's stance
  (Battle, Defensive, Berserker) – in the Enemies list too; the cooldowns they use (Blind, Vanish, Ice Block, trinket …,
  any spell with a cooldown) until they're back. `/wx plates test` shows where they go. Rogues and druids: your combo
  points under your target's nameplate, in your own colours, glowing as they charge – moving down under the game's
  cast bar while your target casts, so the cast is never covered; or above its name, and up / down, left / right by
  hand (Settings › Combo points – each click shows them on your target). The class icon sits left of the health bar, so the
  row above is free for all that.
- **Enemy cooldowns** – a bar of the cooldowns enemy players have used (Ice Block, Divine Shield, Blind, Kick, Psychic
  Scream …), each with its time until it's back, the soonest first, their name over it in their class colour. Forever
  hides their casts from addons, so WatchX reads the marks they leave: a buff on them (in a fight too), a stun, fear or
  silence on you (the one enemy of that class in sight, else the class alone), an interrupt on you (the game says who),
  a debuff on your group. Not seen: what leaves no mark (a Kick on someone else, Blink, the PvP trinket). Only enemies
  in sight (and the last 10 s), or everyone's; icon size, how many in a row, at most: Settings > Enemy cooldowns.
  Unlock bars to move it, the wheel for its size · `/wx cds` a test, `/wx cds on|off`.
- **Range to your target** – a small box on top of the target frame, or wherever you put it: your reach (Melee, In
  range, Out of range, about how many yards – worked out from your own spells' ranges; addons can't read the distance)
  and theirs, with a player's class in front (can they hit you: melee – longer for a Tauren, an elite, a boss, ~3 yd
  more while you both run – a warrior's Charge / Intercept, a hunter's shots and dead zone, a caster's spells; it
  hitting you, or going quiet, or being busy with your pet) – for kiting after a Frost Nova. On a friendly player:
  whether your heals and buffs reach them (the exact yards in your group). `/wx range demo` shows every case,
  `/wx range attach` / `free` places it, `/wx range` shows what the game answers.
- **Shield** – how much your shields still soak up (Power Word: Shield, Ice Barrier, Mana Shield, Sacrifice, Fire /
  Frost / Shadow Ward, protection potions): a bar that drains as they're hit; a Fire Ward or a potion with it is a thin
  line under it in its colour, the bar saying both ("448 +523"), or text if you like. Its icon framed like the bar,
  the time left on it with a dark sweep; it pulses as it runs out. Gone, it stays empty with the cooldown on its
  icon till you can cast it again. Segments for a dashed look (the lines too). `/wx shield` to test, `/wx shield why` for what the game says.
- **Class procs** – a glowing icon (Forever's gold edge) for each proc that's up, stacks on it: Forever's full list for
  every class (Overpower, Revenge, Riposte, Missile Barrage, Fingers of Frost, Freeze → Ice Lance, Clearcasting, Shadow
  Trance …) plus any buff you add yourself (by name or spell ID, on you or on your target). Tick each on or off, send it
  to spot 1 or spot 2 (two places you put yourself), and pick how they line up: out from the middle, right, left, down
  or up, in turn or newest first, or one at a time; size and spacing too. In a fight too: the game shows them itself in
  its own aura groups, close together, stacks and time left on them. General > Class procs. `/wx procs` to test.
- **The Enemies window** (click the list's title) – everyone you've met: kills, deaths, last seen, notes, guilds.
- **Avoid list** – friendly players you don't want to play with: right-click them (their frame, the target, a name in
  chat) – Avoid; tooltip, group warning, a mark in chat.
- **KOS shared** – your KOS list goes to your guild and friends who run WatchX, and theirs to you ("KOS from Bob");
  one you take off stays off. Low health: a quiet pulsing icon under 20 % and 10 % (`/wx hp`).

## Alerts

- **Phone alerts** within a second, with a screenshot, through [ntfy](https://ntfy.sh) and/or Discord: an
  enemy player, a rare up, attacked while idle or AFK.
- **AFK logout warning** 5 minutes before, and a note when you've been logged out.

## Guild

- **Your guild on the map**: guild members who run WatchX are dots in their class colour on your world
  map (the zone and its continent, their name under the dot) and minimap; hover for level, class and zone. You show on
  theirs the same way – only to your guild, never from inside a dungeon, raid or battleground. Members of your group
  keep the game's own dot. One switch for both ways (Settings > Guild on the map, or the WatchX button on the world
  map): off, you're on nobody's map and see nobody. **Share my position** (on to start) is just your own spot: off,
  you're on nobody's map and still see theirs. `/wx guild` – who's sharing now · `/wx guild hide` / `show`.
- **Who's online on the map** – a button beside WatchX's on the world map: everyone in your guild and on your friends
  list who's online and runs WatchX, with level and zone; a search at the top finds a name or a zone, and a click beside
  the list closes it. Click a name and the map turns to them – their dot pulses if they share their spot; otherwise the
  game only says the zone, so you get that zone. Right-click: whisper. `/wx online` – the same list in the chat.

## Rare scan

- A catalogue of 428 rares (from Questie's data), your own names, spawn alerts with a big target button,
  respawn timers and spots on the map. Prince Nazjak (Tidal Charm) is built in.

## Leveling and more

- An XP bar with rested and quest XP, XP boosts (rested, XP food, sleeping bag, campfire and tent – its list also has what you throw on the fire, like Pouch of Violet Dust), and what a camp gave you (Camp Benefits).
- An eating & drinking timer: time left, where your health / mana ends, a tick for each gain.
- New spell ranks: after you learn a new rank (it waits till you close the trainer) and once after you log in, WatchX
  looks at the spells on your action bars and asks "Frostbolt Rank 5 › Rank 6?" – Yes puts the new rank on those
  buttons (same place, same key), No keeps that rank and is remembered (per character; Settings > Spell ranks lists
  them, to be asked again). A lower rank you keep next to the highest (a Frostbolt rank 1 for its slow) is left alone;
  with several ranks of a spell and none the highest, only the highest of them is offered. Macros are not touched,
  nothing changes in a fight. `/wx spells` – look now, `/wx spells why` – what it sees, spell by spell.
- A health & power bar mid-screen (off unless you switch it on): your health and mana (energy, rage), a white spark
  to the next regen tick and a blue one for the 5-second rule after you spend mana; combo points under it (or on top)
  for rogues and druids, each point its own colour or one for all (Settings › Your class › Combo points); while you cast, what the spell will cost lit on the mana bar; your shields on the health bar if you
  like, like Blizzard's (a striped field after your health); while you eat or drink, how far it takes you. When: in a fight and when you're
  not full, only in a fight, always but faded out of a fight (how faded: yours), or always. Placed, sized and styled like the other bars. `/wx res` – a test.
- Druids: your mana in bear and cat form – a small bar of its own while a form shows rage or energy, in the Health &
  power bar's look (drag it with Unlock bars). On for druids; Settings > Health & power.
- A swing timer and a wand timer: thin bars mid-screen for your next melee swing (main / off hand) and your next
  wand shot (a hunter's Auto Shot), on the game's own swing times – exact. Its own settings page: width, height, size,
  colours, a gold / thin / no frame, names and seconds. The game's own swing bar is hidden while WatchX's is on (and
  put back when you switch it off). `/wx swing` shows a test, `/wx swing why` what the game sent.
- Combat text (`/wx flow`, off unless you switch it on): WatchX's own, in place of the game's (its numbers are switched
  off while this is on, and back after). Three lanes of words that rise and fade, each line with an icon: to you on the
  left (hits in red – crits big – each with what did it: the enemy's spell, a DoT's debuff, the face of the one
  hitting you, a feather for a fall; heals in green, mana / rage / energy, dodged and missed in blue), from you on the right
  (your hits on your target in white, a spell in its school's colour with its icon, crits gold and big, your heals,
  misses in grey; your pet's hits a little smaller with its face beside them, on another mob it fights too). Where your
  hits show is one of three: over your target (rising from its nameplate like the game's own, in one column – the
  newest hit at the bottom, the older ones pushed up – each icon moving with its number, crits big; a bolt's number as
  it lands, from how far your target is), in your own place (the right lane, wherever you drag it), or the game's own numbers over the
  mob, as without WatchX (they land exactly with the bolt, no icons; WatchX the rest). The Test button at the top of its settings shows
  the one you chose – on your target, or on a stand-in target if you have none
  and what you get on top (loot with the item's icon, its quality's colour, how many – and how many you
  have now; money in and out; XP and how much to the next level; reputation and where you stand; honor; skill ups; a
  new level). Crits bigger, with a pop; Text size and Crits (how much bigger) in its settings, and its Font – like the
  bars (the normal) or any font from the bars' list, each written in itself. Mana in the blue of your mana bar. Eating or drinking: each tick, with the food's or the drink's icon. After a fight: your damage, DPS and
  how long it took. Buffs and debuffs coming and going too, if you
  tick it – one cast on you again while you still have it too. Each lane moves and sizes with Unlock bars. Forever gives addons no combat log, so it's what the game says of
  you and your target (in a group: your hits only – just after your cast, your DoTs' ticks, your swings – unless you
  want everyone's) and the chat's loot, reputation, honor and skill lines. `/wx flow test` – a little of each;
  `/wx flow why` – the next hits on your target, and whether they're shown.
- Mages: right-click a "Scroll: …" in your bags to cast Comprehend Scroll on it (one click, not the spell and then the
  scroll). Not in a fight, and not while you write a letter.
- Mages: a button of its own for all your teleports and portals – click it, then the town (teleports in one row,
  portals under, your runes beside them), and Forever's Scroll of Liminal Passage to each one in your party. A macro for your bars: `/wx ports macro` (it does `/click WatchXPorts`).
  Drag it with Unlock bars; Shift-drag the list to the side of the button it should open on (above, under, left,
  right). Switch it off in Settings – the macro still works. Let it go by your action buttons: it takes their size and
  a place in their grid.
- Mages: a portal seller. **Sell portals** in the teleports list (or right-click the teleports button, `/wx sell`, or
  put Sell portals on one of the Enemies list's title buttons) and WatchX hears who wants a portal in Say,
  Yell, whispers and your channels ("WTB port to IF", "LF mage SW" – not another mage's "WTS portals"). It whispers your
  price and where you are, invites them (once per player in 5 minutes, only for a portal you know) and lists them in a
  small panel: click one and the portal is cast – your click, the game's own spell button. No town said: it asks
  where to. Never the town you're in: in Darnassus you sell Stormwind and Ironforge, in Ironforge Stormwind and
  Darnassus. A sound when someone invites you and when someone joins your group (each picked, or off, in the
  settings). After a portal, a trade with a buyer notes what they paid. A "Don't sell to" list, test mode (`/wx sell
  test`: a pretend buyer), the Rune of Portals' vendor price and your sales: Settings > Portal seller. Off after each
  login; nothing in instances.
  The ledger opens beside it while you sell (or the book on the panel, `/wx sell log`): every buyer – where to, how far
  (whispered, invited, in your group, ported) and what they paid, "ported · not paid" in red and "paid · no portal
  yet" in gold – today's portals and gold, a trade open now (a buyer or not), and What happened: every request,
  whisper, invite, portal and trade. Right-click a buyer: paid by your word.
- Liminal Passage: `/wx liminal` (or "Find someone there" under the scroll in the teleports list) – pick a town with
  an inn, or a city (Forever's own towns too: Mount Hyjal, Riverglades, Zephras Isle, Shen'dralas, Azshara, Dalaran),
  and Search: who's in its zone now (the game's /who – one a click, a few seconds apart; its Who windows stay shut,
  the group finder's too). The ones in the town itself – its inn too – come first, where they are in gold. Ask one of
  them (a whisper – yours or WatchX's, `{town}` for where to), or Ask the next: one at a time, nobody twice in half an
  hour (a whisper you write them yourself counts too). One you asked invites you: accepted (a tick). In their group,
  "Passage to …" uses your Scroll of Liminal Passage on them; Thanks & leave at the end. Replies show on their line.
  Or right-click one in your group (their frame, your target): "Liminal Passage to …" uses the scroll on them at once
  (out of a fight).
- Buff warnings before and when a buff runs out. Alert profiles (Alerts & scan) for different setups – each character
  remembers its own.
- Export / import (`/wx export`): settings, profiles, the Enemies history, KOS and bounties of all your characters
  as one text to keep or move to another PC (your phone links only if you tick it).
- Cloud sync (optional, through the bridge – choose it when you set the bridge up): pick a folder iCloud Drive,
  Dropbox, OneDrive or Google Drive keeps in step – do the same on your other computer. Your WatchX settings are sent
  up when you log out and fetched before you play (one computer at a time).
- Rebuff icons: a pulsing icon for each of your own buffs you're missing (Ice Armor, Battle Shout …) – click it to cast
  it. Per class, with quick-add suggestions and a catalogue of every class's buffs (or type a spell ID / Wowhead link); in a row or a column. Unlocked, drag an icon to place it on its own – drop it next to another and they link; size and gap for all. Where they sit, row or column and size are each character's own (an export takes them all to another PC). "Either one" lines (Dampen Magic or Amplify Magic); quiet in cities, hidden in combat if you like. Rogues: every poison in your bags, each rank shown
  with the level it needs – right-click picks one, left-click puts it on.
- Sizes: drag a bar's bottom edge while unlocked, or click + / – in the settings (SIZE), or `/wx size 150` for all.
- +Combat / -Combat on screen (red / green) as a fight starts and ends, if you like (PvP > Enemies list).
- Settings in WatchX's own window (`/wx settings`, or Options > AddOns > WatchX): General, PvP (Enemies list,
  Nameplates, KOS & bounties, Avoid list) and Leveling pages. Alert profiles (Camping, Leveling, PvP …) for what you
  watch and how you're alerted; Export / import of everything at the top. A search box on top of the pages' list: a
  word or two ("combo colour", "sound") and every place it's in shows – click one, and its page opens there, the line
  lit up (`/wx find <words>` too).

## Install

- **CurseForge app:** search for *WatchX*.
- **By hand:** download the addon zip from [Releases](https://github.com/nintox/WatchX/releases) and put the
  `WatchX` folder in `World of Warcraft/_forever_/Interface/AddOns/`.

## Phone alerts (optional)

WoW addons can't use the internet, so a small helper (the *bridge*) sends the alerts.
Download **WatchX-Bridge.zip** from [Releases](https://github.com/nintox/WatchX/releases), unzip it and
double-click `Install (Mac).command` or `Install (Windows).bat` and choose: 1 phone alerts, 2 cloud sync, 3 both (4
removes it). It finds the game by itself, copies itself out of the game folder (so addon updates don't touch it) and
starts with your computer. Nothing else to install.

Then in game: `/wx` → paste your ntfy link and/or Discord webhook → *Save & reload* → *Send test*.

## Credits

The rare catalogue (`Data/Rares.lua`) is generated from the [Questie](https://github.com/Questie/Questie) database for WoW Forever – thanks to everyone who builds it.

The PvP planner's gear list (`Data/PvPGear.lua`: item IDs and prices) was gathered from ForeverDungeonJournal's PvP data (by Exehn).

## Support

Like WatchX? [Buy me a coffee](https://buymeacoffee.com/rikerud) ☕
