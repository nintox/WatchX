# Gear & trinkets: a gear bar (a button for each slot you choose – click: use it, hover: what you carry for it), your
# two trinkets on a bar, every trinket you have always open (left-click: left slot, right-click: right slot, Shift:
# its queue), sets of what you wear, a trinket queue, riding gear on a mount. Armour and trinkets wait out a fight
# (weapons don't). Buttons the size of your action buttons. Off until switched on.
import sys
from harness import load, errors, ui_source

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
-- the game's own sets (its Equipment Manager): PvP – a helmet, a trinket, a weapon (its feet left alone); Ride
GSETS = { [7] = { "PvP", "iconPvP", { [1] = 302, [13] = 101, [16] = 202, [8] = 999 }, { [8] = true } },
          [9] = { "Ride", "iconRide", { [1] = 301, [13] = 11122 }, {} } }
C_EquipmentSet = {
  GetEquipmentSetIDs = function() local t = {} for id in pairs(GSETS) do t[#t + 1] = id end table.sort(t) return t end,
  GetEquipmentSetInfo = function(id) local s = GSETS[id] return s[1], s[2], id, false end,
  GetItemIDs = function(id) return GSETS[id][3] end,
  GetIgnoredSlots = function(id) return GSETS[id][4] end,
  UseEquipmentSet = function() USED = true end,
}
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
check(ev('WatchXGearSlot16 ~= nil and WatchXGearSlot1:IsShown() and WatchXGearSlot8:IsShown()'),
      "the gear bar: head, weapons, feet …")
check('RegisterForClicks("AnyUp", "AnyDown")' in open("../Gear.lua").read(), "its buttons: a click works whichever way the game's \"cast on key down\" is set")
check(ev('WatchXGearSetBar:IsShown() and WatchXGearSet1:IsShown()') and ev('WatchXGearSet2') is None and ev('WatchXGearSet1.name:GetText()') == "PvP",
      "the game's sets: one button on the screen, a set's name on it")
check(ev('WatchXGearTrinket1:GetAttribute("type")') == "macro" and ev('WatchXGearTrinket1:GetAttribute("macrotext")') == "/stopcasting\n/use 13",
      "click a slot: the game's own use of what you wear there (in a fight too) – your cast stopped first")
# an empty slot: no picture in it – an empty slot as your action bars show one (the game's own art, in its colour there)
ex('WORN[14] = nil; NS.Gear.Paint()')
check(ev('WatchXGearTrinket2.icon:GetTexture()') is None and ev('WatchXGearTrinket2.slotArt:IsShown()') and not ev('WatchXGearTrinket2.back:IsShown()'),
      "an empty slot: no picture, the empty slot's own look (nothing drawn over it)")
check(ev('WatchXGearTrinket1.icon:GetTexture()') == "icon101" and not ev('WatchXGearTrinket1.slotArt:IsShown()') and ev('WatchXGearTrinket1.back:IsShown()'),
      "…one you wear: its icon as before")
ex('ActionButton1.SlotArt = ActionButton1:CreateTexture(); ActionButton1.SlotArt:SetAtlas("ui-hud-actionbar-iconframe-slot"); ActionButton1.SlotBackground = ActionButton1:CreateTexture(); ActionButton1.SlotBackground:SetAtlas("UI-HUD-ActionBar-IconFrame-Background"); ActionButton1.SlotBackground:SetVertexColor(0.36, 0.36, 0.375, 1); NS.Gear.Paint()')
check(ev('WatchXGearTrinket2.slotArt:GetAtlas()') == "UI-HUD-ActionBar-IconFrame-Background" and ev('(WatchXGearTrinket2.slotArt:GetVertexColor())') == 0.36,
      "…the game's plain empty slot (its stone, not the one with the claw), in its colour there (grey with the Dark look)")
ex('WORN[14] = 102; NS.Gear.Paint(); ActionButton1.SlotBackground = nil; ActionButton1.SlotArt = nil')
check(ev('WatchXGearTrinket2.icon:GetTexture()') == "icon102" and not ev('WatchXGearTrinket2.slotArt:IsShown()') and ev('WatchXGearTrinket2.back:IsShown()'),
      "…worn again: its icon back")
check(ev('WatchXGearSlot16:GetAttribute("item")') == "16" and ev('WatchXGearSlot16:GetAttribute("type")') is None
      and ev('WatchXGearTrinket2:GetAttribute("type")') is None,
      "…but a piece with no Use: (a weapon, Mark of the Chosen) is never used: nothing to ask the game for")
check(ev('NS.Gear.Size()') == 44 and ev('WatchXGearTrinket1:GetWidth()') == 44, "its size: your action buttons' as you see them (36 and their edge: 44)")
check(ev('(select(4, WatchXGearTrinket2:GetPoint(1)))') == 50, "…as far apart as yours (their step, 50): a row of them lines up with your bar")
ex('for i = 1, 3 do _G["ActionButton" .. i].W = 45; _G["ActionButton" .. i].L = 400 + (i - 1) * 60 end; NS.Gear.Layout()')
check(ev('NS.Gear.Size()') == 53 and ev('(select(4, WatchXGearTrinket2:GetPoint(1)))') == 60, "…bigger action buttons, further apart: the same")
ex('for i = 1, 3 do _G["ActionButton" .. i].W = 40; _G["ActionButton" .. i].L = 400 + (i - 1) * 42 end; NS.Gear.Layout()')
check(ev('NS.Gear.Size()') == 40 and ev('(select(4, WatchXGearTrinket2:GetPoint(1)))') == 42, "…buttons packed tight (their edge inside): the button itself, their step")
# an auction house page: the game's news of a hundred items – not yours: nothing; one of yours: painted, the bags not read again
ex(r'''
SCANS, GPAINTS = 0, 0
local oS, oP = NS.Gear.Scan, NS.Gear.Paint
NS.Gear.Scan = function(...) SCANS = SCANS + 1 return oS(...) end
NS.Gear.Paint = function(...) GPAINTS = GPAINTS + 1 return oP(...) end
for i = 1, 100 do fire("GET_ITEM_INFO_RECEIVED", 900000 + i, true) end
tick(0.5, 0.1)
NOTOURS = SCANS + GPAINTS
fire("GET_ITEM_INFO_RECEIVED", WORN[13], true); tick(0.5, 0.1)
NS.Gear.Scan, NS.Gear.Paint = oS, oP
''')
check(ev('NOTOURS') == 0, "a hundred items' news, none of them yours: nothing done (%s)" % ev('NOTOURS'))
check(ev('GPAINTS') == 1 and ev('SCANS') == 0, "…one you wear: painted again, the bags not read again (%s, %s)" % (ev('GPAINTS'), ev('SCANS')))
ex('READS = 0; local oV = methods.IsVisible; methods.IsVisible = function(f) if f == ActionButton1 then READS = READS + 1 end return oV(f) end; NS.Gear.Layout(); methods.IsVisible = oV')
check(ev('READS') == 1, "…your action bars read once for a whole layout, not for each bar in it (%s)" % ev('READS'))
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

# every trinket you have, worn or not, by name – each keeps its place when you swap; the ones you wear marked
ex(r"""function btnOf(id) for _, b in ipairs(WatchXGearAll.btns) do if b:IsShown() and b.id == id then return b end end end
function wornBtn() return btnOf(WORN[13]) end""")
tr = ev('table.concat(NS.Gear.Trinkets(), ",")')
check(tr == "11122,102,101,104,103", "all your trinkets: by name, worn or not (%s)" % tr)
check(ev('#WatchXGearAll.btns') >= 5 and ev('btnOf(WORN[13]).tag:GetText()').endswith("L|r") and ev('btnOf(WORN[14]).tag:GetText()').endswith("R|r"),
      "…the one in your left slot marked L, the right one R")
ex('NS.Gear.Equip(104, 13); tick(1, 0.1); fire("PLAYER_EQUIPMENT_CHANGED"); fire("BAG_UPDATE_DELAYED"); tick(0.5, 0.1)')
tr2 = ev('table.concat(NS.Gear.ShownTrinkets(), ",")')
check(ev('WORN[13]') == 104 and tr2 == "11122,102,101,104,103" and ev('WatchXGearAll.btns[4].id') == 104 and ev('WatchXGearAll.btns[4].tag:GetText()').endswith("L|r")
      and ev('WatchXGearAll.btns[3].tag:GetText()') == "", "swap one in: none moves – the new one marked L where it was, the old one unmarked (%s)" % tr2)
ex('NS.Gear.Equip(101, 13); tick(1, 0.1); fire("PLAYER_EQUIPMENT_CHANGED"); fire("BAG_UPDATE_DELAYED"); tick(0.5, 0.1)')
check(ev('WORN[13]') == 101, "(back)")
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
# ---- on a mount, with swaps waiting till you get off: armour and trinkets wait, weapons go on now
ex('NS.db.gearMountWait = true; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
ex('CHATLINES = {}; NS.Gear.Equip(104, 13); NS.Gear.Equip(201, 16); tick(0.5, 0.1)')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check(ev('WORN[13]') == 101 and ev('NS.Gear.pending[13]') == 104, "on a mount, swaps waiting: a trinket waits")
check("goes on when you get off your mount." in said, "…and the chat says so (%s)" % said)
check(ev('WORN[16]') == 201, "…a weapon goes on now")
check(ev('WatchXGearTrinket1.wait:IsShown()'), "…the waiting one shown on its button")
ex('MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[13]') == 104 and ev('NS.Gear.pending[13]') is None, "off the mount: it goes on")
ex('MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); COMBAT = true; fire("PLAYER_REGEN_DISABLED"); NS.Gear.Equip(101, 13); tick(0.5, 0.1)')
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.5, 0.1)')
check(ev('WORN[13]') == 104 and ev('NS.Gear.pending[13]') == 101, "in a fight on a mount: after the fight, still on the mount, it waits on")
ex('MOUNTED = false; fire("UNIT_AURA", "player"); tick(0.5, 0.1)')
check(ev('WORN[13]') == 101, "…off the mount: on")
ex('NS.db.gearMountWait = nil; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); NS.Gear.Equip(104, 13); tick(0.5, 0.1)')
check(ev('WORN[13]') == 104 and ev('NS.Gear.pending[13]') is None, "the switch off: on a mount it goes on at once")
ex('MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); NS.Gear.Equip(101, 13); NS.Gear.Equip(202, 16); tick(0.5, 0.1)')
check(ev('WORN[13]') == 101 and ev('WORN[16]') == 202, "(back as they were)")

