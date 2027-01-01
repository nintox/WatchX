-- WatchX – Dispels: a line mid-screen when you – or your pet – dispel something (what went, and off whom), and when an
-- enemy dispels a buff off you (Dispel Magic, Purge, Devour Magic, Shield Slam …) and who it was. Forever blocks the
-- combat log, so it's pieced together from what the game still says: which aura just went (UNIT_AURA's news) and who
-- cast what at that moment. Yours: your dispel, then an aura gone off one it could have hit. Off you: a buff of yours
-- gone before its time, and at that moment an enemy who can dispel casting an instant – their spell, when the game
-- shows it, makes it sure; hidden, it doesn't count for a shield (a hit breaks it), one you took off, one put on in its
-- place, stealth (a hit breaks it) or a short one as you cast (a proc used up). Lines fade with the game's own
-- animation. Moves with Unlock bars.

local _, ns = ...
local K = ns.Kit
local ClampScale, ClassColor, ClassName, LoadPoint = K.ClampScale, K.ClassColor, K.ClassName, K.LoadPoint
local MakeLabel, Pct, Rescale, SavePoint = K.MakeLabel, K.Pct, K.Rescale, K.SavePoint
local db = function() return ns.db end

local Plain = ns.Plain   -- (a hidden value -> nil)
local function Can(v)
    if canaccessvalue then local ok, r = pcall(canaccessvalue, v); return ok and r == true end
    return not (issecretvalue and v ~= nil and issecretvalue(v))
