# The look: WoW Forever's gold (normal) or the old Classic Era UI's silver – a tick on the setup guide's first page and
# two buttons in the settings (Look). Every frame takes its colours as it's made, so a change asks for a reload (from
# the guide: it opens again on that page after).
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

POPUP = 'POPUPS = {}; StaticPopup_Show = function(n) POPUPS[#POPUPS + 1] = n; return { } end; RELOADED = 0; ReloadUI = function() RELOADED = RELOADED + 1 end'

# 1) normal: gold
lua, ex, ev = load(extra_stubs=POPUP)
ex('NS.ShowHistory("all"); tick(0.3, 0.1)')
check("Gold-Border" in str(ev('NS.WindowBorder()')), "normal: the windows in the gold border")
check(ev('(select(2, NS.Tone(0.8, 0.64, 0.3)))') == 0.64, "normal: the gold look's colours as they are")
check(ev('NS.ThemeName()') == "forever", "normal: Forever")
# the settings: Look – two buttons, the one in use lit
ex('NS.OpenSettings(); tick(0.2, 0.1)')
btns = ev('NS.lookButtons')
check(btns is not None and ev('#NS.lookButtons') == 2, "the settings: a Look row, two buttons")
check("Classic Era" in str(ev('NS.lookButtons[2]:GetText()')), "…'Classic Era – silver'")
ex('NS.lookButtons[2]:GetScript("OnClick")(NS.lookButtons[2]); tick(0.1)')
check(ev('NS.db.theme') == "era" and ev('POPUPS[#POPUPS]') == "WATCHX_RELOADLOOK", "click it: chosen, and a reload asked for")
check(ev('NS.ThemeName()') == "era", "…the look in use after the reload")
ex('StaticPopupDialogs["WATCHX_RELOADLOOK"].OnAccept({}, nil)')
check(ev('RELOADED') == 1, "Reload: reloads")
# back to gold: stored as nothing (the default)
ex('NS.SetTheme("forever")')
check(ev('NS.db.theme') is None, "back to Forever: nothing stored")
# the guide's first page: the tick, and back on that page after the reload
pages = ev('NS.WizardPages()')
t = ev('NS.WizardPages()[1].ticks and NS.WizardPages()[1].ticks[1][1]')
check(t == "Classic Era look", "the setup guide's first page: 'Classic Era look'")
ex('NS.ShowWizard(1); NS.WizardPages()[1].ticks[1][4](true)')
check(ev('NS.db.theme') == "era", "ticked in the guide: chosen")
ex('StaticPopupDialogs["WATCHX_RELOADLOOK"].OnAccept({}, 1)')
check(ev('NS.db.wizardAt') == 1, "…reload from the guide: it'll open again on that page")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))

# 2) Classic Era: silver, cool black, the old dialog border, gold headings
lua, ex, ev = load(extra_stubs=POPUP + '; WatchXDB = { theme = "era", wizardSeen = true, wizardAt = 3 }')
ex('NS.ShowHistory("all"); tick(0.3, 0.1)')
bd = str(ev('NS.WindowBorder()'))
check("UI-DialogBox-Border" in bd and "Gold" not in bd, "Era: the windows in the old silver dialog border (" + bd + ")")
r, g, b = ev('NS.Tone(0.8, 0.64, 0.3)')[0:3] if isinstance(ev('NS.Tone(0.8, 0.64, 0.3)'), tuple) else (0, 1, 0)
check(abs(r - g) < 1e-9 and b >= g, "Era: the gold look's colours in silver grey (%s, %s, %s)" % (r, g, b))
check(ev('NS.ThemeName()') == "era", "Era: in use from the start")
check(ev('WatchXWizard and WatchXWizard:IsShown()') and ev('NS.db.wizardAt') is None, "reloaded from the guide: it's open again (on its page)")
ex('NS.OpenSettings(); tick(0.2, 0.1)')
# the newer ones in it too: the portal seller's panel in the silver edge, the spell ranks window's words in grey
ex('NS.Sell.SetSelling(true, true)')
edge = ev('string.format("%.2f %.2f %.2f", NS.Kit.EDGE[1], NS.Kit.EDGE[2], NS.Kit.EDGE[3])')
check(edge == "0.78 0.78 0.82", "Era: the edge colour every frame takes is silver (" + str(edge) + ")")
ex('methods.SetTextColor = function(self, r, g, b) self.__tc = { r, g, b } end; methods.GetTextColor = function(self) local c = self.__tc or {}; return c[1], c[2], c[3] end')
ex('NS.Ranks.Fill()')
c = ev('{ WatchXRanks.sub:GetTextColor() }')
vals = [c[i] for i in (1, 2, 3)] if c and 1 in c else []
check(len(vals) == 3 and abs(vals[0] - vals[1]) < 1e-9, "Era: the spell ranks window's words grey, not warm %s" % vals)
ex('NS.Sell.SetSelling(false, true)')
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("theme:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
