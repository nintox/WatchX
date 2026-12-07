# Range colours. Your action buttons: one whose spell can't reach your target has its icon red (the game's answer for
# each button – its event, and every button asked again as your target changes); none with no target, nothing when
# switched off; the game's hidden answer in a fight shown by it. The cast bar: your target going out of the spell's
# reach while you cast at it – red over the bar and its icon, back as it comes in reach; not for a cast at someone
# else. The range box's Clean look: a line on top in your reach's colour, the yards big – green near, red far.
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
TARGET = true
local oE = UnitExists
UnitExists = function(u) if u == "target" then return TARGET end return oE(u) end
UnitName = function(u) if u == "target" then return "Kel" end return "Rikerud" end
INRANGE = {}   -- action slot -> the game's answer
IsActionInRange = function(slot) return INRANGE[slot] end
for i = 1, 3 do
  local b = CreateFrame("CheckButton", "ActionButton" .. i, UIParent)
  b.icon = b:CreateTexture(nil, "BACKGROUND"); b.action = i
end
function red(i) local t = NS.ActionRange.tint[_G["ActionButton" .. i]] return t ~= nil and t:IsShown() == true end
''')
A = 'NS.ActionRange'
# 1) the game's word for a button: out of reach – red; in reach – not
ex('fire("ACTION_RANGE_CHECK_UPDATE", 2, false, true)')
check(ev('red(2)') and not ev('red(1)') and not ev('red(3)'), "a button out of reach of your target: its icon red (that one only)")
t = ev('NS.ActionRange.tint[ActionButton2]')
check(ev('(select(1, NS.ActionRange.tint[ActionButton2]:GetVertexColor()))') == 1 and ev('(select(2, NS.ActionRange.tint[ActionButton2]:GetVertexColor()))') < 0.5,
      "…a red tint laid over its icon")
check(ev('ActionButton2.icon.__vc == nil'), "…the icon's own colour left alone (no mana: the game's blue still)")
ex('fire("ACTION_RANGE_CHECK_UPDATE", 2, true, true)')
check(not ev('red(2)'), "in reach again: not red")
ex('fire("ACTION_RANGE_CHECK_UPDATE", 2, false, false)')
check(not ev('red(2)'), "a spell without a range (checks none): not red")
# 2) your target changed: every button asked again; no target: none red
ex('INRANGE[3] = false; INRANGE[1] = true; fire("PLAYER_TARGET_CHANGED"); tick(0.2, 0.05)')
check(ev('red(3)') and not ev('red(1)'), "a new target: every button asked again – the one that can't reach it red")
ex('TARGET = false; INRANGE = {}; fire("PLAYER_TARGET_CHANGED"); tick(0.2, 0.05)')
check(not ev('red(1)') and not ev('red(2)') and not ev('red(3)'), "no target: none red")
ex('TARGET = true')
# 3) in a fight the game hides its answer: the tint shown by it
ex('fire("ACTION_RANGE_CHECK_UPDATE", 1, false, true)')
ex(r'''local t = NS.ActionRange.tint[ActionButton1]; t.SetAlphaFromBoolean = function(self, v, a, b) ALPHAB = { v, a, b } end
SB = {} SECRET[SB] = true
fire("ACTION_RANGE_CHECK_UPDATE", 1, SB, true)''')
check(ev('red(1)') and ev('ALPHAB ~= nil and ALPHAB[1] == SB and ALPHAB[2] == 0 and ALPHAB[3] == 1'), "the game's answer hidden: shown by it (in reach: none, out: red)")
# 4) switched off: none, and none after
ex('NS.ActionRange.Set(false); fire("ACTION_RANGE_CHECK_UPDATE", 2, false, true)')
check(not ev('red(1)') and not ev('red(2)') and not ev('red(3)') and ev('NS.db.rangeButtons') is False, "off: none red")
ex('NS.ActionRange.Set(true)')
# its switch, Settings > Range
ex('NS.OpenWindow("range")')
check(ev('WatchXRangeOptions ~= nil'), "the range page")

# 5) the cast bar: your target out of the spell's reach while you cast – red over it and its icon
ex(r'''
NS.db.castBar = true; NS.RefreshCast()
REACH = true
C_Spell.IsSpellInRange = function(id, u) if u == "target" and TARGET then return REACH end end
CASTING = nil
UnitCastingInfo = function(u) if u == "player" and CASTING then return CASTING[1], "", CASTING[2], CASTING[3], CASTING[4] end end
function cast(to, n)
  local g = "Cast-3-1-0-7-116-000" .. n
  fire("UNIT_SPELLCAST_SENT", "player", to, g, 116)
  CASTING = { "Frostbolt", 135846, GetTime() * 1000, GetTime() * 1000 + 2500 }
  fire("UNIT_SPELLCAST_START", "player", g, 116)
  return g
