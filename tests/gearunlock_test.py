# Unlock bars with some of the gear bars off: the others still each with a box to drag. (One never built – Trinkets
# you wear off from the start – ended the list there: All your trinkets and Gear sets couldn't be moved.) And a
# trinket's key with Trinkets you wear off: its button on the gear bar still pushes in.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

def boxes():
    return {n: bool(ev('_G["%s"] and _G["%s"]:IsShown() and _G["%s"].box:IsShown()' % (n, n, n)))
            for n in ["WatchXGearBar", "WatchXGearTrinkets", "WatchXGearAll", "WatchXGearSetBar"]}

# 1) Trinkets you wear off from the start: the gear bar, All your trinkets, Gear sets – each a box to drag
ex('NS.db.gearOn = true; NS.db.gearActive = false; NS.Gear.Layout(); NS.StartMove(); tick(0.3, 0.1)')
b = boxes()
check(not b["WatchXGearTrinkets"], "Trinkets you wear off: not there")
check(b["WatchXGearBar"] and b["WatchXGearAll"] and b["WatchXGearSetBar"], "…the gear bar, All your trinkets and Gear sets: each a box to drag " + str(b))
check(ev('WatchXGearAllLabel and WatchXGearAllLabel:IsShown()') and ev('WatchXGearSetBarLabel and WatchXGearSetBarLabel:IsShown()'), "…each with its name")
ex('WatchXGearAll.box:GetScript("OnDragStart")(WatchXGearAll.box)')
check(ev('WatchXGearAll.dragging') == True, "…All your trinkets: it moves")
ex('WatchXGearAll.box:GetScript("OnDragStop")(WatchXGearAll.box)')
ex('NS.StopMove(); tick(0.3, 0.1)')

# 2) the gear bar off too (built before): still the others
ex('NS.Gear.SetOpt("gearBar", false); NS.StartMove(); tick(0.3, 0.1)')
b = boxes()
check(not b["WatchXGearBar"] and b["WatchXGearAll"] and b["WatchXGearSetBar"], "the gear bar off as well: All your trinkets and Gear sets still " + str(b))
ex('NS.StopMove(); tick(0.3, 0.1)')
check(not any(boxes().values()), "locked again: no boxes")

# 3) a trinket's key, Trinkets you wear off: its button on the gear bar pushes in
ex('NS.Gear.SetOpt("gearBar", true); NS.db.gearSlots = { 13, 14 }; NS.Gear.Layout()')
ex('local b = WatchXGearSlot13; if b then b.pushAg = nil end; NS.Gear.PressSlot(13)')
check(ev('WatchXGearSlot13 ~= nil and WatchXGearSlot13.pushAg ~= nil and WatchXGearSlot13.pushAg:IsPlaying()'), "a trinket's key, Trinkets you wear off: its button on the gear bar pushes in")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("gear bars in Unlock:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
