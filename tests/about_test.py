# "Made by Rikerud" only in About – not in the login line, the settings window's title, the guide; About has the
# "buy me a coffee" link to copy.
import sys
from harness import load, errors

lua, ex, ev = load(extra_stubs='EDIT = {}; local o = CreateFrame; CreateFrame = function(t, ...) local f = o(t, ...) if t == "EditBox" then EDIT[#EDIT + 1] = f end return f end')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

said = " ".join(str(v) for v in ev('CHATLINES').values())
check("loaded" in said and "Made by" not in said, "the login line: no 'Made by'")
ex('NS.OpenSettings()')
check(ev('(function() for _, e in ipairs(EDIT) do if e:GetText() == "https://buymeacoffee.com/rikerud" then return true end end return false end)()'),
      "About: the coffee link, to copy")
check("made by" not in str(ev('NS.WizardPages()[1].text')).lower(), "the setup guide: no 'made by'")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("about:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
