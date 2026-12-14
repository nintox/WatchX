# Buffs from others: a big one someone else puts on you (Innervate, Blessing of Protection …) – its icon mid-screen
# with who it's from, and a sound. Yours on yourself, small buffs, harmful ones and the switch off: nothing.
import sys
from harness import load, errors

STUBS = r'''
function UnitName(u) if u == "player" then return "Rikerud", nil elseif u == "party1" then return "Kari", nil end return nil end
function UnitIsUnit(a, b) return a == b end
SOUNDS = 0
function PlaySound() SOUNDS = SOUNDS + 1 end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function pulse() local f = NS.CdPulseFrame() return (f and f:IsShown()) and f.name:GetText() or "" end
function done() local f = NS.CdPulseFrame() if f then NS.CdPulseDone(); f:Hide() end end
function gets(name, id, src, harm) fire("UNIT_AURA", "player", { addedAuras = { { name = name, spellId = id, sourceUnit = src, icon = 136048, isHarmful = harm or false, auraInstanceID = id } } }) end
''')
ex('gets("Innervate", 29166, "party1")')
check(ev('pulse()') == "Innervate from Kari", "Innervate from a friend: its icon mid-screen, their name (%s)" % ev('pulse()'))
check(ev('NS.CdPulseFrame().icon:GetTexture()') == 136048, "…its icon")
check(ev('SOUNDS') >= 1, "…and a sound")
ex('done(); tick(3, 0.5); gets("Blessing of Protection", 99999, nil)')
check(ev('pulse()') == "Blessing of Protection", "a rank with another ID, who from not told: by its name, no name under it (%s)" % ev('pulse()'))
ex('done(); tick(3, 0.5); gets("Innervate", 29166, "player")')
check(ev('pulse()') == "", "your own on yourself: nothing")
ex('done(); tick(3, 0.5); gets("Power Word: Fortitude", 10938, "party1")')
check(ev('pulse()') == "", "a small buff: nothing")
ex('done(); tick(3, 0.5); NS.db.bigBuffs = false; gets("Power Infusion", 10060, "party1")')
check(ev('pulse()') == "", "switched off: nothing")
ex('NS.db.bigBuffs = nil; gets("Power Infusion", 10060, "party1")')
check(ev('pulse()') == "Power Infusion from Kari", "on again: Power Infusion")
ex('done(); gets("Power Infusion", 10060, "party1")')
check(ev('pulse()') == "", "…the same again at once: once")
ex('done(); tick(3, 0.5); fire("UNIT_AURA", "player", { isFullUpdate = true })')
check(ev('pulse()') == "", "a full update (a loading screen): nothing")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("buffs from others:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
