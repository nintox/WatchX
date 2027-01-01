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
function Z.ReadyOn() return db().questReady ~= false end            -- the "ready ones only" button in the log
function Z.Only() return Z.ReadyOn() and db().questReadyOnly == true end   -- …pressed: only those
function Z.FoldOn() return db().questFold ~= false end              -- the collapse all / expand all buttons in the log
function Z.UntrackOn() return db().questUntrack ~= false end        -- the untrack all button in the log

-- ready to hand in: complete – or one with nothing to do ("Report to …": the game never calls it complete); not failed
local READY_ASKS = { "ReadyForTurnIn", "IsComplete" }   -- (made once: asked for every quest at every look)
local function Ready(id)
    local C = C_QuestLog
    if C.IsFailed then
        local ok, f = pcall(C.IsFailed, id)
        if ok and f == true then return false end
    end
    for _, k in ipairs(READY_ASKS) do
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
Z.Ready = Ready   -- (Quests on screen: the same "ready to hand in")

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
Z.Short = K   -- (Quests on screen: XP the same way)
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
    local any = false
    for _, z in pairs(byIndex) do if (z.ready or 0) > 0 then any = true end end
    Z.anyReady = any   -- (the ? gold then)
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
    say(("Wrote %d lines about the quest log to WatchX's saved settings (questDump). They're on disk after a /reload."):format(#out))
end

-- ---------------------------------------------------------------- ready to hand in: only those, by zone
-- A button on the quest log's search row (a gold "?", left of its settings): pressed, WatchX's own list lies over the
-- game's – only the quests ready to hand in, under the zones they're in, each with who to take it to (the game's
-- "Return to …") and its XP. Click one: the game's page of it, and it's tracked – the map shows where to go;
-- shift-click: its link. The search box narrows it too. Pressed again: the game's list as always. Painted only while
-- it's shown (the log's own refresh, its news a moment later).
local function Where(i)   -- (who to take it to: the game's words for a quest that's done)
    if not GetQuestLogCompletionText then return nil end
    local ok, t = pcall(GetQuestLogCompletionText, i)
    t = ok and Plain(t)
    return type(t) == "string" and t ~= "" and t or nil
end
function Z.ReadyList(query)
    local out = {}
    local C = C_QuestLog
    if not (C and C.GetNumQuestLogEntries and C.GetInfo) then return out end
    query = type(query) == "string" and query:lower():match("^%s*(.-)%s*$") or ""
    local zone
    for i = 1, N(C.GetNumQuestLogEntries()) or 0 do
        local ok, info = pcall(C.GetInfo, i)
        if ok and type(info) == "table" then
            if info.isHeader then
                local t = Plain(info.title)
                zone = { name = type(t) == "string" and t or "?", quests = {}, xp = 0 }
            elseif not info.isHidden and not info.isTask then
                local id = N(info.questID)
                if id and Ready(id) then
                    local title = Plain(info.title)
                    title = type(title) == "string" and title or ("Quest " .. id)
                    local where = Where(i)
                    local z = zone or { name = "Other", quests = {}, xp = 0 }
                    zone = z
                    local hay = (title .. " " .. z.name .. " " .. (where or "")):lower()
                    if query == "" or hay:find(query, 1, true) then
                        local xp = 0
                        if GetQuestLogRewardXP then
                            local okx, v = pcall(GetQuestLogRewardXP, id)
                            xp = okx and N(v) or 0
                        end
                        if #z.quests == 0 then out[#out + 1] = z end
                        z.quests[#z.quests + 1] = { id = id, title = title, where = where, xp = xp, level = N(info.level) }
                        z.xp = z.xp + xp
                    end
                end
            end
        end
    end
    return out
end

local readyBtn, panel, tools
local HEAD_H, QUEST_H = 24, 34
local function Kit() return ns.Kit end
local function SearchBox() local sf = QuestScrollFrame return type(sf) == "table" and type(sf.SearchBox) == "table" and sf.SearchBox or nil end
local function Query() local sb = SearchBox() return sb and sb.GetText and Plain(sb:GetText()) or "" end

local pageAfter   -- a quest clicked in a fight: its page shown after it
local function Open(q)   -- (its page in the log; tracked: the map shows where to take it)
    if not q then return end
    if IsShiftKeyDown and IsShiftKeyDown() and GetQuestLink and ChatEdit_InsertLink then
        local ok, link = pcall(GetQuestLink, q.id)
        if ok and link then ChatEdit_InsertLink(link) end
        return
    end
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, q.id) end
    -- (its page turns the map: in a fight a turn from an addon gets the map's pins blocked – so after it, if the
    -- map's still open)
    if InCombatLockdown() then pageAfter = q.id return end
    if QuestMapFrame_ShowQuestDetails then pcall(QuestMapFrame_ShowQuestDetails, q.id) end
end
local function RowTip(self)
    local q = self.q
    if not q then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(q.title, 1, 0.82, 0)
    GameTooltip:AddLine("Ready to hand in", 0.25, 1, 0.25)
    if q.where then GameTooltip:AddLine(q.where, 1, 1, 1, true) end
    if q.xp > 0 then GameTooltip:AddLine(K(q.xp) .. " XP", 0.6, 0.6, 1) end
    GameTooltip:AddLine("Click: its page – the map shows where  ·  Shift-click: its link", 0.5, 0.5, 0.5, true)
    GameTooltip:Show()
end
local function Row(p, i)
    local r = p.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, p.list)
    r:SetHeight(QUEST_H)
    r:SetPoint("LEFT", p.list, "LEFT", 0, 0); r:SetPoint("RIGHT", p.list, "RIGHT", 0, 0)
    r.bg = ns.RoundBox(r, 6)   -- (a zone's line: a card; a quest's: none)
    r.hl = ns.RoundBox(r, 6, "HIGHLIGHT")
    r.hl:Fill(1, 1, 1, 0.05)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(16, 16)
    r.icon:SetPoint("TOPLEFT", r, "TOPLEFT", 8, -4)
    r.icon:SetTexture("Interface\\GossipFrame\\ActiveQuestIcon")
    -- (in the look's fonts: the list sits in the game's quest log, never walked by the look)
    r.name = r:CreateFontString(nil, "OVERLAY")
    r.name:SetFontObject(ns.FontObj("GameFontHighlight"))
    r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
    r.right = r:CreateFontString(nil, "OVERLAY")
    r.right:SetFontObject(ns.FontObj("GameFontNormalSmall"))
    r.right:SetJustifyH("RIGHT")
    r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -6)
    r.sub = r:CreateFontString(nil, "OVERLAY")
    r.sub:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    r.name.wxFont, r.right.wxFont, r.sub.wxFont = true, true, true
    r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
    r.sub:SetPoint("TOPLEFT", r, "TOPLEFT", 30, -20)
    r.sub:SetPoint("RIGHT", r, "RIGHT", -8, 0)
    r:RegisterForClicks("LeftButtonUp")
    r:SetScript("OnClick", function(self) Open(self.q) end)
    r:SetScript("OnEnter", RowTip)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    p.rows[i] = r
    return r
