# Teleports & portals (mage): a button of its own – click it for all the teleports and portals you know (teleports in a
# row, portals under, the towns in order), click one to cast it; closes after, on Esc, when a fight starts; a macro.
import sys
from harness import load, errors, ui_source

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
SPELLS = { [3561] = "Teleport: Stormwind", [3562] = "Teleport: Ironforge", [53140] = "Teleport: Dalaran",
           [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge" }
KNOWN = {}
IsPlayerSpell = function(id) return KNOWN[id] or false end
local oName = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) return SPELLS[id] or oName(id) end
function cells()
    local out = {}
    for i = 1, 20 do
        local b = _G["WatchXPortsSpell" .. i]
        if b and b:IsShown() and b:GetAttribute("type") == "spell" then out[#out + 1] = b:GetAttribute("spell") .. "=" .. b.town:GetText() end
    end
    return table.concat(out, ", ")
end
function click(f) f:GetScript("OnClick")(f, "LeftButton") end
function menuShown() return WatchXPortsMenu and WatchXPortsMenu:IsShown() or false end
''')
ex('fire("PLAYER_ENTERING_WORLD"); tick(1, 0.25)')
check(not ev('WatchXPorts and WatchXPorts:IsShown()'), "a mage who knows none yet: no button")
ex('KNOWN[53140] = true; KNOWN[3561] = true; KNOWN[10059] = true; KNOWN[3562] = true; fire("SPELLS_CHANGED"); fire("SPELLS_CHANGED"); tick(1, 0.25)')
check(ev('WatchXPorts:IsShown()'), "learnt some: the button")
ex('click(WatchXPorts)')
check(ev('menuShown()'), "click: the menu opens")
check(ev('cells()') == "Teleport: Stormwind=Stormwind, Teleport: Ironforge=Ironforge, Teleport: Dalaran=Dalaran, Portal: Stormwind=Stormwind",
      "teleports, then portals, the towns in order: " + str(ev('cells()')))
check(ev('WatchXPortsSpell1:GetAttribute("type")') == "spell", "each one the game's own spell button")
check(ev('WatchXPortsMenu.heads.tele:GetText()') == "Teleports" and ev('WatchXPortsMenu.heads.portal:GetText()') == "Portals", "two rows: Teleports, Portals")
ex('WatchXPortsSpell4:GetScript("PostClick")(WatchXPortsSpell4, "LeftButton")')
check(not ev('menuShown()'), "cast one: it closes")
ex('click(WatchXPorts); click(WatchXPorts)')
check(not ev('menuShown()'), "click the button again: closes")
ex('click(WatchXPorts); WatchXPortsEsc:Hide()')
check(not ev('menuShown()'), "Esc: closes")
ex('C_Item.GetItemCount = function(id) return id == 17031 and 12 or 0 end; click(WatchXPorts)')
check(ev('WatchXPortsMenu.heads.tele:GetText()').find("12 runes") >= 0, "your runes beside it: " + str(ev('WatchXPortsMenu.heads.tele:GetText()')))
ex('fire("PLAYER_REGEN_DISABLED")')
check(not ev('menuShown()'), "a fight starts: it closes")
ex('COMBAT = true; CHATLINES = {}; click(WatchXPorts)')
check(not ev('menuShown()') and "can't open in a fight" in ev('table.concat(CHATLINES, " | ")'), "in a fight: not opened (the game won't let it) – says so")
ex('COMBAT = false')
# learnt one more: in the menu next time
ex('KNOWN[11416] = true; click(WatchXPorts)')
check(ev('cells()').endswith("Portal: Stormwind=Stormwind, Portal: Ironforge=Ironforge"), "one learnt since: there next time: " + str(ev('cells()')))
ex('click(WatchXPorts)')
# a click outside it (the world, another frame) closes it; inside it, or on its button, doesn't
ex('click(WatchXPorts); WatchXPortsMenu.IsMouseOver = function() return true end; fire("GLOBAL_MOUSE_DOWN", "LeftButton")')
check(ev('menuShown()'), "a click inside it: stays")
ex('WatchXPortsMenu.IsMouseOver = function() return false end; WatchXPorts.IsMouseOver = function() return true end; fire("GLOBAL_MOUSE_DOWN", "LeftButton")')
check(ev('menuShown()'), "a click on its button: left to the button (it closes it itself)")
ex('WatchXPorts.IsMouseOver = function() return false end; fire("GLOBAL_MOUSE_DOWN", "LeftButton")')
check(not ev('menuShown()'), "a click anywhere else: closes")
ex('click(WatchXPorts)')
check(not ev('menuShown()'), "the same click on a macro (/click WatchXPorts) right after: doesn't open it again")
ex('tick(0.5, 0.25); click(WatchXPorts)')
check(ev('menuShown()'), "a moment later: opens")
ex('WatchXPortsMenu:Hide(); fire("GLOBAL_MOUSE_DOWN", "LeftButton"); tick(0.5, 0.25)')
# which side it opens on: at first above the button (it's in the bottom half); Shift-drag the list – it sits on the
# side nearest where you let go, and opens there from then on
ex('click(WatchXPorts)')
check(ev('(WatchXPortsMenu:GetPoint())') == "BOTTOM", "at first: above the button: " + str(ev('(WatchXPortsMenu:GetPoint())')))
ex('SHIFT = false; IsShiftKeyDown = function() return SHIFT end; WatchXPortsMenu:GetScript("OnDragStart")(WatchXPortsMenu); WatchXPortsMenu:GetScript("OnDragStop")(WatchXPortsMenu)')
check(ev('NS.db.portsSide') is None, "a drag without Shift: nothing")
ex('SHIFT = true; WatchXPortsMenu.GetCenter = function() return 420, 480 end; WatchXPortsMenu:GetScript("OnDragStart")(WatchXPortsMenu); WatchXPortsMenu:GetScript("OnDragStop")(WatchXPortsMenu)')
check(ev('NS.db.portsSide') == "right" and ev('(WatchXPortsMenu:GetPoint())') == "LEFT", "Shift-dragged to the right: it sits right of the button: " + str(ev('NS.db.portsSide')))
ex('click(WatchXPorts); click(WatchXPorts)')
check(ev('(WatchXPortsMenu:GetPoint())') == "LEFT", "and opens there next time")
ex('WatchXPortsMenu.GetCenter = function() return 140, 300 end; WatchXPortsMenu:GetScript("OnDragStart")(WatchXPortsMenu); WatchXPortsMenu:GetScript("OnDragStop")(WatchXPortsMenu)')
check(ev('NS.db.portsSide') == "bottom" and ev('(WatchXPortsMenu:GetPoint())') == "TOP", "under it: " + str(ev('NS.db.portsSide')))
ex('WatchXPortsMenu.GetCenter = function() return -200, 470 end; WatchXPortsMenu:GetScript("OnDragStart")(WatchXPortsMenu); WatchXPortsMenu:GetScript("OnDragStop")(WatchXPortsMenu)')
check(ev('NS.db.portsSide') == "left" and ev('(WatchXPortsMenu:GetPoint())') == "RIGHT", "left of it: " + str(ev('NS.db.portsSide')))
ex('SHIFT = false; click(WatchXPorts)')
# switched off: no button – /wx ports (and the macro's /click) still open it
ex('NS.db.portsButton = false; NS.RefreshPorts(); tick(0.1, 0.1)')
check(not ev('WatchXPorts:IsShown()'), "switched off: no button")
ex('SlashCmdList.WATCHX("ports")')
check(ev('menuShown()'), "/wx ports: opens it anyway (at the mouse)")
ex('SlashCmdList.WATCHX("ports"); click(WatchXPorts)')
check(ev('menuShown()'), "/click WatchXPorts (a macro), button hidden: opens it")
ex('click(WatchXPorts); NS.db.portsButton = nil; NS.RefreshPorts(); tick(0.1, 0.1)')
# the macro
ex('MACROS = {}; GetMacroIndexByName = function(n) for i, m in ipairs(MACROS) do if m.name == n then return i end end return 0 end; CreateMacro = function(n, icon, body, per) MACROS[#MACROS + 1] = { name = n, body = body, per = per }; return #MACROS end; PickupMacro = function(i) PICKED = i end')
ex('SlashCmdList.WATCHX("ports macro")')
check(ev('MACROS[1] and MACROS[1].name') == "WX Ports" and ev('MACROS[1].body') == "/click WatchXPorts" and ev('PICKED') == 1, "/wx ports macro: \"WX Ports\" made (/click WatchXPorts), on the mouse")
ex('PICKED = nil; SlashCmdList.WATCHX("ports macro")')
check(ev('#MACROS') == 1 and ev('PICKED') == 1, "again: the same one picked up, not a second")
# unlocked: it moves
ex('NS.StartMove(); tick(0.2, 0.1)')
check(ev('WatchXPorts:IsShown() and WatchXPortsLabel and WatchXPortsLabel:IsShown()'), "unlocked: the button with its label, to place")
ex('click(WatchXPorts)')
check(not ev('menuShown()'), "unlocked: a click doesn't open it (you're moving it)")
ex('NS.StopMove(); tick(1, 0.25)')
check(ev('WatchXPorts:IsShown()') and not ev('WatchXPortsLabel:IsShown()'), "locked again: the button stays, no label")
# Forever's Scroll of Liminal Passage (mages): a row of its own – one per party member, the scroll used on them
ex(r'''
C_Container.GetContainerItemInfo = function(b, s) if b == 0 and s == 3 then return { itemID = 990001, iconFileID = 777, itemName = "Scroll of Liminal Passage", stackCount = 2 } end return nil end
C_Item.GetItemCount = function(id) if id == 990001 then return 2 end return 0 end
PARTY = { party1 = "Kari", party2 = "Ola" }
local oE, oN = UnitExists, UnitName
UnitExists = function(u) if PARTY[u] then return true end return oE(u) end
UnitName = function(u) if PARTY[u] then return PARTY[u] end return oN(u) end
function scrollCells()
    local out = {}
    for i = 1, 20 do
        local b = _G["WatchXPortsSpell" .. i]
        local ty = b and b:IsShown() and b:GetAttribute("type")
        if ty == "item" or ty == "macro" then out[#out + 1] = (b:GetAttribute("macrotext") or b:GetAttribute("item")) .. "@" .. tostring(b:GetAttribute("unit")) .. "=" .. b.town:GetText() end
    end
    return table.concat(out, ", ")
end
function reopen() if menuShown() then NS.TogglePorts() end tick(0.5, 0.25) NS.TogglePorts() end
''')
ex('KNOWN[53140] = true; KNOWN[3561] = true; KNOWN[10059] = true; fire("SPELLS_CHANGED"); tick(1, 0.25); reopen()')
check(ev('scrollCells()') == "/target party1\n/use item:990001@party1=Kari, /target party2\n/use item:990001@party2=Ola",
      "the scroll: one for each in your party, them as your target first (the scroll goes to your target): " + str(ev('scrollCells()')))
check("Scroll of Liminal Passage" in str(ev('WatchXPortsMenu.heads.scroll:GetText()')) and "×2" in str(ev('WatchXPortsMenu.heads.scroll:GetText()')), "its row: the scroll's name and how many")
check(ev('cells()') != "", "the teleports and portals still there: " + str(ev('cells()')))
check(ev('WatchXPortsMenu.find:IsShown()'), "under the scroll: Find someone there (Liminal.lua)")
ex('click(WatchXPortsMenu.find)')
check(ev('WatchXLiminal ~= nil and WatchXLiminal:IsShown()') and not ev('menuShown()'), "…it opens the Liminal Passage window, the list shut")
ex('WatchXLiminal:Hide()')
ex('PARTY = {}; reopen()')
check(ev("scrollCells()") == "item:990001@nil=|cff999999No party|r", "no party: the scroll alone (it says join one)")
ex('if menuShown() then NS.TogglePorts() end; KNOWN = {}; fire("SPELLS_CHANGED"); tick(1, 0.25)')
check(ev('WatchXPorts:IsShown()'), "no teleports learnt, but the scroll in your bags: the button")
# Sell portals: under the portals, one click starts selling, again stops; none without a portal, none with the seller off
ex('KNOWN[10059] = true; fire("SPELLS_CHANGED"); tick(1, 0.25); reopen()')
check(ev('WatchXPortsMenu.sell:IsShown()') and "Sell portals" in ev('WatchXPortsMenu.sell:GetText()'), "under the portals: Sell portals")
ex('click(WatchXPortsMenu.sell)')
check(ev('NS.Sell.on') is True and not ev('menuShown()'), "…a click: selling, the list shut")
ex('reopen()')
check("Selling" in ev('WatchXPortsMenu.sell:GetText()'), "…open again: Selling – stop: " + str(ev('WatchXPortsMenu.sell:GetText()')))
ex('click(WatchXPortsMenu.sell)')
check(ev('NS.Sell.on') is False, "…a click: stopped")
ex('NS.db.sellOn = false; reopen()')
check(not ev('WatchXPortsMenu.sell:IsShown()'), "the portal seller switched off: no button")
ex('NS.db.sellOn = nil; if menuShown() then NS.TogglePorts() end; KNOWN = {}; fire("SPELLS_CHANGED"); tick(1, 0.25); reopen()')
check(not ev('WatchXPortsMenu.sell:IsShown()'), "no portal learnt: no button")
ex('if menuShown() then NS.TogglePorts() end')
# …and a title button of the Enemies list, for a mage
ex('SHOWNMENU = nil; local o = NS.ShowMenu; NS.ShowMenu = function(a, t, items) SHOWNMENU = items end; NS.TitleBtnMenu(UIParent, 4); NS.ShowMenu = o')
ex('function hasSell() for _, it in ipairs(SHOWNMENU or {}) do if tostring(it[1]):find("Sell portals") then return it end end end')
check(ev('hasSell() ~= nil'), "the Enemies list's title buttons: Sell portals to pick (a mage)")
ex('hasSell()[2](); SPEC = NS.TitleBtnSpec(NS.TitleBtns()[4]); SPEC.run()')
check(ev('NS.TitleBtns()[4]') == "sell" and ev('NS.Sell.on') is True, "…picked: the button starts selling")
check("selling" in ev('SPEC.now()'), "…its tooltip says so: " + str(ev('SPEC.now()')))
ex('SPEC.run()')
# not a mage
ex('UnitClass = function() return "Warrior", "WARRIOR" end; CHATLINES = {}; SlashCmdList.WATCHX("ports")')
check(not ev('menuShown()') and "only for mages" in ev('table.concat(CHATLINES, " | ")'), "not a mage: nothing")
check(ev('NS.TitleBtns()[4]') == "none", "not a mage: no Sell portals title button")
ex('SHOWNMENU = nil; local o = NS.ShowMenu; NS.ShowMenu = function(a, t, items) SHOWNMENU = items end; NS.TitleBtnMenu(UIParent, 4); NS.ShowMenu = o')
check(ev('hasSell() == nil'), "…nor to pick")
ui = ui_source()
check('{ "Sell portals from the teleports list"' in ui and '"|cffffd100Sell portals|r in the teleports list' in ui, "What's new, the setup guide")
check("*Sell portals* in the teleports list" in open("../README.md", encoding="utf-8").read(), "README")
# your bags changing (loot, a potion drunk – all the time): the spellbook not read again for it
ex(r'''local uc = UnitClass; UnitClass = function() return "Mage", "MAGE" end
NASK = 0; local ip = IsPlayerSpell; IsPlayerSpell = function(id) NASK = NASK + 1 return ip(id) end
for i = 1, 5 do fire("BAG_UPDATE_DELAYED"); tick(0.6, 0.1) end
BAGASK = NASK; NASK = 0
fire("SPELLS_CHANGED"); tick(0.6, 0.1)
SPELLASK = NASK; IsPlayerSpell = ip; UnitClass = uc''')
check(ev('BAGASK') == 0 and ev('SPELLASK') > 0, "bags changing 5 times: your spells not read again (%s) – a new spell: read (%s)" % (ev('BAGASK'), ev('SPELLASK')))
check(not ev('#SAFEERRS > 0'), "no errors caught by WatchX either " + (str(ev('SAFEERRS[1]')) if ev('#SAFEERRS > 0') else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("ports:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
