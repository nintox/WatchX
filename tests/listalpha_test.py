# The Enemies list's opacity (Settings > Enemies list): 20 to 100 %, in steps of 10, the list at it at once; in a
# dungeon the fade there comes on top of it; unlocked it's at your opacity too.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load('''
INSIDE, KIND = false, "none"
function IsInInstance() return INSIDE, KIND end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('''NS.db.nearby = true; NS.db.nearbyShowEmpty = true
NS.nearby["Neil-X"] = { key = "Neil-X", name = "Neil Goldman", first = "Neil", class = "PRIEST", level = 55, last = time(), firstSeen = time() - 60 }
NS.RefreshNearby(); tick(0.3)''')
def alpha(): return round(ev('WatchXNearby:GetAlpha()') or 1, 3)
check(ev('WatchXNearby:IsShown()') and alpha() == 1, "the list: solid to start (%s)" % alpha())
ex(r'''
NS.OpenSettings(); tick(0.3, 0.1); NS.OpenWindow("enemies"); tick(0.3, 0.1)
function ONPAGE(f) for i = 1, 6 do if not f then return false end if f.GetName and f:GetName() == "WatchXNearbyOptions" then return true end f = f:GetParent() end return false end
OP = nil
for _, f in ipairs(FRAMES) do
    if rawget(f, "minus") and rawget(f, "val") and ONPAGE(f:GetParent()) and f.val:GetText() == "100%" then OP = f end
end
function STEP(d, n) for i = 1, n do local b = d < 0 and OP.minus or OP.plus; b:GetScript("OnClick")(b) end end
''')
check(ev('OP ~= nil'), "Settings > Enemies list: Opacity, 100%")
ex('STEP(-1, 4); tick(0.3)')
check(ev('OP.val:GetText()') == "60%" and alpha() == 0.6, "…four steps down: 60%%, the list at it (%s)" % alpha())
ex('STEP(-1, 10); tick(0.3)')
check(ev('OP.val:GetText()') == "20%" and alpha() == 0.2, "…not under 20%")
ex('STEP(1, 3); tick(0.3)')
check(ev('OP.val:GetText()') == "50%" and alpha() == 0.5, "…back up to 50%")
ex('INSIDE, KIND = true, "party"; NS.RefreshNearby(); tick(0.3)')
check(alpha() == 0.175, "in a dungeon: its fade on top of it (35%% of 50%%: %s)" % alpha())
ex('INSIDE, KIND = false, "none"; NS.StartMove(); tick(0.3)')
check(alpha() == 0.5, "unlocked: at your opacity (%s)" % alpha())
ex('NS.StopMove(); tick(0.3); STEP(1, 10); tick(0.3)')
check(ev('OP.val:GetText()') == "100%" and alpha() == 1, "…and not over 100%")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.12"')[0]
check('"Enemies list: opacity"' in news, "What's new under 2.52.13")

e = errors(ev)
check(not e, "no Lua errors " + str(e[:3]))
print("\nlist opacity: %d FAILED" % len(fails) if fails else "\nlist opacity: ALL PASSED")
sys.exit(1 if fails else 0)
