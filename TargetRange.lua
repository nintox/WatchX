-- WatchX – Range to your target (an enemy player or a mob), in a small box you place where you like (Unlock bars):
--   in melee or not, about how many yards, whether your spells reach it (a hunter: the dead zone too).
-- Melee: the game's own swing range (C_SwingTimer). Yards: addons can't read the distance, so your own harmful spells
-- tell it – each with its range, the ones that reach and the ones that don't put it between two numbers ("8–20 yd").
-- Looked at 5 times a second while you have such a target (a timer – nothing each frame), gone when you don't.

local _, ns = ...
local K = ns.Kit
local Backdrop, Button, ClampScale, EDGE, FlatButton = K.Backdrop, K.PanelButton, K.ClampScale, K.EDGE, K.Button
local LoadPoint, MakeLabel, Pct, Rescale, SavePoint = K.LoadPoint, K.MakeLabel, K.Pct, K.Rescale, K.SavePoint
local db = function() return ns.db end

local fr, ticker, ranges, shown, label
local rescan   -- your spells changed in a fight: read again when it ends
local Plain = ns.Plain   -- (a hidden value -> nil)
local function On() return db() and db().plateRange ~= false end
local function Info(id)
    local get = C_Spell and C_Spell.GetSpellInfo
    if get then
        local ok, t = pcall(get, id)
        if ok and type(t) == "table" then return Plain(t.name), tonumber(Plain(t.maxRange)), tonumber(Plain(t.minRange)) end
    end
    if GetSpellInfo then
        local ok, n, _, _, _, minR, maxR = pcall(GetSpellInfo, id)
        if ok then return Plain(n), tonumber(Plain(maxR)), tonumber(Plain(minR)) end
    end
end
local function Harmful(id, name)
    local ok, v
    if C_Spell and C_Spell.IsSpellHarmful then ok, v = pcall(C_Spell.IsSpellHarmful, id)
    elseif IsHarmfulSpell and name then ok, v = pcall(IsHarmfulSpell, name)
    else return false end
    v = ok and Plain(v)
    return v == true or v == 1
