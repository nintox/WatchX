-- WatchX – One bag: every bag in one window of WatchX's, in parts with a line and a count over each – your backpack
-- and bags, the reagent bag, the key ring ("By bag"), or what the things are, whichever bag they lie in ("By kind").
-- On each: a frame in the colour of its kind (gear, consumable, reagent, quest, key, junk) and, on gear, its item
-- level in its quality's colour. The buttons are the game's own (its bag button, on a frame that carries the bag's
-- number): a click, a drag, a tooltip and a use in a fight are the game's. They can't be made, moved, shown or hidden
-- in a fight, so the window is laid out before one and after it – in a fight it shows what it held when it began.
-- Off (as it comes): the game's own bags. On: those hang on a frame never shown, and B, the bag buttons, a vendor
-- and the mail open this one. Dragged by its ground, out of a fight; it opens there from then on.

local _, ns = ...
local K = ns.Kit
local Plain = ns.Plain
local db = function() return ns.db end

local B = {}
ns.Bags = B

local SIZE, GAP, COLS, PAD = 37, 5, 10, 16
local WIDTH = PAD * 2 + COLS * SIZE + (COLS - 1) * GAP
local BI = Enum and Enum.BagIndex or {}
local BAGS = { 0, 1, 2, 3, 4 }
local REAGENT = BI.ReagentBag
local KEYS = BI.Keyring or KEYRING_CONTAINER
local IC = Enum and Enum.ItemClass or {}
local CLASS = { cons = IC.Consumable or 0, weapon = IC.Weapon or 2, armor = IC.Armor or 4, reagent = IC.Reagent or 5,
    trade = IC.Tradegoods or 7, quest = IC.Questitem or 12, key = IC.Key or 13 }
local COLOR = { gear = { 0.29, 0.64, 1 }, cons = { 0.37, 0.83, 0.54 }, reag = { 0.88, 0.64, 0.24 },
    quest = { 0.95, 0.89, 0.35 }, key = { 0.77, 0.77, 0.82 }, junk = { 0.47, 0.47, 0.5 } }
local KINDS = { { "gear", "Gear" }, { "cons", "Consumables" }, { "reag", "Reagents" }, { "quest", "Quest" },
    { "key", "Keys" }, { "junk", "Junk" }, { "other", "Other" } }
local LEGEND = { { "gear", "Gear" }, { "cons", "Consumable" }, { "reag", "Reagent" }, { "quest", "Quest" },
    { "key", "Key" }, { "junk", "Junk" } }
local OTHERS = { "Baganator", "Bagnon", "AdiBags", "ArkInventory", "BetterBags", "Sorted", "Inventorian", "LiteBag", "OneBag3" }

local win
local hidden = CreateFrame("Frame")
hidden:Hide()

local function Loaded(name)
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if type(f) ~= "function" then return false end
    local ok, v = pcall(f, name)
    return ok and v == true
end
-- another bag addon loaded (its name), or nil: the bags are left to it
function B.Other()
    for _, n in ipairs(OTHERS) do if Loaded(n) then return n end end
    return nil
end
local function On() return db() ~= nil and db().bagOne == true and not B.Other() end
B.On = On
local function View() return db() and db().bagOneView == "kind" and "kind" or "bag" end

