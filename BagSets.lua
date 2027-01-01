-- WatchX – Gear sets in your bags. An item in one of your gear sets (the game's, Character > Equipment Manager) has
-- the set's icon on its bag slot ("+1" with it when it's in more), and the sets' names in its tooltip – wherever its
-- tooltip shows. At a vendor a right-click on one asks first – "Sell it? It's in your gear set pvp" – Sell: it's sold,
-- and you're told (the vendor's Buyback tab has it back).
-- A quest's items the same: what a quest in your log wants, and the game's own quest items, are asked about too.
-- And what you never sell (right-click in Sell, WatchX's auction house tab).
-- How the asking works: as the mouse comes over such an item at a vendor (out of a fight), a button of WatchX's sits
-- over it that takes the right-click; a left-click goes through to the bag (drag, move) – the scrolls' way. Dragged
-- onto the vendor it isn't asked about.
-- Light: the marks as a bag opens and as your bags change (not in a fight – the game hides your bags then); the sets
-- read once, again as they change.
local _, ns = ...
local B = {}
ns.BagSets = B

local weak = { __mode = "k" }
local function Plain(v)
    if v ~= nil and type(issecretvalue) == "function" then
        local ok, s = pcall(issecretvalue, v)
        if not ok or s then return nil end
    end
    return v
end
function B.On() return ns.db ~= nil and ns.db.bagSets ~= false end
function B.QuestOn() return ns.db ~= nil and ns.db.bagQuest ~= false end
function B.KeepOn() return ns.db ~= nil and type(ns.db.ahKeep) == "table" and next(ns.db.ahKeep) ~= nil end   -- (what you never sell: Prices.lua)
local function Say(msg) (ns.Print or print)(msg) end

-- an item ID -> the sets it's in (the game's order)
local byItem
function B.Map()
    if byItem then return byItem end
    byItem = {}
    local G = ns.Gear
    local ok, sets = pcall(function() return G and G.Sets and G.Sets() or {} end)
    for _, s in ipairs(ok and type(sets) == "table" and sets or {}) do
        local seen = {}
        for _, id in pairs(type(s.items) == "table" and s.items or {}) do
            if not seen[id] then
                seen[id] = true
                byItem[id] = byItem[id] or {}
                table.insert(byItem[id], s)
            end
        end
    end
    if G and G.Sets and not G.setCache then   -- (the game didn't say its sets yet – Gear keeps none then: nor is this kept)
        local m = byItem
        byItem = nil
        return m
    end
    return byItem
end
function B.SetsOf(itemID)
    if type(itemID) ~= "number" then return nil end
    return B.Map()[itemID]
end
function B.Names(list)
    local t = {}
    for _, s in ipairs(list or {}) do t[#t + 1] = s.name end
    return table.concat(t, ", ")
end
local function ItemAt(bag, slot)
    if not (C_Container and C_Container.GetContainerItemInfo) then return end
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if not ok or type(info) ~= "table" then return end
    return tonumber(Plain(info.itemID)), Plain(info.hyperlink)
end

-- why it's asked about before it's sold: the sets it's in; or a quest's: { need, title } (need 0: a quest item, no
-- quest in your log wants it). What a vendor doesn't buy: nil.
function B.Why(bag, slot)
    local id, link = ItemAt(bag, slot)
    if not id then return nil end
    local list = B.On() and B.SetsOf(id) or nil
    if list then return list end
    if not (ns.Prices and ns.Prices.Quest) then return nil end
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if not ok or type(info) ~= "table" or Plain(info.hasNoValue) == true then return nil end
    if ns.Prices.Kept(id) then return nil, { need = 0, keep = true } end
    if not B.QuestOn() then return nil end
    local need, title, kind = ns.Prices.Quest(id, type(link) == "string" and link:match("%[(.-)%]") or nil)
    if need > 0 or kind then return nil, { need = need, title = title } end
end

-- ---------------------------------------------------------------- the set's icon on its bag slot
local marks = setmetatable({}, weak)   -- the bag's item button -> our mark on it (a frame of ours, not a field of the game's)
local hooked = setmetatable({}, weak)
local function Mark(button)
    local m = marks[button]
    if m then return m end
    m = CreateFrame("Frame", nil, button)
    m:SetSize(15, 15)
    m:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
    m:SetFrameLevel((button:GetFrameLevel() or 1) + 2)
    local edge = m:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", m, "TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0, 0, 0, 0.9)
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetAllPoints()
    m.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    m.more = m:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    m.more:SetPoint("TOPRIGHT", m, "BOTTOMRIGHT", 2, 0)
    marks[button] = m
    return m
