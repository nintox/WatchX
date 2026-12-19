# Resurrection timer: in a battleground, a small icon with the seconds to the spirit healer's next wave, there all
# the time (the waves come every 30 seconds for everyone, so it says when the enemies are back too). Dead and in the
# spirit healer's queue, the game says it (GetAreaSpiritHealerTime): exact, and the waves after it every 30 seconds
# from it. Before you've died in the game: worked out from how long it has run (GetBattlefieldInstanceRunTime), its
# number grey. Its ticker only in a battleground. /wx rez tests it, Unlock moves it (it lines up with the others),
# and it's a switch in Settings > Battlegrounds and in the setup guide.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load('''
DEAD = false; KIND = "none"; HEALER = 0; RUNSTART = nil
function UnitIsDeadOrGhost() return DEAD end
function IsInInstance() return KIND ~= "none", KIND end
HEALER_AT = nil   -- (the game's count running down to a wave: whole seconds)
function GetAreaSpiritHealerTime() if HEALER_AT then return math.max(0, math.ceil(HEALER_AT - GetTime())) end return HEALER end
function GetBattlefieldInstanceRunTime() if RUNSTART then return (GetTime() - RUNSTART) * 1000 end return 0 end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

R = 'NS.Rez'
def shown(): return bool(ev('WatchXRezTimer ~= nil and WatchXRezTimer:IsShown()'))
def num(): return ev('WatchXRezTimer and WatchXRezTimer.num:GetText()')
def sure(): return ev('WatchXRezTimer and WatchXRezTimer.wxSure')
def grey(): return ev('(function() local r, g, b = WatchXRezTimer.num:GetTextColor() return r < 0.7 and g < 0.7 and b < 0.7 end)()')
def gold(): return ev('(function() local r, g, b = WatchXRezTimer.num:GetTextColor() return r == 1 and g > 0.7 and b == 0 end)()')

# out in the world: nothing, no ticker; dead there too
ex('fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown() and not ev('%s.Ticking()' % R), "in the world: no icon, no ticker")
ex('DEAD = true; HEALER = 20; fire("PLAYER_DEAD"); tick(0.5); DEAD = false; HEALER = 0')
check(not shown() and not ev('%s.Ticking()' % R), "dead outside a battleground: nothing")

# into a battleground: ticking; how long it has run not told yet: there all the same, a grey ? (seen in game: no
# icon at all in Arathi Basin before a death)
ex('KIND = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(ev('%s.Ticking()' % R) and shown() and num() == "?" and grey() and ev('WatchXRezTimer.cd.__cd') is None,
      "in a battleground, nothing known yet: the icon with a grey ?, no sweep (%s)" % num())
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("bg check")')
check("doesn't tell how long this battleground has run" in str(ev('table.concat(PRINTS, " ")')), "…/wx bg check says the game doesn't tell its time")
# it has run 95 s: the next wave in 25 (they count from its start), a guess: grey
ex('RUNSTART = GetTime() - 95; tick(0.3)')
check(shown() and num() in ("25", "24") and sure() is False and grey(), "alive, it has run 95 s: 25 to the next wave, grey, a guess (%s)" % num())
check(ev('WatchXRezTimer:GetWidth()') == 36 and ev('WatchXRezTimer:GetHeight()') == 36, "a small icon (36 x 36)")
ex('PRINTS = {}; SlashCmdList.WATCHX("bg check")')
check("has run (1m 35s)" in str(ev('table.concat(PRINTS, " ")')), "…/wx bg check says how long it has run (%s)" % ev('table.concat(PRINTS, " ")'))

# dead, a ghost by the spirit healer: the game's 17 – exact, white
ex('DEAD = true; HEALER = 17; fire("PLAYER_DEAD"); fire("AREA_SPIRIT_HEALER_IN_RANGE"); tick(0.2)')
check(shown() and num() == "17" and sure() is True and not grey() and not gold(), "dead, in the queue: the game's 17, white (%s)" % num())
ex('tick(0.6)')
check(num() in ("17", "16"), "…runs down smoothly between the game's whole numbers (%s)" % num())
ex('HEALER_AT = GetTime() + 4.5; tick(1.2)')
check(num() in ("5", "4", "3") and gold(), "the game's count moved on: ours follows, gold near the wave (%s)" % num())
# the wave: alive again – still there, the next wave 30 seconds on, exact
ex('tick(3.3, 0.2); HEALER_AT = nil; DEAD = false; HEALER = 0; fire("PLAYER_UNGHOST"); fire("PLAYER_ALIVE"); tick(10, 0.2)')
check(shown() and num() in ("21", "20", "19") and sure() is True, "brought back: still there, 10 s after the wave about 20 to the next (%s)" % num())
ex('tick(30, 0.2)')
check(num() in ("21", "20", "19"), "…and every 30 seconds after it (%s)" % num())
check(ev('%s.Ticking()' % R), "…its ticker on in the battleground")
# dead but not in the queue (lying there): the waves known go on
ex('DEAD = true; fire("PLAYER_DEAD"); tick(0.4)')
check(shown() and sure() is True, "dead, not in the queue yet: the known waves")
# a hidden value from the game: the known waves, no error
ex('HEALER = setmetatable({}, { __secret = true }); local oP = NS.Plain; NS.Plain = function(v) if type(v) == "table" then return nil end return v end; tick(0.6); NS.Plain = oP; HEALER = 0; DEAD = false')
check(shown(), "a hidden value from the game: the known waves still")

# switched off: nothing; on again: there
ex('NS.db.rezTimer = false; NS.Rez.Check(); tick(0.3)')
check(not shown() and not ev('%s.Ticking()' % R), "switched off: nothing, no ticker")
ex('NS.db.rezTimer = nil; NS.Rez.Check(); tick(0.3)')
check(shown(), "on again (standard): there")
# another battleground: its own waves (a guess again)
ex('RUNSTART = GetTime() - 10; fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
check(shown() and num() in ("20", "19") and sure() is False, "another battleground: from its own start, a guess again (%s)" % num())
# out of the battleground: off
ex('KIND = "none"; RUNSTART = nil; fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
check(not shown() and not ev('%s.Ticking()' % R), "back in the world: nothing")

# /wx rez: a test wave of 10 seconds, then gone
ex('SlashCmdList.WATCHX("rez"); tick(0.2)')
check(shown() and num() in ("10", "9"), "/wx rez: a test, from 10 seconds (%s)" % num())
ex('tick(10.5)')
check(not shown() and not ev('%s.Ticking()' % R), "…gone when it's over, its ticker off")

# Unlock: there to move, lined up with the others; right-click hides it or opens its settings
ex('NS.StartMove(); tick(0.2)')
check(shown() and ev('WatchXRezTimer:GetScript("OnDragStop") ~= nil'), "Unlock bars: there to drag")
ex('WatchXRezTimer.dragging = true; WatchXRezTimer:GetScript("OnDragStop")(WatchXRezTimer)')
check(ev('NS.db.rezPoint ~= nil'), "…dragged: its place kept")
ex('NS.StopMove(); tick(0.2)')
check(not shown(), "locked again: gone (in the world)")

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"WatchXRezTimer",' in ui and 'WatchXRezTimer = { "Resurrection timer", "bg"' in ui and "ns.RezMove(true)" in ui and "ns.RezMove(false)" in ui,
      "in Unlock: snaps with the others, its right-click menu")
check('check("Resurrection timer", "The seconds to your next wave, and in red the enemies\' once WatchX has seen it"' in ui, "its switch in Settings > Battlegrounds")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("Resurrection timer", "The seconds to the next wave' in sg, "a tick in the setup guide")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.12"')[0]
check('"Resurrection timer: there all the time"' in news, "What's new under 2.52.13")
toc = open(ROOT + "WatchX.toc", encoding="utf-8").read()
check("Rez.lua" in toc, "in the TOC")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("rez:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
