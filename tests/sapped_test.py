# Sapped: a rogue already in stealth is never shown by the game (no nameplate, no combat log on Forever) – his Sap on
# you is the first word of him. The stealth card ("Sapped!"), its sound and a chat line with the rogues seen lately;
# when the game says who (a unit for him), his own card. Once per Sap; nothing with the Enemies list off.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.nearby = true; NS.db.stealthWarn = true
ENEMY = { nameplate1 = { "Riot", "ROGUE" }, nameplate2 = { "Brute", "WARRIOR" } }
local oN, oC, oE, oP, oA, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], "Shadow" end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitLevel = function() return 52 end
SOUNDS = {}
PlaySound = function(id) SOUNDS[#SOUNDS + 1] = id return true end
PlaySoundFile = function(f) SOUNDS[#SOUNDS + 1] = f return true end
function sap(id, src, name) fire("UNIT_AURA", "player", { addedAuras = { { name = name or "Sap", spellId = id, isHarmful = true, isHelpful = false, auraInstanceID = 9, sourceUnit = src } } }) end
function said() local t = {} for _, l in ipairs(CHATLINES) do if tostring(l):find("Sapped") then t[#t + 1] = l end end return table.concat(t, " / ") end
function card() return WatchXStealthToast and WatchXStealthToast:IsShown() and WatchXStealthToast.head:GetText() or "" end
''')
# a rogue seen a minute ago, gone since (stealthed far off)
ex('local o = C_Spell.GetSpellName; C_Spell.GetSpellName = function(id) if id == 2379 then return "Speed" end return o(id) end')
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-1", 2379); tick(1.2); ENEMY.nameplate1 = nil; fire("NAME_PLATE_UNIT_REMOVED", "nameplate1"); tick(60, 1)')
check(ev('(function() for k, e in pairs(NS.nearby) do if e.class == "ROGUE" then return true end end end)()'), "a rogue in the Enemies list (seen a minute ago)")
ex('CHATLINES = {}; SOUNDS = {}; sap(11297, nil)')
check(ev("card()") == "Sapped!", "Sapped by one unseen: the card – " + str(ev('card()')))
check("Riot Shadow" in str(ev('said()')) and "1 min ago" in str(ev('said()')), "chat: the rogues seen lately – " + str(ev('said()')))
check(ev('#SOUNDS') >= 1, "its sound")
check(ev('WatchXStealthToast.player') is None, "no one to click (the game didn't say who)")
check(ev('NS.cardSeen.sapped') == 1, "counted (/wx cards)")
ex('CHATLINES = {}; sap(11297, nil)')
check(ev('said()') == "", "the same Sap told twice: once")
# another debuff: nothing
ex('tick(7, 1); CHATLINES = {}; fire("UNIT_AURA", "player", { addedAuras = { { name = "Gouge", spellId = 11286, isHarmful = true, auraInstanceID = 10 } } })')
check(ev('said()') == "", "a Gouge: not a Sap")
# the game says who: his own card, click to target him
ex('ENEMY.nameplate1 = { "Riot", "ROGUE" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); tick(1.2); CHATLINES = {}; sap(6770, "nameplate1")')
check(ev("card()") == "Stealthed player detected!" and ev('WatchXStealthToast.player and WatchXStealthToast.player.name') == "Riot Shadow",
      "from a unit the game names: his stealth card – " + str(ev('card()')))
check(ev('(function() for k, e in pairs(NS.nearby) do if e.name == "Riot Shadow" then return e.stealthHow end end end)()') == "Sap", "his row: STEALTH (Sap)")
# by name only (no spell ID readable)
ex('tick(7, 1); CHATLINES = {}; sap(nil, nil, "Sap")')
check("Sapped" in str(ev('said()')), "known by its name too")
# the Enemies list off: nothing
ex('tick(7, 1); NS.db.nearby = false; CHATLINES = {}; sap(2070, nil)')
check(ev('said()') == "", "the Enemies list off: nothing")
ex('NS.db.nearby = true')
# the stealth card off: the chat line, no card or sound
ex('tick(7, 1); if WatchXStealthToast then WatchXStealthToast:Hide() end; NS.db.stealthWarn = false; CHATLINES = {}; SOUNDS = {}; sap(2070, nil)')
check("Sapped" in str(ev('said()')) and ev("card()") == "" and ev('#SOUNDS') == 0, "stealth card off: only the chat line")

ui = open("../UI.lua", encoding="utf-8").read()
check('"Sapped: a warning"' in ui, "What's new")
check("or a rogue saps you" in ui, "the setting and the setup guide say it")
check(errors(ev) == [], "no errors: " + str(errors(ev)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
