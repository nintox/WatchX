-- WatchX: Restock at vendors – your class's reagents (runes, powder, candles, seeds, Flash Powder …) and anything you
-- add, bought at a vendor up to the amount you keep in your bags (at most a sum of gold a visit). Rogues: the poisons
-- themselves – the reagents for the ones you're short of bought with the rest, then one click opens your Poisons and
-- one click there makes each kind.
--
-- How: at a vendor (MERCHANT_SHOW, a moment after: its list filled) what's missing is listed with its price – Buy
-- (or, Ask first off: at once) – and bought one stack at a time (BuyMerchantItem, a little apart), once a visit. A rogue's recipes are read from the Poisons window as it opens
-- (each kind's best rank you've learnt, and what it takes); its Make button crafts them (C_TradeSkillUI.CraftRecipe).
-- Settings > Restock.
local _, ns = ...
local R = {}
ns.Restock = R

local function db() return ns.db end
local function Opt(k, def) local d = db() if not d or d[k] == nil then return def end return d[k] end
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Call(f, ...)
    if not f then return nil end
    local ok, a, b, c, d, e, g = pcall(f, ...)
    if not ok then return nil end
    return Plain(a), Plain(b), Plain(c), Plain(d), Plain(e), Plain(g)
end
local function Print(msg) if ns.Print then ns.Print(msg) else print(msg) end end
local function Class() local _, c = UnitClass("player") return c end
local function Level() return tonumber(Plain(UnitLevel("player"))) or 1 end
local function Fight() return InCombatLockdown and InCombatLockdown() end

-- Each class's: { item ID, name (it's found by name too), what it's for, from level, how many to keep, group }. Of a
-- group (the ranks of one spell) only the best you can use is bought.
R.DATA = {
    MAGE = {
        { 17031, "Rune of Teleportation", "Teleports", 20, 10 },
        { 17032, "Rune of Portals", "Portals", 40, 10 },
        { 17020, "Arcane Powder", "Arcane Brilliance", 56, 20 },
        { 17056, "Light Feather", "Slow Fall", 12, 0 },
    },
    PRIEST = {
        { 17028, "Holy Candle", "Prayer of Fortitude", 48, 20, "candle" },
        { 17029, "Sacred Candle", "Prayer of Fortitude, Prayer of Spirit", 60, 20, "candle" },
        { 17056, "Light Feather", "Levitate", 34, 0 },
    },
    DRUID = {
        { 17034, "Maple Seed", "Rebirth", 20, 5, "seed" },
        { 17035, "Stranglethorn Seed", "Rebirth", 30, 5, "seed" },
        { 17036, "Ashwood Seed", "Rebirth", 40, 5, "seed" },
        { 17037, "Hornbeam Seed", "Rebirth", 50, 5, "seed" },
        { 17038, "Ironwood Seed", "Rebirth", 60, 5, "seed" },
        { 17021, "Wild Berries", "Gift of the Wild", 50, 20, "gotw" },
        { 17026, "Wild Thornroot", "Gift of the Wild", 60, 20, "gotw" },
    },
    SHAMAN = { { 17030, "Ankh", "Reincarnation", 30, 5 } },
    PALADIN = {
        { 17033, "Symbol of Divinity", "Divine Intervention", 30, 2 },
        { 21177, "Symbol of Kings", "Greater Blessings", 52, 100 },
    },
    WARLOCK = {
        { 5565, "Infernal Stone", "Inferno", 50, 2 },
        { 16583, "Demonic Figurine", "Ritual of Doom", 60, 2 },
    },
    ROGUE = { { 5140, "Flash Powder", "Vanish", 22, 20 } },
}
-- a rogue's poisons: each kind, how many to keep
R.POISONS = { { "Instant Poison", 20 }, { "Deadly Poison", 0 }, { "Crippling Poison", 10 }, { "Mind-numbing Poison", 0 },
    { "Wound Poison", 0 } }
R.POISON_ICON = { ["Instant Poison"] = "Ability_Poisons", ["Deadly Poison"] = "Ability_Rogue_DualWeild",
    ["Crippling Poison"] = "Ability_PoisonSting", ["Mind-numbing Poison"] = "Spell_Nature_NullifyDisease",
    ["Wound Poison"] = "INV_Misc_Herb_16" }
R.POISONS_SPELL, R.POISONS_LINE = 2842, 40   -- (the Poisons "profession": its spell, its skill line)

-- ---------------------------------------------------------------- what you keep
-- db.restock[class][item ID] = how many (0: not bought) – WatchX's suggestion until you change it; any other ID in
-- it is one of your own. A profile shared by two classes keeps each class's apart.
function R.Kept(cls)
    local d = db()
    if type(d.restock) ~= "table" then d.restock = {} end
    cls = cls or Class() or "?"
    if type(d.restock[cls]) ~= "table" then d.restock[cls] = {} end
    return d.restock[cls]
end
local function DataOf(cls, id)
    for _, e in ipairs(R.DATA[cls] or {}) do if e[1] == id then return e end end
end
function R.Want(id)
    local v = R.Kept()[id]
    if v ~= nil then return tonumber(v) or 0 end
    local e = DataOf(Class(), id)
    return e and e[5] or 0
end
function R.SetWant(id, n) R.Kept()[id] = math.max(0, math.min(1000, math.floor(tonumber(n) or 0))) end
function R.PoisonWant(name)
    local t = Opt("restockPoison")
    if type(t) == "table" and t[name] ~= nil then return tonumber(t[name]) or 0 end
    for _, p in ipairs(R.POISONS) do if p[1] == name then return p[2] end end
    return 0
end
function R.SetPoisonWant(name, n)
    local d = db()
    if type(d.restockPoison) ~= "table" then d.restockPoison = {} end
    d.restockPoison[name] = math.max(0, math.min(1000, math.floor(tonumber(n) or 0)))
