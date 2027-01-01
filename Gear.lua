-- WatchX – Gear & trinkets: swap gear and trinkets without opening your bags.
--   Gear bar: a button for each slot you choose (Head, weapons, Feet …): click it to use the item (an engineering
--     helm …); hover it: what you carry for that slot – click one to wear it.
--   Trinkets you wear: your two trinkets – click to use them (in a fight too); hover: every other trinket you carry, a
--   grid over the bar – left-click: your left slot, right-click: your right (with All your trinkets off).
--   All your trinkets: every trinket you have, always open, where you put it – left-click: in your left trinket slot,
--     right-click: in your right one. Ctrl-click: in (or out of) that slot's queue.
--   Shift-right-click any of their buttons: Settings > Gear & trinkets.
--   Gear sets: the game's own (made in its Equipment Manager) as buttons on the screen – click one to wear it.
--   Trinket queue: when the trinket you wear is used (on its cooldown), the next one in its slot's queue that's ready
--     goes on – out of a fight, only for a slot you switch it on for.
--   When you mount: a set of your own (riding gloves, spurs …), or a Carrot on a Stick, worn while you ride; what you
--     wore before back when you get off.
-- The game won't change armour or trinkets in a fight (weapons it will): a swap then waits until the fight is over,
-- shown on its button. On a mount it can wait too, till you get off (a switch: gearMountWait; weapons at once). In a fight Forever hides what's in your bags from addons: the lists come from the last look
-- out of one (nothing in your bags changes in a fight but what WatchX swaps itself).
-- Buttons are the size of your action buttons to begin with; Unlock bars: point at a bar for its own size, space
-- between and how many in a row.
local _, ns = ...
local G = {}
ns.Gear = G

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
G.DEF = { gearOn = false, gearBar = true, gearActive = true, gearAll = true, gearMount = false, gearTips = "short", gearSets = true,
    gearMountWait = false, gearRacial = false, gearChar = true }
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
    local name, realm = Plain(UnitName("player")) or "?", Plain(GetRealmName and GetRealmName()) or ""
    if name ~= G.charName or realm ~= G.charRealm then   -- (the key made once per name: this is asked per item painted)
        G.charName, G.charRealm, G.charKey = name, realm, name .. "-" .. realm
    end
    local key = G.charKey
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
    local worn = {}   -- (what you wear: with the bags, the items news of which matters here)
    for slot = 1, 19 do local w = Worn(slot); if w then worn[w] = true end end
    G.wornSet = worn
end
local function InBags(id) local t = G.bags[id] return t and t[1] end
-- In a fight the bags aren't read again (G.Scan), so what the game itself put there in one – the off hand, as a
-- two-hander went on – isn't known. Asked for by you (a piece, a set): looked for now, by its ID, and noted when the
-- game shows it (where Forever hides the bags in a fight nothing is found, as before). Not from the paint: a walk of
-- every bag slot.
function G.Seek(id)
    local at = InBags(id)
    if at or not id or not InCombatLockdown() then return at end
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil end
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local okN, n = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, (okN and tonumber(Plain(n)) or 0) do
            local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
            if ok and type(info) == "table" and tonumber(Plain(info.itemID)) == id then
                at = { bag, slot }
                G.bags[id] = { at }
                G.list = nil
                return at
            end
        end
    end
    return nil
