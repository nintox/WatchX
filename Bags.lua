-- WatchX – One bag: every bag in one window of WatchX's, in parts with a line and a count over each – your backpack
-- and bags, the reagent bag, the key ring ("By bag"), or what the things are, whichever bag they lie in ("By kind").
-- On each: a frame in the colour of its kind (gear, consumable, reagent, quest, key, junk) and, on gear, its item
-- level in its quality's colour. The buttons are the game's own (its bag button, on a frame that carries the bag's
-- number): a click, a drag, a tooltip and a use in a fight are the game's. They can't be made, moved, shown or hidden
-- in a fight, so the window is laid out before one and after it – in a fight it shows what it held when it began.
-- Off (as it comes): the game's own bags. On: those hang on a frame never shown, and B, the bag buttons, a vendor
-- and the mail open this one. Dragged by its ground, out of a fight; it opens there from then on.
-- A search box dims what doesn't match; Sort is the game's own sort (the button is there only if the game has one).
-- What each character has – bags, and bank as it was when last open – is kept by item and count (db.bagChars), and
-- an item's tooltip says who else has it and how many. Only characters logged in with One bag on are known.

local _, ns = ...
local K = ns.Kit
local Plain = ns.Plain
local db = function() return ns.db end

local B = {}
ns.Bags = B

local SIZE, GAP, COLS, PAD = 37, 5, 10, 16
local WIDTH = PAD * 2 + COLS * SIZE + (COLS - 1) * GAP
-- how many slots in a row in the bag window: yours to choose by dragging its corner (db.bagOneCols). Never under
-- 10 – the top row's buttons need that room.
local MINCOLS, MAXCOLS = 10, 24
local function Cols()
    local n = math.floor(tonumber(db().bagOneCols) or COLS)
    return math.max(MINCOLS, math.min(MAXCOLS, n))
end
local BI = Enum and Enum.BagIndex or {}
local BAGS = { 0, 1, 2, 3, 4 }
local REAGENT = BI.ReagentBag
local KEYS = BI.Keyring or KEYRING_CONTAINER
local IC = Enum and Enum.ItemClass or {}
local CLASS = { cons = IC.Consumable or 0, weapon = IC.Weapon or 2, armor = IC.Armor or 4, reagent = IC.Reagent or 5,
    trade = IC.Tradegoods or 7, quest = IC.Questitem or 12, key = IC.Key or 13 }
local COLOR = { gear = { 0.29, 0.64, 1 }, cons = { 0.37, 0.83, 0.54 }, reag = { 0.88, 0.64, 0.24 },
    quest = { 0.95, 0.89, 0.35 }, key = { 0.77, 0.77, 0.82 }, junk = { 0.47, 0.47, 0.5 } }
local KINDS = { { "gear", "Gear and tools" }, { "cons", "Consumables" }, { "reag", "Reagents" }, { "quest", "Quest" },
    { "junk", "Junk" }, { "other", "Other" }, { "key", "Keys" } }   -- (the keys last: at the foot, as the key ring is)
local LEGEND = { { "gear", "Gear and tools" }, { "cons", "Consumable" }, { "reag", "Reagent" }, { "quest", "Quest" },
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
-- the kinds you can give a thing yourself (Alt + right-click on it): kept by item (db.bagKinds)
local PICK = { { "gear", "Gear and tools" }, { "cons", "Consumables" }, { "reag", "Reagents" }, { "quest", "Quest" }, { "junk", "Junk" }, { "other", "Other" } }
local PICKED = {}
for _, k in ipairs(PICK) do PICKED[k[1]] = k[2] end
local function InSet(id)   -- (in one of your equipment sets: gear, whatever the game calls it)
    local S = ns.BagSets
    if not (id and S and S.SetsOf) then return false end
    local ok, l = pcall(S.SetsOf, id)
    return ok and type(l) == "table" and #l > 0
end
-- something to wear or wield, whatever it's shown under: it gets its item level and its BoE / BoP
local function Wearable(id)
    local class = ClassOf(id)
    return class ~= nil and (class == CLASS.weapon or class == CLASS.armor)
end
-- how it binds, as the game says of the item: 1 when picked up, 2 when equipped (kept once known)
B.bind = {}
local function BindOf(id)
    if not id then return nil end
    if B.bind[id] ~= nil then return B.bind[id] end
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(f) ~= "function" then return nil end
    local ok, name, _, _, _, _, _, _, _, _, _, _, _, _, bind = pcall(f, id)
    if not ok or name == nil then return nil end   -- (not known yet: asked again at the next look)
    bind = tonumber(Plain(bind)) or 0
    B.bind[id] = bind
    return bind
end
local function KindOf(bag, id, quality, q)
    local mine = id and type(db().bagKinds) == "table" and db().bagKinds[id]
    if mine and PICKED[mine] then return mine end   -- (what you said it is)
    if InSet(id) then return "gear" end
    local class = ClassOf(id)
    if q and (Plain(q.isQuestItem) == true or Plain(q.questID) ~= nil) or class == CLASS.quest then return "quest" end
    if bag == KEYS or class == CLASS.key then return "key" end
    if quality == 0 then return "junk" end
    -- (a weapon or armour that's in none of your sets and that you haven't called gear: among the rest)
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
local EMPTY = { 0.17, 0.17, 0.2 }   -- an empty slot's frame · one of no kind
local PLAIN = { 0.27, 0.27, 0.32 }
local ONLY = { 0.72, 0.45, 0.95 }   -- an empty slot of a bag that takes only its own things
-- a slot in the look: a rounded frame in the kind's colour, a dark ground 2 px in, the icon over that – and the item
-- level and the search's shade on top. (On one of the game's buttons its own empty-slot art is taken away.)
local function Dress(b)
    local box = ns.RoundBox(b, 5, "BACKGROUND", -3)
    box:Fill(EMPTY[1], EMPTY[2], EMPTY[3], 1)
    local bg = b:CreateTexture(nil, "BACKGROUND", nil, -2)
    bg:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    bg:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    bg:SetColorTexture(0.11, 0.11, 0.14, 1)
    if b.icon then
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    local nt = b.GetNormalTexture and b:GetNormalTexture()
    if nt and nt.SetAlpha then nt:SetAlpha(0) end
    local lvl = b:CreateFontString(nil, "OVERLAY")
    ns.Font(lvl, "bold", 11)
    lvl.wxFont = true
    lvl:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -4)
    local dim = b:CreateTexture(nil, "OVERLAY", nil, 7)
    dim:SetAllPoints()
    dim:SetColorTexture(0.05, 0.05, 0.07, 0.78)
    dim:Hide()
    local new = b:CreateFontString(nil, "OVERLAY")   -- ("!": new since you last had the bag open)
    ns.Font(new, "bold", 14)
    new.wxFont = true
    new:SetPoint("TOP", b, "TOP", 0, -3)
    new:SetText("!")
    new:SetTextColor(1, 0.82, 0)
    new:Hide()
    local bnd = b:CreateFontString(nil, "OVERLAY")   -- ("BoE" / "BoP" on what you can wear or wield)
    ns.Font(bnd, "bold", 9)
    bnd.wxFont = true
    bnd:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 3, 3)
    bnd:Hide()
    b.wxBox, b.wxLvl, b.wxDim, b.wxNew, b.wxBind = box, lvl, dim, new, bnd
