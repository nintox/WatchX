-- WatchX – The quest log by zone. Its top says how many quests you have of the most you can – "Quests: 18/25", orange
-- with 3 places or fewer left, red when it's full. Each zone's header says what's in it: how many quests, then the XP of
-- those ready to hand in and of all of them – "5 quests · 3.2k/9.6k" – green when one there is ready to hand in. And the zones shut: every one as you log in, a new one as it comes – open the ones you want (the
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

-- each zone in the log: its quests, their XP, those ready to hand in – by the header's place in the log, and by name;
-- and the quests in all (those that take a place in the log: not a hidden one, not an area's task)
function Z.Count()
    local byIndex, byTitle, total = {}, {}, 0
    local C = C_QuestLog
    if not (C and C.GetNumQuestLogEntries and C.GetInfo) then return byIndex, byTitle, nil end
    local cur
    for i = 1, N(C.GetNumQuestLogEntries()) or 0 do
        local ok, info = pcall(C.GetInfo, i)
        if ok and type(info) == "table" then
            if info.isHeader then
                cur = { n = 0, ready = 0, xp = 0, readyXP = 0 }
                byIndex[i] = cur
                local t = Plain(info.title)
                if type(t) == "string" then byTitle[t] = cur end
            elseif not info.isHidden then
                local id = N(info.questID)
                if id and not info.isTask then total = total + 1 end
                if id and cur then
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
    return byIndex, byTitle, total
end

-- the most quests the log takes
function Z.Max()
    local C = C_QuestLog or {}
    for _, f in ipairs({ C.GetMaxNumQuestsCanAccept or false, C.GetMaxNumQuests or false }) do
        if f then
            local ok, m = pcall(f)
            m = ok and N(m)
            if m and m > 0 then return m end
        end
    end
    local m = N(MAX_QUESTS) or N(MAX_QUESTLOG_QUESTS)
    return m and m > 0 and m or nil
end
-- "Quests: 18/25" – the number white; orange with 3 places or fewer left; red when it's full
function Z.TotalText(n, max)
    if not n then return nil end
    if not max then return "Quests: |cffffffff" .. n .. "|r" end
    local c = n >= max and "|cffff4040" or (max - n <= 3) and "|cffffa500" or "|cffffffff"
    return ("Quests: %s%d|r/%d"):format(c, n, max)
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

-- the quests in all, at the top of the list: in the game's own count (it shows it only near the most, if at all –
-- shown always), else on the search box's row, at its right end
local own   -- (WatchX's own, when the game has no count)
local function CountFrame()
    local f = _G.QuestLogCount
    if type(f) ~= "table" and type(QuestScrollFrame) == "table" then f = QuestScrollFrame.QuestLogCount end
    return type(f) == "table" and f.Show and f or nil
end
local function TextOf(f)
    if type(f.Text) == "table" and f.Text.SetText then return f.Text end
    if f.GetRegions then
        for _, r in ipairs({ f:GetRegions() }) do
            if r.GetObjectType and r:GetObjectType() == "FontString" then return r end
        end
    end
    if not f.wxText then
        f.wxText = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        f.wxText:SetPoint("CENTER", f, "CENTER", 0, 0)
    end
    return f.wxText
end
function Z.Total(text)
    local sf = QuestScrollFrame
    if type(sf) ~= "table" then return end
    local f = CountFrame()
    if f then
        if own then own:Hide() end
        if not text then return end   -- (off: the game's own as the game has it)
        if not f:IsShown() then f:Show() end
        if (f:GetAlpha() or 1) < 1 then f:SetAlpha(1) end
        TextOf(f):SetText(text)
        return
    end
    if not text then if own then own:Hide() end return end
    if not own then
        own = sf:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        own:SetJustifyH("RIGHT")
        -- the search box's row (above the list): its middle; at the right end – left of the filter button if it's there
        local sb, dd = type(sf.SearchBox) == "table" and sf.SearchBox or nil, type(sf.SettingsDropdown) == "table" and sf.SettingsDropdown or nil
        local ok, p = pcall(function() return dd and dd:GetPoint(1) end)
        if dd and ok and type(p) == "string" and p:find("RIGHT") then own:SetPoint("RIGHT", dd, "LEFT", -6, 0)
        elseif sb then own:SetPoint("LEFT", sb, "RIGHT", dd and 30 or 8, 0)
        else own:SetPoint("BOTTOMRIGHT", sf, "TOPRIGHT", -6, 10) end
    end
    own:SetText(text)
    own:Show()
end

-- the zones' headers in the quest log: each its line, right of its name (left of the game's +/- when it's there)
function Z.Paint()
    local sf = QuestScrollFrame
    if type(sf) ~= "table" then return end
    local on = Z.On()
    local byIndex, byTitle, total = {}, {}, nil
    if on then byIndex, byTitle, total = Z.Count() end
    Z.Total(on and Z.TotalText(total, Z.Max()) or nil)
    local pool = sf.headerFramePool
    if not (type(pool) == "table" and pool.EnumerateActive) then return end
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

-- /wx quests dump: where the quest log's top parts are (the map open on the quest log) – into the saved settings
-- (questDump), to place the count by
function Z.Dump(say)
    local out = {}
    local function R(v) v = N(v) return v and math.floor(v + 0.5) or "?" end
    local function Line(name, f)
        if type(f) ~= "table" then out[#out + 1] = name .. " | none" return end
        local ok, l, r, t, b = pcall(function() return f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom() end)
        local pts = {}
        for i = 1, (f.GetNumPoints and f:GetNumPoints() or 0) do
            local okP, p, rel, rp, x, y = pcall(f.GetPoint, f, i)
            if okP then
                local rn = type(rel) == "table" and (rel.GetName and Plain(rel:GetName()) or (rel == f:GetParent() and "parent")
                    or (rel.GetParentKey and Plain(rel:GetParentKey())) or (rel.GetObjectType and rel:GetObjectType())) or tostring(rel)
                pts[#pts + 1] = ("%s %s %s %s %s"):format(tostring(p), tostring(rn), tostring(rp), R(x), R(y))
            end
        end
        local text = ""
        if f.GetObjectType and f:GetObjectType() == "FontString" then text = " | \"" .. tostring(Plain(f:GetText())) .. "\"" end
        out[#out + 1] = ("%s | %s,%s,%s,%s | %s | alpha %s%s | %s"):format(name, ok and R(l) or "?", ok and R(r) or "?", ok and R(t) or "?",
            ok and R(b) or "?", Plain(f:IsShown()) and "shown" or "hidden", tostring(Plain(f:GetAlpha())), text, table.concat(pts, " · "))
    end
    local sf = QuestScrollFrame
    Line("QuestMapFrame", QuestMapFrame)
    Line("QuestsFrame", QuestMapFrame and QuestMapFrame.QuestsFrame)
    Line("QuestScrollFrame", sf)
    if type(sf) == "table" then
        Line("SearchBox", sf.SearchBox)
        Line("SettingsDropdown", sf.SettingsDropdown)
        Line("BorderFrame", sf.BorderFrame)
        Line("Contents", sf.Contents)
        if type(sf.Contents) == "table" then Line("StoryHeader", sf.Contents.StoryHeader) end
    end
    local c = CountFrame()
    Line("QuestLogCount", c)
    if c then Line("QuestLogCount text", TextOf(c)) end
    Line("WatchX count", own)
    local pool = type(sf) == "table" and sf.headerFramePool
    local n = 0
    if type(pool) == "table" and pool.EnumerateActive then
        for b in pool:EnumerateActive() do
            n = n + 1
            if n <= 2 then
                Line("header " .. n, b)
                Line("header " .. n .. " text", Label(b))
                Line("header " .. n .. " +/-", b.CollapseButton)
                Line("header " .. n .. " WatchX", b.wxZone)
            end
        end
    end
    db().questDump = out
    say(("Quest log: %d lines written – /reload, then the saved settings (questDump)."):format(#out))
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
