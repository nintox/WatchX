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
function gone(u) fire("NAME_PLATE_UNIT_REMOVED", u); ENEMY[u] = nil; tick(0.5, 0.1) end   -- (the card: a moment after)
function card()
  local t = _G.WatchXStealthToast
  if not (t and t:IsShown()) then return "" end
  return (t.head:GetText() or "") .. " | " .. (t.name:GetText() or "")
end
function hide() if _G.WatchXStealthToast then _G.WatchXStealthToast:Hide() end end
NS.db.nearby = true
NS.db.kosAlert = true; NS.db.wantedAlert = true; NS.db.stealthWarn = true; NS.db.stealthGuess = true   -- (the guesses on: tested below; off is normal)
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
ENEMY["target"] = nil; fire("PLAYER_TARGET_CHANGED"); tick(0.5, 0.1)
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

# not a stealth: the nameplate only flickered (on a zeppelin or a boat they go and come back under another token)
ex(r'''
plate("nameplate14", "Jay", "Leno", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate14"); hide(); tick(6)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate14", "Cast-6", id)
fire("NAME_PLATE_UNIT_REMOVED", "nameplate14"); ENEMY["nameplate14"] = nil
tick(0.1)
plate("nameplate15", "Jay", "Leno", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate15")
tick(0.6, 0.1)
''')
check(ev('card()') == "", "a plate that flickers (back at once under another token): no stealth card")
ex('gone("nameplate15"); hide(); tick(10)')
# ...nor when they're your target, plain to see, as their plate goes
ex(r'''
plate("nameplate16", "Jay", "Leno", "ROGUE"); plate("target", "Jay", "Leno", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate16"); hide(); tick(6)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate16", "Cast-7", id)
gone("nameplate16")
''')
check(ev('card()') == "", "your target, still there, as their plate goes: no stealth card")
ex('ENEMY["target"] = nil; fire("PLAYER_TARGET_CHANGED"); hide(); tick(10)')
# the card's hint never over its heading
ex('NS.ShowStealthToast({ key = "Borni-Straighthorn", name = "Borni Straighthorn", level = 36, class = "DRUID" }); NS.ArmCard(); tick(0.1)')
w, hw, hint = ev('WatchXStealthToast:GetWidth()'), ev('WatchXStealthToast.head:GetStringWidth()'), str(ev('WatchXStealthToast.hint:GetText()'))
check(hint == "" or w >= 44 + hw + 14 + ev('WatchXStealthToast.hint:GetStringWidth()'), "the card's hint beside its heading, not over it (w %s, head %s, hint '%s')" % (w, hw, hint))
# placed again later (the list refreshed): still room for both
ex('NS.ShowStealthToast({ key = "Zio-Tk", name = "Zio Tk", level = 46, class = "ROGUE" }); NS.ArmCard(); NS.RefreshUI(); tick(0.3, 0.1)')
w2 = ev('WatchXStealthToast:GetWidth()')
need = 44 + ev('WatchXStealthToast.head:GetStringWidth()') + 14 + ev('WatchXStealthToast.hint:GetStringWidth()')
check(str(ev('WatchXStealthToast.hint:GetText()')) == "" or w2 >= need, "…and after the card's placed again: still room for both (w %s, need %s)" % (w2, need))
ex('hide(); tick(10)')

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