-- ---------------------------------------------------------------- the game's own bags: away while this is on
local GAME = { "ContainerFrameCombinedBags" }
for i = 1, 13 do GAME[#GAME + 1] = "ContainerFrame" .. i end
B.parents = {}
function B.HideGame(on)
    if InCombatLockdown() then B.hideLater = true return end
    B.hideLater = nil
    for _, n in ipairs(GAME) do
        local f = _G[n]
        if type(f) == "table" and f.SetParent and f.GetParent then
            if on then
                if B.parents[n] == nil then B.parents[n] = f:GetParent() or UIParent end
                pcall(f.SetParent, f, hidden)
            elseif B.parents[n] then
                pcall(f.SetParent, f, B.parents[n])
                B.parents[n] = nil
            end
        end
    end
end

-- ---------------------------------------------------------------- what a thing is
local function Slots(bag)
    if bag == nil or not (C_Container and C_Container.GetContainerNumSlots) then return 0 end
    local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
    n = ok and tonumber(Plain(n)) or 0
    return n
end
local function Info(bag, slot)
    if not (C_Container and C_Container.GetContainerItemInfo) then return nil end
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if ok and type(info) == "table" then return info end
    return nil
end
local function ClassOf(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(f) ~= "function" or not id then return nil end
    local ok, _, _, _, _, _, class = pcall(f, id)
    return ok and tonumber(Plain(class)) or nil
end
local function QuestOf(bag, slot)
    if not (C_Container and C_Container.GetContainerItemQuestInfo) then return nil end
    local ok, q = pcall(C_Container.GetContainerItemQuestInfo, bag, slot)
    if ok and type(q) == "table" then return q end
    return nil
end
local function KindOf(bag, id, quality, q)
    local class = ClassOf(id)
    if q and (Plain(q.isQuestItem) == true or Plain(q.questID) ~= nil) or class == CLASS.quest then return "quest" end
    if bag == KEYS or class == CLASS.key then return "key" end
    if quality == 0 then return "junk" end
    if class == CLASS.weapon or class == CLASS.armor then return "gear" end
    if class == CLASS.cons then return "cons" end
    if class == CLASS.trade or class == CLASS.reagent then return "reag" end
    return "other"
end
local function LevelOf(link)
    if type(link) ~= "string" then return nil end
    local f = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
    if type(f) == "function" then
        local ok, v = pcall(f, link)
        v = ok and tonumber(Plain(v)) or nil
        if v and v > 1 then return v end
    end
    local g = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(g) == "function" then
        local ok, _, _, _, v = pcall(g, link)
        v = ok and tonumber(Plain(v)) or nil
        if v and v > 1 then return v end
    end
    return nil
end

-- ---------------------------------------------------------------- the buttons
B.idx, B.btn = {}, {}
local function Dress(b)
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, -2)
    bg:SetAllPoints()
    bg:SetColorTexture(0.11, 0.11, 0.14, 1)
    local e = {}
    for i = 1, 4 do
        e[i] = b:CreateTexture(nil, "OVERLAY", nil, 6)
        e[i]:SetColorTexture(1, 1, 1, 1)
    end
    e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(2)
    e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(2)
    e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(2)
    e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(2)
    local lvl = b:CreateFontString(nil, "OVERLAY")
    ns.Font(lvl, "bold", 11)
    lvl.wxFont = true
    lvl:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
    b.wxEdges, b.wxLvl = e, lvl
end
local function Edge(b, c)
    for i = 1, 4 do
        if c then b.wxEdges[i]:SetVertexColor(c[1], c[2], c[3], 1); b.wxEdges[i]:Show() else b.wxEdges[i]:Hide() end
    end
end
-- the button of this slot, made if there is none (never in a fight)
local function ButtonOf(bag, slot)
    local row = B.btn[bag]
    if not row then row = {}; B.btn[bag] = row end
    if row[slot] then return row[slot] end
    if InCombatLockdown() then return nil end
    local idx = B.idx[bag]
    if not idx then
        idx = CreateFrame("Frame", nil, win)
        idx:SetSize(1, 1)
        idx:SetPoint("TOPLEFT", win, "TOPLEFT", 0, 0)
        idx:SetID(bag)
        B.idx[bag] = idx
    end
    local name = "WatchXBagsItem" .. (bag < 0 and "K" or tostring(bag)) .. "_" .. slot
    local ok, b = pcall(CreateFrame, "ItemButton", name, idx, "ContainerFrameItemButtonTemplate")
    if not (ok and b) then ok, b = pcall(CreateFrame, "Button", name, idx, "ContainerFrameItemButtonTemplate") end
    if not (ok and b) then return nil end
    b:SetID(slot)
    b:SetSize(SIZE, SIZE)
    Dress(b)
    row[slot] = b
    return b
end

-- one button: what lies in its slot now. Gives back its kind (nil: empty).
local function Paint(b, bag, slot)
    local info = Info(bag, slot)
    local tex = info and info.iconFileID or nil
    local id = info and Plain(info.itemID) or nil
    local quality = info and tonumber(Plain(info.quality)) or nil
    local count = info and tonumber(Plain(info.stackCount)) or nil
    local locked = info and Plain(info.isLocked) == true
    local link = info and Plain(info.hyperlink) or nil
    if b.SetHasItem then pcall(b.SetHasItem, b, tex) end
    if b.icon then
        b.icon:SetTexture(tex)
        b.icon:SetShown(tex ~= nil)
        if b.icon.SetDesaturated then b.icon:SetDesaturated(locked) end
    end
    if SetItemButtonCount then pcall(SetItemButtonCount, b, count or 0) end
    if b.IconBorder then b.IconBorder:Hide() end
    if b.NewItemTexture then b.NewItemTexture:Hide() end
    if b.BattlepayItemTexture then b.BattlepayItemTexture:Hide() end
    local q = info and QuestOf(bag, slot) or nil
    if b.UpdateQuestItem then pcall(b.UpdateQuestItem, b, q and q.isQuestItem, q and q.questID, q and q.isActive) end
    if b.Cooldown and C_Container and C_Container.GetContainerItemCooldown and CooldownFrame_Set then
        if info then
            local ok, start, dur, enable = pcall(C_Container.GetContainerItemCooldown, bag, slot)
            if ok then pcall(CooldownFrame_Set, b.Cooldown, start, dur, enable) end
        else
            pcall(b.Cooldown.Hide, b.Cooldown)
        end
    end
    if not info then
        Edge(b, nil)
        b.wxLvl:SetText("")
        return nil
    end
    local kind = KindOf(bag, id, quality, q)
    Edge(b, COLOR[kind])
    local lvl = kind == "gear" and LevelOf(link) or nil
    if lvl then
        local c = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
        b.wxLvl:SetText(tostring(lvl))
        b.wxLvl:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
    else
        b.wxLvl:SetText("")
    end
    return kind
end

-- ---------------------------------------------------------------- the window
local function Head(i)
    local h = win.heads[i]
    if h then return h end
    h = CreateFrame("Frame", nil, win)
    h:SetSize(WIDTH - PAD * 2, 14)
    h.name = h:CreateFontString(nil, "OVERLAY")
    ns.Font(h.name, "semibold", 11)
    h.name.wxFont = true
    h.name:SetPoint("LEFT", h, "LEFT", 0, 0)
    h.count = h:CreateFontString(nil, "OVERLAY")
    ns.Font(h.count, "regular", 11)
    h.count.wxFont = true
    h.count:SetPoint("RIGHT", h, "RIGHT", 0, 0)
    h.count:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
    h.line = h:CreateTexture(nil, "ARTWORK")
    h.line:SetHeight(1)
    h.line:SetPoint("LEFT", h.name, "RIGHT", 8, 0)
    h.line:SetPoint("RIGHT", h.count, "LEFT", -8, 0)
    h.line:SetColorTexture(ns.C.line[1], ns.C.line[2], ns.C.line[3], 1)
    win.heads[i] = h
    return h
end

local function Build()
    if win then return win end
    local f = CreateFrame("Frame", "WatchXBags", UIParent)
    win = f
    f:SetSize(WIDTH, 200)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end   -- (the game's buttons hang on it: not moved in a fight)
        self.dragging = true
        self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        K.SavePoint(self, "bagOnePoint")
    end)
    K.LoadPoint(f, "bagOnePoint", { "BOTTOMRIGHT", "BOTTOMRIGHT", -90, 130 })
    K.Window(f, "Bags")
    tinsert(UISpecialFrames, "WatchXBags")   -- (Esc shuts it)
    K.CloseX(f, function() B.Hide() end)
    f.view = K.Button(f, "By kind", 70, 20, function()
        db().bagOneView = View() == "bag" and "kind" or "bag"
        B.Refresh()
    end)
    f.view:SetPoint("TOPLEFT", f, "TOPLEFT", 70, -10)
    f.view:SetScript("OnEnter", function(self) K.Tip(self, "How it's split", "By bag: where each thing lies. By kind: gear, consumables, reagents and the rest, whichever bag they're in.") end)
    f.view:SetScript("OnLeave", GameTooltip_Hide)
    f.money = f:CreateFontString(nil, "OVERLAY")
    ns.Font(f.money, "regular", 12)
    f.money.wxFont = true
    f.money:SetPoint("TOPRIGHT", f, "TOPRIGHT", -42, -15)
    f.heads = {}
    f.legend = CreateFrame("Frame", nil, f)
    f.legend:SetSize(WIDTH - PAD * 2, 14)
    local x = 0
    for _, l in ipairs(LEGEND) do
        local c = COLOR[l[1]]
        local sq = f.legend:CreateTexture(nil, "ARTWORK")
        sq:SetSize(9, 9)
        sq:SetPoint("LEFT", f.legend, "LEFT", x, 0)
        sq:SetColorTexture(c[1], c[2], c[3], 1)
        local t = f.legend:CreateFontString(nil, "OVERLAY")
        ns.Font(t, "regular", 10)
        t.wxFont = true
        t:SetPoint("LEFT", sq, "RIGHT", 4, 0)
        t:SetText(l[2])
        t:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
        x = x + 9 + 4 + (t:GetStringWidth() or 40) + 12
    end
    f.wait = f:CreateFontString(nil, "OVERLAY")
    ns.Font(f.wait, "regular", 11)
    f.wait.wxFont = true
    f.wait:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 6)
    f.wait:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
    f.wait:SetText("In a fight: as it was when the fight began")
    f.wait:Hide()
    f:SetScript("OnShow", function() ns.Safe("bags", B.Refresh) end)
    f:SetScript("OnHide", function(self)
        if self.dragging then self.dragging = nil; self:StopMovingOrSizing() end
        -- (shut by its X or Esc: the game told, so B opens it with one press the next time)
        if not B.quiet and type(CloseAllBags) == "function" and not InCombatLockdown() then
            B.quiet = true
            pcall(CloseAllBags)
            B.quiet = nil
        end
    end)
    f:Hide()
    return f