end
function R.Count(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    return tonumber((Call(f, id))) or 0
end
function R.NameOf(id)
    local n = Call(C_Item and C_Item.GetItemNameByID, id)
    if type(n) == "string" and n ~= "" then return n end
    local names = Opt("restockNames")
    if type(names) == "table" and names[id] then return names[id] end
    local e = DataOf(Class(), id)
    return e and e[2] or ("item " .. tostring(id))
end
function R.IconOf(id)
    local t = Call(C_Item and C_Item.GetItemIconByID, id)
    return t or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- Your class's rows (and your own): { id, name, use, level, want, have, buy (bought now), why (not now: why) }
function R.Rows()
    local cls, lvl, rows = Class(), Level(), {}
    local best = {}   -- group -> the best ID you can use
    for _, e in ipairs(R.DATA[cls] or {}) do
        if e[6] and e[4] <= lvl then
            local b = best[e[6]]
            if not b or e[4] > b[4] then best[e[6]] = e end
        end
    end
    for _, e in ipairs(R.DATA[cls] or {}) do
        local r = { id = e[1], name = e[2], use = e[3], level = e[4], want = R.Want(e[1]), def = e[5] }
        if e[4] > lvl then r.why = "level " .. e[4] .. "+"
        elseif e[6] and best[e[6]] ~= e then r.why = best[e[6]][2] .. " instead" end
        r.buy = r.why == nil
        rows[#rows + 1] = r
    end
    local own = {}
    for id, n in pairs(R.Kept()) do
        if type(id) == "number" and not DataOf(cls, id) then own[#own + 1] = { id = id, name = R.NameOf(id), want = tonumber(n) or 0, own = true, buy = true } end
    end
    table.sort(own, function(a, b) return a.name < b.name end)
    for _, r in ipairs(own) do rows[#rows + 1] = r end
    return rows
end
-- one of your own: an item dropped on the page (from your bags, or a vendor's)
function R.AddOwn(id, name)
    id = tonumber(id)
    if not id then return false end
    if DataOf(Class(), id) then return true end   -- (already one of your class's)
    local k = R.Kept()
    if k[id] == nil then k[id] = 20 end
    local d = db()
    if type(d.restockNames) ~= "table" then d.restockNames = {} end
    d.restockNames[id] = name or R.NameOf(id)
    return true
end
function R.RemoveOwn(id) R.Kept()[id] = nil end
function R.AddCursor()
    local t, a = GetCursorInfo()
    local id, name
    if t == "item" then
        id = tonumber(a)
    elseif t == "merchant" then
        id = Call(GetMerchantItemID, a)
        if not id then
            local link = Call(GetMerchantItemLink, a)
            id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
        end
        name = Call(GetMerchantItemInfo, a)
    end
    if ClearCursor then ClearCursor() end
    if not id then
        Print("Only an item can go on your restock list. Drag one from your bags or a vendor's window.")
        return false
    end
    R.AddOwn(id, name)
    Print(R.NameOf(id) .. " added. At a vendor WatchX buys it until you have " .. R.Want(id) .. " in your bags.")
    if R.Paint then R.Paint() end
    return true
end

-- ---------------------------------------------------------------- a rogue's poisons
-- the recipes: read from the Poisons window as it opens – each kind's best rank you've learnt (the highest level its
-- poison is for), what it makes (how many a craft) and takes. Per character, kept out of profiles.
local function Me()
    local n, r = UnitName("player"), GetRealmName and GetRealmName()
    return tostring(Plain(n) or "?") .. "-" .. tostring(Plain(r) or "")
end
function R.Recipes()
    local d = db()
    if type(d.poisonRecipes) ~= "table" then d.poisonRecipes = {} end
    local mine = d.poisonRecipes[Me()]
    if type(mine) ~= "table" then mine = {}; d.poisonRecipes[Me()] = mine end
    return mine
end
local function PoisonsName() return Call(C_Spell and C_Spell.GetSpellName, R.POISONS_SPELL) or "Poisons" end
local Kind
-- your Poisons open? The game said a profession window opened (and hasn't said it closed), and it's the Poisons – by
-- its skill line or name, or else its recipes are poisons (whatever window shows it)
function R.PoisonsOpen()
    local T = C_TradeSkillUI
    if not (R.tradeOpen and T) then return false end
    if Call(T.IsTradeSkillLinked) == true then return false end
    for _, f in ipairs({ T.GetBaseProfessionInfo or false, T.GetChildProfessionInfo or false }) do
        local info = f and Call(f)
        if type(info) == "table" and (info.professionID == R.POISONS_LINE or info.parentProfessionID == R.POISONS_LINE
                or (info.professionName and (info.professionName == PoisonsName() or info.professionName == "Poisons"))) then
            return true
        end
    end
    local ids = Call(T.GetAllRecipeIDs)
    for i, rid in ipairs(type(ids) == "table" and ids or {}) do
        local info = Call(T.GetRecipeInfo, rid)
        if type(info) == "table" and Kind(info.name) then return true end
        if i > 60 then break end
    end
    return false
end
function Kind(name)   -- "Instant Poison II", "Instant Poison (Rank 2)" -> "Instant Poison", if it's one
    if type(name) ~= "string" then return nil end
    local base = name:gsub("%s*%(.-%)%s*$", ""):gsub("%s+[IVX]+$", ""):gsub("%s+%d+$", "")
    for _, p in ipairs(R.POISONS) do if p[1] == base then return base end end
end
function R.ScanPoisons()
    if not R.PoisonsOpen() then return false end
    local T = C_TradeSkillUI
    local ids = Call(T.GetAllRecipeIDs)
    local best = {}
    for _, rid in ipairs(type(ids) == "table" and ids or {}) do
        local info = Call(T.GetRecipeInfo, rid)
        local kind = type(info) == "table" and info.learned and Kind(info.name)
        if kind then
            local sc = Call(T.GetRecipeSchematic, rid, false)
            local out = type(sc) == "table" and tonumber(sc.outputItemID)
            local need = {}
            for _, slot in ipairs(type(sc) == "table" and type(sc.reagentSlotSchematics) == "table" and sc.reagentSlotSchematics or {}) do
                local first = type(slot.reagents) == "table" and slot.reagents[1]
                if first and first.itemID and slot.required ~= false then
                    need[#need + 1] = { id = first.itemID, per = tonumber(slot.quantityRequired) or 1, name = R.NameOf(first.itemID) }
                end
            end
            if out and #need > 0 then
                local lvl = select(5, Call(C_Item and C_Item.GetItemInfo or GetItemInfo, out))
                local score = (info.disabled and 0 or 1e6) + (tonumber(lvl) or 0) * 1000 + rid / 1e7
                if not best[kind] or score > best[kind].score then
                    best[kind] = { rid = rid, out = out, per = math.max(1, tonumber(sc.quantityMin) or 1), icon = info.icon,
                        name = info.name, need = need, score = score, lvl = tonumber(lvl) }
                end
            end
        end
    end
    if next(best) then
        local mine = R.Recipes()
        wipe(mine)
        for k, v in pairs(best) do mine[k] = v end
        return true
    end
    return false
end
-- each kind you're short of: { kind, recipe, crafts (to reach your amount), can (with what's in your bags now) }
function R.ToMake()
    local out = {}
    if Class() ~= "ROGUE" or Opt("restockPoisons") == false then return out end
    local mine = R.Recipes()
    for _, p in ipairs(R.POISONS) do
        local rc, want = mine[p[1]], R.PoisonWant(p[1])
        if rc and want > 0 then
            local short = want - R.Count(rc.out)
            if short > 0 then
                local crafts = math.ceil(short / rc.per)
                local can = crafts
                for _, g in ipairs(rc.need) do can = math.min(can, math.floor(R.Count(g.id) / g.per)) end
                out[#out + 1] = { kind = p[1], recipe = rc, crafts = crafts, can = math.max(0, can) }
            end
        end
    end
    return out
end

-- ---------------------------------------------------------------- at a vendor
-- a poison this vendor sells ready-made: of that kind, the one for the highest level that's yours
function R.VendorPoison(m, kind)
    local best, bl
    local lvl = Level()
    for name, e in pairs(m and m.byName or {}) do
        if e.id and Kind(name) == kind then
            local need = tonumber((select(5, Call(C_Item and C_Item.GetItemInfo or GetItemInfo, e.id)))) or 0
            if need <= lvl and (not bl or need > bl) then best, bl = e, need end
        end
    end
    return best
end
-- what to buy: each item's amount (yours; a rogue's poisons – ready-made where it's sold, else their reagents) less
-- what you have
function R.Needs(m)
    local want, names, sold = {}, {}, {}
    for _, r in ipairs(R.Rows()) do
        if r.buy and r.want > 0 then want[r.id] = (want[r.id] or 0) + r.want; names[r.id] = r.name end
    end
    if m and Class() == "ROGUE" and Opt("restockPoisons") ~= false then
        for _, p in ipairs(R.POISONS) do
            local n = R.PoisonWant(p[1])
            local e = n > 0 and R.VendorPoison(m, p[1])
            if e then want[e.id] = (want[e.id] or 0) + n; names[e.id] = e.name; sold[p[1]] = true end
        end
    end
    for _, m in ipairs(R.ToMake()) do
        if sold[m.kind] then m.recipe = { need = {} } end   -- (bought ready-made here)
        for _, g in ipairs(m.recipe.need) do
            want[g.id] = (want[g.id] or 0) + m.crafts * g.per
            names[g.id] = names[g.id] or g.name
        end
    end
    local out = {}
    for id, n in pairs(want) do
        local short = n - R.Count(id)
        if short > 0 then out[#out + 1] = { id = id, name = names[id] or R.NameOf(id), n = short, max = n } end
    end
    table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return out
end
-- the vendor's list: by item ID and by name (an item the server numbers another way: by its name)
function R.Merchant()
    local m = { byId = {}, byName = {} }
    local n = tonumber((Call(GetMerchantNumItems))) or 0
    for i = 1, n do
        local id = Call(GetMerchantItemID, i)
        if not id then
            local link = Call(GetMerchantItemLink, i)
            id = type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
        end
        local name, price, stack, avail
        local t = C_MerchantFrame and C_MerchantFrame.GetItemInfo and Call(C_MerchantFrame.GetItemInfo, i)
        if type(t) == "table" then name, price, stack, avail = t.name, t.price, t.stackCount, t.numAvailable end
        if not name and GetMerchantItemInfo then
            local a, _, p, s, av = Call(GetMerchantItemInfo, i)
            name, price, stack, avail = a, p, s, av
        end
        local e = { i = i, id = tonumber(id), name = name, price = tonumber(price) or 0,
            stack = math.max(1, tonumber(stack) or 1), avail = tonumber(avail) or -1 }
        if e.id then m.byId[e.id] = e end
        if type(name) == "string" then m.byName[name] = e end
    end
    return m
end
local function Find(m, w) return (w.id and m.byId[w.id]) or (w.name and m.byName[w.name]) end
-- the shopping: what this vendor sells of it, within your gold and Spend at most – then one stack at a time
function R.Plan()
    local m = R.Merchant()
    local list = R.Needs(m)
    local cap = math.max(0, tonumber(Opt("restockMax")) or 20) * 10000
    local money = tonumber((Call(GetMoney))) or 0
    local plan, cost, short, batch = {}, 0, {}, {}
    for _, w in ipairs(list) do
        local e = Find(m, w)
        if e then
            local n = w.n
            if e.stack > 1 then   -- (sold five at a time: whole fives – never over your max)
                n = math.floor(n / e.stack) * e.stack
                if w.max < e.stack then batch[#batch + 1] = w.name .. " (" .. e.stack .. ")" end
            end
            if e.avail >= 0 then n = math.min(n, e.avail * e.stack) end
            local unit = e.price / e.stack
            if unit > 0 then
                local can = math.floor((math.min(cap, money) - cost) / unit)
                if e.stack > 1 then can = math.floor(can / e.stack) * e.stack end
                if can < n then short[#short + 1] = w.name; n = math.max(0, can) end
            end
            if n > 0 then
                plan[#plan + 1] = { id = e.id or w.id, name = e.name or w.name, n = n, left = n, stack = e.stack, cost = n * unit }
                cost = cost + n * unit
            end
        end
    end
    return plan, cost, short, batch
end
function R.Shop()
    if R.shopping or R.shopped or not R.atVendor or Opt("restockOn") ~= true then return end
    R.shopped = true   -- (once a visit)
    local plan, cost, short, batch = R.Plan()
    if #batch > 0 then
        Print("Not bought: |cffff8040" .. table.concat(batch, ", ") .. "|r. The vendor only sells that many at a time, and it's more than your max.")
    end
    if #plan == 0 then
        if #short > 0 then
            Print("Couldn't buy all of |cffff8040" .. table.concat(short, ", ") .. "|r. It would go over your gold or your Spend at most (Settings > Restock).")
        end
        return R.AfterShop()
    end
    if Opt("restockAsk") ~= false then return R.Ask(plan, cost, short) end   -- (first the list and its price: Buy, or Not now)
    if #short > 0 then
        Print("Couldn't buy all of |cffff8040" .. table.concat(short, ", ") .. "|r. It would go over your gold or your Spend at most (Settings > Restock).")
    end
    R.Buy(plan)
end
function R.Buy(plan)
    if R.settling then R.Settle() end   -- (the last round's line first, with what was counted by now)
    R.shopping = { plan = plan, bought = {}, order = {}, cost = 0, had = {}, ids = {}, unit = {} }
    R.Step()
end

-- ---------------------------------------------------------------- ask first: the list, each price and the total
-- by the vendor's window: Buy, or Not now (nothing this visit – /wx restock now: the list again)
local ask
local function AskBox()
    if ask then return ask end
    local K = ns.Kit
    ask = CreateFrame("Frame", "WatchXRestockAsk", UIParent)
    ask:SetSize(320, 120)
    ask:SetFrameStrata("DIALOG")
    ask:SetToplevel(true)
    ask:SetClampedToScreen(true)
    ask:EnableMouse(true)
    K.Window(ask, "Restock")
    K.CloseX(ask, function() ns.Safe("restock", R.NotNow) end)
    ask.lines = {}
    ask.sep = ask:CreateTexture(nil, "ARTWORK")   -- (a thin line over the total)
    ask.sep:SetColorTexture(ns.C.line[1], ns.C.line[2], ns.C.line[3], 1)
    ask.sep:SetHeight(1)
    ask.total = ask:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ask.totalVal = ask:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    ask.note = ask:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ask.note:SetWidth(284)
    ask.note:SetJustifyH("LEFT")
    ask.buy = K.Button(ask, "Buy", 110, 24, function() ns.Safe("restock", R.BuyAsked) end)
    ask.buy:SetPoint("BOTTOMRIGHT", ask, "BOTTOMRIGHT", -18, 14)
    ask.no = K.Button(ask, "Not now", 90, 24, function() ns.Safe("restock", R.NotNow) end)
    ask.no:SetPoint("RIGHT", ask.buy, "LEFT", -8, 0)
    ask:Hide()
    return ask
end
function R.Ask(plan, cost, short)
    local f = AskBox()
    f.plan = plan
    local y = -42
    for i, t in ipairs(plan) do
        local l = f.lines[i]
        if not l then
            l = {}
            l.icon = f:CreateTexture(nil, "ARTWORK")
            l.icon:SetSize(18, 18)
            l.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            l.text = f:CreateFontString(nil, "OVERLAY")
            l.text:SetFontObject(ns.FontObj("GameFontHighlight"))
            l.text:SetWidth(170); l.text:SetJustifyH("LEFT"); l.text:SetWordWrap(false)
            l.price = f:CreateFontString(nil, "OVERLAY")
            l.price:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
            l.price:SetJustifyH("RIGHT")
            f.lines[i] = l
        end
        l.icon:ClearAllPoints(); l.icon:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
        l.icon:SetTexture(R.IconOf(t.id))
        l.text:ClearAllPoints(); l.text:SetPoint("LEFT", l.icon, "RIGHT", 6, 0)
        l.text:SetText(t.n .. "  " .. tostring(t.name))
        l.price:ClearAllPoints(); l.price:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, y - 3)
        l.price:SetText(ns.Money and ns.Money(t.cost) or (math.floor(t.cost) .. "c"))
        l.icon:Show(); l.text:Show(); l.price:Show()
        y = y - 22
    end
    for i = #plan + 1, #f.lines do local l = f.lines[i]; l.icon:Hide(); l.text:Hide(); l.price:Hide() end
    y = y - 4
    f.sep:ClearAllPoints(); f.sep:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y + 3); f.sep:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, y + 3)
    y = y - 4
    f.total:ClearAllPoints(); f.total:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
    f.total:SetText("Total")
    f.totalVal:ClearAllPoints(); f.totalVal:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, y)
    f.totalVal:SetText(ns.Money and ns.Money(cost) or (math.floor(cost) .. "c"))
    f.totalText = f.totalVal:GetText()
    y = y - 20
    if short and #short > 0 then
        f.note:SetText("|cffff8040Not all of " .. table.concat(short, ", ") .. "|r – over your gold or Spend at most.")
        f.note:ClearAllPoints(); f.note:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
        f.note:Show()
        y = y - 28
    else
        f.note:Hide()
    end
    f:SetHeight(-y + 50)
    f:ClearAllPoints()
    local mf = MerchantFrame
    if mf and mf.IsShown and mf:IsShown() then f:SetPoint("TOPLEFT", mf, "TOPRIGHT", 10, 0) else f:SetPoint("CENTER", UIParent, "CENTER", 0, 120) end
    f:Show()
end
function R.AskShown() return ask ~= nil and ask:IsShown() end   -- (tests)
function R.AskTotal() return R.AskShown() and ask.totalText or nil end
function R.BuyAsked()
    if not (ask and ask.plan) then return end
    local plan = ask.plan
    ask.plan = nil
    ask:Hide()
    if not R.atVendor then return end
    R.Buy(plan)
end
function R.NotNow()
    if ask then ask.plan = nil; ask:Hide() end
    R.AfterShop()
end
function R.Step()
    local s = R.shopping
    if not s then return end
    if not R.atVendor then R.shopping = nil return end
    local t = s.plan[1]
    if not t then return R.Done() end
    local e = Find(R.Merchant(), t)
    if not e then
        table.remove(s.plan, 1)
    else
        local most = tonumber((Call(GetMerchantItemMaxStack, e.i))) or t.left
        local q = math.min(t.left, math.max(1, most))
        if e.stack > 1 then q = math.max(e.stack, math.floor(q / e.stack) * e.stack) end
        -- (how many you had before the first of it: the game refuses a purchase – full bags, sold out – without an
        --  error, so what you got is counted in your bags afterwards, see R.Done)
        if t.id and s.had and s.had[t.name] == nil then s.had[t.name], s.ids[t.name] = R.Count(t.id), t.id end
        local ok = pcall(BuyMerchantItem, e.i, q)
        if ok then
            if s.unit then s.unit[t.name] = e.price / e.stack end
            t.left = t.left - q
            if not s.bought[t.name] then s.order[#s.order + 1] = t.name end
            s.bought[t.name] = (s.bought[t.name] or 0) + q
            s.cost = s.cost + q * e.price / e.stack
        end
        if not ok or t.left <= 0 then table.remove(s.plan, 1) end
    end
    if C_Timer and C_Timer.After then
        C_Timer.After(0.2, function() ns.Safe("restock", R.Step) end)
    else
        R.Step()
    end
end
-- how many of one really came: what's in your bags now over what was there before (never more than was asked for;
-- one whose count can't be compared – no item ID – as asked for)
local function Got(s, n)
    local id, had = s.ids and s.ids[n], s.had and s.had[n]
    if not (id and had) then return s.bought[n] end
    return math.max(0, math.min(s.bought[n], R.Count(id) - had))
end
-- the line in chat, with what was counted: nothing counted of one, nothing said of it
function R.Settle()
    local s = R.settling
    R.settling = nil
    if not s then return end
    local t, cost = {}, 0
    for _, n in ipairs(s.order) do
        local got = Got(s, n)
        if got > 0 then
            t[#t + 1] = got .. " " .. n
            cost = cost + got * ((s.unit and s.unit[n]) or 0)
        end
    end
    if #t > 0 then Print("Restocked " .. table.concat(t, ", ") .. " for " .. (ns.Money and ns.Money(cost) or (math.floor(cost) .. "c")) .. ".") end
end
function R.Done()
    local s = R.shopping
    R.shopping = nil
    if s and #s.order > 0 then
        local all = true
        for _, n in ipairs(s.order) do if Got(s, n) < s.bought[n] then all = false break end end
        if all or not (C_Timer and C_Timer.After) then   -- (all of it in your bags already: said at once)
            local t = {}
            for _, n in ipairs(s.order) do t[#t + 1] = s.bought[n] .. " " .. n end
            Print("Restocked " .. table.concat(t, ", ") .. " for " .. (ns.Money and ns.Money(s.cost) or (math.floor(s.cost) .. "c")) .. ".")
        else
            -- (not all there yet – on its way, or refused: said at your bags' next news when all has come, else in two
            --  seconds with what did)
            R.settling = s
            C_Timer.After(2, function() if R.settling == s then ns.Safe("restock", R.Settle) end end)
        end
    end
    R.AfterShop()
end
-- your bags changed while a round's line waits: all there now – said
function R.SettleSoon()
    local s = R.settling
    if not s then return end
    for _, n in ipairs(s.order) do if Got(s, n) < s.bought[n] then return end end
    R.Settle()
end
-- a rogue with poisons to make: the button to open the Poisons by the vendor's window
function R.AfterShop()
    if #R.ToMake() > 0 then R.ShowOpenPoisons() end
end

-- ---------------------------------------------------------------- the buttons
-- by the vendor: "Make your poisons" – opens the Poisons (a spell: the game's own button for it, out of a fight).
-- Placed by the vendor's window in UIParent's coordinates (anchored to it, the game's window would turn protected).
local open
local function Below(owner, w)
    local l, b, ow
    if owner.GetScaledRect then l, b, ow = owner:GetScaledRect() end
    if not (l and b and ow) then
        local sc = owner:GetEffectiveScale() or 1
        l, b, ow = owner:GetLeft(), owner:GetBottom(), owner:GetWidth()
        if not (l and b and ow) then return false end
        l, b, ow = l * sc, b * sc, ow * sc
    end
    local u = UIParent:GetEffectiveScale() or 1
    open:ClearAllPoints()
    open:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l / u + (ow / u - w) / 2, b / u - 4)
    return true
end
function R.ShowOpenPoisons()
    if Fight() or Class() ~= "ROGUE" or not R.atVendor then return end
    local mf = MerchantFrame
    if not (mf and mf.IsShown and mf:IsShown()) then return end
    if not open then
        open = CreateFrame("Button", "WatchXOpenPoisons", UIParent, "SecureActionButtonTemplate")
        open:SetSize(200, 24)
        open:SetFrameStrata("DIALOG")
        open:RegisterForClicks("AnyUp")
        open:SetAttribute("useOnKeyDown", false)
        open:SetAttribute("type", "macro")
        if ns.StyleButton then ns.StyleButton(open) end
        open:SetNormalFontObject(ns.FontObj and ns.FontObj("GameFontNormal") or "GameFontNormal")
        open:SetHighlightFontObject(ns.FontObj and ns.FontObj("GameFontHighlight") or "GameFontHighlight")
        open:SetText("Make your poisons  |cff999999»|r")
        open:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText("Make your poisons")
            for _, m in ipairs(R.ToMake()) do GameTooltip:AddLine(m.crafts * m.recipe.per .. " " .. m.kind, 1, 1, 1) end
            GameTooltip:AddLine("Opens your Poisons – click Make there.", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        open:SetScript("OnLeave", GameTooltip_Hide)
    end
    open:SetAttribute("macrotext", "/cast " .. PoisonsName())
    if Below(mf, 200) then open:Show() end
end
function R.HideOpenPoisons()
    if open and open:IsShown() and not Fight() then open:Hide() end
end

-- in the Poisons window: "Make 14 Instant Poison" – one kind a click, the next one after it
local make
function R.MakeNext()
    if R.making and GetTime() - R.making < 1 then return end
    for _, m in ipairs(R.ToMake()) do
        if m.can > 0 then
            local ok = pcall(C_TradeSkillUI.CraftRecipe, m.recipe.rid, m.can)
            if ok then
                R.making = GetTime()
                Print("Making " .. m.can * m.recipe.per .. " " .. m.kind .. ".")
            end
            R.PaintMake()
            return
        end
    end
end
function R.PaintMake()
    local f = (ProfessionsFrame and ProfessionsFrame:IsShown() and ProfessionsFrame) or (TradeSkillFrame and TradeSkillFrame:IsShown() and TradeSkillFrame)
    local on = Class() == "ROGUE" and Opt("restockPoisons") ~= false and R.PoisonsOpen()
    if not on then
        if make then make:Hide() end
        return
    end
    R.ScanPoisons()
    local list = R.ToMake()
    if #list == 0 then
        if make then make:Hide() end
        return
    end
    if not make then
        make = ns.Kit.Button(UIParent, "", 240, 24, function() ns.Safe("restock", R.MakeNext) end)
        make:SetFrameStrata("DIALOG")
        make:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Your poisons")
            for _, m in ipairs(R.ToMake()) do
                GameTooltip:AddLine(("%s: %d to make%s"):format(m.kind, m.crafts * m.recipe.per,
                    m.can < m.crafts and (" |cffff8040(reagents for " .. m.can * m.recipe.per .. ")|r") or ""), 1, 1, 1)
            end
            GameTooltip:AddLine("Up to what you keep – Settings > Restock.", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        make:SetScript("OnLeave", GameTooltip_Hide)
    end
    make:ClearAllPoints()
    if f then make:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -24, 4) else make:SetPoint("TOP", UIParent, "TOP", 0, -110) end
    local first
    for _, m in ipairs(list) do if m.can > 0 then first = m break end end
    local busy = R.making and GetTime() - R.making < 1
    local text = first and ("Make " .. first.can * first.recipe.per .. " " .. first.kind) or "Poisons: reagents missing – a vendor"
    if ns.Kit.SetText then ns.Kit.SetText(make, busy and "Making …" or text) elseif make.SetText then make:SetText(busy and "Making …" or text) end
    make.text = text
    if make.SetEnabled then make:SetEnabled(first ~= nil and not busy) end
    make:Show()
end

function R.MakeShown() return make ~= nil and make:IsShown() end   -- (tests)
function R.MakeText() return R.MakeShown() and make.text or nil end

-- ---------------------------------------------------------------- /wx restock
function R.Command(rest)
    rest = (rest or ""):lower()
    if rest == "now" then
        R.shopped = false
        if ask then ask:Hide() end
        if Opt("restockOn") ~= true then Print("Restock at vendors is off. Type /wx restock and turn it on first.") return end
        if not R.atVendor then Print("Talk to a vendor first. Then /wx restock now buys what you're short of.") return end
        return R.Shop()
    end
    if ns.OpenWindow then ns.OpenWindow("restock") end
end

-- ---------------------------------------------------------------- the game's news
local ev = CreateFrame("Frame")
for _, e in ipairs({ "MERCHANT_SHOW", "MERCHANT_UPDATE", "MERCHANT_CLOSED", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_CLOSE", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_DISABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
if ev.RegisterUnitEvent then
    pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_STOP", "player")
    pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_FAILED", "player")
end
ev:SetScript("OnEvent", function(_, e)
    if not db() then return end
    if e == "MERCHANT_SHOW" then
        R.atVendor, R.shopped = true, false
        if C_Timer and C_Timer.After then
            C_Timer.After(0.3, function() ns.Safe("restock", R.Shop) end)   -- (its list filled a moment after)
        else
            ns.Safe("restock", R.Shop)
        end
    elseif e == "MERCHANT_UPDATE" then
        if R.atVendor and not R.shopped and not R.shopping then ns.Safe("restock", R.Shop) end
    elseif e == "MERCHANT_CLOSED" then
        R.atVendor, R.shopping = false, nil
        if ask then ask.plan = nil; ask:Hide() end
        R.HideOpenPoisons()
    elseif e == "PLAYER_REGEN_DISABLED" then
        R.HideOpenPoisons()
    elseif e == "TRADE_SKILL_CLOSE" then
        R.tradeOpen = false
        if make then make:Hide() end
    else   -- (the Poisons window: opened, its list, your bags, a craft done)
        if e == "TRADE_SKILL_SHOW" then R.tradeOpen = true end
        if e == "UNIT_SPELLCAST_STOP" or e == "UNIT_SPELLCAST_FAILED" then R.making = nil end
        if e == "BAG_UPDATE_DELAYED" and R.settling then ns.Safe("restock", R.SettleSoon) end
        if e == "BAG_UPDATE_DELAYED" and R.paintPage then ns.Safe("restock", R.paintPage) end
        if e ~= "BAG_UPDATE_DELAYED" or (make and make:IsShown()) then ns.Safe("restock", R.PaintMake) end
        if open and open:IsShown() and #R.ToMake() == 0 then R.HideOpenPoisons() end
    end
end)

-- ---------------------------------------------------------------- its page in the settings
function ns.BuildRestockSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXRestockOptions", UIParent)
    page:Hide()
    page:SetSize(640, 400)
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Restock")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("Buys what you're short of at a vendor, up to the amount you keep")
    local y = -50
    local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, "Restock at vendors",
        "Talk to a vendor and WatchX buys what you're short of, once a visit")
    cb:SetScript("OnClick", function(self)
        db().restockOn = self:GetChecked() and true or false
        if db().restockOn and R.atVendor then R.shopped = false; ns.Safe("restock", R.Shop) end
    end)
    page.on = cb
    y = y - rowH
    local askCb, _, askH = ns.SwitchRow(page, L - 4, y + 2, "Ask first",
        "Shows what it will buy and the total first, then you click Buy. Off buys at once")
    askCb:SetScript("OnClick", function(self) db().restockAsk = self:GetChecked() and true or false end)
    page.ask = askCb
    y = y - askH
    -- Spend at most: gold a visit
    local function goMax(dv)
        local cur = tonumber(Opt("restockMax")) or 20
        local at = dv > 0 and cur or cur - 1   -- (5 at a time to 50, then 10 to 100, then 50)
        local step = at < 50 and 5 or at < 100 and 10 or 50
        db().restockMax = math.max(5, math.min(500, cur + dv * step))
        R.Paint()
    end
    local right, _, maxH, cy = ns.CtrlRow(page, L - 4, y + 2, "Spend at most", "5 to 500 gold a visit, default 20", 108)
    local st = ns.Stepper(page, goMax)
    st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
    local sv = st.val
    page.maxMinus, page.maxPlus, page.maxVal = st.minus, st.plus, sv
    y = y - maxH - 6
    local top = y

    -- the rows: drawn again on each change – a pool of them
    local rows, heads = {}, {}
    -- a row: its icon, name and what it's for under it on the left, how many you have, then the max to step on the
    -- right (ending where the switches do)
    local function Row(i)
        if rows[i] then return rows[i] end
        local r = CreateFrame("Frame", nil, page)
        r:SetSize(596, 40)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(22, 22)
        r.icon:SetPoint("LEFT", r, "LEFT", 4, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.name = r:CreateFontString(nil, "OVERLAY")
        r.name:SetFontObject(ns.FontObj("GameFontHighlight"))
        r.name:SetWidth(300); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
        r.use = r:CreateFontString(nil, "OVERLAY")
        r.use:SetFontObject(ns.FontObj("GameFontDisableSmall"))
        r.use:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3)
        r.use:SetWidth(300); r.use:SetJustifyH("LEFT"); r.use:SetWordWrap(false)
        local st = ns.Stepper(r, function(d) if r.go then r.go(d) end end)
        st:SetPoint("RIGHT", r, "RIGHT", 0, 0)
        r.step, r.minus, r.plus, r.val = st, st.minus, st.plus, st.val
        r.del = K.Button(r, "x", 24, 24, function() if r.remove then r.remove() end end)
        r.del:SetPoint("RIGHT", st, "LEFT", -8, 0)
        local dfs = r.del.GetFontString and r.del:GetFontString()
        if dfs then dfs:SetAlpha(0) end   -- (its text kept for a test or a macro: the cross shows)
        local x = ns.Icon(r.del, "close", 10, ns.C.muted, "OVERLAY")
        x:SetPoint("CENTER", r.del, "CENTER", 0, 0)
        r.have = r:CreateFontString(nil, "OVERLAY")
        r.have:SetFontObject(ns.FontObj("GameFontDisableSmall"))
        r.have:SetPoint("RIGHT", st, "LEFT", -44, 0)
        r.have:SetWidth(96); r.have:SetJustifyH("RIGHT"); r.have:SetWordWrap(false)
        r:EnableMouse(true)
        r:SetScript("OnEnter", function(self) if self.tip then K.Tip(self, unpack(self.tip)) end end)
        r:SetScript("OnLeave", GameTooltip_Hide)
        rows[i] = r
        return r
    end
    local function Head(k, text, hint)
        local h = heads[k]
        if not h then
            h = ns.SectionHead(page)
            h.hint = page:CreateFontString(nil, "OVERLAY")
            h.hint:SetFontObject(ns.FontObj("GameFontDisableSmall"))
            h.hint:SetPoint("LEFT", h, "RIGHT", 10, 0)
            h.max = page:CreateFontString(nil, "OVERLAY")   -- (over the numbers: a column's head)
            ns.Font(h.max, "semibold", 11)
            h.max.wxFont = true
            h.max:SetPoint("LEFT", h, "LEFT", 484, 0)
            h.max:SetWidth(108); h.max:SetJustifyH("CENTER")
            h.max:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
            h.max:SetText("MAX")
            heads[k] = h
        end
        h:SetText(text)
        h.hint:SetText(hint or "")
        return h
    end
    -- the drop box: an item from your bags or a vendor's window, dropped here – one of your own
    local drop = CreateFrame("Button", nil, page)
    drop:SetSize(300, 30)
    ns.Panel(drop, 6, ns.C.field, ns.C.fieldEdge)
    local dhl = ns.RoundBox(drop, 6, "HIGHLIGHT")
    dhl:Fill(1, 1, 1, 0.05)
    drop.text = drop:CreateFontString(nil, "OVERLAY")
    drop.text:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    drop.text:SetPoint("CENTER", drop, "CENTER", 9, 0)
    drop.text:SetText("Drop an item here to restock it too")
    local plus = ns.Icon(drop, "plus", 12, ns.C.muted, "OVERLAY")
    plus:SetPoint("RIGHT", drop.text, "LEFT", -8, 0)
    drop:SetScript("OnReceiveDrag", function() ns.Safe("restock", R.AddCursor) end)
    drop:SetScript("OnClick", function() if GetCursorInfo() then ns.Safe("restock", R.AddCursor) end end)
    drop:SetScript("OnEnter", function(self)
        K.Tip(self, "Your own items", "Drag an item here from your bags or a vendor's window. WatchX then buys it up to 20 in your bags. Change the amount in its row.",
            "Like arrows, bullets, food, drinks, bandages or vials")
    end)
    drop:SetScript("OnLeave", GameTooltip_Hide)
    page.drop = drop
    local note = page:CreateFontString(nil, "OVERLAY")
    note:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    note:SetWidth(588)
    note:SetJustifyH("LEFT")
    note:SetSpacing(3)

    local function Step(want) return want >= 20 and 5 or 1 end
    local function Acc(t)   -- (a few words in the look's accent)
        local A = ns.C.accent
        return ("|cff%02x%02x%02x"):format(math.floor(A[1] * 255), math.floor(A[2] * 255), math.floor(A[3] * 255)) .. t .. "|r"
    end
    local function Fit(r, two)   -- (a line under the name: 40 tall, none: 32)
        r.name:ClearAllPoints()
        if two then r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 36, -4) else r.name:SetPoint("LEFT", r, "LEFT", 36, 0) end
        r.use:SetShown(two)
        r:SetHeight(two and 40 or 32)
        return two and 40 or 32
    end
    local function Have(n, want)   -- green: at your max; orange: short of it
        local c = want <= 0 and "|cff999999" or (n >= want and "|cff40ff40" or "|cffff9933")
        return c .. "you have " .. n .. "|r"
    end
    function R.Paint()
        if not page:IsShown() then return end
        cb:SetChecked(Opt("restockOn") == true)
        askCb:SetChecked(Opt("restockAsk") ~= false)
        sv:SetText((tonumber(Opt("restockMax")) or 20) .. "g")
        local cls, n = Class(), 0
        y = top
        local h = Head("class", "YOUR REAGENTS", "Bought up to the max, never more. 0 buys none")
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        y = y - 20
        local all = R.Rows()
        local any = false
        for _, rw in ipairs(all) do
            if not rw.own then
                any = true
                n = n + 1
                local r = Row(n)
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, y)
                r.icon:SetTexture(R.IconOf(rw.id))
                r.name:SetText(rw.why and ("|cff999999" .. rw.name .. "|r") or rw.name)
                r.use:SetText(rw.use .. (rw.why and (", " .. rw.why) or ""))
                local rh = Fit(r, true)
                r.val:SetText(rw.why and ("|cff999999" .. rw.want .. "|r") or tostring(rw.want))   -- (not bought now: all grey)
                r.have:SetText(Have(R.Count(rw.id), rw.why and 0 or rw.want))
                r.go = function(d) R.SetWant(rw.id, R.Want(rw.id) + d * Step(math.max(R.Want(rw.id), rw.def or 0))); R.Paint() end
                r.remove = nil
                r.tip = nil
                r.del:Hide()
                r:Show()
                y = y - rh
            end
        end
        if not any then
            n = n + 1
            local r = Row(n)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, y)
            r.icon:SetTexture(nil)
            r.name:SetText("|cff999999None for your class|r")
            r.use:SetText("")
            r.val:SetText(""); r.have:SetText("")
            r.step:Hide(); r.del:Hide()
            r.go, r.tip = nil, nil
            r:Show()
            r.empty = true
            y = y - Fit(r, false)
        end
        y = y - 22
        h = Head("own", "YOUR OWN ITEMS", "Anything else a vendor sells")
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        y = y - 20
        for _, rw in ipairs(all) do
            if rw.own then
                n = n + 1
                local r = Row(n)
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, y)
                r.icon:SetTexture(R.IconOf(rw.id))
                r.name:SetText(rw.name)
                r.use:SetText("")
                local rh = Fit(r, false)
                r.val:SetText(tostring(rw.want))
                r.have:SetText(Have(R.Count(rw.id), rw.want))
                r.go = function(d) R.SetWant(rw.id, R.Want(rw.id) + d * Step(R.Want(rw.id))); R.Paint() end
                r.remove = function() R.RemoveOwn(rw.id); R.Paint() end
                r.tip = nil
                r.del:Show()
                r:Show()
                y = y - rh
            end
        end
        drop:ClearAllPoints(); drop:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 4)
        y = y - 40
        local rogue = cls == "ROGUE"
        if heads.poison then heads.poison:SetShown(rogue); heads.poison.hint:SetShown(rogue); heads.poison.max:SetShown(rogue) end
        if page.poisonOn then page.poisonOn:SetShown(rogue); page.poisonOn.nameFS:SetShown(rogue); if page.poisonOn.nameFS.hint then page.poisonOn.nameFS.hint:SetShown(rogue) end end
        if rogue then
            y = y - 14
            h = Head("poison", "POISONS", "Bought ready-made, or made from their reagents")
            h:ClearAllPoints(); h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
            y = y - 20
            if not page.poisonOn then
                local sw, _, swH = ns.SwitchRow(page, L - 4, y + 2, "Your poisons too",
                    "Buys them or their reagents. Then click Make your poisons by the vendor's window")
                page.poisonOn, page.poisonH = sw, swH
                sw:SetScript("OnClick", function(self) db().restockPoisons = self:GetChecked() and true or false; R.Paint() end)
            end
            -- (the row moves with the lists above it: the switch on the right, its name and hint on the left)
            page.poisonOn:ClearAllPoints(); page.poisonOn:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4 + 560, y + 2 - 4)
            page.poisonOn.nameFS:ClearAllPoints(); page.poisonOn.nameFS:SetPoint("TOPLEFT", page, "TOPLEFT", L, y + 2 - 3)
            page.poisonOn:SetChecked(Opt("restockPoisons") ~= false)
            y = y - page.poisonH
            local mine = R.Recipes()
            for _, p in ipairs(R.POISONS) do
                local kind = p[1]
                local rc = mine[kind]
                n = n + 1
                local r = Row(n)
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, y)
                r.icon:SetTexture(rc and rc.icon or ("Interface\\Icons\\" .. (R.POISON_ICON[kind] or "INV_Misc_QuestionMark")))
                r.name:SetText(rc and rc.name or ("|cff999999" .. kind .. "|r"))   -- (the rank it's made with)
                local t = {}
                for _, g in ipairs(rc and rc.need or {}) do t[#t + 1] = g.per .. " " .. tostring(g.name) end
                r.use:SetText(rc and ((rc.lvl and rc.lvl > 1 and ("level " .. rc.lvl .. ", ") or "") .. table.concat(t, ", ")) or "Ready-made, or open your Poisons")
                local rh = Fit(r, true)
                r.tip = rc and { rc.name, "The best rank of " .. kind .. " you've learnt" .. (rc.lvl and rc.lvl > 1 and (", for level " .. rc.lvl) or "") .. ".",
                    "Each one takes " .. table.concat(t, ", ") .. ".",
                    "|cff999999Learnt a new rank? Open your Poisons once and WatchX makes that one from then on.|r" }
                    or { kind, "Where a vendor sells it ready-made, WatchX buys the best for your level.",
                        "To make it yourself, open your Poisons once from your spellbook. WatchX reads the ranks you've learnt and makes your best." }
                r.val:SetText(tostring(R.PoisonWant(kind)))
                r.have:SetText(rc and Have(R.Count(rc.out), R.PoisonWant(kind)) or "")
                r.go = function(d) R.SetPoisonWant(kind, R.PoisonWant(kind) + d * Step(R.PoisonWant(kind))); R.Paint() end
                r.remove = nil
                r.del:Hide()
                r:Show()
                y = y - rh
            end
        end
        for i = 1, n do local r = rows[i]; if not r.empty then r.step:SetShown(r.go ~= nil) end; r.empty = nil end
        for i = n + 1, #rows do rows[i]:Hide() end
        y = y - 10
        note:ClearAllPoints(); note:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        note:SetText(Acc("At a vendor") .. " WatchX buys what you're short of that it sells, up to your max and never more. With Ask first on, "
            .. "you see the list and the total and click Buy. It buys a stack at a time and tells you what it bought. Once a visit, "
            .. "or type " .. Acc("/wx restock now") .. " there to go again.\nGrey ones aren't for your level yet, or a better one is bought instead."
            .. (rogue and ("\n" .. Acc("Your poisons") .. " are read each time you open your Poisons, and WatchX makes your best rank of each, the one named "
                .. "in the list. At a vendor it buys their reagents. Then " .. Acc("Make your poisons") .. " under the vendor's window opens your Poisons, "
                .. "and " .. Acc("Make") .. " there makes each kind.") or ""))
        y = y - (rogue and 110 or 70)
        page.contentH = -y + 20
        if ns.PageCards then ns.PageCards(page) end   -- (the rows moved: the cards with them)
    end
    R.paintPage = function() if page:IsShown() then R.Paint() end end
    page:SetScript("OnShow", function() ns.Safe("restock", R.Paint) end)
    ns.AddTab("restock", page, true)
end
