# Rebuff icons: a pulsing icon for each of your class's buffs you're missing (click: cast it on yourself);
# alternatives; spells you don't know left out; row or column; not changed in a fight.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
CLASS = "MAGE"
UnitClass = function(u) return "Mage", CLASS end
KNOWN = { ["Ice Armor"] = 101, ["Frost Armor"] = 102, ["Arcane Intellect"] = 103, ["Arcane Brilliance"] = 104 }
C_Spell.GetSpellInfo = function(n) if KNOWN[n] then return { name = n, iconID = KNOWN[n] } end end
C_Spell.GetSpellTexture = function(n) return KNOWN[n] end
GetSpellInfo = function(n) if KNOWN[n] then return n end end
INST = 0
function A(name) INST = INST + 1; return { name = name, spellId = 1, auraInstanceID = INST, expirationTime = T + 1500, duration = 1800, applications = 0 } end
-- like the game: a buff that went is named in UNIT_AURA's news (its aura instance)
do
  local mt = getmetatable(_G); local set = mt.__newindex
  mt.__newindex = function(t, k, v)
    if k ~= "AURAS" then return set(t, k, v) end
    local now, gone = {}, {}
    for _, a in ipairs(v) do if a.auraInstanceID then now[a.auraInstanceID] = true end end
    for _, a in ipairs(AURAS or {}) do if a.auraInstanceID and not now[a.auraInstanceID] then gone[#gone + 1] = a.auraInstanceID end end
    set(t, k, v)
    if #gone > 0 then fire("UNIT_AURA", "player", { removedAuraInstanceIDs = gone }) end
  end
end
function shown() local t = {} for _, b in ipairs(WatchXRebuff and WatchXRebuff.icons or {}) do if b:IsShown() then t[#t + 1] = b.line end end return table.concat(t, ",") end
AURAS = { A("Arcane Intellect") }
NS.AddRebuff("Ice Armor / Frost Armor"); NS.AddRebuff("Arcane Intellect / Arcane Brilliance"); NS.AddRebuff("Mage Armor")
tick(1, 0.5)
''')
check(ev('shown()') == "Ice Armor / Frost Armor", "missing Ice Armor: its icon (AI is up, Mage Armor isn't known): " + str(ev('shown()')))
b1 = 'WatchXRebuff.icons[1]'
check(ev(b1 + ':GetAttribute("spell1")') == "Ice Armor", "click casts the first one you know")
check(ev(b1 + '.pulse:IsPlaying()'), "it pulses")
ex('AURAS = { A("Arcane Intellect"), A("Frost Armor") }; tick(1, 0.5)')
check(ev('WatchXRebuff:IsShown()') == False, "an alternative is up: nothing missing, no icons")
ex('NS.db.rebuffAll = true; NS.RefreshRebuff()')
check(ev('shown()') == "Ice Armor / Frost Armor,Arcane Intellect / Arcane Brilliance", "'also the ones you have': both, dimmed")
check(not ev(b1 + '.pulse:IsPlaying()'), "the ones you have don't pulse")
w, h = ev('WatchXRebuff:GetWidth()'), ev('WatchXRebuff:GetHeight()')
ex('NS.db.rebuffVertical = true; NS.RefreshRebuff()')
w2, h2 = ev('WatchXRebuff:GetWidth()'), ev('WatchXRebuff:GetHeight()')
check(w > h and h2 > w2, "a row, or a column (%dx%d -> %dx%d)" % (w, h, w2, h2))
ex('NS.db.rebuffAll = false; NS.db.rebuffVertical = false')
# in a fight: left as it was (the buffs can't be read, the icons can't change)
ex('AURAS = { A("Arcane Intellect"), A("Frost Armor") }; NS.RefreshRebuff()')
ex('local old = InCombatLockdown; InCombatLockdown = function() return true end; AURAS = {}; NS.RefreshRebuff(); FIGHT = WatchXRebuff:IsShown(); InCombatLockdown = old')
check(ev('FIGHT') == False, "in a fight: not changed")
ex('tick(4, 0.5)')
check(ev('shown()') == "Ice Armor / Frost Armor,Arcane Intellect / Arcane Brilliance", "after it: both missing")
# "in combat" that lingers (no fight lockdown, the buffs readable): not frozen – Ice Armor cast, its icon goes
ex('NS.db.rebuffAll = false; AURAS = { A("Arcane Intellect") }; tick(4, 0.5)')
check(ev('shown()') == "Ice Armor / Frost Armor", "before: Ice Armor missing")
ex('INFIGHT = true; AURAS = { A("Arcane Intellect"), A("Ice Armor") }; fire("UNIT_AURA", "player"); tick(6, 0.5)')
check(ev('WatchXRebuff:IsShown()') == False, "still 'in combat' (no fight lockdown), Ice Armor read: its icon gone")
ex('AURAS = { { spellId = nil, name = nil } }; fire("UNIT_AURA", "player"); tick(6, 0.5)')
check(ev('WatchXRebuff:IsShown()') == False, "'in combat' with the buffs hidden: left as it is")
ex('INFIGHT = false; AURAS = { A("Arcane Intellect"), A("Ice Armor") }; fire("UNIT_AURA", "player"); tick(6, 0.5)')
# one buff whose name the game hides (dungeons): the rest still count, the icons don't freeze as "missing"
ex('AURAS = { A("Arcane Intellect"), A("Frost Armor"), { expirationTime = 0 } }; NS.auraGen = (NS.auraGen or 0) + 1; NS.RefreshRebuff()')
check(ev('WatchXRebuff:IsShown()') == False, "a hidden buff beside them: both up, no icons (was stuck on 'missing')")
ex('AURAS = { A("Frost Armor"), { expirationTime = 0 } }; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('WatchXRebuff:IsShown()') == False, "AI not read and the game can't be asked by name: not nagged about (it may be the hidden one)")
ex('C_UnitAuras.GetAuraDataBySpellName = function(u, n) for _, a in ipairs(AURAS) do if a.name == n then return a end end end; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('WatchXRebuff:IsShown()') == False, "asked by name, the game says no – but buffs are hidden (a dungeon), its no isn't trusted: not nagged")
ex('C_UnitAuras.GetAuraDataBySpellName = function(u, n) if n == "Arcane Intellect" then return {} end end; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('WatchXRebuff:IsShown()') == False, "asked by name: AI is the hidden one, it's up")
ex('C_UnitAuras.GetAuraDataBySpellName = function(u, n) for _, a in ipairs(AURAS) do if a.name == n then return a end end end; AURAS = { A("Frost Armor") }; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('shown()') == "Arcane Intellect / Arcane Brilliance", "nothing hidden: AI really is missing, shown")
ex('C_UnitAuras.GetAuraDataBySpellName = nil; C_Spell.GetSpellName = function(id) if id == 777 then return "Arcane Intellect" end end')
ex('AURAS = { A("Frost Armor"), { spellId = 777, expirationTime = 0 } }; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('WatchXRebuff:IsShown()') == False, "name hidden, spell ID not: named from the spell, it's up")
ex('C_Spell.GetSpellName = nil')
# Forever can leave buffs you have out of a read (a dungeon, after a fight): Ice Armor and Arcane Intellect were
# asked for while both were up. Seen with time left, they stay on until the game says they went, their time, or death.
ex('AURAS = { A("Arcane Intellect"), A("Ice Armor") }; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('WatchXRebuff:IsShown()') == False, "both up: no icons")
ex('READ = C_UnitAuras.GetAuraDataByIndex; C_UnitAuras.GetAuraDataByIndex = function() return nil end; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('WatchXRebuff:IsShown()') == False, "a read that leaves both out, no word they went: still on, no icons (was: both asked for)")
ex('fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { AURAS[2].auraInstanceID } }); tick(1, 0.5)')
check(ev('shown()') == "Ice Armor / Frost Armor", "the game says Ice Armor went: its icon")
ex('C_UnitAuras.GetAuraDataByIndex = READ; AURAS = { A("Arcane Intellect"), A("Ice Armor") }; tick(1, 0.5)')
check(ev('WatchXRebuff:IsShown()') == False, "cast again: gone")
# a dispel in a fight: its combat text "<Ice Armor> fades" – missing after the fight
ex('''InCombatLockdown = function() return true end
GetCurrentCombatTextEventInfo = function() return "Ice Armor" end
C_UnitAuras.GetAuraDataByIndex = function() return nil end
fire("COMBAT_TEXT_UPDATE", "AURA_END")
InCombatLockdown = function() return false end
fire("PLAYER_REGEN_ENABLED"); tick(4, 0.5)''')
check(ev('shown()') == "Ice Armor / Frost Armor", "dispelled in a fight (its combat text): missing after it")
ex('C_UnitAuras.GetAuraDataByIndex = READ; AURAS = { A("Arcane Intellect"), A("Ice Armor") }; tick(1, 0.5)')
ex('fire("PLAYER_DEAD"); C_UnitAuras.GetAuraDataByIndex = function() return nil end; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('shown()') == "Ice Armor / Frost Armor,Arcane Intellect / Arcane Brilliance", "after dying nothing is kept: both asked for")
# in a fight a buff that comes on you quiets its icon at once (the icons themselves wait for the fight's end)
ex('''InCombatLockdown = function() return true end
fire("UNIT_AURA", "player", { addedAuras = { { name = "Ice Armor", spellId = 101, isHelpful = true, auraInstanceID = 900 } } })''')
check(ev(b1 + ':GetAlpha()') == 0 and not ev(b1 + '.pulse:IsPlaying()') and ev(b1 + ':IsShown()'),
      "Ice Armor on in a fight: its icon quiet at once (alpha %s), still laid out" % ev(b1 + ':GetAlpha()'))
check(ev('WatchXRebuff.icons[2]:GetAlpha()') == 1, "Arcane Intellect's stays")
ex('InCombatLockdown = function() return false end; C_UnitAuras.GetAuraDataByIndex = READ; AURAS = { A("Arcane Intellect"), A("Ice Armor") }; tick(4, 0.5)')
check(ev('WatchXRebuff:IsShown()') == False, "after the fight: laid out again, nothing missing")
# a read that fails part way is unsure, not "no more buffs"
ex('C_UnitAuras.GetAuraDataByIndex = function(u, i) if i == 1 then error("hidden") end end; R = NS.ReadBuffs(); C_UnitAuras.GetAuraDataByIndex = READ')
check(ev('R.unreadable') == True, "a read that errors: unsure")
# another class: its own list
ex('CLASS = "WARRIOR"; KNOWN = { ["Battle Shout"] = 201 }; NS.RefreshRebuff()')
check(not ev('WatchXRebuff:IsShown()'), "a warrior: the mage's list doesn't show")
# the settings page: quick add for your class
ex('if not WatchXRebuffOptions then NS.BuildRebuffSettings() end; WatchXRebuffOptions:GetScript("OnShow")(WatchXRebuffOptions)')
sug = ev('(function() local t = {} for _, c in ipairs(WatchXRebuffOptions.sugs) do if c:IsShown() then t[#t + 1] = c.line end end return table.concat(t, ",") end)()')
print("    quick add:", sug)
check(sug == "Battle Shout", "quick add: the warrior's that you know")
ex('for _, c in ipairs(WatchXRebuffOptions.sugs) do if c:IsShown() then c:GetScript("OnClick")(c) end end')
check(ev('NS.RebuffList()[1]') == "Battle Shout", "one click adds it")
# a rogue: poisons are weapon enchants – every one in your bags, found by its text (WoW Forever's, any name, any
# rank); left-click puts the default on, right-click picks the default; MH / OH always shown (faded while on)
ex(r"""
CLASS = "ROGUE"; KNOWN = {}
NS.db.rebuffAll = false
ITEMS = { [6947] = "Instant Poison", [6949] = "Instant Poison II", [2892] = "Deadly Poison", [3775] = "Crippling Poison", [2589] = "Linen Cloth" }
BAGS = { 6947, 6949, 2892, 3775, 2589 }
-- like WoW Forever: no GetContainerItemID – the bags are read with GetContainerItemInfo (name and count in it)
C_Container.GetContainerItemID = nil
C_Container.GetContainerItemInfo = function(bag, slot)
  local id = bag == 0 and BAGS[slot]
  if id then return { itemID = id, itemName = ITEMS[id], stackCount = 20 } end
end
C_Item.GetItemNameByID = function(id) return nil end   -- (names not loaded: they come from the bag slot)
GetItemInfo = function(id) return ITEMS[id] end
C_TooltipInfo.GetHyperlink = function(link)
  local id = tonumber(link:match("item:(%d+)"))
  if id and ITEMS[id] and ITEMS[id]:find("Poison") then
    return { lines = { { leftText = ITEMS[id] }, { leftText = "Use: Coats a weapon with poison that lasts for 30 minutes." } } }
  end
  return { lines = { { leftText = ITEMS[id] or "?" } } }
end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, 1, 2, 2 end   -- a weapon
GetInventoryItemID = function(u, slot) if slot == 16 or slot == 17 then return 5000 + slot end end
ENCH = { false, false }
GetWeaponEnchantInfo = function() return ENCH[1], 1740000, 60, 0, ENCH[2], 900000, 0, 0 end   -- (60 charges on the main hand)
C_TooltipInfo.GetInventoryItem = function(u, slot) return { lines = { { leftText = "Some Dagger" }, { leftText = (slot == 16 and "Instant Poison II" or "Deadly Poison") .. " (29 min)" } } } end
NS.db.rebuff.ROGUE = { "Main hand: Instant Poison / Deadly Poison / Crippling Poison", "Off hand: Deadly Poison / Instant Poison" }
NS.RebuffBagsChanged(); NS.RefreshRebuff()
""")
check(ev('shown()') == "Main hand: Instant Poison / Deadly Poison / Crippling Poison,Off hand: Deadly Poison / Instant Poison", "no poison on either: both icons")
check(str(ev('WatchXRebuff.icons[1]:GetAttribute("macrotext1")')) == "/use item:6947\n/use 16", "left-click: Instant onto the main hand (by item ID)")
check(str(ev('WatchXRebuff.icons[2]:GetAttribute("macrotext1")')) == "/use item:2892\n/use 17", "and Deadly onto the off hand")
check(ev('WatchXRebuff.icons[1].hand:GetText()') == "MH" and ev('WatchXRebuff.icons[2].hand:GetText()') == "OH", "MH / OH on them")
check(ev('WatchXRebuffGroup100 ~= nil and WatchXRebuff.icons[1]:GetParent() == WatchXRebuffGroup100 and WatchXRebuff.icons[2]:GetParent() == WatchXRebuffGroup100'),
      "MH / OH: a spot of their own on the screen, not with the other buffs")
ex('NS.RebuffJoin()')
check(ev('WatchXRebuff.icons[1]:GetParent() == WatchXRebuff'), "'link them all again': the weapons too, into the main row")
ex('NS.db.rebuffSpots.ROGUE = {}; NS.RefreshRebuff()')
# right-click: every poison in your bags (all ranks, not the cloth), with how many; pick one
ex('B1 = WatchXRebuff.icons[1]; B1:GetScript("PostClick")(B1, "RightButton")')
menu = ev('(function() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = tostring(b:GetText()) end end return table.concat(t, " | ") end)()')
print("    right-click:", menu)
check(menu.count("Poison") == 4 and "Instant Poison II" in menu and "Linen" not in menu and "x20" in menu, "right-click: all 4 poisons with counts, nothing else")
ex('fire("GLOBAL_MOUSE_DOWN", "LeftButton")')
check(not ev('WatchXMenu:IsShown()'), "a click anywhere else (the world too) – also the first time it opened: the picker gone")
ex('B1:GetScript("PostClick")(B1, "RightButton")')
ex('for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() and tostring(b:GetText()):find("Crippling") then b:GetScript("OnClick")(b) end end')
check(str(ev('WatchXRebuff.icons[1]:GetAttribute("macrotext1")')) == "/use item:3775\n/use 16", "picked: left-click puts Crippling on from now on")
ex('NS.RebuffPick(NS.RebuffList()[1], "Instant Poison II"); NS.RefreshRebuff()')
check(str(ev('WatchXRebuff.icons[1]:GetAttribute("macrotext1")')) == "/use item:6949\n/use 16", "any rank can be the default")
# on: still shown (faded), with the icon of what's on and its minutes
ex('ENCH = { true, false }; NS.RefreshRebuff()')
check(ev('shown()').startswith("Main hand"), "main hand on: still shown")
check(ev('WatchXRebuff.icons[1]:GetAlpha()') < 0.6 and ev('WatchXRebuff.icons[1].left:GetText()') == "29 m", "faded, with 29 m under it")
check(ev('WatchXRebuff.icons[1].charges:GetText()') == "60", "and its charges: 60")
check(ev('WatchXRebuff.icons[2]:GetAlpha()') == 1 and ev('WatchXRebuff.icons[2].charges:GetText()') == "", "the missing one: full, no charges")
check(ev('WatchXRebuff.icons[1].onName') == "Instant Poison II", "it knows what's on: Instant Poison II")
ex('NS.db.rebuffWeaponAlways = false; NS.RefreshRebuff()')
check(ev('shown()') == "Off hand: Deadly Poison / Instant Poison", "'always show' off: only the missing one")
ex('NS.db.rebuffWeaponAlways = nil')
ex('C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, 1, 4, 6 end; ENCH = { false, false }; NS.RefreshRebuff()')
check(ev('shown()') == "Main hand: Instant Poison / Deadly Poison / Crippling Poison", "a shield in the off hand: no OH icon")
ex('C_Item.GetItemInfoInstant = function(id) return id, nil, nil, nil, 1, 2, 2 end; NS.RefreshRebuff()')
ex('if not WatchXRebuffOptions then NS.BuildRebuffSettings() end; NS.db.rebuff.ROGUE = {}; WatchXRebuffOptions:GetScript("OnShow")(WatchXRebuffOptions)')
sug = ev('(function() local t = {} for _, c in ipairs(WatchXRebuffOptions.sugs) do if c:IsShown() then t[#t + 1] = c.line:sub(1, 9) end end return table.concat(t, ",") end)()')
check(sug == "Main hand,Off hand:", "a rogue's quick add: main hand and off hand poison " + str(sug))
# a poison typed as a buff: a weapon line, the one you typed picked; main hand, then off hand
ex('NS.db.rebuff.ROGUE = nil; NS.db.rebuffPick = nil; NS.AddRebuff("Instant Poison IV"); NS.AddRebuff("Deadly Poison V")')
l1, l2 = str(ev('NS.RebuffList()[1]')), str(ev('NS.RebuffList()[2]'))
check(l1.startswith("Main hand: Instant Poison / Deadly Poison") and "Crippling Poison" in l1, "typed: main hand, all the poisons, Instant first")
check(l2.startswith("Off hand: Deadly Poison / Instant Poison"), "then the off hand, Deadly first")
# typed again with both hands listed: nothing added, so no "added" line and the pick stays
ex('CHATLINES = {}; NS.db.rebuffPick["Main hand: Instant Poison / Deadly Poison / Crippling Poison"] = "Instant Poison III"')
check(not ev('NS.AddRebuff("Instant Poison IV")') and ev('#CHATLINES') == 0
      and ev('NS.db.rebuffPick["Main hand: Instant Poison / Deadly Poison / Crippling Poison"]') == "Instant Poison III",
      "a weapon buff already listed: no message, the pick kept " + str(ev('CHATLINES[1]')))
ex('NS.db.rebuff.ROGUE = { "Instant Poison IV", "Instant Poison III" }')
check(str(ev('NS.RebuffList()[1]')).startswith("Main hand: Instant Poison /") and str(ev('NS.RebuffList()[2]')).startswith("Off hand: Instant Poison /"),
      "lines added before: fixed the same way")
ex('NS.RefreshRebuff()')
check(str(ev('WatchXRebuff.icons[1]:GetAttribute("macrotext1")')) == "/use item:6949\n/use 16", "Instant Poison IV picked but not in the bags: another Instant rank you have")
ex('WatchXRebuffOptions:GetScript("OnShow")(WatchXRebuffOptions)')
# WoW Forever: every rank has the same name ("Instant Poison"), told apart by the level it needs; picked by item ID
ex(r"""
ITEMS = { [7047] = "Instant Poison", [7049] = "Instant Poison", [7050] = "Instant Poison", [2892] = "Deadly Poison", [9001] = "Anesthetic Poison" }
LEVELS = { [7047] = 20, [7049] = 28, [7050] = 36, [2892] = 30, [9001] = 52 }
BAGS = { 7047, 7049, 2892 }
REAGENT = { 7050, 9001 }
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 5
local num = C_Container.GetContainerNumSlots
C_Container.GetContainerNumSlots = function(bag) if bag == 5 then return 2 end return num(bag) end
C_Container.GetContainerItemInfo = function(bag, slot)
  local id = (bag == 0 and BAGS[slot]) or (bag == 5 and REAGENT[slot])
  if id then return { itemID = id, itemName = ITEMS[id], stackCount = 10 } end
end
C_TooltipInfo.GetHyperlink = function(link)
  local id = tonumber(link:match("item:(%d+)"))
  if id and ITEMS[id] then
    return { lines = { { leftText = ITEMS[id] }, { leftText = "Requires Level " .. LEVELS[id] },
      { leftText = "Use: Coats a weapon with poison that lasts for 30 minutes." } } }
  end
end
ENCH = { false, false }
NS.db.rebuffPick, NS.db.rebuffPickID = nil, nil
NS.db.rebuff.ROGUE = { "Main hand: Instant Poison / Deadly Poison", "Off hand: Deadly Poison / Instant Poison" }
NS.RebuffBagsChanged(); NS.RefreshRebuff()
""")
check(str(ev('WatchXRebuff.icons[1]:GetAttribute("macrotext1")')) == "/use item:7050\n/use 16", "same name: the highest rank by default (lvl 36, from the reagent bag)")
ex('B1 = WatchXRebuff.icons[1]; B1:GetScript("PostClick")(B1, "RightButton")')
menu = ev('(function() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = tostring(b:GetText()) end end return table.concat(t, " | ") end)()')
print("    right-click:", menu)
check(menu.count("Instant Poison") == 3 and "lvl 20" in menu and "lvl 28" in menu and "lvl 36" in menu, "all 3 Instant Poisons, each with its level")
check("Anesthetic Poison" in menu, "a poison not in any list (found by its text, in the reagent bag)")
ex('for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() and tostring(b:GetText()):find("lvl 28") then b:GetScript("OnClick")(b) end end')
check(str(ev('WatchXRebuff.icons[1]:GetAttribute("macrotext1")')) == "/use item:7049\n/use 16", "picked the lvl 28 one: that very one is put on")
# its text without the Use: line yet (not loaded): not a "no" for good
ex(r"""
ITEMS[9100] = "Mind-numbing Poison"; LEVELS[9100] = 24; BAGS[4] = 9100
HALF = true
local full = C_TooltipInfo.GetHyperlink
C_TooltipInfo.GetHyperlink = function(link)
  if HALF and link == "item:9100" then return { lines = { { leftText = "Mind-numbing Poison" } } } end
  return full(link)
end
C_Item.GetItemSpell = function(id) if id == 9100 then return "Mind-numbing Poison", 5761 end end
NS.RebuffBagsChanged(); NS.RefreshRebuff()
""")
ex('B1 = WatchXRebuff.icons[1]; B1:GetScript("PostClick")(B1, "RightButton")')
menu = ev('(function() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = tostring(b:GetText()) end end return table.concat(t, " | ") end)()')
check("Mind-numbing" in menu, "text not loaded yet: found by its name")
ex('HALF = false; NS.RebuffBagsChanged(); NS.RefreshRebuff()')
menu = ev('(function() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = tostring(b:GetText()) end end return table.concat(t, " | ") end)()')
ex('B1:GetScript("PostClick")(B1, "RightButton")')
menu = ev('(function() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = tostring(b:GetText()) end end return table.concat(t, " | ") end)()')
check("Mind-numbing Poison |cffaaaaaa(lvl 24)" in menu, "and later with its level")
# "or…": the class's whole list, ticked = in this line; tick to add (it leaves its own line), untick to take out
ex(r"""
CLASS = "MAGE"; KNOWN = { ["Ice Armor"] = 101, ["Frost Armor"] = 102, ["Mage Armor"] = 105, ["Arcane Intellect"] = 103 }
NS.db.rebuff.MAGE = { "Ice Armor / Frost Armor", "Mage Armor", "Arcane Intellect", fixed = true }
A1 = CreateFrame("Button", nil, UIParent)
NS.RebuffAltMenu(A1, "Ice Armor / Frost Armor")
function menuRows() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = b end end return t end
function rowText(b) return tostring(b.__text or (b.GetText and b:GetText()) or "") end
function clickRow(word) for _, b in ipairs(menuRows()) do if rowText(b):find(word, 1, true) then b:GetScript("OnClick")(b) return true end end end
""")
rows = ev('(function() local t = {} for _, b in ipairs(menuRows()) do t[#t + 1] = rowText(b) end return table.concat(t, " | ") end)()')
print("    or…:", str(rows)[:260])
check("Molten Armor" in str(rows) and "Dampen Magic" in str(rows) and "Slow Fall" in str(rows), "the whole mage list, not just the other lines")
check("[x]" in str(rows).split("Ice Armor")[0][-20:] or "[x]|r |cffffffffIce Armor" in str(rows), "Ice Armor ticked (in this line)")
check("(not learned)" in str(rows), "spells you haven't learned say so")
ex('clickRow("Mage Armor")')
check(ev('table.concat(NS.RebuffList(), ";")') == "Ice Armor / Frost Armor / Mage Armor;Arcane Intellect", "ticked Mage Armor: in the armor line, its own line gone")
check(ev('WatchXMenu:IsShown()'), "the list stays open to tick more")
ex('clickRow("Molten Armor")')
check(ev('NS.RebuffList()[1]') == "Ice Armor / Frost Armor / Mage Armor / Molten Armor", "Molten Armor (not yet a line): added")
ex('clickRow("Frost Armor")')
check(ev('table.concat(NS.RebuffList(), ";")') == "Ice Armor / Mage Armor / Molten Armor;Frost Armor;Arcane Intellect", "unticked Frost Armor: out, a line of its own again")
# A low mage (no Brilliance yet) has the line "Arcane Intellect" alone: another mage's Arcane Brilliance on you
# counts as it, read or asked for by name, and in a fight it quiets the icon. The click still casts Intellect.
ex(r"""
CLASS = "MAGE"; KNOWN = { ["Arcane Intellect"] = 103, ["Frost Armor"] = 102 }
NS.db.rebuff.MAGE = { "Frost Armor", "Arcane Intellect", fixed = true }
NS.db.rebuffAll = false
InCombatLockdown = function() return false end
AURAS = { A("Arcane Brilliance") }; NS.auraGen = (NS.auraGen or 0) + 1; NS.RefreshRebuff()
""")
check(ev('shown()') == "Frost Armor", "Arcane Brilliance from another mage: no Arcane Intellect icon (" + str(ev('shown()')) + ")")
ex('AURAS = {}; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
check(ev('shown()') == "Frost Armor,Arcane Intellect", "without it: asked for")
check(ev('WatchXRebuff.icons[2]:GetAttribute("spell1")') == "Arcane Intellect", "the click casts Intellect, not Brilliance")
ex(r"""
C_UnitAuras.GetAuraDataBySpellName = function(u, n) if n == "Arcane Brilliance" then return {} end end
AURAS = { A("Slow Fall") }; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()
C_UnitAuras.GetAuraDataBySpellName = nil
""")
check(ev('shown()') == "Frost Armor", "Brilliance not in the read but found by name: no icon either")
ex('AURAS = {}; NS.auraGen = NS.auraGen + 1; NS.RefreshRebuff()')
ex('InCombatLockdown = function() return true end; fire("UNIT_AURA", "player", { addedAuras = { { name = "Arcane Brilliance", isHelpful = true } } })')
check(ev('WatchXRebuff.icons[2].have') == True, "in a fight: Brilliance coming on quiets the Intellect icon")
ex('InCombatLockdown = function() return false end')

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("rebuff:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
