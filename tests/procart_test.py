# /wx procart: a window of the game's proc art names, a page at a time, each drawn from the client; in chat the
# ones the game says it has.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('KNOWN = { ["Textures\\\\SpellActivationOverlays\\\\Hot_Streak"] = 449489 }; GetFileIDFromPath = function(p) return KNOWN[p] end')
ex('CHATLINES = {}; SlashCmdList.WATCHX("procart")')
check(ev('WatchXProcArt ~= nil and WatchXProcArt:IsShown()'), "/wx procart: the window")
check(ev('WatchXProcArt.cells[1].tex:GetTexture()') == "Textures\\SpellActivationOverlays\\Arcane_Missiles", "each box: the picture from the game's proc art")
check(any("1 of" in str(v) and "Hot_Streak" in str(v) for v in ev('CHATLINES').values()), "chat: the ones the game says it has (Hot_Streak)")
ex('fire("SPELL_ACTIVATION_OVERLAY_SHOW", 12536, 449486); CHATLINES = {}; NS.ProcArt.Test()')
check(ev('NS.db.procArtSeen[12536]') == 449486 and any("449486" in str(v) for v in ev('CHATLINES').values()),
      "a proc the game shows you: its picture's number kept and listed")
ex('NS.ProcArt.Page(2)')
check("Page 2 of" in str(ev('WatchXProcArt.pageText:GetText()')), "Next: page 2")
ex('NS.ProcArt.Page(4)')
shown = sum(1 for i in range(1, 25) if ev('WatchXProcArt.cells[%d]:IsShown()' % i))
check(shown == len(list(ev('NS.ProcArt.NAMES').values())) - 72, "the last page: only the names left (%d)" % shown)
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("procart:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
