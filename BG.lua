-- WatchX – Battlegrounds: call-outs, the flags and who wins.
-- Arathi Basin: a row for each base (1, 2-3, BIG, SAFE: how many come, in the colour of how bad it is). Warsong Gulch: where the enemy flag carrier is, on either
-- side, with pick up, cap and EFC low. Forever lets addons send chat only on your own click, so each button is one
-- of the game's secure buttons running a line like "/i INC Stables" (its text set out of a fight).
-- Warsong Gulch's flags: who carries each one and the seconds until a dropped flag goes back (12) or both are back
-- after a capture (12). The game keeps the two carriers in the unit slots arena1 and arena2, one for each team, so
-- the names come from there (the battleground's messages can reach addons hidden). The timers come from those
-- messages when they can be read. A click on a row targets that carrier, in a fight too (a macro that picks the
-- slot itself). Each bar shows only in its battleground (or unlocked, or for /wx bg) and moves with Unlock bars.
-- Who wins: in a battleground of points (Arathi Basin), each side's points and the most there are, read from the
-- game's score at the top of the screen; the pace each gets them at (the last minute, afresh when its bases change)
-- says who gets there first, when, and what the other has then. A light ticker (a second) only in such a game.
-- A shift-click on it tells your team (a secure button again, its line set out of a fight: in one, the last line from
-- before it). At the times you pick (10 and 5 minutes left …) it lights up and says so in your chat, for that click.
-- One opacity for all of them (and the resurrection and invite timers, and the enemy team's list).

local _, ns = ...
local K = ns.Kit
local db = function() return ns.db end
local B = {}
ns.BG = B

B.WSG_IDS = { [489] = true, [2106] = true }
B.AB_IDS = { [529] = true, [2107] = true }
B.DROP_BACK, B.RESPAWN = 12, 12   -- (seconds: a dropped flag goes back, both flags are back after a capture)
B.NODES = { "Stables", "Gold Mine", "Blacksmith", "Lumber Mill", "Farm" }
-- each call: its button, the line it sends, its colour (how bad: 1 yellow, 2-3 orange, BIG red, SAFE green)
B.AB_CALLS = { { "1", "1 INC %s", { 1, 0.85, 0.25 } }, { "2-3", "2-3 INC %s", { 1, 0.55, 0.15 } }, { "BIG", "BIG INC %s", { 1, 0.27, 0.22 } },
    { "SAFE", "%s SAFE", { 0.35, 0.9, 0.45 } } }
B.WSG_SPOTS = { { "Flag room", "EFC in %s flag room" }, { "Tunnel", "EFC in %s tunnel" }, { "Ramp", "EFC on %s ramp" },
    { "Roof", "EFC on %s roof" }, { "GY", "EFC at %s GY" } }
B.WSG_ACTS = { { "Pick up", "Pick up the flag!" }, { "Cap now", "Cap now!" }, { "EFC low", "EFC is low, kill!" } }
B.BANNER = { Alliance = "Interface\\Icons\\INV_BannerPVP_02", Horde = "Interface\\Icons\\INV_BannerPVP_01" }
B.FACTION_RGB = { Alliance = { 0.35, 0.6, 1 }, Horde = { 1, 0.32, 0.32 } }
-- a click on a flag row: the enemy carrier (one of the two slots that's hostile) or yours (the friendly one)
B.TARGET_EFC = "/target [@arena1,harm,exists] arena1; [@arena2,harm,exists] arena2"
B.TARGET_FC = "/target [@arena1,help,exists] arena1; [@arena2,help,exists] arena2"

local Plain = function(v) if ns.Plain then return ns.Plain(v) end return v end
local function On(key) return db() and db()[key] ~= false end
-- how solid the bars' background is (0 to 100 %: their buttons and text stay solid)
function ns.BGAlpha()
    local v = tonumber(db() and db().bgAlpha) or 1
    return math.max(0, math.min(1, v))
end
function B.Kind()
    if not GetInstanceInfo then return nil end
    local name, itype, _, _, _, _, _, id = GetInstanceInfo()
    if itype ~= "pvp" then return nil end
    id = tonumber(Plain(id))
    if (id and B.WSG_IDS[id]) or name == "Warsong Gulch" then return "wsg" end
    if (id and B.AB_IDS[id]) or name == "Arathi Basin" then return "ab" end
    return "other"
end
function B.Mine()
    local f = Plain(UnitFactionGroup and UnitFactionGroup("player"))
    return f == "Horde" and "Horde" or "Alliance"
end
function B.Theirs() return B.Mine() == "Horde" and "Alliance" or "Horde" end
-- the chat a call goes to: the battleground's (in one you're in its group), else your raid or party
function B.Slash()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "/i " end
    if IsInRaid and IsInRaid() then return "/ra " end
    if IsInGroup and IsInGroup() then return "/p " end
    return "/i "
end

-- ---------------------------------------------------------------- the bars
B.frames, B.buttons, B.labels = {}, {}, {}
local function Font(fs, obj)
    fs:SetFontObject(ns.FontObj and ns.FontObj(obj) or obj)
    fs.wxFont = true
    fs:SetWordWrap(false)
    return fs
end
local function Text(parent, obj, justify)
    local fs = Font(parent:CreateFontString(nil, "OVERLAY"), obj or "GameFontHighlightSmall")
    fs:SetJustifyH(justify or "LEFT")
    return fs
end
local function Bar(name, w, h, pointKey, scaleKey, default, title)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetScale(K.ClampScale(db()[scaleKey]))
    K.LoadPoint(f, pointKey, default)
    K.Flat(f)
    if ns.PanelAlpha then ns.PanelAlpha(f, ns.BGAlpha()) end
    f.wxPoint, f.wxScale, f.wxTitle = pointKey, scaleKey, title
    if title then
        f.title = Text(f, "GameFontNormalSmall")
        f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -6)
        f.title:SetText(title)
        local a = ns.C and ns.C.accent
        if a then f.title:SetTextColor(a[1], a[2], a[3]) end
    end
    f:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(f) end
    f:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        K.SavePoint(self, self.wxPoint)
    end)
    f:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        K.Rescale(self, self.wxScale, delta)
        K.SavePoint(self, self.wxPoint)
        if B.labels[self] then B.labels[self]:Set(self, B.LabelText(self)) end
    end)
    f:EnableMouse(false)
    f:Hide()
    B.frames[#B.frames + 1] = f
    return f
end
function B.LabelText(f)
    return "|cffffd100" .. (f.wxName or "") .. "|r · drag to move · wheel: size (" .. K.Pct(f:GetScale()) .. ")"
end
-- one call: the game's secure button with the line it sends (its macro set by B.Macros, out of a fight)
local function Call(parent, label, w, h, fmt, side, rgb)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    ns.StyleButton(b)
    b:SetSize(w, h or 19)
    b:SetNormalFontObject(ns.FontObj("GameFontHighlightSmall"))
    b:SetHighlightFontObject(ns.FontObj("GameFontHighlightSmall"))
    b.wxBtnFont = true
    if rgb then   -- (its colour: the word, and a tint of it behind)
        label = ("|cff%02x%02x%02x"):format(rgb[1] * 255, rgb[2] * 255, rgb[3] * 255) .. label .. "|r"
        if ns.RoundBox then ns.RoundBox(b, 6, "BACKGROUND", 1):Fill(rgb[1], rgb[2], rgb[3], 0.18) end
        b.wxRGB = rgb
    end
    b:SetText(label)
    local fs = b:GetFontString()
    if fs then fs.wxFont = true end
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "macro")
    b:SetAttribute("macrotext1", "")
    b.wxFmt, b.wxSide = fmt, side
    b:SetScript("PostClick", function(self)
        if self.wxLive then return end   -- (in its battleground: the game sent it)
        ns.Print("In a battleground this tells your team: " .. B.Line(self))
    end)
    b:HookScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Tells your team", 1, 0.82, 0)
        GameTooltip:AddLine(B.Line(self), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", GameTooltip_Hide)
    B.buttons[#B.buttons + 1] = b
    return b
end
-- the line a call sends (a side's name in it: your faction's base or theirs)
function B.Line(b)
    local side = b.wxSide == "mine" and B.Mine() or b.wxSide == "theirs" and B.Theirs() or b.wxSide
    if side then return (b.wxFmt:format(side)) end
    return b.wxFmt
end

local function BuildAB()
    local f = Bar("WatchXABCalls", 262, 140, "bgAbPoint", "bgAbScale", { "RIGHT", "RIGHT", -60, 140 }, "Call out")
    f.wxName = "Arathi Basin call-outs"
    f.nodes = {}
    for i, node in ipairs(B.NODES) do
        local y = -24 - (i - 1) * 22
        local l = Text(f, "GameFontHighlightSmall")
        l:SetPoint("TOPLEFT", f, "TOPLEFT", 8, y - 3)
        l:SetWidth(78)
        l:SetText(node)
        f.nodes[i] = l
        for j, c in ipairs(B.AB_CALLS) do
            local b = Call(f, c[1], 39, 19, c[2], node, c[3])
            b:SetPoint("TOPLEFT", f, "TOPLEFT", 88 + (j - 1) * 42, y)
        end
    end
    B.ab = f
end
local function BuildWSG()
    local f = Bar("WatchXWSGCalls", 220, 198, "bgWsgPoint", "bgWsgScale", { "RIGHT", "RIGHT", -60, -80 }, "EFC is at")
    f.wxName = "Warsong Gulch call-outs"
    f.head = {}
    for c, side in ipairs({ "mine", "theirs" }) do
        local h = Text(f, "GameFontNormalSmall", "CENTER")
        h:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + (c - 1) * 104, -22)
        h:SetWidth(100)
        f.head[side] = h
        for i, s in ipairs(B.WSG_SPOTS) do
            local b = Call(f, s[1], 100, 19, s[2], side)
            b:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + (c - 1) * 104, -38 - (i - 1) * 22)
        end
    end
    local mid = Call(f, "Midfield", 204, 19, "EFC midfield")
    mid:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -38 - 5 * 22)
    for j, a in ipairs(B.WSG_ACTS) do
        local b = Call(f, a[1], 66, 19, a[2])
        b:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + (j - 1) * 69, -38 - 6 * 22 - 4)
    end
    B.wsg = f
