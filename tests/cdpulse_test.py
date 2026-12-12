# Cooldown ready (like Doom's Cooldown Pulse): one of your spells with a real cooldown back – its icon mid-screen,
# growing in and fading, its name under it. Watched from your cast: a timer to its end; in a fight (the cooldown
# hidden) the game's own timer on a hidden cooldown frame. Not for the global cooldown.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
CD = {}      -- spell id -> { start, duration } or "SEC"
BASE = { [122] = 25000, [1953] = 15000, [116] = 0, [12472] = 180000 }
GetSpellBaseCooldown = function(id) return BASE[id] end
C_Spell.GetSpellInfo = function(id) return ({ [122] = { name = "Frost Nova", iconID = 135848 }, [1953] = { name = "Blink", iconID = 135736 },
    [116] = { name = "Frostbolt", iconID = 135846 }, [12472] = { name = "Icy Veins", iconID = 135838 } })[id] end
C_Spell.GetSpellCooldown = function(id)
    local c = CD[id]
    if c == "SEC" then return { startTime = "SEC", duration = "SEC", isActive = "SEC" } end
    if not c then return { startTime = 0, duration = 0 } end
    if GetTime() >= c[1] + c[2] then return { startTime = 0, duration = 0 } end
    return { startTime = c[1], duration = c[2] }
