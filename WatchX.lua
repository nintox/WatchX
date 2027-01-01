-- WatchX – Made by Rikerud
-- Passive alerts when selected rare mobs spawn (Prince Nazjak built in, custom mobs can be added).
--
-- Detection (fully passive, no macro/targeting):
--   * Nameplates: scans all visible nameplates every second + NAME_PLATE_UNIT_ADDED.
--     Requires enemy nameplates to be enabled and you to be within nameplate range.
--   * Mouseover / target.
--   * Deaths: UNIT_DIED / PARTY_KILL (GUIDs remembered from the nameplate), the "%s dies." /
--     "You have slain %s!" chat lines, and corpses seen on nameplates.
--   Not the combat log: WoW Forever closes COMBAT_LOG_EVENT_* to addons (registering it is
--   blocked – that was the "blocked from an action" popup). Secret values are skipped.
--
-- Phone alerts: WoW addons cannot make HTTP requests. The addon takes a screenshot with a small code
-- block in the corner (see "instant alerts"); the bridge (bridge/ in the source, WatchX-Bridge.zip on
-- GitHub; set up once with its "Install" file, which copies it out of the game folder) sees the new file, reads the code and sends the alert to ntfy and Discord at once.
-- Fallback when screenshots don't work: a tagged line in the chat log (/chatlog), which WoW writes in
-- big chunks (slow): <key> [WatchX]#<id> <TYPE> <subject>::<text>  (the key = db.bridgeKey, per install;
-- in front, so bridges from before it still find "[WatchX]#")
-- AFK: a warning 5 min before the AFK logout; the logout itself is seen by the bridge (exitWhy).
--
-- This file: data, detection, alerts, chat log state, session log, slash commands.
-- UI.lua: panel, mini bar, settings page, guide, minimap button – and the look's pieces (ns.Kit) every other file uses.
-- Every other file: one part of WatchX, named for it (Shield.lua, Procs.lua, Gear.lua, WhatsNew.lua …).

local ADDON, ns = ...

ns.AUTHOR = "Rikerud"
ns.COFFEE_URL = "https://buymeacoffee.com/rikerud"   -- "buy me a coffee" (the settings' About)

-- Where a new player first finds the bars (Rikerud's own, Dec 2026 – kept against the middle of the screen): set
-- on a new install, and by Settings > WatchX > Start over. Their sizes and look with them. (The shield bar sits
-- between the health & power bar and the cast bar, for one who has it on its own bar.)
ns.DEFAULT_LAYOUT = {
    castPoint = { "TOPLEFT", "CENTER", -170, -203 }, castWidth = 340, castHeight = 30, castFrame = "none", castIconShow = false, castFX = "matte",
    resPoint = { "TOP", "CENTER", 0, -150 }, resWidth = 240, resHeight = 18, resFrame = "none",
    shieldPoint = { "TOPLEFT", "CENTER", -130, -179 }, shieldWidth = 260, shieldHeight = 18, shieldFrame = "none", shieldIcon = false,
    swingPoint = { "TOPLEFT", "CENTER", -110, -235 }, swingWidth = 220, swingFrame = "none",
    eatPoint = { "TOPLEFT", "CENTER", -144, -245 },
    rangePoint = { "TOPLEFT", "CENTER", -73.5, -186.4 }, rangeScale = 0.9, rangeAttach = true, rangeFrame = "none", rangeBg = 0,
    lowHpPoint = { "TOPLEFT", "CENTER", -308.7, -111.4 }, lowHpScale = 0.7,
    cdPulsePoint = { "TOPLEFT", "CENTER", -235.3, 32 }, cdPulseSize = 72, cdPulseName = false, cdPulseFade = 1,
    procPoint = { "TOPLEFT", "CENTER", 152, 32 }, procPoint2 = { "TOPLEFT", "CENTER", 152, 127.4 }, procSize = 44, procGrow = "down",
    combatTextPoint = { "TOPLEFT", "CENTER", -130, 218.2 },
    flownotePoint = { "TOPLEFT", "CENTER", -92, 248.2 }, flowSize = 24,
    dispelPoint = { "TOPLEFT", "CENTER", -190, 175.4 },
    kbPoint = { "TOPLEFT", "CENTER", 172, 330.2 },
    toastPoint = { "TOPLEFT", "CENTER", -110, 372.2 },
    rebuffPoint = { "TOPLEFT", "CENTER", -39.3, 284.4 }, rebuffScale = 1.1, rebuffGap = 8,
    plateSize = 30,
    -- the nameplate's groups (PlateLayout.lua): the class icon left; their buffs over your debuffs; right of the bar
    -- the buffs on them, over them their cooldowns, over those their potions. (No size: it follows plateSize)
    plateLayout = {
        class = { p = "TOPLEFT", x = -20, y = 25, g = "c" },
        top = { p = "TOPLEFT", x = 11, y = 52, s = 22, g = "r", m = true },
        cc = { p = "RIGHT", x = 21, y = 0, s = 28, g = "r", fx = "pulse", fc = "gold", m = true },
        buffs = { p = "RIGHT", x = 54, y = 0, g = "r", fx = "glow", fc = "gold" },
        cds = { p = "RIGHT", x = 18, y = 29, s = 22, g = "r", m = true },
        pots = { p = "RIGHT", x = 18, y = 55, s = 22, g = "r", fx = "pulse", m = true },
        ranged = { p = "TOP", x = -16.5, y = 110.5, s = 15, g = "c", m = true },
    },
    sellPoint = { "TOPLEFT", "CENTER", 357, 266 },
}
function ns.SeedLayout(d)
    for k, v in pairs(ns.DEFAULT_LAYOUT) do
        if d[k] == nil then d[k] = type(v) == "table" and CopyTable(v) or v end
    end
end
-- Start over: the bars (where they are, their size and look) – or all the settings. What you've gathered stays:
-- KOS, enemies, bounties, notes, the Killboard, the rare watch list, your phone setup, your profiles.
do
local LAYOUT_KEY = { "Point%d?$", "Scale%d?$", "Width$", "Height$", "Size$", "Grow%d?$", "Frame$", "Attach$", "Nudge$", "Gap$", "Vertical$",
    "^plateLayout$" }
local KEEP = { enemies = true, kosGuilds = true, kosLog = true, mobs = true, watch = true, custom = true, myLog = true, log = true,
    previousLog = true, roles = true, shieldCd = true, shieldIDs = true, recipes = true, playedLevel = true, profiles = true,
    profile = true, wantedGone = true, killingBlows = true, bridgeKey = true, ntfyUrl = true, ntfyToken = true,
    discordWebhook = true, discordMention = true, shareFriendNames = true, buffCustom = true, customPotions = true,
    wizardSeen = true, newsSeen = true, helpSeen = true, fedFood = true, xpFoods = true, xpBuffs = true, minimap = true,
    methodFailed = true, pvpPlan = true, pvpSeason = true, setups = true, setupChar = true, poisonRecipes = true,
    journal = true, whispers = true,
    -- (and what WatchX keeps besides: your bounties, the Portal seller's ledger and the buyers you blocked, what it
    -- learnt (procs, ranged mobs, each character's spell ranks and gear), the game's settings to put back (Clear view,
    -- the combat text, far nameplates, its swing timer) and the bridge's word on the last logout)
    wanted = true, sellEvents = true, sellBook = true, sellLog = true, sellBlock = true, procLong = true, procIds = true,
    procHad = true, mobRanged = true, mobRangedV = true, rankKeep = true, rankKnown = true, gearChars = true, gameCvars = true,
    charProfile = true, clearWas = true, flowWas = true, plateFarWas = true, blizzSwingWas = true, exitAt = true,
    exitWhy = true, instantOK = true }
ns.KEEP_KEYS = KEEP   -- (Profiles.lua: none of it is in a profile)
function ns.ResetLayout()
    local d = ns.db
    if not d then return end
    for k in pairs(d) do
        if type(k) == "string" then
            for _, pat in ipairs(LAYOUT_KEY) do if k:find(pat) then d[k] = nil break end end
        end
    end
    d.rebuffSpots, d.rebuffGroupPts, d.charLayout, d.mapBtnAt = nil, nil, nil, nil
    ns.SeedLayout(d)
end
function ns.ResetSettings()
    local d = ns.db
    if not d then return end
    for k in pairs(d) do if not KEEP[k] then d[k] = nil end end
    ns.SeedLayout(d)
end
end
ns.BRIDGE_URL = "github.com/nintox/WatchX/releases"   -- WatchX-Bridge.zip (the phone bridge isn't in the CurseForge download)
ns.MAX_CUSTOM = 9

-- Built-in presets. Add more here: name must match the in-game name exactly.
ns.PRESETS = {
    { name = "Prince Nazjak", note = "Tidal Charm", loot = { [1404] = "Tidal Charm" },
      -- where to stand (Arathi Highlands): 24 known spawn points, 41 yd nameplates – no single spot
      -- sees them all; these two see the most (from Questie's spawn data)
      zone = "Arathi Highlands", mapID = 1417,
      spots = {
          { x = 21.9, y = 84.4, text = "Spot 1 – north group: sees 8 of 24 spawn points" },
          { x = 22.3, y = 89.2, text = "Spot 2 – south group: sees 6 more (14 of 24 with both)" },
      },
      spawns = { { 19.8, 88.8 }, { 20.2, 82.4 }, { 20.6, 83.4 }, { 20.8, 84 }, { 21.2, 84.6 }, { 21.2, 89.2 },
          { 21.2, 89.6 }, { 21.6, 82.8 }, { 21.6, 86 }, { 21.6, 89 }, { 21.8, 83.6 }, { 21.8, 84.8 },
          { 22.4, 89.6 }, { 22.8, 84.4 }, { 23, 84.8 }, { 23, 86.2 }, { 23, 88 }, { 23.2, 82.2 },
          { 23.2, 83.2 }, { 23.4, 89 }, { 23.6, 83.8 }, { 23.6, 89.4 }, { 23.6, 89.8 }, { 24, 88.4 } } },
}

local TAG = "[WatchX]"
local REALERT_AFTER = 180   -- seconds without seeing the mob before a new sighting counts as a new spawn
local DEATH_GRACE = 30      -- seconds after a death during which new sightings are ignored
local ENEMY_COOLDOWN = 600  -- seconds before the same enemy player is announced again
local LOG_MAX = 80

local defaults = {
    whisper = true,       -- send tagged whisper to yourself (for the bridge)
    sound = true,
    enemyPlayers = false, -- alert on any hostile player (PvP), outside instances
    friendlyPlayers = false, -- alert on any friendly player, outside instances, cities/inns and your group
    attackAlert = true,   -- alert when something attacks you while you're idle or AFK
    nearby = true,        -- the Nearby list of enemy players + stealth warnings (in game only)
    stealthWarn = true,   -- Nearby: the "Stealthed player detected!" card
    stealthSound = true,  -- Nearby: "Sounds" – all the PvP sounds on or off
    sounds = {},          -- Nearby: kind (stealth, kos, wanted, enemy, bounty) -> a sound (UI.lua ns.SOUND_CHOICES)
    newEnemyCard = true,  -- Nearby: an "Enemy player detected!" card for every new enemy (stealth/KOS always)
    plateFar = true,      -- Nearby: enemy nameplates out to the farthest the game allows – seen sooner (UI.lua ns.FarPlates)
    warnDock = false,     -- Nearby: the cards sit on top of the list (off: top of the screen, movable)
    nearbyAttach = true,  -- Nearby: the list hangs under the mini bar, same width
    nearbyMax = 10,       -- Nearby: how many players the list shows
    nearbyNoBG = true,    -- Nearby: off in battlegrounds and arenas
    nearbyHideDungeon = false, -- Nearby: hidden in dungeons (else faded)
    nearbyHideRaid = false,    -- Nearby: hidden in raids (else faded)
    kosAlert = true,      -- Nearby: a "Kill on sight!" card + sound when a KOS player shows up
    shareParty = false,   -- Enemies: say what you spot in party / raid chat
    shareGuild = false,   -- ... and / or in guild chat
    shareFriends = false, -- ... and / or whispered to the friends in shareFriendNames
    shareFriendNames = {},
    potionOrder = { "Free Action", "Living Action", "Invulnerability", "Swiftness", "Restorative" },   -- shown first
    platePotionMax = 4,   -- potions on one nameplate at most
    plateX = 0, plateY = 8,   -- nameplate icons: moved from just above the nameplate (+ = right / up)
    potionGlow = { "Free Action", "Living Action", "Invulnerability" },   -- the important ones: a glow round them
    customPotions = {},   -- your own: { spell = the spell it casts, id, label, secs } (Settings > Nameplates)
    shareStealth = true,  -- ... which: stealth, KOS, WANTED (and every new enemy, at most one every 10 s)
    shareKOS = true,
    shareWanted = true,
    shareAll = false,
    enemies = {},         -- Nearby history: key -> { name, class, level, guild, firstSeen, lastSeen, zone, seen, kills, deaths, kos, avoid, note }
    kosGuilds = {},       -- lower-case guild name -> guild name, KOS
    avoidGroup = true,    -- ... a warning when one of them invites you or is in your group
    avoidChat = true,     -- ... a red [Avoid] before their chat lines
    goodChat = true,      -- Good to play with: a green [Good] before their chat lines
    wantedOn = true,      -- WANTED: bounties shared with your guild and friends
    wantedGuild = true,   -- ... sent to and taken from the guild
    wantedFriends = true, -- ... and your online friends
    wantedAlert = true,   -- ... a card + sound when a wanted player shows up
    nearbyShowEmpty = false, -- Nearby: show the list even when no enemy is around
    nearbyKeep = 5,       -- Nearby: minutes a player stays in the list after he was last seen
    plateIcons = false,   -- a class icon over enemy players' nameplates
    plateFriendly = false, -- ... and over friendly players'
    plateSize = 22,       -- the nameplate icon's size (12 - 40)
    plateHealer = true,
    plateKOS = true,
    levelHelper = true,   -- the XP boosts list (until max level)
    levelMissing = false, -- ... only what's missing
    levelFlash = true,    -- ... the missing lines pulse
    levelCons = true,     -- ... with one icon for the elixirs and oils you can use (Consumables.lua; consBar: the ones with their own)
    priceTips = true,     -- the vendor's and the auction house's price in an item's tooltip (Prices.lua)
    consAsk = true,       -- ... at a new level, after the fight: the better ones you can use now
    levelWarn = true,     -- ... a warning when a boost runs out
    levelHideCombat = true,
    levelHideInstance = false,
    buffWarn = true,      -- buff warnings: before / when a watched buff runs out
    buffSoon = 60,        -- ... seconds before (0: only when it's gone)
    buffGone = true,      -- ... when it has run out
    buffGroups = { breath = true, consumables = true, own = false, others = false },
    buffCustom = {},      -- ... your own list: buff names or spell IDs (shared by all profiles)      -- ... with a red ring and a skull on KOS players   -- ... with a green + on proven healers (talents, group role, healing-talent spells)
    notifyDeath = true,   -- send death alerts to phone
    notifyQueue = true,   -- a phone alert when your battleground's queue pops
    show = true,          -- mini bar shown
    locked = false,       -- mini bar locked
    miniQuiet = false,    -- mini bar only shows when something is up (the alert spot stays)
    hideIdle = false,     -- mini bar hidden while nothing is watched
    scanOn = false,       -- rare scan (like unitscan): the watch list is live – off until you tick it (the setup asks)
    mapSpots = true,      -- the best places to stand, as pins on the world map and minimap
    alertSame = true,     -- the big alert pops up in the mini bar's spot (false: alertPoint)
    minimap = { hide = false },
    watch = { ["Prince Nazjak"] = true },  -- name -> watched (on/off)
    custom = {},                           -- custom mob names, in order
    mobs = {},                             -- name -> state (see MobState)
    log = {},                              -- this session's log (/wx log)
    -- Read by the bridge from SavedVariables:
    ntfyUrl = "",
    ntfyToken = "",
    discordWebhook = "",
    discordMention = "@here",
    instant = true,       -- instant alerts by screenshot (falls back to the chat log if that doesn't work)
    afkWarn = true,       -- alert 5 min before the AFK logout, and when you get logged out
    afkLogoutMin = 25,    -- minutes from the AFK flag to the logout (learned when it happens)
    -- Runtime, read by the bridge: exitAt (time()), exitWhy ("reload", "logout", "quit", "afk", "disconnect")
}
ns.DEFAULTS = defaults   -- (Profiles.lua: a profile put in place, then what it hasn't from these)

local db
local counter = 0
local lastLootAlert = 0
local watchByLower = {}   -- lower(name) -> name, enabled only
local activeLoot = {}     -- itemID -> { item = name, mob = name }
local ev = CreateFrame("Frame")

-- ---------------------------------------------------------------- helpers

local function Print(msg)
    if ns.quiet then return end   -- (WatchX switching things itself, as on a new install: nothing to say about it)
    DEFAULT_CHAT_FRAME:AddMessage("|cff4d85b3WatchX|r: " .. msg)
end
ns.Print = Print

local function Fmt(sec)
    sec = math.max(0, math.floor(sec))
    local h, m, s = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, s) end
    return string.format("%d:%02d", m, s)
end
ns.Fmt = Fmt

local function Trim(s) return (s or ""):match("^%s*(.-)%s*$") end
ns.Trim = Trim

-- Forever can hand over secret values (unit names, GUIDs, health); those are skipped.
local function Plain(v)
    local secret = issecretvalue
    if secret and v ~= nil and secret(v) then return nil end
    return v
end
ns.Plain = Plain   -- (one for every file: a hidden value -> nil)

-- The game hides your auras (and cooldowns) from addons now: in a fight, and in a battleground or arena for the whole
-- game, out of a fight too. Then "no such aura" means only "can't tell", never "it's gone". The game's own word for it
-- (C_Secrets) where it has one; else a fight, or a PvP game that's on.
function ns.AurasHidden() return ns.Hidden("ShouldAurasBeSecret") end
function ns.CooldownsHidden() return ns.Hidden("ShouldCooldownsBeSecret") end
function ns.Hidden(ask)
    if InCombatLockdown() then return true end
    local S = C_Secrets
    if S and type(S[ask]) == "function" then
        local ok, v = pcall(S[ask])
        if ok and Plain(v) ~= nil then return Plain(v) == true end
    end
    return ns.InPvPGame()
end
-- a battleground or arena game on (not over yet): the game's word for its addon limits, else the battle's own
function ns.InPvPGame()
    local R, E = C_RestrictedActions, Enum and Enum.AddOnRestrictionType
    if R and R.IsAddOnRestrictionActive and E and E.PvPMatch then
        local ok, v = pcall(R.IsAddOnRestrictionActive, E.PvPMatch)
        if ok and Plain(v) ~= nil then return Plain(v) == true end
    end
    if C_PvP and C_PvP.IsActiveBattlefield then
        local ok, v = pcall(C_PvP.IsActiveBattlefield)
        if ok and Plain(v) ~= nil then return Plain(v) == true end
    end
    return false
end

-- An enemy player: one you can attack, or of the other faction even when they aren't PvP flagged (then the
-- game doesn't call them hostile, but they're still Horde to your Alliance).
function ns.IsHostilePlayer(unit)
    if Plain(UnitIsEnemy("player", unit)) == true or Plain(UnitCanAttack("player", unit)) == true then return true end
    if Plain(UnitIsPlayer(unit)) ~= true or not UnitFactionGroup then return false end
    local mine, theirs = Plain((UnitFactionGroup("player"))), Plain((UnitFactionGroup(unit)))
    return type(mine) == "string" and type(theirs) == "string" and mine ~= "Neutral" and theirs ~= "Neutral"
        and mine ~= theirs
end

-- A Lua pattern from one of the game's format strings ("%s dies." -> "^(.+) dies%.$").
local function MakePattern(fmt)
    if type(fmt) ~= "string" then return nil end
    local p = fmt:gsub("[%^%$%(%)%.%[%]%*%+%-%?%%]", "%%%0")
    p = p:gsub("%%%%%d%%%$s", "(.+)"):gsub("%%%%s", "(.+)"):gsub("%%%%%d%%%$d", "(%%d+)"):gsub("%%%%d", "(%%d+)")
    return "^" .. p .. "$"
end
ns.MakePattern = MakePattern

-- Session log (as in LayerSwap): kept in SavedVariables so a problem can be read afterwards.
local function Log(...)
    if not db then return end
    local parts = { date("%H:%M:%S") }
    for i = 1, select("#", ...) do parts[#parts + 1] = tostring((select(i, ...))) end
    if type(db.log) ~= "table" then db.log = {} end   -- a fresh install has none yet
    table.insert(db.log, table.concat(parts, " "))
    while #db.log > LOG_MAX do table.remove(db.log, 1) end
end
ns.Log = Log

-- Runs fn; an error is logged and said once in chat instead of breaking WatchX for the session.
local reportedErrors = {}
-- WatchX's own CPU time: every handler is timed once at its outermost call (debugprofilestop: microsecond clock,
-- costs next to nothing). /wx mem shows it.
-- Also the longest single call (a lag spike shows there, not in the average), calls over 5 ms, and – from /wx mem
-- reset on (ns.cpu.mem: not measured every call otherwise) – the memory WatchX's own code allocates (garbage the
-- game has to clear later).
-- text for a copy box: the game's colour and picture codes out
function ns.CopyPlain(s)
    s = tostring(s or "")
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|H.-|h(.-)|h", "%1")
    return s
end
-- words in a box to copy (the chat's copy box: the game can't put them on the clipboard itself)
function ns.ShowCopy(text, hint)
    if ns.Whispers and ns.Whispers.Copy then return ns.Whispers.Copy(text, hint) end
end
-- a loading screen up (from the start, as you log in, till the game takes it away): a long call then is hidden by it
ns.loadingScreen = true
do
    local ls = CreateFrame("Frame")
    pcall(ls.RegisterEvent, ls, "LOADING_SCREEN_ENABLED")
    pcall(ls.RegisterEvent, ls, "LOADING_SCREEN_DISABLED")
    ls:SetScript("OnEvent", function(_, e) ns.loadingScreen = e == "LOADING_SCREEN_ENABLED" end)
end
ns.cpu = { ms = 0, by = {}, depth = 0, clock = debugprofilestop, max = 0, spikes = 0, kb = 0, spikeBy = {} }   -- one table: locals limit
function ns.cpu.Spent(label, dt, kb)
    local C = ns.cpu
    if label == "/wx" then return end   -- what you type (/wx mem asks the game for every addon's memory: slow)
    C.ms = C.ms + dt
    C.by[label] = (C.by[label] or 0) + dt
    if dt > C.max then C.max, C.maxLabel = dt, label end
    if dt > 4 then   -- (a call that may be felt: which part, how often, its longest, and was a loading screen up)
        C.spikes = C.spikes + 1
        local k = label .. ((ns.loadingScreen and " (loading screen)") or "")
        local e = C.spikeBy[k] or { 0, 0 }
        C.spikeBy[k] = e
        e[1], e[2] = e[1] + 1, math.max(e[2], dt)
    end
    if kb and kb > 0 then C.kb = C.kb + kb end
end
-- The game's own measure of every addon and of itself (counted since login): pictures over 50 ms (a stutter you see),
-- pictures WatchX took over 10 ms of, all addons together over 10 ms. nil: the game hasn't it.
function ns.GameHitches()
    local P, E = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    if not (P and E and P.GetAddOnMetric and E.CountTimeOver10Ms) then return nil end
    local function N(fn, ...)
        if not fn then return 0 end
        local ok, v = pcall(fn, ...)
        return ok and tonumber(Plain(v)) or 0
    end
    return { game = N(P.GetApplicationMetric, E.CountTimeOver50Ms), wx = N(P.GetAddOnMetric, "WatchX", E.CountTimeOver10Ms),
        all = N(P.GetOverallMetric, E.CountTimeOver10Ms), wxPeak = N(P.GetAddOnMetric, "WatchX", E.PeakTime) }
end
-- The heaviest addons by the game's own measure: each one's time a picture lately (ms), its longest; an addon in parts
-- (Name, Name_Bags, …) counted as one. The top n, heaviest first: { name, ms, peak, parts }.
function ns.HeavyAddOns(n)
    local P, E = C_AddOnProfiler, Enum and Enum.AddOnProfilerMetric
    local A = C_AddOns
    if not (P and E and P.GetAddOnMetric and E.RecentAverageTime and A and A.GetNumAddOns and A.GetAddOnInfo) then return nil end
    local by, list = {}, {}
    local okn, count = pcall(A.GetNumAddOns)
    for i = 1, okn and tonumber(count) or 0 do
        local ok, name = pcall(A.GetAddOnInfo, i)
        local okl, on = pcall(A.IsAddOnLoaded, i)
        if ok and type(name) == "string" and okl and on and not name:find("^Blizzard_") then
            local oka, ms = pcall(P.GetAddOnMetric, name, E.RecentAverageTime)
            local okp, peak = pcall(P.GetAddOnMetric, name, E.PeakTime)
            ms, peak = oka and tonumber(Plain(ms)) or 0, okp and tonumber(Plain(peak)) or 0
            local key = name:match("^([^_]+)_") or name
            local e = by[key]
            if not e then e = { key, 0, 0, 0 }; by[key] = e; list[#list + 1] = e end
            e[2], e[3], e[4] = e[2] + ms, math.max(e[3], peak), e[4] + 1
        end
    end
    table.sort(list, function(a, b) return a[2] > b[2] end)
    local out = {}
    for i = 1, math.min(n or 5, #list) do out[i] = list[i] end
    return out
end
function ns.Timed(fn, label)
    label = label or "other"
    return function(...)
        local C = ns.cpu
        if not C.clock or C.depth > 0 then return fn(...) end
        C.depth = 1
        local t0, m0 = C.clock(), C.mem and collectgarbage("count")
        local ok, a, b, c = pcall(fn, ...)
        C.Spent(label, C.clock() - t0, m0 and collectgarbage("count") - m0)
        C.depth = 0
        if not ok then error(a, 0) end
        return a, b, c
    end
end

-- Glows this game has. (The old button glow – Interface\\Buttons\\UI-ActionButton-Border – isn't in it: it drew nothing.)
-- ns.GlowSoft(t): a soft round glow, added light – a halo behind an icon, sized by its caller.
-- ns.GlowStill(t, w, h): a still glow round a square icon w × h, in the game's own gold (the glow round a button it
-- points you to), else a soft one; tinted (made grey first) when r, g, b are given.
ns.GLOW_ALT = "UI-HUD-RotationHelper-ProcAltGlow"
ns.atlasInfo = {}   -- name -> the game's info, or false (it hasn't that one)
function ns.AtlasInfo(name)
    local atlasInfo = ns.atlasInfo
    if atlasInfo[name] == nil then
        local get = C_Texture and C_Texture.GetAtlasInfo
        local ok, info = false, nil
        if get then ok, info = pcall(get, name) end
        atlasInfo[name] = (ok and type(info) == "table" and info) or false
    end
    return atlasInfo[name] or nil
end
function ns.GlowSoft(t)
    t:SetTexture("Interface\\Calendar\\EventNotificationGlow")
    t:SetBlendMode("ADD")
end
function ns.GlowStill(t, w, h, r, g, b, a)
    local info = ns.AtlasInfo(ns.GLOW_ALT)
    w, h = tonumber(w) or 36, tonumber(h) or tonumber(w) or 36
    if info and t.SetAtlas then
        t:SetAtlas(ns.GLOW_ALT)
        t:SetBlendMode("BLEND")
        -- its own size is for a button of 45: as much bigger as the icon is
        t:SetSize((tonumber(info.width) or 64) * w / 45, (tonumber(info.height) or 64) * h / 45)
        if t.SetDesaturated then t:SetDesaturated(r ~= nil) end
        t:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
        return true
    end
    ns.GlowSoft(t)
    t:SetSize(w * 1.9, h * 1.9)
    t:SetVertexColor(r or 1, g or 0.8, b or 0.25, a or 1)
    return false
end

do   -- (its own block: the file's main chunk is at Lua's 200 locals)
-- Where an error came from, when its message doesn't say (the game's own: "Attempt to access forbidden object", a
-- block): the first of WatchX's lines in the stack – read by the error handler, as it's gone once the call returns.
-- "UI.lua:22405" from a stack's text, or nil; skip: one not to give (the handler's own line); n: up to so many, the
-- way it was called ("UI.lua:22405 < UI.lua:22671 < WatchX.lua:380")
function ns.ErrorAt(st, skip, n)
    if type(st) ~= "string" then return nil end
    local out = {}
    for row in st:gmatch("[^\n]+") do   -- (each line's own place – not the "in function <…:355>" after it)
        local file, line = row:match("AddOns[/\\]WatchX[/\\]([%w_/\\]-%.lua)%D-(%d+)")
        local at = file and (file:gsub("^.*[/\\]", "") .. ":" .. line)
        if at and at ~= skip then
            out[#out + 1] = at
            if #out >= (n or 1) then break end
        end
    end
    return out[1] and table.concat(out, " < ") or nil
end
local errAt, errTrail
local function Handler(e)
    errAt, errTrail = nil, nil
    if type(debugstack) == "function" then
        -- (where this is, and the stack from the one that erred – one line: the same line number, not given)
        local here, st = debugstack(1, 1, 0), debugstack(2, 16, 0)
        local skip = ns.ErrorAt(here)
        errAt, errTrail = ns.ErrorAt(st, skip), ns.ErrorAt(st, skip, 5)
    end
    return e
end
-- the game's xpcall passes the arguments on (Lua 5.1's own doesn't: pcall then)
local withArgs = (function()
    local ok, v = pcall(xpcall, function(a) return a end, function(e) return e end, 1)
    return ok and v == true and select(2, xpcall(function(a) return a end, function(e) return e end, 1)) == 1
end)()
function ns.Safe(label, fn, ...)
    local C = ns.cpu
    local top = C.clock and C.depth == 0
    local t0, m0
    if top then C.depth = 1; t0, m0 = C.clock(), C.mem and collectgarbage("count") end
    local was = ns.running
    ns.running = label   -- (a block from the game names what was running: /wx log)
    local ok, err
    if withArgs then ok, err = xpcall(fn, Handler, ...) else errAt, errTrail = nil, nil; ok, err = pcall(fn, ...) end
    ns.running = was
    if top then C.Spent(label or "other", C.clock() - t0, m0 and collectgarbage("count") - m0); C.depth = 0 end
    if not ok then
        err = tostring(err)
        -- (no file and line in it: where, from the stack)
        if errAt and not err:find("WatchX[/\\][%w_/\\]-%.lua:%d+") then err = err .. " (at " .. errAt .. ")" end
        if Log then Log("error", label, err .. (errTrail and (" [" .. errTrail .. "]") or "")) end   -- (/wx log: the way there)
        if not reportedErrors[err] then
            reportedErrors[err] = true
            DEFAULT_CHAT_FRAME:AddMessage("|cff4d85b3WatchX|r: |cffff4040There was an error (" .. label .. ").|r " .. err
                .. " |cffaaaaaaPlease send a screenshot of this to " .. tostring(ns.AUTHOR) .. ".|r")
        end
    end
    return ok
end
end

local function Refresh()
    if ns.RefreshUI then ns.RefreshUI() end
end

local function MobState(name)
    local m = db.mobs[name]
    if not m then
        m = { alive = false, samples = {}, kills = {} }
        db.mobs[name] = m
    end
    return m
end
ns.MobState = MobState

local function PresetFor(name)
    for _, p in ipairs(ns.PRESETS) do
        if p.name:lower() == name:lower() then return p end
    end
end

-- All mobs: presets first, then custom ones. The same list is handed out again while the names are the same (it's
-- asked for every refresh; "on" is brought up to date in place), so it doesn't make new tables each time.
function ns.GetMobList()
    local list = ns.mobList
    if list and list.db == db and #list == #ns.PRESETS + #db.custom then
        local same, k = true, #ns.PRESETS
        for i, p in ipairs(ns.PRESETS) do
            local m = list[i]
            if m.name ~= p.name then same = false break end
            m.enabled = db.watch[p.name] and true or false
        end
        for i, name in ipairs(same and db.custom or {}) do
            local m = list[k + i]
            if m.name ~= name then same = false break end
            m.enabled = db.watch[name] and true or false
        end
        if same then return list end
    end
    list = { db = db }
    ns.mobList = list
    for _, p in ipairs(ns.PRESETS) do
        list[#list + 1] = { name = p.name, preset = true, note = p.note, enabled = db.watch[p.name] and true or false }
    end
    for _, name in ipairs(db.custom) do
        list[#list + 1] = { name = name, preset = false, enabled = db.watch[name] and true or false }
    end
    return list
end

function ns.RebuildWatch()
    wipe(watchByLower)
    wipe(activeLoot)
    for _, mob in ipairs(ns.GetMobList()) do
        if mob.enabled and db.scanOn ~= false then
            watchByLower[mob.name:lower()] = mob.name
            local p = PresetFor(mob.name)
            if p and p.loot then
                for id, item in pairs(p.loot) do activeLoot[id] = { item = item, mob = p.name } end
            end
        end
    end
end

local function Resolve(name)
    return name and next(watchByLower) ~= nil and watchByLower[name:lower()] or nil   -- (an empty list: no lower-cased copy)
end

local function FindAny(name)
    name = Trim(name):lower()
    for _, mob in ipairs(ns.GetMobList()) do
        if mob.name:lower() == name then return mob.name end
    end
end
ns.FindAny = FindAny

-- The rare scan as a whole on or off (the list and each name's own switch stay as they are).
function ns.SetScan(on)
    db.scanOn = on and true or false
    ns.RebuildWatch()
    if ns.UpdateMapPins then ns.Safe("map pins", ns.UpdateMapPins) end
    Refresh()
end

-- on: true; off: nil (off the list for the built-in rares) or false with keep (switched off, still listed).
function ns.SetWatched(name, on, keep)
    if on then db.watch[name] = true elseif keep then db.watch[name] = false else db.watch[name] = nil end
    ns.RebuildWatch()
    if ns.UpdateMapPins then ns.Safe("map pins", ns.UpdateMapPins) end
    Refresh()
end

function ns.AddCustom(name)
    name = Trim(name)
    if name == "" then return false, "Enter a name." end
    if FindAny(name) then return false, "'" .. name .. "' is already on your watch list." end
    if #db.custom >= ns.MAX_CUSTOM then return false, "You can add up to " .. ns.MAX_CUSTOM .. " names of your own. Remove one first." end
    table.insert(db.custom, name)
    ns.SetWatched(name, true)
    Print("Added '" .. name .. "' to your watch list.")
    return true
end

function ns.RemoveCustom(name)
    for i, n in ipairs(db.custom) do
        if n == name then
            table.remove(db.custom, i)
            db.watch[name] = nil
            ns.RebuildWatch()
            Print("Removed '" .. name .. "' from your watch list.")
            Refresh()
            return true
        end
    end
end

local function EstimatedRespawn(name)
    local m = MobState(name)
    if m.manualRespawn then return m.manualRespawn, "manual" end
    local best
    for _, v in ipairs(m.samples) do
        if not best or v < best then best = v end
    end
    if best then return best, string.format("fastest of %d seen", #m.samples) end
end
ns.EstimatedRespawn = EstimatedRespawn

function ns.SetManualRespawn(name, minutes)
    local n = tonumber(minutes)
    MobState(name).manualRespawn = (n and n > 0) and math.floor(n * 60) or nil
    Refresh()
end

-- Status of one mob: state ("up"/"dead"/"unknown"), short colored text, detail text,
-- and seconds until the estimated respawn (nil if unknown).
-- A name on the watch list that turned out to be a player (shown as FOUND instead of UP).
function ns.IsPlayerEntry(name) return MobState(name).isPlayer == true end

function ns.GetMobStatus(name)
    local m, now = MobState(name), time()
    if m.alive and m.lastSeen and now - m.lastSeen < REALERT_AFTER then
        return "up", "|cff40ff40UP|r", "seen " .. Fmt(now - m.lastSeen) .. " ago"
    elseif m.lastDeath then
        local since = now - m.lastDeath
        local est = EstimatedRespawn(name)
        if est then
            local left = est - since
            if left > 0 then
                return "dead", "|cffff6060dead|r " .. Fmt(since), "respawn ~" .. Fmt(left), left
            end
            return "dead", "|cffffd100due|r", "can spawn any moment", 0
        end
        return "dead", "|cffff6060dead|r " .. Fmt(since), "learning respawn"
    end
    return "unknown", "|cff808080not seen|r", ""
end

-- ---------------------------------------------------------------- chat log
-- LoggingChat() is protected in this client (even just reading it), so the addon never calls it.
-- The chat log is toggled with /chatlog – typed by the player or via the secure bar in UI.lua –
-- and the state is tracked from the message /chatlog prints.

function ns.HasTargets()
    return db and db.whisper and (db.ntfyUrl ~= "" or db.discordWebhook ~= "")
end

function ns.ChatLogText()
    if db.chatlogOn == true then return "|cff40ff40on|r" end
    if db.chatlogOn == false then return "|cffff6060OFF|r" end
    return "|cffffd100unknown|r"
end

local chatLogJustSet = false
local function SetChatLogState(on)
    chatLogJustSet = true
    db.chatlogOn = on
    Log("chatlog", on and "on" or "off")
    if on then Print("The chat log is |cff40ff40on|r, so alerts can reach your phone.") end
    if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
    Refresh()
end

local function HookChatLog()
    local function onMessage(_, msg)
        msg = Plain(msg)   -- chat text can be a secret value: that would error on :find
        if type(msg) ~= "string" then return end
        if CHATLOGENABLED and msg:find(CHATLOGENABLED, 1, true) then SetChatLogState(true)
        elseif CHATLOGDISABLED and msg:find(CHATLOGDISABLED, 1, true) then SetChatLogState(false) end
    end
    hooksecurefunc(DEFAULT_CHAT_FRAME, "AddMessage", onMessage)
    if ChatFrame1 and ChatFrame1 ~= DEFAULT_CHAT_FRAME then hooksecurefunc(ChatFrame1, "AddMessage", onMessage) end
    -- Fallback if the message wasn't seen: flip the known state.
    if SlashCmdList and SlashCmdList.CHATLOG then
        hooksecurefunc(SlashCmdList, "CHATLOG", function()
            if not chatLogJustSet then SetChatLogState(db.chatlogOn ~= true) end
            chatLogJustSet = false
        end)
    end
end

-- ---------------------------------------------------------------- sending
-- The alert goes into WoW's chat log through a line only you see. Forever doesn't let you whisper
-- yourself ("No player named 'X' is currently playing"), so there are three ways, tried in order.
-- One that fails is remembered (db.methodFailed) and the next one is used – the alert is resent:
--   whisper  – a whisper to yourself
--   realm    – a whisper to Name-Realm
--   dnd      – your Busy message: "You are now Busy: <alert>" is logged; Busy is cleared again
-- If the game holds back a send (ADDON_ACTION_BLOCKED/FORBIDDEN during it, as LayerSwap measured
-- for its own sends), the alert is kept and the UI asks for one click to send it.

local METHODS = { "whisper", "realm", "dnd" }
ns.METHODS = METHODS
local sendingChat, heldBack = false, false
local pendingMsg
local lastSend          -- { msg, method, target, at }: to spot "No player named" right after a whisper


local function MyRealm()
    local r = GetNormalizedRealmName and GetNormalizedRealmName()
    if (not r or r == "") and GetRealmName then r = (GetRealmName() or ""):gsub("[%s%-']", "") end
    return (r and r ~= "") and r or nil
end

local function CurrentMethod()
    if db.sendMethod and db.sendMethod ~= "auto" then return db.sendMethod end
    db.methodFailed = db.methodFailed or {}
    for _, m in ipairs(METHODS) do
        if not db.methodFailed[m] then return m end
    end
    return "dnd"
end
ns.CurrentMethod = CurrentMethod

-- One chat send. Returns ok, held back, result.
local function SendChat(msg, chatType, target)
    if C_ChatInfo and C_ChatInfo.InChatMessagingLockdown then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked then return false, false, "chat lockdown" end
    end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    sendingChat, heldBack = true, false
    local ok, result = pcall(send, msg, chatType, nil, target)
    sendingChat = false
    if heldBack then return false, true end
    local enum = Enum and Enum.SendChatMessageResult
    return ok and (result == nil or result == true or result == 0 or (enum and result == enum.Success)) or false,
        false, ok and result or "error"
end

-- before the lines WatchX writes to your party, battleground or guild for you: whose they are. (Spotted players keep
-- their own "WatchX: ": other WatchX's read those.)
ns.TAG = "WATCHX: "
ns.SendChat = SendChat   -- (the Enemies list tells your party / guild with it)

local function IsBusy()
    return UnitIsDND and Plain(UnitIsDND("player")) == true
end

local SendAlertLine
SendAlertLine = function(msg)
    local me = UnitName("player")
    if not me then return false end
    local method = CurrentMethod()
    local target, ok, held, res, mine
    if method == "dnd" then
        if IsBusy() then SendChat("", "DND") end            -- already Busy: a new message would toggle it off
        ok, held, res = SendChat(msg, "DND")
        if ok then
            C_Timer.After(1.5, function() if IsBusy() then SendChat("", "DND") end end)
        end
    else
        target = me
        if method == "realm" then
            local realm = MyRealm()
            if realm then target = me .. "-" .. realm end
        end
        -- set before the send: "No player named" may come back while it is still running
        mine = { msg = msg, method = method, target = target, at = GetTime() }
        lastSend = mine
        ok, held, res = SendChat(msg, "WHISPER", target)
    end
    if mine and mine.failed then return true end           -- the next way took over and sent it
    if held then
        Log("send", method, "held back by the game")
        pendingMsg = msg
        Print("|cffffd100The game held back the phone alert. Click the red bar to send it.|r")
        if ns.ShowSendBar then ns.ShowSendBar(true) end
        return false
    end
    if ok then
        Log("send", method, "ok")
        return true
    end
    if lastSend == mine then lastSend = nil end
    Log("send", method, "failed", tostring(res))
    Print("|cffffd100The phone alert could not be sent (" .. tostring(res) .. ").|r")
    return false
end

-- A system message right after a send: "No player named ..." means that way doesn't work here.
local notFoundPattern
local function OnSystemMessage(text)
    text = Plain(text)
    if type(text) ~= "string" or not lastSend or not lastSend.target then return end
    if GetTime() - lastSend.at > 5 then return end
    notFoundPattern = notFoundPattern or MakePattern(_G.ERR_CHAT_PLAYER_NOT_FOUND_S or "No player named '%s' is currently playing.")
    local who = notFoundPattern and text:match(notFoundPattern)
    if not who then return end
    local me = (UnitName("player") or ""):lower()
    if who:lower() ~= lastSend.target:lower() and not who:lower():find(me, 1, true) then return end
    local failed, msg = lastSend.method, lastSend.msg
    lastSend.failed = true
    lastSend = nil
    db.methodFailed = db.methodFailed or {}
    db.methodFailed[failed] = true
    Log("method", failed, "does not work here")
    if db.sendMethod and db.sendMethod ~= "auto" then
        Print("|cffffd100Sending by '" .. failed .. "' doesn't work here. Type /wx method auto to let WatchX pick the way.|r")
        return
    end
    Print("|cffaaaaaaThat way into the chat log doesn't work here. WatchX tries the next one (" .. CurrentMethod() .. ").|r")
    SendAlertLine(msg)
end

function ns.SendPending()
    local msg = pendingMsg
    pendingMsg = nil
    if ns.ShowSendBar then ns.ShowSendBar(false) end
    if msg and SendAlertLine(msg) then Print("Phone alert sent.") end
end

-- The slow way (fallback): a tagged line in the chat log. WoW writes that file in big chunks, so it
-- can take minutes to reach the phone – only used when screenshots don't work.
local function Signal(kind, subject, text, epoch, ctr)
    -- this install's key in front: the bridge only takes chat-log lines with it (anyone can type "[WatchX]"),
    -- and a bridge from before the key still finds the tag after it
    local key = (type(db.bridgeKey) == "string" and db.bridgeKey ~= "") and (db.bridgeKey .. " ") or ""
    local msg = string.format("%s%s#%d%03d %s %s::%s", key, TAG, epoch, ctr, kind, subject, text or "")
    if SendAlertLine(msg:sub(1, 240)) and ns.HasTargets() and db.chatlogOn ~= true then
        Print("|cffffd100The chat log may be off, and then alerts can't reach your phone. "
            .. "Click the yellow bar or type /chatlog.|r")
    end
end

-- ---------------------------------------------------------------- instant alerts (screenshot)
-- WoW saves a screenshot to disk at once, and the bridge watches the Screenshots folder. While the
-- picture is taken, a small black-and-white code block is shown in the top-left corner: it carries the
-- alert (kind, name, text), so the bridge knows what to send – and ignores your own screenshots.
-- Layout (in cells): black margin, white border, then the data bits row by row, MSB first.
-- Data: "W" "X" <length> <payload> <fletcher-16 a> <b>;
-- payload: <kind letter> <epoch: 4 bytes> <counter> <subject> 0x1F <text>.
local SHOT_CELL, SHOT_COLS = 7, 48          -- cell size in screen units (the screen is 768 high), data columns
local SHOT_KINDS = { SPAWN = "S", LOOT = "L", ENEMY = "E", PLAYER = "P", FRIEND = "F", DEATH = "D", TEST = "T",
                     AFK = "A", LOGOUT = "O", ATTACK = "H", QUEUE = "Q", SNIPE = "N", WEB = "W" }
ns.SHOT_CELL, ns.SHOT_COLS = SHOT_CELL, SHOT_COLS

local function CutUtf8(s, n)
    if #s <= n then return s end
    s = s:sub(1, n)
    return (s:gsub("[\192-\255][\128-\191]*$", ""))   -- don't leave half a letter at the end
end

function ns.ShotBits(kind, epoch, ctr, subject, text)
    local payload = { (SHOT_KINDS[kind] or "T"):byte() }
    for i = 3, 0, -1 do payload[#payload + 1] = math.floor(epoch / 256 ^ i) % 256 end
    payload[#payload + 1] = ctr % 256
    for c in CutUtf8(subject or "", 32):gmatch(".") do payload[#payload + 1] = c:byte() end
    payload[#payload + 1] = 31
    for c in CutUtf8(text or "", 64):gmatch(".") do payload[#payload + 1] = c:byte() end
    local bytes = { 87, 88, #payload }
    local a, b = #payload % 255, #payload % 255
    for _, v in ipairs(payload) do
        bytes[#bytes + 1] = v
        a = (a + v) % 255
        b = (b + a) % 255
    end
    bytes[#bytes + 1] = a
    bytes[#bytes + 1] = b
    local bits = {}
    for _, v in ipairs(bytes) do
        for i = 7, 0, -1 do bits[#bits + 1] = math.floor(v / 2 ^ i) % 2 end
    end
    return bits
end

local marker, markerCells
local function ShowMarker(bits)
    if not marker then
        -- no parent: shown even with the interface hidden (Alt-Z), always in screen units (768 high)
        marker = CreateFrame("Frame", "WatchXMarker", nil)
        marker:SetFrameStrata("TOOLTIP")
        marker:SetFrameLevel(9000)
        if WorldFrame then marker:SetPoint("TOPLEFT", WorldFrame, "TOPLEFT", 0, 0) else marker:SetPoint("TOPLEFT", 0, 0) end
        marker.black = marker:CreateTexture(nil, "BACKGROUND")
        marker.black:SetAllPoints()
        marker.black:SetColorTexture(0, 0, 0, 1)
        marker.white = marker:CreateTexture(nil, "BORDER")
        marker.white:SetColorTexture(1, 1, 1, 1)
        marker.white:SetPoint("TOPLEFT", SHOT_CELL, -SHOT_CELL)
        marker.inner = marker:CreateTexture(nil, "ARTWORK")
        marker.inner:SetColorTexture(0, 0, 0, 1)
        marker.inner:SetPoint("TOPLEFT", SHOT_CELL * 2, -SHOT_CELL * 2)
        markerCells = {}
    end
    local rows = math.ceil(#bits / SHOT_COLS)
    marker:SetSize((SHOT_COLS + 4) * SHOT_CELL, (rows + 4) * SHOT_CELL)
    marker.white:SetSize((SHOT_COLS + 2) * SHOT_CELL, (rows + 2) * SHOT_CELL)
    marker.inner:SetSize(SHOT_COLS * SHOT_CELL, rows * SHOT_CELL)
    for i = 1, math.max(#bits, #markerCells) do
        local t = markerCells[i]
        if bits[i] == 1 then
            if not t then
                t = marker:CreateTexture(nil, "OVERLAY")
                t:SetColorTexture(1, 1, 1, 1)
                t:SetSize(SHOT_CELL, SHOT_CELL)
                local c, r = (i - 1) % SHOT_COLS, math.floor((i - 1) / SHOT_COLS)
                t:SetPoint("TOPLEFT", (c + 2) * SHOT_CELL, -(r + 2) * SHOT_CELL)
                markerCells[i] = t
            end
            t:Show()
        elseif t then
            t:Hide()
        end
    end
    marker:Show()
end

local function HideMarker() if marker then marker:Hide() end end

local shotQueue, shotBusy, shotWait = {}, false, nil
local takingShot, shotBlocked = false, false
ns.shotEvents = false   -- SCREENSHOT_SUCCEEDED/FAILED registered (set below)

local NextShot
local function ShotDone(item, ok, why)
    HideMarker()
    shotWait, shotBusy = nil, false
    if ok then
        if db.instantOK ~= true then Log("instant", "screenshot works") end
        db.instantOK, ns.shotFails = true, 0
    elseif item.failed then   -- (a web page, no alert: whoever asked does it another way)
        Log("instant", "screenshot failed", why or "?")
        ns.Safe("web page", item.failed)
    else
        Log("instant", "screenshot failed", why or "?")
        -- one failed shot (a minimized window, a loading screen) doesn't switch it off: three in a row do
        ns.shotFails = (ns.shotFails or 0) + 1
        if ns.shotFails >= 3 then db.instantOK = false end
        Print("|cffffd100The instant alert failed (" .. (why or "?") .. "). WatchX sends it the slow way instead, through the chat log.|r")
        if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
        Signal(item.kind, item.subject, item.text, item.epoch, item.ctr)
    end
    C_Timer.After(0.3, NextShot)
end

NextShot = function()
    if shotBusy or #shotQueue == 0 then return end
    local item = table.remove(shotQueue, 1)
    shotBusy = true
    -- (an error here would leave every later alert waiting for the rest of the session: this one goes the slow way)
    local okMark, errMark = pcall(function() ShowMarker(ns.ShotBits(item.kind, item.epoch, item.ctr, item.subject, item.text)) end)
    if not okMark then ShotDone(item, false, tostring(errMark)) return end
    C_Timer.After(0.25, function()   -- let the code block (and the raid warning) be drawn first
        takingShot, shotBlocked = true, false
        local ok, err = pcall(Screenshot)
        takingShot = false
        if not ok or shotBlocked then
            ShotDone(item, false, shotBlocked and "blocked by the game" or tostring(err))
            return
        end
        shotWait = item
        C_Timer.After(ns.shotEvents and 5 or 1.5, function()
            if shotWait == item then ShotDone(item, not ns.shotEvents, "no picture saved") end
        end)
    end)
end

function ns.OnScreenshot(success)
    if shotWait then ShotDone(shotWait, success, "the game couldn't save it") end
end

-- Which alerts go to your phone (Settings > Alerts & scan > SENT TO YOUR PHONE): each kind on or off on its own. The
-- two that had a switch before keep theirs (notifyDeath, notifyQueue); the rest: db.phoneOff[kind] = true when off.
-- The AFK warning and the logout itself are one. A test always goes. Asked: every kind of message in one place.
function ns.PhoneKindOn(kind)
    if kind == "TEST" then return true end
    if kind == "DEATH" then return db.notifyDeath and true or false end
    if kind == "QUEUE" then return db.notifyQueue ~= false end
    if kind == "LOGOUT" then kind = "AFK" end
    return not (type(db.phoneOff) == "table" and db.phoneOff[kind])
end
function ns.SetPhoneKind(kind, on)
    if kind == "DEATH" then db.notifyDeath = on and true or false return end
    if kind == "QUEUE" then db.notifyQueue = on and true or false return end
    if kind == "LOGOUT" then kind = "AFK" end
    if type(db.phoneOff) ~= "table" then db.phoneOff = {} end
    db.phoneOff[kind] = (not on) or nil
    if not next(db.phoneOff) then db.phoneOff = nil end
end
-- The phone part of an alert: the instant way when it works, the chat log otherwise.
local function Phone(kind, subject, text)
    if not db.whisper then return end
    if not ns.PhoneKindOn(kind) then return end
    if kind ~= "TEST" and not ns.HasTargets() then return end   -- (no phone link saved: no picture taken for nobody)
    counter = (counter + 1) % 256
    local epoch = time()
    if db.instant ~= false and db.instantOK ~= false and Screenshot then
        local item = { kind = kind, subject = subject, text = text, epoch = epoch, ctr = counter }
        if kind == "SPAWN" or kind == "LOOT" or kind == "ATTACK" or kind == "AFK" or kind == "LOGOUT" or kind == "TEST"
                or kind == "QUEUE" or kind == "SNIPE" then
            -- urgent: ahead of the player sightings (each picture takes about a second)
            local at = 1
            while shotQueue[at] and (shotQueue[at].kind == "SPAWN" or shotQueue[at].kind == "ATTACK"
                    or shotQueue[at].kind == "LOGOUT" or shotQueue[at].kind == "AFK") do at = at + 1 end
            table.insert(shotQueue, at, item)
        else
            -- a crowd of players: no more than three sightings wait, the newest ones
            local n, first = 0, nil
            for i, q in ipairs(shotQueue) do
                if q.kind == kind then n = n + 1; first = first or i end
            end
            if n >= 3 and first then table.remove(shotQueue, first) end
            shotQueue[#shotQueue + 1] = item
        end
        NextShot()
    else
        Signal(kind, subject, text, epoch, counter)
    end
end
ns.Phone = Phone
-- a page of wowfah.com in your browser, by the bridge (it reads the picture, and opens only that site's item pages).
-- path: "eu/pvp/alliance/item/4410". False: it can't be sent that way; failed(): called when the picture failed.
function ns.OpenWeb(path, failed)
    if db.instant == false or db.instantOK == false or not Screenshot then return false end
    counter = (counter + 1) % 256
    table.insert(shotQueue, 1, { kind = "WEB", subject = "web", text = path, epoch = time(), ctr = counter, failed = failed })
    NextShot()
    return true
end

-- WatchX's own line mid-screen, where the game's raid warnings show (it follows that frame, moved in Edit Mode too) and
-- like them: 10 s, then it fades. Not the game's frame itself: a line an addon puts there taints it, and the next real
-- raid warning with a hidden text broke in the game's own code ("secret number value … tainted by WatchX").
-- Three lines at most, the newest at the bottom; the same text again: that line again, not a second one.
ns.notice = { lines = {}, fs = {}, HOLD = 10, FADE_IN = 0.2, FADE_OUT = 3, MAX = 3 }
function ns.NoticeDraw()
    local N = ns.notice
    for i, fs in ipairs(N.fs) do
        local l = N.lines[i]
        if l then
            local a = 1
            if l.t < N.FADE_IN then a = l.t / N.FADE_IN
            elseif l.t > N.FADE_IN + N.HOLD then a = 1 - (l.t - N.FADE_IN - N.HOLD) / N.FADE_OUT end
            -- (each frame while a line is up: only what changed – its text once, its alpha while it fades)
            if fs.wxLine ~= l then
                fs.wxLine = l
                fs:SetText(l.msg)
                fs:SetTextColor(l.r, l.g, l.b)
                fs:Show()
            end
            a = math.max(0, math.min(1, a))
            if fs.wxA ~= a then fs.wxA = a; fs:SetAlpha(a) end
        elseif fs.wxLine ~= false then
            fs.wxLine = false
            fs:Hide()
        end
    end
    if #N.lines == 0 then N.f:Hide() end
end
function ns.NoticeTick(el)
    local N = ns.notice
    for i = #N.lines, 1, -1 do
        local l = N.lines[i]
        l.t = l.t + (el or 0)
        if l.t >= N.FADE_IN + N.HOLD + N.FADE_OUT then table.remove(N.lines, i) end
    end
    ns.NoticeDraw()
end
function ns.Notice(msg, c)
    if type(msg) ~= "string" or msg == "" then return end
    local N = ns.notice
    if not N.f then
        local f = CreateFrame("Frame", "WatchXNotice", UIParent)
        f:SetSize(900, 120)
        f:SetFrameStrata("HIGH")
        if RaidWarningFrame then f:SetPoint("TOP", RaidWarningFrame, "TOP", 0, 0)
        else f:SetPoint("TOP", UIParent, "TOP", 0, -260) end
        if f.EnableMouse then f:EnableMouse(false) end
        for i = 1, N.MAX do
            local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
            fs:SetWidth(900)
            fs:SetJustifyH("CENTER")
            if i == 1 then fs:SetPoint("TOP", f, "TOP", 0, 0) else fs:SetPoint("TOP", N.fs[i - 1], "BOTTOM", 0, -4) end
            fs:Hide()
            N.fs[i] = fs
        end
        f:SetScript("OnUpdate", function(_, el) ns.Safe("mid-screen line", ns.NoticeTick, el) end)
        N.f = f
    end
    c = type(c) == "table" and c or { r = 1, g = 0.28, b = 0 }
    for i, l in ipairs(N.lines) do
        if l.msg == msg then table.remove(N.lines, i) break end
    end
    N.lines[#N.lines + 1] = { msg = msg, r = c.r or 1, g = c.g or 1, b = c.b or 1, t = 0 }
    while #N.lines > N.MAX do table.remove(N.lines, 1) end
    N.f:Show()
    ns.NoticeDraw()
end

-- msg: shown in game; phoneText (optional): the shorter text for the phone (it carries the name in its title).
local function Alert(kind, subject, msg, phoneText)
    Print("|cffff4040" .. msg .. "|r")
    Log("alert", kind, subject)
    if db.sound then PlaySound(SOUNDKIT.RAID_WARNING, "Master") end
    ns.Safe("mid-screen line", ns.Notice, msg, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"])
    if FlashClientIcon then FlashClientIcon() end
    Phone(kind, subject, phoneText or msg)
end
ns.Alert = Alert

-- Delayed so the test travels exactly like a real spawn alert (not straight from a click).
function ns.SendTest()
    -- links typed since the reload aren't in the saved settings yet, and the bridge only reads those
    local links = (db.ntfyUrl or "") .. "\1" .. (db.discordWebhook or "") .. "\1" .. (db.ntfyToken or "")
    if ns.linksAtLogin and links ~= ns.linksAtLogin then
        Print("|cffffd100Your phone links changed. Press \"Save & reload\" first, as the bridge only reads saved "
            .. "settings. Then press Send test.|r")
        return
    end
    if db.instantOK == false then db.instantOK, ns.shotFails = nil, 0 end   -- a test tries the instant way again
    Print("Sending a test alert in 3 seconds, the same way a real spawn alert goes.")
    C_Timer.After(3, function()
        Alert("TEST", "WatchX", "Test from WatchX. If you see this on your phone, everything works.",
            "Test – if you see this on your phone, it works!")
    end)
end

local function Location()
    local sub, zone = GetSubZoneText(), GetZoneText()
    if sub and sub ~= "" then return sub .. ", " .. (zone or "") end
    return zone or "?"
end

-- ---------------------------------------------------------------- state

local function OnDeath(name, source)
    local m, now = MobState(name), time()
    if not m.alive and m.lastDeath and now - m.lastDeath < 120 then return end
    m.alive = false
    m.lastDeath = now
    table.insert(m.kills, now)
    while #m.kills > 50 do table.remove(m.kills, 1) end   -- the last 50 are plenty (saved between sessions)
    Log("death", name, source)

    local msg = name .. " died (" .. (source or "?") .. ")."
    local est = EstimatedRespawn(name)
    if est then
        msg = msg .. string.format(" The earliest respawn is around %s, %s from now.", date("%H:%M", now + est), Fmt(est))
    end
    Print(msg)
    Phone("DEATH", name, msg)
    Refresh()
end
ns.OnDeath = OnDeath

-- "60 Rogue, <Guild>, PvP" for a player unit (secret parts are left out).
local function PlayerInfo(unit)
    local parts = {}
    local level = Plain(UnitLevel(unit))
    local class = Plain((UnitClass(unit)))
    if type(level) == "number" or type(class) == "string" then
        parts[#parts + 1] = ((type(level) == "number" and level > 0) and level or "??") .. (class and (" " .. class) or "")
    end
    local guild = Plain((GetGuildInfo(unit)))
    if type(guild) == "string" and guild ~= "" then parts[#parts + 1] = "<" .. guild .. ">" end
    if Plain(UnitIsPVP(unit)) == true then parts[#parts + 1] = "PvP" end
    return table.concat(parts, ", ")
end

local function OnSeen(name, unit, source)
    local m, now = MobState(name), time()
    if unit and Plain(UnitIsDead(unit)) == true then
        -- the same corpse seen again (it lies there for minutes): not a new death, no new alert
        -- (a mob's corpse is known by its GUID, however long it lies: a new spawn has another. Not a player's: theirs is
        -- the same at each death.)
        local g = Plain(UnitIsPlayer(unit)) ~= true and Plain(UnitGUID(unit)) or nil
        if type(g) ~= "string" then g = nil end
        if g and m.deadGuid == g then return end
        if not m.alive and m.lastDeath and now - m.lastDeath < 900 then m.deadGuid = g or m.deadGuid return end
        m.deadGuid = g
        OnDeath(name, "corpse seen")
        return
    end
    if m.lastDeath and now - m.lastDeath < DEATH_GRACE then return end

    local stillSameSpawn = m.alive and m.lastSeen and (now - m.lastSeen) < REALERT_AFTER
    m.lastSeen = now
    if stillSameSpawn then return end

    m.alive = true
    -- a player on your watch list: "found" (enemy or friend), no respawn learning. ("spotted" is for
    -- any enemy player, from "Any enemy player".)
    if unit and Plain(UnitIsPlayer(unit)) == true then
        m.isPlayer = true
        local info = PlayerInfo(unit)
        local hostile = ns.IsHostilePlayer(unit)
        local who = (hostile and "enemy" or "") .. ((hostile and info ~= "") and ", " or "") .. info
        Log("found", name, source)
        local key, full = ns.PlayerKey(unit)
        if key and full ~= name then m.full, m.key = full, key end   -- for the target button
        Alert("PLAYER", name, string.format("Found %s%s in %s!", name, who ~= "" and (" (" .. who .. ")") or "", Location()),
            (who ~= "" and (who .. " · ") or "") .. Location())
        Refresh()
        return
    end
    m.isPlayer = nil
    local extra = ""
    if m.lastDeath and m.sampledDeath ~= m.lastDeath then
        local gap = now - m.lastDeath
        m.sampledDeath = m.lastDeath
        if gap >= 120 and gap < 12 * 3600 then   -- under 2 minutes is a double count, not a respawn
            table.insert(m.samples, gap)
            while #m.samples > 20 do table.remove(m.samples, 1) end
            extra = string.format(" It came back %s after the last kill.", Fmt(gap))
        end
    end
    local hp, hpLine = "", ""
    local cur, max = unit and Plain(UnitHealth(unit)), unit and Plain(UnitHealthMax(unit))
    if type(cur) == "number" and type(max) == "number" and max > 0 then
        hp = string.format(" · HP %d%%", math.floor(cur / max * 100 + 0.5))
        hpLine = string.format(" It has %d%% health.", math.floor(cur / max * 100 + 0.5))
    end
    Log("spawn", name, source)
    Alert("SPAWN", name, string.format("%s is UP in %s (%s)!%s%s", name, Location(), source or "?", hpLine, extra),
        Location() .. hp)
    Refresh()
end

function ns.ResetData()
    db.mobs = {}
    Print("All kill and respawn times are forgotten.")
    Refresh()
end

-- ---------------------------------------------------------------- scanning

local guidToName = {}   -- GUIDs of watched mobs seen this session, for UNIT_DIED / PARTY_KILL
local enemySeen = {}    -- enemy player name -> last announced
local friendSeen = {}   -- friendly player name -> last announced
ns.lastEnemy = nil      -- { name =, at = } for the panel and mini bar
ns.lastFriend = nil     -- the same for friendly players

-- When a player was last announced. A long session in a busy place doesn't keep every name it ever saw: past
-- 500 the ones whose wait is over are forgotten. (On ns: the main chunk is at the 200-locals limit.)
function ns.Stamp(seen, name, now)
    if seen[name] == nil then
        local c = ns.stampN or setmetatable({}, { __mode = "k" })
        ns.stampN = c
        c[seen] = (c[seen] or 0) + 1
        if c[seen] > 500 then
            local n = 0
            for k, at in pairs(seen) do
                if now - at >= ENEMY_COOLDOWN then seen[k] = nil else n = n + 1 end
            end
            c[seen] = n
        end
    end
    seen[name] = now
end

-- Any hostile player (PvP), when "Any enemy player" is on. Not in instances or battlegrounds,
-- and the same player only once every ENEMY_COOLDOWN seconds.
local function CheckEnemyPlayer(unit, name, source)
    local hostile = Plain(UnitIsEnemy("player", unit)) == true or Plain(UnitCanAttack("player", unit)) == true
    if not hostile or Plain(UnitIsDead(unit)) == true then return end
    local inInstance = IsInInstance and IsInInstance()
    if inInstance then return end
    local now = time()
    if ns.lastEnemy then ns.lastEnemy.name, ns.lastEnemy.at = name, now else ns.lastEnemy = { name = name, at = now } end
    if enemySeen[name] and now - enemySeen[name] < ENEMY_COOLDOWN then return end
    ns.Stamp(enemySeen, name, now)
    local info = PlayerInfo(unit)
    Log("enemy", name, source)
    Alert("ENEMY", name, string.format("Enemy player %s%s is in %s.", name, info ~= "" and (" (" .. info .. ")") or "", Location()),
        (info ~= "" and (info .. " · ") or "") .. Location())
end

-- ---------------------------------------------------------------- nearby enemies
-- Every enemy player the nameplates, target, mouseover or focus show is listed for a while, with
-- level, class and guild. Stealth is spotted from the cast (Stealth, Vanish, Prowl, Shadowmeld): the
-- nameplate goes at once, so the name it last showed is kept for a moment. In game only – nothing is sent to
-- the phone.
local NEARBY_ACTIVE = 30
function ns.NearbyKeepMin() return math.max(1, math.min(30, tonumber(db and db.nearbyKeep) or 5)) end
function ns.NearbyAlpha() return math.max(0, math.min(1, tonumber(db and db.nearbyAlpha) or 1)) end   -- (how solid its background is)
function ns.NearbyQuiet() return math.max(0.2, math.min(1, tonumber(db and db.nearbyQuiet) or 0.8)) end   -- (the list, no enemy near a while)
local function NearbyKeep() return ns.NearbyKeepMin() * 60 end
local STEALTH_IDS = { [1784] = "Stealth", [1785] = "Stealth", [1786] = "Stealth", [1787] = "Stealth",
    [1856] = "Vanish", [1857] = "Vanish", [11327] = "Vanish", [11329] = "Vanish", [5215] = "Prowl", [6783] = "Prowl", [9913] = "Prowl",
    [20580] = "Shadowmeld" }
local STEALTH_NAMES = { Stealth = true, Vanish = true, Prowl = true, Shadowmeld = true }
ns.nearby = {}            -- key -> { key, name, first, class, level, guild, firstSeen, last, stealth, targetingMe }
ns.NEARBY_ACTIVE = NEARBY_ACTIVE
-- the stealth bits (one local for all of them: the file is at Lua's limit of 200)
local SF = { CLASS = { ROGUE = "Stealth", DRUID = "Prowl" }, GONE = 1.0, LONG = 12, GONE_WINDOW = 1.5, BACK = 60,
    start = {}, pend = {}, buff = {} }
local plateKeys, gonePlates, lastStealth = {}, {}, {}

-- Forever player names have a surname where Classic had the realm: key "First-Last", shown "First Last".
local function PlayerKey(unit)
    local name, realm = UnitName(unit)
    name, realm = Plain(name), Plain(realm)
    if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT then return end
    if type(realm) == "string" and realm ~= "" then return name .. "-" .. realm, name .. " " .. realm, name end
    return name, name, name
end
ns.PlayerKey = PlayerKey

-- The macro that targets a player: the full name first, then the other ways Forever may want it.
function ns.TargetMacro(first, full, key)
    -- a name only: anything else (a line break, a slash, brackets) could make the macro run more than /targetexact
    for _, v in ipairs({ first or "", full or "", key or "" }) do
        if type(v) ~= "string" or v:find("[%c/;%[%]|]") then return "" end
    end
    if not full or full == first then return "/targetexact " .. first end
    return table.concat({ "/cleartarget", "/targetexact " .. full, "/targetexact [noexists] " .. key,
        "/targetexact [noexists] " .. first }, "\n")
end

-- What the game has let WatchX see this session (/wx cards tells it): to tell "nobody came" from "it can't see them".
ns.cardSeen = { enemies = 0, kos = {}, wanted = {}, stealth = 0, stealthPlate = 0, stealthBuff = 0, hidden = 0, casts = 0 }
function SF.SeenName(list, name)
    for _, n in ipairs(list) do if n == name then return end end
    list[#list + 1] = name
    if #list > 5 then table.remove(list, 1) end
end

-- An enemy's class (its token, like "ROGUE"). The game can hide it, in a battleground among other places: then each
-- other way to ask is tried, and last the battleground's scoreboard by name (read as it comes in, asked for at most
-- every 15 seconds while someone's class isn't known). (No locals out here: the file is at Lua's limit.)
ns.score = { names = {}, firsts = {}, at = 0, hid = {} }
ns.score.Pack = function(...) return { ... }, select("#", ...) end   -- (the answers and how many: # would stop at a nil among them)
function ns.score.Token(v)
    v = Plain(v)
    return type(v) == "string" and v:find("^%u+$") and RAID_CLASS_COLORS and RAID_CLASS_COLORS[v] and v or nil
end
-- A healer by the scoreboard: a healing class with a healing talent spec there, or the healer's role it queued as
-- (both from the start of a game, where the game gives them); else one whose healing is twice its damage and more
-- than a little (2000) – the game hides those till the game ends. A damage spec, or damage three times its healing
-- (5000 or more): one known as a healer isn't one any more.
-- The game hides the spec and role too while the game is on (Forever's API says so): then the spec is kept as it is,
-- unread, for a healing class (S.hid), and the game itself draws their + from it on the enemy list (BGE.SpecPlus).
ns.score.HEALS = { PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true }
ns.score.HEAL_SPECS = { Holy = true, Discipline = true, Restoration = true }
ns.score.DPS_SPECS = { Shadow = true, Retribution = true, Protection = true, Balance = true, Feral = true,
    ["Feral Combat"] = true, Guardian = true, Elemental = true, Enhancement = true }
function ns.score.Role(key, token, dmg, heal, spec, role)
    if not (key and ns.score.HEALS[token] and ns.SetRole) then return end
    local S, how = ns.score, "the battleground's scoreboard"
    if role == 4 or S.HEAL_SPECS[spec or ""] then ns.SetRole(key, nil, "healer", how) return end   -- (4: the healer's role)
    if S.DPS_SPECS[spec or ""] then
        if ns.Role(key) == "healer" then ns.SetRole(key, nil, "dps", how) end
        return
    end
    if type(dmg) ~= "number" or type(heal) ~= "number" then return end
    if heal >= 2000 and heal >= 2 * dmg then ns.SetRole(key, nil, "healer", how)
    elseif dmg >= 5000 and dmg >= 3 * heal and ns.Role(key) == "healer" then ns.SetRole(key, nil, "dps", "the battleground's scoreboard") end
end
function ns.score.Read()
    local S = ns.score
    local n = Plain(GetNumBattlefieldScores and GetNumBattlefieldScores())
    if type(n) ~= "number" or n <= 0 then return end
    local new, rows = false, {}
    local told = { n = 0, spec = 0, role = 0, heal = 0, hid = 0 }   -- (what the game tells of who heals: /wx bg check)
    for i = 1, n do
        local name, token, dmg, heal, fac, rank, spec, role, hid
        if C_PvP and C_PvP.GetScoreInfo then
            local ok, sc = pcall(C_PvP.GetScoreInfo, i)
            if ok and type(sc) == "table" then
                name, token = Plain(sc.name), S.Token(sc.classToken)
                dmg, heal = tonumber(Plain(sc.damageDone)), tonumber(Plain(sc.healingDone))
                fac = tonumber(Plain(sc.faction))
                rank = tonumber(Plain(sc.honorLevel))   -- (in Forever their PvP rank, the game's own scoreboard says: never hidden)
                spec, role = Plain(sc.talentSpec), tonumber(Plain(sc.roleAssigned))
                if issecretvalue and issecretvalue(sc.talentSpec) then hid = { v = sc.talentSpec } end   -- (in a table: never tested itself)
                if type(spec) ~= "string" or spec == "" or spec == Plain(sc.className) then spec = nil end   -- (named after the class: says nothing)
            end
        end
        if not (type(name) == "string" and token) and GetBattlefieldScore then
            local r, rn = S.Pack(pcall(GetBattlefieldScore, i))   -- (its order differs by client: the class is the one that's a class)
            if r[1] then
                name = Plain(r[2]) or name
                fac = fac or tonumber(Plain(r[7]))   -- (the team, 0 Horde and 1 Alliance: 6th in every client)
                for j = 3, rn do
                    if not token then
                        token = S.Token(r[j])   -- (damage and healing right after it, in every client)
                        if token then dmg, heal = tonumber(Plain(r[j + 1])), tonumber(Plain(r[j + 2])) end
                    end
                end
            end
        end
        if type(name) == "string" and name ~= "" then
            told.n = told.n + 1
            if spec then told.spec = told.spec + 1 end
            if role and role > 0 then told.role = told.role + 1 end
            if heal then told.heal = told.heal + 1 end
        end
        if type(name) == "string" and name ~= "" then   -- (each one and their team: the battleground's enemy list)
            rows[#rows + 1] = { key = (name:gsub("%s+", "-")), name = name, token = token, fac = (fac == 0 or fac == 1) and fac or nil,
                rank = (rank and rank >= 1 and rank <= 14) and math.floor(rank) or nil }
        end
        if type(name) == "string" and name ~= "" and token then
            local key = name:gsub("%s+", "-")
            if S.names[key] ~= token then new = true end
            S.names[key] = token
            S.hid[key] = S.HEALS[token] and hid or nil
            if S.hid[key] then told.hid = told.hid + 1 end
            local f = key:match("^[^%-]+")
            if f then S.firsts[f] = (S.firsts[f] == nil or S.firsts[f] == token) and token or false end   -- (two of a name: neither)
            S.Role(key, token, dmg, heal, spec, role)
        end
    end
    S.rows, S.told = rows, told
    if ns.BGE and ns.BGE.FromScore then ns.Safe("battleground enemies", ns.BGE.FromScore) end
    if new and ns.PlatesSoon then ns.PlatesSoon() end   -- (the class icons on their nameplates)
    local any = false   -- the ones in the list without a class: theirs now
    for key, e in pairs(ns.nearby) do
        local c = not e.class and (S.names[key] or (e.first and S.firsts[e.first]))
        if c then
            e.class, any = c, true
            local r = db and db.enemies and db.enemies[key]
            if r and not r.class then r.class = c end
        end
    end
    if any and ns.RefreshUI then ns.RefreshUI() end
end
function ns.ClassOf(unit, key, first)
    local S = ns.score
    local c = S.Token(select(2, UnitClass(unit)))
    if c then return c end
    if UnitClassBase then
        local ok, b = pcall(UnitClassBase, unit)
        c = ok and S.Token(b)
        if c then return c end
    end
    local guid = Plain(UnitGUID(unit))
    if type(guid) == "string" and GetPlayerInfoByGUID then
        local ok, _, g = pcall(GetPlayerInfoByGUID, guid)
        c = ok and S.Token(g)
        if c then return c end
    end
    c = (key and S.names[key]) or (first and S.firsts[first])
    if c then return c end
    local r = key and db and db.enemies and db.enemies[key]   -- (one met before, where the game told it)
    c = r and S.Token(r.class)
    if c then return c end
    local now = GetTime()   -- in a battleground: the scoreboard asked for (its answer: UPDATE_BATTLEFIELD_SCORE)
    if RequestBattlefieldScoreData and now - S.at > 15 then
        local _, kind = IsInInstance()
        if Plain(kind) == "pvp" then S.at = now; pcall(RequestBattlefieldScoreData) end
    end
    return nil
end
ns.score.f = CreateFrame("Frame")
ns.score.f:RegisterEvent("UPDATE_BATTLEFIELD_SCORE")
ns.score.f:RegisterEvent("PLAYER_ENTERING_WORLD")
-- in a battleground: the scoreboard asked for every 20 seconds (who heals shows in it as the game goes on)
function ns.score.Watch()
    local S = ns.score
    local _, kind = IsInInstance()
    local bg = Plain(kind) == "pvp"
    if bg and not S.ticker and C_Timer and C_Timer.NewTicker then
        S.ticker = C_Timer.NewTicker(20, function()
            if RequestBattlefieldScoreData then S.at = GetTime(); pcall(RequestBattlefieldScoreData) end
        end)
    elseif not bg and S.ticker then
        S.ticker:Cancel()
        S.ticker = nil
    end
end
ns.score.f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then   -- (a new place: new players)
        ns.score.names, ns.score.firsts, ns.score.at, ns.score.rows, ns.score.told, ns.score.hid = {}, {}, 0, {}, nil, {}
        ns.score.readAt = nil
        ns.roleSeen = nil   -- (what the game lets WatchX read of enemies' buffs: afresh in each place)
        ns.plateOnly = nil   -- (the ones only seen on a nameplate, their cooldowns: else kept, and looked through, all session)
        ns.Safe("scoreboard", ns.score.Watch)
        return
    end
    -- (several of these in one frame – each part of WatchX that asked gets its answer: the scoreboard is the same
    -- for all of them, read once)
    local t = GetTime()
    if ns.score.readAt == t then return end
    ns.score.readAt = t
    ns.Safe("scoreboard", ns.score.Read)
end)

-- "nameplate7target" and the like: made once per unit, not at each look (no local out here: the file is at Lua's limit)
ns.targetTok = setmetatable({}, { __index = function(t, u) local v = u .. "target"; t[u] = v; return v end })
local function NoteNearby(unit)
    local key, display, first = PlayerKey(unit)
    if not key then return end
    local now, e, isNew = time(), ns.nearby[key], false
    if e and now - (e.last or 0) > NearbyKeep() then   -- gone a while (the list may not have been looked at): new again
        ns.nearby[key], e = nil, nil
    end
    -- already noted this second (a battleground: his plate, his auras, his casts – many times a second): the rest of
    -- it (his guild, race, where you were, KOS) waits for the next
    if e and e.last == now then
        if Plain(UnitIsUnit(ns.targetTok[unit], "player")) == true then e.targetingMe = now end
        return key
    end
    if not e then
        e = { key = key, name = display, first = first, firstSeen = now }
        local kind = IsInInstance and select(2, IsInInstance())
        if kind == "pvp" or kind == "arena" then e.bg = true end
        ns.nearby[key] = e
        isNew = true
        ns.cardSeen.enemies = ns.cardSeen.enemies + 1
    end
    local gap = isNew and 0 or (now - (e.last or now))   -- (how long they were out of sight)
    e.last = now
    local class = ns.ClassOf(unit, key, first)
    if class then e.class = class end
    local lvl = Plain(UnitLevel(unit))
    if type(lvl) == "number" then e.level = lvl end
    local guild = Plain((GetGuildInfo(unit)))
    if type(guild) == "string" and guild ~= "" then e.guild = guild end
    local race = Plain((UnitRace(unit)))
    if type(race) == "string" and race ~= "" then e.race = race end
    if Plain(UnitIsUnit(ns.targetTok[unit], "player")) == true then e.targetingMe = now end
    -- the history (kept between sessions)
    local r = ns.EnemyRecord(key, display)
    if isNew or now - (r.lastSeen or 0) > NearbyKeep() then r.seen = (r.seen or 0) + 1 end
    r.lastSeen, r.zone = now, GetZoneText and Plain(GetZoneText()) or r.zone
    r.pos = ns.Coords and ns.Coords() or nil   -- (where you were: close enough to find them; none in dungeons)
    if ns.NoteWhere then ns.Safe("where", ns.NoteWhere, key, "seen") end
    r.class, r.level, r.guild, r.race = e.class or r.class, e.level or r.level, e.guild or r.guild, e.race or r.race
    local guid = Plain(UnitGUID(unit))
    if type(guid) == "string" then ns.playerGuids[guid] = key end
    e.kos = ns.IsKOS(key, first, e.guild)
    local w = ns.Wanted and ns.Wanted(key)
    -- a KOS or WANTED one back in sight after a minute or more (stealthed, out of range): the card again
    local back = not isNew and gap >= SF.BACK and (e.kos or w)
    if isNew or back then
        if e.kos then SF.SeenName(ns.cardSeen.kos, display) elseif w then SF.SeenName(ns.cardSeen.wanted, display) end
        -- the card first (what you need to see), then the chat line: a fault in one doesn't stop the other
        if e.kos and db.kosAlert ~= false and ns.OnKOS then
            Log("card kos", display)
            if ns.MyLog then ns.Safe("me", ns.MyLog, "card-kos", key) end
            ns.Safe("KOS card", ns.OnKOS, e)
        elseif w and db.wantedAlert ~= false and ns.OnWantedSeen then
            Log("card wanted", display)
            if ns.MyLog then ns.Safe("me", ns.MyLog, "card-wanted", key) end
            ns.Safe("WANTED card", ns.OnWantedSeen, e, w)
        elseif ns.OnNewEnemy and ns.NearbyZoneMode() ~= "hide" then   -- (not 40 times in a battleground)
            ns.Safe("enemy card", ns.OnNewEnemy, e)
        end
        if ns.ShareSpot then   -- your party / guild, when ticked
            local kind = e.kos and "kos" or (w and "wanted") or "enemy"
            ns.Safe("share", ns.ShareSpot, e, kind, kind == "wanted" and w or nil)
        end
    end
    return key
end

-- ---------------------------------------------------------------- KOS, notes and history
ns.playerGuids = {}   -- GUID -> key, this session (for kills)
local ENEMY_MAX = 2000

function ns.EnemyRecord(key, name)
    local r = db.enemies[key]
    if not r then
        r = { name = name or key:gsub("%-", " "), firstSeen = time(), seen = 0, kills = 0, deaths = 0 }
        db.enemies[key] = r
        if not ns.enemyCount then   -- counted once per session (the saved ones too), then kept up to date
            local n = 0
            for _ in pairs(db.enemies) do n = n + 1 end
            ns.enemyCount = n
        else
            ns.enemyCount = ns.enemyCount + 1
        end
        if ns.enemyCount > (ns.enemyPruneAt or ENEMY_MAX) then ns.PruneEnemies() end
    elseif name then
        r.name = name
    end
    return r
end

-- Too many: the oldest ones without KOS, a note or kills go first.
function ns.PruneEnemies()
    local list = {}
    for k, r in pairs(db.enemies) do
        if not (r.kos or r.avoid or r.good or r.wanted or r.note or (r.kills or 0) > 0 or (r.deaths or 0) > 0) then list[#list + 1] = { k, r.lastSeen or 0 } end
    end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    for i = 1, math.floor(#list / 4) do db.enemies[list[i][1]] = nil end
    local n = 0
    for _ in pairs(db.enemies) do n = n + 1 end
    ns.enemyCount = n
    -- mostly kept ones (KOS, notes, kills)? then not again on the very next player
    ns.enemyPruneAt = math.max(ENEMY_MAX, n) + 200
end

-- KOS: the player (by full key or by first name only) or the guild.
function ns.IsKOS(key, first, guild)
    local r = db.enemies[key]
    if r and r.kos then return true end
    local f = first and db.enemies[first]
    if f and f.kos then return true end
    if type(guild) == "string" and db.kosGuilds[guild:lower()] then return true, "guild" end
    return false
end

-- A typed name ("Shixa Nightblade", "Shixa-Nightblade" or just "Shixa") -> the key it's stored by.
-- Names as the game writes them: a capital first letter, the rest small, for the first name and the surname –
-- so "bob smith" finds Bob Smith. Letters like æ ø å é are one byte pair in UTF-8: capital = small - 32.
function ns.ProperName(s)
    if type(s) ~= "string" then return s end
    local function up(c)
        if #c == 1 then return c:upper() end
        local b1, b2 = c:byte(1, 2)
        if b1 == 195 and b2 >= 160 and b2 <= 190 and b2 ~= 183 then return string.char(195, b2 - 32) end
        return c
    end
    local function low(c)
        if #c == 1 then return c:lower() end
        local b1, b2 = c:byte(1, 2)
        if b1 == 195 and b2 >= 128 and b2 <= 158 and b2 ~= 151 then return string.char(195, b2 + 32) end
        return c
    end
    return (s:gsub("[^%s%-]+", function(w)
        local first, rest = w:match("^([%z\1-\127\194-\244][\128-\191]*)(.*)$")
        if not first then return w end
        return up(first) .. rest:gsub("[%z\1-\127\194-\244][\128-\191]*", low)
    end))
end

function ns.KeyFromName(name)
    name = ns.ProperName(Trim(name or ""))
    if name == "" then return end
    local key = name:gsub("%s+", "-")
    if db.enemies[key] then return key end
    -- another case of it: from an index of every saved name, made again at most every 30 s (a death looks up every
    -- name in it: 2000 names each, a stutter, before)
    local want, idx = key:lower(), ns.lowerIdx
    local k = idx and idx[want]
    if k and db.enemies[k] then return k end
    if not idx or GetTime() - (ns.lowerAt or 0) > 30 then
        idx = {}
        for k2 in pairs(db.enemies) do idx[k2:lower()] = k2 end
        ns.lowerIdx, ns.lowerAt = idx, GetTime()
        if idx[want] then return idx[want] end
    end
    return key
end

function ns.SetKOS(key, on)
    local r = ns.EnemyRecord(key)
    r.kos = on and true or nil
    if ns.KOSShareChanged then ns.Safe("kos share", ns.KOSShareChanged, key, on) end
    local e = ns.nearby[key]
    if e then e.kos = ns.IsKOS(key, e.first, e.guild) end
    -- put on KOS while they're right here: the card now (else it only came the next time they showed up)
    if on and e and e.kos and time() - (e.last or 0) <= 60 and db.kosAlert ~= false and ns.OnKOS then
        Log("card kos", e.name)
        ns.Safe("KOS card", ns.OnKOS, e)
    end
    Print(r.name .. (on and " is now |cffff3030KOS|r." or " is no longer KOS."))
    if ns.UpdatePlates then ns.UpdatePlates() end
    ns.kbMemo = nil; ns.historyDirty, ns.kosDirty = true, true   -- an open History / PvP page follows with the next refresh
    Refresh()
end

function ns.SetGuildKOS(guild, on)
    guild = Trim(guild or "")
    if guild == "" then return end
    db.kosGuilds[guild:lower()] = on and guild or nil
    local card
    for key, e in pairs(ns.nearby) do
        local was = e.kos
        e.kos = ns.IsKOS(key, e.first, e.guild)
        if on and e.kos and not was and time() - (e.last or 0) <= 60 and (not card or (e.last or 0) > (card.last or 0)) then card = e end
    end
    if card and db.kosAlert ~= false and ns.OnKOS then ns.Safe("KOS card", ns.OnKOS, card) end   -- (one of them here: the card now)
    Print("<" .. guild .. ">" .. (on and " is now a |cffff3030KOS guild|r." or " is no longer a KOS guild."))
    if ns.UpdatePlates then ns.UpdatePlates() end
    ns.kbMemo = nil; ns.historyDirty, ns.kosDirty = true, true   -- an open History / PvP page follows
    Refresh()
end

function ns.SetNote(key, text)
    local r = ns.EnemyRecord(key)
    text = Trim(text or "")
    r.note = text ~= "" and text or nil
    if r.note and ns.MyLog then ns.Safe("me", ns.MyLog, "note", key, r.note) end
    Refresh()
    if ns.RefreshHistory then ns.RefreshHistory() end
end

function ns.ForgetEnemy(key)
    local fw = db.enemies[key] and db.enemies[key].wanted
    if fw and ns.WantedMine and not ns.WantedMine(fw) and not (ns.WantedState and ns.WantedState(fw).settled) then
        Print("You can't forget " .. (db.enemies[key].name or key) .. ", as " .. (fw.by or "someone") .. " has a bounty on them.")
        return false
    end
    if fw and ns.WantedMine and ns.WantedMine(fw) then ns.RemoveWanted(key) end   -- yours: down for all
    db.enemies[key] = nil
    if ns.AvoidChanged then ns.AvoidChanged() end
    ns.enemyCount = nil
    ns.kbMemo = nil; ns.historyDirty, ns.kosDirty = true, true   -- an open History / PvP page follows
    Refresh()
end

-- Who landed it, by the kill's attacker: yours (you, your pet or water elemental – or you're alone and it's hidden or
-- something of yours), and a word for the log on what the game told
function ns.KillBy(attackerGuid)
    if attackerGuid == nil then return false, "not told" end
    local att, me = Plain(attackerGuid), Plain(UnitGUID("player"))
    if att and att == me then return true, "you" end
    if att and att == Plain(UnitGUID("pet")) then return true, "your pet" end
    local player = type(att) == "string" and att:find("^Player%-") ~= nil
    local alone = not (IsInInstance and Plain((IsInInstance()))) and Plain(IsInGroup and IsInGroup()) == false
    if alone and not player then return true, att and "something of yours" or "hidden, you're alone" end
    if not att then return false, "hidden" end
    local _, name
    if player and ns.PlayerOfGuid then _, name = ns.PlayerOfGuid(att) end
    return false, name or (player and "another player" or "someone's pet")
end

-- A kill by you or your group: if it was a player we know, count it. Yours (the game says you landed it): your
-- killing blow – a big KILLING BLOW on the screen and your own count (yours only: not shared).
function ns.OnPlayerKill(targetGuid, attackerGuid)
    if (Plain(targetGuid) == nil or Plain(attackerGuid) == nil) and ns.KBAsk then ns.KBAsk() end   -- (hidden: the scoreboard tells)
    targetGuid = Plain(targetGuid)
    if type(targetGuid) ~= "string" then return end
    local key = ns.playerGuids[targetGuid]
    local display, cls
    if not key and targetGuid:find("^Player%-") and ns.PlayerOfGuid then   -- (never seen on a plate: the game names them)
        key, display, cls = ns.PlayerOfGuid(targetGuid)
    end
    if not key then return end
    local mine, by = ns.KillBy(attackerGuid)
    local kind = IsInInstance and select(2, IsInInstance())
    local pvp = kind == "pvp" or kind == "arena"
    if pvp and not mine then   -- (a battleground: your team's kills kept only of a KOS or WANTED one – else each game
        -- would keep 20 more for good)
        local r0 = db.enemies[key]
        if not ((r0 and (r0.kos or r0.wanted)) or (ns.Wanted and ns.Wanted(key))) then return end
    end
    local r = ns.EnemyRecord(key, display)
    if cls and not r.class and ns.score and ns.score.Token then r.class = ns.score.Token(cls) end
    r.kills = (r.kills or 0) + 1
    r.lastKill = time()
    if mine then
        r.kbs = (r.kbs or 0) + 1
        db.killingBlows = (tonumber(db.killingBlows) or 0) + 1
        local game = kind == "pvp" and ns.Plan and ns.Plan.Store().cur
        if game then game.kbTold = (tonumber(game.kbTold) or 0) + 1 end   -- (not told again from the scoreboard)
    end
    Log("kill", r.name, (mine and "(your killing blow: " or "(killing blow: ") .. by .. ")")
    if mine or not pvp then   -- (a battleground: your own only in chat, not each of your team's)
        Print((mine and ("You got the |cffffd100killing blow|r on " .. r.name) or ("You or your group killed " .. r.name))
            .. " |cffaaaaaa(" .. (r.kills == 1 and "the first kill" or (r.kills .. " kills so far")) .. ")|r.")
    end
    if mine and ns.ShowKillingBlow then ns.Safe("killing blow", ns.ShowKillingBlow, key) end
    if mine and ns.MyLog then ns.Safe("me", ns.MyLog, "kb", key) end
    if ns.NoteWhere then ns.Safe("where", ns.NoteWhere, key, "kill") end
    if ns.OnWantedKill then ns.Safe("wanted", ns.OnWantedKill, key) end
    if ns.KOSLogKill then ns.Safe("standings", ns.KOSLogKill, key) end
    Refresh()
end

-- You died: the enemy player who had you targeted most recently (within 10 s) gets the kill; the others on you the
-- last 15 s were with them. Then (dead, you're out of the fight) the game's own damage meter is read – Damage Taken,
-- this fight – for how much each one dealt you: "Bolg Ofangmar 62% · with Kari Berg 30%". No meter (or it's off):
-- the names alone. With nobody targeting you seen, the one who dealt you the most gets the kill.
do
local function SecretV(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s or false
end
-- { list = { { name, amount } } (players, biggest first), total = all you took, mobs too, spells = each spell and
-- whose, biggest first (Death.lua shows them) } – or nil, why
function ns.DamageTakenNow()
    local DM = C_DamageMeter
    if type(DM) ~= "table" or type(DM.GetCombatSessionSourceFromType) ~= "function" then return nil, "no meter" end
    if type(DM.IsDamageMeterAvailable) == "function" then
        local ok, on = pcall(DM.IsDamageMeterAvailable)
        if ok and on == false then return nil, "off" end
    end
    local E, S = Enum and Enum.DamageMeterType, Enum and Enum.DamageMeterSessionType
    local taken, cur = E and E.DamageTaken or 7, S and S.Current or 1
    local ok, res, why = pcall(function()
        local src = DM.GetCombatSessionSourceFromType(cur, taken, UnitGUID("player"))
        if type(src) ~= "table" or SecretV(src) then return nil, "wait" end
        local spells = src.combatSpells
        if type(spells) ~= "table" or SecretV(spells) then return nil, "wait" end
        local n = #spells
        if SecretV(n) or n == 0 then return nil, "wait" end
        local by, total = {}, 0
        local each, spellOf = {}, {}
        local function Spell(sp, name, amount, u)
            if type(amount) ~= "number" or amount <= 0 then return end
            local id = Plain(sp.spellID)
            name = Plain(name)
            name = type(name) == "string" and name ~= "" and (name:match("^[^%-]+") or name) or nil
            local k = tostring(id) .. "\1" .. tostring(name)
            local e = spellOf[k]
            if not e then
                local cl = u and Plain(u.isMob) == false and Plain(u.unitClassFilename) or nil
                e = { id = id, who = name, amount = 0, class = type(cl) == "string" and cl ~= "" and cl or nil }
                spellOf[k] = e
                each[#each + 1] = e
            end
            e.amount = e.amount + amount
        end
        local function Known(name)
            local key = ns.KeyFromName(name)
            return key and (db.enemies[key] or ns.nearby[key]) and true or false
        end
        local function Add(name, amount, u)
            name = Plain(name)
            if type(name) ~= "string" or name == "" or type(amount) ~= "number" or amount <= 0 then return end
            name = name:match("^[^%-]+") or name   -- (no realm)
            local player = Known(name)
            if not player and u then
                local cl = Plain(u.unitClassFilename)
                player = Plain(u.isMob) == false and Plain(u.isPet) ~= true and type(cl) == "string" and cl ~= ""
            end
            if player then by[name] = (by[name] or 0) + amount end
        end
        for i = 1, n do
            local sp = spells[i]
            if type(sp) == "table" and not SecretV(sp) then
                local amt = Plain(sp.totalAmount)
                if type(amt) == "number" then total = total + amt end
                local d = sp.combatSpellDetails
                if type(d) == "table" and not SecretV(d) then
                    local list = d.unitName == nil and #d > 0 and d or { d }   -- (one, or one each)
                    for _, u in ipairs(list) do
                        if type(u) == "table" then
                            local a = Plain(u.amount) or (#list == 1 and amt or nil)
                            Add(u.unitName, a, u)
                            Spell(sp, u.unitName, a, u)
                        end
                    end
                else
                    Add(sp.creatureName, amt)
                    Spell(sp, sp.creatureName, amt)
                end
            end
        end
        local tot = Plain(src.totalAmount)
        if type(tot) == "number" and tot > total then total = tot end
        if total <= 0 then return nil, "wait" end
        local list = {}
        for name, a in pairs(by) do list[#list + 1] = { name = name, amount = a } end
        table.sort(list, function(a, b) if a.amount ~= b.amount then return a.amount > b.amount end return a.name < b.name end)
        table.sort(each, function(a, b) if a.amount ~= b.amount then return a.amount > b.amount end return tostring(a.id) < tostring(b.id) end)
        return { list = list, total = total, spells = each }
    end)
    if not ok then return nil, "unreadable" end
    return res, why
end

local DEATH_TRIES, DEATH_WAIT = 24, 0.5
local function Pct(d, key) return d.pct and d.pct[key] end
-- "Bolg Ofangmar 62%, with Kari Berg 30%, Ola Nord"
function ns.DeathWords(d)
    local function N(key) return (db.enemies[key] and db.enemies[key].name) or (key:gsub("%-", " ")) end
    local function P(key) local p = Pct(d, key) return p and (" " .. p .. "%") or "" end
    local s = N(d.best) .. P(d.best)
    local w = {}
    for _, k in ipairs(d.with or {}) do w[#w + 1] = N(k) .. P(k) end
    if #w > 0 then s = s .. ", with " .. table.concat(w, ", ") end
    return s
end
local function Killed(key, d)
    local r = ns.EnemyRecord(key)
    r.deaths = (r.deaths or 0) + 1
    r.lastDeath = d.t
    Log("killed by", r.name)
    Print(r.name .. " probably killed you |cffaaaaaa(" .. (r.deaths == 1 and "the first time" or (r.deaths .. " times so far")) .. ")|r"
        .. (#d.with > 0 and (", |cffaaaaaawith " .. #d.with .. " more on you|r") or "") .. ".")
    if ns.NoteWhere then ns.Safe("where", ns.NoteWhere, key, "death") end
    if ns.KOSLogGank then ns.Safe("standings", ns.KOSLogGank, key, d) end
    Refresh()
end
local function MeterRead(d, tries)
    if d.done then return end
    local dmg, why = ns.DamageTakenNow()
    if not dmg and why == "wait" and tries > 0 then
        C_Timer.After(DEATH_WAIT, function() ns.Safe("death", MeterRead, d, tries - 1) end)
        return
    end
    d.done, d.why = true, dmg and "ok" or why
    if dmg then
        d.pct, d.total, d.spells = {}, dmg.total, dmg.spells
        local order = {}
        for _, x in ipairs(dmg.list) do
            local key = ns.KeyFromName(x.name)
            if key and not d.pct[key] then
                d.pct[key] = math.max(1, math.floor(x.amount * 100 / dmg.total + 0.5))
                order[#order + 1] = key
            end
        end
        if not d.best and order[1] then   -- nobody seen targeting you: the one who hurt you most
            d.best = order[1]
            Killed(d.best, d)
        end
        -- with: everyone else who hurt you (most first), then those only seen on you
        local with, seen = {}, { [d.best or ""] = true }
        for _, k in ipairs(order) do if not seen[k] then seen[k] = true; with[#with + 1] = k end end
        for _, k in ipairs(d.with) do if not seen[k] then seen[k] = true; with[#with + 1] = k end end
        d.with = with
    end
    local link = ns.DeathRecap and ns.DeathRecap.Link(d)   -- (click it: the last hits and each spell, Death.lua)
    if link and not (d.best and dmg) then Print("You died. " .. link) end
    if d.best then
        if dmg then Print("|cffaaaaaaDamage you took:|r " .. ns.DeathWords(d) .. "." .. (link and (" " .. link) or "")) end
        if ns.KOSGankDone then ns.Safe("standings", ns.KOSGankDone, d) end
    end
end
function ns.OnPlayerDead()
    local now, on = time(), {}
    for key, e in pairs(ns.nearby) do
        if e.targetingMe and now - e.targetingMe <= 15 then on[#on + 1] = { key = key, at = e.targetingMe } end
    end
    table.sort(on, function(a, b) if a.at ~= b.at then return a.at > b.at end return a.key < b.key end)
    local d = { t = now, with = {} }
    if on[1] and now - on[1].at <= 10 then d.best = on[1].key end
    for _, o in ipairs(on) do if o.key ~= d.best then d.with[#d.with + 1] = o.key end end
    ns.lastDeath = d
    if ns.DeathRecap then ns.Safe("death", ns.DeathRecap.Start, d) end
    if d.best then Killed(d.best, d) end
    MeterRead(d, DEATH_TRIES)
end
end

-- Newest first; old ones are dropped.
function ns.NearbyList()
    local list, now = {}, time()
    local kind = IsInInstance and select(2, IsInInstance())
    local out = kind ~= "pvp" and kind ~= "arena"   -- (out of the battleground: its players off the list)
    for key, e in pairs(ns.nearby) do
        if now - (e.last or 0) > NearbyKeep() or (e.example and now >= e.example) or (e.bg and out) then ns.nearby[key] = nil
        else list[#list + 1] = e end
    end
    table.sort(list, function(a, b) if a.last ~= b.last then return (a.last or 0) > (b.last or 0) end return a.key < b.key end)
    return list
end

-- How the Nearby list looks here: "show" (open world, or battlegrounds when allowed), "fade" (dungeons
-- and raids) or "hide" (where the settings say so).
-- in a battleground (or an arena): the battleground's own word first (as the enemy team list knows it), then the game's
function ns.InPvPZone()
    if ns.BG and ns.BG.Kind and ns.BG.Kind() ~= nil then return true end
    if not IsInInstance then return false end
    local inside, kind = IsInInstance()
    return (inside and (kind == "pvp" or kind == "arena")) and true or false
end
function ns.NearbyZoneMode()
    if ns.InPvPZone() then return db.nearbyNoBG == false and "show" or "hide" end
    if not IsInInstance then return "show" end
    local inside, kind = IsInInstance()
    if not inside then return "show" end
    if kind == "pvp" or kind == "arena" then return db.nearbyNoBG == false and "show" or "hide" end
    if kind == "raid" then return db.nearbyHideRaid and "hide" or "fade" end
    if kind == "party" or kind == "scenario" then return db.nearbyHideDungeon and "hide" or "fade" end
    return "fade"
end

-- Hidden in a battleground (or an arena), but its title bar kept (Settings > Enemies list: "…but keep its title
-- bar"): the bar with its buttons (the planner, the journal …), no rows – the enemy team list hangs under it.
function ns.NearbyBarOnly()
    if not (db and db.nearby) or not ns.InPvPZone() then return false end
    if db.nearbyNoBG ~= false then return db.nearbyBGBar == true end   -- (hidden there: its bar if kept)
    return ns.BGE ~= nil and ns.BGE.ListHere ~= nil and ns.BGE.ListHere()   -- (shown there: the team list has the rows)
end

-- Where enemies are noted (their KOS and WANTED cards, stealth, your kills): the open world, battlegrounds and arenas.
-- "Hide in battlegrounds" hides the list there (ns.NearbyZoneMode), not its warnings.
function ns.NearbyHere()
    if not (IsInInstance) then return true end
    local inside, kind = IsInInstance()
    if not inside then return true end
    return kind == "pvp" or kind == "arena"   -- (dungeons and raids: no enemy players there anyway)
end

-- Forever hides an enemy's spell in a fight (and maybe out of one). Then a stealth is told the other way: an instant
-- cast by a rogue, a druid or a night elf, and their nameplate (or your target) gone within a second, alive.
-- Not after a cast with a cast time (a hearthstone, a mount): its end is an instant "cast" too.
function ns.OnEnemyCastStart(unit)
    if type(unit) == "string" and (unit == "target" or unit:find("^nameplate%d+$")) then SF.start[unit] = GetTime() end
end

function SF.Maybe(unit)
    local started = SF.start[unit]
    SF.start[unit] = nil
    if started and GetTime() - started < SF.LONG then return end   -- the end of a cast with a cast time
    if Plain(UnitExists(unit)) ~= true or Plain(UnitIsPlayer(unit)) ~= true or not ns.IsHostilePlayer(unit) then return end
    local _, class = UnitClass(unit)
    local _, race = UnitRace(unit)
    class, race = Plain(class), Plain(race)
    local what = SF.CLASS[class] or (race == "NightElf" and "Shadowmeld") or nil
    if not what then return end
    if what == "Stealth" and Plain(UnitAffectingCombat(unit)) == true then what = "Vanish" end
    local key = (unit:find("^nameplate") and plateKeys[unit]) or NoteNearby(unit)
    -- a druid: Prowl only from Cat Form, seen on him – his nameplate goes and comes as he shifts, and a hidden cast
    -- then is the shift itself (a moonkin was taken for a Prowl)
    if class == "DRUID" and SF.Form(unit, key) ~= "Cat" then return end
    -- far off (over 30 yards): his nameplate may go only because he's out of its reach – no guess then
    local far = ns.UnitBeyond and ns.UnitBeyond(unit, SF.NEAR) == true or nil
    if key then SF.pend[unit] = { key = key, at = GetTime(), what = what, druid = class == "DRUID", far = far } end
end
-- a druid's form: the one WatchX saw him take, else read off his buffs now (out of a fight the game shows them)
function SF.Form(unit, key)
    local s = key and ns.stances and ns.stances[key]
    local forms = ns.DRUID_FORMS or {}
    if s and forms[s.st] == true then return s.st end
    local get = C_UnitAuras and C_UnitAuras.GetBuffDataByIndex
    if not get then return nil end
    for i = 1, 40 do
        local ok, a = pcall(get, unit, i)
        if not ok or type(a) ~= "table" then break end
        local f = forms[Plain(a.name) or ""] or forms[Plain(a.spellId) or 0]
        if type(f) == "string" then return f end
    end
    return nil
end

-- The nameplate (or the target) went: right after such a cast, alive = stealthed.
-- (A nameplate gone close by with no cast heard is no sign: one who takes a flight goes the same way – right by the
-- flight master, alive – and a floor or a wall takes one too. That guess was dropped: every card it gave was wrong.)

-- still = it's there all the same (you only changed target): nothing.
-- Still in sight after all? A nameplate that only flickered – on a zeppelin or a boat they go and come back under
-- another token – or they're your target, mouseover or focus, plain to see: not a stealth.
function SF.InSight(key)
    for u, k in pairs(plateKeys) do
        if k == key and Plain(UnitExists(u)) == true then return true end
    end
    for _, u in ipairs({ "target", "mouseover", "focus" }) do
        if Plain(UnitExists(u)) == true and Plain(UnitIsPlayer(u)) == true and PlayerKey(u) == key
            and (not UnitIsVisible or Plain(UnitIsVisible(u)) ~= false) then return true end
    end
    return false
end
SF.CONFIRM, SF.CONFIRM_DRUID = 0.4, 1.5   -- (a druid's nameplate is gone a while as he shifts)
SF.NEAR = 30   -- a guess only for one closer than this (yards): farther, a nameplate goes as they walk out of its reach
SF.shown = {}   -- key -> when its card came (not by a cast): back in sight right after, it goes again
function ns.StealthGone(unit, still)
    local p = SF.pend[unit]
    SF.pend[unit], SF.start[unit] = nil, nil
    if still or not p then return end
    -- (a guess – a nameplate gone right after a hidden cast: only a stealth cast or buff the game names counts,
    -- unless "Guess a stealth" is ticked)
    if not (db and db.stealthGuess == true) then return end
    if UnitIsDead and Plain(UnitIsDead(unit)) == true then return end
    if GetTime() - p.at > SF.GONE then return end
    if p.far then ns.cardSeen.far = (ns.cardSeen.far or 0) + 1 return end   -- (out of its reach, most likely)
    local key, what = p.key, p.what
    -- a moment later: still there (a flicker)? then not
    C_Timer.After(p.druid and SF.CONFIRM_DRUID or SF.CONFIRM, function()
        ns.Safe("stealth", function()
            if SF.InSight(key) then ns.cardSeen.flicker = (ns.cardSeen.flicker or 0) + 1 return end
            ns.cardSeen.stealthPlate = ns.cardSeen.stealthPlate + 1
            SF.shown[key] = GetTime()
            SF.Stealth(key, what, true)
        end)
    end)
end

-- Their Stealth, Prowl, Vanish or Shadowmeld itself – the buff on their nameplate (or your target), as the game tells
-- of it going on, or there as their nameplate comes (one you see in stealth, close by): no guess. Out of a fight the
-- game shows an enemy's buffs. Once in 30 s for one player (a druid's plate comes and goes as it shifts).
function ns.StealthAura(unit, spellID, name)
    local what = STEALTH_IDS[spellID or 0] or (type(name) == "string" and STEALTH_NAMES[name] and name) or nil
    if not what or not (db and db.nearby) or not ns.NearbyHere() then return end
    if Plain(UnitIsPlayer(unit)) ~= true or not ns.IsHostilePlayer(unit) then return end
    local key = NoteNearby(unit)
    if not key then return end
    local now = GetTime()
    if SF.buff[key] and now - SF.buff[key] < 30 then return end
    SF.buff[key] = now
    ns.cardSeen.stealthBuff = ns.cardSeen.stealthBuff + 1
    SF.Stealth(key, what, "buff")
end
-- their nameplate came: in stealth already? (a rogue, a druid or a night elf only – their buffs looked at once)
function ns.StealthScan(unit)
    local get = C_UnitAuras and C_UnitAuras.GetBuffDataByIndex
    if not get or not (db and db.nearby) or Plain(UnitIsPlayer(unit)) ~= true or not ns.NearbyHere() then return end
    if not ns.IsHostilePlayer(unit) then return end   -- (a friendly rogue's buffs: not read)
    local _, class = UnitClass(unit)
    local _, race = UnitRace(unit)
    if not (SF.CLASS[Plain(class) or ""] or Plain(race) == "NightElf") then return end
    for i = 1, 40 do
        local ok, a = pcall(get, unit, i)
        if not ok or type(a) ~= "table" then break end
        local id, name = Plain(a.spellId), Plain(a.name)
        if STEALTH_IDS[id or 0] or STEALTH_NAMES[name or ""] then ns.StealthAura(unit, id, name) return end
    end
end

local function OnStealthCast(unit, spellID, castGUID)
    if not (db.nearby and type(unit) == "string") then return end
    if not (unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate%d+$")) then return end
    if not ns.NearbyHere() then return end   -- (after the unit: every unit's casts come here)
    spellID = Plain(spellID)
    if type(spellID) ~= "number" then
        -- the cast's GUID has the spell in it too ("Cast-3-4170-0-7-1784-000…"), when that one isn't hidden
        local g = Plain(castGUID)
        spellID = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
    end
    if type(spellID) ~= "number" then
        ns.cardSeen.hidden = ns.cardSeen.hidden + 1
        if db.stealthGuess == true and (unit == "target" or unit:find("^nameplate%d+$")) then SF.Maybe(unit) end   -- (only the guess uses it)
        return
    end
    SF.start[unit] = nil
    local what = STEALTH_IDS[spellID]
    if not what then
        local nameOf = (C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(spellID)))
            or (GetSpellInfo and Plain((GetSpellInfo(spellID))))
        if not (type(nameOf) == "string" and STEALTH_NAMES[nameOf]) then return end
        what = nameOf
    end
    local key
    if Plain(UnitExists(unit)) == true and Plain(UnitIsPlayer(unit)) == true then
        if not ns.IsHostilePlayer(unit) then return end
        key = NoteNearby(unit)
    else
        local gone = gonePlates[unit]
        if gone and GetTime() - gone.at <= SF.GONE_WINDOW then key = gone.key end
    end
    if key then SF.Stealth(key, what) end
end

function SF.Stealth(key, what, byPlate)
    local e = key and ns.nearby[key]
    if not e then return end
    local now = time()
    e.stealth, e.stealthHow = now, what
    if lastStealth[key] and now - lastStealth[key] < 5 then return end   -- one cast fires on every token
    lastStealth[key] = now
    ns.cardSeen.stealth = ns.cardSeen.stealth + 1
    Log("stealth", e.name, what, byPlate == "buff" and "(its buff seen)" or byPlate and "(nameplate gone after a hidden cast)" or "")
    local info = ((e.level and e.level > 0) and (e.level .. " ") or "") .. (e.class and (e.class:sub(1, 1) .. e.class:sub(2):lower()) or "")
    Print("|cffc080ffStealth!|r " .. e.name .. (info ~= "" and (" (" .. info .. ")") or "")
        .. " used " .. what .. ".")
    if db.stealthWarn ~= false then
        if ns.MyLog then ns.Safe("me", ns.MyLog, "card-stealth", key, what) end
        if ns.AlertSound then ns.Safe("stealth sound", ns.AlertSound, "stealth") end
        if ns.ShowStealthToast then ns.Safe("stealth card", ns.ShowStealthToast, e) end
    end
    if ns.ShareSpot then ns.Safe("share", ns.ShareSpot, e, "stealth", what) end
    Refresh()
end

-- Sapped: a rogue in stealth right by you – the game never showed him (no nameplate while stealthed, and on Forever no
-- combat log), so no stealth cast was seen; the Sap on you is the first word of him. The game says who when it has a
-- unit for him (rare: he's stealthed): then his card. Else a card of its own, and in chat the rogues seen lately.
ns.SAP_IDS = { [6770] = true, [2070] = true, [11297] = true }
function SF.Sapped(src)
    if not (db and db.nearby) or not ns.NearbyHere() then return end
    local now = time()
    if SF.sappedAt and now - SF.sappedAt < 5 then return end   -- (one Sap, every way the game tells of it)
    SF.sappedAt = now
    ns.cardSeen.sapped = (ns.cardSeen.sapped or 0) + 1
    if type(src) == "string" and Plain(UnitExists(src)) == true and Plain(UnitIsPlayer(src)) == true and ns.IsHostilePlayer(src) then
        local key = NoteNearby(src)
        if key then lastStealth[key] = nil; SF.Stealth(key, "Sap") return end
    end
    local seen = {}
    for _, e in pairs(ns.nearby) do
        if e.class == "ROGUE" and now - (e.last or 0) <= 300 then seen[#seen + 1] = e end
    end
    table.sort(seen, function(a, b) return (a.last or 0) > (b.last or 0) end)
    local names = {}
    for i = 1, math.min(3, #seen) do
        local m = math.floor((now - seen[i].last) / 60)
        names[#names + 1] = seen[i].name .. " " .. (m < 1 and "just now" or (m .. " min ago"))
    end
    Log("stealth", "sapped", #names > 0 and table.concat(names, ", ") or "no rogue seen lately")
    Print("|cffc080ffSapped!|r A rogue in stealth is right by you and will open on you when the Sap breaks"
        .. (#names > 0 and (". Rogues seen lately: " .. table.concat(names, ", ")) or "") .. ".")
    if db.stealthWarn ~= false then
        if ns.AlertSound then ns.Safe("stealth sound", ns.AlertSound, "stealth") end
        if ns.ShowStealthToast then
            ns.Safe("stealth card", ns.ShowStealthToast, { name = "A rogue in stealth, right by you", class = "ROGUE", noclick = true }, "sapped")
        end
    end
    Refresh()
end
ns.OnSapped = SF.Sapped

-- ---------------------------------------------------------------- healers (for the nameplate icons)
-- Only proof counts, never "he cast a heal" (a Ret paladin or a Feral druid heals himself too):
--   * friendly players: their talents, read by inspecting them (like Leatrix Plus's ID card on Forever: the
--     three trees side by side in one trait tree, told apart by the gaps between the columns), or their group role.
--   * enemy players can't be inspected (WoW never lets you inspect the other faction), so: a cast of a spell only
--     a healing talent gives (Riptide, Wild Growth, Prayer of Mending, Holy Shock ...), or a healer's form.
--     A spell or form only a damage talent gives (Shadowform, Moonkin Form, Lava Burst ...) proves the opposite.
-- Spells are matched by name, so every rank counts. Final talents on Forever from ForeverAuras' catalog
-- (talentsforever.com). Kept for 30 days in db.roles, for friends and enemies alike.
local HEALER_TALENT_IDS = {
    401859, 10060, 724, 34861, 47540,   -- priest: Prayer of Mending, Power Infusion, Lightwell, Circle of Healing, Penance
    408521, 16190, 974,                 -- shaman: Riptide, Mana Tide Totem, Earth Shield
    408120, 18562, 33891,               -- druid: Wild Growth, Swiftmend, Tree of Life
    20473, 53563 }                      -- paladin: Holy Shock, Beacon of Light
local DAMAGE_TALENT_IDS = {
    15473, 15407, 15286, 15487,         -- priest: Shadowform, Mind Flay, Vampiric Embrace, Silence
    408490, 16166, 17364, 425336,       -- shaman: Lava Burst, Elemental Mastery, Stormstrike, Rage of the Farseer
    24858, 5570, 16979, 417141,         -- druid: Moonkin Form, Insect Swarm, Feral Charge, Berserk
    20375, 20066, 20925 }               -- paladin: Seal of Command, Repentance, Holy Shield
-- The talent trees, left to right, that make a healer.
local HEALER_TREES = { PRIEST = { [1] = true, [2] = true }, PALADIN = { [1] = true }, SHAMAN = { [3] = true },
    DRUID = { [3] = true } }
local ROLE_DAYS, ROLE_MAX, REINSPECT = 30, 3000, 24 * 3600
ns.roles = {}              -- "plate:nameplateN" -> role, for players whose name is hidden (battlegrounds)
local roleSpells = nil

local SpellName
do
    local known = {}   -- spell id -> its name: asked of the game once (a battleground asks for the same few all the time)
    function SpellName(id)
        local key = Plain(id)
        local n = key ~= nil and known[key]
        if n then return n end
        n = C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(id))
        if type(n) ~= "string" and GetSpellInfo then n = Plain((GetSpellInfo(id))) end
        if type(n) ~= "string" then return nil end
        if key ~= nil then known[key] = n end
        return n
    end
end
ns.SpellName = SpellName

local function RoleOfSpell(spellID)   -- "healer", "dps" or nil, and the spell's name
    if not roleSpells then
        roleSpells = {}
        for _, id in ipairs(HEALER_TALENT_IDS) do local n = SpellName(id); if n then roleSpells[n] = "healer" end end
        for _, id in ipairs(DAMAGE_TALENT_IDS) do local n = SpellName(id); if n then roleSpells[n] = "dps" end end
    end
    local n = SpellName(spellID)
    return n and roleSpells[n], n
end

local function RoleStore()
    db.roles = type(db.roles) == "table" and db.roles or {}
    return db.roles
end

local function PruneRoles(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    if n <= ROLE_MAX then return end   -- counted first: no garbage for every new player
    local list = {}
    for k, r in pairs(t) do list[#list + 1] = { k, r.at or 0 } end
    table.sort(list, function(a, b) return a[2] < b[2] end)
    for i = 1, #list - ROLE_MAX + 200 do t[list[i][1]] = nil end
end

-- Remember what a player is. key = "First-Last" (or nil when the name is hidden; then the plate holds it).
local function SetRole(key, unit, role, how)
    local old
    if key then
        local t = RoleStore()
        old = t[key]
        if old and old.role == role then old.at, old.how = time(), how return end   -- the same again: just fresher
        t[key] = { role = role, how = how, at = time() }
        if not old then PruneRoles(t) end
    elseif type(unit) == "string" and unit:find("^nameplate%d+$") then
        old = ns.roles["plate:" .. unit]
        ns.roles["plate:" .. unit] = { role = role, how = how, at = time() }
    else
        return
    end
    if old and old.role == role then return end
    Log("role", key or unit, role, how)
    if ns.PlatesSoon then ns.PlatesSoon() end
end
ns.SetRole = SetRole   -- (the battleground's scoreboard, above)

local function KnownUnit(unit)
    return type(unit) == "string" and (unit == "target" or unit == "focus" or unit == "mouseover"
        or unit:find("^nameplate%d+$") or unit:find("^party%d$") or unit:find("^raid%d+$"))
end

local function OnRoleCast(unit, spellID)
    if not KnownUnit(unit) then return end
    spellID = Plain(spellID)
    if type(spellID) ~= "number" or Plain(UnitIsPlayer(unit)) ~= true then return end
    local role, name = RoleOfSpell(spellID)
    if role then SetRole((PlayerKey(unit)), unit, role, name) end
end

-- A buff the game says came on a player (its news has names and numbers even in a fight, an enemy's too). In a
-- battleground the scoreboard hides who heals until it ends, so this is how a healer is known there before that.
-- The one who gave it, when the game says who: a healer for a buff only a healing talent gives (Riptide, Earth
-- Shield, Power Infusion, Inspiration ...), not one for a damage talent's. A buff only its own caster ever has (a form,
-- a healing talent's proc) says it of the one it's on, even when the game won't say who gave it.
ns.ROLE_SELF = { [33891] = "healer", [31834] = "healer", [33151] = "healer", [53390] = "healer", [54149] = "healer",
    [20216] = "healer", [31842] = "healer",   -- Tree of Life, Light's Grace, Surge of Light, Tidal Waves, Infusion of Light, Divine Favor, Divine Illumination
    [15473] = "dps", [24858] = "dps", [16166] = "dps", [417141] = "dps", [20925] = "dps" }   -- Shadowform, Moonkin Form, Elemental Mastery, Berserk, Holy Shield
ns.ROLE_GIVEN = { 15359, 16237, 29203 }   -- Inspiration, Ancestral Fortitude, Healing Way: on the one healed
ns.ROLE_PARTY = { [34123] = true }        -- (the Tree of Life the druid's party gets: not the form, so not theirs)
-- What the game let WatchX read of enemies' buffs here (/wx plates check; the log once each way, and which healer
-- buffs the game never hides): in a battleground it can hide them all, the healer + then waits for the scoreboard
function ns.RoleSeen(hidden)
    local s = ns.roleSeen
    if not s then s = { open = 0, hidden = 0 }; ns.roleSeen = s end
    local k = hidden and "hidden" or "open"
    local kind = IsInInstance and select(2, IsInInstance())
    if s[k] == 0 and (kind == "pvp" or kind == "arena") then
        local never = {}
        local S = C_Secrets
        if S and type(S.GetSpellAuraSecrecy) == "function" then
            local ids = {}
            for id in pairs(ns.ROLE_SELF) do ids[#ids + 1] = id end
            for _, id in ipairs(ns.ROLE_GIVEN) do ids[#ids + 1] = id end
            table.sort(ids)
            for _, id in ipairs(ids) do
                local ok, v = pcall(S.GetSpellAuraSecrecy, id)
                if ok and Plain(v) == 0 then never[#never + 1] = tostring(SpellName(id) or id) end
            end
        end
        Log("roles", "enemy buffs " .. k .. " here", "never hidden: " .. (#never > 0 and table.concat(never, ", ") or "none"))
        -- (the big cooldowns on their nameplates the same way: Divine Shield, Ice Block, Blessing of Protection,
        -- Freedom, Evasion, Cloak of Shadows, Pain Suppression, Barkskin, Shield Wall, Deterrence, Innervate)
        local big = {}
        if S and type(S.GetSpellAuraSecrecy) == "function" then
            for _, id in ipairs({ 642, 45438, 10278, 1044, 26669, 31224, 33206, 22812, 871, 19263, 29166 }) do
                local ok, v = pcall(S.GetSpellAuraSecrecy, id)
                if ok and Plain(v) == 0 then big[#big + 1] = tostring(SpellName(id) or id) end
            end
        end
        Log("roles", "big cooldowns never hidden: " .. (#big > 0 and table.concat(big, ", ") or "none"))
    end
    s[k] = s[k] + 1
end
function ns.RolesFromAuras(unit, info)
    if type(info) ~= "table" or not db or db.plateHealer == false then return end
    local added = Plain(info.addedAuras)
    if added == nil and info.addedAuras ~= nil then ns.RoleSeen(true) return end   -- (the lot hidden)
    if type(added) ~= "table" or #added == 0 then return end
    local R = ns.roleAuras
    if not R then
        R = {}
        for id, role in pairs(ns.ROLE_SELF) do local n = SpellName(id); if n then R[n] = { role, true } end end
        for _, id in ipairs(ns.ROLE_GIVEN) do local n = SpellName(id); if n and not R[n] then R[n] = { "healer" } end end
        ns.roleAuras = R
    end
    for _, a in ipairs(added) do
        if type(a) == "table" then ns.RoleSeen(a.spellId ~= nil and Plain(a.spellId) == nil) end
        if type(a) == "table" and Plain(a.isHelpful) ~= false then
            local name, id = Plain(a.name), Plain(a.spellId)
            local r = type(name) == "string" and R[name]
            local role, own = r and r[1], r and r[2]
            if not r and type(id) == "number" then role, name = RoleOfSpell(id) end
            if role and not ns.ROLE_PARTY[id or 0] then
                local src = Plain(a.sourceUnit)
                local who = own and unit or nil
                if type(src) == "string" and (src == unit or KnownUnit(src)) then who = src end
                if who and Plain(UnitIsPlayer(who)) == true and Plain(UnitIsUnit(who, "player")) ~= true then
                    SetRole((PlayerKey(who)), who, role, name)
                end
            end
        end
    end
end

-- Potions and warrior stances on enemy players: seen from their casts (a potion is a spell when it's drunk, so is a
-- stance change), and out of combat from a warrior's stance buff. Kept on the player's Nearby entry: e.potions =
-- { [spell] = { label, spell, untilT, dur } } while they last, e.stance = "Battle" / "Defensive" / "Berserker".
do   -- (its own block: the main chunk is at Lua's 200-locals limit)
    -- spell name -> what to call it, how long it lasts (s)
    local POTIONS = {
        ["Free Action"] = { "Free Action", 30 }, ["Living Free Action"] = { "Living Action", 5 },
        ["Invulnerability"] = { "Invulnerability", 6 }, ["Restoration"] = { "Restorative", 10 },
        ["Speed"] = { "Swiftness", 15 }, ["Mighty Rage"] = { "Mighty Rage", 20 }, ["Great Rage"] = { "Great Rage", 20 },
        ["Rage"] = { "Rage", 20 }, ["Healing Potion"] = { "Healing Potion", 5 }, ["Restore Mana"] = { "Mana Potion", 5 },
        ["Purification"] = { "Purification", 5 }, ["Magic Resistance"] = { "Magic Resistance", 180 },
        ["Lesser Invisibility"] = { "Lesser Invisibility", 15 }, ["Invisibility"] = { "Invisibility", 18 },
        ["Fire Protection"] = { "Fire Protection", 60 }, ["Frost Protection"] = { "Frost Protection", 60 },
        ["Nature Protection"] = { "Nature Protection", 60 }, ["Shadow Protection"] = { "Shadow Protection", 60 },
        ["Arcane Protection"] = { "Arcane Protection", 60 },
    }
    ns.POTIONS = POTIONS
    ns.POTION_LABELS = {}   -- (the names you can put in the order: Settings > Nameplates)
    for _, v in pairs(POTIONS) do ns.POTION_LABELS[#ns.POTION_LABELS + 1] = v[1] end
    table.sort(ns.POTION_LABELS)
    local POTION_IDS = { [6615] = "Free Action", [24364] = "Living Free Action", [3169] = "Invulnerability",
        [11359] = "Restoration", [2379] = "Speed", [17528] = "Mighty Rage",
        [3680] = "Lesser Invisibility", [11392] = "Invisibility", [11364] = "Magic Resistance",   -- (its buff: "Resistance")
        [7230] = "Fire Protection", [7233] = "Fire Protection", [17543] = "Fire Protection",
        [7239] = "Frost Protection", [17544] = "Frost Protection",
        [7251] = "Nature Protection", [7254] = "Nature Protection", [17546] = "Nature Protection",
        [7235] = "Shadow Protection", [7242] = "Shadow Protection", [17548] = "Shadow Protection", [17549] = "Arcane Protection" }
    ns.POTION_IDS = POTION_IDS
    local STANCES = { ["Battle Stance"] = "Battle", ["Defensive Stance"] = "Defensive", ["Berserker Stance"] = "Berserker" }
    -- abilities only one stance allows: using one says which stance they're in
    local STANCE_OF = { Overpower = "Battle", Charge = "Battle", ["Mocking Blow"] = "Battle", Retaliation = "Battle",
        ["Thunder Clap"] = "Battle", ["Sweeping Strikes"] = "Battle",
        ["Shield Wall"] = "Defensive", ["Shield Block"] = "Defensive", Disarm = "Defensive", Revenge = "Defensive",
        Taunt = "Defensive",
        Intercept = "Berserker", Whirlwind = "Berserker", ["Berserker Rage"] = "Berserker", Pummel = "Berserker",
        Recklessness = "Berserker" }
    ns.STANCE_SPELLS = { Battle = 2457, Defensive = 71, Berserker = 2458 }
    -- buffs a warrior can only give himself in one stance (by name and spell ID)
    ns.STANCE_BUFFS = { ["Shield Block"] = "Defensive", ["Shield Wall"] = "Defensive", Retaliation = "Battle",
        ["Sweeping Strikes"] = "Battle", ["Berserker Rage"] = "Berserker", Recklessness = "Berserker",
        [2565] = "Defensive", [871] = "Defensive", [20230] = "Battle", [12292] = "Battle", [18499] = "Berserker", [1719] = "Berserker" }
    ns.STANCE_ICONS = { Battle = "Interface\\Icons\\Ability_Warrior_OffensiveStance",
        Defensive = "Interface\\Icons\\Ability_Warrior_DefensiveStance", Berserker = "Interface\\Icons\\Ability_Racial_Avatar",
        Cat = "Interface\\Icons\\Ability_Druid_CatForm", Bear = "Interface\\Icons\\Ability_Racial_BearForm",
        Travel = "Interface\\Icons\\Ability_Druid_TravelForm", Aquatic = "Interface\\Icons\\Ability_Druid_AquaticForm",
        Moonkin = "Interface\\Icons\\Spell_Nature_ForceOfNature", Tree = "Interface\\Icons\\Ability_Druid_TreeofLife" }
    -- a druid's forms (by name and spell ID): on his nameplate like a warrior's stance (kept in the same place)
    ns.DRUID_FORMS = { ["Cat Form"] = "Cat", ["Bear Form"] = "Bear", ["Dire Bear Form"] = "Bear", ["Travel Form"] = "Travel",
        ["Aquatic Form"] = "Aquatic", ["Moonkin Form"] = "Moonkin", ["Tree of Life"] = "Tree",
        [768] = "Cat", [5487] = "Bear", [9634] = "Bear", [783] = "Travel", [1066] = "Aquatic", [24858] = "Moonkin", [33891] = "Tree",
        Cat = true, Bear = true, Travel = true, Aquatic = true, Moonkin = true, Tree = true }   -- (and: is this one a form)
    -- in the Enemies list
    ns.STANCE_TAGS = { Battle = "BATTLE", Defensive = "DEF", Berserker = "BERS", Cat = "CAT", Bear = "BEAR", Travel = "TRAVEL",
        Aquatic = "AQUA", Moonkin = "MOONKIN", Tree = "TREE" }
    -- what a debuff he put on someone is called, when it isn't his ability's own name (Charge Stun: his Charge …)
    ns.DEBUFF_OF = { ["Charge Stun"] = "Charge", ["Intercept Stun"] = "Intercept", ["Counterspell - Silenced"] = "Counterspell",
        ["Feral Charge Effect"] = "Feral Charge", ["Freezing Trap Effect"] = "Freezing Trap", ["Frost Trap Aura"] = "Frost Trap",
        ["Shield Bash - Silenced"] = "Shield Bash", ["Kick - Silenced"] = "Kick", ["Improved Concussive Shot"] = "Concussive Shot" }
    -- buffs others can give (a paladin's Blessing of Protection, a priest's Power Infusion): his cooldown only when he
    -- gave it himself
    ns.GIVEN_BUFFS = { ["Blessing of Protection"] = true, ["Blessing of Freedom"] = true, ["Power Infusion"] = true,
        Innervate = true, ["Fear Ward"] = true, ["Blessing of Sacrifice"] = true }
    -- a warrior (or, given a class, one of that: "DRUID")
    local function IsWarrior(unit, class)
        local _, c = UnitClass(unit)
        return Plain(c) == (class or "WARRIOR")
    end
    -- Cooldowns they use (Settings > Nameplates): how long until each is back – WatchX's own numbers for the PvP ones
    -- (classic's, without talents), else the game's base cooldown for that spell. Only those at least db.cdMin seconds.
    -- (On ns, not locals: this chunk is at Lua's 200-locals limit.)
    ns.COOLDOWNS = {
        -- warrior
        ["Pummel"] = 10, ["Shield Bash"] = 12, ["Intimidating Shout"] = 180, ["Berserker Rage"] = 30,
        ["Recklessness"] = 1800, ["Shield Wall"] = 1800, ["Retaliation"] = 1800, ["Death Wish"] = 180, ["Charge"] = 15,
        ["Intercept"] = 30, ["Disarm"] = 60, ["Concussion Blow"] = 45, ["Bloodrage"] = 60, ["Last Stand"] = 600,
        ["Sweeping Strikes"] = 30,
        -- rogue
        ["Kick"] = 10, ["Gouge"] = 10, ["Blind"] = 300, ["Vanish"] = 300, ["Evasion"] = 300, ["Sprint"] = 300,
        ["Kidney Shot"] = 20, ["Cold Blood"] = 180, ["Preparation"] = 600, ["Adrenaline Rush"] = 300,
        ["Blade Flurry"] = 120, ["Premeditation"] = 120, ["Distract"] = 30, ["Ghostly Strike"] = 20,
        -- mage
        ["Counterspell"] = 30, ["Blink"] = 15, ["Frost Nova"] = 25, ["Ice Block"] = 300, ["Cold Snap"] = 600,
        ["Presence of Mind"] = 180, ["Arcane Power"] = 180, ["Combustion"] = 180, ["Ice Barrier"] = 30,
        ["Evocation"] = 480, ["Fire Ward"] = 30, ["Frost Ward"] = 30, ["Cone of Cold"] = 10, ["Blast Wave"] = 45,
        -- priest
        ["Psychic Scream"] = 30, ["Silence"] = 45, ["Fear Ward"] = 30, ["Power Infusion"] = 180, ["Inner Focus"] = 180,
        ["Desperate Prayer"] = 600, ["Fade"] = 30,
        -- warlock
        ["Death Coil"] = 120, ["Howl of Terror"] = 40, ["Spell Lock"] = 24, ["Amplify Curse"] = 180, ["Shadowburn"] = 15,
        ["Conflagrate"] = 10, ["Fel Domination"] = 900,
        -- hunter
        ["Scatter Shot"] = 30, ["Wyvern Sting"] = 120, ["Freezing Trap"] = 15, ["Frost Trap"] = 15, ["Deterrence"] = 300,
        ["Feign Death"] = 30, ["Intimidation"] = 60, ["Bestial Wrath"] = 120, ["Rapid Fire"] = 300,
        ["Concussive Shot"] = 12,
        -- druid
        ["Bash"] = 60, ["Feral Charge"] = 15, ["Nature's Swiftness"] = 180, ["Innervate"] = 360, ["Barkskin"] = 60,
        ["Frenzied Regeneration"] = 180, ["Dash"] = 300, ["Swiftmend"] = 15,
        -- paladin
        ["Hammer of Justice"] = 60, ["Blessing of Protection"] = 300, ["Divine Shield"] = 300, ["Divine Protection"] = 300,
        ["Lay on Hands"] = 3600, ["Repentance"] = 60, ["Divine Favor"] = 120, ["Blessing of Freedom"] = 20,
        -- shaman
        ["Grounding Totem"] = 15, ["Mana Tide Totem"] = 300, ["Elemental Mastery"] = 180, ["Earthbind Totem"] = 15,
        ["Reincarnation"] = 3600,
        -- racials and the PvP trinket
        ["Will of the Forsaken"] = 120, ["Escape Artist"] = 60, ["Stoneform"] = 180, ["War Stomp"] = 120,
        ["Berserking"] = 180, ["Perception"] = 180, ["Blood Fury"] = 120, ["Shadowmeld"] = 10,
        ["PvP Trinket"] = 300, ["Immune Charm/Fear/Stun"] = 300, ["Immune Charm/Fear/Polymorph"] = 300,
        ["Immune Fear/Polymorph/Snare"] = 300, ["Immune Fear/Polymorph/Stun"] = 300, ["Immune Root/Snare/Stun"] = 300,
        ["Immune Charm/Fear/Snare"] = 300,
    }
    local baseCd = {}   -- spell id -> the game's own cooldown for it (or false: none) – it doesn't change
    function ns.CooldownOf(spellID, name)
        local own = ns.EnemyCdTime and ns.EnemyCdTime(name)   -- (your own time for it: Settings > Enemy cooldowns)
        if own then return own end
        local cd = ns.COOLDOWNS[name]
        if not cd then
            local key = Plain(spellID)
            if key ~= nil then cd = baseCd[key] end
            if cd == nil then
                local get = (C_Spell and C_Spell.GetSpellBaseCooldown) or GetSpellBaseCooldown
                local ok, ms = false, nil
                if get then ok, ms = pcall(get, spellID) end
                ms = ok and tonumber(Plain(ms))
                cd = ms and ms > 0 and ms / 1000 or false
                if ok and key ~= nil then baseCd[key] = cd end
            end
            cd = cd or nil
        end
        if not cd then return nil end
        return cd >= math.max(1, tonumber(db.cdMin) or 10) and cd or nil
    end
    -- A spell an enemy cast – or (aura: its AuraData) a buff that just came on him, from the game's news of his buffs:
    -- in a fight Forever hides his casts but not that news (seen in game), so potions and cooldowns that give a buff
    -- are seen in a fight too. With the Enemies list off or hidden here (a battleground) they're kept for his
    -- nameplate only (ns.plateOnly – no cards, no history).
    -- kind: "cast" (nil), "buff" (the news of one coming on him), "scan" (on him when his nameplate came), "debuff" (one
    -- he put on you or your group – unit is then him, its source). Counted per kind: /wx cards says what covers what.
    function ns.OnEnemyTrick(unit, spellID, aura, kind)
        if type(unit) ~= "string" then return end
        if not (unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate%d+$")) then return end
        if not aura then   -- a warrior's stance, a druid's form: friend or foe, with the list or without (their plates)
            local id = Plain(spellID)
            local nm = type(id) == "number" and (POTION_IDS[id] or SpellName(id)) or nil
            local st = type(nm) == "string" and (STANCES[nm] or STANCE_OF[nm]) or nil
            local player = Plain(UnitIsPlayer(unit)) == true
            if st and player and IsWarrior(unit) then ns.NoteStance(unit, st) end
            local form = type(nm) == "string" and ns.DRUID_FORMS[nm] or nil
            if form and player and IsWarrior(unit, "DRUID") then ns.NoteStance(unit, form) end
        end
        spellID = Plain(spellID)
        if type(spellID) ~= "number" then return end
        -- (a cast, no aura with it: only an enemy player's matters from here on – every mob's and friend's cast comes
        -- this way, out before the look-ups. With an aura the test is further down, after PlateBox.Learn.)
        if not aura and (Plain(UnitIsPlayer(unit)) ~= true or not ns.IsHostilePlayer(unit)) then return end
        local name = POTION_IDS[spellID] or SpellName(spellID)
        if type(name) ~= "string" then return end
        if kind == "debuff" then name = ns.DEBUFF_OF[name] or name end
        local pot = kind ~= "debuff" and POTIONS[name] or nil
        local st = (not aura or kind == "debuff") and (STANCES[name] or STANCE_OF[name]) or nil   -- (his own doing: his stance)
        if not pot and kind ~= "debuff" and type(db.customPotions) == "table" and next(db.customPotions) then   -- one you added yourself
            local low = name:lower()
            for _, c in ipairs(db.customPotions) do
                if c.id == spellID or (type(c.spell) == "string" and c.spell:lower() == low) then
                    pot = { c.label, tonumber(c.secs) or 30 } break
                end
            end
        end
        local cdSecs = not pot and (db.plateCooldowns ~= false or db.enemyCds ~= false) and ns.CooldownOf(spellID, name) or nil
        -- a buff on him you want on his nameplate (Blessing of Freedom …): his, whoever gave it – while it lasts
        local buff = aura and kind ~= "debuff" and Plain(aura.isHelpful) ~= false and ns.PlateBuffWanted
            and ns.PlateBuffWanted(name) or false
        if buff and ns.PlateBox then ns.PlateBox.Learn(name, spellID) end   -- (its number kept, for battlegrounds)
        if cdSecs and aura and kind ~= "debuff" and ns.GIVEN_BUFFS[name] then   -- (a Blessing of Protection on him: his only if he gave it)
            local src = Plain(aura.sourceUnit)
            if not (type(src) == "string" and Plain(UnitIsUnit(src, unit)) == true) then cdSecs = nil end
        end
        if not (pot or st or cdSecs or buff) then return end
        if Plain(UnitIsPlayer(unit)) ~= true or not ns.IsHostilePlayer(unit) then return end
        if st and not IsWarrior(unit) then st = nil end   -- (Charge, Taunt … of a druid's: no stance)
        if not (pot or st or cdSecs or buff) then return end
        local e
        if db.nearby and ns.NearbyHere() then
            local key = NoteNearby(unit)
            e = key and ns.nearby[key]
        else   -- (no Enemies list here: kept for his nameplate only)
            local key, display = PlayerKey(unit)
            if key then
                ns.plateOnly = ns.plateOnly or {}
                e = ns.plateOnly[key] or { key = key, name = display or key }
                e.class = ns.ClassOf(unit, key) or e.class
                ns.plateOnly[key] = e
            end
        end
        if not e then return end
        -- when he used it: now – or, an aura, when it came on (its time run back: one seen on him when his plate came)
        local now = GetTime()
        local ax, ad = aura and tonumber(Plain(aura.expirationTime)), aura and tonumber(Plain(aura.duration))
        local timed = ax and ad and ax > now and ad > 0
        local start = timed and (ax - ad) or now
        if aura and not timed and (pot or cdSecs) and kind == "scan" then   -- (/wx cards: its time hidden – when he used it, a guess)
            ns.cardSeen.auraNoTime = (ns.cardSeen.auraNoTime or 0) + 1
        end
        local seen, newPot = false, nil
        if pot then
            e.potions = e.potions or {}   -- (several at once: Free Action and Swiftness …, one each)
            for id, q in pairs(e.potions) do if q.untilT <= now then e.potions[id] = nil end end
            local old = e.potions[spellID]
            if not (old and math.abs((old.untilT - old.dur) - start) < 2) then   -- (one cast, every token, every way)
                local untilT, dur = start + pot[2], pot[2]
                if timed then untilT, dur = ax, ad end   -- (the buff's own time)
                if untilT > now then
                    local p = { label = pot[1], spell = spellID, untilT = untilT, dur = dur }
                    e.potions[spellID], e.potion = p, p   -- (e.potion: the latest)
                    Log("potion", e.name, pot[1])
                    if ns.OnEnemyPotion then ns.Safe("potion sound", ns.OnEnemyPotion, e, p) end
                    seen, newPot = true, p
                end
            end
        end
        if st then ns.NoteStance(unit, st, kind or "cast") end
        if buff then
            e.buffs = e.buffs or {}
            for k, q in pairs(e.buffs) do if q.untilT <= now then e.buffs[k] = nil end end
            local secs = ns.PlateLayout and ns.PlateLayout.Secs(name) or 10
            local untilT, dur = now + secs, secs
            if timed then untilT, dur = ax, ad end   -- (the buff's own time)
            local inst = Plain(aura.auraInstanceID)
            local old = e.buffs[name]
            if untilT > now and not (old and old.inst == inst and math.abs(old.untilT - untilT) < 1) then
                local q = { label = name, spell = spellID, untilT = untilT, dur = dur, inst = inst }
                e.buffs[name] = q
                Log("buff", e.name, name)
                if ns.PlateLayout then ns.PlateLayout.Seen(q) end
                seen = true
            end
        end
        if cdSecs then   -- a cooldown: until it's back (by name: each rank of it is one)
            e.cds = e.cds or {}
            for k, q in pairs(e.cds) do if q.untilT <= now then e.cds[k] = nil end end
            local old = e.cds[name]
            if not (old and math.abs((old.at or 0) - start) < 2) and start + cdSecs > now then   -- (one use, every token, every way)
                local c = { label = name, spell = spellID, untilT = start + cdSecs, dur = cdSecs, at = start }
                e.cds[name], e.cdLatest = c, c
                Log("cooldown", e.name, name)
                seen = true
            end
        end
        if seen then   -- (/wx cards: how they're seen)
            local by = ns.cardSeen.tricksBy or {}
            ns.cardSeen.tricksBy = by
            by[kind or "cast"] = (by[kind or "cast"] or 0) + 1
        end
        if seen and ns.OnEnemyTrickSeen then ns.OnEnemyTrickSeen(unit, e, newPot) end   -- (news only: every token brings each one)
    end
    -- A warrior's stance, kept by player (friend or foe – ns.stances[key] = { st, at, how }), and on his Enemies list
    -- entry. A new one: his nameplate shows it at once (quiet: the plate is being drawn already). True: it changed.
    -- st nil: none (a druid back in caster form). inst: the aura's instance (its going is news of the form ending).
    function ns.NoteStance(unit, st, how, quiet, inst)
        local key = PlayerKey(unit)
        if not key then return false end
        ns.stances = ns.stances or {}
        local old = ns.stances[key]
        if st and old and old.st == st then old.at, old.how, old.inst = time(), how or "cast", inst   -- (the same one: no new table)
        else ns.stances[key] = st and { st = st, at = time(), how = how or "cast", inst = inst } or nil end
        local e = ns.nearby[key]
        if e then e.stance, e.stanceAt = st, time() end
        local changed = (old and old.st) ~= st
        if changed and not quiet and ns.UpdatePlateUnit and unit:find("^nameplate%d+$") then
            ns.Safe("nameplate icons", ns.UpdatePlateUnit, unit)
        end
        if changed and e and ns.RefreshUI then ns.RefreshUI() end
        return changed
    end
    -- On Forever a warrior's stance is a hidden buff: the game leaves it out when an addon reads his buffs, but its news
    -- of what came says it – "+Battle Stance (2457)" when he changes (seen with /wx stance watch). Returns the stance
    -- and whether it changed.
    function ns.StanceFromAuras(unit, info)
        if type(info) ~= "table" or type(unit) ~= "string" then return nil end
        local changed = false
        local gone = Plain(info.removedAuraInstanceIDs)   -- (a druid's form gone: back in caster form)
        if type(gone) == "table" and #gone > 0 and ns.stances then
            local key = PlayerKey(unit)
            local s = key and ns.stances[key]
            if s and s.inst and ns.DRUID_FORMS[s.st] then
                for _, inst in ipairs(gone) do
                    if Plain(inst) == s.inst then changed = ns.NoteStance(unit, nil, "buff", true) break end
                end
            end
        end
        local added = Plain(info.addedAuras)
        if type(added) ~= "table" then return nil, changed end
        for _, a in ipairs(added) do
            if type(a) == "table" then
                local form = ns.DRUID_FORMS[Plain(a.name) or ""] or ns.DRUID_FORMS[Plain(a.spellId) or 0]
                if form and Plain(UnitIsPlayer(unit)) == true and IsWarrior(unit, "DRUID") then
                    return form, ns.NoteStance(unit, form, "buff", true, Plain(a.auraInstanceID)) or changed
                end
                local st = STANCES[Plain(a.name) or ""]
                if not st then
                    local sid = Plain(a.spellId)
                    for k, id in pairs(ns.STANCE_SPELLS) do if id == sid then st = k end end
                    -- a buff only one stance gives (Shield Block: Defensive …) – in a fight his casts are hidden, the news
                    -- of his buffs isn't (seen in game); his own, on a warrior (not a Thunder Clap on someone else)
                    local by = ns.STANCE_BUFFS[Plain(a.name) or ""] or ns.STANCE_BUFFS[sid or 0]
                    if by and Plain(a.isHelpful) ~= false and IsWarrior(unit) then st = by end
                end
                if st then
                    if Plain(UnitIsPlayer(unit)) ~= true then return nil, changed end
                    return st, ns.NoteStance(unit, st, "buff", true) or changed
                end
            end
        end
        return nil, changed
    end
    -- /wx cards: an enemy's aura whose spell the game hid (kind: buff, scan, debuff) – what's missed, counted
    local function HiddenAura(a, kind)
        if a.spellId == nil or Plain(a.spellId) ~= nil then return end
        local h = ns.cardSeen.auraHidden or {}
        ns.cardSeen.auraHidden = h
        h[kind] = (h[kind] or 0) + 1
    end
    -- the game's news of an enemy's buffs: each new one of his (a potion's, a cooldown's) as if he'd been seen casting it
    function ns.TricksFromAuras(unit, info)
        if type(info) ~= "table" then return end
        local gone = Plain(info.removedAuraInstanceIDs)
        if type(gone) == "table" and #gone > 0 then ns.PlateBuffsGone(unit, gone) end
        local added = Plain(info.addedAuras)
        if type(added) ~= "table" or #added == 0 then return end
        if Plain(UnitIsPlayer(unit)) ~= true or not ns.IsHostilePlayer(unit) then return end
        for _, a in ipairs(added) do
            if type(a) == "table" and Plain(a.isHelpful) ~= false then
                local id = Plain(a.spellId)
                if type(id) == "number" then ns.OnEnemyTrick(unit, id, a, "buff") else HiddenAura(a, "buff") end
                ns.StealthAura(unit, id, Plain(a.name))
            end
        end
    end
    -- buffs gone from him (the game's news names each by its number): those you follow off his nameplate at once
    function ns.PlateBuffsGone(unit, gone)
        if Plain(UnitIsPlayer(unit)) ~= true then return end
        local key = PlayerKey(unit)
        if not key then return end
        local hit = false
        for n = 1, 2 do   -- (his row in the list, then the one kept for his nameplate only)
            local e
            if n == 1 then e = ns.nearby and ns.nearby[key] else e = ns.plateOnly and ns.plateOnly[key] end
            if e and e.buffs and next(e.buffs) then
                for _, inst in ipairs(gone) do
                    inst = Plain(inst)
                    if inst ~= nil then
                        for k, q in pairs(e.buffs) do if q.inst == inst then e.buffs[k] = nil; hit = true end end
                    end
                end
            end
        end
        if hit and ns.UpdatePlateUnit then ns.Safe("nameplate icons", ns.UpdatePlateUnit, unit) end
    end
    -- his nameplate came: what's on him already (a potion he drank, an Evasion) – its time run back to when he used it
    function ns.ScanTricks(unit)
        if Plain(UnitIsPlayer(unit)) ~= true or not ns.IsHostilePlayer(unit) then return end
        local get = C_UnitAuras and C_UnitAuras.GetBuffDataByIndex
        if not get then return end
        for i = 1, 40 do
            local ok, a = pcall(get, unit, i)
            if not ok or type(a) ~= "table" then break end
            local id = Plain(a.spellId)
            if type(id) == "number" then ns.OnEnemyTrick(unit, id, a, "scan") else HiddenAura(a, "scan") end
        end
    end
    -- a debuff an enemy put on you or your group (a Blind, a Kidney Shot, a Charge Stun): his cooldown, his stance –
    -- when the game says who it came from
    function ns.DebuffsFromAuras(unit, info)
        if type(info) ~= "table" then return end
        local added = Plain(info.addedAuras)
        if type(added) ~= "table" or #added == 0 then return end
        for _, a in ipairs(added) do
            if type(a) == "table" and (Plain(a.isHarmful) == true or Plain(a.isHelpful) == false) then
                local src, id = Plain(a.sourceUnit), Plain(a.spellId)
                if unit == "player" and ns.OnSapped and (ns.SAP_IDS[id or 0] or Plain(a.name) == "Sap") then
                    ns.Safe("sapped", ns.OnSapped, src)
                end
                if type(src) == "string" and src ~= unit and type(id) == "number" and Plain(UnitIsPlayer(src)) == true
                        and ns.IsHostilePlayer(src) then
                    ns.OnEnemyTrick(src, id, a, "debuff")
                elseif type(src) == "string" and src ~= unit and type(id) ~= "number" and Plain(UnitIsPlayer(src)) == true
                        and ns.IsHostilePlayer(src) then
                    HiddenAura(a, "debuff")
                end
            end
        end
    end
    -- When his nameplate comes (no news then): his buffs by index, by instance and asked by name – whichever of them
    -- shows the hidden one (on Forever none so far: then it's known from the last change seen). Returns the stance and
    -- whether it changed.
    function ns.ScanStance(unit, quiet)
        if Plain(UnitIsPlayer(unit)) ~= true then return nil end
        local A = C_UnitAuras
        if not A then return nil end
        if IsWarrior(unit, "DRUID") then   -- (a druid's form is a plain buff: in the list, out of a fight)
            local readable, form, inst = false, nil, nil
            for i = 1, 40 do
                local ok, a = pcall(A.GetBuffDataByIndex or function() end, unit, i)
                if not ok or type(a) ~= "table" then break end
                local nm, sid = Plain(a.name), Plain(a.spellId)
                if nm or sid then readable = true end
                form = ns.DRUID_FORMS[nm or ""] or ns.DRUID_FORMS[sid or 0]
                if form then inst = Plain(a.auraInstanceID) break end
            end
            if form then return form, ns.NoteStance(unit, form, "buff", quiet, inst) end
            if readable and not InCombatLockdown() then return nil, ns.NoteStance(unit, nil, "buff", quiet) end   -- (caster form)
            return nil
        end
        if not IsWarrior(unit) then return nil end
        local st
        if A.GetBuffDataByIndex then
            for i = 1, 40 do
                local ok, a = pcall(A.GetBuffDataByIndex, unit, i)
                if not ok or type(a) ~= "table" then break end
                st = STANCES[Plain(a.name) or ""]
                if not st then
                    local sid = Plain(a.spellId)
                    for k, id in pairs(ns.STANCE_SPELLS) do if id == sid then st = k end end
                end
                if st then break end
            end
        end
        -- (every buff by instance; not "asked by ID": the list's third argument is how many, not a spell – it said yes to
        -- all three stances, seen in game)
        if not st and A.GetUnitAuraInstanceIDs then
            if A.GetAuraDataByAuraInstanceID then
                local ok, list = pcall(A.GetUnitAuraInstanceIDs, unit, "HELPFUL")
                for _, inst in ipairs(ok and type(list) == "table" and list or {}) do
                    local ok2, a = pcall(A.GetAuraDataByAuraInstanceID, unit, inst)
                    if ok2 and type(a) == "table" then
                        st = STANCES[Plain(a.name) or ""]
                        if not st then
                            local sid = Plain(a.spellId)
                            for k, id in pairs(ns.STANCE_SPELLS) do if id == sid then st = k end end
                        end
                        if st then break end
                    end
                end
            end
        end
        if not st and A.GetAuraDataBySpellName then
            for k, id in pairs(ns.STANCE_SPELLS) do
                local nm = SpellName(id) or (k .. " Stance")
                local ok, has = pcall(function()
                    local a = A.GetAuraDataBySpellName(unit, nm, "HELPFUL")
                    if issecretvalue and issecretvalue(a) then return true end
                    return a ~= nil
                end)
                if ok and has then st = k break end
            end
        end
        if not st then return nil end
        return st, ns.NoteStance(unit, st, "buff", quiet)
    end
end

-- A healer's or damage dealer's form on the player (Tree of Life, Shadowform, Moonkin Form). Out of combat;
-- Forever hides auras in combat, and then this finds nothing.
function ns.ScanRoleAuras(unit)
    if Plain(UnitIsPlayer(unit)) ~= true then return end
    for i = 1, 40 do
        local id
        if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetBuffDataByIndex, unit, i)
            if not ok or type(a) ~= "table" then break end
            id = Plain(a.spellId)
        elseif UnitBuff then
            local ok, name, _, _, _, _, _, _, _, sid = pcall(UnitBuff, unit, i)
            if not ok or name == nil then break end
            id = Plain(sid)
        else
            return
        end
        if type(id) == "number" then
            -- only a form the player puts on himself counts: Power Infusion, Earth Shield, Riptide and the like are
            -- buffs a healer gives to others, so they say nothing about this player
            if not ns.ROLE_FORMS then
                ns.ROLE_FORMS = {}
                for _, fid in ipairs({ 33891, 15473, 24858 }) do   -- Tree of Life, Shadowform, Moonkin Form
                    local fn = SpellName(fid)
                    if fn then ns.ROLE_FORMS[fn] = true end
                end
            end
            local role, name = RoleOfSpell(id)
            if role and name and ns.ROLE_FORMS[name] then SetRole((PlayerKey(unit)), unit, role, name) return end
        end
    end
end

-- The role for a player: "healer", "dps" or nil, and how it's known.
function ns.Role(key, unit)
    if type(unit) == "string" and UnitGroupRolesAssigned then
        local ok, r = pcall(UnitGroupRolesAssigned, unit)
        r = ok and Plain(r)
        if r == "HEALER" then return "healer", "group role" end
        if r == "TANK" or r == "DAMAGER" then return "dps", "group role" end
    end
    local e = key and db and type(db.roles) == "table" and db.roles[key]
    if e and time() - (e.at or 0) < ROLE_DAYS * 86400 then return e.role, e.how end
    e = (type(unit) == "string" and ns.roles["plate:" .. unit]) or (key and ns.roles[key])   -- (by key: the example)
    if e then return e.role, e.how end
end
function ns.IsHealer(key, unit) return ns.Role(key, unit) == "healer" end

-- ---- inspecting friendly players' talents
-- One at a time, out of combat, only healing classes in inspect range, and never while you have the Inspect window
-- open (that's yours). Each player again after a day at most. If the game blocks it, it's off until /reload.
local inspect = { pending = nil, last = 0, tried = {} }
local HEAL_CLASSES = { PRIEST = true, PALADIN = true, SHAMAN = true, DRUID = true }

-- Points per tree, left to right, from Forever's trait tree (config -1 = the inspected player), or nil.
local function InspectTrees()
    local cfg = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID or -1
    if C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo then
        local ok, info = pcall(C_Traits.GetConfigInfo, cfg)
        local trees = ok and type(info) == "table" and type(info.treeIDs) == "table" and info.treeIDs
        local columns, xs = {}, {}
        for _, treeID in ipairs(trees or {}) do
            local okN, nodes = pcall(C_Traits.GetTreeNodes, Plain(treeID))
            for _, nodeID in ipairs(okN and type(nodes) == "table" and nodes or {}) do
                local okI, node = pcall(C_Traits.GetNodeInfo, cfg, Plain(nodeID))
                local x = okI and type(node) == "table" and Plain(node.posX)
                if type(x) == "number" then
                    local pts = tonumber(Plain(node.ranksPurchased)) or 0
                    if pts == 0 then pts = tonumber(Plain(node.activeRank)) or 0 end
                    if not columns[x] then columns[x] = 0; xs[#xs + 1] = x end
                    columns[x] = columns[x] + pts
                end
            end
        end
        if #xs >= 3 then
            table.sort(xs)
            local gaps = {}
            for i = 2, #xs do gaps[#gaps + 1] = xs[i] - xs[i - 1] end
            table.sort(gaps)
            local usual = gaps[math.ceil(#gaps / 2)] or 0
            local out = { columns[xs[1]] }
            for i = 2, #xs do
                if xs[i] - xs[i - 1] > usual * 1.5 then out[#out + 1] = 0 end
                out[#out] = out[#out] + columns[xs[i]]
            end
            if #out == 3 then return out end
        end
    end
    if GetNumTalentTabs and GetTalentTabInfo then   -- the classic way
        local out = {}
        for tab = 1, 3 do
            local ok, a, b, c, d, e = pcall(GetTalentTabInfo, tab, true)
            if not ok then return end
            local spent = type(a) == "string" and c or e
            spent = tonumber(Plain(spent))
            if not spent then return end
            out[tab] = spent
        end
        return out
    end
end

local function ReadInspect(p, tries)
    if inspect.pending ~= p then return end
    local trees = InspectTrees()
    local total = trees and (trees[1] + trees[2] + trees[3]) or 0
    if total == 0 and tries < 3 then   -- the answer can take a moment to fill in
        C_Timer.After(0.5 * tries, function() ns.Safe("inspect", ReadInspect, p, tries + 1) end)
        return
    end
    inspect.pending = nil
    if total > 0 then
        local best = 1
        for i = 2, 3 do if trees[i] > trees[best] then best = i end end
        local heal = HEALER_TREES[p.class] and HEALER_TREES[p.class][best]
        SetRole(p.key, nil, heal and "healer" or "dps", "talents " .. table.concat(trees, "/"))
    end
    if ClearInspectPlayer and not (InspectFrame and InspectFrame:IsShown()) then pcall(ClearInspectPlayer) end
end

function ns.OnInspectReady(guid)
    local p = inspect.pending
    if p and Plain(guid) == p.guid then ReadInspect(p, 1) end
end

-- Called for friendly players on nameplates (UI.lua). Asks for at most one inspect every 3 seconds.
function ns.MaybeInspect(unit)
    if inspect.blocked or not (db.plateFriendly and db.plateHealer ~= false) then return end
    if not (NotifyInspect and CanInspect) or InCombatLockdown() then return end
    if InspectFrame and InspectFrame:IsShown() then return end
    local now = GetTime()
    if inspect.pending and now - inspect.pending.at < 5 then return end
    if now - inspect.last < 3 then return end
    local _, class = UnitClass(unit)
    class = Plain(class)
    if not HEAL_CLASSES[class] or Plain(UnitIsUnit(unit, "player")) == true then return end
    if Plain(UnitIsPlayer(unit)) ~= true or ns.IsHostilePlayer(unit) then return end
    local key = PlayerKey(unit)
    local guid = Plain(UnitGUID(unit))
    if not key or type(guid) ~= "string" then return end
    local e = type(db.roles) == "table" and db.roles[key]
    if e and e.how and e.how:find("^talents") and time() - (e.at or 0) < REINSPECT then return end
    if inspect.tried[key] and now - inspect.tried[key] < 300 then return end
    local ok, can = pcall(CanInspect, unit)
    if not ok or Plain(can) ~= true then return end
    if CheckInteractDistance then
        local okD, near = pcall(CheckInteractDistance, unit, 1)
        if okD and Plain(near) == false then return end
    end
    inspect.tried[key], inspect.last = now, now
    inspect.pending = { key = key, guid = guid, class = class, at = now }
    pcall(NotifyInspect, unit)
end

-- The game said no (ADDON_ACTION_BLOCKED): stop asking.
function ns.InspectBlocked()
    inspect.blocked, inspect.pending = true, nil
    Print("This client doesn't let addons read friendly players' talents, so the healer mark goes by their spells instead.")
end

-- ---------------------------------------------------------------- XP boosts (until max level)
-- What gives extra XP on Forever, and what you're missing right now. From the Forever guides (Nov 2026):
--   * Rested: kills give double XP until it's spent (quests don't). Builds in an inn or a city while logged
--     out, 5% of a level per 8 hours, up to 150%.
--   * Camp Tent (Leatherworking 20, 5 Light Leather): by a campfire it tops rested up to 5% of a level, for
--     everyone sitting there a minute; then "Boosted Rest" blocks another tent for 1 hour.
--   * Well Fed (cooked food): +5% kill XP, about 15 minutes, gone on death.
--   * Cozy Sleeping Bag (quest chain from level 14): lying on it gives Well-Rested, +1% XP a minute, up to 3.
-- Your auras are hidden in combat on Forever, so they're read out of combat and kept (counting down).
local CAMP_TENT, SLEEPING_BAG = 279978, 211527
ns.FLAME_TOYS = { 289439 }   -- thrown on the fire, from your Toy Box: Pouch of Violet Dust
local CAMPFIRES = { { 279981, "Basic Campfire" }, { 279961, "Journeyman Campfire" }, { 279974, "Expert Campfire" } }
-- The other camp features (put by a campfire, they buff everyone sitting there; they share a 1-hour cooldown).
-- From ForeverFishing's camp list (Nov 2026); anything else whose tooltip says "Requires a Campfire nearby"
-- is found in your bags too.
local CAMP_FEATURES = {
    { 279979, "Camp Chair" }, { 279967, "Fish Bowl" }, { 279960, "Lodestone" }, { 279944, "Sharpening Wheel" },
    { 279962, "Incense Candle" }, { 279956, "Mana Well" }, { 279976, "Enchanted Lute" }, { 279968, "First Aid Kit" },
    { 279950, "Reagent Bot" }, { 279949, "Repair Bot" }, { 279957, "Cookie's Feast" }, { 279972, "Faction Banner" },
    { 279973, "Faction Banner" }, { 279965, "Fishing Rack" }, { 279966, "Fishing Hut" }, { 279970, "Fermenter" },
    { 279990, "Alchemy Laboratory" }, { 279988, "Anvil" }, { 279955, "Master Forge" }, { 279985, "Arcane Salvager" },
    { 279987, "Arcane Forge" }, { 279989, "Anarchist's Workbench" }, { 279964, "Greenhouse" },
    { 279947, "Seed Hybridizer" }, { 279941, "Tanning Rack" }, { 279945, "Sewing Machine" }, { 279948, "Rock Garden" },
    { 279952, "Molten Foundry" }, { 279969, "Field Guide" }, { 279938, "Trapper's Workbench" },
    { 279943, "Spinning Wheel" }, { 279959, "Loom" }, { 279982, "Iron Oven" }, { 279940, "Toxin Study" },
    { 279951, "Plague Doctor's Laboratory" },
}
local WELL_FED, BOOSTED_REST, WELL_RESTED = 1243969, 1229451, 429959
-- not an XP food's buff, whatever came while you ate: a class buff (Arcane Intellect cast while eating was learned
-- as one), a spell of your own, or a buff that lasts over 21 minutes in all (Well Fed lasts about 15) – Might of
-- Stormwind's hour ticked under 21 minutes left while you ate and was learned as one, its time shown as Well Fed's
ns.CLASS_BUFFS = {
    ["Arcane Intellect"] = true, ["Arcane Brilliance"] = true, ["Power Word: Fortitude"] = true,
    ["Prayer of Fortitude"] = true, ["Mark of the Wild"] = true, ["Gift of the Wild"] = true, ["Thorns"] = true,
    ["Divine Spirit"] = true, ["Prayer of Spirit"] = true, ["Shadow Protection"] = true, ["Prayer of Shadow Protection"] = true,
    ["Battle Shout"] = true, ["Commanding Shout"] = true, ["Ice Armor"] = true, ["Frost Armor"] = true,
    ["Mage Armor"] = true, ["Molten Armor"] = true, ["Demon Skin"] = true, ["Demon Armor"] = true, ["Inner Fire"] = true,
    ["Amplify Magic"] = true, ["Dampen Magic"] = true, ["Detect Invisibility"] = true, ["Unending Breath"] = true,
    ["Water Breathing"] = true, ["Lightning Shield"] = true, ["Mana Shield"] = true, ["Ice Barrier"] = true,
    ["Trueshot Aura"] = true, ["Righteous Fury"] = true,
}
function ns.NotFoodBuff(sid, name, full)
    if type(full) == "number" and full > 1260 then return true end
    if type(name) == "string" and (ns.CLASS_BUFFS[name] or name:find("^Blessing of") or name:find("^Greater Blessing of")) then
        return true
    end
    if sid and IsPlayerSpell then
        local ok, mine = pcall(IsPlayerSpell, sid)
        if ok and mine == true then return true end
    end
    return false
end
local AURA_NAMES = { [WELL_FED] = "Well Fed", [BOOSTED_REST] = "Boosted Rest", [WELL_RESTED] = "Well-Rested" }
local auraCache = { at = 0 }

-- Bags are only read again when they change (BAG_UPDATE), not on every refresh: counts and XP food are kept.
local bagState = { dirty = true, at = -100, pending = false }
local statusCache = { at = -100, dirty = true }
local countCache = {}
local ItemCountRaw
local function ItemCount(id)
    local c = countCache[id]
    if not c then c = { ItemCountRaw(id) }; countCache[id] = c end
    return c[1], c[2]
end
ItemCountRaw = function(id)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    local n = 0
    if f then
        local ok, c = pcall(f, id)
        n = ok and tonumber(Plain(c)) or 0
    end
    if n == 0 and PlayerHasToy then   -- the sleeping bag may be a toy
        local ok, has = pcall(PlayerHasToy, id)
        if ok and Plain(has) == true then return 1, true end
    end
    return n, false
end

local function ItemName(id, fallback)
    local n = GetItemInfo and Plain((GetItemInfo(id)))
    return type(n) == "string" and n or fallback
end

-- An item's cooldown: start and duration, or nil when it's ready. Every way the client may have is asked (one of
-- them alone showed nothing on Forever): the item's, its bag slot's, and its Use: spell's – the longest wins.
-- Kept a second (it's asked on every refresh, and the bag slots are only looked through when the rest say nothing).
do   -- (its own block: the main chunk is at Lua's 200-locals limit)
local cdCache = {}
local function CdPair(a, b)
    if type(a) == "table" then return tonumber(Plain(a.startTime or a.start)), tonumber(Plain(a.duration)) end
    return tonumber(Plain(a)), tonumber(Plain(b))
end
function ns.ItemCooldown(id)
    local now = GetTime()
    local c = cdCache[id]
    if c and now - c.at < 1 then
        if c.s and c.s + c.d > now then return c.s, c.d end
        return nil
    end
    local bs, bd, bend = nil, nil, now
    local function try(f, ...)
        if type(f) ~= "function" then return end
        local ok, a, b = pcall(f, ...)
        if not ok then return end
        local st, du = CdPair(a, b)
        -- (1.5 s or less = the global cooldown)
        if st and du and st > 0 and du > 1.5 and st + du > bend then bs, bd, bend = st, du, st + du end
    end
    try(C_Item and C_Item.GetItemCooldown, id)
    try(C_Container and C_Container.GetItemCooldown, id)
    try(GetItemCooldown, id)
    local getSpell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if getSpell then
        local ok, _, sid = pcall(getSpell, id)
        sid = ok and tonumber(Plain(sid))
        if sid then try(C_Spell and C_Spell.GetSpellCooldown, sid); try(GetSpellCooldown, sid) end
    end
    local CC = C_Container
    if not bs and CC and CC.GetContainerItemCooldown and CC.GetContainerNumSlots and ns.SlotItem then
        for bag = 0, 4 do
            local okN, n = pcall(CC.GetContainerNumSlots, bag)
            for slot = 1, (okN and tonumber(Plain(n)) or 0) do
                if ns.SlotItem(bag, slot) == id then try(CC.GetContainerItemCooldown, bag, slot) break end
            end
            if bs then break end
        end
    end
    cdCache[id] = { at = now, s = bs, d = bd }
    return bs, bd
end
end
local function ItemCooldownLeft(id)
    local st, du = ns.ItemCooldown(id)
    return st and math.max(0, st + du - GetTime()) or 0
end

-- Does a buff's text say it gives XP? (true / false / nil = can't tell). Set below, with the tooltip helpers.
local AuraIsXP

-- The boost auras on you: spell ID -> { left = seconds (nil: no end), stacks }.
-- Well Fed counts when it's the XP one: its own ID, or any buff whose text says it gives XP from kills (a
-- "Well Fed" from stat food doesn't count when its text can be read).
local function ReadAuras()
    local byName, found = {}, {}
    local campName = SpellName(1229741)   -- Camp Benefits: one buff holding all a camp's effects, 1 hour
    for id, en in pairs(AURA_NAMES) do
        byName[en] = id
        local n = SpellName(id)
        if n then byName[n] = id end
    end
    for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
        for i = 1, 40 do
            local name, count, expires, sid, inst, full
            if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
                local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, filter)
                if not ok or type(a) ~= "table" then break end
                name, count, expires, sid, inst, full = a.name, a.applications, a.expirationTime, a.spellId, Plain(a.auraInstanceID), a.duration
            elseif UnitAura then
                local ok, n, _, c, _, d, e, _, _, _, s = pcall(UnitAura, "player", i, filter)
                if not ok or n == nil then break end
                name, count, expires, sid, full = n, c, e, s, d
            else
                break
            end
            name, count, expires, sid = Plain(name), Plain(count), Plain(expires), Plain(sid)
            full = tonumber(Plain(full))   -- (how long it lasts in all; nil: not known)
            if full and full <= 0 then full = nil end
            if name == nil and sid == nil then found.unreadable = true end   -- there, but hidden (secret): an unsure read
            if filter == "HELPFUL" and type(name) == "string" and name:lower():find("campfire", 1, true) then
                found.campfire = true   -- e.g. Welcoming Campfire: there's a fire close by
            end
            if filter == "HELPFUL" and type(expires) == "number" and expires > 0 then
                -- the camp: Camp Benefits (what you got, read from its text later), the 1-minute sitting timer,
                -- and every buff of about an hour (if a camp object gives its own, it ends with Camp Benefits)
                if sid == 1229741 or (type(name) == "string" and (name == "Camp Benefits" or name == campName)) then
                    found.camp = { sid = sid, name = name, inst = inst, expires = expires }
                elseif sid == 1289723 or sid == 1229739 or name == "Welcoming Campfire" then
                    found.welcome = { expires = expires }
                elseif sid and not AURA_NAMES[sid] and expires - GetTime() > 600 then
                    found.hour = found.hour or {}
                    found.hour[#found.hour + 1] = { sid = sid, name = name, expires = expires }
                end
            end
            if filter == "HELPFUL" and (name == "Food" or name == "Food & Drink" or name == "Refreshment") then
                found.eating = true     -- sitting and eating: the new Well Fed comes after 10 seconds
            end
            local learned = filter == "HELPFUL" and sid and type(db.xpBuffs) == "table" and db.xpBuffs[sid]
            if learned and ns.NotFoodBuff(sid, type(name) == "string" and name or learned, full) then
                db.xpBuffs[sid] = nil   -- (learned by mistake – Arcane Intellect cast while you ate)
                learned = nil
            end
            -- a stat food's Well Fed ("Stamina and Spirit increased by 12" – Clamlette Surprise) is never your XP
            -- food's: one learned so by mistake is forgotten
            if learned and AuraIsXP and AuraIsXP(i, sid, name) == false and ns.auraStat[sid] then
                db.xpBuffs[sid] = nil
                learned = nil
            end
            local id = (AURA_NAMES[sid] and sid) or (type(name) == "string" and byName[name]) or (learned and WELL_FED)
            -- buffs of 5–21 minutes in all (a food's Well Fed is one; not a class buff): what came new while you ate is
            -- learned (CheckBoosts) – by how long it lasts, not what's left (an hour's buff ticks under 21 minutes too)
            if filter == "HELPFUL" and sid and type(expires) == "number" and expires > 0 then
                local dur = full or (expires - GetTime())
                if dur >= 300 and dur <= 1260 and not ns.NotFoodBuff(sid, name, full)
                        and not (AuraIsXP and AuraIsXP(i, sid, name) == false and ns.auraStat[sid]) then
                    found.long = found.long or {}; found.long[sid] = type(name) == "string" and name or tostring(sid)
                end
            end
            if filter == "HELPFUL" and AuraIsXP and id ~= WELL_RESTED and sid ~= WELL_FED and not learned then
                local xp = AuraIsXP(i, sid, name)
                -- a "Well Fed" that isn't the XP food's own: only when its words say XP from kills – a stat food's
                -- ("Stamina and Spirit increased by 12") or one whose words can't be read isn't (it was taken for it:
                -- "Well Fed – +5% XP from kills" after Clamlette Surprise)
                if id == WELL_FED and xp ~= "kill" then id = nil
                elseif not id and xp == "kill" and not (full and full > 1260) then id = WELL_FED end   -- an XP-from-kills buff by another name (a food's: not an hour's)
            end
            if id and not found[id] then
                local left = (type(expires) == "number" and expires > 0) and math.max(0, expires - GetTime()) or nil
                found[id] = { left = left, stacks = tonumber(count) or 0 }
            end
        end
    end
    return found
end

function ns.MaxLevel()
    local m = GetMaxPlayerLevel and Plain(GetMaxPlayerLevel())
    return tonumber(m) or 60
end

-- XP food: anything in your bags whose tooltip says "Experience (gained) from kills is increased by 5%" (how
-- Forever words it; ForeverFishing's food journal reads the same line) – or gives rested XP.
-- The plain item tooltip (item:ID) is read, not the bag slot: food you cooked yourself says "<Made by Name>",
-- and names are secret on Forever (touching them is an error). Every line is checked before it's read.
local xpFoodCache = {}   -- itemID -> true/false (false is asked again after a while)
local NOT_FOOD = { [CAMP_TENT] = true, [SLEEPING_BAG] = true }
local CAMP_KNOWN = { [CAMP_TENT] = true }
for _, c in ipairs(CAMPFIRES) do NOT_FOOD[c[1]] = true; CAMP_KNOWN[c[1]] = true end
for _, c in ipairs(CAMP_FEATURES) do NOT_FOOD[c[1]] = true; CAMP_KNOWN[c[1]] = true end

local function IsXPText(t)
    if type(t) ~= "string" then return false end
    local l = t:lower()
    local xp = l:find("experience", 1, true) or l:find("%f[%a]xp%f[%A]")
    return xp and (l:find("kill", 1, true) or l:find("rested", 1, true)) and true or false
end
ns.IsXPText = IsXPText

local function Secret(v)
    if type(issecretvalue) ~= "function" then return false end
    local ok, s = pcall(issecretvalue, v)
    return ok and s and true or false
end
local RETRIEVING = type(RETRIEVING_ITEM_INFO) == "string" and RETRIEVING_ITEM_INFO or "Retrieving item information"

-- The tooltip's text as one string, or nil (not loaded yet / can't be read).
local function TooltipText(data)
    if type(data) ~= "table" or Secret(data) then return nil end
    local ok, lines = pcall(rawget, data, "lines")
    if not ok or type(lines) ~= "table" or Secret(lines) then return nil end
    local out = {}
    for i = 1, 40 do
        local okL, line = pcall(rawget, lines, i)
        if not okL or line == nil then break end
        if type(line) == "table" and not Secret(line) then
            for _, key in ipairs({ "leftText", "rightText" }) do
                local okT, t = pcall(rawget, line, key)
                t = okT and Plain(t)
                if type(t) == "string" then
                    if t == RETRIEVING then return nil end
                    out[#out + 1] = t
                end
            end
        end
    end
    return #out > 0 and table.concat(out, "\n") or nil
end

-- What a camp gave you: Camp Benefits' text, one effect a line (its name and "… remaining" left out), plus any
-- buff that came at the same moment. Read once per camp (again in 10 s if the text wasn't ready).
function ns.CampEffects(camp, hour)
    local key = tostring(camp.sid or camp.name) .. ":" .. math.floor(tonumber(camp.expires) or 0)
    local c = ns.campTip
    if c and c.key == key and (c.ok or GetTime() < c.retry) then return c.lines end
    local text
    local T = C_TooltipInfo
    if T and T.GetUnitBuffByAuraInstanceID and camp.inst then
        local ok, data = pcall(T.GetUnitBuffByAuraInstanceID, "player", camp.inst)
        if ok then text = TooltipText(data) end
    end
    local desc = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
    if not text and desc and camp.sid then
        local ok, t = pcall(desc, camp.sid)
        t = ok and Plain(t)
        if type(t) == "string" and t ~= "" then text = t end
    end
    local lines, have = {}, {}
    for l in (text or ""):gmatch("[^\n]+") do
        l = l:gsub("^%s+", ""):gsub("%s+$", "")
        if l ~= "" and l ~= camp.name and not l:lower():find("remaining", 1, true) and not have[l] then
            have[l] = true; lines[#lines + 1] = l
        end
    end
    for _, h in ipairs(hour or {}) do
        if type(h.name) == "string" and not have[h.name] and math.abs((h.expires or 0) - (camp.expires or 0)) <= 30 then
            have[h.name] = true; lines[#lines + 1] = h.name
        end
    end
    ns.campTip = { key = key, lines = lines, ok = text ~= nil, retry = GetTime() + 10 }
    return lines
end

-- The old way, if the tooltip data API can't read it: a hidden tooltip, line by line.
local scanTip
local function ScanTipText(itemID)
    if not (CreateFrame and WorldFrame) then return nil end
    if not scanTip then
        local ok, t = pcall(CreateFrame, "GameTooltip", "WatchXScanTip", nil, "GameTooltipTemplate")
        if not ok or not t then return nil end
        scanTip = t
    end
    local out, loading = {}, false
    pcall(function()
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
        scanTip:ClearLines()
        scanTip:SetHyperlink("item:" .. itemID)
        for i = 1, math.min(30, scanTip:NumLines() or 0) do
            local fs = _G["WatchXScanTipTextLeft" .. i]
            local t = fs and Plain(fs:GetText())
            if type(t) == "string" then
                if t == RETRIEVING then loading = true end
                out[#out + 1] = t
            end
        end
    end)
    pcall(scanTip.Hide, scanTip)
    if loading or #out == 0 then return nil end
    return table.concat(out, "\n")
end

local function ItemTooltipText(itemID, bag, slot)
    local T = C_TooltipInfo or {}
    local text
    if T.GetHyperlink then
        local ok, data = pcall(T.GetHyperlink, "item:" .. itemID)
        if ok then text = TooltipText(data) end
    end
    if not text and T.GetItemByID then
        local ok, data = pcall(T.GetItemByID, itemID)
        if ok then text = TooltipText(data) end
    end
    if not text and not T.GetHyperlink then text = ScanTipText(itemID) end   -- old clients only
    if not text and T.GetBagItem and bag then
        local ok, data = pcall(T.GetBagItem, bag, slot)
        if ok then text = TooltipText(data) end
    end
    return text
end

-- The item's Use: spell, in words (some foods only say it there).
local function ItemSpellText(itemID)
    local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not get then return nil end
    local ok, _, sid = pcall(get, itemID)
    sid = ok and tonumber(Plain(sid))
    if not sid then return nil end
    local desc = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
    if not desc then return nil end
    local okD, t = pcall(desc, sid)
    t = okD and Plain(t)
    if type(t) == "string" and t ~= "" then return t end
    return nil, true   -- it has a spell, its words aren't loaded yet
end

-- A buff's text: its tooltip, or its spell's description. Cached per spell (it doesn't change).
local auraXPCache = {}
ns.auraStat = {}   -- spell (or name) -> true: its words give stats, not XP (a stat food's Well Fed)
AuraIsXP = function(index, sid, name)
    local key = sid or name
    if key == nil then return nil end
    local c = auraXPCache[key]
    if c ~= nil and type(c) ~= "number" then return c end
    if c and GetTime() < c then return nil end   -- couldn't be read a moment ago
    local text
    local T = C_TooltipInfo
    for _, f in ipairs({ T and T.GetUnitAura or false, T and T.GetUnitBuff or false }) do
        if f and not text then
            local ok, data = pcall(f, "player", index, "HELPFUL")
            if ok then text = TooltipText(data) end
        end
    end
    if not text and sid then
        local desc = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
        if desc then
            local ok, t = pcall(desc, sid)
            t = ok and Plain(t)
            if type(t) == "string" and t ~= "" then text = t end
        end
    end
    if not text then auraXPCache[key] = GetTime() + 60 return nil end
    -- the name line alone isn't the description
    local body = name and text:gsub("^" .. name:gsub("%p", "%%%0") .. "\n?", "") or text
    -- "kill": more XP from kills (the XP food's buff); "rest": only about rested XP (resting, a bed…); false: no XP
    local yes = IsXPText(body)
    if yes then yes = body:lower():find("kill", 1, true) and "kill" or "rest" end
    auraXPCache[key] = yes
    local lb = body:lower()
    ns.auraStat[key] = (not yes and lb:find("increase", 1, true) and (lb:find("stamina", 1, true) or lb:find("spirit", 1, true)
        or lb:find("strength", 1, true) or lb:find("agility", 1, true) or lb:find("intellect", 1, true) or lb:find("attack power", 1, true)
        or lb:find("spell", 1, true) or lb:find("mana", 1, true) or lb:find("critical", 1, true) or lb:find("damage", 1, true))) and true or nil
    return yes
end

local function IsConsumable(itemID)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not f then return true end
    local ok, _, _, _, _, _, classID = pcall(f, itemID)
    classID = ok and tonumber(Plain(classID))
    return classID == nil or classID == 0   -- 0 = Consumable (food, drink, potions)
end

local function IsXPFood(itemID, bag, slot)
    local known = xpFoodCache[itemID]
    if known == true then return true end
    if db and type(db.xpFoods) == "table" and db.xpFoods[itemID] then xpFoodCache[itemID] = true return true end
    if known == false then return false end
    if type(known) == "number" and GetTime() < known then return false end
    if NOT_FOOD[itemID] or not IsConsumable(itemID) then xpFoodCache[itemID] = false return false end
    local text = ItemTooltipText(itemID, bag, slot)
    if not text then bagState.pending = true return false end   -- not loaded yet: ask again a bit later
    local spell, spellLoading = ItemSpellText(itemID)
    local yes = IsXPText(text) or IsXPText(spell)
    -- a "no" read from the item's own text is kept for the session (it doesn't change); only when the spell's
    -- words weren't loaded yet is it asked again a little later
    if yes then xpFoodCache[itemID] = true
    elseif spellLoading then xpFoodCache[itemID] = GetTime() + 120
    else xpFoodCache[itemID] = false end
    if yes and db then   -- kept: inside instances the item text may not be readable
        if type(db.xpFoods) ~= "table" then db.xpFoods = {} end
        db.xpFoods[itemID] = true
    end
    return yes
end

-- A camp feature we don't know by ID: its tooltip says "Requires a Campfire nearby". Each item is read once.
-- Something you use on the fire itself ("Use: Throw a handful into the campfire" – Pouch of Violet Dust): "flame".
local campCache = {}   -- itemID -> "feature" / "flame" / a time to ask again
function ns.CampKind(itemID, bag, slot)
    if CAMP_KNOWN[itemID] or itemID == SLEEPING_BAG then return nil end
    local known = campCache[itemID]
    if type(known) == "string" then return known end
    if type(known) == "number" and GetTime() < known then return nil end
    -- only consumables and miscellaneous items can be camp features: no tooltip read for armour, weapons, trade goods
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if f then
        local ok, _, _, _, _, _, classID = pcall(f, itemID)
        classID = ok and tonumber(Plain(classID))
        if classID and classID ~= 0 and classID ~= 15 then campCache[itemID] = GetTime() + 86400 return nil end
    end
    local text = ItemTooltipText(itemID, bag, slot)
    if not text then bagState.pending = true return nil end
    local t = text:lower()
    local kind = (t:find("campfire nearby", 1, true) and "feature")
        or ((t:find("use:", 1, true) and t:find("campfire", 1, true)) and "flame") or nil
    campCache[itemID] = kind or (GetTime() + 3600)
    return kind
end
local function IsCampExtra(itemID, bag, slot) return ns.CampKind(itemID, bag, slot) == "feature" end

-- How many XP food items you carry, and the name of the one you have most of.
local function XPFoodInBags()
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil end
    local total, best, bestN, bestID, byID, list = 0, nil, 0, nil, {}, {}
    local camp, campByID = {}, {}
    local flames, flameByID = {}, {}
    local slots = 0
    for bag = 0, 4 do
        local okN, n = pcall(C.GetContainerNumSlots, bag)
        slots = slots + (okN and tonumber(Plain(n)) or 0)
        for slot = 1, (okN and tonumber(Plain(n)) or 0) do
            local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
            local id = ok and type(info) == "table" and not Secret(info) and Plain(info.itemID)
            local kind = type(id) == "number" and ns.CampKind(id, bag, slot)
            if kind then
                local count = tonumber(Plain(info.stackCount)) or 1
                local byID, list = campByID, camp
                if kind == "flame" then byID, list = flameByID, flames end
                local e = byID[id]
                if not e then
                    e = { id = id, name = Plain(info.itemName) or ItemName(id, "Camp item"), count = 0 }
                    byID[id], list[#list + 1] = e, e
                end
                e.count = e.count + count
            elseif type(id) == "number" and IsXPFood(id, bag, slot) then
                local count = tonumber(Plain(info.stackCount)) or 1
                total = total + count
                local e = byID[id]
                if not e then
                    e = { id = id, name = Plain(info.itemName) or ItemName(id, "XP food"), count = 0 }
                    byID[id], list[#list + 1] = e, e
                end
                e.count = e.count + count
                if e.count > bestN then   -- (all its stacks together)
                    best, bestN, bestID = Plain(info.itemName) or (GetItemInfo and Plain((GetItemInfo(id)))), e.count, id
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.count > b.count end)
    if slots == 0 then return nil end   -- the bags aren't there yet (a loading screen): can't tell
    return total, best, bestID, list, camp, flames
end

-- Icons for the XP boosts strip: the item's or the buff's own icon, or a stock one if it isn't loaded yet.
local function ItemIcon(id)
    local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    if not (f and id) then return nil end
    local ok, t = pcall(f, id)
    t = ok and Plain(t)
    return (type(t) == "number" or type(t) == "string") and t or nil
end
local function SpellIcon(id)
    local f = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
    if not f then return nil end
    local ok, t = pcall(f, id)
    t = ok and Plain(t)
    return (type(t) == "number" or type(t) == "string") and t or nil
end

local function Clock(sec)
    sec = math.max(0, math.floor(sec or 0))
    if sec >= 3600 then return ("%d:%02d:%02d"):format(sec / 3600, (sec % 3600) / 60, sec % 60) end
    return ("%d:%02d"):format(sec / 60, sec % 60)
end
ns.Clock = Clock
ns.ItemIcon = ItemIcon
ns.ItemName = ItemName
ns.IsXPFood = IsXPFood                 -- (Prices.lua marks it)
ns.ItemTooltipText = ItemTooltipText   -- (the plain item's text, safely: the eating tiles read a food's with it)

-- Warnings when a boost has run out (or a wait is over): a raid-warning line mid-screen, a sound and chat.
-- Not in combat (it waits until the fight is over) and not when you've just died. A buff's (kind "buff": a buff or a
-- boost running out, or done): its sound only when "Sound with it" is ticked (normal) – the line and chat either way.
local lastBoost, pendingWarn, fedGone = nil, {}, nil
local function Warn(msg, kind)
    Print("|cffffd100" .. msg .. "|r")
    ns.Safe("mid-screen line", ns.Notice, msg, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.82, b = 0 })
    if kind == "buff" and db and db.buffSound == false then return end
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.RAID_WARNING, "Master") end
end

-- Good news (a buff is done): green mid-screen, a softer sound. (On ns: the main chunk is at the locals limit.)
function ns.Done(msg)
    Print("|cff40ff40" .. msg .. "|r")
    ns.Safe("mid-screen line", ns.Notice, msg, { r = 0.25, g = 1, b = 0.35 })
    if db and db.buffSound == false then return end
    local snd = SOUNDKIT and (SOUNDKIT.IG_QUEST_LIST_COMPLETE or SOUNDKIT.RAID_WARNING)
    if PlaySound and snd then pcall(PlaySound, snd, "Master") end
end

-- In a city or an inn (resting) the XP and buff warnings keep quiet: they're for when you're out playing.
function ns.QuietHere()
    return db and db.warnInCity ~= true and IsResting and Plain(IsResting()) == true
end

local function CheckBoosts(now)
    -- right after a loading screen auras and bags can read empty for a moment: no news from that; nor from a fight
    -- (buffs can read hidden there): it's compared with the last good look afterwards
    if bagState.loadingUntil and GetTime() < bagState.loadingUntil then return end
    if now.unsure then return end
    local was = lastBoost
    lastBoost = now
    if not was then return end
    -- (the warnings off: nothing is said – but an XP food's own buff is still learned, below: the list needs it)
    local warn = db.levelWarn ~= false
    if Plain(UnitIsDeadOrGhost("player")) == true then return end
    local function gone(k) return was[k] and not now[k] end
    if warn then
        -- done: you can stop eating / get up / the tent has worked (shown at once, in town too: you just did it).
        -- Only for what you just did: after a loading screen (a portal) the buffs can read missing for a moment and
        -- come back – that's not news. Well Fed comes from eating; the bag's stacks build one at a time (0 -> 3 is
        -- a bad read); a new Boosted Rest has almost its full hour left.
        local ate = now.eating or was.eating or ns.eatWatch
        if now.fed and not was.fed and ate and not fedGone then
            ns.Done("Well Fed gives +5% XP from kills for 15 min. You can stop eating.")
        elseif now.fed and not was.fed and ate and fedGone then
            ns.Done("Well Fed is topped up again for 15 min.")
        end
        if (now.restedStacks or 0) >= 3 and (was.restedStacks or 0) >= 1 and (was.restedStacks or 0) < 3 then
            ns.Done("Well-Rested is at 3/3, the full +3% XP. You can get up.")
        end
        if now.boost and not was.boost and (now.boostLeft or 0) > 3300 then
            ns.Done("The tent is done and Boosted Rest is on" .. (now.restedPct and (", with " .. now.restedPct .. "% rested XP") or "") .. ".")
        end
        -- Well Fed gone: eating a new dish takes the old one away and gives the new one 10 seconds later, so wait 20
        -- seconds (and while you're eating) before saying it's run out.
        if gone("fed") then
            fedGone = GetTime()
            if C_Timer then C_Timer.After(21, function() statusCache.dirty = true; if ns.LevelStatus then ns.Safe("xp boosts", ns.LevelStatus) end end) end
        end
        if now.fed or now.eating then fedGone = nil end
        if fedGone and GetTime() - fedGone >= 20 then
            fedGone = nil
            pendingWarn.fed = now.food and now.food > 0 and ("Well Fed has run out. Eat " .. (now.foodName or "XP food") .. ".")
                or "Well Fed has run out, and you have no XP food in your bags!"
        end
    end
    -- An XP food whose Well Fed is called something else (or says it differently): the long buff that came while you
    -- ate it (XP food gone from your bags, or eaten through the XP icon) – and Well Fed not seen – is learned as its
    -- Well Fed, once.
    local E = ns.eatWatch
    if now.eating and not was.eating then
        E = { food = was.food, long = was.long or {} }
        ns.eatWatch = E
    end
    if E then
        if not now.eating and not E.done then E.done = GetTime() end
        local ateXP = ((now.food or 0) < (E.food or 0)) or (ns.foodUsedAt and GetTime() - ns.foodUsedAt < 90)
        if E.done and GetTime() - E.done > 40 then
            ns.eatWatch = nil
        elseif ateXP and not now.fed then
            for sid, nm in pairs(now.long or {}) do
                if not E.long[sid] and sid ~= WELL_RESTED and sid ~= BOOSTED_REST then
                    if type(db.xpBuffs) ~= "table" then db.xpBuffs = {} end
                    db.xpBuffs[sid] = nm
                    ns.eatWatch = nil
                    statusCache.dirty = true
                    Print("|cff40ff40" .. nm .. "|r is your XP food's buff. WatchX knows it from now on.")
                    break
                end
            end
        end
    end
    if not warn then return end
    -- the last XP food: said once you stop eating (the count drops while you still sit and eat it)
    if ((was.food or 0) > 0 or was.foodOut) and (now.food or 0) == 0 then now.foodOut = true end
    if now.foodOut and not now.eating then
        if not pendingWarn.fed then pendingWarn.food = "You've used your last XP food. Cook or buy more." end
        now.foodOut = nil
    end
    -- gone only when it stays gone for a while (a new stack or a renewal can take it off for a moment)
    local G = ns.boostGone or {}
    ns.boostGone = G
    for _, k in ipairs({ "rested", "boost" }) do
        if now[k] then G[k] = nil elseif was[k] and not G[k] then G[k] = GetTime() end
    end
    if G.rested and GetTime() - G.rested >= 15 then G.rested = nil; pendingWarn.bag = "Well-Rested (Sleeping Bag) has run out." end
    if G.boost and GetTime() - G.boost >= 15 then
        G.boost = nil
        if now.lowRested then pendingWarn.tent = "The Camp Tent works again, as your rested XP is under 5%." end
    end
    if gone("bagCd") and not now.rested then pendingWarn.bagReady = "Your Cozy Sleeping Bag is ready again." end
    if InCombatLockdown() then return end
    if ns.QuietHere() then wipe(pendingWarn) return end   -- in town: nothing to say
    -- only what's still true now (it may have come back since it was noted)
    if now.fed or now.eating then pendingWarn.fed = nil end
    if now.rested then pendingWarn.bag = nil end
    if now.boost then pendingWarn.tent = nil end
    if now.bagCd then pendingWarn.bagReady = nil end
    if (now.food or 0) > 0 then pendingWarn.food = nil end
    for k, msg in pairs(pendingWarn) do
        Warn(msg, "buff")
        pendingWarn[k] = nil
    end
end

-- The XP boosts: { { state = "ok" | "todo" | "wait" | "info", name, icon, text, tip, timer, count }, ... }, or nil
-- at max level. name = the tooltip title, text = how it stands, timer = seconds left, count = a number on the icon.
-- The bags again: when they changed (at most once a second), after 15 s while an item's text wasn't loaded
-- yet, and every 2 minutes anyway.
local foodCache = {}
local function ReadBags()
    local now = GetTime()
    if bagState.loadingUntil and now < bagState.loadingUntil then return end   -- just after a loading screen
    local since = now - bagState.at
    if not ((bagState.dirty and since >= 1) or (bagState.pending and since >= 15) or since >= 120) then return end
    bagState.dirty, bagState.pending, bagState.at = false, false, now
    wipe(countCache)
    local fresh = { XPFoodInBags() }
    if fresh[1] == nil and foodCache and foodCache[1] then bagState.pending = true return end   -- keep the last good one
    foodCache = fresh
end

function ns.LevelDirty() statusCache.dirty = true; bagState.dirty = true end

-- ---------------------------------------------------------------- what you can make (XP boosts)
-- When you open a profession, the recipes that make XP things (camp tent, campfires, camp features, XP food) are
-- kept for that character. The XP icons then also show what you can make when you have none: how many you have
-- the reagents for, or what's missing, and a click opens the profession. Its own function: the main chunk is
-- close to Lua's 200-locals limit.
(function()
    local CRAFT_PROFS = { "Cooking", "Leatherworking", "Tailoring", "Engineering", "Blacksmithing", "Alchemy",
        "Woodworking", "Survival" }
    local function CharKey()
        local n = Plain(UnitName("player"))
        return type(n) == "string" and n or "?"
    end
    local function Mine()
        db.recipes = db.recipes or {}
        local k = CharKey()
        db.recipes[k] = db.recipes[k] or { items = {}, profs = {} }
        return db.recipes[k]
    end
    local function LinkID(link)
        link = Plain(link)
        return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
    end
    local function Kind(id)
        for _, c in ipairs(CAMPFIRES) do if c[1] == id then return "fire" end end
        if id == CAMP_TENT or CAMP_KNOWN[id] then return "tent" end
        if IsCampExtra(id) then return "tent" end
        if IsXPFood(id) then return "food" end
    end

    -- The modern profession window (C_TradeSkillUI, what WoW Forever has): recipe IDs and their schematics.
    local function ScanModern()
        local T = C_TradeSkillUI
        local base = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
        local prof = Plain(type(base) == "table" and base.professionName)
        if type(prof) ~= "string" or prof == "" then return end
        if T.IsTradeSkillLinked and Plain(T.IsTradeSkillLinked()) == true then return end   -- someone else's
        if T.IsTradeSkillGuild and Plain(T.IsTradeSkillGuild()) == true then return end     -- a guild view
        if T.IsNPCCrafting and Plain(T.IsNPCCrafting()) == true then return end             -- an NPC's
        local found, learned = {}, 0
        for _, rid in ipairs(T.GetAllRecipeIDs() or {}) do
            local okI, info = pcall(T.GetRecipeInfo, rid)
            local okS, sch = false, nil
            if okI and type(info) == "table" and info.learned then
                learned = learned + 1
                okS, sch = pcall(T.GetRecipeSchematic, rid, false)
            end
            if okS and type(sch) == "table" then
                local id = tonumber(Plain(sch.outputItemID))
                local what = id and Kind(id)
                if what then
                    local reagents = {}
                    for _, slot in ipairs(sch.reagentSlotSchematics or {}) do
                        local r1 = slot.reagents and slot.reagents[1]
                        local rid2 = r1 and tonumber(Plain(r1.itemID))
                        if rid2 and (slot.reagentType == nil or slot.reagentType == 1) then
                            reagents[#reagents + 1] = { id = rid2, name = ItemName(rid2, "reagent"),
                                count = tonumber(Plain(slot.quantityRequired)) or 1 }
                        end
                    end
                    found[id] = { prof = prof, name = Plain(info.name) or ItemName(id, "?"), kind = what, reagents = reagents }
                end
            end
        end
        return prof, found, learned
    end

    -- Keep what was found. A list that isn't all there yet (fewer recipes than last time – still loading, or the
    -- window closed) only adds; nothing you know is ever taken away by an empty or half list.
    local function Keep(mine, prof, found, seen)
        if seen <= 0 then return end
        mine.seen = mine.seen or {}
        local full = seen >= (mine.seen[prof] or 0)
        if full then
            mine.seen[prof] = seen
            for id, r in pairs(mine.items) do if r.prof == prof and not found[id] then mine.items[id] = nil end end
        end
        for id, r in pairs(found) do mine.items[id] = r end
        mine.profs[prof] = time()
        ns.LevelDirty()
    end

    local function Scan()
        local mine = Mine()
        local prof, found
        if C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeSchematic then
            local seen
            prof, found, seen = ScanModern()
            if prof then Keep(mine, prof, found, seen or 0) return end
        end
        if not (GetNumTradeSkills and GetTradeSkillInfo and GetTradeSkillItemLink) then return end
        prof = Plain(GetTradeSkillLine and (GetTradeSkillLine()))
        if type(prof) ~= "string" or prof == "" or prof == "UNKNOWN" then return end
        found = {}
        local seen = 0
        for i = 1, (tonumber(Plain(GetNumTradeSkills())) or 0) do
            local ok, name, kind = pcall(GetTradeSkillInfo, i)
            name, kind = Plain(name), Plain(kind)
            if ok and type(name) == "string" and kind ~= "header" then
                seen = seen + 1
                local id = LinkID(GetTradeSkillItemLink(i))
                local what = id and Kind(id)
                if what then
                    local reagents = {}
                    for j = 1, (tonumber(Plain(GetTradeSkillNumReagents and GetTradeSkillNumReagents(i))) or 0) do
                        local rName, _, rCount = GetTradeSkillReagentInfo(i, j)
                        reagents[#reagents + 1] = { id = LinkID(GetTradeSkillReagentItemLink and GetTradeSkillReagentItemLink(i, j)),
                            name = Plain(rName), count = tonumber(Plain(rCount)) or 1 }
                    end
                    found[id] = { prof = prof, name = name, kind = what, reagents = reagents }
                end
            end
        end
        Keep(mine, prof, found, seen)
    end

    ns.ScanRecipes = Scan

    -- The things you can make for one icon ("tent": tent, campfires, camp features; "food"), not the ones you
    -- already carry. { id, name, count = 0, fire, craft = { prof, can, missing } }, the ones you can make first.
    function ns.CraftOptions(kind, have)
        local list = {}
        local mine = db and db.recipes and db.recipes[CharKey()]
        if not mine then return list end
        for id, r in pairs(mine.items) do
            if (r.kind == kind or (kind == "tent" and r.kind == "fire")) and not (have and have[id]) then
                local can, miss = nil, {}
                for _, g in ipairs(r.reagents or {}) do
                    local n = g.id and ItemCount(g.id) or 0
                    local k = math.floor(n / math.max(1, g.count))
                    can = can and math.min(can, k) or k
                    if n < g.count then miss[#miss + 1] = (g.count - n) .. " " .. (g.name or "?") end
                end
                list[#list + 1] = { id = id, name = r.name or ItemName(id, "?"), count = 0, fire = r.kind == "fire" or nil,
                    craft = { prof = r.prof, can = can or 0, missing = table.concat(miss, ", ") } }
            end
        end
        table.sort(list, function(a, b)
            if (a.craft.can > 0) ~= (b.craft.can > 0) then return a.craft.can > 0 end
            return a.name < b.name
        end)
        return list
    end

    -- Professions you have that WatchX hasn't seen open yet (it can't read recipes before that).
    function ns.UnseenProfessions()
        local out = {}
        local mine = db and db.recipes and db.recipes[CharKey()]
        local want = {}
        for _, p in ipairs(CRAFT_PROFS) do want[p] = true end
        if GetProfessions and GetProfessionInfo then   -- modern
            local idx = { GetProfessions() }
            for i = 1, 6 do   -- (nil where you have none – archaeology – so not ipairs: it would stop there)
                local ok, name = false, nil
                if idx[i] then ok, name = pcall(GetProfessionInfo, idx[i]) end
                name = ok and Plain(name)
                if type(name) == "string" and want[name] and not (mine and mine.profs[name]) then out[#out + 1] = name end
            end
            return out
        end
        if not (GetNumSkillLines and GetSkillLineInfo) then return out end
        for i = 1, (tonumber(Plain(GetNumSkillLines())) or 0) do
            local ok, name, isHeader = pcall(GetSkillLineInfo, i)
            name = ok and Plain(name)
            if type(name) == "string" and not isHeader and want[name] and not (mine and mine.profs[name]) then
                out[#out + 1] = name
            end
        end
        return out
    end

    if CreateFrame then
        local ev = CreateFrame("Frame")
        -- (TRADE_SKILL_UPDATE / LIST_UPDATE keep coming while you craft: not those)
        for _, e in ipairs({ "TRADE_SKILL_SHOW", "TRADE_SKILL_DATA_SOURCE_CHANGED" }) do
            pcall(ev.RegisterEvent, ev, e)
        end
        local queued
        ev:SetScript("OnEvent", function()
            if queued or not db then return end
            queued = true
            -- a moment later (the list fills in), and once more for item text that wasn't loaded yet
            C_Timer.After(0.5, function() queued = nil; ns.Safe("recipes", Scan) end)
            C_Timer.After(3, function() ns.Safe("recipes", Scan) end)
        end)
    end
end)()


if CreateFrame then
    local bagEvents = CreateFrame("Frame")
    for _, e in ipairs({ "BAG_UPDATE_DELAYED", "BAG_UPDATE", "PLAYER_ENTERING_WORLD", "TOYS_UPDATED",
                         "PLAYER_LEVEL_UP", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "GET_ITEM_INFO_RECEIVED",
                         "PLAYER_REGEN_ENABLED" }) do
        pcall(bagEvents.RegisterEvent, bagEvents, e)
    end
    -- your auras only (all units' would wake this for every nameplate in a busy city)
    if not pcall(bagEvents.RegisterUnitEvent, bagEvents, "UNIT_AURA", "player") then
        pcall(bagEvents.RegisterEvent, bagEvents, "UNIT_AURA")
    end
    if not pcall(bagEvents.RegisterUnitEvent, bagEvents, "UNIT_SPELLCAST_SUCCEEDED", "player") then
        pcall(bagEvents.RegisterEvent, bagEvents, "UNIT_SPELLCAST_SUCCEEDED")
    end
    local timed = ns.Timed(function(_, event, unit, _, spellID)
        if event == "UNIT_SPELLCAST_SUCCEEDED" then
            if unit == "player" and ns.OnCampCast then pcall(ns.OnCampCast, spellID) end
        elseif event == "UNIT_AURA" then
            -- your buffs changed: they're read again (each read makes a new table per buff, so not every second)
            -- (in a fight they aren't read at all – the look after it catches up: nothing to work out again for each proc)
            if unit == "player" then
                if not ns.AurasUnsure() then statusCache.dirty = true end
                ns.auraGen = (ns.auraGen or 0) + 1
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            ns.combatEnd = GetTime()
            if C_Timer then C_Timer.After(3.2, function() statusCache.dirty = true; ns.auraGen = (ns.auraGen or 0) + 1 end) end   -- a good look then
        elseif event == "PLAYER_XP_UPDATE" or event == "UPDATE_EXHAUSTION" or event == "PLAYER_LEVEL_UP" then
            statusCache.dirty = true
        else
            -- after a loading screen (an instance, a /reload) the bags can read empty for a moment: wait a little
            if event == "PLAYER_ENTERING_WORLD" then bagState.loadingUntil = GetTime() + 5; ns.auraGen = (ns.auraGen or 0) + 1 end
            bagState.dirty, statusCache.dirty = true, true
        end
    end, "bags & XP events")
    bagEvents:SetScript("OnEvent", function(self, event, ...)
        -- item text arriving (it can come by the hundred at an auction house): only a flag, nothing timed
        if event == "GET_ITEM_INFO_RECEIVED" then
            if bagState.pending then bagState.dirty = true end   -- an item's text we waited for has come
            return
        end
        timed(self, event, ...)
    end)
end

-- A campfire close by: a "...Campfire" buff on you, or one you put down here less than 10 minutes ago.
local campFire = {}
local function PlayerPos()
    -- (asked for every enemy in sight each second: worked out once a quarter second)
    local c, t = ns.posMemo, GetTime()
    if c and t - c.at < 0.25 then return c.m, c.x, c.y end
    c = c or {}
    ns.posMemo = c
    c.at, c.m, c.x, c.y, c.s = t, nil, nil, nil, nil
    if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return end
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = ok and Plain(map)
    if type(map) ~= "number" then return end
    local ok2, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok2 or type(pos) ~= "table" then return end
    local x, y = Plain(pos.x), Plain(pos.y)
    if type(x) ~= "number" or type(y) ~= "number" then return end
    c.m, c.x, c.y = map, x, y
    return map, x, y
end

ns.PlayerPos = PlayerPos
-- Your spot on the map as "45,62" (nil in dungeons and where the map has none).
function ns.Coords()
    local map, x, y = PlayerPos()
    if not (map and x and y) or (x == 0 and y == 0) then return nil end
    local c = ns.posMemo
    if c and c.s and c.x == x and c.y == y then return c.s end
    local s = ("%d,%d"):format(math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5))
    if c and c.x == x and c.y == y then c.s = s end
    return s
end
-- Where a player was last seen: "Arathi Highlands 45,62" (or just the zone, or nil).
function ns.WhereSeen(r)
    if not r then return nil end
    local w = (r.zone or "") .. (r.pos and ((r.zone and " " or "") .. r.pos) or "")
    return w ~= "" and w or nil
end

function ns.CampFireNear()
    if auraCache.found and auraCache.found.campfire then return true end
    if not campFire.at or GetTime() - campFire.at > 600 then return false end
    local map, x, y = PlayerPos()
    -- a few yards only (0.01 of a zone map was ~30 yards: too far for the fire to count)
    if map and campFire.map and (map ~= campFire.map or math.abs(x - campFire.x) + math.abs(y - campFire.y) > 0.0035) then
        return false   -- walked away from it
    end
    return true
end

local fireSpells
local function IsFireSpell(spellID)
    if not fireSpells then
        fireSpells = {}
        local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
        for _, c in ipairs(CAMPFIRES) do
            local ok, name, sid = pcall(get or function() end, c[1])
            name, sid = ok and Plain(name), ok and Plain(sid)
            if type(sid) == "number" then fireSpells[sid] = true end
            if type(name) == "string" then fireSpells[name] = true end
            fireSpells[c[2]] = true
        end
    end
    spellID = Plain(spellID)
    return spellID and (fireSpells[spellID] or fireSpells[SpellName(spellID) or ""]) and true or false
end

-- Seconds since you lit a fire right here (within 10 minutes), or nil.
function ns.CampFireLit()
    if not campFire.at or GetTime() - campFire.at > 600 then return nil end
    if ns.CampFireNear and not ns.CampFireNear() then return nil end
    return GetTime() - campFire.at
end

function ns.OnCampCast(spellID)
    -- the sleeping bag: the stacks come one a minute from now (the meal & camp timer counts them down)
    local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    local ok, bname, bsid = pcall(get or function() end, SLEEPING_BAG)
    local sid = Plain(spellID)
    if ok and sid and (Plain(bsid) == sid or (type(bname) == "string" and SpellName and SpellName(sid) == Plain(bname))) then
        ns.bagStart = GetTime()
        if ns.RefreshEating then ns.Safe("eating timer", ns.RefreshEating) end
    end
    if not IsFireSpell(spellID) then return end
    campFire.at = GetTime()
    campFire.map, campFire.x, campFire.y = PlayerPos()
    statusCache.dirty = true
end

-- Worked out again after a change to your buffs, bags or XP (but never more than three times a second), else every
-- 5 seconds: the bars refresh on lots of events, and each look makes new tables. The icons' clocks count down by
-- themselves in between (row.ends).
local ComputeLevelStatus
function ns.LevelStatus()
    local since = GetTime() - statusCache.at
    if since < 5 and not (statusCache.dirty and since >= 0.3) then return statusCache.rows end
    statusCache.rows = ComputeLevelStatus()
    statusCache.at, statusCache.dirty = GetTime(), false
    ns.levelVersion = (ns.levelVersion or 0) + 1   -- the icons repaint when this changes
    return statusCache.rows
end

ComputeLevelStatus = function()
    local level = tonumber(Plain(UnitLevel("player"))) or 0
    if level <= 0 or level >= ns.MaxLevel() then return nil end
    ReadBags()
    -- in a fight (and a moment either side of it) buffs can read hidden: the last good look is used then, and a
    -- look that couldn't make out every buff never replaces a good one
    local unsure = ns.AurasUnsure()
    -- read again only when something changed (UNIT_AURA, bags, XP, a fight ended) or it's 10 s old: the times count
    -- down from the last read (each read makes a new table for every buff on you)
    local stale = statusCache.dirty or not auraCache.found or GetTime() - auraCache.at >= 10
    if stale and (not unsure or not auraCache.found) then
        local ok, found = pcall(ReadAuras)
        if ok and not (found.unreadable and auraCache.found) then auraCache.found, auraCache.at = found, GetTime() end
    end
    local passed = GetTime() - auraCache.at
    local function aura(id)
        local a = auraCache.found and auraCache.found[id]
        if not a then return nil end
        local left = a.left and a.left - passed
        if left and left <= 0 then return nil end
        return { left = left, stacks = a.stacks }
    end
    local rows, seen = {}, {}
    seen.unsure = (unsure or (auraCache.found and auraCache.found.unreadable)) and true or nil   -- no news from this look
    seen.eating = auraCache.found and auraCache.found.eating or nil
    seen.long = auraCache.found and auraCache.found.long or nil
    local name, icon, slot, use, options
    local function add(state, text, tip, timer, count)
        rows[#rows + 1] = { state = state, name = name, icon = icon, text = text, tip = tip, timer = timer,
            ends = timer and (GetTime() + timer) or nil,   -- (the icons count down from this between two looks)
            count = (count and count > 0) and tostring(count) or nil, slot = slot, use = use, options = options }
    end
    local picks = type(db.levelPick) == "table" and db.levelPick or {}
    -- the one you chose (right-click menu) if you still have it, else the first
    local function Pick(key, opts)
        for _, o in ipairs(opts) do if o.id == picks[key] then return o end end
        return opts[1]
    end

    -- Camp Tent (rested itself isn't listed: the XP bar shows it)
    local xpMax = tonumber(Plain(UnitXPMax("player"))) or 0
    local rested = tonumber(Plain(GetXPExhaustion and GetXPExhaustion())) or 0
    local pct = xpMax > 0 and rested / xpMax * 100 or 0
    seen.lowRested = pct < 5
    seen.restedPct = math.floor(pct + 0.5)
    local tentTip = "Light a campfire (Cooking: Simple Wood + Flint and Tinder), put a Camp Tent by it and sit a "
        .. "minute: rested goes up to 5% of a level, for everyone sitting there. Then Boosted Rest blocks another tent "
        .. "for 1 hour. Made with Leatherworking 20 (5 Light Leather) – a friend's tent works too.\n\nRested: kills "
        .. "give double XP until it's spent. It also builds while you're logged out in an inn or a city."
    local boost = aura(BOOSTED_REST)
    local tents = ItemCount(CAMP_TENT)
    seen.boost = boost and true or nil
    seen.boostLeft = boost and boost.left or nil
    name, icon, slot = "Camp Tent", ItemIcon(CAMP_TENT) or SpellIcon(BOOSTED_REST) or "Interface\\Icons\\Spell_Fire_Fire", "tent"
    -- what you carry: campfires, and the camp features (the tent first) – one feature per player per hour
    local fires, feats = {}, {}
    if tents > 0 then feats[1] = { id = CAMP_TENT, name = ItemName(CAMP_TENT, "Camp Tent"), count = tents } end
    for _, c in ipairs(CAMPFIRES) do
        local n = ItemCount(c[1])
        if n > 0 then fires[#fires + 1] = { id = c[1], name = ItemName(c[1], c[2]), count = n, fire = true } end
    end
    for _, c in ipairs(CAMP_FEATURES) do
        local n = ItemCount(c[1])
        if n > 0 then feats[#feats + 1] = { id = c[1], name = ItemName(c[1], c[2]), count = n } end
    end
    for _, e in ipairs(foodCache[5] or {}) do feats[#feats + 1] = { id = e.id, name = e.name, count = e.count } end
    -- and what you throw on the fire (Pouch of Violet Dust): pick it from the menu, a click uses it
    for _, e in ipairs(foodCache[6] or {}) do feats[#feats + 1] = { id = e.id, name = e.name, count = e.count, flame = true } end
    for _, id in ipairs(ns.FLAME_TOYS) do   -- …or a toy of yours (not in your bags: used by its name)
        local _, isToy = ItemCount(id)
        if isToy then
            local okT, _, tn = pcall(C_ToyBox and C_ToyBox.GetToyInfo or function() end, id)
            tn = okT and Plain(tn)
            feats[#feats + 1] = { id = id, name = type(tn) == "string" and tn ~= "" and tn or ItemName(id, "Pouch of Violet Dust"),
                count = 1, flame = true, toy = true }
        end
    end
    options = {}
    for _, o in ipairs(fires) do options[#options + 1] = o end
    for _, o in ipairs(feats) do options[#options + 1] = o end
    local have, tentCraft = {}, nil
    for _, o in ipairs(options) do have[o.id] = true end
    for _, o in ipairs(ns.CraftOptions and ns.CraftOptions("tent", have) or {}) do
        options[#options + 1] = o
        if o.id == CAMP_TENT then tentCraft = o end
    end
    -- a click puts down the fire first (unless there's one close by), the next click your camp feature
    local fire, feat = Pick("fire", fires), Pick("tent", feats)
    local near = ns.CampFireNear()
    use = (fire and not near) and fire or feat or fire
    if not use and tents == 0 and tentCraft then use = tentCraft end   -- none: make one
    local picks = {}
    if fire then picks[fire.id] = true end
    if feat then picks[feat.id] = true end
    if use and not boost and pct < 5 then icon = ItemIcon(use.id) or icon end
    local how = ""
    if use and use.fire and feat then how = " Click: " .. use.name .. " first, then click again for " .. feat.name .. "."
    elseif use and use.fire then how = " Click: " .. use.name .. " (you have no tent)."
    elseif use and use.craft then
        how = " You can make one with " .. use.craft.prof .. (use.craft.can > 0 and (" (reagents for " .. use.craft.can .. ")")
            or (use.craft.missing ~= "" and (" – missing " .. use.craft.missing) or "")) .. ". Click: open " .. use.craft.prof .. "."
    elseif use then how = " Click: " .. use.name .. (near and " (there's a campfire close by)." or ".") end
    -- the camp feature (they share one hour) or the fire you'd put down: on cooldown?
    local cdItem = (feat and not feat.craft and feat) or (use and not use.craft and use) or nil
    local cs, cd = nil, nil
    if cdItem then cs, cd = ns.ItemCooldown(cdItem.id) end
    local cdLeft = cs and math.max(0, cs + cd - GetTime()) or 0
    if boost then
        add("wait", "Boosted Rest – you can use another tent when it's gone.", tentTip, boost.left)
    elseif cdLeft > 0 and pct < 5 then
        add("wait", cdItem.name .. " is on cooldown – ready again when the clock runs out"
            .. (cdItem.flame and "." or " (camp features share one hour)."), tentTip, cdLeft)
    elseif pct < 5 then
        add("todo", "Your rested is under 5%." .. ((tents > 0 or (use and use.craft)) and how or " You have no Camp Tent."), tentTip, nil, tents)
    else
        add("ok", ("Not needed – you have %d%% rested."):format(math.floor(pct + 0.5)) .. how, tentTip)
    end
    rows[#rows].picks, rows[#rows].fireNear = picks, near
    rows[#rows].cdStart, rows[#rows].cdDur = cs, cd   -- (the swipe on the icon)

    -- Well Fed, and XP food in your bags
    local food, foodName, foodID, foods = foodCache[1], foodCache[2], foodCache[3], foodCache[4]
    slot, options = "food", {}
    local haveFood = {}
    for _, o in ipairs(foods or {}) do options[#options + 1] = o; haveFood[o.id] = true end
    local cookable = ns.CraftOptions and ns.CraftOptions("food", haveFood) or {}
    for _, o in ipairs(cookable) do options[#options + 1] = o end
    local fpick = Pick("food", options)
    if fpick and fpick.craft and foods and foods[1] then fpick = foods[1] end   -- eat what you have before cooking
    use = fpick
    if fpick then foodName, foodID = fpick.name, fpick.id end
    seen.food, seen.foodName = food, foodName
    local fedTip = "Food that says \"Experience gained from kills is increased by 5%\" gives Well Fed for about "
        .. "15 minutes. Gone when you die; a new dish replaces the old one."
    local fed = aura(WELL_FED)
    seen.fed = fed and true or nil
    local none = food == 0   -- nil: can't tell
    local bagNote = none and "\n|cffff6060No XP food in your bags!|r Cook some, or buy it."
        or (food and food > 0 and ("\nXP food in your bags: " .. food
            .. (#(foods or {}) > 1 and (" (" .. #foods .. " kinds)") or "") .. ".")) or ""
    name = "Well Fed"
    if fed then
        icon = ItemIcon(foodID) or SpellIcon(WELL_FED) or "Interface\\Icons\\Spell_Misc_Food"   -- your food, not the buff
        add((fed.left and fed.left < 120) and "wait" or "ok", "+5% XP from kills." .. bagNote, fedTip, fed.left,
            fpick and fpick.count)
    else
        icon = ItemIcon(foodID) or SpellIcon(WELL_FED) or "Interface\\Icons\\Spell_Misc_Food"
        local cook = none and fpick and fpick.craft
        add("todo", (cook and ("|cffff6060No XP food in your bags|r – you can make " .. fpick.name .. " with " .. cook.prof
                .. (cook.can > 0 and (" (reagents for " .. cook.can .. ")") or (cook.missing ~= "" and (" – missing " .. cook.missing) or ""))
                .. ". Click: open " .. cook.prof .. "."))
            or (none and "|cffff6060No XP food in your bags!|r Cook some, or buy it.")
            or ("Eat " .. (foodName or "XP food") .. (fpick and (" (you have " .. fpick.count .. ").") or ".")),
            fedTip, nil, fpick and not fpick.craft and fpick.count or nil)
    end

    -- Cozy Sleeping Bag
    local bagTip = "Lie on the Cozy Sleeping Bag: Well-Rested, +1% XP for each minute, up to +3%. Once an hour; it "
        .. "stays when you die. Party members can use yours."
    local wr = aura(WELL_RESTED)
    seen.rested = wr and true or nil
    seen.restedStacks = wr and wr.stacks or 0
    -- the extra XP you have now, for the strip: XP food +5 %, the sleeping bag +1 % a stack; rested on top (double
    -- XP from kills while it lasts – the tent fills it)
    ns.levelBonus = { food = fed and 5 or 0, bag = wr and math.max(1, math.min(3, wr.stacks or 1)) or 0,
        rested = seen.restedPct or 0, tent = seen.boost and true or false }
    name, icon, slot = "Cozy Sleeping Bag", ItemIcon(SLEEPING_BAG) or SpellIcon(WELL_RESTED) or "Interface\\Icons\\Spell_Nature_Sleep", "bag"
    local bags, toy = ItemCount(SLEEPING_BAG)
    options = {}
    if bags > 0 then options[1] = { id = SLEEPING_BAG, name = ItemName(SLEEPING_BAG, "Cozy Sleeping Bag"), count = bags, toy = toy } end
    use = options[1]
    local bagS, bagD = nil, nil
    if bags > 0 then bagS, bagD = ns.ItemCooldown(SLEEPING_BAG) end
    if wr then
        local st = math.max(1, math.min(3, wr.stacks))
        icon = ItemIcon(SLEEPING_BAG) or SpellIcon(WELL_RESTED) or icon   -- the bag, not the buff
        -- full, but the bag is ready again: lying on it sets the timer back to 2 hours
        local renew = st >= 3 and bags > 0 and wr.left and wr.left < 6900 and ItemCooldownLeft(SLEEPING_BAG) <= 0
        add((st >= 3 and not renew) and "ok" or "wait", ("Well-Rested %d/3: +%d%% XP."):format(st, st)
            .. (st < 3 and " Keep lying on the bag for the full +3%." or "")
            .. (renew and " |cffffd100The bag is ready: lie on it again to set the timer back to 2 hours.|r" or "")
            .. ((not renew and bagS) and ("\nThe bag is on cooldown – the shade on the icon shows when it's ready.") or ""),
            bagTip, wr.left, st)
        rows[#rows].cdStart, rows[#rows].cdDur = bagS, bagD
    elseif bags > 0 then
        local cd = ItemCooldownLeft(SLEEPING_BAG)
        seen.bagCd = cd > 0 or nil
        if cd > 0 then add("wait", "On cooldown – ready again when the clock runs out.", bagTip, cd)
            rows[#rows].cdStart, rows[#rows].cdDur = bagS, bagD
        else add("todo", "Ready – lie on it for 3 minutes.", bagTip) end
    elseif level >= 14 then
        add("info", "You don't have one yet – a quest chain from level 14.", bagTip .. "\n\nThe chain starts at Alexston "
            .. "Farmstead in Westfall (Alliance) or the Burned-Out Remains in the Barrens (Horde).")
    end
    -- the camp: Camp Benefits and what it gave you, or the minute of sitting for it – shown in the "+%" box
    -- (ns.levelCamp: when it ends, its effects line by line, when the sitting minute ends)
    local cf = auraCache.found or {}
    local campOn = cf.camp and cf.camp.expires - GetTime() > 0
    local sitOn = cf.welcome and cf.welcome.expires - GetTime() > 0
    ns.levelCamp = (campOn or sitOn) and {
        expires = campOn and cf.camp.expires or nil,
        lines = campOn and ns.CampEffects(cf.camp, cf.hour) or nil,
        sitExpires = sitOn and cf.welcome.expires or nil,
    } or nil
    CheckBoosts(seen)
    if ns.Consumables then   -- the elixirs and oils: the ones you ticked, then the rest in one icon
        local ok, r = pcall(ns.Consumables.StripRows)
        if ok then for _, row in ipairs(r) do rows[#rows + 1] = row end else ns.Safe("consumables", error, r) end
    end
    return rows
end

-- ---------------------------------------------------------------- buff warnings
-- A warning (mid-screen, sound, chat) shortly before a buff you care about runs out, and when it has. What to
-- watch: ready-made groups (underwater breathing, potions/elixirs/flasks, your own buffs, buffs from others) and
-- your own list of names or spell IDs. Your auras are hidden in combat on Forever, so they're read out of
-- combat; in a fight it goes by the clock (a buff renewed mid-fight is seen again afterwards).
local BREATH = { ["water breathing"] = true, ["unending breath"] = true, ["underwater breathing"] = true,
    ["greater water breathing"] = true, ["elixir of water breathing"] = true }
local buffTracked = {}   -- lower-case name -> { name, expires, dur, group, soon }

local function ReadBuffs()
    local out = {}
    for i = 1, 40 do
        local name, icon, dur, expires, caster, sid, inst
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            -- (an error part way: the rest unread – an unsure read, not "no more buffs")
            if not ok then out.unreadable = true break end
            if type(a) ~= "table" then break end
            name, icon, dur, expires, caster, sid = a.name, a.icon, a.duration, a.expirationTime, a.sourceUnit, a.spellId
            inst = Plain(a.auraInstanceID)
        elseif UnitAura then
            local ok, n, ic, _, _, d, e, c, _, _, sp = pcall(UnitAura, "player", i, "HELPFUL")
            if not ok or n == nil then break end
            name, icon, dur, expires, caster, sid = n, ic, d, e, c, sp
        else
            break
        end
        name, caster = Plain(name), Plain(caster)
        if name == nil and Plain(sid) ~= nil then   -- the name hidden, the spell ID not: its name from the spell
            local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
            local ok, n = pcall(get or function() end, Plain(sid))
            name = ok and Plain(n) or nil
        end
        if name == nil then out.unreadable = true end   -- there, but hidden: an unsure read
        if type(name) == "string" and name ~= "" then
            out[#out + 1] = { name = name, icon = Plain(icon), dur = tonumber(Plain(dur)) or 0,
                expires = tonumber(Plain(expires)) or 0, caster = type(caster) == "string" and caster or nil,
                sid = tonumber(Plain(sid)), inst = inst }
        end
    end
    return out
end
ns.ReadBuffs = function() local ok, l = pcall(ReadBuffs) return ok and l or {} end

local function KnownSpell(sid)
    if not sid then return false end
    for i = 1, 2 do   -- (no new table each call)
        local f = i == 1 and IsPlayerSpell or IsSpellKnown
        if f then
            local ok, yes = pcall(f, sid)
            if ok and Plain(yes) == true then return true end
        end
    end
    return false
end

-- Is it on your own list? (by name, any case, or spell ID)
function ns.BuffOnList(name, sid)
    local l = type(name) == "string" and name:lower()
    for i, c in ipairs(db.buffCustom or {}) do
        if (tonumber(c) and tonumber(c) == sid) or (type(c) == "string" and c:lower() == l) then return i end
    end
end

-- Buffs that come and go with one of your spells – no warning when they end (Frigid Power: Ice Barrier's, gone with
-- it). Put one on your own list to be warned all the same. (On ns: the main chunk is at the locals limit.)
ns.BUFF_NEVER = { ["frigid power"] = true }

-- Which group a buff is watched by, or nil.
function ns.BuffGroup(a)
    if ns.BuffOnList(a.name, a.sid) then return "custom" end
    local g, l = db.buffGroups or {}, a.name:lower()
    if ns.BUFF_NEVER[l] then return nil end
    if BREATH[l] then return g.breath ~= false and "breath" or nil end
    if (a.dur or 0) <= 0 then return nil end
    -- the XP boosts warn about these themselves (below max level)
    if AURA_NAMES[a.sid] or a.name == "Well Fed" or a.name == "Well-Rested" or a.name == "Boosted Rest" then
        if db.levelWarn ~= false and ns.LevelStatus and (tonumber(Plain(UnitLevel("player"))) or 0) < ns.MaxLevel() then
            return nil
        end
    end
    if a.caster == "player" then
        if not KnownSpell(a.sid) then   -- not a spell of yours: it came from your bags
            return (g.consumables ~= false and a.dur >= 60) and "consumables" or nil
        end
        return (g.own == true and a.dur >= 300) and "own" or nil
    end
    return (g.others == true and a.dur >= 300) and "others" or nil
end

local function BuffMsg(t, left)
    local surface = t.group == "breath" and IsSwimming and Plain(IsSwimming()) == true
    if left then
        return t.name .. " runs out in " .. Clock(left) .. (surface and ". Head for air!" or "!")
    end
    return t.name .. " has run out!" .. (surface and " Get to the surface!" or "")
end

-- A buff that's gone at its time waits a few seconds before the warning: camp buffs (Welcoming Campfire and
-- the camp features) end and come straight back while you sit by the fire. One that comes back like that renews
-- by itself: no "runs out in" warnings for it this session.
local BUFF_GRACE = 10

-- Can WatchX trust a look at your buffs right now? Not in a fight, nor in the first seconds after one (buffs can
-- read hidden then, and an empty look would say everything ran out). On ns: the main chunk is at the locals limit.
function ns.AurasUnsure()
    if ns.AurasHidden() or Plain(UnitAffectingCombat("player")) == true then return true end
    return ns.combatEnd ~= nil and GetTime() - ns.combatEnd < 3
end
local buffPendingGone, buffSelfRenew = {}, {}

local function BuffGoneNow(k, t, now)
    buffTracked[k] = nil
    buffPendingGone[k] = { t = t, at = now }
end

-- Your own list: a buff on it that you can cast yourself (Fortitude, Inner Fire, an armor) is also said when you
-- don't have it: after dying, logging in, Inner Fire's charges used up. Out of a fight, once it's been missing a few
-- seconds (a loading screen or a res can read empty for a moment); one line for all of them, again every 5 minutes
-- while they're still missing. Not underwater breathing (that's for swimming), nor a buff you can't cast (a world
-- buff: that one is said when it runs out), nor one on your Rebuff icons (its icon shows it). Another's version counts
-- (Prayer of Fortitude for Fortitude). As it comes, they're icons instead (Rebuff icons: pulsing, a click casts it,
-- seen in game: a priest's list had Fortitude and Inner Fire, the mage's icons were what was looked for); the line in
-- chat is for when they're switched off.
do   -- (its own block: the main chunk is at Lua's 200 locals)
local missSince, missSaid = {}, {}
local MISS_WAIT, MISS_AGAIN = 5, 300
-- (second answer true: a spell you know whose name the game hasn't got yet – not an answer to keep)
local function Castable(c)   -- a list entry -> its name if it's a spell you know
    local id = tonumber(c)
    if id then
        local n = SpellName(id)
        if KnownSpell(id) then return n, n == nil end
        return n and ns.KnownSpellName and ns.KnownSpellName(n) or nil, n == nil
    end
    return ns.KnownSpellName and ns.KnownSpellName(c) or nil
end
-- the ones on it you can cast, as the game writes them (also Rebuff icons' extra lines). Asked each second and at
-- each look at the Rebuff icons: the answer is kept (ns.castMemo) till the list is another or your spells change
-- (SPELLS_CHANGED, a talent, into the world). The table is the kept one: not to be changed by who asks.
function ns.OwnBuffCastables()
    local t, seen = {}, {}
    if not db or type(db.buffCustom) ~= "table" then return t end
    local src, memo = db.buffCustom, ns.castMemo
    local n = #src
    if memo and memo.src == src and memo.n == n then
        local same = true
        for i = 1, n do if memo[i] ~= src[i] then same = false break end end
        if same then return memo.list end
    end
    local unsure = false
    for _, c in ipairs(src) do
        local nm, soon = Castable(c)
        if soon then unsure = true end
        local k = nm and nm:lower()
        if k and not seen[k] and not BREATH[k] and not ns.BUFF_NEVER[k] then seen[k] = true; t[#t + 1] = nm end
    end
    if unsure then ns.castMemo = nil return t end
    memo = { src = src, n = n, list = t }
    for i = 1, n do memo[i] = src[i] end
    ns.castMemo = memo
    return t
end
do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "LEARNED_SPELL_IN_TAB", "PLAYER_TALENT_UPDATE",
            "CHARACTER_POINTS_CHANGED" }) do
        pcall(f.RegisterEvent, f, e)   -- (not every client has each of them)
    end
    f:SetScript("OnEvent", function() ns.castMemo = nil end)
end
-- they show as Rebuff icons ("An icon when one is missing", the icons on): an icon, no line in chat
function ns.OwnBuffIcons()
    return db ~= nil and db.buffWarn ~= false and db.buffMissIcon ~= false and db.rebuffOn ~= false
end
function ns.MissingBuffsReset() wipe(missSince); wipe(missSaid) end
function ns.MissingBuffSaid(k, now) missSaid[k] = now end   -- (its "has run out" was just said)
function ns.CheckMissingBuffs(list, now)
    if db.buffMissing == false or not db.buffCustom or #db.buffCustom == 0 or ns.OwnBuffIcons() then
        ns.MissingBuffsReset()
        return
    end
    if bagState.loadingUntil and now < bagState.loadingUntil then return end   -- (just through a loading screen)
    local have = {}
    for _, a in ipairs(list) do have[a.lk or a.name:lower()] = true end
    local seen, names, due = {}, nil, false
    for _, n in ipairs(ns.OwnBuffCastables()) do
        local k = n:lower()
        if not (ns.RebuffShows and ns.RebuffShows(n)) then
            seen[k] = true
            local got = false
            for _, m in ipairs(ns.BuffAlike and ns.BuffAlike(n) or { n }) do
                if have[m:lower()] then got = true break end
            end
            if got then
                missSince[k], missSaid[k] = nil, nil
            elseif not buffPendingGone[k] then   -- (one that just ran out gets its own warning)
                missSince[k] = missSince[k] or now
                if now - missSince[k] >= MISS_WAIT then
                    names = names or {}
                    names[#names + 1] = n
                    if not missSaid[k] or now - missSaid[k] >= MISS_AGAIN then due = true end
                end
            end
        end
    end
    for k in pairs(missSince) do if not seen[k] then missSince[k], missSaid[k] = nil, nil end end   -- (taken off)
    if not due or ns.QuietHere() or (UnitOnTaxi and Plain(UnitOnTaxi("player")) == true) then return end
    for _, n in ipairs(names) do missSaid[n:lower()] = now end
    Warn(#names == 1 and (names[1] .. " is missing!") or ("Missing: " .. table.concat(names, ", ") .. "!"), "buff")
end
end

function ns.CheckBuffs()
    if db.buffWarn == false then wipe(buffTracked); wipe(buffPendingGone); ns.MissingBuffsReset() return end
    if Plain(UnitIsDeadOrGhost("player")) == true then   -- dying took them
        wipe(buffTracked); wipe(buffPendingGone); ns.MissingBuffsReset()
        return
    end
    local now, soon = GetTime(), tonumber(db.buffSoon) or 60
    local fight = ns.AurasUnsure()
    if not fight then
        -- the last read, unless your buffs changed since (UNIT_AURA) or it's 10 s old (a read makes a table per buff)
        local B = ns.buffRead
        local ok, list
        if B and B.gen == ns.auraGen and now - B.at < 10 then
            ok, list = true, B.list
        else
            ok, list = pcall(ReadBuffs)
            if ok and not list.unreadable then ns.buffRead = { list = list, gen = ns.auraGen, at = now } end
        end
        if ok and list.unreadable then fight = true end   -- couldn't make them all out: no conclusions this time
        if ok and not fight then
            local here = {}
            for _, a in ipairs(list) do
                -- (its group worked out once per read, not each second: the read is kept up to 10 s)
                if a.g == nil then a.g = a.expires > 0 and ns.BuffGroup(a) or false; a.lk = a.name:lower() end
                local g = a.g
                if g then
                    local k = a.lk
                    here[k] = true
                    local p = buffPendingGone[k]
                    if p then
                        buffPendingGone[k] = nil
                        -- back within a couple of checks with the same length: it renews by itself (camp buffs by
                        -- the fire) – for one more round only; put back by hand later, it keeps its warnings
                        if now - p.at <= 3 and math.abs((p.t.dur or 0) - (a.dur or 0)) <= 1 then
                            buffSelfRenew[k] = now + (a.dur or 0) + 30
                        end
                    end
                    local t = buffTracked[k]
                    if not t or a.expires > t.expires + 1 then   -- new, or renewed
                        buffTracked[k] = { name = a.name, expires = a.expires, dur = a.dur, group = g }
                    else
                        t.group = g
                    end
                end
            end
            for k, t in pairs(buffTracked) do
                if not here[k] then
                    -- gone at its time: it ran out (maybe). Gone early: clicked off, dispelled or zoned – no warning.
                    if now >= t.expires - 3 then BuffGoneNow(k, t, now) else buffTracked[k] = nil end
                end
            end
            ns.CheckMissingBuffs(list, now)
        end
    end
    for k, t in pairs(buffTracked) do
        local left = t.expires - now
        if left <= 0 then
            -- (in a fight it can't be seen: it may have been renewed – the first good look after the fight decides)
        elseif not t.soon and soon > 0 and left <= soon and t.dur > soon + 5 and not (buffSelfRenew[k] and now < buffSelfRenew[k]) then
            t.soon = true
            if not ns.QuietHere() then Warn(BuffMsg(t, left), "buff") end
        end
    end
    for k, p in pairs(buffPendingGone) do
        if now - p.at >= BUFF_GRACE and not fight then   -- still gone in a look it can trust
            buffPendingGone[k] = nil
            if db.buffGone ~= false and not ns.QuietHere() then Warn(BuffMsg(p.t), "buff"); ns.MissingBuffSaid(k, now) end
        end
    end
end

function ns.AddBuffWatch(text)
    text = ns.Trim(tostring(text or ""))
    if text == "" then return end
    db.buffCustom = db.buffCustom or {}
    local id = tonumber(text)
    if ns.BuffOnList(text, id) then Print(text .. " is already on your buff list.") return end
    db.buffCustom[#db.buffCustom + 1] = id or text
    Print("Added " .. (id and (SpellName(id) or ("spell " .. id)) or text) .. " to your buff warnings.")
    if ns.RefreshRebuff then ns.Safe("rebuff icons", ns.RefreshRebuff) end   -- (one you can cast: its icon now)
end

function ns.RemoveBuffWatch(i)
    if db.buffCustom and db.buffCustom[i] then table.remove(db.buffCustom, i) end
    if ns.RefreshRebuff then ns.Safe("rebuff icons", ns.RefreshRebuff) end
end

-- ---------------------------------------------------------------- avoid list
-- People you don't want to play with (ninja looters, and worse): a mark on the same player records as KOS and
-- notes (db.enemies – the Nearby history), so the note is the one you already have. Shared by all characters.
-- Shown in their tooltip and the Nearby list, a warning when one of them invites you or is in your group, and a
-- red [Avoid] before their chat lines. Names are "First Last"; just "First" matches anyone called that.
local avoidIndex   -- lower-case key -> key, rebuilt when the list changes
local function AvoidIndex()
    if not avoidIndex then
        avoidIndex = {}
        for k, r in pairs(db.enemies) do if r.avoid then avoidIndex[k:lower()] = k end end
    end
    return avoidIndex
end
function ns.AvoidChanged() avoidIndex = nil end

-- The record for a name/key ("Shixa-Nightblade", "Shixa Nightblade" or "Shixa") if it's on the list, and its key.
function ns.Avoided(name)
    if type(name) ~= "string" or not db then return nil end
    local idx = AvoidIndex()
    if not next(idx) then return nil end
    local k = Trim(name):gsub("%s+", "-"):lower()
    local key = idx[k] or idx[(k:match("^([^%-]+)"))]
    return key and db.enemies[key], key
end

-- On (or off) the list; a note is kept with the player like any other note.
function ns.SetAvoid(name, on, note)
    local key = ns.KeyFromName(name)
    if not key then return end
    local r = ns.EnemyRecord(key, not db.enemies[key] and ns.ProperName((Trim(name):gsub("%-", " "))) or nil)
    r.avoid = on and true or nil
    if on and r.good then r.good = nil; ns.GoodChanged() end   -- (one list or the other)
    note = Trim(note or "")
    if note ~= "" then r.note = note end
    ns.AvoidChanged()
    Print(on and (r.name .. " is now on your |cffff8040Avoid|r list" .. (r.note and (" (" .. r.note .. ")") or "") .. ".")
        or (r.name .. " is no longer on your Avoid list."))
    ns.kbMemo = nil; ns.historyDirty, ns.kosDirty = true, true   -- an open History / PvP page follows
    Refresh()
    return key
end

-- An enemy (KOS, bounties, the Enemies list) or a friendly player (only on the avoid list – who you'd group with)?
-- Only enemies are seen, fought or put on KOS; a record with none of that but Avoid is a friendly player's.
function ns.IsEnemyRecord(key, r)
    if key and ns.nearby and ns.nearby[key] then return true end
    if not r then return false end
    if r.kos or r.kosFrom or r.wanted or (r.seen or 0) > 0 or (r.kills or 0) > 0 or (r.deaths or 0) > 0 or (r.kbs or 0) > 0 then return true end
    return not (r.avoid or r.good)
end

function ns.AvoidLine(r)
    return "|cffff8040WatchX: Avoid|r" .. (r.note and ("|cffffb080 – " .. r.note .. "|r") or "")
end

-- ---------------------------------------------------------------- good to play with
-- The other way round: players on your side you'd gladly group with again (a good healer, a tank who knows the way) –
-- a mark on the same player records and notes as Avoid; one list or the other, not both. Shown in their tooltip, the
-- Enemies window's Good tab (invite them, whisper them) and a green [Good] before their chat lines.
do   -- (its own block: the file's main chunk is at Lua's 200 locals)
local goodIndex   -- lower-case key -> key, rebuilt when the list changes
local function GoodIndex()
    if not goodIndex then
        goodIndex = {}
        for k, r in pairs(db.enemies) do if r.good then goodIndex[k:lower()] = k end end
    end
    return goodIndex
end
function ns.GoodChanged() goodIndex = nil end
-- the record for a name ("Shixa Nightblade", with its realm or not; or "Shixa" put on it alone) if it's on the list
function ns.Good(name)
    if type(name) ~= "string" or not db then return nil end
    local idx = GoodIndex()
    if not next(idx) then return nil end
    local k = Trim(name):gsub("%s+", "-"):lower()
    local key = idx[k] or idx[(k:match("^([^%-]+%-[^%-]+)"))] or idx[(k:match("^([^%-]+)"))]
    return key and db.enemies[key], key
end
function ns.SetGood(name, on, note)
    local key = ns.KeyFromName(name)
    if not key then return end
    local r = ns.EnemyRecord(key, not db.enemies[key] and ns.ProperName((Trim(name):gsub("%-", " "))) or nil)
    r.good = on and true or nil
    if on and r.avoid then r.avoid = nil; ns.AvoidChanged() end   -- (one list or the other)
    note = Trim(note or "")
    if note ~= "" then r.note = note end
    ns.GoodChanged()
    Print(on and (r.name .. " is now on your |cff40ff40Good|r list" .. (r.note and (" (" .. r.note .. ")") or "") .. ".")
        or (r.name .. " is no longer on your Good list."))
    ns.kbMemo = nil; ns.historyDirty, ns.kosDirty = true, true   -- an open History / PvP page follows
    Refresh()
    return key
end
function ns.GoodLine(r)
    return "|cff40ff40WatchX: Good to play with|r" .. (r.note and ("|cffa0ffa0 – " .. r.note .. "|r") or "")
end
-- their chat lines: a green [Good] in front (say, yell, whispers, channels, group, guild)
function ns.GoodChatFilter(_, _, msg, author, ...)
    if db and db.goodChat ~= false and next(GoodIndex()) then
        local ok, e = pcall(function()
            local a, m = Plain(author), Plain(msg)
            if type(a) ~= "string" or type(m) ~= "string" then return nil end
            return ns.Good(a)
        end)
        if ok and e then return false, "|cff40ff40[Good]|r " .. msg, author, ... end
    end
    return false, msg, author, ...
end
end

-- 2.9.0 kept the list on its own: move it onto the player records.
function ns.MigrateAvoid()
    if type(db.avoid) ~= "table" then db.avoid = nil return end
    for _, e in pairs(db.avoid) do
        if type(e) == "table" and e.name then
            local key = ns.KeyFromName(e.name)
            if key then   -- (a blank name gives none: left out, not an error at every login)
                local r = ns.EnemyRecord(key, not db.enemies[key] and e.name or nil)
                r.avoid = true
                r.note = r.note or e.note
            end
        end
    end
    db.avoid = nil
    ns.AvoidChanged()
end

-- In your group, or an invite: one warning per player while you're in the group.
local avoidWarned = {}
local function AvoidWarn(r, what)
    Warn((r.name or "?") .. " from your Avoid list " .. what .. (r.note and (" (" .. r.note .. ")") or "") .. ".")
end

local function CheckGroup()
    if db.avoidGroup == false or not next(AvoidIndex()) then return end
    local raid = Plain(IsInRaid and IsInRaid()) == true
    local n = raid and (tonumber(Plain(GetNumGroupMembers())) or 0) or 4
    if not raid and Plain(IsInGroup and IsInGroup()) ~= true then wipe(avoidWarned) return end
    local here = {}
    for i = 1, n do
        local unit = raid and ("raid" .. i) or ("party" .. i)
        if Plain(UnitExists(unit)) == true then
            local key = PlayerKey(unit)
            local e = key and ns.Avoided(key)
            if e then
                here[key] = true
                if not avoidWarned[key] then
                    avoidWarned[key] = true
                    AvoidWarn(e, "is in your group")
                end
            end
        end
    end
    for k in pairs(avoidWarned) do if not here[k] then avoidWarned[k] = nil end end
end

-- Their chat lines get a red [Avoid] in front (say, yell, whispers, channels, group, guild).
local function AvoidChatFilter(_, _, msg, author, ...)
    if db and db.avoidChat ~= false and next(AvoidIndex()) then
        local ok, e = pcall(function()
            local a, m = Plain(author), Plain(msg)
            if type(a) ~= "string" or type(m) ~= "string" then return nil end
            return ns.Avoided(a)
        end)
        if ok and e then return false, "|cffff4040[Avoid]|r " .. msg, author, ... end
    end
    return false, msg, author, ...
end

if CreateFrame then
    local avoidEvents = CreateFrame("Frame")
    for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PARTY_INVITE_REQUEST", "PLAYER_ENTERING_WORLD" }) do
        pcall(avoidEvents.RegisterEvent, avoidEvents, e)
    end
    avoidEvents:SetScript("OnEvent", function(_, event, who)
        if not db then return end
        if event == "PARTY_INVITE_REQUEST" then
            ns.Safe("avoid list", function()
                local e = db.avoidGroup ~= false and ns.Avoided(Plain(who))
                if e then AvoidWarn(e, "invited you to a group") end
            end)
        elseif C_Timer and C_Timer.After then   -- (the roster's news comes in bursts – a battleground filling: once after)
            if avoidEvents.due then return end
            avoidEvents.due = true
            C_Timer.After(0.5, function() avoidEvents.due = nil; ns.Safe("avoid list", CheckGroup) end)
        else
            ns.Safe("avoid list", CheckGroup)
        end
    end)
    if ChatFrame_AddMessageEventFilter then
        for _, e in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_WHISPER", "CHAT_MSG_CHANNEL", "CHAT_MSG_PARTY",
                             "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD",
                             "CHAT_MSG_EMOTE", "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER" }) do
            pcall(ChatFrame_AddMessageEventFilter, e, AvoidChatFilter)
            pcall(ChatFrame_AddMessageEventFilter, e, ns.GoodChatFilter)
        end
    end
end

-- ---------------------------------------------------------------- WANTED: bounties shared with guild and friends
-- Put a bounty (a reward and a note) on a player. It's sent to your guild and your online friends who run
-- WatchX, and theirs to you: the player gets a WANTED tag in Nearby, History and the tooltip, and a card
-- when he shows up. A kill by you or your group claims it, and everyone hears who did. The gold itself is
-- paid by mail: at a mailbox WatchX fills in the claimer, a subject and the gold, you press Send, and it's PAID for
-- everyone. Stored on the History records (r.wanted = { copper, note, by, t, claimed = { by, full, t }, paid }).
-- Its own function: the main chunk is at Lua's 200-locals limit.
(function()
    local PREFIX, VER, SEP = "WatchX", "W1", "~"
    local MAX_REWARD, MAX_NOTE = 24, 100
    local OPEN_DAYS, CLAIMED_DAYS, GONE_DAYS = 14, 3, 15
    local FOREIGN_MAX, PER_POSTER_MAX = 200, 20   -- bounties from others kept at most (all, and per poster)

    -- Text from the network or typed: no control characters, no "|" (escape codes: icons, links), no "~" (our
    -- separator); cut at a letter boundary (UTF-8).
    local function Clean(s, n)
        if type(s) ~= "string" and type(s) ~= "number" then return nil end
        s = Trim((tostring(s)):gsub("[%c|~]", " "))
        if s == "" then return nil end
        if #s > n then s = (s:sub(1, n):gsub("[\192-\255][\128-\191]*$", "")) end
        return s ~= "" and s or nil
    end
    -- A player key: "First-Last" or "First" – letters only (any language), one hyphen at most.
    local function ValidKey(k)
        return type(k) == "string" and #k >= 2 and #k <= 40 and k:find("^[%a\128-\255]+%-?[%a\128-\255]*$") ~= nil
    end
    -- A name the game would take: first name and surname 2–12 letters each (letters only – æ ø å é count), never
    -- three of the same letter in a row, and nothing rude (WoW refuses those names anyway). nil = fine, else why not.
    local RUDE_PART = { kuk = 1, pikk = 1, fitte = 1, hore = 1, faen = 1, suge = 1, sug = 1, dritt = 1, homo = 1,
        neger = 1, fuck = 1, shit = 1, cunt = 1, dick = 1, cock = 1, pussy = 1, penis = 1, vagina = 1, whore = 1,
        slut = 1, bitch = 1, fag = 1, faggot = 1, rape = 1, rapist = 1, nazi = 1, hitler = 1, suck = 1, sucker = 1,
        anal = 1, anus = 1, porn = 1, sex = 1, tits = 1, cum = 1, nigger = 1, nigga = 1, retard = 1, wank = 1,
        -- the same in the other languages people play in (the game has its own filter; this stops the obvious)
        fick = 1, ficken = 1, scheisse = 1, schlampe = 1, hure = 1, fotze = 1, wichser = 1, arsch = 1, schwanz = 1,
        nutte = 1, spast = 1, merde = 1, pute = 1, salope = 1, connard = 1, conne = 1, encule = 1, bite = 1,
        chatte = 1, nique = 1, batard = 1, puta = 1, puto = 1, mierda = 1, cabron = 1, cono = 1, polla = 1,
        pendejo = 1, maricon = 1, joder = 1, verga = 1, cazzo = 1, merda = 1, stronzo = 1, figa = 1, fitta = 1,
        hora = 1, javla = 1, knulla = 1, kneppe = 1, pik = 1, fisse = 1, luder = 1, kut = 1, lul = 1, hoer = 1,
        kanker = 1, tering = 1, kurwa = 1, chuj = 1, pizda = 1, jebac = 1 }
    local RUDE_IN = { "fuck", "cunt", "nigg", "fitte", "faggot", "whore", "hitler", "kuken", "kurwa", "fotze",
        "wichser", "hurensohn", "arschloch", "putain", "vaffanculo", "puttana", "klootzak", "hijodeputa", "jebac",
        "хуй", "хуе", "пизд", "бляд", "ебат", "ёб", "сука", "мудак", "пидор" }   -- even inside a name (Cyrillic too)
    -- small letters for the comparison: A–Z, and Cyrillic А–Я / Ё (two bytes each in UTF-8)
    local function Low(s)
        s = s:gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end)   -- (not :lower(): a locale may touch UTF-8 bytes)
        s = s:gsub("\208([\144-\159])", function(c) return "\208" .. string.char(c:byte() + 32) end)   -- А–П
        s = s:gsub("\208([\160-\175])", function(c) return "\209" .. string.char(c:byte() - 32) end)   -- Р–Я
        return (s:gsub("\208\129", "\209\145"))                                                        -- Ё
    end
    function ns.NameProblem(name)
        if type(name) ~= "string" then return "That isn't a name." end
        local parts = {}
        for part in name:gmatch("[^%s%-]+") do parts[#parts + 1] = part end
        if #parts == 0 then return "Put in a name." end
        if #parts > 2 then return "A name is a first name and a surname, no more." end
        for _, part in ipairs(parts) do
            if not part:find("^[%a\128-\255]+$") then return "Names are letters only, so '" .. part .. "' won't do." end
            local letters = select(2, part:gsub("[^\128-\191]", ""))   -- (letters, not bytes: æ ø å are two bytes)
            if letters < 2 or letters > 12 then return "Each name is 2 to 12 letters, so '" .. part .. "' won't do." end
            local low = Low(part)
            if low:find("(%a)%1%1") then return "'" .. part .. "' has three of the same letter in a row, and WoW doesn't allow that." end
            if RUDE_PART[low] then return "That isn't a name WoW would allow." end
            for _, w in ipairs(RUDE_IN) do if low:find(w, 1, true) then return "That isn't a name WoW would allow." end end
        end
        return nil
    end
    -- A whole number within limits, or nil.
    local function Int(v, lo, hi)
        v = tonumber(v)
        if not v or v ~= math.floor(v) or v < lo or v > hi then return nil end
        return v
    end
    local function Norm(n) return type(n) == "string" and (n:gsub("%s+", "-")):lower() or nil end
    local function First(n) return n and (n:match("^[^%-]+")) or n end
    local function Me()
        local n = Plain(UnitName("player"))
        return type(n) == "string" and n or "?"
    end
    local function On() return db and db.wantedOn ~= false end
    -- Your name as other players' games show it: "First-Surname" when known (from the game, or learned from
    -- your own message coming back in the guild channel).
    local function MyFull()
        if ns.myFull then return ns.myFull end
        local n, r = UnitName("player")
        n, r = Plain(n), Plain(r)
        if type(n) ~= "string" then return Me() end
        if type(r) == "string" and r ~= "" then return n .. "-" .. r end
        return n
    end
    -- The same player? Full names must match; when one side has no surname (old saves), the first names do.
    local function Same(a, b)
        a, b = Norm(a), Norm(b)
        if not a or not b then return false end
        if a == b then return true end
        if not a:find("-", 1, true) or not b:find("-", 1, true) then return First(a) == First(b) end
        return false
    end
    local function IsMe(name) return Same(name, MyFull()) end
    ns.IsMe = IsMe
    local function Show(name) return name and (name:gsub("%-", " ")) or "?" end   -- "First Last" for the eye

    -- Money: rewards are copper, shown with the coin icons – the game's own (C_CurrencyInfo on this client, the old
    -- name elsewhere), else drawn here: each amount in its coin's colour with its icon; old ones may still be plain text.
    local COIN = { { 10000, "ffd100", "Interface\\MoneyFrame\\UI-GoldIcon" }, { 100, "e6e6e6", "Interface\\MoneyFrame\\UI-SilverIcon" },
        { 1, "eda55f", "Interface\\MoneyFrame\\UI-CopperIcon" } }
    local function Money(c)
        c = math.floor(tonumber(c) or 0)
        for _, f in ipairs({ C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString or false, GetCoinTextureString or false }) do
            if f then
                local ok, str = pcall(f, c)
                if ok and type(str) == "string" and str ~= "" then return str end
            end
        end
        local t, left = {}, c
        for i, k in ipairs(COIN) do
            local n = math.floor(left / k[1])
            left = left - n * k[1]
            if n > 0 or (i == 3 and #t == 0) then t[#t + 1] = "|cff" .. k[2] .. n .. "|r|T" .. k[3] .. ":0:0:2:0|t" end
        end
        return table.concat(t, " ")
    end
    ns.Money = Money

    -- Your bounties in guild chat, when ticked: posted, claimed, paid – with the reward. Only the one who put it up
    -- says it (else every WatchX in the guild would). Plain words: chat takes no colours or coin icons.
    local function Announce(msg)
        if not (db.wantedAnnounce and IsInGuild and Plain(IsInGuild()) == true) then return end
        local ok = pcall(SendChat, (ns.TAG .. msg):sub(1, 250), "GUILD")
        if not ok then Log("announce failed") end
    end
    local function Gold(c)
        c = math.floor(tonumber(c) or 0)
        local g, sv, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
        local t = {}
        if g > 0 then t[#t + 1] = g .. "g" end
        if sv > 0 then t[#t + 1] = sv .. "s" end
        if cp > 0 or #t == 0 then t[#t + 1] = cp .. "c" end
        return table.concat(t, " ")
    end
    local function RewardWords(w) return (w.copper and w.copper > 0) and Gold(w.copper) or tostring(w.reward or "a reward") end
    local UNITS = { g = 10000, gold = 10000, s = 100, silver = 100, c = 1, copper = 1 }
    -- "50g 20s ninja looter" -> 502000, "ninja looter"
    function ns.ParseMoney(text)
        local total, rest = 0, text or ""
        while true do
            local n, unit, after = rest:match("^%s*(%d+)%s*(%a+)(.*)$")
            local mult = unit and UNITS[unit:lower()]
            if not mult then break end
            total, rest = total + tonumber(n) * mult, after
        end
        return total, Trim(rest)
    end
    function ns.WantedReward(w)
        if not w then return nil end
        if w.copper and w.copper > 0 then return Money(w.copper) end
        return w.reward
    end

    -- Is this bounty yours? Only the one who put it up can change it, take it down or mark it paid.
    function ns.WantedMine(w) return w and (w.by == nil or IsMe(w.by)) or false end
    -- A bounty can be for several kills (w.kills, the reward is per kill). Every kill claimed on it:
    -- { by, full, t, zone, paid } – in w.claims, or (one kill, as always) w.claimed / w.paid.
    local MAX_KILLS = 50
    local function Limit(w) return math.max(1, math.min(MAX_KILLS, math.floor(tonumber(w and w.kills) or 1))) end
    local function Claims(w)
        if not w then return {} end
        if w.claims then return w.claims end
        if w.claimed then
            local c = w.claimed
            return { { by = c.by, full = c.full, t = c.t, zone = c.zone, paid = w.paid, one = true } }
        end
        return {}
    end
    local function IsOpen(w) return w ~= nil and #Claims(w) < Limit(w) end
    local function Last(w) local c = Claims(w); return c[#c] end
    -- What's owed, per claimer: { { full, n, copper, t (the latest kill) }, ... }, oldest first.
    local function Debts(w)
        local by, out = {}, {}
        for _, c in ipairs(Claims(w)) do
            if not c.paid then
                local who = c.full or c.by
                local k = Norm(who) or "?"
                local e = by[k]
                if not e then e = { full = who, n = 0, copper = 0, t = c.t or 0 }; by[k] = e; out[#out + 1] = e end
                e.n = e.n + 1
                e.copper = e.copper + math.floor(w.copper or 0)
                e.t = math.max(e.t, c.t or 0)
            end
        end
        table.sort(out, function(a, b) return a.t < b.t end)
        return out
    end
    -- All kills in and all paid: nothing more to happen.
    local function Settled(w) return w ~= nil and not IsOpen(w) and #Debts(w) == 0 end
    local function ClaimedByMe(w)
        for _, c in ipairs(Claims(w)) do if IsMe(c.full or c.by) then return true end end
        return false
    end
    -- How it stands, for the lists: open, kills, limit, what you owe, what you're owed (copper), the latest kill.
    function ns.WantedState(w)
        local st = { open = IsOpen(w), kills = #Claims(w), limit = Limit(w), last = Last(w), owe = 0, owed = 0, debts = Debts(w) }
        local mine = ns.WantedMine(w)
        for _, e in ipairs(st.debts) do
            if mine and not IsMe(e.full) then st.owe = st.owe + e.copper end
            if not mine and IsMe(e.full) then st.owed = st.owed + e.copper end
        end
        st.settled = not st.open and #st.debts == 0
        return st
    end
    ns.WantedDebts = Debts
    ns.WantedClaims = Claims
    ns.ClaimedByMe = ClaimedByMe
    ns.MyName = MyFull
    -- A kill claimed: one kill = the earliest wins (then the name), the same on every client; several = each kill
    -- counts once (claimer + time), the earliest ones up to the limit. True when it was new.
    local function AddClaim(w, c)
        if w.by and Same(c.full or c.by, w.by) then return false end   -- your own bounty can't be claimed by you
        if Limit(w) == 1 and not w.claims then
            local o = w.claimed
            if o and ((o.t or 0) < c.t or ((o.t or 0) == c.t and Norm(o.full or o.by) <= Norm(c.full or c.by))) then return false end
            w.claimed = { by = c.by, full = c.full, t = c.t, zone = c.zone }
            return true
        end
        w.claims = w.claims or {}
        for _, o in ipairs(w.claims) do
            if Norm(o.full or o.by) == Norm(c.full or c.by) and math.abs((o.t or 0) - (c.t or 0)) <= 2 then
                if c.paid and not o.paid then o.paid = c.paid; return true end
                return false
            end
        end
        local new = { by = c.by, full = c.full, t = c.t, zone = c.zone, paid = c.paid }
        table.insert(w.claims, new)
        table.sort(w.claims, function(x, y)
            if (x.t or 0) ~= (y.t or 0) then return (x.t or 0) < (y.t or 0) end
            return (Norm(x.full or x.by) or "") < (Norm(y.full or y.by) or "")
        end)
        while #w.claims > Limit(w) do table.remove(w.claims) end   -- over the limit: the latest kills don't count
        for _, o in ipairs(w.claims) do if o == new then return true end end
        return false
    end
    -- Paid: a claimer's kills up to a time (nil: all of them).
    local function PayClaims(w, who, upto)
        local any = false
        if w.claims then
            for _, c in ipairs(w.claims) do
                if not c.paid and (not who or Same(c.full or c.by, who)) and (not upto or (c.t or 0) <= upto) then c.paid = time(); any = true end
            end
        elseif w.claimed and not w.paid and (not who or Same(w.claimed.full or w.claimed.by, who)) then
            w.paid = time(); any = true
        end
        if w.claims and not IsOpen(w) and #Debts(w) == 0 then w.paid = w.paid or time() end
        return any
    end
    local function KillsWords(w) local n = Limit(w) return n > 1 and (" (kill " .. #Claims(w) .. "/" .. n .. ")") or "" end

    -- The bounty on this player (still open), or nil. A bounty on just a first name ("Bob") counts for any Bob.
    function ns.Wanted(key)
        if not (key and db and On()) then return end
        local r = db.enemies[key]
        local w = r and r.wanted
        if w and IsOpen(w) then return w, r end
        local first = key:match("^([^%-]+)%-")
        local fr = first and db.enemies[first]
        if fr and fr.wanted and IsOpen(fr.wanted) then return fr.wanted, fr, first end
    end
    -- A line for tooltips and lists.
    function ns.WantedLine(w)
        if not w then return "" end
        local rw = ns.WantedReward(w)
        local s = "|cffffa000WANTED|r" .. (rw and (" |cffffd100" .. rw .. (Limit(w) > 1 and " a kill" or "") .. "|r") or "")
            .. (w.by and ("|cffaaaaaa by " .. Show(w.by) .. "|r") or "") .. (w.note and (" – " .. w.note) or "")
        if Limit(w) > 1 then
            local st = ns.WantedState(w)
            s = s .. "  |cffffd100" .. st.kills .. "/" .. st.limit .. " kills|r"
            if st.owe > 0 then s = s .. "  |cffff8040· you owe " .. Money(st.owe) .. "|r"
            elseif st.owed > 0 then s = s .. "  |cffffd100· " .. Show(w.by) .. " owes you " .. Money(st.owed) .. "|r"
            elseif st.settled then s = s .. "  |cff40ff40· all paid|r" end
            return s
        end
        if w.claimed then
            local mine, byMe = ns.WantedMine(w), ClaimedByMe(w)
            s = s .. "  |cff40ff40claimed by " .. (byMe and "you" or Show(w.claimed.by)) .. "|r"
            if w.paid then s = s .. "  |cff40ff40· paid|r"
            elseif mine and not byMe then s = s .. "  |cffff8040· you owe " .. (rw or "?") .. " – pay at a mailbox|r"
            elseif byMe and not mine then s = s .. "  |cffffd100· " .. Show(w.by) .. " owes you " .. (rw or "?") .. "|r"
            elseif not mine then s = s .. "  |cffaaaaaa· not paid yet|r" end
        end
        return s
    end

    -- Bounty news: a card like the stealth one (and a chat line); at most one card every few seconds (the rest only
    -- in chat), the plain mid-screen warning if there's no card.
    local function Card(kind, who, reward, from, msg, class)
        if ns.AddBountyNews then ns.AddBountyNews(kind, who, reward, from, msg) end
        local now = GetTime()
        if now - (ns.lastBountyCard or -100) < 4 then Print("|cffffa000" .. msg .. "|r") return end
        ns.lastBountyCard = now
        if ns.BountyCard and ns.BountyCard(kind, who, reward, from, class) then Print("|cffffa000" .. msg .. "|r")
        else Warn(msg) end
    end

    -- The lists follow at once, but at most once per 0.2 s however many messages come in.
    local function Changed()
        ns.kbMemo = nil   -- (the Killboard's kept answer: see ns.Killboard)
        if ns.wantedRefresh then return end
        ns.wantedRefresh = true
        C_Timer.After(0.2, function()
            ns.wantedRefresh = nil
            if ns.RefreshUI then ns.RefreshUI() end
            if ns.RefreshHistory then ns.RefreshHistory() end
        end)
    end

    -- ---- sending: to the guild and to each online friend. The game lets a burst through and then about one a
    -- second, so: 8 quickly, then one a second. A sync message that someone else already sent meanwhile is skipped.
    -- (a timer from one to the next – nothing each frame while it drains; the same message to the same one is never in
    -- it twice: hellos once a minute would pile up every list again behind what's still waiting)
    local queue, queued = {}, {}   -- queued: chan .. to .. message -> true while it waits
    local burst, pumping = 8, false
    local recent = {}   -- key..t -> time it was last sent or heard (no echo storms when syncing)
    -- what KOS sharing did this session, for /wx kos: how many went out, who said hello, what came from whom and
    -- why some of it wasn't taken
    local kst = { sent = 0, failed = 0, hello = {}, heard = {} }
    local function KNote(from, what)
        local h = kst.heard[from] or {}
        kst.heard[from] = h
        h[what] = (h[what] or 0) + 1
    end
    local Next
    local function Pump()
        local m
        repeat   -- (one someone else just sent: skipped)
            m = table.remove(queue, 1)
            if m then queued[m.key] = nil end
        until not m or not (m.rk and recent[m.rk] and recent[m.rk] > m.at)
        if not m then pumping, burst = false, 8 return end
        local ok = pcall(C_ChatInfo.SendAddonMessage, PREFIX, m.msg, m.chan, m.to)
        if not ok then Log("wanted", "send failed", m.chan); kst.failed = kst.failed + 1 end
        local gap = 1
        if burst > 0 then burst, gap = burst - 1, 0.15 end
        C_Timer.After(gap, Next)
    end
    function Next() ns.Safe("wanted send", Pump) end
    local function Queue(m)
        m.key = m.chan .. "\1" .. (m.to or "") .. "\1" .. m.msg
        if queued[m.key] then return end
        queued[m.key] = true
        queue[#queue + 1] = m
        if not pumping then pumping = true; C_Timer.After(0, Next) end
    end
    local friends, friendList, friendsAt = {}, {}, -100   -- lower-case name -> true; online ones; when read
    local function Friends()
        if GetTime() - friendsAt < 30 then return friendList end
        friendsAt = GetTime()
        wipe(friends); wipe(friendList)
        if not (C_FriendList and C_FriendList.GetNumFriends) then return friendList end
        for i = 1, (Plain(C_FriendList.GetNumFriends()) or 0) do
            local ok, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
            local name = ok and info and Plain(info.name)
            if type(name) == "string" and name ~= "" then
                friends[Norm(name)] = true
                if Plain(info.connected) == true then friendList[#friendList + 1] = name end
            end
        end
        return friendList
    end
    local function IsFriend(name)
        Friends()
        local n = Norm(name)
        if not n then return false end
        if friends[n] then return true end
        -- the list (or the sender) without surnames: the first name counts, if only one friend has it and the list
        -- doesn't know a different surname for him
        local f, hits, surname = First(n), 0, false
        for k in pairs(friends) do
            if First(k) == f then hits = hits + 1; if k:find("-", 1, true) then surname = true end end
        end
        if surname and n:find("-", 1, true) then return false end
        return hits == 1
    end
    local function SendVia(fields, rk, toGuild, toFriends)
        if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
        local msg = table.concat(fields, SEP)
        local now = time()
        if toGuild and Plain(IsInGuild and IsInGuild()) == true then
            Queue({ msg = msg, chan = "GUILD", rk = rk, at = now })
        end
        if toFriends then
            -- a hello to every friend online (those with WatchX answer it); the rest only to friends heard running
            -- WatchX (a whole list answered to a hello, whispered to every friend online, was minutes of sending)
            local all = fields[2] == "H"
            for _, name in ipairs(Friends()) do
                if all or (ns.HasWatchX and ns.HasWatchX(name)) then Queue({ msg = msg, chan = "WHISPER", to = name, rk = rk, at = now }) end
            end
        end
    end
    local function Send(fields, rk) SendVia(fields, rk, db.wantedGuild ~= false, db.wantedFriends ~= false) end
    -- ---- KOS shared the same way: your own KOS players go to your guild and online friends who run WatchX, and
    -- theirs come to you ("KOS from Bob"). One you take off that came from someone stays off; theirs taken off by
    -- them goes off for you too. (r.kos, r.kosT when; r.kosFrom: whose; r.kosNo: you took theirs off then)
    local KOS_SYNC_MAX = 150
    local function KOSShare() return db.kosShare ~= false and (db.kosGuild ~= false or db.kosFriends ~= false) end
    local function SendKOS(fields, rk) SendVia(fields, rk, db.kosGuild ~= false, db.kosFriends ~= false) end
    local function SendKOSAdd(key, r, fromSync)
        local t = r.kosT or 0
        local rk = "K" .. key .. t
        if not fromSync then recent[rk] = time() end
        local note = Clean(r.note, 80) or ""
        -- what's known of them too – level, race, guild (older WatchX: unread)
        local lvl = tonumber(r.level)
        SendKOS({ VER, "K", key, Clean(r.name, 40) or key, r.class or "", MyFull(), t, note,
            (lvl and lvl > 0) and lvl or "", Clean(r.race, 20) or "", Clean(r.guild, 40) or "" }, fromSync and rk or nil)
        kst.sent = kst.sent + 1
    end
    function ns.KOSShareChanged(key, on)   -- (ns.SetKOS: yours changed)
        local r = db.enemies[key]
        if not r then return end
        local now = time()
        if on then
            r.kosT, r.kosFrom, r.kosNo, r.kosBy = now, nil, nil, MyFull()   -- (kosBy: which of your characters)
            if KOSShare() then SendKOSAdd(key, r) end
        else
            if r.kosFrom then r.kosNo = now   -- someone else's: off for you, and it stays off
            elseif KOSShare() then SendKOS({ VER, "U", key, MyFull(), now }) end
            r.kosFrom, r.kosT, r.kosBy = nil, nil, nil
        end
    end
    local kosHeard, kosNoteAt = {}, nil   -- who sent KOS lately (one line in chat a little later, not one each)
    local function KOSNote()
        kosNoteAt = nil
        local n, who = 0, {}
        for name, c in pairs(kosHeard) do n = n + c; who[#who + 1] = Show(name) end
        wipe(kosHeard)
        if n > 0 and db.kosTell ~= false then
            Print("You got " .. n .. " new |cffff3030KOS|r " .. (n == 1 and "player" or "players") .. " from "
                .. table.concat(who, ", ", 1, math.min(3, #who)) .. (#who > 3 and " and more" or "")
                .. " |cffaaaaaa(the KOS tab in the Enemies window)|r.")
        end
    end
    local function KOSRefresh(key)
        local r = db.enemies[key]
        local e = ns.nearby[key]
        if e then e.kos = ns.IsKOS(key, e.first, e.guild) end
        if ns.UpdatePlates then ns.UpdatePlates() end
        ns.kbMemo = nil; ns.historyDirty, ns.kosDirty = true, true
    end
    local function KOSApply(op, f, from)
        local key = ns.ProperName(f[1])
        if not ValidKey(key) or ns.NameProblem(key) then if op == "K" then KNote(from, "a name WatchX won't take") end return end
        local now = time()
        if op == "K" then
            local t = Int(f[5], 1, now + 300)
            local by = Clean(f[4], 60) or from
            if not t or IsMe(by) then return end
            local r = db.enemies[key]
            -- what they know of them that you don't (level, race, guild) – taken even when you have this KOS already
            -- (before, one you had got none of it: "Shaman", no level, no guild)
            if r then
                local lvl = Int(f[7], 1, 80)
                if lvl and not (tonumber(r.level) and r.level > 0) then r.level = lvl end
                local race = Clean(f[8], 20)
                if race and race:find("^[%a ]+$") and not r.race then r.race = race end
                local guild = Clean(f[9], 40)
                if guild and not r.guild then r.guild = guild end
            end
            if r and r.kosNo and r.kosNo >= t then KNote(from, "you took off") return end         -- you took it off: stays off
            if r and r.kos and not r.kosFrom then KNote(from, "on your own list") return end      -- yours already
            if r and r.kosFrom and (r.kosT or 0) >= t then KNote(from, "had already") return end  -- nothing new
            recent["K" .. key .. t] = now
            r = ns.EnemyRecord(key, Clean(f[2], 40))
            if not r.class or r.class == "" then r.class = Clean(f[3], 12) end
            local fresh = not r.kos
            KNote(from, fresh and "new" or "updated")
            r.kos, r.kosFrom, r.kosT, r.kosBy = true, by, t, nil
            local note = Clean(f[6], 80)
            if note and not r.note then r.note = note end
            -- what they know of them that you don't: level, race, guild
            local lvl = Int(f[7], 1, 80)
            if lvl and not (tonumber(r.level) and r.level > 0) then r.level = lvl end
            local race = Clean(f[8], 20)
            if race and race:find("^[%a ]+$") and not r.race then r.race = race end
            local guild = Clean(f[9], 40)
            if guild and not r.guild then r.guild = guild end
            KOSRefresh(key)
            if fresh then
                kosHeard[by] = (kosHeard[by] or 0) + 1
                if not kosNoteAt then kosNoteAt = true; C_Timer.After(6, function() ns.Safe("kos share", KOSNote) end) end
            end
        elseif op == "U" then
            local by, t = Clean(f[2], 60) or from, Int(f[3], 1, now + 300)
            local r = db.enemies[key]
            if r and r.kosFrom and Same(r.kosFrom, by) and t and t >= (r.kosT or 0) then
                r.kos, r.kosFrom, r.kosT, r.kosBy = nil, nil, nil, nil
                KOSRefresh(key)
            end
        end
    end
    ns.KOSApply = KOSApply
    -- ---- Standings: every kill one of you makes on an enemy player, and every time one kills one of you (a gank),
    -- shared the same way as KOS (the same settings) – so everyone sees who ganks you most, who's hunted them and how
    -- many times. Each tells only their own; a kill told by two in a group is one kill with both in it.
    -- db.kosLog[key] = { k = { { t, by = { [full] = true }, z } }, g = { { t, who, z } } } – newest first
    local LOG_DAYS, LOG_MAX, LOG_KEYS, LOG_SYNC = 60, 80, 600, 60
    local function KLog(key, make)
        if type(db.kosLog) ~= "table" then db.kosLog = {} end
        local L = db.kosLog[key]
        if not L and make then L = { k = {}, g = {} }; db.kosLog[key] = L end
        return L
    end
    local function LogKeys() local n = 0 for _ in pairs(type(db.kosLog) == "table" and db.kosLog or {}) do n = n + 1 end return n end
    local function Here()
        local c, t = ns.hereMemo, GetTime()   -- (each enemy in sight each second: once a second)
        if c and t - c.at < 1 then return c.z end
        local zone = Plain(GetZoneText and GetZoneText())
        local sub = Plain(GetSubZoneText and GetSubZoneText())
        zone = type(zone) == "string" and zone ~= "" and zone or nil
        if zone and type(sub) == "string" and sub ~= "" and sub ~= zone then zone = sub .. ", " .. zone end
        c = c or {}
        ns.hereMemo = c
        c.at, c.z = t, Clean(zone, 40)
        return c.z
    end
    local function Newest(a, b) return (a.t or 0) > (b.t or 0) end
    -- (false: known already – a kill within 20 s of one we have is the same kill, its teller added to it)
    local function AddKill(key, by, t, z)
        local L = KLog(key, true)
        for _, e in ipairs(L.k) do
            if math.abs((e.t or 0) - t) <= 20 then
                for name in pairs(e.by) do if Same(name, by) then return false end end
                e.by[by] = true
                e.z = e.z or z
                return true
            end
        end
        table.insert(L.k, { t = t, by = { [by] = true }, z = z })
        table.sort(L.k, Newest)
        while #L.k > LOG_MAX do table.remove(L.k) end
        return true
    end
    -- p: how much of the damage they dealt (%), with: the others on that one { { k = key, p = % or nil } }
    -- (known already: what's new of those added to it – told after the game's damage meter was read)
    local function AddGank(key, who, t, z, p, with)
        local L = KLog(key, true)
        for _, e in ipairs(L.g) do
            if Same(e.who, who) and math.abs((e.t or 0) - t) <= 15 then
                local more = (p and not e.p) or (with and not e.with)
                if p and not e.p then e.p = p end
                if with and not e.with then e.with = with end
                return more and e or false
            end
        end
        local e = { t = t, who = who, z = z, p = p, with = with }
        table.insert(L.g, e)
        table.sort(L.g, Newest)
        while #L.g > LOG_MAX do table.remove(L.g) end
        return e
    end
    local function SendLog(op, key, who, t, z, fromSync, g)
        if not KOSShare() then return end
        local r = db.enemies[key]
        local rk = op .. key .. t
        if not fromSync then recent[rk] = time() end
        local f = { VER, op, key, Clean(r and r.name, 40) or key, (r and r.class) or "", who, t, z or "" }
        if op == "Y" and type(g) == "table" and (g.p or g.with) then   -- the damage each dealt (older WatchX: unread)
            local w = {}
            for _, x in ipairs(type(g.with) == "table" and g.with or {}) do
                local item = tostring(x.k) .. ":" .. (x.p or "")
                if #table.concat(w, ",") + #item < 120 then w[#w + 1] = item end
            end
            f[9], f[10] = g.p or "", table.concat(w, ",")
        end
        SendKOS(f, fromSync and rk or nil)
    end
    -- you (or your group) killed an enemy player / one killed you
    function ns.KOSLogKill(key)
        if not (key and db.enemies[key]) then return end
        local t, z, me = time(), Here(), MyFull()
        if AddKill(key, me, t, z) then SendLog("X", key, me, t, z); Changed() end
        ns.kbMemo = nil; ns.historyDirty = true
    end
    -- d (from your death): told once the damage meter's been read (ns.KOSGankDone), with who else was on you
    function ns.KOSLogGank(key, d)
        if not (key and db.enemies[key]) then return end
        local t, z, me = (d and d.t) or time(), Here(), MyFull()
        local g = AddGank(key, me, t, z)
        if g then
            if d then d.gank, d.gankKey = g, key else SendLog("Y", key, me, t, z) end
            Changed()
        end
        ns.kbMemo = nil; ns.historyDirty = true
    end
    function ns.KOSGankDone(d)
        local g, key = d.gank, d.gankKey
        if not (g and key) then return end
        g.p = d.pct and d.pct[key] or nil
        local w = {}
        for _, k in ipairs(d.with or {}) do if #w < 5 then w[#w + 1] = { k = k, p = d.pct and d.pct[k] or nil } end end
        g.with = #w > 0 and w or nil
        SendLog("Y", key, MyFull(), g.t, g.z, nil, g)
        ns.kbMemo = nil; ns.historyDirty = true
        Changed()
    end
    -- someone's kill (X) or gank (Y): only their own, not too old
    local function LogApply(op, key, f, from)
        local now = time()
        local who, t = Clean(f[4], 60), Int(f[5], 1, now + 300)
        if not (who and t) or now - t > LOG_DAYS * 86400 then return end
        if not Same(who, from) or IsMe(who) then return end
        recent[op .. key .. t] = now
        if not KLog(key) and LogKeys() >= LOG_KEYS then return end
        local nm = Clean(f[2], 40)
        if nm and not nm:find("^[%a\128-\255]+ ?[%a\128-\255]*$") then nm = nil end
        local r = ns.EnemyRecord(key, nm)
        if not r.class or r.class == "" then
            local cl = Clean(f[3], 12)
            if cl and cl:find("^%u+$") then r.class = cl end
        end
        local z = Clean(f[6], 40)
        local changed
        if op == "X" then changed = AddKill(key, who, t, z)
        else
            -- how much each dealt them, and who else was on them (from 2.38)
            local p, w = Int(f[7], 1, 100), {}
            for item in tostring(f[8] or ""):gmatch("[^,]+") do
                local k, pp = item:match("^([^:]+):(%d*)$")
                k = k and ns.ProperName(k)
                if k and #w < 5 and ValidKey(k) and not ns.NameProblem(k) and k ~= key then w[#w + 1] = { k = k, p = Int(pp, 1, 100) } end
            end
            changed = AddGank(key, who, t, z, p, #w > 0 and w or nil)
        end
        if changed then ns.kbMemo = nil; ns.historyDirty = true; Changed() end
    end
    -- the standings: { enemies = { { key, r, kills, ganks, last, hunters = { full -> n }, victims = { full -> n } } },
    -- hunters = { { name, kills, kosKills, deaths, last, victims = { key -> n } } } }
    function ns.Standings()
        local enemies, byHunter, hunters = {}, {}, {}
        local function H(name)
            local k = Norm(name)
            local h = byHunter[k]
            if not h then h = { name = name, kills = 0, kosKills = 0, deaths = 0, last = 0, victims = {}, by = {} }; byHunter[k] = h end
            return h
        end
        for key, L in pairs(type(db.kosLog) == "table" and db.kosLog or {}) do
            local r = db.enemies[key]
            local e = { key = key, r = r, kills = #(L.k or {}), ganks = #(L.g or {}), last = 0, hunters = {}, victims = {} }
            for _, k in ipairs(L.k or {}) do
                e.last = math.max(e.last, k.t or 0)
                e.lastKill = math.max(e.lastKill or 0, k.t or 0)
                for name in pairs(k.by or {}) do
                    e.hunters[name] = (e.hunters[name] or 0) + 1
                    local h = H(name)
                    h.kills = h.kills + 1
                    if r and r.kos then h.kosKills = h.kosKills + 1 end
                    h.last = math.max(h.last, k.t or 0)
                    h.victims[key] = (h.victims[key] or 0) + 1
                end
            end
            for _, g in ipairs(L.g or {}) do
                e.last = math.max(e.last, g.t or 0)
                e.lastGank = math.max(e.lastGank or 0, g.t or 0)
                if g.who then
                    e.victims[g.who] = (e.victims[g.who] or 0) + 1
                    local h = H(g.who)
                    h.deaths = h.deaths + 1
                    h.by[key] = (h.by[key] or 0) + 1
                end
            end
            if e.kills + e.ganks > 0 then enemies[#enemies + 1] = e end
        end
        for _, h in pairs(byHunter) do hunters[#hunters + 1] = h end
        return { enemies = enemies, hunters = hunters }
    end
    -- The Killboard (History > Standings): you, your guild and your friends ranked by KOS kills, then bounties (how
    -- many, then the gold), then all kills. Each one: { name, me, kosKills, kills, deaths (killed by an enemy player),
    -- kosDeaths, kbs (yours only), bounties, copper, unpaid, kosVictims = { key -> n }, by = { key -> n },
    -- claims = { { key, copper, paid, t, z, from } }, last }. totals: KOS kills, bounties and their gold, how often KOS
    -- players killed one of you. feed: the latest KOS kills, bounties claimed and deaths, newest first.
    -- upto (a time): the board as it stood then – for who's gone up or down since (the last week)
    local WEEK = 7 * 86400
    -- (one refresh of the History window asks three times, each a walk of the whole log and every record, twice:
    -- the answer is kept for that frame only – ns.kbMemo, dropped with each change made here – and made again
    -- when the records, the log or your killing blows are another. Not to be changed by who asks.)
    function ns.Killboard(upto)
        local memo = not upto and ns.kbMemo
        if memo and memo.at == GetTime() and memo.enemies == db.enemies and memo.log == db.kosLog and memo.kbs == db.killingBlows then
            return memo.out
        end
        local byName, people = {}, {}
        local now = time()
        local weekAgo = now - WEEK
        local function In(t) return not upto or (t or 0) <= upto end
        local function P(name)
            local k = Norm(name)
            if not k then return nil end
            local p = byName[k]
            if not p then
                p = { name = name, me = IsMe(name), kosKills = 0, kills = 0, deaths = 0, kosDeaths = 0, kbs = 0, bounties = 0,
                    copper = 0, unpaid = 0, kosVictims = {}, by = {}, claims = {}, last = 0 }
                byName[k] = p
                people[#people + 1] = p
            end
            return p
        end
        local feed, totals = {}, { kosKills = 0, bounties = 0, copper = 0, kosKilledUs = 0 }
        for key, L in pairs(type(db.kosLog) == "table" and db.kosLog or {}) do
            local r = db.enemies[key]
            local kos = r and ns.IsKOS(key, nil, r.guild) and true or false
            for _, k in ipairs(L.k or {}) do
                local first
                for name in pairs(In(k.t) and k.by or {}) do
                    local p = P(name)
                    if p then
                        first = first or name
                        p.kills = p.kills + 1
                        if kos then p.kosKills = p.kosKills + 1; p.kosVictims[key] = (p.kosVictims[key] or 0) + 1 end
                        p.last = math.max(p.last, k.t or 0)
                        if (k.t or 0) > weekAgo then
                            p.weekKills = (p.weekKills or 0) + 1
                            if kos then p.weekKos = (p.weekKos or 0) + 1 end
                        end
                    end
                end
                if kos and first then
                    totals.kosKills = totals.kosKills + 1
                    feed[#feed + 1] = { kind = "kos", who = first, all = k.by, key = key, t = k.t or 0, z = k.z }
                end
            end
            for _, g in ipairs(L.g or {}) do
                local p = In(g.t) and g.who and P(g.who)
                if p then
                    p.deaths = p.deaths + 1
                    p.by[key] = (p.by[key] or 0) + 1
                    if kos then p.kosDeaths = p.kosDeaths + 1 end
                    p.last = math.max(p.last, g.t or 0)
                    if kos then totals.kosKilledUs = totals.kosKilledUs + 1 end
                    feed[#feed + 1] = { kind = "death", who = g.who, key = key, t = g.t or 0, z = g.z, kos = kos, p = g.p, with = g.with }
                end
            end
        end
        for key, r in pairs(db.enemies) do   -- every bounty kill claimed (each kill's reward)
            local w = r.wanted
            if type(w) == "table" then
                local cp = math.floor(tonumber(w.copper) or 0)
                for _, c in ipairs(Claims(w)) do
                    local p = In(c.t) and P(c.full or c.by)
                    if p then
                        p.bounties, p.copper = p.bounties + 1, p.copper + cp
                        if (c.t or 0) > weekAgo then p.weekBounties = (p.weekBounties or 0) + 1 end
                        if not c.paid then p.unpaid = p.unpaid + 1 end
                        p.claims[#p.claims + 1] = { key = key, copper = cp, paid = c.paid and true or false, t = c.t or 0, z = c.zone, from = w.by }
                        p.last = math.max(p.last, c.t or 0)
                        totals.bounties, totals.copper = totals.bounties + 1, totals.copper + cp
                        feed[#feed + 1] = { kind = "bounty", who = c.full or c.by, key = key, t = c.t or 0, z = c.zone, copper = cp }
                    end
                end
            end
        end
        local me = P(MyFull())
        if me then me.kbs = tonumber(db.killingBlows) or 0 end
        local out = {}
        for _, p in ipairs(people) do if p.me or p.kills + p.deaths + p.bounties > 0 then out[#out + 1] = p end end
        table.sort(out, function(a, b)
            if a.kosKills ~= b.kosKills then return a.kosKills > b.kosKills end
            if a.bounties ~= b.bounties then return a.bounties > b.bounties end
            if a.copper ~= b.copper then return a.copper > b.copper end
            if a.kills ~= b.kills then return a.kills > b.kills end
            return (Norm(a.name) or "") < (Norm(b.name) or "")
        end)
        table.sort(feed, function(a, b) return (a.t or 0) > (b.t or 0) end)
        while #feed > 30 do table.remove(feed) end
        if not upto then
            -- who's gone up or down since a week ago (move: places, + = up; "new": not on it then), and who's been
            -- quiet (nothing for a week or more: days)
            local before, rankThen = ns.Killboard(weekAgo), {}
            for i, q in ipairs(before.people) do
                if q.kills + q.deaths + q.bounties > 0 then rankThen[Norm(q.name) or ""] = i end
            end
            for i, p in ipairs(out) do
                local was = rankThen[Norm(p.name) or ""]
                if was then p.move = was - i
                elseif p.kills + p.deaths + p.bounties > 0 then p.move = "new" end
                if p.last > 0 and now - p.last >= WEEK then p.quiet = math.floor((now - p.last) / 86400) end
            end
        end
        local res = { people = out, totals = totals, feed = feed }
        if not upto then ns.kbMemo = { at = GetTime(), enemies = db.enemies, log = db.kosLog, kbs = db.killingBlows, out = res } end
        return res
    end
    -- ---- Me (History > Me): what's happened to you and what you've done. Most of it is in the records already
    -- (kills and deaths in the standings log, bounties, KOS); what has no time of its own is kept here as it happens:
    -- your killing blows, the cards you got (KOS, WANTED, stealth) and the notes you wrote. db.myLog, newest first,
    -- two months, at most 300.
    local MYLOG_MAX = 300
    function ns.MyLog(kind, key, extra)
        if type(db.myLog) ~= "table" then db.myLog = {} end
        local now = time()
        table.insert(db.myLog, 1, { k = kind, key = key, t = now, z = Here(), at = ns.Coords and ns.Coords() or nil,
            x = type(extra) == "string" and extra:sub(1, 120) or nil })
        while #db.myLog > MYLOG_MAX or (#db.myLog > 0 and now - (db.myLog[#db.myLog].t or 0) > LOG_DAYS * 86400) do
            table.remove(db.myLog)
        end
        ns.kbMemo = nil; ns.historyDirty = true
    end
    -- everything, newest first: { kind, key, t, z, at, with (names), kos, kb, copper, who, paid, x }
    -- kinds: kill, death, kb (a killing blow with no kill told), post (your bounty), claim (you claimed one), claimedMine
    -- (someone claimed yours), paidIn / paidOut, kos (you put them on KOS), note, warnKos, warnWanted, warnStealth
    function ns.MyEvents()
        local out, kbs = {}, {}
        for _, e in ipairs(type(db.myLog) == "table" and db.myLog or {}) do
            if e.k == "kb" then kbs[#kbs + 1] = e
            elseif e.k == "note" then out[#out + 1] = { kind = "note", key = e.key, t = e.t, x = e.x }
            elseif e.k == "card-kos" or e.k == "card-wanted" or e.k == "card-stealth" then
                out[#out + 1] = { kind = e.k == "card-kos" and "warnKos" or e.k == "card-wanted" and "warnWanted" or "warnStealth",
                    key = e.key, t = e.t, z = e.z, at = e.at, x = e.x }
            end
        end
        local usedKb = {}
        for key, L in pairs(type(db.kosLog) == "table" and db.kosLog or {}) do
            local r = db.enemies[key]
            local kos = r and ns.IsKOS(key, nil, r.guild) and true or false
            for _, k in ipairs(L.k or {}) do
                local mine, with = false, {}
                for n in pairs(k.by or {}) do if IsMe(n) then mine = true else with[#with + 1] = n end end
                if mine then
                    table.sort(with)
                    local e = { kind = "kill", key = key, t = k.t or 0, z = k.z, with = with, kos = kos }
                    for i, b in ipairs(kbs) do
                        if not usedKb[i] and b.key == key and math.abs((b.t or 0) - e.t) <= 30 then usedKb[i] = true; e.kb = true; e.at = b.at break end
                    end
                    out[#out + 1] = e
                end
            end
            for _, g in ipairs(L.g or {}) do
                if IsMe(g.who) then out[#out + 1] = { kind = "death", key = key, t = g.t or 0, z = g.z, p = g.p, with = g.with } end
            end
        end
        for i, b in ipairs(kbs) do
            if not usedKb[i] then out[#out + 1] = { kind = "kill", key = b.key, t = b.t, z = b.z, at = b.at, kb = true, with = {},
                kos = (db.enemies[b.key] and ns.IsKOS(b.key, nil, db.enemies[b.key].guild)) and true or false } end
        end
        for key, r in pairs(db.enemies) do
            local w = r.wanted
            if type(w) == "table" then
                local cp = math.floor(tonumber(w.copper) or 0)
                if w.by and IsMe(w.by) then
                    out[#out + 1] = { kind = "post", key = key, t = w.t or 0, copper = cp }
                    for _, c in ipairs(Claims(w)) do
                        out[#out + 1] = { kind = "claimedMine", key = key, t = c.t or 0, z = c.zone, who = c.full or c.by, copper = cp, paid = c.paid and true or false }
                        if type(c.paid) == "number" then out[#out + 1] = { kind = "paidOut", key = key, t = c.paid, who = c.full or c.by, copper = cp } end
                    end
                else
                    for _, c in ipairs(Claims(w)) do
                        if IsMe(c.full or c.by) then
                            out[#out + 1] = { kind = "claim", key = key, t = c.t or 0, z = c.zone, who = w.by, copper = cp, paid = c.paid and true or false }
                            if type(c.paid) == "number" then out[#out + 1] = { kind = "paidIn", key = key, t = c.paid, who = w.by, copper = cp } end
                        end
                    end
                end
            end
            if r.kos and not r.kosFrom and r.kosT then out[#out + 1] = { kind = "kos", key = key, t = r.kosT } end
        end
        table.sort(out, function(a, b) return (a.t or 0) > (b.t or 0) end)
        return out
    end
    -- the numbers: lifetime kills and deaths (every record), your killing blows, KOS kills, bounties won / posted, what
    -- you owe and are owed, who you killed most and who killed you most, your lists, the cards of the last week
    function ns.MyStats()
        local s = { kills = 0, deaths = 0, kbs = tonumber(db.killingBlows) or 0, kosKills = 0, won = 0, wonCopper = 0,
            posted = 0, postedCopper = 0, owe = {}, owed = {}, mostKilled = {}, killedBy = {}, kosAdded = 0, notes = 0,
            avoid = 0, good = 0, met = 0, guilds = 0, kosGuilds = 0, cards = { kos = 0, wanted = 0, stealth = 0 } }
        local guilds = {}
        for key, r in pairs(db.enemies) do
            s.kills, s.deaths = s.kills + (r.kills or 0), s.deaths + (r.deaths or 0)
            if (r.kills or 0) > 0 then s.mostKilled[#s.mostKilled + 1] = { key, r.kills } end
            if (r.deaths or 0) > 0 then s.killedBy[#s.killedBy + 1] = { key, r.deaths } end
            if r.kos and not r.kosFrom then s.kosAdded = s.kosAdded + 1 end
            if r.note then s.notes = s.notes + 1 end
            if r.avoid then s.avoid = s.avoid + 1
            elseif r.good then s.good = s.good + 1
            elseif (r.seen or 0) > 0 then
                s.met = s.met + 1
                if r.guild then guilds[r.guild:lower()] = true end
            end
            local w = r.wanted
            if type(w) == "table" then
                local cp = math.floor(tonumber(w.copper) or 0)
                if w.by and IsMe(w.by) then
                    s.posted, s.postedCopper = s.posted + 1, s.postedCopper + cp
                    for _, d in ipairs(Debts(w)) do
                        if not IsMe(d.full) then s.owe[#s.owe + 1] = { who = d.full, copper = d.copper, key = key, n = d.n } end
                    end
                else
                    for _, c in ipairs(Claims(w)) do
                        if IsMe(c.full or c.by) then
                            s.won, s.wonCopper = s.won + 1, s.wonCopper + cp
                            if not c.paid then s.owed[#s.owed + 1] = { who = w.by, copper = cp, key = key } end
                        end
                    end
                end
            end
        end
        for key, L in pairs(type(db.kosLog) == "table" and db.kosLog or {}) do
            local r = db.enemies[key]
            if r and ns.IsKOS(key, nil, r.guild) then
                for _, k in ipairs(L.k or {}) do for n in pairs(k.by or {}) do if IsMe(n) then s.kosKills = s.kosKills + 1 end end end
            end
        end
        for _ in pairs(guilds) do s.guilds = s.guilds + 1 end
        for _ in pairs(type(db.kosGuilds) == "table" and db.kosGuilds or {}) do s.kosGuilds = s.kosGuilds + 1 end
        local week = time() - 7 * 86400
        for _, e in ipairs(type(db.myLog) == "table" and db.myLog or {}) do
            if (e.t or 0) >= week then
                if e.k == "card-kos" then s.cards.kos = s.cards.kos + 1
                elseif e.k == "card-wanted" then s.cards.wanted = s.cards.wanted + 1
                elseif e.k == "card-stealth" then s.cards.stealth = s.cards.stealth + 1 end
            end
        end
        local function Desc(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end
        table.sort(s.mostKilled, Desc)
        table.sort(s.killedBy, Desc)
        return s
    end
    -- ---- Where they are: every time you see one (nameplate, target, mouseover) or fight one, the map and spot – yours
    -- at that moment (the game won't tell an enemy's; you see them within about 40 yards) – as r.seenAt { m, x, y, t, z,
    -- by }, and for the ones that matter (KOS, a bounty, a fight with you) a history of places, r.where { { m, x, y, t, z,
    -- n } } (the same spot again only counts up). KOS and WANTED ones seen by you go to your guild and friends (at most
    -- once a minute each): their map pin moves for everyone.
    -- (one who only matters by a fight with you – every enemy of a battleground – keeps WHERE_FEW spots: an older one of
    -- a place that has a newer one is counted into it, so "Lately" and the usual places read as before)
    local WHERE_MAX, WHERE_NEAR, SPOT_EVERY = 40, 0.02, 60
    ns.WHERE_FEW = 12
    local spotSent, pinSeen = {}, {}   -- key -> when you last told where they were; key -> the spot their pin has
    local function Matters(key, r) return ns.IsKOS(key, nil, r.guild) or (r.wanted ~= nil) or (r.kills or 0) > 0 or (r.deaths or 0) > 0 end
    local function AddWhere(r, m, x, y, t, z, by)
        if not r.seenAt or (r.seenAt.t or 0) <= t then
            local s = r.seenAt or {}   -- (every second while in sight: the same table)
            s.m, s.x, s.y, s.t, s.z, s.by = m, x, y, t, z, by
            r.seenAt = s
        end
        local key = r.key
        r.where = type(r.where) == "table" and r.where or {}
        local last = r.where[1]
        if last and last.m == m and math.abs((last.x or 0) - x) < WHERE_NEAR and math.abs((last.y or 0) - y) < WHERE_NEAR then
            last.n, last.t = (last.n or 1) + (t - (last.t or 0) > 600 and 1 or 0), math.max(last.t or 0, t)   -- (a new visit after 10 min)
            last.z = last.z or z
            return false
        end
        table.insert(r.where, 1, { m = m, x = x, y = y, t = t, z = z, n = 1 })
        table.sort(r.where, Newest)
        local W = r.where
        if #W > ns.WHERE_FEW and r.wanted == nil and not ns.IsKOS(key or "", nil, r.guild) then
            for i = #W, 2, -1 do
                if #W <= ns.WHERE_FEW then break end
                local old = W[i]
                for j = 1, i - 1 do
                    if (W[j].z or "?") == (old.z or "?") then
                        W[j].n = (W[j].n or 1) + (old.n or 1)
                        table.remove(W, i)
                        break
                    end
                end
            end
        end
        while #r.where > WHERE_MAX do table.remove(r.where) end
        return true
    end
    function ns.NoteWhere(key, how)
        local r = key and db.enemies[key]
        if not r then return end
        if not ns.PlayerPos then return end
        local m, x, y = ns.PlayerPos()   -- (all three: "a and f()" would keep only the first)
        if not (m and x and y) or (x == 0 and y == 0) then return end
        x, y = math.floor(x * 1000 + 0.5) / 1000, math.floor(y * 1000 + 0.5) / 1000
        local now, z = time(), Here()
        r.key = r.key or key
        if Matters(key, r) then
            AddWhere(r, m, x, y, now, z)
        else
            local s = r.seenAt or {}   -- (every second while in sight: the same table)
            s.m, s.x, s.y, s.t, s.z = m, x, y, now, z
            r.seenAt = s
        end
        -- KOS / WANTED: on the map – your own pin moved when they've moved (or every 30 s: it stays fresh); seen every
        -- second while in sight, so not more than that
        local pinned = ns.IsKOS(key, nil, r.guild) or (r.wanted and IsOpen(r.wanted))   -- (the one answer, not the whole state: every second)
        local p = pinned and pinSeen[key]
        if pinned and ns.SeenPinsChanged and (not p or now - p.t >= 30 or p.m ~= m
                or math.abs(p.x - x) >= WHERE_NEAR or math.abs(p.y - y) >= WHERE_NEAR) then
            pinSeen[key] = { m = m, x = x, y = y, t = now }
            ns.SeenPinsChanged(key)
        end
        -- and the others' maps too
        if KOSShare() and pinned and now - (spotSent[key] or 0) >= SPOT_EVERY then
            spotSent[key] = now
            SendKOS({ VER, "S", key, Clean(r.name, 40) or key, r.class or "", MyFull(), now, m, math.floor(x * 1000 + 0.5),
                math.floor(y * 1000 + 0.5), z or "" })
        end
    end
    -- someone's sighting: only their own, recent, on a real map spot
    local function WhereApply(key, f, from)
        local now = time()
        local who, t = Clean(f[4], 60), Int(f[5], 1, now + 300)
        local m, x, y = Int(f[6], 1, 100000), Int(f[7], 0, 1000), Int(f[8], 0, 1000)
        if not (who and t and m and x and y) or now - t > 86400 or not Same(who, from) or IsMe(who) then return end
        if not db.enemies[key] and LogKeys() >= LOG_KEYS then return end
        local nm = Clean(f[2], 40)
        if nm and not nm:find("^[%a\128-\255]+ ?[%a\128-\255]*$") then nm = nil end
        local r = ns.EnemyRecord(key, nm)
        r.key = r.key or key
        if not r.class or r.class == "" then
            local cl = Clean(f[3], 12)
            if cl and cl:find("^%u+$") then r.class = cl end
        end
        AddWhere(r, m, x / 1000, y / 1000, t, Clean(f[9], 40), who)
        if r.seenAt and r.seenAt.t == t then r.seenAt.by = who end
        if not r.lastSeen or r.lastSeen < t then r.lastSeen = t end
        if ns.SeenPinsChanged then ns.SeenPinsChanged(key) end
    end
    -- where they usually are: the places of their history, the most visits first ({ { z, n } })
    function ns.UsualPlaces(key, max)
        local r = db.enemies[key]
        local by, out = {}, {}
        for _, w in ipairs(r and type(r.where) == "table" and r.where or {}) do
            local z = w.z or "?"
            by[z] = (by[z] or 0) + (w.n or 1)
        end
        for z, n in pairs(by) do out[#out + 1] = { z, n } end
        table.sort(out, function(a, b) return a[2] > b[2] end)
        while #out > (max or 3) do table.remove(out) end
        return out
    end
    -- one player's: the latest gank and kill (when, where) and who
    function ns.KOSLogFor(key)
        local L = KLog(key)
        if not L then return nil end
        return { k = L.k or {}, g = L.g or {} }
    end
    -- One bounty, in the order the protocol has always had; the note is cut to keep it under the 255-byte limit.
    local function SendAdd(key, r, fromSync)
        local w = r.wanted
        local rk = key .. (w.t or 0)
        if not fromSync then recent[rk] = time() end
        local c = Limit(w) == 1 and w.claimed or nil   -- (several kills: the claims go one by one, as R)
        local f = { VER, "A", key, r.name or key, r.class or "", (w.copper and tostring(w.copper)) or w.reward or "", "",
            w.by or MyFull(), w.t or 0, c and c.by or "", c and c.t or 0, c and c.full or "", (c and w.paid) and tostring(w.paid) or "0",
            c and (Clean(c.zone, 40) or "") or "", w.forever and 1 or 0, Limit(w) }
        local room = 250 - #table.concat(f, SEP)
        local note = w.note or ""
        if #note > room then note = room > 0 and (note:sub(1, room):gsub("[\192-\255][\128-\191]*$", "")) or "" end
        f[7] = note
        Send(f, fromSync and rk or nil)
        if fromSync then recent[rk] = recent[rk] or 0 end
        if w.claims and fromSync then   -- the kills so far, each with whether it's paid
            for _, cl in ipairs(w.claims) do
                Send({ VER, "R", key, cl.full or cl.by, cl.t or 0, w.t or 0, Clean(cl.zone, 40) or "", cl.paid and 1 or 0 })
            end
        end
    end

    local function ForeignCounts(poster)
        local all, his = 0, 0
        for _, r in pairs(db.enemies) do
            local w = r.wanted
            if w and not ns.WantedMine(w) then
                all = all + 1
                if poster and Same(w.by, poster) then his = his + 1 end
            end
        end
        return all, his
    end
    local function Gone(key) db.wantedGone = type(db.wantedGone) == "table" and db.wantedGone or {}; return db.wantedGone, db.wantedGone[key] end

    -- reward: copper, or text like "50g 20s"; a bounty needs one. forever: no end date (stays until claimed or
    -- taken down).
    function ns.SetWanted(key, name, reward, note, forever, kills)
        if not key then return false end
        kills = math.max(1, math.min(MAX_KILLS, math.floor(tonumber(kills) or 1)))
        key, name = ns.ProperName(key), ns.ProperName(name)   -- "bob-smith" is Bob-Smith
        if not ValidKey(key) then
            local why = "That isn't a player name WatchX can use."
            Print("'" .. tostring(name or key) .. "' isn't a player name WatchX can use.") return false, why
        end
        local bad = ns.NameProblem(key)   -- only names the game would take go on the list (and out to others)
        if bad then Print(bad) return false, bad end
        local copper = type(reward) == "number" and math.floor(reward) or ns.ParseMoney(tostring(reward or ""))
        if not copper or copper <= 0 then
            Print("A bounty needs a reward in gold, silver or copper, like |cffffd100/wx wanted Name: 50g ninja looter|r.")
            return false, "Put in a reward"
        end
        copper = math.min(copper, 1e10)
        local old = db.enemies[key] and db.enemies[key].wanted
        if old and #Debts(old) > 0 then
            local why = "It was claimed and isn't paid yet. Settle that first."
            Print("The bounty on " .. (db.enemies[key].name or key) .. " was claimed and isn't paid yet. Settle that first.") return false, why
        end
        if old and IsOpen(old) and not ns.WantedMine(old) then
            local why = Show(old.by) .. " has a bounty on them, and only they can change it."
            Print(why) return false, why
        end
        local r = ns.EnemyRecord(key, name)
        local fresh = not old or old.copper ~= copper or Limit(old) ~= kills   -- (new, or a new reward: said in guild; a note isn't)
        r.wanted = { copper = copper, note = Clean(note, MAX_NOTE), by = MyFull(), t = time(), forever = forever and true or nil,
            kills = kills > 1 and kills or nil }
        r.wantedHide = nil
        local gone = Gone(key)
        gone[key] = nil
        SendAdd(key, r)
        local per = kills > 1 and (" a kill, up to " .. kills .. " kills") or ""
        local to = (db.wantedGuild ~= false and db.wantedFriends ~= false and "your guild and friends")
            or (db.wantedGuild ~= false and "your guild") or (db.wantedFriends ~= false and "your friends") or nil
        Print("You posted a |cffffa000WANTED|r on " .. r.name .. " for " .. Money(copper) .. per
            .. (r.wanted.note and (" (" .. r.wanted.note .. ")") or "") .. "."
            .. (to and (" |cffaaaaaaIt goes out to " .. to .. " with WatchX.|r") or ""))
        if fresh then
            local seen = r.lastSeen and ns.WhereSeen and ns.WhereSeen(r)
            seen = seen and (" Last seen in " .. seen .. ", " .. Fmt(math.max(0, time() - r.lastSeen)) .. " ago.") or ""
            Announce("WANTED: " .. r.name .. ", " .. Gold(copper) .. (kills > 1 and (" per kill, up to " .. kills .. " kills") or " reward")
                .. (r.wanted.note and (" (" .. r.wanted.note .. ")") or "") .. ". Kill them and claim it!" .. seen)
        end
        Changed()
        return true
    end

    -- Your own bounty: taken down for everyone (and it won't come back from someone who was offline then).
    -- Someone else's can't be (it goes when it's claimed and paid, or old).
    function ns.RemoveWanted(key)
        local r = key and db.enemies[key]
        if not (r and r.wanted) then return end
        local w = r.wanted
        if not ns.WantedMine(w) then
            Print("Only " .. Show(w.by) .. " can take this bounty down.")
            return false
        end
        Send({ VER, "D", key, w.by or MyFull(), time() })
        local gone = Gone(key)
        gone[key] = { t = w.t or time(), mine = true, at = time() }
        r.wanted = nil
        -- only here for the bounty (never seen, nothing else on it): gone from History too
        if not (r.kos or r.avoid or r.good or r.note or (r.seen or 0) > 0 or (r.kills or 0) > 0 or (r.deaths or 0) > 0) then
            db.enemies[key] = nil
        end
        Print("You took down your bounty on " .. (r.name or key) .. ".")
        Changed()
    end

    -- A kill by you or your group (ns.OnPlayerKill): the bounty is yours.
    function ns.OnWantedKill(key)
        local w, r, held = ns.Wanted(key)
        if not w then return end
        key = held or key
        local zone = Plain(GetZoneText and GetZoneText())
        local sub = Plain(GetSubZoneText and GetSubZoneText())
        zone = type(zone) == "string" and zone ~= "" and zone or nil
        if zone and type(sub) == "string" and sub ~= "" and sub ~= zone then zone = sub .. ", " .. zone end
        if ns.WantedMine(w) then   -- your own bounty: no claim (it stays up for someone else to earn)
            Print("|cffffd100" .. (r.name or key) .. "|r died, but the bounty on them is your own. Nothing is claimed and it stays up.")
            return
        end
        local c = { by = MyFull(), full = MyFull(), t = time(), zone = Clean(zone, 40) }
        if not AddClaim(w, c) then return end
        Send({ VER, "C", key, c.by, c.t, w.t or 0, c.full, c.zone or "" })
        Card("bountyKill", r.name or key, ns.WantedReward(w), "from " .. Show(w.by),   -- (never your own here: that one returned above)
            "You claimed " .. (ns.WantedReward(w) or "the bounty") .. " for " .. (r.name or key) .. (zone and (" in " .. zone) or "")
            .. KillsWords(w) .. ". " .. Show(w.by) .. " pays you by mail.", r.class)
        Changed()
    end

    -- Paid (by mail, or "Mark paid" after a trade): only the one who put it up.
    function ns.MarkPaid(key, who)
        local r = key and db.enemies[key]
        local w = r and r.wanted
        if not (w and ns.WantedMine(w)) then return false end
        local debts = Debts(w)
        local e
        for _, x in ipairs(debts) do if not who or Same(x.full, who) then e = x; break end end
        if not e then return false end
        local upto = time()
        PayClaims(w, e.full, upto)
        Send({ VER, "P", key, w.by or MyFull(), w.t or 0, e.full, upto })
        local kills = e.n > 1 and (" (" .. e.n .. " kills)") or ""
        Print("|cff40ff40Bounty paid.|r " .. Show(e.full) .. " got " .. Money(e.copper) .. kills .. " for " .. (r.name or key) .. ".")
        Announce("BOUNTY PAID: " .. Show(e.full) .. " got " .. Gold(e.copper) .. kills .. " for " .. (r.name or key) .. ".")
        Changed()
        return true
    end
    -- The bounties others owe you (you claimed them, not paid yet): { key, r, w }.
    function ns.OwedToMe()
        local out = {}
        for key, r in pairs(db and db.enemies or {}) do
            local w = r.wanted
            if w and not ns.WantedMine(w) then
                for _, e in ipairs(Debts(w)) do
                    if IsMe(e.full) then out[#out + 1] = { key = key, r = r, w = w, copper = e.copper, n = e.n } end
                end
            end
        end
        return out
    end
    -- The claimed bounties you still owe: { key, r, w } (your own kill on your own bounty owes nothing).
    function ns.OwedBounties()
        local out = {}
        for key, r in pairs(db and db.enemies or {}) do
            local w = r.wanted
            if w and ns.WantedMine(w) then
                for _, e in ipairs(Debts(w)) do
                    if not IsMe(e.full) then out[#out + 1] = { key = key, r = r, w = w, to = e.full, copper = e.copper, n = e.n, t = e.t } end
                end
            end
        end
        table.sort(out, function(a, b) return (a.t or 0) < (b.t or 0) end)
        return out
    end

    -- ---- receiving. Every message is from another player and is checked as such: names, numbers, sizes; who may
    -- do what (only the poster takes a bounty down or marks it paid; a claim is always the sender's own); a bounty
    -- passed on by someone else can be learned, never change one you have; never one "by you" from anyone else.
    local function Apply(op, f, from)
        local key = ns.ProperName(f[1])   -- (one written in small letters by someone else is the same player)
        if not ValidKey(key) or ns.NameProblem(key) then return end   -- (a name no player can have: not taken in)
        local now = time()
        if op == "A" then
            local t = Int(f[7], 1, now + 300)
            local forever = f[13] == "1"
            if not t or (not forever and now - t > OPEN_DAYS * 86400) then return end
            local _, gone = Gone(key)
            if gone and (gone.t or 0) >= t then return end              -- taken down (or ran out): stays down
            local by = Clean(f[6], 60) or from
            if IsMe(by) then return end                                 -- yours only come from you
            local r = db.enemies[key]
            local w = r and r.wanted
            recent[key .. t] = now
            local kills = Int(f[14], 1, MAX_KILLS) or 1
            if w then
                if (w.t or 0) > t then return end                       -- we know a newer one
                if (w.t or 0) == t then
                    if kills > 1 then                                   -- (its kills come as R messages)
                        if not ns.WantedMine(w) and Same(by, w.by) then w.kills = kills end   -- (never yours, and only its own poster's count)
                        return
                    end
                    -- the same bounty: a claim or payment we missed (never on yours, never a claim in your name)
                    if not ns.WantedMine(w) then
                        local cby = Clean(f[8], 60)
                        if not w.claimed and cby and not IsMe(cby) then
                            w.claimed = { by = cby, t = Int(f[9], 1, now + 300) or t, full = Clean(f[10], 60) or cby, zone = Clean(f[12], 40) }
                            Changed()
                        end
                        local pt = f[11] ~= "0" and f[11] ~= "" and (Int(f[11], 1, now + 300) or (f[11] == "1" and now)) or nil
                        if w.claimed and not w.paid and pt and not ClaimedByMe(w) then w.paid = pt; Changed() end
                    end
                    return
                end
                -- a newer one: only from the same poster, and never over a claim that isn't paid
                if not Same(by, w.by) or #Debts(w) > 0 then return end
            else
                local all, his = ForeignCounts(by)
                if all >= FOREIGN_MAX or his >= PER_POSTER_MAX then return end
            end
            if not r then
                local nm = Clean(f[2], 40)
                if not (nm and nm:find("^[%a\128-\255]+ ?[%a\128-\255]*$")) then nm = nil end
                r = ns.EnemyRecord(key, nm)                              -- named once, never renamed from outside
            end
            if not r.class then
                local cl = Clean(f[3], 12)
                if cl and cl:find("^%u+$") then r.class = cl end
            end
            local cp = Int(f[4], 1, 1e10)
            r.wanted = { copper = cp, reward = (not cp) and Clean(f[4], MAX_REWARD) or nil, note = Clean(f[5], MAX_NOTE),
                by = by, t = t, forever = forever or nil, kills = kills > 1 and kills or nil }
            local cby = Clean(f[8], 60)
            if cby and not IsMe(cby) and kills == 1 then
                r.wanted.claimed = { by = cby, t = Int(f[9], 1, now + 300) or t, full = Clean(f[10], 60) or cby, zone = Clean(f[12], 40) }
                local pt = f[11] ~= "0" and f[11] ~= "" and (Int(f[11], 1, now + 300) or (f[11] == "1" and now)) or nil
                if pt then r.wanted.paid = pt end
            end
            if now - t < 600 and not r.wanted.claimed then
                Card("bountyNew", r.name or key, ns.WantedReward(r.wanted), "from " .. Show(by),
                    Show(by) .. " posted a WANTED on " .. (r.name or key)
                    .. (ns.WantedReward(r.wanted) and (" for " .. ns.WantedReward(r.wanted) .. (kills > 1 and (" a kill, up to " .. kills .. " kills") or "")) or "")
                    .. (r.wanted.note and (" (" .. r.wanted.note .. ")") or "") .. ".", r.class)
            end
            Changed()
        elseif op == "D" then
            local r = db.enemies[key]
            local w = r and r.wanted
            local t = Int(f[3], 1, now + 300)
            if w and t and t >= (w.t or 0) and Same(from, w.by) then     -- only the poster takes it down
                local gone = Gone(key)
                gone[key] = { t = w.t or t, at = now }
                r.wanted = nil
                Changed()
            end
        elseif op == "C" then
            local r = db.enemies[key]
            local w = r and r.wanted
            if not w or Settled(w) or Int(f[4], 0, now + 300) ~= (w.t or 0) or IsMe(from) then return end
            local ct = Int(f[3], 1, now + 300) or now
            -- the claimer is the sender, always. One kill: the earliest wins (then the name), the same on every
            -- client; several: each kill counts once, the earliest up to the limit
            local c = { by = from, full = from, t = ct, zone = Clean(f[6], 40) }
            if not AddClaim(w, c) then return end
            local where = c.zone and (" in " .. c.zone) or ""
            if ns.WantedMine(w) then
                Announce("BOUNTY CLAIMED: " .. Show(from) .. " killed " .. (r.name or key) .. where .. KillsWords(w) .. ", " .. RewardWords(w) .. " reward.")
                Card("bountyOwe", r.name or key, ns.WantedReward(w), "to " .. Show(from),
                    Show(from) .. " killed " .. (r.name or key) .. where .. KillsWords(w) .. " and claimed your bounty. You owe them "
                    .. (ns.WantedReward(w) or "the reward") .. ". Pay it at a mailbox.", r.class)
            else
                Card("bountyKill", r.name or key, ns.WantedReward(w), "by " .. Show(from),
                    Show(from) .. " killed " .. (r.name or key) .. where .. KillsWords(w) .. " and claimed "
                    .. (w.by and (Show(w.by) .. "'s bounty") or "the bounty") .. (ns.WantedReward(w) and (" of " .. ns.WantedReward(w)) or "") .. ".", r.class)
            end
            Changed()
        elseif op == "R" then
            local r = db.enemies[key]
            local w = r and r.wanted
            if not w or ns.WantedMine(w) or Limit(w) == 1 or Int(f[4], 0, now + 300) ~= (w.t or 0) then return end
            local who = Clean(f[2], 60)
            if not who or IsMe(who) then return end
            local c = { by = who, full = who, t = Int(f[3], 1, now + 300) or now, zone = Clean(f[5], 40), paid = f[6] == "1" and now or nil }
            if AddClaim(w, c) then Changed() end
        elseif op == "P" then
            local r = db.enemies[key]
            local w = r and r.wanted
            if w and #Debts(w) > 0 and Same(from, w.by) and Int(f[3], 0, now + 300) == (w.t or 0) then
                local who = Clean(f[4], 60)
                local mineBefore = false
                for _, e in ipairs(Debts(w)) do if IsMe(e.full) and (not who or Same(who, e.full)) then mineBefore = true end end
                PayClaims(w, who, Int(f[5], 1, now + 300))
                if mineBefore then
                    Card("bountyPaid", r.name or key, ns.WantedReward(w), "from " .. Show(w.by),
                        Show(w.by) .. " paid you " .. (ns.WantedReward(w) or "the bounty") .. " for " .. (r.name or key) .. ". Check your mail.", r.class)
                end
                Changed()
            end
        end
    end

    -- Someone logged in: everyone sends what they know, a few seconds apart, skipping what was just sent (also
    -- what someone else sends while ours waits). Your own take-downs go along, so they stay down everywhere.
    local replyAt, lastReply
    local function Reply()
        replyAt = nil
        if lastReply and time() - lastReply < 60 then   -- (sent a moment ago: again once the minute's up, not never)
            replyAt = true
            C_Timer.After(61 - (time() - lastReply), function() ns.Safe("wanted", Reply) end)
            return
        end
        lastReply = time()
        local now = time()
        if KOSShare() then   -- your own KOS players (the newest first, at most 150)
            local mine = {}
            for key, r in pairs(db.enemies) do if r.kos and not r.kosFrom then mine[#mine + 1] = key end end
            table.sort(mine, function(a, b) return (db.enemies[a].kosT or 0) > (db.enemies[b].kosT or 0) end)
            for i = 1, math.min(#mine, KOS_SYNC_MAX) do
                local key, r = mine[i], db.enemies[mine[i]]
                r.kosT = r.kosT or (now - i)   -- (KOS from before sharing: a time of its own, so it can be taken off)
                if not (recent["K" .. key .. r.kosT] and now - recent["K" .. key .. r.kosT] < 60) then SendKOSAdd(key, r, true) end
            end
        end
        if KOSShare() then   -- your own kills and ganks for the standings (the newest first)
            local mine = {}
            for key, L in pairs(type(db.kosLog) == "table" and db.kosLog or {}) do
                for _, e in ipairs(L.k or {}) do
                    if now - (e.t or 0) < LOG_DAYS * 86400 then
                        for name in pairs(e.by or {}) do if IsMe(name) then mine[#mine + 1] = { "X", key, e } end end
                    end
                end
                for _, e in ipairs(L.g or {}) do
                    if now - (e.t or 0) < LOG_DAYS * 86400 and IsMe(e.who) then mine[#mine + 1] = { "Y", key, e } end
                end
            end
            table.sort(mine, function(a, b) return (a[3].t or 0) > (b[3].t or 0) end)
            for i = 1, math.min(#mine, LOG_SYNC) do
                local op, key, e = mine[i][1], mine[i][2], mine[i][3]
                if not (recent[op .. key .. e.t] and now - recent[op .. key .. e.t] < 60) then SendLog(op, key, MyFull(), e.t, e.z, true, e) end
            end
        end
        if not On() then return end
        for key, r in pairs(db.enemies) do
            local w = r.wanted
            if w and w.t and not (recent[key .. w.t] and now - recent[key .. w.t] < 60) then SendAdd(key, r, true) end
        end
        for key, g in pairs(type(db.wantedGone) == "table" and db.wantedGone or {}) do
            if g.mine and now - (g.at or 0) < GONE_DAYS * 86400 then Send({ VER, "D", key, MyFull(), now }) end
        end
        for key, r in pairs(db.enemies) do   -- your kills not paid yet: again (the poster may have been away)
            local w = r.wanted
            if w and not ns.WantedMine(w) then
                for _, c in ipairs(Claims(w)) do
                    if not c.paid and IsMe(c.full or c.by) then Send({ VER, "C", key, c.by, c.t or 0, w.t or 0, c.full or c.by, c.zone or "" }) end
                end
            end
        end
    end

    -- /wx kos: where your KOS list goes, what went out and what came from whom this session (and why some wasn't
    -- taken). /wx kos send: your list out now.
    local function KOSMine()
        local n = 0
        for _, r in pairs(db.enemies) do if r.kos and not r.kosFrom then n = n + 1 end end
        return n
    end
    local function KOSWhere()
        local to = {}
        if db.kosGuild ~= false and Plain(IsInGuild and IsInGuild()) == true then to[#to + 1] = "your guild" end
        local fl = db.kosFriends ~= false and Friends() or {}
        if #fl > 0 then
            local names = {}
            for i = 1, math.min(4, #fl) do names[i] = Show(fl[i]) end
            to[#to + 1] = #fl .. (#fl == 1 and " friend online" or " friends online") .. " (" .. table.concat(names, ", ") .. (#fl > 4 and ", …" or "") .. ")"
        end
        return to
    end
    function ns.KOSSendNow()
        if not KOSShare() then
            Print("KOS sharing is off. Turn on Share my KOS list, and With my guild or With my friends, in Settings > KOS & bounties.")
            return
        end
        local to = KOSWhere()
        if #to == 0 then Print("There's nobody to send your KOS list to right now, as no guild or friend you share with is online.") return end
        lastReply = nil
        Reply()
        Print("Sending your " .. math.min(KOSMine(), KOS_SYNC_MAX) .. " KOS players to " .. table.concat(to, " and ")
            .. ", one a second. |cffaaaaaaThey can type /wx kos to see what came.|r")
    end
    function ns.KOSWhy()
        local function On2(v) return v ~= false and "|cff40ff40on|r" or "|cffff4040off|r" end
        Print("|cffff3030KOS sharing|r settings: Share my KOS list " .. On2(db.kosShare) .. ", With my guild " .. On2(db.kosGuild)
            .. ", With my friends " .. On2(db.kosFriends) .. ", Take their KOS lists " .. On2(db.kosTake) .. ".")
        local to = KOSWhere()
        Print(#to > 0 and ("Your KOS list goes to " .. table.concat(to, " and ") .. ".")
            or "Your KOS list goes to |cffff4040nobody right now|r, as no guild or friend you share with is online.")
        Print("You have " .. KOSMine() .. " KOS players of your own, and " .. kst.sent .. " went out this session."
            .. (kst.failed > 0 and (" |cffff4040The game refused " .. kst.failed .. " messages.|r") or ""))
        local hello = {}
        for who, chan in pairs(kst.hello) do hello[#hello + 1] = Show(who) .. (chan == "WHISPER" and " (whisper)" or "") end
        table.sort(hello)
        Print(#hello > 0 and ("WatchX players heard this session: " .. table.concat(hello, ", ") .. ".")
            or "No WatchX players heard yet this session.")
        local any = false
        local WORDS = { ["had already"] = "you had already", ["on your own list"] = "on your own list already",
            ["you took off"] = "you took off before" }
        for who, h in pairs(kst.heard) do
            any = true
            local parts = {}
            for _, k in ipairs({ "new", "updated", "had already", "on your own list", "you took off" }) do
                if h[k] then parts[#parts + 1] = h[k] .. " " .. (WORDS[k] or k) end
            end
            for k, n in pairs(h) do
                if not (k == "new" or k == "updated" or k == "had already" or k == "on your own list" or k == "you took off") then
                    parts[#parts + 1] = "|cffff4040" .. n .. " not taken (" .. k .. ")|r"
                end
            end
            Print("  KOS from " .. Show(who) .. ": " .. table.concat(parts, ", ") .. ".")
        end
        if not any then Print("  No KOS heard from anyone this session.") end
        Print("|cffaaaaaaTo test it with a friend online, type /wx kos send on one side. Then /wx kos on the other side shows what came.|r")
    end

    -- Per sender at most 40 messages a minute (a flood is dropped, not shown).
    local buckets = {}
    local presenceAt   -- (when you last said "here" to the guild)
    local function Allowed(from, kos)
        local id = kos and (from .. ":K") or from   -- (a KOS list comes all at once, one a second: its own count)
        local now, b = GetTime(), buckets[id]
        if not b or now - b.start > 60 then b = { start = now, n = 0 }; buckets[id] = b end
        b.n = b.n + 1
        return b.n <= (kos and 90 or 40)
    end

    local waxCache, waxAt
    function ns.WatchXGuild()
        local now = GetTime()
        if waxCache and now - waxAt < 5 then return waxCache end
        local out = {}
        local seen = ns.waxSeen or {}
        if next(seen) and IsInGuild and Plain(IsInGuild()) == true and GetNumGuildMembers and GetGuildRosterInfo then
            local n = tonumber(Plain(GetNumGuildMembers())) or 0
            for i = 1, n do
                local name, _, _, _, _, _, _, _, online = GetGuildRosterInfo(i)
                name, online = Plain(name), Plain(online)
                if type(name) == "string" and online then
                    for who, w in pairs(seen) do
                        if Same(who, name) then out[#out + 1] = { name = who, ver = w.ver } break end
                    end
                end
            end
        end
        table.sort(out, function(a, b) return a.name:lower() < b.name:lower() end)
        waxCache, waxAt = out, now
        return out
    end
    -- runs WatchX? (heard from this session: a hello, an answer, anything of WatchX's – by guild or whisper)
    function ns.HasWatchX(name)
        local seen = ns.waxSeen
        if not seen or type(name) ~= "string" then return false end
        if seen[name] then return true end
        for who in pairs(seen) do if Same(who, name) then return true end end
        return false
    end
    local function OnMessage(prefix, text, channel, from)
        -- (bounties and KOS both off: only who runs WatchX is noted, for Who's online – that off too: nothing)
        local quiet = not On() and db.kosTake == false and not KOSShare()
        if quiet and db.whoButton == false then return end
        text, channel, from = Plain(text), Plain(channel), Plain(from)
        if type(text) ~= "string" or type(from) ~= "string" or #text > 255 or #from > 60 then return end
        local f = {}
        for part in (text .. SEP):gmatch("(.-)" .. SEP) do f[#f + 1] = part end
        if f[1] ~= VER then return end
        -- your own message back from the guild channel: it tells how the others see your name
        if f[2] == "H" and f[3] and f[3] == ns.helloNonce then
            if Same(from, Me()) then ns.myFull = from end
            return
        end
        if IsMe(from) then return end
        if channel ~= "WHISPER" and channel ~= "GUILD" then return end
        local op0 = f[2]
        -- who runs WatchX: everyone heard from (the Enemies window counts your guild's online now), and their version
        -- (a hello carries it; "I" is the answer to one: "I'm here too")
        ns.waxSeen = ns.waxSeen or {}
        local ws = ns.waxSeen[from] or {}
        ns.waxSeen[from] = ws
        ws.at, ws.chan = time(), channel
        local v = (op0 == "H" and f[4]) or (op0 == "I" and f[3]) or nil
        if type(v) == "string" and v:find("^%d+%.%d+[%.%d]*$") and #v <= 12 then ws.ver = v end
        if op0 == "I" then return end
        if op0 == "H" and channel == "GUILD" and (not presenceAt or time() - presenceAt > 60) then
            presenceAt = time()
            SendVia({ VER, "I", tostring(ns.GetVersion and ns.GetVersion() or "") }, nil, true, false)
        elseif op0 == "H" and channel == "WHISPER" and IsFriend(from) and not (ws.toldAt and time() - ws.toldAt < 60) then
            -- a friend's hello: "I'm here too" back to them alone (before, only the guild was answered – a friend
            -- online before you never showed as running WatchX)
            ws.toldAt = time()
            Queue({ msg = table.concat({ VER, "I", tostring(ns.GetVersion and ns.GetVersion() or "") }, SEP),
                chan = "WHISPER", to = from, at = time() })
        end
        if quiet then return end
        local kosOp = op0 == "K" or op0 == "U" or op0 == "X" or op0 == "Y" or op0 == "S"   -- (X / Y: kills and ganks; S: seen where)
        -- bounties and KOS each by their own settings (whispers only from your friends)
        local function From(guildKey, friendsKey)
            if channel == "WHISPER" then return db[friendsKey] ~= false and IsFriend(from) end
            return db[guildKey] ~= false
        end
        local wantOK = On() and From("wantedGuild", "wantedFriends")
        local kosOK = From("kosGuild", "kosFriends")
        if op0 == "H" then kst.hello[from] = channel end
        if kosOp then
            if not (kosOK and db.kosTake ~= false) then
                if op0 == "K" then
                    KNote(from, (channel == "WHISPER" and not IsFriend(from)) and "whispered, not on your friends list"
                        or "your settings say no")
                end
                return
            end
        elseif op0 == "H" then
            if not (wantOK or (kosOK and KOSShare())) then return end
        elseif not wantOK then
            return
        end
        if not Allowed(from, kosOp) then if op0 == "K" then KNote(from, "too many at once") end return end
        local op = table.remove(f, 1) and table.remove(f, 1)
        if kosOp then
            if op == "X" or op == "Y" or op == "S" then
                local key = ns.ProperName(f[1])
                if ValidKey(key) and not ns.NameProblem(key) then
                    if op == "S" then WhereApply(key, f, from) else LogApply(op, key, f, from) end
                end
            else
                KOSApply(op, f, from)
            end
            return
        end
        if op == "H" then
            if not replyAt then
                replyAt = true
                C_Timer.After(2 + math.random() * 4, function() ns.Safe("wanted", Reply) end)
            end
        else
            Apply(op, f, from)
        end
    end

    -- Old ones go: open bounties after two weeks, paid ones after three days, claimed-not-paid after two weeks; and
    -- they don't come back from someone who still has them. Old take-down notes go after a while too.
    local function Expire()
        local now = time()
        local gone = Gone("")
        for key, r in pairs(db.enemies) do
            local w = r.wanted
            -- claims by the one who put it up (allowed before 2.30.3): taken off, so the bounty is open again
            if w and w.by then
                if w.claimed and Same(w.claimed.full or w.claimed.by, w.by) then w.claimed, w.paid = nil, nil end
                for i = #(w.claims or {}), 1, -1 do
                    local c = w.claims[i]
                    if Same(c.full or c.by, w.by) then table.remove(w.claims, i) end
                end
                if w.claims and #w.claims == 0 then w.claims = nil end
            end
            local last = w and Last(w)
            local debts = w and #Debts(w) or 0
            if w and ((Settled(w) and now - (w.paid or (last and last.t) or 0) > CLAIMED_DAYS * 86400)
                    or (debts > 0 and now - ((last and last.t) or 0) > OPEN_DAYS * 86400)
                    or (debts == 0 and IsOpen(w) and not w.forever and now - (w.t or 0) > OPEN_DAYS * 86400)) then
                gone[key] = { t = w.t or now, at = now, mine = ns.WantedMine(w) or nil }
                r.wanted = nil
            end
        end
        for key, g in pairs(gone) do
            if type(g) ~= "table" or now - (g.at or 0) > GONE_DAYS * 86400 then gone[key] = nil end
        end
        for k, at in pairs(recent) do if now - at > 3600 then recent[k] = nil end end
        for key, L in pairs(type(db.kosLog) == "table" and db.kosLog or {}) do   -- the standings: two months
            for _, list in ipairs({ L.k or {}, L.g or {} }) do
                for i = #list, 1, -1 do if now - (list[i].t or 0) > LOG_DAYS * 86400 then table.remove(list, i) end end
            end
            if #(L.k or {}) == 0 and #(L.g or {}) == 0 then db.kosLog[key] = nil end
        end
    end

    -- ---- paying by mail: at a mailbox a button under the mail window – one bounty, or all you owe at once. A click
    -- asks once (who, how much), then WatchX sends the mails itself through the game's mail functions, one after the
    -- other (the next when the game says the last went) – nothing of Blizzard's mail window is touched. Each mail that
    -- goes out marks its bounty paid, for everyone.
    local payBtn, pending, payAll
    local function Subject(key) return "Bounty: " .. (Clean((db.enemies[key] and db.enemies[key].name) or key, 40) or key) end
    local UpdatePayButton
    -- one mail: the gold to the one who claimed it
    local function SendOne(o)
        local r = db.enemies[o.key]
        local w = r and r.wanted
        local e
        for _, x in ipairs(w and ns.WantedMine(w) and Debts(w) or {}) do if Same(x.full, o.to) then e = x end end
        if not e then return false end
        if not (SetSendMailMoney and SendMail) then Print("Mail can't be sent from here.") return false end
        local money = math.floor(e.copper or 0)
        if GetMoney and money > (tonumber(Plain(GetMoney())) or 0) then
            Print("You don't have " .. Money(money) .. " for " .. Show(e.full) .. ".") return false
        end
        if not SetSendMailMoney(money) then Print("The game didn't take the money for the mail.") return false end
        pending = { key = o.key, to = e.full }
        SendMail(e.full, Subject(o.key), "WatchX bounty on " .. (r.name or o.key) .. (e.n > 1 and (", " .. e.n .. " kills") or "") .. ".")
        return true
    end
    local function NextOne()
        if pending or not payAll or not (MailFrame and MailFrame:IsShown()) then return end
        local o = ns.OwedBounties()[1]
        if not o then
            payAll = nil
            Print("|cff40ff40All your bounties are paid.|r")
            return
        end
        if not SendOne(o) then payAll = nil end
        UpdatePayButton()
    end
    function UpdatePayButton()
        if not (MailFrame and MailFrame:IsShown()) then if payBtn then payBtn:Hide() end return end
        local owed = ns.OwedBounties()
        if #owed == 0 or not On() then if payBtn then payBtn:Hide() end return end
        if not payBtn then
            payBtn = CreateFrame("Button", "WatchXPayBounty", MailFrame)
            if ns.StyleButton then ns.StyleButton(payBtn) end   -- (WatchX's own look, gold on dark)
            payBtn:SetNormalFontObject("GameFontNormal")
            payBtn:SetHighlightFontObject("GameFontHighlight")
            payBtn:SetDisabledFontObject("GameFontDisable")
            payBtn:SetSize(340, 26)
            payBtn:SetPoint("TOP", MailFrame, "BOTTOM", 0, -4)
            payBtn:SetScript("OnClick", function() ns.Safe("wanted", function()
                local list = ns.OwedBounties()
                if #list == 0 or pending then UpdatePayButton() return end
                local total, lines = 0, {}
                for i, o in ipairs(list) do
                    total = total + (o.copper or 0)
                    if i <= 6 then
                        local r = db.enemies[o.key]
                        lines[#lines + 1] = Show(o.to) .. " – " .. Money(o.copper) .. " (" .. ((r and r.name) or o.key) .. (o.n > 1 and (", " .. o.n .. " kills") or "") .. ")"
                    end
                end
                if #list > 6 then lines[#lines + 1] = "and " .. (#list - 6) .. " more" end
                StaticPopupDialogs["WATCHX_PAYBOUNTY"] = StaticPopupDialogs["WATCHX_PAYBOUNTY"] or {
                    button1 = ACCEPT or "Send", button2 = CANCEL or "Cancel",
                    timeout = 0, whileDead = true, hideOnEscape = true,
                }
                local d = StaticPopupDialogs["WATCHX_PAYBOUNTY"]
                d.text = (#list == 1 and "Send the bounty by mail? %s\n\n" or ("Send " .. #list .. " bounty mails? %s in all\n\n"))
                    .. table.concat(lines, "\n")
                d.OnAccept = function() ns.Safe("wanted", function() payAll = true; NextOne() end) end
                StaticPopup_Show("WATCHX_PAYBOUNTY", Money(total))
            end) end)
            payBtn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
                GameTooltip:AddLine("Bounties you owe", 1, 0.82, 0)
                for _, o in ipairs(ns.OwedBounties()) do
                    local r = db.enemies[o.key]
                    GameTooltip:AddDoubleLine(Show(o.to) .. "  |cffaaaaaa" .. ((r and r.name) or o.key) .. "|r", Money(o.copper), 1, 1, 1, 1, 1, 1)
                end
                GameTooltip:AddLine("Click: send them by mail, one after the other – each is marked paid for everyone.", 0.7, 0.7, 0.7, true)
                GameTooltip:Show()
            end)
            payBtn:SetScript("OnLeave", GameTooltip_Hide)
        end
        local total = 0
        for _, o in ipairs(owed) do total = total + (o.copper or 0) end
        if pending then
            payBtn:SetText("Sending to " .. Show(pending.to) .. "…" .. (#owed > 1 and ("  (" .. (#owed - 1) .. " more)") or ""))
        elseif #owed == 1 then
            local o = owed[1]
            payBtn:SetText("Pay bounty: " .. Show(o.to) .. " – " .. Money(o.copper) .. (o.n > 1 and (" (" .. o.n .. " kills)") or ""))
        else
            payBtn:SetText("Pay all " .. #owed .. " bounties – " .. Money(total))
        end
        if payBtn.SetEnabled then payBtn:SetEnabled(not pending) end
        payBtn:Show()
    end
    -- the game blocked SendMail itself (no MAIL_FAILED comes then): the mail never went – not left as "sending",
    -- where the next mail you send by hand would mark the bounty paid
    function ns.MailBlocked()
        if not pending then return end
        pending, payAll = nil, nil
        Print("|cffff6060The bounty mail wasn't sent: the game blocked it.|r")
        ns.Safe("wanted", UpdatePayButton)
    end

    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:RegisterEvent("CHAT_MSG_ADDON")
    ev:RegisterEvent("FRIENDLIST_UPDATE")
    for _, e in ipairs({ "MAIL_SHOW", "MAIL_CLOSED", "MAIL_SEND_SUCCESS", "MAIL_FAILED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event, ...)
        if event == "CHAT_MSG_ADDON" then
            if Plain((...)) ~= PREFIX or not db then return end   -- every addon's messages come here: ours only
            ns.Safe("wanted", OnMessage, ...)
        elseif event == "PLAYER_LOGIN" then
            if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
            C_Timer.After(12, function() ns.Safe("wanted", function()
                if not db then return end
                Expire()
                if not On() and KOSShare() then   -- (bounties off, KOS on: hello for the KOS lists)
                    ns.helloNonce = tostring(math.random(100000, 999999))
                    SendKOS({ VER, "H", ns.helloNonce, tostring(ns.GetVersion and ns.GetVersion() or "") })
                end
                -- ...and yours to those already online (before, a list only went to whoever logged in after you)
                if On() or KOSShare() then
                    C_Timer.After(8, function() ns.Safe("wanted", function() if not replyAt then Reply() end end) end)
                end
                if not On() and not KOSShare() and db.whoButton ~= false then   -- (both off: a hello still, for Who's online)
                    ns.helloNonce = tostring(math.random(100000, 999999))
                    SendVia({ VER, "H", ns.helloNonce, tostring(ns.GetVersion and ns.GetVersion() or "") }, nil, true, true)
                end
                if On() then
                    ns.helloNonce = tostring(math.random(100000, 999999))
                    SendVia({ VER, "H", ns.helloNonce, tostring(ns.GetVersion and ns.GetVersion() or "") }, nil, db.wantedGuild ~= false or (KOSShare() and db.kosGuild ~= false),
                        db.wantedFriends ~= false or (KOSShare() and db.kosFriends ~= false))
                    local owed = ns.OwedBounties()
                    if #owed > 0 then
                        Print("|cffff8040You owe " .. #owed .. (#owed == 1 and " bounty" or " bounties") .. ".|r A Pay button shows up at the mailbox.")
                    end
                    local due = ns.OwedToMe()
                    if #due > 0 then
                        local names = {}
                        for i = 1, math.min(3, #due) do names[i] = Show(due[i].w.by) .. " " .. Money(due[i].copper or 0) end
                        Print("|cffffd100Bounties owed to you:|r " .. table.concat(names, ", ") .. (#due > 3 and (" and " .. (#due - 3) .. " more") or "")
                            .. " |cffaaaaaa(the Wanted tab in the Enemies window)|r.")
                    end
                end
            end) end)
        elseif event == "FRIENDLIST_UPDATE" then
            friendsAt = -100
        elseif event == "MAIL_SHOW" or event == "MAIL_CLOSED" then
            if event == "MAIL_CLOSED" then pending, payAll = nil, nil end
            ns.Safe("wanted", UpdatePayButton)
        elseif event == "MAIL_SEND_SUCCESS" then
            if pending then ns.MarkPaid(pending.key, pending.to); pending = nil end
            ns.Safe("wanted", UpdatePayButton)
            if payAll then C_Timer.After(1.2, function() ns.Safe("wanted", NextOne) end) end   -- (the next, a moment later)
        elseif event == "MAIL_FAILED" then
            if pending then Print("|cffff6060The bounty mail wasn't sent.|r" .. (payAll and " The rest are waiting. Click the button again." or "")); pending = nil end
            payAll = nil
            ns.Safe("wanted", UpdatePayButton)
        end
    end)
end)()

function ns.BuffTest()
    Warn("Water Breathing runs out in 0:30. Head for air! |cff808080This is a test.|r", "buff")
end

-- /wx nearby test: a few made-up enemies and a stealth card, to see what it looks like.
function ns.NearbyTest()
    if not db.nearby then ns.SetNearby(true) end
    local now = time()
    for i, ex in ipairs({ { "Example Rogue", "ROGUE", 60 }, { "Example Warrior", "WARRIOR", 58 },
                          { "Example Mage", "MAGE", 60 }, { "Example Druid", "DRUID", -1 } }) do
        local key = ex[1]:gsub(" ", "-")
        ns.nearby[key] = { key = key, name = ex[1], first = ex[1]:match("^%S+"), class = ex[2], level = ex[3],
            firstSeen = now - i * 20, last = (i == 4) and (now - 90) or now, guild = (i == 2) and "Example Guild" or nil,
            example = now + 60 }
    end
    local rogue = ns.nearby["Example-Rogue"]
    rogue.stealth, rogue.stealthHow = now, "Stealth"
    ns.roles["Example-Druid"] = { role = "healer", how = "Wild Growth", at = now }   -- this session only
    Print("Here's an example Enemies list and stealth card. The names are made up and go in a minute.")
    if ns.ShowStealthToast then ns.ShowStealthToast(rogue) end
    Refresh()
    if C_Timer then C_Timer.After(61, function() ns.roles["Example-Druid"] = nil; Refresh() end) end
end

function ns.SetNearby(on)
    db.nearby = on and true or false
    Print("The Enemies list is " .. (db.nearby and "|cff40ff40on|r" or "off") .. ".")
    if not db.nearby then wipe(ns.nearby) end
    Refresh()
end

-- Any friendly player, when "Any friendly player" is on. Not in instances, cities or inns (far too
-- many), not yourself or your group, and the same player only once every ENEMY_COOLDOWN seconds.
local function CheckFriendlyPlayer(unit, name, source)
    if ns.IsHostilePlayer(unit) then return end
    if Plain(UnitIsUnit("player", unit)) == true or Plain(UnitIsDead(unit)) == true then return end
    if Plain(UnitInParty(unit)) == true or Plain(UnitInRaid(unit)) then return end
    if (IsInInstance and IsInInstance()) or (IsResting and IsResting()) then return end
    local now = time()
    if ns.lastFriend then ns.lastFriend.name, ns.lastFriend.at = name, now else ns.lastFriend = { name = name, at = now } end
    if friendSeen[name] and now - friendSeen[name] < ENEMY_COOLDOWN then return end
    ns.Stamp(friendSeen, name, now)
    local info = PlayerInfo(unit)
    Log("friend", name, source)
    Alert("FRIEND", name, string.format("Friendly player %s%s is in %s.", name, info ~= "" and (" (" .. info .. ")") or "",
        Location()), (info ~= "" and (info .. " · ") or "") .. Location())
end

local function CheckUnit(unit, source)
    if not Plain(UnitExists(unit)) then return end   -- (hidden: not looked at – no error on a hidden yes)
    local raw, last = UnitName(unit)
    raw, last = Plain(raw), Plain(last)
    if type(raw) ~= "string" then return end
    if db.nearby and Plain(UnitIsPlayer(unit)) == true and ns.NearbyHere()
        and ns.IsHostilePlayer(unit)
        and Plain(UnitIsDead(unit)) ~= true then
        local key = NoteNearby(unit)
        if key and unit:find("^nameplate") then
            plateKeys[unit] = key
            -- (their card just came – not from a cast – and here they are, plain to see: not stealthed after all)
            local at = SF.shown[key]
            if at and GetTime() - at < 6 then
                SF.shown[key] = nil
                ns.cardSeen.flicker = (ns.cardSeen.flicker or 0) + 1
                if ns.StealthRetract then ns.Safe("stealth card", ns.StealthRetract, key) end
                -- (the list's STEALTH gone too, and the line in chat put right)
                local e = ns.nearby[key]
                if e and e.stealth then
                    e.stealth, e.stealthHow = nil, nil
                    Print(e.name .. " is back in sight, so not in stealth after all.")
                end
            end
        end
    end
    local name = Resolve(raw)
    -- a player on the list by full name (Forever has surnames) – an empty list: no names made to look for
    if not name and next(watchByLower) ~= nil and type(last) == "string" and last ~= "" then
        name = Resolve(raw .. " " .. last) or Resolve(raw .. "-" .. last)
    end
    if name then
        local guid = Plain(UnitGUID(unit))
        if type(guid) == "string" then guidToName[guid] = name end
        OnSeen(name, unit, source)
    elseif Plain(UnitIsPlayer(unit)) == true then
        if db.enemyPlayers then CheckEnemyPlayer(unit, raw, source) end
        if db.friendlyPlayers then CheckFriendlyPlayer(unit, raw, source) end
    end
end

function ns.SetEnemyPlayers(on)
    db.enemyPlayers = on and true or false
    Print("Alert on any enemy player is " .. (db.enemyPlayers and "|cff40ff40on|r" or "off") .. ".")
    if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
    Refresh()
end

function ns.SetFriendlyPlayers(on)
    db.friendlyPlayers = on and true or false
    Print("Alert on any friendly player is " .. (db.friendlyPlayers and "|cff40ff40on|r" or "off") .. "."
        .. ((db.friendlyPlayers and GetCVar("nameplateShowFriends") ~= "1")
            and " But |cffffd100friendly nameplates are off|r, so press Shift+V or click the yellow bar." or ""))
    if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
    Refresh()
end

function ns.IsWatchingAnything()
    return next(watchByLower) ~= nil or (db and (db.enemyPlayers or db.friendlyPlayers))
end

-- Enemy nameplates are needed for mobs and enemy players; friendly ones for "Any friendly player".
function ns.NeedsEnemyPlates()
    return next(watchByLower) ~= nil or (db and db.enemyPlayers)
end
function ns.FriendPlatesMissing()
    return db and db.friendlyPlayers and GetCVar("nameplateShowFriends") ~= "1"
end

local function OnGuidDied(guid, source)
    guid = Plain(guid)
    local name = type(guid) == "string" and guidToName[guid]
    if name then
        guidToName[guid] = nil
        OnDeath(name, source)
    end
end

local deathPatterns
local function OnDeathLine(text)
    text = Plain(text)
    if type(text) ~= "string" then return end
    deathPatterns = deathPatterns or { MakePattern(_G.UNITDIESOTHER), MakePattern(_G.SELFKILLOTHER) }
    for _, p in ipairs(deathPatterns) do
        local who = text:match(p)
        local name = who and Resolve(who)
        if name then OnDeath(name, "death message") return end
    end
end

local function ScanNameplates()
    -- (each second: nothing watched and no Enemies list shown here – a battleground's – nothing to look for on 40
    -- plates: there each one is noted as its plate comes, for the warnings)
    if not (C_NamePlate and C_NamePlate.GetNamePlates) or not (ns.IsWatchingAnything()
        or (db.nearby and ns.NearbyHere() and ns.NearbyZoneMode() ~= "hide")) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or not plates then return end
    for _, plate in ipairs(plates) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit then CheckUnit(unit, "nameplate") end
    end
end

local function ScanLoot()
    if not next(activeLoot) or time() - lastLootAlert < 60 then return end
    for i = 1, GetNumLootItems() do
        local link = GetLootSlotLink(i)
        local id = link and tonumber(link:match("item:(%d+)"))
        local hit = id and activeLoot[id]
        if hit then
            lastLootAlert = time()
            Alert("LOOT", hit.item, string.format("%s DROPPED from %s!!!", hit.item:upper(), hit.mob),
                "From " .. hit.mob .. " · " .. Location())
            return
        end
    end
end

-- ---------------------------------------------------------------- AFK logout warning
-- The game marks you AFK after a few idle minutes and logs you out a while later (with a 20 second
-- countdown). WatchX counts from the AFK flag and warns 5 minutes before; the real time is learned
-- from the countdown. The logout itself can't be sent from the game (it has stopped by then): the
-- bridge sees the settings file being written at the logout and reads exitWhy.
local afkSince, afkWarned, campingAfk, exitReason, afkEndedAt = nil, nil, nil, nil, 0

local function CheckAfk()
    local afk = UnitIsAFK and Plain(UnitIsAFK("player")) == true
    if afk and not afkSince then
        afkSince, afkWarned = time(), false
        Log("afk", "on")
    elseif not afk and afkSince then
        afkSince = nil
        afkEndedAt = time()
        Log("afk", "off")
    end
end

function ns.AfkStatus()   -- seconds until the expected logout, or nil when not AFK
    if not afkSince then return nil end
    return (db.afkLogoutMin or 25) * 60 - (time() - afkSince)
end

local function AfkTick()
    if not (afkSince and db.afkWarn) or afkWarned then return end
    local left = ns.AfkStatus()
    if left <= 5 * 60 then
        afkWarned = true
        Alert("AFK", "AFK logout", "You'll be logged out for being AFK in about " .. Fmt(math.max(left, 60))
            .. ". Move your character!", "Logged out in about " .. Fmt(math.max(left, 60)) .. " – move your character!")
    end
end

local function OnCamping()
    CheckAfk()
    -- you pressed Logout/Quit yourself (the hook below has set exitReason by now), or weren't AFK: not the AFK kick
    if exitReason or not afkSince then return end
    campingAfk = true
    local min = math.floor((time() - afkSince + 20) / 60 + 0.5)
    if min >= 6 and min <= 90 and min ~= db.afkLogoutMin then
        Log("afk", "logout comes after", min, "min AFK")
        db.afkLogoutMin = min
    end
    if db.afkWarn then
        Alert("LOGOUT", "AFK logout", "Logging out in 20 seconds for being AFK!", "Logging out in 20 seconds – move now!")
    end
end

-- ---------------------------------------------------------------- profiles
-- A profile = what you watch + alert and display choices. The live settings are the active profile;
-- switching stores them and loads the other one. Phone links, timers and the log are shared.
-- An alert profile (WatchX > Alerts & scan) is what you watch and how you're alerted: the watch list, the rare scan,
-- the alerts and when the mini bar shows. Everything else (bars, PvP, leveling) is the same in every profile.
-- (Profiles saved before 2.30.4 held more: the rest is simply not read from them any more.)
do   -- (its locals kept to it: WatchX.lua is near Lua's 200 locals)
local PROFILE_KEYS = { "scanOn", "enemyPlayers", "friendlyPlayers", "attackAlert", "whisper", "instant", "afkWarn",
    "notifyDeath", "notifyQueue", "sound", "miniQuiet", "hideIdle" }
local PROFILE_MAX_NAME = 16
ns.PROFILE_KEYS = PROFILE_KEYS   -- (Profiles.lua: the alert profiles' own, kept out of the profiles of the settings)

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end

local function Snapshot()
    local snap = { watch = Copy(db.watch), custom = Copy(db.custom) }
    for _, k in ipairs(PROFILE_KEYS) do snap[k] = Copy(db[k]) end
    return snap
end

local function ApplySnapshot(snap)
    db.watch = Copy(snap.watch or {})
    db.custom = Copy(snap.custom or {})
    for _, k in ipairs(PROFILE_KEYS) do
        db[k] = Copy(snap[k])
        if db[k] == nil and defaults[k] ~= nil then db[k] = Copy(defaults[k]) end
    end
end

-- The first time: three ready-made profiles, all starting from your current choices.
function ns.InitProfiles()
    if type(db.profiles) ~= "table" or not next(db.profiles) then
        local base = Snapshot()
        local leveling = Copy(base)
        leveling.watch = {}                    -- your list stays, switched off
        leveling.enemyPlayers, leveling.attackAlert = true, true
        leveling.miniQuiet, leveling.hideIdle = true, true
        local pvp = Copy(base)
        pvp.enemyPlayers, pvp.attackAlert, pvp.miniQuiet = true, true, false
        db.profiles = { Camping = base, Leveling = leveling, PvP = pvp }
        db.profile = "Camping"
    end
    if not db.profiles[db.profile or ""] then db.profile = ns.ProfileNames()[1] end
    -- each character keeps the profile it had last time (set when you switch on it)
    local want = type(db.charProfile) == "table" and db.charProfile[ns.CharKey()] or nil
    if want and want ~= db.profile and db.profiles[want] then
        db.profiles[db.profile] = Snapshot()
        ApplySnapshot(db.profiles[want])
        db.profile = want
    end
end

-- "Name-Realm": which character this is (its own profile, its /played …)
function ns.CharKey()
    local n = UnitName and UnitName("player")
    if issecretvalue and n ~= nil and issecretvalue(n) then n = nil end
    return tostring(n or "?") .. "-" .. tostring((GetRealmName and GetRealmName()) or "")
end
function ns.RememberProfile(name)
    if type(db.charProfile) ~= "table" then db.charProfile = {} end
    db.charProfile[ns.CharKey()] = name
end

function ns.ProfileNames()
    local names = {}
    for name in pairs(db.profiles or {}) do names[#names + 1] = name end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    return names
end

local function AfterProfileChange()
    ns.RebuildWatch()
    if ns.ApplyLayout then ns.ApplyLayout() end
    if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
    Refresh()
end

function ns.SwitchProfile(name)
    if not (db.profiles and db.profiles[name]) or name == db.profile then return end
    if db.profile then db.profiles[db.profile] = Snapshot() end
    ApplySnapshot(db.profiles[name])
    db.profile = name
    ns.RememberProfile(name)
    Print("This character now uses the alert profile |cff38ccad" .. name .. "|r.")
    AfterProfileChange()
end

-- A new profile starts as a copy of your current choices. Returns true, or false + why.
function ns.NewProfile(name)
    name = Trim(name or "")
    if name == "" then return false, "Enter a name." end
    if #name > PROFILE_MAX_NAME then return false, "Max " .. PROFILE_MAX_NAME .. " letters." end
    for n in pairs(db.profiles) do
        if n:lower() == name:lower() then return false, "There is already a profile called '" .. n .. "'." end
    end
    if db.profile then db.profiles[db.profile] = Snapshot() end
    db.profiles[name] = Snapshot()
    db.profile = name
    ns.RememberProfile(name)
    Print("Made the alert profile |cff38ccad" .. name .. "|r. It's a copy of what you watch now, so change what you like.")
    Refresh()
    return true
end

function ns.DeleteProfile(name)
    if not db.profiles[name] then return false end
    if #ns.ProfileNames() <= 1 then Print("You need at least one profile.") return false end
    db.profiles[name] = nil
    for k, v in pairs(type(db.charProfile) == "table" and db.charProfile or {}) do if v == name then db.charProfile[k] = nil end end
    Print("Deleted the profile '" .. name .. "'.")
    if db.profile == name then
        db.profile = ns.ProfileNames()[1]
        ApplySnapshot(db.profiles[db.profile])
        Print("You're on the alert profile |cff38ccad" .. db.profile .. "|r now.")
        AfterProfileChange()
    else
        Refresh()
    end
    return true
end

function ns.SaveProfile()   -- keeps the active profile up to date (also done at logout)
    if db and db.profiles and db.profile then db.profiles[db.profile] = Snapshot() end
end

-- The rebuff icons' layout is each character's own: where they are, row or column, size, gap, and the icons you
-- placed on their own. The live values are this character's; at logout they're kept under its name (charLayout),
-- at login its own come back. A character with none yet starts from another of its class (else as it is now).
-- It's all in WatchXDB, so an export takes every character's layout along.
do
    local KEYS = { "rebuffPoint", "rebuffScale", "rebuffGap", "rebuffVertical" }
    local function Class() local _, c = UnitClass("player"); c = Plain(c); return type(c) == "string" and c or "ANY" end
    function ns.SaveCharLayout()
        if not db then return end
        if type(db.charLayout) ~= "table" then db.charLayout = {} end
        local c = Class()
        local t = { class = c, at = time() }
        for _, k in ipairs(KEYS) do t[k] = Copy(db[k]) end
        t.spots = Copy(type(db.rebuffSpots) == "table" and db.rebuffSpots[c] or nil)
        t.pts = Copy(type(db.rebuffGroupPts) == "table" and db.rebuffGroupPts[c] or nil)
        db.charLayout[ns.CharKey()] = t
    end
    function ns.LoadCharLayout()   -- true when a saved layout was put in place
        if not db or type(db.charLayout) ~= "table" then return false end
        local c = Class()
        local t = db.charLayout[ns.CharKey()]
        if type(t) ~= "table" then   -- new here: the one of its class used last
            for _, o in pairs(db.charLayout) do
                if type(o) == "table" and o.class == c and (not t or (o.at or 0) > (t.at or 0)) then t = o end
            end
        end
        if type(t) ~= "table" then return false end
        for _, k in ipairs(KEYS) do db[k] = Copy(t[k]) end
        if type(db.rebuffSpots) ~= "table" then db.rebuffSpots = {} end
        if type(db.rebuffGroupPts) ~= "table" then db.rebuffGroupPts = {} end
        db.rebuffSpots[c] = Copy(t.spots) or {}
        db.rebuffGroupPts[c] = Copy(t.pts) or {}
        if ns.RebuffRelayout then ns.Safe("rebuff icons", ns.RebuffRelayout) end
        return true
    end
end
end

-- ---------------------------------------------------------------- attacked
-- Combat starts while you haven't done anything for a while (or are AFK) = something attacked you.
-- Doing something = moving, casting, changing target or moving the mouse (checked every second). Tabbed out,
-- the game sees no mouse, so that still counts as away.
-- (Without the combat log the attacker is found through nameplates: whoever has you targeted.)
local IDLE_FOR = 20          -- seconds without moving, casting, targeting or moving the mouse
local lastActive, lastAttack = time(), 0   -- a fresh login counts as active

function ns.MarkActive() lastActive = time() end
-- Moving counts the whole time you move, not only as you start: a long road on a mount, keys down and the mouse
-- still, is you at the keys (a mob that dazes you off it is no "attacked while away"). A flight path isn't you.
function ns.Moving()
    if type(GetUnitSpeed) ~= "function" then return false end
    local ok, speed = pcall(GetUnitSpeed, "player")
    speed = ok and Plain(speed) or nil
    if type(speed) ~= "number" or speed <= 0 then return false end
    return not (UnitOnTaxi and Plain(UnitOnTaxi("player")) == true)
end

local cursorX, cursorY
local function CheckCursor()
    if ns.Moving() then lastActive = time() end
    if not GetCursorPosition then return end
    local x, y = GetCursorPosition()
    x, y = Plain(x), Plain(y)
    if type(x) ~= "number" or type(y) ~= "number" then return end
    if cursorX and (math.abs(x - cursorX) > 2 or math.abs(y - cursorY) > 2) then lastActive = time() end
    cursorX, cursorY = x, y
end

local function Attacker()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, plates = pcall(C_NamePlate.GetNamePlates)
    if not ok or not plates then return end
    for _, plate in ipairs(plates) do
        local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
        if unit and Plain(UnitIsUnit(ns.targetTok[unit], "player")) == true
            and Plain(UnitCanAttack("player", unit)) == true then
            local name = Plain(UnitName(unit))
            if type(name) == "string" then
                local lvl = Plain(UnitLevel(unit))
                return name, (type(lvl) == "number" and lvl > 0) and lvl or nil, Plain(UnitIsPlayer(unit)) == true
            end
        end
    end
end

local function OnCombatStart()
    if not db.attackAlert then return end
    local now = time()
    local idle = now - lastActive >= IDLE_FOR and not ns.Moving()
    local afk = afkSince ~= nil or now - afkEndedAt <= 3   -- combat may clear the AFK flag first
    if not (idle or afk) or now - lastAttack < 60 then return end
    lastAttack = now
    C_Timer.After(0.3, function() ns.Safe("attack alert", function()   -- give the nameplates a moment to show who it is
        local who, lvl, isPlayer = Attacker()
        local hp = ""
        local cur, max = Plain(UnitHealth("player")), Plain(UnitHealthMax("player"))
        if type(cur) == "number" and type(max) == "number" and max > 0 then
            hp = "HP " .. math.floor(cur / max * 100 + 0.5) .. "%"
        end
        local by = who and (who .. (lvl and (" (" .. (isPlayer and "player, " or "") .. lvl .. ")") or "")) or nil
        Log("attacked", who or "?")
        Alert("ATTACK", who or "Something",
            "You're being attacked" .. (by and (" by " .. by) or "") .. " in " .. Location() .. "!",
            (by and ("By " .. by .. " · ") or "") .. (hp ~= "" and (hp .. " · ") or "") .. Location())
    end) end)
end

for name, why in pairs({ ReloadUI = "reload", Logout = "logout", Quit = "quit", ForceQuit = "quit" }) do
    if type(_G[name]) == "function" then pcall(hooksecurefunc, name, function() exitReason = why end) end
end
if C_UI and type(C_UI.Reload) == "function" then
    pcall(hooksecurefunc, C_UI, "Reload", function() exitReason = "reload" end)
end

-- Every second: scan nameplates and refresh the UI.
local ticker = CreateFrame("Frame")
local elapsed = 0
-- The once-a-second work, spread over four frames a quarter second apart (at 120 Hz a frame is 8.3 ms: no single
-- frame gets all of it). Each part is timed on its own, so /wx mem shows which one costs what.
local TickJobs = {
    ns.Timed(function() ns.Safe("scan", ScanNameplates) end, "tick: nameplates"),
    ns.Timed(function()
        ns.Safe("afk", function() CheckCursor(); CheckAfk(); AfkTick() end)
        -- the XP boost warnings also work with the list switched off (the list reads it every second itself)
        if db.levelHelper == false and db.levelWarn ~= false then ns.Safe("xp boosts", ns.LevelStatus) end
    end, "tick: afk & xp"),
    ns.Timed(function() ns.Safe("buffs", ns.CheckBuffs) end, "tick: buffs"),
    ns.Timed(function() ns.Safe("refresh", Refresh) end, "tick: refresh"),
}
TickJobs.at = 0   -- which one runs next (in the table: the main chunk is at the 200-locals limit)
function TickJobs.Run()   -- (on the table: no new top-level local)
    if not db then return end
    TickJobs.at = TickJobs.at % #TickJobs + 1
    TickJobs[TickJobs.at]()
end
if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(0.25, TickJobs.Run)   -- the game's own timer: no Lua at all on the frames in between
else
    ticker:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 0.25 then return end
        elapsed = 0
        TickJobs.Run()
    end)
end

-- ---------------------------------------------------------------- events

-- Never COMBAT_LOG_EVENT_*: Forever blocks it for addons.
for _, e in ipairs({
    "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "ADDON_ACTION_FORBIDDEN", "ADDON_ACTION_BLOCKED",
    "NAME_PLATE_UNIT_ADDED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED", "LOOT_OPENED",
    "UNIT_DIED", "PARTY_KILL", "CHAT_MSG_COMBAT_HOSTILE_DEATH", "CHAT_MSG_SYSTEM",
    "PLAYER_FLAGS_CHANGED", "PLAYER_CAMPING", "LOGOUT_CANCEL", "PLAYER_LOGOUT",
    "PLAYER_REGEN_DISABLED", "PLAYER_STARTED_MOVING", "PLAYER_STARTED_TURNING", "UNIT_SPELLCAST_SENT", "PLAYER_ENTER_COMBAT",
    "NAME_PLATE_UNIT_REMOVED", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_DEAD", "INSPECT_READY",
    "PLAYER_LEAVING_WORLD",
}) do
    pcall(ev.RegisterEvent, ev, e)
end
ns.shotEvents = pcall(ev.RegisterEvent, ev, "SCREENSHOT_SUCCEEDED") and pcall(ev.RegisterEvent, ev, "SCREENSHOT_FAILED")
-- every cast start of every unit (dozens a second in a battleground): only heard for "Guess stealth too", off as standard
function ns.StealthGuessEvents()
    if db and db.stealthGuess == true then pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_START")
    else pcall(ev.UnregisterEvent, ev, "UNIT_SPELLCAST_START"); if SF.start then wipe(SF.start) end end
end

local function GetVersion()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, "Version") or "?"
end
ns.GetVersion = GetVersion

local ACTIVE = { PLAYER_STARTED_MOVING = true, PLAYER_STARTED_TURNING = true, UNIT_SPELLCAST_SENT = true, PLAYER_ENTER_COMBAT = true,
                 PLAYER_TARGET_CHANGED = true, LOOT_OPENED = true }
local function OnEvent(_, event, arg1, arg2, ...)
    if ACTIVE[event] then ns.MarkActive() end   -- you did something: combat now is probably your own
    if event == "PLAYER_STARTED_MOVING" or event == "PLAYER_STARTED_TURNING" or event == "UNIT_SPELLCAST_SENT"
        or event == "PLAYER_ENTER_COMBAT" then
        return
    elseif event == "PLAYER_REGEN_DISABLED" then
        if db then OnCombatStart() end
        return
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if db and arg1 ~= "player" then   -- unit, castGUID, spellID
            local spellID = (...)
            if type(arg1) == "string" and arg1:find("^nameplate") then ns.cardSeen.casts = ns.cardSeen.casts + 1 end
            OnStealthCast(arg1, spellID, arg2)
            -- the spell hidden (an enemy's, almost always on Forever): read from the cast's GUID ("Cast-3-4170-0-7-
            -- <spell>-…") – the cooldowns they use, a warrior's stance and the potions were never seen without it
            local id = Plain(spellID)
            -- (what the game lets us read of an enemy's cast, in and out of a fight: /wx cards says it)
            local fight = InCombatLockdown and InCombatLockdown() and "Fight" or "Calm"
            local c = ns.cardSeen
            if type(id) == "number" then c["plain" .. fight] = (c["plain" .. fight] or 0) + 1
            else
                local g = Plain(arg2)
                id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
                if id then
                    c.fromGuid = (c.fromGuid or 0) + 1
                    c["guid" .. fight] = (c["guid" .. fight] or 0) + 1
                else
                    c["hidden" .. fight] = (c["hidden" .. fight] or 0) + 1
                end
            end
            OnRoleCast(arg1, id or spellID)
            if ns.OnEnemyTrick then ns.Safe("potions & stances", ns.OnEnemyTrick, arg1, id or spellID) end
            if ns.Grounding then ns.Safe("grounding totem", ns.Grounding.Cast, arg1, id) end
        end
        return
    elseif event == "PLAYER_LEAVING_WORLD" then   -- (a loading screen takes every nameplate: not stealth)
        wipe(SF.pend)
        return
    elseif event == "UNIT_SPELLCAST_START" then
        if db and arg1 ~= "player" then ns.OnEnemyCastStart(arg1) end
        return
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        if type(arg1) == "string" then ns.roles["plate:" .. arg1] = nil end
        if db and type(arg1) == "string" then ns.StealthGone(arg1) end
        if type(arg1) == "string" and plateKeys[arg1] then
            gonePlates[arg1] = { key = plateKeys[arg1], at = GetTime() }
            plateKeys[arg1] = nil
        end
        return
    end
    if event == "PLAYER_LOGIN" then
        ns.cpuStart, ns.cpu.ms = GetTime(), 0
        local fresh = WatchXDB == nil   -- (a new install: the bars where WatchX puts them to start)
        WatchXDB = WatchXDB or {}
        db = WatchXDB
        if fresh and ns.SeedLayout then ns.SeedLayout(db) end
        for k, v in pairs(defaults) do
            if db[k] == nil then db[k] = type(v) == "table" and CopyTable(v) or v end
        end
        ns.StealthGuessEvents()
        ns.db = db
        if ns.Setups then ns.Safe("profiles", ns.Setups.Init, db) end   -- this character's profile (Profiles.lua)
        if not db.spyCards then   -- (2.48.2: the new enemy card on – it was off; once, then yours to choose)
            db.spyCards, db.newEnemyCard = true, true
        end
        db.exitAt, db.exitWhy = nil, nil
        if db.instantOK == false then db.instantOK = nil end   -- each session tries the instant way again
        ns.linksAtLogin = (db.ntfyUrl or "") .. "\1" .. (db.discordWebhook or "") .. "\1" .. (db.ntfyToken or "")
        if type(db.bridgeKey) ~= "string" or not db.bridgeKey:find("^%w+$") then   -- once per install
            local chars, k = "abcdefghijkmnpqrstuvwxyz23456789", {}
            for i = 1, 12 do local n = math.random(1, #chars); k[i] = chars:sub(n, n) end
            db.bridgeKey = table.concat(k)
        end
        do   -- players saved in small letters by older versions (a typed "bob smith") get the game's spelling
            local fix = {}
            for key in pairs(db.enemies or {}) do
                local p = ns.ProperName(key)
                if p ~= key and not db.enemies[p] then fix[key] = p end
            end
            for key, p in pairs(fix) do
                local r = db.enemies[key]
                db.enemies[key], db.enemies[p] = nil, r
                if type(r.name) == "string" then r.name = ns.ProperName(r.name) end
            end
        end
        do   -- the player history kept to its size now, not in the middle of a busy nameplate moment
            local n = 0
            for _ in pairs(db.enemies or {}) do n = n + 1 end
            ns.enemyCount = n
            if n > ENEMY_MAX then ns.PruneEnemies() end
        end
        ns.InitProfiles()
        ns.LoadCharLayout()
        ns.MigrateAvoid()
        if not db.sellBookOnce then db.sellBookOpen, db.sellBookOnce = nil, true end   -- 2.50.0: the ledger at the start only if ticked again
        if ns.Res and ns.Res.GameLookOnce then ns.Res.GameLookOnce(db) end   -- 2.50.0: Plain on the game's shiny bar
        if db.instant ~= false then
            -- the bridge reads the code block from the picture: JPEG at a quality that keeps it sharp
            if GetCVar("screenshotFormat") == "tga" then pcall(SetCVar, "screenshotFormat", "jpeg") end
            if (tonumber(GetCVar("screenshotQuality")) or 10) < 6 then pcall(SetCVar, "screenshotQuality", "6") end
        end
        -- One session per log; the previous one is kept (it is read from disk after a /reload).
        db.previousLog = db.log
        db.log = {}
        Log("session", (GetBuildInfo()), "v" .. GetVersion())
        ns.RebuildWatch()
        HookChatLog()
        if ns.InitUI then ns.InitUI() end
        -- a new install: every part but the Enemies list off, until you tick it in the setup guide (or turn it on in the settings)
        if fresh and ns.WizardAllOff then ns.Safe("new install", ns.WizardAllOff) end

        if GetCVar("nameplateShowEnemies") ~= "1" then
            Print("|cffffd100Enemy nameplates are OFF|r, so WatchX only sees what you target or mouse over. "
                .. "Click the yellow bar or press V.")
        end
        if ns.FarPlates then C_Timer.After(1, function() ns.Safe("far plates", ns.FarPlates) end) end
        if db.ntfyUrl == "" and db.discordWebhook == "" then
            Print("Phone alerts aren't set up yet. Type /wx setup, or add your phone in Settings > Alerts & scan.")
        end
        Print("Version " .. GetVersion() .. " is loaded. Type /wx for the settings.")
        return
    end
    if not db then return end

    if event == "PLAYER_ENTERING_WORLD" then
        -- arg1 = isInitialLogin, arg2 = isReloadingUi. Forever turns the chat log off on a login AND on a
        -- reload (seen 21 Nov 2026: the log file stopped at the /reload), so both make the state unknown.
        if arg1 or arg2 then db.chatlogOn = nil end
        if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
        -- (stamps of this session that hold nothing back any more – each is only ever compared with its own few
        --  seconds – go: else one for every player met, for the whole session)
        do
            local g, t = GetTime(), time()
            for k, v in pairs(lastStealth) do if t - v >= 5 then lastStealth[k] = nil end end
            for k, v in pairs(SF.buff or {}) do if g - v >= 30 then SF.buff[k] = nil end end
            for k, v in pairs(SF.shown or {}) do if g - v >= 6 then SF.shown[k] = nil end end
            for k, v in pairs(inspect.tried) do if g - v >= 300 then inspect.tried[k] = nil end end
        end
    elseif event == "ADDON_ACTION_FORBIDDEN" or event == "ADDON_ACTION_BLOCKED" then
        if arg1 == ADDON then
            -- (what WatchX was doing as it came – "nothing": the game's own code, run after WatchX touched it)
            local turned = ns.mapTurnedAt and GetTime() - ns.mapTurnedAt < 30
                and (" · the map turned " .. math.floor(GetTime() - ns.mapTurnedAt) .. " s ago") or ""
            Log("blocked", event, tostring(arg2), "in " .. tostring(ns.runningBefore or "nothing of WatchX's") .. turned,
                (InCombatLockdown and InCombatLockdown()) and "fight" or "no fight")
            if ns.MailBlocked and tostring(arg2):find("SendMail", 1, true) then ns.MailBlocked() end   -- (a bounty mail: not sent)
            if tostring(arg2):find("Inspect") then
                ns.InspectBlocked()
            elseif takingShot then
                shotBlocked = true   -- NextShot falls back to the chat log
            elseif sendingChat then
                heldBack = true   -- SendAlertLine says it in plain words and offers the click
            else
                ns.ownBlocks = ns.ownBlocks or {}   -- (said once a session for each: not a line for each time)
                if not ns.ownBlocks[tostring(arg2)] then
                    ns.ownBlocks[tostring(arg2)] = true
                    Print("|cffffd100The game blocked " .. tostring(arg2) .. ", as that action needs a click on this "
                        .. "client. Please tell " .. ns.AUTHOR .. " what /wx log says.|r")
                end
            end
        elseif arg1 then
            -- another addon's: the game only says "Interface action failed because of an AddOn" – say which
            -- (once per addon and action a session)
            ns.otherBlocks = ns.otherBlocks or {}
            local k = tostring(arg1) .. ":" .. tostring(arg2)
            if not ns.otherBlocks[k] then
                ns.otherBlocks[k] = true
                Log("blocked other", tostring(arg1), tostring(arg2))
                Print("|cff999999That \"Interface action failed\" came from |r" .. tostring(arg1) .. "|cff999999 (" .. tostring(arg2)
                    .. "), not WatchX.|r")
            end
        end
    elseif event == "INSPECT_READY" then
        ns.OnInspectReady(arg1)
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        CheckUnit(arg1, "nameplate")
        if type(arg1) == "string" then ns.Safe("stealth", ns.StealthScan, arg1) end
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        CheckUnit("mouseover", "mouseover")
    elseif event == "PLAYER_TARGET_CHANGED" then
        ns.StealthGone("target", Plain(UnitExists("target")) == true)   -- (your target stealthed?)
        CheckUnit("target", "target")
    elseif event == "LOOT_OPENED" then
        ScanLoot()
    elseif event == "UNIT_DIED" then
        OnGuidDied(arg1, "nearby")
    elseif event == "PARTY_KILL" then
        OnGuidDied(arg2, "killed by your group")
        ns.OnPlayerKill(arg2, arg1)
    elseif event == "PLAYER_DEAD" then
        ns.OnPlayerDead()
    elseif event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
        OnDeathLine(arg1)
    elseif event == "CHAT_MSG_SYSTEM" then
        OnSystemMessage(arg1)
    elseif event == "PLAYER_FLAGS_CHANGED" then
        CheckAfk()
    elseif event == "PLAYER_CAMPING" then
        C_Timer.After(0, function() ns.Safe("afk", OnCamping) end)   -- a frame later: the Logout hook has run
    elseif event == "LOGOUT_CANCEL" then
        exitReason, campingAfk = nil, nil   -- you moved: a later kick or disconnect must still be told
    elseif event == "SCREENSHOT_SUCCEEDED" or event == "SCREENSHOT_FAILED" then
        ns.OnScreenshot(event == "SCREENSHOT_SUCCEEDED")
    elseif event == "PLAYER_LOGOUT" then
        -- written to disk right now: the bridge sees the file change and tells your phone (not on reload/quit)
        ns.SaveProfile()
        ns.SaveCharLayout()
        if ns.Setups then ns.Safe("profiles", ns.Setups.Save) end
        db.exitAt = time()
        db.exitWhy = exitReason or (campingAfk and "afk") or "disconnect"
    end
end
ev:SetScript("OnEvent", function(self, event, ...)   -- timed per event
    if event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then ns.runningBefore = ns.running end
    ns.Safe(event, OnEvent, self, event, ...)
end)

-- ---------------------------------------------------------------- slash

SLASH_WATCHX1 = "/wx"
SLASH_WATCHX2 = "/watchx"
local function OnSlash(input)
    if not db then return end
    local cmd, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    local function toggle(key, what)   -- what: "Sound is", "Phone alerts are"
        if rest == "on" then db[key] = true elseif rest == "off" then db[key] = false else db[key] = not db[key] end
        Print(what .. " " .. (db[key] and "|cff40ff40on|r" or "off") .. ".")
        if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
        Refresh()
    end

    if cmd == "" then
        if ns.ToggleSettings then ns.ToggleSettings() end   -- (where you were)
    elseif cmd == "settings" or cmd == "options" or cmd == "config" then
        if ns.OpenSettingsLast then ns.OpenSettingsLast() elseif ns.OpenSettings then ns.OpenSettings() end
    elseif cmd == "journal" or cmd == "dungeons" or cmd == "runs" then
        if ns.Journal then ns.Journal.Toggle("runs") end
    elseif cmd == "gold" or cmd == "ledger" then
        if ns.Journal then ns.Journal.Toggle("gold") end
    elseif cmd == "perf" or cmd == "performance" then   -- the performance graph (Perf.lua)
        if ns.Perf then ns.Safe("/wx", ns.Perf.Command, rest) end
    elseif cmd == "farm" then   -- what you loot, on screen: start or stop (FarmBar.lua)
        if ns.Farm then ns.Safe("farm bar", ns.Farm.Command) end
    elseif cmd == "trades" then
        if ns.Journal then ns.Journal.Toggle("trades") end
    elseif cmd == "games" or cmd == "bgs" then
        if ns.Journal then ns.Journal.Toggle("bgs") end
    elseif cmd == "w" or cmd == "whispers" or cmd == "tell" or cmd == "chat" then
        -- /wx w: the chat window · /wx w Name Surname: write to them there
        if ns.Whispers then
            if Trim(rest) ~= "" then ns.Whispers.Open(rest, true) else ns.Whispers.Toggle() end
        else Print("The Chat window is new in this version. Quit the game and start it again once, as a /reload doesn't load new files.") end
    elseif cmd == "help" or cmd == "howto" then
        if ns.ShowHelp then ns.ShowHelp() end
    elseif cmd == "test" then
        ns.SendTest()
    elseif cmd == "add" then
        local ok, err = ns.AddCustom(rest)
        if not ok then Print(err) end
    elseif cmd == "remove" then
        local name = FindAny(rest)
        if not (name and ns.RemoveCustom(name)) then Print("You haven't added '" .. rest .. "' to your watch list.") end
    elseif cmd == "list" or cmd == "status" then
        for _, mob in ipairs(ns.GetMobList()) do
            local _, short, detail = ns.GetMobStatus(mob.name)
            local kills = #MobState(mob.name).kills
            Print(string.format("%s%s, %s%s, %d %s.", mob.name, mob.enabled and "" or " |cff808080(off)|r",
                short, detail ~= "" and (", " .. detail) or "", kills, kills == 1 and "kill" or "kills"))
        end
        Print(string.format("%s, and enemy nameplates are %s, out to %s yd.",
            db.chatlogOn == nil and "WatchX doesn't know yet if the chat log is on" or ("The chat log is " .. ns.ChatLogText()),
            GetCVar("nameplateShowEnemies") == "1" and "on" or "OFF", GetCVar("nameplateMaxDistance") or "?"))
    elseif cmd == "mini" then
        if ns.SetMiniShown then ns.SetMiniShown(not db.show) end
    elseif cmd == "move" then
        if ns.ToggleUnlock then ns.ToggleUnlock() end
    elseif cmd == "alert" then
        db.alertSame = (db.alertSame == false)
        Print(db.alertSame and "The alert pops up in the mini bar's spot."
            or "The alert has its own spot. Type /wx move to place it.")
        if ns.RefreshUI then ns.RefreshUI() end
        if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
    elseif cmd == "quiet" then
        db.miniQuiet = not db.miniQuiet
        Print(db.miniQuiet and "The mini bar only shows when something is up." or "The mini bar always shows.")
        if ns.RefreshUI then ns.RefreshUI() end
    elseif cmd == "lock" then
        if ns.StopMove then ns.StopMove() end
    elseif cmd == "unlock" then
        if ns.StartMove then ns.StartMove() end
    elseif cmd == "profile" then
        if rest ~= "" then
            local want
            for _, n in ipairs(ns.ProfileNames()) do if n:lower() == rest:lower() then want = n end end
            if want then ns.SwitchProfile(want) else Print("There's no profile called '" .. rest .. "'.") end
        else
            Print("Alert profiles: " .. table.concat(ns.ProfileNames(), ", ") .. ". You're on |cff38ccad" .. tostring(db.profile)
                .. "|r. Type /wx profile <name> to switch.")
        end
    elseif cmd == "size" or cmd == "scale" then   -- /wx size 150: every bar and icon row at 150 %
        local pct = tonumber((rest or ""):match("(%d+)"))
        if not (ns.SetSize and ns.SIZE_KEYS) then return end
        if pct and InCombatLockdown() then Print("Sizes can't change in a fight. Try again after it.") return end
        if pct then
            local v = pct > 5 and pct / 100 or pct   -- (150 or 1.5)
            for _, k in ipairs(ns.SIZE_KEYS) do ns.SetSize(k, v) end
            Print("The mini bar, Enemies list, XP bar, XP boost icons and Rebuff icons are at |cffffd100"
                .. math.floor(ns.GetSize("miniScale") * 100 + 0.5) .. "%|r now (60 to 300% works).")
            Print("To change one at a time, go to Settings > WatchX, under Size.")
        else
            local NAMES = { miniScale = "Mini bar", nearbyScale = "Enemies list", xpBarScale = "XP bar", levelScale = "XP boost icons",
                rebuffScale = "Rebuff icons" }
            local t = {}
            for _, k in ipairs(ns.SIZE_KEYS) do t[#t + 1] = (NAMES[k] or k:gsub("Scale$", "")) .. " " .. math.floor(ns.GetSize(k) * 100 + 0.5) .. "%" end
            Print("Sizes: " .. table.concat(t, ", ") .. ".")
            Print("Type /wx size 150 to set them all, or change one at a time in Settings > WatchX, under Size.")
        end
    elseif cmd == "xp" and rest == "reset" then
        if ns.ResetXPSession then ns.ResetXPSession() end
    elseif cmd == "xp" or cmd == "boosts" then
        db.levelHelper = db.levelHelper == false
        Print("The XP boosts list is " .. (db.levelHelper and "|cff40ff40on|r" or "off")
            .. ((db.levelHelper and not ns.LevelStatus()) and ", but it only shows below level " .. ns.MaxLevel() or "") .. ".")
        if ns.RefreshUI then ns.RefreshUI() end
    elseif (cmd == "mem" or cmd == "memory" or cmd == "cpu") and rest == "reset" then
        local C = ns.cpu
        ns.cpuStart, C.ms, C.by, C.max, C.maxLabel, C.spikes, C.kb, C.mem = GetTime(), 0, {}, 0, nil, 0, 0, true
        C.spikeBy = {}
        C.base = ns.GameHitches()
        Print("WatchX's CPU clock starts again from now, and it measures the garbage WatchX makes too. "
            .. "Play a while, best when it lags, then type /wx mem.")
    elseif cmd == "mem" or cmd == "memory" or cmd == "cpu" then
        -- how much memory WatchX uses right now, and what it keeps between sessions – in the chat, and in a box to
        -- copy (Ctrl+C) as it ends: all of it, without colours, to send on
        local said, Print0 = {}, Print
        local function Print(line) Print0(line); said[#said + 1] = ns.CopyPlain(line) end
        local Upd = (C_AddOns and C_AddOns.UpdateAddOnMemoryUsage) or UpdateAddOnMemoryUsage
        local Get = (C_AddOns and C_AddOns.GetAddOnMemoryUsage) or GetAddOnMemoryUsage
        if Upd then pcall(Upd) end
        local ok, kb = false, nil
        if Get then ok, kb = pcall(Get, "WatchX") end
        local players, notes, logLines = 0, 0, #(db.log or {})
        for _, r in pairs(db.enemies) do
            players = players + 1
            if r.note or r.kos or r.avoid or r.good or r.wanted then notes = notes + 1 end
        end
        Print(("WatchX uses |cffffd100%s|r of memory now, with garbage Lua hasn't cleared yet."):format(
            ok and kb and (kb >= 1024 and ("%.1f MB"):format(kb / 1024) or ("%d KB"):format(kb)) or "?"))
        Print(("It remembers %d players, %d of them with KOS, Avoid, Good, WANTED or a note. Past %d, the oldest ones with "
            .. "nothing on them are dropped."):format(players, notes, ENEMY_MAX))
        Print(("The log has %d lines (it keeps %d), and the rare catalogue has %d mobs."):format(logLines, LOG_MAX, #(ns.RARES or {})))
        local up = GetTime() - (ns.cpuStart or 0)
        if debugprofilestop and up > 0 then
            Print(("By its own clock, WatchX used |cffffd100%.0f ms|r of CPU in %s. That's %.2f ms a second, or |cffffd100%.3f%%|r of one CPU core."):format(
                ns.cpu.ms, ns.Fmt and ns.Fmt(up) or (math.floor(up) .. " s"), ns.cpu.ms / up, ns.cpu.ms / up / 10))
            local parts = {}
            for k, v in pairs(ns.cpu.by) do parts[#parts + 1] = { k, v } end
            table.sort(parts, function(a, b) return a[2] > b[2] end)
            local top = {}
            for i = 1, math.min(6, #parts) do
                top[#top + 1] = ("%s |cffffd100%.0f%%|r"):format(parts[i][1], ns.cpu.ms > 0 and parts[i][2] / ns.cpu.ms * 100 or 0)
            end
            if #top > 0 then Print("|cffaaaaaaMost of it:|r " .. table.concat(top, ", ")
                .. ". |cffaaaaaaType /wx mem reset to measure from now, without the login.|r") end
            local C = ns.cpu
            local spikeCol = C.max >= 8.3 and "|cffff4040" or C.max >= 2 and "|cffffd100" or "|cff40ff40"
            Print(("The longest single call took %s%.1f ms|r (%s), and %d calls took over 4 ms. A frame at 120 Hz is 8.3 ms."):format(
                spikeCol, C.max, C.maxLabel or "none yet", C.spikes))
            local sp = {}
            for k, e in pairs(C.spikeBy or {}) do sp[#sp + 1] = { k, e[1], e[2] } end
            table.sort(sp, function(a, b) return a[2] > b[2] end)
            if #sp > 0 then
                local t = {}
                for i = 1, math.min(6, #sp) do t[#t + 1] = ("%s %d× (up to %.0f ms)"):format(sp[i][1], sp[i][2], sp[i][3]) end
                Print("|cffaaaaaaThose over 4 ms:|r " .. table.concat(t, ", ") .. ".")
            end
            Print(C.mem and ("WatchX makes %.0f KB of garbage a second."):format(C.kb / up)
                or "Type /wx mem reset to measure the garbage WatchX makes too.")
        end
        -- the game's own measure (every addon's time, the game's): whose the stutter is
        local h = ns.GameHitches()
        if h then
            local b = ns.cpu.base or {}
            local game, wx, all = h.game - (b.game or 0), h.wx - (b.wx or 0), h.all - (b.all or 0)
            Print(("By the game's own measure%s, you had |cffffd100%d|r stutters, frames over 50 ms."):format(
                ns.cpu.base and " since /wx mem reset" or " since login", game))
            Print(("WatchX took over 10 ms in |cffffd100%d|r frames (its longest %.1f ms), and all addons together in %d."):format(
                wx, h.wxPeak, all))
            local why
            if wx > 0 then why = "|cffff4040WatchX may be in it.|r Please send this to " .. tostring(ns.AUTHOR) .. "."
            elseif game == 0 then why = "There's |cff40ff40no stutter measured|r yet. Type /wx mem again just after one."
            elseif all == 0 then why = "|cff40ff40Not WatchX and not addons.|r It's the game itself, like the world loading, the graphics card or the server."
            else why = "|cff40ff40Not WatchX.|r It's another addon." end
            Print(why)
        end
        local heavy = ns.HeavyAddOns(5)
        if heavy and #heavy > 0 then
            Print("Heaviest addons lately, time per frame |cffaaaaaa(a frame at 120 Hz is 8.3 ms)|r:")
            for _, e in ipairs(heavy) do
                Print(("  %s%s takes |cffffd100%.2f ms|r a frame, %.1f ms at most."):format(e[1],
                    e[4] > 1 and (" (" .. e[4] .. " parts)") or "", e[2], e[3]))
            end
        end
        local GetCPU = (C_AddOns and C_AddOns.GetAddOnCPUUsage) or GetAddOnCPUUsage
        if GetCVar("scriptProfile") == "1" and GetCPU then
            local okc, ms = pcall(GetCPU, "WatchX")
            if okc and ms then Print(("The game's own measure says WatchX used %.0f ms of CPU since the login or last reload."):format(ms)) end
        else
            Print("|cffaaaaaaFor the game's own measure, type /console scriptProfile 1 and /reload. It costs a little itself, "
                .. "so type /console scriptProfile 0 afterwards.|r")
        end
        ns.ShowCopy(("WatchX %s · %s\n"):format(GetVersion(), date("%Y-%m-%d %H:%M")) .. table.concat(said, "\n"),
            "All of it, marked – Ctrl+C (Cmd+C on a Mac) copies it to send on")
    elseif cmd == "auras" or cmd == "buffs!" then
        -- every buff on you: name, spell ID, stacks and time left (to find what the sleeping bag, a fire or food give)
        local n = 0
        for i = 1, (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) and 40 or 0 do   -- (a client without it: none listed, no error)
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok or type(a) ~= "table" then break end
            local name, sid, st, ex = Plain(a.name), Plain(a.spellId), Plain(a.applications), Plain(a.expirationTime)
            local left = (type(ex) == "number" and ex > 0) and math.floor(ex - GetTime()) or nil
            local what = ""
            if type(db.xpBuffs) == "table" and sid and db.xpBuffs[sid] then what = ", |cff40ff40XP food (learned)|r"
            elseif sid == WELL_FED then what = ", |cff40ff40XP food|r"
            elseif AuraIsXP then
                local xp = AuraIsXP(i, sid, name)
                what = xp == "kill" and ", |cff40ff40XP from kills|r" or xp == "rest" and ", |cffaaaaaarested XP|r"
                    or xp == false and "" or ", |cff808080its text can't be read|r"
            end
            Print(("%d. |cffffd100%s|r, id %s, %s stacks, %s%s."):format(i, tostring(name or "?"), tostring(sid or "?"),
                tostring(st or 0), left and (left .. " s left") or "no end", what))
            n = n + 1
        end
        if n == 0 then Print("No buffs on you.") end
    elseif cmd == "rares" or cmd == "rare" or cmd == "catalogue" then
        if ns.ShowRares then ns.ShowRares() end
    elseif cmd == "wanted" or cmd == "bounty" then
        -- /wx wanted Name Surname: 50g ninja looter   (or just /wx wanted for the list)
        local name, after = rest:match("^([^:]+):%s*(.*)$")
        name = Trim(name or rest)
        if name ~= "" then
            local copper, note = ns.ParseMoney(after or "")
            ns.SetWanted(ns.KeyFromName(name), name, copper, note)
        elseif ns.ShowHistory then ns.ShowHistory("wanted") end
    elseif cmd == "avoid" or cmd == "blacklist" then
        -- /wx avoid Name Surname: note   (or just /wx avoid to open the list)
        local name, note = rest:match("^([^:]+):%s*(.*)$")
        name = name or rest
        if Trim(name) ~= "" then ns.SetAvoid(name, true, note)
        elseif ns.ShowHistory then ns.ShowHistory("avoid") end
    elseif cmd == "good" or cmd == "goodlist" then
        -- /wx good Name Surname: note   (or just /wx good to open the list)
        local name, note = rest:match("^([^:]+):%s*(.*)$")
        name = name or rest
        if Trim(name) ~= "" then ns.SetGood(name, true, note)
        elseif ns.ShowHistory then ns.ShowHistory("good") end
    elseif cmd == "export" or cmd == "import" or cmd == "backup" then
        if ns.ShowExport then ns.ShowExport(cmd == "import") end
    elseif (cmd == "plates" or cmd == "plate" or cmd == "nameplates") and rest == "test" and ns.PlateDemo then
        ns.PlateDemo()
    elseif (cmd == "plates" or cmd == "plate" or cmd == "nameplates") and rest == "check" and ns.PlateCheck then
        ns.Safe("nameplate check", ns.PlateCheck, "target")
    elseif cmd == "bags" or cmd == "bag" then
        if ns.BagsSlash then ns.Safe("bags", ns.BagsSlash) end
    elseif (cmd == "quests" or cmd == "quest") and rest == "dump" then
        if ns.QuestZones then ns.Safe("quest zones", ns.QuestZones.Dump, Print) end
    elseif cmd == "ranged" then
        if ns.MobRange then ns.Safe("ranged mobs", ns.MobRange.Slash, rest, Print) end
    elseif cmd == "hp" or cmd == "health" then
        if ns.LowHPDemo then ns.Safe("low health", ns.LowHPDemo) else Print("The low health warning isn't loaded. Try a /reload.") end
    elseif cmd == "buttons" and ns.MapButtons then
        if not ns.MapButtons.On() then ns.MapButtons.Set(true) end
        ns.Safe("minimap buttons", ns.MapButtons.Toggle)
    elseif cmd == "gear" and ns.Gear then
        ns.Safe("gear", ns.Gear.Slash, rest)
    elseif (cmd == "procs" or cmd == "proc") and ns.ProcsDemo then
        if rest == "why" and ns.ProcsWhy then ns.Safe("procs", ns.ProcsWhy)
        elseif rest == "fight" and ns.ProcSlotsOn then
            ns.ProcSlotsOn(not ns.ProcSlotsOn())
            Print(ns.ProcSlotsOn() and "Your procs now show |cff40ff40in a fight too|r, in the game's own slots."
                or "Your procs now mostly show only out of a fight.")
            if ns.ProcScan then ns.Safe("procs", ns.ProcScan) end
        else ns.Safe("procs", ns.ProcsDemo) end
    elseif (cmd == "ports" or cmd == "port" or cmd == "portals" or cmd == "teleports") and ns.TogglePorts then
        if rest == "macro" then ns.Safe("ports", ns.PortsMacro)
        else ns.Safe("ports", ns.TogglePorts, WatchXPorts) end
    elseif cmd == "me" then
        if ns.ShowHistory then ns.ShowHistory("me") end
    elseif cmd == "stun" then   -- what WatchX finds of the game's stun icon on your target's nameplate (PlateLayout.lua)
        if ns.PlateLayout and ns.PlateLayout.StunReport then ns.Safe("stun icon", ns.PlateLayout.StunReport) end
    elseif cmd == "stance" or cmd == "stances" then   -- what WatchX can see of your target's stance (UI.lua)
        if rest == "watch" and ns.StanceWatch then ns.Safe("stance", ns.StanceWatch)
        elseif ns.StanceReport then ns.Safe("stance", ns.StanceReport) end
    elseif cmd == "res" or cmd == "mana" or cmd == "resources" then   -- the health & power bar (Resources.lua): a test
        if ns.ResDemo then ns.Safe("health & power", ns.ResDemo) end
    elseif cmd == "spells" or cmd == "ranks" or cmd == "spellranks" then   -- new spell ranks for your bars (Ranks.lua)
        if ns.Ranks then ns.Safe("spell ranks", ns.Ranks.Command, rest) end
    elseif cmd == "sell" or cmd == "seller" or cmd == "portalseller" then
        if ns.Sell then ns.Safe("portal seller", ns.Sell.Command, rest) end
    elseif cmd == "dark" or cmd == "darkmode" then   -- the whole game dark, with the Dark look (DarkGame.lua)
        if ns.DarkGame then ns.Safe("dark game", ns.DarkGame.Command, rest) end
    elseif cmd == "snapback" or cmd == "windows" or cmd == "window" then   -- the game's windows: moved, or back (GameWindows.lua)
        if ns.GameWin then ns.Safe("game windows", ns.GameWin.Command, rest, cmd) end
    elseif cmd == "guild" or cmd == "guildmap" then   -- your guild on the map (GuildMap.lua)
        if ns.GuildMap then ns.Safe("guild map", ns.GuildMap.Command, rest) end
    elseif cmd == "find" or cmd == "search" then   -- the settings, searched (UI.lua)
        if ns.SearchSettings then ns.Safe("settings search", ns.SearchSettings, rest) end
    elseif cmd == "flow" or cmd == "sct" or cmd == "ct" then   -- the combat text (CombatFlow.lua)
        if ns.Flow then ns.Safe("combat text", ns.Flow.Command, rest) end
    elseif cmd == "liminal" or cmd == "passage" or cmd == "ride" then   -- someone resting where you want to go (Liminal.lua)
        if ns.Liminal then ns.Safe("liminal", ns.Liminal.Command, rest) end
    elseif cmd == "online" then   -- your guild and friends online, and where (GuildMap.lua)
        if ns.GuildMap and ns.GuildMap.Who then ns.Safe("who's online", ns.GuildMap.Who.Command) end
    elseif cmd == "font" and ns.SetBarFont then   -- the words on WatchX's bars: the next font (or the one named)
        local list, want, at = ns.BarFontChoices(), nil, 1
        local q = rest:lower()
        for i, e in ipairs(list) do
            if e.key == ns.BarFontKey() then at = i end
            if q ~= "" and not want and (e.key == q or e.name:lower():find(q, 1, true) == 1) then want = e end
        end
        if q ~= "" and not want then
            for _, e in ipairs(list) do if not want and e.name:lower():find(q, 1, true) then want = e end end
        end
        want = want or list[at % #list + 1]
        if want then ns.SetBarFont(want.key) end
        local i = 1
        for k, e in ipairs(list) do if e == want then i = k end end
        Print("The bar font is |cffffd100" .. ns.BarFontName() .. "|r now, " .. i .. " of " .. #list .. ".")
        Print("|cffaaaaaaType /wx font again for the next one, or /wx font <name>. You'll find them all under Font "
            .. "on any bar's settings page.|r")
    elseif cmd == "plan" or cmd == "planner" or cmd == "honor" then   -- the PvP planner (Planner.lua)
        if ns.PlanCommand then ns.Safe("pvp planner", ns.PlanCommand, rest) end
    elseif cmd == "legacy" then   -- the Legacy guide (Legacy.lua)
        if ns.LegacyCommand then ns.Safe("legacy guide", ns.LegacyCommand, rest) end
    elseif cmd == "standings" or cmd == "killboard" or cmd == "ranking" or cmd == "rank" then
        if ns.ShowHistory then ns.ShowHistory("standings") end
    elseif cmd == "setup" or cmd == "wizard" or cmd == "guide" then
        if ns.ShowWizard then ns.ShowWizard() end
    elseif cmd == "cards" or cmd == "card" then
        if ns.CardsTest then ns.Safe("cards", ns.CardsTest) end
    elseif cmd == "fap" then
        if ns.PotionAlerts then ns.Safe("potion alert", ns.PotionAlerts.Show) end
    elseif cmd == "grounding" then
        if ns.Grounding then ns.Safe("grounding totem", ns.Grounding.Test) end
    elseif cmd == "kb" or cmd == "killingblow" then
        if ns.ShowKillingBlow then ns.Safe("killing blow", ns.ShowKillingBlow, nil) end
    elseif cmd == "rez" or cmd == "resurrection" then   -- ("res" is the health & power bar's, above)
        if ns.RezTest then ns.Safe("resurrection timer", ns.RezTest) end
    elseif (cmd == "bg" or cmd == "battleground") and (rest or ""):lower() == "check" then
        if ns.BGCheck then ns.Safe("battleground check", ns.BGCheck) end
    elseif cmd == "bg" or cmd == "battleground" or cmd == "battlegrounds" then
        if ns.BGTest then ns.Safe("battlegrounds", ns.BGTest) end
        if ns.RezTest then ns.Safe("resurrection timer", ns.RezTest) end
        if ns.QueueTest then ns.Safe("invite timer", ns.QueueTest) end
    elseif (cmd == "queue" or cmd == "q") and (rest or ""):lower() == "check" then
        if ns.QueueCheck then ns.Safe("queue check", ns.QueueCheck) end
    elseif cmd == "queue" or cmd == "invite" or cmd == "q" then
        if ns.QueueTest then ns.Safe("invite timer", ns.QueueTest) end
    elseif cmd == "new" or cmd == "news" or cmd == "whatsnew" or cmd == "changes" then
        if ns.ShowNews then ns.Safe("what's new", ns.ShowNews) end
    elseif cmd == "who" then   -- who in your guild runs WatchX (online now), and which version
        local list = ns.WatchXGuild and ns.WatchXGuild() or {}
        local t = {}
        for _, u in ipairs(list) do t[#t + 1] = u.name:gsub("%-", " ") .. (u.ver and (" " .. u.ver) or "") end
        Print((#list + 1) .. " online in your guild " .. (#list == 0 and "runs" or "run") .. " WatchX: you " .. GetVersion()
            .. (#t > 0 and (", " .. table.concat(t, ", ")) or "") .. ".")
    elseif cmd == "restock" or cmd == "reagents" then   -- restock at vendors (Restock.lua)
        if ns.Restock then ns.Safe("restock", ns.Restock.Command, rest) end
    elseif cmd == "cds" or cmd == "enemycds" then   -- the enemy cooldowns bar (EnemyCds.lua)
        if ns.EnemyCds then ns.Safe("enemy cooldowns", ns.EnemyCds.Command, rest) end
    elseif cmd == "pulse" then
        if ns.CdPulseDemo then ns.CdPulseDemo() end
    elseif cmd == "xpbar" and rest == "why" then
        if ns.BlizzXPWhy then ns.BlizzXPWhy() end
    elseif cmd == "cast" or cmd == "castbar" then
        if ns.CastDemo then ns.CastDemo() end
    elseif cmd == "buy" or cmd == "consumables" then   -- what to use and buy for your level (Consumables.lua)
        if ns.Consumables then ns.Safe("consumables", ns.Consumables.Command, rest) end
    elseif cmd == "web" then   -- an item's price history: opened by the bridge, or a link to copy (Prices.lua)
        db.ahWeb = not db.ahWeb or nil
        Print(db.ahWeb and "Price history opens in your browser with one click, through the WatchX bridge. It needs the newest bridge: run its installer again first."
            or "Price history comes up as a link to copy.")
    elseif cmd == "death" or cmd == "deaths" then
        local d = ns.lastDeath
        if not d then Print("No death this session.")
        elseif not d.best then Print("WatchX saw no enemy player on you at your last death.")
        else
            Print("You last died at " .. date("%H:%M", d.t) .. ", killed by " .. ns.DeathWords(d) .. ".")
            local why = ({ off = "The game's damage meter is off. Turn it on to see how much each one dealt you.",
                ["no meter"] = "This client has no damage meter, so only the names show.", wait = "The damage meter had nothing to read.",
                unreadable = "The damage meter couldn't be read." })[d.why or ""]
            if why then Print("|cffaaaaaa" .. why .. "|r") end
        end
        if d and ns.DeathRecap and ns.DeathRecap.Link(d) then Print(ns.DeathRecap.Link(d)) end
    elseif cmd == "kos" and (rest == "" or rest == "send" or rest == "why") then
        if rest == "send" and ns.KOSSendNow then ns.Safe("kos", ns.KOSSendNow)
        elseif ns.KOSWhy then ns.Safe("kos", ns.KOSWhy) end
    elseif cmd == "dispel" or cmd == "dispels" then
        if rest == "why" and ns.DispelWhy then ns.DispelWhy()
        elseif ns.DispelTest then ns.Safe("dispels", ns.DispelTest) end
    elseif cmd == "shield" and ns.ShieldDemo then
        if rest == "why" then ns.ShieldWhy() else ns.ShieldDemo() end
    elseif cmd == "mark" and rest == "check" and ns.TargetMark and ns.TargetMark.Why then
        ns.Safe("target mark", ns.TargetMark.Why)
    elseif cmd == "range" and ns.RangeWhy then
        if rest == "demo" and ns.RangeDemo then ns.RangeDemo()
        elseif (rest == "attach" or rest == "free") and ns.SetRangeAttach then
            ns.SetRangeAttach(rest == "attach")
            ns.Print(rest == "attach" and "The range now sits on top of the target frame."
                or "The range now stays where you put it. Use Unlock bars to move it.")
        else ns.RangeWhy() end
    elseif (cmd == "swing" or cmd == "wand") and ns.SwingDemo then
        if rest == "why" and ns.SwingWhy then ns.SwingWhy() else ns.SwingDemo() end
    elseif (cmd == "potion" or cmd == "potions") and ns.AddCustomPotion then
        -- /wx potions: the list · /wx potion add Name: seconds · /wx potion remove Name
        local sub, what = rest:match("^(%S+)%s*(.*)$")
        if sub == "add" and what ~= "" then ns.AddCustomPotion(what)
        elseif (sub == "remove" or sub == "delete") and what ~= "" then ns.RemoveCustomPotion(what)
        else
            Print("Potions watched: " .. ns.PotionListText() .. ".")
            Print("Type /wx potion add Name: seconds to add one, or /wx potion remove Name to take one off.")
        end
    elseif cmd == "procart" then
        if ns.ProcArt then ns.ProcArt.Test() else Print("This part isn't loaded yet. Log out and back in (a /reload isn't enough).") end
    elseif cmd == "scroll" or cmd == "scrolls" or cmd == "comprehend" then
        if ns.ScrollDebug then ns.ScrollDebug() else Print("This part isn't loaded yet. Log out and back in (a /reload isn't enough).") end
    elseif cmd == "rebuff" then
        if rest == "why" and ns.RebuffWhy then ns.RebuffWhy()
        elseif rest ~= "" and ns.AddRebuff then ns.AddRebuff(rest)
        elseif ns.OpenRebuffSettings then ns.OpenRebuffSettings() end
    elseif cmd == "buffs" or cmd == "buff" then
        if rest == "test" then ns.BuffTest()
        elseif rest ~= "" then ns.AddBuffWatch(rest)
        elseif ns.OpenBuffSettings then ns.OpenBuffSettings() end
    elseif cmd == "nearby" or cmd == "enemies" or cmd == "spy" then
        if rest == "test" then ns.NearbyTest()
        elseif rest == "on" or rest == "off" then ns.SetNearby(rest == "on")
        elseif ns.OpenNearbySettings then ns.OpenNearbySettings() end
    elseif cmd == "attack" or cmd == "attacked" then
        toggle("attackAlert", "Alerts when you're attacked while idle or AFK are")
    elseif cmd == "friend" or cmd == "friendly" then
        ns.SetFriendlyPlayers(not db.friendlyPlayers)
    elseif cmd == "enemy" or cmd == "pvp" then
        ns.SetEnemyPlayers(not db.enemyPlayers)
    elseif cmd == "whisper" then toggle("whisper", "Phone alerts are")
    elseif cmd == "instant" then
        toggle("instant", "Instant alerts, sent with a screenshot, are")
        db.instantOK = nil
    elseif cmd == "afk" then
        local min = tonumber(rest)
        if min and min >= 6 and min <= 120 then
            db.afkLogoutMin = math.floor(min)
            Print("WatchX now expects the AFK logout " .. db.afkLogoutMin .. " min after you go AFK, and warns you 5 min before.")
        else
            toggle("afkWarn", "The AFK logout warning is")
        end
    elseif cmd == "sound" then toggle("sound", "The alert sound is")
    elseif cmd == "minimap" then
        if ns.SetMinimapShown then ns.SetMinimapShown(db.minimap.hide) end
    elseif cmd == "dead" then
        local name = FindAny(rest ~= "" and rest or "Prince Nazjak")
        if name then MobState(name).alive = false; MobState(name).lastDeath = nil; OnDeath(name, "marked by you")
        else Print("That mob isn't on your watch list.") end
    elseif cmd == "respawn" then
        local min, who = rest:match("^(%S+)%s*(.-)$")
        local name = FindAny(who ~= "" and who or "Prince Nazjak")
        -- (minutes, or 0 / off to clear it – a word that isn't one doesn't clear it unasked)
        local okMin = tonumber(min) ~= nil or min == "off" or min == "clear"
        if not (name and okMin) then Print("Type /wx respawn <minutes> [name] to set a respawn time. 0 or off clears it.") return end
        ns.SetManualRespawn(name, min)
        local m = MobState(name)
        Print(m.manualRespawn and (name .. "'s respawn time is set to " .. Fmt(m.manualRespawn) .. ".")
            or ("The respawn time you set for " .. name .. " is cleared, so WatchX goes by what it learns."))
    elseif cmd == "method" then
        db.methodFailed = db.methodFailed or {}
        if rest == "reset" then
            db.methodFailed, db.sendMethod = {}, nil
            Print("Send method reset. WatchX tries every way again with the next alert.")
        elseif rest == "auto" or rest == "whisper" or rest == "realm" or rest == "dnd" then
            db.sendMethod = rest ~= "auto" and rest or nil
            Print(rest == "auto" and "WatchX picks the way to send by itself again." or ("WatchX now always sends by '" .. rest .. "'."))
        else
            local failed = {}
            for _, m in ipairs(METHODS) do if db.methodFailed[m] then failed[#failed + 1] = m end end
            Print("WatchX sends by |cff40ff40" .. CurrentMethod() .. "|r" .. (db.sendMethod and ", as you set it." or ", picked by itself.")
                .. (#failed > 0 and (" These don't work here: " .. table.concat(failed, ", ") .. ".") or ""))
            Print("Type /wx method auto, whisper, realm, dnd or reset.")
        end
    elseif cmd == "reset" then
        if rest == "confirm" then ns.ResetData()
        else Print("This forgets every kill and respawn time WatchX knows, including the ones you set. Type |cffffd100/wx reset confirm|r to do it.") end
    elseif cmd == "log" then
        local lines = (rest == "previous" and db.previousLog) or db.log or {}
        Print((rest == "previous" and "The last session's log has " or "This session's log has ") .. #lines .. (#lines == 1 and " line" or " lines")
            .. (#lines > 25 and ". Here are the last 25." or #lines > 0 and ":" or "."))
        for i = math.max(1, #lines - 24), #lines do DEFAULT_CHAT_FRAME:AddMessage("  " .. lines[i]) end
    else   -- (an unknown one, or /wx commands)
        if cmd ~= "commands" and cmd ~= "" then Print("There's no /wx " .. cmd .. ". These are the commands.") end
        Print("Type /wx for the settings, /wx setup for the setup guide, /wx new for what's new, /wx help for how alerts work "
            .. "and /wx find <words> to search the settings.")
        Print("More commands, each typed after /wx:")
        Print("  PvP: enemies [on/off/test], cards, standings, me, kos [send], death, wanted [name: reward], avoid [name: note], good [name: note], plan, games, bg, bg check, rez, queue, queue check, stance, plates test, plates check, cds [on/off], potions.")
        Print("  Bars: res, cast, swing, shield [why], range [demo/attach/free], hp, procs, pulse, dispel, kb, flow [on/off/test/why], gear, font, size <percent>.")
        Print("  Leveling: xp, buffs [name/test], rebuff, spells, legacy [why].")
        Print("  Map & guild: guild [on/off/show/hide], online, ports [macro], sell [on/off/log/test], liminal [town/map], scroll.")
        Print("  Rare scan: add <name>, remove <name>, list, rares, profile [name], respawn <minutes> [name], test.")
        Print("  Other: w [name] for the Chat window, journal, gold, trades, unlock, lock, minimap, mini, bags, buttons, restock, dark, snapback, export, perf [on/off], log [previous], reset.")
    end
end
SlashCmdList.WATCHX = function(input) ns.Safe("/wx", OnSlash, input) end
