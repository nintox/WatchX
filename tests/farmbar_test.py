# The farm bar (FarmBar.lua): by itself in a dungeon, 15 minutes after it, /wx farm anywhere; only loot counts (coins and
# the items' vendor price), that an hour, the dungeons this hour with a clock at 5, kept over a reload.
import sys
from harness import load, errors
lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
ex(r'''
NOW = 1765400000
time = function() return NOW end
date = function(fmt, t) return os.date(fmt, t or NOW) end
MONEY, INSIDE, INST = 100000, false, { "The Deadmines", "party", 1, "Normal", 5, 0, false, 36 }
GetMoney = function() return MONEY end
IsInInstance = function() if INSIDE then return true, INST[2] end return false, "none" end
GetInstanceInfo = function() return unpack(INST) end
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
GetItemInfo = function(id) return "Item" .. id, nil, 1, 20, 20, "Weapon", "", 1, "", 1, 1000 end
C_Item.GetItemInfo = GetItemInfo
F, J = NS.Farm, NS.Journal
function money(c, loot) if loot then fire("CHAT_MSG_MONEY", "You loot") else J.lootUntil = nil end MONEY = MONEY + c; fire("PLAYER_MONEY") end
function loot(s) fire("CHAT_MSG_LOOT", s) end
function go(inside) INSIDE = inside; fire("ZONE_CHANGED_NEW_AREA") end
function later(s) NOW = NOW + s; F.Check() end
function text() return (WatchXFarm.text:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
function up() return WatchXFarm ~= nil and WatchXFarm:IsShown() end
CHATLINES = CHATLINES or {}
fire("PLAYER_ENTERING_WORLD")
''')
check(not ev('up()'), "out in the world: no bar")
ex('go(true)')
check(ev('up()'), "into a dungeon: it shows by itself")
ex('money(5000, true); loot("You receive loot: |cffffffff|Hitem:11::|h[Cloth]|h|rx3."); loot("You receive item: |cffffffff|Hitem:12::|h[Bread]|h|r.")')
check(ev('F.Now().g') == 5000 and ev('(F.Items(F.Now()))') == 3000, "coins and 3 items at a vendor's price; what's pushed to you isn't loot")
check("–/h" in str(ev('text()')) and "80s" in str(ev('text()')), "too early for an hour's worth: " + str(ev('text()')))
ex('for i = 1, 3 do later(600) end')
check("1g 60s 00c/h" in str(ev('text()')) and "30m" in str(ev('text()')) and "1/5" in str(ev('text()')), "half an hour: twice that an hour: " + str(ev('text()')))
ex('go(false); money(3000)')
check(ev('up()') and ev('F.Now().g') == 5000, "out to a vendor: still there, what you sell not counted twice")
ex('later(600); go(true); later(600)')
check(ev('F.Now().g') == 5000, "back in within 15 minutes: the same count")
# five this hour
ex('local me = J.Me(); me.runs = {}; for i = 1, 5 do me.runs[i] = { n = "X", id = i, t = NOW - 3600 + 648 + i, e = NOW - 10 } end; later(6)')
check("5/5 10:4" in str(ev('text()')), "5 of 5: a clock to the next one: " + str(ev('text()')))
ex('go(false); later(500)')
check(ev('up()'), "8 minutes out: still there")
ex('later(500)')
check(not ev('up()') and ev('F.Now()') is None, "15 minutes out: gone")
# by hand
ex('SlashCmdList.WATCHX("farm"); later(7000)')
check(not ev('up()') and ev('F.Now()') is None, "a clock that jumped two hours (logged out): over")
ex('SlashCmdList.WATCHX("farm"); for i = 1, 5 do later(600) end')
check(ev('up()') and ev('F.Now().hand'), "/wx farm in the world: there until you stop it")
ex('money(2000, true)')
check(ev('F.Now().g') == 2000, "loot out in the world counts too")
ex('SlashCmdList.WATCHX("farm")')
check(not ev('up()'), "/wx farm again: stopped")
# stopped in a dungeon: not back by itself till the next time in; the switch
ex('go(true)')
check(ev('up()'), "the next dungeon: by itself")
ex('F.Stop(true); later(5)')
check(not ev('up()'), "stopped in it: stays away")
ex('go(false); NS.db.farmBar = false; go(true)')
check(not ev('up()'), "switched off: not by itself")
ex('go(false); NS.db.farmBar = nil; NS.StartMove(); tick(0.3)')
check(ev('up()'), "unlocked: an example to place it by")
ex('NS.StopMove(); tick(0.3)')
check(not ev('up()'), "locked: gone")
check(ev('NS.MOVE_MENUS.WatchXFarm ~= nil'), "unlocked, right-click: its menu")
check(len(errors(ev)) == 0, "no Lua errors " + str(errors(ev)[:1])[:300])
print("farm bar:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