end
local function MarkButton(button, on)
    local bag = button.GetBagID and button:GetBagID()
    local slot = button.GetID and button:GetID()
    local list = on and type(bag) == "number" and type(slot) == "number" and B.SetsOf((ItemAt(bag, slot))) or nil
    if list then
        local m = Mark(button)
        m.icon:SetTexture(list[1].icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        m.more:SetText(#list > 1 and ("+" .. (#list - 1)) or "")
        m.sets = list
        m:Show()
    elseif marks[button] then
        marks[button]:Hide()
    end
end
local function MarkFrame(frame)
    if not (frame and frame.EnumerateValidItems and frame:IsShown()) or InCombatLockdown() then return end
    local on = B.On()
    for _, button in frame:EnumerateValidItems() do MarkButton(button, on) end
end
local function Hook(frame)
    if hooked[frame] then return end
    hooked[frame] = true
    frame:HookScript("OnShow", function(self) C_Timer.After(0, function() ns.Safe("gear sets in bags", MarkFrame, self) end) end)
    if frame.UpdateItems and hooksecurefunc then
        hooksecurefunc(frame, "UpdateItems", function(self) ns.Safe("gear sets in bags", MarkFrame, self) end)
    end
end
function B.MarkOf(button) return marks[button] end   -- (tests)
function B.MarkAll()
    if not ContainerFrameUtil_EnumerateContainerFrames then return end
    for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
        Hook(frame)
        MarkFrame(frame)
    end
    if not B.On() then for _, m in pairs(marks) do m:Hide() end end
end

-- ---------------------------------------------------------------- at a vendor: asked before it's sold
local guard
local function Vendor() return MerchantFrame ~= nil and MerchantFrame.IsShown ~= nil and MerchantFrame:IsShown() and true or false end

StaticPopupDialogs["WATCHX_SELL_SET_ITEM"] = {
    text = "Sell %s?\n\nIt's in your gear set: %s.",
    button1 = "Sell", button2 = CANCEL or "Cancel",
    OnAccept = function(_, d) ns.Safe("gear sets in bags", B.Sell, d) end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true, preferredIndex = 3,
}
StaticPopupDialogs["WATCHX_SELL_QUEST_ITEM"] = {
    text = "Sell %s?\n\n%s",
    button1 = "Sell", button2 = CANCEL or "Cancel",
    OnAccept = function(_, d) ns.Safe("quest items in bags", B.Sell, d) end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true, preferredIndex = 3,
}
function B.Ask(bag, slot)
    local id, link = ItemAt(bag, slot)
    local list, quest = B.Why(bag, slot)
    if not (list or quest) then return end
    if guard then guard:Hide() end
    if quest then
        local ok, have = pcall((C_Item and C_Item.GetItemCount) or GetItemCount, id)
        have = ok and tonumber(Plain(have)) or nil
        local why = quest.need > 0 and ("Your quest " .. (quest.title or "") .. " needs " .. quest.need .. (have and (", you have " .. have) or "") .. ".")
            or quest.keep and "You marked it: never sell."
            or "It's a quest item."
        B.asked = { bag = bag, slot = slot, id = id, link = link or ("item " .. id), quest = quest.title or "", need = quest.need, keep = quest.keep }
        StaticPopup_Show("WATCHX_SELL_QUEST_ITEM", B.asked.link, why, B.asked)
        return
    end
    local names = B.Names(list)
    local name = link or ("item " .. id)
    B.asked = { bag = bag, slot = slot, id = id, link = name, sets = names }
    StaticPopup_Show("WATCHX_SELL_SET_ITEM", name, names, B.asked)
end
function B.Sell(d)
    if type(d) ~= "table" then return end
    if not Vendor() then Say("The vendor's window is closed, so nothing was sold.") return end
    if ItemAt(d.bag, d.slot) ~= d.id then Say(d.link .. " has moved in your bags, so it wasn't sold.") return end
    if not (C_Container and C_Container.UseContainerItem) then return end
    C_Container.UseContainerItem(d.bag, d.slot)
    if d.quest then
        Say(("|cffff8040Sold %s.|r %s Changed your mind? The vendor's Buyback tab has it."):format(d.link,
            d.need > 0 and ("Your quest " .. d.quest .. " needs it.") or d.keep and "You had marked it: never sell." or "It was a quest item."))
        return
    end
    Say(("|cffff8040Sold %s.|r It was in your gear set %s. Changed your mind? The vendor's Buyback tab has it."):format(d.link, d.sets))
end

-- over that bag slot, in UIParent's coordinates (anchored to it, the bag's button would turn protected)
local function Cover(owner)
    local l, b, w, h
    if owner.GetScaledRect then l, b, w, h = owner:GetScaledRect() end
    if not (l and b and w and h) then
        local s = owner:GetEffectiveScale() or 1
        l, b, w, h = owner:GetLeft(), owner:GetBottom(), owner:GetWidth(), owner:GetHeight()
        if not (l and b and w and h) then return false end
        l, b, w, h = l * s, b * s, w * s, h * s
    end
    if w <= 0 or h <= 0 then return false end
    local u = UIParent:GetEffectiveScale() or 1
    guard:ClearAllPoints()
    guard:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l / u, b / u)
    guard:SetSize(w / u, h / u)
    return true