end
local function List(v) return Can(v) and type(v) == "table" and v or nil end
local NONE = {}   -- (an empty list to go through: not a new one each time)
local function On() return db() and db().dispels ~= false end
local function OnOut() return On() and db().dispelMine ~= false end
local function OnIn() return On() and db().dispelOffMe ~= false end
-- yours (and your pet's): anything that takes an aura off – by name (every rank), and the IDs
local MINE = { ["Dispel Magic"] = true, ["Purge"] = true, ["Cleanse"] = true, ["Purify"] = true, ["Remove Curse"] = true,
    ["Remove Lesser Curse"] = true, ["Cure Poison"] = true, ["Abolish Poison"] = true, ["Cure Disease"] = true,
    ["Abolish Disease"] = true, ["Devour Magic"] = true, ["Spellsteal"] = true, ["Mass Dispel"] = true,
    ["Tranquilizing Shot"] = true, ["Shield Slam"] = true }
local MINE_IDS = { [527] = true, [988] = true, [370] = true, [8012] = true, [4987] = true, [1152] = true, [2782] = true,
    [475] = true, [526] = true, [8946] = true, [2893] = true, [528] = true, [552] = true, [2870] = true, [19505] = true,
    [19731] = true, [19734] = true, [19736] = true, [30449] = true, [32375] = true, [19801] = true, [23922] = true,
    [23923] = true, [23924] = true, [23925] = true }
-- an enemy's that takes a buff off you
local HITS = { ["Dispel Magic"] = true, ["Purge"] = true, ["Devour Magic"] = true, ["Spellsteal"] = true,
    ["Mass Dispel"] = true, ["Shield Slam"] = true, ["Tranquilizing Shot"] = true }
local HIT_IDS = { [527] = true, [988] = true, [370] = true, [8012] = true, [19505] = true, [19731] = true,
    [19734] = true, [19736] = true, [30449] = true, [32375] = true, [23922] = true, [23923] = true, [23924] = true,
    [23925] = true }
-- who can, when the game hides the spell: a priest, a shaman (a warlock's felhunter too)
local CAN = { PRIEST = true, SHAMAN = true }
-- gone at a hit, not a dispel (when the spell's hidden)
local BROKEN = { ["Stealth"] = true, ["Prowl"] = true, ["Shadowmeld"] = true, ["Vanish"] = true, ["Invisibility"] = true,
    ["Feign Death"] = true }

local function NameOf(id)
    if type(id) ~= "number" then return nil end
    local n
    if C_Spell and C_Spell.GetSpellName then local ok, v = pcall(C_Spell.GetSpellName, id); n = ok and Plain(v) or nil end
    if not n and GetSpellInfo then local ok, v = pcall(GetSpellInfo, id); n = ok and Plain(v) or nil end
    return type(n) == "string" and n or nil
end
local function IconOf(id)
    if type(id) ~= "number" then return nil end
    local t
    if C_Spell and C_Spell.GetSpellTexture then local ok, v = pcall(C_Spell.GetSpellTexture, id); t = ok and Plain(v) or nil end
    return t
end
-- the spell of a cast: its ID, else read from the cast's GUID ("Cast-3-4170-0-7-527-000…") when that's shown
local function SpellOf(spellID, castGUID)
    local id = Plain(spellID)
    if type(id) ~= "number" then
        local g = Plain(castGUID)
        id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
    end
    return id
end
local function IsMine(id) return id and (MINE_IDS[id] or MINE[NameOf(id) or ""]) and true or false end

-- what an aura is: { id, name, icon, ends, dur, help } – only what the game doesn't hide
local function Info(a, help)
    if type(a) ~= "table" then return nil end
    local id = tonumber(Plain(a.spellId))
    local name = Plain(a.name)
    if type(name) ~= "string" then name = NameOf(id) end
    local h = Plain(a.isHelpful)
    if type(h) == "boolean" then help = h elseif Plain(a.isHarmful) == true then help = false end
    return { id = id, name = name, icon = Plain(a.icon) or IconOf(id), ends = tonumber(Plain(a.expirationTime)),
             dur = tonumber(Plain(a.duration)), help = help }
end
local function Fill(x, old)
    if x and old then for k, v in pairs(old) do if x[k] == nil then x[k] = v end end end
    return x or old
end
-- the same as Fill(Info(a), old), written into old itself: what the news shows takes the place of what was known, what
-- it hides stays. No new table for each aura whose time changed (most of the news in a fight).
local function Renew(old, a)
    local id = tonumber(Plain(a.spellId))
    local name = Plain(a.name)
    if type(name) ~= "string" then name = NameOf(id) end
    local help
    local h = Plain(a.isHelpful)
    if type(h) == "boolean" then help = h elseif Plain(a.isHarmful) == true then help = false end
    local icon = Plain(a.icon) or IconOf(id)
    local ends, dur = tonumber(Plain(a.expirationTime)), tonumber(Plain(a.duration))
    if id ~= nil then old.id = id end
    if name ~= nil then old.name = name end
    if icon ~= nil then old.icon = icon end
    if ends ~= nil then old.ends = ends end
    if dur ~= nil then old.dur = dur end
    if help ~= nil then old.help = help end
end
-- you and your target: every aura, kept up from the news (a fight hides them when read, not when they come)
local auras = { player = {}, target = {} }
local function Read(unit)
    local t, n = {}, 0
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if get then
        for _, f in ipairs({ "HELPFUL", "HARMFUL" }) do
            for i = 1, 40 do
                local ok, a = pcall(get, unit, i, f)
                if not ok or type(a) ~= "table" then break end
                local inst = Plain(a.auraInstanceID)
                if inst then t[inst] = Info(a, f == "HELPFUL"); n = n + 1 end
            end
        end
    end
    return t, n
end
local function ReadAll(unit)
    local t, n = Read(unit)
    local old = auras[unit] or {}
    -- (a fight: none can be read – what was known stays)
    if n == 0 and (ns.AurasHidden or InCombatLockdown)() and unit == "player" then return old end
    for inst, x in pairs(t) do Fill(x, old[inst]) end
    auras[unit] = t
    return t
end
local function Who(unit)
    local w = { name = Plain((UnitName(unit))), player = Plain(UnitIsPlayer(unit)) == true,
        hostile = Plain(UnitCanAttack("player", unit)) == true, me = Plain(UnitIsUnit(unit, "player")) == true }
    local _, c = UnitClass(unit)
    w.class = Plain(c)
    if not w.hostile and w.player and not w.me and ns.IsHostilePlayer then w.hostile = ns.IsHostilePlayer(unit) and true or false end
    return w
end

local armed          -- your dispel on its way: { guid, at, done, unit, got = {}, seen = {}, byInst = {} }
local pend = {}      -- buffs gone off you, waiting to hear who did it
local casts = {}     -- enemies' casts that could have been a dispel, the last 2 s
local starts = {}    -- unit -> when it started a cast with a cast time (its end isn't an instant)
local mineAt, cancelAt, seq, soundAt = 0, 0, 0, 0
local log = {}       -- /wx dispel why
local function Note(s)
    log[#log + 1] = date("%H:%M:%S") .. "  " .. s
    if #log > 12 then table.remove(log, 1) end
end

-- the lines
local fr, label, rows = nil, nil, {}
local function Title() return "|cffffd100Dispels|r · drag to move · wheel: size (" .. Pct(fr:GetScale()) .. ")" end
local function Layout()
    local up = {}
    for _, r in ipairs(rows) do if r:IsShown() then up[#up + 1] = r end end
    table.sort(up, function(a, b) return (a.t or 0) > (b.t or 0) end)
    for k, r in ipairs(up) do
        r:ClearAllPoints()
        r:SetPoint("TOP", fr, "TOP", 0, -(k - 1) * 26)
    end
end
local function Build()
    fr = CreateFrame("Frame", "WatchXDispels", UIParent)
    fr:SetSize(380, 4 * 26)
    fr:SetFrameStrata("HIGH")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(ClampScale(db().dispelScale))
    LoadPoint(fr, "dispelPoint", { "CENTER", "CENTER", 0, 110 })
    for i = 1, 4 do
        local r = CreateFrame("Frame", nil, fr)
        r:SetSize(380, 24)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        local f = r.text:GetFont()
        if f then r.text:SetFont(f, 15, "OUTLINE") end
        r.text:SetPoint("CENTER", r, "CENTER", 12, 0)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(20, 20)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.icon:SetPoint("RIGHT", r.text, "LEFT", -6, 0)
        -- in, held, then fading (the game's animation)
        local ag = r:CreateAnimationGroup()
        local a0 = ag:CreateAnimation("Alpha"); a0:SetFromAlpha(0); a0:SetToAlpha(1); a0:SetDuration(0.15); a0:SetOrder(1)
        local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(1); a1:SetToAlpha(0); a1:SetDuration(0.8); a1:SetStartDelay(3.5); a1:SetOrder(2)
        ag:SetScript("OnFinished", function()
            if fr.moving then return end
            r:Hide()
            Layout()
        end)
        r.anim = ag
        r:Hide()
        rows[i] = r
    end
    fr:RegisterForDrag("LeftButton")
    ns.MoveHover(fr)
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        SavePoint(self, "dispelPoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, "dispelScale", delta)
        SavePoint(self, "dispelPoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)
end
local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
local function WhoText(w, fallback)
    if not (w and w.name) then return fallback end
    if w.player then return Hex(ClassColor(w.class)) .. w.name .. "|r" end
    return "|cffffffff" .. w.name .. "|r"
end
-- kind: "out" (yours) or "in" (off you); x: the aura; w: who
local function Text(kind, x, w)
    local aura = x and x.name and ("|cffffd100" .. x.name .. "|r")
    if kind == "out" then
        local what = aura or ((w and w.hostile) and "a buff" or "a debuff")
        if w and w.me then return "|cff50ff50You dispelled|r " .. what .. " |cffb0b0b0from yourself|r" end
        local who = WhoText(w, "them")
        return "|cff50ff50You dispelled|r " .. what .. ((w and w.hostile) and " |cffb0b0b0off|r " or " |cffb0b0b0from|r ") .. who
    end
    local who = WhoText(w, nil)
    if not who then
        local c = w and w.class and ClassName(w.class)
        who = (c and c ~= "") and ("An enemy " .. c) or "An enemy"
    end
    return who .. (aura and (" |cffff5050dispelled your|r " .. aura) or " |cffff5050dispelled a buff off you|r")
end
local function Add(kind, x, w)
    if not fr then Build() end
    if ns.IsMoving() then return end
    local r
    for _, v in ipairs(rows) do if not v:IsShown() then r = v break end end
    if not r then
        r = rows[1]
        for _, v in ipairs(rows) do if (v.t or 0) < (r.t or 0) then r = v end end
    end
    r.text:SetText(Text(kind, x, w))
    r.icon:SetTexture((x and (x.icon or IconOf(x.id)))
        or (kind == "out" and "Interface\\Icons\\Spell_Holy_DispelMagic" or "Interface\\Icons\\Spell_Nature_Purge"))
    seq = seq + 1
    r.t = seq
    r.kind = kind
    r.anim:Stop()
    r:SetAlpha(1)
    r:Show()
    r.anim:Play()
    Layout()
    local now = GetTime()
    if now - soundAt > 0.5 then
        soundAt = now
        local snd = ns.SoundChoice(kind == "out" and "dispel" or "dispelled")
        if snd ~= "off" then ns.PlayChoice(snd) end
    end
end

-- an aura went: one your dispel took (yours on its way), or a buff off you (who did it: in a moment)
local function Gone(unit, inst, x, added)
    local now = GetTime()
    local a = armed
    if a and not a.seen[inst] then
        local src = a.byInst[inst]
        x = x or (src and src.info)
        local left = x and x.ends and x.ends > 0 and (x.ends - now) or nil
        if (x or unit == "target" or unit == a.unit) and not (left and left < 0.4) then
            local w = Who(unit)
            -- (off you: a debuff only – yours cleansed; off an enemy: a buff; off a friend: a debuff)
            local fits
            if w.me then fits = x and x.help == false
            elseif w.hostile then fits = not (x and x.help == false)
            else fits = not (x and x.help == true) end
            if fits then
                a.seen[inst] = true
                a.got[#a.got + 1] = { x = x, w = w }
            end
        end
    end
    if unit == "player" and OnIn() and not (x and x.help == false) then
        local left = x and x.ends and x.ends > 0 and (x.ends - now) or nil
        if left and left < 1 then return end   -- (ran out)
        pend[#pend + 1] = { at = now, x = x, left = left, added = added, mine = now - mineAt <= 0.6,
            cancel = now - cancelAt <= 1 }
        C_Timer.After(0.5, function() ns.Safe("dispels", ns.DispelDecide) end)
    end
end
-- who took them off you: an enemy's dispel at that moment
function ns.DispelDecide()
    local now = GetTime()
    local okD, dead = pcall(UnitIsDeadOrGhost or function() return false end, "player")
    dead = okD and Plain(dead) == true
    local keep, kept = {}, {}
    for _, c in ipairs(casts) do if now - c.at <= 2 then kept[#kept + 1] = c end end
    casts = kept
    for _, p in ipairs(pend) do
        if now - p.at < 0.45 then keep[#keep + 1] = p
        else
            local best
            for _, c in ipairs(casts) do
                if c.at >= p.at - 0.8 and c.at <= p.at + 0.45 and (not best or (c.sure and not best.sure)) then best = c end
            end
            local x = p.x
            local what = x and x.name or "A buff"
            local same = x and p.added and ((x.name and p.added.names[x.name]) or (x.id and p.added.ids[x.id]))
            local why
            if dead then why = "you died, and every buff goes then"
            elseif not best then why = "there was no enemy dispel at that moment"
            elseif p.cancel then why = "you took it off"
            elseif same then why = "it was put on again"
            elseif not best.sure then
                if not x then why = "WatchX doesn't know what it was"
                elseif p.added and p.added.any then why = "another buff came in its place"
                elseif x.name and BROKEN[x.name] then why = "a hit breaks it"
                elseif ns.IsShieldAura and ns.IsShieldAura(x.id, x.name) then why = "it's a shield and a hit breaks it"
                elseif x.dur == 0 then why = "it lasts until it's taken off"
                elseif p.mine and not (p.left and p.left >= 20) then why = "it was used up as you cast"
                end
            end
            if why then Note(what .. " went off you but wasn't shown, because " .. why .. ".")
            else
                Note(what .. " was dispelled off you by " .. tostring(best.w.name or best.w.class or "an enemy")
                    .. (best.sure and (" with " .. (best.what or "a dispel")) or " (the spell was hidden)") .. ".")
                Add("in", x, best.w)
            end
        end
    end
    pend = keep
end
-- an enemy's cast: kept a moment, if it could have been a dispel
local function EnemyCast(unit, guid, spellID)
    if type(unit) ~= "string" or not (unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate%d+$")) then return end
    local now = GetTime()
    local started = starts[unit]
    starts[unit] = nil
    local id = SpellOf(spellID, guid)
    local sure = id and (HIT_IDS[id] or HITS[NameOf(id) or ""]) and true or false
    if id and not sure then return end   -- (a spell shown that isn't one)
    if Plain(UnitCanAttack("player", unit)) ~= true and not (ns.IsHostilePlayer and ns.IsHostilePlayer(unit)) then return end
    local w = Who(unit)
    if not sure then
        if started and now - started < 12 then return end   -- (the end of a cast with a cast time)
        local fam = not w.player and UnitCreatureFamily and Plain(UnitCreatureFamily(unit))
        if not ((w.player and CAN[w.class]) or fam == "Felhunter") then return end
        if fam == "Felhunter" then w.name = w.name or fam end
    end
    -- (one with someone else targeted wasn't after you)
    local ok, t = pcall(UnitIsUnit, unit .. "target", "player")
    if ok and Plain(t) == false then return end
    casts[#casts + 1] = { at = now, sure = sure, what = sure and NameOf(id) or nil, w = w }
end
-- the news for you, your target (always) or another (your dispel on its way)
local function Heard(unit, info)
    local cache = auras[unit]
    if not cache then return end
    if type(info) ~= "table" or (Can(info.isFullUpdate) and info.isFullUpdate == true) then ReadAll(unit) return end
    local added   -- (made only when one came: most news in a fight is a time changing, nothing new)
    for _, a in ipairs(List(info.addedAuras) or NONE) do
        local inst = type(a) == "table" and Plain(a.auraInstanceID)
        if inst then
            local x = Fill(Info(a), cache[inst])
            cache[inst] = x
            if x and x.help ~= false then
                added = added or { names = {}, ids = {} }
                added.any = true
                if x.name then added.names[x.name] = true end
                if x.id then added.ids[x.id] = true end
            end
        end
    end
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
    for _, inst in ipairs(List(info.updatedAuraInstanceIDs) or NONE) do
        inst = Plain(inst)
        if inst and get then
            local ok, a = pcall(get, unit, inst)
            if ok and type(a) == "table" then
                local old = cache[inst]
                if old then Renew(old, a) else cache[inst] = Info(a) end
            end
        end
    end
    for _, inst in ipairs(List(info.removedAuraInstanceIDs) or NONE) do
        inst = Plain(inst)
        if inst then
            local x = cache[inst]
            cache[inst] = nil
            Gone(unit, inst, x, added)
        end
    end
end

-- your dispel: what's on those it could hit, read as you cast it (your target's is kept up anyway)
local arm = CreateFrame("Frame")
local OTHERS = { "focus", "mouseover", "pet", "party1", "party2", "party3", "party4" }
local function Disarm()
    armed = nil
    arm:UnregisterEvent("UNIT_AURA")
end
local function Arm(guid, id, toName)
    if armed and guid and armed.guid == guid then return armed end
    local a = { guid = guid, at = GetTime(), got = {}, seen = {}, byInst = {}, what = NameOf(id) }
    local units = {}
    for _, u in ipairs(OTHERS) do units[#units + 1] = u end
    -- the one it was cast at, by name (a raid member clicked on their frame)
    toName = Plain(toName)
    if type(toName) == "string" and toName ~= "" then
        toName = toName:match("^[^-]+")
        if IsInRaid and IsInRaid() then
            for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do units[#units + 1] = "raid" .. i end
        end
    else
        toName = nil
    end
    for _, u in ipairs(units) do
        if Plain(UnitExists(u)) == true then
            local n = Plain((UnitName(u)))
            local raid = u:find("^raid")
            if not raid or (toName and n == toName) then
                if toName and n == toName then a.unit = u end
                local t = Read(u)
                for inst, x in pairs(t) do a.byInst[inst] = { info = x, unit = u } end
            end
        end
    end
    if not a.unit and toName and Plain((UnitName("target"))) == toName then a.unit = "target" end
    armed = a
    pcall(arm.RegisterEvent, arm, "UNIT_AURA")
    C_Timer.After(3, function() if armed == a then Disarm() end end)
    return a
end
local function Report(a)
    if armed ~= a then return end
    Disarm()
    if #a.got == 0 then Note("Your " .. (a.what or "dispel") .. " took off nothing that WatchX could see.") return end
    for _, g in ipairs(a.got) do
        Note("Your " .. (a.what or "dispel") .. " took " .. tostring(g.x and g.x.name or "?") .. " off " .. tostring(g.w.name or "?") .. ".")
        Add("out", g.x, g.w)
    end
end
arm:SetScript("OnEvent", function(_, _, unit, info)
    if not armed or unit == "player" or unit == "target" or type(info) ~= "table" then return end
    for _, inst in ipairs(List(info.removedAuraInstanceIDs) or NONE) do
        inst = Plain(inst)
        if inst then ns.Safe("dispels", Gone, unit, inst, nil, nil) end
    end
end)

-- a buff you took off yourself isn't a dispel
for _, n in ipairs({ "CancelUnitBuff", "CancelSpellByName", "CancelShapeshiftForm" }) do
    if type(_G[n]) == "function" then pcall(hooksecurefunc, n, function() cancelAt = GetTime() end) end
end
if C_UnitAuras and type(C_UnitAuras.CancelAuraByAuraInstanceID) == "function" then
    pcall(hooksecurefunc, C_UnitAuras, "CancelAuraByAuraInstanceID", function() cancelAt = GetTime() end)
end

local ev = CreateFrame("Frame")
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player", "target") else pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED",
        "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START" }) do
    pcall(ev.RegisterEvent, ev, e)
end
-- (only your own of these are read: not every unit's, dozens a second in a battleground)
for _, e in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_FAILED_QUIET" }) do
    if not (ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, e, "player")) then pcall(ev.RegisterEvent, ev, e) end
end
-- (every unit's: a cast an enemy broke off never ends, so its start must be forgotten – no more of them than starts;
--  and a nameplate gone: the next enemy on that plate didn't start the last one's cast)
pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_INTERRUPTED")
pcall(ev.RegisterEvent, ev, "NAME_PLATE_UNIT_REMOVED")
-- an enemy's cast is only read on these (your target, focus, mouseover, a nameplate): every other unit's goes no further
local function Seen(u)
    return u == "target" or u == "focus" or u == "mouseover" or (type(u) == "string" and u:byte(1) == 110 and u:find("^nameplate%d+$") ~= nil)
end
ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4)
    if not On() then return end
    if e == "UNIT_SPELLCAST_SUCCEEDED" then   -- unit, castGUID, spellID
        if a1 == "player" or a1 == "pet" then
            if a1 == "player" then mineAt = GetTime() end
            local id = SpellOf(a3, a2)
            if OnOut() and IsMine(id) then
                ns.Safe("dispels", function()
                    local a = Arm(Plain(a2), id)
                    a.done = true
                    C_Timer.After(0.6, function() ns.Safe("dispels", Report, a) end)
                end)
            end
        elseif Seen(a1) and OnIn() then
            ns.Safe("dispels", EnemyCast, a1, a2, a3)
        end
    elseif e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_CHANNEL_START" then
        if Seen(a1) then starts[a1] = GetTime() end
    elseif e == "UNIT_AURA" then
        if a1 == "player" or a1 == "target" then ns.Safe("dispels", Heard, a1, a2) end
    elseif e == "UNIT_SPELLCAST_SENT" then   -- unit, target's name, castGUID, spellID
        if a1 == "player" then
            mineAt = GetTime()
            local id = SpellOf(a4, a3)
            if OnOut() and IsMine(id) then ns.Safe("dispels", Arm, Plain(a3), id, a2) end
        end
    elseif e == "PLAYER_TARGET_CHANGED" then
        auras.target = {}
        if Plain(UnitExists("target")) == true then ns.Safe("dispels", ReadAll, "target") end
    elseif e == "PLAYER_ENTERING_WORLD" or e == "PLAYER_REGEN_ENABLED" then
        ns.Safe("dispels", ReadAll, "player")
    elseif e == "NAME_PLATE_UNIT_REMOVED" or (e == "UNIT_SPELLCAST_INTERRUPTED" and a1 ~= "player") then
        if type(a1) == "string" then starts[a1] = nil end
    elseif a1 == "player" then   -- failed, interrupted: nothing went
        local g = Plain(a2)
        if armed and not armed.done and g and armed.guid == g then Disarm() end
    end
end)

-- /wx dispel: a test of both · /wx dispel why: what it heard lately, and why each was or wasn't shown
function ns.DispelTest()
    Add("out", { name = "Blessing of Freedom", id = 1044 }, { name = "Enemy 3", class = "PALADIN", player = true, hostile = true })
    C_Timer.After(0.7, function()
        ns.Safe("dispels", Add, "in", { name = "Ice Barrier", id = 11426 }, { name = "Enemy 2", class = "PRIEST", player = true, hostile = true })
    end)
end
function ns.DispelWhy()
    local P = function(t) ns.Print("|cffffd100dispels|r " .. t) end
    P("Dispels are " .. (On() and "on" or "off") .. ". Your dispels " .. (OnOut() and "show" or "don't show")
        .. ", and dispels off you " .. (OnIn() and "show." or "don't."))
    local n = 0
    for _ in pairs(auras.player) do n = n + 1 end
    P(("WatchX knows %d of your auras and saw %d enemy %s that could be a dispel in the last 2 s."):format(n, #casts, #casts == 1 and "cast" or "casts"))
    if #log == 0 then P("Nothing noted yet.") end
    for _, l in ipairs(log) do P(l) end
end
function ns.DispelMove(on)
    if on then
        if not On() then return end
        if not fr then Build() end
        fr.moving = true
        local samples = { { "out", { name = "Blessing of Freedom", id = 1044 }, { name = "Enemy 3", class = "PALADIN", player = true, hostile = true } },
                          { "in", { name = "Ice Barrier", id = 11426 }, { name = "Enemy 2", class = "PRIEST", player = true, hostile = true } },
                          { "out", { name = "Polymorph", id = 118 }, { name = "Player 2", class = "WARRIOR", player = true } },
                          { "in", { name = "Power Word: Fortitude", id = 1243 }, { name = "Enemy 1", class = "SHAMAN", player = true, hostile = true } } }
        for i, r in ipairs(rows) do
            r.anim:Stop()
            local s = samples[i]
            if s then
                r.text:SetText(Text(s[1], s[2], s[3]))
                r.icon:SetTexture(IconOf(s[2].id) or "Interface\\Icons\\Spell_Holy_DispelMagic")
                r.t = 100 - i
                r:SetAlpha(1)
                r:Show()
            else
                r:Hide()
            end
        end
        Layout()
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or MakeLabel("WatchXDispelsLabel")
        label:Set(fr, Title())
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr.moving = nil
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        for _, r in ipairs(rows) do r.anim:Stop(); r:Hide() end
    end
end
ns.DispelSeen = function() return log end
