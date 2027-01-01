-- WatchX – Battlegrounds: call-outs, the flags and who wins.
-- Arathi Basin: a row for each base (1, 2-3, BIG, SAFE: how many come, in the colour of how bad it is). Warsong Gulch: where the enemy flag carrier is, on either
-- side, and midfield. Darkspear Islands: its four bases the same way, and its flag in the middle (pick up,
-- help our carrier, kill theirs). Each call can ping too, the game's own pings (a line /ping in the same macro): a
-- warning on you with an INC, their flag carrier with a call about them, yours with help. Never a ping at the mouse
-- (on the button, nowhere in the world): only a unit, and none when the unit isn't there. Forever lets addons send chat only on your own click, so each button is one
-- of the game's secure buttons running a line like "/i INC Stables" (its text set out of a fight).
-- Warsong Gulch's flags: who carries each one and the seconds until a dropped flag goes back (12) or both are back
-- after a capture (12). The game keeps the two carriers in the unit slots arena1 and arena2, one for each team, so
-- the names come from there (the battleground's messages can reach addons hidden). The timers come from those
-- messages when they can be read. A click on a row targets that carrier, in a fight too (a macro that picks the
-- slot itself). Each bar shows only in its battleground (or unlocked, or for /wx bg) and moves with Unlock bars. The
-- three battlegrounds' call-outs share one bar (one place on screen, one to move): each its own layout in it.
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
-- each base's icon on the game's map (Interface\Minimap\POIIcons, 14 to a row, 18 each): its grey one – the next four
-- are the Alliance taking it, the Alliance's, the Horde taking it, the Horde's
B.POI = "Interface\\Minimap\\POIIcons"
B.NODE_ICON = { Stables = 36, ["Gold Mine"] = 16, Blacksmith = 26, ["Lumber Mill"] = 21, Farm = 31 }
B.NODE_STATE = { [0] = "Nobody holds it", "The Alliance is taking it", "The Alliance holds it", "The Horde is taking it", "The Horde holds it" }
B.AB_X = 32   -- (the call buttons start past the icons)
-- each call: its button, the line it sends, its colour (how bad: 1 yellow, 2-3 orange, BIG red, SAFE green), its ping
B.AB_CALLS = { { "1", "1 INC %s", { 1, 0.85, 0.25 }, "warn" }, { "2-3", "2-3 INC %s", { 1, 0.55, 0.15 }, "warn" }, { "BIG", "BIG INC %s", { 1, 0.27, 0.22 }, "warn" },
    { "SAFE", "%s SAFE", { 0.35, 0.9, 0.45 } } }
B.WSG_SPOTS = { { "Flag room", "EFC in %s flag room" }, { "Tunnel", "EFC in %s tunnel" }, { "Ramp", "EFC on %s ramp" },
    { "Roof", "EFC on %s roof" }, { "GY", "EFC at %s GY" } }
-- Darkspear Islands: its bases as on its map (the Alliance starts by the north two, the Horde by the south two), each
-- with its short name on the bar; its flag in the middle, taken to a base you hold
B.DI_IDS, B.DI_NAME = { [2997] = true }, "Darkspear Islands"   -- (its map's number, from /wx bg check there)
B.DI_NODES = { { "Shipwreck Cove", "Cove" }, { "Abandoned Tower", "Tower" }, { "Camp", "Camp" }, { "Ruins", "Ruins" } }
B.DI_X = 77   -- (the call buttons start past the icon and the short name)
B.DI_ACTS = { { "Pick up", "Pick up the flag!" }, { "Help FC", "Help our flag carrier!", "fc" }, { "Kill EFC", "Kill their flag carrier!", "efc" } }
-- the ping a call sends with its line (the game's /ping: a unit's, never at the mouse), and what its tooltip says.
-- The carriers sit in arena1 / arena2 (as in Warsong Gulch); else your target, if it's an enemy
B.PING = { warn = "/ping [@player] warning",
    efc = "/ping [@arena1,harm,exists] attack; [@arena2,harm,exists] attack; [@target,harm,exists] attack",
    fc = "/ping [@arena1,help,exists] assist; [@arena2,help,exists] assist" }
B.PING_TIP = { warn = "Pings a warning on you too", efc = "Pings their flag carrier too", fc = "Pings your flag carrier too" }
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
    name, itype = Plain(name), Plain(itype)   -- (a hidden value is none: as the enemy list and Alterac Valley read them)
    if itype ~= "pvp" then return nil end
    id = tonumber(Plain(id))
    if (id and B.WSG_IDS[id]) or name == "Warsong Gulch" then return "wsg" end
    if (id and B.AB_IDS[id]) or name == "Arathi Basin" then return "ab" end
    if (id and B.DI_IDS[id]) or name == B.DI_NAME then return "di" end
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
function B.Title(f, title)
    if not title then return end
    f.title = Text(f, "GameFontNormalSmall")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -6)
    f.title:SetText(title)
    local a = ns.C and ns.C.accent
    if a then f.title:SetTextColor(a[1], a[2], a[3]) end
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
    B.Title(f, title)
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
-- the one bar the call-outs share: where Arathi Basin's was before (its place and size taken over, the old ones gone)
function B.Calls()
    if B.box then return B.box end
    local d = db()
    if d.bgCallPoint == nil and d.bgAbPoint ~= nil then d.bgCallPoint, d.bgCallScale = d.bgAbPoint, d.bgAbScale end
    d.bgAbPoint, d.bgAbScale, d.bgWsgPoint, d.bgWsgScale, d.bgDiPoint, d.bgDiScale = nil, nil, nil, nil, nil, nil
    B.box = Bar("WatchXBGCalls", 200, 140, "bgCallPoint", "bgCallScale", { "RIGHT", "RIGHT", -60, 140 })
    B.box.wxName = "Battleground call-outs"
    return B.box
end
-- a battleground's layout in it: no background of its own (the bar's), its title, as big as the bar is made for it
local function Panel(name, w, h, title)
    local box = B.Calls()
    local f = CreateFrame("Frame", name, box)
    f:SetSize(w, h)
    f:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
    f:Hide()
    B.Title(f, title)
    return f