end
-- the two flags: a row each (rows[1] the enemy carrier with your flag, rows[2] yours), the Alliance's carrier on top
-- as in the game's own flags at the top of the screen. Each row is the carrier's name in class colour and their
-- health, right after the game's flag on that line, with no background; nothing when nobody carries it (a dropped
-- flag: Dropped and its seconds). Moved away from the game's flags: our small flag before the name.
local function BuildFlags()
    local f = Bar("WatchXWSGFlags", 220, 50, "bgFlagsPoint", "bgFlagsScale", { "TOP", "TOP", 0, -110 })
    f.wxName = "Flag carriers"
    f.rows = {}
    for i, kind in ipairs({ "efc", "fc" }) do
        local r = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
        r:SetSize(212, 20)
        r:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4 - (i - 1) * 21)
        r:RegisterForClicks("AnyUp")
        r:SetAttribute("useOnKeyDown", false)
        r:SetAttribute("type1", "macro")
        r:SetAttribute("macrotext1", kind == "efc" and B.TARGET_EFC or B.TARGET_FC)
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(16, 16)
        r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.tag = Text(r, "GameFontNormalSmall")
        r.tag:SetWidth(40)
        r.tag:SetText(kind == "efc" and "EFC" or "Our FC")
        if kind == "efc" then r.tag:SetTextColor(1, 0.35, 0.35) else r.tag:SetTextColor(0.4, 1, 0.5) end
        r.name = Text(r, "GameFontHighlight")
        -- after the name: their health, "(66.0%)", or a dropped flag's seconds
        r.hp = Text(r, "GameFontHighlight")
        r.hp:SetPoint("LEFT", r.name, "RIGHT", 5, 0)
        r.right = Text(r, "GameFontHighlightSmall")
        r.right:SetPoint("LEFT", r.name, "RIGHT", 5, 0)
        r.kind = kind
        B.LayoutRow(r, false)
        r:HookScript("OnEnter", function(self)
            if ns.IsMoving and ns.IsMoving() then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(self.kind == "efc" and "The enemy carrying your flag" or "Your team's carrier of their flag", 1, 0.82, 0)
            GameTooltip:AddLine("Click: target them, in a fight too", 1, 1, 1)
            GameTooltip:Show()
        end)
        r:HookScript("OnLeave", GameTooltip_Hide)
        f.rows[i] = r
    end
    B.flags = f
