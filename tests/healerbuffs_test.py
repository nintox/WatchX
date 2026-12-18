# Healers from their buffs. In a battleground the game hides damage and healing on the scoreboard until it ends, so
# the green + comes from the game's news of buffs (names and numbers even in a fight): one only a healing talent gives
# (Riptide, Earth Shield, Inspiration ...) marks the one who gave it, when the game says who; one only its own caster
# has (Tree of Life, Light's Grace ...) marks the one it's on. A damage talent's buff (Shadowform) says not a healer.
# The druid's party Tree of Life marks no one but the druid. Your own buffs never mark you. On the plate and in the
# battleground's Enemies list at once. /wx plates check says why in a battleground.
import sys
from harness import load, errors, ui_source

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

lua, ex, ev = load(r'''
NAMES = { [408521] = "Riptide", [974] = "Earth Shield", [15359] = "Inspiration", [33891] = "Tree of Life",
  [34123] = "Tree of Life", [31834] = "Light's Grace", [15473] = "Shadowform", [10060] = "Power Infusion" }
C_Spell.GetSpellName = function(id) return NAMES[id] or ("Spell" .. tostring(id)) end
GetSpellInfo = function(id) return NAMES[id] or ("Spell" .. tostring(id)) end
ENEMY = { nameplate1 = { "Wave", "Rider", "SHAMAN" }, nameplate2 = { "Tank", "Man", "WARRIOR" },
  nameplate3 = { "Leafy", "Tree", "DRUID" }, nameplate4 = { "Shadow", "Pal", "PRIEST" }, nameplate5 = { "Light", "Bringer", "PALADIN" },
  nameplate6 = { "Holy", "Moly", "PRIEST" } }
local oN, oC, oE, oP = UnitName, UnitClass, UnitExists, UnitIsPlayer
UnitName = function(u) if u == "target" then u = TARGET end if ENEMY[u] then return ENEMY[u][1], ENEMY[u][2] end return oN(u) end
UnitClass = function(u) if u == "target" then u = TARGET end if ENEMY[u] then return ENEMY[u][3], ENEMY[u][3] end return oC(u) end
UnitExists = function(u) if u == "target" then u = TARGET end return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) if u == "target" then u = TARGET end return ENEMY[u] ~= nil or u == "player" or oP(u) end
UnitIsUnit = function(a, b) if a == "target" then a = TARGET end if b == "target" then b = TARGET end return a == b end
UnitCanAttack = function(a, b) if b == "target" then b = TARGET end return ENEMY[b] ~= nil end
UnitIsEnemy = function(a, b) if b == "target" then b = TARGET end return ENEMY[b] ~= nil end
UnitLevel = function(u) return 60 end
UnitIsDead = function(u) return false end
INSIDE = "pvp"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
RequestBattlefieldScoreData = function() end
GetNumBattlefieldScores = function() return 0 end
PLATES = {}
C_NamePlate.GetNamePlateForUnit = function(u)
  if u == "target" then u = TARGET end
  if ENEMY[u] then PLATES[u] = PLATES[u] or CreateFrame("Frame", nil, UIParent); return PLATES[u] end
end
COMBAT = true
function InCombatLockdown() return COMBAT end
''')
ex(r'''
NS.db.nearby = true; NS.db.nearbyNoBG = false; NS.db.plateIcons = true
PF = {}
local pe = NS.PaintPlateExtras
NS.PaintPlateExtras = function(f, u, ...) PF[u] = f; return pe(f, u, ...) end
PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = tostring(m) end
fire("PLAYER_ENTERING_WORLD")
for u in pairs(ENEMY) do fire("NAME_PLATE_UNIT_ADDED", u) end; tick(0.1)
function BUFF(unit, id, src) fire("UNIT_AURA", unit, { addedAuras = { { spellId = id, name = NAMES[id], isHelpful = true,
  sourceUnit = src, auraInstanceID = math.random(1, 1e6) } } }); tick(0.1) end
''')
def heal(u): return bool(ev('PF["%s"] ~= nil and PF["%s"].heal:IsShown()' % (u, u)))
def role(k): return ev('(NS.Role("%s"))' % k)

