# Rebuff icons in a battleground: the game hides your buffs from addons the whole game there, and a read leaves out
# what it hides (seen in game: Arcane Intellect and Ice Armor up, their icons asking for them). So there the icons go
# by what WatchX saw before you came in and the buffs on your list you cast since (the game tells your own casts),
# not by the read alone. A death takes them all. One cast on a friend isn't on you, one with an enemy targeted is. A
# cast the game won't name, right after a click on an icon, a press on your bars or a /cast: that spell. One given by
# someone else: its combat text. Out again: the reads as before.
import sys
from harness import load, errors

lua, ex, ev = load(r'''
local nohook = hooksecurefunc
hooksecurefunc = function(a, b, c)   -- (the two WatchX looks at: really after the game's own)
  if (a == "UseAction" or a == "CastSpellByName") and _G[a] then local o = _G[a]; _G[a] = function(...) o(...); b(...) end
  elseif type(a) == "table" and b == "CastSpellBookItem" then local o = a[b]; a[b] = function(...) o(...); c(...) end
  else return nohook(a, b, c) end
end
UseAction = function(slot, unit) end
CastSpellByName = function(n, unit) end
BOOK = {}
C_SpellBook = { CastSpellBookItem = function(slot, bank, self) end, GetSpellBookItemName = function(slot, bank) return BOOK[slot] end }
ACTIONS, MACROS = {}, {}
GetActionInfo = function(slot) local a = ACTIONS[slot]; if a then return a[1], a[2] end end
GetMacroSpell = function(id) return MACROS[id] end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
UnitClass = function(u) return "Mage", "MAGE" end
KNOWN = { ["Ice Armor"] = 101, ["Arcane Intellect"] = 103 }
IDS = { [101] = "Ice Armor", [103] = "Arcane Intellect" }
C_Spell.GetSpellInfo = function(n) if KNOWN[n] then return { name = n, iconID = KNOWN[n] } end end
C_Spell.GetSpellTexture = function(n) return KNOWN[n] end
C_Spell.GetSpellName = function(id) return IDS[id] or ("Spell" .. tostring(id)) end
GetSpellInfo = function(n) if KNOWN[n] then return n end return IDS[n] end
HIDDEN = false
C_Secrets = C_Secrets or {}
C_Secrets.ShouldAurasBeSecret = function() return HIDDEN end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
DEAD = false
UnitIsDeadOrGhost = function(u) return u == "player" and DEAD end
INST = 0
function A(name) INST = INST + 1; return { name = name, spellId = KNOWN[name] or 1, auraInstanceID = INST, expirationTime = T + 1500, duration = 1800, applications = 0 } end
function VIS(b) while b do if not b:IsShown() then return false end b = b:GetParent() end return true end
function shown() local t = {} for _, b in ipairs(WatchXRebuff and WatchXRebuff.icons or {}) do if VIS(b) then t[#t + 1] = b.line end end return table.concat(t, ",") end
function CAST(id, to, n) local g = "Cast-3-1-0-1-" .. id .. "-000" .. n
  fire("UNIT_SPELLCAST_SENT", "player", to, g, id); fire("UNIT_SPELLCAST_SUCCEEDED", "player", g, id) end
AURAS = { A("Arcane Intellect"), A("Ice Armor") }
NS.AddRebuff("Ice Armor"); NS.AddRebuff("Arcane Intellect")
tick(1, 0.5)
''')
check(ev('shown()') == "", "out in the world, both up: no icons (%s)" % ev('shown()'))

# into a battleground: the read now leaves your buffs out, only one the game doesn't hide comes through
ex('INSIDE = "pvp"; HIDDEN = true; AURAS = { A("Preparation") }; fire("PLAYER_ENTERING_WORLD"); NS.auraGen = (NS.auraGen or 0) + 1; tick(12, 0.5)')
check(ev('shown()') == "", "in a battleground with both up, the read hiding them: no icons asking for them (%s)" % ev('shown()'))

# you die: both gone
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "after you die there: both icons (%s)" % ev('shown()'))

# Ice Armor cast: its icon goes
ex('CAST(101, "", 1); tick(1, 0.5)')
check(ev('shown()') == "Arcane Intellect", "Ice Armor cast: its icon goes, Arcane Intellect still asked for (%s)" % ev('shown()'))

