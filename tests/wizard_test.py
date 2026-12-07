# The setup guide: on the first start a page for each part of WatchX – a picture, what it does, how to use it, ticks
# that switch it on or off at once; Skip keeps what's set (a new install: the Enemies list on, the rare scan off).
import sys
from harness import load, errors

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
for i in range(14):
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
check("Click the title" in str(ev('WatchXWizard.how:GetText()')), "how to: click the title for the Enemies window")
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
check(max(counts) <= 10, "at most ten ticks on a page (%s)" % counts)
ex('NS.ShowWizard(); for i = 1, 14 do if WatchXWizard.title:GetText() ~= "Your class" then WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next) end end')
shown = [str(ev('WatchXWizard.ticks[%d].label:GetText()' % i)) for i in range(1, int(ev('#WatchXWizard.ticks')) + 1) if ev('WatchXWizard.ticks[%d]:IsShown()' % i)]
check(shown == ["Class procs", "The game's proc art", "Buffs & procs", "Cooldown ready", "Trinket ready", "Red on your action buttons", "Restock"], "Your class, a mage: procs, their look, Buffs & procs, cooldowns, trinket ready, red buttons, restock – no combo points (%s)" % shown)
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
ex('function switches() local out = {} for _, c in ipairs(FRAMES) do if c.get and c.edges and c.label and c.label.GetText and (c.label:GetText() == "ON" or c.label:GetText() == "OFF") then out[#out + 1] = c end end local first, mine = out[1] and out[1].__parent, {} for _, c in ipairs(out) do if c.__parent == first then mine[#mine + 1] = c end end return mine end')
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
miss = str(ev('missing()'))
check(miss == "", "every part on the settings' first page has its switch in the setup guide" + (" – missing: " + miss if miss else ""))

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("wizard:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
