# The setup guide: on the first start a page for each part of WatchX – a picture, what it does, how to use it, ticks
# that switch it on or off at once; Skip keeps what's set. A new install starts with every part but the Enemies list off: only what you tick
# is on.
import re, sys
from harness import load, errors, ROOT

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

check(ev('NS.db.nearby') == True and ev('NS.db.scanOn') == False, "a new install: the Enemies list on, the rare scan off")
ex('fire("PLAYER_ENTERING_WORLD"); tick(5, 0.5)')
check(ev('WatchXWizard ~= nil and WatchXWizard:IsShown()'), "the first start: the setup guide opens by itself")
check(ev('WatchXWizard.title:GetText()') == "Welcome to WatchX" and ev('WatchXWizard.next:GetText()') == "Start", "page 1: welcome, Start")
titles = []
for i in range(20):
    titles.append(str(ev('WatchXWizard.title:GetText()')))
    if ev('WatchXWizard.next:GetText()') == "Done": break
    ex('WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next)')
print("    pages: " + " | ".join(titles))
check("The Enemies list" in titles and "Warning cards" in titles and "KOS, bounties and the Killboard" in titles and "Your bars" in titles
      and "Health & power" in titles and "Combat text" in titles and "Your class" in titles
      and "Rare scan and phone alerts" in titles and titles[-1] == "All set", "a page for each part, All set at the end")
check("Teleports and portals" in titles, "a mage: the teleports page too")
# back to the Enemies page: its ticks work at once
ex('for i = 1, 20 do WatchXWizard.back:GetScript("OnClick")(WatchXWizard.back) end; WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next)')
check(ev('WatchXWizard.title:GetText()') == "The Enemies list" and ev('WatchXWizard.img:IsShown()'), "the Enemies page, with its picture")
check(ev('WatchXWizard.ticks[1]:IsShown() and WatchXWizard.ticks[1].label:GetText()') == "Show the Enemies list" and ev('WatchXWizard.ticks[1].cb:GetChecked()'), "its first tick: the list, ticked")
HOW = '(function() local t = {} for _, fs in ipairs(WatchXWizard.howLines.fs) do if fs:IsShown() then t[#t + 1] = fs:GetText() end end return table.concat(t, "\\n") end)()'
check("Click the title" in str(ev(HOW)), "how to: click the title for the Enemies window")
check(ev('WatchXWizard.ticks[1].cb.text:GetText()') == "ON", "a green ON switch")
ex('local cb = WatchXWizard.ticks[1].cb; cb:GetScript("OnClick")(cb)')
check(ev('NS.db.nearby') == False and ev('WatchXWizard.ticks[1].cb.text:GetText()') == "OFF", "click it: red OFF, the list off at once")
ex('local cb = WatchXWizard.ticks[1].cb; cb:GetScript("OnClick")(cb)')
# the rare scan page: tick it on
ex('for i = 1, 14 do if WatchXWizard.title:GetText() ~= "Rare scan and phone alerts" then WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next) end end')
ex('local cb = WatchXWizard.ticks[1].cb; cb:GetScript("OnClick")(cb)')
check(ev('NS.db.scanOn') == True, "the rare scan: switched on in the guide")
# Done: closed, not shown again by itself
ex('for i = 1, 5 do WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next) end')
check(not ev('WatchXWizard:IsShown()') and ev('NS.db.wizardSeen') == True, "Done: closed, and seen")
# no page with more ticks than the window holds; a class's own only for that class (this one's a mage)
counts = [int(ev('#(NS.WizardPages()[%d].ticks or {})' % i)) for i in range(1, int(ev('#NS.WizardPages()')) + 1)]
check(max(counts) <= 12, "at most twelve ticks on a page, as many as fit over the buttons (%s; tests/layout_check.py wizard draws them)" % counts)
ex('NS.ShowWizard(); for i = 1, 14 do if WatchXWizard.title:GetText() ~= "Your class" then WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next) end end')
shown = [str(ev('WatchXWizard.ticks[%d].label:GetText()' % i)) for i in range(1, int(ev('#WatchXWizard.ticks')) + 1) if ev('WatchXWizard.ticks[%d]:IsShown()' % i)]
check(shown == ["Class procs", "The game's proc art", "Buffs & procs", "Cooldown ready", "Buffs from others", "Trinket ready", "Red on your action buttons", "Restock"], "Your class, a mage: procs, their look, Buffs & procs, cooldowns, buffs from others, trinket ready, red buttons, restock – no combo points (%s)" % shown)
# where your hits show: one of three – a click on one, the others off at once
ex('NS.ShowWizard(); for i = 1, 14 do if WatchXWizard.title:GetText() ~= "Combat text" then WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next) end end')
ex('function tickNamed(n) for _, t in ipairs(WatchXWizard.ticks) do if t:IsShown() and t.label:GetText() == n then return t.cb end end end')
ex('local cb = tickNamed("…your hits in your own place"); cb:SetChecked(false); cb:GetScript("OnClick")(cb)')
ex('local cb = tickNamed("…the game\'s numbers"); cb:SetChecked(false); cb:GetScript("OnClick")(cb)')
check(ev('NS.Flow.Where()') == "game" and ev('tickNamed("…the game\'s numbers"):GetChecked()') and not ev('tickNamed("…your hits in your own place"):GetChecked()'),
      "where your hits show: one of three in the guide too – the one before off at once")
