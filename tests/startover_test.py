# A new install: the bars where WatchX puts them to start (round the middle); Settings > WatchX > Start over: the
# bars back to the start, or all settings – the lists stay.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# 1) a new install
lua, ex, ev = load(extra_stubs='WatchXDB = nil')
check(ev('NS.db.castPoint and NS.db.castPoint[2]') == "CENTER" and ev('NS.db.castWidth') == 340 and ev('NS.db.procPoint2 ~= nil'),
      "a new install: the bars round the middle, their sizes (cast bar 340 wide)")
check(ev('NS.db.kbPoint[3]') == 172 and ev('NS.db.rangeAttach') is True and ev('NS.db.flowSize') == 24 and ev('NS.db.plateSize') == 30,
      "…the kill feed to the right, the range on the target frame, the combat text and plate icons their size")
check(ev('NS.db.shieldPoint[4]') > ev('NS.db.castPoint[4]') + 18, "…the shield bar over the cast bar, not on it")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))

# 2) an install with its own layout: left as it is
lua, ex, ev = load(extra_stubs='WatchXDB = { castPoint = { "TOPLEFT", "CENTER", 10, 20 }, wizardSeen = true }')
check(ev('NS.db.castPoint[3]') == 10 and ev('NS.db.castWidth') is None, "an install of before: its own layout, untouched")
# 3) the bars back to the start
ex(r'''
NS.db.shieldWidth = 400; NS.db.kbPoint = { "TOPLEFT", "CENTER", 500, 500 }; NS.db.castBar = true
NS.db.enemies["Kel-Shade"] = { name = "Kel Shade", kos = true }
RELOADED = 0; ReloadUI = function() RELOADED = RELOADED + 1 end
StaticPopupDialogs["WATCHX_RESETLAYOUT"].OnAccept()
''')
check(ev('NS.db.shieldWidth') == 260 and ev('NS.db.kbPoint[3]') == 172 and ev('NS.db.castPoint[3]') == -170, "the bars back to the start: where and how big they start")
check(ev('NS.db.castBar') is True and ev('NS.db.enemies["Kel-Shade"].kos') is True and ev('RELOADED') == 1, "…the rest as it was (the cast bar still on, the KOS list), a reload")
# 4) all settings back to the start – the lists stay
ex('NS.db.ntfyUrl = "https://ntfy.sh/x"; NS.db.theme = "era"; NS.db.wanted = { ["Gorm-X"] = { gold = 5 } }; NS.db.clearWas = { weatherDensity = "3" }; NS.db.mobRanged = { [1] = "bow" }; NS.db.sellLog = { { t = 1 } }')
ex('StaticPopupDialogs["WATCHX_RESETALL"].OnAccept()')
check(ev('NS.db.castBar') is None and ev('NS.db.theme') is None, "all settings back to the start: the cast bar off again, the look Forever's")
check(ev('NS.db.enemies["Kel-Shade"].kos') is True and ev('NS.db.ntfyUrl') == "https://ntfy.sh/x" and ev('NS.db.wizardSeen') is True,
      "…the lists stay (KOS), the phone setup too, and the guide's not shown again")
check(ev('NS.db.castWidth') == 340, "…the bars where they start")
check(ev('(NS.db.wanted and NS.db.wanted["Gorm-X"]) ~= nil and (NS.db.mobRanged or {})[1] == "bow" and #(NS.db.sellLog or {}) == 1'), "…your bounties, the ranged mobs learnt, the seller's ledger stay")
check(ev('NS.db.clearWas and NS.db.clearWas.weatherDensity') == "3", "…the game's settings to put back (Clear view's) too")
check(ev('NS.db.setups ~= nil and NS.db.setups.Rikerud ~= nil') and ev('NS.db.setupChar["Rikerud-Forever"]') == "Rikerud",
      "…the profiles stay")
ex('NS.OpenSettings(); tick(0.2, 0.1)')
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("start over:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
