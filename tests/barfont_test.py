# One font for the words on all WatchX's bars (health & power, cast bar, swing, shield): the game's own bar numbers
# (Arial Narrow, as on its player frame) unless you pick another – the game's (those this client has), WatchX's own
# (bundled) or your other addons' (LibSharedMedia) – from a list where each is written in itself (Font, under Look on
# each bar's page), or /wx font. The size still follows the bar; health & power outlined; a font this client lacks:
# the game's own.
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
MISSING = { ["Fonts\\NIM_____.ttf"] = true }   -- (this client lacks Nimrod: not offered)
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
check(ev('NS.db.barFont') == "friz" and ev('said("The bar font is")'), "/wx font: the next (WoW text), and the line names them")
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
# more to pick from: the game's (the ones this client has), WatchX's own, your other addons'
keys = [str(e.key) for e in ev('NS.BarFontChoices()').values()]
print("    " + ", ".join(keys))
check("nimrod" not in keys and "round" in keys and "kdamage" in keys, "the game's: the ones this client has (no Nimrod here)")
check(all(k in keys for k in ["ptnarrow", "firacond", "barlow", "saira", "rajdhani", "titillium", "russo", "bebas", "cinzel"]),
      "WatchX's own: PT Sans Narrow, Fira Sans Condensed, Barlow, Saira, Rajdhani, Titillium, Russo One, Bebas Neue, Cinzel")
check(len(keys) >= 19, "%d fonts to pick from (there were 4)" % len(keys))
check(not ev('NS.SetBarFont("nimrod")') and ev('NS.db.barFont') == "morpheus", "one this client lacks: not taken")
import os
files = [str(e.file) for e in ev('NS.BAR_FONT_LIST').values() if str(e.group) == "watchx"]
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Media", "Fonts")
missing = [f for f in files if not os.path.exists(os.path.join(here, f.split("\\")[-1]))]
lic = [f for f in os.listdir(here) if f.endswith("-OFL.txt")]
check(not missing and len(lic) == len(files), "each of WatchX's fonts is in Media/Fonts, with its licence (%s)" % (missing or len(lic)))
# the Font row: a list, each one written in itself, in groups
ex('local b = rowButton(); b:GetScript("OnClick")(b)')
check(ev('WatchXFontMenu ~= nil and WatchXFontMenu:IsShown()'), "the Font row: a click, the list")
ex(r'''
function menuRows() local t = {} for _, r in ipairs(WatchXFontMenu.rows) do if r.__shown then t[#t + 1] = r end end return t end
function menuRow(k) for _, r in ipairs(menuRows()) do if r.key == k then return r end end end
function menuHeads() local t = {} for _, h in ipairs(WatchXFontMenu.heads) do if h.__shown then t[#t + 1] = h:GetText() end end return table.concat(t, ",") end
''')
check(ev('#menuRows()') == len(keys), "…every font in it (%s)" % ev('#menuRows()'))
check(ev('menuHeads()') == "THE GAME'S,WATCHX'S", "…in groups: " + str(ev('menuHeads()')))
check(ev('fnt(menuRow("bebas").words)').startswith("Interface\\AddOns\\WatchX\\Media\\Fonts\\BebasNeue-Regular.ttf"),
      "…each written in itself (Bebas Neue in Bebas Neue)")
check("> Morpheus" in str(ev('menuRow("morpheus").words:GetText()')), "…the one you have marked")
check(ev('WatchXFontMenu:GetWidth()') > 176 * 1.5, "…in columns (%s wide)" % ev('WatchXFontMenu:GetWidth()'))
ex('local r = menuRow("bebas"); r:GetScript("OnClick")(r)')
check(ev('NS.db.barFont') == "bebas" and ev('WatchXFontMenu:IsShown()'), "a click on one: taken (the list stays open to try more)")
ex('NS.BarFont(t, "GameFontHighlight", true)')
check(ev('fnt(t)') == "Interface\\AddOns\\WatchX\\Media\\Fonts\\BebasNeue-Regular.ttf|15|OUTLINE", "…the bars in it, a little bigger (it runs small)")
check("Bebas Neue" in str(ev('rowButton().__text or ""')) or "Bebas Neue" in str(ev('(rowButton():GetFontString() and rowButton():GetFontString():GetText()) or ""')),
      "…and the Font button says so")
# your other addons' fonts (LibSharedMedia: ForeverAuras, Prat …) – not one the list has already
ex(r'''
local L = LibStub:NewLibrary("LibSharedMedia-3.0", 999999)
SHARED = { ["Arial Narrow"] = "Fonts\\ARIALN.TTF", ["Inter Medium"] = "Interface\\AddOns\\ForeverAuras\\Media\\Fonts\\Inter-Medium.ttf" }
function L:List(kind) local t = {} for k in pairs(SHARED) do t[#t + 1] = k end table.sort(t) return t end
function L:Fetch(kind, n) return SHARED[n] end
WatchXFontMenu:Hide(); local b = rowButton(); b:GetScript("OnClick")(b)
''')
check(ev('menuRow("lsm:Inter Medium") ~= nil') and ev('menuRow("lsm:Arial Narrow") == nil') and "YOUR OTHER ADDONS'" in str(ev('menuHeads()')),
      "your other addons' fonts: in the list (Inter Medium – Arial Narrow is the game's, there already)")
ex('local r = menuRow("lsm:Inter Medium"); r:GetScript("OnClick")(r); NS.BarFont(t, "GameFontHighlight", true)')
check(ev('fnt(t)') == "Interface\\AddOns\\ForeverAuras\\Media\\Fonts\\Inter-Medium.ttf|13|OUTLINE", "…picked: the bars in it")
ex('SHARED = {}')
check(ev('NS.BarFontKey()') == "game", "…that addon off another time: the game's bar font")
ex('NS.db.barFont = "lsm:Inter Medium"; SHARED["Inter Medium"] = "Interface\\AddOns\\ForeverAuras\\Media\\Fonts\\Inter-Medium.ttf"')
check(ev('NS.BarFontKey()') == "lsm:Inter Medium", "…on again: yours again (it was kept)")
ex('CHATLINES = {}; SlashCmdList.WATCHX("font titil")')
check(ev('NS.db.barFont') == "titillium" and ev('said("Titillium")'), "/wx font titil: the one by that name")
ex('NS.db.barFont = nil')
check(ev('NS.BarFontKey()') == "game", "…unset: the game's")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("bar font: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