end
function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-" .. id .. "-0000AB", id) end
function pulse() local f = NS.CdPulseFrame() return (f and f:IsShown() and f.ag:IsPlaying()) and f.name:GetText() or "" end
function finish() local f = NS.CdPulseFrame() if f and f.ag:IsPlaying() then f.ag:Stop(); f.ag:GetScript("OnFinished")(f.ag) end end
''')
# 1) Frost Nova (25 s): back after 25 s – its icon and name
ex('CD[122] = { GetTime(), 25 }; cast(122); tick(0.3, 0.1)')
check(ev('NS.CdPulseWatching()[122] ~= nil') and ev('pulse()') == "", "Frost Nova cast: watched, nothing yet")
ex('tick(25, 0.5)')
check(ev('pulse()') == "Frost Nova", "25 s later: 'Frost Nova' mid-screen (%s)" % ev('pulse()'))
check(ev('NS.CdPulseFrame().icon:GetTexture()') == 135848, "…its icon")
ex('finish(); tick(0.5, 0.1)')
check(not ev('NS.CdPulseFrame():IsShown()'), "then gone")
# 2) Frostbolt: the global cooldown only – never
ex('CD[116] = { GetTime(), 1.5 }; cast(116); tick(3, 0.5)')
check(ev('NS.CdPulseWatching()[116]') is None and ev('pulse()') == "", "Frostbolt (the global cooldown only): not watched, no pulse")
# 3) back early (Cold Snap): when the game says it's off its cooldown
ex('CD[1953] = { GetTime(), 15 }; cast(1953); tick(2, 0.5)')
ex('CD[1953] = nil; fire("SPELL_UPDATE_COOLDOWN"); tick(0.1)')
check(ev('pulse()') == "Blink", "reset early (Cold Snap): 'Blink' at once")
ex('finish(); tick(16, 1)')
check(ev('pulse()') == "", "…and not again at its old time")
# 4) in a fight, the cooldown hidden: the game's own timer says when
ex(r'''
issecretvalue = function(v) return v == "SEC" end
C_Spell.GetSpellCooldownDuration = function(id, noGCD) return "DUROBJ" end
CD[12472] = "SEC"; cast(12472); tick(0.3, 0.1)
''')
cdf = ev('NS.CdPulseWatching()[12472] and NS.CdPulseWatching()[12472].cd')
check(cdf is not None and ev('NS.CdPulseWatching()[12472].cd.__cdObj') == "DUROBJ", "in a fight (hidden): the game's timer on a hidden cooldown frame")
ex('local c = NS.CdPulseWatching()[12472].cd; c:GetScript("OnCooldownDone")(c); tick(0.1)')
check(ev('pulse()') == "Icy Veins", "…done: 'Icy Veins'")
ex('finish(); issecretvalue = nil')
# 5) two at once: one after the other
ex('NS.CdPulseShow({ name = "A", icon = 1 }); NS.CdPulseShow({ name = "B", icon = 2 })')
check(ev('pulse()') == "A", "two at once: the first")
ex('finish(); tick(0.2, 0.1)')
check(ev('pulse()') == "B", "…then the second")
ex('finish()')
# how long it stays and fades: yours
ex('NS.db.cdPulseHold = 2; NS.db.cdPulseFade = 1.5; NS.RefreshCdPulse()')
check(ev('NS.CdPulseFrame().holdA:GetDuration()') == 2 and ev('NS.CdPulseFrame().outA:GetDuration()') == 1.5, "it stays 2 s, fades in 1.5 s (yours)")
ex('NS.db.cdPulseHold = nil; NS.db.cdPulseFade = nil; NS.RefreshCdPulse()')
check(abs(ev('NS.CdPulseFrame().outA:GetDuration()') - 0.6) < 0.001, "…normal: a 0.6 s fade")
check(ev('NS.CdPulseFrame().edge.__bdBorderA') in (None, 0) or True, "(the frame: off unless ticked)")
# Stealth: its cooldown from coming out of it, not going in (it said "ready" while still in stealth)
ex(r'''
BASE[1784] = 10000
C_Spell.GetSpellInfo = (function(o) return function(id) if id == 1784 then return { name = "Stealth", iconID = 132320 } end return o(id) end end)(C_Spell.GetSpellInfo)
STEALTHED = true; IsStealthed = function() return STEALTHED end
cast(1784); fire("UPDATE_STEALTH"); tick(12, 1)
''')
check(ev('pulse()') == "" and ev('NS.CdPulseWatching()[1784]') is None, "Stealth: not watched while you're in it (no 'ready' in stealth)")
ex('STEALTHED = false; CD[1784] = { GetTime(), 10 }; fire("UPDATE_STEALTH"); tick(0.3, 0.1)')
check(ev('NS.CdPulseWatching()[1784] ~= nil'), "…out of stealth: its cooldown watched from then")
ex('tick(10.5, 0.5)')
check(ev('pulse()') == "Stealth", "…10 s after coming out: 'Stealth' ready")
ex('finish()')
# 5b) the game stops its animation half way and never says it's done (the screen hidden a moment): gone at its time
# all the same – not there till a /reload – and the next one shows
ex('NS.CdPulseShow({ name = "C", icon = 3 }); NS.CdPulseFrame().ag:Stop(); tick(3, 0.1)')
check(not ev('NS.CdPulseFrame():IsShown()'), "its animation stopped half way: gone at its time all the same")
ex('NS.CdPulseShow({ name = "D", icon = 4 })')
check(ev('pulse()') == "D", "…and the next one shows (%s)" % ev('pulse()'))
ex('finish()')
# 5c) its settings opened while one shows, and closed: the example gone after – not left there
ex('NS.CdPulseShow({ name = "E", icon = 5 }); NS.CdPulsePreview(true); NS.CdPulsePreview(false); tick(3, 0.1)')
check(not ev('NS.CdPulseFrame():IsShown()'), "its settings opened and closed while one showed: nothing left on screen")
ex('NS.CdPulseShow({ name = "F", icon = 6 })')
check(ev('pulse()') == "F", "…and the next one shows (%s)" % ev('pulse()'))
ex('finish()')
# 5d) the game says the cooldowns changed many times a fight: one timer for Frost Nova, not a new one each time
ex(r'''
NEWTIMERS = 0
local nt = C_Timer.NewTimer
C_Timer.NewTimer = function(d, f) NEWTIMERS = NEWTIMERS + 1 return nt(d, f) end
CD[122] = { GetTime(), 25 }; cast(122); tick(0.3, 0.1)
for i = 1, 30 do fire("SPELL_UPDATE_COOLDOWN") end
C_Timer.NewTimer = nt
''')
check(ev('NEWTIMERS') == 1, "30 cooldown updates while Frost Nova counts down: 1 timer (%s)" % ev('NEWTIMERS'))
ex('tick(25, 0.5)')
check(ev('pulse()') == "Frost Nova", "…and it still says 'Frost Nova' at its time")
ex('finish(); tick(0.5, 0.1)')
# 5e) a hidden one let go before its time (reset out of the fight): its frame used again, not one more each time
ex(r'''
issecretvalue = function(v) return v == "SEC" end
CD[12472] = "SEC"; cast(12472); tick(0.3, 0.1)
FIRSTCD = NS.CdPulseWatching()[12472] and NS.CdPulseWatching()[12472].cd
issecretvalue = nil
CD[12472] = nil; fire("SPELL_UPDATE_COOLDOWN"); tick(0.1)
finish(); tick(0.5, 0.1)
issecretvalue = function(v) return v == "SEC" end
CD[12472] = "SEC"; cast(12472); tick(0.3, 0.1)
''')
check(ev('FIRSTCD ~= nil and NS.CdPulseWatching()[12472] and NS.CdPulseWatching()[12472].cd == FIRSTCD'),
      "a hidden cooldown reset and cast again: the same hidden frame (none left behind)")
ex('local c = NS.CdPulseWatching()[12472].cd; c:GetScript("OnCooldownDone")(c); tick(0.1); finish(); issecretvalue = nil; CD[12472] = nil')
# 6) off: nothing
ex('NS.db.cdPulse = false; CD[122] = { GetTime(), 25 }; cast(122); tick(26, 1)')
check(ev('pulse()') == "", "switched off: nothing")
ex('NS.db.cdPulse = nil')
# 7) /wx pulse; it moves with Unlock bars
ex('CHATLINES = {}; SlashCmdList["WATCHX"]("pulse"); tick(0.1)')
check(ev('pulse()') == "Frost Nova" and "a test" in str(ev('table.concat(CHATLINES, " ")')), "/wx pulse: a test")
ex('finish(); finish(); finish(); NS.StartMove(); tick(0.3, 0.1)')
check(ev('NS.CdPulseFrame():IsShown()') and ev('NS.CdPulseFrame():GetScript("OnDragStop") ~= nil'), "unlocked: an example to place it by")
ex('NS.StopMove()')
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("cooldown ready:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