# a trinket you wear, hovered: its swap list only while All your trinkets is off (on: they're all on screen)
ex('if WatchXGearFlyout then WatchXGearFlyout:Hide() end; WatchXGearTrinket1:GetScript("OnEnter")(WatchXGearTrinket1)')
check(ev('WatchXGearAll:IsShown()') and not ev('WatchXGearFlyout and WatchXGearFlyout:IsShown()'), "All your trinkets on: no swap list over a worn trinket")
ex('NS.Gear.HideTip(); NS.Gear.SetOpt("gearAll", false); WatchXGearTrinket1:GetScript("OnEnter")(WatchXGearTrinket1)')
check(ev('WatchXGearFlyout:IsShown()'), "…off: hover a worn trinket – its swap list")
ex('WatchXGearFlyout:Hide(); NS.Gear.HideTip(); NS.Gear.SetOpt("gearAll", true)')
# a trinket you'd rather not see: Alt-click it – off All your trinkets and the swap lists; the settings' list shows it
ex('HID = NS.Gear.ShownTrinkets()[#NS.Gear.ShownTrinkets()]; N0 = #NS.Gear.ShownTrinkets(); NS.Gear.Layout()')
ex('IsAltKeyDown = function() return true end; for _, b in ipairs(WatchXGearAll.btns) do if b.id == HID then b:GetScript("OnClick")(b, "LeftButton") end end; IsAltKeyDown = function() return false end')
check(ev('NS.Gear.Hidden(HID)') and ev('#NS.Gear.ShownTrinkets()') == ev('N0') - 1, "Alt-click one on All your trinkets: hidden (this character's)")
check(ev('(function() for _, b in ipairs(WatchXGearAll.btns) do if b:IsShown() and b.id == HID then return true end end return false end)()') is False,
      "…off the bar")
check(ev('(function() for _, id in ipairs(NS.Gear.ForSlot(13)) do if id == HID then return true end end return false end)()') is False, "…and out of the swap lists")
check(ev('NS.Gear.Trinkets()[#NS.Gear.Trinkets()] == HID'), "…still yours (the queue can have it)")
ex('NS.OpenWindow("gear")')
check("1 hidden" in str(ev('WatchXGearOptions.trinketsBtn:GetText()')), "the settings: Trinkets in the lists – 1 hidden (%s)" % ev('WatchXGearOptions.trinketsBtn:GetText()'))
ex('NS.Gear.TrinketsMenu(UIParent)')
rows = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, int(ev('#WatchXMenu.buttons')) + 1) if ev('WatchXMenu.buttons[%d]:IsShown()' % i)]
check(len(rows) == ev('#NS.Gear.Trinkets()') and sum("ReadyCheck" in r for r in rows) == len(rows) - 1, "…its list: every trinket, ticked but the hidden one")
ex('local name = NS.Gear.Name(HID); for i = 1, #WatchXMenu.buttons do local b = WatchXMenu.buttons[i]; if b:IsShown() and tostring(b:GetText()):find(name, 1, true) then b:GetScript("OnClick")(b) break end end')
check(not ev('NS.Gear.Hidden(HID)') and ev('#NS.Gear.ShownTrinkets()') == ev('N0'), "…ticked again: back in the lists")
ex('WatchXMenu:Hide()')
# hover a slot: what you carry for it – click one to wear it
ex('NS.Gear.ShowFly(WatchXGearSlot1, 1)')
check(ev('WatchXGearFlyout:IsShown()') and ev('WatchXGearFlyout.btns[1].id') == 302 and not ev('WatchXGearFlyout.btns[2] and WatchXGearFlyout.btns[2]:IsShown()'),
      "hover your head: the helmet in your bags (not the cloth)")
ex('local b = WatchXGearFlyout.btns[1]; b:GetScript("OnClick")(b, "LeftButton"); tick(0.5, 0.1)')
check(ev('WORN[1]') == 302 and not ev('WatchXGearFlyout:IsShown()'), "…clicked: worn")
ex('NS.Gear.ShowFly(WatchXGearSlot16, 16)')
check(ev('WatchXGearFlyout.btns[1].id') == 201, "your main hand: the two-hander you took off")
# Shift-click one in a swap list: hidden from the lists (any slot's) – the list stays, without it; the settings show it
ex('IsShiftKeyDown = function() return true end; local b = WatchXGearFlyout.btns[1]; b:GetScript("OnClick")(b, "LeftButton"); IsShiftKeyDown = function() return false end')
check(ev('NS.Gear.Hidden(201)') and ev('(function() for _, id in ipairs(NS.Gear.ForSlot(16)) do if id == 201 then return true end end return false end)()') is False,
      "Shift-click the two-hander in the list: hidden from your main hand's list")
ex('NS.Gear.TrinketsMenu(UIParent)')
rows = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, int(ev('#WatchXMenu.buttons')) + 1) if ev('WatchXMenu.buttons[%d]:IsShown()' % i)]
nm = str(ev('NS.Gear.Name(201)'))
check(any(nm in r and "ReadyCheck" not in r and "not with you" not in r for r in rows), "…the settings' list has it, unticked (with you)")
ex('local name = NS.Gear.Name(201); for i = 1, #WatchXMenu.buttons do local b = WatchXMenu.buttons[i]; if b:IsShown() and tostring(b:GetText()):find(name, 1, true) then b:GetScript("OnClick")(b) break end end; WatchXMenu:Hide()')
check(not ev('NS.Gear.Hidden(201)'), "…ticked: back")
ex('WatchXGearFlyout:Hide()')
# a trinket you wear (All your trinkets off): every trinket in your bags as a grid over its bar – in a row, the first
# row nearest the bar, its left with the bar's; the same from either of the two; open while the mouse is on the bar
check(ev('NS.Gear.MenuCols()') == 2, "the trinket menu: two in a row to begin with")
ex('W13, W14 = WORN[13], WORN[14]; NS.Gear.SetOpt("gearAll", false); NS.Gear.MENU_COLS = 5; NS.Gear.ShowFly(WatchXGearTrinket1, 13)')
n = int(ev('(function() local n = 0 for _, b in ipairs(WatchXGearFlyout.btns) do if b:IsShown() then n = n + 1 end end return n end)()'))
def flypts(n): return [ev('(function() local _, _, _, x, y = WatchXGearFlyout.btns[%d]:GetPoint(1) return x .. "," .. y end)()' % i) for i in range(1, n + 1)]
pts = flypts(n)
print("    %d in the list: %s" % (n, pts))
check(n >= 2 and all(p.split(",")[1] == "0" for p in pts) and all(float(pts[i].split(",")[0]) > float(pts[i - 1].split(",")[0]) for i in range(1, n)),
      "your trinkets: a row over the bar (a grid) – " + str(pts))
