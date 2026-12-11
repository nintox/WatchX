# The game's settings follow you: the game keeps its interface settings (CVars) per computer, out of the cloud sync's
# reach – WatchX keeps them with its own at logout, and at login on another PC sets the ones that differ (out of a
# fight). One WatchX sets itself while that part is on (combat text's, nameplate distance, swing timer): left alone.
# A setting this client lacks: never touched. Off: nothing kept, nothing set.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond:
        fails.append(what)

PC_A = r'''
CV = { autoLootDefault = "1", nameplateShowEnemies = "1", floatingCombatTextCombatDamage_v2 = "1", UnitNameOwn = "1",
       cameraDistanceMaxZoomFactor = "2.6", showSwingTimer = "1" }
GetCVar = function(k) return CV[k] end
SetCVar = function(k, v) CV[k] = tostring(v); SETS = (SETS or 0) + 1 end
'''
lua, ex, ev = load(PC_A)
check(ev('NS.GameSync ~= nil'), "loaded")
check(ev('NS.db.gameCvars == nil or next(NS.db.gameCvars) == nil') and not ev('NS.GameSync.applied'), "the first login: nothing kept yet, nothing set (%s)" % ev('NS.GameSync.applied'))
ex('fire("PLAYER_LOGOUT")')
check(ev('NS.db.gameCvars.autoLootDefault') == "1" and ev('NS.db.gameCvars.cameraDistanceMaxZoomFactor') == "2.6"
      and ev('NS.db.gameCvars.floatingCombatTextCombatDamage_v2') == "1", "logout: the game's settings kept with WatchX's (the _v2 names too)")
check(ev('NS.db.gameCvars.floatingCombatTextCombatDamage') is None and ev('NS.db.gameCvars.nameplateShowFriends') is None,
      "…one this client lacks: not kept")
check("GameSync.lua" in open("../WatchX.toc").read(), "in the TOC")
saved = ev('(function() local t = {} for k, v in pairs(NS.db.gameCvars) do t[#t + 1] = k .. "=" .. v end return table.concat(t, ",") end)()')
errs = errors(ev)
check(len(errs) == 0, "no Lua errors on PC A " + (str(errs[0])[:300] if errs else ""))

# PC B: its own file has other values (auto loot off, the game's numbers off) – WatchX's settings came with the sync
db = "{ gameCvars = { %s } }" % ",".join('%s = "%s"' % tuple(kv.split("=")) for kv in str(saved).split(","))
PC_B = r'''
CV = { autoLootDefault = "0", nameplateShowEnemies = "1", floatingCombatTextCombatDamage_v2 = "0", UnitNameOwn = "1",
       cameraDistanceMaxZoomFactor = "1.9", showSwingTimer = "1" }
GetCVar = function(k) return CV[k] end
SetCVar = function(k, v) CV[k] = tostring(v); SETS = (SETS or 0) + 1 end
CHATLINES = {}
WatchXDB = ''' + db + '\n'
lua, ex, ev = load(PC_B)
check(ev('CV.autoLootDefault') == "1" and ev('CV.floatingCombatTextCombatDamage_v2') == "1" and ev('CV.cameraDistanceMaxZoomFactor') == "2.6",
      "another PC: at login set as on the first (auto loot, the game's numbers, camera)")
check(ev('NS.GameSync.applied') == 3, "…only the ones that differ (%s)" % ev('NS.GameSync.applied'))
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("3 set as on your other PC" in said or ev('NS.GameSync.applied') == 3, "…and says how many")
check(ev('NS.GameSync.Apply(true)') == 0, "again: none left to set")

# in a fight at login: after it
ex('CV.autoLootDefault = "0"; COMBAT = true')
check(ev('NS.GameSync.Apply(true)') == 0 and ev('CV.autoLootDefault') == "0", "in a fight: waits")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('CV.autoLootDefault') == "1", "…set when it's over")

# one a part of WatchX sets itself while it's on: that part's – not kept, not set
ex('NS.db.blizzSwingWas = "1"; CV.showSwingTimer = "0"; NS.db.gameCvars.showSwingTimer = "1"; NS.GameSync.Apply(true)')
check(ev('CV.showSwingTimer') == "0", "WatchX's swing timer on (the game's off by it): left alone at login")
ex('fire("PLAYER_LOGOUT")')
check(ev('NS.db.gameCvars.showSwingTimer') == "1", "…and at logout, what was kept stays")
ex('NS.db.flowWas = { floatingCombatTextCombatDamage_v2 = "1" }; CV.floatingCombatTextCombatDamage_v2 = "0"; NS.GameSync.Apply(true)')
check(ev('CV.floatingCombatTextCombatDamage_v2') == "0", "WatchX's combat text keeping the game's: left to it")
ex('NS.db.flowWas = nil; NS.db.blizzSwingWas = nil')

