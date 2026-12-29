# New spell ranks for your bars (Ranks.lua): after logging in (looked at twice) and after you learn a rank, the spells on
# your action bars with a lower rank than you know are offered the new one – Yes puts it on those buttons, No keeps
# that rank and is remembered (this character). A spell whose highest rank is on your bars already is left alone,
# whatever lower ranks sit beside it; with several ranks and none the highest, only the highest of them is offered.
# Forever: GetActionInfo says rank 1 for every rank – the button's tooltip data says which rank it really is.
import sys
from harness import load, errors

STUBS = r'''
Enum = Enum or {}
Enum.SpellBookSpellBank = { Player = 0 }
Enum.SpellBookItemType = { Spell = 1, FutureSpell = 2 }
Enum.TooltipDataType = { Spell = 1 }
SPELLS = {
  [116] = { "Frostbolt", "Rank 1" }, [205] = { "Frostbolt", "Rank 2" }, [837] = { "Frostbolt", "Rank 3" },
  [7322] = { "Frostbolt", "Rank 4" }, [8406] = { "Frostbolt", "Rank 5" }, [8407] = { "Frostbolt", "Rank 6" },
  [10179] = { "Frostbolt", "Rank 7" },
  [133] = { "Fireball", "Rank 1" }, [143] = { "Fireball", "Rank 2" }, [145] = { "Fireball", "Rank 3" }, [3140] = { "Fireball", "Rank 4" },
  [2136] = { "Fire Blast", "Rank 1" }, [2137] = { "Fire Blast", "Rank 2" }, [2138] = { "Fire Blast", "Rank 3" },
  [1459] = { "Arcane Intellect", "Rank 1" }, [1460] = { "Arcane Intellect", "Rank 2" },
  [10] = { "Blizzard", "Rank 1" }, [6141] = { "Blizzard", "Rank 2" }, [8427] = { "Blizzard", "Rank 3" },
  [122] = { "Frost Nova", "Rank 1" }, [865] = { "Frost Nova", "Rank 2" },
  [1953] = { "Blink", "" },
  [168] = { "Frost Armor", "Rank 1" }, [7300] = { "Frost Armor", "Rank 2" }, [7301] = { "Frost Armor", "Rank 3" },
  [7302] = { "Ice Armor", "Rank 1" }, [7320] = { "Ice Armor", "Rank 2" }, [10219] = { "Ice Armor", "Rank 3" },
}
FIRST = { Frostbolt = 116, Fireball = 133, ["Fire Blast"] = 2136, ["Arcane Intellect"] = 1459, Blizzard = 10, ["Frost Nova"] = 122, Blink = 1953,
  ["Frost Armor"] = 168, ["Ice Armor"] = 168 }   -- (the server chains them: Ice Armor's first rank is Frost Armor rank 1)
local function item(id, kind) return { name = SPELLS[id][1], subName = SPELLS[id][2], spellID = id, itemType = kind or 1 } end
BOOK = {}
for _, id in ipairs({ 116, 205, 837, 7322, 8406, 8407, 133, 143, 145, 3140, 2136, 2137, 2138, 1459, 1460, 10, 6141, 122, 865, 1953, 168, 7300, 7301, 7302, 7320, 10219 }) do BOOK[#BOOK + 1] = item(id) end
BOOK[#BOOK + 1] = item(8427, 2)   -- Blizzard rank 3: still to come (not learned)
function LEARN(id) BOOK[#BOOK + 1] = item(id) end
C_SpellBook = {
  GetNumSpellBookSkillLines = function() return 1 end,
  GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
  GetSpellBookItemInfo = function(i) return BOOK[i] end,
}
-- the bars: the rank each button really holds
SLOTS = {
  [1] = 8406, [2] = 116,            -- Frostbolt rank 5 and rank 1 (best known: 6)  -> offer 5 > 6, rank 1 stays
  [3] = 3140, [4] = 143,            -- Fireball rank 4 (the best) and rank 2        -> nothing (rank 2 on purpose)
  [6] = 2137, [30] = 2137,          -- Fire Blast rank 2 twice (best 3)              -> offer, both buttons
  [7] = 1460,                       -- Arcane Intellect rank 2 (the best)            -> nothing
  [8] = 6141,                       -- Blizzard rank 2 (rank 3 not learned yet)      -> nothing
  [9] = 1953,                       -- Blink (no rank)                               -> nothing
  [11] = 10219,                     -- Ice Armor rank 3 (the best) – its tooltip data's id: Frost Armor rank 1 -> nothing
  [150] = 122,                      -- Frost Nova rank 1 on bar 6 (best 2)           -> offer
  [125] = 2136,                     -- an override page: not looked at
}
FAKE = {}   -- a button's tooltip data saying something else for a moment (right after login)
NOTIP = {}  -- a button whose tooltip data says nothing
IDONLY = { [11] = 168 }   -- the tooltip data's id wrong, its text right (a chain: Ice Armor's id is Frost Armor rank 1)
function GetActionInfo(slot)
  if slot == 10 then return "macro", 5 end
  local id = SLOTS[slot]
  if id then return "spell", FIRST[SPELLS[id][1]] end   -- (Forever: always the first rank)
end
C_TooltipInfo.GetAction = function(slot)
  if NOTIP[slot] then return nil end
  local id = FAKE[slot] or SLOTS[slot]
  if id then return { type = 1, id = IDONLY[slot] or id, lines = { { leftText = SPELLS[id][1], rightText = SPELLS[id][2] } } } end
end
C_Spell.GetSpellName = function(id) return SPELLS[id] and SPELLS[id][1] end
C_Spell.GetSpellSubtext = function(id) return SPELLS[id] and SPELLS[id][2] end
CURSOR = nil; PLACED = {}
C_Spell.PickupSpell = function(id) CURSOR = id end
function PlaceAction(slot) if COMBAT then error("blocked") end local old = SLOTS[slot]; SLOTS[slot] = CURSOR; CURSOR = old; PLACED[#PLACED + 1] = slot end
function ClearCursor() CURSOR = nil end
function GetCursorInfo() if CURSOR then return "spell", CURSOR end end
function IsTradeskillTrainer() return false end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('''function rows()
  local t = {}
  for _, r in ipairs(WatchXRanks.rows) do if r:IsShown() and r.e then t[#t + 1] = r.e end end
  return t
end
function rowFor(name) for _, r in ipairs(WatchXRanks.rows) do if r:IsShown() and r.e and r.e.name == name then return r end end end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end''')

# 1) logging in: looked at (twice), the window with what's lower than you know
check(ev('WatchXRanks ~= nil and WatchXRanks:IsShown()'), "after logging in: the window, by itself")
names = [str(ev('rows()[%d].name' % i)) for i in range(1, int(ev('#rows()')) + 1)]
print("    offered: " + ", ".join(names))
check(names == ["Fire Blast", "Frost Nova", "Frostbolt"], "offered: Fire Blast, Frost Nova (bar 6), Frostbolt – not Fireball, Arcane Intellect, Blizzard, Blink")
check(ev('rowFor("Frostbolt").e.rank') == 5 and ev('rowFor("Frostbolt").e.newRank') == 6 and ev('#rowFor("Frostbolt").e.slots') == 1
      and ev('rowFor("Frostbolt").e.slots[1]') == 1, "Frostbolt: rank 5 › 6 on its button – the rank 1 beside it isn't offered")
check(ev('#rowFor("Fire Blast").e.slots') == 2, "Fire Blast: both its buttons")
check("Rank 5" in str(ev('rowFor("Frostbolt").text:GetText()')) and "Rank 6" in str(ev('rowFor("Frostbolt").text:GetText()')), "the row says Rank 5 › Rank 6")
check("Fireball" not in names, "Fireball rank 2 beside the highest: left alone")
check("Frost Armor" not in names, "Ice Armor rank 3 (its tooltip data's id says Frost Armor rank 1): read by what it shows – not offered Frost Armor")
print("    where: " + str(ev('rowFor("Fire Blast").where:GetText()')))
check(ev('rowFor("Frostbolt").where:GetText()') == "Action Bar 1 · button 1"
      and ev('rowFor("Fire Blast").where:GetText()') == "Action Bar 1 · button 6;  Action Bar 4 · button 6"
      and ev('rowFor("Frost Nova").where:GetText()') == "Action Bar 6 · button 6", "each row says where its buttons are")

# 2) No: kept, remembered for this character
ex('CHATLINES = {}; local r = rowFor("Frost Nova"); r.no:GetScript("OnClick")(r.no)')
check(ev('NS.db.rankKeep["Rikerud-Forever"][122]') == True, "No: that rank kept, saved for this character")
check(ev('rowFor("Frost Nova") == nil') and ev('#rows()') == 2, "…its row gone")
check(ev('said("Frost Nova Rank 1 stays")'), "…and a line in chat")
check(ev('SLOTS[150]') == 122, "…the button unchanged")

# 3) Yes: the new rank on those buttons
ex('CHATLINES = {}; local r = rowFor("Fire Blast"); r.yes:GetScript("OnClick")(r.yes)')
check(ev('SLOTS[6]') == 2138 and ev('SLOTS[30]') == 2138, "Yes: Fire Blast rank 3 on both buttons")
check(ev('CURSOR == nil'), "…nothing left on the cursor")
check(ev('said("Fire Blast Rank 3 is on 2 buttons")'), "…said in chat")

# 4) Update all: the rest; the rank 1 stays
ex('WatchXRanks.all:GetScript("OnClick")(WatchXRanks.all)')
check(ev('SLOTS[1]') == 8407 and ev('SLOTS[2]') == 116, "Update all: Frostbolt rank 6 on its button, the rank 1 beside it stays")
check(not ev('WatchXRanks:IsShown()'), "…the window closes")
check(ev('SLOTS[125]') == 2136, "an override page's button: never touched")

# 5) /wx spells: nothing left
ex('CHATLINES = {}; SlashCmdList.WATCHX("spells"); tick(1, 0.1)')
check(not ev('WatchXRanks:IsShown()') and ev('said("Every spell on your bars has the highest rank")'), "/wx spells: nothing left to change – said so")
ex('CHATLINES = {}; SlashCmdList.WATCHX("spells why"); tick(1, 0.1)')
check(ev('said("Frostbolt is on your bars at ranks 1 and 6")') and ev('said("Lower ones there are on purpose")') and ev('said("You said no")'), "/wx spells why: spell by spell, why")
check(ev('said("Ice Armor is on your bars at rank 3")') and ev('said("its tooltip shows Ice Armor Rank 3")') and not ev('said("Frost Armor is on")'),
      "…Ice Armor as itself, and the button whose id said Frost Armor rank 1 is named")

# 6) a new rank learned: asked again – that one only (Frost Nova was a No)
ex('LEARN(10179); fire("LEARNED_SPELL_IN_TAB", 10179); tick(5, 0.1)')
check(ev('WatchXRanks:IsShown()') and ev('#rows()') == 1 and ev('rows()[1].name') == "Frostbolt" and ev('rows()[1].newRank') == 7,
      "learned Frostbolt rank 7: asked about it (rank 6 › 7) – not about the Frost Nova you said no to")

# 6b) the second spec's bars: a spell with only its rank 1 there, and the spellbook changes – nothing learned, so not asked
ex('''WatchXRanks:Hide(); BARS1 = {}; for k, v in pairs(SLOTS) do BARS1[k] = v end
SLOTS[3] = 133; SLOTS[4] = nil; GONE = table.remove(BOOK, 1)
fire("LEARNED_SPELL_IN_TAB", 133); fire("SPELLS_CHANGED"); tick(10, 0.1)''')
check(not ev('WatchXRanks:IsShown()'), "changed spec, Fireball rank 1 alone on its bars: not asked")
ex('table.insert(BOOK, 1, GONE); for k, v in pairs(BARS1) do SLOTS[k] = v end; fire("SPELLS_CHANGED"); tick(10, 0.1)')
check(not ev('WatchXRanks:IsShown()'), "…nor on the way back")
ex('SlashCmdList.WATCHX("spells"); tick(1, 0.1)')
check(ev('WatchXRanks:IsShown()') and ev('rows()[1].name') == "Frostbolt", "/wx spells still shows what's lower")

# 7) in a fight: nothing changed, and the window out of the way till it's over
ex('CHATLINES = {}; COMBAT = true; local r = rowFor("Frostbolt"); r.yes:GetScript("OnClick")(r.yes)')
check(ev('SLOTS[1]') == 8407 and ev('said("can\'t change in a fight")'), "in a fight: Yes changes nothing (after the fight)")
ex('fire("PLAYER_REGEN_DISABLED")')
check(not ev('WatchXRanks:IsShown()'), "a fight starts: the window goes")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(3, 0.1)')
check(ev('WatchXRanks:IsShown()') and ev('rows()[1].name') == "Frostbolt", "…and comes back after it")
ex('WatchXRanks.later:GetScript("OnClick")(WatchXRanks.later)')
check(not ev('WatchXRanks:IsShown()'), "Not now: closed")

# 8) a trainer: asked when it's closed, not while you learn
ex('for _, it in ipairs(BOOK) do if it.spellID == 8427 then it.itemType = 1 end end')   # (Blizzard rank 3 learned now)
ex('fire("TRAINER_SHOW"); fire("LEARNED_SPELL_IN_TAB", 8427); tick(6, 0.1)')
check(not ev('WatchXRanks:IsShown()'), "at the trainer: not yet")
ex('fire("TRAINER_CLOSED"); tick(2, 0.1)')
names = [str(ev('rows()[%d].name' % i)) for i in range(1, int(ev('#rows()')) + 1)]
check(ev('WatchXRanks:IsShown()') and "Blizzard" in names and "Frostbolt" in names, "trainer closed: asked (Blizzard 3, and Frostbolt 7 still)")
ex('WatchXRanks:Hide()')

# 9) right after login the bars may say rank 1: only what two looks found is shown
ex('SLOTS[8] = 8427; SLOTS[1] = 10179; FAKE[7] = 1459; NS.Ranks.Check("login"); tick(1, 0.1)')
ex('FAKE[7] = nil; tick(14, 0.5)')
check(not ev('WatchXRanks:IsShown()'), "login: a false rank 1 for a moment – not shown (the second look didn't find it)")
# a button its tooltip data says nothing about: left out, not guessed as rank 1
ex('SLOTS[40] = 1460; SLOTS[7] = nil; NOTIP[40] = true; CHATLINES = {}; SlashCmdList.WATCHX("spells"); tick(1, 0.1)')
check(not ev('WatchXRanks:IsShown()'), "a button without tooltip data: left out (not taken for rank 1)")

# 10) the decision itself: the highest on your bars – lower ones beside it are on purpose
ex('''BEST = { Heal = { rank = 4, id = 4 } }
D1 = NS.Ranks.Decide(BEST, { Heal = { [1] = { id = 1, slots = { 5 } }, [4] = { id = 4, slots = { 6 } } } }, {})
D2 = NS.Ranks.Decide(BEST, { Heal = { [1] = { id = 1, slots = { 5 } }, [3] = { id = 3, slots = { 6 } } } }, {})
D3 = NS.Ranks.Decide(BEST, { Heal = { [1] = { id = 1, slots = { 5 } } } }, {})
D4 = NS.Ranks.Decide(BEST, { Heal = { [3] = { id = 3, slots = { 6 } } } }, { [3] = true })''')
check(ev('#D1') == 0, "rank 1 + the highest on your bars: nothing asked")
check(ev('#D2') == 1 and ev('D2[1].rank') == 3 and ev('D2[1].slots[1]') == 6, "rank 1 + rank 3 (4 known): only rank 3 offered")
check(ev('#D3') == 1 and ev('D3[1].rank') == 1, "rank 1 alone: offered")
check(ev('#D4') == 0, "a rank you said no to: not asked")

# a client without the spellbook's item kinds: a rank still to come is asked about (not taken as learned)
ex('''SPELLS[8400] = { "Fireball", "Rank 5" }; BOOK[#BOOK + 1] = { name = "Fireball", subName = "Rank 5", spellID = 8400 }
SAVED_T = Enum.SpellBookItemType; Enum.SpellBookItemType = nil
C_SpellBook.IsSpellKnown = function(id) return id ~= 8400 end
BEST2 = NS.Ranks.Best(); Enum.SpellBookItemType = SAVED_T; C_SpellBook.IsSpellKnown = nil; BOOK[#BOOK] = nil''')
check(ev('BEST2.Fireball.rank') == 4 and ev('BEST2.Frostbolt.rank') == 7, "no item kinds: a rank you don't know yet isn't counted")

# 10b) a real Frost Armor rank 1 on a page you don't look at: offered, and the window says where it is; Yes changes that
# button only – never the Ice Armor whose id says Frost Armor rank 1
ex('SLOTS[14] = 168; WatchXRanks:Hide(); CHATLINES = {}; SlashCmdList.WATCHX("spells"); tick(1, 0.1)')
check(ev('WatchXRanks:IsShown()') and ev('rowFor("Frost Armor") ~= nil') and ev('rowFor("Frost Armor").e.newRank') == 3
      and ev('#rowFor("Frost Armor").e.slots') == 1, "a real Frost Armor rank 1 (bar 1, page 2): offered rank 3 – that button alone")
check(ev('rowFor("Frost Armor").where:GetText()') == "Action Bar 1, page 2 · button 2", "…the row says where: Action Bar 1, page 2 · button 2")
ex('NS.Ranks.Update({ id = 168, newID = 7301, slots = { 11, 14 } })')
check(ev('SLOTS[14]') == 7301 and ev('SLOTS[11]') == 10219, "Yes: Frost Armor rank 3 there – Ice Armor's button untouched (even if asked to)")
# the tooltip names a rank your spellbook doesn't have: left out
ex('SPELLS[10220] = { "Ice Armor", "Rank 4" }; SLOTS[15] = 10220; IDONLY[15] = 168; WatchXRanks:Hide(); SlashCmdList.WATCHX("spells"); tick(1, 0.1)')
check(not ev('WatchXRanks:IsShown()') and ev('NS.Ranks.SlotSpell(15)') is None, "a rank its tooltip shows but your spellbook hasn't: left out")
ex('SLOTS[15] = nil; IDONLY[15] = nil')

# 11) Settings > Spell ranks: the ones you said no to – Ask again
ex('NS.OpenWindow("ranks"); tick(0.3, 0.1)')
check(ev('WatchXRankOptions:IsShown()'), "Settings > Spell ranks: its page")
ok = ev('''(function() for _, f in ipairs(FRAMES) do if f.__parent == WatchXRankOptions and f.id == 122 and f:IsShown() then
  f.btn:GetScript("OnClick")(f.btn); return true end end return false end)()''')
check(ok and ev('NS.db.rankKeep["Rikerud-Forever"][122]') is None, "the Frost Nova you kept is listed – Ask again forgets it")
ex('NS.db.rankCheck = false; WatchXRanks:Hide(); SLOTS[150] = 122; LEARN(10179); fire("LEARNED_SPELL_IN_TAB"); tick(5, 0.1)')
check(not ev('WatchXRanks:IsShown()'), "switched off: never asked by itself")
ex('NS.db.rankCheck = nil')

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("spell ranks:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