check(ev('WatchXGearFlyout.owner == WatchXGearTrinkets'), "…open while the mouse is on the bar (either trinket) or on it")
check(ev('(select(2, WatchXGearFlyout:GetPoint(1))) == UIParent') and ev('(select(1, WatchXGearFlyout:GetPoint(1)))') == "BOTTOMLEFT", "…over the bar (it's low on the screen)")
ex('NS.Gear.MENU_COLS = 2; NS.Gear.ShowFly(WatchXGearTrinket1, 13)')
pts = flypts(n)
check(n < 3 or pts[2] == "0,50", "…more than a row's worth: the next row further from the bar – " + str(pts))
ex('NS.Gear.MENU_COLS = 2; NS.Gear.ShowFly(WatchXGearTrinket1, 13)')
ex('local b = WatchXGearFlyout.btns[1]; MENUID = b.id; b:GetScript("OnClick")(b, "RightButton"); tick(0.5, 0.1)')
check(ev('WORN[14]') == ev('MENUID'), "…from the left trinket's: right-click – into your right slot")
ex('NS.Gear.ShowFly(WatchXGearTrinket2, 14); local b = WatchXGearFlyout.btns[1]; MENUID = b.id; b:GetScript("OnClick")(b, "LeftButton"); tick(0.5, 0.1)')
check(ev('WORN[13]') == ev('MENUID'), "…from the right trinket's: left-click – into your left slot")
ex('NS.Gear.Equip(W13, 13); tick(0.5, 0.1); NS.Gear.Equip(W14, 14); tick(0.5, 0.1)')
check(ev('WORN[13]') == ev('W13') and ev('WORN[14]') == ev('W14'), "(and back as they were)")
# its look, Settings > Gear & trinkets: where, how many in a row, its size – a look over the bar as you pick
ex('NS.OpenWindow("gear")')
check(ev('WatchXGearOptions.menuWhere ~= nil and WatchXGearOptions.menuCols ~= nil and WatchXGearOptions.menuSize ~= nil'), "its look in the settings: where, in a row, its size")
ex('PICK(WatchXGearOptions.menuCols, "1 in a row")')
check(ev('NS.db.gearMenuCols') == 1 and ev('WatchXGearFlyout:IsShown()') and ev('WatchXGearFlyout.holdTo ~= nil'), "1 in a row: picked – a look over the bar (held a few seconds)")
pts = flypts(n)
check(all(p.split(",")[0] == "0" for p in pts) and all(float(pts[i].split(",")[1]) > float(pts[i - 1].split(",")[1]) for i in range(1, n)),
      "…straight up, one over the other – " + str(pts))
ex('tick(1, 0.1)')
check(ev('WatchXGearFlyout:IsShown()'), "…still there a second after (the mouse on the settings)")
ex('tick(3, 0.1)')
check(not ev('WatchXGearFlyout:IsShown()'), "…gone after a few seconds")
ex('PICK(WatchXGearOptions.menuCols, "3 in a row"); PICK(WatchXGearOptions.menuWhere, "Right of the bar")')
check(ev('NS.db.gearMenuWhere') == "right" and ev('NS.db.gearMenuCols') == 3, "right of the bar, 3 in a row: picked")
p = ev('{ WatchXGearFlyout:GetPoint(1) }')
check(p[1] == "BOTTOMLEFT" and p[3] == "BOTTOMLEFT" and abs(p[4] - (ev('WatchXGearTrinkets:GetRight()') + 4)) < 0.01 and abs(p[5] - ev('WatchXGearTrinkets:GetBottom()')) < 0.01,
      "…beside the bar on its right, level with its bottom (rows going up) – " + str(list(p.values())))
pts = flypts(n)
check(pts[0] == "0,0" and (n < 2 or pts[1].split(",")[1] == "0"), "…the first nearest the bar, side by side – " + str(pts))
ex('PICK(WatchXGearOptions.menuWhere, "Left of the bar")')
p = ev('{ WatchXGearFlyout:GetPoint(1) }')
pts = flypts(n)
check(p[1] == "BOTTOMRIGHT" and abs(p[4] - (ev('WatchXGearTrinkets:GetLeft()') - 4)) < 0.01 and (n < 2 or float(pts[0].split(",")[0]) > float(pts[1].split(",")[0])),
      "left of the bar: its right edge by the bar's left, the first nearest the bar – " + str(pts))
ex('PICK(WatchXGearOptions.menuWhere, "Under the bar")')
p = ev('{ WatchXGearFlyout:GetPoint(1) }')
check(p[1] == "TOPLEFT" and abs(p[5] - (ev('WatchXGearTrinkets:GetBottom()') - 4)) < 0.01, "under the bar (low on the screen as it is): under it")
ex('NS.db.gearTips = "short"; local b = WatchXGearTrinket1; b:GetScript("OnEnter")(b)')
check(ev('(select(1, WatchXGearTip:GetPoint(1)))') == "BOTTOM", "…the trinket's tip over it then (the menu under)")
ex('NS.Gear.HideTip(); NS.db.gearTips = nil')
sz = ev('NS.Gear.Size("active")')
ex('PICK(WatchXGearOptions.menuSize, "80%")')
check(ev('NS.db.gearMenuScale') == 0.8 and ev('WatchXGearFlyout.btns[1]:GetWidth()') == int(sz * 0.8 + 0.5), "its size 80%%: its buttons %s (the bar's %s)" % (ev('WatchXGearFlyout.btns[1]:GetWidth()'), sz))
ex('PICK(WatchXGearOptions.menuSize, "As the bar"); PICK(WatchXGearOptions.menuWhere, "Over or under"); PICK(WatchXGearOptions.menuCols, "2 in a row")')
check(ev('NS.db.gearMenuScale') is None and ev('NS.db.gearMenuWhere') is None and ev('NS.db.gearMenuCols') is None, "back as it was: nothing kept")
ex('WatchXGearOptions:Hide(); WatchXGearFlyout:Hide()')
# its tip: under the button when the list goes up (over it, it hid the list)
ex('NS.db.gearTips = "short"; local b = WatchXGearTrinket1; b:GetScript("OnEnter")(b)')
check(ev('WatchXGearTip and WatchXGearTip:IsShown() and (select(1, WatchXGearTip:GetPoint(1)))') == "TOP", "the worn trinket's tip: under it – the list over it shows")
ex('NS.Gear.HideTip(); NS.db.gearTips = nil')
# another slot's list (the gear bar): straight up from its button, one over the other
if ev('WatchXGearSlot1 ~= nil') and int(ev('#NS.Gear.ForSlot(1)')) >= 1:
    ex('NS.Gear.ShowFly(WatchXGearSlot1, 1)')
    m = int(ev('#NS.Gear.ForSlot(1)'))
    pts = flypts(m)
    check(all(p.split(",")[0] == "0" for p in pts) and ev('WatchXGearFlyout.owner == WatchXGearSlot1'), "another slot's list: one column up from its button – " + str(pts))
ex('WatchXGearFlyout:Hide(); NS.Gear.HideTip(); NS.Gear.SetOpt("gearAll", true)')

# sets: the game's own – WatchX puts their items on itself (never the game's "wear it", which can close the client)
ex('NS.Gear.Equip(301, 1); NS.Gear.Equip(103, 13); NS.Gear.Equip(201, 16); tick(1, 0.1)')
check(ev('WORN[1]') == 301 and ev('WORN[16]') == 201, "(changed)")
ex('NS.Gear.Char().last = "Ride"; NS.Gear.Paint(); WatchXGearSet1:GetScript("OnEnter")(WatchXGearSet1)')
check(ev('WatchXGearSet1.name:GetText()') == "Ride" and ev('WatchXGearFlyout:IsShown()') and ev('WatchXGearFlyout.btns[1].name:GetText()') == "PvP"
      and not ev('WatchXGearFlyout.btns[2] and WatchXGearFlyout.btns[2]:IsShown()'), "hover it: your other sets, to pick one quickly (not the one on it)")
ex('NS.Gear.ShowFly(WatchXGearSet1, nil, NS.Gear.Sets())')
check(ev('(select(4, WatchXGearFlyout.btns[2]:GetPoint(1)))') == 0 and ev('(select(5, WatchXGearFlyout.btns[1]:GetPoint(1)))') > ev('(select(5, WatchXGearFlyout.btns[2]:GetPoint(1)))'),
      "…one over the other, upward – the first on top, read down as in the Equipment Manager")
