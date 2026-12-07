# WatchX's warnings mid-screen are a line of its own, where the game's raid warnings show – never the game's raid
# warning frame itself (an addon's line there tainted it: the next real raid warning with a hidden text broke in the
# game's code, "secret number value … tainted by WatchX"). Like the game's: 10 s, then it fades; three at most, the
# newest at the bottom; the same text again: that line again.
import sys
from harness import load, errors

STUBS = r'''
GAMEWARN = {}
function RaidNotice_AddMessage(frame, m) GAMEWARN[#GAMEWARN + 1] = m end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function shown() local t = {} for _, fs in ipairs(NS.notice.fs) do if fs:IsShown() then t[#t + 1] = fs:GetText() end end return t end
function alpha(i) return NS.notice.fs[i]:GetAlpha() end
''')
def lines(): return list(ev('shown()').values())

# 1) an alert, a boost run out, a boost done: each a line of WatchX's own – the game's frame never touched
ex('NS.Alert("SPAWN", "Rare", "Rare spotted: Rak\'shiri")')
ex('NS.Done("Well Fed is back")')
check(len(ev('GAMEWARN')) == 0, "the game's raid warning frame: never given a line by WatchX")
check(lines() == ["Rare spotted: Rak'shiri", "Well Fed is back"], "…WatchX's own lines mid-screen, the newest at the bottom " + str(lines()))
check(ev('(NS.notice.f:GetPoint(1))') == "TOP" and ev('select(2, NS.notice.f:GetPoint(1)) == RaidWarningFrame'),
      "…where the game's raid warnings show (it follows that frame)")
check(ev('NS.notice.lines[2].g') == 1 and ev('NS.notice.lines[2].r') < 0.5, "…good news green")
check(ev('_G.WatchXNotice:GetFrameStrata()') is not None and ev('NS.notice.f.__name') == "WatchXNotice", "…its own frame")

# 2) it fades in, holds 10 s, fades out over 3 s, then gone
ex('tick(0.1, 0.1)')
check(0 < ev('alpha(1)') < 1, "fading in")
ex('tick(5, 0.1)')
check(ev('alpha(1)') == 1, "held")
ex('tick(6.5, 0.1)')
check(0 < ev('alpha(1)') < 1 and len(lines()) == 2, "after 10 s: fading out")
ex('tick(2, 0.1)')
check(lines() == [] and not ev('NS.notice.f:IsShown()'), "after 13 s: gone, the frame hidden")

# 3) three at most: a fourth – the oldest goes; the same text again – that line again, at the bottom
ex('NS.Done("one"); NS.Done("two"); NS.Done("three"); NS.Done("four")')
check(lines() == ["two", "three", "four"], "a fourth: the oldest goes " + str(lines()))
ex('tick(5, 0.1); NS.Done("two")')
check(lines() == ["three", "four", "two"], "the same text again: one line, at the bottom " + str(lines()))
ex('tick(9, 0.1)')
check(lines() == ["two"], "…its time from then: it stays as the others go " + str(lines()))
check(len(ev('GAMEWARN')) == 0, "…and still nothing on the game's frame")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("mid-screen line:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
