# The warning cards: KOS, WANTED and a stealthed player, from what the game really gives us – an enemy's
# nameplate, target or mouseover, and their casts (the spell hidden in a fight on Forever).
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
ENEMY = {}
local oN, oE, oP, oA, oC, oG, oL, oD, oR = UnitName, UnitExists, UnitIsPlayer, UnitCanAttack, UnitClass, UnitGUID, UnitLevel, UnitIsDead, UnitRace
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], ENEMY[u][2] end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][3], ENEMY[u][3] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitLevel = function(u) if ENEMY[u] then return 60 end return oL(u) end
UnitIsDead = function(u) return false end
UnitRace = function(u) if ENEMY[u] then return ENEMY[u][4] or "Orc" end return oR(u) end
function plate(u, first, last, class, race) ENEMY[u] = { first, last, class, race } end
function gone(u) fire("NAME_PLATE_UNIT_REMOVED", u); ENEMY[u] = nil end
function card()
  local t = _G.WatchXStealthToast
  if not (t and t:IsShown()) then return "" end
  return (t.head:GetText() or "") .. " | " .. (t.name:GetText() or "")
end
function hide() if _G.WatchXStealthToast then _G.WatchXStealthToast:Hide() end end
NS.db.nearby = true
NS.db.kosAlert = true; NS.db.wantedAlert = true; NS.db.stealthWarn = true
NS.SetKOS("Kessa-Shade", true)
NS.db.enemies["Kessa-Shade"].name = "Kessa Shade"
NS.db.wantedOn = true
NS.EnemyRecord("Bram-Stonefist", "Bram Stonefist").wanted = { copper = 50000, by = "Ann", t = time() }
''')

# 1) a KOS player's nameplate
ex('plate("nameplate1", "Kessa", "Shade", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('card()').startswith("Kill on sight!"), "a KOS player's nameplate: the KOS card (" + str(ev('card()')) + ")")
ex('hide(); tick(2)')

# 2) a wanted one
ex('plate("nameplate2", "Bram", "Stonefist", "WARRIOR"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('card()').startswith("WANTED!"), "a wanted player's nameplate: the WANTED card (" + str(ev('card()')) + ")")
ex('hide(); tick(2)')

# 3) a rogue stealths (the spell plain, out of combat)
ex('plate("nameplate3", "Sly", "Whisper", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); hide(); tick(6)')
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate3", "Cast-1", 1784); gone("nameplate3")')
check(ev('card()').startswith("Stealthed player detected!"), "Stealth cast (spell readable): the stealth card")
ex('hide(); tick(10)')

# 4) in a fight the spell is hidden: Vanish, then the nameplate goes at once
ex(r'''
plate("nameplate4", "Nix", "Shadow", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate4"); hide(); tick(6)
COMBAT = true
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-2", id)
tick(0.2)
gone("nameplate4")
''')
check(ev('card()').startswith("Stealthed player detected!"), "Vanish in a fight (spell hidden): the stealth card all the same")
ex('COMBAT = false; hide(); tick(10)')

# 5) not a stealth: a warrior's nameplate goes after a cast (out of range, a mount, ...)
ex(r'''
plate("nameplate5", "Gorm", "Axe", "WARRIOR"); fire("NAME_PLATE_UNIT_ADDED", "nameplate5"); hide(); tick(6)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate5", "Cast-3", id); gone("nameplate5")
''')
check(ev('card()') == "", "a warrior's plate going after a cast: no stealth card")
# a rogue's hearthstone (a cast with a cast time) isn't a stealth either
ex(r'''
plate("nameplate6", "Tib", "Port", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate6"); hide(); tick(6)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_START", "nameplate6", "Cast-4", id); tick(10)
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate6", "Cast-4", id); gone("nameplate6")
''')
check(ev('card()') == "", "a rogue's hearthstone (cast time): no stealth card")
# a rogue who walks out of range: no cast, no card
ex('plate("nameplate7", "Ran", "Away", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate7"); hide(); tick(6); gone("nameplate7")')
check(ev('card()') == "", "a rogue's plate going without a cast: no card")

# your target (no nameplates): a hidden cast, then the target's gone
ex(r'''
plate("target", "Tess", "Dagger", "ROGUE"); fire("PLAYER_TARGET_CHANGED"); hide(); tick(6)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-5", id)
ENEMY["target"] = nil; fire("PLAYER_TARGET_CHANGED")
''')
check("Tess Dagger" in ev('card()') and ev('card()').startswith("Stealthed"), "your target stealths (no nameplates): the stealth card")
ex('hide(); tick(10)')
# the spell hidden but the cast's GUID readable: Prowl read from it
ex(r'''
plate("nameplate8", "Fen", "Claw", "DRUID"); fire("NAME_PLATE_UNIT_ADDED", "nameplate8"); hide(); tick(6)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate8", "Cast-3-4170-0-7-5215-0000ABCDEF", id)
''')
check(ev('card()').startswith("Stealthed"), "the spell read from the cast's GUID (Prowl): the card at once")
ex('gone("nameplate8"); hide(); tick(10)')

# 6) the KOS player again, half an hour later (the list never opened in between): the card again
ex('gone("nameplate1"); hide(); tick(1800, 5)')
ex('plate("nameplate1", "Kessa", "Shade", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('card()').startswith("Kill on sight!"), "the KOS player back after half an hour: the KOS card again")
# ...but not every time the plate flickers
ex('hide(); gone("nameplate1"); tick(20); plate("nameplate1", "Kessa", "Shade", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('card()') == "", "the plate back after 20 s: not again")

# 7) in a fight: the KOS card still comes up
ex('hide(); tick(1800, 5); COMBAT = true')
ex('plate("nameplate1", "Kessa", "Shade", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('card()').startswith("Kill on sight!"), "in a fight: the KOS card")
ex('COMBAT = false')

# 8) /wx cards shows each one
ex('hide(); tick(10); NS.CardsTest()')
check(ev('card()').startswith("Kill on sight!"), "/wx cards: the KOS card first")
ex('tick(3.6)')
check(ev('card()').startswith("WANTED!  50g"), "then WANTED")
ex('tick(3.6)')
check(ev('card()').startswith("Stealthed"), "then stealth")
said = "\n".join(str(ev('CHATLINES[%d]' % i)) for i in range(max(1, int(ev('#CHATLINES')) - 3), int(ev('#CHATLINES')) + 1))
print("    " + said.replace("\n", "\n    "))
check("This session:" in said and "stealths 4" in said and "by the nameplate going" in said, "/wx cards: what was seen this session")

err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("cards_test:", "FAIL" if fails else "PASS")
sys.exit(1 if fails else 0)
