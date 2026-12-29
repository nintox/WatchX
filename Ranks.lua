-- WatchX – new spell ranks for your action bars. After you learn a new rank (a trainer, a level), and once after
-- logging in, WatchX looks at the spells on your bars: where a button has a lower rank than the highest you know, a
-- window asks "Frostbolt Rank 5 › Rank 6?" – Yes puts the new rank on those buttons (same place, same key), No keeps
-- that rank and WatchX remembers it (this character; Settings > Spell ranks lists them, to be asked again).
--
-- Lower ranks on purpose (downranking): a spell whose highest rank is on your bars already is left alone, whatever
-- lower ranks sit beside it (a Frostbolt rank 1 for its slow next to the highest). With several ranks of a spell on
-- your bars and the highest you know on none of them, only the highest of them is offered the new rank – the lower
-- ones stay as they are. Macros are not looked at, only spells put on the bars.
--
-- Changing talent spec changes the bars and the spellbook, but isn't learning: the highest rank of each spell this
-- character has known is saved, and the window comes by itself only for a rank above that.
--
-- Forever: GetActionInfo gives a spell's first rank (since the client of 24./25. Nov 2026: OneForAll's notes, user
-- reports); the button's tooltip data names the rank it really casts, so that is read – a button it says nothing
-- about is left out, never guessed. Where the server chains two spells (Frost Armor › Ice Armor, Demon Skin › Demon
-- Armor, Lesser Heal › Heal › Greater Heal) even the tooltip data's id can be the chain's first (Ice Armor rank 3 as
-- Frost Armor rank 1): the name and rank its text shows count then, looked up in your spellbook – else left out. Right after logging in the bars can still say rank 1: the login look is done
-- twice, 12 s apart, and only what both found is shown. The bars are read a few buttons a frame (each button's tooltip
-- data costs a little); nothing runs in a fight (the game won't let addons change buttons then).
local _, ns = ...

local S = {}
ns.Ranks = S
local CHUNK = 12                                      -- spell buttons read per frame
local LOGIN_WAIT, LEARN_WAIT, CONFIRM_WAIT = 8, 3, 12
local MAX_ROWS = 8
local SPELL_TIP = Enum and Enum.TooltipDataType and Enum.TooltipDataType.Spell

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
-- a game call that may be missing, fail or answer with hidden values: its answers (hidden ones as nil)
local function Call(f, ...)
    if type(f) ~= "function" then return nil end
    local ok, a, b, c = pcall(f, ...)
    if not ok then return nil end
    return Plain(a), Plain(b), Plain(c)
end
local function On() local d = db(); return d ~= nil and d.rankCheck ~= false end
local function Fight() return InCombatLockdown and InCombatLockdown() and true or false end
local function Say(text) if ns.Print then ns.Print(text) end end

-- the ranks you said no to, this character's: [spellID] = true
function S.Kept()
    local d = db()
    if not d then return {} end
    if type(d.rankKeep) ~= "table" then d.rankKeep = {} end
    local me = ns.CharKey and ns.CharKey() or "?"
    if type(d.rankKeep[me]) ~= "table" then d.rankKeep[me] = {} end
    return d.rankKeep[me]
end

-- the highest rank this character has known of each spell, in any spec: name -> rank. Raised: the ones above it in best
-- (name -> true), saved as known from now on
local function Raise(best)
    local d, up = db(), {}
    if not d then return up end
    if type(d.rankKnown) ~= "table" then d.rankKnown = {} end
    local me = ns.CharKey and ns.CharKey() or "?"
    if type(d.rankKnown[me]) ~= "table" then d.rankKnown[me] = {} end
    local known = d.rankKnown[me]
    for name, b in pairs(best) do
        if b.rank > (tonumber(known[name]) or 0) then up[name] = true; known[name] = b.rank end
    end
    return up
end

-- ---------------------------------------------------------------- what the game says about a spell
local function RankOf(sub)
    sub = Plain(sub)
    if type(sub) ~= "string" then return nil end
    return tonumber(sub:match("(%d+)"))
end
local function SubText(id)
    local s = Call(C_Spell and C_Spell.GetSpellSubtext, id)
    if type(s) ~= "string" or s == "" then s = Call(GetSpellSubtext, id) end
    return type(s) == "string" and s or nil
end
local function NameOf(id)
    local n = Call(C_Spell and C_Spell.GetSpellName, id)
    if type(n) ~= "string" then n = Call(GetSpellInfo, id) end
    return type(n) == "string" and n or nil
end
function S.Icon(id)
    local t = Call(C_Spell and C_Spell.GetSpellTexture, id) or Call(GetSpellTexture, id)
    return t or "Interface\\Icons\\INV_Misc_QuestionMark"
end
-- "Instant Poison II" with Rank 2 is "Instant Poison": a roman numeral at the end that says the rank goes
local ROMAN = { I = 1, V = 5, X = 10 }
local function Base(name, rank)
    local base, num = name:match("^(.-)%s+([IVX]+)$")
    if not base or not rank then return name end
    local total, prev = 0, 0
    for i = #num, 1, -1 do
        local v = ROMAN[num:sub(i, i)]
        if v < prev then total = total - v else total = total + v; prev = v end
    end
    return total == rank and base or name
end
-- a spell's name (without a rank numeral) and rank
function S.NameRank(id)
    local name, r = NameOf(id), RankOf(SubText(id))
    if name and r then name = Base(name, r) end
    return name, r
end

-- ---------------------------------------------------------------- the spellbook: the highest rank you know of each
-- Do you know it? (the first of the game's answers; none of them there: yes)
function S.Known(id)
    id = tonumber(Plain(id))
    if not id then return false end
    for _, f in ipairs({ C_SpellBook and C_SpellBook.IsSpellKnown or false, IsPlayerSpell or false, IsSpellKnown or false }) do
        if f then
            local v = Call(f, id)
            if v ~= nil then return v == true end
        end
    end
    return true
end
-- name -> { rank =, id = } (and S.book: name -> rank -> id, every rank you know)
function S.Best()
    local best, book = {}, {}
    S.book = book
    local function note(name, sub, id)
        id, name = tonumber(Plain(id)), Plain(name)
        if not id or type(name) ~= "string" then return end
        local r = RankOf(sub) or RankOf(SubText(id))
        if not r then return end
        name = Base(name, r)
        book[name] = book[name] or {}
        book[name][r] = id
        local b = best[name]
        if not b or r > b.rank then best[name] = { rank = r, id = id } end
    end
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
                    if type(info) == "table" and Plain(info.isPassive) ~= true and Plain(info.isOffSpec) ~= true then
                        local kind = Plain(info.itemType)
                        local id = info.spellID or info.actionID
                        -- learned only (the spellbook also shows the ones still to come): by its kind, else asked
                        local learned
                        if T and T.Spell and kind ~= nil then learned = kind == T.Spell else learned = S.Known(id) end
                        if learned then note(info.name, info.subName, id) end
                    end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
        local book = BOOKTYPE_SPELL or "spell"
        for tab = 1, tonumber(Call(GetNumSpellTabs)) or 0 do
            local _, _, off, num = Call(GetSpellTabInfo, tab)
            off, num = tonumber(off) or 0, tonumber(num) or 0
            for i = off + 1, off + math.min(num, 500) do
                local kind, id = Call(GetSpellBookItemInfo, i, book)
                if kind ~= "FUTURESPELL" then
                    local name, sub, id2 = Call(GetSpellBookItemName, i, book)
                    note(name, sub, id or id2)
                end
            end
        end
    end
    return best
end

-- ---------------------------------------------------------------- the bars
local function Ranges()
    -- 1–120: bars 1–5 and the class / stance pages; 145–180: bars 6–8 (121–144: the vehicle / override pages).
    -- With the gamepad UI on, its bars use other slots: up to 240.
    if Call(GetCVar, "GamePadEnable") == "1" then return { 1, 240 } end
    return { 1, 120, 145, 180 }
end
-- Where a button is: "Action Bar 1, page 2 · button 5" (the game's Edit Mode names)
local BARS = { { 1, "Action Bar 1" }, { 13, "Action Bar 1, page 2" }, { 25, "Action Bar 4" }, { 37, "Action Bar 5" },
    { 49, "Action Bar 3" }, { 61, "Action Bar 2" }, { 73, "Action Bar 1 in stance/form 1" }, { 85, "Action Bar 1 in stance/form 2" },
    { 97, "Action Bar 1 in stance/form 3" }, { 109, "Action Bar 1 in stance/form 4" }, { 121, "an override bar" },
    { 145, "Action Bar 6" }, { 157, "Action Bar 7" }, { 169, "Action Bar 8" }, { 181, "a gamepad bar" } }
function S.Where(slot)
    local name = "?"
    for _, b in ipairs(BARS) do if slot >= b[1] then name = b[2] end end
    return ("%s · button %d"):format(name, (slot - 1) % 12 + 1)
end
function S.WhereList(slots)
    local t = {}
    for i, slot in ipairs(slots) do
        if i > 2 then t[#t] = t[#t] .. "  +" .. (#slots - 2) break end
        t[#t + 1] = S.Where(slot)
    end
    return table.concat(t, ";  ")
end
-- the first line of a tooltip's data: the name it shows, and the rank on its right ("Rank 3")
local function TipText(d)
    local l = type(d) == "table" and type(d.lines) == "table" and d.lines[1]
    if type(l) ~= "table" then return nil end
    local left, right = Plain(l.leftText), Plain(l.rightText)
    if left == nil and type(l.args) == "table" then   -- (older tooltip data: the texts among its args)
        for _, a in ipairs(l.args) do
            if type(a) == "table" and a.field == "leftText" then left = Plain(a.stringVal)
            elseif type(a) == "table" and a.field == "rightText" then right = Plain(a.stringVal) end
        end
    end
    if type(left) ~= "string" then return nil end
    left = left:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if left == "" then return nil end
    return left, RankOf(right)
end
-- a name and rank from your spellbook (no rank shown: the spell's only one) – nil if you don't know it
local function FromBook(name, rank)
    local t = (S.book or (S.Best() and S.book))[name]
    if not t then return nil end
    if rank then return t[rank] end
    local only, n = nil, 0
    for _, id in pairs(t) do only, n = id, n + 1 end
    return n == 1 and only or nil
end
S.misread = {}   -- [slot] = "the game's id said …, its tooltip shows …" (the last look: /wx spells why)
-- the spell a button casts, the rank it really is (nil: no spell, or the game didn't say which rank)
function S.SlotSpell(slot)
    local kind, id = Call(GetActionInfo, slot)
    if kind ~= "spell" or not tonumber(id) then return nil end
    if C_TooltipInfo and C_TooltipInfo.GetAction then
        local d = Call(C_TooltipInfo.GetAction, slot)
        local tid = type(d) == "table" and tonumber(Plain(d.id))
        if not (tid and (SPELL_TIP == nil or d.type == nil or Plain(d.type) == SPELL_TIP)) then return nil end
        S.misread[slot] = nil
        local shown, srank = TipText(d)
        if not shown then return tid end
        local name, rank = S.NameRank(tid)
        if shown == NameOf(tid) or Base(shown, srank) == name then
            if not srank or srank == rank then return tid end
        end
        -- the id says another spell (or rank) than the button shows: what it shows counts
        local real = FromBook(Base(shown, srank), srank)
        S.misread[slot] = ("the game's id says %s%s but its tooltip shows %s%s%s"):format(name or "?", rank and (" Rank " .. rank) or "",
            shown, srank and (" Rank " .. srank) or "", real and "" or ", which isn't in your spellbook, so it's left out")
        return real
    end
    local o = Call(C_Spell and C_Spell.GetOverrideSpell, id) or Call(FindSpellOverrideByID, id)
    if tonumber(o) and o ~= 0 then return tonumber(o) end
    return tonumber(id)
end

-- What to offer, from the spellbook's highest ranks and what's on the bars (found: name -> { [rank] = { id, slots } }).
-- A spell whose highest rank is on a bar: nothing (lower ranks beside it are on purpose). Else the highest rank on the
-- bars, if lower than the one you know and not one you said no to. Sorted by name.
function S.Decide(best, found, kept)
    local out = {}
    for name, ranks in pairs(found) do
        local b = best[name]
        if b and not ranks[b.rank] then
            local top
            for r in pairs(ranks) do if not top or r > top then top = r end end
            local e = top and ranks[top]
            if e and top < b.rank and e.id ~= b.id and not kept[e.id] then
                local others = 0
                for r in pairs(ranks) do if r ~= top then others = others + 1 end end
                out[#out + 1] = { name = name, id = e.id, rank = top, newID = b.id, newRank = b.rank, slots = e.slots, others = others }
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Reads the bars a few buttons a frame, then done(list, found, best). One read at a time (a second asks the same).
local scan
function S.Scan(done)
    if scan and GetTime() - scan.at < 10 then scan.cbs[#scan.cbs + 1] = done return end
    local best = S.Best()
    S.lastSig = S.Sig(best)
    wipe(S.misread)
    local slots, r = {}, Ranges()
    for i = 1, #r, 2 do for s = r[i], r[i + 1] do slots[#slots + 1] = s end end
    local found, i = {}, 1
    scan = { at = GetTime(), cbs = { done } }
    local me = scan
    local function Step()
        if scan ~= me then return end
        local n = 0
        while i <= #slots and n < CHUNK do
            local slot = slots[i]
            i = i + 1
            if Call(GetActionInfo, slot) == "spell" then
                n = n + 1
                local id = S.SlotSpell(slot)
                local name, rank
                if id then name, rank = S.NameRank(id) end
                if name and rank and best[name] then
                    local t = found[name] or {}
                    found[name] = t
                    local e = t[rank] or { id = id, slots = {} }
                    t[rank] = e
                    e.slots[#e.slots + 1] = slot
                end
            end
        end
        if i <= #slots and C_Timer and C_Timer.After then
            C_Timer.After(0, function() ns.Safe("spell ranks", Step) end)
            return
        end
        if i <= #slots then return Step() end
        scan = nil
        local list, up = S.Decide(best, found, S.Kept()), Raise(best)
        for _, cb in ipairs(me.cbs) do cb(list, found, best, up) end
    end
    Step()
end
-- a short fingerprint of the spellbook's ranks: a new rank changes it
function S.Sig(best)
    local n, sum = 0, 0
    for _, b in pairs(best or S.Best()) do n = n + 1; sum = sum + b.rank * 7 + (b.id % 1000) end
    return n .. ":" .. sum
end

-- ---------------------------------------------------------------- changing buttons
local function Pickup(id)
    if C_Spell and C_Spell.PickupSpell then return pcall(C_Spell.PickupSpell, id) end
    if PickupSpell then return pcall(PickupSpell, id) end
    return false
end
-- the new rank on that entry's buttons – only those that still hold the old rank. How many changed.
function S.Update(e)
    if Fight() or not PlaceAction then return 0 end
    local n = 0
    for _, slot in ipairs(e.slots) do
        if S.SlotSpell(slot) == e.id then
            if ClearCursor then ClearCursor() end
            if Pickup(e.newID) and (not GetCursorInfo or Call(GetCursorInfo)) then
                if pcall(PlaceAction, slot) then n = n + 1 end
                if ClearCursor then ClearCursor() end   -- (the old rank lands on the cursor: dropped)
            end
        end
    end
    if ClearCursor then ClearCursor() end
    return n
end

-- ---------------------------------------------------------------- the window
local win, current = nil, {}
local seen = {}   -- this session: "id>newID" shown already (Not now: not by itself again)
local function Key(e) return e.id .. ">" .. e.newID end
local function RankText(r) return "Rank " .. tostring(r) end

local function Remove(e)
    for i, x in ipairs(current) do if x == e then table.remove(current, i) break end end
    if #current == 0 then if win then win:Hide() end else S.Fill() end
end
local function Yes(e)
    if Fight() then Say("Your buttons can't change in a fight. Try again after the fight.") return end
    local n = S.Update(e)
    if n > 0 then Say(("%s %s is on %d button%s now."):format(e.name, RankText(e.newRank), n, n == 1 and "" or "s"))
    else Say(("Nothing changed for %s. Its button%s changed in the meantime."):format(e.name, #e.slots == 1 and "" or "s")) end
    Remove(e)
end
local function No(e)
    S.Kept()[e.id] = true
    Say(("%s %s stays, and WatchX won't ask about it again. |cffaaaaaaYou can undo that in Settings > Spell ranks.|r"):format(e.name, RankText(e.rank)))
    Remove(e)
    if ns.RefreshRankPage then ns.RefreshRankPage() end
end

local function Row(i)
    local K = ns.Kit
    local r = win.rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, win)
    r:SetSize(win:GetWidth() - 36, 36)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(26, 26)
    r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.text = r:CreateFontString(nil, "OVERLAY")
    r.text:SetFontObject(ns.FontObj("GameFontHighlight"))
    r.text:SetPoint("LEFT", r, "LEFT", 36, 7)
    r.text:SetPoint("RIGHT", r, "RIGHT", -120, 7)
    r.text:SetJustifyH("LEFT")
    r.text:SetWordWrap(false)
    -- where the button is (it may be on a bar you've hidden, or a page you don't use)
    r.where = r:CreateFontString(nil, "OVERLAY")
    r.where:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    r.where:SetPoint("LEFT", r, "LEFT", 36, -8)
    r.where:SetPoint("RIGHT", r, "RIGHT", -120, -8)
    r.where:SetJustifyH("LEFT")
    r.where:SetWordWrap(false)
    r.no = K.Button(r, "No", 56, 24, function() if r.e then No(r.e) end end)
    r.no:SetPoint("RIGHT", r, "RIGHT", 0, 0)
    r.no:SetScript("OnEnter", function(self)
        K.Tip(self, "No, keep this rank", "For a rank you use on purpose. WatchX won't ask about it again on this character.",
            "|cffaaaaaaSettings > Spell ranks lists the ones you kept, so you can be asked again.|r")
    end)
    r.no:SetScript("OnLeave", GameTooltip_Hide)
    r.yes = K.Button(r, "Yes", 56, 24, function() if r.e then Yes(r.e) end end)
    r.yes:SetPoint("RIGHT", r.no, "LEFT", -8, 0)
    r.yes:SetScript("OnEnter", function(self)
        K.Tip(self, "Yes, use the new rank", "Puts " .. (r.e and RankText(r.e.newRank) or "the new rank") .. " on "
            .. ((r.e and #r.e.slots > 1) and ("these " .. #r.e.slots .. " buttons") or "this button") .. ", in the same place with the same key.")
    end)
    r.yes:SetScript("OnLeave", GameTooltip_Hide)
    r:EnableMouse(true)
    r:SetScript("OnEnter", function(self)
        if not self.e then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if not pcall(GameTooltip.SetSpellByID, GameTooltip, self.e.newID) then GameTooltip:SetText(self.e.name) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(RankText(self.e.rank) .. " is on:", ns.C.accent[1], ns.C.accent[2], ns.C.accent[3])
        for _, slot in ipairs(self.e.slots) do GameTooltip:AddLine(S.Where(slot), 1, 1, 1) end
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", GameTooltip_Hide)
    win.rows[i] = r
    return r
end

local function Build()
    local K = ns.Kit
    local f = CreateFrame("Frame", "WatchXRanks", UIParent)
    win = f
    f:SetSize(470, 200)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); K.SavePoint(self, "ranksPoint") end)
    K.LoadPoint(f, "ranksPoint", { "CENTER", "CENTER", 0, 140 })
    K.Window(f, "New spell ranks")
    tinsert(UISpecialFrames, "WatchXRanks")
    K.CloseX(f)
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")   -- (in the look's grey, under the title)
    f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -40)
    f.sub:SetText("These buttons have a lower rank than you know. Put the new one there?")
    f.sub:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
    f.rows = {}
    f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.note = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.note:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 48)
    f.note:SetWidth(434)
    f.note:SetJustifyH("LEFT")
    f.note:SetText("A lower rank you keep next to the highest (a Frostbolt rank 1 for its slow) is left alone.")
    f.all = K.Button(f, "Update all", 110, 24, function()
        if Fight() then Say("Your buttons can't change in a fight. Try again after the fight.") return end
        local n = 0
        for _, e in ipairs(current) do n = n + S.Update(e) end
        Say(n > 0 and (n .. (n == 1 and " button now has" or " buttons now have") .. " your highest rank.") or "Nothing changed. The buttons changed in the meantime.")
        wipe(current)
        f:Hide()
    end)
    f.all:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 16)
    f.later = K.Button(f, "Not now", 90, 24, function() f:Hide() end)
    f.later:SetPoint("RIGHT", f.all, "LEFT", -8, 0)
    f.later:SetScript("OnEnter", function(self) K.Tip(self, "Not now", "Asked again after you learn a new rank, or the next time you log in.") end)
    f.later:SetScript("OnLeave", GameTooltip_Hide)
    f:Hide()
end

function S.Fill()
    if not win then Build() end
    for _, r in ipairs(win.rows) do r:Hide(); r.e = nil end
    local y = -62
    for i, e in ipairs(current) do
        if i > MAX_ROWS then break end
        local r = Row(i)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", win, "TOPLEFT", 18, y)
        y = y - 40
        r.e = e
        r.icon:SetTexture(S.Icon(e.newID))
        local where = #e.slots > 1 and ("  |cffa0a0a0(" .. #e.slots .. " buttons)|r") or ""
        local A = ns.C.accent
        r.text:SetText(e.name .. "   |cffa0a0a0" .. RankText(e.rank) .. "|r  ›  " .. ("|cff%02x%02x%02x"):format(math.floor(A[1] * 255),
            math.floor(A[2] * 255), math.floor(A[3] * 255)) .. RankText(e.newRank) .. "|r" .. where)
        r.where:SetText(S.WhereList(e.slots))
        r:Show()
    end
    local more = #current - MAX_ROWS
    win.more:ClearAllPoints()
    win.more:SetPoint("TOPLEFT", win, "TOPLEFT", 52, y - 2)
    win.more:SetText(more > 0 and ("+" .. more .. " more – Update all takes them too") or "")
    win:SetHeight(-y + (more > 0 and 18 or 0) + 96)
    win.all:SetText(#current > 1 and ("Update all " .. #current) or "Update")
end

local function Show(list, force)
    current = list or {}
    if #current == 0 then
        if win and win:IsShown() then win:Hide() end
        if force == "manual" then Say("Every spell on your bars has the highest rank you know, or one you keep on purpose.") end
        return
    end
    local new = false
    for _, e in ipairs(current) do if not seen[Key(e)] then new = true end end
    if not (new or force or (win and win:IsShown())) then return end
    for _, e in ipairs(current) do seen[Key(e)] = true end
    S.Fill()
    win:Show()
    if PlaySound and SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE then pcall(PlaySound, SOUNDKIT.IG_QUEST_LIST_COMPLETE) end
end

-- how: "login" (looked at twice), "learn", "new" (the game says spells changed: only if a rank on offer is a new one, not
-- after a change of talent spec), "refresh" (the window's open: kept up to date), "manual" (/wx spells)
local pending
function S.Check(how)
    if how ~= "manual" and not On() then return end
    if Fight() then pending = how or "learn"; return end
    pending = nil
    S.Scan(function(list, _, _, up)
        if how == "new" then
            local new = false
            for _, e in ipairs(list) do if up[e.name] then new = true end end
            if not new then return end
        end
        if how == "login" and #list > 0 and C_Timer and C_Timer.After then
            local first = {}
            for _, e in ipairs(list) do first[Key(e)] = true end
            C_Timer.After(CONFIRM_WAIT, function() ns.Safe("spell ranks", function()
                if not On() then return end
                if Fight() then pending = "learn" return end
                S.Scan(function(again)
                    local both = {}
                    for _, e in ipairs(again) do if first[Key(e)] then both[#both + 1] = e end end
                    Show(both)
                end)
            end) end)
            return
        end
        Show(list, (how == "manual" or how == "refresh") and how or nil)
    end)
end

-- ---------------------------------------------------------------- when
local trainer, learned, token = false, false, 0
local function Later(wait, how)
    token = token + 1
    local my = token
    if not (C_Timer and C_Timer.After) then if not trainer then S.Check(how) end return end
    C_Timer.After(wait, function()
        if my == token and not trainer then ns.Safe("spell ranks", S.Check, how) end
    end)
end
local sigQueued
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_LOGIN", "TRAINER_SHOW", "TRAINER_CLOSED", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE",
        "SPELLS_CHANGED", "ACTIONBAR_SLOT_CHANGED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "TRAINER_SHOW" then   -- (a class trainer: you learn several – asked when it's closed)
        trainer = not (IsTradeskillTrainer and Call(IsTradeskillTrainer))
        return
    elseif event == "TRAINER_CLOSED" then
        if trainer then trainer = false; if learned then learned = false; Later(0.8, "new") end end
        return
    end
    if not On() then return end
    if event == "PLAYER_LOGIN" then
        Later(LOGIN_WAIT, "login")
    elseif event == "LEARNED_SPELL_IN_TAB" or event == "LEARNED_SPELL_IN_SKILL_LINE" then
        learned = true
        if not trainer then Later(LEARN_WAIT, "new") end
    elseif event == "SPELLS_CHANGED" then
        -- (it comes often – a stance, a form): a look only when the spellbook's ranks changed, out of a fight
        if trainer then learned = true return end
        if sigQueued or Fight() or not S.lastSig or not (C_Timer and C_Timer.After) then return end
        sigQueued = true
        C_Timer.After(4, function()
            sigQueued = nil
            if Fight() or trainer or not On() then return end
            ns.Safe("spell ranks", function()
                local best = S.Best()
                local sig = S.Sig(best)
                if sig ~= S.lastSig then S.lastSig = sig; S.Check("new") end
            end)
        end)
    elseif event == "ACTIONBAR_SLOT_CHANGED" then
        if win and win:IsShown() and not Fight() then Later(0.4, "refresh") end
    elseif event == "PLAYER_REGEN_DISABLED" then
        if win and win:IsShown() then win:Hide(); pending = "refresh" end   -- (out of the way; back after the fight)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then local how = pending; pending = nil; Later(1.5, how) end
    end
end)

-- /wx spells: look now · /wx spells why: what it sees on your bars, spell by spell
function S.Command(rest)
    rest = (rest or ""):lower()
    if rest == "why" or rest == "debug" or rest == "list" then
        S.Scan(function(list, found, best)
            local kept, by = S.Kept(), {}
            for _, e in ipairs(list) do by[e.name] = e end
            local names = {}
            for name in pairs(found) do names[#names + 1] = name end
            table.sort(names)
            local n = 0
            for _ in pairs(best) do n = n + 1 end
            Say("Your spellbook has " .. n .. " spells with ranks, and " .. #names .. " of them are on your bars."
                .. (On() and "" or " |cffff6060New spell ranks is off. Turn it on in Settings > Spell ranks.|r"))
            for _, name in ipairs(names) do
                local ranks, b = found[name], best[name]
                local have = {}
                for r in pairs(ranks) do have[#have + 1] = r end
                table.sort(have)
                local why
                if by[name] then why = "|cffffd100WatchX offers " .. RankText(by[name].newRank) .. " for " .. RankText(by[name].rank) .. ".|r"
                elseif ranks[b.rank] then why = "|cff40ff40The highest is on your bars.|r" .. (#have > 1 and " Lower ones there are on purpose." or "")
                else
                    local top = have[#have]
                    why = (ranks[top] and kept[ranks[top].id]) and "|cffaaaaaaYou said no to the new rank.|r" or "|cffaaaaaaNothing is offered.|r"
                end
                Say(("  %s is on your bars at rank%s %s, and you know rank %d. %s"):format(name, #have > 1 and "s" or "",
                    #have > 1 and (table.concat(have, ", ", 1, #have - 1) .. " and " .. have[#have]) or tostring(have[1]), b.rank, why)
                    .. (by[name] and (" |cffaaaaaaIt's on " .. S.WhereList(by[name].slots):gsub(" · ", ", "):gsub(";  ", " and ")
                        :gsub("  %+(%d+)", " and %1 more") .. ".|r") or ""))
            end
            local bad = {}
            for slot in pairs(S.misread) do bad[#bad + 1] = slot end
            table.sort(bad)
            for _, slot in ipairs(bad) do Say("  |cffaaaaaaOn " .. S.Where(slot):gsub(" · ", ", ") .. ", " .. S.misread[slot] .. ".|r") end
        end)
        return
    end
    S.Check("manual")
end

-- ---------------------------------------------------------------- Settings > Spell ranks
function ns.BuildRankSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXRankOptions", UIParent)
    page:Hide()
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Spell ranks")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("Put new spell ranks on your action bars")
    local y = -50
    local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, "New spell ranks",
        "After you learn a new rank, offers to put it on your bars. A No is remembered")
    cb:SetScript("OnClick", function(self)
        db().rankCheck = self:GetChecked() and true or false
        if db().rankCheck then S.Check("learn") end   -- (as the WatchX page's switch: a look at once)
    end)
    y = y - rowH
    do
        local right, _, nowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Check now",
            "Or type /wx spells, or /wx spells why to see what it reads on your bars", 110)
        local now = K.Button(page, "Check now", 110, 26, function() S.Check("manual") end)
        now:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - nowH - 14
    end
    ns.SectionHead(page, L, y, "RANKS YOU SAID NO TO  |cffa0a0a0(this character)|r")
    y = y - 24
    local listTop = y
    local rows, empty = {}, page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", page, "TOPLEFT", L, listTop - 4)
    empty:SetText("None yet. Say No to a new rank and it's listed here.")
    local again = K.Button(page, "Ask again for all", 150, 26, function()
        wipe(S.Kept())
        wipe(seen)
        ns.RefreshRankPage()
        Say("WatchX will ask about all those spell ranks again.")
    end)
    local helpHead = ns.SectionHead(page, nil, nil, "HOW IT DECIDES")
    local help = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    help:SetWidth(588)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "After you learn a new rank (it waits until you close the trainer) and once after you log in, WatchX checks the "
            .. "spells on your action bars against the highest rank you know of each.",
        "If the highest rank is already on a bar, nothing is asked. Lower ranks of it on your bars are taken as on purpose, "
            .. "like Frostbolt rank 1 for the slow or a small heal.",
        "With several ranks of a spell on your bars and none of them the highest, only the highest of them is offered the "
            .. "new rank. The lower ones stay.",
        "Yes puts the new rank on those buttons, in the same place with the same key. No keeps that rank and WatchX "
            .. "remembers it.",
        "Macros are left alone, and nothing changes in a fight.",
    }, "\n"))
    function ns.RefreshRankPage()
        if not page:IsShown() then return end
        cb:SetChecked(On())
        for _, r in ipairs(rows) do r:Hide() end
        local ids = {}
        for id in pairs(S.Kept()) do ids[#ids + 1] = id end
        local function label(id)
            local name, r = S.NameRank(id)
            return (name or ("Spell " .. tostring(id))) .. (r and ("  |cff9d9d9d(" .. RankText(r) .. ")|r") or "")
        end
        table.sort(ids, function(a, b) return label(a) < label(b) end)
        local yy = listTop
        for i, id in ipairs(ids) do
            local r = rows[i]
            if not r then   -- (a row: the spell on the left, Ask again where the switches end)
                r = CreateFrame("Frame", nil, page)
                r:SetSize(596, 30)
                r.icon = r:CreateTexture(nil, "ARTWORK")
                r.icon:SetSize(22, 22)
                r.icon:SetPoint("LEFT", r, "LEFT", 4, 0)
                r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                r.text = r:CreateFontString(nil, "OVERLAY")
                r.text:SetFontObject(ns.FontObj("GameFontHighlight"))
                r.text:SetPoint("LEFT", r, "LEFT", 36, 0)
                r.text:SetWidth(440); r.text:SetJustifyH("LEFT"); r.text:SetWordWrap(false)
                r.btn = K.Button(r, "Ask again", 100, 24, function()
                    S.Kept()[r.id] = nil
                    for k in pairs(seen) do if k:find("^" .. r.id .. ">") then seen[k] = nil end end
                    ns.RefreshRankPage()
                end)
                r.btn:SetPoint("RIGHT", r, "RIGHT", 0, 0)
                rows[i] = r
            end
            r.id = id
            r.icon:SetTexture(S.Icon(id))
            r.text:SetText(label(id))
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, yy)
            r:Show()
            yy = yy - 30
        end
        empty:SetShown(#ids == 0)
        if #ids == 0 then yy = yy - 22 end
        again:ClearAllPoints()
        again:SetPoint("TOPRIGHT", page, "TOPLEFT", L + 592, yy - 4)
        again:SetShown(#ids > 1)
        yy = yy - (#ids > 1 and 40 or 8) - 14
        helpHead:ClearAllPoints()
        helpHead:SetPoint("TOPLEFT", page, "TOPLEFT", L, yy)
        help:ClearAllPoints()
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L, yy - 22)
        page.contentH = -yy + 22 + math.max(170, ns.TextH(help) or 0) + 24
        if page:GetHeight() < page.contentH then page:SetHeight(page.contentH) end   -- (grown: it scrolls that far now)
        if ns.PageCards then ns.PageCards(page) end   -- (the list grew or shrank: the cards with it)
    end
    page:SetScript("OnShow", ns.RefreshRankPage)
    page.contentH = 700   -- (the list can grow: room for it)
    ns.AddTab("ranks", page, true)
end
