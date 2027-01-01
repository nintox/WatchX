-- WatchX – Made by Rikerud
-- UI: the settings window (/wx; Options > AddOns > WatchX opens it), mini bar, guide, minimap button,
-- the secure chat log bar and the "held back" send bar.
-- Look: Blizzard's own. Windows (History, guide) get the dark stone frame with a gold trim and a
-- header plate; the small bars (mini bar, Nearby, XP, alerts, menus) and the settings window the tooltip edge.
-- Flat dark buttons with a gold edge, gold headings.

local _, ns = ...

local PAD = 12
local MINI_H, TARGET_H = 26, 42   -- the mini bar, and the bar it grows into when something is up
local BG = { 0.05, 0.045, 0.04, 0.92 }     -- warm near-black
local EDGE = { 0.80, 0.64, 0.30, 1 }       -- WoW Forever's gold (the unit frame rings)
local ACCENT = { 1, 0.82, 0 }              -- Blizzard gold
local TH = { name = "forever", head = { 0.8, 0.64, 0.3 } }   -- the theme in use (ns.ApplyTheme fills it, in place)
local LOGO = "Interface\\AddOns\\WatchX\\Media\\logo"   -- Media/logo.tga (made by Media/make_logo.py)

local mini, settingsPage, settingsCategory, helpFrame, prompt, sendBar
local promptPending = false
local db = function() return ns.db end

-- ---------------------------------------------------------------- the 2026 look
-- Flat black and grey, rounded corners, thin lines and one accent (the look's: gold, silver or blue), in Inter
-- (bundled, SIL Open Font License: Media/Fonts/Inter-OFL.txt). The game draws no rounded boxes, so they're made of
-- pieces: a quarter of a small circle (Media/UI, made by Media/make_ui.py) in each corner, plain ones between.
-- All drawn once, as a frame is made – nothing each frame.
do
    local M = "Interface\\AddOns\\WatchX\\Media\\UI\\"
    ns.UIM = M
    -- the two grounds a look sits on: black and grey (Gold, Silver, Dark), or a blue-grey slate (Slate)
    ns.BASES = {
        black = {
            win = { 0.078, 0.078, 0.078 }, bar = { 0.059, 0.059, 0.059 }, card = { 0.106, 0.106, 0.106 },
            line = { 0.165, 0.165, 0.165 }, row = { 0.141, 0.141, 0.141 }, field = { 0.063, 0.063, 0.063 },
            fieldEdge = { 0.208, 0.208, 0.208 }, btn = { 0.149, 0.149, 0.149 }, btnEdge = { 0.227, 0.227, 0.227 },
            text = { 0.922, 0.922, 0.922 }, muted = { 0.627, 0.627, 0.627 }, dim = { 0.529, 0.529, 0.529 },
            off = { 0.18, 0.18, 0.18 }, knobOff = { 0.584, 0.584, 0.584 },
        },
        slate = {
            win = { 0.063, 0.078, 0.102 }, bar = { 0.051, 0.067, 0.086 }, card = { 0.082, 0.102, 0.129 },
            line = { 0.133, 0.161, 0.196 }, row = { 0.118, 0.141, 0.173 }, field = { 0.059, 0.075, 0.094 },
            fieldEdge = { 0.169, 0.2, 0.239 }, btn = { 0.122, 0.149, 0.184 }, btnEdge = { 0.184, 0.22, 0.263 },
            text = { 0.91, 0.922, 0.937 }, muted = { 0.596, 0.631, 0.675 }, dim = { 0.498, 0.533, 0.576 },
            off = { 0.145, 0.173, 0.208 }, knobOff = { 0.545, 0.584, 0.631 },
        },
    }
    ns.C = { green = { 0.31, 0.784, 0.541 }, red = { 0.88, 0.376, 0.353 }, accent = { 0.914, 0.725, 0.286 } }
    for k, v in pairs(ns.BASES.black) do ns.C[k] = { v[1], v[2], v[3] } end   -- (the look sets the ground and the accent: ns.ApplyTheme)
    local C = ns.C
    -- a rounded box on a frame (r: the corners' radius): box:Fill(r, g, b, a), box:Edge(r, g, b, a) – a 1 px line
    -- round it, made the first time it's asked for – and box:SetShown(v). layer: "HIGHLIGHT" for one that only
    -- shows under the mouse.
    local WHITE = "Interface\\Buttons\\WHITE8X8"
    local QUARTER = { { "TOPLEFT", 0, 0.5, 0, 0.5 }, { "TOPRIGHT", 0.5, 1, 0, 0.5 }, { "BOTTOMLEFT", 0, 0.5, 0.5, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 } }
    local Box = {}
    Box.__index = Box
    function Box:Fill(r, g, b, a) for _, x in ipairs(self.fill) do x:SetVertexColor(r, g, b, a or 1) end end
    function Box:Edge(r, g, b, a)
        if not self.edge then
            local f, rad, e = self.f, self.r, {}
            local ring = M .. "ring" .. math.max(3, math.min(12, math.floor(rad + 0.5)))   -- (1 unit thick at this radius)
            for i, q in ipairs(QUARTER) do
                local t = f:CreateTexture(nil, self.edgeLayer, nil, self.sub)
                t:SetTexture(ring); t:SetTexCoord(q[2], q[3], q[4], q[5]); t:SetSize(rad, rad); t:SetPoint(q[1])
                e[i] = t
            end
            for i = 5, 8 do e[i] = f:CreateTexture(nil, self.edgeLayer, nil, self.sub); e[i]:SetTexture(WHITE) end
            e[5]:SetPoint("TOPLEFT", f, "TOPLEFT", rad, 0); e[5]:SetPoint("TOPRIGHT", f, "TOPRIGHT", -rad, 0); e[5]:SetHeight(1)
            e[6]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", rad, 0); e[6]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -rad, 0); e[6]:SetHeight(1)
            e[7]:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -rad); e[7]:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, rad); e[7]:SetWidth(1)
            e[8]:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -rad); e[8]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, rad); e[8]:SetWidth(1)
            self.edge = e
            if self.hidden then for _, x in ipairs(e) do x:Hide() end end
        end
        for _, x in ipairs(self.edge) do x:SetVertexColor(r, g, b, a or 1) end
    end
    function Box:SetShown(v)
        self.hidden = not v
        for _, x in ipairs(self.fill) do x:SetShown(v and true or false) end
        if self.edge then for _, x in ipairs(self.edge) do x:SetShown(v and true or false) end end
    end
    function ns.RoundBox(f, r, layer, sub)
        r = r or 8
        local box = setmetatable({ f = f, r = r, sub = sub or 0, edgeLayer = layer == "HIGHLIGHT" and "HIGHLIGHT" or "BORDER", fill = {} }, Box)
        local tex = r > 6 and (M .. "circle") or (M .. "corner")   -- (big enough not to be blown up on a sharp screen)
        for i, q in ipairs(QUARTER) do
            local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
            t:SetTexture(tex); t:SetTexCoord(q[2], q[3], q[4], q[5]); t:SetSize(r, r); t:SetPoint(q[1])
            box.fill[i] = t
        end
        for i = 5, 7 do box.fill[i] = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0); box.fill[i]:SetTexture(WHITE) end
        local fl = box.fill
        fl[5]:SetPoint("TOPLEFT", f, "TOPLEFT", r, 0); fl[5]:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -r, -r)
        fl[6]:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -r); fl[6]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, r)
        fl[7]:SetPoint("TOPLEFT", f, "BOTTOMLEFT", r, r); fl[7]:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -r, 0)
        return box
    end
    -- a frame in the look: rounded, filled and edged – and SetBackdropColor / SetBackdropBorderColor on it repaint
    -- the box, so code written for the old backdrops works on it as it is
    local function BoxFill(self, r, g, b, a) self.wxBox:Fill(r, g, b, a) end
    local function BoxEdge(self, r, g, b, a) self.wxBox:Edge(r, g, b, a) end
    function ns.Panel(f, r, fill, edge, alpha)
        local box = ns.RoundBox(f, r or 8)
        fill = fill or C.win
        box:Fill(fill[1], fill[2], fill[3], alpha or 1)
        if edge ~= false then edge = edge or C.line; box:Edge(edge[1], edge[2], edge[3], 1) end
        f.wxBox, f.SetBackdropColor, f.SetBackdropBorderColor = box, BoxFill, BoxEdge
        return box
    end
    -- a line icon from Media/UI (i_<name>), tinted
    function ns.Icon(parent, name, size, c, layer)
        local t = parent:CreateTexture(nil, layer or "ARTWORK")
        t:SetTexture(M .. "i_" .. name)
        t:SetSize(size or 16, size or 16)
        c = c or C.muted
        t:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
        return t
    end

    -- the fonts: Inter in four weights, and the game's font objects each with one of ours in its place (what a
    -- window's texts use is swapped as it's first shown: ns.Modernize)
    local F = "Interface\\AddOns\\WatchX\\Media\\Fonts\\Inter-"
    ns.FONTS = { regular = F .. "Regular.ttf", medium = F .. "Medium.ttf", semibold = F .. "SemiBold.ttf", bold = F .. "Bold.ttf" }
    function ns.Font(fs, weight, size, flags)
        if not (fs and fs.SetFont) then return fs end
        local ok, set = pcall(fs.SetFont, fs, ns.FONTS[weight or "regular"] or ns.FONTS.regular, size or 12, flags or "")
        if (not ok or set == false) and fs.SetFontObject then fs:SetFontObject("GameFontHighlight") end
        if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
        return fs
    end
    -- the game's font object -> ours: weight, size, colour ("accent": the look's)
    local SPEC = {
        GameFontHighlight = { "medium", 13, "text" }, GameFontHighlightSmall = { "regular", 12, "text" },
        GameFontHighlightLeft = { "medium", 13, "text" }, GameFontHighlightSmallLeft = { "regular", 12, "text" },
        GameFontWhite = { "regular", 12, "text" }, GameFontWhiteSmall = { "regular", 11, "text" },
        GameFontHighlightMedium = { "semibold", 14, "text" }, GameFontHighlightLarge = { "semibold", 16, "text" },
        GameFontHighlightHuge = { "bold", 20, "text" }, GameFontNormalHuge = { "bold", 20, "text" },
        GameFontNormal = { "semibold", 13, "accent" }, GameFontNormalSmall = { "semibold", 11, "accent" },
        GameFontNormalLeft = { "semibold", 13, "accent" }, GameFontNormalMed3 = { "semibold", 14, "accent" },
        GameFontNormalLarge = { "bold", 17, "text" }, GameFontNormalMed2 = { "semibold", 14, "accent" },
        GameFontDisable = { "regular", 13, "muted" }, GameFontDisableSmall = { "regular", 12, "muted" },
        GameFontDisableLarge = { "semibold", 16, "muted" }, GameFontDisableSmallLeft = { "regular", 12, "muted" },
        GameFontGreen = { "medium", 13, nil }, GameFontGreenSmall = { "regular", 12, nil }, GameFontRed = { "medium", 13, nil },
        GameFontRedSmall = { "regular", 12, nil }, GameFontNormalSmall2 = { "semibold", 11, "accent" },
        ChatFontNormal = { "regular", 13, "text" }, ChatFontSmall = { "regular", 12, "text" },
        NumberFontNormal = { "semibold", 12, nil }, NumberFontNormalSmall = { "semibold", 11, nil },
    }
    local ours, byObj = {}, nil
    -- ours for one of the game's (by name), made the first time
    function ns.FontObj(name)
        if ours[name] then return ours[name] end
        local s = SPEC[name]
        if not (s and CreateFont) then return name end
        local o = CreateFont("WatchXFont_" .. name)
        if not o then return name end
        pcall(o.SetFont, o, ns.FONTS[s[1]], s[2], "")
        local c = s[3] and C[s[3]]
        if c and o.SetTextColor then o:SetTextColor(c[1], c[2], c[3])
        elseif _G[name] and _G[name].GetTextColor and o.SetTextColor then o:SetTextColor(_G[name]:GetTextColor()) end
        if o.SetShadowOffset then o:SetShadowOffset(0, 0) end
        if _G[name] and _G[name].GetJustifyH and o.SetJustifyH then pcall(o.SetJustifyH, o, _G[name]:GetJustifyH()) end
        ours[name] = o
        return o
    end
    local function Ours(obj)
        if not byObj then
            byObj = {}
            for name in pairs(SPEC) do if _G[name] then byObj[_G[name]] = name end end
        end
        local name = obj and byObj[obj]
        return name and ns.FontObj(name), name
    end
    local function Near(a, b) return a and b and math.abs(a - b) < 0.02 end
    -- one text: the game's font object swapped for ours – its own colour kept, if it was given one
    local function Text(fs)
        if fs.wxFont or not fs.GetFontObject then return end
        fs.wxFont = true
        local obj = fs:GetFontObject()
        local new = Ours(obj)
        if not new or type(new) == "string" then return end
        local path = fs.GetFont and fs:GetFont()
        local opath = obj.GetFont and obj:GetFont()
        if path and opath and path ~= opath then return end   -- (a font of its own: left as it is)
        local r, g, b, a = fs:GetTextColor()
        local dr, dg, db2 = obj:GetTextColor()
        fs:SetFontObject(new)
        if r and not (Near(r, dr) and Near(g, dg) and Near(b, db2)) then fs:SetTextColor(r, g, b, a) end
        if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
    end
    ns.ModernText = Text
    -- how tall a text is as it will show: in our font, not the game's narrower one it may have been made with (a page
    -- is laid out before it's first shown, and our font then wraps it onto more lines than were made room for)
    function ns.TextH(fs)
        if not (fs and fs.GetStringHeight) then return nil end
        Text(fs)
        return tonumber(fs:GetStringHeight())
    end
    -- an edit box made from the game's template: its three pieces hidden, a field in the look under it
    local function Field(e)
        if e.wxField then return end
        e.wxField = true
        local any
        for _, k in ipairs({ "Left", "Middle", "Right", "Mid" }) do
            local t = rawget(e, k)
            if type(t) == "table" and t.SetAlpha then t:SetAlpha(0); any = true end
        end
        if not any then return end
        local f = CreateFrame("Frame", nil, e)
        f:SetPoint("TOPLEFT", e, "TOPLEFT", -6, 3)
        f:SetPoint("BOTTOMRIGHT", e, "BOTTOMRIGHT", 2, -3)
        -- under the box, but above the window it's in: on the window's own level the game may draw the window's plain
        -- fill over the field's round corners (the box one up when there's no room between)
        local lv = e:GetFrameLevel() or 1
        local p = e.GetParent and e:GetParent()
        local pl = p and p.GetFrameLevel and p:GetFrameLevel()
        if pl and lv - 1 <= pl then lv = pl + 2; e:SetFrameLevel(lv) end
        f:SetFrameLevel(math.max(0, lv - 1))
        local box = ns.RoundBox(f, 6)
        box:Fill(C.field[1], C.field[2], C.field[3], 1)
        box:Edge(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
        e.wxFieldBox = box
    end
    -- a scroll bar from the game's template: a thin rounded thumb, the arrows and the track out of sight
    local function Scroller(sb)
        if sb.wxScroll then return end
        sb.wxScroll = true
        for _, k in ipairs({ "ScrollUpButton", "ScrollDownButton", "Track", "Background" }) do
            local b = rawget(sb, k)
            if type(b) == "table" and b.SetAlpha then b:SetAlpha(0) end
        end
        local th = sb.GetThumbTexture and sb:GetThumbTexture()
        if th then
            th:SetTexture("Interface\\Buttons\\WHITE8X8")
            th:SetVertexColor(C.btnEdge[1], C.btnEdge[2], C.btnEdge[3], 1)
            th:SetWidth(5)
        end
    end
    -- a frame and everything in it, in the look: texts, buttons' fonts, edit boxes, scroll bars. Again on each show
    -- (cheap: what's done is marked) – for rows made after the first.
    local function Walk(f, depth)
        if depth > 24 then return end
        if f.GetRegions then
            for _, r in ipairs({ f:GetRegions() }) do
                if not r.wxFont and r.GetObjectType and r:GetObjectType() == "FontString" then Text(r) end
            end
        end
        local kind = f.GetObjectType and f:GetObjectType()
        if (kind == "Button" or kind == "CheckButton") and not f.wxBtnFont and f.GetNormalFontObject then
            f.wxBtnFont = true
            for _, k in ipairs({ "Normal", "Highlight", "Disabled" }) do
                local get, set = f["Get" .. k .. "FontObject"], f["Set" .. k .. "FontObject"]
                local o = get and get(f)
                local new = o and Ours(o)
                if new and type(new) ~= "string" and set then set(f, new) end
            end
            local fs = f.GetFontString and f:GetFontString()
            if fs then fs.wxFont = true end
        elseif kind == "EditBox" then
            if not f.wxFont and f.GetFontObject then
                f.wxFont = true
                local new = Ours(f:GetFontObject())
                if new and type(new) ~= "string" then f:SetFontObject(new)
                elseif f.GetFont then   -- (a template's font given no name – the game's narrow chat font: ours)
                    local path = f:GetFont()
                    if type(path) == "string" and not path:find("WatchX") then f:SetFontObject(ns.FontObj("ChatFontNormal")) end
                end
            end
            Field(f)
        elseif kind == "Slider" and type(rawget(f, "ScrollUpButton")) == "table" then
            Scroller(f)
        end
        local sbar = rawget(f, "ScrollBar")
        if type(sbar) == "table" and sbar.GetObjectType then Scroller(sbar) end
        if f.GetChildren then
            for _, c in ipairs({ f:GetChildren() }) do Walk(c, depth + 1) end
        end
    end
    function ns.Modernize(f)
        if f then Walk(f, 0) end
    end
    -- made in the look, and kept in it: every time it's shown
    function ns.KeepModern(f)
        if f.wxKeep or not f.HookScript then return end
        f.wxKeep = true
        f:HookScript("OnShow", function(self) ns.Modernize(self) end)
        if f.IsShown and f:IsShown() and C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Modernize(f) end) end
    end
end

-- ---------------------------------------------------------------- style helpers

-- The tooltip look for the small bars and menus: blue-black, a rounded silver edge. (Plain textures if the
-- client has no backdrops.) Built once, out of combat; the backdrop only redraws textures, so it's fine on frames
-- that turn protected later.
local function Backdrop(f, info)
    if not BackdropTemplateMixin then return false end
    if not f.SetBackdrop then
        Mixin(f, BackdropTemplateMixin)
        f:HookScript("OnSizeChanged", f.OnBackdropSizeChanged)
    end
    f:SetBackdrop(info)
    return true
end
-- (the old tooltip look for cards and menus is gone: they're all ns.Panel now)
-- The small bars and menus (the mini bar, the Enemies list, menus …): the window's slate, rounded, a thin line round it.
local function Flat(f, alpha)
    ns.Panel(f, 7, ns.C.win, ns.C.line, alpha or BG[4])
    ns.KeepModern(f)
end
-- how solid such a bar's background and its line are (0: gone, only what's on it shows), its text untouched
function ns.PanelAlpha(f, a)
    local box = f and f.wxBox
    if not box then return end
    a = math.max(0, math.min(1, tonumber(a) or 1))
    if f.wxBgA == a then return end
    f.wxBgA = a
    local w, l = ns.C.win, ns.C.line
    box:Fill(w[1], w[2], w[3], BG[4] * a)
    box:Edge(l[1], l[2], l[3], a)
end

-- Titles and headings: Inter SemiBold (the name stays for the old call sites; Cinzel is still bundled for the bars'
-- own fonts).
ns.TITLE_FONT = "Interface\\AddOns\\WatchX\\Media\\Fonts\\Inter-SemiBold.ttf"
function ns.TitleFont(fs, size)
    if not (fs and fs.SetFont) then return fs end
    local ok, set = pcall(fs.SetFont, fs, ns.TITLE_FONT, size or 15, "")
    if not ok or set == false then fs:SetFontObject("GameFontNormal") end
    if fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
    fs.wxFont = true
    return fs
end
ns.STONE = { 0.078, 0.078, 0.078 }   -- the windows' ground (ns.C.win: set by the look)
ns.GOLD_HI = { 0.922, 0.922, 0.922 }  -- the windows' titles: near white (ns.C.text)

-- A window: the slate, rounded, a thin line round it, the title at the top left in near white. Its texts, fields and
-- scroll bars are put in the look as it's shown (ns.Modernize).
local function Window(f, title)
    ns.Panel(f, 10, ns.C.win, ns.C.line, 1)   -- (solid: nothing of the game shows through behind the text)
    local glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)   -- (kept for the old call sites: nothing to see)
    glow:Hide()
    local text = f:CreateFontString(nil, "OVERLAY")
    ns.Font(text, "semibold", 15)
    text.wxFont = true
    text:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
    text:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -13)
    text:SetText(title or "")
    f.plateText, f.titleGlow = text, glow
    ns.KeepModern(f)
    return text
end

-- The look: the same shapes, a ground and one accent – "forever": WoW Forever's gold on black (normal), "era": silver
-- on black (beside another addon's classic look of the game, by itself), "dark": gold on black, and the whole game
-- darker if you like (DarkGame.lua), "slate": a cool blue on a blue-grey slate. Every frame takes its colours from here as it's made, so the look is set when the saved settings
-- load, before any frame is built; a change shows after a reload.
do
local THEMES = {
    forever = { label = "Gold", accent = { 0.914, 0.725, 0.286 } },
    era = { label = "Silver", accent = { 0.765, 0.8, 0.839 } },
    dark = { label = "Dark", accent = { 0.914, 0.725, 0.286 } },
    slate = { label = "Slate", accent = { 0.435, 0.718, 0.91 }, base = "slate" },
}
ns.THEME_ORDER = { "forever", "era", "dark", "slate" }
ns.THEMES = THEMES
-- the look when none is chosen: the silver one beside another addon's classic look of the game (it follows it: on
-- with it, off without), else Forever's gold
function ns.ThemeAuto() return (ns.GameWin and ns.GameWin.Classic and ns.GameWin.Classic()) and "era" or "forever" end
function ns.ThemeName() local t = db() and db().theme return THEMES[t or ""] and t or ns.ThemeAuto() end
function ns.ApplyTheme(name)
    local t = THEMES[name or ""] or THEMES.forever
    TH.name = THEMES[name or ""] and name or "forever"
    local C = ns.C
    for k, v in pairs(ns.BASES[t.base or "black"]) do for i = 1, 3 do C[k][i] = v[i] end end   -- (in place: kept by reference)
    for i = 1, 3 do
        C.accent[i] = t.accent[i]
        ACCENT[i], TH.head[i] = t.accent[i], t.accent[i]
        BG[i], EDGE[i] = C.win[i], C.line[i] + 0.04
        ns.STONE[i], ns.GOLD_HI[i] = C.win[i], C.text[i]
    end
    BG[4], EDGE[4] = 0.96, 1
    TH.tint = nil
end
function ns.WindowBorder() return "round:" .. TH.name end   -- (tests)
-- WatchX's logo (and the chat's icon) in the look's colours: Media/logo (gold: Gold, Dark), logo_silver, logo_slate
function ns.LookSuffix() return TH.name == "era" and "_silver" or TH.name == "slate" and "_slate" or "" end
function ns.Logo() return LOGO .. ns.LookSuffix() end
-- A colour made for the old gold-on-stone look, in this one: a gold or warm light (a highlight, a selection) – the
-- accent, as bright; a warm dark (stone, brown) – the grey of the same lightness.
function ns.Tone(r, g, b, a)
    local l = 0.3 * r + 0.59 * g + 0.11 * b
    if r > 0.5 and r > b * 1.5 and g > b * 1.2 then
        local A, k = ns.C.accent, math.min(1.2, l / 0.76)
        return math.min(1, A[1] * k), math.min(1, A[2] * k), math.min(1, A[3] * k), a or 1
    end
    local w = ns.C.win   -- (the ground's own tint: none on black, blue on the slate)
    local lw = 0.3 * w[1] + 0.59 * w[2] + 0.11 * w[3]
    local tr, tg, tb = w[1] / lw, w[2] / lw, w[3] / lw
    if l > 0.4 then   -- (a light one: a light grey, a touch of the ground's tint)
        return math.min(1, l * (0.88 + 0.12 * tr)), math.min(1, l * (0.88 + 0.12 * tg)), math.min(1, l * (0.88 + 0.12 * tb)), a or 1
    end
    return math.min(1, l * tr), math.min(1, l * tg), math.min(1, l * tb), a or 1
end
-- the accent as a colour code for a line of text ("|cffe9b949"), read as it's painted (the look sets it at load)
function ns.AccentCode()
    local A = ns.C.accent
    return ("|cff%02x%02x%02x"):format(math.floor(A[1] * 255 + 0.5), math.floor(A[2] * 255 + 0.5), math.floor(A[3] * 255 + 0.5))
end
ns.ApplyTheme("forever")
end

-- The bars' look (the cast bar's and the shield's): crisp – one clean run of colour, dark at its start, bright at its
-- leading edge, a thin light along its top, a glow on the edge – and heating up as it goes (the cast bar as the cast
-- runs, the shield as it's eaten). Its colours: the bar's own (Glow) or a set – Ember, Frost, Arcane, Fel, Holy;
-- Plain: the old look. All drawn by the game (gradients, animations): no Lua per frame.
do
    local SETS = {   -- the dark start, the leading edge, its light
        ember = { { 0.5, 0.06, 0.02 }, { 1, 0.55, 0.08 }, { 1, 0.85, 0.4 } },
        frost = { { 0.04, 0.16, 0.5 }, { 0.35, 0.75, 1 }, { 0.85, 0.95, 1 } },
        arcane = { { 0.28, 0.05, 0.5 }, { 0.8, 0.4, 1 }, { 1, 0.8, 1 } },
        fel = { { 0.05, 0.3, 0.04 }, { 0.45, 1, 0.15 }, { 0.85, 1, 0.55 } },
        holy = { { 0.55, 0.4, 0.06 }, { 1, 0.88, 0.4 }, { 1, 1, 0.85 } },
    }
    ns.FX_ORDER = { "glow", "ember", "frost", "arcane", "fel", "holy", "plain" }
    ns.FX_NAMES = { glow = "Glow", ember = "Ember", frost = "Frost", arcane = "Arcane", fel = "Fel", holy = "Holy", plain = "Plain" }
    function ns.FXStyle(v) return (SETS[v or ""] or v == "plain") and v or "glow" end
    function ns.FXColors(style, c)
        local set = SETS[style or ""]
        if set then return set[1], set[2], set[3] end
        c = c or { 1, 0.7, 0 }
        local r, g, b = c[1] or 1, c[2] or 0.7, c[3] or 0
        return { r * 0.42, g * 0.42, b * 0.42 }, { r, g, b }, { r + (1 - r) * 0.6, g + (1 - g) * 0.6, b + (1 - b) * 0.6 }
    end
    -- a colour run on a texture: a at its start (left / bottom), b at its end
    function ns.FXGradient(tex, a, b, orient, alphaA, alphaB)
        if not (CreateColor and tex and tex.SetGradient) then return false end
        return pcall(tex.SetGradient, tex, orient or "HORIZONTAL", CreateColor(a[1], a[2], a[3], alphaA or 1), CreateColor(b[1], b[2], b[3], alphaB or 1))
    end
    -- the parts on a bar's fill: the light along its top, the glow on its leading edge, the heat over it
    function ns.FXParts(parent, fill, vert)
        local fx = {}
        fx.hi = parent:CreateTexture(nil, "OVERLAY", nil, 1)
        fx.hi:SetTexture("Interface\\Buttons\\WHITE8X8")
        fx.hi:SetBlendMode("ADD")
        fx.glow = parent:CreateTexture(nil, "OVERLAY", nil, 2)
        fx.glow:SetTexture("Interface\\Buttons\\WHITE8X8")
        fx.glow:SetBlendMode("ADD")
        fx.heat = parent:CreateTexture(nil, "ARTWORK", nil, 3)
        fx.heat:SetTexture("Interface\\Buttons\\WHITE8X8")
        fx.heat:SetBlendMode("BLEND")   -- (added on, it turned the whole bar white – seen in game)
        fx.heat:SetAllPoints(fill)
        fx.fill, fx.vert = fill, vert
        return fx
    end
    -- lay them out (size: the bar's thickness) and colour them; false: hidden (Plain)
    function ns.FXPaint(fx, on, base, hot, light, size)
        fx.hi:SetShown(on); fx.glow:SetShown(on); fx.heat:SetShown(on)
        if not on then return end
        local fill, vert = fx.fill, fx.vert
        fx.hi:ClearAllPoints(); fx.glow:ClearAllPoints()
        if vert then
            fx.hi:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0); fx.hi:SetPoint("BOTTOMLEFT", fill, "BOTTOMLEFT", 0, 0); fx.hi:SetWidth(1)
            fx.glow:SetPoint("TOP", fill, "TOP", 0, 0); fx.glow:SetSize(size, math.max(4, size * 1.2))
            ns.FXGradient(fx.glow, hot, light, "VERTICAL", 0, 0.5)
            ns.FXGradient(fx.heat, light, light, "VERTICAL", 0, 0.3)
        else
            fx.hi:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0); fx.hi:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0); fx.hi:SetHeight(1)
            fx.glow:SetPoint("RIGHT", fill, "RIGHT", 0, 0); fx.glow:SetSize(math.max(4, size * 1.2), size)
            ns.FXGradient(fx.glow, hot, light, "HORIZONTAL", 0, 0.5)
            -- the heat: the leading part a little lighter (at most 30 % of the way to its light), the start as it was
            ns.FXGradient(fx.heat, light, light, "HORIZONTAL", 0, 0.3)
        end
        fx.hi:SetVertexColor(1, 1, 1, 0.22)
    end
end

-- A tab: a WatchX button with an icon before its name; the one that's on has a gold edge and gold name, the others
-- are dimmed (ns.TabState).
function ns.StyleTab(b, icon, coords)
    if icon then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(14, 14)
        b.icon:SetTexture(icon)
        if coords then b.icon:SetTexCoord(unpack(coords)) else b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        local fs = b:GetFontString()
        local w = fs and fs:GetStringWidth() or 40
        b:SetWidth(math.max(b:GetWidth(), w + 34))
        b.icon:SetPoint("LEFT", b, "LEFT", 8, 0)
        if fs then fs:ClearAllPoints(); fs:SetPoint("LEFT", b.icon, "RIGHT", 5, 0) end
    end
    return b
end
-- WatchX's own icons for its own symbols – KOS, a bounty, killed, GAMER #1, a guild, a friend, you, a note, avoid, kills,
-- a killing blow, stealth – drawn like the store page's images (Media/Icons); or the game's (Settings > Enemies list).
-- Spell and class icons are always the game's. ns.IC[name] is a spec { texture, l, r, t, b }, changed in place.
local IC_PATH = "Interface\\AddOns\\WatchX\\Media\\Icons\\"
local GAME_IC = {
    skull = { "Interface\\TargetingFrame\\UI-RaidTargetingIcons", 0.75, 1, 0.25, 0.5 },
    coin = { "Interface\\Icons\\INV_Misc_Coin_02" }, bone = { "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" },
    crown = { "Interface\\Icons\\INV_Crown_01" }, tabard = { "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
    friend = { "Interface\\Icons\\Spell_Holy_PrayerOfHealing02" }, head = { "Interface\\Icons\\INV_Misc_Head_Human_01" },
    note = { "Interface\\Icons\\INV_Misc_Note_01" }, pass = { "Interface\\Buttons\\UI-GroupLoot-Pass-Up", 0, 1, 0, 1 },
    swords = { "Interface\\Icons\\INV_Sword_04" }, kb = { "Interface\\Icons\\Ability_Rogue_Eviscerate" },
    stealth = { "Interface\\Icons\\Ability_Stealth" },
    banner = { "Interface\\Icons\\INV_BannerPVP_02" }, gear = { "Interface\\Icons\\INV_Misc_Gear_01" },
}
ns.IC = {}
for k in pairs(GAME_IC) do ns.IC[k] = {} end
function ns.UseIcons()
    local own = not (db() and db().gameIcons)
    for k, spec in pairs(ns.IC) do
        local g = GAME_IC[k]
        if own then spec[1], spec[2], spec[3], spec[4], spec[5] = IC_PATH .. k, 0, 1, 0, 1
        else spec[1], spec[2], spec[3], spec[4], spec[5] = g[1], g[2], g[3], g[4], g[5] end
    end
end
ns.UseIcons()
-- What the Enemies list's title shows between its name and the count: "buttons" (the PvP planner, the Killboard,
-- your page, the settings), "stats" (ping and fps) or "none". (Ping and fps switched off before there was a choice: none.)
function ns.NearbyTitleMode()
    local d = db()
    local v = d and d.nearbyTitle
    if v == "buttons" or v == "stats" or v == "none" then return v end
    if d and d.nearbyStats == false then return "none" end
    return "buttons"
end
-- The buttons in the Enemies list's title: up to four of your choice (right-click one, or Settings > Enemies list,
-- where you also say how many), and the settings, always there at the line's right end. line: its line icon in the
-- look (Media/UI), in its own colour (col) so each is told at a glance, the settings in grey; with the game's icons
-- picked, ic: one of WatchX's icons (ns.IC) or tex: the game's.
ns.TITLE_BTNS = {
    { key = "planner", col = { 0.45, 0.68, 1 }, line = "clip", name = "PvP planner", ic = "banner", tip = "Your rank gear, what it costs and the battlegrounds you still need (/wx plan)",
      run = function() if ns.TogglePlanner then ns.TogglePlanner() end end },
    { key = "standings", col = { 1, 0.82, 0.25 }, line = "crown", name = "Killboard", ic = "crown", tip = "You, your guild and your friends, ranked by KOS kills (/wx standings)",
      run = function() ns.ShowHistory("standings") end },
    { key = "me", col = { 0.4, 0.85, 0.95 }, line = "user", name = "Me", ic = "head", tip = "Your own kills, deaths and bounties (/wx me)", run = function() ns.ShowHistory("me") end },
    { key = "all", col = { 0.78, 0.82, 0.95 }, line = "users", name = "All players", ic = "swords", tip = "Everyone you've met, newest first", run = function() ns.ShowHistory("all") end },
    { key = "kos", col = { 1, 0.38, 0.38 }, line = "skull", name = "KOS", ic = "skull", tip = "Your kill-on-sight list", run = function() ns.ShowHistory("kos") end },
    { key = "guilds", col = { 0.45, 0.85, 0.45 }, line = "flag", name = "Guilds", ic = "tabard", tip = "Every guild you've met, KOS guilds first", run = function() ns.ShowHistory("guilds") end },
    { key = "wanted", col = { 1, 0.78, 0.2 }, line = "coins", name = "Wanted", ic = "coin", tip = "Every bounty, how much it is and who posted it", run = function() ns.ShowHistory("wanted") end },
    { key = "bounty", col = { 1, 0.6, 0.22 }, line = "coins", name = "Post a bounty", tex = "Interface\\Icons\\INV_Misc_Coin_01", tip = "Put gold on a player's head, your target or a name you type",
      run = function() if ns.ShowBounty then ns.ShowBounty() end end },
    { key = "notes", col = { 1, 0.9, 0.55 }, line = "pen", name = "Notes", ic = "note", tip = "The players you wrote a note on", run = function() ns.ShowHistory("notes") end },
    { key = "avoid", col = { 1, 0.48, 0.28 }, line = "ban", name = "Avoid list", ic = "pass", tip = "Players on your side you don't want to group with", run = function() ns.ShowHistory("avoid") end },
    { key = "good", col = { 0.4, 0.9, 0.55 }, line = "heart", name = "Good list", ic = "friend", tip = "Players on your side you'd gladly play with again (/wx good)", run = function() ns.ShowHistory("good") end },
    { key = "death", col = { 0.95, 0.45, 0.55 }, line = "target", name = "Your last death", ic = "bone", tip = "Who hit you and how much each dealt, in the chat (/wx death)",
      run = function() if SlashCmdList and SlashCmdList.WATCHX then SlashCmdList.WATCHX("death") end end },
    { key = "online", col = { 0.35, 0.85, 0.8 }, line = "map", name = "Who's online", ic = "friend", tip = "Your guild and friends who use WatchX and where they are, in the chat (/wx online)",
      run = function() if ns.GuildMap and ns.GuildMap.Who then ns.GuildMap.Who.Command() end end },
    { key = "sell", col = { 0.75, 0.55, 1 }, line = "portal", name = "Sell portals", tex = "Interface\\Icons\\Spell_Arcane_PortalIronForge",
      tip = "Start or stop selling portals. WatchX finds who asks in chat and whispers your price (/wx sell)",
      show = function() local _, c = UnitClass("player"); return c == "MAGE" end,
      now = function() return "Now: " .. ((ns.Sell and ns.Sell.on) and "|cff40ff40selling|r" or "off") end,
      run = function() if ns.SellToggle then ns.SellToggle() end end },
    { key = "unlock", col = { 0.6, 0.82, 1 }, line = "unlock", name = "Unlock bars", tex = "Interface\\Icons\\INV_Misc_Key_03", tip = "Drag WatchX's bars where you want them. Click again to lock them",
      run = function() if ns.ToggleUnlock then ns.ToggleUnlock() end end },
    { key = "journal", col = { 0.9, 0.7, 0.45 }, line = "book", name = "Journal", tex = "Interface\\Icons\\INV_Misc_Book_11", tip = "Your dungeon runs, battlegrounds, gold in and out, and trades (/wx journal)",
      run = function() if ns.Journal then ns.Journal.Toggle() end end },
    { key = "whispers", col = { 1, 0.55, 0.8 }, line = "msg", name = "Chat", tex = "Interface\\Icons\\INV_Letter_15", tip = "Your whispers, guild chat and friends in one window (/wx w)",
      run = function() if ns.Whispers then ns.Whispers.Toggle() end end },
    { key = "setup", col = { 0.45, 0.9, 0.75 }, line = "compass", name = "Setup guide", tex = "Interface\\Icons\\INV_Misc_Book_09", tip = "A page for each part of WatchX, with ticks to turn them on (/wx setup)",
      run = function() if ns.ShowWizard then ns.ShowWizard() end end },
}
ns.TITLE_SETTINGS = { key = "settings", line = "gear", name = "Settings", ic = "gear", tip = "WatchX's settings (/wx)", run = function() ns.ToggleSettings() end }
ns.TITLE_SLOTS = 4
function ns.TitleBtnSpec(k)
    if k == "settings" then return ns.TITLE_SETTINGS end
    for _, e in ipairs(ns.TITLE_BTNS) do if e.key == k then return e end end
end
-- how many of them show: 0 to 4 (the ones after that are kept, for when you want more again)
function ns.TitleCount()
    local n = tonumber(db() and db().titleCount)
    return n and math.max(0, math.min(ns.TITLE_SLOTS, math.floor(n))) or ns.TITLE_SLOTS
end
-- the ones shown: the places past how many you want are empty
function ns.TitleBtns()
    local t, n = ns.TitlePicks(), ns.TitleCount()
    for i = n + 1, ns.TITLE_SLOTS do t[i] = "none" end
    return t
end
-- the four chosen (each a key, or "none"): the planner, the Killboard and your page unless you picked others
function ns.TitlePicks()
    local t, d = {}, db()
    local mine = d and type(d.titleBtns) == "table" and d.titleBtns
    for i = 1, ns.TITLE_SLOTS do
        local k = mine and mine[i]
        local e = type(k) == "string" and ns.TitleBtnSpec(k)
        if mine then t[i] = (e and not (e.show and not e.show()) and k) or "none"   -- (one for another class: none here)
        else t[i] = ({ "planner", "standings", "me" })[i] or "none" end
    end
    return t
end
function ns.SetTitleBtn(slot, k)
    if not db() or slot < 1 or slot > ns.TITLE_SLOTS then return end
    local t = ns.TitlePicks()
    -- (what's saved, not what this class shows: a pick that is another class's – Sell portals – stays for that class)
    local mine = type(db().titleBtns) == "table" and db().titleBtns
    for i = 1, ns.TITLE_SLOTS do
        local raw = mine and mine[i]
        if type(raw) == "string" and ns.TitleBtnSpec(raw) then t[i] = raw end
    end
    t[slot] = (k ~= "settings" and ns.TitleBtnSpec(k)) and k or "none"
    db().titleBtns = t
    if ns.NearbyTitleMode() ~= "buttons" and t[slot] ~= "none" then db().nearbyTitle = "buttons" end   -- (picked one: shown)
    if ns.TitleBtnsChanged then ns.TitleBtnsChanged() end
    if ns.RefreshPvPOptions then ns.RefreshPvPOptions() end
end
-- the line icons (in the look), unless the game's icons are picked
function ns.TitleLineIcons() return not (db() and db().gameIcons) end
-- an icon in a line of text, for a button's spec
function ns.TitleBtnColor(e) return (e and e.col) or ns.C.muted end
function ns.TitleBtnIcon(e, size)
    if not e then return "" end
    if e.line and ns.TitleLineIcons() then
        local m = ns.TitleBtnColor(e)
        return ("|T%si_%s:%d:%d:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(ns.UIM, e.line, size or 14, size or 14, m[1] * 255, m[2] * 255, m[3] * 255)
    end
    if e.ic then return ns.IT(e.ic, size) end
    return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t"):format(e.tex, size or 14, size or 14)
end
function ns.TitleBtnPaint(tex, e)
    if not e then tex:SetTexture(nil) return end
    if e.line and ns.TitleLineIcons() then
        local m = ns.TitleBtnColor(e)
        tex:SetTexture(ns.UIM .. "i_" .. e.line); tex:SetTexCoord(0, 1, 0, 1); tex:SetVertexColor(m[1], m[2], m[3], 1)
        tex.wxLine, tex.wxCol = true, e.col
        return
    end
    tex.wxLine = nil
    tex:SetVertexColor(1, 1, 1, 1)
    if e.ic then ns.SetIC(tex, ns.IC[e.ic]) else tex:SetTexture(e.tex); tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
end
-- a line icon lit under the mouse (its colour lighter, the grey one in the text's colour), as it was again after
function ns.TitleBtnLit(tex, on)
    if not (tex and tex.wxLine) then return end
    local c = tex.wxCol
    if not c then c = on and ns.C.text or ns.C.muted; tex:SetVertexColor(c[1], c[2], c[3], 1) return end
    local k = on and 0.45 or 0
    tex:SetVertexColor(c[1] + (1 - c[1]) * k, c[2] + (1 - c[2]) * k, c[3] + (1 - c[3]) * k, 1)
end
-- what to put in one place: each button once (one already in another place: they swap), or nothing
function ns.TitleBtnMenu(anchor, slot)
    local cur = ns.TitlePicks()
    local items = {}
    for _, e in ipairs(ns.TITLE_BTNS) do
      if not e.show or e.show() then   -- (Sell portals: mages)
        local at
        for i, k in ipairs(cur) do if k == e.key then at = i end end   -- (a place not shown now as well: never the same one twice)
        local text = ns.TitleBtnIcon(e, 14) .. "  " .. (at == slot and (ns.AccentCode() .. e.name .. "|r") or e.name)
            .. (at and at ~= slot and "  |cffa0a0a0(swaps)|r" or "")
        items[#items + 1] = { text, function()
            if at and at ~= slot then ns.SetTitleBtn(at, cur[slot]) end
            ns.SetTitleBtn(slot, e.key)
        end }
      end
    end
    items[#items + 1] = { head = true, "" }
    items[#items + 1] = { (cur[slot] == "none" and (ns.AccentCode() .. "Nothing here|r") or "Nothing here"), function() ns.SetTitleBtn(slot, "none") end }
    ns.ShowMenu(anchor, "Title button " .. slot .. "  ·  Settings stays on the right", items)
end
-- one on a texture; one in a line of text
function ns.SetIC(tex, spec)
    tex:SetTexture(spec[1])
    if spec[2] then tex:SetTexCoord(spec[2], spec[3], spec[4], spec[5]) else tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
end
function ns.IT(k, size)
    local s = ns.IC[k]
    size = size or 13
    if not s[2] then return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t"):format(s[1], size, size) end
    if s[2] == 0 and s[3] == 1 and s[4] == 0 and s[5] == 1 then return ("|T%s:%d:%d|t"):format(s[1], size, size) end
    return ("|T%s:%d:%d:0:0:256:256:%d:%d:%d:%d|t"):format(s[1], size, size, s[2] * 256, s[3] * 256, s[4] * 256, s[5] * 256)
end

-- A tab (a WatchX button): the one that's on tinted with the accent, its name in text; the others in muted
function ns.TabState(b, on)
    local C = ns.C
    if not b.wxTabSel then
        b.wxTabSel = ns.RoundBox(b, 6, "BORDER")
        b.wxTabSel:Edge(C.accent[1], C.accent[2], C.accent[3], 0.55)
    end
    b.wxTabSel:Fill(C.accent[1], C.accent[2], C.accent[3], 0.13)
    b.wxTabSel:SetShown(on and true or false)
    b:SetAlpha(1)
    -- (by its font: a colour set on the text is undone by the button the next time the mouse leaves it)
    if b.SetNormalFontObject and b.GetNormalFontObject then
        local cur = b:GetNormalFontObject()
        local small = cur == ns.FontObj("GameFontHighlightSmall") or cur == ns.FontObj("GameFontDisableSmall")
        b:SetNormalFontObject(ns.FontObj(on and (small and "GameFontHighlightSmall" or "GameFontHighlight")
            or (small and "GameFontDisableSmall" or "GameFontDisable")))
    end
    if b.icon then b.icon:SetAlpha(on and 1 or 0.6) end
end

-- A red edge on a child frame (the alert bar is a secure button: nothing is added to the button itself).
local function RedEdge(f)
    local e = CreateFrame("Frame", nil, f)
    e:SetAllPoints()
    e:EnableMouse(false)
    ns.RoundBox(e, 7):Edge(1, 0.35, 0.35, 1)
    return e
end

-- A line of text bound on both sides, so nothing runs out of its field.
-- A button's label stays inside the button: one wider than the button drops to the small font.
local function SetButtonText(button, text)
    button:SetNormalFontObject(ns.FontObj("GameFontHighlight"))
    button:SetHighlightFontObject(ns.FontObj("GameFontHighlight"))
    button:SetDisabledFontObject(ns.FontObj("GameFontDisable"))
    button.wxBtnFont = true
    button:SetText(text)
    local fs = button:GetFontString()
    if fs then fs.wxFont = true end
    if fs and (fs:GetStringWidth() or 0) > button:GetWidth() - 14 then
        button:SetNormalFontObject(ns.FontObj("GameFontHighlightSmall"))
        button:SetHighlightFontObject(ns.FontObj("GameFontHighlightSmall"))
        button:SetDisabledFontObject(ns.FontObj("GameFontDisableSmall"))
    end
end

-- WatchX's own buttons: dark and flat with a thin gold edge and gold text – the look of the Enemies list
-- (not Blizzard's red ones). Lit up under the mouse; grey text when switched off.
function ns.StyleButton(b)
    ns.Panel(b, 6, ns.C.btn, ns.C.btnEdge, 1)
    local hl = ns.RoundBox(b, 6, "HIGHLIGHT")
    hl:Fill(1, 1, 1, 0.06)
    if b.SetPushedTextOffset then b:SetPushedTextOffset(0, -1) end
    return b
end
-- A choice of several (a drop-down): a dark field with what's chosen – white, on the left – and the game's own
-- drop-down arrow on the right; a click lists them all, the one in use ticked (ns.ShowMenu). Every list button in
-- WatchX looks like this, so a choice never looks like a button that does something.
function ns.DropLook(b)
    if b.dropArt then return b end
    b.dropArt = true
    local C = ns.C
    if b.SetBackdropColor then
        b:SetBackdropColor(C.field[1], C.field[2], C.field[3], 1)
        b:SetBackdropBorderColor(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
    end
    local a = ns.Icon(b, "chevron", 14, C.muted, "OVERLAY")
    a:SetPoint("RIGHT", b, "RIGHT", -7, 0)
    b.arrow = a
    return b
end
-- what's chosen, in the field (too long: the small font, then cut with "…")
function ns.DropText(b, text)
    ns.DropLook(b)
    b:SetNormalFontObject(ns.FontObj("GameFontHighlight"))
    b:SetHighlightFontObject(ns.FontObj("GameFontHighlight"))
    b:SetDisabledFontObject(ns.FontObj("GameFontDisable"))
    b.wxBtnFont = true
    b:SetText(text)
    local fs = b:GetFontString()
    if not fs then return end
    fs.wxFont = true
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", b, "LEFT", 10, 0)
    fs:SetPoint("RIGHT", b.arrow, "LEFT", -4, 0)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    if (fs:GetStringWidth() or 0) > (b:GetWidth() or 0) - (b.arrow:GetWidth() or 20) - 16 then
        b:SetNormalFontObject(ns.FontObj("GameFontHighlightSmall"))
        b:SetHighlightFontObject(ns.FontObj("GameFontHighlightSmall"))
        b:SetDisabledFontObject(ns.FontObj("GameFontDisableSmall"))
    end
end
local function Button(parent, text, w, h, onClick)
    local b = ns.StyleButton(CreateFrame("Button", nil, parent))
    b:SetSize(w, h or 24)
    SetButtonText(b, text)
    b:SetScript("OnClick", onClick)
    return b
end

-- The small buttons: the same look (the name stays for the old call sites).
local function FlatButton(parent, text, w, h, onClick)
    return Button(parent, text, w, h or 22, onClick)
end

-- A check box in the same look: a small dark box with a gold edge and Blizzard's gold tick. The frame (what you
-- click) is as big as the caller makes it; the box stays 16 px in its middle.
function ns.CheckBox(parent)
    local cb = CreateFrame("CheckButton", nil, parent)
    cb:SetSize(24, 24)
    local C = ns.C
    local holder = CreateFrame("Frame", nil, cb)
    holder:SetSize(16, 16)
    holder:SetPoint("CENTER", cb, "CENTER", 0, 0)
    local box = ns.RoundBox(holder, 4, "BACKGROUND")
    -- the tick and the light under the mouse on the box's own frame (a child, drawn over the check button: on the
    -- button they'd be under the box)
    local tick = ns.Icon(holder, "check", 13, C.win, "OVERLAY")
    tick:SetPoint("CENTER", holder, "CENTER", 0, 0)
    cb.box, cb.tick = box, tick
    local hl = ns.RoundBox(holder, 4, "ARTWORK")
    hl:Fill(1, 1, 1, 0.1)
    hl:SetShown(false)
    local function Lit() hl:SetShown(true) end
    local function Unlit() hl:SetShown(false) end
    cb:HookScript("OnEnter", Lit)
    cb:HookScript("OnLeave", Unlit)
    local setScript = cb.SetScript
    function cb:SetScript(k, fn)   -- (a caller's own OnEnter / OnLeave: the light kept with it)
        setScript(self, k, fn)
        if k == "OnEnter" then self:HookScript(k, Lit) elseif k == "OnLeave" then self:HookScript(k, Unlit) end
    end
    local function Paint(self)
        local on, A = self:GetChecked() and true or false, C.accent
        if on then box:Fill(A[1], A[2], A[3], 1); box:Edge(A[1], A[2], A[3], 1)
        else box:Fill(C.field[1], C.field[2], C.field[3], 1); box:Edge(0.33, 0.33, 0.33, 1) end
        tick:SetShown(on)
        holder:SetAlpha(self:IsEnabled() and 1 or 0.45)
    end
    local setChecked, enable, disable = cb.SetChecked, cb.Enable, cb.Disable
    function cb:SetChecked(v) setChecked(self, v); Paint(self) end
    function cb:Enable() enable(self); Paint(self) end
    function cb:Disable() disable(self); Paint(self) end
    cb:HookScript("PostClick", Paint)
    Paint(cb)
    return cb
end

-- An on/off switch for a whole part (a module): a small button, green ON / red OFF – easier to read at a glance than a
-- tick. The same calls as a check box (SetChecked / GetChecked); a click flips it, then onToggle(self) runs.
function ns.OnOff(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(36, 20)
    local C = ns.C
    b.track = ns.RoundBox(b, 10, "BACKGROUND")
    b.knob = b:CreateTexture(nil, "ARTWORK")
    b.knob:SetTexture(ns.UIM .. "circle")
    b.knob:SetSize(14, 14)
    local hl = ns.RoundBox(b, 10, "HIGHLIGHT")
    hl:Fill(1, 1, 1, 0.08)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")   -- (kept for the old call sites: not shown)
    b.text:Hide()
    function b:SetChecked(on)
        self.on = on and true or false
        ns.PaintSwitch(self, self.on, true)
        self.text:SetText(self.on and "ON" or "OFF")
    end
    function b:GetChecked() return self.on end
    b:SetScript("OnClick", function(self)
        self:SetChecked(not self.on)
        if self.onToggle then self.onToggle(self) end
    end)
    b:SetChecked(false)
    return b
end

-- The same switch for a setting: a check box underneath (clicks, SetChecked and GetChecked as one), drawn green ON / red
-- OFF – so every page's own code works on it unchanged.
-- a switch's look: a pill in the accent with a dark knob on the right (on), grey with a grey knob on the left (off)
function ns.PaintSwitch(b, on, enabled)
    local C, A = ns.C, ns.C.accent
    if on then b.track:Fill(A[1], A[2], A[3], 1) else b.track:Fill(C.off[1], C.off[2], C.off[3], 1) end
    b.knob:ClearAllPoints()
    if on then
        b.knob:SetPoint("RIGHT", b, "RIGHT", -3, 0)
        b.knob:SetVertexColor(C.win[1], C.win[2], C.win[3], 1)
    else
        b.knob:SetPoint("LEFT", b, "LEFT", 3, 0)
        b.knob:SetVertexColor(C.knobOff[1], C.knobOff[2], C.knobOff[3], 1)
    end
    b:SetAlpha(enabled == false and 0.4 or 1)
end
function ns.Switch(parent)
    local b = CreateFrame("CheckButton", nil, parent)
    b:SetSize(36, 20)
    local C = ns.C
    b.track = ns.RoundBox(b, 10, "BACKGROUND")
    b.knob = b:CreateTexture(nil, "ARTWORK")
    b.knob:SetTexture(ns.UIM .. "circle")
    b.knob:SetSize(14, 14)
    local hl = ns.RoundBox(b, 10, "HIGHLIGHT")
    hl:Fill(1, 1, 1, 0.08)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")   -- (kept for the old call sites: not shown)
    b.label:Hide()
    local function Paint(self)
        ns.PaintSwitch(self, self:GetChecked() and true or false, self:IsEnabled())
        self.label:SetText(self:GetChecked() and "ON" or "OFF")
    end
    local setChecked, enable, disable = b.SetChecked, b.Enable, b.Disable
    function b:SetChecked(v) setChecked(self, v); Paint(self) end
    function b:Enable() enable(self); Paint(self) end
    function b:Disable() disable(self); Paint(self) end
    b:SetScript("PostClick", function(self)   -- (a click: after the page's own OnClick – and the dots in the page list)
        Paint(self)
        if ns.PaintNav then ns.PaintNav() end
    end)
    Paint(b)
    return b
end
-- A setting's row: the switch, its name beside it, what it does under it – on two lines when it's long (never past
-- the page's edge: 544 wide when the page doesn't say). textW: the text narrower than that (a button between it and
-- the switch). Returns the switch, the name and how tall the row is.
function ns.SwitchRow(parent, x, y, label, hint, width, textW)
    width = width or 544   -- (the switch then ends where a page's cards do, 20 in from their edge)
    local cb = ns.Switch(parent)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x + width + 16, y - 4)   -- (on the right, where the row ends)
    local name = parent:CreateFontString(nil, "OVERLAY")
    name:SetFontObject(ns.FontObj("GameFontHighlight"))
    name.wxFont = true
    name:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 4, y - 3)
    name:SetWidth(textW or width); name:SetJustifyH("LEFT"); name:SetWordWrap(false)
    name:SetText(label)
    if hint and hint ~= "" then
        local h = parent:CreateFontString(nil, "OVERLAY")
        h:SetFontObject(ns.FontObj("GameFontDisableSmall"))
        h.wxFont = true
        h:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
        h:SetWidth(textW or width); h:SetJustifyH("LEFT"); h:SetWordWrap(true)
        if h.SetMaxLines then h:SetMaxLines(2) end
        h:SetText(hint)
        name.hint = h
        cb.nameFS = name
        local two = (tonumber(h:GetStringHeight()) or 0) > 16   -- (a second line: the row that much taller)
        return cb, name, two and 52 or 40
    end
    cb.nameFS = name
    return cb, name, 30
end
-- A setting's row with a control of its own (a drop-down, a stepper, a button): its name and what it does on the
-- left, the control on the right, ending where a switch does. Returns the x the control's right edge goes at (from
-- the parent's left), the name, how tall the row is and the y for the control's top (a 26 tall one: then it's
-- level with the name and what's under it).
function ns.CtrlRow(parent, x, y, label, hint, ctrlW, width)
    width = width or 544
    local right = x + width + 52
    local room = math.max(120, width + 36 - (ctrlW or 130) - 20)   -- (the text stops 20 short of the control)
    local name = parent:CreateFontString(nil, "OVERLAY")
    name:SetFontObject(ns.FontObj("GameFontHighlight"))
    name.wxFont = true
    name:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 4, y - (hint and hint ~= "" and 1 or 8))
    name:SetWidth(room); name:SetJustifyH("LEFT"); name:SetWordWrap(false)
    name:SetText(label or "")
    if hint and hint ~= "" then
        local h = parent:CreateFontString(nil, "OVERLAY")
        h:SetFontObject(ns.FontObj("GameFontDisableSmall"))
        h.wxFont = true
        h:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
        h:SetWidth(room); h:SetJustifyH("LEFT"); h:SetWordWrap(true)
        if h.SetMaxLines then h:SetMaxLines(2) end
        h:SetText(hint)
        name.hint = h
        local two = (tonumber(h:GetStringHeight()) or 0) > 16
        return right, name, two and 52 or 40, y - (two and 11 or 5)
    end
    return right, name, 34, y - 3
end
-- A number to step: a dark field, − on the left, + on the right, the value between. onStep(-1 or 1) on a click.
-- (The buttons' own texts are "-" and "+" – out of sight: the icons show – so a test or a macro finds them.)
function ns.Stepper(parent, onStep, w)
    local C = ns.C
    local f = CreateFrame("Frame", nil, parent)
    f:SetSize(w or 108, 26)
    local box = ns.RoundBox(f, 6)
    box:Fill(C.field[1], C.field[2], C.field[3], 1)
    box:Edge(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
    local function side(text, icon, point, d)
        local b = CreateFrame("Button", nil, f)
        b:SetSize(28, 26)
        b:SetPoint(point, f, point, 0, 0)
        b:SetNormalFontObject(ns.FontObj("GameFontHighlight"))
        b.wxBtnFont = true
        b:SetText(text)
        local fs = b:GetFontString()
        if fs then fs:SetAlpha(0); fs.wxFont = true end
        local i = ns.Icon(b, icon, 12, C.muted, "OVERLAY")
        i:SetPoint("CENTER", b, "CENTER", 0, 0)
        local hl = ns.RoundBox(b, 6, "HIGHLIGHT")
        hl:Fill(1, 1, 1, 0.06)
        b:SetScript("OnClick", function() onStep(d) end)
        b.icon = i
        return b
    end
    f.minus = side("-", "minus", "LEFT", -1)
    f.plus = side("+", "plus", "RIGHT", 1)
    f.val = f:CreateFontString(nil, "OVERLAY")
    f.val:SetFontObject(ns.FontObj("GameFontHighlight"))
    f.val.wxFont = true
    f.val:SetPoint("LEFT", f.minus, "RIGHT", 0, 0)
    f.val:SetPoint("RIGHT", f.plus, "LEFT", 0, 0)
    f.val:SetJustifyH("CENTER")
    return f
end
-- A colour to click (the game's colour picker): a small rounded chip. b:Paint(r, g, b) shows the colour.
function ns.Swatch(parent, w, h)
    local C = ns.C
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 26, h or w or 26)
    local edge = ns.RoundBox(b, 6)
    edge:Fill(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
    local inner = CreateFrame("Frame", nil, b)
    inner:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
    inner:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
    local fill = ns.RoundBox(inner, 4, "ARTWORK")
    local hl = ns.RoundBox(b, 6, "HIGHLIGHT")
    hl:Fill(1, 1, 1, 0.12)
    function b:Paint(r, g, bl) fill:Fill(r, g, bl, 1) end
    return b
end

-- A box around a group of settings on a page: a slightly lighter field with a faint gold edge and its heading at
-- the top. Drawn on the page itself (textures only, under everything). card:Close(y) sets where it ends.
function ns.Card(o, x, y, w, title)
    local C = ns.C
    local c = { top = y }
    c.frame = CreateFrame("Frame", nil, o)
    c.frame:SetPoint("TOPLEFT", o, "TOPLEFT", x, y)
    c.frame:SetWidth(w)
    c.frame:SetHeight(20)
    c.frame:SetFrameLevel(math.max(0, (o:GetFrameLevel() or 1) - 1))
    c.box = ns.RoundBox(c.frame, 8)
    c.box:Fill(C.card[1], C.card[2], C.card[3], 1)
    c.box:Edge(C.line[1], C.line[2], C.line[3], 1)
    c.bg = c.frame
    if title then
        c.title = o:CreateFontString(nil, "OVERLAY")
        ns.Font(c.title, "semibold", 11)
        c.title.wxFont = true
        c.title:SetPoint("TOPLEFT", o, "TOPLEFT", x + 12, y - 10)
        c.title:SetText(title)
        c.title:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    end
    function c:Close(bottom) self.frame:SetHeight(math.max(20, self.top - bottom + 6)) end
    return c
end

-- A section's title on a settings page – the same on every page: the title font in gold, a thin line under it.
-- (Hidden or shown, its line goes with it.)
-- (each heading put on its page: the page's cards are drawn from them as it's shown – ns.PageCards)
function ns.SectionHead(page, x, y, text, w)
    local h = page:CreateFontString(nil, "OVERLAY")
    ns.Font(h, "semibold", 11)
    h.wxFont = true
    h:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    if x then h:SetPoint("TOPLEFT", page, "TOPLEFT", x, y) end
    if text then h:SetText(text) end
    local line = page:CreateTexture(nil, "ARTWORK")   -- (kept for the old call sites: the card does its work)
    line:SetHeight(1)
    line:SetWidth(w or 600)
    line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -3)
    line:Hide()
    h.line, h.cardW = line, w or 600
    page.wxHeads = page.wxHeads or {}
    page.wxHeads[#page.wxHeads + 1] = h
    local show, hide, setShown = h.Show, h.Hide, h.SetShown
    function h:Show() show(self); if self.card then self.card:Show() end end
    function h:Hide() hide(self); if self.card then self.card:Hide() end end
    function h:SetShown(v) setShown(self, v); if self.card then self.card:SetShown(v and true or false) end end
    return h
end
-- Lines of help on a page or a card, each its own text: one that starts with a dot wraps in under its own words, not
-- back under the dot, the others as they are, "" a small gap. In our font from the start, so measured as they show.
-- The old gold words in the look's accent, the greys in muted. Again on the same box (the first return): its texts
-- reused, the ones not needed hidden. Returns the box and how tall the lines are.
function ns.HelpLines(box, parent, x, y, w, lines, fontName)
    box = box or { fs = {}, dots = {} }
    local font, m = ns.FontObj(fontName or "GameFontHighlight"), ns.C.muted
    for i = 1, #box.fs do box.fs[i]:Hide(); box.dots[i]:Hide() end
    local top, n = y, 0
    for _, l in ipairs(lines or {}) do
        l = tostring(l or "")
        if l == "" then
            y = y - 6
        else
            n = n + 1
            local fs, dot = box.fs[n], box.dots[n]
            if not fs then
                fs = parent:CreateFontString(nil, "OVERLAY")
                fs:SetFontObject(font); fs.wxFont = true
                fs:SetJustifyH("LEFT"); fs:SetWordWrap(true); fs:SetSpacing(3)
                dot = parent:CreateFontString(nil, "OVERLAY")
                dot:SetFontObject(font); dot.wxFont = true
                dot:SetText("•"); dot:SetTextColor(m[1], m[2], m[3])
                box.fs[n], box.dots[n] = fs, dot
            end
            l = l:gsub("|cffffd100", ns.AccentCode()):gsub("|cffaaaaaa", "|cffa0a0a0"):gsub("|cff808080", "|cffa0a0a0")
            local body = l:match("^|c%x%x%x%x%x%x%x%x•|r%s*(.*)$") or l:match("^•%s*(.*)$")
            fs:ClearAllPoints(); dot:ClearAllPoints()
            if body then
                dot:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
                dot:Show()
                fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 14, y)
                fs:SetWidth(w - 14)
                fs:SetText(body)
            else
                fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
                fs:SetWidth(w)
                fs:SetText(l)
            end
            fs:Show()
            y = y - (tonumber(fs:GetStringHeight()) or 14) - 5
        end
    end
    box.h = top - y
    return box, box.h
end
-- A page's cards: one under each heading's settings, from just under it down to the next heading shown (the last:
-- the page's end). Read from where the headings are now, each time the page is shown – a page that moves its rows
-- (one class's, a list that grows) gets its cards moved with them.
function ns.PageCards(page)
    local heads = page and page.wxHeads
    if not heads then return end
    local C, list = ns.C, {}
    for _, h in ipairs(heads) do
        local p, rel, _, x, y = h:GetPoint(1)
        if p == "TOPLEFT" and rel == page and h:IsShown() and tonumber(y) then list[#list + 1] = { h = h, x = x, y = y } end
    end
    table.sort(list, function(a, b) return a.y > b.y end)
    local endY = -((tonumber(page.contentH) or page:GetHeight() or 600) - 8)
    for i, e in ipairs(list) do
        local h = e.h
        if not h.card then
            h.card = CreateFrame("Frame", nil, page)
            h.card:SetFrameLevel(math.max(0, (page:GetFrameLevel() or 1) - 1))
            local box = ns.RoundBox(h.card, 10)
            box:Fill(C.card[1], C.card[2], C.card[3], 1)
            box:Edge(C.line[1], C.line[2], C.line[3], 1)
        end
        local top, nxt = e.y - 17, list[i + 1]
        local bottom = nxt and (nxt.y + 10) or endY
        h.card:ClearAllPoints()
        h.card:SetPoint("TOPLEFT", page, "TOPLEFT", e.x - 12, top)
        h.card:SetSize((h.cardW or 600) + 24, math.max(24, top - bottom))
        h.card:Show()
    end
end

-- A line in a drop-down menu: plain text that lights up under the mouse, like Blizzard's menus.
local function MenuRow(parent, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 20)
    local hl = ns.RoundBox(b, 4, "HIGHLIGHT")
    hl:Fill(1, 1, 1, 0.07)
    b:SetNormalFontObject(ns.FontObj("GameFontHighlightSmall"))
    b:SetHighlightFontObject(ns.FontObj("GameFontHighlightSmall"))
    b.wxBtnFont = true
    b:SetText(" ")
    local fs = b:GetFontString()
    if fs then
        fs.wxFont = true
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", b, "LEFT", 8, 0)
        fs:SetPoint("RIGHT", b, "RIGHT", -4, 0)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(false)
    end
    b:SetScript("OnClick", onClick)
    return b
end

-- Is the mouse over this frame? (Forever has no MouseIsOver(); the frame method is always there.)
local function Hovered(f)
    if not (f and f.IsMouseOver and f:IsShown()) then return false end
    local ok, over = pcall(f.IsMouseOver, f)
    return ok and over and true or false
end

local function Tip(owner, title, ...)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title)
    for i = 1, select("#", ...) do
        local line = select(i, ...)
        if line then GameTooltip:AddLine(line, 1, 1, 1, true) end
    end
    GameTooltip:Show()
end

-- The game's colour picker: c = { r, g, b } to start from; set(r, g, b) as you pick (and the old colour on Cancel).
function ns.PickColor(c, set)
    local CP = ColorPickerFrame
    if not CP then return end
    local old = { c[1], c[2], c[3] }
    local function now() local r, g, b = CP:GetColorRGB(); set(r, g, b) end
    local function cancel() set(old[1], old[2], old[3]) end
    if CP.SetupColorPickerAndShow then
        CP:SetupColorPickerAndShow({ r = old[1], g = old[2], b = old[3], hasOpacity = false, swatchFunc = now, cancelFunc = cancel })
    else
        CP.hasOpacity, CP.previousValues = false, { r = old[1], g = old[2], b = old[3] }
        CP.func, CP.cancelFunc = now, cancel
        CP:SetColorRGB(old[1], old[2], old[3])
        CP:Show()
    end
end

-- Where a frame is, kept against the nearest part of the screen, the way the game keeps its own moved windows: the
-- screen in thirds each way, a frame in the right third kept by the right edge, one in the top left corner by that
-- corner, one in the middle by the middle. Its own point (TOPLEFT, TOP …) stays, so it grows the way it did. Another
-- screen or UI scale (the same settings on a laptop) then leaves each frame by its own edge, or by the middle. Before,
-- all were kept by the middle: on a smaller screen the ones near an edge moved in, or off it. Returns the screen's
-- point and the offsets from it, in the frame's own units (the screen's divided by its scale).
function ns.ScreenPoint(frame, p)
    local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
    if not (l and r and t and b) then return nil end
    local sc = frame:GetScale() or 1
    local W, H = UIParent:GetWidth() / sc, UIParent:GetHeight() / sc
    local cx, cy = (l + r) / 2, (t + b) / 2
    local h = cx < W / 3 and "LEFT" or cx > W * 2 / 3 and "RIGHT" or ""
    local v = cy > H * 2 / 3 and "TOP" or cy < H / 3 and "BOTTOM" or ""
    local x = p:find("LEFT") and l or p:find("RIGHT") and r or cx
    local y = p:find("TOP") and t or p:find("BOTTOM") and b or cy
    x = x - (h == "LEFT" and 0 or h == "RIGHT" and W or W / 2)
    y = y - (v == "BOTTOM" and 0 or v == "TOP" and H or H / 2)
    return (v .. h ~= "" and v .. h or "CENTER"), x, y
end
-- (the 5th value: kept this way. One kept by the middle before is moved over once, as it loads.)
local function SavePoint(frame, key)
    local p, rel = frame:GetPoint()
    if not p then return end
    local hung = rel and rel ~= UIParent   -- hangs on another frame: keep where it is now, against the screen
    if hung then p = "TOPLEFT" end
    local to, x, y = ns.ScreenPoint(frame, p)
    if not to then return end
    db()[key] = { p, to, x, y, 1 }
    if not hung and not (InCombatLockdown() and frame.IsProtected and frame:IsProtected()) then
        frame:ClearAllPoints()
        frame:SetPoint(p, UIParent, to, x, y)
    end
end

ns.pointFrames = {}   -- frame -> its saved point's key (the "To the middle" button moves them)
local function LoadPoint(frame, key, default)
    local pt = db()[key] or default
    frame:ClearAllPoints()
    frame:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
    ns.pointFrames[frame] = key
    -- one saved the old way (by the middle, or the bottom left corner before that): by its nearest part from now on
    if db()[key] and pt[5] ~= 1 and C_Timer then
        C_Timer.After(1, function()
            local p, rel = frame:GetPoint()
            if db()[key] == pt and rel == UIParent and not InCombatLockdown() then SavePoint(frame, key) end
        end)
    end
end

-- ---------------------------------------------------------------- popups

-- The look changed: it shows after a reload (the frames are made in it). From the setup guide: it opens again on
-- the same page after.
StaticPopupDialogs["WATCHX_RELOADLOOK"] = {
    text = "WatchX: the new look shows after a reload.\n\nReload now?",
    button1 = "Reload", button2 = "Later",
    OnAccept = function(self, data)
        if data and db() then db().wizardAt = data end
        ReloadUI()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
function ns.SetTheme(name, fromWizardPage)
    if not db() then return end
    name = (ns.THEMES[name or ""] and name ~= ns.ThemeAuto()) and name or nil   -- (the one it takes by itself: none stored)
    if db().theme == name then return end
    local was = ns.ThemeName()
    db().theme = name
    if ns.ThemeName() == was then return end
    local dlg = StaticPopup_Show("WATCHX_RELOADLOOK")
    if dlg then dlg.data = fromWizardPage end
end
-- Start over (Settings > WatchX): reloads after, so every frame is made again in its new place
StaticPopupDialogs["WATCHX_RESETLAYOUT"] = {
    text = "Move every WatchX bar back to its starting place and size?\n\nThe game reloads afterwards.",
    button1 = YES, button2 = NO,
    OnAccept = function() if ns.ResetLayout then ns.ResetLayout() end; ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
StaticPopupDialogs["WATCHX_RESETALL"] = {
    text = "Set all WatchX settings back to default?\n\nYou keep your lists (KOS, enemies, bounties, notes, the Killboard, the rare watch list), your phone setup and your profiles. The game reloads afterwards.",
    button1 = YES, button2 = NO,
    OnAccept = function() if ns.ResetSettings then ns.ResetSettings() end; ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
StaticPopupDialogs["WATCHX_REMOVE"] = {
    text = "Remove %s from WatchX?",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) ns.RemoveCustom(data) end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

local function PopupEditBox(self)
    return self.editBox or self.EditBox or (self.GetEditBox and self:GetEditBox())
end

StaticPopupDialogs["WATCHX_RESPAWN"] = {
    text = "Respawn time for %s in minutes\n(leave empty to let WatchX learn it):",
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true,
    OnShow = function(self, data)
        local eb = PopupEditBox(self)
        local m = ns.MobState(data)
        if eb then eb:SetText(m.manualRespawn and tostring(math.floor(m.manualRespawn / 6 + 0.5) / 10) or ""); eb:SetFocus() end
    end,
    OnAccept = function(self, data)
        local eb = PopupEditBox(self)
        local v = eb and ns.Trim(eb:GetText()):gsub(",", ".") or ""
        ns.SetManualRespawn(data, v)
    end,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        local d = StaticPopupDialogs["WATCHX_RESPAWN"]
        d.OnAccept(parent, parent.data)
        parent:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- Things that can't be undone (or go out to others) ask first.
StaticPopupDialogs["WATCHX_FORGET"] = {
    text = "Forget %s?\nKills, deaths, notes and marks for them are deleted.",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) ns.ForgetEnemy(data); if ns.RefreshHistory then ns.RefreshHistory() end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}
StaticPopupDialogs["WATCHX_TAKEDOWN"] = {
    text = "Take down the bounty on %s?\nIt goes away for your guild and friends too.",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) ns.RemoveWanted(data); if ns.RefreshHistory then ns.RefreshHistory() end end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

StaticPopupDialogs["WATCHX_RESET"] = {
    text = "Forget when each rare was last killed? Every respawn timer starts over.",
    button1 = YES, button2 = NO,
    OnAccept = function() ns.ResetData() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

local function NewProfileAccept(self)
    local eb = PopupEditBox(self)
    local ok, err = ns.NewProfile(eb and eb:GetText() or "")
    if not ok then ns.Print(err) return true end   -- (true: the box stays open with the name to fix)
end
StaticPopupDialogs["WATCHX_NEWPROFILE"] = {
    text = "Name of the new alert profile (e.g. Leveling, Camping, PvP).\nIt starts as a copy of what you watch now:",
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true,
    OnShow = function(self) local eb = PopupEditBox(self); if eb then eb:SetText(""); eb:SetFocus() end end,
    OnAccept = NewProfileAccept,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        if not NewProfileAccept(parent) then parent:Hide() end
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

local function NoteAccept(self, data)
    local eb = PopupEditBox(self)
    if data then ns.SetNote(data, eb and eb:GetText() or "") end
end
StaticPopupDialogs["WATCHX_NOTE"] = {
    text = "Note for %s:",
    button1 = OKAY, button2 = CANCEL,
    hasEditBox = true,
    maxLetters = 120,
    OnShow = function(self, data)
        local eb = PopupEditBox(self)
        local r = data and ns.db.enemies[data]
        if eb then eb:SetText(r and r.note or ""); eb:SetFocus() end
    end,
    OnAccept = NoteAccept,
    EditBoxOnEnterPressed = function(self)
        local parent = self:GetParent()
        NoteAccept(parent, parent.data)
        parent:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

StaticPopupDialogs["WATCHX_DELPROFILE"] = {
    text = "Delete the profile %s?",
    button1 = YES, button2 = NO,
    OnAccept = function(_, data) ns.DeleteProfile(data) end,
    timeout = 0, whileDead = true, hideOnEscape = true,
}

-- ---------------------------------------------------------------- profile menu
-- A small list under the button that opened it: click a profile to switch, or make a new one.
local profileMenu

local function BuildProfileMenu()
    local m = CreateFrame("Frame", "WatchXProfileMenu", UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:SetClampedToScreen(true)
    m:EnableMouse(true)
    m:SetWidth(190)
    Flat(m)
    m.title = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    m.title:SetPoint("TOPLEFT", m, "TOPLEFT", 10, -8)
    m.title:SetText("ALERT PROFILES")
    m.title:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    m.hint = m:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    m.hint:SetPoint("TOPLEFT", m.title, "BOTTOMLEFT", 0, -3)
    m.hint:SetWidth(170)
    m.hint:SetJustifyH("LEFT")
    m.hint:SetText("What you watch and how you're alerted (Alerts & scan). Each character keeps its own.")
    m.rows = {}
    m.new = FlatButton(m, "+ New profile", 170, 20, function()
        m:Hide()
        StaticPopup_Show("WATCHX_NEWPROFILE")
    end)
    m.del = FlatButton(m, "Delete", 170, 20, function()
        m:Hide()
        local cur = db().profile
        if cur then StaticPopup_Show("WATCHX_DELPROFILE", cur, nil, cur) end
    end)
    tinsert(UISpecialFrames, "WatchXProfileMenu")   -- Esc closes it
    ns.MenuAutoClose(m)
    m:Hide()
    return m
end

function ns.ToggleProfileMenu(anchor)
    profileMenu = profileMenu or BuildProfileMenu()
    local m = profileMenu
    if m:IsShown() and m.anchor == anchor then m:Hide() return end
    m.anchor = anchor
    local names, cur = ns.ProfileNames(), db().profile
    local y = -(31 + math.ceil(m.hint:GetStringHeight() or 12))   -- under the hint (two lines at this width)
    for i, name in ipairs(names) do
        local r = m.rows[i]
        if not r then
            r = MenuRow(m, 170, function(self) m:Hide(); ns.SwitchProfile(self.profile) end)
            m.rows[i] = r
        end
        r.profile = name
        r:SetText(name == cur and (ns.AccentCode() .. "> " .. name .. "|r") or name)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
        r:Show()
        y = y - 23
    end
    for i = #names + 1, #m.rows do m.rows[i]:Hide() end
    y = y - 6
    m.new:ClearAllPoints(); m.new:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
    y = y - 23
    m.del:SetText("Delete \"" .. tostring(cur) .. "\"")
    m.del:SetShown(#names > 1)
    m.del:ClearAllPoints(); m.del:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y)
    if #names > 1 then y = y - 23 end
    m:SetHeight(-y + 8)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    m:Show()
end

-- The words on every WatchX bar (health & power, cast bar, swing, shield) in one font, chosen once for all of them,
-- from a list: the game's own fonts (those this client has – some are only looked for), WatchX's own (bundled, SIL
-- Open Font License: Media/Fonts/*-OFL.txt) and the fonts your other addons share (LibSharedMedia – ForeverAuras,
-- Prat …). The normal: the game's bar numbers (Arial Narrow, as on its player frame). The size follows the bar's
-- height; plus: points more for a font that runs small.
ns.FONT_DIR = "Interface\\AddOns\\WatchX\\Media\\Fonts\\"   -- (on ns: the main chunk has no local to spare)
ns.BAR_FONT_LIST = {
    { key = "game",      name = "Game's bars",          file = "Fonts\\ARIALN.TTF",    plus = 2, group = "game" },
    { key = "friz",      name = "WoW text",             file = "Fonts\\FRIZQT__.TTF",  plus = 0, group = "game" },
    { key = "morpheus",  name = "Morpheus",             file = "Fonts\\MORPHEUS.TTF",  plus = 2, group = "game" },
    { key = "skurri",    name = "Skurri",               file = "Fonts\\SKURRI.TTF",    plus = 2, group = "game" },
    { key = "nimrod",    name = "Nimrod",               file = "Fonts\\NIM_____.ttf",  plus = 1, group = "game", probe = true },
    { key = "round",     name = "Rounded",              file = "Fonts\\2002.TTF",      plus = 1, group = "game", probe = true },
    { key = "roundb",    name = "Rounded bold",         file = "Fonts\\2002B.TTF",     plus = 1, group = "game", probe = true },
    { key = "hei",       name = "Hei",                  file = "Fonts\\ARHei.ttf",     plus = 1, group = "game", probe = true },
    { key = "kai",       name = "Kai",                  file = "Fonts\\ARKai_T.ttf",   plus = 2, group = "game", probe = true },
    { key = "kdamage",   name = "Damage numbers",       file = "Fonts\\K_Damage.TTF",  plus = 0, group = "game", probe = true },
    { key = "kpage",     name = "Book pages",           file = "Fonts\\K_Pagetext.TTF", plus = 1, group = "game", probe = true },
    { key = "ptnarrow",  name = "PT Sans Narrow",       file = ns.FONT_DIR .. "PTSansNarrow-Bold.ttf",          plus = 2, group = "watchx" },
    { key = "firacond",  name = "Fira Sans Condensed",  file = ns.FONT_DIR .. "FiraSansCondensed-SemiBold.ttf", plus = 1, group = "watchx" },
    { key = "barlow",    name = "Barlow Condensed",     file = ns.FONT_DIR .. "BarlowCondensed-SemiBold.ttf",   plus = 2, group = "watchx" },
    { key = "saira",     name = "Saira Condensed",      file = ns.FONT_DIR .. "SairaCondensed-SemiBold.ttf",    plus = 2, group = "watchx" },
    { key = "rajdhani",  name = "Rajdhani",             file = ns.FONT_DIR .. "Rajdhani-Bold.ttf",              plus = 2, group = "watchx" },
    { key = "titillium", name = "Titillium",            file = ns.FONT_DIR .. "TitilliumWeb-Bold.ttf",          plus = 1, group = "watchx" },
    { key = "russo",     name = "Russo One",            file = ns.FONT_DIR .. "RussoOne-Regular.ttf",           plus = 0, group = "watchx" },
    { key = "bebas",     name = "Bebas Neue",           file = ns.FONT_DIR .. "BebasNeue-Regular.ttf",          plus = 3, group = "watchx" },
    { key = "cinzel",    name = "Cinzel",               file = ns.FONT_DIR .. "Cinzel-Bold.ttf",                plus = 0, group = "watchx" },
    { key = "inter",     name = "Inter",                file = ns.FONT_DIR .. "Inter-SemiBold.ttf",             plus = 0, group = "watchx" },
}
ns.BAR_FONT_GROUPS = { { "game", "THE GAME'S" }, { "watchx", "WATCHX'S" }, { "lsm", "YOUR OTHER ADDONS'" } }
-- Does this client have it? (only the game's lesser-known ones are looked for – once each, in a fresh font string:
-- a font that isn't there leaves it without one)
function ns.BarFontHas(e)
    if not (e and e.probe) then return e ~= nil end
    ns.fontHave = ns.fontHave or {}
    if ns.fontHave[e.key] == nil then
        local fs = UIParent:CreateFontString(nil, "OVERLAY")
        local ok, set = pcall(fs.SetFont, fs, e.file, 12, "")
        ns.fontHave[e.key] = ok and set ~= false and (set == true or fs:GetFont() ~= nil)
    end
    return ns.fontHave[e.key]
end
-- the fonts your other addons share through LibSharedMedia (not one the list has already)
function ns.BarFontShared()
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if not (LSM and LSM.List and LSM.Fetch) then return {} end
    local ok, names = pcall(LSM.List, LSM, "font")
    if not ok or type(names) ~= "table" then return {} end
    local out, seen = {}, {}
    for _, e in ipairs(ns.BAR_FONT_LIST) do seen[e.file:lower():gsub("/", "\\")] = true end
    for _, n in ipairs(names) do
        local ok2, file = pcall(LSM.Fetch, LSM, "font", n, true)
        local k = type(file) == "string" and file:lower():gsub("/", "\\")
        if ok2 and k and not seen[k] and type(n) == "string" then
            seen[k] = true
            out[#out + 1] = { key = "lsm:" .. n, name = n, file = file, plus = 1, group = "lsm" }
        end
    end
    return out
end
-- every font you can pick now, in the list's order
function ns.BarFontChoices()
    local out = {}
    for _, e in ipairs(ns.BAR_FONT_LIST) do if ns.BarFontHas(e) then out[#out + 1] = e end end
    for _, e in ipairs(ns.BarFontShared()) do out[#out + 1] = e end
    return out
end
-- a font by its key ("lsm:Name": your other addon's – nil when that addon isn't on now)
function ns.BarFontEntry(k)
    if type(k) ~= "string" then return nil end
    for _, e in ipairs(ns.BAR_FONT_LIST) do if e.key == k then return e end end
    if k:sub(1, 4) == "lsm:" then
        local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
        local ok, file = false, nil
        if LSM and LSM.Fetch then ok, file = pcall(LSM.Fetch, LSM, "font", k:sub(5), true) end
        if ok and type(file) == "string" then return { key = k, name = k:sub(5), file = file, plus = 1, group = "lsm" } end
    end
end
function ns.BarFontKey()
    local v = ns.db and ns.db.barFont
    return ns.BarFontEntry(v) and v or "game"
end
function ns.BarFontName(k) local e = ns.BarFontEntry(k or ns.BarFontKey()) return e and e.name or "Game's bars" end
-- the size of the game's font object itself – never read back from the words: once a font is set on them the game
-- keeps it over the object, and each restyle read the last one back and added the points again (it grew each time)
ns.BAR_FONT_SIZES = { GameFontHighlight = 12, GameFontHighlightSmall = 10 }
function ns.BarFontBase(obj)
    local o = type(obj) == "string" and _G[obj] or obj
    if type(o) == "table" and o.GetFont then
        local ok, _, size, flags = pcall(o.GetFont, o)
        if ok and type(size) == "number" and size > 0 then return size, flags end
    end
    return ns.BAR_FONT_SIZES[obj] or 12, ""
end
-- a font's file: the game's bars' own as it is (another addon may have put a font of its own there), WoW text the
-- game's text font
function ns.BarFontFile(e)
    if not e then return nil end
    if e.key == "game" then
        local o = _G.TextStatusBarText
        local f = o and o.GetFont and o:GetFont()
        if type(f) == "string" and f ~= "" then return f end
    elseif e.key == "friz" then
        return STANDARD_TEXT_FONT or e.file
    end
    return e.file
end
-- fs in the bar's font: obj the game's font object for its size (GameFontHighlight / …Small), outlined or not
function ns.BarFont(fs, obj, outline)
    if not (fs and fs.SetFontObject) then return end
    fs:SetFontObject(obj)
    local size, flags = ns.BarFontBase(obj)
    local e = ns.BarFontEntry(ns.BarFontKey())
    local file = ns.BarFontFile(e)
    local fl = outline and "OUTLINE" or (flags or "")
    local ok, set = pcall(fs.SetFont, fs, file, size + (e.plus or 0), fl)
    if not ok or set == false then   -- (a font this client lacks: the game's text font, at the object's size)
        pcall(fs.SetFont, fs, STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, fl)
    end
    if outline and fs.SetShadowOffset then fs:SetShadowOffset(0, 0) end
end
-- after a change: every bar again
function ns.RefreshBarFonts()
    for _, f in ipairs({ ns.Res and ns.Res.Look, ns.CastLook, ns.SwingLook, ns.ShieldLook }) do
        if type(f) == "function" then ns.Safe("bar font", f) end
    end
    for _, f in ipairs(ns.barFontRows or {}) do f() end
    if ns.RefreshFlowPage then ns.RefreshFlowPage() end   -- (the combat text's "Like the bars (…)")
end
function ns.SetBarFont(k)
    local e = ns.BarFontEntry(k)
    if not (ns.db and e and ns.BarFontHas(e)) then return false end
    ns.db.barFont = k
    ns.RefreshBarFonts()
    return true
end
-- The list to pick from, under the Font button: every font written in itself, in groups (the game's, WatchX's,
-- your other addons'), in columns. A click: the bars take it at once (it stays open to try more); a click anywhere
-- else or Esc closes it. opts (another's font – the combat text's): get() its key, set(k), follow: a first line
-- "Like the bars" (key "bars"), sample: the words after each name.
function ns.ToggleFontMenu(anchor, opts)
    local m = ns.fontMenu
    if not m then
        m = CreateFrame("Frame", "WatchXFontMenu", UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        Flat(m, 1)
        m.rows, m.heads = {}, {}
        tinsert(UISpecialFrames, "WatchXFontMenu")
        ns.MenuAutoClose(m)
        ns.fontMenu = m
    end
    if m:IsShown() and m.anchor == anchor then m:Hide() return end
    m.anchor, m.opts = anchor, opts
    local list, cur = ns.BarFontChoices(), (opts and opts.get or ns.BarFontKey)()
    local sample = "  |cffa0a0a0" .. (opts and opts.sample or "2239 / 59%") .. "|r"
    local COL_W, PER_COL, ROW_H = 176, 16, 20
    local col, n, nr, nh, maxN = 0, 0, 0, 0, 0
    local function at() return 8 + col * COL_W, -6 - n * ROW_H end
    local function nextLine() n = n + 1; if n > maxN then maxN = n end; if n >= PER_COL then col, n = col + 1, 0 end end
    local function row(key, name, e)
        nr = nr + 1
        local r = m.rows[nr]
        if not r then   -- (its own words, not the button's: a button puts its font back on hover)
            r = CreateFrame("Button", nil, m)
            r:SetSize(COL_W - 8, ROW_H)
            ns.RoundBox(r, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.07)
            r.words = r:CreateFontString(nil, "OVERLAY")
            r.words:SetPoint("LEFT", r, "LEFT", 6, 0)
            r.words:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            r.words:SetJustifyH("LEFT")
            r.words:SetWordWrap(false)
            r:SetScript("OnClick", function(self)
                local o = m.opts
                if o and o.set then o.set(self.key) else ns.SetBarFont(self.key) end
                ns.ToggleFontMenu(m.anchor, o)   -- (closes:)
                ns.ToggleFontMenu(m.anchor, o)   -- (open again, marked)
            end)
            m.rows[nr] = r
        end
        r.key = key
        local ok, set = pcall(r.words.SetFont, r.words, ns.BarFontFile(e), 13 + math.min(2, e.plus or 0), "")
        if not ok or set == false then r.words:SetFontObject("GameFontHighlightSmall") end
        r.words:SetText((key == cur and (ns.AccentCode() .. "> ") or "|cffebebeb") .. name .. sample)
        local x, y = at()
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", m, "TOPLEFT", x, y)
        r:Show()
        nextLine()
    end
    if opts and opts.follow then row("bars", opts.follow, opts.followEntry or ns.BarFontEntry(ns.BarFontKey())) end
    for _, g in ipairs(ns.BAR_FONT_GROUPS) do
        local first = true
        for _, e in ipairs(list) do
            if e.group == g[1] then
                if first then   -- the group's heading (not as a column's last line)
                    first = false
                    if n >= PER_COL - 1 then col, n = col + 1, 0 end
                    nh = nh + 1
                    local h = m.heads[nh]
                    if not h then
                        h = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                        h:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
                        m.heads[nh] = h
                    end
                    h:SetText(g[2])
                    local x, y = at()
                    h:ClearAllPoints(); h:SetPoint("TOPLEFT", m, "TOPLEFT", x + 2, y - 5)
                    h:Show()
                    nextLine()
                end
                row(e.key, e.name, e)
            end
        end
    end
    for i = nr + 1, #m.rows do m.rows[i]:Hide() end
    for i = nh + 1, #m.heads do m.heads[i]:Hide() end
    m:SetSize((col + (n > 0 and 1 or 0)) * COL_W + 8, maxN * ROW_H + 14)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    m:Show()
end
-- the row on each bar's page (LOOK): "Font  [PT Sans Narrow v]  all WatchX bars" – refresh: its text again
-- (x: where the page's labels start, 4 in from its switches' rows; returns the refresh and how tall the row is)
function ns.BarFontRow(page, x, ctrl, y)
    local right, _, rowH, cy = ns.CtrlRow(page, x - 8, y + 2, "Font", "The text on every WatchX bar", 180)
    local b = FlatButton(page, "", 180, 26)
    b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
    local function Refresh() ns.DropText(b, ns.BarFontName()) end
    b:SetScript("OnClick", function(self) ns.ToggleFontMenu(self) end)
    ns.barFontRows = ns.barFontRows or {}
    table.insert(ns.barFontRows, Refresh)
    Refresh()
    return Refresh, rowH
end

-- A menu goes away with a click anywhere else (not on it or its button), and when what opened it is hidden.
function ns.MenuAutoClose(m)
    m:HookScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    m:HookScript("OnHide", function(self) pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    m:SetScript("OnEvent", function(self, event)
        if event ~= "GLOBAL_MOUSE_DOWN" or not self:IsShown() or self:IsMouseOver() then return end
        local a = self.anchor
        if a and a.IsMouseOver and a:IsMouseOver() then return end   -- its own button toggles it
        self:Hide()
    end)
    m:HookScript("OnUpdate", function(self)   -- (only while it's open)
        local a = self.anchor
        if a and a.IsVisible and not a:IsVisible() then self:Hide() end
    end)
    m:Hide()   -- (a new frame starts shown: its first Show wouldn't count as opening, and a click elsewhere wouldn't close it)
end

-- A small menu of flat buttons under (or next to) whatever opened it. items: { { text, fn }, ... }
local menu
function ns.ShowMenu(anchor, title, items)
    if not menu then
        menu = CreateFrame("Frame", "WatchXMenu", UIParent)
        menu:SetFrameStrata("FULLSCREEN_DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu:SetWidth(240)
        Flat(menu, 1)   -- (solid: whatever's behind it – the settings – showed through)
        menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        menu.title:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -8)
        menu.title:SetPoint("RIGHT", menu, "RIGHT", -10, 0)
        menu.title:SetJustifyH("LEFT")
        menu.title:SetWordWrap(false)
        menu.buttons = {}
        menu.heads = {}
        tinsert(UISpecialFrames, "WatchXMenu")   -- Esc closes it
        ns.MenuAutoClose(menu)
    end
    menu.anchor = anchor
    menu.title:SetText(title or "")
    local y = -26
    local bi, hi = 0, 0
    for _, it in ipairs(items) do
        if it.head then   -- a small heading with a line: the next group of rows
            hi = hi + 1
            local h = menu.heads[hi]
            if not h then
                h = menu:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                h.line = menu:CreateTexture(nil, "ARTWORK")
                h.line:SetHeight(1)
                h.line:SetColorTexture(ns.C.line[1], ns.C.line[2], ns.C.line[3], 1)
                menu.heads[hi] = h
            end
            h:SetText(it[1] or "")
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", menu, "TOPLEFT", 16, y - 6)
            h.line:ClearAllPoints()
            if (it[1] or "") ~= "" then h.line:SetPoint("LEFT", h, "RIGHT", 6, 0)
            else h.line:SetPoint("LEFT", menu, "TOPLEFT", 16, y - 8) end
            h.line:SetPoint("RIGHT", menu, "RIGHT", -16, 0)
            h:Show(); h.line:Show()
            y = y - ((it[1] or "") ~= "" and 20 or 10)
        else
            bi = bi + 1
            local b = menu.buttons[bi]
            if not b then
                b = MenuRow(menu, 220, function(self)
                    menu:Hide()
                    if self.fn then self.fn() end
                    if ns.RefreshHistory then ns.RefreshHistory() end   -- the list behind it shows the change at once
                end)
                menu.buttons[bi] = b
            end
            b:SetText(it[1])
            b.fn = it[2]
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, y)
            b:Show()
            y = y - 22
        end
    end
    for i = bi + 1, #menu.buttons do menu.buttons[i]:Hide() end
    for i = hi + 1, #menu.heads do menu.heads[i]:Hide(); menu.heads[i].line:Hide() end
    menu:SetHeight(-y + 6)
    menu:ClearAllPoints()
    local aw = (anchor.GetWidth and anchor:GetWidth() or 0) * (anchor.GetEffectiveScale and anchor:GetEffectiveScale() or 1)
    if aw > 320 * (UIParent:GetEffectiveScale() or 1) and GetCursorPosition then   -- a wide row: right where you clicked
        local cx, cy = GetCursorPosition()
        local es = menu:GetEffectiveScale() or 1
        menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx / es + 2, cy / es + 2)
    else
        menu:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 4, 0)
    end
    menu:Show()
end

-- Tell others about WatchX (the horn at the top of the settings): pick a chat and one line is sent there – by your
-- click only, and not twice within half a minute. The rows are the game's own secure buttons with the line in them: in a
-- battleground the game doesn't let an addon write in chat, a click on one of these it does. So not in a fight (they
-- can't be shown or set then), and placed on the screen, not on the settings (a window they hang on couldn't shut then).
ns.ADVERT = "WatchX, a PvP addon for WoW Forever: https://www.curseforge.com/wow/addons/watchx"
local advert
local function AdvertRow(i)
    local b = advert.rows[i]
    if b then return b end
    b = CreateFrame("Button", nil, advert, "SecureActionButtonTemplate")
    b:SetSize(220, 20)
    b:SetPoint("TOPLEFT", advert, "TOPLEFT", 10, -26 - (i - 1) * 22)
    local hl = ns.RoundBox(b, 4, "HIGHLIGHT")
    hl:Fill(1, 1, 1, 0.07)
    b:SetNormalFontObject(ns.FontObj("GameFontHighlightSmall"))
    b:SetHighlightFontObject(ns.FontObj("GameFontHighlightSmall"))
    b.wxBtnFont = true
    b:SetText(" ")
    local fs = b:GetFontString()
    if fs then
        fs.wxFont = true
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", b, "LEFT", 8, 0)
    end
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "macro")
    b:SetScript("PostClick", function()
        ns.advertAt = GetTime()
        if not InCombatLockdown() then advert:Hide() end
    end)
    advert.rows[i] = b
    return b
end
function ns.AdvertMenu(anchor)
    if InCombatLockdown() then ns.Print("You can't share WatchX in a fight. Try again after it.") return end
    if advert and advert:IsShown() then advert:Hide() return end
    local left = 30 - (GetTime() - (ns.advertAt or -30))
    if left > 0 then ns.Print("You just shared WatchX. You can do it again in " .. math.ceil(left) .. " seconds.") return end
    if not advert then
        advert = CreateFrame("Frame", "WatchXAdvert", UIParent)
        advert:SetFrameStrata("FULLSCREEN_DIALOG")
        advert:SetClampedToScreen(true)
        advert:EnableMouse(true)
        advert:SetWidth(240)
        Flat(advert, 1)
        advert.rows = {}
        local t = advert:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        t:SetPoint("TOPLEFT", advert, "TOPLEFT", 10, -8)
        t:SetText("Share WatchX in")
        tinsert(UISpecialFrames, "WatchXAdvert")   -- (Esc closes it)
        ns.MenuAutoClose(advert)
        advert:RegisterEvent("PLAYER_REGEN_DISABLED")   -- (a fight starts: shut while it still can be)
        advert:HookScript("OnEvent", function(self, event)
            if event == "PLAYER_REGEN_DISABLED" and self:IsShown() and not InCombatLockdown() then self:Hide() end
        end)
    end
    local function P(v) return ns.Plain(v) end
    local n = 0
    local function add(text, slash)
        n = n + 1
        local b = AdvertRow(n)
        b:SetText(text)
        b:SetAttribute("macrotext", slash .. ns.ADVERT)
        b:Show()
    end
    add("|cffffffffSay|r  |cff999999(people around you)|r", "/s ")
    if P(IsInGuild and IsInGuild()) == true then add("|cff40ff40Guild|r", "/g ") end
    local home, inst = LE_PARTY_CATEGORY_HOME, LE_PARTY_CATEGORY_INSTANCE
    if P(IsInGroup and IsInGroup(home)) == true then
        if P(IsInRaid and IsInRaid(home)) == true then add("|cffff7f00Raid|r", "/ra ") else add("|cffaad4ffParty|r", "/p ") end
    end
    if inst and P(IsInGroup and IsInGroup(inst)) == true then add("|cffff7f00Battleground|r  |cff999999(your team)|r", "/i ") end
    for i = n + 1, #advert.rows do advert.rows[i]:Hide() end
    advert:SetHeight(26 + n * 22 + 6)
    advert.anchor = anchor
    local k = (anchor:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    local l, b = anchor:GetLeft(), anchor:GetBottom()
    advert:ClearAllPoints()
    if l and b then advert:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * k, b * k - 4)
    else advert:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
    advert:Show()
end

-- A choice, the same everywhere: the button says what's chosen, with a "v"; a click lists them all – the chosen one
-- ticked – and you pick one. (A button with "»" only ever takes you to another page.)
-- opts: { { value, "Label", "a short word on it (grey)" }, … } or a function giving them.
ns.PICK_TICK, ns.PICK_NONE = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t ", "|T:14:14|t "
function ns.PickButton(b, title, opts, get, set, after)
    local function list() return type(opts) == "function" and opts() or opts end
    local function label(v)
        for _, o in ipairs(list()) do if o[1] == v then return o[2] end end
        if type(v) == "number" then return tostring(v) end   -- (a size set with the wheel, between the choices: as it is)
        local first = list()[1]
        return first and first[2] or "?"
    end
    if (b:GetWidth() or 0) < 130 then b:SetWidth(130) end
    function b.Paint() ns.DropText(b, label(get())) end
    b:SetScript("OnClick", function(self)
        local cur, items = get(), {}
        for _, o in ipairs(list()) do
            items[#items + 1] = { (o[1] == cur and ns.PICK_TICK or ns.PICK_NONE) .. o[2] .. (o[3] and ("  |cff808080" .. o[3] .. "|r") or ""),
                function() set(o[1]); b.Paint(); if after then after(o[1]) end end }
        end
        ns.ShowMenu(self, title, items)
    end)
    b:HookScript("OnShow", function() b.Paint() end)
    b.Paint()
    return b
end

-- The menu for one player: KOS, avoid, the guild, a note, forget.
function ns.EnemyMenu(anchor, key)
    local r = ns.db.enemies[key]
    if not r then return end
    -- Avoid is for friendly players (who you'd group with), KOS and bounties for enemies: each gets its own
    local enemy = ns.IsEnemyRecord(key, r)
    if not enemy then
        local items = {
            { r.note and "Edit note" or "Add note", function() StaticPopup_Show("WATCHX_NOTE", r.name, nil, key) end },
            { r.good and "|cffa0ffa0Take off Good|r" or "|cff40ff40Good – good to play with|r", function() ns.SetGood(key, not r.good) end },
            { r.avoid and "|cffffc090Take off Avoid|r" or "|cffff8040Avoid – don't play with|r", function() ns.SetAvoid(key, not r.avoid) end },
            { "", head = true },
            { "|cff909090Forget this player...|r", function() StaticPopup_Show("WATCHX_FORGET", r.name, nil, key) end },
        }
        ns.ShowMenu(anchor, r.name or key, items)
        return
    end
    -- whole lines in one colour: red = KOS, gold = bounty; then where to tell, each in its chat's colour
    local items = {
        { r.kos and "|cffff9090Take off KOS|r" or "|cffff4040Put on KOS|r", function() ns.SetKOS(key, not r.kos) end },
    }
    if r.guild then
        local gk = ns.db.kosGuilds[r.guild:lower()]
        items[#items + 1] = { gk and ("|cffff9090Guild off KOS: " .. r.guild .. "|r") or ("|cffff6060KOS the guild: " .. r.guild .. "|r"),
            function() ns.SetGuildKOS(r.guild, not gk) end }
    end
    local mineW = r.wanted and ns.WantedMine(r.wanted)
    if r.wanted and not mineW then
        items[#items + 1] = { "|cff909090Bounty by " .. ((r.wanted.by or "?"):gsub("%-", " ")) .. " – only they can change it|r", nil }
    elseif r.wanted then
        local st = ns.WantedState(r.wanted)
        local shown = 0
        for _, e in ipairs(st.debts) do   -- what you owe, per player (paid by trade: mark it here)
            if shown < 3 and not ns.IsMe(e.full) then
                shown = shown + 1
                local who = e.full
                items[#items + 1] = { "|cff40ff40Mark paid: " .. (who:gsub("%-", " ")) .. " " .. ns.Money(e.copper)
                    .. (e.n > 1 and (" (" .. e.n .. " kills)") or "") .. "|r", function() ns.MarkPaid(key, who) end }
            end
        end
        if st.open then items[#items + 1] = { "|cffffa000Edit bounty|r", function() ns.ShowBounty(key) end } end
        items[#items + 1] = { "|cffffc860Take the bounty down...|r", function() StaticPopup_Show("WATCHX_TAKEDOWN", r.name, nil, key) end }
    else
        items[#items + 1] = { "|cffffa000Post a bounty|r", function() ns.ShowBounty(key) end }
    end
    items[#items + 1] = { r.note and "Edit note" or "Add note", function() StaticPopup_Show("WATCHX_NOTE", r.name, nil, key) end }
    if r.avoid then   -- (an enemy on it from before: only to take them off)
        items[#items + 1] = { "|cffffc090Take off Avoid|r", function() ns.SetAvoid(key, false) end }
    end
    if r.good then
        items[#items + 1] = { "|cffa0ffa0Take off Good|r", function() ns.SetGood(key, false) end }
    end

    -- tell others about this one: who, level, class, guild, KOS / WANTED with the reward, where you are
    local function Tell(where)
        local live = ns.nearby and ns.nearby[key]
        local e = { name = r.name or (live and live.name), class = r.class or (live and live.class),
            level = r.level or (live and live.level), guild = r.guild or (live and live.guild) }
        local kind = (r.wanted and ns.WantedState(r.wanted).open) and "wanted" or (r.kos or (live and live.kos)) and "kos"
            or (live and live.stealth and time() - live.stealth < 60) and "stealth" or "enemy"
        ns.ShareSpot(e, kind, kind == "wanted" and r.wanted or (kind == "stealth" and live.stealthHow) or nil, where)
    end
    items[#items + 1] = { "Announce", head = true }
    if IsInGroup and IsInGroup() then
        local raid = IsInRaid and IsInRaid()
        items[#items + 1] = { raid and "|cffff7f00Raid|r" or "|cffaad4ffParty|r", function() Tell("party") end }
    end
    if IsInGuild and IsInGuild() then items[#items + 1] = { "|cff40ff40Guild|r", function() Tell("guild") end } end
    local fr = ns.ShareFriendNames and ns.ShareFriendNames() or {}
    if #fr > 0 then
        items[#items + 1] = { "|cffff80ffWhisper your friends|r  |cff999999(" .. #fr .. ")|r", function() Tell("friends") end }
    else   -- none yet: where to add them
        items[#items + 1] = { "|cff9a6a9aWhisper friends – add them...|r", function() ns.OpenNearbySettings("enemies") end }
    end
    items[#items + 1] = { "|cffffffffSay|r  |cff999999(people around you)|r", function() Tell("say") end }

    items[#items + 1] = { "", head = true }
    if r.wanted and not ns.WantedMine(r.wanted) and not ns.WantedState(r.wanted).settled then   -- someone else's bounty keeps them here
        items[#items + 1] = { "|cff606060Can't forget – " .. (r.wanted.by or "someone") .. " has a bounty on them|r", nil }
    else
        items[#items + 1] = { "|cff909090Forget this player...|r", function() StaticPopup_Show("WATCHX_FORGET", r.name, nil, key) end }
    end
    ns.ShowMenu(anchor, r.name, items)
end

-- A close button of our own (Blizzard's UIPanelCloseButton calls HideUIPanel, which taints – see above).
local function CloseX(parent, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(26, 26)
    b:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -8, -8)
    local hl = ns.RoundBox(b, 6, "HIGHLIGHT")
    hl:Fill(1, 1, 1, 0.07)
    b.icon = ns.Icon(b, "close", 14, ns.C.muted)
    b.icon:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self) self.icon:SetVertexColor(ns.C.text[1], ns.C.text[2], ns.C.text[3]) end)
    b:SetScript("OnLeave", function(self) self.icon:SetVertexColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3]) end)
    b:SetScript("OnClick", onClick or function() parent:Hide() end)
    return b
end

-- A small x inside a search box that empties it (shown while there's text).
local function ClearX(box)
    local b = CreateFrame("Button", nil, box)
    b:SetSize(16, 16)
    b:SetPoint("RIGHT", box, "RIGHT", -3, 0)
    local t = ns.Icon(b, "close", 11, ns.C.muted)
    t:SetPoint("CENTER")
    b:SetNormalTexture(t)
    b:SetScript("OnClick", function() box:SetText(""); box:ClearFocus() end)
    b:Hide()
    return b
end

-- The bounty window: a reward and a note, sent to your guild and friends (ns.SetWanted in WatchX.lua).
do
    local bw
    local function Box(parent, w, maxLetters, hint)
        local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
        e:SetSize(w, 20)
        e:SetAutoFocus(false)
        e:SetMaxLetters(maxLetters)
        e.hint = e:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        e.hint:SetPoint("LEFT", e, "LEFT", 2, 0)
        e.hint:SetText(hint)
        e:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
        e:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
        e:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
        e:SetScript("OnEscapePressed", function() parent:Hide() end)
        return e
    end
    local function Build()
        local f = CreateFrame("Frame", "WatchXBounty", UIParent)
        f:SetSize(340, 244)
        f:SetPoint("CENTER", 0, 120)
        f:SetFrameStrata("DIALOG")
        f:SetToplevel(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetClampedToScreen(true)
        f.title = Window(f, "WANTED", 160)
        tinsert(UISpecialFrames, "WatchXBounty")
        CloseX(f)
        -- three rows, label at the left and the boxes lined up after it
        local LX, BX = 22, 96   -- label x, box x
        local function Label(text, y)
            local l = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")   -- (names in text, as in the settings)
            l:SetPoint("TOPLEFT", f, "TOPLEFT", LX, y - 4)
            l:SetText(text)
            return l
        end
        Label("Player", -40)
        f.who = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        f.who:SetPoint("TOPLEFT", f, "TOPLEFT", BX, -42)
        -- first name and surname in their own boxes (every name on WoW Forever has both)
        f.whoBox = Box(f, 106, 24, "First")
        f.whoBox:SetPoint("TOPLEFT", f, "TOPLEFT", BX + 4, -40)
        f.whoBox:Hide()
        f.lastBox = Box(f, 106, 24, "Last")
        f.lastBox:SetPoint("LEFT", f.whoBox, "RIGHT", 10, 0)
        f.lastBox:Hide()
        Label("Reward", -72)
        -- gold, silver, copper: numbers only, a coin after each (like Blizzard's money boxes)
        f.coins = {}
        local x = BX + 4
        for i, c in ipairs({ { 60, 6, "Interface\\MoneyFrame\\UI-GoldIcon" }, { 34, 2, "Interface\\MoneyFrame\\UI-SilverIcon" },
                             { 34, 2, "Interface\\MoneyFrame\\UI-CopperIcon" } }) do
            local e = Box(f, c[1], c[2], "")
            e:SetNumeric(true)
            e:SetJustifyH("RIGHT")
            if e.SetTextInsets then e:SetTextInsets(0, 4, 0, 0) end
            e:SetPoint("TOPLEFT", f, "TOPLEFT", x, -72)
            local icon = f:CreateTexture(nil, "ARTWORK")
            icon:SetSize(14, 14)
            icon:SetPoint("LEFT", e, "RIGHT", 4, 0)
            icon:SetTexture(c[3])
            f.coins[i] = e
            x = x + c[1] + 30
        end
        f.reward = f.coins[1]
        f.whoBox:SetScript("OnEnterPressed", function() f.lastBox:SetFocus() end)
        f.whoBox:SetScript("OnTabPressed", function() f.lastBox:SetFocus() end)
        f.lastBox:SetScript("OnEnterPressed", function() f.coins[1]:SetFocus() end)
        f.lastBox:SetScript("OnTabPressed", function() f.coins[1]:SetFocus() end)
        -- several kills: the reward is for each one, up to this many
        Label("Kills", -132)
        f.kills = Box(f, 40, 3, "")
        f.kills:SetNumeric(true)
        f.kills:SetJustifyH("CENTER")
        f.kills:SetPoint("TOPLEFT", f, "TOPLEFT", BX + 4, -132)
        local kl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        kl:SetPoint("LEFT", f.kills, "RIGHT", 8, 0)
        kl:SetText("|cffa0a0a0the reward is paid for each kill, up to this many|r")
        f.forever = ns.CheckBox(f)
        f.forever:SetSize(22, 22)
        f.forever:SetPoint("TOPLEFT", f, "TOPLEFT", BX, -158)
        local fl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fl:SetPoint("LEFT", f.forever, "RIGHT", 2, 1)
        fl:SetText("No end date  |cffa0a0a0(else it ends after 14 days)|r")
        f.err = f:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
        f.err:SetPoint("TOP", f, "TOP", 0, -182)
        Label("Note", -104)
        f.note = Box(f, 222, 100, "why? e.g. ninja looter")
        f.note:SetPoint("TOPLEFT", f, "TOPLEFT", BX + 4, -104)
        local function copper()
            local g, sv, cp = tonumber(f.coins[1]:GetText()) or 0, tonumber(f.coins[2]:GetText()) or 0, tonumber(f.coins[3]:GetText()) or 0
            return g * 10000 + math.min(99, sv) * 100 + math.min(99, cp)
        end
        local function post()
            local c = copper()
            if c <= 0 then
                f.err:SetText("Put in a reward"); f.shareHint:Hide()
                f.coins[1]:SetFocus()
                return
            end
            local key, name = f.key, f.name
            if f.whoBox:IsShown() then
                local first, last = ns.Trim(f.whoBox:GetText() or ""), ns.Trim(f.lastBox:GetText() or "")
                first, last = first:gsub("%s+", ""), last:gsub("%s+", "")
                if first == "" then f.err:SetText("Who? Put in the first name"); f.shareHint:Hide(); f.whoBox:SetFocus() return end
                if last == "" then f.err:SetText("Add the last name too, every name has one"); f.shareHint:Hide(); f.lastBox:SetFocus() return end
                name = ns.ProperName(first .. " " .. last)   -- "bob smith" is Bob Smith
                key = ns.KeyFromName(name)
            end
            local ok, why = ns.SetWanted(key, name, c, f.note:GetText(), f.forever:GetChecked() and true or false,
                math.max(1, tonumber(f.kills:GetText()) or 1))
            if ok then f:Hide() else f.err:SetText(why or "Couldn't post it – see chat."); f.shareHint:Hide() end
        end
        for i, e in ipairs(f.coins) do
            local nextBox = f.coins[i + 1] or f.note
            e:SetScript("OnEnterPressed", function() nextBox:SetFocus() end)
            e:SetScript("OnTabPressed", function() nextBox:SetFocus() end)
            local changed = e:GetScript("OnTextChanged")
            e:SetScript("OnTextChanged", function(self, ...) if changed then changed(self, ...) end f.err:SetText(""); f.shareHint:Show() end)
        end
        f.note:SetScript("OnEnterPressed", post)
        f.note:SetScript("OnTabPressed", function() f.coins[1]:SetFocus() end)
        f.post = Button(f, "Post bounty", 96, 24, post)
        f.post:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 18, 16)
        f.down = Button(f, "Take down", 96, 24, function() ns.RemoveWanted(f.key); f:Hide() end)
        f.down:SetPoint("BOTTOM", f, "BOTTOM", 0, 16)
        local cancel = Button(f, CANCEL or "Cancel", 96, 24, function() f:Hide() end)
        cancel:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 16)
        f.shareHint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.shareHint:SetPoint("BOTTOM", f, "BOTTOM", 0, 48)
        f:Hide()
        return f
    end
    -- key: the player (from a menu); none: you type the name (your target is filled in).
    function ns.ShowBounty(key, name)
        bw = bw or Build()
        local typed = not key
        if typed and UnitExists("target") and UnitIsPlayer("target") and not UnitIsUnit("target", "player") then
            local tk, full = ns.PlayerKey("target")
            if tk then key, name = tk, full end
        end
        local r = key and db().enemies[key]
        local w = r and r.wanted
        bw.key, bw.name = key, name or (r and r.name) or key
        bw.who:SetShown(not typed)
        bw.whoBox:SetShown(typed)
        bw.lastBox:SetShown(typed)
        bw.who:SetText(bw.name or "")
        local first, last = (typed and bw.name or ""):match("^(%S+)%s*(.-)$")
        bw.whoBox:SetText(first or "")
        bw.lastBox:SetText(last or "")
        local c = w and w.copper or 0
        bw.coins[1]:SetText(c >= 10000 and tostring(math.floor(c / 10000)) or "")
        bw.coins[2]:SetText((c % 10000) >= 100 and tostring(math.floor(c / 100) % 100) or "")
        bw.coins[3]:SetText((c % 100) > 0 and tostring(c % 100) or "")
        bw.err:SetText("")
        bw.shareHint:Show()
        bw.forever:SetChecked(w and w.forever and true or false)
        bw.kills:SetText(tostring(w and w.kills or 1))
        bw.note:SetText(w and w.note or "")
        bw.down:SetShown((w and ns.WantedMine(w)) and true or false)
        local d = db()
        local to = (d.wantedGuild ~= false and d.wantedFriends ~= false) and "your guild and online friends"
            or d.wantedGuild ~= false and "your guild" or d.wantedFriends ~= false and "your online friends" or "nobody (sharing is off)"
        bw.shareHint:SetText("Sent to " .. to .. " who run WatchX.")
        bw:Show()
        bw:Raise()
        if typed and (bw.name or "") == "" then bw.whoBox:SetFocus() else bw.coins[1]:SetFocus() end
    end
end

local profileLabels = {}   -- fn(name) for each place that shows the active profile
function ns.UpdateProfileLabels()
    local name = db().profile or "?"
    if name == profileLabels.shown and #profileLabels == profileLabels.n then return end   -- nothing new
    profileLabels.shown, profileLabels.n = name, #profileLabels
    for _, fn in ipairs(profileLabels) do fn(name) end
end

-- ---------------------------------------------------------------- settings page (Esc > Options > AddOns)

-- Adds the current target (a mob or a player) to the watch list. Returns true when added.
function ns.AddTarget()
    local name = UnitExists("target") and not UnitIsUnit("target", "player") and UnitName("target")
    if type(issecretvalue) == "function" and name and issecretvalue(name) then name = nil end
    if type(name) ~= "string" then
        ns.Print("Target a mob or a player first.")
        return false
    end
    local ok, err = ns.AddCustom(name)
    if not ok then ns.Print(err) end
    return ok
end

function ns.OpenAlertSettings() ns.OpenWindow("alerts") end
function ns.OpenSettings() ns.OpenWindow("main") end

-- Never close Blizzard's windows from addon code: HideUIPanel/ShowUIPanel from an addon taints the
-- game's window system, and then Character, Spellbook and the menu buttons can stop working. WatchX's
-- own windows sit above the options window instead; this only says how to get it out of the way.
local hintShown
local function HideBlizzardMenus()
    local open = (SettingsPanel and SettingsPanel:IsShown()) or (InterfaceOptionsFrame and InterfaceOptionsFrame:IsShown())
    if open and not hintShown then
        hintShown = true
        ns.Print("|cffaaaaaaPress Esc to close the options window if it's in the way.|r")
    end
end



-- ---------------------------------------------------------------- WatchX's own settings window
-- One window in WatchX's look (dark, a gold edge – like the Enemies list): the pages in a list on the left, grouped
-- (General, PvP, Leveling), the page on the right. Esc closes it. The game's Options > AddOns > WatchX only has a
-- button that opens it. Each page is built once (BuildSettings & co.) and moved into the window when it's shown.
do
    local win, content
    local tabs = {}
    -- each page: its icon, and (a part you switch on or off) a dot – green: on, grey: off – and what it is, when you
    -- point at it
    local function D() return ns.db or {} end
    local NAV = {
        { group = "GENERAL" },
        { "main", "WatchX", icon = LOGO, tip = "Every part of WatchX with its on/off switch, plus the look and sizes" },
        { "alerts", "Alerts & scan", icon = "INV_Misc_Spyglass_03", on = function() return D().scanOn ~= false end,
          tip = "The rare scan and your alerts on screen and phone, with the phone setup" },
        { group = "PVP" },
        { "enemies", "Enemies list", icon = "INV_BannerPVP_02", on = function() return D().nearby and true or false end,
          tip = "Enemy players near you, with warning cards for KOS and stealth" },
        { "plates", "Nameplates", icon = "INV_Misc_Head_Human_01", on = function() return D().plateIcons == true end,
          tip = "Class, healer and KOS icons on enemy players' nameplates" },
        { "target", "Target mark", icon = "Ability_Hunter_SniperShot", on = function() return ns.TargetMark ~= nil and (ns.TargetMark.Drawn()
              or ns.TargetMark.On("tmDim") or ns.TargetMark.On("tmBig")) end,
          tip = "Your target's nameplate easy to see: a frame, arrows, a glow, a mark, the others faded or yours bigger" },
        { "enemycds", "Enemy cooldowns", icon = "INV_Misc_PocketWatch_01", on = function() return D().enemyCds ~= false end,
          tip = "Big cooldowns enemy players have used, until they're ready again" },
        { "kos", "KOS & bounties", icon = "INV_Misc_Bone_HumanSkull_01",
          tip = "Kill on sight and WANTED bounties, shared with your guild and friends" },
        { "planner", "PvP planner", icon = "INV_Misc_Note_01", tip = "Your PvP rank gear, what it costs and how many battlegrounds are left" },
        { "avoid", "Avoid & Good", icon = "Ability_Rogue_Sprint", tip = "Players you don't want to group with, and the ones you'd gladly play with again" },
        { "bg", "Battlegrounds", icon = "INV_BannerPVP_02", on = function() return D().bgAbCalls ~= false or D().bgWsgCalls ~= false or D().bgDiCalls ~= false or D().bgCarriers ~= false or D().rezTimer ~= false or D().bgInvite ~= false or D().bgWait ~= false or D().bgEnemies ~= false end,
          tip = "The invite, the enemy team, call-outs for your team, who carries the flags and the resurrection timer" },
        { group = "YOUR BARS" },
        { "resources", "Health & power", icon = "INV_Potion_51", on = function() return D().resBar == true end,
          tip = "Your health and mana mid-screen, with regen ticks, the 5-second rule and spell costs" },
        { "castbar", "Cast bar", icon = "Spell_Frost_FrostBolt02", on = function() return D().castBar == true end,
          tip = "Your casts with icon, name, time and latency, and your wand shots if you like" },
        { "swing", "Swing & wand timer", icon = "INV_Sword_04", on = function() return D().swingTimer ~= false or D().wandTimer ~= false end,
          tip = "Your next melee swing and wand shot on thin bars mid-screen" },
        { "shield", "Shield", icon = "Spell_Holy_PowerWordShield", on = function() return D().shieldBar ~= false end,
          tip = "How much damage your shields can still absorb, like Power Word: Shield or Ice Barrier" },
        { "range", "Range", icon = "Ability_Hunter_SniperShot", on = function() return D().plateRange ~= false end,
          tip = "How far away your target is, and whether your spells reach it" },
        { "flow", "Combat text", icon = "Ability_Rogue_Eviscerate", on = function() return D().flowOn == true end,
          tip = "Your hits, heals, loot, XP and honor rising on screen with icons" },
        { "gear", "Gear & trinkets", icon = "INV_Chest_Chain_15", on = function() return D().gearOn == true end,
          tip = "Swap gear and trinkets from bars, with your sets and a trinket queue" },
        { group = "YOUR CLASS" },
        { "combo", "Combo points", icon = "Ability_Rogue_SliceDice", on = function() return D().comboGlow ~= false end,
          tip = "Your combo points on your target's nameplate or with your bars",
          only = function() local _, c = UnitClass("player"); return c == "ROGUE" or c == "DRUID" end },
        { "seals", "Seals", icon = "Ability_ThunderBolt", on = function() return D().seals ~= false end,
          tip = "The seal you have on with its time left, and a warning in a fight when you have none",
          only = function() return select(2, UnitClass("player")) == "PALADIN" end },
        { "procs", "Procs & cooldowns", icon = "Ability_CriticalStrike", on = function() return D().procs ~= false or D().procBuffs ~= false end,
          tip = "Big alerts for your procs, icons for your gear's procs and buffs, and cooldowns coming back" },
        { "sell", "Portal seller", icon = "Spell_Arcane_PortalIronForge", on = function() return D().sellOn ~= false end,
          tip = "Players asking for a portal in chat, click one to cast it",
          only = function() return select(2, UnitClass("player")) == "MAGE" end },
        { "restock", "Restock", icon = "INV_Misc_Bag_10", on = function() return D().restockOn == true end,
          tip = "Buys your reagents, poisons and more up to your max at a vendor" },
        { group = "LEVELING" },
        { "level", "XP boosts", icon = "Spell_Nature_Sleep", on = function() return D().levelHelper ~= false end,
          tip = "Rested, XP food, the sleeping bag and more, below max level" },
        { "buffs", "Buff warnings", icon = "Spell_Holy_BorrowedTime", on = function() return D().buffWarn ~= false end,
          tip = "A warning before a buff runs out, and when it's gone" },
        { "rebuff", "Rebuff icons", icon = "Spell_Frost_FrostArmor02", on = function() return D().rebuffOn ~= false end,
          tip = "An icon for each of your buffs that's missing, click it to cast" },
        { "ranks", "Spell ranks", icon = "INV_Misc_Book_09", on = function() return D().rankCheck ~= false end,
          tip = "Asks to put a new spell rank on your action bars when you learn it" },
        { "journal", "Journal", icon = "INV_Misc_Book_11", on = function() return D().journalRuns ~= false or D().journalGold ~= false end,
          tip = "Your dungeon runs with time, loot, gold and XP, and every copper in and out" },
        { "legacy", "Legacy guide", icon = "INV_Misc_Book_08", tip = "Your Legacy Points, every challenge and the easiest ones to get next" },
        { group = "GUILD & CHAT" },
        { "guildmap", "Guild on the map", icon = "INV_Misc_Map_01", on = function() return D().guildMap ~= false end,
          tip = "Guild members with WatchX as dots on your map, and you on theirs" },
        { "auto", "Auto accept", icon = "Spell_Holy_Resurrection", on = function() return ns.Auto ~= nil and ns.Auto.Any() end,
          tip = "Invites from friends and guild, summons and resurrection without a click" },
        { "whispers", "Chat", icon = "INV_Letter_15", on = function() return D().whispersOn ~= false end,
          tip = "Your whispers, guild chat and friends in one window" },
    }
    function ns.PageTitle(key) for _, e in ipairs(NAV) do if e[1] == key then return e[2] end end end
    -- the dots, as things are now (the window opened, a page shown, any switch clicked)
    function ns.PaintNav()
        if not (win and win.navButtons) then return end
        for _, b in ipairs(win.navButtons) do
            if b.on and b.dot then
                local ok, v = pcall(b.on)
                local c = (ok and v) and ns.C.green or { 0.227, 0.259, 0.302 }
                b.dot:SetVertexColor(c[1], c[2], c[3], 1)
                b.isOn = ok and v and true or false
            end
        end
    end
    -- scrolls: the page has no scroll frame of its own – it's put in one here; page.contentH is how tall it is
    local holder = {}   -- page -> the scroll frame it sits in (those pages only)
    function ns.AddTab(key, page, scrolls)
        tabs[key] = page
        if scrolls then page.needsScroll = true end
    end
    local function Holder(page)
        if not page.needsScroll then return page end
        if not holder[page] then
            local sf = CreateFrame("ScrollFrame", nil, content, "UIPanelScrollFrameTemplate")
            sf:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -4)
            sf:SetPoint("BOTTOMRIGHT", content, "BOTTOMRIGHT", -28, 4)
            page:SetParent(sf)
            page:SetFrameStrata(win:GetFrameStrata())
            sf:SetScrollChild(page)
            holder[page] = sf
        end
        page:SetSize(650, math.max(200, tonumber(page.contentH) or 900))
        return holder[page]
    end
    local function Build()
        win = CreateFrame("Frame", "WatchXSettings", UIParent)
        win:SetSize(940, 720)
        win:SetFrameStrata("HIGH")   -- (popups, menus and WatchX's other windows open above it)
        win:SetToplevel(true)
        win:SetClampedToScreen(true)
        win:SetMovable(true)
        win:EnableMouse(true)
        win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart", win.StartMoving)
        win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePoint(self, "settingsPoint") end)
        LoadPoint(win, "settingsPoint", { "CENTER", "CENTER", 0, 20 })
        -- the window: the slate, a darker strip on top (the name, the search, the buttons) and down the left (the
        -- pages), thin lines between
        local C = ns.C
        local wt = Window(win, "")
        wt:Hide()
        tinsert(UISpecialFrames, "WatchXSettings")
        local head = CreateFrame("Frame", nil, win)
        head:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -1)
        head:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -1)
        head:SetHeight(49)
        local hb = ns.RoundBox(head, 9)
        hb:Fill(C.bar[1], C.bar[2], C.bar[3], 1)
        local sq = head:CreateTexture(nil, "BACKGROUND", nil, 1)   -- (its lower corners square: the line runs under them)
        sq:SetPoint("BOTTOMLEFT"); sq:SetPoint("BOTTOMRIGHT"); sq:SetHeight(10)
        sq:SetColorTexture(C.bar[1], C.bar[2], C.bar[3], 1)
        win.head = head
        local tile = CreateFrame("Frame", nil, head)
        tile:SetSize(28, 28)
        tile:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -11)
        local tb = ns.RoundBox(tile, 7)
        tb:Fill(C.accent[1], C.accent[2], C.accent[3], 0.15)
        local eye = ns.Icon(tile, "eye", 17, C.accent, "OVERLAY")
        eye:SetPoint("CENTER")
        local title = head:CreateFontString(nil, "OVERLAY")
        ns.Font(title, "bold", 15)
        title.wxFont = true
        title:SetTextColor(C.text[1], C.text[2], C.text[3])
        title:SetPoint("LEFT", tile, "RIGHT", 10, 0)
        title:SetText("WatchX")
        local ver = CreateFrame("Frame", nil, head)
        local by = ver:CreateFontString(nil, "OVERLAY")
        ns.Font(by, "regular", 11)
        by.wxFont = true
        by:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        by:SetText(tostring(ns.GetVersion and ns.GetVersion() or "?"))
        by:SetPoint("CENTER")
        ver:SetSize(math.max(30, (tonumber(by:GetStringWidth()) or 30) + 12), 18)
        ver:SetPoint("LEFT", title, "RIGHT", 8, 0)
        local vb = ns.RoundBox(ver, 5)
        vb:Fill(0, 0, 0, 0)
        vb:Edge(C.btnEdge[1], C.btnEdge[2], C.btnEdge[3], 1)
        -- the buttons on the right: the close x, minimize, four with an icon (export, what's new, the guide, share), the
        -- profile and Unlock bars
        local x = CloseX(win)
        x:SetFrameLevel(head:GetFrameLevel() + 1)   -- (over the strip: its light under the mouse round too)
        x:ClearAllPoints()
        x:SetPoint("TOPRIGHT", win, "TOPRIGHT", -11, -12)
        -- (the buttons on the strip itself: a level above it – on its level the game may draw the strip's plain fill
        -- over their round corners)
        local function IconButton(icon, fn)
            local bt = Button(head, "", 28, 28, fn)
            bt.icon = ns.Icon(bt, icon, 15, C.text, "OVERLAY")
            bt.icon:SetPoint("CENTER")
            return bt
        end
        win.min = IconButton("minus", function() ns.MinimizeWindow(not win.minimized) end)
        win.min:SetPoint("RIGHT", x, "LEFT", -6, 0)
        win.min:SetScript("OnEnter", function(self)
            Tip(self, win.minimized and "Show all" or "Minimize", win.minimized and "Shows the whole window again." or "Shrinks the window to its top line.")
        end)
        win.min:SetScript("OnLeave", GameTooltip_Hide)
        win.exp = IconButton("swap", function() ns.ShowExport() end)
        win.exp:SetPoint("RIGHT", win.min, "LEFT", -14, 0)
        win.exp:SetScript("OnEnter", function(self)
            Tip(self, "Export / import", "All of WatchX as one text for all your characters: your settings, the "
                .. "alert profiles, the Enemies history, KOS and bounties. Keep it safe or move it to another PC.")
        end)
        win.exp:SetScript("OnLeave", GameTooltip_Hide)
        win.news = IconButton("gift", function() if ns.ShowNews then win:Hide(); ns.ShowNews() end end)
        win.news:SetPoint("RIGHT", win.exp, "LEFT", -6, 0)
        win.news:SetScript("OnEnter", function(self) Tip(self, "What's new", "What changed in this version. It opens by itself once after an update. Also /wx new.") end)
        win.news:SetScript("OnLeave", GameTooltip_Hide)
        -- the setup guide again (the first-start pages: what each part is, and ticks for it)
        win.guide = IconButton("compass", function() if ns.ShowWizard then win:Hide(); ns.ShowWizard() end end)
        win.guide:SetPoint("RIGHT", win.news, "LEFT", -6, 0)
        win.guide:SetScript("OnEnter", function(self) Tip(self, "Setup guide", "A page for each part of WatchX that says what it does, with ticks to turn it on or off. Also /wx setup.") end)
        win.guide:SetScript("OnLeave", GameTooltip_Hide)
        -- tell others about WatchX: a line in say, guild, party or raid
        win.share = IconButton("horn", function() ns.AdvertMenu(win.share) end)
        win.share:SetPoint("RIGHT", win.guide, "LEFT", -6, 0)
        win.share:SetScript("OnEnter", function(self)
            Tip(self, "Share WatchX", "Tell others about WatchX. Pick say, guild or your group, and this line is sent there:", "|cffffffff" .. ns.ADVERT .. "|r")
        end)
        win.share:SetScript("OnLeave", GameTooltip_Hide)
        -- this character's profile (all the settings and bars): use another, copy one into it, a new one (Profiles.lua)
        win.prof = Button(head, "Profile", 132, 28, function(self) if ns.Setups then ns.Setups.ToggleMenu(self) end end)
        win.prof:SetPoint("RIGHT", win.share, "LEFT", -14, 0)
        win.prof:SetScript("OnEnter", function(self) if ns.Setups then ns.Setups.Tip(self) end end)
        win.prof:SetScript("OnLeave", GameTooltip_Hide)
        if ns.Setups then ns.Setups.PaintButton(win.prof) end
        -- Unlock / Lock the bars, right here (the window stays open)
        win.lock = Button(head, "Unlock bars", 112, 28, function()
            if ns.IsMoving and ns.IsMoving() then ns.StopMove() else ns.StartMove(true) end
        end)
        win.lock:SetPoint("RIGHT", win.prof, "LEFT", -6, 0)
        win.lock:SetScript("OnEnter", function(self)
            Tip(self, (ns.IsMoving and ns.IsMoving()) and "Lock bars" or "Unlock bars",
                "Drag the bars and icons to move them, and resize them by the bottom edge or the mouse wheel. "
                .. "While you do, this window shrinks to its top line and fades until you point at it.")
        end)
        win.lock:SetScript("OnLeave", GameTooltip_Hide)
        function ns.PaintLockButton()
            local on = ns.IsMoving and ns.IsMoving()
            SetButtonText(win.lock, on and "|cff4fc88aLock bars|r" or "Unlock bars")
        end
        ns.PaintLockButton()
        local line = win:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -50)
        line:SetPoint("TOPRIGHT", win, "TOPRIGHT", -1, -50)
        -- the list of pages: grouped, each with its line icon, and a dot (on / off) for a part with a switch
        local ICON = { main = "eye", alerts = "scan", enemies = "users", plates = "plate", enemycds = "clock", kos = "cross",
            planner = "clip", avoid = "ban", bg = "flag", resources = "heart", castbar = "zap", swing = "sword", shield = "shield",
            range = "target", flow = "up", gear = "shirt", combo = "dots", seals = "shield", procs = "spark", sell = "portal", restock = "bag",
            level = "trend", buffs = "bell", rebuff = "refresh", ranks = "layers", journal = "book", legacy = "crown", guildmap = "map", auto = "check", whispers = "msg" }
        local nav = CreateFrame("Frame", nil, win)
        win.nav, win.line = nav, line
        nav:SetPoint("TOPLEFT", win, "TOPLEFT", 1, -51)
        nav:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 1, 1)
        nav:SetWidth(212)
        local nb = ns.RoundBox(nav, 9)
        nb:Fill(C.bar[1], C.bar[2], C.bar[3], 1)
        local nsq = nav:CreateTexture(nil, "BACKGROUND", nil, 1)   -- (only its lower left corner round)
        nsq:SetPoint("TOPLEFT"); nsq:SetPoint("TOPRIGHT"); nsq:SetHeight(10)
        nsq:SetColorTexture(C.bar[1], C.bar[2], C.bar[3], 1)
        local nsq2 = nav:CreateTexture(nil, "BACKGROUND", nil, 1)
        nsq2:SetPoint("TOPRIGHT"); nsq2:SetPoint("BOTTOMRIGHT"); nsq2:SetWidth(10)
        nsq2:SetColorTexture(C.bar[1], C.bar[2], C.bar[3], 1)
        local vline = nav:CreateTexture(nil, "ARTWORK")
        vline:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
        vline:SetWidth(1)
        vline:SetPoint("TOPRIGHT", nav, "TOPRIGHT", 0, 0)
        vline:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", 0, 0)
        win.navButtons = {}
        local y = -8
        local nPages, nGroups = 0, 0
        for _, it in ipairs(NAV) do
            if it.group then nGroups = nGroups + 1 elseif not (it.only and not it.only()) then nPages = nPages + 1 end
        end
        local GROUP = 23
        local ROW = math.max(17, math.min(26, math.floor((669 - 16 - nGroups * GROUP) / math.max(1, nPages))))   -- (all fit)
        for _, it in ipairs(NAV) do
            if it.only and not it.only() then   -- (a page for another class: not in the list – the combo points, the portal seller)
            elseif it.group then
                if y < -8 then   -- (a thin line between groups)
                    local sep = nav:CreateTexture(nil, "ARTWORK")
                    sep:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
                    sep:SetHeight(1)
                    sep:SetPoint("TOPLEFT", nav, "TOPLEFT", 16, y - 4)
                    sep:SetPoint("TOPRIGHT", nav, "TOPRIGHT", -16, y - 4)
                end
                y = y - 9
                local h = nav:CreateFontString(nil, "OVERLAY")
                ns.Font(h, "semibold", 10)
                h.wxFont = true
                h:SetPoint("TOPLEFT", nav, "TOPLEFT", 16, y)
                h:SetText(it.group)
                h:SetTextColor(C.dim[1], C.dim[2], C.dim[3])
                y = y - (GROUP - 9)
            else
                local b = CreateFrame("Button", nil, nav)
                b:SetSize(196, ROW)
                b:SetPoint("TOPLEFT", nav, "TOPLEFT", 8, y)
                b.sel = ns.RoundBox(b, 6)
                b.sel:Fill(C.accent[1], C.accent[2], C.accent[3], 0.13)
                b.sel:SetShown(false)
                b.bar = b:CreateTexture(nil, "ARTWORK")   -- (kept for the old call sites: not shown)
                b.bar:Hide()
                local hl = ns.RoundBox(b, 6, "HIGHLIGHT")
                hl:Fill(1, 1, 1, 0.045)
                b.icon = ns.Icon(b, ICON[it[1]] or "eye", 16, C.muted)
                b.icon:SetPoint("LEFT", b, "LEFT", 8, 0)   -- (in line with the group's name over it)
                b.text = b:CreateFontString(nil, "OVERLAY")
                b.text.wxFont = true
                b.text:SetFontObject(ns.FontObj("GameFontHighlight"))
                b.text:SetPoint("LEFT", b.icon, "RIGHT", 9, 0)
                b.text:SetPoint("RIGHT", b, "RIGHT", -24, 0)   -- (never into the dot)
                b.text:SetJustifyH("LEFT")
                b.text:SetWordWrap(false)
                b.text:SetText(it[2])
                b.key = it[1]
                if it.on then   -- (a part with a switch: on or off at a glance)
                    b.on = it.on
                    b.dot = b:CreateTexture(nil, "OVERLAY")
                    b.dot:SetTexture(ns.UIM .. "circle")
                    b.dot:SetSize(7, 7)
                    b.dot:SetPoint("RIGHT", b, "RIGHT", -10, 0)
                end
                b:SetScript("OnClick", function() ns.OpenWindow(it[1]) end)
                b:SetScript("OnEnter", function(self)
                    local state = self.on and (self.isOn and "|cff4fc88aOn|r" or "|cff999999Off. Its switch is at the top of its page.|r") or nil
                    Tip(self, it[2], it.tip .. (state and ("\n" .. state) or ""))
                end)
                b:SetScript("OnLeave", GameTooltip_Hide)
                win.navButtons[#win.navButtons + 1] = b
                y = y - ROW
            end
        end
        content = CreateFrame("Frame", nil, win)
        content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 8, -6)
        content:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -8, 8)
        ns.BuildSettingsSearch(nav)   -- (a search box on top: any setting on any page – its list where the pages are)
        win:Hide()
    end
    -- Search: any setting on any page – a word or two ("combo colour", "sound"), the matches listed in place of the
    -- page; click one (or Enter: the first) and its page opens there, scrolled to it, the line lit up a moment. What
    -- the pages say is read once when you search (all of them are built at login), again after the window was shut.
    function ns.BuildSettingsSearch(nav)
        assert(content, "the settings' content frame before its search")
        local C = ns.C
        local box = CreateFrame("EditBox", nil, win.head or nav)   -- (in the top strip: a field with a magnifier)
        box:SetSize(204, 28)   -- (clear of Unlock bars)
        box:SetPoint("TOPLEFT", win, "TOPLEFT", 230, -11)
        box:SetAutoFocus(false)
        box:SetMaxLetters(40)
        box:SetFontObject(ns.FontObj("GameFontHighlight"))
        box.wxFont = true
        if box.SetTextInsets then box:SetTextInsets(30, 22, 0, 0) end
        local fb = ns.RoundBox(box, 7)
        fb:Fill(C.field[1], C.field[2], C.field[3], 1)
        fb:Edge(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
        box.wxField = true
        local glass = ns.Icon(box, "search", 14, C.muted, "OVERLAY")
        glass:SetPoint("LEFT", box, "LEFT", 10, 0)
        box.hint = box:CreateFontString(nil, "OVERLAY")
        box.hint:SetFontObject(ns.FontObj("GameFontDisable"))
        box.hint.wxFont = true
        box.hint:SetPoint("LEFT", box, "LEFT", 30, 0)
        box.hint:SetText("Search every setting")
        box.clear = ClearX(box)
        win.search = box
        local res = CreateFrame("Frame", nil, content)
        res:SetAllPoints(content)
        res:Hide()
        win.results = res
        res.head = res:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        res.head:SetPoint("TOPLEFT", res, "TOPLEFT", 16, -14)
        res.empty = res:CreateFontString(nil, "OVERLAY", "GameFontDisable")
        res.empty:SetPoint("TOPLEFT", res, "TOPLEFT", 16, -42)
        res.empty:SetText("Nothing found. Try another word, or fewer words.")
        res.rows, res.offset = {}, 0
        local ROWS, RH = 24, 22
        for i = 1, ROWS do
            local r = CreateFrame("Button", nil, res)
            r:SetHeight(RH)
            r:SetPoint("TOPLEFT", res, "TOPLEFT", 8, -38 - (i - 1) * RH)
            r:SetPoint("RIGHT", res, "RIGHT", -12, 0)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(ns.Tone(1, 0.82, 0.25, 0.12))
            r.page = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            r.page:SetPoint("RIGHT", r, "RIGHT", -8, 0)
            r.page:SetJustifyH("RIGHT")
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r.text:SetPoint("LEFT", r, "LEFT", 8, 0)
            r.text:SetPoint("RIGHT", r.page, "LEFT", -12, 0)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            r:SetScript("OnClick", function(self) if self.e then ns.SettingsGo(self.e) end end)
            res.rows[i] = r
        end
        res:EnableMouseWheel(true)
        res:SetScript("OnMouseWheel", function(_, d) res.offset = res.offset - d * 4; ns.SettingsPaintResults() end)
        -- the line found: lit up a moment, then fading (the game's own animation – nothing each frame)
        local fl = CreateFrame("Frame", nil, content)
        fl:Hide()
        fl.tex = fl:CreateTexture(nil, "BACKGROUND")
        fl.tex:SetAllPoints()
        fl.tex:SetColorTexture(ns.Tone(1, 0.82, 0.25, 0.3))
        fl.ag = fl:CreateAnimationGroup()
        local a = fl.ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(1.4); a:SetStartDelay(0.8)
        fl.ag:SetScript("OnFinished", function() fl:Hide() end)
        win.flash = fl
        local function Shown(on)
            if on then
                if not res:IsShown() then
                    for _, page in pairs(tabs) do page:Hide(); if holder[page] then holder[page]:Hide() end end
                    res.offset = 0
                    res:Show()
                end
                ns.SettingsPaintResults()
            elseif res:IsShown() then
                res:Hide()
                if win:IsShown() then ns.OpenWindow(win.current or "main") end
            end
        end
        win.searchShown = Shown
        box:SetScript("OnTextChanged", function(self)
            self.hint:SetShown(self:GetText() == "" and not self:HasFocus())
            self.clear:SetShown(self:GetText() ~= "")
            if self.t then self.t:Cancel() end
            self.t = C_Timer.NewTimer(0.12, function()
                self.t = nil
                res.offset = 0
                Shown(ns.Trim(self:GetText() or "") ~= "")
            end)
        end)
        box:SetScript("OnEditFocusGained", function(self)
            self.hint:Hide()
            if ns.Trim(self:GetText() or "") ~= "" then Shown(true) end
        end)
        box:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
        box:SetScript("OnEnterPressed", function(self)
            local first = res.hits and res.hits[1]
            if first then ns.SettingsGo(first) else self:ClearFocus() end
        end)
        box:SetScript("OnEscapePressed", function(self)
            if self:GetText() ~= "" then self:SetText("") else self:ClearFocus() end
        end)
        win:HookScript("OnHide", function()   -- (shut: read again next time – what the pages say changes)
            win.index = nil
            box:ClearFocus()
            if ns.KeepSettingsPlace then ns.KeepSettingsPlace() end   -- (where you were: opened there next time)
        end)
    end
    -- every line the pages show (labels, hints, headings), once: { key, title, text, low, obj, n }
    function ns.SettingsIndex()
        if win.index then return win.index end
        local out, seen = {}, {}
        local SKIP = { settings = true, open = true, test = true, show = true, reset = true, normal = true }
        local function Clean(t)
            if type(t) ~= "string" then return nil end
            t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("\n", " ")
            return ns.Trim(t)
        end
        local function Add(key, title, text, obj)
            local low = text:lower()
            if seen[key .. "\1" .. low] then return end
            seen[key .. "\1" .. low] = true
            out[#out + 1] = { key = key, title = title, text = text, low = low, obj = obj, n = #out + 1 }
        end
        for _, it in ipairs(NAV) do if not it.group and not (it.only and not it.only()) then Add(it[1], it[2], it[2], nil) end end
        local function Walk(key, title, f, depth)
            if depth > 14 or f == win.results then return end
            for _, r in ipairs({ f:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == "FontString" and r:IsShown() then
                    local t = Clean(r:GetText())
                    if t and #t >= 3 and not SKIP[t:lower()] and not t:find("^[%d%s%.,%%/:+%-x×]+$") then Add(key, title, t, r) end
                end
            end
            for _, c in ipairs({ f:GetChildren() }) do
                if c.IsShown and c:IsShown() then Walk(key, title, c, depth + 1) end
            end
        end
        for _, it in ipairs(NAV) do
            local page = not it.group and not (it.only and not it.only()) and tabs[it[1]]
            if page then Walk(it[1], it[2], page, 0) end
        end
        win.index = out
        return out
    end
    -- every word in it (any order): the pages' names first, then a line that starts with it, then each page's order
    function ns.SettingsFind(q)
        local words = {}
        for w in tostring(q or ""):lower():gmatch("%S+") do words[#words + 1] = w end
        local hits = {}
        if #words == 0 then return hits end
        for _, e in ipairs(ns.SettingsIndex()) do
            local all = true
            for _, w in ipairs(words) do if not e.low:find(w, 1, true) then all = false break end end
            if all then hits[#hits + 1] = e end
        end
        local w1 = words[1]
        table.sort(hits, function(a, b)
            local pa, pb = a.obj == nil, b.obj == nil
            if pa ~= pb then return pa end
            local sa, sb = a.low:sub(1, #w1) == w1, b.low:sub(1, #w1) == w1
            if sa ~= sb then return sa end
            return a.n < b.n
        end)
        return hits
    end
    function ns.SettingsPaintResults()
        local res, box = win.results, win.search
        local q = ns.Trim(box:GetText() or "")
        local hits = ns.SettingsFind(q)
        res.hits = hits
        local rows = #res.rows
        res.offset = math.max(0, math.min(res.offset, #hits - rows))
        res.head:SetText(#hits > 0 and ((#hits == 1 and "1 match" or (#hits .. " matches")) .. " for \"" .. q .. "\"   |cff999999Click one, or press Enter for the first|r")
            or ("Search for \"" .. q .. "\""))
        res.empty:SetShown(#hits == 0)
        for i, r in ipairs(res.rows) do
            local e = hits[i + res.offset]
            r.e = e
            if e then
                r.text:SetText(e.obj and e.text or (ns.AccentCode() .. e.text .. "|r  |cffa0a0a0(page)|r"))
                r.page:SetText(e.title)
                r:Show()
            else
                r:Hide()
            end
        end
    end
    -- one found: its page, scrolled to it, the line lit up
    function ns.SettingsGo(e)
        win.search:ClearFocus()
        ns.OpenWindow(e.key)
        local obj = e.obj
        if not obj then return end
        win.scrollTok = (win.scrollTok or 0) + 1   -- (to that line, not where you were)
        C_Timer.After(0, function()
            local sf, p = nil, obj:GetParent()
            while p and p ~= UIParent and p ~= content do
                if p.GetObjectType and p:GetObjectType() == "ScrollFrame" then sf = p break end
                p = p:GetParent()
            end
            local child = sf and sf.GetScrollChild and sf:GetScrollChild()
            local ct, ot = child and child:GetTop(), obj:GetTop()
            if sf and ct and ot then
                local v = math.max(0, math.min(tonumber(sf:GetVerticalScrollRange()) or 0, ct - ot - 80))
                if sf.ScrollBar and sf.ScrollBar.SetValue then sf.ScrollBar:SetValue(v) else sf:SetVerticalScroll(v) end
            end
            local fl, host = win.flash, obj:GetParent()
            if not host then return end
            fl:SetParent(host)
            fl:SetFrameLevel((host:GetFrameLevel() or 1) + 5)
            fl:ClearAllPoints()
            fl:SetPoint("TOPLEFT", obj, "TOPLEFT", -6, 4)
            fl:SetPoint("BOTTOMRIGHT", obj, "BOTTOMRIGHT", 6, -4)
            fl.ag:Stop()
            fl:SetAlpha(1)
            fl:Show()
            fl.ag:Play()
        end)
    end
    -- /wx find <words>: the settings, searched
    function ns.SearchSettings(q)
        ns.OpenWindow(win and win.current or "main")
        win.search:SetText(q or "")
        if ns.Trim(q or "") ~= "" then win.searchShown(true) else win.search:SetFocus() end
    end
    function ns.RaiseWindow() if win and win:IsShown() and win.Raise then win:Raise() end end
    function ns.MinimizeWindow(on)
        if not win then return end
        local l, t = win:GetLeft(), win:GetTop()   -- (the top-left stays where it is)
        if l and t then
            win:ClearAllPoints()
            win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t)
        end
        win.minimized = on and true or false
        win:SetHeight(on and 50 or 720)
        win.nav:SetShown(not on)
        content:SetShown(not on)
        win.line:SetShown(not on)
        if win.min.icon then win.min.icon:SetTexture(ns.UIM .. (on and "i_chevron" or "i_minus")) end
        if l and t then SavePoint(win, "settingsPoint") end
    end
    -- Unlocked from here: the window out of the way – just its top line (Lock bars on it), faded until you point at
    -- it; locked again: as it was. (Looked at only while unlocked.)
    function ns.WindowAside(on)
        if not win then return end
        if on and win:IsShown() then
            if not win.minimized then ns.MinimizeWindow(true); win.asideMin = true end
            win.aside = true
            win:SetAlpha(0.5)
            win.asideT = 0
            win:SetScript("OnUpdate", function(self, el)
                self.asideT = self.asideT + el
                if self.asideT < 0.1 then return end
                self.asideT = 0
                self:SetAlpha(self:IsMouseOver() and 1 or 0.5)
            end)
        elseif not on and win.aside then
            win.aside = nil
            win:SetScript("OnUpdate", nil)
            win:SetAlpha(1)
            if win.asideMin then
                win.asideMin = nil
                if win.minimized then ns.MinimizeWindow(false) end
            end
        end
    end
    -- the page's scroll frame: its own, or the one it's put in here
    local function ScrollOf(page)
        if not page then return nil end
        if holder[page] then return holder[page] end
        if page.wxScroll == nil then
            page.wxScroll = false
            for _, c in ipairs({ page:GetChildren() }) do
                if c.GetObjectType and c:GetObjectType() == "ScrollFrame" then page.wxScroll = c break end
            end
        end
        return page.wxScroll or nil
    end
    local function ScrollTo(sf, v)
        v = math.max(0, math.min(tonumber(sf:GetVerticalScrollRange()) or 0, tonumber(v) or 0))
        if sf.ScrollBar and sf.ScrollBar.SetValue then sf.ScrollBar:SetValue(v) else sf:SetVerticalScroll(v) end
    end
    -- Where you were – the page and how far down it – kept as you leave it (another page, or the window shut), and
    -- opened there again next time, after a reload too ("Settings open where you left them").
    local function Resume() local d = db() return d ~= nil and d.settingsResume ~= false end
    local function KeepPlace()
        local d, key = db(), win and win.current
        if not (d and key and tabs[key]) then return end
        d.settingsLast = key
        local sf = ScrollOf(tabs[key])
        if sf then
            d.settingsScroll = type(d.settingsScroll) == "table" and d.settingsScroll or {}
            d.settingsScroll[key] = math.floor((tonumber(sf:GetVerticalScroll()) or 0) + 0.5)
        end
    end
    -- the page to open the settings on: the one you were on, else the first
    function ns.LastSettingsPage()
        if ns.EnsureSettings then ns.EnsureSettings() end   -- (the pages there to go back to)
        local d = db()
        local k = Resume() and d.settingsLast or nil
        if not (k and tabs[k]) then return "main" end
        for _, it in ipairs(NAV) do   -- (a page for another class – the profile's from your rogue: the first)
            if it[1] == k and it.only and not it.only() then return "main" end
        end
        return k
    end
    function ns.OpenSettingsLast() ns.OpenWindow(ns.LastSettingsPage()) end
    ns.KeepSettingsPlace = KeepPlace
    function ns.OpenWindow(key)
        if ns.EnsureSettings then ns.EnsureSettings() end   -- (its pages: made the first time)
        if not win then Build() end
        if win:IsShown() and win.current and win.current ~= key then KeepPlace() end   -- (leaving that page)
        if win.aside then ns.WindowAside(false) end
        if win.minimized then ns.MinimizeWindow(false) end
        if win.results and win.results:IsShown() then win.results:Hide() end
        if not tabs[key] then key = "main" end
        for k, page in pairs(tabs) do
            if k ~= key then page:Hide(); if holder[page] then holder[page]:Hide() end end
        end
        local page = tabs[key]
        if page then
            local h = Holder(page)
            if h == page then
                if page:GetParent() ~= content then
                    page:SetParent(content)
                    page:SetFrameStrata(win:GetFrameStrata())
                end
                page:ClearAllPoints()
                page:SetAllPoints(content)
            else
                h:Show()
            end
            page:Hide()
            page:Show()   -- (its OnShow fills it in)
            ns.Modernize(page)
            ns.PageCards(page)
        end
        for _, b in ipairs(win.navButtons) do
            local on = b.key == key
            b.sel:SetShown(on)
            local c = on and ns.C.accent or ns.C.muted
            b.icon:SetVertexColor(c[1], c[2], c[3], 1)
            ns.Font(b.text, on and "semibold" or "medium", 13)
            local tw, room = tonumber(b.text:GetStringWidth()), tonumber(b.text:GetWidth())
            if tw and room and room > 0 and tw > room then ns.Font(b.text, on and "semibold" or "medium", 12) end   -- (a size down: never cut short)
            local t = on and ns.C.text or { 0.765, 0.788, 0.816 }
            b.text:SetTextColor(t[1], t[2], t[3])
        end
        ns.PaintNav()
        win.current = key
        win:Show()
        if win.Raise then win:Raise() end
        -- as far down as you were on it (at the top if you'd rather) – again a moment later, once it has its height
        local d = db()
        local sf = ScrollOf(page)
        if sf then
            local want = Resume() and type(d.settingsScroll) == "table" and tonumber(d.settingsScroll[key]) or 0
            ScrollTo(sf, want)
            local tok = (win.scrollTok or 0) + 1
            win.scrollTok = tok   -- (a jump to a line, after: it wins)
            if C_Timer then C_Timer.After(0, function() if win.scrollTok == tok and win.current == key and win:IsShown() then ScrollTo(sf, want) end end) end
        end
        if d then d.settingsLast = key end
    end
    function ns.SettingsShown() return win and win:IsShown() and win.current or nil end
    function ns.CloseWindow() if win then win:Hide() end end

    -- Esc > Options > AddOns > WatchX: what it is, and a button to the window
    function ns.BuildLanding()
        local land = CreateFrame("Frame", "WatchXLanding", UIParent)
        land.name = "WatchX"
        land:Hide()
        local logo = land:CreateTexture(nil, "ARTWORK")
        logo:SetSize(72, 72)
        logo:SetPoint("TOP", land, "TOP", -110, -40)
        logo:SetTexture(ns.Logo())
        local t = land:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        t:SetPoint("LEFT", logo, "RIGHT", 14, 4)
        t:SetText("WatchX")
        local v = land:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        v:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 2, -4)
        v:SetText("Version " .. tostring(ns.GetVersion and ns.GetVersion() or "?"))   -- ("Made by": in About only)
        local d = land:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        d:SetPoint("TOP", land, "TOP", 0, -132)
        d:SetWidth(520)
        d:SetSpacing(4)
        d:SetText("Keeps watch on the enemy players near you, with KOS, bounties and stealth warnings.\n"
            .. "Also a rare scan, XP boosts, buff warnings, rebuff icons and alerts on your phone.")
        local open = Button(land, "Open WatchX settings", 240, 30, function() ns.OpenSettingsLast() end)
        open:SetPoint("TOP", d, "BOTTOM", 0, -24)
        local h = land:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("TOP", open, "BOTTOM", 0, -12)
        h:SetText("Or type /wx settings")
        ns.KeepModern(land)   -- (in the game's options: its words in Inter as it shows, like the window)
        return land
    end
end

local BuildSettings
-- the settings' pages, built once – the first time they're wanted (ns.OpenWindow, and anything that needs a page)
function ns.EnsureSettings()
    if ns.settingsBuilt ~= false then return end
    ns.settingsBuilt = true
    local ok, err = pcall(BuildSettings)
    if not ok then ns.Print("The settings page couldn't be built because of this error: " .. tostring(err)) end
    if ns.RefreshPvPOptions then ns.Safe("settings", ns.RefreshPvPOptions) end
end
function BuildSettings()
    -- Two pages here: the main one (the modules – PvP first – the look, general things) and "Alerts & scan"
    -- (the rare scan and how alerts look). Each scrolls when the window is too small: everything sits on "o",
    -- inside a scroll frame. The helpers below always add to the current "o" and "y".
    local W = 592            -- content width: everything stays inside it
    local L, COL2 = 20, 316  -- left edge, second column (the sizes)
    local o, y
    local function NewPage(globalName, name, titleText, subText)
        local pg = CreateFrame("Frame", globalName, UIParent)
        pg.name = name
        pg:Hide()
        local scroll = CreateFrame("ScrollFrame", nil, pg, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", pg, "TOPLEFT", 0, -4)
        scroll:SetPoint("BOTTOMRIGHT", pg, "BOTTOMRIGHT", -28, 4)
        local c = CreateFrame("Frame", nil, scroll)
        c:SetSize(650, 900)
        scroll:SetScrollChild(c)
        local title = c:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", c, "TOPLEFT", 16, -16)
        title:SetText(titleText)
        local sub = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText(subText)
        o, y = c, -46
        return pg, c
    end
    local page = NewPage("WatchXOptions", "WatchX", "WatchX", "Each part of WatchX with its own switch, PvP first")
    local mainO = o

    local fields, checks = {}, {}
    local chips   -- the watch list's names (Alerts & scan page)
    -- A section: a small heading in the accent, its settings in a card under it (as on every page).
    local function section(label)
        y = y - 8
        ns.SectionHead(o, L, y, label)
        y = y - 22
    end

    -- A text field: its name and what it's for on the left, the box on the right (extraW: room for a button after
    -- it, the caller's). The row's height is the caller's: y moves on by it (returned second).
    local function field(key, label, tip, boxW, hint, extraW, load, store)
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, label, hint, boxW + 8 + (extraW or 0))
        local e = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
        e:SetSize(boxW, 20)
        e:SetPoint("TOPRIGHT", o, "TOPLEFT", right - 2 - (extraW or 0), cy - 3)   -- (its field: 6 out on the left, 2 on the right)
        e:SetAutoFocus(false)
        e:SetMaxLetters(512)
        e:SetFontObject("ChatFontNormal")
        e:SetScript("OnEscapePressed", e.ClearFocus)
        e:SetScript("OnEnterPressed", e.ClearFocus)
        e:SetScript("OnEditFocusLost", function(self) self:SetCursorPosition(0) end)
        e:SetScript("OnEnter", function(self) Tip(self, label, tip) end)
        e:SetScript("OnLeave", GameTooltip_Hide)
        e.Load = function(self) self:SetText(load and load() or db()[key] or ""); self:SetCursorPosition(0) end
        e.Store = function(self)
            if store then store(ns.Trim(self:GetText())) else db()[key] = ns.Trim(self:GetText()) end
        end
        if store then   -- a list: stored when you leave the box or press Enter, not on every letter
            e:SetScript("OnEnterPressed", function(self) self:Store(); self:Load(); self:ClearFocus() end)
            e:SetScript("OnEditFocusLost", function(self) self:Store(); self:Load() end)
        else
            e:SetScript("OnTextChanged", function(self, user) if user then self:Store() end end)
        end
        fields[#fields + 1] = e
        return e, rowH, right, cy
    end

    -- A switch: its name, what it does under it, the switch on the right (one column: they all end on one line).
    local function check(label, hint, get, set)
        local cb, name, rowH = ns.SwitchRow(o, L - 4, y + 2, label, hint)
        cb.get = get
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            self:SetChecked(get())
            if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
            if ns.RefreshUI then ns.RefreshUI() end
        end)
        checks[#checks + 1] = cb
        y = y - rowH
    end


    -- A module: its switch at the right, its name and what it is under it (as in the setup guide), and a button to
    -- its own page just left of the switch (the text that much narrower).
    local function module(label, hint, get, set, open, btnText)
        local bw = type(btnText) == "table" and 130 or 100
        local x = L - 4
        local cb, name, rowH = ns.SwitchRow(o, x, y + 2, label, hint, nil, open and (544 - 12 - bw - 20) or nil)
        cb.get = get
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            self:SetChecked(get())
            if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
            if ns.RefreshUI then ns.RefreshUI() end
        end)
        checks[#checks + 1] = cb
        if open then   -- (its page – or, with a pick { title, opts, get, set }, a choice that says what's chosen)
            local bt
            bt = Button(o, type(btnText) == "function" and btnText() or (btnText and "" or "Settings »"), bw, 26, function()
                open()
                if type(btnText) == "function" then SetButtonText(bt, btnText()) end
            end)
            if type(btnText) == "table" then ns.PickButton(bt, btnText[1], btnText[2], btnText[3], btnText[4])
            elseif btnText then bt:HookScript("OnShow", function() SetButtonText(bt, btnText()) end) end
            -- (its right edge 12 short of the switch, level with it)
            bt:ClearAllPoints()
            bt:SetPoint("TOPRIGHT", o, "TOPLEFT", x + 544 + 16 - 12, y + 1)
        end
        y = y - rowH
    end
    local function openAlerts() ns.OpenAlertSettings() end

    section("PVP")
    module("Enemies list", "Enemy players near you, with KOS and stealth warnings",
        function() return db().nearby end, function(v) ns.SetNearby(v) end, function() ns.OpenNearbySettings() end)
    module("Nameplates", "Class, healer and KOS icons on enemy players' nameplates",
        function() return db().plateIcons == true end, function(v) db().plateIcons = v; ns.UpdatePlates() end,
        function() ns.OpenNearbySettings("plates") end)
    module("Enemy cooldowns", "A bar of the big cooldowns enemies have used, like Blind or Ice Block",
        function() return db().enemyCds ~= false end, function(v) if ns.EnemyCds then ns.EnemyCds.Set(v) else db().enemyCds = v end end,
        function() ns.OpenWindow("enemycds") end)
    module("WANTED bounties", "A reward and a note on an enemy player, shared with your guild and friends",
        function() return db().wantedOn ~= false end, function(v) db().wantedOn = v end,
        function() ns.OpenNearbySettings("kos") end)
    module("PvP planner bar", "Your PvP rank and how many battlegrounds are left. Click it for the planner.",
        function() return db().planBar ~= false end, function(v) db().planBar = v; if ns.RefreshPlanBar then ns.RefreshPlanBar() end end,
        function() ns.OpenWindow("planner") end)

    section("YOUR BARS")
    module("Health & power", "Your health and mana mid-screen, with regen ticks and the 5-second rule",
        function() return db().resBar == true end, function(v) db().resBar = v; if ns.RefreshResources then ns.RefreshResources() end end,
        function() ns.OpenWindow("resources") end)
    if select(2, UnitClass("player")) == "DRUID" then
        module("Mana in forms (druid)", "A small mana bar while you're in bear or cat form",
            function() return db().druidMana ~= false end, function(v) db().druidMana = v; if ns.RefreshResources then ns.RefreshResources() end end,
            function() ns.OpenWindow("resources") end)
    end
    module("Cast bar", "Your casts with icon, name, time and latency",
        function() return db().castBar == true end, function(v) db().castBar = v; if ns.RefreshCast then ns.RefreshCast() end end,
        function() ns.OpenCastSettings() end)
    module("Swing timer", "A bar that fills up to your next melee swing",
        function() return db().swingTimer ~= false end, function(v) db().swingTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end,
        function() ns.OpenSwingSettings() end)
    module("Wand timer", "Your next wand shot, or Auto Shot for a hunter",
        function() return db().wandTimer ~= false end, function(v) db().wandTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end,
        function() ns.OpenSwingSettings() end)
    module("Shield", "How much damage your shields can still absorb, like Power Word: Shield",
        function() return db().shieldBar ~= false end, function(v) db().shieldBar = v; if ns.UpdateShield then ns.UpdateShield() end end,
        function() ns.OpenShieldSettings() end)
    module("Range", "How far away your target is, and whether your spells reach it",
        function() return db().plateRange ~= false end, function(v) db().plateRange = v; if ns.StartRange then ns.StartRange() end end,
        function() ns.OpenRangeSettings() end)
    module("Combat text", "Hits, heals, loot, XP and honor rising on screen, in place of the game's own",
        function() return db().flowOn == true end, function(v) if ns.Flow then ns.Flow.Set(v) end end,
        function() ns.OpenWindow("flow") end)
    module("Dispels", "A line mid-screen when you dispel something, or an enemy dispels you",
        function() return db().dispels ~= false end, function(v) db().dispels = v end,
        function() ns.OpenWindow("flow") end)
    module("Gear & trinkets", "Swap gear and trinkets from bars, with your sets and a trinket queue",
        function() return db().gearOn == true end, function(v) if ns.Gear then ns.Gear.Set(v) else db().gearOn = v end end,
        function() ns.OpenWindow("gear") end)
    module("Low health", "Pulses amber under 20% health and red under 10%",
        function() return db().lowHp ~= false end, function(v) db().lowHp = v; if ns.UpdateLowHP then ns.UpdateLowHP() end end,
        function() end,
        { "Low health shows as", { { "icon", "An icon" }, { "text", "The words" } }, function() return db().lowHpStyle == "text" and "text" or "icon" end,
          function(v) if ns.LowHPStyle then ns.LowHPStyle(v) else db().lowHpStyle = v end end })
    module("Eating & drinking timer", "Time left and the health or mana you'll get while you eat or drink",
        function() return db().eatTimer ~= false end, function(v) db().eatTimer = v; if ns.RefreshEating then ns.RefreshEating() end end)
    module("Well Fed timer", "Counts down to Well Fed while you eat buff food, even with the eating timer off",
        function() return db().eatFedTimer ~= false end, function(v) db().eatFedTimer = v; if ns.RefreshEating then ns.RefreshEating() end end)

    section("YOUR CLASS")
    module("Class procs", "Big text and icon mid-screen when a proc lights up, like Overpower",
        function() return db().procs ~= false end,
        function(v) db().procs = v; if ns.ProcScan then ns.Safe("procs", ns.ProcScan) end end, function() ns.OpenProcSettings() end)
    module("Buffs & procs", "Icons for your gear's procs, racial buffs and buffs you add, in a spot of their own",
        function() return db().procBuffs ~= false end,
        function(v) if v then db().procBuffs = nil else db().procBuffs = false end; if ns.ProcRewatch then ns.ProcRewatch() end; if ns.ProcLayout then ns.ProcLayout() end end,
        function() ns.OpenProcSettings() end)
    module("Cooldown ready", "A spell's icon pops up mid-screen when its cooldown is over",
        function() return db().cdPulse ~= false end, function(v) db().cdPulse = v; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end,
        function() ns.OpenProcSettings() end)
    module("Buffs from others", "Its icon mid-screen and a sound when someone gives you Innervate, Blessing of Protection and the like",
        function() return db().bigBuffs ~= false end, function(v) db().bigBuffs = v end)
    module("Right-click scrolls (mage)", "Right-click a \"Scroll: …\" in your bags to cast Comprehend Scroll on it",
        function() return db().comprehendClick ~= false end, function(v) db().comprehendClick = v end)
    module("Purple scrolls in your bags", "Gives every \"Scroll: …\" in your bags a light purple edge",
        function() return db().scrollMark ~= false end, function(v) db().scrollMark = v; if ns.MarkScrolls then ns.Safe("scrolls", ns.MarkScrolls) end end)
    module("Prices in tooltips", "SELL ON AH or VENDOR, whichever pays more. With Scan, Buy and Sell at the auction house",
        function() return db().priceTips ~= false end, function(v) if ns.Prices then ns.Prices.Set(v) else db().priceTips = v end end,
        function() end, { "At the auction house", { { "sell", "Open Sell" }, { "buy", "Open Buy" }, { "none", "Open nothing" } },
            function() return db().ahOpen or "sell" end, function(v) db().ahOpen = v end })
    module("Right-click lockboxes (rogue)", "Right-click a locked box in your bags for Pick Lock, then again to open it",
        function() return db().pickLockClick ~= false end, function(v) db().pickLockClick = v end)
    module("Teleports & portals (mage)", "A button with all your teleports and portals. Type /wx ports macro for a macro.",
        function() return db().portsButton ~= false end, function(v) db().portsButton = v; if ns.RefreshPorts then ns.RefreshPorts() end end)
    module("Restock", "Buys your reagents, poisons and other items up to your max at a vendor",
        function() return db().restockOn == true end, function(v) db().restockOn = v end,
        function() ns.OpenWindow("restock") end)
    module("Portal seller (mage)", "While you sell, lists players asking for a portal in chat",
        function() return db().sellOn ~= false end,
        function(v) db().sellOn = v; if not v and ns.Sell then ns.Sell.SetSelling(false, true) end end,
        function() ns.OpenWindow("sell") end)

    section("LEVELING")
    module("XP boosts", "Icons for rested, XP food, the sleeping bag and more, below max level",
        function() return db().levelHelper ~= false end,
        function(v) db().levelHelper = v; if ns.RefreshLevel then ns.RefreshLevel() end end,
        function() ns.OpenLevelSettings() end)
    module("Buff warnings", "A warning mid-screen before a buff runs out, and when it's gone",
        function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end,
        function() ns.OpenBuffSettings() end)
    module("Rebuff icons", "An icon for each of your buffs that's missing, click it to cast",
        function() return db().rebuffOn ~= false end,
        function(v) db().rebuffOn = v; if ns.RefreshRebuff then ns.Safe("rebuff icons", ns.RefreshRebuff) end end,
        function() ns.OpenWindow("rebuff") end)
    module("Spell ranks", "When you learn a new rank, asks to put it on your action bars",
        function() return db().rankCheck ~= false end, function(v) db().rankCheck = v; if v and ns.Ranks then ns.Ranks.Check("learn") end end,
        function() ns.OpenWindow("ranks") end)
    module("Sleeping bag & campfire", "While you camp, the sleeping bag's stacks and the campfire's time left",
        function() return db().campTimer ~= false end, function(v) db().campTimer = v; if ns.RefreshEating then ns.RefreshEating() end end)
    module("Journal", "Your dungeon runs, how many this hour, and every copper in and out",
        function() return db().journalRuns ~= false or db().journalGold ~= false end,
        function(v) db().journalRuns = v; db().journalGold = v; if ns.Journal then ns.Safe("journal", ns.Journal.Check) end end,
        function() ns.OpenWindow("journal") end)
    module("Liminal Passage", "Finds someone resting in a town, so your Liminal Passage scroll can take you there",
        function() return db().liminalOn ~= false end, function(v) db().liminalOn = v; if not v and WatchXLiminal then WatchXLiminal:Hide() end end,
        function() if ns.Liminal then ns.Liminal.Open() end end, function() return "Open" end)

    section("ALERTS & SCAN")
    module("Rare scan", "Looks for rare mobs and names you add, with a big target button when one shows up",
        function() return db().scanOn ~= false end, function(v) ns.SetScan(v) end, openAlerts)
    module("Phone alerts", "Alerts on your phone by ntfy or Discord. Pick which ones under Sent to your phone",
        function() return db().whisper and true or false end, function(v) db().whisper = v end, openAlerts)
    module("Attacked while idle or AFK", "An alert on screen and to your phone when you're attacked while idle or AFK",
        function() return db().attackAlert end, function(v) db().attackAlert = v end)
    module("AFK logout warning", "An alert 5 minutes before the game logs you out for being AFK",
        function() return db().afkWarn end, function(v) db().afkWarn = v end)

    section("GUILD & CHAT")
    module("Guild on the map", "Guild members with WatchX as dots on your map, and you on theirs",
        function() return db().guildMap ~= false end, function(v) if ns.SetGuildMap then ns.SetGuildMap(v) else db().guildMap = v end end,
        function() ns.OpenWindow("guildmap") end)
    module("Auto accept", "Invites from friends and guild, summons and resurrection, without a click",
        function() return ns.Auto ~= nil and ns.Auto.Any() end, function(v) if ns.Auto then ns.Auto.SetAll(v) end end,
        function() ns.OpenWindow("auto") end)
    module("Chat window", "Your whispers, guild chat and friends in one window",
        function() return db().whispersOn ~= false end,
        function(v) db().whispersOn = v; if not v and WatchXWhispers then WatchXWhispers:Hide() end; if ns.Whispers then ns.Whispers.RefreshButton() end end,
        function() ns.OpenWindow("whispers") end)

    section("MINIMAP & THE GAME")
    module("WatchX's minimap button", "Click it for the Enemies window, right-click for the settings",
        function() return not db().minimap.hide end, function(v) ns.SetMinimapShown(v) end)
    module("Minimap buttons in one", "Gathers the other minimap buttons under WatchX's icon. Shift-drag one to take it out.",
        function() return db().mapGather == true end, function(v) if ns.MapButtons then ns.MapButtons.Set(v) else db().mapGather = v end end)
    module("Herbs and ores near you", "A mark over the herb, ore or quest thing near you, if you can use it",
        function() return db().nearGlow ~= false end, function(v) if ns.GameSync then ns.GameSync.SetNear(v) else db().nearGlow = v and true or false end end)
    module("Arrows over quest mobs", "The same arrow over each mob your quests need, so you see them from afar",
        function() return db().questMobMarks ~= false end,
        function(v) if ns.GameSync then ns.GameSync.SetQuestMobs(v) else db().questMobMarks = v and true or false end end)
    module("The whole map", "The world map shows the parts of each zone you haven't explored yet too",
        function() return db().mapReveal ~= false end,
        function(v) if ns.MapReveal then ns.MapReveal.Set(v) else db().mapReveal = v end end,
        function() end, { "The parts you haven't explored", { { "dim", "A little darker" }, { "same", "Like the rest" } },
            function() return db().mapRevealDim == false and "same" or "dim" end,
            function(v) if ns.MapReveal then ns.MapReveal.SetDim(v == "dim") else db().mapRevealDim = v == "dim" and nil or false end end })
    module("Flight masters on the map", "Your side's flight masters on the world map, grey where you haven't found them yet",
        function() return db().mapTaxi ~= false end,
        function(v) if ns.MapReveal then ns.MapReveal.SetTaxi(v) else db().mapTaxi = v end end)
    module("Move the game's windows", "Drag the game's windows by the title and they stay. Shift-right-click puts one back.",
        function() return db().moveWindows == true end, function(v) if ns.SetMoveWindows then ns.SetMoveWindows(v) else db().moveWindows = v end end,
        function() if ns.SnapBackWindows then ns.SnapBackWindows() end end, function() return "Snap back" end)
    module("Bags where you put them", "Drag the game's bags by the title and they open there next time",
        function() return db().bagMove == true end, function(v) if ns.BagsSet then ns.BagsSet(v) else db().bagMove = v end end)
    module("The game's settings follow you", "The game's interface options, like nameplates and camera, stay the same on all your PCs",
        function() return db().gameSync ~= false end, function(v) if ns.GameSync then ns.GameSync.Set(v) else db().gameSync = v end end)
    module("Clear view", "Turns off weather, fog, screen glow, sun shafts and camera shake",
        function() return db().clearView == true end, function(v) if ns.GameSync then ns.GameSync.SetClear(v) else db().clearView = v or nil end end)
    module("Performance graph", "Frame rate, WatchX and all addons over time, to look up a stutter afterwards. See it with /wx perf",
        function() return db().perfOn == true end, function(v) if ns.Perf then ns.Perf.Set(v) else db().perfOn = v or nil end end,
        function() if ns.Perf then ns.Perf.Command() end end, function() return "Show" end)


    section("LOOK")
    do   -- WoW Forever's gold, the old Classic Era UI's silver, or dark (after a reload) – a choice like the others
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Look", ns.ThemeAuto() == "era"
            and "Silver is the default with the game's classic look. Shows after a reload."
            or "Gold or silver on black. Dark darkens the game too, Slate is blue. Shows after a reload.", 180)
        local b = Button(o, "", 180, 26)
        b:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        local opts = {}
        for _, key in ipairs(ns.THEME_ORDER) do opts[#opts + 1] = { key, ns.THEMES[key].label } end
        ns.PickButton(b, "Look", opts, ns.ThemeName, function(v) ns.SetTheme(v) end)
        ns.lookButton = b
        y = y - rowH
    end
    module("WatchX's own icons", "KOS, bounty and kill icons in WatchX's style, in place of the game's",
        function() return db().gameIcons ~= true end, function(v)
            db().gameIcons = (not v) or nil
            ns.UseIcons()
            if ns.RefreshHistory then ns.RefreshHistory() end
        end)
    module("The whole game dark too", "With the Dark look, the game's own bars, frames, chat and bags turn grey too",
        function() return db().darkGame ~= false end, function(v) if ns.SetDarkGame then ns.SetDarkGame(v) else db().darkGame = v end end)
    module("Settings open where you left them", "Opens on the page and spot you were at, even after a reload",
        function() return db().settingsResume ~= false end, function(v) db().settingsResume = v end)

    section("SIZE")
    local sizeTexts = {}
    do
        -- a click bigger or smaller (10 %), for when dragging the bottom edge is fiddly – a MacBook's small screen
        -- two columns: the second's steppers end where the switches do, the first's well short of the second's names
        local function sizeRow(label, key, tip, col2)
            if col2 then y = y + 34 end
            local x = col2 and COL2 or (L - 4)
            local right, name, rowH, cy = ns.CtrlRow(o, x, y + 2, label, nil, 108, col2 and (L - 4 + 544 - COL2) or 224)
            local st
            local function show()
                local v = 0
                for _, k in ipairs(key == "all" and ns.SIZE_KEYS or { key }) do v = math.max(v, ns.GetSize(k)) end
                st.val:SetText(key == "all" and "" or (math.floor(v * 100 + 0.5) .. "%"))
            end
            local function step(d)
                for _, k in ipairs(key == "all" and ns.SIZE_KEYS or { key }) do ns.SetSize(k, ns.GetSize(k) + d) end
                for _, fn in ipairs(sizeTexts) do fn() end
            end
            st = ns.Stepper(o, function(d) step(d * 0.1) end)
            st:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
            for _, b in ipairs({ st.minus, st.plus }) do
                b:SetScript("OnEnter", function(self) Tip(self, label, tip) end)
                b:SetScript("OnLeave", GameTooltip_Hide)
            end
            if key == "all" then local A = ns.C.accent; name:SetTextColor(A[1], A[2], A[3]) end   -- (all of them: in the accent)
            sizeTexts[#sizeTexts + 1] = show
            y = y - rowH
        end
        sizeRow("Mini bar", "miniScale", "The mini bar, and the Enemies list, XP bar and red alert when they hang under it.")
        sizeRow("Enemies list", "nearbyScale", "The Enemies list. Under the mini bar it shares the mini bar's size, so this changes both.", true)
        sizeRow("XP bar", "xpBarScale", "The XP bar once you've moved it to its own spot. Under the mini bar or the XP boost icons it takes their size.")
        sizeRow("XP boost icons", "levelScale", "The rested, sleeping bag and XP food icons, and the +% box.", true)
        sizeRow("Rebuff icons", "rebuffScale", "The icons for buffs and poisons you're missing.")
        sizeRow("Everything", "all", "All of the above, 10% at a time. You can also type /wx size 150.", true)
    end

    local status   -- (the phone's line: under Phone, on the Alerts & scan page – where the phone is set up)

    -- Start over: the bars, or all the settings (your lists stay)
    section("START OVER")
    do
        local function reset(label, hint, text, popup)
            local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, label, hint, 150)
            local b = Button(o, text, 150, 26, function() StaticPopup_Show(popup) end)
            b:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
            y = y - rowH
        end
        reset("Bar layout", "Every bar back where it started, with its first size and look", "Reset bar layout", "WATCHX_RESETLAYOUT")
        reset("All settings", "Keeps KOS, enemies, bounties, notes, rares and phone setup", "Reset all settings", "WATCHX_RESETALL")
    end

    -- About: who made it (only here – not on every window), and a coffee if you like it
    section("ABOUT")
    do
        local _, _, rowH = ns.CtrlRow(o, L - 4, y + 2, "WatchX " .. tostring(ns.GetVersion and ns.GetVersion() or ""), "Made by " .. ns.AUTHOR, 0)
        y = y - rowH
        if ns.COFFEE_URL then
            local right, _, rh, cy = ns.CtrlRow(o, L - 4, y + 2, "Like WatchX? Buy me a coffee", "Click it, press Ctrl+C and paste it into your browser", 258)
            local box = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
            box:SetSize(250, 20)
            box:SetPoint("TOPRIGHT", o, "TOPLEFT", right - 2, cy - 3)   -- (its field: 6 out on the left, 2 on the right)
            box:SetAutoFocus(false)
            box:SetText(ns.COFFEE_URL)
            box:SetCursorPosition(0)
            box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
            box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(ns.COFFEE_URL); self:HighlightText() end end)
            box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
            y = y - rh
        end
    end

    local function OnShow()
        chips:Refresh()
        for _, fn in ipairs(sizeTexts) do fn() end
        for _, e in ipairs(fields) do e:Load() end
        for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end
        local d, A = db(), ns.AccentCode()
        status:SetText("Instant alerts: " .. (d.instant == false and "|cff808080off|r"
                or d.instantOK == false and "|cffff8040not working here, so the chat log is used (yellow bar)|r"
                or d.instantOK and "|cff40ff40working|r" or (A .. "press Send test to check|r"))
            .. "\n|cffa0a0a0Install the bridge once. Get " .. A .. "WatchX-Bridge.zip|cffa0a0a0 from " .. A .. ns.BRIDGE_URL
            .. "|cffa0a0a0, unzip it and double-click \"Install (Mac)\" or \"Install (Windows)\".|r")
    end


    page:SetScript("OnShow", function() OnShow(); ns.PageCards(mainO) end)
    o.contentH = -y + 40   -- (where its last card ends)
    o:SetHeight(-y + 70)   -- the whole page, for the scroll bar

    -- the second page: the rare scan and how alerts look
    local alertsPage = NewPage(nil, "Alerts & scan", "Alerts & scan", "The rare scan, what it looks for, and your alerts on screen and phone")
    section("SCAN & ALERT PROFILE")
    check("Rare scan", "Alerts you when a rare or a name on your list is near",
        function() return db().scanOn ~= false end, function(v) ns.SetScan(v) end)
    do
        -- alert profiles: what you watch and how you're alerted, one set each – Camping, Leveling, PvP …
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Alert profile", "Switch between saved sets, like Camping or PvP", 180)
        local pb = Button(o, "", 180, 26, function(self) ns.ToggleProfileMenu(self) end)
        pb:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        pb:SetScript("OnEnter", function(self)
            Tip(self, "Alert profile", "Saves what you watch and how you're alerted, like Camping for a rare, Leveling "
                .. "or PvP. Switch, add or delete one here. Each character keeps its own. Your bars and PvP settings "
                .. "stay the same in every profile.")
        end)
        pb:SetScript("OnLeave", GameTooltip_Hide)
        profileLabels[#profileLabels + 1] = function(name) ns.DropText(pb, name) end
        y = y - rowH
    end
    section("WHAT IT WATCHES")
    check("Alert on any enemy player", "Not in dungeons, raids or battlegrounds",
        function() return db().enemyPlayers end, function(v) ns.SetEnemyPlayers(v) end)
    check("Alert on any friendly player", "Not in cities, inns, instances or your group",
        function() return db().friendlyPlayers end, function(v) ns.SetFriendlyPlayers(v) end)
    -- The watch list: type a name and press Add (or target something and press Add target). Every name
    -- shows below with an × to remove it; click a name to switch it off/on.
    -- (its name on the left; the box and its three buttons on the right, ending where the switches do)
    local wRight, _, wRowH, wcy = ns.CtrlRow(o, L - 4, y + 2, "Watch list", nil, 188 + 6 + 60 + 6 + 96 + 6 + 110)
    local entry = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
    entry:SetSize(180, 20)
    entry:SetAutoFocus(false)
    entry:SetMaxLetters(48)
    entry:SetFontObject("ChatFontNormal")
    entry.hint = entry:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    entry.hint:SetPoint("LEFT", entry, "LEFT", 2, 0)
    entry.hint:SetText("Type a mob or player name...")
    local function AddTyped()
        local name = ns.Trim(entry:GetText())
        if name == "" then return end
        local ok, err = ns.AddCustom(name)
        if ok then entry:SetText("") else ns.Print(err) end
        entry:ClearFocus()
        chips:Refresh()
    end
    entry:SetScript("OnEnterPressed", AddTyped)
    entry:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    entry:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "" and not self:HasFocus()) end)
    entry:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    entry:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    entry:SetScript("OnEnter", function(self)
        Tip(self, "Watch list", "The full name of a rare mob or a player, friend or enemy. Then press Enter or Add.")
    end)
    entry:SetScript("OnLeave", GameTooltip_Hide)
    local addB = Button(o, "Add", 60, 26, AddTyped)
    local addT = Button(o, "Add target", 96, 26, function()
        if ns.AddTarget() then chips:Refresh() end
    end)
    local browse = Button(o, "Browse rares", 110, 26, function() ns.ShowRares() end)
    browse:SetPoint("TOPRIGHT", o, "TOPLEFT", wRight, wcy)
    addT:SetPoint("TOPRIGHT", browse, "TOPLEFT", -6, 0)
    addB:SetPoint("TOPRIGHT", addT, "TOPLEFT", -6, 0)
    entry:SetPoint("TOPRIGHT", addB, "TOPLEFT", -8, -3)   -- (its field: 2 out on the right, 3 up)
    browse:SetScript("OnEnter", function(self)
        Tip(self, "Browse rares", "Every rare mob in the game. Search by name or zone, or show the ones near your "
            .. "level or in this zone, and click one to watch it.")
    end)
    browse:SetScript("OnLeave", GameTooltip_Hide)
    y = y - wRowH

    -- the names, three per row: a rounded chip each, its tick box on the left and an x on the right
    local COLS, CHIP_H = 3, 26
    local chipW = math.floor((W - (COLS - 1) * 8) / COLS)
    chips = { list = {} }
    chips.empty = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    chips.empty:SetPoint("TOPLEFT", o, "TOPLEFT", L, y - 4)
    chips.empty:SetText("Nothing on the list yet. Type a name or press Browse rares.")
    for i = 1, ns.MAX_CUSTOM + #ns.PRESETS do
        local C = ns.C
        local c = CreateFrame("Button", nil, o)
        c:SetSize(chipW, CHIP_H - 4)
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        c:SetPoint("TOPLEFT", o, "TOPLEFT", L + col * (chipW + 8), y - row * CHIP_H)
        local bg = ns.RoundBox(c, 6)
        bg:Fill(C.row[1], C.row[2], C.row[3], 1)
        local hl = ns.RoundBox(c, 6, "HIGHLIGHT")
        hl:Fill(1, 1, 1, 0.05)
        -- on/off: a tick box at the left (off keeps the name on the list; × takes it off)
        c.box = CreateFrame("Frame", nil, c)
        c.box:SetSize(14, 14)
        c.box:SetPoint("LEFT", c, "LEFT", 6, 0)
        c.boxArt = ns.RoundBox(c.box, 4, "ARTWORK")
        c.check = ns.Icon(c.box, "check", 11, C.win, "OVERLAY")
        c.check:SetPoint("CENTER", c.box, "CENTER", 0, 0)
        c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.text:SetPoint("LEFT", c, "LEFT", 27, 0)
        c.text:SetPoint("RIGHT", c, "RIGHT", -22, 0)
        c.text:SetJustifyH("LEFT")
        c.text:SetWordWrap(false)
        c.del = CreateFrame("Button", nil, c)
        c.del:SetSize(18, 18)
        c.del:SetPoint("RIGHT", c, "RIGHT", -3, 0)
        local dhl = ns.RoundBox(c.del, 4, "HIGHLIGHT")
        dhl:Fill(1, 1, 1, 0.08)
        local dx = ns.Icon(c.del, "close", 10, C.muted, "ARTWORK")
        dx:SetPoint("CENTER")
        c.del:SetScript("OnClick", function()
            if not c.name then return end
            if c.preset then ns.SetWatched(c.name, nil) else ns.RemoveCustom(c.name) end
            chips:Refresh()
        end)
        c.del:SetScript("OnEnter", function(self) Tip(self, "Remove", "Removes " .. (c.name or "?") .. " from the list.") end)
        c.del:SetScript("OnLeave", GameTooltip_Hide)
        c:SetScript("OnClick", function()
            if c.name then ns.SetWatched(c.name, not db().watch[c.name], true); chips:Refresh() end
        end)
        c:SetScript("OnEnter", function(self)
            Tip(self, c.name or "?", db().watch[c.name or ""] and "On, the scan looks for it." or "Off, kept on the list but not looked for.",
                "Click to turn it on or off.", "Click × to remove it from the list.")
        end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        c:Hide()
        chips.list[i] = c
    end
    function chips:Refresh()
        -- the built-in rares you watch (Prince Nazjak – he has map spots), then your own names
        local names, preset = {}, {}
        for _, p in ipairs(ns.PRESETS) do   -- on (true) or switched off but kept (false)
            if db().watch[p.name] ~= nil then names[#names + 1] = p.name; preset[p.name] = true end
        end
        for _, n in ipairs(db().custom) do names[#names + 1] = n end
        for i, c in ipairs(self.list) do
            local name = names[i]
            c.name, c.preset = name, name and preset[name] or nil
            if name then
                local on = db().watch[name] and true or false
                c.text:SetText(on and name or ("|cff808080" .. name .. "|r"))
                c.check:SetShown(on)
                local A, C = ns.C.accent, ns.C   -- (on: the box in the accent, ticked; off: an empty field)
                if on then c.boxArt:Fill(A[1], A[2], A[3], 1); c.boxArt:Edge(A[1], A[2], A[3], 1)
                else c.boxArt:Fill(C.field[1], C.field[2], C.field[3], 1); c.boxArt:Edge(0.33, 0.33, 0.33, 1) end
                c:Show()
            else
                c:Hide()
            end
        end
        self.empty:SetShown(#names == 0)
    end
    ns.RefreshWatchChips = function() if alertsPage:IsVisible() then chips:Refresh() end end   -- (IsVisible: not with the settings shut)
    page.watchEntry, page.watchChips = entry, chips
    y = y - math.ceil((ns.MAX_CUSTOM + #ns.PRESETS) / COLS) * CHIP_H - 6

    check("Spots on the map", "Where to stand for the built-in rares you watch",
        function() return db().mapSpots ~= false end,
        function(v) db().mapSpots = v; if ns.UpdateMapPins then ns.Safe("map pins", ns.UpdateMapPins) end end)
    do
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Respawn times",
            "Forgets when each rare was last killed, so every respawn timer starts over", 160)
        local reset = Button(o, "Forget respawn times", 160, 26, function() StaticPopup_Show("WATCHX_RESET") end)
        reset:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        y = y - rowH
    end

    section("MINI BAR")
    check("Mini bar", "A small bar with what the scan watches and finds",
        function() return db().show end, function(v) ns.SetMiniShown(v) end)
    check("…only on alerts", "Hidden until something turns up",
        function() return db().miniQuiet end, function(v) db().miniQuiet = v end)
    check("Auto-hide", "Hides the mini bar when nothing is watched",
        function() return db().hideIdle end, function(v) db().hideIdle = v end)
    check("Red alert where the mini bar is", "Turn off to place it yourself with Unlock bars",
        function() return db().alertSame ~= false end, function(v) db().alertSame = v end)

    section("ALERTS")
    check("Phone alerts", "Sends each alert to your phone (set up below)",
        function() return db().whisper end, function(v) db().whisper = v end)
    check("Instant alerts", "Phone alerts within a second, with a screenshot",
        function() return db().instant ~= false end, function(v) db().instant = v; db().instantOK = nil end)
    check("Alert sound", "Plays the raid warning sound with each alert",
        function() return db().sound end, function(v) db().sound = v end)

    -- every kind of message the phone gets, each on or off here (asked: all of them in one place)
    section("SENT TO YOUR PHONE")
    local function phone(label, hint, kind)
        check(label, hint, function() return ns.PhoneKindOn(kind) end, function(v) ns.SetPhoneKind(kind, v) end)
    end
    phone("A rare you watch is up", "The rare scan finds a mob on your watch list", "SPAWN")
    phone("A rare you watch dies", "With the earliest time it can be up again", "DEATH")
    phone("A player you watch", "A player on your watch list shows up", "PLAYER")
    phone("A drop you watch for", "The item you watch for drops from a rare", "LOOT")
    phone("Any enemy player", "Needs Alert on any enemy player on, under What it watches", "ENEMY")
    phone("Any friendly player", "Needs Alert on any friendly player on, under What it watches", "FRIEND")
    phone("Attacked while idle or AFK", "Needs it on in Settings > WatchX, under Alerts & scan", "ATTACK")
    phone("AFK logout", "5 minutes before the game logs you out for being AFK, and when it does", "AFK")
    phone("Your queue pops", "With the time left to enter the battleground", "QUEUE")
    phone("Something you snipe", "It's in the auction house for your price or less, while you watch", "SNIPE")

    section("PHONE")
    -- (room after it for the "New topic" button – anyone who knows a topic can read it, screenshots too)
    local ntfyBox, rowH, right, cy = field("ntfyUrl", "ntfy link", "From the ntfy app, like ntfy.sh/your-secret-topic. Anyone who knows the "
        .. "topic can read your alerts and screenshots, so keep it long and secret. New topic makes one for you.", 260,
        "The topic from the ntfy app, or press New topic for one", 96)
    local newTopic = Button(o, "New topic", 90, 26, function()
        local chars, t = "abcdefghijkmnpqrstuvwxyz23456789", {}
        for i = 1, 16 do local n = math.random(1, #chars); t[i] = chars:sub(n, n) end
        ntfyBox:SetText("ntfy.sh/wx-" .. table.concat(t))
        ntfyBox:Store()
        ns.Print("Your new ntfy topic is |cffffd100" .. ntfyBox:GetText() .. "|r. Subscribe to it in the ntfy app (tap + and "
            .. "type the part after ntfy.sh/), then press Save & reload.")
    end)
    newTopic:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
    y = y - rowH
    rowH = select(2, field("discordWebhook", "Discord webhook", "In Discord: Server Settings > Integrations > Webhooks > Copy Webhook URL.",
        300, "Copy it in Discord under Server Settings > Integrations > Webhooks"))
    y = y - rowH
    rowH = select(2, field("ntfyToken", "ntfy token", "Only needed for protected topics.", 200, "Only needed for protected topics"))
    y = y - rowH
    rowH = select(2, field("discordMention", "Mention", "Who Discord pings, like @here or <@userID>. Leave it empty for no one.", 200,
        "Who Discord pings, like @here, or empty for no one"))
    y = y - rowH

    -- save, test, the guide: three buttons at the right, ending where the boxes do
    right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Save and test", "The bridge reads new links after a reload", 352)
    local save = Button(o, "Save & reload", 120, 26, function()
        for _, e in ipairs(fields) do e:Store() end
        -- "ntfy.sh/topic" is fine too: https:// is added when it's missing
        for _, key in ipairs({ "ntfyUrl", "discordWebhook" }) do
            local v = db()[key]
            if v ~= "" and not v:match("^%a+://") then db()[key] = "https://" .. v end
        end
        for _, e in ipairs(fields) do e:Load() end
        ns.Print("Saved. Reloading so the bridge can read it.")
        ReloadUI()
    end)
    save:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
    save:SetScript("OnEnter", function(self)
        Tip(self, "Save & reload", "WoW only saves settings to disk on a reload, and that's when the bridge reads new links.")
    end)
    save:SetScript("OnLeave", GameTooltip_Hide)
    local test = Button(o, "Send test", 100, 26, function() ns.SendTest() end)
    test:SetPoint("TOPRIGHT", save, "TOPLEFT", -6, 0)
    local guide = Button(o, "How it works", 120, 26, function() HideBlizzardMenus(); ns.ShowHelp() end)
    guide:SetPoint("TOPRIGHT", test, "TOPLEFT", -6, 0)
    y = y - rowH - 6

    status = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
    status:SetWidth(W)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")
    status:SetSpacing(3)
    y = y - 52
    local alertsO = o
    alertsPage:SetScript("OnShow", function() OnShow(); ns.PageCards(alertsO) end)
    o.contentH = -y + 40   -- (where its last card ends)
    o:SetHeight(-y + 70)
    page.alerts = alertsPage

    settingsPage = page
    ns.AddTab("main", page)
    ns.AddTab("alerts", alertsPage)
    ns.BuildNearbySettings()
    ns.BuildLevelSettings()
    ns.BuildBuffSettings()
    ns.BuildRebuffSettings()
    if ns.BuildSwingSettings then ns.BuildSwingSettings() end
    if ns.BuildCastSettings then ns.BuildCastSettings() end
    if ns.BuildRangeSettings then ns.BuildRangeSettings() end
    if ns.BuildShieldSettings then ns.BuildShieldSettings() end
    if ns.BuildSealSettings then ns.BuildSealSettings() end
    if ns.BuildProcSettings then ns.BuildProcSettings() end
    if ns.BuildPlannerSettings then ns.BuildPlannerSettings() end
    if ns.BuildResourceSettings then ns.BuildResourceSettings() end
    if ns.BuildRankSettings then ns.BuildRankSettings() end
    if ns.BuildGuildMapSettings then ns.BuildGuildMapSettings() end
    if ns.BuildSellSettings then ns.BuildSellSettings() end
    if ns.BuildFlowSettings then ns.BuildFlowSettings() end
    if ns.BuildEnemyCdsSettings then ns.BuildEnemyCdsSettings() end
    if ns.BuildGearSettings then ns.BuildGearSettings() end
    if ns.BuildRestockSettings then ns.BuildRestockSettings() end
    if ns.BuildJournalSettings then ns.BuildJournalSettings() end
    if ns.BuildLegacySettings then ns.BuildLegacySettings() end
    if ns.BuildWhispersSettings then ns.BuildWhispersSettings() end
    if ns.BuildAutoSettings then ns.BuildAutoSettings() end
end

-- ---------------------------------------------------------------- rare catalogue
-- Every rare mob in the game (Data/Rares.lua, from the Questie database): search by name or zone, near your
-- level or in this zone, and click one to put it on the watch list (or take it off).
do
    local cat
    local CAT_ROW_H = 18
    local areaNames = {}
    local function AreaName(id)
        if areaNames[id] == nil then
            local ok, n = false, nil
            if C_Map and C_Map.GetAreaInfo then ok, n = pcall(C_Map.GetAreaInfo, id) end
            areaNames[id] = (ok and type(n) == "string" and n) or false
        end
        return areaNames[id] or ("zone " .. id)
    end
    local function IsWatched(name) return db().watch[name] and true or false end
    local function Toggle(name)
        local known = ns.FindAny(name)
        if known then
            local custom = false
            for _, n in ipairs(db().custom) do if n == known then custom = true end end
            if IsWatched(known) then
                if custom then ns.RemoveCustom(known) else ns.SetWatched(known, false) end
            else
                ns.SetWatched(known, true)
            end
        else
            local ok, err = ns.AddCustom(name)
            if not ok then ns.Print(err) end
        end
        if db().scanOn == false then ns.Print("|cffffd100The rare scan is off.|r Turn on Rare scan in Settings > Alerts & scan.") end
        if ns.RefreshWatchChips then ns.RefreshWatchChips() end
    end

    local function Filtered()
        local q = ns.Trim(cat.search:GetText() or ""):lower()
        local lvl = tonumber(ns.Plain and ns.Plain(UnitLevel("player")) or UnitLevel("player")) or 0
        local here = GetZoneText and GetZoneText() or ""
        if type(here) ~= "string" then here = "" end
        local list = {}
        cat.lower = cat.lower or {}   -- each rare's "name zone" in lower case, made once (not per letter typed)
        for _, r in ipairs(ns.RARES or {}) do
            local zone = AreaName(r[5])
            local ok = true
            if q ~= "" then
                local low = cat.lower[r]
                if not low then low = r[2]:lower() .. "\1" .. zone:lower(); cat.lower[r] = low end
                if not low:find(q, 1, true) then ok = false end
            end
            if ok and cat.near and lvl > 0 and (r[4] < lvl - 5 or r[3] > lvl + 5) then ok = false end
            if ok and cat.zoneOnly and zone ~= here then ok = false end
            if ok and cat.watchedOnly and not IsWatched(r[2]) then ok = false end
            if ok then list[#list + 1] = r end
        end
        return list
    end

    local function Row(i)
        local b = cat.rows[i]
        if b then return b end
        b = CreateFrame("Button", nil, cat.child)
        b:SetHeight(CAT_ROW_H)
        b:SetPoint("TOPLEFT", cat.child, "TOPLEFT", 0, -(i - 1) * CAT_ROW_H)
        b:SetPoint("RIGHT", cat.child, "RIGHT", 0, 0)
        b:RegisterForClicks("LeftButtonUp")
        ns.RoundBox(b, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)
        b.check = ns.Icon(b, "check", 12, ns.C.accent)   -- (watched: a tick in the accent)
        b.check:SetPoint("LEFT", b, "LEFT", 5, 0)
        b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        b.name:SetPoint("LEFT", b, "LEFT", 22, 0)
        b.name:SetWidth(190)
        b.name:SetJustifyH("LEFT")
        b.name:SetWordWrap(false)
        b.lvl = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.lvl:SetPoint("LEFT", b, "LEFT", 216, 0)
        b.lvl:SetWidth(50)
        b.lvl:SetJustifyH("LEFT")
        b.zone = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.zone:SetPoint("LEFT", b, "LEFT", 270, 0)
        b.zone:SetPoint("RIGHT", b, "RIGHT", -70, 0)
        b.zone:SetJustifyH("LEFT")
        b.zone:SetWordWrap(false)
        b.where = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        b.where:SetPoint("RIGHT", b, "RIGHT", -4, 0)
        b:SetScript("OnClick", function(self)
            if self.r then Toggle(self.r[2]); ns.RefreshRares() end
        end)
        b:SetScript("OnEnter", function(self)
            local r = self.r
            if not r then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(r[2])
            GameTooltip:AddLine((r[6] and "Rare Elite" or "Rare") .. " · level " .. (r[3] == r[4] and r[3] or (r[3] .. "-" .. r[4])), 1, 0.82, 0)
            GameTooltip:AddLine(AreaName(r[5]) .. ((r[7] or 0) > 0 and ("  " .. r[7] .. ", " .. r[8]) or ""), 1, 1, 1)
            if (r[9] or 0) > 1 then GameTooltip:AddLine(r[9] .. " spawn points – the place is the middle of them", 0.7, 0.7, 0.7, true) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(IsWatched(r[2]) and "|cffffd100Click:|r stop watching" or "|cffffd100Click:|r watch it (phone alert when it's up)", 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        cat.rows[i] = b
        return b
    end

    function ns.RefreshRares()
        if not (cat and cat:IsShown()) then return end
        local list = Filtered()
        for i, r in ipairs(list) do
            local b = Row(i)
            b.r = r
            local on = IsWatched(r[2])
            b.check:SetShown(on)
            b.name:SetText((r[6] and ns.AccentCode() or "") .. r[2] .. (r[6] and "|r" or ""))   -- (elites in the accent)
            b.lvl:SetText(r[3] == r[4] and tostring(r[3]) or (r[3] .. "-" .. r[4]))
            b.zone:SetText(AreaName(r[5]))
            b.where:SetText((r[7] or 0) > 0 and (r[7] .. ", " .. r[8]) or "")
            b:Show()
        end
        for i = #list + 1, #cat.rows do cat.rows[i]:Hide(); cat.rows[i].r = nil end
        cat.child:SetHeight(math.max(1, #list * CAT_ROW_H))
        local n = 0
        for _, nm in ipairs(db().custom) do n = n + 1 end
        cat.count:SetText(#list .. " rares  ·  your list: " .. n .. "/" .. ns.MAX_CUSTOM
            .. (db().scanOn == false and "  ·  |cffff6060the rare scan is off|r" or ""))
    end

    local function Build()
        local f = CreateFrame("Frame", "WatchXRares", UIParent)
        f:SetSize(560, 470)
        f:SetPoint("CENTER", 0, 20)
        f:SetFrameStrata("DIALOG")
        f:SetToplevel(true)
        f:EnableMouse(true)
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetClampedToScreen(true)
        Window(f, "Browse rares", 200)
        tinsert(UISpecialFrames, "WatchXRares")
        CloseX(f)
        cat = f
        f.rows = {}
        f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        f.search:SetSize(200, 20)
        f.search:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -36)
        f.search:SetAutoFocus(false)
        f.search.hint = f.search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.search.hint:SetPoint("LEFT", f.search, "LEFT", 2, 0)
        f.search.hint:SetText("Search a name or a zone...")
        f.search.clear = ClearX(f.search)
        f.search:SetScript("OnTextChanged", function(self)
            self.hint:SetShown(self:GetText() == "" and not self:HasFocus())
            self.clear:SetShown(self:GetText() ~= "")
            -- one refresh a moment after the last letter, not one per letter
            if not (C_Timer and C_Timer.NewTimer) then ns.RefreshRares() return end
            if f.searchT then f.searchT:Cancel() end
            f.searchT = C_Timer.NewTimer(0.15, function() f.searchT = nil; ns.RefreshRares() end)
        end)
        f.search:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
        f.search:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
        f.search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        local x = 236
        for _, opt in ipairs({ { "near", "Near my level" }, { "zoneOnly", "This zone" }, { "watchedOnly", "Watched" } }) do
            local cb = ns.CheckBox(f)
            cb:SetSize(24, 24)
            cb:SetPoint("TOPLEFT", f, "TOPLEFT", x, -34)
            local t = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            t:SetPoint("LEFT", cb, "RIGHT", 0, 1)
            t:SetText(opt[2])
            cb:SetScript("OnClick", function(self) f[opt[1]] = self:GetChecked() and true or false; ns.RefreshRares() end)
            if opt[1] == "near" then cb:SetChecked(true); f.near = true end
            x = x + 30 + (t:GetStringWidth() or 60) + 8
        end
        -- the column heads: small, semibold, muted; a line under them
        for _, h in ipairs({ { "NAME", 22 }, { "LEVEL", 216 }, { "ZONE", 270 } }) do
            local fs = f:CreateFontString(nil, "OVERLAY")
            ns.Font(fs, "semibold", 11)
            fs.wxFont = true
            fs:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
            fs:SetPoint("TOPLEFT", f, "TOPLEFT", 22 + h[2], -66)
            fs:SetText(h[1])
        end
        local line = f:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(ns.C.line[1], ns.C.line[2], ns.C.line[3], 1)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -79)
        line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -36, -79)
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -82)
        scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -36, 40)
        f.child = CreateFrame("Frame", nil, scroll)
        f.child:SetSize(500, 1)
        scroll:SetScrollChild(f.child)
        scroll:SetScript("OnSizeChanged", function(self, w) f.child:SetWidth(w) end)
        f.count = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        f.count:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 22, 16)
        local done = Button(f, "Done", 80, 22, function() f:Hide() end)
        done:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -18, 12)
        f:SetScript("OnShow", function(self) ns.RefreshRares(); if ns.Modernize then ns.Modernize(self) end end)   -- (SetScript takes Window's own hook away: the look again, after the rows are made)
        f:Hide()
        return f
    end

    function ns.ShowRares()
        if not ns.RARES then ns.Print("The rare list didn't load (Data/Rares.lua).") return end
        cat = cat or Build()
        HideBlizzardMenus()
        if cat:IsShown() then ns.RefreshRares() else cat:Show() end   -- (showing it refreshes it)
        cat:Raise()
    end
end

-- ---------------------------------------------------------------- enemy history window
-- A big table of every enemy player you've met (kept between sessions). Click a column to sort, search,
-- and tabs: All, KOS, Notes, Guilds (every guild you've met, with a KOS switch = the guild blacklist).
local history
local HIST_MAX = 400
local ClassColor, ClassName   -- (made with the Nearby list, further down)

-- Who put a player on KOS: "from Bob, 2 d ago" (shared to you), "added by you, 3 h ago", or one of your other
-- characters. (KOS from before 2.38 has no kosBy: its time isn't known – sharing gave it one when it began.)
function ns.KOSWho(r, ago)
    if not (r and r.kos) then return nil end
    local function N(n) return ((n or "?"):gsub("%-", " ")) end
    local when = (r.kosT and ago) and (", " .. ago(r.kosT) .. " ago") or ""
    if r.kosFrom then return "from " .. N(r.kosFrom) .. when end
    if r.kosBy and not (ns.IsMe and ns.IsMe(r.kosBy)) then return "added by " .. N(r.kosBy) .. when end
    if r.kosBy then return "added by you" .. when end
    return "added by you"
end
-- A death's share: " 62%" for the killer, "  · with Kari Berg 30%, Ola Nord" for the others on you (max shown, then +n)
function ns.DeathPct(p) return p and (" |cffff9a6a" .. p .. "%|r") or "" end
function ns.DeathWith(with, max)
    if type(with) ~= "table" or #with == 0 then return "" end
    local t = {}
    for i, x in ipairs(with) do
        if i <= (max or 2) then
            t[#t + 1] = (ns.EnemyText and ns.EnemyText(x.k) or (tostring(x.k):gsub("%-", " "))) .. ns.DeathPct(x.p)
        end
    end
    return "  |cffa0a0a0· with|r " .. table.concat(t, ", ") .. (#with > (max or 2) and (" |cffa0a0a0+" .. (#with - (max or 2)) .. "|r") or "")
end
-- A level before a class: "60 ", "?? " (a skull – too high to tell, as the game says), or nothing when not known
-- (a KOS shared by a friend who never saw them: "Hunter", not "?? Hunter")
function ns.LvlPrefix(l)
    l = tonumber(l)
    if not l then return "" end
    if l > 0 then return l .. " " end
    if l < 0 then return "?? " end
    return ""
end
-- Whose KOS it is, for its own column: the text ("you", "Eob Gg", your alt, "<Guild>"), a key to sort by (yours
-- first, then each one's), and when (nil: not known – from before 2.38)
function ns.KOSBy(r, kos)
    if not r then return nil end
    local function N(n) return ((n or "?"):gsub("%-", " ")) end
    if r.kos then
        if r.kosFrom then return N(r.kosFrom), "1" .. N(r.kosFrom):lower(), r.kosT end
        if r.kosBy and not (ns.IsMe and ns.IsMe(r.kosBy)) then return N(r.kosBy), "0b" .. N(r.kosBy):lower(), r.kosT end
        return "you", "0a", r.kosBy and r.kosT or nil
    end
    if kos and r.guild then return "<" .. r.guild .. ">", "2" .. r.guild:lower(), nil end
    return nil
end
-- The lists' Filter: which players a tab shows. All players: everyone, on KOS, WANTED, with a note, seen today, this
-- week, ones you've fought, never seen. KOS: everyone on it, yours, each one's who shared theirs, by their guild.

ns.LIST_FILTERS = {
    all = { { "all", "Everyone" }, { "kos", "On KOS" }, { "wanted", "WANTED" }, { "note", "With a note" },
        { "today", "Seen today" }, { "week", "Seen this week" }, { "fought", "Fought" }, { "never", "Never seen" } },
}
function ns.ListFilterOptions(tab)
    if tab ~= "kos" then return ns.LIST_FILTERS[tab] end
    local out, seen = { { "all", "Everyone on KOS" }, { "mine", "Yours" } }, {}
    local names = {}
    for _, r in pairs(ns.db and ns.db.enemies or {}) do
        if r.kos and r.kosFrom and not seen[r.kosFrom] then seen[r.kosFrom] = true; names[#names + 1] = r.kosFrom end
    end
    table.sort(names, function(a, b) return a:lower() < b:lower() end)
    for _, n in ipairs(names) do out[#out + 1] = { "from:" .. n, "From " .. n:gsub("%-", " ") } end
    out[#out + 1] = { "guild", "Only through a KOS guild" }
    return out
end
function ns.ListFilterPasses(f, key, r, kos)
    local v = f.filter and f.filter[f.tab]
    if not v or v == "all" then return true end
    local now = time()
    if f.tab == "kos" then
        if v == "mine" then return r.kos and not r.kosFrom end
        if v == "guild" then return not r.kos end
        local from = v:match("^from:(.+)$")
        if from then return r.kos and r.kosFrom == from end
        return true
    end
    if v == "kos" then return kos and true or false end
    if v == "wanted" then return r.wanted and ns.WantedState and ns.WantedState(r.wanted).open or false end
    if v == "note" then return r.note ~= nil end
    if v == "today" then return (r.lastSeen or 0) > now - 86400 end
    if v == "week" then return (r.lastSeen or 0) > now - 7 * 86400 end
    if v == "fought" then return (r.kills or 0) + (r.deaths or 0) > 0 end
    if v == "never" then return not r.lastSeen or (r.seen or 0) == 0 end
    return true
end
function ns.ListFilterLabel(f)
    local opts = ns.ListFilterOptions(f.tab)
    if not opts then return nil end
    local v = f.filter and f.filter[f.tab] or "all"
    for _, o in ipairs(opts) do if o[1] == v then return o[2], v ~= "all" end end
    return opts[1][2], false
end
function ns.ListFilterMenu(anchor)
    local f = WatchXHistory
    if not f then return end
    local opts = ns.ListFilterOptions(f.tab)
    if not opts then return end
    local cur = f.filter[f.tab] or "all"
    local items = {}
    for _, o in ipairs(opts) do
        items[#items + 1] = { (o[1] == cur and (ns.AccentCode() .. "> |r") or "   ") .. o[2], function() f.filter[f.tab] = (o[1] ~= "all") and o[1] or nil; ns.RefreshHistory() end }
    end
    ns.ShowMenu(anchor, "Show", items)
end
-- The same, short, for a list row: "from Kari Berg", "by <your alt>", "guild on KOS" – nothing for your own.
function ns.KOSSource(r, kos)
    if not r then return nil end
    local function N(n) return ((n or "?"):gsub("%-", " ")) end
    if r.kos then
        if r.kosFrom then return "from " .. N(r.kosFrom) end
        if r.kosBy and not (ns.IsMe and ns.IsMe(r.kosBy)) then return "by " .. N(r.kosBy) end
        return nil
    end
    if kos then return "guild on KOS" end
end
local PCOLS = {   -- players
    { key = "name", label = "Name", w = 150, j = "LEFT" },
    { key = "level", label = "Lvl", w = 34, j = "CENTER", num = true },
    { key = "class", label = "Class", w = 70, j = "LEFT" },
    { key = "guild", label = "Guild", w = 125, j = "LEFT" },
    { key = "kills", label = "Kills", w = 40, j = "CENTER", num = true },
    { key = "deaths", label = "Deaths", w = 48, j = "CENTER", num = true },
    { key = "seen", label = "Seen", w = 40, j = "CENTER", num = true },
    { key = "lastSeen", label = "Last seen", w = 66, j = "RIGHT", num = true },
    { key = "zone", label = "Zone", w = 110, j = "LEFT" },
    { key = "note", label = "Note", w = 120, j = "LEFT" },
}
local GCOLS = {   -- guilds
    { key = "name", label = "Guild", w = 190, j = "LEFT" },
    { key = "players", label = "Players", w = 60, j = "CENTER", num = true },
    { key = "kosPlayers", label = "KOS players", w = 80, j = "CENTER", num = true },
    { key = "kills", label = "Kills", w = 50, j = "CENTER", num = true },
    { key = "deaths", label = "Deaths", w = 56, j = "CENTER", num = true },
    { key = "lastSeen", label = "Last seen", w = 80, j = "RIGHT", num = true },
    { key = "kos", label = "KOS guild", w = 100, j = "CENTER", num = true },
}
local WCOLS = {   -- the Wanted tab: one bounty a row
    { key = "name", label = "Name", w = 150, j = "LEFT" },
    { key = "reward", label = "Reward", w = 96, j = "RIGHT", num = true },
    { key = "by", label = "Posted by", w = 100, j = "LEFT" },
    { key = "posted", label = "Posted", w = 66, j = "RIGHT", num = true },
    { key = "status", label = "Status", w = 250, j = "LEFT" },
    { key = "note", label = "Note", w = 141, j = "LEFT" },
}
-- Standings: most wanted (the enemy players who've killed you and yours the most) and hunters (you and yours, by
-- kills on enemy players) – shared with your guild and friends
ns.STCOLS = {
    wanted = {
        { key = "rank", label = "#", w = 30, j = "CENTER", num = true },
        { key = "name", label = "Name", w = 158, j = "LEFT" },
        { key = "class", label = "Class", w = 70, j = "LEFT" },
        { key = "guild", label = "Guild", w = 128, j = "LEFT" },
        { key = "ganks", label = "Killed us", w = 70, j = "CENTER", num = true },
        { key = "kills", label = "We killed", w = 70, j = "CENTER", num = true },
        { key = "top", label = "Hunted most by", w = 134, j = "LEFT" },
        { key = "last", label = "Last", w = 70, j = "RIGHT", num = true },
        { key = "lastSeen", label = "Last seen", w = 70, j = "RIGHT", num = true },
    },
    hunters = {
        { key = "rank", label = "#", w = 30, j = "CENTER", num = true },
        { key = "name", label = "Name", w = 190, j = "LEFT" },
        { key = "kills", label = "Kills", w = 80, j = "CENTER", num = true },
        { key = "kosKills", label = "KOS kills", w = 80, j = "CENTER", num = true },
        { key = "deaths", label = "Killed", w = 80, j = "CENTER", num = true },
        { key = "top", label = "Killed most", w = 190, j = "LEFT" },
        { key = "last", label = "Last kill", w = 90, j = "RIGHT", num = true },
    },
}
local HIST_W = 960
-- the columns of a tab, stretched to the window's width (the widths above are the proportions)
local function ColWidths(cols)
    if cols._ws then return cols._ws end
    local total = 0
    for _, c in ipairs(cols) do total = total + c.w end
    local k, ws = math.max(1, (HIST_W - 58) / math.max(1, total)), {}
    for i, c in ipairs(cols) do ws[i] = math.floor(c.w * k) end
    cols._ws = ws
    return ws
end

local function BuildHistory()
    local f = CreateFrame("Frame", "WatchXHistory", UIParent)
    f:SetSize(HIST_W, 520)
    f:SetPoint("CENTER", 0, 30)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local titleText = Window(f, "Enemies", 200)
    tinsert(UISpecialFrames, "WatchXHistory")
    CloseX(f)
    -- how many in your guild run WatchX (online now): a small green dot and a number; hover: who, which version
    f.wax = CreateFrame("Button", nil, f)
    f.wax:SetSize(220, 16)
    f.wax:SetPoint("LEFT", titleText, "RIGHT", 14, -1)
    f.wax.text = f.wax:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.wax.text:SetPoint("LEFT")
    f.wax:SetScript("OnEnter", function(self)
        local list = ns.WatchXGuild and ns.WatchXGuild() or {}
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:AddLine("WatchX in your guild – online now", 1, 0.82, 0)
        local mine = ns.GetVersion and ns.GetVersion() or ""
        GameTooltip:AddDoubleLine("You", mine, 0.4, 1, 0.4, 0.7, 0.7, 0.7)
        for _, u in ipairs(list) do
            local old = u.ver and mine ~= "" and ns.VersionNewer and ns.VersionNewer(mine, u.ver)
            GameTooltip:AddDoubleLine((u.name:gsub("%-", " ")), (u.ver or "?") .. (old and "  |cffff9a40older|r" or ""), 1, 1, 1, 0.7, 0.7, 0.7)
        end
        if #list == 0 then GameTooltip:AddLine("Nobody else heard from yet – they say hello as they log in.", 0.6, 0.6, 0.6, true) end
        GameTooltip:Show()
    end)
    f.wax:SetScript("OnLeave", GameTooltip_Hide)
    function f.PaintWax()
        local n = #(ns.WatchXGuild and ns.WatchXGuild() or {})
        f.wax.text:SetText("|cff40ff40•|r " .. (n + 1) .. " run WatchX in your guild")
        f.wax:SetShown(IsInGuild and IsInGuild() and true or false)
    end

    f.tab, f.sort = "all", { all = { "lastSeen", true }, guilds = { "kos", true }, wanted = { "posted", true },
        standings = { "rank", false }, hunters = { "rank", false } }
    f.stView = "wanted"
    -- (which sort a tab uses)
    function f.SortSet()
        if f.tab == "standings" then return f.stView == "hunters" and "hunters" or "standings" end
        return f.tab == "guilds" and "guilds" or f.tab == "wanted" and "wanted" or "all"
    end
    f.tabs = {}
    local prev
    -- the enemy side first; Avoid on its own at the end, apart and in orange: people on your side you don't play with
    ns.UseIcons()
    for _, t in ipairs({ { "all", "All players", "head" }, { "kos", "KOS", "skull" }, { "guilds", "Guilds", "tabard" },
            { "wanted", "Wanted", "coin" }, { "notes", "Notes", "note" }, { "standings", "Killboard", "crown" },
            { "avoid", "|cffff9a40Avoid|r", "pass" }, { "good", "|cff40ff40Good|r", "friend" }, { "me", "Me", "head" } }) do
        local b = FlatButton(f, t[2], 78, 24, function()
            f.tab = t[1]
            f.backTo, f.guildFilter, f.pcKey = nil, nil, nil
            ns.RefreshHistory()
        end)
        ns.StyleTab(b, ns.IC[t[3]][1])
        b.ic = t[3]
        if t[1] == "avoid" then b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -40)   -- your side: apart, at the far end
        elseif t[1] == "good" then   -- (your side too: beside Avoid)
            b:SetPoint("RIGHT", f.avoidTab, "LEFT", -4, 0)
            f.goodTab = b
            b:SetScript("OnEnter", function(self) Tip(self, "Good", "Players on your side you'd gladly play with again. Invite or whisper them from here.") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
        elseif t[1] == "me" then   -- you: beside Good, with your own face
            b:SetPoint("RIGHT", f.goodTab, "LEFT", -4, 0)
            if b.icon and SetPortraitTexture and pcall(SetPortraitTexture, b.icon, "player") then b.icon:SetTexCoord(0, 1, 0, 1) end
            b:SetScript("OnEnter", function(self) Tip(self, "Me", "Your own kills, deaths and bounties. Only you see it.") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
        elseif prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -40) end
        if t[1] == "avoid" then
            f.avoidTab = b
            b:SetScript("OnEnter", function(self) Tip(self, "Avoid", "Players on your side you don't want to play with (not enemies)") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
        end
        b.key = t[1]
        f.tabs[#f.tabs + 1] = b
        prev = b
    end
    f.search = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.search:SetSize(200, 20)
    f.search:SetPoint("TOPRIGHT", f, "TOPRIGHT", -40, -11)   -- on the title's line
    f.search:SetAutoFocus(false)
    f.search:SetScript("OnTextChanged", function(self)
        -- typing: one refresh a moment after the last letter, not one per letter (it sorts up to 2000 players)
        if ns.Trim(self:GetText() or ""):lower() == f.lastQ then return end
        if not (C_Timer and C_Timer.NewTimer) then ns.RefreshHistory() return end
        if f.searchT then f.searchT:Cancel() end
        f.searchT = C_Timer.NewTimer(0.15, function() f.searchT = nil; ns.RefreshHistory() end)
    end)
    f.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    f.search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.search.hint = f.search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.search.hint:SetPoint("LEFT", f.search, "LEFT", 2, 0)
    f.search.hint:SetText("Name, guild, zone or note")   -- (short: it ends before the x)
    f.search:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    f.search:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    f.clear = ClearX(f.search)
    -- Filter (All players, KOS): who's shown – on KOS, WANTED, seen today …; on the KOS tab, whose KOS
    f.filter = {}
    f.filterBtn = FlatButton(f, "", 180, 22, function(self) ns.ListFilterMenu(self) end)
    f.filterBtn:SetPoint("RIGHT", f.search, "LEFT", -12, 0)
    f.filterBtn:Hide()
    -- "Show its players" (Guilds tab) remembers where you came from: Back goes there again
    f.back = FlatButton(f, "< Back", 80, 22, function()
        local b = f.backTo
        f.backTo, f.guildFilter = nil, nil
        f.tab = b and b.tab or "guilds"
        f.search:SetText(b and b.search or "")
        ns.RefreshHistory()
    end)
    f.back:SetPoint("RIGHT", f.search, "LEFT", -12, 0)
    f.back:Hide()

    -- column headers (click = sort; again = the other way)
    f.heads = {}
    for i = 1, #PCOLS do
        local h = CreateFrame("Button", nil, f)
        h:SetHeight(20)
        local C = ns.C
        local bg = h:CreateTexture(nil, "BACKGROUND")   -- (a line under the heads)
        bg:SetPoint("BOTTOMLEFT"); bg:SetPoint("BOTTOMRIGHT"); bg:SetHeight(1)
        bg:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
        ns.RoundBox(h, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)
        h.text = h:CreateFontString(nil, "OVERLAY")
        ns.Font(h.text, "semibold", 11)
        h.text.wxFont = true
        h.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
        h.text:SetPoint("LEFT", h, "LEFT", 4, 0)
        h.text:SetPoint("RIGHT", h, "RIGHT", -4, 0)
        h:SetScript("OnClick", function(self)
            local srt = f.sort[f.SortSet()]
            if srt[1] == self.key then srt[2] = not srt[2] else srt[1], srt[2] = self.key, self.num and true or false end
            ns.RefreshHistory()
        end)
        f.heads[i] = h
    end

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -92)
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -32, 40)
    f.child = CreateFrame("Frame", nil, scroll)
    f.child:SetSize(HIST_W - 46, 10)
    scroll:SetScrollChild(f.child)
    f.scroll = scroll

    f.count = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.count:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 14, 15)
    f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.hint:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 15)
    f.hint:SetPoint("BOTTOMLEFT", f.count, "BOTTOMRIGHT", 24, 0)   -- (never into the count: cut short first)
    f.hint:SetJustifyH("RIGHT")
    f.hint:SetWordWrap(false)
    -- Guilds tab: add a guild to the blacklist by name
    f.addG = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.addG:SetSize(150, 20)
    f.addG:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 240, 11)
    f.addG:SetAutoFocus(false)
    f.addG.hint = f.addG:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.addG.hint:SetPoint("LEFT", f.addG, "LEFT", 2, 0)
    f.addG.hint:SetText("Guild to KOS...")
    local function addGuild()
        local t = ns.Trim(f.addG:GetText())
        if t ~= "" then ns.SetGuildKOS(t, true); f.addG:SetText("") end   -- (History follows: SetGuildKOS marks it)
        f.addG:ClearFocus()
    end
    f.addG:SetScript("OnEnterPressed", addGuild)
    f.addG:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    f.addG:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    f.addGB = FlatButton(f, "KOS guild", 76, 20, addGuild)
    f.addGB:SetPoint("LEFT", f.addG, "RIGHT", 6, 0)
    f.addW = FlatButton(f, "Post a bounty", 120, 22, function() ns.ShowBounty() end)
    f.addW:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 240, 10)
    f.addW:SetScript("OnEnter", function(self)
        Tip(self, "Add a bounty", "Anyone: type the name (your target is filled in), a reward and a note. "
            .. "It goes to your guild and friends who run WatchX.")
    end)
    f.addW:SetScript("OnLeave", GameTooltip_Hide)
    f.addW:Hide()
    -- Standings: the two lists
    f.stWanted = FlatButton(f, "Most wanted", 110, 22, function() f.stView = "wanted"; ns.RefreshHistory() end)
    f.stWanted:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 300, 10)
    f.stWanted:SetScript("OnEnter", function(self)
        Tip(self, "Most wanted", "The enemy players who have killed you, your guild and your friends the most, and how often you killed them back.")
    end)
    f.stWanted:SetScript("OnLeave", GameTooltip_Hide)
    f.stHunt = FlatButton(f, "Hunters", 90, 22, function() f.stView = "hunters"; ns.RefreshHistory() end)
    f.stHunt:SetPoint("LEFT", f.stWanted, "RIGHT", 4, 0)
    f.stHunt:SetScript("OnEnter", function(self)
        Tip(self, "Hunters", "You, your guild and your friends: kills on enemy players (on KOS players too), and how often they got killed.")
    end)
    f.stHunt:SetScript("OnLeave", GameTooltip_Hide)
    f.stWanted:Hide(); f.stHunt:Hide()
    if ns.BuildKillboard then ns.BuildKillboard(f) end
    if ns.BuildPlayerCard then ns.BuildPlayerCard(f) end
    if ns.BuildMe then ns.BuildMe(f) end
    if ns.BuildListPage then ns.BuildListPage(f) end

    f:SetScript("OnShow", function(self) ns.RefreshHistory(); if ns.Modernize then ns.Modernize(self) end end)   -- (SetScript takes Window's own hook away: the look again, after the rows are made)
    f:Hide()
    return f
end

function ns.RefreshHistory()
    if not (history and history:IsShown()) then return end
    local f, d, now = history, db(), time()
    local guildsTab = f.tab == "guilds"
    local wantedTab = f.tab == "wanted"
    local standTab = f.tab == "standings"
    local huntersView = standTab and f.stView == "hunters"
    local cols = standTab and (huntersView and ns.STCOLS.hunters or ns.STCOLS.wanted) or guildsTab and GCOLS or wantedTab and WCOLS or PCOLS
    for _, b in ipairs(f.tabs) do
        ns.TabState(b, b.key == f.tab)
        if b.icon and b.ic and b.key ~= "me" then ns.SetIC(b.icon, ns.IC[b.ic]) end
    end
    if f.lp then f.lp:Hide() end   -- (shown again below for a list)
    -- an enemy's card: instead of the tab's list
    if f.pcKey and f.pc and ns.RefreshPlayerCard(f) then
        f.pc:Show()
        if f.me then f.me:Hide() end   -- (opened from your own page: in its place, not over it – seen in game)
        if f.filterBtn then f.filterBtn:Hide() end
        if f.kb then f.kb:Hide() end
        f.scroll:Hide()
        for _, h in ipairs(f.heads) do h:Hide() end
        f.addG:Hide(); f.addGB:Hide(); f.addW:Hide(); f.stWanted:Hide(); f.stHunt:Hide()
        f.count:SetText("")
        f.hint:SetText("< Back: the list again  ·  More...: the guild, tell others, forget")
        return
    end
    if f.pc then f.pc:Hide() end
    -- Me: your own page
    if f.me then f.me:SetShown(f.tab == "me") end
    if f.tab == "me" and f.me then
        if f.filterBtn then f.filterBtn:Hide() end
        if f.kb then f.kb:Hide() end
        f.scroll:Hide()
        for _, h in ipairs(f.heads) do h:Hide() end
        f.addG:Hide(); f.addGB:Hide(); f.addW:Hide(); f.stWanted:Hide(); f.stHunt:Hide()
        f.count:SetText("")
        f.hint:SetText("Only you see this  ·  click an enemy: everything about them")
        ns.RefreshMe(f)
        return
    end
    -- Standings: the Killboard instead of the list
    if f.kb then f.kb:SetShown(standTab) end
    f.scroll:SetShown(not standTab)
    if standTab and f.kb then
        for _, h in ipairs(f.heads) do h:Hide() end
        f.addG:Hide(); f.addGB:Hide(); f.addW:Hide(); f.stWanted:Hide(); f.stHunt:Hide()
        f.count:SetText("")
        f.hint:SetText("Click a row for their card on the right, or an enemy for all about them")
        ns.RefreshKillboard(f)
        return
    end
    f.addG:SetShown(guildsTab); f.addGB:SetShown(guildsTab)
    f.addW:SetShown(f.tab == "wanted")
    f.stWanted:SetShown(standTab); f.stHunt:SetShown(standTab)
    f.stWanted:SetAlpha(huntersView and 0.5 or 1); f.stHunt:SetAlpha(huntersView and 1 or 0.5)
    f.hint:SetText(guildsTab and "Click a guild for its card, right-click to KOS it or see its players"
        or f.tab == "avoid" and "Click a player for their card, right-click for a note or to take them off"
        or f.tab == "good" and "Click a player for their card to invite or whisper, right-click for more"
        or f.tab == "notes" and "Click a player for their card, right-click for a note, KOS and more"
        or wantedTab and "Click a bounty for its card, right-click to edit it, take it down or mark it paid"
        or huntersView and "Point at one to see who they've killed and who's killed them"
        or standTab and "Point at one to see who they've killed, click for KOS, a note or a bounty"
        or "Click for details, double-click for their page, right-click for KOS, a bounty and more")
    -- headers
    local srt = f.sort[f.SortSet()]
    local x = 12
    for i, h in ipairs(f.heads) do
        local col = cols[i]
        if col then
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", f, "TOPLEFT", x, -72)
            h:SetWidth(ColWidths(cols)[i] - 2)
            h.key, h.num = col.key, col.num
            h.text:SetJustifyH(col.j)
            h.text:SetText(col.label .. (srt[1] == col.key and (srt[2] and " v" or " ^") or ""))
            h:Show()
            x = x + ColWidths(cols)[i]
        else
            h:Hide()
        end
    end
    local q = ns.Trim(f.search:GetText() or ""):lower()
    f.lastQ = q
    if f.searchT then f.searchT:Cancel(); f.searchT = nil end
    f.search.hint:SetShown(q == "" and not f.search:HasFocus())
    f.clear:SetShown(q ~= "")
    f.back:SetShown(f.backTo ~= nil and f.tab ~= "guilds")
    local function match(...)
        if q == "" then return true end
        for i = 1, select("#", ...) do
            local v = select(i, ...)
            if type(v) == "string" and v:lower():find(q, 1, true) then return true end
        end
    end
    local items, total = {}, 0
    local function Who(name) return ns.IsMe and ns.IsMe(name) and (ns.AccentCode() .. "you|r") or ((name or "?"):gsub("%-", " ")) end
    local function Top(map, show)   -- the one with the most, "Kari Berg 4"
        local best, n = nil, 0
        for k, c in pairs(map) do if c > n or (c == n and tostring(k) < tostring(best)) then best, n = k, c end end
        return best and (show(best) .. " " .. n) or "-", best
    end
    if standTab then
        local st = ns.Standings and ns.Standings() or { enemies = {}, hunters = {} }
        local list = huntersView and st.hunters or st.enemies
        total = #list
        -- ranked: most wanted by how often they've killed you and yours (then how often you've killed them);
        -- hunters by kills (then KOS kills)
        if huntersView then
            table.sort(list, function(a, b) if a.kills ~= b.kills then return a.kills > b.kills end return a.kosKills > b.kosKills end)
        else
            table.sort(list, function(a, b) if a.ganks ~= b.ganks then return a.ganks > b.ganks end return a.kills > b.kills end)
        end
        for rank, e in ipairs(list) do
            if huntersView then
                local topText = Top(e.victims, function(k) local r = d.enemies[k]; return (r and r.name) or k end)
                if match(e.name, topText) then
                    items[#items + 1] = { h = e, rank = rank, name = (e.name or ""):lower(), kills = e.kills, kosKills = e.kosKills,
                        deaths = e.deaths, top = topText:lower(), topText = topText, last = e.last, lastSeen = e.last }
                end
            else
                local r = e.r or {}
                local topText = Top(e.hunters, function(k) return (k:gsub("%-", " ")) end)
                if match(r.name, e.key, r.guild, r.class, r.note) then
                    items[#items + 1] = { key = e.key, r = r, e = e, rank = rank, kos = ns.IsKOS(e.key, nil, r.guild),
                        name = (r.name or e.key):lower(), class = r.class or "", guild = (r.guild or "~"):lower(), ganks = e.ganks,
                        kills = e.kills, top = topText:lower(), topText = topText, last = e.last, lastSeen = r.lastSeen or 0 }
                end
            end
        end
    elseif guildsTab then
        local byG = {}
        for key, r in pairs(d.enemies) do
            if r.guild then
                local g = byG[r.guild:lower()]
                if not g then
                    g = { name = r.guild, players = 0, kosPlayers = 0, kills = 0, deaths = 0, lastSeen = 0 }
                    byG[r.guild:lower()] = g
                end
                g.players = g.players + 1
                if r.kos then g.kosPlayers = g.kosPlayers + 1 end
                g.kills, g.deaths = g.kills + (r.kills or 0), g.deaths + (r.deaths or 0)
                g.lastSeen = math.max(g.lastSeen, r.lastSeen or 0)
            end
        end
        for lower, name in pairs(d.kosGuilds) do   -- blacklisted guilds you haven't met yet
            if not byG[lower] then byG[lower] = { name = name, players = 0, kosPlayers = 0, kills = 0, deaths = 0, lastSeen = 0 } end
        end
        for lower, g in pairs(byG) do
            total = total + 1
            g.kos = d.kosGuilds[lower] and 1 or 0
            if match(g.name) then items[#items + 1] = g end
        end
    else
        for key, r in pairs(d.enemies) do
            total = total + 1
            local kos = ns.IsKOS(key, nil, r.guild)
            local ok = f.tab == "all" or (f.tab == "kos" and kos) or (f.tab == "avoid" and r.avoid) or (f.tab == "good" and r.good) or (f.tab == "wanted" and r.wanted) or (f.tab == "notes" and r.note)
            if ok and ns.ListFilterPasses then ok = ns.ListFilterPasses(f, key, r, kos) end   -- (the Filter button)
            if ok and f.guildFilter and (r.guild or ""):lower() ~= f.guildFilter then ok = false end   -- one guild's players
            if ok and match(r.name, key, r.guild, r.zone, r.note, r.class, r.kosFrom, r.kosBy) then
                -- the text columns in lower case once here, so the sort compares them as they are
                items[#items + 1] = { key = key, r = r, kos = kos, name = (r.name or key):lower(), level = r.level or 0,
                    class = r.class or "", guild = (r.guild or "~"):lower(), kills = r.kills or 0, deaths = r.deaths or 0,
                    seen = r.seen or 0, lastSeen = r.lastSeen or (type(r.seenAt) == "table" and r.seenAt.t) or 0,
                    zone = (r.zone or "~"):lower(), note = (r.note or "~"):lower(),
                    -- the Marks column: your own KOS, then each one's by who it came from; then WANTED, avoid, a note
                    marks = kos and ("1" .. (ns.KOSSource(r, kos) or ""):lower()) or (r.wanted and "2") or (r.avoid and "3") or (r.note and "4") or "9",
                    -- KOS / Added by: yours first, then each one's; Wanted: the reward (open ones)
                    kosBy = (kos and select(2, ns.KOSBy(r, kos))) or "9",
                    reward = (r.wanted and ns.WantedState and ns.WantedState(r.wanted).open and (tonumber(r.wanted.copper) or 0)) or 0 }
                local w = r.wanted
                if wantedTab and w then
                    local it = items[#items]
                    it.reward, it.by, it.posted = w.copper or 0, (w.by or "~"):lower(), w.t or 0
                    local st = ns.WantedState(w)
                    it.st = st
                    it.status = st.settled and "4" or (st.kills > 0 and "3") or "1"
                    it.claimed = tonumber(st.kills) or 0   -- (the Kills column sorts by these)
                    it.note = (w.note or "~"):lower()
                    -- what you owe first, then what you're owed, the open ones, the rest
                    it.group = (st.owe > 0) and 1 or (st.owed > 0) and 2 or st.open and 3 or (not st.settled) and 4 or 5
                end
            end
        end
    end
    local sk, desc = srt[1], srt[2]
    table.sort(items, function(a, b)
        if wantedTab and a.group ~= b.group then return (a.group or 9) < (b.group or 9) end   -- what you owe first
        local va, vb = a[sk], b[sk]
        if guildsTab and type(va) == "string" then va, vb = va:lower(), tostring(vb or ""):lower() end   -- (players: lower already)
        if va == vb then return (a.lastSeen or 0) > (b.lastSeen or 0) end
        if desc then return va > vb end
        return va < vb
    end)
    if f.PaintWax then f.PaintWax() end
    -- the Filter button: All players and KOS only
    if f.filterBtn then
        local label, active = ns.ListFilterLabel(f)
        f.filterBtn:SetShown(label ~= nil and not standTab)
        if label then SetButtonText(f.filterBtn, (active and ns.AccentCode() or "") .. "Show: " .. label .. (active and "|r" or "") .. "  |cffa0a0a0»|r") end
    end
    -- the list in the Killboard's look: tiles, rows with an icon, the chosen one's card
    if f.lp and ns.RenderListPage and not standTab then
        f.scroll:Hide()
        for _, h in ipairs(f.heads) do h:Hide() end
        f.lp:Show()
        local shown = ns.RenderListPage(f, items, total)
        local what = guildsTab and "guilds" or wantedTab and "bounties" or "enemy players"
        local only = ({ kos = "KOS players", notes = "players with a note", avoid = "players you avoid", good = "players good to play with" })[f.tab]
        local head
        if wantedTab then head = #items .. " " .. what
        elseif only then   -- (a part of them: say how many of that, not "of 438")
            head = #items .. " " .. only .. "|cffa0a0a0, and " .. total .. " enemy players met in all|r"
        elseif shown == total then head = total .. " " .. what .. (guildsTab and "" or " met")
        else head = "Showing " .. shown .. " of " .. total .. " " .. what end
        f.count:SetText(head
            .. (f.guildFilter and not guildsTab and ("  " .. ns.AccentCode() .. "in <" .. (f.guildName or f.guildFilter) .. ">|r") or "")
            .. (#items > HIST_MAX and (" (first " .. HIST_MAX .. ")") or ""))
        return
    end
end

-- a day's heading in the lists: whole calendar days (as the days are grouped), not 24-hour periods
function ns.DaysAgo(now, t)
    local a, b = date("*t", now), date("*t", t)
    local n = math.floor((now - t) / 86400)
    if type(a) == "table" and type(b) == "table" then
        a.hour, a.min, a.sec, b.hour, b.min, b.sec = 12, 0, 0, 12, 0, 0
        n = math.floor((time(a) - time(b)) / 86400 + 0.5)
    end
    return n == 1 and "1 day ago" or (n .. " days ago")
end
function ns.ShowHistory(tab)
    history = history or BuildHistory()
    if tab then   -- opened for a tab: no old search, guild or Back from last time
        history.tab, history.backTo, history.guildFilter = tab, nil, nil
        history.pcKey = nil   -- (nor a player's card left open when it was last closed: the tab asked for)
        if (history.search:GetText() or "") ~= "" then history.search:SetText("") end
    end
    if history:IsShown() then ns.RefreshHistory() else history:Show() end   -- (showing it refreshes it)
    history:Raise()
end

-- ---------------------------------------------------------------- an enemy's card (click one anywhere in the window)
-- Everything WatchX knows about one enemy, as in the sketch: KOS (from whom, when) and the bounty up top with the
-- buttons; Seen (last, by whom, where with the spot, lately, where they usually are, the note), Fights (who they've
-- killed of you and yours, who's killed them, your killing blows), Bounty & latest; the whole history under it.
do
    local BOX_H = 192
    local SKULL, COIN, BONE, SWORDS = ns.IC.skull, ns.IC.coin, ns.IC.bone, ns.IC.swords
    local function Show(name) return ((name or "?"):gsub("%-", " ")) end
    local function Ago(t) return ns.AgoLong and ns.AgoLong(math.max(0, time() - (t or time()))) or "" end
    local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255)) end
    local function Who(name)   -- one of you, in your side's colour ("You" for you)
        local rel = ns.RelOf(name)
        local r, g, b = ns.RelColor(rel)
        return Hex(r, g, b) .. (rel == "you" and "You" or Show(name)) .. "|r", rel
    end
    local function RelIconOf(name) local rel = ns.RelOf(name) return function(tex) ns.RelIcon(tex, rel); tex:SetSize(14, 14) end end

    function ns.BuildPlayerCard(f)
        local pc = CreateFrame("Frame", nil, f)
        pc:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -72)
        pc:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 36)
        pc:Hide()
        f.pc = pc
        local W = HIST_W - 28
        pc.icon = pc:CreateTexture(nil, "ARTWORK")
        pc.icon:SetSize(46, 46)
        pc.icon:SetPoint("TOPLEFT", pc, "TOPLEFT", 0, 0)
        pc.name = pc:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        pc.name:SetPoint("TOPLEFT", pc.icon, "TOPRIGHT", 10, 0)
        pc.line = pc:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        pc.line:SetPoint("TOPLEFT", pc.name, "BOTTOMLEFT", 0, -2)
        pc.badges = pc:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        pc.badges:SetPoint("TOPLEFT", pc.line, "BOTTOMLEFT", 0, -3)
        pc.badges:SetJustifyH("LEFT")
        pc.back = FlatButton(pc, "< Back", 70, 22, function() f.pcKey = nil; ns.RefreshHistory() end)
        pc.back:SetPoint("TOPRIGHT", pc, "TOPRIGHT", 0, 0)
        pc.more = FlatButton(pc, "More...", 70, 22, function(self) if f.pcKey then ns.EnemyMenu(self, f.pcKey) end end)
        pc.more:SetPoint("RIGHT", pc.back, "LEFT", -10, 0)
        pc.note = FlatButton(pc, "Note", 70, 22, function()
            local r = f.pcKey and db().enemies[f.pcKey]
            if r then StaticPopup_Show("WATCHX_NOTE", r.name, nil, f.pcKey) end
        end)
        pc.note:SetPoint("RIGHT", pc.more, "LEFT", -4, 0)
        pc.bounty = FlatButton(pc, "Bounty", 96, 22, function() if f.pcKey and ns.ShowBounty then ns.ShowBounty(f.pcKey) end end)
        pc.bounty:SetPoint("RIGHT", pc.note, "LEFT", -4, 0)
        pc.kos = FlatButton(pc, "KOS", 100, 22, function()
            local r = f.pcKey and db().enemies[f.pcKey]
            if r then ns.SetKOS(f.pcKey, not r.kos); ns.RefreshHistory() end
        end)
        pc.kos:SetPoint("RIGHT", pc.bounty, "LEFT", -4, 0)
        local bw = math.floor((W - 16) / 3)
        pc.boxes = {}
        for i = 1, 3 do
            local b = ns.KBField(CreateFrame("Frame", nil, pc))
            b:SetSize(bw, BOX_H)
            b:SetPoint("TOPLEFT", pc, "TOPLEFT", (i - 1) * (bw + 8), -58)
            b.lines = ns.KBLines(b, 10, bw - 20)
            pc.boxes[i] = b
        end
        local h = ns.KBField(CreateFrame("Frame", nil, pc))
        h:SetPoint("TOPLEFT", pc, "TOPLEFT", 0, -58 - BOX_H - 8)
        h:SetPoint("BOTTOMRIGHT", pc, "BOTTOMRIGHT", 0, 0)
        pc.hist = h
        h.title = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h.title:SetPoint("TOPLEFT", h, "TOPLEFT", 10, -8)
        h.title:SetText("HISTORY")
        h.title:SetTextColor(TH.head[1], TH.head[2], TH.head[3])
        h.filters = {}
        local prev
        for i = 4, 1, -1 do
            local spec = ({ { "all", "All" }, { "kill", "Kills" }, { "bounty", "Bounties" }, { "death", "Deaths" } })[i]
            local b = FlatButton(h, spec[2], 70, 20, function() f.pcFilter = spec[1]; ns.RefreshHistory() end)
            b.key = spec[1]
            if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", h, "TOPRIGHT", -8, -4) end
            prev = b
            h.filters[#h.filters + 1] = b
        end
        local scroll = CreateFrame("ScrollFrame", nil, h, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", h, "TOPLEFT", 6, -28)
        scroll:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -26, 6)
        h.child = CreateFrame("Frame", nil, scroll)
        h.child:SetSize(W - 40, 10)
        scroll:SetScrollChild(h.child)
        h.lines = ns.KBLines(h.child, 4, W - 48)
        h.foot = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h.foot:SetPoint("LEFT", h.title, "RIGHT", 12, 0)
        return pc
    end

    -- one enemy's events, newest first: { kind = "kill" | "death" | "bounty", t, z, who (names), kos, copper, paid }
    function ns.EnemyEvents(key)
        local out, r = {}, db().enemies[key]
        local L = ns.KOSLogFor and ns.KOSLogFor(key)
        local kos = r and ns.IsKOS(key, nil, r.guild)
        for _, k in ipairs(L and L.k or {}) do
            local names = {}
            for n in pairs(k.by or {}) do names[#names + 1] = n end
            table.sort(names)
            out[#out + 1] = { kind = "kill", t = k.t or 0, z = k.z, who = names, kos = kos }
        end
        for _, g in ipairs(L and L.g or {}) do out[#out + 1] = { kind = "death", t = g.t or 0, z = g.z, who = { g.who }, p = g.p, with = g.with } end
        local w = r and r.wanted
        if type(w) == "table" and ns.WantedClaims then
            for _, c in ipairs(ns.WantedClaims(w)) do
                out[#out + 1] = { kind = "bounty", t = c.t or 0, z = c.zone, who = { c.full or c.by }, copper = math.floor(w.copper or 0), paid = c.paid and true or false }
            end
        end
        table.sort(out, function(a, b) return a.t > b.t end)
        return out
    end

    function ns.RefreshPlayerCard(f)
        local pc, key = f.pc, f.pcKey
        local r = key and db().enemies[key]
        if not (pc and r) then f.pcKey = nil return false end
        local now = time()
        -- the head
        local coords = r.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[r.class]
        if coords then
            pc.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            pc.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        else
            pc.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
            pc.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
        local cr, cg, cb = ClassColor(r.class)
        pc.name:SetText(Show(r.name or key))
        pc.name:SetTextColor(cr, cg, cb)
        pc.line:SetText(ns.LvlPrefix(r.level) .. (r.race and (r.race .. " ") or "") .. ClassName(r.class)
            .. (r.guild and ("  ·  |cff40ff40<" .. r.guild .. ">|r") or ""))
        local kos, why = ns.IsKOS(key, nil, r.guild)
        local badges = {}
        if r.kos then badges[#badges + 1] = "|cffff3030KOS|r |cffaaaaaa" .. ns.KOSWho(r, Ago) .. "|r" end
        if why == "guild" or (r.guild and db().kosGuilds[r.guild:lower()]) then badges[#badges + 1] = "|cffff6060KOS guild|r" end
        local w = ns.Wanted and ns.Wanted(key)
        local st = w and ns.WantedState(w)
        if w then
            badges[#badges + 1] = "|cffffa000WANTED " .. (ns.WantedReward(w) or "") .. "|r"
                .. (st.limit > 1 and (" |cffaaaaaa" .. st.kills .. "/" .. st.limit .. " kills|r") or "")
                .. (w.by and (" |cffaaaaaaby " .. Show(w.by) .. "|r") or "")
        end
        if r.avoid then badges[#badges + 1] = "|cffff9a40Avoid|r" end
        pc.badges:SetText(#badges > 0 and table.concat(badges, "    ") or "|cff808080Not on KOS, no bounty|r")
        SetButtonText(pc.kos, r.kos and "|cffff9090Take off KOS|r" or "|cffff4040Put on KOS|r")
        -- (a friendly player – on your Avoid list – gets no KOS or bounty; someone else's bounty: only they change it)
        local enemy = not ns.IsEnemyRecord or ns.IsEnemyRecord(f.pcKey, r)
        local theirs = r.wanted and not ns.WantedMine(r.wanted)
        pc.kos:SetShown(enemy and true or false)
        pc.bounty:SetShown((enemy and not theirs) and true or false)
        SetButtonText(pc.bounty, r.wanted and "|cffffa000Edit bounty|r" or "|cffffa000Post a bounty|r")
        SetButtonText(pc.note, r.note and "Edit note" or "Note")
        -- Seen
        local L = pc.boxes[1].lines
        L:Reset(-6)
        L:Head("Seen", TH.head[1], TH.head[2], TH.head[3])
        local a = r.seenAt
        local by = (type(a) == "table" and type(a.by) == "string" and not ns.IsMe(a.by)) and (" by " .. Who(a.by)) or ""
        L:Line(nil, "|cffa0a0a0Last|r   " .. ((a and a.t) and (Ago(a.t) .. " ago" .. by) or (r.lastSeen and (Ago(r.lastSeen) .. " ago")) or "never"))
        if a and a.z then
            local wl = L:Line(nil, "|cffa0a0a0Where|r   " .. ns.ShortPlace(a.z) .. ((a.x and a.y) and ("  " .. ns.AccentCode() .. ("%.1f, %.1f"):format(a.x * 100, a.y * 100) .. "|r") or ""),
                (a.m and a.x) and (ns.AccentCode() .. "on the map »|r") or nil)
            if a.m and a.x and ns.ShowSeenOnMap then L:Click(wl, function() ns.ShowSeenOnMap(key) end) end
        end
        L:Line(nil, "|cffa0a0a0First|r   " .. (r.firstSeen and (Ago(r.firstSeen) .. " ago") or "?") .. "     |cffa0a0a0Times|r  " .. (r.seen or 0))
        if type(r.where) == "table" and #r.where > 0 then
            local list, had = {}, {}
            for _, wh in ipairs(r.where) do
                local z = ns.ShortPlace(wh.z)
                if not had[z] then had[z] = true; list[#list + 1] = z .. " |cffa0a0a0" .. Ago(wh.t) .. "|r" end
                if #list >= 2 then break end   -- (the box is narrow: the usual places are under it)
            end
            L:Line(nil, "|cffa0a0a0Lately|r   " .. table.concat(list, " · "))
        end
        local usual = ns.UsualPlaces and ns.UsualPlaces(key, 3) or {}
        if #usual > 0 then
            L:Head("Usual places", TH.head[1], TH.head[2], TH.head[3])
            for _, u in ipairs(usual) do L:Line(nil, ns.ShortPlace(u[1]), "×" .. u[2]) end
        end
        if r.note then L:Line(nil, "|cffffff99Note: " .. r.note .. "|r") end
        -- Fights
        local ev = ns.EnemyEvents(key)
        -- (you and yours: you, your guild and your friends – what's shared; yours alone in brackets)
        local killedUs, weKilled, killedMe, iKilled, hisVictims, hisKillers = 0, 0, 0, 0, {}, {}
        for _, e in ipairs(ev) do
            if e.kind == "death" then
                killedUs = killedUs + 1
                local n = e.who[1]
                if n then hisVictims[n] = (hisVictims[n] or 0) + 1 end
                if n and ns.IsMe(n) then killedMe = killedMe + 1 end
            elseif e.kind == "kill" then
                weKilled = weKilled + 1
                for _, n in ipairs(e.who) do
                    hisKillers[n] = (hisKillers[n] or 0) + 1
                    if ns.IsMe(n) then iKilled = iKilled + 1 end
                end
            end
        end
        L = pc.boxes[2].lines
        L:Reset(-6)
        L:Head("Fights", TH.head[1], TH.head[2], TH.head[3])
        L:Line(nil, "|cffff5a5aKilled you and yours " .. killedUs .. "×|r  |cffa0a0a0(you " .. killedMe .. "×)|r")
        L:Line(nil, "|cff5fdc5fYou and yours killed them " .. weKilled .. "×|r  |cffa0a0a0(you " .. iKilled .. "×)|r")
        local function Top(map, title, cr2, cg2, cb2)
            L:Head(title, cr2, cg2, cb2)
            local list = {}
            for n, c in pairs(map) do list[#list + 1] = { n, c } end
            table.sort(list, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[1] < y[1] end)
            if #list == 0 then L:Line(nil, "|cff808080nobody|r") end
            for i = 1, math.min(2, #list) do L:Line(RelIconOf(list[i][1]), (Who(list[i][1])), "×" .. list[i][2]) end
            if #list > 2 then L.pool[L.n].right:SetText("×" .. list[2][2] .. "  |cffa0a0a0+" .. (#list - 2) .. "|r") end
        end
        Top(hisVictims, "Who they killed", 1, 0.35, 0.35)
        Top(hisKillers, "Who killed them", 0.37, 0.86, 0.37)
        if (r.kbs or 0) > 0 then L:Line(nil, ns.AccentCode() .. "Your killing blows on them: " .. r.kbs .. "|r") end
        -- Bounty & latest
        L = pc.boxes[3].lines
        L:Reset(-6)
        L:Head("Bounty", 1, 0.63, 0)
        if w then
            L:Line(COIN, "|cffffa000" .. (ns.WantedReward(w) or "?") .. (st.limit > 1 and " a kill" or "") .. "|r", st.kills .. "/" .. st.limit .. " kills")
            L:Line(nil, "|cffa0a0a0Posted by|r " .. (w.by and (Who(w.by)) or "?") .. (w.t and ("  |cffa0a0a0" .. Ago(w.t) .. " ago|r") or ""))
            local shown = 0
            for _, e in ipairs(ev) do
                if e.kind == "bounty" and shown < 2 then
                    shown = shown + 1
                    L:Line(RelIconOf(e.who[1]), (Who(e.who[1])) .. (e.z and ("  |cffa0a0a0" .. ns.ShortPlace(e.z) .. "|r") or ""),
                        e.paid and "|cff5fdc5fpaid|r" or "|cffffa000owed|r")
                end
            end
        else
            L:Line(nil, "|cff808080No bounty on them.|r")
        end
        L:Head("Latest fights", TH.head[1], TH.head[2], TH.head[3])
        local shown = 0
        for _, e in ipairs(ev) do
            if e.kind ~= "bounty" and shown < 3 then
                shown = shown + 1
                local who = {}
                for i, n in ipairs(e.who) do if i <= 2 then who[#who + 1] = (Who(n)) end end
                local text = e.kind == "kill" and (table.concat(who, ", ") .. " killed them") or ("they killed " .. (who[1] or "?"))
                L:Line(e.kind == "kill" and SWORDS or BONE, text .. (e.z and ("  |cffa0a0a0" .. ns.ShortPlace(e.z) .. "|r") or ""), "|cffa0a0a0" .. Ago(e.t) .. "|r")
            end
        end
        if shown == 0 then L:Line(nil, "|cff808080No fights yet.|r") end
        -- the history: every fight and bounty kill, by day
        local h, filter = pc.hist, f.pcFilter or "all"
        for _, b in ipairs(h.filters) do ns.TabState(b, b.key == filter) end
        L = h.lines
        L:Reset(0)
        local lastDay, n = nil, 0
        local today = date("%Y-%m-%d", now)
        local yesterday = date("%Y-%m-%d", now - 86400)
        for _, e in ipairs(ev) do
            if filter == "all" or e.kind == filter then
                n = n + 1
                local day = date("%Y-%m-%d", e.t)
                if day ~= lastDay then
                    lastDay = day
                    L:Head(day == today and "Today" or day == yesterday and "Yesterday" or ns.DaysAgo(now, e.t), 0.62, 0.57, 0.51)
                end
                local who = {}
                for i, nm in ipairs(e.who) do if i <= 3 then who[#who + 1] = (Who(nm)) end end
                local text, icon
                if e.kind == "kill" then text, icon = table.concat(who, ", ") .. " killed them" .. (e.kos and " |cffff3030KOS|r" or ""), e.kos and SKULL or SWORDS
                elseif e.kind == "death" then text, icon = "they killed " .. (who[1] or "?") .. ns.DeathPct(e.p) .. ns.DeathWith(e.with, 1), BONE
                else text, icon = (who[1] or "?") .. " claimed |cffffa000" .. ns.GoldText(e.copper) .. "|r on them" .. (e.paid and "  |cff5fdc5fpaid|r" or "  |cffffa000owed|r"), COIN end
                L:Line(icon, text .. (e.z and ("  |cffa0a0a0· " .. ns.ShortPlace(e.z) .. "|r") or ""), "|cffa0a0a0" .. date("%H:%M", e.t) .. "|r")
            end
        end
        if n == 0 then L:Line(nil, "|cff808080Nothing of that kind yet.|r") end
        h.child:SetHeight(math.max(10, -L.y))
        h.foot:SetText(n .. " of " .. #ev .. " · kept for 60 days")
        return true
    end

    function ns.ShowPlayerCard(key)
        if not (key and db().enemies[key]) then return end
        history = history or BuildHistory()
        history.pcKey, history.pcFilter = key, "all"
        if history:IsShown() then ns.RefreshHistory() else history:Show() end
        history:Raise()
    end
end

-- ---------------------------------------------------------------- Me (History > Me): you
-- Only you see it: your kills, killing blows and deaths, KOS kills, the bounties you've won and posted, what you owe
-- and are owed, who you killed most and who killed you most, your lists, the cards you got – and all of it in time,
-- newest first, with filters.
do
    local BOX_H = 168
    local SKULL, COIN, BONE, SWORDS = ns.IC.skull, ns.IC.coin, ns.IC.bone, ns.IC.swords
    local KB, NOTE, STEALTH = ns.IC.kb, ns.IC.note, ns.IC.stealth
    local FILTER = { kills = { kill = true }, deaths = { death = true },
        bounties = { post = true, claim = true, claimedMine = true, paidIn = true, paidOut = true },
        lists = { kos = true, note = true }, warnings = { warnKos = true, warnWanted = true, warnStealth = true } }
    local function Show(name) return ((name or "?"):gsub("%-", " ")) end
    local function Ago(t) return ns.AgoLong and ns.AgoLong(math.max(0, time() - (t or time()))) or "" end
    local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255)) end
    local function Who(name)
        local rel = ns.RelOf(name)
        local r, g, b = ns.RelColor(rel)
        return Hex(r, g, b) .. (rel == "you" and "You" or Show(name)) .. "|r"
    end

    function ns.BuildMe(f)
        local me = CreateFrame("Frame", nil, f)
        me:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -72)
        me:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 36)
        me:Hide()
        f.me = me
        local W = HIST_W - 28
        me.portrait = me:CreateTexture(nil, "ARTWORK")
        me.portrait:SetSize(44, 44)
        me.portrait:SetPoint("TOPLEFT", me, "TOPLEFT", 0, 0)
        me.name = me:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        me.name:SetPoint("TOPLEFT", me.portrait, "TOPRIGHT", 10, -2)
        me.line = me:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        me.line:SetPoint("TOPLEFT", me.name, "BOTTOMLEFT", 0, -3)
        me.post = FlatButton(me, "|cffffa000Put a bounty|r", 110, 22, function() if ns.ShowBounty then ns.ShowBounty() end end)
        me.post:SetPoint("TOPRIGHT", me, "TOPRIGHT", 0, -2)
        me.owe = me:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        me.owe:SetPoint("TOPRIGHT", me.post, "BOTTOMRIGHT", 0, -4)
        -- six tiles
        local tw = math.floor((W - 40) / 6)
        me.tiles = {}
        local specs = { { SWORDS, "Kills" }, { KB, "Killing blows" }, { BONE, "Deaths" }, { SKULL, "KOS kills" },
            { COIN, "Bounties won" }, { COIN, "Bounties posted" } }
        for i, spec in ipairs(specs) do
            local t = ns.KBField(CreateFrame("Frame", nil, me))
            t:SetSize(tw, 42)
            t:SetPoint("TOPLEFT", me, "TOPLEFT", (i - 1) * (tw + 8), -52)
            t.icon = t:CreateTexture(nil, "ARTWORK")
            t.icon:SetSize(24, 24)
            t.icon:SetPoint("LEFT", t, "LEFT", 8, 0)
            t.icon:SetTexture(spec[1][1])
            if spec[1][2] then t.icon:SetTexCoord(spec[1][2], spec[1][3], spec[1][4], spec[1][5]) else t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
            t.value = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 8, 5)
            t.value:SetPoint("RIGHT", t, "RIGHT", -4, 0)
            t.value:SetJustifyH("LEFT")
            t.value:SetWordWrap(false)
            t.label = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            t.label:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 8, -4)
            t.label:SetText(spec[2]:upper())
            me.tiles[i] = t
        end
        local bw = math.floor((W - 16) / 3)
        me.boxes = {}
        for i = 1, 3 do
            local b = ns.KBField(CreateFrame("Frame", nil, me))
            b:SetSize(bw, BOX_H)
            b:SetPoint("TOPLEFT", me, "TOPLEFT", (i - 1) * (bw + 8), -100)
            b.lines = ns.KBLines(b, 10, bw - 20)
            me.boxes[i] = b
        end
        local h = ns.KBField(CreateFrame("Frame", nil, me))
        h:SetPoint("TOPLEFT", me, "TOPLEFT", 0, -100 - BOX_H - 8)
        h:SetPoint("BOTTOMRIGHT", me, "BOTTOMRIGHT", 0, 0)
        me.hist = h
        h.title = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h.title:SetPoint("TOPLEFT", h, "TOPLEFT", 10, -8)
        h.title:SetText("YOUR HISTORY")
        h.title:SetTextColor(TH.head[1], TH.head[2], TH.head[3])
        h.foot = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h.foot:SetPoint("LEFT", h.title, "RIGHT", 12, 0)
        h.filters = {}
        local prev
        local list = { { "all", "All" }, { "kills", "Kills" }, { "deaths", "Deaths" }, { "bounties", "Bounties" },
            { "lists", "KOS & notes" }, { "warnings", "Warnings" } }
        for i = #list, 1, -1 do
            local spec = list[i]
            local b = FlatButton(h, spec[2], spec[1] == "lists" and 90 or 70, 20, function() f.meFilter = spec[1]; ns.RefreshHistory() end)
            b.key = spec[1]
            if prev then b:SetPoint("RIGHT", prev, "LEFT", -4, 0) else b:SetPoint("TOPRIGHT", h, "TOPRIGHT", -8, -4) end
            prev = b
            h.filters[#h.filters + 1] = b
        end
        local scroll = CreateFrame("ScrollFrame", nil, h, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", h, "TOPLEFT", 6, -28)
        scroll:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -26, 6)
        h.child = CreateFrame("Frame", nil, scroll)
        h.child:SetSize(W - 40, 10)
        scroll:SetScrollChild(h.child)
        h.lines = ns.KBLines(h.child, 4, W - 48)
        return me
    end

    local function EventLine(e)
        local who = ns.EnemyText(e.key, true)
        local g = e.copper and ("|cffffa000" .. ns.GoldText(e.copper) .. "|r") or ""
        local k = e.kind
        if k == "kill" then
            local with = {}
            for i, n in ipairs(e.with or {}) do if i <= 2 then with[#with + 1] = Who(n) end end
            return (e.kb and (ns.AccentCode() .. "Killing blow|r on ") or "You killed ") .. who
                .. (#with > 0 and (" |cffa0a0a0with|r " .. table.concat(with, ", ")) or ""), e.kb and KB or SWORDS
        elseif k == "death" then return "Killed by " .. who .. ns.DeathPct(e.p) .. ns.DeathWith(e.with), BONE
        elseif k == "post" then return "You put " .. g .. " on " .. who, COIN
        elseif k == "claim" then
            return "You claimed " .. g .. " on " .. who .. " – " .. (e.paid and ("|cff5fdc5fpaid|r by " .. Who(e.who)) or (Who(e.who) .. " |cffffa000owes you|r")), COIN
        elseif k == "claimedMine" then
            return Who(e.who) .. " claimed your bounty on " .. who .. (e.paid and " – |cff5fdc5fpaid|r" or (" – |cffffa000you owe " .. ns.GoldText(e.copper) .. "|r")), COIN
        elseif k == "paidOut" then return "You paid " .. Who(e.who) .. " " .. g .. " for " .. who, COIN
        elseif k == "paidIn" then return Who(e.who) .. " paid you " .. g .. " for " .. who, COIN
        elseif k == "kos" then return "You put " .. who .. " on KOS", SKULL
        elseif k == "note" then return "Note on " .. who .. ": |cffffff99" .. (e.x or "") .. "|r", NOTE
        elseif k == "warnKos" then return "KOS card: " .. who .. " showed up", SKULL
        elseif k == "warnWanted" then return "WANTED card: " .. who, COIN
        elseif k == "warnStealth" then return "Stealth card: " .. who .. (e.x and (" – " .. e.x) or ""), STEALTH end
        return who, nil
    end

    function ns.RefreshMe(f)
        local me = f.me
        if not me then return end
        local s = ns.MyStats and ns.MyStats() or {}
        local now = time()
        if SetPortraitTexture then pcall(SetPortraitTexture, me.portrait, "player") end
        local _, class = UnitClass("player")
        local cr, cg, cb = ClassColor(class)
        local nm = UnitName("player")
        me.name:SetText((nm or "You") .. "  |cffa0a0a0(you)|r")
        me.name:SetTextColor(cr, cg, cb)
        local race = UnitRace and UnitRace("player")
        local guild = GetGuildInfo and GetGuildInfo("player")
        local rank
        local kbd = ns.Killboard and ns.Killboard()
        for i, p in ipairs(kbd and kbd.people or {}) do if p.me then rank = i end end
        me.line:SetText((UnitLevel("player") or "") .. " " .. (race and (race .. " ") or "") .. ClassName(class)
            .. (type(guild) == "string" and ("  ·  |cff40ff40<" .. guild .. ">|r") or "")
            .. (rank and ("  ·  " .. ns.AccentCode() .. "#" .. rank .. " on the Killboard|r") or ""))
        local oweN, oweC = 0, 0
        for _, o in ipairs(s.owe or {}) do oweN, oweC = oweN + 1, oweC + o.copper end
        me.owe:SetText(oweN > 0 and ("|cffffa000You owe " .. ns.GoldText(oweC) .. " – pay at a mailbox|r") or "")
        local T = me.tiles
        for i, k in ipairs({ "swords", "kb", "bone", "skull", "coin", "coin" }) do ns.SetIC(T[i].icon, ns.IC[k]) end
        T[1].value:SetText(s.kills or 0)
        T[2].value:SetText(ns.AccentCode() .. (s.kbs or 0) .. "|r")
        T[3].value:SetText(s.deaths or 0)
        T[4].value:SetText("|cffff3030" .. (s.kosKills or 0) .. "|r")
        T[5].value:SetText("|cffffa000" .. (s.won or 0) .. "|r" .. ((s.wonCopper or 0) > 0 and (" |cffffa000· " .. ns.GoldText(s.wonCopper) .. "|r") or ""))
        T[6].value:SetText((s.posted or 0) .. ((s.postedCopper or 0) > 0 and (" · " .. ns.GoldText(s.postedCopper)) or ""))
        -- your fights
        local L = me.boxes[1].lines
        L:Reset(-6)
        L:Head("Your fights", TH.head[1], TH.head[2], TH.head[3])
        L:Line(nil, "|cff5fdc5fKills " .. (s.kills or 0) .. "|r      |cffff5a5aDeaths " .. (s.deaths or 0) .. "|r", nil, nil, 18)
        L:Line(nil, "|cffa0a0a0Kills per death|r  " .. ((s.deaths or 0) > 0 and ("%.1f"):format(s.kills / s.deaths) or tostring(s.kills or 0))
            .. "     |cffa0a0a0Killing blows|r  " .. ns.AccentCode() .. (s.kbs or 0) .. "|r")
        L:Head("You killed most", 0.37, 0.86, 0.37)
        if #(s.mostKilled or {}) == 0 then L:Line(nil, "|cff808080nobody yet|r") end
        for i = 1, math.min(2, #(s.mostKilled or {})) do
            local v = s.mostKilled[i]
            local r = db().enemies[v[1]]
            L:Line(ns.KBClassDot(r and r.class), ns.EnemyText(v[1], true), "×" .. v[2], v[1])
        end
        L:Head("Killed you most", 1, 0.35, 0.35)
        if #(s.killedBy or {}) == 0 then L:Line(nil, "|cff808080nobody yet|r") end
        for i = 1, math.min(2, #(s.killedBy or {})) do
            local v = s.killedBy[i]
            local r = db().enemies[v[1]]
            L:Line(ns.KBClassDot(r and r.class), ns.EnemyText(v[1], true), "×" .. v[2], v[1])
        end
        -- your bounties
        L = me.boxes[2].lines
        L:Reset(-6)
        L:Head("Your bounties", 1, 0.63, 0)
        L:Line(nil, "|cffa0a0a0Won|r  |cffffa000" .. (s.won or 0) .. " · " .. ns.GoldText(s.wonCopper or 0) .. "|r      |cffa0a0a0Posted|r  "
            .. (s.posted or 0) .. " · " .. ns.GoldText(s.postedCopper or 0))
        L:Head("You owe", 1, 0.63, 0)
        if #(s.owe or {}) == 0 then L:Line(nil, "|cff808080nothing|r") end
        for i = 1, math.min(2, #(s.owe or {})) do
            local o = s.owe[i]
            L:Line(function(tex) ns.RelIcon(tex, ns.RelOf(o.who)); tex:SetSize(14, 14) end, Who(o.who) .. "  |cffa0a0a0· " .. ns.EnemyText(o.key) .. "|r",
                "|cffffa000" .. ns.GoldText(o.copper) .. "|r", o.key)
        end
        if #(s.owe or {}) > 2 then L:Line(nil, "|cffa0a0a0+" .. (#s.owe - 2) .. " more|r") end
        L:Head("Owed to you", 1, 0.63, 0)
        if #(s.owed or {}) == 0 then L:Line(nil, "|cff808080nothing|r") end
        for i = 1, math.min(2, #(s.owed or {})) do
            local o = s.owed[i]
            L:Line(function(tex) ns.RelIcon(tex, ns.RelOf(o.who)); tex:SetSize(14, 14) end, Who(o.who) .. "  |cffa0a0a0· " .. ns.EnemyText(o.key) .. "|r",
                "|cffffa000" .. ns.GoldText(o.copper) .. "|r", o.key)
        end
        -- your lists & warnings
        L = me.boxes[3].lines
        L:Reset(-6)
        L:Head("Your lists & warnings", TH.head[1], TH.head[2], TH.head[3])
        L:Line(nil, "|cffa0a0a0KOS you added|r", (s.kosAdded or 0) .. " players · " .. (s.kosGuilds or 0) .. " guilds")
        L:Line(nil, "|cffa0a0a0Notes written|r", tostring(s.notes or 0))
        L:Line(nil, "|cffa0a0a0Avoid|r", tostring(s.avoid or 0))
        L:Line(nil, "|cffa0a0a0Enemies met|r", (s.met or 0) .. " · " .. (s.guilds or 0) .. " guilds")
        L:Head("Warnings this week", TH.head[1], TH.head[2], TH.head[3])
        L:Line(SKULL, "KOS", tostring(s.cards and s.cards.kos or 0))
        L:Line(COIN, "WANTED", tostring(s.cards and s.cards.wanted or 0))
        L:Line(STEALTH, "Stealth", tostring(s.cards and s.cards.stealth or 0))
        -- your history
        local h, filter = me.hist, f.meFilter or "all"
        for _, b in ipairs(h.filters) do ns.TabState(b, b.key == filter) end
        local ev = ns.MyEvents and ns.MyEvents() or {}
        L = h.lines
        L:Reset(0)
        local lastDay, n = nil, 0
        local today, yesterday = date("%Y-%m-%d", now), date("%Y-%m-%d", now - 86400)
        for _, e in ipairs(ev) do
            if filter == "all" or (FILTER[filter] and FILTER[filter][e.kind]) then
                n = n + 1
                if n <= 200 then
                    local day = date("%Y-%m-%d", e.t or now)
                    if day ~= lastDay then
                        lastDay = day
                        L:Head(day == today and "Today" or day == yesterday and "Yesterday" or ns.DaysAgo(now, e.t or now), 0.62, 0.57, 0.51)
                    end
                    local text, icon = EventLine(e)
                    local where = e.z and ns.ShortPlace(e.z) or nil
                    if where and e.at then where = where .. " " .. e.at end
                    L:Line(icon, text .. (where and ("  |cffa0a0a0· " .. where .. "|r") or ""), "|cffa0a0a0" .. date("%H:%M", e.t or now) .. "|r", e.key)
                end
            end
        end
        if n == 0 then L:Line(nil, "|cff808080Nothing of that kind yet – it fills as you play.|r") end
        h.child:SetHeight(math.max(10, -L.y))
        h.foot:SetText(n .. " of " .. #ev .. " · newest first · kept for 60 days")
    end
end

-- ---------------------------------------------------------------- the lists (All players, KOS, KOS guilds, Wanted, Notes,
-- Avoid) in the Killboard's look: four tiles up top, the list on the left (an icon, the name with a line under it, a few
-- columns), and the chosen one's card on the right with its buttons. Click: its card; double-click: the whole player
-- card; right-click: the quick menu as before. Filled when shown or something changed – never per frame.
do
    local ROW, LIST_W = 30, 600
    local SKULL, COIN, BONE, HEAD = ns.IC.skull, ns.IC.coin, ns.IC.bone, ns.IC.head
    local TABARD, NOTE, SWORDS, PASS, FRIEND = ns.IC.tabard, ns.IC.note, ns.IC.swords, ns.IC.pass, ns.IC.friend
    local Plain = ns.Plain   -- (a hidden value -> nil)
    local function Show(name) return ((name or "?"):gsub("%-", " ")) end
    local function Ago(t) return ns.AgoLong and ns.AgoLong(math.max(0, time() - (t or time()))) or "" end
    local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255)) end
    local function Who(name)
        local rel = ns.RelOf(name)
        local r, g, b = ns.RelColor(rel)
        return Hex(r, g, b) .. (rel == "you" and "You" or Show(name)) .. "|r"
    end
    local function SetIcon(tex, spec)
        tex:SetTexture(spec[1])
        if spec[2] then tex:SetTexCoord(spec[2], spec[3], spec[4], spec[5]) else tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    end
    local function ClassIcon(tex, class)
        local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        if c then
            tex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            tex:SetTexCoord(c[1], c[2], c[3], c[4])
        else
            SetIcon(tex, HEAD)
        end
    end
    -- the columns of each kind of list: { label, x, width, justify, sort key }
    local COLS = {
        player = { { "Player", 34, 176, "LEFT", "name" }, { "Last seen", 216, 122, "LEFT", "lastSeen" },
            { "Fights", 344, 80, "LEFT", "kills" }, { "KOS", 430, 86, "LEFT", "kosBy" }, { "Wanted", 522, 60, "LEFT", "reward" } },
        kos = { { "Player", 34, 186, "LEFT", "name" }, { "Last seen", 226, 124, "LEFT", "lastSeen" },
            { "Fights", 356, 82, "LEFT", "kills" }, { "Added by", 444, 138, "LEFT", "kosBy" } },
        notes = { { "Player", 34, 180, "LEFT", "name" }, { "Note", 220, 250, "LEFT", "note" }, { "Last seen", 476, 104, "LEFT", "lastSeen" } },
        avoid = { { "Player", 34, 180, "LEFT", "name" }, { "Note", 220, 250, "LEFT", "note" }, { "Last seen", 476, 104, "LEFT", "lastSeen" } },
        good = { { "Player", 34, 180, "LEFT", "name" }, { "Note", 220, 250, "LEFT", "note" }, { "Last seen", 476, 104, "LEFT", "lastSeen" } },
        wanted = { { "Wanted", 34, 196, "LEFT", "name" }, { "Reward", 236, 92, "LEFT", "reward" }, { "Kills", 334, 76, "LEFT", "claimed" },
            { "Posted by", 416, 74, "LEFT", "by" }, { "Status", 494, 86, "LEFT", "status" } },
        guild = { { "Guild", 34, 200, "LEFT", "name" }, { "Players", 240, 70, "LEFT", "players" }, { "KOS", 314, 60, "LEFT", "kosPlayers" },
            { "Fights", 380, 90, "LEFT", "kills" }, { "Last seen", 476, 104, "LEFT", "lastSeen" } },
    }
    -- a guild's quick menu (right-click): KOS it or take it off, show its players
    function ns.GuildMenu(anchor, g)
        local f = history
        local on = ns.db.kosGuilds[g:lower()] ~= nil
        ns.ShowMenu(anchor, "<" .. g .. ">", {
            { on and "Take the guild off KOS" or "|cffff4040KOS guild|r", function() ns.SetGuildKOS(g, not on) end },
            { "Show its players", function()
                f.backTo = { tab = "guilds", search = f.search:GetText() }
                f.tab, f.guildFilter, f.guildName = "all", g:lower(), g
                f.search:SetText("")
                ns.RefreshHistory()
            end },
        })
    end
    local KIND = { all = "player", kos = "kos", notes = "notes", avoid = "avoid", good = "good", wanted = "wanted", guilds = "guild" }
    ns.ListKind = KIND

    function ns.BuildListPage(f)
        local lp = CreateFrame("Frame", nil, f)
        lp:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -72)
        lp:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 36)
        lp:Hide()
        f.lp = lp
        local W = HIST_W - 28
        lp.tiles = {}
        local tw = math.floor((W - 24) / 4)
        for i = 1, 4 do
            local t = ns.KBField(CreateFrame("Frame", nil, lp))
            t:SetSize(tw, 42)
            t:SetPoint("TOPLEFT", lp, "TOPLEFT", (i - 1) * (tw + 8), 0)
            t.icon = t:CreateTexture(nil, "ARTWORK")
            t.icon:SetSize(26, 26)
            t.icon:SetPoint("LEFT", t, "LEFT", 9, 0)
            t.value = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 9, 5)
            t.value:SetPoint("RIGHT", t, "RIGHT", -6, 0)
            t.value:SetJustifyH("LEFT")
            t.value:SetWordWrap(false)
            t.label = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            t.label:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 9, -4)
            lp.tiles[i] = t
        end
        -- the headings: click to sort (again: the other way)
        lp.heads = {}
        for i = 1, 5 do
            local h = CreateFrame("Button", nil, lp)
            h:SetHeight(14)
            h.text = h:CreateFontString(nil, "OVERLAY")
            ns.Font(h.text, "semibold", 11)
            h.text.wxFont = true
            h.text:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
            h.text:SetAllPoints()
            ns.RoundBox(h, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)
            h:SetScript("OnClick", function(self)
                if not self.key then return end
                local srt = f.sort[f.SortSet()]
                if srt[1] == self.key then srt[2] = not srt[2] else srt[1], srt[2] = self.key, self.key ~= "name" and self.key ~= "by" and self.key ~= "marks" and self.key ~= "kosBy" end
                ns.RefreshHistory()
            end)
            lp.heads[i] = h
        end
        local scroll = CreateFrame("ScrollFrame", nil, lp, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", lp, "TOPLEFT", 0, -68)
        scroll:SetPoint("BOTTOMLEFT", lp, "BOTTOMLEFT", 0, 0)
        scroll:SetWidth(LIST_W - 18)
        lp.child = CreateFrame("Frame", nil, scroll)
        lp.child:SetSize(LIST_W - 18, 10)
        scroll:SetScrollChild(lp.child)
        lp.scroll = scroll
        lp.rows = {}
        -- the card
        local card = CreateFrame("Frame", nil, lp)
        card:SetPoint("TOPLEFT", lp, "TOPLEFT", LIST_W + 26, -52)
        card:SetPoint("BOTTOMRIGHT", lp, "BOTTOMRIGHT", 0, 0)
        ns.Panel(card, 10, ns.C.card, ns.C.line, 1)
        card.icon = card:CreateTexture(nil, "ARTWORK")
        card.icon:SetSize(32, 32)
        card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", 10, -10)
        card.name = card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", 8, -1)
        card.name:SetPoint("RIGHT", card, "RIGHT", -10, 0)
        card.name:SetJustifyH("LEFT")
        card.name:SetWordWrap(false)
        card.line = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        card.line:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -2)
        card.line:SetPoint("RIGHT", card, "RIGHT", -10, 0)
        card.line:SetJustifyH("LEFT")
        card.line:SetWordWrap(false)
        card.lines = ns.KBLines(card, 10, 0)
        card.btns = {}
        for i = 1, 4 do
            local b = FlatButton(card, "", 70, 22, function(self) if self.run then self.run() end end)
            card.btns[i] = b
        end
        lp.card = card
        return lp
    end

    local function Row(lp, i)
        local r = lp.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, lp.child)
        r:SetSize(LIST_W - 18, ROW - 3)
        r:SetPoint("TOPLEFT", lp.child, "TOPLEFT", 0, -(i - 1) * ROW)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r.bg = ns.RoundBox(r, 6)   -- (painted with each refresh: Fill)
        local selBox = ns.RoundBox(r, 6, "BORDER")   -- the chosen one: an accent edge
        selBox:Fill(0, 0, 0, 0)
        selBox:Edge(ns.C.accent[1], ns.C.accent[2], ns.C.accent[3], 0.6)
        r.sel = { selBox }
        ns.RoundBox(r, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(22, 22)
        r.icon:SetPoint("LEFT", r, "LEFT", 6, 0)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", 40, -2)
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.sub = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.sub:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, 0)
        r.sub:SetJustifyH("LEFT")
        r.sub:SetWordWrap(false)
        r.cells = {}
        for c = 1, 4 do
            local fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            fs:SetJustifyH("LEFT")
            fs:SetWordWrap(false)
            r.cells[c] = fs
        end
        -- under KOS: who it came from
        r.mark2 = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.mark2:SetJustifyH("LEFT")
        r.mark2:SetWordWrap(false)
        r.mark2:Hide()
        -- a bounty's kills: a little bar
        r.barBg = r:CreateTexture(nil, "ARTWORK")
        r.barBg:SetSize(40, 5)
        r.barBg:SetColorTexture(ns.C.off[1], ns.C.off[2], ns.C.off[3], 1)
        r.bar = r:CreateTexture(nil, "OVERLAY")
        r.bar:SetHeight(5)
        r.bar:SetPoint("LEFT", r.barBg, "LEFT", 0, 0)
        r.bar:SetColorTexture(1, 0.63, 0, 1)
        -- its status: a pill
        r.pill = CreateFrame("Frame", nil, r)
        r.pill:SetHeight(16)
        r.pill.bg = ns.RoundBox(r.pill, 8)
        r.pill.text = r.pill:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        r.pill.text:SetPoint("CENTER")
        r:SetScript("OnClick", function(self, button)
            local f = history
            if button == "RightButton" then
                if self.guild then ns.GuildMenu(self, self.guild) elseif self.key then ns.EnemyMenu(self, self.key) end
                return
            end
            f.lpSel = f.lpSel or {}
            f.lpSel[f.tab] = self.key or self.guild
            ns.RefreshHistory()
        end)
        r:SetScript("OnDoubleClick", function(self) if self.key and ns.ShowPlayerCard then ns.ShowPlayerCard(self.key) end end)
        lp.rows[i] = r
        return r
    end
    local function Place(r, cols)
        for c = 1, 4 do
            local col = cols[c + 1]
            local fs = r.cells[c]
            if col then
                fs:ClearAllPoints()
                fs:SetPoint("LEFT", r, "LEFT", col[2] + 6, 0)
                fs:SetWidth(col[3] - 4)
                fs:Show()
            else
                fs:Hide()
            end
        end
        r.name:SetWidth(cols[1][3])
        r.sub:SetWidth(cols[1][3])
        r.mark2:Hide()
    end
    local function Pill(r, text, cr, cg, cb, x)
        if not text then r.pill:Hide() return end
        r.pill.text:SetText(text)
        r.pill.text:SetTextColor(cr, cg, cb)
        r.pill.bg:Fill(cr, cg, cb, 0.16)
        r.pill:SetWidth((r.pill.text:GetStringWidth() or 40) + 14)
        r.pill:ClearAllPoints()
        r.pill:SetPoint("LEFT", r, "LEFT", x, 0)
        r.pill:Show()
    end
    -- a bounty's state: text and colour for its pill
    local function WantedPill(st, w)
        if st.owe > 0 then return "You owe " .. ns.GoldText(st.owe), 1, 0.63, 0 end
        if st.owed > 0 then return "Owed " .. ns.GoldText(st.owed), 1, 0.82, 0 end
        if st.open then return "Open", 0.37, 0.86, 0.37 end
        if st.settled then return "Paid", ns.C.muted[1], ns.C.muted[2], ns.C.muted[3] end
        return (#st.debts > 0) and (#st.debts .. " owed") or "Done", 1, 0.82, 0
    end

    -- the tiles of each list
    local function Tiles(lp, f, kind, items, total)
        local d, now = db(), time()
        local day = now - 86400
        local seenToday, kos, wanted, notes, avoid, kosToday = 0, 0, 0, 0, 0, 0
        for key, r in pairs(d.enemies) do
            local k = ns.IsKOS(key, nil, r.guild)
            if (r.lastSeen or 0) >= day and not r.avoid then seenToday = seenToday + 1; if k then kosToday = kosToday + 1 end end
            if k then kos = kos + 1 end
            if r.wanted and ns.WantedState(r.wanted).open then wanted = wanted + 1 end
            if r.note then notes = notes + 1 end
            if r.avoid then avoid = avoid + 1 end
        end
        local kosGuilds = 0
        for _ in pairs(d.kosGuilds or {}) do kosGuilds = kosGuilds + 1 end
        local T
        if f.tab == "kos" then
            local kb = ns.Killboard and ns.Killboard()
            T = { { SKULL, "|cffff3030" .. kos .. "|r", "KOS players" }, { TABARD, kosGuilds, "KOS guilds" },
                { SWORDS, kosToday, "KOS seen today" }, { SKULL, "|cffff3030" .. (kb and kb.totals.kosKills or 0) .. "|r", "KOS kills (you and yours)" } }
        elseif kind == "guild" then
            local met, inKos = 0, 0
            for _, g in ipairs(items) do if (g.players or 0) > 0 then met = met + 1 end; if g.kos == 1 then inKos = inKos + (g.players or 0) end end
            T = { { TABARD, total, "Guilds" }, { SKULL, "|cffff3030" .. kosGuilds .. "|r", "KOS guilds" },
                { HEAD, inKos, "Players in KOS guilds" }, { SWORDS, met, "Guilds you've met" } }
        elseif kind == "wanted" then
            local owe, owed, week = 0, 0, 0
            for _, r in pairs(d.enemies) do
                local w = r.wanted
                if type(w) == "table" then
                    local st = ns.WantedState(w)
                    owe, owed = owe + st.owe, owed + st.owed
                    for _, c in ipairs(ns.WantedClaims and ns.WantedClaims(w) or {}) do if (c.t or 0) >= now - 7 * 86400 then week = week + 1 end end
                end
            end
            T = { { COIN, "|cffffa000" .. wanted .. "|r", "Open bounties" }, { COIN, owe > 0 and ("|cffffa000" .. ns.GoldText(owe) .. "|r") or "|cff808080–|r", "You owe" },
                { COIN, owed > 0 and ("|cffffd100" .. ns.GoldText(owed) .. "|r") or "|cff808080–|r", "Owed to you" }, { SKULL, week, "Claimed this week" } }
        elseif kind == "notes" then
            T = { { NOTE, notes, "Notes" }, { SKULL, "|cffff3030" .. kos .. "|r", "On KOS" }, { COIN, "|cffffa000" .. wanted .. "|r", "WANTED now" },
                { SWORDS, seenToday, "Seen today" } }
        elseif kind == "avoid" then
            local inGroup = 0
            local function Check(u)
                if Plain(UnitExists(u)) ~= true then return end
                local key = ns.PlayerKey(u)
                local r = key and d.enemies[key]
                if r and r.avoid then inGroup = inGroup + 1 end
            end
            for p = 1, 4 do Check("party" .. p) end
            T = { { PASS, "|cffff9a40" .. avoid .. "|r", "On your Avoid list" }, { HEAD, inGroup, "In your group now" },
                { NOTE, 0, "With a note" }, { SWORDS, 0, "Seen today" } }
            local withNote, today = 0, 0
            for _, r in pairs(d.enemies) do if r.avoid then if r.note then withNote = withNote + 1 end; if (r.lastSeen or 0) >= day then today = today + 1 end end end
            T[3][2], T[4][2] = withNote, today
        elseif kind == "good" then
            local good, inGroup, withNote, today = 0, 0, 0, 0
            for _, r in pairs(d.enemies) do
                if r.good then
                    good = good + 1
                    if r.note then withNote = withNote + 1 end
                    if (r.lastSeen or 0) >= day then today = today + 1 end
                end
            end
            for p = 1, 4 do
                local u = "party" .. p
                if Plain(UnitExists(u)) == true then
                    local key = ns.PlayerKey(u)
                    local r = key and d.enemies[key]
                    if r and r.good then inGroup = inGroup + 1 end
                end
            end
            T = { { FRIEND, "|cff40ff40" .. good .. "|r", "Good to play with" }, { HEAD, inGroup, "In your group now" },
                { NOTE, withNote, "With a note" }, { SWORDS, today, "Seen today" } }
        else
            T = { { HEAD, total, "Enemies met" }, { SWORDS, seenToday, "Seen today" }, { SKULL, "|cffff3030" .. kos .. "|r", "On KOS" },
                { COIN, "|cffffa000" .. wanted .. "|r", "WANTED now" } }
        end
        for i, t in ipairs(T) do
            local tile = lp.tiles[i]
            SetIcon(tile.icon, t[1])
            tile.value:SetText(t[2])
            tile.label:SetText(t[3]:upper())
        end
    end

    -- the card on the right
    local function Buttons(card, list)
        local x = 10
        for i, b in ipairs(card.btns) do
            local spec = list[i]
            if spec then
                SetButtonText(b, spec[1])
                b:SetWidth(spec[2])
                b.run = spec[3]
                b:ClearAllPoints()
                b:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", x, 10)
                b:Show()
                x = x + spec[2] + 4
            else
                b:Hide()
            end
        end
    end
    local function PlayerCard(f, card, key)
        local r = db().enemies[key]
        if not r then return false end
        ClassIcon(card.icon, r.class)
        local cr, cg, cb = ClassColor(r.class)
        card.name:SetText(Show(r.name or key))
        card.name:SetTextColor(cr, cg, cb)
        card.line:SetText(ns.LvlPrefix(r.level) .. (r.race and (r.race .. " ") or "") .. ClassName(r.class)
            .. (r.guild and ("  ·  |cff40ff40<" .. r.guild .. ">|r") or ""))
        local L = card.lines
        L.w = card:GetWidth() - 20
        if L.w < 50 then L.w = HIST_W - 28 - LIST_W - 26 - 20 end
        L:Reset(-48)
        local badges = {}
        if r.kos then badges[#badges + 1] = "|cffff3030KOS|r  |cffa0a0a0" .. ns.KOSWho(r, Ago) .. "|r"
        elseif r.guild and select(2, ns.IsKOS(key, nil, r.guild)) == "guild" then badges[#badges + 1] = "|cffff3030KOS|r  |cffa0a0a0the guild <" .. r.guild .. "> is on KOS|r" end
        local w = ns.Wanted and ns.Wanted(key)
        if w then
            local st = ns.WantedState(w)
            badges[#badges + 1] = "|cffffa000WANTED " .. (ns.WantedReward(w) or "") .. "|r" .. (st.limit > 1 and (" |cffa0a0a0" .. st.kills .. "/" .. st.limit .. "|r") or "")
        end
        if r.avoid then badges[#badges + 1] = "|cffff9a40Avoid|r" end
        if r.good then badges[#badges + 1] = "|cff40ff40Good to play with|r" end
        if #badges > 0 then L:Line(nil, table.concat(badges, "   ")) end
        L:Head("Seen", TH.head[1], TH.head[2], TH.head[3])
        local a = r.seenAt
        local by = (type(a) == "table" and type(a.by) == "string" and not ns.IsMe(a.by)) and (" by " .. Who(a.by)) or ""
        L:Line(nil, "|cffa0a0a0Last|r  " .. ((a and a.t) and (Ago(a.t) .. " ago" .. by) or (r.lastSeen and (Ago(r.lastSeen) .. " ago")) or "never"))
        if a and a.z then
            local wl = L:Line(nil, "|cffa0a0a0Where|r  " .. ns.ShortPlace(a.z) .. ((a.x and a.y) and ("  " .. ns.AccentCode() .. ("%.1f, %.1f"):format(a.x * 100, a.y * 100) .. "|r") or ""),
                (a.m and a.x) and (ns.AccentCode() .. "on the map »|r") or nil)
            if a.m and a.x and ns.ShowSeenOnMap then L:Click(wl, function() ns.ShowSeenOnMap(key) end) end
        end
        local usual = ns.UsualPlaces and ns.UsualPlaces(key, 2) or {}
        if #usual > 0 then
            local t = {}
            for _, u in ipairs(usual) do t[#t + 1] = ns.ShortPlace(u[1]) .. " " .. u[2] .. "×" end
            L:Line(nil, "|cffa0a0a0Usually|r  " .. table.concat(t, " · "))
        end
        if not (r.avoid or r.good) then
            L:Head("Fights", TH.head[1], TH.head[2], TH.head[3])
            local ev = ns.EnemyEvents and ns.EnemyEvents(key) or {}
            local us, them, me, mine = 0, 0, 0, 0
            for _, e in ipairs(ev) do
                if e.kind == "death" then us = us + 1; if e.who[1] and ns.IsMe(e.who[1]) then me = me + 1 end
                elseif e.kind == "kill" then them = them + 1; for _, n in ipairs(e.who) do if ns.IsMe(n) then mine = mine + 1 end end end
            end
            if us + them == 0 then us, me = r.deaths or 0, r.deaths or 0; them, mine = r.kills or 0, r.kills or 0 end
            L:Line(nil, "|cffff5a5aKilled you and yours " .. us .. "×|r  |cffa0a0a0(you " .. me .. "×)|r")
            L:Line(nil, "|cff5fdc5fYou and yours killed them " .. them .. "×|r  |cffa0a0a0(you " .. mine .. "×)|r")
            if (r.kbs or 0) > 0 then L:Line(nil, ns.AccentCode() .. "Your killing blows: " .. r.kbs .. "|r") end
        end
        if r.note then L:Gap(4); L:Line(nil, "|cffffff99Note: " .. r.note .. "|r") end
        if r.good then   -- (one you'd play with: ask them along, or a word first)
            local who = r.name or Show(key)
            Buttons(card, { { "|cff40ff40Invite|r", 62, function()
                    local inv = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
                    if inv then pcall(inv, who) end
                end },
                { "Whisper", 68, function()
                    if ns.Whispers and ns.Whispers.On() then ns.Whispers.Open(who, true) return end   -- (the whispers window)
                    local tell = (ChatFrameUtil and ChatFrameUtil.SendTell) or ChatFrame_SendTell
                    if type(tell) == "function" then pcall(tell, who) end
                end },
                { "|cffa0ffa0Off Good|r", 72, function() ns.SetGood(key, false) end },
                { r.note and "Edit note" or "Note", 66, function() StaticPopup_Show("WATCHX_NOTE", r.name, nil, key) end } })
        elseif r.avoid then
            Buttons(card, { { "|cffffc090Off Avoid|r", 86, function() ns.SetAvoid(key, false) end },
                { r.note and "Edit note" or "Note", 76, function() StaticPopup_Show("WATCHX_NOTE", r.name, nil, key) end },
                { "More...", 70, function() ns.EnemyMenu(card.btns[3], key) end } })
        else
            Buttons(card, { { "Player card", 84, function() ns.ShowPlayerCard(key) end },
                { r.kos and "|cffff9090Off KOS|r" or "|cffff4040KOS|r", 66, function() ns.SetKOS(key, not r.kos); ns.RefreshHistory() end },
                { (r.wanted and not ns.WantedMine(r.wanted)) and "|cff808080Bounty|r" or "|cffffa000Bounty|r", 62, function()
                    if r.wanted and not ns.WantedMine(r.wanted) then ns.Print("That bounty is " .. ((r.wanted.by or "someone"):gsub("%-", " ")) .. "'s. Only they can change it.") return end
                    if ns.ShowBounty then ns.ShowBounty(key) end
                end },
                { "Note", 52, function() StaticPopup_Show("WATCHX_NOTE", r.name, nil, key) end } })
        end
        return true
    end
    local function BountyCard(f, card, key)
        local r = db().enemies[key]
        local w = r and r.wanted
        if not w then return false end
        local st = ns.WantedState(w)
        ClassIcon(card.icon, r.class)
        local cr, cg, cb = ClassColor(r.class)
        card.name:SetText(Show(r.name or key))
        card.name:SetTextColor(cr, cg, cb)
        card.line:SetText(ns.LvlPrefix(r.level) .. ClassName(r.class) .. (r.guild and ("  ·  |cff40ff40<" .. r.guild .. ">|r") or ""))
        local L = card.lines
        L.w = card:GetWidth() - 20
        if L.w < 50 then L.w = HIST_W - 28 - LIST_W - 26 - 20 end
        L:Reset(-48)
        L:Line(COIN, "|cffffa000" .. (ns.WantedReward(w) or "?") .. (st.limit > 1 and " a kill" or "") .. "|r", st.kills .. "/" .. st.limit .. " kills", nil, 18)
        L:Line(nil, "|cffa0a0a0Posted by|r " .. (w.by and Who(w.by) or "?") .. (w.t and ("  |cffa0a0a0· " .. Ago(w.t) .. " ago|r") or ""))
        if w.note then L:Line(nil, "|cffffff99" .. w.note .. "|r") end
        local p, pr, pg, pb = WantedPill(st, w)
        L:Line(nil, Hex(pr, pg, pb) .. p .. "|r")
        L:Head("Kills claimed", 1, 0.63, 0)
        local claims = ns.WantedClaims and ns.WantedClaims(w) or {}
        if #claims == 0 then L:Line(nil, "|cff808080None yet.|r") end
        for i = #claims, math.max(1, #claims - 3), -1 do
            local c = claims[i]
            if c then
                L:Line(function(tex) ns.RelIcon(tex, ns.RelOf(c.full or c.by)); tex:SetSize(14, 14) end,
                    Who(c.full or c.by) .. "  |cffa0a0a0· " .. (c.zone and (ns.ShortPlace(c.zone) .. " · ") or "") .. Ago(c.t) .. "|r",
                    c.paid and "|cff5fdc5fpaid|r" or "|cffffa000owed|r")
            end
        end
        local a = r.seenAt
        if a and a.t then
            L:Head("Last seen", TH.head[1], TH.head[2], TH.head[3])
            L:Line(nil, ns.ShortPlace(a.z) .. ((a.x and a.y) and ("  " .. ns.AccentCode() .. ("%.1f, %.1f"):format(a.x * 100, a.y * 100) .. "|r") or "")
                .. "  |cffa0a0a0· " .. Ago(a.t) .. " ago|r")
        end
        local mine = ns.WantedMine(w)
        local btns = { { "Player card", 82, function() ns.ShowPlayerCard(key) end } }
        if mine then
            if st.open then btns[#btns + 1] = { "Edit", 46, function() ns.ShowBounty(key) end } end
            local e
            for _, x in ipairs(st.debts) do if not ns.IsMe(x.full) then e = e or x end end
            if e then btns[#btns + 1] = { "|cff40ff40Mark paid|r", 74, function() ns.MarkPaid(key, e.full) end } end
            btns[#btns + 1] = { "|cffffc860Take down|r", 78, function() StaticPopup_Show("WATCHX_TAKEDOWN", r.name, nil, key) end }
        else
            L:Gap(4)
            L:Line(nil, "|cff808080Only " .. Show(w.by) .. " can change it.|r")
        end
        Buttons(card, btns)
        return true
    end
    local function GuildCard(f, card, g)
        local d = db()
        local lower = g:lower()
        local kos = d.kosGuilds[lower] ~= nil
        SetIcon(card.icon, TABARD)
        card.name:SetText("<" .. g .. ">")
        card.name:SetTextColor(kos and 1 or 0.25, kos and 0.25 or 1, 0.25)
        local members = {}
        for key, r in pairs(d.enemies) do if r.guild and r.guild:lower() == lower then members[#members + 1] = { key = key, r = r } end end
        table.sort(members, function(a, b) return (a.r.lastSeen or 0) > (b.r.lastSeen or 0) end)
        card.line:SetText((kos and "|cffff3030KOS guild|r  ·  " or "") .. #members .. " player" .. (#members == 1 and "" or "s") .. " met")
        local L = card.lines
        L.w = card:GetWidth() - 20
        if L.w < 50 then L.w = HIST_W - 28 - LIST_W - 26 - 20 end
        L:Reset(-48)
        local kills, deaths = 0, 0
        for _, m in ipairs(members) do kills, deaths = kills + (m.r.kills or 0), deaths + (m.r.deaths or 0) end
        L:Line(nil, "|cff5fdc5fYou killed them " .. kills .. "×|r   |cffff5a5aThey killed you " .. deaths .. "×|r")
        L:Head("Players, last seen first", TH.head[1], TH.head[2], TH.head[3])
        if #members == 0 then L:Line(nil, "|cff808080None met yet.|r") end
        for i = 1, math.min(9, #members) do
            local m = members[i]
            L:Line(function(tex) ClassIcon(tex, m.r.class); tex:SetSize(14, 14) end, ns.EnemyText(m.key, true),
                "|cffa0a0a0" .. (m.r.lastSeen and Ago(m.r.lastSeen) or "") .. "|r", m.key)
        end
        if #members > 9 then L:Line(nil, "|cffa0a0a0+" .. (#members - 9) .. " more – Show its players|r") end
        Buttons(card, { { kos and "|cffff9090Off KOS|r" or "|cffff4040KOS guild|r", 84, function() ns.SetGuildKOS(g, not kos) end },
            { "Show its players", 116, function()
                f.backTo = { tab = "guilds", search = f.search:GetText() }
                f.tab, f.guildFilter, f.guildName = "all", lower, g
                f.search:SetText("")
                ns.RefreshHistory()
            end } })
        return true
    end

    function ns.RenderListPage(f, items, total)
        local lp = f.lp
        local kind = KIND[f.tab] or "player"
        local cols = COLS[kind]
        local now = time()
        Tiles(lp, f, kind, items, total)
        -- headings
        local srt = f.sort[f.SortSet()]
        for i, h in ipairs(lp.heads) do
            local c = cols[i]
            if c then
                h:ClearAllPoints()
                h:SetPoint("TOPLEFT", lp, "TOPLEFT", c[2] + 6, -54)
                h:SetWidth(c[3])
                h.key = c[5]
                h.text:SetJustifyH(c[4])
                h.text:SetText(c[1]:upper() .. ((c[5] and srt[1] == c[5]) and (srt[2] and " v" or " ^") or ""))
                h:Show()
            else
                h:Hide()
            end
        end
        -- the rows
        f.lpSel = f.lpSel or {}
        local selKey = f.lpSel[f.tab]
        local found = false
        local n = math.min(#items, HIST_MAX)
        for i = 1, n do
            local it = items[i]
            local id = kind == "guild" and it.name or it.key
            if selKey and id == selKey then found = true end
        end
        if not found then selKey = n > 0 and (kind == "guild" and items[1].name or items[1].key) or nil; f.lpSel[f.tab] = selKey end
        for i = 1, n do
            local it, r = items[i], Row(lp, i)
            if r.kind ~= kind then Place(r, cols); r.kind = kind end
            local on
            r.barBg:Hide(); r.bar:Hide(); r.pill:Hide()
            if kind == "guild" then
                r.key, r.guild = nil, it.name
                on = it.name == selKey
                SetIcon(r.icon, TABARD)
                r.name:SetText("<" .. it.name .. ">")
                if it.kos == 1 then r.name:SetTextColor(1, 0.25, 0.25) else r.name:SetTextColor(0.25, 1, 0.25) end
                r.sub:SetText(it.kos == 1 and "|cffff3030KOS guild|r" or (it.players > 0 and "met" or "not met yet"))
                r.cells[1]:SetText(it.players)
                r.cells[2]:SetText(it.kosPlayers > 0 and ("|cffff3030" .. it.kosPlayers .. "|r") or "|cff808080–|r")
                r.cells[3]:SetText("|cff5fdc5f" .. ns.IT("swords") .. " " .. it.kills .. "|r  |cffff5a5a" .. ns.IT("bone") .. " " .. it.deaths .. "|r")
                r.cells[4]:SetText(it.lastSeen > 0 and Ago(it.lastSeen) or "|cff808080–|r")
            else
                local rec = it.r
                r.key, r.guild = it.key, nil
                on = it.key == selKey
                ClassIcon(r.icon, rec.class)
                local cr, cg, cb = ClassColor(rec.class)
                r.name:SetText(Show(rec.name or it.key) .. ((it.kos and kind ~= "player" and kind ~= "kos") and " |cffff3030KOS|r" or "")
                    .. ((rec.note and (kind == "player" or kind == "kos")) and (" " .. ns.IT("note")) or ""))
                r.name:SetTextColor(cr, cg, cb)
                local line = ns.LvlPrefix(rec.level) .. (rec.race or ClassName(rec.class)) .. (rec.guild and (" · " .. rec.guild) or "")
                    .. (rec.avoid and "  |cffff9a40AVOID|r" or "") .. (rec.good and "  |cff40ff40GOOD|r" or "")
                if kind == "wanted" then
                    local w, st = rec.wanted, it.st or ns.WantedState(rec.wanted)
                    r.sub:SetText(w.note or line)
                    r.cells[1]:SetText("|cffffa000" .. ns.IT("coin") .. " " .. (ns.WantedReward(w) or "?") .. (st.limit > 1 and " a kill" or "") .. "|r")
                    r.cells[2]:SetText(st.kills .. "/" .. st.limit)
                    r.barBg:ClearAllPoints()
                    r.barBg:SetPoint("LEFT", r, "LEFT", COLS.wanted[3][2] + 34, 0)
                    r.barBg:Show()
                    r.bar:SetWidth(math.max(0.01, 40 * math.min(1, st.kills / math.max(1, st.limit))))
                    r.bar:SetShown(st.kills > 0)
                    r.cells[3]:SetText(w.by and Who(w.by) or "?")
                    r.cells[4]:SetText("")
                    local p, pr, pg, pb = WantedPill(st, w)
                    Pill(r, p, pr, pg, pb, COLS.wanted[5][2] + 4)
                else
                    r.sub:SetText(line)
                    if kind == "player" or kind == "kos" then
                        -- last seen: by you – or, never by you, by your guild or friends (who, after it)
                        local sa = type(rec.seenAt) == "table" and rec.seenAt or nil
                        if rec.lastSeen then
                            r.cells[1]:SetText(Ago(rec.lastSeen) .. (rec.zone and ("  |cffa0a0a0· " .. ns.ShortPlace(rec.zone) .. "|r") or ""))
                        elseif sa and sa.t then
                            local who = sa.by and not ns.IsMe(sa.by) and ((sa.by:gsub("%-.*$", ""))) or nil
                            r.cells[1]:SetText(Ago(sa.t) .. (sa.z and ("  |cffa0a0a0· " .. ns.ShortPlace(sa.z) .. "|r") or "")
                                .. (who and (" |cffa0a0a0(" .. who .. ")|r") or ""))
                        else
                            r.cells[1]:SetText("|cff808080–|r")
                        end
                        r.cells[2]:SetText("|cff5fdc5f" .. ns.IT("swords") .. " " .. (rec.kills or 0) .. "|r  |cffff5a5a" .. ns.IT("bone") .. " " .. (rec.deaths or 0) .. "|r")
                        local wst = rec.wanted and ns.WantedState(rec.wanted)
                        local by, _, when = ns.KOSBy(rec, it.kos)
                        local top, under
                        if kind == "kos" then   -- who added them, and when under it
                            top = by and ((by == "you" and (ns.AccentCode() .. "you|r")) or ("|cffebebeb" .. by .. "|r")) or "|cff808080?|r"
                            under = when and (Ago(when) .. " ago") or nil
                            r.cells[4]:SetText("")
                        else                    -- KOS (whose under it) and WANTED (the reward) apart
                            top = it.kos and "|cffff3030KOS|r" or "|cff808080–|r"
                            under = it.kos and by or nil
                            r.cells[4]:SetText((wst and wst.open) and ("|cffffa000" .. (ns.WantedReward(rec.wanted) or "WANTED") .. "|r") or "|cff808080–|r")
                        end
                        local c3, mc = r.cells[3], COLS[kind][4]
                        c3:SetText(top)
                        c3:ClearAllPoints()
                        if under then
                            c3:SetPoint("TOPLEFT", r, "TOPLEFT", mc[2] + 6, -3)
                            r.mark2:ClearAllPoints()
                            r.mark2:SetPoint("TOPLEFT", c3, "BOTTOMLEFT", 0, -1)
                            r.mark2:SetWidth(mc[3] - 4)
                            r.mark2:SetText("|cffa0a0a0" .. under .. "|r")
                            r.mark2:Show()
                        else
                            c3:SetPoint("LEFT", r, "LEFT", mc[2] + 6, 0)
                            r.mark2:Hide()
                        end
                    else   -- notes / avoid: the note up front
                        r.cells[1]:SetText(rec.note and ("|cffffff99" .. rec.note .. "|r") or "|cff808080–|r")
                        r.cells[2]:SetText(rec.lastSeen and Ago(rec.lastSeen) or "|cff808080–|r")
                        r.cells[3]:SetText("")
                        r.cells[4]:SetText("")
                    end
                end
            end
            for _, l in ipairs(r.sel) do l:SetShown(on) end
            -- (a bounty you owe or are owed: a faint tint of its pill's colour; the chosen one: the accent)
            local C = ns.C
            if kind == "wanted" and it.group == 1 then r.bg:Fill(1, 0.63, 0, 0.1)
            elseif kind == "wanted" and it.group == 2 then r.bg:Fill(1, 0.82, 0, 0.07)
            elseif on then r.bg:Fill(C.accent[1], C.accent[2], C.accent[3], 0.13)
            else r.bg:Fill(C.card[1], C.card[2], C.card[3], 1) end
            r:Show()
        end
        for i = n + 1, #lp.rows do lp.rows[i]:Hide() end
        lp.child:SetHeight(math.max(10, n * ROW))
        -- the card
        local card, shown = lp.card, false
        if selKey then
            if kind == "guild" then shown = GuildCard(f, card, selKey)
            elseif kind == "wanted" then shown = BountyCard(f, card, selKey)
            else shown = PlayerCard(f, card, selKey) end
        end
        card:SetShown(shown and true or false)
        return n
    end
end

-- ---------------------------------------------------------------- the Killboard (History > Standings)
-- As in the sketch: four tiles (KOS kills, bounties claimed, how often KOS players killed one of you, GAMER #1), the
-- board – you, your guild, your friends: KOS kills, bounties, gold, killed, top KOS target – and beside it the chosen
-- one's card; the latest under the board. Filled when the tab is shown or something changes, never per frame.
do
    local KB_ROW, KB_ROWS, BOARD_W = 30, 7, 600
    local SKULL, COIN, BONE, CROWN = ns.IC.skull, ns.IC.coin, ns.IC.bone, ns.IC.crown
    local REL = {
        you = { "You", 1, 0.82, 0, "Interface\\Icons\\INV_Misc_Head_Human_01" },
        guild = { "Guild", 0.25, 1, 0.25, "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
        friend = { "Friend", 0.31, 0.70, 1, "Interface\\Icons\\Spell_Holy_PrayerOfHealing02" },
        ally = { "Ally", 0.8, 0.8, 0.8, "Interface\\Icons\\INV_Misc_Head_Human_01" },
    }
    local Plain = ns.Plain   -- (a hidden value -> nil)
    local function N(name) return type(name) == "string" and (name:gsub("%s+", "-")):lower() or "" end
    local function Show(name) return ((name or "?"):gsub("%-", " ")) end
    local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255)) end
    function ns.GoldText(c)
        c = math.floor(tonumber(c) or 0)
        local g, s = math.floor(c / 10000), math.floor(c / 100) % 100
        if g > 0 and s > 0 then return g .. "g " .. s .. "s" end
        if g > 0 then return g .. "g" end
        return s .. "s"
    end
    local function SetIcon(tex, spec)
        tex:SetTexture(spec[1])
        if spec[2] then tex:SetTexCoord(spec[2], spec[3], spec[4], spec[5]) else tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    end
    -- a field: a card in the window (rounded, a thin line round it); r, g, b, a: a fill of its own
    local function Field(fr, r, g, b, a)
        local C = ns.C
        local box = ns.RoundBox(fr, 8)
        if r then box:Fill(ns.Tone(r, g, b, a or 0.95)) else box:Fill(C.card[1], C.card[2], C.card[3], 1) end
        box:Edge(C.line[1], C.line[2], C.line[3], 1)
        fr.box = box
        return fr
    end
    ns.KBField = Field
    -- who's who: your guild (the roster) and your friends – asked at most every 30 s
    local roster, rosterAt = {}, -99
    function ns.Roster()
        if GetTime() - rosterAt < 30 then return roster end
        rosterAt = GetTime()
        wipe(roster)
        local function Put(name, info)
            name = Plain(name)
            if type(name) ~= "string" or name == "" then return end
            local k = N(name)
            if not roster[k] then roster[k] = info end
            local first = k:match("^([^%-]+)%-")
            if first and not roster[first] then roster[first] = info end
        end
        if IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
            for i = 1, (Plain(GetNumGuildMembers()) or 0) do
                local name, rank, _, level, _, zone, _, _, online, _, class = GetGuildRosterInfo(i)
                Put(name, { guild = true, rank = Plain(rank), level = Plain(level), zone = Plain(zone), online = Plain(online), class = Plain(class) })
            end
        end
        if C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex then
            for i = 1, (Plain(C_FriendList.GetNumFriends()) or 0) do
                local info = C_FriendList.GetFriendInfoByIndex(i)
                if type(info) == "table" then
                    Put(info.name, { friend = true, level = Plain(info.level), zone = Plain(info.area), online = Plain(info.connected) })
                end
            end
        end
        for _, n in ipairs(type(db().shareFriendNames) == "table" and db().shareFriendNames or {}) do Put(n, { friend = true }) end
        return roster
    end
    function ns.RelOf(name, me)
        if me or (ns.IsMe and ns.IsMe(name)) then
            local _, class = UnitClass("player")
            return "you", { online = true, class = Plain(class), level = Plain(UnitLevel("player")) }
        end
        local R, k = ns.Roster(), N(name)
        local info = R[k] or R[k:match("^([^%-]+)") or k]
        if info then return info.guild and "guild" or "friend", info end
        return "ally", nil
    end
    function ns.RelColor(rel) local r = REL[rel] or REL.ally return r[2], r[3], r[4] end
    function ns.RelIcon(tex, rel)
        if rel == "you" and SetPortraitTexture then
            local ok = pcall(SetPortraitTexture, tex, "player")
            if ok then tex:SetTexCoord(0, 1, 0, 1) return end
        end
        ns.SetIC(tex, ns.IC[rel == "guild" and "tabard" or rel == "friend" and "friend" or "head"])
    end
    function ns.RelLabel(rel) return (REL[rel] or REL.ally)[1] end
    -- an enemy's name in their class colour, with KOS / WANTED after it (short: the first name only)
    function ns.EnemyText(key, withTags, short)
        local r = db().enemies[key]
        local cr, cg, cb = ClassColor(r and r.class)
        local nm = Show(r and r.name or key)
        if short then nm = nm:match("^(%S+)") or nm end
        local s = Hex(cr, cg, cb) .. nm .. "|r"
        if withTags and r then
            if ns.IsKOS(key, nil, r.guild) then s = s .. " |cffff3030KOS|r" end
            if ns.Wanted and ns.Wanted(key) then s = s .. " |cffffa000WANTED|r" end
        end
        return s
    end
    local function Ago(t) return ns.AgoLong and ns.AgoLong(math.max(0, time() - (t or time()))) or "" end
    -- up or down since a week ago (a green / red arrow and how many places; "new": not on it then), and the week's
    -- work – or how long they've been quiet
    local T_UP = "|TInterface\\AddOns\\WatchX\\Media\\Icons\\up:10:10|t"
    local T_DOWN = "|TInterface\\AddOns\\WatchX\\Media\\Icons\\down:10:10|t"
    function ns.RankMove(p)
        if p.move == "new" then return ns.AccentCode() .. "new|r" end
        if type(p.move) == "number" and p.move > 0 then return T_UP .. "|cff5fdc5f" .. p.move .. "|r" end
        if type(p.move) == "number" and p.move < 0 then return T_DOWN .. "|cffff5a5a" .. (-p.move) .. "|r" end
        return nil
    end
    function ns.RankWeek(p)
        if (p.weekKos or 0) > 0 then return "|cff5fdc5f+" .. p.weekKos .. " KOS this week|r" end
        if (p.weekKills or 0) + (p.weekBounties or 0) > 0 then
            return "|cffa0a0a0+" .. ((p.weekKills or 0) + (p.weekBounties or 0)) .. " this week|r"
        end
        if p.quiet then return "|cff808080quiet " .. p.quiet .. " d|r" end
        return nil
    end

    -- a list of lines on a card: headings, and lines with an icon, a text and a value on the right; a line with an
    -- enemy on it opens their card
    local function Lines(parent, x, w)
        local L = { parent = parent, pool = {}, n = 0, y = 0, x = x or 10, w = w }
        function L:Reset(y) self.n, self.y = 0, y or 0; for _, b in ipairs(self.pool) do b:Hide() end end
        function L:Get(h)
            self.n = self.n + 1
            local b = self.pool[self.n]
            if not b then
                b = CreateFrame("Button", nil, self.parent)
                b.icon = b:CreateTexture(nil, "ARTWORK")
                b.icon:SetSize(14, 14)
                b.icon:SetPoint("LEFT", b, "LEFT", 0, 0)
                b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                b.text:SetJustifyH("LEFT")
                b.text:SetWordWrap(false)
                b.right = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                b.right:SetPoint("RIGHT", b, "RIGHT", 0, 0)
                b.right:SetJustifyH("RIGHT")
                b.right:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
                b.right.wxFont = true
                local hl = ns.RoundBox(b, 4, "HIGHLIGHT")
                hl:Fill(1, 1, 1, 0.05)
                function hl:Show() self:SetShown(true) end
                function hl:Hide() self:SetShown(false) end
                b.hl = hl
                b:SetScript("OnClick", function(self)
                    if self.run then self.run() elseif self.key and ns.ShowPlayerCard then ns.ShowPlayerCard(self.key) end
                end)
                self.pool[self.n] = b
            end
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x, self.y)
            b:SetSize(self.w, h)
            b:Show()
            self.y = self.y - h
            return b
        end
        function L:Head(text, r, g, b)
            local l = self:Get(18)
            l.icon:Hide()
            l.text:ClearAllPoints()
            l.text:SetPoint("BOTTOMLEFT", l, "BOTTOMLEFT", 0, 2)
            l.text:SetPoint("RIGHT", l, "RIGHT", 0, 0)
            l.text:SetFontObject(ns.FontObj("GameFontNormalSmall"))
            l.text:SetText(text:upper())
            local A = ns.C.accent
            l.text:SetTextColor(r or A[1], g or A[2], b or A[3])
            l.right:SetText("")
            l.key = nil
            l:EnableMouse(false)
            l.hl:Hide()
            return l
        end
        function L:Line(spec, text, right, key, h)
            local l = self:Get(h or 16)
            l.text:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
            l.text:SetTextColor(ns.C.text[1], ns.C.text[2], ns.C.text[3])
            l.text:ClearAllPoints()
            if spec then
                l.icon:Show()
                if type(spec) == "table" then SetIcon(l.icon, spec) else spec(l.icon) end
                l.text:SetPoint("LEFT", l.icon, "RIGHT", 5, 0)
            else
                l.icon:Hide()
                l.text:SetPoint("LEFT", l, "LEFT", 0, 0)
            end
            l.text:SetPoint("RIGHT", l.right, "LEFT", -6, 0)
            l.text:SetText(text or "")
            l.right:SetText(right or "")
            l.key, l.run = key, nil
            l:EnableMouse(key ~= nil)
            l.hl:SetShown(key ~= nil)
            return l
        end
        -- a line that does something when clicked (not an enemy's card)
        function L:Click(l, run)
            l.run = run
            l:EnableMouse(true)
            l.hl:Show()
        end
        function L:Gap(h) self.y = self.y - (h or 4) end
        return L
    end
    ns.KBLines = Lines
    local function ClassDot(class)
        return function(tex)
            local cr, cg, cb = ClassColor(class)
            tex:SetTexture("Interface\\Buttons\\WHITE8X8")
            tex:SetTexCoord(0, 1, 0, 1)
            tex:SetVertexColor(cr, cg, cb, 1)
            tex:SetSize(10, 10)
        end
    end
    ns.KBClassDot = ClassDot

    function ns.BuildKillboard(f)
        local kb = CreateFrame("Frame", nil, f)
        kb:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -72)
        kb:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -14, 36)
        kb:Hide()
        f.kb = kb
        local W = HIST_W - 28
        -- the tiles
        kb.tiles = {}
        local tw = math.floor((W - 24) / 4)
        for i, spec in ipairs({ { SKULL, "KOS kills" }, { COIN, "Bounties claimed" }, { BONE, "Killed by KOS" }, { CROWN, "GAMER #1" } }) do
            local t = Field(CreateFrame("Frame", nil, kb))
            t:SetSize(tw, 42)
            t:SetPoint("TOPLEFT", kb, "TOPLEFT", (i - 1) * (tw + 8), 0)
            t.icon = t:CreateTexture(nil, "ARTWORK")
            t.icon:SetSize(26, 26)
            t.icon:SetPoint("LEFT", t, "LEFT", 9, 0)
            SetIcon(t.icon, spec[1])
            t.value = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 9, 5)
            t.value:SetPoint("RIGHT", t, "RIGHT", -6, 0)
            t.value:SetJustifyH("LEFT")
            t.value:SetWordWrap(false)
            t.label = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            t.label:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 9, -4)
            t.label:SetText(spec[2]:upper())
            kb.tiles[i] = t
        end
        -- the board's headings
        local COLS = { { "#", 0, 26, "CENTER" }, { "Who", 62, 160, "LEFT" }, { "KOS kills", 226, 66, "CENTER" },
            { "Bounties", 294, 60, "CENTER" }, { "Gold", 356, 58, "RIGHT" }, { "Killed", 420, 52, "CENTER" },
            { "Top KOS target", 480, 120, "LEFT" } }
        kb.cols = COLS
        for _, c in ipairs(COLS) do
            local h = kb:CreateFontString(nil, "OVERLAY")
            ns.Font(h, "semibold", 11)
            h.wxFont = true
            h:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
            h:SetPoint("TOPLEFT", kb, "TOPLEFT", c[2] + 6, -54)
            h:SetWidth(c[3])
            h:SetJustifyH(c[4])
            h:SetText(c[1]:upper())
        end
        local scroll = CreateFrame("ScrollFrame", nil, kb, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", kb, "TOPLEFT", 0, -68)
        scroll:SetSize(BOARD_W, KB_ROWS * KB_ROW)
        kb.child = CreateFrame("Frame", nil, scroll)
        kb.child:SetSize(BOARD_W, 10)
        scroll:SetScrollChild(kb.child)
        kb.scroll = scroll
        kb.rows = {}
        -- the latest, under the board
        kb.feedBox = Field(CreateFrame("Frame", nil, kb))
        kb.feedBox:SetPoint("TOPLEFT", kb, "TOPLEFT", 0, -68 - KB_ROWS * KB_ROW - 8)
        kb.feedBox:SetPoint("BOTTOMLEFT", kb, "BOTTOMLEFT", 0, 0)
        kb.feedBox:SetWidth(BOARD_W)
        kb.feed = Lines(kb.feedBox, 10, BOARD_W - 20)
        -- the chosen one's card, beside it
        kb.card = CreateFrame("Frame", nil, kb)
        kb.card:SetPoint("TOPLEFT", kb, "TOPLEFT", BOARD_W + 26, -52)
        kb.card:SetPoint("BOTTOMRIGHT", kb, "BOTTOMRIGHT", 0, 0)
        ns.Panel(kb.card, 10, ns.C.card, ns.C.line, 1)
        kb.cardIcon = kb.card:CreateTexture(nil, "ARTWORK")
        kb.cardIcon:SetSize(30, 30)
        kb.cardIcon:SetPoint("TOPLEFT", kb.card, "TOPLEFT", 10, -10)
        kb.cardName = kb.card:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        kb.cardName:SetPoint("TOPLEFT", kb.cardIcon, "TOPRIGHT", 8, -1)
        kb.cardName:SetPoint("RIGHT", kb.card, "RIGHT", -10, 0)
        kb.cardName:SetJustifyH("LEFT")
        kb.cardName:SetWordWrap(false)
        kb.cardRel = kb.card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        kb.cardRel:SetPoint("TOPLEFT", kb.cardName, "BOTTOMLEFT", 0, -2)
        kb.cardStats = kb.card:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        kb.cardStats:SetPoint("TOPLEFT", kb.card, "TOPLEFT", 10, -48)
        kb.lines = Lines(kb.card, 10, 0)
        kb:SetScript("OnSizeChanged", nil)
        return kb
    end

    local function BoardRow(kb, i)
        local r = kb.rows[i]
        if r then return r end
        r = CreateFrame("Button", nil, kb.child)
        r:SetSize(BOARD_W - 18, KB_ROW - 3)
        r:SetPoint("TOPLEFT", kb.child, "TOPLEFT", 0, -(i - 1) * KB_ROW)
        r.bg = ns.RoundBox(r, 6)   -- (painted with each refresh: Fill)
        r.bg:Fill(ns.C.card[1], ns.C.card[2], ns.C.card[3], 1)
        local selBox = ns.RoundBox(r, 6, "BORDER")   -- the chosen one: an accent edge
        selBox:Fill(0, 0, 0, 0)
        selBox:Edge(ns.C.accent[1], ns.C.accent[2], ns.C.accent[3], 0.6)
        r.sel = { selBox }
        ns.RoundBox(r, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)
        local C = kb.cols
        r.rank = r:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        r.rank:SetPoint("LEFT", r, "LEFT", C[1][2] + 6, 0)
        r.rank:SetWidth(C[1][3])
        r.crown = r:CreateTexture(nil, "ARTWORK")
        r.crown:SetSize(20, 20)
        r.crown:SetPoint("CENTER", r.rank, "CENTER", 0, 0)
        SetIcon(r.crown, CROWN)
        r.who = r:CreateTexture(nil, "ARTWORK")
        r.who:SetSize(22, 22)
        r.who:SetPoint("LEFT", r, "LEFT", 34, 0)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        r.name:SetPoint("TOPLEFT", r, "TOPLEFT", C[2][2] + 6, -2)
        r.name:SetWidth(C[2][3])
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r.rel = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        r.rel:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, 0)
        r.rel:SetWidth(C[2][3])
        r.rel:SetJustifyH("LEFT")
        r.rel:SetWordWrap(false)
        r.cells = {}
        for c = 3, #C do
            local fs = r:CreateFontString(nil, "OVERLAY", c == 3 and "GameFontNormal" or "GameFontHighlightSmall")
            fs:SetPoint("LEFT", r, "LEFT", C[c][2] + 6, 0)
            fs:SetWidth(C[c][3])
            fs:SetJustifyH(C[c][4])
            fs:SetWordWrap(false)
            r.cells[c] = fs
        end
        r:SetScript("OnClick", function(self)
            history.kbSel = self.pkey
            ns.RefreshHistory()
        end)
        kb.rows[i] = r
        return r
    end

    local function Card(kb, p)
        local rel, info = ns.RelOf(p.name, p.me)
        local cr, cg, cb = ns.RelColor(rel)
        ns.RelIcon(kb.cardIcon, rel)
        kb.cardName:SetText(Show(p.name))
        kb.cardName:SetTextColor(cr, cg, cb)
        local relText = ns.RelLabel(rel)
        if info and info.rank then relText = relText .. " · " .. info.rank end
        if info and info.online ~= nil and rel ~= "you" then relText = relText .. (info.online and " · |cff40ff40online|r" or " · offline") end
        kb.cardRel:SetText(relText)
        kb.cardStats:SetText("|cffff3030" .. ns.IT("skull") .. " " .. p.kosKills .. " KOS kills|r     |cffffa000" .. ns.IT("coin") .. " "
            .. p.bounties .. " · " .. ns.GoldText(p.copper) .. "|r")
        local L = kb.lines
        L.w = kb.card:GetWidth() - 20
        if L.w < 50 then L.w = HIST_W - 28 - BOARD_W - 26 - 20 end
        L:Reset(-68)
        do   -- this week: up or down, what they did (or how long they've been quiet)
            local mv = ns.RankMove(p)
            local wk = {}
            if (p.weekKos or 0) > 0 then wk[#wk + 1] = p.weekKos .. " KOS kill" .. (p.weekKos == 1 and "" or "s") end
            local other = (p.weekKills or 0) - (p.weekKos or 0)
            if other > 0 then wk[#wk + 1] = other .. " other kill" .. (other == 1 and "" or "s") end
            if (p.weekBounties or 0) > 0 then wk[#wk + 1] = p.weekBounties .. " bount" .. (p.weekBounties == 1 and "y" or "ies") end
            local text = #wk > 0 and ("|cff5fdc5fThis week: " .. table.concat(wk, " · ") .. "|r")
                or (p.quiet and ("|cff808080Quiet for " .. p.quiet .. " days|r")) or "|cff808080Nothing this week|r"
            L:Line(nil, text, mv and (mv .. " |cffa0a0a0since last week|r") or nil)
        end
        if p.me and p.kbs > 0 then
            L:Line(CROWN, ns.AccentCode() .. "Your killing blows: " .. p.kbs .. "|r  |cff808080(only you see this)|r")
        end
        local function Top(map, n)
            local list = {}
            for k, c in pairs(map) do list[#list + 1] = { k, c } end
            table.sort(list, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
            local out = {}
            for i = 1, math.min(n, #list) do out[i] = list[i] end
            return out, #list
        end
        L:Head("KOS killed", 1, 0.19, 0.19)
        local top = Top(p.kosVictims, 3)
        if #top == 0 then L:Line(nil, "|cff808080none yet|r") end
        for _, v in ipairs(top) do
            local r = db().enemies[v[1]]
            L:Line(ClassDot(r and r.class), ns.EnemyText(v[1], true), "×" .. v[2], v[1])
        end
        L:Head("Bounties claimed", 1, 0.63, 0)
        table.sort(p.claims, function(a, b) return (a.t or 0) > (b.t or 0) end)
        if #p.claims == 0 then L:Line(nil, "|cff808080none yet|r") end
        for i = 1, math.min(3, #p.claims) do
            local c = p.claims[i]
            local r = db().enemies[c.key]
            L:Line(ClassDot(r and r.class), ns.EnemyText(c.key) .. "  |cffffa000" .. ns.GoldText(c.copper) .. "|r",
                c.paid and "|cff5fdc5fpaid|r" or "|cffffa000owed|r", c.key)
        end
        L:Head("Killed by", 1, 0.35, 0.35)
        top = Top(p.by, 3)
        if #top == 0 then L:Line(nil, "|cff808080nobody yet|r") end
        for _, v in ipairs(top) do
            local r = db().enemies[v[1]]
            L:Line(ClassDot(r and r.class), ns.EnemyText(v[1], true), "×" .. v[2], v[1])
        end
        L:Gap(6)
        L:Line(nil, "|cffa0a0a0All kills on enemy players: " .. p.kills .. " · killed " .. p.kosDeaths .. "× by KOS players|r")
    end

    function ns.RefreshKillboard(f)
        local kb = f.kb
        if not kb then return end
        for i, k in ipairs({ "skull", "coin", "bone", "crown" }) do ns.SetIC(kb.tiles[i].icon, ns.IC[k]) end   -- (the icons you picked)
        local data = ns.Killboard and ns.Killboard() or { people = {}, totals = { kosKills = 0, bounties = 0, copper = 0, kosKilledUs = 0 }, feed = {} }
        local T = data.totals
        kb.tiles[1].value:SetText("|cffff3030" .. T.kosKills .. "|r")
        kb.tiles[2].value:SetText("|cffffa000" .. T.bounties .. "|r  |cffffa000" .. (T.copper > 0 and ("· " .. ns.GoldText(T.copper)) or "") .. "|r")
        kb.tiles[3].value:SetText(T.kosKilledUs)
        local best = data.people[1]
        if best and (best.kosKills + best.bounties) > 0 then
            local rel = ns.RelOf(best.name, best.me)
            local cr, cg, cb = ns.RelColor(rel)
            kb.tiles[4].value:SetText(Hex(cr, cg, cb) .. Show(best.name):match("^%S+") .. "|r")
        else
            kb.tiles[4].value:SetText("|cff808080–|r")
        end
        -- the board
        local sel
        if f.kbSel then   -- (the one picked no longer on the board: the first again, not an empty card)
            local found
            for _, p in ipairs(data.people) do if N(p.name) == f.kbSel then found = true break end end
            if not found then f.kbSel = nil end
        end
        for i, p in ipairs(data.people) do
            local r = BoardRow(kb, i)
            local rel = ns.RelOf(p.name, p.me)
            local cr, cg, cb = ns.RelColor(rel)
            r.pkey = N(p.name)
            if (f.kbSel and f.kbSel == r.pkey) or (not f.kbSel and i == 1) then sel = p end
            local on = sel == p
            for _, l in ipairs(r.sel) do l:SetShown(on) end
            local C = ns.C
            if on then r.bg:Fill(C.accent[1], C.accent[2], C.accent[3], 0.13) else r.bg:Fill(C.card[1], C.card[2], C.card[3], 1) end
            r.crown:SetShown(i == 1 and (p.kosKills + p.bounties) > 0)
            r.rank:SetText(r.crown:IsShown() and "" or tostring(i))
            -- (2nd silver, 3rd bronze – medals; the rest in muted)
            if i == 2 then r.rank:SetTextColor(0.82, 0.82, 0.88) elseif i == 3 then r.rank:SetTextColor(0.8, 0.5, 0.2) else r.rank:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end
            ns.RelIcon(r.who, rel)
            r.name:SetText(Show(p.name))
            r.name:SetTextColor(cr, cg, cb)
            local under = { ns.RelLabel(rel) }
            under[#under + 1] = ns.RankMove(p)
            under[#under + 1] = ns.RankWeek(p)
            r.rel:SetText(table.concat(under, "   "))
            r.cells[3]:SetText("|cffff3030" .. ns.IT("skull") .. " " .. p.kosKills .. "|r")
            r.cells[4]:SetText((p.bounties > 0 and "|cffffa000" or "|cff808080") .. ns.IT("coin") .. " " .. p.bounties .. "|r")
            r.cells[5]:SetText(p.copper > 0 and ("|cffffd100" .. ns.GoldText(p.copper) .. "|r") or "|cff808080–|r")
            r.cells[6]:SetText("|cffa0a0a0" .. ns.IT("bone") .. " " .. p.kosDeaths .. "|r")
            local topKey, topN = nil, 0
            for k, c in pairs(p.kosVictims) do if c > topN or (c == topN and k < (topKey or "~")) then topKey, topN = k, c end end
            r.cells[7]:SetText(topKey and (ns.EnemyText(topKey, false, true) .. " ×" .. topN) or "|cff808080–|r")
            r:Show()
        end
        for i = #data.people + 1, #kb.rows do kb.rows[i]:Hide() end
        kb.child:SetHeight(math.max(10, #data.people * KB_ROW))
        if sel then Card(kb, sel); kb.card:Show() else kb.card:Hide() end
        -- the latest
        local L = kb.feed
        L.w = BOARD_W - 20
        L:Reset(-4)
        local up, down
        for _, p in ipairs(data.people) do
            if type(p.move) == "number" and p.move > 0 and (not up or p.move > up.move) then up = p end
            if type(p.move) == "number" and p.move < 0 and (not down or p.move < down.move) then down = p end
        end
        local movers = 0
        if up or down then
            local function Name(p) local rr, gg, bb = ns.RelColor(ns.RelOf(p.name, p.me)); return Hex(rr, gg, bb) .. Show(p.name) .. "|r" end
            L:Line(nil, "|cffa0a0a0THIS WEEK|r    " .. (up and (ns.RankMove(up) .. " " .. Name(up) .. "  ") or "")
                .. (down and (ns.RankMove(down) .. " " .. Name(down)) or ""), nil, nil, 18)
            movers = 1
        end
        L:Head("Latest", 0.62, 0.57, 0.51)
        if #data.feed == 0 then L:Line(nil, "|cff808080Nothing yet – kills, deaths and bounties of you, your guild and friends show here.|r") end
        for i = 1, math.min(5 - movers, #data.feed) do
            local e = data.feed[i]
            local rel = ns.RelOf(e.who)
            local wr, wg, wb = ns.RelColor(rel)
            local who = Hex(wr, wg, wb) .. (rel == "you" and "You" or Show(e.who)) .. "|r"
            local z = e.z and ("  |cffa0a0a0· " .. ns.ShortPlace(e.z) .. "|r") or ""
            local text, icon
            if e.kind == "bounty" then
                text, icon = who .. " claimed the bounty on " .. ns.EnemyText(e.key) .. "  |cffffa000" .. ns.GoldText(e.copper) .. "|r" .. z, COIN
            elseif e.kind == "kos" then
                text, icon = who .. " killed " .. ns.EnemyText(e.key) .. " |cffff3030KOS|r" .. z, SKULL
            else
                text, icon = ns.EnemyText(e.key, true) .. ns.DeathPct(e.p) .. " killed " .. who .. ns.DeathWith(e.with) .. z, BONE
            end
            L:Line(icon, text, "|cffa0a0a0" .. Ago(e.t) .. "|r", e.key, 18)
        end
    end
end

-- Hovering an enemy player in the world: WatchX adds KOS, kills, last seen and the note to the tooltip.
local function TooltipUnit(tip)
    if not (tip and tip.GetUnit) then return end
    local _, unit = tip:GetUnit()
    if type(issecretvalue) == "function" and unit and issecretvalue(unit) then return end
    if type(unit) ~= "string" or not UnitIsPlayer(unit) then return end
    local key, _, first = ns.PlayerKey(unit)
    if not key then return end
    local rec = ns.db.enemies[key]
    local guild = GetGuildInfo(unit)
    if type(issecretvalue) == "function" and guild and issecretvalue(guild) then guild = nil end
    local kos, why = ns.IsKOS(key, first, guild)
    local role, how = ns.Role(key, unit)
    local avoidRec = rec and rec.avoid and rec or (ns.Avoided and ns.Avoided(key)) or nil   -- by full or first name
    local avoid = avoidRec ~= nil
    local goodRec = not avoid and (rec and rec.good and rec or (ns.Good and ns.Good(key))) or nil
    local ww = ns.Wanted and ns.Wanted(key) or (rec and rec.wanted and ns.db.wantedOn ~= false and rec.wanted)
    if not rec and not kos and not role and not ww and not avoid and not goodRec then return end
    if ww then tip:AddLine("WatchX: " .. ns.WantedLine(ww), 1, 1, 1, true) end
    if avoid then tip:AddLine(ns.AvoidLine(avoidRec), 1, 0.5, 0.25, true) end
    if goodRec then tip:AddLine(ns.GoodLine(goodRec), 0.25, 1, 0.25, true) end
    if role == "healer" then tip:AddLine("WatchX: healer (" .. tostring(how) .. ")", 0.3, 1, 0.4)
    elseif role == "dps" then tip:AddLine("WatchX: not a healer (" .. tostring(how) .. ")", 0.7, 0.7, 0.7) end
    if kos then
        local from = why ~= "guild" and rec and rec.kosFrom
        tip:AddLine(why == "guild" and "WatchX: KOS guild" or ("WatchX: KOS – kill on sight" .. (from and (" (from " .. from:gsub("%-", " ") .. ")") or "")), 1, 0.2, 0.2)
    end
    if rec then
        if (rec.seen or 0) > 0 or (rec.kills or 0) > 0 or (rec.deaths or 0) > 0 then
            tip:AddLine("WatchX: you killed " .. (rec.kills or 0) .. " · killed you " .. (rec.deaths or 0)
                .. " · seen " .. (rec.seen or 1) .. "x", 1, 0.82, 0)
        end
        if rec.note and not avoid and not goodRec then tip:AddLine("Note: " .. rec.note, 1, 1, 0.6, true) end
    end
    tip:Show()
end
function ns.HookTooltip()
    if ns.tooltipHooked then return end
    ns.tooltipHooked = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tip)
            if tip == GameTooltip then pcall(TooltipUnit, tip) end
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        pcall(GameTooltip.HookScript, GameTooltip, "OnTooltipSetUnit", function(tip) pcall(TooltipUnit, tip) end)
    end
end

-- ---------------------------------------------------------------- Nearby settings page (WatchX > Nearby)
-- The Enemies list is its own thing: its own page under WatchX.
-- tab: "enemies" (the list), "plates", "kos" (KOS and bounties) or "avoid"
function ns.OpenNearbySettings(tab) ns.OpenWindow(tab or "enemies") end

function ns.BuildNearbySettings()
    -- Four pages (PvP in the settings window): the Enemies list, nameplates, KOS & bounties, the avoid list. Each one
    -- scrolls; its groups sit in boxes. The helpers below add to the current page "o" at "y".
    local L, W = 20, 592      -- left edge, width (inside the cards)
    local CTRL = L + 210      -- (the shared rows' old control column: they put theirs on the right now)
    local o, y
    local checks, P = {}, {}
    local function Done()   -- (a page's end: its last card ends a little under its last row)
        if o then o.contentH = -y + 24; o:SetHeight(-y + 40) end
    end
    local function NewSub(key, globalName, titleText, subText)
        Done()
        local page = CreateFrame("Frame", globalName, UIParent)
        page:Hide()
        local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", page, "TOPLEFT", 0, -4)
        scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -28, 4)
        o = CreateFrame("Frame", nil, scroll)
        o:SetSize(650, 900)
        scroll:SetScrollChild(o)
        local title = o:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", o, "TOPLEFT", 16, -16)
        title:SetText(titleText)
        local sub = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText(subText)
        y = -46
        local po = o
        page:SetScript("OnShow", function() ns.RefreshPvPOptions(); ns.PageCards(po) end)
        ns.AddTab(key, page)
        return page
    end
    local function heading(text)
        y = y - 8
        ns.SectionHead(o, L, y, text)
        y = y - 22
    end
    local function check(label, hint, get, set)
        local ind = label:match("^ +") and 16 or 0   -- ("    Name": a choice under the one above, its whole row in)
        local cb, name, rowH = ns.SwitchRow(o, L - 4 + ind, y + 2, (label:gsub("^ +", "")), hint, 544 - ind)
        cb.get = get
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            for _, c in ipairs(checks) do if c.get then c:SetChecked(c.get()) end end   -- (one may set another: all again)
            ns.RefreshUI()
        end)
        checks[#checks + 1] = cb
        y = y - rowH
    end
    -- a row with a name and a value to step: Name and hint ....... [- 10 +]
    local function stepper(label, hint, get, step)
        local ind = label:match("^ +") and 16 or 0
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4 + ind, y + 2, (label:gsub("^ +", "")), hint, 108, 544 - ind)
        local val
        local st = ns.Stepper(o, function(d) step(d); val:SetText(get()) end)
        st:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        val = st.val
        y = y - rowH
        local function show() val:SetText(get()) end
        P.steps = P.steps or {}   -- (each one's number, every time its page shows – kept or not by the caller)
        P.steps[#P.steps + 1] = show
        return show
    end
    -- a name to add: Name ....... [ box ] [Add] [Add target]
    local function addRow(label, hint, onAdd, targetText, onTarget)
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, label, nil, 208 + 6 + 60 + 6 + 130)
        local eb = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
        eb:SetSize(200, 20)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(48)
        eb.hint = eb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        eb.hint:SetPoint("LEFT", eb, "LEFT", 2, 0)
        eb.hint:SetText(hint)
        local function go()
            local t = ns.Trim(eb:GetText())
            if t ~= "" and onAdd(t) ~= false then eb:SetText("") end   -- refused (it says why): the text stays to fix
            eb:ClearFocus()
            eb.hint:SetShown(eb:GetText() == "")
        end
        eb:SetScript("OnEnterPressed", go)
        eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
        eb:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
        eb:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
        local add = Button(o, "Add", 60, 26, go)
        local tb = Button(o, targetText, 130, 26, onTarget)
        tb:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        add:SetPoint("TOPRIGHT", tb, "TOPLEFT", -6, 0)
        eb:SetPoint("TOPRIGHT", add, "TOPLEFT", -8, -3)   -- (its field: 2 out on the right, 3 up)
        y = y - rowH
    end
    -- a few lines of explanation, in grey, where a row's name would be
    local function note(text, x)
        local fs = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        fs:SetPoint("TOPLEFT", o, "TOPLEFT", x or L, y - 2)
        fs:SetWidth(W - 40)
        fs:SetJustifyH("LEFT")
        fs:SetText((text:gsub("|cffffd100", ns.AccentCode())))   -- (the old gold: the look's accent)
        -- (wrapped onto more lines: what comes after it that much lower – it isn't written over)
        local h = ns.TextH(fs) or 12
        if h > 14 then y = y - (h - 12) end
        return fs
    end

    -- ===== Enemies list
    NewSub("enemies", "WatchXNearbyOptions", "Enemies list", "Enemy players around you, and warnings when they show up")
    heading("THE LIST")
    check("Show the Enemies list", "Every enemy player near you, the newest at the top",
        function() return db().nearby end, function(v) ns.SetNearby(v) end)
    check("Show the list when it's empty", "Otherwise it only shows up when enemies are around",
        function() return db().nearbyShowEmpty == true end, function(v) db().nearbyShowEmpty = v end)
    P.max = stepper("Max players shown", "3 to 20, default 10", function() return ns.NearbyMax() end, function(d)
        db().nearbyMax = math.max(3, math.min(ns.NB_ROWS, ns.NearbyMax() + d)); ns.RefreshUI()
    end)
    P.keep = stepper("Keep players for", "Minutes after last seen, 1 to 30. Default 5", function() return ns.NearbyKeepMin() end, function(d)
        db().nearbyKeep = math.max(1, math.min(30, ns.NearbyKeepMin() + d)); ns.RefreshUI()
    end)
    stepper("Background", "How solid the list's background is, at 0% only the text shows", function() return math.floor(ns.NearbyAlpha() * 100 + 0.5) .. "%" end, function(d)
        db().nearbyAlpha = math.max(0, math.min(1, math.floor((ns.NearbyAlpha() + d * 0.1) * 10 + 0.5) / 10)); ns.RefreshUI()
    end)
    stepper("When it's quiet", "The whole list once no enemy has been near for 30 seconds", function() return math.floor(ns.NearbyQuiet() * 100 + 0.5) .. "%" end, function(d)
        db().nearbyQuiet = math.max(0.2, math.min(1, math.floor((ns.NearbyQuiet() + d * 0.1) * 10 + 0.5) / 10)); ns.RefreshUI()
    end)
    do   -- the list's title: buttons, ping and fps, or nothing (a click: the next one)
        local NAMES = { buttons = "Buttons", stats = "Ping & fps", none = "Nothing" }
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "In the list's title", "Pick the buttons in the row below", 180)
        local b = FlatButton(o, "", 180, 26)
        b:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        ns.PickButton(b, "In the list's title", { { "buttons", NAMES.buttons }, { "stats", NAMES.stats }, { "none", NAMES.none } },
            ns.NearbyTitleMode, function(v) db().nearbyTitle = v end, function() ns.RefreshUI() end)
        b.get = ns.NearbyTitleMode
        function b:SetChecked() self.Paint() end
        checks[#checks + 1] = b
        y = y - rowH
        -- how many: 0 to 4 (the settings always there besides)
        P.titleN = stepper("How many buttons", "0 to 4. Settings always stays at the right end", function() return ns.TitleCount() end, function(d)
            db().titleCount = math.max(0, math.min(ns.TITLE_SLOTS, ns.TitleCount() + d))
            if ns.TitleBtnsChanged then ns.TitleBtnsChanged() end
            if ns.RefreshPvPOptions then ns.RefreshPvPOptions() end
        end)
        -- its buttons: up to four places, a click says what goes there; the settings always last, at the right end
        local SW = ns.TITLE_SLOTS * 32 + 26
        right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Its buttons", "Click to change, or right-click on the list", SW)
        P.titleSlots = {}
        for i = 1, ns.TITLE_SLOTS + 1 do
            local sb = FlatButton(o, "", 26, 26)
            sb:SetPoint("TOPLEFT", o, "TOPLEFT", right - SW + (i - 1) * 32, cy)
            sb.icon = sb:CreateTexture(nil, "ARTWORK")
            sb.icon:SetPoint("TOPLEFT", sb, "TOPLEFT", 4, -4)
            sb.icon:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", -4, 4)
            sb.slot = i <= ns.TITLE_SLOTS and i or nil
            sb.get = function() return sb.slot and ns.TitleBtns()[sb.slot] or "settings" end
            local bRight, bTop = right, cy
            function sb:SetChecked(k)
                local e = ns.TitleBtnSpec(k)
                self.spec = e
                ns.TitleBtnPaint(self.icon, e)
                self:SetText(e and "" or "|cff808080+|r")
                self:SetAlpha(self.slot and 1 or 0.6)
                -- only the places you want, against the right end with the settings last
                local n = ns.TitleCount()
                self:ClearAllPoints()
                self:SetPoint("TOPLEFT", o, "TOPLEFT", bRight - 26 - (n + 1 - (self.slot or (n + 1))) * 32, bTop)
                self:SetShown(not self.slot or self.slot <= n)
            end
            sb:SetScript("OnClick", function(self) if self.slot then ns.TitleBtnMenu(self, self.slot) end end)
            sb:SetScript("OnEnter", function(self)
                if not self.slot then Tip(self, "Settings", "Always there, at the right end") return end
                Tip(self, (self.spec and self.spec.name or "Nothing here") .. "  |cff808080(button " .. self.slot .. ")|r",
                    "Click to put another button here, or none")
            end)
            sb:SetScript("OnLeave", GameTooltip_Hide)
            checks[#checks + 1] = sb
            P.titleSlots[i] = sb
        end
        y = y - rowH
    end
    check("Attach under the mini bar", "Same width as the mini bar, and moves with it",
        function() return db().nearbyAttach ~= false end, function(v) db().nearbyAttach = v; ns.AttachNearby() end)
    do   -- three buttons at the right: an example, empty it, the Enemies window
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, nil, nil, 140 + 6 + 100 + 6 + 140)
        local hist = Button(o, "Enemies window...", 140, 26, function() HideBlizzardMenus(); ns.ShowHistory() end)
        hist:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        local clr = Button(o, "Clear list", 100, 26, function() wipe(ns.nearby); ns.RefreshUI() end)
        clr:SetPoint("TOPRIGHT", hist, "TOPLEFT", -6, 0)
        local ex = Button(o, "Show example", 140, 26, function() HideBlizzardMenus(); ns.NearbyTest() end)
        ex:SetPoint("TOPRIGHT", clr, "TOPLEFT", -6, 0)
        y = y - rowH
    end

    heading("IN INSTANCES")
    check("Hide in dungeons", "Otherwise the list is shown faded there",
        function() return db().nearbyHideDungeon == true end, function(v) db().nearbyHideDungeon = v end)
    check("Hide in raids", "Otherwise the list is shown faded there",
        function() return db().nearbyHideRaid == true end, function(v) db().nearbyHideRaid = v end)
    -- (the title bar alone is the list hidden but its bar kept: ticked, the list is hidden there too; shown, it isn't)
    check("Hide in battlegrounds", "Arenas too, the KOS and stealth warnings still come. Off: only its title bar, the enemy team under it",
        function() return db().nearbyNoBG ~= false end, function(v) db().nearbyNoBG = v; if not v then db().nearbyBGBar = nil end end)
    check("    …but keep its title bar", "Its buttons (the planner, the journal …) stay, with no rows. The enemy team list hangs under it",
        function() return db().nearbyBGBar == true end,
        function(v) db().nearbyBGBar = v or nil; if v then db().nearbyNoBG = true end; if ns.RefreshNearby then ns.RefreshNearby() end end)

    heading("WARNINGS")
    check("Stealth warning", "A card when an enemy near you stealths, or a rogue saps you. Try it with /wx cards",
        function() return db().stealthWarn ~= false end, function(v) db().stealthWarn = v end)
    check("Guess stealth too", "When a nearby rogue, cat druid or night elf vanishes after a hidden cast. Can be wrong",
        function() return db().stealthGuess == true end, function(v) db().stealthGuess = v; if ns.StealthGuessEvents then ns.StealthGuessEvents() end end)
    check("KOS alert", "A red card and a sound when a KOS player shows up",
        function() return db().kosAlert ~= false end, function(v) db().kosAlert = v end)
    check("A card for every enemy", "Off, only KOS, WANTED and stealth get a card. Other enemies just go in the list",
        function() return db().newEnemyCard == true end, function(v) db().newEnemyCard = v end)
    check("Warnings on top of the list", "Off, they sit near the top of the screen. Move them with Unlock bars",
        function() return db().warnDock == true end, function(v) db().warnDock = v end)

    -- a sound for a kind: Name ....... [ Raid warning v ] [>]  (click: the list to pick from; > plays it)
    P.soundBtns, P.combatSnd = {}, {}
    ns.soundBtns = P.soundBtns   -- (for the tests: the Sounds box's)
    local function soundRow(kind, label, hint, list)
        local b, rowH = ns.SoundRow(o, L + 4, CTRL, y, kind, label, hint)
        list = list or P.soundBtns
        list[#list + 1] = b
        y = y - rowH
        return b
    end

    heading("SOUNDS")
    check("Sounds", "Off mutes all the sounds below",
        function() return db().stealthSound ~= false end, function(v) db().stealthSound = v end)
    for _, k in ipairs(ns.SOUND_KINDS) do soundRow(k.kind, k.label, k.hint) end

    heading("TELL OTHERS")
    -- three columns of ticks: what your party / raid, your guild and your friends hear (the last where the switches are)
    do
        local COLF = L - 4 + 578   -- (each column's middle)
        local COLG, COLP = COLF - 90, COLF - 180
        local function colHead(text, x)
            local h = o:CreateFontString(nil, "OVERLAY")
            ns.Font(h, "semibold", 11)
            h.wxFont = true
            h:SetTextColor(ns.C.muted[1], ns.C.muted[2], ns.C.muted[3])
            h:SetPoint("TOP", o, "TOPLEFT", x, y - 2)
            h:SetText(text)
        end
        colHead("Party / raid", COLP)
        colHead("Guild", COLG)
        colHead("Friends", COLF)
        y = y - 22
        local function box(x, get, set)
            local cb = ns.CheckBox(o)
            cb:SetSize(26, 26)
            cb:SetPoint("TOP", o, "TOPLEFT", x, y + 5)   -- (level with the row's name)
            cb.get = get
            cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); self:SetChecked(get()); ns.RefreshUI() end)
            checks[#checks + 1] = cb
        end
        local function row(label, hint, pkey, gkey, on, own, fkey)
            local name = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            name:SetPoint("TOPLEFT", o, "TOPLEFT", L, y - 1)
            name:SetText(label)
            if hint then
                local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                h:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
                h:SetText(hint)
            end
            box(COLP, function() return ns.ShareWants(pkey, false, on) end, function(v) db()[pkey] = v end)
            box(COLG, function() return own and db()[gkey] == true or (not own and ns.ShareWants(pkey, gkey, on)) end,
                function(v) db()[gkey] = v end)
            box(COLF, function() return own and db()[fkey] == true or (not own and ns.ShareWants(pkey, fkey, on)) end,
                function(v) db()[fkey] = v end)
            y = y - (hint and 40 or 30)
        end
        row(ns.AccentCode() .. "Tell them|r", "A chat line when you spot one of these", "shareParty", "shareGuild", false, true, "shareFriends")
        row("Stealth", nil, "shareStealth", "shareGuildStealth", true, nil, "shareFriendsStealth")
        row("Kill on sight", nil, "shareKOS", "shareGuildKOS", true, nil, "shareFriendsKOS")
        row("WANTED", "With the reward", "shareWanted", "shareGuildWanted", true, nil, "shareFriendsWanted")
        row("Every new enemy", "At most one line every 10 seconds", "shareAll", "shareGuildAll", false, nil, "shareFriendsAll")
        -- the friends: names, a whisper each (any you know are offline are skipped)
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Friends to whisper", nil, 268 + 6 + 116)
        local eb = CreateFrame("EditBox", "WatchXShareFriends", o, "InputBoxTemplate")
        eb:SetSize(260, 20)
        eb:SetPoint("TOPRIGHT", o, "TOPLEFT", right - 116 - 6 - 2, cy - 3)   -- (its field: 2 out on the right, 3 up)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(240)
        local function show() eb:SetText(table.concat(type(db().shareFriendNames) == "table" and db().shareFriendNames or {}, ", ")) end
        local function save() ns.SetShareFriends(eb:GetText()); show() end
        eb:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
        eb:SetScript("OnEditFocusLost", save)
        eb:SetScript("OnEscapePressed", function(self) show(); self:ClearFocus() end)
        eb:SetScript("OnShow", show)
        P.friendsBox = eb
        do   -- or from your friends list: a click puts one in (ticked) or takes them out; the list opens again to pick more
            local pick = FlatButton(o, "Friends list…", 116, 26)
            pick:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
            P.friendsPick = pick
            local function Toggle(name)
                local out, had = {}, false
                for _, n in ipairs(type(db().shareFriendNames) == "table" and db().shareFriendNames or {}) do
                    if n:lower() == name:lower() then had = true else out[#out + 1] = n end
                end
                if not had then out[#out + 1] = name end
                db().shareFriendNames = out
                show()
            end
            -- (the game's friends and your Battle.net friends in WoW, by their character: Name-Realm on another realm)
            local function Open()
                local chosen = {}
                for _, n in ipairs(type(db().shareFriendNames) == "table" and db().shareFriendNames or {}) do chosen[n:lower()] = true end
                local W = ns.Whispers
                if W then W.friendsAt = nil end   -- (now, not the 5 seconds old one)
                local ok, list = pcall(function() return W and W.Friends and W.Friends() or {} end)
                list = ok and type(list) == "table" and list or {}
                local home = (ns.Plain(GetRealmName and GetRealmName()) or ""):gsub("%s", "")
                local on, off, seen, bnAway = {}, {}, {}, 0
                for _, f in ipairs(list) do
                    local n, tag = f.name, nil
                    if f.bn then
                        local realm = type(f.realm) == "string" and f.realm:gsub("%s", "") or ""
                        n = f.char and (realm ~= "" and realm ~= home and (f.char .. "-" .. realm) or f.char) or nil
                        tag = tostring(f.name):match("^BN:([^#]+)")
                        if not n then bnAway = bnAway + 1 end
                    end
                    if type(n) == "string" and n ~= "" and not seen[n:lower()] then
                        seen[n:lower()] = true
                        local c = f.online and f.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[f.class]
                        local hex = c and c.colorStr
                        local box = chosen[n:lower()] and ns.PICK_TICK or ns.PICK_NONE   -- (ticked: as in every choice's list)
                        local label = box .. (hex and ("|c" .. hex .. n .. "|r") or f.online and n or ("|cff808080" .. n .. "|r"))
                            .. ((tonumber(f.level) or 0) > 0 and ("  |cff999999" .. f.level .. "|r") or "")
                            .. (tag and ("  |cff6fa8dc" .. tag .. "|r") or "")
                        local row = { label, function() Toggle(n); Open() end }
                        if f.online then on[#on + 1] = row else off[#off + 1] = row end
                    end
                end
                local items = {}
                if #on > 0 then items[#items + 1] = { "Online", head = true } end
                for _, r in ipairs(on) do items[#items + 1] = r end
                if #off > 0 then items[#items + 1] = { "Offline", head = true } end
                for i = 1, math.min(#off, math.max(0, 30 - #on)) do items[#items + 1] = off[i] end
                P.friendsNone = #items == 0
                if #items == 0 then
                    items[1] = { bnAway > 0 and "|cff999999None of your friends is in WoW right now|r"
                        or "|cff999999Your friends list is empty (press O)|r", function() end }
                end
                ns.ShowMenu(pick, "Click a friend to add or remove", items)
            end
            P.friendsOpen = Open
            pick:SetScript("OnClick", function(self)
                if WatchXMenu and WatchXMenu:IsShown() and WatchXMenu.anchor == self then WatchXMenu:Hide() return end
                if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end   -- (the latest who's on)
                Open()
                if P.friendsNone then   -- (the game may not have them yet: once it does, the list again)
                    P.friendsEv = P.friendsEv or CreateFrame("Frame")
                    P.friendsEv:RegisterEvent("FRIENDLIST_UPDATE")
                    P.friendsEv:RegisterEvent("BN_FRIEND_INFO_CHANGED")
                    P.friendsEv:SetScript("OnEvent", function(ev)
                        if not (P.friendsNone and WatchXMenu and WatchXMenu:IsShown() and WatchXMenu.anchor == pick) then
                            ev:UnregisterEvent("FRIENDLIST_UPDATE"); ev:UnregisterEvent("BN_FRIEND_INFO_CHANGED") return
                        end
                        Open()
                    end)
                end
            end)
            pick:SetScript("OnEnter", function(self) Tip(self, "Friends list", "Pick friends from your friends list, and Battle.net friends who are in WoW. The ticked ones get the whispers.") end)
            pick:SetScript("OnLeave", GameTooltip_Hide)
        end
        y = y - rowH
        note("Names with commas between (Name-Realm for another realm), or pick them from your friends list. Friends who are offline are skipped.")
        y = y - 22
    end
    note("Each line gives your zone and coordinates. They are not sent in battlegrounds or arenas.")
    y = y - 18
    note("To tell others about one player yourself, right-click them in the list and pick where.")
    y = y - 24

    -- what each mark in the list's rows means (the rows show icons, not words: there's no room for words)
    heading("THE ICONS IN THE LIST")
    do   -- each mark in a column of its own, so every line's words start at one place
        local font, A = ns.FontObj("GameFontHighlight"), ns.AccentCode()
        for _, it in ipairs({
            { "|TInterface\\TargetingFrame\\UI-Classes-Circles:14:14:0:0:256:256:0:64:0:64|t", "Their class, and the row's colour says it too. Their level is next to it." },
            { ns.IT("skull", 14), "KOS, a player to kill on sight." },
            { ns.IT("coin", 14), "Wanted, a player with a bounty on them." },
            { ns.IT("pass", 14), "Avoid, a player you don't play with." },
            { ns.IT("stealth", 14), "They just used Stealth, Vanish, Prowl or Shadowmeld." },
            { ns.NearbyTargetIcon(14), "They have you targeted." },
            { "|cff40ff60+|r", "A proven healer." },
            { A .. "*|r", "You have a note on them." },
            { "|cffa0a0a05m|r", "How long since you saw them, when they're out of sight." },
        }) do
            local m = o:CreateFontString(nil, "OVERLAY")
            m:SetFontObject(font); m.wxFont = true
            m:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
            m:SetWidth(26); m:SetJustifyH("CENTER"); m:SetWordWrap(false)
            m:SetText(it[1])
            local t = o:CreateFontString(nil, "OVERLAY")
            t:SetFontObject(font); t.wxFont = true
            t:SetPoint("TOPLEFT", o, "TOPLEFT", L + 34, y)
            t:SetWidth(W - 34); t:SetJustifyH("LEFT")
            t:SetText(it[2])
            y = y - (tonumber(t:GetStringHeight()) or 14) - 5
        end
        y = y - 12
    end
    heading("HOW IT WORKS")
    local _, helpH = ns.HelpLines(nil, o, L, y, W, {
        "|cffaaaaaa•|r  Every enemy player seen on a nameplate, as your target or under your mouse is listed, newest first.",
        "|cffaaaaaa•|r  A bright row was seen in the last 30 seconds. A faded row was seen a few minutes ago.",
        "|cffaaaaaa•|r  |cffffd100Click a row|r to target that player. Hover it to read all WatchX knows about them.",
        "|cffaaaaaa•|r  Turn on |cffffd100enemy nameplates|r (key V) to see the most. In dungeons and raids the list is faded.",
        "|cffaaaaaa•|r  |cffffd100Right-click a row|r to put them or their guild on KOS, post a bounty, add a note or tell others.",
        "|cffaaaaaa•|r  |cffffd100The Enemies window|r keeps everyone you've met, with kills, deaths, when you last saw them and notes.",
        "|cffaaaaaa•|r  Nothing goes to your phone. For that, turn on Alert on any enemy player (Alerts & scan).",
        "|cffa0a0a0/wx enemies on, /wx enemies off or /wx enemies test|r",
    })
    y = y - helpH - 12

    -- ===== Nameplates
    NewSub("plates", "WatchXPlateOptions", "Nameplates", "Icons on players' nameplates. Works without the Enemies list")
    heading("NAMEPLATE ICONS")
    check("Class icon over enemy players", "Their class. The marks, potions, cooldowns and buffs below sit on this icon",
        function() return db().plateIcons == true end, function(v) db().plateIcons = v; ns.UpdatePlates() end)
    check("Class icon over friendly players", "Needs friendly nameplates on (Shift+V)",
        function() return db().plateFriendly == true end, function(v) db().plateFriendly = v; ns.UpdatePlates() end)
    check("Healer mark", "A green + on proven healers, on the nameplate and in the Enemies list",
        function() return db().plateHealer ~= false end, function(v) db().plateHealer = v; ns.UpdatePlates() end)
    check("KOS mark", "A red ring and a skull on KOS players and members of KOS guilds",
        function() return db().plateKOS ~= false end, function(v) db().plateKOS = v; ns.UpdatePlates() end)
    check("Stances and forms", "A warrior's stance or a druid's form, on the corner of the class icon",
        function() return db().plateStance ~= false end, function(v) db().plateStance = v; ns.UpdatePlates() end)
    check("Potions they drink", "Free Action, Invulnerability, Swiftness and more, while they last",
        function() return db().platePotions ~= false end, function(v) db().platePotions = v; ns.UpdatePlates() end)
    check("Cooldowns they use", "Blind, Vanish, trinket and more, until ready again. The ones ticked on Enemy cooldowns",
        function() return db().plateCooldowns ~= false end, function(v) db().plateCooldowns = v; ns.UpdatePlates() end)
    check("Buffs on them", "Blessing of Freedom, Ice Block, Evasion and more, while they last. Pick them below",
        function() return db().plateBuffs ~= false end, function(v) db().plateBuffs = v; ns.UpdatePlates() end)
    check("Their buffs on top", "Every buff on enemy players, over their debuffs. Drag them below. The game's own two then go",
        function() return ns.TargetBuffs.On() end, function(v) db().targetMagic = v or nil; ns.TargetBuffs.Paint(); ns.UpdatePlates() end)
    check("  Only those that can be dispelled", "Only the ones a dispel or purge takes, like Arcane Intellect",
        function() return ns.TargetBuffs.Magic() end, function(v) db().topBuffsMagic = v or nil; ns.TargetBuffs.Paint(); ns.UpdatePlates() end)
    check("  A glow on those that can be dispelled", "So you see at once what to purge",
        function() return ns.TargetBuffs.Glow() end, function(v) db().topBuffsGlow = v and nil or false; ns.TargetBuffs.Paint() end)
    check("  Only on your target", "Not on every enemy player's nameplate",
        function() return ns.TargetBuffs.TargetOnly() end, function(v) db().topBuffsTarget = v or nil; ns.TargetBuffs.Paint(); ns.UpdatePlates() end)
    check("A sound when they get one", "In battlegrounds, when an enemy near you gets a buff you follow",
        function() return db().plateBuffSound ~= false end,
        function(v) db().plateBuffSound = v; if ns.PlateBox then ns.PlateBox.Changed() end end)
    check("Ranged mobs marked", "An amber sight by the name of mobs that shoot or throw, a violet spark on casters",
        function() return db().mobRange ~= false end, function(v) if ns.MobRange then ns.MobRange.Set(v) else db().mobRange = v end end)
    y = y - select(2, ns.GoRow(o, L + 4, CTRL, y, "Combo points", "combo", "Combo points", "Rogues and druids, on their own page"))
    y = y - select(2, ns.GoRow(o, L + 4, CTRL, y, "Target mark", "target", "Target mark", "Your target's nameplate, easy to see"))
    note("Type |cffffd100/wx plates test|r to try them all on your target's nameplate for 20 seconds.")
    y = y - 22
    heading("THE GAME'S NAMEPLATES")
    check("Nameplates from farther away", "As far out as the game allows, so the list and the warnings see enemies sooner",
        function() return db().plateFar ~= false end, function(v) db().plateFar = v; ns.Safe("far plates", ns.FarPlates) end)
    check("Hide the game's buffs on enemy players", "The game's own small buff icons on them. Mobs and friendly players keep theirs",
        function() return db().plateHideBuffs == true end,
        function(v) db().plateHideBuffs = v; ns.UpdatePlates(); if ns.PlateLayout.EditorTop then ns.PlateLayout.EditorTop() end end)
    check("Hide the game's stun icon", "Its icon for a stun, root or silence on them. You can also move it below",
        function() return db().plateHideCC == true end, function(v) db().plateHideCC = v or nil; ns.UpdatePlates(); if P.size then P.size() end end)
    -- where each group goes and how big: dragged on a drawn nameplate (PlateLayout.lua)
    heading("WHERE THE ICONS GO")
    do
        local h, refresh = ns.PlateLayout.BuildEditor(o, L, y, W)
        P.size = refresh
        y = y - h
    end
    heading("BUFFS ON THEM")
    note("Ticked buffs show on an enemy player's nameplate while they last, whoever cast them, in a fight too. "
        .. "Click a class name to turn all of its buffs off, or on again.")
    y = y - 24
    note("Click |cffffd100BIG|r by the ones that are critical to you. They show bigger and first. In battlegrounds the game hides "
        .. "which buff it is, so there a whole kind of buff gets big at once, after a /reload.")
    y = y - 24
    stepper("Size of the big ones", "110 to 250 % of the others, default 130", function() return ns.PlateLayout.BigPct() end, function(dd)
        db().plateBuffBigSize = math.max(110, math.min(250, ns.PlateLayout.BigPct() + dd * 10)); ns.UpdatePlates()
        if ns.PlateLayout.EditorBuffs then ns.PlateLayout.EditorBuffs() end
    end)
    do
        local h, refresh = ns.PlateLayout.BuildChooser(o, L, y)
        P.buffChoice = refresh
        y = y - h
    end
    heading("HEALERS")
    note("Friendly healers are found by inspecting their talents, enemy healers by a buff or spell only a healing "
        .. "talent gives, such as Riptide or Earth Shield, and by the scoreboard's talent spec or role in a battleground.")
    y = y - 34
    heading("COOLDOWNS")
    note("Shown until it's ready again. PvP spells use WatchX's own times, others the game's base cooldown, so "
        .. "talents aren't counted. You can set your own times on the Enemy cooldowns page.")
    y = y - 34
    stepper("Shortest cooldown", "5 to 300 seconds, default 10 (a kick)", function() return math.max(1, tonumber(db().cdMin) or 10) end,
        function(dd) db().cdMin = math.max(5, math.min(300, (tonumber(db().cdMin) or 10) + dd * 5)) end)
    stepper("Cooldowns on a plate", "1 to 10, default 6", function() return ns.PlateCdMax() end, function(dd)
        db().plateCdMax = math.max(1, math.min(10, ns.PlateCdMax() + dd)); ns.UpdatePlates()
    end)
    y = y - 6
    heading("POTIONS & STANCES")
    note("A potion shows when they drink it or its buff appears on them. A stance shows when they switch, or use an "
        .. "ability only that stance has (Overpower, Shield Wall, Whirlwind).")
    y = y - 34
    note("Tick the potions that matter to you. They get a gold glow, a sound and the big alert, and come first on the nameplate.")
    y = y - 20
    do   -- which potions (PotionAlert.lua)
        local h, paint = ns.PotionAlerts.BuildPicks(o, L, y)
        P.potionPicks = paint
        y = y - h - 8
    end
    do   -- your own potions
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Your own potion", nil, 208 + 6 + 60 + 6 + 76)
        local eb = CreateFrame("EditBox", "WatchXPotionAdd", o, "InputBoxTemplate")
        eb:SetSize(200, 20)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(60)
        local function act(fn)
            local t = ns.Trim(eb:GetText())
            if t ~= "" and fn(t) ~= false then eb:SetText("") end
            eb:ClearFocus()
        end
        eb:SetScript("OnEnterPressed", function() act(ns.AddCustomPotion) end)
        eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
        local add = Button(o, "Add", 60, 26, function() act(ns.AddCustomPotion) end)
        local rem = Button(o, "Remove", 76, 26, function() act(ns.RemoveCustomPotion) end)
        rem:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        add:SetPoint("TOPRIGHT", rem, "TOPLEFT", -6, 0)
        eb:SetPoint("TOPRIGHT", add, "TOPLEFT", -8, -3)   -- (its field: 2 out on the right, 3 up)
        P.potionAdd = eb
        y = y - rowH
        note("Its name and how many seconds it lasts, e.g. |cffffd100Elixir of Giants: 60|r, or a spell ID. "
            .. "Without seconds it counts 30.")
        y = y - 24
        ns.RefreshPotionList = function()
            P.potionPicks()
            ns.UpdatePlates()
        end
    end
    do   -- their alerts, and how many on one plate
        soundRow("potion", "Potion sound", "When an enemy drinks a ticked one. In battlegrounds WatchX's own sound")
        check("Big potion alert", "FREE ACTION and who drank it, big mid-screen. In battlegrounds only the sound (/wx fap tests it)",
            function() return db().potionAlert ~= false end, function(v) db().potionAlert = v; ns.PotionAlerts.Changed() end)
        check("Potions in battlegrounds", "Drawn by the game after your ticks. It can't tell spells apart, so another short magic buff may show",
            function() return db().potionPlate ~= false end, function(v) db().potionPlate = v; ns.PotionAlerts.Changed() end)
        check("  Who used it", "Their name over the icon. The icons then stand a little apart",
            function() return ns.PotionAlerts.WhoOn() end, function(v) db().potionWho = v; ns.PotionAlerts.Changed() end)
        stepper("  Their size", "14 to 80, default 24", function() return ns.PotionAlerts.Size() end, function(d)
            db().potionPlateSize = math.max(14, math.min(80, ns.PotionAlerts.Size() + d * 2)); ns.PotionAlerts.Changed()
        end)
        stepper("Potions on a plate", "1 to 6, default 4", function() return ns.PlatePotionMax() end, function(d)
            db().platePotionMax = math.max(1, math.min(6, ns.PlatePotionMax() + d)); ns.UpdatePlates()
        end)
    end
    y = y - 6
    heading("GROUNDING TOTEM")
    check("Grounding Totem alert", "An icon mid-screen while an enemy's totem is up, as it takes your next spell (/wx grounding tests it)",
        function() return ns.Grounding.On() end, function(v) db().grounding = v; ns.Grounding.Changed() end)
    check("  Nameplates on enemy totems", "The game's own setting. Without it WatchX sees only the cast, not when the totem is gone",
        function() return ns.Grounding.PlatesOn() end, function(v) ns.Grounding.SetPlates(v) end)
    soundRow("grounding", "Grounding Totem sound", "When an enemy's totem comes up")
    y = y - 4

    -- ===== Combo points (Your class): one page for them – on your target's nameplate and with your health & power
    NewSub("combo", "WatchXComboOptions", "Combo points", "For rogues and druids, on your target's nameplate or by your bars")
    heading("WHERE THEY SHOW")
    check("On your target's nameplate", "On players and mobs you can attack",
        function() return db().plateCombo ~= false end, function(v) db().plateCombo = v; if ns.UpdateCombo then ns.UpdateCombo() end end)
    do   -- on the nameplate: below its bar (down under the cast bar while it casts) or above its name – a click: the other;
        -- then up / down and left / right by hand. Each click shows them on your target for a moment (all five lit).
        local NAMES = { under = "Below the bar", over = "Above the name" }
        local function Where() return db().plateComboWhere == "over" and "over" or "under" end
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "…on the nameplate", "Below the bar moves under their cast bar", 180)
        local b = FlatButton(o, "", 180, 26)
        b:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        ns.PickButton(b, "Combo points on the nameplate", { { "under", NAMES.under }, { "over", NAMES.over } }, Where,
            function(v) db().plateComboWhere = v end, function() if ns.ComboPeek then ns.ComboPeek() end end)
        local function paint() b.Paint() end
        P.plateWhere, P.plateWhereBtn = paint, b
        paint()
        y = y - rowH
        local function Px(v) v = tonumber(v) or 0; return v > 0 and ("+" .. v) or tostring(v) end
        local function nudge(key)
            return function(dir)
                db()[key] = math.max(-60, math.min(60, (tonumber(db()[key]) or 0) + dir * 2))
                if db()[key] == 0 then db()[key] = nil end
                if ns.ComboPeek then ns.ComboPeek() end
            end
        end
        P.plateUp = stepper("…up / down", "2 px a click, shown on your target", function() return Px(db().plateComboY) end, nudge("plateComboY"))
        P.plateSide = stepper("…left / right", "0 is the normal spot", function() return Px(db().plateComboX) end, nudge("plateComboX"))
    end
    check("With your health & power", "Next to your health and power bars. Needs Health & power switched on",
        function() return db().resCombo == true end, function(v) db().resCombo = v; if ns.RefreshResources then ns.RefreshResources() end end)
    do   -- with your bars: under them or on top (a click: the other)
        local NAMES = { under = "Under", top = "On top" }
        local function Where() return db().resComboWhere == "top" and "top" or "under" end
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "…where", "Under those bars or on top of them", 180)
        local b = FlatButton(o, "", 180, 26)
        b:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        ns.PickButton(b, "Combo points with your bars", { { "under", NAMES.under }, { "top", NAMES.top } }, Where,
            function(v) db().resComboWhere = v end, function() if ns.RefreshResources then ns.RefreshResources() end end)
        local function paint() b.Paint() end
        paint()
        P.comboWhere, P.comboWhereBtn = paint, b
        y = y - rowH
    end
    heading("LOOK")
    check("Charging glow", "Lit points on the nameplate pulse, brighter towards the last one",
        function() return db().comboGlow ~= false end, function(v) db().comboGlow = v; if ns.UpdateCombo then ns.UpdateCombo() end end)
    do   -- one colour per point (click one: the game's colour picker), or one for all
        local paint, h = ns.ComboColorRow(o, L + 4, CTRL, y)
        P.comboPaint = paint
        y = y - h
    end
    note("Type |cffffd100/wx plates test|r to see them on your target's nameplate, or |cffffd100/wx res|r to see them by "
        .. "your bars. You can also drag them on the nameplate in Settings > Nameplates.")
    y = y - 30

    -- ===== Target mark (TargetMark.lua): your target's nameplate easy to see – each mark its own switch, any together;
    -- one colour and one size for all, then how far out the arrows, how high the mark, how faint the others, how big yours
    NewSub("target", "WatchXTargetOptions", "Target mark", "Your target's nameplate, easy to see when you tab")
    do
        local TM = ns.TargetMark
        heading("HOW YOUR TARGET IS MARKED")
        local HINT = { tmFrame = "A line in your colour, with a black edge", tmArrows = "Pointing in from both sides",
            tmGlow = "A soft light round the bar", tmMark = "A triangle over the name, pointing down",
            tmDim = "Everyone else fainter, so yours stands out", tmBig = "The game's own scale: everything on it grows too" }
        for _, m in ipairs(TM.MARKS) do
            local key = m[1]
            check(m[3], HINT[key], function() return TM.On(key) end, function(v) TM.Set(key, v) end)
        end
        heading("NAMEPLATES")
        check("No level on players at 60", "The game's level box beside a 60's health bar, hidden. Mobs and lower players keep theirs",
            function() return TM.HideMaxOn() end, function(v) TM.SetHideMax(v) end)
        heading("LOOK")
        do   -- the colour: a swatch (the game's colour picker) and back to gold
            local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Colour", "For the frame, arrows, glow and mark", 30 + 6 + 80)
            local sw = ns.Swatch(o, 30, 26)
            local reset = FlatButton(o, "Gold", 80, 26, function()
                TM.SetColor(nil); local c = TM.Color(); sw:Paint(c[1], c[2], c[3])
            end)
            reset:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
            sw:SetPoint("TOPRIGHT", reset, "TOPLEFT", -6, 0)
            local function paint() local c = TM.Color(); sw:Paint(c[1], c[2], c[3]) end
            sw:SetScript("OnClick", function()
                ns.PickColor(TM.Color(), function(r, g, b) TM.SetColor(r, g, b); paint() end)
            end)
            sw:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Target mark colour", "Click to pick it") end)
            sw:SetScript("OnLeave", GameTooltip_Hide)
            paint()
            o:HookScript("OnShow", paint)
            y = y - rowH
        end
        local function pct(name) return function() return TM.Num(name) .. "%" end end
        local function px(name) return function() return TM.Num(name) .. " px" end end
        local function step(name) return function(dir) TM.Step(name, dir) end end
        stepper("Size", "The arrows, the mark and the frame's and glow's thickness. 100% is normal",
            pct("size"), step("size"))
        stepper("Arrows' distance", "From the frame's ends. Farther out clears the icons beside the bar", px("gap"), step("gap"))
        stepper("Mark's height", "Over the bar, to the mark's point", px("markY"), step("markY"))
        stepper("Others faded to", "How much of the other nameplates still shows", pct("dim"), step("dim"))
        stepper("Your target's size", "Its whole nameplate, with all on it", pct("big"), step("big"))
        y = y - 6
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Test", "Shows it on what you have targeted for 8 seconds", 160)
        local test = FlatButton(o, "Test on your target", 160, 26, function() TM.Demo() end)
        test:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        y = y - rowH
        note("Marks players and mobs you can attack. A bigger nameplate changes the game's own setting for it, and "
            .. "puts it back when you switch it off. It never changes in a fight, only when the fight ends.")
        y = y - 40
    end

    -- ===== KOS & bounties
    local kosPage = NewSub("kos", "WatchXKOSOptions", "KOS & bounties", "Kill on sight and WANTED bounties, shared with your guild and friends")
    heading("KILL ON SIGHT")
    check("Share my KOS list", "Sends your KOS list, kills, deaths and sightings to the guild and friends below",
        function() return db().kosShare ~= false end, function(v) db().kosShare = v end)
    check("Take their KOS lists", "Their KOS players join your list, marked with who sent them. One you remove stays off",
        function() return db().kosTake ~= false end, function(v) db().kosTake = v end)
    check("    With my guild", "Send to and take from guild members",
        function() return db().kosGuild ~= false end, function(v) db().kosGuild = v end)
    check("    With my friends", "Send to and take from friends who are online",
        function() return db().kosFriends ~= false end, function(v) db().kosFriends = v end)
    check("Tell me in chat when KOS comes in", "A chat line like \"You got 12 new KOS players from Bob\"",
        function() return db().kosTell ~= false end, function(v) db().kosTell = v end)
    check("KOS and WANTED on the map", "Where you, your guild or friends last saw them, on the world map and minimap",
        function() return db().kosMap ~= false end, function(v) db().kosMap = v; if ns.RefreshSeenPins then ns.RefreshSeenPins() end end)
    stepper("    Keep pins for", "10, 20 or 30 minutes after the last sighting",
        function() return ns.MapPinMinutes and ns.MapPinMinutes() or 10 end,
        function(d)
            local m = math.max(10, math.min(30, (ns.MapPinMinutes and ns.MapPinMinutes() or 10) + d * 10))
            db().kosMapMin = m ~= 10 and m or nil
            if ns.RefreshSeenPins then ns.RefreshSeenPins() end
        end)
    y = y - 4
    addRow("KOS player", "Name (e.g. Shixa Nightblade)", function(t)
        local key = ns.KeyFromName(t)
        if not key then ns.Print("\"" .. t .. "\" isn't a player name.") return false end
        ns.SetKOS(key, true)
    end, "Add target", function()
        local key, full
        if UnitExists("target") then key, full = ns.PlayerKey("target") end
        if key and UnitIsPlayer("target") then ns.EnemyRecord(key, full); ns.SetKOS(key, true)
        else ns.Print("Target a player first.") end
    end)
    addRow("KOS guild", "Guild name", function(t) ns.SetGuildKOS(t, true) end, "Target's guild", function()
        local g = UnitExists("target") and GetGuildInfo("target")
        if type(issecretvalue) == "function" and g and issecretvalue(g) then g = nil end
        if type(g) == "string" and g ~= "" then ns.SetGuildKOS(g, true) else ns.Print("Target a player in a guild first.") end
    end)
    do   -- the whole list, in the Enemies window (the chips below: the first ones)
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "KOS list",
            "Everyone on it, in the Enemies window. Click the × on a name below to remove it", 120)
        local kl = Button(o, "KOS list...", 120, 26, function() ns.ShowHistory("kos") end)
        kl:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        y = y - rowH
    end
    -- the KOS guilds and players as small chips with an × (red: kill on sight), three a row across the card
    local kosO = o
    local chips, CH, CW = {}, 28, math.floor((W - 16) / 3)
    local chipTop = y - 2
    local function chip(i)
        if chips[i] then return chips[i] end
        local c = CreateFrame("Button", nil, kosO)
        c:SetSize(CW, CH - 4)
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        c:SetPoint("TOPLEFT", kosO, "TOPLEFT", L + col * (CW + 8), chipTop - row * CH)
        local bg = ns.RoundBox(c, 6)
        bg:Fill(0.88, 0.376, 0.353, 0.12)
        bg:Edge(0.88, 0.376, 0.353, 0.35)
        c.text = c:CreateFontString(nil, "OVERLAY")
        c.text:SetFontObject(ns.FontObj("GameFontHighlightSmall"))   -- (made as KOS comes in: in the look at once)
        c.text.wxFont = true
        c.text:SetPoint("LEFT", c, "LEFT", 9, 0)
        c.text:SetPoint("RIGHT", c, "RIGHT", -22, 0)
        c.text:SetJustifyH("LEFT")
        c.text:SetWordWrap(false)
        c.del = CreateFrame("Button", nil, c)
        c.del:SetSize(18, 18)
        c.del:SetPoint("RIGHT", c, "RIGHT", -3, 0)
        local dhl = ns.RoundBox(c.del, 4, "HIGHLIGHT")
        dhl:Fill(1, 1, 1, 0.08)
        local dx = ns.Icon(c.del, "close", 10, ns.C.muted, "ARTWORK")
        dx:SetPoint("CENTER")
        c.del:SetScript("OnClick", function() if c.remove then c.remove() end end)
        chips[i] = c
        return c
    end
    local CHIP_MAX = 18
    local kosEmpty = kosO:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    kosEmpty:SetPoint("TOPLEFT", kosO, "TOPLEFT", L, chipTop - 4)
    kosEmpty:SetText("No KOS yet. Right-click a player in the Enemies list, or add one above.")
    local function RefreshKOS()
        local items = {}
        local guilds = {}
        for _, g in pairs(db().kosGuilds) do guilds[#guilds + 1] = g end
        table.sort(guilds)
        for _, g in ipairs(guilds) do
            items[#items + 1] = { "|cffff8080Guild|r <" .. g .. ">", function() ns.SetGuildKOS(g, false) end }
        end
        local players = {}
        for key, r in pairs(db().enemies) do if r.kos then players[#players + 1] = { key, r.name or key } end end
        table.sort(players, function(a, b) return a[2] < b[2] end)
        for _, p in ipairs(players) do
            items[#items + 1] = { p[2], function() ns.SetKOS(p[1], false) end }
        end
        local more = #items - CHIP_MAX
        for i = 1, CHIP_MAX do
            local it = items[i]
            if it then
                local c = chip(i)
                if i == CHIP_MAX and more > 0 then
                    c.text:SetText("|cffaaaaaa+" .. (more + 1) .. " more in the KOS list|r")
                    c.remove = nil
                    c.del:Hide()
                else
                    c.text:SetText(it[1])
                    c.remove = function() it[2](); RefreshKOS() end
                    c.del:Show()
                end
                c:Show()
            elseif chips[i] then
                chips[i]:Hide()
            end
        end
        kosEmpty:SetShown(#items == 0)
    end
    ns.RefreshKOSChips = function() if kosPage:IsShown() then RefreshKOS() end end
    y = chipTop - math.ceil(CHIP_MAX / 3) * CH - 6

    heading("BOUNTIES")
    check("WANTED bounties", "Gold on an enemy player's head, with a note, shared with your guild and friends",
        function() return db().wantedOn ~= false end, function(v) db().wantedOn = v end)
    check("Share with my guild", "Send to and take from your guild",
        function() return db().wantedGuild ~= false end, function(v) db().wantedGuild = v end)
    check("Share with my friends", "Friends who are online and run WatchX",
        function() return db().wantedFriends ~= false end, function(v) db().wantedFriends = v end)
    check("WANTED alert", "A card and a sound when a WANTED player shows up. Needs the Enemies list on",
        function() return db().wantedAlert ~= false end, function(v) db().wantedAlert = v end)
    check("Announce my bounties in guild chat", "When you post one, and when it's claimed or paid, with the reward",
        function() return db().wantedAnnounce == true end, function(v) db().wantedAnnounce = v end)
    y = y - 4
    addRow("Bounty", "Name: 5g note", function(t)
        local name, rest = t:match("^([^:]+):%s*(.*)$")
        name = ns.Trim(name or t)
        local copper, noteText = ns.ParseMoney(rest or "")
        local kills = noteText:match("^[xX](%d+)%s*")   -- "1g x10 ninja": 1g a kill, up to ten kills
        if kills then noteText = noteText:gsub("^[xX]%d+%s*", "") end
        local key = ns.KeyFromName(name)
        if not key then ns.Print("\"" .. name .. "\" isn't a player name.") return false end
        return ns.SetWanted(key, name, copper, noteText, nil, tonumber(kills)) ~= false
    end, "Bounty on target", function()
        local key, full
        if UnitExists("target") and UnitIsPlayer("target") then key, full = ns.PlayerKey("target") end
        if not key then ns.Print("Target a player first.") return end
        ns.EnemyRecord(key, full)
        ns.ShowBounty(key, full)
    end)
    note("Type it as |cffffd100Bob: 5g x3 ninja|r for 5g a kill, up to three kills. A kill by you or your group "
        .. "claims it, and everyone hears who did. Pay at a mailbox with the button WatchX puts there. "
        .. "You can't claim your own bounty.")
    y = y - 30
    do
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Wanted list", "Every bounty, how much it is and who posted it", 120)
        local wantedList = Button(o, "Wanted list...", 120, 26, function() ns.ShowHistory("wanted") end)
        wantedList:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        y = y - rowH
    end

    -- ===== Avoid list: a mark on the same players (and the same notes) as KOS – any player, not just enemies
    NewSub("avoid", "WatchXAvoidOptions", "Avoid & Good", "Players you'd rather not group with, and ones you'd gladly play with again")
    heading("AVOID LIST")
    check("Warn when they invite you or are in your group", "A warning on screen and in chat, with a sound",
        function() return db().avoidGroup ~= false end, function(v) db().avoidGroup = v end)
    check("Mark their chat lines", "A red [Avoid] before their lines in say, yell, whispers, channels, group and guild",
        function() return db().avoidChat ~= false end, function(v) db().avoidChat = v end)
    y = y - 4
    addRow("Avoid player", "Name: note (Bob: ninja looter)", function(t)
        local name, noteText = t:match("^([^:]+):%s*(.*)$")
        if not ns.SetAvoid(name or t, true, noteText) then ns.Print("\"" .. (name or t) .. "\" isn't a player name.") return false end
        if ns.RefreshAvoidCount then ns.RefreshAvoidCount() end
    end, "Add target", function()
        local key, full
        if UnitExists("target") and UnitIsPlayer("target") then key, full = ns.PlayerKey("target") end
        if not key then ns.Print("Target a player first.") return end
        ns.EnemyRecord(key, full)
        ns.SetAvoid(key, true)
        StaticPopup_Show("WATCHX_NOTE", full, nil, key)   -- type the note right away
        if ns.RefreshAvoidCount then ns.RefreshAvoidCount() end
    end)
    -- the list in the Enemies window; how many are on it, under its name
    local right, nm, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Avoid list",
        "Nobody yet. Right-click a player's frame or their name in chat and pick Avoid, or add one above.", 120)
    local avoidList = Button(o, "Avoid list...", 120, 26, function() ns.ShowHistory("avoid") end)
    avoidList:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
    local avoidCount = nm.hint
    ns.RefreshAvoidCount = function()
        local n = 0
        for _, r in pairs(db().enemies) do if r.avoid then n = n + 1 end end
        avoidCount:SetText(n == 0 and "Nobody yet. Right-click a player's frame or their name in chat and pick Avoid, or add one above."
            or (n .. (n == 1 and " player" or " players") .. " on your avoid list. Their notes are the same as in the Enemies window."))
    end
    y = y - rowH
    -- Good to play with: the other way round – who you'd gladly group with again (one list or the other)
    heading("GOOD TO PLAY WITH")
    check("Mark their chat lines", "A green [Good] before their chat lines, so you spot them asking for a group",
        function() return db().goodChat ~= false end, function(v) db().goodChat = v end)
    y = y - 4
    addRow("Good player", "Name: note (Kari: great healer)", function(t)
        local name, noteText = t:match("^([^:]+):%s*(.*)$")
        if not ns.SetGood(name or t, true, noteText) then ns.Print("\"" .. (name or t) .. "\" isn't a player name.") return false end
        if ns.RefreshGoodCount then ns.RefreshGoodCount() end
    end, "Add target", function()
        local key, full
        if UnitExists("target") and UnitIsPlayer("target") then key, full = ns.PlayerKey("target") end
        if not key then ns.Print("Target a player first.") return end
        ns.EnemyRecord(key, full)
        ns.SetGood(key, true)
        StaticPopup_Show("WATCHX_NOTE", full, nil, key)   -- why: a note right away
        if ns.RefreshGoodCount then ns.RefreshGoodCount() end
    end)
    right, nm, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Good list",
        "Nobody yet. Right-click a player's frame or their name in chat and pick Good, or add one above.", 120)
    local goodList = Button(o, "Good list...", 120, 26, function() ns.ShowHistory("good") end)
    goodList:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
    local goodCount = nm.hint
    ns.RefreshGoodCount = function()
        local n = 0
        for _, r in pairs(db().enemies) do if r.good then n = n + 1 end end
        goodCount:SetText(n == 0 and "Nobody yet. Right-click a player's frame or their name in chat and pick Good, or add one above."
            or (n .. (n == 1 and " player" or " players") .. " on your good list. Invite or whisper them from the Good tab in the Enemies window."))
    end
    y = y - rowH

    -- ===== Battlegrounds: the invite (Queue.lua), call-outs and the flags (BG.lua), the resurrection timer (Rez.lua)
    NewSub("bg", "WatchXBGOptions", "Battlegrounds", "The invite, the enemy team, call-outs, the flags, who wins and the spirit healer's waves")
    heading("THE QUEUE")
    check("Invite timer", "How long you have left to enter, right under the battleground's invite",
        function() return db().bgInvite ~= false end, function(v) db().bgInvite = v; if ns.Queue then ns.Queue.Check() end end)
    check("Time left in the queue", "About how long is left, from earlier queues. Shift-click tells your party",
        function() return db().bgWait ~= false end, function(v) db().bgWait = v; if ns.Queue then ns.Queue.PaintWait() end end)
    check("Tell your party when you queue", "About how long it will take, a moment after you join",
        function() return db().bgJoinParty == true end, function(v) db().bgJoinParty = v end)
    check("Tell your party the time left", "At 20, 15, 10, 5 and 1 minutes left. On your own it's only in your chat",
        function() return db().bgWaitParty == true end, function(v) db().bgWaitParty = v end)
    check("Tell your party when it pops", "How long the queue took and what was expected. Off, only you see it",
        function() return db().bgPopParty == true end, function(v) db().bgPopParty = v end)
    check("Check the pop with your guild", "Shows under the invite who in your guild popped with you",
        function() return db().bgQueueSync ~= false end, function(v) db().bgQueueSync = v end)
    note("The game gives no number for a game. Groups that pop into the same game get their invite in the same second, "
        .. "so WatchX compares that with guildmates who run it. /wx queue check says all the game tells about your queue.")
    y = y - 22
    heading("THE ENEMY TEAM")
    check("Enemy team list", "Everyone on their team with health, healers and how many of yours target them",
        function() return db().bgEnemies ~= false end, function(v) db().bgEnemies = v; if ns.BGE then ns.BGE.Refresh() end end)
    check("Under the PvP planner bar", "With the Enemies list hidden in battlegrounds, the enemy team hangs under the planner bar, or under the list's title bar if you keep it",
        function() return db().bgEnemiesOnBar == true end, function(v) if ns.BGE then ns.BGE.SetOnBar(v) else db().bgEnemiesOnBar = v end end)
    check("Small grid in Alterac Valley", "A square in class colour for each enemy, under the planner bar",
        function() return db().bgEnemyGrid ~= false end, function(v) db().bgEnemyGrid = v; if ns.BGE then ns.BGE.GridRefresh() end end)
    check("Alterac Valley towers and bosses", "Its towers and bunkers with the time till they burn, and its bosses' health",
        function() return db().bgAvStatus ~= false end, function(v) db().bgAvStatus = v; if ns.AV then ns.AV.Refresh() end end)
    check("Enemy team list in Alterac Valley", "The whole list there too, all 40 of them",
        function() return db().bgEnemiesBig == true end, function(v) db().bgEnemiesBig = v; if ns.BGE then ns.BGE.Refresh() end end)
    check("Class colours on the scoreboard", "Each name on the game's scoreboard in its class colour, your own row in gold",
        function() return db().bgScoreColors ~= false end, function(v) db().bgScoreColors = v; if ns.BGE then ns.BGE.PaintBoard() end end)
    note("Click a name in the list to target them, in a fight too. Health shows while anyone in your team can see them.")
    y = y - 22
    heading("CALL-OUTS")
    check("Arathi Basin call-outs", "A row for each base with 1, 2-3, BIG and SAFE, coloured by how bad it is",
        function() return db().bgAbCalls ~= false end, function(v) db().bgAbCalls = v; if ns.BG then ns.BG.Refresh() end end)
    check("Warsong Gulch call-outs", "Where the enemy flag carrier is on either side, with pick up and cap",
        function() return db().bgWsgCalls ~= false end, function(v) db().bgWsgCalls = v; if ns.BG then ns.BG.Refresh() end end)
    do   -- Warsong Gulch's Tactic button: what it says (your own words, or WatchX's)
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "    Tactic button's words", "What the Tactic button tells your team in Warsong Gulch", 300 + 6 + 80)
        local eb = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
        eb:SetSize(292, 20)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(ns.BG and ns.BG.TACTIC_MAX or 200)
        eb:SetFontObject("ChatFontNormal")
        local function load() eb:SetText(ns.BG and ns.BG.Tactic() or ""); eb:SetCursorPosition(0) end
        local function save() if ns.BG then ns.BG.SetTactic(eb:GetText()) end; load() end
        eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        eb:SetScript("OnEditFocusLost", save)
        eb:SetScript("OnEscapePressed", function(self) load(); self:ClearFocus() end)
        local def = Button(o, "Default", 80, 26, function() if ns.BG then ns.BG.SetTactic(nil) end; load() end)
        def:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        eb:SetPoint("TOPRIGHT", def, "TOPLEFT", -8, -3)
        o:HookScript("OnShow", load)
        load()
        ns.tacticBox = eb
        y = y - rowH
    end
    check("Darkspear Islands call-outs", "A row for each base and one for the flag in the middle",
        function() return db().bgDiCalls ~= false end, function(v) db().bgDiCalls = v; if ns.BG then ns.BG.Refresh() end end)
    check("Ping with the call-outs", "A warning ping on you with INC, and the flag carrier with a flag call",
        function() return db().bgPing ~= false end, function(v) db().bgPing = v; if ns.BG then ns.BG.Refresh() end end)
    note("Each one goes to battleground chat when you click it. The game lets addons send chat only on a click. "
        .. "Pings show on your team's screen and minimap, unless the leader allows pings from leaders only.")
    y = y - 22
    heading("THE FLAGS IN WARSONG GULCH")
    check("Who carries the flags", "Their names and health right after the game's flags. Click one to target them, in a fight too",
        function() return db().bgCarriers ~= false end, function(v) db().bgCarriers = v; if ns.BG then ns.BG.Refresh() end end)
    heading("WHO WINS")
    check("Win timer", "In Arathi Basin, who wins and when at the pace the points come in now",
        function() return db().bgWinTimer ~= false end, function(v) db().bgWinTimer = v; if ns.BG then ns.BG.Refresh() end end)
    do   -- the times it lights up to tell your team (a shift-click sends it)
        local right, _, rowH, cy = ns.CtrlRow(o, L - 4, y + 2, "Tell your team at", "It lights up and a shift-click sends who wins and when", 200)
        local b = FlatButton(o, "", 200, 26)
        b:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        local function get() return db().bgWinCall or "10_5" end
        ns.PickButton(b, "Tell your team at", { { "off", "Only when I click" }, { "10_5", "10 and 5 minutes left" },
            { "10_5_2_1", "10, 5, 2 and 1 minute left" }, { "every5", "Every 5 minutes" } }, get, function(v) db().bgWinCall = v end)
        b.get = get
        function b:SetChecked() self.Paint() end
        checks[#checks + 1] = b
        y = y - rowH
    end
    note("Shift-click the win timer any time to tell your team in battleground chat. In a fight it sends the line from just before it.")
    y = y - 22
    heading("THE SPIRIT HEALER")
    check("Resurrection timer", "The seconds to your next wave, and in red the enemies' once WatchX has seen it",
        function() return db().rezTimer ~= false end, function(v) db().rezTimer = v; if ns.Rez then ns.Rez.Check() end end)
    heading("THE GAME'S HONOR BAR")
    check("Hide it in battlegrounds", "Forever has no honor levels, so it only shows Honor 0 / 5500 there",
        function() return db().bgHideHonor ~= false end, function(v) db().bgHideHonor = v; if ns.BG then ns.BG.HideHonor() end end)
    heading("ALL OF THEM")
    stepper("Background", "How solid the bars' background is, at 0% only the buttons and text show",
        function() return math.floor((ns.BGAlpha and ns.BGAlpha() or 1) * 100 + 0.5) .. "%" end,
        function(d)
            local a = math.floor(((ns.BGAlpha and ns.BGAlpha() or 1) + d * 0.1) * 10 + 0.5) / 10
            db().bgAlpha = math.max(0, math.min(1, a))
            if ns.BG then ns.BG.Alpha() end
        end)
    do
        local right, _, rowH2, cy = ns.CtrlRow(o, L - 4, y + 2, "Show them", "All of them for 30 seconds, here too. /wx bg does the same", 140)
        local b = Button(o, "Show example", 140, 26, function() if ns.BGTest then ns.BGTest() end; if ns.RezTest then ns.RezTest() end; if ns.QueueTest then ns.QueueTest() end end)
        b:SetPoint("TOPRIGHT", o, "TOPLEFT", right, cy)
        y = y - rowH2
    end
    Done()

    -- what every PvP page shows is read again when one opens (a profile switch may have changed it)
    function ns.RefreshPvPOptions()
        for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end
        for _, b in ipairs(P.soundBtns) do b.Paint() end
        for _, b in ipairs(P.combatSnd) do b.Paint() end
        if P.comboWhere then P.comboWhere() end
        if P.plateWhere then P.plateWhere(); P.plateUp(); P.plateSide() end
        P.max(); P.keep(); P.size(); P.buffChoice()
        for _, f in ipairs(P.steps or {}) do f() end
        RefreshKOS()
        ns.RefreshAvoidCount()
        ns.RefreshGoodCount()
    end
end

-- (the old WatchX panel is gone: its things are in the settings window) – key: the page to open
-- key: that page – none: where you were (the gear, /wx, the minimap button)
function ns.ToggleSettings(key)
    key = key or (ns.LastSettingsPage and ns.LastSettingsPage()) or "main"
    if ns.SettingsShown and ns.SettingsShown() == key then ns.CloseWindow() return end
    ns.OpenWindow(key)
end
function ns.TogglePanel() ns.ToggleSettings("alerts") end   -- (the mini bar's click)

-- ---------------------------------------------------------------- mini bar
-- One line per watched mob (and enemy players), stacked. "Only on alerts" hides the quiet lines, and
-- the whole bar when nothing is going on – the big target bar still pops up in the same spot.
-- The bar is never really hidden (only see-through), so its spot is always known for the other bars.

local LINE_H, MINI_MAX = 18, 8
local targetBtn, targetName, targetDismissed = nil, nil, {}
local moving = false
-- Unlocked: a faint gold over what's under the mouse, so you see what you're about to drag. ok(frame): only when
-- it can be dragged right now (e.g. not while it hangs under another bar). Gone again when the bars are locked.
local moveHovers = {}
-- (hooked when the bars are first unlocked – by then each frame has its own OnEnter, which a hook must come after)
local function HookHover(e)
    if e.hooked then return end
    e.hooked = true
    local f, t, ok = e.f, e.t, e.ok
    f:HookScript("OnEnter", function(self)
        if not (moving and (not ok or ok(self))) then return end
        t:Show()
        -- unlocked: how to move / size it (its label only names it)
        local hint = self.moveHint or ""
        if self.moveName and (hint ~= "" or not ns.LabelsOn()) then   -- (names off: the tooltip names it)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self.moveName)
            for part in (hint .. " · "):gmatch("(.-)%s+·%s+") do
                if part ~= "" then GameTooltip:AddLine(part, 0.9, 0.9, 0.9, true) end
            end
            GameTooltip:Show()
        end
    end)
    f:HookScript("OnLeave", function(self) t:Hide(); if GameTooltip:GetOwner() == self and self.moveName then GameTooltip:Hide() end end)
    f:HookScript("OnHide", function() t:Hide() end)
end
function ns.MoveHover(f, ok)
    if not f or f.moveHover then return end
    local t = f:CreateTexture(nil, "OVERLAY", nil, 7)
    t:SetAllPoints(f)
    t:SetColorTexture(ns.Tone(1, 0.82, 0.25, 0.16))
    t:Hide()
    f.moveHover = t
    local e = { f = f, t = t, ok = ok }
    moveHovers[#moveHovers + 1] = e
    if moving and C_Timer then C_Timer.After(0, function() HookHover(e) end) end   -- (made while unlocked)
end
function ns.MoveHoversOn() for _, e in ipairs(moveHovers) do HookHover(e) end end
function ns.MoveHoversOff() for _, e in ipairs(moveHovers) do e.t:Hide() end end
local function TargetShown() return targetBtn and targetBtn:IsShown() end
-- The big alert pops up in the mini bar's spot (the bar steps aside), or in a spot of its own.
local function OwnSpot() return db().alertSame == false end
local alertSpot   -- the stand-in shown while moving the alert's own spot
-- Sizes: while unlocked, drag a bar's edges (right: width, bottom: size, corner: both) or scroll over
-- it. In the mini bar's spot the alert has the mini bar's size.
local function ClampScale(v) return math.floor(math.min(3, math.max(0.6, v or 1)) * 100 + 0.5) / 100 end
local function MiniScale() return ClampScale(db().miniScale) end
local function AlertScale() return OwnSpot() and ClampScale(db().alertScale) or MiniScale() end
local function AlertWidth()   -- its own spot: its own width (as the unlock preview shows it); else the mini bar's
    if OwnSpot() then return db().alertWidth or 0 end
    return db().miniWidth or 0
end
local function Pct(sc) return math.floor(sc * 100 + 0.5) .. "%" end
-- The mini bar's centre x, top and bottom in UIParent units (it may be scaled).
local function MiniRect()
    if not mini then return end
    local x, top, bottom = mini:GetCenter(), mini:GetTop(), mini:GetBottom()
    if not (x and top) then return end
    local sc = mini:GetScale() or 1
    return x * sc, top * sc, (bottom or (top - MINI_H)) * sc
end
-- A new size, keeping the top centre where it is.
local function SetScaleKeepTop(f, new)
    local old = f:GetScale() or 1
    local x, top = f:GetCenter(), f:GetTop()
    f:SetScale(new)
    if x and top then
        f:ClearAllPoints()
        f:SetPoint("TOP", UIParent, "BOTTOMLEFT", x * old / new, top * old / new)
    end
end
-- One wheel step: 10 % bigger or smaller.
local function Rescale(f, key, delta)
    local new = ClampScale((f:GetScale() or 1) + (delta > 0 and 0.1 or -0.1))
    db()[key] = new
    SetScaleKeepTop(f, new)
    return new
end

local function CursorUI()
    local x, y = GetCursorPosition()
    local es = UIParent:GetEffectiveScale() or 1
    return x / es, y / es
end

-- Grab handles on the right edge, the bottom edge and the corner. apply(f, state, cx, cy) runs while
-- the mouse is held; finish(f) when it's let go.
local GRIP = 7
local function AddGrips(f, apply, finish)
    f.grips = {}
    for _, mode in ipairs({ "R", "B", "BR" }) do
        local g = CreateFrame("Frame", nil, f)
        g:SetFrameLevel((f:GetFrameLevel() or 1) + 10)
        local t = g:CreateTexture(nil, "OVERLAY")
        if mode == "R" then
            t:SetPoint("TOPRIGHT", g, "TOPRIGHT", -1, -3); t:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", -1, 0)
            t:SetWidth(2)
        elseif mode == "B" then
            t:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 3, 1); t:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", 0, 1)
            t:SetHeight(2)
        else
            t:SetAllPoints()
        end
        if mode == "R" then
            g:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0)
            g:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, GRIP * 2)
            g:SetWidth(GRIP)
        elseif mode == "B" then
            g:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 0)
            g:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -GRIP * 2, 0)
            g:SetHeight(GRIP)
        else
            g:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
            g:SetSize(GRIP * 2, GRIP * 2)
        end
        if mode == "BR" then
            t:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        else
            t:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
        end
        t:SetAlpha(mode == "BR" and 0.9 or 0.7)
        g:EnableMouse(true)
        g:SetScript("OnEnter", function() t:SetAlpha(1) end)
        g:SetScript("OnLeave", function() if not f.sizing then t:SetAlpha(mode == "BR" and 0.9 or 0.7) end end)
        g:SetScript("OnMouseDown", function(_, button)
            if button ~= "LeftButton" then return end
            local sc = f:GetScale() or 1
            local left, top = f:GetLeft(), f:GetTop()
            if not (left and top) then return end
            local _, cy = CursorUI()
            f.sizing = { mode = mode, left = left * sc, top = top * sc, scale = sc, y = cy }
            g:SetScript("OnUpdate", function() if f.sizing then apply(f, f.sizing, CursorUI()) end end)
        end)
        g:SetScript("OnMouseUp", function()
            g:SetScript("OnUpdate", nil)
            if not f.sizing then return end
            f.sizing = nil
            t:SetAlpha(mode == "BR" and 0.9 or 0.7)
            finish(f)
        end)
        g:Hide()
        f.grips[#f.grips + 1] = g
    end
end
local function ShowGrips(f, show)
    for _, g in ipairs(f and f.grips or {}) do
        -- (put away mid-drag – locked, the bar gone: the drag ends here, kept as it was, not when they show again)
        if not show and f.sizing and g:GetScript("OnMouseUp") then g:GetScript("OnMouseUp")(g) end
        if not show then g:SetScript("OnUpdate", nil) end
        g:SetShown(show)
    end
end

-- While sizing: the right edge and the corner set the width (the text stays as it is); the bottom edge the
-- text size, gently (150 px of dragging = 100 %), so a small slip doesn't shrink it. The top-left corner stays put.
local function SizeTo(f, st, cx, cy, naturalH, scaleKey, widthKey)
    local sc = f:GetScale() or 1
    if st.mode == "B" then sc = ClampScale((st.scale or sc) + ((st.y or cy) - cy) / 150) end
    db()[scaleKey] = sc
    if st.mode ~= "B" then db()[widthKey] = math.max(120, math.floor((cx - st.left) / sc + 0.5)) end
    f:SetScale(sc)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", st.left / sc, st.top / sc)
end

-- A small label above a bar while unlocked (not part of the bar, so it doesn't grow with it).
-- The names are off unless you switch them on (Names on the Lock bar at the top): hover a bar for its name anyway.
ns.moveLabels = ns.moveLabels or {}
function ns.LabelsOn() return db() and db().moveLabels == true end
function ns.PaintLabels()
    local a = ns.LabelsOn() and 1 or 0
    for _, l in ipairs(ns.moveLabels) do l:SetAlpha(a) end
end
local function MakeLabel(name)
    local l = CreateFrame("Frame", name, UIParent)
    ns.moveLabels[#ns.moveLabels + 1] = l
    l:SetAlpha(ns.LabelsOn() and 1 or 0)
    l:SetFrameStrata("HIGH")   -- (under the settings window: it's raised above the HIGH frames)
    l:SetHeight(18)
    ns.Panel(l, 4, ns.C.win, false, 0.85)
    l.text = l:CreateFontString(nil, "OVERLAY")
    l.text:SetFontObject(ns.FontObj("GameFontNormalSmall"))
    l.text.wxFont = true
    l.text:SetPoint("TOPLEFT", l, "TOPLEFT", 6, -3)
    l.text:SetJustifyH("LEFT")
    l.text:SetWordWrap(true)
    l.text:SetSpacing(2)
    -- just its name (and its size, while it's being sized) on one line: the how-to is in the tooltip when you
    -- hover the bar ("drag to move · right edge: width …"), not written over the screen
    l.Set = function(self, anchor, text)
        local name = text:match("^(.-|r)") or text
        local rest = text:sub(#name + 1)
        local size = rest:match("%((%d+%%)%)")
        anchor.moveName = name
        anchor.moveHint = rest:gsub("%s*%(%d+%%%)", ""):gsub("^%s*·%s*", ""):gsub("^%s+", "")
        self.text:SetWidth(2000)
        -- (a name given in the old gold: in the look's accent)
        self.text:SetText((name:gsub("|cffffd100", ns.AccentCode())) .. (size and ("  |cffa0a0a0" .. size .. "|r") or ""))
        local w = self.text:GetStringWidth() + 2
        self.text:SetWidth(w)
        self:SetWidth(w + 12)
        self:SetHeight((self.text:GetStringHeight() or 12) + 6)
        self:ClearAllPoints()
        self:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 3)
        self:Show()
    end
    l:Hide()
    return l
end
local miniLabel, alertLabel

local function MiniLines(all)
    local d = db()
    local quiet = d.miniQuiet and not all
    local lines = {}
    local function add(name, state, news)
        if news or not quiet then lines[#lines + 1] = { name, state or "" } end
    end
    local afkLeft = d.afkWarn and ns.AfkStatus and ns.AfkStatus()
    if afkLeft and afkLeft < 10 * 60 then
        add(ns.AccentCode() .. "AFK|r", "logout in ~" .. ns.Fmt(math.max(afkLeft, 0)) .. "  |cffa0a0a0– move!|r", true)
    end
    if GetCVar("nameplateShowEnemies") ~= "1" and ns.NeedsEnemyPlates() then
        add("|cffff6060Nameplates OFF|r", "|cffa0a0a0press V|r", true)
    end
    if ns.FriendPlatesMissing() then
        add("|cffff6060Friendly nameplates OFF|r", "|cffa0a0a0Shift+V|r", true)
    end
    local scanOff = d.scanOn == false   -- the rare scan off: no rares on the bar (none is looked for), no hint
    for _, mob in ipairs(scanOff and {} or ns.GetMobList()) do
        if mob.enabled then
            local state, short, _, left = ns.GetMobStatus(mob.name)
            if state == "up" then
                add(mob.name, ns.IsPlayerEntry(mob.name) and "|cff66ccffFOUND|r" or short, true)
            elseif left then
                add(mob.name, left > 0 and ("|cffa0a0a0respawn ~|r" .. ns.Fmt(left)) or (ns.AccentCode() .. "due|r"))
            else
                add(mob.name, short)
            end
        end
    end
    if d.enemyPlayers then
        local last = ns.lastEnemy
        if last and time() - last.at < 30 then
            add("|cffff4040ENEMY|r  " .. last.name, "", true)
        else
            add("Enemy players", "|cff808080watching|r")
        end
    end
    if d.friendlyPlayers then
        local last = ns.lastFriend
        if last and time() - last.at < 30 then
            add("|cff66ccffFRIEND|r  " .. last.name, "", true)
        else
            add("Friendly players", "|cff808080watching|r")
        end
    end
    -- nothing watched: a hint to pick something, or (auto-hide) nothing at all. The rare scan off: nothing, unlocked
    -- too (no "Rare scan off" to place it by – the Enemies list under it moves it, dragged)
    if #lines == 0 and scanOff then
        -- (nothing)
    elseif #lines == 0 and not quiet and (all or not d.hideIdle) then
        add("|cff808080Nothing watched – click to pick|r")
    end
    if #lines > MINI_MAX then
        local more = #lines - MINI_MAX + 1
        for i = #lines, MINI_MAX, -1 do lines[i] = nil end
        lines[MINI_MAX] = { "|cff808080+" .. more .. " more – click for the list|r", "" }
    end
    return lines
end

local RefreshMini
local function BuildMini()
    local m = CreateFrame("Button", "WatchXMini", UIParent)
    m:SetFrameStrata("MEDIUM")
    m:SetClampedToScreen(true)
    m:SetMovable(true)
    m:SetHeight(MINI_H)
    m:RegisterForDrag("LeftButton")
    m:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    m:SetScale(MiniScale())
    LoadPoint(m, "miniPoint", { "TOP", "TOP", 0, -120 })
    m:SetScript("OnMouseWheel", function(self, delta)
        if not moving or InCombatLockdown() then return end
        Rescale(self, "miniScale", delta)
        SavePoint(self, "miniPoint")
        RefreshMini()
        ns.UpdateChatLogPrompt()
    end)
    Flat(m, 0.85)
    local lit = m:CreateTexture(nil, "HIGHLIGHT")
    lit:SetPoint("TOPLEFT", 3, -3); lit:SetPoint("BOTTOMRIGHT", -3, 3)
    lit:SetColorTexture(1, 1, 1, 0.06)
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(20, 20)
    m.icon:SetPoint("TOPLEFT", m, "TOPLEFT", 5, -3)
    m.icon:SetTexture(ns.Logo())
    m.rows = {}
    for i = 1, MINI_MAX do
        local name = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        name:SetPoint("TOPLEFT", m, "TOPLEFT", 31, -4 - (i - 1) * LINE_H)
        name:SetHeight(LINE_H)
        name:SetJustifyH("LEFT")
        name:SetWordWrap(false)
        local state = m:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        state:SetHeight(LINE_H)
        state:SetJustifyH("RIGHT")
        state:SetWordWrap(false)
        m.rows[i] = { name = name, state = state }
    end
    m.text = m.rows[1].name
    m.count = 0
    m.naturalH = MINI_H
    AddGrips(m, function(self, st, cx, cy)
        if InCombatLockdown() then return end
        SizeTo(self, st, cx, cy, self.naturalH, "miniScale", "miniWidth")
        RefreshMini()
    end, function(self)
        if InCombatLockdown() then return end
        SavePoint(self, "miniPoint")
        ns.UpdateTargetButton()
        ns.UpdateChatLogPrompt()
    end)
    -- only a drag that really started moves and saves it (never a stray drag while locked, never in combat)
    ns.MoveHover(m)
    m:SetScript("OnDragStart", function(self)
        if moving and not InCombatLockdown() then self.dragging = true; self:StartMoving() end
    end)
    m:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        SavePoint(self, "miniPoint")
        ns.UpdateTargetButton()
        ns.UpdateChatLogPrompt()
    end)
    m:SetScript("OnClick", function(_, button)
        if moving then   -- unlocked: drag it; a click: its settings; right-click: its menu (Normal size, Settings…)
            if InCombatLockdown() then return end
            if button == "RightButton" and ns.MoveMenu then ns.MoveMenu(mini)
            elseif button == "LeftButton" and ns.MoveSettings then ns.MoveSettings(mini) end
            return
        end
        if button == "RightButton" then
            if IsShiftKeyDown() then ns.SetMiniShown(false) else ns.OpenSettingsLast() end
        else
            ns.TogglePanel()
        end
    end)
    m:SetScript("OnEnter", function(self)
        if moving then return end
        Tip(self, "WatchX", "|cffffd100Click:|r Alerts & scan", "|cffffd100Right-click:|r Settings",
            "|cffffd100Shift-right-click:|r Hide the mini bar", "Move it with Unlock bars at the top of the settings")
    end)
    m:SetScript("OnLeave", GameTooltip_Hide)
    return m
end

-- With the Nearby list hanging under it, the mini bar counts as protected (a secure frame is anchored to
-- it): in combat it can't be resized, shown or get the mouse – only its text and alpha change then.
local function MiniFrozen()
    return InCombatLockdown() and ((mini.IsProtected and mini:IsProtected()) or mini.holdsSecure) and true or false
end

-- See-through (not hidden) when it has nothing to show, is switched off, or the big target bar is there.
local function ApplyMini()
    if not mini then return end
    local vis = (moving and mini.count > 0) or (db().show and mini.count > 0 and (OwnSpot() or not TargetShown()))
    mini.visible = vis and true or false
    mini:SetAlpha(vis and 1 or 0)
    if MiniFrozen() then return end
    if not mini:IsShown() then mini:Show() end
    mini:EnableMouse(vis and true or false)
end

function RefreshMini()
    local lines = MiniLines(moving)   -- unlocked: everything it can show, so the size is easy to judge
    -- the very same as last time (most seconds): only its visibility may have changed
    local parts = { tostring(moving), tostring(mini:GetScale()), tostring(db().miniWidth),
        tostring(ns.NearbyAttachWidth and ns.NearbyAttachWidth() or 0), tostring(MiniFrozen()) }
    for i, l in ipairs(lines) do parts[#parts + 1] = l[1] .. "\1" .. l[2] end
    local sig = table.concat(parts, "\2")
    if sig == mini.sig then
        ApplyMini()
        -- the mini bar shown/hidden or the red bar up/down: the stack under it moves
        local k = ns.StackKey and ns.StackKey()
        if k ~= mini.stackKey then mini.stackKey = k; if ns.AttachNearby then ns.AttachNearby() end end
        return
    end
    mini.sig = sig
    local nameW, stateW = 0, 0
    for i, row in ipairs(mini.rows) do
        local l = lines[i]
        if l then
            row.name:SetText(l[1]); row.state:SetText(l[2])
            row.name:Show(); row.state:Show()
            nameW = math.max(nameW, row.name:GetStringWidth())
            if l[2] ~= "" then stateW = math.max(stateW, row.state:GetStringWidth()) end
        else
            row.name:SetText(""); row.state:SetText("")
            row.name:Hide(); row.state:Hide()
        end
    end
    for i, row in ipairs(mini.rows) do
        row.state:ClearAllPoints()
        row.state:SetPoint("TOPRIGHT", mini, "TOPRIGHT", -12, -4 - (i - 1) * LINE_H)
    end
    mini.count = #lines
    mini.naturalH = math.max(MINI_H, 8 + #lines * LINE_H)
    if not MiniFrozen() then   -- in combat (when protected) the size waits; it's fixed right after
        -- the width you dragged it to wins (long text gets "..."); without one it fits the text and the Nearby list
        local w = db().miniWidth and math.max(120, db().miniWidth)
            or math.max(100, 31 + nameW + (stateW > 0 and (14 + stateW) or 0) + 12, ns.NearbyAttachWidth and ns.NearbyAttachWidth() or 0)
        mini:SetWidth(w)
        mini:SetHeight(mini.naturalH)
    end
    local roomW = (mini:GetWidth() or 200) - 31 - 12 - (stateW > 0 and (14 + stateW) or 0)
    for _, row in ipairs(mini.rows) do row.name:SetWidth(math.max(20, roomW)) end
    if moving then
        miniLabel = miniLabel or MakeLabel("WatchXMiniLabel")
        miniLabel:Set(mini, "|cffffd100Mini bar|r · drag to move · right edge: width · bottom edge: text size (" .. Pct(mini:GetScale() or 1)
            .. ") · click: settings · right-click: normal size, hide · Lock: top of the screen")
    elseif miniLabel then
        miniLabel:Hide()
    end
    ApplyMini()
    mini.stackKey = ns.StackKey and ns.StackKey()
    if ns.AttachNearby then ns.AttachNearby() end
end

function ns.SetMiniShown(show)
    db().show = show and true or false
    if not show then ns.Print("The mini bar is hidden. Type /wx mini or tick Mini bar in Settings > Alerts & scan to show it again.") end
    ns.RefreshUI()
    ns.UpdateChatLogPrompt()
end

-- Where the alert goes when it has its own spot (UIParent coordinates: centre x, top). Kept with the screen's size
-- then: on another size (a laptop) it moves by its nearest part of the screen, like the other frames (ns.ScreenPoint).
local function AlertSpot()
    local p = db().alertPoint
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    if type(p) == "table" and p.x and p.top then
        if not (p.w and p.h) then p.w, p.h = W, H end   -- (one from before: this screen's)
        local x, top, cy = p.x, p.top, p.top - TARGET_H / 2
        x = x + (x > p.w * 2 / 3 and W - p.w or x >= p.w / 3 and (W - p.w) / 2 or 0)
        top = top + (cy > p.h * 2 / 3 and H - p.h or cy >= p.h / 3 and (H - p.h) / 2 or 0)
        return math.min(math.max(x, 120), W - 120), math.min(math.max(top, TARGET_H), H)
    end
    return W / 2, H * 0.72
end

local function BuildAlertSpot()
    local f = CreateFrame("Button", "WatchXAlertSpot", UIParent)
    f:SetSize(240, TARGET_H)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:RegisterForClicks("RightButtonUp")
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 3, -3); bg:SetPoint("BOTTOMRIGHT", -3, 3)
    bg:SetColorTexture(0.50, 0.06, 0.06, 0.95)
    RedEdge(f)
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetSize(28, 28)
    icon:SetPoint("LEFT", f, "LEFT", 9, 0)
    icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.text:SetPoint("TOPLEFT", f, "TOPLEFT", 46, -5)
    f.text:SetJustifyH("LEFT")
    f.text:SetWordWrap(false)
    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("TOPLEFT", f.text, "BOTTOMLEFT", 0, -2)
    hint:SetTextColor(1, 0.75, 0.75)
    hint:SetText("Click: target + skull")
    -- looks like the real thing, with the first watched name
    local function Place(self)
        local sample
        for _, mob in ipairs(ns.GetMobList()) do if mob.enabled then sample = mob.name; break end end
        self.text:SetText("|cffffd100UP|r  " .. (sample or "Example mob"))
        local sc = AlertScale()
        local x, top = AlertSpot()
        self:SetScale(sc)
        self:SetWidth(math.max(220, self.text:GetStringWidth() + 64, db().alertWidth or 0))
        self:ClearAllPoints()
        self:SetPoint("TOP", UIParent, "BOTTOMLEFT", x / sc, top / sc)
        alertLabel = alertLabel or MakeLabel("WatchXAlertLabel")
        alertLabel:Set(self, "|cffff6060Alert|r · drag to move · right edge: width · bottom edge: text size (" .. Pct(sc)
            .. ") · click: settings · right-click: normal size")
    end
    f.Place = Place
    local function Remember(self)
        local x, top, sc = self:GetCenter(), self:GetTop(), self:GetScale() or 1
        if x and top then db().alertPoint = { x = x * sc, top = top * sc, w = UIParent:GetWidth(), h = UIParent:GetHeight() } end
    end
    ns.MoveHover(f)
    f:SetScript("OnDragStart", function(self) self.dragging = true; self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        Remember(self)
        Place(self)
    end)
    f:SetScript("OnMouseWheel", function(self, delta)
        Rescale(self, "alertScale", delta)
        Remember(self)
        Place(self)
    end)
    function ns.AlertNormalSize()   -- (its menu, unlocked: Normal size)
        db().alertScale, db().alertWidth = nil, nil
        SetScaleKeepTop(f, 1)
        Remember(f)
        Place(f)
    end
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    f:SetScript("OnClick", function(self, button)   -- click: its settings; right-click: its menu (Normal size …)
        if InCombatLockdown() then return end
        if button == "RightButton" then ns.MoveMenu(self) else ns.MoveSettings(self) end
    end)
    AddGrips(f, function(self, st, cx, cy)
        SizeTo(self, st, cx, cy, TARGET_H, "alertScale", "alertWidth")
        self:SetWidth(math.max(220, self.text:GetStringWidth() + 64, db().alertWidth or 0))
        Remember(self)
        alertLabel:Set(self, "|cffff6060Alert|r · drag to move · right edge: width · bottom edge: text size (" .. Pct(self:GetScale() or 1)
            .. ") · click: settings · right-click: normal size")
    end, function(self) Place(self) end)
    f:Hide()
    return f
end

-- Unlocked: the mini bar and the alert (when it has its own spot) show themselves and can be dragged,
-- until Lock. Always locked after a login or reload.
-- While unlocked: a small bar at the top of the screen with a Lock button, above everything (the options
-- window included), so you can always lock again – wherever you unlocked from. It drags too, and stays where you
-- put it (out of "To the middle": it's not one of the bars).
local lockBar
local function LockBar()
    if lockBar then return lockBar end
    local f = CreateFrame("Frame", "WatchXLockBar", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetSize(430, 34)
    local pt = db().lockBarPoint
    if pt then f:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -70) end
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self.dragging = true; self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        SavePoint(self, "lockBarPoint")
    end)
    f:SetScript("OnEnter", function(self) Tip(self, "WatchX unlocked", "Drag this bar to move it. It stays where you put it.") end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Flat(f)
    local text = f:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(ns.FontObj("GameFontHighlight"))   -- (in Inter now: its width is measured below)
    text.wxFont = true
    text:SetPoint("LEFT", f, "LEFT", 12, -1)
    text:SetText(ns.AccentCode() .. "WatchX unlocked.|r Drag the bars, click one for its settings, right-click to hide it")
    f.lock = Button(f, "Lock", 80, 22, function() ns.StopMove() end)
    f.lock:SetPoint("RIGHT", f, "RIGHT", -8, -1)
    -- the names over the bars: off unless you want them (hovering a bar shows its name and how to move it)
    f.names = Button(f, "Names", 90, 22, function(self)
        db().moveLabels = not ns.LabelsOn() or nil
        ns.PaintLabels()
        f.PaintNames()
        if self:IsMouseOver() and self:GetScript("OnEnter") then self:GetScript("OnEnter")(self) end
    end)
    f.names:SetPoint("RIGHT", f.lock, "LEFT", -6, 0)
    function f.PaintNames()
        SetButtonText(f.names, ns.LabelsOn() and "|cff40ff40Names: on|r" or "Names: off")
    end
    f.names:SetScript("OnEnter", function(self)
        Tip(self, "Names over the bars", "Show the name of each bar above it while they're unlocked.",
            "|cffaaaaaaOff: hover a bar to see its name and how to move it.|r",
            ns.LabelsOn() and "|cff40ff40On|r – click to hide them." or "|cffaaaaaaOff|r – click to show them.")
    end)
    f.names:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.PaintNames()
    -- a new resolution or UI scale left it all off to one side: back to the middle
    f.center = Button(f, "To the middle", 120, 22, function() ns.CenterLayout() end)
    f.center:SetPoint("RIGHT", f.names, "LEFT", -6, 0)
    f.center:SetScript("OnEnter", function(self)
        Tip(self, "To the middle", "Moves everything back to the middle of the screen. Handy after a new resolution or UI scale.",
            "|cffaaaaaaBars in a column down the middle go exactly to the middle. Bars off to the side keep their place beside them.|r")
    end)
    f.center:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- one group at a time: where many bars lie on top of each other, the one you want is easy to grab
    f.show = FlatButton(f, "", 170, 22)
    f.show:SetPoint("RIGHT", f.center, "LEFT", -6, 0)
    ns.PickButton(f.show, "Show while unlocked", function() return ns.MoveLayers() end, ns.MoveLayer, function(v) ns.SetMoveLayer(v) end)
    f.show:SetWidth(170)
    f.show:SetScript("OnEnter", function(self)
        Tip(self, "Show one group", "Only the bars of one part of WatchX stay bright and can be grabbed. The rest fade out.",
            "|cffaaaaaaHandy where many bars lie on top of each other. Lock shows them all again.|r")
    end)
    f.show:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- (wide enough for its words and the four buttons: the words in Inter run longer than in the game's font)
    f:SetWidth(math.max(940, math.ceil(tonumber(text:GetStringWidth()) or 0) + 12 + 492 + 14))
    f:Hide()
    lockBar = f
    return f
end

function ns.IsMoving() return moving end
-- keepWindow: from the settings window's own Unlock button (it stays open, its button says Lock)
function ns.StartMove(keepWindow)
    if not mini then return end
    if InCombatLockdown() then ns.Print("The bars can't be unlocked in a fight. Try again after it.") return end
    moving = true
    if ns.CloseWindow and not keepWindow then ns.CloseWindow() end   -- (the settings window would be in the way)
    if keepWindow and ns.WindowAside then ns.WindowAside(true) end   -- (from the settings: they shrink to their top line, faded)
    ns.MoveHoversOn()
    if ns.PaintLockButton then ns.PaintLockButton() end
    if C_Timer and ns.RaiseWindow then C_Timer.After(0, ns.RaiseWindow) end   -- (the window stays above what unlocking shows)
    if ns.ShowGrid then ns.ShowGrid(true) end
    mini:SetFrameStrata("HIGH")
    mini:EnableMouseWheel(true)
    ShowGrips(mini, true)
    RefreshMini()
    if OwnSpot() then
        alertSpot = alertSpot or BuildAlertSpot()
        alertSpot:Show()
        alertSpot:EnableMouseWheel(true)
        ShowGrips(alertSpot, true)
        alertSpot:Place()
        ns.Print("The bars are unlocked. Drag the mini bar and the red alert, pull their edges to resize them, then press Lock "
            .. "at the top of the screen (or type /wx lock).")
    else
        ns.Print("The bars are unlocked. Drag the mini bar and pull its edges to resize it. The alert pops up there too, at the same size. "
            .. "Then press Lock at the top of the screen (or type /wx lock).")
    end
    LockBar():Show()
    ns.UpdateTargetButton()
    if ns.NearbyMove then ns.NearbyMove(true) end
    if ns.LevelMove then ns.LevelMove(true) end
    if ns.EatingMove then ns.EatingMove(true) end
    if ns.FarmMove then ns.FarmMove(true) end
    if ns.RebuffMove then ns.RebuffMove(true) end
    if ns.CombatTextMove then ns.CombatTextMove(true) end
    if ns.SwingMove then ns.SwingMove(true) end
    if ns.CastMove then ns.CastMove(true) end
    if ns.CdPulseMove then ns.CdPulseMove(true) end
    if ns.EnemyCdsMove then ns.EnemyCdsMove(true) end
    if ns.GearMove then ns.GearMove(true) end
    if ns.FlowMove then ns.FlowMove(true) end
    if ns.RangeMove then ns.RangeMove(true) end
    if ns.ShieldMove then ns.ShieldMove(true) end
    if ns.SealMove then ns.SealMove(true) end
    if ns.LowHPMove then ns.LowHPMove(true) end
    if ns.ProcsMove then ns.ProcsMove(true) end
    if ns.PortsMove then ns.PortsMove(true) end
    if ns.SellMove then ns.SellMove(true) end
    if ns.KBMove then ns.KBMove(true) end
    if ns.PotionAlerts then ns.PotionAlerts.Move(true) end
    if ns.Grounding then ns.Grounding.Move(true) end
    if ns.RezMove then ns.RezMove(true) end
    if ns.QuestListMove then ns.QuestListMove(true) end
    if ns.BGEnemiesMove then ns.BGEnemiesMove(true) end
    if ns.BGEnemyGridMove then ns.BGEnemyGridMove(true) end
    if ns.AVMove then ns.AVMove(true) end
    if ns.BGMove then ns.BGMove(true) end
    if ns.DispelMove then ns.DispelMove(true) end
    if ns.PlanMove then ns.PlanMove(true) end
    if ns.ResMove then ns.ResMove(true) end
    if ns.WhispersMove then ns.WhispersMove(true) end
    if ns.HookMoveMenus then ns.HookMoveMenus() end   -- (right-click one: hide it, or its settings)
end

function ns.ToggleUnlock()
    if moving then ns.StopMove() else ns.StartMove() end
end

function ns.StopMove(why)
    if not moving then return end
    if ns.SetMoveLayer then ns.SetMoveLayer("all") end   -- (all of them back, before each sets its own look)
    moving = false
    if ns.WindowAside then ns.WindowAside(false) end
    ns.MoveHoversOff()
    if ns.PaintLockButton then ns.PaintLockButton() end
    for _, f in ipairs({ mini, alertSpot or false, ns.levelFrame or false, WatchXRebuff or false }) do   -- (the list and card: NearbyMove)
        if f and f.dragging then f.dragging = nil; f:StopMovingOrSizing() end   -- a drag still going (a fight starts)
    end
    if ns.ShowGrid then ns.ShowGrid(false) end
    mini:SetFrameStrata("MEDIUM")
    mini:EnableMouseWheel(false)   -- otherwise it eats camera zoom
    ShowGrips(mini, false)
    if miniLabel then miniLabel:Hide() end
    if alertLabel then alertLabel:Hide() end
    SavePoint(mini, "miniPoint")
    if alertSpot then alertSpot:Hide() end
    if lockBar then lockBar:Hide() end
    if ns.NearbyMove then ns.NearbyMove(false) end
    if ns.LevelMove then ns.LevelMove(false) end
    if ns.EatingMove then ns.EatingMove(false) end
    if ns.FarmMove then ns.FarmMove(false) end
    if ns.RebuffMove then ns.RebuffMove(false) end
    if ns.CombatTextMove then ns.CombatTextMove(false) end
    if ns.SwingMove then ns.SwingMove(false) end
    if ns.CastMove then ns.CastMove(false) end
    if ns.CdPulseMove then ns.CdPulseMove(false) end
    if ns.EnemyCdsMove then ns.EnemyCdsMove(false) end
    if ns.GearMove then ns.GearMove(false) end
    if ns.FlowMove then ns.FlowMove(false) end
    if ns.RangeMove then ns.RangeMove(false) end
    if ns.ShieldMove then ns.ShieldMove(false) end
    if ns.SealMove then ns.SealMove(false) end
    if ns.LowHPMove then ns.LowHPMove(false) end
    if ns.ProcsMove then ns.ProcsMove(false) end
    if ns.PortsMove then ns.PortsMove(false) end
    if ns.SellMove then ns.SellMove(false) end
    if ns.KBMove then ns.KBMove(false) end
    if ns.PotionAlerts then ns.PotionAlerts.Move(false) end
    if ns.Grounding then ns.Grounding.Move(false) end
    if ns.RezMove then ns.RezMove(false) end
    if ns.QuestListMove then ns.QuestListMove(false) end
    if ns.BGEnemiesMove then ns.BGEnemiesMove(false) end
    if ns.BGEnemyGridMove then ns.BGEnemyGridMove(false) end
    if ns.AVMove then ns.AVMove(false) end
    if ns.BGMove then ns.BGMove(false) end
    if ns.DispelMove then ns.DispelMove(false) end
    if ns.PlanMove then ns.PlanMove(false) end
    if ns.ResMove then ns.ResMove(false) end
    if ns.WhispersMove then ns.WhispersMove(false) end
    ns.Print(why or "The bars are locked.")
    ns.RefreshUI()
    ns.UpdateTargetButton()
    ns.UpdateChatLogPrompt()
end

-- ---------------------------------------------------------------- nearby enemies
-- A list of the enemy players around, newest first, each row in its class colour: bright while they
-- are near (seen in the last 30 s), dim for a few minutes after. Click a row to target that player.
-- Rows are secure buttons, so in combat they keep their player; newcomers get a free row and can be
-- clicked once combat ends. A stealth cast pops up a small warning.
local NB_ROWS, NB_ROW_H, NB_W = 20, 18, 270   -- rows made; how many show is a setting (nearbyMax)
local function NearbyMax() return math.max(3, math.min(NB_ROWS, tonumber(db().nearbyMax) or 10)) end
ns.NearbyMax, ns.NB_ROWS = NearbyMax, NB_ROWS
local nb, nbLabel, toast, toastLabel
local Attached
local function NearbyScale() return ClampScale(db().nearbyScale) end
local function NearbyWidth() return math.max(160, db().nearbyWidth or NB_W) end

function ClassColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.55, 0.55, 0.55
end
function ClassName(class)
    if not class then return "" end
    local n = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class]
    return n or (class:sub(1, 1) .. class:sub(2):lower())
end
ns.ClassColor, ns.ClassName = ClassColor, ClassName
local function Ago(sec)
    if sec < 60 then return sec .. "s" end
    return math.floor(sec / 60) .. "m"
end

-- History lines for a tooltip: KOS, kills, seen, note.
-- "Tarren Mill, Hillsbrad Foothills" -> "Tarren Mill" (for lists of places)
function ns.ShortPlace(z) return type(z) == "string" and (z:match("^([^,]+)") or z) or "?" end
local function AgoLong(sec)
    if sec < 3600 then return math.max(1, math.floor(sec / 60)) .. " min" end
    if sec < 86400 then return math.floor(sec / 3600) .. " h" end
    return math.floor(sec / 86400) .. " d"
end
ns.AgoLong = AgoLong
function ns.AddEnemyHistoryLines(key)
    local r = ns.db.enemies[key]
    if not r then return end
    local e = ns.nearby[key]
    local kos, why = ns.IsKOS(key, e and e.first, r.guild)
    if kos then GameTooltip:AddLine(why == "guild" and "KOS (guild)" or ("KOS – kill on sight"
        .. (r.kosFrom and (" (from " .. r.kosFrom:gsub("%-", " ") .. ")") or "")), 1, 0.25, 0.25) end
    GameTooltip:AddLine("You killed: " .. (r.kills or 0) .. "   Killed you: " .. (r.deaths or 0)
        .. ((r.kbs or 0) > 0 and ("   Your killing blows: " .. r.kbs) or ""), 1, 0.82, 0)
    -- the standings (you, your guild and friends): who they've killed, who's killed them – how many times, the latest
    local L = ns.KOSLogFor and ns.KOSLogFor(key)
    if L and (#L.g > 0 or #L.k > 0) then
        local now = time()
        local function Who(n) return ns.IsMe and ns.IsMe(n) and "you" or ((n or "?"):gsub("%-.*$", "")) end
        local function Names(map)
            local list = {}
            for n, c in pairs(map) do list[#list + 1] = { n, c } end
            table.sort(list, function(a, b) return a[2] > b[2] end)
            local out = {}
            for i = 1, math.min(4, #list) do out[i] = Who(list[i][1]) .. " " .. list[i][2] end
            return table.concat(out, ", ") .. (#list > 4 and (" +" .. (#list - 4)) or "")
        end
        if #L.g > 0 then
            local by = {}
            for _, g in ipairs(L.g) do by[g.who] = (by[g.who] or 0) + 1 end
            local last = L.g[1]
            GameTooltip:AddLine("Killed you and yours " .. #L.g .. "×: " .. Names(by) .. " · last " .. AgoLong(now - (last.t or now)) .. " ago"
                .. (last.z and (" in " .. last.z) or ""), 1, 0.45, 0.45, true)
        end
        if #L.k > 0 then
            local by = {}
            for _, k in ipairs(L.k) do for n in pairs(k.by or {}) do by[n] = (by[n] or 0) + 1 end end
            local last = L.k[1]
            GameTooltip:AddLine("You and yours killed them " .. #L.k .. "×: " .. Names(by) .. " · last " .. AgoLong(now - (last.t or now)) .. " ago"
                .. (last.z and (" in " .. last.z) or ""), 0.4, 1, 0.4, true)
        end
    end
    if r.seen ~= 0 then   -- (0: only your guild or friends have seen this one)
        GameTooltip:AddLine("Seen " .. (r.seen or 1) .. " time" .. ((r.seen or 1) == 1 and "" or "s")
            .. (r.firstSeen and (" · first " .. AgoLong(time() - r.firstSeen) .. " ago") or ""), 0.7, 0.7, 0.7)
    end
    -- where: the last sighting (yours or one of your guild's / friends'), the last places, where they usually are
    local now, a = time(), r.seenAt
    if type(a) == "table" and a.t then
        local by = (type(a.by) == "string" and not (ns.IsMe and ns.IsMe(a.by))) and (" by " .. (a.by:gsub("%-", " "))) or ""
        GameTooltip:AddLine("Last seen " .. AgoLong(math.max(0, now - a.t)) .. " ago" .. by .. (a.z and (" · " .. a.z) or "")
            .. ((a.x and a.y) and ("  (%.1f, %.1f)"):format(a.x * 100, a.y * 100) or ""), 1, 0.82, 0, true)
    end
    if type(r.where) == "table" and #r.where > 1 then
        local list, had = {}, {}
        for _, w in ipairs(r.where) do
            local z = ns.ShortPlace(w.z)
            if not had[z] then had[z] = true; list[#list + 1] = z .. " " .. AgoLong(math.max(0, now - (w.t or now))) end
            if #list >= 3 then break end
        end
        GameTooltip:AddLine("Lately: " .. table.concat(list, " · "), 0.7, 0.7, 0.7, true)
    end
    local usual = ns.UsualPlaces and ns.UsualPlaces(key, 3) or {}
    if #usual > 0 and usual[1][2] > 1 then
        local t = {}
        for _, u in ipairs(usual) do t[#t + 1] = ns.ShortPlace(u[1]) .. " " .. u[2] .. "×" end
        GameTooltip:AddLine("Usually: " .. table.concat(t, " · "), 0.7, 0.7, 0.7, true)
    end
    if r.avoid then GameTooltip:AddLine("Avoid – you don't play with this one", 1, 0.5, 0.25) end
    if r.note then GameTooltip:AddLine("Note: " .. r.note, 1, 1, 0.6, true) end
end

local function NearbyRowTip(self)
    local e = self.shownKey and ns.nearby[self.shownKey]
    if not e then return end
    local now = time()
    local r, g, b = ClassColor(e.class)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(e.name, r, g, b)
    GameTooltip:AddLine(ns.LvlPrefix(e.level) .. (e.race and (e.race .. " ") or "")
        .. ClassName(e.class), 1, 1, 1)
    if e.guild then GameTooltip:AddLine("<" .. e.guild .. ">", 0.25, 1, 0.25) end
    GameTooltip:AddLine("Seen " .. Ago(now - e.last) .. " ago · first " .. Ago(now - e.firstSeen) .. " ago", 0.7, 0.7, 0.7)
    if e.stealth then GameTooltip:AddLine((e.stealthHow or "Stealth") .. " " .. Ago(now - e.stealth) .. " ago", 0.75, 0.5, 1) end
    if e.targetingMe and now - e.targetingMe < 30 then GameTooltip:AddLine("Had you targeted", 1, 0.3, 0.3) end
    local w = ns.Wanted and ns.Wanted(e.key)
    if w and ns.WantedLine then GameTooltip:AddLine(ns.WantedLine(w), 1, 1, 1, true) end
    if e.stance and ns.db.plateStance ~= false then
        local form = ns.DRUID_FORMS and ns.DRUID_FORMS[e.stance] == true
        GameTooltip:AddLine(form and tostring(e.stance) or (tostring(e.stance) .. " Stance"), 0.78, 0.66, 0.47)
    end
    if ns.db.platePotions ~= false then
        local gt = GetTime()
        for _, pot in ipairs(ns.ActivePotions(e)) do
            local left = math.ceil(pot.untilT - gt)
            GameTooltip:AddLine(pot.label .. "  " .. (left >= 60 and (math.ceil(left / 60) .. " min") or (left .. " s")),
                ns.PotionGlows(pot.label) and 1 or 0.25, ns.PotionGlows(pot.label) and 0.8 or 0.85, ns.PotionGlows(pot.label) and 0.2 or 1)
        end
    end
    local role, how = ns.Role(e.key)
    if role == "healer" then GameTooltip:AddLine("Healer (" .. tostring(how) .. ")", 0.3, 1, 0.4)
    elseif role == "dps" then GameTooltip:AddLine("Not a healer (" .. tostring(how) .. ")", 0.7, 0.7, 0.7) end
    ns.AddEnemyHistoryLines(e.key)
    GameTooltip:AddLine(self.key == e.key and "|cffffd100Click:|r target" or "|cffffd100Click:|r target (after combat)", 1, 1, 1)
    GameTooltip:AddLine("|cffffd100Right-click:|r KOS, note", 1, 1, 1)
    GameTooltip:Show()
end

local function BuildNearby()
    local f = CreateFrame("Frame", "WatchXNearby", UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetSize(NearbyWidth(), 24 + NB_ROW_H)
    f:SetScale(NearbyScale())
    LoadPoint(f, "nearbyPoint", { "TOPRIGHT", "TOPRIGHT", -240, -220 })
    Flat(f)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -6)
    f.title:SetText("Enemies")
    -- Bounty news (a new bounty, a claim, a debt, paid): a coin with a count, on the title's line where you can't
    -- miss it. Click: the Wanted list; right-click: seen. Hover: what happened. (A plain button: fine in a fight.)
    f.news = CreateFrame("Button", nil, f)
    f.news:SetSize(18, 16)   -- (left of the count, which sits at the very end: see below)
    f.news:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local coin = f.news:CreateTexture(nil, "ARTWORK")
    coin:SetSize(15, 15)
    coin:SetPoint("CENTER")
    coin:SetTexture("Interface\\Icons\\INV_Misc_Coin_02")
    coin:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local glow = f.news:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints()
    glow:SetColorTexture(1, 0.63, 0, 0.35)
    if glow.CreateAnimationGroup then   -- a soft pulse while there's something new (the game's animation)
        local ag = glow:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(0.1); a:SetToAlpha(0.6); a:SetDuration(0.7)
        f.news.pulse = ag
    end
    f.news.num = f.news:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    f.news.num:SetPoint("BOTTOMRIGHT", f.news, "BOTTOMRIGHT", 3, -2)
    f.news:SetScript("OnClick", function(_, button)
        if button == "LeftButton" then ns.ShowHistory("wanted") end
        ns.BountyNewsSeen()
    end)
    f.news:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText("Bounty updates")
        local now = time()
        for i = #(ns.bountyNews or {}), math.max(1, #(ns.bountyNews or {}) - 7), -1 do
            local n = ns.bountyNews[i]
            GameTooltip:AddLine(n.msg .. "  |cff808080" .. ns.AgoLong(now - n.t) .. " ago|r", 1, 1, 1, true)
        end
        GameTooltip:AddLine("|cffffd100Click:|r the Wanted list  ·  |cffffd100Right-click:|r seen", 0.8, 0.8, 0.8)
        GameTooltip:Show()
    end)
    f.news:SetScript("OnLeave", GameTooltip_Hide)
    f.news:Hide()
    -- the title's line: "Enemies" · ms and fps in the middle · the coin (bounty news) · how many, at the very end –
    -- with the buttons there instead: "Enemies 3" (the coin after it), the buttons at the end (see TitleLayout)
    -- (all in the title's font, on the title's line: the same top, so the same baseline)
    f.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
    f.count:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    f.news:SetPoint("RIGHT", f.count, "LEFT", -6, 0)
    -- ms and fps, once a second (two cheap calls): green / yellow / red by how good it is
    f.stats = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.stats:SetJustifyH("CENTER")   -- (in the middle of the room between the title and the coin / the count)
    if f.stats.SetWordWrap then f.stats:SetWordWrap(false) end
    -- or buttons there (Settings > Enemies list: In the list's title): four of your choice – the PvP planner, the
    -- Killboard and your page unless you pick others (right-click one) – and the settings, always at the right end.
    -- Plain buttons (not secure): fine to show and place in a fight.
    f.tbtns = {}
    local TB_SIZE, TB_GAP = 18, 3
    for i = 1, ns.TITLE_SLOTS + 1 do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(TB_SIZE, TB_SIZE)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(14, 14)
        b.icon:SetPoint("CENTER")
        local hl = ns.RoundBox(b, 4, "HIGHLIGHT")   -- (a soft square under the mouse, as on the settings' buttons)
        hl:Fill(1, 1, 1, 0.08)
        b.slot = i <= ns.TITLE_SLOTS and i or nil   -- (the last: the settings)
        b:RegisterForClicks("AnyUp")
        b:SetScript("OnClick", function(self, button)
            if button == "RightButton" and self.slot then GameTooltip:Hide(); ns.TitleBtnMenu(self, self.slot) return end
            if button == "RightButton" then   -- (the settings: right-click – Unlock bars, like the bar itself)
                GameTooltip:Hide()
                if ns.ToggleUnlock then ns.ToggleUnlock() end
                return
            end
            if self.spec then ns.Safe("title buttons", self.spec.run) end
        end)
        b:SetScript("OnEnter", function(self)
            ns.TitleBtnLit(self.icon, true)
            local e = self.spec
            if not e then return end
            Tip(self, e.name, e.tip, e.now and e.now() or nil, self.slot and "|cffffd100Right-click|r to put another button here" or "|cffffd100Right-click|r to unlock bars. This one always stays on the right")
        end)
        b:SetScript("OnLeave", function(self) ns.TitleBtnLit(self.icon, false); GameTooltip:Hide() end)
        b:Hide()
        f.tbtns[i] = b
    end
    -- With the buttons: how many are near (and the coin) right after the title – "Enemies 3" – and the buttons at the
    -- line's end. Ping and fps, or nothing there: the count at the end, as before.
    local function TitleLayout(buttons)
        if f.countAt == buttons then return end
        f.countAt = buttons
        f.count:ClearAllPoints()
        f.news:ClearAllPoints()
        if buttons then
            f.count:SetPoint("TOPLEFT", f.title, "TOPRIGHT", 6, 0)   -- (the title's font and top: the same baseline)
            f.news:SetPoint("TOPLEFT", f.count, "TOPRIGHT", 6, 2)    -- (by its top: the count is empty with nobody near)
        else
            f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
            f.news:SetPoint("RIGHT", f.count, "LEFT", -6, 0)
        end
        f.statsRight = nil   -- (ping and fps: placed again)
    end
    -- At the line's end, against the list itself: the settings last, the ones you chose before it in their order
    -- (an empty place takes no room). Room is kept after the title for the count (two digits, shown or not) and the
    -- coin (when it shows), so they never run into them. As many as there's room for: the settings first, then yours
    -- from the first.
    local function PlaceTitleButtons(mode)
        TitleLayout(mode == "buttons")
        if mode ~= "buttons" then
            if f.tbtnAt then for _, b in ipairs(f.tbtns) do b:Hide() end; f.tbtnAt = nil end
            return
        end
        local look = db().gameIcons and "game" or "own"
        local keys = ns.TitleBtns()
        local want = {}
        for i, k in ipairs(keys) do if k ~= "none" then want[#want + 1] = i end end
        local cw = math.max(18, math.ceil(tonumber(f.count:GetStringWidth()) or 0))
        local startW = 6 + cw + (f.news:IsShown() and ((tonumber(f.news:GetWidth()) or 18) + 6) or 0)
        local n, fr, tr = #want + 1, f:GetRight(), f.title:GetRight()
        if fr and tr then
            n = math.max(0, math.min(n, math.floor((fr - 8 - tr - startW - 10 + TB_GAP) / (TB_SIZE + TB_GAP))))
        end
        local sig = n .. look .. table.concat(keys, ",")
        if f.tbtnAt == sig then return end
        f.tbtnAt = sig
        local shown = {}
        if n >= 1 then
            for j = 1, n - 1 do shown[want[j]] = j end
            shown[#f.tbtns] = n   -- (the settings: last, at the end)
        end
        for i, b in ipairs(f.tbtns) do
            local at = shown[i]
            b.spec = ns.TitleBtnSpec(b.slot and keys[i] or "settings")
            if at and b.spec then
                ns.TitleBtnPaint(b.icon, b.spec)
                b:ClearAllPoints()
                b:SetPoint("RIGHT", f, "TOPRIGHT", -(8 + (n - at) * (TB_SIZE + TB_GAP)), -12)
                b:Show()
            else
                b:Hide()
            end
        end
    end
    -- a timer, not a check every frame; nothing to do while the list is hidden
    local function Stats()
        local self = f
        if not self:IsShown() then return end
        local mode = ns.NearbyTitleMode()
        PlaceTitleButtons(mode)
        if mode ~= "stats" then self.stats:SetText("") return end
        local ms = select(4, GetNetStats())
        ms = tonumber(ms) or 0
        local fps = math.floor((tonumber(GetFramerate()) or 0) + 0.5)
        -- each one a single word in one colour (green / yellow / red), its unit a darker shade of it: "42ms · 41fps"
        local GOOD, OK, BAD = { "40ff40", "2a9a2a" }, { "ffd100", "a88a00" }, { "ff4040", "a83030" }
        local mcc = ms < 100 and GOOD or ms < 250 and OK or BAD
        local fcc = fps >= 50 and GOOD or fps >= 25 and OK or BAD
        local msT = "|cff" .. mcc[1] .. ms .. "|r|cff" .. mcc[2] .. "ms|r"
        local fpsT = "|cff" .. fcc[1] .. fps .. "|r|cff" .. fcc[2] .. "fps|r"
        -- between the title and the coin (when it shows) or the count, in the middle of that room
        local right = self.news:IsShown() and self.news or self.count
        if self.statsRight ~= right then
            self.statsRight = right
            self.stats:ClearAllPoints()
            self.stats:SetPoint("TOPLEFT", self.title, "TOPRIGHT", 6, 0)
            self.stats:SetPoint("RIGHT", right, "LEFT", -6, 0)
        end
        -- not room for it all (a narrow list): shorter, then just the fps, then nothing – never over the title
        local room = self.stats:GetWidth() or 0
        for _, t in ipairs({ msT .. " |cff6a6a6a·|r " .. fpsT, msT .. " " .. fpsT, fpsT, "" }) do
            self.stats:SetText(t)
            local st = self.stats
            local w = (st.GetUnboundedStringWidth and st:GetUnboundedStringWidth()) or st:GetStringWidth() or 0   -- (its whole width)
            if t == "" or w <= room then break end
        end
    end
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(1, function() ns.Safe("nearby stats", Stats) end) end
    function ns.TitleBtnsChanged() f.tbtnAt = nil; ns.Safe("nearby stats", Stats) end   -- (a button picked: at once)
    f:HookScript("OnShow", function() ns.Safe("nearby stats", Stats) end)   -- right away when it comes up
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.empty:SetPoint("TOPLEFT", f, "TOPLEFT", 9, -26)
    f.empty:SetText("No enemy players seen")
    f.rows = {}
    for i = 1, NB_ROWS do
        local r = CreateFrame("Button", "WatchXNearbyRow" .. i, f, "SecureActionButtonTemplate")
        r:SetHeight(NB_ROW_H - 1)
        r:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -22 - (i - 1) * NB_ROW_H)
        r:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -22 - (i - 1) * NB_ROW_H)
        r:RegisterForClicks("AnyUp")
        r:SetAttribute("useOnKeyDown", false)
        r:SetAttribute("type1", "macro")
        r:SetAttribute("macrotext1", "")
        r.bar = r:CreateTexture(nil, "BACKGROUND")
        r.bar:SetAllPoints()
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.12)
        -- fixed columns, the same in every row (widths: ns.NearbyCols): their class's icon (the row's colour says
        -- it too) and their level in front of the name, so every name starts at the same place (level 1 or 60); how
        -- long since they were seen at the right end, the stealth / has-you-targeted icons left of that, the name
        -- in the room between
        r.cls = r:CreateTexture(nil, "ARTWORK")
        r.cls:SetSize(NB_ROW_H - 5, NB_ROW_H - 5)
        r.cls:SetPoint("LEFT", r, "LEFT", 4, 0)
        r.info = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- (the level)
        r.info:SetPoint("LEFT", r.cls, "RIGHT", 3, 0)
        r.info:SetJustifyH("RIGHT")
        r.info:SetWordWrap(false)
        r.ago = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.ago:SetPoint("RIGHT", r, "RIGHT", -5, 0)
        r.ago:SetJustifyH("RIGHT")
        r.ago:SetWordWrap(false)
        r.ago:SetTextColor(0.63, 0.63, 0.63)
        r.tags = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.tags:SetPoint("RIGHT", r.ago, "LEFT", -6, 0)
        r.tags:SetJustifyH("RIGHT")
        r.tags:SetWordWrap(false)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("LEFT", r.info, "RIGHT", 6, 0)
        r.name:SetPoint("RIGHT", r.tags, "LEFT", -4, 0)   -- the name gets the room the rest leaves
        r.name:SetJustifyH("LEFT")
        r.name:SetWordWrap(false)
        r:SetScript("OnEnter", NearbyRowTip)
        r:SetScript("OnLeave", GameTooltip_Hide)
        r:SetScript("PostClick", function(self, button)   -- left click = the secure macro (target)
            if button == "RightButton" and self.shownKey then ns.EnemyMenu(self, self.shownKey) end
        end)
        r:SetAlpha(0)
        r:EnableMouse(false)
        f.rows[i] = r
    end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    -- the header: click = the list (History), right-click = Unlock bars (to move them all; unlocked, a right-click
    -- on it: its menu – Center, Hide, Settings…)
    f:SetScript("OnMouseUp", function(_, button)
        if moving then return end
        if button == "RightButton" then ns.StartMove() elseif button == "LeftButton" then ns.ShowHistory() end
    end)
    f:SetScript("OnEnter", function(self)
        if moving then return end
        Tip(self, "Enemies", "Enemy players around you. Click a row to target.",
            "|cffffd100Click here:|r everyone you've met (the Enemies window)  ·  |cffffd100Right-click:|r unlock bars (then right-click it again: settings)")
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    ns.MoveHover(f, function(self) return not self.attached end)
    f:SetScript("OnDragStart", function(self)
        if not moving or InCombatLockdown() then return end
        if self.attached then   -- under the mini bar: the mini bar moves, the list with it
            if mini then mini.dragging = true; mini:StartMoving() end
            return
        end
        self.dragging = true; self:StartMoving()
    end)
    f:SetScript("OnDragStop", function(self)
        if self.attached and mini and mini.dragging then
            local stop = mini:GetScript("OnDragStop")
            if stop then stop(mini) end
            return
        end
        if not self.dragging then return end   -- a stray drag (locked, attached, in combat) doesn't touch it
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        SavePoint(self, "nearbyPoint")
        if ns.PlacePlanBar then ns.PlacePlanBar() end   -- (the PvP planner bar on it goes with it)
    end)
    f:SetScript("OnMouseWheel", function(self, delta)
        if not moving or self.attached or InCombatLockdown() then return end   -- attached: sized with the mini bar
        Rescale(self, "nearbyScale", delta)
        SavePoint(self, "nearbyPoint")
        if ns.NearbyLabel then ns.NearbyLabel() end
        if ns.PlacePlanBar then ns.PlacePlanBar() end
    end)
    AddGrips(f, function(self, st, cx, cy)
        if InCombatLockdown() then return end
        SizeTo(self, st, cx, cy, self:GetHeight(), "nearbyScale", "nearbyWidth")
        self:SetWidth(NearbyWidth())
        if ns.NearbyLabel then ns.NearbyLabel() end
        if ns.PlacePlanBar then ns.PlacePlanBar() end
    end, function(self) if not InCombatLockdown() then SavePoint(self, "nearbyPoint"); if ns.PlacePlanBar then ns.PlacePlanBar() end end end)
    f:Hide()
    return f
end

-- Attached: the list hangs under the mini bar – same width and size, it moves with it. (Not in combat:
-- the list holds secure rows, so it can't be moved then.) Only with the list switched on: a list hanging
-- under it makes the mini bar count as protected in combat.
function Attached() return db().nearbyAttach ~= false and db().nearby and mini ~= nil and true or false end

function ns.NearbyAttachWidth()   -- what the mini bar should be at least, so the two line up
    if not (nb and Attached() and db().nearby and nb:IsShown()) then return 0 end
    return NearbyWidth()
end

-- The stack under the mini bar (1 px apart): the compact XP bar, then the Nearby list. below: the room the frames
-- above it take. Under the big red bar when that's up in the mini bar's spot; in the mini bar's spot when it's hidden.
local STACK_GAP = 1
function ns.UnderMini(f, below)
    if not mini then return end
    local sc = mini:GetScale() or 1
    below = below or 0
    f:ClearAllPoints()
    if mini.visible then
        f:SetPoint("TOPLEFT", mini, "BOTTOMLEFT", 0, -STACK_GAP - below)
    elseif TargetShown() and not OwnSpot() then
        f:SetPoint("TOPLEFT", mini, "TOPLEFT", 0, -(TARGET_H * AlertScale() / sc) - STACK_GAP - below)
    else
        f:SetPoint("TOPLEFT", mini, "TOPLEFT", 0, -below)
    end
end
-- One width for the whole stack: the one you gave the mini bar, else the wider of the mini bar and the Nearby list.
function ns.StackWidth()
    if not mini then return NearbyWidth() end
    if db().miniWidth then return mini:GetWidth() or NearbyWidth() end
    return math.max(mini:GetWidth() or 0, ns.NearbyAttachWidth())   -- (a list that isn't there doesn't widen it)
end
function ns.StackKey()
    return mini and (tostring(mini.visible) .. tostring(TargetShown() and not OwnSpot())) or ""
end

function ns.AttachNearby()
    -- in a fight the attached list can't move: the XP bar above it stays put too, so it can't slide over the list
    if ns.PlaceXPBar and not (InCombatLockdown() and nb and nb.attached) then ns.PlaceXPBar() end
    if not nb or InCombatLockdown() then return end
    if Attached() then
        local sc = mini:GetScale() or 1
        nb:SetScale(sc)
        nb:SetWidth(ns.StackWidth())
        -- (under the XP bar, and the PvP planner bar when that sits on the list)
        ns.UnderMini(nb, (ns.XPBarSlot and ns.XPBarSlot() or 0) + (ns.PlanBarSlot and ns.PlanBarSlot() or 0))
        nb.attached = true
        mini.holdsSecure = true
    elseif nb.attached then
        nb.attached = false
        mini.holdsSecure = false
        nb:SetScale(NearbyScale())
        nb:SetWidth(NearbyWidth())
        LoadPoint(nb, "nearbyPoint", { "TOPRIGHT", "TOPRIGHT", -240, -220 })
    end
    if ns.PlacePlanBar then ns.PlacePlanBar() end
end

-- A row is only touched where something changed (it's painted every second, mostly the same).
local function PaintNearbyRow(r, e, now)
    local cr, cg, cb = ClassColor(e.class)
    local near = now - e.last <= ns.NEARBY_ACTIVE
    local rec = ns.db.enemies[e.key]
    local healer = ns.db.plateHealer ~= false and ns.IsHealer(e.key)
    local wanted = ns.Wanted and ns.Wanted(e.key)   -- also a bounty on just the first name
    -- (KOS, WANTED and AVOID as their icons – the words pushed the name out of a narrow list; the tooltip says it)
    local name = (e.kos and (ns.IT("skull") .. " ") or "") .. (wanted and (ns.IT("coin") .. " ") or "")
        .. ((rec and rec.avoid) and (ns.IT("pass") .. " ") or "")
        .. (healer and "|cff40ff60+|r " or "") .. e.name
        .. ((rec and rec.note) and (" " .. ns.AccentCode() .. "*|r") or "")
    -- (only what can't wait: stealth, and one who has you targeted. Their potions and stance are on their nameplate,
    -- and in this row's tooltip – in the list they pushed the name out of the row)
    local tags = ""
    if e.stealth and now - e.stealth < 60 then tags = tags .. ns.IT("stealth") .. " " end
    if e.targetingMe and now - e.targetingMe < 10 then tags = tags .. ns.NearbyTargetIcon() .. " " end
    tags = tags:gsub("%s+$", "")
    local info = (e.level and e.level > 0) and tostring(e.level) or "??"
    local ago = near and "" or Ago(now - e.last)
    -- (each set again with its text: the game's font, put in after, can take a text's alignment and colour with it)
    if r.agoText ~= ago then r.agoText = ago; r.ago:SetText(ago); r.ago:SetJustifyH("RIGHT"); r.ago:SetTextColor(0.63, 0.63, 0.63) end
    if r.tagsText ~= tags then r.tagsText = tags; r.tags:SetText(tags); r.tags:SetJustifyH("RIGHT") end
    if r.clsKey ~= (e.class or "") then
        r.clsKey = e.class or ""
        local c = e.class and ((CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[e.class]) or (ns.CLASS_COORDS and ns.CLASS_COORDS[e.class]))
        if c then
            r.cls:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            r.cls:SetTexCoord(c[1], c[2], c[3], c[4])
        end
        r.cls:SetShown(c and true or false)   -- (not known: its place kept empty)
    end
    -- in its class's colour; gone out of sight (not seen for a while): the same row, faded (its alpha, at the end)
    local look = e.class or ""
    if r.look ~= look then
        r.look = look
        r.bar:SetColorTexture(cr * 0.6, cg * 0.6, cb * 0.6, 0.9)
        r.name:SetTextColor(1, 1, 1)
        r.info:SetTextColor(1, 1, 1)
    end
    if r.nameText ~= name then r.nameText = name; r.name:SetText(name) end
    if r.infoText ~= info then r.infoText = info; r.info:SetText(info); r.info:SetJustifyH("RIGHT") end
    r.shownKey = e.key
    local a = near and 1 or 0.4   -- (alpha: fine in a fight too)
    if r:GetAlpha() ~= a then r:SetAlpha(a) end
end

-- one who has you targeted: a red target (WatchX's line icon), in a line of text
function ns.NearbyTargetIcon(size)
    size = size or 13
    return ("|T%si_target:%d:%d:0:0:32:32:0:32:0:32:255:80:80|t"):format(ns.UIM, size, size)
end
-- the columns' widths, the same in every row and always there (so nothing moves): the level as wide as "60" (the
-- names all start at one place), the time as "59m" – measured in the rows' own font, again only when that changes
function ns.NearbyCols()
    if not nb then return end
    local font, size, flags = nb.rows[1].info:GetFont()
    local key = tostring(font) .. "|" .. tostring(size)
    if nb.colKey ~= key then
        nb.colKey = key
        nb.meas = nb.meas or nb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        local m = nb.meas
        m:Hide()
        if font then pcall(m.SetFont, m, font, size, flags) end
        local function W(t) m:SetText(t) return tonumber(m:GetStringWidth()) or 0 end
        nb.agoW = math.ceil(math.max(W("59m"), W("59s"))) + 1
        nb.lvlW = math.ceil(math.max(W("60"), W("??"))) + 1
    end
    for _, r in ipairs(nb.rows) do
        if r.agoW ~= nb.agoW or r.lvlW ~= nb.lvlW then
            r.agoW, r.lvlW = nb.agoW, nb.lvlW
            r.ago:SetWidth(nb.agoW)
            r.info:SetWidth(nb.lvlW)
        end
    end
end
local PlaceToast
local function RefreshNearby()
    if not nb then return end
    -- the warning card follows the list once it's shown/hidden and placed (out of combat: it can't move then)
    local function Card() if toast and toast:IsShown() and PlaceToast then PlaceToast() end end
    local d = db()
    local combat = InCombatLockdown()
    local list = d.nearby and ns.NearbyList() or {}
    -- the coin: shown while there's bounty news you haven't looked at (a plain button: also in a fight)
    local news = (ns.bountyUnread or 0) > 0
    if nb.news.shown ~= news then
        nb.news.shown = news
        nb.news:SetShown(news)
        if nb.news.pulse then if news then nb.news.pulse:Play() else nb.news.pulse:Stop() end end
    end
    if news then nb.news.num:SetText(ns.bountyUnread > 1 and ns.bountyUnread or "") end
    local now, near = time(), 0
    for _, e in ipairs(list) do if now - e.last <= ns.NEARBY_ACTIVE then near = near + 1 end end
    -- faded in an instance (its setting) and when no enemy has been near a while; the background as solid as chosen
    nb:SetAlpha(((not moving and ns.NearbyZoneMode() == "fade") and 0.35 or 1) * ((not moving and near == 0) and ns.NearbyQuiet() or 1))   -- alpha is fine in combat
    if ns.PlanBarFollow then ns.PlanBarFollow(nb:GetAlpha()) end   -- (the PvP planner bar on it: as faded, and away with it in a dungeon or raid)
    ns.PanelAlpha(nb, ns.NearbyAlpha())
    -- just the number: how many are near now (none near: the ones seen lately, in grey). Not how many don't fit
    nb.count:SetText((near > 0 and tostring(near)) or (#list > 0 and ("|cff999999" .. #list .. "|r")) or "")
    if not combat then
        local zone = ns.NearbyZoneMode()
        local peek = ns.nearbyPeekUntil and GetTime() < ns.nearbyPeekUntil   -- (just switched on: shown a moment)
        local barOnly = ns.NearbyBarOnly()   -- (a battleground's: its title bar, never rows – the team list has them)
        local want = d.nearby and (moving or barOnly or (zone ~= "hide" and (#list > 0 or d.nearbyShowEmpty == true or news or peek)))
        nb:SetShown(want and true or false)
        if not want then nb.rowSig = nil; Card() return end
        local n = barOnly and 0 or math.min(#list, NearbyMax())
        local keys = {}
        for i = 1, n do keys[i] = list[i].key end
        local sig = table.concat(keys, "|") .. "#" .. n .. tostring(moving)
        if sig == nb.rowSig then   -- the same players: just repaint what changed
            for i = 1, n do PaintNearbyRow(nb.rows[i], list[i], now) end
            ns.NearbyCols()
            Card()
            return
        end
        nb.rowSig = sig
        for i, r in ipairs(nb.rows) do
            local e = i <= n and list[i] or nil
            r.key = e and e.key or nil
            r:SetAttribute("macrotext1", e and ns.TargetMacro(e.first, e.name, e.key) or "")
            r:EnableMouse(e ~= nil)
            if e then PaintNearbyRow(r, e, now) else r.shownKey = nil; r:SetAlpha(0) end
        end
        ns.NearbyCols()
        nb.empty:Hide()   -- empty = just the header, no text
        nb:SetHeight(n > 0 and (26 + n * NB_ROW_H) or 24)
        if nb.attached or Attached() then ns.AttachNearby() else nb:SetWidth(NearbyWidth()); if ns.PlacePlanBar then ns.PlacePlanBar() end end
        Card()
    elseif nb:IsShown() and not ns.NearbyBarOnly() then   -- (its title bar alone: no rows to fill in a fight either)
        nb.rowSig = nil   -- redo the rows properly after the fight
        -- secure rows can't change in combat: each row keeps its player, newcomers fill the empty rows
        -- (shown only – a click there does nothing until the fight is over)
        local onRow = {}
        for _, r in ipairs(nb.rows) do
            local e = r.key and ns.nearby[r.key]
            if e then PaintNearbyRow(r, e, now); onRow[e.key] = true
            elseif r.key and r.shownKey then r.shownKey = nil; r:SetAlpha(0) end   -- (gone for good in a long fight: not left as a stale row)
        end
        local i, painted = 1, {}
        for _, e in ipairs(list) do
            if not onRow[e.key] then
                while nb.rows[i] and nb.rows[i].key do i = i + 1 end
                local r = i <= NearbyMax() and nb.rows[i]
                if not r then break end
                PaintNearbyRow(r, e, now)
                painted[r] = true
                i = i + 1
            end
        end
        for _, r in ipairs(nb.rows) do   -- a newcomer that left again: its row empties (alpha is fine in combat)
            if not r.key and not painted[r] and r.shownKey then r.shownKey = nil; r:SetAlpha(0) end
        end
        ns.NearbyCols()
        nb.empty:Hide()
    end
end
ns.RefreshNearby = RefreshNearby

-- "Stealthed player detected!" – a small card that fades after a few seconds.
-- The warning card: "Stealthed player detected!" (purple) or "Enemy player detected!" (red). With the
-- Nearby list on (and "on top of the list" ticked) it sits on top of the list, as part of it – same
-- width, moves and grows with it. Otherwise it has its own spot.
local TOAST_KINDS = {
    stealth = { head = "Stealthed player detected!", r = 0.8, g = 0.55, b = 1, icon = "Interface\\Icons\\Ability_Stealth" },
    sapped = { head = "Sapped!", r = 0.8, g = 0.55, b = 1, icon = "Interface\\Icons\\Ability_Sap" },
    enemy = { head = "Enemy player detected!", r = 1, g = 0.35, b = 0.35, icon = "Interface\\Icons\\Ability_DualWield" },
    kos = { head = "Kill on sight!", r = 1, g = 0.15, b = 0.15, icon = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8" },
    wanted = { head = "WANTED!", r = 1, g = 0.63, b = 0, icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    bountyNew = { head = "NEW BOUNTY", r = 1, g = 0.63, b = 0, icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    bountyKill = { head = "BOUNTY CLAIMED", r = 0.35, g = 1, b = 0.35, icon = "Interface\\Icons\\Ability_Rogue_Eviscerate" },
    bountyOwe = { head = "YOU OWE A BOUNTY", r = 1, g = 0.45, b = 0.15, icon = "Interface\\Icons\\INV_Misc_Coin_02" },
    bountyPaid = { head = "BOUNTY PAID", r = 0.35, g = 1, b = 0.35, icon = "Interface\\Icons\\INV_Misc_Coin_01" },
}

local function ToastDocked()
    return db().warnDock == true and db().nearby and nb and nb:IsShown()
end

function PlaceToast()
    if not toast then return end
    toast:ClearAllPoints()
    if ToastDocked() then
        toast:SetScale(nb:GetScale() or 1)
        toast:SetPoint("BOTTOMLEFT", nb, "TOPLEFT", 0, 2)
        toast:SetPoint("BOTTOMRIGHT", nb, "TOPRIGHT", 0, 2)
        toast.docked = true
    else
        toast:SetScale(1)
        LoadPoint(toast, "toastPoint", { "TOP", "TOP", 0, -250 })
        -- (room for the heading and its hint beside it – placed again later it shrank back, the hint over the heading)
        local hw = (toast.hint:GetText() or "") ~= "" and ((toast.hint:GetStringWidth() or 0) + 20) or 0
        toast:SetWidth(math.max(200, toast.name:GetStringWidth() + 60, toast.head:GetStringWidth() + 60 + hw))
        toast.docked = false
    end
    if ns.PlaceCard then ns.PlaceCard() end   -- the click on it goes along (out of combat)
end

-- The card's hint ("click: target") beside its heading: the card made wide enough for both, or – docked on the list,
-- its width the list's – left out when there's no room (its tooltip says it too). Never one over the other.
function ns.ToastHint(text)
    if not toast then return end
    text = text or ""
    toast.hint:SetText(text)
    if text == "" then return end
    local need = 44 + (toast.head:GetStringWidth() or 0) + 14 + (toast.hint:GetStringWidth() or 0) + 6
    if (toast:GetWidth() or 0) >= need then return end
    if toast.docked then toast.hint:SetText("")
    else
        toast:SetWidth(need)
        if ns.PlaceCard then ns.PlaceCard() end
    end
end

-- the stealth card for one who's back in plain sight right after (a flicker, not a stealth): gone again
function ns.StealthRetract(key)
    if not (toast and toast:IsShown() and toast.kind == "stealth" and toast.player and toast.player.key == key) then return end
    if InCombatLockdown() and toast.armed then return end   -- (its secure click can't go in a fight)
    toast:Hide()
end

function ns.ShowStealthToast(e, kind)
    if not toast then
        toast = CreateFrame("Frame", "WatchXStealthToast", UIParent)
        toast:SetSize(230, 40)
        toast:SetFrameStrata("HIGH")
        toast:SetMovable(true)
        toast:SetClampedToScreen(true)
        toast:RegisterForDrag("LeftButton")
        ns.MoveHover(toast, function(self) return not self.docked end)
        toast:SetScript("OnDragStart", function(self)
            if moving and not self.docked and not InCombatLockdown() then self.dragging = true; self:StartMoving() end
        end)
        toast:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end
            SavePoint(self, "toastPoint")
            if ns.PlaceCard then ns.PlaceCard() end
        end)
        Flat(toast)
        toast.edge = toast:CreateTexture(nil, "BORDER")
        toast.edge:SetPoint("TOPLEFT", 4, -4); toast.edge:SetPoint("BOTTOMLEFT", 4, 4)
        toast.edge:SetWidth(3)
        toast.icon = toast:CreateTexture(nil, "ARTWORK")
        toast.icon:SetSize(28, 28)
        toast.icon:SetPoint("LEFT", toast, "LEFT", 9, 0)
        toast.head = toast:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        toast.head:SetPoint("TOPLEFT", toast, "TOPLEFT", 44, -6)
        toast.name = toast:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        toast.name:SetPoint("TOPLEFT", toast.head, "BOTTOMLEFT", 0, -2)
        toast.name:SetPoint("RIGHT", toast, "RIGHT", -6, 0)
        toast.name:SetJustifyH("LEFT")
        toast.name:SetWordWrap(false)
        toast.hint = toast:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        toast.hint:SetPoint("TOPRIGHT", toast, "TOPRIGHT", -6, -7)
        toast:SetScript("OnUpdate", function(self)
            local a = 1
            -- stays while unlocked, and in a fight while it waits to be clickable after it – or while its secure
            -- click is there (it can't be taken away in a fight: what you click is what you see)
            if not ((moving and self.sample) or ((self.waitCombat or self.armed) and InCombatLockdown())) then
                local left = (self.untilT or 0) - GetTime()
                if left <= 0 then self:Hide() return end
                if left < 1 then a = left end
            end
            if a == self.wxA then return end   -- (set only when it changes: not each frame of a whole fight)
            self.wxA = a
            self:SetAlpha(a)
            local cb = WatchXCardButton   -- (its click fades with it: alpha is allowed in a fight)
            if cb and cb:IsShown() then cb:SetAlpha(a) end
        end)
        toast:SetScript("OnHide", function(self)
            self.wxA = nil
            if WatchXCardButton then WatchXCardButton:SetAlpha(0) end
            if ns.DisarmCard then ns.DisarmCard() end
        end)
    end
    -- a card with a click on it can't change player in a fight: the newest one waits until it's over
    if InCombatLockdown() and toast.armed and toast:IsShown() and not e.sample then
        toast.queue = function() return ns.ShowStealthToast(e, kind) end
        return false
    end
    local k = TOAST_KINDS[kind or "stealth"] or TOAST_KINDS.stealth
    toast.kind = TOAST_KINDS[kind or "stealth"] and (kind or "stealth") or "stealth"
    toast.head:SetText(k.head)
    toast.head:SetTextColor(k.r, k.g, k.b)
    toast.edge:SetColorTexture(k.r, k.g, k.b, 1)
    if toast.SetBackdropBorderColor then toast:SetBackdropBorderColor(k.r, k.g, k.b, 1) end
    local coords = e.class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[e.class]
    if coords then
        toast.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        toast.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    else
        toast.icon:SetTexture(k.icon)
        toast.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local cr, cg, cb = ClassColor(e.class)
    toast.name:SetText(e.name .. ((e.level and e.level > 0) and ("  |cffa0a0a0" .. e.level .. " " .. ClassName(e.class) .. "|r") or ""))
    toast.name:SetTextColor(cr, cg, cb)
    toast.sample = e.sample
    -- the list may not be up yet (the first enemy): show it first, so the card can sit on it
    if db().nearby and nb and not nb:IsShown() and not InCombatLockdown() then RefreshNearby() end
    PlaceToast()
    toast.untilT = GetTime() + 6
    toast:EnableMouse((e.sample and not toast.docked) and true or false)
    toast:SetAlpha(1)
    toast.wxA = nil   -- (its click's alpha set with it next frame)
    toast:Show()
    ns.ToastHint("")
    toast.player = (not e.sample and not e.noclick) and e or nil   -- (noclick: no one to target – a Sap from one unseen)
    toast.waitCombat = false
    if toast.player then
        if InCombatLockdown() then
            toast.waitCombat = true   -- secure buttons can't change in combat: armed when it ends
            ns.ToastHint("click after combat")
        else
            ns.ArmCard()
        end
    elseif ns.DisarmCard then
        ns.DisarmCard()   -- the example card: no click left over from the last one
    end
    return true
end

-- Click the card = target the player. The card itself isn't secure (it moves and fades freely), so a
-- see-through secure button is laid exactly over it while it's up – placed and armed out of combat only.
local cardBtn
function ns.ArmCard()
    if not (toast and toast:IsShown() and toast.player) or InCombatLockdown() then return end
    local e = toast.player
    if not cardBtn then
        cardBtn = CreateFrame("Button", "WatchXCardButton", UIParent, "SecureActionButtonTemplate")
        cardBtn:SetFrameStrata("HIGH")
        cardBtn:SetFrameLevel((toast:GetFrameLevel() or 1) + 20)
        cardBtn:RegisterForClicks("AnyUp")
        cardBtn:SetAttribute("useOnKeyDown", false)
        cardBtn:SetAttribute("type1", "macro")
        local hl = cardBtn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.08)
        cardBtn:SetScript("PostClick", function(self, button)
            if button == "RightButton" and toast and not InCombatLockdown() then toast:Hide() end
        end)
        cardBtn:SetScript("OnEnter", function(self)
            local p = self.player   -- the one its click targets (the card may show someone newer)
            Tip(self, p and p.name or "?", "|cffffd100Click:|r target", "|cffffd100Right-click:|r dismiss")
        end)
        cardBtn:SetScript("OnLeave", GameTooltip_Hide)
    end
    cardBtn:SetAttribute("macrotext1", ns.TargetMacro(e.first or e.name, e.name, e.key or e.name))
    cardBtn.player = e
    if not ns.PlaceCard() then return end
    cardBtn:Show()
    cardBtn:SetAlpha(toast:GetAlpha() or 1)   -- (fades with the card: set as the card's is)
    toast.armed = true
    ns.ToastHint("click: target")
    toast.waitCombat = false
end

-- Lay the click exactly over the card (out of combat only: it's a secure button). False when the card has no spot yet.
function ns.PlaceCard()
    if not (cardBtn and toast) or InCombatLockdown() then return false end
    local l, t, r, b = toast:GetLeft(), toast:GetTop(), toast:GetRight(), toast:GetBottom()
    if not (l and t and r and b) then return false end
    local sc = toast:GetScale() or 1
    cardBtn:ClearAllPoints()
    cardBtn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l * sc, t * sc)
    cardBtn:SetSize((r - l) * sc, (t - b) * sc)
    return true
end

function ns.DisarmCard()
    if cardBtn and not InCombatLockdown() then
        cardBtn:Hide()
        cardBtn.player = nil
        if toast then toast.armed = nil end
    end
end

-- ---------------------------------------------------------------- PvP sounds, one choice per kind
-- The game's own sounds (SOUNDKIT names, with stand-ins if WoW Forever lacks one). db.sounds[kind] = a key
-- below, or "off"; "Sounds" (db.stealthSound) switches them all off at once.
-- Each: SOUNDKIT names and the game's sound kit numbers (what other addons on Forever use), tried in order until
-- the game says it plays one. Sounds this client doesn't have are left out of the list (ns.SoundList).
ns.SOUND_CHOICES = {
    { key = "off",       label = "Off" },
    { head = "Alarms" },
    { key = "raid",      label = "Raid warning",     kit = { "RAID_WARNING", 8959 } },
    { key = "bossemote", label = "Boss warning",     kit = { "RAID_BOSS_EMOTE_WARNING" } },
    { key = "boss",      label = "Boss whisper",     kit = { "UI_RAID_BOSS_WHISPER_WARNING", 37666 } },
    { key = "alarm",     label = "Alarm clock",      kit = { "ALARM_CLOCK_WARNING_3", 12889 } },
    { key = "alarm2",    label = "Alarm, short",     kit = { "ALARM_CLOCK_WARNING_2", 12867 } },
    { key = "alarm1",    label = "Alarm, soft",      kit = { "ALARM_CLOCK_WARNING_1" } },
    { key = "horn",      label = "War horn",         kit = { "UI_GARRISON_TOAST_INVASION_ALERT" } },
    { key = "ready",     label = "Ready check",      kit = { "READY_CHECK", 8960 } },
    { key = "pvp",       label = "PvP queue",        kit = { "PVP_THROUGH_QUEUE", 8459 } },
    { key = "pvpenter",  label = "PvP join",         kit = { "PVP_ENTER_QUEUE" } },
    { key = "count",     label = "Countdown tick",   kit = { "UI_BATTLEGROUND_COUNTDOWN_TIMER" } },
    { key = "countend",  label = "Countdown end",    kit = { "UI_BATTLEGROUND_COUNTDOWN_FINISHED" } },
    { head = "Soft" },
    { key = "ping",      label = "Map ping",         kit = { "MAP_PING", 3175 } },
    { key = "whisper",   label = "Whisper",          kit = { "TELL_MESSAGE", 3081 } },
    { key = "toast",     label = "Friend online",    kit = { "UI_BNET_TOAST" } },
    { key = "invite",    label = "Invite",           kit = { "IG_PLAYER_INVITE", 880 } },
    { head = "Rewards" },
    { key = "coins",     label = "Coins",            kit = { "LOOT_WINDOW_COIN_SOUND", 120 } },
    { key = "quest",     label = "Quest done",       kit = { "IG_QUEST_LIST_COMPLETE", 878 } },
    { key = "levelup",   label = "Level up",         kit = { "LEVELUPSOUND", "LEVEL_UP" } },
    { key = "epic",      label = "Epic loot",        kit = { "UI_EPICLOOT_TOAST" } },
    { key = "legendary", label = "Legendary loot",   kit = { "UI_LEGENDARY_LOOT_TOAST" } },
    { key = "auction",   label = "Auction house",    kit = { "AUCTION_WINDOW_OPEN" } },
}
-- the ones this client has (a number always counts; a name only if the game knows it), headings kept when
-- something is under them
function ns.SoundList()
    if ns.soundList then return ns.soundList end
    local out, head = {}, nil
    for _, c in ipairs(ns.SOUND_CHOICES) do
        if c.head then head = c
        else
            local have = c.key == "off"
            for _, k in ipairs(c.kit or {}) do
                if type(k) == "number" or (SOUNDKIT and SOUNDKIT[k]) then have = true end
            end
            if have then
                if head then out[#out + 1] = head; head = nil end
                out[#out + 1] = c
            end
        end
    end
    ns.soundList = out
    return out
end
function ns.SoundLabel(key)
    for _, c in ipairs(ns.SOUND_CHOICES) do if c.key == key then return c.label end end
    return key
end
-- The list to pick from, under the sound's button: click one to hear it and choose it (it stays open to try more;
-- a click anywhere else or Esc closes it).
function ns.ToggleSoundMenu(anchor, kind, onPick)
    local m = ns.soundMenu
    if not m then
        m = CreateFrame("Frame", "WatchXSoundMenu", UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:SetClampedToScreen(true)
        m:EnableMouse(true)
        m:SetWidth(170)
        Flat(m)
        m.rows, m.heads = {}, {}
        tinsert(UISpecialFrames, "WatchXSoundMenu")
        ns.MenuAutoClose(m)
        ns.soundMenu = m
    end
    if m:IsShown() and m.anchor == anchor then m:Hide() return end
    m.anchor, m.kind, m.onPick = anchor, kind, onPick
    local cur, y, nr, nh = ns.SoundChoice(kind), -6, 0, 0
    for _, c in ipairs(ns.SoundList()) do
        if c.head then
            nh = nh + 1
            local h = m.heads[nh]
            if not h then
                h = m:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                h:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
                m.heads[nh] = h
            end
            h:SetText(c.head:upper())
            h:ClearAllPoints(); h:SetPoint("TOPLEFT", m, "TOPLEFT", 10, y - 4)
            h:Show()
            y = y - 18
        else
            nr = nr + 1
            local r = m.rows[nr]
            if not r then
                r = MenuRow(m, 154, function(self)
                    if type(db().sounds) ~= "table" then db().sounds = {} end
                    db().sounds[m.kind] = self.key
                    ns.TrySound(self.key)
                    if m.onPick then m.onPick() end
                    ns.ToggleSoundMenu(m.anchor, m.kind, m.onPick)   -- (closes:)
                    ns.ToggleSoundMenu(m.anchor, m.kind, m.onPick)   -- (open again, marked)
                end)
                m.rows[nr] = r
            end
            r.key = c.key
            r:SetText(c.key == cur and (ns.AccentCode() .. "> " .. c.label .. "|r") or ("   " .. c.label))
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", m, "TOPLEFT", 8, y)
            r:Show()
            y = y - 18
        end
    end
    for i = nr + 1, #m.rows do m.rows[i]:Hide() end
    for i = nh + 1, #m.heads do m.heads[i]:Hide() end
    m:SetHeight(-y + 6)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    m:Show()
end
ns.SOUND_KINDS = {   -- (in the settings in this order)
    { kind = "stealth", label = "Stealth",          def = "raid", hint = "Also when a rogue saps you" },
    { kind = "kos",     label = "Kill on sight",    def = "alarm" },
    { kind = "wanted",  label = "WANTED nearby",    def = "boss" },
    { kind = "enemy",   label = "New enemy nearby", def = "ping", hint = "At most every 5 seconds" },
    { kind = "bounty",  label = "Bounty updates",   def = "coins", hint = "Posted, claimed or paid" },
}
ns.SOUND_DEFAULTS = ns.SOUND_DEFAULTS or {}   -- (sounds of other pages, not PvP's: kind -> its normal)
-- (each on its own page: the glow potion's on Nameplates, the class procs' on theirs, killing blow and dispels on
-- Combat text – the Enemies list's "Sounds" switch is for its own list only)
ns.SOUND_DEFAULTS.potion, ns.SOUND_DEFAULTS.proc, ns.SOUND_DEFAULTS.kb = "alarm2", "off", "pvp"
ns.SOUND_DEFAULTS.dispel, ns.SOUND_DEFAULTS.dispelled = "off", "alarm1"
function ns.SoundListed(kind) for _, k in ipairs(ns.SOUND_KINDS) do if k.kind == kind then return true end end return false end
function ns.SoundChoice(kind)
    local v = type(db().sounds) == "table" and db().sounds[kind]
    if v then return v end
    for _, k in ipairs(ns.SOUND_KINDS) do if k.kind == kind then return k.def end end
    return ns.SOUND_DEFAULTS[kind] or "off"
end
-- a sound to pick on any settings page: its name and hint on the left, [ Ready check v ] [>] on the right – the
-- picker's list, > plays it. x: where the page's labels start (4 in from its switches' rows); ctrl: not used now.
-- Returns the picker and how tall the row is.
function ns.SoundRow(page, x, ctrl, y, kind, label, hint)
    local right, _, rowH, cy = ns.CtrlRow(page, x - 8, y + 2, label, hint, 180 + 6 + 26)
    local play = FlatButton(page, ">", 26, 26, function() ns.TrySound(ns.SoundChoice(kind)) end)
    play:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
    local fs = play:GetFontString()   -- (its text stays ">" for the tests and macros, out of sight: a play arrow shows)
    if fs then fs:SetAlpha(0) end
    local arrow = ns.Icon(play, "chevron", 13, ns.C.text, "OVERLAY")
    arrow:SetPoint("CENTER", play, "CENTER", 1, 0)
    if arrow.SetRotation then arrow:SetRotation(math.pi / 2) end   -- (the chevron pointing right)
    play:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Play it", label) end)
    play:SetScript("OnLeave", GameTooltip_Hide)
    local b = FlatButton(page, "", 180, 26)
    b:SetPoint("TOPRIGHT", play, "TOPLEFT", -6, 0)
    function b.Paint()
        local cur = ns.SoundChoice(kind)
        ns.DropText(b, cur == "off" and "|cff808080Off|r" or ns.SoundLabel(cur))
    end
    b:SetScript("OnClick", function(self) ns.ToggleSoundMenu(self, kind, b.Paint) end)
    b.Paint()
    b.rowH = rowH
    return b, rowH
end
-- a row pointing to another page: its name and hint on the left, [ Its page » ] on the right. Returns the button and
-- how tall the row is.
function ns.GoRow(page, x, ctrl, y, label, key, button, hint)
    local right, _, rowH, cy = ns.CtrlRow(page, x - 8, y + 2, label, hint, 180)
    local b = FlatButton(page, button .. "  |cffa0a0a0»|r", 180, 26, function() ns.OpenWindow(key) end)
    b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
    b.rowH = rowH
    return b, rowH
end
-- the combo points' colours, on any page: Combo colours ... [All] [Normal], the five points under it – a point: its
-- own colour; All: one colour for every point; Normal: red to green again. paint: the swatches again (each page
-- shown: its own). Returns paint and how tall it all is.
function ns.ComboColorRow(page, x, ctrl, y)
    local right, _, rowH, cy = ns.CtrlRow(page, x - 8, y + 2, "Combo colours", "Click a point for its own colour, or All for one", 44 + 6 + 80)
    local chips = {}
    local function paint() for i, b in ipairs(chips) do local c = ns.ComboColor(i); b:Paint(c[1], c[2], c[3]) end end
    for i = 1, 5 do
        local b = ns.Swatch(page, 30, 26)
        b:SetPoint("TOPLEFT", page, "TOPLEFT", x - 4 + (i - 1) * 38, y - rowH)
        chips[i] = b
        local over = CreateFrame("Frame", nil, b)   -- (above the chip's colour, which is a frame of its own)
        over:SetAllPoints(b)
        over:SetFrameLevel((b:GetFrameLevel() or 1) + 3)
        local num = over:CreateFontString(nil, "OVERLAY")
        ns.Font(num, "semibold", 11)
        num.wxFont = true
        num:SetShadowOffset(1, -1)
        num:SetShadowColor(0, 0, 0, 0.9)
        num:SetPoint("CENTER")
        num:SetText(i)
        b:SetScript("OnClick", function()
            ns.PickColor(ns.ComboColor(i), function(r, g, bl) ns.SetComboColor(i, r, g, bl); paint() end)
        end)
        b:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Combo point " .. i, "Click to pick its colour") end)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
    local all = FlatButton(page, "All", 44, 26, function()
        ns.PickColor(ns.ComboColor(5), function(r, g, bl) ns.SetComboColorAll(r, g, bl); paint() end)
    end)
    all:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "One colour for all", "Click to pick one colour for every point") end)
    all:SetScript("OnLeave", GameTooltip_Hide)
    local reset = FlatButton(page, "Normal", 80, 26, function() ns.SetComboColorAll(nil); paint() end)
    reset:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
    all:SetPoint("TOPRIGHT", reset, "TOPLEFT", -6, 0)
    reset:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Normal colours", "Red to green as they build up") end)
    reset:SetScript("OnLeave", GameTooltip_Hide)
    paint()
    page:HookScript("OnShow", paint)
    return paint, rowH + 36
end
-- true when the game said it plays it. PlaySound answers "will it play" first; a false or an error: the next one.
function ns.PlayChoice(key)
    if not PlaySound then return false end
    for _, c in ipairs(ns.SOUND_CHOICES) do
        if c.key == key and c.kit then
            for _, k in ipairs(c.kit) do
                local id = type(k) == "number" and k or (SOUNDKIT and SOUNDKIT[k])
                if id then
                    local ok, will = pcall(PlaySound, id, "Master")
                    if ok and will ~= false then return true end
                end
            end
        end
    end
    return false
end
-- From the settings (a pick or the > button): say so when nothing could be heard.
function ns.TrySound(key)
    if key == "off" then return end
    -- the game's sound switched off (or the Master volume at 0): the game says "it plays", but nothing is heard
    local on, vol = GetCVar and GetCVar("Sound_EnableAllSound"), GetCVar and tonumber(GetCVar("Sound_MasterVolume"))
    if on == "0" or vol == 0 then
        ns.Print((on == "0" and "|cffff8040Your game sound is off.|r Turn it on" or "|cffff8040Your game sound is off, with the Master volume at 0.|r Turn it up")
            .. " in |cffffd100System > Audio|r to hear WatchX's sounds.")
    end
    if not ns.PlayChoice(key) then
        ns.Print("|cffff8040No sound played.|r The game wouldn't play it. Is |cffffd100Sound Effects|r on "
            .. "in System > Audio, and the Master volume up?")
    end
end
function ns.AlertSound(kind)
    if db().stealthSound == false and ns.SoundListed(kind) then return end   -- "Sounds" off: none of its list
    local choice = ns.SoundChoice(kind)
    if choice == "off" then return end
    if kind == "enemy" then
        if GetTime() - (ns.lastEnemySound or -99) < 5 then return end
        ns.lastEnemySound = GetTime()
    elseif kind == "potion" then   -- (two drinking at once: one sound)
        if GetTime() - (ns.lastPotionSound or -99) < 1.5 then return end
        ns.lastPotionSound = GetTime()
    end
    ns.PlayChoice(choice)
end

-- ---------------------------------------------------------------- telling your party / guild what you spot
-- When ticked: a line in party (raid) and / or guild chat for stealth, KOS, WANTED – or every new enemy. Plain words
-- (chat takes no colours), the name in [ ] so other WatchX can read it back. Once a minute per player and kind, a line
-- at most every 3 s (10 s for "every enemy"); what another WatchX here just said isn't said again. Not in
-- battlegrounds or arenas.
ns.spotSaid = {}   -- lower-case name .. ":" .. kind -> when it was said (by you or someone else)
ns.SPOT_HEAD = { stealth = "Stealth", kos = "Kill on sight", wanted = "WANTED", enemy = "Enemy" }
-- force = "say" / "party" / "guild": you asked for it (the player's menu) – said there, whatever the ticks. (Say
-- outdoors needs a click on this client: the menu is one.)
-- what's ticked: the party's key, or the guild's (which follows the party's until you tick it yourself); on = the default
function ns.ShareWants(pkey, gkey, on)
    local d = db()
    local v
    if gkey then v = d[gkey] end
    if v == nil then v = d[pkey] end
    if v == nil then return on and true or false end
    return v and true or false
end
local SHARE_KEYS = { stealth = { "shareStealth", "shareGuildStealth", true, "shareFriendsStealth" },
    kos = { "shareKOS", "shareGuildKOS", true, "shareFriendsKOS" },
    wanted = { "shareWanted", "shareGuildWanted", true, "shareFriendsWanted" },
    enemy = { "shareAll", "shareGuildAll", false, "shareFriendsAll" } }
-- The friends you tell straight (a whisper each): the names you typed, not the ones you know are offline.
function ns.ShareFriendNames()
    local out = {}
    for _, n in ipairs(type(db().shareFriendNames) == "table" and db().shareFriendNames or {}) do
        local off = false
        if C_FriendList and C_FriendList.GetFriendInfo then
            local ok, info = pcall(C_FriendList.GetFriendInfo, n)
            local c = nil   -- (not on your friends list: can't tell, they're whispered)
            if ok and type(info) == "table" then c = info.connected end
            if issecretvalue and c ~= nil and issecretvalue(c) then c = nil end
            off = c == false
        end
        if not off and n ~= UnitName("player") then out[#out + 1] = n end
    end
    return out
end
-- "Ann, Bob-Realm  Cid" -> { "Ann", "Bob-Realm", "Cid" } (first letter up)
function ns.SetShareFriends(text)
    local t, seen = {}, {}
    for n in tostring(text or ""):gmatch("[^,;%s]+") do
        n = n:sub(1, 1):upper() .. n:sub(2)
        if not seen[n:lower()] then seen[n:lower()] = true; t[#t + 1] = n end
    end
    db().shareFriendNames = t
    return t
end
function ns.ShareSpot(e, kind, extra, force)
    local d = db()
    if not (d and e and type(e.name) == "string") then return end
    local now = GetTime()
    local k = e.name:lower() .. ":" .. kind
    if force then
        if now - (ns.spotLast or -99) < 1 then return end   -- (a double click)
    else
        local sk = SHARE_KEYS[kind]
        if not sk then return end
        local wantP = d.shareParty == true and ns.ShareWants(sk[1], false, sk[3])
        local wantG = d.shareGuild == true and ns.ShareWants(sk[1], sk[2], sk[3])
        local wantF = d.shareFriends == true and ns.ShareWants(sk[1], sk[4], sk[3]) and #ns.ShareFriendNames() > 0
        if not (wantP or wantG or wantF) then return end
        if IsInInstance then
            local _, it = IsInInstance()
            if it == "pvp" or it == "arena" then return end
        end
        if ns.spotSaid[k] and now - ns.spotSaid[k] < 60 then return end
        if now - (ns.spotLast or -99) < (kind == "enemy" and 10 or 3) then return end
    end
    -- who, what, where
    local info = ((e.level and e.level > 0) and (" " .. e.level) or (e.level == -1 and " ??" or ""))
        .. (e.class and (" " .. e.class:sub(1, 1) .. e.class:sub(2):lower()) or "")
    local more = ""
    if kind == "stealth" and type(extra) == "string" and extra ~= "" then more = " (" .. extra .. ")" end
    if kind == "wanted" and type(extra) == "table" then
        local c = math.floor(tonumber(extra.copper) or 0)
        if c > 0 then
            local g, sv = math.floor(c / 10000), math.floor(c / 100) % 100
            more = " – " .. (g > 0 and (g .. "g") or "") .. (sv > 0 and ((g > 0 and " " or "") .. sv .. "s") or "")
                .. ((tonumber(extra.kills) or 1) > 1 and " a kill" or "")
        end
    end
    local function P(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local where = GetZoneText and P(GetZoneText()) or nil
    local map, x, y
    if ns.PlayerPos then map, x, y = ns.PlayerPos() end   -- (not "a and f()": that keeps only the first value)
    if map and x then where = (where or "") .. (" %d,%d"):format(math.floor(x * 100 + 0.5), math.floor(y * 100 + 0.5)) end
    local msg = "WatchX: " .. ns.SPOT_HEAD[kind] .. " – [" .. e.name .. "]" .. info
        .. (e.guild and (" <" .. e.guild .. ">") or "") .. more .. (where and where ~= "" and (" · " .. where) or "")
    local sent = false
    if force == "say" then sent = (ns.SendChat and ns.SendChat(msg:sub(1, 255), "SAY")) or sent end
    local sk = SHARE_KEYS[kind] or {}
    local toParty = (force == "party") or (not force and d.shareParty == true and ns.ShareWants(sk[1], false, sk[3]))
    local toGuild = (force == "guild") or (not force and d.shareGuild == true and ns.ShareWants(sk[1], sk[2], sk[3]))
    if toParty and IsInGroup and IsInGroup() then
        local chan = (IsInRaid and IsInRaid()) and "RAID" or "PARTY"
        if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) and not IsInGroup(LE_PARTY_CATEGORY_HOME) then chan = "INSTANCE_CHAT" end
        sent = (ns.SendChat and ns.SendChat(msg:sub(1, 255), chan)) or sent
    end
    if toGuild and IsInGuild and IsInGuild() then
        sent = (ns.SendChat and ns.SendChat(msg:sub(1, 255), "GUILD")) or sent
    end
    local toFriends = (force == "friends") or (not force and d.shareFriends == true and ns.ShareWants(sk[1], sk[4], sk[3]))
    if toFriends and ns.SendChat then
        for _, n in ipairs(ns.ShareFriendNames()) do sent = ns.SendChat(msg:sub(1, 255), "WHISPER", n) or sent end
    end
    if sent then
        ns.spotSaid[k], ns.spotLast = now, now
        ns.spotCount = (ns.spotCount or 0) + 1
        if ns.spotCount > 300 then   -- (an old list is cleared now and then)
            for key, t in pairs(ns.spotSaid) do if now - t >= 60 then ns.spotSaid[key] = nil end end
            ns.spotCount = 0
        end
    end
end
-- Someone's WatchX said it already (party, raid or guild): yours keeps quiet about that player for a minute.
do
    local hear = CreateFrame("Frame")
    for _, ev in ipairs({ "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_GUILD",
                          "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_WHISPER" }) do pcall(hear.RegisterEvent, hear, ev) end
    hear:SetScript("OnEvent", function(_, _, msg)
        if issecretvalue and msg ~= nil and issecretvalue(msg) then return end   -- (a hidden chat line: can't be read)
        if type(msg) ~= "string" or not msg:find("^WatchX: ") then return end   -- (no copy made of every line)
        local head, name = msg:match("^WatchX: (.-) – %[(.-)%]")
        if not (head and name) then return end
        for kind, h in pairs(ns.SPOT_HEAD) do
            if h == head then
                ns.spotSaid[name:lower() .. ":" .. kind] = GetTime()
                ns.spotCount = (ns.spotCount or 0) + 1   -- (what's heard counts too: the old ones are cleared as for your own)
                if ns.spotCount > 300 then
                    local now = GetTime()
                    for key, t in pairs(ns.spotSaid) do if now - t >= 60 then ns.spotSaid[key] = nil end end
                    ns.spotCount = 0
                end
            end
        end
    end)
end

-- A KOS player showed up: the KOS card always wins, with a sound.
function ns.OnKOS(e)
    if not db().nearby then return end
    local at = ns.Coords and ns.Coords()
    ns.Print("|cffff3030Kill on sight!|r " .. e.name .. (e.guild and (" <" .. e.guild .. ">") or "") .. " showed up"
        .. (at and (" |cffaaaaaain " .. (GetZoneText and GetZoneText() or "") .. " " .. at .. "|r") or "") .. ".")
    ns.AlertSound("kos")
    ns.ShowStealthToast(e, "kos")
end

-- A wanted player showed up: the WANTED card with the reward, and a sound.
function ns.OnWantedSeen(e, w)
    if not db().nearby then return end
    local rw = ns.WantedReward(w)
    local at = ns.Coords and ns.Coords()
    ns.Print("|cffffa000WANTED!|r " .. e.name .. " showed up"
        .. (at and (" |cffaaaaaain " .. (GetZoneText and GetZoneText() or "") .. " " .. at .. "|r") or "") .. "."
        .. (rw and (" The bounty is " .. rw .. (w.by and (", from " .. w.by) or "") .. ".") or (w.by and (" The bounty is from " .. w.by .. ".") or "")))
    ns.AlertSound("wanted")
    local function Card()   -- (waits until the fight is over when a card with a click is up)
        if not ns.ShowStealthToast(e, "wanted") then
            if toast then toast.queue = Card end
        elseif rw then
            toast.head:SetText("WANTED!  " .. rw)
        end
    end
    Card()
end

-- Bounty news for the Nearby header: the last 10, and how many you haven't looked at.
function ns.AddBountyNews(kind, who, reward, from, msg)
    ns.bountyNews = ns.bountyNews or {}
    table.insert(ns.bountyNews, { kind = kind, who = who, msg = msg or (tostring(who) .. " – " .. tostring(kind)), t = time() })
    while #ns.bountyNews > 10 do table.remove(ns.bountyNews, 1) end
    ns.bountyUnread = (ns.bountyUnread or 0) + 1
    if ns.RefreshUI then ns.RefreshUI() end
end
function ns.BountyNewsSeen()
    ns.bountyUnread = 0
    GameTooltip_Hide()
    if ns.RefreshUI then ns.RefreshUI() end
end

-- Bounty news as a card, like the stealth one: kind = bountyNew / bountyKill / bountyOwe / bountyPaid.
-- who: the wanted player; reward: shown in the head; from: small, top right (who posted it / who killed).
function ns.BountyCard(kind, who, reward, from, class)
    local k = TOAST_KINDS[kind]
    if not k then return false end
    local function Card()   -- (waits until the fight is over when a card with a click is up)
        if not ns.ShowStealthToast({ name = who or "?", class = class }, kind) then
            if toast then toast.queue = Card end
            return
        end
        toast.head:SetText(k.head .. (reward and ("   " .. reward) or ""))
        -- who did it / who posted it: on the name's line (in the corner it ran into the heading)
        toast.name:SetText((who or "?") .. (from and ("  |cffcccccc" .. from .. "|r") or ""))
        toast.hint:SetText("")
        PlaceToast()   -- as wide as the new lines need (on its own spot)
        toast.untilT = GetTime() + 9
        toast.bountyUntil = toast.untilT   -- a new-enemy card doesn't push it away
    end
    Card()
    if not toast then return false end
    ns.AlertSound("bounty")
    return true
end

-- A new enemy in the list: the red card (not more often than every few seconds).
local lastEnemyToast = 0
function ns.OnNewEnemy(e)
    if not db().nearby then return end
    ns.AlertSound("enemy")   -- (its own choice: works with the card off too)
    if db().newEnemyCard ~= true then return end
    if toast and toast:IsShown() and GetTime() < (toast.bountyUntil or 0) then return end
    local shownHead = toast and toast:IsShown() and toast.head:GetText()
    if GetTime() - lastEnemyToast < 3 or shownHead == TOAST_KINDS.stealth.head or shownHead == TOAST_KINDS.kos.head
            or (shownHead and shownHead:find("WANTED", 1, true)) then
        return   -- a stealth or KOS card is more important: let it stay
    end
    lastEnemyToast = GetTime()
    ns.ShowStealthToast(e, "enemy")
end

-- See them sooner: enemy nameplates out to the farthest the game allows – a nameplate is where WatchX sees an enemy
-- first (Forever has no combat log). Each value asked is read back: the game keeps what it takes (its own
-- limit). Off: what it was before. Out of a fight only (the game's rule for nameplate settings): else after it.
function ns.FarPlates()
    local d = db()
    if not (d and GetCVar and SetCVar) then return end
    if InCombatLockdown() then
        ns.farLater = ns.farLater or CreateFrame("Frame")
        ns.farLater:RegisterEvent("PLAYER_REGEN_ENABLED")
        ns.farLater:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); ns.Safe("far plates", ns.FarPlates) end)
        return
    end
    local function Now() return tonumber(GetCVar("nameplateMaxDistance")) end
    local cur = Now()
    if d.plateFar ~= false then
        if d.plateFarWas == nil and cur then d.plateFarWas = cur end
        local best = cur or 0
        for _, v in ipairs({ 100, 80, 60, 50, 41 }) do
            if v <= best then break end
            pcall(SetCVar, "nameplateMaxDistance", tostring(v))
            local got = Now() or 0
            if got > best then best = got end
            if got >= v then break end   -- (taken as asked)
        end
        if best > 0 and Now() ~= best then pcall(SetCVar, "nameplateMaxDistance", tostring(best)) end
    elseif d.plateFarWas then
        pcall(SetCVar, "nameplateMaxDistance", tostring(d.plateFarWas))
        d.plateFarWas = nil
    end
    ns.plateYards = Now()
end

-- /wx cards: the KOS, WANTED and stealth cards one after the other (made-up names), and what the game has let
-- WatchX see this session – to tell "nobody came" from "it can't see them".
function ns.CardsTest()
    local d, s = db(), ns.cardSeen or {}
    local function OnOff(v) return v and "|cff40ff40on|r" or "|cffff4040off|r" end
    local plates = not GetCVar or GetCVar("nameplateShowEnemies") == "1"
    ns.Print("A card for every enemy is " .. OnOff(d.newEnemyCard == true) .. ", KOS alert " .. OnOff(d.kosAlert ~= false)
        .. ", WANTED alert " .. OnOff(d.wantedAlert ~= false) .. " and Stealth warning " .. OnOff(d.stealthWarn ~= false) .. ".")
    ns.Print("The Enemies list is " .. OnOff(d.nearby) .. (d.nearby and "." or ", and the cards need it. Type /wx nearby on.")
        .. (plates and (" Enemy nameplates show out to " .. tostring(GetCVar and GetCVar("nameplateMaxDistance") or "?") .. " yd.")
            or " |cffffd100Enemy nameplates are off|r (V), so only your target and mouseover are seen."))
    local function Names(t) return (t and #t > 0) and (" (" .. table.concat(t, ", ") .. ")") or "" end
    ns.Print(("This session: %d enemy players seen, %d on KOS%s, %d WANTED%s and %d stealths.%s"):format(
        s.enemies or 0, s.kos and #s.kos or 0, Names(s.kos), s.wanted and #s.wanted or 0, Names(s.wanted),
        s.stealth or 0, ((s.stealthPlate or 0) + (s.stealthBuff or 0)) > 0 and (" " .. (s.stealthBuff or 0) .. " were seen by their buff and "
            .. (s.stealthPlate or 0) .. " after a hidden cast.") or ""))
    ns.Print(("The game reported %d casts around you. In %d the spell was hidden, and in %d it was read from the cast instead."):format(s.casts or 0, s.hidden or 0, s.fromGuid or 0)
        .. ((s.casts or 0) == 0 and " |cffaaaaaaWith none, a stealth is seen by its buff instead.|r" or ""))
    -- what can be read of an enemy's cast: its spell plainly, from the cast's GUID, or nothing – out of a fight and in one
    local function Row(w) return ("%d showed their spell, %d had it read from the cast and %d kept it hidden"):format(s["plain" .. w] or 0, s["guid" .. w] or 0, s["hidden" .. w] or 0) end
    ns.Print("Of the casts out of a fight, " .. Row("Calm") .. ". In a fight, " .. Row("Fight") .. ".")
    local by = s.tricksBy or {}   -- (their potions and cooldowns: how each was seen)
    ns.Print(("Enemy potions and cooldowns seen: %d from their casts, %d from buffs they gained, %d already on them when their nameplate showed, %d from debuffs on you and your group, %d from a stun, fear or silence on you and %d from an interrupt on you.")
        :format(by.cast or 0, by.buff or 0, by.scan or 0, by.debuff or 0, by.cc or 0, by.interrupt or 0))
    -- what's missed: their auras with the spell hidden, and those already on them with the time hidden (a guessed start)
    local h = s.auraHidden or {}
    ns.Print(("Missed: the game hid the spell of %d buffs they gained, %d already on them when their nameplate showed and %d of their debuffs on you and your group. %d already on them had their time hidden, so when they were used is a guess.")
        :format(h.buff or 0, h.scan or 0, h.debuff or 0, s.auraNoTime or 0))
    local list = {   -- (all four: the new enemy's too, switched on or off)
        { "enemy", { name = "Example Mage", class = "MAGE", level = 60, sample = true } },
        { "kos", { name = "Example Rogue", class = "ROGUE", level = 60, guild = "Example Guild", sample = true } },
        { "wanted", { name = "Example Warrior", class = "WARRIOR", level = 58, sample = true }, "WANTED!  50g" },
        { "stealth", { name = "Example Druid", class = "DRUID", level = 60, sample = true } },
    }
    for i, c in ipairs(list) do
        local function Show()
            if not ns.ShowStealthToast(c[2], c[1]) then return end
            if c[3] then toast.head:SetText(c[3]) end
            toast.untilT = GetTime() + 3
            ns.AlertSound(c[1])
        end
        if i == 1 then Show() else C_Timer.After((i - 1) * 3.5, Show) end
    end
end

-- The help label while unlocked: above the warning card when it sits on the list, else above the list.
function ns.NearbyLabel()
    if not (nbLabel and nb) then return end
    if toast and toast:IsShown() then PlaceToast() end
    local top = (toast and toast:IsShown() and toast.docked) and toast or nb
    if nb.attached then
        nbLabel:Hide()   -- it moves and grows with the mini bar: the mini bar's label says how
    else
        nbLabel:Set(top, "|cffffd100Enemies|r · drag to move · right edge: width · bottom edge: text size (" .. Pct(nb:GetScale() or 1) .. ")")
    end
end

function ns.NearbyMove(on)
    if not nb or InCombatLockdown() then return end
    if not on then   -- a drag still going (a fight starts): stopped while that's still allowed
        for _, f in ipairs({ nb, toast or false }) do
            if f and f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
        end
    end
    ShowGrips(nb, on and db().nearby and not nb.attached)
    nb:EnableMouseWheel((on and not nb.attached) and true or false)   -- attached: sized with the mini bar
    if on and db().nearby then
        nbLabel = nbLabel or MakeLabel("WatchXNearbyLabel")
        RefreshNearby()
        -- the warning card too: on top of the list, or (not docked) at its own spot, with its own label
        local docked = db().warnDock == true
        ns.ShowStealthToast({ sample = true, class = "ROGUE",
            name = docked and "Warnings show here, on the list" or "Example Rogue  60 Rogue" })
        ns.NearbyLabel()
        if not docked then
            toastLabel = toastLabel or MakeLabel("WatchXToastLabel")
            toastLabel:Set(toast, "|cffffd100Warnings|r (stealth, KOS, new enemy) · drag to move")
        elseif toastLabel then
            toastLabel:Hide()
        end
    else
        if nbLabel then nbLabel:Hide() end
        if toastLabel then toastLabel:Hide() end
        if not nb.attached then SavePoint(nb, "nearbyPoint") end
        if toast and toast.sample then toast:Hide(); toast.sample = nil end
        RefreshNearby()
    end
end

-- ---------------------------------------------------------------- grid and snapping (while unlocked)
-- A faint grid over the screen while unlocked; a dropped bar snaps to the other WatchX bars (lined up,
-- or right under/over/next to them), to the middle of the screen, or to the grid.
local GRID, SNAP, GAP = 32, 10, 2
local grid

function ns.ShowGrid(on)
    if not on then
        if grid then grid:Hide() end
        return
    end
    if not grid then
        grid = CreateFrame("Frame", "WatchXGrid", UIParent)
        grid:SetAllPoints(UIParent)
        grid:SetFrameStrata("BACKGROUND")
        grid:EnableMouse(false)
        local W, H = UIParent:GetWidth(), UIParent:GetHeight()
        local cx, cy = W / 2, H / 2
        local function line(vertical, pos, center)
            local t = grid:CreateTexture(nil, "BACKGROUND")
            if center then t:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.45)
            else t:SetColorTexture(1, 1, 1, 0.07) end
            if vertical then
                t:SetPoint("TOPLEFT", grid, "TOPLEFT", pos, 0)
                t:SetPoint("BOTTOMLEFT", grid, "BOTTOMLEFT", pos, 0)
                t:SetWidth(center and 2 or 1)
            else
                t:SetPoint("BOTTOMLEFT", grid, "BOTTOMLEFT", 0, pos)
                t:SetPoint("BOTTOMRIGHT", grid, "BOTTOMRIGHT", 0, pos)
                t:SetHeight(center and 2 or 1)
            end
        end
        -- lines out from the middle, so the middle lines are always there
        for x = cx % GRID, W, GRID do line(true, x, math.abs(x - cx) < 1) end
        for y = cy % GRID, H, GRID do line(false, y, math.abs(y - cy) < 1) end
    end
    grid:Show()
end

-- left, top, right, bottom of a frame in UIParent units (one inside another bar: by its scale against UIParent's)
local function Rect(f)
    local l, t, r, b = f:GetLeft(), f:GetTop(), f:GetRight(), f:GetBottom()
    if not (l and t and r and b) then return end
    local sc = f:GetScale() or 1
    if f.GetParent and f:GetParent() ~= UIParent and f.GetEffectiveScale and UIParent.GetEffectiveScale then
        local e, u = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
        if e and u and u > 0 then sc = e / u end
    end
    return l * sc, t * sc, r * sc, b * sc
end

do   -- (its own block: UI.lua's main chunk is at Lua's 200 locals)
-- The action buttons you can see – the game's, Bartender's, Dominos', ElvUI's: { left, top, right, bottom } each
local BAR_BUTTONS = { { "ActionButton", 12 }, { "MultiBarBottomLeftButton", 12 }, { "MultiBarBottomRightButton", 12 },
    { "MultiBarRightButton", 12 }, { "MultiBarLeftButton", 12 }, { "MultiBar5Button", 12 }, { "MultiBar6Button", 12 },
    { "MultiBar7Button", 12 }, { "StanceButton", 10 }, { "PetActionButton", 10 }, { "BT4Button", 180 },
    { "DominosActionButton", 180 } }
local function BarButtons(skip)
    local out = {}
    local function add(o)
        if type(o) == "table" and o ~= skip and o.IsVisible and o:IsVisible() then
            local l, t, r, b = Rect(o)
            if l and r - l >= 12 then out[#out + 1] = { l, t, r, b } end
        end
    end
    -- (each 12 whose first button isn't there: none of them asked for)
    for _, g in ipairs(BAR_BUTTONS) do
        for s0 = 1, g[2], 12 do
            if _G[g[1] .. s0] then for i = s0, math.min(g[2], s0 + 11) do add(_G[g[1] .. i]) end end
        end
    end
    for bar = 1, 15 do if _G["ElvUI_Bar" .. bar .. "Button1"] then for i = 1, 12 do add(_G["ElvUI_Bar" .. bar .. "Button" .. i]) end end end
    return out
end
-- A WatchX button let go near one of your action buttons takes its size and a place in its grid: onto it (an empty
-- slot), else beside it in its row or column, as far off as the bar's own buttons are. True if it did; scaleKey:
-- where its size is kept.
function ns.SnapToButtons(f, scaleKey)
    local l, t, r, b = Rect(f)
    if not l then return false end
    local cx, cy = (l + r) / 2, (t + b) / 2
    local list = BarButtons(f)
    local near, nd
    for _, o in ipairs(list) do
        local d = math.max(math.abs((o[1] + o[3]) / 2 - cx), math.abs((o[2] + o[4]) / 2 - cy))
        if not nd or d < nd then near, nd = o, d end
    end
    if not near then return false end
    local bl, bt, br, bb = near[1], near[2], near[3], near[4]
    local bw, bh = br - bl, bt - bb
    if nd > math.max(bw, bh) * 1.5 then return false end   -- (not near one: lined up with WatchX's own then)
    -- the bar's spacing: to the closest button in its row, and in its column
    local gx, gy
    for _, o in ipairs(list) do
        if o ~= near and math.abs(o[2] - bt) < 2 then
            local g = (o[1] >= br - 1) and (o[1] - br) or (bl >= o[3] - 1) and (bl - o[3]) or nil
            if g and g < bw and (not gx or g < gx) then gx = g end
        end
        if o ~= near and math.abs(o[1] - bl) < 2 then
            local g = (o[4] >= bt - 1) and (o[4] - bt) or (bb >= o[2] - 1) and (bb - o[2]) or nil
            if g and g < bh and (not gy or g < gy) then gy = g end
        end
    end
    gx = math.max(0, gx or gy or GAP); gy = math.max(0, gy or gx or GAP)
    local base = f:GetWidth() or 0
    if base <= 0 then return false end
    local sc = ClampScale(bw / base)
    if scaleKey then db()[scaleKey] = sc end
    f:SetScale(sc)
    local w, h = base * sc, (f:GetHeight() or base) * sc
    local dx, dy = cx - (bl + br) / 2, cy - (bt + bb) / 2
    local x, y
    if math.abs(dx) < bw / 2 and math.abs(dy) < bh / 2 then x, y = bl, bt                  -- onto it
    elseif math.abs(dx) >= math.abs(dy) then x, y = dx > 0 and (br + gx) or (bl - gx - w), bt   -- beside it
    else x, y = bl, dy > 0 and (bt + gy + h) or (bb - gy) end                                  -- over or under it
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / sc, y / sc)
    return true
end
-- Your action buttons' size and spacing, as on screen (the first one seen with a neighbour in its row – the main bar
-- first): width, height, the gap between two, and every button's { left, top, right, bottom }. WatchX's own rows of
-- buttons (Gear & trinkets) take it, so they line up with them.
function ns.ActionGrid()
    -- (asked many times as the gear bars are laid out: the bars read once that frame)
    local m = ns.gridMemo
    if m and m.at == GetTime() then return m[1], m[2], m[3], m[4] end
    ns.gridMemo = { at = GetTime() }
    local bw, bh, gx, list = ns.ActionGridNow()
    ns.gridMemo[1], ns.gridMemo[2], ns.gridMemo[3], ns.gridMemo[4] = bw, bh, gx, list
    return bw, bh, gx, list
end
function ns.ActionGridNow()
    local list = BarButtons(nil)
    for _, a in ipairs(list) do
        local bw, bh = a[3] - a[1], a[2] - a[4]
        local gx
        for _, o in ipairs(list) do
            if o ~= a and math.abs(o[2] - a[2]) < 2 and o[1] >= a[3] - 1 then
                local g = o[1] - a[3]
                if g < bw and (not gx or g < gx) then gx = g end
            end
        end
        if gx and bw >= 16 then return bw, bh, math.max(0, gx), list end
    end
end
end

-- every WatchX element you can move: each lines up with the others on screen (and they with it)
local SNAP_NAMES = { "WatchXMini", "WatchXNearby", "WatchXStealthToast", "WatchXAlertSpot", "WatchXLeveling", "WatchXXPBar",
    "WatchXEating", "WatchXFarm", "WatchXCombatText", "WatchXSwing", "WatchXCastBar", "WatchXCdPulse", "WatchXRange", "WatchXShield", "WatchXLowHP", "WatchXPorts",
    "WatchXKillingBlow", "WatchXPotionAlert", "WatchXGrounding", "WatchXProc", "WatchXProc2", "WatchXProc3", "WatchXRebuff", "WatchXDispels", "WatchXPlanBar", "WatchXResources", "WatchXSeals", "WatchXSell",
    "WatchXFlowIn", "WatchXFlowOut", "WatchXFlowNote", "WatchXDruidMana", "WatchXEnemyCds", "WatchXGearBar", "WatchXGearTrinkets", "WatchXGearAll", "WatchXGearSetBar", "WatchXGearRacials",
    "WatchXWhisperNote", "WatchXChatButton", "WatchXRezTimer", "WatchXQuestList", "WatchXQuestArrow",
    "WatchXBGCalls", "WatchXBGWin", "WatchXBGEnemies", "WatchXBGEnemyGrid", "WatchXAV" }   -- (not the invite timer or the flag carriers: fixed to the game's own)
function ns.SnapAdd(f) ns.snapFrames = ns.snapFrames or {}; ns.snapFrames[#ns.snapFrames + 1] = f end
-- f and the ones hung on it to go as one (the gear bars: racials by your trinkets …, straight or through another):
-- where they stand together on screen – what lines up, and goes to the middle, is all of them. And which they are
function ns.GroupRect(f)
    local l, t, r, b = Rect(f)
    if not l then return nil end
    local group, grew = { [f] = true }, true
    while grew do
        grew = false
        for o in pairs(ns.pointFrames) do
            if not group[o] and o.wxGroup and o.IsShown and o:IsShown() then
                for i = 1, (o.GetNumPoints and o:GetNumPoints() or 0) do
                    local _, rel = o:GetPoint(i)
                    if rel and group[rel] then
                        group[o], grew = true, true
                        local ol, ot, orr, ob = Rect(o)
                        if ol then l, t, r, b = math.min(l, ol), math.max(t, ot), math.max(r, orr), math.min(b, ob) end
                        break
                    end
                end
            end
        end
    end
    return l, t, r, b, group
end
function ns.Snap(f)
    local fl, ft = Rect(f)
    local l, t, r, b, group = ns.GroupRect(f)   -- (with what hangs on it: lined up as one)
    if not l then return end
    local w, h = r - l, t - b
    local others, seen = {}, {}
    -- (one hung on the one you move goes with it: not a place to line up with)
    local function HungOn(o)
        for i = 1, (o.GetNumPoints and o:GetNumPoints() or 0) do
            local _, rel = o:GetPoint(i)
            if rel == f then return true end
        end
        return false
    end
    -- (false for one not made yet: a hole would end the list there, and those after it not lined up with)
    local list = { mini or false, nb or false, toast or false, alertSpot or false, ns.levelFrame or false }
    for _, n in ipairs(SNAP_NAMES) do list[#list + 1] = _G[n] or false end
    for _, o in ipairs(ns.snapFrames or {}) do list[#list + 1] = o end
    for _, o in ipairs(list) do
        if o and not seen[o] and o ~= f and o.IsShown and o:IsShown() and (o ~= nb or not nb.attached) and (o ~= mini or mini.visible)
            and not (o == toast and toast.docked) and not HungOn(o) and not group[o] then
            seen[o] = true
            local ol, ot, orr, ob = Rect(o)
            if ol then others[#others + 1] = { ol, ot, orr, ob } end
        end
    end
    -- the best x for the left edge and the best y for the top edge, each within SNAP
    local bestX, dX, bestY, dY = nil, SNAP + 1, nil, SNAP + 1
    local function tryX(newLeft) local d = math.abs(newLeft - l); if d < dX then bestX, dX = newLeft, d end end
    local function tryY(newTop) local d = math.abs(newTop - t); if d < dY then bestY, dY = newTop, d end end
    for _, o in ipairs(others) do
        local ol, ot, orr, ob = o[1], o[2], o[3], o[4]
        tryX(ol); tryX(orr - w); tryX((ol + orr) / 2 - w / 2)      -- lined up: left, right, centre
        tryX(orr + GAP); tryX(ol - GAP - w)                      -- next to it
        tryY(ot); tryY(ob + h)                                    -- lined up: top, bottom
        tryY(ob - GAP); tryY(ot + GAP + h)                        -- under it, over it
    end
    local W = UIParent:GetWidth()
    tryX(W / 2 - w / 2)                                           -- the middle of the screen
    if not bestX then tryX(math.floor(l / GRID + 0.5) * GRID) end -- the grid
    if not bestY then tryY(math.floor(t / GRID + 0.5) * GRID) end
    if not (bestX or bestY) then return end
    local sc = f:GetScale() or 1
    f:ClearAllPoints()   -- (the group's edge where it's best: f as far from it as it was)
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (fl + (bestX or l) - l) / sc, (ft + (bestY or t) - t) / sc)
end

-- "To the middle" (unlocked): what you've moved, back in the middle of the screen – after a new resolution or UI
-- scale it all sat off to one side by the same amount (kept against the bottom left corner then). How far: the
-- column most of them stand in (the biggest group lined up within 50 px), off the middle. Everything you've moved
-- goes back by that – the ones off to the side keep their place beside the column – and those then within 30 px
-- of the middle go exactly to it. Ones never moved stand where they always did (the middle); ones hung on another
-- frame (the list under the mini bar, the docked card) go with it.
function ns.CenterLayout()
    if InCombatLockdown() then return 0 end
    local W, list = UIParent:GetWidth(), {}
    for f, key in pairs(ns.pointFrames) do
        if f.IsShown and f:IsShown() and f ~= lockBar then
            local p, rel = f:GetPoint()
            local l, t, r, b, group = ns.GroupRect(f)   -- (with what hangs on it: its middle the group's)
            if p and (rel == nil or rel == UIParent) and l then
                list[#list + 1] = { f = f, key = key, cx = (l + r) / 2, moved = db()[key] ~= nil, group = group }
            end
        end
    end
    local offs = {}
    for _, e in ipairs(list) do if e.moved then offs[#offs + 1] = e.cx - W / 2 end end
    table.sort(offs)
    local dx, best = 0, 0
    for a = 1, #offs do   -- the biggest group within 50 px of each other: its middle one
        local z = a
        while offs[z + 1] and offs[z + 1] - offs[a] <= 50 do z = z + 1 end
        if z - a + 1 > best then best, dx = z - a + 1, offs[math.floor((a + z) / 2)] end
    end
    local moved = 0
    for _, e in ipairs(list) do
        local new = e.moved and (e.cx - dx) or e.cx
        if math.abs(new - W / 2) <= 30 then new = W / 2 end
        local shift = new - e.cx
        if math.abs(shift) >= 0.5 then
            local sc = e.f:GetScale() or 1
            local p, _, rp, x, y = e.f:GetPoint()
            e.f:ClearAllPoints()
            e.f:SetPoint(p, UIParent, rp or p, (x or 0) + shift / sc, y or 0)
            moved = moved + 1
            SavePoint(e.f, e.key)
            for o in pairs(e.group or {}) do   -- (those hung on it came along: their places on screen too)
                if o ~= e.f and ns.pointFrames[o] then SavePoint(o, ns.pointFrames[o]) end
            end
        elseif e.moved then
            SavePoint(e.f, e.key)   -- (kept the new way from now on)
        end
    end
    if ns.PlaceCard then ns.PlaceCard() end
    if ns.RefreshUI then ns.RefreshUI() end
    ns.Print(moved > 0 and (moved .. (moved == 1 and " frame" or " frames") .. " moved to the middle.") or "Everything is in the middle already.")
    return moved
end

-- Unlocked, right-click any of them: its name, Hide (where it can be switched off – back from the settings) and
-- Settings… (its own page). The swing & wand timer and the cast bar have their own (a bar each to hide).
do
    local function Off(key, refresh) return function() db()[key] = false; if refresh then ns.Safe("hide", refresh) end end end
    local MENUS = {
        WatchXMini = { "Mini bar", "alerts", own = true, extra = { "Normal size", function()   -- (its own click: not hooked)
            db().miniScale, db().miniWidth = nil, nil
            SetScaleKeepTop(mini, 1)
            SavePoint(mini, "miniPoint")
            RefreshMini()
            ns.UpdateChatLogPrompt()
        end } },
        WatchXNearby = { "Enemies list", "enemies", function() ns.SetNearby(false) end },
        WatchXStealthToast = { "Warning cards", "enemies" },
        WatchXAlertSpot = { "Alert", "alerts", own = true, extra = { "Normal size", function() if ns.AlertNormalSize then ns.AlertNormalSize() end end } },
        WatchXLeveling = { "XP boosts", "level", Off("levelHelper", function() if ns.RefreshLevel then ns.RefreshLevel() end end) },
        WatchXXPBar = { "XP bar", "level", Off("xpBar", function() if ns.RefreshXPBar then ns.RefreshXPBar() end end) },
        WatchXQuestList = { "Quests on screen", "level", Off("questList", function() if ns.RefreshQuestList then ns.RefreshQuestList() end end) },
        WatchXQuestArrow = { "Quest arrow", "level", Off("questArrow", function() if ns.QuestList then ns.QuestList.Arrow() end end) },
        WatchXEating = { "Eating, drinking & camp", "main", function()   -- (all three: the food, Well Fed, the camp)
            db().eatTimer, db().eatFedTimer, db().campTimer = false, false, false
            if ns.RefreshEating then ns.Safe("hide", ns.RefreshEating) end
        end },
        WatchXFarm = { "Farm bar", "journal", Off("farmBar", function() if ns.Farm then ns.Farm.Stop(true) end end) },
        WatchXCombatText = { "+Combat / -Combat", "flow", Off("combatText") },
        WatchXRange = { "Range", "range", Off("plateRange", function() if ns.StartRange then ns.StartRange() end end) },
        WatchXShield = { "Shield", "shield", Off("shieldBar", function() if ns.UpdateShield then ns.UpdateShield() end end) },
        WatchXSeals = { "Seals", "seals", Off("seals", function() if ns.Seals then ns.Seals.Update() end end) },
        WatchXLowHP = { "Low health", "main", Off("lowHp", function() if ns.UpdateLowHP then ns.UpdateLowHP() end end),
            extra = { function()
                if db().lowHpStyle == "text" then return "Show as an icon" end
                return "Show as text  |cffa0a0a0(LOW HEALTH 18%)|r"
            end, function()
                if ns.LowHPStyle then ns.LowHPStyle(db().lowHpStyle == "text" and "icon" or "text") end
            end } },
        WatchXPorts = { "Teleports & portals", "main", Off("portsButton", function() if ns.RefreshPorts then ns.RefreshPorts() end end) },
        WatchXKillingBlow = { "Killing blow", "flow", Off("kbSplash") },
        WatchXGrounding = { "Grounding Totem", "plates", function()
            db().grounding = false
            ns.Grounding.Move(false); ns.Grounding.Changed()
        end },
        WatchXPotionAlert = { "Potion alert", "plates", function()
            db().potionAlert = false
            ns.PotionAlerts.Move(false); ns.PotionAlerts.Changed()
        end },
        WatchXRezTimer = { "Resurrection timer", "bg", Off("rezTimer", function() if ns.Rez then ns.Rez.Check() end end) },
        WatchXBGEnemies = { "Enemy team", "bg", Off("bgEnemies", function() if ns.BGE then ns.BGE.Refresh() end end) },
        WatchXBGEnemyGrid = { "Enemy grid", "bg", Off("bgEnemyGrid", function() if ns.BGE then ns.BGE.GridRefresh() end end) },
        WatchXAV = { "Alterac Valley", "bg", Off("bgAvStatus", function() if ns.AV then ns.AV.Refresh() end end) },
        WatchXBGCalls = { "Battleground call-outs", "bg", function() if ns.BG then ns.BG.CallsOff() end end },
        WatchXBGWin = { "Win timer", "bg", Off("bgWinTimer", function() if ns.BG then ns.BG.Refresh() end end) },
        WatchXSell = { "Portal seller", "sell", Off("sellOn", function() if ns.Sell then ns.Sell.SetSelling(false, true) end end) },
        WatchXProc = { "Class procs", "procs", Off("procs") },
        WatchXProc2 = { "Class procs", "procs", Off("procs") },
        WatchXProc3 = { "Buffs & procs", "procs", Off("procBuffs", function() if ns.ProcScan then ns.ProcScan() end; if ns.ProcLayout then ns.ProcLayout() end end) },
        WatchXRebuff = { "Rebuff icons", "rebuff", Off("rebuffOn") },
        WatchXDispels = { "Dispels", "flow", Off("dispels") },
        WatchXDruidMana = { "Mana in forms", "resources", Off("druidMana", function() if ns.RefreshResources then ns.RefreshResources() end end) },
        WatchXFlowIn = { "Combat text", "flow", Off("flowOn", function() if ns.Flow then ns.Flow.Refresh() end end) },
        WatchXFlowOut = { "Combat text", "flow", Off("flowOn", function() if ns.Flow then ns.Flow.Refresh() end end) },
        WatchXFlowNote = { "Combat text", "flow", Off("flowOn", function() if ns.Flow then ns.Flow.Refresh() end end) },
        WatchXCdPulse = { "Cooldown ready", "procs", Off("cdPulse", function() if ns.RefreshCdPulse then ns.RefreshCdPulse() end end) },
        WatchXEnemyCds = { "Enemy cooldowns", "enemycds", Off("enemyCds", function() if ns.EnemyCds then ns.EnemyCds.Paint() end end) },
        WatchXGearBar = { "Gear bar", "gear", Off("gearBar", function() if ns.Gear then ns.Gear.Move(true) end end) },
        WatchXGearTrinkets = { "Trinkets you wear", "gear", Off("gearActive", function() if ns.Gear then ns.Gear.Move(true) end end) },
        WatchXGearAll = { "All your trinkets", "gear", Off("gearAll", function() if ns.Gear then ns.Gear.Move(true) end end) },
        WatchXGearSetBar = { "Gear sets", "gear", Off("gearSets", function() if ns.Gear then ns.Gear.Move(true) end end) },
        WatchXGearRacials = { "Racials", "gear", Off("gearRacial", function() if ns.Gear then ns.Gear.Move(true) end end) },
        WatchXWhisperNote = { "Whisper note", "whispers", Off("whispersNote", function() if WatchXWhisperNote then WatchXWhisperNote:Hide() end end) },
        WatchXChatButton = { "Chat button", "whispers", Off("whispersButton", function() if ns.Whispers then ns.Whispers.RefreshButton() end end) },
        WatchXPlanBar = { "PvP planner bar", "planner", Off("planBar", function() if ns.RefreshPlanBar then ns.RefreshPlanBar() end end) },
        WatchXResources = { "Health & power", "resources", Off("resBar", function() if ns.RefreshResources then ns.RefreshResources() end end),
            extra = { function()
                if db().resOrder == "mp" then return "Put health on top" end
                return "Put " .. (ns.Res and ns.Res.PowerWord and ns.Res.PowerWord() or "Mana"):lower() .. " on top"
            end, function()
                db().resOrder = db().resOrder ~= "mp" and "mp" or nil
                if ns.RefreshResources then ns.RefreshResources() end
            end } },
    }
    ns.MOVE_MENUS = MENUS
    -- this one's middle on the screen's middle – as high as it is
    -- its middle on the screen's, as high as it is. Bars hung together (the racials by your trinkets …) go as one: the
    -- one they hang on moves, and the middle is the whole group's, not the clicked bar's alone
    function ns.CenterOne(f)
        if not f or InCombatLockdown() then return end
        for _ = 1, 6 do   -- (hung on another of the group: that one moves)
            local _, on = f:GetPoint()
            if f.wxGroup and on and on ~= UIParent and on.wxGroup then f = on else break end
        end
        local l, t, r, b, group = ns.GroupRect(f)
        local p, rel, rp, x, y = f:GetPoint()
        if not (l and p) or (rel and rel ~= UIParent) then return end
        local shift = UIParent:GetWidth() / 2 - (l + r) / 2
        f:ClearAllPoints()
        f:SetPoint(p, UIParent, rp or p, (x or 0) + shift / (f:GetScale() or 1), y or 0)
        local key = ns.pointFrames[f]
        if key then SavePoint(f, key) end
        for o in pairs(group or {}) do   -- (those hung on it came along: their places on screen kept too)
            if o ~= f and ns.pointFrames[o] then SavePoint(o, ns.pointFrames[o]) end
        end
        if ns.PlaceCard then ns.PlaceCard() end
    end
    function ns.MoveMenu(f)
        local m = f and f.GetName and MENUS[f:GetName() or ""]
        if not m then return end
        local items = { { "Centre on screen  |cffa0a0a0(same height)|r", function() ns.CenterOne(f) end } }
        if m.extra then   -- (its words can be a function: said as things are now)
            items[#items + 1] = { type(m.extra[1]) == "function" and m.extra[1]() or m.extra[1], m.extra[2] }
        end
        if m[3] then
            -- its name in lower case after "Hide" – but XP, PvP and +Combat stay as they are
            local first, rest = m[1]:match("^(%u%l+)(.*)$")
            local name = (first and not rest:match("^%a")) and (first:lower() .. rest) or m[1]
            items[#items + 1] = { "Hide " .. name .. "  |cffa0a0a0(undo in Settings)|r", function()
                m[3]()
                -- (a fight begun with the menu open: its secure buttons can't be hidden now – switched off, it goes
                -- when the fight's over)
                if not InCombatLockdown() then f:Hide() end
                if ns.RefreshUI then ns.RefreshUI() end
            end }
        end
        items[#items + 1] = { "Settings…", function() ns.OpenWindow(m[2]) end }
        ns.ShowMenu(f, m[1], items)
    end
    -- a click (the mouse didn't move between down and up), not a drag
    function ns.MoveDown(self) local x, y = GetCursorPosition() self.wxDown = { x or 0, y or 0 } end
    function ns.MoveClicked(self)
        local d = self.wxDown
        self.wxDown = nil
        if not d then return false end
        local x, y = GetCursorPosition()
        return math.abs((x or 0) - d[1]) < 5 and math.abs((y or 0) - d[2]) < 5
    end
    -- its settings page (unlocked, clicked)
    function ns.MoveSettings(f)
        local m = f and f.GetName and MENUS[f:GetName() or ""]
        if m then ns.OpenWindow(m[2]) end
    end
    -- Unlocked, one group at a time (Show on the Lock bar): the bars of the other parts of WatchX fade right down and
    -- let the mouse through. The groups are the settings pages the bars belong to. A light ticker while one group shows
    -- (some bars set their own look again as they refresh); all of them back on Lock.
    local OWN_GROUP = { WatchXSwing = "swing", WatchXCastBar = "castbar", WatchXMini = "alerts" }
    local layer, layerTicker, faded = "all", nil, {}
    local FADED = 0.12
    function ns.MoveGroupOf(f)
        local n = f and f.GetName and f:GetName() or ""
        if MENUS[n] then return MENUS[n][2] end
        if OWN_GROUP[n] then return OWN_GROUP[n] end
        if n:find("^WatchXRebuff") then return "rebuff" end
        return nil
    end
    -- every bar that can be moved and is up now
    function ns.MoveFrames()
        local out, seen = {}, {}
        local list = { mini or false, nb or false, toast or false, alertSpot or false, ns.levelFrame or false }   -- (no holes)
        for _, n in ipairs(SNAP_NAMES) do list[#list + 1] = _G[n] or false end
        for _, o in ipairs(ns.snapFrames or {}) do list[#list + 1] = o end
        for _, o in ipairs(list) do
            if o and not seen[o] and o.IsShown and o:IsShown() and ns.MoveGroupOf(o) then seen[o] = true; out[#out + 1] = o end
        end
        return out
    end
    function ns.MoveLayer() return layer end
    -- the choices: all of them, then each group with bars up now (how many)
    function ns.MoveLayers()
        local n, keys = {}, {}
        for _, f in ipairs(ns.MoveFrames()) do
            local g = ns.MoveGroupOf(f)
            if not n[g] then n[g] = 0; keys[#keys + 1] = g end
            n[g] = n[g] + 1
        end
        local function title(g) return (ns.PageTitle and ns.PageTitle(g)) or g end
        table.sort(keys, function(a, b) return title(a) < title(b) end)
        local opts = { { "all", "Everything" } }
        for _, g in ipairs(keys) do opts[#opts + 1] = { g, title(g), n[g] .. (n[g] == 1 and " bar" or " bars") } end
        if layer ~= "all" and not n[layer] then opts[#opts + 1] = { layer, title(layer) } end
        return opts
    end
    local function Restore(f)
        local st = faded[f]
        if not st then return end
        faded[f] = nil
        f:SetAlpha(st.a or 1)
        if st.m ~= nil then f:EnableMouse(st.m) end
        if st.w ~= nil and f.EnableMouseWheel then f:EnableMouseWheel(st.w) end
    end
    function ns.ApplyMoveLayer()
        for _, f in ipairs(ns.MoveFrames()) do
            if layer ~= "all" and ns.MoveGroupOf(f) ~= layer then
                if not faded[f] then
                    faded[f] = { a = f:GetAlpha(), m = f.IsMouseEnabled and f:IsMouseEnabled(),
                        w = f.IsMouseWheelEnabled and f:IsMouseWheelEnabled() }
                end
                if f:GetAlpha() ~= FADED then f:SetAlpha(FADED) end
                f:EnableMouse(false)
                if f.EnableMouseWheel then f:EnableMouseWheel(false) end
            else
                Restore(f)
            end
        end
        for f in pairs(faded) do if not (f:IsShown() and layer ~= "all") then Restore(f) end end
        local on = ns.LabelsOn()   -- (their names over them, when shown: faded with them)
        for _, l in ipairs(ns.moveLabels) do
            local _, rel = l:GetPoint()
            l:SetAlpha(on and ((rel and faded[rel]) and FADED or 1) or 0)
        end
        if lockBar and lockBar.show and lockBar.show.Paint then lockBar.show.Paint() end
    end
    function ns.SetMoveLayer(v)
        layer = v or "all"
        ns.ApplyMoveLayer()
        if layer ~= "all" and not layerTicker and C_Timer and C_Timer.NewTicker then
            layerTicker = C_Timer.NewTicker(0.3, function() ns.Safe("unlock groups", ns.ApplyMoveLayer) end)
        elseif layer == "all" and layerTicker then
            layerTicker:Cancel()
            layerTicker = nil
        end
    end
    ns.MoveLayerTicking = function() return layerTicker ~= nil end
    function ns.HookMoveMenus()
        for name in pairs(MENUS) do
            local f = _G[name]
            if f and f.HookScript and not f.wxMenu and not MENUS[name].own then
                f.wxMenu = true
                f:HookScript("OnMouseDown", ns.MoveDown)
                f:HookScript("OnMouseUp", function(self, button)
                    if not moving or InCombatLockdown() then return end
                    if button == "RightButton" then ns.MoveMenu(self)
                    elseif button == "LeftButton" and ns.MoveClicked(self) then ns.MoveSettings(self) end
                end)
            end
        end
    end
end

-- ---------------------------------------------------------------- chat log bar (secure) and send bar
-- The chat log bar is a secure button running /chatlog (LoggingChat is protected on this client;
-- a click on a secure button is allowed). It is placed by coordinates under the mini bar – never
-- anchored to it – so dragging the mini bar can't touch a protected frame in combat.

local function BarLook(b, r, g, bl, font)
    local t = b:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints()
    t:SetColorTexture(r, g, bl, 0.92)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    b.text = b:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
end

local function CreatePrompt()
    if prompt then return end
    if InCombatLockdown() then promptPending = true; return end
    prompt = CreateFrame("Button", "WatchXChatLogButton", UIParent, "SecureActionButtonTemplate")
    prompt:SetSize(300, 20)
    prompt:SetFrameStrata("MEDIUM")
    prompt:RegisterForClicks("AnyUp")
    prompt:SetAttribute("useOnKeyDown", false)
    prompt:SetAttribute("type", "macro")
    prompt:SetAttribute("macrotext", "/chatlog")
    BarLook(prompt, 0.45, 0.32, 0, "GameFontNormalSmall")
    prompt:SetScript("OnEnter", function(self)
        if self.mode == "plates" then
            Tip(self, "Enemy nameplates", "WatchX spots mobs and players through enemy nameplates. "
                .. "Click here to turn them on (same as pressing V).")
        elseif self.mode == "friends" then
            Tip(self, "Friendly nameplates", "Alert on any friendly player needs friendly nameplates. "
                .. "Click here to turn them on (same as pressing Shift+V).")
        else
            Tip(self, "Chat log", "Phone alerts travel through WoW's chat log file. WoW only lets you turn it "
                .. "on yourself, so click here (same as typing /chatlog).")
        end
    end)
    prompt:SetScript("OnLeave", GameTooltip_Hide)
    prompt:Hide()
end

-- x, top: where the bars under the mini bar go – under the big target bar, the mini bar, or (when the
-- mini bar is see-through) in its spot
local function BarSpot()
    local x, top, bottom = MiniRect()
    if not x then return UIParent:GetWidth() / 2, UIParent:GetHeight() - 100 end
    if nb and nb.attached and nb:IsShown() and nb:GetBottom() then   -- under the list that hangs under it
        return x, nb:GetBottom() * (nb:GetScale() or 1) - 2
    end
    local xpBottom = ns.XPBarBottom and ns.XPBarBottom()   -- or under the small XP bar there
    if xpBottom then return x, xpBottom - 2 end
    if TargetShown() and not OwnSpot() then return x, top - TARGET_H * AlertScale() - 2 end
    if mini.visible then return x, bottom - 2 end
    return x, top
end

-- ---------------------------------------------------------------- target button (secure)
-- When a watched mob is up (or an enemy player was just seen), the mini bar grows into a big red
-- button in the same spot: one click targets it (/targetexact – a click on a secure button is allowed)
-- and puts a skull on it. Right-click goes back to the small bar until the next one. Secure frames
-- can't be changed in combat: it waits for combat to end.
-- The macro that targets a watched name: players are targeted by their full name (Forever has surnames).
local function TargetLine(name)
    if type(name) ~= "string" or name:find("[%c/;%[%]|]") then return "" end   -- a name, nothing that runs more
    local m = ns.db and ns.db.mobs and ns.db.mobs[name]   -- read only: a player who pops the bar isn't saved as a mob
    if m and m.isPlayer and m.full and m.key then return ns.TargetMacro(name, m.full, m.key) end
    return "/targetexact " .. name
end

local function CreateTargetButton()
    if targetBtn or InCombatLockdown() then return end
    local b = CreateFrame("Button", "WatchXTargetButton", UIParent, "SecureActionButtonTemplate")
    b:SetSize(240, TARGET_H)
    b:SetFrameStrata("HIGH")
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "macro")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 3, -3); bg:SetPoint("BOTTOMRIGHT", -3, 3)
    bg:SetColorTexture(0.50, 0.06, 0.06, 0.95)
    RedEdge(b)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(28, 28)
    b.icon:SetPoint("LEFT", b, "LEFT", 9, 0)
    b.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    b.text:SetPoint("TOPLEFT", b, "TOPLEFT", 46, -5)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)
    b.hint = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.hint:SetPoint("TOPLEFT", b.text, "BOTTOMLEFT", 0, -2)
    b.hint:SetTextColor(1, 0.75, 0.75)
    b.hint:SetText("Click: target + skull")
    b:SetScript("PostClick", function(self, button)
        if button == "RightButton" then
            if targetName and not InCombatLockdown() then
                targetDismissed[targetName] = true
                ns.UpdateTargetButton()
                ns.UpdateChatLogPrompt()
            end
            return
        end
        -- The macro targeted it and put the skull on (/tm). /tm takes the skull off again on a second
        -- click, so once the skull is on, later clicks only target. (SetRaidTarget from addon code is
        -- blocked on this client – the macro line is what works.)
        if InCombatLockdown() or not targetName then return end
        local tname = UnitExists("target") and UnitName("target")
        if type(issecretvalue) == "function" and tname and issecretvalue(tname) then return end
        if tname == targetName and GetRaidTargetIndex and GetRaidTargetIndex("target") == 8 then
            self:SetAttribute("macrotext1", TargetLine(targetName))
        end
    end)
    b:SetScript("OnEnter", function(self)
        Tip(self, "Target " .. (targetName or "?"), "|cffffd100Click:|r target it and mark it with a skull",
            "|cffffd100Right-click:|r back to the small bar")
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:Hide()
    targetBtn = b
end

-- What could be targeted right now: watched mobs that are up, then an enemy player seen in the last minute.
local function TargetCandidates()
    local list = {}
    for _, mob in ipairs(ns.GetMobList()) do
        if mob.enabled and ns.GetMobStatus(mob.name) == "up" then
            list[#list + 1] = { mob.name, ns.IsPlayerEntry(mob.name) and "FOUND" or "UP" }
        end
    end
    local last = ns.lastEnemy
    if db().enemyPlayers and last and time() - last.at < 60 then list[#list + 1] = { last.name, "ENEMY" } end
    local friend = ns.lastFriend
    if db().friendlyPlayers and friend and time() - friend.at < 60 then list[#list + 1] = { friend.name, "FRIEND" } end
    return list
end


function ns.UpdateTargetButton()
    if not targetBtn then CreateTargetButton() end
    if not targetBtn or InCombatLockdown() then return end
    local list, still, name, why = TargetCandidates(), {}, nil, nil
    for _, c in ipairs(list) do
        still[c[1]] = true
        if not name and not targetDismissed[c[1]] then name, why = c[1], c[2] end
    end
    for n in pairs(targetDismissed) do   -- hidden until it's gone; the next spawn shows it again
        if not still[n] then targetDismissed[n] = nil end
    end
    if name and not moving then
        if name ~= targetName then
            targetBtn:SetAttribute("macrotext1", TargetLine(name) .. "\n/tm 8")
            targetName = name
        end
        targetBtn.text:SetText("|cffffd100" .. why .. "|r  " .. name)
        targetBtn:SetWidth(math.max(220, targetBtn.text:GetStringWidth() + 64, AlertWidth()))
        -- in the mini bar's place or its own (by coordinates – a secure frame is never anchored to an
        -- addon frame)
        local x, top
        if OwnSpot() then
            x, top = AlertSpot()
        else
            x, top = MiniRect()
            if not x then x, top = UIParent:GetWidth() / 2, UIParent:GetHeight() - 100 end
        end
        local sc = AlertScale()
        local spot = math.floor(x + 0.5) .. ":" .. math.floor(top + 0.5) .. ":" .. sc
        if targetBtn.spot ~= spot or not targetBtn:IsShown() then   -- placed again only when its spot moved
            targetBtn.spot = spot
            targetBtn:SetScale(sc)
            targetBtn:ClearAllPoints()
            targetBtn:SetPoint("TOP", UIParent, "BOTTOMLEFT", x / sc, top / sc)
            targetBtn:Show()
        end
    else
        targetBtn:Hide()
        targetName = nil   -- (back again later – a respawn, the same enemy: its macro made anew, the skull with it)
    end
    -- in the same spot, the small bar steps aside while the big one is there (kept in place)
    ApplyMini()
end

function ns.UpdateChatLogPrompt()
    if not prompt then
        if promptPending and not InCombatLockdown() then CreatePrompt() end
        if not prompt then return end
    end
    if InCombatLockdown() then promptPending = true; return end
    promptPending = false
    local d = db()
    local x, top = BarSpot()
    prompt:ClearAllPoints()
    prompt:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, top)
    -- the one thing missing, most important first: enemy nameplates, then the chat log
    local mode, text
    if GetCVar("nameplateShowEnemies") ~= "1" and ns.NeedsEnemyPlates() then
        mode, text = "plates", "Enemy nameplates are OFF – click here to turn them on (needed to spot anything)"
    elseif ns.FriendPlatesMissing() then
        mode, text = "friends", "Friendly nameplates are OFF – click here to turn them on (for Any friendly player)"
    elseif ns.HasTargets() and (d.instant == false or d.instantOK == false) and d.chatlogOn ~= true then
        -- only needed when instant alerts (screenshots) don't work
        mode = "chatlog"
        text = d.chatlogOn == false and "Chat log is OFF – click here to turn it on (needed for phone alerts)"
            or "Click here to turn on the chat log (needed for phone alerts)"
    end
    if mode then
        if prompt.mode ~= mode then
            prompt:SetAttribute("macrotext", mode == "plates" and "/console nameplateShowEnemies 1"
                or mode == "friends" and "/console nameplateShowFriends 1" or "/chatlog")
            prompt.mode = mode
        end
        prompt.text:SetText(text)
        prompt:SetWidth(prompt.text:GetStringWidth() + 20)
        prompt:Show()
    else
        prompt:Hide()
    end
    if sendBar and sendBar:IsShown() then ns.ShowSendBar(true) end
end

function ns.ShowSendBar(show)
    if not sendBar then
        sendBar = CreateFrame("Button", "WatchXSendBar", UIParent)
        sendBar:SetSize(300, 20)
        sendBar:SetFrameStrata("HIGH")
        BarLook(sendBar, 0.55, 0.08, 0.08)
        sendBar.text:SetText("The game held back the phone alert. Click here to send it")
        sendBar:SetWidth(sendBar.text:GetStringWidth() + 20)
        sendBar:SetScript("OnClick", function() ns.SendPending() end)
    end
    local x, top = BarSpot()
    if prompt and prompt:IsShown() then top = top - 22 end
    sendBar:ClearAllPoints()
    sendBar:SetPoint("TOP", UIParent, "BOTTOMLEFT", x, top)
    sendBar:SetShown(show)
end

-- ---------------------------------------------------------------- guide

local Y, G = "|cffffd100", "|cffaaaaaa"
-- The guide: short sections, each a heading with a thin line under it.
local function Step(n, text) return Y .. n .. "|r   " .. text end
local function Bullet(text) return G .. "•|r  " .. text end
local function Sub(text) return "      " .. G .. text .. "|r" end
local HELP = {
    { nil, {
        "Stand AFK at the spawn. When the mob shows up, your " .. Y .. "phone beeps within a second|r, "
            .. "with a screenshot of the game.",
    } },
    { "QUICK START", {
        Step("1", "Get the free " .. Y .. "ntfy|r app on your phone. Tap " .. Y .. "+|r and make up a topic name."),
        Sub("Example: |r" .. Y .. "watchx-rikerud-7k2p|r" .. G .. ". Use your own name and a few random letters."),
        Sub("Anyone who knows the name can read your alerts, so keep it secret."),
        Sub("Your link is then |r" .. Y .. "ntfy.sh/|r" .. G .. "and your topic name."),
        Sub("Discord instead? Server Settings > Integrations > Webhooks > Copy Webhook URL."),
        Step("2", "Open " .. Y .. "Settings > Alerts & scan|r, paste the link under Phone and press " .. Y .. "Save & reload|r."),
        Step("3", "Download " .. Y .. "WatchX-Bridge.zip|r from " .. Y .. ns.BRIDGE_URL .. "|r, unzip it and"),
        Sub("double-click |r" .. Y .. "Install (Mac)|r" .. G .. " or |r" .. Y .. "Install (Windows)|r" .. G .. ". It finds the game by itself."),
        Sub("Mac: if it won't open, right-click > Open.  Windows: More info > Run anyway."),
        Step("4", "Press " .. Y .. "Send test|r. Your phone should beep."),
    } },
    { "WHAT TO WATCH", {
        Bullet(Y .. "Prince Nazjak|r is built in."),
        Bullet("More mobs or players: target it and click " .. Y .. "Add target|r (settings > Alerts & scan),"),
        "     or type the name under " .. Y .. "Watch list|r in Settings.",
        Bullet(Y .. "Alert on any enemy player|r or " .. Y .. "any friendly player|r alerts you to every player who shows up."),
        Bullet("The " .. Y .. "×|r removes a name."),
    } },
    { "WHEN SOMETHING SHOWS UP", {
        Bullet("Your phone gets an alert within a second, with a screenshot."),
        Bullet("A big red bar shows on screen. " .. Y .. "Click|r it to target and mark with a skull, " .. Y .. "right-click|r to hide it."),
        Bullet("Up means a mob, Found a player on your list, Spotted any enemy player."),
    } },
    { "EXTRAS IN SETTINGS", {
        Bullet(Y .. "Attacked while idle or AFK|r alerts you when something attacks you while you stand still."),
        Bullet(Y .. "AFK logout warning|r alerts you 5 minutes before the game logs you out."),
        Bullet(Y .. "Enemies list|r has its own page under PvP, with the enemy players around you."),
        "     Click one to target it. A warning pops up when a player goes into stealth.",
        Bullet(Y .. "Alert profile|r switches between sets of choices, like Camping, Leveling or PvP."),
    } },
    { "THE BARS", {
        Bullet(Y .. "Unlock bars|r (top of the settings) lets you drag the bars and size them with the mouse wheel. Then click " .. Y .. "Lock bars|r."),
        Bullet(Y .. "…only on alerts|r keeps the mini bar hidden until something happens."),
        Bullet(Y .. "Auto-hide|r hides the mini bar when nothing is watched."),
    } },
    { "IN GAME, CHECK THAT", {
        Bullet(Y .. "Enemy nameplates are on|r (key V, or click the yellow bar)."),
        Bullet("You stand " .. Y .. "within about 40 yards|r of the spawn."),
        Bullet("The computer doesn't go to sleep."),
    } },
    { "GOOD TO KNOW", {
        Bullet(G .. "The bridge is a small program on your computer that sends the alerts. It starts by itself. "
            .. "Remove it with Uninstall in the same folder.|r"),
        Bullet(G .. "A small black-and-white block flashes in the top-left corner when an alert goes out – that's "
            .. "the code the bridge reads. Your own screenshots are never sent.|r"),
        Bullet(G .. "Something odd? Type /wx log.|r"),
    } },
}
local HELP_FOOT = G .. "/wx|r  settings     " .. G .. "/wx setup|r  the setup guide     " .. G .. "/wx commands|r  all of them"

local function BuildHelp()
    local f = CreateFrame("Frame", "WatchXHelp", UIParent)
    f:SetSize(560, 500)
    f:SetPoint("CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    Window(f, "WatchX – how it works", 240)
    f:Hide()
    tinsert(UISpecialFrames, "WatchXHelp")

    CloseX(f)

    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -40)
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -30, 44)
    local CW = 505
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(CW, 10)
    scroll:SetScrollChild(child)

    -- one heading + line + text block per section, laid out when shown (heights are known then)
    local blocks = {}
    for _, sec in ipairs(HELP) do
        local blk = {}
        if sec[1] then
            blk.head = child:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            blk.head:SetText(sec[1])
            blk.head:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
            blk.line = child:CreateTexture(nil, "ARTWORK")
            blk.line:SetColorTexture(ns.C.line[1], ns.C.line[2], ns.C.line[3], 1)
            blk.line:SetHeight(1)
        end
        blk.lines = sec[2]   -- (its lines: ns.HelpLines as it's laid out, the look known by then)
        blocks[#blocks + 1] = blk
    end
    local foot = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    foot:SetWidth(CW - 4)
    foot:SetJustifyH("LEFT")
    foot:SetText((HELP_FOOT:gsub(G, "|cffa0a0a0")))

    local function Layout()
        local y = 0
        for _, blk in ipairs(blocks) do
            if blk.head then
                y = y - 14
                blk.head:ClearAllPoints()
                blk.head:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
                y = y - ((ns.TextH(blk.head) or 14) + 4)
                blk.line:ClearAllPoints()
                blk.line:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
                blk.line:SetPoint("TOPRIGHT", child, "TOPLEFT", CW, y)
                y = y - 8
            end
            local h
            blk.box, h = ns.HelpLines(blk.box, child, 2, y, CW - 4, blk.lines)
            y = y - h
        end
        y = y - 20
        foot:ClearAllPoints()
        foot:SetPoint("TOPLEFT", child, "TOPLEFT", 2, y)
        y = y - (ns.TextH(foot) or 30)
        child:SetHeight(-y + 10)
    end
    f:SetScript("OnShow", Layout)

    local bw = 120
    local b1 = Button(f, "Unlock bars", bw, 24, function() f:Hide(); ns.StartMove() end)
    b1:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD)
    local b2 = Button(f, "Settings", bw, 24, function() f:Hide(); ns.OpenSettingsLast() end)
    b2:SetPoint("LEFT", b1, "RIGHT", 8, 0)
    local b3 = Button(f, "Send test", bw, 24, function() ns.SendTest() end)
    b3:SetPoint("LEFT", b2, "RIGHT", 8, 0)
    return f
end

function ns.ShowHelp()
    helpFrame = helpFrame or BuildHelp()
    helpFrame:Show()
    helpFrame:Raise()
end

-- ---------------------------------------------------------------- minimap button

local LDBIcon

function ns.SetMinimapShown(show)
    db().minimap.hide = not show
    if LDBIcon then
        if show then LDBIcon:Show("WatchX") else LDBIcon:Hide("WatchX") end
    end
end

-- the minimap button's click: the Enemies window (everyone you've met: KOS, avoid, wanted, notes) – open or closed
function ns.ToggleHistory()
    local h = _G.WatchXHistory
    if h and h:IsShown() then h:Hide() else ns.ShowHistory() end
end
-- the Enemies list on or off (on: shown at once, even while it's empty)
function ns.ToggleEnemies()
    if db().nearby then ns.SetNearby(false) return end
    ns.SetNearby(true)
    ns.nearbyPeekUntil = GetTime() + 8   -- shown for a moment even while it's empty, so you see it's on
    ns.RefreshUI()
    if C_Timer then C_Timer.After(8.2, function() ns.RefreshUI() end) end
end
local function InitMinimap()
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
    if not (LDB and LDBIcon) then return end
    local obj = LDB:NewDataObject("WatchX", {
        type = "launcher",
        text = "WatchX",
        icon = ns.Logo(),
        OnClick = function(_, button)
            if IsShiftKeyDown() then ns.ShowHelp()
            elseif IsControlKeyDown() and ns.TogglePlanner then ns.TogglePlanner()
            elseif button == "RightButton" then ns.ToggleSettings()
            else ns.ToggleHistory() end
        end,
        OnTooltipShow = function(tt)
            tt:AddLine("WatchX")
            if db().scanOn ~= false then   -- (the rare scan off – the normal: nothing of it said)
                tt:AddLine(" ")
                local any = false
                for _, mob in ipairs(ns.GetMobList()) do
                    if mob.enabled then
                        any = true
                        local _, short, detail = ns.GetMobStatus(mob.name)
                        tt:AddDoubleLine(mob.name, short .. (detail ~= "" and ("  |cffaaaaaa(" .. detail .. ")|r") or ""), 1, 1, 1)
                    end
                end
                if not any then tt:AddLine("Nothing on your watch list", 0.6, 0.6, 0.6) end
            end
            tt:AddLine(" ")
            tt:AddLine("|cffffd100Click:|r Enemies window   |cffffd100Right-click:|r Settings", 1, 1, 1)
            tt:AddLine("|cffffd100Ctrl-click:|r PvP planner   |cffffd100Shift-click:|r How it works", 1, 1, 1)
        end,
    })
    LDBIcon:Register("WatchX", obj, db().minimap)
end

do   -- (its own block: UI.lua is near Lua's 200-locals limit)
-- ---------------------------------------------------------------- where to stand: pins on the map
-- The best spots to stand for a built-in rare (e.g. Prince Nazjak), shown on the world map and the
-- minimap with HereBeDragons. Shown while that rare is watched and "Spots on the map" is ticked.
local spotPins = {}

local function ZoneMapID(preset)
    if preset.mapFound then return preset.mapFound end   -- looked up once, found or not (a miss isn't searched again)
    local id = preset.mapID
    if C_Map and C_Map.GetMapInfo then
        local info = C_Map.GetMapInfo(preset.mapID)
        if not (info and info.name == preset.zone) then
            for i = 1, 2500 do   -- another client: find the zone by name
                local m = C_Map.GetMapInfo(i)
                if m and m.name == preset.zone and (m.mapType == 3 or m.mapType == nil) then id = i; break end
            end
        end
    end
    preset.mapFound = id
    return id
end

local function SpotPin(preset, i, spot, mini)
    local f = CreateFrame("Button", nil, UIParent)
    f:SetSize(mini and 16 or 22, mini and 16 or 22)
    local ring = f:CreateTexture(nil, "BACKGROUND")
    ring:SetPoint("CENTER")
    ring:SetSize(mini and 18 or 25, mini and 18 or 25)
    ring:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.9)
    local icon = f:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(ns.Logo())   -- (in the look's colours)
    local num = f:CreateFontString(nil, "OVERLAY", mini and "GameFontHighlightSmall" or "GameFontHighlight")
    num:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
    num:SetText(i)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("WatchX – " .. preset.name, ACCENT[1], ACCENT[2], ACCENT[3])
        GameTooltip:AddLine(spot.text, 1, 1, 1, true)
        GameTooltip:AddLine(string.format("%.1f, %.1f  ·  stand here (nameplates reach 41 yards)", spot.x, spot.y), 0.7, 0.7, 0.7)
        if preset.spawns then
            GameTooltip:AddLine("Circle = what you see from here. Dots = spawn points:", 0.7, 0.7, 0.7)
            GameTooltip:AddLine("|cff40ff40green|r seen from a spot · |cffff4040red|r out of reach", 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    return f
end

-- Yards between two map points (in %) on a zone of zw x zh yards.
local function Yards(x1, y1, x2, y2, zw, zh)
    return math.sqrt(((x1 - x2) / 100 * zw) ^ 2 + ((y1 - y2) / 100 * zh) ^ 2)
end
local function ZoneSize(mapID)
    local HBD = LibStub and LibStub("HereBeDragons-2.0", true)
    local w, h
    if HBD and HBD.GetZoneSize then w, h = HBD:GetZoneSize(mapID) end
    if not (w and w > 0) then w, h = 3600, 2400 end   -- Arathi Highlands
    return w, h
end
local function SeeRange() return tonumber(GetCVar("nameplateMaxDistance")) or 41 end

-- Is a spawn point seen from one of the spots? (which one, or nil)
local function SpawnSeenFrom(preset, sx, sy, zw, zh)
    for i, spot in ipairs(preset.spots) do
        if Yards(sx, sy, spot.x, spot.y, zw, zh) <= SeeRange() then return i end
    end
end

-- On the world map: a circle of nameplate range around each spot and a dot per spawn point. They sit on
-- the map canvas itself, so they zoom with the map.
local overlay
local function OverlayTex(list, i, layer)
    local t = list[i]
    if not t then
        t = overlay:CreateTexture(nil, layer)
        t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")   -- a round white disc
        list[i] = t
    end
    return t
end

function ns.UpdateMapOverlay()
    if not (WorldMapFrame and WorldMapFrame.GetCanvas and WorldMapFrame.GetMapID) then return end
    local canvas = WorldMapFrame:GetCanvas()
    if not canvas then return end
    if not overlay then
        overlay = CreateFrame("Frame", "WatchXMapOverlay", canvas)
        overlay:SetAllPoints(canvas)
        overlay:SetFrameLevel((canvas:GetFrameLevel() or 1) + 3)
        overlay:EnableMouse(false)
        overlay.circles, overlay.dots = {}, {}
    end
    for _, t in ipairs(overlay.circles) do t:Hide() end
    for _, t in ipairs(overlay.dots) do t:Hide() end
    if db().mapSpots == false then return end
    local mapID = WorldMapFrame:GetMapID()
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    if not (w and h and w > 0) then return end
    local nc, nd = 0, 0
    for _, preset in ipairs(ns.PRESETS) do
        if preset.spots and db().watch[preset.name] and ZoneMapID(preset) == mapID then
            local zw, zh = ZoneSize(mapID)
            local R = SeeRange()
            for _, spot in ipairs(preset.spots) do
                nc = nc + 1
                local c = OverlayTex(overlay.circles, nc, "ARTWORK")
                c:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3], 0.22)
                c:SetSize(2 * R / zw * w, 2 * R / zh * h)
                c:ClearAllPoints()
                c:SetPoint("CENTER", overlay, "TOPLEFT", spot.x / 100 * w, -spot.y / 100 * h)
                c:Show()
            end
            for _, sp in ipairs(preset.spawns or {}) do
                nd = nd + 1
                local dsz = math.max(5, w / 180)
                local d = OverlayTex(overlay.dots, nd, "OVERLAY")
                if SpawnSeenFrom(preset, sp[1], sp[2], zw, zh) then d:SetVertexColor(0.25, 1, 0.25, 0.95)
                else d:SetVertexColor(1, 0.25, 0.25, 0.95) end
                d:SetSize(dsz, dsz)
                d:ClearAllPoints()
                d:SetPoint("CENTER", overlay, "TOPLEFT", sp[1] / 100 * w, -sp[2] / 100 * h)
                d:Show()
            end
        end
    end
end

local function HookWorldMap()
    if ns.mapHooked or not WorldMapFrame then return end
    ns.mapHooked = true
    local function later() C_Timer.After(0, function() ns.Safe("map overlay", ns.UpdateMapOverlay) end) end
    if WorldMapFrame.OnMapChanged then pcall(hooksecurefunc, WorldMapFrame, "OnMapChanged", later) end
    WorldMapFrame:HookScript("OnShow", later)
end

local spawnPins = {}
local function SpawnPin(seen)
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(8, 8)
    local t = f:CreateTexture(nil, "OVERLAY")
    t:SetAllPoints()
    t:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    f.tex = t
    f:EnableMouse(false)
    return f
end

function ns.UpdateMapPins()
    HookWorldMap()
    ns.Safe("map overlay", ns.UpdateMapOverlay)
    local HBDP = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
    if not HBDP then return end
    HBDP:RemoveAllWorldMapIcons("WatchX")
    HBDP:RemoveAllMinimapIcons("WatchX")
    if db().mapSpots == false then return end
    for _, preset in ipairs(ns.PRESETS) do
        if preset.spots and db().watch[preset.name] then
            local mapID = ZoneMapID(preset)
            for i, spot in ipairs(preset.spots) do
                local key = preset.name .. i
                spotPins[key] = spotPins[key] or { world = SpotPin(preset, i, spot), mini = SpotPin(preset, i, spot, true) }
                HBDP:AddWorldMapIconMap("WatchX", spotPins[key].world, mapID, spot.x / 100, spot.y / 100)
                HBDP:AddMinimapIconMap("WatchX", spotPins[key].mini, mapID, spot.x / 100, spot.y / 100, false, true)
            end
            local zw, zh = ZoneSize(mapID)
            for j, sp in ipairs(preset.spawns or {}) do   -- spawn points on the minimap: green seen, red not
                local key = preset.name .. "s" .. j
                spawnPins[key] = spawnPins[key] or SpawnPin()
                local seen = SpawnSeenFrom(preset, sp[1], sp[2], zw, zh)
                if seen then spawnPins[key].tex:SetVertexColor(0.25, 1, 0.25, 0.9)
                else spawnPins[key].tex:SetVertexColor(1, 0.25, 0.25, 0.9) end
                HBDP:AddMinimapIconMap("WatchX", spawnPins[key], mapID, sp[1] / 100, sp[2] / 100, false, false)
            end
        end
    end
end
end

-- ---------------------------------------------------------------- init / refresh

local lastPlates
local function RefreshUIInner()
    -- nameplates switched on/off (V key or the bar): the yellow bar follows
    local plates = tostring(GetCVar("nameplateShowEnemies")) .. tostring(GetCVar("nameplateShowFriends"))
    if plates ~= lastPlates then
        lastPlates = plates
        ns.UpdateChatLogPrompt()
    end
    if mini then RefreshMini() end
    RefreshNearby()
    if ns.RefreshLevel then ns.RefreshLevel() end
    ns.UpdateProfileLabels()
    if ns.RefreshWatchChips then ns.RefreshWatchChips() end
    if ns.kosDirty then   -- the PvP page's KOS and avoid lists: only when they changed (they scan every player)
        ns.kosDirty = nil
        if ns.RefreshKOSChips then ns.RefreshKOSChips() end
        if ns.RefreshAvoidCount then ns.RefreshAvoidCount() end
        if ns.RefreshGoodCount then ns.RefreshGoodCount() end
    end
    if ns.historyDirty then ns.historyDirty = nil; ns.RefreshHistory() end   -- KOS / avoid / forget changed
    local wasShown = TargetShown()
    ns.UpdateTargetButton()
    -- the red bar came or went: the stack under it moves now (it was placed before the bar changed)
    if (TargetShown() or false) ~= (wasShown or false) and ns.AttachNearby then ns.AttachNearby() end
    -- the yellow bar sits under the stack: placed again whenever the stack's bottom moved (a line more, the list…)
    local bx, btop = BarSpot()
    local spot = math.floor(bx + 0.5) .. ":" .. math.floor(btop + 0.5)
    if spot ~= ns.barSpotKey then ns.barSpotKey = spot; ns.UpdateChatLogPrompt() end
end
-- Guarded: an error is shown once in chat (and in /wx log) instead of stopping the bars.
-- Lots of events want a refresh (a burst of nameplates at login can be dozens a second): they're gathered into at
-- most one refresh every 0.15 s – the first right away, the rest a moment later.
local refreshAt, refreshQueued = 0, false
local function RunRefresh()
    refreshQueued = false
    refreshAt = GetTime()
    ns.Safe("refresh", RefreshUIInner)
end
function ns.RefreshUI()
    local wait = 0.15 - (GetTime() - refreshAt)
    if wait <= 0 then RunRefresh() return end
    if refreshQueued or not C_Timer then return end
    refreshQueued = true
    C_Timer.After(wait, RunRefresh)
end

-- a chat log bar that couldn't be made or moved in combat is done once combat ends
local uiEvents = CreateFrame("Frame")
uiEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
uiEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
uiEvents:SetScript("OnEvent", ns.Timed(function(_, event)
    if not ns.db then return end
    if event == "PLAYER_REGEN_DISABLED" then
        -- a fight starts (the last moment protected frames may still change): unlocked bars lock now
        if moving then ns.StopMove("The bars locked, because a fight started. They can't move in a fight.") end
        return
    end
    if toast and toast.queue then   -- the newest card, which waited for the fight to end
        local q = toast.queue
        toast.queue = nil
        q()
    elseif toast and toast:IsShown() and toast.waitCombat then
        toast.untilT = GetTime() + 6
        ns.ArmCard()
    elseif not (toast and toast:IsShown()) then
        ns.DisarmCard()   -- a card that went away during combat
    end
    if not nb then nb = BuildNearby() end
    if ns.layoutPending then ns.layoutPending = nil; ns.ApplyLayout() end   -- a profile switched during the fight
    RefreshNearby()
    ns.UpdateTargetButton()
    if promptPending then ns.UpdateChatLogPrompt() end
end, "UI events"))

-- After a profile switch: the bars' spot and size, and the settings page if it's open.
function ns.ApplyLayout()
    if InCombatLockdown() then ns.layoutPending = true end   -- what can't change in a fight is done right after it
    if mini and not MiniFrozen() then
        mini:SetScale(MiniScale())
        LoadPoint(mini, "miniPoint", { "TOP", "TOP", 0, -120 })
        mini.sig = nil
        RefreshMini()
    end
    ns.UpdateTargetButton()
    if nb and not InCombatLockdown() then
        nb.rowSig = nil   -- the rows and the spot are worked out again
        if Attached() or nb.attached then ns.AttachNearby() end   -- under the mini bar, or back to its own spot
        if not nb.attached then
            nb:SetScale(NearbyScale())
            nb:SetWidth(NearbyWidth())
            LoadPoint(nb, "nearbyPoint", { "TOPRIGHT", "TOPRIGHT", -240, -220 })
            if ns.PlacePlanBar then ns.PlacePlanBar() end
        end
        RefreshNearby()
    end
    if ns.ApplyLevelLayout then ns.ApplyLevelLayout() end
    if toast and toast:IsShown() and not InCombatLockdown() then PlaceToast() end
    for _, pg in ipairs({ settingsPage or false, settingsPage and settingsPage.alerts or false }) do
        if pg and pg:IsShown() then
            local fn = pg:GetScript("OnShow")
            if fn then fn(pg) end
        end
    end
    ns.UpdateProfileLabels()
    ns.Safe("map pins", ns.UpdateMapPins)
end

-- ---------------------------------------------------------------- XP boosts icons (until max level)
-- A small strip of icons: what gives you extra XP right now and what you're missing (ns.LevelStatus in
-- WatchX.lua). The border says how it stands (green you have it, red missing, yellow soon/running out, grey
-- worth getting), the time left is under the icon, and the tooltip says the rest.
-- Moves and resizes with the other bars (Unlock). Plain frames only – nothing protected.
local LV_MAX, LV_ICON, LV_GAP, LV_PAD, LV_TIME = 20, 30, 5, 5, 0   -- the time sits on the icon (no line under it)
local LV_H = LV_PAD * 2 + LV_ICON
local LV_BADGES = { ok = "Interface\\RaidFrame\\ReadyCheck-Ready", todo = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    wait = "Interface\\RaidFrame\\ReadyCheck-Waiting" }
local LV_COLORS = { ok = { 0.25, 0.9, 0.3 }, todo = { 1, 0.2, 0.2 }, wait = { 1, 0.82, 0 }, info = { 0.4, 0.4, 0.4 } }
local lv, lvLabel
local function LevelScale() return ClampScale(db().levelScale) end
local function LevelWidth(n) return LV_PAD * 2 + n * LV_ICON + math.max(0, n - 1) * LV_GAP end
-- seconds left on a row now (it's worked out every few seconds; the clock runs on from when it ends)
function ns.RowLeft(r) return r.ends and (r.ends - GetTime()) or r.timer end

local function LevelLabel()
    if not (lv and moving and lv:IsShown()) then return end
    lvLabel = lvLabel or MakeLabel("WatchXLevelLabel")
    lvLabel:Set(lv, "|cffffd100XP boosts|r · drag to move")
end

-- What a click does: /use the item (by name for a toy, which isn't in your bags).
local function UseMacro(o)
    if not o then return "" end
    if o.macro then return o.macro end   -- (an oil: on your weapon)
    if o.craft then return "/cast " .. o.craft.prof end   -- one you can make: open the profession
    return o.toy and ("/use " .. o.name) or ("/use item:" .. o.id)
end
local function RememberPick(slot, id)
    local d = db()
    if type(d.levelPick) ~= "table" then d.levelPick = {} end
    d.levelPick[slot] = id
    if ns.LevelDirty then ns.LevelDirty() end
end

-- Hover an icon: everything you can use for it pops up in a column right above it (your XP food; your
-- campfires, tent and other camp features) – click one to use it now. A plain tooltip beside it says how it
-- stands. The column's buttons are secure, so it only opens out of combat and closes when a fight starts.
local LVF_PER_COL, LVF_MAX = 6, 30
local lvMenu, OpenLevelMenu

-- Is the strip on the right half of the screen? Then the column grows and the tooltip sits to the left.
local function LevelOnRight()
    local x = lv and lv:GetCenter()
    local w = UIParent:GetWidth()
    if not (x and w) then return false end
    return x * (lv:GetEffectiveScale() or 1) > w * (UIParent:GetEffectiveScale() or 1) / 2
end

-- The tooltip goes beside the strip (and beside the column when that sticks out), never on top of them.
local function LevelTipOwner(owner)
    GameTooltip:SetOwner(owner, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    local m = lvMenu and lvMenu:IsShown() and lvMenu or nil
    local right = LevelOnRight()
    local dx = 0
    if m and m:GetLeft() and lv:GetLeft() then
        local d = right and (m:GetLeft() - lv:GetLeft()) or (m:GetRight() - lv:GetRight())
        if (right and d < 0) or (not right and d > 0) then
            dx = d * lv:GetEffectiveScale() / GameTooltip:GetEffectiveScale()
        end
    end
    -- past the "+8%" box too, when it's on that side (onRight: it's before the icons)
    local box = lv.bonusBox
    local edge = box and box:IsShown() and (box.onRight == true) == right and box or lv
    if right then GameTooltip:SetPoint("BOTTOMRIGHT", edge, "BOTTOMLEFT", dx - 4, 0)
    else GameTooltip:SetPoint("BOTTOMLEFT", edge, "BOTTOMRIGHT", dx + 4, 0) end
end

local function LevelIconTip(self)
    local r = self.row
    if not r or moving then return end
    LevelTipOwner(self)
    local c = r.state == "info" and { 0.75, 0.75, 0.75 } or LV_COLORS[r.state] or { 1, 1, 1 }
    GameTooltip:SetText(r.name or "XP boost")
    GameTooltip:AddLine(r.text or "", c[1], c[2], c[3], true)
    local left = ns.RowLeft(r)
    if left then GameTooltip:AddLine("Time left: " .. ns.Clock(math.max(0, left)), 1, 0.82, 0) end
    local n = r.options and #r.options or 0
    if n == 0 and r.tip then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(r.tip, 0.7, 0.7, 0.7, true)
    elseif r.use then
        if not (r.text or ""):find("Click:", 1, true) then
            GameTooltip:AddLine("|cffffd100Click:|r " .. (r.slot == "food" and "eat " or "use ") .. r.use.name, 1, 1, 1, true)
        end
        if n > 1 then GameTooltip:AddLine("Or click another one in the column.", 0.7, 0.7, 0.7, true) end
    end
    if (r.slot == "tent" or r.slot == "food") and ns.UnseenProfessions then
        local unseen = ns.UnseenProfessions()
        if #unseen > 0 then
            GameTooltip:AddLine("Open " .. table.concat(unseen, ", ") .. " once – then WatchX shows what you can make.", 0.6, 0.8, 1, true)
        end
    end
    ns.Consumables.FindTip(ns.Consumables.ToBuy(r))
    GameTooltip:Show()
end

local function LevelFlyButton(m, i)
    local b = CreateFrame("Button", "WatchXLevelMenuRow" .. i, m, "SecureActionButtonTemplate")
    b:SetSize(LV_ICON, LV_ICON)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "macro")   -- left-click: use it; right-click: just pick it (PostClick)
    b:SetAttribute("macrotext1", "")
    b:SetAttribute("shift-type1", "macro")   -- (shift-click: find it in the auction house, nothing used)
    b:SetAttribute("shift-macrotext1", "")
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
    b.border:SetColorTexture(ns.C.btnEdge[1], ns.C.btnEdge[2], ns.C.btnEdge[3], 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.badge = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.badge:SetSize(13, 13)
    b.badge:SetPoint("TOPRIGHT", b, "TOPRIGHT", 4, 4)
    b.badge:SetTexture(LV_BADGES.ok)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 1)
    b.make = b:CreateTexture(nil, "OVERLAY", nil, 3)   -- a hammer: one you can make, not one you carry
    b.make:SetSize(13, 13)
    b.make:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", -2, -2)
    b.make:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
    b.make:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.15)
    b:SetScript("OnEnter", function(self)
        if not self.opt then return end
        LevelTipOwner(self)   -- the item's own tooltip (what a camp feature gives)
        local ok = GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.opt.id)
        if not ok then GameTooltip:SetText(self.opt.name or "") end
        GameTooltip:AddLine(" ")
        local c = self.opt.craft
        if c then
            GameTooltip:AddLine("You don't have one – you can make it (" .. c.prof .. ")", 0.4, 1, 0.4, true)
            if c.can > 0 then GameTooltip:AddLine("Reagents for " .. c.can .. " in your bags.", 1, 1, 1)
            elseif c.missing ~= "" then GameTooltip:AddLine("Missing: " .. c.missing, 1, 0.4, 0.4, true) end
            GameTooltip:AddLine("|cffffd100Click:|r open " .. c.prof, 1, 1, 1)
        else
            GameTooltip:AddLine("|cffffd100Left-click:|r use it now", 1, 1, 1)
            GameTooltip:AddLine("|cffffd100Right-click:|r use this one when you click the icon", 1, 1, 1)
        end
        ns.Consumables.FindTip(self.opt)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetScript("PostClick", function(self, button)
        if button == "LeftButton" and self.opt and IsShiftKeyDown() then ns.Safe("consumables", ns.Consumables.Find, self.opt) return end
        if not self.opt or self.opt.craft then return end
        if m.slot == "food" then ns.foodUsedAt = GetTime() end   -- (an XP food eaten: its buff can be learned)
        RememberPick(self.opt.fire and "fire" or m.slot, self.opt.id)
        ns.RefreshLevel()
    end)
    return b
end

local function BuildLevelMenu()
    local m = CreateFrame("Frame", "WatchXLevelMenu", lv)
    m:SetFrameStrata("DIALOG")
    m:SetClampedToScreen(true)
    Flat(m)
    m:EnableMouse(true)
    m.buttons = {}
    -- closes by itself a moment after the mouse leaves it (and its icon)
    local away = 0
    m:SetScript("OnUpdate", function(self, elapsed)
        if Hovered(self) or Hovered(self.owner) then away = 0 return end
        away = away + elapsed
        if away > 0.5 and not InCombatLockdown() then self:Hide() end
    end)
    m:SetScript("OnShow", function() away = 0 end)
    m:Hide()
    return m
end

-- Lay the column out for one icon (out of combat: the buttons are secure).
local function FillLevelMenu(m, r)
    local opts = r.options or {}
    local mark = r.picks or (r.use and { [r.use.id] = true }) or {}
    local n = math.min(#opts, LVF_MAX)
    local step = LV_ICON + LV_GAP
    local cols, rows = math.ceil(n / LVF_PER_COL), math.min(n, LVF_PER_COL)
    m:SetSize(LV_PAD * 2 + cols * step - LV_GAP, LV_PAD * 2 + rows * step - LV_GAP)
    local corner = (m.up and "BOTTOM" or "TOP") .. (m.left and "RIGHT" or "LEFT")
    for i = 1, math.max(n, #m.buttons) do
        local b = m.buttons[i]
        if i <= n then
            local o = opts[i]
            if not b then b = LevelFlyButton(m, i); m.buttons[i] = b end
            local c, k = math.floor((i - 1) / LVF_PER_COL), (i - 1) % LVF_PER_COL
            b:ClearAllPoints()
            b:SetPoint(corner, m, corner, (m.left and -1 or 1) * (LV_PAD + c * step), (m.up and 1 or -1) * (LV_PAD + k * step))
            b.opt = o
            b:SetAttribute("macrotext1", UseMacro(o))
            b.icon:SetTexture(ns.ItemIcon(o.id) or "Interface\\Icons\\INV_Misc_QuestionMark")
            local A, E = ns.C.accent, ns.C.btnEdge
            if r.use and r.use.id == o.id then b.border:SetColorTexture(A[1], A[2], A[3], 1)   -- what the icon click does
            else b.border:SetColorTexture(E[1], E[2], E[3], 1) end
            b.badge:SetAlpha((mark[o.id] and not o.craft) and 1 or 0)
            b.icon:SetDesaturated(o.craft and true or false)
            b.icon:SetAlpha(o.craft and 0.75 or 1)
            b.make:SetShown(o.craft and true or false)
            if o.craft then
                b.count:SetText(o.craft.can > 0 and ("|cff40ff40" .. o.craft.can .. "|r") or "|cffff40400|r")
            else
                b.count:SetText((not o.toy and o.count and o.count > 1) and o.count or "")
            end
            b:Show()
        elseif b then
            b.opt = nil
            b:SetAttribute("macrotext1", "")
            b:Hide()
        end
    end
end

OpenLevelMenu = function(owner)
    if InCombatLockdown() or moving or not (owner and owner.row) then return end
    local r = owner.row
    if not (r.options and #r.options > 0) then
        if lvMenu then lvMenu:Hide() end
        return
    end
    lvMenu = lvMenu or BuildLevelMenu()
    local m = lvMenu
    if m:IsShown() and m.owner == owner and m.row == r then return end   -- nothing new
    m.owner, m.slot, m.row = owner, r.slot, r
    -- above the icon, unless it sits near the top of the screen; more columns grow towards the middle
    local _, oy = owner:GetCenter()
    local sh = UIParent:GetHeight()
    m.up = not (oy and sh and oy * (owner:GetEffectiveScale() or 1) > sh * (UIParent:GetEffectiveScale() or 1) * 0.7)
    m.left = LevelOnRight()
    FillLevelMenu(m, r)
    m:ClearAllPoints()
    local h = m.left and "RIGHT" or "LEFT"
    local x = m.left and LV_PAD or -LV_PAD
    if m.up then m:SetPoint("BOTTOM" .. h, owner, "TOP" .. h, x, LV_PAD + 3)
    else m:SetPoint("TOP" .. h, owner, "BOTTOM" .. h, x, -(LV_TIME + 6)) end
    m:Show()
end

local function BuildLevel()
    local f = CreateFrame("Frame", "WatchXLeveling", UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetSize(LevelWidth(3), LV_H)
    f:SetScale(LevelScale())
    LoadPoint(f, "levelPoint", { "TOPRIGHT", "TOPRIGHT", -240, -440 })
    Flat(f)
    f.icons = {}
    for i = 1, LV_MAX do
        local b = CreateFrame("Button", "WatchXLevelIcon" .. i, f, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyUp")
        b:SetAttribute("useOnKeyDown", false)
        b:SetAttribute("type1", "macro")   -- left-click: use it; right-click: the menu (PostClick)
        b:SetAttribute("macrotext1", "")
        b:SetAttribute("shift-type1", "macro")   -- (shift-click: find it in the auction house, nothing used)
        b:SetAttribute("shift-macrotext1", "")
        b:SetSize(LV_ICON, LV_ICON)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", LV_PAD + (i - 1) * (LV_ICON + LV_GAP), -LV_PAD)
        b.border = b:CreateTexture(nil, "BACKGROUND")   -- coloured edge: how it stands
        b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
        b.border:SetColorTexture(1, 1, 1, 1)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.flash = b:CreateTexture(nil, "OVERLAY")       -- a red glow that pulses on a missing one
        b.flash:SetAllPoints()
        b.flash:SetColorTexture(1, 0.15, 0.15, 1)
        b.flash:SetAlpha(0)
        b.badge = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.badge:SetSize(13, 13)
        b.badge:SetPoint("TOPRIGHT", b, "TOPRIGHT", 4, 4)
        b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 1)
        b.dim = b:CreateTexture(nil, "ARTWORK", nil, 1)   -- a soft shade under the time, so it reads on any icon
        b.dim:SetPoint("LEFT", b, "LEFT", 0, 0); b.dim:SetPoint("RIGHT", b, "RIGHT", 0, 0)
        b.dim:SetHeight(14)
        b.dim:SetColorTexture(0, 0, 0, 0.55)
        b.dim:Hide()
        b.timer = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.timer:SetPoint("CENTER", b, "CENTER", 0, 1)   -- on the icon, outlined like a cooldown
        local tf = b.timer:GetFont()
        if tf then b.timer:SetFont(tf, 11, "OUTLINE") end
        b.timer:SetShadowOffset(0, 0)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.15)
        -- the item's cooldown: the game's own shade sweeping round (drawn by the game, no Lua each frame); the
        -- numbers stay ours, on a layer above it
        local okCd, cdf = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
        if okCd and cdf then
            cdf:SetAllPoints(b.icon)
            if cdf.SetHideCountdownNumbers then cdf:SetHideCountdownNumbers(true) end
            if cdf.SetDrawEdge then cdf:SetDrawEdge(false) end
            cdf:SetFrameLevel(b:GetFrameLevel() + 1)
            b.cd = cdf
            local top = CreateFrame("Frame", nil, b)
            top:SetAllPoints(b)
            top:SetFrameLevel(b:GetFrameLevel() + 2)
            for _, r in ipairs({ b.dim, b.timer, b.count, b.badge }) do r:SetParent(top) end
        end
        b:SetScript("OnEnter", function(self) ns.Safe("xp tooltip", function(s) OpenLevelMenu(s); LevelIconTip(s) end, self) end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:SetScript("PostClick", function(self, button)
            if button == "LeftButton" and self.row and IsShiftKeyDown() then
                ns.Safe("consumables", function(r) ns.Consumables.Find(ns.Consumables.ToBuy(r)) end, self.row)
                return
            end
            if button == "LeftButton" and self.row and self.row.slot == "food" then ns.foodUsedAt = GetTime() end
            if button == "LeftButton" and self.row and (self.row.slot or ""):find("^cons") and not self.row.use and ns.Consumables then
                ns.Safe("consumables", ns.Consumables.Open)
            end
            if button == "RightButton" and not InCombatLockdown() and ns.OpenLevelSettings then ns.OpenLevelSettings() end
        end)
        b:Hide()
        f.icons[i] = b
    end
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and not moving and ns.OpenLevelSettings then ns.OpenLevelSettings() end
    end)
    f:SetScript("OnEnter", function(self)
        if moving then return end
        local b = ns.levelBonus
        LevelTipOwner(self)   -- beside the strip and the box, not on top of them
        GameTooltip:SetText("XP boosts")
        for _, line in ipairs({ "Extra XP you have, and what you're missing. Hover an icon for how to get it.",
            b and ("|cff40ff40+" .. (b.food + b.bag) .. "% XP from kills|r: XP food " .. b.food .. "%, sleeping bag " .. b.bag .. "%"
                .. ((b.rested or 0) > 0 and ("\n|cff80b8ffRested " .. b.rested .. "% of a level|r: kills give double XP until it's spent" .. (b.tent and " (the tent filled it)" or "")) or "")) or false,
            "|cffffd100Right-click:|r settings  ·  gone at level " .. ns.MaxLevel() }) do
            if line then GameTooltip:AddLine(line, 1, 1, 1, true) end
        end
        local c = ns.levelCamp
        if c then
            GameTooltip:AddLine(" ")
            if c.expires then
                GameTooltip:AddDoubleLine("Camp Benefits", ns.Clock(math.max(0, c.expires - GetTime())), 1, 0.82, 0, 1, 0.82, 0)
                local lines = c.lines or {}
                for _, l in ipairs(lines) do GameTooltip:AddLine(l, 0.25, 1, 0.35, true) end
                if #lines == 0 then GameTooltip:AddLine("(its text couldn't be read – hover the buff)", 0.6, 0.6, 0.6, true) end
            end
            if c.sitExpires then
                GameTooltip:AddLine("Sitting by the fire – Camp Benefits in " .. math.ceil(math.max(0, c.sitExpires - GetTime())) .. " s"
                    .. (c.expires and " (adds what's new)" or ""), 1, 0.82, 0, true)
            end
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    -- the extra XP all together, in a small window beside the strip with one tile the size of the icons:
    -- "+8%" (food + sleeping bag) and "XP", or "R 12%" under it when you're rested. A plain frame, not secure:
    -- it may show, hide and change in a fight (it hangs on the strip; nothing protected hangs on it).
    local box = CreateFrame("Frame", nil, f)
    box:SetSize(LV_H, LV_H)
    Flat(box)
    box.edge = box:CreateTexture(nil, "BORDER", nil, 1)
    box.edge:SetSize(LV_ICON + 4, LV_ICON + 4)
    box.edge:SetPoint("CENTER")
    box.edge:SetColorTexture(0.25, 0.9, 0.3, 1)
    box.inner = box:CreateTexture(nil, "BORDER", nil, 2)
    box.inner:SetSize(LV_ICON, LV_ICON)
    box.inner:SetPoint("CENTER")
    box.inner:SetColorTexture(0.06, 0.06, 0.06, 1)
    local function Text(size, y)
        local t = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        local fnt = t:GetFont()
        if fnt then t:SetFont(fnt, size, "OUTLINE") end
        t:SetShadowOffset(0, 0)
        t:SetPoint("CENTER", box, "CENTER", 0, y)
        return t
    end
    f.bonus, f.bonus2 = Text(12, 5), Text(9, -7)
    box.camp = box:CreateTexture(nil, "OVERLAY", nil, 3)   -- Camp Benefits (or sitting for it): a little fire in the corner
    box.camp:SetSize(13, 13)
    box.camp:SetPoint("TOPRIGHT", box.inner, "TOPRIGHT", 4, 4)
    box.camp:SetTexture("Interface\\Icons\\Spell_Fire_Fire")
    box.camp:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    box.camp:Hide()
    box:EnableMouse(true)
    box:SetScript("OnEnter", function() local h = f:GetScript("OnEnter"); if h then h(f) end end)
    box:SetScript("OnLeave", GameTooltip_Hide)
    box:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" and not moving and ns.OpenLevelSettings then ns.OpenLevelSettings() end
    end)
    box:Hide()
    f.bonusBox = box
    -- always first, before the icons: the strip stays that much from the screen's left edge
    box.onRight = true
    box:SetPoint("RIGHT", f, "LEFT", -3, 0)
    f:SetClampRectInsets(-(LV_H + 3), 0, 0, 0)
    -- (secure icons inside: it can't move in a fight, and a stray drag while locked doesn't move or save it)
    ns.MoveHover(f)
    f:SetScript("OnDragStart", function(self)
        if moving and not InCombatLockdown() then self.dragging = true; self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        SavePoint(self, "levelPoint")
        LevelLabel()
    end)
    f:SetScript("OnMouseWheel", function(self, delta)
        if not moving or InCombatLockdown() then return end
        Rescale(self, "levelScale", delta)
        SavePoint(self, "levelPoint")
        LevelLabel()
    end)
    -- the missing ones pulse (a red glow and the edge), about once a second: the game's own animation, so it
    -- costs no Lua time at all (it used to be an OnUpdate every frame)
    for _, b in ipairs(f.icons) do
        local function Pulse(tex, from, to)
            if not tex.CreateAnimationGroup then return nil end
            local ag = tex:CreateAnimationGroup()
            if not ag then return nil end
            ag:SetLooping("BOUNCE")
            local an = ag:CreateAnimation("Alpha")
            an:SetFromAlpha(from)
            an:SetToAlpha(to)
            an:SetDuration(0.63)
            if an.SetSmoothing then an:SetSmoothing("IN_OUT") end
            return ag
        end
        b.pulse1 = Pulse(b.flash, 0.05, 0.4)
        b.pulse2 = Pulse(b.border, 0.4, 1)
        b.pulses = {}   -- (made once: painting doesn't make a new list every time)
        if b.pulse1 then b.pulses[#b.pulses + 1] = b.pulse1 end
        if b.pulse2 then b.pulses[#b.pulses + 1] = b.pulse2 end
    end
    -- any edge only changes the size (the icons keep their shape); the top-left corner stays put
    AddGrips(f, function(self, st, cx, cy)
        if InCombatLockdown() then return end
        local sc
        if st.mode == "R" then sc = ClampScale((cx - st.left) / (self.naturalW or LevelWidth(3)))
        else sc = ClampScale((st.top - cy) / LV_H) end
        db().levelScale = sc
        self:SetScale(sc)
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", st.left / sc, st.top / sc)
        LevelLabel()
    end, function(self) if not InCombatLockdown() then SavePoint(self, "levelPoint") end end)
    f:Hide()
    return f
end

-- The clock on an icon: short, to fit (1h / 13m / 45), red under 2 minutes. Every second, from row.ends.
function ns.PaintLevelTimer(b, r)
    local left = ns.RowLeft(r)
    if left then
        local sec = math.max(0, math.floor(left))
        local t = sec >= 3600 and (math.floor(sec / 3600) .. "h") or sec >= 60 and (math.floor(sec / 60) .. "m") or tostring(sec)
        local col = left < 120 and 1 or (r.state == "wait" and 2 or 3)
        if b.timerText ~= t then b.timerText = t; b.timer:SetText(t) end
        if b.timerCol ~= col then
            b.timerCol = col
            if col == 1 then b.timer:SetTextColor(1, 0.35, 0.35)
            elseif col == 2 then b.timer:SetTextColor(1, 0.82, 0)
            else b.timer:SetTextColor(0.25, 1, 0.25) end
        end
        b.dim:Show()
    else
        if b.timerText ~= "" then b.timerText = ""; b.timer:SetText("") end
        b.dim:Hide()
    end
end

-- Looks only (icon, border, numbers, clock) – fine in combat.
local function PaintLevelIcon(b, r)
    b.row = r
    b.icon:SetTexture(r.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    b.icon:SetDesaturated(r.state == "info")
    b.icon:SetAlpha(r.state == "info" and 0.6 or 1)
    local c = LV_COLORS[r.state] or LV_COLORS.info
    b.border:SetColorTexture(c[1], c[2], c[3], 1)
    b.badge:SetTexture(LV_BADGES[r.state])
    b.badge:SetAlpha(LV_BADGES[r.state] and 1 or 0)
    b.count:SetText(r.count or "")
    b.timerCol = nil   -- (a new row: its colour is set again)
    ns.PaintLevelTimer(b, r)
    if b.cd then   -- the item's cooldown, set once per new one
        local key = (r.cdStart and r.cdDur) and (r.cdStart .. "/" .. r.cdDur) or nil
        if key ~= b.cdKey then
            b.cdKey = key
            if key then b.cd:SetCooldown(r.cdStart, r.cdDur) elseif b.cd.Clear then b.cd:Clear() else b.cd:SetCooldown(0, 0) end
        end
    end
    b.flashing = r.state == "todo"
    local pulse = b.flashing and db().levelFlash ~= false and not moving
    for _, ag in ipairs(b.pulses or {}) do
        if pulse and not ag:IsPlaying() then ag:Play() elseif not pulse and ag:IsPlaying() then ag:Stop() end
    end
    if lvMenu and lvMenu:IsShown() and lvMenu.owner == b then OpenLevelMenu(b) end   -- keep the column current
end

-- "+8% / XP" in the small window beside the icons (not secure: fine in a fight too). It sits before the icons,
-- always (the strip keeps room for it at the screen's left edge).
local function PaintBonus()
    local box = lv and lv.bonusBox
    if not box then return end
    local b = ns.levelBonus
    local pct = b and (b.food + b.bag) or 0
    local rested = b and b.rested or 0
    local top = pct > 0 and ("|cff40ff40+" .. pct .. "%|r") or (rested > 0 and "|cff80b8ffR|r" or "")
    local bottom = rested > 0 and ("|cff80b8ff" .. (pct > 0 and "R " or "") .. rested .. "%|r") or (pct > 0 and "|cffccccccXP|r" or "")
    local c = ns.levelCamp
    if top == "" and bottom == "" and c then   -- no XP bonus, but a camp: "Camp" and its time
        local left = c.expires and (c.expires - GetTime()) or (c.sitExpires and (c.sitExpires - GetTime())) or 0
        top = "|cffffd100Camp|r"
        bottom = "|cffcccccc" .. (left >= 60 and (math.floor(left / 60) .. "m") or (math.ceil(math.max(0, left)) .. "s")) .. "|r"
    end
    box.camp:SetShown(c ~= nil)
    if c then box.camp:SetDesaturated(c.expires == nil) end   -- grey while you're still sitting for it
    local key = top .. "|" .. bottom
    if lv.bonusText ~= key then
        lv.bonusText = key
        lv.bonus:SetText(top)
        lv.bonus2:SetText(bottom)
        if pct > 0 then box.edge:SetColorTexture(0.25, 0.9, 0.3, 1)
        elseif rested > 0 then box.edge:SetColorTexture(0.5, 0.72, 1, 1)
        else box.edge:SetColorTexture(1, 0.6, 0.2, 1) end   -- only the camp
        box:SetShown(key ~= "|")
    end
end

function ns.RefreshLevel()
    if not lv then return end
    local d = db()
    local all = d.levelHelper ~= false and ns.LevelStatus() or nil
    PaintBonus()
    if InCombatLockdown() then
        -- the icons are secure buttons: in a fight they can't be shown, hidden, moved or given a new item,
        -- so only the ones already showing are repainted (it hides just before a fight, see below)
        if lv:IsShown() then
            local fkey = tostring(ns.levelVersion)   -- (nothing new since the last paint of this fight: only the clocks)
            if lv.fightKey == fkey then
                for _, b in ipairs(lv.icons) do
                    if b.row and b:IsShown() then ns.PaintLevelTimer(b, b.row) end
                end
                return
            end
            lv.fightKey = fkey
            local bySlot = {}
            for _, r in ipairs(all or {}) do if r.slot then bySlot[r.slot] = r end end
            for _, b in ipairs(lv.icons) do
                local r = b.row and bySlot[b.row.slot]
                if r and b:IsShown() then PaintLevelIcon(b, r) end
            end
        end
        return
    end
    lv.fightKey = nil
    local show = all ~= nil
    if show and not moving and IsInInstance then   -- (never in a battleground or an arena)
        local _, kind = IsInInstance()
        if kind == "pvp" or kind == "arena" then show = false end
    end
    if show and not moving and d.levelHideInstance and IsInInstance then
        local inside, kind = IsInInstance()
        if inside and (kind == "party" or kind == "raid") then show = false end
    end
    local rows = {}
    for _, r in ipairs(all or {}) do
        if not d.levelMissing or r.state == "todo" or r.state == "wait" or moving then rows[#rows + 1] = r end
    end
    if #rows == 0 then show = false end
    if not show then
        lv.painted = nil
        lv:Hide()
        if lvLabel then lvLabel:Hide() end
        if lvMenu then lvMenu:Hide() end
        return
    end
    -- nothing new since last time (the list is worked out once a second): leave it be
    local key = tostring(ns.levelVersion) .. tostring(moving) .. tostring(d.levelMissing)   -- (a count: never a reused table)
    if lv.painted == key and lv:IsShown() then
        for _, b in ipairs(lv.icons) do   -- only the clocks run on
            if b.row and b:IsShown() then ns.PaintLevelTimer(b, b.row) end
        end
        return
    end
    lv.painted = key
    for i, b in ipairs(lv.icons) do
        local r = rows[i]
        if r then
            PaintLevelIcon(b, r)
            b:SetAttribute("macrotext1", UseMacro(r.use))
            b:EnableMouse(not moving)   -- while unlocked the whole strip drags
            b:Show()
        else
            b.row, b.flashing = nil, false
            if b.pulse1 then b.pulse1:Stop() end
            if b.pulse2 then b.pulse2:Stop() end
            b:SetAttribute("macrotext1", "")
            b:Hide()
        end
    end
    local n = math.min(#rows, LV_MAX)
    lv.naturalW = LevelWidth(n)
    lv:SetSize(lv.naturalW, LV_H)
    lv:Show()
    LevelLabel()
end

-- Hide just before a fight starts (still allowed then), back when it's over.
local lvEvents = CreateFrame("Frame")
lvEvents:RegisterEvent("PLAYER_REGEN_DISABLED")
lvEvents:RegisterEvent("PLAYER_REGEN_ENABLED")
lvEvents:SetScript("OnEvent", function(_, event) ns.Safe("xp boosts", function()
    if event == "PLAYER_REGEN_ENABLED" and ns.levelPending and ns.db then   -- a reload in a fight: made now
        ns.levelPending = nil
        lv = BuildLevel()
        ns.levelFrame = lv
        local xbf = ns.XPBarFrame and ns.XPBarFrame()   -- (an XP bar placed while these weren't made yet: placed again, under them)
        if xbf then xbf.placedKey = nil end
    end
    if not (ns.db and lv) then return end
    if event == "PLAYER_REGEN_DISABLED" then
        if lvMenu then lvMenu:Hide() end
        if db().levelHideCombat ~= false and not moving then
            lv:Hide()
            if lvLabel then lvLabel:Hide() end
        end
    else
        ns.RefreshLevel()
    end
end) end)

function ns.LevelMove(on)
    if not lv or InCombatLockdown() then return end
    ShowGrips(lv, on)
    lv:EnableMouseWheel(on and true or false)
    if not on then
        SavePoint(lv, "levelPoint")
        if lvLabel then lvLabel:Hide() end
    end
    ns.RefreshLevel()
    if ns.XPBarMove then ns.XPBarMove(on) end
end

-- Sizes without dragging (WatchX settings > SIZE, /wx size): on a small screen, a MacBook's, the bars can be made
-- bigger with a click. Each keeps its top-left where it is. Under the mini bar, the Enemies list, the XP bar and the
-- alert follow the mini bar's size.
ns.SIZE_KEYS = { "miniScale", "nearbyScale", "xpBarScale", "levelScale", "rebuffScale" }
function ns.GetSize(key)
    if key == "nearbyScale" and nb and nb.attached then key = "miniScale" end
    return ClampScale(db()[key])
end
function ns.SetSize(key, value)
    if InCombatLockdown() then ns.Print("Sizes can't change in a fight. Try again after it.") return false end
    if key == "nearbyScale" and nb and nb.attached then key = "miniScale" end   -- under the mini bar: it has the mini bar's size
    local new = ClampScale(value)
    db()[key] = new
    local frames = {
        miniScale = { mini, "miniPoint" },
        nearbyScale = { nb and not nb.attached and nb or nil, "nearbyPoint" },
        xpBarScale = { ns.XPBarFrame and ns.XPBarFrame() or nil, "xpBarPoint" },
        levelScale = { lv, "levelPoint" },
        rebuffScale = { ns.RebuffFrame and ns.RebuffFrame() or nil, "rebuffPoint" },
    }
    local fr, pt = frames[key] and frames[key][1], frames[key] and frames[key][2]
    if key == "xpBarScale" and fr and (fr.compact or not db().xpBarPoint) then fr = nil end   -- (follows the mini bar / the icons)
    if fr then
        SetScaleKeepTop(fr, new)
        SavePoint(fr, pt)
    end
    if key == "levelScale" and lv then ns.ApplyLevelLayout() end
    if key == "xpBarScale" then
        local xbf = ns.XPBarFrame and ns.XPBarFrame()
        if xbf then xbf.placedKey = nil end
    end
    if key ~= "levelScale" and key ~= "rebuffScale" then ns.ApplyLayout() end
    if ns.RefreshXPBar then ns.Safe("XP bar", ns.RefreshXPBar) end
    if key == "rebuffScale" and ns.RefreshRebuff then ns.Safe("rebuff icons", ns.RefreshRebuff) end
    return true
end

-- A profile switch: its spot and size (out of combat – it holds secure icons).
function ns.ApplyLevelLayout()
    if not lv or InCombatLockdown() then return end
    lv:SetScale(LevelScale())
    LoadPoint(lv, "levelPoint", { "TOPRIGHT", "TOPRIGHT", -240, -440 })
    lv.painted = nil
    ns.RefreshLevel()
end

-- ---------------------------------------------------------------- XP bar (until max level)
-- Under the XP boosts icons: your XP with rested, finished quests (orange) and unfinished ones (faint gold) on the
-- bar, time this level and this session, XP an hour and when you'll level. A plain frame: shows in combat too.
-- Its own function (not a do-block): UI.lua's main chunk is close to Lua's 200-locals limit.
(function()
    local xb, xbLabel
    local XB_W, XB_H, XB_BAR = 330, 52, 18
    local session = { start = time(), xp = 0 }
    local played = { level = nil, at = nil }
    local quests = { done = 0, todo = 0, at = 0 }
    local lastXP, lastMax

    local function Num(n)
        n = n or 0
        if n >= 1e6 then return ("%.1fm"):format(n / 1e6) end
        if n >= 1e3 then return ("%.1fk"):format(n / 1e3) end
        return tostring(math.floor(n + 0.5))
    end
    local function Dur(s)
        s = math.max(0, math.floor(s or 0))
        local d, h, m = math.floor(s / 86400), math.floor(s / 3600) % 24, math.floor(s / 60) % 60
        if d > 0 then return ("%dd %dh"):format(d, h) end
        if h > 0 then return ("%dh %dm"):format(h, m) end
        if m > 0 then return ("%dm %ds"):format(m, s % 60) end
        return s .. "s"
    end
    local function N(v) return tonumber(ns.Plain(v)) end   -- (a hidden one: nil – "x and nil or v" kept it)

    -- XP from the quests in your log: finished ones (hand them in) and the rest.
    -- Two ways, by client: the modern quest log (C_QuestLog: the reward by quest ID) or the classic one (the reward
    -- of the selected quest: each one is selected in turn and your selection put back, skipped while the quest log
    -- is open so nothing jumps under your mouse).
    -- a quest with nothing to do ("Report to Gryan Stoutmantle", "Take it to …"): the game never calls it complete, but
    -- it's ready to hand in the moment you have it (as Questie shows: Done). Not a failed one.
    local function NoGoals(i, id)
        local Q = C_QuestLog
        if id and Q and Q.IsFailed then
            local ok, f = pcall(Q.IsFailed, id)
            if ok and f == true then return false end
        end
        if id and Q and Q.GetNumQuestObjectives then
            local ok, n = pcall(Q.GetNumQuestObjectives, id)
            n = ok and N(n)
            if n then return n == 0 end
        end
        if GetNumQuestLeaderBoards then
            local ok, n = pcall(GetNumQuestLeaderBoards, i)
            n = ok and N(n)
            if n then return n == 0 end
        end
        return false
    end
    local function ScanQuests()
        quests.at = GetTime()
        local done, todo = 0, 0
        local Q = C_QuestLog
        if Q and Q.GetInfo and Q.GetNumQuestLogEntries and GetQuestLogRewardXP then
            local n = N(Q.GetNumQuestLogEntries()) or 0
            for i = 1, n do
                local ok, info = pcall(Q.GetInfo, i)
                local id = ok and type(info) == "table" and not info.isHeader and not info.isHidden and N(info.questID)
                if id then
                    local okx, v = pcall(GetQuestLogRewardXP, id)
                    local xp = okx and N(v) or 0
                    local okc, c = pcall(Q.IsComplete or function() return info.isComplete end, id)
                    if (okc and (c == true or c == 1)) or NoGoals(i, id) then done = done + xp else todo = todo + xp end
                end
            end
        elseif GetQuestLogTitle and GetQuestLogRewardXP and SelectQuestLogEntry and GetQuestLogSelection then
            if QuestLogFrame and QuestLogFrame:IsShown() then return end
            local n = N(GetNumQuestLogEntries and (GetNumQuestLogEntries())) or 0
            local sel = N(GetQuestLogSelection()) or 0
            for i = 1, n do
                local ok, title, _, _, isHeader, _, isComplete = pcall(GetQuestLogTitle, i)
                if ok and title and not isHeader then
                    pcall(SelectQuestLogEntry, i)
                    local okx, v = pcall(GetQuestLogRewardXP)
                    local xp = okx and N(v) or 0
                    if isComplete == 1 or isComplete == true or (isComplete ~= -1 and NoGoals(i)) then done = done + xp else todo = todo + xp end
                end
            end
            pcall(SelectQuestLogEntry, sel)
        else
            return
        end
        quests.done, quests.todo = done, todo
    end

    local function Seg(parent, layer, r, g, b, a)
        local t = parent:CreateTexture(nil, layer)
        t:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        t:SetVertexColor(r, g, b, a or 1)
        t:Hide()
        return t
    end
    local function Place(t, x0, x1, bar)
        if x1 - x0 < 0.5 then t:Hide() return end
        bar = bar or xb.bar
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", bar, "TOPLEFT", x0, 0)
        t:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", x0, 0)
        t:SetWidth(x1 - x0)
        t:Show()
    end
    -- the quests still to do: a thin line along the bottom (filling the bar's whole height it looked full – heavy)
    local function PlaceStrip(t, x0, x1, bar)
        if x1 - x0 < 0.5 then t:Hide() return end
        bar = bar or xb.bar
        t:ClearAllPoints()
        t:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", x0, 0)
        t:SetWidth(x1 - x0)
        t:SetHeight(math.max(2, math.floor((bar:GetHeight() or 10) * 0.28 + 0.5)))
        t:Show()
    end
    -- rested: a bright line along the top (over the finished quests too – a dark blue under them was lost)
    local function PlaceTop(t, x0, x1, bar)
        if x1 - x0 < 0.5 then t:Hide() return end
        bar = bar or xb.bar
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", bar, "TOPLEFT", x0, 0)
        t:SetWidth(x1 - x0)
        t:SetHeight(math.max(2, math.floor((bar:GetHeight() or 10) * 0.35 + 0.5)))
        t:Show()
    end
    -- the parts' colours: rested a light blue, ready to hand in orange, in progress a clear gold (bright enough to
    -- see on the bar's dark empty part)
    local C_REST, C_DONE, C_TODO = { 0.4, 0.78, 1 }, { 1, 0.55, 0.1 }, { 1, 0.86, 0.35 }
    -- Blizzard's XP colours: blue while you have rested, purple without. Quests in soft gold.
    local XP_RESTED, XP_NORMAL = { 0.0, 0.39, 0.88 }, { 0.58, 0.0, 0.55 }
    local function Ticks(parent, layer)   -- the nine marks every 10 %, like Blizzard's bar
        local t = {}
        for i = 1, 9 do
            local tex = parent:CreateTexture(nil, layer or "OVERLAY")
            tex:SetColorTexture(0, 0, 0, 0.55)
            tex:SetWidth(1)
            t[i] = tex
        end
        return t
    end
    local function PlaceTicks(ticks, bar, w)
        for i, tex in ipairs(ticks) do
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", bar, "TOPLEFT", math.floor(w * i / 10 + 0.5), 0)
            tex:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", math.floor(w * i / 10 + 0.5), 0)
        end
    end
    -- A small colour key, the same colours as on the bar.
    local function Key(r, g, b)
        return ("|TInterface\\Buttons\\WHITE8X8:10:10:0:0:8:8:0:8:0:8:%d:%d:%d|t "):format(r * 255, g * 255, b * 255)
    end
    -- the lines (the game's own XP bar has its own level and XP lines: only the rest is added there)
    -- the XP each level takes (classic's – Forever's match it): to see how far into the next level your finished
    -- quests take you. A level that doesn't match: the next taken as big as this one.
    local XP_LEVEL = { 400, 900, 1400, 2100, 2800, 3600, 4500, 5400, 6500, 7600, 8800, 10100, 11400, 12900, 14400, 16000,
        17700, 19400, 21300, 23200, 25200, 27300, 29400, 31700, 34000, 36400, 38900, 41400, 44300, 47400, 50800, 54500,
        58600, 62800, 67100, 71600, 76100, 80800, 85700, 90700, 95800, 101000, 106300, 111800, 117500, 123200, 129100,
        135100, 141200, 147500, 153900, 160400, 167100, 173900, 180800, 187900, 195000, 202300, 209800 }
    -- with the finished quests handed in: "= 95.3%", or past this level "= level 39 · 7.0%"
    local function WithDone(d, extra)
        local level, have, max = d.level, d.cur + extra, d.max
        local trust = XP_LEVEL[level] == d.max
        local top = ns.MaxLevel and ns.MaxLevel() or 60
        while have >= max and level < top do
            have, level = have - max, level + 1
            if level >= top then return ("= level %d"):format(level) end
            max = (trust and XP_LEVEL[level]) or max
        end
        if level == d.level then return ("= %.1f%%"):format(have / max * 100) end
        return ("= level %d · %.1f%%"):format(level, have / max * 100)
    end
    ns.XPWithDone = WithDone   -- (tests)
    local function XPTipLines(d, short)
        if not short then
            local xc = d.rested > 0 and XP_RESTED or XP_NORMAL
            GameTooltip:AddDoubleLine("Level " .. d.level, ("%.1f%%"):format(d.cur / d.max * 100), 1, 0.82, 0, 1, 1, 1)
            GameTooltip:AddDoubleLine(Key(xc[1], xc[2], xc[3]) .. "XP", Num(d.cur) .. " / " .. Num(d.max) .. "  |cffaaaaaa(" .. Num(d.max - d.cur) .. " to go)|r",
                1, 1, 1, 1, 1, 1)
        end
        if d.rested > 0 then
            GameTooltip:AddDoubleLine(Key(C_REST[1], C_REST[2], C_REST[3]) .. "Rested |cffaaaaaa– double XP from kills|r", Num(d.rested)
                .. ("  |cffaaaaaa(%.0f%%)|r"):format(d.rested / d.max * 100), 0.5, 0.75, 1, 1, 1, 1)
        else
            GameTooltip:AddDoubleLine(Key(0.25, 0.25, 0.25) .. "Rested", "none", 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
        end
        GameTooltip:AddDoubleLine(Key(C_DONE[1], C_DONE[2], C_DONE[3]) .. "Ready to hand in", (quests.done > 0 and ("+" .. Num(quests.done) .. "  |cffaaaaaa" .. WithDone(d, quests.done) .. "|r") or "none"),
            1, 0.6, 0.2, 1, 1, 1)
        GameTooltip:AddDoubleLine(Key(C_TODO[1], C_TODO[2], C_TODO[3]) .. "Quests in progress", quests.todo > 0 and Num(quests.todo) or "none", 0.8, 0.7, 0.4, 1, 1, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddDoubleLine("Time this level", played.level and Dur(played.level + time() - played.at) or "–", 0.7, 0.7, 0.7, 1, 1, 1)
        GameTooltip:AddDoubleLine(session.reset and "Since you reset" or "This session", "+" .. Num(session.xp) .. " XP  |cffaaaaaain " .. Dur(time() - session.start) .. "|r", 0.7, 0.7, 0.7, 1, 1, 1)
        GameTooltip:AddDoubleLine("XP an hour", d.rate and Num(d.rate) or "–", 0.7, 0.7, 0.7, 1, 1, 1)
        GameTooltip:AddDoubleLine("Next level in", d.rate and ("|cff40ff40" .. Dur((d.max - d.cur) / d.rate * 3600) .. "|r") or "|cffaaaaaa– after your first kill|r", 0.7, 0.7, 0.7, 1, 1, 1)
    end
    local function ShowXPTip(owner, d, settingsLine)
        if not d then return end
        GameTooltip:SetOwner(owner, "ANCHOR_TOP")
        XPTipLines(d)
        if settingsLine then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("|cffffd100Shift-click:|r count XP an hour again from now (farming)", 0.8, 0.8, 0.8)
            GameTooltip:AddLine("|cffffd100Right-click:|r settings", 0.8, 0.8, 0.8)
        end
        GameTooltip:Show()
    end

    -- The game's own XP bar (at the bottom): the same quest colours on it – ready to hand in, in progress – and
    -- WatchX's lines under its tooltip (ready: orange, in progress: faint gold). Its textures on that bar; nothing of the game's is moved or replaced.
    local blizz = { data = nil }
    local function BlizzXPBar()
        local M = StatusTrackingBarManager
        for _, cont in pairs(M and type(M.barContainers) == "table" and M.barContainers or {}) do
            for _, bar in pairs(type(cont) == "table" and type(cont.bars) == "table" and cont.bars or {}) do
                if type(bar) == "table" and type(rawget(bar, "StatusBar")) == "table"
                        and ((ExpBarMixin and bar.Update == ExpBarMixin.Update)
                        or type(rawget(bar, "ExhaustionTick")) == "table" or type(rawget(bar, "ExhaustionLevelFillBar")) == "table") then
                    return bar, bar.StatusBar, cont
                end
            end
        end
        if MainMenuExpBar then return MainMenuExpBar, MainMenuExpBar end   -- (the classic one)
    end
    ns.BlizzXPBar = BlizzXPBar
    function ns.BlizzXPBarSegs() return blizz end   -- (tests)
    -- /wx xpbar why: the game's XP bar and WatchX's parts on it (to see why one sits wrong)
    function ns.BlizzXPWhy()
        local P = ns.Print or print
        local bar, sb = BlizzXPBar()
        if not sb then P("WatchX can't find the game's XP bar.") return end
        local fill = sb.GetStatusBarTexture and sb:GetStatusBarTexture()
        local function R(r) local l, t, w, h = r:GetLeft(), r:GetTop(), r:GetWidth(), r:GetHeight() return ("%s,%s %sx%s"):format(tostring(l and math.floor(l)), tostring(t and math.floor(t)), tostring(w and math.floor(w)), tostring(h and math.floor(h))) end
        P(("The game's XP bar is %s at %s.%s"):format(tostring(sb.GetName and sb:GetName()), R(sb),
            fill and (" Its fill is at " .. R(fill) .. ", layer " .. table.concat({ tostring((fill:GetDrawLayer())), tostring(select(2, fill:GetDrawLayer())) }, " ") .. ".")
                or " It has no fill."))
        for _, k in ipairs({ "done", "todo", "rest", "tint" }) do
            local t = blizz[k]
            if t then P(("  WatchX's %s part is %s, layer %s %s, at %s."):format(k, t:IsShown() and "shown" or "hidden", tostring((t:GetDrawLayer())),
                tostring(select(2, t:GetDrawLayer())), R(t))) end
        end
    end
    local function BlizzTip(owner)
        local d = blizz.data
        if not d or db().blizzXPBar == false then return end
        if GameTooltip.watchxXP == GetTime() then return end   -- (the bar and its parts may all say "entered")
        GameTooltip.watchxXP = GetTime()
        if not GameTooltip:IsShown() or GameTooltip:GetOwner() ~= owner then
            GameTooltip:SetOwner(owner, "ANCHOR_TOP")
            XPTipLines(d)
        else
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("WatchX", ACCENT[1], ACCENT[2], ACCENT[3])
            XPTipLines(d, true)
        end
        GameTooltip:Show()
    end
    local function PaintBlizz(d)
        local bar, sb, cont = BlizzXPBar()
        if not sb then return end
        if not blizz.sb or blizz.sb ~= sb then
            blizz.sb = sb
            -- in the game's own look: solid, shaded like its fill (light on top, darker below) – see-through and flat
            -- they looked washed out next to it. A layer under its fill (they start where it ends: never over it), so
            -- the bar's frame, dividers and gloss go over them as over the fill – over them, they stuck out past the
            -- classic UI's frame (seen in game)
            local fill = sb.GetStatusBarTexture and sb:GetStatusBarTexture()
            local below = { OVERLAY = "ARTWORK", ARTWORK = "BORDER", BORDER = "BACKGROUND", BACKGROUND = "BACKGROUND" }
            local layer, sub = "BORDER", 3
            if fill and fill.GetDrawLayer then
                local ok, l = pcall(fill.GetDrawLayer, fill)
                if ok and type(l) == "string" and below[l] then layer = below[l] end
            end
            local function Shaded(r, g, b, a)
                local t = Seg(sb, layer, r, g, b, a)
                t:SetTexture("Interface\\Buttons\\WHITE8X8")
                t:SetVertexColor(1, 1, 1, 1)
                if not ns.FXGradient(t, { r * 0.8, g * 0.8, b * 0.8 }, { r, g, b }, "VERTICAL", a, a) then t:SetVertexColor(r, g, b, a) end
                return t
            end
            blizz.done = Shaded(C_DONE[1], C_DONE[2], C_DONE[3], 1)               -- finished quests: orange
            blizz.todo = Seg(sb, layer, C_TODO[1], C_TODO[2], C_TODO[3], 0.95)   -- unfinished ones: a line along the bottom
            blizz.rest = Seg(sb, layer, C_REST[1], C_REST[2], C_REST[3], 1)      -- rested: a line along the top, over them
            blizz.tint = Seg(sb, layer, 1, 1, 1, 0)                              -- (no longer: rested's line shows over the orange)
            local function At(t, n) pcall(t.SetDrawLayer, t, layer, math.min(7, sub + n)) end
            At(blizz.todo, 1); At(blizz.done, 2); At(blizz.rest, 3); At(blizz.tint, 4)
            if ns.DarkKeep then   -- (the whole game dark: these keep their colours – they're WatchX's, not the game's art)
                ns.DarkKeep(blizz.done); ns.DarkKeep(blizz.todo); ns.DarkKeep(blizz.rest); ns.DarkKeep(blizz.tint)
            end
            local frs = { bar, sb, cont }
            for i = 1, 3 do
                local fr = frs[i]
                if fr and fr.HookScript then
                    pcall(fr.HookScript, fr, "OnEnter", function(self) ns.Safe("xp bar", BlizzTip, self) end)
                end
            end
        end
        local on = d and db().blizzXPBar ~= false and sb:IsVisible()
        if not on then blizz.done:Hide(); blizz.todo:Hide(); blizz.rest:Hide(); blizz.tint:Hide() return end
        local w = sb:GetWidth() or 0
        if w <= 0 then return end
        local function X(v) return math.min(w, math.max(0, v / d.max * w)) end
        Place(blizz.done, X(d.cur), X(d.cur + quests.done), sb)
        PlaceStrip(blizz.todo, X(d.cur + quests.done), X(d.cur + quests.done + quests.todo), sb)
        PlaceTop(blizz.rest, X(d.cur), X(d.cur + d.rested), sb)
        blizz.tint:Hide()
    end

    local function Build()
        local f = CreateFrame("Frame", "WatchXXPBar", UIParent)
        f:SetFrameStrata("MEDIUM")
        f:SetClampedToScreen(true)
        f:SetMovable(true)
        f:SetSize(db().xpBarWidth or XB_W, XB_H)
        f:SetScale(ClampScale(db().xpBarScale))
        Flat(f)
        f.top1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.top1:SetPoint("TOPLEFT", f, "TOPLEFT", 7, -5)
        f.top2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.top2:SetPoint("TOPRIGHT", f, "TOPRIGHT", -7, -5)
        f.bar = CreateFrame("Frame", nil, f)
        f.bar:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -18)
        f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -18)
        f.bar:SetHeight(XB_BAR)
        local back = f.bar:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(ns.Tone(0.08, 0.06, 0.04, 0.9))
        f.rest = Seg(f.bar, "ARTWORK", C_REST[1], C_REST[2], C_REST[3], 1)      -- rested: a line along the top, over the quests
        f.todo = Seg(f.bar, "ARTWORK", C_TODO[1], C_TODO[2], C_TODO[3], 0.95)   -- unfinished quests: a line along the bottom
        f.done = Seg(f.bar, "ARTWORK", C_DONE[1], C_DONE[2], C_DONE[3], 0.85)   -- finished quests: orange
        f.cur = Seg(f.bar, "ARTWORK", XP_RESTED[1], XP_RESTED[2], XP_RESTED[3], 1)   -- your XP
        f.tint = Seg(f.bar, "ARTWORK", 0.55, 0.82, 1, 0.45)       -- rested over the finished quests: a light blue tint
        f.rest:SetDrawLayer("ARTWORK", 4)
        f.done:SetDrawLayer("ARTWORK", 2)   -- (over rested: rested from your XP would hide them)
        f.cur:SetDrawLayer("ARTWORK", 2)
        f.tint:SetDrawLayer("ARTWORK", 3)
        f.ticks = Ticks(f.bar, "ARTWORK")
        for _, t in ipairs(f.ticks) do t:SetDrawLayer("ARTWORK", 4) end
        local edge = CreateFrame("Frame", nil, f.bar)
        edge:SetAllPoints()
        edge:SetFrameLevel(f.bar:GetFrameLevel() + 1)
        if Backdrop(edge, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8 }) then
            edge:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 0.9)
        end
        f.lvl = edge:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.lvl:SetPoint("LEFT", f.bar, "LEFT", 6, 0)
        f.mid = edge:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.mid:SetPoint("CENTER", f.bar, "CENTER", 0, 0)
        f.pct = edge:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.pct:SetPoint("RIGHT", f.bar, "RIGHT", -6, 0)
        f.bot1 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.bot1:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 7, 5)
        f.bot2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.bot2:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -7, 5)
        f.bot2:SetPoint("LEFT", f.bot1, "RIGHT", 8, 0)
        f.bot2:SetJustifyH("RIGHT")
        f.bot2:SetWordWrap(false)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        ns.MoveHover(f, function(self) return not self.compact end)
        f:SetScript("OnDragStart", function(self)
            if moving and not self.compact then self.dragging = true; self:StartMoving() end
        end)
        f:SetScript("OnDragStop", function(self)
            if not self.dragging then return end   -- a stray drag while locked doesn't move or save it
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end
            SavePoint(self, "xpBarPoint")
            ns.RefreshXPBar()
        end)
        f:SetScript("OnMouseUp", function(self, button)
            if button == "LeftButton" and IsShiftKeyDown() and not moving then   -- farming: count from now
                ns.ResetXPSession()
                if self:IsMouseOver() then ShowXPTip(self, self.data, true) end
                return
            end
            if button ~= "RightButton" then return end
            if moving then ns.ResetXPBar() elseif ns.OpenLevelSettings then ns.OpenLevelSettings() end
        end)
        f:SetScript("OnEnter", function(self)
            if not moving then ShowXPTip(self, self.data, true) end
        end)
        f:SetScript("OnLeave", GameTooltip_Hide)
        AddGrips(f, function(self, st, cx, cy)
            SizeTo(self, st, cx, cy, XB_H, "xpBarScale", "xpBarWidth")
            self:SetWidth(db().xpBarWidth or XB_W)
            ns.RefreshXPBar()
        end, function(self) SavePoint(self, "xpBarPoint") end)
        f:Hide()
        return f
    end

    -- Compact (under the Nearby list): just the bar; the rest is in the tooltip.
    local XB_SMALL = 12   -- the bar's height in the compact one
    local function Layout(compact)
        if xb.compact == compact then return end
        xb.compact = compact
        for _, fs in ipairs({ xb.top1, xb.top2, xb.bot1, xb.bot2, xb.mid }) do fs:SetShown(not compact) end
        for _, fs in ipairs({ xb.lvl, xb.pct }) do fs:SetFontObject(compact and "GameFontHighlightSmall" or "GameFontHighlight") end
        xb.bar:ClearAllPoints()
        local y = compact and -4 or -18
        xb.bar:SetPoint("TOPLEFT", xb, "TOPLEFT", compact and 4 or 6, y)
        xb.bar:SetPoint("TOPRIGHT", xb, "TOPRIGHT", compact and -4 or -6, y)
        xb.bar:SetHeight(compact and XB_SMALL or XB_BAR)
        xb:SetHeight(compact and (XB_SMALL + 8) or XB_H)
    end
    -- the room it takes in the stack under the mini bar (for the Nearby list under it)
    function ns.XPBarSlot()
        if xb and xb.compact and xb:IsShown() then return (xb:GetHeight() or 0) + 1 end
        return 0
    end
    -- the bottom of the small one in the stack (UIParent units), for the yellow bar under it
    function ns.XPBarBottom()
        if not (xb and xb.compact and xb:IsShown()) then return nil end
        local b = xb:GetBottom()
        return b and b * (xb:GetScale() or 1) or nil
    end
    local function Position()
        xb:ClearAllPoints()
        xb.attachedTo = nil
        if db().xpBarAttach ~= false and mini and ns.UnderMini then   -- between the mini bar and the Nearby list
            xb.attachedTo = mini
            xb:SetScale(mini:GetScale() or 1)
            xb:SetWidth(ns.StackWidth())
            ns.UnderMini(xb, 0)
            return
        end
        xb:SetScale(ClampScale(db().xpBarScale))
        xb:SetWidth(db().xpBarWidth or XB_W)
        if db().xpBarPoint then
            LoadPoint(xb, "xpBarPoint", { "TOP", "TOP", 0, -200 })
        elseif lv then   -- under the XP boosts icons until you move it
            xb:SetPoint("TOPLEFT", lv, "BOTTOMLEFT", 0, -4)
        else
            LoadPoint(xb, "xpBarPoint", { "TOPRIGHT", "TOPRIGHT", -240, -500 })
        end
    end

    function ns.RefreshXPBar()
        if not ns.db then return end
        local d = db()
        local level = N(UnitLevel("player")) or 0
        local show = d.xpBar ~= false and level > 0 and level < (ns.MaxLevel and ns.MaxLevel() or 60)
        if show and not moving and d.levelHideInstance and IsInInstance then
            local inside, kind = IsInInstance()
            if inside and (kind == "party" or kind == "raid") then show = false end
        end
        local function HideOwn()
            if xb and xb:IsShown() then
                xb:Hide()
                if xb.compact and ns.AttachNearby then ns.AttachNearby() end
            end
            if xbLabel then xbLabel:Hide() end
        end
        local leveling = level > 0 and level < (ns.MaxLevel and ns.MaxLevel() or 60)
        if not (show or (leveling and d.blizzXPBar ~= false)) then
            HideOwn()
            blizz.data = nil
            -- (the game's bar: WatchX's marks taken off it once – none put on it at max level, where this comes
            -- every second)
            if blizz.sb and not blizz.off then ns.Safe("xp bar", PaintBlizz, nil) end
            blizz.off = true
            return
        end
        blizz.off = nil
        local cur, max = N(UnitXP("player")) or 0, N(UnitXPMax("player")) or 1
        if max <= 0 then max = 1 end
        local rested = N(GetXPExhaustion and GetXPExhaustion()) or 0
        if GetTime() - quests.at > 30 then ScanQuests() end
        local now = time()
        local spent = now - session.start
        local rate = (session.xp > 0 and spent > 60) and (session.xp / spent * 3600) or nil
        local data = { level = level, cur = cur, max = max, rested = rested, rate = rate }
        blizz.data = leveling and data or nil
        ns.Safe("xp bar", PaintBlizz, blizz.data)   -- (the game's own XP bar)
        if not show then
            HideOwn()
            return
        end
        if not xb then xb = Build() end
        local compact = d.xpBarAttach ~= false
        Layout(compact)
        local key = compact and (ns.StackKey() .. math.floor(ns.StackWidth() + 0.5) .. tostring(mini and mini:GetScale())) or "own"
        local wasShown = xb:IsShown()
        if xb.placedKey ~= key then
            xb.placedKey = key
            Position()
        end
        local w = xb.bar:GetWidth() or 300
        local function X(v) return math.min(w, math.max(0, v / max * w)) end
        local c = rested > 0 and XP_RESTED or XP_NORMAL
        xb.cur:SetVertexColor(c[1], c[2], c[3], 1)
        PlaceTicks(xb.ticks, xb.bar, w)
        Place(xb.cur, 0, X(cur))
        Place(xb.done, X(cur), X(cur + quests.done))
        PlaceStrip(xb.todo, X(cur + quests.done), X(cur + quests.done + quests.todo))
        PlaceTop(xb.rest, X(cur), X(cur + rested))
        xb.tint:Hide()
        xb.data = data
        xb.lvl:SetText(compact and ("Lvl " .. level) or ("Level " .. level))
        xb.mid:SetText(Num(cur) .. " / " .. Num(max) .. "  |cffffd100(" .. Num(max - cur) .. ")|r")
        -- XP an hour first, when ticked (on unless switched off) and there's been a kill or a quest to measure
        local perHour = (rate and d.xpRateOnBar ~= false) and ("|cffaaaaaa" .. Num(rate) .. "/h|r  ") or ""
        xb.pct:SetText(perHour .. ("%.1f%%"):format(cur / max * 100)
            .. ((quests.done > 0 and not compact) and ("  |cffffa020(%.1f%%)|r"):format(math.min(100, (cur + quests.done) / max * 100)) or ""))
        xb.top1:SetText("This level: |cffffd100" .. (played.level and Dur(played.level + now - played.at) or "–") .. "|r")
        xb.top2:SetText("Session: |cffffd100" .. Dur(spent) .. "|r  ·  +" .. Num(session.xp) .. " XP"
            .. (rate and ("  ·  " .. Num(rate) .. "/h") or ""))
        xb.bot1:SetText("Level in: |cffffd100" .. (rate and Dur((max - cur) / rate * 3600) or "–") .. "|r")
        xb.bot2:SetText(("|cffff9a33Done %s|r  ·  |cffbfa060Quests %s|r  ·  |cff80b8ffRested %s (%.0f%%)|r"):format(
            Num(quests.done), Num(quests.todo), Num(rested), rested / max * 100))
        xb:EnableMouse(true)
        xb:Show()
        if compact and not wasShown and ns.AttachNearby then ns.AttachNearby() end   -- make room under it
        if moving and not compact then
            xbLabel = xbLabel or MakeLabel("WatchXXPBarLabel")
            xbLabel:Set(xb, "|cffffd100XP bar|r · drag to move · right edge: width · bottom edge: text size · right-click: back under the icons")
        elseif xbLabel then
            xbLabel:Hide()
        end
    end

    -- Shift-click the bar (or /wx xp reset): XP an hour counts again from now – to see what a farming spot gives
    function ns.ResetXPSession()
        session.start, session.xp, session.reset = time(), 0, true
        ns.Print("XP an hour counts again from now.")
        ns.RefreshXPBar()
    end

    -- the mini bar or the red bar changed: the compact one moves with them at once (not on its next tick)
    function ns.PlaceXPBar()
        if xb and xb.compact and xb:IsShown() then Position() end
    end

    function ns.XPBarFrame() return xb end
    function ns.XPBarMove(on)
        if not xb then return end
        if not on and xb.dragging then xb.dragging = nil; xb:StopMovingOrSizing() end
        ShowGrips(xb, on and not xb.compact)
        -- saved only when it has its own spot (dragged there): one still hanging under the icons keeps following them
        local rel = select(2, xb:GetPoint())
        if not on and not xb.compact and (rel == nil or rel == UIParent) then SavePoint(xb, "xpBarPoint") end
        ns.RefreshXPBar()
    end
    function ns.ResetXPBar()
        local d = db()
        d.xpBarPoint, d.xpBarWidth, d.xpBarScale = nil, nil, nil
        if xb then xb:SetScale(1); xb:SetWidth(XB_W); Position() end
        ns.RefreshXPBar()
    end

    -- XP this session (level-ups included), time this level, quests.
    -- Time this level: /played is asked once per character (it prints its two lines in chat, as if you typed it –
    -- the chat windows aren't touched), then counted here and kept per character in the saved settings.
    local function PlayedKey() return (UnitName("player") or "?") .. "-" .. ((GetRealmName and GetRealmName()) or "") end
    local function SavePlayed(level)   -- level: the new one at a level-up (UnitLevel still says the old one then)
        if not (ns.db and played.level and played.at) then return end
        if type(ns.db.playedLevel) ~= "table" then ns.db.playedLevel = {} end
        ns.db.playedLevel[PlayedKey()] = { lvl = level or N(UnitLevel("player")) or 0, secs = played.level + (time() - played.at) }
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION",
                         "QUEST_LOG_UPDATE", "TIME_PLAYED_MSG", "PLAYER_LOGOUT" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    local asked
    -- the clocks on it, once a second (a timer, not a check every frame; quests at most every 30 s or when they changed)
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(1, function() ns.Safe("xp bar", ns.RefreshXPBar) end)
    end
    ev:SetScript("OnEvent", function(_, event, a1, a2) ns.Safe("xp bar", function()
        if event == "QUEST_LOG_UPDATE" then
            -- comes in bursts: the quest log is read on the next tick (within a second), once
            quests.at = math.min(quests.at, GetTime() - 29.5)   -- read on the first refresh half a second on
            return
        elseif event == "PLAYER_LOGOUT" then
            SavePlayed()
            return
        elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" or event == "PLAYER_ENTERING_WORLD" then
            local cur, max = N(UnitXP("player")) or 0, N(UnitXPMax("player")) or 0
            if lastXP then
                local gain = (cur >= lastXP) and (cur - lastXP) or ((lastMax or 0) - lastXP + cur)
                if gain > 0 and gain < max * 2 then session.xp = session.xp + gain end
            end
            lastXP, lastMax = cur, max
            if event == "PLAYER_LEVEL_UP" then
                played.level, played.at = 0, time()
                SavePlayed(N(a1))
            end
            if event == "PLAYER_ENTERING_WORLD" and not asked then
                asked = true
                local saved = ns.db and type(ns.db.playedLevel) == "table" and ns.db.playedLevel[PlayedKey()]
                if type(saved) == "table" and saved.lvl == N(UnitLevel("player")) and N(saved.secs) then
                    played.level, played.at = N(saved.secs), time()   -- counted on from last time
                elseif RequestTimePlayed then
                    C_Timer.After(4, function() pcall(RequestTimePlayed) end)   -- once for this character
                end
            end
        elseif event == "TIME_PLAYED_MSG" then   -- (also when you type /played: it sets the clock right)
            local lvlTime = N(a2)
            if lvlTime then played.level, played.at = lvlTime, time(); SavePlayed() end
        end
        ns.RefreshXPBar()
    end) end)
end)()

-- Settings > WatchX > XP boosts
local levelPage
function ns.OpenLevelSettings() ns.OpenWindow("level") end

function ns.BuildLevelSettings()
    local page = CreateFrame("Frame", "WatchXLevelOptions", UIParent)
    page.name, page.parent = "XP boosts", "WatchX"
    page:Hide()
    local L, W = 20, 592
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("XP boosts")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("What gives you extra XP and what you're missing, below level " .. ns.MaxLevel())
    local y, checks = -50, {}
    local function check(label, hint, get, set)
        local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb.get = get
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            self:SetChecked(get())
            ns.RefreshUI()
        end)
        checks[#checks + 1] = cb
        y = y - rowH
    end
    local function heading(text)
        y = y - 8
        ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    -- a card of help text: the old gold words in the look's accent, the greys in muted
    local function helpText(lines)
        local _, h = ns.HelpLines(nil, page, L, y - 2, W - 16, lines)
        y = y - h - 14
    end
    heading("ICONS")
    check("XP boost icons", "Icons for rested, XP food, the sleeping bag and your camp, below level " .. ns.MaxLevel(),
        function() return db().levelHelper ~= false end, function(v) db().levelHelper = v end)
    check("Elixirs and oils", "One icon for all you can use at your level. /wx buy lists what to use and buy",
        function() return db().levelCons ~= false end, function(v) db().levelCons = v; if ns.LevelDirty then ns.LevelDirty() end end)
    check("Only what's missing", "Hides the boosts you already have and the grey tips",
        function() return db().levelMissing == true end, function(v) db().levelMissing = v end)
    check("Flash what's missing", "Missing boosts pulse red so you notice them",
        function() return db().levelFlash ~= false end, function(v) db().levelFlash = v end)
    check("Hide in combat", "Hides the icons during a fight, the XP bar stays",
        function() return db().levelHideCombat ~= false end, function(v) db().levelHideCombat = v end)
    check("Hide in dungeons and raids", "Hides the icons and the XP bar inside dungeons and raids",
        function() return db().levelHideInstance == true end, function(v) db().levelHideInstance = v end)

    if ns.Consumables then   -- (your class's: each with an icon of its own when ticked)
        heading("ELIXIRS AND OILS ON THE BAR")
        local one = {}   -- (an oil or a stone ticked: the others grey)
        local function PaintOne()
            for key, cb in pairs(one) do
                local no = ns.Consumables.Blocked(key)
                if no then cb:Disable() else cb:Enable() end
                cb.nameFS:SetAlpha(no and 0.4 or 1)
                if cb.nameFS.hint then cb.nameFS.hint:SetAlpha(no and 0.4 or 1) end
            end
        end
        for _, c in ipairs(ns.Consumables.Choices()) do
            check(c.label, c.hint, function() return ns.Consumables.OnBar(c.key) end,
                function(v) ns.Consumables.SetOnBar(c.key, v); PaintOne() end)
            if ns.Consumables.WEAPON[c.key] then one[c.key] = checks[#checks] end
        end
        page.PaintOils = PaintOne
        check("Tell me at a new level", "After the fight, a window with the better ones you can use now. /wx buy new shows it",
            function() return db().consAsk ~= false end, function(v) db().consAsk = v end)
    end

    heading("XP BAR")
    check("XP bar", "Your XP with rested, quests, time this level and when you'll level",
        function() return db().xpBar ~= false end, function(v) db().xpBar = v; ns.RefreshXPBar() end)
    check("XP bar under the mini bar", "A slim bar with your level and %, the rest when you hover it",
        function() return db().xpBarAttach ~= false end,
        function(v) db().xpBarAttach = v; ns.RefreshXPBar(); if ns.AttachNearby then ns.AttachNearby() end end)
    check("XP an hour on the XP bar", "Shift-click the bar to count again from now, handy for a farming spot",
        function() return db().xpRateOnBar ~= false end, function(v) db().xpRateOnBar = v; ns.RefreshXPBar() end)
    check("Quests on the game's XP bar", "Marks quest XP on the game's own XP bar, gold when ready to hand in",
        function() return db().blizzXPBar ~= false end, function(v) db().blizzXPBar = v; ns.RefreshXPBar() end)

    heading("QUEST LOG")
    page.questHead = page.wxHeads and page.wxHeads[#page.wxHeads]   -- (the cog on Quests on screen: here)
    check("Quest log: XP by zone", "How many quests you have at the top, and each zone's quest XP in its header",
        function() return db().questZones ~= false end, function(v) if ns.QuestZones then ns.QuestZones.Set(v) else db().questZones = v end end)
    check("Quest log: zones collapsed", "Every zone starts collapsed, so you open only the ones you want",
        function() return db().questShut ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetShut(v) else db().questShut = v end end)
    check("Quest log: ready to hand in", "A ? in the search box, gold when one is ready, shows only those",
        function() return db().questReady ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetReady(v) else db().questReady = v end end)
    check("Quest log: collapse and expand all", "Two buttons in the search box collapse or expand every zone at once",
        function() return db().questFold ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetFold(v) else db().questFold = v end end)
    check("Quest log: untrack all", "A button in the search box takes every quest off your tracker",
        function() return db().questUntrack ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetUntrack(v) else db().questUntrack = v end end)
    check("Hide the objective tracker", "Keeps the game's All Objectives list off your screen outside Edit Mode",
        function() return db().questTrackerHide == true end, function(v) if ns.QuestZones then ns.QuestZones.SetTracker(v) else db().questTrackerHide = v end end)
    check("Quests on screen", "The quests you track in a panel, each with its quest item as a button to click",
        function() return db().questList == true end, function(v) if ns.QuestList then ns.QuestList.Set(v) else db().questList = v end end)
    local questBg
    do   -- (its background: how solid)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4 + 16, y + 2, "…background", "How solid the panel is, at 0% only the quests show", 108, 544 - 16)
        local st = ns.Stepper(page, function(d)
            if ns.QuestList then ns.QuestList.SetAlpha(ns.QuestList.Alpha() + d * 0.1) end
            questBg()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        page.questBg = st
        y = y - rowH
        -- (how many at once: the rest you scroll to)
        local right2, _, rowH2, cy2 = ns.CtrlRow(page, L - 4 + 16, y + 2, "…quests at once",
            "The rest you scroll to. All: as many as fit above your bars", 108, 544 - 16)
        local st2 = ns.Stepper(page, function(d)
            if ns.QuestList then ns.QuestList.StepMax(d) end
            questBg()
        end)
        st2:SetPoint("TOPRIGHT", page, "TOPLEFT", right2, cy2)
        page.questMax = st2
        questBg = function()
            st.val:SetText(ns.QuestList and ns.QuestList.AlphaText() or "100%")
            st2.val:SetText(ns.QuestList and ns.QuestList.MaxText() or "All")
        end
        y = y - rowH2
    end
    do   -- (in a dungeon: only its quests, hidden, or as anywhere)
        local opts = { { "only", "Only its quests" }, { "hide", "Hidden" }, { "all", "As anywhere" } }
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4 + 16, y + 2, "…in a dungeon", "Always hidden in battlegrounds, arenas and raids", 160, 544 - 16)
        local b = FlatButton(page, "", 160, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        ns.PickButton(b, "Quests on screen in a dungeon", opts,
            function() return ns.QuestList and ns.QuestList.Dungeon() or (db().questDungeon or "only") end,
            function(v) if ns.QuestList then ns.QuestList.SetDungeon(v) else db().questDungeon = v end end)
        page.questDungeon = b
        y = y - rowH
    end
    check("…arrow to the quest", "Click a quest on the panel and an arrow points the way, with the yards to go",
        function() return db().questArrow ~= false end, function(v) if ns.QuestList then ns.QuestList.SetArrow(v) else db().questArrow = v end end)
    do   -- quests taken and handed in for you: a mode, and a reward to choose from
        local QA = ns.QuestAuto
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Auto accept and turn in",
            "Quests taken and handed in as you talk to the NPC. Hold Shift to do it yourself", 180)
        local b = FlatButton(page, "", 180, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        ns.PickButton(b, "Auto accept and turn in", QA and QA.MODES or { { "off", "Off" } },
            function() return QA and QA.Mode() or "off" end, function(v) if QA then QA.SetMode(v) end end)
        page.questAuto = b
        y = y - rowH
        local right2, _, rowH2, cy2 = ns.CtrlRow(page, L - 4 + 16, y + 2, "…a reward to choose",
            "When a quest has several rewards: you pick, or the one that sells for the most", 180, 544 - 16)
        local b2 = FlatButton(page, "", 180, 26)
        b2:SetPoint("TOPRIGHT", page, "TOPLEFT", right2, cy2)
        ns.PickButton(b2, "A reward to choose", QA and QA.REWARDS or { { "you", "You pick" } },
            function() return QA and QA.Reward() or "you" end, function(v) if QA then QA.SetReward(v) end end)
        page.questAutoReward = b2
        y = y - rowH2
    end

    heading("WARNINGS")
    check("Warn when a boost runs out", "A line mid-screen when Well Fed or Well-Rested runs out, or the bag or tent is ready again",
        function() return db().levelWarn ~= false end, function(v) db().levelWarn = v end)
    check("Warnings in cities and inns too", "Otherwise XP boost and buff warnings stay quiet while you rest in town",
        function() return db().warnInCity == true end, function(v) db().warnInCity = v end)
    check("Sound with warnings", "Plays a sound with XP boost and buff warnings",
        function() return db().buffSound ~= false end, function(v) db().buffSound = v end)
    heading("WHAT IT CHECKS")
    helpText({
        "|cffaaaaaa•|r  |cffffd100Camp Tent|r tops your rested up to 5% of a level at a campfire. After that, "
            .. "|cffffd100Boosted Rest|r blocks another tent for an hour.",
        "|cffaaaaaa•|r  |cffffd100Well Fed|r from XP food gives +5% kill XP for about 15 minutes. It's gone when you die.",
        "|cffaaaaaa•|r  |cffffd100XP food|r is any food whose tooltip says \"Experience gained from kills is increased\". "
            .. "You're told when you've eaten the last one.",
        "|cffaaaaaa•|r  |cffffd100Cozy Sleeping Bag|r gives +1% XP for each minute you lie on it, up to +3%. It comes from a "
            .. "quest chain at level 14. At 3/3, once the bag is ready again, lying on it resets the timer to 2 hours "
            .. "(the icon turns yellow).",
        "|cffaaaaaa•|r  |cffffd100Camp Benefits|r come from sitting a minute by a campfire. A small fire shows on the \"+%\" "
            .. "box. Hover it to see what the camp gave you, like a Fish Bowl or Camp Chair, and the time left.",
        "",
        -- (yellow and grey here are the icons' own border colours, not the look's: their own codes)
        "Border colours: |cff40ff40green|r you have it, |cffff6060red|r it's missing, |cffffd000yellow|r ready soon or "
            .. "running out, |cffa9a9a9grey|r worth getting.",
        "The clock on an icon is the time left, and the small number in its corner is how many you carry. Hover an icon "
            .. "to see what it is and how to get it. The numbers come from the Forever guides and may change.",
    })
    heading("CLICKS")
    helpText({
        "|cffaaaaaa•|r  |cffffd100Hover|r an icon to see everything you can use for it in a column above: XP food, "
            .. "campfires, your tent and other camp items. Click one to use it now, or right-click it to make it the one the "
            .. "icon uses.",
        "|cffaaaaaa•|r  |cffffd100Click|r an icon to eat the food or use the sleeping bag. The camp icon puts a campfire down "
            .. "first, unless one is close by. Click again for your tent or the camp item you picked.",
        "|cffaaaaaa•|r  |cffffd100Right-click|r an icon to open this page.",
        "With Hide in combat on, the icons hide when a fight starts and come back after it.",
        "",
        "|cff808080Type /wx xp to turn the icons on or off.|r",
    })
    page:SetScript("OnShow", function() for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end; if page.PaintOils then page.PaintOils() end; questBg() end)
    levelPage = page
    page.contentH = -y + 24
    ns.AddTab("level", page, true)
end

do   -- (its own block: UI.lua is near Lua's 200-locals limit)
-- Settings > WatchX > Buff warnings
local buffPage
function ns.OpenBuffSettings() ns.OpenWindow("buffs") end

local BUFF_SOON = { 0, 10, 15, 30, 60, 120, 300, 600 }
local BUFF_LIST_ROWS = 12   -- two columns of 6
function ns.BuildBuffSettings()
    local page = CreateFrame("Frame", "WatchXBuffOptions", UIParent)
    page.name, page.parent = "Buff warnings", "WatchX"
    page:Hide()
    local L, W = 20, 592
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Buff warnings")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("A warning before a buff runs out, and when it's gone")
    local y, checks = -46, {}
    local Refresh
    local function check(label, hint, get, set)
        local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
        cb.get = get
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            self:SetChecked(get())
        end)
        checks[#checks + 1] = cb
        y = y - rowH
    end
    local function heading(text)
        y = y - 8
        ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    local function groups() local d = db(); if type(d.buffGroups) ~= "table" then d.buffGroups = {} end return d.buffGroups end

    heading("WARNINGS")
    check("Buff warnings", "A line mid-screen and in chat, also during a fight",
        function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end)
    -- Warn before it runs out ....... [- 1:00 +]
    local soonVal
    local function stepSoon(dir)
        local cur, at = tonumber(db().buffSoon) or 60, 1
        for i, v in ipairs(BUFF_SOON) do if v <= cur then at = i end end
        at = math.max(1, math.min(#BUFF_SOON, at + dir))
        db().buffSoon = BUFF_SOON[at]
        Refresh()
    end
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Warn before it runs out", "Set it to off for no early warning", 108)
        local st = ns.Stepper(page, stepSoon)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        soonVal = st.val
        y = y - rowH
    end
    check("Warn when it has run out", "Not for a buff you click off or that gets dispelled",
        function() return db().buffGone ~= false end, function(v) db().buffGone = v end)
    check("Warnings in cities and inns too", "Otherwise buff and XP boost warnings stay quiet while you rest in town",
        function() return db().warnInCity == true end, function(v) db().warnInCity = v end)
    check("Sound with warnings", "Plays a sound with buff and XP boost warnings",
        function() return db().buffSound ~= false end, function(v) db().buffSound = v end)
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Test", "Shows a test warning", 90)
        local test = Button(page, "Test", 90, 26, function() ns.BuffTest() end)
        test:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end

    heading("WHAT TO WATCH")
    check("Underwater breathing", "Water Breathing, Unending Breath and water breathing elixirs",
        function() return groups().breath ~= false end, function(v) groups().breath = v end)
    check("Potions, elixirs, flasks and scrolls", "Any buff from something in your bags that lasts a minute or more",
        function() return groups().consumables ~= false end, function(v) groups().consumables = v end)
    check("Your own buffs", "Your own spells that last 5 minutes or more, like armors or Inner Fire",
        function() return groups().own == true end, function(v) groups().own = v end)
    check("Buffs from others", "Buffs others cast on you that last 5 minutes or more, like Fortitude",
        function() return groups().others == true end, function(v) groups().others = v end)

    heading("YOUR OWN LIST")
    check("An icon when one is missing", "Ones you can cast, like Fortitude: it pulses until you have it, a click casts it",
        function() return db().buffMissIcon ~= false end,
        function(v) db().buffMissIcon = v; if ns.RefreshRebuff then ns.Safe("rebuff icons", ns.RefreshRebuff) end end)
    check("Warn when one is missing", "With the icon off: in chat and on screen, out of a fight, every 5 minutes",
        function() return db().buffMissing ~= false end, function(v) db().buffMissing = v end)
    do   -- the icons' own page: their size and place, your class's buffs
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "The icons' size and place",
            "And more of your class's buffs to keep up", 120)
        local go = Button(page, "Rebuff icons", 120, 26, function() if ns.OpenRebuffSettings then ns.OpenRebuffSettings() end end)
        go:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end
    -- Add a buff ....... [ box ] [Add] [From my buffs]
    local addRight, _, addRowH, addCy = ns.CtrlRow(page, L - 4, y + 2, "Add a buff", nil, 208 + 6 + 60 + 6 + 120)
    local eb = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    eb:SetSize(200, 20)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(60)
    eb.hint = eb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    eb.hint:SetPoint("LEFT", eb, "LEFT", 2, 0)
    eb.hint:SetText("Buff name or spell ID")
    local function go()
        local t = ns.Trim(eb:GetText())
        if t ~= "" then ns.AddBuffWatch(t); eb:SetText("") end
        eb:ClearFocus()
        eb.hint:SetShown(eb:GetText() == "")
        Refresh()
    end
    eb:SetScript("OnEnterPressed", go)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    eb:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    eb:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    local add = Button(page, "Add", 60, 26, go)

    -- "From my buffs": the buffs you have now – click one to put it on (or take it off) your list
    local pick
    local function OpenPick(owner)
        if pick and pick:IsShown() then pick:Hide() return end
        if InCombatLockdown() then ns.Print("Your buffs can't be read in a fight. Try again after it.") return end
        if not pick then
            pick = CreateFrame("Frame", nil, page)
            pick:SetFrameStrata("DIALOG")
            pick:SetWidth(230)
            Flat(pick)
            ns.KeepModern(pick)   -- (its rows are made as it opens: in the look each time it shows)
            pick:EnableMouse(true)
            pick.title = pick:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            pick.title:SetPoint("TOPLEFT", pick, "TOPLEFT", 8, -6)
            pick.title:SetText("Click a buff to add or remove it")
            pick.rows = {}
            local away = 0
            pick:SetScript("OnShow", function() away = 0 end)
            pick:SetScript("OnUpdate", function(self, el)
                if Hovered(self) or Hovered(owner) then away = 0 return end
                away = away + el
                if away > 1.5 then self:Hide() end
            end)
        end
        local list = ns.ReadBuffs()
        for i = 1, math.max(#list, #pick.rows) do
            local r = pick.rows[i]
            local a = list[i]
            if a and i <= 24 then
                if not r then
                    r = CreateFrame("Button", nil, pick)
                    r:SetHeight(18)
                    r:SetPoint("TOPLEFT", pick, "TOPLEFT", 4, -20 - (i - 1) * 18)
                    r:SetPoint("TOPRIGHT", pick, "TOPRIGHT", -4, -20 - (i - 1) * 18)
                    ns.RoundBox(r, 4, "HIGHLIGHT"):Fill(1, 1, 1, 0.07)
                    r.icon = r:CreateTexture(nil, "ARTWORK")
                    r.icon:SetSize(16, 16)
                    r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
                    r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                    r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
                    r.text:SetPoint("RIGHT", r, "RIGHT", -4, 0)
                    r.text:SetJustifyH("LEFT")
                    r.text:SetWordWrap(false)
                    r:SetScript("OnClick", function(self)
                        local at = ns.BuffOnList(self.buff.name, self.buff.sid)
                        if at then ns.RemoveBuffWatch(at) else ns.AddBuffWatch(self.buff.name) end
                        pick:Hide()
                        Refresh()
                    end)
                    pick.rows[i] = r
                end
                r.buff = a
                r.icon:SetTexture(a.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
                local on = ns.BuffOnList(a.name, a.sid)
                local g = not on and ns.BuffGroup(a)
                r.text:SetText((on and "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t " or "") .. a.name
                    .. (g and "  |cffa0a0a0(watched already)|r" or "")
                    .. ((a.dur or 0) > 0 and "" or "  |cffa0a0a0(no time limit)|r"))
                r:Show()
            elseif r then
                r:Hide()
            end
        end
        pick.empty = pick.empty or pick:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        pick.empty:SetPoint("TOPLEFT", pick, "TOPLEFT", 8, -22)
        pick.empty:SetText("You have no buffs right now.")
        pick.empty:SetShown(#list == 0)
        pick:SetHeight(26 + math.max(1, math.min(#list, 24)) * 18)
        pick:ClearAllPoints()
        pick:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2)   -- (the button sits at the right edge: it opens leftwards)
        pick:Show()
    end
    local mine
    mine = Button(page, "From my buffs", 120, 26, function() OpenPick(mine) end)
    mine:SetPoint("TOPRIGHT", page, "TOPLEFT", addRight, addCy)
    add:SetPoint("TOPRIGHT", mine, "TOPLEFT", -6, 0)
    eb:SetPoint("TOPRIGHT", add, "TOPLEFT", -8, -3)   -- (its field: 2 out on the right, 3 up)
    y = y - addRowH - 4

    -- the list: two columns, an x to take one off
    local rows = {}
    local colW = math.floor((W - 16) / 2)
    for i = 1, BUFF_LIST_ROWS do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local r = CreateFrame("Frame", nil, page)
        r:SetSize(colW, 26)
        r:SetPoint("TOPLEFT", page, "TOPLEFT", L + col * (colW + 8), y - row * 30)
        ns.RoundBox(r, 6):Fill(ns.C.row[1], ns.C.row[2], ns.C.row[3], 1)
        r.del = FlatButton(r, "", 20, 20, function(self)
            ns.RemoveBuffWatch(self:GetParent().index)
            Refresh()
        end)
        r.del:SetPoint("RIGHT", r, "RIGHT", -3, 0)
        local x = ns.Icon(r.del, "close", 12, ns.C.muted, "OVERLAY")
        x:SetPoint("CENTER")
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", r, "LEFT", 10, 0)
        r.text:SetPoint("RIGHT", r.del, "LEFT", -4, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r:Hide()
        rows[i] = r
    end
    local empty = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 6)
    empty:SetText("Nothing here yet. Type a buff's name above, or pick one with From my buffs.")
    local more = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    more:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - (BUFF_LIST_ROWS / 2) * 30 - 2)
    y = y - (BUFF_LIST_ROWS / 2) * 30 - 22

    local help = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
    help:SetWidth(W - 16)
    help:SetJustifyH("LEFT")
    help:SetSpacing(3)
    help:SetText(table.concat({
        "Type the name as it shows on the buff (any case) or its spell ID. The list is the same in every profile. "
            .. "In a fight the game hides your buffs, so WatchX goes by the clock, and a buff you renewed mid-fight may still "
            .. "get a warning. A buff you click off or that's dispelled gives no warning.",
        "A buff on the list that you can cast yourself, like Fortitude or Inner Fire, gets an icon when you don't have "
            .. "it: after you die or log in, or when Inner Fire's charges are used up. It pulses until you have it, and a click "
            .. "casts it. Another's version counts, like Prayer of Fortitude. With the icon off, it's said in chat instead. "
            .. "World buffs you can't cast are said only when they run out.",
        "/wx buffs opens this page, /wx buffs <name> adds a buff, /wx buffs test shows a test warning.",
    }, "\n"))

    Refresh = function()
        for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end
        local s = tonumber(db().buffSoon) or 60
        soonVal:SetText(s == 0 and "off" or ns.Clock(s))
        local list = db().buffCustom or {}
        for i, r in ipairs(rows) do
            local c = list[i]
            if c then
                r.index = i
                local id = tonumber(c)
                r.text:SetText(id and ((ns.SpellName and ns.SpellName(id) or ("Spell " .. id)) .. "  |cffa0a0a0#" .. id .. "|r") or tostring(c))
                r:Show()
            else
                r:Hide()
            end
        end
        empty:SetShown(#list == 0)
        more:SetText(#list > BUFF_LIST_ROWS and ("+" .. (#list - BUFF_LIST_ROWS) .. " more. Remove some to see them.") or "")
    end
    page:SetScript("OnShow", function() Refresh() end)
    page:SetScript("OnHide", function() if pick then pick:Hide() end end)
    buffPage = page
    page.contentH = -y + (ns.TextH(help) or 120) + 40
    ns.AddTab("buffs", page, true)
end
end

-- What's in a bag slot: item ID, name, how many. GetContainerItemInfo first (what the XP food scan uses and WoW
-- Forever has), GetContainerItemID as a fallback. Hidden values (secrets) count as nothing.
function ns.SlotItem(bag, slot)
    local C = C_Container
    if not C then return nil end
    local P = ns.Plain   -- (a hidden value -> nil; the core's: no new function for every bag slot)
    if C.GetContainerItemInfo then
        local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
        if ok and type(info) == "table" and not (issecretvalue and issecretvalue(info)) then
            local id = tonumber(P(info.itemID))
            if id then return id, P(info.itemName), tonumber(P(info.stackCount)) or 1 end
        end
    end
    if C.GetContainerItemID then
        local ok, id = pcall(C.GetContainerItemID, bag, slot)
        id = ok and tonumber(P(id))
        if id then return id, nil, 1 end
    end
end

-- ---------------------------------------------------------------- +Combat / -Combat (WatchX > PvP > Enemies list)
-- Big text mid-screen as a fight starts (+Combat, red) and when it's over (-Combat, green); it fades by itself
-- (the game's animation – no Lua each frame). Not a secure frame: fine in a fight. Unlocked: drag it, wheel: size.
-- While it's on, the game's own +Combat / -Combat (its combat text's "combat state") is off: both at once is the same
-- words twice. What the game had is kept and put back when ours goes off. The game reads it as its combat text loads:
-- set at login, and switched mid-session the game's own follows after a /reload (WatchX says so).
do
    local cf
    local function Build()
        cf = CreateFrame("Frame", "WatchXCombatText", UIParent)
        cf:SetSize(260, 48)
        cf:SetFrameStrata("HIGH")
        cf:SetClampedToScreen(true)
        cf:SetMovable(true)
        cf:SetScale(ClampScale(db().combatTextScale))
        LoadPoint(cf, "combatTextPoint", { "CENTER", "CENTER", 0, 180 })
        cf.text = cf:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        local font = cf.text:GetFont()
        if font then cf.text:SetFont(font, 30, "THICKOUTLINE") end
        cf.text:SetPoint("CENTER")
        cf.bg = cf:CreateTexture(nil, "BACKGROUND")   -- only while unlocked: something to grab
        cf.bg:SetAllPoints()
        cf.bg:SetColorTexture(0, 0, 0, 0.45)
        cf.bg:Hide()
        if cf.CreateAnimationGroup then
            local ag = cf:CreateAnimationGroup()
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(1); a:SetToAlpha(0)
            a:SetStartDelay(1.2); a:SetDuration(0.6)
            ag:SetScript("OnFinished", function() if not moving then cf:Hide() end end)
            cf.fade = ag
        end
        cf:RegisterForDrag("LeftButton")
        ns.MoveHover(cf)
        cf:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        cf:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "combatTextPoint")
        end)
        cf:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "combatTextScale", delta)
            SavePoint(self, "combatTextPoint")
        end)
        cf:EnableMouse(false)
        cf:Hide()
    end
    function ns.ShowCombatText(on)
        if not cf then Build() end
        cf.text:SetText(on and "+Combat" or "-Combat")
        if on then cf.text:SetTextColor(1, 0.25, 0.2) else cf.text:SetTextColor(0.3, 1, 0.35) end
        if cf.fade then cf.fade:Stop() end
        cf:SetAlpha(1)
        cf:Show()
        if cf.fade and not moving then cf.fade:Play() end
        local snd = ns.SoundChoice(on and "combatStart" or "combatEnd")   -- (Combat box: off unless you pick one)
        if snd ~= "off" then ns.PlayChoice(snd) end
    end
    function ns.CombatTextMove(on)
        if on then
            if not cf then Build() end
            if cf.fade then cf.fade:Stop() end
            cf.text:SetText("+Combat"); cf.text:SetTextColor(1, 0.25, 0.2)
            cf:SetAlpha(1)
            cf.bg:Show()
            cf:EnableMouse(true)
            cf:EnableMouseWheel(true)
            cf:SetShown(db().combatText == true)
        elseif cf then
            if cf.dragging then cf.dragging = nil; cf:StopMovingOrSizing() end
            cf.bg:Hide()
            cf:EnableMouse(false)
            cf:EnableMouseWheel(false)
            cf:Hide()
        end
    end
    ns.GAME_COMBAT_STATE = { "floatingCombatTextCombatState", "floatingCombatTextCombatState_v2" }   -- (Forever: "_v2")
    -- the game's own off while ours is on, back when it's off; tell: a line in chat when the game needs a /reload
    function ns.GameCombatState(tell)
        local d = db()
        if not (d and GetCVar and SetCVar) then return false end
        if InCombatLockdown() then ns.combatStateLater = true return false end
        ns.combatStateLater = nil
        local changed = false
        if d.combatText == true then
            d.combatStateWas = type(d.combatStateWas) == "table" and d.combatStateWas or {}
            for _, k in ipairs(ns.GAME_COMBAT_STATE) do
                local ok, v = pcall(GetCVar, k)
                v = ok and ns.Plain(v) or nil
                if v ~= nil and tostring(v) ~= "0" then
                    if d.combatStateWas[k] == nil then d.combatStateWas[k] = tostring(v) end
                    if pcall(SetCVar, k, "0") then changed = true end
                end
            end
            if next(d.combatStateWas) == nil then d.combatStateWas = nil end
        elseif type(d.combatStateWas) == "table" then
            for k, v in pairs(d.combatStateWas) do pcall(SetCVar, k, v) end
            d.combatStateWas = nil
            changed = true
        end
        if changed and tell and _G.CombatText then   -- (the game's combat text loaded: it reads it again on a /reload)
            ns.Print(d.combatText == true and "The game's own +Combat and -Combat go off after a /reload. Until then you may see both."
                or "The game's own +Combat and -Combat come back after a /reload.")
        end
        return changed
    end
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_DISABLED")
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
    pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")
    pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(_, event)
        if not db() then return end
        if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" or (event == "PLAYER_REGEN_ENABLED" and ns.combatStateLater) then
            ns.Safe("combat text", ns.GameCombatState)
        end
        if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then return end
        if db().combatText ~= true or moving then return end
        ns.Safe("combat text", ns.ShowCombatText, event == "PLAYER_REGEN_DISABLED")
    end)
end

do   -- (its own block: UI.lua is near Lua's 200-locals limit)
-- ---------------------------------------------------------------- nameplate icons (WatchX > Nearby)
-- A class icon over enemy (and, if ticked, friendly) players' nameplates, with a green + on proven healers
-- (ns.Role in WatchX.lua: talents, group role, or a spell only a healing talent gives).
-- It's a plain frame parented to Blizzard's nameplate (like Questie's quest icons and DoesItDie's marker), so it
-- moves, scales and hides with the plate. Plates are recycled between units, so each one is checked again when
-- it shows a new unit. Hidden or unreadable values (Forever's secrets) just mean no icon.
local CLASS_COORDS = {   -- Interface\TargetingFrame\UI-Classes-Circles, if the client has no CLASS_ICON_TCOORDS
    WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.49609375, 0, 0.25 },
    ROGUE = { 0.49609375, 0.7421875, 0, 0.25 }, DRUID = { 0.7421875, 0.98828125, 0, 0.25 },
    HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 },
    PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 }, WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 },
    PALADIN = { 0, 0.25, 0.5, 0.75 }, DEATHKNIGHT = { 0.25, 0.49609375, 0.5, 0.75 },
}
ns.CLASS_COORDS = CLASS_COORDS   -- (the Enemies list's rows, drawn above this)
local PLATE_ICON = 22   -- the size the healer + is drawn for; it's scaled with the icon
-- (where each group of icons goes and how big: PlateLayout.lua – Settings > Nameplates, dragged on a drawn nameplate)
local plateIcons, plateUnits = {}, {}   -- nameplate frame -> icon; nameplate unit -> true while it's up

local Readable = ns.Plain   -- (a hidden value -> nil)

local function PlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" then return end
    local isF = plate.IsForbidden
    if isF then
        local okF, forbidden = pcall(isF, plate)
        if not okF or forbidden then return end
    end
    return plate
end

local function PlateIcon(plate)
    local f = plateIcons[plate]
    if f then return f end
    f = CreateFrame("Frame", nil, plate)
    f:SetSize(PLATE_ICON, PLATE_ICON)
    pcall(f.SetFrameLevel, f, (plate:GetFrameLevel() or 0) + 20)
    -- KOS: a red disc behind the round class icon (a red ring around it) and a skull on its upper left
    f.kosRing = f:CreateTexture(nil, "BACKGROUND")
    f.kosRing:SetPoint("TOPLEFT", f, "TOPLEFT", -3, 3)
    f.kosRing:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 3, -3)
    f.kosRing:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    f.kosRing:SetVertexColor(1, 0.1, 0.1, 1)
    f.kosRing:Hide()
    f.class = f:CreateTexture(nil, "ARTWORK")
    f.class:SetAllPoints()
    f.class:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
    -- healer: a green + with a black edge, on the icon's lower right
    f.heal = CreateFrame("Frame", nil, f)
    f.heal:SetSize(12, 12)
    f.heal:SetPoint("CENTER", f, "BOTTOMRIGHT", -2, 3)
    local function bar(w, h, r, g, b, layer)
        local t = f.heal:CreateTexture(nil, layer)
        t:SetColorTexture(r, g, b, 1)
        t:SetSize(w, h)
        t:SetPoint("CENTER")
    end
    bar(12, 6, 0, 0, 0, "ARTWORK"); bar(6, 12, 0, 0, 0, "ARTWORK")
    bar(10, 3, 0.2, 1, 0.3, "OVERLAY"); bar(3, 10, 0.2, 1, 0.3, "OVERLAY")
    f.heal:Hide()
    f.skull = f:CreateTexture(nil, "OVERLAY")
    f.skull:SetSize(12, 12)
    f.skull:SetPoint("CENTER", f, "TOPLEFT", 2, -3)
    f.skull:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
    f.skull:Hide()
    plateIcons[plate] = f
    return f
end

-- The game's own buff icons on a nameplate (left of the health bar: an enemy's Arcane Intellect …): hidden on enemy
-- players if you like (Settings > Nameplates). Only their alpha – allowed in a fight, and the game's own updates
-- leave it be; a plate that's then used for someone else (a mob, a friend) gets them back. Not the debuffs, not the
-- crowd control.
function ns.PlateGameBuffs(plate, hide)
    local uf = type(plate) == "table" and type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
    if not uf then return end
    if uf.IsForbidden then
        local ok, no = pcall(uf.IsForbidden, uf)
        if not ok or no then return end
    end
    local af = type(uf.AurasFrame) == "table" and uf.AurasFrame or nil
    local list = af and type(af.BuffListFrame) == "table" and af.BuffListFrame or nil
    if not (list and list.SetAlpha) then return end
    if hide then
        if not uf.wxBuffsHidden then uf.wxBuffsHidden = true; pcall(list.SetAlpha, list, 0) end
    elseif uf.wxBuffsHidden then   -- (only put back what WatchX hid)
        uf.wxBuffsHidden = nil
        pcall(list.SetAlpha, list, 1)
    end
end
local function UpdatePlate(unit, fresh)
    local plate = PlateFor(unit)
    if not plate then return end
    local d, coords, friendly, hostile, cls = db(), nil, false, false, nil
    if Readable(UnitIsPlayer(unit)) == true and Readable(UnitIsUnit(unit, "player")) ~= true then
        hostile = ns.IsHostilePlayer(unit)
        friendly = not hostile
        if (hostile and d.plateIcons) or (friendly and d.plateFriendly) or ns.PlateDemoFor(unit) then
            -- the game can hide it (in a battleground): the other ways, then the scoreboard by name (ns.ClassOf)
            local key, _, first = ns.PlayerKey(unit)
            local class = ns.ClassOf and ns.ClassOf(unit, key, first)
            if not class then local _, c = UnitClass(unit); class = Readable(c) end
            if type(class) == "string" then coords = (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) or CLASS_COORDS[class]; cls = class end
        end
    end
    ns.PlateGameBuffs(plate, hostile and (d.plateHideBuffs == true or (ns.TargetBuffs ~= nil and ns.TargetBuffs.HidesGame())))
    ns.Safe("the game's stun icon", ns.PlateLayout.GameCC, plate)   -- (any plate: moved, glowing or hidden as you've chosen)
    local isPlayer = coords ~= nil
    if not coords and ns.PlateDemoFor(unit) then   -- (/wx plates test on a mob: a stand-in icon)
        coords = (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS.WARRIOR) or CLASS_COORDS.WARRIOR
    end
    local f = plateIcons[plate]
    if not coords then
        if f then f:Hide() end
        return
    end
    if fresh and isPlayer and d.plateHealer ~= false then
        ns.Safe("role auras", ns.ScanRoleAuras, unit)
        if friendly then ns.Safe("inspect", ns.MaybeInspect, unit) end
    end
    f = PlateIcon(plate)
    -- where it goes and how big: from the health bar, as you've put it (Settings > Nameplates); the other icons too
    local uf = type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
    local under = uf and ((type(uf.healthBar) == "table" and uf.healthBar) or (type(uf.HealthBar) == "table" and uf.HealthBar)
        or (type(uf.HealthBarsContainer) == "table" and type(uf.HealthBarsContainer.healthBar) == "table" and uf.HealthBarsContainer.healthBar)) or nil
    f.under, f.plate = under, plate
    local size = ns.PlateLayout.Place(f, "class", 1, 1, under, plate).s
    if f.size ~= size then
        f.size = size
        f.heal:SetScale(size / PLATE_ICON)
        f.skull:SetSize(math.floor(size * 0.55 + 0.5), math.floor(size * 0.55 + 0.5))
        local edge = math.max(2, math.floor(size / 7 + 0.5))
        f.kosRing:SetPoint("TOPLEFT", f, "TOPLEFT", -edge, edge)
        f.kosRing:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", edge, -edge)
    end
    local kos = false
    if hostile and d.plateKOS ~= false then
        local key, _, first = ns.PlayerKey(unit)
        local guild = Readable((GetGuildInfo(unit)))
        kos = (key or guild) and ns.IsKOS(key or "", first, guild) and true or false
    end
    f.kosRing:SetShown(kos)
    f.skull:SetShown(kos)
    f.class:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    ns.PlateLayout.Effect(f, "class", size, true, ns.PlateLayout.ClassRGB(cls or "WARRIOR"))   -- (round it: as picked)
    f.heal:SetShown(isPlayer and d.plateHealer ~= false and ns.IsHealer(ns.PlayerKey(unit), unit) == true)
    if fresh and d.plateStance ~= false then ns.Safe("stance", ns.ScanStance, unit, true) end   -- (friend or foe)
    ns.PaintPlateExtras(f, unit, hostile)
    f:Show()
    if fresh and hostile and ns.ScanTricks then ns.Safe("enemy buffs", ns.ScanTricks, unit) end   -- (a potion on him already)
end
ns.UpdatePlateUnit = UpdatePlate

-- /wx plates check: what the game tells of your target for its nameplate icons (in a battleground it hides some)
function ns.PlateCheck(unit)
    if Readable(UnitExists(unit)) ~= true then ns.Print("Target an enemy player, then type /wx plates check again.") return end
    if Readable(UnitIsPlayer(unit)) ~= true then ns.Print("Your target isn't a player, so it gets no class icon.") return end
    local key, display, first = ns.PlayerKey(unit)
    local out = { (type(display) == "string" and display or "Your target") .. "." }
    local okP, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not okP or type(plate) ~= "table" then out[#out + 1] = "The game shows no nameplate for them right now."
    elseif not PlateFor(unit) then out[#out + 1] = "The game keeps their nameplate from addons here." end
    local function Name(c) return (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[c]) or c end
    local _, own = UnitClass(unit)
    own = ns.score and ns.score.Token(own)
    local class = ns.ClassOf and ns.ClassOf(unit, key, first)
    if own then out[#out + 1] = "The game tells their class (" .. Name(own) .. ")."
    elseif class then out[#out + 1] = "The game hides their class, and WatchX has it from the scoreboard (" .. Name(class) .. ")."
    else out[#out + 1] = "The game hides their class, and the scoreboard hasn't told it yet." end
    local role, how = ns.Role(key, unit)
    if role == "healer" then out[#out + 1] = "WatchX knows them as a healer (" .. tostring(how) .. ")."
    else
        out[#out + 1] = "WatchX doesn't know them as a healer yet."
        local _, kind = IsInInstance()
        if Readable(kind) == "pvp" then
            out[#out + 1] = "The game hides who heals on the scoreboard until the battleground ends, so until then a healer is known by a buff only healers have."
            local PB = ns.PlateBox
            if PB and PB.On() then
                out[#out + 1] = "The game draws their big defensives and the buffs it calls important itself here (" .. tostring(PB.made or 0) .. " nameplates so far)."
                local big, never = PB.Report()
                out[#out + 1] = "Of the buffs you follow it counts " .. (#big > 0 and table.concat(big, ", ") or "none") .. " as big defensives, and never hides "
                    .. (#never > 0 and table.concat(never, ", ") or "any") .. "."
                if PB.why then out[#out + 1] = PB.why .. "." end
                if PB.SoundOn() then out[#out + 1] = "A sound plays when one of them gets a buff you follow (" .. tostring(PB.soundN or 0) .. " sounds set with the game)."
                elseif db().plateBuffSound == false then out[#out + 1] = "The sound when they get one is off." end
                if PB.soundWhy then out[#out + 1] = "The game turned a sound down: " .. PB.soundWhy .. "." end
            elseif PB and PB.why then out[#out + 1] = "The game wouldn't draw the buffs on them here: " .. PB.why .. "." end
            local GD = ns.RebuffGame
            if GD and GD.made then out[#out + 1] = "The game draws your buffs over " .. GD.made .. " of your rebuff icons." end
            local seen = ns.roleSeen or {}
            if (seen.hidden or 0) > 0 and (seen.open or 0) == 0 then
                out[#out + 1] = "Here the game has hidden all " .. seen.hidden .. " enemy buffs WatchX has seen, so a healer is only known from earlier games or when this one ends."
            elseif (seen.open or 0) > 0 then
                out[#out + 1] = "Here the game has let WatchX read " .. seen.open .. " enemy buffs and hidden " .. (seen.hidden or 0) .. "."
            end
        end
    end
    ns.Print(table.concat(out, " "))
end

-- A potion they drank, a warrior's stance, the cooldowns they've used and the buffs on them you follow: each group
-- where you've put it (Settings > Nameplates: PlateLayout.lua), from the health bar. Their own frames, made the first
-- time they're needed.
function ns.PaintPlateExtras(f, unit, hostile)
    local d = db()
    local PL = ns.PlateLayout
    local under, plate = f.under, f.plate or f:GetParent()
    local pkey = Readable(UnitIsPlayer(unit)) == true and ns.PlayerKey(unit) or nil
    local key = hostile and pkey
    local demo = ns.PlateDemoFor(unit)
    local e = demo or (key and ns.nearby and ns.nearby[key]) or (key and ns.plateOnly and ns.plateOnly[key])
    -- the stance (a druid's form): on their class icon – its own icon, small and round, on the top right quarter –
    -- a friend's too
    local known = pkey and ns.stances and ns.stances[pkey]
    local st = (demo and demo.stance) or (known and known.st) or (e and e.stance)
    if d.plateStance ~= false and st then
        f.stance = PL.StanceIn(f, ns.STANCE_ICONS and ns.STANCE_ICONS[st] or "Interface\\Icons\\INV_Sword_04", f.class, f.size)
    elseif f.stance then
        PL.StanceOff(f)
    end
    -- the potions they drank, while they last
    local pots = d.platePotions ~= false and ns.ActivePotions(e) or ns.NONE
    f.pots = f.pots or {}
    local np = math.min(#pots, ns.PlatePotionMax())
    for i = 1, math.max(#pots, #f.pots) do
        local p, b = pots[i], f.pots[i]
        if p and i <= np then
            if not b then b = ns.PlatePotIcon(f, i); f.pots[i] = b end
            local tex = C_Spell and C_Spell.GetSpellTexture and Readable(C_Spell.GetSpellTexture(p.spell))
            b.icon:SetTexture(tex or "Interface\\Icons\\INV_Potion_51")
            if b.cd and b.key ~= p.untilT then b.key = p.untilT; b.cd:SetCooldown(p.untilT - p.dur, p.dur) end
            -- round it: as picked (Settings > Nameplates, right-click); one you've marked important pulses gold anyway
            PL.Effect(b, "pots", PL.Place(b, "pots", i, np, under, plate).s, false, nil, ns.PotionGlows(p.label))
            b:Show()
        elseif b then
            b:Hide()
        end
    end
    f.pot = f.pots[1]
    -- the cooldowns they've used: newest first, the game's shade until each is back
    local cds = d.plateCooldowns ~= false and ns.ActiveCooldowns(e) or ns.NONE
    f.cds = f.cds or {}
    local n = math.min(#cds, ns.PlateCdMax())
    for i = 1, math.max(n, #f.cds) do
        local c, b = cds[i], f.cds[i]
        if c and i <= n then
            if not b then b = ns.PlateCdIcon(f); f.cds[i] = b end
            PL.Effect(b, "cds", PL.Place(b, "cds", i, n, under, plate).s)
            local okT, tex = pcall(C_Spell and C_Spell.GetSpellTexture or function() end, c.spell)
            b.icon:SetTexture(okT and Readable(tex) or "Interface\\Icons\\INV_Misc_QuestionMark")
            if b.cd and b.key ~= c.untilT then b.key = c.untilT; b.cd:SetCooldown(c.untilT - c.dur, c.dur) end
            b.spell = c.label
            b:Show()
        elseif b then
            b:Hide()
        end
    end
    -- the buffs on them you follow (Blessing of Freedom, Ice Block …): a glow, the time they have left – in a
    -- battleground the game draws them itself (PlateBox.lua: it hides them from WatchX there)
    local buffs = PL.On() and not (ns.PlateBox and ns.PlateBox.On()) and PL.Active(e) or ns.NONE
    f.buffs = f.buffs or {}
    local nb = math.min(#buffs, PL.MAX_BUFFS)
    for i = 1, math.max(nb, #f.buffs) do
        local q, b = buffs[i], f.buffs[i]
        if q and i <= nb then
            if not b then b = PL.BuffIcon(f); f.buffs[i] = b end
            PL.Effect(b, "buffs", PL.PlaceBuff(b, buffs, i, nb, under, plate))
            b.icon:SetTexture(PL.Texture(q))
            if b.cd and b.key ~= q.untilT then b.key = q.untilT; b.cd:SetCooldown(q.untilT - q.dur, q.dur) end
            b.spell = q.label
            b:Show()
        elseif b then
            b:Hide()
        end
    end
end
-- The cooldowns a player has used that aren't back yet, newest first.
ns.NONE = ns.NONE or {}   -- (an empty list to read: one, not a new one for each plate, each time)
function ns.ActiveCooldowns(e)
    if not (e and e.cds and next(e.cds)) then return ns.NONE end
    local out, now = {}, GetTime()
    for _, c in pairs(e.cds) do
        if c.untilT > now and (not ns.EnemyCdWanted or ns.EnemyCdWanted(c.label)) then out[#out + 1] = c end   -- (the ones you follow)
    end
    if #out > 1 then table.sort(out, function(a, b) return (a.at or 0) > (b.at or 0) end) end
    return out
end
function ns.PlateCdMax() return math.max(1, math.min(10, tonumber(db().plateCdMax) or 6)) end
-- One cooldown's icon on a plate: a red edge (the potions' is blue), the game's cooldown shade and seconds.
function ns.PlateCdIcon(f)
    local b = CreateFrame("Frame", nil, f)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(1, 0.25, 0.2, 1)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then
        cd:SetAllPoints()
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
        if cd.SetCountdownFont then pcall(cd.SetCountdownFont, cd, "NumberFontNormalSmall") end
        b.cd = cd
    end
    return b
end
-- /wx plates test: made-up potions (Free Action 20 s, Swiftness 12 s) and a stance (Defensive) on your target's nameplate – to see
-- where they go. Anyone with a nameplate works: a mob (a stand-in class icon), a friend (shown even if friendly icons
-- are off).
-- /wx stance: what WatchX can see of your target's stance (a warrior – a friend works too), and what it knows: to tell
-- why none shows (the game hiding their buffs, a setting off, no nameplate)
function ns.StanceReport()
    local P = ns.Print or print
    local u = "target"
    if Readable(UnitExists(u)) ~= true or Readable(UnitIsPlayer(u)) ~= true then
        P("Target a warrior first. A friend works too, and Shift+V shows friends' nameplates.")
        return
    end
    local _, class = UnitClass(u)
    class = Readable(class)
    local hostile = ns.IsHostilePlayer(u)
    P(("%s is %s and %s."):format(Readable((UnitName(u))) or "Your target", class and ("a " .. class:lower()) or "a player whose class is hidden",
        hostile and "an enemy" or "a friend"))
    if class and class ~= "WARRIOR" and class ~= "DRUID" then P("Only warriors have a stance, and druids a form.") end
    -- their buffs, as the game gives them to addons
    local A = C_UnitAuras
    local n, hidden, names = 0, 0, {}
    for i = 1, 40 do
        local ok, a = pcall(A and A.GetBuffDataByIndex or function() end, u, i)
        if not ok or type(a) ~= "table" then break end
        n = n + 1
        local nm, id = Readable(a.name), Readable(a.spellId)
        if nm or id then
            if #names < 6 then names[#names + 1] = tostring(nm or "?") .. (id and (" " .. id) or "") end
        else
            hidden = hidden + 1
        end
    end
    P(("They have %d %s%s.%s"):format(n, n == 1 and "buff" or "buffs", hidden > 0 and (", " .. hidden .. " |cffff8040hidden by the game|r") or "",
        #names > 0 and (" The ones WatchX can read: " .. table.concat(names, ", ") .. ".") or ""))
    -- asked by name (the game may say whether they have it even when it hides the rest)
    local asked = {}
    for _, k in ipairs({ "Battle", "Defensive", "Berserker" }) do
        local id = ns.STANCE_SPELLS and ns.STANCE_SPELLS[k]
        local nm = id and C_Spell and C_Spell.GetSpellName and Readable(C_Spell.GetSpellName(id)) or (k .. " Stance")
        local ok, has = pcall(function()
            local a = A.GetAuraDataBySpellName(u, nm, "HELPFUL")
            if issecretvalue and issecretvalue(a) then return true end
            return a ~= nil
        end)
        asked[#asked + 1] = k .. " Stance " .. (ok and (has and "|cff40ff40yes|r" or "no") or "|cffff8040can't be asked|r")
    end
    P("Asked by name, the game says: " .. table.concat(asked, ", ") .. ".")
    if A and A.GetUnitAuraInstanceIDs then   -- (every buff by instance – the hidden one may be there)
        local ok, list = pcall(A.GetUnitAuraInstanceIDs, u, "HELPFUL")
        local seen = {}
        for _, inst in ipairs(ok and type(list) == "table" and list or {}) do
            local ok2, a = pcall(A.GetAuraDataByAuraInstanceID, u, inst)
            local nm = ok2 and type(a) == "table" and Readable(a.name)
            if nm and #seen < 8 then seen[#seen + 1] = tostring(nm) end
        end
        P(ok and type(list) == "table" and ("Asked by instance, they have " .. #list .. (#list == 1 and " buff" or " buffs") .. (#seen > 0 and (": " .. table.concat(seen, ", ")) or "") .. ".")
            or "|cffff8040Their buffs can't be asked for by instance.|r")
    end
    if ns.ScanStance then ns.ScanStance(u) end
    local key = ns.PlayerKey(u)
    local s = key and ns.stances and ns.stances[key]
    P(s and ("WatchX knows his stance is |cffc8a878" .. s.st .. "|r, from " .. (s.how == "buff" and "his stance buff" or "a cast")
        .. ", " .. (time() - s.at < 60 and "just now" or (ns.AgoLong(time() - s.at) .. " ago")) .. ".")
        or ("WatchX doesn't know his stance yet. It sees it when he changes stance and the game reports his new buff, "
        .. "or when he uses an ability only one stance allows (Overpower, Charge, Shield Block, Taunt, Whirlwind, Intercept …)."))
    local d = db()
    if d.plateStance == false then P("|cffff8040Stances and forms are switched off|r in Settings > Nameplates.") end
    if hostile and not d.plateIcons then P("|cffff8040Class icon over enemy players is off.|r The stance shows on that icon, so turn it on in Settings > Nameplates.") end
    if not hostile and not d.plateFriendly then P("|cffff8040Class icon over friendly players is off.|r The stance shows on that icon, so turn it on in Settings > Nameplates.") end
    if C_NamePlate and C_NamePlate.GetNamePlateForUnit and not C_NamePlate.GetNamePlateForUnit(u) then
        P("|cffff8040They have no nameplate.|r V shows enemies' nameplates and Shift+V friends'.")
    end
    if not s then P("To see what the game tells WatchX when he changes stance, type |cffffd100/wx stance watch|r. It shows a minute of it in chat.") end
end
-- /wx stance watch: for a minute, every cast and buff change the game tells addons about your target, in chat – what
-- a stance change looks like on Forever (a cast? an aura? nothing?)
function ns.StanceWatch()
    local P = ns.Print or print
    local f = ns.stanceWatch
    if not f then
        f = CreateFrame("Frame")
        ns.stanceWatch = f
        f:SetScript("OnEvent", function(_, event, unit, a2, a3) ns.Safe("stance watch", function()
            if type(unit) ~= "string" or unit == "player" then return end
            if unit ~= "target" and Readable(UnitIsUnit(unit, "target")) ~= true then return end
            local what
            if event == "UNIT_AURA" then
                local info = Readable(a2)
                if type(info) ~= "table" then what = "changed auras, with no details"
                elseif Readable(info.isFullUpdate) == true then what = "had all auras read again"
                else
                    local parts = {}
                    for _, a in ipairs(Readable(info.addedAuras) or {}) do
                        local nm, id = type(a) == "table" and Readable(a.name), type(a) == "table" and Readable(a.spellId)
                        parts[#parts + 1] = "gained " .. tostring(nm or "a hidden aura") .. (id and (" " .. id) or "")
                    end
                    local gone = Readable(info.removedAuraInstanceIDs)
                    if type(gone) == "table" and #gone > 0 then parts[#parts + 1] = "lost " .. #gone .. (#gone == 1 and " aura" or " auras") end
                    if #parts == 0 then return end   -- (only their times or stacks: not news)
                    what = table.concat(parts, ", ")
                end
            else
                local id, how = Readable(a3), ""
                if type(id) ~= "number" then
                    local g = Readable(a2)
                    id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
                    how = id and " (read from the cast's ID)" or ""
                end
                local nm = id and C_Spell and C_Spell.GetSpellName and Readable(C_Spell.GetSpellName(id))
                what = (event == "UNIT_SPELLCAST_START" and "started casting " or event == "UNIT_SPELLCAST_CHANNEL_START" and "started channelling "
                    or "cast ") .. tostring(nm or "a hidden spell") .. (id and (" " .. id) or "") .. how
            end
            local now = GetTime()
            if f.last == what and now - (f.lastAt or 0) < 0.5 then return end   -- (the target and its nameplate: once)
            f.last, f.lastAt = what, now
            P("|cffa0a0a0[stance watch]|r " .. (unit == "target" and "Your target" or unit) .. " " .. what .. ".")
        end) end)
    end
    for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_AURA" }) do
        pcall(f.RegisterEvent, f, e)
    end
    local mine = GetTime() + 60
    f.untilT = mine
    P("Stance watch is on for 60 s. Every cast and buff or debuff change of your target shows in chat. Have him change stance "
        .. "and use something else too, like Battle Shout, to see if his casts come through at all.")
    if C_Timer then C_Timer.After(60, function() if f.untilT == mine then f:UnregisterAllEvents(); P("Stance watch is over.") end end) end
end
function ns.PlateDemoFor(unit)
    local p = ns.plateDemo
    if not (p and p.potion.untilT > GetTime() and type(unit) == "string") then return nil end
    local g = Readable(UnitGUID(unit))
    if p.guid and g then return g == p.guid and p or nil end
    return Readable(UnitIsUnit(unit, "target")) == true and p or nil
end
function ns.PlateDemo()
    local P = ns.Print or print
    if Readable(UnitExists("target")) ~= true or Readable(UnitIsUnit("target", "player")) == true then
        P("Target someone with a nameplate showing first, then type /wx plates test. A mob or a friend works too.")
        return
    end
    local now, dur = GetTime(), 20
    ns.plateDemo = { name = Readable((UnitName("target"))) or "your target", guid = Readable(UnitGUID("target")),
        potion = { label = "Free Action", spell = 6615, untilT = now + dur, dur = dur }, stance = "Defensive" }
    ns.plateDemo.potions = { [6615] = ns.plateDemo.potion,
        [2379] = { label = "Swiftness", spell = 2379, untilT = now + 12, dur = 12 } }
    ns.plateDemo.cp = 1
    ns.plateDemo.cds = { Blind = { label = "Blind", spell = 2094, untilT = now + 240, dur = 300, at = now - 60 },
        Vanish = { label = "Vanish", spell = 1856, untilT = now + 120, dur = 300, at = now - 180 },
        Kick = { label = "Kick", spell = 1769, untilT = now + 8, dur = 10, at = now - 2 } }
    ns.plateDemo.buffs = { ["Blessing of Freedom"] = { label = "Blessing of Freedom", spell = 1044, untilT = now + 10, dur = 10 },
        ["Blessing of Protection"] = { label = "Blessing of Protection", spell = 1022, untilT = now + dur, dur = dur } }
    ns.UpdatePlates()
    if ns.MobRange then ns.Safe("ranged mobs", ns.MobRange.Refresh) end
    if ns.UpdateCombo then ns.Safe("combo points", ns.UpdateCombo) end
    if C_Timer then
        local demoNow = ns.plateDemo
        for k = 2, 5 do   -- combo points: one more every 2 s, then all 5 (the green shine) to the end
            C_Timer.After((k - 1) * 2, function()
                if ns.plateDemo ~= demoNow then return end
                demoNow.cp = k
                if ns.UpdateCombo then ns.Safe("combo points", ns.UpdateCombo) end
            end)
        end
        C_Timer.After(10.2, function() ns.Safe("nameplate icons", ns.UpdatePlates) end)   -- (Blessing of Freedom over)
        C_Timer.After(12.2, function() ns.Safe("nameplate icons", ns.UpdatePlates) end)   -- (Swiftness over)
        C_Timer.After(dur + 0.2, function()
            ns.plateDemo = nil
            ns.Safe("nameplate icons", ns.UpdatePlates)
            if ns.MobRange then ns.Safe("ranged mobs", ns.MobRange.Refresh) end
            if ns.UpdateCombo then ns.Safe("combo points", ns.UpdateCombo) end
        end)
    end
    local d = db()
    P(("A %d s test on %s's nameplate: the Defensive stance, the potions Free Action and Swiftness, the cooldowns Kick, Blind and Vanish, the buffs Blessing of Freedom and Blessing of Protection, and 1 to 5 combo points.%s Each sits where you put it in Settings > Nameplates.")
        :format(dur, ns.plateDemo.name, ns.PotionGlows("Free Action") and " Free Action glows." or ""))
    if d.platePotions == false or d.plateStance == false then
        P("|cffff8040Potions or stances are switched off|r in Settings > Nameplates, so those don't show.")
    end
    if C_NamePlate and C_NamePlate.GetNamePlateForUnit and not C_NamePlate.GetNamePlateForUnit("target") then
        P("|cffff8040Your target has no nameplate.|r Turn nameplates on with V for enemies or Shift+V for friends.")
    end
end

-- A player's potions still on: the ones you've ticked first (Settings > Nameplates), the rest over soonest first.
-- The first sits nearest the class icon.
function ns.ActivePotions(e)
    if not (e and (e.potions or e.potion)) then return ns.NONE end
    local out, now = {}, GetTime()
    if e.potions then for _, p in pairs(e.potions) do if p.untilT > now then out[#out + 1] = p end end
    elseif e.potion.untilT > now then out[1] = e.potion end
    if #out < 2 then return out end   -- (nothing to put in order)
    local rank = {}
    for i, n in ipairs(type(db().potionOrder) == "table" and db().potionOrder or {}) do rank[n:lower()] = i end
    for _, p in ipairs(out) do if ns.PotionGlows(p.label) then local n = p.label:lower() rank[n] = (rank[n] or 100) - 1000 end end
    table.sort(out, function(a, b)
        local ra, rb = rank[a.label:lower()] or 1000, rank[b.label:lower()] or 1000
        if ra ~= rb then return ra < rb end
        return a.untilT < b.untilT
    end)
    return out
end
-- a potion an enemy just drank (WatchX.lua): an important one's sound
function ns.OnEnemyPotion(e, p)
    if not (p and ns.PotionGlows(p.label)) then return end
    local big = ns.PotionAlerts and ns.PotionAlerts.On()
    if big or db().platePotions ~= false then ns.AlertSound("potion") end
    if big then ns.PotionAlerts.Show(e, p) end   -- (big mid-screen)
end
-- the important ones: a glow round their icon on the plate (and brighter in the list)
function ns.PickPotion(label, on)
    local out = {}
    for _, n in ipairs(type(db().potionGlow) == "table" and db().potionGlow or {}) do
        if n:lower() ~= label:lower() then out[#out + 1] = n end
    end
    if on then out[#out + 1] = label end
    db().potionGlow = out
    ns.UpdatePlates()
    if ns.PlateBox then ns.PlateBox.Changed() end   -- (their sound in battlegrounds)
    if ns.RefreshUI then ns.RefreshUI() end
end
function ns.PotionGlows(label)
    if type(label) ~= "string" then return false end
    for _, n in ipairs(type(db().potionGlow) == "table" and db().potionGlow or {}) do
        if n:lower() == label:lower() then return true end
    end
    return false
end
-- The names: the built-in ones and yours.
function ns.PotionLabels()
    local out, seen = {}, {}
    for _, n in ipairs(ns.POTION_LABELS or {}) do out[#out + 1] = n; seen[n:lower()] = true end
    for _, c in ipairs(ns.db and type(ns.db.customPotions) == "table" and ns.db.customPotions or {}) do
        if type(c.label) == "string" and not seen[c.label:lower()] then out[#out + 1] = c.label; seen[c.label:lower()] = true end
    end
    return out
end
-- "Free Action 30s, … · yours: Elixir of Giants 60s" (for Settings and /wx potions)
function ns.PotionListText()
    local t = {}
    for _, v in pairs(ns.POTIONS or {}) do t[#t + 1] = v[1] .. " " .. v[2] .. "s" end
    table.sort(t)
    local mine = {}
    for _, c in ipairs(ns.db and type(ns.db.customPotions) == "table" and ns.db.customPotions or {}) do
        mine[#mine + 1] = "|cffffd100" .. tostring(c.label) .. " " .. tostring(c.secs) .. "s|r"
    end
    return table.concat(t, ", ") .. (#mine > 0 and (". Yours: " .. table.concat(mine, ", ")) or "")
end
-- "Elixir of Giants: 60" (or "… 60", or a spell ID): the item's name is turned into the spell it casts when it's
-- drunk, as that's what the game shows. Without seconds: 30.
function ns.AddCustomPotion(text)
    text = ns.Trim(tostring(text or ""))
    local name, secs = text:match("^(.-)%s*[:=]?%s*(%d+)%s*s?$")
    if not name then name = text end
    name = ns.Trim(name)
    local id
    if name == "" and secs then id, secs = tonumber(secs), nil end
    if name:match("^%d+$") then id = tonumber(name) end
    secs = tonumber(secs)
    local spell, label = name, name
    if id then
        local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
        local ok, n = pcall(get or function() end, id)
        n = ok and Readable(n) or nil
        if type(n) ~= "string" then ns.Print("There's no spell with ID " .. id .. ".") return false end
        spell, label = n, n
    elseif name ~= "" then
        local getItem = (C_Item and C_Item.GetItemSpell) or GetItemSpell
        if getItem then   -- an item: the spell it casts (the game knows the item once you've seen it)
            local ok, sn, sid = pcall(getItem, name)
            sn, sid = ok and Readable(sn) or nil, ok and Readable(sid) or nil
            if type(sn) == "string" and sn ~= "" then spell = sn; id = tonumber(sid) end
        end
    end
    if spell == "" then ns.Print("Type a potion's name and its seconds, like Elixir of Giants: 60.") return false end
    if secs and (secs < 1 or secs > 3600) then ns.Print("The time must be 1 to 3600 seconds.") return false end
    local d = db()
    d.customPotions = type(d.customPotions) == "table" and d.customPotions or {}
    for i = #d.customPotions, 1, -1 do
        local c = d.customPotions[i]
        if (type(c.spell) == "string" and c.spell:lower() == spell:lower()) or (type(c.label) == "string" and c.label:lower() == label:lower()) then
            table.remove(d.customPotions, i)
        end
    end
    table.insert(d.customPotions, { spell = spell, id = id, label = label, secs = secs or 30 })
    ns.Print(("Watching for %s on enemy players. Its icon shows for %d seconds.%s%s")
        :format(label, secs or 30, spell ~= label and (" The game calls it " .. spell .. ".") or "",
            secs and "" or (" Type " .. label .. ": 60 to change the time.")))
    if ns.RefreshPotionList then ns.RefreshPotionList() end
    return true
end
function ns.RemoveCustomPotion(text)
    local want = ns.Trim(tostring(text or "")):gsub("%s*[:=]?%s*%d+%s*s?$", ""):lower()
    local d = db()
    for i, c in ipairs(type(d.customPotions) == "table" and d.customPotions or {}) do
        if (type(c.label) == "string" and c.label:lower() == want) or (type(c.spell) == "string" and c.spell:lower() == want) then
            table.remove(d.customPotions, i)
            ns.Print("Not watching for " .. tostring(c.label) .. " any more.")
            if ns.RefreshPotionList then ns.RefreshPotionList() end
            return true
        end
    end
    ns.Print(tostring(text) .. " isn't one of your own potions. The built-in ones can't be removed.")
    return false
end
function ns.PlatePotionMax()
    return math.max(1, math.min(6, tonumber(db().platePotionMax) or 4))
end
-- One potion's icon on a plate: the i-th right of the class icon, a blue edge, the game's cooldown shade.
function ns.PlatePotIcon(f, i)
    local b = CreateFrame("Frame", nil, f)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(0.25, 0.85, 1, 1)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then
        cd:SetAllPoints()
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
        -- the seconds: small, like the game's own debuffs on the plate (not a big number over the icon)
        if cd.SetCountdownFont then pcall(cd.SetCountdownFont, cd, "NumberFontNormalSmall") end
        b.cd = cd
    end
    -- an important one: a glow round it, pulsing (PL.Effect makes it, the game's own proc glow)
    return b
end

-- a potion, a cooldown or a buff just seen (news, not the same one again): that plate now, the potion's icon away
-- when it's over. (Not the whole list again: its rows don't show them – several a second in a battleground fight.)
function ns.OnEnemyTrickSeen(unit, e, newPot)
    if ns.UpdatePlateUnit then ns.Safe("nameplate icons", ns.UpdatePlateUnit, unit) end
    if ns.EnemyCds and e and e.cdLatest then ns.Safe("enemy cooldowns", ns.EnemyCds.Paint) end   -- (the bar)
    if newPot and C_Timer then C_Timer.After(newPot.dur + 0.2, ns.PlatesSoon) end
    local c = e and e.cdLatest
    if c and C_Timer and not c.timed then   -- (its icon away when it's back)
        c.timed = true
        C_Timer.After(math.max(0.2, c.untilT - GetTime() + 0.2), ns.PlatesSoon)
    end
end

function ns.UpdatePlates()
    for unit in pairs(plateUnits) do UpdatePlate(unit) end
end
-- every plate again – once, on the next frame, however many ask in this one (buffs running out, roles learned …)
do
    local sweepDue = false
    local function Sweep() sweepDue = false; ns.Safe("nameplate icons", ns.UpdatePlates) end
    function ns.PlatesSoon()
        if sweepDue then return end
        sweepDue = true
        if C_Timer and C_Timer.After then C_Timer.After(0, Sweep) else Sweep() end
    end
end

local function OnPlateEvent(_, event, unit, info)
    if event == "UNIT_AURA" then   -- (the game's news of a player's buffs: a stance, a form, a potion, a cooldown)
        if type(unit) ~= "string" then return end
        local plate = unit:find("^nameplate%d+$") and plateUnits[unit]
        local me = unit == "player"
        if not (plate or me or unit == "target" or unit == "focus" or unit:find("^party%d$") or unit:find("^raid%d+$")) then return end
        local changed
        if not me and db().plateStance ~= false and ns.StanceFromAuras then _, changed = ns.StanceFromAuras(unit, info) end
        if (plate or unit == "target" or unit == "focus") and ns.TricksFromAuras then ns.TricksFromAuras(unit, info) end
        if not me and ns.RolesFromAuras then ns.RolesFromAuras(unit, info) end   -- (who heals: a healer's buffs)
        if ns.DebuffsFromAuras then ns.DebuffsFromAuras(unit, info) end   -- (a Blind on you: whose, his cooldown)
        -- (your target's or focus's news can come before its nameplate's, which then sees nothing new: painted on either)
        if changed and (plate or unit == "target" or unit == "focus") then UpdatePlate(unit) end
        return
    end
    if type(unit) ~= "string" or not unit:find("^nameplate%d+$") then return end
    if event == "NAME_PLATE_UNIT_REMOVED" then
        plateUnits[unit] = nil
        local plate = PlateFor(unit)
        if plate and plateIcons[plate] then plateIcons[plate]:Hide() end
    else   -- added, or the player's PvP status changed
        if event == "NAME_PLATE_UNIT_ADDED" then plateUnits[unit] = true end
        if plateUnits[unit] then UpdatePlate(unit, true) end
    end
end

-- Combo points (rogues, druids in cat form): a strip under your target's health bar, as wide as it and in the
-- nameplate's own look (a gold edge, a dark inside), split in one part per combo point – an enemy player or a mob.
-- Red → orange → green along it; all of them: a sparkle on the last, green one (finisher time).
-- Each part is a tiny bar from n-1 to n given your combo points: it fills at n. (That works even if the game hides the
-- number from addons in a fight: a bar may be given a hidden number, it just can't be read.) Gone at 0.
do
    local CP = (Enum and Enum.PowerType and Enum.PowerType.ComboPoints) or 4
    local STRIP_H, INSET, SEP, MAXPIPS = 11, 3, 2, 7
    local holder
    local function Build()
        holder = CreateFrame("Frame", "WatchXComboPoints", UIParent)
        holder:SetSize(100, STRIP_H)
        local bg = holder:CreateTexture(nil, "BACKGROUND")
        bg:SetPoint("TOPLEFT", holder, "TOPLEFT", 2, -2)
        bg:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -2, 2)
        bg:SetColorTexture(ns.Tone(0.05, 0.04, 0.03, 1))
        holder.edge = CreateFrame("Frame", nil, holder)
        holder.edge:SetAllPoints()
        if Backdrop(holder.edge, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 8 }) then
            holder.edge:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
        end
        holder.pips = {}
        for i = 1, MAXPIPS do
            local b = CreateFrame("StatusBar", nil, holder)
            b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")   -- (clear colours; the gloss below gives it depth)
            b:SetStatusBarColor(1, 0.78, 0.12)
            b:SetMinMaxValues(i - 1, i)
            local empty = b:CreateTexture(nil, "BACKGROUND")
            empty:SetAllPoints()
            empty:SetColorTexture(ns.Tone(0.16, 0.12, 0.07, 0.95))
            local fill = b:GetStatusBarTexture()
            -- a gloss on the filled part: light on its top half, a little shade on the bottom (none on an empty one)
            if fill then
                local gloss = b:CreateTexture(nil, "ARTWORK", nil, 3)
                gloss:SetPoint("TOPLEFT", fill, "TOPLEFT")
                gloss:SetPoint("BOTTOMRIGHT", fill, "RIGHT")
                gloss:SetColorTexture(1, 1, 1, 0.3)
                local shade = b:CreateTexture(nil, "ARTWORK", nil, 3)
                shade:SetPoint("TOPLEFT", fill, "LEFT")
                shade:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
                shade:SetColorTexture(0, 0, 0, 0.18)
            end
            -- charging (like a battery): each lit part glows in its colour – brighter and quicker along the strip – and
            -- a shine runs through the lit ones from the left. In a frame as wide as the part's fill (cut off outside
            -- it): an empty part shows nothing, with a hidden number too.
            local charge = CreateFrame("Frame", nil, b)
            if fill and charge.SetClipsChildren and pcall(charge.SetClipsChildren, charge, true) then
                charge:SetPoint("TOPLEFT", fill, "TOPLEFT")
                charge:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT")
                charge:SetFrameLevel(b:GetFrameLevel() + 2)
                local glow = charge:CreateTexture(nil, "ARTWORK")
                glow:SetAllPoints(b)
                glow:SetTexture("Interface\\Buttons\\WHITE8X8")
                glow:SetBlendMode("ADD")
                charge.glow = glow
                if glow.CreateAnimationGroup then
                    local ag = glow:CreateAnimationGroup()
                    ag:SetLooping("BOUNCE")
                    charge.pulse = ag:CreateAnimation("Alpha")
                    charge.pulseAG = ag
                end
                local shine = charge:CreateTexture(nil, "OVERLAY")
                shine:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
                shine:SetBlendMode("ADD")
                shine:SetVertexColor(1, 1, 1, 0.9)
                shine:SetPoint("RIGHT", b, "LEFT", 0, 0)
                charge.shine = shine
                if shine.CreateAnimationGroup then
                    local ag = shine:CreateAnimationGroup()
                    ag:SetLooping("REPEAT")
                    charge.run = ag:CreateAnimation("Translation")
                    charge.run:SetDuration(0.55)
                    charge.runAG = ag
                end
                b.charge = charge
            end
            -- the last part, when it fills: it flashes bright and three sparkles twinkle on it, reaching a little above
            -- and below the strip. They sit in a frame as wide as the part's fill that cuts off what's outside it: an
            -- empty part has no fill, so nothing shows (with a hidden number too).
            local clip = CreateFrame("Frame", nil, b)
            if fill and clip.SetClipsChildren and pcall(clip.SetClipsChildren, clip, true) then
                clip:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 9)
                clip:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, -9)
                clip:SetFrameLevel(b:GetFrameLevel() + 3)
                local flash = clip:CreateTexture(nil, "ARTWORK")
                flash:SetAllPoints(b)
                flash:SetColorTexture(0.7, 1, 0.55, 1)
                flash:SetBlendMode("ADD")
                if flash.CreateAnimationGroup then
                    local ag = flash:CreateAnimationGroup()
                    ag:SetLooping("BOUNCE")
                    local a = ag:CreateAnimation("Alpha")
                    a:SetFromAlpha(0.05); a:SetToAlpha(0.75); a:SetDuration(0.5)
                    ag:Play()
                end
                b.sparks = {}
                for k, spot in ipairs({ { 0.22, 1.9, 1.3, 0 }, { 0.55, 2.6, 1.7, 0.35 }, { 0.85, 2.1, 1.1, 0.6 } }) do
                    local spark = clip:CreateTexture(nil, "OVERLAY")
                    spark:SetTexture("Interface\\Cooldown\\star4")
                    spark:SetBlendMode("ADD")
                    spark:SetVertexColor(1, 1, 0.8, 1)
                    spark.spot = spot
                    if spark.CreateAnimationGroup then
                        local ag = spark:CreateAnimationGroup()
                        ag:SetLooping("REPEAT")
                        local turn = ag:CreateAnimation("Rotation")
                        turn:SetDegrees(k % 2 == 0 and 180 or -180); turn:SetDuration(spot[3])
                        local out = ag:CreateAnimation("Alpha")
                        out:SetFromAlpha(1); out:SetToAlpha(0.1); out:SetDuration(spot[3] / 2); out:SetStartDelay(spot[4] * spot[3] / 2)
                        local back = ag:CreateAnimation("Alpha")
                        back:SetFromAlpha(0.1); back:SetToAlpha(1); back:SetDuration(spot[3] / 2)
                        back:SetStartDelay(spot[4] * spot[3] / 2 + spot[3] / 2)
                        ag:Play()
                    end
                    b.sparks[k] = spark
                end
                b.clip = clip
            end
            b:Hide()
            holder.pips[i] = b
        end
        holder.edge:SetFrameLevel(holder:GetFrameLevel() + 2)   -- (the edge over the parts)
        holder:Hide()
    end
    -- each part's own colour, by its place: red at the start, orange in the middle, green at the end (finisher time)
    -- clear, bright colours: red, orange, yellow, green
    local STOPS = { { 1, 0.12, 0.08 }, { 1, 0.5, 0 }, { 1, 0.9, 0.05 }, { 0.15, 1, 0.2 } }
    ns.COMBO_STOPS = STOPS
    local function PartColor(i, max)
        local own = ns.ComboOwnColors()   -- (your own: one per point – exact at 5, spread out for another max)
        if own and #own == max then return own[i][1], own[i][2], own[i][3] end
        local STOPS = own or STOPS
        local t = max > 1 and (i - 1) / (max - 1) or 1
        local seg = math.min(#STOPS - 1, math.floor(t * (#STOPS - 1)) + 1)
        local k = t * (#STOPS - 1) - (seg - 1)
        local a, b = STOPS[seg], STOPS[seg + 1]
        return a[1] + (b[1] - a[1]) * k, a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k
    end
    -- (on ns: the main chunk is at Lua's 200-locals limit) your own colours, one per point (Settings > Nameplates)
    function ns.ComboOwnColors()
        local c = db() and db().comboColors
        if type(c) ~= "table" or #c < 2 then return nil end
        for _, x in ipairs(c) do
            if not (type(x) == "table" and tonumber(x[1]) and tonumber(x[2]) and tonumber(x[3])) then return nil end
        end
        return c
    end
    function ns.ComboColor(i) local r, g, b = PartColor(i, 5) return { r, g, b } end
    function ns.ComboRepaint()   -- (the nameplate's points, and the ones with your health & power – on ns: no local room)
        if ns.UpdateCombo then ns.Safe("combo points", ns.UpdateCombo) end
        if ns.Res and ns.Res.Update then ns.Safe("health & power", ns.Res.Update) end
    end
    function ns.SetComboColor(i, r, g, b)
        local list = {}
        for k = 1, 5 do list[k] = ns.ComboColor(k) end
        list[i] = { r, g, b }
        db().comboColors = list
        ns.ComboRepaint()
    end
    -- one colour for every point (nil: the normal ones, red to green)
    function ns.SetComboColorAll(r, g, b)
        if r == nil then db().comboColors = nil
        else
            local list = {}
            for k = 1, 5 do list[k] = { r, g, b } end
            db().comboColors = list
        end
        ns.ComboRepaint()
    end
    local function Uses()
        local _, c = UnitClass("player")
        c = Readable(c)
        return c == "ROGUE" or c == "DRUID"
    end
    -- Combo points belong to the one you built them on (classic): your power keeps the number when you target someone
    -- else, so the target they were built on is noted (they went up, or changed, with it targeted) and they show on
    -- that one only – back on it, they show again. Built afresh on another: theirs now.
    -- (kept on ns: UI.lua is at Lua's 200-locals limit) ns.comboOwner: that target's GUID; ns.comboLast: the number
    function ns.ComboTargetGUID()
        local ok, g = pcall(UnitGUID, "target")
        g = ok and g or nil
        if g ~= nil and issecretvalue and issecretvalue(g) then return nil end
        return g
    end
    function ns.ComboPointsChanged()
        local cp = UnitPower("player", CP)
        if cp ~= nil and issecretvalue and issecretvalue(cp) then   -- (hidden: they changed with this one targeted)
            ns.comboOwner = ns.ComboTargetGUID() or ns.comboOwner
            return
        end
        cp = tonumber(cp) or 0
        if cp <= 0 then ns.comboOwner = nil
        elseif cp ~= ns.comboLast or not ns.comboOwner then ns.comboOwner = ns.ComboTargetGUID() or ns.comboOwner end   -- (changed: on this one)
        ns.comboLast = cp
    end
    -- the points on your target: none if the game's own count for it says so, or if yours were built on another
    function ns.ComboTargetCP()
        if GetComboPoints then
            local ok, n = pcall(GetComboPoints, "player", "target")
            if ok and n ~= nil and not (issecretvalue and issecretvalue(n)) and tonumber(n) and tonumber(n) <= 0 then
                return 0
            end
        end
        local cp = UnitPower("player", CP)
        local g = ns.ComboTargetGUID()
        if ns.comboOwner and g and g ~= ns.comboOwner then return 0 end
        return cp
    end
    -- The game's cast bar on the plate sits right under the health bar – where the strip goes. While it shows (a cast,
    -- a channel, its fade after), the strip moves down under it: the cast is never covered. Its show and hide hooked
    -- once per cast bar (the plates are reused); only the strip's place changes, nothing else.
    -- (on ns: this file is at the game's limit of locals)
    ns.comboHooked = setmetatable({}, { __mode = "k" })
    -- Above the name instead (Settings: …on the nameplate): over the bar by the name's height – no cast to keep clear
    -- there. Up / down and left / right by hand on top of either.
    -- the game's cast bar there, from the health bar's bottom (down negative), in the strip's units – nil: not known
    -- (then where the game puts it, PlateLayout's)
    function ns.ComboCastBand(cb, hb)
        local function n(f, o) local ok, v = pcall(f, o) if ok and type(v) == "number" and not (issecretvalue and issecretvalue(v)) then return v end end
        local hbB, cbT, cbB = n(hb.GetBottom, hb), n(cb.GetTop, cb), n(cb.GetBottom, cb)
        if not (hbB and cbT and cbB) or cbT <= cbB then return nil end
        -- each in its own scale (the bars may be sized apart – another addon's look): on the screen, then the strip's
        local hs, cs = n(hb.GetEffectiveScale, hb) or 1, n(cb.GetEffectiveScale, cb) or 1
        local us = n(holder.GetEffectiveScale, holder) or 1
        return (cbT * cs - hbB * hs) / us, (cbB * cs - hbB * hs) / us
    end
    function ns.ComboPlace()
        local d = db()
        local over = d.plateComboWhere == "over"
        local cb = holder.cast
        -- below the bar, in the cast bar's way: under the cast while they cast – put clear of it (lower, or up over
        -- the bar), it stays where it is
        local inWay = not over and cb and cb:IsShown() and ns.PlateLayout
            and ns.PlateLayout.ComboInCast(d, ns.ComboCastBand(cb, holder.under))
        local ref = inWay and cb or holder.under
        local x, y = tonumber(d.plateComboX) or 0, tonumber(d.plateComboY) or 0
        local key = (over and 1 or 0) * 1e6 + x * 1000 + y   -- (no string per call: this runs on every cast)
        if holder.below == ref and holder.placeKey == key then return end
        holder.below, holder.placeKey = ref, key
        holder:ClearAllPoints()   -- as wide as the bar with its edge
        if over then
            holder:SetPoint("BOTTOMLEFT", ref, "TOPLEFT", -3 + x, 18 + y)
            holder:SetPoint("BOTTOMRIGHT", ref, "TOPRIGHT", 3 + x, 18 + y)
        else
            holder:SetPoint("TOPLEFT", ref, "BOTTOMLEFT", -3 + x, -4 + y)
            holder:SetPoint("TOPRIGHT", ref, "BOTTOMRIGHT", 3 + x, -4 + y)
        end
        holder:SetHeight(STRIP_H)
    end
    -- a click in the settings: all five on your target for a few seconds, where they now go (none: said, once)
    ns.comboPeekDemo = { cp = 5 }
    function ns.ComboPeek()
        if Readable(UnitExists("target")) ~= true then
            if not ns.comboPeekTold or GetTime() - ns.comboPeekTold > 20 then
                ns.comboPeekTold = GetTime()
                ns.Print("Target something with a nameplate to see where your combo points go.")
            end
            return
        end
        ns.comboPeek = GetTime() + 4
        ns.UpdateCombo()
        C_Timer.After(4.1, function() if ns.comboPeek and GetTime() >= ns.comboPeek then ns.comboPeek = nil; ns.UpdateCombo() end end)
    end
    function ns.ComboCastMoved(self)
        if holder and holder.cast == self then ns.ComboPlace() end
    end
    function ns.ComboCastBar(plate)
        local uf = plate.UnitFrame
        local function T(v) return type(v) == "table" and v or nil end
        local cb = type(uf) == "table" and (T(uf.castBar) or T(uf.CastBar)
            or (T(uf.CastBarsContainer) and T(uf.CastBarsContainer.castBar))) or nil   -- (the newer plates: in a box)
        if type(cb) ~= "table" or type(cb.IsShown) ~= "function" then return nil end
        if cb.IsForbidden and cb:IsForbidden() then return nil end
        if not ns.comboHooked[cb] then
            ns.comboHooked[cb] = true
            pcall(cb.HookScript, cb, "OnShow", ns.ComboCastMoved)
            pcall(cb.HookScript, cb, "OnHide", ns.ComboCastMoved)
        end
        return cb
    end
    function ns.UpdateCombo()
        local d = db()
        if not d then return end
        local plate
        local demo = d.plateCombo ~= false and ((ns.PlateDemoFor and ns.PlateDemoFor("target"))   -- (/wx plates test: 1 … 5)
            or (ns.comboPeek and ns.comboPeek > GetTime() and ns.comboPeekDemo))   -- (a click on its place in the settings)
        if d.plateCombo ~= false and (demo or (Uses() and Readable(UnitExists("target")) == true
                and Readable(UnitCanAttack("player", "target")) == true)) and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
            plate = PlateFor("target")   -- (nil for one the game forbids: a friend's nameplate is never touched)
        end
        local cp = plate and (demo and (demo.cp or 5) or ns.ComboTargetCP())
        local hidden = cp ~= nil and issecretvalue and issecretvalue(cp)
        local n = not hidden and tonumber(cp) or nil
        local max = demo and 5 or math.min(MAXPIPS, tonumber(Readable(UnitPowerMax("player", CP))) or 5)
        if not plate or max <= 0 or (not hidden and (n or 0) <= 0) then
            if holder then holder:Hide() end
            return
        end
        if not holder then Build() end
        -- under the target's health bar (the plate's own frame, else the plate); while the game's cast bar shows
        -- there, under that one
        local uf = plate.UnitFrame
        local function T(v) return type(v) == "table" and v or nil end
        local under = uf and (T(uf.healthBar) or T(uf.HealthBar)
            or (T(uf.HealthBarsContainer) and T(uf.HealthBarsContainer.healthBar))) or plate
        if holder.under ~= under then
            holder.under = under
            holder:SetParent(plate)
            holder:SetFrameLevel((plate:GetFrameLevel() or 0) + 25)
            holder.edge:SetFrameLevel(holder:GetFrameLevel() + 2)
            holder.cast = ns.ComboCastBar(plate)
            holder.below = nil
        end
        ns.ComboPlace()
        local w = (holder:GetWidth() or 0) > 0 and holder:GetWidth() or ((under:GetWidth() or 100) + 6)
        local part = (w - INSET * 2 - (max - 1) * SEP) / max
        for i = 1, MAXPIPS do
            local b = holder.pips[i]
            if i <= max then
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", holder, "TOPLEFT", INSET + (i - 1) * (part + SEP), -INSET)
                b:SetSize(math.max(1, part), STRIP_H - INSET * 2)
                b:SetValue(cp)
                local r, g, bl = PartColor(i, max)
                b:SetStatusBarColor(r, g, bl)
                local ch = b.charge
                if ch then   -- charging: brighter and quicker along the strip; the shine a moment later per part
                    local on = d.comboGlow ~= false
                    ch:SetShown(on)
                    local key = on and (("%d:%d:%.2f:%.2f:%.2f:%d"):format(i, max, r, g, bl, math.floor(part)))
                    if on and ch.key ~= key then
                        ch.key = key
                        local lvl = i / max
                        ch.glow:SetVertexColor(math.min(1, r + 0.35), math.min(1, g + 0.35), math.min(1, bl + 0.35), 1)
                        if ch.pulseAG then
                            ch.pulseAG:Stop()
                            ch.pulse:SetFromAlpha(0.05 + 0.2 * lvl); ch.pulse:SetToAlpha(0.15 + 0.6 * lvl)
                            ch.pulse:SetDuration(1.0 - 0.55 * lvl)
                            ch.pulseAG:Play()
                        end
                        ch.shine:SetSize(10, STRIP_H * 1.6)
                        if ch.runAG then
                            ch.runAG:Stop()
                            ch.run:SetOffset(math.max(1, part) + 10, 0)
                            ch.run:SetStartDelay((i - 1) * 0.18)
                            ch.run:SetEndDelay((max - i) * 0.18 + 0.5)
                            ch.runAG:Play()
                        end
                    end
                end
                if b.clip then   -- the flash and the sparkles: only on the last one
                    b.clip:SetShown(i == max)
                    if i == max then
                        local h = STRIP_H - INSET * 2
                        for _, sp in ipairs(b.sparks) do
                            sp:SetSize(h * sp.spot[2] * 1.6, h * sp.spot[2] * 1.6)
                            sp:ClearAllPoints()
                            sp:SetPoint("CENTER", b, "LEFT", math.max(1, part) * sp.spot[1], 0)
                        end
                    end
                end
                b:Show()
            else
                b:Hide()
            end
        end
        holder:Show()
    end
    function ns.InitCombo()
        local ev = CreateFrame("Frame")
        for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_ENTERING_WORLD",
                             "UPDATE_SHAPESHIFT_FORM" }) do pcall(ev.RegisterEvent, ev, e) end
        if not pcall(ev.RegisterUnitEvent, ev, "UNIT_POWER_UPDATE", "player") then pcall(ev.RegisterEvent, ev, "UNIT_POWER_UPDATE") end
        if not pcall(ev.RegisterUnitEvent, ev, "UNIT_MAXPOWER", "player") then pcall(ev.RegisterEvent, ev, "UNIT_MAXPOWER") end
        ev:SetScript("OnEvent", function(_, event, unit, kind)
            if (event == "UNIT_POWER_UPDATE" or event == "UNIT_MAXPOWER") and (unit ~= "player" or (kind and kind ~= "COMBO_POINTS")) then return end
            if (event == "NAME_PLATE_UNIT_ADDED" or event == "NAME_PLATE_UNIT_REMOVED") and not ns.plateDemo then
                -- (only your target's plate matters: anyone else's coming or going – nothing to do; 40 of them in a
                -- battleground)
                local mine = type(unit) == "string" and Readable(UnitIsUnit(unit, "target")) == true
                if not mine and event == "NAME_PLATE_UNIT_REMOVED" and holder and holder:IsShown() and C_NamePlate then
                    local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, unit)
                    mine = ok and p ~= nil and holder:GetParent() == p
                end
                if not mine then return end
            end
            if event == "UNIT_POWER_UPDATE" then ns.Safe("combo points", ns.ComboPointsChanged) end
            ns.Safe("combo points", ns.UpdateCombo)
        end)
    end
end

local function InitPlates()
    ns.Safe("combo points", ns.InitCombo)
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_FACTION", "UNIT_AURA" }) do
        pcall(f.RegisterEvent, f, e)
    end
    -- UNIT_AURA comes for every unit (a raid's 40, the party, arena, boss …): only the ones read go on – before
    -- ns.Safe; the party's when not in a raid (in one they come as raidN too)
    local AURA_UNITS = { player = true, target = true, focus = true }
    for i = 1, 4 do AURA_UNITS["party" .. i] = "party" end
    for i = 1, 40 do AURA_UNITS["raid" .. i] = true end
    f:SetScript("OnEvent", function(self, event, unit, info)
        if event == "UNIT_AURA" then
            local want = AURA_UNITS[unit] or plateUnits[unit]
            if not want or (want == "party" and IsInRaid and IsInRaid()) then return end
            -- (only auras added or gone are read: one only updated, hundreds a second in a battleground, goes no further)
            if type(info) ~= "table" or (type(info.addedAuras) ~= "table" and type(info.removedAuraInstanceIDs) ~= "table") then return end
        end
        ns.Safe("nameplate icons", OnPlateEvent, self, event, unit, info)
    end)
    -- friendly players wait their turn for an inspect: one is asked every few seconds
    local wait = 0
    local work = ns.Timed(function()
        local d = db()
        if not (d.plateFriendly and d.plateHealer ~= false) or InCombatLockdown() then return end
        for unit in pairs(plateUnits) do ns.Safe("inspect", ns.MaybeInspect, unit) end
    end, "nameplate icons tick")
    if C_Timer and C_Timer.NewTicker then   -- every 3 s (a timer, not a check every frame)
        C_Timer.NewTicker(3, function() ns.Safe("nameplate icons", work) end)
    else
        f:SetScript("OnUpdate", function(_, elapsed)
            wait = wait + elapsed
            if wait < 3 then return end
            wait = 0
            work()
        end)
    end
    if C_NamePlate and C_NamePlate.GetNamePlates then   -- plates already up (after a /reload)
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        for _, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
            local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
            if type(unit) == "string" and unit:find("^nameplate%d+$") then plateUnits[unit] = true end
        end
        ns.UpdatePlates()
    end
end

function ns.InitUI()
    ns.ApplyTheme(ns.ThemeName())   -- (before any frame is made: they take its colours)
    mini = BuildMini()
    InitMinimap()
    -- Esc > Options > AddOns > WatchX: just a page with a button to WatchX's own window (at once: the game lists it)
    do
        local land = ns.BuildLanding()
        if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
            local ok, cat = pcall(Settings.RegisterCanvasLayoutCategory, land, "WatchX")
            if ok and cat then
                settingsCategory = cat
                pcall(Settings.RegisterAddOnCategory, cat)
            end
        elseif InterfaceOptions_AddCategory then
            InterfaceOptions_AddCategory(land)
        end
    end
    -- the settings' pages (some 1400 frames – nine tenths of what WatchX makes): built the first time they're
    -- wanted (the window opened, a page asked for), not at login – the login much lighter
    ns.settingsBuilt = false
    CreatePrompt()
    CreateTargetButton()
    if not InCombatLockdown() then nb = BuildNearby() end
    ns.HookTooltip()
    if InCombatLockdown() then   -- a reload in a fight: its secure icons are made when it's over
        ns.levelPending = true
    else
        lv = BuildLevel()
        ns.levelFrame = lv
    end
    ns.Safe("nameplate icons", InitPlates)
    ns.Safe("map pins", ns.UpdateMapPins)
    ns.UpdateChatLogPrompt()
    if ns.RefreshCast then ns.Safe("cast bar", ns.RefreshCast) end   -- (WatchX's on: the game's off, from the start)
    if ns.InitPlanner then ns.Safe("pvp planner", ns.InitPlanner) end
    if ns.InitResources then ns.Safe("health & power", ns.InitResources) end
    if ns.InitSeals then ns.Safe("seals", ns.InitSeals) end
    RefreshMini()
    if not db().helpSeen then   -- "How it works" by itself once – not on a new install: the setup guide opens then
        db().helpSeen = true
        if db().wizardSeen then C_Timer.After(4, ns.ShowHelp) end
    end
end
end

-- ---------------------------------------------------------------- the look's pieces for WatchX's other files
-- (Planner.lua): the same windows, buttons, tooltips, saved spots and sizes as here.
ns.Kit = { Backdrop = Backdrop, Flat = Flat, Window = Window, CloseX = CloseX, Button = FlatButton, Tip = Tip,
    SavePoint = SavePoint, LoadPoint = LoadPoint, ClampScale = ClampScale, Rescale = Rescale, MakeLabel = MakeLabel,
    EDGE = EDGE, BG = BG, ACCENT = ACCENT, SetText = SetButtonText, MenuRow = MenuRow, PopupEditBox = PopupEditBox,
    -- (and for the parts once in this file – their own files now: Shield.lua, Procs.lua, SetupGuide.lua …)
    PanelButton = Button, Pct = Pct, SetScaleKeepTop = SetScaleKeepTop, ClassColor = ClassColor, ClassName = ClassName,
    LOGO = LOGO, TH = TH, IC_PATH = IC_PATH }
