# Proc art the game locks away. Its count down hangs masks on the game's timer bar, and when the game locks that bar
# it locks what hangs on it too. Touched, a locked picture is an error ("Attempt to access forbidden object", seen
# in game at login, ProcArt.lua:273). Now the locked pieces are left, new ones are made, and the pictures go whole
# with no count down for the rest of the session.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

lua, ex, ev = load()
ex(r'''
F = CreateFrame("Frame", nil, UIParent)
for _, k in ipairs({ "shadow", "icon", "glow", "glow2" }) do F[k] = F:CreateTexture() end
F.edge = CreateFrame("Frame", nil, F)
for _, k in ipairs({ "count", "name", "press", "order" }) do F[k] = F:CreateFontString() end
BOX = CreateFrame("Frame", nil, UIParent)
function WEAR() return pcall(NS.ProcArt.Wear, F, BOX, "Clearcasting", { art = "GenericArc_05", top = false }, 40, true, 1, GetTime(), 15) end
function LOCK(o)
  o.IsForbidden = function() return true end
  for _, m in ipairs({ "SetTexture", "ClearAllPoints", "SetSize", "SetPoint", "Show", "Hide", "SetTexCoord", "SetShown",
      "AddMaskTexture", "RemoveMaskTexture", "SetParent", "SetAllPoints", "SetAlpha", "SetVertexColor", "IsShown" }) do
    o[m] = function() error("Attempt to access forbidden object from code tainted by an AddOn") end
  end
end
''')
check(ev('(WEAR())') is True, "proc art on a frame")
ex('OLD = F.wxArt.a; LOCK(OLD)')
ok, err = ev('(function() local ok, e = WEAR() return ok, tostring(e) end)()')
check(ok is True, "a picture the game locked: no error (%s)" % ("" if ok else err))
check(ev('F.wxArt ~= nil and F.wxArt.a ~= OLD'), "  new pictures made in its place")
check(ev('NS.ProcArt.noDrain == true'), "  and no count down for the rest of the session")
check(ev('(WEAR())') is True, "  drawn again with no error")

# the game's timer bar locked before anything hangs on it: nothing hung on it
lua, ex, ev = load()
ex(r'''
NS.ProcArt.noDrain = nil
FILL = CreateFrame("Frame"); FILL.IsForbidden = function() return true end
C = { L = CreateFrame("Frame"), R = CreateFrame("Frame") }
P = { a = UIParent:CreateTexture(), b = UIParent:CreateTexture() }
NS.ProcArt.Drain(C, P, FILL, true)
''')
check(ev('NS.ProcArt.noDrain == true') and not ev('C.masked'), "the timer bar locked: no masks hung on it")

errs = errors(ev)
check(not errs, "no errors " + str(errs[:2]))
print("FAILS:", len(fails))
sys.exit(1 if fails else 0)
