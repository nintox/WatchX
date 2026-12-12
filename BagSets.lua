-- WatchX – Gear sets in your bags. An item in one of your gear sets (the game's, Character > Equipment Manager) has
-- the set's icon on its bag slot ("+1" with it when it's in more), and the sets' names in its tooltip – wherever its
-- tooltip shows. At a vendor a right-click on one asks first – "Sell it? It's in your gear set pvp" – Sell: it's sold,
-- and you're told (the vendor's Buyback tab has it back).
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
function B.Ask(bag, slot)
    local id, link = ItemAt(bag, slot)
    local list = B.SetsOf(id)
    if not list then return end
    if guard then guard:Hide() end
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
    if tip ~= GameTooltip or not B.On() or not Vendor() or InCombatLockdown() then return end
    local owner = tip:GetOwner()
    if guard and owner == guard then return end
    if not (owner and type(bag) == "number" and type(slot) == "number") then return end
    if not B.SetsOf((ItemAt(bag, slot))) then return end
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
            if not B.On() or (tip ~= GameTooltip and tip ~= ItemRefTooltip) then return end
            local id = type(data) == "table" and tonumber(Plain(data.id)) or nil
            local list = B.SetsOf(id)
            if not list then return end
            -- (a bag that shows the item another way: the slot from the button under it)
            local owner = tip == GameTooltip and tip.GetOwner and tip:GetOwner()
            if owner and owner ~= guard and owner.GetBagID and owner.GetID then
                local bag, slot = owner:GetBagID(), owner:GetID()
                if type(bag) == "number" and type(slot) == "number" and bag >= 0 and bag <= 5 then Hover(tip, bag, slot) end
            end
            tip:AddLine("Gear set: " .. B.Names(list), 0.45, 0.8, 1)
            if tip == GameTooltip and Vendor() and guard and guard:IsShown() and tip:GetOwner() == guard then
                tip:AddLine("Right-click: asks before it's sold", 1, 0.55, 0.25)
            end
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

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "BAG_UPDATE_DELAYED", "EQUIPMENT_SETS_CHANGED", "PLAYER_REGEN_ENABLED", "MERCHANT_CLOSED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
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
