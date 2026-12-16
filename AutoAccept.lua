-- WatchX – Auto accept (Settings > Auto accept). Each part is off until you turn it on:
--   Invites       a group invite from a friend (yours or Battle.net) or your guild is taken at once
--   Invite word   a friend or guildmate who whispers your word ("inv" unless you change it) is invited
--   Summons       taken at once, or as soon as a fight is over
--   Resurrection  taken as soon as the game lets you, and you can leave out a fight or a battleground
-- Never for someone on your Avoid list. An invite that would take you out of a queue is left to you: the game's own
-- check (dungeon finder, group finder) and any battleground queue. The game's window for an invite goes once you're
-- in the group (its own Hide would decline it before then). Res and summon windows close by themselves.
local _, ns = ...
local A = {}
ns.Auto = A
local function db() return ns.db end
local function Opt(k, def) local d = db() if not d or d[k] == nil then return def end return d[k] end
local function Plain(v) if ns.Plain then return ns.Plain(v) end return v end
-- one of the game's functions, its first answer (nil: missing, refused or hidden)
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, v = pcall(f, ...)
    if ok then return Plain(v) end
end
local function Now() return (GetTime and GetTime()) or 0 end
local function Shown(name)
    local W = ns.Whispers
    return W and W.Show and W.Show(name) or tostring(name)
end
local function Say(msg) if ns.Print then ns.Print(msg) end end

-- the settings (all off unless turned on; "in a fight" and "in battlegrounds" are on once res is)
function A.On(k) return Opt(k) == true end
A.KEYS = { "autoInvite", "autoInvWord", "autoSummon", "autoRes" }
function A.Any() for _, k in ipairs(A.KEYS) do if A.On(k) then return true end end return false end
function A.SetAll(v) local d = db() if not d then return end for _, k in ipairs(A.KEYS) do d[k] = v and true or false end end

-- ---------------------------------------------------------------- who counts: your friends and your guild
-- the short name, for comparing ("Kari-Stone", "Kari Stone" and "kari" alike)
local function Key(n) return type(n) == "string" and (n:match("^%s*([^%-%s]+)") or ""):lower() or "" end
function A.Known(name, guid)
    guid = Plain(guid)
    if type(guid) == "string" and guid ~= "" then
        if C_FriendList and Call(C_FriendList.IsFriend, guid) == true then return true end
        if C_BattleNet and type(Call(C_BattleNet.GetGameAccountInfoByGUID, guid)) == "table" then return true end
        if Call(IsGuildMember, guid) == true then return true end
    end
    name = Plain(name)
    if type(name) ~= "string" or name == "" then return false end
    local W = ns.Whispers
    if not W then return false end
    if W.Friend and W.Friend(name) then return true end
    if W.Guildmate and W.Guildmate(name) then return true end
    local k = Key(name)   -- (a Battle.net friend playing that character)
    for _, f in ipairs(W.Friends and W.Friends() or {}) do
        if f.bn and f.char and Key(f.char) == k then return true end
    end
    return false
end
local function Avoided(name) return type(name) == "string" and ns.Avoided and ns.Avoided(name) and true or false end

-- ---------------------------------------------------------------- invites to you
-- in a queue the invite could take you out of: left to you then
function A.Queued()
    if Call(WillAcceptInviteRemoveQueues) then return true end
    if not GetBattlefieldStatus then return false end
    local n = tonumber(Call(GetMaxBattlefieldID)) or MAX_BATTLEFIELD_QUEUES or 3
    for i = 1, n do
        local st = Call(GetBattlefieldStatus, i)
        if st == "queued" or st == "confirm" then return true end
    end
    return false