end
local function BuildPanel()
    local sf = QuestScrollFrame
    local p = CreateFrame("Frame", "WatchXQuestReady", sf)
    panel = p
    local sb = SearchBox()
    if sb then
        p:SetPoint("TOPLEFT", sb, "BOTTOMLEFT", -6, -6)
        p:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0)
    else p:SetAllPoints(sf) end
    p:SetFrameLevel((sf:GetFrameLevel() or 1) + 20)
    p:EnableMouse(true)
    p:EnableMouseWheel(true)
    ns.Panel(p, 6, ns.C.win, ns.C.line, 0.97)   -- (the window's slate, over the game's list)
    p.list = CreateFrame("Frame", nil, p)
    p.list:SetPoint("TOPLEFT", p, "TOPLEFT", 6, -4)
    p.list:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -6, 4)
    p.rows = {}
    p.top = 0
    p.none = p:CreateFontString(nil, "OVERLAY")
    p.none:SetFontObject(ns.FontObj("GameFontDisable"))
    p.none:SetPoint("TOP", p, "TOP", 0, -30)
    p.none:SetWidth(220)
    p.more = p:CreateFontString(nil, "OVERLAY")
    p.more:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    p.none.wxFont, p.more.wxFont = true, true
    p.more:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -10, 6)
    p:SetScript("OnMouseWheel", function(self, d)
        self.top = math.max(0, (self.top or 0) - d * 2)
        Z.ReadyPaint()
    end)
    p:Hide()
    return p