# Arcane Intellect cast on a friend (your target): not on you
ex('''TGT = { "Friendly Mage", assist = true }
local oN = UnitName
UnitName = function(u) if u == "target" then if TGT then return TGT[1] end return nil end return oN(u) end
UnitCanAssist = function(a, u) return u == "target" and TGT ~= nil and TGT.assist == true end
CAST(103, "Friendly Mage", 2); tick(1, 0.5)''')
check(ev('shown()') == "Arcane Intellect", "Arcane Intellect cast on a friend: still asked for (%s)" % ev('shown()'))

# …with an enemy targeted: the game names them, but the buff went on you
ex('TGT = { "Vexmora", assist = false }; CAST(103, "Vexmora", 3); tick(1, 0.5)')
check(ev('shown()') == "", "Arcane Intellect cast with an enemy targeted: on you, no icons (%s)" % ev('shown()'))
ex('TGT = nil')

# a spell not on the list: nothing looked at
ex('CALLS = 0; local o = NS.RefreshRebuff; NS.RefreshRebuff = function(...) CALLS = CALLS + 1 return o(...) end; CAST(116, "", 4); tick(0.6, 0.1)')
check(ev('CALLS') == 0, "a spell not on your list (Frostbolt): the icons not looked at for it (%s)" % ev('CALLS'))

# the game won't name a cast (hidden): after a click on an icon, that icon's spell; no click, nothing
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
ex('''function HIDDENCAST() local g, id = {}, {}; SECRET[g] = true; SECRET[id] = true
  fire("UNIT_SPELLCAST_SENT", "player", nil, g, id); fire("UNIT_SPELLCAST_SUCCEEDED", "player", g, id) end
HIDDENCAST(); tick(1, 0.5)''')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "a cast the game won't name, no click: both still asked for (%s)" % ev('shown()'))
ex('''for _, b in ipairs(WatchXRebuff.icons) do if b.line == "Arcane Intellect" then b:GetScript("PostClick")(b, "LeftButton") end end
tick(0.3, 0.1); HIDDENCAST(); tick(1, 0.5)''')
check(ev('shown()') == "Ice Armor", "…right after a click on Arcane Intellect's icon: that one goes (%s)" % ev('shown()'))
ex('CAST(101, "", 5); tick(1, 0.5)')
check(ev('shown()') == "", "…and Ice Armor cast: no icons (%s)" % ev('shown()'))

# the game hides even whose cast it is (seen in game: Arcane Intellect cast from the bar, its icon still asking):
# what you pressed on your bars, a macro's spell, a /cast – not one on a friend you aim at
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
ex('''function SECRETCAST() local u, g, id = {}, {}, {}; SECRET[u] = true; SECRET[g] = true; SECRET[id] = true
  fire("UNIT_SPELLCAST_SENT", u, nil, g, id); fire("UNIT_SPELLCAST_SUCCEEDED", u, g, id) end
SECRETCAST(); tick(1, 0.5)''')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "a cast hidden down to whose it is, nothing pressed: both still asked for (%s)" % ev('shown()'))
ex('''ACTIONS[7] = { "spell", 10157 }; IDS[10157] = "Arcane Intellect"
TGT = { "Friendly Mage", assist = true }; UseAction(7); tick(0.3, 0.1); SECRETCAST(); tick(1, 0.5)''')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "…Arcane Intellect pressed on your bar with a friend targeted: on them, still asked for (%s)" % ev('shown()'))
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("rebuff why")')
check("s ago: Arcane Intellect (the button you pressed), cast on a friend, so not on you." in "\n".join(str(ev('PRINTS[%d]' % i)) for i in range(1, int(ev('#PRINTS')) + 1)),
      "/wx rebuff why: the one cast on a friend")
ex('TGT = nil; UseAction(7); tick(0.3, 0.1); SECRETCAST(); tick(1, 0.5)')
check(ev('shown()') == "Ice Armor", "…pressed on your bar, no friend targeted: that one goes (%s)" % ev('shown()'))
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
ex('ACTIONS[8] = { "macro", 3 }; MACROS[3] = 101; UseAction(8); tick(0.3, 0.1); SECRETCAST(); tick(1, 0.5)')
check(ev('shown()') == "Arcane Intellect", "…a macro on your bar casting Ice Armor: that one goes (%s)" % ev('shown()'))
ex('CastSpellByName("Arcane Intellect(Rank 5)"); tick(0.3, 0.1); SECRETCAST(); tick(1, 0.5)')
check(ev('shown()') == "", "…a /cast of Arcane Intellect: no icons (%s)" % ev('shown()'))

