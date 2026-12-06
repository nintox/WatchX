# Gear & trinkets: a gear bar (a button for each slot you choose – click: use it, hover: what you carry for it), your
# two trinkets on a bar, every trinket you have always open (left-click: left slot, right-click: right slot, Shift:
# its queue), sets of what you wear, a trinket queue, riding gear on a mount. Armour and trinkets wait out a fight
# (weapons don't). Buttons the size of your action buttons. Off until switched on.
import sys
from harness import load, errors

STUBS = r'''
-- a little inventory: what you wear, your bags (bag 0, 16 slots), the cursor
WORN = { [13] = 101, [14] = 102, [16] = 201, [1] = 301 }
BAGS = { [1] = 103, [2] = 104, [3] = 202, [4] = 11122, [5] = 302, [6] = 401 }
CURSOR = nil
ITEMS = { [101] = { "Earthstrike", "INVTYPE_TRINKET" }, [102] = { "Diamond Flask", "INVTYPE_TRINKET" },
  [103] = { "Kiss of the Spider", "INVTYPE_TRINKET" }, [104] = { "Insignia of the Alliance", "INVTYPE_TRINKET" },
  [201] = { "Arcanite Reaper", "INVTYPE_2HWEAPON" }, [202] = { "Ironfoe", "INVTYPE_WEAPON" },
  [11122] = { "Carrot on a Stick", "INVTYPE_TRINKET" }, [301] = { "Lionheart Helm", "INVTYPE_HEAD" },
  [302] = { "Goblin Rocket Helmet", "INVTYPE_HEAD" }, [401] = { "Linen Cloth", "" } }
CD = {}   -- item ID -> { start, duration }
function GetInventoryItemID(_, s) return WORN[s] end
function GetInventoryItemTexture(_, s) return WORN[s] and ("icon" .. WORN[s]) end
function GetInventoryItemCooldown(_, s) local c = WORN[s] and CD[WORN[s]] if c then return c[1], c[2], 1 end return 0, 0, 1 end
function IsInventoryItemLocked() return false end
function CursorHasItem() return CURSOR ~= nil end
function ClearCursor() CURSOR = nil end
PICKS = {}
function PickupInventoryItem(s)
  PICKS[#PICKS + 1] = "inv" .. s
  if CURSOR then
    local c = CURSOR
    if c.from == "bag" then BAGS[c.slot] = WORN[s] elseif c.from == "inv" then WORN[c.slot] = WORN[s] end
    WORN[s] = c.id; CURSOR = nil
  else CURSOR = { id = WORN[s], from = "inv", slot = s } end
end
C_Container.PickupContainerItem = function(b, s) PICKS[#PICKS + 1] = "bag" .. s; CURSOR = { id = BAGS[s], from = "bag", slot = s } end
C_Container.GetContainerItemInfo = function(b, s) if b == 0 and BAGS[s] then return { itemID = BAGS[s] } end if b == 0 then return nil end end
-- three action buttons on screen: 36 wide, their edges drawn 4 outside (44 seen), 14 apart (6 between the edges)
function FakeButton(name, l, t, w)
  local b = CreateFrame("Button", name, UIParent); b:Show(); b.W = w or 36; b.L = l; b.T = t
  b.GetLeft = function(s) return s.L end; b.GetRight = function(s) return s.L + s.W end
  b.GetTop = function(s) return s.T end; b.GetBottom = function(s) return s.T - s.W end
  return b
end
FakeButton("ActionButton1", 400, 100); FakeButton("ActionButton2", 450, 100); FakeButton("ActionButton3", 500, 100)
MOUNTED = false
function IsMounted() return MOUNTED end
function CanDualWield() return true end
BUFFS = {}
function IsShiftKeyDown() return false end
function IsAltKeyDown() return false end
function IsControlKeyDown() return false end
BINDS = {}
function ClearOverrideBindings() BINDS = {} end
function SetOverrideBindingClick(_, _, key, name) BINDS[key] = name end
'''
lua, ex, ev = load(STUBS)
ex(r'''
C_Item.GetItemInfoInstant = function(id) local i = ITEMS[id] return id, nil, nil, i and i[2] or "", "icon" .. id end
C_Item.GetItemNameByID = function(id) return ITEMS[id] and ITEMS[id][1] end
C_Item.GetItemIconByID = function(id) return "icon" .. id end
C_Item.GetItemCooldown = function(id) local c = CD[id] if c then return c[1], c[2], 1 end return 0, 0, 1 end
C_Item.GetItemSpell = function(id) if id == 101 then return "Earthstrike", 25891 end end
GameTooltip.SetItemByID = function() TIPITEM = true end
GameTooltip.SetInventoryItem = function() TIPITEM = true end
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataBySpellName = function(u, n) if BUFFS[n] then return { name = n } end end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond:
        fails.append(what)
G = 'NS.Gear'

check(ev('NS.Gear ~= nil') and ev('NS.db.gearOn') is None and ev('WatchXGearBar') is None, "loaded, off to begin with: no bars")
ex('NS.Gear.Set(true)')
check(ev('WatchXGearBar:IsShown() and WatchXGearTrinkets:IsShown() and WatchXGearAll:IsShown()'), "on: the gear bar, your trinkets, all your trinkets")
check(ev('WatchXGearSlot16 ~= nil and WatchXGearSlot1:IsShown() and WatchXGearSlot8:IsShown() and WatchXGearSets:IsShown()'),
      "the gear bar: the Sets button, then head, weapons, feet …")
check(ev('WatchXGearSlot16:GetAttribute("type")') == "item" and ev('WatchXGearSlot16:GetAttribute("item")') == "16"
      and ev('WatchXGearTrinket1:GetAttribute("item")') == "13", "click a slot: the game's own use of what you wear there (in a fight too)")
check(ev('NS.Gear.Size()') == 44 and ev('WatchXGearTrinket1:GetWidth()') == 44, "its size: your action buttons' as you see them (36 and their edge: 44)")
check(ev('(select(4, WatchXGearTrinket2:GetPoint(1)))') == 50, "…as far apart as yours (their step, 50): a row of them lines up with your bar")
ex('for i = 1, 3 do _G["ActionButton" .. i].W = 45; _G["ActionButton" .. i].L = 400 + (i - 1) * 60 end; NS.Gear.Layout()')
check(ev('NS.Gear.Size()') == 53 and ev('(select(4, WatchXGearTrinket2:GetPoint(1)))') == 60, "…bigger action buttons, further apart: the same")
ex('for i = 1, 3 do _G["ActionButton" .. i].W = 40; _G["ActionButton" .. i].L = 400 + (i - 1) * 42 end; NS.Gear.Layout()')
check(ev('NS.Gear.Size()') == 40 and ev('(select(4, WatchXGearTrinket2:GetPoint(1)))') == 42, "…buttons packed tight (their edge inside): the button itself, their step")
ex('for i = 1, 3 do _G["ActionButton" .. i].W = 36; _G["ActionButton" .. i].L = 400 + (i - 1) * 50 end')
ex('NS.db.gearActiveSize = 38; NS.Gear.Layout()')
check(ev('WatchXGearTrinket1:GetWidth()') == 38 and ev('WatchXGearSlot1:GetWidth()') == 44, "…each bar its own size: your trinkets smaller, the gear bar as it was")
ex('NS.db.gearActiveGap = 0; NS.Gear.Layout()')
check(ev('(select(4, WatchXGearTrinket2:GetPoint(1)))') == 38, "…its own spacing: edge to edge")
ex('NS.db.gearActiveCols = 1; NS.Gear.Layout()')
check(ev('(select(4, WatchXGearTrinket2:GetPoint(1)))') == 0 and ev('(select(5, WatchXGearTrinket2:GetPoint(1)))') == -38, "…one in a row: one over the other")
ex('NS.db.gearActiveSize = nil; NS.db.gearActiveGap = nil; NS.db.gearActiveCols = nil; NS.db.gearSize = 40; NS.db.gearCols = 4; NS.Gear.Layout()')
check(ev('NS.db.gearBarSize') == 40 and ev('NS.db.gearAllSize') == 40 and ev('NS.db.gearAllCols') == 4 and ev('NS.db.gearSize') is None,
      "the one size from before: each bar's own now")
ex('NS.db.gearBarSize = nil; NS.db.gearActiveSize = nil; NS.db.gearAllSize = nil; NS.db.gearAllCols = nil; NS.Gear.Layout()')
# let go near your action bar: in its grid, a row over it, each button on one of theirs
ex('NS.Gear.Layout(); WatchXGearTrinkets:ClearAllPoints(); WatchXGearTrinkets.GetLeft = function() return 459 end; WatchXGearTrinkets.GetTop = function() return 151 end; WatchXGearTrinkets:SetScale(1)')
check(ev('NS.Gear.SnapGrid(WatchXGearTrinkets)') == True, "let go by your action bar: into its grid")
pt = ev('(function() local p, rel, rp, x, y = WatchXGearTrinkets:GetPoint(1) return p .. "," .. rp .. "," .. x .. "," .. y end)()')
check(pt == "TOPLEFT,BOTTOMLEFT,446,154", "…a row over it, its first button over their second, edge on edge (%s)" % pt)
ex('WatchXGearTrinkets.GetLeft = function() return 900 end; WatchXGearTrinkets.GetTop = function() return 600 end')
check(ev('NS.Gear.SnapGrid(WatchXGearTrinkets)') == False, "…far from it: lined up with WatchX's own instead")
ex('WatchXGearTrinkets.GetLeft = nil; WatchXGearTrinkets.GetTop = nil')

# every trinket you have: worn first (left, right), then your bags'; the ones you wear marked
tr = ev('table.concat(NS.Gear.Trinkets(), ",")')
check(tr == "101,102,11122,104,103", "all your trinkets: worn first, then your bags' by name (%s)" % tr)
check(ev('#WatchXGearAll.btns') >= 5 and ev('WatchXGearAll.btns[1].tag:GetText()').endswith("L|r") and ev('WatchXGearAll.btns[2].tag:GetText()').endswith("R|r"),
      "…the one in your left slot marked L, the right one R")
check(ev('WatchXGearAll:GetWidth()') == 3 * 44 + 2 * 6, "…three in a row to begin with")

# left-click: in your left slot; right-click: the right one
ex('PICKS = {}; local b = WatchXGearAll.btns[5]; b:GetScript("OnClick")(b, "LeftButton"); tick(0.5, 0.1)')
check(ev('WORN[13]') == 103 and ev('BAGS[1]') == 101, "left-click Kiss of the Spider: in your left slot, Earthstrike in its bag slot")
ex('NS.Gear.Paint(); local b; for _, x in ipairs(WatchXGearAll.btns) do if x.id == 104 then b = x end end; b:GetScript("OnClick")(b, "RightButton"); tick(0.5, 0.1)')
check(ev('WORN[14]') == 104, "right-click: in your right slot")
ex('NS.Gear.Equip(104, 13); tick(0.5, 0.1)')
check(ev('WORN[13]') == 104 and ev('WORN[14]') == 103, "the right one to the left: the two change places")

# in a fight: a trinket waits (shown), a weapon goes on now; after: the rest
ex('COMBAT = true; fire("PLAYER_REGEN_DISABLED"); NS.Gear.Equip(101, 13); NS.Gear.Equip(202, 16); tick(0.5, 0.1)')
check(ev('WORN[13]') == 104 and ev('NS.Gear.pending[13]') == 101, "in a fight: a trinket waits")
check(ev('WORN[16]') == 202, "…a weapon goes on now (the game lets it)")
check(ev('WatchXGearTrinket1.wait:IsShown()'), "…the waiting one shown on its button")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.5, 0.1)')
check(ev('WORN[13]') == 101 and ev('NS.Gear.pending[13]') is None, "the fight over: it goes on")

# hover a slot: what you carry for it – click one to wear it
ex('NS.Gear.ShowFly(WatchXGearSlot1, 1)')
check(ev('WatchXGearFlyout:IsShown()') and ev('WatchXGearFlyout.btns[1].id') == 302 and not ev('WatchXGearFlyout.btns[2] and WatchXGearFlyout.btns[2]:IsShown()'),
      "hover your head: the helmet in your bags (not the cloth)")
ex('local b = WatchXGearFlyout.btns[1]; b:GetScript("OnClick")(b, "LeftButton"); tick(0.5, 0.1)')
check(ev('WORN[1]') == 302 and not ev('WatchXGearFlyout:IsShown()'), "…clicked: worn")
ex('NS.Gear.ShowFly(WatchXGearSlot16, 16)')
check(ev('WatchXGearFlyout.btns[1].id') == 201, "your main hand: the two-hander you took off")

# sets
ex('NS.Gear.Save("PvP")')
check(ev('NS.Gear.Char().sets.PvP.items[13]') == 101 and ev('NS.Gear.Char().sets.PvP.items[1]') == 302, "a set: what you wear saved")
ex('NS.Gear.Equip(301, 1); NS.Gear.Equip(103, 13); NS.Gear.Equip(201, 16); tick(1, 0.1)')
check(ev('WORN[1]') == 301 and ev('WORN[16]') == 201, "(changed)")
ex('NS.Gear.Wear("pvp"); tick(2, 0.1)')
check(ev('WORN[1]') == 302 and ev('WORN[13]') == 101 and ev('WORN[16]') == 202 and ev('NS.Gear.Wearing("PvP")'), "worn again, by its name (any case)")
ex('NS.Gear.Equip(301, 1); NS.Gear.Equip(11122, 13); tick(1, 0.1); SlashCmdList.WATCHX("gear save Ride"); SlashCmdList.WATCHX("gear PvP"); tick(1, 0.1)')
check(ev('NS.Gear.Char().sets.Ride.items[13]') == 11122 and ev('WORN[1]') == 302 and ev('WORN[13]') == 101, "/wx gear save <name> · /wx gear <name>")
ex('COMBAT = true; NS.Gear.Equip(201, 16); NS.Gear.Equip(301, 1); tick(0.5, 0.1); COMBAT = false; NS.Gear.pending = {}; NS.Gear.Equip(301, 1); tick(0.5, 0.1); COMBAT = true')
ex('NS.Gear.Wear("PvP"); tick(1, 0.1)')
check(ev('WORN[16]') == 202 and ev('WORN[1]') == 301 and ev('NS.Gear.pending[1]') == 302, "a set in a fight: the weapon now, the helmet after")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(1, 0.1)')
check(ev('WORN[1]') == 302, "…after the fight: all of it")

# the queue: the one you wear used – the next ready one in the queue goes on
ex('NS.Gear.ToggleQueue(13, 101); NS.Gear.ToggleQueue(13, 104); NS.Gear.SetAuto(13, true)')
check(ev('table.concat(NS.Gear.Queue(13), ",")') == "101,104", "the left slot's queue: Earthstrike, then the Insignia")
ex('NS.Gear.Check(13)')
check(ev('WORN[13]') == 101, "the one you wear ready: it stays")
ex('CD[101] = { GetTime(), 120 }; BUFFS.Earthstrike = true; NS.Gear.Check(13); tick(0.5, 0.1)')
check(ev('WORN[13]') == 101, "…used, its buff still up: it stays")
ex('BUFFS.Earthstrike = nil; tick(1.2, 0.2); tick(0.5, 0.1)')
check(ev('WORN[13]') == 104, "…its buff gone: the next ready one goes on (once a second)")
ex('CD[104] = { GetTime(), 120 }; tick(1.2, 0.2); tick(0.5, 0.1)')
check(ev('WORN[13]') == 104, "the next one used too, none ready: no swap")
ex('NS.Gear.SetAuto(13, false); CD = {}')
ex('local b; for _, x in ipairs(WatchXGearAll.btns) do if x.id == 101 then b = x end end; SHIFT = true; IsShiftKeyDown = function() return true end; b:GetScript("OnClick")(b, "RightButton"); IsShiftKeyDown = function() return false end')
check(ev('NS.Gear.InQueue(14, 101)') == 1, "Shift-right-click a trinket: in the right slot's queue")
check("R1" in str(ev('(function() for _, x in ipairs(WatchXGearAll.btns) do if x.id == 101 then return x.badge:GetText() end end end)()')), "…its number shown on it")

# a mount: the carrot on, what you wore back after
ex('W14 = WORN[14]; NS.db.gearMount = true; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == 11122, "mounted: the Carrot on a Stick in your right slot")
ex('MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == ev('W14'), "off it: the trinket you wore back")
ex('W13 = WORN[13]; NS.Gear.Char().mountSet = "Ride"; MOUNTED = true; fire("UNIT_AURA", "player"); tick(1, 0.1)')
check(ev('WORN[13]') == 11122 and ev('WORN[1]') == 302, "a riding set of your own: its trinket on the mount – its helmet not (riding pieces only)")
ex('MOUNTED = false; fire("UNIT_AURA", "player"); tick(1, 0.1)')
check(ev('WORN[13]') == ev('W13'), "…and taken off after")
ex('NS.db.gearMount = false')

# Unlock bars: each one, a box to drag, a few spots on All your trinkets
ex('NS.StartMove(); tick(0.2, 0.1)')
check(ev('WatchXGearBar.box:IsShown() and WatchXGearTrinkets.box:IsShown() and WatchXGearAll.box:IsShown()'), "Unlock bars: each with a box to drag")
check(ev('WatchXGearBarLabel and WatchXGearBarLabel:IsShown()'), "…and its name")
ex('NS.StopMove(); tick(0.2, 0.1)')
check(not ev('WatchXGearBar.box:IsShown()'), "locked: the boxes away")

# the settings page
ex('NS.OpenWindow("gear")')
check(ev('WatchXGearOptions and WatchXGearOptions:IsShown()'), "its page: Settings > Gear & trinkets")
check(ev('WatchXGearOptions.slotTicks[8]:GetChecked()') and not ev('WatchXGearOptions.slotTicks[2]:GetChecked()'), "…a tick for each slot on the gear bar")
ex('local cb = WatchXGearOptions.slotTicks[2]; cb:SetChecked(true); cb:GetScript("OnClick")(cb)')
check(ev('WatchXGearSlot2 and WatchXGearSlot2:IsShown()'), "…ticked: its button on the bar")
ex('local cb = WatchXGearOptions.slotTicks[2]; cb:SetChecked(false); cb:GetScript("OnClick")(cb)')
check(not ev('WatchXGearSlot2:IsShown()'), "…unticked: gone")
ex('WatchXGearSetName:SetText("Arena"); WatchXGearOptions.saveSet:GetScript("OnClick")(WatchXGearOptions.saveSet)')
check(ev('NS.Gear.Char().sets.Arena ~= nil') and ev('NS.Gear.Char().sets.Arena.picked') == True, "…a name and Save: a set")
# the editor: a slot left out, another item for one, a key
ex('NS.Gear.Equip(301, 1); tick(0.5, 0.1); WatchXGearOptions:Hide(); NS.OpenWindow("gear")')
ex('local E = WatchXGearOptions.editor; E.Fresh(); E.btn[16]:GetScript("OnClick")(E.btn[16], "LeftButton")')
check(not ev('WatchXGearOptions.editor.on[16]') and ev('WatchXGearOptions.editor.on[1]'), "the editor: click a slot – left out of the set")
ex('local E = WatchXGearOptions.editor; E.btn[1]:GetScript("OnClick")(E.btn[1], "RightButton")')
rows = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, int(ev('#WatchXMenu.buttons')) + 1) if ev('WatchXMenu.buttons[%d]:IsShown()' % i)]
check(any("Lionheart Helm" in r and "worn" in r for r in rows) and any("Goblin Rocket Helmet" in r for r in rows), "…right-click: what you wear and carry for it (%s)" % rows)
ex('for i = 1, #WatchXMenu.buttons do local b = WatchXMenu.buttons[i]; if b:IsShown() and tostring(b:GetText()):find("Goblin", 1, true) then b:GetScript("OnClick")(b) break end end')
check(ev('WatchXGearOptions.editor.items[1]') == 302, "…another helmet picked for the set")
ex('local E = WatchXGearOptions.editor; E.keyB:GetScript("OnClick")(E.keyB, "LeftButton"); E.keyB:GetScript("OnKeyDown")(E.keyB, "F5")')
ex('WatchXGearSetName:SetText("Rocket"); WatchXGearOptions.saveSet:GetScript("OnClick")(WatchXGearOptions.saveSet)')
st = 'NS.Gear.Char().sets.Rocket'
check(ev(st + '.items[1]') == 302 and ev(st + '.items[16]') is None and ev(st + '.key') == "F5", "…saved: its slots only, the helmet chosen, a key")
check(ev('BINDS and BINDS.F5') == "WatchXGearKey1", "…the key wears it (%s)" % ev('BINDS and BINDS.F5'))
ex('W16 = WORN[16]; _G[BINDS.F5]:GetScript("OnClick")(_G[BINDS.F5]); tick(1, 0.1)')
check(ev('WORN[1]') == 302 and ev('WORN[16]') == ev('W16'), "…pressed: the helmet on, the weapon left alone (not in the set)")
ex('CHATLINES = {}; NS.Gear.Wear("Rocket")')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("already" in said, "worn again: says you wear it already (%s)" % said)
ex('NS.Gear.Delete("Rocket")')
check(ev('BINDS.F5') is None, "deleted: its key let go")
# short tooltips: no item tooltip (other addons, comparing) – the name, a click's hint
ex('NS.Gear.Layout(); NS.Gear.Paint(); TIPITEM = nil; local b = WatchXGearAll.btns[1]; b:GetScript("OnEnter")(b)')
check(ev('TIPITEM') is None and ev('GameTooltip:IsShown()'), "a trinket's tooltip: short – no item tooltip")
ex('NS.db.gearTips = "full"; TIPITEM = nil; local b = WatchXGearAll.btns[1]; b:GetScript("OnEnter")(b)')
check(ev('TIPITEM') == True, "…the game's own if you want it")
ex('NS.db.gearTips = "off"; GameTooltip:Hide(); local b = WatchXGearAll.btns[1]; b:GetScript("OnEnter")(b)')
check(not ev('GameTooltip:IsShown()'), "…or none")
ex('NS.db.gearTips = nil')
ex('NS.Gear.SetOpt("gearAll", false)')
check(not ev('WatchXGearAll:IsShown()'), "All your trinkets off: hidden")
ex('NS.Gear.Set(false)')
check(not ev('WatchXGearBar:IsShown()') and not ev('WatchXGearTrinkets:IsShown()'), "off: all of them hidden")
ui = open("../UI.lua", encoding="utf-8").read()
check('module("Gear & trinkets"' in ui and 'Tick("Gear & trinkets"' in ui and '{ "Gear & trinkets",' in ui,
      "its switch on the first page, in the setup guide and in What's new")
check('"gearChars"' in open("../Profiles.lua").read(), "each character's sets kept out of the profiles (theirs alone)")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("gear:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
