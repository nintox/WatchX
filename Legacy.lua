-- WatchX – the Legacy guide (Settings > Legacy guide; /wx legacy): the 65 Legacy Challenges, which you have, and the
-- easiest next ones, in two lists: for the character you're on (its class and level, its professions, its rank), and for
-- whichever character you use (the dungeons still missing, another class, professions, the rest).
--
-- Read from the game: the challenges are achievements of the game's, found by their names (English); done ones and what's
-- left of a dungeon list are the game's own. What this character has reached counts too (its level, a profession's
-- skill, its rank), should the game not say. Read when the page is opened, and while it's open; nothing runs otherwise.
-- What a challenge takes and the points for each reward are the guides' (December 2026), and the order is WatchX's own
-- guess at how long each takes.
local _, ns = ...
local LG = {}
ns.Legacy = LG
local Plain = ns.Plain

local CLASSES = { { "DRUID", "Druid" }, { "HUNTER", "Hunter" }, { "MAGE", "Mage" }, { "PALADIN", "Paladin" }, { "PRIEST", "Priest" },
    { "ROGUE", "Rogue" }, { "SHAMAN", "Shaman" }, { "WARLOCK", "Warlock" }, { "WARRIOR", "Warrior" } }
-- a crafting profession: its name, the game's number for it, the name its challenges have
local CRAFTS = { { "Alchemy", 171, "Alchemist" }, { "Blacksmithing", 164, "Blacksmith" }, { "Enchanting", 333, "Enchanter" },
    { "Engineering", 202, "Engineer" }, { "Leatherworking", 165, "Leatherworker" }, { "Tailoring", 197, "Tailor" } }
local GATHER = { "Herbalism", "Mining", "Skinning" }
local LEVELS, LEVEL_NAMES = { 25, 45, 60 }, { "Novice", "Experienced", "Master" }
local SKILLS, SKILL_NAMES = { 150, 225, 300 }, { "Journeyman", "Expert", "Artisan" }
local SKILL_FROM = { 1, 20, 35 }   -- (the level you need to learn that far)
local RANKS = { 3, 7, 10, 13, 14 }
local REWARDS = { { 15, "a toy, the Holstered Replica Ironforge Air Rifle" }, { 25, "a pet, the Spectral Bear Cub" },
    { 40, "the Spectral Bear Tabard" }, { 55, "a mount, the Reins of the Spectral Bear" } }

-- the rest, one by one: name, what it takes, the level it's for, about how long it takes (a class's 20 levels: 20 or more)
local REST = {
    { cat = "dungeon", name = "Novice Spelunker", level = 25, cost = 12, short = "Finish the six dungeons on its list, further down",
      how = "Finish Ragefire Chasm or Hall of Thanes, Ruins of Lordaeron, Wailing Caverns, The Deadmines, Shadowfang Keep and Excavation Site: Wetlands" },
    { cat = "dungeon", name = "Experienced Spelunker", level = 43, cost = 24, short = "Finish the ten dungeons for level 26 to 45",
      how = "Finish the ten dungeons for level 26 to 45, from Blackfathom Deeps to Krol'dok Stronghold" },
    { cat = "dungeon", name = "Master Spelunker", level = 60, cost = 45, short = "Finish the dungeons for level 46 to 60",
      how = "Finish the dungeons for level 46 to 60, from Razorfen Downs to The Shaper's Terrace" },
    { cat = "dungeon", name = "Conqueror of the Lair", level = 60, cost = 40, how = "Kill Onyxia in Onyxia's Lair" },
    { cat = "dungeon", name = "Conqueror of the Wilds", level = 60, cost = 70, how = "Kill all 13 bosses in Hyjal Summit" },
    { cat = "dungeon", name = "Conqueror of the Deeps", level = 60, cost = 70, how = "Kill all 8 bosses in Barrow Deeps" },
    { cat = "pvp", name = "Field of Honor: Week 4", level = 20, cost = 30, how = "Do week 4 of the Field of Honor journey" },
    { cat = "pvp", name = "Field of Honor: Week 7", level = 20, cost = 45, how = "Do week 7 of the Field of Honor journey" },
    { cat = "pvp", name = "Field of Honor: Week 10", level = 20, cost = 60, how = "Do week 10 of the Field of Honor journey" },
    { cat = "pvp", name = "Master of Alterac Valley", level = 60, cost = 65, how = "Exalted with your side's Alterac Valley faction" },
    { cat = "pvp", name = "Master of Darkspear Islands", level = 60, cost = 66, how = "Exalted with your side's Darkspear Islands faction" },
    { cat = "pvp", name = "Master of Warsong Gulch", level = 60, cost = 80, how = "Exalted with your side's Warsong Gulch faction" },
    { cat = "pvp", name = "Master of Arathi Basin", level = 60, cost = 81, how = "Exalted with your side's Arathi Basin faction" },
    { cat = "adventure", name = "Explorer", other = "Explore Azeroth", own = true, level = 50, cost = 40, short = "Explore every zone on one character", how = "Explore every zone on one character, the Explore Azeroth achievement" },
    { cat = "adventure", name = "Lord Valthalak Laid to Rest", level = 60, cost = 75, short = "The dungeon set quests, to Saving the Best for Last",
      how = "The dungeon set quests, from An Earnest Proposition to Saving the Best for Last" },
}