end
-- what you carry for a slot (not what you wear there), each once, by name
function G.ForSlot(slot)
    local fits = G.SLOTS[slot] and G.SLOTS[slot][2]
    if not fits then return {} end
    local out = {}
    local dual = slot ~= 17 or (CanDualWield and select(2, pcall(CanDualWield)) == true) or not CanDualWield
    for id in pairs(G.bags) do
        local loc = Loc(id)
        if loc and fits[loc] and (slot ~= 17 or loc ~= "INVTYPE_WEAPON" or dual)
                and not G.Hidden(id) then out[#out + 1] = id end
    end
    table.sort(out, function(a, b) return G.Name(a) < G.Name(b) end)
    return out
end
-- every trinket you have, worn or in your bags, by name – each keeps its place when you swap (L / R mark the worn
-- ones). Kept until your bags or gear change: it's asked on every cooldown change, in a fight often.
function G.Trinkets()
    local w13, w14 = Worn(13), Worn(14)
    if G.list and G.list.w13 == w13 and G.list.w14 == w14 then return G.list end
    local t, seen = { w13 = w13, w14 = w14 }, {}
    for _, s in ipairs({ 13, 14 }) do
        local id = Worn(s)
        if id and not seen[id] then seen[id] = true; t[#t + 1] = id end
    end
    for id in pairs(G.bags) do if not seen[id] and Loc(id) == "INVTYPE_TRINKET" then seen[id] = true; t[#t + 1] = id end end
    table.sort(t, function(a, b)
        local na, nb = G.Name(a), G.Name(b)
        if na ~= nb then return na < nb end
        return a < b
    end)
    G.list = t
    return t
end
-- items you'd rather not see (this character's): kept off All your trinkets and out of the swap lists – Shift-click
-- one there (or Alt-click), or untick it in the settings. Worn, it's still on its button.
G.hideV = 0
function G.Hidden(id) local h = G.Char().hide return type(h) == "table" and h[id] == true end
function G.SetHidden(id, v)
    if not id then return end
    local c = G.Char()
    c.hide = type(c.hide) == "table" and c.hide or {}
    c.hideName = type(c.hideName) == "table" and c.hideName or {}
    c.hide[id] = v and true or nil
    c.hideName[id] = v and G.Name(id) or nil   -- (its name for the settings' list, carried or not)
    G.hideV = G.hideV + 1
    G.Layout()
    if ns.RefreshGearPage then ns.RefreshGearPage() end
end
-- Shift-click (or Alt-click) in a list: hidden, and said how to get it back
function G.HideOne(id)
    G.SetHidden(id, true)
    ns.Print(G.Name(id) .. " is hidden from your swap lists now. Tick it again under In the lists in Settings > Gear & trinkets.")
end
function G.ShownTrinkets()
    local list = G.Trinkets()
    if G.shown and G.shown.of == list and G.shown.v == G.hideV then return G.shown end
    local out = { of = list, v = G.hideV }
    for _, id in ipairs(list) do if not G.Hidden(id) then out[#out + 1] = id end end
    G.shown = out
    return out
end
-- the settings' list: every trinket you have, and the hidden ones you don't carry now – ticked: shown
function G.TrinketsMenu(anchor)
    local items, seen = {}, {}
    local function row(id, name)
        seen[id] = true
        items[#items + 1] = { (G.Hidden(id) and ns.PICK_NONE or ns.PICK_TICK) .. "|T" .. tostring(G.Icon(id)) .. ":14:14:0:0:64:64:5:59:5:59|t " .. (name or G.Name(id)),
            function() G.SetHidden(id, not G.Hidden(id)); G.TrinketsMenu(anchor) end }
    end
    for _, id in ipairs(G.Trinkets()) do row(id) end
    for id, name in pairs(G.Char().hideName or {}) do   -- (the rest you hid: any slot's, with you or not)
        if not seen[id] then row(id, name .. (G.bags[id] and "" or "  |cff808080(not with you)|r")) end
    end
    if #items == 0 then items[1] = { "|cff9d9d9dNo trinkets yet|r", function() end } end
    ns.ShowMenu(anchor, "Ticked trinkets show in the lists", items)
end

-- time left on an item's cooldown (worn: its slot's; carried: its bag slot's, else the item's). A trinket you take
-- off keeps counting down in your bags: what was seen while you wore it is kept, for when the game won't say it there
G.cdSeen = {}   -- item -> { start, duration }
local function OnCd(s, d) s, d = tonumber(s), tonumber(d) return s ~= nil and d ~= nil and s > 0 and d > 1.5 end
function G.Left(id, slot)
    local s, d
    if slot then
        local ok, a, b = pcall(GetInventoryItemCooldown, "player", slot)
        if ok then s, d = Plain(a), Plain(b) end
        if id and OnCd(s, d) then   -- (its table kept and filled again: read many times a second in a fight)
            local seen = G.cdSeen[id] or {}
            seen[1], seen[2] = tonumber(s), tonumber(d)
            G.cdSeen[id] = seen
        elseif id and tonumber(s) and tonumber(d) then G.cdSeen[id] = nil end   -- (ready: plainly said)
    else
        local at = id and InBags(id)
        if at and C_Container and C_Container.GetContainerItemCooldown then
            local ok, a, b = pcall(C_Container.GetContainerItemCooldown, at[1], at[2])
            if ok then s, d = Plain(a), Plain(b) end
        end
        if not OnCd(s, d) then
            local f = (C_Item and C_Item.GetItemCooldown) or (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
            if f and id then local ok, a, b = pcall(f, id); if ok then s, d = Plain(a), Plain(b) end end
        end
        local seen = id and G.cdSeen[id]
        if not OnCd(s, d) and seen and seen[1] + seen[2] > GetTime() and seen[1] <= GetTime() + 1 then s, d = seen[1], seen[2] end
    end
    s, d = tonumber(s) or 0, tonumber(d) or 0
    if s <= 0 or d <= 1.5 then return 0, 0, 0 end
    return math.max(0, s + d - GetTime()), s, d
end

-- ---------------------------------------------------------------- a trinket you wear ready again
-- Off its cooldown (one of more than 30 s: not the 30 s after you put one on, nor the short one the other's use gives
-- it): its icon mid-screen, as Cooldown ready's – yours to tick: 30 seconds before too, and a line in chat. A timer
-- for its end, set as its cooldown starts: nothing each frame. With the bars off too (Gear & trinkets off as well).
G.READY_MIN, G.READY_SOON = 30.5, 30
G.ready = {}   -- slot -> { id, at } (the cooldown it waits for)
G.DEF.gearReady = true
function G.ReadyOn() return Opt("gearReady") ~= false end
function G.ReadyAny() return G.ReadyOn() or Opt("gearReadyChat") == true end
function G.ReadySay(slot, id, soon)
    local name, icon = G.Name(id), G.Icon(id)
    if G.ReadyOn() and (not soon or Opt("gearReadySoon") == true) then
        local e = { name = soon and (name .. "  |cffffffff– 30 s|r") or name, icon = icon }
        if ns.CdPulseShow then ns.CdPulseShow(e) elseif ns.Notice then ns.Notice(e.name .. " ready") end
    end
    if Opt("gearReadyChat") == true and (not soon or Opt("gearReadySoon") == true) then
        local ok, link = pcall(GetInventoryItemLink, "player", slot)
        link = ok and Plain(link) or nil
        ns.Print((type(link) == "string" and link or name) .. (soon and " is ready |cffffd100in 30 s|r." or " is |cff40ff40ready|r."))
    end
end
local function ReadyAt(slot, r, soon)
    if G.ready[slot] ~= r then return end   -- (another cooldown since, or none)
    if Worn(slot) ~= r.id then G.ready[slot] = nil return end   -- (taken off meanwhile)
    if soon then ns.Safe("trinket ready", G.ReadySay, slot, r.id, true) return end
    local left = G.Left(r.id, slot)
    G.ready[slot] = nil
    if left > 0.5 then G.WatchReady() return end   -- (longer than it said: wait again)
    ns.Safe("trinket ready", G.ReadySay, slot, r.id, false)
end
function G.WatchReady()
    if not db() or not G.ReadyAny() then G.ready = {} return end
    G.TWO = G.TWO or { 13, 14 }   -- (one list: this runs several times with every spell you cast)
    for _, slot in ipairs(G.TWO) do
        local id = Worn(slot)
        local left, s, d = 0, 0, 0
        if id then left, s, d = G.Left(id, slot) end
        local r = G.ready[slot]
        if left > 0 and d > G.READY_MIN then
            local at = s + d
            if not (r and r.id == id and math.abs(r.at - at) < 0.5) then
                r = { id = id, at = at }
                G.ready[slot] = r
                C_Timer.After(left + 0.05, function() ReadyAt(slot, r, false) end)
                if left > G.READY_SOON + 1 then C_Timer.After(left - G.READY_SOON, function() ReadyAt(slot, r, true) end) end
            end
        elseif r and (r.id ~= id or (left <= 0 and s == 0 and r.at - GetTime() > 1 and not InCombatLockdown())) then
            G.ready[slot] = nil   -- (taken off, or its cooldown plainly gone – a reset: no word)
        end
    end
end
do
    local rf = CreateFrame("Frame")
    for _, e in ipairs({ "BAG_UPDATE_COOLDOWN", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
        pcall(rf.RegisterEvent, rf, e)
    end
    -- the game sends these several times for one spell: one look in the next frame answers them all
    local function Run() G.readyDue = nil; ns.Safe("trinket ready", G.WatchReady) end
    rf:SetScript("OnEvent", function()
        if G.readyDue then return end
        G.readyDue = true
        C_Timer.After(0, Run)
    end)
end

-- ---------------------------------------------------------------- keys for the two trinkets you wear
-- Bindings.xml: the game's Key Bindings > AddOns > WatchX – or Settings > Gear & trinkets: Trinket keys (click one,
-- press the key). A key clicks its "Trinkets you wear" button (the game's own kind: in a fight too); shown on it.
-- A key presses one of two hidden buttons of the game's own kind (one per trinket slot), never the ones on screen: a
-- key "clicking" a button the mouse uses, as its left button, left the game thinking a mouse button was held – you
-- ran by yourself and nothing worked. These take no mouse, are pressed as "Keybind" (no mouse button at all), and act
-- once a press: on the key going down or coming up, as the game's "cast on key down" says.
BINDING_HEADER_WATCHX = "WatchX"
G.KEYCMD = { [13] = "CLICK WatchXTrinketKey13:Keybind", [14] = "CLICK WatchXTrinketKey14:Keybind" }
G.OLDKEYCMD = { [13] = "CLICK WatchXGearTrinket1:LeftButton", [14] = "CLICK WatchXGearTrinket2:LeftButton" }   -- (2.51's first)
_G["BINDING_NAME_" .. G.KEYCMD[13]] = "Use your left trinket"
_G["BINDING_NAME_" .. G.KEYCMD[14]] = "Use your right trinket"
local function KeyDown()
    if not GetCVarBool then return false end
    local ok, v = pcall(GetCVarBool, "ActionButtonUseKeyDown")
    return ok and v == true
end
function G.KeyButtons()
    if InCombatLockdown() then return G.keyBtns end
    G.keyBtns = G.keyBtns or {}
    local down = KeyDown()
    for _, slot in ipairs({ 13, 14 }) do
        local b = G.keyBtns[slot]
        if not b then
            b = CreateFrame("Button", "WatchXTrinketKey" .. slot, UIParent, "SecureActionButtonTemplate")
            b:SetSize(1, 1)
            b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -20, 20)   -- (off the screen, nothing on it)
            b:EnableMouse(false)
            b:SetAttribute("type", "item")
            b:SetAttribute("item", tostring(slot))
            b.slot = slot
            b:HookScript("PostClick", function(self, btn, isDown)
                G.lastPress = G.lastPress or {}
                G.lastPress[self.slot] = { GetTime(), btn, isDown }
                if G.logging then G.Say(("  %.2f |cff40ff40Your %s trinket's key reached its button|r (on key %s)."):format(GetTime() % 100, self.slot == 13 and "left" or "right", isDown and "down" or "up")) end
                G.PassiveNote(self.slot)
                G.PressSlot(self.slot)   -- (the trinket's button on screen: pushed in and lit, as an action button)
            end)
            G.keyBtns[slot] = b
        end
        G.SetUse(b)
        if b.down ~= down then   -- (one edge only: the game's setting)
            b.down = down
            b:RegisterForClicks(down and "AnyDown" or "AnyUp")
            b:SetAttribute("useOnKeyDown", down)
        end
        b:Show()
    end
    return G.keyBtns
end
-- every key on a command (the game gives them all at once)
function G.KeysOf(cmd)
    if not (GetBindingKey and cmd) then return {} end
    local r = { pcall(GetBindingKey, cmd) }
    local out = {}
    if r[1] then for i = 2, #r do if type(r[i]) == "string" and r[i] ~= "" then out[#out + 1] = r[i] end end end
    return out
end
-- the first try's keys onto these (Mouse 4 / 5 on the old ones: moved over)
function G.MoveOldKeys()
    if InCombatLockdown() or not (GetBindingKey and SetBinding) then return end
    local moved = false
    for slot, old in pairs(G.OLDKEYCMD) do
        for _ = 1, 8 do   -- (until none is left on it)
            local keys = G.KeysOf(old)
            if #keys == 0 then break end
            for _, k in ipairs(keys) do pcall(SetBinding, k, G.KEYCMD[slot]); moved = true end
        end
    end
    if moved and SaveBindings and GetCurrentBindingSet then pcall(SaveBindings, GetCurrentBindingSet()) end
end
function G.Key(slot)
    if not (GetBindingKey and G.KEYCMD[slot]) then return nil end
    local ok, k = pcall(GetBindingKey, G.KEYCMD[slot])
    return ok and type(k) == "string" and k ~= "" and k or nil
end
-- short, as on the game's action buttons: SHIFT-F → sF, BUTTON4 → M4
function G.ShortKey(k)
    if type(k) ~= "string" then return nil end
    k = k:gsub("ALT%-", "a"):gsub("CTRL%-", "c"):gsub("SHIFT%-", "s"):gsub("MOUSEWHEELUP", "MwU"):gsub("MOUSEWHEELDOWN", "MwD")
        :gsub("BUTTON", "M"):gsub("NUMPAD", "N")
    return k
end
-- what a key does now, in words ("Move Forward"), or nil: nothing
function G.KeyAction(key)
    if not (key and GetBindingAction) then return nil end
    local ok, act = pcall(GetBindingAction, key)
    if not (ok and type(act) == "string" and act ~= "") then return nil end
    local okT, nm = false, nil
    if GetBindingText then okT, nm = pcall(GetBindingText, act, "BINDING_NAME_") end
    return act, (okT and type(nm) == "string" and nm ~= "") and nm or act
end
-- key: "F", "SHIFT-2" … (nil: no key). Out of a fight only (the game's rule). A key that did something else is
-- said, and remembered: taken off the trinket later, it does that again (W walks again).
function G.SetKey(slot, key)
    local cmd = G.KEYCMD[slot]
    if not (cmd and SetBinding) then return false end
    if InCombatLockdown() then ns.Print("Trinket keys can't be set in a fight. Try again after it.") return false end
    local was = type(db().gearKeyWas) == "table" and db().gearKeyWas or {}
    db().gearKeyWas = was
    for _, k in ipairs(G.KeysOf(cmd)) do
        if k ~= key then pcall(SetBinding, k, was[k]); was[k] = nil end   -- (back to what it did – or nothing)
    end
    if key then
        local act, nm = G.KeyAction(key)
        if act and act ~= cmd and act ~= G.KEYCMD[13] and act ~= G.KEYCMD[14] then
            was[key] = act
            ns.Print(("%s was %s and now uses your %s trinket. Take the key off it and it's %s again."):format(key, nm, slot == 13 and "left" or "right", nm))
        end
        pcall(SetBinding, key, cmd)
    end
    if SaveBindings and GetCurrentBindingSet then pcall(SaveBindings, GetCurrentBindingSet()) end
    G.Layout()
    return true
end

-- (2.51's first try took the keys you pressed while it waited – W and S – and left them doing nothing when you
-- picked others: once, the keys that move you back to moving you, if a trinket has them or they do nothing now)
function G.FixMoveKeys()
    local d = db()
    if not d or d.gearKeyFix or InCombatLockdown() or not (GetBindingAction and SetBinding) then return end
    d.gearKeyFix = 1
    local MOVE = { W = "MOVEFORWARD", S = "MOVEBACKWARD", A = "TURNLEFT", D = "TURNRIGHT", Q = "STRAFELEFT", E = "STRAFERIGHT", SPACE = "JUMP" }
    local used = G.Key(13) or G.Key(14)
    local fixed = {}
    for k, act in pairs(MOVE) do
        local ok, now = pcall(GetBindingAction, k)
        if ok and (now == G.KEYCMD[13] or now == G.KEYCMD[14] or now == G.OLDKEYCMD[13] or now == G.OLDKEYCMD[14]
                or (used and now == "" and (k == "W" or k == "S"))) then
            pcall(SetBinding, k, act)
            fixed[#fixed + 1] = k
        end
    end
    if #fixed == 0 then return end
    table.sort(fixed)
    if SaveBindings and GetCurrentBindingSet then pcall(SaveBindings, GetCurrentBindingSet()) end
    ns.Print(table.concat(fixed, ", ") .. " move you again. A trinket key had taken them, sorry!")
end
-- a piece with a Use: (nil: nothing worn there). One without – Carrot on a Stick, Mark of the Chosen – is never
-- "used": nothing to ask the game for. (Its data not loaded yet, or hidden: as if it had one – the next paint asks
-- again.) (A hang on Mouse 4 / 5 in a test was a Mac mouse tool turning the side buttons into Back / Forward.)
function G.HasUse(id)
    if not id then return false end
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not f then return true end
    local ok, nm, sid = pcall(f, id)
    if not ok or (issecretvalue and (issecretvalue(nm) or issecretvalue(sid))) then return true end
    if nm or sid then return true end
    local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local ok2, name = pcall(gi or function() end, id)
    return not (ok2 and name ~= nil)
end
-- a button (on screen or a key's): uses its slot's piece only when that has a Use: – out of a fight (none
-- is put on in one). Stop your cast (Settings > Gear & trinkets, on to begin with): pressed mid-cast, the cast is
-- stopped and the piece used at once – the game won't use one while you cast ("Another action is in progress"):
-- the game's own /stopcasting, then /use, as one press (a racial's button the same: G.SetRaceUse)
function G.StopCast() return Opt("gearStopCast") ~= false end
function G.SetUse(b)
    if not (b and b.slot and b.SetAttribute) or InCombatLockdown() then return end
    local use = G.HasUse(Worn(b.slot))
    local stop = use and G.StopCast()
    local want = use and (stop and "macro" or "item") or nil
    local text = stop and ("/stopcasting\n/use " .. b.slot) or nil
    if b:GetAttribute("macrotext") ~= text then b:SetAttribute("macrotext", text) end
    if b:GetAttribute("type") ~= want then b:SetAttribute("type", want) end
end
-- a trinket with no Use: – pressing it (its key or a click) does nothing: said once
G.passiveSaid = {}
function G.PassiveNote(slot)
    local id = Worn(slot)
    if not id or G.passiveSaid[id] or G.HasUse(id) then return end
    G.passiveSaid[id] = true
    ns.Print(G.Name(id) .. " has no Use, so there's nothing to press. It works by itself.")
end

-- ---------------------------------------------------------------- wearing: one swap at a time, the game's locks let go
G.todo, G.pending = {}, {}
local function Locked(slot)
    if not IsInventoryItemLocked then return false end
    local ok, v = pcall(IsInventoryItemLocked, slot)
    return ok and Plain(v) == true
end
local function Mounted()
    if not IsMounted then return false end
    local ok, v = pcall(IsMounted)
    return ok and Plain(v) == true
end
-- what a swap to a slot waits for: "fight" (armour and trinkets in a fight, the game's rule), "mount" (on a mount
-- with gearMountWait on: till you get off), or nil (now). Weapons never wait; nor do the riding pieces (ride).
local function WaitFor(slot, ride)
    if WEAPON[slot] then return nil end
    if InCombatLockdown() then return "fight" end
    if not ride and Opt("gearMountWait") == true and Mounted() then return "mount" end
end
G.pendRide = {}   -- slot -> true: what waits there is a riding piece (it doesn't wait for the mount)
local function Wait(slot, id, why, ride)
    G.pending[slot], G.pendRide[slot] = id, ride or nil
    if why == "mount" then G.mountWait = true end
end
-- wear an item in a slot (now, or after the fight for armour and trinkets, or off the mount). quiet: no line in the
-- chat. ride: a riding piece going on or off with the mount (never waits for the mount)
function G.Equip(id, slot, quiet, ride)
    id, slot = tonumber(id), tonumber(slot)
    if not (id and slot) then return false end
    local swapping = G.running and G.running.slot == slot and G.running.id ~= id   -- (another going on there right now)
    if Worn(slot) == id and not swapping then   -- (worn already: anything else on its way to that slot called off)
        G.pending[slot], G.pendRide[slot] = nil, nil
        for i = #G.todo, 1, -1 do if G.todo[i].slot == slot then table.remove(G.todo, i) end end
        G.Paint()
        return true
    end
    local why = WaitFor(slot, ride)
    if why then
        Wait(slot, id, why, ride)
        if not quiet then ns.Print(G.Name(id) .. (why == "fight" and " goes on when the fight is over." or " goes on when you get off your mount.")) end
        G.Paint()
        return true
    end
    G.pending[slot], G.pendRide[slot] = nil, nil
    for i = #G.todo, 1, -1 do if G.todo[i].slot == slot then table.remove(G.todo, i) end end
    G.todo[#G.todo + 1] = { id = id, slot = slot, quiet = quiet, ride = ride }
    G.Run()
    return true
end
-- what's on its way to a slot: being put on now, waiting its turn, or waiting for the fight to end (nil: nothing)
function G.Queued(slot)
    for i = #G.todo, 1, -1 do if G.todo[i].slot == slot then return G.todo[i].id end end
    if G.pending[slot] then return G.pending[slot] end
    if G.running and G.running.slot == slot then return G.running.id end
end
function G.Run()
    if G.busy or #G.todo == 0 then return end
    if (UnitIsDeadOrGhost and Plain(UnitIsDeadOrGhost("player")) == true) then return end   -- (PLAYER_UNGHOST / ALIVE: again)
    local t = table.remove(G.todo, 1)
    local slot, id = t.slot, t.id
    if Worn(slot) == id then return G.Run() end
    local why = WaitFor(slot, t.ride)
    if why then Wait(slot, id, why, t.ride); G.Paint() return G.Run() end
    if ClearCursor and CursorHasItem and CursorHasItem() then ClearCursor() end
    local other = G.PAIR[slot]
    local at = G.Seek(id)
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
        if not t.quiet then ns.Print(G.Name(id) .. " isn't in your bags.") end
        return G.Run()
    end
    if ClearCursor and CursorHasItem and CursorHasItem() then ClearCursor() end   -- (the game said no: nothing left in your hand)
    G.busy = true
    G.running = { id = id, slot = slot }
    local tries = 0
    local function wait()
        tries = tries + 1
        if tries < 30 and Locked(slot) then C_Timer.After(0.1, wait) return end
        G.busy, G.running = nil, nil
        G.Run()
        if #G.todo == 0 then G.Scan(); G.Paint() end
    end
    C_Timer.After(0.1, wait)
end
-- after the fight, or off the mount: what waited (what must still wait waits again)
function G.AfterFight()
    if G.dirty then G.Scan() end
    G.mountWait = nil
    local slots = {}
    for s in pairs(G.pending) do slots[#slots + 1] = s end
    table.sort(slots)
    for _, s in ipairs(slots) do
        local id, ride = G.pending[s], G.pendRide[s]
        G.pending[s], G.pendRide[s] = nil, nil
        G.todo[#G.todo + 1] = { id = id, slot = s, ride = ride }
    end
    G.Run()
    G.Paint()
end

-- ---------------------------------------------------------------- sets: the game's own
-- Made and changed in the game's own window (Character > Equipment Manager): kept by the game, so on every PC, and
-- known to other addons. WatchX reads each set's items (and the slots it leaves alone) and puts them on itself, one
-- piece at a time as it swaps a trinket (armour after a fight; weapons at once) – the game's own "wear this set" looks
-- up where each item lies, which can close the Forever client.
local function E() return C_EquipmentSet end
function G.HasSets() local e = E() return e ~= nil and e.GetEquipmentSetIDs ~= nil and e.GetItemIDs ~= nil end
-- { { id, name, icon, items = { [slot] = itemID } }, … } by name (kept until the game says they changed)
function G.Sets()
    if G.setCache then return G.setCache end
    local out = {}
    local e = E()
    local read = true
    if G.HasSets() then
        local ok, ids = pcall(e.GetEquipmentSetIDs)
        read = ok and type(ids) == "table"   -- (the game didn't answer: not kept, asked again next time)
        for _, sid in ipairs(ok and type(ids) == "table" and ids or {}) do
            local okI, name, icon = false, nil, nil
            if e.GetEquipmentSetInfo then okI, name, icon = pcall(e.GetEquipmentSetInfo, sid) end
            name = okI and Plain(name) or nil
            if type(name) == "string" and name ~= "" then
                local okT, t = pcall(e.GetItemIDs, sid)
                local okG, ign = false, nil
                if e.GetIgnoredSlots then okG, ign = pcall(e.GetIgnoredSlots, sid) end
                ign = okG and type(ign) == "table" and ign or {}
                local items = {}
                for slot in pairs(G.SLOTS) do
                    local id = okT and type(t) == "table" and tonumber(Plain(t[slot])) or nil
                    if id and id > 0 and not Plain(ign[slot]) then items[slot] = id end
                end
                out[#out + 1] = { id = sid, name = name, icon = Plain(icon), items = items }
            end
        end
    end
    if read then G.setCache = out end   -- (in the game's own order: as its Equipment Manager lists them)
    return out
end
function G.SetNames()
    local t = {}
    for _, s in ipairs(G.Sets()) do t[#t + 1] = s.name end
    return t
end
-- a set by its name, any case
function G.Find(name)
    name = tostring(name or ""):lower()
    for _, s in ipairs(G.Sets()) do if s.name:lower() == name then return s end end
end
-- the game's window for them: Character, its Equipment Manager. A character window of another addon's (its own side
-- tabs, in its own order): its button for that tab; else the game's tab that shows that pane (found by it, not by a
-- number – the order isn't the same everywhere)
local function ManagerShown()
    local p = (PaperDollFrame and PaperDollFrame.EquipmentManagerPane) or _G.PaperDollEquipmentManagerPane
    return p ~= nil and p:IsVisible()
end
function G.OpenManager()
    if CharacterFrame and not CharacterFrame:IsShown() and ToggleCharacter then pcall(ToggleCharacter, "PaperDollFrame") end
    local quick = _G.ForeverClassicUIEquipmentQuick
    if quick and quick:GetScript("OnClick") then pcall(quick:GetScript("OnClick"), quick, "LeftButton") return end
    if ManagerShown() then return end
    if PaperDollFrame_SetSidebar and PaperDollFrame then
        local bars = type(PAPERDOLL_SIDEBARS) == "table" and PAPERDOLL_SIDEBARS or {}
        for i, sb in ipairs(bars) do
            if type(sb) == "table" and (sb.frame == "PaperDollEquipmentManagerPane" or sb.frame == "EquipmentManagerPane") then
                pcall(PaperDollFrame_SetSidebar, PaperDollFrame, i)
                if ManagerShown() then return end
            end
        end
        for i = 1, math.max(#bars, 3) do
            pcall(PaperDollFrame_SetSidebar, PaperDollFrame, i)
            if ManagerShown() then return end
        end
    elseif GearManagerToggleButton and GearManagerToggleButton.Click then
        pcall(GearManagerToggleButton.Click, GearManagerToggleButton)
    end
end
-- the slots in order (weapons first: the main hand before the off hand – a two-hander takes both)
local WEAR_ORDER = { 16, 17, 18, 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14 }
local function Has(slot, id) return Worn(slot) == id or (G.PAIR[slot] and Worn(G.PAIR[slot]) == id) end
function G.Wear(name, quiet)
    if not InCombatLockdown() and not G.busy then G.Scan() end   -- (the module off: its bags not looked at yet)
    local set = type(name) == "table" and name or G.Find(name)
    if not set then
        ns.Print("There's no gear set called \"" .. tostring(name) .. "\". Make one in the Equipment Manager on your Character window.")
        return false
    end
    local waits, moves, missing = 0, 0, {}
    for _, slot in ipairs(WEAR_ORDER) do
        local id = set.items[slot]
        if id and Worn(slot) ~= id then
            if not G.Seek(id) and Worn(G.PAIR[slot] or 0) ~= id then
                missing[#missing + 1] = G.Name(id)
            else
                if WaitFor(slot) then waits = waits + 1 end
                moves = moves + 1
                G.Equip(id, slot, true)
            end
        end
    end
    G.Char().last = set.name
    G.Paint()
    if ns.RefreshGearPage then ns.RefreshGearPage() end
    if not quiet then
        if moves == 0 and #missing == 0 then
            ns.Print("You're already wearing |cffffd100" .. set.name .. "|r.")
        elseif moves > 0 then
            ns.Print("Putting on |cffffd100" .. set.name .. "|r." .. (waits > 0 and (" " .. waits .. " piece" .. (waits > 1 and "s go" or " goes") .. (InCombatLockdown() and " on after the fight." or " on when you get off your mount.")) or ""))
        end
        if #missing > 0 then ns.Print("From " .. set.name .. ", these are not in your bags: " .. table.concat(missing, ", ") .. ".") end
    end
    return true
end
-- is a set what you wear now? (a ring or trinket in the other slot of the two counts)
function G.Wearing(set)
    set = type(set) == "table" and set or G.Find(set)
    if not set or not next(set.items) then return false end
    for slot, id in pairs(set.items) do if not Has(slot, id) and not G.pending[slot] then return false end end
    for slot, id in pairs(set.items) do if G.pending[slot] and G.pending[slot] ~= id then return false end end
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
    G.Paint()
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
    local set = c.mountSet and G.Find(c.mountSet)
    local t = {}
    if set then
        for _, slot in ipairs(G.RIDE) do
            if set.items[slot] then t[slot] = set.items[slot] end
        end
    elseif InBags(G.CARROT) or Worn(13) == G.CARROT or Worn(14) == G.CARROT then
        t[Worn(13) == G.CARROT and 13 or 14] = G.CARROT
    end
    return t
end
-- on a flying mount where you can fly: no riding gear put on (the carrot, spurs, riding gloves are for the ground). The
-- mount from your mount's buff (else the one the game says is out), its kind from the game's mount list; can't tell:
-- not flying. A flying mount where you can't fly runs on the ground – riding gear on, as with any other.
G.FLY_TYPES = { [247] = true, [248] = true, [398] = true, [402] = true, [407] = true, [424] = true, [437] = true }
function G.MountID()
    local J = C_MountJournal
    if not J then return nil end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if J.GetMountFromSpell and get then
        for i = 1, 40 do
            local ok, a = pcall(get, "player", i, "HELPFUL")
            if not ok or type(a) ~= "table" then break end
            local sid = Plain(a.spellId)
            if type(sid) == "number" then
                local ok2, mid = pcall(J.GetMountFromSpell, sid)
                mid = ok2 and Plain(mid) or nil
                if type(mid) == "number" and mid > 0 then return mid end
            end
        end
    end
    if J.GetMountIDs and J.GetMountInfoByID then
        local ok, ids = pcall(J.GetMountIDs)
        for _, mid in ipairs(ok and type(ids) == "table" and ids or {}) do
            local ok2, _, _, _, out = pcall(J.GetMountInfoByID, mid)
            if ok2 and Plain(out) == true then return mid end
        end
    end
    return nil
end
function G.FlyingMount()
    local J = C_MountJournal
    local mid = G.MountID()
    if not (mid and J and J.GetMountInfoExtraByID) then return false end
    local ok, _, _, _, _, kind = pcall(J.GetMountInfoExtraByID, mid)
    if not (ok and G.FLY_TYPES[Plain(kind) or 0]) then return false end
    local function Yes(fn)
        if type(fn) ~= "function" then return nil end
        local ok2, v = pcall(fn)
        return ok2 and Plain(v) == true
    end
    if type(IsFlyableArea) ~= "function" and type(IsAdvancedFlyableArea) ~= "function" then return true end
    return Yes(IsFlyableArea) or Yes(IsAdvancedFlyableArea) or false
end
-- what you wear off a mount in each riding slot (not its riding piece): what goes back on if nothing was kept for it
-- (you got on with the carrot on already, or a swap back that never happened)
function G.NoteOff(slot, getting)
    if not getting and (G.mounted or Mounted()) then return end   -- (getting on: what you wore up to now)
    local ride = G.MountItems()
    for _, s in ipairs(slot and { slot } or G.RIDE) do
        local id = Worn(s)
        if id and id ~= ride[s] and id ~= G.CARROT then
            local c = G.Char()
            c.offMount = type(c.offMount) == "table" and c.offMount or {}
            c.offMount[s] = id
        end
    end
end
-- it can go on there without taking the other slot's place (worn in the other trinket / ring slot, none in your
-- bags: putting it here would move what's here – the carrot – over there)
local function Free(id, slot)
    local o = G.PAIR[slot]
    return not (o and Worn(o) == id and not InBags(id))
end
-- off the mount: what was kept for each riding slot back on – or, nothing kept, what you last wore there off a
-- mount. Kept till it's on (a swap the game didn't take – you got off by casting, a fight straight after: tried again,
-- after the fight too); let go when you put another on there yourself, or it's in the other slot now.
function G.PutBack()
    local c = G.Char()
    local before = type(c.before) == "table" and c.before or {}
    local off = type(c.offMount) == "table" and c.offMount or {}
    local ride = G.MountItems()
    for slot, id in pairs(before) do
        local cur = G.Queued(slot) or Worn(slot)
        local riding = cur == nil or cur == ride[slot] or cur == G.CARROT
        if not id or Worn(slot) == id or (cur ~= id and not riding) or not Free(id, slot) then before[slot] = nil end
    end
    for slot, rid in pairs(ride) do
        local o = off[slot]
        if before[slot] == nil and (G.Queued(slot) or Worn(slot)) == rid and o and o ~= rid and Free(o, slot) then
            before[slot] = o
        end
    end
    for slot, id in pairs(before) do G.Equip(id, slot, true, true) end   -- (in a fight: after it)
    c.before = next(before) and before or nil
end
-- a riding piece still on off the mount (or one kept to go back): something to put back
function G.RideLeft()
    local c = G.Char()
    if type(c.before) == "table" and next(c.before) then return true end
    for slot, rid in pairs(G.MountItems()) do if Worn(slot) == rid then return true end end
    return false
end
-- looked at again a moment after (a swap the game didn't take)
function G.BackSoon()
    G.backTry = (G.backTry or 0) + 1
    local try = G.backTry
    if not C_Timer then return end
    for _, sec in ipairs({ 2, 5 }) do
        C_Timer.After(sec, function()
            if try ~= G.backTry or G.mounted or Mounted() or not Want("gearMount") then return end
            ns.Safe("gear", G.PutBack)
        end)
    end
end
-- off the mount through a loading screen (a portal, an instance's door), or logged out on it and in without: what
-- you wore before the ride back on (a moment after the loading screen, your bags read by then)
function G.Unmounted()
    if not Want("gearMount") or Mounted() then return end
    local c = G.Char()
    local riding = false
    for slot, rid in pairs(G.MountItems()) do if Worn(slot) == rid then riding = true end end
    if not riding and (type(c.before) ~= "table" or not next(c.before)) then G.NoteOff() return end
    G.mounted = true
    G.Mount()
end
function G.Mount()
    if not Want("gearMount") then G.mounted = Mounted() return end
    local now = Mounted()
    if now == (G.mounted or false) then return end
    G.mounted = now
    local c = G.Char()
    if now then
        -- what you wear (or what's on its way – up again before the last ride's were back on) is kept for after; a
        -- slot already in its riding piece keeps what was kept for it (that ride's, not put back yet)
        G.NoteOff(nil, true)
        if G.FlyingMount() then   -- (flying: none of it does anything up there – a riding piece still on from the last ride: off)
            if G.RideLeft() then G.PutBack() end
            return
        end
        c.before = type(c.before) == "table" and c.before or {}
        for slot, id in pairs(G.MountItems()) do
            local cur = G.Queued(slot) or Worn(slot)
            if cur ~= id then
                c.before[slot] = cur or false
                G.Equip(id, slot, true, true)
            end
        end
    else
        G.PutBack()
        G.BackSoon()
    end
end
-- the game may still say "mounted" a moment after you got off (and say nothing more): looked at again then
function G.MountSoon()
    if G.mountSoon or not C_Timer then return end
    G.mountSoon = true
    for _, sec in ipairs({ 0.5, 1.5 }) do
        C_Timer.After(sec, function()
            if sec == 1.5 then G.mountSoon = nil end
            if Opt("gearMount") == true and G.On() and Mounted() ~= (G.mounted or false) then ns.Safe("gear", G.Mount) end
        end)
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
function G.BaseGap() local _, g = G.Grid() return math.max(0, math.floor(g + 0.5)) end
-- each of the three its own look: its buttons' size, the space between them, how many in a row (the rows follow).
-- Not set: your action buttons' size and spacing; the gear bar all in one row, your two trinkets side by side,
-- all your trinkets three in a row.
G.LOOK = { bar = "gearBar", active = "gearActive", all = "gearAll", sets = "gearSets", racial = "gearRacial" }
G.COLS = { active = 2, all = 3 }
local function Key(which, k) return (G.LOOK[which] or "gearBar") .. k end
function G.Migrate()   -- (one size, one row length for all of them, from before)
    local d = db()
    if not d then return end
    if tonumber(d.gearSize) then
        for _, p in pairs(G.LOOK) do if d[p .. "Size"] == nil then d[p .. "Size"] = d.gearSize end end
        d.gearSize = nil
    end
    if tonumber(d.gearCols) then
        if d.gearAllCols == nil and d.gearCols ~= 3 then d.gearAllCols = d.gearCols end
        d.gearCols = nil
    end
end
function G.Size(which)   -- (a button's box: the icon and its edge)
    local v = tonumber(Opt(Key(which, "Size")))
    if v then return math.max(24, math.min(80, v)) end
    return (G.Grid())
end
function G.Gap(which)   -- (between the edges: your bars' spacing, or its own)
    local v = tonumber(Opt(Key(which, "Gap")))
    if v then return math.max(0, math.min(40, v)) end
    local _, g = G.Grid()
    return math.max(0, g)
end
function G.Cols(which, n)
    local v = tonumber(Opt(Key(which, "Cols")))
    if v then return math.max(1, math.floor(v)) end
    return G.COLS[which] or math.max(1, n or 1)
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
    b.slotArt = b:CreateTexture(nil, "BACKGROUND", nil, 1)   -- (nothing in it: an empty slot, as the game's own)
    b.slotArt:SetPoint("TOPLEFT", EDGE_PAD, -EDGE_PAD); b.slotArt:SetPoint("BOTTOMRIGHT", -EDGE_PAD, EDGE_PAD)
    b.slotArt:Hide()
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetPoint("TOPLEFT", EDGE_PAD, -EDGE_PAD); b.cd:SetPoint("BOTTOMRIGHT", -EDGE_PAD, EDGE_PAD)
    if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(false) end
    b.frame = CreateFrame("Frame", nil, b)
    b.frame:SetAllPoints(b)
    b.frame:SetFrameLevel(b:GetFrameLevel() + 2)
    if K.Backdrop(b.frame, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 }) then
        b.frame:SetBackdropBorderColor(K.EDGE[1], K.EDGE[2], K.EDGE[3], 1)
    end
    b.tag = b.frame:CreateFontString(nil, "OVERLAY", "NumberFontNormal")   -- (L / R: big enough to see, outlined)
    b.tag:SetPoint("TOPLEFT", b, "TOPLEFT", EDGE_PAD + 2, -EDGE_PAD - 1)
    if b.tag.SetShadowOffset then b.tag:SetShadowColor(0, 0, 0, 1); b.tag:SetShadowOffset(1, -1) end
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
-- its tooltip: short (its name in its quality's colour, its cooldown, what a click does – nothing else: no item
-- tooltip for other addons to fill, no comparing with what you wear), the game's full one, or none
local function Quality(id)
    local f = C_Item and C_Item.GetItemQualityByID
    local ok, q = false, nil
    if f and id then ok, q = pcall(f, id) end
    q = ok and tonumber(Plain(q)) or nil
    local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end
local function Clock(s)
    s = math.ceil(s)
    if s >= 60 then return ("%d:%02d"):format(math.floor(s / 60), s % 60) end
    return s .. " s"
end
function G.TipMode()
    local m = Opt("gearTips")
    return (m == "full" or m == "off") and m or "short"
end
-- what an item does: its "Use:", "Equip:" and "Chance on hit:" lines – read from the game's tooltip text for it
-- (nothing shown, so no other addon adds to it), else its Use: spell's own words. Kept by item once read.
G.fx = {}
local function Starts(t)
    for _, k in ipairs({ ITEM_SPELL_TRIGGER_ONUSE or "Use:", ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:", ITEM_SPELL_TRIGGER_ONPROC or "Chance on hit:" }) do
        if t:sub(1, #k) == k then return true end
    end
end
-- the game's tooltip lines for it (the one worn: as worn – its enchant, its "of the Bear"), nothing shown
local function TipLines(id, worn)
    local T = C_TooltipInfo
    local ok, data = false, nil
    if T and worn and T.GetInventoryItem then ok, data = pcall(T.GetInventoryItem, "player", worn) end
    if not (ok and type(data) == "table") and T and T.GetItemByID then ok, data = pcall(T.GetItemByID, id) end
    return ok and type(data) == "table" and type(data.lines) == "table" and data.lines or nil
end
function G.Effects(id, worn)
    if not id then return {} end
    if G.fx[id] then return G.fx[id] end
    local out = {}
    for _, line in ipairs(TipLines(id, worn) or {}) do
        local t = type(line) == "table" and Plain(line.leftText) or nil
        if type(t) == "string" then t = G.Bare(t) end
        if type(t) == "string" and Starts(t) then out[#out + 1] = t end
    end
    if #out == 0 then
        local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
        local desc = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
        local okS, _, sid = false, nil, nil
        if f then okS, _, sid = pcall(f, id) end
        sid = okS and tonumber(Plain(sid)) or nil
        if sid and desc then
            local okD, d = pcall(desc, sid)
            d = okD and Plain(d) or nil
            if type(d) == "string" and d ~= "" then out[1] = (ITEM_SPELL_TRIGGER_ONUSE or "Use:") .. " " .. d end
        end
    end
    if #out > 0 then G.fx[id] = out end   -- (none yet: the game may not have it yet – asked again next time)
    return out
end
-- its base stats: the game's number lines – armor, block, damage (its speed beside it) and damage per second, "+9
-- Stamina", "+10 Fire Resistance" – in the game's colour for each ({ text, r, g, b }). Not "(2) Set:", not Durability.
-- The one worn read each time (another of the same name may be "of the Eagle"); the rest kept by item once read.
G.st = {}
local function StatLine(t) return t:match("^[%+%-]?%d") ~= nil or t:match("^%(%d+[%.,]%d") ~= nil end
-- a line's text without the game's colour codes (and the colour in them, if it starts with one)
function G.Bare(t)
    local hex = t:match("^%s*|c%x%x(%x%x%x%x%x%x)")
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]*:", ""):gsub("|r", "")
    t = t:match("^%s*(.-)%s*$") or t
    if not hex then return t end
    return t, tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end
-- the item's stats from the game itself ("+17 Stamina"), for when its tooltip's text has none of them: the main ones
-- first, in the order the game shows them; the rest (spell power, ratings) only when it has no Equip: line saying it
G.STAT_ORDER = { "RESISTANCE0_NAME", "ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT",
    "ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT", "RESISTANCE1_NAME", "RESISTANCE2_NAME", "RESISTANCE3_NAME",
    "RESISTANCE4_NAME", "RESISTANCE5_NAME", "RESISTANCE6_NAME" }
function G.ApiStats(id, worn, have, equip)
    local get = (C_Item and C_Item.GetItemStats) or GetItemStats
    if not (get and id) then return {} end
    local link = worn and GetInventoryItemLink and Plain(GetInventoryItemLink("player", worn)) or nil
    if not link then
        local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local ok, _, l = false, nil, nil
        if info then ok, _, l = pcall(info, id) end
        link = ok and Plain(l) or ("item:" .. id)
    end
    local ok, st = pcall(get, link)
    if not (ok and type(st) == "table") then return {} end
    local main, keys = {}, {}
    for _, k in ipairs(G.STAT_ORDER) do main[k] = true end
    for _, k in ipairs(G.STAT_ORDER) do if st[k] then keys[#keys + 1] = k end end
    local rest = {}
    for k in pairs(st) do
        if type(k) == "string" and not main[k] and not k:find("SOCKET") and not equip then rest[#rest + 1] = k end
    end
    table.sort(rest)
    for _, k in ipairs(rest) do keys[#keys + 1] = k end
    local out = {}
    for _, k in ipairs(keys) do
        local v = tonumber(Plain(st[k]))
        local name = type(_G[k]) == "string" and _G[k]
            or (k:gsub("^ITEM_MOD_", ""):gsub("_SHORT$", ""):gsub("_", " "):lower():gsub("^%l", string.upper))
        if v and v ~= 0 and not have[name:lower()] then
            local t = k == "RESISTANCE0_NAME" and (v .. " " .. name) or ((v > 0 and "+" or "") .. v .. " " .. name)
            out[#out + 1] = { t, 1, 1, 1 }
        end
    end
    return out
end
function G.Stats(id, worn)
    if not id then return {} end
    if not worn and G.st[id] then return G.st[id] end
    local out, equip, plus = {}, false, false
    for _, line in ipairs(TipLines(id, worn) or {}) do
        local raw = type(line) == "table" and Plain(line.leftText) or nil
        if type(raw) == "string" then
            local t, hr, hg, hb = G.Bare(raw)
            if Starts(t) then equip = true end
            if StatLine(t) then
                local rt = Plain(line.rightText)
                if type(rt) == "string" and rt ~= "" then t = t .. "   " .. G.Bare(rt) end   -- (a weapon's speed)
                local c = type(line.leftColor) == "table" and line.leftColor or nil
                local r, g, b = c and tonumber(Plain(c.r)), c and tonumber(Plain(c.g)), c and tonumber(Plain(c.b))
                if hr then r, g, b = hr, hg, hb end
                out[#out + 1] = { t, r or 1, g or 1, b or 1 }
                if t:match("^[%+%-]%d") then plus = true end
            end
        end
    end
    if not plus then   -- (no "+17 Stamina" in its text: the game's own numbers, the ones it hasn't got already)
        local have = {}
        for _, s in ipairs(out) do
            local name = s[1]:match("^[%+%-]?[%d%.,]+%s+(.-)%s*$")
            if name then have[name:lower()] = true end
        end
        for _, s in ipairs(G.ApiStats(id, worn, have, equip)) do out[#out + 1] = s end
    end
    if #out > 0 and not worn then G.st[id] = out end
    return out
end
-- Where the game puts its own tooltips – its corner, or where you moved it (Edit Mode): the game places its tooltip
-- there, and f goes the same place. False when there's no such place (yours follows the mouse): then by the button.
function G.AtTipSpot(f, owner)
    if not GameTooltip_SetDefaultAnchor then return false end
    if not pcall(GameTooltip_SetDefaultAnchor, GameTooltip, owner or UIParent) then return false end
    local ok, p, rel, rp, x, y = pcall(GameTooltip.GetPoint, GameTooltip, 1)
    if not (ok and type(p) == "string") then return false end
    if type(rel) == "string" then rel = _G[rel] end
    local k = (GameTooltip:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1)
    f:ClearAllPoints()
    f:SetPoint(p, rel or UIParent, rp or p, (tonumber(x) or 0) * k, (tonumber(y) or 0) * k)
    return true
end
-- WatchX's own small tooltip, in its look (gold, silver or black, as the theme): rows { text, r, g, b, wrap }, the
-- first its title. Placed by the button's spot on the screen (not anchored to it: some are the game's guarded kind).
local tip
function G.ShowTip(owner, anchor, rows)
    K = K or ns.Kit
    if not tip then
        tip = CreateFrame("Frame", "WatchXGearTip", UIParent)
        tip:SetFrameStrata("TOOLTIP")
        tip:SetClampedToScreen(true)
        K.Flat(tip, 0.96)
        tip.fs = {}
    end
    local PAD, MAXW = 9, 260
    local w = 0
    for i, r in ipairs(rows) do
        local f = tip.fs[i]
        if not f then
            f = tip:CreateFontString(nil, "OVERLAY")
            ns.Font(f, i == 1 and "semibold" or "regular", i == 1 and 13 or 12)   -- (Inter: its name, then its lines)
            f.wxFont = true
            f:SetJustifyH("LEFT")
            tip.fs[i] = f
        end
        f:SetWidth(0)
        f:SetWordWrap(r[5] and true or false)
        f:SetText(r[1])
        f:SetTextColor(r[2] or 1, r[3] or 1, r[4] or 1)
        local sw = f:GetStringWidth() or 0
        w = math.max(w, r[5] and math.min(sw, MAXW) or sw)
        f:Show()
    end
    for i = #rows + 1, #tip.fs do tip.fs[i]:Hide() end
    w = math.max(w, 60)
    local y = -PAD
    for i = 1, #rows do
        local f = tip.fs[i]
        f:SetWidth(w)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", tip, "TOPLEFT", PAD, y)
        y = y - (f:GetStringHeight() or 12) - (i == 1 and 4 or 2)
    end
    tip:SetSize(w + 2 * PAD, -y + PAD - 2)
    tip:ClearAllPoints()
    if G.AtTipSpot(tip, owner) then tip:Show() return end
    local k = owner:GetEffectiveScale() / tip:GetEffectiveScale()
    local l, r, t = (owner:GetLeft() or 0) * k, (owner:GetRight() or 0) * k, (owner:GetTop() or 0) * k
    tip:ClearAllPoints()
    if anchor == "ANCHOR_LEFT" then tip:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", l, t + 2)
    elseif anchor == "ANCHOR_RIGHT" then tip:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", r, t + 2)
    elseif anchor == "ANCHOR_BOTTOM" then tip:SetPoint("TOP", UIParent, "BOTTOMLEFT", (l + r) / 2, (owner:GetBottom() or 0) * k - 4)
    else tip:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (l + r) / 2, t + 4) end
    tip:Show()
end
function G.HideTip()
    if tip then tip:Hide() end
    GameTooltip:Hide()
end
-- the theme's highlight for what you wear: gold – silver white – white (its L / R in the dark look)
local function Lit()
    local t = ns.ThemeName and ns.ThemeName()
    if t == "slate" then return 1, 1, 1, 1 end
    if t == "era" then return 0.92, 0.94, 1, 1 end
    return 1, 0.82, 0.2, 1
end
local function LitHex() local r, g, b = Lit() return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
-- the edge of what you wear: lit (gold, silver) – the dark look: as every other button's (its L / R says it)
local function LitEdge()
    local t = ns.ThemeName and ns.ThemeName()
    if t == "slate" then K = K or ns.Kit return K.EDGE[1], K.EDGE[2], K.EDGE[3], 1 end
    return Lit()
end
-- id: the item (nil: the slot's empty) · worn: the slot it's worn in · lines: { text, r, g, b } after it.
-- Short: the item itself – its name, its stats, what it does, its cooldown (no clicks, no price, no sets). The game's: its own
-- tooltip and what a click does. None: nothing.
function G.Tip(owner, anchor, id, worn, lines, empty)
    local mode = G.TipMode()
    if mode == "off" then return end
    if mode == "full" and id then
        if not (GameTooltip_SetDefaultAnchor and pcall(GameTooltip_SetDefaultAnchor, GameTooltip, owner)) then   -- (the game's place)
            GameTooltip:SetOwner(owner, anchor)
        end
        if worn then pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", worn)
        else pcall(GameTooltip.SetItemByID, GameTooltip, id) end
        for _, l in ipairs(lines or {}) do GameTooltip:AddLine(l[1], l[2] or 0.6, l[3] or 0.6, l[4] or 0.6) end
        GameTooltip:Show()
        return
    end
    local rows = {}
    if id then local r, g, b = Quality(id); rows[1] = { G.Name(id), r, g, b } else rows[1] = { empty or "Empty", 0.6, 0.6, 0.6 } end
    for _, s in ipairs(G.Stats(id, worn)) do rows[#rows + 1] = { s[1], s[2], s[3], s[4], true } end
    for _, t in ipairs(G.Effects(id, worn)) do rows[#rows + 1] = { t, 0.12, 1, 0.12, true } end
    local left = id and G.Left(id, worn) or 0
    if left > 0 then rows[#rows + 1] = { "Cooldown " .. Clock(left), 1, 0.35, 0.35 } end
    G.ShowTip(owner, anchor, rows)
end
-- the time left, on the button (when the game's own cooldown numbers are off – Options: Action Bars): written once a
-- second, only while one is counting down
local cdBtns, cdTicker = {}, nil
local function Short(left, big)
    left = math.ceil(left)
    if left >= 3600 then return math.floor(left / 3600) .. "h" end
    if big and left >= 60 then return math.ceil(left / 60) .. "m" end   -- (big: short enough to fit the button)
    if left >= 60 then return ("%d:%02d"):format(math.floor(left / 60), left % 60) end
    return tostring(left)
end
-- Big cooldown numbers (Settings > Gear & trinkets): the time left large in the middle of each button – the game's
-- small numbers off on them; gold in its last 10 seconds
function G.BigCd() return Opt("gearBigCd") == true end
local function GameNumbers()
    if not GetCVarBool then return false end
    local ok, v = pcall(GetCVarBool, "countdownForCooldowns")
    return ok and v == true
end
local function CdText(b)
    local left = b.cdEnd and (b.cdEnd - GetTime()) or 0
    local big = G.BigCd()
    if b.bigCd ~= big and b.cd and b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(big); b.bigCd = big end
    if left <= 0 or not b:IsShown() or (GameNumbers() and not big) then
        if b.cdText then b.cdText:SetText("") end
        if left <= 0 or not b:IsShown() then cdBtns[b] = nil end
        return
    end
    if not b.cdText then
        b.cdText = b.frame:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        b.cdText:SetPoint("CENTER", b, "CENTER", 0, 0)
        if b.cdText.SetShadowOffset then b.cdText:SetShadowColor(0, 0, 0, 1); b.cdText:SetShadowOffset(1, -1) end
        b.cdFont = { b.cdText:GetFont() }
    end
    local size = big and math.max(10, math.floor(((b:GetWidth() or 36) - 2 * EDGE_PAD) * 0.5 + 0.5)) or 0
    if b.cdSize ~= size and b.cdFont and b.cdFont[1] then
        b.cdSize = size
        if big then b.cdText:SetFont(b.cdFont[1], size, "THICKOUTLINE") else b.cdText:SetFont(b.cdFont[1], b.cdFont[2], b.cdFont[3]) end
    end
    if big and left <= 10 then b.cdText:SetTextColor(1, 0.82, 0) else b.cdText:SetTextColor(1, 1, 1) end
    b.cdText:SetText(Short(left, big))
end
local function CdTick()
    for b in pairs(cdBtns) do CdText(b) end
    if not next(cdBtns) and cdTicker then cdTicker:Cancel(); cdTicker = nil end
end
G.CdTick = CdTick   -- (tests)
local function SetCd(b, s, d)
    local on = s and d and s > 0 and d > 1.5
    -- (the same as on it already – each cast, each item used paints the buttons: not set again)
    if (on and b.cdS == s and b.cdD == d) or (not on and b.cdS == false) then G.CdRun(b) return end
    if on then b.cd:SetCooldown(s, d); b.cd:Show(); b.cdEnd = s + d; b.cdS, b.cdD = s, d
    else b.cd:Hide(); b.cdEnd = nil; b.cdS, b.cdD = false, nil end
    G.CdRun(b)
end
-- its time left on it, counted down each second while any button has one
function G.CdRun(b)
    if b.cdEnd then cdBtns[b] = true end
    CdText(b)
    if next(cdBtns) and not cdTicker and C_Timer and C_Timer.NewTicker then
        cdTicker = C_Timer.NewTicker(1, function() ns.Safe("gear", CdTick) end)
    end
end
-- a set's button (on the bar, in its list): its icon, its name on it, lit while you wear it
local function Named(b)
    if b.name then return b.name end
    b.name = b.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmallOutline")
    b.name:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 4, 5)
    b.name:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 5)
    b.name:SetWordWrap(false)
    return b.name
end
local function PaintSet(b, set)
    K = K or ns.Kit
    b.set = set
    Named(b):SetText(set and set.name or "")
    b.name:Show()
    b.icon:SetTexture(set and set.icon or "Interface\\Icons\\INV_Chest_Chain_15")
    b.icon:SetDesaturated(false)
    SetCd(b); b.tag:SetText(""); b.badge:SetText("")
    local waits = false
    for slot, id in pairs(set and set.items or {}) do if G.pending[slot] == id then waits = true end end
    b.wait:SetShown(waits)
    if b.frame.SetBackdropBorderColor then
        if set and G.Wearing(set) then b.frame:SetBackdropBorderColor(LitEdge()) else b.frame:SetBackdropBorderColor(K.EDGE[1], K.EDGE[2], K.EDGE[3], 1) end
    end
end

local tools   -- (the look panel in Unlock bars – below)
-- a holder you drag (Unlock bars), its buttons in it; in Unlock a box over it takes the drag (its buttons don't)
local function Holder(name, point, def, label, which)
    local f = CreateFrame("Frame", name, UIParent)
    f.which = which
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetSize(60, 60)
    K.LoadPoint(f, point, def)
    f:SetScale(K.ClampScale(db()[point .. "Scale"]))
    f.pointKey, f.title = point, label
    f.wxGroup = true   -- (hung on another gear bar: lined up and to the middle as one with it – ns.GroupRect)
    f.box = CreateFrame("Frame", nil, f)
    f.box:SetAllPoints()
    f.box:SetFrameLevel(f:GetFrameLevel() + 20)
    K.Flat(f.box, 0.45)
    f.box:EnableMouse(true)
    f.box:RegisterForDrag("LeftButton")
    f.box:Hide()
    if ns.MoveHover then ns.MoveHover(f.box) end
    f:SetScript("OnDragStart", function(self)
        if ns.IsMoving and ns.IsMoving() and not InCombatLockdown() then
            self.dragging = true
            if tools then tools:Hide() end   -- (out of the way while it moves – back beside it where it lands)
            self:StartMoving()
        end
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        -- beside another gear bar: hung on it; near your action bars: in their grid (a button's width and their gap
        -- apart); else lined up with the others
        if not G.SnapGlue(self) and not G.SnapGrid(self) and ns.Snap then ns.Snap(self) end
        K.SavePoint(self, point)
        for _, h in pairs(G.Holders()) do   -- (those hung on it came along: their places on screen too)
            if h ~= self and G.HangsOn(h, self) then K.SavePoint(h, h.pointKey) end
        end
        G.ShowTools(self)
    end)
    f.box:SetScript("OnDragStart", function() f:GetScript("OnDragStart")(f) end)
    f.box:SetScript("OnDragStop", function() f:GetScript("OnDragStop")(f) end)
    f.box:EnableMouseWheel(true)
    f.box:SetScript("OnMouseWheel", function(_, delta)
        if not (ns.IsMoving and ns.IsMoving()) or InCombatLockdown() then return end
        local k = IsShiftKeyDown() and "Gap" or IsControlKeyDown() and "Cols" or "Size"
        G.Nudge(f, k, delta > 0 and 1 or -1)
    end)
    f.box:HookScript("OnEnter", function() G.ShowTools(f) end)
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
    if math.abs(G.Size(f.which) * sc - (bw + 2 * out)) > 1.5 then return false end   -- (sized by the wheel: not their size)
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
-- Hung together: a gear bar let go beside another (racials by your trinkets …) – a button's width from it or less, or
-- over its edge by half a button at most, level with it more or less – goes right next to it, as far from it as that
-- bar's buttons are from each other, its top with the other's (beside it) or its left edge (over or under it). It hangs on it then: move the other and it
-- comes along, a button more or less and it stays beside it. Dragged away: on its own again. Kept: which bar and
-- which side (gearGlue), and its place on screen as well (for a bar that's off)
G.SIDES = { right = { "TOPLEFT", "TOPRIGHT", 1, 0 }, left = { "TOPRIGHT", "TOPLEFT", -1, 0 },
    below = { "TOPLEFT", "BOTTOMLEFT", 0, -1 }, above = { "BOTTOMLEFT", "TOPLEFT", 0, 1 } }
function G.GlueOf(which)
    local g = db() and db().gearGlue
    g = type(g) == "table" and g[which]
    return type(g) == "table" and G.SIDES[g.side] and g or nil
end
-- t hangs on f – straight or through another
function G.HangsOn(t, f)
    local hs, x = G.Holders(), t
    for _ = 1, 6 do
        local g = x and G.GlueOf(x.which)
        x = g and hs[g.to]
        if not x then return false end
        if x == f then return true end
    end
    return false
end
function G.Hang(f, o, side)
    local s = G.SIDES[side]
    if not (f and o and s) or InCombatLockdown() then return false end
    local gap = G.Gap(o.which)
    f:ClearAllPoints()
    f:SetPoint(s[1], o, s[2], s[3] * gap, s[4] * gap)
    return true
end
local function Box(f)   -- (on the screen, its scale counted)
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if not (l and r and t and b) then return nil end
    local sc = f:GetEffectiveScale() or 1
    return l * sc, r * sc, t * sc, b * sc
end
-- let go: beside another gear bar – hung on it. True if it did
function G.SnapGlue(f)
    local d = db()
    if not (d and f and f.which) then return false end
    if type(d.gearGlue) == "table" then d.gearGlue[f.which] = nil end   -- (moved: on its own, unless it lands by one)
    local l, r, t, b = Box(f)
    if not l then return false end
    local reach = G.Size(f.which) * (f:GetEffectiveScale() or 1)
    local best, side, bestD
    for _, o in pairs(G.Holders()) do
        if o ~= f and o:IsShown() and not G.HangsOn(o, f) then
            local ol, orr, ot, ob = Box(o)
            if ol then
                local level, under = math.min(t, ot) - math.max(b, ob), math.min(r, orr) - math.max(l, ol)
                local cx, cy = (l + r) / 2, (t + b) / 2
                for _, c in ipairs({ { "right", l - orr, level, cx > orr }, { "left", ol - r, level, cx < ol },
                    { "below", ob - t, under, cy < ob }, { "above", b - ot, under, cy > ot } }) do
                    -- (a gap of a button or less – or over it by half a button at most, its middle past the edge: let
                    -- go on top of it, not)
                    if c[3] > 0 and c[4] and c[2] <= reach and c[2] >= -reach / 2 and (not bestD or math.abs(c[2]) < bestD) then best, side, bestD = o, c[1], math.abs(c[2]) end
                end
            end
        end
    end
    if not best then return false end
    G.Hang(f, best, side)
    d.gearGlue = type(d.gearGlue) == "table" and d.gearGlue or {}
    d.gearGlue[f.which] = { to = best.which, side = side }
    return true
end
-- each one that hangs on another: on it again (after a reload, a bar turned on, its size changed)
function G.Glue()
    local hs = G.Holders()
    for which, f in pairs(hs) do
        local g = G.GlueOf(which)
        local o = g and hs[g.to]
        if o and not f.dragging and not G.HangsOn(o, f) then
            local _, rel = f:GetPoint()
            if rel ~= o then G.Hang(f, o, g.side) end
        end
    end
end
function G.Label(f)
    if f and f.label then
        local A = ns.C.accent
        f.label:Set(f, ("|cff%02x%02x%02x"):format(math.floor(A[1] * 255), math.floor(A[2] * 255), math.floor(A[3] * 255)) .. f.title
            .. "|r · drag to move · wheel: size · Shift-wheel: space · Ctrl-wheel: in a row")
    end
end

-- Unlock bars: under the bar you point at, its look – its buttons' size, the space between them, how many in a row
-- (the rows follow), the tooltips – and Reset (as your action buttons). Not set: grey.
local LOOKS = { { "Size", "Size", 2 }, { "Gap", "Space", 1 }, { "Cols", "In a row", 1 } }
local function LookValue(f, k)
    local w = f.which
    if k == "Size" then return math.floor(G.Size(w) + 0.5) end
    if k == "Gap" then return math.floor(G.Gap(w) + 0.5) end
    local n = math.max(1, f.count or 1)
    return math.min(G.Cols(w, n), n)
end
function G.Nudge(f, k, dir)
    if InCombatLockdown() then return end
    local w, n = f.which, math.max(1, f.count or 1)
    local step = k == "Size" and 2 or 1
    local v = LookValue(f, k) + dir * step
    if k == "Size" then
        v = math.max(24, math.min(80, v))
        if math.abs(v - G.Base()) <= 1 then v = nil end
    elseif k == "Gap" then
        v = math.max(0, math.min(40, v))
        if v == G.BaseGap() then v = nil end
    else
        v = math.max(1, math.min(n, v))
        if v == (G.COLS[w] or n) then v = nil end
    end
    G.SetOpt(Key(w, k), v)
end
function G.ResetLook(f)
    if InCombatLockdown() then return end
    for _, l in ipairs(LOOKS) do db()[Key(f.which, l[1])] = nil end
    db()[f.pointKey .. "Scale"] = nil
    f:SetScale(1)
    G.SetOpt(Key(f.which, "Size"), nil)
end
local TIPS = { { "short", "Short" }, { "full", "The game's" }, { "off", "None" } }
-- a small panel beside the bar (the side with room): its name, then a row for each, the tooltips, Reset
local function Tools()
    if tools then return tools end
    tools = CreateFrame("Frame", "WatchXGearTools", UIParent)
    tools:SetFrameStrata("DIALOG")
    tools:SetClampedToScreen(true)
    tools:EnableMouse(true)
    K.Flat(tools, 0.96)
    local W, PAD, ROW = 212, 12, 30
    tools:SetWidth(W)
    tools.title = tools:CreateFontString(nil, "OVERLAY")
    ns.Font(tools.title, "semibold", 13)
    tools.title.wxFont = true
    tools.title:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
    tools.title:SetPoint("TOPLEFT", tools, "TOPLEFT", PAD, -PAD)
    tools.title:SetPoint("RIGHT", tools, "RIGHT", -PAD, 0)
    tools.title:SetJustifyH("LEFT")
    tools.title:SetWordWrap(false)
    tools.val = {}
    local y = -PAD - 24
    -- a row: its name on the left, its control on the right (26 tall)
    local function row(text)
        local t = tools:CreateFontString(nil, "OVERLAY")
        t:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
        t:SetPoint("LEFT", tools, "TOPLEFT", PAD, y - 13)
        t:SetText(text)
        return t
    end
    for _, l in ipairs(LOOKS) do
        row(l[2])
        local st = ns.Stepper(tools, function(d) G.Nudge(tools.f, l[1], d) end, 100)
        st:SetPoint("TOPRIGHT", tools, "TOPRIGHT", -PAD, y)
        tools.val[l[1]] = st.val
        tools[l[1]] = { minus = st.minus, plus = st.plus }
        y = y - ROW
    end
    row("Tooltips")
    tools.tips = K.Button(tools, "", 100, 26)
    ns.PickButton(tools.tips, "Tooltips", TIPS, G.TipMode, function(v) db().gearTips = v ~= "short" and v or nil end, function()
        G.ShowTools(tools.f)
        if ns.RefreshGearPage then ns.RefreshGearPage() end
    end)
    tools.tips:SetWidth(100)
    tools.tips:SetPoint("TOPRIGHT", tools, "TOPRIGHT", -PAD, y)
    y = y - ROW - 6
    -- Center: its middle on the screen's (as high as it is) · Reset: its size, space and row as your action buttons
    local half = (W - 2 * PAD - 8) / 2
    tools.center = K.Button(tools, "Center", half, 24, function()
        if ns.CenterOne and tools.f then ns.CenterOne(tools.f); G.ShowTools(tools.f) end
    end)
    tools.center:SetPoint("TOPLEFT", tools, "TOPLEFT", PAD, y)
    tools.reset = K.Button(tools, "Reset", half, 24, function() G.ResetLook(tools.f) end)
    tools.reset:SetPoint("LEFT", tools.center, "RIGHT", 8, 0)
    tools.hint = tools:CreateFontString(nil, "OVERLAY")
    tools.hint:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    tools.hint:SetPoint("TOPLEFT", tools.center, "BOTTOMLEFT", 0, -8)
    tools.hint:SetWidth(W - 2 * PAD)
    tools.hint:SetJustifyH("LEFT")
    tools.hint:SetText("Grey: as your action buttons")
    tools:SetHeight(-y + 24 + 8 + 14 + PAD)
    tools:Hide()
    return tools
end
function G.ShowTools(f)
    if not (f and ns.IsMoving and ns.IsMoving() and f:IsShown()) then if tools then tools:Hide() end return end
    local t = Tools()
    t.f = f
    t.title:SetText(f.title)
    for _, l in ipairs(LOOKS) do
        local own = tonumber(Opt(Key(f.which, l[1]))) ~= nil
        t.val[l[1]]:SetText((own and "" or "|cff9d9d9d") .. LookValue(f, l[1]) .. (own and "" or "|r"))
    end
    t.tips.Paint()
    -- beside it, its top with the bar's: on the side with more room – the other if that one hasn't room for it (by the
    -- screen's edge); neither (a wide bar): over it, or under it – never on the bar
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local l, r, top, bottom = (f:GetLeft() or 0) * k, (f:GetRight() or 0) * k, (f:GetTop() or 0) * k, (f:GetBottom() or 0) * k
    local sw, sh, w, h = UIParent:GetWidth(), UIParent:GetHeight(), t:GetWidth(), t:GetHeight()
    local leftOK, rightOK = l - 8 >= w, sw - r - 8 >= w
    local wantLeft = (l + r) / 2 > sw / 2
    t:ClearAllPoints()
    if leftOK and (wantLeft or not rightOK) then t:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", l - 8, top)
    elseif rightOK then t:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r + 8, top)
    elseif sh - top - 8 >= h then t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", math.max(0, math.min(l, sw - w)), top + 8)
    else t:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", math.max(0, math.min(l, sw - w)), bottom - 8) end
    t:Show()
end

-- Shift-right-click on any of the buttons: their settings
function G.ToSettings(btn)
    if btn == "RightButton" and IsShiftKeyDown() then
        G.HideTip()
        ns.OpenWindow("gear")
        return true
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
        if self.holdTo and GetTime() < self.holdTo then return end   -- (a look at it from the settings: a few seconds)
        if self.char and not self.owner:IsVisible() then self:Hide() return end   -- (the character window shut)
        if not (self:IsMouseOver() or (self.owner and self.owner:IsMouseOver())) then self:Hide() end
    end)
    return fly
end
-- Lists only with Shift (Settings > Gear & trinkets): a slot's list and the trinket menu open only while you hold
-- Shift – press it with the mouse on the button and it opens then (passing over the bar opens nothing)
function G.ListNow() return Opt("gearMenuShift") ~= true or (IsShiftKeyDown and IsShiftKeyDown()) and true or false end
function G.ShiftDown()
    local h = G.charHover
    if h and h[1]:IsVisible() and h[1]:IsMouseOver() then
        if G.ListNow() then G.ShowFly(h[1], h[2], nil, true) end
        return
    end
    local b = G.hover
    if Opt("gearMenuShift") ~= true or not (b and b.slot and b:IsShown() and b:IsMouseOver()) or not G.ListNow() then return end
    if (b.slot == 13 or b.slot == 14) and G.AllOpen() then return end
    if fly and fly:IsShown() and fly.again and fly.again[1] == b then return end
    G.ShowFly(b, b.slot)
end
-- a look at the trinket menu from the settings: open over the bar a few seconds (the bar on, All your trinkets off)
function G.MenuPreview()
    local _, act = G.Frames()   -- (the bars are made further down)
    if InCombatLockdown() or not (act and act:IsShown()) or G.AllOpen() then return false end
    local b = act.btns and act.btns[1]
    if not b then return false end
    G.ShowFly(b, 13)
    local f = Fly()
    if not f:IsShown() then return false end
    f.holdTo = GetTime() + 3
    return true
end
-- which way a button's list opens: up from one low on the screen, down from one high up (its tooltip the other way)
function G.FlyUp(owner)
    return (owner:GetBottom() or 0) * owner:GetEffectiveScale() < (UIParent:GetHeight() * UIParent:GetEffectiveScale()) / 2
end
G.MENU_COLS = 2   -- (your trinkets over the bar: this many in a row, the rows going away from it)
-- the trinket menu's look (Settings > Gear & trinkets): where – over or under the bar by its place on the screen
-- ("auto"), over, under, left or right of it; how many in a row (1: straight up); its size against the bar's buttons
G.MENU_WHERE = { "auto", "up", "down", "left", "right" }
function G.MenuWhere()
    local v = Opt("gearMenuWhere")
    for _, w in ipairs(G.MENU_WHERE) do if v == w then return v end end
    return "auto"
end
function G.MenuCols() local n = tonumber(Opt("gearMenuCols")) return n and math.max(1, math.min(10, math.floor(n))) or G.MENU_COLS end
function G.MenuScale() local n = tonumber(Opt("gearMenuScale")) return n and math.max(0.5, math.min(2, n)) or 1 end
-- its rows go up (from the bar's top, or beside it from its bottom) – or down
function G.MenuUp(owner)
    local w = G.MenuWhere()
    if w == "up" then return true end
    if w == "down" then return false end
    return G.FlyUp(owner)
end
-- an item in the character window's list: the game's own tooltip right by it, as the slots there have – the one in your
-- bag (its enchant with it), whatever Tooltips is set to for WatchX's bars
function G.CharTip(b)
    b.wxOwnTip = true   -- (not a bag slot: the scroll button and the sell guard stay off it – Scrolls.lua, BagSets.lua)
    GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
    local at, C, ok = InBags(b.id), C_Container, false
    if at and C and C.GetContainerItemID then
        local okI, id = pcall(C.GetContainerItemID, at[1], at[2])
        if okI and Plain(id) == b.id then ok = pcall(GameTooltip.SetBagItem, GameTooltip, at[1], at[2]) end
    end
    if not ok then pcall(GameTooltip.SetItemByID, GameTooltip, b.id) end
    GameTooltip:AddLine("Click: wear it", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Shift-click: hide it from these lists", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end
-- (char: a slot of the game's character window – the list beside it, as big as it; a click wears it in that very slot)
function G.ShowFly(owner, slot, sets, char)
    if not owner or (ns.IsMoving and ns.IsMoving()) then return end
    local list = sets or G.ForSlot(slot)
    local f = Fly()
    f.again = { owner, slot, sets, char }
    f.char = char
    f.holdTo = nil
    if #list == 0 then f:Hide() return end
    f.menu = nil
    -- a trinket you wear: every trinket in your bags, a grid over its bar (under it, the bar high up) – left-click: your
    -- left slot, right-click: your right, whichever of the two you came from; open while the mouse is on the bar or it
    local holder = owner:GetParent()
    local menu = not sets and not char and (slot == 13 or slot == 14) and holder ~= nil and holder.GetLeft ~= nil
    local which = holder and holder.which
    local size, gap = G.Size(which), math.min(G.Gap(which), 6)
    if menu then size = math.floor(size * G.MenuScale() + 0.5) end
    if char then size, gap = math.floor((owner:GetWidth() or 37) + 0.5), 3 end
    f:SetScale(owner:GetEffectiveScale() / UIParent:GetEffectiveScale())
    for i, id in ipairs(list) do
        local b = f.btns[i]
        if not b then
            b = CreateFrame("Button", nil, f)
            Skin(b)
            b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            b:SetScript("OnClick", function(self, btn)
                if G.ToSettings(btn) then f:Hide() return end
                if self.set then
                    if btn == "RightButton" then G.OpenManager() else G.Wear(self.set.name) end
                    f:Hide()
                    return
                end
                local s = self.slot
                if btn == "LeftButton" and (IsShiftKeyDown() or IsAltKeyDown()) then   -- (out of the lists)
                    G.HideOne(self.id)
                    G.HideTip()
                    if f.again then G.ShowFly(f.again[1], f.again[2], f.again[3], f.again[4]) else f:Hide() end   -- (the list again, without it)
                    return
                end
                if (s == 13 or s == 14) and not f.char then s = btn == "RightButton" and 14 or 13 end   -- (left: left slot · right: right)
                G.Equip(self.id, s)
                f:Hide()
            end)
            b:SetScript("OnEnter", function(self)
                if self.set then return end   -- (a set: its name is on it)
                if f.char then G.CharTip(self) return end
                local tr = self.slot == 13 or self.slot == 14
                -- (the grid: its tip beside it, not over its next ones)
                G.Tip(f.menu and f or self, "ANCHOR_RIGHT", self.id, nil, { { tr and "Left-click: left slot · right-click: right" or "Click: wear it" },
                    { "Shift-click: hide it from these lists" } })
            end)
            b:SetScript("OnLeave", function() G.HideTip() end)
            f.btns[i] = b
        end
        b:SetSize(size, size)
        if sets then
            b.id, b.slot = nil, nil
            PaintSet(b, id)
        else
            b.id, b.slot, b.set = id, slot, nil
            if b.name then b.name:Hide() end
            b.icon:SetTexture(G.Icon(id))
            if b.frame.SetBackdropBorderColor then b.frame:SetBackdropBorderColor(K.EDGE[1], K.EDGE[2], K.EDGE[3], 1) end
            local left, s, d = G.Left(id)
            SetCd(b, left > 0 and s or nil, d)
            b.tag:SetText(""); b.badge:SetText(""); b.wait:Hide()
        end
        b:Show()
    end
    for i = #list + 1, #f.btns do f.btns[i]:Hide() end
    local up = G.FlyUp(owner)
    if char then
        -- level with the slot, going in over the picture of you (the left slots' to the right, the right ones' to the
        -- left), the weapons' under them: the game's own tooltip is above the slot. 5 in a row, the first nearest
        local under = slot >= 16
        local left = not under and (slot == 10 or slot == 6 or slot == 7 or slot == 8 or (slot >= 11 and slot <= 14))
        local cols = math.min(5, #list)
        local rows = math.ceil(#list / cols)
        local from = left and "TOPRIGHT" or "TOPLEFT"
        f:SetSize(cols * (size + gap) - gap, rows * (size + gap) - gap)
        for i, b in ipairs(f.btns) do
            if i > #list then break end
            local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
            b:ClearAllPoints()
            b:SetPoint(from, f, from, (left and -1 or 1) * c * (size + gap), -r * (size + gap))
        end
        local k = owner:GetEffectiveScale() / f:GetEffectiveScale()
        local l, r, t, bt = owner:GetLeft() or 0, owner:GetRight() or 0, owner:GetTop() or 0, owner:GetBottom() or 0
        f:ClearAllPoints()
        if under then f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * k, bt * k - 2)
        elseif left then f:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", l * k - 2, t * k)
        else f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", r * k + 2, t * k) end
        f.owner, f.t = owner, 0
        f:Show()
        return
    end
    if menu then
        -- over / under the bar: its left with the bar's, the first row nearest it; left / right of it: level with the
        -- bar (its bottom, the rows going up – or its top, going down), the first one nearest the bar
        local where = G.MenuWhere()
        up = G.MenuUp(owner)
        local side = where == "left" or where == "right"
        local cols = math.min(G.MenuCols(), #list)
        local rows = math.ceil(#list / cols)
        f:SetSize(cols * (size + gap) - gap, rows * (size + gap) - gap)
        for i, b in ipairs(f.btns) do
            if i > #list then break end
            local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
            if where == "left" then c = cols - 1 - c end
            b:ClearAllPoints()
            b:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", f, up and "BOTTOMLEFT" or "TOPLEFT", c * (size + gap), (up and 1 or -1) * r * (size + gap))
        end
        local k = holder:GetEffectiveScale() / f:GetEffectiveScale()
        local l, r, t, bt = holder:GetLeft() or 0, holder:GetRight() or 0, holder:GetTop() or 0, holder:GetBottom() or 0
        f:ClearAllPoints()
        if where == "right" then f:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", UIParent, "BOTTOMLEFT", r * k + 4, (up and bt or t) * k)
        elseif where == "left" then f:SetPoint(up and "BOTTOMRIGHT" or "TOPRIGHT", UIParent, "BOTTOMLEFT", l * k - 4, (up and bt or t) * k)
        elseif up then f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * k, t * k + 4)
        else f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * k, bt * k - 4) end
        f.side = side
        f.owner, f.menu = holder, true
        f.t = 0
        f:Show()
        return
    end
    -- one over the other, straight up from a button low on the screen (down from one high up) – the first nearest it;
    -- 8 to a column, then the next beside it (your sets read top-down, as in the Equipment Manager)
    local per = math.min(8, #list)
    local cols = math.ceil(#list / per)
    f:SetSize(cols * (size + gap) - gap, per * (size + gap) - gap)
    for i, b in ipairs(f.btns) do
        if i > #list then break end
        local c, r = math.floor((i - 1) / per), (i - 1) % per
        if sets and up then r = per - 1 - r end
        b:ClearAllPoints()
        b:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", f, up and "BOTTOMLEFT" or "TOPLEFT", c * (size + gap), (up and 1 or -1) * r * (size + gap))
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

-- the game's character window: hover a slot there and see what you carry for it, click one to wear it (asked for).
-- Only listened to, nothing of the game's changed
G.CHAR = { Head = 1, Neck = 2, Shoulder = 3, Back = 15, Chest = 5, Wrist = 9, Hands = 10, Waist = 6, Legs = 7, Feet = 8,
    Finger0 = 11, Finger1 = 12, Trinket0 = 13, Trinket1 = 14, MainHand = 16, SecondaryHand = 17, Ranged = 18 }
local charDone = {}
function G.HookChar()
    for name, slot in pairs(G.CHAR) do
        local b = _G["Character" .. name .. "Slot"]
        if type(b) == "table" and b.HookScript and not charDone[slot] then
            charDone[slot] = true
            b:HookScript("OnEnter", function(self)
                if not (db() and Want("gearChar")) then return end
                G.charHover = { self, slot }
                if CursorHasItem and Plain(CursorHasItem()) == true then return end   -- (you're putting one there yourself)
                if G.ListNow() then ns.Safe("gear", G.ShowFly, self, slot, nil, true) end
            end)
            b:HookScript("OnLeave", function() G.charHover = nil end)
        end
    end
end

-- a button for a slot you wear: the game's own kind (click: use it – in a fight too); hover: what to swap in
local function SlotButton(parent, slot, name)
    local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")   -- (both: the game's "cast on key down" setting takes one of them)
    b:SetAttribute("type", "item")
    b:SetAttribute("item", tostring(slot))
    -- Shift-right-click: not used – the settings open instead (an empty macro: nothing for the game to do)
    b:SetAttribute("shift-type2", "macro")
    b:SetAttribute("shift-macrotext2", "")
    b:HookScript("OnClick", function(self, btn, down)
        if G.logging then G.Say(("  %.2f |cff40ff40You clicked %s|r (%s, %s)."):format(GetTime() % 100, G.SLOTS[self.slot][1], tostring(btn), down and "down" or "up")) end
        if not down then G.ToSettings(btn) end
    end)
    b.slot = slot
    Skin(b, true)
    b:HookScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        -- (its tip the other way from its list – over it, it hid the list)
        local up
        if self.slot == 13 or self.slot == 14 then up = not G.AllOpen() and G.MenuUp(self) else up = G.FlyUp(self) end
        G.Tip(self, up and "ANCHOR_BOTTOM" or "ANCHOR_TOP", Worn(self.slot), self.slot,
            { { G.HasUse(Worn(self.slot)) and "Click: use it" or "No Use: – nothing to click" } }, G.SLOTS[self.slot][1] .. ": empty")
        -- a trinket you wear: its swap list only while All your trinkets is off (on, they're all on screen already)
        G.hover = self
        if not ((self.slot == 13 or self.slot == 14) and G.AllOpen()) and G.ListNow() then G.ShowFly(self, self.slot) end
    end)
    b:HookScript("OnLeave", function(self) G.HideTip(); if G.hover == self then G.hover = nil end end)
    b:HookScript("OnMouseDown", function(self, btn) if btn == "LeftButton" then G.Press(self) end end)
    return b
end
-- a slot with nothing in it: no picture – an empty slot as your action bars show one: the game's plain one (its
-- SlotBackground: stone, nothing drawn on it – not its SlotArt, the one with the claw), in its colour there (grey with
-- the Dark look); else a see-through dark one
G.SLOT_ATLAS = "UI-HUD-ActionBar-IconFrame-Background"
local function Num(v) v = Plain(v) return type(v) == "number" and v or nil end
function G.Empty(b, on)
    local t = b.slotArt
    if not t then return end
    b.back:SetShown(not on)
    t:SetShown(on)
    if not on then return end
    local src = type(_G.ActionButton1) == "table" and _G.ActionButton1.SlotBackground
    if type(src) ~= "table" then src = nil end
    local atlas
    if src and src.GetAtlas then
        local ok, a = pcall(src.GetAtlas, src)
        atlas = ok and type(Plain(a)) == "string" and a ~= "" and a or nil
    end
    if not atlas and C_Texture and C_Texture.GetAtlasInfo then
        local ok, info = pcall(C_Texture.GetAtlasInfo, G.SLOT_ATLAS)
        if ok and info then atlas = G.SLOT_ATLAS end
    end
    if not (atlas and t.SetAtlas and pcall(t.SetAtlas, t, atlas)) then
        t:SetDesaturated(false); t:SetVertexColor(1, 1, 1, 1)
        t:SetColorTexture(0, 0, 0, 0.45)
        return
    end
    local r, g, bl, a = 1, 1, 1, 1
    local desat = false
    if src then
        local ok, r2, g2, b2, a2 = pcall(src.GetVertexColor, src)
        if ok and Num(r2) and Num(g2) and Num(b2) then r, g, bl, a = r2, g2, b2, Num(a2) or 1 end
        local okD, d = pcall(src.IsDesaturated or function() end, src)
        desat = okD and Plain(d) == true
    end
    t:SetDesaturated(desat)
    t:SetVertexColor(r, g, bl, a)
end
local function PaintSlot(b)
    local id = Worn(b.slot)
    local want = G.pending[b.slot]
    b.icon:SetTexture(want and G.Icon(want) or (id and G.Icon(id)) or (GetInventoryItemTexture and select(2, pcall(GetInventoryItemTexture, "player", b.slot))) or nil)
    b.icon:SetDesaturated(want ~= nil)
    b.wait:SetShown(want ~= nil)
    if not id and not want then b.icon:SetTexture(nil) end
    G.Empty(b, not id and not want)
    local _, s, d = G.Left(id, b.slot)
    SetCd(b, s, d)
    G.SetUse(b)
    if b.hotkey then b.hotkey:SetText(G.ShortKey(G.Key(b.slot)) or "") end
end

-- ---------------------------------------------------------------- the three bars
local bar, active, all, setbar
-- All your trinkets on screen: every trinket is there already
function G.AllOpen() return all ~= nil and all:IsShown() and Want("gearAll") end
local function Lay(holder, btns, n, cols)
    local size, GAP = G.Size(holder.which), G.Gap(holder.which)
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
    holder.count = n
end

-- the gear bar: a button for each slot you chose
local function BuildBar()
    if bar then return bar end
    bar = Holder("WatchXGearBar", "gearBarPoint", { "BOTTOM", "BOTTOM", -260, 140 }, "Gear bar", "bar")
    bar.btns = {}
    return bar
end
-- a menu of your sets (the settings' Wear a set …)
function G.SetsMenu(anchor)
    local items = {}
    for _, set in ipairs(G.Sets()) do
        local tick = G.Wearing(set) and "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t " or ""
        items[#items + 1] = { tick .. "|T" .. tostring(set.icon) .. ":14:14:0:0:64:64:5:59:5:59|t " .. set.name, function() G.Wear(set.name) end }
    end
    if #items == 0 then items[#items + 1] = { "|cff9d9d9dNo sets yet|r", function() end } end
    items[#items + 1] = { "", head = true }
    items[#items + 1] = { "Make or change sets: the game's Equipment Manager", function() G.OpenManager() end }
    ns.ShowMenu(anchor, "Wear a set", items)
end
-- your sets on the screen: one button – the set you wear (or wore last); hover: all your sets, click one to wear it
-- (quick to pick) · click: that set again · right-click: the game's Equipment Manager
local function SetButton(i)
    local b = CreateFrame("Button", "WatchXGearSet" .. i, setbar)
    Skin(b)
    Named(b)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, btn)
        if ns.IsMoving and ns.IsMoving() then return end
        if G.ToSettings(btn) then return end
        if btn == "RightButton" then G.OpenManager() return end
        if self.set then G.Wear(self.set.name) end
    end)
    b:SetScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        G.ShowFly(self, nil, G.OtherSets())
    end)
    b:SetScript("OnLeave", function() G.HideTip() end)
    setbar.btns[i] = b
    return b
end
-- the list on hover: your sets but the one on the button
function G.OtherSets()
    local shown, t = G.ShownSet(), {}
    for _, set in ipairs(G.Sets()) do if set ~= shown then t[#t + 1] = set end end
    return t
end
-- the one it shows: the set you wear, else the one you wore last, else your first
function G.ShownSet()
    local list = G.Sets()
    for _, set in ipairs(list) do if G.Wearing(set) then return set end end
    local last = G.Char().last
    for _, set in ipairs(list) do if set.name == last then return set end end
    return list[1]
end
local function BuildSetBar()
    if setbar then return setbar end
    setbar = Holder("WatchXGearSetBar", "gearSetsPoint", { "BOTTOM", "BOTTOM", -260, 200 }, "Gear sets", "sets")
    setbar.btns = {}
    return setbar
end
local function BuildActive()
    if active then return active end
    active = Holder("WatchXGearTrinkets", "gearActivePoint", { "BOTTOM", "BOTTOM", 0, 140 }, "Trinkets you wear", "active")
    active.btns = { SlotButton(active, 13, "WatchXGearTrinket1"), SlotButton(active, 14, "WatchXGearTrinket2") }
    for _, b in ipairs(active.btns) do   -- (its key, top right – as on the game's action buttons)
        b.hotkey = b.frame:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
        b.hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -EDGE_PAD - 1, -EDGE_PAD - 2)
        b.hotkey:SetJustifyH("RIGHT")
        b:HookScript("PostClick", function(self, btn) if btn == "LeftButton" then G.PassiveNote(self.slot) end end)
    end
    return active
end
-- all your trinkets: left-click the left slot, right-click the right one; Ctrl: that slot's queue
local function GridButton(i)
    local b = CreateFrame("Button", nil, all)
    Skin(b)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, btn)
        if not self.id or (ns.IsMoving and ns.IsMoving()) then return end
        if G.ToSettings(btn) then return end
        local slot = btn == "RightButton" and 14 or 13
        if IsAltKeyDown() or (btn == "LeftButton" and IsShiftKeyDown()) then G.HideOne(self.id); G.HideTip() return end
        if IsControlKeyDown() then G.ToggleQueue(slot, self.id) return end
        G.Equip(self.id, slot)
    end)
    b:SetScript("OnEnter", function(self)
        if not self.id or (ns.IsMoving and ns.IsMoving()) then return end
        local w = self.id == Worn(13) and 13 or self.id == Worn(14) and 14 or nil
        local lines = {}
        if w then lines[#lines + 1] = { w == 13 and "L: in your left trinket slot" or "R: in your right trinket slot", ns.C.accent[1], ns.C.accent[2], ns.C.accent[3] } end
        for _, s in ipairs({ 13, 14 }) do
            local q = G.InQueue(s, self.id)
            if q then
                local on = G.AutoOn(s)
                lines[#lines + 1] = { (s == 13 and "L" or "R") .. q .. ": number " .. q .. " in the " .. (s == 13 and "left" or "right") .. " slot's queue"
                    .. (on and "" or " (its swapping off)"), on and 0.5 or 0.6, on and 0.75 or 0.6, on and 1 or 0.6 }
            end
        end
        lines[#lines + 1] = { "Left-click: left slot · right-click: right" }
        lines[#lines + 1] = { "Ctrl-click: that slot's queue · Shift-click: hide it" }
        lines[#lines + 1] = { "Shift-right-click: settings" }
        G.Tip(self, "ANCHOR_LEFT", self.id, w, lines)
    end)
    b:SetScript("OnLeave", function() G.HideTip() end)
    all.btns[i] = b
    return b
end
local function BuildAll()
    if all then return all end
    all = Holder("WatchXGearAll", "gearAllPoint", { "RIGHT", "RIGHT", -200, -40 }, "All your trinkets", "all")
    all.btns = {}
    return all
end

-- ---------------------------------------------------------------- your race's spells (Racials): a button for each
-- Stoneform, Will of the Forsaken, War Stomp …: what your spellbook calls "Racial" (not the passive ones), and your
-- race's known ones by name. Click one to use it, in a fight too (the game's guarded kind of button, as the trinkets).
-- Off unless you turn it on (gearRacial).
G.RACIALS = {
    Human = { "Perception" }, Dwarf = { "Stoneform", "Find Treasure" }, NightElf = { "Shadowmeld" }, Gnome = { "Escape Artist" },
    Orc = { "Blood Fury" }, Scourge = { "Will of the Forsaken", "Cannibalize" }, Tauren = { "War Stomp" }, Troll = { "Berserking" },
}
function G.RacialOn() return G.On() and Opt("gearRacial") == true end
-- what you know: { { name, spell ID, icon }, … } – your race's own in their order first, then any other the book
-- calls racial (kept until the spellbook changes)
function G.Racials()
    if G.racials then return G.racials end
    local function Ok(ok, ...) if ok then return ... end end
    local function C(f, ...) if type(f) == "function" then return Ok(pcall(f, ...)) end end
    local byName, racial = {}, {}
    local function add(name, sub, id, icon)
        name, sub, id = Plain(name), Plain(sub), tonumber(Plain(id))
        if type(name) ~= "string" or name == "" or byName[name] then return end
        byName[name] = { name, id, Plain(icon) }
        if type(sub) == "string" and sub:find("Racial") and not sub:find("Passive") then racial[#racial + 1] = byName[name] end
    end
    local SB = C_SpellBook
    if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        local T = Enum and Enum.SpellBookItemType
        for line = 1, tonumber(Plain(C(SB.GetNumSpellBookSkillLines))) or 0 do
            local li = C(SB.GetSpellBookSkillLineInfo, line)
            if type(li) == "table" then
                local off, num = tonumber(Plain(li.itemIndexOffset)) or 0, tonumber(Plain(li.numSpellBookItems)) or 0
                for i = off + 1, off + math.min(num, 500) do
                    local info = C(SB.GetSpellBookItemInfo, i, bank)
                    if type(info) == "table" and Plain(info.isPassive) ~= true and Plain(info.isOffSpec) ~= true then
                        local kind = Plain(info.itemType)
                        if not (T and T.Spell and kind ~= nil and kind ~= T.Spell) then   -- (learned: not one still to come)
                            add(info.name, info.subName, info.spellID or info.actionID, info.iconID)
                        end
                    end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        local book = BOOKTYPE_SPELL or "spell"
        for tab = 1, tonumber(Plain(C(GetNumSpellTabs))) or 0 do
            local _, _, off, num = C(GetSpellTabInfo, tab)
            off, num = tonumber(Plain(off)) or 0, tonumber(Plain(num)) or 0
            for i = off + 1, off + math.min(num, 500) do
                local kind, id = C(GetSpellBookItemInfo, i, book)
                if Plain(kind) ~= "FUTURESPELL" and not (IsPassiveSpell and C(IsPassiveSpell, i, book)) then
                    local name, sub, id2 = C(GetSpellBookItemName, i, book)
                    add(name, sub, id or id2, GetSpellBookItemTexture and C(GetSpellBookItemTexture, i, book))
                end
            end
        end
    end
    local _, race = C(UnitRace, "player")
    local out, seen = {}, {}
    for _, n in ipairs(G.RACIALS[Plain(race) or ""] or {}) do
        if byName[n] then out[#out + 1] = byName[n]; seen[n] = true end
    end
    for _, r in ipairs(racial) do if not seen[r[1]] then out[#out + 1] = r; seen[r[1]] = true end end
    G.racials = out
    return out
end
-- the spellbook changed (a new spell, a reload of it): the buttons again if your racials did
function G.SpellsChanged()
    if not G.RacialOn() then G.racials = nil return end
    local before = {}
    for _, r in ipairs(G.racials or {}) do before[#before + 1] = r[1] end
    G.racials = nil
    local now = {}
    for _, r in ipairs(G.Racials()) do now[#now + 1] = r[1] end
    if table.concat(before, ",") ~= table.concat(now, ",") then
        if InCombatLockdown() then G.layoutLater = true else G.Layout() end
    end
end
function G.SpellIcon(id)
    local S = C_Spell
    if id and S and S.GetSpellTexture then local ok, t = pcall(S.GetSpellTexture, id) if ok and Plain(t) then return Plain(t) end end
    if id and GetSpellTexture then local ok, t = pcall(GetSpellTexture, id) if ok and Plain(t) then return Plain(t) end end
end
-- its cooldown: start, duration (the global one is too short to show). In a fight the game hides those: then
-- nil, nil and what it does say (whether one runs, whether that's only the global one)
function G.SpellCd(id, name)
    local S = C_Spell
    if S and S.GetSpellCooldown then
        local ok, c = pcall(S.GetSpellCooldown, id or name)
        if ok and type(c) == "table" then
            local st, d = tonumber(Plain(c.startTime)), tonumber(Plain(c.duration))
            if st and d then return st, d end
            return nil, nil, c
        end
    end
    if GetSpellCooldown then
        local ok, st, d = pcall(GetSpellCooldown, name or id)
        if ok then return tonumber(Plain(st)), tonumber(Plain(d)) end
    end
end
-- In a fight the game hides a spell's cooldown (its start and length), so a racial used there showed none. Its sweep
-- from the game's own timer then (the global cooldown left out), and its time left from the moment it began (the game
-- says so right then: not only the global one) and its length (seen out of a fight, else the spell's own). One already
-- counting keeps its time. None running: none shown.
G.raceFull = {}   -- (a racial's cooldown, as last seen out of a fight)
function G.BaseCd(id)
    local f = GetSpellBaseCooldown or (C_Spell and C_Spell.GetSpellBaseCooldown)
    if not (id and f) then return nil end
    local ok, ms = pcall(f, id)
    ms = ok and tonumber(Plain(ms))
    return ms and ms > 0 and ms / 1000 or nil
end
function G.HiddenCd(b, r, c)
    if c.isActive == false then return SetCd(b) end
    b.cdS, b.cdD = nil, nil   -- (set another way here: the next plain one set in full)
    local S = C_Spell
    local ok, o = false, nil
    if r[2] and S and S.GetSpellCooldownDuration then ok, o = pcall(S.GetSpellCooldownDuration, r[2], true) end
    if ok and o and b.cd.SetCooldownFromDurationObject and pcall(b.cd.SetCooldownFromDurationObject, b.cd, o, true) then b.cd:Show() end
    local now = GetTime()
    if not (b.cdEnd and b.cdEnd > now) and c.isActive == true and c.isOnGCD == false then
        local full = G.raceFull[r[1]] or G.BaseCd(r[2])
        b.cdEnd = full and full > 1.5 and now + full or nil
    end
    G.CdRun(b)
end
function G.BuildRace()
    if G.raceBar then return G.raceBar end
    G.raceBar = Holder("WatchXGearRacials", "gearRacialPoint", { "BOTTOM", "BOTTOM", 140, 140 }, "Racials", "racial")
    G.raceBar.btns = {}
    return G.raceBar
end
function G.RaceButton(i)
    local h = G.BuildRace()
    local b = CreateFrame("Button", "WatchXRacial" .. i, h, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")   -- (both: the game's "cast on key down" setting takes one of them)
    b:SetAttribute("type", "spell")
    b:SetAttribute("shift-type2", "macro")   -- (Shift-right-click: the settings, and nothing for the game to do)
    b:SetAttribute("shift-macrotext2", "")
    b:HookScript("OnClick", function(self, btn, down) if not down then G.ToSettings(btn) end end)
    Skin(b, true)
    b:HookScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        local r = self.spell
        if not r then return end
        local mode = G.TipMode()
        if mode == "off" then return end
        if mode == "full" and r[2] then
            if not (GameTooltip_SetDefaultAnchor and pcall(GameTooltip_SetDefaultAnchor, GameTooltip, self)) then GameTooltip:SetOwner(self, "ANCHOR_TOP") end
            pcall(GameTooltip.SetSpellByID, GameTooltip, r[2])
            GameTooltip:Show()
            return
        end
        local rows = { { r[1], 1, 1, 1 } }
        local S = C_Spell
        local ok, desc = false, nil
        if r[2] and S and S.GetSpellDescription then ok, desc = pcall(S.GetSpellDescription, r[2]) end
        desc = ok and Plain(desc)
        if type(desc) == "string" and desc ~= "" then rows[#rows + 1] = { desc, 1, 0.82, 0, true } end
        local left = self.cdEnd and (self.cdEnd - GetTime()) or 0
        if left > 0 then rows[#rows + 1] = { "Cooldown " .. Clock(left), 1, 0.35, 0.35 } end
        G.ShowTip(self, "ANCHOR_TOP", rows)
    end)
    b:HookScript("OnLeave", function() G.HideTip() end)
    b:HookScript("OnMouseDown", function(self, btn) if btn == "LeftButton" then G.Press(self) end end)
    h.btns[i] = b
    return b
end
-- what a racial's press does: its spell – Stop your cast on, the game's /stopcasting then /cast, as one press (the
-- game won't cast it mid-cast either: you'd wait for the cast to end). Out of a fight only (the game's rule).
function G.SetRaceUse(b)
    if not (b and b.SetAttribute) or InCombatLockdown() then return end
    local name = b.spell and b.spell[1]
    local stop = name and G.StopCast()
    local text = stop and ("/stopcasting\n/cast " .. name) or nil
    if b:GetAttribute("macrotext") ~= text then b:SetAttribute("macrotext", text) end
    if b:GetAttribute("spell") ~= name then b:SetAttribute("spell", name) end
    local want = stop and "macro" or "spell"
    if b:GetAttribute("type") ~= want then b:SetAttribute("type", want) end
end
function G.PaintRace()
    local h = G.raceBar
    if not (h and h:IsShown()) then return end
    for _, b in ipairs(h.btns) do
        if b:IsShown() then
            local r = b.spell
            b.icon:SetTexture(r and (r[3] or G.SpellIcon(r[2])) or "Interface\\Icons\\INV_Misc_QuestionMark")
            b.icon:SetDesaturated(false)
            b.tag:SetText(""); b.badge:SetText(""); b.wait:Hide()
            if r then
                local st, d, hidden = G.SpellCd(r[2], r[1])
                if hidden then G.HiddenCd(b, r, hidden)
                else
                    if st and d and d > 1.5 then G.raceFull[r[1]] = d end
                    SetCd(b, st, d)
                end
            else SetCd(b) end
        end
    end
end

-- out of a fight: which buttons, where, how big (a guarded button can't be moved or shown in a fight)
function G.Layout()
    if not db() then return end
    if InCombatLockdown() then G.layoutLater = true return end
    G.layoutLater = nil
    ns.gridMemo = nil   -- (your action bars read afresh: once for this whole layout, not for each bar in it)
    G.KeyButtons()   -- (the keys' own buttons – and their edge, if "cast on key down" was changed)
    G.Migrate()
    K = K or ns.Kit
    local moving = G.moving
    -- the gear bar
    if Want("gearBar") then
        BuildBar()
        local n = 0
        local slots = G.BarSlots()
        local list = {}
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
        Lay(bar, list, math.max(n, 1), G.Cols("bar", n))
        bar:SetShown(n > 0)
    elseif bar then bar:Hide() end
    -- your sets
    if Want("gearSets") then
        BuildSetBar()
        local n = (#G.Sets() > 0 or moving) and 1 or 0
        if not setbar.btns[1] then SetButton(1) end
        setbar.btns[1]:SetShown(n > 0)
        Lay(setbar, setbar.btns, 1, 1)
        setbar:SetShown(n > 0)
    elseif setbar then setbar:Hide() end
    -- the two trinkets you wear
    if Want("gearActive") then
        BuildActive()
        Lay(active, active.btns, 2, G.Cols("active", 2))
        active:Show()
    else
        if active then active:Hide() end
    end
    -- all your trinkets
    if Want("gearAll") then
        BuildAll()
        local list = G.ShownTrinkets()
        local n = #list > 0 and #list or (moving and 3 or 0)   -- (Unlock with none: a few spots to see it by)
        for i = 1, n do if not all.btns[i] then GridButton(i) end end
        for i, b in ipairs(all.btns) do b:SetShown(i <= n) end
        Lay(all, all.btns, math.max(n, 1), G.Cols("all", n))
        all:SetShown(n > 0)
    elseif all then all:Hide() end
    -- your race's spells (Unlock with none known: two spots to see it by)
    if G.RacialOn() then
        local h = G.BuildRace()
        local list = G.Racials()
        local n = #list > 0 and #list or (moving and 2 or 0)
        for i = 1, n do if not h.btns[i] then G.RaceButton(i) end end
        for i, b in ipairs(h.btns) do
            b.spell = list[i]
            G.SetRaceUse(b)
            b:SetShown(i <= n)
        end
        Lay(h, h.btns, math.max(n, 1), G.Cols("racial", n))
        h:SetShown(n > 0)
    elseif G.raceBar then G.raceBar:Hide() end
    G.Glue()
    G.Paint()
end
-- what's on each button now (in a fight too: pictures, cooldowns, what waits)
function G.Paint()
    if not db() then return end
    K = K or ns.Kit
    for _, kb in pairs(G.keyBtns or {}) do G.SetUse(kb) end   -- (the keys: another trinket on, its Use: or none)
    if bar and bar:IsShown() then
        for _, b in pairs(bar.btns) do if b:IsShown() then PaintSlot(b) end end
    end
    if setbar and setbar:IsShown() then
        local b, set = setbar.btns[1], G.ShownSet()
        PaintSet(b, set)
        if not set then b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark") end   -- (Unlock with none: its spot)
        if fly and fly:IsShown() and fly.owner == b then G.ShowFly(b, nil, G.OtherSets()) end   -- (its list: the others)
    end
    if active and active:IsShown() then for _, b in ipairs(active.btns) do PaintSlot(b) end end
    if all and all:IsShown() then
        local list = G.ShownTrinkets()
        local w13, w14 = Worn(13), Worn(14)
        local p13, p14 = G.pending[13], G.pending[14]
        -- (once for the whole bar, not for each trinket: this runs with every spell you cast)
        local qu13, qu14 = G.Queue(13), G.Queue(14)
        local c13 = G.AutoOn(13) and "|cff80c0ff" or "|cff8a8a8a"
        local c14 = G.AutoOn(14) and "|cffff9f60" or "|cff8a8a8a"
        local function At(q, id) for n, x in ipairs(q) do if x == id then return n end end end
        for i, b in ipairs(all.btns) do
            local id = list[i]
            b.id = id
            if id then
                b.icon:SetTexture(G.Icon(id))
                b.icon:SetDesaturated(false)
                b.tag:SetText(id == w13 and (LitHex() .. "L|r") or id == w14 and (LitHex() .. "R|r") or "")
                local q13, q14 = At(qu13, id), At(qu14, id)
                -- (its place in a slot's queue: L1 – first in the left one's; grey while that slot's swapping is off)
                b.badge:SetText((q13 and (c13 .. "L" .. q13 .. "|r") or "") .. (q14 and ((q13 and " " or "") .. c14 .. "R" .. q14 .. "|r") or ""))
                b.wait:SetShown(id == p13 or id == p14)
                local left, s, d
                if id == w13 then left, s, d = G.Left(id, 13) elseif id == w14 then left, s, d = G.Left(id, 14) else left, s, d = G.Left(id) end
                SetCd(b, s, d)
                if b.frame.SetBackdropBorderColor then
                    if id == w13 or id == w14 then b.frame:SetBackdropBorderColor(LitEdge())
                    else b.frame:SetBackdropBorderColor(K.EDGE[1], K.EDGE[2], K.EDGE[3], 1) end
                end
            elseif b:IsShown() then   -- (Unlock: a spot for one)
                b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
                b.tag:SetText(""); b.badge:SetText(""); b.wait:Hide(); SetCd(b)
            end
        end
    end
    G.PaintRace()
end

-- Unlock bars: each one shown (a few made-up spots for the trinkets), a box over it to drag, the wheel sizes it
function G.Move(on)
    if not G.On() then return end
    K = K or ns.Kit
    if on and InCombatLockdown() then return end
    G.moving = on
    G.Layout()
    local frames = { bar, active, all, setbar, G.raceBar }
    for i = 1, 5 do   -- (not ipairs: one never built – its bar off – would end the list there, and the rest not move)
        local f = frames[i]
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
    if on and tools and tools:IsShown() and tools.f then G.ShowTools(tools.f)   -- (its numbers now)
    elseif tools then tools:Hide() end
end
ns.GearMove = G.Move
function G.Frames() return bar, active, all, setbar, G.raceBar end   -- (tests)
-- each gear bar by its kind (hung together: G.SnapGlue)
function G.Holders() return { bar = bar, active = active, all = all, sets = setbar, racial = G.raceBar } end

-- a press – its key or a click: the button pushed in a moment and lit, as the game's own action buttons do
function G.Press(b)
    if not (b and b.icon and b.frame) then return end
    if not b.pushAg then
        local function region(tex, blend)
            local t = b.frame:CreateTexture(nil, "ARTWORK")
            t:SetPoint("TOPLEFT", b.icon, "TOPLEFT"); t:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT")
            t:SetTexture(tex)
            if blend then t:SetBlendMode(blend) end
            t:SetAlpha(0)
            return t
        end
        b.pushT = region("Interface\\Buttons\\UI-Quickslot-Depress")
        b.litT = region("Interface\\Buttons\\CheckButtonHilight", "ADD")
        local ag = b.frame:CreateAnimationGroup()
        for _, x in ipairs({ { b.pushT, 1, 0.12, 0.1 }, { b.litT, 0.9, 0.05, 0.35 } }) do
            local hold = ag:CreateAnimation("Alpha")
            hold:SetTarget(x[1]); hold:SetFromAlpha(x[2]); hold:SetToAlpha(x[2]); hold:SetDuration(x[3]); hold:SetOrder(1)
            local out = ag:CreateAnimation("Alpha")
            out:SetTarget(x[1]); out:SetFromAlpha(x[2]); out:SetToAlpha(0); out:SetDuration(x[4]); out:SetOrder(2)
        end
        b.pushAg = ag
    end
    b.pushAg:Stop()
    b.pushAg:Play()
end
-- a trinket's key pressed: its buttons on screen – Trinkets you wear, the gear bar, it among All your trinkets
function G.PressSlot(slot)
    local id = Worn(slot)
    local holders = { active, bar }
    for i = 1, 2 do
        local h = holders[i]
        if h and h:IsShown() then for _, b in pairs(h.btns) do if b.slot == slot and b:IsShown() then G.Press(b) end end end
    end
    if all and all:IsShown() and id then for _, b in ipairs(all.btns) do if b.id == id and b:IsShown() then G.Press(b) end end end
end

function G.Set(v)
    db().gearOn = v and true or false
    if v then K = K or ns.Kit; G.Scan(); G.HookChar() end
    G.Layout()
    G.Tick()
    if ns.RefreshGearPage then ns.RefreshGearPage() end
end
function G.SetOpt(k, v)
    db()[k] = v
    G.Layout()
    if ns.IsMoving and ns.IsMoving() then G.Move(true) end
end

-- /wx gear keys: the trinket keys as the game has them – each key, what it does, the last press that reached its button
function G.KeysReport()
    local P = ns.Print
    local ok, down = pcall(GetCVarBool or function() end, "ActionButtonUseKeyDown")
    P("Here are your trinket keys. The game's \"cast on key down\" is " .. ((ok and down) and "on" or "off") .. ".")
    for _, slot in ipairs({ 13, 14 }) do
        local keys = {}
        for _, k in ipairs(G.KeysOf(G.KEYCMD[slot])) do keys[#keys + 1] = k .. " (" .. tostring(select(2, G.KeyAction(k))) .. ")" end
        local btn = _G["WatchXTrinketKey" .. slot]
        local last = G.lastPress and G.lastPress[slot]
        local id = Worn(slot)
        P(("  %s trinket, %s. Keys on it: %s."):format(slot == 13 and "Left" or "Right",
            id and G.Name(id) or "none worn", #keys > 0 and table.concat(keys, ", ") or "none"))
        P(("    Its button %s, and %s."):format(
            btn and ("works on key " .. (btn.down and "down" or "up")) or "|cffff6060isn't made|r",
            last and (("its last press came %.0f s ago (%s, %s)"):format(GetTime() - last[1], tostring(last[2]), last[3] == nil and "-" or (last[3] and "down" or "up")))
            or "it has had no press yet"))
    end
end

-- /wx gear keylog: for 25 s, every key and mouse button the game gets – down and up – Shift / Ctrl / Alt / Cmd held
-- and let go, when a trinket's button is pressed, the spells you cast, the game taking control from you (a fear, a
-- stun …), you starting and stopping to move, and any moment the game itself stood still (no frame drawn) – then
-- WatchX's own longest call in that time. To see what really happens when a trinket is pressed.
G.LOG_S = 25
-- each line in the chat, and kept with WatchX's settings (the last log only) – read after a /reload
function G.Say(text)
    ns.Print(text)
    local d = ns.db
    if G.logging ~= nil and d and type(d.keyLog) == "table" and #d.keyLog < 400 then d.keyLog[#d.keyLog + 1] = (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
end
local function Name(id)
    local f = C_Spell and C_Spell.GetSpellName or GetSpellInfo
    local ok, n = pcall(f or function() end, id)
    if not ok or n == nil or (issecretvalue and issecretvalue(n)) then return "a spell" end
    return tostring(n)
end
function G.KeyLog()
    if InCombatLockdown() then ns.Print("The key log can't start in a fight. Try again after it.") return end
    local P = G.Say
    local function T() return ("  %.2f "):format(GetTime() % 100) end
    local f = G.logF
    if not f then
        f = CreateFrame("Frame", "WatchXKeyLog", UIParent)
        f:SetScript("OnKeyDown", function(_, k) P(T() .. "Key " .. tostring(k) .. " |cffffd100down|r.") end)
        f:SetScript("OnKeyUp", function(_, k) P(T() .. "Key " .. tostring(k) .. " up.") end)
        f:SetScript("OnEvent", function(_, e, a, b, c)
            local t = T()
            if e == "GLOBAL_MOUSE_DOWN" then P(t .. "Mouse button " .. tostring(a) .. " |cff80c0ffdown|r.")
            elseif e == "GLOBAL_MOUSE_UP" then P(t .. "Mouse button " .. tostring(a) .. " up.")
            elseif e == "MODIFIER_STATE_CHANGED" then P(t .. tostring(a) .. (b == 1 and " |cffff8040held|r." or " let go."))
            elseif e == "PLAYER_STARTED_MOVING" then P(t .. "|cffff6060You start moving.|r")
            elseif e == "PLAYER_STOPPED_MOVING" then P(t .. "You stop.")
            elseif e == "PLAYER_CONTROL_LOST" then P(t .. "|cffff4040The game took control from you.|r")
            elseif e == "PLAYER_CONTROL_GAINED" then P(t .. "|cff40ff40You have control again.|r")
            elseif e == "LOSS_OF_CONTROL_ADDED" or e == "LOSS_OF_CONTROL_UPDATE" then
                local what = "?"
                local get = C_LossOfControl and C_LossOfControl.GetActiveLossOfControlData
                local ok, d = pcall(get or function() end, 1)
                if ok and type(d) == "table" then
                    local txt, sid = d.displayText, d.spellID
                    if txt ~= nil and not (issecretvalue and issecretvalue(txt)) then what = tostring(txt) end
                    if sid ~= nil and not (issecretvalue and issecretvalue(sid)) then what = what .. " (" .. Name(sid) .. ")" end
                end
                if e == "LOSS_OF_CONTROL_ADDED" then P(t .. "|cffff4040You lost control|r, the game says " .. what .. ".") end
            elseif e == "UNIT_SPELLCAST_SUCCEEDED" or e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_CHANNEL_START" then
                local sid = c
                local n = (sid ~= nil and not (issecretvalue and issecretvalue(sid))) and Name(sid) or "a spell"
                P(t .. (e == "UNIT_SPELLCAST_SUCCEEDED" and "You cast " or "You begin ") .. "|cffffd100" .. n .. "|r.")
            end
        end)
        -- a frame that took long: the game stood still (only while the log runs)
        f:SetScript("OnUpdate", function(_, el)
            if el > 0.25 then P(("  %.2f |cffff4040The game stood still for %.1f s.|r"):format(GetTime() % 100, el)) end
        end)
        G.logF = f
    end
    f:EnableKeyboard(true)
    if f.SetPropagateKeyboardInput then pcall(f.SetPropagateKeyboardInput, f, true) end   -- (every key still does its job)
    for _, e in ipairs({ "GLOBAL_MOUSE_DOWN", "GLOBAL_MOUSE_UP", "MODIFIER_STATE_CHANGED", "PLAYER_STARTED_MOVING",
        "PLAYER_STOPPED_MOVING", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "LOSS_OF_CONTROL_ADDED" }) do
        pcall(f.RegisterEvent, f, e)
    end
    for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }) do
        if not pcall(f.RegisterUnitEvent, f, e, "player") then pcall(f.RegisterEvent, f, e) end
    end
    f:Show()
    G.logging = true
    if ns.db then ns.db.keyLog = { date("%Y-%m-%d %H:%M:%S") .. " key log" } end
    -- WatchX's own longest call: counted afresh for these seconds (the all-time one kept)
    local C = ns.cpu or {}
    local keepMax, keepLabel = C.max or 0, C.maxLabel
    C.max, C.maxLabel = 0, nil
    local b4, b5 = select(2, G.KeyAction("BUTTON4")), select(2, G.KeyAction("BUTTON5"))
    P(("The key log runs for %d s. Press your trinket once (its key or a click), then wait."):format(G.LOG_S))
    P(("Mouse 4 does %s and Mouse 5 does %s."):format(tostring(b4 or "nothing"), tostring(b5 or "nothing")))
    local token = {}
    G.logToken = token
    C_Timer.After(G.LOG_S, function()
        if G.logToken ~= token then return end
        f:EnableKeyboard(false)
        f:UnregisterAllEvents()
        f:Hide()
        local ms, label = C.max or 0, C.maxLabel
        P(("The key log is over. WatchX's longest call in it took |cffffd100%.1f ms|r (%s).%s"):format(ms, tostring(label or "none"),
            ms > 1000 and " |cffff4040That's WatchX holding the game, so send this to " .. tostring(ns.AUTHOR) .. ".|r" or " So it's not WatchX holding the game."))
        G.logging = nil
        if keepMax > ms then C.max, C.maxLabel = keepMax, keepLabel end
    end)
end

-- /wx gear [name | sets | keys | keylog]
function G.Slash(rest)
    rest = ns.Trim and ns.Trim(tostring(rest or "")) or tostring(rest or "")
    if rest == "" then ns.OpenWindow("gear") return end
    if rest:lower() == "keys" then G.KeysReport() return end
    if rest:lower() == "keylog" then G.KeyLog() return end
    if rest:lower() == "sets" or rest:lower():match("^save") then G.OpenManager() return end
    G.Wear(rest)
end

-- ---------------------------------------------------------------- events
-- your bags changed (or an item's name and icon came): read again, its bars painted – laid out anew when the
-- number of trinkets shown changed
function G.BagsChanged(infoOnly)
    if G.busy then return end
    if not infoOnly then G.Scan() end   -- (an item's name or icon come: the bags as they were)
    if all and Want("gearAll") and #G.ShownTrinkets() ~= (all.n or -1) then all.n = #G.ShownTrinkets(); ns.Safe("gear", G.Layout)
    else ns.Safe("gear", G.Paint) end
end
-- The bags' cooldowns change with every spell you cast (their items share its global cooldown), several times at
-- once: the buttons painted once, a frame later, however many came.
function G.PaintSoon()
    if G.paintSoon then return end
    G.paintSoon = true
    C_Timer.After(0, function()
        G.paintSoon = nil
        if db() and G.On() then ns.Safe("gear", G.Paint) end
    end)
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED", "BAG_UPDATE_COOLDOWN", "PLAYER_UNGHOST", "PLAYER_ALIVE", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
pcall(ev.RegisterEvent, ev, "PLAYER_MOUNT_DISPLAY_CHANGED")
pcall(ev.RegisterEvent, ev, "EQUIPMENT_SETS_CHANGED")
pcall(ev.RegisterEvent, ev, "UPDATE_BINDINGS")
pcall(ev.RegisterEvent, ev, "CVAR_UPDATE")
pcall(ev.RegisterEvent, ev, "MODIFIER_STATE_CHANGED")
pcall(ev.RegisterEvent, ev, "SPELL_UPDATE_COOLDOWN")
pcall(ev.RegisterEvent, ev, "SPELLS_CHANGED")
pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player")
ev:SetScript("OnEvent", function(_, e, a1)
    -- (switched off in a fight: the bars put away as it ends, though the rest stays quiet)
    if e == "PLAYER_REGEN_ENABLED" and G.layoutLater and db() and not G.On() then ns.Safe("gear", G.Layout) end
    if not db() or not G.On() then return end
    K = K or ns.Kit
    if e == "PLAYER_ENTERING_WORLD" then
        ns.Safe("gear", G.MoveOldKeys)   -- (at once: Mouse 4 / 5 off the buttons on screen before you press them)
        if C_Timer then C_Timer.After(3, function() ns.Safe("gear", G.MoveOldKeys); ns.Safe("gear", G.FixMoveKeys) end) end
        G.Scan(); G.mounted = Mounted()
        ns.Safe("gear", G.HookChar)
        if G.mountWait and not G.mounted and not InCombatLockdown() then ns.Safe("gear", G.AfterFight) end   -- (off it through a loading screen)
        ns.Safe("gear", G.Layout); G.Tick()
        -- (your action bars put in place a moment after: their size and spacing read again then)
        C_Timer.After(2, function() if G.On() then ns.Safe("gear", G.Layout); ns.Safe("gear", G.Unmounted) end end)
    elseif e == "BAG_UPDATE_DELAYED" then
        G.BagsChanged()
    elseif e == "GET_ITEM_INFO_RECEIVED" then   -- (in bursts – an auction house page, links in chat: yours, once after)
        local id = tonumber(Plain(a1))
        if id and not (G.bags[id] or (G.wornSet and G.wornSet[id])) then return end
        if G.infoSoon then return end
        G.infoSoon = true
        C_Timer.After(0.25, function() G.infoSoon = nil; if db() and G.On() then G.BagsChanged(true) end end)
    elseif e == "EQUIPMENT_SETS_CHANGED" then
        G.setCache = nil
        ns.Safe("gear", G.Layout)
        if ns.RefreshGearPage then ns.RefreshGearPage() end
    elseif e == "PLAYER_EQUIPMENT_CHANGED" then
        if not G.busy then G.Scan() end
        if Opt("gearMount") == true and not G.mounted then ns.Safe("gear", G.NoteOff, tonumber(a1)) end
        ns.Safe("gear", G.Paint)
    elseif e == "PLAYER_REGEN_DISABLED" then
        G.Scan()   -- (the last look before the bags are hidden)
    elseif e == "PLAYER_REGEN_ENABLED" then
        if G.layoutLater then ns.Safe("gear", G.Layout) end
        ns.Safe("gear", G.AfterFight)
        ns.Safe("gear", G.Mount)
        -- (off the mount and a riding piece still on – the swap back not taken as the fight began: again now)
        if Opt("gearMount") == true and not G.mounted and not Mounted() and G.RideLeft() then
            ns.Safe("gear", G.PutBack); G.BackSoon()
        end
    elseif e == "BAG_UPDATE_COOLDOWN" then
        G.PaintSoon()
    elseif e == "SPELL_UPDATE_COOLDOWN" then   -- (every cast: only your racials, with them on screen – the rest are items)
        if G.raceBar and G.raceBar:IsShown() and not G.paintSoon and not G.raceSoon then
            G.raceSoon = true
            C_Timer.After(0, function() G.raceSoon = nil; if db() and G.On() then ns.Safe("gear", G.PaintRace) end end)
        end
    elseif e == "SPELLS_CHANGED" then
        ns.Safe("gear", G.SpellsChanged)
    elseif e == "MODIFIER_STATE_CHANGED" then   -- (Shift with the mouse on a button: its list, with Lists only with Shift)
        if (G.hover or G.charHover) and (a1 == "LSHIFT" or a1 == "RSHIFT") then ns.Safe("gear", G.ShiftDown) end
    elseif e == "CVAR_UPDATE" then   -- ("cast on key down" changed: the keys' buttons on that edge)
        if not InCombatLockdown() then ns.Safe("gear", G.KeyButtons) end
    elseif e == "UPDATE_BINDINGS" then   -- (a trinket key set or changed: on its button – and the buttons there for it)
        if InCombatLockdown() then G.layoutLater = true else ns.Safe("gear", G.Layout) end
        if ns.RefreshGearPage then ns.RefreshGearPage() end
    elseif e == "PLAYER_UNGHOST" or e == "PLAYER_ALIVE" then
        ns.Safe("gear", G.Run)
    elseif e == "PLAYER_MOUNT_DISPLAY_CHANGED" or e == "UNIT_AURA" then
        if G.mountWait and not Mounted() then ns.Safe("gear", G.AfterFight) end   -- (off the mount: what waited for it)
        if Opt("gearMount") ~= true then return end
        if Mounted() ~= (G.mounted or false) then ns.Safe("gear", G.Mount) end
        if G.mounted then G.MountSoon() end   -- (still mounted, the game says: again in a moment)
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
    sub:SetText("Swap gear and trinkets without opening your bags")
    local function heading(t)
        local h = ns.SectionHead(page, L, y - 8, t)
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
    page.on = switch("Gear & trinkets", "Gear bars, a trinket queue and riding gear. Shift-right-click a button for this page",
        function() return G.On() end, G.Set)
    heading("SHOW")
    page.bar = switch("Gear bar", "A button for each slot ticked below. Click to use, hover to swap",
        function() return Opt("gearBar") ~= false end, function(v) G.SetOpt("gearBar", v) end)
    page.active = switch("Trinkets you wear", "Your two trinkets, click to use. With All your trinkets off, hover to swap",
        function() return Opt("gearActive") ~= false end, function(v) G.SetOpt("gearActive", v) end)
    page.racial = switch("Racials", "A button for each of your race's spells, like Stoneform or War Stomp",
        function() return Opt("gearRacial") == true end, function(v) G.SetOpt("gearRacial", v) end)
    page.all = switch("All your trinkets", "Every trinket you have. Left-click for the left slot, right-click for the right",
        function() return Opt("gearAll") ~= false end, function(v) G.SetOpt("gearAll", v) end)
    page.sets = switch("Gear sets", "One button for your sets. Hover it and click a set to wear it",
        function() return Opt("gearSets") ~= false end, function(v) G.SetOpt("gearSets", v) end)
    page.char = switch("In the character window", "Point at a slot there to see what you carry for it, and click one to wear it",
        function() return Opt("gearChar") ~= false end, function(v) db().gearChar = v end)
    page.bagSets = switch("Gear sets in your bags", "Marks set items in your bags and asks before you sell one, even with the bars off",
        function() return db().bagSets ~= false end, function(v) if ns.BagSets then ns.BagSets.Set(v) else db().bagSets = v end end)
    page.bagQuest = switch("Ask before selling quest items", "A vendor asks before you sell something a quest needs",
        function() return db().bagQuest ~= false end, function(v) if ns.BagSets then ns.BagSets.SetQuest(v) else db().bagQuest = v end end)
    page.vendorList = switch("What to vendor", "A button at a vendor with what's better sold there, to tick and sell",
        function() return db().vendorList ~= false end, function(v) if ns.BagSets then ns.BagSets.Vendor.Set(v) else db().vendorList = v end end)
    heading("GEAR BAR SLOTS  |cffa0a0a0(trinkets have their own bar)|r")
    do
        local col = 0
        page.slotTicks = {}
        for _, slot in ipairs(G.ORDER) do
            local cb = ns.CheckBox(page)
            cb:SetSize(24, 24)
            cb:SetPoint("TOPLEFT", page, "TOPLEFT", L + col * 150, y + 2)
            local t = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            t:SetPoint("LEFT", cb, "RIGHT", 4, 0)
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
    heading("LOOK")
    do
        local t = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        t:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
        local A = ns.C.accent
        t:SetText("For size, spacing and buttons in a row, click " .. ("|cff%02x%02x%02x"):format(math.floor(A[1] * 255),
            math.floor(A[2] * 255), math.floor(A[3] * 255)) .. "Unlock bars|r and point at a bar")
        y = y - 26
    end
    -- a row with a control of its own on the right (a drop-down: 180 wide): the right edge and the y for its top
    local function ctrl(lab, hint, w)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, lab, hint, w or 180)
        y = y - rowH
        return right, cy
    end
    local function stepper(lab, hint, get, set, step, lo, hi, fmt)
        local right, cy = ctrl(lab, hint, 108)
        local st = ns.Stepper(page, function(d)
            set(math.max(lo, math.min(hi, get() + d * step)))
            for _, fn in ipairs(refresh) do fn() end
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() st.val:SetText(fmt and fmt(get()) or tostring(get())) end
        return st.minus, st.plus
    end
    do
        -- the tooltips: short (no item tooltip for other addons to fill), the game's own, or none
        local right, cy = ctrl("Tooltips", "What you see when you point at a button")
        local prev = K.Button(page, "", 180, 26)
        prev:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        ns.PickButton(prev, "Tooltips", { { "short", "Short", "name, stats, what it does, cooldown" }, { "full", "The game's" }, { "off", "None" } },
            G.TipMode, function(v) db().gearTips = v ~= "short" and v or nil end, function() for _, fn in ipairs(refresh) do fn() end end)
        page.tipsBtn = prev
        refresh[#refresh + 1] = function() prev.Paint() end
        page.bigCd = switch("Big cooldown numbers", "Large time left on each button, gold in the last 10 seconds",
            function() return G.BigCd() end, function(v) db().gearBigCd = v or nil; ns.Safe("gear", G.Paint) end)
        -- the menu over Trinkets you wear (All your trinkets off): where, how many in a row, its size – a look as you pick
        local function again() for _, fn in ipairs(refresh) do fn() end; G.MenuPreview() end
        local right4, cy4 = ctrl("Trinket menu", "Hover a worn trinket with All your trinkets off")
        local wb = K.Button(page, "", 180, 26)
        wb:SetPoint("TOPRIGHT", page, "TOPLEFT", right4, cy4)
        ns.PickButton(wb, "Where the trinket menu opens", {
            { "auto", "Over or under", "by where the bar is on screen" },
            { "up", "Over the bar" }, { "down", "Under the bar" },
            { "left", "Left of the bar" }, { "right", "Right of the bar" } },
            G.MenuWhere, function(v) db().gearMenuWhere = v ~= "auto" and v or nil end, again)
        page.menuWhere = wb
        refresh[#refresh + 1] = function() wb.Paint() end
        local rightC, cyC = ctrl("Trinkets in a row")
        local cb = K.Button(page, "", 180, 26)
        cb:SetPoint("TOPRIGHT", page, "TOPLEFT", rightC, cyC)
        local colOpts = {}
        for _, n in ipairs({ 1, 2, 3, 4, 5, 6, 8, 10 }) do
            colOpts[#colOpts + 1] = { n, n .. " in a row", n == 1 and "one over the other" or (n == G.MENU_COLS and "default" or nil) }
        end
        ns.PickButton(cb, "Trinkets in a row", colOpts, G.MenuCols,
            function(v) db().gearMenuCols = v ~= G.MENU_COLS and v or nil end, again)
        page.menuCols = cb
        refresh[#refresh + 1] = function() cb.Paint() end
        local right5, cy5 = ctrl("Trinket menu size")
        local sb = K.Button(page, "", 180, 26)
        sb:SetPoint("TOPRIGHT", page, "TOPLEFT", right5, cy5)
        local sizeOpts = {}
        for _, v in ipairs({ 0.6, 0.7, 0.8, 0.9, 1, 1.15, 1.3, 1.5 }) do
            sizeOpts[#sizeOpts + 1] = { v, v == 1 and "As the bar" or (math.floor(v * 100 + 0.5) .. "%") }
        end
        ns.PickButton(sb, "Trinket menu size", sizeOpts, G.MenuScale,
            function(v) db().gearMenuScale = v ~= 1 and v or nil end, again)
        page.menuSize = sb
        refresh[#refresh + 1] = function() sb.Paint() end
        heading("SWAPS AND KEYS")
        -- which trinkets are in the lists (All your trinkets, the swap lists): a list, ticked – a click hides or shows one
        local right2, cy2 = ctrl("In the lists", "Untick ones you never swap, or Shift-click one on a bar")
        local tb = K.Button(page, "", 180, 26, function(self) G.TrinketsMenu(self) end)
        tb:SetPoint("TOPRIGHT", page, "TOPLEFT", right2, cy2)
        page.trinketsBtn = tb
        refresh[#refresh + 1] = function()
            local hid = 0
            for _ in pairs(G.Char().hide or {}) do hid = hid + 1 end
            ns.DropText(tb, hid > 0 and (hid .. " hidden") or "All shown")
        end
        page.menuShift = switch("Lists only with Shift", "Gear bar and trinket lists open only while you hold Shift over a button",
            function() return Opt("gearMenuShift") == true end, function(v) db().gearMenuShift = v or nil end)
        -- a key for each trinket you wear: click, then press the key (Esc: never mind) · right-click: no key
        local right3, cy3 = ctrl("Trinket keys", "Click, then press a key with the mouse still on it. Right-click clears it", 288)
        local MODS = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1, LMETA = 1, RMETA = 1 }
        local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
        page.keyBtns = {}
        for i, slot in ipairs({ 13, 14 }) do
            local kb = K.Button(page, "", 140, 26)
            kb:SetPoint("TOPRIGHT", page, "TOPLEFT", right3 - (2 - i) * 148, cy3)
            kb:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            local side = slot == 13 and "Left" or "Right"
            local function paint()
                local k = G.Key(slot)
                if kb.sure then K.SetText(kb, side .. ": |cffff8040" .. kb.sure .. " again?|r")
                elseif kb.waiting then K.SetText(kb, side .. ": " .. ("|cff%02x%02x%02x"):format(math.floor(ns.C.accent[1] * 255),
                    math.floor(ns.C.accent[2] * 255), math.floor(ns.C.accent[3] * 255)) .. "press a key…|r")
                else K.SetText(kb, side .. ": " .. (k and ("|cffffffff" .. k .. "|r") or "|cff9d9d9dnone|r")) end
            end
            local function stop()
                kb.waiting, kb.sure = nil, nil
                kb:EnableKeyboard(false)
                if kb.SetPropagateKeyboardInput then pcall(kb.SetPropagateKeyboardInput, kb, true) end
                paint()
            end
            -- a key that already does something (W: Move Forward): only when pressed twice – never by mistake
            local function set(key)
                local act, nm = G.KeyAction(key)
                if act and act ~= G.KEYCMD[13] and act ~= G.KEYCMD[14] and kb.sure ~= key then
                    kb.sure = key
                    paint()
                    GameTooltip:SetOwner(kb, "ANCHOR_TOP")
                    GameTooltip:SetText(key .. " is " .. nm, 1, 0.5, 0.25)
                    GameTooltip:AddLine("Press it again to use it for your " .. side:lower() .. " trinket instead, or press another key.", 1, 1, 1, true)
                    GameTooltip:Show()
                    return
                end
                GameTooltip:Hide()
                stop()
                G.SetKey(slot, key)
                for _, fn in ipairs(refresh) do fn() end
            end
            kb:SetScript("OnClick", function(self, btn)
                if btn == "RightButton" then set(nil) return end
                if InCombatLockdown() then ns.Print("Trinket keys can't be set in a fight. Try again after it.") return end
                if self.waiting then stop() return end
                for _, o in ipairs(page.keyBtns) do if o ~= self and o.waiting then o.stop() end end
                self.waiting = true
                self:EnableKeyboard(true)
                if self.SetPropagateKeyboardInput then pcall(self.SetPropagateKeyboardInput, self, false) end
                paint()
            end)
            kb:SetScript("OnKeyDown", function(self, key)
                if not self.waiting then return end
                if key == "ESCAPE" then stop() return end
                if MODS[key] then return end   -- (a modifier alone: waits for the key with it)
                set((IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key)
            end)
            kb:HookScript("OnMouseDown", function(self, btn)
                if self.waiting and MOUSE[btn] then
                    set((IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. MOUSE[btn])
                end
            end)
            kb:SetScript("OnHide", function(self) if self.waiting then stop() end end)
            -- waiting only while the mouse is on it: the keys you move with stay yours
            -- (no tip on it: it lay over the rows round it every time the mouse passed – the line beside says how)
            kb:HookScript("OnLeave", function(self) if self.waiting then stop(); GameTooltip:Hide() end end)
            kb.stop, kb.slot = stop, slot
            page.keyBtns[i] = kb
            refresh[#refresh + 1] = paint
        end
    end
    page.stopCast = switch("Stop your cast", "A trinket, gear piece or racial pressed mid-cast stops the cast and is used at once",
        function() return G.StopCast() end, function(v)
            db().gearStopCast = v
            if InCombatLockdown() then G.layoutLater = true else ns.Safe("gear", G.Layout); ns.Safe("gear", G.KeyButtons) end
        end)
    -- a trinket you wear ready again
    heading("ALERTS")
    page.ready = switch("Trinket ready", "Its icon mid-screen when a trinket you wear is ready, even with the bars off",
        function() return G.ReadyOn() end, function(v) db().gearReady = v; G.WatchReady() end)
    -- (these two in from the left under it, their switches where the others end)
    page.readyChat = switch("…a line in chat", "Its link in your chat, only you see it",
        function() return Opt("gearReadyChat") == true end, function(v) db().gearReadyChat = v or nil; G.WatchReady() end, L + 16, 524)
    page.readySoon = switch("…30 seconds before too", "Also warns you 30 seconds before it's ready",
        function() return Opt("gearReadySoon") == true end, function(v) db().gearReadySoon = v or nil; G.WatchReady() end, L + 16, 524)
    -- the parts below change with what you have: laid out again on each refresh
    local top = y
    local pool = { rows = {}, n = 0 }
    local function Row()
        pool.n = pool.n + 1
        local r = pool.rows[pool.n]
        if not r then
            r = {}
            r.icon = page:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(22, 22)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.name = page:CreateFontString(nil, "OVERLAY")
            r.name:SetFontObject(ns.FontObj("GameFontHighlight"))
            r.name:SetJustifyH("LEFT")
            r.name:SetWordWrap(false)
            r.name:SetWidth(170)
            r.b = {}
            for i = 1, 3 do
                local b = K.Button(page, "", 70, 24)
                b.ic = ns.Icon(b, "up", 12, ns.C.muted, "OVERLAY")   -- (^ v x: an arrow or a cross in their place)
                b.ic:SetPoint("CENTER", b, "CENTER", 0, 0)
                r.b[i] = b
            end
            pool.rows[pool.n] = r
        end
        return r
    end
    -- a row: its icon and name from x, its buttons ({ text, onClick, width, icon }) ending at right
    local ARROW = { ["^"] = { "up", 0, 1, 0, 1 }, v = { "up", 0, 1, 1, 0 }, x = { "close", 0, 1, 0, 1 } }
    local function RowAt(r, x, ry, icon, name, buttons, right)
        r.icon:ClearAllPoints(); r.icon:SetPoint("TOPLEFT", page, "TOPLEFT", x, ry - 1); r.icon:SetTexture(icon); r.icon:Show()
        r.name:ClearAllPoints(); r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.name:SetText(name); r.name:Show()
        local bx = right
        for i = 3, 1, -1 do
            local b, def = r.b[i], buttons[i]
            if def then
                (K.SetText or b.SetText)(b, def[1])
                local art = ARROW[def[1]]
                local fs = b.GetFontString and b:GetFontString()
                if fs then fs:SetAlpha(art and 0 or 1) end   -- (the text kept for a test or a macro: the icon shows)
                b.ic:SetShown(art and true or false)
                if art then b.ic:SetTexture(ns.UIM .. "i_" .. art[1]); b.ic:SetTexCoord(art[2], art[3], art[4], art[5]) end
                b:SetWidth(def[3] or 70)
                b:SetScript("OnClick", def[2])
                b:ClearAllPoints()
                b:SetPoint("TOPRIGHT", page, "TOPLEFT", bx, ry)
                bx = bx - (def[3] or 70) - 4
                b:Show()
            else
                b:Hide()
            end
        end
        r.name:SetWidth(math.max(40, bx - 8 - (x + 30)))
    end
    local heads, texts = {}, {}
    local function Head(i, text, hy)
        local h = heads[i]
        if not h then h = ns.SectionHead(page); heads[i] = h end
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", page, "TOPLEFT", L, hy - 8); h:SetText(text); h:Show()
    end
    local function Text(i, text, x, ty, font)
        local t = texts[i]
        if not t then
            t = page:CreateFontString(nil, "OVERLAY")
            t:SetFontObject(ns.FontObj(font or "GameFontDisableSmall"))
            t:SetJustifyH("LEFT"); texts[i] = t
        end
        t:SetWidth(588)
        t:ClearAllPoints(); t:SetPoint("TOPLEFT", page, "TOPLEFT", x, ty); t:SetText(text); t:Show()
        return t
    end
    local manager = K.Button(page, "Open the game's Equipment Manager", 250, 26, function() G.OpenManager() end)
    page.manager = manager
    -- the queue's own switches (each character's) and Add buttons
    local auto, addQ = {}, {}
    for i, slot in ipairs({ 13, 14 }) do
        auto[slot] = ns.CheckBox(page)
        auto[slot]:SetSize(24, 24)
        auto[slot]:SetScript("OnClick", function(self) G.SetAuto(slot, self:GetChecked() and true or false) end)
        auto[slot].text = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        auto[slot].text:SetPoint("LEFT", auto[slot], "RIGHT", 4, 0)
        auto[slot].text:SetText(slot == 13 and "Left trinket follows its queue" or "Right trinket follows its queue")
        addQ[slot] = K.Button(page, "Add a trinket", 120, 24, function(self)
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
    -- riding gear: a switch on the right, what goes on just left of it (both moved with the lists above: Lower)
    local mountCb, mountName = ns.SwitchRow(page, L - 4, 0, "Riding gear when you mount", nil, nil, 300)
    mountCb:SetScript("OnClick", function(self)
        local on = self:GetChecked() and true or false
        -- (switched off with a riding piece on: what you wore before back on now – nothing puts it back once it's off)
        if not on and db().gearMount ~= false and G.RideLeft() then ns.Safe("gear", G.PutBack) end
        db().gearMount = on; G.mounted = nil; G.Mount()
    end)
    mountCb.text = mountName
    -- what goes on: the carrot ("") or one of your sets – a set gone from the game: the carrot, as G.MountItems does
    local mountWhat = K.Button(page, "", 220, 26)
    ns.PickButton(mountWhat, "Wear on a mount", function()
        local opts = { { "", "Carrot on a Stick", "right trinket" } }
        for _, n in ipairs(G.SetNames()) do opts[#opts + 1] = { n, "Set: " .. n } end
        return opts
    end, function() return G.Char().mountSet or "" end,
        function(v) G.Char().mountSet = v ~= "" and v or nil end, function() ns.RefreshGearPage() end)
    page.mount, page.mountWhat = mountCb, mountWhat
    local waitCb, waitName = ns.SwitchRow(page, L - 4, 0, "Swaps on a mount wait till you get off", nil, nil, 300)
    waitCb:SetScript("OnClick", function(self)
        db().gearMountWait = self:GetChecked() and true or nil
        if not db().gearMountWait and G.mountWait then G.AfterFight() end   -- (off: what waited goes on now)
    end)
    waitCb.text = waitName
    page.mountWait = waitCb

    local function Lower()
        if not db() then return end
        pool.n = 0
        for _, h in ipairs(heads) do h:Hide() end
        for _, t in ipairs(texts) do t:Hide() end
        local y2 = top
        -- sets: the game's own, each with Wear
        Head(1, "GEAR SETS  |cffa0a0a0(saved by the game, so they're on every PC)|r", y2)
        y2 = y2 - 28
        local list = G.Sets()
        local A = ns.C.accent
        local acc = ("|cff%02x%02x%02x"):format(math.floor(A[1] * 255), math.floor(A[2] * 255), math.floor(A[3] * 255))
        for _, set in ipairs(list) do
            local on = G.Wearing(set)
            RowAt(Row(), L, y2, set.icon, (on and "|cff40ff40" or "") .. set.name .. (on and "|r  |cffa0a0a0(wearing)|r" or ""), {
                { "Wear", function() G.Wear(set.name) end, 70 } }, L + 592)
            y2 = y2 - 30
        end
        -- what to do, and the game's Equipment Manager on the right
        manager:ClearAllPoints(); manager:SetPoint("TOPRIGHT", page, "TOPLEFT", L + 592, y2 - 2)
        local t1 = Text(1, not G.HasSets() and "This game has no gear sets."
            or ((#list == 0 and "None yet. Open Character (C) > Equipment Manager, put on the gear you want and click New Set. "
                or "Make and change them in Character (C) > Equipment Manager. ")
            .. "To wear one, hover the Gear sets button or type " .. acc .. "/wx gear <name>|r."), L, y2 - 7)
        t1:SetWidth(318)
        -- (its height: as the game measures it, or by its length – about 6.4 px a letter, its colour code left out)
        local lines = math.max(math.floor((tonumber(t1:GetStringHeight()) or 0) / 14 + 0.5), math.ceil((#(t1:GetText() or "") - 12) * 6.4 / 318))
        y2 = y2 - math.max(30, lines * 15 + 7) - 22
        -- the queue
        Head(2, "TRINKET QUEUE  |cffa0a0a0(a used trinket makes way for the next ready one)|r", y2)
        y2 = y2 - 28
        -- (two columns: the left trinket's, the right's – each 288 wide)
        for i, slot in ipairs({ 13, 14 }) do
            local x = L + (i - 1) * 304
            local cb = auto[slot]
            cb:ClearAllPoints(); cb:SetPoint("TOPLEFT", page, "TOPLEFT", x - 4, y2)
            cb:SetChecked(G.Char()["auto" .. slot] == true)
        end
        local rowsY = y2 - 32
        local most = 0
        for i, slot in ipairs({ 13, 14 }) do
            local x, ry = L + (i - 1) * 304, rowsY
            local q = G.Queue(slot)
            for j, id in ipairs(q) do
                local jj = j
                RowAt(Row(), x, ry, G.Icon(id), j .. ". " .. G.Name(id), {
                    { "^", function() G.MoveQueue(slot, jj, -1) end, 24 },
                    { "v", function() G.MoveQueue(slot, jj, 1) end, 24 },
                    { "x", function() G.ToggleQueue(slot, id) end, 24 } }, x + 288)
                ry = ry - 28
            end
            addQ[slot]:ClearAllPoints(); addQ[slot]:SetPoint("TOPLEFT", page, "TOPLEFT", x, ry - 2)
            most = math.max(most, #q)
        end
        y2 = rowsY - most * 28 - 36
        Text(2, "You can also Ctrl-click a trinket on All your trinkets, left-click for the left queue and right-click for the right. "
            .. "Swaps happen out of a fight, once the used trinket's buff is gone.", L, y2)
        y2 = y2 - 44
        -- on a mount
        Head(3, "ON A MOUNT", y2)
        y2 = y2 - 28
        -- (as ns.SwitchRow lays a row out: the switch where the others end, its name on the left)
        mountCb:ClearAllPoints(); mountCb:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4 + 560, y2 + 2 - 4)
        mountCb.text:ClearAllPoints(); mountCb.text:SetPoint("TOPLEFT", page, "TOPLEFT", L, y2 + 2 - 3)
        mountCb:SetChecked(Opt("gearMount") == true)
        mountWhat:ClearAllPoints(); mountWhat:SetPoint("RIGHT", mountCb, "LEFT", -12, 0)
        mountWhat.Paint()
        y2 = y2 - 34
        waitCb:ClearAllPoints(); waitCb:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4 + 560, y2 + 2 - 4)
        waitCb.text:ClearAllPoints(); waitCb.text:SetPoint("TOPLEFT", page, "TOPLEFT", L, y2 + 2 - 3)
        waitCb:SetChecked(Opt("gearMountWait") == true)
        y2 = y2 - 34
        local t3 = Text(3, "From a set, only its hands, feet and trinkets go on (riding gloves, spurs, a carrot). Your own gear goes back on "
            .. "when you get off, or after the fight if you're in one. No riding gear on a flying mount where you can fly. "
            .. "With swaps waiting, armour and trinkets you pick while you ride go on when you get off, and weapons still change at once.", L, y2)
        y2 = y2 - math.ceil(#(t3:GetText() or "") * 6.4 / 588) * 15 - 14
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
    page:SetScript("OnShow", function()
        if G.On() then G.Scan() end
        for _, fn in ipairs(refresh) do ns.Safe("gear", fn) end
    end)
    Lower()
    ns.AddTab("gear", page, true)
end
