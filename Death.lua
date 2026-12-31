-- WatchX – What killed you: a link in the chat as you die opens a window like the game's own recap (asked for). On
-- top the last hits before you died: the spell, whose, how much and your health then (the game's death recap). Under
-- it all the damage you took in that fight, spell by spell (the game's damage meter, as the line in the chat).
-- The game can hide both till the fight is over: read again a few times, and once more as you open it. The last few
-- deaths since you logged in or reloaded, nothing saved.
local _, ns = ...
local R = { list = {}, KEEP = 10, n = 0 }
ns.DeathRecap = R
local K = ns.Kit
local Plain = ns.Plain
local W, PAD, ROW, HITS, SPELLS = 480, 16, 26, 6, 9

local function Call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return Plain(v) end
end
local function Big(n)
    n = math.floor((tonumber(n) or 0) + 0.5)
    return BreakUpLargeNumbers and Call(BreakUpLargeNumbers, n) or tostring(n)
end
local function NoRealm(name) return type(name) == "string" and name ~= "" and (name:match("^[^%-]+") or name) or nil end

-- ---------------------------------------------------------------- the last hits
-- one of the game's recaps (id nil: the newest): { list = oldest first, max = your full health, sig } – nil: none, or hidden
local function Hits(id)
    local DR = C_DeathRecap
    local ok, ev = pcall(DR.GetRecapEvents, id)
    if not ok or type(Plain(ev)) ~= "table" then return nil end
    local list = {}
    local read = pcall(function()
        for i = 1, #ev do
            local e = Plain(ev[i])
            local amt = type(e) == "table" and Plain(e.amount) or nil
            if type(amt) == "number" then
                list[#list + 1] = { i = i, t = tonumber(Plain(e.timestamp)), id = Plain(e.spellId), name = Plain(e.spellName),
                    kind = Plain(e.event), env = Plain(e.environmentalType), amount = amt, over = tonumber(Plain(e.overkill)),
                    hp = tonumber(Plain(e.currentHP)), crit = Plain(e.critical) == true, who = NoRealm(Plain(e.sourceName)) }
            end
        end
    end)
    if not read or #list == 0 then return nil end
    -- (the game gives the newest first)
    table.sort(list, function(a, b)
        if a.t and b.t and a.t ~= b.t then return a.t < b.t end
        return a.i > b.i
    end)
    local last = list[#list]
    return { list = list, max = tonumber(Call(DR.GetRecapMaxHealth, id)), sig = tostring(last.t) .. ":" .. last.amount .. ":" .. #list }
end
-- your newest death's number in the damage meter (its Deaths page)
local function MeterId()
    local DM, E, S = C_DamageMeter, Enum and Enum.DamageMeterType, Enum and Enum.DamageMeterSessionType
    if type(DM) ~= "table" or type(DM.GetCombatSessionFromType) ~= "function" then return nil end
    local best
    pcall(function()
        local s = DM.GetCombatSessionFromType(S and S.Current or 1, E and E.Deaths or 9)
        for _, src in ipairs(s.combatSources) do
            local id = tonumber(Plain(src.deathRecapID))
            if Plain(src.isLocalPlayer) == true and id and id > 0 and (not best or id > best) then best = id end
        end
    end)
    return best
end
function R.CanHits() return type(C_DeathRecap) == "table" and type(C_DeathRecap.GetRecapEvents) == "function" end
-- the last hits into this death, if the game says them now (only for the newest death: that's what it tells of)
function R.Read(d)
    if d.hits or not R.CanHits() or d ~= R.list[#R.list] then return d.hits ~= nil end
    local h = Hits(nil)
    if not h or h.sig == R.sig then   -- (none told, or still the death before this one)
        local id = MeterId()
        h = id and Hits(id) or nil
    end
    if not h or h.sig == R.sig then return false end
    R.sig, d.hits = h.sig, h
    if R.win and R.win:IsShown() and R.win.d == d then R.Paint() end
    return true
end

-- you died (WatchX.lua): kept, its last hits read as soon as the game says them
function R.Start(d)
    R.n = R.n + 1
    d.id, d.where = R.n, GetRealZoneText and Call(GetRealZoneText) or nil
    R.list[#R.list + 1] = d
    if #R.list > R.KEEP then table.remove(R.list, 1) end
    if not R.CanHits() then return end
    for _, s in ipairs({ 0.3, 1, 2, 4, 8, 15, 30, 60 }) do
        C_Timer.After(s, function() if not d.hits then ns.Safe("death", R.Read, d) end end)
    end
end
-- the link for the chat; nil when the game tells nothing of it here
function R.Link(d)
    if not (d and d.id and (d.hits or (d.spells and #d.spells > 0) or R.CanHits())) then return nil end
    return "|cff66bbff|Haddon:WatchX:death:" .. d.id .. "|h[See what hit you]|h|r"
end

-- ---------------------------------------------------------------- the window
local function Text(parent, font, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj(font))
    fs.wxFont = true
    fs:SetJustifyH(justify or "LEFT")
    fs:SetWordWrap(false)
    return fs
end
local ENV_ICON = { FALLING = "Ability_Rogue_FeignDeath", DROWNING = "Spell_Shadow_DemonBreath", FATIGUE = "Ability_Creature_Cursed_05",
    FIRE = "Spell_Fire_Fire", LAVA = "Spell_Fire_Fire", SLIME = "INV_Misc_Slime_01" }
-- a hit's name and icon: the spell's, a plain swing, or what in the world hurt you
local function NameIcon(x)
    if x.kind == "ENVIRONMENTAL_DAMAGE" or (x.env and not x.id) then
        local env = tostring(x.env or "The world")
        return env:sub(1, 1):upper() .. env:sub(2):lower(), "Interface\\Icons\\" .. (ENV_ICON[env:upper()] or "INV_Misc_QuestionMark")
    end
    local id = x.kind ~= "SWING_DAMAGE" and tonumber(x.id) or nil
    local name = id and C_Spell and Call(C_Spell.GetSpellName, id) or x.name
    if not name then return "Melee", "Interface\\Icons\\INV_Sword_04" end
    return name, id and C_Spell and Call(C_Spell.GetSpellTexture, id) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
-- who, in class colour when their class is known
local function Who(name, class)
    if not name then return "" end
    if not class then
        local r = ns.db.enemies[ns.KeyFromName(name) or ""]
        class = r and r.class
    end
    if type(class) ~= "string" or class == "" then return "|cffc0c0c0" .. name .. "|r" end
    local r, g, b = K.ClassColor(class)
    if not (r and g and b) then return "|cffc0c0c0" .. name .. "|r" end
    return ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, name)
end
local function Row(f)
    local r = CreateFrame("Frame", nil, f)
    r:SetSize(W - 2 * PAD, ROW - 2)
    r.bar = r:CreateTexture(nil, "BACKGROUND")
    r.bar:SetPoint("TOPLEFT"); r.bar:SetPoint("BOTTOMLEFT")
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(20, 20)
    r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.right = Text(r, "GameFontHighlightSmall", "RIGHT")
    r.right:SetPoint("RIGHT", r, "RIGHT", -6, 0)
    r.right:SetWidth(126)
    r.amount = Text(r, "GameFontHighlight", "RIGHT")
    r.amount:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
    r.amount:SetWidth(66)
    r.name = Text(r, "GameFontHighlight")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.name:SetPoint("RIGHT", r.amount, "LEFT", -6, 0)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if not self.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not (self.spell and GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, self.spell)) then
            GameTooltip:SetText(self.tip[1])
        end
        for i = 2, #self.tip do GameTooltip:AddLine(self.tip[i], 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    r:Hide()
    return r
end
local function Fill(r, x, share, color, right, tip)
    local name, icon = NameIcon(x)
    local who = Who(x.who, x.class)
    r.spell = x.kind ~= "SWING_DAMAGE" and x.kind ~= "ENVIRONMENTAL_DAMAGE" and tonumber(x.id) or nil
    r.icon:SetTexture(icon)
    r.name:SetText(name .. (who ~= "" and ("  " .. who) or ""))
    r.amount:SetText(Big(x.amount))
    r.right:SetText(right)
    r.bar:SetWidth(math.max(1, (W - 2 * PAD) * math.max(0, math.min(1, share or 0))))
    r.bar:SetColorTexture(color[1], color[2], color[3], color[4])
    r.tip = { name }
    if who ~= "" then r.tip[#r.tip + 1] = "From " .. who end
    for _, l in ipairs(tip) do r.tip[#r.tip + 1] = l end
    r:Show()
end
local function Build()
    local f = CreateFrame("Frame", "WatchXDeath", UIParent)
    R.win = f
    f:Hide()
    f:SetSize(W, 300)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); K.SavePoint(self, "deathPoint") end)
    K.LoadPoint(f, "deathPoint", { "CENTER", "CENTER", 0, 60 })
    K.Window(f, "What killed you")
    tinsert(UISpecialFrames, "WatchXDeath")   -- (Esc shuts it)
    K.CloseX(f)
    f.sub = Text(f, "GameFontDisableSmall")
    f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -38)
    f.sub:SetPoint("RIGHT", f, "RIGHT", -PAD, 0)
    f.hitsHead, f.allHead = Text(f, "GameFontNormal"), Text(f, "GameFontNormal")
    f.none = Text(f, "GameFontDisableSmall")
    f.more = Text(f, "GameFontDisableSmall")
    f.hits, f.all = {}, {}
    for i = 1, HITS do f.hits[i] = Row(f) end
    for i = 1, SPELLS do f.all[i] = Row(f) end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
        local n = self.d and self.d.spells and #self.d.spells or 0
        local at = math.max(0, math.min(n - SPELLS, (self.at or 0) - delta * 3))
        if at ~= self.at then self.at = at; R.Paint() end
    end)
end
function R.Paint()
    local f = R.win
    local d = f and f.d
    if not d then return end
    local by = d.best and ns.db.enemies[d.best]
    f.sub:SetText(date("%H:%M", d.t) .. (d.where and (", " .. d.where) or "") .. (by and by.name and (", probably killed by " .. by.name) or ""))
    local y = -62
    local function At(o, gap) o:ClearAllPoints(); o:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y); y = y - gap end
    -- the last hits, the newest at the bottom: the one that killed you in red
    local hits = d.hits and d.hits.list or {}
    At(f.hitsHead, 20)
    f.hitsHead:SetText("The last hits")
    local from, last = math.max(0, #hits - HITS), hits[#hits]
    for i, r in ipairs(f.hits) do
        local x = hits[from + i]
        if x then
            At(r, ROW)
            local dead = x == last
            local pct = x.hp and d.hits.max and d.hits.max > 0 and math.max(0, math.min(100, math.floor(x.hp * 100 / d.hits.max + 0.5))) or nil
            local before = x.t and last.t and last.t - x.t or nil
            local tip = {}
            if x.crit then tip[#tip + 1] = "A critical hit" end
            if x.over and x.over > 0 then tip[#tip + 1] = Big(x.over) .. " more than it took to kill you" end
            if x.hp then tip[#tip + 1] = "You had " .. Big(x.hp) .. " health" .. (pct and (" (" .. pct .. "%)") or "") end
            Fill(r, x, pct and pct / 100 or 0, dead and { 0.75, 0.15, 0.12, 0.45 } or { 0.2, 0.55, 0.25, 0.35 },
                (dead and "|cffff5a4akilled you|r" or before and ("%.1f s before"):format(before) or "") .. (pct and ("  " .. pct .. "%") or ""), tip)
        else r:Hide() end
    end
    f.none:SetShown(#hits == 0)
    if #hits == 0 then
        At(f.none, 20)
        f.none:SetText(R.CanHits() and "The game hasn't told of the last hits here. Open this again after the fight." or "This client doesn't tell of the last hits.")
    end
    -- all of it, the most first
    local all = d.spells or {}
    y = y - 10
    At(f.allHead, 20)
    f.allHead:SetText("All damage in that fight" .. (d.total and (", " .. Big(d.total)) or ""))
    f.at = math.max(0, math.min(#all - SPELLS, f.at or 0))
    local most = all[1] and all[1].amount or 1
    for i, r in ipairs(f.all) do
        local x = all[f.at + i]
        if x then
            At(r, ROW)
            local pct = d.total and d.total > 0 and x.amount * 100 / d.total or 0
            Fill(r, x, x.amount / most, { 0.8, 0.62, 0.22, 0.25 }, ("%.0f%%"):format(pct), {})
        else r:Hide() end
    end
    At(f.more, 18)
    f.more:SetText(#all == 0 and "The damage meter told nothing of this fight." or #all > SPELLS
        and ("%d to %d of %d, scroll for more"):format(f.at + 1, f.at + SPELLS, #all) or "")
    f:SetHeight(-y + 8)
end
-- the link clicked, or /wx death (id nil: the newest)
function R.Open(id)
    local d = id == nil and R.list[#R.list] or nil
    for _, x in ipairs(R.list) do if x.id == id then d = x end end
    if not d then ns.Print("That death is no longer kept. WatchX keeps the last " .. R.KEEP .. " since you logged in or reloaded.") return end
    if not R.win then Build() end
    R.win.d, R.win.at = d, 0
    R.Read(d)
    R.Paint()
    R.win:Show()
end
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("SetItemRef", function(_, link)
        local id = type(link) == "string" and link:match("^addon:WatchX:death:(%d+)")
        if id then ns.Safe("death", R.Open, tonumber(id)) end
    end, R)
end
