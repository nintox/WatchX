# The right-click menus on a player: Avoid is for friendly players (who you'd group with), KOS and bounties for
# enemies – WatchX's own menu (the lists, the Enemies window) and the game's (a unit frame, the target, a name in chat).
import sys
from harness import load, errors

lua, ex, ev = load(extra_stubs=r'''
MENUFN = {}
Menu = { ModifyMenu = function(tag, fn) MENUFN[tag] = fn end }
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function menu() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = (tostring(b:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end end return table.concat(t, " / ") end
local e = NS.EnemyRecord("Icu-Burn", "Icu Burn"); e.seen, e.class, e.level, e.guild = 3, "MAGE", 42, "Pyjama Party"
local f = NS.EnemyRecord("Ann-Ally", "Ann Ally"); f.avoid = true; f.note = "ninja-loots"
local o = NS.EnemyRecord("Old-Foe", "Old Foe"); o.seen = 1; o.avoid = true   -- (an enemy put on it before)
-- the game's menu: what WatchX adds
function gamemenu(ctx)
  local out = {}
  local root = { CreateDivider = function() end, CreateTitle = function() end,
    CreateButton = function(self, text) out[#out + 1] = (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end }
  MENUFN["MENU_UNIT_PLAYER"](nil, root, ctx)
  return table.concat(out, " / ")
end
HOSTILE = {}
local oE, oP, oA, oN = UnitExists, UnitIsPlayer, UnitCanAttack, UnitName
UnitExists = function(u) return HOSTILE[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return HOSTILE[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return HOSTILE[u] == true end
UnitName = function(u) if HOSTILE[u] ~= nil then return HOSTILE[u .. "name"] end return oN(u) end
''')
ex('NS.EnemyMenu(UIParent, "Icu-Burn")')
m = str(ev('menu()'))
print("    enemy:", m)
check("Avoid" not in m, "an enemy: no Avoid (it's for friendly players)")
check("Put on KOS" in m and "KOS the guild" in m and "Post a bounty" in m and "note" in m and "Forget" in m, "an enemy: KOS, the guild, bounty, note, forget")
ex('NS.EnemyMenu(UIParent, "Ann-Ally")')
m = str(ev('menu()'))
print("    friendly:", m)
check("Take off Avoid" in m and "note" in m and "Forget" in m, "a friendly player on the avoid list: note, off the list, forget")
check("KOS" not in m and "WANTED" not in m and "Guild" not in m and "Say" not in m, "a friendly player: no KOS, bounty or announce")
ex('NS.EnemyMenu(UIParent, "Old-Foe")')
m = str(ev('menu()'))
check("Take off Avoid" in m and "Put on KOS" in m, "an enemy put on the avoid list before: can be taken off it")
# the game's menu
check(ev('MENUFN["MENU_UNIT_PLAYER"] ~= nil'), "WatchX adds to the game's player menu")
ex('HOSTILE.target = true; HOSTILE.targetname = "Icu"')
g = str(ev('gamemenu({ unit = "target" })'))
print("    game, enemy:", g)
check("Avoid" not in g and "KOS" in g, "the game's menu on an enemy: KOS, no Avoid")
ex('HOSTILE.target = false; HOSTILE.targetname = "Kari"')
g = str(ev('gamemenu({ unit = "target" })'))
print("    game, friendly:", g)
check("Avoid" in g and "KOS" not in g, "the game's menu on a friendly player: Avoid, no KOS")
ex('_LME = NS.Liminal and NS.Liminal.MenuEntry; NS.Liminal = NS.Liminal or {}; NS.Liminal.MenuEntry = function(root, unit) return root:CreateButton("Liminal Passage to Kari") end')
g = str(ev('gamemenu({ unit = "target" })'))
print("    game, in your group with a scroll:", g)
check(g.startswith("Liminal Passage") and g.find("Liminal") < g.find("Avoid"), "Liminal Passage first in the menu, before Avoid")
ex('NS.Liminal.MenuEntry = _LME')
g = str(ev('gamemenu({ name = "Icu", server = "Burn" })'))
print("    game, chat name:", g)
check("Avoid" not in g, "a name in chat that's a known enemy: no Avoid")
g = str(ev('gamemenu({ name = "Nobody", server = "Known" })'))
check("Avoid" in g, "a name in chat nobody knows: Avoid (friendly players are who you'd meet there)")
# a name the game gives hidden (a secret – in a fight; not even to be compared with ""): nothing added, no error
ex('SECRET["Hidden Name"] = true; SECRET["Hidden Realm"] = true')
g = str(ev('gamemenu({ name = "Hidden Name", server = "Hidden Realm" })'))
check(g == "", "a hidden (secret) name in chat: nothing added, no error (%s)" % g)
ex('SECRET.target = true; HOSTILE.target = true; HOSTILE.targetname = "Icu"')
g = str(ev('gamemenu({ unit = "target" })'))
check(g == "", "…a hidden unit: nothing either (%s)" % g)
ex('SECRET.target = nil')
import re
src = open("../UI.lua", encoding="utf-8").read()
body = src[src.index("local function KeyOf(ctx)"):src.index("local function Add(owner, root, ctx)")]
check('name == ""' in body and "Readable(ctx.name)" in body and body.index("Readable(ctx.name)") < body.index('name == ""'),
      "…the name made readable before it's compared (the game stops a hidden one being compared: the error in game)")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("menus:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
