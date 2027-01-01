-- WatchX – Enemy cooldowns: a bar of the cooldowns enemy players have used, each with its time until it's back.
-- Forever hides enemy casts from addons, so a cooldown shows when it leaves a mark WatchX can read:
--   · a buff on them (Ice Block, Divine Shield, Evasion, Sprint, Blessing of Freedom …) – the game's news of their
--     buffs, in a fight too (seen in game) – and what's on them when their nameplate comes (WatchX.lua: e.cds);
--   · a debuff they put on you or your group, when the game names who (WatchX.lua);
--   · a stun, fear or silence on you – the game's loss of control: the spell, not who. It goes to the one enemy of that
--     class in sight; with none or several, to the class alone ("Rogue");
--   · an interrupt on you – the game names who did it.
-- The cooldowns are kept on each enemy (e.cds – their nameplates show them too); this file is the bar, and the loss of
-- control and interrupt news. Nothing each frame: the game's cooldown shade turns, a 1 s timer runs only while one is up.
local _, ns = ...

local C = {}
ns.EnemyCds = C

local SIGHT = 10        -- s: still "in sight" this long after their nameplate went (a pillar, a corner) – yours: enemyCdsSight
local GAP = 4
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d, e, g, h = pcall(f, ...)
    if ok then return a, b, c, d, e, g, h end
end
local function Opt(k, def) local d = db() if not d or d[k] == nil then return def end return d[k] end

function C.On() return db() ~= nil and Opt("enemyCds", true) ~= false end
function C.Near() return Opt("enemyCdsNear", true) ~= false end
function C.Size() return math.max(20, math.min(64, tonumber(Opt("enemyCdsSize")) or 34)) end
function C.PerRow() return math.max(3, math.min(20, tonumber(Opt("enemyCdsRow")) or 10)) end
function C.Most() return math.max(3, math.min(40, tonumber(Opt("enemyCdsMax")) or 20)) end
local function Names() return Opt("enemyCdsNames", true) ~= false end
-- how long theirs stay after they're out of sight (0 – 60 s), and the longest one stays on the bar (0: till it's back)
function C.SightSecs() return math.max(0, math.min(60, tonumber(Opt("enemyCdsSight")) or SIGHT)) end
C.STAY = { 0, 15, 30, 60, 120, 180, 300, 600 }
function C.Stay() return math.max(0, math.min(600, tonumber(Opt("enemyCdsStay")) or 0)) end
function C.StayText(v)
    v = v or C.Stay()
    if v <= 0 then return "Till it's back" end
    return v < 60 and (v .. " s") or ((v / 60) .. " min")
end

