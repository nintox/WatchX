# Range colours. Your action buttons: one whose spell can't reach your target has its icon red (the game's answer for
# each button – its event, and every button asked again as your target changes); none with no target, nothing when
# switched off; the game's hidden answer in a fight shown by it. The cast bar: your target going out of the spell's
# reach while you cast at it – red over the bar and its icon, back as it comes in reach; not for a cast at someone
# else. The range box's Block look: a block in your reach's colour (blue melee, green in range, red dead zone, grey out
# of range), the words and yards on it; a hunter's dead zone.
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
# the icon's corners: round (the game's mask on it) – the red round too; square (another addon took the mask off) –
# the red square, the whole icon red
ex(r'''local b = ActionButton3
b.IconMask = b:CreateMaskTexture(); b.icon:AddMaskTexture(b.IconMask)
b.icon.GetNumMaskTextures = function(self) local n = 0 for _ in pairs(self.__masks or {}) do n = n + 1 end return n end
b.icon.GetMaskTexture = function(self, i) local k = 0 for m in pairs(self.__masks or {}) do k = k + 1 if k == i then return m end end end
fire("ACTION_RANGE_CHECK_UPDATE", 3, false, true)''')
masked = 'NS.ActionRange.tint[ActionButton3].__masks ~= nil and NS.ActionRange.tint[ActionButton3].__masks[ActionButton3.IconMask] == true'
check(ev('red(3)') and ev(masked), "a round icon: the red round too (the icon's mask)")
ex('fire("ACTION_RANGE_CHECK_UPDATE", 3, true, true); ActionButton3.icon:RemoveMaskTexture(ActionButton3.IconMask); fire("ACTION_RANGE_CHECK_UPDATE", 3, false, true)')
check(ev('red(3)') and not ev(masked), "a square icon (the mask taken off): the red square – the corners red too")
ex('fire("ACTION_RANGE_CHECK_UPDATE", 3, true, true); ActionButton3.icon:AddMaskTexture(ActionButton3.IconMask); fire("ACTION_RANGE_CHECK_UPDATE", 3, false, true)')
check(ev('red(3)') and ev(masked), "…round again: the red round again")
ex('fire("ACTION_RANGE_CHECK_UPDATE", 3, true, true)')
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

# 6) the range box: Block (to begin with) – a block in your reach's colour, its words and the yards big on it
ex(r'''
DIST = 15
C_Spell.GetSpellInfo = function(id) if id == 1 then return { name = "Fire Blast", maxRange = 20, minRange = 0 } end
  if id == 2 then return { name = "Frostbolt", maxRange = 30, minRange = 0 } end return { name = "Spell" .. id, iconID = 1, castTime = 1500 } end
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
  GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = 2 } end,
  GetSpellBookItemInfo = function(i) return { spellID = i, itemType = 1, isPassive = false } end }
C_Spell.IsSpellHarmful = function(id) return id == 1 or id == 2 end
C_Spell.IsSpellInRange = function(id, u) if u ~= "target" then return nil end if id == 1 then return DIST <= 20 end if id == 2 then return DIST <= 30 end end
C_SwingTimer = { EnableRangeCheck = function() end, IsTargetWithinSwingRange = function() return DIST <= 5 end }
UnitCanAttack = function(a, u) return u == "target" end
function blk() local r, g, b = WatchXRange.fill:GetVertexColor() return tostring(WatchXRange.big:GetText()) end
''')
ex('NS.StartRange(); tick(0.3, 0.1)')
check(ev('WatchXRange ~= nil and WatchXRange:IsShown()'), "the range box shows")
check(ev('WatchXRange.fill:IsShown()') and not ev('WatchXRange.you:IsShown()'), "Block to begin with: the block, not the two-line text")
print("    block: " + ev('blk()'))
check(ev('blk()').startswith("IN RANGE") and "20 yd" in ev('blk()'), "…in range: IN RANGE and the yards on it – " + ev('blk()'))
ex('DIST = 3; NS.UpdateRange()')
check(ev('blk()').startswith("MELEE RANGE"), "…in melee: MELEE RANGE – " + ev('blk()'))
ex('DIST = 40; NS.UpdateRange()')
check(ev('blk()').startswith("OUT OF RANGE"), "…too far: OUT OF RANGE – " + ev('blk()'))
check(ev('NS.RANGE_BLOCK["Melee"][4]') > 0.7 and ev('NS.RANGE_BLOCK["In range"][3]') > 0.5 and ev('NS.RANGE_BLOCK["Dead zone"][2]') > 0.6,
      "its colours: blue melee, green in range, red dead zone, grey out of range")
