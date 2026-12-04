# Mana in forms (Resources.lua): a druid in bear or cat form – the power bar shows rage or energy, the mana goes on
# underneath. A small bar of its own with it, only while a form hides it; in the Health & power bar's look; on for
# druids (the Health & power bar can be off); Unlock bars: drag it, it lines up; its switch, the setup guide, /wx res.
import sys
from harness import load, errors

STUBS = r'''
MP, MPMAX, RAGE, PT = 1800, 2400, 30, 0
function UnitPower(u, t) if t == 0 then return MP end if t == nil or t == PT then return PT == 0 and MP or RAGE end return 0 end
function UnitPowerMax(u, t) if t == 0 then return MPMAX end return 100 end
function UnitPowerType() return PT, PT == 0 and "MANA" or PT == 3 and "ENERGY" or "RAGE" end
function UnitClass() return "Druid", CLASS or "DRUID" end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

def shown(): return bool(ev('WatchXDruidMana ~= nil and WatchXDruidMana:IsShown()'))
check(not shown(), "caster form (mana is the power bar): nothing")
ex('PT = 1; fire("UPDATE_SHAPESHIFT_FORM"); fire("UNIT_DISPLAYPOWER", "player")')
check(shown(), "bear form: the mana bar – on for druids, the Health & power bar off")
check(ev('WatchXDruidMana.bar.sb.text:GetText()') == "75%" and ev('WatchXDruidMana.bar.sb.left:GetText()') == "1,800 / 2,400",
      "…1,800 / 2,400 and 75%% (%s)" % ev('WatchXDruidMana.bar.sb.text:GetText()'))
ex('MP = 1900; fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(ev('WatchXDruidMana.bar.sb.left:GetText()') == "1,900 / 2,400", "…its regen while in form: kept up")
check(ev('WatchXDruidMana.bar.sb.colorKey') is not None, "…painted in the bars' look (the mana colour)")
# hidden in a fight: the game draws it
ex('SECRET_MP = {}; SECRET[SECRET_MP] = true; local o = UnitPower; UnitPower = function(u, t) if t == 0 then return SECRET_MP end return o(u, t) end')
ex('fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(errors(ev) == [], "a hidden mana: no error (the game draws it)")
ex('UnitPower = function(u, t) if t == 0 then return MP end return RAGE end')
# the look follows the Health & power bar's
ex('NS.db.resHeight = 20; NS.RefreshResources()')
check(ev('WatchXDruidMana.bar.h') == 15, "a little lower than the Health & power bars (75%% of 20: %s)" % ev('WatchXDruidMana.bar.h'))
ex('NS.db.resFrame = "thin"; NS.RefreshResources()')
check(ev('WatchXDruidMana.bar.edge.wxStyle') == "thin", "…its frame too (thin)")
ex('NS.db.resFrame = nil; NS.db.resHeight = nil; NS.RefreshResources()')
# cat: energy – the mana bar still; back to caster: gone
ex('PT = 3; fire("UPDATE_SHAPESHIFT_FORM")')
check(shown(), "cat form: still")
ex('PT = 0; fire("UPDATE_SHAPESHIFT_FORM"); fire("UNIT_DISPLAYPOWER", "player")')
check(not shown(), "caster form again: gone")
# Unlock bars: shown, dragged, lined up, sized
ex('NS.StartMove(true)')
check(shown() and ev('WatchXDruidMana.dragging == nil'), "Unlock bars: shown (to place it, in caster form too)")
ex('WatchXDruidMana:GetScript("OnDragStart")(WatchXDruidMana); WatchXDruidMana:GetScript("OnDragStop")(WatchXDruidMana)')
check(ev('NS.db.dmPoint ~= nil'), "…dragged: its place kept")
ex('WatchXDruidMana:GetScript("OnMouseWheel")(WatchXDruidMana, 1)')
check(ev('(NS.db.dmScale or 1) > 1'), "…the wheel: its size")
ex('NS.StopMove()')
check(not shown(), "locked again in caster form: gone")
ui = open("../UI.lua", encoding="utf-8").read()
check('"WatchXDruidMana" }' in ui and 'WatchXDruidMana = { "Mana in forms"' in ui, "lines up with the others; right-click menu")
# off: never
ex('NS.db.druidMana = false; NS.RefreshResources(); PT = 1; fire("UPDATE_SHAPESHIFT_FORM")')
check(not shown(), "switched off: not in bear form either")
ex('NS.db.druidMana = nil; NS.RefreshResources()')
check(shown(), "on again: there")
# /wx res: a test (the Health & power bar off: this one)
ex('PT = 0; fire("UPDATE_SHAPESHIFT_FORM"); CHATLINES = {}; SlashCmdList.WATCHX("res")')
check(shown() and "Mana in forms" in " ".join(str(l) for l in ev('CHATLINES').values()), "/wx res: a test of it")
ex('tick(11, 1)')
check(not shown(), "…10 s later: gone (caster form)")
# not a druid: never
lua2, ex2, ev2 = load(STUBS + 'CLASS = "WARRIOR"')
ex2('PT = 1; fire("UPDATE_SHAPESHIFT_FORM"); NS.StartMove(true)')
check(not ev2('WatchXDruidMana ~= nil and WatchXDruidMana:IsShown()'), "a warrior (rage, no mana): never")

check('"Druids: your mana in bear and cat form"' in ui and 'Tick("Mana in bear & cat form"' in ui and 'module("Mana in forms (druid)"' in ui,
      "What's new, the setup guide, the main page")
check('check("Mana in forms"' in open("../Resources.lua", encoding="utf-8").read(), "its switch on the Health & power page (druids only)")
check(errors(ev) == [], "no errors: " + str(errors(ev)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
