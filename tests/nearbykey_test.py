# The key under the Enemies list: what the marks in its rows mean (KOS, Wanted, Avoid, Stealth, Targets you,
# Healer, your note), only the ones in the rows now, gone when there are none. Its own plain frame under the list:
# it changes in a fight too, moves and fades with the list. Off in Settings > Enemies list. Unlocked: all of them,
# to see its room. The bars that sit under the list go under it.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load('''
function UnitLevel(u) return 60 end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('''NS.db.nearby = true
local now = time()
local function add(key, name, class, lvl, ago) NS.nearby[key] = { key = key, name = name, first = name, class = class, level = lvl, last = now - ago, firstSeen = now - ago - 60 } end
add("Neil-X", "Neil Goldman", "PRIEST", 55, 0)
add("Spet-X", "Spetalen", "WARRIOR", 60, 5)
add("Para-X", "Paracet Duo", "SHAMAN", 50, 8)
NS.nearby["Neil-X"].stealth = now
NS.nearby["Spet-X"].kos = true
NS.Wanted = function(k) if k == "Spet-X" then return { copper = 10000 } end end
WatchXNearby.key.GetWidth = function() return 2000 end   -- (the harness doesn't work out a width from two anchors)
NS.RefreshNearby()''')
K = 'WatchXNearby.key'
check(ev('%s ~= nil' % K), "there is a key")
p = ev('{ %s:GetPoint(1) }' % K)
check(p[1] == "TOPLEFT" and ev('select(2, %s:GetPoint(1)) == WatchXNearby' % K) and p[3] == "BOTTOMLEFT", "under the list, its left edge on the list's (%s %s)" % (p[1], p[3]))
check(ev('%s:GetParent() == WatchXNearby' % K), "…part of the list: moves, scales and fades with it")
check(ev('%s:IsShown()' % K), "shown while a row has a mark")
t = ev('%s.text:GetText()' % K)
check("KOS" in t and "Wanted" in t and "Stealth" in t and "Icons\\skull" in t and "Icons\\coin" in t and "Icons\\stealth" in t,
      "each mark in the rows with its word: KOS, Wanted, Stealth (%s)" % t)
check("Avoid" not in t and "Targets you" not in t and "Healer" not in t and "note" not in t, "…only the ones in the rows now")
check(t.index("KOS") < t.index("Wanted") < t.index("Stealth"), "…always in the same order")
h1 = ev('%s:GetHeight()' % K)
check(h1 >= 12 and "\n" not in t, "room enough: one line, as tall as its text (%s)" % h1)
# a narrow list: a new line before a mark that won't fit, each icon with its word whole
ex('WatchXNearby.key.GetWidth = function() return 120 end; WatchXNearby.key.sig = nil; NS.RefreshNearby()')
t2 = ev('%s.text:GetText()' % K)
lines = t2.split("\n")
check(len(lines) >= 2 and all(l.strip() and not l.startswith(" ") for l in lines) and all(("|t " + w) in t2 for w in ("KOS", "Wanted", "Stealth")),
      "a narrow list: on more lines, each icon with its word whole (%s)" % lines)
check(ev('%s:GetHeight()' % K) > h1, "…and taller for it (%s)" % ev('%s:GetHeight()' % K))
ex('WatchXNearby.key.GetWidth = function() return 2000 end; NS.RefreshNearby()')

# none left: gone
ex('''for _, e in pairs(NS.nearby) do e.stealth = nil; e.kos = nil end
NS.Wanted = function() end
NS.RefreshNearby()''')
check(not ev('%s:IsShown()' % K), "no marks in the rows: gone (no room taken)")

# in a fight: the rows keep their players, the key still follows them
ex('''local oIC = InCombatLockdown; InCombatLockdown = function() return true end
NS.nearby["Para-X"].targetingMe = time()
NS.RefreshNearby()
InCombatLockdown = oIC''')
check(ev('%s:IsShown()' % K) and "Targets you" in ev('%s.text:GetText()' % K) and "i_target" in ev('%s.text:GetText()' % K),
      "in a fight: one targets you, the key shows it (%s)" % ev('%s.text:GetText()' % K))

# off in the settings
ex('NS.db.nearbyKey = false; NS.RefreshNearby()')
check(not ev('%s:IsShown()' % K), "switched off: not there")
ex('NS.db.nearbyKey = nil; NS.RefreshNearby()')
check(ev('%s:IsShown()' % K), "on again (standard): there")

# unlocked: all of them, to see its room
ex('NS.nearby["Para-X"].targetingMe = nil; NS.RefreshNearby()')
check(not ev('%s:IsShown()' % K), "(no marks again)")
ex('NS.StartMove(); NS.RefreshNearby()')
t = ev('%s.text:GetText()' % K)
check(ev('%s:IsShown()' % K) and all(w in t for w in ("KOS", "Wanted", "Avoid", "Stealth", "Targets you", "Healer", "Your note")),
      "unlocked: every mark, to see the room it takes")
ex('if NS.StopMove then NS.StopMove() elseif NS.ToggleUnlock then NS.ToggleUnlock() end; NS.RefreshNearby()')

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('check("Explain the icons under the list"' in ui and 'db().nearbyKey ~= false' in ui, "its switch in Settings > Enemies list (on as standard)")
check('nb.key:GetBottom()' in ui, "the bars under the list go under the key when it's there")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("What the icons mean, under it"' in sg, "a tick in the setup guide")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("nearby key:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
