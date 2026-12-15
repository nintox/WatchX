# Help text on the settings pages, the setup guide and How it works: each dot line wraps in under its own words, not
# back under the dot, and texts are measured in WatchX's own font (Inter), the one they show in. Measured in the
# game's narrower font, a long text wrapped onto more lines than were made room for and ran out of its card.
import sys
import layout_check as LC
from harness import load, errors

# the game's font objects, for WatchX to swap for its own
FONTS = "\n".join('%s = CreateFont("%s")' % (n, n) for n in ("GameFontHighlight", "GameFontHighlightSmall", "GameFontDisableSmall", "GameFontNormal"))
lua, ex, ev = load(LC.STUBS + LC.PLACE + FONTS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function FIND(root, start)
  local function walk(f, n)
    if n > 30 then return end
    for _, r in ipairs(f.__regs or {}) do
      if r.__kind == "FontString" and tostring(r.__text or ""):find(start, 1, true) then return r end
    end
    for _, k in ipairs(f.__kids or {}) do local x = walk(k, n + 1) if x then return x end end
  end
  return walk(root, 0)
end
function XY(fs) local p = fs.__points[1] return p and p[4], p and p[5] end
function DOTAT(root, y)
  local function walk(f, n)
    if n > 30 then return end
    for _, r in ipairs(f.__regs or {}) do
      if r.__kind == "FontString" and r.__text == "•" and r.__shown ~= false and r.__points[1] and r.__points[1][5] == y then return r end
    end
    for _, k in ipairs(f.__kids or {}) do local x = walk(k, n + 1) if x then return x end end
  end
  return walk(root, 0)
end
''')

# measured as it shows: in our font, not the game's it was made with
ex('MYT = UIParent:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); MYT:SetWidth(200); MYT:SetText("Some words")')
check(ev('NS.TextH ~= nil and type(NS.TextH(MYT)) == "number"'), "NS.TextH gives a text's height")
check(ev('MYT:GetFontObject() == NS.FontObj("GameFontHighlight")'), "  measured in WatchX's own font (Inter), the one it shows in")

# the Enemies list's How it works: the dot on its own, the words beside it, every line of them in under the words
ex('NS.OpenSettings(); NS.OpenWindow("enemies")')
fs = 'FIND(WatchXNearbyOptions, "Every enemy player seen")'
check(ev('%s ~= nil' % fs), "Enemies page: How it works has its lines")
check(ev('%s and not %s.__text:find("•")' % (fs, fs)), "  the dot isn't in the line's text")
check(ev('(function() local fs = %s local x, y = XY(fs) local d = DOTAT(WatchXNearbyOptions, y) return d ~= nil and XY(d) + 14 == x end)()' % fs),
      "  a dot of its own, the words 14 in from it (a wrapped line starts under the words)")
check(ev('%s.__wset == true' % fs), "  the words wrap at their own width")
cmd = 'FIND(WatchXNearbyOptions, "/wx enemies on")'
check(ev('(function() local fs = %s local x = XY(fs) local d = XY(FIND(WatchXNearbyOptions, "Every enemy player seen")) return x == d - 14 end)()' % cmd),
      "  a line without a dot starts at the card's edge")
check(ev('(function() local a = select(2, XY(FIND(WatchXNearbyOptions, "Every enemy player seen"))) '
         'local b = select(2, XY(FIND(WatchXNearbyOptions, "A bright row"))) return b < a end)()'), "  each line under the one before")

# the Leveling page's help, the setup guide's How to and the How it works window: the same
ex('NS.OpenWindow("level")')
check(ev('(function() local fs = FIND(WatchXLevelOptions, "Camp Tent") if not fs then return false end local x, y = XY(fs) local d = DOTAT(WatchXLevelOptions, y) return d ~= nil and XY(d) + 14 == x end)()'),
      "XP boosts page: its dot lines the same")
ex('NS.ShowWizard(2)')
check(ev('WatchXWizard.howLines ~= nil and WatchXWizard.howLines.dots[1]:IsShown() and not WatchXWizard.howLines.fs[1]:GetText():find("•")'),
      "setup guide: How to, a dot of its own on each line")
ex('NS.ShowHelp()')
check(ev('(function() local fs = FIND(WatchXHelp, "Stand AFK at the spawn") return fs ~= nil end)()'), "How it works window: its lines laid out")

# a page shown again, a page's lines set again: the same texts, no more made
ex('NS.ShowWizard(3); NS.ShowWizard(2)')
n1 = ev('#WatchXWizard.howLines.fs')
ex('NS.ShowWizard(3); NS.ShowWizard(2)')
check(ev('#WatchXWizard.howLines.fs') == n1, "setup guide: its lines reused page to page (%s texts)" % n1)

errs = errors(ev)
check(not errs, "no errors " + str(errs[:2]))
print("FAILS:", len(fails))
sys.exit(1 if fails else 0)
