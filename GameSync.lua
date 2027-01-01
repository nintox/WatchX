-- WatchX – the game's own settings follow you: the game keeps its interface settings (combat text, nameplates, names,
-- camera, auto loot …) per computer, in its own file – the cloud sync never sees them. So WatchX keeps them in its
-- settings too: read at each logout, and at login set the same on this PC (only those that differ, out of a fight).
-- Graphics, sound and the window are left to each computer. One WatchX itself sets while a part of it is on (the
-- combat text's, the nameplates' distance, the swing timer) is that part's: left alone here.
local _, ns = ...
local G = {}
ns.GameSync = G

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)

-- the game's interface settings (Forever names some "…_v2": each tried by both names – the ones the client has)
G.LIST = {
    -- combat text
    "enableFloatingCombatText", "floatingCombatTextCombatDamage", "floatingCombatTextCombatLogPeriodicSpells",
    "floatingCombatTextPetMeleeDamage", "floatingCombatTextPetSpellDamage", "floatingCombatTextCombatHealing",
    "floatingCombatTextCombatHealingAbsorbTarget", "floatingCombatTextCombatHealingAbsorbSelf",
    "floatingCombatTextCombatDamageDirectionalScale", "floatingCombatTextCombatDamageDirectionalOffset",
    "floatingCombatTextFloatMode", "floatingCombatTextLowManaHealth", "floatingCombatTextAuras",
    "floatingCombatTextCombatState", "floatingCombatTextDodgeParryMiss", "floatingCombatTextDamageReduction",
    "floatingCombatTextRepChanges", "floatingCombatTextFriendlyHealers", "floatingCombatTextReactives",
    "floatingCombatTextHonorGains", "floatingCombatTextEnergyGains", "floatingCombatTextPeriodicEnergyGains",
    "floatingCombatTextComboPoints", "floatingCombatTextSpellMechanics", "floatingCombatTextSpellMechanicsOther",
    "floatingCombatTextAllSpellMechanics", "WorldTextScale",
    -- nameplates
    "nameplateShowEnemies", "nameplateShowFriends", "nameplateShowAll", "nameplateShowSelf",
    "nameplateShowEnemyMinions", "nameplateShowEnemyMinus", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians",
    "nameplateShowEnemyTotems", "nameplateShowFriendlyMinions", "nameplateShowFriendlyPets",
    "nameplateShowFriendlyGuardians", "nameplateShowFriendlyTotems", "nameplateShowFriendlyNPCs",
    "nameplateMotion", "nameplateMotionSpeed", "nameplateOverlapV", "nameplateOverlapH", "nameplateMaxDistance",
    "nameplateTargetBehindMaxDistance", "nameplateShowOnlyNames", "ShowClassColorInNameplate",
    "ShowClassColorInFriendlyNameplate", "nameplateGlobalScale", "nameplateSelectedScale", "NamePlateHorizontalScale",
    "NamePlateVerticalScale", "nameplateOtherTopInset", "nameplateOtherBottomInset",
    -- names over heads
    "UnitNameOwn", "UnitNameNPC", "UnitNameNonCombatCreatureName", "UnitNameFriendlyPlayerName",
    "UnitNameFriendlyPetName", "UnitNameFriendlyGuardianName", "UnitNameFriendlyTotemName",
    "UnitNameEnemyPlayerName", "UnitNameEnemyPetName", "UnitNameEnemyGuardianName", "UnitNameEnemyTotemName",
    "UnitNamePlayerGuild", "UnitNamePlayerPVPTitle", "UnitNameGuildTitle",
    -- playing
    "autoLootDefault", "autoSelfCast", "interactOnLeftClick", "deselectOnClick", "autoDismountFlying",
    "autoClearAFK", "lootUnderMouse", "autoQuestWatch", "autoQuestProgress", "showTargetOfTarget",
    "ActionButtonUseKeyDown", "lockActionBars", "alwaysShowActionBars", "countdownForCooldowns", "showSwingTimer",
    "displaySpellActivationOverlays", "spellActivationOverlayOpacity", "SpellQueueWindow", "autoRangedCombat",
    "assistAttack", "stopAutoAttackOnTargetChange", "doNotFlashLowHealthWarning", "showTutorials",
    "showNPETutorials", "enableMouseSpeed", "mouseSpeed", "mouseInvertPitch", "cameraDistanceMaxZoomFactor",
    "cameraSmoothStyle", "cameraYawMoveSpeed", "cameraPitchMoveSpeed", "cameraWaterCollision", "cameraTerrainTilt",
    "rotateMinimap", "minimapTrackingShowAll", "mapFade", "statusText", "statusTextDisplay", "xpBarText",
    "threatShowNumeric", "threatWarning", "showPartyBackground", "useCompactPartyFrames", "chatBubbles",
    "chatBubblesParty", "chatStyle", "whisperMode", "profanityFilter", "spamFilter", "guildMemberNotify",
    "blockTrades", "blockChannelInvites", "showLootSpam", "colorChatNamesByClass", "SoftTargetEnemy",
    "SoftTargetFriend", "SoftTargetInteract", "softTargettingInteractKeySound", "enableMovePad", "scriptErrors",
    "ShowQuestUnitCircles", "Outline", "findYourselfMode", "showToastOnlineFriends", "showToastOfflineFriends",
    "showToastBroadcast", "showToastFriendRequest", "missingTransmogSourceInItemTooltips",
}