-- every challenge, in one list; byName: a name's letters and digits -> it
local ALL, byName = {}, {}
local function Norm(s) return type(s) == "string" and (s:lower():gsub("[^%w]", "")) or "" end
local function Add(c)
    ALL[#ALL + 1] = c
    byName[Norm(c.name)] = c
    if c.other then byName[Norm(c.other)] = c end
    return c
end
for _, k in ipairs(CLASSES) do
    for i, lv in ipairs(LEVELS) do Add({ cat = "class", name = LEVEL_NAMES[i] .. " " .. k[2], class = k[1], tier = i, need = lv }) end
end
for _, k in ipairs(CRAFTS) do
    for i, sk in ipairs(SKILLS) do Add({ cat = "craft", name = SKILL_NAMES[i] .. " " .. k[3], craft = k[1], tier = i, need = sk }) end
end
for _, r in ipairs(RANKS) do Add({ cat = "pvp", name = "Rank " .. r, rank = r, how = "Reach PvP rank " .. r }) end
for _, c in ipairs(REST) do Add(c) end
LG.ALL = ALL
local function Get(name) return byName[Norm(name)] end

-- ---------------------------------------------------------------- what the game says
local function Call(fn, ...)   -- a game call that may be missing or fail: its answers, or nothing
    if type(fn) ~= "function" then return nil end
    local function pack(ok, ...) if ok then return ... end end
    return pack(pcall(fn, ...))
end
-- the achievements that are ours, by name (one can be there twice: each copy kept)
local found, everything = 0, false
local seen = {}
local function Take(id)
    id = tonumber(Plain(id))
    if not id or seen[id] then return end
    seen[id] = true
    local _, title = Call(GetAchievementInfo, id)
    local c = byName[Norm(Plain(title))]
    if c then
        if not c.ids then c.ids = {}; found = found + 1 end
        c.ids[#c.ids + 1] = id
    end
    Take(Call(GetPreviousAchievement, id))   -- (one of a row: only the one you're at may be in the list)
    Take(Call(GetNextAchievement, id))
end
local function Find()
    if everything or (LG.scanned and not LG.again) then return end   -- (one name never found: not every category walked again each second)
    LG.again = nil
    wipe(seen)
    found = 0
    for _, c in ipairs(ALL) do c.ids = nil end
    local cats = Call(GetCategoryList)
    for _, cat in ipairs(type(cats) == "table" and cats or {}) do
        for i = 1, tonumber(Plain((Call(GetCategoryNumAchievements, cat, true)))) or 0 do
            Take((Call(GetAchievementInfo, cat, i)))
        end
    end
    everything = found == #ALL
    LG.scanned = found > 0   -- (none yet: the game's list not there – looked at again)
end
-- what's done of one with a list (dungeons, bosses): done, all, the names of those left
local function Parts(id)
    local n = tonumber(Plain((Call(GetAchievementNumCriteria, id)))) or 0
    if n < 2 then return nil end
    local done, left = 0, {}
    for i = 1, n do
        local text, _, ok = Call(GetAchievementCriteriaInfo, id, i)
        text = Plain(text)
        if Plain(ok) == true then done = done + 1 elseif type(text) == "string" and text ~= "" then left[#left + 1] = text end
    end
    return done, n, left
end
-- this character: class, level, its crafting skills (name -> skill), how many professions, PvP rank and points into it
local function Me()
    local me = { skills = {}, profs = 0 }
    local _, class = Call(UnitClass, "player")
    me.class, me.level = Plain(class), tonumber(Plain((Call(UnitLevel, "player")))) or 1
    local byId, names = {}, {}
    for _, k in ipairs(CRAFTS) do byId[k[2]] = k[1]; names[k[1]] = true end
    local a, b = Call(GetProfessions)
    for _, idx in ipairs({ a or false, b or false }) do
        if idx then
            local name, _, rank, _, _, _, line = Call(GetProfessionInfo, idx)
            name, rank, line = Plain(name), tonumber(Plain(rank)), tonumber(Plain(line))
            if name then me.profs = me.profs + 1 end
            local craft = byId[line or 0] or names[name or ""] and name
            if craft and rank then me.skills[craft] = rank end
        end
    end
    if me.profs == 0 and ns.GameSync and ns.GameSync.Skills then   -- (the older skill list)
        local sk = Call(ns.GameSync.Skills)
        if type(sk) == "table" then
            for _, k in ipairs(CRAFTS) do if sk[k[1]] then me.skills[k[1]] = sk[k[1]]; me.profs = me.profs + 1 end end
            for _, n in ipairs(GATHER) do if sk[n] then me.profs = me.profs + 1 end end
        end
    end
    if ns.Plan and ns.Plan.Rank then me.rank, me.earned = Call(ns.Plan.Rank) end
    return me
end
-- everything read again: each challenge's done, part / of / left; returns this character and how many are done
function LG.Read()
    Find()
    local me, n = Me(), 0
    for _, c in ipairs(ALL) do
        c.done, c.part, c.of, c.left = false, nil, nil, nil
        for _, id in ipairs(c.ids or {}) do
            local _, _, _, ok = Call(GetAchievementInfo, id)
            if Plain(ok) == true then c.done = true end
            if c.cat == "dungeon" and not c.done then
                local part, of, left = Parts(id)
                if part and part >= (c.part or 0) then c.part, c.of, c.left = part, of, left end
            end
        end
        if c.class and c.class == me.class and me.level >= c.need
            or c.craft and (me.skills[c.craft] or 0) >= c.need
            or c.rank and (me.rank or 0) >= c.rank then c.done = true end
        if c.done then n = n + 1 end
    end
    LG.known = found > 0
    return me, n
end

-- ---------------------------------------------------------------- the easiest next
-- each step: name, how, right (how far you are), cost (WatchX's guess: the lowest first)
local function LevelCost(from, to)   -- (a level takes longer the higher you are)
    local cost = 0
    for l = from, to - 1 do cost = cost + (l < 25 and 0.6 or l < 45 and 1 or 1.6) end
    return cost
end
-- the first of a class's or a craft's three that's still to do
local function NextOf(field, value)
    for _, c in ipairs(ALL) do if c[field] == value and not c.done then return c end end
end
local function Few(list, most)   -- (names on one line, or in most letters: as many as fit, and how many more)
    most = most or 64
    local all = table.concat(list, ", ")
    if #all <= most then return all end
    local t = list[1]
    for i = 2, #list do
        if #t + #list[i] > most - 14 then return t .. " and " .. (#list - i + 1) .. " more" end
        t = t .. ", " .. list[i]
    end
    return t
end
-- two lists, the easiest first: what this character does on its own, and what any of your characters can do
function LG.Steps(me)
    local own, any = {}, {}
    local function step(out, name, how, right, cost, level)
        out[#out + 1] = { name = name, how = how, right = right or "", cost = cost, level = level, at = #out + 1 }
    end
    -- the highest level you're known to have on any character: this one's, or a class challenge done
    local best = me.level
    for _, c in ipairs(ALL) do if c.class and c.done and c.need > best then best = c.need end end
    local c = me.class and NextOf("class", me.class)
    if c then
        step(own, c.name, "Reach level " .. c.need .. " on this character", me.level .. " / " .. c.need, LevelCost(me.level, c.need))
    end
    -- the professions: the next of each this character has; the others new, or begun by another character (by tier)
    local fresh, begun = {}, { {}, {}, {} }
    for _, k in ipairs(CRAFTS) do
        local nxt, have = NextOf("craft", k[1]), me.skills[k[1]]
        if nxt and have then
            step(own, nxt.name, "Get " .. k[1] .. " to " .. nxt.need, have .. " / " .. nxt.need,
                4 + (nxt.need - have) * (nxt.tier == 3 and 0.16 or 0.08) + LevelCost(me.level, SKILL_FROM[nxt.tier]))
        elseif nxt and nxt.tier == 1 then
            fresh[#fresh + 1] = k[1]
        elseif nxt then
            local t = begun[nxt.tier]
            t[#t + 1] = k[1]
        end
    end
    if #fresh > 0 then
        local how = Few(fresh)
        if me.profs < 2 then step(own, "Learn a crafting profession", how, "", 14)
        else step(any, "A new crafting profession", how, "", 15) end
    end
    for tier = 2, 3 do
        if #begun[tier] > 0 then
            step(any, "A profession from " .. SKILLS[tier - 1] .. " to " .. SKILLS[tier], Few(begun[tier]), "",
                4 + 75 * (tier == 3 and 0.16 or 0.08), SKILL_FROM[tier])
        end
    end
    -- the other classes: one to 25, or one that's been there further
    local alts = { {}, {}, {} }
    for _, k in ipairs(CLASSES) do
        local n = k[1] ~= me.class and NextOf("class", k[1])
        if n then alts[n.tier][#alts[n.tier] + 1] = k[2] end
    end
    if #alts[1] > 0 then
        step(any, "Another class to level 25", Few(alts[1]), "", 18)
    end
    for tier = 2, 3 do
        if #alts[tier] > 0 then
            step(any, "A class from level " .. LEVELS[tier - 1] .. " to " .. LEVELS[tier], Few(alts[tier]), "",
                LevelCost(LEVELS[tier - 1], LEVELS[tier]))
        end
    end
    -- the next PvP rank
    for _, r in ipairs(RANKS) do
        local rc = Get("Rank " .. r)
        if not rc.done then
            local T = ns.Plan and ns.Plan.RP_TOTAL
            local have = T and me.rank and (T[me.rank] or 0) + (tonumber(me.earned) or 0) or 0
            local go = T and T[r] and math.max(0, T[r] - have) or r * 900
            step(own, rc.name, rc.how .. ". /wx plan shows how many battlegrounds that takes", me.rank and ("Rank " .. me.rank) or "", 4 + go / 150)
            break
        end
    end
    local foh = false
    for _, e in ipairs(REST) do
        local week = e.name:find("^Field of Honor") ~= nil
        if not e.done and not (week and foh) then   -- (the weeks: only the next one)
            foh = foh or week
            local how = e.short or e.how
            if e.left and #e.left > 0 and (e.part or 0) > 0 then how = "Left: " .. Few(e.left) end
            -- (Explorer takes one character all the way, so it's this one's)
            step(e.own and own or any, e.name, how, e.of and (e.part .. " / " .. e.of) or "",
                e.cost * (e.of and e.of > 0 and 1 - e.part / e.of or 1) + 1.5 * LevelCost(e.own and me.level or best, e.level), e.level)
        end
    end
    for _, out in ipairs({ own, any }) do
        table.sort(out, function(a, b) if a.cost ~= b.cost then return a.cost < b.cost end return a.at < b.at end)
    end
    return own, any
end
-- the next reward: its points and what it is
function LG.Reward(n)
    for _, r in ipairs(REWARDS) do if n < r[1] then return r[1], r[2] end end
end

-- ---------------------------------------------------------------- its page (Settings > Legacy guide)
local GREEN, GREY = "|cff4fc88a", "|cff8a8f98"
local OWN, ANY = 4, 6   -- (how many of each list the page shows)
function ns.BuildLegacySettings()
    local page = CreateFrame("Frame", "WatchXLegacyOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Legacy guide")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("Your Legacy Points and the easiest ones to get next")
    local y = -50
    local function heading(text)
        y = y - 8
        ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    -- a row: its name, what it takes under it, and on the right how far you are
    local function row(label, hint, rowH)
        local right, name, _, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 130)
        local fs = page:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(ns.FontObj("GameFontHighlight"))
        fs.wxFont = true
        fs:SetPoint("TOPRIGHT", page, "TOPLEFT", right, hint and y - 6 or cy - 5)
        fs:SetJustifyH("RIGHT")
        if name.hint and name.hint.SetMaxLines then name.hint:SetMaxLines(3) end
        y = y - rowH
        return { name = name, right = fs }
    end
    heading("YOUR POINTS")
    local points = row("Legacy Points", " ", 52)
    local function list(text, n)
        heading(text)
        y = y - 4
        -- in columns: its name and one line under it, the level it's for, how far you are; a thin line between two
        local t = {}
        for i = 1, n do
            local right, name = ns.CtrlRow(page, L - 4, y + 2, " ", " ", 130)
            if name.hint.SetMaxLines then name.hint:SetMaxLines(1) end
            local function column(x, font)
                local fs = page:CreateFontString(nil, "OVERLAY")
                fs:SetFontObject(ns.FontObj(font))
                fs.wxFont = true
                fs:SetPoint("RIGHT", page, "TOPLEFT", x, y - 15)
                fs:SetJustifyH("RIGHT")
                return fs
            end
            local line = page:CreateTexture(nil, "ARTWORK")
            line:SetColorTexture(1, 1, 1, 0.08)
            line:SetHeight(1)
            line:SetPoint("TOPLEFT", page, "TOPLEFT", L, y + 7)
            line:SetPoint("TOPRIGHT", page, "TOPLEFT", right, y + 7)
            line:Hide()
            t[i] = { name = name, right = column(right, "GameFontHighlight"), level = column(right - 78, "GameFontDisableSmall"), line = line }
            y = y - 46
        end
        return t
    end
    local own = list("EASIEST ON THIS CHARACTER", OWN)
    local any = list("EASIEST ON ANY OF YOUR CHARACTERS", ANY)
    -- the dungeons and raids: each one's own list of what's left, every dungeon or boss by name (LG.Paint)
    local tiers, singles = {}, {}
    local function challenges(cat, text)
        heading(text)
        for _, c in ipairs(ALL) do
            if c.cat == cat then
                local many = cat == "dungeon" and c.name ~= "Conqueror of the Lair"   -- (a list of names: room for three lines)
                local r = row(c.name, c.how, (many or #c.how > 110) and 62 or #c.how > 60 and 50 or 40)
                r.c = c
                singles[#singles + 1] = r
            end
        end
    end
    challenges("dungeon", "DUNGEONS AND RAIDS, WHAT'S LEFT")
    y = y - 6
    heading("SHARED BY YOUR CHARACTERS, OR EACH ONE'S OWN")
    local _, sharedH = ns.HelpLines(nil, page, L, y - 2, 576, {
        "• Shared: your points and the rewards. Each challenge gives its point once, whichever character does it. A second "
            .. "druid at 25 gives nothing new.",
        "• Shared: the dungeons on a Spelunker list. One character can do some and another the rest.",
        "• One character's own: a class's level, a profession's skill and a PvP rank. One character has to get all the way there.",
        "• One character's own: the points spent. Each character spends the same points on its own Legacy trees, up to 16 for now.",
    })
    y = y - sharedH - 14
    heading("CLASSES, 1 POINT EACH AT LEVEL 25, 45 AND 60")
    for _, k in ipairs(CLASSES) do
        local r = row(k[2], nil, 24)
        r.field, r.value = "class", k[1]
        tiers[#tiers + 1] = r
    end
    y = y - 6
    heading("CRAFTING PROFESSIONS, 1 POINT EACH AT SKILL 150, 225 AND 300")
    for _, k in ipairs(CRAFTS) do
        local r = row(k[1], nil, 24)
        r.field, r.value = "craft", k[1]
        tiers[#tiers + 1] = r
    end
    y = y - 6
    challenges("pvp", "PVP, 1 POINT EACH")
    challenges("adventure", "ADVENTURE, 1 POINT EACH")
    heading("GOOD TO KNOW")
    local _, helpH = ns.HelpLines(nil, page, L, y - 2, 576, {
        "• Points past the 16 a character can spend still count towards the rewards at 15, 25, 40 and 55 points.",
        "• Another class at 25 with two new crafting professions at 225 is worth 5 points: 1 for the class, 2 for each profession.",
        "• The levels in the lists are about where a challenge can be done, not a rule of the game's.",
        "• Only crafting professions count, not Herbalism, Mining, Skinning, Cooking, Fishing or First Aid.",
        "• What's done comes from the game. The order is WatchX's guess at what takes the least time.",
        "|cff808080/wx legacy opens this page. /wx legacy why shows what the game reported.|r",
    })
    y = y - helpH - 14
    page.contentH = -y + 24

    LG.tiers, LG.own, LG.any = tiers, own, any   -- (tests)
    function LG.Paint()
        local me, n = LG.Read()
        points.right:SetText(GREEN .. n .. "|r / " .. #ALL)
        local at, what = LG.Reward(n)
        points.name.hint:SetText((at and ((at - n) .. " more for " .. what .. " (" .. at .. " points)") or "You have every reward")
            .. (LG.known and "" or ". The game hasn't listed your challenges, so only what this character has reached is counted"))
        local mine, all = LG.Steps(me)
        for _, p in ipairs({ { own, mine }, { any, all } }) do
            for i, r in ipairs(p[1]) do
                local s = p[2][i]
                r.name:SetText(s and s.name or "")
                r.level:SetText(s and s.level and "Level " .. s.level .. "+" or "")
                r.line:SetShown(s ~= nil and i > 1)
                r.name.hint:SetText(s and s.how or "")
                r.right:SetText(s and s.right or "")
            end
        end
        for _, r in ipairs(tiers) do
            local t, got = {}, 0
            for _, c in ipairs(ALL) do
                if c[r.field] == r.value and c.done then got = got + 1 end
                if c[r.field] == r.value then t[#t + 1] = (c.done and GREEN or GREY) .. c.need .. "|r" end
            end
            r.right:SetText(table.concat(t, "   ") .. "      " .. (got > 0 and GREEN or GREY) .. got .. " of " .. #t .. " points|r")
            r.got = got
        end
        for _, r in ipairs(singles) do
            local c = r.c
            if c.cat == "dungeon" then
                r.name.hint:SetText(not c.done and c.left and #c.left > 0 and "Left: " .. Few(c.left, 200) or c.how)
            end
            r.right:SetText(c.done and GREEN .. "Done|r" or c.of and (c.part .. " / " .. c.of) or GREY .. "Not yet|r")
        end
    end
    page:SetScript("OnShow", function() ns.Safe("legacy guide", LG.Paint) end)
    -- while it's open: a challenge done, a level, a skill up (several at once: one look)
    local soon = false
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "ACHIEVEMENT_EARNED", "CRITERIA_UPDATE", "PLAYER_LEVEL_UP", "SKILL_LINES_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, e)
        if e == "ACHIEVEMENT_EARNED" then LG.again = true end   -- (the list may have another of a row now)
        if soon or not page:IsVisible() then return end
        soon = true
        C_Timer.After(1, function()
            soon = false
            if page:IsVisible() then ns.Safe("legacy guide", LG.Paint) end
        end)
    end)
    ns.AddTab("legacy", page, true)
end

-- /wx legacy: its page; /wx legacy why: what the game said
function ns.LegacyCommand(rest)
    if rest ~= "why" then ns.OpenWindow("legacy") return end
    local P = ns.Print
    LG.again = true   -- (asked for: the game's list read afresh)
    local me, n = LG.Read()
    P(("The game lists %d of the %d Legacy Challenges by name. %d are done, and the game's own count of your points is %s."):format(found, #ALL, n,
        tostring(Plain((Call(C_LegacySystem and C_LegacySystem.GetCurrentLegacyPoints))) or "not given")))
    local missing = {}
    for _, c in ipairs(ALL) do if not c.ids then missing[#missing + 1] = c.name end end
    if #missing > 0 then P("Not found: " .. table.concat(missing, ", ", 1, math.min(#missing, 20)) .. (#missing > 20 and " …" or "") .. ".") end
    local sk = {}
    for _, k in ipairs(CRAFTS) do if me.skills[k[1]] then sk[#sk + 1] = k[1] .. " " .. me.skills[k[1]] end end
    P(("This character is level %d, PvP rank %s, with %s."):format(me.level, tostring(me.rank or "unknown"),
        #sk > 0 and table.concat(sk, " and ") or "no crafting profession"))
end
