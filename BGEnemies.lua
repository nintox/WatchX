-- WatchX – Battleground enemies: the other team in a list, and the game's scoreboard in class colours.
-- The list: everyone on the other team, from the battleground's scoreboard, so it is as long as their team (10 in
-- Warsong Gulch, 15 in Arathi Basin, any other the same way). Each row: the class icon, a bar in the class colour
-- with their health, a thin power bar under it, the healer +, the flag on its carrier, DEAD, and on the right how
-- many of your team have them targeted. Your own target has a gold edge. A click targets them, in a fight too: each
-- row is one of the game's secure buttons, its name set out of a fight (one who joins in a fight gets a row after it).
-- Health and power come from what the game shows addons: nameplates, your target, focus and mouseover, the flag
-- carriers and your team's targets (raid1target …). Hidden values go straight to the bar and its % (the game draws
-- them). A light ticker (0.4 s) reads them, only in a battleground with the list on. Not seen for a while: the row
-- dims. Dead: until they're seen alive, or the spirit healer's next wave.
-- The scoreboard: each name the game shows on it in its class colour (the scoreboard's classes, your group's, and the
-- ones WatchX has met before), painted again while it's open (a light ticker, 0.5 s, only then).

local _, ns = ...
local K = ns.Kit
local db = function() return ns.db end
local E = {}
ns.BGE = E
local Plain = function(v) if ns.Plain then return ns.Plain(v) end return v end

E.W, E.RH, E.GAP, E.TOP = 236, 17, 1, 22   -- (the Enemies list's look: its rows, its title's line)
E.STALE = 6   -- (seconds without a look: the row dims)
E.CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
E.BAR = "Interface\\TargetingFrame\\UI-StatusBar"
E.CLASS_ORDER = { WARRIOR = 1, PALADIN = 2, SHAMAN = 3, ROGUE = 4, HUNTER = 5, DRUID = 6, PRIEST = 7, MAGE = 8, WARLOCK = 9 }
-- the + the game draws itself from a healing class's talent spec it hides till the game ends: a picture named after
-- the spec (Media/Spec: a + for Holy, Discipline and Restoration, nothing for the rest), never read by WatchX
E.SPEC = "Interface\\AddOns\\WatchX\\Media\\Spec\\s"
function E.SpecPlus(r, v)
    if pcall(function() r.healS:SetTexture(E.SPEC .. v) end) then r.healS:Show() return r.healS end
    if pcall(function() r.healF:SetFormattedText("|T" .. E.SPEC .. "%s:16:16|t", v) end) then r.healF:Show() return r.healF end
