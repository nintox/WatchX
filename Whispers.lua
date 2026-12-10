-- Whispers: one window for them. Who's written to you on the left – the newest first, a dot for one not read yet,
-- KOS / Good / Avoid by the name, the last line under it – and the talk with one on the right, each line with its
-- time, a line to write in at the bottom (Enter sends it). A small note on screen for a new one (click it: the
-- window), with a sound if you pick one – never a sound in a fight. Kept a week, the last 50 lines with each one, a
-- list for each character (WatchXDB.whispers["Name-Realm"]) – through Start over, out of the profiles.  /wx w
-- They stay in the game's chat too: this is a second place for them, not instead.
local _, ns = ...
local W = {}
ns.Whispers = W

local function db() return ns.db end
local function Opt(k, def) local d = db() if not d or d[k] == nil then return def end return d[k] end
local function Plain(v)
    if issecretvalue and v ~= nil and issecretvalue(v) then return nil end
    return v
end
local function Now() return (time and time()) or 0 end
local function Fight() return InCombatLockdown and InCombatLockdown() and true or false end
local function Date(fmt, t) return date and tostring(date(fmt, t)) or "" end

W.LINES = 50        -- kept with each one
W.DAYS = 7          -- kept this long
W.PEOPLE = 40       -- this many talks at most (the oldest go)
W.NOTE_SEC = 6      -- the note on screen this long
W.ICON = "Interface\\Icons\\INV_Letter_15"
ns.SOUND_DEFAULTS = ns.SOUND_DEFAULTS or {}
ns.SOUND_DEFAULTS.whispers = "off"   -- (the game plays its own for a whisper)

function W.On() return Opt("whispersOn", true) ~= false end

-- ---------------------------------------------------------------- what's kept: this character's
function W.Key() return ns.CharKey and ns.CharKey() or "?" end
function W.All()
    local d = db()
    if not d then return nil end
    local key = W.Key()
    if key:sub(1, 1) == "?" then return nil end   -- (its name not readable yet)
    if type(d.whispers) ~= "table" then d.whispers = {} end
    local me = d.whispers[key]
    if type(me) ~= "table" then me = {}; d.whispers[key] = me end
    return me
end
-- the name as the game gives it ("Kari-Heal", or with the realm after) -> "Kari Heal"
function W.Show(who)
    local s = tostring(who or "?")
    s = s:match("^([^%-]+%-[^%-]+)%-") or s
    return (s:gsub("%-", " "))
end
-- their record in WatchX (KOS, Good, Avoid, a note, their class and level), if there is one
function W.Record(who)
    local d = db()
    if not (d and type(d.enemies) == "table" and type(who) == "string") then return nil end
    local k = W.Show(who):gsub("%s+", "-")
    if ns.ProperName then k = ns.ProperName(k) end
    return d.enemies[k], k
end
-- a talk with one (any way their name is written); make: a new one if there's none
function W.Find(who)
    local all = W.All()
    if not all or type(who) ~= "string" or who == "" then return nil end
    if type(all[who]) == "table" then return all[who], who end
    local low = W.Show(who):gsub("%s+", "-"):lower()
    for k, c in pairs(all) do
        if type(c) == "table" and W.Show(k):gsub("%s+", "-"):lower() == low then return c, k end
    end
end
function W.Get(who, make)
    local c, k = W.Find(who)
    if c or not make then return c, k end
    local all = W.All()
    if not all or type(who) ~= "string" then return nil end
    k = who:match("^%s*(.-)%s*$")
    if k == "" then return nil end
    if ns.ProperName then k = ns.ProperName(k) end
    k = k:gsub("%s+", "-")
    c = { lines = {}, last = Now(), unread = 0 }
    all[k] = c
    return c, k
end

