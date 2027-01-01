# A trinket you wear ready again: its icon mid-screen (as Cooldown ready's) when its cooldown is over – with the gear
# bars off too; 30 seconds before as well, and a line in chat, when ticked. Not for the 30 s after you put one on, not
# for one taken off meanwhile, not when its cooldown was reset. Lists only with Shift: a trinket's menu opens only with
# Shift held (pressed with the mouse on it: it opens then). Big cooldown numbers: the time left large on the buttons.
import re
from harness import load, errors

src = open("gear_test.py").read()
STUBS = re.search(r"STUBS = r'''(.*?)'''", src, re.S).group(1)
AFTER = re.search(r"lua, ex, ev = load\(STUBS\)\nex\(r'''(.*?)'''\)", src, re.S).group(1)
lua, ex, ev = load(STUBS)
ex(AFTER)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
PULSES = {}
NS.CdPulseShow = function(e) PULSES[#PULSES + 1] = e end
function said(what) for _, m in ipairs(CHATLINES) do if tostring(m):find(what, 1, true) then return true end end return false end
''')

# 1) Gear & trinkets off: a trinket you wear used – 2 minutes – its icon mid-screen when it's back, nothing before
ex('NS.db.gearOn = false; CD[101] = { GetTime(), 120 }; fire("BAG_UPDATE_COOLDOWN"); tick(0.01, 0.01)')   # (looked at in the next frame)
check(ev('NS.Gear.ready[13] ~= nil and NS.Gear.ready[13].id == 101'), "a trinket you wear used (gear bars off): its end waited for")
ex('tick(100, 1)')
check(ev('#PULSES') == 0, "…nothing before it's ready (no 30 s warning unless ticked)")
ex('tick(21, 1)')
check(ev('#PULSES') == 1 and ev('PULSES[1].name') == "Earthstrike" and ev('PULSES[1].icon') == "icon101",
      "…ready: its icon mid-screen, its name – " + str(ev('PULSES[1] and PULSES[1].name')))
check(not ev('said("is |cff40ff40ready")'), "…no chat line unless ticked")
ex('CD[101] = nil; fire("BAG_UPDATE_COOLDOWN")')
check(ev('NS.Gear.ready[13] == nil'), "…and nothing waited for after")

# 2) 30 seconds before too, and a line in chat
ex('NS.db.gearReadySoon = true; NS.db.gearReadyChat = true; PULSES = {}; CHATLINES = {}')
ex('CD[101] = { GetTime(), 120 }; fire("BAG_UPDATE_COOLDOWN"); tick(91, 1)')
check(ev('#PULSES') == 1 and "30 s" in str(ev('PULSES[1].name')) and "Earthstrike" in str(ev('PULSES[1].name')),
      "30 s before ticked: its icon 30 s before, \"30 s\" with its name – " + str(ev('PULSES[1] and PULSES[1].name')))
check(ev('said("is ready |cffffd100in 30 s")'), "…and a line in chat")
ex('tick(30, 1)')
check(ev('#PULSES') == 2 and ev('PULSES[2].name') == "Earthstrike" and ev('said("is |cff40ff40ready")'), "…then ready: its icon, and \"is ready\" in chat")
ex('CD[101] = nil; fire("BAG_UPDATE_COOLDOWN"); NS.db.gearReadySoon = nil; NS.db.gearReadyChat = nil; PULSES = {}')

# 3) the 30 s after you put one on: nothing
ex('CD[102] = { GetTime(), 30 }; fire("BAG_UPDATE_COOLDOWN"); tick(0.01, 0.01)')
check(ev('NS.Gear.ready[14] == nil'), "a trinket just put on (its 30 s): not waited for")
ex('tick(31, 1); CD[102] = nil')
check(ev('#PULSES') == 0, "…no icon")

# 4) taken off before it's ready: nothing
ex('CD[101] = { GetTime(), 120 }; fire("BAG_UPDATE_COOLDOWN"); tick(10, 1); WORN[13] = 103; fire("PLAYER_EQUIPMENT_CHANGED", 13)')
ex('tick(115, 1)')
check(ev('#PULSES') == 0, "taken off before it's ready: no icon for it")
ex('WORN[13] = 101; CD[101] = nil; fire("PLAYER_EQUIPMENT_CHANGED", 13)')

# 5) its cooldown reset (the game said so plainly): no icon at its old end
ex('CD[101] = { GetTime(), 120 }; fire("BAG_UPDATE_COOLDOWN"); tick(10, 1); CD[101] = nil; fire("BAG_UPDATE_COOLDOWN"); tick(115, 1)')
check(ev('#PULSES') == 0 and ev('NS.Gear.ready[13] == nil'), "its cooldown reset: no icon at its old end")

# 6) switched off: nothing
ex('NS.db.gearReady = false; CD[101] = { GetTime(), 120 }; fire("BAG_UPDATE_COOLDOWN"); tick(0.01, 0.01)')
check(ev('NS.Gear.ready[13] == nil'), "Trinket ready off: nothing waited for")
ex('tick(125, 1); CD[101] = nil; fire("BAG_UPDATE_COOLDOWN"); tick(0.01, 0.01); NS.db.gearReady = nil')
check(ev('#PULSES') == 0, "…no icon")

# 7) its switches on the settings page
ex('NS.OpenWindow("gear")')
check(all(ev('WatchXGearOptions.%s ~= nil' % k) for k in ("ready", "readySoon", "readyChat", "bigCd", "menuShift")),
      "the settings page: Trinket ready, 30 s before, in chat, Big cooldown numbers, Lists only with Shift")
check(ev('WatchXGearOptions.ready:GetChecked()') and not ev('WatchXGearOptions.readySoon:GetChecked()'), "…Trinket ready on to begin with, the rest off")
ex('local c = WatchXGearOptions.readySoon; c:SetChecked(true); c:GetScript("OnClick")(c)')
check(ev('NS.db.gearReadySoon') is True, "…30 s before: ticked, kept")
ex('local c = WatchXGearOptions.readySoon; c:SetChecked(false); c:GetScript("OnClick")(c)')
check(ev('NS.db.gearReadySoon') is None, "…off: nothing kept")
ex('WatchXGearOptions:Hide()')

# 8) Lists only with Shift: the trinket menu not on hover – Shift with the mouse on it opens it
ex('NS.db.gearOn = true; NS.Gear.Scan(); NS.Gear.Layout(); NS.Gear.SetOpt("gearAll", false); NS.db.gearMenuShift = true')
ex('local b = WatchXGearTrinket1; b:GetScript("OnEnter")(b)')
check(not ev('WatchXGearFlyout and WatchXGearFlyout:IsShown()'), "Lists only with Shift: pointing at a trinket you wear opens nothing")
ex('IsShiftKeyDown = function() return true end; WatchXGearTrinket1.IsMouseOver = function() return true end; fire("MODIFIER_STATE_CHANGED", "LSHIFT", 1)')
check(ev('WatchXGearFlyout and WatchXGearFlyout:IsShown() and WatchXGearFlyout.again[1] == WatchXGearTrinket1'), "…Shift pressed with the mouse on it: its menu opens")
ex('WatchXGearFlyout:Hide(); local b = WatchXGearTrinket1; b:GetScript("OnLeave")(b); WatchXGearTrinket1.IsMouseOver = nil')
ex('local b = WatchXGearTrinket1; b:GetScript("OnEnter")(b)')
check(ev('WatchXGearFlyout:IsShown()'), "…pointing at it with Shift held: opens")
ex('WatchXGearFlyout:Hide(); local b = WatchXGearTrinket1; b:GetScript("OnLeave")(b); IsShiftKeyDown = function() return false end; NS.db.gearMenuShift = nil')
ex('local b = WatchXGearTrinket1; b:GetScript("OnEnter")(b)')
check(ev('WatchXGearFlyout:IsShown()'), "off: opens on hover, as before")
ex('WatchXGearFlyout:Hide(); local b = WatchXGearTrinket1; b:GetScript("OnLeave")(b); NS.Gear.SetOpt("gearAll", true)')

# 9) Big cooldown numbers: the time left large in the middle, the game's own off on it; gold its last 10 seconds
ex('CD[101] = { GetTime(), 120 }; NS.db.gearBigCd = true; NS.Gear.Paint()')
b = 'WatchXGearTrinket1'
check(ev(b + '.cdText ~= nil') and ev(b + '.cdText:GetText()') == "2m", "Big cooldown numbers: \"2m\" on it – " + str(ev(b + '.cdText and ' + b + '.cdText:GetText()')))
check(ev(b + '.bigCd') is True and ev(b + '.cdSize') >= 14, "…large (%s), the game's small numbers off on it" % ev(b + '.cdSize'))
ex('GetCVarBool = function(k) return k == "countdownForCooldowns" end; tick(112, 1); NS.Gear.CdTick()')
check(ev(b + '.cdText:GetText()') == "8", "…its last seconds: \"8\" (with the game's own numbers on too) – " + str(ev(b + '.cdText:GetText()')))
ex('NS.db.gearBigCd = nil; NS.Gear.Paint()')
check(ev(b + '.bigCd') is False and ev(b + '.cdText:GetText()') == "", "off: the game's own numbers again (theirs on: none of WatchX's)")
ex('GetCVarBool = function() return false end; CD[101] = nil')

# 10) Stop your cast: a trinket pressed mid-cast stops the cast and is used at once (on to begin with); off: the game's
# plain use (it waits out your cast)
ex('NS.db.gearOn = true; CD[101] = nil; NS.Gear.Layout(); NS.Gear.KeyButtons()')
check(ev('WatchXGearTrinket1:GetAttribute("type")') == "macro" and ev('WatchXGearTrinket1:GetAttribute("macrotext")') == "/stopcasting\n/use 13"
      and ev('WatchXTrinketKey13:GetAttribute("macrotext")') == "/stopcasting\n/use 13", "Stop your cast (to begin with): its button and its key stop the cast, then use it")
ex('NS.OpenWindow("gear"); local c = WatchXGearOptions.stopCast; c:SetChecked(false); c:GetScript("OnClick")(c); WatchXGearOptions:Hide()')
check(ev('NS.db.gearStopCast') is False and ev('WatchXGearTrinket1:GetAttribute("type")') == "item" and ev('WatchXGearTrinket1:GetAttribute("macrotext")') is None
      and ev('WatchXTrinketKey13:GetAttribute("type")') == "item", "…off: the game's plain use, button and key")
ex('NS.db.gearStopCast = nil; NS.Gear.Layout(); NS.Gear.KeyButtons()')
check(ev('WatchXGearTrinket1:GetAttribute("type")') == "macro", "…on again")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("trinket ready:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
raise SystemExit(1 if fails else 0)
