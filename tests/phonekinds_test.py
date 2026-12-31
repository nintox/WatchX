# Sent to your phone: every kind of alert on or off on its own, in one place (Settings > Alerts & scan); the two
# that had a switch before (a rare dies, your queue pops) keep it; a test always goes.
import os, sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

KINDS = ["SPAWN", "DEATH", "PLAYER", "LOOT", "ENEMY", "FRIEND", "ATTACK", "AFK", "QUEUE", "SNIPE"]
on = {k: ev('NS.PhoneKindOn("%s")' % k) for k in KINDS}
check(all(on.values()), "as it comes: every kind goes to the phone %s" % on)
ex('NS.SetPhoneKind("ATTACK", false)')
check(ev('NS.PhoneKindOn("ATTACK")') is False and ev('NS.db.phoneOff.ATTACK') is True, "one off: that one only")
check(ev('NS.PhoneKindOn("SPAWN")') is True and ev('NS.PhoneKindOn("TEST")') is True, "…the others on, and a test always goes")
ex('NS.SetPhoneKind("AFK", false)')
check(ev('NS.PhoneKindOn("LOGOUT")') is False, "the AFK warning and the logout itself: one switch")
ex('NS.SetPhoneKind("DEATH", false); NS.SetPhoneKind("QUEUE", false)')
check(ev('NS.db.notifyDeath') is False and ev('NS.db.notifyQueue') is False, "a rare dies, your queue pops: their own switches, as before")
ex('NS.SetPhoneKind("ATTACK", true); NS.SetPhoneKind("AFK", true); NS.SetPhoneKind("DEATH", true); NS.SetPhoneKind("QUEUE", true)')
check(ev('NS.db.phoneOff') is None and all(ev('NS.PhoneKindOn("%s")' % k) for k in KINDS), "all on again: nothing kept")

here = os.path.dirname(os.path.abspath(__file__))
ui = open(os.path.join(here, "..", "UI.lua"), encoding="utf-8").read()
check('section("SENT TO YOUR PHONE")' in ui and ui.count('    phone("') == len(KINDS), "Settings > Alerts & scan: Sent to your phone, a switch for each kind")
check('module("Phone alerts"' in ui, "…and Phone alerts in Settings > WatchX, opening that page")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("phone kinds:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
