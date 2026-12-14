# Rebuff icons placed on their own: unlocked, drag an icon away -> a group of its own there; drop it next to another
# icon -> it joins that one's group, beside it. One size and one gap for all; "Link them all again".
import sys
from harness import load, errors, REAL_RECTS

lua, ex, ev = load()
ex(REAL_RECTS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
UnitClass = function(u) return "Mage", "MAGE" end
IsShiftKeyDown = function() return false end
KNOWN = { ["Ice Armor"] = 101, ["Arcane Intellect"] = 103, ["Dampen Magic"] = 105 }
C_Spell.GetSpellInfo = function(n) if KNOWN[n] then return { name = n, iconID = KNOWN[n] } end end
C_Spell.GetSpellTexture = function(n) return KNOWN[n] end
GetSpellInfo = function(n) if KNOWN[n] then return n end end
NS.AddRebuff("Ice Armor"); NS.AddRebuff("Arcane Intellect"); NS.AddRebuff("Dampen Magic")
AURAS = {}
tick(1, 0.5)
function icon(line) for _, b in ipairs(WatchXRebuff.icons) do if b.line == line and b:IsShown() then return b end end end
function at(b, x, y) b.GetCenter = function() return x, y end; b.GetLeft = function() return x - 16 end; b.GetTop = function() return y + 16 end end
function drag(b) b:GetScript("OnDragStart")(b); b:GetScript("OnDragStop")(b) end
''')
check(ev('icon("Dampen Magic") ~= nil'), "three icons in the row")
ex('NS.StartMove()')
check(ev('icon("Ice Armor"):GetAttribute("type1")') is None, "unlocked: a click doesn't cast")
# drag Dampen Magic far away: its own group, there
ex('at(icon("Ice Armor"), 100, 100); at(icon("Arcane Intellect"), 140, 100); at(icon("Dampen Magic"), 600, 300); drag(icon("Dampen Magic"))')
check(ev('WatchXRebuffGroup2 ~= nil and WatchXRebuffGroup2:IsShown()'), "dragged away: a group of its own")
check(ev('icon("Dampen Magic"):GetParent() == WatchXRebuffGroup2'), "  with Dampen Magic in it")
pt = ev('NS.db.rebuffGroupPts.MAGE[2]')
check(pt is not None and ev('WatchXRebuffGroup2:GetLeft()') == 600 - 16 - 6 and ev('WatchXRebuffGroup2:GetTop()') == 300 + 16 + 6, "  where it was dropped")
check(pt[2] == "BOTTOMLEFT" and pt[5] == 1, "  kept by its nearest part of the screen (%s)" % pt[2])
ex('UIParent.__w, UIParent.__h = 1440, 900; NS.RebuffRelayout()')
check(ev('WatchXRebuffGroup2:GetLeft()') == 578 and ev('WatchXRebuffGroup2:GetTop()') == 322, "  a smaller screen: as far from the bottom left corner")
ex('UIParent.__w, UIParent.__h = 1920, 1080; NS.RebuffRelayout()')
# one kept the old way (by the bottom left corner, no mark): moved over as it's placed, in the same spot
ex('NS.db.rebuffGroupPts.MAGE[2] = { "TOPLEFT", "BOTTOMLEFT", 1700, 1000 }; NS.RebuffRelayout()')
pt = ev('NS.db.rebuffGroupPts.MAGE[2]')
check(pt[2] == "TOPRIGHT" and pt[5] == 1 and ev('WatchXRebuffGroup2:GetLeft()') == 1700 and ev('WatchXRebuffGroup2:GetTop()') == 1000,
      "  an old one in the top right: kept by that corner now, in the same spot (%s)" % pt[2])
ex('UIParent.__w, UIParent.__h = 1440, 900; NS.RebuffRelayout()')
check(abs((1440 - ev('WatchXRebuffGroup2:GetRight()')) - (1920 - ev('(function() UIParent.__w, UIParent.__h = 1920, 1080; NS.RebuffRelayout(); local r = WatchXRebuffGroup2:GetRight(); UIParent.__w, UIParent.__h = 1440, 900; NS.RebuffRelayout(); return r end)()'))) < 0.6,
      "  …and on a smaller screen as far from the right edge")
ex('UIParent.__w, UIParent.__h = 1920, 1080; NS.db.rebuffGroupPts.MAGE[2] = { "TOPLEFT", "BOTTOMLEFT", 578, 322 }; NS.RebuffRelayout()')
check(ev('icon("Ice Armor"):GetParent() == WatchXRebuff'), "the others stay in the main row")
# drop it right of Ice Armor: back in the main row, between Ice Armor and Arcane Intellect
ex('at(icon("Ice Armor"), 100, 100); at(icon("Arcane Intellect"), 180, 100); at(icon("Dampen Magic"), 138, 102); drag(icon("Dampen Magic"))')
check(ev('icon("Dampen Magic"):GetParent() == WatchXRebuff'), "dropped next to another: linked into its row")
order = ev('table.concat(NS.RebuffList(), ",")')
check(order == "Ice Armor,Dampen Magic,Arcane Intellect", "  beside it: " + str(order))
check(not ev('WatchXRebuffGroup2:IsShown()') and ev('NS.db.rebuffGroupPts.MAGE[2]') is None, "  the empty group is gone")
# two away together: a group of two
ex('at(icon("Arcane Intellect"), 700, 500); drag(icon("Arcane Intellect"))')
ex('at(icon("Arcane Intellect"), 700, 500); at(icon("Dampen Magic"), 738, 499); drag(icon("Dampen Magic"))')
check(ev('icon("Dampen Magic"):GetParent() == icon("Arcane Intellect"):GetParent() and icon("Dampen Magic"):GetParent() ~= WatchXRebuff'), "two linked in a group of their own")
# gap and size: for all
w = ev('icon("Arcane Intellect"):GetParent():GetWidth()')
ex('NS.db.rebuffGap = 20; NS.RefreshRebuff()')
check(ev('icon("Arcane Intellect"):GetParent():GetWidth()') == w + 12, "a bigger gap: the group gets wider")
ex('NS.SetSize("rebuffScale", 1.5)')
check(abs(ev('icon("Arcane Intellect"):GetParent():GetScale()') - 1.5) < 0.001 and abs(ev('WatchXRebuff:GetScale()') - 1.5) < 0.001, "one size for every group")
ex('NS.RebuffJoin()')
check(ev('icon("Dampen Magic"):GetParent() == WatchXRebuff and icon("Arcane Intellect"):GetParent() == WatchXRebuff'), "Link them all again: one row")
ex('NS.StopMove()')
check(ev('icon("Ice Armor"):GetAttribute("type1")') == "spell", "locked: a click casts again")
# quiet in cities and inns: no pulsing while resting; "Show in combat" off: hidden as a fight starts
ex('AURAS = {}; NS.RefreshRebuff()')
check(ev('icon("Ice Armor").pulse:IsPlaying()'), "missing: it pulses")
ex('NS.db.rebuffRestQuiet = true; IsResting = function() return true end; NS.RefreshRebuff()')
check(not ev('icon("Ice Armor").pulse:IsPlaying()') and ev('icon("Ice Armor"):IsShown()'), "resting, quiet ticked: shown, no pulse")
ex('IsResting = function() return false end; NS.RefreshRebuff()')
check(ev('icon("Ice Armor").pulse:IsPlaying()'), "out of town: pulses again")
ex('NS.db.rebuffCombat = false; fire("PLAYER_REGEN_DISABLED")')
check(not ev('WatchXRebuff:IsShown()'), "Show in combat off: hidden as the fight starts")
ex('fire("PLAYER_REGEN_ENABLED")')
check(ev('WatchXRebuff:IsShown()'), "  back after it")
ex('NS.db.rebuffCombat = nil; fire("PLAYER_REGEN_DISABLED")')
check(ev('WatchXRebuff:IsShown()'), "Show in combat on (normal): stays")
fire_end = ex('fire("PLAYER_REGEN_ENABLED")')
# its switch says it the way the others do: "Pulse in cities and inns too" – on to begin with; off: the quiet
ex('NS.db.rebuffRestQuiet = nil; NS.OpenWindow("rebuff")')
ex(r"""function sw(label) for _, f in ipairs(FRAMES) do if f.nameFS and f.nameFS.__text == label then return f end end end""")
check(ev('sw("Pulse in cities and inns too") ~= nil') and ev('sw("Pulse in cities and inns too"):GetChecked()') is True,
      "Settings: Pulse in cities and inns too – on to begin with")
ex('local b = sw("Pulse in cities and inns too"); b:SetChecked(false); b:GetScript("OnClick")(b)')
check(ev('NS.db.rebuffRestQuiet') is True, "…off: quiet while resting (the same setting as before)")
ex('local b = sw("Pulse in cities and inns too"); b:SetChecked(true); b:GetScript("OnClick")(b)')
check(ev('NS.db.rebuffRestQuiet') is None, "…on again: they pulse there too")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("rebuff groups:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
