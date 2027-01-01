-- WatchX – Liminal Passage: someone resting where you want to go, asked for a moment in their group.
-- Forever's Scroll of Liminal Passage takes you to a party member anywhere – both of you resting (an inn, a city). Pick
-- a town with an inn (or a city) and Search: the game says who's in its zone (/who – only on a click, a few seconds
-- apart; its own Who window left shut). The list shows them; Ask (or Ask the next) whispers one – your choice, one at a
-- time, nobody twice in half an hour. One you asked invites you: accepted (if you like). In their group: Passage to
-- them (the game's own item use, on them – a secure button). Thanks & leave: a thank-you whisper, out of the group –
-- by itself once you're there (the window's tick).
-- /wx liminal · the Teleports & portals menu (mages) · nothing at all until you open it.
local _, ns = ...

local L = {}
ns.Liminal = L
local W, ROWS, ROW_H = 446, 10, 18
local PASS_Y = 146 - 10 - 22   -- (the bottom row, from the window's bottom: where Passage goes)
local WHO_GAP, ASK_AGAIN = 6, 1800            -- (seconds between searches; before asking one again)
local SCROLL = "liminal passage"
-- the towns with an inn, and the cities: { town, its zone, whose (Alliance / Horde / both) }. area: what /who calls the
-- town when it isn't the town's own name; inn: the inn's own area (both: someone there is in the town)
L.TOWNS = {
    { "Stormwind", "Stormwind City", "Alliance", city = true }, { "Ironforge", "Ironforge", "Alliance", city = true },
    { "Darnassus", "Darnassus", "Alliance", city = true },
    { "Orgrimmar", "Orgrimmar", "Horde", city = true }, { "Thunder Bluff", "Thunder Bluff", "Horde", city = true },
    { "Undercity", "Undercity", "Horde", city = true },
    { "Booty Bay", "Stranglethorn Vale" }, { "Gadgetzan", "Tanaris" }, { "Ratchet", "The Barrens" },
    { "Everlook", "Winterspring" }, { "Cenarion Hold", "Silithus" }, { "Light's Hope Chapel", "Eastern Plaguelands" },
    { "Summit of Eternity", "Mount Hyjal" }, { "Powderfuse Port", "Riverglades" },
    { "Shen'dralas", "Shen'dralas" }, { "Shen'dar Village", "Zephras Isle" }, { "Valanaar", "Zephras Isle" },
    { "Goldshire", "Elwynn Forest", "Alliance" }, { "Kharanos", "Dun Morogh", "Alliance", inn = "Thunderbrew Distillery" },
    { "Dolanaar", "Teldrassil", "Alliance" }, { "Thelsamar", "Loch Modan", "Alliance", inn = "Stoutlager Inn" },
    { "Sentinel Hill", "Westfall", "Alliance" }, { "Lakeshire", "Redridge Mountains", "Alliance" },
    { "Darkshire", "Duskwood", "Alliance" }, { "Menethil Harbor", "Wetlands", "Alliance", inn = "Deepwater Tavern" },
    { "Southshore", "Hillsbrad Foothills", "Alliance" }, { "Refuge Pointe", "Arathi Highlands", "Alliance" },
    { "Aerie Peak", "The Hinterlands", "Alliance" }, { "Nethergarde Keep", "Blasted Lands", "Alliance" },
    { "Auberdine", "Darkshore", "Alliance" }, { "Astranaar", "Ashenvale", "Alliance" },
    { "Stonetalon Peak", "Stonetalon Mountains", "Alliance" }, { "Nijel's Point", "Desolace", "Alliance" },
    { "Theramore", "Dustwallow Marsh", "Alliance", area = "Theramore Isle" },
    { "Feathermoon", "Feralas", "Alliance", area = "Feathermoon Stronghold" },
    { "Talrendis Point", "Azshara", "Alliance" }, { "Elderwild", "Mount Hyjal", "Alliance" },
    { "Farholde Keep", "Riverglades", "Alliance" }, { "Dalaran", "Alterac Mountains", "Alliance" },
    { "Razor Hill", "Durotar", "Horde" }, { "Bloodhoof Village", "Mulgore", "Horde" },
    { "Brill", "Tirisfal Glades", "Horde", inn = "Gallows' End Tavern" }, { "The Sepulcher", "Silverpine Forest", "Horde" },
    { "Tarren Mill", "Hillsbrad Foothills", "Horde" }, { "Hammerfall", "Arathi Highlands", "Horde" },
    { "Revantusk Village", "The Hinterlands", "Horde" }, { "Kargath", "Badlands", "Horde" },
    { "Stonard", "Swamp of Sorrows", "Horde" }, { "Grom'gol", "Stranglethorn Vale", "Horde", area = "Grom'gol Base Camp" },
    { "The Crossroads", "The Barrens", "Horde" }, { "Camp Taurajo", "The Barrens", "Horde" },
    { "Splintertree Post", "Ashenvale", "Horde" }, { "Sun Rock Retreat", "Stonetalon Mountains", "Horde" },
    { "Shadowprey Village", "Desolace", "Horde" }, { "Freewind Post", "Thousand Needles", "Horde" },
    { "Brackenwall Village", "Dustwallow Marsh", "Horde" }, { "Camp Mojache", "Feralas", "Horde" },
    { "Valormok", "Azshara", "Horde" }, { "Elderwild", "Mount Hyjal", "Horde" }, { "Rog'mar", "Riverglades", "Horde" },
}
-- someone /who puts in this area is in the town itself (its inn, its streets) – or anywhere in a city's zone
function L.InTown(t, area)
    if not t or type(area) ~= "string" or area == "" then return false end
    if t.city then return true end
    local a = area:lower()
    return a == t[1]:lower() or (t.area ~= nil and a == t.area:lower()) or (t.inn ~= nil and a == t.inn:lower())
end
-- a zone of another town's (a /who that got someone outside it): not this one's
local function OtherZone(t, area)
    if type(area) ~= "string" or not t then return false end
    local a = area:lower()
    if a == t[2]:lower() then return false end
    for _, o in ipairs(L.TOWNS) do if o[2]:lower() == a then return true end end
    return false
end
-- the whisper: yours (Your whisper in the window), else one of these – picked at random, so it isn't the same each time
L.TEXTS = {
    "hey, you in {town}? could you give me a quick invite so I can use my liminal scroll to get there? I'll leave right after, ty!",
    "hi! mind a quick invite? I'm trying to get to {town} with a liminal passage scroll – I'll drop group right after :)",
    "hey, sorry to bother – are you in {town}? a quick inv would let me port there with my liminal scroll, I'll leave straight away. thanks!",
}
L.TEXT = L.TEXTS[1]
L.THANKS = "thanks a lot!"

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c, d, e, g, h = pcall(f, ...)
    if not ok then return nil end
    return Plain(a), Plain(b), Plain(c), Plain(d), Plain(e), Plain(g), Plain(h)
end
local function Short(n) return (tostring(n):match("^[^%-]+")) or tostring(n) end
local function Key(n) return Short(n):lower() end
local function On() local d = db() return d ~= nil and d.liminalOn ~= false end
local function Fight() return InCombatLockdown and InCombatLockdown() end
local function Say(t) if ns.Print then ns.Print(t) end end

L.found, L.asked = {}, {}        -- the last search's players; key -> { at, town, reply, name }
local win, rows, offset, whoAt, waiting, note = nil, {}, 0, -99, nil, nil
local pass                       -- the secure button: the scroll on them (not in the window: it'd lock the window in a fight)
L.target = nil                   -- { unit, name } – one you asked, in your group now
local whoToUi                    -- what the Who list was set to before (when known)

-- ---------------------------------------------------------------- where to
function L.Side()
    local f = Call(UnitFactionGroup, "player")
    return f == "Horde" and "Horde" or "Alliance"
end
-- yours and both sides' (cities first, then the neutral towns, then your side's)
function L.Towns()
    local side, out = L.Side(), {}
    for _, t in ipairs(L.TOWNS) do if t.city and t[3] == side then out[#out + 1] = t end end
    for _, t in ipairs(L.TOWNS) do if not t[3] then out[#out + 1] = t end end
    for _, t in ipairs(L.TOWNS) do if t[3] == side and not t.city then out[#out + 1] = t end end
    return out
end
function L.Dest()
    local want = db() and db().liminalDest
    for _, t in ipairs(L.TOWNS) do if t[1] == want then return t end end
end
function L.SetDest(town)
    db().liminalDest = town
    wipe(L.found)
    note = nil
    L.Paint()
end

-- your scroll: { id, icon, name, count } or nil (the ports menu finds it by its name in your bags)
function L.Scroll() return ns.PortScroll and ns.PortScroll() or nil end
function L.Resting() return Call(IsResting) == true end

-- ---------------------------------------------------------------- the search: /who in its zone
local function Restore()
    if L.unhooked then   -- (a moment later: the answer that's going round now not to them as well)
        local muted = L.unhooked
        L.unhooked, L.toRestore = nil, muted
        C_Timer.After(1, function()
            if L.toRestore ~= muted then return end   -- (searched again meanwhile: that search has them now)
            L.toRestore = nil
            for _, f in ipairs(muted) do if f.RegisterEvent then pcall(f.RegisterEvent, f, "WHO_LIST_UPDATE") end end
        end)
    end
    -- (never set by anyone since you logged in: the game's own, off)
    if C_FriendList and C_FriendList.SetWhoToUi then
        L.setting = true; pcall(C_FriendList.SetWhoToUi, whoToUi or false); L.setting = nil
    end
end
if C_FriendList and C_FriendList.SetWhoToUi and hooksecurefunc then   -- (yours or another addon's choice: put back after)
    pcall(hooksecurefunc, C_FriendList, "SetWhoToUi", function(v) if not L.setting then whoToUi = v end end)
end
function L.WaitLeft() return math.max(0, math.ceil(WHO_GAP - (GetTime() - whoAt))) end
-- on a click only (the game allows /who on one): true when asked
function L.Search()
    local t = L.Dest()
    if not t then note = "|cffff8040Pick a town first.|r" L.Paint() return false end
    if waiting and GetTime() - whoAt < 8 then return false end
    if L.WaitLeft() > 0 then note = "A search every few seconds – again in " .. L.WaitLeft() .. " s." L.Paint() return false end
    local FL = C_FriendList
    local send = (FL and FL.SendWho) or SendWho
    if type(send) ~= "function" then note = "|cffff8040This game has no /who for addons.|r" L.Paint() return false end
    whoAt, waiting = GetTime(), t   -- (waiting: the town searched for)
    -- its answer to us only: the game's Who window not opened by it, nothing in the chat
    -- (the game's Who windows: the friends list's, and the group finder's own Who list – it opens itself on an answer)
    local muted = L.unhooked or L.toRestore or {}   -- (the ones still to be put back from the last: kept, put back after this)
    L.toRestore = nil
    for _, f in ipairs({ FriendsFrame or false, WhoFrame or false, LFGWhoListFrame or false }) do
        if f and f.UnregisterEvent and f.IsEventRegistered and f:IsEventRegistered("WHO_LIST_UPDATE") then
            pcall(f.UnregisterEvent, f, "WHO_LIST_UPDATE")
            muted[#muted + 1] = f
        end
    end
    L.unhooked = muted
    if FL and FL.SetWhoToUi then L.setting = true; pcall(FL.SetWhoToUi, true); L.setting = nil end
    local ok = pcall(send, ('z-"%s"'):format(t[2]))
    if not ok then waiting = nil; Restore(); note = "|cffff8040The game refused the search.|r" L.Paint() return false end
    note = "Searching " .. t[2] .. " …"
    L.Paint()
    C_Timer.After(8, function()
        if waiting and GetTime() - whoAt >= 7.9 then waiting = nil; Restore(); note = "No answer from the game – Search again."; L.Paint() end
    end)
    return true
end
-- the game's answer: the ones in that zone (not you, not one on your Avoid list)
function L.Results()
    if not waiting then return end
    local t = waiting
    waiting = nil
    if L.Dest() ~= t then Restore() return end   -- (another town picked meanwhile: not that zone's players for it)
    local FL = C_FriendList
    local n = tonumber((Call(FL and FL.GetNumWhoResults or GetNumWhoResults))) or 0
    wipe(L.found)
    for i = 1, math.min(n, 50) do
        local name, guild, lvl, cls, area
        local info = FL and FL.GetWhoInfo and Call(FL.GetWhoInfo, i)
        if type(info) == "table" then
            name, guild, lvl, cls, area = Plain(info.fullName), Plain(info.fullGuildName), Plain(info.level), Plain(info.filename), Plain(info.area)
        elseif GetWhoInfo then
            local a, b, c, _, _, f, g = Call(GetWhoInfo, i)
            name, guild, lvl, area, cls = a, b, c, f, g
        end
        if type(name) == "string" and name ~= "" and not (ns.IsMe and ns.IsMe(name))
                and not (ns.Avoided and ns.Avoided(name))
                and not OtherZone(t, area) then
            L.found[#L.found + 1] = { name = name, guild = type(guild) == "string" and guild ~= "" and guild or nil,
                lvl = tonumber(lvl), cls = type(cls) == "string" and cls or nil,
                area = type(area) == "string" and area ~= "" and area or nil, inTown = L.InTown(t, area) }
        end
    end
    -- the ones in the town itself first (most likely resting there), then by name
    table.sort(L.found, function(a, b)
        if a.inTown ~= b.inTown then return a.inTown end
        return a.name:lower() < b.name:lower()
    end)
    Restore()
    offset = 0
    note = #L.found > 0 and (L.found[1].inTown and not (t and t.city) and ("The ones in " .. t[1] .. " are at the top – ask them first.")
            or "Ask one of them – they invite you, and you're there with the scroll.")
        or ("No one in " .. (t and t[2] or "that zone") .. " just now. Another town, or Search again in a while.")
    L.Paint()
end

-- ---------------------------------------------------------------- asking
function L.Text()
    local t = L.Dest()
    local s = db() and db().liminalText
    if type(s) ~= "string" or s:gsub("%s", "") == "" then s = L.TEXTS[math.random(#L.TEXTS)] end
    return (s:gsub("{town}", t and t[1] or "your town"))
end
function L.Asked(name)
    local a = L.asked[Key(name)]
    return a and time() - a.at < ASK_AGAIN and a or nil
end
-- the ones asked over half an hour ago let go (not asked any more): true while one's left
function L.PruneAsked()
    local now = time()
    for k, a in pairs(L.asked) do if now - (a.at or 0) >= ASK_AGAIN then L.asked[k] = nil end end
    return next(L.asked) ~= nil
end
local function Whisper(text, to)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    return send ~= nil and (pcall(send, text, "WHISPER", nil, to)) or false
end
function L.Ask(e)
    if not (e and e.name) or L.Asked(e.name) then return false end
    local text = L.Text()
    if not Whisper(text, e.name) then note = "|cffff8040The whisper to " .. Short(e.name) .. " didn't go.|r" L.Paint() return false end
    local t = L.Dest()
    L.asked[Key(e.name)] = { at = time(), town = t and t[1], name = e.name }
    L.Said(e.name, text, true)
    note = "Asked " .. Short(e.name) .. " – an invite from them is " .. (db().liminalAccept ~= false and "accepted." or "yours to accept.")
    L.Paint()
    return true
end
-- the next one not asked yet (a click each – never all at once)
function L.AskNext()
    for _, e in ipairs(L.found) do
        if not L.Asked(e.name) then return L.Ask(e) end
    end
    note = #L.found > 0 and "Everyone found is asked – Search again for more." or "Search first."
    L.Paint()
    return false
end
-- a whisper back from one you asked: shown on their line
-- the talk with each one you asked: { me (yours), text, t }, newest last – the bubbles in the window's chat
L.chat = {}
function L.Said(name, text, me)
    if type(name) ~= "string" or type(text) ~= "string" then return end
    local k = Key(name)
    local list = L.chat[k] or {}
    L.chat[k] = list
    text = text:gsub("|", ""):sub(1, 240)
    local last = list[#list]
    if not (last and last.text == text and (last.me or false) == (me or false) and time() - last.t < 10) then   -- (once)
        list[#list + 1] = { me = me or nil, text = text, t = time() }
        while #list > 20 do table.remove(list, 1) end
    end
    L.chatWith = name
    if L.PaintChat then L.PaintChat() end
end
function L.Heard(text, from)
    text, from = Plain(text), Plain(from)
    if type(text) ~= "string" or type(from) ~= "string" then return end
    local a = L.Asked(from)
    if not a then return end
    a.reply = text:gsub("|", ""):sub(1, 90)
    L.Said(a.name or from, text, false)
    L.Paint()
end
-- a whisper you wrote yourself (in the chat, or the window's) to one in the list: asked, as with Ask – their line
-- says so, and it's in your talk with them
function L.Wrote(to, text)
    to, text = Plain(to), Plain(text)
    if type(to) ~= "string" or to == "" then return end
    local a = L.Asked(to)
    if a then
        if type(text) == "string" then L.Said(a.name or to, text, true) end
        return
    end
    for _, e in ipairs(L.found) do
        if Key(e.name) == Key(to) then
            local t = L.Dest()
            L.asked[Key(e.name)] = { at = time(), town = t and t[1], name = e.name }
            if type(text) == "string" then L.Said(e.name, text, true) end
            L.Paint()
            return true
        end
    end
end
-- one you asked invites you: accepted (Settings: the window's tick)
function L.Invited(from)
    from = Plain(from)
    local a = type(from) == "string" and L.Asked(from)
    -- (thanked and out of their group: done with – a later invite of theirs is yours to accept)
    if not a or a.done or db().liminalAccept == false then return false end
    local accept = AcceptGroup or (C_PartyInfo and C_PartyInfo.AcceptInvite)
    if type(accept) ~= "function" or not pcall(accept) then return false end
    if StaticPopup_Hide then pcall(StaticPopup_Hide, "PARTY_INVITE") end
    note = "Invite from " .. Short(from) .. " accepted."
    L.Paint()
    return true
end

-- ---------------------------------------------------------------- in their group: the scroll on them
-- one you asked, by any name the game gives them: "Ivoka" in your group may be "Ivoka Soul" in /who (Forever's names)
local function First(n) return (Key(n):match("^%S+")) end
function L.AskedAs(...)
    for i = 1, select("#", ...) do
        local nm = select(i, ...)
        if type(nm) == "string" and nm ~= "" then
            if L.Asked(nm) then return L.Asked(nm).name or nm end
            for _, a in pairs(L.asked) do
                if a.name and time() - a.at < ASK_AGAIN and First(a.name) == First(nm) then return a.name end
            end
        end
    end
end
function L.FindTarget()
    L.target = nil
    for p = 1, 4 do
        local u = "party" .. p
        local guid = Call(UnitGUID, u)
        local gname = guid and GetPlayerInfoByGUID and select(7, pcall(GetPlayerInfoByGUID, guid))
        local who = L.AskedAs(Call(UnitName, u), Call(GetUnitName, u, true), Plain(gname))
        if who then L.target = { unit = u, name = who } break end
    end
    L.PlacePass()
    L.Paint()
end
local function BuildPass()
    if pass or Fight() then return pass end
    pass = CreateFrame("Button", "WatchXLiminalPass", UIParent, "SecureActionButtonTemplate")
    pass:SetSize(156, 22)
    pass:SetFrameStrata("DIALOG")   -- (over the window: it's not in it)
    pass:RegisterForClicks("AnyUp")
    pass:SetAttribute("useOnKeyDown", false)
    if ns.StyleButton then ns.StyleButton(pass) end
    pass:SetNormalFontObject(ns.FontObj("GameFontNormal"))   -- (the look's: Inter, the accent)
    pass:SetHighlightFontObject(ns.FontObj("GameFontHighlight"))
    pass:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Scroll of Liminal Passage")
        GameTooltip:AddLine("To " .. Short(self.who or "?") .. " – both of you resting (an inn, a city)", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    pass:SetScript("OnLeave", GameTooltip_Hide)
    pass:SetScript("PostClick", function(self) ns.Safe("liminal", L.Going, self.who) end)
    pass:Hide()
    return pass
end
-- the click: them as your target first, then the scroll – the scroll goes to your target, not to the unit it's given
-- (a macro on the secure button: /target party1, /use the scroll; out of a fight only, as all of it)
function L.Arm(b, sc, unit)
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", "/target " .. unit .. "\n/use item:" .. sc.id)
    b:SetAttribute("unit", unit)
end
-- its words in the button: smaller, then shorter, then cut – never past its edges (a long name: "Dieter Grimsdijk")
-- a button's words: the first of these that fits it (smaller type too, if small), else the last cut with …
function L.Fit(b, texts, small)
    if b.GetFontString and not b:GetFontString() then b:SetText(texts[1]) end   -- (a new button has no words to measure yet)
    local fs = b.GetFontString and b:GetFontString()
    local room = (b:GetWidth() or 140) - (b.arrow and 34 or 12)   -- (a drop-down: less its arrow)
    if fs and fs.SetWidth then fs:SetWidth(0) end
    if fs and fs.SetWordWrap then fs:SetWordWrap(false) end
    local function Fits() return not (fs and fs.GetStringWidth) or (fs:GetStringWidth() or 0) <= room end
    if small then b:SetNormalFontObject(ns.FontObj("GameFontNormal")); b:SetHighlightFontObject(ns.FontObj("GameFontHighlight")) end
    for k, text in ipairs(texts) do
        b:SetText(text)
        if Fits() then break end
        if small and k == 1 then
            b:SetNormalFontObject(ns.FontObj("GameFontNormalSmall")); b:SetHighlightFontObject(ns.FontObj("GameFontHighlightSmall"))
            if Fits() then break end
        end
    end
    if fs and fs.SetWidth then fs:SetWidth(room) end   -- (never past the edges: the game cuts it with …)
end
function L.FitPass(name) L.Fit(pass, { "Passage to " .. name, "To " .. name }, true) end
-- used on one you asked: there, a thank-you and out of their group by itself (the window's tick)
-- where you are: the zone, the map – a passage changes one (or a loading screen comes), or them close by now
local function Where() return Call(GetRealZoneText), Call(C_Map and C_Map.GetBestMapForUnit, "player") end
function L.Going(name)
    local t = L.target
    if not (t and name and L.AskedAs(name)) then return end
    local zone, map = Where()
    L.going = { name = t.name, unit = t.unit, at = GetTime(), zone = zone, map = map,
                near = Call(UnitIsVisible, t.unit) == true }
end
-- moved for real: never the cast alone (it can go off and you stay where you were)
function L.There(g)
    if g.loaded then return true end
    local zone, map = Where()
    if zone and g.zone and zone ~= g.zone then return true end
    if map and g.map and map ~= g.map then return true end
    return not g.near and Call(UnitIsVisible, g.unit) == true
end
function L.Cast(event, spellID)
    local g = L.going
    if not g or g.cast then return end
    if GetTime() - g.at > 30 then L.going = nil return end
    local sc = L.Scroll()
    local want = sc and C_Item and C_Item.GetItemSpell and select(2, Call(C_Item.GetItemSpell, sc.id))
    spellID = Plain(spellID)
    if want and spellID and want ~= spellID then return end   -- (another spell of yours)
    if event ~= "UNIT_SPELLCAST_SUCCEEDED" then L.going = nil return end   -- (stopped: not going)
    g.cast = true
    local n = 0   -- (a look a second, 20 seconds at most: there, or it didn't take you)
    g.tick = C_Timer.NewTicker(1, function()
        n = n + 1
        if L.going ~= g or g.done then g.tick:Cancel() return end
        if L.There(g) then g.tick:Cancel(); C_Timer.After(1.5, function() ns.Safe("liminal", L.Arrived, g) end)
        elseif n >= 20 then g.tick:Cancel(); if L.going == g then L.going = nil end end
    end)
end
function L.Arrived(g)
    g = g or L.going
    if not g or not g.cast or g.done or L.going ~= g then return end
    g.done = true
    L.going = nil
    if db().liminalThanks == false or Fight() then return end
    -- still in their group (not left by them, not a new group): the one you asked, by any name
    if not (Call(UnitExists, g.unit) and L.AskedAs(Call(UnitName, g.unit), Call(GetUnitName, g.unit, true))) then return end
    L.ThanksLeave(g.name)
    note = "There – thanked " .. Short(g.name) .. ", and out of the group."
    Say("You're there. WatchX thanked " .. Short(g.name) .. " and left their group.")
    L.Paint()
end
-- under the window, where its place is (not in a fight: the game's rule for its secure buttons)
function L.PlacePass()
    if Fight() then L.passLater = true return end
    L.passLater = nil
    local t = L.target
    local sc = win and win:IsShown() and t and L.Scroll()   -- (your bags looked through only when it can show)
    local show = sc and true or false
    if not show then if pass then pass:Hide() end return end
    BuildPass()
    L.Arm(pass, sc, t.unit)
    pass.who = t.name
    L.FitPass(Short(t.name))
    local l, b = win:GetLeft(), win:GetBottom()
    pass:ClearAllPoints()
    if l and b then pass:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l + 166, b + PASS_Y)
    else pass:SetPoint("CENTER", UIParent, "CENTER", 0, -150) end
    pass:Show()
end
-- ---------------------------------------------------------------- where the one in your group is: on the world map
-- Map (on their row): the world map opened to their zone, a green ring pulsing on their spot a few seconds with their
-- name under it (the game's own dot for your group is there too). Their spot not given (another continent, an
-- instance): their zone; not even that: the town's you're going to. Not in a fight (the map's pins are guarded then).
local mapPin, pinAt
local function Pins() return LibStub and LibStub("HereBeDragons-Pins-2.0", true) end
function L.MapPin()
    if mapPin then return mapPin end
    mapPin = CreateFrame("Frame", "WatchXLiminalMapPin", UIParent)
    mapPin:SetSize(14, 14)
    local ring = mapPin:CreateTexture(nil, "OVERLAY")
    ring:SetTexture(ns.UIM .. "circle")
    ring:SetPoint("CENTER")
    ring:SetSize(18, 18)
    ring:SetBlendMode("ADD")
    ring:SetVertexColor(0.25, 1, 0.35)
    mapPin.ring = ring
    mapPin.label = mapPin:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ns.Font(mapPin.label, "semibold", 11, "OUTLINE")   -- (the look's font, outlined to read on the map)
    mapPin.label:SetPoint("TOP", mapPin, "BOTTOM", 0, -4)
    mapPin.label:SetTextColor(0.25, 1, 0.35)
    if ring.CreateAnimationGroup then
        local ag = ring:CreateAnimationGroup()
        ag:SetLooping("REPEAT")
        local sc = ag:CreateAnimation("Scale")
        if sc.SetScaleFrom then sc:SetScaleFrom(1, 1); sc:SetScaleTo(2.5, 2.5) else pcall(sc.SetScale, sc, 2.5, 2.5) end
        sc:SetDuration(1)
        local al = ag:CreateAnimation("Alpha")
        al:SetFromAlpha(0.9); al:SetToAlpha(0.1); al:SetDuration(1)
        mapPin.ag = ag
    end
    mapPin:Hide()
    return mapPin
end
function L.Unpin()
    pinAt = nil
    if not mapPin then return end
    if mapPin.ag then mapPin.ag:Stop() end
    local P = Pins()
    if P then pcall(P.RemoveWorldMapIcon, P, "WatchX-liminal", mapPin) end
    mapPin:Hide()
end
function L.MapShown() return mapPin ~= nil and pinAt ~= nil end   -- (tests)
function L.ShowOnMap()
    local t = L.target
    if not t then return end
    local who = Short(t.name)
    if Fight() then note = "WatchX shows " .. who .. " on the map after the fight."; L.Paint() return end
    local m = Call(C_Map and C_Map.GetBestMapForUnit, t.unit)
    local x, y
    if type(m) == "number" and m > 0 then
        local pos = C_Map.GetPlayerMapPosition and Call(C_Map.GetPlayerMapPosition, m, t.unit)
        if type(pos) == "table" and pos.GetXY then
            local ok, px, py = pcall(pos.GetXY, pos)
            if ok then x, y = Plain(px), Plain(py) end
        end
    else
        m = nil
        local d, Who = L.Dest(), ns.GuildMap and ns.GuildMap.Who
        if d and Who and Who.ZoneMap then m = Who.ZoneMap(d[2]) end
    end
    if not m then note = "WatchX doesn't know where " .. who .. " is."; L.Paint() return end
    local info = C_Map and C_Map.GetMapInfo and Call(C_Map.GetMapInfo, m)
    local zone = type(info) == "table" and Plain(info.name) or "their zone"
    if not (WorldMapFrame and WorldMapFrame:IsShown()) then
        if type(OpenWorldMap) == "function" then pcall(OpenWorldMap, m)
        elseif type(ToggleWorldMap) == "function" then pcall(ToggleWorldMap) end
    end
    if ns.TurnMap then ns.TurnMap(m) end
    L.Unpin()
    local P = Pins()
    if type(x) == "number" and type(y) == "number" and (x > 0 or y > 0) and P then
        local p = L.MapPin()
        p.label:SetText(who)
        pcall(P.AddWorldMapIconMap, P, "WatchX-liminal", p, m, x, y, HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2)
        if p.ag then p.ag:Play() end
        local at = GetTime()
        pinAt = at
        C_Timer.After(12, function() if pinAt == at then ns.Safe("liminal", L.Unpin) end end)
        note = who .. " is in " .. zone .. ", at the green ring on the map."
    else
        note = who .. " is somewhere in " .. zone .. ". The game doesn't give their spot."
    end
    L.Paint()
end

-- ---------------------------------------------------------------- right-click one in your group: Passage to them
-- The game's right-click menu can't use an item (that's the game's own, protected), so its "Liminal Passage" entry gets
-- a secure button of WatchX's laid over it: the click is on that – the game's own item use, the scroll on them. Out of a
-- fight only (the game's rule for secure buttons). It's placed where the entry is on screen, not hung on it (that would
-- make the game's menu protected), and goes with the menu – and when a fight starts.
local over, overFrame, overTick
local function GroupUnit(unit)   -- (a token that stays theirs while the target or focus changes)
    if type(unit) ~= "string" or Call(UnitExists, unit) ~= true or Call(UnitIsUnit, unit, "player") == true then return nil end
    if unit:find("^party%d$") or unit:find("^raid%d+$") then return unit end
    for i = 1, 4 do if Call(UnitIsUnit, unit, "party" .. i) == true then return "party" .. i end end
    for i = 1, 40 do if Call(UnitIsUnit, unit, "raid" .. i) == true then return "raid" .. i end end
end
function L.HideOver()
    if overTick then overTick:Cancel(); overTick = nil end
    overFrame = nil
    if over and not Fight() then over:Hide() end
end
local function BuildOver()
    if over then return over end
    over = CreateFrame("Button", "WatchXLiminalMenuPass", UIParent, "SecureActionButtonTemplate")
    over:SetFrameStrata("TOOLTIP")
    over:RegisterForClicks("AnyUp")
    over:SetAttribute("useOnKeyDown", false)
    local hl = over:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    over:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Scroll of Liminal Passage")
        GameTooltip:AddLine("To " .. Short(self.who or "?") .. " – both of you resting (an inn, a city)", 1, 1, 1, true)
        if not L.Resting() then GameTooltip:AddLine("You're not resting.", 1, 0.4, 0.4) end
        GameTooltip:Show()
    end)
    over:SetScript("OnLeave", GameTooltip_Hide)
    over:SetScript("PostClick", function(self)   -- (used: the menu shut)
        ns.Safe("liminal", L.Going, self.who)
        L.HideOver()
        local M = Menu and Menu.GetManager and Menu.GetManager()
        if M and M.CloseMenus then pcall(M.CloseMenus, M) end
    end)
    over:Hide()
    return over
end
function L.PlaceOver(frame, unit, name, sc)
    if Fight() or not (frame and frame.IsVisible and frame:IsVisible() and frame.GetRect) then return end
    local l, b, w, h = frame:GetRect()
    if not (l and b and w and h) then return end
    BuildOver()
    local sf, su = frame.GetEffectiveScale and frame:GetEffectiveScale() or 1, UIParent:GetEffectiveScale() or 1
    local k = sf / su
    L.Arm(over, sc, unit)
    over.who = name
    over:ClearAllPoints()
    over:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l * k, b * k)
    over:SetSize(w * k, h * k)
    over:Show()
    overFrame = frame
    if not overTick and C_Timer and C_Timer.NewTicker then   -- (the menu gone: it goes too – a look 5 times a second while up)
        overTick = C_Timer.NewTicker(0.2, function()
            if not (overFrame and overFrame:IsVisible()) then L.HideOver() end
        end)
    end
end
-- the entry: one in your group (not you), a scroll in your bags, not in a fight (WatchX's part of the game's menu)
function L.MenuEntry(root, unit)
    if not On() or Fight() or not (root and root.CreateButton) then return end
    unit = GroupUnit(unit)
    local sc = unit and L.Scroll()
    if not sc then return end
    local _, display = ns.PlayerKey and ns.PlayerKey(unit)
    local name = display or Plain(UnitName(unit)) or "them"
    local icon = sc.icon and ("|T" .. sc.icon .. ":14:14:0:0|t ") or ""
    local b = root:CreateButton(icon .. "Liminal Passage to " .. Short(name), function()
        Say("The click didn't reach the scroll. Right-click them and try again, out of a fight.")
    end)
    if b and b.AddInitializer then
        b:AddInitializer(function(frame)
            if C_Timer then C_Timer.After(0, function() ns.Safe("liminal", L.PlaceOver, frame, unit, name, sc) end) end
        end)
    end
    return b
end
function L.ThanksLeave(name)
    local t = L.target or (name and { name = name })
    if t and Whisper(L.THANKS, t.name) then L.Said(t.name, L.THANKS, true) end
    local a = t and t.name and L.asked[Key(t.name)]
    if a then a.done = true end   -- (no invite of theirs accepted by itself after this; still not asked twice)
    local leave = (C_PartyInfo and C_PartyInfo.LeaveParty) or LeaveParty
    if type(leave) == "function" then pcall(leave) end
    note = t and ("Thanked " .. Short(t.name) .. ", and out of the group.") or "Out of the group."
    L.target = nil
    L.PlacePass()
    L.Paint()
end

-- ---------------------------------------------------------------- the window
local function ClassRGB(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end
local function Ago(t)
    local s = time() - t
    return s < 60 and "just now" or (math.floor(s / 60) .. " min ago")
end
local HOME = "Interface\\Minimap\\Tracking\\Innkeeper"   -- (in the town: the inn's sign)
local TALK = "Interface\\GossipFrame\\GossipGossipIcon"   -- (they answered)
L.HOME = HOME
function L.RowHome(i) return rows[i] ~= nil and rows[i].home:IsShown() end   -- (tests)
-- the chat on the right: your talk with one of them as bubbles (yours right, gold – theirs left), and a box to write
local CW, BUB = 250, 8
function L.PaintChat()
    if not (win and win:IsShown() and win.chat) then return end
    local c = win.chat
    local name = L.chatWith
    local list = name and L.chat[Key(name)] or {}
    c.head:SetText(name and Short(name) or "Chat")
    local C, A = ns.C, ns.C.accent
    c.empty:SetShown(#list == 0)
    c.empty:SetText(name and "Nothing said yet. Write below." or "Ask someone, and what you and they whisper shows here as bubbles.")
    c.box:SetShown(name ~= nil)
    local y, room = 0, (win:GetHeight() or 400) - 44 - 14 - 26 - 34   -- (the chat's area: the window less its top and box)
    for i = 1, BUB do
        local b, m = c.bubbles[i], list[#list - i + 1]
        if m and y < room then
            b.fs:SetText(m.text)
            local h = math.max(14, (b.fs:GetStringHeight() or 12)) + 10
            local w = math.min(CW - 60, math.max(30, (b.fs:GetStringWidth() or 100) + 14))
            b:SetSize(w, h)
            -- (yours: tinted with the look's accent; theirs: a plain row)
            if m.me then b.box:Fill(A[1], A[2], A[3], 0.18) else b.box:Fill(C.row[1], C.row[2], C.row[3], 1) end
            b.fs:SetTextColor(C.text[1], C.text[2], C.text[3])
            b:ClearAllPoints()
            b:SetPoint(m.me and "BOTTOMRIGHT" or "BOTTOMLEFT", c.area, m.me and "BOTTOMRIGHT" or "BOTTOMLEFT", 0, y)
            b.me = m.me
            b:Show()
            y = y + h + 5
        else
            b:Hide()
        end
    end
end
local function BuildChat()
    local K = ns.Kit
    local c = CreateFrame("Frame", nil, win)
    win.chat = c
    c:SetPoint("TOPLEFT", win, "TOPLEFT", W - 6, -40)
    c:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -16, 14)
    ns.Panel(c, 8, ns.C.card, ns.C.line)   -- (a card of its own)
    c.head = c:CreateFontString(nil, "OVERLAY")
    ns.Font(c.head, "semibold", 13)
    c.head.wxFont = true
    c.head:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
    c.head:SetPoint("TOPLEFT", c, "TOPLEFT", 10, -8)
    c.area = CreateFrame("Frame", nil, c)
    c.area:SetPoint("TOPLEFT", c, "TOPLEFT", 8, -26)
    c.area:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -8, 34)
    c.empty = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    c.empty:SetPoint("TOPLEFT", c.area, "TOPLEFT", 0, -4)
    c.empty:SetPoint("RIGHT", c.area, "RIGHT", 0, 0)
    c.empty:SetJustifyH("LEFT")
    c.bubbles = {}
    for i = 1, BUB do
        local b = CreateFrame("Frame", nil, c.area)
        b.box = ns.RoundBox(b, 8)   -- (a rounded bubble)
        b.fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.fs:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)
        b.fs:SetWidth(CW - 74)
        b.fs:SetJustifyH("LEFT")
        b.fs:SetWordWrap(true)
        b:Hide()
        c.bubbles[i] = b
    end
    c.box = CreateFrame("EditBox", nil, c, "InputBoxTemplate")
    c.box:SetHeight(20)
    c.box:SetPoint("BOTTOMLEFT", c, "BOTTOMLEFT", 12, 8)
    c.box:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -8, 8)
    c.box:SetAutoFocus(false)
    c.box:SetMaxLetters(240)
    c.box:SetScript("OnEnterPressed", function(self)
        local s, to = self:GetText() or "", L.chatWith
        if to and s:match("%S") and Whisper(s, to) then L.Said(to, s, true) end
        self:SetText("")
        self:ClearFocus()
    end)
    c.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    c.box:SetScript("OnEnter", function(self) K.Tip(self, "Write to them", "Press Enter to send it as a whisper. It shows as your bubble.") end)
    c.box:SetScript("OnLeave", GameTooltip_Hide)
end
local NAME_W = 129
local function Row(i)
    if rows[i] then return rows[i] end
    local K = ns.Kit
    local r = CreateFrame("Frame", nil, win)
    r:SetSize(W - 36, ROW_H)
    r:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -104 - (i - 1) * ROW_H)
    r.home = r:CreateTexture(nil, "OVERLAY")
    r.home:SetSize(14, 14)
    r.home:SetPoint("LEFT", r, "LEFT", 0, 0)
    r.home:SetTexture(HOME)
    r.talk = r:CreateTexture(nil, "OVERLAY")
    r.talk:SetSize(14, 14)
    r.talk:SetPoint("LEFT", r, "LEFT", 170, 0)
    r.talk:SetTexture(TALK)
    -- (rows are made while the window is open: in the look's fonts from the start)
    r.name = r:CreateFontString(nil, "OVERLAY")
    r.name:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
    r.name:SetPoint("LEFT", r, "LEFT", 17, 0)
    r.name:SetWidth(NAME_W)
    r.name:SetJustifyH("LEFT")
    r.name:SetWordWrap(false)
    r.lvl = r:CreateFontString(nil, "OVERLAY")   -- (its own: a long name is cut, never the level)
    r.lvl:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    r.lvl:SetPoint("LEFT", r.name, "RIGHT", 5, 0)
    r.lvl.wxFont = true
    r.state = r:CreateFontString(nil, "OVERLAY")
    r.state:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    r.name.wxFont, r.state.wxFont = true, true
    r.state:SetPoint("LEFT", r, "LEFT", 188, 0)
    r.state:SetWidth(W - 36 - 188 - 56)
    r.state:SetJustifyH("LEFT")
    r.state:SetWordWrap(false)
    r.ask = K.Button(r, "Ask", 50, 16, function() if r.e then L.Ask(r.e) end end)
    r.ask:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.map = K.Button(r, "Map", 50, 16, function() L.ShowOnMap() end)   -- (in your group: where they are)
    r.map:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.map:SetScript("OnEnter", function(self) K.Tip(self, "Map", "Where they are: the world map opened to their zone, a green ring on their spot.") end)
    r.map:SetScript("OnLeave", GameTooltip_Hide)
    r.map:Hide()
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if not self.e then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(Short(self.e.name), ClassRGB(self.e.cls))
        if self.e.guild then GameTooltip:AddLine("<" .. self.e.guild .. ">", 0.25, 1, 0.25) end
        local t = L.Dest()
        if self.e.inTown and t then GameTooltip:AddLine("|T" .. HOME .. ":0|t In " .. t[1] .. (self.e.area and self.e.area ~= t[1] and (" (" .. self.e.area .. ")") or ""), 1, 0.82, 0)
        elseif self.e.area then GameTooltip:AddLine(self.e.area .. " – not in the town itself", 0.6, 0.6, 0.6) end
        local a = L.Asked(self.e.name)
        if a and a.reply then GameTooltip:AddLine("\"" .. a.reply .. "\"", 1, 1, 1, true) end
        GameTooltip:AddLine("Click: your talk with them, on the right", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    r:SetScript("OnMouseUp", function(self) if self.e then L.chatWith = self.e.name; L.PaintChat() end end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    r:EnableMouseWheel(true)
    r:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 3; L.Paint() end)
    rows[i] = r
    return r
end
function L.Paint()
    if not (win and win:IsShown()) then return end
    local t, sc = L.Dest(), L.Scroll()
    local v = win.dest.arrow and "" or "  |cff999999v|r"   -- (a drop-down's arrow: its own)
    -- (the town and its zone; a long pair: the town alone – never over Where to or Search)
    L.Fit(win.dest, t and { t[1] .. (t[1] ~= t[2] and ("  |cff999999" .. t[2] .. "|r") or "") .. v, t[1] .. v } or { "Pick a town" .. v })
    local A = ns.C.accent
    local inTownC = ("|cff%02x%02x%02x"):format(A[1] * 255, A[2] * 255, A[3] * 255)   -- (in the town itself: the accent)
    local parts = {}
    parts[#parts + 1] = L.Resting() and "|cff40ff40You're resting.|r" or "|cffff6060You're not resting. Find an inn or a city.|r"
    parts[#parts + 1] = sc and ("You have " .. sc.count .. (sc.count == 1 and " scroll." or " scrolls.")) or "|cffff6060You have no scroll.|r"
    if #L.found > 0 then
        local inTown = 0
        for _, e in ipairs(L.found) do if e.inTown then inTown = inTown + 1 end end
        parts[#parts + 1] = #L.found .. " found" .. ((t and not t.city and inTown > 0) and (", " .. inTown .. " in " .. t[1]) or "") .. "."
    end
    win.state:SetText(table.concat(parts, " "))
    offset = math.max(0, math.min(offset, #L.found - ROWS))
    for i = 1, ROWS do
        local r, e = Row(i), L.found[i + offset]
        r.e = e
        if e then
            local a = L.Asked(e.name)
            r.name:SetWidth(0)
            r.name:SetText(Short(e.name))
            r.name:SetWidth(math.min(NAME_W, math.ceil(r.name:GetStringWidth() or NAME_W) + 1))   -- (the level right after it)
            r.lvl:SetText(e.lvl and tostring(e.lvl) or "")
            r.name:SetTextColor(ClassRGB(e.cls))
            local inGroup = L.target and Key(L.target.name) == Key(e.name)
            r.state:SetText(inGroup and "|cff40ff40in your group, use Passage|r"
                or (a and a.reply) and ("|cffffffff\"" .. a.reply .. "\"|r")
                or a and ("asked " .. Ago(a.at))
                or (e.area and ((e.inTown and inTownC or "|cff9d9d9d") .. e.area .. "|r"))
                or (e.guild and ("<" .. e.guild .. ">") or ""))
            r.ask:SetShown(not a and not inGroup)
            r.map:SetShown(inGroup and true or false)
            r.home:SetShown(e.inTown and true or false)
            r.talk:SetShown((a and a.reply) and true or false)
            r:Show()
        else
            r:Hide()
        end
    end
    win.empty:SetShown(#L.found == 0)
    win.empty:SetText(t and ("Search finds who's in " .. t[2] .. " now" .. ((not t.city and t[1] ~= t[2]) and (", the ones in " .. t[1] .. " first") or "")
        .. ". Then ask one of them.") or "Pick a town with an inn, or a city, then click Search.")
    win.foot:SetText(note or "")
    L.PaintChat()
    local wait = L.WaitLeft()
    win.search:SetText(wait > 0 and ("Search (" .. wait .. ")") or "Search")
    win.thanks:SetShown(L.target ~= nil)
    win.accept:SetChecked(db().liminalAccept ~= false)
    if win.auto then win.auto:SetChecked(db().liminalThanks ~= false) end
end
-- the towns by land, so one's found at a glance: the cities (and Forever's new lands) · the Eastern Kingdoms ·
-- Kalimdor – each A to Z, its zone in grey, a neutral town marked; a search box on top (town or zone; Enter: the first)
local LAND = {}
for _, z in ipairs({ "Stormwind City", "Ironforge", "Undercity", "Stranglethorn Vale", "Eastern Plaguelands", "Elwynn Forest",
        "Dun Morogh", "Loch Modan", "Westfall", "Redridge Mountains", "Duskwood", "Wetlands", "Hillsbrad Foothills",
        "Arathi Highlands", "The Hinterlands", "Blasted Lands", "Alterac Mountains", "Tirisfal Glades", "Silverpine Forest",
        "Badlands", "Swamp of Sorrows" }) do LAND[z] = "ek" end
for _, z in ipairs({ "Darnassus", "Orgrimmar", "Thunder Bluff", "Tanaris", "The Barrens", "Winterspring", "Silithus",
        "Mount Hyjal", "Teldrassil", "Darkshore", "Ashenvale", "Stonetalon Mountains", "Desolace", "Dustwallow Marsh", "Feralas",
        "Azshara", "Durotar", "Mulgore", "Thousand Needles" }) do LAND[z] = "kal" end
function L.Land(t) return t.city and "city" or LAND[t[2]] or "new" end
-- the towns that match the search (town or zone, any part), in their columns: { { heading }, town, … } ×3
function L.TownColumns(find)
    find = (find or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    local by = { city = {}, new = {}, ek = {}, kal = {} }
    for _, t in ipairs(L.Towns()) do
        if find == "" or t[1]:lower():find(find, 1, true) or t[2]:lower():find(find, 1, true) then
            table.insert(by[L.Land(t)], t)
        end
    end
    for _, list in pairs(by) do table.sort(list, function(x, y) return x[1] < y[1] end) end
    local cols = { {}, {}, {} }
    local function add(c, head, list)
        if #list == 0 then return end
        if #cols[c] > 0 then cols[c][#cols[c] + 1] = { "" } end
        cols[c][#cols[c] + 1] = { head }
        for _, t in ipairs(list) do cols[c][#cols[c] + 1] = t end
    end
    add(1, "CITIES", by.city); add(1, "NEW LANDS", by.new)
    add(2, "EASTERN KINGDOMS", by.ek); add(3, "KALIMDOR", by.kal)
    return cols
end
local function FillTowns(m)
    local A, COL_W, RH, TOP = ns.Kit.ACCENT, 200, 18, 38
    local cur = db().liminalDest
    local find = (m.box:GetText() or ""):gsub("^%s+", "")
    local cols = L.TownColumns(find)
    if find ~= "" then   -- (a search: what it finds from the left, the list only as wide as that – not off at its land's column)
        local packed = {}
        for _, l in ipairs(cols) do if #l > 0 then packed[#packed + 1] = l end end
        cols = packed
    end
    local nr, nh, most, first = 0, 0, 0, nil
    for c, list in ipairs(cols) do
        for i, t in ipairs(list) do
            local x, y = 8 + (c - 1) * COL_W, -TOP - (i - 1) * RH
            if not t[2] then   -- a heading (or a gap)
                nh = nh + 1
                local h = m.heads[nh]
                if not h then
                    h = m:CreateFontString(nil, "OVERLAY")
                    h:SetFontObject(ns.FontObj("GameFontNormalSmall"))
                    h.wxFont = true
                    h:SetTextColor(A[1], A[2], A[3])
                    m.heads[nh] = h
                end
                h:SetText(t[1])
                h:ClearAllPoints(); h:SetPoint("TOPLEFT", m, "TOPLEFT", x + 4, y - 4)
                h:Show()
            else
                nr = nr + 1
                local r = m.rows[nr]
                if not r then
                    r = CreateFrame("Button", nil, m)
                    r:SetSize(COL_W - 6, RH)
                    ns.RoundBox(r, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)   -- (under the mouse)
                    r.sel = ns.RoundBox(r, 4)   -- (the town picked now: the accent, faint)
                    r.sel:Fill(A[1], A[2], A[3], 0.13)
                    r.words = r:CreateFontString(nil, "OVERLAY")
                    r.words:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
                    r.words.wxFont = true
                    r.words:SetPoint("LEFT", r, "LEFT", 6, 0)
                    r.words:SetPoint("RIGHT", r, "RIGHT", -4, 0)
                    r.words:SetJustifyH("LEFT")
                    r.words:SetWordWrap(false)
                    r:SetScript("OnClick", function(self) m:Hide(); L.SetDest(self.town) end)
                    m.rows[nr] = r
                end
                r.town = t[1]
                first = first or t[1]
                r.sel:SetShown(t[1] == cur)
                r.words:SetText("|cffffffff" .. t[1] .. "|r"
                    .. (t[1] ~= t[2] and ("  |cff8a8a8a" .. t[2] .. "|r") or "")
                    .. ((not t.city and not t[3]) and "  |cff7fbfff·|r" or ""))
                r:ClearAllPoints(); r:SetPoint("TOPLEFT", m, "TOPLEFT", x, y)
                r:Show()
            end
            if i > most then most = i end
        end
    end
    for i = nr + 1, #m.rows do m.rows[i]:Hide() end
    for i = nh + 1, #m.heads do m.heads[i]:Hide() end
    m.first = first
    m.none:SetShown(nr == 0)
    if m.hint then m.hint:SetText(find ~= "" and "Enter: the first" or "Type a town or zone, and Enter picks the first. |cff7fbfff·|r is neutral") end
    local need = 16 + 220 + 10 + (tonumber(m.hint and m.hint:GetStringWidth()) or 0) + 16   -- (the search box and its words)
    m:SetSize(math.max(16 + math.max(1, #cols) * COL_W, find ~= "" and need or 0, find ~= "" and 0 or 16 + 3 * COL_W),
        TOP + 8 + math.max(1, most) * RH + 6)
end
function L.TownMenu(anchor)
    local m = L.menu
    if not m then
        m = CreateFrame("Frame", "WatchXLiminalTowns", UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        ns.Kit.Flat(m, 1)
        m.rows, m.heads = {}, {}
        tinsert(UISpecialFrames, "WatchXLiminalTowns")
        if ns.MenuAutoClose then ns.MenuAutoClose(m) end
        m.box = CreateFrame("EditBox", nil, m, "InputBoxTemplate")
        m.box:SetSize(220, 20)
        m.box:SetPoint("TOPLEFT", m, "TOPLEFT", 16, -8)
        m.box:SetAutoFocus(false)
        m.box:SetScript("OnTextChanged", function() FillTowns(m) end)
        m.box:SetScript("OnEnterPressed", function(self)
            local t = m.first
            self:ClearFocus(); m:Hide()
            if t then L.SetDest(t) end
        end)
        m.box:SetScript("OnEscapePressed", function(self) self:ClearFocus(); m:Hide() end)
        local hint = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        hint:SetPoint("LEFT", m.box, "RIGHT", 10, 0)
        hint:SetText("Search a town or zone, Enter picks the first. |cff7fbfff•|r is neutral")
        m.hint = hint
        m.none = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        m.none:SetPoint("TOPLEFT", m, "TOPLEFT", 16, -42)
        m.none:SetText("No town by that name.")
        m:HookScript("OnHide", function(self) self.box:ClearFocus() end)
        L.menu = m
    end
    if m:IsShown() and m.anchor == anchor then m:Hide() return end
    m.anchor = anchor
    m.box:SetText("")
    FillTowns(m)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    m:Show()
    m.box:SetFocus()
end
local function Build()
    if win then return win end
    local K = ns.Kit
    win = CreateFrame("Frame", "WatchXLiminal", UIParent)
    win:SetSize(W + CW, 104 + ROWS * ROW_H + 146)
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(self) self:StartMoving(); if pass and not Fight() then pass:Hide() end end)
    win:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "liminalPoint")
        L.PlacePass()
    end)
    K.LoadPoint(win, "liminalPoint", { "CENTER", "CENTER", 0, 60 })
    if ns.SnapAdd then ns.SnapAdd(win) end   -- (others line up with it too, while it's open)
    K.Window(win, "Liminal Passage")
    tinsert(UISpecialFrames, "WatchXLiminal")   -- (Esc closes it)
    K.CloseX(win)
    local lab = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lab:SetPoint("LEFT", win, "TOPLEFT", 18, -51)   -- (the top row: 22 high from -40, as the chat beside it)
    lab:SetText("Where to")
    win.dest = K.Button(win, "Pick a town", 226, 22, function(self) L.TownMenu(self) end)
    win.dest:SetPoint("LEFT", lab, "RIGHT", 10, 0)
    if ns.DropLook then   -- (a choice: a field with its arrow, the town on the left)
        ns.DropLook(win.dest)
        local fs = win.dest:GetFontString()
        if fs then fs:ClearAllPoints(); fs:SetPoint("LEFT", win.dest, "LEFT", 10, 0); fs:SetJustifyH("LEFT") end
    end
    win.search = K.Button(win, "Search", 90, 22, function() L.Search() end)
    win.search:SetPoint("TOPRIGHT", win, "TOPLEFT", W - 18, -40)
    win.dest:SetPoint("RIGHT", win.search, "LEFT", -8, 0)
    win.search:SetScript("OnEnter", function(self) K.Tip(self, "Search", "Finds who's in that zone now with the game's /who. One click a search, a few seconds apart. Players in the town itself come first.") end)
    win.search:SetScript("OnLeave", GameTooltip_Hide)
    win.state = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    win.state:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -74)
    win.state:SetWidth(W - 36)
    win.state:SetJustifyH("LEFT")
    win.state:SetWordWrap(false)
    local line = win:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetColorTexture(ns.C.line[1], ns.C.line[2], ns.C.line[3], 1)
    line:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -94)
    line:SetPoint("TOPRIGHT", win, "TOPLEFT", W - 18, -94)
    win.empty = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    win.empty:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -106)
    win.empty:SetWidth(W - 36)
    win.empty:SetJustifyH("LEFT")
    -- the bottom: ask the next · (Passage to them – the secure button, placed here) · thanks & leave
    local by = -104 - ROWS * ROW_H - 10
    win.next = K.Button(win, "Ask the next", 140, 22, function() L.AskNext() end)
    win.next:SetPoint("TOPLEFT", win, "TOPLEFT", 18, by)
    win.next:SetScript("OnEnter", function(self) K.Tip(self, "Ask the next", "Whispers the next player you haven't asked yet, one per click") end)
    win.next:SetScript("OnLeave", GameTooltip_Hide)
    win.thanks = K.Button(win, "Thanks & leave", 100, 22, function() L.ThanksLeave() end)
    win.thanks:SetPoint("TOPRIGHT", win, "TOPLEFT", W - 18, by)
    win.thanks:SetScript("OnEnter", function(self) K.Tip(self, "Thanks & leave", "There? \"" .. L.THANKS .. "\" to them, and out of their group.") end)
    win.thanks:SetScript("OnLeave", GameTooltip_Hide)
    win.accept = ns.CheckBox(win)
    win.accept:SetSize(22, 22)
    win.accept:SetPoint("TOPLEFT", win, "TOPLEFT", 15, by - 30)
    win.accept:SetScript("OnClick", function(self) db().liminalAccept = self:GetChecked() and true or false end)
    local al = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    al:SetPoint("LEFT", win.accept, "RIGHT", 2, 1)
    al:SetText("Accept an invite from one you asked")
    win.auto = ns.CheckBox(win)
    win.auto:SetSize(22, 22)
    win.auto:SetPoint("TOPLEFT", win, "TOPLEFT", 15, by - 54)
    win.auto:SetScript("OnClick", function(self) db().liminalThanks = self:GetChecked() and true or false end)
    win.auto:SetScript("OnEnter", function(self) K.Tip(self, "Thanks & leave when there", "After you port to someone you asked, WatchX whispers \"" .. L.THANKS .. "\" and leaves their group for you.") end)
    win.auto:SetScript("OnLeave", GameTooltip_Hide)
    local tl = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    tl:SetPoint("LEFT", win.auto, "RIGHT", 2, 1)
    tl:SetText("Thanks & leave when there")
    -- the whisper ({town}: where to)
    local ml = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ml:SetPoint("TOPLEFT", win, "TOPLEFT", 18, by - 86)
    ml:SetText("Your whisper")
    win.text = CreateFrame("EditBox", nil, win, "InputBoxTemplate")
    win.text:SetSize(W - 36 - 90, 20)
    win.text:SetPoint("LEFT", ml, "RIGHT", 12, 0)
    win.text:SetAutoFocus(false)
    win.text:SetMaxLetters(240)
    local function Store(self)
        local s = self:GetText() or ""
        db().liminalText = (s:gsub("%s", "") ~= "" and s ~= L.TEXT) and s or nil
        self:SetText(db().liminalText or L.TEXT)
        self:SetCursorPosition(0)
        self:ClearFocus()
    end
    win.text:SetScript("OnEnterPressed", Store)
    win.text:SetScript("OnEditFocusLost", Store)
    win.text:SetScript("OnEscapePressed", function(self) self:SetText(db().liminalText or L.TEXT); self:ClearFocus() end)
    win.text:SetScript("OnEnter", function(self) K.Tip(self, "Your whisper", "Click it to write your own. {town} becomes the town you picked.",
        "Leave it as it is (or empty) and WatchX picks one of its own at random each time.") end)
    win.text:SetScript("OnLeave", GameTooltip_Hide)
    win.foot = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    win.foot:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 18, 14)
    win.foot:SetWidth(W - 36)
    win.foot:SetJustifyH("LEFT")
    win.foot:SetWordWrap(false)
    win.foot:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
    win:EnableMouseWheel(true)
    win:SetScript("OnMouseWheel", function(_, d) offset = offset - d * 3; L.Paint() end)
    BuildChat()
    win:SetScript("OnShow", function(self)
        self.text:SetText(db().liminalText or L.TEXT)
        self.text:SetCursorPosition(0)
        L.FindTarget()
        L.Paint()
        L.PaintChat()
    end)
    win:SetScript("OnHide", function() L.PlacePass() end)
    win:Hide()
    return win
end
function L.Open()
    if not On() then Say("Liminal Passage is switched off. Turn it on in Settings > WatchX.") return end
    if Fight() then Say("Liminal Passage can't open in a fight. Try again after it.") return end
    Build():Show()
end
function L.Toggle()
    if win and win:IsShown() then win:Hide() else L.Open() end
end
function L.Command(rest)
    rest = (rest or ""):lower()
    if rest == "map" then   -- (/wx liminal map: the one in your group on the map)
        if L.target then L.ShowOnMap() if note then Say(note) end else Say("Nobody you asked is in your group.") end
        return
    end
    if rest ~= "" then
        for _, t in ipairs(L.Towns()) do
            if t[1]:lower():find(rest, 1, true) == 1 or t[2]:lower():find(rest, 1, true) == 1 then
                if On() and db().liminalDest ~= t[1] then L.SetDest(t[1]) end   -- (as the window's own pick: the last town's players off the list)
                break
            end
        end
    end
    L.Open()
end

-- ---------------------------------------------------------------- the game's news
local ev = CreateFrame("Frame")
for _, e in ipairs({ "WHO_LIST_UPDATE", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "PARTY_INVITE_REQUEST", "GROUP_ROSTER_UPDATE",
    "PLAYER_UPDATE_RESTING", "BAG_UPDATE_DELAYED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_ENTERING_WORLD" }) do
    pcall(ev.RegisterEvent, ev, e)
end
for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
    if not (ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, e, "player")) then pcall(ev.RegisterEvent, ev, e) end
end
ev:SetScript("OnEvent", function(_, event, a1, a2, ...)
    if not db() then return end
    if event:find("^UNIT_SPELLCAST") then
        if L.going and a1 == "player" then ns.Safe("liminal", L.Cast, event, (...)) end
    elseif event == "PLAYER_ENTERING_WORLD" then   -- (a loading screen: there, a moment later)
        if L.going and L.going.cast then L.going.loaded = true end
    elseif event == "WHO_LIST_UPDATE" then
        if waiting then ns.Safe("liminal", L.Results) end
    elseif event == "CHAT_MSG_WHISPER" then
        if next(L.asked) then ns.Safe("liminal", L.Heard, a1, a2) end
    elseif event == "CHAT_MSG_WHISPER_INFORM" then   -- (yours, to someone)
        if #L.found > 0 or next(L.asked) then ns.Safe("liminal", L.Wrote, a2, a1) end
    elseif event == "PARTY_INVITE_REQUEST" then
        if next(L.asked) then ns.Safe("liminal", L.Invited, a1) end
    elseif event == "GROUP_ROSTER_UPDATE" then   -- (asked long ago: let go – not a look at your group each time after)
        -- (the last one let go while in your group: one look more, so the Passage button goes with them)
        if next(L.asked) and (L.PruneAsked() or L.target) then ns.Safe("liminal", L.FindTarget) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if L.passLater then ns.Safe("liminal", L.PlacePass) end
    elseif event == "PLAYER_REGEN_DISABLED" then   -- (just before the fight's lock: the menu's button away while it can be)
        if over and over:IsShown() then
            if overTick then overTick:Cancel(); overTick = nil end
            overFrame = nil
            pcall(over.Hide, over)
        end
    elseif win and win:IsShown() then   -- (resting, your bags: the line at the top)
        ns.Safe("liminal", L.Paint)
    end
end)
