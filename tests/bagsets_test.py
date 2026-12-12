# Gear sets in your bags: an item in one of your gear sets has the set's icon on its bag slot (+1 when it's in more)
# and the sets' names in its tooltip. At a vendor a right-click on one asks first (WatchX's button over it takes the
# right-click, a left-click goes through to the bag); Sell: sold, and you're told; it moved meanwhile: not sold. Not
# at a vendor, not an item in a set, not in a fight: no asking. A set changed: the marks with it. Off: none.
import sys
from harness import load, errors

STUBS = r'''
function hooksecurefunc(a, b, c)
    local t, k, fn = a, b, c
    if type(a) == "string" then t, k, fn = _G, a, b end
    local orig = type(t) == "table" and t[k]
    if type(orig) ~= "function" then return end
    t[k] = function(...) local r = { orig(...) }; fn(...); return unpack(r) end
end
function methods:SetPassThroughButtons(...) self.__pass = { ... } end
function methods:RegisterForClicks(...) self.__clicks = { ... } end
-- your sets: pvp (a trinket, a ring), pve-dung (the same ring, a helm)
SETS = { [1] = { "pvp", 1111, { [13] = 501, [11] = 502 } }, [2] = { "pve-dung", 2222, { [11] = 502, [1] = 503 } } }
C_EquipmentSet = {
    GetEquipmentSetIDs = function() local t = {} for id in pairs(SETS) do t[#t + 1] = id end table.sort(t) return t end,
    GetEquipmentSetInfo = function(id) local s = SETS[id] return s[1], s[2], id end,
    GetItemIDs = function(id) return SETS[id][3] end,
    GetIgnoredSlots = function() return {} end,
}
-- your bags: slot 1 the trinket, 2 the ring, 3 the helm, 4 linen cloth
BAG = { [1] = { 501, "[Pvp Trinket]" }, [2] = { 502, "[Band]" }, [3] = { 503, "[Helm]" }, [4] = { 2589, "[Linen Cloth]" } }
C_Container.GetContainerItemInfo = function(bag, slot) local i = bag == 0 and BAG[slot] if i then return { itemID = i[1], hyperlink = i[2] } end end
SOLD = {}
C_Container.UseContainerItem = function(bag, slot) SOLD[#SOLD + 1] = bag .. ":" .. slot end
-- the game's bag window, its buttons
ContainerFrameCombinedBags = CreateFrame("Frame", "ContainerFrameCombinedBags", UIParent)
BUTTONS = {}
for i = 1, 4 do
    local b = CreateFrame("Button", nil, ContainerFrameCombinedBags); b.slot = i
    b.GetBagID = function() return 0 end; b.GetID = function(self) return self.slot end
    b.GetLeft = function() return 400 + i * 40 end; b.GetBottom = function() return 300 end; b:SetSize(37, 37)
    BUTTONS[i] = b
end
function ContainerFrameCombinedBags:EnumerateValidItems() local i = 0 return function() i = i + 1 if BUTTONS[i] then return i, BUTTONS[i] end end end
function ContainerFrameCombinedBags:UpdateItems() end
function ContainerFrameUtil_EnumerateContainerFrames() local done return function() if not done then done = true return 1, ContainerFrameCombinedBags end end end
-- the tooltip: the bag's own way, and the game's item tooltips
LINES = {}
GameTooltip.SetOwner = function(self, o) self.__owner = o end
GameTooltip.GetOwner = function(self) return self.__owner end
GameTooltip.SetBagItem = function(self, bag, slot) end
GameTooltip.AddLine = function(self, t) LINES[#LINES + 1] = t end
Enum = Enum or {}; Enum.TooltipDataType = { Item = 0 }
CALLS = {}
TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) CALLS[#CALLS + 1] = fn end }
function POSTCALL(tip, data) for _, fn in ipairs(CALLS) do fn(tip, data) end end
MerchantFrame = CreateFrame("Frame", "MerchantFrame", UIParent); MerchantFrame:Hide()
POPUP = nil
function StaticPopup_Show(which, a1, a2, data) POPUP = { which = which, a1 = a1, a2 = a2, data = data } end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function hover(i) LINES = {}; GameTooltip:SetOwner(BUTTONS[i]); GameTooltip:SetBagItem(0, i); POSTCALL(GameTooltip, { id = BAG[i][1] }) end
function mark(i) local m = NS.BagSets.MarkOf(BUTTONS[i]) return m and m:IsShown() and m or nil end
function guarded() local g = NS.BagSets.Guard() return g and g:IsShown() and g.slot or nil end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
function line(s) for _, l in ipairs(LINES) do if tostring(l):find(s, 1, true) then return true end end return false end
''')