ex('local cb = tickNamed("…your hits over your target"); cb:SetChecked(false); cb:GetScript("OnClick")(cb)')
check(ev('NS.Flow.Where()') == "target" and not ev('tickNamed("…the game\'s numbers"):GetChecked()'), "…over your target: back, the game's off")
ex('WatchXWizard.skip:GetScript("OnClick")(WatchXWizard.skip)')
ex('SlashCmdList["WATCHX"]("setup")')
check(ev('WatchXWizard:IsShown()') and ev('WatchXWizard.title:GetText()') == "Welcome to WatchX", "/wx setup: again, from the start")
ex('WatchXWizard.skip:GetScript("OnClick")(WatchXWizard.skip)')
check(not ev('WatchXWizard:IsShown()'), "Skip setup: closed")
# the settings' first page (the others the same, read as each opens): every part an ON / OFF switch, green or red
ex('NS.OpenSettings(); tick(0.3, 0.1)')
ex('function switches() local out = {} for _, c in ipairs(FRAMES) do if c.get and c.track and c.label and c.label.GetText and (c.label:GetText() == "ON" or c.label:GetText() == "OFF") then out[#out + 1] = c end end local first, mine = out[1] and out[1].__parent, {} for _, c in ipairs(out) do if c.__parent == first then mine[#mine + 1] = c end end return mine end')
n = ev('#switches()')
print("    switches: " + str(n))
check(n >= 10, "the parts: ON / OFF switches (" + str(n) + ")")
check(ev('(function() for _, s in ipairs(switches()) do if (s.get() and "ON" or "OFF") ~= s.label:GetText() then return false end end return true end)()'),
      "each says what's on: ON when on, OFF when off")
ex('local s = switches()[1]; NOWAS = s.get() and true or false; s:SetChecked(not NOWAS); s:GetScript("OnClick")(s); NOW = s.get() and true or false; NOWT = s.label:GetText(); s:SetChecked(NOW and false or true); s:GetScript("OnClick")(s)')
check(ev('NOW') != ev('NOWAS') and ev('NOWT') == ("ON" if ev('NOW') else "OFF"), "click one: it flips, and its colour with it")
# every part on the settings' first page has its switch in the setup guide too (flip it there: a tick there changes)
ex(r"""
function guideVals()
  local t = {}
  for _, p in ipairs(NS.WizardPages()) do for _, tk in ipairs(p.ticks or {}) do local ok, v = pcall(tk[3]); t[#t + 1] = ok and (v and true or false) or "err" end end
  return t
end
function missing()
  local out = {}
  for _, sw in ipairs(switches()) do
    local before = guideVals()
    local was = sw.get() and true or false
    sw:SetChecked(not was); sw:GetScript("OnClick")(sw)
    local after, changed = guideVals(), false
    for i = 1, #before do if before[i] ~= after[i] then changed = true end end
    if (sw.get() and true or false) ~= was then sw:SetChecked(was); sw:GetScript("OnClick")(sw) end
    if not changed then out[#out + 1] = sw.nameFS and sw.nameFS:GetText() or "?" end
  end
  return table.concat(out, ", ")
end
""")
# (the test world says every addon is loaded; One bag refuses to switch on beside another bag addon, so none of those here)
ex('local o = C_AddOns.IsAddOnLoaded; local bag = {}; for _, n in ipairs({ "Baganator", "Bagnon", "AdiBags", "ArkInventory", "BetterBags", "Sorted", "Inventorian", "LiteBag", "OneBag3" }) do bag[n] = true end; C_AddOns.IsAddOnLoaded = function(n) if bag[n] then return false end return o(n) end')
miss = str(ev('missing()'))
check(miss == "", "every part on the settings' first page has its switch in the setup guide" + (" – missing: " + miss if miss else ""))