end
function A.Invited(name, tank, healer, damage, _, _, _, guid, quest)
    if not A.On("autoInvite") then return false end
    name = Plain(name)
    if type(name) ~= "string" or name == "" or Avoided(name) or not A.Known(name, guid) then return false end
    -- (a role to pick, or a quest session: the game's own window for that)
    if Plain(tank) or Plain(healer) or Plain(damage) or Plain(quest) then return false end
    if A.Queued() then
        Say(Shown(name) .. " invited you. You're in a queue, so WatchX left the invite to you.")
        return false
    end
    local accept = AcceptGroup or (C_PartyInfo and C_PartyInfo.AcceptInvite)
    if type(accept) ~= "function" or not pcall(accept) then return false end
    A.inviteAt = Now()   -- (its window goes once you're in: GROUP_ROSTER_UPDATE)
    Say("Invite from " .. Shown(name) .. " accepted.")
    return true
end
function A.Joined()
    if not A.inviteAt then return end
    if Now() - A.inviteAt > 30 then A.inviteAt = nil return end
    if Call(IsInGroup) ~= true then return end
    A.inviteAt = nil
    if StaticPopup_Hide then pcall(StaticPopup_Hide, "PARTY_INVITE") end
end

-- ---------------------------------------------------------------- your word in a whisper: an invite
function A.Word()
    local w = Opt("autoWord")
    w = type(w) == "string" and w:lower():match("^%s*(.-)%s*$") or ""
    return w ~= "" and w or "inv"
end
-- the word alone or first ("inv", "inv pls", "Inv?"), not inside another word ("invite")
function A.Asks(msg)
    msg = Plain(msg)
    if type(msg) ~= "string" then return false end
    msg = msg:lower():match("^%s*(.-)%s*$")
    local w = A.Word()
    if msg:sub(1, #w) ~= w then return false end
    local rest = msg:sub(#w + 1)
    return rest == "" or rest:find("^[%s%p]") ~= nil
end
-- you can invite: not in a group, its leader, or an assistant in a raid
function A.CanInvite()
    local home = LE_PARTY_CATEGORY_HOME
    if Call(IsInGroup, home) ~= true then return true end
    if Call(UnitIsGroupLeader, "player", home) == true then return true end
    return Call(IsInRaid, home) == true and Call(UnitIsGroupAssistant, "player", home) == true
end
A.asked = {}   -- who -> when they were invited (one invite each in 10 seconds)
function A.Whispered(msg, name, guid, bnID)
    if not A.On("autoInvWord") or not A.Asks(msg) then return false end
    local W = ns.Whispers
    local who, char
    if bnID ~= nil then   -- (a Battle.net friend: through Battle.net, as the game's friends list does)
        who = W and W.BNKey and W.BNKey(bnID)
        if not who then return false end
        local fr = W.Friend and W.Friend(who)
        char = fr and fr.char
        if not (fr and fr.inWow) then return false end
    else
        name = Plain(name)
        if type(name) ~= "string" or name == "" or not A.Known(name, guid) then return false end
        who, char = name, name
    end
    if Avoided(char) then return false end
    if char and (Call(UnitInParty, char) == true or tonumber(Call(UnitInRaid, char))) then return false end   -- (in your group already)
    local now = Now()
    if now - (A.asked[who] or -99) < 10 then return false end
    if not A.CanInvite() then
        A.asked[who] = now
        Say(Shown(who) .. " asked for an invite, but only your group's leader can invite.")
        return false
    end
    local ok
    if W and W.Invite then ok = W.Invite(who)
    else
        local inv = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
        ok = inv and pcall(inv, who) or false
    end
    if not ok then return false end
    A.asked[who] = now
    Say("Invited " .. Shown(who) .. ", who whispered " .. A.Word() .. ".")
    return true
end

-- ---------------------------------------------------------------- summons
-- At once, or once you can go (a fight, a flight): tried each second while the summon is still there.
function A.Summon()
    if not A.On("autoSummon") then return false end
    local S = C_SummonInfo or {}
    local left = tonumber(Call(S.GetSummonConfirmTimeLeft)) or 0
    if left <= 0 then return false end
    local from = Call(S.GetSummonConfirmSummoner)
    if Avoided(from) then return false end
    local busy = (InCombatLockdown and InCombatLockdown()) or Call(UnitAffectingCombat, "player") == true
        or (PlayerCanTeleport and Call(PlayerCanTeleport) == false)
    if busy then
        if not A.summonWait and C_Timer and C_Timer.After then
            A.summonWait = true
            C_Timer.After(1, function() A.summonWait = nil; ns.Safe("auto accept", A.Summon) end)
        end
        return false
    end
    if not (S.ConfirmSummon and pcall(S.ConfirmSummon)) then return false end
    if HideSummonConfirmationDialogs then pcall(HideSummonConfirmationDialogs)
    elseif StaticPopup_Hide then pcall(StaticPopup_Hide, "CONFIRM_SUMMON") end
    Say("Summon" .. (type(from) == "string" and from ~= "" and (" from " .. Shown(from)) or "") .. " accepted.")
    return true
end

-- ---------------------------------------------------------------- resurrection
function A.InBG()
    local _, kind = IsInInstance()
    kind = Plain(kind)
    return kind == "pvp" or kind == "arena"
end
-- the one who res you is in a fight (found in your group), or a boss fight is on
function A.Fighting(name)
    if Call(IsEncounterInProgress) == true then return true end
    if type(name) ~= "string" then return false end
    local raid = Call(IsInRaid) == true
    local n = tonumber(raid and Call(GetNumGroupMembers) or Call(GetNumSubgroupMembers)) or 0
    local k = Key(name)
    for i = 1, n do
        local u = (raid and "raid" or "party") .. i
        if Key(Call(UnitName, u)) == k then return Call(UnitAffectingCombat, u) == true end
    end
    return false
end
function A.Res(from)
    if not A.On("autoRes") then return false end
    if C_GameRules and Call(C_GameRules.IsHardcoreActive) == true then return false end
    from = Plain(from)
    if type(from) ~= "string" then from = Call(ResurrectGetOfferer) end
    if Opt("autoResBG", true) == false and A.InBG() then return false end
    if Opt("autoResFight", true) == false and A.Fighting(from) then return false end
    -- (the game's own wait first: its Accept is greyed out until then)
    local wait = tonumber(Call(GetCorpseRecoveryDelay)) or 0
    if wait > 0 then
        A.resFrom = from
        if not A.resWait and C_Timer and C_Timer.After then
            A.resWait = true
            C_Timer.After(wait + 0.2, function()
                A.resWait = nil
                local still = Call(ResurrectGetOfferer)
                if still or not ResurrectGetOfferer then ns.Safe("auto accept", A.Res, still or A.resFrom) end
            end)
        end
        return false
    end
    if not (AcceptResurrect and pcall(AcceptResurrect)) then return false end
    Say("Resurrection" .. (type(from) == "string" and from ~= "" and (" from " .. Shown(from)) or "") .. " accepted.")
    return true
end

-- ---------------------------------------------------------------- the game's news
local ev = CreateFrame("Frame")
A.ev = ev
for _, e in ipairs({ "PARTY_INVITE_REQUEST", "GROUP_ROSTER_UPDATE", "CONFIRM_SUMMON", "RESURRECT_REQUEST",
    "CHAT_MSG_WHISPER", "CHAT_MSG_BN_WHISPER" }) do
    pcall(ev.RegisterEvent, ev, e)
end
function A.OnEvent(e, ...)
    if e == "GROUP_ROSTER_UPDATE" then A.Joined()
    elseif e == "PARTY_INVITE_REQUEST" then A.Invited(...)
    elseif e == "CONFIRM_SUMMON" then A.Summon()
    elseif e == "RESURRECT_REQUEST" then A.Res((...))
    elseif e == "CHAT_MSG_WHISPER" then
        local msg, who = ...
        A.Whispered(msg, who, (select(12, ...)))
    elseif e == "CHAT_MSG_BN_WHISPER" then
        local msg, who = ...
        A.Whispered(msg, who, nil, (select(13, ...)))
    end
end
ev:SetScript("OnEvent", function(_, e, ...)
    if not db() then return end
    if e == "GROUP_ROSTER_UPDATE" and not A.inviteAt then return end   -- (all the time in a battleground: nothing to do)
    ns.Safe("auto accept", A.OnEvent, e, ...)
end)

-- ---------------------------------------------------------------- its page in the settings
function ns.BuildAutoSettings()
    local page = CreateFrame("Frame", "WatchXAutoOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Auto accept")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("Invites, summons and resurrection without a click")
    local y, refresh = -50, {}
    local function check(lab, hint, key, def)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, lab, hint)
        cb.get = function() return Opt(key, def) == true end
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            ns.RefreshAutoPage()
            if ns.PaintNav then ns.PaintNav() end
        end)
        refresh[#refresh + 1] = function() cb:SetChecked(cb.get()) end
        y = y - rowH
    end
    local function heading(text)
        y = y - 8
        ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    heading("GROUP INVITES")
    check("Accept invites", "From your friends and guild, unless it would take you out of a queue", "autoInvite")
    check("Invite on a word", "Friends and guildmates who whisper your word get an invite", "autoInvWord")
    -- the word: a box on the right
    local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Your word", "Default inv, and more words after it are fine", 160)
    local box = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    box:SetSize(150, 20)
    box:SetAutoFocus(false)
    box:SetMaxLetters(24)
    box:SetPoint("TOPRIGHT", page, "TOPLEFT", right - 2, cy - 3)
    local function setWord()
        local w = (box:GetText() or ""):match("^%s*(.-)%s*$")
        db().autoWord = (w ~= "" and w:lower() ~= "inv") and w or nil
        box:SetText(Opt("autoWord") or "inv")
        box:ClearFocus()
    end
    box:SetScript("OnEnterPressed", setWord)
    box:SetScript("OnEditFocusLost", setWord)
    box:SetScript("OnEscapePressed", function(self) self:SetText(Opt("autoWord") or "inv"); self:ClearFocus() end)
    page.wordBox = box
    refresh[#refresh + 1] = function() if not box:HasFocus() then box:SetText(Opt("autoWord") or "inv") end end
    y = y - rowH
    heading("SUMMONS AND RESURRECTION")
    check("Accept summons", "At once, or as soon as a fight is over", "autoSummon")
    check("Accept resurrection", "As soon as the game lets you take it", "autoRes")
    check("…in a fight too", "Also when the one who res you is in a fight, or a boss fight is on", "autoResFight", true)
    check("…in battlegrounds too", "Off leaves a res in a battleground to you", "autoResBG", true)
    heading("HOW IT WORKS")
    local help = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    help:SetWidth(600)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "Your friends are the ones on the game's friends list and your Battle.net friends. Someone on your Avoid list never counts.",
        "An invite is left to you if taking it could drop a queue, a battleground queue too. WatchX says so in the chat.",
        "Each invite, summon and res WatchX takes is said in the chat, so you know who it was.",
        "Only your group's leader or a raid assistant can invite. When you can't, WatchX tells you who asked.",
    }, "\n"))
    function ns.RefreshAutoPage()
        if not page:IsShown() then return end
        for _, fn in ipairs(refresh) do fn() end
    end
    page:SetScript("OnShow", ns.RefreshAutoPage)
    page.contentH = -y + 120
    ns.AddTab("auto", page, true)
end