end
-- who wins: the icon, "You win in 3:20" in your colour or theirs, the score it ends at
local function BuildWin()
    local f = Bar("WatchXBGWin", 220, 24, "bgWinPoint", "bgWinScale", { "TOP", "TOP", 0, -166 })
    f.wxName = "Win timer"
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(16, 16)
    f.icon:SetPoint("LEFT", f, "LEFT", 5, 0)
    f.icon:SetTexture("Interface\\Icons\\INV_Misc_PocketWatch_01")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.right = Text(f, "GameFontHighlightSmall", "RIGHT")
    f.right:SetPoint("RIGHT", f, "RIGHT", -7, 0)
    f.text = Text(f, "GameFontHighlight")
    f.text:SetPoint("LEFT", f.icon, "RIGHT", 6, 0)
    f.text:SetPoint("RIGHT", f.right, "LEFT", -6, 0)
    -- the widest line it can have, measured once its font is known (its width then fits every line)
    f.meas, f.measR = Text(f, "GameFontHighlight"), Text(f, "GameFontHighlightSmall")
    f.meas:Hide(); f.measR:Hide()
    -- lit up at a time to tell your team: a soft glow that breathes (the game animates it)
    f.glow = CreateFrame("Frame", nil, f)
    f.glow:SetAllPoints(f)
    local a = ns.C and ns.C.accent or { 1, 0.82, 0 }
    if ns.RoundBox then ns.RoundBox(f.glow, 7, "ARTWORK"):Fill(a[1], a[2], a[3], 0.22) end
    f.glow:SetAlpha(0)
    local ag = f.glow:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local an = ag:CreateAnimation("Alpha")
    an:SetFromAlpha(0.25); an:SetToAlpha(1); an:SetDuration(0.6)
    f.pulse = ag
    -- shift-click: tell your team (the game's secure button; a plain click does nothing)
    local b = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
    b:SetAllPoints(f)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("shift-type1", "macro")
    b:SetAttribute("shift-macrotext1", "")
    b:SetScript("PostClick", function(self)
        if self.wxLive or not (IsShiftKeyDown and IsShiftKeyDown()) then return end   -- (in its battleground: the game sent it)
        ns.Print("In a battleground this tells your team: " .. (B.winLine or "who wins and when, once it's known") .. ".")
    end)
    b:SetScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Shift-click to tell your team", 1, 0.82, 0)
        if B.winLine then GameTooltip:AddLine(B.winLine, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    f.btn = b
    B.win = f
end

-- ---------------------------------------------------------------- the flags' state
-- st[faction] = { s = "base" | "carried" | "dropped" | "respawn" | nil (not known), untilT = when a timer ends }
B.st = {}
function B.ResetFlags(s)
    B.st.Alliance = { s = s }
    B.st.Horde = { s = s }
end
B.ResetFlags(nil)
-- a battleground message (the game's, maybe hidden from us: then nothing)
function B.OnMessage(msg)
    msg = Plain(msg)
    if type(msg) ~= "string" then return end
    local m = msg:lower()
    local now = GetTime()
    if m:find("placed at their bases", 1, true) or m:find("let the battle for warsong gulch begin", 1, true) then
        B.ResetFlags("base")
        return
    end
    local fac = (m:find("alliance flag", 1, true) and "Alliance") or (m:find("horde flag", 1, true) and "Horde")
    if not fac then return end
    if m:find("captured the", 1, true) then
        if not (B.capturedAt and now - B.capturedAt < 5) then
            B.capturedAt = now
            for _, f in ipairs({ "Alliance", "Horde" }) do B.st[f] = { s = "respawn", untilT = now + B.RESPAWN } end
        end
    elseif m:find("picked up by", 1, true) then   -- (the carrier's name kept: the row shows it when no slot does)
        local who = msg:match("[Pp]icked up by (.-)[!%.]*%s*$")
        B.st[fac] = { s = "carried", who = who ~= "" and who or nil }
    elseif m:find("dropped by", 1, true) then
        B.st[fac] = { s = "dropped", untilT = now + B.DROP_BACK }
    elseif m:find("returned", 1, true) then
        B.st[fac] = { s = "base" }
    end
end
-- who's in the carrier slots: { harm = unit, help = unit }
function B.Carriers()
    local out = {}
    for _, u in ipairs({ "arena1", "arena2" }) do
        local ok, there = pcall(UnitExists, u)
        if ok and Plain(there) then
            local enemy = Plain(UnitIsEnemy and UnitIsEnemy("player", u))
            if enemy == nil and UnitIsFriend then
                local fr = Plain(UnitIsFriend("player", u))
                if fr ~= nil then enemy = not fr end
            end
            if enemy == nil and UnitFactionGroup then
                local fac = Plain(UnitFactionGroup(u))
                if fac then enemy = fac ~= B.Mine() end
            end
            if enemy ~= nil then out[enemy and "harm" or "help"] = u end
        end
    end
    return out
end
-- a row: who carries that flag (their name, in their class colour), or where it is and the seconds left
local function Status(fac, now)
    local s = B.st[fac] or {}
    if (s.s == "dropped" or s.s == "respawn") and s.untilT then
        local left = s.untilT - now
        if left > 0 then   -- (the seconds only with Flag timers on)
            return s.s == "dropped" and "Dropped" or "Back at base", On("bgFlagTimers") and ("%ds"):format(math.ceil(left)) or ""
        end
        B.st[fac] = { s = "base" }
        return "At base", ""
    end
    if s.s == "base" then return "At base", "" end
    return "No carrier", ""
end
-- a row by the game's flags: just the name (and what follows it); elsewhere our small flag before it
function B.LayoutRow(r, by)
    r.icon:ClearAllPoints(); r.name:ClearAllPoints()
    if by then
        r.name:SetPoint("LEFT", r, "LEFT", 2, 0)
    else
        r.icon:SetPoint("LEFT", r, "LEFT", 3, 0)
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
    end
    r.icon:SetShown(not by)
    r.tag:Hide()   -- (EFC / Our FC: the tooltip says it, the row's place in the game's order shows it)
end
-- the carrier's health after their name: from their unit (the game's slot, or where the enemy team's list saw them
-- this moment), else the last one known; hidden values the game writes itself
function B.CarrierHP(fs, unit, key, first)
    local E = ns.BGE
    if not unit and E and key and E.Find then
        local e = E.Find(key, first)
        if e and e.unit and e.unitAt and GetTime() - e.unitAt < 1 and ns.PlayerKey(e.unit) == e.key then unit = e.unit end
        if not unit then
            fs:SetText((e and e.pct and not e.dead) and ("(" .. e.pct .. "%)") or "")
            return
        end
    end
    if not unit then fs:SetText("") return end
    local c, m = tonumber(Plain(UnitHealth(unit))), tonumber(Plain(UnitHealthMax(unit)))
    if c and m and m > 0 then fs:SetText(("(%.1f%%)"):format(c / m * 100)) return end
    local scale = CurveConstants and CurveConstants.ScaleTo100
    local ok = scale and UnitHealthPercent and pcall(function() fs:SetFormattedText("(%.1f%%)", UnitHealthPercent(unit, false, scale)) end)
    if not ok then fs:SetText("") end
end
-- a click on a row: the carrier from the game's slots, else by the name the battleground said (set out of a fight)
function B.RowMacro(r, name)
    if InCombatLockdown() then return end
    local base = r.kind == "efc" and B.TARGET_EFC or B.TARGET_FC
    local mac = base
    if type(name) == "string" and name ~= "" and not name:find("[%c/;%[%]|]") then
        mac = "/cleartarget\n" .. base .. "\n/targetexact [noexists] " .. name
    end
    if r.mac ~= mac then r.mac = mac; r:SetAttribute("macrotext1", mac) end
end
function B.PaintFlags()
    local f = B.flags
    if not (f and f:IsShown()) then return end
    local now = GetTime()
    local kind = B.Kind()
    local who = (B.test or (B.moving and kind ~= "wsg")) and B.SAMPLE or B.Carriers()   -- (unlocked: how it looks)
    if kind == "wsg" and not B.moving and not db().bgFlagsPoint and now >= (B.placeAt or 0) and not InCombatLockdown() then
        B.placeAt = now + 2   -- (the game's flags come up late and change width: by them again every 2 seconds)
        B.PlaceFlags()
    end
    local mine, theirs = B.Mine(), B.Theirs()
    for _, r in ipairs(f.rows) do
        local fac = r.kind == "efc" and mine or theirs   -- (the enemy carries your flag, your carrier theirs)
        r.icon:SetTexture(B.BANNER[fac])
        local unit = who.help
        if r.kind == "efc" then unit = who.harm end
        local st = B.st[fac] or {}
        local said = st.s == "carried" and st.who or nil   -- (the battleground's message named them)
        if type(unit) == "table" then   -- (a test: a made-up carrier)
            local cr, cg, cb = K.ClassColor(unit.class)
            r.name:SetText(unit.name)
            r.name:SetTextColor(cr, cg, cb)
            r.right:SetText("")
            r.hp:SetText(unit.hp and ("(%.1f%%)"):format(unit.hp) or "")
        elseif unit or said then
            local key, full, first
            if unit then key, full, first = ns.PlayerKey(unit) end
            if not key and said then key, full, first = (said:gsub("%s+", "-")), said, said:match("^%S+") end
            if full then r.name:SetText(full) else pcall(r.name.SetText, r.name, (UnitName(unit))) end
            local cls = ns.ClassOf and unit and ns.ClassOf(unit, key, first)
            if not cls and ns.BGE and key then cls = ns.BGE.ClassFor({ key = key, first = first }) end
            local cr, cg, cb = 1, 1, 1   -- (class not told: white, not the grey of a flag at base)
            if cls then cr, cg, cb = K.ClassColor(cls) end
            r.name:SetTextColor(cr, cg, cb)
            r.right:SetText("")
            B.CarrierHP(r.hp, unit, key, first)
            if B.st[fac] then B.st[fac].s = "carried" end
            B.RowMacro(r, full)
        else
            local text, right = Status(fac, now)
            if text == "At base" or text == "No carrier" then text = "" end   -- (only news: the game's flags show the rest)
            r.name:SetText(text)
            r.name:SetTextColor(0.63, 0.63, 0.63)
            r.right:SetText(right)
            r.hp:SetText("")
            B.RowMacro(r, nil)
        end
        r.name:SetJustifyH("LEFT")
    end
end
-- the rows in the game's order (the Alliance's carrier on top), and by the game's flags at the top of the screen
-- until you move it: right after them, each row on its line (out of a fight: the rows are secure buttons)
function B.PlaceFlags()
    local f = B.flags
    if not f or InCombatLockdown() then return end
    local top = B.Mine() == "Alliance" and 2 or 1   -- (rows[2] is your carrier: an Alliance one when you're one)
    local w = UIWidgetTopCenterContainerFrame
    local by = not (db().bgFlagsPoint or B.test or B.Kind() ~= "wsg") and type(w) == "table" and w.IsShown and w:IsShown() and true or false
    if B.moving then by = B.byFlags and true or false end   -- (unlocked: as it was, till you drag it)
    local lines = {}
    if by and not B.moving then
        for _, c in ipairs({ w:GetChildren() }) do   -- (its widgets: a line for each team)
            if c.IsShown and c:IsShown() and c:GetTop() and c:GetBottom() and c:GetRight() then lines[#lines + 1] = c end
        end
        table.sort(lines, function(a, b) return a:GetTop() > b:GetTop() end)
        if #lines == 0 and w:GetTop() and w:GetRight() then lines[1] = w end
        if #lines == 0 then by = false end
        B.lines = #lines
    end
    if by and #lines > 0 then
        local ws, fs = w:GetEffectiveScale() or 1, f:GetEffectiveScale() or 1
        local right, y0 = 0, lines[1]:GetTop()
        for i = 1, math.min(2, #lines) do right = math.max(right, lines[i]:GetRight()) end
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right * ws / fs + 4, y0 * ws / fs)
        local low = 0
        for i, r in ipairs(f.rows) do
            local line = (i == top) and lines[1] or lines[2]
            local y = -4 - ((i == top) and 0 or 21)
            if line and #lines >= 2 then y = ((line:GetTop() + line:GetBottom()) / 2 - y0) * ws / fs + 10 end   -- (its middle on the line's)
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", f, "TOPLEFT", 0, y)
            low = math.min(low, y - 20)
        end
        f:SetHeight(math.max(44, -low + 4))
    elseif not by then
        if B.byFlags then K.LoadPoint(f, "bgFlagsPoint", { "TOP", "TOP", 0, -110 }) end   -- (its own place again)
        for i, r in ipairs(f.rows) do
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4 - ((i == top) and 0 or 21))
        end
        f:SetHeight(50)
    end
    if B.byFlags ~= by then
        B.byFlags = by
        for _, r in ipairs(f.rows) do B.LayoutRow(r, by) end
        B.Alpha()
    end
end
-- /wx bg check: where the flag carriers sit and why
function ns.BGCheck()
    local w = UIWidgetTopCenterContainerFrame
    local found = type(w) == "table" and w.IsShown and w:IsShown()
    if B.Kind() ~= "wsg" then
        ns.Print("The flag carriers only show in Warsong Gulch. Type /wx bg check there.")
    elseif db().bgFlagsPoint then
        ns.Print("The flag carriers sit where you moved them. Unlock, right-click them and pick Back by the game's flags.")
    elseif B.byFlags then
        ns.Print(("The flag carriers sit beside the game's flags at the top (%d lines found)."):format(B.lines or 0))
    elseif not found then
        ns.Print("The game's flags at the top weren't found, so the flag carriers sit at their own place.")
    else
        ns.Print("The game's flags were found but had no lines yet. The flag carriers move there within 2 seconds.")
    end
end
B.SAMPLE = { harm = { name = "Vexmora Ashgrave", class = "ROGUE", hp = 66 }, help = { name = "Brannoc Ironfist", class = "WARRIOR", hp = 74.4 } }

-- ---------------------------------------------------------------- who wins
-- each side's points, the most there are and its bases, from the game's score at the top of the screen:
-- { Alliance = { score, max, bases }, Horde = { … } } – nil: not a game of points, or not readable
local function Ask(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, v = pcall(fn, ...)
    if ok then return v end
end
local function Num(v) return tonumber(Plain(v)) end
function B.Scores()
    local W = C_UIWidgetManager
    if not (W and W.GetAllWidgetsBySetID and W.GetTopCenterWidgetSetID) then return nil end
    local set = Num(Ask(W.GetTopCenterWidgetSetID))
    local list = set and Ask(W.GetAllWidgetsBySetID, set)
    if type(list) ~= "table" then return nil end
    local T = Enum and Enum.UIWidgetVisualizationType or {}
    local found = {}
    for _, w in ipairs(list) do
        local id, typ = Num(w.widgetID), Num(w.widgetType)
        if id and typ == (T.DoubleStatusBar or 3) then   -- (one bar a side: Alliance on the left)
            local i = Ask(W.GetDoubleStatusBarWidgetVisualizationInfo, id)
            if type(i) == "table" then
                local a, am, h, hm = Num(i.leftBarValue), Num(i.leftBarMax), Num(i.rightBarValue), Num(i.rightBarMax)
                if a and h and (am or 0) > 0 and (hm or 0) > 0 then
                    return { Alliance = { score = a, max = am }, Horde = { score = h, max = hm } }
                end
            end
        elseif id and typ == (T.IconAndText or 0) then   -- ("Bases: 3  Resources: 1200/2000", a line a side)
            local i = Ask(W.GetIconAndTextWidgetVisualizationInfo, id)
            local text = type(i) == "table" and Plain(i.text)
            if type(text) == "string" then
                local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                local sc, mx = plain:match("(%d+)%s*/%s*(%d+)")
                if sc and tonumber(mx) > 0 then
                    local tip = type(i.tooltip) == "string" and Plain(i.tooltip) or ""
                    local fac = (plain:find("Horde") or (type(tip) == "string" and tip:find("Horde"))) and "Horde"
                        or (plain:find("Alliance") or (type(tip) == "string" and tip:find("Alliance"))) and "Alliance" or nil
                    found[#found + 1] = { score = tonumber(sc), max = tonumber(mx), bases = tonumber(plain:match("[Bb]ases:?%s*(%d+)")), fac = fac }
                end
            end
        end
    end
    if #found < 2 then return nil end
    local out = {}
    for _, e in ipairs(found) do if e.fac and not out[e.fac] then out[e.fac] = e end end
    for _, e in ipairs(found) do   -- (not named: the first is the Alliance's, as the game lays them out)
        if not e.fac then
            if not out.Alliance then e.fac = "Alliance" elseif not out.Horde then e.fac = "Horde" end
            if e.fac then out[e.fac] = e end
        end
    end
    if not (out.Alliance and out.Horde) then return nil end
    return out
end
-- each side's points as they came: { t, s, b } when they changed (the last minute)
function B.ResetWin() B.hist = { Alliance = {}, Horde = {} }; B.lastFac, B.lastLeft, B.callUntil, B.callLine = nil, nil, nil, nil end
B.ResetWin()
function B.Sample(now)
    local sc = B.Scores()
    if not sc then return nil end
    for _, fac in ipairs({ "Alliance", "Horde" }) do
        local s, h = sc[fac], B.hist[fac]
        local last = h[#h]
        if last and (s.score < last.s or (s.bases and last.b and s.bases ~= last.b)) then   -- (its bases changed: the pace afresh)
            for i = #h, 1, -1 do h[i] = nil end
            last = nil
        end
        if not last or s.score ~= last.s then h[#h + 1] = { t = now, s = s.score, b = s.bases } end
        while #h > 2 and now - h[1].t > 60 do table.remove(h, 1) end
    end
    return sc
end
-- points a second (0: none coming, nil: not known yet)
function B.Rate(fac, now, sc)
    local h = B.hist[fac]
    if sc and sc[fac] and sc[fac].bases == 0 then return 0 end
    local a, z = h[1], h[#h]
    if z and now - z.t > 25 then return 0 end   -- (nothing for a while: no bases)
    if not (a and z) or z.t - a.t < 2 then return nil end
    return (z.s - a.s) / (z.t - a.t)
end
-- who gets there first: { fac, left (seconds), final = { [side] = points then } }; { sc } alone: no pace yet
function B.Estimate(now)
    local sc = B.Sample(now)
    if not sc then return nil end
    local best
    for _, fac in ipairs({ "Alliance", "Horde" }) do
        local r, z = B.Rate(fac, now, sc), B.hist[fac][#B.hist[fac]]
        if r and r > 0 and z then
            local left = math.max(0, (sc[fac].max - z.s) / r - (now - z.t))
            if not best or left < best.left then best = { fac = fac, left = left } end
        end
    end
    if not best then return { sc = sc } end
    local other = best.fac == "Alliance" and "Horde" or "Alliance"
    local r, z = B.Rate(other, now, sc) or 0, B.hist[other][#B.hist[other]]
    local at = z and (z.s + r * (now + best.left - z.t)) or sc[other].score
    best.final = { [best.fac] = sc[best.fac].max, [other] = math.floor(math.min(sc[other].max, at)) }
    best.sc = sc
    return best
end
B.WIN_SAMPLE = { fac = "mine", left = 200, final = { mine = 2000, theirs = 1640 } }
local function Clock(sec)
    sec = math.max(0, math.floor(sec + 0.5))
    return ("%d:%02d"):format(math.floor(sec / 60), sec % 60)
end
-- the times to tell your team at (minutes left), as chosen
B.CALLS = { off = {}, ["10_5"] = { 10, 5 }, ["10_5_2_1"] = { 10, 5, 2, 1 }, every5 = { 30, 25, 20, 15, 10, 5 } }
function B.CallTimes() return B.CALLS[db() and db().bgWinCall or "10_5"] or B.CALLS["10_5"] end
-- the line for your team: "Horde wins in about 4:10, 2000 to 1650"
function B.WinLine(est, minutes)
    if not (est and est.fac) then return nil end
    local other = est.fac == "Alliance" and "Horde" or "Alliance"
    local when = minutes and (minutes .. (minutes == 1 and " minute" or " minutes")) or Clock(est.left)
    return est.fac .. " wins in about " .. when .. ", " .. est.final[est.fac] .. " to " .. est.final[other]
end
-- a time to tell them has come: lit up a while, a line in your chat, the click ready with it
function B.CallTime(m, est)
    B.callUntil = GetTime() + 20
    B.callLine = B.WinLine(est, m)
    ns.Print(B.callLine .. ". |cff999999Shift-click the win timer to tell your team.|r")
end
-- shown or hidden: not in a fight (the bar holds a secure button), then after it
local function Vis(f, on)
    if InCombatLockdown() then
        if f:IsShown() ~= on then B.after = true end
        return
    end
    f:SetShown(on and true or false)
end
function B.PaintWin()
    local f = B.win
    if not f then return end
    if not B.wantWin then Vis(f, false) return end
    local mine, theirs = B.Mine(), B.Theirs()
    local est
    if B.test or B.moving then
        local S = B.WIN_SAMPLE
        est = { fac = mine, left = S.left, final = { [mine] = S.final.mine, [theirs] = S.final.theirs } }
    else
        if Plain(GetBattlefieldWinner and GetBattlefieldWinner()) ~= nil then Vis(f, false) return end   -- (it's over)
        est = B.Estimate(GetTime())
        if not est or (est.sc and (est.sc.Alliance.score >= est.sc.Alliance.max or est.sc.Horde.score >= est.sc.Horde.max)) then
            Vis(f, false)
            return
        end
        -- a time to tell your team: crossed since the last second (the same side ahead)
        if est.fac and B.lastFac == est.fac and B.lastLeft then
            for _, m in ipairs(B.CallTimes()) do
                if B.lastLeft > m * 60 and est.left <= m * 60 then B.CallTime(m, est) end
            end
        end
        B.lastFac, B.lastLeft = est.fac, est.fac and est.left or nil
    end
    local calling = B.callUntil and GetTime() < B.callUntil
    if not calling then B.callUntil, B.callLine = nil, nil end
    B.winLine = (calling and B.callLine) or B.WinLine(est)
    if calling and not f.lit then f.lit = true; f.pulse:Play() elseif not calling and f.lit then f.lit = nil; f.pulse:Stop(); f.glow:SetAlpha(0) end
    if not InCombatLockdown() then   -- (its line in the click: set out of a fight only)
        local live = not B.test and not B.moving and (B.Kind() == "ab" or B.Kind() == "other")
        f.btn.wxLive = live
        local text = (live and B.winLine) and (B.Slash() .. B.winLine) or ""
        if f.btn.wxMacro ~= text then f.btn.wxMacro = text; f.btn:SetAttribute("shift-macrotext1", text) end
    end
    if est.fac then
        local win = est.fac == mine
        f.text:SetText((win and "|cff50e070You win in " or "|cffff6050They win in ") .. Clock(est.left) .. "|r")
        f.right:SetText("|cff999999" .. est.final[est.fac] .. " to " .. est.final[est.fac == mine and theirs or mine] .. "|r")
    else
        f.text:SetText("|cff999999Working out who wins|r")
        f.right:SetText("|cff999999" .. est.sc[mine].score .. " to " .. est.sc[theirs].score .. "|r")
    end
    -- as wide as its widest line (never cut short), 220 at the least: set out of a fight
    if not InCombatLockdown() then
        f.meas:SetText("They win in 00:00"); f.measR:SetText("0000 to 0000")
        local tw = math.max(tonumber(f.meas:GetStringWidth()) or 0, tonumber(f.text:GetStringWidth()) or 0)
        local rw = math.max(tonumber(f.measR:GetStringWidth()) or 0, tonumber(f.right:GetStringWidth()) or 0)
        local w = math.max(220, math.ceil(5 + 16 + 6 + tw + 10 + rw + 7))
        if f.wxW ~= w then f.wxW = w; f:SetWidth(w) end
    end
    Vis(f, true)
end
local winTicker
local function WinTicker(on)
    if on and not winTicker then
        winTicker = C_Timer.NewTicker(1, function() ns.Safe("win timer", B.PaintWin) end)
    elseif not on and winTicker then
        winTicker:Cancel()
        winTicker = nil
    end
end
B.WinTicking = function() return winTicker ~= nil end
-- one background for every bar (and the resurrection timer): how solid, what's on them untouched
function B.Alpha()
    local a = ns.BGAlpha()
    for _, f in ipairs(B.frames) do   -- (the flag carriers by the game's flags: no background at all)
        if ns.PanelAlpha then ns.PanelAlpha(f, f == B.flags and 0 or a) end   -- (the flag carriers: never a background)
    end
    if ns.Rez and ns.Rez.Alpha then ns.Rez.Alpha() end
    if ns.Queue and ns.Queue.Alpha then ns.Queue.Alpha() end
    if ns.BGE and ns.BGE.Alpha then ns.BGE.Alpha() end
end

-- ---------------------------------------------------------------- shown where they belong
-- each call's line in its macro: live in its battleground, otherwise empty (a click then says what it would send)
function B.Macros()
    if InCombatLockdown() then B.after = true return end
    local kind = B.Kind()
    local slash = B.Slash()
    for _, b in ipairs(B.buttons) do
        local live = not B.test and (kind == "ab" or kind == "wsg")
        b.wxLive = live
        b:SetAttribute("macrotext1", live and (slash .. B.Line(b)) or "")
    end
end
local ticker
local function Ticker(on)
    if on and not ticker then
        ticker = C_Timer.NewTicker(0.25, function() ns.Safe("battleground flags", B.PaintFlags) end)
    elseif not on and ticker then
        ticker:Cancel()
        ticker = nil
    end
end
B.Ticking = function() return ticker ~= nil end
function B.Refresh()
    if not db() then return end
    if InCombatLockdown() then B.after = true return end   -- (the bars hold the game's secure buttons)
    B.after = nil
    local kind = B.Kind()
    local all = B.test or B.moving
    local want = {
        ab = On("bgAbCalls") and (all or kind == "ab"),
        wsg = On("bgWsgCalls") and (all or kind == "wsg"),
        flags = On("bgCarriers") and (all or kind == "wsg"),
        win = On("bgWinTimer") and (all or kind == "ab" or kind == "other"),   -- (another: if its score has points)
    }
    if want.ab and not B.ab then BuildAB() end
    if want.win and not B.win then BuildWin() end
    if want.wsg and not B.wsg then BuildWSG() end
    if want.flags and not B.flags then BuildFlags() end
    if B.wsg then
        local mine, theirs = B.Mine(), B.Theirs()
        for side, fac in pairs({ mine = mine, theirs = theirs }) do
            local h, c = B.wsg.head[side], B.FACTION_RGB[fac]
            h:SetText(fac .. " base")
            h:SetTextColor(c[1], c[2], c[3])
            h:SetJustifyH("CENTER")
        end
    end
    if B.ab then B.ab:SetShown(want.ab and true or false) end
    if B.wsg then B.wsg:SetShown(want.wsg and true or false) end
    if B.flags then B.flags:SetShown(want.flags and true or false) end
    if want.flags and not db().bgFlagsByGame then db().bgFlagsPoint, db().bgFlagsByGame = nil, true end   -- (moved in the old look: by the flags now)
    if want.flags then B.PlaceFlags() end
    if kind ~= "wsg" and not B.test then B.ResetFlags(nil) end
    B.Macros()
    Ticker(want.flags and true or false)
    B.PaintFlags()
    B.wantWin = want.win and true or false
    WinTicker(B.wantWin)
    B.PaintWin()
end

-- /wx bg: all of them for 30 seconds, outside a battleground too (a click says what it would send)
function ns.BGTest()
    if InCombatLockdown() then ns.Print("Try it after the fight.") return end
    B.test = true
    B.ResetFlags("base")
    B.st[B.Theirs()] = { s = "dropped", untilT = GetTime() + B.DROP_BACK }
    B.Refresh()
    B.testTimer = C_Timer.NewTimer(30, function() B.test = nil; B.ResetFlags(nil); ns.Safe("battlegrounds", B.Refresh) end)
    if ns.BGE then ns.BGE.Test() end   -- (the enemy team's list too)
end

function ns.BGMove(on)
    if on then
        B.moving = true
        B.Refresh()
        for _, f in ipairs(B.frames) do
            if f:IsShown() then
                f:EnableMouse(true)
                f:EnableMouseWheel(true)
                B.labels[f] = B.labels[f] or K.MakeLabel(f:GetName() .. "Label")
                B.labels[f]:Set(f, B.LabelText(f))
            end
        end
        for _, b in ipairs(B.buttons) do b:EnableMouse(false) end   -- (the whole bar drags)
        if B.flags then for _, r in ipairs(B.flags.rows) do r:EnableMouse(false) end end
        if B.win then B.win.btn:EnableMouse(false) end
    else
        B.moving = nil
        for _, f in ipairs(B.frames) do
            if f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
            f:EnableMouse(false)
            f:EnableMouseWheel(false)
            if B.labels[f] then B.labels[f]:Hide() end
        end
        for _, b in ipairs(B.buttons) do b:EnableMouse(true) end
        if B.flags then for _, r in ipairs(B.flags.rows) do r:EnableMouse(true) end end
        if B.win then B.win.btn:EnableMouse(true) end
        B.Refresh()
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "GROUP_ROSTER_UPDATE",
    "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE", "CHAT_MSG_BG_SYSTEM_NEUTRAL", "ARENA_OPPONENT_UPDATE" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, msg)
    if not db() then return end
    if e == "PLAYER_ENTERING_WORLD" then   -- (a new game: its points from the start; the flags by the game's, once up)
        B.ResetWin()
        C_Timer.After(3, function() ns.Safe("battleground flags", B.PlaceFlags) end)
    end
    if e:find("^CHAT_MSG_BG_SYSTEM") then
        ns.Safe("battleground flags", B.OnMessage, msg)
        ns.Safe("battleground flags", B.PaintFlags)
    elseif e == "ARENA_OPPONENT_UPDATE" then
        ns.Safe("battleground flags", B.PaintFlags)
    elseif e == "PLAYER_REGEN_ENABLED" then
        if B.after then ns.Safe("battlegrounds", B.Refresh) end
    elseif e == "PLAYER_REGEN_DISABLED" then   -- (a fight starts: the click's line fresh while it still can be)
        ns.Safe("win timer", B.PaintWin)
    else
        ns.Safe("battlegrounds", B.Refresh)
    end
end)
