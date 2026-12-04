WatchX – Made by Rikerud
========================

A PvP addon for World of Warcraft: Forever, with a rare scan like unitscan. /wx

NOTE: WatchX is in active development. Not everything has been fully tested in game yet
(the rare scan least of all), so bugs can happen. Report them at
https://github.com/nintox/WatchX/issues

PVP
- Enemies: the enemy players around you – who has you targeted, who went into Stealth
  (with a warning card). Click a row to target.
- Kill on sight (players and guilds), class / healer / KOS icons on nameplates.
- WANTED bounties shared with your guild and friends: a reward for one kill or per kill,
  claimed by themselves, paid by mail with one click, announced in guild chat if you like.
- Tell your party / guild: a chat line when you spot a stealther, KOS or WANTED player (or every enemy).
- Sounds of your choice for Stealth, Kill on sight, WANTED, a new enemy nearby and bounty news.
- History of everyone you've met, and an avoid list.
- PvP planner (/wx plan): what your rank gear costs, what you have, what's missing, and how many
  battlegrounds that is – learned from your own games. A small bar shows your rank and the BGs left.

GUILD
- Your guild on the map, like OpenMap: guild members who run WatchX as dots in their class colour on
  the world map and minimap, and you on theirs (not in dungeons, raids or battlegrounds). /wx guild
  Share my position (on to start): off, you're hidden and still see them. /wx guild hide / show
- Who's online on the map: a button on the world map lists your guild and friends online with
  WatchX, with their zone, and a search. Click a name: the map turns to them (their dot pulses).
  A click beside the list closes it. /wx online

ALERTS
- Phone alerts within a second (ntfy and/or Discord, with a screenshot): an enemy player,
  a rare up, attacked while idle. A warning 5 minutes before an AFK logout.

RARE SCAN (like unitscan)
- 428 rares to pick from (from Questie's data), your own names, respawn timers, map spots.

LEVELING
- XP bar, XP boosts (rested, XP food, sleeping bag, campfire, Camp Benefits), eating & drinking timer,
  buff warnings, rebuff icons (click to cast the buff you're missing).
- New spell ranks: learned a new rank? WatchX asks "Frostbolt Rank 5 > Rank 6?" for the spells on your
  bars – Yes puts it there, No keeps that rank (remembered). A rank 1 you keep next to the highest
  stays as it is. /wx spells
- Health & power bar mid-screen with the regen ticks and the 5-second rule, combo points under it or on top,
  one colour for all if you like (/wx res);
  the words on all bars in a font from a list – the game's, nine that come with WatchX, your other addons' (/wx font).
  faded or hidden out of a fight if you like. Profiles (one per character),
  export / import of everything (/wx export).
- Mages: a teleports & portals button, and a portal seller (/wx sell): who wants a portal, from chat –
  your price whispered, an invite, one click casts the portal – never to the town you're in; a sound when someone
  invites you or joins your group. A ledger (/wx sell log): who's waiting,
  who paid, who got a portal and didn't, every trade.
- Look: Forever's gold, Classic Era's silver or Dark – and with Dark the whole game dark too (/wx dark):
  the game's bars, unit frames, minimap, chat, bags and windows grey; icons and colours keep theirs.
- Move the game's windows (switch it on: settings, or /wx windows): drag Character, Talents,
  Legacy, the quest log, a vendor … by the title where you like; they stay.
  Shift-right-click one, or /wx snapback: back.
- Sizes: + / - in the settings (SIZE), or /wx size 150 for every bar at once.
- Settings: WatchX's own window (/wx settings), with pages for General, PvP and Leveling.

INSTALL
1. CurseForge app: search for WatchX. Or by hand: put the "WatchX" folder in
   World of Warcraft/_forever_/Interface/AddOns/
2. Start the game. The "How it works" guide opens by itself the first time.
   /wx opens the panel.

PHONE ALERTS (one-time setup)
1. Get the free "ntfy" app, tap + and pick a secret topic name (or use a Discord webhook).
2. In game: /wx (the settings). Paste ntfy.sh/<your-topic> and/or the Discord webhook
   and press "Save & reload".
3. Download WatchX-Bridge.zip from  https://github.com/nintox/WatchX/releases
   Unzip it anywhere and double-click (it asks: 1 phone alerts, 2 cloud sync, 3 both, 4 remove):
     Mac:      Install (Mac).command
               (if your Mac says it can't be opened: System Settings > Privacy & Security,
                scroll down, "Open Anyway" – on macOS 14 and older: right-click > Open)
     Windows:  Install (Windows).bat
               (SmartScreen: "More info" > "Run anyway")
   It finds the game by itself (or asks you for the _forever_ folder), copies itself to
   Mac ~/Library/Application Support/WatchX or Windows %LOCALAPPDATA%\WatchX, runs invisibly
   in the background and starts by itself on startup. Addon updates don't touch it.
   It only uses what ships with Mac/Windows, so there is nothing else to install.
4. Press "Send test" in the panel.

HOW IT WORKS
WoW addons can't use the internet. When something happens, WatchX takes a screenshot with a
small black-and-white code block in the top-left corner; the bridge sees the new picture,
reads the code and sends the alert. Your own screenshots are never sent. WatchX's pictures
are kept in Screenshots/WatchX (the newest 30).

Remove the bridge: double-click "Uninstall" (in the zip, or in the folder it copied itself to).
Log: Mac ~/Library/Logs/WatchX-bridge.log, Windows %LOCALAPPDATA%\WatchX-bridge.log
In game: /wx log
