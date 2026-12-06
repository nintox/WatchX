-- WatchX – Gear & trinkets: swap gear and trinkets without opening your bags.
--   Gear bar: a button for each slot you choose (Head, weapons, Feet …): click it to use the item (an engineering
--     helm …); hover it: what you carry for that slot – click one to wear it.
--   Trinkets you wear: your two trinkets – click to use them (in a fight too); hover: the others to swap in.
--   All your trinkets: every trinket you have, always open, where you put it – left-click: in your left trinket slot,
--     right-click: in your right one. Shift-click: in (or out of) that slot's queue.
--   Sets: what you wear saved under a name, worn again with a click (the Sets button, Settings, /wx gear <name>).
--   Trinket queue: when the trinket you wear is used (on its cooldown), the next one in its slot's queue that's ready
--     goes on – out of a fight, only for a slot you switch it on for.
--   When you mount: a set of your own (riding gloves, spurs …), or a Carrot on a Stick, worn while you ride; what you
--     wore before back when you get off.
-- The game won't change armour or trinkets in a fight (weapons it will): a swap then waits until the fight is over,
-- shown on its button. In a fight Forever hides what's in your bags from addons: the lists come from the last look
-- out of one (nothing in your bags changes in a fight but what WatchX swaps itself).
-- Buttons are the size of your action buttons to begin with: Settings > Gear & trinkets (or Unlock bars, the wheel).
local _, ns = ...
local G = {}
ns.Gear = G

local function db() return ns.db end
local function Plain(v)
    if issecretvalue and v ~= nil and issecretvalue(v) then return nil end
    return v
end
G.DEF = { gearOn = false, gearBar = true, gearActive = true, gearAll = true, gearMount = false, gearCols = 3 }
local function Opt(k)
    local d = db()
    local v = d and d[k]
    if v == nil then return G.DEF[k] end
    return v
end
function G.On() return Opt("gearOn") == true end
local function Want(k) return G.On() and Opt(k) ~= false end