end
function done(g) CASTING = nil; fire("UNIT_SPELLCAST_SUCCEEDED", "player", g, 116); fire("UNIT_SPELLCAST_STOP", "player", g, 116) end
function oor() local box, bar = NS.CastBarFrame() return bar.oor:IsShown() == true end
function iconRed() local box = NS.CastBarFrame() return box.iconRed:IsShown() == true end
''')
ex('G1 = cast("Kel", 1); tick(0.3, 0.1)')
check(not ev('oor()'), "casting at your target in reach: the bar as it is")
ex('REACH = false; tick(0.3, 0.1)')
check(ev('oor()') and ev('iconRed()'), "…it runs out of reach: red over the bar and its icon")
ex('REACH = true; tick(0.3, 0.1)')
check(not ev('oor()') and not ev('iconRed()'), "…back in reach: not red")
ex('REACH = false; tick(0.3, 0.1); done(G1); tick(0.1)')
check(not ev('oor()'), "…the cast done: the red gone with it")
ex('G2 = cast("Bob", 2); tick(0.3, 0.1)')
check(not ev('oor()'), "cast at someone else (a mouseover, your focus): your target's reach doesn't count")
ex('done(G2); NS.db.castRange = false; G3 = cast("Kel", 3); tick(0.3, 0.1)')
check(not ev('oor()'), "Red when out of range off: never")
ex('done(G3); NS.db.castRange = nil; REACH = true')

# 6) the range box: Clean (to begin with) – a line on top in your reach's colour, its word small, the yards big
ex(r'''
DIST = 15
C_Spell.GetSpellInfo = function(id) if id == 1 then return { name = "Fire Blast", maxRange = 20, minRange = 0 } end
  if id == 2 then return { name = "Frostbolt", maxRange = 30, minRange = 0 } end return { name = "Spell" .. id, iconID = 1, castTime = 1500 } end
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
  GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 2 } end,
  GetSpellBookItemInfo = function(i) return { spellID = i, itemType = 1, isPassive = false } end }
C_Spell.IsSpellHarmful = function(id) return id == 1 or id == 2 end
C_Spell.IsSpellInRange = function(id, u) if u ~= "target" then return nil end if id == 1 then return DIST <= 20 end if id == 2 then return DIST <= 30 end end
C_SwingTimer = { EnableRangeCheck = function() end, IsTargetWithinSwingRange = function() return false end }
UnitCanAttack = function(a, u) return u == "target" end
''')
ex('NS.StartRange(); tick(0.3, 0.1)')
check(ev('WatchXRange ~= nil and WatchXRange:IsShown()'), "the range box shows")
check(ev('WatchXRange.line:IsShown()') and not ev('WatchXRange.you:IsShown()'), "Clean to begin with: a line on top, the two-line text not")
cap, big = str(ev('WatchXRange.cap:GetText()')), str(ev('WatchXRange.big:GetText()'))
print("    clean: %s / %s" % (cap, big))
check(cap == "IN RANGE" and ev('WatchXRange.cap:IsShown()'), "…your reach small: IN RANGE")
check(big.endswith("20 yd") and ev('WatchXRange.big:IsShown()'), "…the yards big: " + big)
check(ev('(select(2, NS.RangeDistColor("0–5 yd")))') > 0.9 and ev('(select(1, NS.RangeDistColor("0–5 yd")))') < 0.5, "…near: green")
check(ev('(select(1, NS.RangeDistColor("> 30 yd")))') > 0.9 and ev('(select(2, NS.RangeDistColor("> 30 yd")))') < 0.5, "…far (> 30): red")
ex('NS.db.rangeLook = "classic"; NS.RangeLook(); NS.UpdateRange()')
check(not ev('WatchXRange.line:IsShown()') and ev('WatchXRange.you:IsShown()') and not ev('WatchXRange.big:IsShown()'), "Classic: WatchX's two lines, no line on top")
ex('NS.db.rangeLook = nil; NS.RangeLook(); NS.UpdateRange()')
check(ev('WatchXRange.line:IsShown()'), "Clean again")
ex('PICK(WatchXRangeOptions.look, "Classic")')
check(ev('NS.db.rangeLook') == "classic", "its settings: Look – Classic picked")
ex('PICK(WatchXRangeOptions.look, "Clean")')
check(ev('NS.db.rangeLook') is None, "…Clean: nothing kept")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("range colours:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
raise SystemExit(1 if fails else 0)
