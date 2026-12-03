-- WatchX – portal seller (mages). While you sell (off after each login: /wx sell, right-click the teleports button,
-- Settings > Portal seller), WatchX listens to Say, Yell, whispers and your channels for someone who wants a portal
-- ("WTB port to IF", "LF mage SW", "anyone port darn?" – not another mage's "WTS portals") and lists them in a small
-- panel: "Kari › Ironforge". Click a row: your Portal: Ironforge (the game's own spell button – your click casts it).
-- Right-click: invite, the price again, take it off, don't sell to them.
--
-- By itself (on to start; Settings): a whisper with your price and where you are, and an invite – only for a town
-- whose portal you know, once per player in 5 minutes (an invite at most every 2), never to one on your "Don't sell
-- to" list. No town said: "where to?" – their answer ("IF") fills it in. Test mode: nothing is sent, what would be is
-- said in your chat. After you cast a portal its buyers' rows go faint for a minute (it's up), then go – noted as
-- sales; a trade with one of them after (or before) notes what they paid (Settings: today, all, the last ones). The
-- vendor's price for a Rune of Portals is noted when you visit one. Nothing inside instances. Nothing runs per frame:
-- chat events, and a 5-second ticker while you sell.
local _, ns = ...

local P = {}
ns.Sell = P
local RUNE = 17032                          -- Rune of Portals
local MAX_ROWS, MAX_LIST = 5, 12
local FORGET = 180                          -- not heard again in 3 minutes (and not in your group): off the list
local PORTAL_UP = 60                        -- a portal stands about a minute
local TELL_AGAIN, INVITE_AGAIN = 300, 120
local LOG_MAX, PAID_WITHIN = 100, 600
local W, ROW_H, TOP = 240, 24, 26

-- the towns your portals go to, by side: name, the classic spell id, what people call it
local TOWNS = {
    Alliance = {
        { "Stormwind", 10059, { "stormwind", "sw", "storm", "stormwnd" } },
        { "Ironforge", 11416, { "ironforge", "if", "forge", "ifr" } },
        { "Darnassus", 11419, { "darnassus", "darnasus", "darnassis", "darnasis", "darn", "darna", "darnas" } },
    },
    Horde = {
        { "Orgrimmar", 11417, { "orgrimmar", "orgrimar", "orgrimmer", "org", "og", "orgri", "ogri" } },
        { "Undercity", 11418, { "undercity", "uc" } },
        { "Thunder Bluff", 11420, { "thunder bluff", "thunderbluff", "tb", "bluff" } },
    },
}
-- a short name that's also a word ("if", "og"): only right beside these (or as the answer to "where to?")
local WEAK = { ["if"] = true, og = true }
local BESIDE = { to = true, port = true, portal = true, tp = true, pls = true, plz = true, please = true, wtb = true,
    lf = true, need = true, mage = true }
local WANT = { "wtb", "lf", "lfm", "need", "needs", "needed", "anyone", "anybody", "any", "someone", "somebody", "pls",
    "plz", "please", "buying", "buy", "want", "wanna", "looking" }
local PORT = { "port", "portal", "tp", "mageport" }
local AD = { "wts", "selling", "sell", "sale", "service", "services", "rune", "runes" }   -- another mage's ad; the reagent

local function db() return ns.db end
local function Plain(v)
    if issecretvalue and v ~= nil and issecretvalue(v) then return nil end
    return v
end
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c = pcall(f, ...)
    if not ok then return nil end
    return Plain(a), Plain(b), Plain(c)
end
local function Opt(k, def)
    local d = db()
    local v = d and d[k]
    if v == nil then return def end
    return v
end
local function Say(t) if ns.Print then ns.Print(t) end end
local function Short(name) return (tostring(name):match("^[^-]+")) or tostring(name) end
local function Mage() local _, c = Call(UnitClass, "player"); return c == "MAGE" end
local function Moving() return ns.IsMoving and ns.IsMoving() and true or false end
local function InInstance() return Call(IsInInstance) == true end
local function Fight() return InCombatLockdown and InCombatLockdown() and true or false end
local function Enabled() return Opt("sellOn", true) ~= false and Mage() end
P.on = false
local function Selling() return P.on and Enabled() end
P.Selling = Selling
P.list = {}   -- the requests: { name, town, t0, t (last heard), told, inv, asked, served, paid, entry, fake }
P.up = {}     -- town -> until when its portal stands

-- ---------------------------------------------------------------- what they wrote
-- its words, small letters – links (an item's name too) and icons out ("ports" = "port")
local function Words(msg)
    msg = tostring(msg or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H[^|]*|h.-|h", " "):gsub("|h", " ")
        :gsub("|T[^|]*|t", " "):gsub("{[^}]*}", " ")
    local list = {}
    for w in msg:lower():gmatch("[%w']+") do
        w = w:gsub("'", "")
        if w == "ports" then w = "port" elseif w == "portals" then w = "portal" end
        if w ~= "" then list[#list + 1] = w end
    end
    return list
end
P.Words = Words
-- your side's towns (both if the game won't say)
function P.Towns()
    local f = Call(UnitFactionGroup, "player")
    if TOWNS[f] then return TOWNS[f] end
    local all = {}
    for _, side in pairs(TOWNS) do for _, t in ipairs(side) do all[#all + 1] = t end end
    return all
end
-- the town they asked for: the one after "to" first, else the first named. loose: an answer ("IF") – "if" alone counts
function P.Town(list, loose)
    local best, at, afterTo
    for _, t in ipairs(P.Towns()) do
        for _, a in ipairs(t[3]) do
            local parts = {}
            for w in a:gmatch("%S+") do parts[#parts + 1] = w end
            for i = 1, #list - #parts + 1 do
                local hit = true
                for k = 1, #parts do if list[i + k - 1] ~= parts[k] then hit = false break end end
                if hit and WEAK[a] and not loose then hit = BESIDE[list[i - 1] or ""] or BESIDE[list[i + #parts] or ""] or false end
                if hit then
                    local to = list[i - 1] == "to"
                    if not best or (to and not afterTo) or (to == afterTo and i < at) then best, at, afterTo = t, i, to end
                    break
                end
            end
        end
    end
    return best and best[1] or nil
end
-- your own words that make a line a request too (Settings), comma between them
function P.Phrases()
    local out = {}
    for ph in tostring(Opt("sellWords", "") or ""):gmatch("[^,;\n]+") do
        local w = table.concat(Words(ph), " ")
        if w ~= "" then out[#out + 1] = w end
    end
    return out
end
-- a request for a portal, and to where. A line needs a "want" word (WTB, LF, need, anyone …) and a port word – or
-- "mage" and a town. A whisper to you needs less: a port word, or a town in a short line. Never another mage's ad.
function P.Parse(msg, whisper)
    local list = Words(msg)
    if #list == 0 or #list > 40 then return false end
    local has = {}
    for _, w in ipairs(list) do has[w] = true end
    for _, w in ipairs(AD) do if has[w] then return false end end
    local town = P.Town(list)
    local port, want = false, false
    for _, w in ipairs(PORT) do if has[w] then port = true end end
    for _, w in ipairs(WANT) do if has[w] then want = true end end
    local mage = has.mage or has.mages
    local req = (want and (port or (mage and town ~= nil))) or (whisper and (port or (town ~= nil and #list <= 6))) or false
    if not req then
        local padded = " " .. table.concat(list, " ") .. " "
        for _, ph in ipairs(P.Phrases()) do if padded:find(" " .. ph .. " ", 1, true) then req = true break end end
    end
    return req, town
end

-- ---------------------------------------------------------------- your portals
local function SpellName(id)
    local n = Call(C_Spell and C_Spell.GetSpellName, id)
    if type(n) ~= "string" then n = Call(GetSpellInfo, id) end
    return type(n) == "string" and n or nil
end
local function SpellIcon(id)
    return (id and (Call(C_Spell and C_Spell.GetSpellTexture, id) or Call(GetSpellTexture, id))) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function Known(id)
    for _, f in ipairs({ C_SpellBook and C_SpellBook.IsSpellKnown or false, IsPlayerSpell or false, IsSpellKnown or false }) do
        if f and Call(f, id) == true then return true end
    end
    return false
end
-- every spell in your spellbook you've learned: fn(name, id)
local function ForBook(fn)
    local SB = C_SpellBook
    if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        local T = Enum and Enum.SpellBookItemType
        for line = 1, tonumber(Call(SB.GetNumSpellBookSkillLines)) or 0 do
            local li = Call(SB.GetSpellBookSkillLineInfo, line)
            if type(li) == "table" then
                local off, num = tonumber(Plain(li.itemIndexOffset)) or 0, tonumber(Plain(li.numSpellBookItems)) or 0
                for i = off + 1, off + math.min(num, 500) do
                    local info = Call(SB.GetSpellBookItemInfo, i, bank)
                    if type(info) == "table" and not (T and T.FutureSpell and Plain(info.itemType) == T.FutureSpell) then
                        local name = Plain(info.name)
                        if type(name) == "string" then fn(name, tonumber(Plain(info.spellID or info.actionID))) end
                    end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        local book = BOOKTYPE_SPELL or "spell"
        for tab = 1, tonumber(Call(GetNumSpellTabs)) or 0 do
            local _, _, off, num = Call(GetSpellTabInfo, tab)
            off = tonumber(off) or 0
            for i = off + 1, off + math.min(tonumber(num) or 0, 500) do
                local kind, id = Call(GetSpellBookItemInfo, i, book)
                if kind ~= "FUTURESPELL" then
                    local name = Call(GetSpellBookItemName, i, book)
                    if type(name) == "string" then fn(name, tonumber(id)) end
                end
            end
        end
    end
end
-- town -> the portal you know to it (its spell id): by its id, else your spellbook's "Portal: <town>"
local learned
function P.Learned()
    if learned then return learned end
    local out, mine = {}, {}
    for _, t in ipairs(P.Towns()) do
        mine[t[1]] = true
        if Known(t[2]) then out[t[1]] = t[2] end
    end
    ForBook(function(name, id)
        local town = name:match("^Portal:%s*(.+)$")
        if town and mine[town] and not out[town] and id then out[town] = id end
    end)
    learned = out
    return out
end
function P.Forget() learned = nil end
-- the towns you have a portal to, in the game's order
local function MyTowns()
    local out, l = {}, P.Learned()
    for _, t in ipairs(P.Towns()) do if l[t[1]] then out[#out + 1] = t[1] end end
    return out
end
local function Runes()
    local n = Call(C_Item and C_Item.GetItemCount, RUNE) or Call(GetItemCount, RUNE)
    return tonumber(n) or 0
end

-- ---------------------------------------------------------------- money
function P.Money(c)
    c = math.floor(tonumber(c) or 0)
    local g, s, k = math.floor(c / 10000), math.floor(c % 10000 / 100), c % 100
    local t = {}
    if g > 0 then t[#t + 1] = g .. "g" end
    if s > 0 then t[#t + 1] = s .. "s" end
    if k > 0 or #t == 0 then t[#t + 1] = k .. "c" end
    return table.concat(t, " ")
end
-- "1g 50s", "1.5g", "75s", "2" (gold) -> copper; blank: nil
function P.ParseMoney(text)
    text = tostring(text or ""):lower():gsub(",", ".")
    local total, any = 0, false
    for n, u in text:gmatch("(%d+%.?%d*)%s*([gsc]?)") do
        n = tonumber(n)
        if n then any = true; total = total + n * (u == "s" and 100 or u == "c" and 1 or 10000) end
    end
    return any and math.floor(total + 0.5) or nil
end
local function Price() local p = tonumber(Opt("sellPrice", nil)); return p and p > 0 and p or nil end

-- ---------------------------------------------------------------- your group, the list
local function InGroupWith(name)
    if Call(IsInGroup) ~= true then return false end
    for _, n in ipairs({ name, Short(name) }) do
        if Call(UnitInParty, n) or Call(UnitInRaid, n) then return true end
    end
    return false
end
P.InGroupWith = InGroupWith
local function CanInvite()
    if Call(IsInGroup) ~= true then return true end
    local n = tonumber(Call(GetNumGroupMembers)) or 0
    local lead = Call(UnitIsGroupLeader, "player") == true or Call(UnitIsGroupAssistant, "player") == true
    if Call(IsInRaid) == true then return lead and n < 40 end
    return lead and n < 5
end
local function Find(name)
    local s = Short(name):lower()
    for i, e in ipairs(P.list) do if Short(e.name):lower() == s then return e, i end end
end
P.Find = Find
-- your "Don't sell to" list: [short name, small letters] = { name, why, t }
function P.Block()
    local d = db()
    if not d then return {} end
    if type(d.sellBlock) ~= "table" then d.sellBlock = {} end
    return d.sellBlock
end
function P.Blocked(name) return P.Block()[Short(name):lower()] end
function P.SetBlocked(name, why)
    name = Short(tostring(name or "")):gsub("%s+", "")
    if name == "" then return end
    if why == false then P.Block()[name:lower()] = nil
    else
        P.Block()[name:lower()] = { name = name, why = (why and why ~= "") and why or nil, t = time and time() or 0 }
        local _, i = Find(name)
        if i then table.remove(P.list, i) end
    end
    P.Refresh()
    if ns.RefreshSellPage then ns.RefreshSellPage() end
end
-- the sales noted: { n, d (town), t (time()), c (paid, copper) }, newest last
function P.Log()
    local d = db()
    if not d then return {} end
    if type(d.sellLog) ~= "table" then d.sellLog = {} end
    return d.sellLog
end

-- ---------------------------------------------------------------- sending (or, in test mode, saying)
local function Do(kind, name, text)
    if Opt("sellTest", false) == true then
        Say("|cffaaaaaa[test – not sent]|r " .. (kind == "invite" and ("invite " .. Short(name))
            or ("whisper " .. Short(name) .. ": \"" .. tostring(text) .. "\"")))
        return true
    end
    if kind == "invite" then
        local f = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
        return f ~= nil and (pcall(f, name)) or false
    end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    return send ~= nil and (pcall(send, text, "WHISPER", nil, name)) or false
end
local function Here()
    local z = Call(GetRealZoneText)
    if type(z) ~= "string" or z == "" then z = Call(GetZoneText) end
    local sz = Call(GetSubZoneText)
    if type(z) ~= "string" or z == "" then return nil end
    if type(sz) == "string" and sz ~= "" and sz ~= z then return z .. " (" .. sz .. ")" end
    return z
end
-- what they're told: how = "sent" (invited now), "in" (in your group), "later" (couldn't invite now)
function P.Quote(e, how)
    local price, here = Price(), Here()
    local inv = how == "sent" and "invite sent" or how == "in" and "you're in my group" or "I'll invite you in a moment"
    if e.town then
        return ("Portal to %s%s – %s%s"):format(e.town, price and (" for " .. P.Money(price)) or "", inv,
            here and (". I'm in " .. here .. ".") or ".")
    end
    local t = MyTowns()
    local list = #t > 1 and (table.concat(t, ", ", 1, #t - 1) .. " or " .. t[#t]) or (t[1] or "?")
    return ("Portal – where to? %s%s – %s."):format(list, price and (", " .. P.Money(price) .. " each") or "", inv)
end
-- by itself: the invite and the whisper (once per player in 5 minutes; again when they've said where to)
function P.Auto(e)
    if e.fake or Opt("sellAuto", true) == false or not Selling() then return end
    if #MyTowns() == 0 or (e.town and not P.Learned()[e.town]) then return end
    local now = GetTime()
    local inGroup = InGroupWith(e.name)
    local how = inGroup and "in" or "later"
    if not inGroup and (not e.inv or now - e.inv >= INVITE_AGAIN) and CanInvite() then
        if Do("invite", e.name) then e.inv = now; how = "sent" end
    elseif not inGroup and e.inv and now - e.inv < INVITE_AGAIN then
        how = "sent"
    end
    if not e.told or now - e.told >= TELL_AGAIN or (e.asked and e.town) then
        Do("whisper", e.name, P.Quote(e, how))
        e.told = now
        e.asked = (not e.town) or nil
    end
end

-- ---------------------------------------------------------------- hearing them
function P.Heard(msg, sender, whisper)
    if not Selling() or InInstance() then return end
    msg, sender = Plain(msg), Plain(sender)
    if type(msg) ~= "string" or type(sender) ~= "string" or sender == "" or #msg > 255 or #sender > 60 then return end
    if ns.IsMe and ns.IsMe(sender) then return end
    if P.Blocked(sender) then return end
    local e = Find(sender)
    local req, town = P.Parse(msg, whisper)
    if e and whisper and not town then town = P.Town(Words(msg), true) end   -- (their answer to "where to?": "IF")
    if not (req or (e and town)) then return end
    if town and not P.Learned()[town] then
        if not e then return end   -- (a town whose portal you don't know: not yours to sell)
        town = nil
    end
    local now = GetTime()
    if not e then
        if #P.list >= MAX_LIST then   -- (full: the oldest not in your group makes room)
            for i, o in ipairs(P.list) do if not InGroupWith(o.name) then table.remove(P.list, i) break end end
            if #P.list >= MAX_LIST then return end
        end
        e = { name = sender, t0 = now }
        P.list[#P.list + 1] = e
        if Opt("sellSound", true) ~= false and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081) end
    end
    e.t = now
    if town and town ~= e.town then e.town = town; e.served = nil end
    P.Auto(e)
    P.Refresh()
end
-- you cast a portal: its buyers' rows faint for a minute, then they go – noted as sales
function P.Cast(id)
    id = tonumber(Plain(id))
    if not id then return end
    local town
    for t, sid in pairs(P.Learned()) do if sid == id then town = t end end
    if not town then
        local n = SpellName(id)
        town = n and n:match("^Portal:%s*(.+)$")
    end
    if not town then return end
    local now = GetTime()
    P.up[town] = now + PORTAL_UP
    local log = P.Log()
    for _, e in ipairs(P.list) do
        if e.town == town and not e.served and not e.fake then
            e.served = now
            e.entry = { n = Short(e.name), d = town, t = time and time() or 0, c = e.paid or 0 }
            log[#log + 1] = e.entry
        end
    end
    while #log > LOG_MAX do table.remove(log, 1) end
    P.Refresh()
    if ns.RefreshSellPage then ns.RefreshSellPage() end
end
-- a trade done: what a buyer gave you (before the portal or after it, within 10 minutes)
function P.Paid(name, copper)
    copper = tonumber(Plain(copper)) or 0
    if not name or copper <= 0 then return end
    local e = Find(name)
    if e then
        e.paid = (e.paid or 0) + copper
        if e.entry then e.entry.c = e.paid end
    else
        local log, now = P.Log(), time and time() or 0
        for i = #log, 1, -1 do
            local s = log[i]
            if now - (s.t or 0) > PAID_WITHIN then break end
            if s.n and s.n:lower() == Short(name):lower() then s.c = (s.c or 0) + copper; e = s break end
        end
        if not e then return end
    end
    Say(("Portal seller: %s paid %s."):format(Short(name), P.Money(copper)))
    P.Refresh()
    if ns.RefreshSellPage then ns.RefreshSellPage() end
end
-- the old ones off: served a minute ago, or not heard from for 3 minutes (and not in your group)
function P.Sweep()
    local now = GetTime()
    for i = #P.list, 1, -1 do
        local e = P.list[i]
        if (e.served and now - e.served >= PORTAL_UP) or (not e.served and now - (e.t or 0) >= FORGET and not InGroupWith(e.name)) then
            table.remove(P.list, i)
        end
    end
    for town, t in pairs(P.up) do if t <= now then P.up[town] = nil end end
    P.Refresh()
end
function P.Remove(e)
    for i, o in ipairs(P.list) do if o == e then table.remove(P.list, i) break end end
    P.Refresh()
end

-- ---------------------------------------------------------------- the panel
local panel, rows, label, pending = nil, {}, nil, false
local function Visible()
    if not Enabled() then return false end
    if Moving() then return true end
    return Selling() and not InInstance()
end
local function Ago(t)
    local s = math.max(0, math.floor(GetTime() - (t or GetTime())))
    return s < 60 and (s .. "s") or (math.floor(s / 60) .. "m")
end
local function Title() return "|cffffd100Portal seller|r · drag to move · wheel: size" end
local function RowTip(self)
    local e = self.e
    if not e then return end
    local K = ns.Kit
    local spell = e.town and P.Learned()[e.town]
    K.Tip(self, Short(e.name) .. "  ›  " .. (e.town or "where to?"),
        spell and ("Click: " .. (SpellName(spell) or ("Portal: " .. e.town))) or "They haven't said where to yet.",
        "Right-click: invite, the price again, take it off, don't sell to them",
        e.paid and ("|cffffd100Paid " .. P.Money(e.paid) .. "|r") or nil)
end
local function RowMenu(self)
    local e = self.e
    if not (e and ns.ShowMenu) then return end
    local items = {}
    if not InGroupWith(e.name) then items[#items + 1] = { "Invite", function() if Do("invite", e.name) then e.inv = GetTime() end; P.Refresh() end } end
    items[#items + 1] = { "Whisper the price again", function()
        Do("whisper", e.name, P.Quote(e, InGroupWith(e.name) and "in" or e.inv and "sent" or "later")); e.told = GetTime()
    end }
    items[#items + 1] = { "Done – take it off", function() P.Remove(e) end }
    items[#items + 1] = { "|cffff6060Don't sell to " .. Short(e.name) .. "|r", function() P.SetBlocked(e.name, "from the list") end }
    ns.ShowMenu(self, Short(e.name), items)
end
local function Build()
    local K = ns.Kit
    panel = CreateFrame("Frame", "WatchXSell", UIParent)
    panel:SetSize(W, TOP + ROW_H + 6)
    panel:SetFrameStrata("MEDIUM")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:EnableMouse(true)
    panel:SetScale(K.ClampScale(Opt("sellScale", 1)))
    K.LoadPoint(panel, "sellPoint", { "CENTER", "CENTER", -330, 120 })
    if K.Backdrop(panel, { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } }) then
        panel:SetBackdropColor(K.BG[1], K.BG[2], K.BG[3], K.BG[4] or 0.92)
        panel:SetBackdropBorderColor(K.EDGE[1], K.EDGE[2], K.EDGE[3], 1)
    end
    panel.icon = panel:CreateTexture(nil, "ARTWORK")
    panel.icon:SetSize(16, 16)
    panel.icon:SetPoint("TOPLEFT", panel, "TOPLEFT", 8, -6)
    panel.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    panel.icon:SetTexture("Interface\\Icons\\Spell_Arcane_PortalIronForge")
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if ns.TitleFont then ns.TitleFont(panel.title, 13) end
    panel.title:SetPoint("LEFT", panel.icon, "RIGHT", 6, 0)
    panel.stop = K.CloseX(panel, function() P.SetSelling(false) end)
    panel.stop:ClearAllPoints()
    panel.stop:SetPoint("TOPRIGHT", panel, "TOPRIGHT", 0, 0)
    panel.stop:SetScript("OnEnter", function(self) K.Tip(self, "Stop selling", "/wx sell starts it again (or right-click the teleports button).") end)
    panel.stop:SetScript("OnLeave", GameTooltip_Hide)
    panel.runes = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.runes:SetPoint("RIGHT", panel.stop, "LEFT", 0, 0)
    panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.empty:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -TOP - 5)
    panel.empty:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
    panel.empty:SetJustifyH("LEFT")
    panel.empty:SetText("Listening for portal requests…")
    panel:SetScript("OnEnter", function(self)
        if Moving() then return end
        K.Tip(self, "Portal seller", "Who wants a portal, from Say, Yell, whispers and your channels.",
            "Click a row: that portal (your click casts it). Right-click: invite, the price again, take it off.",
            "|cff999999Shift-drag: move it · Settings > Portal seller|r")
    end)
    panel:SetScript("OnLeave", GameTooltip_Hide)
    for i = 1, MAX_ROWS do
        local r = CreateFrame("Button", "WatchXSellRow" .. i, panel, "SecureActionButtonTemplate")
        r:SetHeight(ROW_H - 2)
        r:SetPoint("TOPLEFT", panel, "TOPLEFT", 6, -TOP - (i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, -TOP - (i - 1) * ROW_H)
        r:RegisterForClicks("AnyUp")
        r:SetAttribute("useOnKeyDown", false)
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.bg:SetColorTexture(1, 1, 1, 0.05)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.14)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT", r, "LEFT", 3, 0)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.info = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.info:SetPoint("RIGHT", r, "RIGHT", -5, 0)
        r.info:SetJustifyH("RIGHT")
        r.info:SetWordWrap(false)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetPoint("RIGHT", r.info, "LEFT", -6, 0)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r:SetScript("OnEnter", RowTip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("PostClick", function(self, button)
            if button == "RightButton" then RowMenu(self)
            elseif self.e and not self.e.town then Say("Portal seller: " .. Short(self.e.name) .. " hasn't said where to yet.") end
        end)
        r:Hide()
        rows[i] = r
    end
    -- moving: Unlock bars (drag, the wheel), or Shift-drag any time
    panel:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(panel) end
    panel:SetScript("OnDragStart", function(self)
        if Fight() then return end
        if Moving() or IsShiftKeyDown() then self.dragging = true; self:StartMoving() end
    end)
    panel:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "sellPoint")
    end)
    panel:SetScript("OnMouseWheel", function(self, delta)
        if not Moving() or Fight() then return end
        K.Rescale(self, "sellScale", delta)
        K.SavePoint(self, "sellPoint")
    end)
    panel:EnableMouseWheel(false)
    panel:Hide()
end
-- the words on it (these may change in a fight too)
function P.Texts()
    if not panel then return end
    local now, l = GetTime(), P.Learned()
    panel.title:SetText("Portals" .. (Opt("sellTest", false) == true and "  |cffffd100TEST|r" or ""))
    local n = Runes()
    panel.runes:SetText((n > 0 and "|cffd0d0d0" or "|cffff5050") .. n .. " rune" .. (n == 1 and "" or "s") .. "|r")
    for _, r in ipairs(rows) do
        local e = r.e
        if e then
            r.name:SetText(Short(e.name) .. "  |cffffd100›|r  " .. (e.town or "|cff999999where to?|r"))
            local up = e.town and P.up[e.town]
            up = up and up > now and up or nil
            local info
            if up then info = "|cff40ff40portal up|r " .. math.ceil(up - now) .. "s"
            elseif e.paid then info = "|cffffd100paid " .. P.Money(e.paid) .. "|r"
            elseif InGroupWith(e.name) then info = "|cff40ff40in group|r"
            elseif e.inv then info = "|cffaaaaaainvited|r"
            else info = "|cffaaaaaa" .. Ago(e.t0) .. "|r" end
            r.info:SetText(info)
            r:SetAlpha((up or e.served) and 0.5 or 1)
            r.icon:SetTexture(SpellIcon(e.town and l[e.town]))
        end
    end
    panel.empty:SetShown(#P.list == 0)
end
-- the rows and their spells (out of a fight: the game won't let addons change spell buttons in one)
function P.Refresh()
    if not panel then
        if not Visible() then return end
        Build()
    end
    if Fight() then pending = true; P.Texts() return end
    pending = false
    local show = Visible()
    panel:SetShown(show)
    if not show then return end
    local l = P.Learned()
    local n = 0
    for i, r in ipairs(rows) do
        local e = P.list[i]
        r.e = e
        if e then
            n = i
            local spell = e.town and l[e.town]
            r:SetAttribute("type1", spell and "spell" or nil)
            r:SetAttribute("spell1", spell and (SpellName(spell) or spell) or nil)
            r:Show()
        else
            r:SetAttribute("type1", nil)
            r:SetAttribute("spell1", nil)
            r:Hide()
        end
    end
    panel:SetHeight(TOP + math.max(1, n) * ROW_H + 6)
    P.Texts()
end
-- Unlock bars: shown (a mage's, with it switched on) to move and size it
function ns.SellMove(on)
    if on then
        if not Enabled() then return end
        if not panel then Build() end
        P.Refresh()
        panel:EnableMouseWheel(true)
        if ns.Kit and ns.Kit.MakeLabel then
            label = label or ns.Kit.MakeLabel("WatchXSellLabel")
            label:Set(panel, Title())
        end
    elseif panel then
        if panel.dragging then panel.dragging = nil; panel:StopMovingOrSizing() end
        panel:EnableMouseWheel(false)
        if label then label:Hide() end
        P.Refresh()
    end
end

-- ---------------------------------------------------------------- on, off
local CHAT = { CHAT_MSG_SAY = false, CHAT_MSG_YELL = false, CHAT_MSG_WHISPER = true, CHAT_MSG_CHANNEL = false }
local ev = CreateFrame("Frame")
local ticker
function P.SetSelling(v, quiet)
    if v and not Mage() then Say("Portal seller: for mages.") return end
    if v and not Enabled() then Say("Portal seller: switched off – Settings > Portal seller.") return end
    v = v and true or false
    local was = P.on
    P.on = v
    for e in pairs(CHAT) do
        if v then pcall(ev.RegisterEvent, ev, e) else pcall(ev.UnregisterEvent, ev, e) end
    end
    if v and not ticker and C_Timer and C_Timer.NewTicker then
        ticker = C_Timer.NewTicker(5, function() ns.Safe("portal seller", P.Sweep) end)
    elseif not v and ticker then
        ticker:Cancel(); ticker = nil
    end
    if not v then wipe(P.list); wipe(P.up) end
    P.Forget()
    P.Refresh()
    if ns.RefreshSellPage then ns.RefreshSellPage() end
    if quiet or was == v then return end
    if v then
        local t = MyTowns()
        Say("Portal seller: |cff40ff40on|r – listening for portal requests (say, yell, whispers, your channels)"
            .. (#t > 0 and (": " .. table.concat(t, ", ")) or " – |cffff6060you know no portal yet|r")
            .. (Price() and (", " .. P.Money(Price())) or "") .. "."
            .. (Opt("sellTest", false) == true and " |cffffd100Test mode: nothing is sent.|r" or ""))
    else
        Say("Portal seller: |cffff6060off|r.")
    end
end
function P.Toggle() P.SetSelling(not P.on) end
ns.SellToggle = function() ns.Safe("portal seller", P.Toggle) end

local trade
if not (ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")) then   -- (yours only)
    pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_SUCCEEDED")
end
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE",
    "TRADE_SHOW", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "UI_INFO_MESSAGE", "MERCHANT_SHOW",
    "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "BAG_UPDATE_DELAYED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local function TradeMoney()
    if trade then trade.money = tonumber(Call(GetTargetTradeMoney)) or trade.money end
end
-- the vendor's price for one Rune of Portals
local function RunePrice()
    local n = tonumber(Call(GetMerchantNumItems)) or 0
    for i = 1, math.min(n, 200) do
        if tonumber(Call(GetMerchantItemID, i)) == RUNE then
            local price, qty
            local info = C_MerchantFrame and C_MerchantFrame.GetItemInfo and Call(C_MerchantFrame.GetItemInfo, i)
            if type(info) == "table" then price, qty = Plain(info.price), Plain(info.stackCount)
            else
                local ok, _, _, p, q = pcall(GetMerchantItemInfo, i)
                if ok then price, qty = Plain(p), Plain(q) end
            end
            price, qty = tonumber(price), tonumber(qty) or 1
            if price and price > 0 then db().sellRune = math.floor(price / math.max(1, qty) + 0.5); db().sellRuneAt = time and time() or 0 end
            if ns.RefreshSellPage then ns.RefreshSellPage() end
            return
        end
    end
end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
    if not db() then return end
    if CHAT[event] ~= nil then
        ns.Safe("portal seller", P.Heard, a1, a2, CHAT[event])
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        if a1 == "player" and Selling() then ns.Safe("portal seller", P.Cast, a3) end
    elseif event == "TRADE_SHOW" then
        local name = Call(UnitName, "NPC")
        trade = type(name) == "string" and { name = name, money = 0 } or nil
        TradeMoney()
    elseif event == "TRADE_MONEY_CHANGED" or event == "TRADE_ACCEPT_UPDATE" then
        TradeMoney()
    elseif event == "TRADE_CLOSED" then
        local was = trade
        if C_Timer and C_Timer.After then C_Timer.After(2, function() if trade == was then trade = nil end end) end
    elseif event == "UI_INFO_MESSAGE" then
        local msg = Plain(a2) or Plain(a1)
        if trade and ERR_TRADE_COMPLETE and msg == ERR_TRADE_COMPLETE then
            local t = trade
            trade = nil
            ns.Safe("portal seller", P.Paid, t.name, t.money)
        end
    elseif event == "MERCHANT_SHOW" then
        if Mage() then ns.Safe("portal seller", RunePrice) end
    elseif event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_TAB" then
        P.Forget()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then ns.Safe("portal seller", P.Refresh) end
    elseif event == "BAG_UPDATE_DELAYED" or event == "GROUP_ROSTER_UPDATE" then
        if panel and panel:IsShown() then ns.Safe("portal seller", P.Texts) end
    else   -- (in or out of an instance: hidden there, back after)
        ns.Safe("portal seller", P.Refresh)
    end
end)

-- /wx sell: on / off · /wx sell on|off · /wx sell test: a pretend buyer (nothing sent)
function P.Command(rest)
    rest = (rest or ""):lower()
    if rest == "on" or rest == "off" then P.SetSelling(rest == "on") return end
    if rest == "test" then
        if not Mage() then Say("Portal seller: for mages.") return end
        if not P.on then P.SetSelling(true) end
        if not P.on then return end
        local t = MyTowns()
        P.list[#P.list + 1] = { name = "Testbuyer", town = t[1], t0 = GetTime(), t = GetTime(), fake = true }
        P.Refresh()
        Say("Portal seller: a pretend buyer on the list – click it to see it cast" .. (t[1] and (" Portal: " .. t[1]) or "") .. " (nothing is sent).")
        return
    end
    P.Toggle()
end

-- ---------------------------------------------------------------- Settings > Portal seller
function ns.BuildSellSettings()
    local K = ns.Kit
    local EDGE = K.EDGE
    local page = CreateFrame("Frame", "WatchXSellOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Portal seller")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("mages: who wants a portal, from chat – a click casts it")
    local y, refresh = -50, {}
    local function check(lab, hint, key, def, after)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, lab, hint)
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            if after then after() end
            ns.RefreshSellPage()
        end)
        refresh[#refresh + 1] = function() cb:SetChecked(Opt(key, def) == true) end
        y = y - rowH
    end
    local function heading(text)
        y = y - 8
        local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        h:SetText(text)
        h:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
        y = y - 22
        return h
    end
    local function box(w, hintText)
        local e = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
        e:SetSize(w, 20)
        e:SetAutoFocus(false)
        e.hint = e:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        e.hint:SetPoint("LEFT", e, "LEFT", 2, 0)
        e.hint:SetText(hintText or "")
        e:SetScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
        e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        return e
    end
    check("Portal seller", "the panel and /wx sell – start it each time you play (/wx sell, or right-click the teleports button)",
        "sellOn", true, function() if not Opt("sellOn", true) then P.SetSelling(false, true) end; P.Refresh() end)
    local go = K.Button(page, "Start selling", 120, 22, function() P.Toggle() end)
    go:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 2)
    local state = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    state:SetPoint("LEFT", go, "RIGHT", 10, 0)
    y = y - 34
    check("Whisper and invite by itself", "your price and where you are, and an invite – once per player in 5 minutes, only for a portal you know",
        "sellAuto", true)
    check("Test mode – nothing is sent", "what would be sent is said in your chat (/wx sell test: a pretend buyer)", "sellTest", false,
        function() P.Refresh() end)
    check("A sound for a new request", "a whisper's sound", "sellSound", true)
    heading("PRICE")
    local price = box(90, "e.g. 1g")
    price:SetPoint("TOPLEFT", page, "TOPLEFT", L + 10, y)
    local function setPrice()
        local c = P.ParseMoney(price:GetText())
        db().sellPrice = c
        price:SetText(c and P.Money(c) or "")
        price:ClearFocus()
        ns.RefreshSellPage()
    end
    price:SetScript("OnEnterPressed", setPrice)
    price:SetScript("OnEditFocusLost", setPrice)
    local ph = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ph:SetPoint("LEFT", price, "RIGHT", 12, 0)
    ph:SetWidth(470)
    ph:SetJustifyH("LEFT")
    y = y - 32
    heading("YOUR OWN WORDS")
    local words = box(420, "e.g. need a ride, port me")
    words:SetPoint("TOPLEFT", page, "TOPLEFT", L + 10, y)
    local function setWords()
        local t = ns.Trim and ns.Trim(words:GetText() or "") or (words:GetText() or "")
        db().sellWords = t ~= "" and t or nil
        words:ClearFocus()
    end
    words:SetScript("OnEnterPressed", setWords)
    words:SetScript("OnEditFocusLost", setWords)
    local wh = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    wh:SetPoint("TOPLEFT", words, "BOTTOMLEFT", -6, -4)
    wh:SetText("a line with one of these is a request too – comma between them (WTB port, LF mage SW … are known already)")
    y = y - 46
    heading("DON'T SELL TO")
    local who = box(130, "Name")
    who:SetPoint("TOPLEFT", page, "TOPLEFT", L + 10, y)
    local why = box(220, "Why (for you)")
    why:SetPoint("LEFT", who, "RIGHT", 12, 0)
    local function add()
        local n = who:GetText() or ""
        if n:match("%S") then P.SetBlocked(n, why:GetText()) end
        who:SetText(""); why:SetText(""); who:ClearFocus(); why:ClearFocus()
    end
    who:SetScript("OnEnterPressed", add)
    why:SetScript("OnEnterPressed", add)
    local addB = K.Button(page, "Add", 60, 22, add)
    addB:SetPoint("LEFT", why, "RIGHT", 10, 0)
    y = y - 30
    local blockTop = y
    local blockRows, blockEmpty = {}, page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    blockEmpty:SetText("No one – never invited or whispered by WatchX: a player on this list.")
    local salesHead = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    salesHead:SetText("SALES")
    salesHead:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
    local sales = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sales:SetWidth(600)
    sales:SetJustifyH("LEFT")
    sales:SetSpacing(3)
    local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    help:SetWidth(600)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "|cffffd100HOW IT WORKS|r",
        "While you sell, WatchX reads Say, Yell, whispers and your channels: a line with WTB / LF / need / anyone … and "
            .. "port or portal (or \"mage\" and a town) is a request – \"WTB port to IF\", \"LF mage SW\". Another mage's "
            .. "\"WTS portals\" isn't. Not inside instances.",
        "The panel lists them: click one and your portal to that town is cast – the click is yours, the game's own spell "
            .. "button. Right-click: invite, the price again, take it off, don't sell to them.",
        "By itself it whispers your price and where you are, and invites – only for a portal you know, once per player "
            .. "in 5 minutes. No town said: it asks where to, and their answer fills it in.",
        "After you cast a portal its buyers' rows go faint for a minute, then go: noted as sales. A trade with one of them "
            .. "notes what they paid. Trades are always yours to accept.",
        "|cffffd100/wx sell|r – on / off  ·  |cffffd100/wx sell test|r – a pretend buyer, nothing sent",
    }, "\n"))
    local function Day(t)
        local d = date and date("*t", t) or nil
        return type(d) == "table" and ((d.year or 0) * 1000 + (d.yday or 0)) or 0
    end
    function ns.RefreshSellPage()
        if not page:IsShown() then return end
        for _, fn in ipairs(refresh) do fn() end
        go:SetText(P.on and "Stop selling" or "Start selling")
        go:SetEnabled(Mage() and Enabled() or P.on)
        local t = MyTowns()
        state:SetText(not Mage() and "|cff999999for mages|r"
            or P.on and ("|cff40ff40selling|r – " .. (#t > 0 and table.concat(t, ", ") or "|cffff6060you know no portal yet|r")
                .. "  ·  " .. Runes() .. " runes")
            or "|cff999999not selling now|r")
        if not price:HasFocus() then price:SetText(Price() and P.Money(Price()) or "") end
        if not words:HasFocus() then words:SetText(Opt("sellWords", "") or "") end
        local rune = tonumber(Opt("sellRune", nil))
        local p = Price()
        ph:SetText((rune and ("Rune of Portals: " .. P.Money(rune) .. " at the vendor"
            .. (p and ((p - rune) >= 0 and (" – you keep " .. P.Money(p - rune) .. " a portal") or " – |cffff6060less than the rune|r") or ""))
            or "a Rune of Portals' price is noted when you visit a vendor that sells them")
            .. "  ·  blank: no price in the whisper")
        -- don't sell to
        for _, r in ipairs(blockRows) do r:Hide() end
        local keys = {}
        for k in pairs(P.Block()) do keys[#keys + 1] = k end
        table.sort(keys)
        local yy = blockTop
        for i, k in ipairs(keys) do
            local r = blockRows[i]
            if not r then
                r = CreateFrame("Frame", nil, page)
                r:SetSize(560, 24)
                r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                r.text:SetPoint("LEFT", r, "LEFT", 0, 0)
                r.btn = K.Button(r, "Remove", 80, 20, function() if r.key then P.SetBlocked(r.key, false) end end)
                r.btn:SetPoint("RIGHT", r, "RIGHT", 0, 0)
                blockRows[i] = r
            end
            local b = P.Block()[k]
            r.key = k
            r.text:SetText((b.name or k) .. (b.why and ("  |cff9d9d9d– " .. b.why .. "|r") or ""))
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", page, "TOPLEFT", L + 10, yy)
            r:Show()
            yy = yy - 26
        end
        blockEmpty:ClearAllPoints()
        blockEmpty:SetPoint("TOPLEFT", page, "TOPLEFT", L + 10, yy - 2)
        blockEmpty:SetShown(#keys == 0)
        if #keys == 0 then yy = yy - 20 end
        -- sales
        yy = yy - 14
        salesHead:ClearAllPoints()
        salesHead:SetPoint("TOPLEFT", page, "TOPLEFT", L, yy)
        yy = yy - 22
        local log, now = P.Log(), time and time() or 0
        local today, n, all, an = 0, 0, 0, 0
        for _, s in ipairs(log) do
            an, all = an + 1, all + (s.c or 0)
            if Day(s.t) == Day(now) then n, today = n + 1, today + (s.c or 0) end
        end
        local lines = { ("Today: %d portal%s · %s paid     All: %d · %s"):format(n, n == 1 and "" or "s", P.Money(today), an, P.Money(all)) }
        for i = #log, math.max(1, #log - 7), -1 do
            local s = log[i]
            lines[#lines + 1] = ("|cffaaaaaa%s|r  %s › %s  %s"):format(date and date("%d.%m %H:%M", s.t) or "", s.n or "?", s.d or "?",
                (s.c or 0) > 0 and ("|cffffd100" .. P.Money(s.c) .. "|r") or "|cff999999no trade seen|r")
        end
        if #log == 0 then lines[#lines + 1] = "|cff999999None yet.|r" end
        sales:SetText(table.concat(lines, "\n"))
        sales:ClearAllPoints()
        sales:SetPoint("TOPLEFT", page, "TOPLEFT", L + 10, yy)
        yy = yy - #lines * 16 - 16
        help:ClearAllPoints()
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, yy)
        page.contentH = -yy + 200
    end
    page:SetScript("OnShow", ns.RefreshSellPage)
    page.contentH = 900
    ns.AddTab("sell", page, true)
end