# a hunter: in range only where your shots reach; close but not reaching – they're hitting you – the dead zone
ex(r'''
UnitClass = function(u) if u == "player" then return "Hunter", "HUNTER" end return "Warrior", "WARRIOR" end
local oIn = C_Spell.IsSpellInRange
C_Spell.IsSpellInRange = function(id, u) if id == 75 and u == "target" then return DIST >= 8 and DIST <= 35 end return oIn(id, u) end
''')
ex('DIST = 20; NS.UpdateRange()')
check(ev('blk()').startswith("IN RANGE"), "a hunter, 20 yd: IN RANGE (Auto Shot reaches) – " + ev('blk()'))
ex('DIST = 6; NS.hitByTarget = { at = GetTime() }; NS.UpdateRange()')
check(ev('blk()').startswith("DEAD ZONE"), "…6 yd, it's hitting you, no melee: DEAD ZONE – " + ev('blk()'))
ex('DIST = 6; NS.hitByTarget = nil; tick(4, 1); NS.UpdateRange()')
check(ev('blk()').startswith("DEAD ZONE"), "…6 yd, within your Fire Blast's 20 (shots not reaching): DEAD ZONE – " + ev('blk()'))
ex('DIST = 3; NS.UpdateRange()')
check(ev('blk()').startswith("MELEE RANGE"), "…3 yd: MELEE RANGE – " + ev('blk()'))
ex('DIST = 50; NS.UpdateRange()')
check(ev('blk()').startswith("OUT OF RANGE"), "…50 yd: OUT OF RANGE – " + ev('blk()'))
ex('UnitClass = function(u) return "Mage", "MAGE" end; DIST = 15')
ex('NS.db.rangeLook = "classic"; NS.RangeLook(); NS.UpdateRange()')
check(not ev('WatchXRange.fill:IsShown()') and ev('WatchXRange.you:IsShown()') and not ev('WatchXRange.big:IsShown()'), "Classic: WatchX's two lines, no block")
ex('NS.db.rangeLook = nil; NS.RangeLook(); NS.UpdateRange()')
check(ev('WatchXRange.fill:IsShown()'), "Block again")
ex('PICK(WatchXRangeOptions.look, "Classic")')
check(ev('NS.db.rangeLook') == "classic", "its settings: Style – Classic picked")
ex('PICK(WatchXRangeOptions.look, "Block")')
check(ev('NS.db.rangeLook') is None, "…Block: nothing kept")
ex('NS.db.rangeLook = "words"; NS.RangeLook(); NS.UpdateRange()')
check(not ev('WatchXRange.fill:IsShown()') and ev('WatchXRange.big:IsShown()') and ev('blk()').startswith("|cff59f266")
      and "IN RANGE" not in ev('blk()') and "yd" in ev('blk()'), "Yards only: no block, no word – the yards in a light green – " + ev('blk()'))
ex('NS.db.rangeYards = false; NS.UpdateRange()')
check("IN RANGE" in ev('blk()'), "…the yards switched off: the word instead, in its colour – " + ev('blk()'))
ex('NS.db.rangeYards = nil; NS.UpdateRange()')
ex('PICK(WatchXRangeOptions.look, "Yards only")')
check(ev('NS.db.rangeLook') == "words", "its settings: Style – Yards only picked")
ex('PICK(WatchXRangeOptions.look, "Block")')
check(ev('NS.db.rangeLook') is None and ev('WatchXRange.fill:IsShown()'), "…Block again: the block back")

# on the target frame (its width the name bar's): the words made smaller to fit, not out over its sides
ex(r'''
WatchXRange.big.SetFont = function(self, f, size, fl) self.__size = size end
WatchXRange.attached = true; WatchXRange:SetWidth(150)
''')
ex('DIST = 25; NS.UpdateRange()')
print("    on the target frame: %s at %s" % (ev('blk()'), ev('WatchXRange.big.__size')))
check(ev('WatchXRange.big.__size') < 15 and ev('WatchXRange:GetWidth()') == 150, "on the target frame: its words smaller to fit its width (%s)" % ev('WatchXRange.big.__size'))
ex('WatchXRange.attached = nil; NS.RangePlace(); DIST = 15; NS.UpdateRange()')
check(ev('WatchXRange.big.__size') == 15, "where you put it: full size, the box as wide as they need")
ex('WatchXRange.big.SetFont = nil')

# on the target frame, measured: the block's colour right over the bars you see, side to side (the health bar's frame
# reaches 3.5 past them each side – the game masks the rest – and the block's colour is 2 in from its own edge)
ex(r'''
TargetFrame = CreateFrame("Frame", "TargetFrame", UIParent); TargetFrame.healthbar = CreateFrame("StatusBar", nil, TargetFrame)
local hb = TargetFrame.healthbar
hb.GetLeft = function() return 100 end; hb.GetRight = function() return 300 end
hb.GetTop = function() return 500 end; hb.GetHeight = function() return 20 end
NS.db.rangeAttach = true; NS.RangePlace(); NS.UpdateRange()
local x = select(4, WatchXRange:GetPoint(1))
BLOCK_L = x + select(4, WatchXRange.fill:GetPoint(1))
BLOCK_R = x + WatchXRange:GetWidth() + select(4, WatchXRange.fill:GetPoint(2))
''')
check(ev('BLOCK_L') == 103.5 and ev('BLOCK_R') == 296.5,
      "on the target frame: the block's sides right over its bars (103.5–296.5) – %s–%s" % (ev('BLOCK_L'), ev('BLOCK_R')))