ex('ORDER = C_EquipmentSet.GetEquipmentSetIDs; C_EquipmentSet.GetEquipmentSetIDs = function() return { 9, 7 } end; fire("EQUIPMENT_SETS_CHANGED")')
check(','.join(str(ev('NS.Gear.Sets()[%d].name' % i)) for i in (1, 2)) == "Ride,PvP", "…in the game's own order (not by name)")
ex('C_EquipmentSet.GetEquipmentSetIDs = ORDER; fire("EQUIPMENT_SETS_CHANGED")')
ex('CHATLINES = {}; local b = WatchXGearFlyout.btns[1]; b:GetScript("OnClick")(b, "LeftButton"); tick(2, 0.1)')
check(ev('WORN[1]') == 302 and ev('WORN[13]') == 101 and ev('WORN[16]') == 202 and ev('NS.Gear.Wearing("PvP")'), "click a set in it: its items on")
check(not ev('WatchXGearFlyout:IsShown()'), "…the list away")
check(not ev('USED'), "…put on by WatchX, not the game's own")
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("999" not in said and "not in your bags" not in said, "…the slot it leaves alone: not looked for (%s)" % said)
ex('CHATLINES = {}; SlashCmdList.WATCHX("gear pvp")')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("already" in said, "/wx gear <name> (any case) – you wear it already: says so (%s)" % said)
ex('COMBAT = true; NS.Gear.Equip(201, 16); NS.Gear.Equip(301, 1); tick(0.5, 0.1); COMBAT = false; NS.Gear.pending = {}; NS.Gear.Equip(301, 1); tick(0.5, 0.1); COMBAT = true')
ex('NS.Gear.Wear("PvP"); tick(1, 0.1)')
check(ev('WORN[16]') == 202 and ev('WORN[1]') == 301 and ev('NS.Gear.pending[1]') == 302, "a set in a fight: the weapon now, the helmet after")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(1, 0.1)')
check(ev('WORN[1]') == 302, "…after the fight: all of it")
check(ev('WatchXGearSet1.name:GetText()') == "PvP", "the button: the set you wear")
ex('GSETS[10] = { "Arena", "iconA", { [1] = 301 }, {} }; fire("EQUIPMENT_SETS_CHANGED"); WatchXGearSet1:GetScript("OnEnter")(WatchXGearSet1)')
check(ev('WatchXGearFlyout.btns[1].name:GetText()') == "Ride" and ev('WatchXGearFlyout.btns[2].name:GetText()') == "Arena", "a set made in the game: in the list (last, as the game lists it)")
ex('WatchXGearFlyout:Hide(); GSETS[10] = nil; fire("EQUIPMENT_SETS_CHANGED"); WatchXGearSet1:GetScript("OnEnter")(WatchXGearSet1)')
check(not ev('WatchXGearFlyout.btns[2]:IsShown()'), "…deleted there: gone")
ex('WatchXGearFlyout:Hide()')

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
ex('local b; for _, x in ipairs(WatchXGearAll.btns) do if x.id == 101 then b = x end end; IsControlKeyDown = function() return true end; b:GetScript("OnClick")(b, "RightButton"); IsControlKeyDown = function() return false end')
check(ev('NS.Gear.InQueue(14, 101)') == 1, "Ctrl-right-click a trinket: in the right slot's queue")
check("R1" in str(ev('(function() for _, x in ipairs(WatchXGearAll.btns) do if x.id == 101 then return x.badge:GetText() end end end)()')), "…its number shown on it")