end

-- every slot read and sorted into the parts of the view: { { name, color, count, list = { { bag, slot } … } } … }
local function Parts()
    local view = View()
    local parts, free, used, total = {}, 0, 0, 0
    local byKind, empties = {}, {}
    local function Walk(bag, name, color, keys)
        local n = Slots(bag)
        if n <= 0 then return nil end
        local part = name and { name = name, color = color, list = {}, used = 0 } or nil
        for slot = 1, n do
            local b = ButtonOf(bag, slot)
            if b then
                local kind = Paint(b, bag, slot)
                b.wxKind = kind
                if part then
                    part.list[#part.list + 1] = b
                    if kind then part.used = part.used + 1 end
                elseif kind then
                    byKind[kind] = byKind[kind] or {}
                    byKind[kind][#byKind[kind] + 1] = b
                elseif not keys then
                    empties[#empties + 1] = b
                else
                    b.wxAway = true
                end
            end
            if not keys then
                total = total + 1
                if Info(bag, slot) then used = used + 1 end
            end
        end
        return part
    end
    if view == "bag" then
        local main = { name = "Backpack and bags", color = ns.C.text, list = {}, used = 0 }
        for _, bag in ipairs(BAGS) do
            local p = Walk(bag, "x")
            if p then
                for _, b in ipairs(p.list) do main.list[#main.list + 1] = b end
                main.used = main.used + p.used
            end
        end
        main.count = main.used .. " / " .. #main.list
        parts[1] = main
        local r = REAGENT and Walk(REAGENT, "Reagent bag", COLOR.reag)
        if r then r.count = r.used .. " / " .. #r.list; parts[#parts + 1] = r end
        local k = KEYS and Walk(KEYS, "Key ring", COLOR.key, true)
        if k then k.count = k.used .. " / " .. #k.list; parts[#parts + 1] = k end
    else
        for _, bag in ipairs(BAGS) do Walk(bag) end
        if REAGENT then Walk(REAGENT) end
        if KEYS then Walk(KEYS, nil, nil, true) end
        for _, kd in ipairs(KINDS) do
            local l = byKind[kd[1]]
            if l and #l > 0 then
                parts[#parts + 1] = { name = kd[2], color = COLOR[kd[1]] or ns.C.text, list = l, count = tostring(#l) }
            end
        end
        if #empties > 0 then
            parts[#parts + 1] = { name = "Free", color = ns.C.muted, list = empties, count = tostring(#empties) }
        end
    end
    free = total - used
    return parts, free
end

-- the whole window again: read, painted and laid out. In a fight: left as it is, done after it.
function B.Refresh()
    if not On() then return end
    Build()
    if InCombatLockdown() then
        B.later = true
        win.wait:Show()
        return
    end
    B.later, B.stale = nil, nil
    win.wait:Hide()
    for _, row in pairs(B.btn) do for _, b in pairs(row) do b.wxAway, b.wxPut = nil, nil end end
    local parts, free = Parts()
    local y = -44
    for i, p in ipairs(parts) do
        local h = Head(i)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y)
        h.name:SetText(p.name:upper())
        h.name:SetTextColor(p.color[1], p.color[2], p.color[3])
        h.count:SetText(p.count or "")
        h:Show()
        y = y - 20
        for n, b in ipairs(p.list) do
            local col, row = (n - 1) % COLS, math.floor((n - 1) / COLS)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + col * (SIZE + GAP), y - row * (SIZE + GAP))
            b:Show()
            b.wxPut = true
        end
        y = y - math.ceil(#p.list / COLS) * (SIZE + GAP) - 8
    end
    for i = #parts + 1, #win.heads do win.heads[i]:Hide() end
    -- (a slot that's gone – a smaller bag put on – or not in this view: away)
    for bag, row in pairs(B.btn) do
        local n = Slots(bag)
        for slot, b in pairs(row) do
            if not b.wxPut or slot > n then b:Hide() end
        end
    end
    win.legend:ClearAllPoints()
    win.legend:SetPoint("TOPLEFT", win, "TOPLEFT", PAD, y - 2)
    y = y - 22
    win:SetHeight(-y + PAD)
    K.SetText(win.view, View() == "bag" and "By kind" or "By bag")
    local money = GetMoney and tonumber(Plain(GetMoney())) or 0
    win.money:SetText(free .. " free  ·  |cfff0c846" .. ns.GoldText(money) .. "|r")
    -- the marks of the rest of WatchX on a bag's button (gear sets, scrolls not read): on these too
    for _, m in ipairs(ns.bagMarkers or {}) do
        local on = m.On()
        for _, row in pairs(B.btn) do
            for _, b in pairs(row) do if b.wxPut then ns.Safe("bags", m.Each, b, on) end end
        end
    end
end
-- your bags changed (many times in a row): once, in the next frame – only while it's up; else before it next shows
function B.Soon()
    if not On() then return end
    if not (win and win:IsShown()) then B.stale = true return end
    if B.due then return end
    B.due = true
    C_Timer.After(0, function() B.due = nil; ns.Safe("bags", B.Refresh) end)
end

function B.Show()
    if not On() then return end
    Build()
    win:Show()
end
function B.Hide()
    if win then win:Hide() end
end
function B.Toggle()
    if win and win:IsShown() then B.Hide() else B.Show() end
end

-- ---------------------------------------------------------------- B, the bag buttons, a vendor, the mail
-- The game's own calls still run (its frames hang on one never shown, and still know whether they're open): after
-- them – one calls others inside it, shutting some and opening others – this window is as the game's bags are, once,
-- in the next frame.
local function GameOpen()
    for _, n in ipairs(GAME) do
        local f = _G[n]
        if type(f) == "table" and f.IsShown and f:IsShown() then return true end
    end
    return false
end
local function Follow()
    if B.quiet or B.syncDue or not On() then return end
    B.syncDue = true
    C_Timer.After(0, function()
        B.syncDue = nil
        if B.quiet or not On() then return end
        if GameOpen() then B.Show() else B.Hide() end
    end)
end
if hooksecurefunc then
    for _, name in ipairs({ "ToggleAllBags", "ToggleBackpack", "ToggleBag", "OpenAllBags", "OpenBackpack", "OpenBag",
        "CloseAllBags", "CloseBackpack", "CloseBag" }) do
        if type(_G[name]) == "function" then pcall(hooksecurefunc, name, Follow) end
    end
end

-- on / off (the settings, the setup guide)
function B.Set(v)
    local other = v and B.Other()
    if other then
        db().bagOne = false
        ns.Print(other .. " is loaded and has your bags. Switch it off in the AddOns list and /reload, then tick One bag again.")
        return
    end
    db().bagOne = v and true or false
    if InCombatLockdown() then
        ns.Print("One bag is " .. (v and "on" or "off") .. " from the end of this fight.")
    end
    B.HideGame(v and true or false)
    if v then
        B.stale = true
    else
        B.Hide()
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN",
    "PLAYER_MONEY", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "QUEST_ACCEPTED", "QUEST_REMOVED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
    if not db() then return end
    if e == "PLAYER_LOGIN" then
        if On() then ns.Safe("bags", B.HideGame, true) end
        return
    end
    if not On() then return end
    if e == "PLAYER_REGEN_ENABLED" then
        if B.hideLater then ns.Safe("bags", B.HideGame, true) end
        if B.later or (win and win:IsShown()) then ns.Safe("bags", B.Refresh) end
    elseif e == "PLAYER_REGEN_DISABLED" then
        -- (just before the fight's lock: laid out now if your bags changed while it was shut, so it's right if opened in the fight)
        if B.stale or not win then ns.Safe("bags", B.Refresh) end
    elseif e == "PLAYER_ENTERING_WORLD" then
        ns.Safe("bags", B.HideGame, true)
        B.stale = true
        C_Timer.After(1, function() if On() and B.stale then ns.Safe("bags", B.Refresh) end end)
    else
        B.Soon()
    end
end)
