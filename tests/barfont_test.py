# One font for the words on all WatchX's bars (health & power, cast bar, swing, shield): the game's own bar numbers
# (Arial Narrow, as on its player frame) unless you pick WoW text, Morpheus or Skurri – Font under Look on each bar's
# page, /wx font. The size still follows the bar; health & power outlined; a font this client lacks: the game's own.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
-- as the game does it: a font set on the words stays over their font object (SetFontObject doesn't undo it)
FONTOBJ = { GameFontHighlight = 12, GameFontHighlightSmall = 10 }
for k, v in pairs(FONTOBJ) do local o = NewFrame("Font"); o.GetFont = function() return "Fonts\\FRIZQT__.TTF", v, "" end; _G[k] = o end
function methods:SetFontObject(o) self.__obj = { "Fonts\\FRIZQT__.TTF", FONTOBJ[o] or 12, "" } end
MISSING = {}
function methods:SetFont(f, s, fl) if MISSING[f] then return false end self.__own = { f, s, fl } return true end
function methods:GetFont() local t = self.__own or self.__obj or { "Fonts\\FRIZQT__.TTF", 12, "" } return t[1], t[2], t[3] end
function fnt(x) local a, b, c = x:GetFont() return tostring(a) .. "|" .. tostring(b) .. "|" .. tostring(c) end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
''')
ex('WatchXDB.resBar = true; WatchXDB.castBar = true; NS.db.resBar = true; NS.db.castBar = true; NS.db.resHeight = 22')
ex('if NS.Res.Demo then NS.Res.Demo() end; tick(0.5, 0.1); NS.Res.Look()')
check(ev('NS.BarFontKey()') == "game", "the normal: the game's bar font")
ex('t = NewFrame("FontString"); NS.BarFont(t, "GameFontHighlight", true)')
check(ev('fnt(t)') == "Fonts\\ARIALN.TTF|14|OUTLINE",
      "a bar's words: Arial Narrow, two points up (it runs small), outlined")
# again and again (each restyle, each new font): the same size – it grew 2 points each time (Dec 2026)
ex('for i = 1, 5 do NS.BarFont(t, "GameFontHighlight", true) end')
check(ev('fnt(t)') == "Fonts\\ARIALN.TTF|14|OUTLINE", "…again and again: the same size (it grew each time) – " + str(ev('fnt(t)')))
ex('for _, k in ipairs({ "friz", "morpheus", "skurri", "game" }) do NS.SetBarFont(k); NS.BarFont(t, "GameFontHighlight", true) end')
check(ev('fnt(t)') == "Fonts\\ARIALN.TTF|14|OUTLINE", "…round all four fonts and back: the same size")
ex('NS.BarFont(t, "GameFontHighlightSmall", true)')
check(ev('fnt(t)') == "Fonts\\ARIALN.TTF|12|OUTLINE", "…a lower bar (the small font): smaller, not the last size kept")
ex(r'TextStatusBarText = NewFrame("Font"); function TextStatusBarText:GetFont() return "Interface\\AddOns\\Mine\\font.ttf", 10, "OUTLINE" end')
ex('NS.BarFont(t, "GameFontHighlightSmall")')
check(ev('fnt(t)') == "Interface\\AddOns\\Mine\\font.ttf|12|",
      "…another addon's font on the game's bars: that one (not outlined where it wasn't)")
ex('TextStatusBarText = nil')
# /wx font: the next one, everywhere
ex('CHATLINES = {}; SlashCmdList.WATCHX("font")')
check(ev('NS.db.barFont') == "friz" and ev('said("Bar font:")'), "/wx font: the next (WoW text), and the line names them")
ex('NS.BarFont(t, "GameFontHighlight", true)')
check(ev('fnt(t)') == "Fonts\\FRIZQT__.TTF|12|OUTLINE", "…WoW text: as it was before")
ex('SlashCmdList.WATCHX("font skurri")')
check(ev('NS.db.barFont') == "skurri", "/wx font skurri: that one")
ex('MISSING["Fonts\\\\SKURRI.TTF"] = true; NS.BarFont(t, "GameFontHighlight", true)')
check(ev('fnt(t)').startswith("Fonts\\FRIZQT__.TTF|12"), "a font this client lacks: the game's own")
# every bar takes it: each one's look again
ex('CALLED = {}; for _, k in ipairs({ "CastLook", "SwingLook", "ShieldLook" }) do local o = NS[k]; NS[k] = function(...) CALLED[k] = true; if o then return o(...) end end end')
ex('local o = NS.Res.Look; NS.Res.Look = function(...) CALLED.res = true; return o(...) end')
ex('NS.SetBarFont("morpheus")')
check(ev('CALLED.res and CALLED.CastLook and CALLED.SwingLook and CALLED.ShieldLook') == True, "a new font: every bar again (health & power, cast, swing, shield)")
ex('NS.SetBarFont("nonsense")')
check(ev('NS.db.barFont') == "morpheus", "…an unknown one: left as it is")
# the row on each bar's page
ex('page = NewFrame("Frame"); refreshFont = NS.BarFontRow(page, 20, 220, -100)')
ex(r'''
function rowButton() for _, f in ipairs(FRAMES) do if f.__parent == page and f.__kind == "Button" then return f end end end
''')
ex('local b = rowButton(); b:GetScript("OnClick")(b)')
check(ev('NS.db.barFont') == "skurri", "the Font row: a click, the next")
ex('NS.db.barFont = nil')
check(ev('NS.BarFontKey()') == "game", "…unset: the game's")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("bar font: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
