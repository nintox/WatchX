# Gear & trinkets, the short tooltip: every stat on the item (Stamina, Intellect, Spirit, armor…), not only what it
# does. Read from the game's tooltip text, its colour codes taken off. When that text has none of them, the game's own
# numbers for the item: the main ones in the game's order, nothing twice, spell power and ratings only when no Equip:
# line says it already.
import sys
from harness import load, errors

STUBS = r'''
TIP = nil
C_TooltipInfo = { GetItemByID = function(id) return TIP end, GetInventoryItem = function(_, slot) return TIP end }
STATS = nil
C_Item = C_Item or {}
C_Item.GetItemStats = function(link) STATLINK = link return STATS end
GetInventoryItemLink = function(_, s) return "|cff0070dd|Hitem:16297::::::::60:::::|h[Dreadmist Sandals]|h|r" end
ITEM_MOD_STAMINA_SHORT = "Stamina"; ITEM_MOD_INTELLECT_SHORT = "Intellect"; ITEM_MOD_SPIRIT_SHORT = "Spirit"
ITEM_MOD_SPELL_POWER_SHORT = "Spell Power"; RESISTANCE0_NAME = "Armor"; ITEM_MOD_CRIT_RATING_SHORT = "Critical Strike"
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def stats(id, worn="nil"):
    t = ev('(function() local o = {} for i, s in ipairs(NS.Gear.Stats(%s, %s)) do o[i] = s[1] end return table.concat(o, "|") end)()' % (id, worn))
    return str(t).split("|") if t else []

# 1) the tooltip's text has the stats, but in colour codes
ex('''TIP = { lines = { { leftText = "Dreadmist Sandals" }, { leftText = "Soulbound" }, { leftText = "Feet" },
  { leftText = "|cffffffff58 Armor|r" }, { leftText = "|cffffffff+17 Stamina|r" }, { leftText = "  +7 Intellect" },
  { leftText = "|cff1eff00+10 Spirit|r" },
  { leftText = "|cff1eff00Equip: Increases damage and healing done by magical spells and effects by up to 9.|r" } } }''')
s = stats(16297)
check(s == ["58 Armor", "+17 Stamina", "+7 Intellect", "+10 Spirit"], "colour codes off: every stat (%s)" % s)
check(ev('(function() local s = NS.Gear.Stats(16297)[4] return s[2] < 0.2 and s[3] > 0.9 end)()'), "…in the colour its code gave")
ex('NS.Gear.fx = {}')
fx = ev('NS.Gear.Effects(16297)[1]')
check(fx == "Equip: Increases damage and healing done by magical spells and effects by up to 9.", "what it does, its colour code off (%s)" % fx)

# 2) the tooltip's text has no stats at all: the game's own numbers
ex('''NS.Gear.st = {}; TIP = { lines = { { leftText = "Dreadmist Sandals" }, { leftText = "58 Armor" },
  { leftText = "Equip: Increases damage and healing done by magical spells and effects by up to 9." } } }
STATS = { ITEM_MOD_SPIRIT_SHORT = 10, ITEM_MOD_STAMINA_SHORT = 17, RESISTANCE0_NAME = 58, ITEM_MOD_INTELLECT_SHORT = 7,
  ITEM_MOD_SPELL_POWER_SHORT = 9, EMPTY_SOCKET_RED = 1 }''')
s = stats(16297, 8)
check(s == ["58 Armor", "+17 Stamina", "+7 Intellect", "+10 Spirit"], "no stats in its text: the game's own, in order, armor once (%s)" % s)
check(not any("Spell Power" in x for x in s) and not any("Socket" in x or "SOCKET" in x for x in s), "…spell power not twice (its Equip: line says it), no sockets")
check(ev('STATLINK') and "Hitem:16297" in ev('STATLINK'), "…the one you wear by its link (its suffix)")

# 3) no Equip: line: spell power and ratings too
ex('''NS.Gear.st = {}; TIP = { lines = { { leftText = "Ring" } } }
STATS = { ITEM_MOD_STAMINA_SHORT = 12, ITEM_MOD_SPELL_POWER_SHORT = 20, ITEM_MOD_CRIT_RATING_SHORT = 14 }''')
s = stats(500)
check(s[0] == "+12 Stamina" and "+14 Critical Strike" in s and "+20 Spell Power" in s, "no Equip: line: the rest too (%s)" % s)

# 4) in the tooltip itself
ex('''NS.Gear.st = {}; NS.Gear.fx = {}; TIP = { lines = { { leftText = "Dreadmist Sandals" },
  { leftText = "Equip: Increases damage and healing done by magical spells and effects by up to 9." } } }
STATS = { ITEM_MOD_STAMINA_SHORT = 17, ITEM_MOD_SPIRIT_SHORT = 10, ITEM_MOD_INTELLECT_SHORT = 7 }
local o = CreateFrame("Button", nil, UIParent); o:Show(); NS.Gear.Tip(o, "ANCHOR_TOP", 16297)''')
tl = [str(ev('WatchXGearTip.fs[%d]:GetText()' % i)) for i in range(2, int(ev('#WatchXGearTip.fs')) + 1) if ev('WatchXGearTip.fs[%d]:IsShown()' % i)]
check(tl[:3] == ["+17 Stamina", "+7 Intellect", "+10 Spirit"] and tl[3].startswith("Equip:"), "the tooltip: its stats, then what it does (%s)" % tl)

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("gear stats:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