end
local function Build()
    guard = CreateFrame("Button", "WatchXSetSellGuard", UIParent)
    guard:SetFrameStrata("TOOLTIP")
    guard:RegisterForClicks("RightButtonUp")
    pcall(guard.SetPassThroughButtons, guard, "LeftButton")   -- (left: the bag's own – drag, move)
    guard:SetScript("OnClick", function(self, button)
        if button == "RightButton" and self.bag then ns.Safe("gear sets in bags", B.Ask, self.bag, self.slot) end
    end)
    guard:SetScript("OnEnter", function(self)
        if not self.bag then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetBagItem(self.bag, self.slot)
    end)
    guard:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        self:Hide()
        self.bag, self.slot = nil, nil
    end)
    guard:Hide()
end
-- the mouse over a bag slot (its tooltip says which): an item in a set, at a vendor – the guard over it
local function Hover(tip, bag, slot)
    if tip ~= GameTooltip or not (B.On() or B.QuestOn() or B.KeepOn()) or not Vendor() or InCombatLockdown() then return end
    local owner = tip:GetOwner()
    if guard and owner == guard then return end
    if owner and owner.wxOwnTip then return end   -- (a row of WatchX's own showing that item: its right-click is its own)
    if not (owner and type(bag) == "number" and type(slot) == "number") then return end
    local list, quest = B.Why(bag, slot)
    if not (list or quest) then return end
    if not guard then Build() end
    if not guard.SetPassThroughButtons then return end   -- (no way to let a left-click through: not asked – told after)
    if not Cover(owner) then return end
    guard.bag, guard.slot = bag, slot
    guard:Show()
end
function B.Guard() return guard end   -- (tests)

-- the tooltip: the sets it's in (any item's tooltip); at a vendor, that it asks first
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip, data)
        ns.Safe("gear sets in bags", function()
            if not (B.On() or B.QuestOn() or B.KeepOn()) or (tip ~= GameTooltip and tip ~= ItemRefTooltip) then return end
            local id = type(data) == "table" and tonumber(Plain(data.id)) or nil
            local list = B.On() and B.SetsOf(id) or nil
            if not list and not (tip == GameTooltip and (B.QuestOn() or B.KeepOn()) and Vendor()) then return end
            -- (a bag that shows the item another way: the slot from the button under it)
            local owner = tip == GameTooltip and tip.GetOwner and tip:GetOwner()
            if owner and owner ~= guard and owner.GetBagID and owner.GetID then
                local bag, slot = owner:GetBagID(), owner:GetID()
                if type(bag) == "number" and type(slot) == "number" and bag >= 0 and bag <= 5 then Hover(tip, bag, slot) end
            end
            if list then tip:AddLine("Gear set: " .. B.Names(list), 0.45, 0.8, 1) end
            if tip == GameTooltip and Vendor() and guard and guard:IsShown() and tip:GetOwner() == guard then
                tip:AddLine("Right-click: asks before it's sold", 1, 0.55, 0.25)
            elseif not list then return end
            tip:Show()
        end)
    end)