# a click in the spellbook: its own call
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
ex('BOOK[12] = "Arcane Intellect"; C_SpellBook.CastSpellBookItem(12, 0); tick(0.3, 0.1); SECRETCAST(); tick(1, 0.5)')
check(ev('shown()') == "Ice Armor", "Arcane Intellect clicked in the spellbook: that one goes (%s)" % ev('shown()'))
# /wx rebuff why: your last casts there, and what each came to
ex('SECRETCAST(); tick(1, 0.5); PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("rebuff why")')
why = "\n".join(str(ev('PRINTS[%d]' % i)) for i in range(1, int(ev('#PRINTS')) + 1))
check("s ago: A spell the game didn't name, with nothing pressed just before." in why, "/wx rebuff why: a cast the game didn't name, nothing pressed")
check("s ago: Arcane Intellect (the button you pressed), counted as on you." in why, "…the one pressed in the spellbook, counted")
ex('IDS[103] = "Arcane Intellect"; CAST(103, "", 9); tick(1, 0.5); PRINTS = {}; SlashCmdList.WATCHX("rebuff why")')
why = "\n".join(str(ev('PRINTS[%d]' % i)) for i in range(1, int(ev('#PRINTS')) + 1))
check("s ago: Arcane Intellect (the game named it), counted as on you." in why, "…one the game named")

# given by someone else: the game's combat text names a buff that came on you
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
ex('GetCurrentCombatTextEventInfo = function() return "Arcane Intellect" end; fire("COMBAT_TEXT_UPDATE", "AURA_START"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor", "Arcane Intellect given by another mage, its combat text: that one goes (%s)" % ev('shown()'))
ex('CAST(101, "", 6); tick(1, 0.5)')
# another mage's Arcane Brilliance over yours (seen in game: a 2 hour one given in a battleground, the icon asking for
# Intellect): your Arcane Intellect ends, theirs counts as it
ex('GetCurrentCombatTextEventInfo = function() return "Arcane Intellect" end; fire("COMBAT_TEXT_UPDATE", "AURA_END"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Arcane Intellect", "your Arcane Intellect ends: its icon (%s)" % ev('shown()'))
ex('GetCurrentCombatTextEventInfo = function() return "Arcane Brilliance" end; fire("COMBAT_TEXT_UPDATE", "AURA_START"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "", "…another mage's Arcane Brilliance came on you: counts as it, no icons (%s)" % ev('shown()'))
ex('GetCurrentCombatTextEventInfo = function() local s = {}; SECRET[s] = true; return s end; fire("COMBAT_TEXT_UPDATE", "AURA_START"); tick(0.5, 0.1)')
ex('PRINTS = {}; SlashCmdList.WATCHX("rebuff why")')
why = "\n".join(str(ev('PRINTS[%d]' % i)) for i in range(1, int(ev('#PRINTS')) + 1))
check("The game's combat text named 2 buffs coming on you here and hid 1." in why, "/wx rebuff why: how many buffs the combat text named and hid (%s)" % why[-200:])
# your own Arcane Brilliance on a friend in your group: on you too
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
ex('IDS[104] = "Arcane Brilliance"; TGT = { "Friendly Mage", assist = true }; CAST(104, "Friendly Mage", 7); tick(1, 0.5); TGT = nil')
check(ev('shown()') == "Ice Armor", "your Arcane Brilliance cast on a friend: on you too, Intellect's icon goes (%s)" % ev('shown()'))
ex('CAST(101, "", 8); tick(1, 0.5)')

# out of the battleground: the reads count again – Ice Armor fades, the game says so: its icon
ex('INSIDE = "none"; HIDDEN = false; AURAS = { A("Arcane Intellect") }; fire("PLAYER_ENTERING_WORLD"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "", "out again: both still on (%s)" % ev('shown()'))
ex('GetCurrentCombatTextEventInfo = function() return "Ice Armor" end; fire("COMBAT_TEXT_UPDATE", "AURA_END"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor", "…Ice Armor fades, not in the read: its icon (%s)" % ev('shown()'))

news = open(__import__("harness").ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.27"')[0]
check("/wx rebuff why lists your last casts there" in news, "What's new under 2.52.28")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("rebuff bg:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
