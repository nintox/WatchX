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
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
NS.db.nearby = true
NS.db.kosAlert = true; NS.db.wantedAlert = true; NS.db.stealthWarn = true; NS.db.stealthGuess = true; NS.StealthGuessEvents()   -- (the guesses on, as its switch does: tested below; off is normal)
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
# 11) no casts told at all: a rogue close by whose nameplate goes – no card (it was one taking a flight, right by the
# flight master, every time in game); their Stealth buff the game tells of: the card (no guess)
ex(r'''
NEAR = {}
CheckInteractDistance = function(u, i) return i == 2 and NEAR[u] or false end
C_NamePlate.GetNamePlateForUnit = function(u) if ENEMY[u] then return CreateFrame("Frame", nil, UIParent) end end
plate("nameplate10", "Close", "Rogue", "ROGUE"); NEAR["nameplate10"] = true
fire("NAME_PLATE_UNIT_ADDED", "nameplate10"); hide(); tick(0.5, 0.1)
gone("nameplate10")
tick(2, 0.1)
''')
check(ev('card()') == "", "a rogue close by gone (no cast heard, no buff seen): no card – one taking a flight goes the same way")
ex('hide(); tick(10); plate("nameplate11", "Sneaky", "Rogue", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate11"); hide(); tick(6)')
ex('fire("UNIT_AURA", "nameplate11", { addedAuras = { { spellId = 1787, name = "Stealth", isHelpful = true, auraInstanceID = 7 } } }); tick(0.1)')
check(ev('card()').startswith("Stealthed player detected!") and "Sneaky Rogue" in ev('card()'), "their Stealth buff on the nameplate: the card at once")
ex('gone("nameplate11"); hide(); tick(5); plate("nameplate11", "Sneaky", "Rogue", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate11")')
ex('fire("UNIT_AURA", "nameplate11", { addedAuras = { { spellId = 1787, name = "Stealth", isHelpful = true, auraInstanceID = 8 } } }); tick(0.1)')
check(ev('card()') == "", "…the same one again within 30 s: not again")
ex('gone("nameplate11"); hide(); tick(10)')
# a druid's Prowl by its name (another rank), a night elf's Shadowmeld; a friend's: nothing
ex('plate("nameplate12", "Kitty", "Paws", "DRUID"); fire("NAME_PLATE_UNIT_ADDED", "nameplate12"); hide(); tick(6)')
ex('fire("UNIT_AURA", "nameplate12", { addedAuras = { { spellId = 99999, name = "Prowl", isHelpful = true } } }); tick(0.1)')
check(ev('card()').startswith("Stealthed") and "Kitty Paws" in ev('card()'), "a druid's Prowl (by its name): the card")
ex('gone("nameplate12"); hide(); tick(10)')
ex('plate("nameplate13", "Big", "Warrior", "WARRIOR"); fire("NAME_PLATE_UNIT_ADDED", "nameplate13"); hide(); tick(6); fire("UNIT_AURA", "nameplate13", { addedAuras = { { spellId = 6673, name = "Battle Shout", isHelpful = true } } }); tick(0.1)')
check(ev('card()') == "", "another buff: nothing")
ex('gone("nameplate13"); hide(); tick(10)')
# one in stealth you see close by: the buff there as their nameplate comes
ex(r'''
local oGet, oRace = C_UnitAuras.GetBuffDataByIndex, UnitRace
C_UnitAuras.GetBuffDataByIndex = function(u, i) if u == "nameplate14" and i == 1 then return { spellId = 20580, name = "Shadowmeld" } end return nil end
UnitRace = function(u) if u == "nameplate14" then return "Night Elf", "NightElf" end return oRace(u) end   -- (the game's: its name, then its file)
plate("nameplate14", "Tree", "Hugger", "WARRIOR", "NightElf"); fire("NAME_PLATE_UNIT_ADDED", "nameplate14"); tick(0.1)
C_UnitAuras.GetBuffDataByIndex, UnitRace = oGet, oRace
''')
check(ev('card()').startswith("Stealthed") and "Tree Hugger" in ev('card()'), "a night elf seen in Shadowmeld as the plate comes: the card")
ex('gone("nameplate14"); hide(); tick(10)')
# the card from a guess came, and they're back on a plate right after (not stealthed after all): the card goes again
ex(r'''
plate("nameplate18", "Back", "Rogue", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate18"); hide(); tick(6)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate18", "Cast-8", id); tick(0.2); gone("nameplate18"); tick(1, 0.1)
''')
check(ev('card()').startswith("Stealthed"), "a rogue's plate gone right after a hidden cast ('Guess' on): the card…")
ex('plate("nameplate19", "Back", "Rogue", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate19"); tick(0.2, 0.1)')
check(ev('card()') == "", "…and back on a plate 2 s later: not stealthed after all – the card goes again")
check(ev('NS.nearby["Back-Rogue"].stealth') is None and ev('said("back in sight")'), "…STEALTH off the list too, and chat says so")
ex('gone("nameplate19")')
ex('CheckInteractDistance = nil; hide(); tick(10)')
# far off (an item of 30 yards' reach says he's beyond it): his plate goes as he walks out of its reach – no guess
ex(r'''
ITEMSPELL30 = 9301
C_Item.IsItemDataCachedByID = function(id) return id == 835 end
C_Item.GetItemSpell = function(id) if id == 835 then return "Net", ITEMSPELL30 end end
local oInfo = C_Spell.GetSpellInfo
C_Spell.GetSpellInfo = function(id) if id == ITEMSPELL30 then return { name = "Net", maxRange = 30, minRange = 0 } end return oInfo and oInfo(id) end
DISTANCE = {}
C_Item.IsItemInRange = function(id, u) if id ~= 835 or not DISTANCE[u] then return nil end return DISTANCE[u] <= 30 end
fire("SPELLS_CHANGED")
plate("nameplate40", "Far", "Runner", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate40"); hide(); tick(6)
DISTANCE.nameplate40 = 38
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate40", "Cast-40", id); tick(0.2); gone("nameplate40"); tick(1, 0.1)
''')
check(ev('card()') == "" and not ev('said("Far Runner")') and ev('NS.nearby["Far-Runner"].stealth') is None,
      "a rogue 38 yards off, his plate gone after a hidden cast: no guess – out of its reach, most likely")
