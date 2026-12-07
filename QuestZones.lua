-- WatchX – The quest log by zone. Each zone's header in the game's quest log (on the map) says what's in it: how many
-- quests, then the XP of those ready to hand in and of all of them – "5 quests · 3.2k/9.6k" – green when one there is
-- ready to hand in. And the zones shut: every one as you log in, a new one as it comes – open the ones you want (the
-- game keeps them as you leave them).
-- Light: the numbers only while the quest log is open (on the game's own refresh of it); the shutting on the quest
-- log's news, once for a burst of it – never in a fight (after it).
local _, ns = ...
local Z = {}
ns.QuestZones = Z

local function Plain(v)
    if v ~= nil and type(issecretvalue) == "function" then
        local ok, s = pcall(issecretvalue, v)
        if not ok or s then return nil end
    end
    return v
end
local function N(v) return tonumber(Plain(v)) end
local function db() return ns.db or {} end
function Z.On() return db().questZones ~= false end
function Z.ShutOn() return db().questShut ~= false end

-- ready to hand in: complete – or one with nothing to do ("Report to …": the game never calls it complete); not failed
local function Ready(id)
    local C = C_QuestLog
    if C.IsFailed then
        local ok, f = pcall(C.IsFailed, id)
        if ok and f == true then return false end
    end
    for _, k in ipairs({ "ReadyForTurnIn", "IsComplete" }) do
        if C[k] then
            local ok, v = pcall(C[k], id)
            if ok and (v == true or v == 1) then return true end
        end
    end
    if C.GetNumQuestObjectives then
        local ok, n = pcall(C.GetNumQuestObjectives, id)
        n = ok and N(n)
        if n then return n == 0 end
    end
    return false
end

-- each zone in the log: its quests, their XP, those ready to hand in – by the header's place in the log, and by name
function Z.Count()
    local byIndex, byTitle = {}, {}
    local C = C_QuestLog
    if not (C and C.GetNumQuestLogEntries and C.GetInfo) then return byIndex, byTitle end
    local cur
    for i = 1, N(C.GetNumQuestLogEntries()) or 0 do
        local ok, info = pcall(C.GetInfo, i)
        if ok and type(info) == "table" then
            if info.isHeader then
                cur = { n = 0, ready = 0, xp = 0, readyXP = 0 }
                byIndex[i] = cur
                local t = Plain(info.title)
                if type(t) == "string" then byTitle[t] = cur end
            elseif cur and not info.isHidden then
                local id = N(info.questID)
                if id then
                    local xp = 0
                    if GetQuestLogRewardXP then
                        local okx, v = pcall(GetQuestLogRewardXP, id)
                        xp = okx and N(v) or 0
                    end
                    cur.n, cur.xp = cur.n + 1, cur.xp + xp
                    if Ready(id) then cur.ready, cur.readyXP = cur.ready + 1, cur.readyXP + xp end
                end
            end
        end
    end
    return byIndex, byTitle
end

local function K(v)
    if v >= 10000 then return math.floor(v / 1000 + 0.5) .. "k" end
    if v >= 1000 then return (("%.1f"):format(math.floor(v / 100 + 0.5) / 10):gsub("%.0$", "")) .. "k" end
    return tostring(math.floor(v + 0.5))
end
-- "5 quests · 3.2k/9.6k" (at max level, no XP: just the quests) – green when one is ready to hand in
function Z.Text(s)
    if not s or s.n == 0 then return nil end
    local t = s.n .. (s.n == 1 and " quest" or " quests")
    if s.xp > 0 then t = t .. "  ·  " .. K(s.readyXP) .. "/" .. K(s.xp) end
    return (s.ready > 0 and "|cff40ff40" or "|cffc8c8c8") .. t .. "|r"
end

local function Label(button)
    local fs = button.ButtonText
    if type(fs) ~= "table" and button.GetFontString then fs = button:GetFontString() end
    return type(fs) == "table" and fs or nil
end

-- the zones' headers in the quest log: each its line, right of its name (left of the game's +/- when it's there)
function Z.Paint()
    local sf = QuestScrollFrame
    local pool = type(sf) == "table" and sf.headerFramePool
    if not (type(pool) == "table" and pool.EnumerateActive) then return end
    local on = Z.On()
    local byIndex, byTitle = {}, {}
    if on then byIndex, byTitle = Z.Count() end
    for button in pool:EnumerateActive() do
        local label, s = Label(button), nil
        if on then
            local i = N(button.questLogIndex)
            s = i and byIndex[i]
            if not s and label then
                local t = Plain(label:GetText())
                s = type(t) == "string" and byTitle[t] or nil
            end
        end
        local text = Z.Text(s)
        local tag = button.wxZone
        if text and not tag then
            tag = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            tag:SetJustifyH("RIGHT")
            button.wxZone = tag
        end
        if tag then
            -- (by the game's +/- when it shows one on the right; else by the edge)
            local cb = type(button.CollapseButton) == "table" and button.CollapseButton or nil
            local by
            if cb and cb:IsShown() and (cb:GetAlpha() or 0) > 0 then
                local ok, p = pcall(cb.GetPoint, cb, 1)
                if ok and type(p) == "string" and p:find("RIGHT") then by = cb end
            end
            if tag.by ~= (by or button) then
                tag.by = by or button
                tag:ClearAllPoints()
                if by then tag:SetPoint("RIGHT", by, "LEFT", -4, 0) else tag:SetPoint("RIGHT", button, "RIGHT", -6, 0) end
                -- the zone's name ends where the line starts (a long one cut short, not under it)
                if label and label ~= tag then pcall(label.SetPoint, label, "RIGHT", tag, "LEFT", -6, 0) end
            end
            tag:SetText(text or "")
            tag:SetShown(text ~= nil)
        end
    end
end

-- ---------------------------------------------------------------- every zone shut until you open it
local prev    -- the zones last seen in the log (name -> true); nil: not looked at yet since a /reload
local fresh   -- just logged in: every zone shut, the first time the log has any
local queued, afterFight

local function Collapse(i)
    if type(CollapseQuestHeader) == "function" then return pcall(CollapseQuestHeader, i) end
    local C = C_QuestLog
    if C and C.CollapseQuestHeader then return pcall(C.CollapseQuestHeader, i) end
    if C and C.SetHeaderCollapsed then return pcall(C.SetHeaderCollapsed, i, true) end
end

function Z.Shut()
    queued = nil
    if InCombatLockdown() then afterFight = true return end
    local C = C_QuestLog
    if not (C and C.GetNumQuestLogEntries and C.GetInfo) then return end
    local now, shut, any = {}, {}, false
    for i = 1, N(C.GetNumQuestLogEntries()) or 0 do
        local ok, info = pcall(C.GetInfo, i)
        if ok and type(info) == "table" and info.isHeader then
            local t = Plain(info.title)
            if type(t) == "string" then
                any = true
                now[t] = true
                if Z.ShutOn() and not info.isCollapsed and (fresh or (prev and not prev[t])) then shut[#shut + 1] = i end
            end
        end
    end
    if any then fresh = nil end
    prev = now
    for k = #shut, 1, -1 do Collapse(shut[k]) end   -- (from the bottom: the ones above keep their place)
end

local function Soon()
    if InCombatLockdown() then afterFight = true return end
    if queued then return end
    queued = true
    C_Timer.After(0.3, function() ns.Safe("quest zones", Z.Shut) end)
end

function Z.Set(v)
    db().questZones = v
    ns.Safe("quest zones", Z.Paint)
end
function Z.SetShut(v)
    db().questShut = v
    if v then fresh = true; ns.Safe("quest zones", Z.Shut) end   -- (on: the ones open now shut too)
end

local hooked
local function Hook()
    if hooked or type(QuestLogQuests_Update) ~= "function" then return end
    hooked = true
    hooksecurefunc("QuestLogQuests_Update", function() ns.Safe("quest zones", Z.Paint) end)
end
Hook()

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "PLAYER_REGEN_ENABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, a1, a2)
    if e == "QUEST_LOG_UPDATE" then Soon()
    elseif e == "PLAYER_ENTERING_WORLD" then
        if a1 == true then fresh, prev = true, nil end   -- (logged in: all shut; a /reload: as they were)
        Hook()
        Soon()
    elseif e == "PLAYER_REGEN_ENABLED" then
        if afterFight then afterFight = nil; Soon() end
    else Hook() end
end)