end
if GameTooltip and hooksecurefunc then
    hooksecurefunc(GameTooltip, "SetBagItem", function(tip, bag, slot) ns.Safe("gear sets in bags", Hover, tip, bag, slot) end)
end

function B.Set(v)
    if ns.db then ns.db.bagSets = v end
    if not v and guard then guard:Hide() end
    ns.Safe("gear sets in bags", B.MarkAll)
end

function B.SetQuest(v)
    if ns.db then ns.db.bagQuest = v end
    if not v and guard then guard:Hide() end
end

-- ---------------------------------------------------------------- at a vendor: what's worth selling to it
-- A button at the top of the vendor's window, with how many things in your bags a vendor is the place for: junk, what
-- the auction house pays less for, gear that's bound to you, gear with no price there. It opens a list over the vendor's
-- goods: only the junk is ticked, a click ticks the rest, right-click: never sell this (db.ahKeep, as in Prices.lua).
-- Never in it: your gear sets, quest items, what you never sell, food that gives XP. Twelve at most in one go: that's
-- what Buyback holds. db.vendorList = false: off.
local V = { ticks = {}, top = 0 }
B.Vendor = V
local VROWS, VROWH, FULLBACK = 9, 30, 12
function V.On() return ns.db ~= nil and ns.db.vendorList ~= false end
function V.List()
    local P, J, by, out = ns.Prices, ns.Journal, {}, {}
    if not (P and P.Kept and J and C_Container and C_Container.GetContainerItemInfo) then return out end
    for bag = 0, tonumber(NUM_TOTAL_EQUIPPED_BAG_SLOTS) or 5 do
        local okn, slots = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, okn and tonumber(Plain(slots)) or 0 do
            local ok, i = pcall(C_Container.GetContainerItemInfo, bag, slot)
            local id = ok and type(i) == "table" and tonumber(Plain(i.itemID)) or nil
            local link = id and Plain(i.hyperlink)
            if id and type(link) == "string" and Plain(i.hasNoValue) ~= true then
                local key = (link:match("item:[%-%d:]+") or tostring(id)) .. (Plain(i.isBound) and "b" or "")
                local x = by[key]
                if x == nil then
                    x = false
                    local each, name = J.SellPrice(id) or 0, link:match("%[(.-)%]")
                    local need, _, quest = P.Quest(id, name)
                    if each > 0 and not P.Kept(id) and not B.SetsOf(id) and need == 0 and not quest and not P.XPFood(id) then
                        local okc, _, _, _, _, _, class = pcall((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, id)
                        class = okc and tonumber(Plain(class)) or -1
                        local gear, bound = class == 2 or class == 4, Plain(i.isBound) and true or false
                        local q = tonumber(Plain(i.quality)) or J.Quality(id) or 1
                        local ah = not bound and P.Get(id) or nil
                        local best = P.Best(each, ah)
                        local why = best ~= "ah" and (q == 0 and "junk" or best == "vendor" and "the auction house pays less"
                            or bound and gear and "bound to you" or not bound and gear and "no price on the auction house") or nil
                        if why then
                            x = { key = key, id = id, name = name or ("Item " .. id), hex = J.QualityHex(q), icon = Plain(i.iconFileID), each = each, junk = q == 0, why = why, count = 0, at = {} }
                            out[#out + 1] = x
                        end
                    end
                    by[key] = x
                end
                if x then
                    x.count = x.count + (tonumber(Plain(i.stackCount)) or 1)
                    x.at[#x.at + 1] = { bag = bag, slot = slot, id = id, link = link, n = tonumber(Plain(i.stackCount)) or 1 }
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.junk ~= b.junk then return a.junk end
        local x, y = a.each * a.count, b.each * b.count
        if x ~= y then return x > y end
        return a.key < b.key
    end)
    return out
end
function V.Ticked(x)
    local t = V.ticks[x.key]
    if t == nil then return x.junk end
    return t
end
-- what's ticked, slot by slot; how many slots, and what the first twelve bring
local function Picked()
    local out, sum = {}, 0
    for _, x in ipairs(V.list or {}) do
        if V.Ticked(x) then
            for _, a in ipairs(x.at) do
                out[#out + 1] = a
                a.money = x.each * a.n
                if #out <= FULLBACK then sum = sum + a.money end
            end
        end
    end
    return out, sum
end
local function VText(f, font, justify)
    local t = f:CreateFontString(nil, "OVERLAY")
    t:SetFontObject(ns.FontObj(font)); t:SetJustifyH(justify or "LEFT"); t:SetWordWrap(false)
    return t
end
function V.Keep(id, on)
    if type(ns.db.ahKeep) ~= "table" then ns.db.ahKeep = {} end
    ns.db.ahKeep[id] = on or nil
end
function V.Paint()
    local p = V.panel
    if not (p and p:IsShown()) then return end
    local list = V.list or {}
    V.top = math.max(0, math.min(V.top, #list - VROWS))
    for i, r in ipairs(p.rows) do
        local x = list[i + V.top]
        r.x = x
        r:SetShown(x ~= nil)
        if x then
            r.box:SetChecked(V.Ticked(x))
            r.icon:SetTexture(x.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.name:SetText((x.hex or "") .. x.name .. "|r" .. (x.count > 1 and (" |cffaaaaaax" .. x.count .. "|r") or ""))
            r.why:SetText(x.why)
            r.money:SetText(ns.Money(x.each * x.count))
        end
    end
    p.head:SetText(V.kept and ("|cff40ff40Never sold:|r " .. V.kept.name) or #list > VROWS and ((V.top + 1) .. "-" .. math.min(#list, V.top + VROWS) .. " of " .. #list .. ", scroll for more") or "What a vendor is the place for")
    p.undo:SetShown(V.kept ~= nil)
    p.empty:SetText(#list == 0 and "Nothing in your bags to sell here." or "")
    local all = #list > 0
    for _, x in ipairs(list) do if not V.Ticked(x) then all = false break end end
    p.all.on = all
    p.all:SetText(all and "Tick none" or "Tick all")
    local slots, sum = Picked()
    local n = math.min(#slots, FULLBACK)
    p.sell:SetText(V.busy and "Selling…" or n == 0 and "Nothing ticked" or ("Sell " .. n .. (#slots > n and (" of " .. #slots) or "") .. " for " .. ns.Money(sum)))
    if n > 0 and not V.busy then p.sell:Enable() else p.sell:Disable() end
end
function V.Sell()
    if V.busy or not Vendor() then return end
    local slots = Picked()
    if #slots == 0 then return end
    V.busy = true
    V.Paint()
    local n, tried = math.min(#slots, FULLBACK), {}
    local function Same(a)
        local id, link = ItemAt(a.bag, a.slot)
        return id == a.id and link == a.link
    end
    local function Done()
        V.busy = nil
        local sold, sum = 0, 0
        for _, a in ipairs(tried) do if not Same(a) then sold = sold + 1; sum = sum + a.money end end
        if sold > 0 then Say(("|cff40ff40Sold %d for|r %s. Changed your mind? The vendor's Buyback tab has them."):format(sold, ns.Money(sum))) end
        if sold < n then Say((n - sold) .. " not sold: moved in your bags, or the vendor didn't take them.") end
        V.Refresh()
    end
    local function Next(i)
        if i > n or not Vendor() then C_Timer.After(0.6, function() ns.Safe("vendor list", Done) end) return end   -- (never without the vendor's window: it'd be used, not sold)
        local a = slots[i]
        local ok, info = pcall(C_Container.GetContainerItemInfo, a.bag, a.slot)
        if Same(a) and ok and type(info) == "table" and not Plain(info.isLocked) then
            tried[#tried + 1] = a
            C_Container.UseContainerItem(a.bag, a.slot)
        end
        C_Timer.After(0.15, function() ns.Safe("vendor list", Next, i + 1) end)
    end
    Next(1)
end
local function VRow(p, i)
    local r = CreateFrame("Button", nil, p)
    r:SetHeight(VROWH - 2)
    r:SetPoint("TOPLEFT", 6, -26 - (i - 1) * VROWH); r:SetPoint("RIGHT", p, "RIGHT", -6, 0)
    if i % 2 == 1 then local bg = r:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(1, 1, 1, 0.04) end
    local hl = r:CreateTexture(nil, "HIGHLIGHT"); hl:SetAllPoints(); hl:SetColorTexture(1, 1, 1, 0.07)
    r.box = ns.CheckBox(r); r.box:SetPoint("LEFT", 0, 0); r.box:EnableMouse(false)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(22, 22); r.icon:SetPoint("LEFT", 26, 0)
    r.money = VText(r, "GameFontHighlightSmall", "RIGHT"); r.money:SetPoint("RIGHT", -4, 0)
    r.name = VText(r, "GameFontHighlightSmall"); r.name:SetPoint("TOPLEFT", 54, -2); r.name:SetPoint("RIGHT", r.money, "LEFT", -6, 0)
    r.why = VText(r, "GameFontDisableSmall"); r.why:SetPoint("BOTTOMLEFT", 54, 2)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnClick", function(self, button)
        local x = self.x
        if not x or V.busy then return end
        ns.Safe("vendor list", function()
            if button == "RightButton" then
                V.Keep(x.id, true)
                V.kept = { id = x.id, name = x.name }
                local k = V.kept
                C_Timer.After(8, function() if V.kept == k then V.kept = nil; ns.Safe("vendor list", V.Paint) end end)
                GameTooltip:Hide()
                V.Refresh()
            else
                V.ticks[x.key] = not V.Ticked(x)
                V.Paint()
            end
        end)
    end)
    r:SetScript("OnEnter", function(self)
        local a = self.x and self.x.at[1]
        if not a then return end
        self.wxOwnTip = true   -- (not a bag slot: the sell guard and the scroll button stay off it – Scrolls.lua)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not pcall(GameTooltip.SetBagItem, GameTooltip, a.bag, a.slot) then GameTooltip:SetText(self.x.name) end
        GameTooltip:AddLine("|cffffd100Click:|r tick it  |cffffd100Right-click:|r never sell this", 1, 1, 1)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    return r
end
local function VBuild()
    local K, F = ns.Kit, MerchantFrame
    V.button = K.Button(F, "", 190, 22, function()
        ns.Safe("vendor list", function()
            V.panel:SetShown(not V.panel:IsShown())
            V.top = 0
            V.Refresh()
        end)
    end)
    V.button:SetPoint("TOPLEFT", F, "TOPLEFT", 62, -33)
    V.button:SetFrameLevel((F:GetFrameLevel() or 0) + 60)
    local p = CreateFrame("Frame", nil, F)
    p:SetPoint("TOPLEFT", 6, -60); p:SetPoint("BOTTOMRIGHT", -6, 28)
    p:SetFrameLevel((F:GetFrameLevel() or 0) + 50)
    p:EnableMouse(true); p:EnableMouseWheel(true)
    local bg = p:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.12, 0.12, 0.12, 1)
    p.head = VText(p, "GameFontDisableSmall"); p.head:SetPoint("TOPLEFT", 8, -8); p.head:SetPoint("RIGHT", p, "RIGHT", -66, 0)
    p.undo = K.Button(p, "Undo", 54, 18, function()
        ns.Safe("vendor list", function()
            if V.kept then V.Keep(V.kept.id, nil); V.kept = nil; V.Refresh() end
        end)
    end)
    p.undo:SetPoint("TOPRIGHT", -6, -4)
    p.empty = VText(p, "GameFontDisable", "CENTER"); p.empty:SetPoint("CENTER", 0, 20)
    p.rows = {}
    for i = 1, VROWS do p.rows[i] = VRow(p, i) end
    p:SetScript("OnMouseWheel", function(_, d) V.top = V.top - d * 2; ns.Safe("vendor list", V.Paint) end)
    p.all = K.Button(p, "Tick all", 84, 24, function(self)
        if V.busy then return end
        local on = not p.all.on
        for _, x in ipairs(V.list or {}) do V.ticks[x.key] = on end
        ns.Safe("vendor list", V.Paint)
    end)
    p.all:SetPoint("BOTTOMLEFT", 6, 6)
    p.sell = K.Button(p, "", 180, 24, function() ns.Safe("vendor list", V.Sell) end)
    p.sell:SetPoint("BOTTOMLEFT", p.all, "BOTTOMRIGHT", 6, 0); p.sell:SetPoint("RIGHT", p, "RIGHT", -6, 0)
    p:Hide()
    V.panel = p
end
function V.Refresh()
    if V.busy or not Vendor() then return end
    if not V.On() then
        if V.button then V.button:Hide(); V.panel:Hide() end
        return
    end
    if not V.button then VBuild() end
    V.list = V.List()
    local sum = 0
    for _, x in ipairs(V.list) do sum = sum + x.each * x.count end
    V.button:SetShown(#V.list > 0 or V.panel:IsShown())
    V.button:SetText(V.panel:IsShown() and "Back to the vendor" or ("To vendor: " .. #V.list .. "  " .. ns.Money(sum)))
    V.Paint()
end
function V.Set(v)
    if ns.db then ns.db.vendorList = v end
    ns.Safe("vendor list", V.Refresh)
end
function V.Event(e)
    if e == "MERCHANT_CLOSED" then
        V.ticks, V.top, V.kept = {}, 0, nil
        if V.panel then V.panel:Hide() end
    elseif e == "MERCHANT_SHOW" then
        V.busy = nil
        -- (its window opens on the same event; what an item brings may come a little later)
        for _, t in ipairs({ 0, 1 }) do C_Timer.After(t, function() ns.Safe("vendor list", V.Refresh) end) end
    elseif e == "BAG_UPDATE_DELAYED" then V.Refresh() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "EQUIPMENT_SETS_CHANGED", "PLAYER_REGEN_ENABLED", "MERCHANT_SHOW", "MERCHANT_CLOSED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
    ns.Safe("vendor list", V.Event, e)
    if e == "MERCHANT_SHOW" then return end
    if e == "MERCHANT_CLOSED" then
        if guard and guard:IsShown() and not InCombatLockdown() then guard:Hide() end
        return
    end
    if e == "EQUIPMENT_SETS_CHANGED" then
        byItem = nil
        if ns.Gear then ns.Gear.setCache = nil end
    end
    if e == "BAG_UPDATE_DELAYED" and guard and guard:IsShown() and not InCombatLockdown() then guard:Hide() end
    ns.Safe("gear sets in bags", B.MarkAll)
end)
