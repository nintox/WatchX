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
    elseif e == "PLAYER_REGEN_ENABLED" and G.later then
        ns.Safe("game settings", G.Apply)
    end
end)
