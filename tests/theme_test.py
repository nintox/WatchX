# The look: WoW Forever's gold (normal), the old Classic Era UI's silver, or Dark – ticks on the setup guide's first page
# and three buttons in the settings (Look). Every frame takes its colours as it's made, so a change asks for a reload (from
# the guide: it opens again on that page after).
import sys
from harness import load, errors, ui_source

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

POPUP = 'POPUPS = {}; StaticPopup_Show = function(n) POPUPS[#POPUPS + 1] = n; return { } end; RELOADED = 0; ReloadUI = function() RELOADED = RELOADED + 1 end'

# 1) normal: gold
lua, ex, ev = load(extra_stubs=POPUP)
ex('NS.ShowHistory("all"); tick(0.3, 0.1)')
check(str(ev('NS.WindowBorder()')) == "round:forever", "normal: the rounded windows, gold")
t = ev('{ NS.Tone(0.8, 0.64, 0.3) }')
check(t[1] > t[3] + 0.3, "normal: the old gold colours are the gold accent")
check(ev('NS.ThemeName()') == "forever", "normal: Forever")
w = ev('{ NS.C.win[1], NS.C.win[2], NS.C.win[3] }')
check(w[1] == w[2] == w[3] and w[1] < 0.1, "normal: the windows black and grey, no tint (%.3f %.3f %.3f)" % (w[1], w[2], w[3]))
t = ev('{ NS.Tone(0.2, 0.16, 0.1) }')
check(abs(t[1] - t[3]) < 0.001, "normal: an old warm dark is a plain grey")
check(str(ev('NS.Logo()')).endswith("Media\\logo") and str(ev('WatchXChatButton and WatchXChatButton.icon:GetTexture() or "Icons\\chat"')).endswith("Icons\\chat"),
      "normal: the gold logo and chat icon")
# the settings: Look – two buttons, the one in use lit
ex('NS.OpenSettings(); tick(0.2, 0.1)')
check(ev('NS.lookButton ~= nil') and "Gold" in str(ev('NS.lookButton:GetText()')), "the settings: a Look choice, Gold chosen")
ex('NS.lookButton:GetScript("OnClick")(NS.lookButton)')
rows = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, int(ev('#WatchXMenu.buttons')) + 1) if ev('WatchXMenu.buttons[%d]:IsShown()' % i)]
check(len(rows) == 4 and "Silver" in rows[1] and "Dark" in rows[2] and "Slate" in rows[3] and "ReadyCheck" in rows[0], "…a click: the four looks, the one in use ticked")
ex('WatchXMenu:Hide(); PICK(NS.lookButton, "Silver"); tick(0.1)')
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
check(t == "Silver look", "the setup guide's first page: 'Silver look'")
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
check(bd == "round:era", "Era: the rounded windows, silver (" + bd + ")")
r, g, b = ev('NS.Tone(0.8, 0.64, 0.3)')[0:3] if isinstance(ev('NS.Tone(0.8, 0.64, 0.3)'), tuple) else (0, 1, 0)
check(b >= g >= r and b - r < 0.1, "Era: the old gold colours in silver (%s, %s, %s)" % (r, g, b))
check(ev('NS.ThemeName()') == "era", "Era: in use from the start")
check(ev('WatchXWizard and WatchXWizard:IsShown()') and ev('NS.db.wizardAt') is None, "reloaded from the guide: it's open again (on its page)")
ex('NS.OpenSettings(); tick(0.2, 0.1)')
# the newer ones in it too: the portal seller's panel in the silver edge, the spell ranks window's words in grey
ex('NS.Sell.SetSelling(true, true)')
edge = ev('string.format("%.2f %.2f %.2f", NS.Kit.ACCENT[1], NS.Kit.ACCENT[2], NS.Kit.ACCENT[3])')
check(edge == "0.77 0.80 0.84", "Era: the accent every frame takes is silver (" + str(edge) + ")")
ex('methods.SetTextColor = function(self, r, g, b) self.__tc = { r, g, b } end; methods.GetTextColor = function(self) local c = self.__tc or {}; return c[1], c[2], c[3] end')
ex('NS.Ranks.Fill()')
c = ev('{ WatchXRanks.sub:GetTextColor() }')
vals = [c[i] for i in (1, 2, 3)] if c and 1 in c else []
check(len(vals) == 3 and vals[0] <= vals[1] <= vals[2], "Era: the spell ranks window's words not warm %s" % vals)
ex('NS.Sell.SetSelling(false, true)')
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))

# 3) Dark: near black, a thin grey edge on the windows (tinted), light headings, the warm colours a darker grey
lua, ex, ev = load(extra_stubs=POPUP + '; WatchXDB = { theme = "dark", wizardSeen = true }')
check(ev('NS.ThemeName()') == "dark", "Dark: in use from the start")
check(str(ev('NS.WindowBorder()')) == "round:dark", "Dark: the rounded windows (" + str(ev('NS.WindowBorder()')) + ")")
t = ev('{ NS.Tone(0.8, 0.64, 0.3) }')
check(t[3] > t[1] + 0.3, "Dark: the old gold colours are the blue accent (%.2f %.2f %.2f)" % (t[1], t[2], t[3]))
check(ev('NS.STONE[1]') < 0.08, "Dark: the dark slate windows")
w = ev('{ NS.C.win[1], NS.C.win[2], NS.C.win[3] }')
check(w[1] == w[2] == w[3], "Dark: blue on black and grey, like the logo (%.3f %.3f %.3f)" % (w[1], w[2], w[3]))
check(str(ev('NS.Logo()')).endswith("logo_blue"), "Dark: the blue logo (%s)" % ev('NS.Logo()'))
import os
check(all(os.path.exists("../Media/" + f) for f in ("logo.tga", "logo_silver.tga", "logo_blue.tga", "logo_slate.tga",
      "Icons/chat.tga", "Icons/chat_silver.tga", "Icons/chat_blue.tga", "Icons/chat_slate.tga")), "…the logo and the chat icon there for each look")
