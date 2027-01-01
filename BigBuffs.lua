-- WatchX – Buffs from others: when someone puts a big one on you (Blessing of Protection, Innervate, Power Infusion …),
-- its icon mid-screen with their name under it, as Cooldown ready shows a spell (its frame, its place), and a sound.
-- What you put on yourself doesn't count. Read from the game's news of what was just added to you (in a fight too);
-- nothing each frame. The name of who gave it only where the game lets an addon read it.
local _, ns = ...
local B = {}
ns.BigBuffs = B

local Plain = ns.Plain   -- (a hidden value -> nil)
local function db() return ns.db end
function B.On() local d = db() return d ~= nil and d.bigBuffs ~= false end

-- by name (every rank, whatever its ID on Forever), and by the usual IDs (a name the game hides)
B.NAMES = {
    ["Blessing of Protection"] = true, ["Hand of Protection"] = true,
    ["Blessing of Freedom"] = true, ["Hand of Freedom"] = true,
    ["Blessing of Sacrifice"] = true, ["Hand of Sacrifice"] = true,
    ["Divine Intervention"] = true,
    ["Innervate"] = true,
    ["Power Infusion"] = true, ["Fear Ward"] = true, ["Pain Suppression"] = true, ["Guardian Spirit"] = true,
    ["Soulstone Resurrection"] = true,
}
B.IDS = {
    [1022] = true, [5599] = true, [10278] = true,        -- Blessing of Protection
    [1044] = true,                                        -- Blessing of Freedom
    [6940] = true, [20729] = true,                        -- Blessing of Sacrifice
    [19752] = true,                                       -- Divine Intervention
    [29166] = true,                                       -- Innervate
    [10060] = true, [6346] = true, [33206] = true, [47788] = true,   -- Power Infusion, Fear Ward, Pain Suppression, Guardian Spirit
    [20707] = true, [20762] = true, [20763] = true, [20764] = true, [20765] = true,   -- Soulstone Resurrection
}

local function Can(v)
    if canaccessvalue then local ok, r = pcall(canaccessvalue, v); return ok and r == true end
    return not (issecretvalue and v ~= nil and issecretvalue(v))
end
-- put on by you (or your pet): not news
local function Mine(src)
    src = Plain(src)
    if type(src) ~= "string" then return false end
    if src == "player" or src == "pet" then return true end
    local ok, same = pcall(UnitIsUnit, src, "player")
    return ok and Plain(same) == true
end
-- who it's from, if the game says
local function From(src)
    src = Plain(src)
    if type(src) ~= "string" or not UnitName then return nil end
    local ok, n = pcall(UnitName, src)
    n = ok and Plain(n) or nil
    return type(n) == "string" and n ~= "" and n or nil
end
local function SpellName(id)
    if not id then return nil end
    local n
    if C_Spell and C_Spell.GetSpellName then local ok, v = pcall(C_Spell.GetSpellName, id); n = ok and Plain(v) or nil end
    if not n and GetSpellInfo then local ok, v = pcall(GetSpellInfo, id); n = ok and Plain(v) or nil end
    return type(n) == "string" and n or nil
end

local last = {}   -- name -> when it was last shown (the same buff again at once: once)
function B.Show(name, icon, from)
    local now = GetTime()
    if last[name] and now - last[name] < 2 then return end
    last[name] = now
    local text = from and (name .. " from " .. from) or name
    if ns.CdPulseShow then ns.CdPulseShow({ name = text, icon = icon })
    elseif ns.Notice then ns.Notice(text, { r = 0.45, g = 0.8, b = 1 }) end
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.UI_COOLDOWN_READY or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON, "Master") end
end

-- the game's news of your auras: a big one just added, by someone else
-- (a field of it read under pcall: in a fight the game can hand over one that can't even be read – nil then, and the
--  rest of the news is still taken, as AuraNews.lua reads them. The value itself, hidden or not: its user asks.)
local function Index(t, k) return t[k] end
local function Raw(a, k)
    local ok, v = pcall(Index, a, k)
    if ok then return v end
end
function B.Heard(info)
    if not B.On() or type(info) ~= "table" then return end
    local added = Raw(info, "addedAuras")
    if not (Can(added) and type(added) == "table") then return end
    for _, a in ipairs(added) do
        if type(a) == "table" then
            local id, name = tonumber(Plain(Raw(a, "spellId"))), Plain(Raw(a, "name"))
            name = type(name) == "string" and name or nil
            local src = Raw(a, "sourceUnit")
            if ((id and B.IDS[id]) or (name and B.NAMES[name])) and Plain(Raw(a, "isHarmful")) ~= true and not Mine(src) then
                name = name or SpellName(id)
                if name then B.Show(name, Plain(Raw(a, "icon")), From(src)) end
            end
        end
    end
end

local ev = CreateFrame("Frame")
if not pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") then pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
ev:SetScript("OnEvent", function(_, _, unit, info)
    if unit ~= "player" or not B.On() then return end
    ns.Safe("buffs from others", B.Heard, info)
end)