# every page's ticks fit above the buttons for each class (its words wrapped as the game would: ~67 letters a line
# at 376 px, 15 px a line) – a rogue's and a druid's class page have the most
import math
H = int(re.search(r"local W, H, [^=]*= \d+, (\d+)", open(ROOT + "SetupGuide.lua", encoding="utf-8").read()).group(1))   # (the window's own height)
LIMIT = -(H - 90)
for cls in ("ROGUE", "DRUID", "MAGE", "WARRIOR"):
    ex('UnitClass = function(u) return "%s", "%s" end' % (cls, cls))
    for i in range(1, int(ev('#NS.WizardPages()')) + 1):
        title = str(ev('NS.WizardPages()[%d].title' % i))
        text = str(ev('NS.WizardPages()[%d].text or ""' % i))
        lines = sum(max(1, math.ceil(len(par) / 67)) for par in text.split("\n"))
        th = lines * 15
        nt = int(ev('(function() local n = 0 for _, t in ipairs(NS.WizardPages()[%d].ticks or {}) do if not t[5] or t[5]() then n = n + 1 end end return n end)()' % i))
        y = -52 - 26 - th - 18
        step = 38 if nt <= 1 else max(36, min(40, (H - 56 - 34 + y) // (nt - 1)))
        last = y - (nt - 1) * step if nt else y
        if last < LIMIT:
            check(False, "%s, %s: the last tick at %d – under the buttons (%d)" % (cls, title, last, LIMIT))
check(True, "every page's ticks above the buttons (rogue, druid, mage, warrior)")
ex('UnitClass = function(u) return "Mage", "MAGE" end')
# a tick that's on another page of the settings than its page's: that one said
kos = ev('(function() for _, p in ipairs(NS.WizardPages()) do for _, t in ipairs(p.ticks or {}) do if t[1] == "KOS and WANTED on the map" then return t[6] end end end end)()')
check(kos == "KOS & bounties", "the map page's KOS tick: later in KOS & bounties (%s)" % kos)
welcome = str(ev('table.concat(NS.WizardPages()[1].how, " ")'))
check("Start|r" in welcome and "Next|r" not in welcome, "the welcome page says Start, as its button")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))

# a new install (no saved settings yet): every part the guide has a tick for but the Enemies list is off – each tick unticked, but the look's
# own (a look, not a part) – and nothing said about it in the chat; the guide opens; a tick turns its part on
lua2, ex2, ev2 = load("WatchXDB = nil")
ON = '''(function() local t = {} for pi, p in ipairs(NS.WizardPages()) do for _, s in ipairs(p.ticks or {}) do
  local ok, v = pcall(s[3]); local name = type(s[1]) == "string" and s[1] or "?"
  if ok and v and name ~= "Silver look" and name ~= "Dark look" then t[#t + 1] = name end end end return table.concat(t, ", ") end)()'''
check(ev2(ON) == "Show the Enemies list, Buttons in its title", "a new install: only the Enemies list's ticks on (%s)" % ev2(ON))
check(ev2('NS.db.nearby') == True and ev2('NS.db.castBar') != True and ev2('NS.db.procs') == False, "…the Enemies list on, the cast bar and the procs off")
said = [str(l) for l in list(ev2("CHATLINES").values()) if " is off" in str(l) or "hidden" in str(l)]
check(said == [], "…and nothing said about it in the chat (%s)" % said[:2])
ex2('fire("PLAYER_ENTERING_WORLD"); tick(5, 0.5)')
check(ev2('WatchXWizard ~= nil and WatchXWizard:IsShown()'), "…the setup guide opens by itself")
ex2('NS.ShowWizard(2)')
check(ev2('WatchXWizard.ticks[1].label:GetText()') == "Show the Enemies list" and ev2('WatchXWizard.ticks[1].cb:GetChecked()'), "…the Enemies list's tick: ticked")
ex2('local cb = WatchXWizard.ticks[1].cb; cb:GetScript("OnClick")(cb)')
check(ev2('NS.db.nearby') == False, "…unticked: the Enemies list off")
check(ev2('NS.db.wizardSeen') != True, "…the guide still to finish (shown again until Done or Skip)")
errs2 = errors(ev2)
check(len(errs2) == 0, "a new install: no Lua errors " + (str(errs2[0])[:300] if errs2 else ""))
print("wizard:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