-- a week, 50 lines each, 40 talks
function W.Prune(now)
    local all = W.All()
    if not all then return end
    local cut = (now or Now()) - W.DAYS * 86400
    local keys = {}
    for k, c in pairs(all) do
        if type(c) ~= "table" or type(c.lines) ~= "table" then all[k] = nil
        else
            local drop = 0
            while c.lines[drop + 1] and (tonumber(c.lines[drop + 1].t) or 0) < cut do drop = drop + 1 end
            for _ = 1, drop do table.remove(c.lines, 1) end
            while #c.lines > W.LINES do table.remove(c.lines, 1) end
            if #c.lines == 0 and (tonumber(c.last) or 0) < cut then all[k] = nil
            else keys[#keys + 1] = k end
        end
    end
    if #keys > W.PEOPLE then
        table.sort(keys, function(a, b) return (all[a].last or 0) < (all[b].last or 0) end)
        for i = 1, #keys - W.PEOPLE do
            if keys[i] ~= W.sel then all[keys[i]] = nil end
        end
    end
end
-- every talk, the newest first
function W.List()
    local list = {}
    for k, c in pairs(W.All() or {}) do list[#list + 1] = { k = k, c = c } end
    table.sort(list, function(a, b)
        local x, y = a.c.last or 0, b.c.last or 0
        if x ~= y then return x > y end
        return a.k < b.k
    end)
    return list
end
function W.Unread()
    local n = 0
    for _, c in pairs(W.All() or {}) do n = n + (tonumber(c.unread) or 0) end
    return n
end
-- KOS, Good or Avoid by their name
function W.Mark(k)
    local name = W.Show(k)
    if ns.Good and ns.Good(name) then return "|cff40ff40Good|r", "good" end
    if ns.Avoided and ns.Avoided(name) then return "|cffffa040Avoid|r", "avoid" end
    local r = W.Record(k)
    if r and r.kos then return "|cffff3030KOS|r", "kos" end
    return nil
end

-- a line in or out. mine: one you wrote; sys: the game's word (away, not online)
function W.Add(who, msg, mine, guid, sys)
    if not W.On() then return nil end
    who, msg, guid = Plain(who), Plain(msg), Plain(guid)
    if type(who) ~= "string" or who == "" or type(msg) ~= "string" or msg == "" then return nil end
    local c, k = W.Get(who, not sys)
    if not c then return nil end
    local now = Now()
    c.lines[#c.lines + 1] = { t = now, m = msg, me = mine or nil, sys = sys or nil }
    while #c.lines > W.LINES do table.remove(c.lines, 1) end
    if not sys then c.last = now; c.to = who end   -- (the name as the game gave it: what a whisper back goes to)
    if type(guid) == "string" and guid ~= "" and GetPlayerInfoByGUID then
        local ok, _, cls = pcall(GetPlayerInfoByGUID, guid)
        cls = ok and Plain(cls)
        if type(cls) == "string" and cls:find("^%u+$") then c.class = cls end
    end
    local open = W.Showing(k)
    if mine then c.unread = 0   -- (you wrote back: read)
    elseif not sys and not open then c.unread = (tonumber(c.unread) or 0) + 1 end
    if not mine and not sys then
        if not open then W.Note(k, msg) end
        W.Sound()
    end
    W.Changed()
    return c, k
end

-- write to them: Enter in the window's line
function W.Send(k, text)
    text = type(text) == "string" and text:match("^%s*(.-)%s*$") or ""
    if text == "" or type(k) ~= "string" or k == "" then return false end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if type(send) ~= "function" then return false end
    local ok = pcall(send, text, "WHISPER", nil, k)
    return ok   -- (your line comes back from the game, as it went out)
end

-- a sound for a new one, if you picked one – not in a fight, one every 2 seconds at most
function W.Sound()
    if Fight() or not (ns.SoundChoice and ns.PlayChoice) then return false end
    local t = GetTime and GetTime() or 0
    if t - (W.soundAt or -99) < 2 then return false end
    local key = ns.SoundChoice("whispers")
    if key == "off" then return false end
    W.soundAt = t
    return ns.PlayChoice(key)
end

-- ---------------------------------------------------------------- the window
local win, note, label
local WIDTH, HEIGHT, PAD = 600, 404, 12
local LIST_W, ROW_H, ROWS = 184, 34, 10
local RX = PAD + LIST_W + 10            -- where the right side starts
local RW = WIDTH - RX - PAD             -- its width
W.top = 0

local function Kit() return ns.Kit end
local function Edge() return (ns.Kit and ns.Kit.EDGE) or { 0.8, 0.64, 0.3, 1 } end
local function Tex(parent, layer, r, g, b, a)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetColorTexture(r, g, b, a)
    return t
end
local function Color(cls)
    local c = cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if c then return c.r, c.g, c.b end
    return 1, 0.82, 0
end
local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
local function ClassOf(k, c)
    local r = W.Record(k)
    return (c and c.class) or (r and r.class)
end
-- "21:40" today, "Yesterday", "8 Dec" before
function W.When(t, now)
    now = now or Now()
    t = tonumber(t) or 0
    local day = Date("%Y-%m-%d", t)
    if day == Date("%Y-%m-%d", now) then return Date("%H:%M", t) end
    if day == Date("%Y-%m-%d", now - 86400) then return "Yesterday" end
    return (Date("%d %b", t):gsub("^0", ""))
end
local function Say(c, k)
    local info = ChatTypeInfo and ChatTypeInfo.WHISPER
    local mine = ChatTypeInfo and ChatTypeInfo.WHISPER_INFORM
    return info and { info.r, info.g, info.b } or { 1, 0.5, 1 }, mine and { mine.r, mine.g, mine.b } or { 1, 0.5, 1 }
end

function W.Showing(k)
    return win and win:IsShown() and k ~= nil and W.sel == k and true or false
end

-- the talk on the right, again
local function PaintTalk()
    local f = win
    local k = W.sel
    local c = k and W.Find(k)
    f.msg:Clear()
    local has = c ~= nil
    f.head:SetShown(has); f.sub:SetShown(has)
    for _, b in ipairs(f.buttons) do b:SetShown(has) end
    f.input:SetShown(has)
    f.empty:SetShown(not has)
    if not has then return end
    local cls = ClassOf(k, c)
    local r, g, b = Color(cls)
    local mark = W.Mark(k)
    f.head:SetText(Hex(r, g, b) .. W.Show(k) .. "|r" .. (mark and ("  " .. mark) or ""))
    local rec = W.Record(k)
    local bits = {}
    if rec and tonumber(rec.level) and rec.level > 0 then bits[#bits + 1] = "Level " .. rec.level end
    if cls then bits[#bits + 1] = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls end
    if rec and rec.note then bits[#bits + 1] = "|cffffff99" .. rec.note .. "|r" end
    f.sub:SetText(#bits > 0 and table.concat(bits, "  ·  ") or "|cff808080" .. #c.lines .. " lines kept|r")
    f.card:SetEnabled(rec ~= nil and ns.ShowPlayerCard ~= nil)
    ns.Kit.SetText(f.good, (rec and rec.good) and "|cffa0ffa0Off Good|r" or "|cff40ff40Good|r")
    local them, me = Say()
    local nameHex = Hex(r, g, b)
    local lastDay
    for _, l in ipairs(c.lines) do
        local day = Date("%Y-%m-%d", l.t)
        if day ~= lastDay then
            if lastDay or Date("%Y-%m-%d", Now()) ~= day then
                f.msg:AddMessage("|cff707070— " .. W.When(l.t):gsub("^%d+:%d+$", "Today") .. " —|r", 1, 1, 1)
            end
            lastDay = day
        end
        local stamp = "|cff808080" .. Date("%H:%M", l.t) .. "|r  "
        if l.sys then
            f.msg:AddMessage(stamp .. "|cffa0a0a0" .. l.m .. "|r", 1, 1, 1)
        elseif l.me then
            f.msg:AddMessage(stamp .. "|cffffd100You:|r " .. l.m, me[1], me[2], me[3])
        else
            f.msg:AddMessage(stamp .. nameHex .. (W.Show(k):match("^(%S+)") or "?") .. ":|r " .. l.m, them[1], them[2], them[3])
        end
    end
    if f.msg.ScrollToBottom then f.msg:ScrollToBottom() end
end

-- the list on the left, again
local function PaintList()
    local f = win
    local list = W.List()
    W.top = math.max(0, math.min(W.top, #list - ROWS))
    local now = Now()
    for i, row in ipairs(f.rows) do
        local e = list[W.top + i]
        row.k = e and e.k
        if not e then row:Hide()
        else
            local c = e.c
            local r, g, b = Color(ClassOf(e.k, c))
            row.name:SetText(W.Show(e.k))
            row.name:SetTextColor(r, g, b)
            row.mark:SetText(W.Mark(e.k) or "")
            row.when:SetText(W.When(c.last, now))
            local last = c.lines[#c.lines]
            local prev = last and ((last.me and "You: " or "") .. tostring(last.m)) or "–"
            row.prev:SetText(prev)
            local unread = (tonumber(c.unread) or 0) > 0
            row.dot:SetShown(unread)
            if unread then row.prev:SetTextColor(0.95, 0.95, 0.95) else row.prev:SetTextColor(0.55, 0.55, 0.55) end
            row.sel:SetShown(e.k == W.sel)
            row:Show()
        end
    end
    f.none:SetShown(#list == 0)
    local n = W.Unread()
    f.count:SetText(#list == 0 and "" or (n > 0 and ("|cffffd100" .. n .. " new|r") or (#list .. (#list == 1 and " talk" or " talks"))))
end

function W.Paint()
    if not (win and win:IsShown()) then return end
    if W.sel and not W.Find(W.sel) then W.sel = nil end
    if not W.sel then local first = W.List()[1]; W.sel = first and first.k end
    if W.sel then local c = W.Find(W.sel); if c then c.unread = 0 end end
    PaintList()
    PaintTalk()
end
-- something changed: the window again a moment later (once, however much changed)
function W.Changed()
    if not (win and win:IsShown()) or W.soon then return end
    W.soon = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0.1, function() W.soon = nil; ns.Safe("whispers", W.Paint) end)
    else W.soon = nil; W.Paint() end
end

local function RowTip(self)
    if not self.k then return end
    local mark = W.Mark(self.k)
    ns.Kit.Tip(self, W.Show(self.k), mark, "Click: the talk  ·  Right-click: forget it")
end
local function Build()
    local K = Kit()
    local f = CreateFrame("Frame", "WatchXWhispers", UIParent)
    win = f
    f:SetSize(WIDTH, HEIGHT)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "whispersPoint")
    end)
    K.LoadPoint(f, "whispersPoint", { "CENTER", "CENTER", 0, 60 })
    K.Window(f, "Whispers")
    tinsert(UISpecialFrames, "WatchXWhispers")   -- (Esc shuts it)
    K.CloseX(f)
    f:SetScript("OnShow", function() W.Paint() end)
    f.count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -34, -16)
    local e = Edge()
    -- the left: who
    local left = CreateFrame("Frame", nil, f)
    left:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -40)
    left:SetSize(LIST_W, ROWS * ROW_H)
    Tex(left, "BACKGROUND", 0, 0, 0, 0.25):SetAllPoints()
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel", function(_, d) W.top = math.max(0, W.top - d * 2); PaintList() end)
    local line = Tex(f, "BORDER", e[1], e[2], e[3], 0.3)
    line:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + LIST_W + 4, -40)
    line:SetSize(1, HEIGHT - 52)
    f.rows = {}
    for i = 1, ROWS do
        local row = CreateFrame("Button", nil, left)
        row:SetSize(LIST_W, ROW_H)
        row:SetPoint("TOPLEFT", left, "TOPLEFT", 0, -(i - 1) * ROW_H)
        row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        row.sel = Tex(row, "BACKGROUND", e[1], e[2], e[3], 0.18)
        row.sel:SetAllPoints()
        Tex(row, "HIGHLIGHT", 1, 1, 1, 0.06):SetAllPoints()
        row.dot = row:CreateTexture(nil, "ARTWORK")
        row.dot:SetTexture("Interface\\COMMON\\Indicator-Yellow")
        row.dot:SetSize(12, 12)
        row.dot:SetPoint("TOPLEFT", row, "TOPLEFT", 3, -4)
        row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 16, -4)
        row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
        row.when = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.when:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -5)
        row.mark = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.mark:SetPoint("RIGHT", row.when, "LEFT", -6, 0)
        row.name:SetPoint("RIGHT", row.mark, "LEFT", -4, 0)
        row.prev = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        row.prev:SetPoint("TOPLEFT", row, "TOPLEFT", 16, -19)
        row.prev:SetPoint("RIGHT", row, "RIGHT", -6, 0)
        row.prev:SetJustifyH("LEFT"); row.prev:SetWordWrap(false)
        row:SetScript("OnClick", function(self, button)
            if not self.k then return end
            if button == "RightButton" then StaticPopup_Show("WATCHX_WHISPERS_FORGET", W.Show(self.k), nil, self.k) return end
            W.sel = self.k
            W.Paint()
        end)
        row:SetScript("OnEnter", RowTip)
        row:SetScript("OnLeave", GameTooltip_Hide)
        f.rows[i] = row
    end
    f.none = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.none:SetPoint("TOPLEFT", left, "TOPLEFT", 8, -10)
    f.none:SetWidth(LIST_W - 16)
    f.none:SetJustifyH("LEFT")
    f.none:SetText("No whispers yet.")
    -- the right: the talk
    f.head = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.head:SetPoint("TOPLEFT", f, "TOPLEFT", RX, -42)
    f.head:SetJustifyH("LEFT"); f.head:SetWordWrap(false)
    f.sub = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.sub:SetPoint("TOPLEFT", f.head, "BOTTOMLEFT", 0, -3)
    f.sub:SetWidth(RW - 190)
    f.sub:SetJustifyH("LEFT"); f.sub:SetWordWrap(false)
    f.invite = K.Button(f, "|cff40ff40Invite|r", 56, 20, function()
        local inv = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
        if inv and W.sel then pcall(inv, W.sel) end
    end)
    f.card = K.Button(f, "Card", 50, 20, function()
        local rec, key = W.Record(W.sel)
        if rec and ns.ShowPlayerCard then ns.ShowPlayerCard(key) end
    end)
    f.good = K.Button(f, "Good", 66, 20, function()
        if not (W.sel and ns.SetGood) then return end
        local rec = W.Record(W.sel)
        ns.SetGood(W.Show(W.sel), not (rec and rec.good))
        W.Paint()
    end)
    f.good:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, -44)
    f.card:SetPoint("RIGHT", f.good, "LEFT", -4, 0)
    f.invite:SetPoint("RIGHT", f.card, "LEFT", -4, 0)
    f.head:SetPoint("RIGHT", f.invite, "LEFT", -8, 0)
    f.buttons = { f.invite, f.card, f.good }
    local sep = Tex(f, "BORDER", e[1], e[2], e[3], 0.3)
    sep:SetPoint("TOPLEFT", f, "TOPLEFT", RX, -78)
    sep:SetSize(RW, 1)
    local msg = CreateFrame("ScrollingMessageFrame", nil, f)
    msg:SetPoint("TOPLEFT", f, "TOPLEFT", RX, -84)
    msg:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -PAD, 42)
    msg:SetFontObject(ChatFontNormal or GameFontHighlight)
    msg:SetJustifyH("LEFT")
    msg:SetFading(false)
    msg:SetMaxLines(W.LINES + 30)
    msg:SetHyperlinksEnabled(true)
    msg:SetScript("OnHyperlinkClick", function(self, link, text, button)
        if SetItemRef then pcall(SetItemRef, link, text, button, self) end
    end)
    msg:EnableMouseWheel(true)
    msg:SetScript("OnMouseWheel", function(self, d)
        if d > 0 then self:ScrollUp() else self:ScrollDown() end
    end)
    f.msg = msg
    local input = CreateFrame("EditBox", "WatchXWhispersInput", f, "InputBoxTemplate")
    input:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", RX + 6, 12)
    input:SetSize(RW - 6, 22)
    input:SetAutoFocus(false)
    input:SetMaxLetters(255)
    input.hint = input:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    input.hint:SetPoint("LEFT", input, "LEFT", 2, 0)
    input.hint:SetText("Write here – Enter sends it")
    input:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    input:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    input:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    input:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    input:SetScript("OnEnterPressed", function(self)
        local text = self:GetText()
        local c = W.sel and W.Find(W.sel)
        if W.Send(c and c.to or W.sel, text) then self:SetText("") end
        self:ClearFocus()
    end)
    f.input = input
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.empty:SetPoint("TOPLEFT", f, "TOPLEFT", RX + 4, -50)
    f.empty:SetWidth(RW - 8)
    f.empty:SetJustifyH("LEFT")
    f.empty:SetText("When someone whispers you, or you them, the talk is here – kept a week.\n\n"
        .. "|cffffd100/wx w Name|r – write to someone")
    f:Hide()
end

function W.Open(who)
    if not win then Build() end
    if type(who) == "string" and who ~= "" then
        local _, k = W.Get(who, true)
        W.sel = k or W.sel
    end
    win:Show()
    if win.Raise then win:Raise() end
    W.Paint()
    if type(who) == "string" and who ~= "" and win.input and win.input.SetFocus then win.input:SetFocus() end
end
function W.Toggle()
    if win and win:IsShown() then win:Hide() return end
    W.Open()
end
function W.Window() return win end

StaticPopupDialogs = StaticPopupDialogs or {}
StaticPopupDialogs["WATCHX_WHISPERS_FORGET"] = {
    text = "Forget the talk with %s?",
    button1 = YES, button2 = NO,
    OnAccept = function(_, k)
        local all = W.All()
        if all and k then all[k] = nil end
        if W.sel == k then W.sel = nil end
        W.Paint()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- ---------------------------------------------------------------- the note on screen for a new one
local function NoteLeave(self) GameTooltip_Hide() end
local function BuildNote()
    local K = Kit()
    local n = CreateFrame("Button", "WatchXWhisperNote", UIParent)
    note = n
    n:SetSize(280, 42)
    n:SetFrameStrata("HIGH")
    n:SetClampedToScreen(true)
    n:SetMovable(true)
    n:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    n:RegisterForDrag("LeftButton")
    K.Flat(n)
    n.edge = Tex(n, "BORDER", 1, 0.5, 1, 0.9)
    n.edge:SetPoint("TOPLEFT", 4, -4); n.edge:SetPoint("BOTTOMLEFT", 4, 4)
    n.edge:SetWidth(3)
    n.icon = n:CreateTexture(nil, "ARTWORK")
    n.icon:SetSize(28, 28)
    n.icon:SetPoint("LEFT", n, "LEFT", 11, 0)
    n.icon:SetTexture(W.ICON)
    n.head = n:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    n.head:SetPoint("TOPLEFT", n, "TOPLEFT", 46, -7)
    n.head:SetPoint("RIGHT", n, "RIGHT", -8, 0)
    n.head:SetJustifyH("LEFT"); n.head:SetWordWrap(false)
    n.text = n:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    n.text:SetPoint("TOPLEFT", n.head, "BOTTOMLEFT", 0, -3)
    n.text:SetPoint("RIGHT", n, "RIGHT", -8, 0)
    n.text:SetJustifyH("LEFT"); n.text:SetWordWrap(false)
    n.fade = n:CreateAnimationGroup()
    local a = n.fade:CreateAnimation("Alpha")
    a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(0.6)
    n.fade:SetScript("OnFinished", function() n:Hide() end)
    if ns.MoveHover then ns.MoveHover(n) end
    n:SetScript("OnDragStart", function(self)
        if self.sample and not Fight() then self.dragging = true; self:StartMoving() end
    end)
    n:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "whispersNotePoint")
    end)
    n:SetScript("OnMouseWheel", function(self, delta)
        if not self.sample or Fight() then return end
        K.Rescale(self, "whispersNoteScale", delta)
        K.SavePoint(self, "whispersNotePoint")
        if label then label:Set(self, "|cffffd100Whisper note|r (" .. math.floor((self:GetScale() or 1) * 100 + 0.5) .. "%)") end
    end)
    n:EnableMouseWheel(false)
    n:SetScript("OnClick", function(self, button)
        if self.sample then return end
        local k = self.k
        self:Hide()
        if button ~= "RightButton" then W.Open(k) end
    end)
    n:SetScript("OnEnter", function(self)
        if self.sample then return end
        ns.Kit.Tip(self, "Whisper", "Click: the whispers window  ·  Right-click: away")
    end)
    n:SetScript("OnLeave", NoteLeave)
    n:Hide()
    K.LoadPoint(n, "whispersNotePoint", { "BOTTOMLEFT", "BOTTOMLEFT", 32, 260 })
    n:SetScale(K.ClampScale(db() and db().whispersNoteScale))
end
local function ShowNote(k, head, text)
    if not note then BuildNote() end
    note.k = k
    note.head:SetText(head)
    note.text:SetText(text)
    note.gen = (note.gen or 0) + 1
    if note.fade.Stop then note.fade:Stop() end
    note:SetAlpha(1)
    note:Show()
    if note.sample then return end
    local gen = note.gen
    local function Later()
        if not note or note.gen ~= gen or note.sample then return end
        if note.IsMouseOver and note:IsMouseOver() then C_Timer.After(2, Later) return end
        note.fade:Play()
        C_Timer.After(0.7, function() if note and note.gen == gen and not note.sample then note:Hide() end end)
    end
    if C_Timer and C_Timer.After then C_Timer.After(W.NOTE_SEC, Later) end
end
function W.Note(k, msg)
    if Opt("whispersNote", true) == false or not W.On() then return false end
    local c = W.Find(k)
    local r, g, b = Color(ClassOf(k, c))
    local mark = W.Mark(k)
    ShowNote(k, Hex(r, g, b) .. W.Show(k) .. "|r" .. (mark and ("  " .. mark) or "") .. "  |cff808080whispers|r", msg)
    return true
end
function W.NoteFrame() return note end

-- Unlock bars: a sample to move (the wheel: its size)
function ns.WhispersMove(on)
    if on then
        if not W.On() or Opt("whispersNote", true) == false then return end
        if not note then BuildNote() end
        note.sample = true
        ShowNote(nil, "|cffffd100Kari Heal|r  |cff808080whispers|r", "see you at the gate in 5?")
        note:EnableMouseWheel(true)
        if ns.Kit and ns.Kit.MakeLabel then
            label = label or ns.Kit.MakeLabel("WatchXWhisperNoteLabel")
            label:Set(note, "|cffffd100Whisper note|r (" .. math.floor((note:GetScale() or 1) * 100 + 0.5) .. "%) · a new whisper shows here · click it: the window")
        end
    elseif note then
        if note.dragging then note.dragging = nil; note:StopMovingOrSizing() end
        note:EnableMouseWheel(false)
        if note.sample then note.sample = nil; note:Hide() end
        if label then label:Hide() end
    end
end

-- ---------------------------------------------------------------- the game's events
local NOT_FOUND
local function NotFound(msg)
    if type(msg) ~= "string" or type(ERR_CHAT_PLAYER_NOT_FOUND_S) ~= "string" then return nil end
    if not NOT_FOUND then
        NOT_FOUND = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", "(.+)") .. "$"
    end
    return msg:match(NOT_FOUND)
end
local ev = CreateFrame("Frame")
W.ev = ev
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "CHAT_MSG_WHISPER", "CHAT_MSG_WHISPER_INFORM", "CHAT_MSG_AFK", "CHAT_MSG_DND",
    "CHAT_MSG_SYSTEM" }) do
    pcall(ev.RegisterEvent, ev, e)