ex('NS.db.rangeAttach = nil; NS.RangePlace(); NS.UpdateRange()')

# 7) item checks: an item's reach (its spell's, as the game has it) adds a step between your spells' – enemies only
ex(r'''
ITEMSPELL = { [835] = 9001, [1191] = 9002, [2091] = 9003 }
ITEMRANGE = { [9001] = { 25, 0 }, [9002] = { 10, 0 }, [9003] = { 30, 8 } }
CACHED = { [835] = true, [2091] = true }
ASKED, ITEMCALLS = {}, 0
local oInfo = C_Spell.GetSpellInfo
C_Spell.GetSpellInfo = function(id) local r = ITEMRANGE[id] if r then return { name = "Item spell " .. id, maxRange = r[1], minRange = r[2] } end return oInfo(id) end
C_Item.IsItemDataCachedByID = function(id) return CACHED[id] == true end
C_Item.RequestLoadItemDataByID = function(id) ASKED[id] = true end
C_Item.GetItemSpell = function(id) if CACHED[id] and ITEMSPELL[id] then return "x", ITEMSPELL[id] end end
C_Item.IsItemInRange = function(id, u) ITEMCALLS = ITEMCALLS + 1 if u ~= "target" or not TARGET then return nil end
  local r = ITEMRANGE[ITEMSPELL[id] or 0] if not r then return nil end return DIST <= r[1] end
''')
ex('DIST = 12; fire("SPELLS_CHANGED"); NS.UpdateRange()')
bands = ev('(function() local t = {} for _, b in ipairs(NS.RangeItemBands()) do t[#t + 1] = b.max end return table.concat(t, ",") end)()')
check(bands == "25", "the items' reaches, read from the game: 25 (one with a least range left out; one not loaded yet) – " + str(bands))
check(ev('ASKED[1191] == true'), "…one the game hasn't loaded: asked for")
ex('CACHED[1191] = true; fire("ITEM_DATA_LOAD_RESULT", 1191, true); NS.UpdateRange()')
bands = ev('(function() local t = {} for _, b in ipairs(NS.RangeItemBands()) do t[#t + 1] = b.max end return table.concat(t, ",") end)()')
check(bands == "10,25", "…loaded: its step there – " + str(bands))
ex('NS.UpdateRange()')
print("    12 yd: " + ev('blk()'))
check("10–20 yd" in ev('blk()'), "12 yd: 10–20 yd (the 10 yd item's no, Fire Blast's yes) – " + ev('blk()'))
ex('DIST = 22; NS.UpdateRange()')
check("20–25 yd" in ev('blk()'), "22 yd: 20–25 yd (the 25 yd item's yes between Fire Blast and Frostbolt) – " + ev('blk()'))
ex('DIST = 22; UnitCanAttack = function() return false end; UnitIsPlayer = function(u) return true end; ITEMCALLS = 0; NS.UpdateRange()')
check(ev('ITEMCALLS') == 0, "a friend: no item asked (the game blocks it in a fight)")
ex('UnitCanAttack = function(a, u) return u == "target" end')
# a hunter in a fight: an item's 10 yards say it's close – the dead zone without it hitting you
ex(r'''
UnitClass = function(u) if u == "player" then return "Hunter", "HUNTER" end return "Warrior", "WARRIOR" end
local oIn2 = C_Spell.IsSpellInRange
C_Spell.IsSpellInRange = function(id, u) if id == 75 and u == "target" then return DIST >= 8 and DIST <= 35 end if id == 1 then return nil end return oIn2(id, u) end
InCombatLockdown = function() return true end
''')
ex('DIST = 6; NS.hitByTarget = nil; NS.UpdateRange()')
check(ev('blk()').startswith("DEAD ZONE"), "a hunter in a fight, 6 yd, not hit: the 10 yd item says it's close – DEAD ZONE – " + ev('blk()'))
ex('DIST = 50; NS.UpdateRange()')
check(ev('blk()').startswith("OUT OF RANGE"), "…50 yd: OUT OF RANGE – " + ev('blk()'))
ex('InCombatLockdown = function() return false end; UnitClass = function(u) return "Mage", "MAGE" end; DIST = 15')

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("range colours:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
raise SystemExit(1 if fails else 0)