end
-- your spells (the spellbook: the new way, else the old)
local function SpellIDs()
    local out = {}
    local SB = C_SpellBook
    if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        local SPELL = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
        local okN, lines = pcall(SB.GetNumSpellBookSkillLines)
        for l = 1, okN and tonumber(lines) or 0 do
            local okL, li = pcall(SB.GetSpellBookSkillLineInfo, l)
            if okL and type(li) == "table" then
                local off, n = tonumber(li.itemIndexOffset) or 0, tonumber(li.numSpellBookItems) or 0
                for i = off + 1, off + n do
                    local okI, it = pcall(SB.GetSpellBookItemInfo, i, bank)
                    if okI and type(it) == "table" and it.spellID and not it.isPassive
                            and (not SPELL or it.itemType == nil or it.itemType == SPELL) then
                        out[#out + 1] = it.spellID
                    end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        local okT, tabs = pcall(GetNumSpellTabs)
        for t = 1, okT and tonumber(tabs) or 0 do
            local _, _, off, n = GetSpellTabInfo(t)
            for i = (off or 0) + 1, (off or 0) + (n or 0) do
                local kind, id = GetSpellBookItemInfo(i, "spell")
                if kind == "SPELL" and id then out[#out + 1] = id end
            end
        end
    end
    return out
end
local function Helpful(id, name)
    local ok, v
    if C_Spell and C_Spell.IsSpellHelpful then ok, v = pcall(C_Spell.IsSpellHelpful, id)
    elseif IsHelpfulSpell and name then ok, v = pcall(IsHelpfulSpell, name)
    else return false end
    v = ok and Plain(v)
    return v == true or v == 1
end
-- your spells by range, shortest first: harmful ones for an enemy, helpful ones for a friend. Each range asks all
-- its spells: one may not work on that target at all (Polymorph on an undead or an elemental – the game says
-- "out of range" for it: seen in game, "out of range" with the mob clearly in reach), so any one that reaches says
-- it's in range; out of range only if every one that answers says so.
local helps
local function Scan()
    ranges, helps = {}, {}
    local seen, seenH = {}, {}
    for _, id in ipairs(SpellIDs()) do
        local name, maxR, minR = Info(id)
        if name and maxR and maxR > 0 and maxR <= 100 then
            local k = math.floor(maxR + 0.5) .. ":" .. math.floor((minR or 0) + 0.5)
            local list, byKey = nil, nil
            if Harmful(id, name) then list, byKey = ranges, seen
            elseif Helpful(id, name) then list, byKey = helps, seenH end
            if list then
                local r = byKey[k]
                if not r then
                    r = { id = id, name = name, max = maxR, min = minR or 0, all = {} }
                    byKey[k] = r
                    list[#list + 1] = r
                end
                -- (each spell once: its ranks reach as far, and the same targets – asked 5 times a second)
                local dup = false
                for _, sp in ipairs(r.all) do if sp.name == name then dup = true break end end
                if not dup then r.all[#r.all + 1] = { id = id, name = name } end
            end
        end
    end
    table.sort(ranges, function(a, b) return a.max < b.max end)
    table.sort(helps, function(a, b) return a.max < b.max end)
end
local function Friendly() return Plain(UnitCanAttack("player", "target")) ~= true end
ns.RangeSpells = function() if not ranges then Scan() end return ranges end   -- (tests)
local function InRangeOne(id, name)
    local ok, v
    if C_Spell and C_Spell.IsSpellInRange then ok, v = pcall(C_Spell.IsSpellInRange, id, "target")
    elseif IsSpellInRange then ok, v = pcall(IsSpellInRange, name, "target") end
    v = ok and Plain(v)
    if v == true or v == 1 then return true elseif v == false or v == 0 then return false end
    return nil
end
-- (a range: any of its spells reaching – yes; every one that answers saying no – no; none answering – not known)
local function InRange(r)
    if not r.all then return InRangeOne(r.id, r.name) end
    local no = false
    for _, sp in ipairs(r.all) do
        local v = InRangeOne(sp.id, sp.name)
        if v == true then return true elseif v == false then no = true end
    end
    if no then return false end
    return nil
end
-- Item checks: the game answers "is your target within this item's reach?" for any item it knows – none carried,
-- none used. Items with a use on a target, each its reach as the game has it (read from the item's spell – no yards
-- written down here), add their steps to your spells' – the same for every class. Your enemies only (the game
-- allows it in a fight for them, not for friends). One the game hasn't loaded: asked for once, its step there
-- when it comes; one it doesn't have: left out.
ns.RANGE_ITEMS = { 835, 1191, 2091, 4388, 4941, 7734, 10645, 10716, 18640, 18904,   -- (in the game from the start)
    37727, 63427, 34368, 33278, 32321, 33069, 24268, 41509, 24269, 28767, 23836, 32825, 37887, 35278, 33119 }
local itemBands, itemWait = nil, {}   -- the items by reach; item -> true (asked for) / false (came, or never will)
local function ItemBands()
    if itemBands then return itemBands end
    local C = C_Item
    itemBands = {}
    if not ((C and C.IsItemInRange) or IsItemInRange) then return itemBands end
    local byMax = {}
    for _, id in ipairs(ns.RANGE_ITEMS) do
        local cached = true
        if C and C.IsItemDataCachedByID then local ok, v = pcall(C.IsItemDataCachedByID, id); cached = ok and Plain(v) == true end
        if not cached then
            if itemWait[id] == nil and C and C.RequestLoadItemDataByID then itemWait[id] = true; pcall(C.RequestLoadItemDataByID, id) end
        else
            local f = (C and C.GetItemSpell) or GetItemSpell
            local sid
            if f then local ok, _, v = pcall(f, id); sid = ok and tonumber(Plain(v)) or nil end
            local nm, maxR, minR
            if sid then nm, maxR, minR = Info(sid) end
            if maxR and maxR > 0 and maxR <= 100 and (minR or 0) == 0 then
                local k = math.floor(maxR + 0.5)
                local b = byMax[k]
                if not b then b = { max = maxR, items = {}, at = 1 }; byMax[k] = b; itemBands[#itemBands + 1] = b end
                b.items[#b.items + 1] = id
            end
        end
    end
    table.sort(itemBands, function(a, b) return a.max < b.max end)
    return itemBands
end
ns.RangeItemBands = function() return ItemBands() end   -- (tests)
-- Farther off than about this many yards? An item of about that reach asked of the unit (a nameplate's too): true
-- (beyond it), false (within), nil (the game can't say).
function ns.UnitBeyond(unit, yards)
    local f = (C_Item and C_Item.IsItemInRange) or IsItemInRange
    if not (f and type(unit) == "string") then return nil end
    local best
    for _, b in ipairs(ItemBands()) do
        if math.abs(b.max - yards) <= 5 and (not best or math.abs(b.max - yards) < math.abs(best.max - yards)) then best = b end
    end
    if not best then return nil end
    for _, id in ipairs(best.items) do
        local ok, v = pcall(f, id, unit)
        if ok then v = Plain(v) else v = nil end   -- (false kept: beyond it)
        if v == true or v == 1 then return false elseif v == false or v == 0 then return true end
    end
    return nil
end
function ns.RangeItemLoaded(id)   -- (the game loaded one asked for: the steps made again)
    id = tonumber(id)
    if id and itemWait[id] then itemWait[id] = false; itemBands = nil end
end
-- one reach's answer: true, false, nil (that item can't say for this target – another of the same reach next time)
local function ItemIn(b)
    local f = (C_Item and C_Item.IsItemInRange) or IsItemInRange
    local id = b.items[b.at] or b.items[1]
    local ok, v = pcall(f, id, "target")
    if ok then v = Plain(v) else v = nil end
    if v == true or v == 1 then return true elseif v == false or v == 0 then return false end
    if #b.items > 1 then b.at = b.at % #b.items + 1 end
    return nil
end
local checking
local swingRange = {}   -- what the game's PLAYER_SWING_RANGE_UPDATE said (main hand)
local ATTACK = { id = 6603, name = "Attack", max = 5, min = 0 }
-- in melee range? The game's swing range (asked, or what its event said), else a melee spell of yours, else
-- Auto Attack's own range
local function Swinging()   -- your weapon swung at this target just now (the game swings only in reach)
    local w = ns.meleeSwing
    if not (w and GetTime() - w.at <= w.dur + 0.5) then return false end
    local g = UnitGUID and Plain(UnitGUID("target"))
    return not (g and w.guid and g ~= w.guid)
end
local function Attacking()   -- auto attack on (or your weapon swung just now)
    local f = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
    if type(f) == "function" then
        local ok, v = pcall(f, 6603)
        v = ok and Plain(v)
        if v == true or v == 1 then return true end
    end
    return Swinging()
end
local function Melee()
    local S = C_SwingTimer
    if Swinging() then return true end
    -- (the game's swing range only follows you while you attack: when you don't, its "no" means nothing)
    local attacking = Attacking()
    if S and S.IsTargetWithinSwingRange then
        if not checking and S.EnableRangeCheck then
            checking = true
            for t = 0, 2 do pcall(S.EnableRangeCheck, t, true) end
        end
        local ok, v = pcall(S.IsTargetWithinSwingRange, 0)
        v = ok and Plain(v)
        if v == true or (v == false and attacking) then return v end
    end
    if (swingRange[0] == true or (swingRange[0] == false and attacking)) then return swingRange[0] end
    for _, r in ipairs(ranges or {}) do
        if r.max <= 5 and r.min == 0 then return InRange(r) end
    end
    return InRange(ATTACK)
end
function ns.SwingRangeEvent(...)   -- (the payload's not documented: a number is the hand, a true/false the answer)
    local kind, val = 0, nil
    for i = 1, select("#", ...) do
        local v = Plain((select(i, ...)))
        if type(v) == "number" then kind = v elseif type(v) == "boolean" then val = v end
    end
    swingRange[kind] = val
    ns.lastSwingRangeEvent = { ... }
end
-- within about 10 yards? (the game's duel distance; not asked again if it ever contradicts your weapon)
local distLies
local function Near(i)
    if (distLies and not i) or type(CheckInteractDistance) ~= "function" then return nil end
    -- not in a fight: the game shuts CheckInteractDistance off for addons then, and every ask is an
    -- ADDON_ACTION_BLOCKED (seen as "UNKNOWN()" – called through pcall – several a second)
    if InCombatLockdown and InCombatLockdown() then return nil end
    local ok, v = pcall(CheckInteractDistance, "target", i or 3)
    v = ok and Plain(v)
    if v == true or v == 1 then return true elseif v == false or v == 0 then return false end
    return nil
end
-- in melee?, at least lo, at most hi yards (nil: not known), and a spell of yours that reaches
ns.RangeMelee = function() if not ranges then Scan() end return Melee() end
-- a friend in your group: the game tells the distance itself
local function Exact()
    if type(UnitDistanceSquared) ~= "function" then return nil end
    local ok, d, checked = pcall(UnitDistanceSquared, "target")
    d, checked = ok and tonumber(Plain(d)), ok and Plain(checked)
    if d and d >= 0 and checked == true then return math.sqrt(d) end
end
local saidReach = {}   -- (one table, emptied for each look: this runs 5 times a second)
function ns.MeasureRange()
    if not ranges then Scan() end
    local friend = Friendly()
    local melee
    if not friend then melee = Melee() end
    if melee == true then   -- (in reach of your weapon: that's the answer – your spells and items not asked)
        if not distLies and Near() == false then distLies = true end
        return true, 0, 5, nil
    end
    local lo, hi, reach = 0, nil, nil
    if melee == false then lo = 5 end
    if friend then
        for _, r in ipairs(helps) do
            local v = InRange(r)
            if v == true then
                hi = hi and math.min(hi, r.max) or r.max
                if not reach or r.max > reach.max then reach = r end
            elseif v == false and r.min == 0 then
                lo = math.max(lo, r.max)
            end
        end
        for _, nd in ipairs({ { 3, 10 }, { 4, 28 } }) do   -- duel distance ~10 yd, follow ~28 yd
            local v = Near(nd[1])
            if v == true and (not hi or hi > nd[2]) then hi = nd[2]
            elseif v == false then lo = math.max(lo, nd[2]) end
        end
        if hi and lo > hi then lo = hi end
        local e = Exact()
        if e then lo, hi = e, e end
        return nil, lo, hi, reach, true
    end
    local said = saidReach   -- (a reach your spells answered: no item asked for it)
    for k in pairs(said) do said[k] = nil end
    for _, r in ipairs(ranges) do
        local v = InRange(r)
        if v == true then
            if r.min > 0 then lo = math.max(lo, r.min) end
            hi = hi and math.min(hi, r.max) or r.max
            if not reach or r.max > reach.max then reach = r end
        elseif v == false and r.min == 0 then
            lo = math.max(lo, r.max)
        end
        if v ~= nil and r.min == 0 then said[math.floor(r.max + 0.5)] = true end
    end
    -- the items' steps between them (an enemy only; one that disagrees with your spells left out)
    if Plain(UnitCanAttack("player", "target")) == true then
        for _, b in ipairs(ItemBands()) do
            if not said[math.floor(b.max + 0.5)] then
                local v = ItemIn(b)
                if v == true and b.max >= lo then hi = hi and math.min(hi, b.max) or b.max
                elseif v == false and (not hi or b.max < hi) then lo = math.max(lo, b.max) end
            end
        end
    end
    local near = Near()
    if near == true and melee == false and lo >= 10 then distLies = true; near = nil end
    if near == true and (not hi or hi > 10) then hi = 10
    elseif near == false then
        if melee == true then distLies = true else lo = math.max(lo, 10) end
    end
    -- about 28 yards (the follow distance) too – out of a fight, like the 10: "20–28" or "28–30", not just "> 20"
    if not distLies and near ~= true then
        local far = Near(4)
        if far == true and (not hi or hi > 28) and lo < 28 then hi = 28
        elseif far == false and (not hi or hi > 28) then lo = math.max(lo, 28) end
    end
    if melee == true then lo, hi = 0, 5 end   -- (in reach of your weapon: that's the answer)
    if hi and lo > hi then lo = hi end
    return melee, lo, hi, reach
end
local function Whole(v) return tostring(math.floor(v + 0.5)) end   -- (Yards' own: not made again for each look)
local function Yards(lo, hi)
    if hi and lo == hi then return Whole(lo) .. " yd" end
    if hi and lo > 0 then return Whole(lo) .. "–" .. Whole(hi) .. " yd" end
    if hi then return "≤ " .. Whole(hi) .. " yd" end   -- (how near isn't known: in a fight the game only tells your spells' reach)
    if lo > 0 then return "> " .. Whole(lo) .. " yd" end
    return ""
end
local GREEN, GOLD, RED, GREY = "|cff40ff40", "|cffffd100", "|cffff5050", "|cffdddddd"
-- a hunter: do your shots reach – Auto Shot, else a shot with a least range (Arcane Shot …): true, false, nil (not
-- a hunter, or the game won't say). Not Hunter's Mark's 100 yards: in range is where you can shoot.
function ns.RangeShot()
    local okC, _, c = pcall(UnitClass, "player")
    if not okC or Plain(c) ~= "HUNTER" then return nil end
    local v = InRangeOne(75, "Auto Shot")
    if v ~= nil then return v end
    for _, r in ipairs(ranges or {}) do
        if r.min > 0 then local w = InRange(r) if w ~= nil then return w end end
    end
    return nil
end
-- your target hit you just now (a melee swing at you – it's on you)
local function OnYou()
    local h = ns.hitByTarget
    if not h or GetTime() - h.at > 3 then return false end
    local g = UnitGUID and Plain(UnitGUID("target"))
    return not (g and h.guid and g ~= h.guid)
end
-- your reach: "Melee  0–5 yd" / "In range  8–20 yd" / "Dead zone  5–8 yd" / "Out of range  > 30 yd"
function ns.RangeText()
    local melee, lo, hi, reach, friend = ns.MeasureRange()
    local y = db().rangeYards ~= false and Yards(lo, hi) or ""
    if friend then   -- a friend: can your heals and buffs reach them
        if reach and (not hi or hi <= reach.max) then return GOLD .. "In range|r  " .. GREY .. y .. "|r", nil, lo, hi end
        if #helps > 0 and lo > 0 then return RED .. "Out of range|r  " .. GREY .. y .. "|r", nil, lo, hi end
        if y ~= "" then return GOLD .. "Distance|r  " .. GREY .. y .. "|r", nil, lo, hi end
        return nil
    end
    if melee == true then return GREEN .. "Melee|r  " .. GREY .. (db().rangeYards ~= false and "0–5 yd" or "") .. "|r", melee, lo, hi end
    -- a hunter: in range where you can shoot; not, but close (within your shots' 35 yards, or it's hitting you):
    -- the dead zone – too close to shoot, too far to hit
    local shot = ns.RangeShot()
    if shot == true then return GOLD .. "In range|r  " .. GREY .. y .. "|r", melee, lo, hi end
    if shot == false then
        if lo < 8 and ((hi and hi <= 35) or OnYou()) then return RED .. "Dead zone|r  " .. GREY .. y .. "|r", melee, lo, hi end
        return RED .. "Out of range|r  " .. GREY .. y .. "|r", melee, lo, hi
    end
    if reach then return GOLD .. "In range|r  " .. GREY .. y .. "|r", melee, lo, hi end
    if lo > 0 then return RED .. "Out of range|r  " .. GREY .. y .. "|r", melee, lo, hi end
    return nil, melee, lo, hi
end
local NOTHIT = { HEAL = true, ENERGIZE = true }
function ns.RangeHit(unit, action, _, _, school)
    -- (only a hunter's dead zone asks whether your target is on you)
    if ns.rangeHunter == nil then local ok, _, c = pcall(UnitClass, "player"); ns.rangeHunter = ok and Plain(c) == "HUNTER" end
    if not ns.rangeHunter or Plain(unit) ~= "player" then return end
    action, school = Plain(action), Plain(school)
    if NOTHIT[action] or (school and school ~= 1) then return end   -- (a weapon: physical)
    local ok, me = pcall(UnitIsUnit, "targettarget", "player")
    if not (ok and Plain(me)) then return end
    ns.hitByTarget = { at = GetTime(), guid = UnitGUID and Plain(UnitGUID("target")) }
end
local function Title()
    return "|cffffd100Range|r · " .. (fr.attached and "on the target frame (drag: put it elsewhere)" or "drag to move")
        .. " · wheel: size (" .. Pct(fr:GetScale()) .. ")"
end
-- the target frame's bars as you see them: its health bar's frame reaches past its art (the game masks the rest
-- off) – the name bar and the health show this many of its units in from each side (measured in game)
ns.RANGE_BAR_INSET = 3.5
-- where it sits: flush on top of the target frame (as wide as its name bar), or where you put it
function ns.RangePlace()
    if not fr then return end
    -- (the target frame's place can be a secret number now and then – a target the game hides it for: a number
    -- or nothing, and nothing to go on: left where it is)
    local function N(v) v = Plain(v) return type(v) == "number" and v or nil end
    local function Get(o, m) return o and o[m] and N(o[m](o)) end
    local tf = db().rangeAttach == true and _G.TargetFrame
    if tf then
        -- as wide as its bars, and above the name bar (Forever's own: measured from where the name sits)
        local hb = tf.healthbar or _G.TargetFrameHealthBar
        local nudge = tonumber(db().rangeNudge) or 0
        -- measured, then placed on the screen at that spot – not anchored to it: the target frame is protected,
        -- and a frame hanging on it gets blocked by the game in a fight (seen: ADDON_ACTION_BLOCKED 5 a second)
        local es = N(fr:GetEffectiveScale()) or 1
        local hes = Get(hb, "GetEffectiveScale")
        local hbTop, hbL, hbR = Get(hb, "GetTop"), Get(hb, "GetLeft"), Get(hb, "GetRight")
        if hes and hbTop and hbL and hbR then
            local name = tf.name or _G.TargetFrameTextureFrameName
            local nTop = Get(name, "GetTop")
            local nes = nTop and Get(name, "GetEffectiveScale")
            local up   -- screen pixels above the bar's top: the name's top and the rest of its bar's edge
            if nTop and nes and nTop * nes > hbTop * hes then up = nTop * nes - hbTop * hes + 9 * es
            else up = (Get(hb, "GetHeight") or 12) * hes + 12 * es end   -- (not laid out yet: a bar's height up)
            -- the bars' edges on the screen; the block's colour (2 in from its own edge) right over them, side
            -- to side – Classic's edge just round them
            local inset = ns.RANGE_BAR_INSET
            local inL, inR = (hbL + inset) * hes, (hbR - inset) * hes
            if inR - inL < 40 * es then inL, inR = hbL * hes, hbR * hes end   -- (a bar too small for it: its own edges)
            local x, y = inL - 2 * es, hbTop * hes + up + nudge * es
            fr:ClearAllPoints()
            fr:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / es, y / es)
            fr:SetWidth((inR - inL + 4 * es) / es)
            -- kept, by the target frame's own corner: for a target the game hides its bars' place for, the same spot
            local tl, tt, tes = Get(tf, "GetLeft"), Get(tf, "GetTop"), Get(tf, "GetEffectiveScale")
            if tl and tt and tes then
                db().rangeFit = { x / tes - tl, (y - nudge * es) / tes - tt, (inR - inL + 4 * es) / tes }
            end
        else
            local tl, tt, tr, tes = Get(tf, "GetLeft"), Get(tf, "GetTop"), Get(tf, "GetRight"), Get(tf, "GetEffectiveScale")
            local fit = type(db().rangeFit) == "table" and db().rangeFit or nil
            if fit and tl and tt and tes and tonumber(fit[1]) and tonumber(fit[2]) and tonumber(fit[3]) then
                fr:ClearAllPoints()
                fr:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", (tl + fit[1]) * tes / es, ((tt + fit[2]) * tes + nudge * es) / es)
                fr:SetWidth(fit[3] * tes / es)
            elseif tl and tt and tr and tes then
                fr:ClearAllPoints()
                fr:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", tl * tes / es, tt * tes / es + nudge)
                fr:SetWidth((tr - tl) * tes / es)
            elseif not (fr.attached and fr:GetNumPoints() > 0) then
                fr:ClearAllPoints()
                LoadPoint(fr, "rangePoint", { "CENTER", "CENTER", 0, -120 })   -- (not laid out: where you put it)
            end   -- (secret now: where it was put last)
        end
        fr.attached = true
    else
        fr.attached = nil
        fr:ClearAllPoints()
        LoadPoint(fr, "rangePoint", { "CENTER", "CENTER", 0, -120 })
    end
    shown = nil   -- (its width may be new: the words fitted to it again)
end
function ns.SetRangeAttach(on)
    db().rangeAttach = on and true or false
    if fr then shown = nil; ns.RangePlace() end
    if ns.UpdateRange then ns.Safe("range", ns.UpdateRange) end
end
-- its look: Block (a block in your reach's colour – MELEE RANGE, IN RANGE, DEAD ZONE, OUT OF RANGE – and the yards,
-- big on it; theirs in a dark strip under it) or Classic (WatchX's frame round two lines); the frame (gold like
-- WatchX's others, thin, none – Classic's) and how dark the background is
function ns.RangeBlock() return db().rangeLook ~= "classic" end
-- Yards only (rangeLook "words"): no block, no word – the yards alone, big, in your reach's colour, lighter
function ns.RangeWords() return db().rangeLook == "words" end
local function FrameStyle()
    local f = db().rangeFrame
    return (f == "thin" or f == "none") and f or "gold"
end
function ns.RangeLook()
    if not fr then return end
    local block = ns.RangeBlock()
    local style, bg = block and "none" or FrameStyle(), tonumber(db().rangeBg) or 0.85
    local edge = style ~= "none" and "Interface\\Tooltips\\UI-Tooltip-Border" or nil
    local inset = style == "gold" and 3 or style == "thin" and 2 or 0
    if Backdrop(fr, { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = edge, edgeSize = style == "gold" and 12 or 8,
            insets = { left = inset, right = inset, top = inset, bottom = inset } }) then
        if block then fr:SetBackdropColor(0, 0, 0, math.max(0, math.min(1, bg)))
        else fr:SetBackdropColor(0.06, 0.05, 0.04, math.max(0, math.min(1, bg))) end
        if edge then fr:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], style == "gold" and 1 or 0.9) end
    end
    fr:SetScale(ClampScale(db().rangeScale))
    shown = nil
end
local function Build()
    fr = CreateFrame("Frame", "WatchXRange", UIParent)
    fr:SetSize(170, 38)
    fr:SetFrameStrata("MEDIUM")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(ClampScale(db().rangeScale))
    ns.RangePlace()
    fr.you = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fr.you:SetPoint("TOP", fr, "TOP", 0, -7)
    -- the Block look's: the block in your reach's colour, its words big on it
    fr.fill = fr:CreateTexture(nil, "ARTWORK")
    fr.fill:SetPoint("TOPLEFT", fr, "TOPLEFT", 2, -2); fr.fill:SetPoint("TOPRIGHT", fr, "TOPRIGHT", -2, -2)
    fr.fill:SetHeight(28)
    fr.fill:Hide()
    fr.big = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    fr.big:SetPoint("CENTER", fr.fill, "CENTER", 0, 0)
    do local file = fr.big:GetFont(); if file then fr.big:SetFont(file, 15, "OUTLINE") end end
    fr.big:SetWordWrap(false)
    fr.big:Hide()
    fr:RegisterForDrag("LeftButton")
    ns.MoveHover(fr)
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        SavePoint(self, "rangePoint")
        if db().rangeAttach == true then   -- dragged off the target frame: it stays where you put it
            db().rangeAttach = false
            self.attached = nil
            if label then label:Set(self, Title()) end
        end
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, "rangeScale", delta)
        SavePoint(self, "rangePoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)
    fr:Hide()
    ns.RangeLook()
end
-- your reach's line in its parts: its colour, its word ("In range") and the yards ("8–20 yd")
function ns.RangeParts(you)
    if type(you) ~= "string" then return nil end
    local col, word, rest = you:match("^|c(%x%x%x%x%x%x%x%x)(.-)|r%s*(.*)$")
    if not col then return nil end
    local y = rest:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    return col, word, (y:match("^%s*(.-)%s*$"))
end
-- the block's colour by your reach: blue in melee, green in range (cast or shoot), red in a hunter's dead zone (too
-- close to shoot, too far to hit), grey out of range
ns.RANGE_BLOCK = { ["Melee"] = { "MELEE RANGE", 0.13, 0.40, 0.85 }, ["In range"] = { "IN RANGE", 0.09, 0.58, 0.15 },
    ["Dead zone"] = { "DEAD ZONE", 0.74, 0.09, 0.09 }, ["Out of range"] = { "OUT OF RANGE", 0.30, 0.30, 0.30 },
    ["Distance"] = { "DISTANCE", 0.30, 0.30, 0.30 } }
-- the Words look's colours: the block's, lighter (dark green on grass, red on a dark cave: still read)
ns.RANGE_WORDS = { ["Melee"] = { 0.40, 0.65, 1 }, ["In range"] = { 0.35, 0.95, 0.40 }, ["Dead zone"] = { 1, 0.32, 0.30 },
    ["Out of range"] = { 0.72, 0.72, 0.72 }, ["Distance"] = { 0.72, 0.72, 0.72 } }
-- a text no wider than its room: its size made smaller till it fits (on the target frame the box is as wide as
-- its name bar – "IN RANGE  28–30 yd" ran out over its sides)
local function FitText(fs, base, room)
    local file, _, flags = fs:GetFont()
    if not file then return end
    fs:SetFont(file, base, flags)
    local w = fs:GetStringWidth() or 0
    if room and w > room and w > 0 then fs:SetFont(file, math.max(8, math.floor(base * room / w)), flags) end
end
ns.RangeFitText = FitText   -- (tests)
local function Paint(you)
    if not fr then Build() end
    local block = ns.RangeBlock()
    local words = block and ns.RangeWords()
    local key = (block and "b|" or "") .. (words and "w|" or "") .. tostring(you)
    if shown == key then return end
    shown = key
    fr.you:SetText(you or (GREY .. "–|r"))   -- (Block: kept, hidden – the same words)
    fr.you:SetShown(not block)
    fr.fill:SetShown(block and not words); fr.big:SetShown(block)
    if not block then
        local w = fr.you:GetStringWidth() or 0
        if fr.attached then fr:SetHeight(24)   -- (on the target frame: as wide as its name bar)
        else fr:SetSize(math.max(120, w + 24), 24) end
        return
    end
    local _, word, yards = ns.RangeParts(you)
    local b = ns.RANGE_BLOCK[word or ""] or { (word or "–"):upper(), 0.30, 0.30, 0.30 }
    fr.fill:SetColorTexture(b[2], b[3], b[4], 1)
    local yd = (yards and yards ~= "") and ("  |cffe6e6e6" .. yards .. "|r") or ""
    if words then   -- (no block: only the yards, in your reach's colour – the colour says it; no yards: the word)
        local t = ns.RANGE_WORDS[word or ""] or { 0.75, 0.75, 0.75 }
        local hex = ("|cff%02x%02x%02x"):format(math.floor(t[1] * 255), math.floor(t[2] * 255), math.floor(t[3] * 255))
        fr.big:SetText(hex .. ((yards and yards ~= "") and yards or b[1]) .. "|r")
    else
        fr.big:SetText(b[1] .. yd)
    end
    -- on the target frame: its width is the name bar's – the words made smaller to fit; else the box fits them
    local room = fr.attached and math.max(20, (fr:GetWidth() or 200) - 14) or nil
    FitText(fr.big, 15, room)
    local w = fr.big:GetStringWidth() or 0
    if fr.attached then fr:SetHeight(32)
    else fr:SetSize(math.max(200, w + 30), 32) end
end
local function Stop()
    if ticker then ticker:Cancel(); ticker = nil end
    if fr and not ns.IsMoving() then fr:Hide() end
    shown = nil
end
local function HasTarget()
    if not On() then return false end
    if Plain(UnitExists("target")) ~= true then return false end
    if Plain(UnitCanAttack("player", "target")) == true then return Plain(UnitIsDeadOrGhost("target")) ~= true end
    -- a friendly player (alive or dead – how far to heal or res them), not yourself
    if db().rangeFriends == false then return false end
    local okS, me = pcall(UnitIsUnit, "target", "player")
    return Plain(UnitIsPlayer("target")) == true and not (okS and Plain(me) == true)
end
local demo, preview
local function Example()
    Paint(GREEN .. "Melee|r  " .. GREY .. (db().rangeYards ~= false and "0–5 yd" or "") .. "|r")
end
local function Update()
    if ns.IsMoving() or demo then return end
    if not HasTarget() then
        if preview and On() then Example(); fr:Show() return end   -- (the settings page is open: how it looks)
        Stop() return
    end
    local you = ns.RangeText()
    if not you then if fr and fr:IsShown() then fr:Hide() end shown = nil return end
    Paint(you)
    if not fr:IsShown() then fr:Show() end
end
-- while its settings page is open: shown (an example when there's no target), every change at once
function ns.RangePreview(on)
    preview = on and true or nil
    if not fr then Build() end
    shown = nil
    if on then Update() elseif not ns.IsMoving() then Stop(); if ns.StartRange then ns.StartRange() end end
end
ns.UpdateRange = Update
local function Start()
    if ns.IsMoving() then return end
    if not HasTarget() then Stop() return end
    Update()
    if not ticker and C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(0.2, function() ns.Safe("range", Update) end)
    end
end
ns.StartRange = Start
-- unlocked: an example to place it by
function ns.RangeMove(on)
    if on then
        if not On() then return end
        if not fr then Build() end
        shown = nil
        Example()
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        fr:Show()
        label = label or MakeLabel("WatchXRangeLabel")
        label:Set(fr, Title())
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        shown = nil
        fr:Hide()
        Start()
    end
end
-- /wx range demo: what it shows, one example every 3 seconds (a line in chat says what each one means)
function ns.RangeDemo()
    if ns.IsMoving() then ns.StopMove() end   -- (unlocked: locked first, then the test – as the swing timer's)
    if not fr then Build() end
    local function IN(y) return GOLD .. "In range|r  " .. GREY .. y .. "|r" end
    local steps = {
        { GREEN .. "Melee|r  " .. GREY .. "0–5 yd|r", "In melee range." },
        { IN("8–20 yd"), "Your spells reach it." },
        { RED .. "Dead zone|r  " .. GREY .. "5–8 yd|r", "The dead zone. For a hunter it's too close to shoot and too far to hit." },
        { RED .. "Out of range|r  " .. GREY .. "> 30 yd|r", "Out of range, past your longest spell." },
    }
    local P = ns.Print or print
    demo = true
    fr:Show()
    local i = 0
    local function Next()
        i = i + 1
        local st = steps[i]
        if not st or ns.IsMoving() then
            demo = nil
            shown = nil
            if fr and not ns.IsMoving() then fr:Hide() end
            Start()
            if preview and not ns.IsMoving() then Update() end   -- (its page still open: the example back)
            if not ns.IsMoving() then P("The range demo is over.") end
            return
        end
        shown = nil
        Paint(st[1])
        fr:Show()
        P(("Range demo, %d of %d. %s"):format(i, #steps, st[2]))
        C_Timer.After(3, function() ns.Safe("range", Next) end)
    end
    Next()
end
function ns.OpenRangeSettings() ns.OpenWindow("range") end
function ns.BuildRangeSettings()
    local page = CreateFrame("Frame", "WatchXRangeOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Range")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("How far away your target is. While it's on, this page shows a preview")
    local y, refresh = -50, {}
    local function changed()
        if fr then ns.RangeLook(); ns.RangePlace() end
        shown = nil
        Update()
        for _, fn in ipairs(refresh) do fn() end
    end
    local function heading(text)
        y = y - 8
        local h = ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    local function check(label, hint, key, default, onSet)
        local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        local function get() if default then return db()[key] ~= false end return db()[key] == true end
        cb:SetScript("OnClick", function(self)
            local v = self:GetChecked() and true or false
            if onSet then onSet(v) else db()[key] = v end
            changed()
        end)
        refresh[#refresh + 1] = function() cb:SetChecked(get()) end
        y = y - rowH
    end
    local function stepper(label, hint, key, default, step, lo, hi, fmt)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 108)
        local function get() return tonumber(db()[key]) or default end
        local st = ns.Stepper(page, function(d)
            db()[key] = math.floor(math.max(lo, math.min(hi, get() + d * step)) * 100 + 0.5) / 100
            changed()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() st.val:SetText(fmt(get())) end
        y = y - rowH
    end
    -- a choice from a list: its name and what it does on the left, the list on the right
    local function drop(label, hint)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 180)
        local b = FlatButton(page, "", 180, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() b.Paint() end
        y = y - rowH
        return b
    end
    -- a button: its name and what it does on the left, the button on the right
    local function action(label, hint, text, w, onClick)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, w)
        local b = Button(page, text, w, 26, onClick)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
        return b
    end
    -- a block of help text under a heading
    local function help(text)
        local fs = page:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(ns.FontObj("GameFontHighlight"))   -- (Inter now: its height right as it's measured)
        fs.wxFont = true
        fs:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
        fs:SetWidth(592)
        fs:SetJustifyH("LEFT")
        fs:SetSpacing(4)
        fs:SetText(text)
        y = y - (ns.TextH(fs) or 60) - 14
        return fs
    end

    heading("SHOW")
    check("Range box", "How far your target is, for enemies and friendly players", "plateRange", true,
        function(v) db().plateRange = v; Start() end)
    check("Yards", "About how many yards away, worked out from your spells' ranges", "rangeYards", true)
    check("Friendly players", "Whether your heals and buffs reach them, with exact yards in your group", "rangeFriends", true)
    check("Red on your action buttons", "A button's whole icon turns red when its spell can't reach your target", "rangeButtons", true,
        function(v) if ns.ActionRange then ns.ActionRange.Set(v) else db().rangeButtons = v end end)
    heading("LOOK")
    do   -- Block or Classic
        local b = drop("Style", "Block turns blue, green, red or grey by range; Yards only shows just the yards in that colour")
        ns.PickButton(b, "Style", { { "block", "Block", "A coloured block with the yards on it" },
                { "words", "Yards only", "Only the yards, in the range's colour, no block behind them" },
                { "classic", "Classic", "Coloured words in a frame" } },
            function() return ns.RangeWords() and "words" or ns.RangeBlock() and "block" or "classic" end,
            function(v) db().rangeLook = v ~= "block" and v or nil; changed() end)
        page.look = b
    end
    do
        local NAMES = { gold = "Gold", thin = "Thin", none = "None" }
        local b = drop("Frame", "The edge round it, Classic style only")
        ns.PickButton(b, "Frame", { { "gold", NAMES.gold }, { "thin", NAMES.thin }, { "none", NAMES.none } }, FrameStyle, function(v) db().rangeFrame = v; changed() end)
    end
    stepper("Background", "Set to 0% for no background", "rangeBg", 0.85, 0.1, 0, 1, function(v) return Pct(v) end)
    heading("PLACE")
    check("On top of the target frame", "Sits just above its name bar, as wide as it. Off, it stays where you drag it",
        "rangeAttach", false, function(v) ns.SetRangeAttach(v) end)
    stepper("Higher / lower", "Moves it up or down on the target frame", "rangeNudge", 0, 2, -40, 40,
        function(v) return (v > 0 and "+" or "") .. math.floor(v) end)
    stepper("Size", "Or scroll on it while bars are unlocked", "rangeScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
    action("Position", "Back under your character, off the target frame", "Put it back", 110, function()
        db().rangePoint = nil
        db().rangeAttach = false
        ns.RangePlace()
        changed()
    end)
    action("Test", "Shows each case for 3 seconds. /wx range shows what the game reports", "Test", 90, function() ns.RangeDemo() end)
    heading("THE COLOURS")
    help("Your reach is |cff40ff40Melee|r, |cffffd100In range|r, |cffff5050Dead zone|r (for a hunter, too close to shoot) "
        .. "or |cffff5050Out of range|r. The Block style shows them in blue, green, red and grey.")
    heading("HOW IT KNOWS")
    help("Addons can't read the distance, so the yards come from the ranges of your own spells and of items. The game "
        .. "says whether an enemy target is within an item's reach, even an item you don't carry. Melee comes from "
        .. "your weapon and, while you attack, the game's swing range.\n"
        .. "|cff808080/wx range demo plays every case. /wx range shows what the game reports. /wx range attach or /wx range free "
        .. "puts it on the target frame or frees it.|r")
    page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.RangePreview(true) end)
    page:SetScript("OnHide", function() ns.RangePreview(false) end)
    page.contentH = -y + 40
    ns.AddTab("range", page, true)
end
-- /wx range: what the game answers (for when it looks wrong)
function ns.RangeWhy()
    local P = ns.Print or print
    if not ranges then Scan() end
    local function show(v) return v == nil and "no answer" or (issecretvalue and issecretvalue(v)) and "hidden"
        or v == true and "yes" or v == false and "no" or tostring(v) end
    local function says(v) return v == nil and "gives no answer" or ("says " .. show(v)) end
    P((On() and "The Range box is on." or "The Range box is |cffff6060off|r (Settings > Range).")
        .. (HasTarget() and (Friendly() and " Your target is a friend, so it goes by your heals and buffs." or " Your target is an enemy.")
            or " You have no target it can use. It needs an enemy or a friendly player."))
    local S = C_SwingTimer
    if S and S.IsTargetWithinSwingRange then
        local ok, v = pcall(S.IsTargetWithinSwingRange, 0)
        P("  The game's swing range (main hand) " .. (ok and says(v) or "gave an error") .. ".")
    else
        P("  This client has no swing range from the game.")
    end
    local ev = ns.lastSwingRangeEvent
    P(ev and ("  Its last range event: " .. table.concat((function() local t = {} for i = 1, 4 do t[i] = show(ev[i]) end return t end)(), ", ") .. ".")
        or "  No range event from it yet.")
    local w = ns.meleeSwing
    P((w and (("  Your last swing was %.1f s ago (every %.1f s)."):format(GetTime() - w.at, w.dur)) or "  No swing of yours yet.")
        .. (ns.hitByTarget and (" Your target hit you %.1f s ago."):format(GetTime() - ns.hitByTarget.at) or " Your target hasn't hit you yet."))
    P("  Attacking " .. show(Attacking()) .. ", Auto Attack in range " .. show(InRange(ATTACK)) .. ", in melee now " .. show(Melee()) .. ".")
    P(distLies and "  The duel distance check (about 10 yd) is ignored, as it disagreed with your weapon."
        or ("  The duel distance check (about 10 yd) " .. says(Near()) .. "."))
    for _, r in ipairs(ranges) do
        local each = {}
        for _, sp in ipairs(r.all or { r }) do each[#each + 1] = sp.name .. " " .. show(InRangeOne(sp.id, sp.name)) end
        P(("  Spells %s%d yd: %s, so in range %s."):format(r.min > 0 and ("from " .. math.floor(r.min) .. " to ") or "up to ", math.floor(r.max + 0.5),
            table.concat(each, ", "), show(InRange(r))))
    end
    if #ranges == 0 then P("  No spells of yours with a range found.") end
    local items = {}
    for _, b in ipairs(ItemBands()) do
        local f = (C_Item and C_Item.IsItemInRange) or IsItemInRange
        local ok, v = pcall(f, b.items[b.at] or b.items[1], "target")
        items[#items + 1] = math.floor(b.max + 0.5) .. " yd " .. (ok and show(v) or "error")
    end
    P((#items > 0 and ("  Item checks: " .. table.concat(items, ", ") .. ".") or "  No item checks yet. The game loads them as you log in.")
        .. (HasTarget() and Friendly() and " They don't work on a friend." or ""))
    P("  The box shows " .. tostring((ns.RangeText()) or "nothing") .. ".")
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "SPELLS_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_SWING_RANGE_UPDATE",
        "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_COMBAT", "player") else pcall(ev.RegisterEvent, ev, "UNIT_COMBAT") end
pcall(ev.RegisterEvent, ev, "ITEM_DATA_LOAD_RESULT")
pcall(ev.RegisterEvent, ev, "GET_ITEM_INFO_RECEIVED")
ev:SetScript("OnEvent", function(_, e, ...)
    if e == "ITEM_DATA_LOAD_RESULT" or e == "GET_ITEM_INFO_RECEIVED" then ns.RangeItemLoaded((...)) return end
    if e == "UNIT_COMBAT" then
        if not (fr and fr:IsShown()) then return end
        ns.Safe("range", ns.RangeHit, ...)
        if ns.hitByTarget and ns.hitByTarget.at == GetTime() then ns.Safe("range", Update) end
        return
    end
    if e == "PLAYER_SWING_RANGE_UPDATE" then
        ns.Safe("range", ns.SwingRangeEvent, ...)
        if fr and fr:IsShown() then ns.Safe("range", Update) end
        return
    end
    if e == "SPELLS_CHANGED" then
        -- (in a fight the spellbook may not be readable: the list you have is kept, and read again as the fight ends)
        if ranges and InCombatLockdown() then rescan = true else ranges, itemBands = nil, nil end
    elseif e == "PLAYER_REGEN_ENABLED" then
        if not rescan then return end
        rescan, ranges, itemBands = nil, nil, nil
    end
    if (e == "PLAYER_TARGET_CHANGED" or e == "UI_SCALE_CHANGED" or e == "DISPLAY_SIZE_CHANGED") and fr and fr.attached and C_Timer then
        C_Timer.After(0, function() if fr and fr.attached and not fr.dragging then ns.Safe("range", ns.RangePlace) end end)
    end
    ns.Safe("range", Start)
end)