# 9) put on KOS while they're right here (seen in game: no card): the card now
ex('COMBAT = false; hide(); tick(10); plate("nameplate9", "Neb", "Rij", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate9"); hide(); tick(2)')
check(ev('card()') == "", "a plain enemy: no card")
ex('NS.SetKOS("Neb-Rij", true); tick(0.1)')
check(ev('card()').startswith("Kill on sight!") and "Neb Rij" in ev('card()'), "KOS'd while right here: the KOS card at once")
# 10) a KOS one out of sight a minute (stealthed, out of range), back: the card again – not after 20 s
ex('hide(); gone("nameplate9"); tick(20); plate("nameplate9", "Neb", "Rij", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate9")')
check(ev('card()') == "", "back after 20 s: not again")
ex('hide(); gone("nameplate9"); tick(65, 5); plate("nameplate9", "Neb", "Rij", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate9")')
check(ev('card()').startswith("Kill on sight!"), "back after a minute out of sight: the KOS card again")
ex('hide(); gone("nameplate9"); tick(10)')
# 11) no casts told at all: a rogue close by (about 10 yards) whose nameplate goes within a second – stealthed
ex(r'''
NEAR = {}
CheckInteractDistance = function(u, i) return i == 2 and NEAR[u] or false end
plate("nameplate10", "Close", "Rogue", "ROGUE"); NEAR["nameplate10"] = true
fire("NAME_PLATE_UNIT_ADDED", "nameplate10"); hide(); tick(0.5, 0.1)
gone("nameplate10")
tick(1, 0.1)   -- (close by, no cast heard: the card a little later – 1.2 s – in case they're back at once)
''')
check(ev('card()').startswith("Stealthed player detected!") and "Close Rogue" in ev('card()'), "a rogue close by gone at once (no cast heard): stealthed")
ex('hide(); tick(10); plate("nameplate11", "Far", "Rogue", "ROGUE"); NEAR["nameplate11"] = false; fire("NAME_PLATE_UNIT_ADDED", "nameplate11"); hide(); tick(0.5, 0.1); gone("nameplate11")')
check(ev('card()') == "", "one further off gone (out of range): nothing")
ex('hide(); tick(10); plate("nameplate12", "Slow", "Rogue", "ROGUE"); NEAR["nameplate12"] = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate12"); hide(); NEAR["nameplate12"] = false; tick(3, 0.5); gone("nameplate12")')
check(ev('card()') == "", "close a while ago, gone later (walked off): nothing")
ex('hide(); tick(10); plate("nameplate13", "Big", "Warrior", "WARRIOR"); NEAR["nameplate13"] = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate13"); hide(); tick(0.5, 0.1); gone("nameplate13")')
check(ev('card()') == "", "a warrior can't stealth: nothing")
# in a town or an inn (floors, walls – one floor down in Booty Bay's inn, seen in game): not guessed from the plate
ex('IsResting = function() return true end; hide(); tick(10); plate("nameplate17", "Inn", "Rogue", "ROGUE"); NEAR["nameplate17"] = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate17"); hide(); tick(0.5, 0.1); gone("nameplate17"); tick(1.5, 0.1); IsResting = function() return false end')
check(ev('card()') == "", "in a town or inn, a rogue close by gone (no cast heard): no card – floors take plates away there")
# the card came, and they're back on a plate right after (not stealthed after all): the card goes again
ex('hide(); tick(10); plate("nameplate18", "Back", "Rogue", "ROGUE"); NEAR["nameplate18"] = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate18"); hide(); tick(0.5, 0.1); gone("nameplate18"); tick(1.5, 0.1)')
check(ev('card()').startswith("Stealthed"), "a rogue close by gone: the card…")
ex('plate("nameplate19", "Back", "Rogue", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate19"); tick(0.2, 0.1)')
check(ev('card()') == "", "…and back on a plate 2 s later: not stealthed after all – the card goes again")
ex('gone("nameplate19")')
ex('CheckInteractDistance = nil; hide(); tick(10)')

# normal: no guessing – a rogue's plate gone right after a hidden cast is no stealth card; a named one is
ex(r'''
NS.db.stealthGuess = nil
hide(); tick(10); plate("nameplate20", "Hid", "Den", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate20"); hide(); tick(6)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate20", "Cast-9", id); tick(0.2); gone("nameplate20"); tick(1.5, 0.1)
''')
check(ev('card()') == "", "normal ('Guess a stealth' off): a plate gone after a hidden cast – no card")
ex('hide(); tick(10); plate("nameplate21", "Real", "Stealth", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate21"); hide(); tick(6); fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate21", "Cast-3-4170-0-7-1784-0000ABCDEF", "x"); tick(0.2)')
check(ev('card()').startswith("Stealthed"), "…a stealth cast the game names (Stealth, read from the cast): the card")
ex('gone("nameplate21"); NS.db.stealthGuess = true; hide(); tick(10)')

# 8) /wx cards shows each one
ex('hide(); tick(10); NS.CardsTest()')
check(ev('card()') != "" and not ev('card()').startswith("Kill on sight!"), "/wx cards: the new enemy's card first (%s)" % ev('card()'))
ex('tick(3.6)')
check(ev('card()').startswith("Kill on sight!"), "then KOS")
ex('tick(3.6)')
check(ev('card()').startswith("WANTED!  50g"), "then WANTED")
ex('tick(3.6)')
check(ev('card()').startswith("Stealthed"), "then stealth")
said = "\n".join(str(ev('CHATLINES[%d]' % i)) for i in range(max(1, int(ev('#CHATLINES')) - 3), int(ev('#CHATLINES')) + 1))
print("    " + said.replace("\n", "\n    "))
check("This session:" in said and "close by" in said and "Casts the game told of" in said, "/wx cards: what was seen this session, and the casts the game told of")

err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("cards_test:", "FAIL" if fails else "PASS")
sys.exit(1 if fails else 0)
