# Class procs, Suggestions: your own buffs picked from a menu – your race's own, what your trinkets and weapons give
# (read from the items you wear and carry), weapon enchants and procs (Crusader …), potions. A click adds it (by its
# spell ID when the client knows it; on your target for Nightfall's and the like); added: ticked, a click takes it away.
import sys
from harness import load, errors

STUBS = r'''
function UnitRace() return "Orc", "Orc" end
WORN = { [13] = 21180, [16] = 12345 }
function GetInventoryItemID(_, slot) return WORN[slot] end
SPELLS = { [20572] = "Blood Fury", [20007] = "Holy Strength", [23605] = "Spell Vulnerability", [6615] = "Free Action" }
ITEMS = { [21180] = { "Earthstrike", "INVTYPE_TRINKET", "Earthstrike", 25891 }, [12345] = { "Plain Sword", "INVTYPE_WEAPON" },
          [19949] = { "Zandalarian Hero Medallion", "INVTYPE_TRINKET", "Restless Strength", 24662 },
          [2589] = { "Linen Cloth", "" } }
BAG = { [3] = 19949, [4] = 2589 }
'''
lua, ex, ev = load(STUBS)
ex(r'''
C_Spell.GetSpellName = function(id) return SPELLS[id] end
C_Spell.GetSpellInfo = function(x) for id, n in pairs(SPELLS) do if x == n or x == id then return { name = n, spellID = id } end end return nil end
C_Item.GetItemInfoInstant = function(id) local i = ITEMS[id] return id, nil, nil, i and i[2] or "", 1 end
C_Item.GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end
C_Item.GetItemSpell = function(id) local i = ITEMS[id] if i and i[3] then return i[3], i[4] end end
C_Container.GetContainerItemInfo = function(b, s) if b == 0 and BAG[s] then return { itemID = BAG[s] } end end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond:
        fails.append(what)

groups = ev('(function() local t = {} for _, g in ipairs(NS.ProcSuggest.Groups()) do t[#t + 1] = g[1] end return table.concat(t, "|") end)()')
check(groups == "YOUR RACE|YOUR TRINKETS & WEAPONS|WEAPON ENCHANTS & PROCS|POTIONS", "the groups: race, your items, enchants, potions (%s)" % groups)
check(ev('NS.ProcSuggest.Groups()[1][2][1][1]') == "Blood Fury", "an orc: Blood Fury")
items = ev('(function() local t = {} for _, e in ipairs(NS.ProcSuggest.Items()) do t[#t + 1] = e[1] .. "<" .. e[3] end return table.concat(t, ",") end)()')
check(items == "Earthstrike<Earthstrike,Restless Strength<Zandalarian Hero Medallion",
      "your trinkets and weapons, worn and in your bags: their spell (a plain sword, cloth: none) – %s" % items)
ex('NS.ProcSuggest.Pick(NS.ProcSuggest.WEAPON[1])')
check(ev('NS.db.procCustom[1].name') == "Holy Strength" and ev('NS.db.procCustom[1].ids[1]') == 20007 and not ev('NS.db.procCustom[1].target'),
      "Crusader picked: Holy Strength watched, by its spell ID, on you")
check(ev('NS.ProcSuggest.Added("Holy Strength")'), "…ticked as added")
nf = ev('(function() for _, e in ipairs(NS.ProcSuggest.WEAPON) do if e[1] == "Spell Vulnerability" then return e end end end)()')
ex('NS.ProcSuggest.Pick((function() for _, e in ipairs(NS.ProcSuggest.WEAPON) do if e[1] == "Spell Vulnerability" then return e end end end)())')
check(ev('NS.db.procCustom[2].name') == "Spell Vulnerability" and ev('NS.db.procCustom[2].target') == True, "Nightfall's: on your target")
ex('NS.ProcSuggest.Pick(NS.ProcSuggest.Items()[2])')
check(ev('NS.db.procCustom[3].name') == "Restless Strength", "a trinket in your bags: its buff")
ex('NS.ProcSuggest.Pick(NS.ProcSuggest.WEAPON[1])')
check(not ev('NS.ProcSuggest.Added("Holy Strength")') and ev('#NS.db.procCustom') == 2, "picked again: taken away")
ex('NS.OpenWindow("procs")')
check(ev('WatchXProcOptions.procSuggest ~= nil'), "a Suggestions button beside Add on the Class procs page")
ex('WatchXProcOptions.procSuggest:GetScript("OnClick")(WatchXProcOptions.procSuggest)')
check(ev('WatchXMenu and WatchXMenu:IsShown()'), "…it opens the menu")
rows = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, int(ev('#WatchXMenu.buttons')) + 1) if ev('WatchXMenu.buttons[%d]:IsShown()' % i)]
check(any("Blood Fury" in r for r in rows) and any("Earthstrike" in r for r in rows) and any("ReadyCheck" in r and "Spell Vulnerability" in r for r in rows),
      "…its rows: your racial, your trinket, an added one ticked")
ex('for i = 1, #WatchXMenu.buttons do local b = WatchXMenu.buttons[i]; if b:IsShown() and tostring(b:GetText()):find("Free Action", 1, true) then b:GetScript("OnClick")(b) break end end')
check(ev('NS.ProcSuggest.Added("Free Action")'), "a click on a row: added")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("procsuggest:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