-- Which ones you follow (on the bar and their nameplates): every one WatchX knows, by class – all on to begin with;
-- the ones you switch off in enemyCdsOff (by name). The PvP trinket's buffs are one: "PvP Trinket". Any other spell
-- with a cooldown (the game's own length for it): enemyCdsOthers.
C.GROUPS = {
    { "WARRIOR", { "Pummel", "Shield Bash", "Intimidating Shout", "Charge", "Intercept", "Disarm", "Concussion Blow",
        "Berserker Rage", "Bloodrage", "Death Wish", "Recklessness", "Shield Wall", "Retaliation", "Last Stand", "Sweeping Strikes" } },
    { "ROGUE", { "Kick", "Gouge", "Kidney Shot", "Blind", "Vanish", "Evasion", "Sprint", "Cold Blood", "Preparation",
        "Adrenaline Rush", "Blade Flurry", "Premeditation", "Distract", "Ghostly Strike" } },
    { "MAGE", { "Counterspell", "Blink", "Frost Nova", "Cone of Cold", "Blast Wave", "Ice Block", "Cold Snap",
        "Presence of Mind", "Arcane Power", "Combustion", "Ice Barrier", "Fire Ward", "Frost Ward", "Evocation" } },
    { "PRIEST", { "Psychic Scream", "Silence", "Fear Ward", "Power Infusion", "Inner Focus", "Desperate Prayer", "Fade" } },
    { "WARLOCK", { "Death Coil", "Howl of Terror", "Spell Lock", "Shadowburn", "Conflagrate", "Amplify Curse", "Fel Domination" } },
    { "HUNTER", { "Scatter Shot", "Wyvern Sting", "Freezing Trap", "Frost Trap", "Concussive Shot", "Intimidation",
        "Deterrence", "Feign Death", "Bestial Wrath", "Rapid Fire" } },
    { "DRUID", { "Bash", "Feral Charge", "Nature's Swiftness", "Innervate", "Barkskin", "Frenzied Regeneration", "Dash", "Swiftmend" } },
    { "PALADIN", { "Hammer of Justice", "Repentance", "Blessing of Protection", "Blessing of Freedom", "Divine Shield",
        "Divine Protection", "Divine Favor", "Lay on Hands" } },
    { "SHAMAN", { "Grounding Totem", "Earthbind Totem", "Mana Tide Totem", "Elemental Mastery", "Reincarnation" } },
    { "OTHER", { "PvP Trinket", "Will of the Forsaken", "Escape Artist", "Stoneform", "War Stomp", "Berserking",
        "Perception", "Blood Fury", "Shadowmeld" } },
}
local known
local function Known()
    if known then return known end
    known = {}
    for _, g in ipairs(C.GROUPS) do for _, n in ipairs(g[2]) do known[n] = g[1] end end
    return known
end
-- its name in the list (the trinket's buffs: the trinket)
function C.Key(name)
    if type(name) == "string" and name:find("^Immune ") then return "PvP Trinket" end
    return name
end
function C.Wanted(name)
    local k = C.Key(name)
    if type(k) ~= "string" then return false end
    local off = Opt("enemyCdsOff")
    if type(off) == "table" and off[k] then return false end
    if not Known()[k] and Opt("enemyCdsOthers", true) == false then return false end
    return true
end
ns.EnemyCdWanted = C.Wanted   -- (their nameplates: the same ones)
-- your own time for one (talents make some shorter): enemyCdsTime[name] = seconds; none: WatchX's own
function C.OwnTime(name)
    local t = Opt("enemyCdsTime")
    local v = type(t) == "table" and tonumber(t[C.Key(name)]) or nil
    return v and v >= 1 and v or nil
end
ns.EnemyCdTime = C.OwnTime   -- (ns.CooldownOf: a use from now on takes it)
function C.SetTime(name, secs)
    local d = db()
    if not d then return end
    if type(d.enemyCdsTime) ~= "table" then d.enemyCdsTime = {} end
    d.enemyCdsTime[C.Key(name)] = secs
    if not next(d.enemyCdsTime) then d.enemyCdsTime = nil end
end
-- WatchX's own time for one (the PvP trinket's: 5 min)
function C.BaseTime(name)
    local k = C.Key(name)
    return (ns.COOLDOWNS and ns.COOLDOWNS[k]) or (k == "PvP Trinket" and 300) or nil
end
-- "90", "90s", "5m", "1m30", "1:30", "1.5m", "1h": seconds (1 s – 2 h); nil when it can't be read
function C.ParseTime(s)
    s = tostring(s or ""):lower():gsub("%s", "")
    local v
    local m, sec = s:match("^(%d+):(%d%d?)$")
    if m then v = tonumber(m) * 60 + tonumber(sec) end
    if not v then local n = s:match("^(%d+%.?%d*)s?$"); v = n and tonumber(n) end
    if not v then local n = s:match("^(%d+%.?%d*)m$"); v = n and tonumber(n) * 60 end
    if not v then local n = s:match("^(%d+%.?%d*)h$"); v = n and tonumber(n) * 3600 end
    if not v then
        local a, b = s:match("^(%d+)m(%d+)s?$")
        if a then v = tonumber(a) * 60 + tonumber(b) end
    end
    if not v then return nil end
    v = math.floor(v + 0.5)
    return (v >= 1 and v <= 7200) and v or nil
end
function C.Dur(v)
    if v >= 3600 and v % 3600 == 0 then return (v / 3600) .. "h" end
    if v >= 60 then return v % 60 == 0 and ((v / 60) .. "m") or (math.floor(v / 60) .. "m" .. (v % 60) .. "s") end
    return v .. "s"
end
function C.SetWanted(name, on)
    local d = db()
    if not d then return end
    if type(d.enemyCdsOff) ~= "table" then d.enemyCdsOff = {} end
    d.enemyCdsOff[C.Key(name)] = (not on) or nil
    if not next(d.enemyCdsOff) then d.enemyCdsOff = nil end
end

local function SpellName(id)
    local n = C_Spell and C_Spell.GetSpellName and Call(C_Spell.GetSpellName, id)
    if n == nil and GetSpellInfo then n = (Call(GetSpellInfo, id)) end
    n = Plain(n)
    return type(n) == "string" and n ~= "" and n or nil
end
local function SpellIcon(id)
    local t = C_Spell and C_Spell.GetSpellTexture and Call(C_Spell.GetSpellTexture, id)
    if t == nil and GetSpellTexture then t = Call(GetSpellTexture, id) end
    return Plain(t)
end
local function ClassRGB(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return c.r, c.g, c.b end
    return 0.6, 0.6, 0.6
end
local function ClassName(cls)
    local n = cls and LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]
    return n or (cls and (cls:sub(1, 1) .. cls:sub(2):lower())) or "?"
end

-- whose a stun, fear, silence or interrupt on you is (by the ability's name – a debuff's own name goes through
-- ns.DEBUFF_OF first: Charge Stun is his Charge)
C.CLASS_OF = {
    ["Kidney Shot"] = "ROGUE", Gouge = "ROGUE", Blind = "ROGUE", Kick = "ROGUE",
    ["Intimidating Shout"] = "WARRIOR", ["Concussion Blow"] = "WARRIOR", Charge = "WARRIOR", Intercept = "WARRIOR",
    Pummel = "WARRIOR", ["Shield Bash"] = "WARRIOR", Disarm = "WARRIOR",
    Counterspell = "MAGE", ["Frost Nova"] = "MAGE", ["Blast Wave"] = "MAGE", ["Cone of Cold"] = "MAGE",
    ["Psychic Scream"] = "PRIEST", Silence = "PRIEST",
    ["Death Coil"] = "WARLOCK", ["Howl of Terror"] = "WARLOCK", ["Spell Lock"] = "WARLOCK",
    ["Scatter Shot"] = "HUNTER", ["Wyvern Sting"] = "HUNTER", ["Freezing Trap"] = "HUNTER", Intimidation = "HUNTER",
    ["Concussive Shot"] = "HUNTER",
    Bash = "DRUID", ["Feral Charge"] = "DRUID",
    ["Hammer of Justice"] = "PALADIN", Repentance = "PALADIN",
    ["Earthbind Totem"] = "SHAMAN",
}

-- ---------------------------------------------------------------- who's in sight
C.sight, C.classSight = {}, {}   -- key / class -> GetTime() last on a nameplate, your target or focus
C.anon = {}                      -- class -> { name = "Rogue", class, cds } – a use nobody was seen doing
local function Enemy(u)
    if Plain(UnitExists(u)) ~= true or Plain(UnitIsPlayer(u)) ~= true then return nil end
    if not (ns.IsHostilePlayer and ns.IsHostilePlayer(u)) then return nil end
    local key, display, first = ns.PlayerKey and ns.PlayerKey(u)
    if not key then return nil end
    local _, cls = UnitClass(u)
    return key, Plain(cls), display, first
end
local UNITS, done = { [0] = "target" }, {}   -- (made once: this runs on every enemy trick seen)
for i = 1, 40 do UNITS[i] = "nameplate" .. i end
local function EachEnemy(fn)
    for k in pairs(done) do done[k] = nil end
    for i = 0, 40 do
        local u = UNITS[i]
        local key, cls, display, first = Enemy(u)
        if key and not done[key] then done[key] = true; fn(u, key, cls, display, first) end
    end
    local key, cls, display, first = Enemy("focus")
    if key and not done[key] then fn("focus", key, cls, display, first) end
end
local lookAt = 0   -- (C.Look's own: the one function below, not a new one at every look)
local function InSight(_, key, cls)
    C.sight[key] = lookAt
    if cls then C.classSight[cls] = lookAt end
end
function C.Look()
    lookAt = GetTime()
    C.lookDue = nil
    EachEnemy(InSight)
end

-- ---------------------------------------------------------------- what's up
local function Entries(fn)
    for n = 1, 2 do   -- (the Enemies list, then those kept for their nameplate only: no list made for the two)
        local list
        if n == 1 then list = ns.nearby else list = ns.plateOnly end
        if list then
            for key, e in pairs(list) do if type(e) == "table" and e.cds then fn(key, e) end end
        end
    end
end
-- one on the bar now: not back yet, one you follow, and not up longer than you want it
function C.Shows(c, now)
    now = now or GetTime()
    if not (c.untilT and c.untilT > now) or not C.Wanted(c.label) then return false end
    local stay = C.Stay()
    return stay <= 0 or now - (c.at or now) <= stay
end
-- every cooldown that isn't back yet (in sight only, unless that's off): { e, c }, the soonest back first
function C.Active()
    local now, out, seen = GetTime(), {}, {}
    local near = C.Near()
    local sight = C.SightSecs()
    local function add(key, e)
        for _, c in pairs(e.cds or {}) do
            local id = key .. "\1" .. tostring(c.label)
            if C.Shows(c, now) and not seen[id] then seen[id] = true; out[#out + 1] = { e = e, c = c } end
        end
    end
    Entries(function(key, e)
        if not near or now - (C.sight[key] or -999) <= sight then add(key, e) end
    end)
    for cls, e in pairs(C.anon) do
        if not near or now - (C.classSight[cls] or -999) <= sight then add("?" .. cls, e) end
    end
    table.sort(out, function(a, b)
        if a.c.untilT ~= b.c.untilT then return a.c.untilT < b.c.untilT end
        return tostring(a.c.label) < tostring(b.c.label)
    end)
    return out
end

-- a cooldown on e (a known enemy or a class alone): false when it's the same use again, or over already
local function Put(e, id, name, start, secs, how)
    local now = GetTime()
    if start + secs <= now then return false end
    e.cds = e.cds or {}
    local old = e.cds[name]
    if old and math.abs((old.at or 0) - start) < 2 then return false end
    local c = { label = name, spell = id, untilT = start + secs, dur = secs, at = start }
    e.cds[name], e.cdLatest = c, c
    if ns.cardSeen then   -- (/wx cards: how they're seen)
        local by = ns.cardSeen.tricksBy or {}
        ns.cardSeen.tricksBy = by
        by[how] = (by[how] or 0) + 1
    end
    return true
end
local function EntryFor(key, display, cls)
    local e = (ns.nearby and ns.nearby[key]) or (ns.plateOnly and ns.plateOnly[key])
    if not e then
        ns.plateOnly = ns.plateOnly or {}
        e = { key = key, name = display or key, class = cls }
        ns.plateOnly[key] = e
    end
    e.class = e.class or cls
    return e
end
local function Changed()
    if ns.UpdatePlates then ns.Safe("nameplate icons", ns.UpdatePlates) end
    C.Paint()
end

-- ---------------------------------------------------------------- loss of control and interrupts on you
local locSeen, kicked, pending = {}, nil, nil
-- the GUID an interrupt names: its player's key, name and class
local function FromGUID(guid)
    if type(guid) ~= "string" or guid == "" or not GetPlayerInfoByGUID then return nil end
    local _, cls, _, _, _, name, realm = Call(GetPlayerInfoByGUID, guid)
    name, realm, cls = Plain(name), Plain(realm), Plain(cls)
    if type(name) ~= "string" or name == "" then return nil end
    if type(realm) == "string" and realm ~= "" and not name:find(" ") then return name .. "-" .. realm, name .. " " .. realm, cls end
    return (name:gsub("%s+", "-")), name, cls
end
ns.PlayerOfGuid = FromGUID   -- (a kill's GUID: who, when they were never on a nameplate)
-- one effect on you: its cooldown started then – whose: named (an interrupt), else the one of that class in sight
function C.FromLoss(id, start, interrupt, guid)
    local name = SpellName(id)
    if not name then return false end
    name = (ns.DEBUFF_OF and ns.DEBUFF_OF[name]) or name
    local secs = ns.CooldownOf and ns.CooldownOf(id, name)
    if not secs then return false end
    local key, display, cls
    if guid then key, display, cls = FromGUID(guid) end
    cls = cls or C.CLASS_OF[name]
    if not key and cls then   -- the one enemy of that class in sight
        local n = 0
        EachEnemy(function(_, k, c, d) if c == cls then n = n + 1; key, display = k, d end end)
        if n ~= 1 then key, display = nil, nil end
    end
    local e
    if key then
        e = EntryFor(key, display, cls)
        C.sight[key] = GetTime()
    elseif cls then
        e = C.anon[cls] or { key = "?" .. cls, name = ClassName(cls), class = cls, anon = true }
        C.anon[cls] = e
        C.classSight[cls] = GetTime()
    else
        return false
    end
    local new = Put(e, id, name, start, secs, interrupt and "interrupt" or "cc")
    if new then Changed() end
    return new
end
function C.OnLoss()
    local L = C_LossOfControl
    if not (L and L.GetActiveLossOfControlData) then return end
    local now = GetTime()
    local n = tonumber(Plain(Call(L.GetActiveLossOfControlDataCount))) or 0
    for i = 1, math.min(n, 10) do
        local d = Plain(Call(L.GetActiveLossOfControlData, i))
        if type(d) == "table" then
            local id, start, typ = Plain(d.spellID), tonumber(Plain(d.startTime)), Plain(d.locType)
            if type(id) == "number" then
                start = start and math.min(start, now) or now
                local stamp = id .. ":" .. math.floor(start * 10 + 0.5)
                if not locSeen[stamp] then
                    locSeen[stamp] = now
                    local interrupt = typ == "SCHOOL_INTERRUPT"
                    local guid = interrupt and kicked and math.abs(kicked.at - now) <= 1.5 and kicked.guid or nil
                    if guid then kicked = nil end
                    C.FromLoss(id, start, interrupt, guid)
                    if interrupt and not guid then pending = { id = id, start = start, at = now } end
                end
            end
        end
    end
    for k, at in pairs(locSeen) do if now - at > 60 then locSeen[k] = nil end end
end
-- your cast was cut: the game names who (sent 3–4 times for one: once each cast)
function C.OnInterrupted(unit, castGUID, guid)
    if unit ~= "player" then return end
    guid = Plain(guid)
    if type(guid) ~= "string" or guid == "" then return end
    local now = GetTime()
    castGUID = Plain(castGUID)
    if kicked and kicked.cast ~= nil and kicked.cast == castGUID and now - kicked.at <= 2 then return end
    kicked = { guid = guid, at = now, cast = castGUID }
    if pending and now - pending.at <= 1.5 then   -- (its loss of control came first: now we know whose)
        local p = pending
        pending = nil
        for _, cls in pairs(C.anon) do if cls.cds then
            local name = SpellName(p.id)
            name = name and ((ns.DEBUFF_OF and ns.DEBUFF_OF[name]) or name)
            local c = name and cls.cds[name]
            if c and math.abs((c.at or 0) - p.start) < 0.5 then cls.cds[name] = nil end
        end end
        kicked = nil
        C.FromLoss(p.id, p.start, true, guid)
    end
end

-- ---------------------------------------------------------------- the bar
local bar, label, ticker
local icons = {}
local demo, demoUntil = nil, 0
local function Font(fs, size)
    local e = ns.BarFontEntry and ns.BarFontKey and ns.BarFontEntry(ns.BarFontKey())
    local file = e and ns.BarFontFile and ns.BarFontFile(e) or STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    local ok, set = pcall(fs.SetFont, fs, file, size + (e and e.plus or 0), "OUTLINE")
    if not ok or set == false then pcall(fs.SetFont, fs, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "OUTLINE") end
end
local function Moving() return ns.IsMoving and ns.IsMoving() end
local function Label()
    if label and bar then
        label:Set(bar, "|cffffd100Enemy cooldowns|r · drag to move · wheel: size (" .. C.Size() .. ")")
    end
end
local function Build()
    if bar then return bar end
    local K = ns.Kit
    bar = CreateFrame("Frame", "WatchXEnemyCds", UIParent)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:SetSize(C.PerRow() * (C.Size() + GAP), C.Size())
    K.LoadPoint(bar, "enemyCdsPoint", { "CENTER", "CENTER", 0, 230 })
    -- (hung by its top: a second row grows down from it, the first stays where it is)
    local p, rel = bar:GetPoint()
    if p and not p:find("TOP") and (rel == nil or rel == UIParent) then
        local l, r, t = bar:GetLeft(), bar:GetRight(), bar:GetTop()
        if l and r and t then
            local sc = bar:GetScale() or 1
            bar:ClearAllPoints()
            bar:SetPoint("TOP", UIParent, "CENTER", (l + r) / 2 - UIParent:GetWidth() / 2 / sc, t - UIParent:GetHeight() / 2 / sc)
        end
    end
    if ns.pointFrames then ns.pointFrames[bar] = "enemyCdsPoint" end
    bar:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(bar) end
    bar:SetScript("OnDragStart", function(self) if Moving() then self.dragging = true; self:StartMoving() end end)
    bar:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "enemyCdsPoint")
    end)
    bar:SetScript("OnMouseWheel", function(self, delta)   -- unlocked: its size
        if not Moving() then return end
        db().enemyCdsSize = math.max(20, math.min(64, C.Size() + (delta > 0 and 2 or -2)))
        C.Paint()
        K.SavePoint(self, "enemyCdsPoint")
        Label()
    end)
    bar:EnableMouse(false)
    bar:Hide()
    return bar
end
local function Icon(i)
    if icons[i] then return icons[i] end
    local b = CreateFrame("Frame", nil, bar)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -2, 2)
    b.edge:SetPoint("BOTTOMRIGHT", 2, -2)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then
        cd:SetAllPoints()
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
        if cd.SetHideCountdownNumbers then cd:SetHideCountdownNumbers(true) end   -- (our own, in the bars' font)
        b.cd = cd
    end
    b.top = CreateFrame("Frame", nil, b)   -- (over the shade)
    b.top:SetAllPoints()
    b.top:SetFrameLevel(b:GetFrameLevel() + 4)
    b.time = b.top:CreateFontString(nil, "OVERLAY")
    b.time:SetPoint("CENTER", b, "CENTER", 0, 0)
    b.name = b.top:CreateFontString(nil, "OVERLAY")
    b.name:SetPoint("BOTTOM", b, "TOP", 0, 2)
    b.name:SetWordWrap(false)
    b.flash = b.top:CreateTexture(nil, "OVERLAY")   -- a gold flash when it's new
    b.flash:SetPoint("TOPLEFT", -3, 3)
    b.flash:SetPoint("BOTTOMRIGHT", 3, -3)
    b.flash:SetColorTexture(1, 0.82, 0, 0.7)
    b.flash:SetBlendMode("ADD")
    b.flash:SetAlpha(0)
    local ag = b.flash:CreateAnimationGroup()
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(1.2)
    ag:SetScript("OnFinished", function() b.flash:SetAlpha(0) end)
    b.flashAnim = ag
    icons[i] = b
    return b
end
local function Left(secs)
    if secs >= 60 then return math.ceil(secs / 60) .. "m" end
    return tostring(math.ceil(secs))
end
-- made-up ones: for the test (counting down) and while unlocked (still)
local function Demo()
    local now = GetTime()
    if demo and (Moving() or now < demoUntil) then
        if not Moving() then   -- (the test: one back is gone from it, as in a fight – not counting on below 0)
            for i = #demo, 1, -1 do if demo[i].c.untilT <= now then table.remove(demo, i) end end
        end
        return demo
    end
    local function one(first, cls, label, icon, used, dur)
        return { e = { name = first, first = first, class = cls, sample = true },
                 c = { label = label, icon = icon, at = now - used, dur = dur, untilT = now - used + dur } }
    end
    demo = {
        one("Shixa", "ROGUE", "Kick", "Interface\\Icons\\Ability_Kick", 4, 10),
        one("Vel", "MAGE", "Counterspell", "Interface\\Icons\\Spell_Frost_IceShock", 6, 30),
        one("Morn", "PRIEST", "Psychic Scream", "Interface\\Icons\\Spell_Shadow_PsychicScream", 2, 30),
        one("Shixa", "ROGUE", "Blind", "Interface\\Icons\\Spell_Shadow_MindSteal", 30, 300),
        one("Aldric", "PALADIN", "Divine Shield", "Interface\\Icons\\Spell_Holy_DivineIntervention", 10, 300),
        one("Vel", "MAGE", "Ice Block", "Interface\\Icons\\Spell_Frost_Frost", 60, 300),
    }
    table.sort(demo, function(a, b) return a.c.untilT < b.c.untilT end)
    return demo
end
local function StopTicker() if ticker then ticker:Cancel(); ticker = nil end end
local function StartTicker()
    if ticker or not (C_Timer and C_Timer.NewTicker) then return end
    ticker = C_Timer.NewTicker(1, function() ns.Safe("enemy cooldowns", C.Tick) end)
end
function C.Tick()
    C.Look()
    C.Paint(true)
end
function C.Paint(fromTick)
    if not C.On() and GetTime() >= demoUntil then   -- (off: only the test shows it)
        if bar then bar:Hide() end
        StopTicker()
        return
    end
    Build()
    local now, moving = GetTime(), Moving()
    local list
    if moving or now < demoUntil then list = Demo() else
        -- (42 units asked at each look: at a paint only when a nameplate, your target or focus changed since the
        -- last one, or half a second went – the bar is painted at every enemy trick seen)
        if not fromTick and (C.lookDue or now - lookAt >= 0.5) then C.Look() end
        list = C.Active()
    end
    local s, per, most = C.Size(), C.PerRow(), C.Most()
    local nameH = Names() and 12 or 0
    local W = per * (s + GAP) - GAP
    local n = math.min(#list, most)
    local rows = math.max(1, math.ceil(n / per))   -- (all its rows in it: kept on the screen, moved and snapped whole)
    bar:SetSize(W, rows * (s + nameH) + (rows - 1) * GAP)
    for i = 1, n do
        local it, b = list[i], Icon(i)
        local row, col = math.floor((i - 1) / per), (i - 1) % per
        local inRow = math.min(per, n - row * per)
        local x0 = (W - (inRow * (s + GAP) - GAP)) / 2
        b:SetSize(s, s)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", bar, "TOPLEFT", x0 + col * (s + GAP), -nameH - row * (s + nameH + GAP))
        local c, e = it.c, it.e
        b.icon:SetTexture(c.icon or (c.spell and SpellIcon(c.spell)) or QUESTION)
        local r, g, bl = ClassRGB(e.class)
        b.edge:SetColorTexture(r, g, bl, 1)
        if b.fontSize ~= s or b.fontKey ~= (ns.BarFontKey and ns.BarFontKey()) then
            b.fontSize, b.fontKey = s, ns.BarFontKey and ns.BarFontKey()
            Font(b.time, math.max(9, math.floor(s * 0.42)))
            Font(b.name, 9)
        end
        b.name:SetWidth(s + GAP)
        b.name:SetShown(nameH > 0)
        b.name:SetText(e.anon and e.name or (e.first or (tostring(e.name or ""):match("^(%S+)")) or ""))
        b.name:SetTextColor(r, g, bl)
        local left = c.untilT - now
        b.time:SetText(moving and "" or Left(left))
        if left <= 5 then b.time:SetTextColor(1, 0.35, 0.3) else b.time:SetTextColor(1, 1, 1) end   -- (red: nearly back)
        if b.cd and (b.at ~= c.at or b.spellLabel ~= c.label or b.who ~= e) then
            b.at, b.spellLabel, b.who = c.at, c.label, e
            pcall(b.cd.SetCooldown, b.cd, c.untilT - c.dur, c.dur)
        end
        if not c.flashed and not e.sample then c.flashed = true; b.flashAnim:Stop(); b.flash:SetAlpha(1); b.flashAnim:Play() end
        b.c, b.e = c, e
        b:Show()
    end
    for i = n + 1, #icons do icons[i]:Hide(); icons[i].c, icons[i].e = nil, nil end
    bar:SetShown(n > 0 or moving)
    if n > 0 and not moving then StartTicker() else StopTicker() end
    -- (nothing shown, but some still running out of sight: look again now and then – a slow tick)
    if n == 0 and not moving then
        local any = false
        Entries(function(_, e) for _, c in pairs(e.cds or {}) do if C.Shows(c, now) then any = true end end end)
        if not any then for _, e in pairs(C.anon) do for _, c in pairs(e.cds or {}) do if C.Shows(c, now) then any = true end end end end
        if any then StartTicker() end
    end
end
C.Frame = function() return bar end   -- (tests)
C.Icons = function() return icons end

-- Unlock bars: made-up ones, drag it, the wheel for its size
function C.Move(on)
    if on then
        if not C.On() then return end
        Build()
        bar:EnableMouse(true)
        bar:EnableMouseWheel(true)
        label = label or ns.Kit.MakeLabel("WatchXEnemyCdsLabel")
        C.Paint()
        Label()
    elseif bar then
        if bar.dragging then bar.dragging = nil; bar:StopMovingOrSizing() end
        bar:EnableMouse(false)
        bar:EnableMouseWheel(false)
        if label then label:Hide() end
        C.Paint()
    end
end
ns.EnemyCdsMove = C.Move

-- /wx cds: a test for 20 s
function C.Demo()   -- (switched off: shown for the test all the same – not switched on for good)
    if Moving() and ns.StopMove then ns.StopMove() end
    demo, demoUntil = nil, GetTime() + 20
    Demo()
    C.Paint()
    if C_Timer then C_Timer.After(20.2, function() ns.Safe("enemy cooldowns", C.Paint) end) end
    ns.Print("The enemy cooldowns bar shows a test for 20 seconds. Move it with Unlock bars, and scroll on it to change its size.")
end
function C.Set(v)
    db().enemyCds = v and true or false
    C.Paint()
end
function C.Command(rest)
    rest = (rest or ""):lower()
    if rest == "on" or rest == "off" then
        C.Set(rest == "on")
        ns.Print("Enemy cooldowns are " .. (C.On() and "|cff40ff40on|r." or "off."))
    elseif rest == "" or rest == "test" then
        C.Demo()
    else
        ns.Print("Type /wx cds for a test, or /wx cds on or /wx cds off.")
    end
end

-- ---------------------------------------------------------------- your own time for one (a click on it in the list)
local function TimeAccept(self, name)
    name = name or self.data
    if not name then return end
    local eb = ns.Kit and ns.Kit.PopupEditBox(self)
    local txt = eb and eb:GetText() or ""
    if txt:match("^%s*$") then
        C.SetTime(name, nil)
    else
        local v = C.ParseTime(txt)
        if not v then
            ns.Print("Can't read '" .. txt .. "' as a time. Write it like 90, 1m30, 1:30 or 5m.")
            return true   -- (the box stays open, to fix it)
        end
        C.SetTime(name, v)
    end
    local own, base = C.OwnTime(name), C.BaseTime(name)
    ns.Print(name .. (own and (" is set to |cffffd100" .. C.Dur(own) .. "|r")
        or (" is back to " .. (base and ("WatchX's " .. C.Dur(base)) or "the game's own time"))) .. " from its next use.")
    if ns.RefreshEnemyCdsPage then ns.RefreshEnemyCdsPage() end
end
StaticPopupDialogs["WATCHX_ENEMYCD_TIME"] = {
    text = "%s: how long until it's back?\nWrite it like 90, 1m30, 1:30 or 5m. Leave it empty for WatchX's own (%s).",
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true, maxLetters = 8,
    OnShow = function(self, data)
        local eb = ns.Kit and ns.Kit.PopupEditBox(self)
        local own = data and C.OwnTime(data)
        if eb then
            eb:SetText(own and C.Dur(own) or "")
            eb:SetFocus()
            if eb.HighlightText then eb:HighlightText() end
        end
    end,
    OnAccept = function(self, data) return TimeAccept(self, data) end,
    EditBoxOnEnterPressed = function(self)
        local p = self:GetParent()
        if not TimeAccept(p, p.data) then p:Hide() end
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- ---------------------------------------------------------------- its page in the settings
function ns.BuildEnemyCdsSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXEnemyCdsOptions", UIParent)
    page:Hide()
    local L, y, refresh = 20, -50, {}
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Enemy cooldowns")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("Big cooldowns enemy players have used, and when each one is back")
    local function own(lab, hint, key)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, lab, hint)
        cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; C.Paint() end)
        refresh[#refresh + 1] = function() cb:SetChecked(Opt(key, true) ~= false) end
        page[key] = cb
        y = y - rowH
    end
    local function heading(text)
        y = y - 8
        local h = ns.SectionHead(page, L, y, text)
        y = y - 22
        return h
    end
    -- a row with a control of its own: its name and what it does on the left, the control (w wide) on the right
    local function row(lab, hint, w, ctrl)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, lab, hint, w)
        ctrl:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
        return ctrl
    end
    local function stepper(lab, hint, key, def, step, lo, hi)
        local function get() return tonumber(Opt(key)) or def end
        local st = row(lab, hint, 108, ns.Stepper(page, function(d)
            db()[key] = math.max(lo, math.min(hi, get() + d * step))
            for _, fn in ipairs(refresh) do fn() end
            C.Paint()
        end))
        refresh[#refresh + 1] = function() st.val:SetText(tostring(get())) end
    end
    heading("SHOW")
    own("Enemy cooldowns bar", "A row of icons, the soonest back first. Move and size it with Unlock bars", "enemyCds")
    page.test = row("Test", "Shows a few made-up ones for 20 seconds (/wx cds)", 90, K.Button(page, "Test", 90, 26, function() C.Demo() end))
    own("Only enemies in sight", "In sight means on a nameplate, your target or your focus. Off shows everyone's", "enemyCdsNear")
    stepper("Out of sight", "Seconds they stay once out of sight. Default 10", "enemyCdsSight", 10, 5, 0, 60)
    do   -- how long the longest one stays: till it's back, or a time (a choice from the list)
        local opts = {}
        for _, v in ipairs(C.STAY) do opts[#opts + 1] = { v, C.StayText(v) } end
        local b = row("Stay on the bar", "After this an icon goes, even if not back yet", 180, K.Button(page, "", 180, 26))
        ns.PickButton(b, "Stay on the bar", opts, function() return C.Stay() end, function(v)
            db().enemyCdsStay = (v and v > 0) and v or nil
            C.Paint()
        end)
        refresh[#refresh + 1] = b.Paint
        page.stay = b
    end
    do local _, h = ns.GoRow(page, L + 4, 220, y, "On their nameplates", "plates", "Nameplates", "The ones ticked below show there too"); y = y - (h or 27) end
    heading("LOOK")
    own("Their names", "Over each icon, in their class colour", "enemyCdsNames")
    stepper("Icon size", "20 to 64, default 34. Or scroll on it when unlocked", "enemyCdsSize", 34, 2, 20, 64)
    stepper("Icons in a row", "3 to 20, default 10. More start a new row below", "enemyCdsRow", 10, 1, 3, 20)
    stepper("Most icons", "3 to 40, default 20", "enemyCdsMax", 20, 1, 3, 40)
    -- which ones: every one WatchX knows, by class (a click on a class: all of it), and any other
    heading("WHICH COOLDOWNS")
    local function setAll(names, on)
        for _, n in ipairs(names) do C.SetWanted(n, on) end
        for _, fn in ipairs(refresh) do fn() end
        Changed()
    end
    local allNames = {}
    for _, g in ipairs(C.GROUPS) do for _, n in ipairs(g[2]) do allNames[#allNames + 1] = n end end
    page.allOff = row("The whole list", "Click a class to switch all of it, or a time to set your own", 168,
        K.Button(page, "All off", 80, 26, function() setAll(allNames, false) end))
    page.allOn = K.Button(page, "All on", 80, 26, function() setAll(allNames, true) end)
    page.allOn:SetPoint("TOPRIGHT", page.allOff, "TOPLEFT", -8, 0)
    y = y - 4
    -- the accent as a colour code: your own times in it (read as it's painted: the look is set by then)
    local function Accent()
        local A = ns.C.accent
        return ("|cff%02x%02x%02x"):format(math.floor(A[1] * 255 + 0.5), math.floor(A[2] * 255 + 0.5), math.floor(A[3] * 255 + 0.5))
    end
    -- three columns across the card: a tick, the name, its time at the column's right end (the name cut short
    -- before it, never under it)
    page.cdBoxes, page.cdHeads = {}, {}
    local COLS, COLW = 3, 199
    for _, g in ipairs(C.GROUPS) do
        local cls, names = g[1], g[2]
        local head = CreateFrame("Button", nil, page)
        head:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        head:SetSize(220, 20)
        local ht = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        ht:SetPoint("LEFT", head, "LEFT", 0, 0)
        ht:SetText(cls == "OTHER" and "Racials and the PvP trinket" or ClassName(cls))
        if cls ~= "OTHER" then ht:SetTextColor(ClassRGB(cls)) end
        head:SetScript("OnClick", function()
            local any = false
            for _, n in ipairs(names) do if C.Wanted(n) then any = true end end
            setAll(names, not any)
        end)
        head:SetScript("OnEnter", function(self) K.Tip(self, ht:GetText(), "Click to switch them all off, or all back on when they're all off") end)
        head:SetScript("OnLeave", GameTooltip_Hide)
        page.cdHeads[cls] = head
        y = y - 22
        for i, n in ipairs(names) do
            local col, ln = (i - 1) % COLS, math.floor((i - 1) / COLS)
            local cb = ns.CheckBox(page)
            cb:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4 + col * COLW, y - ln * 22)
            local t = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
            t:SetJustifyH("LEFT")
            t:SetWordWrap(false)
            t:SetWidth(COLW - 70)
            t:SetText(n)
            -- its time: WatchX's in grey, yours in the accent – a click: your own
            local tb = CreateFrame("Button", nil, page)
            tb:SetPoint("RIGHT", cb, "LEFT", COLW - 6, 0)
            tb:SetSize(30, 18)
            tb.text = tb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            tb.text:SetPoint("TOPLEFT", tb, "TOPLEFT", 0, 0)
            tb.text:SetPoint("BOTTOMRIGHT", tb, "BOTTOMRIGHT", -2, 0)
            tb.text:SetJustifyH("RIGHT")
            local hl = tb:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.06)
            tb:SetScript("OnClick", function()
                local base = C.BaseTime(n)
                StaticPopup_Show("WATCHX_ENEMYCD_TIME", n, base and C.Dur(base) or "the game's", n)
            end)
            tb:SetScript("OnEnter", function(self)
                local base, own = C.BaseTime(n), C.OwnTime(n)
                K.Tip(self, n, "Back after " .. C.Dur(own or base or 0) .. (own and ", your own time" or ""),
                    "Click to set your own, as talents make some shorter." .. (base and (" WatchX uses " .. C.Dur(base)) or ""))
            end)
            tb:SetScript("OnLeave", GameTooltip_Hide)
            cb:SetScript("OnClick", function(self) C.SetWanted(n, self:GetChecked() and true or false); Changed() end)
            refresh[#refresh + 1] = function()
                cb:SetChecked(C.Wanted(n))
                local own, base = C.OwnTime(n), C.BaseTime(n)
                tb.text:SetText(own and (Accent() .. C.Dur(own) .. "|r") or (base and C.Dur(base)) or "")
                tb:SetWidth(math.max(20, (tb.text:GetStringWidth() or 30) + 4))
                t:SetWidth(COLW - 6 - 26 - 4 - tb:GetWidth())   -- (the name: the room up to its time)
            end
            page.cdBoxes[n], page.cdTimes = cb, page.cdTimes or {}
            page.cdTimes[n] = tb
        end
        y = y - math.ceil(#names / COLS) * 22 - 6
    end
    own("Any other spell with a cooldown", "Spells not in the list above, with the game's own cooldown time", "enemyCdsOthers")
    heading("WHAT WATCHX CAN SEE")
    local note = page:CreateFontString(nil, "OVERLAY")
    note:SetFontObject(ns.FontObj("GameFontHighlightSmall"))   -- (Inter now: its height right as it's measured)
    note.wxFont = true
    note:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
    note:SetWidth(592)
    note:SetJustifyH("LEFT")
    note:SetSpacing(3)
    local A = Accent()
    note:SetText("WoW Forever hides enemy casts and the combat log from addons, so WatchX only sees cooldowns that leave a mark.\n"
        .. A .. "A buff on them|r, like Ice Block, Divine Shield, Evasion or Barkskin. Seen in a fight too.\n"
        .. A .. "A stun, fear, root or silence on you|r. It goes to the one enemy of that class in sight, else to the class (\"Rogue\").\n"
        .. A .. "An interrupt on you|r. The game says who did it.\n"
        .. A .. "A debuff on you or your group|r, when the game says who cast it.\n"
        .. "|cff999999The PvP trinket shows by the Immune buff it gives. WatchX can't see a Kick on someone else or Blink, as they leave no mark. "
        .. "Times are without talents. /wx cards shows what was seen and how.|r")
    y = y - math.max(110, ns.TextH(note) or 0) - 14
    page.contentH = -y + 20
    function ns.RefreshEnemyCdsPage()
        if not page:IsShown() then return end
        for _, fn in ipairs(refresh) do fn() end
    end
    page:SetScript("OnShow", ns.RefreshEnemyCdsPage)
    ns.AddTab("enemycds", page, true)
end

-- ---------------------------------------------------------------- the game's news
local ev = CreateFrame("Frame")
for _, e in ipairs({ "LOSS_OF_CONTROL_ADDED", "LOSS_OF_CONTROL_UPDATE", "PLAYER_ENTERING_WORLD",
                     "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_INTERRUPTED", "player")
else pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_INTERRUPTED") end
ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4)
    if e == "NAME_PLATE_UNIT_ADDED" or e == "PLAYER_TARGET_CHANGED" or e == "PLAYER_FOCUS_CHANGED" then
        C.lookDue = true   -- (someone new may be in sight: the next paint looks)
        return
    end
    if not db() then return end
    if e == "LOSS_OF_CONTROL_ADDED" or e == "LOSS_OF_CONTROL_UPDATE" then
        ns.Safe("enemy cooldowns", C.OnLoss)
    elseif e == "UNIT_SPELLCAST_INTERRUPTED" then
        ns.Safe("enemy cooldowns", C.OnInterrupted, a1, a2, a4)
    elseif e == "PLAYER_ENTERING_WORLD" then
        wipe(C.sight); wipe(C.classSight); wipe(C.anon)
        C.lookDue = true
        ns.Safe("enemy cooldowns", C.Paint)
    end
end)
