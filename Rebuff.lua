-- WatchX – Rebuff icons (WatchX > Rebuff icons)
-- Your own buffs to keep up (per class: Ice Armor on a mage, Battle Shout on a warrior …): an icon for each one you're
-- missing, pulsing; click it to cast it on yourself. A line may hold alternatives – "Arcane Intellect / Arcane
-- Brilliance": any of them counts, the first is cast. Spells you don't know are left out. In a row or a column.
-- The icons are secure buttons (they cast): they're laid out out of combat only – your buffs can't be read in a
-- fight on Forever anyway, so in a fight they stay as they were. Read again only when your buffs change.

local _, ns = ...
local K = ns.Kit
local ACCENT, Backdrop, Button, ClampScale, EDGE = K.ACCENT, K.Backdrop, K.PanelButton, K.ClampScale, K.EDGE
local Flat, FlatButton, LoadPoint, MakeLabel, SavePoint = K.Flat, K.Button, K.LoadPoint, K.MakeLabel, K.SavePoint
local SetButtonText, SetScaleKeepTop, Tip = K.SetText, K.SetScaleKeepTop, K.Tip
local db = function() return ns.db end
-- the look's accent as a colour code, for a chosen one in a list (read as it's painted: the look is set by then)
local function Hi()
    return ("|cff%02x%02x%02x"):format(math.floor(ACCENT[1] * 255 + 0.5), math.floor(ACCENT[2] * 255 + 0.5), math.floor(ACCENT[3] * 255 + 0.5))
end

