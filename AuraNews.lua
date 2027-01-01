-- WatchX – What the game says came and went (UNIT_AURA's news), for you and your target. In a fight Forever won't
-- answer "do you have buff X?" (GetPlayerAuraBySpellID says nil), but it still says which aura was just added, changed
-- and went – SpellActivationOverlay reads its procs that way. Class procs and Shield ask this. Its own frame, made
-- before theirs, so it has the news before they look.

local _, ns = ...

local Plain = ns.Plain   -- (a hidden value -> nil)
local held = { player = {}, target = {} }    -- unit -> spell ID -> { inst, count, ends, at }
local goneAt = { player = {}, target = {} }  -- unit -> spell ID -> when the game said it went
local instOf = { player = {}, target = {} }  -- unit -> aura instance -> spell ID
local function Can(v)
    if canaccessvalue then local ok, r = pcall(canaccessvalue, v); return ok and r == true end
    return not (issecretvalue and v ~= nil and issecretvalue(v))
end
local function List(v) return Can(v) and type(v) == "table" and v or nil end
local NONE = {}   -- (an empty list to go through: not a new one each time)
-- a field of one aura in the news: in a fight the game can hand over one that can't even be read (as Procs.lua reads
-- them) – nil then, and the rest of the news (what went, too) is still taken
local function Index(t, k) return t[k] end
local function Field(a, k)
    local ok, v = pcall(Index, a, k)
    if ok then return Plain(v) end
end
local lastInfo, lastUnit, lastAt   -- the news last read: the same news, the same moment – read once
local function Heard(unit, info)
    if not held[unit] or type(info) ~= "table" then return end
    -- (its own frame and the ones that read it first themselves all get the same news: once is enough)
    local now = GetTime()
    if info == lastInfo and unit == lastUnit and now == lastAt then return end
    lastInfo, lastUnit, lastAt = info, unit, now
    -- a full update: out of a fight the auras can be read again, so the news starts over; in one, what was heard is
    -- all there is – kept (it ends with its time, or the word of it going)
    if Can(info.isFullUpdate) and info.isFullUpdate == true then
        if not (ns.AurasHidden or InCombatLockdown)() then held[unit], instOf[unit] = {}, {} end
        return
    end
    for _, a in ipairs(List(info.addedAuras) or NONE) do
        local id, inst = type(a) == "table" and tonumber(Field(a, "spellId")), type(a) == "table" and Field(a, "auraInstanceID")
        if id and inst then
            held[unit][id] = { inst = inst, count = tonumber(Field(a, "applications")), ends = tonumber(Field(a, "expirationTime")), at = GetTime() }
            instOf[unit][inst] = id
        end
    end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
    for _, inst in ipairs(List(info.updatedAuraInstanceIDs) or NONE) do
        local id = Can(inst) and instOf[unit][inst]
        if id and held[unit][id] and get then
            local ok, a = pcall(get, unit, inst)
            if ok and type(a) == "table" then
                local h = held[unit][id]
                h.count = tonumber(Field(a, "applications")) or h.count
                h.ends = tonumber(Field(a, "expirationTime")) or h.ends
                h.at = GetTime()
            elseif ok and a == nil and not (ns.AurasHidden or InCombatLockdown)() then
                -- (gone – out of a fight only: in one the game may answer nil for one that's still on)
                held[unit][id], instOf[unit][inst] = nil, nil
            end
        end
    end
    for _, inst in ipairs(List(info.removedAuraInstanceIDs) or NONE) do
        local id = Can(inst) and instOf[unit][inst]
        if id then
            instOf[unit][inst] = nil
            -- (only if it's still that one: put on again, a new instance took its place – that one stays)
            if held[unit][id] and held[unit][id].inst == inst then held[unit][id] = nil; goneAt[unit][id] = GetTime() end
        end
    end
end
-- heard of and not gone: { inst, count, ends } (its end passed, or `quiet` seconds without news when the game
-- never said when it ends – a minute if not said: gone)
function ns.AuraHeld(unit, id, quiet)
    local h = held[unit] and held[unit][id]
    if not h then return nil end
    local now = GetTime()
    if (h.ends and h.ends > 0 and h.ends < now) or ((not h.ends or h.ends <= 0) and now - h.at > (quiet or 60)) then
        held[unit][id], instOf[unit][h.inst] = nil, nil
        return nil
    end
    return h
end
ns.AuraNews = Heard   -- (the same news read twice changes nothing: a module can read it first itself)
function ns.AuraGoneAt(unit, id) return goneAt[unit] and goneAt[unit][id] end
function ns.AuraForget(unit, id)
    local h = held[unit] and held[unit][id]
    if h then held[unit][id], instOf[unit][h.inst] = nil, nil end
end
function ns.AuraHeldList()
    local t = {}
    for unit, list in pairs(held) do for id in pairs(list) do if ns.AuraHeld(unit, id) then t[#t + 1] = unit .. " " .. id end end end
    table.sort(t)
    return t
end
local ev = CreateFrame("Frame")
pcall(ev.RegisterEvent, ev, "PLAYER_TARGET_CHANGED")
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player", "target") else pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
ev:SetScript("OnEvent", function(_, e, unit, info)
    if e == "PLAYER_TARGET_CHANGED" then held.target, instOf.target, goneAt.target = {}, {}, {} return end   -- (when one went, too: that was the last target's)
    if unit == "player" or unit == "target" then ns.Safe("aura news", Heard, unit, info) end
end)