end
E.POWER = { [0] = { 0.25, 0.45, 1 }, [1] = { 1, 0.2, 0.2 }, [2] = { 1, 0.5, 0.25 }, [3] = { 1, 0.9, 0.3 } }
E.CLASS_POWER = { WARRIOR = 1, ROGUE = 3 }   -- (when the game doesn't say: mana for the others)
E.BOARDS = { "WorldStateScoreFrame", "PVPMatchScoreboard", "PVPMatchResults" }
-- the example (Show example, /wx bg, unlocked): name, class, health %, then what it shows
E.SAMPLE = {
    { "Brakk Stonefist", "WARRIOR", 100, rank = 12 }, { "Vexmora Ashgrave", "ROGUE", 64, flag = true, rank = 7 }, { "Ilyra Dawnmere", "MAGE", 0, dead = true, rank = 3 },
    { "Thalen Brightwood", "PRIEST", 88, heal = true, tgt = 3, rank = 9 }, { "Morwen Oakhart", "DRUID", 100, heal = true },
    { "Garrick Vale", "HUNTER", 41, tgt = 1, rank = 5 }, { "Seraphine Dusk", "WARLOCK", 73, rank = 2 }, { "Aldric Hale", "PALADIN", 95, heal = true, rank = 10 },
    { "Korin Tidecaller", "SHAMAN", 55, stale = true, rank = 6 }, { "Bram Ironside", "WARRIOR", 22, tgt = 2, mine = true, rank = 14 },
}

E.list, E.byKey, E.byFirst, E.rows = {}, {}, {}, {}
function E.On() return db() and db().bgEnemies ~= false end
-- the team shows here (on, in a battleground: the list, or Alterac Valley's grid): the Enemies list's rows
-- would be the same players twice, so that list keeps only its title bar (WatchX.lua: ns.NearbyBarOnly)
function E.ListHere()
    if not (E.On() and E.InBG()) then return false end
    return not E.Big() or E.BigList() or E.GridOn()
end
function E.ColorsOn() return db() and db().bgScoreColors ~= false end
function E.InBG() return ns.BG and ns.BG.Kind and ns.BG.Kind() ~= nil or false end
-- Alterac Valley, or any battleground of 40 a side: too many for the list (asked for), so it isn't there – unless
-- ticked (Settings > Battlegrounds, asked for too: "the option to show it, gone when it's off")
E.BIG_IDS = { [30] = true, [2197] = true }
function E.BigList() return db() and db().bgEnemiesBig == true end
function E.Big()
    if not GetInstanceInfo then return false end
    local name, itype, _, _, most, _, _, id = GetInstanceInfo()
    if Plain(itype) ~= "pvp" then return false end
    id, most = tonumber(Plain(id)), tonumber(Plain(most))
    return (id and E.BIG_IDS[id]) or Plain(name) == "Alterac Valley" or (most ~= nil and most >= 40) or false
end
-- its background: as the battleground bars' – under a bar, as that bar's (the Enemies list's), one piece with it
function E.Alpha()
    if not (E.fr and ns.PanelAlpha) then return end
    local a = ns.BGAlpha and ns.BGAlpha() or 1
    if E.fr.onBar and ns.NearbyAlpha then a = ns.NearbyAlpha() end
    ns.PanelAlpha(E.fr, a)
end

-- ---------------------------------------------------------------- who's on the other team
function E.Reset()
    E.list, E.byKey, E.byFirst, E.gridSorted = {}, {}, {}, nil
    for _, r in ipairs(E.rows) do r.e, r.state, r.cls = nil, nil, nil end
    E.asked, E.askedN, E.misses = nil, nil, 0   -- (a new game: the scoreboard asked for again)
    E.boardCls = {}
end
-- the units looked at, made once (not 80 new strings each look round)
E.RAID_TGT, E.PARTY_TGT, E.PLATES = {}, { "target" }, {}
for i = 1, 40 do E.RAID_TGT[i] = "raid" .. i .. "target"; E.PLATES[i] = "nameplate" .. i end
for i = 1, 4 do E.PARTY_TGT[i + 1] = "party" .. i .. "target" end
E.OWN = { "target", "focus", "mouseover", "arena1", "arena2" }
E.NEAR = { target = true, focus = true, mouseover = true }   -- (seen on one of these: near you, in range)
for i = 1, 40 do E.NEAR[E.PLATES[i]] = true end
function E.Add(key, name, first)
    local e = { key = key, name = (tostring(name or key):gsub("%-", " ")), first = first or key:match("^[^%-]+") }
    E.byKey[key] = e
    E.list[#E.list + 1] = e
    E.gridSorted = nil
    if e.first then E.byFirst[e.first] = (E.byFirst[e.first] == nil) and e or false end   -- (two of a name: neither)
    return e
end
function E.Remove(key)
    local e = E.byKey[key]
    if not e then return end
    E.byKey[key] = nil
    if e.first and E.byFirst[e.first] == e then E.byFirst[e.first] = nil end
    for i, x in ipairs(E.list) do if x == e then table.remove(E.list, i) break end end
    E.gridSorted = nil
end
-- a player seen (by their key, or their first name when the scoreboard names them another way)
function E.Find(key, first) return E.byKey[key] or (first and E.byFirst[first]) or nil end
-- your team on the scoreboard: 0 Horde, 1 Alliance (your own row says it, else your faction)
function E.MyFac(rows)
    local key, _, first = ns.PlayerKey("player")
    for _, r in ipairs(rows or {}) do if r.fac and r.key == key then return r.fac end end
    for _, r in ipairs(rows or {}) do if r.fac and first and r.key:match("^[^%-]+") == first then return r.fac end end
    return Plain(UnitFactionGroup("player")) == "Horde" and 0 or 1
end
-- your group, by key
function E.Group()
    local g = {}
    local function add(u) local k = ns.PlayerKey(u); if k then g[k] = true end end
    add("player")
    local n = tonumber(Plain(GetNumGroupMembers and GetNumGroupMembers())) or 0
    local raid = IsInRaid and IsInRaid()
    for i = 1, n do add((raid and "raid" or "party") .. i) end
    return g
end
-- the scoreboard read (ns.score.Read): those on the other team in the list, those who left out of it
function E.FromScore()
    local rows = ns.score and ns.score.rows
    if type(rows) ~= "table" or #rows == 0 or not E.InBG() then return end
    local big = E.Big()   -- (Alterac Valley: the small grid, the list only when ticked)
    local list = not big or E.BigList()
    if big and not list and not E.GridOn() then E.GridRefresh() return end
    local mine, group, keep = E.MyFac(rows), nil, {}
    local changed = false
    for _, r in ipairs(rows) do
        local enemy
        if r.fac then enemy = r.fac ~= mine
        else group = group or E.Group(); enemy = not group[r.key] end   -- (the team not told: all but your group)
        if enemy then
            local e = E.byKey[r.key]
            if not e then e = E.Add(r.key, r.name); changed = true end
            e.fromScore = true
            if r.token then e.class = r.token end
            if r.rank then e.rank = r.rank end
            keep[e.key] = true
        end
    end
    for key, e in pairs(E.byKey) do if e.fromScore and not keep[key] then E.Remove(key); changed = true end end   -- (left the game)
    E.gridSorted = nil   -- (classes told since)
    if big then E.GridRefresh() end
    if not list then return end
    -- (the scoreboard comes many times a second while it's open: the rows are set out again – a sort, and each row's
    --  macro – only when someone came or went, or a row isn't where its class puts it: e.laid is the class it was sorted by)
    if not changed then
        for _, e in ipairs(E.list) do
            if e.row == nil or e.laid ~= (e.class or "") then changed = true break end
        end
    end
    if changed then E.Layout() end
    E.Paint(GetTime())
end
-- their class: the scoreboard's, or the one WatchX has from meeting them before
function E.ClassFor(e)
    local S = ns.score or {}
    local c = (S.names and S.names[e.key]) or (S.firsts and e.first and S.firsts[e.first]) or nil
    if c then return c end
    local r = db() and db().enemies and db().enemies[e.key]
    return r and S.Token and S.Token(r.class) or nil
end
-- the flag's carrier on the other team (from the game's carrier slots, or the battleground's message)
function E.CarrierKey()
    local B = ns.BG
    if not (B and B.Kind and B.Kind() == "wsg") then return nil end
    local u = B.Carriers and B.Carriers().harm
    if u then return (ns.PlayerKey(u)), "slot" end
    local s = B.st and B.st[B.Mine()]
    if s and s.s == "carried" and s.who then return (s.who:gsub("%s+", "-")), "message" end
    return nil, s and s.s or "unknown"
end

-- ---------------------------------------------------------------- reading what the game shows
-- one unit: an enemy player on the list (added, if the scoreboard hasn't told them) – their health and power on
-- their row; returns their entry
function E.Read(unit, now)
    local ok, there = pcall(UnitExists, unit)
    if not (ok and Plain(there)) then return nil end
    if Plain(UnitIsPlayer(unit)) ~= true then return nil end
    local foe = Plain(UnitIsEnemy("player", unit))
    if foe == nil then foe = Plain(UnitCanAttack("player", unit)) end
    if foe ~= true then return nil end
    local key, full, first = ns.PlayerKey(unit)
    if not key then return nil end
    local e = E.Find(key, first)
    if not e then
        e = E.Add(key, full, first)
        if not E.bigNow or E.BigList() then E.Layout() end   -- (out of a fight: a row at once; in one, after it)
    end
    if E.NEAR[unit] then e.near = now end
    if e.scan == E.scan then return e end   -- (read already this time round)
    e.scan, e.seen, e.unit, e.unitAt = E.scan, now, unit, now
    if not e.class then e.class = ns.ClassOf and ns.ClassOf(unit, key, first) or nil end
    local dead = Plain(UnitIsDeadOrGhost(unit))
    if dead == true then
        if not e.dead then E.Died(e, now) end
        e.deadSeen = now
        return e
    elseif dead == false then
        e.dead, e.backAt = nil, nil
        if e.deadSeen then E.Back(e, unit, now) end
    end
    local r = e.row
    if r and r.e == e then E.Bars(r, unit, e, now) end
    return e
end
function E.Died(e, now)
    local R = ns.Rez
    -- their own wave, once it's learnt; else a whole wave (their graveyard keeps its own time, not yours)
    local wave = R and R.FoeNext and R.FoeNext(now)
    if not wave then wave = R and R.WAVE or 30 end
    e.dead, e.backAt, e.deadSeen = true, now + (tonumber(wave) or 30) + 2, now
end
-- seen dead, now alive: their graveyard's wave came in between (not after a player's resurrection: that's not at
-- full health, when the game tells it)
function E.Back(e, unit, now)
    local seen = e.deadSeen
    e.deadSeen = nil
    local c, m = tonumber(Plain(UnitHealth(unit))), tonumber(Plain(UnitHealthMax(unit)))
    if c and m and m > 0 and c / m < 0.9 then return end
    if ns.Rez and ns.Rez.FoeSaw then ns.Rez.FoeSaw(seen, now) end
end
-- health and power onto the row: plain numbers, or the game's hidden ones (the bar and the % take those)
function E.Bars(r, unit, e, now)
    local cur, max = UnitHealth(unit), UnitHealthMax(unit)
    pcall(r.hp.SetMinMaxValues, r.hp, 0, max)
    pcall(r.hp.SetValue, r.hp, cur)
    local c, m = tonumber(Plain(cur)), tonumber(Plain(max))
    if c and m and m > 0 then
        if c <= 0 then E.Died(e, now) return end
        e.pct = math.floor(c / m * 100 + 0.5)
        r.pct:SetText(e.pct .. "%")
    else
        e.pct = nil
        local scale = CurveConstants and CurveConstants.ScaleTo100
        local shown = scale and UnitHealthPercent and pcall(function()
            r.pct:SetFormattedText("%.0f%%", UnitHealthPercent(unit, false, scale))
        end)
        if not shown then r.pct:SetText("") end
    end
    local pt = tonumber(Plain(UnitPowerType and UnitPowerType(unit)))
    pcall(r.mp.SetMinMaxValues, r.mp, 0, UnitPowerMax(unit, pt))
    pcall(r.mp.SetValue, r.mp, UnitPower(unit, pt))
    local pc = E.POWER[pt or E.CLASS_POWER[e.class or ""] or 0] or E.POWER[0]
    r.mp:SetStatusBarColor(pc[1], pc[2], pc[3])
    r.state = "seen"
end
-- one look round: your team's targets (counted), yours, focus, mouseover, the flag carriers, the nameplates
function E.Scan(now)
    E.scan = (E.scan or 0) + 1
    for _, e in pairs(E.byKey) do e.tgt = 0 end
    local n = tonumber(Plain(GetNumGroupMembers and GetNumGroupMembers())) or 0
    local raid = IsInRaid and IsInRaid()
    local mates, upto = E.RAID_TGT, math.min(n, 40)
    if not raid then mates, upto = E.PARTY_TGT, math.min(n, 4) + 1 end
    for i = 1, upto do
        local e = E.Read(mates[i], now)
        if e then e.tgt = (e.tgt or 0) + 1 end
    end
    for i = 1, #E.OWN do E.Read(E.OWN[i], now) end
    for i = 1, 40 do E.Read(E.PLATES[i], now) end
    E.targetKey = Plain(UnitExists("target")) and (ns.PlayerKey("target")) or nil
end

-- ---------------------------------------------------------------- the list
local function Text(parent, obj, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj and ns.FontObj(obj) or obj)
    fs.wxFont = true
    fs:SetWordWrap(false)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetShadowOffset(1, -1)   -- (white on a light bar, a priest's or a rogue's: still read)
    fs:SetShadowColor(0, 0, 0, 1)
    return fs
end
local function Title()
    if E.fr.onBar then return "|cffffd100Enemy team|r · on the PvP planner bar, move that" end
    return "|cffffd100Enemy team|r · drag to move · wheel: size (" .. K.Pct(E.fr:GetScale()) .. ")"
end
function E.Icon(tex, class)
    local c = class and ((CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) or (ns.CLASS_COORDS and ns.CLASS_COORDS[class]))
    if c then
        tex:SetTexture(E.CIRCLES)
        tex:SetTexCoord(c[1], c[2], c[3], c[4])
    else
        tex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
end
-- their PvP rank's badge (1–14): the game's scoreboard one, else the old badge
function E.RankIcon(tex, rank)
    local atlas = "UI-Character-Info-Honor-Icon-" .. rank
    local ok, info = pcall(function() return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas) end)
    if ok and info and tex.SetAtlas then tex:SetAtlas(atlas) return end
    tex:SetTexture(("Interface\\PvPRankBadges\\PvPRank%02d"):format(rank))
    tex:SetTexCoord(0, 1, 0, 1)
end
-- the rank's name for their team ("Knight", "Stone Guard" …)
function E.RankName(rank)
    local side = E.MyFac(ns.score and ns.score.rows) == 0 and "Alliance" or "Horde"
    local n = ns.Plan and ns.Plan.RankName and ns.Plan.RankName(rank, side)
    return "Rank " .. rank .. ((type(n) == "string" and n ~= "" and n ~= ("Rank " .. rank)) and (", " .. n) or "")
end
local function RowTip(self)
    local e = self.e
    if not e or (ns.IsMoving and ns.IsMoving()) then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    local cr, cg, cb = K.ClassColor(e.class)
    GameTooltip:AddLine(e.name, cr, cg, cb)
    if e.class then GameTooltip:AddLine(K.ClassName(e.class), 1, 1, 1) end
    if e.rank then GameTooltip:AddLine(E.RankName(e.rank), 1, 0.82, 0) end
    local role, how = ns.Role and ns.Role(e.key)
    if role == "healer" then   -- (how it was learnt, when that was kept: older ones have none)
        GameTooltip:AddLine((type(how) == "string" and how ~= "") and ("Healer (" .. how .. ")") or "Healer", 0.3, 1, 0.4)
    end
    if (e.tgt or 0) > 0 then GameTooltip:AddLine(e.tgt .. " of your team " .. (e.tgt == 1 and "has" or "have") .. " them targeted", 1, 0.5, 0.4) end
    if e.dead then GameTooltip:AddLine("Dead", 1, 0.3, 0.25)
    elseif not e.seen then GameTooltip:AddLine("Nobody in your team has seen them yet", 0.7, 0.7, 0.7)
    elseif GetTime() - e.seen > E.STALE then GameTooltip:AddLine("Not seen for " .. math.floor(GetTime() - e.seen) .. "s", 0.7, 0.7, 0.7) end
    GameTooltip:AddLine(self.bound == e.key and "|cffffd100Click:|r target them" or "|cffffd100Click:|r target them (after the fight)", 1, 1, 1)
    GameTooltip:Show()
end
function E.NewRow(i)
    local f = E.fr
    local r = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
    r:SetHeight(E.RH)   -- (as wide as the list: its own width, or the PvP planner bar's under it)
    r:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -E.TOP - (i - 1) * (E.RH + E.GAP))
    r:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -E.TOP - (i - 1) * (E.RH + E.GAP))
    r:RegisterForClicks("AnyUp")
    r:SetAttribute("useOnKeyDown", false)
    r:SetAttribute("type1", "macro")
    r:SetAttribute("macrotext1", "")
    -- your target: a gold edge round it
    r.sel = r:CreateTexture(nil, "BACKGROUND")
    r.sel:SetPoint("TOPLEFT", r, "TOPLEFT", -1, 1)
    r.sel:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", 1, -1)
    r.sel:SetColorTexture(1, 0.82, 0, 0.95)
    r.sel:Hide()
    -- (the Enemies list's look: the row in their class colour – here the coloured part is their health, the rest
    -- the same colour darker – their class icon on it, the name in white)
    r.bg = r:CreateTexture(nil, "BORDER")
    r.bg:SetAllPoints()
    r.bg:SetColorTexture(0.05, 0.05, 0.06, 0.9)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    local right = 22   -- (the bars: to the count on the right)
    r.hp = CreateFrame("StatusBar", nil, r)
    r.hp:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    r.hp:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -right, 2)
    r.hp:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    r.hp:SetMinMaxValues(0, 1)
    r.hp:SetValue(1)
    r.icon = r.hp:CreateTexture(nil, "OVERLAY")
    r.icon:SetSize(E.RH - 5, E.RH - 5)
    r.icon:SetPoint("LEFT", r, "LEFT", 4, 1)
    r.rank = r.hp:CreateTexture(nil, "OVERLAY")   -- (their PvP rank, right of the class icon)
    r.rank:SetSize(E.RH - 4, E.RH - 4)
    r.rank:SetPoint("LEFT", r.icon, "RIGHT", 2, 0)
    r.rank:Hide()
    r.mp = CreateFrame("StatusBar", nil, r)   -- (their power: a thin line under it)
    r.mp:SetPoint("TOPLEFT", r.hp, "BOTTOMLEFT", 0, 0)
    r.mp:SetPoint("BOTTOMRIGHT", r, "BOTTOMRIGHT", -right, 0)
    r.mp:SetStatusBarTexture(E.BAR)
    r.mp:SetMinMaxValues(0, 1)
    r.mp:SetValue(0)
    local over = CreateFrame("Frame", nil, r)   -- (the words over the bars)
    over:SetAllPoints(r.hp)
    over:SetFrameLevel((r.hp:GetFrameLevel() or 1) + 2)
    r.pct = Text(over, "GameFontHighlightSmall", "RIGHT")
    r.pct:SetPoint("RIGHT", over, "RIGHT", -3, 0)
    r.marks = CreateFrame("Frame", nil, over)
    r.marks:SetSize(28, 12)
    r.marks:SetPoint("RIGHT", over, "RIGHT", -44, 0)
    r.flag = r.marks:CreateTexture(nil, "OVERLAY")
    r.flag:SetSize(13, 13)
    r.flag:SetPoint("RIGHT", r.marks, "RIGHT", -14, 0)
    r.flag:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.flag:Hide()
    -- healer: a green + with a black edge (the nameplates' one)
    r.heal = CreateFrame("Frame", nil, r.marks)
    r.heal:SetSize(12, 12)
    r.heal:SetPoint("RIGHT", r.marks, "RIGHT", 0, 0)
    local function bar(w, h, cr, cg, cb, layer)
        local t = r.heal:CreateTexture(nil, layer)
        t:SetColorTexture(cr, cg, cb, 1)
        t:SetSize(w, h)
        t:SetPoint("CENTER")
    end
    bar(12, 6, 0, 0, 0, "ARTWORK"); bar(6, 12, 0, 0, 0, "ARTWORK")
    bar(10, 3, 0.2, 1, 0.3, "OVERLAY"); bar(3, 10, 0.2, 1, 0.3, "OVERLAY")
    r.heal:Hide()
    r.healS = r.marks:CreateTexture(nil, "OVERLAY")   -- (E.SpecPlus)
    r.healS:SetSize(16, 16)
    r.healS:SetPoint("CENTER", r.heal, "CENTER")
    r.healS:Hide()
    r.healF = Text(r.marks, "GameFontHighlightSmall")
    r.healF:SetPoint("CENTER", r.heal, "CENTER")
    r.healF:Hide()
    r.name = Text(over, "GameFontHighlight")
    r.name:SetPoint("LEFT", over, "LEFT", E.RH, 0)
    r.name:SetPoint("RIGHT", over, "RIGHT", -44, 0)   -- (further left with a mark: E.PaintRow)
    -- how many of your team have them targeted: a number on red, on the right
    r.tbox = r:CreateTexture(nil, "ARTWORK")
    r.tbox:SetSize(right - 4, E.RH - 4)
    r.tbox:SetPoint("RIGHT", r, "RIGHT", -2, 0)
    r.tbox:SetColorTexture(0.6, 0.1, 0.08, 0.9)
    r.tbox:Hide()
    r.tgt = Text(r, "GameFontHighlightSmall", "CENTER")
    r.tgt:SetPoint("CENTER", r.tbox, "CENTER", 0, 0)
    r:SetScript("OnEnter", RowTip)
    r:SetScript("OnLeave", GameTooltip_Hide)
    E.rows[i] = r
    return r
end
function E.Build()
    local f = CreateFrame("Frame", "WatchXBGEnemies", UIParent)
    E.fr = f
    f:SetSize(E.W, E.TOP + E.RH + 6)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetScale(K.ClampScale(db().bgEnemiesScale))
    K.LoadPoint(f, "bgEnemiesPoint", { "TOPRIGHT", "TOPRIGHT", -340, -170 })
    f.wxName = "Enemy team"
    K.Flat(f)
    E.Alpha()
    -- (the Enemies list's title line: its font, gold, the count at the end in the accent colour)
    f.title = Text(f, "GameFontNormal")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -6)
    f.count = Text(f, "GameFontNormal", "RIGHT")
    f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
    local A = ns.C and ns.C.accent or { 1, 0.82, 0 }
    f.count:SetTextColor(A[1], A[2], A[3])
    -- (no one yet: a line of its own under the title, not at the title's end – too long there, over the team's name)
    f.wait = Text(f, "GameFontHighlightSmall")
    f.wait:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(E.TOP + 3))
    f.wait:SetPoint("RIGHT", f, "RIGHT", -8, 0)
    f.wait:SetTextColor(0.6, 0.6, 0.6)
    f.wait:SetText("Waiting for the scoreboard")
    f.wait:Hide()
    f:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(f) end
    f:SetScript("OnDragStart", function(self) if ns.IsMoving() and not self.onBar then self.dragging = true; self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        K.SavePoint(self, "bgEnemiesPoint")
    end)
    f:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() or self.onBar then return end   -- (on the planner bar: its size)
        K.Rescale(self, "bgEnemiesScale", delta)
        K.SavePoint(self, "bgEnemiesPoint")
        if E.label then E.label:Set(self, Title()) end
    end)
    f:EnableMouse(false)
    f:Hide()
end
-- what it lists: the example (unlocked or shown as one, and nobody real), or the other team
function E.Shown()
    if (E.test or E.moving) and #E.list == 0 then
        if not E.sample then
            E.sample = {}
            for _, s in ipairs(E.SAMPLE) do
                E.sample[#E.sample + 1] = { key = s[1]:gsub(" ", "-"), name = s[1], class = s[2], pct = s[3], rank = s.rank, sample = s }
            end
        end
        return E.sample
    end
    return E.list
end
-- the rows: one each, in class order (the game's secure buttons: set out of a fight only)
function E.Layout()
    local f = E.fr
    if not f then return end
    if InCombatLockdown() then E.after = true return end
    E.after = nil
    local list = E.Shown()
    if list == E.list then
        table.sort(list, function(a, b)
            local ca, cb = E.CLASS_ORDER[a.class or ""] or 99, E.CLASS_ORDER[b.class or ""] or 99
            if ca ~= cb then return ca < cb end
            return a.name < b.name
        end)
    end
    for i, e in ipairs(list) do
        local r = E.rows[i] or E.NewRow(i)
        if r.e ~= e then r.e, r.state, r.cls = e, nil, nil end
        e.row = r
        e.laid = e.class or ""
        local mac = (not e.sample and ns.TargetMacro) and ns.TargetMacro(e.first, e.name, e.key) or ""
        if r.mac ~= mac then r.mac = mac; r:SetAttribute("macrotext1", mac) end
        r.bound = (not e.sample) and e.key or nil
        r:EnableMouse(not E.moving)
        r:Show()
    end
    for i = #list + 1, #E.rows do
        local r = E.rows[i]
        if r.e and r.e.row == r then r.e.row = nil end
        r.e, r.bound = nil, nil
        r:Hide()
    end
    f:SetHeight(E.TOP + math.max(1, #list) * (E.RH + E.GAP) + 4)
end
-- what a row shows besides its health: class, name, dead, the marks, the count, your target, dim when out of sight
function E.PaintRow(r, now)
    local e = r.e
    if not e then return end
    local s = e.sample
    if not e.class then e.class = E.ClassFor(e) end
    if r.cls ~= (e.class or "") then
        r.cls = e.class or ""
        local cr, cg, cb = K.ClassColor(e.class)
        r.hp:SetStatusBarColor(cr * 0.6, cg * 0.6, cb * 0.6, 0.9)   -- (the Enemies list's rows' colour)
        r.bg:SetColorTexture(cr * 0.2, cg * 0.2, cb * 0.2, 0.9)
        E.Icon(r.icon, e.class)
    end
    if r.nameT ~= e.name then r.nameT = e.name; r.name:SetText(e.name) end
    if r.rankN ~= (e.rank or 0) then   -- (their rank from the scoreboard: its badge, the name moved over for it)
        r.rankN = e.rank or 0
        if e.rank then E.RankIcon(r.rank, e.rank) end
        r.rank:SetShown(e.rank ~= nil)
        r.name:SetPoint("LEFT", r.name:GetParent(), "LEFT", E.RH + (e.rank and (E.RH - 2) or 0), 0)
    end
    if e.dead and e.backAt and now >= e.backAt and e.deadSeen and now - e.deadSeen < 1 then
        e.backAt = now + 2   -- (seen dead this very moment: they haven't released – looked at again soon, not alive for one tick)
    elseif e.dead and e.backAt and now >= e.backAt then   -- (the wave has been: back, at full health)
        e.dead, e.backAt = nil, nil
        r.state = "back"
        r.hp:SetMinMaxValues(0, 1); r.hp:SetValue(1); r.pct:SetText("")
        r.name:SetTextColor(1, 1, 1); r.pct:SetTextColor(1, 1, 1)
    end
    local dead = e.dead or (s and s.dead)
    local state = dead and "dead" or (s and "sample") or (r.state == "seen" and "seen") or (r.state == "back" and "back") or "unseen"
    if state ~= r.state or state == "sample" then
        r.state = state
        r.name:SetTextColor(dead and 0.55 or 1, dead and 0.55 or 1, dead and 0.55 or 1)
        r.pct:SetTextColor(1, dead and 0.3 or 1, dead and 0.25 or 1)
        if dead then
            r.hp:SetMinMaxValues(0, 1); r.hp:SetValue(0); r.mp:SetValue(0)
            r.pct:SetText("DEAD")
        elseif s then
            r.hp:SetMinMaxValues(0, 100); r.hp:SetValue(e.pct or 100); r.pct:SetText((e.pct or 100) .. "%")
            local pc = E.POWER[E.CLASS_POWER[e.class] or 0]
            r.mp:SetMinMaxValues(0, 100); r.mp:SetValue(e.class == "WARRIOR" and 30 or 80)
            r.mp:SetStatusBarColor(pc[1], pc[2], pc[3])
        elseif state == "unseen" then
            r.hp:SetMinMaxValues(0, 1); r.hp:SetValue(1); r.mp:SetValue(0); r.pct:SetText("")
        end
    end
    local live = s and not s.stale or (e.seen and now - e.seen <= E.STALE)
    local a = (dead or live) and 1 or 0.55
    if r.alpha ~= a then r.alpha = a; r:SetAlpha(a) end
    local heal = s and s.heal or (not s and ns.db and ns.db.plateHealer ~= false and ns.IsHealer and ns.IsHealer(e.key))
    r.heal:SetShown(heal and not dead and true or false)
    local hid = not heal and not s and not dead and ns.db and ns.db.plateHealer ~= false and ns.score and ns.score.hid
    hid = hid and e.key and hid[e.key]
    if (hid and e.key or nil) ~= r.hidK then   -- (its spec hidden by the game: the game's own +, E.SpecPlus)
        r.hidK = hid and e.key or nil
        if r.hidR then r.hidR:Hide(); r.hidR = nil end
        if hid then r.hidR = E.SpecPlus(r, hid.v) end
    end
    local flag = s and s.flag or (not s and E.carrier ~= nil and (E.carrier == e.key or E.carrier == e.first))
    if flag and ns.BG and ns.BG.BANNER then r.flag:SetTexture(ns.BG.BANNER[ns.BG.Mine()]) end
    r.flag:SetShown(flag and true or false)
    local room = 44 + (((heal and not dead) or r.hidR) and 14 or 0) + (flag and 15 or 0)   -- (the name: up to the marks, or the %)
    if r.room ~= room then r.room = room; r.name:SetPoint("RIGHT", r.name:GetParent(), "RIGHT", -room, 0) end
    local tgt = s and s.tgt or e.tgt or 0
    if r.tgtN ~= tgt then
        r.tgtN = tgt
        r.tgt:SetText(tgt > 0 and tostring(tgt) or "")
        r.tbox:SetShown(tgt > 0)
    end
    local mine = s and s.mine or (not s and E.targetKey ~= nil and E.targetKey == e.key)
    r.sel:SetShown(mine and true or false)
end
function E.Paint(now)
    local f = E.fr
    if not (f and f:IsShown()) then return end
    local c, how = E.CarrierKey()
    if c ~= E.carrier and ns.Log then ns.Log("bg", "enemy flag carrier", tostring(c), how) end   -- (/wx log: where it came from)
    E.carrier = c
    local list, alive = E.Shown(), 0
    E.pass = (E.pass or 0) + 1   -- (each row painted once a look round)
    for i, e in ipairs(list) do
        local r = E.rows[i]
        if r and r.e == e then E.PaintRow(r, now); r.wxPass = E.pass end
        if not (e.dead or (e.sample and e.sample.dead)) then alive = alive + 1 end
    end
    for _, r in ipairs(E.rows) do   -- (one that joined in a fight, its row not set yet: the rows still show theirs)
        if r.wxPass ~= E.pass and r.e and r.e.row == r and r:IsShown() then E.PaintRow(r, now) end
    end
    local fac = ns.BG and ns.BG.Theirs and ns.BG.Theirs() or "Horde"
    if f.titleT ~= fac then f.titleT = fac; f.title:SetText(fac) end
    f.count:SetText(#list > 0 and (alive .. "/" .. #list) or "")
    f.wait:SetShown(#list == 0)
end
local ticker
local function Ticker(on)
    if on and not ticker then
        ticker = C_Timer.NewTicker(0.4, function() ns.Safe("battleground enemies", E.Tick) end)
    elseif not on and ticker then
        ticker:Cancel()
        ticker = nil
    end
end
E.Ticking = function() return ticker ~= nil end
function E.Tick()
    local now = GetTime()
    E.Scan(now)
    -- the scoreboard asked for every 5 seconds while the list is shorter than your team (the start of a game) – till
    -- three asks in a row brought no one new (a team short of players: it stays shorter; the 20 s ask goes on)
    local mates = tonumber(Plain(GetNumGroupMembers and GetNumGroupMembers())) or 0
    if #E.list < mates and now - (E.asked or 0) > 5 and (E.misses or 0) < 3 and RequestBattlefieldScoreData then
        if E.askedN and #E.list <= E.askedN then E.misses = (E.misses or 0) + 1 else E.misses = 0 end
        E.asked, E.askedN = now, #E.list
        pcall(RequestBattlefieldScoreData)
    end
    if E.Stale() then E.Place() end   -- (the Enemies list hid, the bar came, it moved or shrank)
    E.Paint(now)
    if E.grid and E.grid:IsShown() then E.GridPaint() end
end
function E.Refresh()
    if not db() then return end
    local bg = E.InBG()
    E.bigNow = bg and E.Big() or nil   -- (Alterac Valley: no list, the grid – its squares read as the list's rows)
    E.GridRefresh()   -- (plain frames: in a fight too)
    local gridLive = E.bigNow and E.GridOn() and true or false
    if InCombatLockdown() then E.after = true; if gridLive then Ticker(true) end return end
    local inBG = bg and (not E.bigNow or E.BigList())
    if not bg and #E.list > 0 then E.Reset() end
    local want = E.On() and (inBG or E.test or E.moving) and true or false
    if want and not E.fr then E.Build() end
    if E.fr then
        if want then E.Layout(); E.fr:Show() else E.fr:Hide() end
    end
    Ticker((want and inBG) or gridLive)
    if want and E.Stale() then E.Place() end
    if want then E.Paint(GetTime()) end
end
-- Under the PvP planner bar (Settings > Battlegrounds, off unless ticked): where the Enemies list is hidden in a
-- battleground, the enemy team hangs 1 px under the planner bar, as wide and as big as it. Measured and put at that
-- spot, not hung on it (its rows are the game's guarded buttons: a bar they hung on would be blocked in a fight), so
-- only out of a fight; the bar moved (Unlock bars), it follows.
-- (the Enemies list's title bar alone in a battleground, its buttons kept: the team hangs under that instead – the
-- planner bar sits on top of it then)
function E.Under()
    local nb = _G.WatchXNearby
    if ns.NearbyBarOnly and ns.NearbyBarOnly() and nb and nb:IsShown() then return nb end
    local bar = _G.WatchXPlanBar
    if bar and bar:IsShown() and not (nb and nb:IsShown()) then return bar end
    return nil
end
function E.OnBar()
    if not db() then return false end
    -- (the Enemies list down to its title bar here: always under it – that's what it's kept for)
    if ns.NearbyBarOnly and ns.NearbyBarOnly() and E.Under() == _G.WatchXNearby then return true end
    if db().bgEnemiesOnBar ~= true then return false end
    return E.Under() ~= nil
end
-- where the bar it hangs under is now (moved, grown or shrunk – the Enemies list down to its title bar): placed again
function E.UnderSig()
    local bar = E.Under()
    if not bar then return nil end
    local l, b, w, s = bar:GetLeft(), bar:GetBottom(), bar:GetWidth(), bar:GetEffectiveScale()
    if not (l and b and w and s) then return nil end
    return ("%.1f|%.1f|%.1f|%.3f"):format(l, b, w, s)
end
function E.Stale()
    local f = E.fr
    if not f then return false end
    if (E.OnBar() or false) ~= (f.onBar or false) then return true end
    return f.onBar and (f.onBarTo ~= E.Under() or f.onBarSig ~= E.UnderSig()) or false
end
function E.Place()
    local f = E.fr
    if not f or f.dragging or InCombatLockdown() then return end
    if E.OnBar() then
        local bar = E.Under()
        local l, b, bes = bar:GetLeft(), bar:GetBottom(), bar:GetEffectiveScale()
        if not (l and b and bes) then return end
        local sc = bar:GetScale() or 1
        if f:GetScale() ~= sc then f:SetScale(sc) end
        local fes = f:GetEffectiveScale() or 1
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * bes / fes, b * bes / fes - 1)
        f:SetWidth(bar:GetWidth() or E.W)
        f.onBar, f.onBarTo, f.onBarSig = true, bar, E.UnderSig()
        E.Alpha()
    elseif f.onBar then   -- (back to its own spot and size)
        f.onBar, f.onBarTo, f.onBarSig = nil, nil, nil
        E.Alpha()
        f:SetScale(K.ClampScale(db().bgEnemiesScale))
        f:SetWidth(E.W)
        K.LoadPoint(f, "bgEnemiesPoint", { "TOPRIGHT", "TOPRIGHT", -340, -170 })
    end
    if E.label and E.moving then E.label:Set(f, Title()) end
end
function E.SetOnBar(v)
    db().bgEnemiesOnBar = v
    ns.Safe("battleground enemies", E.Place)
end
function E.Test()
    if InCombatLockdown() then return end
    E.test = true
    if E.testTimer then E.testTimer:Cancel() end
    E.testTimer = C_Timer.NewTimer(30, function() E.test = nil; ns.Safe("battleground enemies", E.Refresh) end)
    E.Refresh()
end
function ns.BGEnemiesMove(on)
    if on then
        if not E.On() then return end
        E.moving = true
        E.Refresh()
        local f = E.fr
        if f then
            f:EnableMouse(true)
            f:EnableMouseWheel(true)
            E.label = E.label or K.MakeLabel("WatchXBGEnemiesLabel")
            E.label:Set(f, Title())
        end
    else
        E.moving = nil
        local f = E.fr
        if f then
            if f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
            f:EnableMouse(false)
            f:EnableMouseWheel(false)
        end
        if E.label then E.label:Hide() end
        E.Refresh()
    end
end

-- ---------------------------------------------------------------- the small grid, for Alterac Valley
-- Too many there for the list: a small square in class colour for each enemy instead, grouped by class,
-- right under the PvP planner bar and as wide as it (asked for: "small squares, a grid, class colours, under the
-- bar"). Without the bar: its own spot (Unlock bars). Who: from the scoreboard,
-- and as the list's rows read them (the same light ticker): bright when near you (on a nameplate, your target, focus
-- or mouseover in the last 2 s), faded when not, red when dead (asked for). Point at a square: who it is. Always a
-- whole team's 40 squares, four full rows of 10 as wide as the bar (seen in game: 20 a row too small, 14 a row left
-- the last one 2 short); one not there yet a dark square, so a gap in their team shows.
E.GRID_PER, E.GRID_GAP, E.GRID_W, E.GRID_TEAM, E.GRID_NEAR = 10, 2, 206, 40, 2
E.GRID_DEAD = { 0.85, 0.1, 0.1 }
E.GRID_ORDER = { WARRIOR = 1, PALADIN = 2, HUNTER = 3, ROGUE = 4, PRIEST = 5, SHAMAN = 6, MAGE = 7, WARLOCK = 8, DRUID = 9 }
E.GRID_SAMPLE = { "WARRIOR", "WARRIOR", "WARRIOR", "WARRIOR", "WARRIOR", "WARRIOR", "PALADIN", "PALADIN", "PALADIN",
    "PALADIN", "HUNTER", "HUNTER", "HUNTER", "HUNTER", "HUNTER", "ROGUE", "ROGUE", "ROGUE", "ROGUE", "PRIEST",
    "PRIEST", "PRIEST", "PRIEST", "PRIEST", "SHAMAN", "SHAMAN", "SHAMAN", "MAGE", "MAGE", "MAGE", "MAGE", "MAGE",
    "WARLOCK", "WARLOCK", "WARLOCK", "WARLOCK", "DRUID", "DRUID", "DRUID", "DRUID" }
function E.GridOn() return E.On() and db().bgEnemyGrid ~= false end
local function GridTitle()
    if E.grid.onBar then return "|cffffd100Enemy grid|r under the PvP planner bar, move the bar" end
    return "|cffffd100Enemy grid|r, drag to move"
end
function E.GridBuild()
    local f = CreateFrame("Frame", "WatchXBGEnemyGrid", UIParent)
    f:SetSize(E.GRID_W, 20)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f.wxName = "Enemy grid"
    f.cells = {}
    f:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(f) end
    f:SetScript("OnDragStart", function(self) if ns.IsMoving() and not self.onBar then self.dragging = true; self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "bgGridPoint")
    end)
    f:EnableMouse(false)
    f:Hide()
    E.grid = f
end
-- under the planner bar when it's there (hung on it: the squares are plain frames, fine in a fight too), else its spot
-- (the Enemies list down to its title bar here: under that, as the team list in the other battlegrounds – seen in
-- game: the grid on top of the list. Measured, not hung on it, as E.Place does; it moved: placed again)
function E.GridPlace()
    local f, bar = E.grid, _G.WatchXPlanBar
    if not f or f.dragging then return end
    local nb = _G.WatchXNearby
    local sig = nb and ns.NearbyBarOnly and ns.NearbyBarOnly() and E.Under() == nb and E.UnderSig() or nil
    if sig then
        if f.nbSig == sig then return end
        f.nbSig, f.placed, f.onBar = sig, nil, true
        f:SetScale(nb:GetScale() or 1)
        local k = nb:GetEffectiveScale() / (f:GetEffectiveScale() or 1)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", nb:GetLeft() * k, nb:GetBottom() * k - 2)
        f:SetWidth(nb:GetWidth() or E.GRID_W)
        return
    end
    f.nbSig = nil
    local on = bar ~= nil and bar:IsShown() and true or false
    if on == f.onBar and f.placed then return end
    f.placed, f.onBar = true, on
    f:ClearAllPoints()
    if on then
        f:SetScale(bar:GetScale() or 1)
        f:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
        f:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -2)
    else
        f:SetScale(1)
        f:SetWidth(E.GRID_W)
        K.LoadPoint(f, "bgGridPoint", { "TOPRIGHT", "TOPRIGHT", -580, -170 })   -- (left of the list's own spot)
    end
end
local function GridCell(i)
    local f = E.grid
    local c = f.cells[i]
    if c then return c end
    c = CreateFrame("Frame", nil, f)
    c.tex = c:CreateTexture(nil, "ARTWORK")
    c.tex:SetAllPoints()
    c:SetScript("OnEnter", function(self)
        if not self.e or (ns.IsMoving and ns.IsMoving()) then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        local e = self.e
        local cr, cg, cb = K.ClassColor(e.class)
        GameTooltip:AddLine(e.name, cr, cg, cb)
        local cls = e.class and (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[e.class]
            or (e.class:sub(1, 1) .. e.class:sub(2):lower())) or "Class not told"
        GameTooltip:AddLine(cls .. (e.rank and (", rank " .. e.rank) or ""), 1, 1, 1)
        if ns.IsHealer and e.key and ns.IsHealer(e.key) then GameTooltip:AddLine("Healer", 0.25, 1, 0.25) end
        if self.state == "dead" then GameTooltip:AddLine("Dead", 1, 0.3, 0.25)
        elseif self.state == "far" then GameTooltip:AddLine("Not near you", 0.7, 0.7, 0.7) end
        GameTooltip:Show()
    end)
    c:SetScript("OnLeave", GameTooltip_Hide)
    f.cells[i] = c
    return c
end
-- the other team (or the example), grouped by class: the list's own entries, sorted again only when it changed
function E.GridList()
    if E.test or ((E.moving or E.gridTest) and not E.bigNow) then
        if not E.gridSample then
            E.gridSample = {}
            for i, c in ipairs(E.GRID_SAMPLE) do   -- (a few dead, some far off)
                E.gridSample[i] = { name = "Enemy " .. i, class = c, state = (i % 9 == 3) and "dead" or (i % 4 == 0) and "far" or "near" }
            end
        end
        return E.gridSample
    end
    if not E.gridSorted then
        local t = {}
        for i, e in ipairs(E.list) do t[i] = e end
        table.sort(t, function(a, b)
            local x, y = E.GRID_ORDER[a.class or ""] or 99, E.GRID_ORDER[b.class or ""] or 99
            if x ~= y then return x < y end
            return tostring(a.name) < tostring(b.name)
        end)
        E.gridSorted = t
    end
    return E.gridSorted
end
function E.GridPaint()
    local f = E.grid
    if not f then return end
    E.GridPlace()
    local list = E.GridList()
    local per, gap = E.GRID_PER, E.GRID_GAP
    local w = f:GetWidth() or E.GRID_W
    if w <= 0 then w = E.GRID_W end
    local slots = math.max(#list, E.GRID_TEAM)
    if f.layW ~= w or f.laySlots ~= slots then   -- (laid out again only when the size changed)
        f.layW, f.laySlots = w, slots
        local s = math.max(4, math.floor((w - (per - 1) * gap) / per * 10) / 10)
        for i = 1, slots do
            local c = GridCell(i)
            local col, row = (i - 1) % per, math.floor((i - 1) / per)
            c:SetSize(s, s)
            c:ClearAllPoints()
            c:SetPoint("TOPLEFT", f, "TOPLEFT", col * (s + gap), -row * (s + gap))
            c:Show()
        end
        for i = slots + 1, #f.cells do f.cells[i]:Hide(); f.cells[i].e, f.cells[i].state = nil, nil end
        local rows = math.ceil(slots / per)
        f:SetHeight(rows * s + (rows - 1) * gap)
    end
    local now, moving = GetTime(), (ns.IsMoving and ns.IsMoving()) and true or false
    for i = 1, slots do
        local c, e = f.cells[i], list[i]
        local state, cls = "empty", nil
        if e then
            if e.dead and e.backAt and now >= e.backAt then
                if e.deadSeen and now - e.deadSeen < 1 then e.backAt = now + 2   -- (seen dead this very moment: not released yet)
                else e.dead, e.backAt = nil, nil end   -- (their wave came)
            end
            state = e.state or (e.dead and "dead") or ((e.near and now - e.near <= E.GRID_NEAR) and "near") or "far"
            cls = e.class
        end
        if c.state ~= state or c.cls ~= cls then   -- (only a change painted)
            c.state, c.cls = state, cls
            if state == "empty" then c.tex:SetColorTexture(0.08, 0.08, 0.08, 0.6)   -- (not there yet)
            elseif state == "dead" then c.tex:SetColorTexture(E.GRID_DEAD[1], E.GRID_DEAD[2], E.GRID_DEAD[3], 1)
            else
                local cr, cg, cb = 0.45, 0.45, 0.45   -- (class not told: grey)
                if cls then cr, cg, cb = K.ClassColor(cls) end
                c.tex:SetColorTexture(cr, cg, cb, state == "near" and 1 or 0.3)
            end
        end
        c.e = e
        local m = e ~= nil and not moving
        if c.mouse ~= m then c.mouse = m; c:EnableMouse(m) end
    end
    f.count = #list
end
-- shown in Alterac Valley (and an example, or Unlock bars); else away
function E.GridRefresh()
    if not db() then return end
    local big = E.InBG() and E.Big()
    local want = E.GridOn() and (big or E.test or E.gridTest or E.moving) and true or false
    if want and not E.grid then E.GridBuild() end
    if not E.grid then return end
    if want then
        E.GridPaint()
        E.grid:Show()
        if big and not E.gridAsked and RequestBattlefieldScoreData then E.gridAsked = true; pcall(RequestBattlefieldScoreData) end
    else
        E.grid:Hide()
    end
    if not big then E.gridAsked = nil end
    if big then Ticker(want or (E.On() and E.BigList()) and true or false) end   -- (Alterac Valley: the reads for the grid, and for the list when that's on there)
end
-- What's new / Show example: the grid for 30 seconds, made-up classes
function E.GridTest()
    E.gridTest = true
    if E.gridTimer then E.gridTimer:Cancel() end
    E.gridTimer = C_Timer.NewTimer(30, function() E.gridTest = nil; ns.Safe("battleground enemies", E.GridRefresh) end)
    E.GridRefresh()
end
function ns.BGEnemyGridMove(on)
    E.GridRefresh()
    local f = E.grid
    if not f then return end
    if on and f:IsShown() then
        f:EnableMouse(not f.onBar)
        E.gridLabel = E.gridLabel or K.MakeLabel("WatchXBGEnemyGridLabel")
        E.gridLabel:Set(f, GridTitle())
    else
        if f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
        f:EnableMouse(false)
        if E.gridLabel then E.gridLabel:Hide() end
    end
end

-- ---------------------------------------------------------------- the game's scoreboard in class colours
-- a name as the scoreboard writes it ("First Last", "First-Last", "First - Realm", coloured or not): its class
-- (a text's key and first name never change: worked out once for each text – the scoreboard's hundreds of lines are
--  asked again at every update of it. Whose class it is, is looked up anew each time. false: not a name.)
E.boardKeys, E.boardKeysN = {}, 0
function E.ClassByName(text)
    if type(text) ~= "string" or text == "" or #text > 60 then return nil end
    local p = E.boardKeys[text]
    if p == nil then
        -- (a number with nothing of the game's codes in it – a score: never a name, and not kept, they change all the time)
        if not text:find("|", 1, true) and text:find("%d") then return nil end
        local t = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")
        t = t:match("^%s*(.-)%s*$") or ""
        if t == "" or t:find("%d") then p = false
        else
            local key = t:gsub("%s*%-%s*", "-"):gsub("%s+", "-")
            p = { key, key:match("^[^%-]+") }
        end
        if E.boardKeysN >= 2000 then E.boardKeys, E.boardKeysN = {}, 0 end   -- (never without end)
        E.boardKeys[text] = p
        E.boardKeysN = E.boardKeysN + 1
    end
    if not p then return nil end
    local key, first = p[1], p[2]
    local S = ns.score or {}
    local c = (S.names and S.names[key]) or (E.mates and E.mates[key])
    if c then return c end
    local r = db() and db().enemies and db().enemies[key]
    c = r and S.Token and S.Token(r.class)
    if c then return c end
    return (S.firsts and first and S.firsts[first]) or (E.mates and first and E.mates[first]) or nil
end
-- your group's classes (the game tells those)
function E.Mates()
    local m = {}
    local function add(u)
        local k, _, first = ns.PlayerKey(u)
        local c = k and ns.score and ns.score.Token and ns.score.Token(select(2, UnitClass(u)))
        if c then m[k] = c; m[first] = (m[first] == nil or m[first] == c) and c or false end
    end
    add("player")
    local n = tonumber(Plain(GetNumGroupMembers and GetNumGroupMembers())) or 0
    local raid = IsInRaid and IsInRaid()
    for i = 1, n do add((raid and "raid" or "party") .. i) end
    E.mates = m
end
function E.Walk(f, out, depth)
    if depth > 8 or #out > 3000 then return end
    for _, r in ipairs({ f:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "FontString" then out[#out + 1] = r end
    end
    for _, c in ipairs({ f:GetChildren() }) do E.Walk(c, out, depth + 1) end
end
-- every name on the scoreboard that's open: in its class colour; returns whether one is open
function E.PaintBoard()
    local open = false
    for _, n in ipairs(E.BOARDS) do
        local f = _G[n]
        if type(f) == "table" and f.IsShown and f:IsShown() then
            open = true
            if E.ColorsOn() then
                if not E.mates then E.Mates() end
                local list = {}
                pcall(E.Walk, f, list, 0)
                local known = E.boardCls or {}
                E.boardCls = known
                for _, fs in ipairs(list) do
                    local text = Plain(fs:GetText())
                    -- (hundreds of lines twice a second: each text looked up once, till the scoreboard says more)
                    local cls = text and known[text]
                    if cls == nil and text then cls = E.ClassByName(text) or false; known[text] = cls end
                    if cls then
                        local cr, cg, cb = K.ClassColor(cls)
                        if text:find("|c", 1, true) then   -- (coloured in its text: the text in ours)
                            local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                            local new = ("|cff%02x%02x%02x"):format(math.floor(cr * 255), math.floor(cg * 255), math.floor(cb * 255)) .. plain .. "|r"
                            if new ~= text then fs:SetText(new) end
                        else
                            fs:SetTextColor(cr, cg, cb)
                        end
                    end
                end
            end
        end
    end
    return open
end
local boardTicker
function E.BoardTick()
    if E.BoardShown() then   -- (how things stand while it's open: what Esc changes is measured from it)
        E.escWas = E.EscState()
        if E.escWas.focus then E.escFocus = E.escWas.focus end
    end
    if not E.PaintBoard() and boardTicker then boardTicker:Cancel(); boardTicker = nil end
end
-- Esc and the scoreboard (seen in game: Esc left it open till it was clicked). Nothing of WatchX's takes Esc, so the
-- game's own steps are noted for /wx bg check: how things stood at the last look while it was open, and what Esc
-- changed. The game's Esc first stops a spell being aimed, clears your target when it thinks a gamepad is in use, and
-- only then closes its windows (those it counts as open). A text box with the keyboard gets Esc before all of that.
function E.BoardShown()
    for _, n in ipairs({ "PVPMatchScoreboard", "PVPMatchResults" }) do
        local f = _G[n]
        if type(f) == "table" and f.IsShown and f:IsShown() then return f end
    end
end
local function Named(f)
    if type(f) ~= "table" or not f.GetName then return nil end
    local ok, n = pcall(f.GetName, f)
    return ok and Plain(n) or "one without a name"
end
local function Yes(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, v = pcall(fn, ...)
    return ok and Plain(v) and true or false
end
function E.EscState()
    return {
        target = Yes(UnitExists, "target"),
        menu = type(GameMenuFrame) == "table" and Yes(GameMenuFrame.IsShown, GameMenuFrame),
        aim = Yes(SpellIsTargeting),
        pad = Yes(IsGamePadCursorControlEnabled),
        focus = GetCurrentKeyBoardFocus and Named(GetCurrentKeyBoardFocus()) or nil,
        panel = GetUIPanel and Named(GetUIPanel("center")) or nil,
    }
end
function E.EscAfter()
    local was, f = E.escWas, E.BoardShown()
    if not (was and f) then return end
    local now, why = E.EscState(), nil
    if was.panel ~= Named(f) then
        why = "the game didn't count it as an open window, so Esc went past it" .. (now.menu and not was.menu and " and opened the game menu" or "")
    elseif was.target and not now.target then
        why = "it cleared your target first. The game does that before it closes windows when it thinks you play with a gamepad"
    elseif was.aim and not now.aim then
        why = "it stopped a spell you were aiming first"
    elseif was.pad ~= now.pad then
        why = "it switched the gamepad cursor first"
    else
        why = "something took Esc before the game closes its windows, such as a menu or another addon"
    end
    E.escNote = why
end
function E.EscLine()
    local out = {}
    if E.escNote then out[#out + 1] = "The last time Esc didn't close the scoreboard, " .. E.escNote .. "." end
    if E.escFocus then out[#out + 1] = ("While the scoreboard was open, a text box (%s) had the keyboard, so Esc went to it first."):format(E.escFocus) end
    return #out > 0 and table.concat(out, " ") or nil
end
if hooksecurefunc and type(ToggleGameMenu) == "function" then
    hooksecurefunc("ToggleGameMenu", function() ns.Safe("scoreboard esc", E.EscAfter) end)
end
function E.BoardOpened()
    E.Mates()
    E.boardCls = {}
    E.PaintBoard()
    if not boardTicker and C_Timer and C_Timer.NewTicker then
        boardTicker = C_Timer.NewTicker(0.5, function() ns.Safe("scoreboard colours", E.BoardTick) end)
    end
end
E.BoardTicking = function() return boardTicker ~= nil end
-- (the game's scoreboard frames: hooked once each, when they exist – some load later)
E.hooked = {}
function E.HookBoards()
    for _, n in ipairs(E.BOARDS) do
        local f = _G[n]
        if type(f) == "table" and f.HookScript and not E.hooked[n] then
            E.hooked[n] = true
            f:HookScript("OnShow", function() ns.Safe("scoreboard colours", E.BoardOpened) end)
            if f:IsShown() then ns.Safe("scoreboard colours", E.BoardOpened) end
        end
    end
    if not E.hooked.update and type(WorldStateScoreFrame_Update) == "function" and hooksecurefunc then
        E.hooked.update = true
        hooksecurefunc("WorldStateScoreFrame_Update", function() ns.Safe("scoreboard colours", E.PaintBoard) end)
    end
    E.HookPVP()
end
-- Forever's scoreboard draws its rows again many times a second while it's open (it asks for the scores each frame),
-- each name in its team's colour, so ours came only at the next look, up to half a second on (seen in game: on
-- opening the names turned late). So right after the game draws each name, its class colour on it, and a gold band
-- on your own row. (Hooked on the game's own pieces before it makes its rows: they take their functions then.)
-- Your own name as the scoreboard writes it: alone, or with the part after it ("Rikerud Gg"), which the game may give
-- for you yourself or not at all (seen in game: none), so the game's own mark below is what finds you.
function E.IsMe(name)
    if type(name) ~= "string" then return false end
    local me, tail = UnitName("player")
    me, tail = Plain(me), Plain(tail)
    if type(me) ~= "string" or me == "" then return false end
    local function Squash(s) return (s:gsub("[%s%-]", "")) end
    name = Squash(name)
    local tails = { "", tail, Plain(GetRealmName and GetRealmName()) }
    for i = 1, 3 do
        if type(tails[i]) == "string" and name == Squash(me .. tails[i]) then return true end
    end
    return false
end
-- The game writes your own row white and everyone else's in their team's colour: read before ours goes on.
function E.GameSaysMe(text)
    local ok, r, g, b = pcall(text.GetVertexColor, text)
    if not ok or type(r) ~= "number" or (issecretvalue and (issecretvalue(r) or issecretvalue(g) or issecretvalue(b))) then return false end
    return r > 0.99 and g > 0.99 and b > 0.99
end
function E.Band(frame, me)
    me = me and true or false
    if me and not frame.wxMe then
        local band = frame:CreateTexture(nil, "BORDER")
        band:SetAllPoints(frame)
        band:SetColorTexture(1, 0.82, 0, 0.3)
        for _, edge in ipairs({ "TOP", "BOTTOM" }) do
            local line = frame:CreateTexture(nil, "BORDER", nil, 1)
            line:SetColorTexture(1, 0.82, 0, 0.9)
            line:SetHeight(1)
            line:SetPoint(edge .. "LEFT", frame, edge .. "LEFT")
            line:SetPoint(edge .. "RIGHT", frame, edge .. "RIGHT")
            band[edge] = line
        end
        frame.wxMe = band
    end
    if frame.wxMe then
        frame.wxMe:SetShown(me)
        frame.wxMe.TOP:SetShown(me)
        frame.wxMe.BOTTOM:SetShown(me)
    end
end
-- The game fills a row, then at once its cells: the row is kept so its name cell can band it.
function E.RowPainted(frame, row)
    E.lastRow = frame
    E.Band(frame, E.ColorsOn() and type(row) == "table" and E.IsMe(Plain(row.name)))
end
function E.NamePainted(cell, row)
    if not (E.ColorsOn() and type(row) == "table" and cell.text) then return end
    local me = E.GameSaysMe(cell.text) or E.IsMe(Plain(row.name))
    local cls = ns.score and ns.score.Token and ns.score.Token(row.classToken)
    if cls then cell.text:SetTextColor(K.ClassColor(cls)) end
    local frame = E.lastRow
    if me and frame and frame.rowData == row then E.Band(frame, true) end
end
function E.HookPVP()
    if E.hooked.pvp or not hooksecurefunc or type(PVPCellNameMixin) ~= "table" or type(PVPRowMixin) ~= "table" then return end
    E.hooked.pvp = true
    hooksecurefunc(PVPCellNameMixin, "Populate", function(cell, row) ns.Safe("scoreboard colours", E.NamePainted, cell, row) end)
    hooksecurefunc(PVPRowMixin, "Populate", function(frame, row) ns.Safe("scoreboard colours", E.RowPainted, frame, row) end)
end
E.HookPVP()   -- (the game's scoreboard is loaded before WatchX: hooked now, before its first rows)

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE",
    "UPDATE_BATTLEFIELD_SCORE", "ADDON_LOADED", "PLAYER_TARGET_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
    if not db() then return end
    if e == "PLAYER_ENTERING_WORLD" then   -- (a new place: a new game, its own players)
        E.Reset()
        E.mates = nil
        ns.Safe("scoreboard colours", E.HookBoards)
        ns.Safe("battleground enemies", E.Refresh)
    elseif e == "ADDON_LOADED" then
        ns.Safe("scoreboard colours", E.HookBoards)
    elseif e == "UPDATE_BATTLEFIELD_SCORE" then   -- (after the game's own: its names drawn, ours on them)
        if E.boardCls and next(E.boardCls) then E.boardCls = {} end   -- (more classes known now)
        ns.Safe("scoreboard colours", E.PaintBoard)
    elseif e == "PLAYER_TARGET_CHANGED" then
        if E.fr and E.fr:IsShown() and E.InBG() then
            E.targetKey = Plain(UnitExists("target")) and (ns.PlayerKey("target")) or nil
            ns.Safe("battleground enemies", E.Paint, GetTime())
        end
    elseif e == "GROUP_ROSTER_UPDATE" then
        E.mates = nil
        if E.boardCls and next(E.boardCls) then E.boardCls = {} end
        if E.after or not (E.fr and E.fr:IsShown()) then ns.Safe("battleground enemies", E.Refresh) end
    elseif e == "PLAYER_REGEN_ENABLED" then
        if E.after then ns.Safe("battleground enemies", E.Refresh) end
    else
        ns.Safe("battleground enemies", E.Refresh)
    end
end)