ex(r'''
hide(); tick(10)
plate("nameplate41", "Near", "Sneak", "ROGUE"); fire("NAME_PLATE_UNIT_ADDED", "nameplate41"); hide(); tick(6)
DISTANCE.nameplate41 = 12
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate41", "Cast-41", id); tick(0.2); gone("nameplate41"); tick(1, 0.1)
''')
check(ev('card()').startswith("Stealthed"), "…one 12 yards off: the guess as before")
ex('C_Item.IsItemInRange = nil; hide(); tick(10)')
# a moonkin (his nameplate goes and comes as he shifts – the hidden cast is the shift): no Prowl guessed – not in Cat
# Form. No card, no line, no STEALTH in the list
ex(r'''
plate("nameplate30", "Moo", "Vin", "DRUID"); fire("NAME_PLATE_UNIT_ADDED", "nameplate30"); hide(); tick(6)
fire("UNIT_AURA", "nameplate30", { addedAuras = { { spellId = 24858, name = "Moonkin Form", isHelpful = true, auraInstanceID = 30 } } }); tick(0.1)
CHATLINES = {}
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate30", "Cast-30", id); tick(0.2); gone("nameplate30"); tick(2, 0.1)
''')
check(ev('card()') == "" and not ev('said("Stealth!")') and ev('NS.nearby["Moo-Vin"].stealth') is None,
      "a moonkin's plate gone after a hidden cast (his shift): no Prowl – no card, no line, no STEALTH in the list")
ex('hide(); tick(10)')
# a druid in caster form (no form seen): the same
ex(r'''
plate("nameplate34", "Leaf", "Heal", "DRUID"); fire("NAME_PLATE_UNIT_ADDED", "nameplate34"); hide(); tick(6)
CHATLINES = {}
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate34", "Cast-34", id); tick(0.2); gone("nameplate34"); tick(2, 0.1)
''')
check(ev('card()') == "" and not ev('said("Stealth!")'), "a druid in no form seen (caster form): no Prowl guessed")
ex('hide(); tick(10)')
# in Cat Form: a hidden cast and his plate gone (and not back): Prowl guessed
ex(r'''
plate("nameplate31", "Cat", "Paw", "DRUID"); fire("NAME_PLATE_UNIT_ADDED", "nameplate31"); hide(); tick(6)
fire("UNIT_AURA", "nameplate31", { addedAuras = { { spellId = 768, name = "Cat Form", isHelpful = true, auraInstanceID = 31 } } }); tick(0.1)
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate31", "Cast-31", id); tick(0.2); gone("nameplate31"); tick(2, 0.1)
''')
check(ev('card()').startswith("Stealthed") and "Cat Paw" in ev('card()'), "a druid in Cat Form, his plate gone after a hidden cast: Prowl guessed (%s)" % ev('card()'))
ex('hide(); tick(10)')
# in Cat Form, his plate back a second later (he shifted out): no card, no line – a druid gets a longer look
ex(r'''
plate("nameplate32", "Shift", "Er", "DRUID"); fire("NAME_PLATE_UNIT_ADDED", "nameplate32"); hide(); tick(6)
fire("UNIT_AURA", "nameplate32", { addedAuras = { { spellId = 768, name = "Cat Form", isHelpful = true, auraInstanceID = 32 } } }); tick(0.1)
CHATLINES = {}
local id = {} SECRET[id] = true
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate32", "Cast-32", id); tick(0.2)
fire("NAME_PLATE_UNIT_REMOVED", "nameplate32"); ENEMY["nameplate32"] = nil; tick(1, 0.1)
plate("nameplate33", "Shift", "Er", "DRUID"); fire("NAME_PLATE_UNIT_ADDED", "nameplate33"); tick(1.5, 0.1)
''')
check(ev('card()') == "" and not ev('said("Stealth!")'), "a cat druid's plate back a second later (a shift): no card, no line")
ex('gone("nameplate33"); hide(); tick(10)')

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
said = "\n".join(str(ev('CHATLINES[%d]' % i)) for i in range(max(1, int(ev('#CHATLINES')) - 4), int(ev('#CHATLINES')) + 1))
print("    " + said.replace("\n", "\n    "))
check("This session:" in said and "by their buff" in said and "casts around you" in said, "/wx cards: what was seen this session, and the casts the game told of")
check("Missed: the game hid the spell of 0 buffs" in said, "/wx cards: what the game hid of their auras (missed)")

err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("cards_test:", "FAIL" if fails else "PASS")
sys.exit(1 if fails else 0)
