# The core, light to run: a death looks up the names that hit you in an index of the saved players (made at most every
# 30 s), not by going through all 2000 for each name (a stutter at each death); every cast start of every unit is only
# heard with "Guess stealth too" on (off as standard); UNIT_AURA news that adds or takes nothing goes no further; an
# enemy's potion or cooldown no longer redraws the whole list; your spot on the map worked out once a moment, not for
# each enemy in sight; the players only seen on a nameplate forgotten at a loading screen; the warning line mid-screen
# drawn when it changes, not every frame.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load('')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# a death: the names that hit you looked up in an index, not all 2000 saved players each
ex('for i = 1, 2000 do NS.db.enemies["Player" .. i .. "-Realm"] = { name = "Player" .. i } end; NS.db.enemies["Brakk-Stonefist"] = { name = "Brakk" }')
check(ev('NS.KeyFromName("Brakk Stonefist")') == "Brakk-Stonefist", "a saved player: found at once")
ex('NS.lowerIdx = nil; for i = 1, 30 do NS.KeyFromName("Defias Pillager " .. i) end')
check(ev('NS.lowerIdx ~= nil'), "names not saved (mobs, at a death): looked up in an index of the saved ones")
ex('AT = NS.lowerAt; tick(5); for i = 1, 30 do NS.KeyFromName("Kobold Miner " .. i) end')
check(ev('NS.lowerAt == AT'), "…the index made once, not again for each name")
ex('NS.db.enemies["Vexmora-Ashgrave"] = { name = "Vexmora" }')
check(ev('NS.KeyFromName("vexmora ashgrave")') == "Vexmora-Ashgrave", "…a saved one in another case: still found")
check(ev('NS.KeyFromName("Nobody Here")') == "Nobody-Here", "…one not saved: its own key")

# every unit's cast start: only heard with "Guess stealth too" on
ex('NS.cpu.by.UNIT_SPELLCAST_START = nil; fire("UNIT_SPELLCAST_START", "nameplate3", "Cast-3-1-0-7-0-0001", 0)')
check(ev('NS.cpu.by.UNIT_SPELLCAST_START') is None, "guessing stealth off (as standard): every unit's cast start not heard")
ex('NS.db.stealthGuess = true; NS.StealthGuessEvents(); fire("UNIT_SPELLCAST_START", "nameplate3", "Cast-3-1-0-7-0-0001", 0)')
check(ev('NS.cpu.by.UNIT_SPELLCAST_START') is not None, "…on: heard")
ex('NS.db.stealthGuess = nil; NS.StealthGuessEvents()')

# UNIT_AURA that adds or takes nothing: no further
ex('NS.cpu.by["nameplate icons"] = nil; fire("UNIT_AURA", "target", { updatedAuraInstanceIDs = { 5, 6 } })')
check(ev('NS.cpu.by["nameplate icons"]') is None, "an aura only updated (hundreds a second in a battleground): no further")
ex('fire("UNIT_AURA", "target", { addedAuras = {} })')
check(ev('NS.cpu.by["nameplate icons"]') is not None, "…one added: read")

# an enemy's potion or cooldown: that plate, not the whole list again
ex('REFRESH = 0; local o = NS.RefreshUI; NS.RefreshUI = function(...) REFRESH = REFRESH + 1 return o(...) end')
ex('NS.OnEnemyTrickSeen("nameplate1", { key = "X" }, nil)')
check(ev('REFRESH') == 0, "an enemy's potion or cooldown: the whole list not redrawn")

# your spot on the map: once a moment, not for each enemy
ex('MAPS = 0; local o = C_Map.GetPlayerMapPosition; C_Map.GetPlayerMapPosition = function(...) MAPS = MAPS + 1 return o(...) end')
ex('tick(1); MAPS = 0; for i = 1, 20 do NS.PlayerPos(); NS.Coords() end')
check(ev('MAPS') <= 1, "your spot asked for 20 times in a moment: worked out once at most (%d)" % ev('MAPS'))
ex('tick(1); MAPS = 0; NS.posMemo.at = -100; NS.PlayerPos()')
check(ev('MAPS') == 1 and ev('NS.Coords()') == "50,50", "…a moment later: again, the same answer")

# the players only seen on a nameplate: forgotten at a loading screen
ex('NS.plateOnly = { ["Some-One"] = { key = "Some-One", cds = {} } }; fire("PLAYER_ENTERING_WORLD"); tick(0.1)')
check(ev('NS.plateOnly') is None, "a loading screen: the ones only seen on a nameplate forgotten (not kept and gone through all session)")

# the warning line mid-screen: drawn when it changes
ex('NS.Notice("Your buff runs out"); local fs = NS.notice.fs[1]; local o = fs.SetText; SETS = 0; fs.SetText = function(self, t) SETS = SETS + 1 return o(self, t) end')
ex('for i = 1, 100 do NS.NoticeTick(0.05) end')
check(ev('SETS') == 0, "the warning line held 5 s: its text not set again each frame (%d)" % ev('SETS'))
check(ev('NS.notice.fs[1]:GetText()') == "Your buff runs out" and ev('NS.notice.fs[1]:IsShown()'), "…still on screen")
ex('for i = 1, 200 do NS.NoticeTick(0.05) end')
check(not ev('NS.notice.fs[1]:IsShown()'), "…gone after its time")

# a battleground filling: the roster's news in a burst – your group looked through for Avoid names once after
ex(r'''
NS.db.enemies["Avoidme"] = { name = "Avoidme", avoid = true }; NS.AvoidChanged()
local oR, oN, oE = IsInRaid, GetNumGroupMembers, UnitExists
IsInRaid = function() return true end; GetNumGroupMembers = function() return 40 end
LOOKS = 0
UnitExists = function(u) if u == "raid1" then LOOKS = LOOKS + 1 end return oE(u) end
for i = 1, 20 do fire("GROUP_ROSTER_UPDATE") end
tick(1, 0.1)
IsInRaid, GetNumGroupMembers, UnitExists = oR, oN, oE
NS.db.enemies["Avoidme"] = nil; NS.AvoidChanged()
''')
check(ev('LOOKS') == 1, "a burst of 20 roster changes: your group looked through once for Avoid names (%s)" % ev('LOOKS'))
# a bar's size dragged, and locked mid-drag: the drag ends there (not going on, unpressed, when unlocked again)
ex('NS.StartMove(); local g = WatchXMini.grips and WatchXMini.grips[1]; if g then g:GetScript("OnMouseDown")(g, "LeftButton") end; NS.StopMove()')
check(ev('WatchXMini.grips ~= nil and WatchXMini.sizing == nil') and ev('WatchXMini.grips[1]:GetScript("OnUpdate") == nil'),
      "locked mid-drag of a size: the drag ends there")
# a nameplate's potions, cooldowns and buffs: most enemies have none – no new list for each plate, each sweep
check(ev('NS.ActivePotions(nil) == NS.ActivePotions({}) and NS.ActiveCooldowns(nil) == NS.ActiveCooldowns({ cds = {} })')
      and ev('NS.PlateLayout.Active(nil) == NS.PlateLayout.Active({ buffs = {} })'), "nameplates: none of them, no new list each time")
check(ev('#NS.ActivePotions({ potion = { spell = 1, untilT = GetTime() + 5, label = "Free Action" } })') == 1
      and ev('#NS.ActivePotions({ potion = { spell = 1, untilT = GetTime() - 5, label = "Free Action" } })') == 0, "…one potion: there while it lasts")
errs = errors(ev)
check(not errs, "no errors %s" % (errs[:2],))
print("the core, light:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
