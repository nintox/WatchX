# Journal: each dungeon run (its time, the gold and items looted, what they fetch, XP, deaths), one per copy of the
# dungeon; how many this hour of the 5 (all your characters); every change of your gold, put down to what it was; each
# trade with who, the gold and the items; the window's three views; its settings.
import sys
from harness import load, errors, ui_source

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NOW = 1765400000          -- (a Wednesday)
time = function() return NOW end
date = function(fmt, t) return os.date(fmt, t or NOW) end
MONEY, INSIDE, INST = 100000, false, { "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 }
GetMoney = function() return MONEY end
IsInInstance = function() if INSIDE then return true, INST[2] end return false, "none" end
GetInstanceInfo = function() return unpack(INST) end
XP, XPMAX, LVL = 1000, 20000, 20
UnitXP = function() return XP end; UnitXPMax = function() return XPMAX end; UnitLevel = function() return LVL end
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
INSTANCE_RESET_SUCCESS = "%s has been reset."
ERR_TRADE_COMPLETE = "Trade complete."
PRICE = { [2041] = 1250, [6261] = 4, [5191] = 3311 }
QUAL = { [2041] = 2, [6261] = 0, [5191] = 3 }
GetItemInfo = function(id) return "Item" .. id, nil, QUAL[id], 20, 20, "Weapon", "", 1, "", 1, PRICE[id] end
C_Item.GetItemInfo = GetItemInfo
C_Item.GetItemQualityByID = function(id) return QUAL[id] end
GUID = nil
UnitGUID = function(u) if u == "target" then return GUID end return "Player-1-0001" end
-- real hooks for the game's functions WatchX hooks
hooksecurefunc = function(t, name, fn)
    if type(t) == "string" then t, name, fn = _G, t, name end
    local o = t[name]; t[name] = function(...) local r = { o(...) }; fn(...); return unpack(r) end
end
RepairAllItems = function() end
TakeInboxMoney = function(i) end
AutoLootMailItem = function(i) end
MAIL = { [1] = { nil, nil, "Alliance Auction House", "Auction successful: Linen Cloth", 10000 }, [2] = { nil, nil, "Bob Smith", "for you", 5000 } }
GetInboxHeaderInfo = function(i) return unpack(MAIL[i]) end
SAID = {}
local add = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m, ...) SAID[#SAID + 1] = tostring(m) end
function said() local s = table.concat(SAID, "\n"); SAID = {} return s end
function money(c) MONEY = MONEY + c; fire("PLAYER_MONEY") end
function go(inside) INSIDE = inside; fire("ZONE_CHANGED_NEW_AREA") end
J = NS.Journal
J.hooked = nil
function ME() return J.Me() end
fire("PLAYER_ENTERING_WORLD")
''')
check(ev('J ~= nil and ME() ~= nil'), "the journal: one for this character")
check(ev('NS.KEEP_KEYS.journal') is True, "…kept through Start over, out of the profiles")

# a dungeon: in, loot, XP, a death, out
ex('said(); go(true)')
check(ev('#ME().runs') == 1 and ev('ME().runs[1].n') == "The Deadmines" and ev('J.run == ME().runs[1]'), "into the Deadmines: a run")
s = ev('said()')
check("dungeon 1 of 5 this hour" in s and "1 in 24 hours" in s, "…a line: dungeon 1 of 5 this hour, 1 in 24 hours (%s)" % s)
ex('fire("LOOT_OPENED"); money(5000); fire("LOOT_CLOSED")')
check(ev('ME().runs[1].g') == 5000, "gold looted: in the run (5000)")
ex('fire("CHAT_MSG_MONEY", "Your share of the loot is 12 Copper."); money(12)')
check(ev('ME().runs[1].g') == 5012, "…your share of a group's loot too")
ex('fire("CHAT_MSG_LOOT", "You receive loot: |cff1eff00|Hitem:2041::::::::20:::::|h[Tunic of Westfall]|h|r.")')
ex('fire("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:6261::::::::20:::::|h[Rough Dye]|h|rx3.")')
ex('fire("CHAT_MSG_LOOT", "Bob receives loot: |cff0070dd|Hitem:5191::::::::20:::::|h[Cruel Barb]|h|r.")')
check(ev('#ME().runs[1].items') == 2 and ev('ME().runs[1].items[2].n') == 3, "items you loot: in the run (2; someone else's not)")
check(ev('(J.Worth(ME().runs[1]))') == 1250 + 12, "…what they fetch at a vendor (1262)")
ex('XP = 3000; fire("PLAYER_XP_UPDATE"); XP = 19000; fire("PLAYER_XP_UPDATE"); LVL = 21; XP = 500; XPMAX = 22000; fire("PLAYER_XP_UPDATE")')
check(ev('ME().runs[1].xp') == 2000 + 16000 + 1000 + 500, "XP: in the run, a level up too (%s)" % ev('ME().runs[1].xp'))
ex('fire("PLAYER_DEAD")')
check(ev('ME().runs[1].dead') == 1, "a death: counted")
ex('GUID = "Creature-0-5250-36-1111-639-0000ABCD"; fire("PLAYER_TARGET_CHANGED")')
check(ev('ME().runs[1].z') == 1111, "a mob: which copy of the dungeon (1111)")
ex('said(); NOW = NOW + 1500; go(false)')
s = ev('said()')
check(ev('ME().runs[1].e') == ev('NOW') and ev('J.run') is None, "out: the run done")
check("The Deadmines" in s and "25m 00s" in s and "looted" in s and "items worth" in s and "1 green" in s and "XP" in s and "1 death" in s,
      "…a line: its time, the gold, what the items fetch, XP, the death (%s)" % s)

# back in: the same copy (a corpse run) – the same run; another copy – a new one
ex('NOW = NOW + 300; GUID = nil; said(); go(true)')
check(ev('#ME().runs') == 1 and ev('J.run == ME().runs[1]') and ev('ME().runs[1].e') is None, "back in the same one: the same run")
check("of 5" not in ev('said()'), "…not counted again")
ex('GUID = "Creature-0-5250-36-1111-639-0000ABCE"; fire("PLAYER_TARGET_CHANGED"); fire("LOOT_OPENED"); money(700); fire("LOOT_CLOSED")')
check(ev('ME().runs[1].g') == 5712 and ev('ME().runs[1].out') == 300, "…its mobs the same copy: it goes on (700 more; 5 min out of it, not in its time)")
check(ev('J.Length(ME().runs[1])') == 1500, "…its time: in it only (25 min)")
ex('NOW = NOW + 600; go(false); NOW = NOW + 120; GUID = nil; said(); go(true); fire("LOOT_OPENED"); money(300); fire("LOOT_CLOSED")')
check(ev('#ME().runs') == 1, "back in again: the same run, until a mob says otherwise")
ex('GUID = "Creature-0-5250-36-2222-639-0000AAAA"; fire("PLAYER_TARGET_CHANGED")')
check(ev('#ME().runs') == 2 and ev('ME().runs[2].z') == 2222 and ev('ME().runs[2].g') == 300 and ev('ME().runs[1].g') == 5712,
      "another copy (reset by your leader): a new run from when you came in, the gold since in it (%s / %s)" % (ev('ME().runs[1].g'), ev('ME().runs[2].g')))
check(ev('ME().runs[1].e') == ev('NOW') - 120 and ev('J.run == ME().runs[2]'), "…the old one ends when you left it")
check("dungeon 2 of 5 this hour" in ev('said()'), "…counted: 2 of 5")
# reset: the next time in, a new run
ex('NOW = NOW + 60; go(false); fire("CHAT_MSG_SYSTEM", "The Deadmines has been reset."); NOW = NOW + 60; said(); go(true)')
check(ev('#ME().runs') == 3 and "3 of 5" in ev('said()'), "reset (you lead): the next time in, a new run – 3 of 5")
# an hour, all characters
ex('NOW = NOW + 60; go(false)')
ex('NS.db.journal["Alt-Realm"] = { runs = { { n = "Wailing Caverns", t = NOW - 1000, e = NOW - 500, g = 0, xp = 0, dead = 0, items = {} } }, money = 250000 }')
ex('INST = { "Wailing Caverns", "party", 1, "Normal", 5, 0, false, 43 }; NOW = NOW + 60; said(); go(true)')
s = ev('said()')
check("5 of 5" in s and "The next one is free at" in s, "the 5th this hour (one on another character): said, and when the next is free (%s)" % s)
n, free = ev('J.Hour()')
check(n == 5 and free == ev('ME().runs[1].t') + 3600, "…the hour counts all your characters; free when the oldest is an hour old")
ex('NOW = J.run.t + 3500')
check(ev('(J.Hour())') == 1, "an hour on: only the one you're in")
check(ev('(J.Day24())') == 5, "…24 hours: all five, on all your characters")
ex('NS.db.journal["Alt-Realm"].runs[2] = { n = "Razorfen Kraal", t = NOW - 90000, e = NOW - 89000, g = 400, xp = 10, dead = 0, items = {} }')
n24, g24, xp24 = ev('J.Day24()')
check(n24 == 5, "…one 25 hours ago: not counted (%s)" % n24)
ex('NS.db.journal["Alt-Realm"].runs[2].t = NOW - 7200')
n24, g24, xp24 = ev('J.Day24()')
check(n24 == 6 and g24 >= 400 and xp24 >= 10, "…2 hours ago on another character: counted, its gold and XP too")
ex('table.remove(NS.db.journal["Alt-Realm"].runs, 2)')
ex('go(false)')
# a raid counts, a battleground doesn't
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; INSIDE = true; IsInInstance = function() if INSIDE then return true, "pvp" end return false, "none" end; n0 = #ME().runs; go(true)')
check(ev('#ME().runs') == ev('n0') and ev('J.run') is None, "a battleground: not a run")
ex('IsInInstance = function() if INSIDE then return true, INST[2] end return false, "none" end; go(false)')

# gold: what each change was
ex('NOW = NOW + 86400; NS.Journal.money = MONEY')
def booked(side, k):
    return ev('(function() local d = ME().days[date("%%Y-%%m-%%d", NOW)] return d and d.%s.%s end)()' % (side, k))
ex('fire("MERCHANT_SHOW"); money(300)')
check(booked("i", "vendor") == 300, "a vendor open, gold in: sold to vendors")
ex('money(-120)')
check(booked("o", "vendor") == 120, "…gold out: bought from vendors")
ex('RepairAllItems(); money(-450); fire("MERCHANT_CLOSED")')
check(booked("o", "repair") == 450, "Repair all: repairs")
ex('money(15)')
check(booked("i", "vendor") == 315, "…a moment after the vendor's shut: still the vendor's")
ex('tick(3); money(-5)')
check(booked("o", "other") == 5, "nothing open: other")
ex('fire("MAIL_SHOW"); TakeInboxMoney(1); money(10000)')
check(booked("i", "ah") == 10000, "the mail: an auction's gold – the auction house")
ex('tick(4); TakeInboxMoney(2); money(5000)')
check(booked("i", "mail") == 5000 and ev('ME().log[#ME().log].x') == "Bob Smith", "…someone's gold: mail, from whom")
ex('tick(4); money(-30); fire("MAIL_CLOSED")')
check(booked("o", "mail") == 30, "…postage: mail out")
ex('tick(3); fire("AUCTION_HOUSE_SHOW"); money(-200); fire("AUCTION_HOUSE_CLOSED")')
check(booked("o", "ah") == 200, "the auction house: a deposit or a bid")
ex('tick(3); fire("QUEST_TURNED_IN", 123, 1000, 800); money(800)')
check(booked("i", "quest") == 800, "a quest handed in: quests")
ex('tick(4); fire("QUEST_COMPLETE"); money(450); fire("QUEST_FINISHED")')
check(booked("i", "quest") == 1250, "…its reward page open (the gold before the game says it's handed in): quests too")
ex('tick(4); fire("TAXIMAP_OPENED"); money(-95); fire("TAXIMAP_CLOSED")')
check(booked("o", "flight") == 95, "a flight")
ex('tick(3); Enum = Enum or {}; Enum.PlayerInteractionType = { Trainer = 7 }; fire("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", 7); money(-1000); fire("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", 7)')
check(booked("o", "training") == 1000, "a trainer (the game's newer event): training")
ex('tick(3); n0 = #ME().log; money(-1); money(-1)')
check(ev('#ME().log') == ev('n0') + 1 and ev('ME().log[#ME().log].c') == -2 and ev('ME().log[#ME().log].n') == 2, "the same kind a moment apart: one line")

# a trade: who, the gold and items each way
ex(r'''
UnitName = function(u) if u == "player" then return "Rikerud", nil end if u == "NPC" then return "Bob", "Smith" end end
GetTargetTradeMoney = function() return 20000 end; GetPlayerTradeMoney = function() return 0 end
GetTradeTargetItemInfo = function(i) if i == 1 then return "Linen Cloth", 1, 20 end end
GetTradeTargetItemLink = function(i) if i == 1 then return "|cffffffff|Hitem:2589::::::::20:::::|h[Linen Cloth]|h|r" end end
GetTradePlayerItemInfo = function(i) if i == 1 then return "Tunic of Westfall", 1, 1 end end
GetTradePlayerItemLink = function(i) if i == 1 then return "|cff1eff00|Hitem:2041::::::::20:::::|h[Tunic of Westfall]|h|r" end end
fire("TRADE_SHOW"); fire("TRADE_ACCEPT_UPDATE", 1, 1)
fire("UI_INFO_MESSAGE", 0, "Trade complete."); money(20000); fire("TRADE_CLOSED")
''')
t = 'ME().trades[#ME().trades]'
check(ev(t + '.w') == "Bob Smith" and ev(t + '.gi') == 20000 and ev(t + '.ii[1].n') == 20 and ev(t + '.io[1].id') == 2041,
      "a trade: with Bob Smith, 2g in, 20 Linen Cloth in, the tunic out")
check(booked("i", "trade") == 20000 and ev('ME().log[#ME().log].k') == "trade" and ev('ME().log[#ME().log].x') == "Bob Smith", "…its gold: trades, with whom")
ex('tick(4); fire("TRADE_SHOW"); fire("TRADE_CLOSED"); n0 = #ME().trades')
check(ev('#ME().trades') == ev('n0'), "a trade called off: nothing")
# the game's own order: the window shuts first, "Trade complete." a moment after (the window emptied before it shut)
ex(r"""
tick(4); n0 = #ME().trades
GetTargetTradeMoney = function() return 0 end; GetPlayerTradeMoney = function() return 5000 end
fire("TRADE_SHOW"); fire("TRADE_MONEY_CHANGED"); fire("TRADE_ACCEPT_UPDATE", 1, 1)
GetPlayerTradeMoney = function() return 0 end; GetTradeTargetItemInfo = function() end; GetTradePlayerItemInfo = function() end
fire("TRADE_PLAYER_ITEM_CHANGED", 1); fire("TRADE_CLOSED")
fire("UI_INFO_MESSAGE", 0, "Trade complete.")
""")
check(ev('#ME().trades') == ev('n0') + 1 and ev(t + '.go') == 5000 and ev(t + '.ii[1].n') == 20,
      "'Trade complete.' after the window shut: still kept, as it was when both said yes (%s)" % ev(t + '.go'))
ex('tick(10); n0 = #ME().trades; fire("UI_INFO_MESSAGE", 0, "Trade complete.")')
check(ev('#ME().trades') == ev('n0'), "…the message long after: no second one")

# the window
ex('J.Show("runs")')
check(ev('WatchXJournal:IsShown()') and ev('WatchXJournal.views.runs:IsShown()'), "/wx journal: the window, Dungeons")
check("of 5" in str(ev('WatchXJournal.views.runs.tiles.hour.value:GetText()')), "…this hour up top, a tile (%s)" % ev('WatchXJournal.views.runs.tiles.hour.value:GetText()'))
check(ev('WatchXJournal.views.runs.tiles.next.value:GetText()') and ev('WatchXJournal.views.runs.tiles.day.label:GetText()') == "LAST 24 HOURS", "…the next one free, the last 24 hours")
check(ev('WatchXJournal.views.runs.tiles.day.value:GetText()') == "%d runs" % ev('(J.Day24())'), "…how many in 24 hours, all your characters (%s)" % ev('WatchXJournal.views.runs.tiles.day.value:GetText()'))
ex('local r = NS.db.journal["Alt-Realm"].runs; r[#r + 1] = { n = "Razorfen Kraal", t = time() - 3600, e = time() - 3000, g = 12345, xp = 900, dead = 0, items = {} }; J.Paint()')
check(ev('WatchXJournal.views.runs.tiles.day.value:GetText()') == "%s" % ("1 run" if ev('(J.Day24())') == 1 else "%d runs" % ev('(J.Day24())'))
      and "XP" in str(ev('WatchXJournal.views.runs.tiles.day.sub:GetText()')), "…one an hour ago on another character: counted, its gold and XP under (%s · %s)"
      % (ev('WatchXJournal.views.runs.tiles.day.value:GetText()'), ev('WatchXJournal.views.runs.tiles.day.sub:GetText()')))
ex('local r = NS.db.journal["Alt-Realm"].runs; r[#r] = nil; J.Paint()')
names = [str(ev('WatchXJournal.views.runs.rows[%d].c[1]:GetText()' % i)) for i in range(1, 5) if ev('WatchXJournal.views.runs.rows[%d]:IsShown()' % i)]
check(len(names) == 4 and "Wailing Caverns" in names[0] and "The Deadmines" in names[-1], "…the runs, newest first (%s)" % names)
ex('local r = WatchXJournal.views.runs.rows[4]; TIP = nil; NS.Kit.Tip = function(o, title, ...) TIP = { title, ... } end; r:GetScript("OnEnter")(r)')
tip = " | ".join(str(x) for x in ev('TIP').values())
check("Tunic of Westfall" in tip and "grey" in tip and "Deaths: 1" in tip, "…point at one: its items, the greys, deaths (%s)" % tip[:200])
check(ev('(J.PerHour({ t = 1000, e = 4600, g = 36000, items = {} }))') == 36000 and ev('select(2, J.PerHour({ t = 1000, e = 2800, g = 10000, items = { { v = 5000, n = 2, q = 2 } } }))') == 40000,
      "gold an hour in a run: looted, and with its items' worth")
check(ev('J.PerHour({ t = 1000, e = 1200, g = 500, items = {} })') is None, "…under 5 minutes in it: too soon to say")
ex('local r = WatchXJournal.views.runs.rows[1]; r.data = { n = "Scholomance", t = time() - 3600, e = time(), g = 36000, items = {}, xp = 0, dead = 0 }; TIP = nil; r:GetScript("OnEnter")(r)')
tip = " | ".join(str(x) for x in ev('TIP').values())
check("an hour" in tip and "In all" in tip, "…point at one: its gold an hour, in all with the items (%s)" % tip[:220])
ex('J.run = { n = "Scholomance", t = time() - 1800, g = 50000, items = {} }; J.Paint()')
check("an hour" in str(ev('WatchXJournal.views.runs.tiles.now.sub:GetText()')), "…in one now: its gold an hour in the NOW IN tile (%s)" % ev('WatchXJournal.views.runs.tiles.now.sub:GetText()'))
ex('J.run = nil; J.Paint()')
ex('J.Show("gold")')
check(ev('WatchXJournal.views.gold:IsShown()') and not ev('WatchXJournal.views.runs:IsShown()'), "Gold: its view")
G = "WatchXJournal.views.gold"
def side(k):
    return [str(ev('%s.%s[%d].label:GetText()' % (G, k, i))) for i in range(1, 7) if ev('%s.%s[%d]:IsShown()' % (G, k, i))]
ins, outs = " | ".join(side("inn")), " | ".join(side("out"))
check(all(x in ins for x in ("Trades", "Auction house", "Sold to vendors", "Quests")), "…in today, by kind (%s)" % ins)
check("(" not in ins and "(" not in outs, "…short: no brackets – the panel says in or out")
check(all(x in outs for x in ("Repairs", "Flights", "Training", "Bought from vendors")), "…out today, by kind (%s)" % outs)
check("%" in ins and ev(G + '.inn[1].icon:GetTexture()') and ev(G + '.inn[1].bar:GetWidth()') > 1, "…each with its icon, its share and a bar of it")
check(ev(G + '.inn[1].bar:GetWidth()') >= ev(G + '.inn[2].bar:GetWidth()') and ev(G + '.inn[1].amount:GetText()'), "…the most first, its amount")
tot = int(str(ev(G + '.inSide.total:GetText()')).rstrip("c"))
want = "%dc" % (tot - tot % 100 if tot >= 10000 else tot)
check(ev(G + '.tiles["in"].value:GetText()') == want, "…its total on top; the IN tile the same, short: no copper by gold (%s, %s)" % (tot, ev(G + '.tiles["in"].value:GetText()')))
ex('local v = WatchXJournal.views.gold.tiles.now.value; v.GetStringWidth = function() return 999 end; v.SetFontObject = function(self, f) self.font = f end; J.Paint()')
check(ev(G + '.tiles.now.value.font == NS.FontObj("GameFontHighlight")'), "…a number too wide for its tile: a size smaller, never cut short with dots")
ex('local v = WatchXJournal.views.gold.tiles.now.value; v.GetStringWidth = function() return 40 end; J.Paint()')
check(ev(G + '.tiles.now.value.font == NS.FontObj("GameFontHighlightLarge")'), "…one that fits: big")
check(ev(G + '.tiles.net.value:GetText()') and "all characters" in str(ev(G + '.tiles.now.sub:GetText()')), "…the net, your gold on all characters")
check("most:" in str(ev(G + '.tiles["in"].sub:GetText()')), "…where the most came from (%s)" % ev(G + '.tiles["in"].sub:GetText()'))
check(ev(G + '.rows[1]:IsShown()') and "Trades" in str(ev(G + '.rows[1].c[2]:GetText()')) and "Achievement" in str(ev(G + '.rows[1].icon:GetTexture()')), "…the latest first, with its icon")
ex('J.period = "yesterday"; J.Paint()')
check(not ev(G + '.inn[1]:IsShown()') or "Looted" in str(ev(G + '.inn[1].label:GetText()')),
      "yesterday: the dungeon's loot only")
ex('J.Show("trades")')
check(ev('WatchXJournal.views.trades.rows[1]:IsShown()') and ev('WatchXJournal.views.trades.rows[1].c[2]:GetText()') == "Bob Smith", "Trades: each one, with whom")
check("Bob Smith" in str(ev('WatchXJournal.views.trades.tiles.last.sub:GetText()')) and ev('WatchXJournal.views.trades.tiles.count.value:GetText()'), "…up top: how many, the last one")
ex('SlashCmdList.WATCHX("gold")')
check(ev('WatchXJournal:IsShown()') and ev('J.view') == "gold", "/wx gold: the window on Gold")
ex('SlashCmdList.WATCHX("gold")')
check(not ev('WatchXJournal:IsShown()'), "…again: shut")
ex('local r = WatchXJournal.views.runs.rows[1]; J.Show("runs")')

# off
ex('NS.db.journalGold = false; n0 = #ME().log; money(-77)')
check(ev('#ME().log') == ev('n0'), "Gold ledger off: nothing put down")
ex('NS.db.journalGold = nil; NS.db.journalRuns = false; INST = { "Shadowfang Keep", "party", 1, "Normal", 5, 0, false, 33 }; n0 = #ME().runs; go(true)')
check(ev('#ME().runs') == ev('n0') and ev('J.run') is None, "Dungeon journal off: no run")
ex('go(false); NS.db.journalRuns = nil')

# settings, setup guide, What's new
ex('NS.OpenWindow("journal")')
check(ev('NS.SettingsShown()') == "journal" and ev('WatchXJournalOptions:IsShown()'), "Settings > Journal: its page")
labels = [str(f.GetText(f)) for f in ev('(function() local t = {} for _, f in ipairs(FRAMES) do if f.__kind == "FontString" and type(f.__text) == "string" then t[#t + 1] = f end end return t end)()').values()]
for want in ("Dungeon journal", "…dungeons this hour", "…run summary", "Gold ledger"):
    check(want in labels, "…a switch: " + want)
check(ev('(function() for _, e in ipairs(NS.TITLE_BTNS) do if e.key == "journal" then return true end end end)()'), "a button for it in the Enemies list's title, to pick")
src = ui_source()
check('Tick("Dungeon and gold journal"' in src, "a tick in the setup guide")
check('{ "Journal: your dungeon runs",' in src and '{ "Journal: every copper in and out",' in src, "…and What's new")

# who was with you in a run: your group as you came in, and one who joined later
ex(r"""
IsInRaid = function() return false end
GROUPN = 2
GetNumGroupMembers = function() return GROUPN end
UnitIsUnit = function(a, b) return a == b end
UnitName = function(u) if u == "player" then return "Rikerud" elseif u == "party1" then return "Tanky", nil
    elseif u == "party2" then return "Healz", "Other" elseif u == "party3" then return "Late", nil end end
UnitClass = function(u) local c = ({ party1 = "WARRIOR", party2 = "PRIEST", party3 = "MAGE" })[u] or "ROGUE" return c, c end
go(false); tick(4000); INST = { "Scholomance", "party", 1, "Normal", 5, 0, false, 289 }; go(true)
""")
check(ev('J.run ~= nil and J.run.n') == "Scholomance" and list(ev('J.run.who or {}').values()) == ["Tanky|WARRIOR", "Healz-Other|PRIEST"],
      "a run: who was with you as you came in (%s)" % list(ev('J.run and J.run.who or {}').values()))
ex('GROUPN = 3; fire("GROUP_ROSTER_UPDATE"); fire("GROUP_ROSTER_UPDATE")')
check(list(ev('J.run.who').values()) == ["Tanky|WARRIOR", "Healz-Other|PRIEST", "Late|MAGE"], "…one who joined later too, each once")
ex('J.Show("runs"); local r = WatchXJournal.views.runs.rows[1]; r.data = J.run; TIP = nil; NS.Kit.Tip = function(o, title, ...) TIP = { title, ... } end; r:GetScript("OnEnter")(r)')
tip = " | ".join(str(x) for x in ev('TIP').values())
check("With " in tip and "Tanky" in tip and "Healz-Other" in tip, "…point at the run: who was with you (%s)" % tip[-160:])
ex('go(false)')

# battlegrounds kept with the city you queued in for their name: their marks say which; without, not known
ex(r"""
local me = ME()
me.bgs = { { t = time() - 900, bg = "Stormwind City", mark = "WSG", marks = 3, won = true },
    { t = time() - 600, bg = "Stormwind City", won = true }, { t = time() - 300, bg = "Arathi Basin", won = false,
    team = { "Healbot|PRIEST" }, foes = { "Orcy|WARRIOR", "Late|MAGE" } } }
me.bgNames = nil
L = J.BGs()
""")
check([ev('L[1].bg'), ev('L[2].bg'), ev('L[3].bg')] == ["Warsong Gulch", None, "Arathi Basin"],
      "old games named for the city you queued in: their marks say which, without any not known (%s)" % [ev('L[1].bg'), ev('L[2].bg'), ev('L[3].bg')])
ex('J.Show("bgs"); local r = WatchXJournal.views.bgs.rows[1]; TIP = nil; r:GetScript("OnEnter")(r)')
tip = " | ".join(str(x) for x in ev('TIP').values())
check("Your team" in tip and "Healbot" in tip and "Against you" in tip and "Orcy" in tip, "…point at a game: your team and theirs (%s)" % tip[-160:])
check(str(ev('WatchXJournal.views.bgs.rows[2].c[1]:GetText()')) == "Battleground", "…one not known: Battleground")

errs = errors(ev)
check(not errs, "no Lua errors " + str(errs[:2]))
print("journal:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