-- ---------------------------------------------------------------- slots
G.SLOTS = {   -- slot ID -> its name, and what fits it (the item's equip location)
    [1] = { "Head", { INVTYPE_HEAD = true } }, [2] = { "Neck", { INVTYPE_NECK = true } },
    [3] = { "Shoulder", { INVTYPE_SHOULDER = true } }, [15] = { "Back", { INVTYPE_CLOAK = true } },
    [5] = { "Chest", { INVTYPE_CHEST = true, INVTYPE_ROBE = true } }, [9] = { "Wrist", { INVTYPE_WRIST = true } },
    [10] = { "Hands", { INVTYPE_HAND = true } }, [6] = { "Waist", { INVTYPE_WAIST = true } },
    [7] = { "Legs", { INVTYPE_LEGS = true } }, [8] = { "Feet", { INVTYPE_FEET = true } },
    [11] = { "Ring 1", { INVTYPE_FINGER = true } }, [12] = { "Ring 2", { INVTYPE_FINGER = true } },
    [13] = { "Trinket 1", { INVTYPE_TRINKET = true } }, [14] = { "Trinket 2", { INVTYPE_TRINKET = true } },
    [16] = { "Main hand", { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true } },
    [17] = { "Off hand", { INVTYPE_WEAPON = true, INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true } },
    [18] = { "Ranged", { INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true, INVTYPE_RELIC = true } },
}
G.ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 16, 17, 18 }   -- (the settings' slot ticks; trinkets: their own bar)
G.BAR_DEF = { 1, 16, 17, 18, 8 }
G.PAIR = { [11] = 12, [12] = 11, [13] = 14, [14] = 13, [16] = 17, [17] = 16 }
local WEAPON = { [16] = true, [17] = true, [18] = true }   -- (the game lets these change in a fight)
G.CARROT = 11122   -- Carrot on a Stick

function G.BarSlots()
    local t = db() and db().gearSlots
    if type(t) ~= "table" then return G.BAR_DEF end
    return t
end
function G.SetBarSlot(slot, on)
    local cur, t = G.BarSlots(), {}
    for _, s in ipairs(G.ORDER) do
        local has = false
        for _, x in ipairs(cur) do if x == s then has = true end end
        if s == slot then has = on end
        if has then t[#t + 1] = s end
    end
    db().gearSlots = t
    G.Layout()
end

-- each character's own: its sets, queues, what to wear on a mount (the items are its own)
function G.Char()
    local d = db()
    local key = (Plain(UnitName("player")) or "?") .. "-" .. (Plain(GetRealmName and GetRealmName()) or "")
    d.gearChars = type(d.gearChars) == "table" and d.gearChars or {}
    local c = d.gearChars[key]
    if type(c) ~= "table" then c = {}; d.gearChars[key] = c end
    c.sets = type(c.sets) == "table" and c.sets or {}
    c.queue = type(c.queue) == "table" and c.queue or {}
    c.queue[13] = type(c.queue[13]) == "table" and c.queue[13] or {}
    c.queue[14] = type(c.queue[14]) == "table" and c.queue[14] or {}
    return c
end

-- ---------------------------------------------------------------- what you wear and carry
local function Worn(slot)
    local ok, id = pcall(GetInventoryItemID, "player", slot)
    return ok and tonumber(Plain(id)) or nil
end
G.Worn = Worn
local function Loc(itemID)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not (f and itemID) then return nil end
    local ok, _, _, _, loc = pcall(f, itemID)
    return ok and Plain(loc) or nil
end
G.Loc = Loc
function G.Icon(itemID)
    local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    if not (f and itemID) then return nil end
    local ok, t = pcall(f, itemID)
    return ok and Plain(t) or nil
end
function G.Name(itemID)
    local f = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
    if not (f and itemID) then return nil end
    local ok, n = pcall(f, itemID)
    n = ok and Plain(n) or nil
    return type(n) == "string" and n or ("item " .. tostring(itemID))
end
-- your bags, read out of a fight (in one Forever hides them): item ID -> { { bag, slot }, … }, and each bag slot
G.bags, G.free = {}, {}
function G.Scan()
    if InCombatLockdown() then G.dirty = true return end
    G.dirty = nil
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return end
    local bags, free = {}, {}
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local okN, n = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, (okN and tonumber(Plain(n)) or 0) do
            local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
            local id = ok and type(info) == "table" and tonumber(Plain(info.itemID)) or nil
            if id then
                bags[id] = bags[id] or {}
                table.insert(bags[id], { bag, slot })
            elseif ok then
                free[#free + 1] = { bag, slot }
            end
        end
    end
    G.bags, G.free = bags, free
    G.list = nil
end
local function InBags(id) local t = G.bags[id] return t and t[1] end
-- what you carry for a slot (not what you wear there), each once, by name
function G.ForSlot(slot)
    local fits = G.SLOTS[slot] and G.SLOTS[slot][2]
    if not fits then return {} end
    local out = {}
    local dual = slot ~= 17 or (CanDualWield and select(2, pcall(CanDualWield)) == true) or not CanDualWield
    for id in pairs(G.bags) do
        local loc = Loc(id)
        if loc and fits[loc] and (slot ~= 17 or loc ~= "INVTYPE_WEAPON" or dual) then out[#out + 1] = id end
    end
    table.sort(out, function(a, b) return G.Name(a) < G.Name(b) end)
    return out
end
-- every trinket you have: worn ones first (left, right), then your bags' (kept until your bags or gear change: it's
-- asked on every cooldown change, in a fight often)
function G.Trinkets()
    local w13, w14 = Worn(13), Worn(14)
    if G.list and G.list.w13 == w13 and G.list.w14 == w14 then return G.list end
    local t, seen = { w13 = w13, w14 = w14 }, {}
    for _, s in ipairs({ 13, 14 }) do
        local id = Worn(s)
        if id and not seen[id] then seen[id] = true; t[#t + 1] = id end
    end
    local bag = {}
    for id in pairs(G.bags) do if not seen[id] and Loc(id) == "INVTYPE_TRINKET" then seen[id] = true; bag[#bag + 1] = id end end
    table.sort(bag, function(a, b) return G.Name(a) < G.Name(b) end)
    for _, id in ipairs(bag) do t[#t + 1] = id end
    G.list = t
    return t
end

-- time left on an item's cooldown (worn: its slot's; carried: the item's)
function G.Left(id, slot)
    local s, d
    if slot then
        local ok, a, b = pcall(GetInventoryItemCooldown, "player", slot)
        if ok then s, d = Plain(a), Plain(b) end
    else
        local f = (C_Item and C_Item.GetItemCooldown) or (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
        if f then local ok, a, b = pcall(f, id); if ok then s, d = Plain(a), Plain(b) end end
    end
    s, d = tonumber(s) or 0, tonumber(d) or 0
    if s <= 0 or d <= 1.5 then return 0, 0, 0 end
    return math.max(0, s + d - GetTime()), s, d
end

-- ---------------------------------------------------------------- wearing: one swap at a time, the game's locks let go
G.todo, G.pending = {}, {}
local function Locked(slot)
    if not IsInventoryItemLocked then return false end
    local ok, v = pcall(IsInventoryItemLocked, slot)
    return ok and Plain(v) == true
end
-- wear an item in a slot (now, or after the fight for armour and trinkets). quiet: no line in the chat
function G.Equip(id, slot, quiet)
    id, slot = tonumber(id), tonumber(slot)
    if not (id and slot) then return false end
    if Worn(slot) == id then G.pending[slot] = nil; G.Paint() return true end
    if InCombatLockdown() and not WEAPON[slot] then
        G.pending[slot] = id
        if not quiet then ns.Print("Gear: " .. G.Name(id) .. " goes on when the fight is over.") end
        G.Paint()
        return true
    end
    G.pending[slot] = nil
    for i = #G.todo, 1, -1 do if G.todo[i].slot == slot then table.remove(G.todo, i) end end
    G.todo[#G.todo + 1] = { id = id, slot = slot }
    G.Run()
    return true
end
function G.Run()
    if G.busy or #G.todo == 0 then return end
    if (UnitIsDeadOrGhost and Plain(UnitIsDeadOrGhost("player")) == true) then return end   -- (PLAYER_UNGHOST / ALIVE: again)
    local t = table.remove(G.todo, 1)
    local slot, id = t.slot, t.id
    if Worn(slot) == id then return G.Run() end
    if InCombatLockdown() and not WEAPON[slot] then G.pending[slot] = id; G.Paint() return G.Run() end
    if ClearCursor and CursorHasItem and CursorHasItem() then ClearCursor() end
    local other = G.PAIR[slot]
    local at = InBags(id)
    if other and Worn(other) == id and not at then
        PickupInventoryItem(other)   -- (from the other ring / trinket / hand: the two change places)
        PickupInventoryItem(slot)
    elseif at then
        local was = Worn(slot)
        C_Container.PickupContainerItem(at[1], at[2])
        PickupInventoryItem(slot)
        -- (what was worn is in that bag slot now – known at once, for the next swap in a fight)
        local list = G.bags[id]
        if list then table.remove(list, 1); if #list == 0 then G.bags[id] = nil end end
        if was then G.bags[was] = G.bags[was] or {}; table.insert(G.bags[was], 1, { at[1], at[2] }) end
        G.list = nil
    else
        if not t.quiet then ns.Print("Gear: " .. G.Name(id) .. " isn't in your bags.") end
        return G.Run()
    end
    if ClearCursor and CursorHasItem and CursorHasItem() then ClearCursor() end   -- (the game said no: nothing left in your hand)
    G.busy = true
    local tries = 0
    local function wait()
        tries = tries + 1
        if tries < 30 and Locked(slot) then C_Timer.After(0.1, wait) return end
        G.busy = nil
        G.Run()
        if #G.todo == 0 then G.Scan(); G.Paint() end
    end
    C_Timer.After(0.1, wait)
end
-- after the fight: what waited
function G.AfterFight()
    if G.dirty then G.Scan() end
    local slots = {}
    for s in pairs(G.pending) do slots[#slots + 1] = s end
    table.sort(slots)
    for _, s in ipairs(slots) do
        local id = G.pending[s]
        G.pending[s] = nil
        G.todo[#G.todo + 1] = { id = id, slot = s }
    end
    G.Run()
    G.Paint()
end

-- ---------------------------------------------------------------- sets
function G.SetNames()
    local t = {}
    for name in pairs(G.Char().sets) do t[#t + 1] = name end
    table.sort(t, function(a, b) return a:lower() < b:lower() end)
    return t
end
function G.Save(name)
    name = ns.Trim and ns.Trim(tostring(name or "")) or tostring(name or "")
    if name == "" then return false end
    local items = {}
    for slot in pairs(G.SLOTS) do items[slot] = Worn(slot) end
    local icon = G.Icon(items[16] or items[5] or items[1] or 0) or "Interface\\Icons\\INV_Chest_Chain"
    G.Char().sets[name] = { items = items, icon = icon }
    ns.Print("Gear: what you wear saved as |cffffd100" .. name .. "|r – /wx gear " .. name .. " wears it.")
    G.Paint()
    if ns.RefreshGearPage then ns.RefreshGearPage() end
    return true
end
function G.Delete(name)
    G.Char().sets[name] = nil
    local c = G.Char()
    if c.mountSet == name then c.mountSet = nil end
    if ns.RefreshGearPage then ns.RefreshGearPage() end
end
-- its name, any case
function G.Find(name)
    name = tostring(name or ""):lower()
    for n in pairs(G.Char().sets) do if n:lower() == name then return n end end
end
-- the slots in order (weapons first: the main hand before the off hand – a two-hander takes both)
local WEAR_ORDER = { 16, 17, 18, 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14 }
function G.Wear(name, quiet)
    if not InCombatLockdown() and not G.busy then G.Scan() end   -- (the module off: its bags not looked at yet)
    local n = G.Find(name)
    local set = n and G.Char().sets[n]
    if not set then ns.Print("Gear: no set called \"" .. tostring(name) .. "\" – Settings > Gear & trinkets.") return false end
    local waits = 0
    for _, slot in ipairs(WEAR_ORDER) do
        local id = set.items and tonumber(set.items[slot])
        if id and Worn(slot) ~= id then
            if InCombatLockdown() and not WEAPON[slot] then waits = waits + 1 end
            G.Equip(id, slot, true)
        end
    end
    G.Char().last = n
    if not quiet then
        ns.Print("Gear: wearing |cffffd100" .. n .. "|r" .. (waits > 0 and (" – " .. waits .. " piece" .. (waits > 1 and "s" or "") .. " when the fight is over.") or "."))
    end
    return true
end
-- is a set what you wear now?
function G.Wearing(name)
    local set = G.Char().sets[name]
    if not set then return false end
    for slot, id in pairs(set.items or {}) do if tonumber(id) and Worn(tonumber(slot)) ~= tonumber(id) then return false end end
    return true
end

-- ---------------------------------------------------------------- the trinket queue
function G.Queue(slot) return G.Char().queue[slot] end
function G.InQueue(slot, id)
    for i, x in ipairs(G.Queue(slot)) do if x == id then return i end end
end
function G.ToggleQueue(slot, id)
    local q, i = G.Queue(slot), G.InQueue(slot, id)
    if i then table.remove(q, i) else q[#q + 1] = id end
    G.Paint()
    if ns.RefreshGearPage then ns.RefreshGearPage() end
end
function G.MoveQueue(slot, i, d)
    local q = G.Queue(slot)
    local j = i + d
    if not (q[i] and q[j]) then return end
    q[i], q[j] = q[j], q[i]
    if ns.RefreshGearPage then ns.RefreshGearPage() end
end
function G.AutoOn(slot) return G.On() and G.Char()["auto" .. slot] == true end
function G.SetAuto(slot, v)
    G.Char()["auto" .. slot] = v and true or nil
    G.Tick()
end
-- its buff still on you (the trinket's Use: spell, by name): not swapped out yet
local function BuffUp(id)
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    local by = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
    if not (f and by) then return false end
    local ok, name = pcall(f, id)
    name = ok and Plain(name) or nil
    if type(name) ~= "string" then return false end
    local ok2, a = pcall(by, "player", name, "HELPFUL")
    return ok2 and type(a) == "table"
end
-- once a second out of a fight, while a slot's queue is on: the trinket you wear used (its cooldown over 30 s), its
-- buff gone – the first in the queue that's ready (or nearly: putting one on starts 30 s anyway) goes on
G.READY = 30
function G.Check(slot)
    if not G.AutoOn(slot) or InCombatLockdown() or G.busy or #G.todo > 0 or G.pending[slot] then return end
    if G.mounted then return end   -- (riding: the mount's gear stays)
    local cur = Worn(slot)
    if cur and G.Left(cur, slot) <= G.READY then return end
    if cur and BuffUp(cur) then return end
    local other = Worn(G.PAIR[slot])
    for _, id in ipairs(G.Queue(slot)) do
        if id ~= cur and id ~= other and InBags(id) and G.Left(id) <= G.READY then
            G.Equip(id, slot, true)
            return id
        end
    end
end
local ticker
function G.Tick()
    local want = G.AutoOn(13) or G.AutoOn(14)
    if want and not ticker and C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(1, function() ns.Safe("gear", G.Check, 13); ns.Safe("gear", G.Check, 14) end)
    elseif not want and ticker then
        ticker:Cancel(); ticker = nil
    end
end

-- ---------------------------------------------------------------- on a mount
-- what goes on: your riding set's riding pieces – its hands (riding gloves), feet (spurs) and trinkets (a carrot) –
-- or (none chosen) a Carrot on a Stick in your right trinket slot
G.RIDE = { 8, 10, 13, 14 }
function G.MountItems()
    local c = G.Char()
    local set = c.mountSet and c.sets[c.mountSet]
    local t = {}
    if set then
        for _, slot in ipairs(G.RIDE) do
            local id = set.items and tonumber(set.items[slot])
            if id then t[slot] = id end
        end
    elseif InBags(G.CARROT) or Worn(13) == G.CARROT or Worn(14) == G.CARROT then
        t[Worn(13) == G.CARROT and 13 or 14] = G.CARROT
    end
    return t
end
local function Mounted()
    if not IsMounted then return false end
    local ok, v = pcall(IsMounted)
    return ok and Plain(v) == true
end
function G.Mount()
    if not Want("gearMount") then G.mounted = Mounted() return end
    local now = Mounted()
    if now == (G.mounted or false) then return end
    G.mounted = now
    local c = G.Char()
    if now then
        c.before = {}
        for slot, id in pairs(G.MountItems()) do
            if Worn(slot) ~= id then
                c.before[slot] = Worn(slot) or false
                G.Equip(id, slot, true)
            end
        end
    elseif type(c.before) == "table" then
        for slot, id in pairs(c.before) do
            if id then G.Equip(id, slot, true) end
        end
        c.before = nil
    end
end

-- ---------------------------------------------------------------- the buttons
-- Your action buttons as they are on screen: the game's button is the icon, its edge drawn round it, 4 outside (an
-- icon of 36: 44 seen – as the teleports button). Each button here is that box, edge and all, and as far from the
-- next as theirs (their step), so a row of them sits exactly over a row of yours. Buttons packed tighter than their
-- edges (an edge inside the button): the button itself. None to be seen: 44, 4 apart.
G.OUT = 4
function G.Grid()
    local ok, bw, _, gx = false, nil, nil, nil
    if ns.ActionGrid then ok, bw, _, gx = pcall(ns.ActionGrid) end
    if ok and type(bw) == "number" and bw >= 16 then
        local out = (gx or 0) >= 2 * G.OUT and G.OUT or 0
        G.grid = { bw + 2 * out, (gx or 4) - 2 * out, out }
    end
    return G.grid and G.grid[1] or 44, G.grid and G.grid[2] or 4, G.grid and G.grid[3] or 0
end
function G.Base() return math.floor(G.Grid() + 0.5) end
function G.Size()   -- (a button's box: the icon and its edge)
    local v = tonumber(Opt("gearSize"))
    if v then return math.max(24, math.min(80, v)) end
    return (G.Grid())
end
function G.Gap()   -- (a size of your own too: your bars' spacing between the edges)
    local _, g = G.Grid()
    return math.max(0, g)
end
local EDGE_PAD = 4   -- (each button: the icon and an edge of 4 round it, as the teleports button)

local K
local function Skin(b, secure)
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetPoint("TOPLEFT", EDGE_PAD, -EDGE_PAD); b.back:SetPoint("BOTTOMRIGHT", -EDGE_PAD, EDGE_PAD)
    b.back:SetColorTexture(0, 0, 0, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", EDGE_PAD, -EDGE_PAD); b.icon:SetPoint("BOTTOMRIGHT", -EDGE_PAD, EDGE_PAD)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetPoint("TOPLEFT", EDGE_PAD, -EDGE_PAD); b.cd:SetPoint("BOTTOMRIGHT", -EDGE_PAD, EDGE_PAD)
    if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(false) end
    b.frame = CreateFrame("Frame", nil, b)
    b.frame:SetAllPoints(b)
    b.frame:SetFrameLevel(b:GetFrameLevel() + 2)
    if K.Backdrop(b.frame, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 }) then
        b.frame:SetBackdropBorderColor(K.EDGE[1], K.EDGE[2], K.EDGE[3], 1)
    end
    b.tag = b.frame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.tag:SetPoint("TOPLEFT", b, "TOPLEFT", EDGE_PAD + 1, -EDGE_PAD - 1)
    b.badge = b.frame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.badge:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -EDGE_PAD - 1, EDGE_PAD + 1)
    b.wait = b.frame:CreateTexture(nil, "OVERLAY")   -- (a swap waiting for the fight to end)
    b.wait:SetSize(14, 14)
    b.wait:SetPoint("TOPRIGHT", b, "TOPRIGHT", -EDGE_PAD + 2, -EDGE_PAD + 2)
    b.wait:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
    b.wait:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", EDGE_PAD, -EDGE_PAD); hl:SetPoint("BOTTOMRIGHT", -EDGE_PAD, EDGE_PAD)
    hl:SetColorTexture(1, 1, 1, 0.15)
end
local function SetCd(b, s, d)
    if s and d and s > 0 and d > 1.5 then b.cd:SetCooldown(s, d); b.cd:Show() else b.cd:Hide() end
end

-- a holder you drag (Unlock bars), its buttons in it; in Unlock a box over it takes the drag (its buttons don't)
local function Holder(name, point, def, label)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetSize(60, 60)
    K.LoadPoint(f, point, def)
    f:SetScale(K.ClampScale(db()[point .. "Scale"]))
    f.pointKey, f.title = point, label
    f.box = CreateFrame("Frame", nil, f)
    f.box:SetAllPoints()
    f.box:SetFrameLevel(f:GetFrameLevel() + 20)
    K.Flat(f.box, 0.45)
    f.box:EnableMouse(true)
    f.box:RegisterForDrag("LeftButton")
    f.box:Hide()
    if ns.MoveHover then ns.MoveHover(f.box) end
    f:SetScript("OnDragStart", function(self) if ns.IsMoving and ns.IsMoving() and not InCombatLockdown() then self.dragging = true; self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        -- near your action bars: in their grid (a button's width and their gap apart); else lined up with the others
        if not G.SnapGrid(self) and ns.Snap then ns.Snap(self) end
        K.SavePoint(self, point)
    end)
    f.box:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
    f.box:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
    f.box:EnableMouseWheel(true)
    f.box:SetScript("OnMouseWheel", function(_, delta)
        if not (ns.IsMoving and ns.IsMoving()) or InCombatLockdown() then return end
        K.Rescale(f, point .. "Scale", delta)
        K.SavePoint(f, point)
        G.Label(f)
    end)
    return f
end
-- let go near your action buttons (its buttons their size): its first button onto their grid – in a row of theirs, or
-- one over or under, each button on one of theirs. True if it did.
function G.SnapGrid(f)
    if not ns.ActionGrid then return false end
    local ok, bw, bh, gx, list = pcall(ns.ActionGrid)
    if not ok or not bw or type(list) ~= "table" then return false end
    local _, _, out = G.Grid()
    local sc = f:GetScale() or 1
    if math.abs(G.Size() * sc - (bw + 2 * out)) > 1.5 then return false end   -- (sized by the wheel: not their size)
    local l, t = f:GetLeft(), f:GetTop()
    if not (l and t) then return false end
    l, t = l * sc + out, t * sc - out   -- (where its first button's icon is: the game's button's place)
    local sx, sy = bw + gx, bh + gx
    local near, nd
    for _, o in ipairs(list) do
        if math.abs((o[3] - o[1]) - bw) < 1.5 then
            local d = math.max(math.abs(o[1] - l), math.abs(o[2] - t))
            if not nd or d < nd then near, nd = o, d end
        end
    end
    if not near or nd > math.max(sx, sy) * 1.6 then return false end
    local nl = near[1] + math.floor((l - near[1]) / sx + 0.5) * sx
    local nt = near[2] + math.floor((t - near[2]) / sy + 0.5) * sy
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (nl - out) / sc, (nt + out) / sc)
    return true
end
function G.Label(f)
    if f and f.label then
        f.label:Set(f, "|cffffd100" .. f.title .. "|r · drag to move · wheel: size (" .. math.floor(f:GetScale() * 100 + 0.5) .. "%)")
    end
end

-- what you carry for a slot, over (or under) its button: click one to wear it
local fly
local function Fly()
    if fly then return fly end
    fly = CreateFrame("Frame", "WatchXGearFlyout", UIParent)
    fly:SetFrameStrata("DIALOG")
    fly:SetClampedToScreen(true)
    fly:EnableMouse(true)
    fly.btns = {}
    fly:Hide()
    fly:SetScript("OnUpdate", function(self, el)   -- (only while it's open: away once the mouse is off it and its button)
        self.t = (self.t or 0) + el
        if self.t < 0.2 then return end
        self.t = 0
        if not (self:IsMouseOver() or (self.owner and self.owner:IsMouseOver())) then self:Hide() end
    end)
    return fly
end
function G.ShowFly(owner, slot)
    if not owner or (ns.IsMoving and ns.IsMoving()) then return end
    local list = G.ForSlot(slot)
    local f = Fly()
    if #list == 0 then f:Hide() return end
    local size = G.Size()
    f:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
    for i, id in ipairs(list) do
        local b = f.btns[i]
        if not b then
            b = CreateFrame("Button", nil, f)
            Skin(b)
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            b:SetScript("OnClick", function(self, btn)
                local s = self.slot
                if (s == 13 or s == 14) and btn == "RightButton" then s = G.PAIR[s] end
                G.Equip(self.id, s)
                f:Hide()
            end)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                pcall(GameTooltip.SetItemByID, GameTooltip, self.id)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            f.btns[i] = b
        end
        b.id, b.slot = id, slot
        b:SetSize(size, size)
        b.icon:SetTexture(G.Icon(id))
        local left, s, d = G.Left(id)
        SetCd(b, left > 0 and s or nil, d)
        b.tag:SetText(""); b.badge:SetText(""); b.wait:Hide()
        b:Show()
    end
    for i = #list + 1, #f.btns do f.btns[i]:Hide() end
    -- up from a button low on the screen, down from one high up; a row of 6, then the next
    local per = math.min(6, #list)
    local rows = math.ceil(#list / per)
    f:SetSize(per * (size + 2), rows * (size + 2))
    local up = (owner:GetBottom() or 0) * owner:GetEffectiveScale() < (UIParent:GetHeight() * UIParent:GetEffectiveScale()) / 2
    for i, b in ipairs(f.btns) do
        if i > #list then break end
        local c, r = (i - 1) % per, math.floor((i - 1) / per)
        b:ClearAllPoints()
        b:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", f, up and "BOTTOMLEFT" or "TOPLEFT", c * (size + 2), (up and 1 or -1) * r * (size + 2))
    end
    -- placed by the button's spot on the screen (not anchored to it: the button is the game's guarded kind)
    local l, t, bt = owner:GetLeft(), owner:GetTop(), owner:GetBottom()
    local k = owner:GetEffectiveScale() / f:GetEffectiveScale()
    f:ClearAllPoints()
    if up then f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * k, t * k + 2)
    else f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * k, bt * k - 2) end
    f.owner = owner
    f.t = 0
    f:Show()
end

-- a button for a slot you wear: the game's own kind (click: use it – in a fight too); hover: what to swap in
local function SlotButton(parent, slot, name)
    local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("type", "item")
    b:SetAttribute("item", tostring(slot))
    b.slot = slot
    Skin(b, true)
    b:HookScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if not pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", self.slot) or not Worn(self.slot) then
            GameTooltip:SetText(G.SLOTS[self.slot][1] .. ": empty")
        end
        GameTooltip:AddLine("Click: use it · hover: the others you carry – click one to wear it", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
        G.ShowFly(self, self.slot)
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end
local function PaintSlot(b)
    local id = Worn(b.slot)
    local want = G.pending[b.slot]
    b.icon:SetTexture(want and G.Icon(want) or (id and G.Icon(id)) or (GetInventoryItemTexture and select(2, pcall(GetInventoryItemTexture, "player", b.slot))) or nil)
    b.icon:SetDesaturated(want ~= nil)
    b.wait:SetShown(want ~= nil)
    if not id and not want then b.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot") end
    local _, s, d = G.Left(id, b.slot)
    SetCd(b, s, d)
end

-- ---------------------------------------------------------------- the three bars
local bar, active, all, sets
local function Lay(holder, btns, n, cols)
    local size, GAP = G.Size(), G.Gap()
    cols = math.max(1, math.min(cols, math.max(1, n)))
    local rows = math.max(1, math.ceil(n / cols))
    for i, b in ipairs(btns) do
        if i <= n then
            local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
            b:SetSize(size, size)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", holder, "TOPLEFT", c * (size + GAP), -r * (size + GAP))
        end
    end
    holder:SetSize(math.max(size, cols * (size + GAP) - GAP), math.max(size, rows * (size + GAP) - GAP))
end

-- the gear bar: the Sets button first, then a button for each slot you chose
local function BuildBar()
    if bar then return bar end
    bar = Holder("WatchXGearBar", "gearBarPoint", { "BOTTOM", "BOTTOM", -260, 140 }, "Gear bar")
    bar.btns = {}
    sets = CreateFrame("Button", "WatchXGearSets", bar)
    Skin(sets)
    sets.icon:SetTexture("Interface\\Icons\\INV_Chest_Chain_15")
    sets:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    sets:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then ns.OpenWindow("gear") return end
        G.SetsMenu(self)
    end)
    sets:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Gear sets")
        local c = G.Char()
        GameTooltip:AddLine(c.last and ("Last worn: " .. c.last) or "None worn yet", 1, 1, 1)
        GameTooltip:AddLine("Click: wear one · right-click: your sets (save, delete)", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    sets:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return bar
end
function G.SetsMenu(anchor)
    local items = {}
    for _, n in ipairs(G.SetNames()) do
        local s = G.Char().sets[n]
        local tick = G.Wearing(n) and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or ""
        items[#items + 1] = { tick .. "|T" .. tostring(s.icon) .. ":14:14:0:0:64:64:5:59:5:59|t " .. n, function() G.Wear(n) end }
    end
    if #items == 0 then items[#items + 1] = { "|cff9d9d9dNo sets yet|r", function() end } end
    items[#items + 1] = { "", head = true }
    items[#items + 1] = { "Save what I wear …", function() G.AskSave() end }
    items[#items + 1] = { "Your sets (settings)", function() ns.OpenWindow("gear") end }
    ns.ShowMenu(anchor, "Wear a set", items)
end
StaticPopupDialogs["WATCHX_GEARSAVE"] = {
    text = "Save what you wear as a set – its name:",
    button1 = SAVE or "Save", button2 = CANCEL,
    hasEditBox = true, maxLetters = 24,
    OnShow = function(self)
        local e = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if e then e:SetText(G.Char().last or ""); e:HighlightText() end
    end,
    OnAccept = function(self)
        local e = self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
        if e then G.Save(e:GetText()) end
    end,
    EditBoxOnEnterPressed = function(self)
        G.Save(self:GetText())
        self:GetParent():Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
function G.AskSave() StaticPopup_Show("WATCHX_GEARSAVE") end
local function BuildActive()
    if active then return active end
    active = Holder("WatchXGearTrinkets", "gearActivePoint", { "BOTTOM", "BOTTOM", 0, 140 }, "Trinkets you wear")
    active.btns = { SlotButton(active, 13, "WatchXGearTrinket1"), SlotButton(active, 14, "WatchXGearTrinket2") }
    return active
end
-- all your trinkets: left-click the left slot, right-click the right one; Shift: that slot's queue
local function GridButton(i)
    local b = CreateFrame("Button", nil, all)
    Skin(b)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, btn)
        if not self.id or (ns.IsMoving and ns.IsMoving()) then return end
        local slot = btn == "RightButton" and 14 or 13
        if IsShiftKeyDown() then G.ToggleQueue(slot, self.id) return end
        G.Equip(self.id, slot)
    end)
    b:SetScript("OnEnter", function(self)
        if not self.id or (ns.IsMoving and ns.IsMoving()) then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        pcall(GameTooltip.SetItemByID, GameTooltip, self.id)
        GameTooltip:AddLine("Left-click: left trinket slot · right-click: right slot", 0.6, 0.6, 0.6, true)
        GameTooltip:AddLine("Shift-click: in or out of that slot's queue", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    all.btns[i] = b
    return b
end
local function BuildAll()
    if all then return all end
    all = Holder("WatchXGearAll", "gearAllPoint", { "RIGHT", "RIGHT", -200, -40 }, "All your trinkets")
    all.btns = {}
    return all
end

-- out of a fight: which buttons, where, how big (a guarded button can't be moved or shown in a fight)
function G.Layout()
    if not db() then return end
    if InCombatLockdown() then G.layoutLater = true return end
    G.layoutLater = nil
    K = K or ns.Kit
    local moving = G.moving
    -- the gear bar
    if Want("gearBar") then
        BuildBar()
        local n = 0
        local slots = G.BarSlots()
        local list = { sets }
        for i, slot in ipairs(slots) do
            local b = bar.btns[slot]
            if not b then b = SlotButton(bar, slot, "WatchXGearSlot" .. slot); bar.btns[slot] = b end
            list[#list + 1] = b
        end
        for slot, b in pairs(bar.btns) do
            local on = false
            for _, s in ipairs(slots) do if s == slot then on = true end end
            b:SetShown(on)
        end
        n = #list
        Lay(bar, list, n, n)
        sets:Show()
        bar:Show()
    elseif bar then bar:Hide() end
    -- the two trinkets you wear
    if Want("gearActive") then
        BuildActive()
        Lay(active, active.btns, 2, 2)
        active:Show()
    elseif active then active:Hide() end
    -- all your trinkets
    if Want("gearAll") then
        BuildAll()
        local list = G.Trinkets()
        local n = math.max(#list, moving and 6 or 0)
        for i = 1, n do if not all.btns[i] then GridButton(i) end end
        for i, b in ipairs(all.btns) do b:SetShown(i <= n) end
        Lay(all, all.btns, math.max(n, 1), tonumber(Opt("gearCols")) or 3)
        all:SetShown(n > 0)
    elseif all then all:Hide() end
    G.Paint()
end
-- what's on each button now (in a fight too: pictures, cooldowns, what waits)
function G.Paint()
    if not db() then return end
    K = K or ns.Kit
    if bar and bar:IsShown() then
        for _, b in pairs(bar.btns) do if b:IsShown() then PaintSlot(b) end end
        local last = G.Char().last
        local s = last and G.Char().sets[last]
        sets.icon:SetTexture(s and s.icon or "Interface\\Icons\\INV_Chest_Chain_15")
        sets.tag:SetText("")
    end
    if active and active:IsShown() then for _, b in ipairs(active.btns) do PaintSlot(b) end end
    if all and all:IsShown() then
        local list = G.Trinkets()
        local w13, w14 = Worn(13), Worn(14)
        local p13, p14 = G.pending[13], G.pending[14]
        for i, b in ipairs(all.btns) do
            local id = list[i]
            b.id = id
            if id then
                b.icon:SetTexture(G.Icon(id))
                b.icon:SetDesaturated(false)
                b.tag:SetText(id == w13 and "|cffffd100L|r" or id == w14 and "|cffffd100R|r" or "")
                local q13, q14 = G.InQueue(13, id), G.InQueue(14, id)
                b.badge:SetText((q13 and ("|cff80c0ffL" .. q13 .. "|r") or "") .. (q14 and ((q13 and " " or "") .. "|cffff9f60R" .. q14 .. "|r") or ""))
                b.wait:SetShown(id == p13 or id == p14)
                local left, s, d
                if id == w13 then left, s, d = G.Left(id, 13) elseif id == w14 then left, s, d = G.Left(id, 14) else left, s, d = G.Left(id) end
                SetCd(b, s, d)
                if b.frame.SetBackdropBorderColor then
                    if id == w13 or id == w14 then b.frame:SetBackdropBorderColor(1, 0.82, 0.2, 1)
                    else b.frame:SetBackdropBorderColor(K.EDGE[1], K.EDGE[2], K.EDGE[3], 1) end
                end
            elseif b:IsShown() then   -- (Unlock: a spot for one)
                b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                b.tag:SetText(""); b.badge:SetText(""); b.wait:Hide(); b.cd:Hide()
            end
        end
    end
end

-- Unlock bars: each one shown (a few made-up spots for the trinkets), a box over it to drag, the wheel sizes it
function G.Move(on)
    if not G.On() then return end
    K = K or ns.Kit
    if on and InCombatLockdown() then return end
    G.moving = on
    G.Layout()
    for _, f in ipairs({ bar, active, all }) do
        if f and f:IsShown() then
            f.box:SetShown(on)
            if on then
                f.label = f.label or K.MakeLabel(f:GetName() .. "Label")
                G.Label(f)
            else
                if f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
                if f.label then f.label:Hide() end
            end
        elseif f then
            f.box:Hide()
            if f.label then f.label:Hide() end
        end
    end
end
ns.GearMove = G.Move
function G.Frames() return bar, active, all end   -- (tests)

function G.Set(v)
    db().gearOn = v and true or false
    if v then G.Scan() end
    G.Layout()
    G.Tick()
    if ns.RefreshGearPage then ns.RefreshGearPage() end
end
function G.SetOpt(k, v)
    db()[k] = v
    G.Layout()
    if ns.IsMoving and ns.IsMoving() then G.Move(true) end
end

-- /wx gear [name | save <name>]
function G.Slash(rest)
    rest = ns.Trim and ns.Trim(tostring(rest or "")) or tostring(rest or "")
    if rest == "" then ns.OpenWindow("gear") return end
    local name = rest:match("^save%s+(.+)$")
    if name then G.Save(name) return end
    G.Wear(rest)
end

-- ---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "BAG_UPDATE_COOLDOWN", "PLAYER_UNGHOST", "PLAYER_ALIVE", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
pcall(ev.RegisterEvent, ev, "PLAYER_MOUNT_DISPLAY_CHANGED")
pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player")
ev:SetScript("OnEvent", function(_, e)
    if not db() or not G.On() then return end
    K = K or ns.Kit
    if e == "PLAYER_ENTERING_WORLD" then
        G.Scan(); G.mounted = Mounted()
        ns.Safe("gear", G.Layout); G.Tick()
        -- (your action bars put in place a moment after: their size and spacing read again then)
        C_Timer.After(2, function() if G.On() then ns.Safe("gear", G.Layout) end end)
    elseif e == "BAG_UPDATE_DELAYED" or e == "GET_ITEM_INFO_RECEIVED" then
        if G.busy then return end
        G.Scan()
        if all and Want("gearAll") and #G.Trinkets() ~= (all.n or -1) then all.n = #G.Trinkets(); ns.Safe("gear", G.Layout)
        else ns.Safe("gear", G.Paint) end
    elseif e == "PLAYER_EQUIPMENT_CHANGED" then
        if not G.busy then G.Scan() end
        ns.Safe("gear", G.Paint)
    elseif e == "PLAYER_REGEN_DISABLED" then
        G.Scan()   -- (the last look before the bags are hidden)
    elseif e == "PLAYER_REGEN_ENABLED" then
        if G.layoutLater then ns.Safe("gear", G.Layout) end
        ns.Safe("gear", G.AfterFight)
        ns.Safe("gear", G.Mount)
    elseif e == "BAG_UPDATE_COOLDOWN" then
        ns.Safe("gear", G.Paint)
    elseif e == "PLAYER_UNGHOST" or e == "PLAYER_ALIVE" then
        ns.Safe("gear", G.Run)
    elseif e == "PLAYER_MOUNT_DISPLAY_CHANGED" or e == "UNIT_AURA" then
        if Opt("gearMount") == true and Mounted() ~= (G.mounted or false) then ns.Safe("gear", G.Mount) end
    end
end)

-- ---------------------------------------------------------------- its page (Your bars > Gear & trinkets)
function ns.BuildGearSettings()
    K = K or ns.Kit
    local page = CreateFrame("Frame", "WatchXGearOptions", UIParent)
    page:Hide()
    local L, y, refresh = 20, -50, {}
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Gear & trinkets")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("swap gear and trinkets without your bags · sets · a trinket queue")
    local function heading(t)
        local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 8)
        h:SetText(t)
        y = y - 28
        return h
    end
    local function switch(lab, hint, get, set, x, w)
        local cb, _, rowH = ns.SwitchRow(page, x or (L - 4), y + 2, lab, hint, w)
        cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); for _, fn in ipairs(refresh) do fn() end end)
        refresh[#refresh + 1] = function() cb:SetChecked(get() and true or false) end
        y = y - rowH
        return cb
    end
    page.on = switch("Gear & trinkets", "the bars below, the sets, the queue  ·  Unlock bars: move and size each",
        function() return G.On() end, G.Set)
    page.bar = switch("Gear bar", "a button for each slot ticked below – click: use it · hover: swap it  ·  first: your sets",
        function() return Opt("gearBar") ~= false end, function(v) G.SetOpt("gearBar", v) end)
    page.active = switch("Trinkets you wear", "your two trinkets – click: use it (in a fight too) · hover: swap it",
        function() return Opt("gearActive") ~= false end, function(v) G.SetOpt("gearActive", v) end)
    page.all = switch("All your trinkets", "always open – left-click: left slot · right-click: right slot · Shift: its queue",
        function() return Opt("gearAll") ~= false end, function(v) G.SetOpt("gearAll", v) end)
    local function stepper(lab, hint, get, set, step, lo, hi, fmt)
        local l = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        l:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
        l:SetText(lab)
        local val = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        local function go(dv)
            set(math.max(lo, math.min(hi, get() + dv)))
            for _, fn in ipairs(refresh) do fn() end
        end
        local minus = K.Button(page, "-", 24, 20, function() go(-step) end)
        minus:SetPoint("TOPLEFT", page, "TOPLEFT", 220, y - 1)
        val:SetPoint("LEFT", minus, "RIGHT", 2, 0)
        val:SetWidth(60)
        local plus = K.Button(page, "+", 24, 20, function() go(step) end)
        plus:SetPoint("LEFT", val, "RIGHT", 2, 0)
        local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("LEFT", plus, "RIGHT", 10, 0)
        h:SetText(hint)
        refresh[#refresh + 1] = function() val:SetText(fmt and fmt(get()) or tostring(get())) end
        y = y - 27
        return minus, plus
    end
    page.sizeMinus, page.sizePlus = stepper("Button size", "normal: as your action buttons, as far apart",
        function() return math.floor(G.Size() + 0.5) end, function(v) G.SetOpt("gearSize", math.abs(v - G.Base()) <= 1 and nil or v) end, 2, 24, 80,
        function(v) return v .. " px" .. (tonumber(Opt("gearSize")) and "" or "  |cff999999(as yours)|r") end)
    stepper("Trinkets in a row", "All your trinkets, side by side · normal 3", function() return tonumber(Opt("gearCols")) or 3 end,
        function(v) G.SetOpt("gearCols", v ~= 3 and v or nil) end, 1, 1, 12)
    heading("GEAR BAR SLOTS  |cff999999(a button for each – your trinkets have their own bar)|r")
    do
        local col = 0
        page.slotTicks = {}
        for _, slot in ipairs(G.ORDER) do
            local cb = ns.CheckBox(page)
            cb:SetSize(24, 24)
            cb:SetPoint("TOPLEFT", page, "TOPLEFT", L + col * 150, y + 2)
            local t = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
            t:SetText(G.SLOTS[slot][1])
            cb:SetScript("OnClick", function(self) G.SetBarSlot(slot, self:GetChecked() and true or false) end)
            refresh[#refresh + 1] = function()
                local on = false
                for _, s in ipairs(G.BarSlots()) do if s == slot then on = true end end
                cb:SetChecked(on)
            end
            page.slotTicks[slot] = cb
            col = col + 1
            if col == 4 then col = 0; y = y - 26 end
        end
        if col > 0 then y = y - 26 end
    end
    -- the parts below change with what you have: laid out again on each refresh
    local top = y
    local pool = { rows = {}, n = 0 }
    local function Row()
        pool.n = pool.n + 1
        local r = pool.rows[pool.n]
        if not r then
            r = {}
            r.icon = page:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(20, 20)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.name = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r.name:SetJustifyH("LEFT")
            r.name:SetWordWrap(false)
            r.name:SetWidth(170)
            r.b = {}
            for i = 1, 3 do r.b[i] = K.Button(page, "", 70, 20) end
            pool.rows[pool.n] = r
        end
        return r
    end
    local function RowAt(r, x, ry, icon, name, buttons)
        r.icon:ClearAllPoints(); r.icon:SetPoint("TOPLEFT", page, "TOPLEFT", x, ry); r.icon:SetTexture(icon); r.icon:Show()
        r.name:ClearAllPoints(); r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0); r.name:SetText(name); r.name:Show()
        local prev
        for i = 1, 3 do
            local b, def = r.b[i], buttons[i]
            if def then
                (K.SetText or b.SetText)(b, def[1])
                b:SetWidth(def[3] or 70)
                b:SetScript("OnClick", def[2])
                b:ClearAllPoints()
                if prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("LEFT", r.name, "RIGHT", 6, 0) end
                b:Show()
                prev = b
            else
                b:Hide()
            end
        end
    end
    local heads, texts = {}, {}
    local function Head(i, text, hy)
        local h = heads[i]
        if not h then h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal"); heads[i] = h end
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", page, "TOPLEFT", L, hy - 8); h:SetText(text); h:Show()
    end
    local function Text(i, text, x, ty, font)
        local t = texts[i]
        if not t then t = page:CreateFontString(nil, "OVERLAY", font or "GameFontDisableSmall"); t:SetJustifyH("LEFT"); t:SetWidth(600); texts[i] = t end
        t:ClearAllPoints(); t:SetPoint("TOPLEFT", page, "TOPLEFT", x, ty); t:SetText(text); t:Show()
    end
    -- sets: a name and Save, then each set
    local eb = CreateFrame("EditBox", "WatchXGearSetName", page, "InputBoxTemplate")
    eb:SetSize(180, 20)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(24)
    local function save()
        if G.Save(eb:GetText()) then eb:SetText("") end
        eb:ClearFocus()
    end
    eb:SetScript("OnEnterPressed", save)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    local saveB = K.Button(page, "Save what I wear", 140, 22, save)
    saveB:SetPoint("LEFT", eb, "RIGHT", 8, 0)
    page.setName, page.saveSet = eb, saveB
    -- the queue's own switches (each character's) and Add buttons
    local auto, addQ = {}, {}
    for i, slot in ipairs({ 13, 14 }) do
        auto[slot] = ns.CheckBox(page)
        auto[slot]:SetSize(24, 24)
        auto[slot]:SetScript("OnClick", function(self) G.SetAuto(slot, self:GetChecked() and true or false) end)
        auto[slot].text = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        auto[slot].text:SetPoint("LEFT", auto[slot], "RIGHT", 2, 0)
        auto[slot].text:SetText(slot == 13 and "Swap the left trinket by its queue" or "Swap the right trinket by its queue")
        addQ[slot] = K.Button(page, "Add a trinket", 110, 20, function(self)
            local items = {}
            for _, id in ipairs(G.Trinkets()) do
                if not G.InQueue(slot, id) then
                    items[#items + 1] = { "|T" .. tostring(G.Icon(id)) .. ":14:14:0:0:64:64:5:59:5:59|t " .. G.Name(id), function() G.ToggleQueue(slot, id) end }
                end
            end
            if #items == 0 then items[1] = { "|cff9d9d9dAll your trinkets are in it|r", function() end } end
            ns.ShowMenu(self, slot == 13 and "Left trinket's queue" or "Right trinket's queue", items)
        end)
    end
    page.auto, page.addQueue = auto, addQ
    local mountCb = ns.CheckBox(page)
    mountCb:SetSize(24, 24)
    mountCb:SetScript("OnClick", function(self) db().gearMount = self:GetChecked() and true or false; G.mounted = nil; G.Mount() end)
    mountCb.text = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    mountCb.text:SetPoint("LEFT", mountCb, "RIGHT", 2, 0)
    mountCb.text:SetText("Riding gear when you mount")
    local mountWhat = K.Button(page, "", 220, 20, function(self)
        local items = { { (not G.Char().mountSet and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or "") .. "Carrot on a Stick (right trinket)", function() G.Char().mountSet = nil; ns.RefreshGearPage() end } }
        for _, n in ipairs(G.SetNames()) do
            items[#items + 1] = { (G.Char().mountSet == n and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or "") .. "Set: " .. n, function() G.Char().mountSet = n; ns.RefreshGearPage() end }
        end
        ns.ShowMenu(self, "Wear on a mount", items)
    end)
    page.mount, page.mountWhat = mountCb, mountWhat

    local function Lower()
        if not db() then return end
        pool.n = 0
        for _, h in ipairs(heads) do h:Hide() end
        for _, t in ipairs(texts) do t:Hide() end
        local y2 = top
        -- sets
        Head(1, "SETS  |cff999999(what you wear, by a name – each character its own)|r", y2)
        y2 = y2 - 28
        eb:ClearAllPoints(); eb:SetPoint("TOPLEFT", page, "TOPLEFT", L + 8, y2 - 2)
        y2 = y2 - 28
        local names = G.SetNames()
        for _, n in ipairs(names) do
            local s = G.Char().sets[n]
            RowAt(Row(), L + 4, y2, s.icon, (G.Wearing(n) and "|cff40ff40" or "") .. n, {
                { "Wear", function() G.Wear(n) end, 60 },
                { "Save over", function() G.Save(n) end, 80 },
                { "x", function() G.Delete(n) end, 24 } })
            y2 = y2 - 26
        end
        Text(1, #names == 0 and "None yet – put on what you want, give it a name, Save. The Sets button on the gear bar wears one, or |cffffd100/wx gear <name>|r (a macro on your bars)."
            or "|cffffd100/wx gear <name>|r wears one – put it in a macro on your bars. The game swaps armour only out of a fight: the rest goes on after it.", L + 4, y2 - 2)
        y2 = y2 - 30
        -- the queue
        Head(2, "TRINKET QUEUE  |cff999999(the one you wear used: the next ready one in its queue goes on – out of a fight)|r", y2)
        y2 = y2 - 30
        for i, slot in ipairs({ 13, 14 }) do
            local x = L + (i - 1) * 300
            local cb = auto[slot]
            cb:ClearAllPoints(); cb:SetPoint("TOPLEFT", page, "TOPLEFT", x - 4, y2 + 2)
            cb:SetChecked(G.Char()["auto" .. slot] == true)
        end
        local rowsY = y2 - 28
        local most = 0
        for i, slot in ipairs({ 13, 14 }) do
            local x, ry = L + (i - 1) * 300, rowsY
            local q = G.Queue(slot)
            for j, id in ipairs(q) do
                local jj = j
                RowAt(Row(), x + 4, ry, G.Icon(id), j .. ". " .. G.Name(id), {
                    { "^", function() G.MoveQueue(slot, jj, -1) end, 22 },
                    { "v", function() G.MoveQueue(slot, jj, 1) end, 22 },
                    { "x", function() G.ToggleQueue(slot, id) end, 22 } })
                pool.rows[pool.n].name:SetWidth(150)
                ry = ry - 24
            end
            addQ[slot]:ClearAllPoints(); addQ[slot]:SetPoint("TOPLEFT", page, "TOPLEFT", x + 4, ry - 2)
            most = math.max(most, #q)
        end
        y2 = rowsY - most * 24 - 30
        Text(2, "Or Shift-click a trinket on All your trinkets: left – the left slot's queue, right – the right one's. "
            .. "One you use stays on while its buff lasts.", L + 4, y2)
        y2 = y2 - 30
        -- on a mount
        Head(3, "ON A MOUNT", y2)
        y2 = y2 - 30
        mountCb:ClearAllPoints(); mountCb:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, y2 + 2)
        mountCb:SetChecked(Opt("gearMount") == true)
        mountWhat:ClearAllPoints(); mountWhat:SetPoint("LEFT", mountCb.text, "RIGHT", 16, 0)
        local ms = G.Char().mountSet;
        (K.SetText or mountWhat.SetText)(mountWhat, (ms and ("Set: " .. ms) or "Carrot on a Stick") .. "  |cff999999v|r")
        y2 = y2 - 26
        Text(3, "A set: its hands, feet and trinkets (riding gloves, spurs, a carrot) – the rest stays. What you wore before goes back on when you get off (after a fight, if you're in one).", L + 4, y2)
        y2 = y2 - 30
        for i = pool.n + 1, #pool.rows do
            local r = pool.rows[i]
            r.icon:Hide(); r.name:Hide()
            for _, b in ipairs(r.b) do b:Hide() end
        end
        page.contentH = -y2 + 20
        if page:GetHeight() < page.contentH then page:SetHeight(page.contentH) end
    end
    refresh[#refresh + 1] = Lower
    ns.RefreshGearPage = function() if page:IsShown() then for _, fn in ipairs(refresh) do ns.Safe("gear", fn) end end end
    page:SetScript("OnShow", function() if G.On() then G.Scan() end; for _, fn in ipairs(refresh) do ns.Safe("gear", fn) end end)
    Lower()
    ns.AddTab("gear", page, true)
end