# 1) the bag opened: the set's icon on its items, +1 on one in two sets; nothing on the cloth
ex('ContainerFrameCombinedBags:Hide(); ContainerFrameCombinedBags:Show(); tick(0.1, 0.05)')
check(ev('mark(1) and mark(1).icon:GetTexture()') == 1111 and ev('mark(1).more:GetText()') == "", "the bag: the pvp trinket – pvp's icon on it")
check(ev('mark(2) and mark(2).icon:GetTexture()') == 1111 and ev('mark(2).more:GetText()') == "+1", "…the ring in both: the first set's icon, +1")
check(ev('mark(3) and mark(3).icon:GetTexture()') == 2222, "…the helm: pve-dung's icon")
check(ev('mark(4)') is None, "…the cloth: nothing")

# 2) its tooltip: the sets it's in; no vendor: no asking
ex('hover(2)')
check(ev('line("Gear set: pvp, pve-dung")'), "the tooltip: Gear set: pvp, pve-dung")
check(ev('guarded()') is None, "…no vendor: nothing over it")

# 3) at a vendor: the guard over it – right-click only, a left-click through to the bag
ex('MerchantFrame:Show(); hover(1)')
check(ev('guarded()') == 1, "at a vendor: WatchX's button over the trinket")
check(list(ev('NS.BagSets.Guard().__pass').values()) == ["LeftButton"] and list(ev('NS.BagSets.Guard().__clicks').values()) == ["RightButtonUp"],
      "…it takes the right-click; a left-click goes through to the bag (drag, move)")
ex('local g = NS.BagSets.Guard(); LINES = {}; g:GetScript("OnEnter")(g); POSTCALL(GameTooltip, { id = 501 })')
check(ev('line("asks before it\'s sold")'), "…its tooltip says it asks first")

# 4) right-click: asked, nothing sold yet; Sell: sold, and told
ex('local g = NS.BagSets.Guard(); g:GetScript("OnClick")(g, "RightButton")')
check(ev('POPUP and POPUP.which') == "WATCHX_SELL_SET_ITEM" and ev('POPUP.a1') == "[Pvp Trinket]" and ev('POPUP.a2') == "pvp" and len(ev('SOLD')) == 0,
      "right-click: asked – Sell [Pvp Trinket]? It's in your gear set: pvp – nothing sold yet")
check(ev('StaticPopupDialogs.WATCHX_SELL_SET_ITEM.button1') == "Sell" and ev('StaticPopupDialogs.WATCHX_SELL_SET_ITEM.showAlert') == True, "…a warning, Sell or Cancel")
ex('CHATLINES = {}; StaticPopupDialogs.WATCHX_SELL_SET_ITEM.OnAccept(nil, POPUP.data)')
check(list(ev('SOLD').values()) == ["0:1"] and ev('said("Sold [Pvp Trinket]")') and ev('said("Buyback")'), "Sell: sold – and told (the Buyback tab has it)")

# 5) moved meanwhile: not sold; the vendor gone: not sold
ex('hover(3); local g = NS.BagSets.Guard(); g:GetScript("OnClick")(g, "RightButton"); BAG[3], BAG[5] = BAG[4], BAG[3]; CHATLINES = {}; StaticPopupDialogs.WATCHX_SELL_SET_ITEM.OnAccept(nil, POPUP.data)')
check(len(ev('SOLD')) == 1 and ev('said("has moved")'), "it moved before Sell: not sold (the cloth there now safe)")
ex('BAG[3], BAG[5] = BAG[5], nil; hover(3); local g = NS.BagSets.Guard(); g:GetScript("OnClick")(g, "RightButton"); MerchantFrame:Hide(); CHATLINES = {}; StaticPopupDialogs.WATCHX_SELL_SET_ITEM.OnAccept(nil, POPUP.data)')
check(len(ev('SOLD')) == 1 and ev('said("vendor\'s window is closed")'), "the vendor gone before Sell: not sold")

# 6) the cloth at a vendor, or in a fight: no asking
ex('MerchantFrame:Show(); NS.BagSets.Guard():Hide(); hover(4)')
check(ev('guarded()') is None, "an item in no set: nothing over it")
ex('COMBAT = true; hover(2); COMBAT = false')
check(ev('guarded()') is None, "in a fight: nothing over it")
ex('MerchantFrame:Hide(); fire("MERCHANT_CLOSED")')

# 7) a set changed: the marks with it
ex('SETS[1][3] = { [13] = 501 }; fire("EQUIPMENT_SETS_CHANGED"); tick(0.1, 0.05)')
check(ev('mark(2) and mark(2).icon:GetTexture()') == 2222 and ev('mark(2).more:GetText()') == "", "the ring taken out of pvp: pve-dung's icon alone")

# 8) off: no marks, no line
ex('NS.BagSets.Set(false); hover(1)')
check(ev('mark(1)') is None and ev('mark(3)') is None and not ev('line("Gear set")'), "off: no marks, no line in the tooltip")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("gear sets in bags:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
