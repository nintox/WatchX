-- WatchX – Quests on screen: the quests you track in a small panel where you put it, and the item a quest gives you
-- to use as a button beside it – click it to use the item, in a fight too.
--   Each quest: its level and name, in its level's colour – green, and "Ready to hand in", once it's done – its XP on
--   the right, and what's left to do ("4/10 Kobold Candle"; a part that's done grey). Click a name: its page in the
--   quest log… see below. Right-click: a menu – the arrow to it, its page, its link, off your tracker (or on it).
--   Its item: the one the game gives the quest (as the game's own tracker shows it), or a quest item in your bags that
--   can be used: one the quest names, one that came as you took the quest (kept), or – "Tharnariun's Hope" – the one
--   quest that names Tharnariun. A quest with one is on the panel even when you don't track it. One no quest
--   names: in a row of its own at the top, "Quest items".
--   Its top: how many quests and their XP, and a button for every quest in your log (by zone – the ones you don't
--   track faded) or only those you track again. Drag the top to move it (not in a fight), any time.
--   Its background as solid as you like (Settings > XP boosts: …background). A cog at its top: those settings. A
--   lock beside it: shut, neither it nor the arrow can be dragged (Unlock bars still moves them).
--   The arrow: a quest's name clicked, an arrow on screen points the way to it – it turns as you do, the yards to go
--   under it – to its mark on your map (where to go, or who to take it to once it's done), or the game's next step
--   toward it in another zone. None followed: no arrow. Ctrl-click a name: its page in the quest
--   log; Shift-click: its link in chat. The one you follow, clicked again: not followed any more. Drag the arrow to move it; right-click it: not followed any more. Not in a dungeon
--   (the game tells no place there). Off on its own: Settings > XP boosts, …arrow to the quest. The quest it points
--   to: a gold band on the panel, a gold line at its left. The one you follow (clicked, or picked in the game's quest
--   log): at the very top, a gold arrow before its name – there however far down you scroll, tracked or not.
--   Dead and released: it points back to your corpse, pale blue, "Your corpse" and the yards – back to life: to the
--   quest again.
--   In a dungeon: only that dungeon's quests (those under its name in your log, or with their mark on its map), each
--   one you have, tracked or not – none: hidden. Or hidden there, or as anywhere (Settings > XP boosts, …in a dungeon).
--   In a battleground, an arena or a raid: hidden, and the arrow too.
--   Its top: "Quests 18/25" – the quests in your log, of the most you can have.
--   Never past the edge of your screen, nor over your action bars below it (the game's, and WatchX's: gear bar, gear
--   sets, trinkets you wear, racials, health and cast bar, rebuff icons): as many quests as fit, or as many as you set (Settings > XP boosts, …quests at once) – a line at the bottom – "3 more
--   quests · 1 ready" – click it for the next ones, or turn the wheel over the panel; a line at the top for those
--   above. (Not in a fight: its item buttons are the game's guarded kind, they can't move in one.)
-- Moves with Unlock bars too (the wheel sizes it). Off until switched on (Settings > XP boosts: Quests on screen).
-- Light: laid out again on the quest log's and your bags' news, once for a burst of them. The item buttons are the
-- game's guarded kind: in a fight only the words change – a new quest or item waits for the fight to end.
local _, ns = ...
local Q = {}
ns.QuestList = Q

local Plain = ns.Plain
local function N(v) return tonumber(Plain(v)) end
local function db() return ns.db or {} end
local function Ok(ok, ...) if ok then return ... end end
local function Call(f, ...) if type(f) == "function" then return Ok(pcall(f, ...)) end end
local K

Q.MAX = 60        -- quests on it at most (it scrolls: every one you track)
Q.MAX_ALL = 60    -- …every quest in your log
Q.W = 260         -- its width
Q.BTN = 28        -- an item's button
local PAD, GAP, BGAP, TOP = 8, 7, 4, 24
local MORE_H = 18   -- a "more" line: quests above, or below
local XP_W = 50   -- (a quest's XP, on the right of its name)
local QUEST_CLASS = 12   -- (the game's item class "Quest")

function Q.On() return db().questList == true end
function Q.All() return db().questListAll == true end   -- every quest in your log, not only those you track
-- how many quests at once (0: as many as fit)
Q.MAX_SHOWN = 30
function Q.MaxShown() local v = tonumber(db().questListMax) or 0 return v >= 1 and math.min(Q.MAX_SHOWN, math.floor(v)) or 0 end
function Q.MaxText() local v = Q.MaxShown() return v == 0 and "All" or tostring(v) end
-- a click on the stepper: down from All to 10, then one by one to 3; up to 30, then All
function Q.StepMax(d)
    local v = Q.MaxShown()
    if v == 0 then v = d < 0 and 10 or 0
    else v = v + d; if v > Q.MAX_SHOWN then v = 0 elseif v < 3 then v = 3 end end
    db().questListMax = v > 0 and v or nil
    Q.first = 1
    Q.Refresh()
end
-- in a dungeon: only its quests ("only"), hidden ("hide"), or as anywhere ("all")
function Q.Dungeon() local v = db().questDungeon return (v == "hide" or v == "all") and v or "only" end
-- where you are: nil out in the world (or a scenario); "away" in a battleground, an arena or a raid (hidden there);
-- "dungeon" and its name in a dungeon
function Q.Place()
    if not IsInInstance then return nil end
    local inside, kind = IsInInstance()
    if not Plain(inside) then return nil end
    if kind == "pvp" or kind == "arena" or kind == "raid" then return "away" end
    if kind ~= "party" then return nil end
    local name = GetInstanceInfo and Plain((GetInstanceInfo()))
    if type(name) ~= "string" or name == "" then name = GetRealZoneText and Plain(GetRealZoneText()) end
    return "dungeon", type(name) == "string" and name or "?"
end
-- only the dungeon's quests: in it, and asked for
local function OnlyDungeon()
    local where, name = Q.Place()
    if where == "dungeon" and Q.Dungeon() == "only" then return name end
end
Q.OnlyDungeon = OnlyDungeon
function Q.Alpha()
    local v = tonumber(db().questListAlpha)
    return v and math.max(0, math.min(1, v)) or 1
end

-- ---------------------------------------------------------------- what's in your quest log
local function Ready(id)
    local Z = ns.QuestZones
    if Z and Z.Ready then return Z.Ready(id) end
    return Call(C_QuestLog.IsComplete, id) == true
end
local function Watched(id, i)
    local C = C_QuestLog
    if C.GetQuestWatchType then
        local ok, w = pcall(C.GetQuestWatchType, id)
        if ok then return Plain(w) ~= nil end
    end
    if IsQuestWatched then return Plain(Call(IsQuestWatched, i)) and true or false end
    return false
end
local function XP(id) return N(Call(GetQuestLogRewardXP, id)) or 0 end
function Q.Short(v)
    local Z = ns.QuestZones
    if Z and Z.Short then return Z.Short(v) end
    return tostring(math.floor(v + 0.5))
end
-- what's left to do: { text, done } each
local function Objectives(id)
    local out = {}
    local list = Call(C_QuestLog.GetQuestObjectives, id)
    if type(list) ~= "table" then return out end
    for _, o in ipairs(list) do
        local t = type(o) == "table" and Plain(o.text)
        if type(t) == "string" and t ~= "" then out[#out + 1] = { t, Plain(o.finished) == true } end
    end
    return out
end
-- the item the game gives a quest to use (nil: none, or done and not wanted then)
local function GameItem(i, done)
    if not GetQuestLogSpecialItemInfo then return nil end
    local link, icon, charges, whenDone = Call(GetQuestLogSpecialItemInfo, i)
    link = Plain(link)
    if type(link) ~= "string" then return nil end
    if done and not Plain(whenDone) then return nil end
    local id = N(link:match("item:(%d+)"))
    if not id then return nil end
    return { id = id, icon = Plain(icon), count = N(charges), log = i }
end
-- a game item's place in your log now (another quest taken or dropped above it moves it – in a fight the buttons wait)
local function LogOf(it)
    local C = C_QuestLog
    if it.quest and C and C.GetLogIndexForQuestID then
        local i = N(Call(C.GetLogIndexForQuestID, it.quest))
        if i then return i end
    end
    return it.log
end
local function ItemName(id)
    local n = Plain(Call(C_Item and C_Item.GetItemNameByID, id))
    if type(n) ~= "string" and GetItemInfo then n = Plain(Call(GetItemInfo, id)) end
    return type(n) == "string" and n ~= "" and n or nil
end
local function ItemCount(id)
    return N(Call((C_Item and C_Item.GetItemCount) or GetItemCount, id)) or 0
end
-- quest items in your bags that can be used (a Use: on them), each once
function Q.BagItems()
    local out, seen = {}, {}
    local CC = C_Container
    if not (CC and CC.GetContainerNumSlots and CC.GetContainerItemInfo) then return out end
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local spell = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    for bag = 0, NUM_BAG_SLOTS or 4 do
        for slot = 1, N(Call(CC.GetContainerNumSlots, bag)) or 0 do
            local info = Call(CC.GetContainerItemInfo, bag, slot)
            local id = type(info) == "table" and N(info.itemID) or nil
            if id and not seen[id] then
                seen[id] = true
                local _, _, _, _, icon, class = Call(instant, id)
                if N(class) == QUEST_CLASS and Plain(Call(spell, id)) then
                    out[#out + 1] = { id = id, icon = Plain(icon) or Plain(info.iconFileID), name = ItemName(id), count = ItemCount(id) }
                end
            end
        end
    end
    return out
end

-- the panel's quests (in the log's order: those you track and any with an item to use – or every one) and the items
-- no quest names
-- the bags looked through again only when they change (each look is a call per slot): kept till then, five seconds at
-- most (an item the game hadn't loaded yet, its name or its use, found on the next)
function Q.Bags()
    local now = GetTime()
    if not Q.bags or now - Q.bagsAt > 5 or now < Q.bagsAt then
        local was = Q.bagIds
        Q.bags, Q.bagsAt, Q.bagIds = Q.BagItems(), now, {}
        for _, it in ipairs(Q.bags) do Q.bagIds[it.id] = true end
        -- one that came as you took a quest: that quest's (the game hands you a trap, a rod … with it) – kept
        local acc = Q.accepted
        if was and acc and now - acc.t <= 5 then
            for _, it in ipairs(Q.bags) do if not was[it.id] then Q.ItemOf()[it.id] = acc.id end end
        end
    end
    return Q.bags
end
-- item ID -> the quest that gave it you (seen as you took it)
function Q.ItemOf()
    local d = db()
    if type(d.questItemOf) ~= "table" then d.questItemOf = {} end
    return d.questItemOf
end
-- names and texts alike however the apostrophe is written (’ or ')
local function Fold(t) return (t:lower():gsub("\226\128[\152\153]", "'")) end
Q.Fold = Fold
Q.texts = {}   -- quest ID -> its text, lowercase (to find the quest a bag's item belongs to; it never changes)
Q.spaced = {}  -- quest ID -> { text, s }: that text with all but its letters as spaces (made once for a text, not at each look)
-- In a dungeon the game's "on the map" means its quests only while the map it means is inside. In Ruins of Lordaeron
-- it marked every quest in the log (seen in game: 16 of 16, all of Darkshore's with them), the map there an outdoor
-- one or none of its own. Not trusted then: a map the game calls a zone, a continent or the world, or every one of 6
-- or more quests marked. all: the quests in your log.
function Q.MapIsInside(all)
    local M = C_Map
    local id = M and N(Call(M.GetBestMapForUnit, "player"))
    local info = id and Call(M.GetMapInfo, id)
    local t = type(info) == "table" and N(info.mapType) or nil
    if t and t < 4 then return false end   -- (Cosmic 0, World 1, Continent 2, Zone 3; Dungeon 4, Micro 5 are inside)
    local n = 0
    for _, q in ipairs(all) do if q.onMap then n = n + 1 end end
    return not (#all >= 6 and n == #all)
end
function Q.Collect()
    local list, loose = {}, {}
    local C = C_QuestLog
    local bag = Q.Bags()
    if not (C and C.GetNumQuestLogEntries and C.GetInfo) then return list, bag end
    local all, given = {}, {}
    local zone
    local entries, inLog = Call(C.GetNumQuestLogEntries)
    Q.inLog = N(inLog)
    for i = 1, N(entries) or 0 do
        local info = Call(C.GetInfo, i)
        if type(info) == "table" and Plain(info.isHeader) then
            local t = Plain(info.title)
            zone = type(t) == "string" and t or nil
        elseif type(info) == "table" and not Plain(info.isHidden) and not Plain(info.isTask) then
            local id = N(info.questID)
            if id then
                local t = Plain(info.title)
                local q = { id = id, log = i, title = type(t) == "string" and t or "?", level = N(info.level), done = Ready(id),
                    watched = Watched(id, i), zone = zone, xp = XP(id), onMap = Plain(info.isOnMap) == true }
                q.objs = Objectives(id)
                q.item = GameItem(i, q.done)
                if q.item then q.item.quest = id; given[q.item.id] = true end
                all[#all + 1] = q
            end
        end
    end
    Q.inLog = Q.inLog or #all
    -- handed in or dropped a moment ago (the log may still list it): off – before the bags' items are given out
    local now = GetTime()
    for id, t in pairs(Q.gone) do if now - t > 5 then Q.gone[id] = nil end end
    for i = #all, 1, -1 do if Q.gone[all[i].id] then table.remove(all, i) end end
    -- a bag's item to the quest that names it: in what's left to do first, then in its text
    local function Words(q, full)
        if full then
            if not q.text then
                q.text = Q.texts[q.id]
                if not q.text then
                    local d, o = Call(GetQuestLogQuestText, q.log)
                    q.text = Fold((type(Plain(d)) == "string" and d or "") .. "\n" .. (type(Plain(o)) == "string" and o or ""))
                    Q.texts[q.id] = q.text
                end
            end
            return q.text
        end
        if not q.words then
            local w = {}
            for _, o in ipairs(q.objs) do w[#w + 1] = o[1] end
            q.words = Fold(table.concat(w, "\n"))
        end
        return q.words
    end
    local of = Q.ItemOf()
    for _, it in ipairs(bag) do
        if not given[it.id] then
            local name, owner = it.name and Fold(it.name), nil
            -- named in what's left to do, then in its text
            if name then
                for pass = 1, 2 do
                    for _, q in ipairs(all) do
                        if not owner and Words(q, pass == 2):find(name, 1, true) then owner = q end
                    end
                end
            end
            -- else the quest that gave it you, as you took it
            if not owner and of[it.id] then for _, q in ipairs(all) do if q.id == of[it.id] then owner = q end end end
            -- "Tharnariun's Hope": the one quest that names Tharnariun (whose quest it is) – more than one: no guess
            local who = name and not owner and (name:match("^(%a%a%a%a+)'s? ") or name:match("^(%a%a%a%a+)' "))
            if who then
                local found, n = nil, 0
                for _, q in ipairs(all) do
                    local text = Words(q, true)
                    local sp = Q.spaced[q.id]
                    if not sp or sp.text ~= text then
                        sp = { text = text, s = " " .. text:gsub("%A", " ") .. " " }
                        Q.spaced[q.id] = sp
                    end
                    if sp.s:find(" " .. who .. " ", 1, true) then found, n = q, n + 1 end
                end
                if n == 1 then owner = found end
            end
            if not owner then loose[#loose + 1] = it
            elseif not owner.done and not owner.item then owner.item = it end   -- (one done: it needs none now)
        end
    end
    -- in a dungeon: its quests, tracked or not – under its name in your log, or with their mark on its map
    local dungeon = OnlyDungeon()
    if dungeon then
        dungeon = dungeon:lower()
        local onMap = Q.MapIsInside(all)
        for _, q in ipairs(all) do
            if #list >= Q.MAX_ALL then break end
            if (q.zone and q.zone:lower() == dungeon) or (onMap and q.onMap) then list[#list + 1] = q end
        end
        return list, {}
    end
    local every = Q.All()
    local follow = Q.Followed()
    for _, q in ipairs(all) do
        if q.id == follow then q.pinned = true; table.insert(list, 1, q)
        elseif #list < (every and Q.MAX_ALL or Q.MAX) and (every or q.watched or q.item) then list[#list + 1] = q end
    end
    return list, loose
end
-- the quest you follow with the arrow (clicked on the panel, or picked in the game's quest log): nil – none, or the
-- arrow off
Q.gone = {}   -- quest ID -> when the game said it was handed in or dropped (the log may list it a moment more)
function Q.Followed()
    if not (Q.ArrowOn and Q.ArrowOn()) then return nil end
    local id = C_SuperTrack and N(Call(C_SuperTrack.GetSuperTrackedQuestID))
    if id and id ~= 0 then return id end
end

-- ---------------------------------------------------------------- the panel
local panel, label
local rows, btns, zones = {}, {}, {}
local arrow   -- (the arrow's frame, made further down)
Q.rows, Q.btns, Q.zones = rows, btns, zones   -- (tests)
local function Title() return "|cffffd100Quests on screen|r · drag to move · wheel: size (" .. K.Pct(panel:GetScale()) .. ")" end
local function Fs(parent, weight, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj and ns.FontObj("GameFontHighlightSmall") or "GameFontHighlightSmall")
    fs.wxFont = true
    if ns.Font then ns.Font(fs, weight, size) end
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end
local function Height(fs, size)
    local h = N(fs:GetStringHeight()) or 0
    return math.max(h, size + 2)
end

function Q.Open(q)   -- its page in the quest log (what the arrow follows: as it was)
    if not q then return end
    if InCombatLockdown() then return end   -- (the map turned by an addon in a fight: its pins blocked)
    if QuestMapFrame_OpenToQuestDetails then pcall(QuestMapFrame_OpenToQuestDetails, q.id)
    elseif ToggleQuestLog then pcall(ToggleQuestLog) end
end
-- a quest's name clicked: the arrow to it (Ctrl: its page; Shift: its link; the arrow off: its page)
function Q.Click(q)
    if not q then return end
    if IsShiftKeyDown and IsShiftKeyDown() and GetQuestLink and ChatEdit_InsertLink then
        local link = Call(GetQuestLink, q.id)
        if link then ChatEdit_InsertLink(link) end
        return
    end
    if (IsControlKeyDown and IsControlKeyDown()) or not Q.ArrowOn() then Q.Open(q) return end
    if q.id == Q.Followed() then Q.Unfollow() return end   -- (the one you follow, clicked again – as it is now, not as the row last showed)
    Q.Point(q.id)
end
-- the settings for it and the quest log: Settings > XP boosts, at QUEST LOG
function Q.OpenSettings()
    if not ns.OpenWindow then return end
    ns.OpenWindow("level")
    local page = _G.WatchXLevelOptions
    if page and page.questHead and ns.SettingsGo then ns.SettingsGo({ key = "level", obj = page.questHead }) end
end
-- on your tracker or off it (not in a fight: the game's tracker lays itself out)
function Q.Track(q)
    if not q then return end
    if InCombatLockdown() then ns.Print("Quests can be tracked or untracked after the fight.") return end
    local C = C_QuestLog
    if q.watched then
        if C.RemoveQuestWatch then pcall(C.RemoveQuestWatch, q.id) elseif RemoveQuestWatch then pcall(RemoveQuestWatch, q.log) end
    else
        if C.AddQuestWatch then pcall(C.AddQuestWatch, q.id) elseif AddQuestWatch then pcall(AddQuestWatch, q.log) end
    end
    Q.Soon()
end
-- right-click a quest: what you can do with it (untracking is a pick in it, not a slip of the finger)
function Q.Menu(anchor, q)
    if not (q and ns.ShowMenu) then return end
    local items = {}
    if Q.ArrowOn() then
        if q.pinned then
            items[#items + 1] = { "Stop following it", function() Q.Unfollow() end }
        else items[#items + 1] = { "|cffffd100Follow it with the arrow|r", function() Q.Point(q.id) end } end
    end
    items[#items + 1] = { "Open it in the quest log", function() Q.Open(q) end }
    items[#items + 1] = { "Link it in chat", function()
        local link = Call(GetQuestLink, q.id)
        if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
    end }
    items[#items + 1] = { "", head = true }
    if q.watched then items[#items + 1] = { "|cffff8080Stop tracking it|r", function() Q.Track(q) end }
    else items[#items + 1] = { "Track it", function() Q.Track(q) end } end
    ns.ShowMenu(anchor, q.title, items)
end
-- locked: neither the panel nor its arrow dragged by accident (Unlock bars still moves them)
function Q.Locked() return db().questListLocked == true end
function Q.SetLocked(v)
    db().questListLocked = v and true or nil
    if panel and panel.lock then panel.lock.Paint() end
end
function Q.SetAll(v)
    db().questListAll = v and true or nil
    Q.first = 1
    Q.Refresh()
end
function Q.SetAlpha(a)
    db().questListAlpha = math.max(0, math.min(1, math.floor((tonumber(a) or 1) * 10 + 0.5) / 10))
    if panel and ns.PanelAlpha then ns.PanelAlpha(panel, Q.Alpha()) end
end
function Q.AlphaText() return math.floor(Q.Alpha() * 100 + 0.5) .. "%" end

local function Row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, panel)   -- (its name: click it)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.title = Fs(r, "semibold", 12)
    r.title:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
    -- (the one you follow: a gold arrow before its name, pointing on)
    r.pin = r:CreateTexture(nil, "ARTWORK")
    r.pin:SetSize(14, 14)
    r.pin:SetPoint("TOPLEFT", r, "TOPLEFT", -1, 1)
    r.pin:SetTexture("Interface\\AddOns\\WatchX\\Media\\Icons\\arrow")
    r.pin:SetRotation(-math.pi / 2)
    r.pin:SetVertexColor(1, 0.82, 0)
    r.pin:Hide()
    r.xp = Fs(r, "regular", 11)
    r.xp:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, -1)
    r.xp:SetJustifyH("RIGHT")
    r.xp:SetWordWrap(false)
    r.xp:SetTextColor(0.62, 0.62, 0.62)
    r.lines = {}
    r:SetScript("OnClick", function(self, btn)
        if panel.moving then return end
        if btn == "RightButton" then Q.Menu(self, self.q) else Q.Click(self.q) end
    end)
    r:SetScript("OnEnter", function(self)
        local q = self.q
        if panel.moving or not q then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(q.title, 1, 0.82, 0)
        local about = {}
        if q.level then about[#about + 1] = "Level " .. q.level end
        if q.xp > 0 then about[#about + 1] = Q.Short(q.xp) .. " XP" end
        about[#about + 1] = q.watched and "tracked" or "not tracked"
        GameTooltip:AddLine(table.concat(about, "  ·  "), 0.8, 0.8, 0.8)
        if q.pinned then GameTooltip:AddLine("You follow it: the arrow points to it. Click: stop following it", 1, 0.82, 0) end
        if Q.ArrowOn() and q.pinned then
            GameTooltip:AddLine("Ctrl-click: its page in the quest log", 1, 1, 1)
        elseif Q.ArrowOn() then
            GameTooltip:AddLine("Click: the arrow points the way to it", 1, 1, 1)
            GameTooltip:AddLine("Ctrl-click: its page in the quest log", 1, 1, 1)
        else GameTooltip:AddLine("Click: its page in the quest log", 1, 1, 1) end
        GameTooltip:AddLine("Right-click: more – " .. (q.watched and "stop tracking it" or "track it") .. ", its link", 1, 1, 1)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
    return r
end
local function Line(r, j)
    local fs = r.lines[j]
    if not fs then
        fs = Fs(r, "regular", 11)
        r.lines[j] = fs
    end
    return fs
end
local function Zone(i)
    local fs = zones[i]
    if not fs then
        fs = Fs(panel, "semibold", 11)
        fs:SetTextColor(0.6, 0.6, 0.6)
        fs:SetWordWrap(false)
        zones[i] = fs
    end
    return fs
end

-- an item's button: the game's guarded kind (a click uses it, in a fight too)
local function ItemButton(i)
    local b = btns[i]
    if b then return b end
    b = CreateFrame("Button", "WatchXQuestItem" .. i, panel, "SecureActionButtonTemplate")
    b:SetSize(Q.BTN, Q.BTN)
    b:RegisterForClicks("AnyUp", "AnyDown")   -- (both: the game's "cast on key down" setting takes one of them)
    b:SetAttribute("type", "item")
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(0, 0, 0, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints(b)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then cd:SetAllPoints(b); b.cd = cd end
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 2)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(b)
    hl:SetColorTexture(1, 1, 1, 0.15)
    b:HookScript("OnEnter", function(self)
        if not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        local shown = false
        local log = self.item.log and LogOf(self.item)
        if log and GameTooltip.SetQuestLogSpecialItem then shown = pcall(GameTooltip.SetQuestLogSpecialItem, GameTooltip, log) end
        if not shown and GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, self.item.id) end
        GameTooltip:AddLine("Click: use it", 0.25, 0.9, 0.35)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    btns[i] = b
    return b
end
local CD_FNS   -- (the game's item cooldown calls, found once)
local function ItemCd(b)
    local it = b.item
    if not (b.cd and it) then return end
    local st, d
    if it.log and GetQuestLogSpecialItemCooldown then st, d = Call(GetQuestLogSpecialItemCooldown, LogOf(it)) end
    if not N(d) then
        CD_FNS = CD_FNS or { C_Item and C_Item.GetItemCooldown or false, C_Container and C_Container.GetItemCooldown or false, GetItemCooldown or false }
        for _, f in ipairs(CD_FNS) do
            if f then st, d = Call(f, it.id); if N(d) then break end end
        end
    end
    st, d = N(st), N(d)
    if st and d and d > 1.5 then b.cd:SetCooldown(st, d) else b.cd:Clear() end
end
local function PaintItem(b, it)
    b.item = it
    b.icon:SetTexture(it.icon or Plain(Call(C_Item and C_Item.GetItemIconByID, it.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local n = it.count or ItemCount(it.id)
    b.count:SetText(n and n > 1 and tostring(n) or "")
    ItemCd(b)
end

local function SavePlace(self)
    self:StopMovingOrSizing()
    if ns.IsMoving and ns.IsMoving() and ns.Snap then ns.Snap(self) end   -- (lined up with the others: in Unlock bars)
    K.SavePoint(self, "questListPoint")
    Q.Soon()   -- (more room, or less: as many quests as fit there)
end
-- a "more" line: dir -1 the quests above, 1 those below; a click: the next ones
local function More(dir)
    local b = CreateFrame("Button", nil, panel)
    b:SetHeight(MORE_H - 2)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints(b)
    b.bg:SetColorTexture(1, 1, 1, 0.05)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(12, 12)
    b.icon:SetPoint("LEFT", b, "LEFT", PAD - 2, 0)
    b.icon:SetTexture("Interface\\AddOns\\WatchX\\Media\\Icons\\chevron")   -- (Media/make_arrow.py)
    b.icon:SetVertexColor(0.85, 0.85, 0.85)
    if dir < 0 then b.icon:SetRotation(math.pi) end
    b.text = Fs(b, "semibold", 11)
    b.text:SetPoint("LEFT", b.icon, "RIGHT", 5, 0)
    b.text:SetTextColor(0.85, 0.85, 0.85)
    b:SetScript("OnClick", function() if not panel.moving then Q.Page(dir) end end)
    b:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(1, 1, 1, 0.12)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(dir > 0 and "More quests below" or "Quests above", 1, 0.82, 0)
        GameTooltip:AddLine("Click, or turn the wheel over the panel", 1, 1, 1)
        if InCombatLockdown() then GameTooltip:AddLine("After the fight: its item buttons can't move in one", 1, 0.4, 0.4, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) self.bg:SetColorTexture(1, 1, 1, 0.05); GameTooltip:Hide() end)
    b:Hide()
    return b
end
local function Build()
    K = K or ns.Kit
    panel = CreateFrame("Frame", "WatchXQuestList", UIParent)
    panel:SetSize(Q.W, 40)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:SetScale(K.ClampScale(db().questListScale))
    K.LoadPoint(panel, "questListPoint", { "TOPRIGHT", "TOPRIGHT", -60, -260 })
    K.Flat(panel)
    if ns.PanelAlpha then ns.PanelAlpha(panel, Q.Alpha()) end
    -- its top: what's on it, the button for all your quests, and a handle to drag it by
    panel.bar = CreateFrame("Frame", nil, panel)
    panel.bar:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0)
    panel.bar:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
    panel.bar:SetHeight(TOP)
    panel.bar:EnableMouse(true)
    panel.bar:RegisterForDrag("LeftButton")
    panel.bar:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end   -- (its item buttons are the game's guarded kind)
        if Q.Locked() and not panel.moving then return end
        panel.dragging = true
        panel:StartMoving()
    end)
    panel.bar:SetScript("OnDragStop", function()
        if not panel.dragging then return end
        panel.dragging = nil
        SavePlace(panel)
    end)
    panel.bar:SetScript("OnEnter", function(self)
        if panel.moving then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Quests on screen", 1, 0.82, 0)
        if Q.Locked() then GameTooltip:AddLine("Locked: click the lock to move it again", 1, 1, 1)
        else GameTooltip:AddLine("Drag here to move it", 1, 1, 1) end
        GameTooltip:AddLine("Settings > XP boosts sets how solid its background is", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    panel.bar:SetScript("OnLeave", function() GameTooltip:Hide() end)
    panel.head = Fs(panel.bar, "semibold", 12)
    panel.head:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -PAD)
    panel.head:SetWordWrap(false)
    panel.head:SetWidth(Q.W - 2 * PAD - 110)   -- (the lock, the cog and All on its right)
    panel.head:SetTextColor(1, 0.82, 0)
    panel.all = K.Button(panel.bar, "All", 60, 18, function()
        if panel.moving then return end
        Q.SetAll(not Q.All())
        if panel.all:IsMouseOver() and panel.all:GetScript("OnEnter") then panel.all:GetScript("OnEnter")(panel.all) end
    end)
    panel.all:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD + 2, -4)
    panel.cog = CreateFrame("Button", nil, panel.bar)
    panel.cog:SetSize(16, 16)
    panel.cog:SetPoint("RIGHT", panel.all, "LEFT", -6, 0)
    panel.cog.icon = panel.cog:CreateTexture(nil, "ARTWORK")
    panel.cog.icon:SetAllPoints(panel.cog)
    panel.cog.icon:SetTexture("Interface\\AddOns\\WatchX\\Media\\Icons\\gear")
    panel.cog.icon:SetVertexColor(0.75, 0.75, 0.75)
    panel.cog:SetScript("OnClick", function() if not panel.moving then Q.OpenSettings() end end)
    panel.cog:SetScript("OnEnter", function(self)
        self.icon:SetVertexColor(1, 1, 1)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Quest log settings", 1, 0.82, 0)
        GameTooltip:AddLine("This panel, its arrow and the quest log", 1, 1, 1)
        GameTooltip:Show()
    end)
    panel.cog:SetScript("OnLeave", function(self) self.icon:SetVertexColor(0.75, 0.75, 0.75); GameTooltip:Hide() end)
    -- the lock: shut (gold), the panel and its arrow stay where they are; open (grey), drag them
    panel.lock = CreateFrame("Button", nil, panel.bar)
    panel.lock:SetSize(15, 15)
    panel.lock:SetPoint("RIGHT", panel.cog, "LEFT", -6, 0)
    panel.lock.icon = panel.lock:CreateTexture(nil, "ARTWORK")
    panel.lock.icon:SetAllPoints(panel.lock)
    function panel.lock.Paint(hover)
        local shut = Q.Locked()
        panel.lock.icon:SetTexture("Interface\\AddOns\\WatchX\\Media\\Icons\\" .. (shut and "lock" or "unlock"))
        if shut then panel.lock.icon:SetVertexColor(1, 0.82, 0)
        elseif hover then panel.lock.icon:SetVertexColor(1, 1, 1)
        else panel.lock.icon:SetVertexColor(0.75, 0.75, 0.75) end
    end
    panel.lock:SetScript("OnClick", function(self)
        if panel.moving then return end
        Q.SetLocked(not Q.Locked())
        if self:GetScript("OnEnter") then self:GetScript("OnEnter")(self) end
    end)
    panel.lock:SetScript("OnEnter", function(self)
        self.Paint(true)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if Q.Locked() then
            GameTooltip:SetText("Locked", 1, 0.82, 0)
            GameTooltip:AddLine("The panel and its arrow stay where they are. Click to move them again", 1, 1, 1, true)
        else
            GameTooltip:SetText("Lock it", 1, 0.82, 0)
            GameTooltip:AddLine("So the panel and its arrow can't be dragged by accident", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    panel.lock:SetScript("OnLeave", function(self) self.Paint(); GameTooltip:Hide() end)
    panel.lock.Paint()
    panel.all:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if Q.All() then GameTooltip:SetText("Only the quests you track", 1, 0.82, 0)
        else
            GameTooltip:SetText("Every quest in your log", 1, 0.82, 0)
            GameTooltip:AddLine("By zone. The ones you don't track are faded: right-click one to track it.", 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    panel.all:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- the quest the arrow points to: a gold band behind it, a gold line at its left
    panel.mark = panel:CreateTexture(nil, "BORDER")
    panel.mark:SetColorTexture(1, 0.82, 0, 0.14)
    panel.mark:Hide()
    panel.markBar = panel:CreateTexture(nil, "BORDER", nil, 1)
    panel.markBar:SetColorTexture(1, 0.82, 0, 0.9)
    panel.markBar:SetWidth(3)
    panel.markBar:SetPoint("TOPLEFT", panel.mark, "TOPLEFT", 0, 0)
    panel.markBar:SetPoint("BOTTOMLEFT", panel.mark, "BOTTOMLEFT", 0, 0)
    panel.markBar:Hide()
    panel.loose = Fs(panel, "regular", 11)
    panel.loose:SetTextColor(0.7, 0.7, 0.7)
    panel.loose:SetText("Quest items")
    panel.empty = Fs(panel, "regular", 11)
    panel.empty:SetTextColor(0.7, 0.7, 0.7)
    panel.empty:SetText("The quests you track show here, with their items to click.")
    panel.up, panel.down = More(-1), More(1)
    panel:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(panel) end
    panel:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    panel:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        SavePlace(self)
    end)
    panel:SetScript("OnMouseWheel", function(self, delta)
        if not self.moving then Q.Scroll(-delta) return end   -- (more quests than fit: the next ones)
        if not ns.IsMoving() then return end
        K.Rescale(self, "questListScale", delta)
        K.SavePoint(self, "questListPoint")
        if label then label:Set(self, Title()) end
        Q.Soon()
    end)
    panel:EnableMouse(false)
    panel:Hide()
end

-- the same quests, items and lines as now: only the words change (a fight can't move the guarded buttons)
local function Shape(q) return q.done and 1 or #q.objs end
local function Sig(list, loose)
    local s = { Q.All() and "all" or "tracked", OnlyDungeon() or "" }
    for _, it in ipairs(loose) do s[#s + 1] = "i" .. it.id end
    for _, q in ipairs(list) do s[#s + 1] = q.id .. ":" .. (q.item and q.item.id or 0) .. ":" .. Shape(q) .. (q.pinned and "p" or "") end
    return table.concat(s, ",")
end
local function Colour(q)
    if q.done then return 0.25, 0.9, 0.35 end
    local c = q.level and GetQuestDifficultyColor and Call(GetQuestDifficultyColor, q.level)
    if type(c) == "table" and N(c.r) then return c.r, c.g, c.b end
    return 1, 0.82, 0
end
local function Words(r, q)
    r.q = q
    r.title:SetText((q.level and ("[" .. q.level .. "] ") or "") .. q.title)
    r.title:SetTextColor(Colour(q))
    r.xp:SetText(q.xp > 0 and (Q.Short(q.xp) .. " XP") or "")
    r:SetAlpha((Q.All() and not q.watched) and 0.5 or 1)   -- (every quest shown: the ones you don't track faded)
    local n = Shape(q)
    for j = 1, n do
        local fs = Line(r, j)
        if q.done then
            fs:SetText("Ready to hand in")
            fs:SetTextColor(0.25, 0.9, 0.35)
        else
            local o = q.objs[j]
            fs:SetText("- " .. o[1])
            if o[2] then fs:SetTextColor(0.5, 0.5, 0.5) else fs:SetTextColor(0.88, 0.88, 0.88) end
        end
    end
    return n
end
local function Head(list)
    local xp = 0
    for _, q in ipairs(list) do xp = xp + q.xp end
    local dungeon = OnlyDungeon()
    local most = N(Call(C_QuestLog.GetMaxNumQuestsCanAccept)) or N(Call(C_QuestLog.GetMaxNumQuests))
    local t
    if dungeon then t = dungeon .. (#list > 0 and (" (" .. #list .. ")") or "")
    elseif most and most > 0 then   -- (your log: how full)
        local n = Q.inLog or #list
        t = "Quests " .. (n >= most and ("|cffff6060" .. n .. "/" .. most .. "|r") or (n .. "/" .. most))
    else t = "Quests" .. (#list > 0 and (" (" .. #list .. ")") or "") end
    if xp > 0 then t = t .. "  |cffa0a0a0·  " .. Q.Short(xp) .. " XP|r" end
    panel.head:SetText(t)
    K.SetText(panel.all, Q.All() and "Tracked" or "All")
    -- (in a dungeon, only its quests: no All – the cog at the right)
    panel.all:SetShown(not dungeon)
    panel.cog:ClearAllPoints()
    if dungeon then panel.cog:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD + 2, -5)
    else panel.cog:SetPoint("RIGHT", panel.all, "LEFT", -6, 0) end
end

function Q.Refresh()
    if not ns.db then return end   -- (db() is never nil: before the login there is nothing to draw from)
    local moving = panel and panel.moving
    local where = Q.Place()
    local away = where == "away" or (where == "dungeon" and Q.Dungeon() == "hide")   -- (hidden there)
    if Q.Arrow and arrow and arrow:IsShown() ~= Q.ArrowOn() then Q.Arrow() end   -- (in or out of a dungeon, a bg, a raid)
    if not (Q.On() or moving) or (away and not moving) then
        if panel and panel:IsShown() then
            if InCombatLockdown() then Q.later = true else panel:Hide() end
        end
        return
    end
    if not panel then
        if InCombatLockdown() then Q.later = true return end
        Build()
    end
    local list, loose = Q.Collect()
    Q.list = list
    local sig = Sig(list, loose)
    if InCombatLockdown() then
        if sig ~= Q.sig then Q.later = true end
        -- (the words of those still the same shape)
        for _, r in ipairs(rows) do
            local q = r:IsShown() and r.q
            if q then
                for _, nq in ipairs(list) do
                    if nq.id == q.id and Shape(nq) == r.n and (nq.item and nq.item.id) == (q.item and q.item.id) then Words(r, nq) end
                end
            end
        end
        local fresh = {}
        for _, it in ipairs(loose) do fresh[it.id] = it end
        for _, q in ipairs(list) do if q.item then fresh[q.item.id] = q.item end end
        for _, b in ipairs(btns) do
            if b:IsShown() and b.item then
                local it = fresh[b.item.id]
                if it then   -- (a charge used, one more looted)
                    local n = it.count or ItemCount(it.id)
                    b.count:SetText(n and n > 1 and tostring(n) or "")
                end
                ItemCd(b)
            end
        end
        return
    end
    Q.later, Q.sig = nil, sig
    local every = Q.All() and not OnlyDungeon()
    local anyItem = false   -- (a quest with an item: the quests make room for it at their left; the row of loose ones doesn't)
    for _, q in ipairs(list) do if q.item then anyItem = true end end
    Head(list)
    local y = -TOP - 4
    local nb, nz = 0, 0
    -- the items no quest names: a row of their own
    panel.loose:SetShown(#loose > 0)
    if #loose > 0 then
        panel.loose:ClearAllPoints()
        panel.loose:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y)
        y = y - 15
        local per = math.max(1, math.floor((Q.W - 2 * PAD + BGAP) / (Q.BTN + BGAP)))
        for k, it in ipairs(loose) do
            nb = nb + 1
            local b = ItemButton(nb)
            b:SetAttribute("item", "item:" .. it.id)
            PaintItem(b, it)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + ((k - 1) % per) * (Q.BTN + BGAP), y - math.floor((k - 1) / per) * (Q.BTN + BGAP))
            b:Show()
        end
        y = y - math.ceil(#loose / per) * (Q.BTN + BGAP) - GAP + BGAP
    end
    local x = anyItem and (PAD + Q.BTN + 6) or PAD
    local tw = Q.W - x - PAD
    -- each quest's words, and how tall it is
    local hs = {}
    for i, q in ipairs(list) do
        local r = Row(i)
        local n = Words(r, q)
        r.n = n
        local indent = q.pinned and 15 or 0
        r.pin:SetShown(q.pinned == true)
        r.title:ClearAllPoints()
        r.title:SetPoint("TOPLEFT", r, "TOPLEFT", indent, 0)
        r.title:SetWidth(tw - (q.xp > 0 and XP_W or 0) - indent)
        local h = Height(r.title, 12)
        for j = 1, n do
            local fs = r.lines[j]
            fs:SetWidth(tw - 6)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", r, "TOPLEFT", 6, -h)
            fs:Show()
            h = h + Height(fs, 11)
        end
        for j = n + 1, #r.lines do r.lines[j]:Hide() end
        r.h = h
        hs[i] = q.item and math.max(h, Q.BTN) or h
    end
    -- (every quest: its zone's name over the first of each – and over the first one shown)
    local function ZoneOver(i, first)
        if list[i].pinned then return false end   -- (the one you follow, at the top: its arrow, not its zone)
        return every and list[i].zone and (i == first or list[i].zone ~= list[i - 1].zone)
    end
    -- as many as fit on your screen from the first one shown, a line kept for those above and those below
    local full = Q.Room()
    local room = full - PAD + GAP + y
    local pin = (list[1] and list[1].pinned) and 1 or 0   -- (the one you follow: at the top, never scrolled away)
    local pinH = pin == 1 and ((ZoneOver(1, 1) and 16 or 0) + hs[1] + GAP) or 0
    Q.pin = pin
    local function Last(first)
        local used, last = pinH + (first > pin + 1 and MORE_H or 0), first - 1
        local cap = Q.MaxShown()
        for i = first, #list do
            local need = (ZoneOver(i, first) and 16 or 0) + hs[i] + GAP
            if cap > 0 and i - first >= cap then break end
            if i > first and used + need + (i < #list and MORE_H or 0) > room then break end
            used, last = used + need, i
        end
        return last
    end
    local first = math.max(pin + 1, math.min(Q.first or 1, #list))
    local last = Last(first)
    while first > pin + 1 and last == #list and Last(first - 1) == #list do first = first - 1 end   -- (room for more above)
    last = Last(first)
    Q.first, Q.last = first, last
    local function Place(i, top)
        local q = list[i]
        -- every quest: each zone's name over its quests
        if ZoneOver(i, top) then
            nz = nz + 1
            local fs = Zone(nz)
            fs:SetText(q.zone)
            fs:SetWidth(Q.W - 2 * PAD)
            fs:ClearAllPoints()
            fs:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y)
            fs:Show()
            y = y - 16
        end
        local r = rows[i]
        local h = r.h
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
        r:SetSize(tw, h)
        r:Show()
        if q.item then
            nb = nb + 1
            local b = ItemButton(nb)
            b:SetAttribute("item", "item:" .. q.item.id)
            PaintItem(b, q.item)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y)
            b:Show()
            h = math.max(h, Q.BTN)
        end
        r.top, r.blockH = y, h
        y = y - h - GAP
    end
    if pin == 1 then Place(1, 1) end
    panel.up:SetShown(first > pin + 1)
    if first > pin + 1 then
        panel.up.text:SetText((first - pin - 1) .. " above")
        panel.up:ClearAllPoints()
        panel.up:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, y + 2)
        panel.up:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -2, y + 2)
        y = y - MORE_H
    end
    for i = first, last do Place(i, first) end
    for i = 1, #rows do
        if i > #list then rows[i]:Hide(); rows[i].q = nil
        elseif i > pin and (i < first or i > last) then rows[i]:Hide() end
    end
    -- those below: how many, and how many of them are ready to hand in
    local below = #list - last
    panel.down:SetShown(below > 0)
    if below > 0 then
        local ready = 0
        for i = last + 1, #list do if list[i].done then ready = ready + 1 end end
        panel.down.text:SetText(below .. (below == 1 and " more quest" or " more quests")
            .. (ready > 0 and ("  |cff40e060· " .. ready .. " ready|r") or ""))
        panel.down:ClearAllPoints()
        panel.down:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, y + GAP - 3)
        panel.down:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -2, y + GAP - 3)
        y = y - MORE_H + GAP - 3
    end
    panel:EnableMouseWheel(moving or first > pin + 1 or below > 0)   -- (the wheel: the next ones – not the camera's otherwise)
    for i = nb + 1, #btns do btns[i]:Hide(); btns[i].item = nil; btns[i]:SetAttribute("item", nil) end
    for i = nz + 1, #zones do zones[i]:Hide() end
    -- none: hidden – but in Unlock bars, or with every quest asked for, a line to see it by
    local none = #list == 0 and #loose == 0
    local say = none and (moving or every)
    panel.empty:SetShown(say)
    if say then
        panel.empty:SetText(every and "Your quest log is empty." or "The quests you track show here, with their items to click.")
        panel.empty:ClearAllPoints()
        panel.empty:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y)
        panel.empty:SetWidth(Q.W - 2 * PAD)
        y = y - Height(panel.empty, 11) - GAP
    end
    panel:SetSize(Q.W, math.max(TOP + 16, -y + PAD - GAP))
    panel:SetShown(moving or every or not none)
    if Q.Mark then Q.Mark() end
    -- (its place not known yet, the first time: once more when it is)
    if full == math.huge and panel:IsShown() and not Q.measured then Q.measured = true; Q.Soon() end
end

-- the bars it stays above: the game's action bars, WatchX's gear bar, gear sets, trinkets you wear, racials, health &
-- power, cast bar and rebuff icons
Q.BARS = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
    "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar", "BagsBar", "MicroMenuContainer",
    "WatchXGearBar", "WatchXGearSetBar", "WatchXGearTrinkets", "WatchXGearRacials", "WatchXResources", "WatchXDruidMana",
    "WatchXCastBar", "WatchXRebuff" }
for i = 2, 8 do Q.BARS[#Q.BARS + 1] = "WatchXRebuffGroup" .. i end   -- (Rebuff icons in groups of their own)
-- the highest top of a bar shown under it, in its own measure (nil: none)
function Q.Floor()
    local top, left, right = panel:GetTop(), panel:GetLeft(), panel:GetRight()
    local ps = panel:GetEffectiveScale() or 1
    if not (top and left and right) then return nil end
    local floor
    for _, name in ipairs(Q.BARS) do
        local f = _G[name]
        if type(f) == "table" and f.IsVisible and f:IsVisible() and f ~= panel then
            local k = (f:GetEffectiveScale() or 1) / ps
            local ft, fl, fr = f:GetTop(), f:GetLeft(), f:GetRight()
            if ft and fl and fr then
                ft, fl, fr = ft * k, fl * k, fr * k
                -- (under its top, and side by side with it)
                if ft < top - 20 and fr > left and fl < right and (not floor or ft > floor) then floor = ft end
            end
        end
    end
    return floor
end
-- the most the panel may be tall: from its top down to the bars under it, or the bottom of your screen (kept by its
-- bottom: to the top from there; by its middle: as far as the nearer edge)
function Q.Room()
    if not panel then return math.huge end
    local top, bottom = panel:GetTop(), panel:GetBottom()
    if not (top and bottom) then return math.huge end
    local sh = (UIParent:GetHeight() or 768) * (UIParent:GetEffectiveScale() or 1) / (panel:GetEffectiveScale() or 1)
    local p = panel:GetPoint(1)
    p = type(p) == "string" and p or "TOP"
    local r
    if p:find("TOP") then r = top - math.max(0, Q.Floor() or 0) - 6
    elseif p:find("BOTTOM") then r = sh - bottom - 6
    else local c = (top + bottom) / 2; r = 2 * math.min(c, sh - c) - 12 end
    return math.max(TOP + 100, r)
end
-- the list moved on by d quests (not in a fight: its item buttons are the game's guarded kind)
function Q.Scroll(d)
    if not panel or InCombatLockdown() then return end
    local n = #(Q.list or {})
    if d > 0 and (Q.last or 0) >= n then return end
    if d < 0 and (Q.first or 1) <= (Q.pin or 0) + 1 then return end
    Q.first = math.max((Q.pin or 0) + 1, math.min(n, (Q.first or 1) + d))
    Q.Refresh()
end
function Q.Page(dir) Q.Scroll(dir * math.max(1, (Q.last or 1) - (Q.first or 1))) end

-- once for a burst of news (the quest log tells a lot of them)
local pending
function Q.Soon()
    if pending then return end
    pending = true
    local function go() pending = nil; ns.Safe("quests on screen", Q.Refresh) end
    if C_Timer then C_Timer.After(0.2, go) else go() end
end
function ns.RefreshQuestList() Q.Refresh() end
function Q.Set(v)
    db().questList = v and true or false
    Q.Refresh()
    if Q.Arrow then Q.Arrow() end
end

-- ---------------------------------------------------------------- the arrow to a quest
function Q.ArrowOn() return Q.On() and db().questArrow ~= false and not Q.Place() end   -- (none in a dungeon, a bg, a raid)
Q.NEAR = 12   -- yards: there
Q.NEAR_CORPSE = 30   -- …at your corpse: close enough to come back to life
local arrowLabel
local aim = {}   -- the quest it points to: id, title, its place in the world (continent, north, west)
Q.aim = aim      -- (tests)
-- a place on a map in the world's yards: its continent, how far north, how far west (the game's own way round)
local function World(m, x, y)
    if not (m and x and y and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local c, pos = Call(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(x, y))
    if type(pos) ~= "table" then return nil end
    local n, w = N(pos.x), N(pos.y)
    if not (N(c) and n and w) then return nil end
    return N(c), n, w
end
local you = {}   -- (where you are in the world, kept for a moment: see You)
-- you: your map and where on it (nil: in a dungeon – the game tells no place there)
local function Here()
    local m = C_Map and N(Call(C_Map.GetBestMapForUnit, "player"))
    if not m then return nil end
    local p = Call(C_Map.GetPlayerMapPosition, m, "player")
    if type(p) ~= "table" then return nil end
    local x, y
    if p.GetXY then x, y = Call(p.GetXY, p) else x, y = p.x, p.y end
    x, y = N(x), N(y)
    if not (x and y) or (x == 0 and y == 0) then return nil end
    return m, x, y
end
-- a quest's place: its mark on your map (where to go – or who to take it to, once done), else the game's next step
-- toward it (the way to another zone)
-- the continent your map is on (a city's, a zone's: up through their parents)
local function Continent(m)
    local cont = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
    for _ = 1, 6 do
        local info = m and C_Map and Call(C_Map.GetMapInfo, m)
        if type(info) ~= "table" then return nil end
        if N(info.mapType) == cont then return m end
        m = N(info.parentMapID)
        if not m or m == 0 then return nil end
    end
end
-- a quest's mark on one map (the quests on each map asked once a look: cache)
local function OnMap(id, m, cache)
    if not m then return nil end
    local list = cache and cache[m]
    if list == nil then
        list = Call(C_QuestLog.GetQuestsOnMap, m)
        list = type(list) == "table" and list or false
        if cache then cache[m] = list end
    end
    for _, p in ipairs(list or {}) do
        if type(p) == "table" and N(p.questID) == id and N(p.x) and N(p.y) then return m, N(p.x), N(p.y) end
    end
end
-- a quest's place: its mark on your map – or on its own zone's map, or on your continent's (from a city to the zone
-- next door) – where to go, or who to take it to once it's done; else the game's next step toward it
local function Spot(id, m, cache)
    local sm, sx, sy = OnMap(id, m, cache)
    if sm then return sm, sx, sy end
    local qm = GetQuestUiMapID and N(Call(GetQuestUiMapID, id))
    if qm and qm ~= 0 and qm ~= m then
        sm, sx, sy = OnMap(id, qm, cache)
        if sm then return sm, sx, sy end
    end
    local cm
    if cache then
        if cache.continent == nil then cache.continent = Continent(m) or false end
        cm = cache.continent or nil
    else cm = Continent(m) end
    if cm and cm ~= m then
        sm, sx, sy = OnMap(id, cm, cache)
        if sm then return sm, sx, sy end
    end
    local wx, wy = Call(C_QuestLog.GetNextWaypointForMap, id, m)
    if N(wx) and N(wy) then return m, N(wx), N(wy) end
    local wm, wx2, wy2 = Call(C_QuestLog.GetNextWaypoint, id)
    if N(wm) and N(wx2) and N(wy2) then return N(wm), N(wx2), N(wy2) end
end
local function QuestTitle(id)
    for _, q in ipairs(Q.list or {}) do if q.id == id then return q.title end end
    local t = Plain(Call(C_QuestLog.GetTitleForQuestID, id))
    return type(t) == "string" and t or "?"
end
-- dead: "dead" on your body (not released), "ghost" once released
function Q.Dead()
    if UnitIsGhost and Plain(UnitIsGhost("player")) == true then return "ghost" end
    if UnitIsDeadOrGhost and Plain(UnitIsDeadOrGhost("player")) == true then return "dead" end
end
-- your corpse: the game's own mark for it on your map, else where you were when you died
function Q.Corpse(m)
    local p = C_DeathInfo and C_DeathInfo.GetCorpseMapPosition and Call(C_DeathInfo.GetCorpseMapPosition, m)
    if type(p) == "table" then
        local x, y
        if p.GetXY then x, y = Call(p.GetXY, p) else x, y = p.x, p.y end
        x, y = N(x), N(y)
        if x and y and not (x == 0 and y == 0) then
            local c, n, w = World(m, x, y)
            if c then return c, n, w end
        end
    end
    if Q.died then return Q.died.c, Q.died.n, Q.died.w end
end
-- (as you die: where)
function Q.Died()
    local c, n, w = World(Here())
    Q.died = c and { c = c, n = n, w = w } or nil
end
-- which quest: the one you follow (clicked, or the game's own "followed" one) – none followed: none (no arrow) –
-- a ghost: your corpse
function Q.Aim()
    aim.id, aim.corpse = nil, nil
    local m, x, y = Here()
    local c, n, w = World(m, x, y)
    you.t, you.c, you.n, you.w = GetTime(), c, n, w
    if not (Q.ArrowOn() and c) then if Q.Mark then Q.Mark() end return end
    local dead = Q.Dead()
    if dead then
        local cc, cn, cw = Q.Corpse(m)
        if dead == "ghost" and cc and cc == c then
            aim.id, aim.corpse, aim.c, aim.n, aim.w, aim.title = -1, true, cc, cn, cw, "Your corpse"
        end
        Q.Mark()
        return
    end
    Q.died = nil
    local picked = C_SuperTrack and N(Call(C_SuperTrack.GetSuperTrackedQuestID))
    if picked == 0 then picked = nil end
    Q.picked = picked
    if not picked then if Q.Mark then Q.Mark() end return end   -- (none followed: no arrow)
    -- (its mark the game doesn't tell – another continent: no arrow, though it's still marked on the panel)
    aim.id, aim.c, aim.title = picked, nil, QuestTitle(picked)
    local tc, tn, tw = World(Spot(picked, m, {}))
    if tc and tc == c then aim.c, aim.n, aim.w = tc, tn, tw end
    if Q.Mark then Q.Mark() end
end
function Q.Point(id)
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, id) end
    Q.picked = id
    Q.Arrow()   -- (aims, and draws)
    Q.Soon()   -- (the one you follow: at the top)
end
function Q.Unfollow()
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, 0) end
    Q.picked = nil
    Q.Arrow()
    Q.Soon()
end
-- the quest it points to, marked on the panel
function Q.Mark()
    if not panel then return end
    local hit
    if Q.ArrowOn() and aim.id and not panel.moving then
        for _, r in ipairs(rows) do if r:IsShown() and r.q and r.q.id == aim.id and r.top then hit = r break end end
    end
    panel.mark:SetShown(hit ~= nil)
    panel.markBar:SetShown(hit ~= nil)
    if not hit then return end
    panel.mark:ClearAllPoints()
    panel.mark:SetPoint("TOPLEFT", panel, "TOPLEFT", 2, hit.top + 3)
    panel.mark:SetSize(Q.W - 4, hit.blockH + 6)
end
-- the way to it from where you stand, as you face: its turn (0: straight ahead, more: to the left) and yards
-- where you are in the world: asked a dozen times a second (three calls and three small tables to the game), your facing
-- every frame – smooth as you turn, and next to nothing to draw
local function You()
    local now = GetTime()
    if not you.t or now - you.t >= 0.08 or now < you.t then
        you.t = now
        you.c, you.n, you.w = World(Here())
    end
    return you.c, you.n, you.w
end
function Q.Way()
    if not (aim.id and aim.c) then return nil end
    local c, n, w = You()
    local f = N(Call(GetPlayerFacing))
    if not (c and f) or c ~= aim.c then return nil end
    local dn, dw = aim.n - n, aim.w - w
    return math.atan2(dw, dn) - f, math.sqrt(dn * dn + dw * dw)
end
local function Yards(d)
    if d >= 1000 then return ("%.1fk yd"):format(d / 1000) end
    return math.floor(d + 0.5) .. " yd"
end
-- what's drawn, kept: the game told again only what changed (fifty times a second, mostly nothing)
local function Fresh(self) self.on, self.look, self.who, self.yd = nil, nil, nil, nil end
local function Draw(self)
    if self.moving then return end
    local turn, d = Q.Way()
    local on = aim.id ~= nil and turn ~= nil   -- (no mark on your map for it: no arrow – it's still marked on the panel)
    if self.on ~= on then
        self.on = on
        self.body:SetShown(on)
        self:EnableMouse(on)
    end
    if not on then return end
    self.tex:SetRotation(turn)
    local near = d <= (aim.corpse and Q.NEAR_CORPSE or Q.NEAR)
    local look = near and "near" or aim.corpse and "corpse" or "quest"
    if self.look ~= look then
        self.look = look
        if near then self.tex:SetVertexColor(0.25, 0.9, 0.35)
        elseif aim.corpse then self.tex:SetVertexColor(0.65, 0.85, 1)
        else self.tex:SetVertexColor(1, 0.82, 0) end
    end
    local who = (aim.corpse and "c:" or "q:") .. (aim.title or "")
    if self.who ~= who then
        self.who = who
        self.name:SetText(aim.title or "")
        if aim.corpse then self.name:SetTextColor(0.65, 0.85, 1) else self.name:SetTextColor(1, 0.82, 0) end
    end
    -- (the yards, a new string only when the number shown changes)
    local yd = near and -1 or d >= 1000 and 100000 + math.floor(d / 100 + 0.5) or math.floor(d + 0.5)
    if self.yd ~= yd then
        self.yd = yd
        self.dist:SetText(near and "|cff40e060You're there|r" or Yards(d))
    end
end
local function BuildArrow()
    K = K or ns.Kit
    arrow = CreateFrame("Frame", "WatchXQuestArrow", UIParent)
    arrow:SetSize(120, 92)
    arrow:SetFrameStrata("MEDIUM")
    arrow:SetClampedToScreen(true)
    arrow:SetMovable(true)
    K.LoadPoint(arrow, "questArrowPoint", { "TOP", "TOP", 0, -150 })
    arrow.body = CreateFrame("Frame", nil, arrow)
    arrow.body:SetAllPoints(arrow)
    arrow.tex = arrow.body:CreateTexture(nil, "ARTWORK")
    arrow.tex:SetSize(56, 56)
    arrow.tex:SetPoint("TOP", arrow, "TOP", 0, 0)
    arrow.tex:SetTexture("Interface\\AddOns\\WatchX\\Media\\Icons\\arrow")   -- (Media/make_arrow.py)
    arrow.name = Fs(arrow.body, "semibold", 12)
    arrow.name:SetPoint("TOP", arrow.tex, "BOTTOM", 0, -2)
    arrow.name:SetWidth(220)
    arrow.name:SetWordWrap(false)
    arrow.name:SetJustifyH("CENTER")
    arrow.name:SetTextColor(1, 0.82, 0)
    if arrow.name.SetShadowOffset then arrow.name:SetShadowColor(0, 0, 0, 1); arrow.name:SetShadowOffset(1, -1) end
    arrow.dist = Fs(arrow.body, "semibold", 13)
    arrow.dist:SetPoint("TOP", arrow.name, "BOTTOM", 0, -1)
    arrow.dist:SetJustifyH("CENTER")
    if arrow.dist.SetShadowOffset then arrow.dist:SetShadowColor(0, 0, 0, 1); arrow.dist:SetShadowOffset(1, -1) end
    arrow:RegisterForDrag("LeftButton")
    arrow:SetScript("OnDragStart", function(self)
        if Q.Locked() and not self.moving then return end   -- (locked with the panel)
        self.dragging = true
        self:StartMoving()
    end)
    arrow:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.IsMoving and ns.IsMoving() and ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "questArrowPoint")
    end)
    arrow:SetScript("OnMouseDown", function(self, btn)
        if btn ~= "RightButton" then return end
        local x, y = GetCursorPosition()
        self.down = { GetTime(), x, y }
    end)
    arrow:SetScript("OnMouseUp", function(self, btn)
        if btn ~= "RightButton" or self.moving or aim.corpse then return end
        -- (a click: short, the cursor still – held and dragged, it was the camera you turned)
        local d = self.down
        self.down = nil
        local x, y = GetCursorPosition()
        if not d or GetTime() - d[1] > 0.4 or math.abs((x or 0) - (d[2] or 0)) + math.abs((y or 0) - (d[3] or 0)) > 8 then return end
        Q.Unfollow()   -- (not followed any more: no arrow)
    end)
    arrow:SetScript("OnEnter", function(self)
        if self.moving then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        if aim.corpse then
            GameTooltip:SetText("Your corpse", 0.65, 0.85, 1)
            GameTooltip:AddLine("Run back to it to come back to life. Then the arrow points to your quest again.", 1, 1, 1, true)
            GameTooltip:Show()
            return
        end
        GameTooltip:SetText(aim.title or "Quest arrow", 1, 0.82, 0)
        GameTooltip:AddLine("Click a quest on the panel to point here to it", 1, 1, 1, true)
        GameTooltip:AddLine((Q.Locked() and "Locked with the panel" or "Drag: move it") .. " · Right-click: stop following it", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    arrow:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if ns.MoveHover then ns.MoveHover(arrow) end
    -- turned fifty times a second (smooth as you turn); which quest: once a second
    arrow:SetScript("OnUpdate", function(self, el)
        self.t, self.aimT = (self.t or 0) + el, (self.aimT or 0) + el
        if self.t < 0.02 then return end
        self.t = 0
        if self.aimT >= 1 then self.aimT = 0; ns.Safe("quest arrow", Q.Aim) end
        Draw(self)
    end)
    arrow:Hide()
end
-- shown while it's on (its arrow drawn only when it knows the way)
function Q.Arrow()
    local want = Q.ArrowOn()
    if not want then
        aim.id = nil
        if arrow then arrow:Hide() end
        Q.Mark()
        return
    end
    if not arrow then BuildArrow() end
    arrow:Show()
    Q.Aim()
    Draw(arrow)
end
function Q.SetDungeon(v)
    db().questDungeon = v
    Q.first = 1
    Q.Refresh()
    Q.Arrow()
end
function Q.SetArrow(v)
    db().questArrow = v and true or false
    Q.Arrow()
end
local function ArrowMove(on)
    if on then
        if not Q.ArrowOn() then return end
        if not arrow then BuildArrow() end
        arrow.moving = true
        Fresh(arrow)
        arrow:Show()
        arrow.body:Show()
        arrow.tex:SetRotation(0)
        arrow.tex:SetVertexColor(1, 0.82, 0)
        arrow.name:SetText("Quest arrow")
        arrow.dist:SetText("120 yd")
        arrow:EnableMouse(true)
        arrowLabel = arrowLabel or K.MakeLabel("WatchXQuestArrowLabel")
        arrowLabel:Set(arrow, "|cffffd100Quest arrow|r · drag to move")
    elseif arrow then
        if arrow.dragging then arrow.dragging = nil; arrow:StopMovingOrSizing() end
        arrow.moving = nil
        Fresh(arrow)
        if arrowLabel then arrowLabel:Hide() end
        Q.Arrow()
    end
end

function ns.QuestListMove(on)
    ArrowMove(on)
    if on then
        if not Q.On() then return end
        if not panel then Build() end
        panel.moving = true
        Q.Refresh()
        panel:EnableMouse(true)
        panel:EnableMouseWheel(true)
        label = label or K.MakeLabel("WatchXQuestListLabel")
        label:Set(panel, Title())
    elseif panel then
        if panel.dragging then panel.dragging = nil; panel:StopMovingOrSizing() end
        panel.moving = nil
        panel:EnableMouse(false)
        panel:EnableMouseWheel(false)
        if label then label:Hide() end
        Q.Refresh()
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "QUEST_ACCEPTED", "QUEST_REMOVED",
    "QUEST_TURNED_IN", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "PLAYER_REGEN_ENABLED", "SUPER_TRACKING_CHANGED",
    "ZONE_CHANGED_NEW_AREA", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, a1, a2)
    if not (ns.db and (Q.On() or (panel and panel:IsShown()))) then return end
    -- handed in or dropped: off the panel at once, and looked at again in a second (the log can lag behind)
    if e == "QUEST_TURNED_IN" or e == "QUEST_REMOVED" then
        local id, now = N(a1), GetTime()
        if not id then Q.Soon() return end
        if Q.gone[id] and now - Q.gone[id] < 5 then return end   -- (both come for one hand-in: once)
        Q.gone[id] = now
        local shown = false
        for _, q in ipairs(Q.list or {}) do if q.id == id then shown = true break end end
        if shown then ns.Safe("quests on screen", Q.Refresh) else Q.Soon() end   -- (a bonus objective left: not on it)
        if C_Timer then C_Timer.After(1, Q.Soon) end
        return
    end
    if e == "BAG_UPDATE_DELAYED" then Q.bags, Q.bagsChangedAt = nil, GetTime() end   -- (looked through again: see Q.Bags)
    if e == "QUEST_ACCEPTED" then   -- (taken again – a repeatable one: back on)
        for _, v in ipairs({ N(a1), N(a2) }) do Q.gone[v] = nil end
        -- an item that comes with it is its own (see Q.Bags). A bag change not looked at yet: just now (a second or
        -- two), the quest's item; older, something else – looked at first, so only what comes now counts
        local now = GetTime()
        local changed = Q.bagsChangedAt
        if changed and (not Q.bagsAt or changed > Q.bagsAt) and now - changed > 2 then
            Q.accepted, Q.bags = nil, nil   -- (not the quest taken before this one's either)
            Q.Bags()
        end
        Q.accepted = { id = N(a2) or N(a1), t = now }
    end
    if e == "BAG_UPDATE_COOLDOWN" then   -- (most casts: only the buttons you can see)
        if panel and panel:IsVisible() then for _, b in ipairs(btns) do if b:IsShown() then ItemCd(b) end end end
        return
    end
    -- dying: where; released, alive again: the arrow to your corpse, then to your quest
    if e == "PLAYER_DEAD" or e == "PLAYER_ALIVE" or e == "PLAYER_UNGHOST" then
        if e == "PLAYER_DEAD" then ns.Safe("quest arrow", Q.Died) end
        ns.Safe("quest arrow", Q.Arrow)
        return
    end
    if e == "SUPER_TRACKING_CHANGED" or e == "ZONE_CHANGED_NEW_AREA" or e == "PLAYER_ENTERING_WORLD" then
        ns.Safe("quest arrow", Q.Arrow)
        if e == "SUPER_TRACKING_CHANGED" then Q.Soon() return end
    end
    if e == "PLAYER_REGEN_ENABLED" and not Q.later then return end
    Q.Soon()
end)