check(not heal("nameplate1") and role("Wave-Rider") is None, "in a fight in a battleground: no one known as a healer yet")
# a Riptide on the warrior, and the game says the shaman gave it
ex('BUFF("nameplate2", 408521, "nameplate1")')
check(role("Wave-Rider") == "healer" and heal("nameplate1"), "a Riptide the shaman gave: the shaman gets the green +")
check(role("Tank-Man") is None and not heal("nameplate2"), "…the warrior it's on: no +")
check(ev('select(2, NS.Role("Wave-Rider"))') == "Riptide", "…known by it (%s)" % ev('select(2, NS.Role("Wave-Rider"))'))
# the game won't say who gave it: no one marked
ex('BUFF("nameplate2", 10060, nil)')
check(role("Tank-Man") is None, "a Power Infusion, the game won't say whose: the one it's on isn't marked")
# a healing talent's proc on the healed: its giver
ex('BUFF("nameplate4", 15359, "nameplate6")')
check(role("Holy-Moly") == "healer" and heal("nameplate6"), "an Inspiration from the priest: she gets the +")
# only its caster has it: the one it's on, even with no word of who
ex('BUFF("nameplate5", 31834, nil)')
check(role("Light-Bringer") == "healer" and heal("nameplate5"), "Light's Grace on the paladin (his own proc): the +")
ex('BUFF("nameplate3", 33891, nil)')
check(role("Leafy-Tree") == "healer" and heal("nameplate3"), "Tree of Life on the druid: the +")
# the druid's party aura of that name: not the form
ex('ENEMY.nameplate7 = { "Mage", "Friend", "MAGE" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate7"); tick(0.1)')
ex('BUFF("nameplate7", 34123, nil)')
check(role("Mage-Friend") is None, "…the Tree of Life the druid's party gets: the mage isn't marked")
# a damage talent's: not a healer
ex('BUFF("nameplate4", 15473, nil)')
check(role("Shadow-Pal") == "dps" and not heal("nameplate4"), "Shadowform on a priest: not a healer, no +")
# your own buffs never mark you
ex('BUFF("nameplate2", 974, "player")')
check(ev('NS.db.roles[UnitName("player")] == nil'), "an Earth Shield you gave: you aren't marked")
# the switch off: nothing learned
ex('NS.db.plateHealer = false; ENEMY.nameplate8 = { "Off", "Switch", "SHAMAN" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate8"); tick(0.1)')
ex('BUFF("nameplate2", 408521, "nameplate8")')
check(role("Off-Switch") is None, "the healer mark switched off: nothing learned")
ex('NS.db.plateHealer = true')
# the battleground's Enemies list: the + there too
check(ev('NS.IsHealer("Wave-Rider")') == True, "the Enemies list asks the same: the shaman is a healer there too")
# /wx plates check in a battleground says why
ex('TARGET = "nameplate2"; SlashCmdList.WATCHX("plates check")')
said = ev('table.concat(PRINTS, " ")')
check("hides who heals on the scoreboard until the battleground ends" in said, "/wx plates check says the scoreboard hides who heals till the end (%s)" % said[-160:])
check("by a buff or spell only a healing" in ui_source(), "the settings say healers come from buffs too")
# a battleground where the game hides every enemy buff from addons: counted, logged once, and /wx plates check says
# a healer then comes only from earlier games or the end
ex(r"""
C_Secrets = C_Secrets or {}
C_Secrets.GetSpellAuraSecrecy = function(id) return id == 33891 and 0 or 2 end
fire("PLAYER_ENTERING_WORLD"); tick(0.1)
NS.db.log = {}
local function HID() local v = {}; SECRET[v] = true; return v end
for i = 1, 3 do fire("UNIT_AURA", "nameplate6", { addedAuras = { { spellId = HID(), name = HID(), isHelpful = true,
  sourceUnit = HID(), auraInstanceID = 900 + i } } }) end
tick(0.1)
PRINTS = {}; TARGET = "nameplate2"; SlashCmdList.WATCHX("plates check")
""")
said = ev('table.concat(PRINTS, " ")')
check("hidden all 3 enemy buffs" in said, "every enemy buff hidden in this battleground: /wx plates check says so (%s)" % said[-200:])
log = " ".join(str(l) for l in ev('NS.db.log').values())
check(log.count("enemy buffs hidden here") == 1 and "never hidden: Tree of Life" in log,
      "…logged once, with the healer buffs the game never hides (%s)" % log[-200:])
ex('fire("PLAYER_ENTERING_WORLD"); tick(0.1)')
check(ev('NS.roleSeen == nil'), "…afresh in the next place")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("healer buffs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
