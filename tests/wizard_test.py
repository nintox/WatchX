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
check("The Enemies list" in titles and "Warning cards" in titles and "KOS, bounties and the Killboard" in titles and "Combat helpers" in titles
      and "Rare scan and phone alerts" in titles and titles[-1] == "All set", "a page for each part, All set at the end")
check("Teleports and portals" in titles, "a mage: the teleports page too")
# back to the Enemies page: its ticks work at once
ex('for i = 1, 20 do WatchXWizard.back:GetScript("OnClick")(WatchXWizard.back) end; WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next)')
check(ev('WatchXWizard.title:GetText()') == "The Enemies list" and ev('WatchXWizard.img:IsShown()'), "the Enemies page, with its picture")
check(ev('WatchXWizard.ticks[1]:IsShown() and WatchXWizard.ticks[1].label:GetText()') == "Show the Enemies list" and ev('WatchXWizard.ticks[1].cb:GetChecked()'), "its first tick: the list, ticked")
check("Click the title" in str(ev('WatchXWizard.how:GetText()')), "how to: click the title for the Enemies window")
ex('local cb = WatchXWizard.ticks[1].cb; cb:SetChecked(false); cb:GetScript("OnClick")(cb)')
check(ev('NS.db.nearby') == False, "untick it: the list off at once")
ex('local cb = WatchXWizard.ticks[1].cb; cb:SetChecked(true); cb:GetScript("OnClick")(cb)')
# the rare scan page: tick it on
ex('for i = 1, 8 do if WatchXWizard.title:GetText() ~= "Rare scan and phone alerts" then WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next) end end')
ex('local cb = WatchXWizard.ticks[1].cb; cb:SetChecked(true); cb:GetScript("OnClick")(cb)')
check(ev('NS.db.scanOn') == True, "the rare scan: ticked on in the guide")
# Done: closed, not shown again by itself
ex('for i = 1, 5 do WatchXWizard.next:GetScript("OnClick")(WatchXWizard.next) end')
check(not ev('WatchXWizard:IsShown()') and ev('NS.db.wizardSeen') == True, "Done: closed, and seen")
ex('SlashCmdList["WATCHX"]("setup")')
check(ev('WatchXWizard:IsShown()') and ev('WatchXWizard.title:GetText()') == "Welcome to WatchX", "/wx setup: again, from the start")
ex('WatchXWizard.skip:GetScript("OnClick")(WatchXWizard.skip)')
check(not ev('WatchXWizard:IsShown()'), "Skip setup: closed")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("wizard:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