end
-- the call-outs to show: your battleground's (its switch on), or unlocked or for /wx bg one that's on (Arathi Basin's first)
B.CALL_KEYS, B.CALL_ORDER = { ab = "bgAbCalls", wsg = "bgWsgCalls", di = "bgDiCalls" }, { "ab", "wsg", "di" }
function B.CallsKind(kind, all)
    if B.CALL_KEYS[kind] and On(B.CALL_KEYS[kind]) then return kind end
    if not all then return nil end
    for _, k in ipairs(B.CALL_ORDER) do if On(B.CALL_KEYS[k]) then return k end end
    return nil
end
-- Unlock bars' Hide on the bar: all three call-outs off
function B.CallsOff()
    for _, key in pairs(B.CALL_KEYS) do db()[key] = false end
    B.Refresh()
end
function B.LabelText(f)
    return "|cffffd100" .. (f.wxName or "") .. "|r · drag to move · wheel: size (" .. K.Pct(f:GetScale()) .. ")"
end
-- a call's look: the enemy team list's (and the Enemies list's) rows – flat, a tint of its colour behind (a dark
-- one without), white words, a light under the mouse; no rounded button
function B.Tint(b, rgb)
    if not b.wxBg then return end
    if rgb then b.wxBg:SetVertexColor(rgb[1] * 0.3, rgb[2] * 0.3, rgb[3] * 0.3, 0.9)
    else b.wxBg:SetVertexColor(0.13, 0.13, 0.13, 0.9) end
end
function B.RowLook(b, rgb)
    b.wxBg = b:CreateTexture(nil, "BACKGROUND")
    b.wxBg:SetAllPoints()
    b.wxBg:SetTexture("Interface\\Buttons\\WHITE8X8")
    B.Tint(b, rgb)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture("Interface\\Buttons\\WHITE8X8")
    hl:SetVertexColor(1, 1, 1, 0.1)
    if b.SetPushedTextOffset then b:SetPushedTextOffset(0, -1) end
end
-- one call: the game's secure button with the line it sends (its macro set by B.Macros, out of a fight)
local function Call(parent, label, w, h, fmt, side, rgb, ping)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    B.RowLook(b, rgb)
    b:SetSize(w, h or 19)
    local font = w >= 60 and "GameFontHighlight" or "GameFontHighlightSmall"   -- (the narrow ones: Arathi Basin's)
    b:SetNormalFontObject(ns.FontObj(font))
    b:SetHighlightFontObject(ns.FontObj(font))
    b.wxBtnFont = true
    if rgb then   -- (its colour: the word too)
        label = ("|cff%02x%02x%02x"):format(rgb[1] * 255, rgb[2] * 255, rgb[3] * 255) .. label .. "|r"
        b.wxRGB = rgb
    end
    b:SetText(label)
    local fs = b:GetFontString()
    if fs then fs.wxFont = true end
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "macro")
    b:SetAttribute("macrotext1", "")
    b.wxFmt, b.wxSide, b.wxPing = fmt, side, ping
    b:SetScript("PostClick", function(self)
        if self.wxLive then return end   -- (in its battleground: the game sent it)
        ns.Print("In a battleground this tells your team: " .. B.Line(self))
    end)
    b:HookScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Tells your team", 1, 0.82, 0)
        GameTooltip:AddLine(B.Line(self), 1, 1, 1, true)
        if B.Ping(self) then GameTooltip:AddLine(B.PING_TIP[self.wxPing], 0.6, 0.6, 0.6, true) end
        GameTooltip:Show()
    end)
    b:HookScript("OnLeave", GameTooltip_Hide)
    B.buttons[#B.buttons + 1] = b
    return b
end
-- the line a call sends (a side's name in it: your faction's base or theirs), WatchX's name before it
function B.Line(b)
    if b.wxTactic then return ns.TAG .. B.Tactic() end
    local side = b.wxSide == "mine" and B.Mine() or b.wxSide == "theirs" and B.Theirs() or b.wxSide
    if side then return ns.TAG .. b.wxFmt:format(side) end
    return ns.TAG .. b.wxFmt
end
-- the ping line a call sends with it (nil: none, or pings off in Settings > Battlegrounds)
function B.Ping(b) return On("bgPing") and b.wxPing and B.PING[b.wxPing] or nil end

local function BuildAB()
    local f = Panel("WatchXABCalls", B.AB_X + 3 * 42 + 39 + 8, 140, "Call out")
    f.nodes = {}
    for i, node in ipairs(B.NODES) do
        local y = -24 - (i - 1) * 22
        local n = CreateFrame("Frame", nil, f)   -- (the base's icon, as the map has it now: its name on the mouse)
        n:SetSize(19, 19)
        n:SetPoint("TOPLEFT", f, "TOPLEFT", 8, y)
        n.icon = n:CreateTexture(nil, "ARTWORK")
        n.icon:SetAllPoints()
        n.icon:SetTexture(B.POI)
        n.node = node
        n:EnableMouse(true)
        n:SetScript("OnEnter", function(self)
            if ns.IsMoving and ns.IsMoving() then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine(self.node, 1, 0.82, 0)
            GameTooltip:AddLine(B.NODE_STATE[self.state or 0] or "", 1, 1, 1)
            GameTooltip:Show()
        end)
        n:SetScript("OnLeave", GameTooltip_Hide)
        f.nodes[i] = n
        for j, c in ipairs(B.AB_CALLS) do
            local b = Call(f, c[1], 39, 19, c[2], node, c[3], c[4])
            b:SetPoint("TOPLEFT", f, "TOPLEFT", B.AB_X + (j - 1) * 42, y)
        end
    end
    B.ab = f
    B.PaintNodes()
end
-- the place of a map icon in its sheet (the game's own way where it has it)
function B.PoiCoords(index)
    local f = (C_Minimap and C_Minimap.GetPOITextureCoords) or GetPOITextureCoords
    if f then
        local ok, x1, x2, y1, y2 = pcall(f, index)
        if ok and tonumber(x1) and tonumber(x2) and tonumber(y1) and tonumber(y2) then return x1, x2, y1, y2 end
    end
    local c, r = index % 14, math.floor(index / 14)
    return c * 18 / 256, (c * 18 + 18) / 256, r * 18 / 512, (r * 18 + 18) / 512
end
-- the game's map pins where you are, by name: { [name] = { id, tex (its place in the map icons), atlas, desc (who holds it) } }
function B.MapPois()
    local out = {}
    if not (C_Map and C_Map.GetBestMapForUnit and C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap) then return out end
    local okM, map = pcall(C_Map.GetBestMapForUnit, "player")
    map = okM and Plain(map)
    if not map then return out end
    local ok, ids = pcall(C_AreaPoiInfo.GetAreaPOIForMap, map)
    for _, id in ipairs(ok and type(ids) == "table" and ids or {}) do
        local okI, info = pcall(C_AreaPoiInfo.GetAreaPOIInfo, map, id)
        local name = okI and type(info) == "table" and Plain(info.name)
        if type(name) == "string" then
            local atlas, desc = Plain(info.atlasName), Plain(info.description)
            out[name] = { id = id, tex = tonumber(Plain(info.textureIndex)), atlas = type(atlas) == "string" and atlas ~= "" and atlas or nil,
                desc = type(desc) == "string" and desc ~= "" and desc or nil }
        end
    end
    return out
end
-- each base's icon as it is on the map now, by its name (the game's map pins in Arathi Basin): grey, the Alliance's
-- or the Horde's, half one while it's being taken. Not on the map (outside it, another language): grey
function B.NodeIcons()
    local live = {}
    for name, p in pairs(B.MapPois()) do
        if p.tex and B.NODE_ICON[name] then live[name] = p.tex end
    end
    return live
end
function B.PaintNodes()
    local f = B.ab
    if not f then return end
    local live = B.NodeIcons()
    for _, n in ipairs(f.nodes) do
        local base = B.NODE_ICON[n.node]
        local idx = live[n.node]
        if not (idx and idx >= base and idx <= base + 4) then idx = base end   -- (one not of this base: its grey)
        n.state = idx - base
        n.icon:SetTexCoord(B.PoiCoords(idx))
    end
end
-- Darkspear Islands: a row for each base, its icon as the game's map has it (none until the map has one) and its short
-- name, the full one and who holds it on the mouse; the flag's row under them
local function DINodeTip(self)
    if ns.IsMoving and ns.IsMoving() then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(self.node, 1, 0.82, 0)
    if self.state then GameTooltip:AddLine(self.state, 1, 1, 1) end
    GameTooltip:Show()
end
local function BuildDI()
    local f = Panel("WatchXDICalls", B.DI_X + 3 * 42 + 39 + 8, 143, "Call out")
    f.nodes = {}
    for i, nd in ipairs(B.DI_NODES) do
        local y = -24 - (i - 1) * 22
        local n = CreateFrame("Frame", nil, f)
        n:SetSize(B.DI_X - 12, 19)
        n:SetPoint("TOPLEFT", f, "TOPLEFT", 8, y)
        n.icon = n:CreateTexture(nil, "ARTWORK")
        n.icon:SetSize(19, 19)
        n.icon:SetPoint("LEFT", n, "LEFT", 0, 0)
        n.icon:Hide()
        n.name = Text(n)
        n.name:SetPoint("LEFT", n, "LEFT", 23, 0)
        n.name:SetText(nd[2])
        n.node = nd[1]
        n:EnableMouse(true)
        n:SetScript("OnEnter", DINodeTip)
        n:SetScript("OnLeave", GameTooltip_Hide)
        f.nodes[i] = n
        for j, c in ipairs(B.AB_CALLS) do
            local b = Call(f, c[1], 39, 19, c[2], nd[1], c[3], c[4])
            b:SetPoint("TOPLEFT", f, "TOPLEFT", B.DI_X + (j - 1) * 42, y)
        end
    end
    local y = -24 - #B.DI_NODES * 22 - 4
    f.flag = Text(f)
    f.flag:SetPoint("LEFT", f, "TOPLEFT", 8 + 23, y - 9.5)
    f.flag:SetText("Flag")
    for j, a in ipairs(B.DI_ACTS) do
        local b = Call(f, a[1], 53, 19, a[2], nil, nil, a[3])
        b:SetPoint("TOPLEFT", f, "TOPLEFT", B.DI_X + (j - 1) * 56, y)
    end
    B.di = f
    B.PaintDI()
end
function B.PaintDI()
    local f = B.di
    if not f then return end
    local pois = B.MapPois()
    for _, n in ipairs(f.nodes) do
        local p = pois[n.node]
        n.state = p and p.desc or nil
        if p and p.atlas then
            n.icon:SetAtlas(p.atlas)
            n.icon:Show()
        elseif p and p.tex then
            n.icon:SetTexture(B.POI)
            n.icon:SetTexCoord(B.PoiCoords(p.tex))
            n.icon:Show()
        else
            n.icon:Hide()
        end
    end
end
-- Warsong Gulch's plan, for the Tactic button (one line in the chat: under 255 letters)
B.WSG_TACTIC = "TACTIC: RUSH AND CONTROL MIDDLE - KILL HEALERS FIRST - WATCH FOR PINGS WHERE THE FC IS"
-- the line it sends: your own words (Settings > Battlegrounds) or the one above – one line, no more than chat takes
B.TACTIC_MAX = 200
function B.Clean(t)
    t = tostring(t or ""):gsub("[\r\n]+", " "):gsub("|", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return t:sub(1, B.TACTIC_MAX)
end
function B.Tactic()
    local t = db() and db().bgWsgTactic
    t = type(t) == "string" and B.Clean(t) or ""
    return t ~= "" and t or B.WSG_TACTIC
end
function B.SetTactic(t)
    if not db() then return end
    t = B.Clean(t)
    db().bgWsgTactic = (t ~= "" and t ~= B.WSG_TACTIC) and t or nil
    if B.Macros then ns.Safe("battlegrounds", B.Macros) end   -- (in a fight: as it ends)
end
-- the FC button: the line, then your focus on their carrier (the game's slot that's an enemy) in the same macro
B.WSG_FOCUS = "FOCUS FC - KILL THEIR FLAG CARRIER"
B.FOCUS_EFC = "/focus [@arena1,harm,exists] arena1; [@arena2,harm,exists] arena2"
-- the Assist FC button: the line, then your target the one your own carrier has targeted (a right-click: only that)
B.WSG_ASSIST = "ASSIST OUR FC - KILL WHO IS ON THEM"
B.ASSIST_FC = "/assist [@arena1,help,exists] arena1; [@arena2,help,exists] arena2"
local function BuildWSG()
    local f = Panel("WatchXWSGCalls", 220, 38 + 5 * 22 + 22 + 19 + 7, "EFC is at")
    f.head, f.cols = {}, {}
    for c, side in ipairs({ "mine", "theirs" }) do
        local h = Text(f, "GameFontNormalSmall", "CENTER")
        h:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + (c - 1) * 104, -22)
        h:SetWidth(100)
        f.head[side] = h
        f.cols[side] = {}
        for i, s in ipairs(B.WSG_SPOTS) do
            local b = Call(f, s[1], 100, 19, s[2], side, nil, "efc")
            b:SetPoint("TOPLEFT", f, "TOPLEFT", 8 + (c - 1) * 104, -38 - (i - 1) * 22)
            f.cols[side][i] = b
        end
    end
    local mid = Call(f, "Midfield", 100, 19, "EFC midfield", nil, nil, "efc")
    mid:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -38 - 5 * 22)
    -- everyone on their carrier: the call, your focus on them and a ping on them (on the map too). No skull: the game
    -- blocks an addon's mark (seen: the "blocked" box), and /tm in the macro would take it off again on a second click
    local fc = Call(f, "FC", 100, 19, B.WSG_FOCUS, nil, { 1, 0.3, 0.25 }, "efc")
    fc:SetPoint("TOPLEFT", f, "TOPLEFT", 112, -38 - 5 * 22)
    fc.wxExtra = B.FOCUS_EFC
    fc:HookScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        GameTooltip:AddLine("Sets your focus on their flag carrier too", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    f.fc = fc
    -- the plan for the game, to the whole team at the start (no ping: it's no place)
    local tac = Call(f, "Tactic", 100, 19, B.WSG_TACTIC, nil, { 1, 0.82, 0 })
    tac.wxTactic = true   -- (its line: B.Tactic(), your own words if you wrote some)
    tac:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -38 - 6 * 22)
    f.tactic = tac
    -- everyone to your own carrier: the call, your target what they have targeted and a ping on them. In a fight too
    -- (the macro picks the slot). A right-click takes the target only, so it can be used again and again with no chat
    local as = Call(f, "Assist FC", 100, 19, B.WSG_ASSIST, nil, { 0.35, 1, 0.45 }, "fc")
    as:SetPoint("TOPLEFT", f, "TOPLEFT", 112, -38 - 6 * 22)
    as.wxExtra = B.ASSIST_FC
    as:SetAttribute("type2", "macro")
    as:SetAttribute("macrotext2", B.ASSIST_FC)
    as:HookScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        GameTooltip:AddLine("Targets who your flag carrier has targeted too", 0.6, 0.6, 0.6, true)
        GameTooltip:AddLine("Right-click: only the target, no chat or ping", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    f.assist = as
    B.wsg = f
end
-- the two flags: only added to the game's own flags at the top of the screen in Warsong Gulch, the carrier's name in
-- class colour and their health right after the game's flag on its line (rows[1] the enemy carrier with your flag,
-- rows[2] yours; the Alliance's on top, as the game has them). No box, no flag of our own, nothing when nobody
-- carries it, never moved (not in Unlock bars): without the game's flags, nothing at all.
local function BuildFlags()
    local f = CreateFrame("Frame", "WatchXWSGFlags", UIParent)
    f:SetSize(220, 50)
    f:SetFrameStrata("MEDIUM")
    f:SetPoint("TOP", UIParent, "TOP", 0, -110)
    f:EnableMouse(false)
    f:Hide()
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
        r.name = Text(r, "GameFontHighlight")
        r.name:SetPoint("LEFT", r, "LEFT", 2, 0)
        r.hp = Text(r, "GameFontHighlight")   -- (after the name: their health, "(66.0%)")
        r.hp:SetPoint("LEFT", r.name, "RIGHT", 5, 0)
        r.kind = kind
        r:Hide()   -- (till it's by the game's flags)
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
        ns.Print("In a battleground this tells your team: " .. (B.winLine and ns.TAG .. B.winLine or "who wins and when, once it's known") .. ".")
    end)
    b:SetScript("OnEnter", function(self)
        if ns.IsMoving and ns.IsMoving() then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Shift-click to tell your team", 1, 0.82, 0)
        if B.winLine then GameTooltip:AddLine(ns.TAG .. B.winLine, 1, 1, 1, true) end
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
-- the flags' state kept through a /reload in the same game (the messages that told it don't come again: seen in game,
-- the enemy carrier's name gone till the next pickup). The same game: the time it has run fits the time since
function B.RunSecs()
    if not GetBattlefieldInstanceRunTime then return nil end
    local ok, ms = pcall(GetBattlefieldInstanceRunTime)
    ms = ok and tonumber(Plain(ms))
    return (ms and ms > 0) and ms / 1000 or nil
end
function B.SaveFlags()
    local run, d = B.RunSecs(), db()
    if not (run and d) then return end
    local now, keep = GetTime(), {}
    for fac, st in pairs(B.st) do
        keep[fac] = { s = st.s, who = st.who, left = st.untilT and (st.untilT - now) or nil }
    end
    d.bgFlagSave = { run = run, t = time(), st = keep }
end
function B.LoadFlags()
    local d = db()
    local sv, run = d and d.bgFlagSave, B.RunSecs()
    if type(sv) ~= "table" or not run then return end
    local since = time() - (sv.t or 0)
    if math.abs((run - (sv.run or 0)) - since) > 15 or type(sv.st) ~= "table" then d.bgFlagSave = nil return end   -- (another game)
    for _, fac in ipairs({ "Alliance", "Horde" }) do
        if (B.st[fac] or {}).s ~= nil then return end   -- (told since: that's newer)
    end
    local now = GetTime()
    for fac, st in pairs(sv.st) do
        if type(st) == "table" and (fac == "Alliance" or fac == "Horde") then
            B.st[fac] = { s = st.s, who = st.who, untilT = st.left and (now + st.left - since) or nil }
        end
    end
end
-- a battleground message (the game's, maybe hidden from us: then nothing)
function B.OnMessage(msg)
    B.OnMessageRead(msg)
    if B.Kind() == "wsg" then B.SaveFlags() end
end
function B.OnMessageRead(msg)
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
-- who's in the carrier slots: { harm = unit, help = unit }. The game can keep an enemy's side from addons: then their
-- team on the scoreboard, and last the other side from the slot it does tell (a slot for each team; seen in game: the
-- enemy carrier's name never came while yours did)
B.SLOTS = { "arena1", "arena2" }   -- (made once: asked four times a second all through a game)
function B.Carriers()
    local out, unsure = {}, {}
    for _, u in ipairs(B.SLOTS) do
        local ok, there = pcall(UnitExists, u)
        if ok and Plain(there) then
            local enemy = B.SlotSide(u)
            if enemy ~= nil then out[enemy and "harm" or "help"] = u else unsure[#unsure + 1] = u end
        end
    end
    if #unsure == 1 then
        if out.help and not out.harm then out.harm = unsure[1] elseif out.harm and not out.help then out.help = unsure[1] end
    end
    return out
end
-- a carrier slot's side: true an enemy, false one of yours, nil the game won't say
function B.SlotSide(u)
    local enemy = Plain(UnitIsEnemy and UnitIsEnemy("player", u))
    if enemy == nil and UnitIsFriend then
        local fr = Plain(UnitIsFriend("player", u))
        if fr ~= nil then enemy = not fr end
    end
    if enemy == nil and UnitCanAttack then enemy = Plain(UnitCanAttack("player", u)) end
    if enemy == nil and UnitFactionGroup then
        local fac = Plain(UnitFactionGroup(u))
        if fac then enemy = fac ~= B.Mine() end
    end
    if enemy == nil then   -- (their team on the scoreboard: 0 Horde, 1 Alliance)
        local key = ns.PlayerKey and ns.PlayerKey(u)
        local mine = B.Mine() == "Horde" and 0 or 1
        for _, r in ipairs(key and ns.score and ns.score.rows or {}) do
            if r.key == key and r.fac then enemy = r.fac ~= mine break end
        end
    end
    if type(enemy) ~= "boolean" then return nil end
    return enemy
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
    local who = B.test and B.SAMPLE or B.Carriers()
    if now >= (B.placeAt or 0) and not InCombatLockdown() then
        B.placeAt = now + 2   -- (the game's flags come up late and change width: by them again every 2 seconds)
        B.PlaceFlags()
    end
    local mine, theirs = B.Mine(), B.Theirs()
    for _, r in ipairs(f.rows) do
        local fac = r.kind == "efc" and mine or theirs   -- (the enemy carries your flag, your carrier theirs)
        local unit = who.help
        if r.kind == "efc" then unit = who.harm end
        local st = B.st[fac] or {}
        local said = st.s == "carried" and st.who or nil   -- (the battleground's message named them)
        if type(unit) == "table" then   -- (a test: a made-up carrier)
            local cr, cg, cb = K.ClassColor(unit.class)
            r.name:SetText(unit.name)
            r.name:SetTextColor(cr, cg, cb)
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
            B.CarrierHP(r.hp, unit, key, first)
            if B.st[fac] then B.st[fac].s = "carried" end
            B.RowMacro(r, full)
        else   -- (nobody carries it: nothing, the game's flag says the rest)
            r.name:SetText("")
            r.hp:SetText("")
            B.RowMacro(r, nil)
        end
    end
end
-- the game's flags: the frame holding them and its lines (a team each), in the game's frame at the top in the middle
-- or the one under the minimap (Forever has Warsong Gulch's there, seen in game: the names never came). The lines
-- with the score on them ("1/3") are surely the flags'; none read: the top frame's lines, as before
function B.FlagLines()
    local function Lines(w, scored)
        if type(w) ~= "table" or not (w.IsShown and w:IsShown()) then return nil end
        local out = {}
        for _, c in ipairs({ w:GetChildren() }) do   -- (its widgets: a line for each team)
            if c.IsShown and c:IsShown() and c:GetTop() and c:GetBottom() and c:GetRight() then
                local take = not scored
                if scored and ns.BGE and ns.BGE.Walk then
                    local fs = {}
                    pcall(ns.BGE.Walk, c, fs, 5)
                    for _, t in ipairs(fs) do
                        local ok, txt = pcall(t.GetText, t)
                        txt = ok and Plain(txt) or nil
                        if type(txt) == "string" and txt:find("%d+%s*/%s*%d+") then take = true break end
                    end
                end
                if take then out[#out + 1] = c end
            end
        end
        return out
    end
    local T, M = UIWidgetTopCenterContainerFrame, UIWidgetBelowMinimapContainerFrame
    for _, w in ipairs({ M, T }) do
        local l = Lines(w, true)
        if l and #l > 0 then return w, l end
    end
    local l = Lines(T, false)
    if not l then return nil, {} end
    if #l == 0 and T:GetTop() and T:GetRight() then l[1] = T end
    return T, l
end
-- where a line of the game's flags ends: past its flag. The game's line is as wide as its crest and score only, the
-- flag (shown when it's carried) sits just right of the score, outside it (seen in game: the name over the flag)
function B.LineRight(line)
    local r = line:GetRight() or 0
    local d = line.DynamicIconButton
    if type(d) ~= "table" or not d.GetRight then return r end
    local ok, dr = pcall(d.GetRight, d)
    if ok and type(dr) == "number" then return math.max(r, dr) end
    local okW, w = pcall(d.GetWidth, d)
    return r + ((okW and type(w) == "number" and w > 0) and w or 32)
end
-- the rows in the game's order (the Alliance's carrier on top), right after the game's flags, each on its line (out of
-- a fight: the rows are secure buttons); the game's flags not there: the rows hidden
function B.PlaceFlags()
    local f = B.flags
    if not f or InCombatLockdown() then return end
    local top = B.Mine() == "Alliance" and 2 or 1   -- (rows[2] is your carrier: an Alliance one when you're one)
    local w, lines = nil, {}
    if B.Kind() == "wsg" then w, lines = B.FlagLines() end
    table.sort(lines, function(a, b) return a:GetTop() > b:GetTop() end)
    B.lines, B.flagFrame = #lines, w
    local by = #lines > 0
    if by then
        local ws, fs = w:GetEffectiveScale() or 1, f:GetEffectiveScale() or 1
        local right, y0 = 0, lines[1]:GetTop()
        for i = 1, math.min(2, #lines) do right = math.max(right, B.LineRight(lines[i])) end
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
    end
    for _, r in ipairs(f.rows) do r:SetShown(by) end
    B.byFlags = by
end
-- /wx bg check: where the flag carriers sit and why
function ns.BGCheck()
    local found = B.FlagLines() ~= nil
    if ns.Rez and ns.Rez.CheckLine then ns.Rez.CheckLine() end
    if ns.AV and ns.AV.InAV() then ns.AV.Check(); B.ScoreCheck() return end
    if B.Kind() == "di" then B.DICheck(); B.ScoreCheck() return end
    if B.Kind() ~= "wsg" then
        ns.Print("The flag carriers only show in Warsong Gulch. Type /wx bg check there.")
    elseif B.byFlags then
        local where = (B.flagFrame ~= nil and B.flagFrame == UIWidgetBelowMinimapContainerFrame) and "under the minimap" or "at the top"
        ns.Print(("The flag carriers' names sit right after the game's flags %s (%d lines found)."):format(where, B.lines or 0))
    elseif not found then
        ns.Print("The game's flags at the top weren't found, so there's nowhere to add the flag carriers' names.")
    else
        ns.Print("The game's flags were found but had no lines yet. The names come within 2 seconds.")
    end
    if B.Kind() == "wsg" then B.SlotCheck() end
    B.ScoreCheck()
end
-- the game's carrier slots and the flags' last messages: where each carrier's name comes from
function B.SlotCheck()
    local parts = {}
    for _, u in ipairs({ "arena1", "arena2" }) do
        local ok, there = pcall(UnitExists, u)
        if ok and Plain(there) then
            local _, full = ns.PlayerKey(u)
            local side = B.SlotSide(u)
            parts[#parts + 1] = ("%s has %s (%s)"):format(u, full or "a name the game hides",
                side == true and "an enemy" or side == false and "one of yours" or "the game won't say whose")
        else
            parts[#parts + 1] = u .. " is empty"
        end
    end
    local said = {}
    for _, fac in ipairs({ "Alliance", "Horde" }) do
        local st = B.st[fac] or {}
        local word = ({ base = "at its base", dropped = "dropped", respawn = "captured" })[st.s or ""] or "not told"
        said[#said + 1] = ("the %s flag %s"):format(fac, st.s == "carried" and ("picked up by " .. (st.who or "someone")) or word)
    end
    ns.Print("The game's carrier slots: " .. table.concat(parts, ", ") .. ". The last messages said " .. table.concat(said, " and ") .. ".")
end
-- what the scoreboard tells of who heals (the enemies' healers come from it in a battleground)
function B.ScoreCheck()
    local t = ns.score and ns.score.told
    if t and t.n > 0 then
        ns.Print(("Healers: of the scoreboard's %d players, the game tells the talent spec of %d, the role of %d and the healing of %d.")
            :format(t.n, t.spec, t.role, t.heal))
        if (t.hid or 0) > 0 then
            ns.Print(("It hides the talent spec of %d healing classes till the game ends, so the game itself draws their + on the enemy list from it."):format(t.hid))
        end
    end
    local esc = ns.BGE and ns.BGE.EscLine and ns.BGE.EscLine()
    if esc then ns.Print(esc) end
end
-- in Darkspear Islands: which of its bases the game's map has by name (their icons come from there), and its pins
function B.DICheck()
    local pois, have, names = B.MapPois(), 0, {}
    for _, nd in ipairs(B.DI_NODES) do if pois[nd[1]] then have = have + 1 end end
    for name in pairs(pois) do names[#names + 1] = name end
    table.sort(names)
    local id = GetInstanceInfo and tonumber(Plain(select(8, GetInstanceInfo())))
    ns.Print(("Darkspear Islands, map %s. The game's map has %d of its %d bases by name."):format(tostring(id or "?"), have, #B.DI_NODES))
    if have < #B.DI_NODES then
        ns.Print("The map's pins here are " .. (#names > 0 and table.concat(names, ", ") or "none") .. ". A base the map hasn't got shows without its icon.")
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
        local k = B.Kind()
        local live = not B.test and not B.moving and (k == "ab" or k == "di" or k == "other")
        f.btn.wxLive = live
        local text = (live and B.winLine) and (B.Slash() .. ns.TAG .. B.winLine) or ""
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
    for _, f in ipairs(B.frames) do
        if ns.PanelAlpha then ns.PanelAlpha(f, a) end
    end
    if ns.Rez and ns.Rez.Alpha then ns.Rez.Alpha() end
    if ns.Queue and ns.Queue.Alpha then ns.Queue.Alpha() end
    if ns.BGE and ns.BGE.Alpha then ns.BGE.Alpha() end
    if ns.AV and ns.AV.Alpha then ns.AV.Alpha() end
end

-- ---------------------------------------------------------------- shown where they belong
-- each call's line in its macro: live in its battleground, otherwise empty (a click then says what it would send)
function B.Macros()
    if InCombatLockdown() then B.after = true return end
    local kind = B.Kind()
    local slash = B.Slash()
    B.lastSlash = slash
    for _, b in ipairs(B.buttons) do
        local live = not B.test and (kind == "ab" or kind == "wsg" or kind == "di")
        b.wxLive = live
        local ping = B.Ping(b)
        local mac = live and (slash .. B.Line(b) .. (b.wxExtra and ("\n" .. b.wxExtra) or "") .. (ping and ("\n" .. ping) or "")) or ""
        if #mac > 255 then mac = mac:gsub(ns.TAG, "", 1) end   -- (a macro holds no more: its line without the name)
        if b.wxMac ~= mac then b.wxMac = mac; b:SetAttribute("macrotext1", mac) end   -- (only a changed one: 14 to 53 of them)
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
    ns.Safe("honor bar", B.HideHonor)   -- (in a fight too, unless the game guards its frame)
    if InCombatLockdown() then B.after = true return end   -- (the bars hold the game's secure buttons)
    B.after = nil
    local kind = B.Kind()
    local all = B.test or B.moving
    local calls = B.CallsKind(kind, all)   -- (one battleground's call-outs in the bar they share)
    local want = {
        ab = calls == "ab", wsg = calls == "wsg", di = calls == "di",
        flags = On("bgCarriers") and kind == "wsg",   -- (only added to the game's own flags: there, a test there too)
        win = On("bgWinTimer") and (all or kind == "ab" or kind == "di" or kind == "other"),   -- (another: if its score has points)
    }
    if want.ab and not B.ab then BuildAB() end
    if want.win and not B.win then BuildWin() end
    if want.wsg and not B.wsg then BuildWSG() end
    if want.di and not B.di then BuildDI() end
    if want.flags and not B.flags then BuildFlags() end
    if B.wsg then
        local mine, theirs = B.Mine(), B.Theirs()
        for side, fac in pairs({ mine = mine, theirs = theirs }) do
            local h, c = B.wsg.head[side], B.FACTION_RGB[fac]
            h:SetText(fac .. " base")
            h:SetTextColor(c[1], c[2], c[3])
            h:SetJustifyH("CENTER")
            for _, b in ipairs(B.wsg.cols[side]) do B.Tint(b, c) end   -- (each side's spots in its colour)
        end
    end
    if B.ab then B.ab:SetShown(want.ab) end
    if want.ab then B.PaintNodes() end
    if B.di then B.di:SetShown(want.di) end
    if want.di then B.PaintDI() end
    if B.wsg then B.wsg:SetShown(want.wsg) end
    if B.box then   -- (the shared bar: as big as the one shown in it)
        local panel = calls and B[calls]
        if panel then B.box:SetSize(panel:GetWidth(), panel:GetHeight()) end
        B.box:SetShown(panel and true or false)
    end
    if B.flags then B.flags:SetShown(want.flags and true or false) end
    if want.flags then B.PlaceFlags() end
    if kind ~= "wsg" and not B.test then B.ResetFlags(nil) end
    B.Macros()
    Ticker(want.flags and true or false)
    B.PaintFlags()
    B.wantWin = want.win and true or false
    WinTicker(B.wantWin)
    B.PaintWin()
end

-- The game's honor bar (with your XP bar, over the action bars): Forever has no honor levels, so in a battleground it
-- only ever says "Honor 0 / 5500". Settings > Battlegrounds: hidden there (on as standard). The game stacks your bottom
-- action bars over its frame while that's shown, so the frame is hidden right as the game shows it – hooked on its own
-- CheckForLayoutChange, which it runs after showing it and before it lays the bars out: they don't make room for it.
-- Its alpha made whole as well (no fade-in for the game to start on a hidden frame). Nothing of the game's written or
-- called: hidden and shown only. Shown again as the game would have it out of the battleground, with another bar in
-- it, in Edit Mode or the switch off.
B.honorHid = setmetatable({}, { __mode = "k" })   -- (the game's frames WatchX hid)
B.honorHooked = setmetatable({}, { __mode = "k" })
function B.HonorOn() return On("bgHideHonor") end
function B.HonorFrames()
    local M = StatusTrackingBarManager
    local E = StatusTrackingBarInfo and StatusTrackingBarInfo.BarsEnum
    return (M and type(M.barContainers) == "table") and M.barContainers or {}, E and E.Honor, E and E.None, M
end
-- it may be shown or hidden now: not in a fight if the game guards it then (one of your bars hung on it)
function B.MayTouch(c) return not (InCombatLockdown() and c.IsProtected and c:IsProtected()) end
function B.HonorWanted(c, honor)
    local E = EditModeManagerFrame
    local editing = (E and E.IsEditModeActive and E:IsEditModeActive()) or c.isInEditMode
    local inBG = B.Kind() ~= nil or (C_PvP and C_PvP.IsActiveBattlefield and C_PvP.IsActiveBattlefield())
    return B.HonorOn() and inBG and not editing and c.shownBarIndex == honor
end
-- hooked as WatchX loads (a /reload in a battleground: the game shows its honor bar before WatchX's first event)
function B.HookHonor()
    local conts, _, _, M = B.HonorFrames()
    if not hooksecurefunc then return end
    local function Again() if db() then ns.Safe("honor bar", B.HideHonor) end end
    if M and not B.honorHooked[M] and type(M.CheckForLayoutChange) == "function" then
        B.honorHooked[M] = true
        hooksecurefunc(M, "CheckForLayoutChange", Again)
    end
    for _, c in ipairs(conts) do
        if type(c) == "table" and not B.honorHooked[c] then
            B.honorHooked[c] = true
            for _, m in ipairs({ "ApplyPendingBarToShow", "UpdateShownState" }) do
                if type(c[m]) == "function" then hooksecurefunc(c, m, Again) end
            end
        end
    end
end
function B.HideHonor()
    local conts, honor, none = B.HonorFrames()
    if not honor then return false end
    B.HookHonor()
    local any = false
    for _, c in ipairs(conts) do
        if type(c) == "table" and c.Hide then
            if B.HonorWanted(c, honor) then
                if c:IsShown() and B.MayTouch(c) then
                    c:SetAlpha(1)
                    c:Hide()
                end
                B.honorHid[c] = true
                any = true
            elseif B.honorHid[c] then
                if B.MayTouch(c) then
                    B.honorHid[c] = nil
                    if not c:IsShown() and (c.shownBarIndex ~= none or c.isInEditMode) then c:Show() end
                end
            end
        end
    end
    return any
end

-- /wx bg: all of them for 30 seconds, outside a battleground too (a click says what it would send)
function ns.BGTest()
    if InCombatLockdown() then ns.Print("Try it after the fight.") return end
    B.test = true
    if B.Kind() ~= "wsg" then   -- (in a Warsong Gulch game the flags stay as they are: what the game said of them doesn't come again)
        B.testFlags = true
        B.ResetFlags("base")
        B.st[B.Theirs()] = { s = "dropped", untilT = GetTime() + B.DROP_BACK }
    end
    B.Refresh()
    if B.testTimer then B.testTimer:Cancel() end   -- (again within 30 s: its full 30 from now)
    B.testTimer = C_Timer.NewTimer(30, function()
        B.test = nil
        if B.testFlags then B.testFlags = nil; B.ResetFlags(nil) end   -- (only the made-up ones taken away)
        ns.Safe("battlegrounds", B.Refresh)
    end)
    if ns.BGE then ns.BGE.Test() end   -- (the enemy team's list too)
    if ns.AV then ns.AV.Test() end   -- (and Alterac Valley's bar)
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
        for _, bar in pairs({ ab = B.ab, di = B.di }) do for _, n in ipairs(bar.nodes) do n:EnableMouse(false) end end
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
        for _, bar in pairs({ ab = B.ab, di = B.di }) do for _, n in ipairs(bar.nodes) do n:EnableMouse(true) end end
        if B.win then B.win.btn:EnableMouse(true) end
        B.Refresh()
    end
end

pcall(B.HookHonor)
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "GROUP_ROSTER_UPDATE",
    "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE", "CHAT_MSG_BG_SYSTEM_NEUTRAL", "ARENA_OPPONENT_UPDATE", "AREA_POIS_UPDATED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e, msg)
    if not db() then return end
    if e == "PLAYER_ENTERING_WORLD" then   -- (a new game: its points from the start; the flags by the game's, once up)
        B.ResetWin()
        if B.Kind() == "wsg" then ns.Safe("battleground flags", B.LoadFlags) end   -- (a /reload in the game: its flags as they were)
        C_Timer.After(3, function() ns.Safe("battleground flags", B.PlaceFlags) end)
    end
    if e:find("^CHAT_MSG_BG_SYSTEM") then
        ns.Safe("battleground flags", B.OnMessage, msg)
        ns.Safe("battleground flags", B.PaintFlags)
    elseif e == "ARENA_OPPONENT_UPDATE" then
        ns.Safe("battleground flags", B.PaintFlags)
    elseif e == "AREA_POIS_UPDATED" then   -- (a base taken: its icon as the map has it – in a fight too, just pictures)
        if B.ab and B.ab:IsShown() then ns.Safe("battlegrounds", B.PaintNodes) end
        if B.di and B.di:IsShown() then ns.Safe("battlegrounds", B.PaintDI) end
    elseif e == "PLAYER_REGEN_ENABLED" then
        if B.after then ns.Safe("battlegrounds", B.Refresh) end
    elseif e == "PLAYER_REGEN_DISABLED" then   -- (a fight starts: the click's line fresh while it still can be)
        ns.Safe("win timer", B.PaintWin)
    elseif e == "GROUP_ROSTER_UPDATE" then   -- (in bursts in a battleground: only the chat the calls go to depends on it)
        if B.after or B.Slash() ~= B.lastSlash then ns.Safe("battlegrounds", B.Refresh) end
    else
        ns.Safe("battlegrounds", B.Refresh)
    end
end)
