# Racials (Gear & trinkets): your race's spells on buttons of their own, like your trinkets. Off unless turned on.
# What the spellbook calls "Racial" (not passive, not one still to come) and your race's known ones by name, your
# race's first. Each a spell button of the game's guarded kind (click to use, in a fight too), its cooldown on it (not
# the global one), a short tooltip, Shift-right-click for the settings. Unlock bars: a box to drag, snapped like the
# others, its own size; spots to see it by with none known. A new racial learned: a button for it (after a fight).
import sys
from harness import load, errors

STUBS = r'''
function UnitRace() return "Undead", "Scourge" end
BOOK = {
  { name = "Attack", subName = "", spellID = 6603, itemType = 1 },
  { name = "Cannibalize", subName = "Racial", spellID = 20577, iconID = 136187, itemType = 1 },
  { name = "Shadow Resistance", subName = "Racial Passive", spellID = 20579, isPassive = true, itemType = 1 },
  { name = "Will of the Forsaken", subName = "Racial", spellID = 7744, iconID = 136187, itemType = 1 },
  { name = "Arcane Torrent", subName = "Racial", spellID = 28730, iconID = 136222, itemType = 1 },
  { name = "Shadowbolt", subName = "Rank 1", spellID = 686, itemType = 1 },
  { name = "Future Racial", subName = "Racial", spellID = 99999, itemType = 2 },
}
Enum = Enum or {}
Enum.SpellBookSpellBank = { Player = 0 }
Enum.SpellBookItemType = { Spell = 1, FutureSpell = 2 }
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
  GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
  GetSpellBookItemInfo = function(i) return BOOK[i] end }
SCD = {}
C_Spell.GetSpellCooldown = function(id)
  if HIDE then   -- (a fight: the game hides start and length, says only whether one runs and whether it's the global one)
    local h = HIDE[id] or { false }
    local st, d = 4242.125, 120.0625; SECRET[st] = true; SECRET[d] = true
    return { startTime = st, duration = d, isActive = h[1], isOnGCD = h[2] }
  end
  local c = SCD[id] if c then return { startTime = c[1], duration = c[2] } end return { startTime = 0, duration = 0 } end
C_Spell.GetSpellCooldownDuration = function(id, noGCD) return { spell = id, noGCD = noGCD } end
function GetSpellBaseCooldown(id) if id == 20577 then return 120000, 0 end return 0, 0 end
C_Spell.GetSpellDescription = function(id) if id == 7744 then return "Removes any Charm, Fear and Sleep effect." end return "" end
function IsShiftKeyDown() return SHIFT == true end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.Gear.Set(true); tick(0.3, 0.1)')
check(ev('WatchXGearRacials == nil or not WatchXGearRacials:IsShown()'), "Gear & trinkets on: no racials until you turn them on")
ex('NS.Gear.SetOpt("gearRacial", true); tick(0.3, 0.1)')
check(ev('WatchXGearRacials ~= nil and WatchXGearRacials:IsShown()'), "Racials on: its bar")
names = [str(ev('WatchXRacial%d.spell[1]' % i)) for i in (1, 2, 3)]
check(names == ["Will of the Forsaken", "Cannibalize", "Arcane Torrent"], "your race's in their order, then any other the book calls racial (%s)" % names)
check(ev('WatchXRacial4 == nil or not WatchXRacial4:IsShown()'), "…not a passive, not one still to come, not your other spells")
check(ev('WatchXRacial1:GetAttribute("type")') == "macro" and ev('WatchXRacial1:GetAttribute("macrotext")') == "/stopcasting\n/cast Will of the Forsaken"
      and ev('WatchXRacial2:GetAttribute("macrotext")') == "/stopcasting\n/cast Cannibalize",
      "each a button of the game's kind (click to use, in a fight too) – Stop your cast (on to begin with): pressed mid-cast, the cast stopped and it cast at once")
ex('NS.OpenWindow("gear"); local c = WatchXGearOptions.stopCast; c:SetChecked(false); c:GetScript("OnClick")(c); WatchXGearOptions:Hide()')
check(ev('NS.db.gearStopCast') is False and ev('WatchXRacial1:GetAttribute("type")') == "spell" and ev('WatchXRacial1:GetAttribute("spell")') == "Will of the Forsaken"
      and ev('WatchXRacial1:GetAttribute("macrotext")') is None, "…Stop your cast off: the game's plain spell button (it waits out your cast)")
ex('NS.db.gearStopCast = nil; NS.Gear.Layout()')
check(ev('WatchXRacial1:GetAttribute("type")') == "macro", "…on again: stops the cast again")
ex('COMBAT = true; NS.db.gearStopCast = false; NS.Gear.Layout()')
check(ev('WatchXRacial1:GetAttribute("type")') == "macro", "…switched in a fight: left as it is (a guarded button) …")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.3, 0.1)')
check(ev('WatchXRacial1:GetAttribute("type")') == "spell", "…and changed as the fight ends")
ex('NS.db.gearStopCast = nil; NS.Gear.Layout()')
check(ev('WatchXRacial1:GetAttribute("shift-type2")') == "macro" and ev('WatchXRacial1:GetAttribute("shift-macrotext2")') == "",
      "…Shift-right-click: nothing for the game to do")
check(ev('WatchXGearRacials:GetWidth()') == 3 * 44 + 2 * ev('NS.Gear.Gap("racial")'), "all in a row, the size and spacing of your action buttons (%s)" % ev('WatchXGearRacials:GetWidth()'))
check(ev('WatchXRacial1.icon:GetTexture()') == 136187, "its icon from the spellbook")
# its cooldown: shown, the global one not
ex('SCD[7744] = { T - 10, 120 }; SCD[20577] = { T, 1.5 }; fire("SPELL_UPDATE_COOLDOWN"); tick(0.1, 0.1)')
check(ev('WatchXRacial1.cdEnd ~= nil') and ev('WatchXRacial2.cdEnd == nil'), "its cooldown on it, not the global cooldown")
# the tooltip: its name, what it does, the cooldown
ex('WatchXRacial1:GetScript("OnEnter")(WatchXRacial1)')
tip = [str(ev('WatchXGearTip.fs[%d]:GetText()' % i)) for i in (1, 2, 3)]
check(tip[0] == "Will of the Forsaken" and "Charm" in tip[1] and tip[2].startswith("Cooldown"), "a short tooltip: name, what it does, cooldown (%s)" % tip)
ex('WatchXRacial1:GetScript("OnLeave")(WatchXRacial1)')
ex('NS.db.gearTips = "off"; WatchXGearTip:Hide(); WatchXRacial1:GetScript("OnEnter")(WatchXRacial1)')
check(not ev('WatchXGearTip:IsShown()'), "…tooltips off: none")
ex('NS.db.gearTips = nil')
# in a fight (the game hides the cooldown's start and length): its sweep from the game's own timer, its time left kept
check(ev('(NS.Gear.raceFull or {})["Will of the Forsaken"]') == 120, "its cooldown's length, as seen out of a fight")
ex('WOTF_END = WatchXRacial1.cdEnd; COMBAT = true; HIDE = { [7744] = { true, true }, [20577] = { true, true }, [28730] = { true, true } }')
ex('tick(5); fire("SPELL_UPDATE_COOLDOWN"); tick(0.1, 0.1)')
check(ev('WatchXRacial1.cdEnd == WOTF_END') and ev('WatchXRacial1.cd:IsShown()'),
      "a fight, another spell cast: the one already counting keeps its time, not wiped")
check(ev('WatchXRacial1.cd.__cdObj ~= nil and WatchXRacial1.cd.__cdObj.spell == 7744 and WatchXRacial1.cd.__cdObj.noGCD == true'),
      "…its sweep from the game's own timer, the global cooldown left out")
check(ev('WatchXRacial2.cdEnd == nil') and ev('WatchXRacial3.cdEnd == nil'), "…only the global cooldown on the others: no time on them")
# used in the fight: its time from that moment, its length the spell's own (never seen out of a fight)
ex('HIDE[20577] = { true, false }; fire("SPELL_UPDATE_COOLDOWN"); tick(0.1, 0.1)')
left = ev('WatchXRacial2.cdEnd and (WatchXRacial2.cdEnd - GetTime()) or 0')
check(119 < left <= 120, "a racial used in the fight: its cooldown on it, counting from then (%s s left)" % left)
check(ev('WatchXRacial2.cd:IsShown() and WatchXRacial2.cd.__cdObj ~= nil and WatchXRacial2.cd.__cdObj.spell == 20577'), "…its sweep too")
ex('tick(30); fire("SPELL_UPDATE_COOLDOWN"); tick(0.1, 0.1)')
left2 = ev('WatchXRacial2.cdEnd and (WatchXRacial2.cdEnd - GetTime()) or 0')
check(89 < left2 <= 90, "…the game says so again later: its time kept, not started over (%s s left)" % left2)
# the cooldown over (the game says none runs): none on it
ex('HIDE[20577] = { false }; fire("SPELL_UPDATE_COOLDOWN"); tick(0.1, 0.1)')
check(ev('WatchXRacial2.cdEnd == nil') and not ev('WatchXRacial2.cd:IsShown()'), "none running any more: none on it")
ex('HIDE = nil; COMBAT = false; SCD = {}; fire("SPELL_UPDATE_COOLDOWN"); tick(0.1, 0.1)')
check(ev('WatchXRacial1.cdEnd == nil'), "out of the fight: as the game says again")
# each cast: only the racials painted again (the rest are items: their own news), the cooldowns not set again
ex(r'''
PAINTS, RACES, SETS = 0, 0, 0
local oP, oR = NS.Gear.Paint, NS.Gear.PaintRace
NS.Gear.Paint = function(...) PAINTS = PAINTS + 1 return oP(...) end
NS.Gear.PaintRace = function(...) RACES = RACES + 1 return oR(...) end
local oS = methods.SetCooldown
methods.SetCooldown = function(...) SETS = SETS + 1 return oS(...) end
SCD[20577] = { T - 10, 120 }; fire("SPELL_UPDATE_COOLDOWN"); tick(0.1, 0.1); SETS = 0
for i = 1, 5 do fire("SPELL_UPDATE_COOLDOWN") end; tick(0.1, 0.1)
for i = 1, 5 do fire("SPELL_UPDATE_COOLDOWN"); tick(0.1, 0.1) end
NS.Gear.Paint, NS.Gear.PaintRace, methods.SetCooldown = oP, oR, oS
''')
check(ev('PAINTS') == 0 and ev('RACES') == 7, "each cast: only your racials painted again, a burst once (%s full, %s racials)" % (ev('PAINTS'), ev('RACES')))
check(ev('SETS') == 0, "…a cooldown already on the button not set again (%s)" % ev('SETS'))
# Shift-right-click: its settings
ex('SHIFT = true; WatchXRacial2:GetScript("OnClick")(WatchXRacial2, "RightButton", false); SHIFT = false')
check(ev('NS.SettingsShown()') == "gear", "Shift-right-click: Settings > Gear & trinkets")
check(ev('(function() for _, f in ipairs(FRAMES) do if f.nameFS and f.nameFS:GetText() == "Racials" then return f.get == nil end end return false end)()') is not False,
      "the page has a Racials switch")
# a new racial learned: a button for it, after a fight
ex('table.insert(BOOK, { name = "Berserking", subName = "Racial", spellID = 26297, itemType = 1 }); COMBAT = true; fire("SPELLS_CHANGED")')
check(ev('WatchXRacial4 == nil or not WatchXRacial4:IsShown()'), "a new one learned in a fight: not yet (a guarded button)")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.2, 0.1)')
check(ev('WatchXRacial4 ~= nil and WatchXRacial4:IsShown() and WatchXRacial4.spell[1] == "Berserking"'), "…the fight over: its button")
# Unlock bars: a box, its own look, snapped like the others
ex('NS.StartMove(); tick(0.2, 0.1)')
check(ev('WatchXGearRacials.box:IsShown()'), "Unlock bars: a box to drag")
ex('WatchXGearRacials.box:GetScript("OnEnter")(WatchXGearRacials.box); WatchXGearTools.Size.plus:GetScript("OnClick")(WatchXGearTools.Size.plus)')
check(ev('NS.db.gearRacialSize') == 46 and ev('WatchXRacial1:GetWidth()') == 46 and ev('WatchXGearTrinket1:GetWidth()') == 44,
      "…its own size, not the trinkets'")
src = open(__file__.replace("tests/racials_test.py", "UI.lua"), encoding="utf-8").read()
check('"WatchXGearRacials"' in src and 'WatchXGearRacials = { "Racials", "gear"' in src, "lines up with the others, and in the Gear group of Unlock bars")
ex('NS.StopMove(); tick(0.2, 0.1)')
# none known (another race, none in the book): nothing, but two spots in Unlock bars
ex('BOOK = {}; NS.Gear.racials = nil; NS.Gear.Layout()')
check(not ev('WatchXGearRacials:IsShown()'), "none known: no bar")
ex('NS.StartMove(); tick(0.2, 0.1)')
check(ev('WatchXGearRacials:IsShown() and WatchXRacial1:IsShown() and WatchXRacial2:IsShown() and not WatchXRacial3:IsShown()'),
      "…in Unlock bars: two spots to see it by")
ex('NS.StopMove(); tick(0.2, 0.1)')
# off
ex('NS.Gear.SetOpt("gearRacial", false)')
check(not ev('WatchXGearRacials:IsShown()'), "Racials off: gone")
news = open(__file__.replace("tests/racials_test.py", "WhatsNew.lua"), encoding="utf-8").read()
check('"Racials on buttons"' in news, "a line in What's new")
check(not errors(ev), "no errors (%s)" % errors(ev)[:3])
if fails:
    print("%d FAILED" % len(fails)); raise SystemExit(1)
print("all racials checks passed")