ex('methods.SetBackdropBorderColor = function(self, r, g, b) self.__bbc = { r, g, b } end; BackdropTemplateMixin = BackdropTemplateMixin or {}')
ex('NS.ShowHistory("all"); tick(0.3, 0.1); NS.OpenSettings(); tick(0.2, 0.1)')
check("Dark" in str(ev('NS.lookButton:GetText()')), "Dark: the Look choice says so")
pg = ev('NS.WizardPages()[1].ticks')
check(str(ev('NS.WizardPages()[1].ticks[2][1]')) == "Dark look" and ev('NS.WizardPages()[1].ticks[2][3]()'), "the guide's first page: 'Dark look' – ticked")
ex('NS.WizardPages()[1].ticks[2][4](false)')
check(ev('NS.db.theme') is None, "…untick it: back to Forever's gold")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
# 4) beside ClassicUI Forever (the game in its classic look): silver by itself – none stored; a look chosen stays
CUI = POPUP + '; ForeverClassicUIDB = { forever = true }; C_AddOns.IsAddOnLoaded = function(n) return n ~= "BlizzMove" and n ~= "MoveAny" and n ~= "BlizzMoveAll" end'
lua, ex, ev = load(extra_stubs=CUI + '; WatchXDB = { wizardSeen = true }')
check(ev('NS.ThemeName()') == "era" and ev('NS.db.theme') is None, "classic game: the silver look by itself, nothing stored")
check(str(ev('NS.WindowBorder()')) == "round:era", "…its windows silver from the start")
ex('NS.OpenSettings(); tick(0.2, 0.1)')
check("Silver" in str(ev('NS.lookButton:GetText()')), "…the Look choice says Silver")
ex('PICK(NS.lookButton, "Gold"); tick(0.1)')
check(ev('NS.db.theme') == "forever" and ev('POPUPS[#POPUPS]') == "WATCHX_RELOADLOOK", "…Gold chosen: kept (stored), a reload asked for")
ex('POPUPS = {}; PICK(NS.lookButton, "Silver"); tick(0.1)')
check(ev('NS.db.theme') is None and ev('POPUPS[1]') == "WATCHX_RELOADLOOK", "…Silver again: back to by itself")
ex('NS.SetTheme("dark"); POPUPS = {}; NS.WizardPages()[1].ticks[2][4](false)')
check(ev('NS.db.theme') is None and ev('NS.ThemeName()') == "era", "…Dark unticked in the guide: back to silver (by itself), not gold")
ex('POPUPS = {}; NS.SetTheme(nil)')
check(ev('#POPUPS') == 0, "…the same look again: no reload asked")
lua, ex, ev = load(extra_stubs=CUI + '; WatchXDB = { theme = "forever", wizardSeen = true }')
check(ev('NS.ThemeName()') == "forever" and str(ev('NS.WindowBorder()')) == "round:forever", "…Gold chosen before: gold stays")
lua, ex, ev = load(extra_stubs=POPUP + '; ForeverClassicUIDB = {}; C_AddOns.IsAddOnLoaded = function(n) return n ~= "ClassicUIForever" end; WatchXDB = { wizardSeen = true }')
check(ev('NS.ThemeName()') == "forever", "its settings there but it's off on this character: Forever's gold")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
# 4) Slate: the same blue on a blue-grey slate (its grey text too), the game itself left as it is
lua, ex, ev = load(extra_stubs=POPUP + '; WatchXDB = { theme = "slate", wizardSeen = true }')
check(ev('NS.ThemeName()') == "slate", "Slate: in use from the start")
w = ev('{ NS.C.win[1], NS.C.win[2], NS.C.win[3] }')
check(w[3] > w[1] + 0.03, "Slate: the windows a blue-grey slate (%.3f %.3f %.3f)" % (w[1], w[2], w[3]))
check(ev('NS.STONE[3]') == w[3] and ev('NS.C.muted[3] > NS.C.muted[1]'), "Slate: the slate everywhere (its grey text too)")
check(ev('NS.C.accent[3] > NS.C.accent[1]') and str(ev('NS.Logo()')).endswith("logo_slate"), "Slate: the blue accent and its own logo")
ex('NS.OpenSettings(); tick(0.2, 0.1)')
check("Slate" in str(ev('NS.lookButton:GetText()')), "Slate: the Look choice says so")
check(not ev('NS.DarkGame and NS.DarkGame.On and NS.DarkGame.On()'), "Slate: the game itself not darkened (that's Dark's)")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))

ui = ui_source()
check('"The silver look beside a classic game"' in ui and "silver by itself when another addon gives the game the classic look" in " ".join(open("../README.md", encoding="utf-8").read().split()),
      "the silver look by itself: in What's new and the README")
print("theme:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