local function Get(k)
    local ok, v = pcall(GetCVar, k)
    v = ok and Plain(v) or nil
    if v ~= nil then return tostring(v) end
end
-- the names this client has (each tried by its own and its "_v2" name)
function G.Names()
    if G.names then return G.names end
    local t = {}
    for _, base in ipairs(G.LIST) do
        for _, k in ipairs({ base, base .. "_v2" }) do
            if Get(k) ~= nil then t[#t + 1] = k end
        end
    end
    G.names = t
    return t
end
function G.On() local d = db() return d ~= nil and d.gameSync ~= false end
-- one WatchX sets itself while that part of it is on: that part's
function G.Kept(k)
    local d = db()
    if not d then return false end
    if type(d.flowWas) == "table" and d.flowWas[k] ~= nil then return true end
    if k == "nameplateMaxDistance" and d.plateFarWas ~= nil then return true end
    if k == "showSwingTimer" and d.blizzSwingWas ~= nil then return true end
    if type(d.clearWas) == "table" and d.clearWas[k] ~= nil then return true end
    if type(d.combatStateWas) == "table" and d.combatStateWas[k] ~= nil then return true end   -- (the game's +Combat: ours is on)
    if type(d.nearWas) == "table" and d.nearWas[k] ~= nil then return true end   -- (Herbs and ores near you)
    return false
end

-- logout (and a reload): how they are now, kept with WatchX's settings – the cloud sync takes them along
function G.Save()
    local d = db()
    if not (d and G.On() and GetCVar) then return end
    d.gameCvars = type(d.gameCvars) == "table" and d.gameCvars or {}
    for _, k in ipairs(G.Names()) do
        if not G.Kept(k) then d.gameCvars[k] = Get(k) end
    end
end

-- login: the ones that differ set as they were (out of a fight – some can't be changed in one). Says how many.
function G.Apply(quiet)
    local d = db()
    if not (d and G.On() and SetCVar and type(d.gameCvars) == "table") then return 0 end
    if InCombatLockdown() then G.later = true return 0 end
    G.later = nil
    local n = 0
    for _, k in ipairs(G.Names()) do
        local want = d.gameCvars[k]
        if type(want) == "string" and not G.Kept(k) then
            local cur = Get(k)
            if cur ~= nil and cur ~= want and pcall(SetCVar, k, want) then n = n + 1 end
        end
    end
    if n > 0 and not quiet and ns.Print then
        ns.Print(("WatchX set %d of the game's settings to match your other PC. Turn this off in Settings > WatchX."):format(n))
    end
    G.applied = n
    return n
end
function G.Set(v)
    db().gameSync = v and true or false
    if v then G.Save() end
end

-- ---------------------------------------------------------------- Clear view
-- The game's extras off: the weather, the fog, the full-screen glow, sun shafts, the screen's grey when you die and
-- its nether look, the camera shaking – in the open world and in raids and battlegrounds (the game's own settings for
-- those). A clearer look in a fight. What each was is kept: off again, each put back. Set at each login while it's on
-- (the game's graphics choice may set them anew); one this client hasn't got: passed over.
G.CLEAR = { "weatherDensity", "RAIDweatherDensity", "volumeFog", "RAIDvolumeFog", "volumeFogLevel", "RAIDvolumeFogLevel",
    "ffxGlow", "sunShafts", "RAIDsunShafts", "ffxDeath", "ffxNether", "ShakeStrengthCamera", "ShakeStrengthUI" }
function G.ClearOn() local d = db() return d ~= nil and d.clearView == true end
function G.Clear()
    local d = db()
    if not (d and GetCVar and SetCVar) then return 0 end
    local n = 0
    if G.ClearOn() then
        d.clearWas = type(d.clearWas) == "table" and d.clearWas or {}
        for _, k in ipairs(G.CLEAR) do
            local cur = Get(k)
            if cur ~= nil and tonumber(cur) ~= 0 then
                if d.clearWas[k] == nil then d.clearWas[k] = cur end
                if pcall(SetCVar, k, "0") then n = n + 1 end
            end
        end
    elseif type(d.clearWas) == "table" then
        for k, v in pairs(d.clearWas) do pcall(SetCVar, k, v) end
        d.clearWas = nil
    end
    return n
end
function G.SetClear(v)
    db().clearView = v and true or nil
    G.Clear()
end

-- ---------------------------------------------------------------- Herbs and ores near you
-- Herbs, ores, quest things and chests near you get a mark over them, only the ones you can use (asked in game: none on
-- a herb without Herbalism, your skill too low, or a locked chest); a herb or an ore the game names in your skill's
-- colour, as it colours a recipe (orange, yellow, green, grey); else gold. Brighter and quicker once you're near enough to use it. Asked in game first as colours on the
-- minimap's dots: the game draws those itself and hides what each is (its minimap tooltip's text reads "(hidden)"),
-- so no addon can colour one. Asked in game: a gold sign when you're near herbs,
-- ores and quest things, as the addon Lueur has. How: the game's interact target (its soft target, there for a
-- gamepad; on here for mouse and keys, all round you, up to 15 yards, as far as Forever goes) gives the thing a
-- nameplate, and the glow sits on it. What the thing is comes from the mouse cursor the game would give it
-- (Interface\Cursor: GatherHerbs, Mine, Quest…, PickLock, LootAll, Pickup; "Unable…" when you can't yet) and from
-- the game's own word on quest things. Its name isn't read (the game hides names from addons). With Lueur on, WatchX
-- leaves it to Lueur, which sets the same settings. The game's settings are each kept as they were and put back when
-- this is off. A look every 0.1 s, and only while it's on.
G.NEAR = {   -- { the game's setting, WatchX's value, true: at least (a higher one the player has is kept) }
    { "SoftTargetInteract", "3" }, { "SoftTargetIconGameObject", "1" },   -- (the thing's nameplate needs its icon)
    { "SoftTargetInteractRange", "15", true }, { "SoftTargetInteractArc", "2" }, { "SoftTargetInteractOnlyInRange", "0" },
    { "nameplateGameObjectMaxDistance", "20", true },
    { "SoftTargetIconInteract", "0" }, { "SoftTargetNameplateInteract", "0" },   -- (no icon or name on friendly NPCs)
}
function G.LueurOn()
    local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    if not f then return false end
    local ok, on = pcall(f, "Lueur")
    return ok and on == true
end
function G.NearOn() local d = db() return d ~= nil and d.nearGlow ~= false and not G.LueurOn() end
local function Off(cur, want, atLeast)   -- this setting isn't as WatchX wants it?
    local c, w = tonumber(cur), tonumber(want)
    if atLeast then return (c or 0) < (w or 0) end
    if c and w then return c ~= w end
    return cur ~= want
end
function G.NearDrifted()
    for _, e in ipairs(G.NEAR) do
        local cur = Get(e[1])
        if cur ~= nil and Off(cur, e[2], e[3]) then return true end
    end
    return false
end
function G.Near()
    local d = db()
    if not (d and GetCVar and SetCVar) then return 0 end
    if G.LueurOn() then return 0 end   -- (Lueur holds these: not fought over)
    if InCombatLockdown() then G.nearLater = true return 0 end
    if C_CVar and C_CVar.AreCVarsLoaded then   -- (the account's settings come a moment after the addons)
        local ok, loaded = pcall(C_CVar.AreCVarsLoaded)
        if ok and loaded == false then G.nearLater = true return 0 end
    end
    G.nearLater = nil
    local n = 0
    if G.NearOn() then
        d.nearWas = type(d.nearWas) == "table" and d.nearWas or {}
        for _, e in ipairs(G.NEAR) do
            local k, want = e[1], e[2]
            local cur = Get(k)
            if cur ~= nil and Off(cur, want, e[3]) then
                if d.nearWas[k] == nil then d.nearWas[k] = cur end
                if pcall(SetCVar, k, want) then n = n + 1 end
            end
        end
        if next(d.nearWas) == nil then d.nearWas = nil end   -- (all as wanted already: nothing to put back)
    elseif type(d.nearWas) == "table" then
        for k, v in pairs(d.nearWas) do pcall(SetCVar, k, v) end
        d.nearWas = nil
    end
    return n
end

do
    local SOFT = "softinteract"
    local CURSORS = { GatherHerbs = "herb", Mine = "ore", Quest = "quest", QuestRepeatable = "quest", QuestTurnIn = "quest",
        QuestInteract = "quest", PickLock = "chest", LootAll = "chest", Pickup = "chest" }
    local WORDS = { { "gather", "herb" }, { "mine", "ore" }, { "quest", "quest" }, { "lootall", "chest" },
        { "pickup", "chest" }, { "picklock", "chest" } }
    local byFile, probe, F
    local GOLD = { 1, 0.78, 0.2 }
    -- by your skill, as the game colours a recipe: a skill-up each time, most times, now and then, never
    local ORANGE, YELLOW, GREEN, GREY = { 1, 0.5, 0.25 }, { 1, 0.95, 0.2 }, { 0.3, 0.9, 0.3 }, { 0.75, 0.75, 0.75 }
    -- the skill each herb and ore needs (classic and TBC), for the colour when the game tells its name
    local H, MI = "Herbalism", "Mining"
    local NODES = {}
    for n, v in pairs({ ["Peacebloom"] = 1, ["Silverleaf"] = 1, ["Bloodthistle"] = 1, ["Earthroot"] = 15,
        ["Mageroyal"] = 50, ["Briarthorn"] = 70, ["Stranglekelp"] = 85, ["Bruiseweed"] = 100, ["Wild Steelbloom"] = 115,
        ["Grave Moss"] = 120, ["Kingsblood"] = 125, ["Liferoot"] = 150, ["Fadeleaf"] = 160, ["Goldthorn"] = 170,
        ["Khadgar's Whisker"] = 185, ["Wintersbite"] = 195, ["Firebloom"] = 205, ["Purple Lotus"] = 210,
        ["Arthas' Tears"] = 220, ["Sungrass"] = 230, ["Blindweed"] = 235, ["Ghost Mushroom"] = 245, ["Gromsblood"] = 250,
        ["Golden Sansam"] = 260, ["Dreamfoil"] = 270, ["Mountain Silversage"] = 280, ["Plaguebloom"] = 285,
        ["Icecap"] = 290, ["Black Lotus"] = 300, ["Felweed"] = 300, ["Dreaming Glory"] = 315, ["Ragveil"] = 325,
        ["Terocone"] = 325, ["Flame Cap"] = 335, ["Ancient Lichen"] = 340, ["Netherbloom"] = 350,
        ["Nightmare Vine"] = 365, ["Mana Thistle"] = 375 }) do NODES[n] = { H, v } end
    for n, v in pairs({ ["Copper Vein"] = 1, ["Tin Vein"] = 65, ["Incendicite Mineral Vein"] = 65, ["Silver Vein"] = 75,
        ["Ooze Covered Silver Vein"] = 75, ["Lesser Bloodstone Deposit"] = 75, ["Iron Deposit"] = 125,
        ["Indurium Mineral Vein"] = 150, ["Gold Vein"] = 155, ["Ooze Covered Gold Vein"] = 155, ["Mithril Deposit"] = 175,
        ["Ooze Covered Mithril Deposit"] = 175, ["Truesilver Deposit"] = 230, ["Ooze Covered Truesilver Deposit"] = 230,
        ["Dark Iron Deposit"] = 230, ["Small Thorium Vein"] = 245, ["Ooze Covered Thorium Vein"] = 245,
        ["Rich Thorium Vein"] = 275, ["Ooze Covered Rich Thorium Vein"] = 275, ["Hakkari Thorium Vein"] = 275,
        ["Small Obsidian Chunk"] = 305, ["Large Obsidian Chunk"] = 305, ["Nethercite Deposit"] = 275,
        ["Fel Iron Deposit"] = 300, ["Adamantite Deposit"] = 325, ["Rich Adamantite Deposit"] = 350,
        ["Khorium Vein"] = 375 }) do NODES[n] = { MI, v } end
    G.NODES = NODES
    -- your Herbalism and Mining (read again at most every 5 s; a folded heading in the skill list opened for the
    -- read and folded again)
    local skill, skillAt = {}, nil
    local function Skills()
        if skillAt and GetTime() - skillAt < 5 then return skill end
        wipe(skill)
        skillAt = GetTime()
        if GetProfessions and GetProfessionInfo then
            local idx = { GetProfessions() }
            for i = 1, 6 do
                if idx[i] then
                    local ok, name, _, rank = pcall(GetProfessionInfo, idx[i])
                    name, rank = ok and Plain(name), ok and tonumber(Plain(rank))
                    if type(name) == "string" and rank then skill[name] = rank end
                end
            end
        end
        if next(skill) == nil and GetNumSkillLines and GetSkillLineInfo then
            local opened, i = {}, 1
            while i <= (tonumber(Plain(GetNumSkillLines())) or 0) and i < 200 do
                local ok, name, header, open, rank = pcall(GetSkillLineInfo, i)
                name, rank = ok and Plain(name), ok and tonumber(Plain(rank))
                if Plain(header) == true then
                    if Plain(open) ~= true and ExpandSkillHeader and type(name) == "string" and pcall(ExpandSkillHeader, i) then
                        opened[name] = true
                    end
                elseif type(name) == "string" and rank then
                    skill[name] = rank
                end
                i = i + 1
            end
            if next(opened) and CollapseSkillHeader then
                for j = (tonumber(Plain(GetNumSkillLines())) or 0), 1, -1 do
                    local ok, name, header = pcall(GetSkillLineInfo, j)
                    if ok and Plain(header) == true and opened[Plain(name)] then pcall(CollapseSkillHeader, j) end
                end
            end
        end
        return skill
    end
    G.Skills = Skills   -- (Legacy.lua)
    function G.NearForget() byFile = nil end   -- (tests: the cursors' file numbers read again)
    -- the colour for a herb or an ore: nil (no mark) without the profession (your skills read, it not among them) or
    -- with your skill too low; by your skill if the game tells its name; else gold. The skills' names are English: in
    -- another language only the game's own word (the "unable" cursor) counts
    local ENGLISH = not GetLocale or GetLocale() == "enUS" or GetLocale() == "enGB"
    function G.NodeColour(name, kind)
        if kind ~= "herb" and kind ~= "ore" then return GOLD end
        local sk = Skills()
        if ENGLISH and next(sk) ~= nil and not sk[kind == "herb" and H or MI] then return nil end
        local node = type(name) == "string" and (NODES[name] or NODES[(name:gsub("\226\128[\152\153]", "'"))])
        if not node then return GOLD end
        local have = sk[node[1]]
        if not have then return GOLD end
        local need = node[2]
        if have < need then return nil end
        if have < need + 25 then return ORANGE end
        if have < need + 50 then return YELLOW end
        if have < need + 100 then return GREEN end
        return GREY
    end
    -- a call's first answer; nil when it fails or the game hides it
    local function One(f, ...)
        if not f then return nil end
        local ok, v = pcall(f, ...)
        if not ok or (issecretvalue and issecretvalue(v)) then return nil end
        return v
    end
    local function FromName(s)   -- (a path or an atlas: Interface\Cursor\UnableMine, …)
        if type(s) ~= "string" then return nil end
        s = s:lower()
        for _, w in ipairs(WORDS) do
            if s:find(w[1], 1, true) then return w[2], s:find("unable", 1, true) ~= nil end
        end
    end
    -- what it is: "herb", "ore", "quest", "chest" or nil (a chair, a door, a mailbox); and if you can't use it yet
    function G.NearKind(unit)
        if not byFile then
            byFile = {}
            for name, kind in pairs(CURSORS) do
                for _, pre in ipairs({ "", "Unable" }) do
                    local id = One(GetFileIDFromPath, "Interface\\Cursor\\" .. pre .. name)
                    if type(id) == "number" then byFile[id] = { kind, pre ~= "" } end
                end
            end
        end
        local kind, unable
        if SetUnitCursorTexture then
            if not probe then
                probe = UIParent:CreateTexture(nil, "BACKGROUND")
                probe:Hide()
            end
            if One(SetUnitCursorTexture, probe, unit, nil, true, false) then
                local tex = One(probe.GetTexture, probe)
                local known = type(tex) == "number" and byFile[tex]
                if known then
                    kind, unable = known[1], known[2]
                else
                    kind, unable = FromName(tex)
                    if not kind and probe.GetAtlas then kind, unable = FromName(One(probe.GetAtlas, probe)) end
                end
            end
        end
        if kind ~= "herb" and kind ~= "ore" and C_QuestLog and One(C_QuestLog.UnitIsRelatedToActiveQuest, unit) == true then
            kind = "quest"
        end
        return kind, unable == true
    end

    -- the look: WatchX's own arrow (the quest arrow's: lit on one side, a dark edge and a soft dark halo, so it reads
    -- on snow as in a cave) turned to point down, flowing down onto the thing again and again: each drop starts quick
    -- above it, slows as it comes down onto it and fades, a faint trail behind it, a soft light round it. On the thing
    -- a soft light lies, squashed flat as if on the ground, breathing, and it flares each time a drop lands on it.
    -- Slower and a little faded while it's out of reach; quicker and full, with a small pop, once you're near enough.
    -- Asked in game: the first look (a ring and a round glow on it) was ugly, and Lueur's own is round – not that; then
    -- a triangle bobbing over it; then "just an arrow, with more flow, and down"; then "with a glow, a bit like the
    -- other addon had".
    local ARROW = "Interface\\AddOns\\WatchX\\Media\\Icons\\arrow"
    local LIGHT = "Interface\\AddOns\\WatchX\\Media\\near_light"   -- (Media/make_near.py)
    local SIZE, FROM, TO = 34, 30, 0                     -- (its size; each drop from FROM over the thing down to TO)
    local LOOK = { { 0, 1, 1 }, { 0.08, 0.4, 0.92 }, { 0.16, 0.16, 0.84 } }  -- (the arrow, then its trail: behind, how bright, how big)
    local LAND = 0.6                                     -- (how far down its way a drop has as good as landed)
    local POOL_W, POOL_H, POOL_Y = 84, 40, -40           -- (the light on the thing: its size, and how far under the arrow)
    local function Drop(p)
        -- a drop at p (0 to 1 of its way): how high, how bright (in at the top, out as it reaches the thing)
        p = p % 1
        local e = 1 - (1 - p) * (1 - p) * (1 - p)
        local a = p < 0.15 and p / 0.15 or (p > 0.7 and (1 - p) / 0.3 or 1)
        return FROM + (TO - FROM) * e, a
    end
    local function Flare(p)
        -- the light's flare as a drop lands: all at once, then dying away till the next
        if p < LAND then return 0 end
        local k = 1 - (p - LAND) / (1 - LAND)
        return k * k
    end
    local function Animate(self, elapsed)
        local t = GetTime()
        self.phase = ((self.phase or 0) + (tonumber(elapsed) or 0) / (self.near and 0.85 or 1.3)) % 1
        local base = math.min(1, (t - (self.born or t)) / 0.25) * (self.near and 1 or 0.75)
        local s = 1
        if self.popAt then   -- (near enough: it grows a little and settles)
            local q = (t - self.popAt) / 0.35
            if q >= 1 then self.popAt = nil else s = 1 + 0.3 * math.sin(q * math.pi) end
        end
        for i, tex in ipairs(self.parts) do
            local look = LOOK[i]
            local y, a = Drop(self.phase - look[1])
            tex:SetSize(SIZE * s * look[3], SIZE * s * look[3])
            tex:ClearAllPoints()
            tex:SetPoint("BOTTOM", self, "CENTER", 0, y)
            tex:SetAlpha(base * a * look[2])
            if i == 1 then
                self.y = y
                self.aura:ClearAllPoints()   -- (its own soft light, going down with it)
                self.aura:SetPoint("CENTER", self, "CENTER", 0, y + SIZE * 0.45)
                self.aura:SetSize(SIZE * 1.9 * s, SIZE * 1.9 * s)
                self.aura:SetAlpha(base * a * 0.45)
            end
        end
        local flare = Flare(self.phase)
        local breath = 0.5 + 0.5 * math.sin(t * 2.2)
        local grow = (1 + 0.04 * breath + 0.14 * flare) * s
        self.flare = flare
        self.pool:SetSize(POOL_W * grow, POOL_H * grow)
        self.pool:SetAlpha(base * ((self.near and 0.5 or 0.38) + 0.08 * breath + 0.4 * flare))
        self.core:SetSize(POOL_W * 0.45 * grow, POOL_H * 0.45 * grow)
        self.core:SetAlpha(base * (0.35 + 0.5 * flare))
        self.shade:SetAlpha(base * 0.28)
    end
    local function Light(f, layer, sub, blend)
        -- the soft light (a new file: until the game is started again it can't see it, so WatchX's glow meanwhile)
        local t = f:CreateTexture(nil, layer, nil, sub)
        if t:SetTexture(LIGHT) == false then t:SetTexture("Interface\\AddOns\\WatchX\\Media\\glow") end
        if t.SetBlendMode then t:SetBlendMode(blend) end
        return t
    end
    local function MakeArrow()
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetSize(SIZE, SIZE)
        if f.EnableMouse then f:EnableMouse(false) end
        -- the light on the thing: a dark shade under it (light alone fades out on snow or sand), the light, its core
        f.shade = Light(f, "BACKGROUND", -1, "BLEND")
        f.shade:SetVertexColor(0, 0, 0)
        f.shade:SetPoint("CENTER", f, "CENTER", 0, POOL_Y)
        f.shade:SetSize(POOL_W * 1.1, POOL_H * 1.1)
        f.pool = Light(f, "BACKGROUND", 0, "ADD")
        f.pool:SetPoint("CENTER", f, "CENTER", 0, POOL_Y)
        f.core = Light(f, "BACKGROUND", 1, "ADD")
        f.core:SetPoint("CENTER", f, "CENTER", 0, POOL_Y)
        f.aura = Light(f, "ARTWORK", 0, "ADD")
        f.parts = {}
        for i = 1, #LOOK do
            local tex = f:CreateTexture(nil, "OVERLAY", nil, 3 - i)   -- (the arrow over its trail)
            tex:SetTexture(ARROW)
            tex:SetTexCoord(0, 1, 1, 0)   -- (its tip down)
            tex:SetPoint("BOTTOM", f, "CENTER", 0, FROM)
            tex:SetSize(SIZE, SIZE)
            f.parts[i] = tex
        end
        f.mark = f.parts[1]
        f.phase = 0
        f:SetScript("OnUpdate", Animate)
        f:Hide()
        return f
    end
    local function Make()
        F = MakeArrow()
        G.nearFrame = F
    end
    -- /wx log, once a session for each: what the game picked near you and what came of it (to see why, if no glow)
    local told = {}
    local function Tell(key, what)
        if told[key] or not ns.Log then return end
        told[key] = true
        ns.Log("glow near you", what)
    end
    G.plates = {}   -- (the nameplates up: their unit tokens, for a thing whose plate the game gives under another)
    -- the thing the game picks near you now: its glow on its nameplate, or none
    function G.NearTick()
        local d = db()
        local plate, kind, unable, near, unit
        if G.NearOn() and not InCombatLockdown() and One(UnitAffectingCombat, "player") ~= true
            and One(UnitIsGameObject, SOFT) == true then
            unit = SOFT
            plate = C_NamePlate and One(C_NamePlate.GetNamePlateForUnit, SOFT)
            if not plate and C_NamePlate then   -- (its plate under its nameplateN token)
                for u in pairs(G.plates) do
                    if One(UnitIsUnit, u, SOFT) == true then
                        plate, unit = One(C_NamePlate.GetNamePlateForUnit, u), u
                        if plate then break end
                    end
                end
            end
            if plate then
                kind, unable = G.NearKind(unit)
                near = One(UnitIsInInteractRange, unit)
            elseif not told["no plate"] then   -- (the words made only for the one time they're logged: this runs ten times a second)
                Tell("no plate", "a thing near you, but the game gave it no nameplate (SoftTargetIconGameObject "
                    .. tostring(Get("SoftTargetIconGameObject")) .. ", SoftTargetInteract " .. tostring(Get("SoftTargetInteract")) .. ")")
            end
            if plate and not kind and not told["not one"] then
                local tex = probe and One(probe.GetTexture, probe)
                Tell("not one", "a thing near you that isn't a herb, an ore, a chest or a quest thing (its cursor " .. tostring(tex) .. ")")
            end
        end
        if plate and kind and not told[kind] then
            Tell(kind, ("a %s near you: its name %s, %s, the cursor %s; your skills: %s"):format(kind,
                One(UnitName, unit) and ("read (" .. tostring(One(UnitName, unit)) .. ")") or "hidden",
                near == true and "in reach" or near == false and "out of reach" or "reach unknown",
                unable and "says you can't yet" or "says you can", (function()
                    local t = {}
                    for n, r in pairs(Skills()) do t[#t + 1] = n .. " " .. r end
                    table.sort(t)
                    return #t > 0 and table.concat(t, ", ") or "none read"
                end)()))
        end
        -- only on what you can use. Out of reach the game says "unable" too, so its word counts once you're there, and
        -- is kept if you step back from it
        local c
        if plate and kind then
            if near ~= false then G.nearNo = unable and plate or nil end
            c = G.nearNo ~= plate and G.NodeColour(One(UnitName, unit), kind) or nil
        end
        if not c then
            if F then F:Hide() end
            G.nearShown = nil
            return
        end
        if not F then Make() end
        if F.plate ~= plate then   -- (on its nameplate: it goes and hides with it)
            if not pcall(F.SetParent, F, plate) then F:SetParent(UIParent) end
            F:ClearAllPoints()
            F:SetPoint("CENTER", plate, "CENTER", 0, -16)   -- (the thing itself is about 40 below its plate's middle)
            F.plate, F.born, F.near = plate, GetTime(), nil
        end
        for _, tex in ipairs(F.parts) do tex:SetVertexColor(c[1], c[2], c[3]) end
        F.pool:SetVertexColor(c[1], c[2], c[3])
        F.aura:SetVertexColor(c[1], c[2], c[3])
        F.core:SetVertexColor(0.5 + 0.5 * c[1], 0.5 + 0.5 * c[2], 0.5 + 0.5 * c[3])   -- (its middle whiter, as a light's is)
        local isNear = near == true
        if isNear and not F.near then F.popAt = GetTime() end
        F.near = isNear
        if not F:IsShown() then F.born, F.phase = GetTime(), 0 end
        F:Show()
        G.nearShown = kind
    end
    -- Quest mobs: the same arrow over each mob your quests want (the game's own word: UnitIsRelatedToActiveQuest), on
    -- its nameplate, gold – not on the one you're fighting, gone once it's dead or your quest has had enough. Its light
    -- on the ground stays off (it'd lie on the nameplate). 8 at most. Asked in game: "that over quests too, with a
    -- marker, to see them more easily". In a fight the game may hide its word: what it said last counts.
    G.questArrows, G.questRel = {}, {}   -- unit token -> its arrow; -> the game's last plain word on it
    local spare, QMAX = {}, 8
    function G.QuestMobsOn() local d = db() return d ~= nil and d.questMobMarks ~= false end
    local function QuestArrow()
        local a = table.remove(spare) or MakeArrow()
        a.pool:Hide(); a.core:Hide(); a.shade:Hide()
        for _, tex in ipairs(a.parts) do tex:SetVertexColor(GOLD[1], GOLD[2], GOLD[3]) end
        a.aura:SetVertexColor(GOLD[1], GOLD[2], GOLD[3])
        a:SetScale(0.75)
        a.near = true   -- (full and quick: it's there to be seen)
        return a
    end
    local function Let(u)
        local a = G.questArrows[u]
        if not a then return end
        G.questArrows[u] = nil
        a:Hide()
        a.plate = nil
        spare[#spare + 1] = a
    end
    function G.QuestTick()
        local on = G.QuestMobsOn()
        local fight = on and One(UnitAffectingCombat, "player") == true
        local n = 0
        for u in pairs(G.plates) do
            local want = false
            -- (not players; not things – a quest thing has the near arrow already)
            if on and One(UnitIsPlayer, u) ~= true and One(UnitIsDead, u) ~= true and One(UnitIsGameObject, u) ~= true then
                local rel = C_QuestLog and One(C_QuestLog.UnitIsRelatedToActiveQuest, u)
                if rel ~= nil then G.questRel[u] = rel == true end
                want = G.questRel[u] == true and not (fight and One(UnitIsUnit, u, "target") == true)
            end
            local plate = want and n < QMAX and C_NamePlate and One(C_NamePlate.GetNamePlateForUnit, u)
            if plate then
                n = n + 1
                local a = G.questArrows[u] or QuestArrow()
                G.questArrows[u] = a
                if a.plate ~= plate then   -- (over its nameplate: it goes and hides with it)
                    if not pcall(a.SetParent, a, plate) then a:SetParent(UIParent) end
                    a:ClearAllPoints()
                    a:SetPoint("CENTER", plate, "TOP", 0, 4)
                    a.plate, a.born, a.phase = plate, GetTime(), 0
                end
                a:Show()
            else
                Let(u)
            end
        end
        for u in pairs(G.questArrows) do if not G.plates[u] then Let(u) end end
        return n
    end
    -- the looks: every 0.1 s while it's on (the quest mobs every 0.3 s); the game's settings checked every 5 s
    -- (another addon, or the account's settings coming late, may have set them back)
    local tick = CreateFrame("Frame")
    tick:Hide()
    local since, guard, qsince = 0, 0, 0
    tick:SetScript("OnUpdate", function(_, el)
        since, guard, qsince = since + el, guard + el, qsince + el
        if since >= 0.1 then
            since = 0
            ns.Safe("glow on what's near you", G.NearTick)
        end
        if qsince >= 0.3 then
            qsince = 0
            ns.Safe("arrows over quest mobs", G.QuestTick)
        end
        if guard >= 5 then
            guard = 0
            if (G.nearLater or (G.NearOn() and G.NearDrifted())) and not InCombatLockdown() then ns.Safe("glow on what's near you", G.Near) end
        end
    end)
    G.nearTicker = tick
    function G.NearRun()
        local on = G.NearOn()
        tick:SetShown(on or G.QuestMobsOn())
        if not on and F then F:Hide() end
        ns.Safe("arrows over quest mobs", G.QuestTick)
    end
    local e = CreateFrame("Frame")
    for _, name in ipairs({ "PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_DISABLED" }) do
        pcall(e.RegisterEvent, e, name)
    end
    e:SetScript("OnEvent", function(_, ev, u)
        if ev == "PLAYER_SOFT_INTERACT_CHANGED" or ev == "NAME_PLATE_UNIT_REMOVED" then G.nearNo = nil end   -- (another thing)
        if ev == "NAME_PLATE_UNIT_ADDED" or ev == "NAME_PLATE_UNIT_REMOVED" then
            u = Plain(u)
            if type(u) == "string" then G.plates[u] = ev == "NAME_PLATE_UNIT_ADDED" or nil; G.questRel[u] = nil end
        end
        if tick:IsShown() then ns.Safe("glow on what's near you", G.NearTick) end
    end)
end
function G.SetQuestMobs(v)
    db().questMobMarks = v and true or false
    G.NearRun()
end
function G.SetNear(v)
    db().nearGlow = v and true or false
    if v and G.LueurOn() and ns.Print then
        ns.Print("Lueur is on and does this already: WatchX leaves it to Lueur. Turn Lueur off in the AddOns list to have WatchX's mark.")
    end
    G.Near()
    G.NearRun()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_LOGOUT")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, e)
    if not db() then return end
    if e == "PLAYER_LOGOUT" then
        ns.Safe("game settings", G.Save)
    elseif e == "PLAYER_ENTERING_WORLD" then
        if G.done then return end   -- (once a login: a portal's loading screen isn't one)
        G.done = true
        ns.Safe("game settings", G.Apply)
        ns.Safe("clear view", G.Clear)
        ns.Safe("glow on what's near you", G.Near)
        ns.Safe("glow on what's near you", G.NearRun)
    elseif e == "PLAYER_REGEN_ENABLED" and G.later then
        ns.Safe("game settings", G.Apply)
    end
end)
