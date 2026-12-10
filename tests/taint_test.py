# The game's own globals are never written anew by WatchX. In the game a global an addon writes is the addon's from
# then on (tainted): the game's own code that reads it can't do what only it may – 2.52.2's first build wrote
# StaticPopupDialogs = StaticPopupDialogs or {} and Esc was blocked from stopping a cast ("WatchX has been blocked
# from an action only available to the Blizzard UI": SpellStopCasting, SpellStopTargeting). Every WatchX file runs
# here with each write to a global seen: loading, logging in, the settings' pages, unlocking, the chat.
from harness import load, errors

lua, ex, ev = load(watch_globals=True)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.OpenWindow("main")')
for page in ("alerts", "enemies", "plates", "kos", "journal", "whispers", "procs", "resources"):
    ex('NS.OpenWindow("%s")' % page)
ex('NS.StartMove(); NS.StopMove()')
ex('if NS.Whispers then NS.Whispers.Open(); NS.Whispers.Toggle() end')
ex('fire("CHAT_MSG_WHISPER", "hi :)", "Kari-Heal", "", "", "", "", 0, 0, "", 0, 1, "")')
ex('fire("CHAT_MSG_GUILD", "hello", "Bram-Stone", "", "", "", "", 0, 0, "", 0, 2, "")')
ex('tick(5)')
w = list(ev('GAME_WRITES').values())
check(not w, "no global of the game's written anew by WatchX (%s)" % w)
check(not errors(ev), "no errors (%s)" % errors(ev)[:3])
if fails:
    print("%d FAILED" % len(fails)); raise SystemExit(1)
print("all taint checks passed")