end
function W.OnEvent(e, msg, who, _, _, _, flag, _, _, _, _, _, guid)
    if not db() then return end
    if e == "CHAT_MSG_WHISPER" then
        local c, k = W.Add(who, msg, false, guid)
        if c and Plain(flag) == "GM" then c.gm = true end
    elseif e == "CHAT_MSG_WHISPER_INFORM" then W.Add(who, msg, true, guid)
    elseif e == "CHAT_MSG_AFK" or e == "CHAT_MSG_DND" then
        msg = Plain(msg)
        if type(msg) == "string" then W.Add(who, (e == "CHAT_MSG_AFK" and "Away" or "Busy") .. (msg ~= "" and (": " .. msg) or ""), false, nil, true) end
    elseif e == "CHAT_MSG_SYSTEM" then
        local name = NotFound(Plain(msg))
        if name then W.Add(name, "Not online – your whisper didn't reach them", false, nil, true) end
    elseif e == "PLAYER_ENTERING_WORLD" then
        W.Prune()
    end
end
ev:SetScript("OnEvent", function(_, ...) ns.Safe("whispers", W.OnEvent, ...) end)

-- ---------------------------------------------------------------- its page in the settings
function ns.BuildWhispersSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXWhispersOptions", UIParent)
    page:Hide()
    page:SetSize(640, 400)
    local L = 20
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Whispers")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("one window for them: who on the left, the talk on the right")
    local y = -50
    local function Switch(key, label, hint)
        local cb, _, h = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb:SetScript("OnClick", function(self)
            db()[key] = self:GetChecked() and true or false
            if key == "whispersOn" and not self:GetChecked() and win then win:Hide() end
            if (key == "whispersOn" or key == "whispersNote") and not self:GetChecked() and note and not note.sample then note:Hide() end
            if ns.PaintNav then ns.PaintNav() end
        end)
        cb.key = key
        y = y - h
        return cb
    end
    page.switches = {
        Switch("whispersOn", "Whispers window", "your whispers kept in a window of their own – who, when, a line to write back; a week, 50 lines each  ·  /wx w"),
        Switch("whispersNote", "…a note on screen for a new one", "who and what, a few seconds – click it: the window  ·  move it with Unlock bars"),
    }
    y = y - 6
    page.sound = ns.SoundRow(page, L + 4, 210, y, "whispers", "Sound", "a new one – never in a fight (the game plays its own too)")
    y = y - 34
    local openB = K.Button(page, "Open whispers", 150, 24, function() W.Open() end)
    openB:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    page.open = openB
    y = y - 40
    local text = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    text:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
    text:SetWidth(580)
    text:SetJustifyH("LEFT")
    text:SetText("They stay in the game's chat too. In the window: |cffffd100Invite|r, their |cffffd100Card|r, |cffffd100Good|r – "
        .. "KOS, Good and Avoid by their names. Right-click a name on the left: forget the talk.\n"
        .. "|cffffd100/wx w|r – the window · |cffffd100/wx w Name|r – write to someone")
    page.contentH = -y + 70
    page:SetScript("OnShow", function()
        for _, cb in ipairs(page.switches) do cb:SetChecked(Opt(cb.key, true) ~= false) end
        if page.sound and page.sound.Paint then page.sound.Paint() end
    end)
    ns.AddTab("whispers", page, true)
end
