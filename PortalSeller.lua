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
local W, ROW_H, TOP = 240, 24, 30
-- the look's accent as a colour code (read as it's drawn: the look is set as the settings load)
local function AC()
    local a = ns.C and ns.C.accent or { 1, 0.82, 0 }
    return ("|cff%02x%02x%02x"):format(math.floor(a[1] * 255), math.floor(a[2] * 255), math.floor(a[3] * 255))
end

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
local AD = { "wts", "selling", "sell", "sale", "service", "services", "rune", "runes",
    "lfw", "mats", "fee", "fees", "offering", "providing", "cheap" }   -- another mage's ad; the reagent

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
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
local PARTS = {}   -- a town's name or short name -> its words (split once: this runs for every chat line while you sell)
function P.Town(list, loose)
    local best, at, afterTo
    for _, t in ipairs(P.Towns()) do
        for _, a in ipairs(t[3]) do
            local parts = PARTS[a]
            if not parts then
                parts = {}
                for w in a:gmatch("%S+") do parts[#parts + 1] = w end
                PARTS[a] = parts
            end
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
local phrasesOf, phrases   -- (the setting's text they were made from: made again only when that changes)
function P.Phrases()
    local text = tostring(Opt("sellWords", "") or "")
    if phrasesOf == text and phrases then return phrases end
    local out = {}
    for ph in text:gmatch("[^,;\n]+") do
        local w = table.concat(Words(ph), " ")
        if w ~= "" then out[#out + 1] = w end
    end
    phrasesOf, phrases = text, out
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
            local ok, _, _, off, num = pcall(GetSpellTabInfo, tab)   -- (not Call: that gives three answers, and the count is the fourth)
            off = ok and tonumber(Plain(off)) or 0
            num = ok and Plain(num) or nil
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
-- the town of your side you're standing in (Stormwind City: Stormwind), or nil – its portal isn't for sale there
function P.InTown()
    local z = Call(GetRealZoneText)
    if type(z) ~= "string" or z == "" then z = Call(GetZoneText) end
    if type(z) ~= "string" or z == "" then return nil end
    z = z:lower()
    for _, t in ipairs(P.Towns()) do
        local n = t[1]:lower()
        if z == n or z:sub(1, #n + 1) == n .. " " then return t[1] end
    end
end
-- the towns you sell a portal to here: the ones you know, in the game's order – not the one you're in (in
-- Darnassus: Stormwind and Ironforge; in Ironforge: Stormwind and Darnassus)
local function MyTowns()
    local out, l, here = {}, P.Learned(), P.InTown()
    for _, t in ipairs(P.Towns()) do if l[t[1]] and t[1] ~= here then out[#out + 1] = t[1] end end
    return out
end
P.MyTowns = MyTowns
function P.Sellable(town) return town ~= nil and P.Learned()[town] ~= nil and town ~= P.InTown() end
-- what you sell here, in words: "Stormwind, Darnassus (you're in Ironforge)"
function P.OfferText()
    local t, here = MyTowns(), P.InTown()
    local s = #t > 0 and table.concat(t, ", ")
        or next(P.Learned()) and "|cffff6060no portal to sell from here|r" or "|cffff6060you know no portal yet|r"
    return s .. ((here and P.Learned()[here]) and (" |cffaaaaaa(you're in " .. here .. ")|r") or "")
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
    if k > 0 then t[#t + 1] = k .. "c" end
    return #t > 0 and table.concat(t, " ") or "0g"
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
-- (Forever's names have a space – "Moms Mistake": the key without it, so "MomsMistake" typed matches too)
local function BlockKey(name) return (Short(tostring(name or "")):lower():gsub("%s+", "")) end
function P.Blocked(name) return P.Block()[BlockKey(name)] end
function P.SetBlocked(name, why)
    name = Short(tostring(name or "")):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
    if name == "" then return end
    local key = BlockKey(name)
    if why == false then P.Block()[key] = nil
    else
        P.Block()[key] = { name = name, why = (why and why ~= "") and why or nil, t = time and time() or 0 }
        for i = #P.list, 1, -1 do   -- off the list – every line of theirs – and their ledger rows closed
            local e = P.list[i]
            if BlockKey(e.name) == key then
                if e.b and not (e.b.cast or e.b.gone) then e.b.off = true end
                table.remove(P.list, i)
            end
        end
        for _, b in ipairs(P.Book and P.Book() or {}) do
            if BlockKey(b.full or b.n) == key and not (b.cast or b.gone) then b.off = true end
        end
        if P.Note then P.Note("block", name, { x = (why and why ~= "") and why or nil }) end
    end
    P.Refresh()
    if P.BookRefresh then P.BookRefresh() end
    if ns.RefreshSellPage then ns.RefreshSellPage() end
end
-- the sales noted: { n, d (town), t (time()), c (paid, copper) }, newest last
function P.Log()
    local d = db()
    if not d then return {} end
    if type(d.sellLog) ~= "table" then d.sellLog = {} end
    return d.sellLog
end

-- ---------------------------------------------------------------- the ledger's book: who, what they paid, what happened
-- db.sellBook: the buyers of the last hours – { n, full, d (town), t0, at (time()), ask (their words), told, inv, grp,
-- left, gone, off, cast (time() of their portal), c (paid, copper), back (you gave them), mark (paid by your word), fake }
-- db.sellEvents: what happened – { t, k, n, d, c, g, x, test }, newest last
local BOOK_MAX, BOOK_KEEP, EVENTS_MAX, OPEN_FOR = 40, 6 * 3600, 300, 1800
local function Now() return time and time() or 0 end
local function Testing() return Opt("sellTest", false) == true end
local function Day(t)
    local d = date and date("*t", t) or nil
    return type(d) == "table" and ((d.year or 0) * 1000 + (d.yday or 0)) or 0
end
P.Day = Day
-- a line of chat as plain words: no links' codes, no colours, not too long
local function Clean(msg, max)
    max = max or 90
    msg = tostring(msg or ""):gsub("|H[^|]*|h(.-)|h", "%1"):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|", "/")
    return #msg > max and (msg:sub(1, max - 2) .. "…") or msg
end
-- what they wrote (their lines to you or in chat, newest last – at most 4): for the tooltips
local function Said(b, msg, whisper)
    local w = (whisper and "(whisper) " or "") .. Clean(msg, 180)
    b.said = type(b.said) == "table" and b.said or {}
    if b.said[#b.said] ~= w then b.said[#b.said + 1] = w end
    while #b.said > 4 do table.remove(b.said, 1) end
end
local function SaidLines(b)
    local out = {}
    for _, w in ipairs(b and type(b.said) == "table" and b.said or (b and b.ask and { b.ask } or {})) do
        out[#out + 1] = "|cffd8d8d8\"" .. w .. "\"|r"
    end
    return out
end
P.SaidLines = SaidLines
-- the money: { t, c (in: more than 0, out: less), n (who or what), x (more) }, newest last – sales, gold given back,
-- runes bought
local CASH_MAX = 500
function P.Cash()
    local d = db()
    if not d then return {} end
    if type(d.sellCash) ~= "table" then d.sellCash = {} end
    return d.sellCash
end
local function Cash(c, n, x)
    c = math.floor(tonumber(c) or 0)
    if c == 0 or not db() then return end
    local list = P.Cash()
    list[#list + 1] = { t = time and time() or 0, c = c, n = n, x = x }
    while #list > CASH_MAX do table.remove(list, 1) end
end
P.AddCash = Cash
function P.Book()
    local d = db()
    if not d then return {} end
    if type(d.sellBook) ~= "table" then d.sellBook = {} end
    return d.sellBook
end
function P.Events()
    local d = db()
    if not d then return {} end
    if type(d.sellEvents) ~= "table" then d.sellEvents = {} end
    return d.sellEvents
end
local function Note(k, name, f)
    if not db() then return end
    f = f or {}
    f.t, f.k, f.n = Now(), k, name and Short(name) or nil
    local list = P.Events()
    list[#list + 1] = f
    while #list > EVENTS_MAX do table.remove(list, 1) end
    if P.BookRefresh then P.BookRefresh() end
end
P.Note = Note
-- their row in the book: the open one (no portal yet, heard from in the last half hour) or a new one
local function BookRow(e)
    if e.b then return e.b end
    local book, s, now = P.Book(), Short(e.name):lower(), Now()
    for i = #book, 1, -1 do
        local b = book[i]
        if tostring(b.n):lower() == s and not b.cast and not b.fake == not e.fake and now - (b.at or 0) < OPEN_FOR then
            b.gone, b.off, b.left = nil, nil, nil
            e.b = b
            return b
        end
    end
    local b = { n = Short(e.name), full = e.name, t0 = now, at = now, fake = e.fake or nil }
    book[#book + 1] = b
    while #book > BOOK_MAX do table.remove(book, 1) end
    e.b = b
    return b
end
P.BookRow = BookRow
-- the newest row of that name in the last half hour (a trade after a reload: the list is gone, the book isn't)
local function BookFind(name)
    local book, s, now = P.Book(), Short(name):lower(), Now()
    for i = #book, 1, -1 do
        local b = book[i]
        if now - (b.at or 0) <= OPEN_FOR and tostring(b.n):lower() == s and not b.fake then return b end
    end
end
local function Paid(b) return (b.c or 0) > 0 or b.mark == true end
-- where they are: the words for a row of the ledger
function P.Status(b)
    if b.cast then return Paid(b) and "|cff40ff40ported · paid|r" or "|cffff5050ported · not paid|r" end
    if Paid(b) then return "|cffffd100paid · no portal yet|r" end
    if b.off then return "|cff9d9d9dtaken off|r" end
    if b.gone then return "|cff9d9d9dgone|r" end
    if b.left then return "|cffff9040left your group|r" end
    if b.grp then return "|cff40ff40in your group|r" end
    if b.inv then return "|cffd0d0d0invited|r" end
    if b.told then return "|cffd0d0d0whispered|r" end
    return "|cffd0d0d0asked|r"
end
local function Open(b) return not (b.cast or b.gone or b.off) end
-- joined, left: noted (the half hour after they asked, and the minutes after their portal)
function P.Roster()
    local now = Now()
    for _, b in ipairs(P.Book()) do
        if not b.fake and now - (b.at or 0) < OPEN_FOR and (not b.cast or now - b.cast < 300) then
            local g = InGroupWith(b.full or b.n)
            if g and not b.grp then
                b.grp, b.left = true, nil
                Note("join", b.n)
            elseif not g and b.grp then
                b.grp = nil
                b.left = not b.cast or nil
                Note("leave", b.n, { x = (not b.cast) and "no portal yet" or nil })
            end
        end
    end
end

-- ---------------------------------------------------------------- sending (or, in test mode, saying)
local function Do(kind, name, text)
    if Opt("sellTest", false) == true then
        Say("|cffaaaaaaIn test mode nothing is sent.|r " .. (kind == "invite" and ("WatchX would invite " .. Short(name) .. ".")
            or ("WatchX would whisper " .. Short(name) .. " \"" .. tostring(text) .. "\"")))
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
-- an invite, a whisper: sent (or, in test mode, said) – and noted in the ledger
-- when each player was last whispered and invited, by name: a row that left the list (not heard from, the list full,
-- taken off, selling stopped and started) and comes back is not whispered and invited again at once
P.last = {}
local function Last(name)
    local k = Short(name):lower()
    local l = P.last[k]
    if not l then l = {}; P.last[k] = l end
    return l
end
local function Invite(e)
    if not Do("invite", e.name) then return false end
    e.inv = GetTime()
    Last(e.name).inv = e.inv
    local b = BookRow(e)
    b.inv, b.at = true, Now()
    Note("inv", e.name, { test = Testing() or nil })
    return true
end
local function Tell(e, how)
    local text = P.Quote(e, how)
    Do("whisper", e.name, text)
    e.told = GetTime()
    Last(e.name).told = e.told
    local b = BookRow(e)
    b.told, b.at = true, Now()
    Note("tell", e.name, { x = text, test = Testing() or nil })
end
-- by itself: the invite and the whisper (once per player in 5 minutes; again when they've said where to)
function P.Auto(e)
    if e.fake or Opt("sellAuto", true) == false or not Selling() then return end
    if #MyTowns() == 0 or (e.town and not P.Sellable(e.town)) then return end
    local now = GetTime()
    local inGroup = InGroupWith(e.name)
    local how = inGroup and "in" or "later"
    if not inGroup and (not e.inv or now - e.inv >= INVITE_AGAIN) and CanInvite() then
        if Invite(e) then how = "sent" end
    elseif not inGroup and e.inv and now - e.inv < INVITE_AGAIN then
        how = "sent"
    end
    if not e.told or now - e.told >= TELL_AGAIN or (e.asked and e.town) then
        Tell(e, how)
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
    if e and whisper and not town and not e.town then town = P.Town(Words(msg), true) end   -- (their answer to "where to?": "IF" – only while no town is known: "wait if you can" is no new town)
    if not (req or (e and town)) then return end
    if town and not P.Sellable(town) then
        if not e then return end   -- (a town whose portal you don't know, or the one you're in: not yours to sell)
        town = nil
    end
    local now, new = GetTime(), not e
    if not e then
        if #P.list >= MAX_LIST then   -- (full: the oldest not in your group makes room)
            for i, o in ipairs(P.list) do
                if not InGroupWith(o.name) then
                    if o.b and Open(o.b) then o.b.gone = true end
                    table.remove(P.list, i)
                    break
                end
            end
            if #P.list >= MAX_LIST then return end
        end
        e = { name = sender, t0 = now }
        local l = P.last[Short(sender):lower()]   -- (on the list before, a moment ago: not told and invited again so soon)
        if l then
            if l.told and now - l.told < TELL_AGAIN then e.told = l.told end
            if l.inv and now - l.inv < INVITE_AGAIN then e.inv = l.inv end
        end
        P.list[#P.list + 1] = e
        if Opt("sellSound", true) ~= false and PlaySound then pcall(PlaySound, (SOUNDKIT and SOUNDKIT.TELL_MESSAGE) or 3081) end
    end
    e.t = now
    local moved = town and town ~= e.town
    if moved then
        e.town, e.served = town, nil
        if e.b and e.b.cast then e.b, e.entry, e.paid = nil, nil, nil end   -- (ported, and now another town: a new sale)
    end
    local b = BookRow(e)
    b.at, b.full = Now(), sender
    if moved then b.d = town end
    if new then b.ask = Clean(msg) end
    Said(b, msg, whisper)
    if new or moved then Note("ask", sender, { d = e.town, x = Clean(msg), w = whisper or nil }) end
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
    local log, names = P.Log(), {}
    for _, e in ipairs(P.list) do
        if e.town == town and not e.served then
            e.served = now
            local b = BookRow(e)
            b.cast, b.at, b.d = Now(), Now(), town
            names[#names + 1] = Short(e.name)
            if not e.fake then   -- (a pretend buyer: in the ledger, not a sale)
                e.entry = { n = Short(e.name), d = town, t = Now(), c = e.paid or 0 }
                log[#log + 1] = e.entry
            end
        end
    end
    while #log > LOG_MAX do table.remove(log, 1) end
    Note("cast", nil, { d = town, x = #names > 0 and table.concat(names, ", ") or nil })
    P.Refresh()
    if ns.RefreshSellPage then ns.RefreshSellPage() end
end
-- a trade done: what a buyer gave you (before the portal or after it, within 10 minutes) – and what you gave them.
-- Every trade while you sell is in the ledger: a buyer's, or "not a buyer".
function P.Paid(name, copper, gave)
    copper, gave = tonumber(Plain(copper)) or 0, tonumber(Plain(gave)) or 0
    if type(name) ~= "string" or name == "" then return end
    local e = Find(name)
    local b = (e and not e.fake) and BookRow(e) or BookFind(name)
    if b then
        b.at = Now()
        if copper > 0 then b.c = (b.c or 0) + copper end
        if gave > 0 then b.back = (b.back or 0) + gave end
    end
    if b or P.on then
        Note("trade", name, { c = copper > 0 and copper or nil, g = gave > 0 and gave or nil, x = (not b) and "not a buyer" or nil })
        if copper > 0 then Cash(copper, Short(name), b and (b.d and ("Portal: " .. b.d) or "a buyer") or "a trade – not a buyer") end
        if gave > 0 then Cash(-gave, Short(name), "you gave them") end
    end
    if copper <= 0 then return end
    local sale
    if e then
        e.paid = (e.paid or 0) + copper
        if e.entry then e.entry.c = e.paid end
    else
        local log, now = P.Log(), Now()
        for i = #log, 1, -1 do
            local s = log[i]
            if now - (s.t or 0) > PAID_WITHIN then break end
            if s.n and s.n:lower() == Short(name):lower() then s.c = (s.c or 0) + copper; sale = s break end
        end
    end
    if not (e or sale or b) then return end
    Say(("%s paid %s for a portal."):format(Short(name), P.Money(copper)))
    P.Refresh()
    if ns.RefreshSellPage then ns.RefreshSellPage() end
end
-- your word: paid (a trade WatchX didn't see), or not after all
function P.Mark(b, paid)
    if not b then return end
    if paid then
        b.mark = true
        if (b.c or 0) == 0 then
            b.c = Price()
            local log = P.Log()   -- (their sale too, if it's there)
            for i = #log, 1, -1 do
                local s = log[i]
                if Now() - (s.t or 0) > OPEN_FOR then break end
                if s.n and s.n:lower() == tostring(b.n):lower() and (s.c or 0) == 0 then s.c = b.c or 0; break end
            end
        end
        Note("mark", b.n)
    else
        b.mark = nil
        Note("unmark", b.n)
    end
    P.Refresh()
    if ns.RefreshSellPage then ns.RefreshSellPage() end
end
-- the old ones off: served a minute ago, or not heard from for 3 minutes (and not in your group)
function P.Sweep()
    local now = GetTime()
    for i = #P.list, 1, -1 do
        local e = P.list[i]
        if (e.served and now - e.served >= PORTAL_UP) or (not e.served and now - (e.t or 0) >= FORGET and not InGroupWith(e.name)) then
            if e.b and Open(e.b) then e.b.gone = true end
            table.remove(P.list, i)
        end
    end
    for town, t in pairs(P.up) do if t <= now then P.up[town] = nil end end
    for k, l in pairs(P.last) do   -- (both long ago: forgotten)
        if now - (l.told or -TELL_AGAIN) >= TELL_AGAIN and now - (l.inv or -TELL_AGAIN) >= TELL_AGAIN then P.last[k] = nil end
    end
    P.Roster()
    P.Refresh()
    if P.BookRefresh then P.BookRefresh() end
end
function P.Remove(e)
    for i, o in ipairs(P.list) do if o == e then table.remove(P.list, i) break end end
    if e.b and Open(e.b) then e.b.off = true; Note("drop", e.name) end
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
local function Title() return AC() .. "Portal seller|r · drag to move · wheel: size" end
local function RowTip(self)
    local e = self.e
    if not e then return end
    local K = ns.Kit
    local spell = e.town and P.Learned()[e.town]
    local lines = { spell and ("Click: " .. (SpellName(spell) or ("Portal: " .. e.town))) or "They haven't said where to yet." }
    local said = SaidLines(e.b)
    if #said > 0 then lines[#lines + 1] = AC() .. "They wrote:|r"; for _, w in ipairs(said) do lines[#lines + 1] = w end end
    if e.paid then lines[#lines + 1] = AC() .. "Paid " .. P.Money(e.paid) .. "|r" end
    lines[#lines + 1] = "|cff9d9d9dRight-click: invite, the price again, take it off, don't sell to them|r"
    K.Tip(self, Short(e.name) .. "  ›  " .. (e.town or "where to?"), unpack(lines))
end
local function RowMenu(self)
    local e = self.e
    if not (e and ns.ShowMenu) then return end
    local items = {}
    if not InGroupWith(e.name) then items[#items + 1] = { "Invite", function() Invite(e); P.Refresh() end } end
    items[#items + 1] = { "Whisper the price again", function()
        Tell(e, InGroupWith(e.name) and "in" or e.inv and "sent" or "later")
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
    K.Flat(panel, 0.96)   -- (the look's slate, rounded, a thin line round it)
    panel.icon = panel:CreateTexture(nil, "ARTWORK")
    panel.icon:SetSize(16, 16)
    panel.icon:SetPoint("TOPLEFT", panel, "TOPLEFT", 10, -8)
    panel.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    panel.icon:SetTexture("Interface\\Icons\\Spell_Arcane_PortalIronForge")
    panel.title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    if ns.TitleFont then ns.TitleFont(panel.title, 13) end
    panel.title:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
    panel.title:SetPoint("LEFT", panel.icon, "RIGHT", 7, 0)
    panel.stop = K.CloseX(panel, function() P.SetSelling(false) end)
    panel.stop:ClearAllPoints()
    panel.stop:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -2, -2)
    panel.stop:HookScript("OnEnter", function(self) K.Tip(self, "Stop selling", "/wx sell starts it again (or right-click the teleports button).") end)
    panel.stop:HookScript("OnLeave", GameTooltip_Hide)
    panel.runes = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    panel.runes:SetPoint("RIGHT", panel.stop, "LEFT", -2, 0)
    -- the ledger: who's waiting, who paid, every trade (a book in the look's lines, lit under the mouse)
    panel.book = CreateFrame("Button", nil, panel)
    panel.book:SetSize(22, 22)
    panel.book:SetPoint("RIGHT", panel.runes, "LEFT", -4, 0)
    local bh = ns.RoundBox(panel.book, 6, "HIGHLIGHT")
    bh:Fill(1, 1, 1, 0.06)
    local bi = ns.Icon(panel.book, "book", 14, ns.C.muted)
    bi:SetPoint("CENTER", panel.book, "CENTER", 0, 0)
    panel.book:SetScript("OnClick", function() ns.Safe("portal seller", P.ShowBook) end)
    panel.book:SetScript("OnEnter", function(self)
        bi:SetVertexColor(ns.C.text[1], ns.C.text[2], ns.C.text[3], 1)
        K.Tip(self, "The ledger", "Who's waiting for a portal, who paid, every trade and invite.", "|cff999999/wx sell log|r")
    end)
    panel.book:SetScript("OnLeave", function() bi:SetVertexColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3], 1); GameTooltip_Hide() end)
    panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    panel.empty:SetPoint("TOPLEFT", panel, "TOPLEFT", 12, -TOP - 5)
    panel.empty:SetPoint("RIGHT", panel, "RIGHT", -10, 0)
    panel.empty:SetJustifyH("LEFT")
    panel.empty:SetText("Listening for portal requests…")
    panel:SetScript("OnEnter", function(self)
        if Moving() then return end
        K.Tip(self, "Portal seller", "Who wants a portal, from Say, Yell, whispers and your channels.",
            "Click a row: that portal (your click casts it). Right-click: invite, the price again, take it off.",
            "The book: the ledger – who's waiting, who paid, every trade.",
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
        r.bg = ns.RoundBox(r, 6)   -- (a card under each, lit under the mouse)
        r.bg:Fill(ns.C.card[1], ns.C.card[2], ns.C.card[3], 1)
        local hl = ns.RoundBox(r, 6, "HIGHLIGHT")
        hl:Fill(1, 1, 1, 0.05)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.icon:SetPoint("LEFT", r, "LEFT", 4, 0)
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
            elseif self.e and not self.e.town then Say(Short(self.e.name) .. " hasn't said where they want to go yet.") end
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
    panel.title:SetText("Portals" .. (Opt("sellTest", false) == true and "  " .. AC() .. "TEST|r" or ""))
    local n = Runes()
    panel.runes:SetText((n > 0 and "|cffd0d0d0" or "|cffff5050") .. n .. " rune" .. (n == 1 and "" or "s") .. "|r")
    for _, r in ipairs(rows) do
        local e = r.e
        if e then
            r.name:SetText(Short(e.name) .. "  " .. AC() .. "›|r  " .. (e.town or "|cff999999where to?|r"))
            local up = e.town and P.up[e.town]
            up = up and up > now and up or nil
            local info
            if up then info = "|cff40ff40portal up|r " .. math.ceil(up - now) .. "s"
            elseif e.paid then info = AC() .. "paid " .. P.Money(e.paid) .. "|r"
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
        if Fight() then pending = true return end   -- (its rows are the game's spell buttons: made after the fight)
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

-- ---------------------------------------------------------------- sounds: an invite, a new one in your group
-- While you sell (not in an instance): someone invites you – a buyer often does – and someone joins your group (you
-- joining theirs too): each its own sound, picked in Settings > Portal seller (off there: none). One a second at most.
ns.SOUND_DEFAULTS = ns.SOUND_DEFAULTS or {}
ns.SOUND_DEFAULTS.sellInvite, ns.SOUND_DEFAULTS.sellJoin = "ready", "quest"
P.inGroup = {}
local soundAt = {}
function P.Sound(kind)
    if not (Selling() and not InInstance()) or not (ns.SoundChoice and ns.PlayChoice) then return false end
    local now = GetTime()
    if now - (soundAt[kind] or -99) < 1 then return false end
    local key = ns.SoundChoice(kind)
    if key == "off" then return false end
    soundAt[kind] = now
    return ns.PlayChoice(key)
end
-- who's in your group besides you (names), the party or the raid
function P.GroupSet()
    local out, raid = {}, Call(IsInRaid) == true
    for i = 1, raid and 40 or 4 do
        local name = Call(UnitName, (raid and "raid" or "party") .. i)
        if type(name) == "string" and name ~= "" and name ~= UNKNOWNOBJECT and not (ns.IsMe and ns.IsMe(name)) then out[name] = true end
    end
    return out
end
function P.GroupChanged(quiet)
    local now, new = P.GroupSet(), nil
    for k in pairs(now) do if not P.inGroup[k] then new = k end end
    P.inGroup = now
    if new and not quiet then P.Sound("sellJoin") end
end

-- ---------------------------------------------------------------- on, off
local CHAT = { CHAT_MSG_SAY = false, CHAT_MSG_YELL = false, CHAT_MSG_WHISPER = true, CHAT_MSG_CHANNEL = false }
local ev = CreateFrame("Frame")
local ticker
function P.SetSelling(v, quiet)
    if v and not Mage() then Say("The portal seller is only for mages.") return end
    if v and not Enabled() then Say("The portal seller is switched off. Turn it on in Settings > Portal seller.") return end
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
    if not v then
        for _, e in ipairs(P.list) do if e.b and Open(e.b) then e.b.gone = true end end
        wipe(P.list); wipe(P.up)
    end
    P.Forget()
    P.Refresh()
    if ns.RefreshSellPage then ns.RefreshSellPage() end
    if was ~= v then
        local t = v and MyTowns() or nil
        local here = v and P.InTown() or nil
        Note(v and "on" or "off", nil, { x = v and ((#t > 0 and table.concat(t, ", ") or "no portal to sell") .. (here and (" (in " .. here .. ")") or "")
            .. (Price() and (" · " .. P.Money(Price())) or "")) or nil,
            test = (v and Testing()) or nil })
        if v and Opt("sellBookOpen", false) == true then P.ShowBook(true) end   -- (only if you want it: the panel's enough; its own key – sellBook is the ledger)
    end
    if quiet or was == v then return end
    if v then
        local sell = #MyTowns() > 0 and ("You sell portals to " .. P.OfferText() .. (Price() and (" at " .. P.Money(Price()) .. " each") or "") .. ".")
            or next(P.Learned()) and "|cffff6060You have no portal to sell from here.|r" or "|cffff6060You don't know a portal yet.|r"
        Say("The portal seller is |cff40ff40on|r and listens to say, yell, whispers and your channels. " .. sell
            .. (Opt("sellTest", false) == true and " |cffffd100Test mode is on, so nothing is sent.|r" or ""))
    else
        Say("The portal seller is |cffff6060off|r.")
    end
end
function P.Toggle() P.SetSelling(not P.on) end
ns.SellToggle = function() ns.Safe("portal seller", P.Toggle) end

local trade
if not (ev.RegisterUnitEvent and pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")) then   -- (yours only)
    pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_SUCCEEDED")
end
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "GROUP_ROSTER_UPDATE", "PARTY_INVITE_REQUEST",
    "TRADE_SHOW", "TRADE_MONEY_CHANGED", "TRADE_ACCEPT_UPDATE", "TRADE_CLOSED", "UI_INFO_MESSAGE", "MERCHANT_SHOW",
    "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "BAG_UPDATE_DELAYED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
local function TradeMoney()
    if trade then
        trade.money = tonumber(Call(GetTargetTradeMoney)) or trade.money
        trade.gave = tonumber(Call(GetPlayerTradeMoney)) or trade.gave
    end
    if P.BookRefresh then P.BookRefresh() end
end
function P.Trading() return trade end
-- Runes of Portals bought (by hand or by Restock): their cost, money out
function P.Bought(i, qty)
    if not Mage() or tonumber(Call(GetMerchantItemID, i)) ~= RUNE then return end
    local price, stack
    local info = C_MerchantFrame and C_MerchantFrame.GetItemInfo and Call(C_MerchantFrame.GetItemInfo, i)
    if type(info) == "table" then price, stack = Plain(info.price), Plain(info.stackCount)
    elseif GetMerchantItemInfo then
        local ok, _, _, p, q = pcall(GetMerchantItemInfo, i)
        if ok then price, stack = Plain(p), Plain(q) end
    end
    price, stack = tonumber(price), math.max(1, tonumber(stack) or 1)
    qty = tonumber(qty) or stack
    if not price or price <= 0 or qty <= 0 then return end
    local cost = math.floor(price / stack * qty + 0.5)
    Cash(-cost, qty .. " Rune of Portals", "from a vendor")
    Note("rune", nil, { c = cost, x = qty })
end
if hooksecurefunc and BuyMerchantItem then
    hooksecurefunc("BuyMerchantItem", function(i, qty) if ns.Safe then ns.Safe("portal seller", P.Bought, i, qty) else P.Bought(i, qty) end end)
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
        trade = type(name) == "string" and { name = name, money = 0, gave = 0 } or nil
        TradeMoney()
    elseif event == "TRADE_MONEY_CHANGED" or event == "TRADE_ACCEPT_UPDATE" then
        TradeMoney()
    elseif event == "TRADE_CLOSED" then
        local was = trade
        if was then was.closed = true end
        if C_Timer and C_Timer.After then C_Timer.After(2, function() if trade == was then trade = nil; if P.BookRefresh then P.BookRefresh() end end end) end
        if P.BookRefresh then P.BookRefresh() end
    elseif event == "UI_INFO_MESSAGE" then
        local msg = Plain(a2) or Plain(a1)
        if trade and ERR_TRADE_COMPLETE and msg == ERR_TRADE_COMPLETE then
            local t = trade
            trade = nil
            ns.Safe("portal seller", P.Paid, t.name, t.money, t.gave)
        end
    elseif event == "MERCHANT_SHOW" then
        if Mage() then ns.Safe("portal seller", RunePrice) end
    elseif event == "SPELLS_CHANGED" or event == "LEARNED_SPELL_IN_TAB" then
        P.Forget()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then ns.Safe("portal seller", P.Refresh) end
    elseif event == "PARTY_INVITE_REQUEST" then   -- (someone invites you: a buyer, mostly)
        local who = Plain(a1)
        if not (type(who) == "string" and P.Blocked(who)) then ns.Safe("portal seller", P.Sound, "sellInvite") end
    elseif event == "BAG_UPDATE_DELAYED" or event == "GROUP_ROSTER_UPDATE" then
        -- (a mage's buyers joining and leaving: nothing for anyone else – it comes all the time in a battleground)
        -- (in an instance no portals are sold: the group not even looked through – its news then is a raid's, all game)
        if event == "GROUP_ROSTER_UPDATE" and Mage() and (P.on or not InInstance()) then
            ns.Safe("portal seller", P.Roster); ns.Safe("portal seller", P.GroupChanged)
        end
        if panel and panel:IsShown() then ns.Safe("portal seller", P.Texts) end
    else   -- (in or out of an instance: hidden there, back after; another town: other portals for sale)
        if event == "PLAYER_ENTERING_WORLD" then ns.Safe("portal seller", P.GroupChanged, true) end   -- (who's there already: no sound)
        ns.Safe("portal seller", P.Refresh)
        if P.BookRefresh then ns.Safe("portal seller", P.BookRefresh) end
        if ns.RefreshSellPage then ns.Safe("portal seller", ns.RefreshSellPage) end
    end
end)

-- ---------------------------------------------------------------- the ledger (a window: who, where to, paid, what happened)
-- Opens when you start selling (Settings > Portal seller), the book on the panel, /wx sell log. Its own window – not a
-- spell button, so it can open, close and change in a fight too.
local BW, CROWS, LROWS, CROW_H, LROW_H = 500, 7, 10, 18, 15
local win, cTop, lTop = nil, 0, 0
local function Clock(t) return date and tostring(date("%H:%M", t or 0)) or "" end
local function Sorted()
    local book, now, keep, out = P.Book(), Now(), {}, {}
    for _, e in ipairs(P.list) do if e.b then keep[e.b] = true end end
    for i = #book, 1, -1 do   -- (old ones go: 6 hours)
        local b = book[i]
        if not keep[b] and now - (b.at or 0) > BOOK_KEEP then table.remove(book, i) end
    end
    for _, b in ipairs(book) do out[#out + 1] = b end
    -- first the ones still waiting (paid first, then the queue's order), then the rest – newest first
    local function rank(b) if b.cast then return 3 end if Paid(b) then return 1 end if Open(b) then return 2 end return 3 end
    table.sort(out, function(a, b)
        local ra, rb = rank(a), rank(b)
        if ra ~= rb then return ra < rb end
        if ra < 3 then return (a.t0 or 0) < (b.t0 or 0) end
        return (a.at or 0) > (b.at or 0)
    end)
    return out
end
P.Sorted = Sorted
local function EventText(v)
    local n = "|cffffffff" .. tostring(v.n or "?") .. "|r"
    local k, t = v.k, nil
    if k == "on" then t = "|cff40ff40Started selling|r" .. (v.x and ("  |cff9d9d9d" .. v.x .. "|r") or "")
    elseif k == "off" then t = "|cffff6060Stopped selling|r"
    elseif k == "ask" then t = n .. (v.d and (" wants " .. AC() .. v.d .. "|r") or " wants a portal")
        .. (v.x and ("  |cff9d9d9d" .. (v.w and "(whisper) " or "") .. "\"" .. v.x .. "\"|r") or "")
    elseif k == "tell" then t = "Whispered " .. n .. (v.x and (": |cff9d9d9d" .. v.x .. "|r") or "")
    elseif k == "inv" then t = "Invited " .. n
    elseif k == "join" then t = n .. " |cff40ff40joined your group|r"
    elseif k == "leave" then t = n .. " left your group" .. (v.x and ("  |cffff9040– " .. v.x .. "|r") or "")
    elseif k == "cast" then t = "|cff80c0ffPortal: " .. tostring(v.d or "?") .. "|r"
        .. (v.x and (" – for " .. v.x) or "  |cff9d9d9d– no buyer on the list|r")
    elseif k == "trade" then
        local got, gave = v.c or 0, v.g or 0
        t = "Trade with " .. n .. ": " .. (got > 0 and (AC() .. "+" .. P.Money(got) .. "|r") or "")
            .. (gave > 0 and ((got > 0 and "  " or "") .. "|cffff6060-" .. P.Money(gave) .. " (you gave)|r") or "")
            .. ((got == 0 and gave == 0) and "|cff9d9d9dno gold|r" or "")
            .. (v.x and ("  |cffff9040(" .. v.x .. ")|r") or "")
    elseif k == "mark" then t = n .. " " .. AC() .. "marked paid|r |cff9d9d9d(by you)|r"
    elseif k == "unmark" then t = n .. " |cff9d9d9dnot paid after all (by you)|r"
    elseif k == "drop" then t = n .. " |cff9d9d9dtaken off the list|r"
    elseif k == "block" then t = n .. " |cffff6060on Don't sell to|r" .. (v.x and ("  |cff9d9d9d– " .. v.x .. "|r") or "")
    elseif k == "rune" then t = "Bought " .. tostring(v.x or "?") .. " Rune of Portals  |cffff6060-" .. P.Money(v.c or 0) .. "|r"
    else t = tostring(k) end
    return t .. (v.test and "  " .. AC() .. "(test)|r" or "")
end
P.EventText = EventText
local function CustomerTip(self)
    local b = self.b
    if not b then return end
    local K = ns.Kit
    local steps = {}
    if b.told then steps[#steps + 1] = "whispered" end
    if b.inv then steps[#steps + 1] = "invited" end
    if b.grp then steps[#steps + 1] = "in your group" elseif b.left then steps[#steps + 1] = "left your group" end
    local lines = { "Asked " .. Clock(b.t0) .. " – " .. AC() .. "they wrote:|r" }
    for _, w in ipairs(SaidLines(b)) do lines[#lines + 1] = w end
    if #lines == 1 then lines[1] = "Asked " .. Clock(b.t0) end
    if #steps > 0 then lines[#lines + 1] = table.concat(steps, " · ") end
    lines[#lines + 1] = b.cast and ("|cff80c0ffPortal " .. Clock(b.cast) .. "|r") or "No portal yet."
    lines[#lines + 1] = ((b.c or 0) > 0 and (AC() .. "Paid " .. P.Money(b.c) .. (b.mark and " (by your word)" or " (a trade)") .. "|r"))
        or (b.mark and AC() .. "Paid (by your word)|r") or "|cffff9040No payment seen.|r"
    if (b.back or 0) > 0 then lines[#lines + 1] = "|cffff6060You gave them " .. P.Money(b.back) .. "|r" end
    if P.Blocked(b.full or b.n) then lines[#lines + 1] = "|cffff6060On Don't sell to|r" end
    lines[#lines + 1] = "|cff999999Right-click: paid / not paid, don't sell to, take it off the ledger|r"
    K.Tip(self, tostring(b.n) .. "  ›  " .. (b.d or "where to?") .. (b.fake and "  " .. AC() .. "(test)|r" or ""), unpack(lines))
end
local function CustomerMenu(self)
    local b = self.b
    if not (b and ns.ShowMenu) then return end
    local items = {}
    if not Paid(b) then items[#items + 1] = { "Mark as paid" .. (Price() and (" – " .. P.Money(Price())) or ""), function() P.Mark(b, true) end }
    elseif b.mark then items[#items + 1] = { "Not paid after all", function() P.Mark(b, false) end } end
    local e = Find(b.n)
    if e and e.b == b and not b.cast then
        if not InGroupWith(e.name) then items[#items + 1] = { "Invite", function() Invite(e); P.Refresh() end } end
        items[#items + 1] = { "Whisper the price again", function() Tell(e, InGroupWith(e.name) and "in" or e.inv and "sent" or "later") end }
    end
    items[#items + 1] = { "Take it off the ledger", function()
        local book = P.Book()
        for i, o in ipairs(book) do if o == b then table.remove(book, i) break end end
        for _, o in ipairs(P.list) do if o.b == b then o.b = nil end end
        P.BookRefresh()
    end }
    if not P.Blocked(b.n) then
        items[#items + 1] = { "|cffff6060Don't sell to " .. tostring(b.n) .. "|r", function() P.SetBlocked(b.n, "from the ledger") end }
    end
    ns.ShowMenu(self, tostring(b.n), items)
end
-- a heading (Inter SemiBold 11 in the accent) and a column's head (the same in grey)
local function Heading(f, text, y)
    local h = f:CreateFontString(nil, "OVERLAY")
    ns.Font(h, "semibold", 11)
    h.wxFont = true
    h:SetPoint("TOPLEFT", f, "TOPLEFT", 18, y)
    h:SetText(text)
    h:SetTextColor(ns.C.accent[1], ns.C.accent[2], ns.C.accent[3])
    return h
end
local function Col(f, text, x, y, w, justify)
    local c = f:CreateFontString(nil, "OVERLAY")
    ns.Font(c, "semibold", 11)
    c.wxFont = true
    c:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
    c:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
    c:SetWidth(w)
    c:SetJustifyH(justify or "LEFT")
    c:SetText(text)
    return c
end
local function BuildBook()
    local K = ns.Kit
    local f = CreateFrame("Frame", "WatchXSellBook", UIParent)
    win = f
    f:SetSize(BW, 120 + CROWS * CROW_H + 34 + LROWS * LROW_H + 50)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lines up with the panel, beside it)
        K.SavePoint(self, "sellBookPoint")
    end)
    K.LoadPoint(f, "sellBookPoint", { "CENTER", "CENTER", 120, 40 })
    K.Window(f, "Portal ledger")
    tinsert(UISpecialFrames, "WatchXSellBook")   -- (Esc closes it)
    K.CloseX(f)
    f.state = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.state:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -40)
    f.state:SetWidth(BW - 36)
    f.state:SetJustifyH("LEFT")
    f.state:SetWordWrap(false)
    f.sum = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.sum:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -56)
    f.sum:SetWidth(BW - 36)
    f.sum:SetJustifyH("LEFT")
    f.sum:SetWordWrap(false)
    f.trade = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.trade:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -72)
    f.trade:SetWidth(BW - 36)
    f.trade:SetJustifyH("LEFT")
    f.trade:SetWordWrap(false)
    -- who: name, where to, where they are, what they paid
    Heading(f, "BUYERS", -94)
    local hy = -98
    Col(f, "where to", 150, hy, 90)
    Col(f, "how far", 246, hy, 150)
    Col(f, "paid", BW - 18 - 80, hy, 80, "RIGHT")
    f.rows = {}
    local list = CreateFrame("Frame", nil, f)
    list:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -114)
    list:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -114)
    list:SetHeight(CROWS * CROW_H)
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, d) cTop = math.max(0, cTop - d); P.BookRefresh() end)
    for i = 1, CROWS do
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(CROW_H - 1)
        r:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -(i - 1) * CROW_H)
        r:SetPoint("TOPRIGHT", list, "TOPRIGHT", 0, -(i - 1) * CROW_H)
        r:RegisterForClicks("AnyUp")
        if i % 2 == 0 then   -- (every other row a little lighter, as before)
            r.bg = ns.RoundBox(r, 4)
            r.bg:Fill(ns.C.row[1], ns.C.row[2], ns.C.row[3], 0.45)
        end
        local hl = ns.RoundBox(r, 4, "HIGHLIGHT")
        hl:Fill(1, 1, 1, 0.05)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.name:SetPoint("LEFT", r, "LEFT", 6, 0)
        r.name:SetWidth(130)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.town = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.town:SetPoint("LEFT", r, "LEFT", 138, 0)
        r.town:SetWidth(92)
        r.town:SetJustifyH("LEFT")
        r.town:SetWordWrap(false)
        r.st = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.st:SetPoint("LEFT", r, "LEFT", 234, 0)
        r.st:SetWidth(160)
        r.st:SetJustifyH("LEFT")
        r.st:SetWordWrap(false)
        r.paid = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.paid:SetPoint("RIGHT", r, "RIGHT", -6, 0)
        r.paid:SetWidth(80)
        r.paid:SetJustifyH("RIGHT")
        r:SetScript("OnEnter", CustomerTip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("OnClick", function(self, button) if button == "RightButton" then CustomerMenu(self) end end)
        r:Hide()
        f.rows[i] = r
    end
    f.none = list:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.none:SetPoint("TOPLEFT", list, "TOPLEFT", 6, -4)
    f.none:SetText("No one yet. Players who ask for a portal show here, with what they paid.")
    f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.more:SetPoint("TOPRIGHT", list, "BOTTOMRIGHT", -4, -2)
    -- what happened: newest first (text tabs: the one shown in the text's colour, a line in the accent under it)
    local ly = -114 - CROWS * CROW_H - 18
    local sep = f:CreateTexture(nil, "ARTWORK")
    sep:SetColorTexture(ns.C.line[1], ns.C.line[2], ns.C.line[3], 1)
    sep:SetHeight(1)
    sep:SetPoint("TOPLEFT", f, "TOPLEFT", 18, ly - 14)
    sep:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, ly - 14)
    f.view = "log"
    f.tabs = {}
    local tx = 18
    for _, t in ipairs({ { "log", "WHAT HAPPENED", 96 }, { "cash", "MONEY", 44 }, { "block", "DON'T SELL TO", 92 } }) do
        local b = CreateFrame("Button", nil, f)
        b.fs = b:CreateFontString(nil, "OVERLAY")
        ns.Font(b.fs, "semibold", 11)
        b.fs.wxFont = true
        b.fs:SetPoint("LEFT")
        b.fs:SetText(t[2])
        local w = math.max(t[3], (tonumber(b.fs:GetStringWidth()) or 0) + 2)
        b:SetSize(w, 18)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", tx, ly + 3)
        b.line = b:CreateTexture(nil, "OVERLAY")
        b.line:SetColorTexture(ns.C.accent[1], ns.C.accent[2], ns.C.accent[3], 1)
        b.line:SetHeight(2)
        b.line:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, 2)
        b.line:SetPoint("TOPRIGHT", b, "BOTTOMRIGHT", 0, 2)
        tx = tx + w + 20
        b.key = t[1]
        b:SetScript("OnClick", function(self) f.view = self.key; lTop = 0; P.BookRefresh() end)
        f.tabs[#f.tabs + 1] = b
    end
    f.lines = {}
    local log = CreateFrame("Frame", nil, f)
    log:SetPoint("TOPLEFT", f, "TOPLEFT", 12, ly - 20)
    log:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, ly - 20)
    log:SetHeight(LROWS * LROW_H)
    log:EnableMouseWheel(true)
    log:SetScript("OnMouseWheel", function(_, d) lTop = math.max(0, lTop - d * 3); P.BookRefresh() end)
    for i = 1, LROWS do
        local l = log:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", log, "TOPLEFT", 6, -(i - 1) * LROW_H)
        l:SetPoint("RIGHT", log, "RIGHT", -6, 0)
        l:SetJustifyH("LEFT")
        l:SetWordWrap(false)
        f.lines[i] = l
    end
    -- buttons
    f.go = K.Button(f, "Start selling", 120, 24, function() P.Toggle() end)
    f.go:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
    f.clear = K.Button(f, "Clear done", 100, 24, function()
        local book, keep = P.Book(), {}
        for _, e in ipairs(P.list) do if e.b then keep[e.b] = true end end
        for i = #book, 1, -1 do
            local b = book[i]
            if not keep[b] and not Open(b) and not (Paid(b) and not b.cast) then table.remove(book, i) end
        end
        cTop = 0
        P.BookRefresh()
    end)
    f.clear:SetPoint("LEFT", f.go, "RIGHT", 8, 0)
    f.clear:SetScript("OnEnter", function(self) K.Tip(self, "Clear done", "Clears buyers who were ported, left or were removed. Anyone who paid but got no portal stays, and so does What happened.") end)
    f.clear:SetScript("OnLeave", GameTooltip_Hide)
    f.opts = K.Button(f, "Settings", 90, 24, function() if ns.OpenWindow then ns.OpenWindow("sell") end end)
    f.opts:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 16)
    f:SetScript("OnShow", function() P.BookRefresh() end)
    f:Hide()
end
-- the window's words (only while it's open)
function P.BookRefresh()
    if not (win and win:IsShown()) then return end
    local now, t = Now(), MyTowns()
    win.state:SetText(not Mage() and "|cff999999For mages.|r"
        or P.on and ("|cff40ff40Selling|r – " .. P.OfferText()
            .. (Price() and ("  ·  " .. P.Money(Price()) .. " a portal") or "  ·  no price") .. "  ·  " .. Runes() .. " runes"
            .. (Testing() and "  " .. AC() .. "TEST – nothing is sent|r" or ""))
        or "|cff999999Not selling now|r – Start selling below, /wx sell, or right-click the teleports button")
    -- today: ported, paid, not paid, waiting
    local list = Sorted()
    local ported, got, unpaid, owed, waiting = 0, 0, 0, 0, 0
    for _, b in ipairs(list) do
        if not b.fake and Day(b.t0) == Day(now) then
            if b.cast then ported = ported + 1; if not Paid(b) then unpaid = unpaid + 1 end
            elseif Paid(b) then owed = owed + 1
            elseif Open(b) then waiting = waiting + 1 end
            got = got + (b.c or 0) - (b.back or 0)
        end
    end
    local sum = { ("Today: %d ported · %s in"):format(ported, P.Money(math.max(0, got))) }
    local runes = 0
    for _, v in ipairs(P.Cash()) do if (v.c or 0) < 0 and v.x == "from a vendor" and Day(v.t) == Day(now) then runes = runes - v.c end end
    if runes > 0 then sum[1] = sum[1] .. " · |cffff6060-" .. P.Money(runes) .. "|r runes" end
    if unpaid > 0 then sum[#sum + 1] = "|cffff5050" .. unpaid .. " ported, not paid|r" end
    if owed > 0 then sum[#sum + 1] = "|cffffd100" .. owed .. " paid, no portal yet|r" end
    if waiting > 0 then sum[#sum + 1] = waiting .. " waiting" end
    win.sum:SetText(table.concat(sum, "  ·  "))
    -- a trade open now: who, what's in it, a buyer or not
    local tr = trade
    if tr and not tr.closed then
        local e = Find(tr.name)
        local b = (e and e.b) or BookFind(tr.name)
        win.trade:SetText(AC() .. "Trading with " .. Short(tr.name) .. "|r: "
            .. ((tr.money or 0) > 0 and ("+" .. P.Money(tr.money)) or "no gold yet")
            .. ((tr.gave or 0) > 0 and ("  |cffff6060-" .. P.Money(tr.gave) .. " from you|r") or "")
            .. "  ·  " .. (b and ((b.d and ("a buyer, " .. b.d) or "a buyer") .. (b.cast and " – ported" or " – no portal yet")
                .. (Paid(b) and (", paid " .. P.Money(b.c or 0) .. " before") or ""))
                or "|cffff9040not a buyer on your list|r"))
    else
        win.trade:SetText("")
    end
    -- the buyers
    cTop = math.min(cTop, math.max(0, #list - CROWS))
    for i, r in ipairs(win.rows) do
        local b = list[cTop + i]
        r.b = b
        if b then
            r.name:SetText((b.fake and AC() or "|cffffffff") .. tostring(b.n) .. "|r  |cff9d9d9d" .. Clock(b.t0) .. "|r")
            r.town:SetText(b.d and tostring(b.d) or "|cff999999where to?|r")
            r.st:SetText(P.Status(b))
            r.paid:SetText((b.c or 0) > 0 and (AC() .. P.Money(b.c) .. "|r") or b.mark and AC() .. "yes|r"
                or (b.cast and "|cffff5050–|r" or "|cff9d9d9d–|r"))
            r:Show()
        else
            r:Hide()
        end
    end
    win.none:SetShown(#list == 0)
    local below = #list - cTop - CROWS
    win.more:SetText((cTop > 0 or below > 0) and (("%d–%d of %d · wheel"):format(cTop + 1, math.min(#list, cTop + CROWS), #list)) or "")
    -- the lower part: what happened, the money, your Don't sell to
    local C = ns.C
    for _, tb in ipairs(win.tabs) do
        local on = tb.key == win.view
        local c = on and C.text or C.muted
        tb.fs:SetTextColor(c[1], c[2], c[3])
        tb.line:SetShown(on)
    end
    local lines = P.LowerLines(win.view)
    lTop = math.min(lTop, math.max(0, #lines - LROWS))
    for i, l in ipairs(win.lines) do
        l:SetText(lines[lTop + i] or (i == 1 and "|cff999999Nothing yet.|r" or ""))
    end
    win.go:SetText(P.on and "Stop selling" or "Start selling")
    win.go:SetEnabled(Mage() and (Enabled() or P.on))
end
-- the lines of the ledger's lower part, top first: "log" (what happened, newest first), "cash" (the totals, then
-- every gold in and out, newest first), "block" (your Don't sell to, newest first)
function P.LowerLines(view)
    local out = {}
    if view == "cash" then
        local cash, today = P.Cash(), Day(Now())
        local tin, tout, ain, aout = 0, 0, 0, 0
        for _, v in ipairs(cash) do
            local c = v.c or 0
            if c > 0 then ain = ain + c else aout = aout - c end
            if Day(v.t) == today then if c > 0 then tin = tin + c else tout = tout - c end end
        end
        local function Net(a, b) local n = a - b return (n >= 0 and "|cff40ff40+" or "|cffff6060-") .. P.Money(math.abs(n)) .. "|r" end
        out[1] = ("Today: " .. AC() .. "+%s|r in · |cffff6060-%s|r out · %s"):format(P.Money(tin), P.Money(tout), Net(tin, tout))
        out[2] = ("All: " .. AC() .. "+%s|r in · |cffff6060-%s|r out · %s"):format(P.Money(ain), P.Money(aout), Net(ain, aout))
        for i = #cash, 1, -1 do
            local v = cash[i]
            local c = v.c or 0
            out[#out + 1] = "|cff9d9d9d" .. (date and tostring(date("%d.%m %H:%M", v.t or 0)) or "") .. "|r  "
                .. (c > 0 and (AC() .. "+" .. P.Money(c) .. "|r") or ("|cffff6060-" .. P.Money(-c) .. "|r"))
                .. "  " .. tostring(v.n or "") .. (v.x and ("  |cff9d9d9d– " .. v.x .. "|r") or "")
        end
        if #cash == 0 then out[3] = "|cff999999No gold in or out yet – trades with buyers and Runes of Portals bought show here.|r" end
    elseif view == "block" then
        local list = {}
        for _, v in pairs(P.Block()) do if type(v) == "table" then list[#list + 1] = v end end
        table.sort(list, function(a, b) return (a.t or 0) > (b.t or 0) end)
        for _, v in ipairs(list) do
            out[#out + 1] = "|cffff6060" .. tostring(v.name or "?") .. "|r" .. (v.why and ("  |cff9d9d9d– " .. v.why .. "|r") or "")
                .. ((v.t or 0) > 0 and date and ("  |cff9d9d9d· " .. tostring(date("%d.%m.%Y", v.t)) .. "|r") or "")
        end
        if #list == 0 then out[1] = "|cff999999No one – right-click a buyer: Don't sell to.|r"
        else out[#out + 1] = "|cff999999Take one off: Settings > Portal seller.|r" end
    else
        local ev = P.Events()
        for i = #ev, 1, -1 do out[#out + 1] = "|cff9d9d9d" .. Clock(ev[i].t) .. "|r  " .. EventText(ev[i]) end
    end
    return out
end
-- open (show = true), or open / close
function P.ShowBook(show)
    if not win then BuildBook() end
    if show == nil then show = not win:IsShown() end
    if show then cTop, lTop = 0, 0 end
    win:SetShown(show and true or false)
    if show then P.BookRefresh() end
end
ns.SellBook = function() ns.Safe("portal seller", P.ShowBook) end

-- /wx sell: on / off · /wx sell on|off · /wx sell test: a pretend buyer (nothing sent)
function P.Command(rest)
    rest = (rest or ""):lower()
    if rest == "on" or rest == "off" then P.SetSelling(rest == "on") return end
    if rest == "log" or rest == "ledger" or rest == "book" then P.ShowBook() return end
    if rest == "test" then
        if not Mage() then Say("The portal seller is only for mages.") return end
        if not P.on then P.SetSelling(true) end
        if not P.on then return end
        local t = MyTowns()
        local e = { name = "Testbuyer", town = t[1], t0 = GetTime(), t = GetTime(), fake = true }
        P.list[#P.list + 1] = e
        local b = BookRow(e)
        b.d = t[1]
        Note("ask", e.name, { d = t[1], x = "a pretend buyer", test = true })
        P.Refresh()
        Say("A pretend buyer is on the list." .. (t[1] and (" A click on it really casts Portal: " .. t[1] .. ".") or "")
            .. " No one is invited or whispered.")
        return
    end
    P.Toggle()
end

-- ---------------------------------------------------------------- Settings > Portal seller
function ns.BuildSellSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXSellOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Portal seller")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("For mages. Finds who wants a portal in chat, and a click casts it")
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
        local h = ns.SectionHead(page, L, y, text)
        y = y - 22
        return h
    end
    local function box(w, hintText)
        local e = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
        e:SetSize(w, 20)
        e:SetAutoFocus(false)
        e.hint = e:CreateFontString(nil, "OVERLAY")
        e.hint:SetFontObject(ns.FontObj("GameFontDisableSmall"))
        e.hint:SetPoint("LEFT", e, "LEFT", 2, 0)
        e.hint:SetText(hintText or "")
        e:SetScript("OnTextChanged", function(self) self.hint:SetShown((self:GetText() or "") == "") end)
        e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        return e
    end
    check("Portal seller", "Start selling each time you play, with the button below, /wx sell or a right-click on the teleports button",
        "sellOn", true, function() if not Opt("sellOn", true) then P.SetSelling(false, true) end; P.Refresh() end)
    -- selling now or not on the left, Start selling and the ledger on the right
    local right, state, goH, cy = ns.CtrlRow(page, L - 4, y + 2, "", nil, 238)
    state:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
    local ledger = K.Button(page, "The ledger", 110, 26, function() P.ShowBook(true) end)
    ledger:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
    ledger:SetScript("OnEnter", function(self) K.Tip(self, "The ledger", "Who's waiting for a portal, who paid, and every trade, invite and whisper.", "|cff999999/wx sell log|r") end)
    ledger:SetScript("OnLeave", GameTooltip_Hide)
    local go = K.Button(page, "Start selling", 120, 26, function() P.Toggle() end)
    go:SetPoint("RIGHT", ledger, "LEFT", -8, 0)
    y = y - goH - 4
    check("Whisper and invite automatically", "Whispers your price and where you are, and invites them. Only for portals you know, one whisper per player in 5 minutes",
        "sellAuto", true)
    check("Open the ledger when you start", "Opens it each time you start selling. Off, the book on the panel opens it",
        "sellBookOpen", false)
    check("Test mode", "Nothing is sent. What would be sent shows in your chat instead", "sellTest", false,
        function() P.Refresh() end)
    heading("SOUNDS")
    check("A sound for a new request", "Plays the whisper sound when someone new asks", "sellSound", true)
    -- a sound each: the list, and a button to hear it, on the right
    for _, s in ipairs({ { "sellInvite", "Someone invites you" }, { "sellJoin", "Someone joins your group" } }) do
        local kind = s[1]
        local right2, _, rowH, cy2 = ns.CtrlRow(page, L - 4, y + 2, s[2], "While you sell", 180)
        local play = K.Button(page, ">", 26, 26, function() ns.TrySound(ns.SoundChoice(kind)) end)
        play:SetPoint("TOPRIGHT", page, "TOPLEFT", right2, cy2)
        play:SetScript("OnEnter", function(self) K.Tip(self, "Play it", s[2]) end)
        play:SetScript("OnLeave", GameTooltip_Hide)
        local b = K.Button(page, "", 148, 26)
        b:SetPoint("TOPRIGHT", play, "TOPLEFT", -6, 0)
        function b.Paint()
            local cur = ns.SoundChoice(kind)
            ns.DropText(b, cur == "off" and "|cff808080Off|r" or ns.SoundLabel(cur))
        end
        b:SetScript("OnClick", function(self) ns.ToggleSoundMenu(self, kind, b.Paint) end)
        b.Paint()
        refresh[#refresh + 1] = b.Paint
        y = y - rowH
    end
    heading("PRICE")
    -- (the box on the right; what the rune costs, and so what you keep, on the left)
    local rightP, priceName, priceH, cyP = ns.CtrlRow(page, L - 4, y + 2, "Your price",
        "The rune's price shows once you visit a rune vendor. Leave it empty for no price", 120)
    local price = box(112, "e.g. 1g")
    price:SetPoint("TOPRIGHT", page, "TOPLEFT", rightP - 2, cyP - 3)
    local function setPrice()
        local c = P.ParseMoney(price:GetText())
        db().sellPrice = c
        price:SetText(c and P.Money(c) or "")
        price:ClearFocus()
        ns.RefreshSellPage()
    end
    price:SetScript("OnEnterPressed", setPrice)
    price:SetScript("OnEditFocusLost", setPrice)
    local ph = priceName.hint   -- (what's under Your price: rewritten once the rune's price is known)
    y = y - priceH
    heading("EXTRA REQUEST WORDS")
    local words = box(574, "e.g. need a ride, mage taxi")   -- (as wide as the row: to where the switches end)
    words:SetPoint("TOPLEFT", page, "TOPLEFT", L + 6, y - 3)
    local function setWords()
        local t = ns.Trim and ns.Trim(words:GetText() or "") or (words:GetText() or "")
        db().sellWords = t ~= "" and t or nil
        words:ClearFocus()
    end
    words:SetScript("OnEnterPressed", setWords)
    words:SetScript("OnEditFocusLost", setWords)
    local wh = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    wh:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 34)
    wh:SetWidth(588)
    wh:SetText("WatchX already knows \"WTB port to IF\", \"LF mage SW\" and \"need a portal\". Add other ways people ask here.\n"
        .. "Put a comma between them. A line with one of them is a request, town or not. Leave it empty for just the known ones.")
    wh:SetJustifyH("LEFT")
    wh:SetSpacing(2)
    y = y - 34 - 64
    heading("DON'T SELL TO")
    -- (the name and why on the left, Add where the switches end)
    local who = box(150, "Name")
    who:SetPoint("TOPLEFT", page, "TOPLEFT", L + 6, y - 3)
    local why = box(338, "Why (only you see it)")
    why:SetPoint("LEFT", who, "RIGHT", 14, 0)
    local function add()
        local n = who:GetText() or ""
        if n:match("%S") then P.SetBlocked(n, why:GetText()) end
        who:SetText(""); why:SetText(""); who:ClearFocus(); why:ClearFocus()
    end
    who:SetScript("OnEnterPressed", add)
    why:SetScript("OnEnterPressed", add)
    local addB = K.Button(page, "Add", 70, 26, add)
    addB:SetPoint("TOPRIGHT", page, "TOPLEFT", L + 592, y)
    y = y - 36
    local blockTop = y
    local blockRows, blockEmpty = {}, page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    blockEmpty:SetText("No one yet. Players on this list are never listed, whispered or invited.")
    local salesHead = ns.SectionHead(page, nil, nil, "SALES")
    local sales = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    sales:SetWidth(588)
    sales:SetJustifyH("LEFT")
    sales:SetSpacing(3)
    local helpHead = ns.SectionHead(page, nil, nil, "HOW IT WORKS")
    local help = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    help:SetWidth(588)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "While you sell, WatchX reads say, yell, whispers and your channels. A line like \"WTB port to IF\" or \"LF mage SW\" "
            .. "is a request, another mage's \"WTS portals\" isn't. Nothing is read inside instances.",
        "The panel lists them. Click one to cast your portal to their town. Right-click to invite them, whisper the price "
            .. "again, take them off the list or stop selling to them.",
        "When they name no town, the automatic whisper asks where to, and their answer fills it in. You never sell the town "
            .. "you're in, so in Ironforge you sell Stormwind and Darnassus.",
        "After you cast a portal, its buyers' rows fade for a minute and then go, noted as sales. A trade with one of them "
            .. "notes what they paid. You always accept trades yourself.",
        "The ledger is the book on the panel, or /wx sell log. It shows each buyer, where to, how far it got and what they "
            .. "paid. Red means ported but not paid, gold means paid but no portal yet. Right-click a buyer to mark them paid.",
        AC() .. "/wx sell|r starts or stops selling, " .. AC() .. "/wx sell log|r opens the ledger and " .. AC() .. "/wx sell test|r "
            .. "adds a pretend buyer.",
    }, "\n"))
    function ns.RefreshSellPage()
        if not page:IsShown() then return end
        for _, fn in ipairs(refresh) do fn() end
        go:SetText(P.on and "Stop selling" or "Start selling")
        go:SetEnabled(Mage() and Enabled() or P.on)
        local t = MyTowns()
        state:SetText(not Mage() and "|cff999999Only for mages|r"
            or P.on and ("|cff40ff40Selling|r " .. P.OfferText() .. ", " .. Runes() .. " runes")
            or "|cff999999Not selling now|r")
        if not price:HasFocus() then price:SetText(Price() and P.Money(Price()) or "") end
        if not words:HasFocus() then words:SetText(Opt("sellWords", "") or "") end
        local rune = tonumber(Opt("sellRune", nil))
        local p = Price()
        ph:SetText((rune and ("The rune costs " .. P.Money(rune)
            .. (p and ((p - rune) >= 0 and (", so you keep " .. P.Money(p - rune) .. " a portal") or ", |cffff6060more than your price|r") or " at the vendor"))
            or "The rune's price shows once you visit a rune vendor")
            .. ". Leave it empty for no price")
        -- don't sell to
        for _, r in ipairs(blockRows) do r:Hide() end
        local keys = {}
        for k in pairs(P.Block()) do keys[#keys + 1] = k end
        table.sort(keys)
        local yy = blockTop
        for i, k in ipairs(keys) do
            local r = blockRows[i]
            if not r then   -- (a row: the name and why on the left, Remove where the switches end)
                r = CreateFrame("Frame", nil, page)
                r:SetSize(596, 30)
                r.text = r:CreateFontString(nil, "OVERLAY")
                r.text:SetFontObject(ns.FontObj("GameFontHighlight"))
                r.text:SetPoint("LEFT", r, "LEFT", 4, 0)
                r.text:SetWidth(480); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
                r.btn = K.Button(r, "Remove", 90, 24, function() if r.key then P.SetBlocked(r.key, false) end end)
                r.btn:SetPoint("RIGHT", r, "RIGHT", 0, 0)
                blockRows[i] = r
            end
            local b = P.Block()[k]
            r.key = k
            r.text:SetText((b.name or k) .. (b.why and ("  |cffa0a0a0" .. b.why .. "|r") or ""))
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, yy)
            r:Show()
            yy = yy - 30
        end
        blockEmpty:ClearAllPoints()
        blockEmpty:SetPoint("TOPLEFT", page, "TOPLEFT", L, yy - 2)
        blockEmpty:SetShown(#keys == 0)
        if #keys == 0 then yy = yy - 20 end
        -- sales
        yy = yy - 22
        salesHead:ClearAllPoints()
        salesHead:SetPoint("TOPLEFT", page, "TOPLEFT", L, yy)
        yy = yy - 22
        local log, now = P.Log(), time and time() or 0
        local today, n, all, an = 0, 0, 0, 0
        for _, s in ipairs(log) do
            an, all = an + 1, all + (s.c or 0)
            if Day(s.t) == Day(now) then n, today = n + 1, today + (s.c or 0) end
        end
        local lines = { ("Today %d portal%s, %s paid. In all %d portal%s, %s paid"):format(n, n == 1 and "" or "s", P.Money(today),
            an, an == 1 and "" or "s", P.Money(all)) }
        for i = #log, math.max(1, #log - 7), -1 do
            local s = log[i]
            lines[#lines + 1] = ("|cffaaaaaa%s|r  %s to %s  %s"):format(date and date("%d.%m %H:%M", s.t) or "", s.n or "?", s.d or "?",
                (s.c or 0) > 0 and (AC() .. P.Money(s.c) .. "|r") or "|cff999999no trade seen|r")
        end
        if #log == 0 then lines[#lines + 1] = "|cff999999None yet.|r" end
        sales:SetText(table.concat(lines, "\n"))
        sales:ClearAllPoints()
        sales:SetPoint("TOPLEFT", page, "TOPLEFT", L, yy)
        yy = yy - #lines * 16 - 22
        helpHead:ClearAllPoints()
        helpHead:SetPoint("TOPLEFT", page, "TOPLEFT", L, yy)
        yy = yy - 22
        help:ClearAllPoints()
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L, yy)
        page.contentH = -yy + 22 + math.max(230, ns.TextH(help) or 0) + 24
        if page:GetHeight() < page.contentH then page:SetHeight(page.contentH) end   -- (grown: it scrolls that far now)
        if ns.PageCards then ns.PageCards(page) end   -- (the lists grew or shrank: the cards with them)
    end
    page:SetScript("OnShow", ns.RefreshSellPage)
    page.contentH = 900
    ns.AddTab("sell", page, true)
end