local ICON, GAP, PAD, TIME_H = 32, 8, 6, 13   -- (TIME_H: the time under each icon, like the game's buffs)
local f, label
local function ClassKey() local _, c = UnitClass("player"); return type(c) == "string" and c or "ANY" end
function ns.RebuffList()
    local d = db()
    if type(d.rebuff) ~= "table" then d.rebuff = {} end
    local k = ClassKey()
    if type(d.rebuff[k]) ~= "table" then d.rebuff[k] = {} end
    local list = d.rebuff[k]
    if ns.FixRebuffLines and not list.fixed then list.fixed = true; ns.FixRebuffLines(list) end
    return list
end
local function Names(line)   -- "A / B" -> { "A", "B" }
    local t = {}
    for part in tostring(line):gmatch("[^/]+") do
        part = part:match("^%s*(.-)%s*$")
        if part ~= "" then t[#t + 1] = part end
    end
    return t
end
-- A buff and its group version are one buff: a line with Arcane Intellect alone is happy with another mage's Arcane
-- Brilliance (a low mage doesn't know Brilliance, so the line has only Intellect). Only for "do you have it", never
-- for what a click casts.
local SAME = {}
for _, g in ipairs({
    { "Arcane Intellect", "Arcane Brilliance", "Dalaran Intellect", "Dalaran Brilliance" },
    { "Power Word: Fortitude", "Prayer of Fortitude" }, { "Divine Spirit", "Prayer of Spirit" },
    { "Shadow Protection", "Prayer of Shadow Protection" }, { "Mark of the Wild", "Gift of the Wild" },
    { "Blessing of Might", "Greater Blessing of Might" }, { "Blessing of Wisdom", "Greater Blessing of Wisdom" },
    { "Blessing of Kings", "Greater Blessing of Kings" }, { "Blessing of Salvation", "Greater Blessing of Salvation" },
    { "Blessing of Sanctuary", "Greater Blessing of Sanctuary" }, { "Blessing of Light", "Greater Blessing of Light" },
}) do
    for _, n in ipairs(g) do SAME[n:lower()] = g end
end
-- the group versions: one cast on a friend in your group is on you too
local GROUPV = { ["arcane brilliance"] = true, ["dalaran brilliance"] = true, ["prayer of fortitude"] = true,
    ["prayer of spirit"] = true, ["prayer of shadow protection"] = true, ["gift of the wild"] = true }
local function Alike(names)   -- the names, and the ones that count as the same buff
    local t, seen = {}, {}
    for _, n in ipairs(names) do
        for _, m in ipairs(SAME[n:lower()] or { n }) do
            if not seen[m:lower()] then seen[m:lower()] = true; t[#t + 1] = m end
        end
    end
    return t
end
function ns.BuffAlike(name) return SAME[tostring(name):lower()] end   -- (for Buff warnings' missing buffs)
-- Is a buff on your Rebuff icons (a line with it, or its group version, on this class's list; the icons on)? Its icon
-- shows it missing already: Buff warnings say nothing more about it.
function ns.RebuffShows(name)
    if db().rebuffOn == false or type(name) ~= "string" then return false end
    local want = {}
    for _, n in ipairs(SAME[name:lower()] or { name }) do want[n:lower()] = true end
    for _, line in ipairs(ns.RebuffList()) do
        for part in tostring(line):gmatch("[^/]+") do   -- (a name may have a colon: "Power Word: Fortitude")
            part = part:match("^%s*(.-)%s*$"):lower()
            if want[part] or want[part:match(":%s*(.+)$") or ""] then return true end   -- ("Main hand: Instant Poison")
        end
    end
    return false
end
-- Buff warnings' own list (WatchX > Buff warnings > Your own list): the buffs on it you can cast show here too, after
-- this class's lines (not one a line has already) – seen in game: a priest's list had Fortitude and Inner Fire, and
-- only the mage, with them here, got icons. own: the lines that came from there.
local function Lines()
    local list = ns.RebuffList()
    if not (ns.OwnBuffIcons and ns.OwnBuffCastables and ns.OwnBuffIcons()) then return list, nil end
    local t, own
    for _, n in ipairs(ns.OwnBuffCastables()) do
        if not ns.RebuffShows(n) then
            if not t then t = {}; for i, l in ipairs(list) do t[i] = l end end
            t[#t + 1] = n
            own = own or {}
            own[n] = true
        end
    end
    return t or list, own
end
local function SpellIcon(name)
    local get = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
    if not get then return nil end
    local ok, t = pcall(get, name)
    if ok and (type(t) == "number" or type(t) == "string") and not (issecretvalue and issecretvalue(t)) then return t end
end
local function Known(name)   -- in your spellbook (a name only finds spells you have)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, i = pcall(C_Spell.GetSpellInfo, name)
        if ok and type(i) == "table" then return true end
    end
    if GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, name)
        if ok and n then return true end
    end
    return false
end
-- The same, for Buff warnings: the name as the game writes it ("inner fire" typed -> "Inner Fire"), or nil
function ns.KnownSpellName(name)
    if type(name) ~= "string" or name == "" then return nil end
    local function Plain(v) if v == nil or (issecretvalue and issecretvalue(v)) then return nil end return v end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, i = pcall(C_Spell.GetSpellInfo, name)
        if ok and type(i) == "table" then
            local n = Plain(i.name)
            return type(n) == "string" and n ~= "" and n or name
        end
    end
    if GetSpellInfo then
        local ok, n = pcall(GetSpellInfo, name)
        n = ok and Plain(n)
        if type(n) == "string" and n ~= "" then return n end
    end
end

-- Weapon lines: "Main hand: Instant Poison / Deadly Poison" (or "Off hand: …"). Poisons, oils and stones are
-- weapon enchants, not buffs: missing when the weapon has none. Click: the first that you have – a spell you know
-- (a shaman's Windfury Weapon) is cast, an item in your bags (any rank: "Instant Poison" finds "Instant Poison
-- VI", the highest) is put on that weapon. The off hand only counts with a weapon there (not a shield).
local function WeaponLine(line)
    local rest = tostring(line):match("^%s*[Mm]ain[%s%-]*[Hh]and%s*:%s*(.+)$")
    if rest then return 16, rest end
    rest = tostring(line):match("^%s*[Oo]ff[%s%-]*[Hh]and%s*:%s*(.+)$")
    if rest then return 17, rest end
end
local Plain0 = ns.Plain   -- (a hidden value -> nil)
local function HasWeapon(slot)
    local id = Plain0(GetInventoryItemID and GetInventoryItemID("player", slot))
    if not id then return false end
    if slot == 16 then return true end
    local get = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
    local ok, _, _, _, _, _, classID = pcall(get or function() end, id)
    return ok and classID == 2   -- (2 = a weapon; a shield or an off-hand item has no enchant to put on)
end
local function WeaponEnchanted(slot)   -- true / false / nil (can't tell), and the seconds left
    if not GetWeaponEnchantInfo then return nil end
    local ok, mh, mhMs, mhCh, _, oh, ohMs, ohCh = pcall(GetWeaponEnchantInfo)
    if not ok then return nil end
    local v = Plain0(slot == 16 and mh or oh)
    if v == nil then return nil end
    local ms = tonumber(Plain0(slot == 16 and mhMs or ohMs))
    local ch = tonumber(Plain0(slot == 16 and mhCh or ohCh))
    return v and true or false, ms and ms / 1000 or nil, (ch and ch > 0) and ch or nil
end
-- what's on the weapon: its tooltip has a green line "Instant Poison (29 min)" – the name before the brackets
local function EnchantName(slot)
    local T = C_TooltipInfo
    if not (T and T.GetInventoryItem) then return nil end
    local ok, data = pcall(T.GetInventoryItem, "player", slot)
    if not ok or type(data) ~= "table" or (issecretvalue and issecretvalue(data)) then return nil end
    for _, line in ipairs(type(data.lines) == "table" and data.lines or {}) do
        local t = type(line) == "table" and Plain0(line.leftText)
        if type(t) == "string" then
            local name = t:match("^(.-)%s*%(%d+%s*[mins]+%.?%)") or t:match("^(.-)%s*%(%d+%s*charges?%)")
            if name and name ~= "" then return name end
        end
    end
end
-- Every poison, oil and stone in your bags – found by its text ("Coats a weapon with poison …", "… applied to a
-- weapon"), so all of WoW Forever's, whatever they're called; each rank its own. Read again when your bags change.
local weaponItem = {}   -- itemID -> true / false (its text, read once)
local weaponLevel = {}  -- itemID -> the level it needs ("Requires Level 28"): tells ranks with the same name apart
local weaponTries = {}  -- itemID -> how often its text came without its "Use:" line (not loaded yet)
local textTries = {}    -- itemID -> how often its text didn't come at all
local unread = false     -- an item's text wasn't there yet: the bags are looked at again in a moment
-- by name too, in case its text isn't loaded: "… Poison", "… Oil", "… Sharpening Stone", "… Weightstone"
local function WeaponByName(name)
    local n = type(name) == "string" and name:lower() or ""
    if n:find("elixir", 1, true) or n:find("potion", 1, true) or n:find("resist", 1, true) or n:find("gland", 1, true)
        or n:find("sac", 1, true) or n:find("recipe", 1, true) or n:find("formula", 1, true) then return false end
    n = n:gsub("%s+[ivx]+$", "")
    return n:find("poison$") or n:find("wizard oil$") or n:find("mana oil$") or n:find("weapon oil$")
        or n:find("sharpening stone$") or n:find("weightstone$") or false
end
local function HasUseSpell(id)
    local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not get then return false end
    local ok, n, sid = pcall(get, id)
    return ok and (Plain0(n) ~= nil or Plain0(sid) ~= nil)
end
local function IsWeaponItem(id, bag, slot, name)
    local c = weaponItem[id]
    if c ~= nil then return c end
    local text = ns.ItemTooltipText and ns.ItemTooltipText(id, bag, slot)
    if type(text) ~= "string" then
        if WeaponByName(name) then return true end   -- (not kept: its text is read when it's there)
        -- (looked at again in a moment, ten times: an item whose text never comes must not have the bags read every
        --  2 s for the whole session – after that it's read again when your bags change)
        local t = textTries[id] or 0
        if t < 10 then textTries[id] = t + 1; unread = true end
        return false
    end
    local l = text:lower()
    c = (l:find("coats a weapon", 1, true) or l:find("coats your weapon", 1, true)
        or (l:find("weapon", 1, true) and (l:find("sharpen", 1, true) or l:find("oil", 1, true)
            or l:find("weightstone", 1, true) or l:find("applied to", 1, true)))) and true or false
    weaponLevel[id] = tonumber(text:match("[Rr]equires [Ll]evel (%d+)")) or weaponLevel[id]
    -- its "Use:" line can come a moment after the rest: not kept yet (a few tries) – by its name meanwhile
    local byName = WeaponByName(name) and true or false
    if not c and not l:find("use:", 1, true) and (byName or HasUseSpell(id)) and (weaponTries[id] or 0) < 3 then
        weaponTries[id] = (weaponTries[id] or 0) + 1
        unread = true
        return byName
    end
    c = c or byName
    weaponItem[id] = c
    return c
end
local function ItemLevelOf(id)
    if weaponLevel[id] then return weaponLevel[id] end
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local ok, _, _, _, ilvl, req = pcall(get, id)
    req, ilvl = ok and tonumber(Plain0(req)), ok and tonumber(Plain0(ilvl))
    if req and req > 0 then weaponLevel[id] = req return req end
    return ilvl
end
local bagWeapon, bagWeaponDirty = {}, true
-- WoW Forever's poisons have no rank in their name (every Instant Poison is "Instant Poison"): each kind in
-- your bags is shown with the level it needs, and put on by its item ID – the one you picked, not any of them
local function BagWeaponItems()
    if not bagWeaponDirty then return bagWeapon end
    bagWeaponDirty = false
    wipe(bagWeapon)
    local C = C_Container
    if not (C and C.GetContainerNumSlots) then return bagWeapon end
    local byID = {}
    unread = false
    local lastBag = math.max(4, tonumber(NUM_TOTAL_EQUIPPED_BAG_SLOTS) or 4)   -- (the reagent bag too)
    for bag = 0, lastBag do
        local okN, n = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, (okN and tonumber(Plain0(n)) or 0) do
            local id, name, count = ns.SlotItem(bag, slot)
            if id then
                local e = byID[id]
                if e then e.count = (e.count or 0) + (count or 1)
                else
                    name = type(name) == "string" and name or (ns.ItemName and ns.ItemName(id, nil))
                    if type(name) == "string" and IsWeaponItem(id, bag, slot, name) then
                        ns.weaponItemByName = ns.weaponItemByName or {}
                        local known = ns.weaponItemByName[name:lower()]
                        e = { id = id, name = name, count = count or 1, level = ItemLevelOf(id) }
                        -- (the icon for what's on: the highest of that name)
                        if not known or (ItemLevelOf(known) or 0) < (e.level or 0) then ns.weaponItemByName[name:lower()] = id end
                        byID[id] = e
                        bagWeapon[#bagWeapon + 1] = e
                    end
                end
            end
        end
    end
    table.sort(bagWeapon, function(a, b)
        if a.name ~= b.name then return a.name < b.name end
        return (a.level or 0) > (b.level or 0) or ((a.level or 0) == (b.level or 0) and a.id > b.id)
    end)
    -- the level it needs after the name: ranks with the same name told apart (highest first)
    for _, e in ipairs(bagWeapon) do
        e.label = e.level and (e.name .. " |cffaaaaaa(lvl " .. e.level .. ")|r") or e.name
    end
    if unread and C_Timer then   -- some text not loaded yet: again in 2 s
        C_Timer.After(2, function() bagWeaponDirty = true; ns.Safe("rebuff icons", ns.RefreshRebuff) end)
    end
    return bagWeapon
end
function ns.RebuffBagsChanged() bagWeaponDirty = true end

-- A poison, oil or stone typed as a buff ("Instant Poison IV"): it goes on a weapon – made a weapon line, any
-- rank ("Main hand: Instant Poison"); the main hand first, then the off hand.
local WEAPON_ITEM = { "poison", "wizard oil", "mana oil", "sharpening stone", "weightstone", "weapon oil" }
local function WeaponItemName(text)
    local l = tostring(text):lower()
    for _, w in ipairs(WEAPON_ITEM) do if l:find(w, 1, true) then return true end end
    return false
end
local function NoRank(text) return (tostring(text):gsub("%s+[IVX]+%s*$", "")) end
-- every rogue poison: a weapon line holds them all, and you pick the one it uses (right-click the icon)
local POISONS = { "Instant Poison", "Deadly Poison", "Wound Poison", "Crippling Poison", "Mind-numbing Poison" }
-- returns the line and the one you typed (to pick it)
function ns.WeaponLineFor(list, text)
    if WeaponLine(text) or not WeaponItemName(text) or Known(text) then return nil end
    local mh, oh = false, false
    for _, l in ipairs(list) do
        local slot = WeaponLine(l)
        if slot == 16 then mh = true elseif slot == 17 then oh = true end
    end
    local base = NoRank(text)
    local names = { base }
    if base:lower():find("poison", 1, true) then
        for _, p in ipairs(POISONS) do if p:lower() ~= base:lower() then names[#names + 1] = p end end
    end
    return ((mh and not oh) and "Off hand: " or "Main hand: ") .. table.concat(names, " / "), tostring(text)   -- (the rank you typed is the pick)
end
function ns.RebuffPick(line, base, id)
    local d = db()
    if type(d.rebuffPick) ~= "table" then d.rebuffPick = {} end
    if type(d.rebuffPickID) ~= "table" then d.rebuffPickID = {} end
    d.rebuffPick[line] = base
    d.rebuffPickID[line] = id
end
-- What a weapon line could use: spells in it you know (a shaman's imbues), and every poison / oil / stone in your
-- bags. The one it uses: the one you picked (right-click); that one gone, the same kind in another rank; else
-- the first in the line's order; else the first you have. Returns the options and the one.
local function WeaponOptions(line)
    local _, what = WeaponLine(line)
    local opts = {}
    for _, n in ipairs(Names(what or "")) do if Known(n) then opts[#opts + 1] = { name = n, cast = n } end end
    for _, it in ipairs(BagWeaponItems()) do
        opts[#opts + 1] = { name = it.name, label = it.label, item = it.id, count = it.count, level = it.level }
    end
    local pick = type(db().rebuffPick) == "table" and db().rebuffPick[line] or nil
    local pickID = type(db().rebuffPickID) == "table" and db().rebuffPickID[line] or nil
    local use
    if pickID then   -- the very one you picked (that rank)
        for _, o in ipairs(opts) do if o.item == pickID then use = o end end
    end
    if pick and not use then   -- else that name (the highest you have: the list is highest first)
        for _, o in ipairs(opts) do if not use and o.name == pick then use = o end end
        if not use then
            local base = NoRank(pick):lower()
            for _, o in ipairs(opts) do
                if NoRank(o.name):lower() == base and (not use or (o.level or 0) > (use.level or 0)
                    or ((o.level or 0) == (use.level or 0) and (o.item or 0) > (use.item or 0))) then use = o end
            end
        end
    end
    if not use then
        for _, n in ipairs(Names(what or "")) do
            local base = NoRank(n):lower()
            for _, o in ipairs(opts) do
                if not use and o.name:lower():sub(1, #base) == base then use = o end
            end
            if use then break end
        end
    end
    return opts, use or opts[1]
end
-- for the settings: the name it uses now (or the line's first), and how many there are to pick from
function ns.RebuffPicked(line)
    local opts, use = WeaponOptions(line)
    local _, what = WeaponLine(line)
    local p = type(db().rebuffPick) == "table" and db().rebuffPick[line]
    return (use and (use.label or use.name)) or p or Names(what or line)[1], opts
end
-- Right-click a weapon icon (or the v in the settings): what to use by default – what you have, with how many
function ns.RebuffChoose(anchor, line)
    local opts, use = WeaponOptions(line)
    local items = {}
    for _, o in ipairs(opts) do
        local label = (o.label or o.name) .. (o.count and ("  |cffaaaaaax" .. o.count .. "|r") or "")
        items[#items + 1] = { (use and o == use) and (Hi() .. "> " .. label .. "|r") or ("   " .. label), function()
            ns.RebuffPick(line, o.name, o.item)
            ns.Safe("rebuff icons", ns.RefreshRebuff)
            if ns.RebuffSettingsRefresh then ns.RebuffSettingsRefresh() end
        end }
    end
    if #items == 0 then items[1] = { "|cff808080No poison, oil or stone in your bags|r", nil } end
    ns.ShowMenu(anchor, "Use on your " .. (WeaponLine(line) == 17 and "off hand" or "main hand"), items)
end
function ns.FixRebuffLines(list)
    local i = 1
    while list[i] do
        local w, base = ns.WeaponLineFor(list, list[i])
        if w then ns.RebuffPick(w, base) end
        local dup = false
        if w then for _, l in ipairs(list) do if l:lower() == w:lower() then dup = true end end end
        if w and dup then table.remove(list, i)
        else
            if w then list[i] = w end
            i = i + 1
        end
    end
end

-- Groups: each icon can be placed on its own (drag it while unlocked); dropped next to another icon it joins
-- that one's group. Group 1 is the main frame (WatchXRebuff, "rebuffPoint"); the others are kept per class:
-- rebuffSpots[class][line] = group, rebuffGroupPts[class][group] = its spot. One size and one gap for all.
local groups = {}   -- [group] = frame
local function Spots()
    local d, k = db(), ClassKey()
    if type(d.rebuffSpots) ~= "table" then d.rebuffSpots = {} end
    if type(d.rebuffSpots[k]) ~= "table" then d.rebuffSpots[k] = {} end
    if type(d.rebuffGroupPts) ~= "table" then d.rebuffGroupPts = {} end
    if type(d.rebuffGroupPts[k]) ~= "table" then d.rebuffGroupPts[k] = {} end
    return d.rebuffSpots[k], d.rebuffGroupPts[k]
end
-- the weapons (a rogue's MH / OH, a shaman's weapon imbues) have a group of their own from the start: they're
-- seldom where your buffs are. Drop one into the main row and it stays there (spots = 1).
local WEAPONS = 100
local function GroupOf(line)
    local spots, pts = Spots()
    local g = spots[tostring(line):lower()]
    if g == 1 then return 1 end
    if g == WEAPONS then return WEAPONS end
    if g and pts[g] then return g end
    if WeaponLine(line) then return WEAPONS end
    return 1
end
local function Gap() return math.max(0, math.min(30, tonumber(db().rebuffGap) or GAP)) end
function ns.RebuffGap() return Gap() end
local function SaveGroup(g)
    if g.gid == 1 then SavePoint(g, "rebuffPoint") return end
    local to, x, y = ns.ScreenPoint(g, "TOPLEFT")   -- (by the nearest part of the screen, like the other frames)
    if to then
        local _, pts = Spots()
        pts[g.gid] = { "TOPLEFT", to, x, y, 1 }
    end
end
-- a group to its spot: one kept by the bottom left corner (before, or just dropped) is kept by its nearest part now
local function PlaceGroup(g, pt)
    g:ClearAllPoints()
    g:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
    if pt[5] ~= 1 then
        local to, x, y = ns.ScreenPoint(g, pt[1])
        if to then
            pt[2], pt[3], pt[4], pt[5] = to, x, y, 1
            g:ClearAllPoints()
            g:SetPoint(pt[1], UIParent, to, x, y)
        end
    end
end
local function NewGroup(gid)
    local g = CreateFrame("Frame", gid == 1 and "WatchXRebuff" or ("WatchXRebuffGroup" .. gid), UIParent)
    if gid > 1 and ns.SnapAdd then ns.SnapAdd(g) end   -- (the first is in the snap list by name)
    g.gid = gid
    g:SetFrameStrata("MEDIUM")
    g:SetClampedToScreen(true)
    g:SetMovable(true)
    g:SetSize(ICON + PAD * 2, ICON + PAD * 2)
    g:SetScale(ClampScale(db().rebuffScale))
    g.bg = g:CreateTexture(nil, "BACKGROUND")   -- only while unlocked: something to grab
    g.bg:SetAllPoints()
    g.bg:SetColorTexture(0, 0, 0, 0.45)
    g.bg:Hide()
    g.shown = {}
    g:RegisterForDrag("LeftButton")
    ns.MoveHover(g)
    g:SetScript("OnDragStart", function(self)
        if ns.IsMoving() and not InCombatLockdown() then self.dragging = true; self:StartMoving() end
    end)
    g:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        SaveGroup(self)
    end)
    g:SetScript("OnMouseWheel", function(_, delta)   -- one size for all of them
        if not ns.IsMoving() or InCombatLockdown() then return end
        db().rebuffScale = ClampScale((tonumber(db().rebuffScale) or 1) + (delta > 0 and 0.1 or -0.1))
        ns.RefreshRebuff()
    end)
    g:Hide()
    groups[gid] = g
    return g
end
local function Build()
    f = NewGroup(1)
    f.icons = {}
    LoadPoint(f, "rebuffPoint", { "CENTER", "CENTER", 0, -170 })
end
local function Group(gid)
    if groups[gid] then return groups[gid] end
    local g = NewGroup(gid)
    local _, pts = Spots()
    local pt = pts[gid]
    g:ClearAllPoints()
    if pt then PlaceGroup(g, pt)
    elseif gid == WEAPONS and f and f:GetLeft() and f:GetBottom() then   -- the weapons: under your buffs, to start with
        g:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", f:GetLeft(), f:GetBottom() - 8)
    else g:SetPoint("CENTER", UIParent, "CENTER", 0, -120) end
    return g
end
-- another layout put in place (a character's own, an import): the frames to their spots now
function ns.RebuffRelayout()
    if f then LoadPoint(f, "rebuffPoint", { "CENTER", "CENTER", 0, -170 }) end
    local _, pts = Spots()
    for gid, g in pairs(groups) do
        if gid ~= 1 then
            local pt = pts[gid]
            g:ClearAllPoints()
            if pt then PlaceGroup(g, pt)
            elseif gid == WEAPONS and f and f:GetLeft() and f:GetBottom() then
                g:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", f:GetLeft(), f:GetBottom() - 8)
            else g:SetPoint("CENTER", UIParent, "CENTER", 0, -120) end
        end
    end
    if ns.RefreshRebuff then ns.RefreshRebuff() end
end
-- an icon let go (unlocked): next to another icon -> into its group, beside it; else a group of its own, there
local function Drop(b)
    local spots, pts = Spots()
    local list = ns.RebuffList()
    local cx, cy = b:GetCenter()
    local gap, best, bestD, after = Gap(), nil, nil, false
    for _, g in pairs(groups) do
        for _, o in ipairs(g.shown or {}) do
            if o ~= b and o.line and not o.example and cx then
                local ox, oy = o:GetCenter()
                if ox then
                    local dx, dy = cx - ox, cy - oy
                    local row = math.abs(dy) < ICON * 0.7 and math.abs(dx) < ICON + gap + 16
                    local col = math.abs(dx) < ICON * 0.7 and math.abs(dy) < ICON + gap + TIME_H + 16
                    local dist = dx * dx + dy * dy
                    if (row or col) and (not bestD or dist < bestD) then
                        best, bestD, after = o, dist, (row and dx > 0) or (not row and dy < 0)
                    end
                end
            end
        end
    end
    local key = b.line:lower()
    if best then
        local idx
        for i, l in ipairs(list) do if l == b.line then idx = i end end
        if idx then   -- (one from Buff warnings' own list isn't on this list: only its group changes)
            table.remove(list, idx)
            local t
            for i, l in ipairs(list) do if l == best.line then t = i end end
            table.insert(list, t and (after and t + 1 or t) or (#list + 1), b.line)
        end
        local g = GroupOf(best.line)
        if g == 1 then spots[key] = WeaponLine(b.line) and 1 or nil   -- (a weapon in the main row: kept there)
        elseif g == WEAPONS then spots[key] = (not WeaponLine(b.line)) and WEAPONS or nil
        else spots[key] = g end
    else
        local l, t = b:GetLeft(), b:GetTop()
        if l and t then
            local gid = 2
            while pts[gid] do gid = gid + 1 end
            pts[gid] = { "TOPLEFT", "BOTTOMLEFT", l - PAD, t + PAD }
            spots[key] = gid
            if groups[gid] then PlaceGroup(groups[gid], pts[gid]) end   -- (a frame from an old group: to its new spot)
        end
    end
    local used = { [WEAPONS] = true }   -- (the weapons' spot is kept: they come back to it)
    for _, g in pairs(spots) do used[g] = true end
    for gid in pairs(pts) do if not used[gid] then pts[gid] = nil end end
    ns.RefreshRebuff()
end
-- all of them back in the main row (the weapons too)
function ns.RebuffJoin()
    local spots, pts = Spots()
    wipe(spots); wipe(pts)
    for _, l in ipairs(ns.RebuffList()) do if WeaponLine(l) then spots[l:lower()] = 1 end end
    ns.Safe("rebuff icons", ns.RefreshRebuff)
end
local function Icon(i)
    local b = CreateFrame("Button", "WatchXRebuffIcon" .. i, f, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "spell")   -- (a weapon line: "macro", set when it's laid out)
    b:SetAttribute("unit", "player")
    b:SetSize(ICON, ICON)
    -- the look of WoW Forever's own frames (the eating tiles too): a black back and a gold edge a little outside
    b.back = b:CreateTexture(nil, "BACKGROUND")
    b.back:SetAllPoints()
    b.back:SetColorTexture(0, 0, 0, 1)
    b.frame = CreateFrame("Frame", nil, b)
    b.frame:SetPoint("TOPLEFT", -4, 4); b.frame:SetPoint("BOTTOMRIGHT", 4, -4)
    b.frame:SetFrameLevel(b:GetFrameLevel() + 1)
    if not Backdrop(b.frame, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, bgFile = nil }) then
        b.frame.SetBackdropBorderColor = function() end
    end
    b.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.flash = b:CreateTexture(nil, "OVERLAY")
    b.flash:SetAllPoints()
    b.flash:SetColorTexture(1, 0.15, 0.15, 1)
    b.flash:SetAlpha(0)
    local function Txt(size, point, rel, relPoint, x, y, font)
        local t = b.frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
        local fnt = t:GetFont()
        if fnt then t:SetFont(fnt, size, "OUTLINE") end
        t:SetShadowOffset(0, 0)
        t:SetPoint(point, rel, relPoint, x, y)
        return t
    end
    b.hand = Txt(10, "TOPLEFT", b, "TOPLEFT", 2, -2)                          -- MH / OH
    b.charges = Txt(13, "BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 2)               -- an Instant Poison's charges: 60
    b.left = Txt(11, "TOP", b, "BOTTOM", 0, -4, "GameFontNormalSmall")        -- the time under it, in the game's gold
    b.left:SetTextColor(1, 0.82, 0)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    -- the missing ones pulse: the game's own animation (no Lua each frame)
    if b.flash.CreateAnimationGroup then
        local ag = b.flash:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local an = ag:CreateAnimation("Alpha")
        an:SetFromAlpha(0.05); an:SetToAlpha(0.5); an:SetDuration(0.6)
        if an.SetSmoothing then an:SetSmoothing("IN_OUT") end
        b.pulse = ag
    end
    b:SetScript("OnEnter", function(self)
        if ns.IsMoving() or not self.line then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.slot then   -- a weapon
            GameTooltip:SetText((self.slot == 17 and "Off hand" or "Main hand") .. (self.useName and (": " .. self.useName) or ""))
            GameTooltip:AddLine(self.have and ("|cff40ff40On it: " .. (self.onName or "something") .. "|r")
                or self.noItem and "|cffff6060Nothing on it|r – and no poison, oil or stone in your bags."
                or "|cffff6060Nothing on it.|r", 1, 1, 1, true)
            if not self.noItem then GameTooltip:AddLine("|cffffd100Left-click:|r put " .. (self.useName or "it") .. " on", 0.8, 0.8, 0.8) end
            GameTooltip:AddLine("|cffffd100Right-click:|r choose which", 0.8, 0.8, 0.8)
        else
            GameTooltip:SetText(self.line)
            GameTooltip:AddLine(self.have and "|cff40ff40You have it.|r" or "|cffff6060Missing|r – click to cast it on yourself.", 1, 1, 1, true)
            GameTooltip:AddLine(#Names(self.line) > 1 and "|cffffd100Right-click:|r which a click casts (any of them counts)"
                or self.own and "|cffffd100Right-click:|r Buff warnings, where it's on your own list"
                or "|cffffd100Right-click:|r settings", 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    ns.MoveHover(b)   -- (unlocked: lit under the mouse)
    -- unlocked: drag it to place it on its own (or next to another one); Shift-drag moves its whole group
    b:SetMovable(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        if not ns.IsMoving() or InCombatLockdown() or not self.line or self.example then return end
        local g = self:GetParent()
        if IsShiftKeyDown() and g and g.StartMoving then self.groupDrag = g; g.dragging = true; g:StartMoving() return end
        self.dragging = true
        self:StartMoving()
    end)
    b:SetScript("OnDragStop", function(self)
        if self.groupDrag then
            local g = self.groupDrag
            self.groupDrag = nil
            local fn = g:GetScript("OnDragStop")
            if fn then fn(g) end
            return
        end
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if not InCombatLockdown() then Drop(self) end
    end)
    b:SetScript("PostClick", function(self, button)
        if button ~= "RightButton" and not ns.IsMoving() then ns.RebuffClicked(self) end
        if button ~= "RightButton" or ns.IsMoving() then return end
        if self.slot then GameTooltip_Hide(); ns.RebuffChoose(self, self.line)
        elseif #Names(self.line) > 1 then GameTooltip_Hide(); ns.RebuffCastMenu(self, self.line)
        elseif InCombatLockdown() then return
        elseif self.own and ns.OpenBuffSettings then ns.OpenBuffSettings()
        elseif ns.OpenRebuffSettings then ns.OpenRebuffSettings() end
    end)
    b:Hide()
    f.icons[i] = b
    return b
end

-- which lines are up: your buffs' names, read again only when they changed (UNIT_AURA) or after 10 s
local have, haveGen, haveAt = {}, nil, 0
-- Your buffs as last read: name -> { ends, inst }. Forever can leave buffs you have out of a read for a while (a
-- dungeon, the time after a fight): Ice Armor and Arcane Intellect were asked for while both were up. One seen with
-- time left stays on until its time is up, the game says it went (the aura gone, or its combat text "<Ice Armor>
-- fades" – a dispel in a fight), or you die.
local kept = {}
local fromRead = {}   -- (the names in the last read itself, not kept by the clock: for the log below)
-- How long each buff lasts (from reads where the game showed it; 0: no end, like an aura), for one you cast where
-- your buffs are hidden. And whom your last cast went to (a buff cast on a friend isn't on you).
local durs, sent = {}, {}
local GD = {}   -- (the game's own word on your buffs in a battleground: below)
-- Kept through a /reload: in a battleground the game hides your buffs, and a reload there forgot them all (seen in
-- game: Arcane Intellect and Ice Armor asked for right after one). Saved as you log out (a reload too), by the clock;
-- back only within 10 minutes. A death before it took them, so they're not saved then either.
local keptLoaded = false
local function SaveKept()
    local d = db()
    if not d then return end
    local now, out = GetTime(), {}
    for k, e in pairs(kept) do
        if e.perm then out[k] = { perm = true } elseif e.ends and e.ends > now + 1 then out[k] = { left = e.ends - now } end
    end
    -- (every buff ever read on you leaves a length here and its spell IDs in rebuffIds: past 300 names, only the
    --  ones on your list – and what counts as them – and the ones on you now are kept; the rest is learnt again
    --  the next time it's read on you)
    local keepDurs = durs
    local nd, ni = 0, 0
    for _ in pairs(durs) do nd = nd + 1 end
    if type(d.rebuffIds) == "table" then for _ in pairs(d.rebuffIds) do ni = ni + 1 end end
    if nd > 300 or ni > 300 then
        local keep = {}
        for k in pairs(kept) do keep[k] = true end
        for _, line in ipairs((Lines())) do
            for _, n in ipairs(Alike(Names(line))) do keep[n:lower()] = true end
        end
        if nd > 300 then
            keepDurs = {}
            for k, v in pairs(durs) do if keep[k] then keepDurs[k] = v end end
        end
        if ni > 300 then
            for k in pairs(d.rebuffIds) do if not keep[k] then d.rebuffIds[k] = nil end end
        end
    end
    d.rebuffKeep = { t = time(), kept = out, durs = keepDurs }
end
local function LoadKept()
    keptLoaded = true
    local d = db()
    local sv = d.rebuffKeep
    d.rebuffKeep = nil
    if type(sv) ~= "table" or type(sv.kept) ~= "table" then return end
    -- how long each buff lasts: always (a 2 hour one given where reads hide it, a day later, isn't 30 min)
    for k, v in pairs(type(sv.durs) == "table" and sv.durs or {}) do
        if type(k) == "string" and durs[k] == nil and tonumber(v) then durs[k] = tonumber(v) end
    end
    local since = time() - (tonumber(sv.t) or 0)
    if since < 0 or since > 600 then return end
    local now = GetTime()
    for k, e in pairs(sv.kept) do
        if type(k) == "string" and type(e) == "table" and kept[k] == nil then
            if e.perm then kept[k] = { perm = true }
            elseif tonumber(e.left) and e.left - since > 1 then kept[k] = { ends = now + e.left - since } end
        end
    end
end
local function ReadHave()
    if not keptLoaded and db() then LoadKept() end
    if haveGen == ns.auraGen and GetTime() - haveAt < 10 then return true end
    -- a fight (or its first seconds after): not now. "In combat" alone isn't enough to wait for – the game can
    -- keep you in it a long while after (a mob that won't let go): then the buffs count as long as all of them
    -- can be read, or the icons would stay as they were until something else changed.
    if InCombatLockdown() or (ns.combatEnd and GetTime() - ns.combatEnd < 3) then return false end
    local list = ns.ReadBuffs and ns.ReadBuffs() or {}
    -- a battleground: the game hides your buffs the whole game, and a read leaves out what it hides (seen in game:
    -- Arcane Intellect and Ice Armor up, their icons asking for them). Then what WatchX saw before you came in, what
    -- you cast since (ns.RebuffCast) and what a read does show – all gone when you die
    if ns.AurasHidden and ns.AurasHidden() then
        wipe(have); wipe(fromRead)
        local now = GetTime()
        for _, a in ipairs(list) do if type(a.name) == "string" then have[a.name:lower()] = true; fromRead[a.name:lower()] = true end end
        for k, e in pairs(kept) do
            if e.perm or (e.ends or 0) > now + 1 then have[k] = true else kept[k] = nil end
        end
        have.hidden = true
        haveGen, haveAt = ns.auraGen, GetTime()
        return true
    end
    if ns.AurasUnsure and ns.AurasUnsure() and (list.unreadable or #list == 0) then return false end
    wipe(have); wipe(fromRead)
    local now = GetTime()
    for _, a in ipairs(list) do
        if type(a.name) == "string" then
            local k = a.name:lower()
            have[k] = true
            fromRead[k] = true
            if (a.expires or 0) > now then
                local e = kept[k] or {}
                e.ends, e.inst, e.perm = a.expires, a.inst, nil
                kept[k] = e
            elseif (a.dur or 0) == 0 then   -- (no end, an aura: kept for a battleground, where reads hide it)
                kept[k] = { perm = true, inst = a.inst }
            end
            durs[k] = a.dur or durs[k]
            if a.sid and not (type(db().rebuffIds) == "table" and type(db().rebuffIds[k]) == "table" and db().rebuffIds[k][a.sid]) then GD.Learn(k, a.sid) end
        end
    end
    for k, e in pairs(kept) do
        if e.perm then
            if not have[k] then kept[k] = nil end   -- (one without an end, not in this read: gone)
        elseif e.ends <= now + 1 then kept[k] = nil else have[k] = true end   -- (not in this read, but its time isn't up)
    end
    -- one buff whose name is hidden (dungeons have some) doesn't stop the rest: what's missing is then asked
    -- for by name (HaveByName); only its "yes" counts then, and a line nobody can say yes to isn't nagged about
    have.partial = list.unreadable and true or nil
    haveGen, haveAt = ns.auraGen, GetTime()
    return true
end
-- is a buff of that name on you? true / false, or nil when the game can't say
local function HaveByName(name)
    local C = C_UnitAuras
    if C and C.GetAuraDataBySpellName then
        local ok, a = pcall(C.GetAuraDataBySpellName, "player", name, "HELPFUL")
        if ok then return a ~= nil end
    end
    if AuraUtil and AuraUtil.FindAuraByName then
        local ok, a = pcall(AuraUtil.FindAuraByName, name, "player", "HELPFUL")
        if ok then return a ~= nil end
    end
    return nil
end
ns.RebuffHaveByName = HaveByName
-- the game's word that a buff went (out of a fight the aura's instance is named; in one, its combat text) – and in a
-- fight, a buff that came on you (yours, or given): its icon goes quiet at once (the icons themselves are secure, laid out
-- again only after the fight; their alpha may change in one)
local function Gone(name)
    if type(name) ~= "string" then return end
    kept[name:lower()] = nil
    haveGen = nil
end
local function Quiet(name)
    if type(name) ~= "string" or not (f and f.icons) then return end
    local low = name:lower()
    for _, b in ipairs(f.icons) do
        if b.line and not b.have and not b.slot and b:IsShown() then
            for _, n in ipairs(Alike(Names(b.line))) do
                if n:lower() == low then
                    b.have = true
                    if b.pulse and b.pulse:IsPlaying() then b.pulse:Stop() end
                    b.flash:SetAlpha(0)
                    b.icon:SetDesaturated(true)
                    b.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
                    b:SetAlpha(db().rebuffAll == true and 0.4 or 0)
                    break
                end
            end
        end
    end
end
local Readable = ns.Plain   -- (a hidden value -> nil)
-- whom a cast went to, by the name the game gave: a friend in your group, or the friend you aimed at. An enemy you had
-- targeted isn't one (a buff then goes on you, and the game may still name them)
local function ToFriend(to)
    if type(to) ~= "string" or to == "" or to == Readable((UnitName("player"))) then return false end
    if (UnitInParty and Readable(UnitInParty(to))) or (UnitInRaid and Readable(UnitInRaid(to))) then return true end
    local first = to:match("^[^%-]+")
    for _, u in ipairs({ "target", "focus", "mouseover" }) do
        local n = Readable((UnitName(u)))
        if n ~= nil and (n == to or n == first) and UnitCanAssist and Readable(UnitCanAssist("player", u)) == true then return true end
    end
    return false
end
-- a click on an icon (a spell to cast): kept a moment, for a cast the game won't name (a battleground can hide it)
function ns.RebuffClicked(b)
    local n = b and not b.slot and b:GetAttribute("spell1")
    sent.click = (type(n) == "string" and n ~= "") and { name = n, at = GetTime() } or nil
end
-- The same for a spell from your bars or a /cast: in a battleground the game hides which spell you cast (seen in game:
-- Arcane Intellect cast from the bar, its icon still asking). friend: it went on a friend you aim at, not on you
function ns.RebuffPending(name, unit)
    if type(name) ~= "string" then return end
    name = name:gsub("%s*%(.-%)%s*$", "")   -- ("Arcane Intellect(Rank 5)")
    if name == "" then return end
    local friend = false
    local u = Readable(unit)
    if type(u) ~= "string" or u == "" then u = "target" end
    if Readable(UnitCanAssist("player", u)) == true and not (UnitIsUnit and Readable(UnitIsUnit(u, "player")))
        and not (u == "target" and IsModifiedClick and IsModifiedClick("SELFCAST")) then friend = true end
    sent.click = { name = name, at = GetTime(), friend = friend }
end
function ns.RebuffActionUsed(slot, unit)
    if not GetActionInfo then return end
    local ok, kind, id = pcall(GetActionInfo, slot)
    if not ok then return end
    kind, id = Readable(kind), tonumber(Readable(id))
    if kind == "macro" and id and GetMacroSpell then
        local okM, sid = pcall(GetMacroSpell, id)
        id = okM and tonumber(Readable(sid)) or nil
    elseif kind ~= "spell" then
        return
    end
    if not id then return end
    local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    local okN, n = pcall(get or function() end, id)
    ns.RebuffPending(okN and Readable(n) or nil, unit)
end
if hooksecurefunc then   -- (after the game's own: only looked at, nothing changed)
    if UseAction then hooksecurefunc("UseAction", function(slot, unit) ns.Safe("rebuff icons", ns.RebuffActionUsed, slot, unit) end) end
    if CastSpellByName then hooksecurefunc("CastSpellByName", function(n, unit) ns.Safe("rebuff icons", ns.RebuffPending, Readable(n), unit) end) end
    -- (a click in the spellbook: its own call, not a bar's)
    if C_SpellBook and C_SpellBook.CastSpellBookItem and C_SpellBook.GetSpellBookItemName then
        hooksecurefunc(C_SpellBook, "CastSpellBookItem", function(slot, bank, self)
            ns.Safe("rebuff icons", function()
                local ok, n = pcall(C_SpellBook.GetSpellBookItemName, slot, bank)
                ns.RebuffPending(ok and Readable(n) or nil, self and "player" or nil)
            end)
        end)
    end
end
-- a buff on your list you cast (the game tells your own casts where it hides your buffs): on from now, for as long
-- as it lasts – unless it went on a friend. sent.hit: it was one of yours (the icons looked at again). A cast the
-- game won't name, right after a click on an icon: that icon's spell
function ns.RebuffCast(guid, id)
    guid, id = Readable(guid), tonumber(Readable(id))
    if not id and type(guid) == "string" then id = tonumber(guid:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) end
    local to = type(guid) == "string" and sent.g == guid and sent.to or nil
    local click = sent.click
    sent.g, sent.to, sent.click = nil, nil, nil
    local friend = ToFriend(to)
    local name
    if id then
        local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
        local ok, n = pcall(get or function() end, id)
        name = ok and Readable(n) or nil
    elseif click and GetTime() - click.at < 2 then   -- (the game won't name it: what you just pressed)
        friend = friend or click.friend
        name = click.name
    end
    local how = id and "named" or (name and "pressed") or nil
    if type(name) ~= "string" then return ns.RebuffSaw(nil, how) end
    if friend and not GROUPV[name:lower()] then return ns.RebuffSaw(name, how, "friend") end
    if ns.RebuffGot(name) then sent.hit = true; ns.RebuffSaw(name, how, "counted") end
end
-- your last casts where the game hides your buffs (/wx rebuff why): which, how WatchX knew it, and what it came to
function ns.RebuffSaw(name, how, came)
    if not (ns.AurasHidden and ns.AurasHidden()) then return end
    sent.log = sent.log or {}
    table.insert(sent.log, 1, { at = GetTime(), name = name, how = how, came = came })
    sent.log[6] = nil
    if came then ns.Log("rebuff", tostring(name), how, came) end
end
-- a buff on your list that came on you (or one that counts as it: another mage's Arcane Brilliance for your Arcane
-- Intellect, seen in game: a 2 hour one given in a battleground, the icon still asking): on from now, for as long as
-- one lasted when it could be read (else 30 min)
function ns.RebuffGot(name)
    if type(name) ~= "string" then return end
    local low, mine = name:lower(), false
    for _, line in ipairs((Lines())) do
        for _, n in ipairs(Alike(Names(line))) do if n:lower() == low then mine = true end end
    end
    if not mine then return end
    local d = durs[low]
    kept[low] = d == 0 and { perm = true } or { ends = GetTime() + ((d and d > 0) and d or 1800) }
    haveGen = nil
    Quiet(name)
    return true
end
-- a field of the game's aura news: in a fight the game can hand over one that can't even be read – nil then, and the
-- rest of the news is still taken (as AuraNews.lua reads them)
local function NewsIndex(t, k) return t[k] end
local function NewsField(a, k)
    local ok, v = pcall(NewsIndex, a, k)
    if ok then return Readable(v) end
end
function ns.RebuffNews(event, unit, a2, a3)
    if event == "UNIT_SPELLCAST_SENT" then
        sent.g, sent.to = Readable(a3), Readable(a2)
        return
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        return ns.RebuffCast(a2, a3)
    end
    if event == "COMBAT_TEXT_UPDATE" then
        local kind = Readable(unit)
        if not GetCurrentCombatTextEventInfo then return end
        local ok, what = pcall(GetCurrentCombatTextEventInfo)
        what = ok and Readable(what) or nil
        if kind == "AURA_START" then   -- (/wx rebuff why: does the game name them here)
            sent.cta = sent.cta or { named = 0, hidden = 0 }
            if what then sent.cta.named = sent.cta.named + 1 else sent.cta.hidden = sent.cta.hidden + 1 end
        end
        if kind == "AURA_END" then Gone(what)
        -- a buff that came on you, given by anyone: where the game hides your buffs, its combat text may still name it
        elseif kind == "AURA_START" and ns.AurasHidden and ns.AurasHidden() then ns.RebuffGot(what) end
    elseif event == "PLAYER_DEAD" then
        wipe(kept)
    elseif event == "UNIT_AURA" and (Readable(unit) or "player") == "player" and type(a2) == "table" then
        local gone = NewsField(a2, "removedAuraInstanceIDs")
        if type(gone) == "table" then
            for _, inst in ipairs(gone) do
                inst = Readable(inst)
                for k, e in pairs(kept) do if inst ~= nil and e.inst == inst then kept[k] = nil end end
            end
        end
        local added = NewsField(a2, "addedAuras")
        if type(added) == "table" and InCombatLockdown() then
            local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
            for _, a in ipairs(added) do
                if type(a) == "table" and NewsField(a, "isHelpful") ~= false then
                    local n = NewsField(a, "name")
                    local id = tonumber(NewsField(a, "spellId"))
                    if type(n) ~= "string" and id and get then local ok, r = pcall(get, id); n = ok and Readable(r) or nil end
                    Quiet(n)
                end
            end
        end
    end
end
-- /wx rebuff why: what each line sees – the buffs WatchX can read, and per name: read, asked by name, known
function ns.RebuffWhy()
    local P = ns.Print or print
    haveGen = nil   -- (a fresh read)
    local okRead = ReadHave()
    local list = ns.ReadBuffs and ns.ReadBuffs() or {}
    local names = {}
    for _, a in ipairs(list) do names[#names + 1] = a.name .. (a.sid and ("|cff808080 #" .. a.sid .. "|r") or "") end
    P((#names > 0 and ("Buffs WatchX can read on you: " .. table.concat(names, ", ") .. ".") or "WatchX can't read any buff on you.")
        .. (list.unreadable and " |cffff8040Some are hidden.|r" or "")
        .. (okRead and "" or " |cffff8040A fight just ended, so they can't be trusted yet.|r"))
    local hidden = ns.AurasHidden and ns.AurasHidden()
    if hidden then   -- (a battleground: the game's own drawing over the icons, and what it's asked for)
        local made, failed = 0, 0
        for _, b in ipairs(f and f.icons or {}) do
            if b.wxCover then made = made + 1 elseif b.wxCover == false then failed = failed + 1 end
        end
        P(GD.Ready() and ("The game hides your buffs here, so it draws the ones you have over their icons (%d set up, %d failed)."):format(made, failed)
            or ("The game hides your buffs here, and it can't draw them over the icons: " .. tostring(GD.why or "its aura container isn't there") .. "."))
        local log = sent.log or {}
        if #log == 0 then P("WatchX hasn't seen you cast anything since you came in.") end
        for _, e in ipairs(log) do
            local ago = math.floor(GetTime() - e.at)
            local what = e.name and ("%s (%s)"):format(e.name, e.how == "named" and "the game named it" or "the button you pressed")
                or "A spell the game didn't name, with nothing pressed just before"
            local came = e.came == "counted" and ", counted as on you" or e.came == "friend" and ", cast on a friend, so not on you" or ""
            P(("%d s ago: %s%s."):format(ago, what, came))
        end
        local cta = sent.cta
        if cta then P(("The game's combat text named %d buffs coming on you here and hid %d."):format(cta.named, cta.hidden)) end
    end
    for _, line in ipairs((Lines())) do
        if not WeaponLine(line) then
            local parts = {}
            for _, n in ipairs(Alike(Names(line))) do
                local by = HaveByName(n)
                local k = kept[n:lower()]
                parts[#parts + 1] = ("%s is %s%s%s"):format(n,
                    k and (k.perm and "|cff40ff40on you|r (no end)" or ("|cff40ff40on you|r, %d s left"):format(math.max(0, (k.ends or 0) - GetTime())))
                        or have[n:lower()] and "|cff40ff40on you|r" or "|cff808080not seen on you|r",
                    by == true and ", |cff40ff40found by name|r" or by == false and ", |cff808080not found by name|r"
                        or ", |cffff8040can't be asked for by name|r",
                    Known(n) and "" or ", |cff808080not in your spellbook|r")
            end
            local ids = hidden and select(2, GD.Ids(line)) or ""
            P("|cffffd100" .. line .. "|r: " .. table.concat(parts, ". ") .. "."
                .. (ids ~= "" and (" The game is asked for spell IDs " .. ids:gsub(",", ", ") .. ".") or ""))
        end
    end
end

-- A battleground: the game hides your buffs from addons for the whole game, a friend's too (another mage's Arcane
-- Intellect at the start: its icon asked for it, seen in game), and it locks its answer away there, so WatchX can't
-- ask. It still draws them: over each icon asking for a buff, one of its aura containers on you, its group told the
-- spell IDs of that line's buffs, and when one is on you the game puts it there, grey with its time left, over the
-- pulsing icon. WatchX never sees which. The spell IDs: the ones you know, the ones seen on you where your buffs show
-- (learnt) and every rank of the buffs others give.
GD.RANKS = {
    ["Arcane Intellect"] = { 1459, 1460, 1461, 10156, 10157, 27126 }, ["Arcane Brilliance"] = { 23028, 27127 },
    ["Power Word: Fortitude"] = { 1243, 1244, 1245, 2791, 10937, 10938, 25389 }, ["Prayer of Fortitude"] = { 21562, 21564, 25392 },
    ["Divine Spirit"] = { 14752, 14818, 14819, 27841, 25312 }, ["Prayer of Spirit"] = { 27681, 32999 },
    ["Shadow Protection"] = { 976, 10957, 10958, 25433 }, ["Prayer of Shadow Protection"] = { 27683, 39374 },
    ["Mark of the Wild"] = { 1126, 5232, 6756, 5234, 8907, 9884, 9885, 26990 }, ["Gift of the Wild"] = { 21849, 21850, 26991 },
    ["Blessing of Might"] = { 19740, 19834, 19835, 19836, 19837, 19838, 25291, 27140 }, ["Greater Blessing of Might"] = { 25782, 25916, 27141 },
    ["Blessing of Wisdom"] = { 19742, 19850, 19852, 19853, 19854, 25290, 27142 }, ["Greater Blessing of Wisdom"] = { 25894, 25918, 27143 },
    ["Blessing of Kings"] = { 20217 }, ["Greater Blessing of Kings"] = { 25898 },
    ["Blessing of Salvation"] = { 1038 }, ["Greater Blessing of Salvation"] = { 25895 },
    ["Blessing of Sanctuary"] = { 20911, 20912, 20913, 20914, 27168 }, ["Greater Blessing of Sanctuary"] = { 25899, 27169 },
    ["Blessing of Light"] = { 19977, 19978, 19979, 27144 }, ["Greater Blessing of Light"] = { 25890, 27145 },
    Thorns = { 467, 782, 1075, 8914, 9756, 9910, 26992 },
}
GD.GROUP = "wxhave"
ns.RebuffGame = GD
local function GDName(id)
    local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    local ok, n = pcall(get or function() end, id)
    return ok and Readable(n) or nil
end
-- one seen on you where your buffs show: its spell ID kept
function GD.Learn(low, id)
    local d = db()
    if not (d and type(low) == "string" and type(id) == "number") then return end
    if type(d.rebuffIds) ~= "table" then d.rebuffIds = {} end
    local t = d.rebuffIds[low]
    if type(t) ~= "table" then t = {}; d.rebuffIds[low] = t end
    t[id] = true
end
-- the spell IDs of a line's buffs (and the ones that count as the same): { [id] = true }, and a key that changes with them
function GD.Ids(line)
    local set, list = {}, {}
    local learnt = type(db().rebuffIds) == "table" and db().rebuffIds or {}
    local function add(id, n)
        id = tonumber(id)
        if not id or set[id] then return end
        local got = GDName(id)
        if got == nil or got == n then set[id] = true; list[#list + 1] = id end   -- (another spell under that number here: not it)
    end
    for _, n in ipairs(Alike(Names(line))) do
        for _, id in ipairs(GD.RANKS[n] or {}) do add(id, n) end
        if type(learnt[n:lower()]) == "table" then for id in pairs(learnt[n:lower()]) do add(id, n) end end
        if C_Spell and C_Spell.GetSpellInfo then
            local ok, info = pcall(C_Spell.GetSpellInfo, n)
            if ok and type(info) == "table" then add(Readable(info.spellID), n) end
        end
    end
    table.sort(list)
    return set, table.concat(list, ",")
end
function GD.Ready()
    if GD.ready ~= nil then return GD.ready end
    if not (C_Secrets and C_Secrets.GetSpellAuraSecrecy) then return false end
    GD.ready = false
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if load then
        local ok, loaded, why = pcall(load, "Blizzard_AuraContainer")
        if not ok or (not loaded and why ~= "ALREADY_LOADED") then GD.why = "the game's aura container didn't load" return false end
    end
    GD.ready = true
    return true
end
-- the game's button: grey on a black back with the gold edge, as a buff that's up, over the whole icon and its edge
function GD.Dress(x)
    pcall(x.EnableMouse, x, false)   -- (a click goes on to the icon under it)
    local back = x:CreateTexture(nil, "BACKGROUND")
    back:SetPoint("TOPLEFT", x, "TOPLEFT", -4, 4); back:SetPoint("BOTTOMRIGHT", x, "BOTTOMRIGHT", 4, -4)
    back:SetColorTexture(0, 0, 0, 1)
    local edge = x:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", x, "TOPLEFT", -2, 2); edge:SetPoint("BOTTOMRIGHT", x, "BOTTOMRIGHT", 2, -2)
    edge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 1)
    local icon = x:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints(x)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetDesaturated(true)
    if x.SetIcon then pcall(x.SetIcon, x, icon) end
    local t = x:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    t:SetPoint("BOTTOM", x, "BOTTOM", 0, 2)
    if x.SetDurationText then pcall(x.SetDurationText, x, t) end
    x.wxBack, x.wxEdge, x.wxIcon, x.wxTime = back, edge, icon, t
end
function GD.Make(b)
    if not GD.Ready() then return nil end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, b, "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" or type(c.AddAuraGroup) ~= "function" then
        GD.why = "the game's aura container failed"
        b.wxCover = false
        return false
    end
    pcall(c.SetUnit, c, "player")
    if CustomAuraContainerAuraProcessingPolicy then pcall(c.SetAuraProcessingPolicy, c, CustomAuraContainerAuraProcessingPolicy.None) end
    pcall(c.SetEnabled, c, true)
    pcall(c.SetFrameLevel, c, b:GetFrameLevel() + 5)   -- (over the icon's edge)
    c:SetSize(ICON, ICON)
    c:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
    local AU = AnchorUtil
    if AU and AU.FlowLayoutAxis and AU.FlowDirection then
        pcall(function()
            c:SetFlowLayoutAxis(AU.FlowLayoutAxis.Horizontal)
            c:SetFlowLayoutAnchorPoint("TOPLEFT")
            c:SetFlowLayoutGrowthDirection(AU.FlowDirection.Right, AU.FlowDirection.Down)
        end)
    end
    pcall(c.Hide, c)   -- (shown before its group, the game would keep that first read)
    local okG = pcall(c.AddAuraGroup, c, GD.GROUP, "HELPFUL", {
        maxFrameCount = 1,
        candidateFilters = { includeSpellIDs = {} },
        initializeFrame = function(x) ns.Safe("rebuff icons", GD.Dress, x) end,
    })
    if not okG then GD.why = "the game's aura group failed"; b.wxCover = false return false end
    pcall(c.SetAuraGroupLayout, c, GD.GROUP, { elementWidth = ICON, elementHeight = ICON, elementSpacing = 0, lineSpacing = 0 })
    c.wxKey = ""
    pcall(c.Show, c)
    b.wxCover = c
    GD.made = (GD.made or 0) + 1
    return c
end
-- (out of a fight) an icon asking for a buff where the game hides yours: the game's cover over it; any other: none
function GD.Cover(b, r)
    local want = r ~= nil and not r.slot and not r.example and not r.have and r.line ~= nil
        and ns.AurasHidden ~= nil and ns.AurasHidden() == true
    local c = b.wxCover
    if not want then
        if c then pcall(c.SetAuraGroupEnabled, c, GD.GROUP, false); pcall(c.SetAlpha, c, 0) end
        return
    end
    if c == nil then c = GD.Make(b) end
    if not c then return end
    local set, key = GD.Ids(r.line)
    local okA, alpha = pcall(c.GetAlpha, c)
    local fresh = c.wxKey ~= key or (okA and alpha == 0)
    if c.wxKey ~= key then
        pcall(c.SetAuraGroupCandidateFilters, c, GD.GROUP, { includeSpellIDs = set })
        c.wxKey = key
    end
    pcall(c.SetAuraGroupEnabled, c, GD.GROUP, true)
    pcall(c.SetAlpha, c, 1)
    if fresh then pcall(c.Hide, c); pcall(c.Show, c) end   -- (told anew: the game reads your buffs again)
end

-- /wx log: each line's state as it changes (on, and how WatchX knows; missing; not asked for), and when the icons
-- stay as they are because your buffs can't be read – to see afterwards why an icon didn't come (asked in game: a buff
-- that ran out by itself seemed to give none). Only changes are written.
local said, saidFrozen = {}, nil
local function Said(line, state, more)
    if said[line] == state then return end
    said[line] = state
    if ns.Log then ns.Log("rebuff", tostring(line) .. ":", state .. (more and (", " .. more) or "")) end
end
local function Frozen(why)
    if saidFrozen == why then return end
    saidFrozen = why
    if why and ns.Log then ns.Log("rebuff", "icons left as they are:", why) end
end

-- A buff kept on by the clock (cast in a fight, or left out of a read) that a whole read out of a fight doesn't have,
-- and the game says no to by name: gone before its time. That's Inner Fire's charges used up in a fight, or a buff
-- that went where the game didn't say so. It counts as gone after 4 s of that, or 20 s in a dungeon or a raid, where
-- Forever was seen leaving buffs you have out of a read. Seen in game: Inner Fire cast in a fight, gone in it, and
-- kept "on" by the clock for its 10 minutes with no icon; the priest cast it again by hand. (A buff that ran out by its
-- own time needs none of this: its clock is the game's.)
local lost = {}
local function Vanished(n, k)
    local e = kept[k]
    if not e or e.perm or have.partial or have.hidden or HaveByName(n) ~= false then lost[k] = nil return false end
    local now = GetTime()
    lost[k] = lost[k] or now
    local inside = IsInInstance and select(2, IsInInstance())
    if now - lost[k] < ((inside == "party" or inside == "raid") and 20 or 4) then return false end
    lost[k], kept[k], have[k] = nil, nil, nil
    return true
end

-- (ns.RefreshRebuff's three parts: what to show · each icon made ready · the icons laid out in their groups)
local function RebuffRows(d, rows)
    local lines, own = Lines()
    for _, line in ipairs(lines) do
        local slot, what = WeaponLine(line)
        if slot then
            local on, left, charges = WeaponEnchanted(slot)
            if on ~= nil and HasWeapon(slot) then
                local opts, use = WeaponOptions(line)
                if not on or d.rebuffAll == true or d.rebuffWeaponAlways ~= false or ns.IsMoving() then
                    -- on: the icon of what's on (from the weapon's tooltip), faded, with its time
                    local onName = on and EnchantName(slot) or nil
                    local onItem = onName and ns.weaponItemByName and ns.weaponItemByName[onName:lower()] or nil
                    rows[#rows + 1] = { line = line, cast = use and use.cast, item = use and use.item, itemName = use and use.name,
                        slot = slot, have = on, opts = opts, onName = onName, onItem = onItem, left = on and left or nil,
                        charges = on and charges or nil }
                end
            end
        else
            local names, got, cast, unsure = Names(line), false, nil, false
            local alike = Alike(names)
            local why, more
            local vanished
            for _, n in ipairs(alike) do
                local k = n:lower()
                if fromRead[k] then lost[k] = nil end
                if have[k] and not got and not fromRead[k] and Vanished(n, k) then vanished = n end
                if have[k] and not got then
                    got = true
                    if fromRead[k] then why = "on (read)"
                    else why, more = "on (kept by the clock)", kept[k] and (kept[k].perm and "no end" or kept[k].ends
                        and ("%d s left"):format(kept[k].ends - GetTime())) or nil end
                end
            end
            if not got and vanished then more = vanished .. " gone before its time (not on you, the game says so by name)" end
            for _, n in ipairs(names) do
                if not cast and Known(n) then cast = n end
            end
            if not got then   -- not among the names WatchX could read: ask the game for each by name
                for _, n in ipairs(alike) do
                    local by = HaveByName(n)
                    if by == true then got, why = true, "on (found by name)" break end
                    -- with buffs hidden (dungeons) the game's "no" isn't to be trusted either (it says
                    -- no to ones you have): only a "yes" counts then, the rest isn't nagged about
                    if by ~= true and have.partial then unsure = true end
                end
            end
            Said(line, why or (unsure and "not asked for (a buff is hidden, so the game's no isn't trusted)")
                or (cast and "missing" or "missing, not in your spellbook"), more)
            local pick = #names > 1 and ns.RebuffCastPick(line) or nil
            if pick and Known(pick) then cast = pick end
            if cast and ((not got and not unsure) or d.rebuffAll == true or ns.IsMoving()) then
                rows[#rows + 1] = { line = line, cast = cast, have = got, own = own and own[line] or nil }
            end
        end
    end
end
local function RebuffIcons(d, rows)
    for i, r in ipairs(rows) do
        local b = f.icons[i] or Icon(i)
        b.line, b.have, b.noItem = r.line, r.have, r.slot and not r.cast and not r.item
        b.opts, b.slot, b.useName, b.onName, b.own = r.opts, r.slot, r.itemName or r.cast, r.onName, r.own
        -- weapons: MH / OH on the icon, and the minutes left while it has one
        b.hand:SetText(r.slot == 16 and "MH" or r.slot == 17 and "OH" or "")
        b.left:SetText((r.left and r.left > 0) and (r.left >= 60 and (math.floor(r.left / 60) .. " m") or (math.floor(r.left) .. " s")) or "")
        b.charges:SetText(r.charges and tostring(r.charges) or "")
        if r.item then   -- a poison / oil from your bags onto that weapon
            b:SetAttribute("type1", "macro")
            b:SetAttribute("macrotext1", "/use item:" .. r.item .. "\n/use " .. r.slot)   -- (by ID: that rank)
            b:SetAttribute("spell1", nil)
        else
            b:SetAttribute("type1", "spell")
            b:SetAttribute("spell1", r.cast or "")
            b:SetAttribute("macrotext1", nil)
        end
        if ns.IsMoving() then b:SetAttribute("type1", nil) end   -- (unlocked: a click or a drag doesn't cast)
        b.example = r.example
        b.icon:SetTexture((r.have and r.onItem and ns.ItemIcon and ns.ItemIcon(r.onItem))
            or (r.cast and SpellIcon(r.cast)) or (r.item and ns.ItemIcon and ns.ItemIcon(r.item))
            or (r.slot and "Interface\\Icons\\Trade_BrewPoison") or "Interface\\Icons\\INV_Misc_QuestionMark")
        -- up: faded, the gold edge; missing: full colour, a red edge, pulsing
        b.icon:SetDesaturated(r.have and not r.slot)   -- (a poison that's on keeps its colours, just faded)
        b.icon:SetAlpha(1)
        b:SetAlpha(r.have and 0.4 or 1)
        if r.have then b.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
        else b.frame:SetBackdropBorderColor(1, 0.25, 0.25, 1) end
        -- (quiet in cities and inns, when ticked: no pulsing while resting)
        local quiet = d.rebuffRestQuiet == true and IsResting and IsResting() == true
        if b.pulse then
            if not r.have and not ns.IsMoving() and not quiet then if not b.pulse:IsPlaying() then b.pulse:Play() end
            elseif b.pulse:IsPlaying() then b.pulse:Stop(); b.flash:SetAlpha(0) end
        end
        b:EnableMouse(true)
        r.icon = b
        ns.Safe("rebuff icons", GD.Cover, b, r)   -- (a battleground: the game's own word over it)
    end
    for i = #rows + 1, #f.icons do f.icons[i]:Hide(); ns.Safe("rebuff icons", GD.Cover, f.icons[i], nil) end
end
local function RebuffPlace(d, rows)
    local vertical = d.rebuffVertical == true
    local gap = Gap()
    -- each group: its icons in a row (or a column), in the list's order
    local per = {}
    for _, r in ipairs(rows) do
        local gid = r.example and 1 or GroupOf(r.line)
        per[gid] = per[gid] or {}
        per[gid][#per[gid] + 1] = r.icon
    end
    local first
    for gid, icons in pairs(per) do
        local g = Group(gid)
        wipe(g.shown)
        for n, b in ipairs(icons) do
            if b:GetParent() ~= g then b:SetParent(g) end
            b:ClearAllPoints()
            local off = PAD + (n - 1) * (ICON + gap + (vertical and TIME_H or 0))
            if vertical then b:SetPoint("TOPLEFT", g, "TOPLEFT", PAD, -off) else b:SetPoint("TOPLEFT", g, "TOPLEFT", off, -PAD) end
            b:Show()
            g.shown[n] = b
        end
        local long = PAD * 2 + #icons * ICON + (#icons - 1) * gap
        if vertical then g:SetSize(ICON + PAD * 2, long + #icons * TIME_H) else g:SetSize(long, ICON + PAD * 2 + TIME_H) end
        g:EnableMouse(ns.IsMoving() and true or false)
        g:EnableMouseWheel(ns.IsMoving() and true or false)
        g.bg:SetShown(ns.IsMoving())
        g:Show()
        if not first or gid < first.gid then first = g end
    end
    for gid, g in pairs(groups) do if not per[gid] then g:Hide() end end
    if ns.IsMoving() and first then
        label = label or MakeLabel("WatchXRebuffLabel")
        label:Set(first, "|cffffd100Rebuff icons|r · drag an icon to place it on its own – drop it next to another to link "
            .. "them · drag the dark edge (or Shift-drag an icon) to move a group · wheel: size")
    elseif label then
        label:Hide()
    end
end
function ns.RefreshRebuff()
    if InCombatLockdown() then return end   -- (secure icons; and your buffs are hidden in a fight)
    local d = db()
    if not d then return end
    local rows = {}
    local alive = not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") == true)
    -- your buffs can't be trusted just now (the first seconds after a fight): leave the icons as they are
    if d.rebuffOn ~= false and alive and not ns.IsMoving() and not ReadHave() then
        Frozen((ns.combatEnd and GetTime() - ns.combatEnd < 3) and "a fight just ended" or "your buffs read empty or hidden in combat")
        return
    end
    Frozen(nil)
    if d.rebuffOn ~= false and alive and ReadHave() then RebuffRows(d, rows) end
    if #rows == 0 and ns.IsMoving() and d.rebuffOn ~= false then   -- unlocked: an example to place it by
        rows[1] = { line = "Your buff", cast = nil, have = false, example = true }
    end
    if #rows == 0 then
        for _, g in pairs(groups) do g:Hide() end
        if label then label:Hide() end
        return
    end
    if not f then Build() end
    -- one size for every group (each keeps its top where it is)
    local sc = ClampScale(d.rebuffScale)
    for _, g in pairs(groups) do
        if math.abs((g:GetScale() or 1) - sc) > 0.001 then SetScaleKeepTop(g, sc); SaveGroup(g) end
    end
    RebuffIcons(d, rows)
    RebuffPlace(d, rows)
end
function ns.RebuffMove() ns.RefreshRebuff() end
-- "Show in combat" off: hidden as a fight starts (still allowed then), back when it's over; resting changes the pulse
do
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_DISABLED")
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
    pcall(ev.RegisterEvent, ev, "PLAYER_UPDATE_RESTING")
    ev:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_REGEN_DISABLED" then
            if db() and db().rebuffCombat == false then
                for _, g in pairs(groups) do pcall(g.Hide, g) end
                if label then label:Hide() end
            end
        else
            ns.Safe("rebuff icons", ns.RefreshRebuff)
        end
    end)
end
function ns.RebuffFrame() return f end

-- your buffs changed (a moment later: one look for a burst), a fight ended, you came into the world
local ev, waiting = CreateFrame("Frame"), false
if not pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") then ev:RegisterEvent("UNIT_AURA") end
pcall(ev.RegisterUnitEvent, ev, "UNIT_INVENTORY_CHANGED", "player")   -- (a poison put on, a weapon changed)
pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SENT", "player")        -- (your own casts: a buff where reads hide them)
pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")
for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PLAYER_DEAD", "PLAYER_UNGHOST",
                     "PLAYER_ALIVE", "BAG_UPDATE_DELAYED", "COMBAT_TEXT_UPDATE", "PLAYER_LOGOUT" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, unit, a2, a3)
    if event == "PLAYER_LOGOUT" then if keptLoaded then ns.Safe("rebuff icons", SaveKept) end return end   -- (a /reload too)
    -- (in a battleground the game can hide even whose event it is: never compared as it comes, an error there; a
    -- unit event here is yours, it's only asked for for you)
    local u = Readable(unit)
    if event == "COMBAT_TEXT_UPDATE" and u ~= "AURA_END" and u ~= "AURA_START" then return end   -- (a fight's every number: nothing)
    if event == "UNIT_SPELLCAST_SENT" or event == "UNIT_SPELLCAST_SUCCEEDED" then   -- (each cast: only one of yours looked at)
        if u ~= nil and u ~= "player" then return end
        sent.hit = nil
        ns.Safe("rebuff news", ns.RebuffNews, event, unit, a2, a3)
        if not sent.hit then return end
    end
    if event == "COMBAT_TEXT_UPDATE" or event == "UNIT_AURA" or event == "PLAYER_DEAD" then
        ns.Safe("rebuff news", ns.RebuffNews, event, unit, a2)
    end
    if (event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED") and u ~= nil and u ~= "player" then return end
    if event == "BAG_UPDATE_DELAYED" then ns.RebuffBagsChanged() end
    if waiting or not C_Timer or not ns.db then return end
    waiting = true
    C_Timer.After(event == "PLAYER_REGEN_ENABLED" and 3.5 or 0.4, function()
        waiting = false
        ns.Safe("rebuff icons", ns.RefreshRebuff)
    end)
end)
if C_Timer and C_Timer.NewTicker then   -- (a buff that ran out by the clock; cheap: it reads only on a change)
    C_Timer.NewTicker(5, function() if ns.db then ns.Safe("rebuff icons", ns.RefreshRebuff) end end)
end

-- ---- the settings page
local page, cat
function ns.OpenRebuffSettings() ns.OpenWindow("rebuff") end
-- a spell ID ("10220") or a Wowhead link (".../spell=10220/ice-armor"): the spell's name
local function SpellFromID(text)
    local id = tonumber(text:match("^(%d+)$") or text:match("spell=(%d+)"))
    if not id then return nil end
    local name
    if C_Spell and C_Spell.GetSpellName then local ok, n = pcall(C_Spell.GetSpellName, id); if ok then name = n end end
    if not name and GetSpellInfo then local ok, n = pcall(GetSpellInfo, id); if ok then name = n end end
    if issecretvalue and name ~= nil and issecretvalue(name) then name = nil end
    return type(name) == "string" and name ~= "" and name or false, id
end
function ns.AddRebuff(text)
    text = tostring(text or ""):match("^%s*(.-)%s*$")
    if text == "" then return false end
    local byID, id = SpellFromID(text)
    if byID == false then ns.Print("This game has no spell with the ID " .. id .. ".") return false end
    if byID then text = byID end
    local list = ns.RebuffList()
    local w, base = ns.WeaponLineFor(list, text)
    for _, l in ipairs(list) do if l:lower() == (w or text):lower() then return false end end   -- (before the pick: a line already there stays as it was)
    if w then
        ns.Print("|cffffd100" .. text .. "|r goes on a weapon, so it's added for your |cffffd100" .. (w:find("^Off") and "off hand" or "main hand")
            .. "|r. A click on the icon puts " .. base .. " on, and a right-click picks another.")
        ns.RebuffPick(w, base)
        text = w
    end
    list[#list + 1] = text
    local known = WeaponLine(text) ~= nil
    for _, n in ipairs(Names(text)) do if Known(n) then known = true end end
    ns.Print("Added |cffffd100" .. text .. "|r to your rebuff icons." .. (known and "" or " |cffff8040It's not in your spellbook yet, so it shows once you know it.|r"))
    haveGen = nil
    ns.Safe("rebuff icons", ns.RefreshRebuff)
    return true
end
-- Either one: two lines made into one ("Dampen Magic / Amplify Magic"): any of them counts, and you pick which
-- a click casts (right-click the icon). Split takes them apart again.
function ns.RebuffCastPick(line)
    local p = type(db().rebuffPick) == "table" and db().rebuffPick[line] or nil
    return type(p) == "string" and p or nil
end
function ns.RebuffMerge(a, b)
    local list = ns.RebuffList()
    local ia, ib
    for i, l in ipairs(list) do if l == a then ia = i elseif l == b then ib = i end end
    if not (ia and ib) then return false end
    local names, seen = {}, {}
    for _, n in ipairs(Names(a)) do if not seen[n:lower()] then seen[n:lower()] = true; names[#names + 1] = n end end
    for _, n in ipairs(Names(b)) do if not seen[n:lower()] then seen[n:lower()] = true; names[#names + 1] = n end end
    local merged = table.concat(names, " / ")
    list[ia] = merged
    table.remove(list, ib)
    haveGen = nil
    ns.Print("|cffffd100" .. merged .. "|r is now one icon, and any of them counts. Right-click it to pick which one a click casts.")
    ns.Safe("rebuff icons", ns.RefreshRebuff)
    return true
end
-- "or…": one buff in or out of a line's "either one" list – from your class's whole list. One that was a line of
-- its own (or in another line) moves into this one. Returns the line as it is now (nil: nothing changed).
function ns.RebuffToggleAlt(line, name)
    local list = ns.RebuffList()
    local idx
    for i, l in ipairs(list) do if l == line then idx = i end end
    if not idx then return nil end
    local names, has = {}, false
    for _, n in ipairs(Names(line)) do
        if n:lower() == name:lower() then has = true else names[#names + 1] = n end
    end
    if has then
        if #names == 0 then return nil end   -- (the last one: remove the line with x instead)
        list[idx] = table.concat(names, " / ")
        table.insert(list, idx + 1, name)    -- (out of this line: a line of its own again, not lost)
    else
        -- out of wherever it is now
        for i = #list, 1, -1 do
            if i ~= idx and not WeaponLine(list[i]) then
                local rest, found = {}, false
                for _, n in ipairs(Names(list[i])) do
                    if n:lower() == name:lower() then found = true else rest[#rest + 1] = n end
                end
                if found then
                    if #rest == 0 then table.remove(list, i); if i < idx then idx = idx - 1 end
                    else list[i] = table.concat(rest, " / ") end
                end
            end
        end
        names = Names(list[idx])
        names[#names + 1] = name
        list[idx] = table.concat(names, " / ")
    end
    haveGen = nil
    ns.Safe("rebuff icons", ns.RefreshRebuff)
    return list[idx]
end
-- the "or…" list: your class's buffs (and any you typed in), the ones in this line ticked
function ns.RebuffAltMenu(anchor, line, after)
    local items, seen = {}, {}
    local cat = ns.REBUFF_CATALOG and ns.REBUFF_CATALOG[ClassKey()] or {}
    local function add(n)
        if seen[n:lower()] or WeaponLine(n) then return end
        seen[n:lower()] = true
        local on = false
        for _, x in ipairs(Names(line)) do if x:lower() == n:lower() then on = true end end
        local label = on and ("|cff40ff40[x]|r |cffffffff" .. n .. "|r") or ("|cff808080[  ]|r " .. n)
        if not Known(n) then label = label .. " |cff808080(not learned)|r" end
        items[#items + 1] = { label, function()
            local now = ns.RebuffToggleAlt(line, n)
            if after then after() end
            if now then ns.RebuffAltMenu(anchor, now, after) end   -- (stays open: tick more)
        end }
    end
    for _, n in ipairs(Names(line)) do add(n) end
    for _, n in ipairs(cat) do add(n) end
    for _, l in ipairs(ns.RebuffList()) do for _, n in ipairs(Names(l)) do add(n) end end
    ns.ShowMenu(anchor, "Any of these counts", items)
end
function ns.RebuffSplit(line)
    local list = ns.RebuffList()
    for i, l in ipairs(list) do
        if l == line then
            table.remove(list, i)
            for j, n in ipairs(Names(line)) do table.insert(list, i + j - 1, n) end
            haveGen = nil
            ns.Safe("rebuff icons", ns.RefreshRebuff)
            return true
        end
    end
    return false
end
-- right-click an "either one" icon: which a click casts
function ns.RebuffCastMenu(anchor, line)
    local items, pick = {}, ns.RebuffCastPick(line)
    local cur
    for _, n in ipairs(Names(line)) do if not cur and Known(n) then cur = n end end
    if pick and Known(pick) then cur = pick end
    for _, n in ipairs(Names(line)) do
        if Known(n) then
            items[#items + 1] = { (n == cur) and (Hi() .. "> " .. n .. "|r") or ("   " .. n), function()
                ns.RebuffPick(line, n)
                ns.Safe("rebuff icons", ns.RefreshRebuff)
                if ns.RebuffSettingsRefresh then ns.RebuffSettingsRefresh() end
            end }
        end
    end
    items[#items + 1] = { "|cffaaaaaaSettings...|r", function() if ns.OpenRebuffSettings then ns.OpenRebuffSettings() end end }
    ns.ShowMenu(anchor, "A click casts", items)
end

-- Every class's buffs to keep up (Browse buffs…): yours first, the rest under "all classes".
ns.REBUFF_CATALOG = {
    MAGE = { "Arcane Intellect", "Arcane Brilliance", "Frost Armor", "Ice Armor", "Mage Armor", "Molten Armor",
             "Dampen Magic", "Amplify Magic", "Ice Barrier", "Mana Shield", "Fire Ward", "Frost Ward", "Slow Fall" },
    PRIEST = { "Power Word: Fortitude", "Prayer of Fortitude", "Inner Fire", "Divine Spirit", "Prayer of Spirit",
               "Shadow Protection", "Prayer of Shadow Protection", "Shadowform", "Fear Ward", "Power Word: Shield",
               "Renew", "Touch of Weakness", "Shadowguard", "Elune's Grace", "Feedback" },
    WARRIOR = { "Battle Shout", "Commanding Shout", "Berserker Rage", "Bloodrage" },
    DRUID = { "Mark of the Wild", "Gift of the Wild", "Thorns", "Omen of Clarity", "Rejuvenation", "Regrowth", "Barkskin" },
    PALADIN = { "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings", "Blessing of Salvation", "Blessing of Light",
                "Blessing of Sanctuary", "Greater Blessing of Might", "Greater Blessing of Wisdom", "Greater Blessing of Kings",
                "Greater Blessing of Salvation", "Devotion Aura", "Retribution Aura", "Concentration Aura",
                "Shadow Resistance Aura", "Frost Resistance Aura", "Fire Resistance Aura", "Sanctity Aura", "Crusader Aura",
                "Righteous Fury", "Seal of Righteousness", "Seal of Command", "Seal of the Crusader", "Seal of Wisdom", "Seal of Light" },
    WARLOCK = { "Demon Skin", "Demon Armor", "Fel Armor", "Soul Link", "Unending Breath", "Detect Invisibility", "Shadow Ward" },
    HUNTER = { "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Cheetah", "Aspect of the Pack", "Aspect of the Wild",
               "Aspect of the Viper", "Aspect of the Dragonhawk", "Trueshot Aura" },
    SHAMAN = { "Lightning Shield", "Water Shield", "Water Walking", "Water Breathing",
               "Main hand: Windfury Weapon / Flametongue Weapon / Rockbiter Weapon / Frostbrand Weapon",
               "Off hand: Flametongue Weapon / Windfury Weapon / Frostbrand Weapon / Rockbiter Weapon" },
    ROGUE = { "Main hand: Instant Poison / Deadly Poison / Wound Poison / Crippling Poison / Mind-numbing Poison",
              "Off hand: Deadly Poison / Instant Poison / Crippling Poison / Wound Poison / Mind-numbing Poison" },
}
-- only one of these can be up at a time: offered as one "either one" line too
ns.REBUFF_EITHER = {
    MAGE = { "Dampen Magic / Amplify Magic", "Ice Armor / Frost Armor / Mage Armor / Molten Armor",
             "Arcane Intellect / Arcane Brilliance", "Fire Ward / Frost Ward" },
    PRIEST = { "Power Word: Fortitude / Prayer of Fortitude", "Divine Spirit / Prayer of Spirit",
               "Shadow Protection / Prayer of Shadow Protection" },
    WARRIOR = { "Battle Shout / Commanding Shout" },
    DRUID = { "Mark of the Wild / Gift of the Wild" },
    PALADIN = { "Blessing of Might / Greater Blessing of Might", "Blessing of Wisdom / Greater Blessing of Wisdom",
                "Blessing of Kings / Greater Blessing of Kings", "Blessing of Salvation / Greater Blessing of Salvation",
                "Devotion Aura / Retribution Aura / Concentration Aura / Shadow Resistance Aura / Frost Resistance Aura / Fire Resistance Aura / Sanctity Aura / Crusader Aura",
                "Seal of Righteousness / Seal of Command / Seal of the Crusader / Seal of Wisdom / Seal of Light" },
    WARLOCK = { "Demon Skin / Demon Armor / Fel Armor" },
    HUNTER = { "Aspect of the Hawk / Aspect of the Monkey / Aspect of the Cheetah / Aspect of the Pack / Aspect of the Wild / Aspect of the Viper / Aspect of the Dragonhawk" },
    SHAMAN = { "Lightning Shield / Water Shield" },
}
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
-- The window: search (a name, a spell ID or a Wowhead link), your class's buffs (known ones bright), "All classes"
-- for the rest. Click one to add it.
local cat
function ns.ShowBuffCatalog()
    local ROW_H, NROWS = 22, 18
    if not cat then
        cat = CreateFrame("Frame", "WatchXBuffCatalog", UIParent)
        cat:SetSize(520, 108 + NROWS * ROW_H)
        cat:SetFrameStrata("DIALOG")
        cat:SetToplevel(true)
        cat:SetClampedToScreen(true)
        cat:SetMovable(true)
        cat:EnableMouse(true)
        cat:RegisterForDrag("LeftButton")
        cat:SetScript("OnDragStart", cat.StartMoving)
        cat:SetScript("OnDragStop", cat.StopMovingOrSizing)
        K.Window(cat, "Buffs")
        tinsert(UISpecialFrames, "WatchXBuffCatalog")
        K.CloseX(cat)
        cat.search = CreateFrame("EditBox", nil, cat, "InputBoxTemplate")
        cat.search:SetSize(330, 20)
        cat.search:SetPoint("TOPLEFT", cat, "TOPLEFT", 20, -42)
        cat.search:SetAutoFocus(false)
        cat.search.hint = cat.search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        cat.search.hint:SetPoint("LEFT", cat.search, "LEFT", 2, 0)
        cat.search.hint:SetText("Search, a spell ID or a Wowhead link")
        cat.search:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == ""); cat.offset = 0; ns.ShowBuffCatalog() end)
        cat.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
        cat.search:SetScript("OnEnterPressed", function(self)
            local txt = self:GetText()
            if (txt:match("^%s*%d+%s*$") or txt:find("spell=", 1, true)) and ns.AddRebuff(txt) then
                self:SetText("")
                if ns.RebuffSettingsRefresh then ns.RebuffSettingsRefresh() end
            end
            self:ClearFocus()
        end)
        cat.all = ns.CheckBox(cat)
        cat.all:SetPoint("LEFT", cat.search, "RIGHT", 8, 0)
        local al = cat:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        al:SetPoint("LEFT", cat.all, "RIGHT", 0, 1)
        al:SetText("All classes")
        cat.all:SetScript("OnClick", function() cat.offset = 0; ns.ShowBuffCatalog() end)
        cat.rows = {}
        for i = 1, NROWS do
            local r = CreateFrame("Button", nil, cat)
            r:SetSize(480, ROW_H - 2)
            r:SetPoint("TOPLEFT", cat, "TOPLEFT", 18, -72 - (i - 1) * ROW_H)
            local hl = ns.RoundBox(r, 6, "HIGHLIGHT")
            hl:Fill(1, 1, 1, 0.05)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(18, 18)
            r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
            r.text:SetPoint("RIGHT", r, "RIGHT", -70, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            r.state = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            r.state:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            r:SetScript("OnClick", function(self)
                if self.line and not self.added and ns.AddRebuff(self.line) then
                    if ns.RebuffSettingsRefresh then ns.RebuffSettingsRefresh() end
                    ns.ShowBuffCatalog()
                end
            end)
            r:EnableMouseWheel(true)
            r:SetScript("OnMouseWheel", function(_, d) cat.offset = math.max(0, (cat.offset or 0) - d * 3); ns.ShowBuffCatalog() end)
            cat.rows[i] = r
        end
        cat.more = cat:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        cat.more:SetPoint("BOTTOMLEFT", cat, "BOTTOMLEFT", 20, 12)
        cat:EnableMouseWheel(true)
        cat:SetScript("OnMouseWheel", function(_, d) cat.offset = math.max(0, (cat.offset or 0) - d * 3); ns.ShowBuffCatalog() end)
        local owner = _G.WatchXSettings
        if owner and owner:IsShown() then cat:SetPoint("TOPLEFT", owner, "TOPRIGHT", 6, 0)
        else cat:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    end
    -- the list: (class header), buff …
    local _, mine = UnitClass("player")
    local q = (cat.search:GetText() or ""):lower()
    if q:match("^%s*%d+%s*$") or q:find("spell=", 1, true) then q = "" end
    local added = {}
    for _, l in ipairs(ns.RebuffList()) do added[l:lower()] = true end
    local items = {}
    local classes = { mine }
    if cat.all:GetChecked() then for _, c in ipairs(CLASS_ORDER) do if c ~= mine then classes[#classes + 1] = c end end end
    for _, c in ipairs(classes) do
        local first = true
        local function put(line, either)
            if q == "" or line:lower():find(q, 1, true) then
                if first and #classes > 1 then items[#items + 1] = { head = c } end
                first = false
                items[#items + 1] = { line = line, either = either }
            end
        end
        for _, line in ipairs(ns.REBUFF_EITHER[c] or {}) do put(line, true) end
        for _, line in ipairs(ns.REBUFF_CATALOG[c] or {}) do put(line) end
    end
    cat.offset = math.min(cat.offset or 0, math.max(0, #items - NROWS))
    for i, r in ipairs(cat.rows) do
        local it = items[i + cat.offset]
        if it and it.head then
            r.line, r.added = nil, nil
            r.icon:SetTexture(nil)
            r.text:SetText(Hi() .. it.head:sub(1, 1) .. it.head:sub(2):lower() .. "|r")
            r.state:SetText("")
            r:Show()
        elseif it then
            local wslot, wwhat = WeaponLine(it.line)
            local cast
            for _, n in ipairs(Names(wwhat or it.line)) do if not cast and Known(n) then cast = n end end
            r.line, r.added = it.line, added[it.line:lower()]
            r.icon:SetTexture((cast and SpellIcon(cast)) or (wslot and "Interface\\Icons\\Trade_BrewPoison") or "Interface\\Icons\\INV_Misc_QuestionMark")
            r.icon:SetDesaturated(not cast and not wslot)
            local label = wslot and ((wslot == 17 and "Off hand: " or "Main hand: ") .. Names(wwhat)[1] .. " …") or it.line
            if it.either then label = Hi() .. "either:|r " .. label end
            r.text:SetText((cast or wslot) and label or ("|cff909090" .. label .. "|r"))
            r.state:SetText(r.added and "|cff40ff40added|r" or ((cast or (wslot and mine == "ROGUE")) and (Hi() .. "+ add|r") or "not known"))
            r:Show()
        else
            r:Hide()
        end
    end
    cat.more:SetText(#items > NROWS and ("Scroll for more, " .. #items .. " in all") or "")
    cat:Show()
end

local ROWS = 10
-- one click to add: the usual self buffs of each class (a line's alternatives: any of them counts). Shown only
-- when you know one of them.
ns.REBUFF_SUGGEST = {
    MAGE = { "Ice Armor / Frost Armor / Mage Armor / Molten Armor", "Arcane Intellect / Arcane Brilliance", "Dampen Magic / Amplify Magic" },
    PRIEST = { "Power Word: Fortitude / Prayer of Fortitude", "Inner Fire", "Divine Spirit / Prayer of Spirit",
               "Shadow Protection / Prayer of Shadow Protection", "Shadowform" },
    WARRIOR = { "Battle Shout", "Commanding Shout" },
    DRUID = { "Mark of the Wild / Gift of the Wild", "Thorns", "Omen of Clarity" },
    PALADIN = { "Blessing of Might / Greater Blessing of Might / Blessing of Kings / Greater Blessing of Kings / Blessing of Wisdom / Greater Blessing of Wisdom",
                "Devotion Aura / Retribution Aura / Concentration Aura / Fire Resistance Aura / Frost Resistance Aura / Shadow Resistance Aura / Sanctity Aura",
                "Righteous Fury" },
    WARLOCK = { "Demon Armor / Demon Skin / Fel Armor", "Soul Link", "Unending Breath" },
    HUNTER = { "Aspect of the Hawk / Aspect of the Monkey / Aspect of the Viper / Aspect of the Dragonhawk", "Trueshot Aura" },
    SHAMAN = { "Lightning Shield / Water Shield", "Main hand: Windfury Weapon / Flametongue Weapon / Rockbiter Weapon / Frostbrand Weapon",
               "Off hand: Flametongue Weapon / Windfury Weapon / Frostbrand Weapon / Rockbiter Weapon" },
    ROGUE = { "Main hand: Instant Poison / Deadly Poison / Wound Poison / Crippling Poison / Mind-numbing Poison",
              "Off hand: Deadly Poison / Instant Poison / Crippling Poison / Wound Poison / Mind-numbing Poison" },
}
local function Short(line)   -- "Ice Armor / Frost Armor / …" -> "Ice Armor …" (for a button)
    local n = Names(line)
    return n[1] and (n[1] .. (#n > 1 and " …" or "")) or line
end
function ns.BuildRebuffSettings()
    page = CreateFrame("Frame", "WatchXRebuffOptions", UIParent)
    page.name, page.parent = "Rebuff icons", "WatchX"
    page:Hide()
    local L, W = 20, 592
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Rebuff icons")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("A pulsing icon for each buff you're missing. Click it to cast it")
    local y, checks = -50, {}
    local Refresh
    local function check(label, hint, get, set)
        local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb.get = get
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            self:SetChecked(get())
            ns.Safe("rebuff icons", ns.RefreshRebuff)
        end)
        checks[#checks + 1] = cb
        y = y - rowH
    end
    local function heading(text)
        y = y - 8
        local h = ns.SectionHead(page, L, y, text)
        y = y - 22
        return h
    end
    heading("SHOW")
    check("Show rebuff icons", "Click one to cast it on yourself. Move them with Unlock bars", function() return db().rebuffOn ~= false end, function(v) db().rebuffOn = v end)
    check("Show in combat", "Off hides them while you fight",
        function() return db().rebuffCombat ~= false end, function(v) db().rebuffCombat = v end)
    check("Also the ones you have", "They show faded and grey, with a gold edge", function() return db().rebuffAll == true end, function(v) db().rebuffAll = v end)
    check("Always show the weapon icons", "They stay up while a poison, oil or imbue is on, faded, with its time left",
        function() return db().rebuffWeaponAlways ~= false end, function(v) db().rebuffWeaponAlways = v end)
    heading("LOOK")
    check("In a column", "Off puts them in a row. Each character keeps its own", function() return db().rebuffVertical == true end, function(v) db().rebuffVertical = v end)
    check("Pulse in cities and inns too", "Off keeps them still while you rest in a city or inn",
        function() return db().rebuffRestQuiet ~= true end, function(v) db().rebuffRestQuiet = (not v) or nil end)
    -- size and the gap between the icons; and every icon back in one row
    local paints = {}
    local function stepper(label, get, step)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, nil, 108)
        local st
        local function paint() st.val:SetText(get()) end
        st = ns.Stepper(page, function(d) step(d); paint() end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        paints[#paints + 1] = paint
        y = y - rowH
    end
    stepper("Size", function() return math.floor(ClampScale(db().rebuffScale) * 100 + 0.5) .. "%" end, function(d)
        if ns.SetSize then ns.SetSize("rebuffScale", ClampScale(db().rebuffScale) + d * 0.1) end
        ns.Safe("rebuff icons", ns.RefreshRebuff)
    end)
    stepper("Gap", function() return ns.RebuffGap() end, function(d)
        db().rebuffGap = math.max(0, math.min(30, ns.RebuffGap() + d * 2))
        ns.Safe("rebuff icons", ns.RefreshRebuff)
    end)
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Icons on their own",
            "Puts every icon you placed on its own back in the one row", 160)
        local join = Button(page, "Link them all again", 160, 26, function() ns.RebuffJoin() end)
        join:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        join:SetScript("OnEnter", function(self)
            Tip(self, "Link them all again", "Puts every icon you placed on its own back in the one row.",
                "To place one on its own, click Unlock bars and drag the icon. Drop it next to another icon to link them.")
        end)
        join:SetScript("OnLeave", GameTooltip_Hide)
        y = y - rowH
    end
    -- your list: its heading names your class (filled in as the page shows)
    local head = heading("YOUR BUFFS")
    -- add one: the name, the box, Add and Browse on the right
    local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Add a buff", nil, 456)
    local br = Button(page, "Browse buffs...", 130, 26, function() ns.ShowBuffCatalog() end)
    br:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
    local eb = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    eb:SetSize(246, 20)
    eb:SetPoint("TOPRIGHT", page, "TOPLEFT", right - 130 - 6 - 60 - 6 - 2, cy - 3)   -- (its field: 6 out on the left, 2 on the right)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(160)
    eb.hint = eb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    eb.hint:SetPoint("LEFT", eb, "LEFT", 2, 0)
    eb.hint:SetText("A name, a spell ID or a Wowhead link")
    local function go()
        if ns.AddRebuff(eb:GetText()) then eb:SetText("") end
        eb:ClearFocus()
        eb.hint:SetShown(eb:GetText() == "")
        Refresh()
    end
    eb:SetScript("OnEnterPressed", go)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    eb:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    eb:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    local add = Button(page, "Add", 60, 26, go)
    add:SetPoint("TOPRIGHT", br, "TOPLEFT", -6, 0)
    y = y - rowH
    -- suggestions for your class: "+ Ice Armor …" (filled in when the page shows: your class, what you know), three
    -- to a line on the right
    local sugLab
    right, sugLab, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Quick add", nil, 462)
    local sugs = {}
    for i = 1, 6 do
        local b = Button(page, "", 150, 26, function(self)
            if self.line and ns.AddRebuff(self.line) then Refresh() end
        end)
        b:SetPoint("TOPLEFT", page, "TOPLEFT", right - 462 + ((i - 1) % 3) * 156, cy - math.floor((i - 1) / 3) * 30)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText("Click to add " .. tostring(self.line):gsub(" / ", "\n  or "), 1, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:Hide()
        sugs[i] = b
    end
    page.sugs = sugs   -- (for the tests)
    y = y - rowH - 30
    -- the list: one buff a line, its icon and name, its buttons on the right (where the switches end)
    local ROW_PITCH = 28
    local rows = {}
    for i = 1, ROWS do
        local r = CreateFrame("Frame", nil, page)
        r:SetSize(592, 24)
        r:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - (i - 1) * ROW_PITCH)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(20, 20)
        r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.text:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
        r.text:SetWidth(424)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r.del = FlatButton(r, "", 24, 24, function()
            local list = ns.RebuffList()
            if r.index and list[r.index] then table.remove(list, r.index) end
            ns.Safe("rebuff icons", ns.RefreshRebuff)
            Refresh()
        end)
        r.del:SetPoint("RIGHT", r, "RIGHT", 0, 0)
        ns.Icon(r.del, "close", 12, ns.C.muted, "OVERLAY"):SetPoint("CENTER")
        r.pick = FlatButton(r, "", 24, 24, function(self) ns.RebuffChoose(self, r.line) end)
        r.pick:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
        ns.Icon(r.pick, "chevron", 12, ns.C.muted, "OVERLAY"):SetPoint("CENTER")
        r.pick:Hide()
        -- "or…": make it and another one "either one"; "split": apart again
        r.alt = FlatButton(r, "or...", 50, 24, function(self) ns.RebuffAltMenu(self, r.line, Refresh) end)
        r.alt:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
        r.alt:SetScript("OnEnter", function(self)
            Tip(self, "Either one", "Tick the buffs that count as this one, like your armors (Ice, Frost, Mage, Molten). "
                .. "If any of them is up, the icon stays quiet. Untick one to take it out again.",
                "Right-click the icon to pick which one a click casts.")
        end)
        r.alt:SetScript("OnLeave", GameTooltip_Hide)
        r.split = FlatButton(r, "split", 50, 24, function() ns.RebuffSplit(r.line); Refresh() end)
        r.split:SetPoint("RIGHT", r.alt, "LEFT", -6, 0)
        r:Hide()
        rows[i] = r
    end
    local empty = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 5)
    empty:SetText("Nothing yet. Add a buff above, named as in your spellbook")
    y = y - ROWS * ROW_PITCH - 10
    local help = page:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(ns.FontObj("GameFontHighlightSmall"))   -- (Inter now: its height right as it's measured)
    help.wxFont = true
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
    help:SetWidth(W)
    help:SetJustifyH("LEFT")
    help:SetSpacing(3)
    help:SetText("|cffaaaaaaThe list is for this class, so a mage's Ice Armor doesn't show on your warrior. Spells you don't "
        .. "know yet are left out. WoW Forever hides your buffs in a fight, so the icons catch up when it's over.|r\n"
        .. "|cff808080/wx rebuff opens this page, and /wx rebuff <name> adds a buff|r")
    Refresh = function()
        for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end
        for _, fn in ipairs(paints) do fn() end
        local list = ns.RebuffList()
        local _, cls = UnitClass("player")
        head:SetText("YOUR " .. tostring(cls or ""):upper() .. " BUFFS")
        for i, r in ipairs(rows) do
            local line = list[i]
            if line then
                r.index = i
                local cast
                local wslot, wwhat = WeaponLine(line)
                for _, n in ipairs(Names(wwhat or line)) do if not cast and Known(n) then cast = n end end
                r.icon:SetTexture((cast and SpellIcon(cast)) or (wslot and "Interface\\Icons\\Trade_BrewPoison") or "Interface\\Icons\\INV_Misc_QuestionMark")
                r.line = line
                if wslot then   -- a weapon: the one it uses, and how many to pick from
                    local cur, opts = ns.RebuffPicked(line)
                    r.text:SetText((wslot == 17 and "Off hand: " or "Main hand: ") .. Hi() .. tostring(cur) .. "|r"
                        .. (#opts > 1 and ("  |cff808080" .. #opts .. " in your bags, click v to pick|r") or (#opts == 0 and "  |cff808080none in your bags|r" or "")))
                else
                    r.text:SetText(line .. (cast and "" or "  |cff808080(not known)|r"))
                end
                r.pick:SetShown(wslot ~= nil)
                r.alt:SetShown(wslot == nil)
                r.split:SetShown(wslot == nil and #Names(line) > 1)
                if wslot == nil and #Names(line) > 1 then   -- either one: which a click casts, in the accent
                    local pick = ns.RebuffCastPick(line)
                    if pick and Known(pick) then cast = pick end
                    local parts, hi = {}, Hi()
                    for _, n in ipairs(Names(line)) do parts[#parts + 1] = (n == cast) and (hi .. n .. "|r") or n end
                    r.text:SetText(table.concat(parts, " |cff808080or|r ") .. (cast and "" or "  |cff808080(not known)|r"))
                    r.icon:SetTexture((cast and SpellIcon(cast)) or "Interface\\Icons\\INV_Misc_QuestionMark")
                end
                r:Show()
            else
                r:Hide()
            end
        end
        empty:SetShown(#list == 0)
        -- quick add: your class's usual ones you know and haven't added
        local added = {}
        for _, l in ipairs(list) do added[l:lower()] = true end
        local n = 0
        for _, line in ipairs(ns.REBUFF_SUGGEST[cls or ""] or {}) do
            local wslot, wwhat = WeaponLine(line)
            local known = wslot ~= nil and cls == "ROGUE"   -- (poisons: from your bags, nothing to know)
            for _, nm in ipairs(Names(wwhat or line)) do if Known(nm) then known = true end end
            if known and not added[line:lower()] and n < #sugs then
                n = n + 1
                sugs[n].line = line
                SetButtonText(sugs[n], "+ " .. Short(line))
                sugs[n]:Show()
            end
        end
        for i = n + 1, #sugs do sugs[i]:Hide() end
        sugLab:SetShown(n > 0)
    end
    page:SetScript("OnShow", function() Refresh() end)
    ns.RebuffSettingsRefresh = function() if page:IsShown() then Refresh() end end
    page.contentH = -y + (ns.TextH(help) or 60) + 40
    ns.AddTab("rebuff", page, true)
end
