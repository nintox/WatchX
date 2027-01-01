# The eating tile says what you eat (the item's name and icon) and, for buff food, the 10 s until Well Fed.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
HP = 500
function UnitHealth() return HP end function UnitHealthMax() return 2000 end
BAG = { [3] = 21023 }   -- slot -> item
C_Container.GetContainerItemID = nil   -- (like WoW Forever)
C_Container.GetContainerItemInfo = function(bag, slot) local id = bag == 0 and BAG[slot] if id then return { itemID = id, stackCount = 5 } end end
C_Item.GetItemSpell = function(id) if id == 21023 then return "Food", 433 end end
C_Item.GetItemNameByID = function(id) if id == 21023 then return "Dirge's Kickin' Chimaerok Chops" end return "Item" .. id end
C_Item.GetItemIconByID = function(id) if id == 21023 then return 777 end return 1 end
GetItemInfo = function(id) return C_Item.GetItemNameByID(id) end
C_TooltipInfo.GetHyperlink = function(link) if link == "item:21023" then return { lines = {
  { leftText = "Dirge's Kickin' Chimaerok Chops" },
  { leftText = "Use: Restores 2550 health over 30 sec. If you spend at least 10 seconds eating you will become well fed and gain 25 Stamina for 15 min." } } } end
  return { lines = {} } end
