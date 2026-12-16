# The Enemies list's look (Settings > Enemies list): its background as solid as chosen (0 to 100 %, in steps of 10 –
# the text untouched, at 0 % only the text); and the whole list fades (80 % as standard, 20 to 100 %) once no enemy
# has been near for 30 seconds, back to full when one is. In a dungeon its fade comes on top; unlocked it's solid.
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
function SEE(key) NS.nearby[key] = { key = key, name = key, first = key, class = "PRIEST", level = 55, last = time(), firstSeen = time() - 60 }; NS.RefreshNearby() end
SEE("Neil-X"); tick(0.3)''')
def alpha(): return round(ev('WatchXNearby:GetAlpha()') or 1, 3)
def bga(): return round(ev('WatchXNearby.wxBgA') or 1, 3)
def fill(): return ev('(function() local _, _, _, a = WatchXNearby.wxBox.fill[6]:GetVertexColor() return a end)()')
def edge(): return ev('(function() local _, _, _, a = WatchXNearby.wxBox.edge[5]:GetVertexColor() return a end)()')
check(ev('WatchXNearby:IsShown()') and alpha() == 1 and bga() == 1, "an enemy near: the list solid, its background too (%s, %s)" % (alpha(), bga()))
ex(r'''
NS.OpenSettings(); tick(0.3, 0.1); NS.OpenWindow("enemies"); tick(0.3, 0.1)
function ONPAGE(f) for i = 1, 6 do if not f then return false end if f.GetName and f:GetName() == "WatchXNearbyOptions" then return true end f = f:GetParent() end return false end
BACK, QUIET = nil, nil
for _, f in ipairs(FRAMES) do
    if rawget(f, "minus") and rawget(f, "val") and ONPAGE(f:GetParent()) then
        if f.val:GetText() == "100%" then BACK = f elseif f.val:GetText() == "80%" then QUIET = f end
    end
end
function STEP(st, d, n) for i = 1, n do local b = d < 0 and st.minus or st.plus; b:GetScript("OnClick")(b) end end
''')
check(ev('BACK ~= nil') and ev('QUIET ~= nil'), "Settings > Enemies list: Background (100%) and When it's quiet (80%)")

# the background
ex('STEP(BACK, -1, 4); tick(0.3)')
check(ev('BACK.val:GetText()') == "60%" and bga() == 0.6 and abs(edge() - 0.6) < 0.001 and alpha() == 1,
      "Background four steps down: 60%%, the background and its line at it, the list (its text) solid (%s, %s)" % (bga(), alpha()))
ex('STEP(BACK, -1, 10); tick(0.3)')
check(ev('BACK.val:GetText()') == "0%" and fill() == 0 and edge() == 0 and alpha() == 1, "…down to 0%: no background, only the text")
ex('STEP(BACK, 1, 12); tick(0.3)')
check(ev('BACK.val:GetText()') == "100%" and bga() == 1, "…not over 100%")

# quiet: no enemy near for 30 seconds
ex('tick(20, 1)')
check(alpha() == 1, "20 seconds since the last one: still solid")
ex('tick(12, 1)')
check(alpha() == 0.8, "30 seconds and more, no one near: the whole list at 80%% (%s)" % alpha())
ex('STEP(QUIET, -1, 2); tick(1.1, 1)')
check(ev('QUIET.val:GetText()') == "60%" and alpha() == 0.6, "When it's quiet two steps down: 60%% (%s)" % alpha())
ex('STEP(QUIET, -1, 10); tick(1.1, 1)')
check(ev('QUIET.val:GetText()') == "20%", "…not under 20%")
ex('STEP(QUIET, 1, 2); SEE("Spet-X"); tick(0.3)')
check(alpha() == 1, "an enemy shows up: back to full at once")
ex('tick(31, 1); INSIDE, KIND = true, "party"; NS.RefreshNearby(); tick(0.3)')
check(alpha() == round(0.35 * 0.4, 3), "in a dungeon, quiet: its fade on top (35%% of 40%%: %s)" % alpha())
ex('INSIDE, KIND = false, "none"; NS.StartMove(); tick(0.3)')
check(alpha() == 1, "unlocked: solid, to place it (%s)" % alpha())
ex('NS.StopMove(); tick(0.3)')

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('stepper("Background", "How solid the list\'s background is' in ui and 'stepper("When it\'s quiet"' in ui, "both in Settings > Enemies list")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.13"')[0]
check('"Enemies list: quieter when no one\'s near"' in news and '"Opacity: the background only"' in news, "What's new under 2.52.14")

e = errors(ev)
check(not e, "no Lua errors " + str(e[:3]))
print("\nlist look: %d FAILED" % len(fails) if fails else "\nlist look: ALL PASSED")
sys.exit(1 if fails else 0)