end
-- its frame: c a kind's colour · true: something of no kind · nil: empty
local function Edge(b, c)
    if c == true then c = PLAIN elseif not c then c = EMPTY end
    b.wxBox:Fill(c[1], c[2], c[3], 1)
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
    -- (Alt + right-click, or Cmd + right-click on a Mac: its kind, yours to say. A plain right-click is the game's –
    --  it uses the thing – and can't be taken; with Alt held the game does nothing with it)
    b:HookScript("OnClick", function(self, button)
        if button ~= "RightButton" then return end
        if (IsAltKeyDown and IsAltKeyDown()) or (IsMetaKeyDown and IsMetaKeyDown()) then ns.Safe("bags", B.KindMenu, self) end
    end)
    -- (an empty slot of a bag that takes only its own things, shown in By kind: said when you point at it)
    b:HookScript("OnEnter", function(self)
        if self.wxOnly then K.Tip(self, self.wxOnly, "Free slots in this bag. It takes only the things it is made for.") end
    end)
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
    b.wxName = info and type(link) == "string" and (link:match("%[(.-)%]") or ""):lower() or nil
    b.wxId = id
    b.wxOnly = nil
    if b.wxNew then b.wxNew:SetShown(id ~= nil and B.fresh ~= nil and B.fresh[id] == true) end
    if not info then
        Edge(b, nil)
        b.wxLvl:SetText("")
        if b.wxBind then b.wxBind:Hide() end
        return nil
    end
    local kind = KindOf(bag, id, quality, q)
    Edge(b, COLOR[kind] or true)
    local wear = Wearable(id)
    -- (BoE: not bound yet, so it can still be sold or sent – green. BoP: yours for good – grey. SB: was BoE, bound now – blue)
    if b.wxBind then
        local bind = wear and BindOf(id) or nil
        local bound = Plain(info.isBound) == true
        if bind == 2 and not bound then
            b.wxBind:SetText("BoE"); b.wxBind:SetTextColor(0.35, 1, 0.45); b.wxBind:Show()
        elseif bind == 1 then
            b.wxBind:SetText("BoP"); b.wxBind:SetTextColor(0.78, 0.78, 0.82); b.wxBind:Show()
        elseif bind == 2 and bound then   -- (one that bound as you put it on: soulbound now)
            b.wxBind:SetText("SB"); b.wxBind:SetTextColor(0.55, 0.75, 1); b.wxBind:Show()
        else
            b.wxBind:Hide()
        end
    end
    local lvl = (kind == "gear" or wear) and LevelOf(link) or nil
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
-- money as text: gold, silver and copper each in its colour (copper only under a gold)
local function Coins(money)
    money = math.floor(tonumber(money) or 0)
    local g, sv, cp = math.floor(money / 10000), math.floor(money / 100) % 100, money % 100
    return (g > 0 and ("|cfff0c846" .. g .. "g|r ") or "") .. "|cffc9c9d2" .. sv .. "s|r" .. (g == 0 and (" |cffd08a55" .. cp .. "c|r") or "")
end
local function Head(i, f)
    f = f or win
    local h = f.heads[i]
    if h then return h end
    h = CreateFrame("Frame", nil, f)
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
    f.heads[i] = h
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
    f:SetScale(K.ClampScale(db().bagOneScale))
    K.LoadPoint(f, "bagOnePoint", { "BOTTOMRIGHT", "BOTTOMRIGHT", -90, 130 })
    ns.Panel(f, 10, ns.C.win, ns.C.line, 1)   -- (the window's ground and line, no title: the room is the buttons')
    ns.KeepModern(f)
    tinsert(UISpecialFrames, "WatchXBags")   -- (Esc shuts it)
    K.CloseX(f, function() B.Hide() end)
    local function Tips(b, title, text, more)
        b:SetScript("OnEnter", function(self) K.Tip(self, title, text, more) end)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
    -- the top row: every button – the bank and your other characters, the settings, how it's split, the game's own
    -- sort, and its size by the X
    -- (each with a small icon in a colour of its own at its left, to tell them apart at a glance)
    local function Mark(b, icon, c)
        b.wxMark = ns.Icon(b, icon, 12, c, "OVERLAY")
        b.wxMark:SetPoint("LEFT", b, "LEFT", 8, 0)
        local fs = b:GetFontString()
        if fs then
            fs:ClearAllPoints()
            fs:SetPoint("CENTER", b, "CENTER", 8, 0)
        end
    end
    f.more = K.Button(f, "Bank & alts", 104, 20, function() ns.Safe("bags", B.OtherToggle) end)
    f.more:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -12)
    Mark(f.more, "users", { 0.40, 0.66, 1.00 })
    Tips(f.more, "Bank and characters", "What's in your bank and on your other characters, in a window of its own")
    f.set = K.Button(f, "Settings", 80, 20, function() if ns.OpenSettings then ns.OpenSettings() end end)
    f.set:SetPoint("LEFT", f.more, "RIGHT", 4, 0)
    Mark(f.set, "gear", { 0.75, 0.75, 0.80 })
    Tips(f.set, "Settings", "WatchX's settings: One bag is on its first page")
    f.view = K.Button(f, "By kind", 80, 20, function()
        db().bagOneView = View() == "bag" and "kind" or "bag"
        B.Refresh()
    end)
    f.view:SetPoint("LEFT", f.set, "RIGHT", 4, 0)
    Mark(f.view, "layers", { 0.72, 0.55, 1.00 })
    Tips(f.view, "How it's split", "By bag: where each thing lies. By kind: gear, consumables, reagents and the rest, whichever bag they're in.",
        ((IsMacClient and IsMacClient()) and "Cmd" or "Alt") .. " + right-click a thing to say its kind yourself. Gear and tools is what's in one of your equipment sets, and what you put there yourself, like a mining pick.")
    local sort = (C_Container and C_Container.SortBags) or SortBags
    if type(sort) == "function" then
        f.sort = K.Button(f, "Sort", 62, 20, function()
            if InCombatLockdown() then ns.Print("Your bags can't be sorted in a fight.") return end
            pcall(sort)
        end)
        f.sort:SetPoint("LEFT", f.view, "RIGHT", 4, 0)
        Mark(f.sort, "swap", { 0.95, 0.68, 0.30 })
        Tips(f.sort, "Sort", "The game's own sort of your bags")
    end
    local function SizeTip(b, title)   -- (its size now, in the tip – again after a click, while the mouse is on it)
        b:SetScript("OnEnter", function(self) K.Tip(self, title, "The size now: " .. K.Pct(K.ClampScale(db().bagOneScale))) end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:HookScript("OnClick", function(self) if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end end)
    end
    f.big = K.Button(f, "+", 22, 20, function() B.Scale(0.05) end)
    f.big:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, -12)
    SizeTip(f.big, "Bigger")
    f.small = K.Button(f, "-", 22, 20, function() B.Scale(-0.05) end)
    f.small:SetPoint("RIGHT", f.big, "LEFT", -4, 0)
    SizeTip(f.small, "Smaller")
    -- under them: the search (what doesn't match is dimmed), and what's free and your money at the right
    f.search = CreateFrame("EditBox", nil, f)   -- (a field in the look: a magnifier, the text from the left after it)
    f.search:SetSize(206, 24)
    f.search:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -38)
    f.search:SetAutoFocus(false)
    f.search:SetMaxLetters(40)
    f.search:SetFontObject(ns.FontObj("GameFontHighlight"))
    f.search.wxFont, f.search.wxField = true, true
    f.search:SetJustifyH("LEFT")
    f.search:SetTextInsets(26, 8, 0, 0)
    local fc, fe, ac = ns.C.field or ns.C.win, ns.C.fieldEdge or ns.C.line, ns.C.accent or ns.C.text
    local sbox = ns.RoundBox(f.search, 6)
    sbox:Fill(fc[1], fc[2], fc[3], 1)
    sbox:Edge(fe[1], fe[2], fe[3], 1)
    local glass = ns.Icon(f.search, "search", 13, ns.C.muted, "OVERLAY")
    glass:SetPoint("LEFT", f.search, "LEFT", 8, 0)
    f.search.hint = f.search:CreateFontString(nil, "OVERLAY")
    f.search.hint:SetFontObject(ns.FontObj("GameFontDisable"))
    f.search.hint.wxFont = true
    f.search.hint:SetPoint("LEFT", f.search, "LEFT", 26, 0)
    f.search.hint:SetText("Search your bags...")
    -- (while you write in it: its line and magnifier lit, and "Type to search..." until there's a letter)
    local function Lit(self, on)
        local e, g = on and ac or fe, on and ac or ns.C.muted
        sbox:Edge(e[1], e[2], e[3], 1)
        glass:SetVertexColor(g[1], g[2], g[3], 1)
        self.hint:SetText(on and "Type to search..." or "Search your bags...")
        self.hint:SetShown(self:GetText() == "")
    end
    f.search:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
        ns.Safe("bags", B.Filter)
    end)
    f.search:SetScript("OnEditFocusGained", function(self) Lit(self, true) end)
    f.search:SetScript("OnEditFocusLost", function(self) Lit(self, false) end)
    f.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    f.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.money = f:CreateFontString(nil, "OVERLAY")
    ns.Font(f.money, "regular", 12)
    f.money.wxFont = true
    f.money:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -50)
    -- the mouse over it: each character's money, and all of it
    f.moneyHit = CreateFrame("Frame", nil, f)
    f.moneyHit:SetSize(170, 20)
    f.moneyHit:SetPoint("RIGHT", f, "TOPRIGHT", -PAD, -50)
    f.moneyHit:EnableMouse(true)
    f.moneyHit:SetScript("OnEnter", function(self) ns.Safe("bags", B.MoneyTip, self) end)
    f.moneyHit:SetScript("OnLeave", GameTooltip_Hide)
    local function Line(point, y)
        local l = f:CreateTexture(nil, "ARTWORK")
        l:SetHeight(1)
        l:SetPoint(point .. "LEFT", f, point .. "LEFT", PAD, y)
        l:SetPoint(point .. "RIGHT", f, point .. "RIGHT", -PAD, y)
        l:SetColorTexture(ns.C.line[1], ns.C.line[2], ns.C.line[3], 1)
        return l
    end
    Line("TOP", -68)
    f.heads = {}
    -- at the foot: the colours
    f.foot = Line("BOTTOM", 34)
    f.legend = CreateFrame("Frame", nil, f)
    f.legend:SetSize(WIDTH - PAD * 2, 14)
    f.legend:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 12)
    local x = 0
    for _, l in ipairs(LEGEND) do
        local c = COLOR[l[1]]
        local sq = f.legend:CreateTexture(nil, "ARTWORK", nil, 0)
        sq:SetSize(10, 10)
        sq:SetPoint("LEFT", f.legend, "LEFT", x, 0)
        sq:SetColorTexture(c[1], c[2], c[3], 1)
        local hole = f.legend:CreateTexture(nil, "ARTWORK", nil, 1)   -- (a frame, as on the slots: not a filled square)
        hole:SetSize(6, 6)
        hole:SetPoint("CENTER", sq, "CENTER", 0, 0)
        hole:SetColorTexture(ns.C.win[1], ns.C.win[2], ns.C.win[3], 1)
        local t = f.legend:CreateFontString(nil, "OVERLAY")
        ns.Font(t, "regular", 10)
        t.wxFont = true
        t:SetPoint("LEFT", sq, "RIGHT", 5, 0)
        t:SetText(l[2])
        t:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
        x = x + 10 + 5 + (t:GetStringWidth() or 40) + 14
    end
    f.wait = f:CreateFontString(nil, "OVERLAY")   -- (in a fight, where the colours are)
    ns.Font(f.wait, "regular", 11)
    f.wait.wxFont = true
    f.wait:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, 13)
    f.wait:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
    f.wait:SetText("In a fight: shown as it was when the fight began")
    f.wait:Hide()
    -- the corner: dragged sideways for more or fewer slots in a row (how tall it is follows from that)
    f.grip = CreateFrame("Button", nil, f)
    f.grip:SetSize(16, 16)
    f.grip:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
    f.grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    f.grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    f.grip:SetScript("OnEnter", function(self) K.Tip(self, "Width", "Drag sideways: more or fewer slots in a row. Now: " .. Cols() .. ". How tall it is follows from that.") end)
    f.grip:SetScript("OnLeave", GameTooltip_Hide)
    local function GripStop(self)
        if not self.on then return end
        self.on = nil
        self:SetScript("OnUpdate", nil)
        if not InCombatLockdown() then K.SavePoint(f, "bagOnePoint") end
    end
    f.grip:SetScript("OnMouseDown", function(self)
        if InCombatLockdown() then ns.Print("The bag window can't be resized in a fight.") return end
        local left, top = f:GetLeft(), f:GetTop()
        if not (left and top) then return end
        f:ClearAllPoints()   -- (held by its top left while dragged, so the corner follows the mouse)
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        self.on = true
        self:SetScript("OnUpdate", function(g)
            if InCombatLockdown() then GripStop(g) return end
            local x = GetCursorPosition()
            local l = f:GetLeft()
            if not (x and l) then return end
            x = x / f:GetEffectiveScale()
            local n = math.floor((x - l - PAD * 2 + GAP) / (SIZE + GAP) + 0.5)
            n = math.max(MINCOLS, math.min(MAXCOLS, n))
            if n ~= Cols() then
                db().bagOneCols = n
                ns.Safe("bags", B.Place)
            end
        end)
    end)
    f.grip:SetScript("OnMouseUp", GripStop)
    f.grip:SetScript("OnHide", GripStop)
    f:SetScript("OnShow", function() ns.Safe("bags", B.Refresh) end)
    f:SetScript("OnHide", function(self)
        if self.dragging then self.dragging = nil; self:StopMovingOrSizing() end
        B.Seen()   -- (shut: what was new has been seen)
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

-- a bag that takes only its own things: a skinning bag, a quiver, the reagent bag
local function Special(bag)
    if bag == 0 or bag == KEYS then return false end
    if bag == REAGENT then return true end
    if not (C_Container and C_Container.GetContainerNumFreeSlots) then return false end
    local ok, _, fam = pcall(C_Container.GetContainerNumFreeSlots, bag)
    fam = ok and tonumber(Plain(fam)) or 0
    return fam ~= 0
end
-- every slot read and sorted into the parts of the view: { { name, color, count, list = { { bag, slot } … } } … }
local function Parts()
    local view = View()
    local parts, free, used, total = {}, 0, 0, 0
    local byKind, empties = {}, {}
    local prof, profSlots = {}, 0   -- (By kind: what lies in the bags that take only their own things · their slots)
    local function Walk(bag, name, color, keys)
        local n = Slots(bag)
        if n <= 0 then return nil end
        local part = name and { name = name, color = color, list = {}, used = 0 } or nil
        local special = not part and not keys and Special(bag)
        if special then profSlots = profSlots + n end
        for slot = 1, n do
            local b = ButtonOf(bag, slot)
            if b then
                local kind = Paint(b, bag, slot)
                b.wxKind = kind
                if part then
                    if kind or not keys then part.list[#part.list + 1] = b end   -- (the key ring: its keys, not its empty slots)
                    if kind then part.used = part.used + 1 end
                elseif kind and special then
                    prof[#prof + 1] = b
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
        local junk = {}
        for _, bag in ipairs(BAGS) do
            local p = Walk(bag, "x")
            if p then
                for _, b in ipairs(p.list) do
                    if b.wxKind == "junk" then junk[#junk + 1] = b else main.list[#main.list + 1] = b end
                end
                main.used = main.used + p.used
            end
        end
        main.count = main.used .. " / " .. (#main.list + #junk)
        parts[1] = main
        -- (junk: out of the rest, under its own line – as in By kind)
        if #junk > 0 then parts[#parts + 1] = { name = "Junk", color = COLOR.junk, list = junk, count = tostring(#junk) } end
        local r = REAGENT and Walk(REAGENT, "Reagent bag", COLOR.reag)
        if r then r.count = r.used .. " / " .. #r.list; parts[#parts + 1] = r end
        local k = KEYS and Walk(KEYS, "Key ring", COLOR.key, true)
        if k then k.count = tostring(k.used); k.keys = true; parts[#parts + 1] = k end
    else
        for _, bag in ipairs(BAGS) do Walk(bag) end
        if REAGENT then Walk(REAGENT) end
        if KEYS then Walk(KEYS, nil, nil, true) end
        -- (the empty slots: somewhere to drop a thing. One of the bags that take anything, last under "Other", with
        --  how many of those there are on it. A bag that takes only its own things – a skinning bag, a quiver, the
        --  reagent bag – is under a line of its own, "Profession": what lies in it, then one empty slot of it with
        --  how many it has, in the line's colour; the tooltip says which bag it is)
        local shown, extra = {}, 0
        local any, anyN = nil, 0
        local only, onlyN = {}, {}   -- (by bag: its first empty slot · how many it has)
        for _, b in ipairs(empties) do
            local bag = b:GetParent():GetID()
            if not Special(bag) then
                any = any or b
                anyN = anyN + 1
            else
                if not only[bag] then only[bag] = b; shown[#shown + 1] = b end
                onlyN[bag] = (onlyN[bag] or 0) + 1
            end
        end
        for _, b in ipairs(shown) do
            local bag = b:GetParent():GetID()
            local name
            if C_Container and C_Container.GetBagName then
                local ok, v = pcall(C_Container.GetBagName, bag)
                name = ok and Plain(v) or nil
            end
            b.wxOnly = type(name) == "string" and name ~= "" and name or "A special bag"
            Edge(b, ONLY)
            if b.Count then
                b.Count:SetText(tostring(onlyN[bag]))
                b.Count:Show()
            end
        end
        if any then
            if any.Count then
                any.Count:SetText(tostring(anyN))
                any.Count:Show()
            end
            byKind.other = byKind.other or {}
            byKind.other[#byKind.other + 1] = any
            extra = 1
        end
        for _, kd in ipairs(KINDS) do
            local l = byKind[kd[1]]
            if l and #l > 0 then
                local n = #l - (kd[1] == "other" and extra or 0)   -- (the things in it: an empty slot isn't one)
                parts[#parts + 1] = { name = kd[2], color = COLOR[kd[1]] or ns.C.text, list = l, count = tostring(n), keys = kd[1] == "key" }
            end
        end
        if #prof > 0 or #shown > 0 then
            local count = #prof .. " / " .. profSlots
            for _, b in ipairs(shown) do prof[#prof + 1] = b end
            local part = { name = "Profession", color = ONLY, list = prof, count = count }
            local tail = parts[#parts]
            if tail and tail.keys then table.insert(parts, #parts, part) else parts[#parts + 1] = part end   -- (the keys stay last)
        end
    end
    free = total - used
    return parts, free
end

-- the search: what doesn't have the words in its name is dimmed (a shade of ours over it: allowed in a fight too)
function B.Filter()
    if not win then return end
    local q = ns.Trim and ns.Trim(win.search:GetText() or "") or (win.search:GetText() or "")
    q = q:lower()
    for _, row in pairs(B.btn) do
        for _, b in pairs(row) do
            b.wxDim:SetShown(q ~= "" and not (b.wxName and b.wxName:find(q, 1, true)))
        end
    end
end

-- ---------------------------------------------------------------- who has what: kept by item and count
local function MeKey()
    local name = Plain(UnitName("player"))
    if type(name) ~= "string" or name == "" then return nil end
    return name .. "-" .. (Plain(GetRealmName and GetRealmName()) or ""), name
end
local function Me()
    local key, name = MeKey()
    if not key then return nil end
    local d = db()
    if type(d.bagChars) ~= "table" then d.bagChars = {} end
    local rec = d.bagChars[key]
    if type(rec) ~= "table" then rec = { name = name }; d.bagChars[key] = rec end
    return rec
end
local function Tally(bags)
    local t, slots = {}, 0
    for _, bag in ipairs(bags) do
        local n = Slots(bag)
        slots = slots + n
        for slot = 1, n do
            local info = Info(bag, slot)
            local id = info and tonumber(Plain(info.itemID)) or nil
            if id then t[id] = (t[id] or 0) + (tonumber(Plain(info.stackCount)) or 1) end
        end
    end
    return t, slots
end
local BANK = {}
for _, n in ipairs({ "Bank", "CharacterBankTab_1", "CharacterBankTab_2", "CharacterBankTab_3", "CharacterBankTab_4", "CharacterBankTab_5",
    "CharacterBankTab_6", "CharacterBankTab_7", "CharacterBankTab_8", "CharacterBankTab_9" }) do
    if BI[n] ~= nil then BANK[#BANK + 1] = BI[n] end
end
function B.Keep()
    if not On() or InCombatLockdown() then return end   -- (a fight hides what's in your bags)
    local rec = Me()
    if not rec then return end
    local own = { 0, 1, 2, 3, 4 }
    if REAGENT then own[#own + 1] = REAGENT end
    if KEYS then own[#own + 1] = KEYS end
    local t, slots = Tally(own)
    if slots > 0 then rec.bags, rec.t = t, time() end
    if not B.seen then B.Seen()   -- (the first count after logging in: nothing new yet)
    elseif slots > 0 then   -- (used some since: more than what's left is new, not more than what there was)
        for id, n in pairs(B.seen) do
            local c = t[id] or 0
            if c < n then B.seen[id] = c end
        end
    end
    rec.money = GetMoney and tonumber(Plain(GetMoney())) or rec.money
    if B.bankOpen then
        local bt, bslots = Tally(BANK)
        if bslots > 0 then rec.bank = bt end   -- (nothing to read: what was kept stays)
    end
    if B.OtherRefresh then ns.Safe("bags", B.OtherRefresh) end
end
-- the money of every character kept, and the sum (yours as it is now)
function B.MoneyTip(owner)
    local all = type(db().bagChars) == "table" and db().bagChars or {}
    local mine, myName = MeKey()
    local now = GetMoney and tonumber(Plain(GetMoney())) or 0
    local rows, total = {}, 0
    for key, rec in pairs(all) do
        if type(rec) == "table" and key ~= mine and tonumber(rec.money) then
            rows[#rows + 1] = { tostring(rec.name or key), tonumber(rec.money) }
            total = total + tonumber(rec.money)
        end
    end
    table.sort(rows, function(a, b) return a[1] < b[1] end)
    GameTooltip:SetOwner(owner, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText("Money")
    GameTooltip:AddDoubleLine(myName or "You", Coins(now), 1, 1, 1, 1, 1, 1)
    for _, r in ipairs(rows) do GameTooltip:AddDoubleLine(r[1], Coins(r[2]), 1, 1, 1, 1, 1, 1) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine("Total", Coins(total + now), 1, 0.82, 0, 1, 1, 1)
    if #rows == 0 then GameTooltip:AddLine("Your other characters count once they've logged in with One bag on.", 0.63, 0.63, 0.63, true) end
    GameTooltip:Show()
end
function B.KeepSoon()
    if B.keepDue then return end
    B.keepDue = true
    C_Timer.After(1, function() B.keepDue = nil; ns.Safe("bags", B.Keep) end)
end
-- an item's tooltip: who else has it, and how many – your own bank too
local function TipLines(tip, data)
    if not On() or (tip ~= GameTooltip and tip ~= ItemRefTooltip) or type(data) ~= "table" then return end
    local id = tonumber(Plain(data.id))
    local all = db().bagChars
    if not id or type(all) ~= "table" then return end
    local mine = MeKey()
    local lines = {}
    for key, rec in pairs(all) do
        if type(rec) == "table" then
            local inBags = key ~= mine and type(rec.bags) == "table" and tonumber(rec.bags[id]) or 0
            local inBank = type(rec.bank) == "table" and tonumber(rec.bank[id]) or 0
            if inBags > 0 or inBank > 0 then
                local who = key == mine and "Your bank" or tostring(rec.name or key)
                local what
                if key == mine then what = tostring(inBank)
                elseif inBags > 0 and inBank > 0 then what = inBags .. " in bags, " .. inBank .. " in bank"
                elseif inBags > 0 then what = inBags .. " in bags"
                else what = inBank .. " in bank" end
                lines[#lines + 1] = { who, what }
            end
        end
    end
    if #lines == 0 then return end
    table.sort(lines, function(a, b) return a[1] < b[1] end)
    for _, l in ipairs(lines) do tip:AddDoubleLine(l[1], l[2], 0.6, 0.8, 1, 1, 1, 1) end
    tip:Show()
end
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tip, data) ns.Safe("bags", TipLines, tip, data) end)
end

-- ---------------------------------------------------------------- the bank and your other characters: a window of its own
-- What was kept (B.Keep): each item once with how many, sorted by kind. To look at, not to take from – the things
-- aren't here. Its tiles are WatchX's own, so it opens, moves and changes in a fight too.
local other
local ORDER = { gear = 1, cons = 2, reag = 3, quest = 4, key = 5, other = 6, junk = 7 }
local function ItemsOf(t)
    local out = {}
    if type(t) ~= "table" then return out end
    local Q = (C_Item and C_Item.GetItemQualityByID) or GetItemQualityByID
    for id, n in pairs(t) do
        id = tonumber(id)
        if id then
            local quality
            if type(Q) == "function" then
                local ok, v = pcall(Q, id)
                quality = ok and tonumber(Plain(v)) or nil
            end
            local kind = KindOf(nil, id, quality, nil)
            -- (another character's sets aren't known here: what can be worn is gear in this window, as before)
            if kind == "other" and Wearable(id) then kind = "gear" end
            out[#out + 1] = { id = id, n = tonumber(n) or 1, quality = quality, kind = kind }
        end
    end
    table.sort(out, function(a, b)
        if ORDER[a.kind] ~= ORDER[b.kind] then return ORDER[a.kind] < ORDER[b.kind] end
        return a.id < b.id
    end)
    return out
end
local function Tile(i)
    local t = other.tiles[i]
    if t then return t end
    t = CreateFrame("Button", nil, other)
    t:SetSize(SIZE, SIZE)
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetPoint("TOPLEFT", 2, -2)
    t.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    t.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    Dress(t)
    t.count = t:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    t.count:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", -3, 3)
    t:SetScript("OnEnter", function(self)
        if not self.id then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. self.id)
        GameTooltip:Show()
    end)
    t:SetScript("OnLeave", GameTooltip_Hide)
    other.tiles[i] = t
    return t
end
local function BuildOther()
    if other then return other end
    local f = CreateFrame("Frame", "WatchXBagsOther", UIParent)
    other = f
    f:SetSize(WIDTH, 200)
    f:SetFrameStrata("MEDIUM")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        K.SavePoint(self, "bagOtherPoint")
    end)
    f:SetScale(K.ClampScale(db().bagOneScale))
    K.LoadPoint(f, "bagOtherPoint", { "CENTER", "CENTER", -260, 40 })
    K.Window(f, "Bank and characters")
    tinsert(UISpecialFrames, "WatchXBagsOther")   -- (Esc shuts it)
    K.CloseX(f)
    f.heads, f.tiles, f.chips = {}, {}, {}
    f.none = f:CreateFontString(nil, "OVERLAY")
    ns.Font(f.none, "regular", 12)
    f.none.wxFont = true
    f.none:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -72)
    f.none:SetWidth(WIDTH - PAD * 2)
    f.none:SetJustifyH("LEFT")
    f.none:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
    f:SetScript("OnShow", function() ns.Safe("bags", B.OtherRefresh) end)
    f:Hide()
    return f
end
function B.OtherRefresh()
    if not (other and other:IsShown()) then return end
    local all = type(db().bagChars) == "table" and db().bagChars or {}
    local mine = MeKey()
    local keys = {}
    for key, rec in pairs(all) do if type(rec) == "table" then keys[#keys + 1] = key end end
    table.sort(keys, function(a, b)
        if (a == mine) ~= (b == mine) then return a == mine end   -- (you first)
        return tostring(all[a].name or a) < tostring(all[b].name or b)
    end)
    if not (B.who and all[B.who]) then B.who = keys[1] end
    -- one button for each character: the one shown lit
    local y = -40
    for i, key in ipairs(keys) do
        local c = other.chips[i]
        if not c then
            c = K.Button(other, "", 100, 20, function(self) B.who = self.key; ns.Safe("bags", B.OtherRefresh) end)
            other.chips[i] = c
        end
        c.key = key
        K.SetText(c, key == mine and "Your bank" or tostring(all[key].name or key))
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", other, "TOPLEFT", PAD + ((i - 1) % 4) * 104, y - math.floor((i - 1) / 4) * 24)
        c:SetAlpha(key == B.who and 1 or 0.55)
        c:Show()
    end
    for i = #keys + 1, #other.chips do other.chips[i]:Hide() end
    y = y - math.max(1, math.ceil(#keys / 4)) * 24 - 8
    local rec = B.who and all[B.who] or nil
    local parts = {}
    if rec then
        if B.who ~= mine then
            local l = ItemsOf(rec.bags)
            parts[#parts + 1] = { name = "Bags", color = ns.C.text, list = l, count = tostring(#l) }
        end
        local l = ItemsOf(rec.bank)
        parts[#parts + 1] = { name = "Bank", color = ns.C.text, list = l,
            count = type(rec.bank) == "table" and tostring(#l) or "not seen yet: open the bank there once" }
    end
    other.none:SetShown(#keys == 0)
    other.none:SetText("Nothing kept yet. Open your bank once, and log in on your other characters with One bag on.")
    local used = 0
    for i, p in ipairs(parts) do
        local h = Head(i, other)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", other, "TOPLEFT", PAD, y)
        h.name:SetText(p.name:upper())
        h.name:SetTextColor(p.color[1], p.color[2], p.color[3])
        h.count:SetText(p.count or "")
        h:Show()
        y = y - 20
        local icon = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
        for n, it in ipairs(p.list) do
            used = used + 1
            local t = Tile(used)
            local col, row = (n - 1) % COLS, math.floor((n - 1) / COLS)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", other, "TOPLEFT", PAD + col * (SIZE + GAP), y - row * (SIZE + GAP))
            t.id = it.id
            local ok, tex = pcall(icon, it.id)
            t.icon:SetTexture(ok and tex or "Interface\\Icons\\INV_Misc_QuestionMark")
            t.count:SetText(it.n > 1 and tostring(it.n) or "")
            Edge(t, COLOR[it.kind] or true)
            local lvl = (it.kind == "gear" or Wearable(it.id)) and LevelOf("item:" .. it.id) or nil
            local c = ITEM_QUALITY_COLORS and it.quality and ITEM_QUALITY_COLORS[it.quality]
            t.wxLvl:SetText(lvl and tostring(lvl) or "")
            t.wxLvl:SetTextColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
            t:Show()
        end
        y = y - math.ceil(#p.list / COLS) * (SIZE + GAP) - 8
    end
    for i = #parts + 1, #other.heads do other.heads[i]:Hide() end
    for i = used + 1, #other.tiles do other.tiles[i]:Hide() end
    if #keys == 0 then y = y - 40 end
    other:SetHeight(-y + PAD)
end
function B.OtherToggle()
    BuildOther()
    other:SetShown(not other:IsShown())
end
-- a step bigger or smaller: both windows (the bag's own not in a fight – the game's buttons hang on it)
function B.Scale(delta)
    if InCombatLockdown() then ns.Print("The bag window can't be resized in a fight.") return end
    local sc = K.ClampScale((tonumber(db().bagOneScale) or 1) + delta)
    db().bagOneScale = sc
    if win then
        K.SetScaleKeepTop(win, sc)
        K.SavePoint(win, "bagOnePoint")
    end
    if other then
        K.SetScaleKeepTop(other, sc)
        K.SavePoint(other, "bagOtherPoint")
    end
end

-- the kind of a thing, yours to say: a small menu at it
function B.KindMenu(b)
    local id = b and b.wxId
    if not id or not ns.ShowMenu then return end
    local now = type(db().bagKinds) == "table" and db().bagKinds[id] or nil
    local items = {}
    for _, k in ipairs(PICK) do
        local kind, label = k[1], k[2]
        items[#items + 1] = { (now == kind and "|cff40ff40" .. label .. " (chosen)|r") or label, function()
            if type(db().bagKinds) ~= "table" then db().bagKinds = {} end
            db().bagKinds[id] = kind
            B.Refresh()
        end }
    end
    if now then
        items[#items + 1] = { "As the game says", function()
            db().bagKinds[id] = nil
            B.Refresh()
        end }
    end
    local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or (GetItemInfo and GetItemInfo(id)) or "This"
    ns.ShowMenu(b, tostring(Plain(name) or "This") .. ": show it under", items)
end
-- What's new: more of a thing than when the bag was last shut (B.seen, by item; the first count at login). Moving
-- it between bags changes nothing; taken from the bank or bought counts as new too.
local function Counted()
    local own = { 0, 1, 2, 3, 4 }
    if REAGENT then own[#own + 1] = REAGENT end
    return Tally(own)
end
function B.Seen()   -- (all of it seen: from now only what comes after is new)
    if InCombatLockdown() then return end
    local t, slots = Counted()
    if slots > 0 then B.seen = t end
end
local function Fresh()
    B.fresh = nil
    if InCombatLockdown() then return end
    local t, slots = Counted()
    if slots <= 0 then return end
    if not B.seen then B.seen = t return end
    local f
    for id, n in pairs(t) do
        if n > (B.seen[id] or 0) then f = f or {}; f[id] = true end
    end
    B.fresh = f
end

-- the whole window again: read, painted and laid out. In a fight: left as it is, done after it.
function B.Refresh()
    if not On() then return end
    Build()
    if InCombatLockdown() then
        B.later = true
        win.wait:Show()
        win.legend:Hide()
        return
    end
    B.later, B.stale = nil, nil
    win.wait:Hide()
    win.legend:Show()
    for _, row in pairs(B.btn) do for _, b in pairs(row) do b.wxAway, b.wxPut = nil, nil end end
    Fresh()
    local parts, free = Parts()
    B.parts = parts
    B.Place()
    K.SetText(win.view, View() == "bag" and "By kind" or "By bag")
    local money = GetMoney and tonumber(Plain(GetMoney())) or 0
    win.money:SetText(free .. " free  ·  " .. Coins(money))
    B.Filter()
    -- the marks of the rest of WatchX on a bag's button (gear sets, scrolls not read): on these too
    for _, m in ipairs(ns.bagMarkers or {}) do
        local on = m.On()
        for _, row in pairs(B.btn) do
            for _, b in pairs(row) do if b.wxPut then ns.Safe("bags", m.Each, b, on) end end
        end
    end
end
-- where each thing goes, from what was last read (B.parts): nothing read or painted again – all that's needed while
-- the corner is dragged. Never in a fight.
function B.Place()
    local parts = B.parts
    if not (win and parts) or InCombatLockdown() then return end
    local y = -78
    local cols = Cols()
    local wide = PAD * 2 + cols * SIZE + (cols - 1) * GAP
    win:SetWidth(wide)
    -- Each part is a block: its line, and its slots under it. One that fills no more than a row stands beside the
    -- one before it when there's room left in that row, so short parts don't each take a row of their own. One of
    -- more rows starts at the left and has the rows to itself.
    local avail = wide - PAD * 2
    local x, band, last = 0, 0, nil   -- (where the next block starts in this row · how tall the row's blocks are · its last line)
    local function Close()
        if last then last:SetWidth(avail - last.wxX) end   -- (the row's last line: out to the edge)
        y = y - band
        x, band, last = 0, 0, nil
    end
    for i, p in ipairs(parts) do
        local h = Head(i)
        local folded = p.keys and db().bagOneNoKeys and true or false
        local n = folded and 0 or #p.list
        local rows = math.ceil(n / cols)
        local w = math.max(3, math.min(n, cols))   -- (never narrower than 3 slots: its name and count need that)
        local bw = w * SIZE + (w - 1) * GAP
        if x > 0 and (rows > 1 or p.keys or x + bw > avail) then Close() end   -- (the keys: always a line of their own)
        h.wxX = x
        h:SetWidth(bw)
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + x, y)
        h.name:SetText(p.name:upper())
        h.name:SetTextColor(p.color[1], p.color[2], p.color[3])
        h.count:SetText(p.count or "")
        h:Show()
        -- (the keys' line: a small button that folds them away, "+" to have them back – db.bagOneNoKeys)
        if p.keys and not h.fold then
            h.fold = K.Button(h, "-", 18, 14, function()
                if InCombatLockdown() then ns.Print("The keys can't be folded in a fight.") return end
                db().bagOneNoKeys = not db().bagOneNoKeys or nil
                ns.Safe("bags", B.Place)
            end)
            h.fold:SetPoint("LEFT", h.name, "RIGHT", 6, 0)
            h.fold:SetScript("OnEnter", function(self) K.Tip(self, "Keys", db().bagOneNoKeys and "Folded away. Click to show them." or "Click to fold them away.") end)
            h.fold:SetScript("OnLeave", GameTooltip_Hide)
        end
        if h.fold then
            h.fold:SetShown(p.keys and true or false)
            if p.keys then K.SetText(h.fold, folded and "+" or "-") end
            h.line:SetPoint("LEFT", (p.keys and h.fold) or h.name, "RIGHT", 8, 0)
        end
        for k, b in ipairs(p.list) do
            if folded then
                b.wxPut = nil
            else
                local col, row = (k - 1) % cols, math.floor((k - 1) / cols)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", win, "TOPLEFT", PAD + x + col * (SIZE + GAP), y - 20 - row * (SIZE + GAP))
                b:Show()
                b.wxPut = true
            end
        end
        band = math.max(band, 20 + rows * (SIZE + GAP) + 8)
        last = h
        x = x + bw + 14
        if rows > 1 or p.keys then Close() end
    end
    Close()
    -- (the keys folded away: their line is the last thing, so the foot's own line would be a second one right under it)
    local tail = parts[#parts]
    win.foot:SetShown(not (tail and tail.keys and db().bagOneNoKeys))
    for i = #parts + 1, #win.heads do win.heads[i]:Hide() end
    -- (a slot that's gone – a smaller bag put on – or not in this view: away)
    for bag, row in pairs(B.btn) do
        local n = Slots(bag)
        for slot, b in pairs(row) do
            if not b.wxPut or slot > n then b:Hide() end
        end
    end
    win:SetHeight(-y + 40)   -- (the foot: its line and the colours)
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
    local theirs = v and B.Other()   -- (not "other": that's the bank window's name in this file)
    if theirs then
        db().bagOne = false
        ns.Print(theirs .. " is loaded and has your bags. Switch it off in the AddOns list and /reload, then tick One bag again.")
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
        if other then other:Hide() end
    end
end

-- ---------------------------------------------------------------- the mailbox: "Send to <your other character>"
-- A button under the mail window: a click opens the Send tab with that character as the one it goes to – what goes
-- in the letter is yours to put there. Right-click: the next of your characters on this realm, kept as the one it
-- is from then on (db.bagMailTo). Only the characters kept here are known (logged in with One bag on).
local mailBtn
function B.Alts()
    local all = type(db().bagChars) == "table" and db().bagChars or {}
    local mine = MeKey()
    local realm = mine and (mine:match("%-(.*)$") or "") or ""
    local list = {}
    for key, rec in pairs(all) do
        if type(rec) == "table" and key ~= mine and (key:match("%-(.*)$") or "") == realm and type(rec.name) == "string" then
            list[#list + 1] = { key = key, name = rec.name }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end
function B.MailTo()
    local list = B.Alts()
    for i, a in ipairs(list) do if a.key == db().bagMailTo then return a, i, list end end
    return list[1], 1, list
end
local function MailLabel()
    if not mailBtn then return end
    local to = B.MailTo()
    K.SetText(mailBtn, to and ("Send to " .. to.name) or "Send to bank/alt")
end
function B.MailClick(self, button)
    local to, i, list = B.MailTo()
    if not to then
        ns.Print("No other character of yours is known on this realm yet. Log in on it once with One bag on.")
        return
    end
    if button == "RightButton" then
        local nxt = list[i % #list + 1]
        db().bagMailTo = nxt.key
        MailLabel()
        if #list == 1 then ns.Print(nxt.name .. " is the only other character known on this realm.")
        else ns.Print("Send to " .. nxt.name .. " from now on.") end
        if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
        return
    end
    if type(MailFrameTab_OnClick) == "function" then pcall(MailFrameTab_OnClick, nil, 2)
    elseif MailFrameTab2 and MailFrameTab2.Click then pcall(MailFrameTab2.Click, MailFrameTab2) end
    if SendMailNameEditBox and SendMailNameEditBox.SetText then SendMailNameEditBox:SetText(to.name) end
end
function B.MailShow()
    if not (On() and MailFrame) then if mailBtn then mailBtn:Hide() end return end
    if not mailBtn then
        mailBtn = K.Button(MailFrame, "Send to bank/alt", 170, 22, B.MailClick)
        mailBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        mailBtn:SetPoint("TOPLEFT", MailFrame, "BOTTOMLEFT", 8, -4)
        mailBtn:SetScript("OnEnter", function(self)
            local to = B.MailTo()
            K.Tip(self, "Send to your other character", to and ("Click: the Send tab, with " .. to.name .. " as the one it goes to.") or "None known on this realm yet.",
                "Right-click: the next of your characters, kept as the one it is from then on.")
        end)
        mailBtn:SetScript("OnLeave", GameTooltip_Hide)
    end
    MailLabel()
    mailBtn:Show()
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "MAIL_SHOW", "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "ITEM_LOCK_CHANGED", "BAG_UPDATE_COOLDOWN",
    "PLAYER_MONEY", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "GET_ITEM_INFO_RECEIVED",
    "EQUIPMENT_SETS_CHANGED" }) do   -- (what's in a set is gear: laid out again when one changes)
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
    if not db() then return end
    if e == "PLAYER_LOGIN" then
        if On() then ns.Safe("bags", B.HideGame, true) end
        return
    end
    if e == "MAIL_SHOW" then ns.Safe("bags", B.MailShow) return end
    if not On() then return end
    if e == "GET_ITEM_INFO_RECEIVED" then   -- (an icon or a level the game didn't have yet: the other window once more, a moment after)
        if other and other:IsShown() and not B.infoDue then
            B.infoDue = true
            C_Timer.After(0.5, function() B.infoDue = nil; ns.Safe("bags", B.OtherRefresh) end)
        end
        return
    end
    if e == "BANKFRAME_OPENED" then B.bankOpen = true; B.KeepSoon() return end
    if e == "BANKFRAME_CLOSED" then B.bankOpen = nil return end
    if e == "PLAYERBANKSLOTS_CHANGED" then B.KeepSoon() return end
    if e == "BAG_UPDATE_DELAYED" or e == "PLAYER_ENTERING_WORLD" or e == "PLAYER_MONEY" then B.KeepSoon() end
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