# a mount: the carrot on, what you wore back after
ex('W14 = WORN[14]; NS.db.gearMount = true; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == 11122, "mounted: the Carrot on a Stick in your right slot")
ex('MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == ev('W14'), "off it: the trinket you wore back")
ex('NS.db.gearMountWait = true; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == 11122 and ev('NS.Gear.pending[14]') is None, "swaps waiting on a mount: the carrot still goes on at once")
ex('MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1); NS.db.gearMountWait = nil')
check(ev('WORN[14]') == ev('W14'), "…and off at once")
# a flying mount where you can fly: no carrot; where you can't (it runs on the ground): the carrot as on any mount
ex('''MOUNTSPELL = { [32242] = 7, [458] = 8 }; MOUNTKIND = { [7] = 248, [8] = 230 }; FLYABLE = true
C_MountJournal = { GetMountFromSpell = function(s) return MOUNTSPELL[s] end, GetMountInfoExtraByID = function(id) return 1, "", "", false, MOUNTKIND[id] end }
function IsFlyableArea() return FLYABLE end
function ride(spell) AURAS = { { name = "Mount", spellId = spell } }; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1) end
function off() AURAS = {}; MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(6, 0.1) end''')
ex('ride(32242)')
check(ev('WORN[14]') == ev('W14'), "a flying mount where you can fly: no carrot – " + str(ev('WORN[14]')))
ex('off()')
check(ev('WORN[14]') == ev('W14') and ev('NS.Gear.Char().before') is None, "…off it: nothing to put back")
ex('FLYABLE = false; ride(32242)')
check(ev('WORN[14]') == 11122, "a flying mount where you can't fly (on the ground): the carrot on")
ex('off(); FLYABLE = true')
check(ev('WORN[14]') == ev('W14'), "…off it: the trinket you wore back")
ex('ride(458)')
check(ev('WORN[14]') == 11122, "a ground mount where you can fly: the carrot on")
ex('off()')
# the carrot still on from a ground ride (back on wasn't taken yet), up on a flying one: off again
ex('ride(458); AURAS = {}; MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); ride(32242)')
check(ev('WORN[14]') == ev('W14'), "the carrot still on from a ground ride, up on a flying one: your trinket back on – " + str(ev('WORN[14]')))
ex('off(); C_MountJournal = nil; AURAS = {}')
check(ev('WORN[14]') == ev('W14'), "(and off: as it was)")
# up again before what you wore was back on: still that one after the next ride (not the carrot kept)
ex('MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1); NS.Gear.busy = true; MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); NS.Gear.busy = nil; NS.Gear.Run(); tick(0.5, 0.1)')
check(ev('WORN[14]') == 11122, "off and straight on again (the swap back not done): the carrot on")
ex('MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == ev('W14'), "…off it: the trinket you wore before back – " + str(ev('WORN[14]')))
# the swap back half done (the game still says the carrot, the trinket on its way): the carrot asked for again – after it
ex('NS.Gear.busy = true; NS.Gear.running = { id = W14, slot = 14 }; NS.Gear.Equip(11122, 14, true); WORN[14] = W14; BAGS[4] = 11122; NS.Gear.Scan(); NS.Gear.busy, NS.Gear.running = nil, nil; NS.Gear.Run(); tick(0.5, 0.1)')
check(ev('WORN[14]') == 11122, "a swap half done in that slot: the one asked for after it still goes on")
ex('NS.Gear.Equip(W14, 14, true); tick(0.5, 0.1)')
# off it through a loading screen (no change seen): put back a moment after
ex('MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1); MOUNTED = false; fire("PLAYER_ENTERING_WORLD"); tick(3, 0.1)')
check(ev('WORN[14]') == ev('W14'), "off the mount through a loading screen: the trinket you wore back – " + str(ev('WORN[14]')))
ex('MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1); MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == ev('W14'), "…and the next ride as before")
ex('W13 = WORN[13]; NS.Gear.Char().mountSet = "Ride"; MOUNTED = true; fire("UNIT_AURA", "player"); tick(1, 0.1)')  # (one of the game's sets)
check(ev('WORN[13]') == 11122 and ev('WORN[1]') == 302, "a riding set of your own: its trinket on the mount – its helmet not (riding pieces only)")
ex('MOUNTED = false; fire("UNIT_AURA", "player"); tick(1, 0.1)')
check(ev('WORN[13]') == ev('W13'), "…and taken off after")
ex('NS.Gear.Char().mountSet = nil; tick(0.5, 0.1)')
# the game still says "mounted" as you get off (and nothing more after): looked at again a moment later – back on
ex('W14 = WORN[14]; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == 11122, "(on the mount: the carrot)")
ex('fire("PLAYER_MOUNT_DISPLAY_CHANGED"); fire("UNIT_AURA", "player"); MOUNTED = false; tick(2.5, 0.1)')
check(ev('WORN[14]') == ev('W14'), "off, the game saying \"mounted\" a moment too long: the trinket you wore back all the same – " + str(ev('WORN[14]')))
# the swap back not taken (the trinket not found just then): tried again a moment after
ex('MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
ex('for k, v in pairs(BAGS) do if v == W14 then HID = k end end; BAGS[HID] = nil; NS.Gear.Scan(); MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == 11122, "(off it, the trinket not there just then: the carrot still on)")
ex('BAGS[HID] = W14; NS.Gear.Scan(); tick(6, 0.1)')
check(ev('WORN[14]') == ev('W14'), "…tried again a moment after: the trinket back on – " + str(ev('WORN[14]')))
check(ev('NS.Gear.Char().before') is None, "…and nothing left waiting")
# what was kept lost (the carrot on already as you got on): what you last wore there off a mount goes back
ex('MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1); NS.Gear.Char().before = nil; MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == ev('W14'), "nothing kept for the slot (on with the carrot already): what you last wore there off a mount back – " + str(ev('WORN[14]')))
# logged in with the carrot on, off the mount, nothing kept: the same, a moment after the loading screen
ex('MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1); NS.Gear.Char().before = nil; MOUNTED = false; NS.Gear.mounted = false; fire("PLAYER_ENTERING_WORLD"); tick(3, 0.1)')
check(ev('WORN[14]') == ev('W14'), "logged in off the mount with the carrot on, nothing kept: the trinket you wore off a mount back – " + str(ev('WORN[14]')))
# got off by casting a spell, a fight straight after: the game didn't take the swap back – the fight longer than any
# look a moment after; the trinket you wore back after the fight (also when you're casting again as it ends)
ex('REALPICK = PickupInventoryItem; PickupInventoryItem = function(s) if REFUSE and CURSOR then PICKS[#PICKS + 1] = "inv" .. s; CURSOR = nil return end return REALPICK(s) end')
ex('W14 = WORN[14]; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1)')
check(ev('WORN[14]') == 11122, "(on the mount: the carrot)")
ex('REFUSE = true; MOUNTED = false; fire("UNIT_AURA", "player"); tick(0.3, 0.1); COMBAT = true; fire("PLAYER_REGEN_DISABLED"); tick(15, 0.1)')
check(ev('WORN[14]') == 11122, "(got off by casting – the swap back not taken – a fight straight after: the carrot on in it)")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(1, 0.1); REFUSE = false; tick(5, 0.1)')
check(ev('WORN[14]') == ev('W14'), "…the fight over (casting again as it ended): the trinket you wore back – " + str(ev('WORN[14]')))
check(ev('NS.Gear.Char().before') is None, "…and nothing left waiting")
# the same, and you put another trinket on there yourself meanwhile: yours – not swapped back
ex('MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1); REFUSE = true; MOUNTED = false; fire("UNIT_AURA", "player"); tick(0.3, 0.1); REFUSE = false')
ex('for k, v in pairs(BAGS) do if v ~= W14 and v ~= 11122 and ITEMS[v] and ITEMS[v][2] == "INVTYPE_TRINKET" and v ~= WORN[13] then MINE = v; BAGS[k] = WORN[14]; WORN[14] = v; break end end; NS.Gear.Scan(); fire("PLAYER_EQUIPMENT_CHANGED", 14); tick(6, 0.1)')
check(ev('MINE') is not None and ev('WORN[14]') == ev('MINE'), "…you put another on there yourself meanwhile: yours, not swapped back – " + str(ev('WORN[14]')))
ex('NS.Gear.Equip(W14, 14, true); tick(0.5, 0.1)')
# what you last wore there off a mount is in your left slot now: the carrot not swapped over into the left slot
ex('W13 = WORN[13]; MOUNTED = true; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(0.5, 0.1); NS.Gear.Char().before = nil; NS.Gear.Char().offMount[14] = W13; MOUNTED = false; fire("PLAYER_MOUNT_DISPLAY_CHANGED"); tick(6, 0.1)')
check(ev('WORN[13]') == ev('W13'), "what you wore there is in the left slot now: the carrot not moved over there – " + str(ev('WORN[13]')))
ex('NS.Gear.Char().offMount[14] = W14; NS.Gear.PutBack(); tick(0.5, 0.1)')
check(ev('WORN[14]') == ev('W14'), "(and back as it was)")
ex('NS.db.gearMount = false')

# Unlock bars: each one, a box to drag, a few spots on All your trinkets
ex('NS.StartMove(); tick(0.2, 0.1)')
check(ev('WatchXGearBar.box:IsShown() and WatchXGearTrinkets.box:IsShown() and WatchXGearAll.box:IsShown()'), "Unlock bars: each with a box to drag")
check(ev('WatchXGearBarLabel and WatchXGearBarLabel:IsShown()'), "…and its name")
ex('WatchXGearTrinkets.box:GetScript("OnEnter")(WatchXGearTrinkets.box)')
check(ev('WatchXGearTools and WatchXGearTools:IsShown()') and ev('WatchXGearTools.f == WatchXGearTrinkets'), "point at a bar: its look under it (size, space, in a row)")
ex('WatchXGearTools.Size.plus:GetScript("OnClick")(WatchXGearTools.Size.plus)')
check(ev('NS.db.gearActiveSize') == 46 and ev('WatchXGearTrinket1:GetWidth()') == 46 and ev('WatchXGearSlot1:GetWidth()') == 44, "…+ size: that bar's buttons bigger, not the others")
ex('WatchXGearTools.Cols.minus:GetScript("OnClick")(WatchXGearTools.Cols.minus)')
check(ev('NS.db.gearActiveCols') == 1, "…- in a row: one over the other")
ex('WatchXGearTrinkets.box:GetScript("OnMouseWheel")(WatchXGearTrinkets.box, 1)')
check(ev('NS.db.gearActiveSize') == 48, "…the wheel: its size")
ex('PICK(WatchXGearTools.tips, "The game")')
check(ev('NS.db.gearTips') == "full", "…its tooltips: picked from short, the game's, none")
# (here: its edges where its point says – the harness's own are fixed)
ex('''local f = WatchXGearTrinkets
local function at()   -- its middle, from its point on the screen (any corner, any of the screen's)
  local p, _, rp, x, y = f:GetPoint(); p, rp = p or "CENTER", rp or "CENTER"
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  local ax = rp:find("LEFT") and 0 or rp:find("RIGHT") and W or W / 2
  local ay = rp:find("BOTTOM") and 0 or rp:find("TOP") and H or H / 2
  return ax + (x or 0) + (p:find("LEFT") and 50 or p:find("RIGHT") and -50 or 0), ay + (y or 0) + (p:find("BOTTOM") and 10 or p:find("TOP") and -10 or 0)
end
f.GetLeft = function() return at() - 50 end; f.GetRight = function() return at() + 50 end
f.GetTop = function() return select(2, at()) + 10 end; f.GetBottom = function() return select(2, at()) - 10 end
f.GetCenter = function() return at() end''')
# dragged: the panel out of the way while it moves, beside it again where it lands – never on it
ex('''function toolsBox()
  local t = WatchXGearTools; local p, _, _, x, y = t:GetPoint(1); local w, h = t:GetWidth(), t:GetHeight()
  local L = p:find("RIGHT") and x - w or x; local B = p:find("TOP") and y - h or y
  return L, L + w, B + h, B
end
function onBar() local l, r, t, b = toolsBox(); local f = WatchXGearTrinkets
  return l < f:GetRight() and r > f:GetLeft() and b < f:GetTop() and t > f:GetBottom() end
function dragTo(x, y) local f = WatchXGearTrinkets; f.box:GetScript("OnDragStart")(f.box); MIDDRAG = WatchXGearTools:IsShown()
  f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", x, y); f.box:GetScript("OnDragStop")(f.box) end''')
ex('WatchXGearTrinkets.box:GetScript("OnEnter")(WatchXGearTrinkets.box); dragTo(500, 0)')
check(not ev('MIDDRAG'), "dragged: the panel away while it moves")
check(ev('WatchXGearTools:IsShown()') and not ev('onBar()') and abs(ev('(select(2, toolsBox()))') - (ev('WatchXGearTrinkets:GetLeft()') - 8)) < 1,
      "…let go: beside it again, on the side with room (left) – not on it (%s)" % list(ev('{ toolsBox() }').values()))
ex('dragTo(-905, 0)')
check(not ev('onBar()') and ev('(toolsBox())') >= ev('WatchXGearTrinkets:GetRight()'), "by the screen's left edge: on its right")
ex('dragTo(905, 0)')
check(not ev('onBar()') and ev('(select(2, toolsBox()))') <= ev('WatchXGearTrinkets:GetLeft()'), "by the screen's right edge: on its left")
ex('local f = WatchXGearTrinkets; WIDE = { f.GetLeft, f.GetRight }; f.GetLeft = function() return 100 end; f.GetRight = function() return 1820 end; dragTo(0, -300)')
check(not ev('onBar()') and ev('(select(4, toolsBox()))') >= ev('WatchXGearTrinkets:GetTop()'), "a bar as wide as the screen: over it")
ex('local f = WatchXGearTrinkets; f.GetLeft, f.GetRight = WIDE[1], WIDE[2]')
ex('WatchXGearTrinkets:ClearAllPoints(); WatchXGearTrinkets:SetPoint("CENTER", UIParent, "CENTER", -300, -120); WatchXGearTools.center:GetScript("OnClick")(WatchXGearTools.center)')
check(ev('WatchXGearTools.center:GetText()') == "Center" and abs((ev('WatchXGearTrinkets:GetLeft()') + ev('WatchXGearTrinkets:GetRight()')) / 2 - ev('UIParent:GetWidth()') / 2) < 1,
      "…Center: to the middle of the screen")
check(ev('select(5, WatchXGearTrinkets:GetPoint())') == -120 and ev('NS.db.gearActivePoint[4]') == -120 and abs(ev('NS.db.gearActivePoint[3]')) < 1, "…as high as it was, and saved")
ex('NS.StopMove(); tick(0.2, 0.1); NS.StartMove(); tick(0.2, 0.1)')
check(abs((ev('WatchXGearTrinkets:GetLeft()') + ev('WatchXGearTrinkets:GetRight()')) / 2 - ev('UIParent:GetWidth()') / 2) < 1, "…and kept there")
ex('WatchXGearTrinkets.box:GetScript("OnEnter")(WatchXGearTrinkets.box)')
ex('NS.db.gearTips = nil; WatchXGearTools.reset:GetScript("OnClick")(WatchXGearTools.reset)')
check(ev('NS.db.gearActiveSize') is None and ev('NS.db.gearActiveCols') is None and ev('WatchXGearTrinket1:GetWidth()') == 44, "…Reset: as your action buttons")
ex('NS.StopMove(); tick(0.2, 0.1)')
check(not ev('WatchXGearBar.box:IsShown()') and not ev('WatchXGearTools:IsShown()'), "locked: the boxes away")

# Shift-right-click any of their buttons: the settings (a trinket you wear: not used)
ex('if WatchXGearOptions then WatchXGearOptions:Hide() end; IsShiftKeyDown = function() return true end; local b = WatchXGearAll.btns[1]; W13 = WORN[13]; b:GetScript("OnClick")(b, "RightButton"); IsShiftKeyDown = function() return false end; tick(0.5, 0.1)')
check(ev('WatchXGearOptions and WatchXGearOptions:IsShown()') and ev('WORN[14]') != ev('W13'), "Shift-right-click a trinket: Settings > Gear & trinkets (nothing swapped)")
check(ev('WatchXGearTrinket1:GetAttribute("shift-type2")') == "macro" and ev('WatchXGearTrinket1:GetAttribute("shift-macrotext2")') == "",
      "…on a trinket you wear: not used either")
ex('WatchXGearOptions:Hide(); IsShiftKeyDown = function() return true end; WatchXGearTrinket1:GetScript("OnClick")(WatchXGearTrinket1, "RightButton", false); IsShiftKeyDown = function() return false end')
check(ev('WatchXGearOptions:IsShown()'), "…its settings open")
ex('WatchXGearOptions:Hide()')
# the settings page
ex('NS.OpenWindow("gear")')
check(ev('WatchXGearOptions and WatchXGearOptions:IsShown()'), "its page: Settings > Gear & trinkets")
check(ev('WatchXGearOptions.slotTicks[8]:GetChecked()') and not ev('WatchXGearOptions.slotTicks[2]:GetChecked()'), "…a tick for each slot on the gear bar")
ex('local cb = WatchXGearOptions.slotTicks[2]; cb:SetChecked(true); cb:GetScript("OnClick")(cb)')
check(ev('WatchXGearSlot2 and WatchXGearSlot2:IsShown()'), "…ticked: its button on the bar")
ex('local cb = WatchXGearOptions.slotTicks[2]; cb:SetChecked(false); cb:GetScript("OnClick")(cb)')
check(not ev('WatchXGearSlot2:IsShown()'), "…unticked: gone")
check(ev('WatchXGearOptions.manager ~= nil'), "…your sets listed, a button for the game's Equipment Manager")
ex('QUICKED = nil; ForeverClassicUIEquipmentQuick = CreateFrame("Button"); ForeverClassicUIEquipmentQuick:SetScript("OnClick", function() QUICKED = true end); WatchXGearOptions.manager:GetScript("OnClick")(WatchXGearOptions.manager)')
check(ev('QUICKED') == True, "…its button: the Equipment Manager tab of a character window made over by another addon")
ex('ForeverClassicUIEquipmentQuick = nil; PANE = CreateFrame("Frame"); PANE:Hide(); PaperDollFrame = CreateFrame("Frame"); PaperDollFrame.EquipmentManagerPane = PANE; PAPERDOLL_SIDEBARS = { { frame = "CharacterStatsPane" }, { frame = "PaperDollEquipmentManagerPane" }, { frame = "PaperDollTitlesPane" } }; PICKED = nil; PaperDollFrame_SetSidebar = function(_, i) PICKED = i; PANE:SetShown(i == 2) end; NS.Gear.OpenManager()')
check(ev('PICKED') == 2, "…or the game's own: the tab that shows it, not tab 3 (titles here)")
# short tooltips: no item tooltip (other addons, comparing) – the name, a click's hint
ex('''C_TooltipInfo.GetInventoryItem = function(_, slot) return { lines = { { leftText = "Earthstrike" }, { leftText = "Soulbound" }, { leftText = "Trinket" },
    { leftText = "Use: Increases your melee and ranged attack power by 280. (2 Min Cooldown)" }, { leftText = "Equipment Sets: test" }, { leftText = "Sell Price:" } } } end
TIPLINES = {}; GameTooltip.AddLine = function(_, t) TIPLINES[#TIPLINES + 1] = t end''')
ex('NS.Gear.Layout(); NS.Gear.Paint(); TIPITEM = nil; local b = wornBtn(); b:GetScript("OnEnter")(b)')
check(ev('TIPITEM') is None and ev('WatchXGearTip and WatchXGearTip:IsShown()') and not ev('GameTooltip:IsShown()'),
      "a trinket's tooltip: short – WatchX's own, in its look (not the game's, no item tooltip)")
tl = [str(ev('WatchXGearTip.fs[%d]:GetText()' % i)) for i in range(2, int(ev('#WatchXGearTip.fs')) + 1) if ev('WatchXGearTip.fs[%d]:IsShown()' % i)]
check(any(t.startswith("Use: Increases") for t in tl) and not any("Sell" in t or "Soulbound" in t or "Sets" in t or "click" in t.lower() for t in tl),
      "…just what it does (its Use: line) – no soulbound, price, sets or clicks (%s)" % tl)
# its base stats too: "+9 Stamina", armor, damage with its speed, damage per second – in the game's colour, before what
# it does; not "(2) Set:", not Durability
ex('''C_TooltipInfo.GetInventoryItem = function(_, slot) return { lines = { { leftText = "Guardian Talisman" }, { leftText = "Soulbound" }, { leftText = "Trinket" },
    { leftText = "62 Armor", leftColor = { r = 1, g = 1, b = 1 } }, { leftText = "41 - 77 Damage", rightText = "Speed 2.90" },
    { leftText = "(20.3 damage per second)" }, { leftText = "+9 Stamina", leftColor = { r = 1, g = 1, b = 1 } },
    { leftText = "+5 Agility", leftColor = { r = 0.12, g = 1, b = 0.12 } }, { leftText = "Durability 45 / 45" },
    { leftText = "Use: Reduces the range enemies detect you by 10 yds for 15 sec. (15 Min Cooldown)" },
    { leftText = "(2) Set: +10 Stamina." }, { leftText = "Sell Price:" } } } end''')
ex('methods.SetTextColor = function(self, r, g, b) self.__tc = { r, g, b } end; methods.GetTextColor = function(self) local c = self.__tc or { 1, 1, 1 } return c[1], c[2], c[3] end')
ex('NS.Gear.fx = {}; NS.Gear.HideTip(); local b = wornBtn(); b:GetScript("OnEnter")(b)')
tl = [str(ev('WatchXGearTip.fs[%d]:GetText()' % i)) for i in range(2, int(ev('#WatchXGearTip.fs')) + 1) if ev('WatchXGearTip.fs[%d]:IsShown()' % i)]
want = ["62 Armor", "41 - 77 Damage   Speed 2.90", "(20.3 damage per second)", "+9 Stamina", "+5 Agility"]
check(tl[:5] == want and tl[5].startswith("Use: Reduces"), "a trinket's short tooltip: its base stats too, then what it does (%s)" % tl)
check(not any("Set:" in t or "Durability" in t or "Soulbound" in t for t in tl), "…no set bonus, durability or soulbound")
check('"Gear & trinkets: the stats in the tooltip"' in ui_source() and "short tooltips with the item's stats" in open("../README.md", encoding="utf-8").read(),
      "the stats in the tooltip: in What's new and the README")
check(ev('(select(2, WatchXGearTip.fs[6]:GetTextColor()))') == 1 and ev('(select(1, WatchXGearTip.fs[6]:GetTextColor()))') < 0.5, "…each in the game's colour (an enchant's green)")
ex('''C_TooltipInfo.GetInventoryItem = function(_, slot) return { lines = { { leftText = "Earthstrike" }, { leftText = "Soulbound" }, { leftText = "Trinket" },
    { leftText = "Use: Increases your melee and ranged attack power by 280. (2 Min Cooldown)" }, { leftText = "Equipment Sets: test" }, { leftText = "Sell Price:" } } } end
NS.Gear.fx = {}''')
ex('NS.db.gearTips = "full"; TIPITEM = nil; local b = wornBtn(); b:GetScript("OnEnter")(b)')
check(ev('TIPITEM') == True, "…the game's own if you want it")
ex('NS.db.gearTips = "off"; NS.Gear.HideTip(); local b = wornBtn(); b:GetScript("OnEnter")(b)')
check(not ev('GameTooltip:IsShown()') and not ev('WatchXGearTip:IsShown()'), "…or none")
ex('NS.db.gearTips = nil')
# the tooltip where the game puts its own (its corner, or where you moved it) – not over the buttons
ex('GameTooltip_SetDefaultAnchor = function(t, p) t:SetOwner(p, "ANCHOR_NONE"); t:ClearAllPoints(); t:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -80, 120) end')
ex('NS.Gear.HideTip(); local b = wornBtn(); b:GetScript("OnEnter")(b)')
check(ev('(function() local p, rel, rp, x, y = WatchXGearTip:GetPoint(1) return p == "BOTTOMRIGHT" and rel == UIParent and rp == "BOTTOMRIGHT" and x == -80 and y == 120 end)()'),
      "the short tooltip: where the game puts its tooltips")
ex('NS.Gear.HideTip(); NS.db.gearTips = "full"; local b = wornBtn(); b:GetScript("OnEnter")(b)')
check(ev('(select(1, GameTooltip:GetPoint(1)))') == "BOTTOMRIGHT", "…the game's own too")
ex('NS.Gear.HideTip(); NS.db.gearTips = nil; GameTooltip_SetDefaultAnchor = function(t, p) t:SetOwner(p, "ANCHOR_CURSOR"); t:ClearAllPoints() end')
ex('local b = wornBtn(); b:GetScript("OnEnter")(b)')
check(ev('WatchXGearTip:IsShown()') and ev('(select(3, WatchXGearTip:GetPoint(1))) == "BOTTOMLEFT"'), "…yours at the mouse: by the button, as before")
ex('NS.Gear.HideTip(); GameTooltip_SetDefaultAnchor = nil')
# a trinket used, then taken off: its cooldown keeps showing in your bags (the game says nothing for it there) –
# the time on it too, while the game's own cooldown numbers are off
ex(r"""
USED = WORN[13]
CD[USED] = { GetTime(), 120 }
fire("BAG_UPDATE_COOLDOWN")
ITEMCD = C_Item.GetItemCooldown
C_Item.GetItemCooldown = function(id) return 0, 0, 1 end
local other; for _, id in ipairs(NS.Gear.Trinkets()) do if id ~= WORN[13] and id ~= WORN[14] then other = id break end end
NS.Gear.Equip(other, 13); tick(1, 0.1); fire("PLAYER_EQUIPMENT_CHANGED"); fire("BAG_UPDATE_DELAYED"); tick(0.5, 0.1)
function usedBtn() for _, b in ipairs(WatchXGearAll.btns) do if b:IsShown() and b.id == USED then return b end end end
""")
check(ev('WORN[13] ~= USED') and ev('usedBtn() ~= nil'), "(the used one taken off, in your bags)")
check(ev('usedBtn().cd:IsShown()'), "…its cooldown still shows on All your trinkets")
t = str(ev('usedBtn().cdText and usedBtn().cdText:GetText()'))
print("    its time: " + t)
check(t in ("1:59", "1:58", "2:00"), "…with the time left on it")
check(ev('(NS.Gear.Left(USED))') > 100, "…and the queue knows it's not ready")
ex('GetCVarBool = function(k) return k == "countdownForCooldowns" end; NS.Gear.CdTick()')
check(str(ev('usedBtn().cdText:GetText()')) == "", "the game's own numbers on: not twice")
ex('GetCVarBool = nil; CD[USED] = nil; C_Item.GetItemCooldown = ITEMCD; NS.Gear.cdSeen[USED] = nil; NS.Gear.Equip(USED, 13); tick(1, 0.1); fire("PLAYER_EQUIPMENT_CHANGED"); fire("BAG_UPDATE_DELAYED"); tick(0.5, 0.1)')
check(ev('WORN[13] == USED'), "(back on)")
# a key for each trinket you wear: Settings – click, press the key (a modifier alone waits for the key with it);
# shown on its button; what had the key said; right-click: none. The game's Key Bindings has them too (Bindings.xml).
ex(r"""
BINDS = {}
GetBindingKey = function(cmd) for k, c in pairs(BINDS) do if c == cmd then return k end end end
SetBinding = function(k, c) if k then BINDS[k] = c end return true end
GetBindingAction = function(k) return BINDS[k] or "" end
GetBindingText = function(a) return a == "JUMP" and "Jump" or a end
SAVED = nil; SaveBindings = function() SAVED = true end; GetCurrentBindingSet = function() return 2 end
BINDS["F"] = "JUMP"
NS.OpenWindow("gear")
local kb = WatchXGearOptions.keyBtns[1]
kb:GetScript("OnClick")(kb, "LeftButton")
""")
check("press a key" in str(ev('WatchXGearOptions.keyBtns[1]:GetText()')), "Trinket keys: click Left – press a key…")
ex('local kb = WatchXGearOptions.keyBtns[1]; kb:GetScript("OnKeyDown")(kb, "LSHIFT")')
check("press a key" in str(ev('WatchXGearOptions.keyBtns[1]:GetText()')), "…Shift alone: still waiting")
ex('CHATLINES = {}; local kb = WatchXGearOptions.keyBtns[1]; kb:GetScript("OnKeyDown")(kb, "F")')
check(ev('BINDS["F"]') == "JUMP" and "F again?" in str(ev('WatchXGearOptions.keyBtns[1]:GetText()')),
      "…F (Jump): not taken by mistake – press it again?")
ex('local kb = WatchXGearOptions.keyBtns[1]; kb:GetScript("OnKeyDown")(kb, "F")')
check(ev('BINDS["F"]') == "CLICK WatchXTrinketKey13:Keybind" and ev('SAVED') is True, "…again: your left trinket's key (saved)")
check("Left: " in str(ev('WatchXGearOptions.keyBtns[1]:GetText()')) and "F" in str(ev('WatchXGearOptions.keyBtns[1]:GetText()')), "…the button says it")
check(str(ev('WatchXGearTrinket1.hotkey:GetText()')) == "F", "…and it's on the trinket's button")
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("F was Jump" in said and "left trinket" in said, "…what F was: said (%s)" % said[:120])
ex('IsShiftKeyDown = function() return true end; local kb = WatchXGearOptions.keyBtns[2]; kb:GetScript("OnClick")(kb, "LeftButton"); kb:GetScript("OnKeyDown")(kb, "2"); IsShiftKeyDown = function() return false end')
check(ev('BINDS["SHIFT-2"]') == "CLICK WatchXTrinketKey14:Keybind" and str(ev('WatchXGearTrinket2.hotkey:GetText()')) == "s2", "Shift-2 for the right one – on it: s2")
ex('local kb = WatchXGearOptions.keyBtns[1]; kb:GetScript("OnClick")(kb, "LeftButton"); kb:GetScript("OnKeyDown")(kb, "ESCAPE")')
check(ev('BINDS["F"]') == "CLICK WatchXTrinketKey13:Keybind" and "press" not in str(ev('WatchXGearOptions.keyBtns[1]:GetText()')), "Esc: never mind – the key kept")
ex('local kb = WatchXGearOptions.keyBtns[1]; kb:GetScript("OnClick")(kb, "RightButton")')
check(ev('BINDS["F"]') == "JUMP" and str(ev('WatchXGearTrinket1.hotkey:GetText()')) == "" and "none" in str(ev('WatchXGearOptions.keyBtns[1]:GetText()')),
      "right-click: no key – and F jumps again")
# waiting only while the mouse is on it: W pressed after it left walks, as always
ex('local kb = WatchXGearOptions.keyBtns[1]; kb:GetScript("OnClick")(kb, "LeftButton"); kb:GetScript("OnLeave")(kb)')
check("press" not in str(ev('WatchXGearOptions.keyBtns[1]:GetText()')) and not ev('WatchXGearOptions.keyBtns[1].waiting'), "the mouse off the button: no longer waiting")
# 2.51's first try: W and S taken (or left doing nothing) – back to walking, once
ex(r"""BINDS = { W = "CLICK WatchXGearTrinket1:LeftButton", BUTTON4 = "CLICK WatchXGearTrinket1:LeftButton", BUTTON5 = "CLICK WatchXGearTrinket2:LeftButton", A = "TURNLEFT" }
NS.db.gearKeyFix = nil; CHATLINES = {}; NS.Gear.MoveOldKeys(); NS.Gear.FixMoveKeys()""")
check(ev('BINDS.BUTTON4') == "CLICK WatchXTrinketKey13:Keybind" and ev('BINDS.BUTTON5') == "CLICK WatchXTrinketKey14:Keybind",
      "the first try's keys (Mouse 4 / 5 clicking the buttons on screen) moved onto the keys' own buttons")
check(ev('BINDS.W') == "MOVEFORWARD" and ev('BINDS.S') == "MOVEBACKWARD" and ev('BINDS.A') == "TURNLEFT",
      "W (on a trinket) and S (nothing) move you again")
ex('BINDS.W = nil; NS.Gear.FixMoveKeys()')
check(ev('BINDS.W') is None, "…once only")
ex('BINDS = { BUTTON4 = "CLICK WatchXTrinketKey13:Keybind" }')
check(str(ev('WatchXGearTrinket1.hotkey:GetText()')) in ("", "M4"), "(Mouse 4 on it)")
ex('NS.Gear.Paint()')
check(str(ev('WatchXGearTrinket1.hotkey:GetText()')) == "M4", "Mouse 4 on the left trinket: M4 on its button")
ex('CHATLINES = {}; local b = WatchXTrinketKey13; b:GetScript("PostClick")(b, "Keybind", true); NS.Gear.KeysReport()')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("BUTTON4" in said and "last press" in said and "down" in said, "/wx gear keys: each key, its button, the last press that reached it")
ex('CHATLINES = {}; SlashCmdList.WATCHX("gear keylog"); WatchXKeyLog:GetScript("OnKeyDown")(WatchXKeyLog, "LEFT"); WatchXKeyLog:GetScript("OnEvent")(WatchXKeyLog, "GLOBAL_MOUSE_DOWN", "Button4"); WatchXKeyLog:GetScript("OnEvent")(WatchXKeyLog, "MODIFIER_STATE_CHANGED", "LALT", 1); WatchXKeyLog:GetScript("OnEvent")(WatchXKeyLog, "PLAYER_STARTED_MOVING")')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("key log" in said and "LEFT" in said and "Button4" in said and "LALT" in said and "Mouse 4 does " in said and "start moving" in said,
      "/wx gear keylog: what Mouse 4 does, then every key, mouse button and modifier the game gets, and when you start moving")
ex('local E = WatchXKeyLog:GetScript("OnEvent"); E(WatchXKeyLog, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 1234); E(WatchXKeyLog, "PLAYER_CONTROL_LOST"); E(WatchXKeyLog, "LOSS_OF_CONTROL_ADDED")')
ex('local b = WatchXGearTrinket1; b:GetScript("OnClick")(b, "LeftButton", true)')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("You cast" in said and "Spell1234" in said and "took control" in said and "lost control" in said,
      "…the spells you cast and the game taking control from you")
check("Trinket" in said and "clicked" in said and "LeftButton" in said, "…a click on a trinket you wear")
ex('CHATLINES = {}; WatchXKeyLog:GetScript("OnUpdate")(WatchXKeyLog, 9.6)')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("stood still for 9.6 s" in said, "…a moment the game itself stood still")
ex('CHATLINES = {}; tick(26, 0.1)')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check("log is over" in said and "longest call" in said and "not WatchX" in said, "…for 25 s, then WatchX's own longest call in it")
check(not ev('WatchXKeyLog:IsShown()'), "…and then its frame rests")
kept = " ".join(str(v) for v in ev('NS.db.keyLog').values())
check("key log" in kept and "Spell1234" in kept and "stood still" in kept and "longest call" in kept and "|c" not in kept,
      "…every line kept with WatchX's settings, without colours (read after a /reload)")

check(ev('_G["BINDING_NAME_CLICK WatchXTrinketKey13:Keybind"]') == "Use your left trinket" and ev('BINDING_HEADER_WATCHX') == "WatchX",
      "the game's Key Bindings: WatchX – Use your left / right trinket")
bx = open("../Bindings.xml", encoding="utf-8").read()
check('CLICK WatchXTrinketKey13:Keybind' in bx and 'CLICK WatchXTrinketKey14:Keybind' in bx, "…in Bindings.xml")
# the keys press their own hidden buttons – never the ones on screen (a key "clicking" one the mouse uses, as its left
# button, left the game thinking a mouse button was held: you ran by yourself); no mouse on them, one edge a press
check(ev('WatchXTrinketKey13:GetAttribute("item")') == "13" and ev('WatchXTrinketKey14:GetAttribute("item")') == "14",
      "the keys' own buttons: use slot 13 / 14")
ex('KW13, KW14 = WORN[13], WORN[14]; WORN[13], WORN[14] = 101, 102; NS.Gear.Paint()')
check(ev('WatchXTrinketKey13:GetAttribute("type")') == "macro" and ev('WatchXTrinketKey13:GetAttribute("macrotext")') == "/stopcasting\n/use 13"
      and ev('WatchXTrinketKey14:GetAttribute("type")') is None,
      "…the one with a Use: used, the passive one not at all (its key does nothing)")
ex('COMBAT = true; WORN[14] = 101; NS.Gear.Paint()')
check(ev('WatchXTrinketKey14:GetAttribute("type")') is None, "…not changed in a fight (nothing is put on in one)")
ex('COMBAT = false; NS.Gear.Paint()')
check(ev('WatchXTrinketKey14:GetAttribute("type")') == "macro" and ev('WatchXTrinketKey14:GetAttribute("macrotext")') == "/stopcasting\n/use 14",
      "…another trinket on with a Use: – its key uses it")
ex('WORN[13], WORN[14] = KW13, KW14; NS.Gear.Paint()')
check(ev('WatchXTrinketKey13:IsMouseEnabled()') in (False, None), "…the mouse can't touch them")
ex('local b = WatchXTrinketKey13; b:GetScript("PostClick")(b, "Keybind", true)')
check(ev('WatchXGearTrinket1.pushAg ~= nil and WatchXGearTrinket1.pushAg:IsPlaying()') and ev('WatchXGearTrinket2.pushAg == nil'),
      "a trinket's key pressed: its button on screen pushed in and lit (the other not)")
ex('WatchXGearTrinket2:GetScript("OnMouseDown")(WatchXGearTrinket2, "LeftButton")')
check(ev('WatchXGearTrinket2.pushAg ~= nil and WatchXGearTrinket2.pushAg:IsPlaying()'), "…and when you click it")
ex('NS.Gear.SetOpt("gearActive", false)')
check(ev('WatchXTrinketKey14 ~= nil') and not ev('WatchXGearTrinkets:IsShown()'), "Trinkets you wear off: the keys still work (their own buttons)")
ex('NS.Gear.SetOpt("gearActive", true); BINDS = {}; WatchXGearOptions:Hide(); if WatchXSettings then WatchXSettings:Hide() end')
ex('NS.Gear.SetOpt("gearAll", false)')
check(not ev('WatchXGearAll:IsShown()'), "All your trinkets off: hidden")
ex('NS.Gear.Set(false)')
check(not ev('WatchXGearBar:IsShown()') and not ev('WatchXGearTrinkets:IsShown()'), "off: all of them hidden")
ex('NS.Gear.Set(true); tick(0.5, 0.1); COMBAT = true; fire("PLAYER_REGEN_DISABLED"); NS.Gear.Set(false)')
check(ev('WatchXGearBar:IsShown()'), "…switched off in a fight: left as they are (guarded buttons)")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.5, 0.1)')
check(not ev('WatchXGearBar:IsShown()') and not ev('WatchXGearTrinkets:IsShown()'), "…and hidden as the fight ends")
ui = ui_source()
check('module("Gear & trinkets"' in ui and 'Tick("Gear & trinkets"' in ui and '{ "Gear & trinkets",' in ui,
      "its switch on the first page, in the setup guide and in What's new")
check('"gearChars"' in open("../Profiles.lua").read(), "each character's sets kept out of the profiles (theirs alone)")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("gear:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
