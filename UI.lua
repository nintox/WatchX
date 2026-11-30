-- WatchX – Made by Rikerud
-- UI: the settings window (/wx; Options > AddOns > WatchX opens it), mini bar, guide, minimap button,
-- the secure chat log bar and the "held back" send bar.
-- Look: Blizzard's own. Windows (History, guide) get the dark stone frame with a gold trim and a
-- header plate; the small bars (mini bar, Nearby, XP, alerts, menus) and the settings window the tooltip edge.
-- Flat dark buttons with a gold edge, gold headings.

local _, ns = ...

local PAD = 12
local PANEL_W = 250
local MINI_H, TARGET_H = 26, 42   -- the mini bar, and the bar it grows into when something is up
local BG = { 0.05, 0.045, 0.04, 0.92 }     -- warm near-black
local EDGE = { 0.80, 0.64, 0.30, 1 }       -- WoW Forever's gold (the unit frame rings)
local ACCENT = { 1, 0.82, 0 }              -- Blizzard gold
local LOGO = "Interface\\AddOns\\WatchX\\Media\\logo"   -- Media/logo.tga (made by Media/make_logo.py)

local mini, settingsPage, settingsCategory, helpFrame, prompt, sendBar
local promptPending = false
local db = function() return ns.db end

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
local TOOLTIP_LOOK = { bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 } }
local function Flat(f, alpha)
    if Backdrop(f, TOOLTIP_LOOK) then
        f:SetBackdropColor(BG[1], BG[2], BG[3], alpha or BG[4])
        f:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], EDGE[4])
        return
    end
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(f)
    bg:SetColorTexture(BG[1], BG[2], BG[3], alpha or BG[4])
    f.bg = bg
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                            { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local line = f:CreateTexture(nil, "BORDER")
        line:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], EDGE[4])
        line:SetPoint(side[1], f, side[1], 0, 0)
        line:SetPoint(side[2], f, side[2], 0, 0)
        if side[3] then line:SetHeight(1) else line:SetWidth(1) end
    end
end

-- Titles and headings in Cinzel (bundled, SIL Open Font License: Media/Fonts/Cinzel-OFL.txt). It has Latin letters
-- only, so it's for WatchX's own words – never a player's name.
ns.TITLE_FONT = "Interface\\AddOns\\WatchX\\Media\\Fonts\\Cinzel-Bold.ttf"
function ns.TitleFont(fs, size)
    if not (fs and fs.SetFont) then return fs end
    local ok, set = pcall(fs.SetFont, fs, ns.TITLE_FONT, size or 15, "")
    if not ok or set == false then fs:SetFontObject("GameFontNormal") end
    if fs.SetShadowColor then fs:SetShadowColor(0, 0, 0, 1); fs:SetShadowOffset(1, -1) end
    return fs
end
ns.STONE = { 0.102, 0.086, 0.067 }   -- the windows' dark warm stone
ns.GOLD_HI = { 1, 0.82, 0 }

-- The window look: dark warm stone in Blizzard's gold trim, the title in Cinzel at the top left, a faint warm
-- light under it.
local WINDOW_LOOK = { bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", tile = false, edgeSize = 24,
    insets = { left = 6, right = 6, top = 6, bottom = 6 } }
local function Window(f, title)
    if Backdrop(f, WINDOW_LOOK) then
        f:SetBackdropColor(ns.STONE[1], ns.STONE[2], ns.STONE[3], 0.97)
    else
        Flat(f, 0.97)
    end
    local glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    glow:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -6)
    glow:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    glow:SetHeight(36)
    glow:SetColorTexture(1, 1, 1, 1)
    local ok = CreateColor and glow.SetGradient
        and pcall(glow.SetGradient, glow, "VERTICAL", CreateColor(0.8, 0.64, 0.3, 0), CreateColor(0.8, 0.64, 0.3, 0.09))
    if not ok then glow:SetColorTexture(0.8, 0.64, 0.3, 0.04) end
    local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ns.TitleFont(text, 16)
    text:SetTextColor(ns.GOLD_HI[1], ns.GOLD_HI[2], ns.GOLD_HI[3])
    text:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -13)
    text:SetText(title or "")
    f.plateText, f.titleGlow = text, glow
    return text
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

function ns.TabState(b, on)
    b:SetAlpha(on and 1 or 0.55)
    if b.SetBackdropBorderColor then
        if on then b:SetBackdropBorderColor(1, 0.82, 0.2, 1) else b:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 0.6) end
    end
    if b.SetBackdropColor then
        if on then b:SetBackdropColor(0.20, 0.155, 0.09, 0.98) else b:SetBackdropColor(0.12, 0.10, 0.07, 0.96) end
    end
end

-- A red tooltip edge on a child frame (the alert bar is a secure button: nothing is added to the button itself).
local function RedEdge(f)
    local e = CreateFrame("Frame", nil, f)
    e:SetAllPoints()
    e:EnableMouse(false)
    if Backdrop(e, { edgeFile = TOOLTIP_LOOK.edgeFile, edgeSize = 12 }) then
        e:SetBackdropBorderColor(1, 0.35, 0.35, 1)
    end
    return e
end

-- A line of text bound on both sides, so nothing runs out of its field.
local function Text(parent, font, y, rightInset, leftInset, lines)
    lines = lines or 1
    local fs = parent:CreateFontString(nil, "OVERLAY", font)
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", leftInset or PAD, y)
    fs:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(rightInset or PAD), y)
    fs:SetJustifyH("LEFT")
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(lines > 1)
    if fs.SetMaxLines then fs:SetMaxLines(lines) end
    local h = math.ceil((fs:GetLineHeight() or 12) * lines)
    fs:SetHeight(h)
    return fs, y - h
end

-- A button's label stays inside the button: one wider than the button drops to the small font.
local function SetButtonText(button, text)
    button:SetNormalFontObject("GameFontNormal")
    button:SetHighlightFontObject("GameFontHighlight")
    button:SetDisabledFontObject("GameFontDisable")
    button:SetText(text)
    local fs = button:GetFontString()
    if fs and (fs:GetStringWidth() or 0) > button:GetWidth() - 14 then
        button:SetNormalFontObject("GameFontNormalSmall")
        button:SetHighlightFontObject("GameFontHighlightSmall")
        button:SetDisabledFontObject("GameFontDisableSmall")
    end
end

-- WatchX's own buttons: dark and flat with a thin gold edge and gold text – the look of the Enemies list
-- (not Blizzard's red ones). Lit up under the mouse; grey text when switched off.
function ns.StyleButton(b)
    if Backdrop(b, { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 } }) then
        b:SetBackdropColor(0.12, 0.10, 0.07, 0.96)
        b:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 0.9)
    else
        Flat(b, 0.96)
    end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    hl:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    hl:SetColorTexture(1, 0.82, 0.25, 0.14)
    if b.SetPushedTextOffset then b:SetPushedTextOffset(1, -1) end
    return b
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
    local box = cb:CreateTexture(nil, "BACKGROUND")
    box:SetSize(16, 16)
    box:SetPoint("CENTER", cb, "CENTER", 0, 0)
    box:SetColorTexture(0.05, 0.045, 0.04, 0.95)
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                            { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local line = cb:CreateTexture(nil, "BORDER")
        line:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.85)
        line:SetPoint(side[1], box, side[1], 0, 0)
        line:SetPoint(side[2], box, side[2], 0, 0)
        if side[3] then line:SetHeight(1) else line:SetWidth(1) end
    end
    local hl = cb:CreateTexture(nil, "HIGHLIGHT")
    hl:SetSize(16, 16)
    hl:SetPoint("CENTER", cb, "CENTER", 0, 0)
    hl:SetColorTexture(1, 0.82, 0.25, 0.2)
    local tick = cb:CreateTexture(nil, "ARTWORK")
    tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    tick:SetSize(22, 22)
    tick:SetPoint("CENTER", cb, "CENTER", 1, 1)
    cb:SetCheckedTexture(tick)
    local off = cb:CreateTexture(nil, "ARTWORK")
    off:SetTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
    off:SetSize(22, 22)
    off:SetPoint("CENTER", cb, "CENTER", 1, 1)
    cb:SetDisabledCheckedTexture(off)
    return cb
end

-- An on/off switch for a whole part (a module): a small button, green ON / red OFF – easier to read at a glance than a
-- tick. The same calls as a check box (SetChecked / GetChecked); a click flips it, then onToggle(self) runs.
function ns.OnOff(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(48, 20)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edges = {}
    for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                            { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local line = b:CreateTexture(nil, "BORDER")
        line:SetPoint(side[1], b, side[1], 0, 0)
        line:SetPoint(side[2], b, side[2], 0, 0)
        if side[3] then line:SetHeight(1) else line:SetWidth(1) end
        b.edges[i] = line
    end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    function b:SetChecked(on)
        self.on = on and true or false
        local c = self.on and { 0.10, 0.34, 0.10, 0.35, 0.85, 0.35, 0.55, 1, 0.55 } or { 0.34, 0.08, 0.08, 0.85, 0.3, 0.3, 1, 0.55, 0.55 }
        self.bg:SetColorTexture(c[1], c[2], c[3], 0.95)
        for _, l in ipairs(self.edges) do l:SetColorTexture(c[4], c[5], c[6], 1) end
        self.text:SetText(self.on and "ON" or "OFF")
        self.text:SetTextColor(c[7], c[8], c[9])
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
function ns.Switch(parent)
    local cb = CreateFrame("CheckButton", nil, parent)
    cb:SetSize(48, 20)
    cb.bg = cb:CreateTexture(nil, "BACKGROUND")
    cb.bg:SetAllPoints()
    cb.edges = {}
    for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                            { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local line = cb:CreateTexture(nil, "BORDER")
        line:SetPoint(side[1], cb, side[1], 0, 0)
        line:SetPoint(side[2], cb, side[2], 0, 0)
        if side[3] then line:SetHeight(1) else line:SetWidth(1) end
        cb.edges[i] = line
    end
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cb.label:SetPoint("CENTER", cb, "CENTER", 0, 0)
    local hl = cb:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    local function Paint(self)
        local on = self:GetChecked() and true or false
        local c = on and { 0.10, 0.34, 0.10, 0.35, 0.85, 0.35, 0.55, 1, 0.55 } or { 0.34, 0.08, 0.08, 0.85, 0.3, 0.3, 1, 0.55, 0.55 }
        if not self:IsEnabled() then c = { 0.12, 0.12, 0.12, 0.35, 0.35, 0.35, 0.5, 0.5, 0.5 } end
        self.bg:SetColorTexture(c[1], c[2], c[3], 0.95)
        for _, l in ipairs(self.edges) do l:SetColorTexture(c[4], c[5], c[6], 1) end
        self.label:SetText(on and "ON" or "OFF")
        self.label:SetTextColor(c[7], c[8], c[9])
    end
    local setChecked, enable, disable = cb.SetChecked, cb.Enable, cb.Disable
    function cb:SetChecked(v) setChecked(self, v); Paint(self) end
    function cb:Enable() enable(self); Paint(self) end
    function cb:Disable() disable(self); Paint(self) end
    cb:SetScript("PostClick", Paint)   -- (a click: after the page's own OnClick)
    Paint(cb)
    return cb
end
-- A setting's row: the switch, its name beside it, what it does under it. Returns the switch, the name and how tall
-- the row is.
function ns.SwitchRow(parent, x, y, label, hint, width)
    local cb = ns.Switch(parent)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 4, y - 3)
    local name = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", cb, "TOPRIGHT", 8, -1)
    if width then name:SetWidth(width); name:SetJustifyH("LEFT"); name:SetWordWrap(false) end
    name:SetText(label)
    if hint and hint ~= "" then
        local h = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
        if width then h:SetWidth(width); h:SetJustifyH("LEFT"); h:SetWordWrap(false) end
        h:SetText(hint)
        name.hint = h
        cb.nameFS = name
        return cb, name, 38
    end
    cb.nameFS = name
    return cb, name, 30
end

-- A box around a group of settings on a page: a slightly lighter field with a faint gold edge and its heading at
-- the top. Drawn on the page itself (textures only, under everything). card:Close(y) sets where it ends.
function ns.Card(o, x, y, w, title)
    local c = { top = y }
    c.bg = o:CreateTexture(nil, "BACKGROUND")
    c.bg:SetColorTexture(1, 0.9, 0.7, 0.045)
    c.bg:SetPoint("TOPLEFT", o, "TOPLEFT", x, y)
    c.bg:SetWidth(w)
    c.edges = {}
    for i = 1, 4 do
        local e = o:CreateTexture(nil, "BORDER")
        e:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.28)
        c.edges[i] = e
    end
    c.edges[1]:SetPoint("TOPLEFT", c.bg, "TOPLEFT"); c.edges[1]:SetPoint("TOPRIGHT", c.bg, "TOPRIGHT"); c.edges[1]:SetHeight(1)
    c.edges[2]:SetPoint("BOTTOMLEFT", c.bg, "BOTTOMLEFT"); c.edges[2]:SetPoint("BOTTOMRIGHT", c.bg, "BOTTOMRIGHT"); c.edges[2]:SetHeight(1)
    c.edges[3]:SetPoint("TOPLEFT", c.bg, "TOPLEFT"); c.edges[3]:SetPoint("BOTTOMLEFT", c.bg, "BOTTOMLEFT"); c.edges[3]:SetWidth(1)
    c.edges[4]:SetPoint("TOPRIGHT", c.bg, "TOPRIGHT"); c.edges[4]:SetPoint("BOTTOMRIGHT", c.bg, "BOTTOMRIGHT"); c.edges[4]:SetWidth(1)
    if title then
        c.title = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        ns.TitleFont(c.title, 13)
        c.title:SetPoint("TOPLEFT", o, "TOPLEFT", x + 10, y - 8)
        c.title:SetText(title)
        c.title:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    end
    function c:Close(bottom) self.bg:SetHeight(math.max(20, self.top - bottom + 6)) end
    return c
end

-- A line in a drop-down menu: plain text that lights up under the mouse, like Blizzard's menus.
local function MenuRow(parent, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 18)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    hl:SetBlendMode("ADD")
    b:SetNormalFontObject("GameFontHighlightSmall")
    b:SetHighlightFontObject("GameFontHighlightSmall")
    b:SetText(" ")
    local fs = b:GetFontString()
    if fs then
        fs:ClearAllPoints()
        fs:SetPoint("LEFT", b, "LEFT", 6, 0)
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

local function SavePoint(frame, key)
    local p, rel, rp, x, y = frame:GetPoint()
    if rel and rel ~= UIParent then   -- hangs on another frame: keep where it is now, against the screen
        local l, t = frame:GetLeft(), frame:GetTop()
        if not (l and t) then return end
        p, rp, x, y = "TOPLEFT", "BOTTOMLEFT", l, t
    end
    db()[key] = { p, rp, x, y }
end

local function LoadPoint(frame, key, default)
    local pt = db()[key] or default
    frame:ClearAllPoints()
    frame:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
end

-- ---------------------------------------------------------------- popups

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
    text = "Reset all kill and respawn data for all mobs?",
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
        r:SetText(name == cur and ("|cffffd100> " .. name .. "|r") or name)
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
                h.line:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.35)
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

-- The menu for one player: KOS, avoid, the guild, a note, forget.
function ns.EnemyMenu(anchor, key)
    local r = ns.db.enemies[key]
    if not r then return end
    -- Avoid is for friendly players (who you'd group with), KOS and bounties for enemies: each gets its own
    local enemy = ns.IsEnemyRecord(key, r)
    if not enemy then
        local items = {
            { r.note and "Edit note" or "Add note", function() StaticPopup_Show("WATCHX_NOTE", r.name, nil, key) end },
            { r.avoid and "|cffffc090Remove from avoid list|r" or "|cffff8040Avoid – don't play with|r", function() ns.SetAvoid(key, not r.avoid) end },
            { "", head = true },
            { "|cff909090Forget this player...|r", function() StaticPopup_Show("WATCHX_FORGET", r.name, nil, key) end },
        }
        ns.ShowMenu(anchor, r.name or key, items)
        return
    end
    -- whole lines in one colour: red = KOS, gold = bounty; then where to tell, each in its chat's colour
    local items = {
        { r.kos and "|cffff9090Remove from KOS|r" or "|cffff4040Kill on sight (KOS)|r", function() ns.SetKOS(key, not r.kos) end },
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
        items[#items + 1] = { "|cffffa000WANTED – put a bounty on them|r", function() ns.ShowBounty(key) end }
    end
    items[#items + 1] = { r.note and "Edit note" or "Add note", function() StaticPopup_Show("WATCHX_NOTE", r.name, nil, key) end }
    if r.avoid then   -- (an enemy on it from before: only to take them off)
        items[#items + 1] = { "|cffffc090Remove from avoid list|r", function() ns.SetAvoid(key, false) end }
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
    b:SetSize(24, 24)
    b:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -4, -4)
    b:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
    b:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
    b:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
    b:SetScript("OnClick", onClick or function() parent:Hide() end)
    return b
end

-- A small x inside a search box that empties it (shown while there's text).
local function ClearX(box)
    local b = CreateFrame("Button", nil, box)
    b:SetSize(14, 14)
    b:SetPoint("RIGHT", box, "RIGHT", -3, 0)
    b:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
    b:SetHighlightTexture("Interface\\Buttons\\UI-StopButton", "ADD")
    local t = b:GetNormalTexture()
    if t then t:SetVertexColor(0.75, 0.65, 0.45) end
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
            local l = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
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
        kl:SetText("|cff808080the reward is paid for each kill, up to this many|r")
        f.forever = ns.CheckBox(f)
        f.forever:SetSize(22, 22)
        f.forever:SetPoint("TOPLEFT", f, "TOPLEFT", BX, -158)
        local fl = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fl:SetPoint("LEFT", f.forever, "RIGHT", 2, 1)
        fl:SetText("No end date  |cff808080(else it ends after 14 days)|r")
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
                if last == "" then f.err:SetText("And the last name – every name has one"); f.shareHint:Hide(); f.lastBox:SetFocus() return end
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
    local NAV = {
        { group = "GENERAL" }, { "main", "WatchX" }, { "alerts", "Alerts & scan" }, { "swing", "Swing & wand timer" },
        { "procs", "Class procs" },
        { group = "PVP" }, { "enemies", "Enemies list" }, { "plates", "Nameplates" }, { "kos", "KOS & bounties" },
        { "avoid", "Avoid list" }, { "range", "Range" }, { "shield", "Shield" },
        { group = "LEVELING" }, { "level", "XP boosts" }, { "buffs", "Buff warnings" }, { "rebuff", "Rebuff icons" },
    }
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
        win:SetSize(900, 660)
        win:SetFrameStrata("HIGH")   -- (popups, menus and WatchX's other windows open above it)
        win:SetToplevel(true)
        win:SetClampedToScreen(true)
        win:SetMovable(true)
        win:EnableMouse(true)
        win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart", win.StartMoving)
        win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePoint(self, "settingsPoint") end)
        LoadPoint(win, "settingsPoint", { "CENTER", "CENTER", 0, 20 })
        -- the window look (stone in the gold trim), with the logo before the title
        local wt = Window(win, "")
        wt:Hide()
        tinsert(UISpecialFrames, "WatchXSettings")
        local logo = win:CreateTexture(nil, "OVERLAY")
        logo:SetSize(30, 30)
        logo:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -9)
        logo:SetTexture(LOGO)
        local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        ns.TitleFont(title, 18)
        title:SetTextColor(ns.GOLD_HI[1], ns.GOLD_HI[2], ns.GOLD_HI[3])
        title:SetPoint("LEFT", logo, "RIGHT", 8, 1)
        title:SetText("WatchX")
        local by = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        by:SetPoint("LEFT", title, "RIGHT", 10, -1)
        by:SetText("Made by " .. ns.AUTHOR .. "  ·  v" .. tostring(ns.GetVersion and ns.GetVersion() or "?"))
        win.exp = Button(win, "Export / import", 150, 22, function() ns.ShowExport() end)
        win.exp:SetPoint("TOPRIGHT", win, "TOPRIGHT", -40, -13)
        win.exp:SetScript("OnEnter", function(self)
            Tip(self, "Export / import", "All of WatchX as one text: every setting, the alert profiles, the Enemies "
                .. "history, KOS and bounties – for all your characters. Keep it, or move it to another PC.")
        end)
        win.exp:SetScript("OnLeave", GameTooltip_Hide)
        -- Unlock / Lock the bars, right here (the window stays open)
        win.lock = Button(win, "Unlock bars", 130, 22, function()
            if ns.IsMoving and ns.IsMoving() then ns.StopMove() else ns.StartMove(true) end
        end)
        win.lock:SetPoint("RIGHT", win.exp, "LEFT", -8, 0)
        -- the setup guide again (the first-start pages: what each part is, and ticks for it)
        win.guide = Button(win, "Setup guide", 110, 22, function() if ns.ShowWizard then win:Hide(); ns.ShowWizard() end end)
        win.guide:SetPoint("RIGHT", win.lock, "LEFT", -8, 0)
        win.guide:SetScript("OnEnter", function(self) Tip(self, "Setup guide", "A page for each part of WatchX: what it does, how to use it, and ticks to switch it on or off. Also /wx setup.") end)
        win.guide:SetScript("OnLeave", GameTooltip_Hide)
        win.news = Button(win, "What's new", 100, 22, function() if ns.ShowNews then win:Hide(); ns.ShowNews() end end)
        win.news:SetPoint("RIGHT", win.guide, "LEFT", -8, 0)
        win.news:SetScript("OnEnter", function(self) Tip(self, "What's new", "What's new in this version of WatchX. It shows once by itself after an update. Also /wx new.") end)
        win.news:SetScript("OnLeave", GameTooltip_Hide)
        win.lock:SetScript("OnEnter", function(self)
            Tip(self, (ns.IsMoving and ns.IsMoving()) and "Lock bars" or "Unlock bars",
                "Unlocked, you can drag the bars and icons, and size them by their bottom edge or the wheel. "
                .. "Drag this window aside if it's in the way.")
        end)
        win.lock:SetScript("OnLeave", GameTooltip_Hide)
        function ns.PaintLockButton()
            local on = ns.IsMoving and ns.IsMoving()
            SetButtonText(win.lock, on and "|cff40ff40Lock bars|r" or "Unlock bars")
        end
        ns.PaintLockButton()
        local x = CloseX(win)
        -- minimize: just the top line (Lock / Export stay); click again for the whole window
        win.min = Button(win, "-", 24, 20, function() ns.MinimizeWindow(not win.minimized) end)
        win.min:SetPoint("RIGHT", x, "LEFT", -4, 0)
        win.min:SetScript("OnEnter", function(self) Tip(self, win.minimized and "Show it all" or "Minimize", "Just the top line – click again for the whole window.") end)
        win.min:SetScript("OnLeave", GameTooltip_Hide)
        win.exp:ClearAllPoints()
        win.exp:SetPoint("RIGHT", win.min, "LEFT", -10, 0)
        local line = win:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.45)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", win, "TOPLEFT", 6, -48)
        line:SetPoint("TOPRIGHT", win, "TOPRIGHT", -6, -48)
        -- the list of pages
        local nav = CreateFrame("Frame", nil, win)
        win.nav, win.line = nav, line
        nav:SetPoint("TOPLEFT", win, "TOPLEFT", 6, -49)
        nav:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 6, 6)
        nav:SetWidth(176)
        local nbg = nav:CreateTexture(nil, "BACKGROUND")
        nbg:SetAllPoints()
        nbg:SetColorTexture(0, 0, 0, 0.3)
        local vline = nav:CreateTexture(nil, "ARTWORK")
        vline:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.3)
        vline:SetWidth(1)
        vline:SetPoint("TOPRIGHT", nav, "TOPRIGHT", 0, 0)
        vline:SetPoint("BOTTOMRIGHT", nav, "BOTTOMRIGHT", 0, 0)
        win.navButtons = {}
        local y = -6
        for _, it in ipairs(NAV) do
            if it.group then
                y = y - 8
                local h = nav:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                h:SetPoint("TOPLEFT", nav, "TOPLEFT", 12, y)
                h:SetText(it.group)
                h:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
                y = y - 18
            else
                local b = CreateFrame("Button", nil, nav)
                b:SetSize(174, 24)
                b:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, y)
                b.sel = b:CreateTexture(nil, "BACKGROUND")
                b.sel:SetAllPoints()
                b.sel:SetColorTexture(1, 0.82, 0.25, 0.13)
                b.bar = b:CreateTexture(nil, "ARTWORK")
                b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT")
                b.bar:SetWidth(3)
                b.bar:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
                local hl = b:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints()
                hl:SetColorTexture(1, 1, 1, 0.06)
                b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                b.text:SetPoint("LEFT", b, "LEFT", 20, 0)
                b.text:SetText(it[2])
                b.key = it[1]
                b:SetScript("OnClick", function() ns.OpenWindow(it[1]) end)
                win.navButtons[#win.navButtons + 1] = b
                y = y - 25
            end
        end
        local made = nav:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        made:SetPoint("BOTTOMLEFT", nav, "BOTTOMLEFT", 12, 10)
        made:SetText("/wx · /wx help")
        content = CreateFrame("Frame", nil, win)
        content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 6, -2)
        content:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -8, 8)
        win:Hide()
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
        win:SetHeight(on and 50 or 660)
        win.nav:SetShown(not on)
        content:SetShown(not on)
        win.line:SetShown(not on)
        SetButtonText(win.min, on and "+" or "-")
        if l and t then SavePoint(win, "settingsPoint") end
    end
    function ns.OpenWindow(key)
        if not win then Build() end
        if win.minimized then ns.MinimizeWindow(false) end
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
                if h.SetVerticalScroll then h:SetVerticalScroll(0) end
            end
            page:Hide()
            page:Show()   -- (its OnShow fills it in)
        end
        for _, b in ipairs(win.navButtons) do
            local on = b.key == key
            b.sel:SetShown(on)
            b.bar:SetShown(on)
            b.text:SetFontObject(on and "GameFontNormal" or "GameFontHighlight")
        end
        win.current = key
        win:Show()
        if win.Raise then win:Raise() end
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
        logo:SetTexture(LOGO)
        local t = land:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        t:SetPoint("LEFT", logo, "RIGHT", 14, 4)
        t:SetText("WatchX")
        local v = land:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        v:SetPoint("TOPLEFT", t, "BOTTOMLEFT", 2, -4)
        v:SetText("Version " .. tostring(ns.GetVersion and ns.GetVersion() or "?") .. "  ·  Made by " .. ns.AUTHOR)
        local d = land:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        d:SetPoint("TOP", land, "TOP", 0, -132)
        d:SetWidth(520)
        d:SetSpacing(4)
        d:SetText("PvP: the enemies around you, KOS and bounties, stealth warnings.\n"
            .. "A rare scan, XP boosts, buff warnings and rebuff icons – and alerts on your phone.")
        local open = Button(land, "Open WatchX settings", 240, 30, function() ns.OpenWindow("main") end)
        open:SetPoint("TOP", d, "BOTTOM", 0, -24)
        local h = land:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("TOP", open, "BOTTOM", 0, -12)
        h:SetText("or type /wx settings  ·  Esc closes it")
        return land
    end
end

local function BuildSettings()
    -- Two pages here: the main one (the modules – PvP first – phone links, general things) and "Alerts & scan"
    -- (the rare scan and how alerts look). Each scrolls when the window is too small: everything sits on "o",
    -- inside a scroll frame. The helpers below always add to the current "o" and "y".
    local W = 580            -- content width: everything stays inside it
    local L, COL2 = 24, 314  -- left edge, second column
    local o, y
    local card   -- the box around the current section (closed where the next one starts)
    local function closeCard()
        if card then card:Close(y); card = nil; y = y - 8 end
    end
    local function NewPage(globalName, name, titleText, subText)
        closeCard()
        local pg = CreateFrame("Frame", globalName, UIParent)
        pg.name = name
        pg:Hide()
        local scroll = CreateFrame("ScrollFrame", nil, pg, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", pg, "TOPLEFT", 0, -4)
        scroll:SetPoint("BOTTOMRIGHT", pg, "BOTTOMRIGHT", -28, 4)
        local c = CreateFrame("Frame", nil, scroll)
        c:SetSize(620, 900)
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
    local page = NewPage("WatchXOptions", "WatchX", "WatchX", "PvP: the enemies around you, KOS, alerts on your phone  ·  by " .. ns.AUTHOR)
    local mainO = o

    local fields, checks = {}, {}
    local chips   -- the watch list's names (Alerts & scan page)
    -- A section: a small accent-colored heading with a thin line after it.
    local function section(label)
        closeCard()
        y = y - 4
        card = ns.Card(o, 12, y, W + 24, label)
        y = y - 30
    end

    -- A text field: label at the left, the box on the same row. x/labelW/boxW for two per row.
    local function field(key, label, tip, x, labelW, boxW, load, store)
        x, labelW, boxW = x or L, labelW or 120, boxW or (W - 130)
        local name = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        name:SetPoint("TOPLEFT", o, "TOPLEFT", x, y - 4)
        name:SetWidth(labelW)
        name:SetJustifyH("LEFT")
        name:SetWordWrap(false)
        name:SetText(label)
        local e = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
        e:SetSize(boxW, 20)
        e:SetPoint("TOPLEFT", o, "TOPLEFT", x + labelW + 6, y)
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
        return e
    end

    -- A check box: label with a grey hint on the same line. col2 puts it in the second column.
    local lastRowH = 26
    local function check(label, hint, get, set, col2, width)
        if col2 then y = y + lastRowH end   -- (the second column: beside the last one)
        local cb, name, rowH = ns.SwitchRow(o, col2 and COL2 or (L - 4), y + 2, label, hint, (width or (COL2 - L - 40)) - 56)
        lastRowH = rowH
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


    -- A module: an ON / OFF switch (green / red), its name and what it is under it (as in the setup guide), and a
    -- button to its own page.
    local function module(label, hint, get, set, open)
        local cb, name, rowH = ns.SwitchRow(o, L - 4, y + 2, label, hint, W - (open and 114 or 30) - 56)
        cb.get = get
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            self:SetChecked(get())
            if ns.UpdateChatLogPrompt then ns.UpdateChatLogPrompt() end
            if ns.RefreshUI then ns.RefreshUI() end
        end)
        checks[#checks + 1] = cb
        if open then
            local bt = Button(o, "Settings", 80, 20, function() open() end)
            bt:SetPoint("TOPLEFT", o, "TOPLEFT", L + W - 84, y - 2)
        end
        y = y - rowH
    end
    local function openAlerts() ns.OpenAlertSettings() end

    section("PVP")
    module("Enemies", "the enemy players around you, KOS, avoid list, stealth warnings",
        function() return db().nearby end, function(v) ns.SetNearby(v) end, function() ns.OpenNearbySettings() end)
    module("Class icons on nameplates", "class, healers and KOS over enemy players",
        function() return db().plateIcons == true end, function(v) db().plateIcons = v; ns.UpdatePlates() end,
        function() ns.OpenNearbySettings("plates") end)
    module("WANTED bounties", "shared with your guild and friends – reward and note",
        function() return db().wantedOn ~= false end, function(v) db().wantedOn = v end,
        function() ns.OpenNearbySettings("kos") end)
    module("Alert on any enemy player", "phone + the red bar, outside instances",
        function() return db().enemyPlayers end, function(v) ns.SetEnemyPlayers(v) end, openAlerts)
    module("Attacked while idle or AFK", "phone alert",
        function() return db().attackAlert end, function(v) db().attackAlert = v end)
    module("Low health", "a quiet pulsing icon: amber under 20%, red under 10%  ·  /wx hp to test",
        function() return db().lowHp ~= false end, function(v) db().lowHp = v; if ns.UpdateLowHP then ns.UpdateLowHP() end end)
    module("Shield (absorbs)", "how much your shields still soak up – PW: Shield, Ice Barrier, Mana Shield, wards, potions",
        function() return db().shieldBar ~= false end, function(v) db().shieldBar = v; if ns.UpdateShield then ns.UpdateShield() end end,
        function() ns.OpenShieldSettings() end)
    module("Dispels", "a line when you dispel something, and when an enemy dispels a buff off you  ·  /wx dispel to test",
        function() return db().dispels ~= false end, function(v) db().dispels = v end,
        function() ns.OpenNearbySettings("kos") end)
    module("Range to your target", "melee, yards, can they reach you (a friend: your heals)",
        function() return db().plateRange ~= false end, function(v) db().plateRange = v; if ns.StartRange then ns.StartRange() end end,
        function() ns.OpenRangeSettings() end)

    section("MORE")
    module("Class procs", "big text and icon: Overpower, Revenge, Execute, Clearcasting, Shadow Trance …  ·  /wx procs",
        function() return db().procs ~= false end, function(v) db().procs = v end, function() ns.OpenProcSettings() end)
    module("Rare scan", "like unitscan: rare mobs and the names you add",
        function() return db().scanOn ~= false end, function(v) ns.SetScan(v) end, openAlerts)
    module("XP boosts", "rested, XP food, sleeping bag – below max level",
        function() return db().levelHelper ~= false end,
        function(v) db().levelHelper = v; if ns.RefreshLevel then ns.RefreshLevel() end end,
        function() ns.OpenLevelSettings() end)
    module("Buff warnings", "before and when a buff runs out",
        function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end,
        function() ns.OpenBuffSettings() end)
    module("Right-click scrolls (mage)", "a \"Scroll: …\" in your bags: right-click casts Comprehend Scroll on it",
        function() return db().comprehendClick ~= false end, function(v) db().comprehendClick = v end)
    module("Teleports & portals (mage)", "a button: click it for all of yours  ·  /wx ports macro – one for your bars",
        function() return db().portsButton ~= false end, function(v) db().portsButton = v; if ns.RefreshPorts then ns.RefreshPorts() end end)
    module("Eating & drinking timer", "time left and how much health / mana you'll get, mid-screen",
        function() return db().eatTimer ~= false end, function(v) db().eatTimer = v; if ns.RefreshEating then ns.RefreshEating() end end)
    module("Swing timer", "your next melee swing, mid-screen  ·  /wx swing to test",
        function() return db().swingTimer ~= false end, function(v) db().swingTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end,
        function() ns.OpenSwingSettings() end)
    module("Wand timer", "your next wand shot (a hunter's: Auto Shot)",
        function() return db().wandTimer ~= false end, function(v) db().wandTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end,
        function() ns.OpenSwingSettings() end)
    module("Spots on the map", "where to stand for the rares you watch",
        function() return db().mapSpots ~= false end,
        function(v) db().mapSpots = v; ns.Safe("map pins", ns.UpdateMapPins) end)
    module("AFK logout warning", "a phone alert 5 min before",
        function() return db().afkWarn end, function(v) db().afkWarn = v end)
    module("Minimap button", nil,
        function() return not db().minimap.hide end, function(v) ns.SetMinimapShown(v) end)

    section("SIZE")
    local sizeTexts = {}
    do
        -- a click bigger or smaller (10 %), for when dragging the bottom edge is fiddly – a MacBook's small screen
        local function sizeRow(label, key, tip, col2)
            if col2 then y = y + 26 end
            local x = col2 and COL2 or L
            local name = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            name:SetPoint("TOPLEFT", o, "TOPLEFT", x, y - 4)
            name:SetWidth(126)
            name:SetJustifyH("LEFT")
            name:SetWordWrap(false)
            name:SetText(label)
            local pct = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            local function show()
                local v = 0
                for _, k in ipairs(key == "all" and ns.SIZE_KEYS or { key }) do v = math.max(v, ns.GetSize(k)) end
                pct:SetText(key == "all" and "" or (math.floor(v * 100 + 0.5) .. "%"))
            end
            local function step(d)
                for _, k in ipairs(key == "all" and ns.SIZE_KEYS or { key }) do ns.SetSize(k, ns.GetSize(k) + d) end
                for _, fn in ipairs(sizeTexts) do fn() end
            end
            local minus = Button(o, "-", 26, 20, function() step(-0.1) end)
            minus:SetPoint("TOPLEFT", o, "TOPLEFT", x + 130, y)
            pct:SetPoint("LEFT", minus, "RIGHT", 2, 0)
            pct:SetWidth(48)
            local plus = Button(o, "+", 26, 20, function() step(0.1) end)
            plus:SetPoint("LEFT", pct, "RIGHT", 2, 0)
            for _, b in ipairs({ minus, plus }) do
                b:SetScript("OnEnter", function(self) Tip(self, label, tip) end)
                b:SetScript("OnLeave", GameTooltip_Hide)
            end
            sizeTexts[#sizeTexts + 1] = show
            y = y - 26
        end
        sizeRow("Mini bar", "miniScale", "The mini bar – and what hangs under it: the Enemies list, the XP bar and the red alert.")
        sizeRow("Enemies list", "nearbyScale", "The Enemies list. Under the mini bar it has the mini bar's size: this makes both bigger.", true)
        sizeRow("XP bar", "xpBarScale", "The XP bar in a spot of its own (under the mini bar or the XP boost icons it follows them).")
        sizeRow("XP boost icons", "levelScale", "Rested, sleeping bag, XP food, the +% box.", true)
        sizeRow("Rebuff icons", "rebuffScale", "Your buffs and poisons to keep up.")
        sizeRow("|cffffd100Everything|r", "all", "All of them 10 % bigger or smaller. Also: /wx size 150", true)
    end

    section("PHONE")
    -- (a bit shorter: room for the "New topic" button – anyone who knows a topic can read it, screenshots too)
    local ntfyBox = field("ntfyUrl", "ntfy link", "From the ntfy app, e.g. ntfy.sh/your-secret-topic. Anyone who knows the "
        .. "topic can read its alerts (screenshots too): make it long and secret – \"New topic\" picks one.", nil, nil, W - 130 - 96)
    local newTopic = Button(o, "New topic", 90, 20, function()
        local chars, t = "abcdefghijkmnpqrstuvwxyz23456789", {}
        for i = 1, 16 do local n = math.random(1, #chars); t[i] = chars:sub(n, n) end
        ntfyBox:SetText("ntfy.sh/wx-" .. table.concat(t))
        ntfyBox:Store()
        ns.Print("New ntfy topic: |cffffd100" .. ntfyBox:GetText() .. "|r – subscribe to it in the ntfy app (+, the part "
            .. "after ntfy.sh/), then Save & reload.")
    end)
    newTopic:SetPoint("LEFT", ntfyBox, "RIGHT", 6, 0)
    y = y - 28
    field("discordWebhook", "Discord webhook", "Server Settings > Integrations > Webhooks > Copy Webhook URL")
    y = y - 28
    field("ntfyToken", "ntfy token", "Optional – only for protected topics", L, 120, 150)
    field("discordMention", "Mention", "Discord: @here, <@userID> or empty", COL2, 70, W - (COL2 - L) - 80)
    y = y - 28

    local save = Button(o, "Save & reload", 130, 24, function()
        for _, e in ipairs(fields) do e:Store() end
        -- "ntfy.sh/topic" is fine too: https:// is added when it's missing
        for _, key in ipairs({ "ntfyUrl", "discordWebhook" }) do
            local v = db()[key]
            if v ~= "" and not v:match("^%a+://") then db()[key] = "https://" .. v end
        end
        for _, e in ipairs(fields) do e:Load() end
        ns.Print("Saved – reloading so the bridge can read it.")
        ReloadUI()
    end)
    save:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
    save:SetScript("OnEnter", function(self)
        Tip(self, "Save & reload", "WoW only writes settings to disk on a reload – that is when the bridge picks up new links.")
    end)
    save:SetScript("OnLeave", GameTooltip_Hide)
    local test = Button(o, "Send test", 110, 24, function() ns.SendTest() end)
    test:SetPoint("LEFT", save, "RIGHT", 8, 0)
    local guide = Button(o, "How it works", 120, 24, function() HideBlizzardMenus(); ns.ShowHelp() end)
    guide:SetPoint("LEFT", test, "RIGHT", 8, 0)
    y = y - 34

    local status = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
    status:SetWidth(W - 4)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")
    status:SetSpacing(3)
    y = y - 52
    closeCard()

    local function OnShow()
        chips:Refresh()
        for _, fn in ipairs(sizeTexts) do fn() end
        for _, e in ipairs(fields) do e:Load() end
        for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end
        local d = db()
        status:SetText("Instant alerts: " .. (d.instant == false and "|cff808080off|r"
                or d.instantOK == false and "|cffff8040not working here – the chat log is used (yellow bar)|r"
                or d.instantOK and "|cff40ff40working|r" or "|cffffd100press Send test to check|r")
            .. "\n|cff808080Install the bridge once: get |cffffd100WatchX-Bridge.zip|cff808080 from |cffffd100" .. ns.BRIDGE_URL
            .. "|cff808080, unzip it and double-click \"Install (Mac)\" or \"Install (Windows)\".|r")
    end


    page:SetScript("OnShow", OnShow)
    o:SetHeight(-y + 70)   -- the whole page, for the scroll bar

    -- the second page: the rare scan and how alerts look
    local alertsPage = NewPage(nil, "Alerts & scan", "Alerts & scan", "the rare scan, the mini bar and the red alert")
    section("MODULE & PROFILE")
    check("Rare scan", "rare mobs and the names you watch",
        function() return db().scanOn ~= false end, function(v) ns.SetScan(v) end)
    do
        -- alert profiles: what you watch and how you're alerted, one set each – Camping, Leveling, PvP …
        local plab = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        plab:SetPoint("TOPLEFT", o, "TOPLEFT", L, y - 4)
        plab:SetText("Alert profile")
        local pb = Button(o, "", 170, 22, function(self) ns.ToggleProfileMenu(self) end)
        pb:SetPoint("TOPLEFT", o, "TOPLEFT", L + 120, y)
        pb:SetScript("OnEnter", function(self)
            Tip(self, "Alert profile", "A set of what you watch and how you're alerted (this page) – e.g. Camping for "
                .. "a rare, Leveling, PvP. Switch, make a new one or delete one here. Each character keeps its own. "
                .. "Everything else (bars, PvP, leveling) is the same in every profile.")
        end)
        pb:SetScript("OnLeave", GameTooltip_Hide)
        profileLabels[#profileLabels + 1] = function(name) SetButtonText(pb, name .. "  |cff999999v|r") end
        local ph = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        ph:SetPoint("LEFT", pb, "RIGHT", 10, 0)
        ph:SetText("what you watch and how you're alerted")
        y = y - 30
    end
    section("RARE SCAN")
    check("Any enemy player", "PvP",
        function() return db().enemyPlayers end, function(v) ns.SetEnemyPlayers(v) end)
    check("Any friendly player", "not in cities",
        function() return db().friendlyPlayers end, function(v) ns.SetFriendlyPlayers(v) end, true)
    y = y - 4
    -- The watch list: type a name and press Add (or target something and press Add target). Every name
    -- shows below with an × to remove it; click a name to switch it off/on.
    local lab = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    lab:SetPoint("TOPLEFT", o, "TOPLEFT", L, y - 4)
    lab:SetWidth(114)
    lab:SetJustifyH("LEFT")
    lab:SetText("Watch list")
    local entry = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
    local boxW = W - 120 - 6 - 60 - 6 - 90 - 6 - 104
    entry:SetSize(boxW, 20)
    entry:SetPoint("TOPLEFT", o, "TOPLEFT", L + 126, y)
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
        Tip(self, "Watch list", "Exact name of a rare mob or a player (friendly or enemy), then press Enter or Add.")
    end)
    entry:SetScript("OnLeave", GameTooltip_Hide)
    local addB = Button(o, "Add", 60, 22, AddTyped)
    addB:SetPoint("LEFT", entry, "RIGHT", 6, 0)
    local addT = Button(o, "Add target", 90, 22, function()
        if ns.AddTarget() then chips:Refresh() end
    end)
    addT:SetPoint("LEFT", addB, "RIGHT", 6, 0)
    local browse = Button(o, "Browse rares", 104, 22, function() ns.ShowRares() end)
    browse:SetPoint("LEFT", addT, "RIGHT", 6, 0)
    browse:SetScript("OnEnter", function(self)
        Tip(self, "Rare catalogue", "Every rare mob in the game – search by name or zone, near your level or in "
            .. "this zone, and click one to watch it.")
    end)
    browse:SetScript("OnLeave", GameTooltip_Hide)
    y = y - 26

    -- the names, three per row
    local COLS, CHIP_H = 3, 20
    local chipW = math.floor((W - 126 - (COLS - 1) * 6) / COLS)
    chips = { list = {} }
    chips.empty = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    chips.empty:SetPoint("TOPLEFT", o, "TOPLEFT", L + 128, y - 4)
    chips.empty:SetText("Nothing watched yet – type a name, or press Browse rares.")
    for i = 1, ns.MAX_CUSTOM + #ns.PRESETS do
        local c = CreateFrame("Button", nil, o)
        c:SetSize(chipW, CHIP_H - 2)
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        c:SetPoint("TOPLEFT", o, "TOPLEFT", L + 126 + col * (chipW + 6), y - row * CHIP_H)
        local bg = c:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.13, 0.10, 0.06, 0.95)
        c.edge = c:CreateTexture(nil, "BORDER")
        c.edge:SetPoint("TOPLEFT"); c.edge:SetPoint("BOTTOMLEFT")
        c.edge:SetWidth(2)
        local hl = c:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.06)
        -- on/off: a check box at the left (off keeps the name on the list; × takes it off)
        c.box = c:CreateTexture(nil, "ARTWORK")
        c.box:SetSize(16, 16)
        c.box:SetPoint("LEFT", c, "LEFT", 4, 0)
        c.box:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
        c.check = c:CreateTexture(nil, "OVERLAY")
        c.check:SetAllPoints(c.box)
        c.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.text:SetPoint("LEFT", c, "LEFT", 23, 0)
        c.text:SetPoint("RIGHT", c, "RIGHT", -18, 0)
        c.text:SetJustifyH("LEFT")
        c.text:SetWordWrap(false)
        c.del = CreateFrame("Button", nil, c)
        c.del:SetSize(10, 10)
        c.del:SetPoint("RIGHT", c, "RIGHT", -5, 0)
        c.del:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
        c.del:SetHighlightTexture("Interface\\Buttons\\UI-StopButton", "ADD")
        local dt = c.del:GetNormalTexture()
        if dt then dt:SetVertexColor(0.6, 0.6, 0.6) end
        c.del:SetScript("OnClick", function()
            if not c.name then return end
            if c.preset then ns.SetWatched(c.name, nil) else ns.RemoveCustom(c.name) end
            chips:Refresh()
        end)
        c.del:SetScript("OnEnter", function(self) Tip(self, "Remove", "Take " .. (c.name or "?") .. " off the list.") end)
        c.del:SetScript("OnLeave", GameTooltip_Hide)
        c:SetScript("OnClick", function()
            if c.name then ns.SetWatched(c.name, not db().watch[c.name], true); chips:Refresh() end
        end)
        c:SetScript("OnEnter", function(self)
            Tip(self, c.name or "?", db().watch[c.name or ""] and "On – it's looked for." or "Off – kept on the list, not looked for.",
                "|cffffd100Click:|r on/off", "|cffffd100×:|r take it off the list")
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
                c.box:SetAlpha(on and 1 or 0.6)
                c.edge:SetColorTexture(on and ACCENT[1] or 0.4, on and ACCENT[2] or 0.4, on and ACCENT[3] or 0.4, 1)
                c:Show()
            else
                c:Hide()
            end
        end
        self.empty:SetShown(#names == 0)
    end
    ns.RefreshWatchChips = function() if alertsPage:IsShown() then chips:Refresh() end end
    page.watchEntry, page.watchChips = entry, chips
    y = y - math.ceil((ns.MAX_CUSTOM + #ns.PRESETS) / COLS) * CHIP_H - 4

    section("ALERTS")
    check("Phone alerts", "ntfy / Discord",
        function() return db().whisper end, function(v) db().whisper = v end)
    check("Instant alerts", "with a screenshot",
        function() return db().instant ~= false end, function(v) db().instant = v; db().instantOK = nil end, true)
    check("Alert on death", "when it's killed",
        function() return db().notifyDeath end, function(v) db().notifyDeath = v end)
    check("Sound", "raid warning",
        function() return db().sound end, function(v) db().sound = v end, true)

    section("DISPLAY")
    check("Mini bar", "status on screen",
        function() return db().show end, function(v) ns.SetMiniShown(v) end)
    check("Only on alerts", "hidden until a hit",
        function() return db().miniQuiet end, function(v) db().miniQuiet = v end, true)
    check("Auto-hide", "when nothing is watched",
        function() return db().hideIdle end, function(v) db().hideIdle = v end)
    check("Alert in the mini bar's spot", "off: own spot",
        function() return db().alertSame ~= false end, function(v) db().alertSame = v end, true)
    local reset = Button(o, "Reset timers", 110, 22, function() StaticPopup_Show("WATCHX_RESET") end)
    reset:SetPoint("TOPLEFT", o, "TOPLEFT", L, y - 4)
    y = y - 34

    closeCard()
    alertsPage:SetScript("OnShow", OnShow)
    o:SetHeight(-y + 70)
    page.alerts = alertsPage

    settingsPage = page
    ns.AddTab("main", page)
    ns.AddTab("alerts", alertsPage)
    -- Esc > Options > AddOns > WatchX: just a page with a button to WatchX's own window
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
    ns.BuildNearbySettings()
    ns.BuildLevelSettings()
    ns.BuildBuffSettings()
    ns.BuildRebuffSettings()
    if ns.BuildSwingSettings then ns.BuildSwingSettings() end
    if ns.BuildRangeSettings then ns.BuildRangeSettings() end
    if ns.BuildShieldSettings then ns.BuildShieldSettings() end
    if ns.BuildProcSettings then ns.BuildProcSettings() end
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
        if db().scanOn == false then ns.Print("|cffffd100The rare scan is off|r – switch it on under Settings > WatchX.") end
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
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 0.82, 0, 0.12)
        b.check = b:CreateTexture(nil, "ARTWORK")
        b.check:SetSize(14, 14)
        b.check:SetPoint("LEFT", b, "LEFT", 4, 0)
        b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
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
            b.name:SetText((r[6] and "|cffffd100" or "") .. r[2] .. (r[6] and "|r" or ""))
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
        Window(f, "Rare catalogue", 200)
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
        local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        head:SetPoint("TOPLEFT", f, "TOPLEFT", 22 + 22, -66)
        head:SetText("Name")
        local hl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hl:SetPoint("TOPLEFT", f, "TOPLEFT", 22 + 216, -66)
        hl:SetText("Level")
        local hz = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        hz:SetPoint("TOPLEFT", f, "TOPLEFT", 22 + 270, -66)
        hz:SetText("Zone")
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
        f:SetScript("OnShow", function() ns.RefreshRares() end)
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
local function ClassColor(c) return ns.ClassColor(c) end   -- defined with the Nearby list
local function ClassName(c) return ns.ClassName(c) end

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
    { key = "kos", label = "Blacklist", w = 100, j = "CENTER", num = true },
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
    Window(f, "Enemies", 200)
    tinsert(UISpecialFrames, "WatchXHistory")
    CloseX(f)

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
    for _, t in ipairs({ { "all", "All players", "head" }, { "kos", "KOS", "skull" }, { "guilds", "KOS guilds", "tabard" },
            { "wanted", "Wanted", "coin" }, { "notes", "Notes", "note" }, { "standings", "Standings", "crown" },
            { "avoid", "|cffff9a40Avoid|r", "pass" }, { "me", "|cffffd100Me|r", "head" } }) do
        local b = FlatButton(f, t[2], 78, 24, function()
            f.tab = t[1]
            f.backTo, f.guildFilter, f.pcKey = nil, nil, nil
            ns.RefreshHistory()
        end)
        ns.StyleTab(b, ns.IC[t[3]][1])
        b.ic = t[3]
        if t[1] == "avoid" then b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -16, -40)   -- your side: apart, at the far end
        elseif t[1] == "me" then   -- you: beside Avoid, with your own face
            b:SetPoint("RIGHT", f.avoidTab, "LEFT", -4, 0)
            if b.icon and SetPortraitTexture and pcall(SetPortraitTexture, b.icon, "player") then b.icon:SetTexCoord(0, 1, 0, 1) end
            b:SetScript("OnEnter", function(self) Tip(self, "Me", "What's happened to you and what you've done – only you see it.") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
        elseif prev then b:SetPoint("LEFT", prev, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -40) end
        if t[1] == "avoid" then
            f.avoidTab = b
            b:SetScript("OnEnter", function(self) Tip(self, "Avoid", "Players on your side you don't want to play with – not enemies.") end)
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
    f.search.hint:SetText("Search name, guild, zone, note...")
    f.search:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    f.search:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    f.clear = ClearX(f.search)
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
        local bg = h:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.22, 0.17, 0.09, 1)
        local hl = h:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.18)
        h.text = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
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
    -- Guilds tab: add a guild to the blacklist by name
    f.addG = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
    f.addG:SetSize(150, 20)
    f.addG:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 240, 11)
    f.addG:SetAutoFocus(false)
    f.addG.hint = f.addG:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.addG.hint:SetPoint("LEFT", f.addG, "LEFT", 2, 0)
    f.addG.hint:SetText("Guild to blacklist...")
    local function addGuild()
        local t = ns.Trim(f.addG:GetText())
        if t ~= "" then ns.SetGuildKOS(t, true); f.addG:SetText("") end   -- (History follows: SetGuildKOS marks it)
        f.addG:ClearFocus()
    end
    f.addG:SetScript("OnEnterPressed", addGuild)
    f.addG:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
    f.addG:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
    f.addGB = FlatButton(f, "Blacklist", 70, 20, addGuild)
    f.addGB:SetPoint("LEFT", f.addG, "RIGHT", 6, 0)
    f.addW = FlatButton(f, "+ Add bounty", 120, 22, function() ns.ShowBounty() end)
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
        Tip(self, "Most wanted", "The enemy players who've killed you, your guild and your friends the most – and how many times you've killed them.")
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

    f:SetScript("OnShow", function() ns.RefreshHistory() end)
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
        if f.kb then f.kb:Hide() end
        f.scroll:Hide()
        for _, h in ipairs(f.heads) do h:Hide() end
        f.addG:Hide(); f.addGB:Hide(); f.addW:Hide(); f.stWanted:Hide(); f.stHunt:Hide()
        f.count:SetText("")
        f.hint:SetText("< Back: the list again  ·  More...: avoid, tell your guild or friends, forget")
        return
    end
    if f.pc then f.pc:Hide() end
    -- Me: your own page
    if f.me then f.me:SetShown(f.tab == "me") end
    if f.tab == "me" and f.me then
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
        f.hint:SetText("Click a row: their card on the right  ·  click an enemy: everything about them")
        ns.RefreshKillboard(f)
        return
    end
    f.addG:SetShown(guildsTab); f.addGB:SetShown(guildsTab)
    f.addW:SetShown(f.tab == "wanted")
    f.stWanted:SetShown(standTab); f.stHunt:SetShown(standTab)
    f.stWanted:SetAlpha(huntersView and 0.5 or 1); f.stHunt:SetAlpha(huntersView and 1 or 0.5)
    f.hint:SetText(guildsTab and "Click a guild: its card  ·  right-click: KOS it, show its players"
        or f.tab == "avoid" and "Click a player: their card  ·  right-click: note, off the list, forget"
        or f.tab == "notes" and "Click a player: their card  ·  right-click: note, KOS, forget"
        or wantedTab and "Click a bounty: its card  ·  right-click: edit, take down, mark paid"
        or huntersView and "Hover: who they've killed, and who's killed them"
        or standTab and "Hover: who they've killed and who's hunted them  ·  click: KOS, note, bounty"
        or "Click a player: their card  ·  double-click: the whole player card  ·  right-click: KOS, note, forget")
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
    local function Who(name) return ns.IsMe and ns.IsMe(name) and "|cffffd100you|r" or ((name or "?"):gsub("%-", " ")) end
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
            local ok = f.tab == "all" or (f.tab == "kos" and kos) or (f.tab == "avoid" and r.avoid) or (f.tab == "wanted" and r.wanted) or (f.tab == "notes" and r.note)
            if ok and f.guildFilter and (r.guild or ""):lower() ~= f.guildFilter then ok = false end   -- one guild's players
            if ok and match(r.name, key, r.guild, r.zone, r.note, r.class) then
                -- the text columns in lower case once here, so the sort compares them as they are
                items[#items + 1] = { key = key, r = r, kos = kos, name = (r.name or key):lower(), level = r.level or 0,
                    class = r.class or "", guild = (r.guild or "~"):lower(), kills = r.kills or 0, deaths = r.deaths or 0,
                    seen = r.seen or 0, lastSeen = r.lastSeen or 0, zone = (r.zone or "~"):lower(), note = (r.note or "~"):lower() }
                local w = r.wanted
                if wantedTab and w then
                    local it = items[#items]
                    it.reward, it.by, it.posted = w.copper or 0, (w.by or "~"):lower(), w.t or 0
                    local st = ns.WantedState(w)
                    it.st = st
                    it.status = st.settled and "4" or (st.kills > 0 and "3") or "1"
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
    -- the list in the Killboard's look: tiles, rows with an icon, the chosen one's card
    if f.lp and ns.RenderListPage and not standTab then
        f.scroll:Hide()
        for _, h in ipairs(f.heads) do h:Hide() end
        f.lp:Show()
        local shown = ns.RenderListPage(f, items, total)
        local what = guildsTab and "guilds" or wantedTab and "bounties" or "enemy players"
        local only = ({ kos = "KOS players", notes = "players with a note", avoid = "players you avoid" })[f.tab]
        local head
        if wantedTab then head = #items .. " " .. what
        elseif only then   -- (a part of them: say how many of that, not "of 438")
            head = #items .. " " .. only .. "  |cff9d9282·  " .. total .. " enemy players met in all|r"
        elseif shown == total then head = total .. " " .. what .. (guildsTab and "" or " met")
        else head = "Showing " .. shown .. " of " .. total .. " " .. what end
        f.count:SetText(head
            .. (f.guildFilter and not guildsTab and ("  |cffffd100in <" .. (f.guildName or f.guildFilter) .. ">|r") or "")
            .. (#items > HIST_MAX and (" (first " .. HIST_MAX .. ")") or ""))
        return
    end
end

function ns.ShowHistory(tab)
    history = history or BuildHistory()
    if tab then   -- opened for a tab: no old search, guild or Back from last time
        history.tab, history.backTo, history.guildFilter = tab, nil, nil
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
        h.title:SetTextColor(0.8, 0.64, 0.3)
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
        for _, g in ipairs(L and L.g or {}) do out[#out + 1] = { kind = "death", t = g.t or 0, z = g.z, who = { g.who } } end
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
        pc.line:SetText(((r.level and r.level > 0) and r.level or "??") .. " " .. (r.race and (r.race .. " ") or "") .. ClassName(r.class)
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
        SetButtonText(pc.kos, r.kos and "|cffff9090Take off KOS|r" or "|cffff4040KOS|r")
        SetButtonText(pc.bounty, r.wanted and "|cffffa000Bounty...|r" or "|cffffa000Put a bounty|r")
        SetButtonText(pc.note, r.note and "Edit note" or "Note")
        -- Seen
        local L = pc.boxes[1].lines
        L:Reset(-6)
        L:Head("Seen", 0.8, 0.64, 0.3)
        local a = r.seenAt
        local by = (type(a) == "table" and type(a.by) == "string" and not ns.IsMe(a.by)) and (" by " .. Who(a.by)) or ""
        L:Line(nil, "|cff9d9282Last|r   " .. ((a and a.t) and (Ago(a.t) .. " ago" .. by) or (r.lastSeen and (Ago(r.lastSeen) .. " ago")) or "never"))
        if a and a.z then
            L:Line(nil, "|cff9d9282Where|r   " .. ns.ShortPlace(a.z) .. ((a.x and a.y) and ("  |cffffd100" .. ("%.1f, %.1f"):format(a.x * 100, a.y * 100) .. "|r") or ""))
        end
        L:Line(nil, "|cff9d9282First|r   " .. (r.firstSeen and (Ago(r.firstSeen) .. " ago") or "?") .. "     |cff9d9282Times|r  " .. (r.seen or 0))
        if type(r.where) == "table" and #r.where > 0 then
            local list, had = {}, {}
            for _, wh in ipairs(r.where) do
                local z = ns.ShortPlace(wh.z)
                if not had[z] then had[z] = true; list[#list + 1] = z .. " |cff9d9282" .. Ago(wh.t) .. "|r" end
                if #list >= 2 then break end   -- (the box is narrow: the usual places are under it)
            end
            L:Line(nil, "|cff9d9282Lately|r   " .. table.concat(list, " · "))
        end
        local usual = ns.UsualPlaces and ns.UsualPlaces(key, 3) or {}
        if #usual > 0 then
            L:Head("Usual places", 0.8, 0.64, 0.3)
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
        L:Head("Fights", 0.8, 0.64, 0.3)
        L:Line(nil, "|cffff5a5aKilled you and yours " .. killedUs .. "×|r  |cff9d9282(you " .. killedMe .. "×)|r")
        L:Line(nil, "|cff5fdc5fYou and yours killed them " .. weKilled .. "×|r  |cff9d9282(you " .. iKilled .. "×)|r")
        local function Top(map, title, cr2, cg2, cb2)
            L:Head(title, cr2, cg2, cb2)
            local list = {}
            for n, c in pairs(map) do list[#list + 1] = { n, c } end
            table.sort(list, function(x, y) if x[2] ~= y[2] then return x[2] > y[2] end return x[1] < y[1] end)
            if #list == 0 then L:Line(nil, "|cff808080nobody|r") end
            for i = 1, math.min(2, #list) do L:Line(RelIconOf(list[i][1]), (Who(list[i][1])), "×" .. list[i][2]) end
            if #list > 2 then L.pool[L.n].right:SetText("×" .. list[2][2] .. "  |cff9d9282+" .. (#list - 2) .. "|r") end
        end
        Top(hisVictims, "Who they killed", 1, 0.35, 0.35)
        Top(hisKillers, "Who killed them", 0.37, 0.86, 0.37)
        if (r.kbs or 0) > 0 then L:Line(nil, "|cffffd100Your killing blows on them: " .. r.kbs .. "|r") end
        -- Bounty & latest
        L = pc.boxes[3].lines
        L:Reset(-6)
        L:Head("Bounty", 1, 0.63, 0)
        if w then
            L:Line(COIN, "|cffffa000" .. (ns.WantedReward(w) or "?") .. (st.limit > 1 and " a kill" or "") .. "|r", st.kills .. "/" .. st.limit .. " kills")
            L:Line(nil, "|cff9d9282Posted by|r " .. (w.by and (Who(w.by)) or "?") .. (w.t and ("  |cff9d9282" .. Ago(w.t) .. " ago|r") or ""))
            local shown = 0
            for _, e in ipairs(ev) do
                if e.kind == "bounty" and shown < 2 then
                    shown = shown + 1
                    L:Line(RelIconOf(e.who[1]), (Who(e.who[1])) .. (e.z and ("  |cff9d9282" .. ns.ShortPlace(e.z) .. "|r") or ""),
                        e.paid and "|cff5fdc5fpaid|r" or "|cffffa000owed|r")
                end
            end
        else
            L:Line(nil, "|cff808080No bounty on them.|r")
        end
        L:Head("Latest fights", 0.8, 0.64, 0.3)
        local shown = 0
        for _, e in ipairs(ev) do
            if e.kind ~= "bounty" and shown < 3 then
                shown = shown + 1
                local who = {}
                for i, n in ipairs(e.who) do if i <= 2 then who[#who + 1] = (Who(n)) end end
                local text = e.kind == "kill" and (table.concat(who, ", ") .. " killed them") or ("they killed " .. (who[1] or "?"))
                L:Line(e.kind == "kill" and SWORDS or BONE, text .. (e.z and ("  |cff9d9282" .. ns.ShortPlace(e.z) .. "|r") or ""), "|cff9d9282" .. Ago(e.t) .. "|r")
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
                    L:Head(day == today and "Today" or day == yesterday and "Yesterday" or (math.floor((now - e.t) / 86400) .. " days ago"), 0.62, 0.57, 0.51)
                end
                local who = {}
                for i, nm in ipairs(e.who) do if i <= 3 then who[#who + 1] = (Who(nm)) end end
                local text, icon
                if e.kind == "kill" then text, icon = table.concat(who, ", ") .. " killed them" .. (e.kos and " |cffff3030KOS|r" or ""), e.kos and SKULL or SWORDS
                elseif e.kind == "death" then text, icon = "they killed " .. (who[1] or "?"), BONE
                else text, icon = (who[1] or "?") .. " claimed |cffffa000" .. ns.GoldText(e.copper) .. "|r on them" .. (e.paid and "  |cff5fdc5fpaid|r" or "  |cffffa000owed|r"), COIN end
                L:Line(icon, text .. (e.z and ("  |cff9d9282· " .. ns.ShortPlace(e.z) .. "|r") or ""), "|cff9d9282" .. date("%H:%M", e.t) .. "|r")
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
            t:SetSize(tw, 40)
            t:SetPoint("TOPLEFT", me, "TOPLEFT", (i - 1) * (tw + 8), -52)
            t.icon = t:CreateTexture(nil, "ARTWORK")
            t.icon:SetSize(24, 24)
            t.icon:SetPoint("LEFT", t, "LEFT", 8, 0)
            t.icon:SetTexture(spec[1][1])
            if spec[1][2] then t.icon:SetTexCoord(spec[1][2], spec[1][3], spec[1][4], spec[1][5]) else t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
            t.value = t:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 8, 2)
            t.value:SetPoint("RIGHT", t, "RIGHT", -4, 0)
            t.value:SetJustifyH("LEFT")
            t.value:SetWordWrap(false)
            t.label = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            t.label:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 8, -1)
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
        h.title:SetTextColor(0.8, 0.64, 0.3)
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
            return (e.kb and "|cffffd100Killing blow|r on " or "You killed ") .. who
                .. (#with > 0 and (" |cff9d9282with|r " .. table.concat(with, ", ")) or ""), e.kb and KB or SWORDS
        elseif k == "death" then return "Killed by " .. who, BONE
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
        me.name:SetText((nm or "You") .. "  |cff9d9282(you)|r")
        me.name:SetTextColor(cr, cg, cb)
        local race = UnitRace and UnitRace("player")
        local guild = GetGuildInfo and GetGuildInfo("player")
        local rank
        local kbd = ns.Killboard and ns.Killboard()
        for i, p in ipairs(kbd and kbd.people or {}) do if p.me then rank = i end end
        me.line:SetText((UnitLevel("player") or "") .. " " .. (race and (race .. " ") or "") .. ClassName(class)
            .. (type(guild) == "string" and ("  ·  |cff40ff40<" .. guild .. ">|r") or "")
            .. (rank and ("  ·  |cffffd100#" .. rank .. " on the Killboard|r") or ""))
        local oweN, oweC = 0, 0
        for _, o in ipairs(s.owe or {}) do oweN, oweC = oweN + 1, oweC + o.copper end
        me.owe:SetText(oweN > 0 and ("|cffffa000You owe " .. ns.GoldText(oweC) .. " – pay at a mailbox|r") or "")
        local T = me.tiles
        for i, k in ipairs({ "swords", "kb", "bone", "skull", "coin", "coin" }) do ns.SetIC(T[i].icon, ns.IC[k]) end
        T[1].value:SetText(s.kills or 0)
        T[2].value:SetText("|cffffd100" .. (s.kbs or 0) .. "|r")
        T[3].value:SetText(s.deaths or 0)
        T[4].value:SetText("|cffff3030" .. (s.kosKills or 0) .. "|r")
        T[5].value:SetText("|cffffa000" .. (s.won or 0) .. "|r" .. ((s.wonCopper or 0) > 0 and (" |cffffa000· " .. ns.GoldText(s.wonCopper) .. "|r") or ""))
        T[6].value:SetText((s.posted or 0) .. ((s.postedCopper or 0) > 0 and (" · " .. ns.GoldText(s.postedCopper)) or ""))
        -- your fights
        local L = me.boxes[1].lines
        L:Reset(-6)
        L:Head("Your fights", 0.8, 0.64, 0.3)
        L:Line(nil, "|cff5fdc5fKills " .. (s.kills or 0) .. "|r      |cffff5a5aDeaths " .. (s.deaths or 0) .. "|r", nil, nil, 18)
        L:Line(nil, "|cff9d9282Kills per death|r  " .. ((s.deaths or 0) > 0 and ("%.1f"):format(s.kills / s.deaths) or tostring(s.kills or 0))
            .. "     |cff9d9282Killing blows|r  |cffffd100" .. (s.kbs or 0) .. "|r")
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
        L:Line(nil, "|cff9d9282Won|r  |cffffa000" .. (s.won or 0) .. " · " .. ns.GoldText(s.wonCopper or 0) .. "|r      |cff9d9282Posted|r  "
            .. (s.posted or 0) .. " · " .. ns.GoldText(s.postedCopper or 0))
        L:Head("You owe", 1, 0.63, 0)
        if #(s.owe or {}) == 0 then L:Line(nil, "|cff808080nothing|r") end
        for i = 1, math.min(2, #(s.owe or {})) do
            local o = s.owe[i]
            L:Line(function(tex) ns.RelIcon(tex, ns.RelOf(o.who)); tex:SetSize(14, 14) end, Who(o.who) .. "  |cff9d9282· " .. ns.EnemyText(o.key) .. "|r",
                "|cffffa000" .. ns.GoldText(o.copper) .. "|r", o.key)
        end
        if #(s.owe or {}) > 2 then L:Line(nil, "|cff9d9282+" .. (#s.owe - 2) .. " more|r") end
        L:Head("Owed to you", 1, 0.63, 0)
        if #(s.owed or {}) == 0 then L:Line(nil, "|cff808080nothing|r") end
        for i = 1, math.min(2, #(s.owed or {})) do
            local o = s.owed[i]
            L:Line(function(tex) ns.RelIcon(tex, ns.RelOf(o.who)); tex:SetSize(14, 14) end, Who(o.who) .. "  |cff9d9282· " .. ns.EnemyText(o.key) .. "|r",
                "|cffffa000" .. ns.GoldText(o.copper) .. "|r", o.key)
        end
        -- your lists & warnings
        L = me.boxes[3].lines
        L:Reset(-6)
        L:Head("Your lists & warnings", 0.8, 0.64, 0.3)
        L:Line(nil, "|cff9d9282KOS you added|r", (s.kosAdded or 0) .. " players · " .. (s.kosGuilds or 0) .. " guilds")
        L:Line(nil, "|cff9d9282Notes written|r", tostring(s.notes or 0))
        L:Line(nil, "|cff9d9282Avoid|r", tostring(s.avoid or 0))
        L:Line(nil, "|cff9d9282Enemies met|r", (s.met or 0) .. " · " .. (s.guilds or 0) .. " guilds")
        L:Head("Cards this week", 0.8, 0.64, 0.3)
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
                        L:Head(day == today and "Today" or day == yesterday and "Yesterday" or (math.floor((now - (e.t or now)) / 86400) .. " days ago"), 0.62, 0.57, 0.51)
                    end
                    local text, icon = EventLine(e)
                    local where = e.z and ns.ShortPlace(e.z) or nil
                    if where and e.at then where = where .. " " .. e.at end
                    L:Line(icon, text .. (where and ("  |cff9d9282· " .. where .. "|r") or ""), "|cff9d9282" .. date("%H:%M", e.t or now) .. "|r", e.key)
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
    local TABARD, NOTE, SWORDS, PASS = ns.IC.tabard, ns.IC.note, ns.IC.swords, ns.IC.pass
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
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
        player = { { "Player", 34, 200, "LEFT", "name" }, { "Last seen", 246, 142, "LEFT", "lastSeen" },
            { "Fights", 394, 84, "LEFT", "kills" }, { "Marks", 484, 96, "LEFT", nil } },
        notes = { { "Player", 34, 180, "LEFT", "name" }, { "Note", 220, 250, "LEFT", "note" }, { "Last seen", 476, 104, "LEFT", "lastSeen" } },
        avoid = { { "Player", 34, 180, "LEFT", "name" }, { "Note", 220, 250, "LEFT", "note" }, { "Last seen", 476, 104, "LEFT", "lastSeen" } },
        wanted = { { "Wanted", 34, 196, "LEFT", "name" }, { "Reward", 236, 92, "LEFT", "reward" }, { "Kills", 334, 76, "LEFT", "status" },
            { "Posted by", 416, 74, "LEFT", "by" }, { "Status", 494, 86, "LEFT", nil } },
        guild = { { "Guild", 34, 200, "LEFT", "name" }, { "Players", 240, 70, "LEFT", "players" }, { "KOS", 314, 60, "LEFT", "kosPlayers" },
            { "Fights", 380, 90, "LEFT", "kills" }, { "Last seen", 476, 104, "LEFT", "lastSeen" } },
    }
    -- a guild's quick menu (right-click): KOS it or take it off, show its players
    function ns.GuildMenu(anchor, g)
        local f = history
        local on = ns.db.kosGuilds[g:lower()] ~= nil
        ns.ShowMenu(anchor, "<" .. g .. ">", {
            { on and "Take off the blacklist" or "|cffff4040Blacklist (KOS guild)|r", function() ns.SetGuildKOS(g, not on) end },
            { "Show its players", function()
                f.backTo = { tab = "guilds", search = f.search:GetText() }
                f.tab, f.guildFilter, f.guildName = "all", g:lower(), g
                f.search:SetText("")
                ns.RefreshHistory()
            end },
        })
    end
    local KIND = { all = "player", kos = "player", notes = "notes", avoid = "avoid", wanted = "wanted", guilds = "guild" }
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
            t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 9, 2)
            t.value:SetPoint("RIGHT", t, "RIGHT", -6, 0)
            t.value:SetJustifyH("LEFT")
            t.value:SetWordWrap(false)
            t.label = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            t.label:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 9, -1)
            lp.tiles[i] = t
        end
        -- the headings: click to sort (again: the other way)
        lp.heads = {}
        for i = 1, 5 do
            local h = CreateFrame("Button", nil, lp)
            h:SetHeight(14)
            h.text = h:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h.text:SetAllPoints()
            local hl = h:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 0.82, 0, 0.1)
            h:SetScript("OnClick", function(self)
                if not self.key then return end
                local srt = f.sort[f.SortSet()]
                if srt[1] == self.key then srt[2] = not srt[2] else srt[1], srt[2] = self.key, self.key ~= "name" and self.key ~= "by" end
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
        if Backdrop(card, TOOLTIP_LOOK) then
            card:SetBackdropColor(0.043, 0.051, 0.086, 0.96)
            card:SetBackdropBorderColor(0.55, 0.55, 0.55, 1)
        else
            Flat(card)
        end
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
        r.bg = r:CreateTexture(nil, "BACKGROUND")
        r.bg:SetAllPoints()
        r.sel = {}
        for j, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                                { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
            local line = r:CreateTexture(nil, "BORDER")
            line:SetColorTexture(0.8, 0.64, 0.3, 1)
            line:SetPoint(side[1], r, side[1], 0, 0)
            line:SetPoint(side[2], r, side[2], 0, 0)
            if side[3] then line:SetHeight(1) else line:SetWidth(1) end
            r.sel[j] = line
        end
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.227, 0.18, 0.106, 0.6)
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
        -- a bounty's kills: a little bar
        r.barBg = r:CreateTexture(nil, "ARTWORK")
        r.barBg:SetSize(40, 5)
        r.barBg:SetColorTexture(0.29, 0.23, 0.12, 1)
        r.bar = r:CreateTexture(nil, "OVERLAY")
        r.bar:SetHeight(5)
        r.bar:SetPoint("LEFT", r.barBg, "LEFT", 0, 0)
        r.bar:SetColorTexture(1, 0.63, 0, 1)
        -- its status: a pill
        r.pill = CreateFrame("Frame", nil, r)
        r.pill:SetHeight(16)
        r.pill.bg = r.pill:CreateTexture(nil, "BACKGROUND")
        r.pill.bg:SetAllPoints()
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
    end
    local function Pill(r, text, cr, cg, cb, x)
        if not text then r.pill:Hide() return end
        r.pill.text:SetText(text)
        r.pill.text:SetTextColor(cr, cg, cb)
        r.pill.bg:SetColorTexture(cr * 0.22, cg * 0.22, cb * 0.22, 0.95)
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
        if st.settled then return "Paid", 0.62, 0.57, 0.51 end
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
        card.line:SetText(((r.level and r.level > 0) and r.level or "??") .. " " .. (r.race and (r.race .. " ") or "") .. ClassName(r.class)
            .. (r.guild and ("  ·  |cff40ff40<" .. r.guild .. ">|r") or ""))
        local L = card.lines
        L.w = card:GetWidth() - 20
        if L.w < 50 then L.w = HIST_W - 28 - LIST_W - 26 - 20 end
        L:Reset(-48)
        local badges = {}
        if r.kos then badges[#badges + 1] = "|cffff3030KOS|r  |cff9d9282" .. ns.KOSWho(r, Ago) .. "|r"
        elseif r.guild and select(2, ns.IsKOS(key, nil, r.guild)) == "guild" then badges[#badges + 1] = "|cffff3030KOS|r  |cff9d9282the guild <" .. r.guild .. "> is on KOS|r" end
        local w = ns.Wanted and ns.Wanted(key)
        if w then
            local st = ns.WantedState(w)
            badges[#badges + 1] = "|cffffa000WANTED " .. (ns.WantedReward(w) or "") .. "|r" .. (st.limit > 1 and (" |cff9d9282" .. st.kills .. "/" .. st.limit .. "|r") or "")
        end
        if r.avoid then badges[#badges + 1] = "|cffff9a40Avoid|r" end
        if #badges > 0 then L:Line(nil, table.concat(badges, "   ")) end
        L:Head("Seen", 0.8, 0.64, 0.3)
        local a = r.seenAt
        local by = (type(a) == "table" and type(a.by) == "string" and not ns.IsMe(a.by)) and (" by " .. Who(a.by)) or ""
        L:Line(nil, "|cff9d9282Last|r  " .. ((a and a.t) and (Ago(a.t) .. " ago" .. by) or (r.lastSeen and (Ago(r.lastSeen) .. " ago")) or "never"))
        if a and a.z then
            L:Line(nil, "|cff9d9282Where|r  " .. ns.ShortPlace(a.z) .. ((a.x and a.y) and ("  |cffffd100" .. ("%.1f, %.1f"):format(a.x * 100, a.y * 100) .. "|r") or ""))
        end
        local usual = ns.UsualPlaces and ns.UsualPlaces(key, 2) or {}
        if #usual > 0 then
            local t = {}
            for _, u in ipairs(usual) do t[#t + 1] = ns.ShortPlace(u[1]) .. " " .. u[2] .. "×" end
            L:Line(nil, "|cff9d9282Usually|r  " .. table.concat(t, " · "))
        end
        if not r.avoid then
            L:Head("Fights", 0.8, 0.64, 0.3)
            local ev = ns.EnemyEvents and ns.EnemyEvents(key) or {}
            local us, them, me, mine = 0, 0, 0, 0
            for _, e in ipairs(ev) do
                if e.kind == "death" then us = us + 1; if e.who[1] and ns.IsMe(e.who[1]) then me = me + 1 end
                elseif e.kind == "kill" then them = them + 1; for _, n in ipairs(e.who) do if ns.IsMe(n) then mine = mine + 1 end end end
            end
            if us + them == 0 then us, me = r.deaths or 0, r.deaths or 0; them, mine = r.kills or 0, r.kills or 0 end
            L:Line(nil, "|cffff5a5aKilled you and yours " .. us .. "×|r  |cff9d9282(you " .. me .. "×)|r")
            L:Line(nil, "|cff5fdc5fYou and yours killed them " .. them .. "×|r  |cff9d9282(you " .. mine .. "×)|r")
            if (r.kbs or 0) > 0 then L:Line(nil, "|cffffd100Your killing blows: " .. r.kbs .. "|r") end
        end
        if r.note then L:Gap(4); L:Line(nil, "|cffffff99Note: " .. r.note .. "|r") end
        if r.avoid then
            Buttons(card, { { "|cffffc090Off Avoid|r", 86, function() ns.SetAvoid(key, false) end },
                { r.note and "Edit note" or "Note", 76, function() StaticPopup_Show("WATCHX_NOTE", r.name, nil, key) end },
                { "More...", 70, function() ns.EnemyMenu(card.btns[3], key) end } })
        else
            Buttons(card, { { "Player card", 84, function() ns.ShowPlayerCard(key) end },
                { r.kos and "|cffff9090Off KOS|r" or "|cffff4040KOS|r", 66, function() ns.SetKOS(key, not r.kos); ns.RefreshHistory() end },
                { "|cffffa000Bounty|r", 62, function() if ns.ShowBounty then ns.ShowBounty(key) end end },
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
        card.line:SetText(((r.level and r.level > 0) and r.level or "??") .. " " .. ClassName(r.class) .. (r.guild and ("  ·  |cff40ff40<" .. r.guild .. ">|r") or ""))
        local L = card.lines
        L.w = card:GetWidth() - 20
        if L.w < 50 then L.w = HIST_W - 28 - LIST_W - 26 - 20 end
        L:Reset(-48)
        L:Line(COIN, "|cffffa000" .. (ns.WantedReward(w) or "?") .. (st.limit > 1 and " a kill" or "") .. "|r", st.kills .. "/" .. st.limit .. " kills", nil, 18)
        L:Line(nil, "|cff9d9282Posted by|r " .. (w.by and Who(w.by) or "?") .. (w.t and ("  |cff9d9282· " .. Ago(w.t) .. " ago|r") or ""))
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
                    Who(c.full or c.by) .. "  |cff9d9282· " .. (c.zone and (ns.ShortPlace(c.zone) .. " · ") or "") .. Ago(c.t) .. "|r",
                    c.paid and "|cff5fdc5fpaid|r" or "|cffffa000owed|r")
            end
        end
        local a = r.seenAt
        if a and a.t then
            L:Head("Last seen", 0.8, 0.64, 0.3)
            L:Line(nil, ns.ShortPlace(a.z) .. ((a.x and a.y) and ("  |cffffd100" .. ("%.1f, %.1f"):format(a.x * 100, a.y * 100) .. "|r") or "")
                .. "  |cff9d9282· " .. Ago(a.t) .. " ago|r")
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
        L:Head("Players, last seen first", 0.8, 0.64, 0.3)
        if #members == 0 then L:Line(nil, "|cff808080None met yet.|r") end
        for i = 1, math.min(9, #members) do
            local m = members[i]
            L:Line(function(tex) ClassIcon(tex, m.r.class); tex:SetSize(14, 14) end, ns.EnemyText(m.key, true),
                "|cff9d9282" .. (m.r.lastSeen and Ago(m.r.lastSeen) or "") .. "|r", m.key)
        end
        if #members > 9 then L:Line(nil, "|cff9d9282+" .. (#members - 9) .. " more – Show its players|r") end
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
                r.name:SetText(Show(rec.name or it.key) .. ((it.kos and kind ~= "player") and " |cffff3030KOS|r" or ""))
                r.name:SetTextColor(cr, cg, cb)
                local line = ((rec.level and rec.level > 0) and rec.level or "??") .. " " .. (rec.race or ClassName(rec.class)) .. (rec.guild and (" · " .. rec.guild) or "")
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
                    if kind == "player" then
                        r.cells[1]:SetText(rec.lastSeen and (Ago(rec.lastSeen) .. (rec.zone and ("  |cff9d9282· " .. ns.ShortPlace(rec.zone) .. "|r") or "")) or "|cff808080–|r")
                        r.cells[2]:SetText("|cff5fdc5f" .. ns.IT("swords") .. " " .. (rec.kills or 0) .. "|r  |cffff5a5a" .. ns.IT("bone") .. " " .. (rec.deaths or 0) .. "|r")
                        local wst = rec.wanted and ns.WantedState(rec.wanted)
                        r.cells[3]:SetText((it.kos and "|cffff3030KOS|r " or "") .. ((wst and wst.open) and "|cffffa000WANTED|r " or "")
                            .. (rec.avoid and "|cffff9a40AVOID|r " or "") .. (rec.note and ns.IT("note") or ""))
                        r.cells[4]:SetText("")
                    else   -- notes / avoid: the note up front
                        r.cells[1]:SetText(rec.note and ("|cffffff99" .. rec.note .. "|r") or "|cff808080–|r")
                        r.cells[2]:SetText(rec.lastSeen and Ago(rec.lastSeen) or "|cff808080–|r")
                        r.cells[3]:SetText("")
                        r.cells[4]:SetText("")
                    end
                end
            end
            for _, l in ipairs(r.sel) do l:SetShown(on) end
            if kind == "wanted" and it.group == 1 then r.bg:SetColorTexture(0.23, 0.14, 0.07, 0.95)
            elseif kind == "wanted" and it.group == 2 then r.bg:SetColorTexture(0.18, 0.16, 0.07, 0.95)
            elseif on then r.bg:SetColorTexture(0.227, 0.18, 0.106, 0.95)
            else r.bg:SetColorTexture(0.165, 0.133, 0.098, 0.95) end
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
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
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
    -- a field: lighter stone with a thin dark-gold edge (the sketch's boxes)
    local function Field(fr, r, g, b, a)
        local bg = fr:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(r or 0.133, g or 0.11, b or 0.082, a or 0.95)
        fr.edges = {}
        for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                                { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
            local line = fr:CreateTexture(nil, "BORDER")
            line:SetColorTexture(0.227, 0.184, 0.114, 1)
            line:SetPoint(side[1], fr, side[1], 0, 0)
            line:SetPoint(side[2], fr, side[2], 0, 0)
            if side[3] then line:SetHeight(1) else line:SetWidth(1) end
            fr.edges[i] = line
        end
        fr.bg = bg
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
        if p.move == "new" then return "|cffffd100new|r" end
        if type(p.move) == "number" and p.move > 0 then return T_UP .. "|cff5fdc5f" .. p.move .. "|r" end
        if type(p.move) == "number" and p.move < 0 then return T_DOWN .. "|cffff5a5a" .. (-p.move) .. "|r" end
        return nil
    end
    function ns.RankWeek(p)
        if (p.weekKos or 0) > 0 then return "|cff5fdc5f+" .. p.weekKos .. " KOS this week|r" end
        if (p.weekKills or 0) + (p.weekBounties or 0) > 0 then
            return "|cff9d9282+" .. ((p.weekKills or 0) + (p.weekBounties or 0)) .. " this week|r"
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
                local hl = b:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints()
                hl:SetColorTexture(1, 0.82, 0, 0.08)
                b.hl = hl
                b:SetScript("OnClick", function(self) if self.key and ns.ShowPlayerCard then ns.ShowPlayerCard(self.key) end end)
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
            l.text:SetFontObject("GameFontNormalSmall")
            l.text:SetText(text:upper())
            l.text:SetTextColor(r or 0.8, g or 0.64, b or 0.3)
            l.right:SetText("")
            l.key = nil
            l:EnableMouse(false)
            l.hl:Hide()
            return l
        end
        function L:Line(spec, text, right, key, h)
            local l = self:Get(h or 16)
            l.text:SetFontObject("GameFontHighlightSmall")
            l.text:SetTextColor(1, 1, 1)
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
            l.key = key
            l:EnableMouse(key ~= nil)
            l.hl:SetShown(key ~= nil)
            return l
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
            t.value:SetPoint("TOPLEFT", t.icon, "TOPRIGHT", 9, 2)
            t.value:SetPoint("RIGHT", t, "RIGHT", -6, 0)
            t.value:SetJustifyH("LEFT")
            t.value:SetWordWrap(false)
            t.label = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            t.label:SetPoint("BOTTOMLEFT", t.icon, "BOTTOMRIGHT", 9, -1)
            t.label:SetText(spec[2]:upper())
            kb.tiles[i] = t
        end
        -- the board's headings
        local COLS = { { "#", 0, 26, "CENTER" }, { "Who", 62, 160, "LEFT" }, { "KOS kills", 226, 66, "CENTER" },
            { "Bounties", 294, 60, "CENTER" }, { "Gold", 356, 58, "RIGHT" }, { "Killed", 420, 52, "CENTER" },
            { "Top KOS target", 480, 120, "LEFT" } }
        kb.cols = COLS
        for _, c in ipairs(COLS) do
            local h = kb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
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
        if Backdrop(kb.card, TOOLTIP_LOOK) then
            kb.card:SetBackdropColor(0.043, 0.051, 0.086, 0.96)
            kb.card:SetBackdropBorderColor(0.55, 0.55, 0.55, 1)
        else
            Flat(kb.card)
        end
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
        local bg = r:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.165, 0.133, 0.098, 0.95)
        r.bg = bg
        r.sel = {}
        for j, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                                { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
            local line = r:CreateTexture(nil, "BORDER")
            line:SetColorTexture(0.8, 0.64, 0.3, 1)
            line:SetPoint(side[1], r, side[1], 0, 0)
            line:SetPoint(side[2], r, side[2], 0, 0)
            if side[3] then line:SetHeight(1) else line:SetWidth(1) end
            r.sel[j] = line
        end
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(0.227, 0.18, 0.106, 0.6)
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
            L:Line(nil, text, mv and (mv .. " |cff9d9282since last week|r") or nil)
        end
        if p.me and p.kbs > 0 then
            L:Line(CROWN, "|cffffd100Your killing blows: " .. p.kbs .. "|r  |cff808080(only you see this)|r")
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
        L:Line(nil, "|cff9d9282All kills on enemy players: " .. p.kills .. " · killed " .. p.kosDeaths .. "× by KOS players|r")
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
        for i, p in ipairs(data.people) do
            local r = BoardRow(kb, i)
            local rel = ns.RelOf(p.name, p.me)
            local cr, cg, cb = ns.RelColor(rel)
            r.pkey = N(p.name)
            if (f.kbSel and f.kbSel == r.pkey) or (not f.kbSel and i == 1) then sel = p end
            local on = sel == p
            for _, l in ipairs(r.sel) do l:SetShown(on) end
            r.bg:SetColorTexture(on and 0.227 or 0.165, on and 0.18 or 0.133, on and 0.106 or 0.098, 0.95)
            r.crown:SetShown(i == 1 and (p.kosKills + p.bounties) > 0)
            r.rank:SetText(r.crown:IsShown() and "" or tostring(i))
            if i == 2 then r.rank:SetTextColor(0.82, 0.82, 0.88) elseif i == 3 then r.rank:SetTextColor(0.8, 0.5, 0.2) else r.rank:SetTextColor(0.6, 0.57, 0.51) end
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
            r.cells[6]:SetText("|cff9d9282" .. ns.IT("bone") .. " " .. p.kosDeaths .. "|r")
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
            L:Line(nil, "|cff9d9282THIS WEEK|r    " .. (up and (ns.RankMove(up) .. " " .. Name(up) .. "  ") or "")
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
            local z = e.z and ("  |cff9d9282· " .. ns.ShortPlace(e.z) .. "|r") or ""
            local text, icon
            if e.kind == "bounty" then
                text, icon = who .. " claimed the bounty on " .. ns.EnemyText(e.key) .. "  |cffffa000" .. ns.GoldText(e.copper) .. "|r" .. z, COIN
            elseif e.kind == "kos" then
                text, icon = who .. " killed " .. ns.EnemyText(e.key) .. " |cffff3030KOS|r" .. z, SKULL
            else
                text, icon = ns.EnemyText(e.key, true) .. " killed " .. who .. z, BONE
            end
            L:Line(icon, text, "|cff9d9282" .. Ago(e.t) .. "|r", e.key, 18)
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
    local ww = ns.Wanted and ns.Wanted(key) or (rec and rec.wanted and ns.db.wantedOn ~= false and rec.wanted)
    if not rec and not kos and not role and not ww and not avoid then return end
    if ww then tip:AddLine("WatchX: " .. ns.WantedLine(ww), 1, 1, 1, true) end
    if avoid then tip:AddLine(ns.AvoidLine(avoidRec), 1, 0.5, 0.25, true) end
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
        if rec.note and not avoid then tip:AddLine("Note: " .. rec.note, 1, 1, 0.6, true) end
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
-- The Spy-like list is its own thing: its own page under WatchX.
-- tab: "enemies" (the list), "plates", "kos" (KOS and bounties) or "avoid"
function ns.OpenNearbySettings(tab) ns.OpenWindow(tab or "enemies") end

function ns.BuildNearbySettings()
    -- Four pages (PvP in the settings window): the Enemies list, nameplates, KOS & bounties, the avoid list. Each one
    -- scrolls; its groups sit in boxes. The helpers below add to the current page "o" at "y".
    local L, W = 26, 590      -- left edge, width (inside the boxes)
    local CTRL = L + 210      -- where the controls of a value row start (a sound, a number)
    local o, y, card
    local checks, P = {}, {}
    local function closeCard()
        if card then card:Close(y); card = nil; y = y - 10 end
    end
    local function NewSub(key, globalName, titleText, subText)
        closeCard()
        if o then o:SetHeight(-y + 30) end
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
        page:SetScript("OnShow", function() ns.RefreshPvPOptions() end)
        ns.AddTab(key, page)
        return page
    end
    local function heading(text)
        closeCard()
        card = ns.Card(o, 12, y, W + 28, text)
        y = y - 30
    end
    local function check(label, hint, get, set)
        local cb, name, rowH = ns.SwitchRow(o, L - 4, y + 2, label, hint)
        cb.get = get
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            self:SetChecked(get())
            ns.RefreshUI()
        end)
        checks[#checks + 1] = cb
        y = y - rowH
    end
    -- a row with a name and a value to step: Name ....... [-] 10 [+]  hint
    local function stepper(label, hint, get, step)
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 24, y - 4)
        lab:SetText(label)
        local val = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        local minus = FlatButton(o, "-", 24, 20, function() step(-1); val:SetText(get()) end)
        minus:SetPoint("TOPLEFT", o, "TOPLEFT", CTRL, y - 1)
        val:SetPoint("LEFT", minus, "RIGHT", 2, 0)
        val:SetWidth(34)
        local plus = FlatButton(o, "+", 24, 20, function() step(1); val:SetText(get()) end)
        plus:SetPoint("LEFT", val, "RIGHT", 2, 0)
        if hint then
            local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", plus, "RIGHT", 10, 0)
            h:SetText(hint)
        end
        y = y - 27
        return function() val:SetText(get()) end
    end
    local function addRow(label, hint, onAdd, targetText, onTarget)
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 2, y - 4)
        lab:SetText(label)
        local eb = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
        eb:SetSize(220, 20)
        eb:SetPoint("TOPLEFT", o, "TOPLEFT", L + 118, y)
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
        local add = Button(o, "Add", 60, 22, go)
        add:SetPoint("LEFT", eb, "RIGHT", 8, 0)
        local tb = Button(o, targetText, 140, 22, onTarget)
        tb:SetPoint("LEFT", add, "RIGHT", 6, 0)
        y = y - 30
    end
    local function note(text, x)
        local fs = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        fs:SetPoint("TOPLEFT", o, "TOPLEFT", x or (L + 2), y - 2)
        fs:SetWidth(W - 150)
        fs:SetJustifyH("LEFT")
        fs:SetText(text)
        return fs
    end

    -- ===== Enemies list
    NewSub("enemies", "WatchXNearbyOptions", "Enemies list", "the enemy players around you, and the warnings")
    heading("THE LIST")
    check("Show the Enemies list", "the enemy players around you",
        function() return db().nearby end, function(v) ns.SetNearby(v) end)
    check("Attach under the mini bar", "they move and grow together",
        function() return db().nearbyAttach ~= false end, function(v) db().nearbyAttach = v; ns.AttachNearby() end)
    check("Show the list when it's empty", "off: it only shows when enemies are around",
        function() return db().nearbyShowEmpty == true end, function(v) db().nearbyShowEmpty = v end)
    check("Ping and fps in the list's title", "green / yellow / red",
        function() return db().nearbyStats ~= false end, function(v) db().nearbyStats = v end)
    check("WatchX's own icons", "in the Enemies window: KOS, bounties, kills … – off: the game's",
        function() return db().gameIcons ~= true end, function(v)
            db().gameIcons = (not v) or nil
            ns.UseIcons()
            if ns.RefreshHistory then ns.RefreshHistory() end
        end)
    P.max = stepper("Max players shown", "3 – 20 · the newest first", function() return ns.NearbyMax() end, function(d)
        db().nearbyMax = math.max(3, math.min(ns.NB_ROWS, ns.NearbyMax() + d)); ns.RefreshUI()
    end)
    P.keep = stepper("Keep players for", "minutes after last seen", function() return ns.NearbyKeepMin() end, function(d)
        db().nearbyKeep = math.max(1, math.min(30, ns.NearbyKeepMin() + d)); ns.RefreshUI()
    end)
    y = y - 4
    local ex = Button(o, "Show example", 130, 24, function() HideBlizzardMenus(); ns.NearbyTest() end)
    ex:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
    local clr = Button(o, "Clear list", 110, 24, function() wipe(ns.nearby); ns.RefreshUI() end)
    clr:SetPoint("LEFT", ex, "RIGHT", 8, 0)
    local hist = Button(o, "History...", 110, 24, function() HideBlizzardMenus(); ns.ShowHistory() end)
    hist:SetPoint("LEFT", clr, "RIGHT", 8, 0)
    y = y - 34

    heading("WHERE")
    check("Hide in dungeons", "off: faded",
        function() return db().nearbyHideDungeon == true end, function(v) db().nearbyHideDungeon = v end)
    check("Hide in raids", "off: faded",
        function() return db().nearbyHideRaid == true end, function(v) db().nearbyHideRaid = v end)
    check("Hide in battlegrounds", "and arenas · off: the list works there",
        function() return db().nearbyNoBG ~= false end, function(v) db().nearbyNoBG = v end)

    heading("WARNINGS")
    check("Stealth warning", "a card mid-screen when a player goes into stealth · /wx cards: a test",
        function() return db().stealthWarn ~= false end, function(v) db().stealthWarn = v end)
    check("KOS alert", "a red card + sound when a KOS player shows up",
        function() return db().kosAlert ~= false end, function(v) db().kosAlert = v end)
    check("New enemy card", "for every new enemy (Stealth and KOS always show)",
        function() return db().newEnemyCard == true end, function(v) db().newEnemyCard = v end)
    check("Warnings on top of the list", "off: top of the screen (Unlock to move)",
        function() return db().warnDock == true end, function(v) db().warnDock = v end)

    -- a sound for a kind: Name ....... [ Raid warning v ] [>]  (click: the list to pick from; > plays it)
    P.soundBtns, P.combatSnd = {}, {}
    ns.soundBtns = P.soundBtns   -- (for the tests: the Sounds box's)
    local function soundRow(kind, label, hint, list)
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 24, y - 4)
        lab:SetText(label)
        local b = FlatButton(o, "", 150, 20)
        b:SetPoint("TOPLEFT", o, "TOPLEFT", CTRL, y - 1)
        function b.Paint()
            local cur = ns.SoundChoice(kind)
            SetButtonText(b, (cur == "off" and "|cff808080Off|r" or ns.SoundLabel(cur)) .. "  |cff999999v|r")
        end
        b:SetScript("OnClick", function(self) ns.ToggleSoundMenu(self, kind, b.Paint) end)
        local play = FlatButton(o, ">", 24, 20, function() ns.TrySound(ns.SoundChoice(kind)) end)
        play:SetPoint("LEFT", b, "RIGHT", 4, 0)
        play:SetScript("OnEnter", function(self) Tip(self, "Play it", label) end)
        play:SetScript("OnLeave", GameTooltip_Hide)
        if hint then
            local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", play, "RIGHT", 10, 0)
            h:SetText(hint)
        end
        b.Paint()
        list = list or P.soundBtns
        list[#list + 1] = b
        y = y - 27
        return b
    end

    heading("COMBAT")
    check("+Combat / -Combat on screen", "red when a fight starts, green when it's over",
        function() return db().combatText == true end, function(v) db().combatText = v end)
    soundRow("combatStart", "Sound: +Combat", nil, P.combatSnd)
    soundRow("combatEnd", "Sound: -Combat", nil, P.combatSnd)
    do
        local t1 = Button(o, "Test", 70, 22, function() ns.ShowCombatText(true); C_Timer.After(2, function() ns.ShowCombatText(false) end) end)
        t1:SetPoint("TOPLEFT", o, "TOPLEFT", L + 24, y - 2)
        local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("LEFT", t1, "RIGHT", 10, 0)
        h:SetText("Unlock bars (top) to move it · wheel: size")
        y = y - 32
    end

    heading("SOUNDS")
    check("Sounds", "off: no sound for any of these",
        function() return db().stealthSound ~= false end, function(v) db().stealthSound = v end)
    for _, k in ipairs(ns.SOUND_KINDS) do soundRow(k.kind, k.label, k.hint) end

    heading("TELL YOUR GROUP")
    -- two columns: what your party / raid hears, and what your guild hears
    do
        local COLP, COLG, COLF = L + 330, L + 430, L + 530
        local function colHead(text, x)
            local h = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            h:SetPoint("TOP", o, "TOPLEFT", x + 9, y)
            h:SetText(text)
        end
        colHead("Party / raid", COLP)
        colHead("Guild", COLG)
        colHead("Friends", COLF)
        y = y - 20
        local function box(x, get, set)
            local cb = ns.CheckBox(o)
            cb:SetSize(26, 26)
            cb:SetPoint("TOPLEFT", o, "TOPLEFT", x - 4, y + 2)
            cb.get = get
            cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false); self:SetChecked(get()); ns.RefreshUI() end)
            checks[#checks + 1] = cb
        end
        local function row(label, hint, pkey, gkey, on, own, fkey)
            local name = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            name:SetPoint("TOPLEFT", o, "TOPLEFT", L + 4, y - 3)
            name:SetText(label .. (hint and ("  |cff808080" .. hint .. "|r") or ""))
            box(COLP, function() return ns.ShareWants(pkey, false, on) end, function(v) db()[pkey] = v end)
            box(COLG, function() return own and db()[gkey] == true or (not own and ns.ShareWants(pkey, gkey, on)) end,
                function(v) db()[gkey] = v end)
            box(COLF, function() return own and db()[fkey] == true or (not own and ns.ShareWants(pkey, fkey, on)) end,
                function(v) db()[fkey] = v end)
            y = y - 27
        end
        row("|cffffd100Tell them|r", "a line when you spot one of these", "shareParty", "shareGuild", false, true, "shareFriends")
        row("Stealth", nil, "shareStealth", "shareGuildStealth", true, nil, "shareFriendsStealth")
        row("Kill on sight", nil, "shareKOS", "shareGuildKOS", true, nil, "shareFriendsKOS")
        row("WANTED", "with the reward", "shareWanted", "shareGuildWanted", true, nil, "shareFriendsWanted")
        row("Every new enemy", "at most one line every 10 s", "shareAll", "shareGuildAll", false, nil, "shareFriendsAll")
        -- the friends: names, a whisper each (any you know are offline are skipped)
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 4, y - 6)
        lab:SetText("Friends to whisper")
        local eb = CreateFrame("EditBox", "WatchXShareFriends", o, "InputBoxTemplate")
        eb:SetSize(330, 20)
        eb:SetPoint("TOPLEFT", o, "TOPLEFT", L + 140, y - 2)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(240)
        local function show() eb:SetText(table.concat(type(db().shareFriendNames) == "table" and db().shareFriendNames or {}, ", ")) end
        local function save() ns.SetShareFriends(eb:GetText()); show() end
        eb:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
        eb:SetScript("OnEditFocusLost", save)
        eb:SetScript("OnEscapePressed", function(self) show(); self:ClearFocus() end)
        eb:SetScript("OnShow", show)
        P.friendsBox = eb
        y = y - 26
        note("Names with a comma between (Name-Realm for another realm). Friends you know are offline are skipped.")
        y = y - 22
    end
    note("Right-click a row in the list to announce one player by hand: say, party, raid, guild or your friends.")
    y = y - 18
    note("Every line says where you are (zone and coordinates); the Enemies window remembers where you last saw each player.")
    y = y - 34

    heading("HOW IT WORKS")
    local help = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    help:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
    help:SetWidth(W)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "|cffaaaaaa•|r  Every enemy player your nameplates, target or mouseover show is listed, newest first.",
        "|cffaaaaaa•|r  Bright row = near now (last 30 seconds). Dim row = seen in the last few minutes.",
        "|cffaaaaaa•|r  |cffffd100Click a row|r to target that player.  |cffff5050> you|r = has you targeted.",
        "|cffaaaaaa•|r  |cff40ff60+|r before a name = proven healer (see Nameplates).",
        "|cffaaaaaa•|r  |cffd8a0ffSTEALTH|r = went into Stealth, Vanish, Prowl or Shadowmeld – and the warning pops up.",
        "|cffaaaaaa•|r  Needs |cffffd100enemy nameplates|r (key V). In dungeons and raids it's faded (or hidden, if ticked).",
        "|cffaaaaaa•|r  |cffffd100Right-click a row|r: KOS, avoid, KOS the guild, announce them, a note.",
        "|cffaaaaaa•|r  |cffffd100History|r: everyone you've seen, with kills, deaths, last seen and notes.",
        "|cffaaaaaa•|r  Nothing goes to your phone – that's the WatchX page (Any enemy player).",
        "|cff808080/wx enemies on · off · test|r",
    }, "\n"))
    y = y - (help:GetStringHeight() or 200) - 12

    -- ===== Nameplates
    NewSub("plates", "WatchXPlateOptions", "Nameplates", "icons over players' heads – works without the list")
    heading("NAMEPLATE ICONS")
    check("Class icon over enemy players", "on their nameplates",
        function() return db().plateIcons == true end, function(v) db().plateIcons = v; ns.UpdatePlates() end)
    check("Class icon over friendly players", "needs friendly nameplates (Shift+V)",
        function() return db().plateFriendly == true end, function(v) db().plateFriendly = v; ns.UpdatePlates() end)
    check("Healer mark", "a green + on proven healers, on nameplates and in the list",
        function() return db().plateHealer ~= false end, function(v) db().plateHealer = v; ns.UpdatePlates() end)
    check("KOS mark", "a red ring and a skull on KOS players and guilds",
        function() return db().plateKOS ~= false end, function(v) db().plateKOS = v; ns.UpdatePlates() end)
    check("Potions they drink", "Free Action, Invulnerability, Swiftness … right of the icon, while it lasts",
        function() return db().platePotions ~= false end, function(v) db().platePotions = v; ns.UpdatePlates() end)
    check("Combo points", "rogues and druids: pips under your target's nameplate (players and mobs)",
        function() return db().plateCombo ~= false end, function(v) db().plateCombo = v; if ns.UpdateCombo then ns.UpdateCombo() end end)
    check("Warriors' stance", "Battle, Defensive or Berserker – left of the icon, and in the list",
        function() return db().plateStance ~= false end, function(v) db().plateStance = v; ns.UpdatePlates() end)
    check("Cooldowns they use", "Blind, Vanish, Ice Block, trinket … over the icon until they're back",
        function() return db().plateCooldowns ~= false end, function(v) db().plateCooldowns = v; ns.UpdatePlates() end)
    check("Class icon at the side", "left of the health bar – the row over the plate is then for the stance, potions and cooldowns",
        function() return db().plateClassSide ~= false end, function(v) db().plateClassSide = v; ns.UpdatePlates() end)
    P.size = stepper("Icon size", "12 – 40 · normal 22", function() return ns.PlateSize() end, function(d)
        db().plateSize = math.max(12, math.min(40, ns.PlateSize() + d * 2)); ns.UpdatePlates()
    end)
    stepper("Up / down", "+ higher · normal 8", function() return (select(2, ns.PlateOffset())) end, function(d)
        db().plateY = math.max(-60, math.min(100, (select(2, ns.PlateOffset())) + d * 2)); ns.UpdatePlates()
    end)
    stepper("Left / right", "+ to the right · normal 0", function() return (ns.PlateOffset()) end, function(d)
        db().plateX = math.max(-80, math.min(80, (ns.PlateOffset()) + d * 2)); ns.UpdatePlates()
    end)
    heading("HEALERS")
    note("Friendly players: their talents (inspected). Enemies: a healing-talent spell like Riptide or Wild Growth.")
    y = y - 22
    heading("POTIONS & STANCES")
    note("Seen when they drink or switch: the potion is a spell they cast. A stance also shows from an ability only it "
        .. "allows (Overpower, Shield Wall, Whirlwind …), and out of combat from the warrior's stance buff.")
    y = y - 34
    local potionList   -- (the list itself: last on the page, it grows when you add one)
    do   -- your own potions
        local function fill() if potionList then potionList:SetText("|cffaaaaaaWatched:|r " .. ns.PotionListText()) end end
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 4, y - 6)
        lab:SetText("Your own potion")
        local eb = CreateFrame("EditBox", "WatchXPotionAdd", o, "InputBoxTemplate")
        eb:SetSize(220, 20)
        eb:SetPoint("TOPLEFT", o, "TOPLEFT", L + 140, y - 2)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(60)
        local function act(fn)
            local t = ns.Trim(eb:GetText())
            if t ~= "" and fn(t) ~= false then eb:SetText("") end
            eb:ClearFocus()
        end
        eb:SetScript("OnEnterPressed", function() act(ns.AddCustomPotion) end)
        eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
        local add = Button(o, "Add", 60, 22, function() act(ns.AddCustomPotion) end)
        add:SetPoint("LEFT", eb, "RIGHT", 8, 0)
        local rem = Button(o, "Remove", 70, 22, function() act(ns.RemoveCustomPotion) end)
        rem:SetPoint("LEFT", add, "RIGHT", 6, 0)
        P.potionAdd = eb
        y = y - 26
        note("Its name and how long it lasts, e.g. |cffffd100Elixir of Giants: 60|r (or a spell ID). Only what they "
            .. "drink in sight counts – the game shows it as a spell then.")
        y = y - 34
        ns.RefreshPotionList = function()
            fill()
            ns.UpdatePlates()
            if P.potionBox and P.potionBox:IsShown() then P.potionBox:GetScript("OnShow")(P.potionBox) end
        end
    end
    do   -- which potions first (nearest the class icon), and how many on one plate
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 4, y - 6)
        lab:SetText("Shown first")
        local eb = CreateFrame("EditBox", "WatchXPotionOrder", o, "InputBoxTemplate")
        eb:SetSize(330, 20)
        eb:SetPoint("TOPLEFT", o, "TOPLEFT", L + 140, y - 2)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(240)
        local function show() eb:SetText(table.concat(type(db().potionOrder) == "table" and db().potionOrder or {}, ", ")) end
        local function save() ns.SetPotionOrder(eb:GetText()); show() end
        eb:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
        eb:SetScript("OnEditFocusLost", save)
        eb:SetScript("OnEscapePressed", function(self) show(); self:ClearFocus() end)
        eb:SetScript("OnShow", show)
        P.potionBox = eb
        y = y - 26
        note("Potions with a comma between, the most important first – it sits nearest the class icon. "
            .. "The rest come after, the one over soonest first.")
        y = y - 34
        local lab2 = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab2:SetPoint("TOPLEFT", o, "TOPLEFT", L + 4, y - 6)
        lab2:SetText("Glow on")
        local gb = CreateFrame("EditBox", "WatchXPotionGlow", o, "InputBoxTemplate")
        gb:SetSize(330, 20)
        gb:SetPoint("TOPLEFT", o, "TOPLEFT", L + 140, y - 2)
        gb:SetAutoFocus(false)
        gb:SetMaxLetters(240)
        local function showG() gb:SetText(table.concat(type(db().potionGlow) == "table" and db().potionGlow or {}, ", ")) end
        local function saveG() ns.SetPotionGlow(gb:GetText()); showG() end
        gb:SetScript("OnEnterPressed", function(self) saveG(); self:ClearFocus() end)
        gb:SetScript("OnEditFocusLost", saveG)
        gb:SetScript("OnEscapePressed", function(self) showG(); self:ClearFocus() end)
        gb:SetScript("OnShow", showG)
        P.glowBox = gb
        y = y - 26
        note("The important ones: a gold glow round them on the plate, gold in the list too – and a sound:")
        y = y - 22
        soundRow("potion", "Sound: glow potion", "when an enemy drinks one")
        stepper("Potions on a plate", "at most, 1 – 6 · normal 4", function() return ns.PlatePotionMax() end, function(d)
            db().platePotionMax = math.max(1, math.min(6, ns.PlatePotionMax() + d)); ns.UpdatePlates()
        end)
    end
    heading("COOLDOWNS")
    note("Seen when they cast it, like the potions: any spell with a cooldown, for as long as it's down. How long: "
        .. "WatchX's own list for the PvP ones, else the game's own number (a talent that shortens it isn't known).")
    y = y - 34
    stepper("Shortest cooldown", "seconds · normal 10 (a kick)", function() return math.max(1, tonumber(db().cdMin) or 10) end,
        function(dd) db().cdMin = math.max(5, math.min(300, (tonumber(db().cdMin) or 10) + dd * 5)) end)
    stepper("Cooldowns on a plate", "at most, 1 – 10 · normal 6", function() return ns.PlateCdMax() end, function(dd)
        db().plateCdMax = math.max(1, math.min(10, ns.PlateCdMax() + dd)); ns.UpdatePlates()
    end)
    heading("COMBO POINTS")
    check("Charging glow", "the lit points glow, brighter along the strip, a shine running through them – like a battery",
        function() return db().comboGlow ~= false end, function(v) db().comboGlow = v; if ns.UpdateCombo then ns.UpdateCombo() end end)
    do   -- one colour per point: click one for the game's colour picker
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 24, y - 4)
        lab:SetText("Colours")
        local fills = {}
        local function paint() for i, t in ipairs(fills) do local c = ns.ComboColor(i); t:SetColorTexture(c[1], c[2], c[3], 1) end end
        for i = 1, 5 do
            local b = CreateFrame("Button", nil, o)
            b:SetSize(34, 18)
            b:SetPoint("TOPLEFT", o, "TOPLEFT", CTRL + (i - 1) * 40, y - 2)
            local edge = b:CreateTexture(nil, "BACKGROUND")
            edge:SetAllPoints()
            edge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.9)
            local fill = b:CreateTexture(nil, "ARTWORK")
            fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
            fills[i] = fill
            local num = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            num:SetPoint("CENTER")
            num:SetText(i)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.2)
            b:SetScript("OnClick", function()
                ns.PickColor(ns.ComboColor(i), function(r, g, bl) ns.SetComboColor(i, r, g, bl); paint() end)
            end)
            b:SetScript("OnEnter", function(self) Tip(self, "Combo point " .. i, "Click: pick its colour") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
        end
        local reset = FlatButton(o, "Normal", 70, 20, function() db().comboColors = nil; paint(); if ns.UpdateCombo then ns.UpdateCombo() end end)
        reset:SetPoint("TOPLEFT", o, "TOPLEFT", CTRL + 5 * 40 + 6, y - 1)
        paint()
        o:HookScript("OnShow", paint)
        P.comboPaint = paint
        y = y - 27
    end
    note("|cffffd100/wx plates test|r – test potions, a stance, cooldowns and combo points on your target's nameplate (any target).")
    y = y - 20
    potionList = note("")
    potionList:SetText("|cffaaaaaaWatched:|r " .. ns.PotionListText())
    y = y - (potionList:GetStringHeight() or 40) - 60   -- (room for a few of yours)

    -- ===== KOS & bounties
    local kosPage = NewSub("kos", "WatchXKOSOptions", "KOS & bounties", "kill on sight, and WANTED – shared with your guild and friends")
    heading("KILL ON SIGHT")
    check("Share my KOS list", "your KOS list, kills and deaths (Killboard) – to the guild and friends below",
        function() return db().kosShare ~= false end, function(v) db().kosShare = v end)
    check("Take KOS from them", "their KOS players become yours, marked who from – take one off and it stays off",
        function() return db().kosTake ~= false end, function(v) db().kosTake = v end)
    check("    with my guild", "send to and take from guild members",
        function() return db().kosGuild ~= false end, function(v) db().kosGuild = v end)
    check("    with my friends", "send to and take from online friends",
        function() return db().kosFriends ~= false end, function(v) db().kosFriends = v end)
    check("Tell me in chat when KOS comes in", "\"KOS from Bob: 12 players\"",
        function() return db().kosTell ~= false end, function(v) db().kosTell = v end)
    check("KOS and WANTED on the map", "last seen by you, your guild or friends – world map and minimap",
        function() return db().kosMap ~= false end, function(v) db().kosMap = v; if ns.RefreshSeenPins then ns.RefreshSeenPins() end end)
    stepper("    for", "minutes after the last sighting (10, 20 or 30)",
        function() return ns.MapPinMinutes and ns.MapPinMinutes() or 10 end,
        function(d)
            local m = math.max(10, math.min(30, (ns.MapPinMinutes and ns.MapPinMinutes() or 10) + d * 10))
            db().kosMapMin = m ~= 10 and m or nil
            if ns.RefreshSeenPins then ns.RefreshSeenPins() end
        end)
    check("Killing blow", "a big KILLING BLOW when you land one – yours only (/wx kb: a test)",
        function() return db().kbSplash ~= false end, function(v) db().kbSplash = v end)
    check("Dispels", "a line mid-screen when you dispel something, or an enemy dispels a buff off you (/wx dispel: a test)",
        function() return db().dispels ~= false end, function(v) db().dispels = v end)
    check("    what I dispel", "and my pet – what went, and off whom",
        function() return db().dispelMine ~= false end, function(v) db().dispelMine = v end)
    check("    dispelled off me", "a buff of mine an enemy took off, and who did it",
        function() return db().dispelOffMe ~= false end, function(v) db().dispelOffMe = v end)
    y = y - 4
    addRow("KOS player", "Name (e.g. Shixa Nightblade)", function(t)
        local key = ns.KeyFromName(t)
        if not key then ns.Print("That isn't a player name: " .. t) return false end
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
    -- the KOS guilds and players as small chips with an ×
    local kosO = o
    local chips, CH, CW = {}, 22, 190
    local chipTop = y - 2
    local function chip(i)
        if chips[i] then return chips[i] end
        local c = CreateFrame("Button", nil, kosO)
        c:SetSize(CW, CH - 3)
        local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
        c:SetPoint("TOPLEFT", kosO, "TOPLEFT", L + col * (CW + 6), chipTop - row * CH)
        local bg = c:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0.16, 0.06, 0.06, 0.95)
        local edge = c:CreateTexture(nil, "BORDER")
        edge:SetPoint("TOPLEFT"); edge:SetPoint("BOTTOMLEFT")
        edge:SetWidth(2)
        edge:SetColorTexture(1, 0.25, 0.25, 1)
        c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.text:SetPoint("LEFT", c, "LEFT", 7, 0)
        c.text:SetPoint("RIGHT", c, "RIGHT", -18, 0)
        c.text:SetJustifyH("LEFT")
        c.text:SetWordWrap(false)
        c.del = CreateFrame("Button", nil, c)
        c.del:SetSize(10, 10)
        c.del:SetPoint("RIGHT", c, "RIGHT", -5, 0)
        c.del:SetNormalTexture("Interface\\Buttons\\UI-StopButton")
        c.del:SetHighlightTexture("Interface\\Buttons\\UI-StopButton", "ADD")
        c.del:SetScript("OnClick", function() if c.remove then c.remove() end end)
        chips[i] = c
        return c
    end
    local CHIP_MAX = 18
    local kosEmpty = kosO:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    kosEmpty:SetPoint("TOPLEFT", kosO, "TOPLEFT", L + 2, chipTop - 4)
    kosEmpty:SetText("No KOS yet – right-click a player in the Enemies list, or add one above.")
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
                    c.text:SetText("|cffaaaaaa+" .. (more + 1) .. " more – see History|r")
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

    heading("WANTED – BOUNTIES")
    check("Share with my guild", "send and get bounties in guild",
        function() return db().wantedGuild ~= false end, function(v) db().wantedGuild = v end)
    check("Share with my friends", "online friends who run WatchX",
        function() return db().wantedFriends ~= false end, function(v) db().wantedFriends = v end)
    check("Card + sound when one shows up", nil,
        function() return db().wantedAlert ~= false end, function(v) db().wantedAlert = v end)
    check("Announce my bounties in guild chat", "posted, claimed and paid – with the reward",
        function() return db().wantedAnnounce == true end, function(v) db().wantedAnnounce = v end)
    y = y - 4
    addRow("Bounty", "Name: 1g x10 note", function(t)
        local name, rest = t:match("^([^:]+):%s*(.*)$")
        name = ns.Trim(name or t)
        local copper, noteText = ns.ParseMoney(rest or "")
        local kills = noteText:match("^[xX](%d+)%s*")   -- "1g x10 ninja": 1g a kill, up to ten kills
        if kills then noteText = noteText:gsub("^[xX]%d+%s*", "") end
        local key = ns.KeyFromName(name)
        if not key then ns.Print("That isn't a player name: " .. name) return false end
        return ns.SetWanted(key, name, copper, noteText, nil, tonumber(kills)) ~= false
    end, "Bounty on target", function()
        local key, full
        if UnitExists("target") and UnitIsPlayer("target") then key, full = ns.PlayerKey("target") end
        if not key then ns.Print("Target a player first.") return end
        ns.EnemyRecord(key, full)
        ns.ShowBounty(key, full)
    end)
    local wantedList = Button(o, "Wanted list...", 120, 22, function() ns.ShowHistory("wanted") end)
    wantedList:SetPoint("TOPLEFT", o, "TOPLEFT", L + W - 122, y)
    note("A kill by you or your group claims it, and everyone hears who did. Pay the gold by hand. "
        .. "Your own bounty can't be claimed by you.")
    y = y - 36

    -- ===== Avoid list: a mark on the same players (and the same notes) as KOS – any player, not just enemies
    NewSub("avoid", "WatchXAvoidOptions", "Avoid list", "friendly players you don't want to group with – right-click a player: Avoid")
    heading("AVOID LIST")
    check("Warn when they invite you or are in your group", "mid-screen + sound",
        function() return db().avoidGroup ~= false end, function(v) db().avoidGroup = v end)
    check("Mark their chat lines", "a red [Avoid] in front: say, yell, whispers, channels, group, guild",
        function() return db().avoidChat ~= false end, function(v) db().avoidChat = v end)
    y = y - 4
    addRow("Avoid player", "Name: note (Bob Smith: ninja looter)", function(t)
        local name, noteText = t:match("^([^:]+):%s*(.*)$")
        if not ns.SetAvoid(name or t, true, noteText) then ns.Print("That isn't a player name: " .. (name or t)) return false end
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
    local avoidList = Button(o, "Avoid list...", 120, 22, function() ns.ShowHistory("avoid") end)
    avoidList:SetPoint("TOPLEFT", o, "TOPLEFT", L + W - 122, y)
    local avoidCount = note("")
    ns.RefreshAvoidCount = function()
        local n = 0
        for _, r in pairs(db().enemies) do if r.avoid then n = n + 1 end end
        avoidCount:SetText(n == 0 and "Nobody yet – right-click a player (their frame, the target, a name in chat): Avoid. Or add one above."
            or (n .. (n == 1 and " player" or " players") .. " on your avoid list. Their notes are the same notes as in History."))
    end
    y = y - 36
    closeCard()
    o:SetHeight(-y + 30)

    -- what every PvP page shows is read again when one opens (a profile switch may have changed it)
    function ns.RefreshPvPOptions()
        for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end
        for _, b in ipairs(P.soundBtns) do b.Paint() end
        for _, b in ipairs(P.combatSnd) do b.Paint() end
        P.max(); P.keep(); P.size()
        RefreshKOS()
        ns.RefreshAvoidCount()
    end
end

-- (the old WatchX panel is gone: its things are in the settings window) – key: the page to open
function ns.ToggleSettings(key)
    if ns.SettingsShown and ns.SettingsShown() == (key or "main") then ns.CloseWindow() return end
    ns.OpenWindow(key or "main")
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
    t:SetColorTexture(1, 0.82, 0.25, 0.16)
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
    for _, g in ipairs(f and f.grips or {}) do g:SetShown(show) end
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
    local bg = l:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.75)
    l.text = l:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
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
        self.text:SetText(name .. (size and ("  |cffaaaaaa" .. size .. "|r") or ""))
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
        add("|cffffd100AFK|r", "logout in ~" .. ns.Fmt(math.max(afkLeft, 0)) .. "  |cffaaaaaa– move!|r", true)
    end
    if GetCVar("nameplateShowEnemies") ~= "1" and ns.NeedsEnemyPlates() then
        add("|cffff6060Nameplates OFF|r", "|cffaaaaaapress V|r", true)
    end
    if ns.FriendPlatesMissing() then
        add("|cffff6060Friendly nameplates OFF|r", "|cffaaaaaaShift+V|r", true)
    end
    local scanOff = d.scanOn == false   -- the rare scan off: no rares on the bar (none is looked for), no hint
    for _, mob in ipairs(scanOff and {} or ns.GetMobList()) do
        if mob.enabled then
            local state, short, _, left = ns.GetMobStatus(mob.name)
            if state == "up" then
                add(mob.name, ns.IsPlayerEntry(mob.name) and "|cff66ccffFOUND|r" or short, true)
            elseif left then
                add(mob.name, left > 0 and ("|cffaaaaaarespawn ~|r" .. ns.Fmt(left)) or "|cffffd100due|r")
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
    -- nothing watched: a hint to pick something, or (auto-hide) nothing at all – unlocked it still shows
    if #lines == 0 and scanOff then
        if all then add("|cff808080Rare scan off|r") end   -- (unlocked: something to place it by)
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
    m.icon:SetTexture(LOGO)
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
        if moving then   -- unlocked: dragging only; right-click puts the size back
            if button == "RightButton" and not InCombatLockdown() then
                db().miniScale, db().miniWidth = nil, nil
                SetScaleKeepTop(mini, 1)
                SavePoint(mini, "miniPoint")
                RefreshMini()
                ns.UpdateChatLogPrompt()
            end
            return
        end
        if button == "RightButton" then
            if IsShiftKeyDown() then ns.SetMiniShown(false) else ns.OpenSettings() end
        else
            ns.TogglePanel()
        end
    end)
    m:SetScript("OnEnter", function(self)
        if moving then return end
        Tip(self, "WatchX", "|cffffd100Click:|r what you watch (Alerts & scan)", "|cffffd100Right-click:|r settings",
            "|cffffd100Shift-right-click:|r hide the mini bar", "|cffffd100Move it:|r Unlock bars, top of the settings")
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
    local vis = moving or (db().show and mini.count > 0 and (OwnSpot() or not TargetShown()))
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
            .. ") · right-click: reset size · Lock: top of the screen")
    elseif miniLabel then
        miniLabel:Hide()
    end
    ApplyMini()
    mini.stackKey = ns.StackKey and ns.StackKey()
    if ns.AttachNearby then ns.AttachNearby() end
end

function ns.SetMiniShown(show)
    db().show = show and true or false
    if not show then ns.Print("Mini bar hidden – /wx mini or Settings shows it again.") end
    ns.RefreshUI()
    ns.UpdateChatLogPrompt()
end

-- Where the alert goes when it has its own spot (UIParent coordinates: centre x, top).
local function AlertSpot()
    local p = db().alertPoint
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    if type(p) == "table" and p.x and p.top then
        return math.min(math.max(p.x, 120), W - 120), math.min(math.max(p.top, TARGET_H), H)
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
            .. ") · right-click: reset size")
    end
    f.Place = Place
    local function Remember(self)
        local x, top, sc = self:GetCenter(), self:GetTop(), self:GetScale() or 1
        if x and top then db().alertPoint = { x = x * sc, top = top * sc } end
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
    f:SetScript("OnClick", function(self)   -- right-click: size back to normal
        db().alertScale, db().alertWidth = nil, nil
        SetScaleKeepTop(self, 1)
        Remember(self)
        Place(self)
    end)
    AddGrips(f, function(self, st, cx, cy)
        SizeTo(self, st, cx, cy, TARGET_H, "alertScale", "alertWidth")
        self:SetWidth(math.max(220, self.text:GetStringWidth() + 64, db().alertWidth or 0))
        Remember(self)
        alertLabel:Set(self, "|cffff6060Alert|r · drag to move · right edge: width · bottom edge: text size (" .. Pct(self:GetScale() or 1)
            .. ") · right-click: reset size")
    end, function(self) Place(self) end)
    f:Hide()
    return f
end

-- Unlocked: the mini bar and the alert (when it has its own spot) show themselves and can be dragged,
-- until Lock. Always locked after a login or reload.
-- While unlocked: a small bar at the top of the screen with a Lock button, above everything (the options
-- window included), so you can always lock again – wherever you unlocked from.
local lockBar
local function LockBar()
    if lockBar then return lockBar end
    local f = CreateFrame("Frame", "WatchXLockBar", UIParent)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetSize(430, 34)
    f:SetPoint("TOP", UIParent, "TOP", 0, -70)
    Flat(f)
    local text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", f, "LEFT", 12, -1)
    text:SetText("|cffffd100WatchX unlocked|r – drag the bars, pull their edges")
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
    f:SetWidth(530)
    f:Hide()
    lockBar = f
    return f
end

function ns.IsMoving() return moving end
-- keepWindow: from the settings window's own Unlock button (it stays open, its button says Lock)
function ns.StartMove(keepWindow)
    if not mini then return end
    if InCombatLockdown() then ns.Print("Not in combat – unlock the bars when the fight is over.") return end
    moving = true
    if ns.CloseWindow and not keepWindow then ns.CloseWindow() end   -- (the settings window would be in the way)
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
        ns.Print("Unlocked – drag the mini bar and the red alert, pull their edges to resize, then press Lock "
            .. "at the top of the screen (or /wx lock).")
    else
        ns.Print("Unlocked – drag the mini bar (the alert pops up there too, same size), pull its edges to "
            .. "resize, then press Lock at the top of the screen (or /wx lock).")
    end
    LockBar():Show()
    ns.UpdateTargetButton()
    if ns.NearbyMove then ns.NearbyMove(true) end
    if ns.LevelMove then ns.LevelMove(true) end
    if ns.EatingMove then ns.EatingMove(true) end
    if ns.RebuffMove then ns.RebuffMove(true) end
    if ns.CombatTextMove then ns.CombatTextMove(true) end
    if ns.SwingMove then ns.SwingMove(true) end
    if ns.RangeMove then ns.RangeMove(true) end
    if ns.ShieldMove then ns.ShieldMove(true) end
    if ns.LowHPMove then ns.LowHPMove(true) end
    if ns.ProcsMove then ns.ProcsMove(true) end
    if ns.PortsMove then ns.PortsMove(true) end
    if ns.KBMove then ns.KBMove(true) end
    if ns.DispelMove then ns.DispelMove(true) end
end

function ns.ToggleUnlock()
    if moving then ns.StopMove() else ns.StartMove() end
end

function ns.StopMove(why)
    if not moving then return end
    moving = false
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
    if ns.RebuffMove then ns.RebuffMove(false) end
    if ns.CombatTextMove then ns.CombatTextMove(false) end
    if ns.SwingMove then ns.SwingMove(false) end
    if ns.RangeMove then ns.RangeMove(false) end
    if ns.ShieldMove then ns.ShieldMove(false) end
    if ns.LowHPMove then ns.LowHPMove(false) end
    if ns.ProcsMove then ns.ProcsMove(false) end
    if ns.PortsMove then ns.PortsMove(false) end
    if ns.KBMove then ns.KBMove(false) end
    if ns.DispelMove then ns.DispelMove(false) end
    ns.Print(why or "Locked.")
    ns.RefreshUI()
    ns.UpdateTargetButton()
    ns.UpdateChatLogPrompt()
end

-- ---------------------------------------------------------------- nearby enemies (like Spy)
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

local function ClassColor(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
    return 0.55, 0.55, 0.55
end
local function ClassName(class)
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
    GameTooltip:AddLine(((e.level and e.level > 0) and e.level or "??") .. " " .. (e.race and (e.race .. " ") or "")
        .. ClassName(e.class), 1, 1, 1)
    if e.guild then GameTooltip:AddLine("<" .. e.guild .. ">", 0.25, 1, 0.25) end
    GameTooltip:AddLine("Seen " .. Ago(now - e.last) .. " ago · first " .. Ago(now - e.firstSeen) .. " ago", 0.7, 0.7, 0.7)
    if e.stealth then GameTooltip:AddLine((e.stealthHow or "Stealth") .. " " .. Ago(now - e.stealth) .. " ago", 0.75, 0.5, 1) end
    if e.targetingMe and now - e.targetingMe < 30 then GameTooltip:AddLine("Had you targeted", 1, 0.3, 0.3) end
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
        GameTooltip:SetText("Bounty news")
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
    -- the title's line: "Enemies" · ms and fps in the middle · the coin (bounty news) · how many, at the very end
    -- (all three in the title's font, on the title's line: the same top, so the same baseline)
    f.count = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.count:SetPoint("TOPRIGHT", f, "TOPRIGHT", -8, -6)
    f.count:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    f.news:SetPoint("RIGHT", f.count, "LEFT", -6, 0)
    -- ms and fps, once a second (two cheap calls): green / yellow / red by how good it is
    f.stats = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.stats:SetJustifyH("CENTER")   -- (in the middle of the room between the title and the coin / the count)
    if f.stats.SetWordWrap then f.stats:SetWordWrap(false) end
    -- a timer, not a check every frame; nothing to do while the list is hidden
    local function Stats()
        local self = f
        if not self:IsShown() then return end
        if db().nearbyStats == false then self.stats:SetText("") return end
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
        r.info = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.info:SetPoint("RIGHT", r, "RIGHT", -5, 0)
        r.info:SetJustifyH("RIGHT")
        r.info:SetWordWrap(false)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        r.name:SetPoint("LEFT", r, "LEFT", 5, 0)
        r.name:SetPoint("RIGHT", r.info, "LEFT", -6, 0)   -- the name gets the room the info leaves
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
    -- the header: click = the list (History), right-click = settings
    f:SetScript("OnMouseUp", function(_, button)
        if moving then return end
        if button == "RightButton" then ns.OpenNearbySettings() elseif button == "LeftButton" then ns.ShowHistory() end
    end)
    f:SetScript("OnEnter", function(self)
        if moving then return end
        Tip(self, "Enemies", "Enemy players around you. Click a row to target.",
            "|cffffd100Click here:|r everyone you've met (History)  ·  |cffffd100Right-click:|r settings")
    end)
    f:SetScript("OnLeave", GameTooltip_Hide)
    ns.MoveHover(f, function(self) return not self.attached end)
    f:SetScript("OnDragStart", function(self)
        if moving and not self.attached and not InCombatLockdown() then self.dragging = true; self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end   -- a stray drag (locked, attached, in combat) doesn't touch it
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        SavePoint(self, "nearbyPoint")
    end)
    f:SetScript("OnMouseWheel", function(self, delta)
        if not moving or self.attached or InCombatLockdown() then return end   -- attached: sized with the mini bar
        Rescale(self, "nearbyScale", delta)
        SavePoint(self, "nearbyPoint")
        if ns.NearbyLabel then ns.NearbyLabel() end
    end)
    AddGrips(f, function(self, st, cx, cy)
        if InCombatLockdown() then return end
        SizeTo(self, st, cx, cy, self:GetHeight(), "nearbyScale", "nearbyWidth")
        self:SetWidth(NearbyWidth())
        if ns.NearbyLabel then ns.NearbyLabel() end
    end, function(self) if not InCombatLockdown() then SavePoint(self, "nearbyPoint") end end)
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
        ns.UnderMini(nb, ns.XPBarSlot and ns.XPBarSlot() or 0)
        nb.attached = true
        mini.holdsSecure = true
    elseif nb.attached then
        nb.attached = false
        mini.holdsSecure = false
        nb:SetScale(NearbyScale())
        nb:SetWidth(NearbyWidth())
        LoadPoint(nb, "nearbyPoint", { "TOPRIGHT", "TOPRIGHT", -240, -220 })
    end
end

-- A row is only touched where something changed (it's painted every second, mostly the same).
local function PaintNearbyRow(r, e, now)
    local cr, cg, cb = ClassColor(e.class)
    local near = now - e.last <= ns.NEARBY_ACTIVE
    local rec = ns.db.enemies[e.key]
    local healer = ns.db.plateHealer ~= false and ns.IsHealer(e.key)
    local wanted = ns.Wanted and ns.Wanted(e.key)   -- also a bounty on just the first name
    local name = (e.kos and "|cffff3030KOS|r " or "") .. (wanted and "|cffffa000WANTED|r " or "")
        .. ((rec and rec.avoid) and "|cffff8040AVOID|r " or "")
        .. (healer and "|cff40ff60+|r " or "") .. e.name
        .. ((rec and rec.note) and " |cffffd100*|r" or "")
    local tags = ""
    if e.stealth and now - e.stealth < 60 then tags = tags .. "|cffd8a0ffSTEALTH|r  " end
    if e.targetingMe and now - e.targetingMe < 10 then tags = tags .. "|cffff5050> you|r  " end
    if ns.db.platePotions ~= false then
        local gt = GetTime()
        for _, pot in ipairs(ns.ActivePotions(e)) do
            tags = tags .. (ns.PotionGlows(pot.label) and "|cffffcc33" or "|cff40d8ff") .. pot.label:upper() .. " "
                .. math.ceil(pot.untilT - gt) .. "s|r  "
        end
    end
    if e.stance and ns.db.plateStance ~= false then
        tags = tags .. "|cffc8a878" .. (e.stance == "Defensive" and "DEF" or e.stance == "Berserker" and "BERS" or "BATTLE") .. "|r  "
    end
    local lvl = (e.level and e.level > 0) and tostring(e.level) or "??"
    local info = tags .. lvl .. " " .. ClassName(e.class) .. (near and "" or ("  |cffaaaaaa" .. Ago(now - e.last) .. "|r"))
    local look = (e.class or "") .. (near and "1" or "0")
    if r.look ~= look then
        r.look = look
        r.bar:SetColorTexture(cr * 0.6, cg * 0.6, cb * 0.6, near and 0.9 or 0.35)
        r.name:SetTextColor(near and 1 or 0.7, near and 1 or 0.7, near and 1 or 0.7)
    end
    if r.nameText ~= name then r.nameText = name; r.name:SetText(name) end
    if r.infoText ~= info then r.infoText = info; r.info:SetText(info) end
    r.shownKey = e.key
    if r:GetAlpha() ~= 1 then r:SetAlpha(1) end
end

local PlaceToast
local function RefreshNearby()
    if not nb then return end
    nb:SetAlpha((not moving and ns.NearbyZoneMode() == "fade") and 0.35 or 1)   -- alpha is fine in combat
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
    local hidden = #list - NearbyMax()
    -- just the number: how many are near now (none near: the ones seen lately, in grey)
    nb.count:SetText(((near > 0 and tostring(near)) or (#list > 0 and ("|cff999999" .. #list .. "|r")) or "")
        .. (hidden > 0 and ("  |cffaaaaaa+" .. hidden .. "|r") or ""))
    if not combat then
        local zone = ns.NearbyZoneMode()
        local peek = ns.nearbyPeekUntil and GetTime() < ns.nearbyPeekUntil   -- (just switched on: shown a moment)
        local want = d.nearby and (moving or (zone ~= "hide" and (#list > 0 or d.nearbyShowEmpty == true or news or peek)))
        nb:SetShown(want and true or false)
        if not want then nb.rowSig = nil; Card() return end
        local n = math.min(#list, NearbyMax())
        local keys = {}
        for i = 1, n do keys[i] = list[i].key end
        local sig = table.concat(keys, "|") .. "#" .. n .. tostring(moving)
        if sig == nb.rowSig then   -- the same players: just repaint what changed
            for i = 1, n do PaintNearbyRow(nb.rows[i], list[i], now) end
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
        nb.empty:Hide()   -- empty = just the header, no text
        nb:SetHeight(n > 0 and (26 + n * NB_ROW_H) or 24)
        if nb.attached or Attached() then ns.AttachNearby() else nb:SetWidth(NearbyWidth()) end
        Card()
    elseif nb:IsShown() then
        nb.rowSig = nil   -- redo the rows properly after the fight
        -- secure rows can't change in combat: each row keeps its player, newcomers fill the empty rows
        -- (shown only – a click there does nothing until the fight is over)
        local onRow = {}
        for _, r in ipairs(nb.rows) do
            local e = r.key and ns.nearby[r.key]
            if e then PaintNearbyRow(r, e, now); onRow[e.key] = true end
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
        toast:SetWidth(math.max(200, toast.name:GetStringWidth() + 60, toast.head:GetStringWidth() + 60))
        toast.docked = false
    end
    if ns.PlaceCard then ns.PlaceCard() end   -- the click on it goes along (out of combat)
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
            if moving and self.sample then self:SetAlpha(1) return end   -- stays while unlocked
            if self.waitCombat and InCombatLockdown() then self:SetAlpha(1) return end   -- clickable after combat
            -- its secure click can't be taken away in a fight: the card stays up as long as that click is there,
            -- so what you click is what you see
            if self.armed and InCombatLockdown() then self:SetAlpha(1) return end
            local left = (self.untilT or 0) - GetTime()
            if left <= 0 then self:Hide() elseif left < 1 then self:SetAlpha(left) end
        end)
        toast:SetScript("OnHide", function() if ns.DisarmCard then ns.DisarmCard() end end)
    end
    -- a card with a click on it can't change player in a fight: the newest one waits until it's over
    if InCombatLockdown() and toast.armed and toast:IsShown() and not e.sample then
        toast.queue = function() return ns.ShowStealthToast(e, kind) end
        return false
    end
    local k = TOAST_KINDS[kind or "stealth"] or TOAST_KINDS.stealth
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
    toast.name:SetText(e.name .. ((e.level and e.level > 0) and ("  |cffaaaaaa" .. e.level .. " " .. ClassName(e.class) .. "|r") or ""))
    toast.name:SetTextColor(cr, cg, cb)
    toast.sample = e.sample
    -- the list may not be up yet (the first enemy): show it first, so the card can sit on it
    if db().nearby and nb and not nb:IsShown() and not InCombatLockdown() then RefreshNearby() end
    PlaceToast()
    toast.untilT = GetTime() + 6
    toast:EnableMouse((e.sample and not toast.docked) and true or false)
    toast:SetAlpha(1)
    toast:Show()
    toast.hint:SetText("")
    toast.player = (not e.sample) and e or nil
    toast.waitCombat = false
    if toast.player then
        if InCombatLockdown() then
            toast.waitCombat = true   -- secure buttons can't change in combat: armed when it ends
            toast.hint:SetText("click after combat")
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
        cardBtn:SetScript("OnUpdate", function(self)   -- fades with the card (alpha is allowed in combat)
            if toast then self:SetAlpha(toast:IsShown() and toast:GetAlpha() or 0) end
        end)
    end
    cardBtn:SetAttribute("macrotext1", ns.TargetMacro(e.first or e.name, e.name, e.key or e.name))
    cardBtn.player = e
    if not ns.PlaceCard() then return end
    cardBtn:Show()
    toast.armed = true
    toast.hint:SetText("click: target")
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
            r:SetText(c.key == cur and ("|cffffd100> " .. c.label .. "|r") or ("   " .. c.label))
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
    { kind = "stealth", label = "Stealth",          def = "raid" },
    { kind = "kos",     label = "Kill on sight",    def = "alarm" },
    { kind = "wanted",  label = "WANTED nearby",    def = "boss" },
    { kind = "enemy",   label = "New enemy nearby", def = "off", hint = "at most every 5 s" },
    { kind = "bounty",  label = "Bounty news",      def = "coins", hint = "posted, claimed, paid" },
    { kind = "potion",  label = "Glow potion",      def = "alarm2", hint = "an enemy drinks one (Nameplates)" },
    { kind = "proc",    label = "Class procs",      def = "off", hint = "Overpower, Clearcasting …" },
    { kind = "kb",      label = "Killing blow",     def = "pvp", hint = "yours, on an enemy player" },
    { kind = "dispel",    label = "Your dispels",      def = "off", hint = "you took something off" },
    { kind = "dispelled", label = "Dispelled off you", def = "alarm1", hint = "an enemy took a buff off you" },
}
function ns.SoundChoice(kind)
    local v = type(db().sounds) == "table" and db().sounds[kind]
    if v then return v end
    for _, k in ipairs(ns.SOUND_KINDS) do if k.kind == kind then return k.def end end
    return "off"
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
        ns.Print("|cffff8040Your game sound is off|r" .. (on == "0" and "" or " (Master volume 0)")
            .. " – turn it on in |cffffd100System > Audio|r to hear WatchX's sounds.")
    end
    if not ns.PlayChoice(key) then
        ns.Print("|cffff8040No sound played|r – the game wouldn't play it. Is |cffffd100Sound Effects|r on "
            .. "(System > Audio), and the Master volume up?")
    end
end
function ns.AlertSound(kind)
    if db().stealthSound == false then return end   -- "Sounds" off: none of them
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
        if type(msg) ~= "string" or msg:sub(1, 8) ~= "WatchX: " then return end
        local head, name = msg:match("^WatchX: (.-) – %[(.-)%]")
        if not (head and name) then return end
        for kind, h in pairs(ns.SPOT_HEAD) do
            if h == head then ns.spotSaid[name:lower() .. ":" .. kind] = GetTime() end
        end
    end)
end

-- A KOS player showed up: the KOS card always wins, with a sound.
function ns.OnKOS(e)
    if not db().nearby then return end
    local at = ns.Coords and ns.Coords()
    ns.Print("|cffff3030Kill on sight:|r " .. e.name .. (e.guild and (" <" .. e.guild .. ">") or "")
        .. (at and ("  |cffaaaaaa" .. (GetZoneText and GetZoneText() or "") .. " " .. at .. "|r") or ""))
    ns.AlertSound("kos")
    ns.ShowStealthToast(e, "kos")
end

-- A wanted player showed up: the WANTED card with the reward, and a sound.
function ns.OnWantedSeen(e, w)
    if not db().nearby then return end
    local rw = ns.WantedReward(w)
    local at = ns.Coords and ns.Coords()
    ns.Print("|cffffa000WANTED|r nearby: " .. e.name .. (rw and (" – " .. rw) or "") .. (w.by and (" (from " .. w.by .. ")") or "")
        .. (at and ("  |cffaaaaaa" .. (GetZoneText and GetZoneText() or "") .. " " .. at .. "|r") or ""))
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

-- /wx cards: the KOS, WANTED and stealth cards one after the other (made-up names), and what the game has let
-- WatchX see this session – to tell "nobody came" from "it can't see them".
function ns.CardsTest()
    local d, s = db(), ns.cardSeen or {}
    local function OnOff(v) return v and "|cff40ff40on|r" or "|cffff4040off|r" end
    local plates = not GetCVar or GetCVar("nameplateShowEnemies") == "1"
    ns.Print("Cards: KOS " .. OnOff(d.kosAlert ~= false) .. " · WANTED " .. OnOff(d.wantedAlert ~= false)
        .. " · Stealth " .. OnOff(d.stealthWarn ~= false) .. " · Enemies list " .. OnOff(d.nearby)
        .. (d.nearby and "" or " |cffffd100(the cards need it: /wx nearby on)|r")
        .. (plates and "" or " · |cffffd100enemy nameplates off|r (V) – only your target and mouseover are seen"))
    local function Names(t) return (t and #t > 0) and (" (" .. table.concat(t, ", ") .. ")") or "" end
    ns.Print(("This session: %d enemy players seen · KOS %d%s · WANTED %d%s · stealths %d%s"):format(
        s.enemies or 0, s.kos and #s.kos or 0, Names(s.kos), s.wanted and #s.wanted or 0, Names(s.wanted),
        s.stealth or 0, ((s.stealthPlate or 0) + (s.stealthNear or 0)) > 0 and (" (" .. (s.stealthPlate or 0) .. " after a hidden cast, "
            .. (s.stealthNear or 0) .. " close by)") or ""))
    ns.Print(("Casts the game told of around you: %d · their spell hidden: %d"):format(s.casts or 0, s.hidden or 0)
        .. ((s.casts or 0) == 0 and " |cffaaaaaa(none: stealth is seen only when one goes close by)|r" or ""))
    local list = {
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

-- left, top, right, bottom of a frame in UIParent units
local function Rect(f)
    local l, t, r, b = f:GetLeft(), f:GetTop(), f:GetRight(), f:GetBottom()
    if not (l and t and r and b) then return end
    local sc = f:GetScale() or 1
    return l * sc, t * sc, r * sc, b * sc
end

-- every WatchX element you can move: each lines up with the others on screen (and they with it)
local SNAP_NAMES = { "WatchXMini", "WatchXNearby", "WatchXStealthToast", "WatchXAlertSpot", "WatchXLeveling", "WatchXXPBar",
    "WatchXEating", "WatchXCombatText", "WatchXSwing", "WatchXRange", "WatchXShield", "WatchXLowHP", "WatchXPorts",
    "WatchXKillingBlow", "WatchXProc", "WatchXProc2", "WatchXRebuff", "WatchXDispels" }
function ns.SnapAdd(f) ns.snapFrames = ns.snapFrames or {}; ns.snapFrames[#ns.snapFrames + 1] = f end
function ns.Snap(f)
    local l, t, r, b = Rect(f)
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
    local list = { mini, nb, toast, alertSpot, ns.levelFrame }
    for _, n in ipairs(SNAP_NAMES) do list[#list + 1] = _G[n] end
    for _, o in ipairs(ns.snapFrames or {}) do list[#list + 1] = o end
    for _, o in ipairs(list) do
        if o and not seen[o] and o ~= f and o.IsShown and o:IsShown() and (o ~= nb or not nb.attached) and (o ~= mini or mini.visible)
            and not (o == toast and toast.docked) and not HungOn(o) then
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
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (bestX or l) / sc, (bestY or t) / sc)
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
            Tip(self, "WatchX – enemy nameplates", "WatchX spots mobs and players through enemy nameplates. "
                .. "Click here to turn them on (same as pressing V).")
        elseif self.mode == "friends" then
            Tip(self, "WatchX – friendly nameplates", "Any friendly player works through friendly nameplates. "
                .. "Click here to turn them on (same as pressing Shift+V).")
        else
            Tip(self, "WatchX – chat log", "Phone alerts travel through WoW's chat log file. WoW only lets you turn it "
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
        sendBar.text:SetText("The game held back the phone alert – click here to send it")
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

local H, Y, G = "|cff4d85b3", "|cffffd100", "|cffaaaaaa"
-- The guide: short sections, each a heading with a thin line under it.
local function Step(n, text) return Y .. n .. "|r   " .. text end
local function Bullet(text) return G .. "•|r  " .. text end
local function Sub(text) return "      " .. G .. text .. "|r" end
local HELP = {
    { nil, {
        "Stand AFK at the spawn. When the mob shows up, your " .. Y .. "phone beeps within a second|r – "
            .. "with a screenshot of the game.",
    } },
    { "QUICK START  ·  once", {
        Step("1", "Get the free " .. Y .. "ntfy|r app on your phone. Tap " .. Y .. "+|r and make up a topic name."),
        Sub("Example: |r" .. Y .. "watchx-rikerud-7k2p|r" .. G .. "  – use your own name + a few random letters."),
        Sub("Anyone who knows the name can read your alerts, so keep it secret."),
        Sub("Your link is then |r" .. Y .. "ntfy.sh/|r" .. G .. "and your topic name."),
        Sub("Discord instead? Server Settings > Integrations > Webhooks > Copy Webhook URL."),
        Step("2", "Open " .. Y .. "Settings|r, paste the link and press " .. Y .. "Save & reload|r."),
        Step("3", "Download " .. Y .. "WatchX-Bridge.zip|r from " .. Y .. ns.BRIDGE_URL .. "|r, unzip it and"),
        Sub("double-click |r" .. Y .. "Install (Mac)|r" .. G .. " or |r" .. Y .. "Install (Windows)|r" .. G .. ". It finds the game by itself."),
        Sub("Mac: if it won't open, right-click > Open.  Windows: More info > Run anyway."),
        Step("4", "Press " .. Y .. "Send test|r. Your phone should beep."),
    } },
    { "WHAT TO WATCH", {
        Bullet(Y .. "Prince Nazjak|r is built in."),
        Bullet("More mobs or players: target it and click " .. Y .. "Add target|r (settings > Alerts & scan),"),
        "     or type the name under " .. Y .. "Watch list|r in Settings.",
        Bullet(Y .. "Any enemy player|r / " .. Y .. "Any friendly player|r: every player who shows up."),
        Bullet("The " .. Y .. "×|r removes a name."),
    } },
    { "WHEN SOMETHING SHOWS UP", {
        Bullet("Phone: an alert within a second, with a screenshot."),
        Bullet("Screen: a big red bar. " .. Y .. "Click|r = target it + skull.  " .. Y .. "Right-click|r = hide it."),
        Bullet("Up = a mob · Found = a player on your list · Spotted = any enemy player."),
    } },
    { "EXTRAS  ·  in Settings", {
        Bullet(Y .. "Attacked|r – an alert when something attacks you while you stand idle or AFK."),
        Bullet(Y .. "AFK logout warning|r – 5 minutes before the game logs you out."),
        Bullet(Y .. "Enemies|r – its own page under WatchX (PvP): a list of enemy players around you (like Spy)."),
        "     Click one to target it. A player going into stealth pops up a warning.",
        Bullet(Y .. "Profiles|r – switch between sets of choices, e.g. Camping, Leveling, PvP."),
    } },
    { "THE BARS", {
        Bullet(Y .. "Unlock bars|r (top of the settings) – drag the bars, pull their edges to resize. Then " .. Y .. "Lock bars|r."),
        Bullet(Y .. "Only on alerts|r – the mini bar hides until something happens."),
        Bullet(Y .. "Auto-hide|r – the mini bar hides when nothing is watched."),
    } },
    { "IN GAME, CHECK THAT", {
        Bullet(Y .. "Enemy nameplates are on|r (key V – or click the yellow bar)."),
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
local HELP_FOOT = G .. "/wx|r  settings     " .. G .. "/wx test     /wx guide     /wx lock|r\n\n"
    .. G .. "WatchX – Made by|r " .. H .. ns.AUTHOR .. "|r"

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
            blk.line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.35)
            blk.line:SetHeight(1)
        end
        blk.body = child:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        blk.body:SetWidth(CW - 4)
        blk.body:SetJustifyH("LEFT")
        blk.body:SetSpacing(4)
        blk.body:SetText(table.concat(sec[2], "\n"))
        blocks[#blocks + 1] = blk
    end
    local foot = child:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    foot:SetWidth(CW - 4)
    foot:SetJustifyH("LEFT")
    foot:SetText(HELP_FOOT)

    local function Layout()
        local y = 0
        for _, blk in ipairs(blocks) do
            if blk.head then
                y = y - 14
                blk.head:ClearAllPoints()
                blk.head:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
                y = y - ((blk.head:GetStringHeight() or 14) + 4)
                blk.line:ClearAllPoints()
                blk.line:SetPoint("TOPLEFT", child, "TOPLEFT", 0, y)
                blk.line:SetPoint("TOPRIGHT", child, "TOPLEFT", CW, y)
                y = y - 8
            end
            blk.body:ClearAllPoints()
            blk.body:SetPoint("TOPLEFT", child, "TOPLEFT", 2, y)
            y = y - (blk.body:GetStringHeight() or 20)
        end
        y = y - 20
        foot:ClearAllPoints()
        foot:SetPoint("TOPLEFT", child, "TOPLEFT", 2, y)
        y = y - (foot:GetStringHeight() or 30)
        child:SetHeight(-y + 10)
    end
    f:SetScript("OnShow", Layout)

    local bw = 120
    local b1 = Button(f, "Unlock bars", bw, 24, function() f:Hide(); ns.StartMove() end)
    b1:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD, PAD)
    local b2 = Button(f, "Settings", bw, 24, function() f:Hide(); ns.OpenSettings() end)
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
        icon = LOGO,
        OnClick = function(_, button)
            if IsShiftKeyDown() then ns.ShowHelp()
            elseif button == "RightButton" then ns.ToggleSettings("main")
            else ns.ToggleHistory() end
        end,
        OnTooltipShow = function(tt)
            tt:AddLine("WatchX")
            tt:AddLine("by " .. ns.AUTHOR, 0.5, 0.5, 0.5)
            tt:AddLine(" ")
            local any = false
            for _, mob in ipairs(ns.GetMobList()) do
                if mob.enabled then
                    any = true
                    local _, short, detail = ns.GetMobStatus(mob.name)
                    tt:AddDoubleLine(mob.name, short .. (detail ~= "" and ("|cffaaaaaa · " .. detail .. "|r") or ""), 1, 1, 1)
                end
            end
            if not any then tt:AddLine("No mobs watched", 0.6, 0.6, 0.6) end
            tt:AddLine(" ")
            tt:AddLine("|cffffd100Click:|r Enemies (everyone you've met)   |cffffd100Right-click:|r settings", 1, 1, 1)
            tt:AddLine("|cffffd100Shift-click:|r how it works", 1, 1, 1)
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
    icon:SetTexture(LOGO)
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
        if moving then ns.StopMove("Locked – a fight started (the bars can't move in combat).") end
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
local LV_MAX, LV_ICON, LV_GAP, LV_PAD, LV_TIME = 5, 30, 5, 5, 0   -- the time sits on the icon (no line under it)
local LV_H = LV_PAD * 2 + LV_ICON
local LV_BADGES = { ok = "Interface\\RaidFrame\\ReadyCheck-Ready", todo = "Interface\\RaidFrame\\ReadyCheck-NotReady",
    wait = "Interface\\RaidFrame\\ReadyCheck-Waiting" }
local LV_COLORS = { ok = { 0.25, 0.9, 0.3 }, todo = { 1, 0.2, 0.2 }, wait = { 1, 0.82, 0 }, info = { 0.4, 0.4, 0.4 } }
local LV_STATUS = { ok = "|cff40ff40You have it|r", todo = "|cffff6060Missing|r", wait = "|cffffd100Soon|r",
    info = "|cffaaaaaaWorth getting|r" }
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
    -- past the "+8%" box too: it sits on the same side (the one facing the middle of the screen)
    local edge = (lv.bonusBox and lv.bonusBox:IsShown()) and lv.bonusBox or lv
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
    GameTooltip:Show()
end

local function LevelFlyButton(m, i)
    local b = CreateFrame("Button", "WatchXLevelMenuRow" .. i, m, "SecureActionButtonTemplate")
    b:SetSize(LV_ICON, LV_ICON)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type1", "macro")   -- left-click: use it; right-click: just pick it (PostClick)
    b:SetAttribute("macrotext1", "")
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
    b.border:SetColorTexture(0.15, 0.15, 0.15, 1)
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
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetScript("PostClick", function(self)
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
            if r.use and r.use.id == o.id then b.border:SetColorTexture(1, 0.82, 0, 1)   -- what the icon click does
            else b.border:SetColorTexture(0.15, 0.15, 0.15, 1) end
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
            if button == "LeftButton" and self.row and self.row.slot == "food" then ns.foodUsedAt = GetTime() end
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

-- "+8% / XP" in the small window beside the icons (not secure: fine in a fight too). It sits on the side
-- that faces the middle of the screen, so it never goes off the edge.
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
    local right = LevelOnRight()
    if box.onRight ~= right then
        box.onRight = right
        box:ClearAllPoints()
        if right then box:SetPoint("RIGHT", lv, "LEFT", -3, 0) else box:SetPoint("LEFT", lv, "RIGHT", 3, 0) end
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
            local bySlot = {}
            for _, r in ipairs(all or {}) do if r.slot then bySlot[r.slot] = r end end
            for _, b in ipairs(lv.icons) do
                local r = b.row and bySlot[b.row.slot]
                if r and b:IsShown() then PaintLevelIcon(b, r) end
            end
        end
        return
    end
    local show = all ~= nil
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
    if InCombatLockdown() then ns.Print("Sizes can't change in a fight – try again after it.") return false end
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
    local function N(v) v = v and (issecretvalue and issecretvalue(v) and nil or v); return tonumber(v) end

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
    -- Blizzard's XP colours: blue while you have rested, purple without; rested a darker blue. Quests in soft gold.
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
            GameTooltip:AddDoubleLine(Key(0.0, 0.25, 0.6) .. "Rested |cffaaaaaa– double XP from kills|r", Num(d.rested)
                .. ("  |cffaaaaaa(%.0f%%)|r"):format(d.rested / d.max * 100), 0.5, 0.75, 1, 1, 1, 1)
        else
            GameTooltip:AddDoubleLine(Key(0.25, 0.25, 0.25) .. "Rested", "none", 0.6, 0.6, 0.6, 0.6, 0.6, 0.6)
        end
        GameTooltip:AddDoubleLine(Key(1, 0.5, 0.05) .. "Ready to hand in", (quests.done > 0 and ("+" .. Num(quests.done) .. "  |cffaaaaaa" .. WithDone(d, quests.done) .. "|r") or "none"),
            1, 0.6, 0.2, 1, 1, 1)
        GameTooltip:AddDoubleLine(Key(0.55, 0.47, 0.2) .. "Quests in progress", quests.todo > 0 and Num(quests.todo) or "none", 0.8, 0.7, 0.4, 1, 1, 1)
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
            blizz.done = Seg(sb, "ARTWORK", 1, 0.5, 0.05, 0.75)  -- finished quests: orange
            blizz.todo = Seg(sb, "ARTWORK", 1, 0.82, 0, 0.2)     -- unfinished ones
            blizz.rest = Seg(sb, "ARTWORK", 0.1, 0.3, 0.75, 0.9) -- rested: under the finished quests (it would hide them)
            blizz.todo:SetDrawLayer("ARTWORK", 5); blizz.rest:SetDrawLayer("ARTWORK", 6); blizz.done:SetDrawLayer("ARTWORK", 7)
            for _, fr in ipairs({ bar, sb, cont }) do
                if fr and fr.HookScript then
                    pcall(fr.HookScript, fr, "OnEnter", function(self) ns.Safe("xp bar", BlizzTip, self) end)
                end
            end
        end
        local on = d and db().blizzXPBar ~= false and sb:IsVisible()
        if not on then blizz.done:Hide(); blizz.todo:Hide(); blizz.rest:Hide() return end
        local w = sb:GetWidth() or 0
        if w <= 0 then return end
        local function X(v) return math.min(w, math.max(0, v / d.max * w)) end
        Place(blizz.done, X(d.cur), X(d.cur + quests.done), sb)
        Place(blizz.todo, X(d.cur + quests.done), X(d.cur + quests.done + quests.todo), sb)
        Place(blizz.rest, X(d.cur), X(d.cur + d.rested), sb)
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
        back:SetColorTexture(0.08, 0.06, 0.04, 0.9)
        f.rest = Seg(f.bar, "ARTWORK", 0.1, 0.3, 0.75, 0.9)       -- rested: the darker blue, under the finished quests
        f.todo = Seg(f.bar, "ARTWORK", 1, 0.82, 0, 0.18)          -- unfinished quests
        f.done = Seg(f.bar, "ARTWORK", 1, 0.5, 0.05, 0.7)         -- finished quests: orange
        f.cur = Seg(f.bar, "ARTWORK", XP_RESTED[1], XP_RESTED[2], XP_RESTED[3], 1)   -- your XP
        f.rest:SetDrawLayer("ARTWORK", 1)
        f.done:SetDrawLayer("ARTWORK", 2)   -- (over rested: rested from your XP would hide them)
        f.cur:SetDrawLayer("ARTWORK", 2)
        f.ticks = Ticks(f.bar, "ARTWORK")
        for _, t in ipairs(f.ticks) do t:SetDrawLayer("ARTWORK", 3) end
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
            ns.Safe("xp bar", PaintBlizz, nil)
            return
        end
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
        Place(xb.todo, X(cur + quests.done), X(cur + quests.done + quests.todo))
        Place(xb.rest, X(cur), X(cur + rested))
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
        ns.Print("XP an hour: counting again from now.")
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

-- ---------------------------------------------------------------- eating & drinking timer
-- While you eat or drink: the buff's icon and the seconds left in the middle of the screen, and how much more health
-- or mana you'll get – and whether you'll be full. The rate comes from the buff's text ("... mana per second"), or is
-- measured while you sit. Moves with the other bars (Unlock). Its own function: the main chunk is at the locals limit.
do (function()
    local f, ft, Draw
    local KINDS = { Food = "hp", Drink = "mp", ["Food & Drink"] = "both", Refreshment = "both" }
    local seen = {}   -- kind -> { start value, start time } while it's up

    local function N(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return tonumber(v) end
    local function Short(n)
        n = math.floor(n + 0.5)
        if n >= 10000 then return ("%.1fk"):format(n / 1000) end
        return tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
    end
    -- "Restores 151 mana per second." / "Restoring 4410 mana over 30 sec." / "... 45 health every 3 sec."
    local function RateFromText(i, what)
        if not (C_TooltipInfo and C_TooltipInfo.GetUnitAura) then return nil end
        local ok, data = pcall(C_TooltipInfo.GetUnitAura, "player", i, "HELPFUL")
        if not ok or type(data) ~= "table" then return nil end
        for _, line in ipairs(data.lines or {}) do
            local t = line.leftText
            if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then
                t = t:lower():gsub(",", "")
                -- returns: per second, one tick's amount, seconds between ticks
                local n = tonumber(t:match("(%d+) " .. what .. " per second"))
                if n then return n, n, 1 end
                local m, sec = t:match("(%d+) " .. what .. " every (%d+%.?%d*) sec")
                if m then
                    sec = math.max(1, tonumber(sec))
                    return tonumber(m) / sec, tonumber(m), sec
                end
                local tot, over = t:match("(%d+) " .. what .. " over (%d+%.?%d*) sec")
                if tot then
                    local ps = tonumber(tot) / math.max(1, tonumber(over))
                    return ps, ps, 1
                end
            end
        end
    end

    -- The sleeping bag: one Well-Rested stack a minute, up to 3. You lie down by clicking the bag on the ground (no
    -- cast to see), so the count starts at a "sleep" buff, a new stack, or using the bag item (ns.bagStart).
    local bag = {}
    -- The bag was put down within the last 10 minutes (its 1-hour cooldown just started): "Resting" is the bag then,
    -- not an inn.
    local function BagUsedLately()
        local f = C_Container and C_Container.GetItemCooldown
        if not f then return true end
        local ok, start, dur = pcall(f, 211527)
        start, dur = ok and N(start), ok and N(dur)
        return start and dur and start > 0 and dur > 60 and GetTime() - start < 600 or false
    end
    local function BagState(lying, wr, wrAge)
        local now = GetTime()
        lying = lying and BagUsedLately()
        -- a stack less than 70 s ago means you're on the bag: the next one is a minute after it
        if wr and wr > 0 and wr < 3 and wrAge and wrAge < 70 then
            if not ns.bagStart then ns.bagStart = now - wrAge end
            bag.start, bag.at, bag.stacks = ns.bagStart, now - wrAge, wr
        end
        local stacks = wr or 0   -- Well-Rested's stacks, found by name in Find (its spell ID differs between clients)
        if bag.stacks == nil then bag.stacks = stacks end                       -- first look: just the baseline
        if lying and not ns.bagStart then ns.bagStart = now end
        if ns.bagStart and bag.start ~= ns.bagStart then bag.start, bag.at = ns.bagStart, ns.bagStart end
        if stacks > bag.stacks and not (wrAge and wrAge >= 70) then              -- a new stack: you're lying on it
            if not ns.bagStart then ns.bagStart = now; bag.start = now end
            bag.at = now
        end
        bag.stacks = stacks
        -- full: the tile blinks "get up!" while you still lie on the bag (Resting, bag put down lately)
        -- full: blink "get up!" for 2 minutes after the 3rd stack (its time since then comes from Well-Rested's clock),
        -- longer while WatchX can tell you still lie there
        if stacks >= 3 then
            ns.bagStart = nil
            -- you moved: you're up (nobody walks lying on a bag) – the tile goes for this round, even in town, where
            -- Forever's "Resting" looks just like the bag's, and even if Well-Rested's clock still renews
            if not bag.up and GetUnitSpeed and (N(GetUnitSpeed("player")) or 0) > 0 then bag.up = true end
            if bag.up then return nil end
            local fresh = wrAge and wrAge < 120
            if fresh or lying then return { kind = "bag", stacks = 3, done = true } end
            return nil
        end
        bag.up = nil   -- under 3/3 again: a new round
        bag.doneAt = nil
        if not ns.bagStart then return nil end
        local nextAt = (bag.at or now) + 60
        if now > nextAt + 15 and not lying then ns.bagStart = nil return nil end -- no new stack: you got up
        return { kind = "bag", stacks = stacks, left = math.max(0, nextAt - now), full = math.max(0, nextAt - now) + (2 - stacks) * 60 }
    end

    -- One look at your buffs: when they change (UNIT_AURA, gathered), not on every tick. The ticks work out the
    -- times from it (the end times don't change between two looks).
    local scan
    local function Scan()
        local s = { list = {} }
        scan = s
        if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return s end
        for i = 1, 40 do
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok or type(a) ~= "table" then break end
            local name = a.name
            if issecretvalue and issecretvalue(name) then name = nil end
            local kind = name and KINDS[name]
            local lower = name and name:lower() or ""
            -- the fire's own buff (with a clock, by the fire); "Campfire Nearby" reaches far and lingers: only a hint
            if not kind and lower:find("campfire", 1, true) then
                if lower:find("nearby", 1, true) then s.nearFire = true else kind = "fire" end
            end
            -- lying on the bag: Forever gives "Resting" (no end); a "sleep" buff counts too
            if not kind and (lower == "resting" or N(a.spellId) == 1331671
                    or (lower:find("sleep", 1, true) and not lower:find("well", 1, true))) then s.lying = true end
            if lower == "well-rested" or lower == "well rested" or N(a.spellId) == 429959 then
                s.wr = math.max(s.wr or 0, N(a.applications) or 1)
                -- each new stack gives it its full time again: its end time says how long since the last stack
                local ex, dur = N(a.expirationTime), N(a.duration)
                if ex and ex > 0 and dur and dur > 0 then s.wrEx, s.wrDur = ex, dur end
            end
            if kind then
                s.list[#s.list + 1] = { kind = kind, index = i, icon = a.icon, ex = N(a.expirationTime), dur = N(a.duration),
                    sid = N(a.spellId), name = name }
            end
            -- a Well Fed (any food's, or an XP food's learned buff): when it came
            local xb = db().xpBuffs
            if lower:find("well fed", 1, true) or (type(xb) == "table" and N(a.spellId) and xb[N(a.spellId)]) then
                local ex, dur = N(a.expirationTime), N(a.duration)
                if ex and ex > 0 and dur and dur > 0 then s.fedAt = math.max(s.fedAt or 0, ex - dur) end
            end
        end
        -- it came while you ate: that food gives a buff, after that many seconds (learned, kept for next time)
        if s.fedAt then
            for _, e in ipairs(s.list) do
                if (e.kind == "hp" or e.kind == "both") and e.sid and e.ex and e.dur and e.dur > 0 then
                    local wait = s.fedAt - (e.ex - e.dur)
                    if wait > 1 and wait <= e.dur + 1 then
                        local d = db()
                        d.fedFood = d.fedFood or {}
                        d.fedFood[e.sid] = math.floor(wait + 0.5)
                    end
                end
            end
        end
        return s
    end

    -- What you're eating or drinking: the item in your bags whose Use: is this buff's spell – its name, icon, and
    -- whether it makes you Well Fed (its text says "well fed", or XP from kills). Looked up once per buff; not found
    -- (you ate the last one) is tried again in 20 s. The buff's own text is asked too, for "well fed".
    -- What you just ate or drank: the item that went one down in your bags (however it was used – an action button,
    -- a macro, a bag click), and the item you used (bag click, action button, /use). The last few, newest first.
    do
        local recent = {}
        ns.recentUsed = recent
        local function Rec(id)
            id = N(id)
            if not id then return end
            table.insert(recent, 1, { id = id, at = GetTime() })
            while #recent > 6 do table.remove(recent) end
        end
        ns.NoteUsedItem = Rec   -- (tests)
        if hooksecurefunc then
            if C_Container and C_Container.UseContainerItem then
                hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot) Rec(ns.SlotItem and ns.SlotItem(bag, slot)) end)
            end
            if UseAction and GetActionInfo then
                hooksecurefunc("UseAction", function(slot)
                    local ok, t, id = pcall(GetActionInfo, slot)
                    if ok and t == "item" then Rec(id) end
                end)
            end
            if UseItemByName then
                hooksecurefunc("UseItemByName", function(name)
                    local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
                    local ok, id = pcall(get or function() end, name)
                    if ok then Rec(id) end
                end)
            end
        end
        local counts
        local function Count()
            local t = {}
            local C = C_Container
            if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return t end
            for bag = 0, 4 do
                local okN, n = pcall(C.GetContainerNumSlots, bag)
                for slot = 1, (okN and N(n) or 0) do
                    local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
                    local id = ok and type(info) == "table" and N(info.itemID)
                    if id then t[id] = (t[id] or 0) + (N(info.stackCount) or 1) end
                end
            end
            return t
        end
        function ns.BagCountsChanged()
            local new = Count()
            if counts then
                for id, c in pairs(counts) do if (new[id] or 0) < c then Rec(id) end end
            end
            counts = new
        end
        local ev = CreateFrame("Frame")
        pcall(ev.RegisterEvent, ev, "BAG_UPDATE_DELAYED")
        pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
        ev:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_ENTERING_WORLD" then counts = nil end   -- (bags loading: counted fresh)
            ns.Safe("eating", ns.BagCountsChanged)
        end)
    end
    local foodInfo = {}
    local function FoodInfo(a)
        local sid = a and a.src and a.src.sid
        if not sid then return nil end
        local src = a.src
        local started = (src.ex and src.dur and src.dur > 0) and math.floor(src.ex - src.dur + 0.5) or 0
        local key = sid .. "@" .. started   -- (one meal: the same "Drink" can be another water next time)
        local c = foodInfo[key]
        if c and ((c.id and c.read) or GetTime() < c.retry) then return c end
        c = { retry = GetTime() + 20, tries = (c and c.tries or 0) + 1 }
        if not foodInfo[key] then
            local n = 0
            for _ in pairs(foodInfo) do n = n + 1 end
            if n > 40 then wipe(foodInfo) end
        end
        foodInfo[key] = c
        local C, I = C_Container, C_Item
        local want = type(src.name) == "string" and src.name:lower() or nil
        -- several items can share one spell (many waters cast the same "Drink"): the item you used just as it
        -- started wins, if it's one of them (or none is left: you ate the last one); else the first with that spell
        local bySid, byName = {}, {}
        if C and C.GetContainerNumSlots and I and I.GetItemSpell then
            for bag = 0, 4 do
                local okN, n = pcall(C.GetContainerNumSlots, bag)
                for slot = 1, (okN and N(n) or 0) do
                    local id = ns.SlotItem and ns.SlotItem(bag, slot)
                    if id and not bySid[id] and not byName[id] then
                        local okS, sname, spell = pcall(I.GetItemSpell, id)
                        if okS and N(spell) == sid then bySid[id] = true; bySid[#bySid + 1] = id
                        elseif okS and want and type(N(sname)) == "string" and N(sname):lower() == want then byName[id] = true end
                    end
                end
            end
        end
        -- the item that went down (or was used) as it started, if it casts this buff: that's the one
        local at = started > 0 and started or GetTime()
        for _, r in ipairs(ns.recentUsed or {}) do
            if not c.id and math.abs(at - r.at) < 6 then
                local okS, sname, spell = pcall(I and I.GetItemSpell or function() end, r.id)
                sname, spell = okS and N(sname), okS and N(spell)
                if spell == sid or bySid[r.id] or byName[r.id]
                        or (want and type(sname) == "string" and sname:lower() == want) then c.id = r.id end
            end
        end
        -- none of them casts this buff (a Well Fed food casts a spell of its own, and the "Food" buff comes from it):
        -- the newest food & drink item that went down (or was used) as it started
        if not c.id then
            local get = (I and I.GetItemInfoInstant) or GetItemInfoInstant
            for _, r in ipairs(ns.recentUsed or {}) do
                if not c.id and get and math.abs(at - r.at) < 6 then
                    local okI, _, _, _, _, _, classID, subID = pcall(get, r.id)
                    if okI and N(classID) == 0 and N(subID) == 5 then c.id = r.id end
                end
            end
        end
        local sure = c.id ~= nil
        if not c.id then c.id = bySid[1] end
        -- not sure yet (the bags tell a moment after it starts): looked at again shortly
        if not sure and GetTime() - at < 4 then c.unsure = true end
        local text = c.id and ns.ItemTooltipText and ns.ItemTooltipText(c.id)
        -- found, and its text read (or tried 5 times): kept; not loaded yet: again in 2 s
        if c.id then c.read = text ~= nil or c.tries >= 5; if not c.read then c.retry = GetTime() + 2 end end
        if c.unsure then c.read = false; c.retry = GetTime() + 0.5; c.tries = 0 end
        if c.id then
            c.name = ns.ItemName and ns.ItemName(c.id, nil)
            c.icon = ns.ItemIcon and ns.ItemIcon(c.id)
        end
        if not text and C_TooltipInfo and C_TooltipInfo.GetUnitAura and a.index then   -- the buff's own words
            local ok, data = pcall(C_TooltipInfo.GetUnitAura, "player", a.index, "HELPFUL")
            if ok and type(data) == "table" and not (issecretvalue and issecretvalue(data)) then
                local parts = {}
                for _, l in ipairs(type(data.lines) == "table" and data.lines or {}) do
                    local t = type(l) == "table" and l.leftText
                    if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then parts[#parts + 1] = t end
                end
                text = table.concat(parts, " ")
            end
        end
        text = type(text) == "string" and text:lower() or ""
        c.buff = text:find("well fed", 1, true) ~= nil or text:find("experience gained from kills", 1, true) ~= nil
            or text:find("experience from kills", 1, true) ~= nil
        return c
    end

    local function Find()
        local s = scan or Scan()
        local now = GetTime()
        local out = {}
        for _, a in ipairs(s.list) do
            local left = (a.ex and a.ex > 0) and math.max(0, a.ex - now) or nil   -- nil = no end
            out[#out + 1] = { kind = a.kind, index = a.index, icon = a.icon, left = left, dur = a.dur, src = a }
        end
        -- one Campfire tile, however many campfire buffs: the one with a clock (it renews each minute by the fire)
        local fire, keep = nil, {}
        for _, a in ipairs(out) do
            if a.kind == "fire" then
                if not fire or (a.left and not fire.left) then fire = a end
            else
                keep[#keep + 1] = a
            end
        end
        if fire then keep[#keep + 1] = fire end
        out = keep
        local wrAge = (s.wrEx and s.wrDur) and math.max(0, s.wrDur - (s.wrEx - now)) or nil
        local b = BagState(s.lying, s.wr, wrAge)
        if b then out[#out + 1] = b end
        -- a fire you lit here, when there's no Campfire buff to show
        local hasFire = false
        for _, a in ipairs(out) do if a.kind == "fire" then hasFire = true end end
        if not hasFire and s.nearFire and ns.CampFireLit then
            local ago = ns.CampFireLit()
            if ago then out[#out + 1] = { kind = "fire", lit = ago } end
        end
        return out
    end

    -- One icon per buff, like the classic drinking aura: the % above it, the seconds left big on it, and under it
    -- whether you'll be full (or where you'll end).
    local ICON = 46
    local function Big(fs, size)
        local font = fs:GetFont()
        if font then fs:SetFont(font, size, "OUTLINE") end
        fs:SetShadowOffset(0, 0)
    end
    local WATER, FOOD = "Interface\\Icons\\INV_Drink_18", "Interface\\Icons\\INV_Misc_Fork&Knife"   -- high-level water and food
    local function Tile(parent)
        local t = CreateFrame("Frame", nil, parent)
        t:SetSize(ICON, ICON)
        t.icon = t:CreateTexture(nil, "ARTWORK")
        t.icon:SetAllPoints()
        t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        -- how full you are, as a colour rising in the icon (blue mana, green health)
        t.fill = t:CreateTexture(nil, "ARTWORK", nil, 2)
        t.fill:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0)
        t.fill:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
        t.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        t.fill:SetHeight(1)
        t.fillTop = t:CreateTexture(nil, "ARTWORK", nil, 3)   -- a bright line on the surface
        t.fillTop:SetPoint("BOTTOMLEFT", t.fill, "TOPLEFT", 0, -1)
        t.fillTop:SetPoint("BOTTOMRIGHT", t.fill, "TOPRIGHT", 0, -1)
        t.fillTop:SetHeight(1)
        t.fillTop:SetTexture("Interface\\Buttons\\WHITE8X8")
        -- WoW Forever's gold edge, a little outside the icon
        t.frame = CreateFrame("Frame", nil, t)
        t.frame:SetPoint("TOPLEFT", -4, 4); t.frame:SetPoint("BOTTOMRIGHT", 4, -4)
        t.frame:SetFrameLevel(t:GetFrameLevel() + 1)
        if Backdrop(t.frame, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
                bgFile = nil }) then
            t.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
        end
        t.time = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        t.time:SetPoint("CENTER", t, "CENTER", 0, 0)
        Big(t.time, 17)
        t.pct = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        t.pct:SetPoint("BOTTOM", t, "TOP", 0, 6)
        Big(t.pct, 14)
        t.food = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- what it is, and Well Fed in 7s
        t.food:SetPoint("TOP", t, "BOTTOM", 0, -6)
        t.food:SetWidth(ICON + 44)
        t.food:SetWordWrap(false)   -- a long name ends in "…" (explicit lines still break)
        Big(t.food, 10)
        t.info = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t.info:SetPoint("TOP", t.food, "BOTTOM", 0, -2)
        Big(t.info, 10)
        -- a tick: "+151" rises from above the icon and fades, each time the food or drink gives (the game's own
        -- animation – no Lua per frame)
        t.tick = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        t.tick:SetPoint("BOTTOM", t, "TOP", 0, 6)
        Big(t.tick, 13)
        t.tick:SetAlpha(0)
        if t.tick.CreateAnimationGroup then
            -- from its spot it fades in and rises, then fades out up there – and stays gone (it doesn't drop back
            -- to its spot when the animation ends: that looked like "down again, then up")
            local ag = t.tick:CreateAnimationGroup()
            local show = ag:CreateAnimation("Alpha")
            show:SetFromAlpha(0); show:SetToAlpha(1); show:SetDuration(0.15)
            local up = ag:CreateAnimation("Translation")
            if up.SetOffset then up:SetOffset(0, 18) end
            up:SetDuration(0.9)
            if up.SetSmoothing then up:SetSmoothing("OUT") end
            local fade = ag:CreateAnimation("Alpha")
            fade:SetFromAlpha(1); fade:SetToAlpha(0)
            fade:SetStartDelay(0.5); fade:SetDuration(0.4)
            if ag.SetToFinalAlpha then ag:SetToFinalAlpha(true) end
            ag:SetScript("OnFinished", function() t.tick:SetAlpha(0) end)
            ag:SetScript("OnStop", function() t.tick:SetAlpha(0) end)
            t.tickAnim = ag
        end
        -- the fill when your health/mana can only be read by the game itself (hidden values): a status bar takes them
        t.bar = CreateFrame("StatusBar", nil, t)
        t.bar:SetAllPoints(t)
        t.bar:SetFrameLevel(t:GetFrameLevel())
        if t.bar.SetOrientation then t.bar:SetOrientation("VERTICAL") end
        t.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        t.bar:Hide()
        return t
    end

    local function Build()
        f = CreateFrame("Frame", "WatchXEating", UIParent)
        f:SetFrameStrata("MEDIUM")
        f:SetSize(ICON * 4 + 110, ICON + 40)
        f:SetClampedToScreen(true)
        f:SetMovable(true)
        f:EnableMouse(false)
        f:RegisterForDrag("LeftButton")
        LoadPoint(f, "eatPoint", { "CENTER", "CENTER", 0, -170 })
        f.rows = { Tile(f), Tile(f), Tile(f), Tile(f) }
        ns.MoveHover(f)
        f:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        f:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end
            SavePoint(self, "eatPoint")
        end)
        local t = 0
        local work = ns.Timed(function() ns.Safe("eating timer", Draw) end, "eating timer")
        f:SetScript("OnUpdate", function(self, elapsed)
            t = t + elapsed
            if t < (self.every or 0.1) then return end   -- tenths (eating, blinking) or a quarter second (camp)
            t = 0
            work()
        end)
        f:Hide()
    end

    -- Damage over time on you (debuffs with a clock): how many. Counted once per look at the auras.
    local function Dots()
        if scan and scan.dots then return scan.dots end
        local n = 0
        if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
            for i = 1, 40 do
                local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HARMFUL")
                if not ok or type(a) ~= "table" then break end
                local ex = N(a.expirationTime)
                if ex and ex > 0 then n = n + 1 end
            end
        end
        if scan then scan.dots = n end
        return n
    end
    -- The real change per second over the last few seconds (food minus whatever is hurting you).
    local function NetRate(s, cur)
        local now = GetTime()
        s.samples = s.samples or {}
        local list = s.samples
        list[#list + 1] = { now, cur }
        while #list > 2 and now - list[1][1] > 4 do table.remove(list, 1) end
        local first = list[1]
        if now - first[1] < 1.5 then return nil end
        return (cur - first[2]) / (now - first[1])
    end

    -- Where you'll end, when your numbers are hidden from addons: the game itself runs your % through a curve
    -- "now + gain, at most 100" (addons may not add to a hidden number). One curve per gain, made once.
    local endCurves = {}
    local function EndCurve(gain)
        gain = math.floor(gain + 0.5)
        if endCurves[gain] == nil then
            local ok, c = pcall(function()
                local c = C_CurveUtil.CreateCurve()
                if c.SetType and Enum and Enum.LuaCurveType then c:SetType(Enum.LuaCurveType.Linear) end
                c:AddPoint(0, gain)
                if gain < 100 then c:AddPoint(1 - gain / 100, 100) end
                c:AddPoint(1, 100)
                return c
            end)
            endCurves[gain] = ok and c or false
        end
        return endCurves[gain] or nil
    end

    -- One tile: the power it restores (health or mana), what's left of the buff, and how far it'll get you.
    local function Paint(r, a, what, label, color)
        local cur, max   -- (not "a and b or c": mana that can't be read must not turn into health)
        if what == "mp" then cur, max = N(UnitPower("player", 0)), N(UnitPowerMax("player", 0))
        else cur, max = N(UnitHealth("player")), N(UnitHealthMax("player")) end
        -- the food or drink itself: its icon, its name under the tile, and for buff food the 10 seconds until Well Fed
        local fi = a.src and FoodInfo(a)
        r.icon:SetTexture((fi and fi.icon) or (what == "mp" and WATER or FOOD))
        local foodLine = ""
        if fi and not (a.kind == "both" and what == "mp") then   -- (food & drink: said once, on the food)
            foodLine = fi.name and ("|cffdddddd" .. fi.name .. "|r") or ""
            local learned = db().fedFood and a.src.sid and db().fedFood[a.src.sid]
            if (fi.buff or learned) and a.dur and a.left then
                local ate = a.dur - a.left
                local fed = scan and scan.fedAt and scan.fedAt >= GetTime() - ate - 1   -- (it came while you ate this)
                local wait = (tonumber(learned) or 10) - ate
                local wf = (fed or wait <= 0) and "|cff40ff40Well Fed!|r" or ("|cffffd100Well Fed in " .. math.ceil(wait) .. "s|r")
                foodLine = foodLine ~= "" and (foodLine .. "\n" .. wf) or wf
            end
        end
        if r.foodLine ~= foodLine then r.foodLine = foodLine; r.food:SetText(foodLine) end
        r.time:SetText(a.left and ("%.1f"):format(a.left) or "")
        -- what the buff gives, from its own text (read once, then kept with it): per second, a tick, its interval
        local tk
        if a.src and a.index then
            local k = "tick" .. label
            if a.src[k] == nil then
                local ps, amount, period = RateFromText(a.index, label)
                a.src[k] = ps and { ps = ps, amount = amount, period = period } or false
            end
            tk = a.src[k] or nil
        end
        -- the tick over the icon: one "+N" per interval while it lasts
        local id = (a.src and (tostring(a.kind) .. label .. tostring(a.src.ex))) or a
        if r.tickFor ~= id then r.tickFor, r.nextTick = id, nil end
        local tickY = (cur and max and max > 0) and 24 or 6
        if r.tick and r.tickY ~= tickY then
            r.tickY = tickY
            r.tick:ClearAllPoints()
            r.tick:SetPoint("BOTTOM", r, "TOP", 0, tickY)
        end
        if tk and a.left and a.left > 0 and r.tick then
            local now = GetTime()
            if not r.nextTick or now >= r.nextTick then
                r.nextTick = (r.nextTick and now - r.nextTick < tk.period) and (r.nextTick + tk.period) or (now + tk.period)
                r.tick:SetText(color .. "+" .. Short(tk.amount) .. "|r")
                if r.tickAnim then r.tickAnim:Stop(); r.tick:SetAlpha(1); r.tickAnim:Play()   -- (it fades itself in)
                else r.tick:SetAlpha(1) end
            end
        end
        if r.bar then r.bar:Hide() end
        if not (cur and max and max > 0) then
            -- your health / mana can't be read here: what's still to come, from the buff's own words – and the fill
            -- and % as far as the game shows hidden values itself
            r.pct:SetText(""); r.fill:Hide(); r.fillTop:Hide()
            local rawCur, rawMax
            if what == "mp" then rawCur, rawMax = UnitPower("player", 0), UnitPowerMax("player", 0)
            else rawCur, rawMax = UnitHealth("player"), UnitHealthMax("player") end
            if r.bar and rawCur ~= nil and rawMax ~= nil
                    and pcall(r.bar.SetMinMaxValues, r.bar, 0, rawMax) and pcall(r.bar.SetValue, r.bar, rawCur) then
                if what == "mp" then r.bar:SetStatusBarColor(0.15, 0.45, 1, 0.45) else r.bar:SetStatusBarColor(0.15, 0.8, 0.2, 0.45) end
                r.bar:Show()
            end
            local pf = (what == "mp") and UnitPowerPercent or UnitHealthPercent
            local scale = CurveConstants and CurveConstants.ScaleTo100
            local function P(curve)   -- your % through a curve (a hidden number the game can show)
                if what == "mp" then return pf("player", 0, false, curve) end
                return pf("player", false, curve)
            end
            -- what the rest of the buff gives, as % of your maximum (the maximum may be readable when the value isn't)
            local maxR = N(rawMax)
            local gain = (tk and a.left and maxR and maxR > 0) and math.min(100, tk.ps * a.left / maxR * 100) or nil
            local pctShown = false
            if pf and scale then
                -- "26% » 95%": now, and where you'll be when it's done; else "26% +69%"; else just "26%"
                local curve = gain and EndCurve(gain)
                pctShown = (curve and pcall(function()
                        r.pct:SetFormattedText(color .. "%d%%|r |cffcccccc»|r " .. color .. "%d%%|r", P(scale), P(curve))
                    end))
                    or (gain and pcall(function()
                        r.pct:SetFormattedText(color .. "%d%%|r |cffcccccc+" .. math.floor(gain + 0.5) .. "%%|r", P(scale))
                    end))
                    or pcall(function() r.pct:SetFormattedText(color .. "%d%%|r", P(scale)) end)
            end
            -- the tick over the %, when the game could show it
            local y = pctShown and 24 or 6
            if r.tick and r.tickY ~= y then r.tickY = y; r.tick:ClearAllPoints(); r.tick:SetPoint("BOTTOM", r, "TOP", 0, y) end
            r.info:SetText("")   -- (the % and the tick say it; a line under each icon only crowded them)
            return
        end
        r.pct:SetText(color .. math.floor(cur / max * 100 + 0.5) .. "%|r")   -- (with where you'll end, below)
        local fr, fg, fb = (what == "mp") and 0.15 or 0.15, (what == "mp") and 0.45 or 0.8, (what == "mp") and 1 or 0.2
        r.fill:SetVertexColor(fr, fg, fb, 0.45)
        r.fillTop:SetVertexColor(fr + 0.4, fg + 0.3, fb, 0.9)
        r.fill:SetHeight(math.max(1, ICON * math.min(1, cur / max)))
        r.fill:Show(); r.fillTop:Show()
        local s = seen[what]
        if not s then s = { v = cur, t = GetTime() }; seen[what] = s end
        if cur < s.v then s.v, s.t = cur, GetTime() end   -- took damage / cast: measure from here
        -- per second ("X over Y sec" is divided already); read from the buff's text once, then kept with it
        local rate = tk and tk.ps
        if not rate and not a.src and a.index then rate = RateFromText(a.index, label) end
        if not rate and GetTime() - s.t >= 2 then rate = (cur - s.v) / (GetTime() - s.t) end
        local missing = max - cur
        -- eating with damage over time on you: will the food keep you alive?
        local dots = what == "hp" and Dots() or 0
        local net = what == "hp" and NetRate(s, cur) or nil
        r.danger = nil
        if dots > 0 and a.left then
            local tag = "|cffaaaaaa" .. dots .. (dots == 1 and " debuff" or " debuffs") .. "|r  "
            if not net then
                r.info:SetText(tag .. "|cffccccccchecking...|r")
            elseif net < 0 then
                local deadIn = cur / -net
                if deadIn < a.left then
                    r.danger = true
                    r.info:SetText(tag .. "|cffff3030dies in " .. math.ceil(deadIn) .. "s!|r")
                else
                    r.info:SetText(tag .. ("|cffff8040%d/s · ends at %d%%|r"):format(math.floor(net), math.max(0, math.floor((cur + net * a.left) / max * 100))))
                end
            else
                local fullIn = net > 0 and missing / net or math.huge
                r.info:SetText(tag .. "|cff40ff40survives|r " .. (fullIn <= a.left and ("|cff40ff40· full in " .. math.ceil(fullIn) .. "s|r")
                    or ("|cffcccccc· ends at " .. math.min(100, math.floor((cur + net * a.left) / max * 100)) .. "%|r")))
            end
            return
        end
        -- now » where you'll be when it's done (or full)
        if rate and rate > 0 and a.left and missing > 0 then
            local endPct = math.min(100, math.floor((cur + rate * a.left) / max * 100))
            r.pct:SetText(color .. math.floor(cur / max * 100 + 0.5) .. "%|r |cffcccccc»|r " .. color .. endPct .. "%|r")
        end
        if missing <= 0 then
            r.info:SetText("|cff40ff40full|r")
        elseif rate and rate > 0 and a.left and missing / rate <= a.left then
            r.info:SetText("|cff40ff40full in " .. math.ceil(missing / rate) .. "s|r")
        else
            r.info:SetText("")
        end
    end

    local BAGICON, FIREICON = "Interface\\Icons\\INV_Misc_Bag_08", "Interface\\Icons\\Spell_Fire_Fire"
    local function PaintCamp(r, a)
        if r.foodLine ~= "" then r.foodLine = ""; r.food:SetText("") end   -- (the tile may have shown a food before)
        r.fill:Hide(); r.fillTop:Hide()
        r:SetAlpha(1)
        if a.kind == "bag" and a.done then
            r.icon:SetTexture((ns.ItemIcon and ns.ItemIcon(211527)) or BAGICON)
            r.pct:SetText("|cff40ff403/3|r")
            r.time:SetText("|cff40ff40OK|r")
            r.info:SetText("|cff40ff40get up!|r")
            r:SetAlpha(0.35 + 0.65 * math.abs(math.sin(GetTime() * 4)))   -- blinks until you get up
        elseif a.kind == "bag" then
            r.icon:SetTexture((ns.ItemIcon and ns.ItemIcon(211527)) or BAGICON)
            r.pct:SetText("|cffffd100" .. a.stacks .. "/3|r")
            r.time:SetText(tostring(math.ceil(a.left)))
            r.info:SetText(("|cffccccccfull in %d:%02d|r"):format(math.floor(a.full / 60), math.floor(a.full % 60)))
        else
            r.icon:SetTexture(a.icon or FIREICON)
            r.pct:SetText("|cffff9030Campfire|r")
            if a.lit then   -- one you lit: how long ago
                r.time:SetText(a.lit >= 60 and (math.floor(a.lit / 60) .. "m") or tostring(math.floor(a.lit)))
                r.info:SetText("|cffcccccclit " .. (a.lit >= 60 and (math.floor(a.lit / 60) .. " min") or (math.floor(a.lit) .. " s")) .. " ago|r")
            elseif a.left then
                local l = a.left
                r.time:SetText(l >= 60 and (math.floor(l / 60) .. "m") or tostring(math.ceil(l)))
                r.info:SetText("|cffccccccby the fire|r")
            else
                r.time:SetText("")
                r.info:SetText("|cffccccccby the fire|r")
            end
        end
    end

    function Draw()
        if not ns.db then return end
        if db().eatTimer == false and not moving then
            if f then f:Hide() end
            if ft then ft:Hide() end   -- (the "drag to move" label goes with it when you lock)
            return
        end
        local list = Find()
        if #list == 0 and not moving then
            wipe(seen)
            if f then f:Hide() end
            if ft then ft:Hide() end
            return
        end
        if not f then Build() end
        local lines = {}
        for _, a in ipairs(list) do   -- drink first (the one you sit for), then food
            if a.kind == "mp" or a.kind == "both" then lines[#lines + 1] = { a, "mp", "mana", "|cff4da6ff" } end
        end
        for _, a in ipairs(list) do
            if a.kind == "hp" or a.kind == "both" then lines[#lines + 1] = { a, "hp", "health", "|cff40ff40" } end
        end
        for _, a in ipairs(list) do   -- the camp: the sleeping bag's next stack, the fire's time
            if a.kind == "bag" or a.kind == "fire" then lines[#lines + 1] = { a, "camp" } end
        end
        if #lines == 0 and moving then   -- unlocked: an example to place it by
            lines[1] = { { left = 20.2 }, "mp", "mana", "|cff4da6ff" }
        end
        local n = math.min(#f.rows, #lines)
        for i, r in ipairs(f.rows) do
            local l = lines[i]
            if l then
                if l[2] == "camp" then PaintCamp(r, l[1]) else
                    r:SetAlpha(1)
                    Paint(r, l[1], l[2], l[3], l[4])
                    if r.danger then r:SetAlpha(0.35 + 0.65 * math.abs(math.sin(GetTime() * 6))) end
                end
                local x = (i - (n + 1) / 2) * (ICON + 48)   -- (just room for "100% » 100%" over each, side by side)
                if r.x ~= x then r.x = x; r:ClearAllPoints(); r:SetPoint("CENTER", f, "CENTER", x, 0) end
                r:Show()
            else
                r:Hide()
            end
        end
        -- the tick: tenths while eating or drinking (and for blinking), else a quarter second is plenty
        local quick = false
        for i = 1, n do
            local l = lines[i]
            if l[2] ~= "camp" or l[1].done or f.rows[i].danger then quick = true end
        end
        f.every = quick and 0.1 or 0.25
        f:EnableMouse(moving and true or false)
        f:Show()
        if moving then
            ft = ft or MakeLabel("WatchXEatingLabel")
            ft:Set(f, "|cffffd100Eating, drinking & camp|r · drag to move")
        elseif ft then
            ft:Hide()
        end
    end
    function ns.RefreshEating() scan = nil; Draw() end   -- a fresh look at the buffs, drawn now
    function ns.EatingMove() ns.RefreshEating() end

    -- Your buffs changed: looked at again on the next tick – or, while nothing shows, once a moment later (a burst
    -- of aura changes in a fight is one look, not dozens).
    local ev, waiting = CreateFrame("Frame"), false
    if not pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") then ev:RegisterEvent("UNIT_AURA") end
    ev:SetScript("OnEvent", function(_, _, unit)
        if unit ~= "player" then return end
        scan = nil
        if (f and f:IsShown()) or waiting or not C_Timer then return end
        waiting = true
        C_Timer.After(0.2, function() waiting = false; ns.Safe("eating timer", Draw) end)
    end)
end)() end

-- Settings > WatchX > XP boosts
local levelPage
function ns.OpenLevelSettings() ns.OpenWindow("level") end

function ns.BuildLevelSettings()
    local page = CreateFrame("Frame", "WatchXLevelOptions", UIParent)
    page.name, page.parent = "XP boosts", "WatchX"
    page:Hide()
    local L, W = 20, 560
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("XP boosts")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("what gives you extra XP, and what you're missing  ·  until level " .. ns.MaxLevel())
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
    check("Show the XP boosts icons", "on every character below level " .. ns.MaxLevel(),
        function() return db().levelHelper ~= false end, function(v) db().levelHelper = v end)
    check("Only what's missing", "hides what you have and the grey tips (and the icons when all is set)",
        function() return db().levelMissing == true end, function(v) db().levelMissing = v end)
    check("Flash what's missing", "the missing icons pulse red",
        function() return db().levelFlash ~= false end, function(v) db().levelFlash = v end)
    check("Warn when a boost runs out", "mid-screen + sound: Well Fed, Well-Rested, tent and bag ready again",
        function() return db().levelWarn ~= false end, function(v) db().levelWarn = v end)
    check("Warnings in cities and inns too", "off: quiet while you're resting in town",
        function() return db().warnInCity == true end, function(v) db().warnInCity = v end)
    check("XP bar", "under the icons: XP, rested, quests, time this level, when you'll level",
        function() return db().xpBar ~= false end, function(v) db().xpBar = v; ns.RefreshXPBar() end)
    check("XP bar between the mini bar and the Enemies list", "just level and %, same width – the rest when you hover it",
        function() return db().xpBarAttach ~= false end,
        function(v) db().xpBarAttach = v; ns.RefreshXPBar(); if ns.AttachNearby then ns.AttachNearby() end end)
    check("Quests on the game's XP bar", "the one at the bottom: ready to hand in (gold), in progress (faint) – and WatchX's lines when you hover it",
        function() return db().blizzXPBar ~= false end, function(v) db().blizzXPBar = v; ns.RefreshXPBar() end)
    check("XP an hour on the XP bar", "Shift-click the bar: count again from now (to see what a farming spot gives)",
        function() return db().xpRateOnBar ~= false end, function(v) db().xpRateOnBar = v; ns.RefreshXPBar() end)
    check("Hide in combat", "the icons (the XP bar stays)",
        function() return db().levelHideCombat ~= false end, function(v) db().levelHideCombat = v end)
    check("Hide in dungeons and raids", nil,
        function() return db().levelHideInstance == true end, function(v) db().levelHideInstance = v end)
    y = y - 16
    local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
    help:SetWidth(W)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "|cffffd100WHAT IT CHECKS|r",
        "|cffaaaaaa•|r  |cffffd100Camp Tent|r – at a campfire, tops rested up to 5% of a level. Then |cffffd100Boosted Rest|r: 1 hour wait.",
        "|cffaaaaaa•|r  |cffffd100Well Fed|r – XP food, +5% kill XP for about 15 minutes. Gone when you die.",
        "|cffaaaaaa•|r  |cffffd100XP food|r – food whose tooltip says \"Experience gained from kills is increased\". None left: a warning.",
        "|cffaaaaaa•|r  |cffffd100Cozy Sleeping Bag|r – lie on it: +1% XP a minute, up to +3%. A quest chain from level 14."
            .. " At 3/3, once it's ready again, lying on it sets the timer back to 2 hours (it turns yellow).",
        "|cffaaaaaa•|r  |cffffd100Camp Benefits|r – sit a minute by a campfire: a little fire on the \"+%\" box; hover it for what the camp gave you (Fish Bowl, Camp Chair …) and the time left.",
        "",
        "Border: |cff40ff40green|r you have it    |cffff6060red|r missing    |cffffd100yellow|r soon or running out    "
            .. "|cffaaaaaagrey|r worth getting",
        "The clock under an icon is the time left, the number on it how many you carry. When something runs out "
            .. "you get a warning mid-screen. Hover an icon for what it is and how to get it. The numbers come from the "
            .. "Forever guides and may change.",
        "",
        "|cffffd100CLICKS|r",
        "|cffaaaaaa•|r  |cffffd100Hover|r an icon: everything you can use for it pops up in a column above it – your XP food, "
            .. "campfires, tent and other camp features. Click one to use it now (right-click: just pick it).",
        "|cffaaaaaa•|r  |cffffd100Click|r an icon: eat the food or use the sleeping bag. The camp icon puts the campfire down "
            .. "first (unless there's one close by) – click again for your tent or the camp feature you picked.",
        "Not in combat: the icons hide just before a fight and come back after it.",
        "",
        "|cff808080/wx xp – the icons on or off|r",
    }, "\n"))
    page:SetScript("OnShow", function() for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end end)
    levelPage = page
    page.contentH = -y + (help:GetStringHeight() or 500) + 40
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
    local L, W = 20, 560
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Buff warnings")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("a warning before a buff runs out, and when it has")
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
        local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, y)
        h:SetText(text)
        h:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
        local line = page:CreateTexture(nil, "ARTWORK")
        line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.3)
        line:SetHeight(1)
        line:SetPoint("LEFT", h, "RIGHT", 8, 0)
        line:SetPoint("RIGHT", page, "TOPLEFT", L + W, 0)
        y = y - 20
    end
    local function groups() local d = db(); if type(d.buffGroups) ~= "table" then d.buffGroups = {} end return d.buffGroups end

    check("Buff warnings", "mid-screen + sound + chat, also in combat",
        function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end)
    check("Also in cities and inns", "off: quiet while you're resting in town (same as on the XP boosts page)",
        function() return db().warnInCity == true end, function(v) db().warnInCity = v end)
    -- warn [-] 1:00 [+] before it runs out
    local soonLab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    soonLab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 2, y - 4)
    soonLab:SetText("Warn before it runs out")
    local soonVal
    local function stepSoon(dir)
        local cur, at = tonumber(db().buffSoon) or 60, 1
        for i, v in ipairs(BUFF_SOON) do if v <= cur then at = i end end
        at = math.max(1, math.min(#BUFF_SOON, at + dir))
        db().buffSoon = BUFF_SOON[at]
        Refresh()
    end
    local sminus = FlatButton(page, "-", 22, 20, function() stepSoon(-1) end)
    sminus:SetPoint("TOPLEFT", page, "TOPLEFT", L + 180, y - 1)
    soonVal = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    soonVal:SetPoint("LEFT", sminus, "RIGHT", 6, 0)
    soonVal:SetWidth(36)
    local splus = FlatButton(page, "+", 22, 20, function() stepSoon(1) end)
    splus:SetPoint("LEFT", soonVal, "RIGHT", 6, 0)
    local soonHint = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    soonHint:SetPoint("LEFT", splus, "RIGHT", 8, 0)
    soonHint:SetText("off = only when it's gone")
    y = y - 28
    check("Warn when it has run out", nil,
        function() return db().buffGone ~= false end, function(v) db().buffGone = v end)
    local test = Button(page, "Test", 70, 22, function() ns.BuffTest() end)
    test:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
    y = y - 30

    heading("WHAT TO WATCH")
    check("Underwater breathing", "Water Breathing, Unending Breath, the elixirs and potions",
        function() return groups().breath ~= false end, function(v) groups().breath = v end)
    check("Potions, elixirs, flasks and scrolls", "anything you used from your bags, 1 min or longer",
        function() return groups().consumables ~= false end, function(v) groups().consumables = v end)
    check("Your own buffs", "armors, shields, Inner Fire … (5 min or longer)",
        function() return groups().own == true end, function(v) groups().own = v end)
    check("Buffs from others", "Fortitude, Arcane Intellect, Mark of the Wild … (5 min or longer)",
        function() return groups().others == true end, function(v) groups().others = v end)

    heading("YOUR OWN LIST")
    local eb = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
    eb:SetSize(220, 20)
    eb:SetPoint("TOPLEFT", page, "TOPLEFT", L + 6, y)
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
    local add = Button(page, "Add", 60, 22, go)
    add:SetPoint("LEFT", eb, "RIGHT", 6, 0)

    -- "From my buffs": the buffs you have now – click one to put it on (or take it off) your list
    local pick
    local function OpenPick(owner)
        if pick and pick:IsShown() then pick:Hide() return end
        if InCombatLockdown() then ns.Print("Your buffs can't be read in combat – try again after the fight.") return end
        if not pick then
            pick = CreateFrame("Frame", nil, page)
            pick:SetFrameStrata("DIALOG")
            pick:SetWidth(230)
            Flat(pick)
            pick:EnableMouse(true)
            pick.title = pick:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            pick.title:SetPoint("TOPLEFT", pick, "TOPLEFT", 8, -6)
            pick.title:SetText("Click a buff to watch it")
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
                    local hl = r:CreateTexture(nil, "HIGHLIGHT")
                    hl:SetAllPoints()
                    hl:SetColorTexture(1, 1, 1, 0.12)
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
                    .. (g and "  |cff808080(watched already)|r" or "")
                    .. ((a.dur or 0) > 0 and "" or "  |cff808080(no time limit)|r"))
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
        pick:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
        pick:Show()
    end
    local mine
    mine = Button(page, "From my buffs", 120, 22, function() OpenPick(mine) end)
    mine:SetPoint("LEFT", add, "RIGHT", 6, 0)
    y = y - 30

    -- the list: two columns, a red x to take one off
    local rows = {}
    for i = 1, BUFF_LIST_ROWS do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local r = CreateFrame("Frame", nil, page)
        r:SetSize(260, 20)
        r:SetPoint("TOPLEFT", page, "TOPLEFT", L + col * 275, y - row * 22)
        local bg = r:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(1, 1, 1, 0.04)
        r.del = FlatButton(r, "|cffff6060x|r", 18, 18, function(self)
            ns.RemoveBuffWatch(self:GetParent().index)
            Refresh()
        end)
        r.del:SetPoint("RIGHT", r, "RIGHT", -1, 0)
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("LEFT", r, "LEFT", 6, 0)
        r.text:SetPoint("RIGHT", r.del, "LEFT", -4, 0)
        r.text:SetJustifyH("LEFT")
        r.text:SetWordWrap(false)
        r:Hide()
        rows[i] = r
    end
    local empty = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    empty:SetPoint("TOPLEFT", page, "TOPLEFT", L + 2, y - 3)
    empty:SetText("Nothing yet – type a buff's name above, or pick one of yours.")
    local more = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    more:SetPoint("TOPLEFT", page, "TOPLEFT", L + 2, y - (BUFF_LIST_ROWS / 2) * 22 - 2)
    y = y - (BUFF_LIST_ROWS / 2) * 22 - 22

    local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
    help:SetWidth(W)
    help:SetJustifyH("LEFT")
    help:SetSpacing(3)
    help:SetText(table.concat({
        "|cffaaaaaaThe name as it shows on the buff (any case), or its spell ID. The list is the same for all profiles. "
            .. "Your buffs can't be seen in combat on Forever: in a fight it goes by the clock, so a buff renewed mid-fight "
            .. "may get a warning it didn't need. A buff you click off or that's dispelled gives no warning.|r",
        "|cff808080/wx buffs – this page   ·   /wx buffs <name> – add one   ·   /wx buffs test – a test warning|r",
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
                r.text:SetText(id and ((ns.SpellName and ns.SpellName(id) or ("Spell " .. id)) .. "  |cff808080#" .. id .. "|r") or tostring(c))
                r:Show()
            else
                r:Hide()
            end
        end
        empty:SetShown(#list == 0)
        more:SetText(#list > BUFF_LIST_ROWS and ("+" .. (#list - BUFF_LIST_ROWS) .. " more (take some off to see them)") or "")
    end
    page:SetScript("OnShow", function() Refresh() end)
    page:SetScript("OnHide", function() if pick then pick:Hide() end end)
    buffPage = page
    page.contentH = -y + (help:GetStringHeight() or 120) + 40
    ns.AddTab("buffs", page, true)
end
end

-- What's in a bag slot: item ID, name, how many. GetContainerItemInfo first (what the XP food scan uses and WoW
-- Forever has), GetContainerItemID as a fallback. Hidden values (secrets) count as nothing.
function ns.SlotItem(bag, slot)
    local C = C_Container
    if not C then return nil end
    local function P(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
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

-- ---------------------------------------------------------------- rebuff icons (WatchX > Rebuff icons)
-- Your own buffs to keep up (per class: Ice Armor on a mage, Battle Shout on a warrior …): an icon for each one you're
-- missing, pulsing; click it to cast it on yourself. A line may hold alternatives – "Arcane Intellect / Arcane
-- Brilliance": any of them counts, the first is cast. Spells you don't know are left out. In a row or a column.
-- The icons are secure buttons (they cast): they're laid out out of combat only – your buffs can't be read in a
-- fight on Forever anyway, so in a fight they stay as they were. Read again only when your buffs change.
do (function()
    local ICON, GAP, PAD, TIME_H = 32, 8, 6, 13   -- (TIME_H: the time under each icon, like the game's buffs)
    local f, label
    local function ClassKey() local _, c = UnitClass("player"); return type(c) == "string" and c or "ANY" end
    function ns.RebuffList()
        local d = db()
        if type(d.rebuff) ~= "table" then d.rebuff = {} end
        local k = ClassKey()
        if type(d.rebuff[k]) ~= "table" then d.rebuff[k] = {} end
        local list = d.rebuff[k]
        if ns.FixRebuffLines and not list.fixed then list.fixed = true; ns.FixRebuffLines(list) end
        return list
    end
    local function Names(line)   -- "A / B" -> { "A", "B" }
        local t = {}
        for part in tostring(line):gmatch("[^/]+") do
            part = part:match("^%s*(.-)%s*$")
            if part ~= "" then t[#t + 1] = part end
        end
        return t
    end
    local function SpellIcon(name)
        local get = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
        if not get then return nil end
        local ok, t = pcall(get, name)
        if ok and (type(t) == "number" or type(t) == "string") and not (issecretvalue and issecretvalue(t)) then return t end
    end
    local function Known(name)   -- in your spellbook (a name only finds spells you have)
        if C_Spell and C_Spell.GetSpellInfo then
            local ok, i = pcall(C_Spell.GetSpellInfo, name)
            if ok and type(i) == "table" then return true end
        end
        if GetSpellInfo then
            local ok, n = pcall(GetSpellInfo, name)
            if ok and n then return true end
        end
        return false
    end

    -- Weapon lines: "Main hand: Instant Poison / Deadly Poison" (or "Off hand: …"). Poisons, oils and stones are
    -- weapon enchants, not buffs: missing when the weapon has none. Click: the first that you have – a spell you know
    -- (a shaman's Windfury Weapon) is cast, an item in your bags (any rank: "Instant Poison" finds "Instant Poison
    -- VI", the highest) is put on that weapon. The off hand only counts with a weapon there (not a shield).
    local function WeaponLine(line)
        local l = tostring(line):lower()
        local rest = tostring(line):match("^%s*[Mm]ain[%s%-]*[Hh]and%s*:%s*(.+)$")
        if rest then return 16, rest end
        rest = tostring(line):match("^%s*[Oo]ff[%s%-]*[Hh]and%s*:%s*(.+)$")
        if rest then return 17, rest end
    end
    local function Plain0(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local function HasWeapon(slot)
        local id = Plain0(GetInventoryItemID and GetInventoryItemID("player", slot))
        if not id then return false end
        if slot == 16 then return true end
        local get = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
        local ok, _, _, _, _, _, classID = pcall(get or function() end, id)
        return ok and classID == 2   -- (2 = a weapon; a shield or an off-hand item has no enchant to put on)
    end
    local function WeaponEnchanted(slot)   -- true / false / nil (can't tell), and the seconds left
        if not GetWeaponEnchantInfo then return nil end
        local ok, mh, mhMs, mhCh, _, oh, ohMs, ohCh = pcall(GetWeaponEnchantInfo)
        if not ok then return nil end
        local v = Plain0(slot == 16 and mh or oh)
        if v == nil then return nil end
        local ms = tonumber(Plain0(slot == 16 and mhMs or ohMs))
        local ch = tonumber(Plain0(slot == 16 and mhCh or ohCh))
        return v and true or false, ms and ms / 1000 or nil, (ch and ch > 0) and ch or nil
    end
    -- what's on the weapon: its tooltip has a green line "Instant Poison (29 min)" – the name before the brackets
    local function EnchantName(slot)
        local T = C_TooltipInfo
        if not (T and T.GetInventoryItem) then return nil end
        local ok, data = pcall(T.GetInventoryItem, "player", slot)
        if not ok or type(data) ~= "table" or (issecretvalue and issecretvalue(data)) then return nil end
        for _, line in ipairs(type(data.lines) == "table" and data.lines or {}) do
            local t = type(line) == "table" and Plain0(line.leftText)
            if type(t) == "string" then
                local name = t:match("^(.-)%s*%(%d+%s*[mins]+%.?%)") or t:match("^(.-)%s*%(%d+%s*charges?%)")
                if name and name ~= "" then return name end
            end
        end
    end
    -- Every poison, oil and stone in your bags – found by its text ("Coats a weapon with poison …", "… applied to a
    -- weapon"), so all of WoW Forever's, whatever they're called; each rank its own. Read again when your bags change.
    local weaponItem = {}   -- itemID -> true / false (its text, read once)
    local weaponLevel = {}  -- itemID -> the level it needs ("Requires Level 28"): tells ranks with the same name apart
    local weaponTries = {}  -- itemID -> how often its text came without its "Use:" line (not loaded yet)
    local unread = false     -- an item's text wasn't there yet: the bags are looked at again in a moment
    -- by name too, in case its text isn't loaded: "… Poison", "… Oil", "… Sharpening Stone", "… Weightstone"
    local function WeaponByName(name)
        local n = type(name) == "string" and name:lower() or ""
        if n:find("elixir", 1, true) or n:find("potion", 1, true) or n:find("resist", 1, true) or n:find("gland", 1, true)
            or n:find("sac", 1, true) or n:find("recipe", 1, true) or n:find("formula", 1, true) then return false end
        n = n:gsub("%s+[ivx]+$", "")
        return n:find("poison$") or n:find("wizard oil$") or n:find("mana oil$") or n:find("weapon oil$")
            or n:find("sharpening stone$") or n:find("weightstone$") or false
    end
    local function HasUseSpell(id)
        local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
        if not get then return false end
        local ok, n, sid = pcall(get, id)
        return ok and (Plain0(n) ~= nil or Plain0(sid) ~= nil)
    end
    local function IsWeaponItem(id, bag, slot, name)
        local c = weaponItem[id]
        if c ~= nil then return c end
        local text = ns.ItemTooltipText and ns.ItemTooltipText(id, bag, slot)
        if type(text) ~= "string" then
            if WeaponByName(name) then return true end   -- (not kept: its text is read when it's there)
            unread = true
            return false
        end
        local l = text:lower()
        c = (l:find("coats a weapon", 1, true) or l:find("coats your weapon", 1, true)
            or (l:find("weapon", 1, true) and (l:find("sharpen", 1, true) or l:find("oil", 1, true)
                or l:find("weightstone", 1, true) or l:find("applied to", 1, true)))) and true or false
        weaponLevel[id] = tonumber(text:match("[Rr]equires [Ll]evel (%d+)")) or weaponLevel[id]
        -- its "Use:" line can come a moment after the rest: not kept yet (a few tries) – by its name meanwhile
        local byName = WeaponByName(name) and true or false
        if not c and not l:find("use:", 1, true) and (byName or HasUseSpell(id)) and (weaponTries[id] or 0) < 3 then
            weaponTries[id] = (weaponTries[id] or 0) + 1
            unread = true
            return byName
        end
        c = c or byName
        weaponItem[id] = c
        return c
    end
    local function ItemLevelOf(id)
        if weaponLevel[id] then return weaponLevel[id] end
        local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if not get then return nil end
        local ok, _, _, _, ilvl, req = pcall(get, id)
        req, ilvl = ok and tonumber(Plain0(req)), ok and tonumber(Plain0(ilvl))
        if req and req > 0 then weaponLevel[id] = req return req end
        return ilvl
    end
    local bagWeapon, bagWeaponDirty = {}, true
    -- WoW Forever's poisons have no rank in their name (every Instant Poison is "Instant Poison"): each kind in
    -- your bags is shown with the level it needs, and put on by its item ID – the one you picked, not any of them
    local function BagWeaponItems()
        if not bagWeaponDirty then return bagWeapon end
        bagWeaponDirty = false
        wipe(bagWeapon)
        local C = C_Container
        if not (C and C.GetContainerNumSlots) then return bagWeapon end
        local byID = {}
        unread = false
        local lastBag = math.max(4, tonumber(NUM_TOTAL_EQUIPPED_BAG_SLOTS) or 4)   -- (the reagent bag too)
        for bag = 0, lastBag do
            local okN, n = pcall(C.GetContainerNumSlots, bag)
            for slot = 1, (okN and tonumber(Plain0(n)) or 0) do
                local id, name, count = ns.SlotItem(bag, slot)
                if id then
                    local e = byID[id]
                    if e then e.count = (e.count or 0) + (count or 1)
                    else
                        name = type(name) == "string" and name or (ns.ItemName and ns.ItemName(id, nil))
                        if type(name) == "string" and IsWeaponItem(id, bag, slot, name) then
                            ns.weaponItemByName = ns.weaponItemByName or {}
                            local known = ns.weaponItemByName[name:lower()]
                            e = { id = id, name = name, count = count or 1, level = ItemLevelOf(id) }
                            -- (the icon for what's on: the highest of that name)
                            if not known or (ItemLevelOf(known) or 0) < (e.level or 0) then ns.weaponItemByName[name:lower()] = id end
                            byID[id] = e
                            bagWeapon[#bagWeapon + 1] = e
                        end
                    end
                end
            end
        end
        table.sort(bagWeapon, function(a, b)
            if a.name ~= b.name then return a.name < b.name end
            return (a.level or 0) > (b.level or 0) or ((a.level or 0) == (b.level or 0) and a.id > b.id)
        end)
        -- the level it needs after the name: ranks with the same name told apart (highest first)
        for _, e in ipairs(bagWeapon) do
            e.label = e.level and (e.name .. " |cffaaaaaa(lvl " .. e.level .. ")|r") or e.name
        end
        if unread and C_Timer then   -- some text not loaded yet: again in 2 s
            C_Timer.After(2, function() bagWeaponDirty = true; ns.Safe("rebuff icons", ns.RefreshRebuff) end)
        end
        return bagWeapon
    end
    function ns.RebuffBagsChanged() bagWeaponDirty = true end

    -- A poison, oil or stone typed as a buff ("Instant Poison IV"): it goes on a weapon – made a weapon line, any
    -- rank ("Main hand: Instant Poison"); the main hand first, then the off hand.
    local WEAPON_ITEM = { "poison", "wizard oil", "mana oil", "sharpening stone", "weightstone", "weapon oil" }
    local function WeaponItemName(text)
        local l = tostring(text):lower()
        for _, w in ipairs(WEAPON_ITEM) do if l:find(w, 1, true) then return true end end
        return false
    end
    local function NoRank(text) return (tostring(text):gsub("%s+[IVX]+%s*$", "")) end
    -- every rogue poison: a weapon line holds them all, and you pick the one it uses (right-click the icon)
    local POISONS = { "Instant Poison", "Deadly Poison", "Wound Poison", "Crippling Poison", "Mind-numbing Poison" }
    -- returns the line and the one you typed (to pick it)
    function ns.WeaponLineFor(list, text)
        if WeaponLine(text) or not WeaponItemName(text) or Known(text) then return nil end
        local mh, oh = false, false
        for _, l in ipairs(list) do
            local slot = WeaponLine(l)
            if slot == 16 then mh = true elseif slot == 17 then oh = true end
        end
        local base = NoRank(text)
        local names = { base }
        if base:lower():find("poison", 1, true) then
            for _, p in ipairs(POISONS) do if p:lower() ~= base:lower() then names[#names + 1] = p end end
        end
        return ((mh and not oh) and "Off hand: " or "Main hand: ") .. table.concat(names, " / "), tostring(text)   -- (the rank you typed is the pick)
    end
    function ns.RebuffPick(line, base, id)
        local d = db()
        if type(d.rebuffPick) ~= "table" then d.rebuffPick = {} end
        if type(d.rebuffPickID) ~= "table" then d.rebuffPickID = {} end
        d.rebuffPick[line] = base
        d.rebuffPickID[line] = id
    end
    -- What a weapon line could use: spells in it you know (a shaman's imbues), and every poison / oil / stone in your
    -- bags. The one it uses: the one you picked (right-click); that one gone, the same kind in another rank; else
    -- the first in the line's order; else the first you have. Returns the options and the one.
    local function WeaponOptions(line)
        local _, what = WeaponLine(line)
        local opts = {}
        for _, n in ipairs(Names(what or "")) do if Known(n) then opts[#opts + 1] = { name = n, cast = n } end end
        for _, it in ipairs(BagWeaponItems()) do
            opts[#opts + 1] = { name = it.name, label = it.label, item = it.id, count = it.count, level = it.level }
        end
        local pick = type(db().rebuffPick) == "table" and db().rebuffPick[line] or nil
        local pickID = type(db().rebuffPickID) == "table" and db().rebuffPickID[line] or nil
        local use
        if pickID then   -- the very one you picked (that rank)
            for _, o in ipairs(opts) do if o.item == pickID then use = o end end
        end
        if pick and not use then   -- else that name (the highest you have: the list is highest first)
            for _, o in ipairs(opts) do if not use and o.name == pick then use = o end end
            if not use then
                local base = NoRank(pick):lower()
                for _, o in ipairs(opts) do
                    if NoRank(o.name):lower() == base and (not use or (o.level or 0) > (use.level or 0)
                        or ((o.level or 0) == (use.level or 0) and (o.item or 0) > (use.item or 0))) then use = o end
                end
            end
        end
        if not use then
            for _, n in ipairs(Names(what or "")) do
                local base = NoRank(n):lower()
                for _, o in ipairs(opts) do
                    if not use and o.name:lower():sub(1, #base) == base then use = o end
                end
                if use then break end
            end
        end
        return opts, use or opts[1]
    end
    -- for the settings: the name it uses now (or the line's first), and how many there are to pick from
    function ns.RebuffPicked(line)
        local opts, use = WeaponOptions(line)
        local _, what = WeaponLine(line)
        local p = type(db().rebuffPick) == "table" and db().rebuffPick[line]
        return (use and (use.label or use.name)) or p or Names(what or line)[1], opts
    end
    -- Right-click a weapon icon (or the v in the settings): what to use by default – what you have, with how many
    function ns.RebuffChoose(anchor, line)
        local opts, use = WeaponOptions(line)
        local items = {}
        for _, o in ipairs(opts) do
            local label = (o.label or o.name) .. (o.count and ("  |cffaaaaaax" .. o.count .. "|r") or "")
            items[#items + 1] = { (use and o == use) and ("|cffffd100> " .. label .. "|r") or ("   " .. label), function()
                ns.RebuffPick(line, o.name, o.item)
                ns.Safe("rebuff icons", ns.RefreshRebuff)
                if ns.RebuffSettingsRefresh then ns.RebuffSettingsRefresh() end
            end }
        end
        if #items == 0 then items[1] = { "|cff808080No poison, oil or stone in your bags|r", nil } end
        ns.ShowMenu(anchor, "Use on your " .. (WeaponLine(line) == 17 and "off hand" or "main hand"), items)
    end
    function ns.FixRebuffLines(list)
        local i = 1
        while list[i] do
            local w, base = ns.WeaponLineFor(list, list[i])
            if w then ns.RebuffPick(w, base) end
            local dup = false
            if w then for _, l in ipairs(list) do if l:lower() == w:lower() then dup = true end end end
            if w and dup then table.remove(list, i)
            else
                if w then list[i] = w end
                i = i + 1
            end
        end
    end

    -- Groups: each icon can be placed on its own (drag it while unlocked); dropped next to another icon it joins
    -- that one's group. Group 1 is the main frame (WatchXRebuff, "rebuffPoint"); the others are kept per class:
    -- rebuffSpots[class][line] = group, rebuffGroupPts[class][group] = its spot. One size and one gap for all.
    local groups = {}   -- [group] = frame
    local function Spots()
        local d, k = db(), ClassKey()
        if type(d.rebuffSpots) ~= "table" then d.rebuffSpots = {} end
        if type(d.rebuffSpots[k]) ~= "table" then d.rebuffSpots[k] = {} end
        if type(d.rebuffGroupPts) ~= "table" then d.rebuffGroupPts = {} end
        if type(d.rebuffGroupPts[k]) ~= "table" then d.rebuffGroupPts[k] = {} end
        return d.rebuffSpots[k], d.rebuffGroupPts[k]
    end
    -- the weapons (a rogue's MH / OH, a shaman's weapon imbues) have a group of their own from the start: they're
    -- seldom where your buffs are. Drop one into the main row and it stays there (spots = 1).
    local WEAPONS = 100
    local function GroupOf(line)
        local spots, pts = Spots()
        local g = spots[tostring(line):lower()]
        if g == 1 then return 1 end
        if g == WEAPONS then return WEAPONS end
        if g and pts[g] then return g end
        if WeaponLine(line) then return WEAPONS end
        return 1
    end
    local function Gap() return math.max(0, math.min(30, tonumber(db().rebuffGap) or GAP)) end
    function ns.RebuffGap() return Gap() end
    local function SaveGroup(g)
        if g.gid == 1 then SavePoint(g, "rebuffPoint") return end
        local l, t = g:GetLeft(), g:GetTop()
        if l and t then
            local _, pts = Spots()
            pts[g.gid] = { "TOPLEFT", "BOTTOMLEFT", l, t }
        end
    end
    local function NewGroup(gid)
        local g = CreateFrame("Frame", gid == 1 and "WatchXRebuff" or ("WatchXRebuffGroup" .. gid), UIParent)
        if gid > 1 and ns.SnapAdd then ns.SnapAdd(g) end   -- (the first is in the snap list by name)
        g.gid = gid
        g:SetFrameStrata("MEDIUM")
        g:SetClampedToScreen(true)
        g:SetMovable(true)
        g:SetSize(ICON + PAD * 2, ICON + PAD * 2)
        g:SetScale(ClampScale(db().rebuffScale))
        g.bg = g:CreateTexture(nil, "BACKGROUND")   -- only while unlocked: something to grab
        g.bg:SetAllPoints()
        g.bg:SetColorTexture(0, 0, 0, 0.45)
        g.bg:Hide()
        g.shown = {}
        g:RegisterForDrag("LeftButton")
        ns.MoveHover(g)
        g:SetScript("OnDragStart", function(self)
            if moving and not InCombatLockdown() then self.dragging = true; self:StartMoving() end
        end)
        g:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end
            SaveGroup(self)
        end)
        g:SetScript("OnMouseWheel", function(_, delta)   -- one size for all of them
            if not moving or InCombatLockdown() then return end
            db().rebuffScale = ClampScale((tonumber(db().rebuffScale) or 1) + (delta > 0 and 0.1 or -0.1))
            ns.RefreshRebuff()
        end)
        g:Hide()
        groups[gid] = g
        return g
    end
    local function Build()
        f = NewGroup(1)
        f.icons = {}
        LoadPoint(f, "rebuffPoint", { "CENTER", "CENTER", 0, -170 })
    end
    local function Group(gid)
        if groups[gid] then return groups[gid] end
        local g = NewGroup(gid)
        local _, pts = Spots()
        local pt = pts[gid]
        g:ClearAllPoints()
        if pt then g:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
        elseif gid == WEAPONS and f and f:GetLeft() and f:GetBottom() then   -- the weapons: under your buffs, to start with
            g:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", f:GetLeft(), f:GetBottom() - 8)
        else g:SetPoint("CENTER", UIParent, "CENTER", 0, -120) end
        return g
    end
    -- another layout put in place (a character's own, an import): the frames to their spots now
    function ns.RebuffRelayout()
        if f then LoadPoint(f, "rebuffPoint", { "CENTER", "CENTER", 0, -170 }) end
        local _, pts = Spots()
        for gid, g in pairs(groups) do
            if gid ~= 1 then
                local pt = pts[gid]
                g:ClearAllPoints()
                if pt then g:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
                elseif gid == WEAPONS and f and f:GetLeft() and f:GetBottom() then
                    g:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", f:GetLeft(), f:GetBottom() - 8)
                else g:SetPoint("CENTER", UIParent, "CENTER", 0, -120) end
            end
        end
        if ns.RefreshRebuff then ns.RefreshRebuff() end
    end
    -- an icon let go (unlocked): next to another icon -> into its group, beside it; else a group of its own, there
    local function Drop(b)
        local spots, pts = Spots()
        local list = ns.RebuffList()
        local cx, cy = b:GetCenter()
        local gap, best, bestD, after = Gap(), nil, nil, false
        for _, g in pairs(groups) do
            for _, o in ipairs(g.shown or {}) do
                if o ~= b and o.line and not o.example and cx then
                    local ox, oy = o:GetCenter()
                    if ox then
                        local dx, dy = cx - ox, cy - oy
                        local row = math.abs(dy) < ICON * 0.7 and math.abs(dx) < ICON + gap + 16
                        local col = math.abs(dx) < ICON * 0.7 and math.abs(dy) < ICON + gap + TIME_H + 16
                        local dist = dx * dx + dy * dy
                        if (row or col) and (not bestD or dist < bestD) then
                            best, bestD, after = o, dist, (row and dx > 0) or (not row and dy < 0)
                        end
                    end
                end
            end
        end
        local key = b.line:lower()
        if best then
            local idx
            for i, l in ipairs(list) do if l == b.line then idx = i end end
            if idx then table.remove(list, idx) end
            local t
            for i, l in ipairs(list) do if l == best.line then t = i end end
            table.insert(list, t and (after and t + 1 or t) or (#list + 1), b.line)
            local g = GroupOf(best.line)
            if g == 1 then spots[key] = WeaponLine(b.line) and 1 or nil   -- (a weapon in the main row: kept there)
            elseif g == WEAPONS then spots[key] = (not WeaponLine(b.line)) and WEAPONS or nil
            else spots[key] = g end
        else
            local l, t = b:GetLeft(), b:GetTop()
            if l and t then
                local gid = 2
                while pts[gid] do gid = gid + 1 end
                pts[gid] = { "TOPLEFT", "BOTTOMLEFT", l - PAD, t + PAD }
                spots[key] = gid
                if groups[gid] then   -- (a frame from an old group: to its new spot)
                    groups[gid]:ClearAllPoints()
                    groups[gid]:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l - PAD, t + PAD)
                end
            end
        end
        local used = { [WEAPONS] = true }   -- (the weapons' spot is kept: they come back to it)
        for _, g in pairs(spots) do used[g] = true end
        for gid in pairs(pts) do if not used[gid] then pts[gid] = nil end end
        ns.RefreshRebuff()
    end
    -- all of them back in the main row (the weapons too)
    function ns.RebuffJoin()
        local spots, pts = Spots()
        wipe(spots); wipe(pts)
        for _, l in ipairs(ns.RebuffList()) do if WeaponLine(l) then spots[l:lower()] = 1 end end
        ns.Safe("rebuff icons", ns.RefreshRebuff)
    end
    local function Icon(i)
        local b = CreateFrame("Button", "WatchXRebuffIcon" .. i, f, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyUp")
        b:SetAttribute("useOnKeyDown", false)
        b:SetAttribute("type1", "spell")   -- (a weapon line: "macro", set when it's laid out)
        b:SetAttribute("unit", "player")
        b:SetSize(ICON, ICON)
        -- the look of WoW Forever's own frames (the eating tiles too): a black back and a gold edge a little outside
        b.back = b:CreateTexture(nil, "BACKGROUND")
        b.back:SetAllPoints()
        b.back:SetColorTexture(0, 0, 0, 1)
        b.frame = CreateFrame("Frame", nil, b)
        b.frame:SetPoint("TOPLEFT", -4, 4); b.frame:SetPoint("BOTTOMRIGHT", 4, -4)
        b.frame:SetFrameLevel(b:GetFrameLevel() + 1)
        if not Backdrop(b.frame, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, bgFile = nil }) then
            b.frame.SetBackdropBorderColor = function() end
        end
        b.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.flash = b:CreateTexture(nil, "OVERLAY")
        b.flash:SetAllPoints()
        b.flash:SetColorTexture(1, 0.15, 0.15, 1)
        b.flash:SetAlpha(0)
        local function Txt(size, point, rel, relPoint, x, y, font)
            local t = b.frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
            local fnt = t:GetFont()
            if fnt then t:SetFont(fnt, size, "OUTLINE") end
            t:SetShadowOffset(0, 0)
            t:SetPoint(point, rel, relPoint, x, y)
            return t
        end
        b.hand = Txt(10, "TOPLEFT", b, "TOPLEFT", 2, -2)                          -- MH / OH
        b.charges = Txt(13, "BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 2)               -- an Instant Poison's charges: 60
        b.left = Txt(11, "TOP", b, "BOTTOM", 0, -4, "GameFontNormalSmall")        -- the time under it, in the game's gold
        b.left:SetTextColor(1, 0.82, 0)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.15)
        -- the missing ones pulse: the game's own animation (no Lua each frame)
        if b.flash.CreateAnimationGroup then
            local ag = b.flash:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local an = ag:CreateAnimation("Alpha")
            an:SetFromAlpha(0.05); an:SetToAlpha(0.5); an:SetDuration(0.6)
            if an.SetSmoothing then an:SetSmoothing("IN_OUT") end
            b.pulse = ag
        end
        b:SetScript("OnEnter", function(self)
            if moving or not self.line then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.slot then   -- a weapon
                GameTooltip:SetText((self.slot == 17 and "Off hand" or "Main hand") .. (self.useName and (": " .. self.useName) or ""))
                GameTooltip:AddLine(self.have and ("|cff40ff40On it: " .. (self.onName or "something") .. "|r")
                    or self.noItem and "|cffff6060Nothing on it|r – and no poison, oil or stone in your bags."
                    or "|cffff6060Nothing on it.|r", 1, 1, 1, true)
                if not self.noItem then GameTooltip:AddLine("|cffffd100Left-click:|r put " .. (self.useName or "it") .. " on", 0.8, 0.8, 0.8) end
                GameTooltip:AddLine("|cffffd100Right-click:|r choose which", 0.8, 0.8, 0.8)
            else
                GameTooltip:SetText(self.line)
                GameTooltip:AddLine(self.have and "|cff40ff40You have it.|r" or "|cffff6060Missing|r – click to cast it on yourself.", 1, 1, 1, true)
                GameTooltip:AddLine(#Names(self.line) > 1 and "|cffffd100Right-click:|r which a click casts (any of them counts)"
                    or "|cffffd100Right-click:|r settings", 0.8, 0.8, 0.8)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        ns.MoveHover(b)   -- (unlocked: lit under the mouse)
        -- unlocked: drag it to place it on its own (or next to another one); Shift-drag moves its whole group
        b:SetMovable(true)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function(self)
            if not moving or InCombatLockdown() or not self.line or self.example then return end
            local g = self:GetParent()
            if IsShiftKeyDown() and g and g.StartMoving then self.groupDrag = g; g.dragging = true; g:StartMoving() return end
            self.dragging = true
            self:StartMoving()
        end)
        b:SetScript("OnDragStop", function(self)
            if self.groupDrag then
                local g = self.groupDrag
                self.groupDrag = nil
                local fn = g:GetScript("OnDragStop")
                if fn then fn(g) end
                return
            end
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if not InCombatLockdown() then Drop(self) end
        end)
        b:SetScript("PostClick", function(self, button)
            if button ~= "RightButton" or moving then return end
            if self.slot then GameTooltip_Hide(); ns.RebuffChoose(self, self.line)
            elseif #Names(self.line) > 1 then GameTooltip_Hide(); ns.RebuffCastMenu(self, self.line)
            elseif not InCombatLockdown() and ns.OpenRebuffSettings then ns.OpenRebuffSettings() end
        end)
        b:Hide()
        f.icons[i] = b
        return b
    end

    -- which lines are up: your buffs' names, read again only when they changed (UNIT_AURA) or after 10 s
    local have, haveGen, haveAt = {}, nil, 0
    local function ReadHave()
        if haveGen == ns.auraGen and GetTime() - haveAt < 10 then return true end
        -- a fight (or its first seconds after): not now. "In combat" alone isn't enough to wait for – the game can
        -- keep you in it a long while after (a mob that won't let go): then the buffs count as long as all of them
        -- can be read, or the icons would stay as they were until something else changed.
        if InCombatLockdown() or (ns.combatEnd and GetTime() - ns.combatEnd < 3) then return false end
        local list = ns.ReadBuffs and ns.ReadBuffs() or {}
        if ns.AurasUnsure and ns.AurasUnsure() and (list.unreadable or #list == 0) then return false end
        wipe(have)
        for _, a in ipairs(list) do if type(a.name) == "string" then have[a.name:lower()] = true end end
        -- one buff whose name is hidden (dungeons have some) doesn't stop the rest: what's missing is then asked
        -- for by name (HaveByName); only its "yes" counts then, and a line nobody can say yes to isn't nagged about
        have.partial = list.unreadable and true or nil
        haveGen, haveAt = ns.auraGen, GetTime()
        return true
    end
    -- is a buff of that name on you? true / false, or nil when the game can't say
    local function HaveByName(name)
        local C = C_UnitAuras
        if C and C.GetAuraDataBySpellName then
            local ok, a = pcall(C.GetAuraDataBySpellName, "player", name, "HELPFUL")
            if ok then return a ~= nil end
        end
        if AuraUtil and AuraUtil.FindAuraByName then
            local ok, a = pcall(AuraUtil.FindAuraByName, name, "player", "HELPFUL")
            if ok then return a ~= nil end
        end
        return nil
    end
    ns.RebuffHaveByName = HaveByName
    -- /wx rebuff why: what each line sees – the buffs WatchX can read, and per name: read, asked by name, known
    function ns.RebuffWhy()
        local P = ns.Print or print
        haveGen = nil   -- (a fresh read)
        local okRead = ReadHave()
        local list = ns.ReadBuffs and ns.ReadBuffs() or {}
        local names = {}
        for _, a in ipairs(list) do names[#names + 1] = a.name .. (a.sid and ("|cff808080 #" .. a.sid .. "|r") or "") end
        P("Buffs read: " .. (#names > 0 and table.concat(names, ", ") or "none")
            .. (list.unreadable and "  |cffff8040+ some hidden|r" or "")
            .. (okRead and "" or "  |cffff8040(not now: a fight just ended)|r"))
        for _, line in ipairs(ns.RebuffList()) do
            if not WeaponLine(line) then
                local parts = {}
                for _, n in ipairs(Names(line)) do
                    local by = HaveByName(n)
                    parts[#parts + 1] = ("%s: %s%s%s"):format(n,
                        have[n:lower()] and "|cff40ff40read|r" or "|cff808080not read|r",
                        by == true and " |cff40ff40by name: yes|r" or by == false and " |cff808080by name: no|r" or " |cffff8040by name: ?|r",
                        Known(n) and "" or " |cff808080(not known)|r")
                end
                P("|cffffd100" .. line .. "|r – " .. table.concat(parts, " · "))
            end
        end
    end

    function ns.RefreshRebuff()
        if InCombatLockdown() then return end   -- (secure icons; and your buffs are hidden in a fight)
        local d = db()
        if not d then return end
        local rows = {}
        local alive = not (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") == true)
        -- your buffs can't be trusted just now (the first seconds after a fight): leave the icons as they are
        if d.rebuffOn ~= false and alive and not moving and not ReadHave() then return end
        if d.rebuffOn ~= false and alive and ReadHave() then
            for _, line in ipairs(ns.RebuffList()) do
                local slot, what = WeaponLine(line)
                if slot then
                    local on, left, charges = WeaponEnchanted(slot)
                    if on ~= nil and HasWeapon(slot) then
                        local opts, use = WeaponOptions(line)
                        if not on or d.rebuffAll == true or d.rebuffWeaponAlways ~= false or moving then
                            -- on: the icon of what's on (from the weapon's tooltip), faded, with its time
                            local onName = on and EnchantName(slot) or nil
                            local onItem = onName and ns.weaponItemByName and ns.weaponItemByName[onName:lower()] or nil
                            rows[#rows + 1] = { line = line, cast = use and use.cast, item = use and use.item, itemName = use and use.name,
                                slot = slot, have = on, opts = opts, onName = onName, onItem = onItem, left = on and left or nil,
                                charges = on and charges or nil }
                        end
                    end
                else
                    local names, got, cast, unsure = Names(line), false, nil, false
                    for _, n in ipairs(names) do
                        if have[n:lower()] then got = true end
                        if not cast and Known(n) then cast = n end
                    end
                    if not got then   -- not among the names WatchX could read: ask the game for each by name
                        for _, n in ipairs(names) do
                            local by = HaveByName(n)
                            if by == true then got = true break end
                            -- with buffs hidden (dungeons) the game's "no" isn't to be trusted either (it says
                            -- no to ones you have): only a "yes" counts then, the rest isn't nagged about
                            if by ~= true and have.partial then unsure = true end
                        end
                    end
                    local pick = #names > 1 and ns.RebuffCastPick(line) or nil
                    if pick and Known(pick) then cast = pick end
                    if cast and ((not got and not unsure) or d.rebuffAll == true or moving) then
                        rows[#rows + 1] = { line = line, cast = cast, have = got }
                    end
                end
            end
        end
        if #rows == 0 and moving and d.rebuffOn ~= false then   -- unlocked: an example to place it by
            rows[1] = { line = "Your buff", cast = nil, have = false, example = true }
        end
        if #rows == 0 then
            for _, g in pairs(groups) do g:Hide() end
            if label then label:Hide() end
            return
        end
        if not f then Build() end
        local vertical = d.rebuffVertical == true
        local gap = Gap()
        -- one size for every group (each keeps its top where it is)
        local sc = ClampScale(d.rebuffScale)
        for _, g in pairs(groups) do
            if math.abs((g:GetScale() or 1) - sc) > 0.001 then SetScaleKeepTop(g, sc); SaveGroup(g) end
        end
        for i, r in ipairs(rows) do
            local b = f.icons[i] or Icon(i)
            b.line, b.have, b.noItem = r.line, r.have, r.slot and not r.cast and not r.item
            b.opts, b.slot, b.useName, b.onName = r.opts, r.slot, r.itemName or r.cast, r.onName
            -- weapons: MH / OH on the icon, and the minutes left while it has one
            b.hand:SetText(r.slot == 16 and "MH" or r.slot == 17 and "OH" or "")
            b.left:SetText((r.left and r.left > 0) and (r.left >= 60 and (math.floor(r.left / 60) .. " m") or (math.floor(r.left) .. " s")) or "")
            b.charges:SetText(r.charges and tostring(r.charges) or "")
            if r.item then   -- a poison / oil from your bags onto that weapon
                b:SetAttribute("type1", "macro")
                b:SetAttribute("macrotext1", "/use item:" .. r.item .. "\n/use " .. r.slot)   -- (by ID: that rank)
                b:SetAttribute("spell1", nil)
            else
                b:SetAttribute("type1", "spell")
                b:SetAttribute("spell1", r.cast or "")
                b:SetAttribute("macrotext1", nil)
            end
            if moving then b:SetAttribute("type1", nil) end   -- (unlocked: a click or a drag doesn't cast)
            b.example = r.example
            b.icon:SetTexture((r.have and r.onItem and ns.ItemIcon and ns.ItemIcon(r.onItem))
                or (r.cast and SpellIcon(r.cast)) or (r.item and ns.ItemIcon and ns.ItemIcon(r.item))
                or (r.slot and "Interface\\Icons\\Trade_BrewPoison") or "Interface\\Icons\\INV_Misc_QuestionMark")
            -- up: faded, the gold edge; missing: full colour, a red edge, pulsing
            b.icon:SetDesaturated(r.have and not r.slot)   -- (a poison that's on keeps its colours, just faded)
            b.icon:SetAlpha(1)
            b:SetAlpha(r.have and 0.4 or 1)
            if r.have then b.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
            else b.frame:SetBackdropBorderColor(1, 0.25, 0.25, 1) end
            -- (quiet in cities and inns, when ticked: no pulsing while resting)
            local quiet = d.rebuffRestQuiet == true and IsResting and IsResting() == true
            if b.pulse then
                if not r.have and not moving and not quiet then if not b.pulse:IsPlaying() then b.pulse:Play() end
                elseif b.pulse:IsPlaying() then b.pulse:Stop(); b.flash:SetAlpha(0) end
            end
            b:EnableMouse(true)
            r.icon = b
        end
        for i = #rows + 1, #f.icons do f.icons[i]:Hide() end
        -- each group: its icons in a row (or a column), in the list's order
        local per = {}
        for _, r in ipairs(rows) do
            local gid = r.example and 1 or GroupOf(r.line)
            per[gid] = per[gid] or {}
            per[gid][#per[gid] + 1] = r.icon
        end
        local first
        for gid, icons in pairs(per) do
            local g = Group(gid)
            wipe(g.shown)
            for n, b in ipairs(icons) do
                if b:GetParent() ~= g then b:SetParent(g) end
                b:ClearAllPoints()
                local off = PAD + (n - 1) * (ICON + gap + (vertical and TIME_H or 0))
                if vertical then b:SetPoint("TOPLEFT", g, "TOPLEFT", PAD, -off) else b:SetPoint("TOPLEFT", g, "TOPLEFT", off, -PAD) end
                b:Show()
                g.shown[n] = b
            end
            local long = PAD * 2 + #icons * ICON + (#icons - 1) * gap
            if vertical then g:SetSize(ICON + PAD * 2, long + #icons * TIME_H) else g:SetSize(long, ICON + PAD * 2 + TIME_H) end
            g:EnableMouse(moving and true or false)
            g:EnableMouseWheel(moving and true or false)
            g.bg:SetShown(moving)
            g:Show()
            if not first or gid < first.gid then first = g end
        end
        for gid, g in pairs(groups) do if not per[gid] then g:Hide() end end
        if moving and first then
            label = label or MakeLabel("WatchXRebuffLabel")
            label:Set(first, "|cffffd100Rebuff icons|r · drag an icon to place it on its own – drop it next to another to link "
                .. "them · drag the dark edge (or Shift-drag an icon) to move a group · wheel: size")
        elseif label then
            label:Hide()
        end
    end
    function ns.RebuffMove() ns.RefreshRebuff() end
    -- "Show in combat" off: hidden as a fight starts (still allowed then), back when it's over; resting changes the pulse
    do
        local ev = CreateFrame("Frame")
        pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_DISABLED")
        pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
        pcall(ev.RegisterEvent, ev, "PLAYER_UPDATE_RESTING")
        ev:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_REGEN_DISABLED" then
                if db() and db().rebuffCombat == false then
                    for _, g in pairs(groups) do pcall(g.Hide, g) end
                    if label then label:Hide() end
                end
            else
                ns.Safe("rebuff icons", ns.RefreshRebuff)
            end
        end)
    end
    function ns.RebuffFrame() return f end

    -- your buffs changed (a moment later: one look for a burst), a fight ended, you came into the world
    local ev, waiting = CreateFrame("Frame"), false
    if not pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") then ev:RegisterEvent("UNIT_AURA") end
    pcall(ev.RegisterUnitEvent, ev, "UNIT_INVENTORY_CHANGED", "player")   -- (a poison put on, a weapon changed)
    for _, e in ipairs({ "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "PLAYER_DEAD", "PLAYER_UNGHOST",
                         "PLAYER_ALIVE", "BAG_UPDATE_DELAYED" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event, unit)
        if (event == "UNIT_AURA" or event == "UNIT_INVENTORY_CHANGED") and unit ~= "player" then return end
        if event == "BAG_UPDATE_DELAYED" then ns.RebuffBagsChanged() end
        if waiting or not C_Timer or not ns.db then return end
        waiting = true
        C_Timer.After(event == "PLAYER_REGEN_ENABLED" and 3.5 or 0.4, function()
            waiting = false
            ns.Safe("rebuff icons", ns.RefreshRebuff)
        end)
    end)
    if C_Timer and C_Timer.NewTicker then   -- (a buff that ran out by the clock; cheap: it reads only on a change)
        C_Timer.NewTicker(5, function() if ns.db then ns.Safe("rebuff icons", ns.RefreshRebuff) end end)
    end

    -- ---- the settings page
    local page, cat
    function ns.OpenRebuffSettings() ns.OpenWindow("rebuff") end
    -- a spell ID ("10220") or a Wowhead link (".../spell=10220/ice-armor"): the spell's name
    local function SpellFromID(text)
        local id = tonumber(text:match("^(%d+)$") or text:match("spell=(%d+)"))
        if not id then return nil end
        local name
        if C_Spell and C_Spell.GetSpellName then local ok, n = pcall(C_Spell.GetSpellName, id); if ok then name = n end end
        if not name and GetSpellInfo then local ok, n = pcall(GetSpellInfo, id); if ok then name = n end end
        if issecretvalue and name ~= nil and issecretvalue(name) then name = nil end
        return type(name) == "string" and name ~= "" and name or false, id
    end
    function ns.AddRebuff(text)
        text = tostring(text or ""):match("^%s*(.-)%s*$")
        if text == "" then return false end
        local byID, id = SpellFromID(text)
        if byID == false then ns.Print("No spell with the ID " .. id .. " in this game.") return false end
        if byID then text = byID end
        local list = ns.RebuffList()
        local w, base = ns.WeaponLineFor(list, text)
        if w then
            ns.Print("|cffffd100" .. text .. "|r goes on a weapon – added for your |cffffd100" .. (w:find("^Off") and "off hand" or "main hand")
                .. "|r with " .. base .. " as the default (right-click the icon to pick another).")
            ns.RebuffPick(w, base)
            text = w
        end
        for _, l in ipairs(list) do if l:lower() == text:lower() then return false end end
        list[#list + 1] = text
        local known = WeaponLine(text) ~= nil
        for _, n in ipairs(Names(text)) do if Known(n) then known = true end end
        ns.Print("Rebuff icon: |cffffd100" .. text .. "|r" .. (known and "" or " |cffff8040(not in your spellbook – it shows when you know it)|r"))
        haveGen = nil
        ns.Safe("rebuff icons", ns.RefreshRebuff)
        return true
    end
    -- Either one: two lines made into one ("Dampen Magic / Amplify Magic"): any of them counts, and you pick which
    -- a click casts (right-click the icon). Split takes them apart again.
    function ns.RebuffCastPick(line)
        local p = type(db().rebuffPick) == "table" and db().rebuffPick[line] or nil
        return type(p) == "string" and p or nil
    end
    function ns.RebuffMerge(a, b)
        local list = ns.RebuffList()
        local ia, ib
        for i, l in ipairs(list) do if l == a then ia = i elseif l == b then ib = i end end
        if not (ia and ib) then return false end
        local names, seen = {}, {}
        for _, n in ipairs(Names(a)) do if not seen[n:lower()] then seen[n:lower()] = true; names[#names + 1] = n end end
        for _, n in ipairs(Names(b)) do if not seen[n:lower()] then seen[n:lower()] = true; names[#names + 1] = n end end
        local merged = table.concat(names, " / ")
        list[ia] = merged
        table.remove(list, ib)
        haveGen = nil
        ns.Print("Either one: |cffffd100" .. merged .. "|r – any of them counts. Right-click the icon to pick which a click casts.")
        ns.Safe("rebuff icons", ns.RefreshRebuff)
        return true
    end
    -- "or…": one buff in or out of a line's "either one" list – from your class's whole list. One that was a line of
    -- its own (or in another line) moves into this one. Returns the line as it is now (nil: nothing changed).
    function ns.RebuffToggleAlt(line, name)
        local list = ns.RebuffList()
        local idx
        for i, l in ipairs(list) do if l == line then idx = i end end
        if not idx then return nil end
        local names, has = {}, false
        for _, n in ipairs(Names(line)) do
            if n:lower() == name:lower() then has = true else names[#names + 1] = n end
        end
        if has then
            if #names == 0 then return nil end   -- (the last one: remove the line with x instead)
            list[idx] = table.concat(names, " / ")
            table.insert(list, idx + 1, name)    -- (out of this line: a line of its own again, not lost)
        else
            -- out of wherever it is now
            for i = #list, 1, -1 do
                if i ~= idx and not WeaponLine(list[i]) then
                    local rest, found = {}, false
                    for _, n in ipairs(Names(list[i])) do
                        if n:lower() == name:lower() then found = true else rest[#rest + 1] = n end
                    end
                    if found then
                        if #rest == 0 then table.remove(list, i); if i < idx then idx = idx - 1 end
                        else list[i] = table.concat(rest, " / ") end
                    end
                end
            end
            names = Names(list[idx])
            names[#names + 1] = name
            list[idx] = table.concat(names, " / ")
        end
        haveGen = nil
        ns.Safe("rebuff icons", ns.RefreshRebuff)
        return list[idx]
    end
    -- the "or…" list: your class's buffs (and any you typed in), the ones in this line ticked
    function ns.RebuffAltMenu(anchor, line, after)
        local items, seen = {}, {}
        local cat = ns.REBUFF_CATALOG and ns.REBUFF_CATALOG[ClassKey()] or {}
        local function add(n)
            if seen[n:lower()] or WeaponLine(n) then return end
            seen[n:lower()] = true
            local on = false
            for _, x in ipairs(Names(line)) do if x:lower() == n:lower() then on = true end end
            local label = on and ("|cff40ff40[x]|r |cffffffff" .. n .. "|r") or ("|cff808080[  ]|r " .. n)
            if not Known(n) then label = label .. " |cff808080(not learned)|r" end
            items[#items + 1] = { label, function()
                local now = ns.RebuffToggleAlt(line, n)
                if after then after() end
                if now then ns.RebuffAltMenu(anchor, now, after) end   -- (stays open: tick more)
            end }
        end
        for _, n in ipairs(Names(line)) do add(n) end
        for _, n in ipairs(cat) do add(n) end
        for _, l in ipairs(ns.RebuffList()) do for _, n in ipairs(Names(l)) do add(n) end end
        ns.ShowMenu(anchor, "Any of these counts", items)
    end
    function ns.RebuffSplit(line)
        local list = ns.RebuffList()
        for i, l in ipairs(list) do
            if l == line then
                table.remove(list, i)
                for j, n in ipairs(Names(line)) do table.insert(list, i + j - 1, n) end
                haveGen = nil
                ns.Safe("rebuff icons", ns.RefreshRebuff)
                return true
            end
        end
        return false
    end
    -- right-click an "either one" icon: which a click casts
    function ns.RebuffCastMenu(anchor, line)
        local items, pick = {}, ns.RebuffCastPick(line)
        local cur
        for _, n in ipairs(Names(line)) do if not cur and Known(n) then cur = n end end
        if pick and Known(pick) then cur = pick end
        for _, n in ipairs(Names(line)) do
            if Known(n) then
                items[#items + 1] = { (n == cur) and ("|cffffd100> " .. n .. "|r") or ("   " .. n), function()
                    ns.RebuffPick(line, n)
                    ns.Safe("rebuff icons", ns.RefreshRebuff)
                    if ns.RebuffSettingsRefresh then ns.RebuffSettingsRefresh() end
                end }
            end
        end
        items[#items + 1] = { "|cffaaaaaaSettings...|r", function() if ns.OpenRebuffSettings then ns.OpenRebuffSettings() end end }
        ns.ShowMenu(anchor, "A click casts", items)
    end

    -- Every class's buffs to keep up (Browse buffs…): yours first, the rest under "all classes".
    ns.REBUFF_CATALOG = {
        MAGE = { "Arcane Intellect", "Arcane Brilliance", "Frost Armor", "Ice Armor", "Mage Armor", "Molten Armor",
                 "Dampen Magic", "Amplify Magic", "Ice Barrier", "Mana Shield", "Fire Ward", "Frost Ward", "Slow Fall" },
        PRIEST = { "Power Word: Fortitude", "Prayer of Fortitude", "Inner Fire", "Divine Spirit", "Prayer of Spirit",
                   "Shadow Protection", "Prayer of Shadow Protection", "Shadowform", "Fear Ward", "Power Word: Shield",
                   "Renew", "Touch of Weakness", "Shadowguard", "Elune's Grace", "Feedback" },
        WARRIOR = { "Battle Shout", "Commanding Shout", "Berserker Rage", "Bloodrage" },
        DRUID = { "Mark of the Wild", "Gift of the Wild", "Thorns", "Omen of Clarity", "Rejuvenation", "Regrowth", "Barkskin" },
        PALADIN = { "Blessing of Might", "Blessing of Wisdom", "Blessing of Kings", "Blessing of Salvation", "Blessing of Light",
                    "Blessing of Sanctuary", "Greater Blessing of Might", "Greater Blessing of Wisdom", "Greater Blessing of Kings",
                    "Greater Blessing of Salvation", "Devotion Aura", "Retribution Aura", "Concentration Aura",
                    "Shadow Resistance Aura", "Frost Resistance Aura", "Fire Resistance Aura", "Sanctity Aura", "Crusader Aura",
                    "Righteous Fury", "Seal of Righteousness", "Seal of Command", "Seal of the Crusader", "Seal of Wisdom", "Seal of Light" },
        WARLOCK = { "Demon Skin", "Demon Armor", "Fel Armor", "Soul Link", "Unending Breath", "Detect Invisibility", "Shadow Ward" },
        HUNTER = { "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Cheetah", "Aspect of the Pack", "Aspect of the Wild",
                   "Aspect of the Viper", "Aspect of the Dragonhawk", "Trueshot Aura" },
        SHAMAN = { "Lightning Shield", "Water Shield", "Water Walking", "Water Breathing",
                   "Main hand: Windfury Weapon / Flametongue Weapon / Rockbiter Weapon / Frostbrand Weapon",
                   "Off hand: Flametongue Weapon / Windfury Weapon / Frostbrand Weapon / Rockbiter Weapon" },
        ROGUE = { "Main hand: Instant Poison / Deadly Poison / Wound Poison / Crippling Poison / Mind-numbing Poison",
                  "Off hand: Deadly Poison / Instant Poison / Crippling Poison / Wound Poison / Mind-numbing Poison" },
    }
    -- only one of these can be up at a time: offered as one "either one" line too
    ns.REBUFF_EITHER = {
        MAGE = { "Dampen Magic / Amplify Magic", "Ice Armor / Frost Armor / Mage Armor / Molten Armor",
                 "Arcane Intellect / Arcane Brilliance", "Fire Ward / Frost Ward" },
        PRIEST = { "Power Word: Fortitude / Prayer of Fortitude", "Divine Spirit / Prayer of Spirit",
                   "Shadow Protection / Prayer of Shadow Protection" },
        WARRIOR = { "Battle Shout / Commanding Shout" },
        DRUID = { "Mark of the Wild / Gift of the Wild" },
        PALADIN = { "Blessing of Might / Greater Blessing of Might", "Blessing of Wisdom / Greater Blessing of Wisdom",
                    "Blessing of Kings / Greater Blessing of Kings", "Blessing of Salvation / Greater Blessing of Salvation",
                    "Devotion Aura / Retribution Aura / Concentration Aura / Shadow Resistance Aura / Frost Resistance Aura / Fire Resistance Aura / Sanctity Aura / Crusader Aura",
                    "Seal of Righteousness / Seal of Command / Seal of the Crusader / Seal of Wisdom / Seal of Light" },
        WARLOCK = { "Demon Skin / Demon Armor / Fel Armor" },
        HUNTER = { "Aspect of the Hawk / Aspect of the Monkey / Aspect of the Cheetah / Aspect of the Pack / Aspect of the Wild / Aspect of the Viper / Aspect of the Dragonhawk" },
        SHAMAN = { "Lightning Shield / Water Shield" },
    }
    local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
    -- The window: search (a name, a spell ID or a Wowhead link), your class's buffs (known ones bright), "All classes"
    -- for the rest. Click one to add it.
    local cat
    function ns.ShowBuffCatalog()
        local ROW_H, NROWS = 22, 18
        if not cat then
            cat = CreateFrame("Frame", "WatchXBuffCatalog", UIParent)
            cat:SetSize(520, 108 + NROWS * ROW_H)
            cat:SetFrameStrata("DIALOG")
            cat:SetToplevel(true)
            cat:SetClampedToScreen(true)
            cat:SetMovable(true)
            cat:EnableMouse(true)
            cat:RegisterForDrag("LeftButton")
            cat:SetScript("OnDragStart", cat.StartMoving)
            cat:SetScript("OnDragStop", cat.StopMovingOrSizing)
            Flat(cat, 0.97)
            tinsert(UISpecialFrames, "WatchXBuffCatalog")
            local t = cat:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            t:SetPoint("TOPLEFT", cat, "TOPLEFT", 14, -12)
            t:SetText("Buffs")
            local x = CreateFrame("Button", nil, cat)
            x:SetSize(24, 24)
            x:SetPoint("TOPRIGHT", cat, "TOPRIGHT", -4, -4)
            x:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
            x:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
            x:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
            x:SetScript("OnClick", function() cat:Hide() end)
            cat.search = CreateFrame("EditBox", nil, cat, "InputBoxTemplate")
            cat.search:SetSize(330, 20)
            cat.search:SetPoint("TOPLEFT", cat, "TOPLEFT", 20, -42)
            cat.search:SetAutoFocus(false)
            cat.search.hint = cat.search:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            cat.search.hint:SetPoint("LEFT", cat.search, "LEFT", 2, 0)
            cat.search.hint:SetText("Search, a spell ID or a Wowhead link")
            cat.search:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == ""); cat.offset = 0; ns.ShowBuffCatalog() end)
            cat.search:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
            cat.search:SetScript("OnEnterPressed", function(self)
                local txt = self:GetText()
                if (txt:match("^%s*%d+%s*$") or txt:find("spell=", 1, true)) and ns.AddRebuff(txt) then
                    self:SetText("")
                    if ns.RebuffSettingsRefresh then ns.RebuffSettingsRefresh() end
                end
                self:ClearFocus()
            end)
            cat.all = ns.CheckBox(cat)
            cat.all:SetPoint("LEFT", cat.search, "RIGHT", 8, 0)
            local al = cat:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            al:SetPoint("LEFT", cat.all, "RIGHT", 0, 1)
            al:SetText("All classes")
            cat.all:SetScript("OnClick", function() cat.offset = 0; ns.ShowBuffCatalog() end)
            cat.rows = {}
            for i = 1, NROWS do
                local r = CreateFrame("Button", nil, cat)
                r:SetSize(480, ROW_H - 2)
                r:SetPoint("TOPLEFT", cat, "TOPLEFT", 18, -72 - (i - 1) * ROW_H)
                local hl = r:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints()
                hl:SetColorTexture(1, 0.82, 0.25, 0.12)
                r.icon = r:CreateTexture(nil, "ARTWORK")
                r.icon:SetSize(18, 18)
                r.icon:SetPoint("LEFT", r, "LEFT", 2, 0)
                r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
                r.text:SetPoint("RIGHT", r, "RIGHT", -70, 0)
                r.text:SetJustifyH("LEFT")
                r.text:SetWordWrap(false)
                r.state = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                r.state:SetPoint("RIGHT", r, "RIGHT", -4, 0)
                r:SetScript("OnClick", function(self)
                    if self.line and not self.added and ns.AddRebuff(self.line) then
                        if ns.RebuffSettingsRefresh then ns.RebuffSettingsRefresh() end
                        ns.ShowBuffCatalog()
                    end
                end)
                r:EnableMouseWheel(true)
                r:SetScript("OnMouseWheel", function(_, d) cat.offset = math.max(0, (cat.offset or 0) - d * 3); ns.ShowBuffCatalog() end)
                cat.rows[i] = r
            end
            cat.more = cat:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            cat.more:SetPoint("BOTTOMLEFT", cat, "BOTTOMLEFT", 20, 12)
            cat:EnableMouseWheel(true)
            cat:SetScript("OnMouseWheel", function(_, d) cat.offset = math.max(0, (cat.offset or 0) - d * 3); ns.ShowBuffCatalog() end)
            local owner = _G.WatchXSettings
            if owner and owner:IsShown() then cat:SetPoint("TOPLEFT", owner, "TOPRIGHT", 6, 0)
            else cat:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
        end
        -- the list: (class header), buff …
        local _, mine = UnitClass("player")
        local q = (cat.search:GetText() or ""):lower()
        if q:match("^%s*%d+%s*$") or q:find("spell=", 1, true) then q = "" end
        local added = {}
        for _, l in ipairs(ns.RebuffList()) do added[l:lower()] = true end
        local items = {}
        local classes = { mine }
        if cat.all:GetChecked() then for _, c in ipairs(CLASS_ORDER) do if c ~= mine then classes[#classes + 1] = c end end end
        for _, c in ipairs(classes) do
            local first = true
            local function put(line, either)
                if q == "" or line:lower():find(q, 1, true) then
                    if first and #classes > 1 then items[#items + 1] = { head = c } end
                    first = false
                    items[#items + 1] = { line = line, either = either }
                end
            end
            for _, line in ipairs(ns.REBUFF_EITHER[c] or {}) do put(line, true) end
            for _, line in ipairs(ns.REBUFF_CATALOG[c] or {}) do put(line) end
        end
        cat.offset = math.min(cat.offset or 0, math.max(0, #items - NROWS))
        for i, r in ipairs(cat.rows) do
            local it = items[i + cat.offset]
            if it and it.head then
                r.line, r.added = nil, nil
                r.icon:SetTexture(nil)
                r.text:SetText("|cffd8b04c" .. it.head:sub(1, 1) .. it.head:sub(2):lower() .. "|r")
                r.state:SetText("")
                r:Show()
            elseif it then
                local wslot, wwhat = WeaponLine(it.line)
                local cast
                for _, n in ipairs(Names(wwhat or it.line)) do if not cast and Known(n) then cast = n end end
                r.line, r.added = it.line, added[it.line:lower()]
                r.icon:SetTexture((cast and SpellIcon(cast)) or (wslot and "Interface\\Icons\\Trade_BrewPoison") or "Interface\\Icons\\INV_Misc_QuestionMark")
                r.icon:SetDesaturated(not cast and not wslot)
                local label = wslot and ((wslot == 17 and "Off hand: " or "Main hand: ") .. Names(wwhat)[1] .. " …") or it.line
                if it.either then label = "|cffffd100either:|r " .. label end
                r.text:SetText((cast or wslot) and label or ("|cff909090" .. label .. "|r"))
                r.state:SetText(r.added and "|cff40ff40added|r" or ((cast or (wslot and mine == "ROGUE")) and "|cffffd100+ add|r" or "not known"))
                r:Show()
            else
                r:Hide()
            end
        end
        cat.more:SetText(#items > NROWS and ("scroll for more · " .. #items .. " in all") or "")
        cat:Show()
    end

    local ROWS = 10
    -- one click to add: the usual self buffs of each class (a line's alternatives: any of them counts). Shown only
    -- when you know one of them.
    ns.REBUFF_SUGGEST = {
        MAGE = { "Ice Armor / Frost Armor / Mage Armor / Molten Armor", "Arcane Intellect / Arcane Brilliance", "Dampen Magic / Amplify Magic" },
        PRIEST = { "Power Word: Fortitude / Prayer of Fortitude", "Inner Fire", "Divine Spirit / Prayer of Spirit",
                   "Shadow Protection / Prayer of Shadow Protection", "Shadowform" },
        WARRIOR = { "Battle Shout", "Commanding Shout" },
        DRUID = { "Mark of the Wild / Gift of the Wild", "Thorns", "Omen of Clarity" },
        PALADIN = { "Blessing of Might / Greater Blessing of Might / Blessing of Kings / Greater Blessing of Kings / Blessing of Wisdom / Greater Blessing of Wisdom",
                    "Devotion Aura / Retribution Aura / Concentration Aura / Fire Resistance Aura / Frost Resistance Aura / Shadow Resistance Aura / Sanctity Aura",
                    "Righteous Fury" },
        WARLOCK = { "Demon Armor / Demon Skin / Fel Armor", "Soul Link", "Unending Breath" },
        HUNTER = { "Aspect of the Hawk / Aspect of the Monkey / Aspect of the Viper / Aspect of the Dragonhawk", "Trueshot Aura" },
        SHAMAN = { "Lightning Shield / Water Shield", "Main hand: Windfury Weapon / Flametongue Weapon / Rockbiter Weapon / Frostbrand Weapon",
                   "Off hand: Flametongue Weapon / Windfury Weapon / Frostbrand Weapon / Rockbiter Weapon" },
        ROGUE = { "Main hand: Instant Poison / Deadly Poison / Wound Poison / Crippling Poison / Mind-numbing Poison",
                  "Off hand: Deadly Poison / Instant Poison / Crippling Poison / Wound Poison / Mind-numbing Poison" },
    }
    local function Short(line)   -- "Ice Armor / Frost Armor / …" -> "Ice Armor …" (for a button)
        local n = Names(line)
        return n[1] and (n[1] .. (#n > 1 and " …" or "")) or line
    end
    function ns.BuildRebuffSettings()
        page = CreateFrame("Frame", "WatchXRebuffOptions", UIParent)
        page.name, page.parent = "Rebuff icons", "WatchX"
        page:Hide()
        local L, W = 20, 560
        local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
        title:SetText("Rebuff icons")
        local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText("a pulsing icon for each of your buffs you're missing – click it to cast it")
        local y, checks = -50, {}
        local Refresh
        local function check(label, hint, get, set)
            local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
            cb.get = get
            cb:SetScript("OnClick", function(self)
                set(self:GetChecked() and true or false)
                self:SetChecked(get())
                ns.Safe("rebuff icons", ns.RefreshRebuff)
            end)
            checks[#checks + 1] = cb
            y = y - rowH
        end
        check("Show rebuff icons", nil, function() return db().rebuffOn ~= false end, function(v) db().rebuffOn = v end)
        check("In a column", "off: in a row · where, size and direction: this character's own", function() return db().rebuffVertical == true end, function(v) db().rebuffVertical = v end)
        check("Also the ones you have", "dimmed, with a green edge", function() return db().rebuffAll == true end, function(v) db().rebuffAll = v end)
        check("Always show the weapon icons", "MH / OH with the poison that's on, faded, and its minutes left",
            function() return db().rebuffWeaponAlways ~= false end, function(v) db().rebuffWeaponAlways = v end)
        check("Quiet in cities and inns", "no pulsing while you're resting",
            function() return db().rebuffRestQuiet == true end, function(v) db().rebuffRestQuiet = v end)
        check("Show in combat", "off: hidden while you fight",
            function() return db().rebuffCombat ~= false end, function(v) db().rebuffCombat = v end)
        -- size and the gap between the icons; and every icon back in one row
        local paints = {}
        local function stepper(x, label, get, step)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 4)
            lab:SetText(label)
            local val = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            local minus = FlatButton(page, "-", 24, 20, function() step(-1); val:SetText(get()) end)
            minus:SetPoint("TOPLEFT", page, "TOPLEFT", x + 46, y - 1)
            val:SetPoint("LEFT", minus, "RIGHT", 2, 0)
            val:SetWidth(46)
            local plus = FlatButton(page, "+", 24, 20, function() step(1); val:SetText(get()) end)
            plus:SetPoint("LEFT", val, "RIGHT", 2, 0)
            paints[#paints + 1] = function() val:SetText(get()) end
        end
        y = y - 6
        stepper(L + 4, "Size", function() return math.floor(ClampScale(db().rebuffScale) * 100 + 0.5) .. "%" end, function(d)
            if ns.SetSize then ns.SetSize("rebuffScale", ClampScale(db().rebuffScale) + d * 0.1) end
            ns.Safe("rebuff icons", ns.RefreshRebuff)
        end)
        stepper(L + 200, "Gap", function() return ns.RebuffGap() end, function(d)
            db().rebuffGap = math.max(0, math.min(30, ns.RebuffGap() + d * 2))
            ns.Safe("rebuff icons", ns.RefreshRebuff)
        end)
        local join = Button(page, "Link them all again", 160, 22, function() ns.RebuffJoin() end)
        join:SetPoint("TOPLEFT", page, "TOPLEFT", L + 400, y)
        join:SetScript("OnEnter", function(self)
            Tip(self, "Link them all again", "Every icon you placed on its own goes back into the one row. (To place one on "
                .. "its own: Unlock bars at the top, then drag the icon. Drop it next to another icon and they link.)")
        end)
        join:SetScript("OnLeave", GameTooltip_Hide)
        y = y - 30
        y = y - 8
        -- add one
        local lab = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        lab:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 4)
        lab:SetText("Add a buff")
        local eb = CreateFrame("EditBox", nil, page, "InputBoxTemplate")
        eb:SetSize(240, 20)
        eb:SetPoint("TOPLEFT", page, "TOPLEFT", L + 100, y)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(160)
        eb.hint = eb:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        eb.hint:SetPoint("LEFT", eb, "LEFT", 2, 0)
        eb.hint:SetText("Ice Armor, a spell ID or a Wowhead link")
        local function go()
            if ns.AddRebuff(eb:GetText()) then eb:SetText("") end
            eb:ClearFocus()
            eb.hint:SetShown(eb:GetText() == "")
            Refresh()
        end
        eb:SetScript("OnEnterPressed", go)
        eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
        eb:SetScript("OnEditFocusGained", function(self) self.hint:Hide() end)
        eb:SetScript("OnEditFocusLost", function(self) self.hint:SetShown(self:GetText() == "") end)
        local add = Button(page, "Add", 60, 22, go)
        add:SetPoint("LEFT", eb, "RIGHT", 6, 0)
        local br = Button(page, "Browse buffs...", 130, 22, function() ns.ShowBuffCatalog() end)
        br:SetPoint("LEFT", add, "RIGHT", 6, 0)
        y = y - 30
        -- suggestions for your class: "+ Ice Armor …" (filled in when the page shows: your class, what you know)
        local sugLab = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sugLab:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 4)
        sugLab:SetText("Quick add:")
        local sugs = {}
        for i = 1, 6 do
            local b = Button(page, "", 150, 20, function(self)
                if self.line and ns.AddRebuff(self.line) then Refresh() end
            end)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", L + 70 + ((i - 1) % 3) * 156, y - math.floor((i - 1) / 3) * 24)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetText("Add: " .. tostring(self.line):gsub(" / ", "\n  or "), 1, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", GameTooltip_Hide)
            b:Hide()
            sugs[i] = b
        end
        page.sugs = sugs   -- (for the tests)
        y = y - 52
        local head = page:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        head:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, y)
        head:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
        y = y - 18
        local rows = {}
        for i = 1, ROWS do
            local r = CreateFrame("Frame", nil, page)
            r:SetSize(600, 20)
            r:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - (i - 1) * 22)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(18, 18)
            r.icon:SetPoint("LEFT", r, "LEFT", 0, 0)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r.text:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
            r.text:SetWidth(430)
            r.text:SetJustifyH("LEFT")
            r.text:SetWordWrap(false)
            r.del = FlatButton(r, "x", 20, 18, function()
                local list = ns.RebuffList()
                if r.index and list[r.index] then table.remove(list, r.index) end
                ns.Safe("rebuff icons", ns.RefreshRebuff)
                Refresh()
            end)
            r.del:SetPoint("RIGHT", r, "RIGHT", 0, 0)
            r.pick = FlatButton(r, "v", 20, 18, function(self) ns.RebuffChoose(self, r.line) end)
            r.pick:SetPoint("RIGHT", r.del, "LEFT", -4, 0)
            r.pick:Hide()
            -- "or…": make it and another one "either one"; "split": apart again
            r.alt = FlatButton(r, "or...", 44, 18, function(self) ns.RebuffAltMenu(self, r.line, Refresh) end)
            r.alt:SetPoint("RIGHT", r.del, "LEFT", -4, 0)
            r.alt:SetScript("OnEnter", function(self)
                Tip(self, "Either one", "All your class's buffs: tick the ones that count as this one (your armors: "
                    .. "Ice, Frost, Mage, Molten) – any of them up and it's fine. Untick one to take it out again. "
                    .. "Right-click the icon to pick which a click casts.")
            end)
            r.alt:SetScript("OnLeave", GameTooltip_Hide)
            r.split = FlatButton(r, "split", 44, 18, function() ns.RebuffSplit(r.line); Refresh() end)
            r.split:SetPoint("RIGHT", r.alt, "LEFT", -4, 0)
            r:Hide()
            rows[i] = r
        end
        local empty = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        empty:SetPoint("TOPLEFT", page, "TOPLEFT", L + 2, y - 3)
        empty:SetText("Nothing yet – add a buff above (its name as in your spellbook).")
        y = y - ROWS * 22 - 10
        local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        help:SetWidth(W)
        help:SetJustifyH("LEFT")
        help:SetSpacing(3)
        help:SetText("|cffaaaaaaThe list is for this class (a mage's Ice Armor doesn't show on your warrior); spells you don't know "
            .. "yet are left out. Your buffs can't be seen in a fight on Forever: the icons change when it's over.|r\n"
            .. "|cff808080/wx rebuff – this page   ·   /wx rebuff <name> – add one|r")
        Refresh = function()
            for _, cb in ipairs(checks) do cb:SetChecked(cb.get()) end
            for _, fn in ipairs(paints) do fn() end
            local list = ns.RebuffList()
            local _, cls = UnitClass("player")
            head:SetText("YOUR " .. tostring(cls or ""):upper() .. " BUFFS")
            for i, r in ipairs(rows) do
                local line = list[i]
                if line then
                    r.index = i
                    local cast
                    local wslot, wwhat = WeaponLine(line)
                    for _, n in ipairs(Names(wwhat or line)) do if not cast and Known(n) then cast = n end end
                    r.icon:SetTexture((cast and SpellIcon(cast)) or (wslot and "Interface\\Icons\\Trade_BrewPoison") or "Interface\\Icons\\INV_Misc_QuestionMark")
                    r.line = line
                    if wslot then   -- a weapon: the one it uses, and how many to pick from
                        local cur, opts = ns.RebuffPicked(line)
                        r.text:SetText((wslot == 17 and "Off hand: " or "Main hand: ") .. "|cffffd100" .. tostring(cur) .. "|r"
                            .. (#opts > 1 and ("  |cff808080(" .. #opts .. " in your bags – v to pick)|r") or (#opts == 0 and "  |cff808080(none in your bags)|r" or "")))
                    else
                        r.text:SetText(line .. (cast and "" or "  |cff808080(not known)|r"))
                    end
                    r.pick:SetShown(wslot ~= nil)
                    r.alt:SetShown(wslot == nil)
                    r.split:SetShown(wslot == nil and #Names(line) > 1)
                    if wslot == nil and #Names(line) > 1 then   -- either one: which a click casts, in gold
                        local pick = ns.RebuffCastPick(line)
                        if pick and Known(pick) then cast = pick end
                        local parts = {}
                        for _, n in ipairs(Names(line)) do parts[#parts + 1] = (n == cast) and ("|cffffd100" .. n .. "|r") or n end
                        r.text:SetText(table.concat(parts, " |cff808080or|r ") .. (cast and "" or "  |cff808080(not known)|r"))
                        r.icon:SetTexture((cast and SpellIcon(cast)) or "Interface\\Icons\\INV_Misc_QuestionMark")
                    end
                    r:Show()
                else
                    r:Hide()
                end
            end
            empty:SetShown(#list == 0)
            -- quick add: your class's usual ones you know and haven't added
            local added = {}
            for _, l in ipairs(list) do added[l:lower()] = true end
            local n = 0
            for _, line in ipairs(ns.REBUFF_SUGGEST[cls or ""] or {}) do
                local wslot, wwhat = WeaponLine(line)
                local known = wslot ~= nil and cls == "ROGUE"   -- (poisons: from your bags, nothing to know)
                for _, nm in ipairs(Names(wwhat or line)) do if Known(nm) then known = true end end
                if known and not added[line:lower()] and n < #sugs then
                    n = n + 1
                    sugs[n].line = line
                    SetButtonText(sugs[n], "+ " .. Short(line))
                    sugs[n]:Show()
                end
            end
            for i = n + 1, #sugs do sugs[i]:Hide() end
            sugLab:SetShown(n > 0)
        end
        page:SetScript("OnShow", function() Refresh() end)
        ns.RebuffSettingsRefresh = function() if page:IsShown() then Refresh() end end
        page.contentH = -y + (help:GetStringHeight() or 60) + 40
        ns.AddTab("rebuff", page, true)
    end
end)() end

-- ---------------------------------------------------------------- +Combat / -Combat (WatchX > PvP > Enemies list)
-- Big text mid-screen as a fight starts (+Combat, red) and when it's over (-Combat, green); it fades by itself
-- (the game's animation – no Lua each frame). Not a secure frame: fine in a fight. Unlocked: drag it, wheel: size.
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
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_DISABLED")
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event)
        if not (db() and db().combatText == true) or moving then return end
        ns.Safe("combat text", ns.ShowCombatText, event == "PLAYER_REGEN_DISABLED")
    end)
end

-- ---------------------------------------------------------------- swing timer & wand timer (Settings > WatchX > MORE)
-- Thin bars mid-screen: your melee swing (and the off hand's when you dual-wield), and your wand (Shoot) or a
-- hunter's Auto Shot. Forever's client says when each of your swings goes and how long the next takes (PLAYER_SWING:
-- main hand, off hand, ranged – haste, parries and all): the bars run on that, exact. Until it has said so once (or
-- on a client without it) they're worked out: the melee bar starts with your auto-attack and runs at your attack
-- speed (haste, parries; Heroic Strike / Cleave / Maul / Raptor Strike and a finished cast set it right again), and
-- each wand shot / Auto Shot is a cast the game tells us about. The game's own swing bar can be hidden meanwhile.
-- The fill slides by the game's own animation (no Lua each frame); the seconds left are written 10 times a second
-- while a bar runs. Unlocked: drag it, wheel: size. /wx swing: a test.
do (function()
    local BAR_W, BAR_H, GAP = 220, 14, 3
    local CW = BAR_W - 4   -- the inside: the fill's room
    local NEXT_SWING = { ["Heroic Strike"] = true, ["Cleave"] = true, ["Maul"] = true, ["Raptor Strike"] = true }
    local SHOTS = { [5019] = "Wand", [75] = "Auto Shot" }
    local SHOT_NAMES = { ["Shoot"] = "Wand", ["Auto Shot"] = "Auto Shot" }
    local COLORS = { mh = { 1, 0.74, 0.18 }, oh = { 0.92, 0.48, 0.12 }, Wand = { 0.68, 0.48, 1 },
        ["Auto Shot"] = { 0.4, 0.86, 0.35 } }
    local box, label, bars, ticker
    local autoOn, repeatOn, demo, previewing = false, false, nil, false
    local casts, nCasts = {}, 0   -- the casts with a cast time (by castGUID): finishing one starts the swing over
    local Done, Layout, Tick, BlizzBar
    local known = {}   -- the last speeds read plainly (in a fight the game may hide them)
    local shotKind, shotAt = (select(2, UnitClass("player")) == "HUNTER") and "Auto Shot" or "Wand", 0
    local native = { melee = false, ranged = false }   -- the game has told us a swing (PLAYER_SWING): no guessing
    local log = {}   -- /wx swing why: what the game said lately
    local function Note(text)
        table.insert(log, 1, ("%.1f  %s"):format(GetTime() % 1000, text))
        while #log > 14 do table.remove(log) end
    end

    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local function SwingOn() return demo ~= nil or (db() and db().swingTimer ~= false) end
    local function WandOn() return demo ~= nil or (db() and db().wandTimer ~= false) end
    local function OffOn() return demo ~= nil or (db() and db().swingOffhand ~= false) end   -- a bar for the off hand
    -- your width / height (Settings > Swing & wand timer)
    -- the frame round each bar: "gold" (WatchX's gold edge, a little outside – like the eating and rebuff icons),
    -- "thin" (a fine one on the bar), "none"
    local function FrameStyle()
        local f = db() and db().swingFrame
        return (f == "thin" or f == "none") and f or "gold"
    end
    ns.SwingFrameStyle = FrameStyle
    local function Dims()
        local d = db() or {}
        GAP = FrameStyle() == "gold" and 8 or 3   -- (room for the gold edges between the bars)
        BAR_W = math.max(100, math.min(400, math.floor(tonumber(d.swingWidth) or 220)))
        BAR_H = math.max(8, math.min(30, math.floor(tonumber(d.swingHeight) or 14)))
        CW = BAR_W - 4
    end
    ns.SWING_COLORS = COLORS
    local function Color(key)
        local mine = db() and type(db().swingColors) == "table" and db().swingColors[key]
        if type(mine) == "table" and tonumber(mine[1]) and tonumber(mine[2]) and tonumber(mine[3]) then return mine end
        return COLORS[key] or COLORS.mh
    end
    ns.SwingColor = Color
    local function Speeds()   -- main hand, off hand (nil: none)
        if demo then return demo.mh, demo.oh end
        local ok, mh, oh = pcall(UnitAttackSpeed, "player")
        if not ok then return known.mh, known.oh end
        local hidden = issecretvalue and ((mh ~= nil and issecretvalue(mh)) or (oh ~= nil and issecretvalue(oh)))
        if hidden then return known.mh, known.oh end   -- (a fight: the speed from before it)
        mh, oh = tonumber(mh), tonumber(oh)
        known.mh, known.oh = (mh and mh > 0) and mh or nil, (oh and oh > 0) and oh or nil
        return known.mh, known.oh
    end
    local function RangedSpeed()
        if demo then return demo.r end
        local ok, s = pcall(UnitRangedDamage, "player")
        s = ok and tonumber(Plain(s))
        if s and s > 0 then known.r = s end
        return known.r
    end
    -- is the wand / Auto Shot going? (its start / stop events, or the game asked)
    local function Repeating()
        if demo then return repeatOn end
        if repeatOn then return true end
        local ask = (C_Spell and C_Spell.IsAutoRepeatSpell) or IsAutoRepeatSpell
        if not ask then return false end
        for _, sp in ipairs({ "Shoot", "Auto Shot", 5019, 75 }) do
            local ok, yes = pcall(ask, sp)
            if ok and Plain(yes) and yes ~= 0 then return true end
        end
        return false
    end
    -- a weapon's own speed, from its tooltip ("Speed 2.60") – there even when the game hides your attack speed;
    -- nil: no weapon there (a shield, nothing)
    local base = {}   -- the weapons' own speeds (your haste: the attack speed read / this)
    local function WeaponSpeed(slot)
        local TI = C_TooltipInfo
        if not (TI and TI.GetInventoryItem) then return nil end
        local ok, data = pcall(TI.GetInventoryItem, "player", slot)
        if not ok or type(data) ~= "table" or (issecretvalue and issecretvalue(data)) then return nil end
        for _, l in ipairs(type(data.lines) == "table" and data.lines or {}) do
            for _, k in ipairs({ "rightText", "leftText" }) do
                local t = type(l) == "table" and l[k]
                if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then
                    local v = t:match("Speed%s+(%d+[%.,]%d+)")
                    if v then return tonumber((v:gsub(",", "."))) end
                end
            end
        end
        return nil
    end
    local function SpellName(id)
        if not id then return nil end
        local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
        if not get then return nil end
        local ok, n = pcall(get, id)
        n = ok and Plain(n)
        return type(n) == "string" and n or nil
    end

    -- how full a bar stands, still (0 … 1)
    local function Place(b, frac)
        b.mover:ClearAllPoints()
        b.mover:SetPoint("LEFT", b.clip, "LEFT", -CW * (1 - frac), 0)
    end
    local function Paint(b, text, key)
        local c = Color(key)
        b.colorKey = key
        b.fill:SetVertexColor(c[1], c[2], c[3], 1)
        b.name:SetText(text)
    end
    local function MakeBar(key)
        local b = CreateFrame("Frame", nil, box)
        b:SetSize(BAR_W, BAR_H)
        b.key = key
        local back = b:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(0.08, 0.06, 0.04, 0.9)
        b.clip = CreateFrame("Frame", nil, b)
        b.clip:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
        b.clip:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        if b.clip.SetClipsChildren then b.clip:SetClipsChildren(true) end
        b.mover = CreateFrame("Frame", nil, b.clip)   -- the fill and its spark, slid in from the left
        b.mover:SetSize(CW, BAR_H - 4)
        b.fill = b.mover:CreateTexture(nil, "ARTWORK")
        b.fill:SetAllPoints()
        b.fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        b.spark = b.mover:CreateTexture(nil, "OVERLAY")
        b.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
        b.spark:SetBlendMode("ADD")
        b.spark:SetSize(16, BAR_H * 2)
        b.spark:SetPoint("CENTER", b.mover, "RIGHT", 0, 0)
        b.spark:Hide()
        Place(b, 0)
        if b.mover.CreateAnimationGroup then
            b.ag = b.mover:CreateAnimationGroup()
            b.slide = b.ag:CreateAnimation("Translation")
            b.ag:SetScript("OnFinished", function() Place(b, 1) end)   -- (it would spring back to where it began)
        end
        local edge = CreateFrame("Frame", nil, b)   -- its frame (Settings: gold, thin or none) and the texts
        edge:SetAllPoints()
        edge:SetFrameLevel((b:GetFrameLevel() or 1) + 4)
        b.edge = edge
        b.name = edge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.name:SetPoint("LEFT", b, "LEFT", 6, 0)
        b.left = edge:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.left:SetPoint("RIGHT", b, "RIGHT", -6, 0)
        b:Hide()
        return b
    end

    local function Build()
        if box then return end
        box = CreateFrame("Frame", "WatchXSwing", UIParent)
        box:SetSize(BAR_W, BAR_H)
        box:SetFrameStrata("MEDIUM")
        box:SetClampedToScreen(true)
        box:SetMovable(true)
        box:SetScale(ClampScale(db().swingScale))
        LoadPoint(box, "swingPoint", { "CENTER", "CENTER", 0, -170 })
        box:RegisterForDrag("LeftButton")
        ns.MoveHover(box)
        box:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        box:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "swingPoint")
        end)
        box:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "swingScale", delta)
            SavePoint(self, "swingPoint")
            if label then label:Set(self, "|cffffd100Swing & wand timer|r · drag to move · wheel: size (" .. Pct(self:GetScale()) .. ")") end
        end)
        box:EnableMouse(false)
        Dims()
        bars = { MakeBar("mh"), MakeBar("oh"), MakeBar("r") }
        box:Hide()
        ns.SwingLook()
    end
    ns.SwingBars = function() return bars end   -- (tests)

    -- the bars that show, one under the other from the top
    function Layout()
        local y, n = 0, 0
        for _, b in ipairs(bars) do
            if b:IsShown() then
                b:ClearAllPoints()
                b:SetPoint("TOP", box, "TOP", 0, -y)
                y, n = y + BAR_H + GAP, n + 1
            end
        end
        box:SetHeight(math.max(BAR_H, y - GAP))
        box:SetShown(n > 0)
    end

    -- the seconds left; a ticker only while a bar runs
    function Tick()
        local now, any = GetTime(), false
        for _, b in ipairs(bars or {}) do
            if b.ends and b.ends > now then
                any = true
                b.left:SetText(("%.1f"):format(b.ends - now))
            elseif not b.example then
                b.left:SetText("")
            end
        end
        if any and not ticker and C_Timer and C_Timer.NewTicker then
            ticker = C_Timer.NewTicker(0.1, function() ns.Safe("swing timer", Tick) end)
        elseif not any and ticker then
            ticker:Cancel(); ticker = nil
        end
    end

    -- gone a moment after it filled, unless it starts again
    local function Fade(b)
        local token = {}
        b.fadeToken = token
        C_Timer.After(0.8, function()
            if b.fadeToken ~= token or b.ends or (b.example and (moving or previewing)) then return end
            b:Hide()
            Layout()
        end)
    end

    -- left of total seconds to go (a swing just went: left == total)
    local function Run(b, total, left)
        left = math.max(0, math.min(left, total))
        if b.timer then b.timer:Cancel(); b.timer = nil end
        if b.ag then b.ag:Stop() end
        b.total, b.fadeToken, b.example = total, nil, nil
        b.ends = GetTime() + left
        Place(b, 1 - left / total)
        b.spark:Show()
        b:Show()
        Layout()
        if left <= 0 then Done(b) return end
        if b.ag then
            b.slide:SetOffset(CW * left / total, 0)
            b.slide:SetDuration(left)
            b.ag:Play()
        end
        b.timer = C_Timer.NewTimer(left, function() b.timer = nil; ns.Safe("swing timer", Done, b) end)
        Tick()
    end

    function Done(b)
        b.ends = nil
        if b.ag then b.ag:Stop() end
        Place(b, 1)
        b.spark:Hide()
        if b.key ~= "r" then
            if autoOn and SwingOn() and native.melee then Tick() return end   -- full: the game says when it swings
            local mh, oh = Speeds()
            local s = b.key == "mh" and mh or (OffOn() and oh)
            if autoOn and s and SwingOn() then Run(b, s, s) return end   -- still attacking: the next swing
        elseif WandOn() and Repeating() then
            if native.ranged then Tick() return end
            local s = RangedSpeed()   -- still shooting: the next shot (each shot the game shows sets it right)
            if s then Run(b, s, s) return end
        end
        Tick()
        Fade(b)
    end

    local function Names(oh)
        Paint(bars[1], oh and "Main hand" or "Swing", "mh")
        Paint(bars[2], "Off hand", "oh")
    end
    -- the auto-attack started: a swing now (unless the last one's time isn't up yet – then that one goes first)
    local function StartSwing()
        if not SwingOn() then return end
        Build()
        local mh, oh = Speeds()
        if not OffOn() then oh = nil end
        Names(oh)
        if native.melee then return end   -- (the game's PLAYER_SWING starts the bars)
        if mh and not bars[1].ends then Run(bars[1], mh, mh) end
        if oh and not bars[2].ends then Run(bars[2], oh, oh) end
    end
    -- a swing went now (Heroic Strike …), or a cast finished (both hands start over)
    local function Swung(both)
        if not (SwingOn() and bars) or native.melee then return end
        local mh, oh = Speeds()
        if not OffOn() then oh = nil end
        if mh and (autoOn or bars[1].ends) then Names(oh); Run(bars[1], mh, mh) end
        if both and oh and (autoOn or bars[2].ends) then Run(bars[2], oh, oh) end
    end
    -- haste came or went: the rest of the swing at the new speed
    local function Rehaste()
        if not bars or native.melee then return end
        local mh, oh = Speeds()
        local now = GetTime()
        for i, s in ipairs({ mh or false, oh or false }) do
            local b = bars[i]
            if s and b.ends and b.total and math.abs(s - b.total) > 0.01 then
                Run(b, s, (b.ends - now) * s / b.total)
            end
        end
    end
    -- you parried: your next swing comes sooner (40 % of the swing, but never under 20 % left)
    local function Parried()
        local b = bars and bars[1]
        if not (b and b.ends and b.total) or native.melee then return end
        local left = b.ends - GetTime()
        local cut = math.min(0.4 * b.total, left - 0.2 * b.total)
        if cut > 0 then Run(b, b.total, left - cut) end
    end
    -- a wand shot / Auto Shot went: the next in your ranged speed
    local function Shot(kind)
        if not WandOn() then return end
        local s = RangedSpeed()
        if not s then return end
        Build()
        shotKind, shotAt = kind, GetTime()
        Paint(bars[3], kind, kind)
        if native.ranged then return end   -- (just its name: the game's PLAYER_SWING runs the bar)
        Run(bars[3], s, s)
    end

    -- another weapon on (or the off hand's taken off): its speed at once – read from the game, or (hidden in a
    -- fight) the weapon's own speed with the haste you had; attacking: both hands start a fresh swing
    local function Rearmed()
        local okA, mh, oh = pcall(UnitAttackSpeed, "player")
        local hidden = not okA or (issecretvalue and ((mh ~= nil and issecretvalue(mh)) or (oh ~= nil and issecretvalue(oh))))
        local bm, bo = WeaponSpeed(16), WeaponSpeed(17)
        if hidden and bm then
            local ratio = (known.mh and base.mh and base.mh > 0) and known.mh / base.mh or 1
            known.mh, known.oh = bm * ratio, bo and bo * ratio or nil
        end
        if bm then base.mh, base.oh = bm, bo end
        local m, o = Speeds()
        if not (autoOn and SwingOn() and bars) then return end
        if not OffOn() then o = nil end
        if native.melee and not bo then o = nil end   -- (no weapon in the off hand any more)
        Names(o)
        if m and not native.melee then Run(bars[1], m, m) end
        if o and not native.melee then Run(bars[2], o, o)
        elseif o then -- (the game starts its bar with its first swing)
        elseif bars[2]:IsShown() then
            local b = bars[2]
            if b.timer then b.timer:Cancel(); b.timer = nil end
            if b.ag then b.ag:Stop() end
            b.ends = nil
            b:Hide()
            Layout()
            Tick()
        end
    end

    local function OnEvent(e, unit, a2, a3)
        if e ~= "UNIT_COMBAT" and (e:find("AUTOREPEAT") or e:find("COMBAT") or unit == "player") then
            local id = a3 ~= nil and (Plain(a3) or "hidden") or ""
            Note(e:gsub("^UNIT_SPELLCAST_", ""):gsub("^PLAYER_", "") .. (id ~= "" and ("  " .. tostring(id) .. " " .. (SpellName(Plain(a3)) or "")) or ""))
        end
        if demo then return end
        if e == "PLAYER_SWING" then
            -- the game: a swing went, the next in dur seconds (0 main hand, 1 off hand, 2 ranged)
            local dur, kind = Plain(unit), Plain(a2)
            Note(("SWING  %s s  %s"):format(tostring(dur or "hidden"), tostring(kind or "hidden")))
            if type(dur) ~= "number" or dur <= 0 or dur ~= dur or dur == math.huge then return end
            if kind == 0 or kind == 1 then   -- (a swing that went: you're in melee of who you hit – the range box)
                ns.meleeSwing = { at = GetTime(), dur = dur, guid = UnitGUID and Plain(UnitGUID("target")) }
                if not SwingOn() or (kind == 1 and not OffOn()) then return end
                native.melee = true
                Build()
                local _, oh = Speeds()
                Names((kind == 1 or bars[2].ends or (OffOn() and oh)) and true or nil)
                Run(bars[kind + 1], dur, dur)
            elseif kind == 2 then
                if not WandOn() then return end
                native.ranged = true
                Build()
                shotAt = GetTime()
                Paint(bars[3], shotKind, shotKind)
                Run(bars[3], dur, dur)
            end
            return
        elseif e == "WEAPON_SLOT_CHANGED" then
            Rearmed()
            return
        elseif e == "PLAYER_EQUIPMENT_CHANGED" then
            if unit == 16 or unit == 17 then Rearmed() end
            return
        elseif e == "PLAYER_ENTERING_WORLD" or e == "PLAYER_REGEN_ENABLED" then
            if e == "PLAYER_ENTERING_WORLD" then base.mh, base.oh = WeaponSpeed(16), WeaponSpeed(17); Speeds() end
            BlizzBar()
            return
        end
        if e == "PLAYER_ENTER_COMBAT" then
            autoOn = true
            StartSwing()
        elseif e == "PLAYER_LEAVE_COMBAT" then
            autoOn = false
            for i = 1, 2 do local b = bars and bars[i]; if b and b:IsShown() and not b.ends then Fade(b) end end
        elseif e == "START_AUTOREPEAT_SPELL" then
            repeatOn = true
        elseif e == "STOP_AUTOREPEAT_SPELL" then
            repeatOn = false
            local b = bars and bars[3]
            if b and b:IsShown() and not b.ends then Fade(b) end
        elseif unit ~= "player" then
            return
        elseif e == "UNIT_ATTACK_SPEED" then
            Rehaste()
        elseif e == "UNIT_COMBAT" then
            if Plain(a2) == "PARRY" then Parried() end
        elseif e == "UNIT_SPELLCAST_START" then
            local guid = Plain(a2)
            if guid then
                if nCasts > 40 then wipe(casts); nCasts = 0 end
                casts[guid], nCasts = true, nCasts + 1
            end
        elseif e == "UNIT_SPELLCAST_FAILED" or e == "UNIT_SPELLCAST_INTERRUPTED" then
            local guid = Plain(a2)
            if guid then casts[guid] = nil end
        elseif e == "UNIT_SPELLCAST_SUCCEEDED" then
            local guid, id = Plain(a2), Plain(a3)
            local hadCast = guid and casts[guid]
            if guid then casts[guid] = nil end
            local name = SpellName(id)
            local shot = (id and SHOTS[id]) or (name and SHOT_NAMES[name])
            if shot then Shot(shot)
            elseif name and NEXT_SWING[name] then Swung(false)
            elseif hadCast then Swung(true)
            elseif id == nil and a3 ~= nil and Repeating() and WandOn() and not native.ranged then
                -- hidden in a fight: while you shoot, a cast that comes about one shot after the last is the next shot
                local s = RangedSpeed()
                if s and GetTime() - shotAt > s * 0.6 then Shot(shotKind) end
            end
        end
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTER_COMBAT", "PLAYER_LEAVE_COMBAT", "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL",
                         "PLAYER_EQUIPMENT_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_SWING", "WEAPON_SLOT_CHANGED",
                         "PLAYER_REGEN_ENABLED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    for _, e in ipairs({ "UNIT_ATTACK_SPEED", "UNIT_COMBAT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_SUCCEEDED",
                         "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED" }) do
        if not pcall(ev.RegisterUnitEvent, ev, e, "player") then pcall(ev.RegisterEvent, ev, e) end
    end
    ev:SetScript("OnEvent", function(_, e, ...) ns.Safe("swing timer", OnEvent, e, ...) end)

    -- The game's own swing bar (Options: showSwingTimer): hidden while WatchX's bars are on (if you like – a tick in
    -- Settings), and put back as it was when you switch WatchX's off. A fight: done after it.
    function BlizzBar()
        if not db() or not GetCVar or not SetCVar then return end
        local cur = GetCVar("showSwingTimer")
        if cur == nil then return end   -- (a client without it)
        local d = db()
        local want = (d.swingTimer ~= false or d.wandTimer ~= false) and d.swingHideBlizz ~= false
        if InCombatLockdown and InCombatLockdown() then return end
        if want and cur ~= "0" then
            if pcall(SetCVar, "showSwingTimer", "0") then d.blizzSwingWas = cur end
        elseif not want and d.blizzSwingWas then
            if pcall(SetCVar, "showSwingTimer", d.blizzSwingWas) then d.blizzSwingWas = nil end
        end
    end
    ns.SwingBlizzBar = BlizzBar

    -- /wx swing why: what the game told the timer lately
    function ns.SwingWhy()
        local P = ns.Print or print
        local function plain(v) return v == nil and "none" or (issecretvalue and issecretvalue(v)) and "hidden" or tostring(v) end
        local okA, mh, oh = pcall(UnitAttackSpeed, "player")
        local okR, r = pcall(UnitRangedDamage, "player")
        P(("Swing timer: %s · wand timer: %s"):format(SwingOn() and "on" or "|cffff6060off|r", WandOn() and "on" or "|cffff6060off|r"))
        P(("Speed now: main hand %s, off hand %s, ranged %s  (kept: %s / %s / %s)"):format(okA and plain(mh) or "?",
            okA and plain(oh) or "?", okR and plain(r) or "?", tostring(known.mh), tostring(known.oh), tostring(known.r)))
        P(("Weapons' own speed: main hand %s, off hand %s"):format(tostring(WeaponSpeed(16)), tostring(WeaponSpeed(17))))
        P(("Attacking: %s · shooting: %s"):format(tostring(autoOn), tostring(Repeating())))
        P(("The game's swings (exact): melee %s, ranged %s · its own swing bar: %s"):format(
            native.melee and "|cff40ff40yes|r" or "not yet", native.ranged and "|cff40ff40yes|r" or "not yet",
            tostring(GetCVar and GetCVar("showSwingTimer") or "none")))
        P("Lately (newest first):")
        for _, l in ipairs(log) do P("  " .. l) end
        if #log == 0 then P("  nothing yet – attack or shoot something, then /wx swing why") end
    end

    -- the look: your size, colours, texts – on every bar (a running one carries on)
    function ns.SwingLook()
        if not box then return end
        Dims()
        local d = db() or {}
        local now = GetTime()
        box:SetWidth(BAR_W)
        local style = FrameStyle()
        for _, b in ipairs(bars) do
            b:SetSize(BAR_W, BAR_H)
            b.mover:SetSize(CW, BAR_H - 4)
            if b.edgeStyle ~= style then
                b.edgeStyle = style
                local e = b.edge
                e:ClearAllPoints()
                if style == "gold" then
                    e:SetPoint("TOPLEFT", b, "TOPLEFT", -4, 4); e:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 4, -4)
                else
                    e:SetAllPoints(b)
                end
                if style == "none" then
                    if e.SetBackdrop then e:SetBackdrop(nil) end
                elseif Backdrop(e, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = style == "gold" and 12 or 8 }) then
                    e:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], style == "gold" and 1 or 0.9)
                end
            end
            b.spark:SetSize(16, BAR_H * 2)
            b.fill:SetTexture(d.swingFlat == true and "Interface\\Buttons\\WHITE8X8" or "Interface\\TargetingFrame\\UI-StatusBar")
            local font = BAR_H >= 20 and "GameFontHighlight" or "GameFontHighlightSmall"
            if b.name.SetFontObject then b.name:SetFontObject(font); b.left:SetFontObject(font) end
            b.name:SetShown(d.swingNames ~= false)
            b.left:SetShown(d.swingTime ~= false)
            if b.colorKey then local c = Color(b.colorKey); b.fill:SetVertexColor(c[1], c[2], c[3], 1) end
            if b.ends and b.total then Run(b, b.total, b.ends - now)
            else Place(b, b.example and 0.6 or 1) end
        end
        Layout()
    end

    -- switched off in Settings: its bars go at once
    function ns.RefreshSwing()
        if not bars then BlizzBar() return end
        for i, b in ipairs(bars) do
            if not (i == 3 and WandOn() or i == 1 and SwingOn() or i == 2 and SwingOn() and OffOn()) then
                if b.timer then b.timer:Cancel(); b.timer = nil end
                if b.ag then b.ag:Stop() end
                b.ends, b.example = nil, nil
                b:Hide()
            end
        end
        if moving or previewing then ns.SwingExamples(true, previewing) end
        BlizzBar()
        ns.SwingLook()
        Tick()
    end

    -- an example of each bar that's on, to place it by (unlocked) or to see your look (the settings page open);
    -- all: the off hand's too, with one weapon
    function ns.SwingExamples(on, all)
        if on then
            Build()
            local _, oh = Speeds()
            oh = OffOn() and (oh or all) or nil
            Names(oh)
            for i, b in ipairs(bars) do
                local want = (i == 1 and SwingOn()) or (i == 2 and SwingOn() and oh) or (i == 3 and WandOn())
                if want and not b.ends then
                    if i == 3 then Paint(b, "Wand", "Wand") end
                    b.example = true
                    b.fadeToken = nil
                    Place(b, 0.6)
                    b.spark:Show()
                    b.left:SetText(i == 3 and "1.6" or i == 2 and "1.9" or "2.6")
                    b:Show()
                elseif not want and b.example then
                    b.example = nil; b.spark:Hide(); b:Hide()
                end
            end
            Layout()
        elseif bars then
            for _, b in ipairs(bars) do
                if b.example then b.example = nil; b.left:SetText(""); b.spark:Hide(); b:Hide() end
            end
            Layout()
        end
    end
    function ns.SwingPreview(on)
        previewing = on and true or false
        if on then ns.SwingExamples(true, true)
        elseif moving then ns.SwingExamples(true) else ns.SwingExamples(false) end
    end

    -- unlocked: drag it, wheel: size
    function ns.SwingMove(on)
        if on then
            if not (SwingOn() or WandOn()) then return end
            ns.SwingExamples(true, previewing)
            box:EnableMouse(true)
            box:EnableMouseWheel(true)
            label = label or MakeLabel("WatchXSwingLabel")
            label:Set(box, "|cffffd100Swing & wand timer|r · drag to move · wheel: size (" .. Pct(box:GetScale()) .. ")")
        elseif box then
            if box.dragging then box.dragging = nil; box:StopMovingOrSizing() end
            box:EnableMouse(false)
            box:EnableMouseWheel(false)
            if label then label:Hide() end
            ns.SwingExamples(previewing, true)
        end
    end

    -- Settings > WatchX > Swing & wand timer
    function ns.OpenSwingSettings() ns.OpenWindow("swing") end
    function ns.BuildSwingSettings()
        local page = CreateFrame("Frame", "WatchXSwingOptions", UIParent)
        page:Hide()
        local L, CTRL = 20, 200
        local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
        title:SetText("Swing & wand timer")
        local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText("your next melee swing and wand shot, mid-screen  ·  the bars show here while this page is open")
        local y, refresh = -50, {}
        local function changed() ns.RefreshSwing(); for _, fn in ipairs(refresh) do fn() end end
        local function heading(text)
            y = y - 8
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
            h:SetText(text)
            h:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
            y = y - 22
        end
        local function check(label, hint, key, default)
            local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
            local function get() if default then return db()[key] ~= false end return db()[key] == true end
            cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; changed() end)
            refresh[#refresh + 1] = function() cb:SetChecked(get()) end
            y = y - rowH
        end
        local function stepper(label, hint, key, default, step, lo, hi, fmt)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText(label)
            local val = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            local function get() return tonumber(db()[key]) or default end
            local function go(d)
                local v = math.max(lo, math.min(hi, get() + d))
                db()[key] = math.floor(v * 100 + 0.5) / 100
                if key == "swingScale" and box then box:SetScale(ClampScale(db().swingScale)) end
                changed()
            end
            local minus = FlatButton(page, "-", 24, 20, function() go(-step) end)
            minus:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            val:SetPoint("LEFT", minus, "RIGHT", 2, 0)
            val:SetWidth(48)
            local plus = FlatButton(page, "+", 24, 20, function() go(step) end)
            plus:SetPoint("LEFT", val, "RIGHT", 2, 0)
            if hint then
                local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                h:SetPoint("LEFT", plus, "RIGHT", 10, 0)
                h:SetText(hint)
            end
            refresh[#refresh + 1] = function() val:SetText(fmt(get())) end
            y = y - 27
        end
        -- a colour: a swatch to click (the game's colour picker)
        local function Pick(key)
            ns.PickColor(Color(key), function(r, g, b)
                db().swingColors = type(db().swingColors) == "table" and db().swingColors or {}
                db().swingColors[key] = { r, g, b }
                changed()
            end)
        end
        local function swatch(label, key, x)
            local b = CreateFrame("Button", nil, page)
            b:SetSize(44, 18)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", x + 110, y)
            local edge = b:CreateTexture(nil, "BACKGROUND")
            edge:SetAllPoints()
            edge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.9)
            local fill = b:CreateTexture(nil, "ARTWORK")
            fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.2)
            b:SetScript("OnClick", function() Pick(key) end)
            b:SetScript("OnEnter", function(self) Tip(self, label, "Click: pick its colour") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", x + 4, y - 2)
            lab:SetText(label)
            refresh[#refresh + 1] = function() local c = Color(key); fill:SetColorTexture(c[1], c[2], c[3], 1) end
        end

        heading("BARS")
        check("Swing timer", "your melee swings – one bar with a two-hander", "swingTimer", true)
        check("Off-hand bar", "a weapon in each hand: a second bar for the off hand", "swingOffhand", true)
        check("Wand timer", "your wand shots – a hunter's Auto Shot", "wandTimer", true)
        check("Hide the game's own swing bar", "while WatchX's is on – put back when you switch WatchX's off", "swingHideBlizz", true)
        heading("LOOK")
        check("Names on the bars", "Swing / Main hand / Off hand / Wand", "swingNames", true)
        check("Seconds left on the bars", nil, "swingTime", true)
        check("Flat colour", "off: the game's shiny bar", "swingFlat", false)
        do
            local NAMES = { gold = "Gold", thin = "Thin", none = "None" }
            local NEXT = { gold = "thin", thin = "none", none = "gold" }
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Frame")
            local b = FlatButton(page, "", 98, 20)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            b:SetScript("OnClick", function() db().swingFrame = NEXT[FrameStyle()]; changed() end)
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", b, "RIGHT", 10, 0)
            h:SetText("click: gold (like WatchX's icons) · thin · none")
            refresh[#refresh + 1] = function() SetButtonText(b, NAMES[FrameStyle()] .. "  |cff999999»|r") end
            y = y - 27
        end
        stepper("Width", "normal 220", "swingWidth", 220, 20, 100, 400, function(v) return tostring(math.floor(v)) end)
        stepper("Height", "normal 14", "swingHeight", 14, 2, 8, 30, function(v) return tostring(math.floor(v)) end)
        stepper("Size", "or the wheel over it, unlocked", "swingScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
        heading("COLOURS")
        swatch("Swing / main", "mh", L); swatch("Off hand", "oh", L + 200); y = y - 26
        swatch("Wand", "Wand", L); swatch("Auto Shot", "Auto Shot", L + 200); y = y - 30
        local reset = Button(page, "Normal colours", 130, 22, function() db().swingColors = nil; changed() end)
        reset:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        local test = Button(page, "Test", 80, 22, function() ns.SwingDemo() end)
        test:SetPoint("LEFT", reset, "RIGHT", 8, 0)
        local th = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        th:SetPoint("LEFT", test, "RIGHT", 10, 0)
        th:SetText("12 s of swings and wand shots  ·  Unlock bars (top) to move it")
        y = y - 40
        local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        help:SetWidth(600)
        help:SetJustifyH("LEFT")
        help:SetSpacing(4)
        help:SetText(table.concat({
            "|cffffd100HOW IT KNOWS|r",
            "WoW Forever tells addons when each of your swings and shots goes and how long the next one takes "
                .. "(haste, parries and all) – the bars run on that, exact. The game's own swing bar shows the same: "
                .. "WatchX hides it while its bars are on (untick above to keep both).",
            "|cff808080/wx swing – a test  ·  /wx swing why – what the game told it lately|r",
        }, "\n"))
        page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.SwingPreview(true) end)
        page:SetScript("OnHide", function() ns.SwingPreview(false) end)
        page.contentH = -y + (help:GetStringHeight() or 100) + 40
        ns.AddTab("swing", page, true)
    end

    -- /wx swing: 12 s of made-up swings (main hand 2.6 s, off hand 1.9 s) and wand shots (1.6 s)
    function ns.SwingDemo()
        if moving then ns.StopMove() end
        Build()
        local token = {}
        demo = { mh = 2.6, oh = 1.9, r = 1.6, token = token }
        autoOn, repeatOn = true, true
        for _, b in ipairs(bars) do b.ends = nil end
        StartSwing()
        Shot("Wand")
        local shots = C_Timer.NewTicker(1.6, function() if demo and demo.token == token then Shot("Wand") end end)
        ns.Print("Swing & wand timer: a 12 s test – main hand 2.6 s, off hand 1.9 s, wand 1.6 s. Unlock bars to move it.")
        C_Timer.After(12, function()
            shots:Cancel()
            if not (demo and demo.token == token) then return end
            autoOn, repeatOn = false, false   -- (each bar fills up once more, then goes)
            C_Timer.After(4, function() if demo and demo.token == token then demo = nil end end)
        end)
    end
end)() end

-- ---------------------------------------------------------------- export / import (/wx export)
-- Everything WatchX keeps is for the whole account (all your characters): settings and profiles (and which profile
-- each character uses), and – if ticked – the Enemies history (KOS, avoid, notes), KOS guilds and bounties, and your
-- phone links (private: off unless ticked). One line of text to copy and keep; pasting it back shows what's in it
-- first. It's read by a small parser of our own, never run as code: a pasted text can only set saved values.
do (function()
    -- what goes where. Caches the addon fills by itself, and the logs, are never exported.
    local NEVER = { roles = true, log = true, previousLog = true, recipes = true, xpFoods = true, methodFailed = true,
        mobs = true, exitAt = true, exitWhy = true, chatlogOn = true }
    local ENEMIES = { enemies = true, kosGuilds = true, wanted = true }
    local SECRET = { discordWebhook = true, ntfyUrl = true, discordMention = true, bridgeKey = true }

    -- ---- the text: s<len>:<bytes> | n<number>; | t | f | { key value … }
    local function Ser(v, out, depth)
        local t = type(v)
        if t == "string" then out[#out + 1] = "s" .. #v .. ":" .. v
        elseif t == "number" then out[#out + 1] = "n" .. string.format("%.17g", v) .. ";"
        elseif t == "boolean" then out[#out + 1] = v and "t" or "f"
        elseif t == "table" and depth < 24 then
            out[#out + 1] = "{"
            for k, x in pairs(v) do
                local kt, xt = type(k), type(x)
                if (kt == "string" or kt == "number") and (xt == "string" or xt == "number" or xt == "boolean" or xt == "table") then
                    Ser(k, out, depth + 1); Ser(x, out, depth + 1)
                end
            end
            out[#out + 1] = "}"
        else
            out[#out + 1] = "f"
        end
    end
    local function Parse(s, i, depth)   -- value, next position (nil when it isn't ours)
        local c = s:sub(i, i)
        if c == "s" then
            local len, rest = s:match("^(%d+):()", i + 1)
            len = tonumber(len)
            if not len or rest + len - 1 > #s then return nil end
            return s:sub(rest, rest + len - 1), rest + len
        elseif c == "n" then
            local num, rest = s:match("^([%-%d%.eE+naif]+);()", i + 1)
            num = tonumber(num)
            if not num then return nil end
            return num, rest
        elseif c == "t" then return true, i + 1
        elseif c == "f" then return false, i + 1
        elseif c == "{" and depth < 24 then
            local t = {}
            i = i + 1
            while s:sub(i, i) ~= "}" do
                if i > #s then return nil end
                local k, v
                k, i = Parse(s, i, depth + 1)
                if k == nil or (type(k) ~= "string" and type(k) ~= "number") then return nil end
                v, i = Parse(s, i, depth + 1)
                if v == nil then return nil end
                t[k] = v
            end
            return t, i + 1
        end
        return nil
    end
    -- base64: the text has no "|" (the chat box reads those as codes) and no line breaks
    local B = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    local ENC, DEC = {}, {}
    for i = 1, 64 do ENC[i - 1] = B:sub(i, i); DEC[B:byte(i)] = i - 1 end
    local function Enc(s)
        local out, n = {}, #s
        for i = 1, n, 3 do
            local a, b, c = s:byte(i, i + 2)
            local v = a * 65536 + (b or 0) * 256 + (c or 0)
            local d1, d2 = math.floor(v / 262144) % 64, math.floor(v / 4096) % 64
            local d3, d4 = math.floor(v / 64) % 64, v % 64
            out[#out + 1] = ENC[d1] .. ENC[d2] .. (b and ENC[d3] or "=") .. (c and ENC[d4] or "=")
        end
        return table.concat(out)
    end
    local function Dec(s)
        s = s:gsub("[^%w%+/=]", "")
        local out = {}
        for i = 1, #s, 4 do
            local c1, c2, c3, c4 = s:byte(i, i + 3)
            local d1, d2, d3, d4 = DEC[c1], DEC[c2], DEC[c3 or 0], DEC[c4 or 0]
            if d1 == nil or d2 == nil then break end
            local v = d1 * 262144 + d2 * 4096 + (d3 or 0) * 64 + (d4 or 0)
            local a, b, c = math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256
            out[#out + 1] = string.char(a) .. (d3 and string.char(b) or "") .. (d4 and string.char(c) or "")
        end
        return table.concat(out)
    end
    local function Sum(s)   -- a check that it came back whole
        local h = 0
        for i = 1, #s do h = (h * 31 + s:byte(i)) % 16777213 end
        return h
    end

    function ns.MakeExport(opts)
        local d = db()
        if ns.SaveProfile then ns.SaveProfile() end   -- (the active profile as it is now)
        if ns.SaveCharLayout then ns.SaveCharLayout() end   -- (this character's rebuff layout as it is now)
        local pick = {}
        for k, v in pairs(d) do
            local enemy = ENEMIES[k]
            if not NEVER[k] and ((enemy and opts.enemies) or (SECRET[k] and opts.secrets)
                    or (not enemy and not SECRET[k] and opts.settings)) then
                pick[k] = v
            end
        end
        local out = {}
        Ser({ v = 1, what = { settings = opts.settings or nil, enemies = opts.enemies or nil, secrets = opts.secrets or nil },
              at = time(), data = pick }, out, 0)
        local body = table.concat(out)
        return "WATCHX1:" .. #body .. ":" .. Sum(body) .. ":" .. Enc(body)
    end
    function ns.ReadExport(text)   -- the export table, or nil + why
        text = tostring(text or ""):gsub("%s", "")
        local len, sum, data = text:match("^WATCHX1:(%d+):(%d+):(.+)$")
        if not len then return nil, "That isn't a WatchX export (it starts with WATCHX1:)." end
        local body = Dec(data)
        if #body ~= tonumber(len) or Sum(body) ~= tonumber(sum) then
            return nil, "The text is cut or changed – copy all of it (Ctrl+A, Ctrl+C) and try again."
        end
        local t = Parse(body, 1, 0)
        if type(t) ~= "table" or type(t.data) ~= "table" then return nil, "The text couldn't be read." end
        return t
    end
    -- settings: replaced (yours are lost – an export first is a good idea); enemies, KOS guilds, bounties: merged
    function ns.ApplyExport(t)
        local d = db()
        local n = { settings = 0, enemies = 0 }
        for k, v in pairs(t.data) do
            if k == "enemies" and type(v) == "table" then
                d.enemies = d.enemies or {}
                for key, r in pairs(v) do
                    if type(r) == "table" then
                        local mine = d.enemies[key]
                        if not mine then d.enemies[key] = r; n.enemies = n.enemies + 1
                        else
                            mine.kos = mine.kos or r.kos
                            mine.avoid = mine.avoid or r.avoid
                            mine.note = mine.note or r.note
                            mine.kills = math.max(tonumber(mine.kills) or 0, tonumber(r.kills) or 0)
                            mine.deaths = math.max(tonumber(mine.deaths) or 0, tonumber(r.deaths) or 0)
                        end
                    end
                end
            elseif (k == "kosGuilds" or k == "wanted") and type(v) == "table" then
                d[k] = type(d[k]) == "table" and d[k] or {}
                for key, x in pairs(v) do if d[k][key] == nil then d[k][key] = x end end
            elseif not NEVER[k] then
                d[k] = v
                n.settings = n.settings + 1
            end
        end
        if t.data.charLayout and ns.LoadCharLayout then ns.LoadCharLayout() end   -- (this character's, if it came along)
        return n
    end

    -- ---- the window
    local win
    local function Build()
        win = CreateFrame("Frame", "WatchXExport", UIParent)
        win:SetFrameStrata("DIALOG")
        win:SetSize(520, 390)
        win:SetPoint("CENTER")
        win:SetClampedToScreen(true)
        win:EnableMouse(true)
        win:SetMovable(true)
        win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart", win.StartMoving)
        win:SetScript("OnDragStop", win.StopMovingOrSizing)
        Flat(win)
        tinsert(UISpecialFrames, "WatchXExport")
        local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 14, -12)
        title:SetText("Export / import")
        local sub = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText("all your characters – keep it in a text file, or move it to another PC")
        local x = Button(win, "x", 22, 22, function() win:Hide() end)
        x:SetPoint("TOPRIGHT", -8, -8)
        win.opts = { settings = true, enemies = true, secrets = false }
        local y = -40
        local function check(key, label, hint)
            local cb = ns.CheckBox(win)
            cb:SetSize(24, 24)
            cb:SetPoint("TOPLEFT", 10, y)
            local t = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            t:SetPoint("LEFT", cb, "RIGHT", 2, 1)
            t:SetText(label .. (hint and ("  |cff808080" .. hint .. "|r") or ""))
            cb:SetChecked(win.opts[key])
            cb:SetScript("OnClick", function(self) win.opts[key] = self:GetChecked() and true or false end)
            y = y - 24
        end
        check("settings", "Settings & profiles", "and which profile each character uses")
        check("enemies", "Enemies, KOS, notes & bounties", "the players you've met")
        check("secrets", "Phone links", "|cffff8040private – your Discord / ntfy links: only for yourself|r")
        local mk = Button(win, "Export", 100, 22, function()
            local ok, text = pcall(ns.MakeExport, win.opts)
            win.box:SetText(ok and text or "")
            win.box:SetFocus()
            win.box:HighlightText()
            win.status:SetText(ok and ("|cff40ff40Ready|r – Ctrl+C to copy (" .. math.floor(#text / 1024 + 0.5) .. " kB of text).")
                or ("|cffff6060Couldn't make it:|r " .. tostring(text)))
            win.pending = nil
            win.imp:SetText("Import")
        end)
        mk:SetPoint("TOPLEFT", 14, y - 4)
        win.imp = Button(win, "Import", 100, 22, function()
            if win.pending then   -- the second click: do it
                local n = ns.ApplyExport(win.pending)
                win.pending = nil
                win.imp:SetText("Import")
                win.status:SetText("|cff40ff40Imported|r: " .. n.settings .. " settings, " .. n.enemies
                    .. " new players. |cffffd100Reload to use it all.|r")
                win.reload:Show()
                return
            end
            local t, why = ns.ReadExport(win.box:GetText())
            if not t then win.status:SetText("|cffff6060" .. why .. "|r") return end
            local w, parts = t.what or {}, {}
            if w.settings then parts[#parts + 1] = "settings & profiles (yours are replaced)" end
            if w.enemies then parts[#parts + 1] = "enemies, KOS & bounties (added to yours)" end
            if w.secrets then parts[#parts + 1] = "|cffff8040phone links|r" end
            win.pending = t
            win.imp:SetText("|cffffd100Yes, import|r")
            win.status:SetText("From " .. (t.at and date("%d %b %Y %H:%M", t.at) or "?") .. ": " .. table.concat(parts, ", ")
                .. ". Click again to import.")
        end)
        win.imp:SetPoint("LEFT", mk, "RIGHT", 8, 0)
        win.reload = Button(win, "Reload now", 100, 22, function() ReloadUI() end)
        win.reload:SetPoint("LEFT", win.imp, "RIGHT", 8, 0)
        win.reload:Hide()
        win.status = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        win.status:SetPoint("TOPLEFT", 14, y - 32)
        win.status:SetWidth(490)
        win.status:SetJustifyH("LEFT")
        -- the text: a scrolling box (paste an export here to import it)
        local sf = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
        sf:SetPoint("TOPLEFT", 14, y - 52)
        sf:SetPoint("BOTTOMRIGHT", -32, 14)
        local bg = win:CreateTexture(nil, "BACKGROUND", nil, 1)
        bg:SetPoint("TOPLEFT", sf, -4, 4); bg:SetPoint("BOTTOMRIGHT", sf, 4, -4)
        bg:SetColorTexture(0, 0, 0, 0.5)
        local box = CreateFrame("EditBox", nil, sf)
        box:SetMultiLine(true)
        box:SetAutoFocus(false)
        box:SetFontObject("GameFontHighlightSmall")
        box:SetWidth(460)
        if box.SetMaxLetters then box:SetMaxLetters(0) end
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        box:SetScript("OnTextChanged", function(_, user) if user then win.pending = nil; win.imp:SetText("Import") end end)
        sf:SetScrollChild(box)
        win.box = box
        win:Hide()
    end
    function ns.ShowExport(import)
        if not win then Build() end
        win.pending = nil
        win.imp:SetText("Import")
        win.reload:Hide()
        win.box:SetText("")
        win.status:SetText(import and "Paste an export below (Ctrl+V), then click Import."
            or "Tick what to take with you, then click Export – or paste one below and click Import.")
        win:Show()
        if import then win.box:SetFocus() end
    end
end)() end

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
local PLATE_ICON = 22   -- the size the healer + is drawn for; it's scaled with the icon
function ns.PlateSize() return math.max(12, math.min(40, tonumber(db().plateSize) or PLATE_ICON)) end
-- where the icons sit: moved from just above the nameplate (others' nameplate addons are taller or shorter)
function ns.PlateOffset()
    return math.max(-80, math.min(80, tonumber(db().plateX) or 0)), math.max(-60, math.min(100, tonumber(db().plateY) or 8))
end
local plateIcons, plateUnits = {}, {}   -- nameplate frame -> icon; nameplate unit -> true while it's up

local function Readable(v)
    if type(issecretvalue) == "function" then
        local ok, s = pcall(issecretvalue, v)
        if ok and s then return nil end
    end
    return v
end

local function PlateFor(unit)
    if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return end
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" then return end
    local okF, forbidden = pcall(function() return plate.IsForbidden and plate:IsForbidden() end)
    if not okF or forbidden then return end
    return plate
end

local function PlateIcon(plate)
    local f = plateIcons[plate]
    if f then return f end
    f = CreateFrame("Frame", nil, plate)
    f:SetSize(PLATE_ICON, PLATE_ICON)
    f:SetPoint("BOTTOM", plate, "TOP", ns.PlateOffset())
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

local function UpdatePlate(unit, fresh)
    local plate = PlateFor(unit)
    if not plate then return end
    local d, coords, friendly, hostile = db(), nil, false, false
    if Readable(UnitIsPlayer(unit)) == true and Readable(UnitIsUnit(unit, "player")) ~= true then
        hostile = ns.IsHostilePlayer(unit)
        friendly = not hostile
        if (hostile and d.plateIcons) or (friendly and d.plateFriendly) or ns.PlateDemoFor(unit) then
            local _, class = UnitClass(unit)
            class = Readable(class)
            if type(class) == "string" then coords = (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) or CLASS_COORDS[class] end
        end
    end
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
    local size = ns.PlateSize()
    if f.size ~= size then
        f.size = size
        f:SetSize(size, size)
        f.heal:SetScale(size / PLATE_ICON)
        f.skull:SetSize(math.floor(size * 0.55 + 0.5), math.floor(size * 0.55 + 0.5))
        local edge = math.max(2, math.floor(size / 7 + 0.5))
        f.kosRing:SetPoint("TOPLEFT", f, "TOPLEFT", -edge, edge)
        f.kosRing:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", edge, -edge)
    end
    -- the class icon: left of the health bar (normal – the row over the plate is then for the stance, potions and
    -- cooldowns), or over the plate with those round it
    local ox, oy = ns.PlateOffset()
    local uf = type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
    local under = uf and ((type(uf.healthBar) == "table" and uf.healthBar) or (type(uf.HealthBar) == "table" and uf.HealthBar)) or nil
    local side = d.plateClassSide ~= false and under ~= nil
    local place = (side and "side" or "top") .. ":" .. ox .. ":" .. oy
    if f.place ~= place or f.under ~= under then
        f.place, f.under, f.side = place, under, side
        f:ClearAllPoints()
        f.row = f.row or CreateFrame("Frame", nil, f)
        f.row:SetSize(1, 1)
        f.row:ClearAllPoints()
        if side then
            f:SetPoint("RIGHT", under, "LEFT", -6, 0)
            f.row:SetPoint("BOTTOM", plate, "TOP", ox, oy)
        else
            f:SetPoint("BOTTOM", plate, "TOP", ox, oy)
            f.row:SetPoint("BOTTOM", f, "BOTTOM", 0, 0)
        end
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
    f.heal:SetShown(isPlayer and d.plateHealer ~= false and ns.IsHealer(ns.PlayerKey(unit), unit) == true)
    if hostile and fresh and d.plateStance ~= false then ns.Safe("stance", ns.ScanStance, unit) end
    ns.PaintPlateExtras(f, unit, hostile)
    f:Show()
end
ns.UpdatePlateUnit = UpdatePlate

-- A potion they drank (its icon right of the class icon, the game's cooldown shade for the time it lasts) and a
-- warrior's stance (its icon on the left). Their own frames, made the first time they're needed.
function ns.PaintPlateExtras(f, unit, hostile)
    local d = db()
    local key = hostile and ns.PlayerKey(unit)
    local e = ns.PlateDemoFor(unit) or (key and ns.nearby and ns.nearby[key])
    local size = f.size or PLATE_ICON
    local ps = math.floor(size * 0.72 + 0.5)
    local row = {}   -- (the class icon at the side: the stance and the potions in one row over the plate)
    -- the stance: the potion's look with a warrior-brown edge (the list's stance colour)
    local st = e and e.stance
    if d.plateStance ~= false and st then
        if not f.stance then
            f.stance = CreateFrame("Frame", nil, f)
            f.stance.icon = f.stance:CreateTexture(nil, "ARTWORK")
            f.stance.icon:SetAllPoints()
            f.stance.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            local edge = f.stance:CreateTexture(nil, "BACKGROUND")
            edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1)
            edge:SetColorTexture(0.78, 0.66, 0.47, 1)
        end
        f.stance:SetSize(ps, ps)
        f.stance.icon:SetTexture(ns.STANCE_ICONS and ns.STANCE_ICONS[st] or "Interface\\Icons\\INV_Sword_04")
        f.stance:ClearAllPoints()
        if f.side then row[#row + 1] = f.stance else f.stance:SetPoint("RIGHT", f, "LEFT", -4, 0) end
        f.stance:Show()
    elseif f.stance then
        f.stance:Hide()
    end
    -- the potions they drank, while they last
    local pots = d.platePotions ~= false and ns.ActivePotions(e) or {}
    f.pots = f.pots or {}
    for i = 1, math.max(#pots, #f.pots) do
        local p, b = pots[i], f.pots[i]
        if p and i <= ns.PlatePotionMax() then
            if not b then b = ns.PlatePotIcon(f, i); f.pots[i] = b end
            b:SetSize(ps, ps)
            local tex = C_Spell and C_Spell.GetSpellTexture and Readable(C_Spell.GetSpellTexture(p.spell))
            b.icon:SetTexture(tex or "Interface\\Icons\\INV_Potion_51")
            if b.cd and b.key ~= p.untilT then b.key = p.untilT; b.cd:SetCooldown(p.untilT - p.dur, p.dur) end
            local glow = ns.PotionGlows(p.label)
            if glow ~= b.glow:IsShown() then
                b.glow:SetShown(glow)
                if b.glowAnim then if glow then b.glowAnim:Play() else b.glowAnim:Stop() end end
            end
            b:ClearAllPoints()
            if f.side then row[#row + 1] = b
            elseif i == 1 then b:SetPoint("LEFT", f, "RIGHT", 4, 0)
            else b:SetPoint("LEFT", f.pots[i - 1], "RIGHT", 3, 0) end
            b:Show()
        elseif b then
            b:Hide()
        end
    end
    f.pot = f.pots[1]
    for i, b in ipairs(row) do b:SetPoint("BOTTOM", f.row, "BOTTOM", (i - (#row + 1) / 2) * (ps + 3), 0) end
    -- the cooldowns they've used: a row over those (or over the class icon), newest first, the game's shade until
    -- each is back
    local cds = d.plateCooldowns ~= false and ns.ActiveCooldowns(e) or {}
    f.cds = f.cds or {}
    local n = math.min(#cds, ns.PlateCdMax())
    local up = f.side and (#row > 0 and ps + 4 or 0) or (size + 4)
    for i = 1, math.max(n, #f.cds) do
        local c, b = cds[i], f.cds[i]
        if c and i <= n then
            if not b then b = ns.PlateCdIcon(f); f.cds[i] = b end
            b:SetSize(ps, ps)
            b:ClearAllPoints()
            b:SetPoint("BOTTOM", f.row, "BOTTOM", (i - (n + 1) / 2) * (ps + 3), up)
            local okT, tex = pcall(C_Spell and C_Spell.GetSpellTexture or function() end, c.spell)
            b.icon:SetTexture(okT and Readable(tex) or "Interface\\Icons\\INV_Misc_QuestionMark")
            if b.cd and b.key ~= c.untilT then b.key = c.untilT; b.cd:SetCooldown(c.untilT - c.dur, c.dur) end
            b.spell = c.label
            b:Show()
        elseif b then
            b:Hide()
        end
    end
end
-- The cooldowns a player has used that aren't back yet, newest first.
function ns.ActiveCooldowns(e)
    local out, now = {}, GetTime()
    for _, c in pairs(e and e.cds or {}) do if c.untilT > now then out[#out + 1] = c end end
    table.sort(out, function(a, b) return (a.at or 0) > (b.at or 0) end)
    return out
end
function ns.PlateCdMax() return math.max(1, math.min(10, tonumber(db().plateCdMax) or 6)) end
-- One cooldown's icon on a plate: a red edge (the potions' is blue), the game's cooldown shade and seconds.
function ns.PlateCdIcon(f)
    local b = CreateFrame("Frame", nil, f)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(1, 0.25, 0.2, 1)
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
        P("Target someone first (a mob or a friend works) with a nameplate showing, then /wx plates test.")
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
    ns.UpdatePlates()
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
        C_Timer.After(12.2, function() ns.Safe("nameplate icons", ns.UpdatePlates) end)   -- (Swiftness over)
        C_Timer.After(dur + 0.2, function()
            ns.plateDemo = nil
            ns.Safe("nameplate icons", ns.UpdatePlates)
            if ns.UpdateCombo then ns.Safe("combo points", ns.UpdateCombo) end
        end)
    end
    local d = db()
    P(("A test on %s's nameplate for %d s: potions (Swiftness 12 s, Free Action – it glows) right of the class icon, the stance (Defensive) left of it, cooldowns they've used over it (Kick, Blind, Vanish), combo points under it (1 to 5).")
        :format(ns.plateDemo.name, dur))
    if d.platePotions == false or d.plateStance == false then
        P("|cffff8040Potions or stances are switched off|r (Settings > Nameplates) – those aren't shown.")
    end
    if C_NamePlate and C_NamePlate.GetNamePlateForUnit and not C_NamePlate.GetNamePlateForUnit("target") then
        P("|cffff8040No nameplate on your target|r – switch nameplates on (V for enemies, Shift+V for friends).")
    end
end

-- A player's potions still on: the ones in your order first (Settings > Nameplates), the rest over soonest first.
-- The first sits nearest the class icon.
function ns.ActivePotions(e)
    local out, now = {}, GetTime()
    if not e then return out end
    local src = e.potions or (e.potion and { [e.potion.spell] = e.potion }) or {}
    for _, p in pairs(src) do if p.untilT > now then out[#out + 1] = p end end
    local rank = {}
    for i, n in ipairs(type(db().potionOrder) == "table" and db().potionOrder or {}) do rank[n:lower()] = i end
    table.sort(out, function(a, b)
        local ra, rb = rank[a.label:lower()] or 1000, rank[b.label:lower()] or 1000
        if ra ~= rb then return ra < rb end
        return a.untilT < b.untilT
    end)
    return out
end
-- "free action, swift" -> { "Free Action", "Swiftness" } (a name, its start or a word in it); the unknown ones are said.
function ns.ParsePotionNames(text)
    local out, bad, seen = {}, {}, {}
    local labels = ns.PotionLabels()
    for part in tostring(text or ""):gmatch("[^,;]+") do
        local want = ns.Trim(part):lower()
        if want ~= "" then
            local hit
            for _, n in ipairs(labels) do if n:lower() == want then hit = n end end
            for _, how in ipairs({ "start", "in" }) do   -- its start ("free"), else a word in it ("giants")
                if hit ~= nil then break end
                for _, n in ipairs(labels) do
                    local l = n:lower()
                    if (how == "start" and l:sub(1, #want) == want) or (how == "in" and l:find(want, 1, true)) then
                        if hit then hit = false break end   -- (two fit: say which)
                        hit = n
                    end
                end
            end
            if hit and not seen[hit] then seen[hit] = true; out[#out + 1] = hit
            elseif not hit then bad[#bad + 1] = ns.Trim(part) end
        end
    end
    if #bad > 0 then
        ns.Print("Not a potion WatchX knows: " .. table.concat(bad, ", ") .. ". These are: "
            .. table.concat(labels, ", ") .. ".")
    end
    return out
end
function ns.SetPotionOrder(text)
    local out = ns.ParsePotionNames(text)
    db().potionOrder = out
    ns.UpdatePlates()
    return out
end
-- a potion an enemy just drank (WatchX.lua): an important one's sound
function ns.OnEnemyPotion(e, p)
    if p and ns.PotionGlows(p.label) and db().platePotions ~= false then ns.AlertSound("potion") end
end
-- the important ones: a glow round their icon on the plate (and brighter in the list)
function ns.SetPotionGlow(text)
    local out = ns.ParsePotionNames(text)
    db().potionGlow = out
    ns.UpdatePlates()
    if ns.RefreshUI then ns.RefreshUI() end
    return out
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
    return table.concat(t, ", ") .. (#mine > 0 and ("  ·  yours: " .. table.concat(mine, ", ")) or "")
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
        if type(n) ~= "string" then ns.Print("No spell with ID " .. id .. ".") return false end
        spell, label = n, n
    elseif name ~= "" then
        local getItem = (C_Item and C_Item.GetItemSpell) or GetItemSpell
        if getItem then   -- an item: the spell it casts (the game knows the item once you've seen it)
            local ok, sn, sid = pcall(getItem, name)
            sn, sid = ok and Readable(sn) or nil, ok and Readable(sid) or nil
            if type(sn) == "string" and sn ~= "" then spell = sn; id = tonumber(sid) end
        end
    end
    if spell == "" then ns.Print("Write a potion's name, e.g. Elixir of Giants: 60") return false end
    if secs and (secs < 1 or secs > 3600) then ns.Print("Seconds: 1 – 3600.") return false end
    local d = db()
    d.customPotions = type(d.customPotions) == "table" and d.customPotions or {}
    for i = #d.customPotions, 1, -1 do
        local c = d.customPotions[i]
        if (type(c.spell) == "string" and c.spell:lower() == spell:lower()) or (type(c.label) == "string" and c.label:lower() == label:lower()) then
            table.remove(d.customPotions, i)
        end
    end
    table.insert(d.customPotions, { spell = spell, id = id, label = label, secs = secs or 30 })
    ns.Print(("Watching for %s on enemy players (%d s%s)%s.")
        :format(label, secs or 30, secs and "" or " – write Name: seconds to change",
            spell ~= label and (" – it casts " .. spell) or ""))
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
    ns.Print("Not one of yours: " .. tostring(text) .. " (the built-in ones can't be removed).")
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
    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetPoint("TOPLEFT", -1, 1); edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0.25, 0.85, 1, 1)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then
        cd:SetAllPoints()
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
        -- the seconds: small, like the game's own debuffs on the plate (not a big number over the icon)
        if cd.SetCountdownFont then pcall(cd.SetCountdownFont, cd, "NumberFontNormalSmall") end
        b.cd = cd
    end
    -- an important one: a gold glow round it, gently pulsing (the game's animation, no Lua each frame)
    b.glow = b:CreateTexture(nil, "BACKGROUND", nil, -1)
    b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    b.glow:SetBlendMode("ADD")
    b.glow:SetVertexColor(1, 0.8, 0.25, 1)
    b.glow:SetPoint("TOPLEFT", b, "TOPLEFT", -12, 12)
    b.glow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 12, -12)
    b.glow:Hide()
    if b.glow.CreateAnimationGroup then
        local ag = b.glow:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.4); a:SetDuration(0.7)
        b.glowAnim = ag
    end
    return b
end

-- a potion or a stance just seen: that plate now, the potion's icon away when it's over, the list's row too
function ns.OnEnemyTrickSeen(unit, e)
    if ns.UpdatePlateUnit then ns.Safe("nameplate icons", ns.UpdatePlateUnit, unit) end
    if e and e.potion and C_Timer then
        C_Timer.After(e.potion.dur + 0.2, function() ns.Safe("nameplate icons", ns.UpdatePlates) end)
    end
    local c = e and e.cdLatest
    if c and C_Timer and not c.timed then   -- (its icon away when it's back)
        c.timed = true
        C_Timer.After(math.max(0.2, c.untilT - GetTime() + 0.2), function() ns.Safe("nameplate icons", ns.UpdatePlates) end)
    end
    if ns.RefreshUI then ns.RefreshUI() end
end

function ns.UpdatePlates()
    for unit in pairs(plateUnits) do UpdatePlate(unit) end
end

local function OnPlateEvent(_, event, unit)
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
        bg:SetColorTexture(0.05, 0.04, 0.03, 1)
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
            empty:SetColorTexture(0.16, 0.12, 0.07, 0.95)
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
    function ns.SetComboColor(i, r, g, b)
        local list = {}
        for k = 1, 5 do list[k] = ns.ComboColor(k) end
        list[i] = { r, g, b }
        db().comboColors = list
        if ns.UpdateCombo then ns.Safe("combo points", ns.UpdateCombo) end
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
    function ns.UpdateCombo()
        local d = db()
        if not d then return end
        local plate
        local demo = d.plateCombo ~= false and ns.PlateDemoFor and ns.PlateDemoFor("target")   -- (/wx plates test: 1 … 5)
        if d.plateCombo ~= false and (demo or (Uses() and Readable(UnitExists("target")) == true
                and Readable(UnitCanAttack("player", "target")) == true)) and C_NamePlate and C_NamePlate.GetNamePlateForUnit then
            local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, "target")
            plate = ok and p or nil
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
        -- under the target's health bar (the plate's own frame, else the plate)
        local under = plate.UnitFrame and (plate.UnitFrame.healthBar or plate.UnitFrame.HealthBar) or plate
        if holder.under ~= under then
            holder.under = under
            holder:SetParent(plate)
            holder:SetFrameLevel((plate:GetFrameLevel() or 0) + 25)
            holder.edge:SetFrameLevel(holder:GetFrameLevel() + 2)
            holder:ClearAllPoints()   -- as wide as the health bar with its edge, just under it
            holder:SetPoint("TOPLEFT", under, "BOTTOMLEFT", -3, -4)
            holder:SetPoint("TOPRIGHT", under, "BOTTOMRIGHT", 3, -4)
            holder:SetHeight(STRIP_H)
        end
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
            if event == "UNIT_POWER_UPDATE" then ns.Safe("combo points", ns.ComboPointsChanged) end
            ns.Safe("combo points", ns.UpdateCombo)
        end)
    end
end

-- Range to your target (an enemy player or a mob), in a small box you place where you like (Unlock bars):
--   You:  in melee or not, about how many yards, whether your spells reach it.
--   Them: whether they can reach you – by their class: melee, a warrior's Charge (8–25), a hunter's shots (8–35, and the
--         dead zone inside 8), a caster's spells (~30), a paladin's Hammer of Justice (10); a mob: melee, or ~30 when it
--         has mana (a caster). So you see when you're safe after a Frost Nova, while you kite.
-- Melee: the game's own swing range (C_SwingTimer). Yards: addons can't read the distance, so your own harmful spells
-- tell it – each with its range, the ones that reach and the ones that don't put it between two numbers ("8–20 yd").
-- Looked at 5 times a second while you have such a target (a timer – nothing each frame), gone when you don't.
do (function()
    local fr, ticker, ranges, shown, label
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local function On() return db() and db().plateRange ~= false end
    local function Info(id)
        local get = C_Spell and C_Spell.GetSpellInfo
        if get then
            local ok, t = pcall(get, id)
            if ok and type(t) == "table" then return Plain(t.name), tonumber(Plain(t.maxRange)), tonumber(Plain(t.minRange)) end
        end
        if GetSpellInfo then
            local ok, n, _, _, _, minR, maxR = pcall(GetSpellInfo, id)
            if ok then return Plain(n), tonumber(Plain(maxR)), tonumber(Plain(minR)) end
        end
    end
    local function Harmful(id, name)
        local ok, v
        if C_Spell and C_Spell.IsSpellHarmful then ok, v = pcall(C_Spell.IsSpellHarmful, id)
        elseif IsHarmfulSpell and name then ok, v = pcall(IsHarmfulSpell, name)
        else return false end
        v = ok and Plain(v)
        return v == true or v == 1
    end
    -- your spells (the spellbook: the new way, else the old)
    local function SpellIDs()
        local out = {}
        local SB = C_SpellBook
        if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
            local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
            local SPELL = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Spell
            local okN, lines = pcall(SB.GetNumSpellBookSkillLines)
            for l = 1, okN and tonumber(lines) or 0 do
                local okL, li = pcall(SB.GetSpellBookSkillLineInfo, l)
                if okL and type(li) == "table" then
                    local off, n = tonumber(li.itemIndexOffset) or 0, tonumber(li.numSpellBookItems) or 0
                    for i = off + 1, off + n do
                        local okI, it = pcall(SB.GetSpellBookItemInfo, i, bank)
                        if okI and type(it) == "table" and it.spellID and not it.isPassive
                                and (not SPELL or it.itemType == nil or it.itemType == SPELL) then
                            out[#out + 1] = it.spellID
                        end
                    end
                end
            end
        elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
            local okT, tabs = pcall(GetNumSpellTabs)
            for t = 1, okT and tonumber(tabs) or 0 do
                local _, _, off, n = GetSpellTabInfo(t)
                for i = (off or 0) + 1, (off or 0) + (n or 0) do
                    local kind, id = GetSpellBookItemInfo(i, "spell")
                    if kind == "SPELL" and id then out[#out + 1] = id end
                end
            end
        end
        return out
    end
    local function Helpful(id, name)
        local ok, v
        if C_Spell and C_Spell.IsSpellHelpful then ok, v = pcall(C_Spell.IsSpellHelpful, id)
        elseif IsHelpfulSpell and name then ok, v = pcall(IsHelpfulSpell, name)
        else return false end
        v = ok and Plain(v)
        return v == true or v == 1
    end
    -- your spells by range, shortest first: harmful ones for an enemy, helpful ones for a friend. Each range asks all
    -- its spells: one may not work on that target at all (Polymorph on an undead or an elemental – the game says
    -- "out of range" for it: seen in game, "out of range" with the mob clearly in reach), so any one that reaches says
    -- it's in range; out of range only if every one that answers says so.
    local helps
    local function Scan()
        ranges, helps = {}, {}
        local seen, seenH = {}, {}
        for _, id in ipairs(SpellIDs()) do
            local name, maxR, minR = Info(id)
            if name and maxR and maxR > 0 and maxR <= 100 then
                local k = math.floor(maxR + 0.5) .. ":" .. math.floor((minR or 0) + 0.5)
                local list, byKey = nil, nil
                if Harmful(id, name) then list, byKey = ranges, seen
                elseif Helpful(id, name) then list, byKey = helps, seenH end
                if list then
                    local r = byKey[k]
                    if not r then
                        r = { id = id, name = name, max = maxR, min = minR or 0, all = {} }
                        byKey[k] = r
                        list[#list + 1] = r
                    end
                    r.all[#r.all + 1] = { id = id, name = name }
                end
            end
        end
        table.sort(ranges, function(a, b) return a.max < b.max end)
        table.sort(helps, function(a, b) return a.max < b.max end)
    end
    local function Friendly() return Plain(UnitCanAttack("player", "target")) ~= true end
    ns.RangeSpells = function() if not ranges then Scan() end return ranges end   -- (tests)
    local function InRangeOne(id, name)
        local ok, v
        if C_Spell and C_Spell.IsSpellInRange then ok, v = pcall(C_Spell.IsSpellInRange, id, "target")
        elseif IsSpellInRange then ok, v = pcall(IsSpellInRange, name, "target") end
        v = ok and Plain(v)
        if v == true or v == 1 then return true elseif v == false or v == 0 then return false end
        return nil
    end
    -- (a range: any of its spells reaching – yes; every one that answers saying no – no; none answering – not known)
    local function InRange(r)
        if not r.all then return InRangeOne(r.id, r.name) end
        local no = false
        for _, sp in ipairs(r.all) do
            local v = InRangeOne(sp.id, sp.name)
            if v == true then return true elseif v == false then no = true end
        end
        if no then return false end
        return nil
    end
    local checking
    local swingRange = {}   -- what the game's PLAYER_SWING_RANGE_UPDATE said (main hand)
    local ATTACK = { id = 6603, name = "Attack", max = 5, min = 0 }
    -- in melee range? The game's swing range (asked, or what its event said), else a melee spell of yours, else
    -- Auto Attack's own range
    local function Swinging()   -- your weapon swung at this target just now (the game swings only in reach)
        local w = ns.meleeSwing
        if not (w and GetTime() - w.at <= w.dur + 0.5) then return false end
        local g = UnitGUID and Plain(UnitGUID("target"))
        return not (g and w.guid and g ~= w.guid)
    end
    local function Attacking()   -- auto attack on (or your weapon swung just now)
        local f = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
        if type(f) == "function" then
            local ok, v = pcall(f, 6603)
            v = ok and Plain(v)
            if v == true or v == 1 then return true end
        end
        return Swinging()
    end
    local function Melee()
        local S = C_SwingTimer
        if Swinging() then return true end
        -- (the game's swing range only follows you while you attack: when you don't, its "no" means nothing)
        local attacking = Attacking()
        if S and S.IsTargetWithinSwingRange then
            if not checking and S.EnableRangeCheck then
                checking = true
                for t = 0, 2 do pcall(S.EnableRangeCheck, t, true) end
            end
            local ok, v = pcall(S.IsTargetWithinSwingRange, 0)
            v = ok and Plain(v)
            if v == true or (v == false and attacking) then return v end
        end
        if (swingRange[0] == true or (swingRange[0] == false and attacking)) then return swingRange[0] end
        for _, r in ipairs(ranges or {}) do
            if r.max <= 5 and r.min == 0 then return InRange(r) end
        end
        return InRange(ATTACK)
    end
    function ns.SwingRangeEvent(...)   -- (the payload's not documented: a number is the hand, a true/false the answer)
        local kind, val = 0, nil
        for i = 1, select("#", ...) do
            local v = Plain((select(i, ...)))
            if type(v) == "number" then kind = v elseif type(v) == "boolean" then val = v end
        end
        swingRange[kind] = val
        ns.lastSwingRangeEvent = { ... }
    end
    -- within about 10 yards? (the game's duel distance; not asked again if it ever contradicts your weapon)
    local distLies
    local function Near(i)
        if (distLies and not i) or type(CheckInteractDistance) ~= "function" then return nil end
        -- not in a fight: the game shuts CheckInteractDistance off for addons then, and every ask is an
        -- ADDON_ACTION_BLOCKED (seen as "UNKNOWN()" – called through pcall – several a second)
        if InCombatLockdown and InCombatLockdown() then return nil end
        local ok, v = pcall(CheckInteractDistance, "target", i or 3)
        v = ok and Plain(v)
        if v == true or v == 1 then return true elseif v == false or v == 0 then return false end
        return nil
    end
    -- in melee?, at least lo, at most hi yards (nil: not known), and a spell of yours that reaches
    ns.RangeMelee = function() if not ranges then Scan() end return Melee() end
    -- a friend in your group: the game tells the distance itself
    local function Exact()
        if type(UnitDistanceSquared) ~= "function" then return nil end
        local ok, d, checked = pcall(UnitDistanceSquared, "target")
        d, checked = ok and tonumber(Plain(d)), ok and Plain(checked)
        if d and d >= 0 and checked == true then return math.sqrt(d) end
    end
    function ns.MeasureRange()
        if not ranges then Scan() end
        local friend = Friendly()
        local melee
        if not friend then melee = Melee() end
        local lo, hi, reach = 0, nil, nil
        if melee == true then hi = 5 elseif melee == false then lo = 5 end
        if friend then
            for _, r in ipairs(helps) do
                local v = InRange(r)
                if v == true then
                    hi = hi and math.min(hi, r.max) or r.max
                    if not reach or r.max > reach.max then reach = r end
                elseif v == false and r.min == 0 then
                    lo = math.max(lo, r.max)
                end
            end
            for _, nd in ipairs({ { 3, 10 }, { 4, 28 } }) do   -- duel distance ~10 yd, follow ~28 yd
                local v = Near(nd[1])
                if v == true and (not hi or hi > nd[2]) then hi = nd[2]
                elseif v == false then lo = math.max(lo, nd[2]) end
            end
            if hi and lo > hi then lo = hi end
            local e = Exact()
            if e then lo, hi = e, e end
            return nil, lo, hi, reach, true
        end
        for _, r in ipairs(ranges) do
            local v = InRange(r)
            if v == true then
                if r.min > 0 then lo = math.max(lo, r.min) end
                hi = hi and math.min(hi, r.max) or r.max
                if not reach or r.max > reach.max then reach = r end
            elseif v == false and r.min == 0 then
                lo = math.max(lo, r.max)
            end
        end
        local near = Near()
        if near == true and melee == false and lo >= 10 then distLies = true; near = nil end
        if near == true and (not hi or hi > 10) then hi = 10
        elseif near == false then
            if melee == true then distLies = true else lo = math.max(lo, 10) end
        end
        if melee == true then lo, hi = 0, 5 end   -- (in reach of your weapon: that's the answer)
        if hi and lo > hi then lo = hi end
        return melee, lo, hi, reach
    end
    local function Yards(lo, hi)
        local function n(v) return tostring(math.floor(v + 0.5)) end
        if hi and lo == hi then return n(lo) .. " yd" end
        if hi and lo > 0 then return n(lo) .. "–" .. n(hi) .. " yd" end
        if hi then return "0–" .. n(hi) .. " yd" end
        if lo > 0 then return "> " .. n(lo) .. " yd" end
        return ""
    end
    local GREEN, GOLD, ORANGE, RED, GREY = "|cff40ff40", "|cffffd100", "|cffff9933", "|cffff5050", "|cffdddddd"
    -- your reach: "Melee  0–5 yd" / "In range  8–20 yd" / "Out of range  > 30 yd"
    function ns.RangeText()
        local melee, lo, hi, reach, friend = ns.MeasureRange()
        local y = db().rangeYards ~= false and Yards(lo, hi) or ""
        if friend then   -- a friend: can your heals and buffs reach them
            if reach and (not hi or hi <= reach.max) then return GOLD .. "In range|r  " .. GREY .. y .. "|r", nil, lo, hi end
            if #helps > 0 and lo > 0 then return RED .. "Out of range|r  " .. GREY .. y .. "|r", nil, lo, hi end
            if y ~= "" then return GOLD .. "Distance|r  " .. GREY .. y .. "|r", nil, lo, hi end
            return nil
        end
        if melee == true then return GREEN .. "Melee|r  " .. GREY .. y .. "|r", melee, lo, hi end
        if reach then return GOLD .. "In range|r  " .. GREY .. y .. "|r", melee, lo, hi end
        if lo > 0 then return RED .. "Out of range|r  " .. GREY .. y .. "|r", melee, lo, hi end
        return nil, melee, lo, hi
    end
    -- how far their weapon reaches you: 5 yards, more for the big ones (a Tauren – them or you – an elite, a boss)
    local function Race(u)
        if type(UnitRace) ~= "function" then return nil end
        local ok, a, b = pcall(UnitRace, u)
        return ok and (Plain(b) or Plain(a)) or nil
    end
    function ns.TheirMeleeReach()
        local r = 5
        if Plain(UnitIsPlayer("target")) == true then
            if Race("target") == "Tauren" then r = r + 2 end
        elseif type(UnitClassification) == "function" then
            local ok, c = pcall(UnitClassification, "target")
            c = ok and Plain(c)
            if c == "worldboss" then r = r + 5 elseif c == "elite" or c == "rareelite" then r = r + 2 end
        end
        if Race("player") == "Tauren" then r = r + 2 end
        return r
    end
    local function Moving(u)   -- true / false (nil: the game won't say)
        if type(GetUnitSpeed) ~= "function" then return nil end
        local ok, v = pcall(GetUnitSpeed, u)
        v = ok and Plain(v)
        if type(v) ~= "number" then return nil end
        return v > 0
    end
    -- the ~3 yards more their weapon gets only while you both run (not when they're frozen, rooted or standing)
    local function Leeway()
        return (Moving("player") == true and Moving("target") ~= false) and 3 or 0
    end
    -- their weapon: "They can hit you" (red) · "If you both run" (orange: both running, they reach about 3 yards
    -- more) · "They can hit you?" (orange: can't tell) · nil: out of it
    local function TheirWeapon(melee, lo, hi)
        if melee == true then return RED .. "They can hit you|r" end
        local r = ns.TheirMeleeReach()
        local run = r + Leeway()
        if hi and hi <= r then return RED .. "They can hit you|r" end
        if lo >= run then return nil end
        if lo >= r then return ORANGE .. "They reach you if you both run|r" end
        return ORANGE .. "They can hit you?|r"
    end
    -- your target hit you (or swung and missed) just now – it's you it's after, and you're in its reach
    -- "now": it hit you within one of its swings · "earlier": it's hit you, it's still after you, but its weapon has
    -- gone quiet longer than a swing (you got away) · nil: it hasn't hit you (not this target)
    local function HitState(lo)
        local h = ns.hitByTarget
        local g = UnitGUID and Plain(UnitGUID("target"))
        if not h or (g and h.guid and g ~= h.guid) then return nil end
        local ok, speed = pcall(UnitAttackSpeed, "target")
        speed = ok and tonumber(Plain(speed)) or 2
        if speed < 1 or speed > 4 then speed = 2 end
        if GetTime() - h.at <= speed + 0.6 then
            return lo < ns.TheirMeleeReach() + Leeway() and "now" or nil   -- (not once you're out of it: nova and ran)
        end
        local okT, me = pcall(UnitIsUnit, "targettarget", "player")
        local okC, busy = pcall(UnitAffectingCombat, "target")
        if okT and Plain(me) == true and okC and Plain(busy) == true then return "earlier" end
        return nil
    end
    local function HitJustNow(lo) return HitState(lo) == "now" end
    local NOTHIT = { HEAL = true, ENERGIZE = true }
    function ns.RangeHit(unit, action, _, _, school)
        if Plain(unit) ~= "player" then return end
        action, school = Plain(action), Plain(school)
        if NOTHIT[action] or (school and school ~= 1) then return end   -- (a weapon: physical)
        local ok, me = pcall(UnitIsUnit, "targettarget", "player")
        if not (ok and Plain(me)) then return end
        ns.hitByTarget = { at = GetTime(), guid = UnitGUID and Plain(UnitGUID("target")) }
    end
    -- theirs: can they reach you from there? (red: yes · orange: maybe / a gap-closer · green: no)
    local function Verdict(melee, lo, hi)
        if melee == true or HitJustNow(lo or 0) then return RED .. "They can hit you|r" end
        if melee == nil and not hi and lo <= 0 then return nil end
        local hit = TheirWeapon(melee, lo, hi)
        if hit and hit:sub(1, #RED) == RED then return hit end
        local cls
        if Plain(UnitIsPlayer("target")) == true then
            local _, c = UnitClass("target")
            cls = Plain(c)
        else
            local ok, pt = pcall(UnitPowerType, "target")
            cls = (ok and Plain(pt) == 0) and "CASTERMOB" or "MOB"
        end
        -- can't tell from the yards, but it's after you and its weapon's gone quiet: you're out of it
        if hit and hit:sub(1, #ORANGE) == ORANGE and HitState(lo) == "earlier" then hit = nil end
        -- it's busy with someone else (your pet): not coming for you
        local after
        if Plain(UnitExists("targettarget")) == true then
            local okM, me = pcall(UnitIsUnit, "targettarget", "player")
            if not (okM and Plain(me) == true) then
                local okP, pet = pcall(UnitIsUnit, "targettarget", "pet")
                after = (okP and Plain(pet) == true) and "pet" or "other"
            end
        end
        if hit and after and hit:sub(1, #ORANGE) == ORANGE then hit = nil end
        local function span(a, b, inText, edgeText)   -- their reach a–b yards
            if hi and hi <= b and lo >= a then return RED .. inText .. "|r" end
            if lo >= b then return GREEN .. "Out of their reach|r" end
            if hi and hi < a then return GREEN .. (edgeText or "Out of their reach") .. "|r" end
            return ORANGE .. inText .. "?|r"
        end
        local far
        if cls == "WARRIOR" then   -- (Charge out of a fight, Intercept in one – both 8–25 yards)
            local ok, busy = pcall(UnitAffectingCombat, "target")
            far = span(8, 25, (ok and Plain(busy) == true) and "Intercept range" or "Charge range")
        elseif cls == "HUNTER" then far = span(8, 35, "In their shot range", "Dead zone – they can't shoot")
        elseif cls == "PALADIN" then far = span(0, 10, "Hammer of Justice range")
        elseif cls ~= "ROGUE" and cls ~= "MOB" then   -- casters (mage, warlock, priest, druid, shaman), a mob with mana
            far = span(0, 30, "In their spell range")
        end
        if far and far:sub(1, #RED) == RED then return far end
        if hit then return hit end
        if far then return far end
        if melee == false or lo > 0 or HitState(lo) == "earlier" then return GREEN .. "Out of their reach|r" end
        if after then return GREEN .. (after == "pet" and "Busy with your pet" or "Not after you") .. "|r" end
        return nil
    end
    -- a player: their class first, in its colour ("Warrior  Charge range")
    function ns.TheirReach(melee, lo, hi)
        local v = Verdict(melee, lo, hi)
        if not v or db().rangeClass == false or Plain(UnitIsPlayer("target")) ~= true then return v end
        local name, c = UnitClass("target")
        name, c = Plain(name), Plain(c)
        if type(name) ~= "string" then return v end
        local col = c and RAID_CLASS_COLORS and RAID_CLASS_COLORS[c]
        local hex = col and (col.colorStr and ("|c" .. col.colorStr)
            or ("|cff%02x%02x%02x"):format((col.r or 1) * 255, (col.g or 1) * 255, (col.b or 1) * 255)) or GREY
        return hex .. name .. "|r  " .. v
    end
    local function Title()
        return "|cffffd100Range|r · " .. (fr.attached and "on the target frame (drag: put it elsewhere)" or "drag to move")
            .. " · wheel: size (" .. Pct(fr:GetScale()) .. ")"
    end
    -- where it sits: flush on top of the target frame (as wide as its name bar), or where you put it
    function ns.RangePlace()
        if not fr then return end
        fr:ClearAllPoints()
        local tf = db().rangeAttach == true and _G.TargetFrame
        if tf then
            -- as wide as its bars, and above the name bar (Forever's own: measured from where the name sits)
            local hb = tf.healthbar or _G.TargetFrameHealthBar
            local nudge = tonumber(db().rangeNudge) or 0
            -- measured, then placed on the screen at that spot – not anchored to it: the target frame is protected,
            -- and a frame hanging on it gets blocked by the game in a fight (seen: ADDON_ACTION_BLOCKED 5 a second)
            local es = fr:GetEffectiveScale()
            local hes = hb and hb:GetEffectiveScale()
            local hbTop, hbL, hbR = hb and hb:GetTop(), hb and hb:GetLeft(), hb and hb:GetRight()
            if hbTop and hbL and hbR then
                local name = tf.name or _G.TargetFrameTextureFrameName
                local nTop = name and name.GetTop and name:GetTop()
                local nes = nTop and name:GetEffectiveScale()
                local up   -- screen pixels above the bar's top: the name's top and the rest of its bar's edge
                if nTop and nTop * nes > hbTop * hes then up = nTop * nes - hbTop * hes + 9 * es
                else up = (hb:GetHeight() or 12) * hes + 12 * es end   -- (not laid out yet: a bar's height up)
                local x, y = hbL * hes - 3 * es, hbTop * hes + up + nudge * es
                fr:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / es, y / es)
                fr:SetWidth(((hbR - hbL) * hes + 6 * es) / es)
            else
                local tl, tt, tr = tf:GetLeft(), tf:GetTop(), tf:GetRight()
                if tl and tt and tr then
                    local tes = tf:GetEffectiveScale()
                    fr:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", tl * tes / es, tt * tes / es + nudge)
                    fr:SetWidth((tr - tl) * tes / es)
                else
                    LoadPoint(fr, "rangePoint", { "CENTER", "CENTER", 0, -120 })   -- (not laid out: where you put it)
                end
            end
            fr.attached = true
        else
            fr.attached = nil
            LoadPoint(fr, "rangePoint", { "CENTER", "CENTER", 0, -120 })
        end
    end
    function ns.SetRangeAttach(on)
        db().rangeAttach = on and true or false
        if fr then shown = nil; ns.RangePlace() end
        if ns.UpdateRange then ns.Safe("range", ns.UpdateRange) end
    end
    -- its look: the frame (gold like WatchX's others, thin, none) and how dark the background is
    local function FrameStyle()
        local f = db().rangeFrame
        return (f == "thin" or f == "none") and f or "gold"
    end
    function ns.RangeLook()
        if not fr then return end
        local style, bg = FrameStyle(), tonumber(db().rangeBg) or 0.85
        local edge = style ~= "none" and "Interface\\Tooltips\\UI-Tooltip-Border" or nil
        local inset = style == "gold" and 3 or style == "thin" and 2 or 0
        if Backdrop(fr, { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = edge, edgeSize = style == "gold" and 12 or 8,
                insets = { left = inset, right = inset, top = inset, bottom = inset } }) then
            fr:SetBackdropColor(0.06, 0.05, 0.04, math.max(0, math.min(1, bg)))
            if edge then fr:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], style == "gold" and 1 or 0.9) end
        end
        fr:SetScale(ClampScale(db().rangeScale))
        shown = nil
    end
    local function Build()
        fr = CreateFrame("Frame", "WatchXRange", UIParent)
        fr:SetSize(170, 38)
        fr:SetFrameStrata("MEDIUM")
        fr:SetClampedToScreen(true)
        fr:SetMovable(true)
        fr:SetScale(ClampScale(db().rangeScale))
        ns.RangePlace()
        fr.you = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fr.you:SetPoint("TOP", fr, "TOP", 0, -7)
        fr.them = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fr.them:SetPoint("TOP", fr.you, "BOTTOM", 0, -3)
        fr:RegisterForDrag("LeftButton")
        ns.MoveHover(fr)
        fr:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        fr:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "rangePoint")
            if db().rangeAttach == true then   -- dragged off the target frame: it stays where you put it
                db().rangeAttach = false
                self.attached = nil
                if label then label:Set(self, Title()) end
            end
        end)
        fr:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "rangeScale", delta)
            SavePoint(self, "rangePoint")
            if label then label:Set(self, Title()) end
        end)
        fr:EnableMouse(false)
        fr:Hide()
        ns.RangeLook()
    end
    local function Paint(you, them)
        if not fr then Build() end
        local key = tostring(you) .. "|" .. tostring(them)
        if shown == key then return end
        shown = key
        fr.you:SetText(you or (GREY .. "–|r"))
        fr.them:SetText(them or "")
        fr.them:SetShown(them ~= nil)
        local w = math.max(fr.you:GetStringWidth() or 0, them and fr.them:GetStringWidth() or 0)
        if fr.attached then fr:SetHeight(them and 38 or 24)   -- (on the target frame: as wide as its name bar)
        else fr:SetSize(math.max(120, w + 24), them and 38 or 24) end
    end
    local function Stop()
        if ticker then ticker:Cancel(); ticker = nil end
        if fr and not moving then fr:Hide() end
        shown = nil
    end
    local function HasTarget()
        if not On() then return false end
        if Plain(UnitExists("target")) ~= true then return false end
        if Plain(UnitCanAttack("player", "target")) == true then return Plain(UnitIsDeadOrGhost("target")) ~= true end
        -- a friendly player (alive or dead – how far to heal or res them), not yourself
        if db().rangeFriends == false then return false end
        local okS, me = pcall(UnitIsUnit, "target", "player")
        return Plain(UnitIsPlayer("target")) == true and not (okS and Plain(me) == true)
    end
    local demo, preview
    local function Example()
        Paint(GREEN .. "Melee|r  " .. GREY .. (db().rangeYards ~= false and "0–5 yd" or "") .. "|r",
            db().rangeTheirs ~= false and ((db().rangeClass ~= false and "|cffc79c6eWarrior|r  " or "") .. RED .. "They can hit you|r") or nil)
    end
    local function Update()
        if moving or demo then return end
        if not HasTarget() then
            if preview and On() then Example(); fr:Show() return end   -- (the settings page is open: how it looks)
            Stop() return
        end
        local you, melee, lo, hi = ns.RangeText()
        if not you then if fr and fr:IsShown() then fr:Hide() end shown = nil return end
        Paint(you, (not Friendly() and db().rangeTheirs ~= false) and ns.TheirReach(melee, lo, hi) or nil)
        if not fr:IsShown() then fr:Show() end
    end
    -- while its settings page is open: shown (an example when there's no target), every change at once
    function ns.RangePreview(on)
        preview = on and true or nil
        if not fr then Build() end
        shown = nil
        if on then Update() elseif not moving then Stop(); if ns.StartRange then ns.StartRange() end end
    end
    ns.UpdateRange = Update
    local function Start()
        if moving then return end
        if not HasTarget() then Stop() return end
        Update()
        if not ticker and C_Timer and C_Timer.NewTicker then
            ticker = C_Timer.NewTicker(0.2, function() ns.Safe("range", Update) end)
        end
    end
    ns.StartRange = Start
    -- unlocked: an example to place it by
    function ns.RangeMove(on)
        if on then
            if not On() then return end
            if not fr then Build() end
            shown = nil
            Example()
            fr:EnableMouse(true)
            fr:EnableMouseWheel(true)
            fr:Show()
            label = label or MakeLabel("WatchXRangeLabel")
            label:Set(fr, Title())
        elseif fr then
            if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
            fr:EnableMouse(false)
            fr:EnableMouseWheel(false)
            if label then label:Hide() end
            shown = nil
            fr:Hide()
            Start()
        end
    end
    -- /wx range demo: what it shows, one example every 3 seconds (a line in chat says what each one means)
    function ns.RangeDemo()
        if moving then return end
        if not fr then Build() end
        local function C(token, name)
            local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
            local hex = c and (c.colorStr and ("|c" .. c.colorStr)
                or ("|cff%02x%02x%02x"):format((c.r or 1) * 255, (c.g or 1) * 255, (c.b or 1) * 255)) or GREY
            return hex .. name .. "|r  "
        end
        local function IN(y) return GOLD .. "In range|r  " .. GREY .. y .. "|r" end
        local steps = {
            { IN("8–20 yd"), C("WARRIOR", "Warrior") .. RED .. "Charge range|r", "a warrior not in a fight, 8–25 yd: he can Charge you" },
            { IN("8–20 yd"), C("WARRIOR", "Warrior") .. RED .. "Intercept range|r", "the same warrior in a fight: he can Intercept you" },
            { IN("5–20 yd"), C("WARRIOR", "Warrior") .. ORANGE .. "Intercept range?|r", "5–20 yd: maybe – under 8 yd is too close for it" },
            { GREEN .. "Melee|r  " .. GREY .. "0–5 yd|r", C("WARRIOR", "Warrior") .. RED .. "They can hit you|r", "in melee" },
            { RED .. "Out of range|r  " .. GREY .. "> 30 yd|r", C("WARRIOR", "Warrior") .. GREEN .. "Out of their reach|r", "past 25 yd: no Charge, no Intercept" },
            { IN("5–8 yd"), C("ROGUE", "Rogue") .. ORANGE .. "They reach you if you both run|r", "just out of melee while you both run (~3 yd more)" },
            { IN("5–20 yd"), C("ROGUE", "Rogue") .. GREEN .. "Out of their reach|r", "you novaed him and walked off" },
            { IN("5–8 yd"), C("HUNTER", "Hunter") .. GREEN .. "Dead zone – they can't shoot|r", "a hunter, 5–8 yd: too close to shoot, too far to hit" },
            { IN("20–30 yd"), C("HUNTER", "Hunter") .. RED .. "In their shot range|r", "a hunter, 8–35 yd" },
            { IN("20–30 yd"), C("MAGE", "Mage") .. RED .. "In their spell range|r", "a caster, within 30 yd" },
            { IN("0–30 yd"), GREEN .. "Busy with your pet|r", "a mob on your pet" },
        }
        local P = ns.Print or print
        demo = true
        fr:Show()
        local i = 0
        local function Next()
            i = i + 1
            local st = steps[i]
            if not st or moving then
                demo = nil
                shown = nil
                if fr and not moving then fr:Hide() end
                Start()
                if not moving then P("Range demo done.") end
                return
            end
            shown = nil
            Paint(st[1], st[2])
            fr:Show()
            P(("Range %d/%d: %s"):format(i, #steps, st[3]))
            C_Timer.After(3, function() ns.Safe("range", Next) end)
        end
        Next()
    end
    function ns.OpenRangeSettings() ns.OpenWindow("range") end
    function ns.BuildRangeSettings()
        local page = CreateFrame("Frame", "WatchXRangeOptions", UIParent)
        page:Hide()
        local L, CTRL = 20, 220
        local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
        title:SetText("Range")
        local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText("how far your target is, and can they reach you  ·  the box shows while this page is open")
        local y, refresh = -50, {}
        local function changed()
            if fr then ns.RangeLook(); ns.RangePlace() end
            shown = nil
            Update()
            for _, fn in ipairs(refresh) do fn() end
        end
        local function heading(text)
            y = y - 8
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
            h:SetText(text)
            h:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
            y = y - 22
        end
        local function check(label, hint, key, default, onSet)
            local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
            local function get() if default then return db()[key] ~= false end return db()[key] == true end
            cb:SetScript("OnClick", function(self)
                local v = self:GetChecked() and true or false
                if onSet then onSet(v) else db()[key] = v end
                changed()
            end)
            refresh[#refresh + 1] = function() cb:SetChecked(get()) end
            y = y - rowH
        end
        local function stepper(label, hint, key, default, step, lo, hi, fmt)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText(label)
            local val = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            local function get() return tonumber(db()[key]) or default end
            local function go(d)
                db()[key] = math.floor(math.max(lo, math.min(hi, get() + d)) * 100 + 0.5) / 100
                changed()
            end
            local minus = FlatButton(page, "-", 24, 20, function() go(-step) end)
            minus:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            val:SetPoint("LEFT", minus, "RIGHT", 2, 0)
            val:SetWidth(48)
            local plus = FlatButton(page, "+", 24, 20, function() go(step) end)
            plus:SetPoint("LEFT", val, "RIGHT", 2, 0)
            if hint then
                local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                h:SetPoint("LEFT", plus, "RIGHT", 10, 0)
                h:SetText(hint)
            end
            refresh[#refresh + 1] = function() val:SetText(fmt(get())) end
            y = y - 27
        end

        heading("SHOW")
        check("Range to your target", "the box – an enemy, or a friendly player", "plateRange", true,
            function(v) db().plateRange = v; Start() end)
        check("Can they reach you", "the second line: melee, Charge / Intercept, a hunter's shots, a caster's spells", "rangeTheirs", true)
        check("Their class in front", "a player's class, in its colour: \"Warrior  Charge range\"", "rangeClass", true)
        check("Yards", "\"0–5 yd\", \"20–30 yd\" – worked out from your spells' ranges", "rangeYards", true)
        check("Friendly players", "can your heals and buffs reach them (the exact yards in your group)", "rangeFriends", true)
        heading("PLACE")
        check("On top of the target frame", "flush above its name bar, as wide as it – off: where you put it (Unlock bars)",
            "rangeAttach", false, function(v) ns.SetRangeAttach(v) end)
        stepper("Size", "or the wheel over it, unlocked", "rangeScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
        stepper("Higher / lower", "on the target frame: a few pixels up or down", "rangeNudge", 0, 2, -40, 40,
            function(v) return (v > 0 and "+" or "") .. math.floor(v) end)
        do
            local reset = FlatButton(page, "Put it back", 98, 20, function()
                db().rangePoint = nil
                db().rangeAttach = false
                ns.RangePlace()
                changed()
            end)
            reset:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Position")
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", reset, "RIGHT", 10, 0)
            h:SetText("mid-screen, under your character")
            y = y - 27
        end
        heading("LOOK")
        do
            local NAMES = { gold = "Gold", thin = "Thin", none = "None" }
            local NEXT = { gold = "thin", thin = "none", none = "gold" }
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Frame")
            local b = FlatButton(page, "", 98, 20)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            b:SetScript("OnClick", function() db().rangeFrame = NEXT[FrameStyle()]; changed() end)
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", b, "RIGHT", 10, 0)
            h:SetText("click: gold (like WatchX's others) · thin · none")
            refresh[#refresh + 1] = function() SetButtonText(b, NAMES[FrameStyle()] .. "  |cff999999»|r") end
            y = y - 27
        end
        stepper("Background", "0%: just the text", "rangeBg", 0.85, 0.1, 0, 1, function(v) return Pct(v) end)
        y = y - 10
        local test = Button(page, "Test", 80, 22, function() ns.RangeDemo() end)
        test:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        local why = Button(page, "What the game says", 150, 22, function() ns.RangeWhy() end)
        why:SetPoint("LEFT", test, "RIGHT", 8, 0)
        local th = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        th:SetPoint("LEFT", why, "RIGHT", 10, 0)
        th:SetText("every case, 3 s each  ·  in chat: what the game answers")
        y = y - 40
        local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        help:SetWidth(600)
        help:SetJustifyH("LEFT")
        help:SetSpacing(4)
        help:SetText(table.concat({
            "|cffffd100THE COLOURS|r",
            "Your reach: |cff40ff40Melee|r · |cffffd100In range|r · |cffff5050Out of range|r.  Theirs: |cffff5050they can|r · "
                .. "|cffff9933maybe|r · |cff40ff40they can't|r.",
            "|cffffd100HOW IT KNOWS|r",
            "Addons can't read the distance: the yards come from your own spells' ranges, melee from your weapon "
                .. "(and the game's swing range while you attack), and them hitting you – or going quiet – from what "
                .. "hits you. A warlock or mage without melee spells gets more \"?\" until something hits.",
            "|cff808080/wx range demo – every case  ·  /wx range – what the game answers  ·  /wx range attach | free|r",
        }, "\n"))
        page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.RangePreview(true) end)
        page:SetScript("OnHide", function() ns.RangePreview(false) end)
        page.contentH = -y + (help:GetStringHeight() or 100) + 40
        ns.AddTab("range", page, true)
    end
    -- /wx range: what the game answers (for when it looks wrong)
    function ns.RangeWhy()
        local P = ns.Print or print
        if not ranges then Scan() end
        local function show(v) return v == nil and "nil" or (issecretvalue and issecretvalue(v)) and "hidden" or tostring(v) end
        P("Range: " .. (On() and "on" or "|cffff6060off|r (Settings > WatchX)") .. " · target: "
            .. (HasTarget() and (Friendly() and "a friend (your heals and buffs)" or "an enemy") or "none (an enemy, or a friendly player)"))
        local S = C_SwingTimer
        if S and S.IsTargetWithinSwingRange then
            local ok, v = pcall(S.IsTargetWithinSwingRange, 0)
            P("  The game's swing range (main hand): " .. (ok and show(v) or "error"))
        else
            P("  The game's swing range: not in this client")
        end
        local ev = ns.lastSwingRangeEvent
        P("  Its last range event: " .. (ev and table.concat((function() local t = {} for i = 1, 4 do t[i] = show(ev[i]) end return t end)(), ", ") or "none yet"))
        local w = ns.meleeSwing
        P("  Your last swing: " .. (w and (("%.1f s ago (every %.1f s)"):format(GetTime() - w.at, w.dur)) or "none yet")
            .. " · they hit you: " .. (ns.hitByTarget and ("%.1f s ago"):format(GetTime() - ns.hitByTarget.at) or "not yet"))
        P("  Auto attack on: " .. show(Attacking()) .. " · Auto Attack in range: " .. show(InRange(ATTACK)) .. " · melee now: " .. show(Melee()))
        P("  Within ~10 yd (duel distance): " .. (distLies and "ignored (it said otherwise than your weapon)" or show(Near()))
            .. " · their weapon reaches: " .. ns.TheirMeleeReach() .. " yd (+3 if you both run) · you're "
            .. (Moving("player") and "moving" or "standing") .. ", they're " .. (Moving("target") == false and "standing" or Moving("target") and "moving" or "?"))
        for _, r in ipairs(ranges) do
            local each = {}
            for _, sp in ipairs(r.all or { r }) do each[#each + 1] = sp.name .. " " .. show(InRangeOne(sp.id, sp.name)) end
            P(("  %s%d yd: %s → %s"):format(r.min > 0 and (math.floor(r.min) .. "–") or "", math.floor(r.max + 0.5),
                table.concat(each, ", "), show(InRange(r))))
        end
        if #ranges == 0 then P("  No spells of yours with a range found.") end
        local text, melee, lo, hi = ns.RangeText()
        P("  Shown: " .. tostring(text) .. " · " .. tostring(ns.TheirReach(melee, lo, hi)))
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_TARGET_CHANGED", "SPELLS_CHANGED", "PLAYER_ENTERING_WORLD", "PLAYER_SWING_RANGE_UPDATE",
            "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_COMBAT", "player") else pcall(ev.RegisterEvent, ev, "UNIT_COMBAT") end
    ev:SetScript("OnEvent", function(_, e, ...)
        if e == "UNIT_COMBAT" then
            if not (fr and fr:IsShown()) then return end
            ns.Safe("range", ns.RangeHit, ...)
            if ns.hitByTarget and ns.hitByTarget.at == GetTime() then ns.Safe("range", Update) end
            return
        end
        if e == "PLAYER_SWING_RANGE_UPDATE" then
            ns.Safe("range", ns.SwingRangeEvent, ...)
            if fr and fr:IsShown() then ns.Safe("range", Update) end
            return
        end
        if e == "SPELLS_CHANGED" then ranges = nil end
        if (e == "PLAYER_TARGET_CHANGED" or e == "UI_SCALE_CHANGED" or e == "DISPLAY_SIZE_CHANGED") and fr and fr.attached and C_Timer then
            C_Timer.After(0, function() if fr and fr.attached and not fr.dragging then ns.Safe("range", ns.RangePlace) end end)
        end
        ns.Safe("range", Start)
    end)
end)() end

-- What the game says came and went (UNIT_AURA's news), for you and your target. In a fight Forever won't answer "do
-- you have buff X?" (GetPlayerAuraBySpellID says nil), but it still says which aura was just added, changed and went –
-- SpellActivationOverlay reads its procs that way. Class procs and Shield ask this. Its own frame, made before
-- theirs, so it has the news before they look.
do (function()
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local held = { player = {}, target = {} }    -- unit -> spell ID -> { inst, count, ends, at }
    local instOf = { player = {}, target = {} }  -- unit -> aura instance -> spell ID
    local function Can(v)
        if canaccessvalue then local ok, r = pcall(canaccessvalue, v); return ok and r == true end
        return not (issecretvalue and v ~= nil and issecretvalue(v))
    end
    local function List(v) return Can(v) and type(v) == "table" and v or nil end
    local function Heard(unit, info)
        if not held[unit] or type(info) ~= "table" then return end
        -- a full update: out of a fight the auras can be read again, so the news starts over; in one, what was heard is
        -- all there is – kept (it ends with its time, or the word of it going)
        if Can(info.isFullUpdate) and info.isFullUpdate == true then
            if not InCombatLockdown() then held[unit], instOf[unit] = {}, {} end
            return
        end
        for _, a in ipairs(List(info.addedAuras) or {}) do
            local id, inst = type(a) == "table" and tonumber(Plain(a.spellId)), type(a) == "table" and Plain(a.auraInstanceID)
            if id and inst then
                held[unit][id] = { inst = inst, count = tonumber(Plain(a.applications)), ends = tonumber(Plain(a.expirationTime)), at = GetTime() }
                instOf[unit][inst] = id
            end
        end
        local get = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
        for _, inst in ipairs(List(info.updatedAuraInstanceIDs) or {}) do
            local id = Can(inst) and instOf[unit][inst]
            if id and held[unit][id] and get then
                local ok, a = pcall(get, unit, inst)
                if ok and type(a) == "table" then
                    local h = held[unit][id]
                    h.count = tonumber(Plain(a.applications)) or h.count
                    h.ends = tonumber(Plain(a.expirationTime)) or h.ends
                    h.at = GetTime()
                elseif ok and a == nil and not InCombatLockdown() then
                    -- (gone – out of a fight only: in one the game may answer nil for one that's still on)
                    held[unit][id], instOf[unit][inst] = nil, nil
                end
            end
        end
        for _, inst in ipairs(List(info.removedAuraInstanceIDs) or {}) do
            local id = Can(inst) and instOf[unit][inst]
            if id then
                instOf[unit][inst] = nil
                -- (only if it's still that one: put on again, a new instance took its place – that one stays)
                if held[unit][id] and held[unit][id].inst == inst then held[unit][id] = nil end
            end
        end
    end
    -- heard of and not gone: { inst, count, ends } (its end passed, or `quiet` seconds without news when the game
    -- never said when it ends – a minute if not said: gone)
    function ns.AuraHeld(unit, id, quiet)
        local h = held[unit] and held[unit][id]
        if not h then return nil end
        local now = GetTime()
        if (h.ends and h.ends > 0 and h.ends < now) or ((not h.ends or h.ends <= 0) and now - h.at > (quiet or 60)) then
            held[unit][id], instOf[unit][h.inst] = nil, nil
            return nil
        end
        return h
    end
    ns.AuraNews = Heard   -- (the same news read twice changes nothing: a module can read it first itself)
    function ns.AuraForget(unit, id)
        local h = held[unit] and held[unit][id]
        if h then held[unit][id], instOf[unit][h.inst] = nil, nil end
    end
    function ns.AuraHeldList()
        local t = {}
        for unit, list in pairs(held) do for id in pairs(list) do if ns.AuraHeld(unit, id) then t[#t + 1] = unit .. " " .. id end end end
        table.sort(t)
        return t
    end
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "PLAYER_TARGET_CHANGED")
    if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player", "target") else pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
    ev:SetScript("OnEvent", function(_, e, unit, info)
        if e == "PLAYER_TARGET_CHANGED" then held.target, instOf.target = {}, {} return end
        if unit == "player" or unit == "target" then ns.Safe("aura news", Heard, unit, info) end
    end)
end)() end

-- Shield: how much damage your shields still soak up (Power Word: Shield, Ice Barrier, Mana Shield, Sacrifice, Fire /
-- Frost / Shadow Ward, protection potions …) – a bar that drains as they're hit, the amount on it, under it the ones
-- for one kind of damage only ("+600 Fire"). Any buff of yours whose text says "Absorbs 1200 damage" counts. The
-- amounts come from the buff itself (it counts down as it's hit), else the game's total; hidden by the game in a
-- fight, they're still shown (the game draws them) – just not split up. Moves with Unlock bars.
do (function()
    local fr, ticker, label
    local known = {}   -- spellID -> true (a shield) / false (looked at, isn't)
    local knownNo = {} -- spellID -> { at, n }: when it was last found not to be one, how many times
    local tops = {}    -- auraInstanceID -> the most it held (what the bar drains from)
    local last         -- what it showed last (for a fight, when the names are hidden)
    local endsBy = {}  -- shield name -> when it runs out (GetTime), kept for a fight when the game hides it
    local durBy = {}   -- shield name -> how long it lasts when new (the icon's sweep)
    -- the wards (one kind of damage only), for a fight when the game hides what's in them: their kind (seen, else
    -- these), what they held when last seen
    local WARD_SCHOOL = { ["Fire Ward"] = "Fire", ["Frost Ward"] = "Frost", ["Shadow Ward"] = "Shadow",
        ["Fire Protection"] = "Fire", ["Frost Protection"] = "Frost", ["Shadow Protection"] = "Shadow",
        ["Nature Protection"] = "Nature", ["Arcane Protection"] = "Arcane", ["Holy Protection"] = "Holy" }
    local schoolBy, wardSeen = {}, {}   -- name -> its kind · name -> { amount, top }
    local NOT_SHIELD = { ["Frigid Power"] = true }   -- (says "absorb", isn't one)
    local SHIELD_SET = {}                            -- (the spell IDs below, filled there)
    local topBy = {}                                 -- name -> the most it held when last read (a fight hides it)
    local holdSecret = false                         -- (a fight: the game's own total on the bar till it ends)
    -- in a fight, the game answering for none of them while its total says something still holds (Ice Barrier broke,
    -- the Fire Ward's left – seen in game): the wards seen before, not run out
    local function LeftWards()
        local now, t, ends = GetTime(), {}, {}
        for n, e in pairs(endsBy) do
            if e > now and (schoolBy[n] or WARD_SCHOOL[n]) then t[#t + 1] = n; ends[n] = e end
        end
        table.sort(t)
        return t, ends
    end
    -- how long each lasts when new (a shield cast in a fight, when the game hides its time)
    local DUR = { ["Power Word: Shield"] = 30, ["Ice Barrier"] = 60, ["Mana Shield"] = 60, ["Fire Ward"] = 30,
        ["Frost Ward"] = 30, ["Sacrifice"] = 30, ["Shadow Ward"] = 30 }
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end
    local function On() return db() and db().shieldBar ~= false end
    local COLORS = { ["Power Word: Shield"] = { 1, 0.95, 0.75 }, ["Ice Barrier"] = { 0.45, 0.8, 1 },
        ["Mana Shield"] = { 0.65, 0.5, 1 }, ["Sacrifice"] = { 0.6, 0.35, 0.8 } }
    local function KnownName(n) return n and (COLORS[n] or DUR[n] or WARD_SCHOOL[n]) and true or false end
    local SCHOOL = { Fire = { 1, 0.45, 0.2 }, Frost = { 0.45, 0.8, 1 }, Shadow = { 0.7, 0.45, 1 }, Nature = { 0.4, 0.9, 0.3 },
        Arcane = { 0.9, 0.6, 1 }, Holy = { 1, 0.9, 0.5 }, Physical = { 0.85, 0.85, 0.85 } }
    local function Hex(c) return ("|cff%02x%02x%02x"):format(c[1] * 255, c[2] * 255, c[3] * 255) end
    -- "Absorbs 1050 damage." / "Absorbs 975 Fire damage": the amount and the kind (nil: all)
    -- (any wording: "Absorbs up to 120 damage", "absorbing 438 damage", "Absorbs 1950 to 3250 fire damage" – the
    -- first number after "absorb" in a line that also says "damage")
    -- strict (a buff that isn't a known shield): only a line that starts with "Absorbs" – not one that says it in
    -- passing, like Forever's Frigid Power (read as a frost ward once – seen in game)
    local function FromText(text, strict)
        if type(text) ~= "string" then return nil end
        for line in text:gmatch("[^\n]+") do
            local l = line:lower()
            local at = l:find("absorb", 1, true)
            if strict and not l:match("^%s*absorb") then at = nil end
            local dmg = at and l:find("damage", at, true)
            if dmg then
                local part = l:sub(at)
                local n = part:match("(%d[%d,]*)")
                if n then
                    -- the kind: only the word right before that first "damage" ("absorbs 523 fire damage"; not a
                    -- "frost" further on, like Forever's Ice Barrier giving frost spell power)
                    local w = l:sub(at, dmg - 1):match("(%a+)%s*$")
                    w = w and (w:sub(1, 1):upper() .. w:sub(2))
                    return tonumber((n:gsub(",", ""))), (w and SCHOOL[w]) and w or nil
                end
            end
        end
        return nil
    end
    -- the buff's tooltip text, whichever way this client gives it (the last way that worked is tried first)
    local function Lines(data)
        if not (type(data) == "table" and type(data.lines) == "table") then return nil end
        local out = {}
        for _, l in ipairs(data.lines) do
            local t = Plain(l.leftText)
            if type(t) == "string" then out[#out + 1] = t end
        end
        return #out > 0 and table.concat(out, "\n") or nil
    end
    local scan
    local WAYS = {
        { "buff by instance", function(a) local T = C_TooltipInfo
            if T and T.GetUnitBuffByAuraInstanceID and a.auraInstanceID then
                local ok, d = pcall(T.GetUnitBuffByAuraInstanceID, "player", a.auraInstanceID); return ok and Lines(d) end end },
        { "aura by index", function(a, i) local T = C_TooltipInfo
            if T and T.GetUnitAura then local ok, d = pcall(T.GetUnitAura, "player", i, "HELPFUL"); return ok and Lines(d) end end },
        { "buff by index", function(a, i) local T = C_TooltipInfo
            if T and T.GetUnitBuff then local ok, d = pcall(T.GetUnitBuff, "player", i, "HELPFUL"); return ok and Lines(d) end end },
        { "hidden tooltip", function(a, i)
            if not scan then
                scan = CreateFrame("GameTooltip", "WatchXShieldTip", UIParent, "GameTooltipTemplate")
            end
            if not (scan and scan.SetUnitAura) then return nil end
            scan:SetOwner(WorldFrame, "ANCHOR_NONE")
            scan:ClearLines()
            if not pcall(scan.SetUnitAura, scan, "player", i, "HELPFUL") then return nil end
            local out = {}
            for n = 1, math.min(scan:NumLines() or 0, 8) do
                local fs = _G["WatchXShieldTipTextLeft" .. n]
                local t = fs and Plain(fs:GetText())
                if type(t) == "string" and t ~= "" then out[#out + 1] = t end
            end
            scan:Hide()
            return #out > 0 and table.concat(out, "\n") or nil
        end },
    }
    local way   -- the one that last gave a shield's amount
    local function TipText(a, i, report)
        if way and not report then
            local t = WAYS[way][2](a, i)
            if t and FromText(t) then return t end
        end
        local first
        for k, w in ipairs(WAYS) do
            local t = w[2](a, i)
            if report then report(w[1], t) end
            if t and FromText(t) then way = k; return t end
            first = first or t
        end
        return first
    end
    local function Desc(id)
        local f = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
        if not f then return nil end
        local ok, t = pcall(f, id)
        return ok and Plain(t) or nil
    end
    -- your shields now: { name, amount, top, school, color }, the total for all damage, and its most
    function ns.ShieldRead()
        local A = C_UnitAuras
        if not (A and A.GetAuraDataByIndex) then return nil end
        local list, all, allTop, seen = {}, 0, 0, {}
        local readable = true   -- false: the game hides your buffs (a fight) – then only its total tells
        for i = 1, 40 do
            local ok, a = pcall(A.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok then readable = false break end
            if type(a) ~= "table" then break end
            if Secret(a.spellId) or Secret(a.name) then readable = false end
            local id, name = Plain(a.spellId), Plain(a.name)
            if type(id) == "number" and name and NOT_SHIELD[name] then known[id] = false end
            local strict = not (SHIELD_SET[id] or KnownName(name))
            if type(id) == "number" and known[id] == false and knownNo[id] and knownNo[id].n < 3
                    and GetTime() - knownNo[id].at > 15 then
                known[id] = nil
            end
            if type(id) == "number" and known[id] ~= false then
                local amount, school
                local p = type(a.points) == "table" and Plain(a.points[1])
                local text = (known[id] == nil or not (type(p) == "number" and p > 0)) and not known["n" .. id]
                    and TipText(a, i) or nil
                local tn, ts = FromText(text, strict)
                -- its text has no amount (Forever's Mana Shield): not read again 4 times a second
                if text and not tn and known[id] then known["n" .. id] = true end
                if known[id] == nil then
                    local desc = Desc(id)
                    local dn, ds = FromText(desc, strict)
                    if tn or dn then
                        known[id], known[-id] = true, ts or ds or "all"
                        db().shieldIDs = type(db().shieldIDs) == "table" and db().shieldIDs or {}
                        db().shieldIDs[id] = true   -- (remembered: in a fight it's asked by its ID)
                    elseif type(text) == "string" and text:find("\n", 1, true) then
                        -- (read – its name and more – and no "Absorbs": not a shield; just its name: not loaded yet,
                        -- asked again; a "no" is looked at again a little later, a couple of times)
                        known[id] = false
                        knownNo[id] = { at = GetTime(), n = (knownNo[id] and knownNo[id].n or 0) + 1 }
                    end
                end
                local guess
                if known[id] and not ((type(p) == "number" and p > 0) or tn) then
                    guess = FromText(Desc(id))   -- (nothing live: what it holds when new – it won't drain)
                end
                if known[id] then
                    school = known[-id] ~= "all" and known[-id] or nil
                    amount = (type(p) == "number" and p > 0) and p or tn or guess
                    if amount then
                        local inst = Plain(a.auraInstanceID) or id
                        seen[inst] = true
                        tops[inst] = math.max(tops[inst] or 0, amount)
                        local exp, len = Plain(a.expirationTime), Plain(a.duration)
                        exp = type(exp) == "number" and exp > 0 and exp or nil
                        len = type(len) == "number" and len > 0 and len or nil
                        list[#list + 1] = { name = name or "Shield", amount = amount, top = tops[inst], school = school, guess = guess and amount == guess, ends = exp, dur = len,
                            color = school and SCHOOL[school] or COLORS[name] or { 1, 0.82, 0 } }
                        if not school then all, allTop = all + amount, allTop + tops[inst] end
                    end
                end
            end
        end
        for inst in pairs(tops) do if not seen[inst] then tops[inst] = nil end end
        table.sort(list, function(a, b) return a.amount > b.amount end)
        return list, all, allTop, readable
    end
    -- in a fight (your buffs hidden): which shields are up, asked by their spell IDs – the game says whether you have
    -- an aura even when it hides what's in it. nil: can't ask.
    local SHIELD_IDS = { 17, 592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901,   -- Power Word: Shield
        11426, 13031, 13032, 13033, 1463, 8494, 8495, 10191, 10192, 10193,             -- Ice Barrier, Mana Shield
        543, 8457, 8458, 10223, 10225, 6143, 8461, 8462, 10177, 28609,                 -- Fire Ward, Frost Ward
        7812, 19438, 19440, 19441, 19442, 19443, 6229, 11739, 11740, 28610 }           -- Sacrifice, Shadow Ward
    for _, id in ipairs(SHIELD_IDS) do SHIELD_SET[id] = true end
    -- (Dispels asks: a shield gone early was most likely broken by a hit)
    function ns.IsShieldAura(id, name)
        return (id and (SHIELD_SET[id] or known[id] == true)) or (name and not NOT_SHIELD[name] and KnownName(name)) or false
    end
    -- the ones learnt as shields before (remembered for a fight): looked at again once – a buff that only said "absorb"
    -- in passing (Forever's Frigid Power) is let go, and what was kept of it
    local checked = false
    local function CheckLearnt()
        if checked then return end
        checked = true
        local ids = type(db().shieldIDs) == "table" and db().shieldIDs or {}
        for id in pairs(ids) do
            if not SHIELD_SET[id] then
                local n = (C_Spell and C_Spell.GetSpellName and Plain(C_Spell.GetSpellName(id))) or nil
                local desc = (C_Spell and C_Spell.GetSpellDescription and Plain(C_Spell.GetSpellDescription(id))) or nil
                if n and (NOT_SHIELD[n] or not (KnownName(n) or (type(desc) == "string" and desc ~= "" and FromText(desc, true)) or desc == nil or desc == "")) then
                    ids[id], known[id] = nil, false
                    schoolBy[n], endsBy[n], wardSeen[n], castAt[n] = nil, nil, nil, nil
                end
            end
        end
    end
    local function SpellName(id)
        local get = C_Spell and C_Spell.GetSpellName
        local ok, n = pcall(get or GetSpellInfo, id)
        return ok and Plain(n) or nil
    end
    -- a shield's instance the game gave as live in a fight: a nil for that same one then means it's gone (one it never
    -- gave isn't taken as gone – the game may just be hiding it)
    local instTrust = {}
    -- a shield of yours seen cast in a fight by its cooldown starting (the game's news of it doesn't always come –
    -- seen in game) or by your own cast of it: name -> GetTime() it was cast
    local castAt = {}
    local castId = {}   -- name -> the spell id it was cast with (its text says what it holds new)
    local function ShieldsUp()
        local f = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
        if type(f) ~= "function" then return nil end
        CheckLearnt()
        local ids, names, seen, ends, idOf = {}, {}, {}, {}, {}
        for _, id in ipairs(SHIELD_IDS) do ids[id] = true end
        for id in pairs(type(db().shieldIDs) == "table" and db().shieldIDs or {}) do ids[id] = true end
        for id, yes in pairs(known) do if yes then ids[id] = true end end
        local fight = InCombatLockdown and InCombatLockdown()
        for id in pairs(ids) do
            local ok, a = pcall(f, id)
            if ok and a == nil and not fight then ns.AuraForget("player", id) end   -- (out of a fight: true, not there)
            local h = not (ok and a ~= nil) and ns.AuraHeld and ns.AuraHeld("player", id, 90)
            -- (heard of: still there? asked by its instance – it broke without word of it going, seen in game)
            local g = h and h.inst and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
            if g then
                local ok2, d = pcall(g, "player", h.inst)
                if ok2 and d ~= nil and fight then instTrust[h.inst] = true
                elseif ok2 and d == nil and (instTrust[h.inst] or not fight) then
                    instTrust[h.inst] = nil
                    ns.AuraForget("player", id); h = nil
                end
            end
            if h then a = { expirationTime = h.ends } end   -- (cast in a fight: the game's news said it came)
            if ok and a ~= nil or h then
                local n = SpellName(id) or "Shield"
                if not seen[n] then seen[n] = true; names[#names + 1] = n end
                idOf[n] = idOf[n] or id
                local e = type(a) == "table" and Plain(a.expirationTime)
                if type(e) == "number" and e > 0 then ends[n] = e end   -- (if the game still says when it ends)
            end
        end
        local now = GetTime()
        for n, t in pairs(castAt) do
            if now - t < (DUR[n] or 30) then
                if not seen[n] then seen[n] = true; names[#names + 1] = n end
                idOf[n] = idOf[n] or castId[n]
                ends[n] = ends[n] or (t + (DUR[n] or 30))
            else
                castAt[n] = nil
            end
        end
        table.sort(names)
        return names, ends, idOf
    end
    -- in a fight: what one shield still holds, as the game gives it – a number, or hidden (the game can still show it,
    -- WatchX can't work with it); nil: it won't say
    local function LiveAmount(id)
        if not id then return nil end
        local a
        local f = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
        if f then local ok, r = pcall(f, id); if ok and type(r) == "table" then a = r end end
        if not a then   -- (cast in the fight: asked by its instance, from the game's news)
            local h = ns.AuraHeld and ns.AuraHeld("player", id, 90)
            local g = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
            if h and h.inst and g then local ok, r = pcall(g, "player", h.inst); if ok and type(r) == "table" then a = r end end
        end
        if not a then return nil end
        local ok, v = pcall(function() local p = a.points; return type(p) == "table" and p[1] or nil end)
        if not ok or v == nil then return nil end
        if Secret(v) then return v end
        return type(v) == "number" and v > 0 and v or nil
    end
    -- the game's own total (may be hidden in a fight: then it's only drawn, not read)
    local function GameTotal()
        if type(UnitGetTotalAbsorbs) ~= "function" then return nil end
        local ok, v = pcall(UnitGetTotalAbsorbs, "player")
        if not ok or v == nil then return nil end
        return v
    end
    local function Short(n)
        if Secret(n) then return n end
        n = tonumber(n) or 0
        if n >= 10000 then return ("%.1fk"):format(n / 1000) end
        return tostring(math.floor(n + 0.5))
    end
    local function Title() return "|cffffd100Shield|r · drag to move · wheel: size (" .. Pct(fr:GetScale()) .. ")" end
    local function Build()
        fr = CreateFrame("Frame", "WatchXShield", UIParent)
        fr:SetSize(180, 18)
        fr:SetFrameStrata("MEDIUM")
        fr:SetClampedToScreen(true)
        fr:SetMovable(true)
        fr:SetScale(ClampScale(db().shieldScale))
        LoadPoint(fr, "shieldPoint", { "CENTER", "CENTER", 0, -170 })
        fr.edge = CreateFrame("Frame", nil, fr)
        fr.bg = fr:CreateTexture(nil, "BACKGROUND")
        fr.bg:SetAllPoints()
        fr.bar = CreateFrame("StatusBar", nil, fr)
        fr.bar:SetPoint("TOPLEFT", 2, -2); fr.bar:SetPoint("BOTTOMRIGHT", -2, 2)
        fr.bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        fr.bar:SetMinMaxValues(0, 1)
        fr.bar:SetValue(1)
        -- (a ward after a hidden amount that holds more than was thought: cut at the bar's end, never past it)
        if fr.bar.SetClipsChildren then pcall(fr.bar.SetClipsChildren, fr.bar, true) end
        -- the icon: a square as tall as the bar, in the same frame (black back, gold edge), a dark sweep over it as
        -- the shield's time runs down (the game's own, like a buff's), the seconds on it
        fr.iconBox = CreateFrame("Frame", nil, fr)
        fr.iconBox:SetSize(18, 18)
        fr.iconBox.back = fr.iconBox:CreateTexture(nil, "BACKGROUND")
        fr.iconBox.back:SetAllPoints()
        fr.iconBox.back:SetColorTexture(0, 0, 0, 1)
        fr.icon = fr.iconBox:CreateTexture(nil, "ARTWORK")
        fr.icon:SetPoint("TOPLEFT", 1, -1); fr.icon:SetPoint("BOTTOMRIGHT", -1, 1)
        fr.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        fr.swipe = CreateFrame("Cooldown", nil, fr.iconBox, "CooldownFrameTemplate")
        fr.swipe:SetAllPoints(fr.icon)
        fr.swipe:SetReverse(true)
        fr.swipe:SetDrawEdge(false)
        fr.swipe:SetDrawBling(false)
        fr.swipe:SetHideCountdownNumbers(true)
        fr.swipe:SetSwipeColor(0, 0, 0, 0.6)
        fr.swipe:Hide()
        -- when you can cast it again (the shield gone, its spell cooling down): the game's own swipe and numbers on the
        -- icon – it counts them down itself, in a fight too (when Forever hides the cooldown from addons)
        fr.cd = CreateFrame("Cooldown", nil, fr.iconBox, "CooldownFrameTemplate")
        fr.cd:SetAllPoints(fr.icon)
        fr.cd:SetDrawEdge(false)
        fr.cd:SetHideCountdownNumbers(false)
        fr.cd:SetSwipeColor(0, 0, 0, 0.7)
        fr.cd:SetScript("OnCooldownDone", function()
            fr.cdKey = nil
            if ns.UpdateShield then ns.Safe("shield", ns.UpdateShield) end
        end)
        fr.cd:Hide()
        fr.iconBox.edge = CreateFrame("Frame", nil, fr.iconBox)
        fr.iconBox.edge:SetFrameLevel(math.max(fr.swipe:GetFrameLevel(), fr.cd:GetFrameLevel()) + 1)
        fr.name = fr.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fr.name:SetPoint("LEFT", fr.bar, "LEFT", 4, 0)
        -- amount2: the wards' part ("+175"), when the game won't let a hidden amount be joined to it
        fr.amount2 = fr.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fr.amount2:SetPoint("RIGHT", fr.bar, "RIGHT", -4, 0)
        fr.amount = fr.bar:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fr.amount:SetPoint("RIGHT", fr.amount2, "LEFT", 0, 0)
        fr.name:SetPoint("RIGHT", fr.amount, "LEFT", -4, 0)
        fr.name:SetJustifyH("LEFT")
        fr.name:SetWordWrap(false)
        fr.extra = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fr.extra:SetPoint("TOP", fr, "BOTTOM", 0, -6)
        -- time left: on the icon (or beside the bar without one); the bar and icon pulse in its last seconds
        fr.timeHolder = CreateFrame("Frame", nil, fr)
        fr.timeHolder:SetAllPoints(fr)
        fr.timeHolder:SetFrameLevel(fr.iconBox.edge:GetFrameLevel() + 2)
        fr.time = fr.timeHolder:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        fr.time:SetShadowOffset(0, 0)
        fr.time:Hide()
        local function Pulser(region)
            local ag = region:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(1); a:SetToAlpha(0.3)
            a:SetDuration(0.4)
            a:SetSmoothing("IN_OUT")
            return ag
        end
        fr.pulses = { Pulser(fr.bar), Pulser(fr.iconBox) }
        fr:RegisterForDrag("LeftButton")
        ns.MoveHover(fr)
        fr:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        fr:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "shieldPoint")
        end)
        fr:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "shieldScale", delta)
            SavePoint(self, "shieldPoint")
            if label then label:Set(self, Title()) end
        end)
        fr:EnableMouse(false)
        fr:Hide()
        ns.ShieldLook()
    end
    -- its look (the settings page): size, frame (gold / thin / none), background, flat or shiny, what's on it
    local function FrameStyle()
        local f = db().shieldFrame
        return (f == "thin" or f == "none") and f or "gold"
    end
    local function OwnColor()
        local c = db().shieldColor
        return type(c) == "table" and { c[1] or 1, c[2] or 0.82, c[3] or 0 } or { 1, 0.82, 0 }
    end
    -- n segments: thin dark gaps across a bar of length len (bar: the StatusBar; store: where its gaps are kept)
    local function Gaps(bar, store, n, vert, len)
        store.gaps = store.gaps or {}
        for i = 1, math.max(#store.gaps, n - 1) do
            local g = store.gaps[i]
            if i <= n - 1 then
                if not g then
                    g = bar:CreateTexture(nil, "OVERLAY", nil, 1)
                    store.gaps[i] = g
                end
                g:SetColorTexture(0.04, 0.03, 0.02, 1)
                g:ClearAllPoints()
                if vert then
                    g:SetHeight(2); g:SetPoint("LEFT", bar, "BOTTOMLEFT", 0, len * i / n); g:SetPoint("RIGHT", bar, "BOTTOMRIGHT", 0, len * i / n)
                else
                    g:SetWidth(2); g:SetPoint("TOP", bar, "TOPLEFT", len * i / n, 0); g:SetPoint("BOTTOM", bar, "BOTTOMLEFT", len * i / n, 0)
                end
                g:Show()
            elseif g then
                g:Hide()
            end
        end
    end
    -- the bar's look: "matte" (one colour, softly shaded – the usual), "shiny" (the game's), "flat"
    local function BarLook()
        local v = db().shieldTexture
        if v == "matte" or v == "shiny" or v == "flat" then return v end
        return db().shieldFlat == true and "flat" or "matte"
    end
    local function Texture(bar, vert)
        local look = BarLook()
        bar:SetStatusBarTexture(look == "shiny" and "Interface\\TargetingFrame\\UI-StatusBar" or "Interface\\Buttons\\WHITE8X8")
        -- matte: a soft shade over the fill – a little light on top, a little dark below (no gloss)
        if not bar.shade then
            bar.shade = bar:CreateTexture(nil, "OVERLAY", nil, 0)
            bar.shade:SetColorTexture(1, 1, 1, 1)
        end
        local o = vert and "HORIZONTAL" or "VERTICAL"   -- (upright: across it)
        local ok = CreateColor and bar.shade.SetGradient
            and pcall(bar.shade.SetGradient, bar.shade, o, CreateColor(0, 0, 0, 0.3), CreateColor(1, 1, 1, 0.12))
        if not ok and bar.shade.SetGradientAlpha then pcall(bar.shade.SetGradientAlpha, bar.shade, o, 0, 0, 0, 0.3, 1, 1, 1, 0.12) end
        local fill = bar.GetStatusBarTexture and bar:GetStatusBarTexture()
        bar.shade:ClearAllPoints()
        if fill then bar.shade:SetAllPoints(fill) else bar.shade:SetAllPoints(bar) end
        bar.shade:SetShown(look == "matte")
    end
    -- a frame's edge: gold (a little outside it), thin, none
    local function Edge(e, around, style)
        e:ClearAllPoints()
        if style == "gold" then
            e:SetPoint("TOPLEFT", around, "TOPLEFT", -4, 4); e:SetPoint("BOTTOMRIGHT", around, "BOTTOMRIGHT", 4, -4)
        else
            e:SetAllPoints(around)
        end
        if style == "none" then
            if e.SetBackdrop then e:SetBackdrop(nil) end
        elseif Backdrop(e, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = style == "gold" and 12 or 8 }) then
            e:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], style == "gold" and 1 or 0.9)
        end
    end
    function ns.ShieldLook()
        if not fr then return end
        local d = db()
        local w, h = tonumber(d.shieldWidth) or 180, tonumber(d.shieldHeight) or 18
        local vert = d.shieldVertical == true
        if vert then fr:SetSize(h, w) else fr:SetSize(w, h) end   -- (upright: the width is its height)
        fr:SetScale(ClampScale(d.shieldScale))
        fr:SetAlpha(math.max(0.1, math.min(1, tonumber(d.shieldAlpha) or 1)))
        if fr.bar.SetOrientation then fr.bar:SetOrientation(vert and "VERTICAL" or "HORIZONTAL") end
        -- upright: the amount under it, the icon on top, the wards under the amount; lying: as before
        local style = FrameStyle()
        -- the icon: as tall as the bar (as wide, upright), its frame clear of the bar's
        local gap = style == "gold" and 11 or 5
        fr.amount:ClearAllPoints(); fr.amount2:ClearAllPoints(); fr.iconBox:ClearAllPoints(); fr.extra:ClearAllPoints()
        if vert then
            fr.amount:SetPoint("TOP", fr, "BOTTOM", 0, -6)
            fr.amount2:SetPoint("LEFT", fr.amount, "RIGHT", 0, 0)
            fr.iconBox:SetPoint("BOTTOM", fr, "TOP", 0, gap)
            fr.extra:SetPoint("TOP", fr.amount, "BOTTOM", 0, -3)
        else
            fr.amount2:SetPoint("RIGHT", fr.bar, "RIGHT", -4, 0)
            fr.amount:SetPoint("RIGHT", fr.amount2, "LEFT", 0, 0)
            fr.iconBox:SetPoint("RIGHT", fr, "LEFT", -gap, 0)
            fr.extra:SetPoint("TOP", fr, "BOTTOM", 0, -6)
        end
        fr.iconBox:SetSize(h, h)
        local nf = fr.time:GetFont()
        if nf then fr.time:SetFont(nf, math.max(9, math.floor(h * 0.6 + 0.5)), "OUTLINE") end
        local cfs = fr.cd.GetCountdownFontString and fr.cd:GetCountdownFontString()   -- (the game's numbers: the same look)
        if cfs and nf then pcall(cfs.SetFont, cfs, nf, math.max(9, math.floor(h * 0.6 + 0.5)), "OUTLINE") end
        -- segments: thin gaps across the bar (drawn once – nothing moves them)
        Gaps(fr.bar, fr, math.floor(tonumber(d.shieldSegments) or 0), vert, w - 4)
        Edge(fr.edge, fr, style)
        Edge(fr.iconBox.edge, fr.iconBox, style)
        if style == "none" then fr.iconBox.back:SetColorTexture(0, 0, 0, 0.8) else fr.iconBox.back:SetColorTexture(0, 0, 0, 1) end
        fr.bg:SetColorTexture(0.06, 0.05, 0.04, math.max(0, math.min(1, tonumber(d.shieldBg) or 0.85)))
        Texture(fr.bar, vert)
        local font = h >= 20 and "GameFontHighlight" or "GameFontHighlightSmall"
        fr.name:SetFontObject(font)
        fr.amount:SetFontObject(h >= 16 and "GameFontHighlight" or "GameFontHighlightSmall")
        fr.amount2:SetFontObject(h >= 16 and "GameFontHighlight" or "GameFontHighlightSmall")
        for _, l in ipairs(fr.lines or {}) do l.look = nil end   -- (the ward lines: their look again when next drawn)
        if fr.lastPaint and ns.ShieldRepaint then ns.ShieldRepaint() end
    end
    -- the wards (one kind of damage only: a Fire Ward, a potion) as thin lines under the bar, each draining as it's
    -- hit, in its kind's colour (beside it, upright); with segments, the same gaps
    local function WardStyle()
        local v = db().shieldWardStyle
        return (v == "lines" or v == "text") and v or "inside"
    end
    -- in the bar: each ward right after the shield's own fill, in its kind's colour, as long as what it holds
    local function Segs(wards, cap)
        fr.segs = fr.segs or {}
        local vert = db().shieldVertical == true
        local fill = fr.bar.GetStatusBarTexture and fr.bar:GetStatusBarTexture()
        local len = (vert and fr.bar:GetHeight() or fr.bar:GetWidth()) or 0
        local n, prev, back = 0, fill, nil
        for _, wd in ipairs(wards or {}) do
            local a = tonumber(Plain(wd.amount))
            -- (quiet: only the game's total is known, and the ward's in it – drawn after it, it was counted twice and ran
            -- off the end of the bar; so inside the fill, back from its end. Not known: not drawn)
            if fill and a and a > 0 and wd.known ~= false and cap and cap > 0 and len > 0 then
                n = n + 1
                local t = fr.segs[n]
                if not t then
                    t = fr.bar:CreateTexture(nil, "ARTWORK", nil, 2)
                    t:SetTexture("Interface\\Buttons\\WHITE8X8")
                    fr.segs[n] = t
                end
                t:SetVertexColor(wd.color[1], wd.color[2], wd.color[3], 1)
                t:ClearAllPoints()
                local size = math.max(1, math.floor(len * math.min(1, a / cap) + 0.5))
                if wd.quiet then   -- inside the fill: the first at its end, the next before that one
                    if vert then
                        if back then t:SetPoint("TOPLEFT", back, "BOTTOMLEFT", 0, 0); t:SetPoint("TOPRIGHT", back, "BOTTOMRIGHT", 0, 0)
                        else t:SetPoint("TOPLEFT", fill, "TOPLEFT", 0, 0); t:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0) end
                        t:SetHeight(size)
                    else
                        if back then t:SetPoint("TOPRIGHT", back, "TOPLEFT", 0, 0); t:SetPoint("BOTTOMRIGHT", back, "BOTTOMLEFT", 0, 0)
                        else t:SetPoint("TOPRIGHT", fill, "TOPRIGHT", 0, 0); t:SetPoint("BOTTOMRIGHT", fill, "BOTTOMRIGHT", 0, 0) end
                        t:SetWidth(size)
                    end
                    back = t
                else
                    if vert then
                        t:SetPoint("BOTTOMLEFT", prev, "TOPLEFT", 0, 0); t:SetPoint("BOTTOMRIGHT", prev, "TOPRIGHT", 0, 0); t:SetHeight(size)
                    else
                        t:SetPoint("TOPLEFT", prev, "TOPRIGHT", 0, 0); t:SetPoint("BOTTOMLEFT", prev, "BOTTOMRIGHT", 0, 0); t:SetWidth(size)
                    end
                    prev = t
                end
                t:Show()
            end
        end
        for i = n + 1, #fr.segs do fr.segs[i]:Hide() end
    end
    local function Lines(wards)
        fr.lines = fr.lines or {}
        local d = db()
        local vert = d.shieldVertical == true
        local w, h = tonumber(d.shieldWidth) or 180, tonumber(d.shieldHeight) or 18
        local lh = math.max(3, math.floor(h * 0.3 + 0.5))
        local off = FrameStyle() == "gold" and 7 or 3
        for i = 1, math.max(#fr.lines, #(wards or {})) do
            local wd, l = wards and wards[i], fr.lines[i]
            if wd then
                if not l then
                    l = CreateFrame("StatusBar", nil, fr)
                    l.bg = l:CreateTexture(nil, "BACKGROUND")
                    l.bg:SetPoint("TOPLEFT", -1, 1); l.bg:SetPoint("BOTTOMRIGHT", 1, -1)
                    l.bg:SetColorTexture(0, 0, 0, 0.85)
                    fr.lines[i] = l
                end
                if not l.look then   -- (its place and look: again after a change on the settings page)
                    l.look = true
                    l:ClearAllPoints()
                    local at = off + (i - 1) * (lh + 3)
                    if vert then
                        l:SetPoint("TOPLEFT", fr, "TOPRIGHT", at, 0); l:SetPoint("BOTTOMLEFT", fr, "BOTTOMRIGHT", at, 0)
                        l:SetWidth(lh)
                    else
                        l:SetPoint("TOPLEFT", fr, "BOTTOMLEFT", 0, -at); l:SetPoint("TOPRIGHT", fr, "BOTTOMRIGHT", 0, -at)
                        l:SetHeight(lh)
                    end
                    if l.SetOrientation then l:SetOrientation(vert and "VERTICAL" or "HORIZONTAL") end
                    Texture(l, vert)
                    Gaps(l, l, math.floor(tonumber(d.shieldSegments) or 0), vert, w)
                end
                l:SetMinMaxValues(0, math.max(1, tonumber(Plain(wd.top)) or tonumber(Plain(wd.amount)) or 1))
                if not pcall(l.SetValue, l, wd.amount) then l:SetValue(0) end
                l:SetStatusBarColor(wd.color[1], wd.color[2], wd.color[3], 1)
                l:Show()
            elseif l then
                l:Hide()
            end
        end
    end
    -- (cooling etc.: wards = { { amount, top, color, school, guess }, … } – the ones not on the bar itself)
    -- (cooling: the shield's gone, its spell not ready yet – an empty bar, no amount)
    local function Paint(names, amount, top, color, icon, extras, guess, wards, cooling)
        if not fr then Build() end
        local d = db()
        fr.lastPaint = { names, amount, top, color, icon, extras, guess, wards, cooling }
        fr.name:SetText(names or "")
        fr.name:SetShown(d.shieldNames ~= false and d.shieldVertical ~= true)   -- (upright: no room for names)
        local shown = Short(amount)
        if guess and not Secret(shown) then shown = shown .. "?" end   -- (no live amount: what it holds when new)
        local style = WardStyle()
        local wl = d.shieldWards ~= false and wards and #wards > 0 and wards or nil
        local lines = style == "lines" and wl or nil
        -- what the wards hold too, on the bar: "448 +523" – or "623 incl. 175" when only the total is known (the ward's in
        -- it); hidden ones too (the game shows them)
        local tail = ""
        if wl and style ~= "text" then
            for _, wd in ipairs(wl) do
                if wd.known ~= false then
                    local ok, r = pcall(function() return tail .. " " .. Hex(wd.color) .. (wd.quiet and "incl. " or "+") .. Short(wd.amount) .. (wd.guess and "?" or "") .. "|r" end)
                    if ok and r ~= nil then tail = r end
                end
            end
        end
        Lines(lines)
        -- one text, if the game lets a hidden amount be joined to more; else the wards' part beside it, a text of its own
        local joined
        if tail ~= "" then local ok, r = pcall(function() return shown .. tail end); if ok then joined = r end end
        if cooling then shown, joined, tail = "", nil, "" end
        if joined then
            pcall(fr.amount.SetText, fr.amount, joined); fr.amount2:SetText("")
        else
            pcall(fr.amount.SetText, fr.amount, shown); pcall(fr.amount2.SetText, fr.amount2, tail)
        end
        fr.amount:SetShown(d.shieldAmount ~= false)
        fr.amount2:SetShown(d.shieldAmount ~= false)
        -- in the bar: room for the wards after the shield's own (what they held at most)
        local cap = math.max(1, tonumber(top) or 1)
        local inside = style == "inside" and wl or nil
        if inside then
            for _, wd in ipairs(inside) do
                local t = tonumber(Plain(wd.top)) or tonumber(Plain(wd.amount))
                if t and t > 0 and tonumber(Plain(wd.amount)) then cap = cap + t end
            end
        end
        fr.bar:SetMinMaxValues(0, cap)
        if not pcall(fr.bar.SetValue, fr.bar, amount or 0) then fr.bar:SetValue(top or 1) end
        if d.shieldOwnColor == true then color = OwnColor() end
        fr.bar:SetStatusBarColor(color[1], color[2], color[3], 1)
        Segs(inside, cap)
        fr.icon:SetTexture(icon)
        fr.iconBox:SetShown(icon ~= nil and d.shieldIcon ~= false)
        extras = d.shieldWards ~= false and (style == "text" or not wl) and extras or nil
        fr.extra:SetText(extras or "")
        fr.extra:SetShown(extras ~= nil)
        fr:Show()
    end
    -- (a change on the settings page: the same again, in the new look)
    local function Repaint() local l = fr and fr.lastPaint; if l then Paint(l[1], l[2], l[3], l[4], l[5], l[6], l[7], l[8], l[9]) end end
    ns.ShieldRepaint = Repaint
    -- time left (ends: GetTime() it runs out; nil: not known / none) – and the pulse in its last 5 seconds
    local function Pulse(on)
        for _, ag in ipairs(fr and fr.pulses or {}) do
            if on and not ag:IsPlaying() then ag:Play() elseif not on and ag:IsPlaying() then ag:Stop() end
        end
    end
    -- the sweep over the icon: how much of its time has gone (dur: how long it lasts when new; nil: none)
    local function Sweep(ends, dur)
        local key = ends and dur and dur > 0 and db().shieldTimer ~= false and (ends .. ":" .. dur) or nil
        if key == fr.sweepKey then return end
        fr.sweepKey = key
        if key then fr.swipe:Show(); fr.swipe:SetCooldown(ends - dur, dur)
        else
            if fr.swipe.Clear then fr.swipe:Clear() end
            fr.swipe:Hide()
        end
    end
    local function SetTimer(ends, dur)
        if not fr then return end
        local d = db()
        local left = ends and (ends - GetTime())
        Sweep(left and left > 0 and ends or nil, dur)
        if not left or left <= 0 then fr.time:Hide(); Pulse(false) return end
        local t
        if left >= 3600 then t = math.floor(left / 3600 + 0.5) .. "h"
        elseif left >= 60 then t = math.floor(left / 60 + 0.5) .. "m"
        elseif left < 5 then t = ("%.1f"):format(left)
        else t = tostring(math.ceil(left)) end
        fr.time:ClearAllPoints()
        if fr.iconBox:IsShown() then fr.time:SetPoint("CENTER", fr.iconBox, "CENTER", 1, 0)
        elseif d.shieldVertical == true then fr.time:SetPoint("BOTTOM", fr, "TOP", 0, 5)
        else fr.time:SetPoint("LEFT", fr, "RIGHT", 7, 0) end
        fr.time:SetText(t)
        if left <= 5 then fr.time:SetTextColor(1, 0.3, 0.2) else fr.time:SetTextColor(1, 1, 1) end
        fr.time:SetShown(d.shieldTimer ~= false)
        Pulse(left <= 5 and d.shieldPulse ~= false)
    end
    ns.ShieldSetTimer = SetTimer
    local function Icon(name)
        if not name then return nil end
        local f = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
        local ok, t = pcall(f, name)
        return ok and Plain(t) or nil
    end
    -- When you can cast it again, once it's gone: the shield's own spell (yours – a priest's shield on a mage has
    -- none). Read from the game when it lets you; in a fight Forever may hide the numbers – then the game still draws
    -- its own timer on the icon, and WatchX keeps the bar for the spell's usual cooldown (learnt when seen, else these).
    local CD = { ["Ice Barrier"] = 30, ["Fire Ward"] = 30, ["Frost Ward"] = 30, ["Shadow Ward"] = 30 }
    local cool = {}         -- spell name -> { ready = GetTime() it's ready, len = its cooldown, guess = numbers hidden }
    local cdName            -- the spell to count down for (the last shield of yours)
    local seenNames = {}    -- the shields up last time (one that's new: cast now)
    local function SpellRef(name)
        local f = C_Spell and C_Spell.GetSpellInfo
        if f then
            local ok, i = pcall(f, name)
            local id = ok and type(i) == "table" and Plain(i.spellID)
            if type(id) == "number" then return id end
        end
        return name
    end
    -- its cooldown now: ready-at (GetTime) and its length · false: ready · "hidden": on one (or the global
    -- cooldown), the numbers hidden · nil: not your spell / can't ask
    local function ReadCd(name)
        local f = C_Spell and C_Spell.GetSpellCooldown
        if not (f and name) then return nil end
        local ok, c = pcall(f, SpellRef(name))
        if not ok or type(c) ~= "table" then return nil end
        local st, du = Plain(c.startTime), Plain(c.duration)
        if type(st) == "number" and type(du) == "number" then
            if st > 0 and du > 1.5 then return st + du, du end   -- (1.5 s or less: just the global cooldown)
            return false
        end
        if Plain(c.isActive) == false then return false end
        return "hidden"
    end
    local function Track(name, fresh)
        local r, len = ReadCd(name)
        local now = GetTime()
        if r == nil then return nil, false end
        if type(r) == "number" then
            local d = db()
            d.shieldCd = type(d.shieldCd) == "table" and d.shieldCd or {}
            d.shieldCd[name] = len   -- (its length, talents and all: for a fight that hides it)
            cool[name] = { ready = r, len = len }
        elseif r == false then
            cool[name] = nil
        elseif fresh and not (cool[name] and cool[name].ready > now) then   -- hidden, and just cast
            local L = type(db().shieldCd) == "table" and tonumber(db().shieldCd[name]) or CD[name]
            if L then cool[name] = { ready = now + L, len = L, guess = true } end
        end
        if cool[name] and cool[name].ready <= now then cool[name] = nil end
        return cool[name], true
    end
    -- the shields on the bar now: which of them is yours (counted down once it's gone)
    local function PickCd(names)
        local here, pick = {}, nil
        for _, n in ipairs(names) do
            here[n] = true
            local _, mine = Track(n, not seenNames[n])
            if mine and not pick then pick = n end
        end
        seenNames = here
        if pick then cdName = pick end
        return pick
    end
    -- cast just now? Its cooldown, read when the game lets you: started this moment; hidden: on, and still on once the
    -- global cooldown's over (only when the game says on/off plainly – a hidden "on" could be anything). Two of them
    -- starting together (Fire Ward and Frost Ward share theirs – seen in game: a Frost Ward line for a Fire Ward) can't
    -- say which was cast: then none is taken, the game's news has to tell.
    local cdWas = {}
    local function CastState(name, now)
        local f = C_Spell and C_Spell.GetSpellCooldown
        if not f then return nil end
        local ok, c = pcall(f, SpellRef(name))
        if not ok or type(c) ~= "table" then return nil end   -- (not your spell)
        local st, du = Plain(c.startTime), Plain(c.duration)
        if type(st) == "number" and type(du) == "number" then
            if st > 0 and du > 1.5 then
                local new = now - st < 1.5 and cdWas[name] ~= st
                cdWas[name] = st
                if new then return "started", st end
            else
                cdWas[name] = nil
            end
            return nil
        end
        local on = Plain(c.isActive)
        if on == true then
            -- (on since before, but longer ago than its cooldown lasts: that one's over, unseen – this is new)
            local L = type(db().shieldCd) == "table" and tonumber(db().shieldCd[name]) or CD[name] or 30
            if not cdWas[name] or now - cdWas[name] > L then
                cdWas[name] = now
                return "maybe", now
            end
        elseif on == false then
            cdWas[name] = nil
        end
        return nil
    end
    local function StillOn(name)
        local f = C_Spell and C_Spell.GetSpellCooldown
        local ok, c = pcall(f, SpellRef(name))
        return ok and type(c) == "table" and Plain(c.isActive) == true
    end
    local function SeenCasts()
        local now = GetTime()
        local started, maybe = {}, {}
        for name in pairs(CD) do
            local kind, at = CastState(name, now)
            if kind == "started" then started[#started + 1] = { name, at }
            elseif kind == "maybe" then maybe[#maybe + 1] = name end
        end
        if #started == 1 then castAt[started[1][1]] = started[1][2] end
        if #maybe > 0 and #started == 0 then
            C_Timer.After(1.7, function()
                local still = {}
                for _, name in ipairs(maybe) do
                    if cdWas[name] == now then
                        if StillOn(name) then still[#still + 1] = name else cdWas[name] = nil end   -- (just the global one)
                    end
                end
                if #still == 1 then
                    castAt[still[1]] = now
                    if ns.UpdateShield then ns.Safe("shield", ns.UpdateShield) end
                end
            end)
        end
    end
    -- the icon's swipe and numbers (the game counts it down)
    local function ShowCd(name)
        if not (fr and fr.cd) then return end
        local c = name and cool[name]
        if not c then
            if fr.cdKey then fr.cdKey = nil; if fr.cd.Clear then fr.cd:Clear() else fr.cd:SetCooldown(0, 0) end end
            fr.cd:Hide()
            return
        end
        fr.cd:Show()
        local get = C_Spell and C_Spell.GetSpellCooldownDuration
        if c.guess and get and fr.cd.SetCooldownFromDurationObject then   -- (numbers hidden: the game's own timer)
            if fr.cdKey == "game:" .. name then return end
            local ok, o = pcall(get, SpellRef(name), true)
            if ok and o and pcall(fr.cd.SetCooldownFromDurationObject, fr.cd, o, true) then fr.cdKey = "game:" .. name return end
        end
        local key = name .. ":" .. (c.ready - c.len)
        if fr.cdKey ~= key then fr.cdKey = key; fr.cd:SetCooldown(c.ready - c.len, c.len) end
    end
    local function Stop()
        if ticker then ticker:Cancel(); ticker = nil end
        ShowCd(nil)
        SetTimer(nil)
        if fr and not moving then fr:Hide() end
    end
    local demo
    local preview, Example   -- (the settings page open, and its example: known here, made below)
    local function Update()
        if moving or demo then return end
        if not On() then Stop() return end
        local list, all, allTop, readable = ns.ShieldRead()
        if preview and not (list and #list > 0) then Example() return end   -- (the settings page is open)
        local total = GameTotal()
        if list and #list > 0 then
            local mains, extras = {}, {}
            local color, iconName, guess
            for _, s in ipairs(list) do
                if s.school then
                    extras[#extras + 1] = Hex(s.color) .. "+" .. Short(s.amount) .. (s.guess and "?" or "") .. " " .. s.school .. "|r"
                else
                    mains[#mains + 1] = s.name
                    color, iconName = color or s.color, iconName or s.name
                    guess = guess or s.guess
                end
            end
            local extra = #extras > 0 and table.concat(extras, "  ") or nil
            -- the wards not on the bar itself: the thin lines under it
            local wards = {}
            for n in pairs(wardSeen) do wardSeen[n] = nil end
            for _, s in ipairs(list) do
                if s.school then schoolBy[s.name] = s.school; wardSeen[s.name] = { amount = s.amount, top = s.top } end
            end
            for _, s in ipairs(list) do
                if s.school and not (#mains == 0 and s == list[1]) then
                    wards[#wards + 1] = { amount = s.amount, top = s.top, color = s.color, school = s.school, guess = s.guess }
                end
            end
            -- when they run out: remembered for a fight; the bar shows the soonest of the ones on it
            local names, soon, soonDur = {}, nil, nil
            for _, s in ipairs(list) do
                names[s.name] = true
                endsBy[s.name] = s.ends or endsBy[s.name]
                durBy[s.name] = s.dur or durBy[s.name]
                local onBar = (#mains > 0 and not s.school) or (#mains == 0 and s == list[1])
                if onBar and endsBy[s.name] and endsBy[s.name] < (soon or math.huge) then
                    soon, soonDur = endsBy[s.name], durBy[s.name] or DUR[s.name]
                end
            end
            if readable then for n in pairs(endsBy) do if not names[n] then endsBy[n] = nil end end end
            if not InCombatLockdown() then for n in pairs(castAt) do if not names[n] then castAt[n] = nil end end end
            PickCd(#mains > 0 and mains or { list[1].name })
            ShowCd(nil)   -- (up: its time left on the icon, as before)
            if #mains == 1 then topBy[mains[1]] = allTop end
            if #mains > 0 then
                last = { names = table.concat(mains, " + "), top = allTop, color = color, icon = Icon(iconName), mainTop = allTop }
                Paint(last.names, all, allTop, color, last.icon, extra, guess, wards)
            else   -- only one-kind shields (a Fire Ward): that one on the bar
                local s = list[1]
                last = nil
                Paint(s.name .. " (" .. s.school .. ")", s.amount, s.top, s.color, Icon(s.name),
                    #extras > 1 and table.concat(extras, "  ", 2) or nil, s.guess, wards)
            end
            SetTimer(soon, soonDur)
        -- (in a fight the game may hand over your buffs with the shields just left out – not hidden, missing: so in a
        -- fight its word and its news are asked too, even when what it gave looked readable)
        elseif (not readable or InCombatLockdown()) and (function()
                    local up = ShieldsUp()
                    if total ~= nil and (Secret(total) or (tonumber(total) or 0) > 0) then
                        if up == nil or #up > 0 then return true end
                        return not Secret(total) and #LeftWards() > 0
                    end
                    return total == nil and up ~= nil and #up > 0   -- (no total from the game: the shield's news is enough)
                end)() then
            -- the buffs can't be read (a fight), but a shield is up: the game's total, its name(s)
            local up, upEnds, idOf = ShieldsUp()
            if up and #up == 0 and not Secret(total) and (tonumber(total) or 0) > 0 then up, upEnds = LeftWards() end
            local l = last or { names = "Shield", top = tonumber(Plain(total)) or 1, color = { 1, 0.82, 0 } }
            -- as out of a fight: the shields for all damage on the bar (its time on the icon), the wards as lines under
            -- it – what's in each is hidden now, so the line shows what it held when last seen (full, cast now), and
            -- the bar the game's total for them all
            local mains, wl = {}, {}
            for _, n in ipairs(up or {}) do
                local sc = schoolBy[n] or WARD_SCHOOL[n]
                if sc then wl[#wl + 1] = { name = n, school = sc } else mains[#mains + 1] = n end
            end
            local onBar = mains
            if #mains == 0 and wl[1] then onBar = { wl[1].name }; table.remove(wl, 1) end
            -- when they run out: what the game still says, else what was seen before the fight, else cast now
            local soon, soonDur
            if up and #up > 0 then
                local now, here, bar = GetTime(), {}, {}
                for _, n in ipairs(onBar) do bar[n] = true end
                for _, n in ipairs(up) do
                    here[n] = true
                    local e = upEnds and upEnds[n]
                    if not e and not (endsBy[n] and endsBy[n] > now) and DUR[n] then e = now + DUR[n] end
                    endsBy[n] = e or endsBy[n]
                    if bar[n] and endsBy[n] and endsBy[n] < (soon or math.huge) then soon, soonDur = endsBy[n], durBy[n] or DUR[n] end
                end
                -- (not answered for now: gone – except a ward, which the game may just not answer for: it ends with its
                -- time, so it's there for the fallback when the shield breaks and the total says something still holds)
                for n in pairs(endsBy) do
                    if not here[n] and not (schoolBy[n] or WARD_SCHOOL[n]) then endsBy[n] = nil end
                end
            end
            -- what's in each: the game's own amounts when it gives them (exact, even hidden ones – it shows them);
            -- else, with its total readable, the wards at what they held when last seen and the rest the shield's;
            -- else only the total
            local live, split = {}, #wl > 0
            for _, n in ipairs(onBar) do live[n] = LiveAmount(idOf and idOf[n]) end
            for _, w in ipairs(wl) do live[w.name] = LiveAmount(idOf and idOf[w.name]); split = split and live[w.name] ~= nil end
            local mainAmt
            if split then
                if #onBar == 1 then mainAmt = live[onBar[1]]
                else   -- (more than one on the bar: added up, if the numbers can be read)
                    local sum = 0
                    for _, n in ipairs(onBar) do local v = live[n]; if type(Plain(v)) == "number" then sum = sum + v else sum = nil break end end
                    mainAmt = sum
                end
                split = mainAmt ~= nil
            end
            -- (a ward: what it held when last seen, else – cast in the fight – what the spell says it holds when new)
            local was = {}
            for _, w in ipairs(wl) do
                local seen = wardSeen[w.name]
                was[w.name] = seen and seen.amount or FromText(Desc(idOf and idOf[w.name]))
            end
            local est = not split and #wl > 0 and type(Plain(total)) == "number"
            for _, w in ipairs(wl) do est = est and was[w.name] ~= nil end
            local wards, wardSum = {}, 0
            for _, w in ipairs(wl) do
                local seen = wardSeen[w.name]
                local amt = split and live[w.name] or was[w.name] or 1
                if est then amt = math.min(amt, math.max(0, total - wardSum)); wardSum = wardSum + amt end
                wards[#wards + 1] = { amount = amt, top = seen and seen.top or was[w.name] or (type(Plain(amt)) == "number" and amt) or 1,
                    color = SCHOOL[w.school], school = w.school, quiet = not (split or est),   -- (quiet: the total has it)
                    known = split or was[w.name] ~= nil, name = w.name }
            end
            if est then mainAmt = math.max(0, total - wardSum) end
            -- the total hidden (a fight): the wards' part taken off it, if the game lets a hidden number be worked with –
            -- then "448 +175" as out of a fight; else the total, with the wards' part shown in it ("623 incl. 175")
            if mainAmt == nil and #wards > 0 and Secret(total) then
                local sum = 0
                for _, wd in ipairs(wards) do
                    if wd.known and type(Plain(wd.amount)) == "number" then sum = sum + wd.amount else sum = nil break end
                end
                if sum then
                    local ok, m = pcall(function() return total - sum end)
                    if ok and m ~= nil then
                        mainAmt = m
                        for _, wd in ipairs(wards) do wd.quiet = false end
                    end
                end
            end
            if #onBar > 0 then
                local sc = #mains == 0 and (schoolBy[onBar[1]] or WARD_SCHOOL[onBar[1]])
                l.names = table.concat(onBar, " + ") .. (sc and (" (" .. sc .. ")") or "")
                l.color = (sc and SCHOOL[sc]) or COLORS[onBar[1]] or l.color
                l.icon = Icon(onBar[1]) or l.icon
            end
            if total ~= nil and not Secret(total) then l.top = math.max(l.top or 1, total) end
            last = l
            PickCd(onBar)
            ShowCd(nil)
            if mainAmt ~= nil then   -- the shield's own on the bar, the wards beside it: "448 +175", as out of a fight
                local top = l.mainTop or (type(Plain(mainAmt)) == "number" and mainAmt) or 1
                if type(Plain(mainAmt)) == "number" then top = math.max(top, mainAmt) end
                l.mainTop = top
                Paint(l.names, mainAmt, top, l.color, l.icon, nil, false, wards)
            else   -- only the total: the wards are in it – what they hold shown in it ("623 incl. 175"), else named ("Ice Barrier + Fire Ward")
                local names = l.names
                if db().shieldWards ~= false then for _, wd in ipairs(wards) do if not wd.known then names = names .. " + " .. wd.name end end end
                Paint(names, total or l.top, l.top, l.color, l.icon, nil, total == nil, wards)
            end
            SetTimer(soon, soonDur)
        else
            last = nil
            seenNames = {}
            for n in pairs(castAt) do castAt[n] = nil end   -- (nothing holds: none of them is up)
            for n in pairs(wardSeen) do wardSeen[n] = nil end
            for n in pairs(endsBy) do endsBy[n] = nil end
            for n in pairs(durBy) do durBy[n] = nil end
            SetTimer(nil)
            -- it broke or ran out, its spell not ready yet: the bar stays, empty, the icon counting down till you can
            -- cast it again
            local stay = cdName and db().shieldCdStay ~= false and Track(cdName, false)
            -- a fight with the game's total hidden: it may hold a shield cast again just now – the game's word of it
            -- doesn't always come, and its cooldown may not tell (seen in game: an empty bar after Ice Barrier again).
            -- So the game's own total on the bar: it draws what's really there (empty when nothing is)
            local fight = InCombatLockdown()
            if not (fight and Secret(total)) then holdSecret = false end
            if cdName and fight and Secret(total) and (stay or holdSecret) then
                holdSecret = true   -- (for the rest of the fight: the cooldown WatchX counts may be over, a new one up)
                local top = topBy[cdName] or FromText(Desc(SpellRef(cdName))) or 1000
                Paint(cdName, total, top, COLORS[cdName] or { 1, 0.82, 0 }, Icon(cdName), nil, nil, nil, false)
                ShowCd(stay and cdName or nil)
            elseif stay then
                Paint(cdName, 0, 1, COLORS[cdName] or { 1, 0.82, 0 }, Icon(cdName), nil, nil, nil, true)
                ShowCd(cdName)
            else
                ShowCd(nil)
                if ticker then ticker:Cancel(); ticker = nil end
                if db().shieldAlways == true then   -- no shield, but always shown: an empty bar
                    Paint("No shield", 0, 1, { 1, 0.82, 0 }, nil, nil)
                elseif fr and not moving then
                    fr:Hide()
                end
                return
            end
        end
        if not ticker and C_Timer and C_Timer.NewTicker then   -- (4 a second while a shield is up: it drains as you're hit)
            ticker = C_Timer.NewTicker(0.25, function() ns.Safe("shield", Update) end)
        end
    end
    ns.UpdateShield = Update
    function Example()
        Paint("Ice Barrier", 448, 818, COLORS["Ice Barrier"], Icon("Ice Barrier"), Hex(SCHOOL.Fire) .. "+523 Fire|r", nil,
            { { amount = 523, top = 523, color = SCHOOL.Fire, school = "Fire" } })
        SetTimer(GetTime() + 41, 60)
    end
    function ns.ShieldPreview(on)
        preview = on and true or nil
        if not fr then Build() end
        if on then
            if On() then Example() else fr:Hide() end
        elseif not moving then
            fr.lastPaint = nil
            fr:Hide()
            Update()
        end
    end
    function ns.OpenShieldSettings() ns.OpenWindow("shield") end
    function ns.BuildShieldSettings()
        local page = CreateFrame("Frame", "WatchXShieldOptions", UIParent)
        page:Hide()
        local L, CTRL = 20, 220
        local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
        title:SetText("Shield")
        local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText("how much your shields still soak up  ·  the bar shows here while this page is open")
        local y, refresh = -50, {}
        local function changed()
            ns.ShieldLook()
            if preview then if On() then Example() elseif fr then fr:Hide() end else Repaint() end
            for _, fn in ipairs(refresh) do fn() end
        end
        local function heading(text)
            y = y - 8
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
            h:SetText(text)
            h:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
            y = y - 22
        end
        local function check(label, hint, key, default)
            local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
            local function get() if default then return db()[key] ~= false end return db()[key] == true end
            cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; changed() end)
            refresh[#refresh + 1] = function() cb:SetChecked(get()) end
            y = y - rowH
        end
        local function stepper(label, hint, key, default, step, lo, hi, fmt)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText(label)
            local val = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            local function get() return tonumber(db()[key]) or default end
            local function go(dv)
                db()[key] = math.floor(math.max(lo, math.min(hi, get() + dv)) * 100 + 0.5) / 100
                changed()
            end
            local minus = FlatButton(page, "-", 24, 20, function() go(-step) end)
            minus:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            val:SetPoint("LEFT", minus, "RIGHT", 2, 0)
            val:SetWidth(48)
            local plus = FlatButton(page, "+", 24, 20, function() go(step) end)
            plus:SetPoint("LEFT", val, "RIGHT", 2, 0)
            if hint then
                local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                h:SetPoint("LEFT", plus, "RIGHT", 10, 0)
                h:SetText(hint)
            end
            refresh[#refresh + 1] = function() val:SetText(fmt(get())) end
            y = y - 27
        end
        local function int(v) return tostring(math.floor(v)) end

        heading("SHOW")
        check("Shield bar", "how much your shields still soak up", "shieldBar", true)
        check("Show it with no shield", "an empty bar while you have none – off: only when a shield is up", "shieldAlways", false)
        check("Names on the bar", "Power Word: Shield + Ice Barrier", "shieldNames", true)
        check("The amount", "how much is left", "shieldAmount", true)
        check("Icon", "the shield's icon beside the bar", "shieldIcon", true)
        check("Time left", "how long the shield lasts, on its icon – the seconds and a dark sweep", "shieldTimer", true)
        check("Then when you can cast it again", "it broke or ran out: the bar stays, empty, the icon counting down its cooldown",
            "shieldCdStay", true)
        check("Pulse when it runs out", "the bar pulses in its last 5 seconds", "shieldPulse", true)
        check("Wards with it", "the ones for one kind of damage only – a Fire Ward, a potion", "shieldWards", true)
        do   -- as lines, or as text
            local NAMES = { inside = "In the bar", lines = "Lines", text = "Text" }
            local NEXT = { inside = "lines", lines = "text", text = "inside" }
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Wards as")
            local b = FlatButton(page, "", 98, 20)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            b:SetScript("OnClick", function() db().shieldWardStyle = NEXT[WardStyle()]; changed() end)
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", b, "RIGHT", 10, 0)
            h:SetText("click: in the bar in its colour (448 +523) · a line under it · or \"+523 Fire\" under it")
            refresh[#refresh + 1] = function() SetButtonText(b, NAMES[WardStyle()] .. "  |cff999999»|r") end
            y = y - 27
        end
        heading("LOOK")
        do
            local NAMES = { gold = "Gold", thin = "Thin", none = "None" }
            local NEXT = { gold = "thin", thin = "none", none = "gold" }
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Frame")
            local b = FlatButton(page, "", 98, 20)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            b:SetScript("OnClick", function() db().shieldFrame = NEXT[FrameStyle()]; changed() end)
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", b, "RIGHT", 10, 0)
            h:SetText("click: gold (like WatchX's others) · thin · none")
            refresh[#refresh + 1] = function() SetButtonText(b, NAMES[FrameStyle()] .. "  |cff999999»|r") end
            y = y - 27
        end
        stepper("Background", "0%: just the bar", "shieldBg", 0.85, 0.1, 0, 1, function(v) return Pct(v) end)
        stepper("Width", "normal 180", "shieldWidth", 180, 20, 80, 400, int)
        stepper("Height", "normal 18", "shieldHeight", 18, 2, 8, 40, int)
        stepper("Size", "or the wheel over it, unlocked", "shieldScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
        check("Upright", "a standing bar (the width is its height), the amount under it", "shieldVertical", false)
        stepper("Segments", "0: one smooth bar", "shieldSegments", 0, 5, 0, 40, int)
        stepper("Opacity", "how see-through the whole thing is", "shieldAlpha", 1, 0.1, 0.1, 1, function(v) return Pct(v) end)
        do   -- the bar's look
            local NAMES = { matte = "Matte", shiny = "Shiny", flat = "Flat" }
            local NEXT = { matte = "shiny", shiny = "flat", flat = "matte" }
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Bar")
            local b = FlatButton(page, "", 98, 20)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            b:SetScript("OnClick", function() db().shieldTexture = NEXT[BarLook()]; changed() end)
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", b, "RIGHT", 10, 0)
            h:SetText("click: soft shade · the game's shiny bar · one flat colour")
            refresh[#refresh + 1] = function() SetButtonText(b, NAMES[BarLook()] .. "  |cff999999»|r") end
            y = y - 27
        end
        check("One colour", "off: each shield its own (Power Word: Shield white-gold, Ice Barrier blue, Mana Shield purple)",
            "shieldOwnColor", false)
        do
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Its colour")
            local b = CreateFrame("Button", nil, page)
            b:SetSize(44, 18)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            local edge = b:CreateTexture(nil, "BACKGROUND")
            edge:SetAllPoints()
            edge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.9)
            local fill = b:CreateTexture(nil, "ARTWORK")
            fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.2)
            b:SetScript("OnClick", function()
                ns.PickColor(OwnColor(), function(r, g, bl)
                    db().shieldColor = { r, g, bl }
                    db().shieldOwnColor = true
                    changed()
                end)
            end)
            b:SetScript("OnEnter", function(self) Tip(self, "Its colour", "Click: pick it (with One colour on)") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
            refresh[#refresh + 1] = function() local c = OwnColor(); fill:SetColorTexture(c[1], c[2], c[3], 1) end
            y = y - 30
        end
        y = y - 6
        local test = Button(page, "Test", 80, 22, function() ns.ShieldDemo() end)
        test:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        local why = Button(page, "What the game says", 150, 22, function() ns.ShieldWhy() end)
        why:SetPoint("LEFT", test, "RIGHT", 8, 0)
        local back = Button(page, "Put it back", 100, 22, function()
            db().shieldPoint = nil
            if fr then LoadPoint(fr, "shieldPoint", { "CENTER", "CENTER", 0, -170 }) end
        end)
        back:SetPoint("LEFT", why, "RIGHT", 8, 0)
        y = y - 40
        local help = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        help:SetWidth(600)
        help:SetJustifyH("LEFT")
        help:SetSpacing(4)
        help:SetText(table.concat({
            "|cffffd100HOW IT KNOWS|r",
            "Any buff of yours whose text says \"Absorbs 1200 damage\" is a shield: Power Word: Shield, Ice Barrier, "
                .. "Mana Shield, a voidwalker's Sacrifice, Fire / Frost / Shadow Ward, protection potions. The amount "
                .. "counts down on the buff as you're hit. In a fight Forever hides your buffs: then the game's own total "
                .. "is shown, with the last names.",
            "|cff808080/wx shield – a test  ·  /wx shield why – what the game says  ·  Unlock bars (top) to move it|r",
        }, "\n"))
        page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.ShieldPreview(true) end)
        page:SetScript("OnHide", function() ns.ShieldPreview(false) end)
        page.contentH = -y + (help:GetStringHeight() or 100) + 40
        ns.AddTab("shield", page, true)
    end
    function ns.ShieldMove(on)
        if on then
            if not On() then return end
            if not fr then Build() end
            Example()
            fr:EnableMouse(true)
            fr:EnableMouseWheel(true)
            label = label or MakeLabel("WatchXShieldLabel")
            label:Set(fr, Title())
        elseif fr then
            if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
            fr:EnableMouse(false)
            fr:EnableMouseWheel(false)
            if label then label:Hide() end
            fr:Hide()
            Update()
        end
    end
    -- /wx shield: a shield taking hits (8 s)
    function ns.ShieldDemo()
        if moving then return end
        if not fr then Build() end
        demo = true
        local amount, top = 942, 942
        local ends = GetTime() + 8.5
        local function Step()
            if amount <= 0 or not demo then
                demo = nil
                SetTimer(nil)
                if fr then fr:Hide() end
                Update()
                return
            end
            local ward = math.max(0, 523 - math.floor((942 - amount) / 2))
            Paint("Power Word: Shield + Ice Barrier", amount, top, COLORS["Power Word: Shield"], Icon("Power Word: Shield"),
                Hex(SCHOOL.Fire) .. "+" .. ward .. " Fire|r", nil, { { amount = ward, top = 523, color = SCHOOL.Fire, school = "Fire" } })
            SetTimer(ends, 30)
            amount = amount - 118
            C_Timer.After(1, function() ns.Safe("shield", Step) end)
        end
        Step()
    end
    -- /wx shield why: what the game says
    function ns.ShieldWhy()
        local P = ns.Print or print
        local function show(v) return v == nil and "nil" or Secret(v) and "hidden" or tostring(v) end
        P("Shield: " .. (On() and "on" or "|cffff6060off|r (Settings > WatchX)") .. " · the game's total: "
            .. (type(UnitGetTotalAbsorbs) == "function" and show(GameTotal()) or "not in this client"))
        local A = C_UnitAuras
        local n = 0
        for i = 1, 40 do
            local ok, a = pcall(A.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok or type(a) ~= "table" then break end
            local id = Plain(a.spellId)
            local p = type(a.points) == "table" and a.points[1]
            local tn = FromText(TipText(a, i))
            local dn = FromText(Desc(id))
            if known[id] or tn or dn then
                n = n + 1
                P(("  %s: buff value %s · its text says %s · the spell says %s"):format(show(a.name), show(p), show(tn), show(dn)))
                TipText(a, i, function(wayName, t)
                    P(("    %s: %s"):format(wayName, t and ('"' .. t:gsub("\n", " / "):sub(1, 90) .. '"') or "nothing"))
                end)
            end
        end
        if n == 0 then P("  No shield on you that WatchX can read.") end
        local asked = {}
        for _, name in ipairs({ cdName or "Ice Barrier", "Fire Ward", "Frost Ward", "Shadow Ward", "Power Word: Shield" }) do
            if not asked[name] then
                asked[name] = true
                local r, len = ReadCd(name)
                if r ~= nil then
                    P(("  %s – when you can cast it again: %s"):format(name,
                        type(r) == "number" and ("in %.0f s (its cooldown %.0f s)"):format(r - GetTime(), len)
                            or r == false and "now" or "the game hides it (a fight) – its own timer on the icon"))
                end
            end
        end
        -- (in a fight: what the game says of each shield up, asked by its spell)
        local up, _, idOf = ShieldsUp()
        if up and #up > 0 then
            P("  Up now, asked one by one (a fight hides the list above):")
            for _, name in ipairs(up) do
                local v = LiveAmount(idOf[name])
                P(("    %s: %s"):format(name, v == nil and "the game won't say what's in it"
                    or Secret(v) and "hidden – the game can still show it" or tostring(v)))
            end
        end
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UNIT_ABSORB_AMOUNT_CHANGED", "SPELL_UPDATE_COOLDOWN" }) do pcall(ev.RegisterEvent, ev, e) end
    if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") else pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
    if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player") else pcall(ev.RegisterEvent, ev, "UNIT_SPELLCAST_SUCCEEDED") end
    -- your own cast of a shield or ward: up now, holding all it can – in a fight the game says nothing else of it (the
    -- buff hidden, the spell hidden; Fire and Frost Ward share a cooldown, so that can't tell which). The cast's GUID
    -- has the spell in it.
    local function OwnCast(guid, id)
        id = Plain(id)
        if type(id) ~= "number" then
            local g = Plain(guid)
            id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
        end
        if not id then return false end
        local n = SpellName(id)
        if not (n and (DUR[n] or WARD_SCHOOL[n] or (ns.IsShieldAura and ns.IsShieldAura(id, n)))) then return false end
        castAt[n], castId[n] = GetTime(), id
        if WARD_SCHOOL[n] then
            schoolBy[n] = schoolBy[n] or WARD_SCHOOL[n]
            local full = FromText(Desc(id))
            if full then wardSeen[n] = { amount = full, top = full } end   -- (new: all it holds, not what the last one had left)
        end
        return true
    end
    ev:SetScript("OnEvent", function(_, e, unit, info, a3)
        if e == "UNIT_SPELLCAST_SUCCEEDED" then
            if unit ~= "player" then return end
            local ok, mine = pcall(OwnCast, info, a3)
            if not (ok and mine) then return end
        end
        if (e == "UNIT_AURA" or e == "UNIT_ABSORB_AMOUNT_CHANGED") and unit ~= "player" then return end
        if e == "SPELL_UPDATE_COOLDOWN" then   -- (a cast: one of your shields cast now? its cooldown read again)
            ns.Safe("shield", SeenCasts)
            if not cdName and not next(castAt) then return end
            if fr then fr.cdKey = nil end
        end
        if e == "UNIT_AURA" and info and ns.AuraNews then ns.Safe("aura news", ns.AuraNews, unit, info) end
        ns.Safe("shield", Update)
    end)
end)() end

-- Low health: a quiet icon that pulses – amber under 20 %, red and quicker under 10 % (both can be set). When the
-- game hides your health (a fight), it still works: the game runs your % through a curve that sets how visible each
-- icon is, and draws the % itself. The pulse is the game's own animation – no Lua every frame. Moves with Unlock bars.
do (function()
    local fr, label, curves, curveKey
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local function On() return db() and db().lowHp ~= false end
    local function Levels()
        local d = db()
        local warn = math.max(5, math.min(60, tonumber(d.lowHpWarn) or 20))
        local danger = math.max(1, math.min(warn - 1, tonumber(d.lowHpDanger) or 10))
        return warn / 100, danger / 100
    end
    -- the curves: % (0–1) -> how visible – the amber one between the two levels, the red one under the lower
    local function Curves()
        local warn, danger = Levels()
        local key = warn .. ":" .. danger
        if curveKey == key then return curves end
        curveKey, curves = key, nil
        if not (C_CurveUtil and C_CurveUtil.CreateCurve) then return nil end
        local ok, c1, c2, c3 = pcall(function()
            local function Make(points)
                local c = C_CurveUtil.CreateCurve()
                if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then c:SetType(Enum.LuaCurveType.Step) end
                for _, p in ipairs(points) do c:AddPoint(p[1], p[2]) end
                return c
            end
            return Make({ { 0, 0 }, { 0.0001, 0 }, { danger + 0.0001, 1 }, { warn + 0.0001, 0 }, { 1, 0 } }),
                Make({ { 0, 0 }, { 0.0001, 1 }, { danger + 0.0001, 0 }, { 1, 0 } }),
                Make({ { 0, 0 }, { 0.0001, 1 }, { warn + 0.0001, 0 }, { 1, 0 } })   -- (the % under it: either level)
        end)
        if ok then curves = { c1, c2, c3 } end
        return curves
    end
    -- your % as 0–100, worked out by the game when it hides your health (its own scale, else a straight curve)
    local pctCurve
    local function PctCurve()
        if CurveConstants and CurveConstants.ScaleTo100 then return CurveConstants.ScaleTo100 end
        if pctCurve ~= nil then return pctCurve or nil end
        pctCurve = false
        if C_CurveUtil and C_CurveUtil.CreateCurve then
            local ok, c = pcall(function()
                local c = C_CurveUtil.CreateCurve()
                if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Linear then c:SetType(Enum.LuaCurveType.Linear) end
                c:AddPoint(0, 0); c:AddPoint(1, 100)
                return c
            end)
            if ok and c then pctCurve = c end
        end
        return pctCurve or nil
    end
    local function Title() return "|cffffd100Low health|r · drag to move · wheel: size (" .. Pct(fr:GetScale()) .. ")" end
    local function Layer(r, g, b, speed, grow)
        local f = CreateFrame("Frame", nil, fr)
        f:SetAllPoints()
        -- f's alpha says if this level shows; the pulse plays on the inside (body), so the two don't fight
        local body = CreateFrame("Frame", nil, f)
        body:SetAllPoints()
        -- a wide soft halo behind, a tighter glow on the icon, a thick coloured edge
        f.halo = body:CreateTexture(nil, "BACKGROUND", nil, -1)
        f.halo:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        f.halo:SetBlendMode("ADD")
        f.halo:SetVertexColor(r, g, b, 0.55)
        f.halo:SetPoint("CENTER")
        f.halo:SetSize(150, 150)
        f.glow = body:CreateTexture(nil, "BACKGROUND")
        f.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        f.glow:SetBlendMode("ADD")
        f.glow:SetVertexColor(r, g, b, 1)
        f.glow:SetPoint("CENTER")
        f.glow:SetSize(108, 108)
        f.icon = body:CreateTexture(nil, "ARTWORK")
        f.icon:SetTexture("Interface\\Icons\\Spell_Holy_SealOfSacrifice")
        f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.icon:SetAllPoints()
        f.icon:SetVertexColor(1, 0.55 + g * 0.4, 0.5 + b * 0.3)
        f.edge = CreateFrame("Frame", nil, body)
        f.edge:SetPoint("TOPLEFT", -4, 4); f.edge:SetPoint("BOTTOMRIGHT", 4, -4)
        if Backdrop(f.edge, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 }) then
            f.edge:SetBackdropBorderColor(r, g, b, 1)
        end
        -- the pulse: fades a little and breathes (grows) – the game's own animation
        local ag = body:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(grow and 0.45 or 0.6)
        a:SetDuration(speed)
        a:SetSmoothing("IN_OUT")
        local sc = ag:CreateAnimation("Scale")   -- (a soft breath: a little bigger, slowly – no jump)
        if sc.SetScaleFrom then sc:SetScaleFrom(1, 1); sc:SetScaleTo(grow and 1.1 or 1.06, grow and 1.1 or 1.06)
        elseif sc.SetScale then sc:SetScale(grow and 1.1 or 1.06, grow and 1.1 or 1.06) end
        if sc.SetOrigin then sc:SetOrigin("CENTER", 0, 0) end
        sc:SetDuration(speed)
        sc:SetSmoothing("IN_OUT")
        f.pulse = ag
        return f
    end
    local function Build()
        fr = CreateFrame("Frame", "WatchXLowHP", UIParent)
        fr:SetSize(48, 48)
        fr:SetFrameStrata("HIGH")
        fr:SetClampedToScreen(true)
        fr:SetMovable(true)
        fr:SetScale(ClampScale(db().lowHpScale))
        LoadPoint(fr, "lowHpPoint", { "CENTER", "CENTER", -150, -60 })
        fr.warn = Layer(1, 0.6, 0.1, 1.3)
        fr.danger = Layer(1, 0.12, 0.1, 0.7, true)
        fr.pct = fr:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        fr.pct:SetPoint("TOP", fr, "BOTTOM", 0, -8)
        local font, size = fr.pct:GetFont()
        if font then fr.pct:SetFont(font, math.max(18, size or 18), "THICKOUTLINE") end
        fr:RegisterForDrag("LeftButton")
        ns.MoveHover(fr)
        fr:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        fr:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "lowHpPoint")
        end)
        fr:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "lowHpScale", delta)
            SavePoint(self, "lowHpPoint")
            if label then label:Set(self, Title()) end
        end)
        fr:EnableMouse(false)
        fr:Hide()
    end
    local function Pulse(layer, on)
        if on and not layer.pulse:IsPlaying() then layer.pulse:Play()
        elseif not on and layer.pulse:IsPlaying() then layer.pulse:Stop() end
    end
    -- show a level: "warn", "danger", or nil (hidden); pct is what to write under it (a number or the game's own)
    local function Show(level)
        if not fr then Build() end
        if not level then
            Pulse(fr.warn, false); Pulse(fr.danger, false)
            fr:Hide()
            return
        end
        fr.warn:SetAlpha(level == "warn" and 1 or 0)
        fr.danger:SetAlpha(level == "danger" and 1 or 0)
        Pulse(fr.warn, level == "warn"); Pulse(fr.danger, level == "danger")
        fr:Show()
    end
    local demo
    local function Update()
        if moving or demo then return end
        if not On() then if fr then Show(nil) end return end
        local dead = Plain(UnitIsDeadOrGhost("player"))
        if dead == true then if fr then Show(nil) end return end
        local cur, max = Plain(UnitHealth("player")), Plain(UnitHealthMax("player"))
        local warn, danger = Levels()
        if type(cur) == "number" and type(max) == "number" and max > 0 then
            local p = cur / max
            local level = (p <= danger and "danger") or (p <= warn and "warn") or nil
            Show(level)
            if level and fr then
                fr.pct:SetText(math.floor(p * 100 + 0.5) .. "%")
                fr.pct:SetAlpha(1)
                fr.pct:SetTextColor(1, level == "danger" and 0.25 or 0.75, 0.2)
            end
            return
        end
        -- hidden (a fight): the game sets how visible each icon is from your %, and writes the %
        local c = UnitHealthPercent and Curves()
        if not c then if fr then Show(nil) end return end
        if not fr then Build() end
        local ok = pcall(function()
            local a1 = UnitHealthPercent("player", false, c[1])
            local a2 = UnitHealthPercent("player", false, c[2])
            fr.warn:SetAlpha(a1)
            fr.danger:SetAlpha(a2)
            fr.pct:SetAlpha(1)
            local scale = PctCurve()
            if not (scale and pcall(fr.pct.SetFormattedText, fr.pct, "%.0f%%", UnitHealthPercent("player", false, scale))) then fr.pct:SetText("") end
            fr.pct:SetTextColor(1, 0.5, 0.2)
        end)
        if not ok then Show(nil) return end
        -- the % under it must only show with an icon: it fades with the stronger of the two
        pcall(function() fr.pct:SetAlpha(UnitHealthPercent("player", false, c[3])) end)
        Pulse(fr.warn, true); Pulse(fr.danger, true)
        fr:Show()
    end
    ns.UpdateLowHP = Update
    function ns.LowHPMove(on)
        if on then
            if not On() then return end
            if not fr then Build() end
            Show("danger")
            fr.pct:SetText("9%"); fr.pct:SetAlpha(1); fr.pct:SetTextColor(1, 0.25, 0.2)
            fr:EnableMouse(true)
            fr:EnableMouseWheel(true)
            label = label or MakeLabel("WatchXLowHPLabel")
            label:Set(fr, Title())
        elseif fr then
            if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
            fr:EnableMouse(false)
            fr:EnableMouseWheel(false)
            if label then label:Hide() end
            Show(nil)
            Update()
        end
    end
    -- /wx hp: 4 s amber, then 4 s red
    function ns.LowHPDemo()
        if moving then ns.Print("Lock the bars first (they're unlocked: the low health icon shows as an example to place).") return end
        if not fr then Build() end
        ns.Print("Low health test: 4 s amber, then 4 s red" .. (On() and "" or " |cffff6060(it's switched off in Settings > PvP)|r") .. ".")
        demo = true
        local warn, danger = Levels()
        Show("warn"); fr.pct:SetText(math.floor(warn * 100 - 2) .. "%"); fr.pct:SetAlpha(1); fr.pct:SetTextColor(1, 0.75, 0.2)
        C_Timer.After(4, function()
            if not demo then return end
            Show("danger"); fr.pct:SetText(math.max(1, math.floor(danger * 100 - 2)) .. "%"); fr.pct:SetTextColor(1, 0.25, 0.2)
            C_Timer.After(4, function() demo = nil; Show(nil); ns.Safe("low health", Update) end)
        end)
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "PLAYER_DEAD", "PLAYER_ALIVE", "PLAYER_UNGHOST" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    if ev.RegisterUnitEvent then
        pcall(ev.RegisterUnitEvent, ev, "UNIT_HEALTH", "player"); pcall(ev.RegisterUnitEvent, ev, "UNIT_MAXHEALTH", "player")
    else
        pcall(ev.RegisterEvent, ev, "UNIT_HEALTH"); pcall(ev.RegisterEvent, ev, "UNIT_MAXHEALTH")
    end
    -- in a fight: looked at 5 times a second too (the game's word of your health doesn't always come then – seen in
    -- game: the % stood still); a timer, nothing every frame
    local ticker
    local function Tick(on)
        if on and not ticker and C_Timer and C_Timer.NewTicker then
            ticker = C_Timer.NewTicker(0.2, function() ns.Safe("low health", Update) end)
        elseif not on and ticker then
            ticker:Cancel(); ticker = nil
        end
    end
    ev:SetScript("OnEvent", function(_, e, unit)
        if e == "UNIT_HEALTH" or e == "UNIT_MAXHEALTH" then
            local ok, me = pcall(function() return unit == "player" end)
            if ok and not me then return end
        end
        if e == "PLAYER_REGEN_DISABLED" then Tick(On()) elseif e == "PLAYER_REGEN_ENABLED" then Tick(false) end
        ns.Safe("low health", Update)
    end)
end)() end

-- The game's own right-click menu on a player (their frame, the target, party, raid, a name in chat): "Avoid – don't
-- play with" for a friendly player (who you group with), and KOS for one you can attack.
do (function()
    if not (Menu and Menu.ModifyMenu) then return end
    local function KeyOf(ctx)
        if type(ctx) ~= "table" then return nil end
        local unit = ctx.unit
        if unit and UnitExists(unit) and UnitIsPlayer(unit) then
            local key, full = ns.PlayerKey(unit)
            if key then return key, full, unit end
        end
        local name, server = ctx.name, ctx.server
        if type(name) ~= "string" or name == "" or (issecretvalue and issecretvalue(name)) then return nil end
        if not name:find("-", 1, true) and type(server) == "string" and server ~= "" then name = name .. "-" .. server end
        local key = ns.KeyFromName((name:gsub("%-", " ")))
        return key, (name:gsub("%-", " "))   -- (gsub's count would have come back as the unit)
    end
    local function Add(owner, root, ctx)
        local key, full, unit = KeyOf(ctx)
        if not key or (ns.IsMe and ns.IsMe(key)) then return end
        local r = ns.db and ns.db.enemies[key]
        root:CreateDivider()
        root:CreateTitle("WatchX")
        local avoid = r and r.avoid
        local hostile = unit and UnitCanAttack("player", unit) == true
        -- Avoid: friendly players (who you'd group with) – not an enemy, unless already on it (to take them off)
        local enemy = hostile or (not unit and r and ns.IsEnemyRecord(key, r))
        if avoid or not enemy then
            root:CreateButton(avoid and "Remove from avoid list" or "|cffff8040Avoid|r – don't play with", function()
                ns.EnemyRecord(key, full)
                ns.SetAvoid(key, not avoid)
                if not avoid then StaticPopup_Show("WATCHX_NOTE", full, nil, key) end   -- why: a note right away
                if ns.RefreshAvoidCount then ns.RefreshAvoidCount() end
            end)
        end
        if hostile or (r and r.kos) then
            root:CreateButton((r and r.kos) and "No longer KOS" or "|cffff3030KOS|r – kill on sight", function()
                ns.EnemyRecord(key, full)
                ns.SetKOS(key, not (r and r.kos))
            end)
        end
    end
    for _, tag in ipairs({ "MENU_UNIT_PLAYER", "MENU_UNIT_TARGET", "MENU_UNIT_PARTY", "MENU_UNIT_RAID_PLAYER",
            "MENU_UNIT_FRIEND", "MENU_UNIT_FOCUS", "MENU_UNIT_ENEMY_PLAYER", "MENU_UNIT_COMMUNITIES_GUILD_MEMBER" }) do
        pcall(Menu.ModifyMenu, tag, function(owner, root, ctx) ns.Safe("player menu", Add, owner, root, ctx) end)
    end
end)() end

-- Teleports & portals (mage): a button of its own – click it for all the teleports and portals you know, teleports in
-- one row and portals under, each with its town's name; click one and the game casts it. A macro on your bars can
-- click it too (/click WatchXPorts – /wx ports macro makes one). The spells are the game's own secure buttons; the
-- list is read from your spellbook each time it opens (out of a fight – it closes when one starts). Moves with
-- Unlock bars.
do (function()
    local btn, menu, esc, label, pending, Dropped
    local closedAt = 0   -- (closed by a click outside it: that same click on a macro mustn't open it again)
    local CELL, ICON_SZ = 70, 34
    local FALLBACK = "Interface\\Icons\\Spell_Arcane_PortalStormWind"
    local RUNES = { tele = 17031, portal = 17032 }   -- Rune of Teleportation, Rune of Portals
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local function Mage() local _, c = UnitClass("player"); return c == "MAGE" end
    local function Shown() return db() and db().portsButton ~= false end
    -- the towns in the game's order (Alliance, Horde, then the rest); one not listed goes last
    local TOWNS = { "Stormwind", "Ironforge", "Darnassus", "Exodar", "Theramore", "Orgrimmar", "Undercity",
        "Thunder Bluff", "Silvermoon", "Stonard", "Shattrath", "Dalaran" }
    local ORDER = {}
    for i, t in ipairs(TOWNS) do ORDER[t] = i end
    -- their spell IDs (classic, TBC, Wrath): asked too, in case the spellbook can't be read
    local IDS = { 3561, 3562, 3565, 32271, 49359, 3567, 3563, 3566, 32272, 49358, 33690, 35715, 53140,
        10059, 11416, 11419, 32266, 49360, 11417, 11418, 11420, 32267, 49361, 33691, 35717, 53142 }
    local function Name(id)
        local f = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
        if not f then return nil end
        local ok, n = pcall(f, id)
        n = ok and Plain(n)
        return type(n) == "string" and n or nil
    end
    local function Texture(id)
        local f = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
        if not (f and id) then return nil end
        local ok, t = pcall(f, id)
        return ok and Plain(t) or nil
    end
    -- "tele" / "portal" and its town, from its name ("Teleport: Stormwind", "Portal: Dalaran")
    local function Kind(name)
        local town = name:match("^Teleport:%s*(.+)$") or name:match("^Ancient Teleport:%s*(.+)$")
        if town then return "tele", town end
        town = name:match("^Portal:%s*(.+)$") or name:match("^Ancient Portal:%s*(.+)$")
        if town then return "portal", town end
    end
    local function Known(id)
        for _, f in ipairs({ IsPlayerSpell or false, IsSpellKnown or false }) do
            if f then
                local ok, v = pcall(f, id)
                if ok and Plain(v) then return true end
            end
        end
        return false
    end
    -- your spellbook (the new way, else the old)
    local function BookIDs()
        local out = {}
        local SB = C_SpellBook
        if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
            local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
            local okN, lines = pcall(SB.GetNumSpellBookSkillLines)
            for l = 1, okN and tonumber(lines) or 0 do
                local okL, li = pcall(SB.GetSpellBookSkillLineInfo, l)
                if okL and type(li) == "table" then
                    local off, n = tonumber(li.itemIndexOffset) or 0, tonumber(li.numSpellBookItems) or 0
                    for i = off + 1, off + n do
                        local okI, it = pcall(SB.GetSpellBookItemInfo, i, bank)
                        if okI and type(it) == "table" and it.spellID and not it.isPassive then out[#out + 1] = it.spellID end
                    end
                end
            end
        elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
            local okT, tabs = pcall(GetNumSpellTabs)
            for t = 1, okT and tonumber(tabs) or 0 do
                local _, _, off, n = GetSpellTabInfo(t)
                for i = (off or 0) + 1, (off or 0) + (n or 0) do
                    local kind, id = GetSpellBookItemInfo(i, "spell")
                    if kind == "SPELL" and id then out[#out + 1] = id end
                end
            end
        end
        return out
    end
    -- yours: { tele = { { id, name, town }, … }, portal = { … } }, each in the towns' order
    local function Spells()
        local out, seen = { tele = {}, portal = {} }, {}
        local function Add(id)
            local n = Name(id)
            if not n or seen[n] then return end
            local k, town = Kind(n)
            if not k then return end
            seen[n] = true
            table.insert(out[k], { id = id, name = n, town = town })
        end
        for _, id in ipairs(BookIDs()) do Add(id) end
        for _, id in ipairs(IDS) do if Known(id) then Add(id) end end
        local function Before(a, b)
            local x, y = ORDER[a.town] or 99, ORDER[b.town] or 99
            if x ~= y then return x < y end
            return a.town < b.town
        end
        table.sort(out.tele, Before)
        table.sort(out.portal, Before)
        return out
    end
    ns.PortSpells = Spells
    local function Count(item)
        local f = (C_Item and C_Item.GetItemCount) or GetItemCount
        if not f then return 0 end
        local ok, n = pcall(f, item)
        return ok and tonumber(Plain(n)) or 0
    end
    -- Forever's Scroll of Liminal Passage (mages): to a party member, anywhere – both of you resting, at an inn or in a
    -- city. Found in your bags by its name; { id, icon, name, count } or nil.
    local LIMINAL = "liminal passage"
    local function Scroll()
        local C = C_Container
        if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil end
        for bag = 0, (NUM_BAG_SLOTS or 4) do
            local okN, n = pcall(C.GetContainerNumSlots, bag)
            for slot = 1, okN and tonumber(Plain(n)) or 0 do
                local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
                local id = ok and type(info) == "table" and Plain(info.itemID)
                if id then
                    local nm = Plain(info.itemName)
                    if type(nm) ~= "string" and C_Item and C_Item.GetItemNameByID then nm = Plain(C_Item.GetItemNameByID(id)) end
                    if type(nm) ~= "string" and type(Plain(info.hyperlink)) == "string" then nm = info.hyperlink:match("%[(.-)%]") end
                    if type(nm) == "string" and nm:lower():find(LIMINAL, 1, true) then
                        local icon = Plain(info.iconFileID) or (GetItemIcon and Plain(GetItemIcon(id)))
                        return { id = id, icon = icon, name = nm, count = math.max(1, Count(id)) }
                    end
                end
            end
        end
    end
    ns.PortScroll = Scroll

    -- the menu: two rows of the game's secure spell buttons
    local function Cell(i)
        local b = CreateFrame("Button", "WatchXPortsSpell" .. i, menu, "SecureActionButtonTemplate")
        b:SetSize(ICON_SZ, ICON_SZ)
        b:RegisterForClicks("AnyUp")
        b:SetAttribute("useOnKeyDown", false)
        b:SetAttribute("type", "spell")
        b.border = b:CreateTexture(nil, "BACKGROUND")
        b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
        b.border:SetColorTexture(EDGE[1] * 0.6, EDGE[2] * 0.6, EDGE[3] * 0.6, 1)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.2)
        b.town = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        b.town:SetPoint("TOP", b, "BOTTOM", 0, -3)
        b.town:SetWidth(CELL - 4)
        b.town:SetWordWrap(false)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            if self.itemID then   -- the scroll: to a party member
                if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID)) then
                    GameTooltip:SetText(self.itemName or "Scroll of Liminal Passage")
                end
                GameTooltip:AddLine(self.who and ("To " .. self.who) or "To a party member – join a party first", 1, 0.82, 0)
                GameTooltip:AddLine("Both of you resting – at an inn or in a city.", 0.7, 0.7, 0.7, true)
            elseif not (GameTooltip.SetSpellByID and self.id and pcall(GameTooltip.SetSpellByID, GameTooltip, self.id)) then
                GameTooltip:SetText(self.spell or "")
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:SetScript("PostClick", function() if not InCombatLockdown() then menu:Hide() end end)
        return b
    end
    local function BuildMenu()
        menu = CreateFrame("Frame", "WatchXPortsMenu", UIParent)
        menu:SetFrameStrata("DIALOG")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        menu:SetMovable(true)
        menu:RegisterForDrag("LeftButton")   -- (Shift-drag on its back or a heading: not on a spell – that would cast it)
        menu:SetScript("OnDragStart", function(self)
            if IsShiftKeyDown() and not InCombatLockdown() and btn and btn:IsShown() then self.dragging = true; self:StartMoving() end
        end)
        menu:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if not InCombatLockdown() then ns.Safe("ports", Dropped) end
        end)
        if Backdrop(menu, TOOLTIP_LOOK) then
            menu:SetBackdropColor(0.06, 0.05, 0.04, 0.95)
            menu:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
        end
        menu.heads = {}
        for _, k in ipairs({ "tele", "portal", "scroll" }) do
            menu.heads[k] = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        end
        menu.none = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        menu.none:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, -12)
        menu.none:SetText("No teleports or portals learnt yet.")
        menu.cells = {}
        menu:Hide()
        -- Esc closes it: a plain frame of its own in the game's list (the menu holds secure buttons – Esc in a
        -- fight must not touch it)
        esc = CreateFrame("Frame", "WatchXPortsEsc", UIParent)
        esc:Hide()
        tinsert(UISpecialFrames, "WatchXPortsEsc")
        esc:SetScript("OnHide", function(self)
            pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN")
            if menu:IsShown() and not InCombatLockdown() then menu:Hide() end
        end)
        -- a click anywhere else (the world too) closes it – the game tells of every click only while it's open
        esc:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
        esc:SetScript("OnEvent", function()
            if not menu:IsShown() or InCombatLockdown() or menu:IsMouseOver() then return end
            if btn and btn:IsShown() and btn:IsMouseOver() then return end   -- (the button: its own click closes it)
            closedAt = GetTime()
            menu:Hide()
        end)
        menu:SetScript("OnShow", function() esc:Show() end)
        menu:SetScript("OnHide", function(self)
            esc:Hide()
            if self.dragging then self.dragging = nil; self:StopMovingOrSizing() end
        end)
    end
    -- where it opens: on the side of the button you put it (Shift-drag it there); at first above it (under it in the
    -- top half of the screen). Without the button: at the mouse. Placed against the screen, not hung on the button (a
    -- secure frame hung on a plain one would lock it in a fight).
    local SIDES = { top = true, bottom = true, left = true, right = true }
    local function Side() local v = db().portsSide; return SIDES[v] and v or nil end
    local function ButtonRect(from)
        if not (from and from.IsShown and from:IsShown() and from.GetCenter) then return nil end
        local cx, cy = from:GetCenter()
        if not (cx and cy) then return nil end
        local sc = from:GetEffectiveScale() / UIParent:GetEffectiveScale()
        return cx * sc, cy * sc, (from:GetWidth() or 36) * sc / 2, (from:GetHeight() or 36) * sc / 2
    end
    local function Place(from)
        menu:ClearAllPoints()
        local cx, cy, hw, hh = ButtonRect(from)
        if cx then
            local side = Side() or (cy > (UIParent:GetHeight() or 768) / 2 and "bottom" or "top")
            if side == "top" then menu:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", cx, cy + hh + 8)
            elseif side == "bottom" then menu:SetPoint("TOP", UIParent, "BOTTOMLEFT", cx, cy - hh - 8)
            elseif side == "left" then menu:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", cx - hw - 8, cy)
            else menu:SetPoint("LEFT", UIParent, "BOTTOMLEFT", cx + hw + 8, cy) end
        else
            local ui = UIParent:GetEffectiveScale()
            local x, my = GetCursorPosition()
            menu:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (x or 0) / ui, (my or 0) / ui + 12)
        end
    end
    -- Shift-drag it: let go, and it sits on the side of the button nearest where you let go
    function Dropped()
        local cx, cy, hw, hh = ButtonRect(btn)
        local mx, my = menu:GetCenter()
        if cx and mx and my then
            local dx, dy = mx - cx, my - cy
            local w, h = (menu:GetWidth() or 100) / 2 + hw, (menu:GetHeight() or 100) / 2 + hh
            local side
            if math.abs(dx) / w > math.abs(dy) / h then side = dx > 0 and "right" or "left"
            else side = dy > 0 and "top" or "bottom" end
            db().portsSide = side
        end
        Place(btn)
    end
    -- open (by the button, else at the mouse) or close it
    function ns.TogglePorts(from)
        if not Mage() then ns.Print("Teleports & portals: for a mage.") return end
        if menu and menu:IsShown() then
            if not InCombatLockdown() then menu:Hide() end
            return
        end
        if InCombatLockdown() then ns.Print("Teleports & portals: after the fight.") return end
        if GetTime() - closedAt < 0.4 then return end   -- (a macro's click just closed it)
        if not menu then BuildMenu() end
        local s = Spells()
        local rows = {}
        if #s.tele > 0 then rows[#rows + 1] = { key = "tele", list = s.tele, head = "Teleports" } end
        if #s.portal > 0 then rows[#rows + 1] = { key = "portal", list = s.portal, head = "Portals" } end
        -- the scroll: one for each in your party (your group in a raid)
        local sc = Scroll()
        if sc then
            local list = {}
            for p = 1, 4 do
                local u = "party" .. p
                if Plain(UnitExists(u)) == true then
                    local nm = Plain((UnitName(u)))
                    if type(nm) == "string" and nm ~= "" then list[#list + 1] = { scroll = sc, unit = u, town = nm } end
                end
            end
            if #list == 0 then list[1] = { scroll = sc, town = "No party" } end
            rows[#rows + 1] = { key = "scroll", list = list, head = sc.name, count = sc.count }
        end
        local most, i, y = 0, 0, -10
        for _, h in pairs(menu.heads) do h:Hide() end
        for _, r in ipairs(rows) do
            most = math.max(most, #r.list)
            local h, n = menu.heads[r.key], RUNES[r.key] and Count(RUNES[r.key]) or 0
            if r.count then h:SetText(r.head .. "  |cff999999×" .. r.count .. "|r")
            else h:SetText(r.head .. (n > 0 and ("  |cff999999" .. n .. (n == 1 and " rune" or " runes") .. "|r") or "")) end
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, y)
            h:Show()
            y = y - 20
            for k, sp in ipairs(r.list) do
                i = i + 1
                local b = menu.cells[i] or Cell(i)
                menu.cells[i] = b
                if sp.scroll then   -- the scroll on a party member (the game's own item use, on that unit)
                    b.id, b.spell, b.itemID, b.itemName, b.who = nil, nil, sp.scroll.id, sp.scroll.name, sp.unit and sp.town or nil
                    b:SetAttribute("type", "item")
                    b:SetAttribute("spell", nil)
                    b:SetAttribute("item", "item:" .. sp.scroll.id)
                    b:SetAttribute("unit", sp.unit)
                    b.icon:SetTexture(sp.scroll.icon or "Interface\\Icons\\INV_Scroll_05")
                else
                    b.id, b.spell, b.itemID, b.itemName, b.who = sp.id, sp.name, nil, nil, nil
                    b:SetAttribute("type", "spell")
                    b:SetAttribute("item", nil)
                    b:SetAttribute("unit", nil)
                    b:SetAttribute("spell", sp.name)
                    b.icon:SetTexture(Texture(sp.id) or FALLBACK)
                end
                b.town:SetText(sp.town)
                b:ClearAllPoints()
                b:SetPoint("TOP", menu, "TOPLEFT", 8 + (k - 0.5) * CELL, y)
                b:Show()
            end
            y = y - ICON_SZ - 24
        end
        for j = i + 1, #menu.cells do menu.cells[j]:Hide() end
        menu.none:SetShown(#rows == 0)
        if #rows == 0 then y = -38 end
        menu:SetSize(math.max(#rows == 0 and 250 or 150, most * CELL + 16), -y + 4)
        Place(from)
        menu:Show()
    end

    -- the button
    local function Title() return "|cffffd100Teleports & portals|r · drag to move · wheel: size (" .. Pct(btn:GetScale()) .. ")" end
    local function BuildButton()
        btn = CreateFrame("Button", "WatchXPorts", UIParent)
        btn:SetSize(36, 36)
        btn:SetFrameStrata("MEDIUM")
        btn:SetClampedToScreen(true)
        btn:SetMovable(true)
        btn:SetScale(ClampScale(db().portsScale))
        LoadPoint(btn, "portsPoint", { "CENTER", "CENTER", 330, -180 })
        btn.back = btn:CreateTexture(nil, "BACKGROUND")
        btn.back:SetAllPoints()
        btn.back:SetColorTexture(0, 0, 0, 1)
        btn.icon = btn:CreateTexture(nil, "ARTWORK")
        btn.icon:SetAllPoints()
        btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        btn.icon:SetTexture(FALLBACK)
        btn.frame = CreateFrame("Frame", nil, btn)
        btn.frame:SetPoint("TOPLEFT", -4, 4); btn.frame:SetPoint("BOTTOMRIGHT", 4, -4)
        btn.frame:SetFrameLevel(btn:GetFrameLevel() + 1)
        if Backdrop(btn.frame, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 }) then
            btn.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
        end
        local hl = btn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.15)
        btn:RegisterForClicks("AnyUp")
        btn:RegisterForDrag("LeftButton")
        ns.MoveHover(btn)
        btn:SetScript("OnClick", function(self) if not moving then ns.Safe("ports", ns.TogglePorts, self) end end)
        btn:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        btn:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "portsPoint")
        end)
        btn:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "portsScale", delta)
            SavePoint(self, "portsPoint")
            if label then label:Set(self, Title()) end
        end)
        btn:SetScript("OnEnter", function(self)
            if moving then return end
            Tip(self, "Teleports & portals", "Click: all the ones you know – click one to cast it.",
                "Shift-drag the list (by its edge or a heading): which side of the button it opens on.",
                "|cff999999A macro on your bars can open it too: /click WatchXPorts|r")
        end)
        btn:SetScript("OnLeave", GameTooltip_Hide)
        btn:EnableMouseWheel(false)
        btn:Hide()
    end
    -- shown for a mage who knows one (or while the bars are unlocked); made for every mage, so the macro works
    -- with the button switched off too
    local function Refresh()
        pending = nil
        if not Mage() then return end
        if not btn then BuildButton() end
        local s = Spells()
        local first = s.portal[1] or s.tele[1]
        local sc = not first and Scroll() or nil   -- (only the scroll: the button for it alone)
        btn.icon:SetTexture((first and Texture(first.id)) or (sc and sc.icon) or FALLBACK)
        btn:SetShown(Shown() and (first ~= nil or sc ~= nil or moving))
    end
    function ns.RefreshPorts() ns.Safe("ports", Refresh) end
    function ns.PortsMove(on)
        if on then
            if not (Mage() and Shown()) then return end
            if not btn then BuildButton() end
            btn:Show()
            btn:EnableMouseWheel(true)
            label = label or MakeLabel("WatchXPortsLabel")
            label:Set(btn, Title())
        elseif btn then
            if btn.dragging then btn.dragging = nil; btn:StopMovingOrSizing() end
            btn:EnableMouseWheel(false)
            if label then label:Hide() end
            ns.RefreshPorts()
        end
    end
    -- /wx ports macro: a macro for your bars ("WX Ports": /click WatchXPorts), on your cursor to drop on one
    function ns.PortsMacro()
        if InCombatLockdown() then ns.Print("Teleports & portals: make the macro after the fight.") return end
        if not (CreateMacro and GetMacroIndexByName) then
            ns.Print("Make a macro yourself (Esc > Macros) with this in it: /click WatchXPorts") return
        end
        local idx = GetMacroIndexByName("WX Ports")
        if not idx or idx == 0 then
            local s = Spells()
            local first = s.portal[1] or s.tele[1]
            local ok, r = pcall(CreateMacro, "WX Ports", (first and Texture(first.id)) or "Spell_Arcane_PortalStormWind",
                "/click WatchXPorts", true)
            idx = ok and tonumber(r)
            if not idx or idx == 0 then
                ns.Print("Couldn't make the macro (your character's macros full?) – make one yourself with: /click WatchXPorts")
                return
            end
        end
        if PickupMacro then pcall(PickupMacro, idx) end
        ns.Print("The macro \"WX Ports\" is on your mouse – drop it on one of your bars (it's under Esc > Macros too).")
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_REGEN_DISABLED", "BAG_UPDATE_DELAYED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, e)
        if e == "PLAYER_REGEN_DISABLED" then   -- (a fight: closed while the game still lets it)
            if menu and menu:IsShown() then pcall(menu.Hide, menu) end
            return
        end
        if pending then return end   -- (the spellbook can change a lot at once: read once, a moment later)
        pending = true
        C_Timer.After(0.5, ns.RefreshPorts)
    end)
end)() end

-- Killing blow: you landed the last hit on an enemy player (the game's PARTY_KILL names you) – a big KILLING BLOW
-- mid-screen with who it was, in their class colour, and a sound; yours only, not shared. Moves with Unlock bars.
do (function()
    local fr, label
    local function On() return db() and db().kbSplash ~= false end
    local function Title() return "|cffffd100Killing blow|r · drag to move · wheel: size (" .. Pct(fr:GetScale()) .. ")" end
    local function Build()
        fr = CreateFrame("Frame", "WatchXKillingBlow", UIParent)
        fr:SetSize(360, 80)
        fr:SetFrameStrata("HIGH")
        fr:SetClampedToScreen(true)
        fr:SetMovable(true)
        fr:SetScale(ClampScale(db().kbScale))
        LoadPoint(fr, "kbPoint", { "CENTER", "CENTER", 0, 190 })
        fr.skull = fr:CreateTexture(nil, "ARTWORK")
        fr.skull:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
        fr.skull:SetSize(34, 34)
        fr.title = fr:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        local tf = fr.title:GetFont()
        if tf then fr.title:SetFont(tf, 30, "THICKOUTLINE") end
        fr.title:SetTextColor(1, 0.82, 0)
        fr.title:SetText("KILLING BLOW")
        fr.title:SetPoint("TOP", fr, "TOP", 18, -6)
        fr.skull:SetPoint("RIGHT", fr.title, "LEFT", -8, 1)
        fr.who = fr:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        local wf = fr.who:GetFont()
        if wf then fr.who:SetFont(wf, 17, "OUTLINE") end
        fr.who:SetPoint("TOP", fr.title, "BOTTOM", -9, -6)
        fr.count = fr:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        fr.count:SetPoint("TOP", fr.who, "BOTTOM", 0, -3)
        -- in big and settling, held, then fading (the game's animation)
        local ag = fr:CreateAnimationGroup()
        local a0 = ag:CreateAnimation("Alpha"); a0:SetFromAlpha(0); a0:SetToAlpha(1); a0:SetDuration(0.15); a0:SetOrder(1)
        local sc = ag:CreateAnimation("Scale"); sc:SetDuration(0.22); sc:SetOrder(1)
        if sc.SetScaleFrom then sc:SetScaleFrom(1.6, 1.6); sc:SetScaleTo(1, 1) elseif sc.SetScale then sc:SetScale(0.625, 0.625) end
        if sc.SetOrigin then sc:SetOrigin("CENTER", 0, 0) end
        if sc.SetSmoothing then sc:SetSmoothing("OUT") end
        local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(1); a1:SetToAlpha(0); a1:SetDuration(0.7); a1:SetStartDelay(1.9); a1:SetOrder(2)
        ag:SetScript("OnFinished", function() if not fr.moving then fr:Hide() end end)
        fr.anim = ag
        fr:RegisterForDrag("LeftButton")
        ns.MoveHover(fr)
        fr:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        fr:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "kbPoint")
        end)
        fr:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "kbScale", delta)
            SavePoint(self, "kbPoint")
            if label then label:Set(self, Title()) end
        end)
        fr:EnableMouse(false)
        fr:Hide()
    end
    local function Fill(name, class, line)
        local cr, cg, cb = ClassColor(class)
        fr.who:SetText(name or "?")
        fr.who:SetTextColor(cr, cg, cb)
        fr.count:SetText(line or "")
    end
    -- key: the enemy player (History's record); nil: a test
    function ns.ShowKillingBlow(key)
        if not On() and key then return end
        if not fr then Build() end
        if moving then return end
        local r = key and db().enemies[key]
        if r then
            Fill(r.name or key, r.class, "your killing blow #" .. (tonumber(db().killingBlows) or 1)
                .. ((r.kbs or 0) > 1 and ("  ·  " .. r.kbs .. " on " .. (r.name or key):gsub(" .*$", "")) or ""))
        else
            Fill("Vexmor Ashblade", "ROGUE", "a test – your killing blows show like this")
        end
        fr.anim:Stop()
        fr:SetAlpha(1)
        fr:Show()
        fr.anim:Play()
        local snd = ns.SoundChoice("kb")
        if snd ~= "off" then ns.PlayChoice(snd) end
    end
    function ns.KBMove(on)
        if on then
            if not On() then return end
            if not fr then Build() end
            fr.anim:Stop()
            Fill("Killing blow", "ROGUE", "where it shows")
            fr.moving = true
            fr:SetAlpha(1)
            fr:Show()
            fr:EnableMouse(true)
            fr:EnableMouseWheel(true)
            label = label or MakeLabel("WatchXKillingBlowLabel")
            label:Set(fr, Title())
        elseif fr then
            if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
            fr.moving = nil
            fr:EnableMouse(false)
            fr:EnableMouseWheel(false)
            if label then label:Hide() end
            fr:Hide()
        end
    end
end)() end

-- Dispels: a line mid-screen when you – or your pet – dispel something (what went, and off whom), and when an enemy
-- dispels a buff off you (Dispel Magic, Purge, Devour Magic, Shield Slam …) and who it was. Forever blocks the combat
-- log, so it's pieced together from what the game still says: which aura just went (UNIT_AURA's news) and who cast
-- what at that moment. Yours: your dispel, then an aura gone off one it could have hit. Off you: a buff of yours gone
-- before its time, and at that moment an enemy who can dispel casting an instant – their spell, when the game shows
-- it, makes it sure; hidden, it doesn't count for a shield (a hit breaks it), one you took off, one put on in its place,
-- stealth (a hit breaks it) or a short one as you cast (a proc used up). Lines fade with the game's own animation.
-- Moves with Unlock bars.
do (function()
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local function Can(v)
        if canaccessvalue then local ok, r = pcall(canaccessvalue, v); return ok and r == true end
        return not (issecretvalue and v ~= nil and issecretvalue(v))
    end
    local function List(v) return Can(v) and type(v) == "table" and v or nil end
    local function On() return db() and db().dispels ~= false end
    local function OnOut() return On() and db().dispelMine ~= false end
    local function OnIn() return On() and db().dispelOffMe ~= false end
    -- yours (and your pet's): anything that takes an aura off – by name (every rank), and the IDs
    local MINE = { ["Dispel Magic"] = true, ["Purge"] = true, ["Cleanse"] = true, ["Purify"] = true, ["Remove Curse"] = true,
        ["Remove Lesser Curse"] = true, ["Cure Poison"] = true, ["Abolish Poison"] = true, ["Cure Disease"] = true,
        ["Abolish Disease"] = true, ["Devour Magic"] = true, ["Spellsteal"] = true, ["Mass Dispel"] = true,
        ["Tranquilizing Shot"] = true, ["Shield Slam"] = true }
    local MINE_IDS = { [527] = true, [988] = true, [370] = true, [8012] = true, [4987] = true, [1152] = true, [2782] = true,
        [475] = true, [526] = true, [8946] = true, [2893] = true, [528] = true, [552] = true, [2870] = true, [19505] = true,
        [19731] = true, [19734] = true, [19736] = true, [30449] = true, [32375] = true, [19801] = true, [23922] = true,
        [23923] = true, [23924] = true, [23925] = true }
    -- an enemy's that takes a buff off you
    local HITS = { ["Dispel Magic"] = true, ["Purge"] = true, ["Devour Magic"] = true, ["Spellsteal"] = true,
        ["Mass Dispel"] = true, ["Shield Slam"] = true, ["Tranquilizing Shot"] = true }
    local HIT_IDS = { [527] = true, [988] = true, [370] = true, [8012] = true, [19505] = true, [19731] = true,
        [19734] = true, [19736] = true, [30449] = true, [32375] = true, [23922] = true, [23923] = true, [23924] = true,
        [23925] = true }
    -- who can, when the game hides the spell: a priest, a shaman (a warlock's felhunter too)
    local CAN = { PRIEST = true, SHAMAN = true }
    -- gone at a hit, not a dispel (when the spell's hidden)
    local BROKEN = { ["Stealth"] = true, ["Prowl"] = true, ["Shadowmeld"] = true, ["Vanish"] = true, ["Invisibility"] = true,
        ["Feign Death"] = true }

    local function NameOf(id)
        if type(id) ~= "number" then return nil end
        local n
        if C_Spell and C_Spell.GetSpellName then local ok, v = pcall(C_Spell.GetSpellName, id); n = ok and Plain(v) or nil end
        if not n and GetSpellInfo then local ok, v = pcall(GetSpellInfo, id); n = ok and Plain(v) or nil end
        return type(n) == "string" and n or nil
    end
    local function IconOf(id)
        if type(id) ~= "number" then return nil end
        local t
        if C_Spell and C_Spell.GetSpellTexture then local ok, v = pcall(C_Spell.GetSpellTexture, id); t = ok and Plain(v) or nil end
        return t
    end
    -- the spell of a cast: its ID, else read from the cast's GUID ("Cast-3-4170-0-7-527-000…") when that's shown
    local function SpellOf(spellID, castGUID)
        local id = Plain(spellID)
        if type(id) ~= "number" then
            local g = Plain(castGUID)
            id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
        end
        return id
    end
    local function IsMine(id) return id and (MINE_IDS[id] or MINE[NameOf(id) or ""]) and true or false end

    -- what an aura is: { id, name, icon, ends, dur, help } – only what the game doesn't hide
    local function Info(a, help)
        if type(a) ~= "table" then return nil end
        local id = tonumber(Plain(a.spellId))
        local name = Plain(a.name)
        if type(name) ~= "string" then name = NameOf(id) end
        local h = Plain(a.isHelpful)
        if type(h) == "boolean" then help = h elseif Plain(a.isHarmful) == true then help = false end
        return { id = id, name = name, icon = Plain(a.icon) or IconOf(id), ends = tonumber(Plain(a.expirationTime)),
                 dur = tonumber(Plain(a.duration)), help = help }
    end
    local function Fill(x, old)
        if x and old then for k, v in pairs(old) do if x[k] == nil then x[k] = v end end end
        return x or old
    end
    -- you and your target: every aura, kept up from the news (a fight hides them when read, not when they come)
    local auras = { player = {}, target = {} }
    local function Read(unit)
        local t, n = {}, 0
        local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
        if get then
            for _, f in ipairs({ "HELPFUL", "HARMFUL" }) do
                for i = 1, 40 do
                    local ok, a = pcall(get, unit, i, f)
                    if not ok or type(a) ~= "table" then break end
                    local inst = Plain(a.auraInstanceID)
                    if inst then t[inst] = Info(a, f == "HELPFUL"); n = n + 1 end
                end
            end
        end
        return t, n
    end
    local function ReadAll(unit)
        local t, n = Read(unit)
        local old = auras[unit] or {}
        -- (a fight: none can be read – what was known stays)
        if n == 0 and InCombatLockdown() and unit == "player" then return old end
        for inst, x in pairs(t) do Fill(x, old[inst]) end
        auras[unit] = t
        return t
    end
    local function Who(unit)
        local w = { name = Plain((UnitName(unit))), player = Plain(UnitIsPlayer(unit)) == true,
            hostile = Plain(UnitCanAttack("player", unit)) == true, me = Plain(UnitIsUnit(unit, "player")) == true }
        local _, c = UnitClass(unit)
        w.class = Plain(c)
        if not w.hostile and w.player and not w.me and ns.IsHostilePlayer then w.hostile = ns.IsHostilePlayer(unit) and true or false end
        return w
    end

    local armed          -- your dispel on its way: { guid, at, done, unit, got = {}, seen = {}, byInst = {} }
    local pend = {}      -- buffs gone off you, waiting to hear who did it
    local casts = {}     -- enemies' casts that could have been a dispel, the last 2 s
    local starts = {}    -- unit -> when it started a cast with a cast time (its end isn't an instant)
    local mineAt, cancelAt, seq, soundAt = 0, 0, 0, 0
    local log = {}       -- /wx dispel why
    local function Note(s)
        log[#log + 1] = date("%H:%M:%S") .. "  " .. s
        if #log > 12 then table.remove(log, 1) end
    end

    -- the lines
    local fr, label, rows = nil, nil, {}
    local function Title() return "|cffffd100Dispels|r · drag to move · wheel: size (" .. Pct(fr:GetScale()) .. ")" end
    local function Layout()
        local up = {}
        for _, r in ipairs(rows) do if r:IsShown() then up[#up + 1] = r end end
        table.sort(up, function(a, b) return (a.t or 0) > (b.t or 0) end)
        for k, r in ipairs(up) do
            r:ClearAllPoints()
            r:SetPoint("TOP", fr, "TOP", 0, -(k - 1) * 26)
        end
    end
    local function Build()
        fr = CreateFrame("Frame", "WatchXDispels", UIParent)
        fr:SetSize(380, 4 * 26)
        fr:SetFrameStrata("HIGH")
        fr:SetClampedToScreen(true)
        fr:SetMovable(true)
        fr:SetScale(ClampScale(db().dispelScale))
        LoadPoint(fr, "dispelPoint", { "CENTER", "CENTER", 0, 110 })
        for i = 1, 4 do
            local r = CreateFrame("Frame", nil, fr)
            r:SetSize(380, 24)
            r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
            local f = r.text:GetFont()
            if f then r.text:SetFont(f, 15, "OUTLINE") end
            r.text:SetPoint("CENTER", r, "CENTER", 12, 0)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(20, 20)
            r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.icon:SetPoint("RIGHT", r.text, "LEFT", -6, 0)
            -- in, held, then fading (the game's animation)
            local ag = r:CreateAnimationGroup()
            local a0 = ag:CreateAnimation("Alpha"); a0:SetFromAlpha(0); a0:SetToAlpha(1); a0:SetDuration(0.15); a0:SetOrder(1)
            local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(1); a1:SetToAlpha(0); a1:SetDuration(0.8); a1:SetStartDelay(3.5); a1:SetOrder(2)
            ag:SetScript("OnFinished", function()
                if fr.moving then return end
                r:Hide()
                Layout()
            end)
            r.anim = ag
            r:Hide()
            rows[i] = r
        end
        fr:RegisterForDrag("LeftButton")
        ns.MoveHover(fr)
        fr:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        fr:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "dispelPoint")
        end)
        fr:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "dispelScale", delta)
            SavePoint(self, "dispelPoint")
            if label then label:Set(self, Title()) end
        end)
        fr:EnableMouse(false)
    end
    local function Hex(r, g, b) return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255) end
    local function WhoText(w, fallback)
        if not (w and w.name) then return fallback end
        if w.player then return Hex(ClassColor(w.class)) .. w.name .. "|r" end
        return "|cffffffff" .. w.name .. "|r"
    end
    -- kind: "out" (yours) or "in" (off you); x: the aura; w: who
    local function Text(kind, x, w)
        local aura = x and x.name and ("|cffffd100" .. x.name .. "|r")
        if kind == "out" then
            local what = aura or ((w and w.hostile) and "a buff" or "a debuff")
            if w and w.me then return "|cff50ff50You dispelled|r " .. what .. " |cffb0b0b0from yourself|r" end
            local who = WhoText(w, "them")
            return "|cff50ff50You dispelled|r " .. what .. ((w and w.hostile) and " |cffb0b0b0off|r " or " |cffb0b0b0from|r ") .. who
        end
        local who = WhoText(w, nil)
        if not who then
            local c = w and w.class and ClassName(w.class)
            who = (c and c ~= "") and ("An enemy " .. c) or "An enemy"
        end
        return who .. (aura and (" |cffff5050dispelled your|r " .. aura) or " |cffff5050dispelled a buff off you|r")
    end
    local function Add(kind, x, w)
        if not fr then Build() end
        if moving then return end
        local r
        for _, v in ipairs(rows) do if not v:IsShown() then r = v break end end
        if not r then
            r = rows[1]
            for _, v in ipairs(rows) do if (v.t or 0) < (r.t or 0) then r = v end end
        end
        r.text:SetText(Text(kind, x, w))
        r.icon:SetTexture((x and (x.icon or IconOf(x.id)))
            or (kind == "out" and "Interface\\Icons\\Spell_Holy_DispelMagic" or "Interface\\Icons\\Spell_Nature_Purge"))
        seq = seq + 1
        r.t = seq
        r.kind = kind
        r.anim:Stop()
        r:SetAlpha(1)
        r:Show()
        r.anim:Play()
        Layout()
        local now = GetTime()
        if now - soundAt > 0.5 then
            soundAt = now
            local snd = ns.SoundChoice(kind == "out" and "dispel" or "dispelled")
            if snd ~= "off" then ns.PlayChoice(snd) end
        end
    end

    -- an aura went: one your dispel took (yours on its way), or a buff off you (who did it: in a moment)
    local function Gone(unit, inst, x, added)
        local now = GetTime()
        local a = armed
        if a and not a.seen[inst] then
            local src = a.byInst[inst]
            x = x or (src and src.info)
            local left = x and x.ends and x.ends > 0 and (x.ends - now) or nil
            if (x or unit == "target" or unit == a.unit) and not (left and left < 0.4) then
                local w = Who(unit)
                -- (off you: a debuff only – yours cleansed; off an enemy: a buff; off a friend: a debuff)
                local fits
                if w.me then fits = x and x.help == false
                elseif w.hostile then fits = not (x and x.help == false)
                else fits = not (x and x.help == true) end
                if fits then
                    a.seen[inst] = true
                    a.got[#a.got + 1] = { x = x, w = w }
                end
            end
        end
        if unit == "player" and OnIn() and not (x and x.help == false) then
            local left = x and x.ends and x.ends > 0 and (x.ends - now) or nil
            if left and left < 1 then return end   -- (ran out)
            pend[#pend + 1] = { at = now, x = x, left = left, added = added, mine = now - mineAt <= 0.6,
                cancel = now - cancelAt <= 1 }
            C_Timer.After(0.5, function() ns.Safe("dispels", ns.DispelDecide) end)
        end
    end
    -- who took them off you: an enemy's dispel at that moment
    function ns.DispelDecide()
        local now = GetTime()
        local keep, kept = {}, {}
        for _, c in ipairs(casts) do if now - c.at <= 2 then kept[#kept + 1] = c end end
        casts = kept
        for _, p in ipairs(pend) do
            if now - p.at < 0.45 then keep[#keep + 1] = p
            else
                local best
                for _, c in ipairs(casts) do
                    if c.at >= p.at - 0.8 and c.at <= p.at + 0.45 and (not best or (c.sure and not best.sure)) then best = c end
                end
                local x = p.x
                local what = x and x.name or "a buff"
                local same = x and p.added and ((x.name and p.added.names[x.name]) or (x.id and p.added.ids[x.id]))
                local why
                if not best then why = "no enemy dispel at that moment"
                elseif p.cancel then why = "you took it off"
                elseif same then why = "put on again"
                elseif not best.sure then
                    if not x then why = "not known what it was"
                    elseif p.added and p.added.any then why = "another buff came in its place"
                    elseif x.name and BROKEN[x.name] then why = "a hit breaks it"
                    elseif ns.IsShieldAura and ns.IsShieldAura(x.id, x.name) then why = "a shield – a hit breaks it"
                    elseif x.dur == 0 then why = "lasts till it's taken off"
                    elseif p.mine and not (p.left and p.left >= 20) then why = "used up as you cast"
                    end
                end
                if why then Note("off you: " .. what .. " – not shown: " .. why)
                else
                    Note("off you: " .. what .. " – by " .. tostring(best.w.name or best.w.class or "an enemy")
                        .. (best.sure and (" (" .. (best.what or "a dispel") .. ")") or " (spell hidden)"))
                    Add("in", x, best.w)
                end
            end
        end
        pend = keep
    end
    -- an enemy's cast: kept a moment, if it could have been a dispel
    local function EnemyCast(unit, guid, spellID)
        if type(unit) ~= "string" or not (unit == "target" or unit == "focus" or unit == "mouseover" or unit:find("^nameplate%d+$")) then return end
        local now = GetTime()
        local started = starts[unit]
        starts[unit] = nil
        local id = SpellOf(spellID, guid)
        local sure = id and (HIT_IDS[id] or HITS[NameOf(id) or ""]) and true or false
        if id and not sure then return end   -- (a spell shown that isn't one)
        if Plain(UnitCanAttack("player", unit)) ~= true and not (ns.IsHostilePlayer and ns.IsHostilePlayer(unit)) then return end
        local w = Who(unit)
        if not sure then
            if started and now - started < 12 then return end   -- (the end of a cast with a cast time)
            local fam = not w.player and UnitCreatureFamily and Plain(UnitCreatureFamily(unit))
            if not ((w.player and CAN[w.class]) or fam == "Felhunter") then return end
            if fam == "Felhunter" then w.name = w.name or fam end
        end
        -- (one with someone else targeted wasn't after you)
        local ok, t = pcall(UnitIsUnit, unit .. "target", "player")
        if ok and Plain(t) == false then return end
        casts[#casts + 1] = { at = now, sure = sure, what = sure and NameOf(id) or nil, w = w }
    end
    -- the news for you, your target (always) or another (your dispel on its way)
    local function Heard(unit, info)
        local cache = auras[unit]
        if not cache then return end
        if type(info) ~= "table" or (Can(info.isFullUpdate) and info.isFullUpdate == true) then ReadAll(unit) return end
        local added = { any = false, names = {}, ids = {} }
        for _, a in ipairs(List(info.addedAuras) or {}) do
            local inst = type(a) == "table" and Plain(a.auraInstanceID)
            if inst then
                local x = Fill(Info(a), cache[inst])
                cache[inst] = x
                if x and x.help ~= false then
                    added.any = true
                    if x.name then added.names[x.name] = true end
                    if x.id then added.ids[x.id] = true end
                end
            end
        end
        local get = C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID
        for _, inst in ipairs(List(info.updatedAuraInstanceIDs) or {}) do
            inst = Plain(inst)
            if inst and get then
                local ok, a = pcall(get, unit, inst)
                if ok and type(a) == "table" then cache[inst] = Fill(Info(a), cache[inst]) end
            end
        end
        for _, inst in ipairs(List(info.removedAuraInstanceIDs) or {}) do
            inst = Plain(inst)
            if inst then
                local x = cache[inst]
                cache[inst] = nil
                Gone(unit, inst, x, added)
            end
        end
    end

    -- your dispel: what's on those it could hit, read as you cast it (your target's is kept up anyway)
    local arm = CreateFrame("Frame")
    local OTHERS = { "focus", "mouseover", "pet", "party1", "party2", "party3", "party4" }
    local function Disarm()
        armed = nil
        arm:UnregisterEvent("UNIT_AURA")
    end
    local function Arm(guid, id, toName)
        if armed and guid and armed.guid == guid then return armed end
        local a = { guid = guid, at = GetTime(), got = {}, seen = {}, byInst = {}, what = NameOf(id) }
        local units = {}
        for _, u in ipairs(OTHERS) do units[#units + 1] = u end
        -- the one it was cast at, by name (a raid member clicked on their frame)
        toName = Plain(toName)
        if type(toName) == "string" and toName ~= "" then
            toName = toName:match("^[^-]+")
            if IsInRaid and IsInRaid() then
                for i = 1, (GetNumGroupMembers and GetNumGroupMembers() or 0) do units[#units + 1] = "raid" .. i end
            end
        else
            toName = nil
        end
        for _, u in ipairs(units) do
            if Plain(UnitExists(u)) == true then
                local n = Plain((UnitName(u)))
                local raid = u:find("^raid")
                if not raid or (toName and n == toName) then
                    if toName and n == toName then a.unit = u end
                    local t = Read(u)
                    for inst, x in pairs(t) do a.byInst[inst] = { info = x, unit = u } end
                end
            end
        end
        if not a.unit and toName and Plain((UnitName("target"))) == toName then a.unit = "target" end
        armed = a
        pcall(arm.RegisterEvent, arm, "UNIT_AURA")
        C_Timer.After(3, function() if armed == a then Disarm() end end)
        return a
    end
    local function Report(a)
        if armed ~= a then return end
        Disarm()
        if #a.got == 0 then Note("yours: " .. (a.what or "a dispel") .. " – nothing seen go") return end
        for _, g in ipairs(a.got) do
            Note("yours: " .. (a.what or "a dispel") .. " took " .. tostring(g.x and g.x.name or "?") .. " off " .. tostring(g.w.name or "?"))
            Add("out", g.x, g.w)
        end
    end
    arm:SetScript("OnEvent", function(_, _, unit, info)
        if not armed or unit == "player" or unit == "target" or type(info) ~= "table" then return end
        for _, inst in ipairs(List(info.removedAuraInstanceIDs) or {}) do
            inst = Plain(inst)
            if inst then ns.Safe("dispels", Gone, unit, inst, nil, nil) end
        end
    end)

    -- a buff you took off yourself isn't a dispel
    for _, n in ipairs({ "CancelUnitBuff", "CancelSpellByName", "CancelShapeshiftForm" }) do
        if type(_G[n]) == "function" then pcall(hooksecurefunc, n, function() cancelAt = GetTime() end) end
    end
    if C_UnitAuras and type(C_UnitAuras.CancelAuraByAuraInstanceID) == "function" then
        pcall(hooksecurefunc, C_UnitAuras, "CancelAuraByAuraInstanceID", function() cancelAt = GetTime() end)
    end

    local ev = CreateFrame("Frame")
    if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player", "target") else pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "PLAYER_REGEN_ENABLED", "UNIT_SPELLCAST_SENT",
            "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_FAILED",
            "UNIT_SPELLCAST_FAILED_QUIET", "UNIT_SPELLCAST_INTERRUPTED" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function(_, e, a1, a2, a3, a4)
        if not On() then return end
        if e == "UNIT_SPELLCAST_SUCCEEDED" then   -- unit, castGUID, spellID
            if a1 == "player" or a1 == "pet" then
                if a1 == "player" then mineAt = GetTime() end
                local id = SpellOf(a3, a2)
                if OnOut() and IsMine(id) then
                    ns.Safe("dispels", function()
                        local a = Arm(Plain(a2), id)
                        a.done = true
                        C_Timer.After(0.6, function() ns.Safe("dispels", Report, a) end)
                    end)
                end
            elseif OnIn() then
                ns.Safe("dispels", EnemyCast, a1, a2, a3)
            end
        elseif e == "UNIT_SPELLCAST_START" or e == "UNIT_SPELLCAST_CHANNEL_START" then
            if type(a1) == "string" and a1 ~= "player" then starts[a1] = GetTime() end
        elseif e == "UNIT_AURA" then
            if a1 == "player" or a1 == "target" then ns.Safe("dispels", Heard, a1, a2) end
        elseif e == "UNIT_SPELLCAST_SENT" then   -- unit, target's name, castGUID, spellID
            if a1 == "player" then
                mineAt = GetTime()
                local id = SpellOf(a4, a3)
                if OnOut() and IsMine(id) then ns.Safe("dispels", Arm, Plain(a3), id, a2) end
            end
        elseif e == "PLAYER_TARGET_CHANGED" then
            auras.target = {}
            if Plain(UnitExists("target")) == true then ns.Safe("dispels", ReadAll, "target") end
        elseif e == "PLAYER_ENTERING_WORLD" or e == "PLAYER_REGEN_ENABLED" then
            ns.Safe("dispels", ReadAll, "player")
        elseif a1 == "player" then   -- failed, interrupted: nothing went
            local g = Plain(a2)
            if armed and not armed.done and g and armed.guid == g then Disarm() end
        end
    end)

    -- /wx dispel: a test of both · /wx dispel why: what it heard lately, and why each was or wasn't shown
    function ns.DispelTest()
        Add("out", { name = "Blessing of Freedom", id = 1044 }, { name = "Enemy 3", class = "PALADIN", player = true, hostile = true })
        C_Timer.After(0.7, function()
            ns.Safe("dispels", Add, "in", { name = "Ice Barrier", id = 11426 }, { name = "Enemy 2", class = "PRIEST", player = true, hostile = true })
        end)
    end
    function ns.DispelWhy()
        local P = function(t) ns.Print("|cffffd100dispels|r " .. t) end
        P("on: " .. tostring(On()) .. " · yours: " .. tostring(OnOut()) .. " · off you: " .. tostring(OnIn()))
        local n = 0
        for _ in pairs(auras.player) do n = n + 1 end
        P("your auras known: " .. n .. " · enemy casts heard (last 2 s): " .. #casts)
        if #log == 0 then P("nothing yet") end
        for _, l in ipairs(log) do P(l) end
    end
    function ns.DispelMove(on)
        if on then
            if not On() then return end
            if not fr then Build() end
            fr.moving = true
            local samples = { { "out", { name = "Blessing of Freedom", id = 1044 }, { name = "Enemy 3", class = "PALADIN", player = true, hostile = true } },
                              { "in", { name = "Ice Barrier", id = 11426 }, { name = "Enemy 2", class = "PRIEST", player = true, hostile = true } },
                              { "out", { name = "Polymorph", id = 118 }, { name = "Player 2", class = "WARRIOR", player = true } },
                              { "in", { name = "Power Word: Fortitude", id = 1243 }, { name = "Enemy 1", class = "SHAMAN", player = true, hostile = true } } }
            for i, r in ipairs(rows) do
                r.anim:Stop()
                local s = samples[i]
                if s then
                    r.text:SetText(Text(s[1], s[2], s[3]))
                    r.icon:SetTexture(IconOf(s[2].id) or "Interface\\Icons\\Spell_Holy_DispelMagic")
                    r.t = 100 - i
                    r:SetAlpha(1)
                    r:Show()
                else
                    r:Hide()
                end
            end
            Layout()
            fr:EnableMouse(true)
            fr:EnableMouseWheel(true)
            label = label or MakeLabel("WatchXDispelsLabel")
            label:Set(fr, Title())
        elseif fr then
            if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
            fr.moving = nil
            fr:EnableMouse(false)
            fr:EnableMouseWheel(false)
            if label then label:Hide() end
            for _, r in ipairs(rows) do r.anim:Stop(); r:Hide() end
        end
    end
    ns.DispelSeen = function() return log end
end)() end

-- KOS and WANTED players on the map: where they were last seen – by you, your guild or your friends – on the world map
-- (with their name) and the minimap, in their class colour, the skull for KOS, gold for a bounty; fading as it gets
-- older, gone after an hour. A sighting moves the pin at once, the map open or not. Hover: when, by whom, where they
-- usually are.
do (function()
    local pins = {}   -- key -> { world, mini }
    local shown = {}  -- the keys on the map now (tests, /wx)
    -- how long a pin stays: 10, 20 or 30 minutes (10 unless picked). One in sight is seen again (and told) every
    -- minute, so his pin stays as long as he's there.
    function ns.MapPinMinutes()
        local m = db() and tonumber(db().kosMapMin)
        return (m == 20 or m == 30) and m or 10
    end
    local function On() return db() and db().kosMap ~= false end
    local function Open(r) return r.wanted and ns.WantedState and ns.WantedState(r.wanted).open end
    local function Tip(self)
        local r = db().enemies[self.key]
        local a = r and r.seenAt
        if not a then return end
        local cr, cg, cb = ClassColor(r.class)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(r.name or self.key, cr, cg, cb)
        local tags = {}
        if ns.IsKOS(self.key, nil, r.guild) then tags[#tags + 1] = "|cffff3030KOS|r" end
        if Open(r) then tags[#tags + 1] = "|cffffa000WANTED|r " .. (ns.WantedReward(r.wanted) or "") end
        GameTooltip:AddLine(((r.level and r.level > 0) and r.level or "??") .. " " .. ClassName(r.class) .. (r.guild and ("  <" .. r.guild .. ">") or "")
            .. (#tags > 0 and ("   " .. table.concat(tags, "  ")) or ""), 1, 1, 1)
        GameTooltip:AddLine("Seen " .. ns.AgoLong(math.max(0, time() - (a.t or time()))) .. " ago"
            .. (a.by and (" by " .. (ns.IsMe(a.by) and "you" or a.by:gsub("%-", " "))) or " by you"), 1, 0.82, 0)
        GameTooltip:AddLine((a.z and (a.z .. "  ") or "") .. ("(%.1f, %.1f)"):format((a.x or 0) * 100, (a.y or 0) * 100), 0.8, 0.8, 0.8)
        local usual = ns.UsualPlaces and ns.UsualPlaces(self.key, 3) or {}
        if #usual > 0 then
            local t = {}
            for _, u in ipairs(usual) do t[#t + 1] = ns.ShortPlace(u[1]) .. " " .. u[2] .. "×" end
            GameTooltip:AddLine("Usually: " .. table.concat(t, " · "), 0.7, 0.7, 0.7, true)
        end
        if r.note then GameTooltip:AddLine("Note: " .. r.note, 1, 1, 0.6, true) end
        GameTooltip:Show()
    end
    local function Pin(mini)
        local f = CreateFrame("Button", nil, UIParent)
        local s = mini and 14 or 20
        f:SetSize(s, s)
        f.ring = f:CreateTexture(nil, "BACKGROUND")
        f.ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        f.ring:SetPoint("CENTER")
        f.ring:SetSize(s + 4, s + 4)
        f.ring:SetVertexColor(0, 0, 0, 0.85)
        f.disc = f:CreateTexture(nil, "BORDER")
        f.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        f.disc:SetAllPoints()
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetPoint("CENTER")
        f.icon:SetSize(s - 6, s - 6)
        if not mini then
            f.label = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            local lf = f.label:GetFont()
            if lf then f.label:SetFont(lf, 10, "OUTLINE") end
            f.label:SetPoint("TOP", f, "BOTTOM", 0, -1)
        end
        f:SetScript("OnEnter", Tip)
        f:SetScript("OnLeave", GameTooltip_Hide)
        return f
    end
    local function Refresh()
        local HBDP = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
        wipe(shown)
        if HBDP then
            pcall(HBDP.RemoveAllWorldMapIcons, HBDP, "WatchX-seen")
            pcall(HBDP.RemoveAllMinimapIcons, HBDP, "WatchX-seen")
        end
        if not On() then if ns.PaintMapButton then ns.PaintMapButton() end return end
        -- "Every one's last spot" (the map's WatchX button): all of them on the world map, however old (a month at
        -- most), the older the fainter; the minimap keeps to the last minutes
        local all = db().kosMapAll == true
        local now, KEEP = time(), ns.MapPinMinutes() * 60
        local LIMIT = all and 30 * 86400 or KEEP
        for key, r in pairs(db().enemies) do
            local a = r.seenAt
            if a and a.m and a.x and now - (a.t or 0) < LIMIT and (ns.IsKOS(key, nil, r.guild) or Open(r)) then
                shown[#shown + 1] = key
                if HBDP then
                    local p = pins[key] or { world = Pin(false), mini = Pin(true) }
                    pins[key] = p
                    local cr, cg, cb = ClassColor(r.class)
                    local kos = ns.IsKOS(key, nil, r.guild)
                    local secs = now - (a.t or now)
                    local age = secs / KEEP
                    for _, f in ipairs({ p.world, p.mini }) do
                        f.key = key
                        f.disc:SetVertexColor(cr, cg, cb, 1)
                        f.icon:SetTexture(kos and "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" or "Interface\\MoneyFrame\\UI-GoldIcon")
                        f:SetAlpha(secs < KEEP and (1 - 0.6 * math.min(1, age)) or 0.4)   -- (older: fainter)
                    end
                    p.world.label:SetText((r.name or key):gsub(" .*$", ""))
                    p.world.label:SetTextColor(cr, cg, cb)
                    pcall(HBDP.AddWorldMapIconMap, HBDP, "WatchX-seen", p.world, a.m, a.x, a.y, 3)
                    if secs < KEEP then pcall(HBDP.AddMinimapIconMap, HBDP, "WatchX-seen", p.mini, a.m, a.x, a.y, true, true) end
                end
            end
        end
        if ns.PaintMapButton then ns.PaintMapButton() end
    end
    -- a button of its own on the world map (a free spot by the edge; Shift-drag it elsewhere): how many are on it, and a click for what's
    -- shown – on or off, the last 10 / 20 / 30 minutes, or every one's last spot
    local mapBtn
    function ns.PaintMapButton()
        if not mapBtn then return end
        local on = On()
        mapBtn.icon:SetDesaturated(not on)
        mapBtn.count:SetText((on and #shown > 0) and #shown or "")
    end
    local function MapButton()
        if mapBtn or not WorldMapFrame then return end
        local parent = WorldMapFrame.ScrollContainer
        if type(parent) ~= "table" then parent = WorldMapFrame end   -- (the map's own area, else the whole map)
        local b = ns.StyleButton(CreateFrame("Button", "WatchXMapButton", parent))
        b:SetSize(32, 32)
        if b.SetFrameLevel and parent.GetFrameLevel then b:SetFrameLevel((parent:GetFrameLevel() or 1) + 20) end
        -- where: a free spot – the game's own and other addons' buttons sit in the corners (seen in game: on top of
        -- one, top right and then top left). Looked for each time the map opens: down the left edge, then along the
        -- bottom; the first spot no other button is on. Shift-drag it anywhere, and it stays there.
        local function Taken(x, y)
            local pl, pt = parent:GetLeft(), parent:GetTop()
            if not (pl and pt) then return false end
            local l, t = pl + x, pt + y
            local r, btm = l + 32, t - 32
            local function Any(f)
                if not (f and f.GetChildren) then return false end
                for _, c in ipairs({ f:GetChildren() }) do
                    if c ~= b and c.IsShown and c:IsShown() and c.GetLeft then
                        local cl, cr, ct, cb = c:GetLeft(), c:GetRight(), c:GetTop(), c:GetBottom()
                        if cl and cr and ct and cb and (cr - cl) <= 90 and (ct - cb) <= 90
                                and cl < r and cr > l and ct > btm and cb < t then
                            return true
                        end
                    end
                end
                return false
            end
            return Any(parent) or Any(WorldMapFrame) or Any(type(WorldMapFrame.BorderFrame) == "table" and WorldMapFrame.BorderFrame or nil)
        end
        local function Place()
            b:ClearAllPoints()
            local at = type(db().mapBtnAt) == "table" and db().mapBtnAt
            if at and tonumber(at[1]) and tonumber(at[2]) then b:SetPoint("TOPLEFT", parent, "TOPLEFT", at[1], at[2]) return end
            local h = parent:GetHeight() or 0
            local spots = {}
            for k = 0, 9 do spots[#spots + 1] = { 8, -8 - k * 38 } end                        -- down the left edge
            for k = 1, 8 do spots[#spots + 1] = { 8 + k * 38, -(math.max(80, h) - 44) } end   -- along the bottom
            for _, sp in ipairs(spots) do
                if not Taken(sp[1], sp[2]) then b:SetPoint("TOPLEFT", parent, "TOPLEFT", sp[1], sp[2]) return end
            end
            b:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -8)
        end
        Place()
        -- (the map laid out, the others' buttons in place: looked at again each time it opens)
        if WorldMapFrame.HookScript then
            WorldMapFrame:HookScript("OnShow", function() C_Timer.After(0.1, function() ns.Safe("map button", Place) end) end)
        end
        b:SetMovable(true)
        b:RegisterForDrag("LeftButton")
        b:SetScript("OnDragStart", function(self) if IsShiftKeyDown() then self.dragging = true; self:StartMoving() end end)
        b:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            local l, t, pl, pt = self:GetLeft(), self:GetTop(), parent:GetLeft(), parent:GetTop()
            if l and t and pl and pt then
                local w, h = parent:GetWidth() or 0, parent:GetHeight() or 0
                local x = math.max(0, math.min(w - 32, l - pl))
                local y = math.min(0, math.max(-(h - 32), t - pt))
                db().mapBtnAt = { math.floor(x + 0.5), math.floor(y + 0.5) }
            end
            Place()
        end)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetSize(22, 22)
        b.icon:SetPoint("CENTER")
        ns.SetIC(b.icon, ns.IC.skull)
        b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("WatchX: KOS and WANTED", 1, 0.82, 0)
            local k, w = 0, 0
            for _, key in ipairs(shown) do
                local r = db().enemies[key]
                if r and ns.IsKOS(key, nil, r.guild) then k = k + 1 else w = w + 1 end
            end
            if not On() then GameTooltip:AddLine("Off", 0.6, 0.6, 0.6)
            else
                GameTooltip:AddLine(k .. " KOS · " .. w .. " WANTED on the map", 1, 1, 1)
                GameTooltip:AddLine(db().kosMapAll and "Every one's last spot – the older, the fainter"
                    or ("Seen by you, your guild or friends the last " .. ns.MapPinMinutes() .. " minutes"), 0.7, 0.7, 0.7, true)
            end
            GameTooltip:AddLine("|cffffd100Click:|r what's shown   |cffffd100Shift-drag:|r move it", 1, 1, 1)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        b:SetScript("OnClick", function(self)
            local d = db()
            local CHECK, NONE = "|TInterface\\Buttons\\UI-CheckBox-Check:14:14|t ", "|T:14:14|t "
            local function Mark(on) return on and CHECK or NONE end
            local function Set(f) return function() f(); GameTooltip_Hide(); ns.RefreshSeenPins() end end
            local all, m = d.kosMapAll == true, ns.MapPinMinutes()
            ns.ShowMenu(self, "WatchX on the map", {
                { Mark(On()) .. "KOS and WANTED on the map", Set(function() d.kosMap = (not On()) and nil or false end) },
                { Mark(not all and m == 10) .. "Seen the last 10 minutes", Set(function() d.kosMapAll, d.kosMapMin = nil, nil; d.kosMap = nil end) },
                { Mark(not all and m == 20) .. "Seen the last 20 minutes", Set(function() d.kosMapAll, d.kosMapMin = nil, 20; d.kosMap = nil end) },
                { Mark(not all and m == 30) .. "Seen the last 30 minutes", Set(function() d.kosMapAll, d.kosMapMin = nil, 30; d.kosMap = nil end) },
                { Mark(all) .. "Every one's last spot", Set(function() d.kosMapAll = true; d.kosMap = nil end) },
            })
        end)
        mapBtn = b
        ns.PaintMapButton()
    end
    ns.MapButton = MapButton
    function ns.SeenPins() return shown end
    function ns.RefreshSeenPins() ns.Safe("map pins", Refresh) end
    local queued
    function ns.SeenPinsChanged()
        if queued then return end
        queued = true
        C_Timer.After(0.5, function() queued = nil; ns.Safe("map pins", Refresh) end)
    end
    -- older ones fade and go: looked at once a minute (a timer – nothing each frame)
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(60, function() if #shown > 0 then ns.Safe("map pins", Refresh) end end) end
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function()
        ns.Safe("map button", MapButton)
        C_Timer.After(3, ns.RefreshSeenPins)
    end)
end)() end

-- Class procs: big text and the spell's icon mid-screen when one of your class's procs is up – an ability that only
-- works now (Overpower, Revenge, Riposte …), a buff (Missile Barrage, Fingers of Frost, Clearcasting, Shadow Trance …),
-- Freeze on your target – with what to press under it (Ice Lance), and anything the game lights up itself.
-- Asked when the game says something changed, and 4 times a second in a fight (not every frame). It fades with the
-- game's own animation. Moves with Unlock bars.
do (function()
    local fr
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local function On() return db() and db().procs ~= false end
    -- Forever's procs per class (as SpellActivationOverlay knows them, Nov 2026):
    --   use    – an ability the game says is usable only now (and off its cooldown): spell name
    --   buff   – a buff on you, asked by spell ID (works in a fight); stacks: shown from that many on
    --   debuff – on your target (Freeze), by spell ID
    -- press: what to use it on (a line under the name)
    -- frozen targets (Ice Lance shatters them): Frost Nova, Frostbite (the talent that freezes now and then), the
    -- Water Elemental's Freeze, a Freezing Trap, Deep Freeze … – one entry; the icon is the one that's on
    local FROZEN = { 122, 865, 6131, 10230, 27088, 42917, 33395, 12494, 3355, 14308, 14309, 55080, 44572, 428739 }
    local PROCS = {
        WARRIOR = {
            { "use", "Overpower" }, { "use", "Revenge" }, { "use", "Execute" }, { "use", "Victory Rush" },
            { "buff", "Bloodthrill", { 1289681 }, press = "Overpower" },
        },
        ROGUE = {
            { "use", "Riposte" }, { "use", "Shank" },
            { "buff", "Remorseless Attacks", { 14143, 14149 } },
            { "buff", "Cutthroat", { 462707 }, press = "Ambush" },
        },
        HUNTER = {
            { "use", "Counterattack" }, { "use", "Mongoose Bite" },
            { "buff", "Rapid Killing", { 415407 } }, { "buff", "Quick Shots", { 6150 } },
            { "buff", "Revelation", { 1323410 } },
        },
        MAGE = {
            { "buff", "Missile Barrage", { 400589 }, press = "Arcane Missiles" },
            { "buff", "Clearcasting", { 12536 } },
            { "buff", "Heating Up", { 400625 }, stacks = 3 },
            { "buff", "Fingers of Frost", { 400670 }, press = "Ice Lance" },
            { "debuff", "Frost Nova / Freeze", FROZEN, press = "Ice Lance", icon = 122, tex = "Interface\\Icons\\Spell_Frost_FrostNova",
                names = { "Frost Nova", "Frostbite", "Freeze" } },
            { "buff", "Revelation", { 1248808 } },
        },
        PALADIN = {
            { "use", "Hammer of Wrath" }, { "use", "Exorcism", undead = true },
            { "buff", "Infusion of Light", { 53672, 437063 } },
            { "buff", "Unsealed Wrath", { 1311703, 1311701, 1311704, 1311705, 1328198, 1328206 }, stacks = 3 },
            { "buff", "Revelation", { 1323419 } },
        },
        PRIEST = {
            { "buff", "Focused Casting", { 27828 } }, { "buff", "Searing Light", { 1284536 } },
            { "buff", "Revelation", { 1323377 } },
        },
        SHAMAN = {
            { "buff", "Clearcasting", { 16246 } },
            { "buff", "Maelstrom Weapon", { 408505 }, stacks = 5 },
            { "buff", "Revelation", { 1323418 } },
        },
        WARLOCK = {
            { "buff", "Shadow Trance", { 17941 }, press = "Shadow Bolt" },
            { "buff", "Decimation", { 440873 }, press = "Soul Fire" },
            { "buff", "Revelation", { 1323392 } },
        },
        DRUID = {
            { "buff", "Clearcasting", { 16870 } }, { "buff", "Eclipse", { 408255, 441260 } },
            { "buff", "Nature's Grace", { 16886 } },
            { "buff", "Revelation", { 1323400 } },
        },
    }
    local function Class() local _, c = UnitClass("player"); return c end
    local function Known(name)
        local f = C_Spell and C_Spell.GetSpellInfo
        if f then local ok, i = pcall(f, name); return ok and i ~= nil end
        if GetSpellInfo then local ok, n = pcall(GetSpellInfo, name); return ok and n ~= nil end
        return false
    end
    -- true / false, nil: can't tell (hidden)
    local function Usable(name)
        local f = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
        if not f then return nil end
        local ok, u = pcall(f, name)
        if not ok then return nil end
        u = Plain(u)
        if u == nil then return nil end
        return u and true or false
    end
    local function Held(unit, id) return ns.AuraHeld(unit, id) end
    local function Fighting() return InCombatLockdown and InCombatLockdown() and true or false end
    -- a buff of these IDs on you: true / false / nil (can't ask); with stacks: only from that many on (if the game
    -- hides the count, the buff being there is enough)
    local function HasBuff(ids, stacks)
        local f = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
        if type(f) ~= "function" then return nil end
        for _, id in ipairs(ids) do
            local ok, a = pcall(f, id)
            if not ok then a = nil end
            local n
            if a ~= nil then
                n = type(a) == "table" and tonumber(Plain(a.applications)) or nil
            elseif not Fighting() and ok then
                ns.AuraForget("player", id)   -- (out of a fight its answer is true: not there)
            end
            local h = a == nil and Held("player", id)
            if h then n = h.count end
            if a ~= nil or h then
                if not stacks or not n or n >= stacks then return true, n end
                return false
            end
        end
        return false
    end
    -- on your target (any of these IDs; its debuffs, or with "HELPFUL" its buffs)
    local function TargetHas(ids, filter)
        for _, id in ipairs(ids) do if Held("target", id) then return true, id end end   -- (the game's news, in a fight)
        filter = filter or "HARMFUL"
        local A = C_UnitAuras
        if not A then return nil end
        if A.GetUnitAuraInstanceIDs then
            for _, id in ipairs(ids) do
                local ok, list = pcall(A.GetUnitAuraInstanceIDs, "target", filter, id)
                if ok and type(list) == "table" and #list > 0 then return true, id end
            end
            return false
        end
        if not A.GetAuraDataByIndex then return nil end
        local want = {}
        for _, id in ipairs(ids) do want[id] = true end
        for i = 1, 40 do
            local ok, a = pcall(A.GetAuraDataByIndex, "target", i, filter)
            if not ok or type(a) ~= "table" then break end
            local id = Plain(a.spellId)
            if id == nil and a.spellId ~= nil then return nil end   -- (hidden)
            if want[id] then return true, id end
        end
        return false
    end
    -- on its own cooldown (not just the global one)? nil: can't tell
    local function Cooling(name)
        local f = C_Spell and C_Spell.GetSpellCooldown
        if not f then return nil end
        local ok, c = pcall(f, name)
        if not ok or type(c) ~= "table" then return nil end
        local active, gcd = Plain(c.isActive), Plain(c.isOnGCD)
        if active == nil then
            local start, dur = tonumber(Plain(c.startTime)), tonumber(Plain(c.duration))
            if not (start and dur) then return nil end
            active = start > 0 and dur > 1.6
        end
        return active == true and gcd ~= true
    end
    local function Icon(what)
        local f = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
        if not f then return nil end
        local ok, t = pcall(f, what)
        return ok and Plain(t) or nil
    end
    -- an entry's icon: by its spell, its name (one you know), any of its IDs, else its own picture (Forever's IDs
    -- aren't always the classic ones: Frost Nova's 122 gave none, seen in game)
    local function EntryIcon(w)
        local t = (w.icon and Icon(w.icon)) or Icon(w.name)
        if not t then for _, id in ipairs(w.ids or {}) do t = Icon(id); if t then break end end end
        return t or w.tex
    end
    -- One icon per proc that's up (two at once – Fingers of Frost and Missile Barrage – both show), each staying while
    -- it's up, with its stacks on it. Two spots you place yourself (each proc or buff goes to the one you pick); in
    -- each they line up the way you pick – out from the middle, right, left, down or up – in the order they came (or
    -- newest first), or one at a time. WoW Forever's gold edge, a soft shadow, a quiet light that breathes; pops in.
    local SIZE = 52
    local SlideIn, InGroup
    local SPOTS = {
        -- spot 1 to the right of you, lining up downwards; spot 2 above you, from the middle out
        { name = "WatchXProc",  point = "procPoint",  scale = "procScale",  grow = "procGrow",  growDef = "down", def = { "CENTER", "CENTER", 220, 40 } },
        { name = "WatchXProc2", point = "procPoint2", scale = "procScale2", grow = "procGrow2", growDef = "center", def = { "CENTER", "CENTER", 0, 160 } },
    }
    local frames, slots, active = {}, { {}, {} }, {}   -- active: { key, name, icon, press, count, spot } as they came up
    local function SpotOf(name)
        local t = type(db().procSpot) == "table" and db().procSpot
        return (t and t[name] == 2) and 2 or 1
    end
    local function Uses2()
        local t = db().procSpot
        if type(t) == "table" then for _, v in pairs(t) do if v == 2 then return true end end end
        return false
    end
    local function Build(s)
        local S = SPOTS[s]
        local f = CreateFrame("Frame", S.name, UIParent)
        f:SetSize(SIZE + 12, SIZE + 12)
        f:SetFrameStrata("HIGH")
        f:SetClampedToScreen(true)
        f:SetMovable(true)
        f:SetScale(ClampScale(db()[S.scale]))
        LoadPoint(f, S.point, S.def)
        f.bg = f:CreateTexture(nil, "BACKGROUND")   -- only while unlocked: something to grab
        f.bg:SetAllPoints()
        f.bg:SetColorTexture(0, 0, 0, 0.45)
        f.bg:Hide()
        f.tag = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")   -- (unlocked: which spot)
        f.tag:SetPoint("BOTTOM", f, "TOP", 0, 3)
        f.tag:SetText("Procs – spot " .. s)
        f.tag:Hide()
        f:RegisterForDrag("LeftButton")
        ns.MoveHover(f)
        f:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        f:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end
            SavePoint(self, S.point)
        end)
        f:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, S.scale, delta)
            SavePoint(self, S.point)
        end)
        f:EnableMouse(false)
        f:Hide()
        frames[s] = f
        if s == 1 then fr = f end
        return f
    end
    local function Frame(s) return frames[s] or Build(s) end
    -- the slide-in on a frame: two steps of one group – put a little way off (at once), then glide home while it fades
    -- in and settles from a touch bigger. Where from: the way its spot grows (from below in the middle).
    local function SlideFrom(s)
        local grow = db()[SPOTS[s or 1].grow] or SPOTS[s or 1].growDef
        if grow == "right" then return 14, 0 elseif grow == "left" then return -14, 0
        elseif grow == "up" then return 0, 14 end
        return 0, -14
    end
    function SlideIn(f, s)
        local g = f:CreateAnimationGroup()
        local sx, sy = SlideFrom(s)
        local t0 = g:CreateAnimation("Translation"); t0:SetOffset(sx, sy); t0:SetDuration(0); t0:SetOrder(1)
        local a0 = g:CreateAnimation("Alpha"); a0:SetFromAlpha(0); a0:SetToAlpha(0); a0:SetDuration(0); a0:SetOrder(1)
        local t1 = g:CreateAnimation("Translation"); t1:SetOffset(-sx, -sy); t1:SetDuration(0.26); t1:SetOrder(2)
        if t1.SetSmoothing then t1:SetSmoothing("OUT") end
        local a1 = g:CreateAnimation("Alpha"); a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.22); a1:SetOrder(2)
        local sc = g:CreateAnimation("Scale"); sc:SetDuration(0.26); sc:SetOrder(2)
        if sc.SetScaleFrom then sc:SetScaleFrom(1.18, 1.18); sc:SetScaleTo(1, 1) elseif sc.SetScale then sc:SetScale(0.85, 0.85) end
        if sc.SetOrigin then sc:SetOrigin("CENTER", 0, 0) end
        if sc.SetSmoothing then sc:SetSmoothing("OUT") end
        g.t0, g.t1, g.a1 = t0, t1, a1
        return g
    end
    -- (the old way's icons: the slide's direction and the fade's end kept up with the page)
    local function SlideTo(g, s, alpha)
        if not (g and g.t0) then return end
        local sx, sy = SlideFrom(s)
        g.t0:SetOffset(sx, sy); g.t1:SetOffset(-sx, -sy)
        g.a1:SetToAlpha(alpha or 1)
    end
    local function Dress(f, passive)   -- (passive: inside the game's own slot – it won't let WatchX hook it)
        -- WatchX's look: the icon on a black back (no shade round it – it showed as a dark square), WoW Forever's gold
        -- edge (like the eating and rebuff icons), a quiet gold light inside that breathes, and a faint halo round it
        f.shadow = f:CreateTexture(nil, "BACKGROUND", nil, -2)
        f.shadow:SetAllPoints()
        f.shadow:SetColorTexture(0, 0, 0, 1)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetAllPoints()
        f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)   -- the halo
        f.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        f.glow:SetBlendMode("ADD")
        f.glow:SetVertexColor(EDGE[1] + 0.15, EDGE[2] + 0.12, EDGE[3], 0.55)
        f.glow:SetPoint("CENTER")
        f.glow:SetSize(SIZE * 1.75, SIZE * 1.75)
        f.glow2 = f:CreateTexture(nil, "ARTWORK", nil, 2)      -- the light inside
        f.glow2:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        f.glow2:SetBlendMode("ADD")
        f.glow2:SetVertexColor(1, 0.85, 0.4, 0.6)
        f.glow2:SetAllPoints()
        f.edge = CreateFrame("Frame", nil, f)
        f.edge:SetPoint("TOPLEFT", -5, 5); f.edge:SetPoint("BOTTOMRIGHT", 5, -5)
        f.edge:SetFrameLevel(f:GetFrameLevel() + 2)
        if Backdrop(f.edge, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14 }) then
            f.edge:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
        end
        f.pulses = {}
        for k, g in ipairs({ f.glow, f.glow2 }) do   -- a slow breath (the game's animation)
            local ag = g:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(1); a:SetToAlpha(k == 1 and 0.4 or 0.25)
            a:SetDuration(0.8)
            a:SetSmoothing("IN_OUT")
            f.pulses[#f.pulses + 1] = ag
        end
        f.count = f.edge:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
        local cf = f.count:GetFont()
        if cf then f.count:SetFont(cf, 18, "OUTLINE") end
        f.count:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 4)
        f.count:SetTextColor(1, 0.95, 0.8)
        f.count:SetShadowColor(0, 0, 0, 1); f.count:SetShadowOffset(1, -1)
        f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        local nf = f.name:GetFont()
        if nf then f.name:SetFont(nf, 12, "OUTLINE") end
        f.name:SetPoint("TOP", f, "BOTTOM", 0, -9)
        f.name:SetTextColor(1, 0.82, 0)
        f.press = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.press:SetPoint("TOP", f.name, "BOTTOM", 0, -2)
        f.press:SetTextColor(0.6, 0.9, 1)
        -- slides in: from a little way off, fading in and settling from a touch bigger (the game's animation)
        f.pop = SlideIn(f)
        -- its place in the line, on the examples (1, 2, 3)
        f.order = f.edge:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        local of = f.order:GetFont()
        if of then f.order:SetFont(of, 16, "OUTLINE") end
        f.order:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -3)
        f.order:SetTextColor(1, 0.82, 0)
        f.order:Hide()
        if not passive then f:HookScript("OnHide", function() for _, g in ipairs(f.pulses) do g:Stop() end end) end
        return f
    end
    local function Slot(s, i)
        if slots[s][i] then return slots[s][i] end
        local f = CreateFrame("Frame", nil, Frame(s))
        f:SetSize(SIZE, SIZE)
        Dress(f)
        slots[s][i] = f
        return f
    end
    -- how see-through they are (a little, as standard)
    local function Alpha() return math.max(0.2, math.min(1, tonumber(db().procAlpha) or 0.85)) end
    -- how far apart (close as standard; below 0 their gold edges overlap)
    local function Gap() return math.max(-8, math.min(80, tonumber(db().procGap) or 8)) end
    -- the time left on them: "num" the seconds, "sweep" a dark sweep, "both", "off"
    local function TimeMode()
        local v = db().procTime
        if v == "num" or v == "sweep" or v == "both" or v == "off" then return v end
        return v == false and "off" or "num"
    end
    -- lay the icons out: each spot its own way (the spot's box stays where you put it; the icons line up from it)
    local function Paint()
        local d = db()
        local text, lit = d.procText == true, d.procGlow ~= false
        local size = math.max(28, math.min(96, tonumber(d.procSize) or SIZE))
        local gap = Gap()
        for s = 1, 2 do
            local list = {}
            for _, e in ipairs(active) do if (e.spot or SpotOf(e.name)) == s then list[#list + 1] = e end end
            if d.procOne and #list > 1 then list = { list[#list] } end   -- one at a time: the newest
            if d.procOrder == "first" then
                local r = {}
                for i = #list, 1, -1 do r[#r + 1] = list[i] end
                list = r
            end
            local need = #list > 0 or (moving and On() and (s == 1 or Uses2())) or (ns.ProcBoxes and ns.ProcBoxes(s))
            if need or frames[s] then
                local box = Frame(s)
                box:SetSize(size + 12, size + 12)
                local grow = d[SPOTS[s].grow] or SPOTS[s].growDef
                local across = grow ~= "down" and grow ~= "up"
                local step = size + gap + (text and (across and 40 or 30) or 0)
                local n = #list
                for i = 1, math.max(n, #slots[s]) do
                    local e = list[i]
                    if e then
                        local f = e.box or Slot(s, i)   -- (the game's own slot for it, when it shows it itself)
                        if e.box and slots[s][i] then slots[s][i]:Hide(); slots[s][i].key = nil end
                        local k, x, y = i - 1, 0, 0
                        if grow == "right" then x = k * step
                        elseif grow == "left" then x = -k * step
                        elseif grow == "down" then y = -k * step
                        elseif grow == "up" then y = k * step
                        else x = (k - (n - 1) / 2) * step end
                        f:ClearAllPoints()
                        f:SetPoint("CENTER", box, "CENTER", x, y)
                        f:SetSize(size, size)
                        f.glow:SetSize(size * 1.75, size * 1.75)
                        f.key = e.key
                        f.icon:SetTexture(e.icon or Icon(e.name) or "Interface\\Icons\\INV_Misc_QuestionMark")
                        f.count:SetText((e.count and e.count > 1) and tostring(e.count) or "")
                        f.name:SetText(e.name); f.name:SetShown(text)
                        f.press:SetText(e.press and ("» " .. e.press) or ""); f.press:SetShown(text)
                        f.glow:SetShown(lit); f.glow2:SetShown(lit)
                        f:SetAlpha(Alpha())
                        f.order:SetText(e.order and tostring(e.order) or ""); f.order:SetShown(e.order ~= nil)
                        SlideTo(f.pop, s, Alpha())
                        if not e.box then f:Show() end   -- (the game shows its own while the buff is on)
                        for _, g in ipairs(f.pulses) do if lit and not g:IsPlaying() then g:Play() elseif not lit then g:Stop() end end
                    elseif slots[s][i] then
                        slots[s][i]:Hide()
                        slots[s][i].key = nil
                    end
                end
                box:SetShown(need)
            end
        end
    end
    ns.ProcLayout = function()
        if frames[1] or #active > 0 then Paint() end
        if ns.ProcBoxLook then ns.Safe("procs", ns.ProcBoxLook) end   -- (the game's slots: the new look too)
    end
    ns.ProcSlot = function(i, s) return slots[s or 1][i] end
    local function Find(key) for i, e in ipairs(active) do if e.key == key then return i, e end end end
    -- up: added (with a pop, and the sound when it's new) or its stacks updated
    -- (order: its number, on the examples · slide: slide in even when quiet – the examples, no sound)
    local function Show(key, name, icon, press, count, quiet, spot, box, order, slide)
        local _, e = Find(key)
        if e then
            if e.count ~= count then e.count = count; Paint() end
            return
        end
        active[#active + 1] = { key = key, name = name, icon = icon, press = press, count = count, spot = spot, box = box, order = order }
        Paint()
        if not quiet or slide then
            for s = 1, 2 do for _, f in ipairs(slots[s]) do
                if f.key == key and f:IsShown() then f.pop:Stop(); f.pop:Play() end
            end end
            if box and box.pop then box.pop:Stop(); box.pop:Play() end
        end
        if not quiet then
            local snd = ns.SoundChoice("proc")
            if snd ~= "off" then ns.PlayChoice(snd) end
        end
    end
    local function Drop(key)
        local i = Find(key)
        if i then table.remove(active, i); Paint() end
    end
    local function Clear() if #active > 0 then active = {}; Paint() end end
    ns.ProcActive = function(s)
        local t = {}
        for _, e in ipairs(active) do if not s or (e.spot or SpotOf(e.name)) == s then t[#t + 1] = e.name end end
        return t
    end
    function ns.ProcCount(name) for _, e in ipairs(active) do if e.name == name then return e.count end end end
    -- your own buffs (added on the page): asked by spell ID (works in a fight); by name out of a fight, and the IDs
    -- found that way are kept – so the next fight knows them too
    local function OwnList() return type(db().procCustom) == "table" and db().procCustom or {} end
    local function ByName(unit, name, filter)
        local f = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
        if type(f) ~= "function" then return nil end
        local ok, a = pcall(f, unit, name, filter)
        if ok and type(a) == "table" then return a end
    end
    local function Learn(c, a)
        local id = tonumber(Plain(a.spellId))
        if not id then return end
        c.ids = type(c.ids) == "table" and c.ids or {}
        for _, x in ipairs(c.ids) do if x == id then return end end
        c.ids[#c.ids + 1] = id
    end
    local function OwnCheck(c)
        local ids = type(c.ids) == "table" and c.ids or {}
        if c.target then
            local v = #ids > 0 and (TargetHas(ids, "HARMFUL") or TargetHas(ids, "HELPFUL")) or false
            if v then return true end
            local a = ByName("target", c.name, "HARMFUL") or ByName("target", c.name, "HELPFUL")
            if a then Learn(c, a); return true end
            return v
        end
        local v, n = false, nil
        if #ids > 0 then v, n = HasBuff(ids) end
        if v then return true, n end
        local a = ByName("player", c.name, "HELPFUL")
        if a then Learn(c, a); return true, tonumber(Plain(a.applications)) end
        return v
    end
    -- a proc lasts seconds (Overpower 5, Clearcasting 15): a buff on you that lasts over a minute (Battle Shout, Arcane
    -- Intellect, Ice Armor …) is an ordinary buff, not a proc – even when the game lights its button up (when it runs
    -- out, too). Every buff of yours over a minute seen out of a fight is remembered (saved), so it never shows.
    local function LongSet()
        if type(db().procLong) ~= "table" then db().procLong = {} end
        return db().procLong
    end
    local function LearnLong()
        local A = C_UnitAuras
        if not (A and A.GetAuraDataByIndex) or (InCombatLockdown and InCombatLockdown()) then return end
        local long = LongSet()
        for i = 1, 40 do
            local ok, a = pcall(A.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok or type(a) ~= "table" then break end
            local d, n, id = tonumber(Plain(a.duration)), Plain(a.name), tonumber(Plain(a.spellId))
            if d and d >= 30 then   -- (how long it lasts: a proc from the list is only left out over a minute)
                if type(n) == "string" then long[n] = d end
                if id then long[id] = d end
            end
        end
    end
    local ORDINARY = {   -- (known from the start: the long self-buffs whose buttons the game may light up)
        ["Battle Shout"] = true, ["Commanding Shout"] = true, ["Ice Armor"] = true, ["Frost Armor"] = true,
        ["Mage Armor"] = true, ["Molten Armor"] = true, ["Arcane Intellect"] = true, ["Arcane Brilliance"] = true,
        ["Demon Skin"] = true, ["Demon Armor"] = true, ["Fel Armor"] = true, ["Inner Fire"] = true,
        ["Power Word: Fortitude"] = true, ["Prayer of Fortitude"] = true, ["Mark of the Wild"] = true,
        ["Gift of the Wild"] = true, ["Thorns"] = true, ["Lightning Shield"] = true, ["Water Shield"] = true,
        ["Blessing of Might"] = true, ["Blessing of Wisdom"] = true, ["Blessing of Kings"] = true,
        ["Righteous Fury"] = true, ["Trueshot Aura"] = true, ["Amplify Magic"] = true, ["Dampen Magic"] = true,
        -- shields and the like: lit up in a fight, but nothing that procced
        ["Mana Shield"] = true, ["Ice Barrier"] = true, ["Frost Ward"] = true, ["Fire Ward"] = true,
        ["Power Word: Shield"] = true, ["Sacrifice"] = true, ["Shadow Ward"] = true, ["Ice Block"] = true,
        ["Evocation"] = true, ["Bloodrage"] = true, ["Berserker Rage"] = true, ["Divine Shield"] = true,
    }
    -- over `over` seconds (a minute if not said); remembered ones too (true: saved by an older WatchX, over a minute)
    local function LongBuff(name, id, over)
        over = over or 60
        local long = LongSet()
        local function Past(v) return v == true or (type(v) == "number" and v > over) end
        if ORDINARY[name] or Past(long[name]) or (id and Past(long[id])) then return true end
        local a
        local f = C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID
        if id and type(f) == "function" then
            local ok, x = pcall(f, id)
            if ok and type(x) == "table" then a = x end
        end
        a = a or ByName("player", name, "HELPFUL")
        local d = a and tonumber(Plain(a.duration))
        if d and d >= 30 then
            long[name] = d
            if id then long[id] = d end
        end
        return d ~= nil and d > over
    end
    -- what's watched: your class's procs and your own buffs: { key, name, check() -> up (true/false/nil), stacks;
    -- icon, press }
    local watch, watchClass
    local state, primed = {}, false
    -- its IDs and Forever's own: the ones learnt in the game (seen out of a fight), and for a spell of yours on the
    -- target (Frost Nova) the one in your spellbook – Forever's aren't always the classic ones
    local function MoreIds(n, ids, mine, names)
        local all, has = {}, {}
        local function add(x) x = tonumber(x); if x and not has[x] then has[x] = true; all[#all + 1] = x end end
        for _, x in ipairs(ids) do add(x) end
        local learnt = type(db().procIds) == "table" and db().procIds[n]
        if type(learnt) == "table" then for _, x in ipairs(learnt) do add(x) end end
        if mine and C_Spell and C_Spell.GetSpellInfo then
            for _, nm in ipairs(names or { n }) do
                local ok, i = pcall(C_Spell.GetSpellInfo, nm)
                local id = ok and type(i) == "table" and Plain(i.spellID)
                if type(id) == "number" and Plain(i.name) == nm then add(id) end
            end
        end
        return all
    end
    -- (the freezes were two entries for a while: what you set for them carried over to the one)
    local function OneFrozen()
        local d, new = db(), "Frost Nova / Freeze"
        for _, k in ipairs({ "procSpot", "procOff" }) do
            local t = d[k]
            if type(t) == "table" and t[new] == nil then t[new] = t["Frost Nova"] or t["Frostbite / Freeze"] or t["Freeze"] end
        end
        local ids = d.procIds
        if type(ids) == "table" and ids[new] == nil and type(ids["Frost Nova"]) == "table" then ids[new] = ids["Frost Nova"] end
    end
    local function Watch()
        local c = Class()
        if watch and watchClass == c then return watch end
        watch, watchClass = {}, c
        state, primed = {}, false   -- (a new list: what's up already isn't shouted)
        for _, p in ipairs(PROCS[c] or {}) do
            local kind, n, ids = p[1], p[2], p[3]
            local w = { key = kind .. n, name = n, press = p.press, tex = p.tex, names = p.names }
            if kind == "use" then
                w.reactive = true
                w.check = function()
                    if p.undead then   -- (Exorcism: demons and undead only)
                        local t = Plain(UnitCreatureType and UnitCreatureType("target"))
                        if t and t ~= "Demon" and t ~= "Undead" then return false end
                    end
                    local u = Usable(n)
                    if u and Cooling(n) == true then return false end
                    return u
                end
            elseif kind == "buff" then
                ids = MoreIds(n, ids)
                w.icon = ids[1]
                w.ids, w.stacks = ids, p.stacks
                w.check = function()
                    local v, cnt = HasBuff(ids, p.stacks)
                    if v and LongBuff(n, ids[1]) then return false end
                    return v, cnt
                end
            else
                if p.names then OneFrozen() end
                ids = MoreIds(n, ids, true, p.names)
                w.reactive, w.aura, w.icon, w.ids = true, true, p.icon or ids[1], ids
                -- (which one's on: its own icon out of a fight)
                w.check = function() local v, id = TargetHas(ids); w.onId = v and id or nil; return v end
            end
            watch[#watch + 1] = w
        end
        for _, own in ipairs(OwnList()) do
            if type(own) == "table" and type(own.name) == "string" then
                local ids = type(own.ids) == "table" and own.ids or {}
                watch[#watch + 1] = { key = "own" .. own.name, name = own.name, own = own, aura = own.target or nil,
                    icon = ids[1] or own.name, ids = #ids > 0 and ids or nil, check = function() return OwnCheck(own) end }
            end
        end
        return watch
    end
    -- In a fight Forever hides your buffs from addons – the game still shows them itself, in its AuraContainer (as
    -- SpellActivationOverlay and ForeverAuras do). Each spot gets one of the game's aura groups for your procs, and one
    -- for Frost Nova / Freeze on your target: the game puts up a button for each one that's on – with its own icon,
    -- close together the way the spot grows – and WatchX dresses each in its look, the game writing its stacks and
    -- time left on it. WatchX can't see them (secret) and doesn't need to.
    -- On unless switched off (/wx procs fight, or the tick on the page).
    local BOX = { boxes = {}, groups = {}, buttons = {} }   -- boxes / groups: unit .. spot -> container / { key, on }
    local GROUP = "procs"
    local boxReady
    function ns.ProcSlotsOn(v)
        if v ~= nil then db().procSlots = v and true or false end
        return db().procSlots ~= false
    end
    local function BoxReady()
        if not ns.ProcSlotsOn() then return false end
        if boxReady ~= nil then return boxReady end
        if not (C_Secrets and C_Secrets.GetSpellAuraSecrecy) then return false end   -- (asked again: not yet loaded)
        boxReady = false
        local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
        if load then
            local ok, loaded, why = pcall(load, "Blizzard_AuraContainer")
            if not ok or (not loaded and why ~= "ALREADY_LOADED") then BOX.why = "Blizzard_AuraContainer: " .. tostring(why or loaded) return false end
        end
        boxReady = true
        return true
    end
    local function Box(unit, s)
        local k = unit .. s
        if BOX.boxes[k] ~= nil then return BOX.boxes[k] end
        local ok, c = pcall(CreateFrame, "AuraContainer", nil, Frame(s), "CustomAuraContainerTemplate")
        if not ok or type(c) ~= "table" or type(c.AddAuraGroup) ~= "function" then
            BOX.why = "the container: " .. (ok and "no aura groups" or tostring(c))
            BOX.boxes[k] = false
            return false
        end
        pcall(c.SetUnit, c, unit)
        if CustomAuraContainerAuraProcessingPolicy then   -- (as ForeverAuras sets it)
            pcall(c.SetAuraProcessingPolicy, c, CustomAuraContainerAuraProcessingPolicy.None)
        end
        pcall(c.SetEnabled, c, true)
        BOX.boxes[k] = c
        return c
    end
    function ns.ProcBoxes(s)
        for k, g in pairs(BOX.groups) do if g.on and k:sub(-1) == tostring(s) then return true end end
        return false
    end
    local function Sizes()
        local d = db()
        return math.max(28, math.min(96, tonumber(d.procSize) or SIZE)), Gap()
    end
    -- the group's flow: from the spot's middle the way it grows (or centred on it); the target's after yours
    local function BoxLayout(c, s, unit)
        local d = db()
        local size, gap = Sizes()
        local grow = d[SPOTS[s].grow] or SPOTS[s].growDef
        local vertical = grow == "down" or grow == "up"
        local AU = AnchorUtil
        if AU and AU.FlowLayoutAxis and AU.FlowDirection then
            pcall(function()
                c:SetFlowLayoutAxis(vertical and AU.FlowLayoutAxis.Vertical or AU.FlowLayoutAxis.Horizontal)
                c:SetFlowLayoutAnchorPoint(grow == "left" and "TOPRIGHT" or grow == "up" and "BOTTOMLEFT" or "TOPLEFT")
                c:SetFlowLayoutGrowthDirection(grow == "left" and AU.FlowDirection.Left or AU.FlowDirection.Right,
                    grow == "up" and AU.FlowDirection.Up or AU.FlowDirection.Down)
            end)
        end
        pcall(c.SetAuraGroupLayout, c, GROUP, { elementWidth = size, elementHeight = size, elementSpacing = gap, lineSpacing = gap })
        pcall(c.SetAuraGroupMaxFrameCount, c, GROUP, d.procOne and 1 or 6)
        pcall(function()
            local box, h = Frame(s), size / 2
            local mine = unit == "target" and BOX.boxes["player" .. s]
            c:ClearAllPoints()
            if mine then   -- (after yours, the way it grows)
                if grow == "left" then c:SetPoint("TOPRIGHT", mine, "TOPLEFT", -gap, 0)
                elseif grow == "down" then c:SetPoint("TOPLEFT", mine, "BOTTOMLEFT", 0, -gap)
                elseif grow == "up" then c:SetPoint("BOTTOMLEFT", mine, "TOPLEFT", 0, gap)
                else c:SetPoint("TOPLEFT", mine, "TOPRIGHT", gap, 0) end
            elseif grow == "right" or grow == "down" then c:SetPoint("TOPLEFT", box, "CENTER", -h, h)
            elseif grow == "left" then c:SetPoint("TOPRIGHT", box, "CENTER", h, h)
            elseif grow == "up" then c:SetPoint("BOTTOMLEFT", box, "CENTER", -h, -h)
            else c:SetPoint("CENTER", box, "CENTER", 0, 0) end
        end)
        pcall(c.SetAlpha, c, Alpha())
    end
    -- one of the game's buttons, dressed: its own icon (the game sets it), WatchX's gold edge and quiet light, the
    -- stacks and time left the game writes, a dark sweep if wanted, the spell's name if wanted
    local function BoxLook(e)
        local d = db()
        local size = Sizes()
        local mode, lit, text = TimeMode(), d.procGlow ~= false, d.procText == true
        local f = e.face
        pcall(e.b.SetSize, e.b, size, size)
        local tf = f.name:GetFont()
        if tf then pcall(f.time.SetFont, f.time, tf, math.max(11, math.floor(size * 0.36 + 0.5)), "OUTLINE") end
        f.time:SetShown(mode == "num" or mode == "both")
        pcall(e.cd.SetDrawSwipe, e.cd, mode == "sweep" or mode == "both")
        f.glow2:SetShown(lit)
        if not e.gamePlays then   -- (the game plays its light while it's shown – else WatchX starts it once)
            for _, g in ipairs(f.pulses) do if lit then pcall(g.Play, g) else pcall(g.Stop, g) end end
        end
        f.name:SetShown(text)
    end
    local function BoxButton(b, s)
        if type(b) ~= "table" or b.wxDressed then return end
        b.wxDressed = true
        pcall(b.EnableMouse, b, false)
        local face = CreateFrame("Frame", nil, b)
        face:SetAllPoints(b)
        Dress(face, true)
        face.glow:Hide()   -- (no halo over the icon: it would sit on top of it here)
        face.press:Hide()
        -- the icon: WatchX's own texture, the game drawing the proc's icon in it (its buttons come without one – as
        -- ForeverAuras binds its icon; seen in game: just the empty frames)
        face.icon:SetTexture(nil)
        if b.SetIcon and not pcall(b.SetIcon, b, face.icon) then BOX.why = "the icon: the game wouldn't draw it" end
        -- the sweep: the game's own timer over the icon, under the edge and numbers
        local cd = CreateFrame("Cooldown", nil, face, "CooldownFrameTemplate")
        cd:SetAllPoints(b)
        pcall(cd.SetReverse, cd, true)
        pcall(cd.SetDrawEdge, cd, false)
        pcall(cd.SetDrawBling, cd, false)
        pcall(cd.SetHideCountdownNumbers, cd, true)
        pcall(cd.SetSwipeColor, cd, 0, 0, 0, 0.6)
        pcall(cd.SetFrameLevel, cd, face:GetFrameLevel() + 1)
        if b.SetDurationCooldown then pcall(b.SetDurationCooldown, b, cd) end
        -- the time left: the game counts it down in WatchX's own text, in the middle
        face.time = face.edge:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        face.time:SetPoint("CENTER", b, "CENTER", 1, 0)
        face.time:SetShadowColor(0, 0, 0, 1); face.time:SetShadowOffset(1, -1)
        face.time:SetText("")
        if b.SetDurationText then
            local ok = C_StringUtil and C_StringUtil.CreateNumericRuleFormatter and pcall(function()
                local fmt = C_StringUtil.CreateNumericRuleFormatter()
                fmt:AddBreakpoint({ threshold = 0, step = 1, rounding = Enum.NumericRuleFormatRounding.Up, format = "%.0f" })
                b:SetDurationText(face.time, { textFormatter = fmt })
            end)
            if not ok then pcall(b.SetDurationText, b, face.time) end
        end
        -- its stacks (Fingers of Frost: 2) and its name: written by the game
        face.count:SetText("")
        if b.SetApplicationCount and not pcall(b.SetApplicationCount, b, face.count) then BOX.why = "the stacks: the game wouldn't write them" end
        face.name:SetText("")
        if b.SetSpellName then pcall(b.SetSpellName, b, face.name) end
        for _, k in ipairs({ "icon", "glow2", "count", "name", "pulses", "edge", "time" }) do b[k] = face[k] end
        b.face = face
        local e = { b = b, face = face, cd = cd }
        -- the game plays these: the slide-in each time a proc comes to this button, the light while it's shown
        -- (it runs no scripts of WatchX's on its buttons – so it's told, as ForeverAuras does)
        if b.AddAuraAssignedAnimation or b.AddAuraShownAnimation then
            local okS, slide = pcall(SlideIn, b, s)
            if okS and slide then
                if b.AddAuraAssignedAnimation then pcall(b.AddAuraAssignedAnimation, b, slide)
                else pcall(b.AddAuraShownAnimation, b, slide) end
            end
        end
        if b.AddAuraShownAnimation then
            local all = true
            for _, g in ipairs(face.pulses) do if not pcall(b.AddAuraShownAnimation, b, g) then all = false end end
            e.gamePlays = all
        end
        BOX.buttons[#BOX.buttons + 1] = e
        BoxLook(e)
    end
    local function BoxOn(k, on)
        local g, c = BOX.groups[k], BOX.boxes[k]
        if not (g and c) or g.on == on then return end
        g.on = on
        pcall(c.SetAuraGroupEnabled, c, GROUP, on)
        if on then pcall(c.Show, c) else pcall(c.Hide, c) end
    end
    -- a change on the page: the groups' flow, size, light, name and how see-through, again (out of a fight)
    function ns.ProcBoxLook()
        if InCombatLockdown() then return end
        for k, c in pairs(BOX.boxes) do
            if c then BoxLayout(c, tonumber(k:sub(-1)), k:sub(1, -2)) end
        end
        for _, e in ipairs(BOX.buttons) do BoxLook(e) end
    end
    -- the groups wanted now: the proc buffs with their spell IDs (not one shown only from so many stacks – the game
    -- can't be told that), not ticked off, not an ordinary long buff; each in its spot. Made and changed out of a
    -- fight only (the game's own frames).
    local function BoxSync()
        if InCombatLockdown() then return end
        local list = Watch()
        for _, w in ipairs(list) do w.inBox = nil end
        local sets, members = {}, {}
        if BoxReady() and On() then
            local off = type(db().procOff) == "table" and db().procOff or {}
            for _, w in ipairs(list) do
                if w.ids and #w.ids > 0 and not w.stacks and (not w.reactive or w.aura) and not off[w.name]
                        and not (w.own and w.aura)   -- (your own on the target may be its buff: not in the harmful group)
                        and not (not w.own and not w.aura and LongBuff(w.name, w.ids[1])) then
                    local k = (w.aura and "target" or "player") .. SpotOf(w.name)
                    sets[k] = sets[k] or {}
                    members[k] = members[k] or {}
                    for _, id in ipairs(w.ids) do sets[k][id] = true end
                    table.insert(members[k], w)
                end
            end
        end
        for _, unit in ipairs({ "player", "target" }) do
            for s = 1, 2 do
                local k = unit .. s
                local set = sets[k]
                if set then
                    local ids = {}
                    for id in pairs(set) do ids[#ids + 1] = id end
                    table.sort(ids)
                    local key = table.concat(ids, ",")
                    local c = Box(unit, s)
                    local g = BOX.groups[k]
                    if c and not g then
                        local ok, err = pcall(c.AddAuraGroup, c, GROUP, unit == "target" and "HARMFUL" or "HELPFUL", {
                            maxFrameCount = db().procOne and 1 or 6,
                            candidateFilters = { includeSpellIDs = set },
                            initializeFrame = function(b) ns.Safe("procs", BoxButton, b, s) end,
                        })
                        if ok then g = { key = key, on = false, set = set }; BOX.groups[k] = g
                        else BOX.why = "a group: " .. tostring(err) end
                    elseif c and g and g.key ~= key then   -- (one learnt or ticked: the game told again)
                        pcall(c.SetAuraGroupCandidateFilters, c, GROUP, { includeSpellIDs = set })
                        g.key, g.set = key, set
                    end
                    if c and g then
                        BoxOn(k, true)
                        BoxLayout(c, s, unit)
                        for _, w in ipairs(members[k]) do w.inBox = true end
                    end
                elseif BOX.groups[k] then
                    BoxOn(k, false)
                end
            end
        end
        for _, e in ipairs(BOX.buttons) do BoxLook(e) end   -- (a change made in a fight: now on them too)
        if next(BOX.groups) then Paint() end   -- (the spot holding them shown – they show only inside it)
    end
    -- shown by one of the game's groups? (asked of the groups themselves – right even when the list was made anew)
    function InGroup(w)
        if not (w and w.ids and w.ids[1]) or not BoxReady() then return false end
        local g = BOX.groups[(w.aura and "target" or "player") .. SpotOf(w.name)]
        return g ~= nil and g.on == true and g.set ~= nil and g.set[w.ids[1]] == true
    end
    function ns.ProcBoxInfo()
        local t = {}
        for k, g in pairs(BOX.groups) do
            t[#t + 1] = (k:find("^target") and "on your target" or "yours") .. " (spot " .. k:sub(-1) .. ")" .. (g.on and "" or " off")
        end
        table.sort(t)
        return BoxReady(), nil, t, BOX.why
    end
    local function Scan()
        ns.Safe("procs", BoxSync)
        if not On() then Clear() return end
        local dead = Plain(UnitIsDeadOrGhost("player")) == true
        local foe = Plain(UnitExists("target")) == true and Plain(UnitCanAttack("player", "target")) == true
            and not (UnitIsDead and Plain(UnitIsDead("target")) == true)
        local off = type(db().procOff) == "table" and db().procOff or {}
        for _, w in ipairs(Watch()) do
            if w.known == nil then w.known = not w.reactive or w.aura or Known(w.name) end
            if InGroup(w) then
                Drop(w.key)   -- (the game shows it itself, in its group)
            elseif not w.known or off[w.name] then
                Drop(w.key)
            else
                local v, count = w.check()
                if w.reactive and not foe then
                    Drop(w.key)   -- (nothing to use it on: off the screen, but not shouted again when you target one)
                elseif v ~= nil then
                    local new = v and not state[w.key]
                    state[w.key] = v
                    if v and not dead then
                        Show(w.key, w.name, (w.onId and Icon(w.onId)) or EntryIcon(w), w.press, count, not (new and primed))
                    else
                        Drop(w.key)
                    end
                end
            end
        end
        primed = true
    end
    ns.ProcScan = Scan
    -- a proc of your class on you out of a fight (just after one: they last 15 s) under an ID the list doesn't have:
    -- that ID is learnt (saved), so it's found in the next fight – Forever's own IDs, whatever they are
    local function LearnIds()
        local A = C_UnitAuras
        if not (A and A.GetAuraDataByIndex) or (InCombatLockdown and InCombatLockdown()) then return end
        local byName = {}
        for _, w in ipairs(Watch()) do
            if w.ids then byName[w.name] = w; for _, nm in ipairs(w.names or {}) do byName[nm] = w end end
        end
        if not next(byName) then return end
        -- (your buffs, then your target's debuffs: Frost Nova …)
        for _, look in ipairs({ { "player", "HELPFUL", false }, { "target", "HARMFUL", true } }) do
            for i = 1, 40 do
                local ok, a = pcall(A.GetAuraDataByIndex, look[1], i, look[2])
                if not ok or type(a) ~= "table" then break end
                local n, id, d = Plain(a.name), tonumber(Plain(a.spellId)), tonumber(Plain(a.duration))
                local w = type(n) == "string" and byName[n]
                if w and (w.aura == true) == look[3] and id and (not d or d <= 60) then
                    local known = false
                    for _, x in ipairs(w.ids) do if x == id then known = true end end
                    if not known then
                        local key = w.name   -- (kept under the entry's name: "Frost Nova" under "Frost Nova / Freeze")
                        db().procIds = type(db().procIds) == "table" and db().procIds or {}
                        db().procIds[key] = type(db().procIds[key]) == "table" and db().procIds[key] or {}
                        table.insert(db().procIds[key], id)
                        ns.Log("proc", "learnt", n, id)
                        watch = nil
                        return
                    end
                end
            end
        end
    end
    -- the game lighting a spell up itself (a proc glow): that one too, until the game puts it out
    local glows = {}   -- the last few the game lit up (for /wx procs why)
    local litAt = {}   -- spell ID -> when the game last lit it (its 20 s safety drop is for that one only)
    local function Glow(id, on)
        id = Plain(id)
        if type(id) ~= "number" then return end
        if not on then Drop("g" .. id) return end
        do
            local get = C_Spell and C_Spell.GetSpellName
            local ok, gn = pcall(get or GetSpellInfo, id)
            table.insert(glows, date("%H:%M:%S") .. " " .. tostring(ok and Plain(gn) or "?") .. " (" .. id .. ")")
            while #glows > 6 do table.remove(glows, 1) end
        end
        if not On() or db().procGame ~= true then return end   -- (off unless ticked: it lights up shields too)
        local get = C_Spell and C_Spell.GetSpellName
        local ok, n = pcall(get or GetSpellInfo, id)
        n = ok and Plain(n)
        local off = type(db().procOff) == "table" and db().procOff or {}
        if type(n) ~= "string" or n == "" or off[n] then return end
        -- already up from the list (or the spell a proc there is for: Ice Lance with Fingers of Frost up) – or one the
        -- game's own group shows (Arcane Missiles with Missile Barrage there)
        for _, e in ipairs(active) do if e.name == n or e.press == n then return end end
        for _, w in ipairs(Watch()) do if (w.name == n or w.press == n) and InGroup(w) then return end end
        if LongBuff(n, id, 29) then return end   -- (Battle Shout, Mana Shield and the like: not a proc)
        ns.Log("proc", n, "(the game lit it up, " .. id .. ")")
        Show("g" .. id, n, Icon(id))
        local at = GetTime()
        litAt[id] = at
        C_Timer.After(20, function() if litAt[id] == at then Drop("g" .. id) end end)   -- (in case the game never says it's out)
    end
    local queued
    local function Soon()
        if queued then return end
        queued = true
        C_Timer.After(0, function() queued = nil; ns.Safe("procs", Scan) end)
    end
    local ticker
    local function Fight(on)
        if on and not ticker and C_Timer.NewTicker then
            ticker = C_Timer.NewTicker(0.25, function() ns.Safe("procs", Scan) end)
        elseif not on and ticker then
            ticker:Cancel(); ticker = nil
        end
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELL_UPDATE_USABLE", "ACTIONBAR_UPDATE_USABLE", "PLAYER_TARGET_CHANGED",
            "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "SPELLS_CHANGED", "PLAYER_DEAD",
            "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE",
            "SPELL_ACTIVATION_OVERLAY_SHOW", "SPELL_ACTIVATION_OVERLAY_HIDE" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player", "target") else pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
    ev:SetScript("OnEvent", function(_, e, a1, a2)
        if e == "UNIT_AURA" and a1 ~= "player" and a1 ~= "target" then return end
        -- (the game's news read here too: this frame may hear it before the news frame does – read twice, it's the same)
        if e == "UNIT_AURA" and a2 and ns.AuraNews then ns.Safe("aura news", ns.AuraNews, a1, a2) end
        if (e == "UNIT_AURA" and a1 == "player") or e == "PLAYER_ENTERING_WORLD" then
            ns.Safe("procs", LearnLong); ns.Safe("procs", LearnIds)
        end
        if e == "SPELLS_CHANGED" then for _, w in ipairs(watch or {}) do w.known = nil end end
        if e == "PLAYER_REGEN_DISABLED" then Fight(true) elseif e == "PLAYER_REGEN_ENABLED" then Fight(false) end
        if e == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or e == "SPELL_ACTIVATION_OVERLAY_SHOW" then ns.Safe("procs", Glow, a1, true) return end
        if e == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" or e == "SPELL_ACTIVATION_OVERLAY_HIDE" then ns.Safe("procs", Glow, a1, false) return end
        Soon()
    end)
    -- add / remove one of your own (a name or a spell ID; on you, or on your target)
    function ns.AddProcBuff(text, target)
        text = ns.Trim(tostring(text or ""))
        if text == "" then return false end
        local id, name, ids = tonumber(text), text, {}
        if id then
            local get = C_Spell and C_Spell.GetSpellName
            local ok, n = pcall(get or GetSpellInfo, id)
            n = ok and Plain(n)
            if type(n) ~= "string" or n == "" then ns.Print("Class procs: no spell with ID " .. id .. ".") return false end
            name, ids = n, { id }
        else
            local f = C_Spell and C_Spell.GetSpellInfo
            if f then
                local ok, i = pcall(f, text)
                if ok and type(i) == "table" then
                    if type(Plain(i.name)) == "string" then name = Plain(i.name) end
                    if tonumber(Plain(i.spellID)) then ids = { tonumber(Plain(i.spellID)) } end
                end
            end
        end
        db().procCustom = type(db().procCustom) == "table" and db().procCustom or {}
        for _, c in ipairs(db().procCustom) do
            if type(c) == "table" and c.name and c.name:lower() == name:lower() then
                c.target = target or nil
                for _, x in ipairs(ids) do Learn(c, { spellId = x }) end
                watch = nil; Soon()
                return true
            end
        end
        table.insert(db().procCustom, { name = name, ids = ids, target = target or nil })
        if type(db().procOff) == "table" then db().procOff[name] = nil end
        watch = nil; Soon()
        ns.Print("Class procs: " .. name .. " added – shown while it's " .. (target and "on your target." or "on you."))
        return true
    end
    function ns.RemoveProcBuff(name)
        local list = OwnList()
        for i = #list, 1, -1 do
            if type(list[i]) == "table" and list[i].name == name then table.remove(list, i) end
        end
        if type(db().procSpot) == "table" then db().procSpot[name] = nil end
        Drop("own" .. tostring(name))
        watch = nil; Soon()
    end
    -- examples to place: two of your class's in spot 1, and one in spot 2 when something goes there
    local function Examples()
        local t, seen = {}, {}
        for _, w in ipairs(Watch()) do
            if not seen[w.name] and SpotOf(w.name) == 1 then seen[w.name] = true; t[#t + 1] = w end
            if #t == 3 then break end
        end
        if #t == 0 then t = { { name = "Clearcasting", icon = 12536 } } end
        return t
    end
    local function Example2()
        for _, w in ipairs(Watch()) do if SpotOf(w.name) == 2 then return w end end
        return { name = "Spot 2", icon = 12536 }
    end
    function ns.ProcsMove(on)
        if on then
            if not On() then return end
            for _, k in ipairs({ "pv1", "pv2", "pv3", "pvB" }) do Drop(k) end   -- (the page's examples make way)
            for i, w in ipairs(Examples()) do Show("ex" .. i, w.name, EntryIcon(w), w.press, i == 2 and 2 or nil, true, 1, nil, i) end
            if Uses2() then local w = Example2(); Show("exB", w.name, EntryIcon(w), w.press, nil, true, 2, nil, 1) end
            Paint()
            for _, f in pairs(frames) do
                if f:IsShown() then f.bg:Show(); f.tag:Show(); f:EnableMouse(true); f:EnableMouseWheel(true) end
            end
        else
            for _, f in pairs(frames) do
                if f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
                f.bg:Hide(); f.tag:Hide()
                f:EnableMouse(false)
                f:EnableMouseWheel(false)
            end
            for _, k in ipairs({ "ex1", "ex2", "ex3", "exB" }) do Drop(k) end
            if frames[1] then Paint() end
        end
    end
    -- /wx procs: two of your class's at once (the second with 2 stacks), 5 seconds
    function ns.ProcsDemo()
        if moving then ns.Print("Lock the bars first.") return end
        local names, seen = {}, {}
        for _, x in ipairs(Watch()) do if not seen[x.name] then seen[x.name] = true; names[#names + 1] = x.name end end
        ns.Print("Class procs: " .. (On() and "on" or "|cffff6060off (Settings > General > Class procs)|r") .. " · watching: "
            .. (#names > 0 and table.concat(names, ", ") or "nothing for your class yet (anything the game lights up itself still shows)"))
        -- one after another, numbered in the order they line up (1, 2, 3), each sliding in
        for i, w in ipairs(Examples()) do
            C_Timer.After((i - 1) * 0.6, function()
                Show("demo" .. i, w.name, EntryIcon(w), w.press, i == 2 and 2 or nil, i > 1, 1, nil, i, true)
            end)
        end
        if Uses2() then
            local w = Example2()
            C_Timer.After(1.8, function() Show("demoB", w.name, EntryIcon(w), w.press, nil, true, 2, nil, 1, true) end)
        end
        C_Timer.After(6, function() for _, k in ipairs({ "demo1", "demo2", "demo3", "demoB" }) do Drop(k) end end)
    end
    -- while the Class procs page is open: the examples where they'd be, numbered 1, 2, 3 in the order they line up –
    -- a change on the page (space between, size, which way) shows at once
    local preview
    function ns.ProcsPreview(on)
        preview = on and true or nil
        if moving then return end
        if on and On() then
            for i, w in ipairs(Examples()) do
                C_Timer.After((i - 1) * 0.25, function()
                    if preview and not moving then Show("pv" .. i, w.name, EntryIcon(w), w.press, i == 2 and 2 or nil, true, 1, nil, i, true) end
                end)
            end
            if Uses2() then local w = Example2(); Show("pvB", w.name, EntryIcon(w), w.press, nil, true, 2, nil, 1, true) end
        else
            for _, k in ipairs({ "pv1", "pv2", "pv3", "pvB" }) do Drop(k) end
        end
    end
    -- /wx procs why: what WatchX sees – what's on the screen and why, your buffs now (name, ID, how long), what each
    -- watched one says, and what the game lit up lately. Typed in a fight with a proc up, it shows that proc's ID.
    function ns.ProcsWhy()
        local P = function(t) ns.Print("|cffffd100procs|r " .. t) end
        P("on: " .. tostring(On()) .. " · class: " .. tostring(Class()) .. " · game's own: " .. tostring(db().procGame == true)
            .. " · fight: " .. tostring(InCombatLockdown and InCombatLockdown() or false))
        local up = {}
        for _, e in ipairs(active) do up[#up + 1] = e.name .. " [" .. e.key .. "]" end
        P("on the screen: " .. (#up > 0 and table.concat(up, ", ") or "nothing"))
        local buffs, A = {}, C_UnitAuras
        if A and A.GetAuraDataByIndex then
            for i = 1, 40 do
                local ok, a = pcall(A.GetAuraDataByIndex, "player", i, "HELPFUL")
                if not ok or type(a) ~= "table" then break end
                local d = tonumber(Plain(a.duration))
                buffs[#buffs + 1] = tostring(Plain(a.name) or "(hidden)") .. " " .. tostring(Plain(a.spellId) or "?")
                    .. (d and d > 0 and (" " .. math.floor(d) .. "s") or "")
            end
        end
        P("your buffs: " .. (#buffs > 0 and table.concat(buffs, ", ") or "none readable"))
        -- other ways in (in a fight the list above is hidden): your buffs by instance, and every known ID of the procs
        -- (classic, TBC, Wrath, Season of Discovery) asked one by one – the ones that answer are the ones Forever uses
        if A and A.GetUnitAuraInstanceIDs then
            local ok, list = pcall(A.GetUnitAuraInstanceIDs, "player", "HELPFUL")
            local ids = {}
            if ok and type(list) == "table" then
                for _, inst in ipairs(list) do
                    local ok2, a = pcall(A.GetAuraDataByAuraInstanceID, "player", inst)
                    ids[#ids + 1] = (ok2 and type(a) == "table") and (tostring(Plain(a.name) or "?") .. " " .. tostring(Plain(a.spellId) or "?")) or "?"
                end
            end
            P("by instance: " .. (ok and type(list) == "table" and (#list .. " – " .. table.concat(ids, ", ")) or "can't ask"))
        end
        local PROBE = {
            ["Clearcasting"] = { 12536, 16246, 16870, 16188, 34754, 67210 },
            ["Fingers of Frost"] = { 400670, 44544, 74396, 44543, 44545, 83074, 112965 },
            ["Missile Barrage"] = { 400589, 44401, 44404, 54486, 54488, 79683 },
            ["Hot Streak"] = { 48108, 400625, 48107, 44445, 44446, 44448, 195283 },
            ["Brain Freeze"] = { 57761, 400730, 44546, 44548, 44549, 190446 },
            ["Presence of Mind"] = { 12043, 205025 }, ["Arcane Power"] = { 12042 }, ["Combustion"] = { 11129, 28682 },
            ["Shadow Trance"] = { 17941 }, ["Maelstrom Weapon"] = { 408505, 53817 }, ["Eclipse"] = { 408255, 441260, 48517, 48518 },
        }
        local f = A and A.GetPlayerAuraBySpellID
        if type(f) == "function" then
            local hits = {}
            for name, ids in pairs(PROBE) do
                for _, id in ipairs(ids) do
                    local ok, a = pcall(f, id)
                    if ok and a ~= nil then hits[#hits + 1] = name .. " " .. id end
                end
            end
            table.sort(hits)
            P("known proc IDs on you now: " .. (#hits > 0 and table.concat(hits, ", ") or "none"))
        end
        local said = {}
        for _, w in ipairs(Watch()) do
            local ok, v = pcall(w.check)
            said[#said + 1] = w.name .. "=" .. (ok and tostring(v) or "error")
        end
        P("watched: " .. (#said > 0 and table.concat(said, ", ") or "nothing for your class"))
        P("the game lit up: " .. (#glows > 0 and table.concat(glows, ", ") or "nothing yet"))
        -- how secret the game keeps each one (Forever: some buffs can't be read by addons in a fight at all)
        local G = C_Secrets and C_Secrets.GetSpellAuraSecrecy
        if G then
            local names = {}
            for k, v in pairs(Enum and Enum.SecrecyLevel or {}) do names[v] = k end
            local sec = {}
            for _, w in ipairs(Watch()) do
                if w.ids and w.ids[1] then
                    local ok, lv = pcall(G, w.ids[1])
                    sec[#sec + 1] = w.name .. "=" .. (ok and tostring(names[lv] or lv) or "?")
                end
            end
            local ok, ib = pcall(G, 11426)
            sec[#sec + 1] = "(Ice Barrier=" .. (ok and tostring(names[ib] or ib) or "?") .. ")"
            P("secret in a fight: " .. table.concat(sec, ", "))
        end
        local ready, works, list, why = ns.ProcBoxInfo()
        P("the game's aura groups (In a fight too): " .. (ready and "on – the game shows them itself (WatchX can't see when)" or "off")
            .. (#list > 0 and (" – " .. table.concat(list, ", ")) or " – none made")
            .. (why and (" |cffff6060(" .. why .. ")|r") or ""))
        local news = ns.AuraHeldList()
        P("heard come (UNIT_AURA): " .. (#news > 0 and table.concat(news, ", ") or "nothing"))
    end
    -- its page (General > Class procs): on/off and the look, how they line up and where, your own buffs, and each one
    -- ticked on or off with the spot it goes to
    function ns.OpenProcSettings() ns.OpenWindow("procs") end
    local GROW = { { "center", "Out from the middle" }, { "right", "To the right" }, { "left", "To the left" },
                   { "down", "Downwards" }, { "up", "Upwards" } }
    function ns.BuildProcSettings()
        local page = CreateFrame("Frame", "WatchXProcOptions", UIParent)
        page:Hide()
        local L = 20
        local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
        title:SetText("Class procs")
        local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText("your class's procs and any buff you pick – where and how you like")
        local y, refresh = -50, {}
        local function heading(text)
            y = y - 8
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            h:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
            h:SetText(text)
            h:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
            y = y - 22
            return h
        end
        local function check(label, hint, get, set)
            local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
            cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
            refresh[#refresh + 1] = function() cb:SetChecked(get()) end
            y = y - rowH
            return cb
        end
        -- a row with a button that steps through its choices
        local function choice(label, hint, opts, get, set)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 3)
            lab:SetText(label)
            local b
            b = Button(page, "", 160, 22, function()
                local cur, at = get(), 1
                for i, o in ipairs(opts) do if o[1] == cur then at = i end end
                set(opts[at % #opts + 1][1])
                ns.ProcLayout()
                b:GetScript("OnShow")(b)
            end)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", L + 170, y)
            b:SetScript("OnShow", function(self)
                local cur = get()
                for _, o in ipairs(opts) do if o[1] == cur then self:SetText(o[2]) return end end
                self:SetText(opts[1][2])
            end)
            if hint then
                local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                h:SetPoint("LEFT", b, "RIGHT", 10, 0)
                h:SetText(hint)
            end
            refresh[#refresh + 1] = function() b:GetScript("OnShow")(b) end
            y = y - 28
            return b
        end
        local function key(k) return function() return db()[k] ~= false end, function(v) db()[k] = v end end
        local function val(k, def) return function() return db()[k] or def end, function(v) db()[k] = (v ~= def) and v or nil end end
        heading("SHOW")
        check("Class procs", "a glowing icon for each proc or buff that's up", function() return db().procs ~= false end,
            function(v) db().procs = v; ns.Safe("procs", ns.ProcScan) end)
        check("Glow round the icon", "a quiet gold light that breathes in and round it",
            function() return db().procGlow ~= false end, function(v) db().procGlow = v; ns.ProcLayout() end)
        check("Its name beside it", "\"Fingers of Frost\" and what to press (» Ice Lance) – off: just the icon",
            function() return db().procText == true end, function(v) db().procText = v or nil; ns.ProcLayout() end)
        check("In a fight too", "the game shows them itself, as SpellActivationOverlay – off: only out of a fight",
            function() return ns.ProcSlotsOn() end, function(v) ns.ProcSlotsOn(v); ns.Safe("procs", ns.ProcScan) end)
        check("What the game lights up itself", "any button the game lights up – off by default: it lights shields too",
            function() return db().procGame == true end, function(v) db().procGame = v or nil end)
        local test = Button(page, "Test", 80, 22, function() ns.ProcsDemo() end)
        test:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
        local back = Button(page, "Put them back", 120, 22, function()
            for s, S in ipairs(SPOTS) do
                db()[S.point] = nil
                if frames[s] then LoadPoint(frames[s], S.point, S.def) end
            end
        end)
        back:SetPoint("LEFT", test, "RIGHT", 8, 0)
        local mv = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        mv:SetPoint("LEFT", back, "RIGHT", 10, 0)
        mv:SetText("move and size them: Unlock bars (top), the mouse wheel sizes")
        y = y - 30
        local snd = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        snd:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
        snd:SetText("A sound for it: Class procs in the sounds (Enemies list page)  ·  /wx procs – a test  ·  missing one of "
            .. "your class's? Tell Rikerud its name.")
        y = y - 24
        heading("HOW THEY LINE UP")
        choice("Spot 1 grows", nil, GROW, val("procGrow", "down"))
        choice("Spot 2 grows", "spot 2: for the ones you send there (below)", GROW, val("procGrow2", "center"))
        choice("Order", nil, { { "last", "In turn (newest last)" }, { "first", "Newest first" } }, val("procOrder", "last"))
        -- a number you step yourself: – and +
        local function stepper(label, hint, key, def, step, lo, hi, unit)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 3)
            lab:SetText(label)
            local shown = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            local function get() return tonumber(db()[key]) or def end
            local function go(dv)
                local v = math.max(lo, math.min(hi, get() + dv))
                db()[key] = (v ~= def) and v or nil
                shown:SetText(get() .. unit)
                ns.ProcLayout()
            end
            local minus = FlatButton(page, "-", 26, 22, function() go(-step) end)
            minus:SetPoint("TOPLEFT", page, "TOPLEFT", L + 170, y)
            shown:SetPoint("LEFT", minus, "RIGHT", 4, 0)
            shown:SetWidth(56)
            local plus = FlatButton(page, "+", 26, 22, function() go(step) end)
            plus:SetPoint("LEFT", shown, "RIGHT", 4, 0)
            if hint then
                local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
                h:SetPoint("LEFT", plus, "RIGHT", 10, 0)
                h:SetText(hint)
            end
            refresh[#refresh + 1] = function() shown:SetText(get() .. unit) end
            y = y - 28
        end
        stepper("Size", "normal 52", "procSize", 52, 4, 28, 96, " px")
        stepper("Space between", "how close – below 0 their edges overlap; the examples show it while this page is open",
            "procGap", 8, 2, -8, 80, " px")
        choice("Time left", "on each icon – the game counts it down, in a fight too",
            { { "num", "Seconds" }, { "sweep", "A dark sweep" }, { "both", "Both" }, { "off", "Off" } }, TimeMode,
            function(v) db().procTime = (v ~= "num") and v or nil end)
        choice("Opacity", nil, { { 0.85, "A little faded" }, { 1, "Full" }, { 0.7, "Faded" }, { 0.55, "Very faded" } }, val("procAlpha", 0.85))
        check("One at a time", "just the newest in each spot – the next shows when it's gone",
            function() return db().procOne == true end, function(v) db().procOne = v or nil; ns.ProcLayout() end)
        heading("YOUR OWN BUFFS")
        local list   -- (the rows: last on the page, it grows when you add one)
        local target = false
        local eb = CreateFrame("EditBox", "WatchXProcAdd", page, "InputBoxTemplate")
        eb:SetSize(220, 20)
        eb:SetPoint("TOPLEFT", page, "TOPLEFT", L + 6, y - 2)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(60)
        local where
        where = Button(page, "On me", 110, 22, function()
            target = not target
            where:SetText(target and "On my target" or "On me")
        end)
        where:SetPoint("LEFT", eb, "RIGHT", 8, 0)
        local function add()
            if ns.AddProcBuff(eb:GetText(), target) then eb:SetText(""); if list then list() end end
            eb:ClearFocus()
        end
        eb:SetScript("OnEnterPressed", add)
        eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
        local addB = Button(page, "Add", 60, 22, add)
        addB:SetPoint("LEFT", where, "RIGHT", 6, 0)
        y = y - 26
        local note = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        note:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y)
        note:SetWidth(600)
        note:SetJustifyH("LEFT")
        note:SetText("Its name or spell ID, e.g. |cffffd100Power Word: Shield|r, |cffffd100Bloodlust|r or |cffffd100Hunter's Mark|r "
            .. "(on my target). Have it on you once out of a fight and WatchX knows it in a fight too.")
        y = y - 30
        local _, cls = UnitClass("player")
        heading("WHAT SHOWS  |cff808080(tick it on or off · Spot 1 / Spot 2: where it shows)|r")
        local top, rows = y, {}
        local function Row(i)
            if rows[i] then return rows[i] end
            local r = {}
            r.cb = ns.CheckBox(page); r.cb:SetSize(26, 26)
            r.icon = page:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(20, 20); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.icon:SetPoint("LEFT", r.cb, "RIGHT", 2, 0)
            r.spot = Button(page, "Spot 1", 64, 20)
            r.x = Button(page, "x", 24, 20)
            r.x:SetPoint("LEFT", r.spot, "RIGHT", 6, 0)
            r.name = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            r.name:SetPoint("LEFT", r.icon, "RIGHT", 4, 0)
            r.name:SetPoint("RIGHT", r.spot, "LEFT", -8, 0)
            r.name:SetJustifyH("LEFT")
            rows[i] = r
            return r
        end
        list = function()
            local seen, n = {}, 0
            for _, w in ipairs(Watch()) do
                if not seen[w.name] then
                    seen[w.name] = true
                    n = n + 1
                    local r, nm = Row(n), w.name
                    local ry = top - (n - 1) * 28
                    r.cb:ClearAllPoints(); r.cb:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, ry + 2)
                    r.spot:ClearAllPoints(); r.spot:SetPoint("TOPLEFT", page, "TOPLEFT", L + 470, ry)
                    r.icon:SetTexture((w.ids and EntryIcon(w)) or Icon(w.icon or nm) or "Interface\\Icons\\INV_Misc_QuestionMark")
                    local hint = w.own and ("your own – " .. (w.own.target and "on your target" or "on you"))
                        or (w.aura and "on your target" or w.reactive and "usable only now" or "a buff")
                    r.name:SetText(nm .. "  |cff808080" .. hint .. (w.press and (" » " .. w.press) or "") .. "|r")
                    r.cb:SetChecked(not (type(db().procOff) == "table" and db().procOff[nm]))
                    r.cb:SetScript("OnClick", function(self)
                        db().procOff = type(db().procOff) == "table" and db().procOff or {}
                        db().procOff[nm] = (not self:GetChecked()) or nil
                        ns.Safe("procs", ns.ProcScan)
                    end)
                    r.spot:SetText("Spot " .. SpotOf(nm))
                    r.spot:SetScript("OnClick", function(self)
                        db().procSpot = type(db().procSpot) == "table" and db().procSpot or {}
                        db().procSpot[nm] = SpotOf(nm) == 1 and 2 or nil
                        self:SetText("Spot " .. SpotOf(nm))
                        ns.ProcLayout()
                    end)
                    r.x:SetShown(w.own ~= nil)
                    r.x:SetScript("OnClick", function() ns.RemoveProcBuff(nm); list() end)
                    for _, o in ipairs({ r.cb, r.icon, r.spot, r.name }) do o:Show() end
                end
            end
            for i = n + 1, #rows do
                local r = rows[i]
                for _, o in ipairs({ r.cb, r.icon, r.spot, r.x, r.name }) do o:Hide() end
            end
            if n == 0 then n = 1 end
            page.noneText = page.noneText or page:CreateFontString(nil, "OVERLAY", "GameFontDisable")
            page.noneText:SetPoint("TOPLEFT", page, "TOPLEFT", L, top)
            page.noneText:SetText("None for your " .. tostring(cls or "class"):lower() .. " yet – add your own above; the ones "
                .. "the game lights up itself still show.")
            page.noneText:SetShown(not next(seen))
            page.contentH = -(top - n * 28) + 60
            page:SetHeight(math.max(200, page.contentH))
        end
        refresh[#refresh + 1] = list
        list()
        page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.ProcsPreview(true) end)
        page:SetScript("OnHide", function() ns.ProcsPreview(false) end)
        ns.AddTab("procs", page, true)
    end
end)() end

local function InitPlates()
    ns.Safe("combo points", ns.InitCombo)
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UNIT_FACTION" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function(...) ns.Safe("nameplate icons", OnPlateEvent, ...) end)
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
    mini = BuildMini()
    InitMinimap()
    local ok, err = pcall(BuildSettings)
    if not ok then ns.Print("Could not add the settings page: " .. tostring(err)) end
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
    RefreshMini()
    if not db().helpSeen then   -- the guide opens by itself the first time
        db().helpSeen = true
        C_Timer.After(4, ns.ShowHelp)
    end
end
end

-- ---------------------------------------------------------------- the setup guide (first start; /wx setup)
-- A page for each part of WatchX: a picture, what it does, how to find and use it, and ticks to switch each piece
-- on or off (the settings' own – they work at once). Skip keeps what's set: on a new install the Enemies list is on
-- and the rare scan off. Shown once by itself, after the first login; again from the settings or /wx setup.
do (function()
    local W, H, IMG_W, IMG_H, RX, RW = 820, 548, 384, 192, 424, 376
    local IMG = "Interface\\AddOns\\WatchX\\Media\\Wizard\\"
    local wz, page = nil, 1
    local function Mage() local _, c = UnitClass("player"); return c == "MAGE" end
    local function Tick(label, hint, get, set, shown) return { label, hint, get, set, shown } end
    local PAGES = {
        { title = "Welcome to WatchX", logo = true,
          text = "A PvP addon for World of Warcraft: Forever, made by Rikerud.\n\nWatchX keeps an eye on the players around you, warns you about the ones that matter – kill on sight, bounties, stealth – and shares what you see with your guild and friends.\n\nThis guide takes a minute: one page for each part, with a picture and ticks to switch it on or off. You can change all of it later in the settings.",
          how = { "|cffffd100Next|r – go through the parts and pick what you want", "|cffffd100Skip setup|r – keep it as it is: the Enemies list on, the rare scan off",
                  "|cffffd100/wx setup|r – this guide again, any time", "|cffffd100/wx|r – the settings" } },
        { title = "The Enemies list", img = "enemies",
          text = "Every enemy player around you, newest first, in their class colour: who has you targeted, who went into stealth, healers, the potions they drink. KOS and WANTED in front of the name.",
          how = { "|cffffd100Click a row|r – target that player", "|cffffd100Right-click a row|r – KOS, note, bounty",
                  "|cffffd100Click the title (Enemies)|r – the Enemies window: everyone you've met, KOS, Wanted, the Killboard and your own page",
                  "|cffffd100Hover a row|r – everything WatchX knows about them" },
          ticks = {
            Tick("Show the Enemies list", "the enemy players around you", function() return db().nearby end, function(v) ns.SetNearby(v) end),
            Tick("Under the mini bar", "they move and grow together", function() return db().nearbyAttach ~= false end,
                function(v) db().nearbyAttach = v; if ns.AttachNearby then ns.AttachNearby() end end),
            Tick("Ping and fps in its title", "green, yellow, red", function() return db().nearbyStats ~= false end, function(v) db().nearbyStats = v end),
            Tick("Icons on enemy nameplates", "class, healers, KOS, potions, cooldowns", function() return db().plateIcons == true end,
                function(v) db().plateIcons = v; if ns.UpdatePlates then ns.UpdatePlates() end end) } },
        { title = "Warning cards", img = "cards",
          text = "A card mid-screen, with a sound, the moment a KOS or WANTED player shows up – or someone near you goes into stealth (Stealth, Vanish, Prowl, Shadowmeld), in a fight too.",
          how = { "|cffffd100Click the card|r – target them (out of a fight)", "|cffffd100/wx cards|r – see all three, and what WatchX has seen",
                  "|cffffd100Unlock bars|r (top of the settings) – drag the card where you want it" },
          ticks = {
            Tick("Kill on sight card", "a KOS player shows up", function() return db().kosAlert ~= false end, function(v) db().kosAlert = v end),
            Tick("WANTED card", "a player with a bounty", function() return db().wantedAlert ~= false end, function(v) db().wantedAlert = v end),
            Tick("Stealth card", "someone near you stealths", function() return db().stealthWarn ~= false end, function(v) db().stealthWarn = v end),
            Tick("Sounds", "each card its own", function() return db().stealthSound ~= false end, function(v) db().stealthSound = v end),
            Tick("Tell my guild what I spot", "a line in guild chat: who, where", function() return db().shareGuild == true end,
                function(v) db().shareGuild = v end) } },
        { title = "KOS, bounties and the Killboard", img = "killboard",
          text = "Put players – or whole guilds – on kill on sight, and gold on a player's head (WANTED). Your KOS list and bounties go to your guild and friends who run WatchX, and theirs come to you.\n\nThe Killboard ranks you, your guild and your friends by KOS kills, then bounties.",
          how = { "|cffffd100Right-click a player|r (their frame, the target, a row) – KOS, Avoid, a note",
                  "|cffffd100The Killboard|r – click the Enemies title, then Standings · or |cffffd100/wx standings|r",
                  "|cffffd100Your own page|r – Me · or |cffffd100/wx me|r  ·  |cffffd100/wx kos|r – who your KOS list reached",
                  "|cffffd100At a mailbox|r – one button pays every bounty you owe" },
          ticks = {
            Tick("Share my KOS list", "with my guild and friends", function() return db().kosShare ~= false end, function(v) db().kosShare = v end),
            Tick("WANTED bounties", "post them, claim them, get paid", function() return db().wantedOn ~= false end, function(v) db().wantedOn = v end),
            Tick("Killing blow", "a big KILLING BLOW when you land one", function() return db().kbSplash ~= false end, function(v) db().kbSplash = v end) } },
        { title = "The map", img = "map",
          text = "When you, your guild or a friend sees a KOS or WANTED player, they're pinned on the world map and the minimap where they were last seen – fading as the sighting gets older. Hover a pin: who saw them, when, and where they usually are.",
          how = { "|cffffd100The WatchX button on the world map|r (top right) – how many are on it; click: what's shown",
                  "|cffffd100Every one's last spot|r – all of them, however old (on that button)" },
          ticks = {
            Tick("KOS and WANTED on the map", "world map and minimap", function() return db().kosMap ~= false end,
                function(v) db().kosMap = v; if ns.RefreshSeenPins then ns.RefreshSeenPins() end end) } },
        { title = "Combat helpers", img = "combat",
          text = "Small helpers for a fight, each where you put it: your class's procs, how much your shield still soaks up, the range to your target and theirs to you, low health, an exact swing timer – and a line when you dispel something, or an enemy dispels a buff off you.",
          how = { "|cffffd100Unlock bars|r (top of the settings) – drag them; they line up with each other",
                  "|cffffd100/wx procs · /wx shield · /wx range demo · /wx hp · /wx swing · /wx dispel|r – a test of each" },
          ticks = {
            Tick("Class procs", "Overpower, Fingers of Frost, Clearcasting …", function() return db().procs ~= false end, function(v) db().procs = v end),
            Tick("Shield", "Ice Barrier, Power Word: Shield, wards, potions", function() return db().shieldBar ~= false end,
                function(v) db().shieldBar = v; if ns.UpdateShield then ns.UpdateShield() end end),
            Tick("Range to your target", "and theirs to you", function() return db().plateRange ~= false end,
                function(v) db().plateRange = v; if ns.StartRange then ns.StartRange() end end),
            Tick("Low health", "a quiet pulsing icon", function() return db().lowHp ~= false end,
                function(v) db().lowHp = v; if ns.UpdateLowHP then ns.UpdateLowHP() end end),
            Tick("Swing timer", "your next melee swing", function() return db().swingTimer ~= false end,
                function(v) db().swingTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end),
            Tick("Wand timer", "your next wand shot (a hunter's: Auto Shot)", function() return db().wandTimer ~= false end,
                function(v) db().wandTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end),
            Tick("Dispels", "yours, and an enemy's off you", function() return db().dispels ~= false end,
                function(v) db().dispels = v end),
            Tick("+Combat / -Combat", "on screen when a fight starts and ends", function() return db().combatText == true end,
                function(v) db().combatText = v end) } },
        { title = "Leveling and more", img = "leveling",
          text = "An XP bar that says when you'll level, your XP boosts (rested, food, sleeping bag, campfire), an icon for each of your own buffs you're missing – click it to cast – and a warning before a buff runs out.",
          how = { "|cffffd100Shift-click the XP bar|r – count XP an hour again from now",
                  "|cffffd100Click a rebuff icon|r – cast that buff" },
          ticks = {
            Tick("XP bar", "below max level", function() return db().xpBar ~= false end, function(v) db().xpBar = v; if ns.RefreshXPBar then ns.RefreshXPBar() end end),
            Tick("XP boosts", "rested, XP food, sleeping bag …", function() return db().levelHelper ~= false end,
                function(v) db().levelHelper = v; if ns.RefreshLevel then ns.RefreshLevel() end end),
            Tick("Rebuff icons", "the buffs you're missing", function() return db().rebuffOn ~= false end, function(v) db().rebuffOn = v end),
            Tick("Buff warnings", "before a buff runs out", function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end),
            Tick("Eating and drinking timer", "time left, what you'll get", function() return db().eatTimer ~= false end,
                function(v) db().eatTimer = v; if ns.RefreshEating then ns.RefreshEating() end end) } },
        { title = "Teleports and portals", img = "portals", show = Mage,
          text = "Mages: one button for every teleport and portal you know – click it, then the town. Forever's Scroll of Liminal Passage is there too, to each one in your party.",
          how = { "|cffffd100/wx ports macro|r – a macro for your action bars", "|cffffd100Shift-drag the list|r – the side of the button it opens on" },
          ticks = {
            Tick("The teleports button", "click it, then the town", function() return db().portsButton ~= false end,
                function(v) db().portsButton = v; if ns.RefreshPorts then ns.RefreshPorts() end end),
            Tick("Right-click scrolls", "Comprehend Scroll on a \"Scroll: …\" in your bags", function() return db().comprehendClick ~= false end,
                function(v) db().comprehendClick = v end) } },
        { title = "Rare scan and phone alerts", img = "me",
          text = "The rare scan works like unitscan: 428 rares and the names you add – a big target button when one is up, respawn timers and spots on the map. It's off unless you tick it.\n\nPhone alerts: WoW addons can't reach the internet, so a small helper (the bridge, from GitHub Releases) sends them – an enemy player, a rare, attacked while AFK.",
          how = { "|cffffd100Settings > Alerts & scan|r – the rares and names you watch",
                  "|cffffd100Settings > WatchX|r – your phone link (ntfy or Discord), and a test" },
          ticks = {
            Tick("Rare scan", "rare mobs and the names you add", function() return db().scanOn == true end, function(v) if ns.SetScan then ns.SetScan(v) else db().scanOn = v end end),
            Tick("Spots on the map", "where to stand for the rares you watch", function() return db().mapSpots ~= false end,
                function(v) db().mapSpots = v; if ns.UpdateMapPins then ns.Safe("map pins", ns.UpdateMapPins) end end),
            Tick("Alert on any enemy player", "phone and the red bar, outside instances", function() return db().enemyPlayers == true end,
                function(v) if ns.SetEnemyPlayers then ns.SetEnemyPlayers(v) else db().enemyPlayers = v end end),
            Tick("Attacked while idle or AFK", "a phone alert", function() return db().attackAlert == true end,
                function(v) db().attackAlert = v end),
            Tick("AFK logout warning", "a phone alert 5 minutes before", function() return db().afkWarn == true end,
                function(v) db().afkWarn = v end) } },
        { title = "All set", logo = true,
          text = "WatchX is ready. Everything here can be changed later – each part has its own page in the settings, and the first page switches whole parts on or off.",
          how = { "|cffffd100/wx|r – the settings (also Esc > Options > AddOns > WatchX)",
                  "|cffffd100Unlock bars|r (top of the settings) – drag anything where you want it",
                  "|cffffd100Click Enemies|r (the list's title) – the Enemies window",
                  "|cffffd100/wx standings|r – the Killboard · |cffffd100/wx me|r – your page",
                  "|cffffd100/wx cards|r – the warning cards · |cffffd100/wx setup|r – this guide again",
                  "|cffffd100/wx new|r – what's new (shown once after each update)" },
          ticks = {
            Tick("Minimap button", "click: the settings · drag it round the minimap", function() return not (db().minimap and db().minimap.hide) end,
                function(v) if ns.SetMinimapShown then ns.SetMinimapShown(v) end end) } },
    }
    ns.WizardPages = function() return PAGES end   -- (a test: every part of the settings has its tick here)
    local function Pages()
        local t = {}
        for _, p in ipairs(PAGES) do if not p.show or p.show() then t[#t + 1] = p end end
        return t
    end
    local function Close()
        db().wizardSeen = true
        if wz then wz:Hide() end
    end
    local function Build()
        wz = CreateFrame("Frame", "WatchXWizard", UIParent)
        wz:SetSize(W, H)
        wz:SetPoint("CENTER", 0, 30)
        wz:SetFrameStrata("DIALOG")
        wz:SetToplevel(true)
        wz:SetMovable(true)
        wz:EnableMouse(true)
        wz:RegisterForDrag("LeftButton")
        wz:SetClampedToScreen(true)
        wz:SetScript("OnDragStart", wz.StartMoving)
        wz:SetScript("OnDragStop", wz.StopMovingOrSizing)
        Window(wz, "WatchX setup")
        tinsert(UISpecialFrames, "WatchXWizard")
        local x = CloseX(wz, Close)
        wz.step = wz:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        wz.step:SetPoint("RIGHT", x, "LEFT", -8, 0)
        -- the picture (or the logo), and how to use it under it
        wz.pic = ns.KBField(CreateFrame("Frame", nil, wz))
        wz.pic:SetSize(IMG_W + 4, IMG_H + 4)
        wz.pic:SetPoint("TOPLEFT", wz, "TOPLEFT", 20, -50)
        wz.img = wz.pic:CreateTexture(nil, "ARTWORK")
        wz.img:SetPoint("TOPLEFT", 2, -2); wz.img:SetPoint("BOTTOMRIGHT", -2, 2)
        wz.logo = wz.pic:CreateTexture(nil, "ARTWORK")
        wz.logo:SetSize(150, 150)
        wz.logo:SetPoint("CENTER")
        wz.logo:SetTexture(LOGO)
        wz.howBox = ns.KBField(CreateFrame("Frame", nil, wz))
        wz.howBox:SetPoint("TOPLEFT", wz.pic, "BOTTOMLEFT", 0, -10)
        wz.howBox:SetPoint("BOTTOMLEFT", wz, "BOTTOMLEFT", 20, 52)
        wz.howBox:SetWidth(IMG_W + 4)
        wz.howTitle = wz.howBox:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        wz.howTitle:SetPoint("TOPLEFT", 10, -8)
        wz.howTitle:SetText("HOW TO")
        wz.howTitle:SetTextColor(0.8, 0.64, 0.3)
        wz.how = wz.howBox:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        wz.how:SetPoint("TOPLEFT", 10, -26)
        wz.how:SetWidth(IMG_W - 16)
        wz.how:SetJustifyH("LEFT")
        wz.how:SetSpacing(4)
        -- what it is, and the ticks
        wz.title = wz:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        ns.TitleFont(wz.title, 19)
        wz.title:SetTextColor(1, 0.82, 0)
        wz.title:SetPoint("TOPLEFT", wz, "TOPLEFT", RX, -52)
        wz.title:SetWidth(RW)
        wz.title:SetJustifyH("LEFT")
        wz.text = wz:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        wz.text:SetPoint("TOPLEFT", wz.title, "BOTTOMLEFT", 0, -10)
        wz.text:SetWidth(RW)
        wz.text:SetJustifyH("LEFT")
        wz.text:SetSpacing(3)
        wz.ticks = {}
        -- the buttons
        wz.skip = FlatButton(wz, "Skip setup", 110, 24, Close)
        wz.skip:SetPoint("BOTTOMLEFT", wz, "BOTTOMLEFT", 20, 16)
        wz.next = FlatButton(wz, "Next", 100, 24, function()
            local P = Pages()
            if page >= #P then
                Close()
                ns.Print("WatchX is set up – |cffffd100/wx|r for the settings, |cffffd100/wx setup|r for this guide again.")
                return
            end
            page = page + 1
            ns.ShowWizardPage()
        end)
        wz.next:SetPoint("BOTTOMRIGHT", wz, "BOTTOMRIGHT", -20, 16)
        wz.back = FlatButton(wz, "Back", 80, 24, function() page = math.max(1, page - 1); ns.ShowWizardPage() end)
        wz.back:SetPoint("RIGHT", wz.next, "LEFT", -6, 0)
        wz.dots = {}
        for i = 1, #PAGES do
            local d = wz:CreateTexture(nil, "ARTWORK")
            d:SetSize(8, 8)
            d:SetTexture("Interface\\Buttons\\WHITE8X8")
            wz.dots[i] = d
        end
    end
    local function TickRow(i)
        local t = wz.ticks[i]
        if t then return t end
        t = CreateFrame("Frame", nil, wz)
        t:SetSize(RW, 34)
        t.cb = ns.OnOff(t)   -- (green ON / red OFF, as on the settings' first page)
        t.cb:SetPoint("TOPLEFT", t, "TOPLEFT", 0, 0)
        t.label = t:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        t.label:SetPoint("TOPLEFT", t.cb, "TOPRIGHT", 8, -3)
        t.hint = t:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        t.hint:SetPoint("TOPLEFT", t.label, "BOTTOMLEFT", 0, -2)
        t.cb.onToggle = function(self)
            if self.set then self.set(self:GetChecked() and true or false) end
            if self.get then self:SetChecked(self.get() and true or false) end
            if ns.RefreshUI then ns.RefreshUI() end
        end
        wz.ticks[i] = t
        return t
    end
    function ns.ShowWizardPage()
        local P = Pages()
        page = math.max(1, math.min(page, #P))
        local p = P[page]
        wz.step:SetText("Step " .. page .. " of " .. #P)
        wz.title:SetText(p.title)
        wz.text:SetText(p.text or "")
        if p.img then
            wz.img:SetTexture(IMG .. p.img)
            wz.img:Show(); wz.logo:Hide()
        else
            wz.img:Hide(); wz.logo:Show()
        end
        local how = {}
        for _, l in ipairs(p.how or {}) do how[#how + 1] = "–  " .. l end
        wz.how:SetText(table.concat(how, "\n"))
        -- the ticks under the text
        local th = wz.text:GetStringHeight() or 60
        local y = -52 - 26 - th - 18
        local nt = #(p.ticks or {})
        local step = 38
        if nt > 1 then step = math.max(30, math.min(38, math.floor((H - 56 - 34 + y) / (nt - 1)))) end
        for i, spec in ipairs(p.ticks or {}) do
            local t = TickRow(i)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", wz, "TOPLEFT", RX, y)
            t.label:SetText(spec[1])
            t.hint:SetText(spec[2] or "")
            t.cb.get, t.cb.set = spec[3], spec[4]
            t.cb:SetChecked(spec[3]() and true or false)
            t:Show()
            y = y - step
        end
        for i = #(p.ticks or {}) + 1, #wz.ticks do wz.ticks[i]:Hide() end
        -- where you are
        local n = #P
        for i, d in ipairs(wz.dots) do
            if i <= n then
                d:ClearAllPoints()
                d:SetPoint("BOTTOM", wz, "BOTTOM", (i - (n + 1) / 2) * 16, 24)
                if i == page then d:SetVertexColor(1, 0.82, 0, 1) else d:SetVertexColor(0.4, 0.33, 0.2, 1) end
                d:Show()
            else
                d:Hide()
            end
        end
        wz.back:SetShown(page > 1)
        wz.skip:SetShown(page < n)
        SetButtonText(wz.next, page == 1 and "Start" or page == n and "Done" or "Next")
    end
    function ns.ShowWizard(at)
        if InCombatLockdown() then ns.Print("The setup guide: after the fight.") return end
        if not wz then Build() end
        page = at or 1
        ns.ShowWizardPage()
        wz:Show()
        wz:Raise()
    end
    -- the first start: once, a moment after logging in (after a fight, if one's going on)
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(self, e)
        if e == "PLAYER_ENTERING_WORLD" then
            self:UnregisterEvent("PLAYER_ENTERING_WORLD")
            C_Timer.After(4, function()
                if not db() or db().wizardSeen then return end
                if InCombatLockdown() then pcall(self.RegisterEvent, self, "PLAYER_REGEN_ENABLED") return end
                ns.Safe("setup guide", ns.ShowWizard)
            end)
        elseif e == "PLAYER_REGEN_ENABLED" then
            self:UnregisterEvent("PLAYER_REGEN_ENABLED")
            if db() and not db().wizardSeen then ns.Safe("setup guide", ns.ShowWizard) end
        end
    end)
end)() end

-- ---------------------------------------------------------------- what's new (once after an update; /wx new)
-- After an update, once, a moment after logging in: what's new in each version since the one you last saw – a line
-- for each, with a Show button where there's something to see. Not on a first start (the setup guide shows then).
-- Every new feature gets a line here, and a tick in the setup guide.
do (function()
    local NEWS = {   -- newest first
        { v = "2.38.0", items = {
            { "Dispels", "A line mid-screen when you dispel something – what went, and off whom – and when an enemy dispels a buff off you, and who it was. Its own sounds; Unlock bars to move it.",
              "Interface\\Icons\\Spell_Holy_DispelMagic", function() if ns.DispelTest then ns.DispelTest() end end },
            { "Killboard: who's rising, who's falling", "A green arrow up or a red one down – how many places since a week ago – and what each did this week, or how long they've been quiet.",
              "up", function() if ns.ShowHistory then ns.ShowHistory("standings") end end },
            { "KOS: who, and both ways", "A KOS player's card says who added them, and when. Your list now goes out when you log in too – not only to those who log in after you. /wx kos: what went out and what came.",
              "skull", function() if ns.ShowHistory then ns.ShowHistory("kos") end end },
            { "Shield bar in a fight", "A Fire or Frost Ward cast mid-fight shows in its own colour with what it holds – \"448 +175\", or \"623 incl. 175\" when the game only gives the total.",
              "Interface\\Icons\\Spell_Ice_Lament", function() if ns.ShieldDemo then ns.ShieldDemo() end end },
            { "ON / OFF switches", "Every setting is a green or red switch now, with what it does under it.",
              "Interface\\Icons\\INV_Misc_Gear_01", function() if ns.OpenSettings then ns.OpenSettings() end end },
            { "The map button finds a free spot", "The WatchX button on the world map steps around other addons' buttons. Shift-drag it to put it where you want.",
              "skull", nil },
            { "Every part in the setup guide", "The wand timer, +Combat / -Combat, the AFK alerts, rare spots and the minimap button have their switches in the guide too.",
              "note", function() if ns.ShowWizard then ns.ShowWizard() end end },
        } },
    }
    ns.NEWS = NEWS
    local function Parts(v) local t = {} for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end return t end
    local function Newer(a, b)   -- a later than b
        local x, y = Parts(a), Parts(b)
        for i = 1, math.max(#x, #y) do
            local p, q = x[i] or 0, y[i] or 0
            if p ~= q then return p > q end
        end
        return false
    end
    ns.VersionNewer = Newer
    -- the versions to tell of: later than `seen`, up to this one – newest first, three at most
    local function Since(seen, cur)
        local t = {}
        for _, n in ipairs(NEWS) do
            if (not seen or Newer(n.v, seen)) and not Newer(n.v, cur) and #t < 3 then t[#t + 1] = n end
        end
        return t
    end
    local nw
    local W = 620
    local function Build()
        nw = CreateFrame("Frame", "WatchXNews", UIParent)
        nw:SetSize(W, 300)
        nw:SetPoint("CENTER", 0, 40)
        nw:SetFrameStrata("DIALOG")
        nw:SetToplevel(true)
        nw:SetMovable(true)
        nw:EnableMouse(true)
        nw:RegisterForDrag("LeftButton")
        nw:SetClampedToScreen(true)
        nw:SetScript("OnDragStart", nw.StartMoving)
        nw:SetScript("OnDragStop", nw.StopMovingOrSizing)
        nw.head = Window(nw, "What's new in WatchX")
        tinsert(UISpecialFrames, "WatchXNews")
        CloseX(nw, function() nw:Hide() end)
        nw.rows, nw.heads = {}, {}
        nw.ok = FlatButton(nw, "Got it", 100, 24, function() nw:Hide() end)
        nw.ok:SetPoint("BOTTOMRIGHT", nw, "BOTTOMRIGHT", -20, 16)
        nw.guide = FlatButton(nw, "Setup guide", 110, 24, function() nw:Hide(); if ns.ShowWizard then ns.ShowWizard() end end)
        nw.guide:SetPoint("BOTTOMLEFT", nw, "BOTTOMLEFT", 20, 16)
        nw.hint = nw:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        nw.hint:SetPoint("BOTTOM", nw, "BOTTOM", 0, 22)
        nw.hint:SetText("/wx new – this again")
    end
    local function Icon(tex, spec)
        if ns.IC[spec] then ns.SetIC(tex, ns.IC[spec]) return end
        if spec == "up" or spec == "down" then tex:SetTexture(IC_PATH .. spec); tex:SetTexCoord(0, 1, 0, 1) return end
        tex:SetTexture(spec)
        tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    local function Row(i)
        local r = nw.rows[i]
        if r then return r end
        r = CreateFrame("Frame", nil, nw)
        r:SetSize(W - 40, 46)
        r.box = ns.KBField(CreateFrame("Frame", nil, r))
        r.box:SetSize(36, 36)
        r.box:SetPoint("TOPLEFT", r, "TOPLEFT", 0, 0)
        r.icon = r.box:CreateTexture(nil, "ARTWORK")
        r.icon:SetPoint("TOPLEFT", 3, -3); r.icon:SetPoint("BOTTOMRIGHT", -3, 3)
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        r.name:SetPoint("TOPLEFT", r.box, "TOPRIGHT", 10, -1)
        r.name:SetJustifyH("LEFT")
        r.text = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.text:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -4)
        r.text:SetWidth(W - 40 - 46 - 80)
        r.text:SetJustifyH("LEFT")
        r.text:SetSpacing(2)
        r.try = FlatButton(r, "Show", 64, 22, function() if r.fn then ns.Safe("what's new", r.fn) end end)
        r.try:SetPoint("TOPRIGHT", r, "TOPRIGHT", 0, -6)
        nw.rows[i] = r
        return r
    end
    local function Fill(list)
        nw.head:SetText("What's new in WatchX " .. list[1].v)
        local y, n = -50, 0
        for _, hd in ipairs(nw.heads) do hd:Hide() end
        for vi, ver in ipairs(list) do
            if #list > 1 then
                local hd = nw.heads[vi] or nw:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                nw.heads[vi] = hd
                hd:ClearAllPoints()
                hd:SetPoint("TOPLEFT", nw, "TOPLEFT", 22, y)
                hd:SetText("VERSION " .. ver.v)
                hd:SetTextColor(0.8, 0.64, 0.3)
                hd:Show()
                y = y - 20
            end
            for _, it in ipairs(ver.items) do
                n = n + 1
                local r = Row(n)
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", nw, "TOPLEFT", 20, y)
                Icon(r.icon, it[3])
                r.name:SetText(it[1])
                r.text:SetText(it[2])
                r.fn = it[4]
                r.try:SetShown(it[4] ~= nil)
                local th = tonumber(r.text:GetStringHeight()) or 26
                local rh = math.max(46, 22 + th + 10)
                r:SetHeight(rh)
                r:Show()
                y = y - rh
            end
            y = y - 8
        end
        for i = n + 1, #nw.rows do nw.rows[i]:Hide() end
        nw:SetHeight(-y + 56)
    end
    -- all: /wx new (the latest, whatever you've seen)
    function ns.ShowNews(list)
        local cur = ns.GetVersion and ns.GetVersion() or "?"
        list = list or Since(nil, cur)
        if #list == 0 then list = { NEWS[1] } end
        if not nw then Build() end
        Fill(list)
        nw:Show()
        nw:Raise()
    end
    -- after logging in: new since you last saw it? (a first start: the setup guide instead)
    local ev = CreateFrame("Frame")
    function ns.NewsAuto()
        if not db() then return end
        local cur = ns.GetVersion and ns.GetVersion() or "?"
        local seen = db().newsSeen
        if seen == cur then return end
        if not db().wizardSeen or (WatchXWizard and WatchXWizard:IsShown()) then db().newsSeen = cur return end
        if InCombatLockdown() then pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED") return end
        local list = Since(seen, cur)
        db().newsSeen = cur
        if #list > 0 then ns.ShowNews(list) end
    end
    pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(self, e)
        self:UnregisterEvent(e)
        if e == "PLAYER_ENTERING_WORLD" then
            C_Timer.After(6, function() ns.Safe("what's new", ns.NewsAuto) end)   -- (after the setup guide's moment)
        else
            ns.Safe("what's new", ns.NewsAuto)
        end
    end)
end)() end