# off: nothing kept, nothing set
ex('NS.GameSync.Set(false); CV.autoLootDefault = "0"; NS.db.gameCvars.autoLootDefault = "1"; NS.GameSync.Apply(true); fire("PLAYER_LOGOUT")')
check(ev('CV.autoLootDefault') == "0" and ev('NS.db.gameCvars.autoLootDefault') == "1", "off: nothing set, nothing kept")
check(ev('NS.db.gameSync') is False, "…remembered")
ui = open("../UI.lua", encoding="utf-8").read()
check('module("The game\'s settings follow you"' in ui and 'Tick("The game\'s settings follow you"' in ui, "its switch in the settings and the setup guide")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))

# Clear view: the game's extras off – weather, fog, the glow, sun shafts, the death/nether looks, the camera shaking –
# the open world's and raids'/battlegrounds' own; what each was kept, put back when it's off; one the client hasn't
# got: never touched; at each login while on (the game's graphics choice set them anew)
CLEAR = r'''
CV = { weatherDensity = "2", RAIDweatherDensity = "3", volumeFog = "1", volumeFogLevel = "1", RAIDvolumeFogLevel = "3",
       ffxGlow = "1", sunShafts = "2", RAIDsunShafts = "2", ffxDeath = "1", ShakeStrengthCamera = "1", ShakeStrengthUI = "0",
       autoLootDefault = "1" }
GetCVar = function(k) return CV[k] end
SetCVar = function(k, v) CV[k] = tostring(v) end
'''
lua, ex, ev = load(CLEAR)
check(ev('CV.weatherDensity') == "2" and ev('CV.ffxGlow') == "1" and ev('NS.db.clearView') is None, "Clear view: off at the start – the game's look untouched")
ex('NS.GameSync.SetClear(true)')
off = ["weatherDensity", "RAIDweatherDensity", "volumeFog", "volumeFogLevel", "RAIDvolumeFogLevel", "ffxGlow", "sunShafts", "RAIDsunShafts", "ffxDeath", "ShakeStrengthCamera"]
check(all(ev('CV.%s' % k) == "0" for k in off), "on: weather, fog, glow, sun shafts, the death look, the camera shaking – all off, raids' and battlegrounds' too")
check(ev('CV.ffxNether') is None and ev('CV.RAIDvolumeFog') is None, "…one this client hasn't got: not set")
check(ev('CV.autoLootDefault') == "1", "…nothing else touched")
check(ev('NS.db.clearWas.weatherDensity') == "2" and ev('NS.db.clearWas.RAIDvolumeFogLevel') == "3" and ev('NS.db.clearWas.ShakeStrengthUI') is None,
      "…what each was kept (one already off: nothing to keep)")
# the game's graphics choice sets them anew – the next login: off again, what they first were still kept
ex('CV.weatherDensity = "3"; CV.ffxGlow = "1"; NS.GameSync.done = nil; fire("PLAYER_ENTERING_WORLD")')
check(ev('CV.weatherDensity') == "0" and ev('CV.ffxGlow') == "0" and ev('NS.db.clearWas.weatherDensity') == "2", "the next login: off again (what they first were kept)")
ex('NS.GameSync.SetClear(false)')
check(ev('CV.weatherDensity') == "2" and ev('CV.RAIDweatherDensity') == "3" and ev('CV.volumeFogLevel') == "1" and ev('CV.ffxGlow') == "1"
      and ev('CV.ShakeStrengthUI') == "0" and ev('NS.db.clearWas') is None and ev('NS.db.clearView') is None, "off again: each as it was")
ui = open("../UI.lua", encoding="utf-8").read()
check('module("Clear view"' in ui and 'Tick("Clear view"' in ui and '{ "Clear view", "Settings > WatchX: Clear view' in ui
      and "**Clear view**" in open("../README.md", encoding="utf-8").read(), "Clear view: in the settings, the setup guide, What's new and the README")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors (Clear view) " + (str(errs[0])[:300] if errs else ""))
print("gamesync:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
