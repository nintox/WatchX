# Range to your target, under its nameplate: melee (the game's swing range), about how many yards (your harmful spells
# that reach and those that don't), and whether your spells reach – green Melee, gold In range, red Out of range.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
DIST = 3; TARGET = true
SPELLBOOK = { { id = 1752, name = "Sinister Strike", max = 5, min = 0 }, { id = 2764, name = "Throw", max = 30, min = 8 },
    { id = 1, name = "Fire Blast", max = 20, min = 0 }, { id = 6, name = "Polymorph", max = 30, min = 0, wrongTarget = true },
    { id = 2, name = "Frostbolt", max = 30, min = 0 },
    { id = 3, name = "Frostbolt", max = 30, min = 0 }, { id = 4, name = "Renew", max = 40, min = 0, helpful = true },
    { id = 5, name = "Stealth", max = 0, min = 0 } }
local BY = {} for i, s in ipairs(SPELLBOOK) do BY[s.id] = s end
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
    GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #SPELLBOOK } end,
    GetSpellBookItemInfo = function(i) return { spellID = SPELLBOOK[i].id, itemType = 1, isPassive = false } end }
C_Spell.GetSpellInfo = function(id) local s = BY[id]; if s then return { name = s.name, maxRange = s.max, minRange = s.min } end end
C_Spell.IsSpellHarmful = function(id) return BY[id] ~= nil and not BY[id].helpful end
-- (Polymorph on a mob it doesn't work on – an undead, an elemental: the game says "out of range" for it)
C_Spell.IsSpellInRange = function(id, u) local s = BY[id]; if not s or not TARGET then return nil end if s.wrongTarget then return false end return DIST >= s.min and DIST <= s.max end
C_SwingTimer = { EnableRangeCheck = function() end, IsTargetWithinSwingRange = function() return DIST <= 5 end }
local oE, oA = UnitExists, UnitCanAttack
UnitExists = function(u) if u == "target" then return TARGET end return oE(u) end
UnitCanAttack = function(a, u) if u == "target" then return TARGET end return oA(a, u) end
PLATE = CreateFrame("Frame", nil, UIParent); PLATE.UnitFrame = CreateFrame("Frame", nil, PLATE); PLATE.UnitFrame.healthBar = CreateFrame("StatusBar", nil, PLATE.UnitFrame)
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return PLATE end end
local function strip(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
function you() return WatchXRange and WatchXRange:IsShown() and strip(WatchXRange.you:GetText()) or "" end
function them() return WatchXRange and WatchXRange:IsShown() and WatchXRange.them:IsShown() and strip(WatchXRange.them:GetText()) or "" end
POWER = 1; PLAYER = nil
UnitPowerType = function(u) if u == "target" then return POWER end return 0 end
local oP, oC = UnitIsPlayer, UnitClass
UnitIsPlayer = function(u) if u == "target" then return PLAYER ~= nil end return oP(u) end
UnitClass = function(u) if u == "target" and PLAYER then return PLAYER, PLAYER end return oC(u) end
''')
check(ev('#NS.RangeSpells()') == 4, "your harmful spells with a range, one per range (helpful, no range, same range left out)")

ex('fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "in melee: Melee 0–5 yd: " + str(ev('you()')))
check(ev('WatchXRange:GetParent() == UIParent'), "its own box on the screen (not the nameplate)")
check(ev('them()') == "They can hit you", "in melee: they can hit you")
ex('DIST = 12; tick(0.3, 0.1)')
check(ev('you()') == "In range  8–20 yd", "12 yd: In range 8–20 yd (Throw from 8, Fire Blast to 20): " + str(ev('you()')))
check(ev('them()') == "Out of their reach", "a mob without mana at 12 yd: out of its reach: " + str(ev('them()')))
ex('POWER = 0; tick(0.3, 0.1)')
check(ev('them()') == "In their spell range", "a mob with mana (a caster) at 8–20: in its spell range: " + str(ev('them()')))
ex('POWER = 1; PLAYER = "WARRIOR"; tick(0.3, 0.1)')
check(ev('them()') == "WARRIOR  Charge range", "a warrior at 8–20 yd: Charge range: " + str(ev('them()')))
ex('UnitAffectingCombat = function(u) return u == "target" end; tick(0.3, 0.1)')
check(ev('them()') == "WARRIOR  Intercept range", "a warrior in a fight: Intercept range: " + str(ev('them()')))
ex('UnitAffectingCombat = function() return false end')
ex('PLAYER = "HUNTER"; DIST = 6; tick(0.3, 0.1)')
check(ev('you()') == "In range  5–20 yd" and ev('them()') == "HUNTER  Dead zone – they can't shoot" or ev('them()') == "HUNTER  In their shot range?", "a hunter at 6 yd: " + str(ev('you()')) + " / " + str(ev('them()')))
ex('PLAYER = "MAGE"; DIST = 25; tick(0.3, 0.1)')
check(ev('you()') == "In range  20–30 yd" and ev('them()') == "MAGE  In their spell range", "a mage at 25: in their spell range: " + str(ev('them()')))
ex('DIST = 40; tick(0.3, 0.1)')
check(ev('you()') == "Out of range  > 30 yd", "40 yd: Out of range > 30 yd: " + str(ev('you()')))
check(ev('them()') == "MAGE  Out of their reach" or ev('them()') == "MAGE  In their spell range?", "a mage at > 30: " + str(ev('them()')))
ex('PLAYER = "ROGUE"; DIST = 9; tick(0.3, 0.1)')
check(ev('them()') == "ROGUE  Out of their reach", "a rogue out of melee: out of reach (kite!)")
ex('PLAYER = nil; DIST = 3')
# no swing range from the game (or hidden): its event, else Auto Attack's range
ex('C_SwingTimer.IsTargetWithinSwingRange = function() return nil end; fire("PLAYER_SWING_RANGE_UPDATE", 0, false); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "its event said no, but you're not attacking: not believed (Sinister Strike reaches)")
ex('ATTACKING = true; C_Spell.IsCurrentSpell = function(id) return id == 6603 and ATTACKING end; tick(0.3, 0.1)')
check(ev('you()') != "Melee  0–5 yd", "attacking and the game's range event said out of melee: not Melee")
ex('ATTACKING = false')
ex('fire("PLAYER_SWING_RANGE_UPDATE", 0, true); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "its event said in melee: Melee")
ex('C_SwingTimer = nil; tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "no swing range at all: a melee spell / Auto Attack's range")
ex('C_SwingTimer = { EnableRangeCheck = function() end, IsTargetWithinSwingRange = function() return DIST <= 5 end }')
# hidden in a fight: nothing rather than wrong
ex('issecretvalue = function(v) return v == "S" end; local oI, oS = C_Spell.IsSpellInRange, C_SwingTimer.IsTargetWithinSwingRange; C_Spell.IsSpellInRange = function() return "S" end; C_SwingTimer.IsTargetWithinSwingRange = function() return "S" end; fire("PLAYER_SWING_RANGE_UPDATE", "S", "S"); tick(0.3, 0.1); C_Spell.IsSpellInRange, C_SwingTimer.IsTargetWithinSwingRange = oI, oS; issecretvalue = nil')
check(not ev('WatchXRange:IsShown()'), "hidden by the game: nothing (not a wrong guess)")
ex('tick(0.3, 0.1)')
check(ev('WatchXRange:IsShown()'), "readable again: back")
# the game says "not in reach" while your weapon swings at them (seen in game): the swing wins
ex('PLAYER = nil; DIST = 10; C_SwingTimer.IsTargetWithinSwingRange = function() return false end; fire("PLAYER_SWING", 2.0, 0); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "swinging at them: Melee: " + str(ev('you()')))
check(ev('them()') == "They can hit you", "swinging at a mob: they can hit you: " + str(ev('them()')))
ex('tick(3, 0.1)')
check(ev('you()') != "Melee  0–5 yd", "stopped swinging, 10 yd away: not Melee: " + str(ev('you()')))
ex('DIST = 3; tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "not swinging, its no ignored (not attacking): Sinister Strike reaches: " + str(ev('you()')))
ex('C_SwingTimer.IsTargetWithinSwingRange = function() return DIST <= 5 end')
# a mage (no melee spell), not attacking, the game's swing range says no right next to it (seen in game)
ex('C_SwingTimer.IsTargetWithinSwingRange = function() return false end; fire("PLAYER_SWING_RANGE_UPDATE", 0, false); SPELLBOOK[1].helpful = true; fire("SPELLS_CHANGED"); DIST = 2; tick(0.3, 0.1)')
check(ev('them()') != "Out of their reach", "next to a mob, not attacking: not 'out of their reach': " + str(ev('them()')))
ex('local oU = UnitIsUnit; UnitIsUnit = function(a, b) if a == "targettarget" and b == "player" then return true end return oU(a, b) end; fire("UNIT_COMBAT", "player", "WOUND", "", 8, 1); tick(0.3, 0.1)')
check(ev('them()') == "They can hit you", "it hit you: they can hit you: " + str(ev('them()')))
ex('tick(3.5, 0.1); fire("UNIT_COMBAT", "player", "HEAL", "", 50, 2); tick(0.3, 0.1)')
check(ev('them()') != "They can hit you", "a heal isn't a hit, and the hit is old now: " + str(ev('them()')))
# it's hit you before, it's still after you in the fight, but its weapon's quiet longer than a swing: out of it
ex('UnitAffectingCombat = function(u) return u == "target" end; UnitAttackSpeed = function() return 2.0 end; DIST = 6; tick(0.3, 0.1)')
check(ev('them()') == "Out of their reach", "after you, but quiet for more than a swing: out of their reach: " + str(ev('them()')))
ex('fire("UNIT_COMBAT", "player", "DODGE", "", 0, 1); tick(0.3, 0.1)')
check(ev('them()') == "They can hit you", "it swings again (you dodged): they can hit you: " + str(ev('them()')))
ex('tick(2.0, 0.1)')
check(ev('them()') == "They can hit you", "within its swing: still red")
ex('tick(1.0, 0.1)')
check(ev('them()') == "Out of their reach", "a swing and more without a hit: out of their reach: " + str(ev('them()')))
# it fights your pet, you walk away – nothing tells the yards (no spell edge): not after you
ex('NS.hitByTarget = nil; DIST = 15; local oX, oU2 = UnitExists, UnitIsUnit; UnitExists = function(u) if u == "targettarget" then return true end return oX(u) end; UnitIsUnit = function(a, b) if a == "targettarget" then return b == "pet" end return oU2(a, b) end; ONPET = { oX, oU2 }; tick(0.3, 0.1)')
check(ev('them()') == "Busy with your pet" or ev('them()') == "Out of their reach", "it fights your pet: busy with your pet / out of reach: " + str(ev('them()')))
ex('DIST = 3; ATTACKING = true; OLDSW = C_SwingTimer.IsTargetWithinSwingRange; C_SwingTimer.IsTargetWithinSwingRange = function() return DIST <= 5 end; tick(0.3, 0.1)')
check(ev('them()') == "They can hit you", "in melee of it (it can still turn on you): they can hit you: " + str(ev('them()')))
ex('UnitExists, UnitIsUnit = ONPET[1], ONPET[2]; ATTACKING = false; C_SwingTimer.IsTargetWithinSwingRange = OLDSW')
# it hit you, you novaed it and walked off (out of your melee): it's frozen – out of its reach at once
ex('C_SwingTimer.IsTargetWithinSwingRange = function() return DIST <= 5 end; ATTACKING = true; NS.hitByTarget = nil; fire("UNIT_COMBAT", "player", "WOUND", "", 20, 1); TSPEED = 0; GetUnitSpeed = function(u) if u == "player" then return 7 end return TSPEED end; DIST = 7; tick(0.3, 0.1)')
check(ev('them()') == "Out of their reach", "frozen, you walked 7 yd off right after its hit: out of reach now: " + str(ev('them()')))
ex('TSPEED = 7; tick(0.3, 0.1)')
check(ev('them()') == "They can hit you", "both running, 7 yd, it just hit you: they can hit you: " + str(ev('them()')))
ex('ATTACKING = false; GetUnitSpeed = function() return 0 end; C_SwingTimer.IsTargetWithinSwingRange = function() return false end')
ex('UnitAffectingCombat = function() return false end; NS.hitByTarget = nil; DIST = 2')
ex('CheckInteractDistance = function(u, i) if i == 3 then return DIST <= 9.9 end end; tick(0.3, 0.1)')
check(ev('you()') == "In range  ≤ 10 yd" and ev('them()') == "They can hit you?", "within duel distance: ≤ 10 yd, they can hit you?: " + str(ev('you()')) + " / " + str(ev('them()')))
ex('DIST = 12; tick(0.3, 0.1)')
check(ev('you()') == "In range  10–20 yd" and ev('them()') == "Out of their reach", "12 yd: past 10, out of their reach: " + str(ev('you()')) + " / " + str(ev('them()')))
# the follow distance (about 28 yd) too, out of a fight: 20–28 rather than "> 20"
ex('CheckInteractDistance = function(u, i) if i == 3 then return DIST <= 9.9 elseif i == 4 then return DIST <= 28 end end; DIST = 24; tick(0.3, 0.1)')
check(ev('you()') == "In range  20–28 yd", "24 yd, out of a fight: 20–28 (the follow distance): " + str(ev('you()')))
ex('CheckInteractDistance = function(u, i) if i == 3 then return DIST <= 9.9 end end; DIST = 12; tick(0.3, 0.1)')
# you've slipped out of their weapon (5–10): out of reach standing; while you both run they reach ~3 yd more
ex('C_SwingTimer.IsTargetWithinSwingRange = function() return DIST <= 5 end; ATTACKING = true; DIST = 7; tick(0.3, 0.1)')
check(ev('them()') == "Out of their reach", "7 yd, standing: out of a mob's reach: " + str(ev('them()')))
ex('SPEED = 7; GetUnitSpeed = function(u) return SPEED end; tick(0.3, 0.1)')
check(ev('them()') == "They reach you if you both run", "7 yd, running: they reach you if you both run: " + str(ev('them()')))
ex('SPEED = 0; RACE = "Tauren"; PLAYER = "ROGUE"; local oR = UnitRace; UnitRace = function(u) if u == "target" then return RACE, RACE end return oR(u) end; tick(0.3, 0.1)')
check(ev('NS.TheirMeleeReach()') == 7 and ev('them()') == "ROGUE  They can hit you?", "a Tauren rogue at 5–10: reaches 7 yd – maybe: " + str(ev('them()')))
ex('RACE = "Gnome"; tick(0.3, 0.1)')
check(ev('NS.TheirMeleeReach()') == 5 and ev('them()') == "ROGUE  Out of their reach", "a gnome rogue at 5–10, standing: out of reach")
ex('PLAYER = nil; UnitClassification = function() return "worldboss" end; tick(0.3, 0.1)')
check(ev('NS.TheirMeleeReach()') == 10 and ev('them()') == "They can hit you", "a boss at 5–10: it reaches 10 yd: " + str(ev('them()')))
ex('ATTACKING = false; UnitClassification = function() return "normal" end; CheckInteractDistance = nil; GetUnitSpeed = function() return 0 end; SPELLBOOK[1].helpful = nil; fire("SPELLS_CHANGED"); DIST = 3; tick(0.3, 0.1)')
# on top of the target frame: flush above its name bar, as wide as it; dragged off it stays where you put it
ex('TargetFrame = CreateFrame("Frame", "TargetFrame", UIParent); TargetFrame.healthbar = CreateFrame("StatusBar", nil, TargetFrame); SlashCmdList.WATCHX("range attach")')
check(ev('NS.db.rangeAttach == true and WatchXRange.attached == true'), "/wx range attach: attached")
ex('TargetFrame.healthbar.GetLeft = function() return 100 end; TargetFrame.healthbar.GetRight = function() return 300 end; TargetFrame.healthbar.GetTop = function() return 500 end; TargetFrame.healthbar.GetHeight = function() return 20 end; NS.RangePlace()')
check(ev('(select(2, WatchXRange:GetPoint(1))) ~= TargetFrame.healthbar and (select(2, WatchXRange:GetPoint(1))) ~= TargetFrame'), "placed at its spot, not hung on the protected target frame")
# (the health bar's frame reaches 3.5 past the bars you see on each side: its colour – 2 in – right over them)
check(ev('(select(4, WatchXRange:GetPoint(1))) == 101.5 and (select(5, WatchXRange:GetPoint(1))) > 510'), "above the bars, at their left edge (as seen): " + str(ev('select(4, WatchXRange:GetPoint(1))')) + "," + str(ev('select(5, WatchXRange:GetPoint(1))')))
check(ev('WatchXRange:GetWidth()') == 197, "as wide as them (as seen): " + str(ev('WatchXRange:GetWidth()')))
ex('local y0 = select(5, WatchXRange:GetPoint(1)); NS.db.rangeNudge = 6; NS.RangePlace(); NUDGED = select(5, WatchXRange:GetPoint(1)) - y0; NS.db.rangeNudge = nil')
check(ev('NUDGED') == 6, "higher / lower: +6 px up")
ex('P0 = { WatchXRange:GetPoint(1) }; issecretvalue = function(v) return v == 512.25 end; TargetFrame.healthbar.GetTop = function() return 512.25 end; TargetFrame.GetTop = function() return 512.25 end; RPOK, RPERR = pcall(NS.RangePlace)')
check(ev('RPOK') and ev('(select(5, WatchXRange:GetPoint(1))) == P0[5]'), "the target frame's place a secret number: no error, left where it was (%s)" % ev('RPERR'))
ex('issecretvalue = nil; TargetFrame.healthbar.GetTop = function() return 500 end; TargetFrame.GetTop = nil; NS.RangePlace()')
ex('WatchXRange.dragging = true; WatchXRange:GetScript("OnDragStop")(WatchXRange)')
check(ev('NS.db.rangeAttach == false and not WatchXRange.attached'), "dragged away: free again")
ex('SlashCmdList.WATCHX("range attach"); SlashCmdList.WATCHX("range free")')
check(ev('NS.db.rangeAttach == false and not WatchXRange.attached'), "/wx range free: back where you put it")
# a friendly player: how far your heals and buffs reach (no "their reach" line)
ex('FRIEND = true; C_Spell.IsSpellHelpful = function(id) for _, s in ipairs(SPELLBOOK) do if s.id == id then return s.helpful == true end end return false end; local oCA = UnitCanAttack; UnitCanAttack = function(a, u) if u == "target" and FRIEND then return false end return oCA(a, u) end; PLAYER = "PRIEST"; DIST = 30; fire("SPELLS_CHANGED"); fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('you()') == "In range  ≤ 40 yd" and ev('them()') == "", "a friend at 30 yd: in range of Renew, no second line: " + str(ev('you()')) + " / " + str(ev('them()')))
ex('DIST = 50; tick(0.3, 0.1)')
check(ev('you()') == "Out of range  > 40 yd", "a friend at 50 yd: out of range: " + str(ev('you()')))
ex('UnitDistanceSquared = function(u) return DIST * DIST, true end; DIST = 23; tick(0.3, 0.1)')
check(ev('you()') == "In range  23 yd", "a friend in your group: the exact distance: " + str(ev('you()')))
ex('UnitDistanceSquared = nil; FRIEND = false; PLAYER = nil; DIST = 3; fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd", "an enemy again: as before: " + str(ev('you()')))
# its settings page (PvP): shown while open (an example with no target), frame / background / lines
ex('TARGET = false; fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1); NS.OpenWindow("range")')
check(ev('WatchXRangeOptions:IsShown() and WatchXRange:IsShown()'), "the Range page: the box shows (an example)")
ex('NS.db.rangeFrame = "none"; NS.db.rangeBg = 0; NS.RangeLook()')
check(ev('WatchXRange:GetBackdrop() == nil or WatchXRange:GetBackdrop().edgeFile == nil'), "frame: none – no edge")
ex('NS.db.rangeTheirs = false; NS.UpdateRange()')
check(ev('them()') == "", "'Can they reach you' off: one line")
ex('NS.db.rangeYards = false; NS.UpdateRange()')
check(ev('you()') == "Melee  ", "yards off: " + str(ev('you()')))
ex('NS.db.rangeFrame = nil; NS.db.rangeBg = nil; NS.db.rangeTheirs = nil; NS.db.rangeYards = nil; NS.RangeLook(); WatchXSettings:Hide(); WatchXRangeOptions:Hide(); TARGET = true; fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('you()') == "Melee  0–5 yd" and ev('them()') == "They can hit you", "back to normal: " + str(ev('you()')) + " / " + str(ev('them()')))
# /wx range demo: one example every 3 s, then back to normal
ex('SlashCmdList.WATCHX("range demo")')
check(ev('them()') == "Warrior  Charge range", "demo 1: a warrior, Charge range: " + str(ev('them()')))
ex('tick(3.1, 0.1)')
check(ev('them()') == "Warrior  Intercept range", "demo 2: Intercept range: " + str(ev('them()')))
ex('tick(3.1, 0.1)')
check(ev('them()') == "Warrior  Intercept range?", "demo 3: maybe: " + str(ev('them()')))
ex('tick(30, 0.1)')
check(ev('them()') != "Busy with your pet" and not ev('them()').startswith("Warrior"), "after the demo: the real thing again: " + str(ev('them()')))
ex('TARGET = false; fire("PLAYER_TARGET_CHANGED"); tick(0.5, 0.1)')
check(not ev('WatchXRange:IsShown()'), "no target: gone")
ex('TARGET = true; NS.db.plateRange = false; fire("PLAYER_TARGET_CHANGED"); tick(0.5, 0.1)')
check(not ev('WatchXRange:IsShown()'), "switched off: gone")
ex('NS.db.plateRange = nil; TARGET = false; fire("PLAYER_TARGET_CHANGED"); NS.StartMove(true)')
check(ev('WatchXRange:IsShown()') and ev('WatchXRangeLabel and WatchXRangeLabel:IsShown()'), "unlocked: an example to place, with its label")
check(ev('WatchXRangeLabel:GetAlpha()') == 0, "names over the bars: off unless you switch them on")
ex('WatchXLockBar.names:GetScript("OnClick")(WatchXLockBar.names)')
check(ev('WatchXRangeLabel:GetAlpha()') == 1 and ev('NS.db.moveLabels') == True, "Names on the Lock bar: shown")
ex('WatchXLockBar.names:GetScript("OnClick")(WatchXLockBar.names)')
check(ev('WatchXRangeLabel:GetAlpha()') == 0 and ev('NS.db.moveLabels') is None, "and off again")
ex('NS.StopMove()')
check(not ev('WatchXRange:IsShown()'), "locked, no target: gone")
ex('TARGET = true; fire("PLAYER_TARGET_CHANGED"); CHATLINES = {}; SlashCmdList.WATCHX("range")')
check(any("swing range" in str(l) for l in ev('CHATLINES').values()), "/wx range: what the game answers")
# a mob Polymorph doesn't work on (undead, elemental): the game says "out of range" for it – Frostbolt reaching, it's in
ex('DIST = 25; fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('you()').startswith("In range") and ev('you()').endswith("30 yd"), "Polymorph 'out of range' on it, Frostbolt reaching: in range: " + str(ev('you()')))
ex('DIST = 3; tick(0.3, 0.1)')
# in a fight the game shuts CheckInteractDistance off for addons (ADDON_ACTION_BLOCKED "UNKNOWN()"): never asked then
ex('ASKED = 0; CheckInteractDistance = function() ASKED = ASKED + 1; return true end; COMBAT = true; tick(1, 0.1)')
check(ev('ASKED') == 0, "in a fight: CheckInteractDistance not asked (%s times)" % ev('ASKED'))
ex('COMBAT = false; tick(0.5, 0.1)')
check(ev('ASKED') > 0, "out of the fight: asked again")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("range:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
