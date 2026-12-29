WatchX, made by Rikerud
=======================

An all-round PvP addon for World of Warcraft: Forever. WatchX shows you the enemy players around
you and what they're up to, gives you a full set of bars for the fight, keeps track of your honour
and rank, and shares what you see with your guild and friends. It also helps with questing,
leveling, chat, gear and bags. Type /wx to open it.

WatchX is in active development, so bugs can happen. Please report them at
https://github.com/nintox/WatchX/issues

KNOW YOUR ENEMY
- Enemies list. Every enemy player around you, who targets you, who went into stealth, who heals.
- Warning cards with sounds for KOS and WANTED players, stealth and sap.
- Nameplate icons for class, healers, KOS, potions, stances, cooldowns and buffs like Ice Block.
- Enemy cooldowns. A bar of what they've used, like Ice Block, Blind or Kick, until it's back.
- Player cards, who killed you (/wx death) and dispels.

IN THE FIGHT
- Health and power mid-screen, with the regen tick and the 5-second rule.
- Cast bar, swing and wand timer, shield, range to your target and red action buttons out of range.
- Class procs, cooldown and trinket ready, and buffs others give you, like Innervate.
- Combo points, combat text with icons (/wx flow), killing blow and a low health warning.
- Gear and trinkets. A gear bar, gear sets, a trinket queue and riding gear on a mount.

YOUR RANK
- PvP planner (/wx plan). Your rank gear, what it costs, the battlegrounds left and the weekly
  Field of Honor quest. A small bar shows your rank and the battlegrounds left.
- Killboard, and your own page (/wx me).

WITH YOUR GUILD AND FRIENDS
- Kill on sight for players and whole guilds, shared with your guild and friends.
- WANTED bounties. Gold on a player's head, claimed by the kill and paid at the mailbox.
- KOS and WANTED players on the map, and a chat line when you spot one.
- Your guild on the map (/wx guild), and who's online with WatchX (/wx online).
- Avoid and Good lists.

ALERTS
- Phone alerts within a second, with a screenshot, to ntfy or Discord. For an enemy player, a rare,
  or an attack while you're AFK. A warning 5 minutes before an AFK logout.
- Rare scan. 428 rares to pick from, your own names, respawn timers and spots on the map.

LEVELING AND EVERYDAY
- XP bar, quest log by zone, XP boosts, rebuff icons, buff warnings and an eating and drinking timer.
- New spell ranks put on your bars for you (/wx spells), and ranged mobs marked (/wx ranged).
- Journal of your dungeon runs and gold (/wx journal, /wx gold).
- Farm bar with what you loot and how much an hour (/wx farm).
- Legacy guide with every challenge and the easiest ones to get next (/wx legacy).
- Chat window for whispers, guild, group and friends (/wx w).
- Restock at vendors (/wx restock), the game's windows and bags where you put them, gear sets in
  your bags, minimap buttons in one, and clear view.
- Mages get a teleports and portals button and a portal seller (/wx sell). Rogues get poisons
  restocked and Pick Lock on a right-click.

MAKE IT YOURS
- The setup guide opens on your first login (/wx setup). A new install has everything off, so you
  only get what you tick.
- One settings window with a search box (/wx). Unlock bars to drag and size anything.
- Gold, silver, Slate or Dark looks. Profiles for each character, export and import (/wx export),
  and cloud sync through the bridge.

INSTALL
1. In the CurseForge app, search for WatchX. Or by hand, put the "WatchX" folder in
   World of Warcraft/_forever_/Interface/AddOns/
2. Start the game. The setup guide opens by itself the first time, and /wx opens the settings.

PHONE ALERTS AND CLOUD SYNC (optional, one-time setup)
1. Get the free "ntfy" app, tap + and pick a secret topic name. A Discord webhook works too.
2. In game, open /wx and go to Alerts & scan. Paste ntfy.sh/<your-topic> or the Discord webhook
   and press "Save & reload".
3. Download WatchX-Bridge.zip from https://github.com/nintox/WatchX/releases
   Unzip it anywhere and double-click the installer. It asks for 1 phone alerts, 2 cloud sync,
   3 both or 4 remove.
     Mac:      Install (Mac).command
               If your Mac says it can't be opened, go to System Settings > Privacy & Security,
               scroll down and press "Open Anyway". On macOS 14 and older, right-click > Open.
     Windows:  Install (Windows).bat
               If SmartScreen stops it, press "More info" and then "Run anyway".
   It finds the game by itself, or asks you for the _forever_ folder. It copies itself to
   ~/Library/Application Support/WatchX on a Mac or %LOCALAPPDATA%\WatchX on Windows, runs
   in the background and starts by itself with your computer. Addon updates don't touch it.
   It only uses what comes with Mac or Windows, so there is nothing else to install.
4. Press "Send test" in the settings.

HOW IT WORKS
WoW addons can't use the internet. When something happens, WatchX takes a screenshot with a
small black and white code block in the top left corner. The bridge sees the new picture, reads
the code and sends the alert. Your own screenshots are never sent. WatchX's pictures are kept
in Screenshots/WatchX (the newest 30).

To remove the bridge, double-click "Uninstall" in the zip or in the folder it copied itself to.
Its log is at ~/Library/Logs/WatchX-bridge.log on a Mac and %LOCALAPPDATA%\WatchX-bridge.log on
Windows. In game, type /wx log.
