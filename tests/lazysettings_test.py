# The settings' pages (some 1400 frames – nine tenths of what WatchX makes) are built the first time they're wanted,
# not at login: the login lighter. Esc > Options > AddOns > WatchX is there from the start; the window opens on the
# page you were last on, from a cold start too.
import sys
from harness import load, errors

lua, ex, ev = load('WatchXDB = { settingsLast = "level", settingsScroll = { level = 0 } }')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

check(ev('NS.settingsBuilt') is False, "at login: the settings' pages not built")
check(ev('WatchXOptions') is None and ev('WatchXTargetOptions') is None, "…no page there yet")
n0 = ev('#FRAMES')
ex('NS.OpenSettingsLast(); tick(0.3, 0.1)')
check(ev('NS.settingsBuilt') is True and ev('WatchXOptions ~= nil') and ev('WatchXTargetOptions ~= nil'), "opened: the pages built")
check(ev('#FRAMES') - n0 > 500, "…most of what WatchX makes, made only then (%d)" % (ev('#FRAMES') - n0))
check(ev('NS.SettingsShown()') == "level", "…on the page you were last on, from a cold start (%s)" % ev('NS.SettingsShown()'))
n1 = ev('#FRAMES')
ex('NS.CloseWindow(); NS.OpenWindow("main"); tick(0.3, 0.1)')
check(ev("#FRAMES") - n1 < 1000, "opened again: not built twice (%d new, its cards)" % (ev('#FRAMES') - n1))

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("lazy settings:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