AURAS = { { name = "Food", spellId = 433, icon = 1, expirationTime = T + 28, duration = 30 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.2)
R = WatchXEating.rows[1]
R.icon.SetTexture = function(self, x) self.TEX = x end
tick(0.2)
''')
food = str(ev('R.food.__text'))
print("    food line:", food.replace("\n", " | "))
check("Chimaerok Chops" in food, "the food's name under the tile")
check(ev('R.icon.TEX') == 777, "the food's own icon: " + str(ev('R.icon.TEX')))
check("Well Fed in 8s" in food or "Well Fed in 9s" in food, "buff food: Well Fed in 8 s")
# the eating timer off: a buff food's tile all the same (the Well Fed timer, its own switch); that off too: none
ex('NS.db.eatTimer = false; NS.RefreshEating(); tick(0.3)')
check(ev('WatchXEating:IsShown()') and "Well Fed in" in str(ev('R.food.__text')), "eating timer off: a Well Fed food still shows its Well Fed in …")
ex('NS.db.eatFedTimer = false; NS.RefreshEating(); tick(0.3)')
check(not ev('WatchXEating:IsShown()'), "…the Well Fed timer off too: nothing")
ex('NS.db.eatTimer = nil; NS.db.eatFedTimer = nil; NS.RefreshEating(); tick(0.3)')
ex('tick(9, 0.25)')
check("Well Fed!" in str(ev('R.food.__text')), "after 10 s: Well Fed!")
# plain food, not in the bags any more (the last one): no name, no countdown, the fork and knife
ex('AURAS = { { name = "Food", spellId = 999, icon = 1, expirationTime = T + 18, duration = 21 } }; fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.2)')
check(str(ev('R.food.__text')) == "", "unknown food: nothing under the tile")
# a buff food whose text isn't loaded the first time: asked again (not "no buff" for good)
ex(r"""
BAG = { [3] = 21023, [4] = 30001 }
LOADED = false
local oldHL = C_TooltipInfo.GetHyperlink
C_TooltipInfo.GetHyperlink = function(link)
  if link == "item:30001" then
    if not LOADED then return { lines = { { leftText = "Retrieving item information" } } } end
    return { lines = { { leftText = "Hearty Stew" }, { leftText = "Use: Restores 900 health over 27 sec. If you spend at least 10 seconds eating you will become well fed and gain 8 Spirit for 15 min." } } }
  end
  return oldHL(link)
end
local oldGS = C_Item.GetItemSpell
C_Item.GetItemSpell = function(id) if id == 30001 then return "Food", 555 end return oldGS(id) end
AURAS = { { name = "Food", spellId = 555, icon = 1, expirationTime = T + 27, duration = 27 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.3)
""")
check("Well Fed in" not in str(ev('R.food.__text')), "text not loaded yet: no countdown yet")
ex('LOADED = true; tick(2.5, 0.25)')
check("Well Fed in" in str(ev('R.food.__text')), "loaded a moment later: Well Fed in … (was 'no' for good): " + str(ev('R.food.__text')).replace("\n", " | "))
# a food whose text never says it (XP food on Forever): learned the first time it makes you Well Fed, with its own wait
ex(r"""
BAG = { [5] = 30002 }
local oldGS2 = C_Item.GetItemSpell
C_Item.GetItemSpell = function(id) if id == 30002 then return "Food", 666 end return oldGS2(id) end
AURAS = { { name = "Food", spellId = 666, icon = 1, expirationTime = T + 30, duration = 30 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.3)
""")
check("Well Fed" not in str(ev('R.food.__text')), "unknown at first: no countdown")
ex(r"""
tick(6.7, 0.25)
AURAS[2] = { name = "Well Fed", spellId = 1248406, icon = 2, expirationTime = T + 900, duration = 900 }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.3)
""")
check(ev('NS.db.fedItems and NS.db.fedItems[30002]') == 7, "learned: that food gives Well Fed after 7 s (%s)" % ev('NS.db.fedItems and NS.db.fedItems[30002]'))
check(ev('NS.db.fedFood') is None, "…kept with the food (the item), not the \"Food\" buff many foods share")
check("Well Fed!" in str(ev('R.food.__text')), "and it says Well Fed! the moment it comes")
ex(r"""
AURAS = { { name = "Food", spellId = 666, icon = 1, expirationTime = T + 30, duration = 30 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.3)
""")
food2 = str(ev('R.food.__text'))
check("Well Fed in 7s" in food2, "next time: Well Fed in 7s from the start: " + food2.replace("\n", " | "))
# a plain food with the same "Food" buff (Conjured Sourdough): not taken for the buff food – no Well Fed, and with the
# eating timer off no tile at all
ex(r"""
BAG = { [5] = 30002, [6] = 30003 }
local oGSp, oNmp = C_Item.GetItemSpell, C_Item.GetItemNameByID
C_Item.GetItemSpell = function(id) if id == 30003 then return "Food", 666 end return oGSp(id) end
C_Item.GetItemNameByID = function(id) if id == 30003 then return "Conjured Sourdough" end return oNmp(id) end
tick(10)
NS.NoteUsedItem(30003)
AURAS = { { name = "Food", spellId = 666, icon = 1, expirationTime = GetTime() + 30, duration = 30 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.3)
""")
plain = str(ev('WatchXEating.rows[1].food.__text'))
check("Conjured Sourdough" in plain and "Well Fed" not in plain, "a plain food with the same Food buff: its name, no Well Fed: " + plain.replace("\n", " | "))
ex('NS.db.eatTimer = false; NS.RefreshEating(); tick(0.3)')
check(not ev('WatchXEating:IsShown()'), "…the eating timer off: no tile for it (only buff food shows then)")
ex('NS.db.eatTimer = nil; NS.RefreshEating(); tick(0.3)')
# learned the old way (by the "Food" buff): forgotten
ex('NS.db.fedFood = { [666] = 10 }; NS.RefreshEating(); tick(0.3)')
check(ev('NS.db.fedFood') is None, "learned the old way (by the Food buff, many foods' – plain ones too): forgotten")
# two waters with the same "Drink" spell: the icon of the one you used, not the first in your bags
ex(r"""
BAG = { [1] = 159, [2] = 5350 }
local oGS3, oIc3, oNm3 = C_Item.GetItemSpell, C_Item.GetItemIconByID, C_Item.GetItemNameByID
C_Item.GetItemSpell = function(id) if id == 159 or id == 5350 then return "Drink", 1137 end return oGS3(id) end
C_Item.GetItemIconByID = function(id) if id == 159 then return 901 elseif id == 5350 then return 900 end return oIc3(id) end
C_Item.GetItemNameByID = function(id) if id == 159 then return "Refreshing Spring Water" elseif id == 5350 then return "Conjured Water" end return oNm3(id) end
NS.NoteUsedItem(5350)   -- (what the hooks / the bag count note)
AURAS = { { name = "Drink", spellId = 1137, icon = 1, expirationTime = T + 27, duration = 27 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.3)
RW = WatchXEating.rows[1]
""")
check(ev('RW.icon.TEX') == 900 or ev('RW.icon:GetTexture()') == 900 or "Conjured Water" in str(ev('RW.food.__text')), "Conjured Water (used) shown, not the Spring Water first in the bags: " + str(ev('RW.food.__text')))
ex(r"""
for i = #NS.recentUsed, 1, -1 do table.remove(NS.recentUsed, i) end
tick(5); AURAS = { { name = "Drink", spellId = 1137, icon = 1, expirationTime = GetTime() + 60, duration = 60 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.3)
""")
check("Refreshing Spring Water" in str(ev('WatchXEating.rows[1].food.__text')), "nothing used noted: the first with that spell, as before")
# from an action button (no hook fires): the bags say which went down – the Morning Glory Dew, not the milk first in the bags
ex(r"""
for i = #NS.recentUsed, 1, -1 do table.remove(NS.recentUsed, i) end
BAG = { [1] = 1179, [2] = 8766 }; COUNT = { [1] = 5, [2] = 18 }
C_Container.GetContainerItemInfo = function(bag, slot) local id = bag == 0 and BAG[slot] if id then return { itemID = id, stackCount = COUNT[slot] or 1 } end end
local oGS4, oIc4, oNm4 = C_Item.GetItemSpell, C_Item.GetItemIconByID, C_Item.GetItemNameByID
C_Item.GetItemSpell = function(id) if id == 1179 or id == 8766 then return "Drink", 1137 end return oGS4(id) end
C_Item.GetItemIconByID = function(id) if id == 1179 then return 801 elseif id == 8766 then return 802 end return oIc4(id) end
C_Item.GetItemNameByID = function(id) if id == 1179 then return "Ice Cold Milk" elseif id == 8766 then return "Morning Glory Dew" end return oNm4(id) end
NS.BagCountsChanged()
tick(5)
COUNT[2] = 17; NS.BagCountsChanged()   -- (BAG_UPDATE_DELAYED as you drink)
AURAS = { { name = "Drink", spellId = 1137, icon = 1, expirationTime = GetTime() + 27, duration = 27 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.6)
""")
check("Morning Glory Dew" in str(ev('WatchXEating.rows[1].food.__text')), "used from the action bar: the one that went down: " + str(ev('WatchXEating.rows[1].food.__text')))
# the bags tell a moment late: first a guess, then the right one
ex(r"""
tick(30)
AURAS = { { name = "Drink", spellId = 1137, icon = 1, expirationTime = GetTime() + 27, duration = 27 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.3)
FIRST = tostring(WatchXEating.rows[1].food.__text)
COUNT[2] = 16; NS.BagCountsChanged(); tick(1.2)
""")
check("Morning Glory Dew" in str(ev('WatchXEating.rows[1].food.__text')), "the bag count a moment late: put right (first: %s)" % ev('FIRST'))
# the food you eat casts another spell than the "Food" buff (a Well Fed food): the fish in your bags casts that very
# spell – still the one that went down (a food & drink item) is shown, not the fish
ex(r"""
tick(30)
for i = #NS.recentUsed, 1, -1 do table.remove(NS.recentUsed, i) end
BAG = { [1] = 6290, [2] = 724 }; COUNT = { [1] = 19, [2] = 21 }
local oGS5, oIc5, oNm5, oII5 = C_Item.GetItemSpell, C_Item.GetItemIconByID, C_Item.GetItemNameByID, C_Item.GetItemInfoInstant
C_Item.GetItemSpell = function(id) if id == 6290 then return "Food", 433 elseif id == 724 then return "Well Fed Food", 7777 end return oGS5(id) end
C_Item.GetItemIconByID = function(id) if id == 6290 then return 901 elseif id == 724 then return 902 end return oIc5(id) end
C_Item.GetItemNameByID = function(id) if id == 6290 then return "Brilliant Smallfish" elseif id == 724 then return "Goretusk Liver Pie" end return oNm5(id) end
C_Item.GetItemInfoInstant = function(id) if id == 6290 or id == 724 then return id, "Consumable", "Food & Drink", "", 1, 0, 5 end return oII5(id) end
NS.BagCountsChanged()
tick(5)
COUNT[2] = 20; NS.BagCountsChanged()
AURAS = { { name = "Food", spellId = 433, icon = 1, expirationTime = GetTime() + 21, duration = 21 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(0.6)
""")
check("Goretusk Liver Pie" in str(ev('WatchXEating.rows[1].food.__text')), "another spell than the buff: the food that went down, not the fish: " + str(ev('WatchXEating.rows[1].food.__text')))
# a reagent / something else that went down meanwhile: not taken for the food
ex(r"""
tick(30)
for i = #NS.recentUsed, 1, -1 do table.remove(NS.recentUsed, i) end
NS.NoteUsedItem(17020)   -- (Arcane Powder: a reagent, not food & drink)
AURAS = { { name = "Food", spellId = 433, icon = 1, expirationTime = GetTime() + 21, duration = 21 } }
fire("UNIT_AURA", "player"); NS.RefreshEating(); tick(5)
""")
check("Brilliant Smallfish" in str(ev('WatchXEating.rows[1].food.__text')), "a reagent used meanwhile: not the food (the fish, by its spell)")
# a fight: the bags are hidden (each slot empty) – nothing taken as used, and a fresh count as it ends
ex(r"""
tick(30)
BAG = { [1] = 1179, [2] = 8766 }; COUNT = { [1] = 5, [2] = 18 }; NS.BagCountsChanged()
for i = #NS.recentUsed, 1, -1 do table.remove(NS.recentUsed, i) end
COMBAT = true; fire("PLAYER_REGEN_DISABLED")
HIDDENBAGS = C_Container.GetContainerItemInfo; C_Container.GetContainerItemInfo = function() return nil end
fire("BAG_UPDATE_DELAYED")
""")
check(ev('#NS.recentUsed') == 0, "in a fight (bags hidden): nothing taken as used: %s" % ev('#NS.recentUsed'))
ex(r"""
C_Container.GetContainerItemInfo = HIDDENBAGS; COMBAT = false; fire("PLAYER_REGEN_ENABLED")
COUNT[2] = 17; fire("BAG_UPDATE_DELAYED"); tick(0.4)   -- (counted 0.3 s after your bags changed)
""")
check(ev('#NS.recentUsed') == 1 and ev('NS.recentUsed[1].id') == 8766, "…the fight over: the next one used is noted")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("food:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