end
-- the list: each zone, then its quests ready to hand in
function Z.ReadyPaint()
    if not (panel and panel:IsShown()) then return end
    local p = panel
    local zones = Z.ReadyList(Query())
    local items = {}
    for _, z in ipairs(zones) do
        items[#items + 1] = { head = z }
        for _, q in ipairs(z.quests) do items[#items + 1] = { q = q } end
    end
    p.items = items
    local h = (p.list.GetHeight and p.list:GetHeight()) or 300
    if not h or h <= 0 then h = 300 end
    p.top = math.max(0, math.min(p.top or 0, #items - 1))
    local y, used, shown = 0, 0, 0
    for i = p.top + 1, #items do
        local it = items[i]
        local rh = it.head and HEAD_H or QUEST_H
        if y + rh > h and shown > 0 then break end
        shown = shown + 1
        local r = Row(p, shown)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", p.list, "TOPLEFT", 0, -y); r:SetPoint("RIGHT", p.list, "RIGHT", 0, 0)
        r:SetHeight(rh)
        if it.head then
            local z = it.head
            r.q = nil
            r.bg:Fill(ns.C.row[1], ns.C.row[2], ns.C.row[3], 1); r.bg:SetShown(true)
            r.icon:Hide()
            r.name:ClearAllPoints(); r.name:SetPoint("LEFT", r, "LEFT", 8, 0); r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
            r.name:SetText("|cffffffff" .. z.name .. "|r")
            r.right:ClearAllPoints(); r.right:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            r.right:SetText("|cff40ff40" .. #z.quests .. " ready" .. (z.xp > 0 and ("  ·  " .. K(z.xp) .. " XP") or "") .. "|r")
            r.sub:SetText("")
            r:EnableMouse(false)
        else
            local q = it.q
            r.q = q
            r.bg:SetShown(false)
            r.icon:Show()
            r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 30, -4); r.name:SetPoint("RIGHT", r.right, "LEFT", -6, 0)
            r.name:SetText((q.level and q.level > 0 and ("|cff9d9d9d[" .. q.level .. "]|r ") or "") .. q.title)
            r.right:ClearAllPoints(); r.right:SetPoint("TOPRIGHT", r, "TOPRIGHT", -8, -6)
            r.right:SetText(q.xp > 0 and ("|cffc8c8c8" .. K(q.xp) .. "|r") or "")
            r.sub:SetText(q.where or "|cff808080Ready to hand in|r")
            r:EnableMouse(true)
        end
        r:Show()
        y = y + rh
    end
    for i = shown + 1, #p.rows do p.rows[i]:Hide(); p.rows[i].q = nil end
    p.none:SetText(Query() ~= "" and "Nothing ready matches your search." or "Nothing ready to hand in yet.\n\n|cff808080Click the ? up top for all your quests again.|r")
    p.none:SetShown(#items == 0)
    local left = #items - p.top - shown
    p.more:SetText(left > 0 and ("|cff808080" .. left .. " more – the wheel|r") or "")
end
local function Lit()
    if not readyBtn then return end
    local on = Z.Only()
    local c = (on or Z.anyReady or readyBtn.hot) and ns.C.accent or ns.C.muted
    readyBtn.q:SetTextColor(c[1], c[2], c[3])
    readyBtn.glow:SetShown(on)
end
function Z.SetOnly(v)
    db().questReadyOnly = v and true or nil
    Z.ReadyShow()
end

-- ---------------------------------------------------------------- the buttons in the search box
-- In its right end, the look's small icon buttons: the ? (only the quests ready to hand in), collapse every zone,
-- expand every zone. Children of the box (drawn over it, shown with it); what you type stops left of them, and so does
-- the box's clear button.
local function Collapse(i)
    if type(CollapseQuestHeader) == "function" then return pcall(CollapseQuestHeader, i) end
    local C = C_QuestLog
    if C and C.CollapseQuestHeader then return pcall(C.CollapseQuestHeader, i) end
    if C and C.SetHeaderCollapsed then return pcall(C.SetHeaderCollapsed, i, true) end
end
local function Expand(i)
    if type(ExpandQuestHeader) == "function" then return pcall(ExpandQuestHeader, i) end
    local C = C_QuestLog
    if C and C.ExpandQuestHeader then return pcall(C.ExpandQuestHeader, i) end
    if C and C.SetHeaderCollapsed then return pcall(C.SetHeaderCollapsed, i, false) end
end
local foldAfter   -- "shut" / "open": asked for in a fight, done after it
-- every zone collapsed (shut true) or expanded; never in a fight (after it)
function Z.FoldAll(shut)
    if InCombatLockdown() then
        foldAfter = shut and "shut" or "open"
        ns.Print(shut and "Your quest zones collapse after the fight." or "Your quest zones expand after the fight.")
        return
    end
    local C = C_QuestLog
    if not (C and C.GetNumQuestLogEntries and C.GetInfo) then return end
    local list = {}
    for i = 1, N(C.GetNumQuestLogEntries()) or 0 do
        local ok, info = pcall(C.GetInfo, i)
        if ok and type(info) == "table" and info.isHeader and (info.isCollapsed and true or false) ~= (shut and true or false) then
            list[#list + 1] = i
        end
    end
    for k = #list, 1, -1 do if shut then Collapse(list[k]) else Expand(list[k]) end end   -- (from the bottom: the ones above keep their place)
end
-- every quest off the tracker (the game's, and Questie's own list when its tracker is the one in use); never in a
-- fight (after it). How many came off.
function Z.UntrackAll()
    if InCombatLockdown() then
        if not Z.untrackAfter then ns.Print("Your quests are untracked after the fight.") end
        Z.untrackAfter = true
        return 0
    end
    Z.untrackAfter = nil
    local C = C_QuestLog
    if not (C and C.GetNumQuestLogEntries and C.GetInfo) then return 0 end
    local mods = QuestieLoader and QuestieLoader._modules
    local qt = mods and mods.QuestieTracker
    local prof = Questie and Questie.db and Questie.db.profile
    if not (type(qt) == "table" and prof and prof.trackerEnabled and qt.IsTrackedByQuestie and qt.UntrackQuestId) then qt = nil end
    local n = 0
    for i = 1, N(C.GetNumQuestLogEntries()) or 0 do
        local ok, info = pcall(C.GetInfo, i)
        local id = ok and type(info) == "table" and not info.isHeader and N(info.questID) or nil
        if id and id > 0 then
            local off = false
            if qt then
                local okT, on = pcall(qt.IsTrackedByQuestie, id)
                if okT and on then off = pcall(qt.UntrackQuestId, qt, id) or off end
            end
            if C.GetQuestWatchType and C.RemoveQuestWatch then
                local okW, w = pcall(C.GetQuestWatchType, id)
                if okW and w ~= nil then off = pcall(C.RemoveQuestWatch, id) or off end
            end
            if off then n = n + 1 end
        end
    end
    if not (C.GetQuestWatchType and C.RemoveQuestWatch) and GetNumQuestWatches and GetQuestIndexForWatch and RemoveQuestWatch then
        for w = (N(GetNumQuestWatches()) or 0), 1, -1 do   -- (an older game: its watches by place in the log)
            local i = N(GetQuestIndexForWatch(w))
            if i and pcall(RemoveQuestWatch, i) then n = n + 1 end
        end
    end
    ns.Print(n == 0 and "No quests were tracked." or n == 1 and "1 quest is untracked." or (n .. " quests are untracked."))
    return n
end
-- the game's automatic quest tracking (a quest you make progress on is tracked again): nil when the game has none
function Z.AutoTrack()
    local get = C_CVar and C_CVar.GetCVar
    local ok, v = false, nil
    if get then ok, v = pcall(get, "autoQuestWatch") end
    v = ok and Plain(v) or nil
    if v == nil then return nil end
    return v ~= "0"
end
function Z.SetAutoTrack(on)
    if Z.AutoTrack() == nil or not (C_CVar and C_CVar.SetCVar) then return end
    pcall(C_CVar.SetCVar, "autoQuestWatch", on and "1" or "0")
    ns.Print(on and "Automatic quest tracking is on. A quest you make progress on is tracked again."
        or "Automatic quest tracking is off. Your quests stay untracked until you track them.")
end
function Z.FoldLater()
    if not foldAfter then return end
    local shut = foldAfter == "shut"
    foldAfter = nil
    Z.FoldAll(shut)
end
local TOOL, GAP = 18, 2
local function ToolButton(name, tip, sub)
    local b = CreateFrame("Button", name, tools)
    b:SetSize(TOOL, TOOL)
    b.glow = ns.RoundBox(b, 4, "BACKGROUND")   -- (pressed: the accent behind it)
    local A = ns.C.accent
    b.glow:Fill(A[1], A[2], A[3], 0.28)
    b.glow:SetShown(false)
    ns.RoundBox(b, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.1)
    b:SetScript("OnEnter", function(self)
        self.hot = true
        if self.icon then self.icon:SetVertexColor(1, 1, 1) end
        if self == readyBtn then Lit() end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(type(tip) == "function" and tip() or tip, 1, 0.82, 0)
        GameTooltip:AddLine(type(sub) == "function" and sub() or sub, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self)
        self.hot = nil
        local M = ns.C.muted
        if self.icon then self.icon:SetVertexColor(M[1], M[2], M[3]) end
        if self == readyBtn then Lit() end
        GameTooltip:Hide()
    end)
    return b
end
function Z.Tools()
    local sf = QuestScrollFrame
    if type(sf) ~= "table" then return end
    local sb = SearchBox()
    if not tools and (Z.ReadyOn() or Z.FoldOn() or Z.UntrackOn()) then
        local dd = type(sf.SettingsDropdown) == "table" and sf.SettingsDropdown or nil
        tools = CreateFrame("Frame", "WatchXQuestTools", sb or sf)
        tools:SetSize(TOOL, TOOL)
        if sb then tools:SetPoint("RIGHT", sb, "RIGHT", -3, 0)
        elseif dd then tools:SetPoint("RIGHT", dd, "LEFT", -4, 0)
        else tools:SetPoint("TOPRIGHT", sf, "TOPRIGHT", -4, 22) end
        tools.line = tools:CreateTexture(nil, "ARTWORK")   -- (between what you type and the buttons)
        tools.line:SetSize(1, 12)
        tools.line:SetPoint("RIGHT", tools, "LEFT", -3, 0)
        local E = ns.C.line
        tools.line:SetColorTexture(E[1], E[2], E[3], 1)
        local M = ns.C.muted
        readyBtn = ToolButton("WatchXQuestReadyButton", function() return Z.Only() and "Ready to hand in: shown" or "Ready to hand in" end,
            function() return Z.Only() and "Click for all your quests again" or "Click to see only those, by zone, and who to take each to" end)
        readyBtn.q = readyBtn:CreateFontString(nil, "OVERLAY")
        readyBtn.q:SetFontObject(ns.FontObj and ns.FontObj("GameFontNormal") or "GameFontNormal")
        if ns.Font then ns.Font(readyBtn.q, "bold", 14) end
        readyBtn.q:SetPoint("CENTER", 0, 0)
        readyBtn.q:SetText("?")
        readyBtn:SetScript("OnClick", function() Z.SetOnly(not Z.Only()) end)
        tools.shut = ToolButton("WatchXQuestCollapse", "Collapse all", "Every zone in your quest log collapsed")
        tools.shut.icon = ns.Icon(tools.shut, "minus", 12, M, "ARTWORK")
        tools.shut.icon:SetPoint("CENTER", 0, 0)
        tools.shut:SetScript("OnClick", function() Z.FoldAll(true) end)
        tools.open = ToolButton("WatchXQuestExpand", "Expand all", "Every zone in your quest log open")
        tools.open.icon = ns.Icon(tools.open, "plus", 12, M, "ARTWORK")
        tools.open.icon:SetPoint("CENTER", 0, 0)
        tools.open:SetScript("OnClick", function() Z.FoldAll(false) end)
        tools.untrack = ToolButton("WatchXQuestUntrack", "Untrack all", "Click to take every quest off your tracker")
        tools.untrack.icon = ns.Icon(tools.untrack, "eyeoff", 13, M, "ARTWORK")
        tools.untrack.icon:SetPoint("CENTER", 0, 0)
        tools.untrack:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        tools.untrack:SetScript("OnClick", function(self, mouse)
            if mouse == "RightButton" then
                local on = Z.AutoTrack()
                if on ~= nil then Z.SetAutoTrack(not on) end
            else Z.UntrackAll() end
            if self.hot and self:GetScript("OnEnter") then self:GetScript("OnEnter")(self) end
        end)
        local tipBase = tools.untrack:GetScript("OnEnter")   -- (and what a right-click does, under it)
        tools.untrack:SetScript("OnEnter", function(self)
            tipBase(self)
            local on = Z.AutoTrack()
            if on == nil then return end
            GameTooltip:AddLine(on and "Right-click to turn automatic tracking off" or "Right-click to turn automatic tracking on", 1, 1, 1, true)
            GameTooltip:AddLine(on and "Automatic tracking is on" or "Automatic tracking is off", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        if sb and sb.HookScript then sb:HookScript("OnTextChanged", function() if panel and panel:IsShown() then panel.top = 0; ns.Safe("quest zones", Z.ReadyPaint) end end) end
        -- (the box's typing and its clear button: left of the buttons, set in Layout below)
        if sb and sb.GetTextInsets then
            local l, r, t, bo = sb:GetTextInsets()
            tools.insets = { tonumber(l) or 0, tonumber(r) or 0, tonumber(t) or 0, tonumber(bo) or 0 }
        end
        local clear = sb and (sb.clearButton or sb.ClearButton)
        if type(clear) == "table" and clear.GetPoint then
            tools.clear = clear
            tools.clearAt = { clear:GetPoint(1) }
        end
    end
    if not tools then return end
    -- the ones switched on, from the right: expand, collapse, the ?, untrack all
    local x = 0
    for _, b in ipairs({ tools.open, tools.shut, readyBtn, tools.untrack }) do
        local on
        if b == readyBtn then on = Z.ReadyOn() elseif b == tools.untrack then on = Z.UntrackOn() else on = Z.FoldOn() end
        b:SetShown(on)
        if on then
            b:ClearAllPoints()
            b:SetPoint("RIGHT", tools, "RIGHT", x > 0 and -x or 0, 0)
            x = x + TOOL + GAP
        end
    end
    local w = math.max(TOOL, x - GAP)
    tools:SetWidth(w)
    tools:SetShown(x > 0)
    if sb and tools.insets and sb.SetTextInsets then
        local i = tools.insets
        sb:SetTextInsets(i[1], i[2] + (x > 0 and (w + 10) or 0), i[3], i[4])
    end
    if tools.clear then
        tools.clear:ClearAllPoints()
        if x > 0 then tools.clear:SetPoint("RIGHT", tools, "LEFT", -6, 0)
        elseif tools.clearAt[1] then tools.clear:SetPoint(unpack(tools.clearAt)) end
    end
    -- over the box, as high as it sits now (the game or another addon may raise it or its bar after)
    local over = tools:GetParent()
    local okS, st = pcall(over.GetFrameStrata, over)
    if okS and type(st) == "string" and tools:GetFrameStrata() ~= st then tools:SetFrameStrata(st) end
    local okL, lv = pcall(over.GetFrameLevel, over)
    lv = okL and tonumber(lv)
    if lv and (tools:GetFrameLevel() or 0) <= lv + 4 then
        tools:SetFrameLevel(lv + 10)
        for _, b in ipairs({ tools.open, tools.shut, readyBtn, tools.untrack }) do b:SetFrameLevel(lv + 11) end
    end
end
function Z.SetFold(v)
    db().questFold = v
    Z.ReadyShow()
end
function Z.SetUntrack(v)
    db().questUntrack = v
    Z.ReadyShow()
end
-- the button (and the list over the game's when it's pressed): as the quest log shows
function Z.ReadyShow()
    local sf = QuestScrollFrame
    if type(sf) ~= "table" then return end
    Z.Tools()
    Lit()
    local want = Z.Only()
    if want and not panel then BuildPanel() end
    if panel then
        if want ~= panel:IsShown() then panel.top = 0 end
        panel:SetShown(want)
        if want then Z.ReadyPaint() end
    end
end
function Z.SetReady(v)
    db().questReady = v
    Z.ReadyShow()
end

-- ---------------------------------------------------------------- every zone shut until you open it
local prev    -- the zones last seen in the log (name -> true); nil: not looked at yet since a /reload
local fresh   -- just logged in: every zone shut, the first time the log has any
local queued, afterFight, readyQueued


function Z.Shut()
    queued = nil
    if not Z.ShutOn() then return end   -- (off: the log not gone through – switched on, it starts afresh anyway)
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
    if not Z.ShutOn() then return end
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

-- ---------------------------------------------------------------- the game's objective tracker hidden (off unless ticked)
-- The game shows it again on each quest news. Hidden out of a fight only: hiding it lays out the game's frame on the
-- right of the screen, where the arena and boss frames hang, and that may not be done by an addon in a fight. In a
-- fight it's only made see-through (nothing of the game's runs on that), and hidden after. Shown in Edit Mode, and
-- again as the switch goes off. Nothing of the game's written: hidden, shown and its alpha only.
local OT = {}
Z.OT = OT
function Z.TrackerOn() return db().questTrackerHide == true end
function OT.Frame() local f = ObjectiveTrackerFrame return type(f) == "table" and f.Hide and f or nil end
function OT.Editing()
    local E = EditModeManagerFrame
    return OT.editing or (E and E.IsEditModeActive and E:IsEditModeActive()) or false
end
function OT.Apply()
    local f = OT.Frame()
    if not f then return end
    OT.Hook(f)
    local want = Z.TrackerOn() and not OT.Editing()
    if InCombatLockdown() then
        OT.after = true
        if want and f:IsShown() and not OT.faded then OT.faded = true; f:SetAlpha(0)
        elseif not want and OT.faded then OT.faded = nil; f:SetAlpha(1) end
        return
    end
    OT.after = nil
    if want then
        if f:IsShown() then OT.hid = true; f:Hide() end
    elseif OT.hid then
        OT.hid = nil
        f:Show()
    end
    if OT.faded then OT.faded = nil; f:SetAlpha(1) end
end
function OT.Hook(f)
    if OT.hooked then return end
    OT.hooked = true
    f:HookScript("OnShow", function() if Z.TrackerOn() then ns.Safe("quest tracker", OT.Apply) end end)
    local E = EditModeManagerFrame
    if hooksecurefunc and E then
        if type(E.EnterEditMode) == "function" then
            hooksecurefunc(E, "EnterEditMode", function() OT.editing = true; ns.Safe("quest tracker", OT.Apply) end)
        end
        if type(E.ExitEditMode) == "function" then
            hooksecurefunc(E, "ExitEditMode", function() OT.editing = nil; ns.Safe("quest tracker", OT.Apply) end)
        end
    end
end
function Z.SetTracker(v)
    db().questTrackerHide = v
    ns.Safe("quest tracker", OT.Apply)
end

local hooked
local function Hook()
    if hooked or type(QuestLogQuests_Update) ~= "function" then return end
    hooked = true
    hooksecurefunc("QuestLogQuests_Update", function() ns.Safe("quest zones", Z.Paint); ns.Safe("quest zones", Z.ReadyShow) end)
end
Hook()

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "PLAYER_REGEN_ENABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, a1, a2)
    if e == "QUEST_LOG_UPDATE" then
        Soon()
        if panel and panel:IsShown() and not readyQueued then   -- (the ready list again, once for a burst)
            readyQueued = true
            C_Timer.After(0.3, function() readyQueued = nil; ns.Safe("quest zones", Z.ReadyPaint) end)
        end
    elseif e == "PLAYER_ENTERING_WORLD" then
        if a1 == true then fresh, prev = true, nil end   -- (logged in: all shut; a /reload: as they were)
        Hook()
        Soon()
        if Z.TrackerOn() or OT.hid then ns.Safe("quest tracker", OT.Apply) end
    elseif e == "PLAYER_REGEN_ENABLED" then
        if afterFight then afterFight = nil; Soon() end
        if OT.after then ns.Safe("quest tracker", OT.Apply) end
        ns.Safe("quest zones", Z.FoldLater)
        if Z.untrackAfter then ns.Safe("quest zones", Z.UntrackAll) end
        if pageAfter then
            local id = pageAfter
            pageAfter = nil
            if WorldMapFrame and WorldMapFrame:IsShown() and QuestMapFrame_ShowQuestDetails then pcall(QuestMapFrame_ShowQuestDetails, id) end
        end
    else Hook() end
end)
