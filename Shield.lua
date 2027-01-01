-- WatchX – Shield: how much damage your shields still soak up (Power Word: Shield, Ice Barrier, Mana Shield, Sacrifice,
-- Fire / Frost / Shadow Ward, protection potions …) – a bar that drains as they're hit, the amount on it, under it the
-- ones for one kind of damage only ("+600 Fire"). Any buff of yours whose text says "Absorbs 1200 damage" counts. The
-- amounts come from the buff itself (it counts down as it's hit), else the game's total; hidden by the game in a fight,
-- they're still shown (the game draws them) – just not split up. Moves with Unlock bars.

local _, ns = ...
local K = ns.Kit
local Backdrop, Button, ClampScale, EDGE, FlatButton = K.Backdrop, K.PanelButton, K.ClampScale, K.EDGE, K.Button
local LoadPoint, MakeLabel, Pct, Rescale, SavePoint = K.LoadPoint, K.MakeLabel, K.Pct, K.Rescale, K.SavePoint
local Tip = K.Tip
local db = function() return ns.db end

local fr, ticker, label
local known = {}   -- spellID -> true (a shield) / false (looked at, isn't)
local knownNo = {} -- spellID -> { at, n }: when it was last found not to be one, how many times
local tops = {}    -- auraInstanceID -> the most it held (what the bar drains from)
local last         -- what it showed last (for a fight, when the names are hidden)
local endsBy = {}  -- shield name -> when it runs out (GetTime), kept for a fight when the game hides it
local durBy = {}   -- shield name -> how long it lasts when new (the icon's sweep)
-- the wards (one kind of damage only), for a fight when the game hides what's in them: their kind (seen, else
-- these), what they held when last seen
local WARD_SCHOOL = { ["Fire Ward"] = "Fire", ["Frost Ward"] = "Frost", ["Shadow Ward"] = "Shadow",
    ["Fire Protection"] = "Fire", ["Frost Protection"] = "Frost", ["Shadow Protection"] = "Shadow",
    ["Nature Protection"] = "Nature", ["Arcane Protection"] = "Arcane", ["Holy Protection"] = "Holy" }
local schoolBy, wardSeen = {}, {}   -- name -> its kind · name -> { amount, top }
local NOT_SHIELD = { ["Frigid Power"] = true }   -- (says "absorb", isn't one)
local SHIELD_SET = {}                            -- (the spell IDs below, filled there)
local topBy = {}                                 -- name -> the most it held when last read (a fight hides it)
local holdSecret = false                         -- (a fight: the game's own total on the bar till it ends)
-- in a fight, the game answering for none of them while its total says something still holds (Ice Barrier broke,
-- the Fire Ward's left – seen in game): the wards seen before, not run out
local function LeftWards()
    local now, t, ends = GetTime(), {}, {}
    for n, e in pairs(endsBy) do
        if e > now and (schoolBy[n] or WARD_SCHOOL[n]) then t[#t + 1] = n; ends[n] = e end
    end
    table.sort(t)
    return t, ends
end
-- how long each lasts when new (a shield cast in a fight, when the game hides its time)
local DUR = { ["Power Word: Shield"] = 30, ["Ice Barrier"] = 60, ["Mana Shield"] = 60, ["Fire Ward"] = 30,
    ["Frost Ward"] = 30, ["Sacrifice"] = 30, ["Shadow Ward"] = 30 }
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
local function On()   -- (your shields on the health bar only: not on a bar of their own)
    local d = db()
    if not d or d.shieldBar == false then return false end
    return not (d.shieldWhere == "health" and ns.ResHealthOn and ns.ResHealthOn())
end
local COLORS = { ["Power Word: Shield"] = { 1, 0.95, 0.75 }, ["Ice Barrier"] = { 0.45, 0.8, 1 },
    ["Mana Shield"] = { 0.65, 0.5, 1 }, ["Sacrifice"] = { 0.6, 0.35, 0.8 } }
local function KnownName(n) return n and (COLORS[n] or DUR[n] or WARD_SCHOOL[n]) and true or false end
local SCHOOL = { Fire = { 1, 0.45, 0.2 }, Frost = { 0.45, 0.8, 1 }, Shadow = { 0.7, 0.45, 1 }, Nature = { 0.4, 0.9, 0.3 },
    Arcane = { 0.9, 0.6, 1 }, Holy = { 1, 0.9, 0.5 }, Physical = { 0.85, 0.85, 0.85 } }
local function Hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end
-- "Absorbs 1050 damage." / "Absorbs 975 Fire damage": the amount and the kind (nil: all)
-- (any wording: "Absorbs up to 120 damage", "absorbing 438 damage", "Absorbs 1950 to 3250 fire damage" – the
-- first number after "absorb" in a line that also says "damage")
-- strict (a buff that isn't a known shield): only a line that starts with "Absorbs" – not one that says it in
-- passing, like Forever's Frigid Power (read as a frost ward once – seen in game)
local function FromText(text, strict)
    if type(text) ~= "string" then return nil end
    for line in text:gmatch("[^\n]+") do
        local l = line:lower()
        local at = l:find("absorb", 1, true)
        if strict and not l:match("^%s*absorb") then at = nil end
        local dmg = at and l:find("damage", at, true)
        if dmg then
            local part = l:sub(at)
            local n = part:match("(%d[%d,]*)")
            if n then
                -- the kind: only the word right before that first "damage" ("absorbs 523 fire damage"; not a
                -- "frost" further on, like Forever's Ice Barrier giving frost spell power)
                local w = l:sub(at, dmg - 1):match("(%a+)%s*$")
                w = w and (w:sub(1, 1):upper() .. w:sub(2))
                return tonumber((n:gsub(",", ""))), (w and SCHOOL[w]) and w or nil
            end
        end
    end
    return nil
end
-- the buff's tooltip text, whichever way this client gives it (the last way that worked is tried first)
local function Lines(data)
    if not (type(data) == "table" and type(data.lines) == "table") then return nil end
    local out = {}
    for _, l in ipairs(data.lines) do
        local t = Plain(l.leftText)
        if type(t) == "string" then out[#out + 1] = t end
    end
    return #out > 0 and table.concat(out, "\n") or nil
end
local scan
local WAYS = {
    { "Buff by instance", function(a) local T = C_TooltipInfo
        if T and T.GetUnitBuffByAuraInstanceID and a.auraInstanceID then
            local ok, d = pcall(T.GetUnitBuffByAuraInstanceID, "player", a.auraInstanceID); return ok and Lines(d) end end },
    { "Aura by index", function(a, i) local T = C_TooltipInfo
        if T and T.GetUnitAura then local ok, d = pcall(T.GetUnitAura, "player", i, "HELPFUL"); return ok and Lines(d) end end },
    { "Buff by index", function(a, i) local T = C_TooltipInfo
        if T and T.GetUnitBuff then local ok, d = pcall(T.GetUnitBuff, "player", i, "HELPFUL"); return ok and Lines(d) end end },
    { "Hidden tooltip", function(a, i)
        if not scan then
            scan = CreateFrame("GameTooltip", "WatchXShieldTip", UIParent, "GameTooltipTemplate")
        end
        if not (scan and scan.SetUnitAura) then return nil end
        scan:SetOwner(WorldFrame, "ANCHOR_NONE")
        scan:ClearLines()
        if not pcall(scan.SetUnitAura, scan, "player", i, "HELPFUL") then return nil end
        local out = {}
        for n = 1, math.min(scan:NumLines() or 0, 8) do
            local fs = _G["WatchXShieldTipTextLeft" .. n]
            local t = fs and Plain(fs:GetText())
            if type(t) == "string" and t ~= "" then out[#out + 1] = t end
        end
        scan:Hide()
        return #out > 0 and table.concat(out, "\n") or nil
    end },
}
local way   -- the one that last gave a shield's amount
local function TipText(a, i, report)
    if way and not report then
        local t = WAYS[way][2](a, i)
        if t and FromText(t) then return t end
    end
    local first
    for k, w in ipairs(WAYS) do
        local t = w[2](a, i)
        if report then report(w[1], t) end
        if t and FromText(t) then way = k; return t end
        first = first or t
    end
    return first
end
local function Desc(id)
    local f = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
    if not f then return nil end
    local ok, t = pcall(f, id)
    return ok and Plain(t) or nil
end
-- your shields now: { name, amount, top, school, color }, the total for all damage, and its most
function ns.ShieldRead()
    local A = C_UnitAuras
    if not (A and A.GetAuraDataByIndex) then return nil end
    local list, all, allTop, seen = {}, 0, 0, {}
    local readable = true   -- false: the game hides your buffs (a fight) – then only its total tells
    for i = 1, 40 do
        local ok, a = pcall(A.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok then readable = false break end
        if type(a) ~= "table" then break end
        if Secret(a.spellId) or Secret(a.name) then readable = false end
        local id, name = Plain(a.spellId), Plain(a.name)
        if type(id) == "number" and name and NOT_SHIELD[name] then known[id] = false end
        local strict = not (SHIELD_SET[id] or KnownName(name))
        if type(id) == "number" and known[id] == false and knownNo[id] and knownNo[id].n < 3
                and GetTime() - knownNo[id].at > 15 then
            known[id] = nil
        end
        if type(id) == "number" and known[id] ~= false then
            local amount, school
            local pts = a.points
            local p = type(pts) == "table" and not Secret(pts) and Plain(pts[1])
            local text = (known[id] == nil or not (type(p) == "number" and p > 0)) and not known["n" .. id]
                and TipText(a, i) or nil
            local tn, ts = FromText(text, strict)
            -- its text has no amount (Forever's Mana Shield): not read again 4 times a second
            if text and not tn and known[id] then known["n" .. id] = true end
            if known[id] == nil then
                local desc = Desc(id)
                local dn, ds = FromText(desc, strict)
                if tn or dn then
                    known[id], known[-id] = true, ts or ds or "all"
                    db().shieldIDs = type(db().shieldIDs) == "table" and db().shieldIDs or {}
                    db().shieldIDs[id] = true   -- (remembered: in a fight it's asked by its ID)
                elseif type(text) == "string" and text:find("\n", 1, true) then
                    -- (read – its name and more – and no "Absorbs": not a shield; just its name: not loaded yet,
                    -- asked again; a "no" is looked at again a little later, a couple of times)
                    known[id] = false
                    knownNo[id] = { at = GetTime(), n = (knownNo[id] and knownNo[id].n or 0) + 1 }
                else   -- (no text, or just its name: asked again a few times, then let be – each ask is 4 tooltips)
                    knownNo[-id] = (knownNo[-id] or 0) + 1
                    if knownNo[-id] >= 6 then known[id], knownNo[id] = false, { at = GetTime(), n = 3 } end
                end
            end
            local guess
            if known[id] and not ((type(p) == "number" and p > 0) or tn) then
                guess = FromText(Desc(id))   -- (nothing live: what it holds when new – it won't drain)
            end
            if known[id] then
                school = known[-id] ~= "all" and known[-id] or nil
                amount = (type(p) == "number" and p > 0) and p or tn or guess
                if amount then
                    local inst = Plain(a.auraInstanceID) or id
                    seen[inst] = true
                    tops[inst] = math.max(tops[inst] or 0, amount)
                    local exp, len = Plain(a.expirationTime), Plain(a.duration)
                    exp = type(exp) == "number" and exp > 0 and exp or nil
                    len = type(len) == "number" and len > 0 and len or nil
                    list[#list + 1] = { name = name or "Shield", amount = amount, top = tops[inst], school = school, guess = guess and amount == guess, ends = exp, dur = len,
                        color = school and SCHOOL[school] or COLORS[name] or { 1, 0.82, 0 } }
                    if not school then all, allTop = all + amount, allTop + tops[inst] end
                end
            end
        end
    end
    for inst in pairs(tops) do if not seen[inst] then tops[inst] = nil end end
    table.sort(list, function(a, b) return a.amount > b.amount end)
    return list, all, allTop, readable
end
-- in a fight (your buffs hidden): which shields are up, asked by their spell IDs – the game says whether you have
-- an aura even when it hides what's in it. nil: can't ask.
local SHIELD_IDS = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901,   -- Power Word: Shield
    11426, 13031, 13032, 13033, 1463, 8494, 8495, 10191, 10192, 10193,             -- Ice Barrier, Mana Shield
    543, 8457, 8458, 10223, 10225, 6143, 8461, 8462, 10177, 28609,                 -- Fire Ward, Frost Ward
    7812, 19438, 19440, 19441, 19442, 19443, 6229, 11739, 11740, 28610 }           -- Sacrifice, Shadow Ward
for _, id in ipairs(SHIELD_IDS) do SHIELD_SET[id] = true end
-- (Dispels asks: a shield gone early was most likely broken by a hit)
function ns.IsShieldAura(id, name)
    return (id and (SHIELD_SET[id] or known[id] == true)) or (name and not NOT_SHIELD[name] and KnownName(name)) or false
end
-- the ones learnt as shields before (remembered for a fight): looked at again once – a buff that only said "absorb"
-- in passing (Forever's Frigid Power) is let go, and what was kept of it
-- a shield of yours seen cast in a fight by its cooldown starting (the game's news of it doesn't always come –
-- seen in game) or by your own cast of it: name -> GetTime() it was cast
local castAt = {}
local checked = false
local function CheckLearnt()
    if checked then return end
    checked = true
    local ids = type(db().shieldIDs) == "table" and db().shieldIDs or {}
    for id in pairs(ids) do
        if not SHIELD_SET[id] then
            local n = (C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(id))) or nil
            local desc = (C_Spell and C_Spell.GetSpellDescription and Plain(C_Spell.GetSpellDescription(id))) or nil
            if n and (NOT_SHIELD[n] or not (KnownName(n) or (type(desc) == "string" and desc ~= "" and FromText(desc, true)) or desc == nil or desc == "")) then
                ids[id], known[id] = nil, false
                schoolBy[n], endsBy[n], wardSeen[n], castAt[n] = nil, nil, nil, nil
            end
        end
    end
end
local function SpellName(id)
    local get = C_Spell and C_Spell.GetSpellName
    local ok, n = pcall(get or GetSpellInfo, id)
    return ok and Plain(n) or nil
end
-- a shield's instance the game gave as live in a fight: a nil for that same one then means it's gone (one it never
-- gave isn't taken as gone – the game may just be hiding it)
local instTrust = {}
local castId = {}   -- name -> the spell id it was cast with (its text says what it holds new)
local endedAt = {}  -- name -> when the game's combat text said it faded
local upIds, upSeen = {}, {}   -- (used inside ShieldsUp only, emptied at each ask: not two new tables every time)
local function ShieldsUp()
    local f = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if type(f) ~= "function" then return nil end
    CheckLearnt()
    local ids, names, seen, ends, idOf = wipe(upIds), {}, wipe(upSeen), {}, {}
    for _, id in ipairs(SHIELD_IDS) do ids[id] = true end
    for id in pairs(type(db().shieldIDs) == "table" and db().shieldIDs or {}) do ids[id] = true end
    -- (the shields learnt: not the notes kept beside them – a school, "no amount in its text")
    for id, yes in pairs(known) do if yes == true and type(id) == "number" and id > 0 then ids[id] = true end end
    local fight = (ns.AurasHidden or InCombatLockdown)()   -- (your auras hidden: a fight, a battleground)
    if not fight and next(instTrust) then wipe(instTrust) end   -- (only for a fight)
    for id in pairs(ids) do
        local ok, a = pcall(f, id)
        if ok and a == nil and not fight then ns.AuraForget("player", id) end   -- (out of a fight: true, not there)
        local h = not (ok and a ~= nil) and ns.AuraHeld and ns.AuraHeld("player", id, 90)
        -- (heard of: still there? asked by its instance – it broke without word of it going, seen in game)
        local g = h and h.inst and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
        if g then
            local ok2, d = pcall(g, "player", h.inst)
            if ok2 and d ~= nil and fight then instTrust[h.inst] = true
            elseif ok2 and d == nil and (instTrust[h.inst] or not fight) then
                instTrust[h.inst] = nil
                ns.AuraForget("player", id); h = nil
            end
        end
        if h then a = { expirationTime = h.ends } end   -- (cast in a fight: the game's news said it came)
        if ok and a ~= nil or h then
            local n = SpellName(id) or "Shield"
            if not seen[n] then seen[n] = true; names[#names + 1] = n end
            idOf[n] = idOf[n] or id
            local e = type(a) == "table" and Plain(a.expirationTime)
            if type(e) == "number" and e > 0 then ends[n] = e end   -- (if the game still says when it ends)
        end
    end
    local now = GetTime()
    for n, t in pairs(castAt) do
        -- (cast in the fight: up until the game says it went – its news of the buff going, or its own combat text
        -- "<Mana Shield> fades" – not for all its time: it broke early, an empty "Mana Shield 0" stayed, seen in game)
        local gone = ns.AuraGoneAt and castId[n] and ns.AuraGoneAt("player", castId[n])
        if (gone and gone >= t) or (endedAt[n] and endedAt[n] >= t) then castAt[n] = nil
        elseif now - t < (DUR[n] or 30) then
            if not seen[n] then seen[n] = true; names[#names + 1] = n end
            idOf[n] = idOf[n] or castId[n]
            ends[n] = ends[n] or (t + (DUR[n] or 30))
        else
            castAt[n] = nil
        end
    end
    table.sort(names)
    return names, ends, idOf
end
-- in a fight: what one shield still holds, as the game gives it – a number, or hidden (the game can still show it,
-- WatchX can't work with it); nil: it won't say
local function LiveAmount(id)
    if not id then return nil end
    local a
    local f = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
    if f then local ok, r = pcall(f, id); if ok and type(r) == "table" then a = r end end
    if not a then   -- (cast in the fight: asked by its instance, from the game's news)
        local h = ns.AuraHeld and ns.AuraHeld("player", id, 90)
        local g = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
        if h and h.inst and g then local ok, r = pcall(g, "player", h.inst); if ok and type(r) == "table" then a = r end end
    end
    if not a then return nil end
    local ok, v = pcall(function() local p = a.points; return type(p) == "table" and p[1] or nil end)
    if not ok or v == nil then return nil end
    if Secret(v) then return v end
    return type(v) == "number" and v > 0 and v or nil
end
-- the game's own total (may be hidden in a fight: then it's only drawn, not read)
local function GameTotal()
    if type(UnitGetTotalAbsorbs) ~= "function" then return nil end
    local ok, v = pcall(UnitGetTotalAbsorbs, "player")
    if not ok or v == nil then return nil end
    return v
end
local function Short(n)
    if Secret(n) then return n end
    n = tonumber(n) or 0
    if n >= 10000 then return ("%.1fk"):format(n / 1000) end
    return tostring(math.floor(n + 0.5))
end
-- its shape: a straight bar – or "arc": blocks on a curve, a thin line beside them for its time (always upright)
local function Arc() return db().shieldShape == "arc" end
local function Upright() return Arc() or db().shieldVertical == true end
local function Title() return "|cffffd100Shield|r · drag to move · wheel: size (" .. Pct(fr:GetScale()) .. ")" end
local function Build()
    fr = CreateFrame("Frame", "WatchXShield", UIParent)
    fr:SetSize(180, 18)
    fr:SetFrameStrata("MEDIUM")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(ClampScale(db().shieldScale))
    LoadPoint(fr, "shieldPoint", { "CENTER", "CENTER", 0, -170 })
    fr.edge = CreateFrame("Frame", nil, fr)
    fr.bg = fr:CreateTexture(nil, "BACKGROUND")
    fr.bg:SetAllPoints()
    fr.bar = CreateFrame("StatusBar", nil, fr)
    fr.bar:SetPoint("TOPLEFT", 2, -2); fr.bar:SetPoint("BOTTOMRIGHT", -2, 2)
    fr.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    fr.bar:SetMinMaxValues(0, 1)
    fr.bar:SetValue(1)
    -- (a ward after a hidden amount that holds more than was thought: cut at the bar's end, never past it)
    if fr.bar.SetClipsChildren then pcall(fr.bar.SetClipsChildren, fr.bar, true) end
    -- the effect (Glow, Ember …): crisp, a glow on its leading edge, heating up as the shield's eaten (no animation:
    -- set when it changes). Its colour run on a texture of its own over the bar's fill, like the cast bar's and the
    -- health & power bar's – on the status bar's own texture it doesn't show on Forever (a flat bar)
    fr.bar.fxFill = fr.bar:CreateTexture(nil, "ARTWORK", nil, 2)
    fr.bar.fxFill:SetTexture("Interface\\Buttons\\WHITE8X8")
    fr.bar.fxFill:SetPoint("TOPLEFT", fr.bar:GetStatusBarTexture(), "TOPLEFT", 0, 0)
    fr.bar.fxFill:SetPoint("BOTTOMRIGHT", fr.bar:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
    fr.bar.fxFill:Hide()
    fr.fx = ns.FXParts(fr.bar, fr.bar.fxFill, false)
    -- the icon: a square as tall as the bar, in the same frame (black back, gold edge), a dark sweep over it as
    -- the shield's time runs down (the game's own, like a buff's), the seconds on it
    fr.iconBox = CreateFrame("Frame", nil, fr)
    fr.iconBox:SetSize(18, 18)
    fr.iconBox.back = fr.iconBox:CreateTexture(nil, "BACKGROUND")
    fr.iconBox.back:SetAllPoints()
    fr.iconBox.back:SetColorTexture(0, 0, 0, 1)
    fr.icon = fr.iconBox:CreateTexture(nil, "ARTWORK")
    fr.icon:SetPoint("TOPLEFT", 1, -1); fr.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    fr.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    fr.swipe = CreateFrame("Cooldown", nil, fr.iconBox, "CooldownFrameTemplate")
    fr.swipe:SetAllPoints(fr.icon)
    fr.swipe:SetReverse(true)
    fr.swipe:SetDrawEdge(false)
    fr.swipe:SetDrawBling(false)
    fr.swipe:SetHideCountdownNumbers(true)
    fr.swipe:SetSwipeColor(0, 0, 0, 0.6)
    fr.swipe:Hide()
    -- when you can cast it again (the shield gone, its spell cooling down): the game's own swipe and numbers on the
    -- icon – it counts them down itself, in a fight too (when Forever hides the cooldown from addons)
    fr.cd = CreateFrame("Cooldown", nil, fr.iconBox, "CooldownFrameTemplate")
    fr.cd:SetAllPoints(fr.icon)
    fr.cd:SetDrawEdge(false)
    fr.cd:SetHideCountdownNumbers(false)
    fr.cd:SetSwipeColor(0, 0, 0, 0.7)
    fr.cd:SetScript("OnCooldownDone", function()
        fr.cdKey = nil
        if ns.UpdateShield then ns.Safe("shield", ns.UpdateShield) end
    end)
    fr.cd:Hide()
    fr.iconBox.edge = CreateFrame("Frame", nil, fr.iconBox)
    fr.iconBox.edge:SetFrameLevel(math.max(fr.swipe:GetFrameLevel(), fr.cd:GetFrameLevel()) + 1)
    fr.name = fr.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fr.name:SetPoint("LEFT", fr.bar, "LEFT", 4, 0)
    -- amount2: the wards' part ("+175"), when the game won't let a hidden amount be joined to it
    fr.amount2 = fr.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fr.amount2:SetPoint("RIGHT", fr.bar, "RIGHT", -4, 0)
    fr.amount = fr.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fr.amount:SetPoint("RIGHT", fr.amount2, "LEFT", 0, 0)
    fr.name:SetPoint("RIGHT", fr.amount, "LEFT", -4, 0)
    fr.name:SetJustifyH("LEFT")
    fr.name:SetWordWrap(false)
    fr.extra = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fr.extra:SetPoint("TOP", fr, "BOTTOM", 0, -6)
    -- time left: on the icon (or beside the bar without one); the bar and icon pulse in its last seconds
    fr.timeHolder = CreateFrame("Frame", nil, fr)
    fr.timeHolder:SetAllPoints(fr)
    fr.timeHolder:SetFrameLevel(fr.iconBox.edge:GetFrameLevel() + 2)
    fr.time = fr.timeHolder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fr.time:SetShadowOffset(0, 0)
    fr.time:Hide()
    local function Pulser(region)
        local ag = region:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.3)
        a:SetDuration(0.4)
        a:SetSmoothing("IN_OUT")
        return ag
    end
    fr.arc = CreateFrame("Frame", nil, fr)   -- (the curved shape: filled in by ArcLook)
    fr.arc:SetAllPoints(fr)
    fr.arc.blocks = {}
    fr.arc:Hide()
    fr.pulses = { Pulser(fr.bar), Pulser(fr.iconBox), Pulser(fr.arc) }
    fr:RegisterForDrag("LeftButton")
    ns.MoveHover(fr)
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        SavePoint(self, "shieldPoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, "shieldScale", delta)
        SavePoint(self, "shieldPoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)
    fr:Hide()
    ns.ShieldLook()
end
-- its look (the settings page): size, frame (gold / thin / none), background, flat or shiny, what's on it
local function FrameStyle()
    local f = db().shieldFrame
    return (f == "thin" or f == "none") and f or "gold"
end
local function OwnColor()
    local c = db().shieldColor
    return type(c) == "table" and { c[1] or 1, c[2] or 0.82, c[3] or 0 } or { 1, 0.82, 0 }
end
-- n segments: thin dark gaps across a bar of length len (bar: the StatusBar; store: where its gaps are kept)
local function Gaps(bar, store, n, vert, len)
    store.gaps = store.gaps or {}
    for i = 1, math.max(#store.gaps, n - 1) do
        local g = store.gaps[i]
        if i <= n - 1 then
            if not g then
                g = bar:CreateTexture(nil, "OVERLAY", nil, 1)
                store.gaps[i] = g
            end
            g:SetColorTexture(0.04, 0.03, 0.02, 1)
            g:ClearAllPoints()
            if vert then
                g:SetHeight(2); g:SetPoint("LEFT", bar, "BOTTOMLEFT", 0, len * i / n); g:SetPoint("RIGHT", bar, "BOTTOMRIGHT", 0, len * i / n)
            else
                g:SetWidth(2); g:SetPoint("TOP", bar, "TOPLEFT", len * i / n, 0); g:SetPoint("BOTTOM", bar, "BOTTOMLEFT", len * i / n, 0)
            end
            g:Show()
        elseif g then
            g:Hide()
        end
    end
end
-- the bar's look: "matte" (one colour, softly shaded – the usual), "shiny" (the game's), "flat"
local function BarLook()
    local v = db().shieldTexture
    if v == "matte" or v == "shiny" or v == "flat" then return v end
    return db().shieldFlat == true and "flat" or "matte"
end
local function Texture(bar, vert)
    local look = BarLook()
    bar:SetStatusBarTexture(look == "shiny" and "Interface\\TargetingFrame\\UI-StatusBar" or "Interface\\Buttons\\WHITE8X8")
    -- matte: a soft shade over the fill – a little light on top, a little dark below (no gloss)
    if not bar.shade then
        bar.shade = bar:CreateTexture(nil, "OVERLAY", nil, 0)
        bar.shade:SetColorTexture(1, 1, 1, 1)
    end
    local o = vert and "HORIZONTAL" or "VERTICAL"   -- (upright: across it)
    local ok = CreateColor and bar.shade.SetGradient
        and pcall(bar.shade.SetGradient, bar.shade, o, CreateColor(0, 0, 0, 0.3), CreateColor(1, 1, 1, 0.12))
    if not ok and bar.shade.SetGradientAlpha then pcall(bar.shade.SetGradientAlpha, bar.shade, o, 0, 0, 0, 0.3, 1, 1, 1, 0.12) end
    local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
    bar.shade:ClearAllPoints()
    if fill then bar.shade:SetAllPoints(fill) else bar.shade:SetAllPoints(bar) end
    bar.shade:SetShown(look == "matte")
end
-- a frame's edge: gold (a little outside it), thin, none
local function Edge(e, around, style)
    e:ClearAllPoints()
    if style == "gold" then
        e:SetPoint("TOPLEFT", around, "TOPLEFT", -4, 4); e:SetPoint("BOTTOMRIGHT", around, "BOTTOMRIGHT", 4, -4)
    else
        e:SetAllPoints(around)
    end
    if style == "none" then
        if e.SetBackdrop then e:SetBackdrop(nil) end
    elseif Backdrop(e, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = style == "gold" and 12 or 8 }) then
        e:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], style == "gold" and 1 or 0.9)
    end
end
-- The curved shape: each block a small bar of its own for its part of the amount – so the game fills them right in a
-- fight too, when the amount's hidden from addons. A second bar behind it: the wards after the shield's own.
local BULGE = 0.09                    -- (how far the middle stands out, of its height – the same in Media/make_shield.py)
local ART = "Interface\\AddOns\\WatchX\\Media\\UI\\"
local function ArcLook(len, thick)
    local a, d = fr.arc, db()
    a:SetShown(Arc())
    if not Arc() then return end
    local n = math.floor(tonumber(d.shieldSegments) or 0)
    if n < 2 then n = 20 end
    local wide = math.floor(thick * 1.4 + 0.5)
    local pitch = len / n
    local tall = math.max(1, pitch - math.max(1, pitch * 0.18))
    fr:SetSize(wide + len * BULGE + 6 + len / 64, len)
    a.wide, a.len, a.n, a.cap = wide, len, n, nil
    for i = 1, math.max(n, #a.blocks) do
        local b = a.blocks[i]
        if i <= n then
            if not b then
                b = CreateFrame("StatusBar", nil, a)   -- (the wards' part, behind; its back: the block, empty)
                b.back = b:CreateTexture(nil, "BACKGROUND")
                b.back:SetAllPoints()
                b.back:SetTexture(ART .. "shield_block")
                b.own = CreateFrame("StatusBar", nil, b)
                b.own:SetAllPoints()
                for _, s in ipairs({ b, b.own }) do
                    s:SetStatusBarTexture(ART .. "shield_block")
                    if s.SetOrientation then s:SetOrientation("VERTICAL") end
                end
                a.blocks[i] = b
            end
            local t = 2 * (i - 0.5) / n - 1
            b:ClearAllPoints()
            b:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", len * BULGE * (1 - t * t), (i - 1) * pitch + (pitch - tall) / 2)
            b:SetSize(wide, tall)
            b.back:SetVertexColor(0.06, 0.05, 0.04, math.max(0, math.min(1, tonumber(d.shieldBg) or 0.85)))
            b:Show()
        elseif b then b:Hide() end
    end
    if not a.line then
        a.line = a:CreateTexture(nil, "ARTWORK")
        a.line:SetTexture(ART .. "shield_arc")
        a.line:Hide()
    end
    a.line:ClearAllPoints()
    a.line:SetPoint("BOTTOMLEFT", a, "BOTTOMLEFT", wide + 6, 0)
    a.line:SetWidth(len / 8)
end
-- the amount on them (it may be hidden: only handed on), cap: what they hold all full; wards: the ones after it
local function ArcPaint(amount, cap, color, wards)
    local a = fr.arc
    local all, wc = nil, nil
    for _, wd in ipairs(wards or {}) do
        if wd.known ~= false and not wd.quiet then   -- (quiet: in the amount already)
            local from = all
            if from == nil then from = amount end
            local ok, v = pcall(function() return from + wd.amount end)
            if ok and v ~= nil then all, wc = v, wc or wd.color end
        end
    end
    for i = 1, a.n do
        local b = a.blocks[i]
        if a.cap ~= cap then
            b:SetMinMaxValues(cap * (i - 1) / a.n, cap * i / a.n)
            b.own:SetMinMaxValues(cap * (i - 1) / a.n, cap * i / a.n)
        end
        if not pcall(b.own.SetValue, b.own, amount or 0) then b.own:SetValue(cap) end
        b.own:SetStatusBarColor(color[1], color[2], color[3], 1)
        if all == nil or not pcall(b.SetValue, b, all) then b:SetValue(0) end
        if wc then b:SetStatusBarColor(wc[1], wc[2], wc[3], 1) else b:SetStatusBarColor(0, 0, 0, 0) end
    end
    a.cap = cap
    a.line:SetVertexColor(color[1], color[2], color[3], 1)
end
-- the thin line: as much of it as of the shield's time that's left (not known how long it lasts: none)
local function ArcTime(left, dur)
    local l = fr.arc.line
    if not l then return end
    local on = Arc() and left and left > 0 and dur and dur > 0 and db().shieldTimer ~= false
    if on then
        local part = math.max(0.01, math.min(1, left / dur))
        l:SetHeight(fr.arc.len * part)
        l:SetTexCoord(0, 1, 1 - part, 1)
    end
    l:SetShown(on and true or false)
end
function ns.ShieldLook()
    if not fr then return end
    local d = db()
    local w, h = tonumber(d.shieldWidth) or 180, tonumber(d.shieldHeight) or 18
    local vert, arc = Upright(), Arc()
    if vert then fr:SetSize(h, w) else fr:SetSize(w, h) end   -- (upright: the width is its height)
    ArcLook(w, h)
    fr:SetScale(ClampScale(d.shieldScale))
    fr:SetAlpha(math.max(0.1, math.min(1, tonumber(d.shieldAlpha) or 1)))
    if fr.bar.SetOrientation then fr.bar:SetOrientation(vert and "VERTICAL" or "HORIZONTAL") end
    -- upright: the amount under it, the icon on top, the wards under the amount; lying: as before
    local style = FrameStyle()
    -- the icon: as tall as the bar (as wide, upright), its frame clear of the bar's
    local gap = style == "gold" and 11 or 5
    fr.amount:ClearAllPoints(); fr.amount2:ClearAllPoints(); fr.iconBox:ClearAllPoints(); fr.extra:ClearAllPoints()
    if arc then   -- (under and over the curve's ends, not the middle that stands out)
        fr.amount:SetPoint("TOP", fr, "BOTTOMLEFT", fr.arc.wide / 2, -5)
        fr.amount2:SetPoint("LEFT", fr.amount, "RIGHT", 0, 0)
        fr.iconBox:SetPoint("BOTTOM", fr, "TOPLEFT", fr.arc.wide / 2, gap)
        fr.extra:SetPoint("TOP", fr.amount, "BOTTOM", 0, -3)
    elseif vert then
        fr.amount:SetPoint("TOP", fr, "BOTTOM", 0, -6)
        fr.amount2:SetPoint("LEFT", fr.amount, "RIGHT", 0, 0)
        fr.iconBox:SetPoint("BOTTOM", fr, "TOP", 0, gap)
        fr.extra:SetPoint("TOP", fr.amount, "BOTTOM", 0, -3)
    else
        fr.amount2:SetPoint("RIGHT", fr.bar, "RIGHT", -4, 0)
        fr.amount:SetPoint("RIGHT", fr.amount2, "LEFT", 0, 0)
        fr.iconBox:SetPoint("RIGHT", fr, "LEFT", -gap, 0)
        fr.extra:SetPoint("TOP", fr, "BOTTOM", 0, -6)
    end
    fr.iconBox:SetSize(h, h)
    local nf = fr.time:GetFont()
    if nf then fr.time:SetFont(nf, math.max(9, math.floor(h * 0.6 + 0.5)), "OUTLINE") end
    local cfs = fr.cd.GetCountdownFontString and fr.cd:GetCountdownFontString()   -- (the game's numbers: the same look)
    if cfs and nf then pcall(cfs.SetFont, cfs, nf, math.max(9, math.floor(h * 0.6 + 0.5)), "OUTLINE") end
    -- segments: thin gaps across the bar (drawn once – nothing moves them)
    Gaps(fr.bar, fr, arc and 0 or math.floor(tonumber(d.shieldSegments) or 0), vert, w - 4)
    Edge(fr.edge, fr, arc and "none" or style)   -- (the curve: no frame round it, no back but the blocks' own)
    fr.bg:SetShown(not arc)
    Edge(fr.iconBox.edge, fr.iconBox, style)
    if style == "none" then fr.iconBox.back:SetColorTexture(0, 0, 0, 0.8) else fr.iconBox.back:SetColorTexture(0, 0, 0, 1) end
    fr.bg:SetColorTexture(0.06, 0.05, 0.04, math.max(0, math.min(1, tonumber(d.shieldBg) or 0.85)))
    Texture(fr.bar, vert)
    if ns.FXStyle(d.shieldFX) ~= "plain" then   -- the effect: one clean run of colour (its own shade off)
        fr.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        if fr.bar.shade then fr.bar.shade:Hide() end
    end
    local sbt = fr.bar:GetStatusBarTexture()
    local fxOn = ns.FXStyle(d.shieldFX) ~= "plain" and not arc
    if arc and fr.bar.shade then fr.bar.shade:Hide() end
    fr.bar.fxFill:ClearAllPoints()
    fr.bar.fxFill:SetPoint("TOPLEFT", sbt, "TOPLEFT", 0, 0)
    fr.bar.fxFill:SetPoint("BOTTOMRIGHT", sbt, "BOTTOMRIGHT", 0, 0)
    fr.bar.fxFill:SetShown(fxOn)
    local fill = fxOn and fr.bar.fxFill or sbt
    fr.fx.fill, fr.fx.vert = fill, vert
    fr.fx.heat:ClearAllPoints(); fr.fx.heat:SetAllPoints(fill)
    local font = h >= 20 and "GameFontHighlight" or "GameFontHighlightSmall"
    ns.BarFont(fr.name, font)
    ns.BarFont(fr.amount, h >= 16 and "GameFontHighlight" or "GameFontHighlightSmall")
    ns.BarFont(fr.amount2, h >= 16 and "GameFontHighlight" or "GameFontHighlightSmall")
    for _, l in ipairs(fr.lines or {}) do l.look = nil end   -- (the ward lines: their look again when next drawn)
    if fr.lastPaint and ns.ShieldRepaint then ns.ShieldRepaint() end
end
-- the wards (one kind of damage only: a Fire Ward, a potion) as thin lines under the bar, each draining as it's
-- hit, in its kind's colour (beside it, upright); with segments, the same gaps
local function WardStyle()
    local v = db().shieldWardStyle
    if Arc() and v == "lines" then return "inside" end   -- (the curve: no straight line fits beside it)
    return (v == "lines" or v == "text") and v or "inside"
end
-- in the bar: each ward right after the shield's own fill, in its kind's colour, as long as what it holds
local function Segs(wards, cap)
    fr.segs = fr.segs or {}
    local vert = Upright()
    local fill = fr.bar.GetStatusBarTexture and fr.bar:GetStatusBarTexture()
    local len = (vert and fr.bar:GetHeight() or fr.bar:GetWidth()) or 0
    local n, prev, back = 0, fill, nil
    for _, wd in ipairs(wards or {}) do
        local a = tonumber(Plain(wd.amount))
        -- (quiet: only the game's total is known, and the ward's in it – drawn after it, it was counted twice and ran
        -- off the end of the bar; so inside the fill, back from its end. Not known: not drawn)
        if fill and a and a > 0 and wd.known ~= false and cap and cap > 0 and len > 0 then
            n = n + 1
            local t = fr.segs[n]
            if not t then
                t = fr.bar:CreateTexture(nil, "ARTWORK", nil, 2)
                t:SetTexture("Interface\\Buttons\\WHITE8X8")
                fr.segs[n] = t
            end
            t:SetVertexColor(wd.color[1], wd.color[2], wd.color[3], 1)
            t:ClearAllPoints()
            local size = math.max(1, math.floor(len * math.min(1, a / cap) + 0.5))
            if wd.quiet then   -- inside the fill: the first at its end, the next before that one
                if vert then
                    if back then t:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 0, 0); t:SetPoint("TOPRIGHT", back, "BOTTOMRIGHT", 0, 0)
                    else t:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0); t:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0) end
                    t:SetHeight(size)
                else
                    if back then t:SetPoint("TOPRIGHT", back, "TOPLEFT", 0, 0); t:SetPoint("BOTTOMRIGHT", back, "BOTTOMLEFT", 0, 0)
                    else t:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0); t:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0) end
                    t:SetWidth(size)
                end
                back = t
            else
                if vert then
                    t:SetPoint("BOTTOMLEFT", prev, "TOPLEFT", 0, 0); t:SetPoint("BOTTOMRIGHT", prev, "TOPRIGHT", 0, 0); t:SetHeight(size)
                else
                    t:SetPoint("TOPLEFT", prev, "TOPRIGHT", 0, 0); t:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", 0, 0); t:SetWidth(size)
                end
                prev = t
            end
            t:Show()
        end
    end
    for i = n + 1, #fr.segs do fr.segs[i]:Hide() end
end
local function Lines(wards)
    fr.lines = fr.lines or {}
    local d = db()
    local vert = Upright()
    local w, h = tonumber(d.shieldWidth) or 180, tonumber(d.shieldHeight) or 18
    local lh = math.max(3, math.floor(h * 0.3 + 0.5))
    local off = FrameStyle() == "gold" and 7 or 3
    for i = 1, math.max(#fr.lines, #(wards or {})) do
        local wd, l = wards and wards[i], fr.lines[i]
        if wd then
            if not l then
                l = CreateFrame("StatusBar", nil, fr)
                l.bg = l:CreateTexture(nil, "BACKGROUND")
                l.bg:SetPoint("TOPLEFT", -1, 1); l.bg:SetPoint("BOTTOMRIGHT", 1, -1)
                l.bg:SetColorTexture(0, 0, 0, 0.85)
                fr.lines[i] = l
            end
            if not l.look then   -- (its place and look: again after a change on the settings page)
                l.look = true
                l:ClearAllPoints()
                local at = off + (i - 1) * (lh + 3)
                if vert then
                    l:SetPoint("TOPLEFT", fr, "TOPRIGHT", at, 0); l:SetPoint("BOTTOMLEFT", fr, "BOTTOMRIGHT", at, 0)
                    l:SetWidth(lh)
                else
                    l:SetPoint("TOPLEFT", fr, "BOTTOMLEFT", 0, -at); l:SetPoint("TOPRIGHT", fr, "BOTTOMRIGHT", 0, -at)
                    l:SetHeight(lh)
                end
                if l.SetOrientation then l:SetOrientation(vert and "VERTICAL" or "HORIZONTAL") end
                Texture(l, vert)
                Gaps(l, l, math.floor(tonumber(d.shieldSegments) or 0), vert, w)
            end
            l:SetMinMaxValues(0, math.max(1, tonumber(Plain(wd.top)) or tonumber(Plain(wd.amount)) or 1))
            if not pcall(l.SetValue, l, wd.amount) then l:SetValue(0) end
            l:SetStatusBarColor(wd.color[1], wd.color[2], wd.color[3], 1)
            l:Show()
        elseif l then
            l:Hide()
        end
    end
end
-- (cooling etc.: wards = { { amount, top, color, school, guess }, … } – the ones not on the bar itself)
-- (cooling: the shield's gone, its spell not ready yet – an empty bar, no amount)
local function Paint(names, amount, top, color, icon, extras, guess, wards, cooling)
    if not fr then Build() end
    local d = db()
    fr.lastPaint = { names, amount, top, color, icon, extras, guess, wards, cooling }
    fr.name:SetText(names or "")
    fr.name:SetShown(d.shieldNames ~= false and not Upright())   -- (upright: no room for names)
    local shown = Short(amount)
    if guess and not Secret(shown) then shown = shown .. "?" end   -- (no live amount: what it holds when new)
    local style = WardStyle()
    local wl = d.shieldWards ~= false and wards and #wards > 0 and wards or nil
    local lines = style == "lines" and wl or nil
    -- what the wards hold too, on the bar: "448 +523" – or "623 · 175 Fire" when only the total is known (the ward's in
    -- it); hidden ones too (the game shows them)
    local tail = ""
    if wl and style ~= "text" then
        for _, wd in ipairs(wl) do
            if wd.known ~= false then
                local ok, r = pcall(function()
                    if wd.quiet then   -- (the total has it: "623 · 175 Fire" – not "+", that would count it twice)
                        return tail .. " |cff9d9282·|r " .. Hex(wd.color) .. Short(wd.amount) .. (wd.guess and "?" or "") .. (wd.school and (" " .. wd.school) or "") .. "|r"
                    end
                    return tail .. " " .. Hex(wd.color) .. "+" .. Short(wd.amount) .. (wd.guess and "?" or "") .. "|r"
                end)
                if ok and r ~= nil then tail = r end
            end
        end
    end
    Lines(lines)
    -- one text, if the game lets a hidden amount be joined to more; else the wards' part beside it, a text of its own
    local joined
    if tail ~= "" then local ok, r = pcall(function() return shown .. tail end); if ok then joined = r end end
    if cooling then shown, joined, tail = "", nil, "" end
    if joined then
        pcall(fr.amount.SetText, fr.amount, joined); fr.amount2:SetText("")
    else
        pcall(fr.amount.SetText, fr.amount, shown); pcall(fr.amount2.SetText, fr.amount2, tail)
    end
    fr.amount:SetShown(d.shieldAmount ~= false)
    fr.amount2:SetShown(d.shieldAmount ~= false)
    -- in the bar: room for the wards after the shield's own (what they held at most)
    local cap = math.max(1, tonumber(top) or 1)
    local inside = style == "inside" and wl or nil
    if inside then
        for _, wd in ipairs(inside) do
            local t = tonumber(Plain(wd.top)) or tonumber(Plain(wd.amount))
            if t and t > 0 and tonumber(Plain(wd.amount)) then cap = cap + t end
        end
    end
    fr.bar:SetMinMaxValues(0, cap)
    if not pcall(fr.bar.SetValue, fr.bar, amount or 0) then fr.bar:SetValue(top or 1) end
    if d.shieldOwnColor == true then color = OwnColor() end
    local fx = ns.FXStyle(d.shieldFX)
    if Arc() then
        fr.bar:SetStatusBarColor(1, 1, 1, 0)   -- (not drawn: the blocks are; it carries the words)
        fr.bar.fxFill:Hide()
        ns.FXPaint(fr.fx, false)
        ArcPaint(amount, cap, color, inside)
    elseif fx == "plain" then
        fr.bar:SetStatusBarColor(color[1], color[2], color[3], 1)
        fr.bar.fxFill:Hide()
        ns.FXPaint(fr.fx, false)
    else
        local vert = Upright()
        local base, hot, light = ns.FXColors(fx, color)
        fr.bar:SetStatusBarColor(1, 1, 1, 0)   -- (it holds the amount; the effect's own fill shows it)
        fr.bar.fxFill:Show()
        fr.bar.fxFill:SetVertexColor(1, 1, 1, 1)
        if not ns.FXGradient(fr.bar.fxFill, base, hot, vert and "VERTICAL" or "HORIZONTAL") then
            fr.bar.fxFill:SetVertexColor(hot[1], hot[2], hot[3], 1)
        end
        ns.FXPaint(fr.fx, not cooling, base, hot, light, math.max(4, (vert and fr.bar:GetWidth() or fr.bar:GetHeight()) or 14))
        -- heating up as it's eaten: how much of what it held is gone (not known in a fight: as it was)
        local a, t = tonumber(Plain(amount)), tonumber(Plain(top))
        if a and t and t > 0 then fr.fx.heat:SetAlpha(math.max(0, math.min(1, 1 - a / t))) end
    end
    Segs(not Arc() and inside or nil, cap)
    fr.icon:SetTexture(icon)
    fr.iconBox:SetShown(icon ~= nil and d.shieldIcon ~= false)
    extras = d.shieldWards ~= false and (style == "text" or not wl) and extras or nil
    fr.extra:SetText(extras or "")
    fr.extra:SetShown(extras ~= nil)
    fr:Show()
end
-- (a change on the settings page: the same again, in the new look)
local function Repaint() local l = fr and fr.lastPaint; if l then Paint(l[1], l[2], l[3], l[4], l[5], l[6], l[7], l[8], l[9]) end end
ns.ShieldRepaint = Repaint
-- time left (ends: GetTime() it runs out; nil: not known / none) – and the pulse in its last 5 seconds
local function Pulse(on)
    for _, ag in ipairs(fr and fr.pulses or {}) do
        if on and not ag:IsPlaying() then ag:Play() elseif not on and ag:IsPlaying() then ag:Stop() end
    end
end
-- the sweep over the icon: how much of its time has gone (dur: how long it lasts when new; nil: none)
local function Sweep(ends, dur)
    local key = ends and dur and dur > 0 and db().shieldTimer ~= false and (ends .. ":" .. dur) or nil
    if key == fr.sweepKey then return end
    fr.sweepKey = key
    if key then fr.swipe:Show(); fr.swipe:SetCooldown(ends - dur, dur)
    else
        if fr.swipe.Clear then fr.swipe:Clear() end
        fr.swipe:Hide()
    end
end
local function SetTimer(ends, dur)
    if not fr then return end
    local d = db()
    local left = ends and (ends - GetTime())
    Sweep(left and left > 0 and ends or nil, dur)
    ArcTime(left, dur)
    if not left or left <= 0 then fr.time:Hide(); Pulse(false) return end
    local t
    if left >= 3600 then t = math.floor(left / 3600 + 0.5) .. "h"
    elseif left >= 60 then t = math.floor(left / 60 + 0.5) .. "m"
    elseif left < 5 then t = ("%.1f"):format(left)
    else t = tostring(math.ceil(left)) end
    fr.time:ClearAllPoints()
    if fr.iconBox:IsShown() then fr.time:SetPoint("CENTER", fr.iconBox, "CENTER", 1, 0)
    elseif Arc() then fr.time:SetPoint("BOTTOM", fr, "TOPLEFT", fr.arc.wide / 2, 5)
    elseif Upright() then fr.time:SetPoint("BOTTOM", fr, "TOP", 0, 5)
    else fr.time:SetPoint("LEFT", fr, "RIGHT", 7, 0) end
    fr.time:SetText(t)
    if left <= 5 then fr.time:SetTextColor(1, 0.3, 0.2) else fr.time:SetTextColor(1, 1, 1) end
    fr.time:SetShown(d.shieldTimer ~= false)
    Pulse(left <= 5 and d.shieldPulse ~= false)
end
ns.ShieldSetTimer = SetTimer
local function Icon(name)
    if not name then return nil end
    local f = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
    local ok, t = pcall(f, name)
    return ok and Plain(t) or nil
end
-- When you can cast it again, once it's gone: the shield's own spell (yours – a priest's shield on a mage has
-- none). Read from the game when it lets you; in a fight Forever may hide the numbers – then the game still draws
-- its own timer on the icon, and WatchX keeps the bar for the spell's usual cooldown (learnt when seen, else these).
local CD = { ["Ice Barrier"] = 30, ["Fire Ward"] = 30, ["Frost Ward"] = 30, ["Shadow Ward"] = 30 }
local cool = {}         -- spell name -> { ready = GetTime() it's ready, len = its cooldown, guess = numbers hidden }
local cdName            -- the spell to count down for (the last shield of yours)
local seenNames = {}    -- the shields up last time (one that's new: cast now)
-- (its ID kept once the game gave it – this is asked for each of your shields at every cooldown the game reports, and
--  each answer is a new table; forgotten when your spells change: a new rank, a talent. Not found: asked again.)
local refOf = {}
local function SpellRef(name)
    local got = refOf[name]
    if got then return got end
    local f = C_Spell and C_Spell.GetSpellInfo
    if f then
        local ok, i = pcall(f, name)
        local id = ok and type(i) == "table" and Plain(i.spellID)
        if type(id) == "number" then refOf[name] = id return id end
    end
    return name
end
do
    local spells = CreateFrame("Frame")
    for _, e in ipairs({ "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD" }) do pcall(spells.RegisterEvent, spells, e) end
    spells:SetScript("OnEvent", function() wipe(refOf) end)
end
-- its cooldown now: ready-at (GetTime) and its length · false: ready · "hidden": on one (or the global
-- cooldown), the numbers hidden · nil: not your spell / can't ask
local function ReadCd(name)
    local f = C_Spell and C_Spell.GetSpellCooldown
    if not (f and name) then return nil end
    local ok, c = pcall(f, SpellRef(name))
    if not ok or type(c) ~= "table" then return nil end
    local st, du = Plain(c.startTime), Plain(c.duration)
    if type(st) == "number" and type(du) == "number" then
        if st > 0 and du > 1.5 then return st + du, du end   -- (1.5 s or less: just the global cooldown)
        return false
    end
    if Plain(c.isActive) == false then return false end
    return "hidden"
end
local function Track(name, fresh)
    local r, len = ReadCd(name)
    local now = GetTime()
    if r == nil then return nil, false end
    if type(r) == "number" then
        local d = db()
        d.shieldCd = type(d.shieldCd) == "table" and d.shieldCd or {}
        d.shieldCd[name] = len   -- (its length, talents and all: for a fight that hides it)
        cool[name] = { ready = r, len = len }
    elseif r == false then
        cool[name] = nil
    elseif fresh and not (cool[name] and cool[name].ready > now) then   -- hidden, and just cast
        local L = type(db().shieldCd) == "table" and tonumber(db().shieldCd[name]) or CD[name]
        if L then cool[name] = { ready = now + L, len = L, guess = true } end
    end
    if cool[name] and cool[name].ready <= now then cool[name] = nil end
    return cool[name], true
end
-- the shields on the bar now: which of them is yours (counted down once it's gone)
local function PickCd(names)
    local here, pick = {}, nil
    for _, n in ipairs(names) do
        here[n] = true
        local _, mine = Track(n, not seenNames[n])
        if mine and not pick then pick = n end
    end
    seenNames = here
    if pick then cdName = pick end
    return pick
end
-- cast just now? Its cooldown, read when the game lets you: started this moment; hidden: on, and still on once the
-- global cooldown's over (only when the game says on/off plainly – a hidden "on" could be anything). Two of them
-- starting together (Fire Ward and Frost Ward share theirs – seen in game: a Frost Ward line for a Fire Ward) can't
-- say which was cast: then none is taken, the game's news has to tell.
local cdWas = {}
local function CastState(name, now)
    local f = C_Spell and C_Spell.GetSpellCooldown
    if not f then return nil end
    local ok, c = pcall(f, SpellRef(name))
    if not ok or type(c) ~= "table" then return nil end   -- (not your spell)
    local st, du = Plain(c.startTime), Plain(c.duration)
    if type(st) == "number" and type(du) == "number" then
        if st > 0 and du > 1.5 then
            local new = now - st < 1.5 and cdWas[name] ~= st
            cdWas[name] = st
            if new then return "started", st end
        else
            cdWas[name] = nil
        end
        return nil
    end
    local on = Plain(c.isActive)
    if on == true then
        -- (on since before, but longer ago than its cooldown lasts: that one's over, unseen – this is new)
        local L = type(db().shieldCd) == "table" and tonumber(db().shieldCd[name]) or CD[name] or 30
        if not cdWas[name] or now - cdWas[name] > L then
            cdWas[name] = now
            return "maybe", now
        end
    elseif on == false then
        cdWas[name] = nil
    end
    return nil
end
local function StillOn(name)
    local f = C_Spell and C_Spell.GetSpellCooldown
    local ok, c = pcall(f, SpellRef(name))
    return ok and type(c) == "table" and Plain(c.isActive) == true
end
local cdClass   -- a mage or warlock: the only ones with a shield on a cooldown (nil: not known yet)
local function CdClass()
    if cdClass == nil then
        local _, c = UnitClass("player")
        if c then cdClass = c == "MAGE" or c == "WARLOCK" end
    end
    return cdClass
end
local function SeenCasts()
    local now = GetTime()
    local started, maybe = {}, {}
    for name in pairs(CD) do
        local kind, at = CastState(name, now)
        if kind == "started" then started[#started + 1] = { name, at }
        elseif kind == "maybe" then maybe[#maybe + 1] = name end
    end
    if #started == 1 then
        castAt[started[1][1]] = started[1][2]
        if ns.ShieldTimeChanged then ns.ShieldTimeChanged() end   -- (its time on the health bar: from this cast)
    end
    if #maybe > 0 and #started == 0 then
        C_Timer.After(1.7, function()
            local still = {}
            for _, name in ipairs(maybe) do
                if cdWas[name] == now then
                    if StillOn(name) then still[#still + 1] = name else cdWas[name] = nil end   -- (just the global one)
                end
            end
            if #still == 1 then
                castAt[still[1]] = now
                if ns.UpdateShield then ns.Safe("shield", ns.UpdateShield) end
                if ns.ShieldTimeChanged then ns.ShieldTimeChanged() end
            end
        end)
    end
end
-- the icon's swipe and numbers (the game counts it down)
local function ShowCd(name)
    if not (fr and fr.cd) then return end
    local c = name and cool[name]
    if not c then
        if fr.cdKey then fr.cdKey = nil; if fr.cd.Clear then fr.cd:Clear() else fr.cd:SetCooldown(0, 0) end end
        fr.cd:Hide()
        return
    end
    fr.cd:Show()
    local get = C_Spell and C_Spell.GetSpellCooldownDuration
    if c.guess and get and fr.cd.SetCooldownFromDurationObject then   -- (numbers hidden: the game's own timer)
        if fr.cdKey == "game:" .. name then return end
        local ok, o = pcall(get, SpellRef(name), true)
        if ok and o and pcall(fr.cd.SetCooldownFromDurationObject, fr.cd, o, true) then fr.cdKey = "game:" .. name return end
    end
    local key = name .. ":" .. (c.ready - c.len)
    if fr.cdKey ~= key then fr.cdKey = key; fr.cd:SetCooldown(c.ready - c.len, c.len) end
end
local function Stop()
    if ticker then ticker:Cancel(); ticker = nil end
    ShowCd(nil)
    SetTimer(nil)
    if fr and not ns.IsMoving() then fr:Hide() end
end
local demo
local preview, Example   -- (the settings page open, and its example: known here, made below)
-- the buffs can't be read, or left the shields out (a fight): is one up all the same? Its names, ends and ids with
-- it – asked once (each ask goes through all the shields there are)
local function HiddenUp(total)
    -- (the game's total, plain and none: nothing up – the shields not asked for one by one)
    if total ~= nil and not Secret(total) and (tonumber(total) or 0) <= 0 then return end
    local up, upEnds, idOf = ShieldsUp()
    local yes
    if total ~= nil and (Secret(total) or (tonumber(total) or 0) > 0) then
        yes = up == nil or #up > 0 or (not Secret(total) and #LeftWards() > 0)
    else
        yes = total == nil and up ~= nil and #up > 0   -- (no total from the game: the shield's news is enough)
    end
    if yes then return true, up, upEnds, idOf end
end
-- when your shield runs out (the soonest of those for all damage – none: the first ward) and how long it lasts when
-- new: for the line on the health bar, its own bar on or not. Out of a fight from your buffs (kept); in one, from
-- what the game still says, what was seen before it, or your cast of it now. nil: none, or not known.
local seenEnds = {}   -- name -> { ends, dur }, as last seen
function ns.ShieldEnds()
    local now = GetTime()
    local list, _, _, readable = ns.ShieldRead()
    local soon, dur
    if list and #list > 0 then
        local mains = false
        for _, s in ipairs(list) do if not s.school then mains = true end end
        for n, v in pairs(seenEnds) do if v[1] <= now then seenEnds[n] = nil end end
        for _, s in ipairs(list) do
            if s.ends then seenEnds[s.name] = { s.ends, s.dur or DUR[s.name] } end
            local e = s.ends or (seenEnds[s.name] and seenEnds[s.name][1])
            if ((mains and not s.school) or (not mains and s == list[1])) and e and e < (soon or math.huge) then
                soon, dur = e, s.dur or (seenEnds[s.name] and seenEnds[s.name][2]) or DUR[s.name]
            end
        end
        return soon, dur
    end
    if readable and not (ns.AurasHidden or InCombatLockdown)() then wipe(seenEnds) return nil end   -- (none up)
    local yes, up, upEnds = HiddenUp(GameTotal())
    if not yes or type(up) ~= "table" or #up == 0 then return nil end
    local mains = false
    for _, n in ipairs(up) do if not (schoolBy[n] or WARD_SCHOOL[n]) then mains = true end end
    for i, n in ipairs(up) do
        if (mains and not (schoolBy[n] or WARD_SCHOOL[n])) or (not mains and i == 1) then
            local e = upEnds and upEnds[n]
            local d = seenEnds[n] and seenEnds[n][2] or DUR[n]
            -- (the game's word, else when it was seen to end – a new cast in the fight: from it)
            if not e and castAt[n] and d and castAt[n] + d > now then e = castAt[n] + d end
            if not e and seenEnds[n] and seenEnds[n][1] > now then e = seenEnds[n][1] end
            if e and e > now and e < (soon or math.huge) then soon, dur = e, d end
        end
    end
    return soon, dur
end
-- (Update's three cases, each its own function: your shields read · hidden in a fight · none)
local function UpList(list, all, allTop, readable)
    local mains, extras = {}, {}
    local color, iconName, guess
    for _, s in ipairs(list) do
        if s.school then
            extras[#extras + 1] = Hex(s.color) .. "+" .. Short(s.amount) .. (s.guess and "?" or "") .. " " .. s.school .. "|r"
        else
            mains[#mains + 1] = s.name
            color, iconName = color or s.color, iconName or s.name
            guess = guess or s.guess
        end
    end
    local extra = #extras > 0 and table.concat(extras, "  ") or nil
    -- the wards not on the bar itself: the thin lines under it
    local wards = {}
    for n in pairs(wardSeen) do wardSeen[n] = nil end
    for _, s in ipairs(list) do
        if s.school then schoolBy[s.name] = s.school; wardSeen[s.name] = { amount = s.amount, top = s.top } end
    end
    for _, s in ipairs(list) do
        if s.school and not (#mains == 0 and s == list[1]) then
            wards[#wards + 1] = { amount = s.amount, top = s.top, color = s.color, school = s.school, guess = s.guess }
        end
    end
    -- when they run out: remembered for a fight; the bar shows the soonest of the ones on it
    local names, soon, soonDur = {}, nil, nil
    for _, s in ipairs(list) do
        names[s.name] = true
        endsBy[s.name] = s.ends or endsBy[s.name]
        durBy[s.name] = s.dur or durBy[s.name]
        local onBar = (#mains > 0 and not s.school) or (#mains == 0 and s == list[1])
        if onBar and endsBy[s.name] and endsBy[s.name] < (soon or math.huge) then
            soon, soonDur = endsBy[s.name], durBy[s.name] or DUR[s.name]
        end
    end
    if readable then for n in pairs(endsBy) do if not names[n] then endsBy[n] = nil end end end
    if not InCombatLockdown() then for n in pairs(castAt) do if not names[n] then castAt[n] = nil end end end
    PickCd(#mains > 0 and mains or { list[1].name })
    ShowCd(nil)   -- (up: its time left on the icon, as before)
    if #mains == 1 then topBy[mains[1]] = allTop end
    if #mains > 0 then
        last = { names = table.concat(mains, " + "), top = allTop, color = color, icon = Icon(iconName), mainTop = allTop }
        Paint(last.names, all, allTop, color, last.icon, extra, guess, wards)
    else   -- only one-kind shields (a Fire Ward): that one on the bar
        local s = list[1]
        last = nil
        Paint(s.name .. " (" .. s.school .. ")", s.amount, s.top, s.color, Icon(s.name),
            #extras > 1 and table.concat(extras, "  ", 2) or nil, s.guess, wards)
    end
    SetTimer(soon, soonDur)
end
-- (in a fight the game may hand over your buffs with the shields just left out – not hidden, missing: so in a
-- fight its word and its news are asked too, even when what it gave looked readable)
local function UpHidden(total, up, upEnds, idOf)
    -- the buffs can't be read (a fight), but a shield is up: the game's total, its name(s)
    if up and #up == 0 and not Secret(total) and (tonumber(total) or 0) > 0 then up, upEnds = LeftWards() end
    local l = last or { names = "Shield", top = tonumber(Plain(total)) or 1, color = { 1, 0.82, 0 } }
    -- as out of a fight: the shields for all damage on the bar (its time on the icon), the wards as lines under
    -- it – what's in each is hidden now, so the line shows what it held when last seen (full, cast now), and
    -- the bar the game's total for them all
    local mains, wl = {}, {}
    for _, n in ipairs(up or {}) do
        local sc = schoolBy[n] or WARD_SCHOOL[n]
        if sc then wl[#wl + 1] = { name = n, school = sc } else mains[#mains + 1] = n end
    end
    local onBar = mains
    if #mains == 0 and wl[1] then onBar = { wl[1].name }; table.remove(wl, 1) end
    -- when they run out: what the game still says, else what was seen before the fight, else cast now
    local soon, soonDur
    if up and #up > 0 then
        local now, here, bar = GetTime(), {}, {}
        for _, n in ipairs(onBar) do bar[n] = true end
        for _, n in ipairs(up) do
            here[n] = true
            local e = upEnds and upEnds[n]
            if not e and not (endsBy[n] and endsBy[n] > now) and DUR[n] then e = now + DUR[n] end
            endsBy[n] = e or endsBy[n]
            if bar[n] and endsBy[n] and endsBy[n] < (soon or math.huge) then soon, soonDur = endsBy[n], durBy[n] or DUR[n] end
        end
        -- (not answered for now: gone – except a ward, which the game may just not answer for: it ends with its
        -- time, so it's there for the fallback when the shield breaks and the total says something still holds)
        for n in pairs(endsBy) do
            if not here[n] and not (schoolBy[n] or WARD_SCHOOL[n]) then endsBy[n] = nil end
        end
    end
    -- what's in each: the game's own amounts when it gives them (exact, even hidden ones – it shows them);
    -- else, with its total readable, the wards at what they held when last seen and the rest the shield's;
    -- else only the total
    local live, split = {}, #wl > 0
    for _, n in ipairs(onBar) do live[n] = LiveAmount(idOf and idOf[n]) end
    for _, w in ipairs(wl) do live[w.name] = LiveAmount(idOf and idOf[w.name]); split = split and live[w.name] ~= nil end
    local mainAmt
    if split then
        if #onBar == 1 then mainAmt = live[onBar[1]]
        else   -- (more than one on the bar: added up, if the numbers can be read)
            local sum = 0
            for _, n in ipairs(onBar) do local v = live[n]; if type(Plain(v)) == "number" then sum = sum + v else sum = nil break end end
            mainAmt = sum
        end
        split = mainAmt ~= nil
    end
    -- (a ward: what it held when last seen, else – cast in the fight – what the spell says it holds when new)
    local was = {}
    for _, w in ipairs(wl) do
        local seen = wardSeen[w.name]
        was[w.name] = seen and seen.amount or FromText(Desc(idOf and idOf[w.name]))
    end
    local est = not split and #wl > 0 and type(Plain(total)) == "number"
    for _, w in ipairs(wl) do est = est and was[w.name] ~= nil end
    local wards, wardSum = {}, 0
    for _, w in ipairs(wl) do
        local seen = wardSeen[w.name]
        local amt = split and live[w.name] or was[w.name] or 1
        if est then amt = math.min(amt, math.max(0, total - wardSum)); wardSum = wardSum + amt end
        wards[#wards + 1] = { amount = amt, top = seen and seen.top or was[w.name] or (type(Plain(amt)) == "number" and amt) or 1,
            color = SCHOOL[w.school], school = w.school, quiet = not (split or est),   -- (quiet: the total has it)
            known = split or was[w.name] ~= nil, name = w.name }
    end
    if est then mainAmt = math.max(0, total - wardSum) end
    -- the total hidden (a fight): the wards' part taken off it, if the game lets a hidden number be worked with –
    -- then "448 +175" as out of a fight; else the total, with the wards' part shown in it ("623 · 175 Fire")
    if mainAmt == nil and #wards > 0 and Secret(total) then
        local sum = 0
        for _, wd in ipairs(wards) do
            if wd.known and type(Plain(wd.amount)) == "number" then sum = sum + wd.amount else sum = nil break end
        end
        if sum then
            local ok, m = pcall(function() return total - sum end)
            if ok and m ~= nil then
                mainAmt = m
                for _, wd in ipairs(wards) do wd.quiet = false end
            end
        end
    end
    if #onBar > 0 then
        local sc = #mains == 0 and (schoolBy[onBar[1]] or WARD_SCHOOL[onBar[1]])
        l.names = table.concat(onBar, " + ") .. (sc and (" (" .. sc .. ")") or "")
        l.color = (sc and SCHOOL[sc]) or COLORS[onBar[1]] or l.color
        l.icon = Icon(onBar[1]) or l.icon
    end
    if total ~= nil and not Secret(total) then l.top = math.max(l.top or 1, total) end
    last = l
    PickCd(onBar)
    ShowCd(nil)
    if mainAmt ~= nil then   -- the shield's own on the bar, the wards beside it: "448 +175", as out of a fight
        local top = l.mainTop or (type(Plain(mainAmt)) == "number" and mainAmt) or 1
        if type(Plain(mainAmt)) == "number" then top = math.max(top, mainAmt) end
        l.mainTop = top
        Paint(l.names, mainAmt, top, l.color, l.icon, nil, false, wards)
    else   -- only the total: the wards are in it – what they hold shown in it ("623 · 175 Fire"), else named ("Ice Barrier + Fire Ward")
        local names = l.names
        if db().shieldWards ~= false then for _, wd in ipairs(wards) do if not wd.known then names = names .. " + " .. wd.name end end end
        Paint(names, total or l.top, l.top, l.color, l.icon, nil, total == nil, wards)
    end
    SetTimer(soon, soonDur)
end
-- true: nothing up and nothing to wait for (no ticker)
local function UpNone(total)
    last = nil
    seenNames = {}
    for n in pairs(castAt) do castAt[n] = nil end   -- (nothing holds: none of them is up)
    for n in pairs(wardSeen) do wardSeen[n] = nil end
    for n in pairs(endsBy) do endsBy[n] = nil end
    for n in pairs(durBy) do durBy[n] = nil end
    SetTimer(nil)
    -- it broke or ran out, its spell not ready yet: the bar stays, empty, the icon counting down till you can
    -- cast it again
    local stay = cdName and db().shieldCdStay == true and Track(cdName, false)   -- (off unless ticked: gone, it's gone)
    -- a fight with the game's total hidden: it may hold a shield cast again just now – the game's word of it
    -- doesn't always come, and its cooldown may not tell (seen in game: an empty bar after Ice Barrier again).
    -- So the game's own total on the bar: it draws what's really there (empty when nothing is)
    local fight = InCombatLockdown()
    if not (fight and Secret(total)) then holdSecret = false end
    if cdName and fight and Secret(total) and (stay or holdSecret) then
        holdSecret = true   -- (for the rest of the fight: the cooldown WatchX counts may be over, a new one up)
        local top = topBy[cdName] or FromText(Desc(SpellRef(cdName))) or 1000
        Paint(cdName, total, top, COLORS[cdName] or { 1, 0.82, 0 }, Icon(cdName), nil, nil, nil, false)
        ShowCd(stay and cdName or nil)
    elseif stay then
        Paint(cdName, 0, 1, COLORS[cdName] or { 1, 0.82, 0 }, Icon(cdName), nil, nil, nil, true)
        ShowCd(cdName)
    else
        ShowCd(nil)
        if ticker then ticker:Cancel(); ticker = nil end
        if db().shieldAlways == true then   -- no shield, but always shown: an empty bar
            Paint("No shield", 0, 1, { 1, 0.82, 0 }, nil, nil)
        elseif fr and not ns.IsMoving() then
            fr:Hide()
        end
        return true
    end
end
local pend = {}   -- due: an update is waiting for its timer · at: when the last one from an event ran
local function Update()
    if ns.IsMoving() or demo then return end
    if not On() then Stop() return end
    local list, all, allTop, readable = ns.ShieldRead()
    if preview and not (list and #list > 0) then Example() return end   -- (the settings page is open)
    local total = GameTotal()
    local hidden, up, upEnds, idOf
    if not (list and #list > 0) and (not readable or (ns.AurasHidden or InCombatLockdown)()) then hidden, up, upEnds, idOf = HiddenUp(total) end
    if list and #list > 0 then UpList(list, all, allTop, readable)
    elseif hidden then UpHidden(total, up, upEnds, idOf)
    elseif UpNone(total) then return end
    if not ticker and C_Timer and C_Timer.NewTicker then   -- (4 a second while a shield is up: it drains as you're hit)
        -- (this look covers an event still waiting for its own)
        ticker = C_Timer.NewTicker(0.25, function() pend.due = nil; ns.Safe("shield", Update) end)
    end
end
ns.UpdateShield = Update
function Example()
    Paint("Ice Barrier", 448, 818, COLORS["Ice Barrier"], Icon("Ice Barrier"), Hex(SCHOOL.Fire) .. "+523 Fire|r", nil,
        { { amount = 523, top = 523, color = SCHOOL.Fire, school = "Fire" } })
    SetTimer(GetTime() + 41, 60)
end
function ns.ShieldPreview(on)
    preview = on and true or nil
    if not fr then Build() end
    if on then
        if On() then Example() else fr:Hide() end
    elseif not ns.IsMoving() then
        fr.lastPaint = nil
        fr:Hide()
        Update()
    end
end
function ns.OpenShieldSettings() ns.OpenWindow("shield") end
function ns.BuildShieldSettings()
    local page = CreateFrame("Frame", "WatchXShieldOptions", UIParent)
    page:Hide()
    local L, CTRL = 20, 220
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Shield")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("How much damage your shields can still absorb. While it's on, this page shows a preview")
    local y, refresh = -50, {}
    local function changed()
        ns.ShieldLook()
        if ns.RefreshResources then ns.RefreshResources() end
        if preview then if On() then Example() elseif fr then fr:Hide() end else Repaint() end
        for _, fn in ipairs(refresh) do fn() end
    end
    local function heading(text)
        y = y - 8
        local h = ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    local function check(label, hint, key, default)
        local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        local function get() if default then return db()[key] ~= false end return db()[key] == true end
        cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; changed() end)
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
    local function int(v) return tostring(math.floor(v)) end

    heading("SHOW")
    check("Shield bar", "A bar that drains as your shields take hits", "shieldBar", true)
    do   -- where: its own bar, on the health bar (Health & power) like Blizzard's, or both
        local NAMES = { bar = "Its own bar", health = "On the health bar", both = "Both" }
        local function get() local v = db().shieldWhere return NAMES[v or ""] and v or "bar" end
        local b = drop("Where", "The health bar needs Health & power on")
        ns.PickButton(b, "Where", { { "bar", NAMES.bar }, { "health", NAMES.health }, { "both", NAMES.both } }, get, function(v) db().shieldWhere = v; changed() if ns.RefreshResources then ns.RefreshResources() end end)
    end
    check("On a strip over the health bar", "Your shield gets a thin strip of its own over the health bar. Off, it's in the bar after your health", "shieldStrip", true)
    check("Time left on the health bar", "A thin line along its top that shrinks as your shield runs out. Needs Health & power on", "shieldTimeLine", true)
    check("Show it with no shield", "Shows an empty bar when you have no shield", "shieldAlways", false)
    check("Show its cooldown", "After it breaks or runs out, the empty bar stays and the icon counts down until you can cast it again",
        "shieldCdStay", false)
    heading("ON THE BAR")
    check("Names on the bar", "Like Power Word: Shield + Ice Barrier. Not on an upright bar", "shieldNames", true)
    check("The amount", "How much your shields can still absorb", "shieldAmount", true)
    check("Icon", "The shield's icon beside the bar", "shieldIcon", true)
    check("Time left", "Seconds left and a dark sweep on the icon. Without the icon, the seconds sit beside the bar", "shieldTimer", true)
    check("Pulse when it runs out", "The bar and icon pulse in the last 5 seconds", "shieldPulse", true)
    heading("WARDS")
    check("Include wards", "Shields against one school only, like Fire Ward or a protection potion", "shieldWards", true)
    do   -- as lines, or as text
        local NAMES = { inside = "In the bar", lines = "A line under it", text = "As text under it" }
        local b = drop("Show wards", "How a ward's amount shows. Needs Include wards")
        ns.PickButton(b, "Show wards", { { "inside", NAMES.inside, "448 +523" }, { "lines", NAMES.lines }, { "text", NAMES.text, "+523 Fire" } },
            WardStyle, function(v) db().shieldWardStyle = v; changed() end)
    end
    heading("LOOK")
    do   -- the shape
        local NAMES = { bar = "Straight bar", arc = "Curved blocks" }
        local b = drop("Shape", "Curved blocks stand on end, with a thin line beside them for the time left. Frame, Effect, Bar and Upright are for the straight bar")
        ns.PickButton(b, "Shape", { { "bar", NAMES.bar }, { "arc", NAMES.arc } }, function() return Arc() and "arc" or "bar" end,
            function(v) db().shieldShape = v == "arc" and "arc" or nil; changed() end)
    end
    do local fn, h = ns.BarFontRow(page, L + 4, CTRL, y); refresh[#refresh + 1] = fn; y = y - h end   -- (one font for all the bars)
    do
        local NAMES = { gold = "Gold", thin = "Thin", none = "None" }
        local b = drop("Frame", "The edge round the bar")
        ns.PickButton(b, "Frame", { { "gold", NAMES.gold }, { "thin", NAMES.thin }, { "none", NAMES.none } }, FrameStyle, function(v) db().shieldFrame = v; changed() end)
    end
    stepper("Background", "Set to 0% for no background", "shieldBg", 0.85, 0.1, 0, 1, function(v) return Pct(v) end)
    stepper("Opacity", "100% is solid, lower is see-through", "shieldAlpha", 1, 0.1, 0.1, 1, function(v) return Pct(v) end)
    do   -- the effect
        local b = drop("Effect", "A glow that heats up as the shield drains")
        local opts = {}
        for _, k in ipairs(ns.FX_ORDER) do opts[#opts + 1] = { k, ns.FX_NAMES[k] } end
        ns.PickButton(b, "Effect", opts, function() return ns.FXStyle(db().shieldFX) end, function(v) db().shieldFX = v; changed() end)
    end
    do   -- the bar's look
        local NAMES = { matte = "Matte", shiny = "Shiny", flat = "Flat colour" }
        local b = drop("Bar", "The bar's texture, only with Effect set to Plain")
        ns.PickButton(b, "Bar", { { "matte", NAMES.matte }, { "shiny", NAMES.shiny }, { "flat", NAMES.flat } }, BarLook, function(v) db().shieldTexture = v; changed() end)
    end
    stepper("Segments", "Splits the bar into equal blocks, 0 for none. Curved blocks: 0 gives 20", "shieldSegments", 0, 5, 0, 40, int)
    check("One colour", "The same colour for every shield. Off, each has its own, like Ice Barrier in blue",
        "shieldOwnColor", false)
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Colour", nil, 26)
        local b = ns.Swatch(page, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        b:SetScript("OnClick", function()
            ns.PickColor(OwnColor(), function(r, g, bl)
                db().shieldColor = { r, g, bl }
                db().shieldOwnColor = true
                changed()
            end)
        end)
        b:SetScript("OnEnter", function(self) Tip(self, "Colour", "Click to pick a colour. This turns on One colour") end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        refresh[#refresh + 1] = function() local c = OwnColor(); b:Paint(c[1], c[2], c[3]) end
        y = y - rowH
    end
    heading("SIZE")
    stepper("Width", "80 to 400", "shieldWidth", 180, 20, 80, 400, int)
    stepper("Height", "8 to 40", "shieldHeight", 18, 2, 8, 40, int)
    stepper("Size", "Or scroll on it while bars are unlocked", "shieldScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
    check("Upright", "Stands the bar on end. Its width becomes its height and the amount goes under it", "shieldVertical", false)
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Position", "Put it back moves it to the middle, under your character", 110)
        local back = Button(page, "Put it back", 110, 26, function()
            db().shieldPoint = nil
            if fr then LoadPoint(fr, "shieldPoint", { "CENTER", "CENTER", 0, -170 }) end
        end)
        back:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Test",
            "Plays a shield taking hits for 8 seconds. Move it with Unlock bars at the top", 90)
        local test = Button(page, "Test", 90, 26, function() ns.ShieldDemo() end)
        test:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end
    heading("HOW IT KNOWS")
    local help = page:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(ns.FontObj("GameFontHighlight"))   -- (Inter now: its height right as it's measured)
    help.wxFont = true
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
    help:SetWidth(592)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "Any buff of yours whose tooltip says \"Absorbs 1200 damage\" counts as a shield: Power Word: Shield, Ice Barrier, "
            .. "Mana Shield, a voidwalker's Sacrifice, Fire, Frost and Shadow Ward, and protection potions. The amount "
            .. "counts down on the buff as you take hits. In a fight WoW Forever hides your buffs from addons, so the bar "
            .. "shows the game's own total with the shield names it saw last.",
        "|cff808080/wx shield plays a test. /wx shield why shows what the game reports. Use Unlock bars at the top to move it.|r",
    }, "\n"))
    page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.ShieldPreview(true) end)
    page:SetScript("OnHide", function() ns.ShieldPreview(false) end)
    page.contentH = -y + (ns.TextH(help) or 100) + 40
    ns.AddTab("shield", page, true)
end
function ns.ShieldMove(on)
    if on then
        if not On() then return end
        if not fr then Build() end
        Example()
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or MakeLabel("WatchXShieldLabel")
        label:Set(fr, Title())
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        fr:Hide()
        Update()
    end
end
-- /wx shield: a shield taking hits (8 s)
function ns.ShieldDemo()
    if ns.IsMoving() then ns.StopMove() end   -- (unlocked: locked first, then the test – as the swing timer's)
    if not fr then Build() end
    demo = true
    local amount, top = 942, 942
    local ends = GetTime() + 8.5
    local function Step()
        if amount <= 0 or not demo then
            demo = nil
            SetTimer(nil)
            if fr then fr:Hide() end
            Update()
            return
        end
        local ward = math.max(0, 523 - math.floor((942 - amount) / 2))
        Paint("Power Word: Shield + Ice Barrier", amount, top, COLORS["Power Word: Shield"], Icon("Power Word: Shield"),
            Hex(SCHOOL.Fire) .. "+" .. ward .. " Fire|r", nil, { { amount = ward, top = 523, color = SCHOOL.Fire, school = "Fire" } })
        SetTimer(ends, 30)
        amount = amount - 118
        C_Timer.After(1, function() ns.Safe("shield", Step) end)
    end
    Step()
end
-- /wx shield why: what the game says
function ns.ShieldWhy()
    local P = ns.Print or print
    local function show(v) return v == nil and "nothing" or Secret(v) and "hidden" or tostring(v) end
    P((On() and "The Shield bar is on." or (db() and db().shieldBar == false) and "The Shield bar is |cffff6060off|r (Settings > Shield)."
            or "Your shields show on the health bar only, not on a bar of their own (Settings > Shield).")
        .. (type(UnitGetTotalAbsorbs) == "function" and (" The game's total absorb is " .. show(GameTotal()) .. ".") or " This client has no total absorb."))
    local A = C_UnitAuras
    local n = 0
    for i = 1, 40 do
        local ok, a = pcall(A.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or type(a) ~= "table" then break end
        local id = Plain(a.spellId)
        local p = type(a.points) == "table" and a.points[1]
        local tn = FromText(TipText(a, i))
        local dn = FromText(Desc(id))
        if known[id] or tn or dn then
            n = n + 1
            P(("  %s has %s in its buff value, %s in its tooltip and %s in the spell's text."):format(show(a.name), show(p), show(tn), show(dn)))
            TipText(a, i, function(wayName, t)
                P(("    %s gives %s."):format(wayName, t and ('"' .. t:gsub("\n", " / "):sub(1, 90) .. '"') or "nothing"))
            end)
        end
    end
    if n == 0 then P("  No shield on you that WatchX can read.") end
    for name, t in pairs(castAt) do
        local gone = ns.AuraGoneAt and castId[name] and ns.AuraGoneAt("player", castId[name])
        P(("  You cast %s %.0f s ago, so it counts as up.%s%s"):format(name, GetTime() - t,
            gone and (" The game said it went %.0f s ago."):format(GetTime() - gone) or " The game hasn't said it went.",
            endedAt[name] and " Its combat text said it faded." or ""))
    end
    local asked = {}
    for _, name in ipairs({ cdName or "Ice Barrier", "Fire Ward", "Frost Ward", "Shadow Ward", "Power Word: Shield" }) do
        if not asked[name] then
            asked[name] = true
            local r, len = ReadCd(name)
            if r ~= nil then
                P(type(r) == "number" and ("  You can cast %s again in %.0f s. Its cooldown is %.0f s."):format(name, r - GetTime(), len)
                    or r == false and ("  You can cast %s now."):format(name)
                    or ("  The game hides when you can cast %s again, as it does in a fight. Its own timer still shows on the icon."):format(name))
            end
        end
    end
    -- (in a fight: what the game says of each shield up, asked by its spell)
    local up, _, idOf = ShieldsUp()
    if up and #up > 0 then
        P("  Up now, asked one by one since a fight hides the list above:")
        for _, name in ipairs(up) do
            local v = LiveAmount(idOf[name])
            P(v == nil and ("    %s is up, but the game won't say what's in it."):format(name)
                or Secret(v) and ("    What %s holds is hidden, but the game can still show it."):format(name)
                or ("    %s holds %s."):format(name, tostring(v)))
        end
    end
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELL_UPDATE_COOLDOWN", "COMBAT_TEXT_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") else pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
if not (ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, "UNIT_ABSORB_AMOUNT_CHANGED", "player")) then
    pcall(ev.RegisterEvent, ev, "UNIT_ABSORB_AMOUNT_CHANGED")
end
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player") else pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_SUCCEEDED") end
-- your own cast of a shield or ward: up now, holding all it can – in a fight the game says nothing else of it (the
-- buff hidden, the spell hidden; Fire and Frost Ward share a cooldown, so that can't tell which). The cast's GUID
-- has the spell in it.
local function OwnCast(guid, id)
    id = Plain(id)
    if type(id) ~= "number" then
        local g = Plain(guid)
        id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
    end
    if not id then return false end
    local n = SpellName(id)
    if not (n and (DUR[n] or WARD_SCHOOL[n] or (ns.IsShieldAura and ns.IsShieldAura(id, n)))) then return false end
    castAt[n], castId[n] = GetTime(), id
    if WARD_SCHOOL[n] then
        schoolBy[n] = schoolBy[n] or WARD_SCHOOL[n]
        local full = FromText(Desc(id))
        if full then wardSeen[n] = { amount = full, top = full } end   -- (new: all it holds, not what the last one had left)
    end
    return true
end
ev:SetScript("OnEvent", function(_, e, unit, info, a3)
    if e == "COMBAT_TEXT_UPDATE" then   -- the game's combat text: "<Mana Shield> fades" (when it names it plainly)
        if unit ~= "AURA_END" or not next(castAt) or not GetCurrentCombatTextEventInfo then return end
        local ok, what = pcall(GetCurrentCombatTextEventInfo)
        what = ok and Plain(what)
        if type(what) ~= "string" or not castAt[what] then return end
        endedAt[what] = GetTime()
    end
    if e == "UNIT_SPELLCAST_SUCCEEDED" then
        if unit ~= "player" then return end
        local ok, mine = pcall(OwnCast, info, a3)
        if not (ok and mine) then return end
    end
    if (e == "UNIT_AURA" or e == "UNIT_ABSORB_AMOUNT_CHANGED") and unit ~= "player" then return end
    if e == "SPELL_UPDATE_COOLDOWN" then   -- (a cast: one of your shields cast now? its cooldown read again)
        if not On() then return end   -- (no bar of its own: nothing here needs the cooldowns – they change all fight)
        if CdClass() then ns.Safe("shield", SeenCasts) end
        if not cdName and not next(castAt) then return end
        if fr then fr.cdKey = nil end
    end
    if e == "UNIT_AURA" and info and ns.AuraNews then ns.Safe("aura news", ns.AuraNews, unit, info) end
    -- (a fight sends these in bursts – a hit, its absorb, the buff's news: looked at once, the next frame)
    -- In a fight at most one look per 0.1 s from these (the last one always comes, late by that at most); the
    -- ticker's own look in between stands in for it.
    if not C_Timer then ns.Safe("shield", Update) return end
    if pend.due then return end
    pend.due = true
    local wait = 0
    if InCombatLockdown() then wait = math.max(0, 0.1 - (GetTime() - (pend.at or 0))) end
    C_Timer.After(wait, function()
        if not pend.due then return end
        pend.due, pend.at = nil, GetTime()
        ns.Safe("shield", Update)
    end)
end)
