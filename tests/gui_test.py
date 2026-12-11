# The settings' look: long hints wrap (two lines, the row taller – never past the page's edge or cut to "…" on one
# line), notes push what's under them down, a choice beside a part stays inside its box, buttons to a page say ».
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# 1) a setting's row: its hint wraps onto two lines when long, the row taller by one line
ex('''P = CreateFrame("Frame", nil, UIParent); methods.SetWordWrap = function(self, v) self.__wrap = v end
local gsh = methods.GetStringHeight
methods.GetStringHeight = function(self) return #(tostring(self.__text or "")) > 80 and 24 or 12 end
CB1, N1, H1 = NS.SwitchRow(P, 10, -10, "Short", "a short hint")
CB2, N2, H2 = NS.SwitchRow(P, 10, -60, "Long", string.rep("a long hint ", 12))
methods.GetStringHeight = gsh''')
check(ev('H1') == 38 and ev('H2') == 50, "a short hint: one line (38) – a long one: two lines, the row taller (%s, %s)" % (ev('H1'), ev('H2')))
check(ev('N2.hint:GetWidth()') == 480, "…a page that gives no width: 480, not past its edge (%s)" % ev('N2.hint:GetWidth()'))
check(ev('N2.hint.__wrap ~= false'), "…it wraps (not one line cut short)")

# 2) the first page: a part's button to its page says so (»), and a choice beside a part ends where they do
ex('NS.OpenSettings(); tick(0.3, 0.1)')
texts = ev('''(function() local t = {} for _, f in ipairs(FRAMES) do if f.GetText and f.__shown ~= false then local s = f:GetText(); if s == "Settings" or s == "Settings »" then t[#t + 1] = s end end end return table.concat(t, ",") end)()''')
check("Settings »" in str(texts) and "Settings," not in (str(texts) + ","), "a part's button to its page: 'Settings »' (%s…)" % str(texts)[:40])
pt = ev('''(function() for _, f in ipairs(FRAMES) do if f.Paint and f.GetText and tostring(f:GetText()):find("An icon") or (f.Paint and f.GetText and tostring(f:GetText()):find("The words")) then local p = f.__points[1]; return p and (p[1] .. " " .. p[3]) end end return "none" end)()''')
check(pt == "TOPRIGHT TOPLEFT", "Low health's choice beside it: by its right edge, inside the box (%s)" % pt)

errs = errors(ev)
check(not errs, "no Lua errors " + str(errs))
print("gui:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
