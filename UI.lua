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
        if TH.tint then f:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1) end   -- (Dark: a plain edge in its grey)
    else
        Flat(f, 0.97)
    end
    local glow = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    glow:SetPoint("TOPLEFT", f, "TOPLEFT", 6, -6)
    glow:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    glow:SetHeight(36)
    glow:SetColorTexture(1, 1, 1, 1)
    local ok = CreateColor and glow.SetGradient
        and pcall(glow.SetGradient, glow, "VERTICAL", CreateColor(ns.Tone(0.8, 0.64, 0.3, 0)), CreateColor(ns.Tone(0.8, 0.64, 0.3, 0.09)))
    if not ok then glow:SetColorTexture(ns.Tone(0.8, 0.64, 0.3, 0.04)) end
    local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ns.TitleFont(text, 16)
    text:SetTextColor(ns.GOLD_HI[1], ns.GOLD_HI[2], ns.GOLD_HI[3])
    text:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -13)
    text:SetText(title or "")
    f.plateText, f.titleGlow = text, glow
    return text
end

-- The look: "forever" – WoW Forever's gold on warm stone (normal) – "era" – the old Classic Era UI: silver edges
-- (the old dialog border), cool black, gold headings – or "dark": near black, thin grey edges, light headings (the
-- gold left for keys and commands). Every frame takes its colours from here as it's made, so the theme is set when
-- the saved settings load, before any frame is built; a change shows after a reload.
do
local THEMES = {
    forever = { label = "Forever – gold", bg = { 0.05, 0.045, 0.04, 0.92 }, edge = { 0.80, 0.64, 0.30, 1 },
        stone = { 0.102, 0.086, 0.067 }, head = { 0.8, 0.64, 0.3 }, border = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border" },
    era = { label = "Classic Era – silver", bg = { 0.035, 0.035, 0.04, 0.92 }, edge = { 0.78, 0.78, 0.82, 1 },
        stone = { 0.065, 0.065, 0.072 }, head = { 1, 0.82, 0 }, border = "Interface\\DialogFrame\\UI-DialogBox-Border" },
    dark = { label = "Dark – black", bg = { 0.012, 0.012, 0.014, 0.95 }, edge = { 0.42, 0.42, 0.45, 1 },
        stone = { 0.03, 0.03, 0.034 }, head = { 0.88, 0.88, 0.9 }, border = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14, inset = 3, tint = true },
}
ns.THEME_ORDER = { "forever", "era", "dark" }
ns.THEMES = THEMES
-- the look when none is chosen: the silver one beside another addon's classic look of the game (it follows it: on
-- with it, off without), else Forever's gold
function ns.ThemeAuto() return (ns.GameWin and ns.GameWin.Classic and ns.GameWin.Classic()) and "era" or "forever" end
function ns.ThemeName() local t = db() and db().theme return THEMES[t or ""] and t or ns.ThemeAuto() end
function ns.ApplyTheme(name)
    local t = THEMES[name or ""] or THEMES.forever
    TH.name = THEMES[name or ""] and name or "forever"
    for i = 1, 4 do BG[i], EDGE[i] = t.bg[i], t.edge[i] end
    for i = 1, 3 do ns.STONE[i], TH.head[i] = t.stone[i], t.head[i] end
    WINDOW_LOOK.edgeFile = t.border
    WINDOW_LOOK.edgeSize = t.edgeSize or 24
    local inset = t.inset or 6
    for _, k in ipairs({ "left", "right", "top", "bottom" }) do WINDOW_LOOK.insets[k] = inset end
    TH.tint = t.tint
end
function ns.WindowBorder() return WINDOW_LOOK.edgeFile end   -- (tests)
-- A warm colour of the gold look (a background, an edge, a highlight) in the theme's: as it is, or – Classic Era –
-- the same lightness in a cool silver grey, or – Dark – a plain grey a little darker.
function ns.Tone(r, g, b, a)
    if TH.name == "era" then
        local l = 0.3 * r + 0.59 * g + 0.11 * b
        return l, l, math.min(1, l * 1.06), a or 1
    elseif TH.name == "dark" then
        local l = (0.3 * r + 0.59 * g + 0.11 * b) * 0.85
        return l, l, math.min(1, l * 1.04), a or 1
    end
    return r, g, b, a or 1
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
-- The buttons in the Enemies list's title: four of your choice (right-click one, or Settings > Enemies list), and the
-- settings – always there, at the line's right end. ic: one of WatchX's icons (ns.IC), tex: the game's.
ns.TITLE_BTNS = {
    { key = "planner", name = "PvP planner", ic = "banner", tip = "what your rank gear costs, what you have, the battlegrounds left  ·  /wx plan",
      run = function() if ns.TogglePlanner then ns.TogglePlanner() end end },
    { key = "standings", name = "Killboard", ic = "crown", tip = "you, your guild and your friends ranked by KOS kills  ·  /wx standings",
      run = function() ns.ShowHistory("standings") end },
    { key = "me", name = "Me", ic = "head", tip = "your own page: kills, deaths, bounties  ·  /wx me", run = function() ns.ShowHistory("me") end },
    { key = "all", name = "All players", ic = "swords", tip = "everyone you've met, newest first", run = function() ns.ShowHistory("all") end },
    { key = "kos", name = "KOS", ic = "skull", tip = "your kill-on-sight list", run = function() ns.ShowHistory("kos") end },
    { key = "guilds", name = "Guilds", ic = "tabard", tip = "every guild you've met – KOS guilds first", run = function() ns.ShowHistory("guilds") end },
    { key = "wanted", name = "Wanted", ic = "coin", tip = "every bounty: who, how much, who posted it", run = function() ns.ShowHistory("wanted") end },
    { key = "bounty", name = "Post a bounty", tex = "Interface\\Icons\\INV_Misc_Coin_01", tip = "gold on a player's head – your target, or a name you type",
      run = function() if ns.ShowBounty then ns.ShowBounty() end end },
    { key = "notes", name = "Notes", ic = "note", tip = "the players you wrote a note on", run = function() ns.ShowHistory("notes") end },
    { key = "avoid", name = "Avoid list", ic = "pass", tip = "players on your side you don't want to group with", run = function() ns.ShowHistory("avoid") end },
    { key = "good", name = "Good list", ic = "friend", tip = "players on your side you'd gladly play with again  ·  /wx good", run = function() ns.ShowHistory("good") end },
    { key = "death", name = "Your last death", ic = "bone", tip = "who was on you, and how much each dealt – in the chat  ·  /wx death",
      run = function() if SlashCmdList and SlashCmdList.WATCHX then SlashCmdList.WATCHX("death") end end },
    { key = "online", name = "Who's online", ic = "friend", tip = "your guild and friends with WatchX, and where – in the chat  ·  /wx online",
      run = function() if ns.GuildMap and ns.GuildMap.Who then ns.GuildMap.Who.Command() end end },
    { key = "sell", name = "Sell portals", tex = "Interface\\Icons\\Spell_Arcane_PortalIronForge",
      tip = "start or stop selling portals: who wants one in chat, your price whispered  ·  /wx sell",
      show = function() local _, c = UnitClass("player"); return c == "MAGE" end,
      now = function() return "Now: " .. ((ns.Sell and ns.Sell.on) and "|cff40ff40selling|r" or "off") end,
      run = function() if ns.SellToggle then ns.SellToggle() end end },
    { key = "unlock", name = "Unlock bars", tex = "Interface\\Icons\\INV_Misc_Key_03", tip = "drag WatchX's bars where you want them – click again: locked",
      run = function() if ns.ToggleUnlock then ns.ToggleUnlock() end end },
    { key = "journal", name = "Journal", tex = "Interface\\Icons\\INV_Misc_Book_11", tip = "your dungeon runs, your gold in and out, your trades  ·  /wx journal",
      run = function() if ns.Journal then ns.Journal.Toggle() end end },
    { key = "whispers", name = "Chat", tex = "Interface\\Icons\\INV_Letter_15", tip = "your whispers, your guild's chat and your friends in one window  ·  /wx w",
      run = function() if ns.Whispers then ns.Whispers.Toggle() end end },
    { key = "setup", name = "Setup guide", tex = "Interface\\Icons\\INV_Misc_Book_09", tip = "a page for each part of WatchX, with ticks  ·  /wx setup",
      run = function() if ns.ShowWizard then ns.ShowWizard() end end },
}
ns.TITLE_SETTINGS = { key = "settings", name = "Settings", ic = "gear", tip = "WatchX's settings  ·  /wx", run = function() ns.ToggleSettings() end }
ns.TITLE_SLOTS = 4
function ns.TitleBtnSpec(k)
    if k == "settings" then return ns.TITLE_SETTINGS end
    for _, e in ipairs(ns.TITLE_BTNS) do if e.key == k then return e end end
end
-- the four chosen (each a key, or "none"): the planner, the Killboard and your page unless you picked others
function ns.TitleBtns()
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
    local t = ns.TitleBtns()
    t[slot] = (k ~= "settings" and ns.TitleBtnSpec(k)) and k or "none"
    db().titleBtns = t
    if ns.NearbyTitleMode() ~= "buttons" and t[slot] ~= "none" then db().nearbyTitle = "buttons" end   -- (picked one: shown)
    if ns.TitleBtnsChanged then ns.TitleBtnsChanged() end
    if ns.RefreshPvPOptions then ns.RefreshPvPOptions() end
end
-- an icon in a line of text, for a button's spec
function ns.TitleBtnIcon(e, size)
    if not e then return "" end
    if e.ic then return ns.IT(e.ic, size) end
    return ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t"):format(e.tex, size or 14, size or 14)
end
function ns.TitleBtnPaint(tex, e)
    if not e then tex:SetTexture(nil) return end
    if e.ic then ns.SetIC(tex, ns.IC[e.ic]) else tex:SetTexture(e.tex); tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
end
-- what to put in one place: each button once (one already in another place: they swap), or nothing
function ns.TitleBtnMenu(anchor, slot)
    local cur = ns.TitleBtns()
    local items = {}
    for _, e in ipairs(ns.TITLE_BTNS) do
      if not e.show or e.show() then   -- (Sell portals: mages)
        local at
        for i, k in ipairs(cur) do if k == e.key then at = i end end
        local text = ns.TitleBtnIcon(e, 14) .. "  " .. (at == slot and ("|cffffd100" .. e.name .. "|r") or e.name)
            .. (at and at ~= slot and "  |cff808080(swaps)|r" or "")
        items[#items + 1] = { text, function()
            if at and at ~= slot then ns.SetTitleBtn(at, cur[slot]) end
            ns.SetTitleBtn(slot, e.key)
        end }
      end
    end
    items[#items + 1] = { head = true, "" }
    items[#items + 1] = { (cur[slot] == "none" and "|cffffd100Nothing here|r" or "Nothing here"), function() ns.SetTitleBtn(slot, "none") end }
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

function ns.TabState(b, on)
    b:SetAlpha(on and 1 or 0.55)
    if b.SetBackdropBorderColor then
        if on then b:SetBackdropBorderColor(ns.Tone(1, 0.82, 0.2, 1)) else b:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 0.6) end
    end
    if b.SetBackdropColor then
        if on then b:SetBackdropColor(ns.Tone(0.20, 0.155, 0.09, 0.98)) else b:SetBackdropColor(ns.Tone(0.12, 0.10, 0.07, 0.96)) end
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
        b:SetBackdropColor(ns.Tone(0.12, 0.10, 0.07, 0.96))
        b:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 0.9)
    else
        Flat(b, 0.96)
    end
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -2)
    hl:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
    hl:SetColorTexture(ns.Tone(1, 0.82, 0.25, 0.14))
    if b.SetPushedTextOffset then b:SetPushedTextOffset(1, -1) end
    return b
end
-- A choice of several (a drop-down): a dark field with what's chosen – white, on the left – and the game's own
-- drop-down arrow on the right; a click lists them all, the one in use ticked (ns.ShowMenu). Every list button in
-- WatchX looks like this, so a choice never looks like a button that does something.
function ns.DropLook(b)
    if b.dropArt then return b end
    b.dropArt = true
    if b.SetBackdropColor then
        b:SetBackdropColor(ns.Tone(0.035, 0.03, 0.025, 0.96))
        b:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 0.6)
    end
    local h = math.max(16, tonumber(b:GetHeight()) or 20)
    local a = b:CreateTexture(nil, "OVERLAY")
    a:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    a:SetSize(h + 2, h + 2)
    a:SetPoint("RIGHT", b, "RIGHT", 1, 0)
    b.arrow = a
    local lit = b:CreateTexture(nil, "HIGHLIGHT")
    lit:SetTexture("Interface\\Buttons\\UI-Common-MouseHilight")
    lit:SetBlendMode("ADD")
    lit:SetAllPoints(a)
    b:HookScript("OnMouseDown", function(self) if self:IsEnabled() then a:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Down") end end)
    b:HookScript("OnMouseUp", function() a:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up") end)
    return b
end
-- what's chosen, in the field (too long: the small font, then cut with "…")
function ns.DropText(b, text)
    ns.DropLook(b)
    b:SetNormalFontObject("GameFontHighlight")
    b:SetHighlightFontObject("GameFontHighlight")
    b:SetDisabledFontObject("GameFontDisable")
    b:SetText(text)
    local fs = b:GetFontString()
    if not fs then return end
    fs:ClearAllPoints()
    fs:SetPoint("LEFT", b, "LEFT", 8, 0)
    fs:SetPoint("RIGHT", b.arrow, "LEFT", 0, 0)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    if (fs:GetStringWidth() or 0) > (b:GetWidth() or 0) - (b.arrow:GetWidth() or 20) - 10 then
        b:SetNormalFontObject("GameFontHighlightSmall")
        b:SetHighlightFontObject("GameFontHighlightSmall")
        b:SetDisabledFontObject("GameFontDisableSmall")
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
    local box = cb:CreateTexture(nil, "BACKGROUND")
    box:SetSize(16, 16)
    box:SetPoint("CENTER", cb, "CENTER", 0, 0)
    box:SetColorTexture(ns.Tone(0.05, 0.045, 0.04, 0.95))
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
    hl:SetColorTexture(ns.Tone(1, 0.82, 0.25, 0.2))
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
    cb:SetScript("PostClick", function(self)   -- (a click: after the page's own OnClick – and the dots in the page list)
        Paint(self)
        if ns.PaintNav then ns.PaintNav() end
    end)
    Paint(cb)
    return cb
end
-- A setting's row: the switch, its name beside it, what it does under it – on two lines when it's long (never past
-- the page's edge: 480 wide when the page doesn't say). Returns the switch, the name and how tall the row is.
function ns.SwitchRow(parent, x, y, label, hint, width)
    width = width or 480
    local cb = ns.Switch(parent)
    cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 4, y - 3)
    local name = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", cb, "TOPRIGHT", 8, -1)
    name:SetWidth(width); name:SetJustifyH("LEFT"); name:SetWordWrap(false)
    name:SetText(label)
    if hint and hint ~= "" then
        local h = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
        h:SetWidth(width); h:SetJustifyH("LEFT"); h:SetWordWrap(true)
        if h.SetMaxLines then h:SetMaxLines(2) end
        h:SetText(hint)
        name.hint = h
        cb.nameFS = name
        local two = (tonumber(h:GetStringHeight()) or 0) > 16   -- (a second line: the row that much taller)
        return cb, name, two and 50 or 38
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

-- A section's title on a settings page – the same on every page: the title font in gold, a thin line under it.
-- (Hidden or shown, its line goes with it.)
function ns.SectionHead(page, x, y, text, w)
    local h = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ns.TitleFont(h, 13)
    h:SetTextColor(ACCENT[1], ACCENT[2], ACCENT[3])
    if x then h:SetPoint("TOPLEFT", page, "TOPLEFT", x, y) end
    if text then h:SetText(text) end
    local line = page:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 0.22)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -3)
    line:SetWidth(w or 600)
    h.line = line
    local show, hide, setShown = h.Show, h.Hide, h.SetShown
    function h:Show() show(self); line:Show() end
    function h:Hide() hide(self); line:Hide() end
    function h:SetShown(v) setShown(self, v); line:SetShown(v and true or false) end
    return h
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

-- Where a frame is, kept against the middle of the screen (its own point – TOPLEFT, TOP … – so it grows the way it
-- did): a new resolution or UI scale keeps the layout in the middle. (Kept against the bottom left corner before:
-- after such a change everything sat off to one side.)
local function SavePoint(frame, key)
    local p, rel = frame:GetPoint()
    if not p then return end
    local hung = rel and rel ~= UIParent   -- hangs on another frame: keep where it is now, against the screen
    if hung then p = "TOPLEFT" end
    local l, r, t, b = frame:GetLeft(), frame:GetRight(), frame:GetTop(), frame:GetBottom()
    if not (l and r and t and b) then return end
    local x = p:find("LEFT") and l or p:find("RIGHT") and r or (l + r) / 2
    local y = p:find("TOP") and t or p:find("BOTTOM") and b or (t + b) / 2
    local sc = frame:GetScale() or 1   -- (its own units: the screen's divided by its scale)
    x, y = x - UIParent:GetWidth() / 2 / sc, y - UIParent:GetHeight() / 2 / sc
    db()[key] = { p, "CENTER", x, y }
    if not hung and not (InCombatLockdown() and frame.IsProtected and frame:IsProtected()) then
        frame:ClearAllPoints()
        frame:SetPoint(p, UIParent, "CENTER", x, y)
    end
end

ns.pointFrames = {}   -- frame -> its saved point's key (the "To the middle" button moves them)
local function LoadPoint(frame, key, default)
    local pt = db()[key] or default
    frame:ClearAllPoints()
    frame:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4])
    ns.pointFrames[frame] = key
    -- one saved the old way (against the bottom left corner): kept against the middle from now on
    if db()[key] and pt[2] ~= "CENTER" and C_Timer then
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
    text = "Put every WatchX bar back where it starts – its size and look too?\n\nThe game reloads after.",
    button1 = YES, button2 = NO,
    OnAccept = function() if ns.ResetLayout then ns.ResetLayout() end; ReloadUI() end,
    timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
}
StaticPopupDialogs["WATCHX_RESETALL"] = {
    text = "Put all WatchX settings back to the start?\n\nYour lists stay: KOS, enemies, bounties, notes, the Killboard, the rare watch list, your phone setup and profiles. The game reloads after.",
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
    local sample = "  |cff9d9d9d" .. (opts and opts.sample or "2239 / 59%") .. "|r"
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
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            hl:SetBlendMode("ADD")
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
        r.words:SetText((key == cur and "|cffffd100> " or "|cffffffff") .. name .. sample)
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
function ns.BarFontRow(page, x, ctrl, y)
    local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lab:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 4)
    lab:SetText("Font")
    local b = FlatButton(page, "", 150, 20)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", ctrl, y - 1)
    local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    h:SetPoint("LEFT", b, "RIGHT", 10, 0)
    h:SetText("the words on all WatchX's bars · /wx font")
    local function Refresh() ns.DropText(b, ns.BarFontName()) end
    b:SetScript("OnClick", function(self) ns.ToggleFontMenu(self) end)
    ns.barFontRows = ns.barFontRows or {}
    table.insert(ns.barFontRows, Refresh)
    Refresh()
    return Refresh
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

-- A choice, the same everywhere: the button says what's chosen, with a "v"; a click lists them all – the chosen one
-- ticked – and you pick one. (A button with "»" only ever takes you to another page.)
-- opts: { { value, "Label", "a short word on it (grey)" }, … } or a function giving them.
ns.PICK_TICK, ns.PICK_NONE = "|TInterface\\RaidFrame\\ReadyCheck-Ready:14|t ", "|T:14:14|t "
function ns.PickButton(b, title, opts, get, set, after)
    local function list() return type(opts) == "function" and opts() or opts end
    local function label(v)
        for _, o in ipairs(list()) do if o[1] == v then return o[2] end end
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
    if t then t:SetVertexColor(ns.Tone(0.75, 0.65, 0.45)) end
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
    -- each page: its icon, and (a part you switch on or off) a dot – green: on, grey: off – and what it is, when you
    -- point at it
    local function D() return ns.db or {} end
    local NAV = {
        { group = "GENERAL" },
        { "main", "WatchX", icon = LOGO, tip = "Every part of WatchX on one page, each with its switch – and the look and sizes" },
        { "alerts", "Alerts & scan", icon = "INV_Misc_Spyglass_03", on = function() return D().scanOn ~= false end,
          tip = "The rare scan (rares and names you add), alerts on your screen and phone – the phone set up here" },
        { group = "PVP" },
        { "enemies", "Enemies list", icon = "INV_BannerPVP_02", on = function() return D().nearby and true or false end,
          tip = "The enemy players around you, the warning cards, stealth" },
        { "plates", "Nameplates", icon = "INV_Misc_Head_Human_01", on = function() return D().plateIcons == true end,
          tip = "Class, healer and KOS icons over enemy players' nameplates" },
        { "enemycds", "Enemy cooldowns", icon = "INV_Misc_PocketWatch_01", on = function() return D().enemyCds ~= false end,
          tip = "The big cooldowns enemy players have used, each until it's back" },
        { "kos", "KOS & bounties", icon = "INV_Misc_Bone_HumanSkull_01",
          tip = "Kill on sight, WANTED bounties shared with your guild and friends, the Killboard" },
        { "planner", "PvP planner", icon = "INV_Misc_Note_01", tip = "Your PvP gear and what you still need for it" },
        { "avoid", "Avoid & Good", icon = "Ability_Rogue_Sprint", tip = "Players you'd rather not meet – warned when they're near; and the ones you'd gladly play with again" },
        { group = "YOUR BARS" },
        { "resources", "Health & power", icon = "INV_Potion_51", on = function() return D().resBar == true end,
          tip = "Your health and mana mid-screen: the mana tick, the 5-second rule, what a spell will cost" },
        { "castbar", "Cast bar", icon = "Spell_Frost_FrostBolt02", on = function() return D().castBar == true end,
          tip = "Your casts: icon, name, time and latency – and your wand shots, if you like" },
        { "swing", "Swing & wand timer", icon = "INV_Sword_04", on = function() return D().swingTimer ~= false or D().wandTimer ~= false end,
          tip = "Your next melee swing and wand shot, on thin bars mid-screen" },
        { "shield", "Shield", icon = "Spell_Holy_PowerWordShield", on = function() return D().shieldBar ~= false end,
          tip = "How much your shields still soak up – Power Word: Shield, Ice Barrier, wards, potions" },
        { "range", "Range", icon = "Ability_Hunter_SniperShot", on = function() return D().plateRange ~= false end,
          tip = "How far your target is – melee, in range, out of range, and the yards" },
        { "flow", "Combat text", icon = "Ability_Rogue_Eviscerate", on = function() return D().flowOn == true end,
          tip = "Your hits, heals, loot, XP and honor rising mid-screen, with icons" },
        { "gear", "Gear & trinkets", icon = "INV_Chest_Chain_15", on = function() return D().gearOn == true end,
          tip = "Your gear and trinkets on bars: swap with a click, your sets, a trinket queue" },
        { group = "YOUR CLASS" },
        { "combo", "Combo points", icon = "Ability_Rogue_SliceDice", on = function() return D().comboGlow ~= false end,
          tip = "Your combo points: where, how big, the glow at five",
          only = function() local _, c = UnitClass("player"); return c == "ROGUE" or c == "DRUID" end },
        { "procs", "Procs & cooldowns", icon = "Ability_CriticalStrike", on = function() return D().procs ~= false or D().procBuffs ~= false end,
          tip = "Big text and icon when a proc lights up; your trinkets' procs and buffs; a cooldown's icon when it's back" },
        { "sell", "Portal seller", icon = "Spell_Arcane_PortalIronForge", on = function() return D().sellOn ~= false end,
          tip = "Who wants a portal, from chat – click one and it's cast, your price whispered",
          only = function() return select(2, UnitClass("player")) == "MAGE" end },
        { "restock", "Restock", icon = "INV_Misc_Bag_10", on = function() return D().restockOn == true end,
          tip = "Your reagents, poisons and more, bought up to your max at a vendor" },
        { group = "LEVELING" },
        { "level", "XP boosts", icon = "Spell_Nature_Sleep", on = function() return D().levelHelper ~= false end,
          tip = "Rested, XP food, the sleeping bag and more – below max level" },
        { "buffs", "Buff warnings", icon = "Spell_Holy_BorrowedTime", on = function() return D().buffWarn ~= false end,
          tip = "A warning before and when a buff runs out" },
        { "rebuff", "Rebuff icons", icon = "Spell_Frost_FrostArmor02", on = function() return D().rebuffOn ~= false end,
          tip = "An icon for each of your own buffs you're missing – click it to cast" },
        { "ranks", "Spell ranks", icon = "INV_Misc_Book_09", on = function() return D().rankCheck ~= false end,
          tip = "A new rank learned: put it on your action bars?" },
        { "journal", "Journal", icon = "INV_Misc_Book_11", on = function() return D().journalRuns ~= false or D().journalGold ~= false end,
          tip = "Your dungeon runs – time, loot, gold, XP, how many this hour – and every copper in and out" },
        { group = "GUILD & CHAT" },
        { "guildmap", "Guild on the map", icon = "INV_Misc_Map_01", on = function() return D().guildMap ~= false end,
          tip = "Guild members with WatchX as dots on your map, and you on theirs" },
        { "whispers", "Chat", icon = "INV_Letter_15", on = function() return D().whispersOn ~= false end,
          tip = "Your whispers, your guild's chat and your friends in one window – an icon on screen to open it, emoji" },
    }
    local DOT_ON, DOT_OFF = "Interface\\COMMON\\Indicator-Green", "Interface\\COMMON\\Indicator-Gray"
    -- the dots, as things are now (the window opened, a page shown, any switch clicked)
    function ns.PaintNav()
        if not (win and win.navButtons) then return end
        for _, b in ipairs(win.navButtons) do
            if b.on and b.dot then
                local ok, v = pcall(b.on)
                b.dot:SetTexture((ok and v) and DOT_ON or DOT_OFF)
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
        by:SetText("v" .. tostring(ns.GetVersion and ns.GetVersion() or "?"))
        win.exp = Button(win, "Export / import", 122, 22, function() ns.ShowExport() end)
        win.exp:SetPoint("TOPRIGHT", win, "TOPRIGHT", -40, -13)
        win.exp:SetScript("OnEnter", function(self)
            Tip(self, "Export / import", "All of WatchX as one text: every setting, the alert profiles, the Enemies "
                .. "history, KOS and bounties – for all your characters. Keep it, or move it to another PC.")
        end)
        win.exp:SetScript("OnLeave", GameTooltip_Hide)
        -- Unlock / Lock the bars, right here (the window stays open)
        -- this character's profile (all the settings and bars): use another, copy one into it, a new one (Profiles.lua)
        win.prof = Button(win, "Profile", 140, 22, function(self) if ns.Setups then ns.Setups.ToggleMenu(self) end end)
        win.prof:SetPoint("RIGHT", win.exp, "LEFT", -8, 0)
        win.prof:SetScript("OnEnter", function(self) if ns.Setups then ns.Setups.Tip(self) end end)
        win.prof:SetScript("OnLeave", GameTooltip_Hide)
        if ns.Setups then ns.Setups.PaintButton(win.prof) end
        win.lock = Button(win, "Unlock bars", 112, 22, function()
            if ns.IsMoving and ns.IsMoving() then ns.StopMove() else ns.StartMove(true) end
        end)
        win.lock:SetPoint("RIGHT", win.prof, "LEFT", -8, 0)
        -- the setup guide again (the first-start pages: what each part is, and ticks for it)
        win.guide = Button(win, "Setup guide", 102, 22, function() if ns.ShowWizard then win:Hide(); ns.ShowWizard() end end)
        win.guide:SetPoint("RIGHT", win.lock, "LEFT", -8, 0)
        win.guide:SetScript("OnEnter", function(self) Tip(self, "Setup guide", "A page for each part of WatchX: what it does, how to use it, and ticks to switch it on or off. Also /wx setup.") end)
        win.guide:SetScript("OnLeave", GameTooltip_Hide)
        win.news = Button(win, "What's new", 94, 22, function() if ns.ShowNews then win:Hide(); ns.ShowNews() end end)
        win.news:SetPoint("RIGHT", win.guide, "LEFT", -8, 0)
        win.news:SetScript("OnEnter", function(self) Tip(self, "What's new", "What's new in this version of WatchX. It shows once by itself after an update. Also /wx new.") end)
        win.news:SetScript("OnLeave", GameTooltip_Hide)
        win.lock:SetScript("OnEnter", function(self)
            Tip(self, (ns.IsMoving and ns.IsMoving()) and "Lock bars" or "Unlock bars",
                "Unlocked, you can drag the bars and icons, and size them by their bottom edge or the wheel. "
                .. "This window shrinks to this line and fades while you do – point at it to see it, Lock bars to get it back.")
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
        local y = -32   -- (under the search box – built once the pages' place is made, below)
        local nPages = 0
        for _, it in ipairs(NAV) do if not it.group and not (it.only and not it.only()) then nPages = nPages + 1 end end
        local ROW = nPages > 24 and 17 or nPages > 23 and 18 or nPages > 22 and 19 or 20   -- (more than 22: a line a little closer, so all still fit)
        for _, it in ipairs(NAV) do
            if it.only and not it.only() then   -- (a page for another class: not in the list – the combo points, the portal seller)
            elseif it.group then   -- (7 groups, up to 22 pages: 20 a line – more: 19, 18, 17 – so all fit under the search and over the "/wx" line)
                y = y - 3
                local h = nav:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                h:SetPoint("TOPLEFT", nav, "TOPLEFT", 12, y)
                h:SetText(it.group)
                h:SetTextColor(EDGE[1], EDGE[2], EDGE[3])
                y = y - 13
            else
                local b = CreateFrame("Button", nil, nav)
                b:SetSize(174, ROW)
                b:SetPoint("TOPLEFT", nav, "TOPLEFT", 0, y)
                b.sel = b:CreateTexture(nil, "BACKGROUND")
                b.sel:SetAllPoints()
                b.sel:SetColorTexture(ns.Tone(1, 0.82, 0.25, 0.13))
                b.bar = b:CreateTexture(nil, "ARTWORK")
                b.bar:SetPoint("TOPLEFT"); b.bar:SetPoint("BOTTOMLEFT")
                b.bar:SetWidth(3)
                b.bar:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
                local hl = b:CreateTexture(nil, "HIGHLIGHT")
                hl:SetAllPoints()
                hl:SetColorTexture(1, 1, 1, 0.06)
                b.icon = b:CreateTexture(nil, "ARTWORK")
                b.icon:SetSize(15, 15)
                b.icon:SetPoint("LEFT", b, "LEFT", 13, 0)
                if it.icon == LOGO then b.icon:SetTexture(LOGO)
                else
                    b.icon:SetTexture("Interface\\Icons\\" .. it.icon)
                    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                end
                b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
                b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
                b.text:SetText(it[2])
                b.key = it[1]
                if it.on then   -- (a part with a switch: on or off at a glance)
                    b.on = it.on
                    b.dot = b:CreateTexture(nil, "OVERLAY")
                    b.dot:SetSize(12, 12)
                    b.dot:SetPoint("RIGHT", b, "RIGHT", -8, 0)
                end
                b:SetScript("OnClick", function() ns.OpenWindow(it[1]) end)
                b:SetScript("OnEnter", function(self)
                    local state = self.on and (self.isOn and "|cff40ff40On|r" or "|cff999999Off – its switch is at the top of its page|r") or nil
                    Tip(self, it[2], it.tip .. (state and ("\n" .. state) or ""))
                end)
                b:SetScript("OnLeave", GameTooltip_Hide)
                win.navButtons[#win.navButtons + 1] = b
                y = y - ROW
            end
        end
        local made = nav:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        made:SetPoint("BOTTOMLEFT", nav, "BOTTOMLEFT", 12, 10)
        made:SetText("/wx setup · /wx commands")
        content = CreateFrame("Frame", nil, win)
        content:SetPoint("TOPLEFT", nav, "TOPRIGHT", 6, -2)
        content:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -8, 8)
        ns.BuildSettingsSearch(nav)   -- (a search box on top: any setting on any page – its list where the pages are)
        win:Hide()
    end
    -- Search: any setting on any page – a word or two ("combo colour", "sound"), the matches listed in place of the
    -- page; click one (or Enter: the first) and its page opens there, scrolled to it, the line lit up a moment. What
    -- the pages say is read once when you search (all of them are built at login), again after the window was shut.
    function ns.BuildSettingsSearch(nav)
        assert(content, "the settings' content frame before its search")
        local box = CreateFrame("EditBox", nil, nav, "InputBoxTemplate")
        box:SetSize(146, 20)
        box:SetPoint("TOPLEFT", nav, "TOPLEFT", 18, -7)
        box:SetAutoFocus(false)
        box:SetMaxLetters(40)
        box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        box.hint:SetPoint("LEFT", box, "LEFT", 2, 0)
        box.hint:SetText("Search the settings...")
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
        res.empty:SetText("Nothing found – another word, or fewer of them.")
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
        res.head:SetText(#hits > 0 and ((#hits == 1 and "1 place" or (#hits .. " places")) .. " with \"" .. q .. "\"  |cff999999· click one, or Enter for the first|r")
            or ("Settings with \"" .. q .. "\""))
        res.empty:SetShown(#hits == 0)
        for i, r in ipairs(res.rows) do
            local e = hits[i + res.offset]
            r.e = e
            if e then
                r.text:SetText(e.obj and e.text or ("|cffffd100" .. e.text .. "|r  |cff999999– the page|r"))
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
        win:SetHeight(on and 50 or 660)
        win.nav:SetShown(not on)
        content:SetShown(not on)
        win.line:SetShown(not on)
        SetButtonText(win.min, on and "+" or "-")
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
        end
        for _, b in ipairs(win.navButtons) do
            local on = b.key == key
            b.sel:SetShown(on)
            b.bar:SetShown(on)
            b.text:SetFontObject(on and "GameFontNormal" or "GameFontHighlight")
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
        logo:SetTexture(LOGO)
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
        d:SetText("PvP: the enemies around you, KOS and bounties, stealth warnings.\n"
            .. "A rare scan, XP boosts, buff warnings and rebuff icons – and alerts on your phone.")
        local open = Button(land, "Open WatchX settings", 240, 30, function() ns.OpenSettingsLast() end)
        open:SetPoint("TOP", d, "BOTTOM", 0, -24)
        local h = land:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("TOP", open, "BOTTOM", 0, -12)
        h:SetText("or type /wx settings  ·  Esc closes it")
        return land
    end
end

local function BuildSettings()
    -- Two pages here: the main one (the modules – PvP first – the look, general things) and "Alerts & scan"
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
    local page = NewPage("WatchXOptions", "WatchX", "WatchX", "PvP: the enemies around you, KOS – every part with its switch")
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
        if col2 then rowH = math.max(rowH, lastRowH) end   -- (the row as tall as the taller of the two)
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
    local function module(label, hint, get, set, open, btnText)
        local cb, name, rowH = ns.SwitchRow(o, L - 4, y + 2, label, hint, W - (open and 114 or 30) - 56)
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
            bt = Button(o, type(btnText) == "function" and btnText() or (btnText and "" or "Settings »"), 80, 20, function()
                open()
                if type(btnText) == "function" then SetButtonText(bt, btnText()) end
            end)
            bt:SetPoint("TOPLEFT", o, "TOPLEFT", L + W - 84, y - 2)
            if type(btnText) == "table" then
                ns.PickButton(bt, btnText[1], btnText[2], btnText[3], btnText[4])
                bt:ClearAllPoints()   -- (its right edge where the Settings buttons' is: the choice sets its own width)
                bt:SetPoint("TOPRIGHT", o, "TOPLEFT", L + W - 4, y - 2)
            elseif btnText then bt:HookScript("OnShow", function() SetButtonText(bt, btnText()) end) end
        end
        y = y - rowH
    end
    local function openAlerts() ns.OpenAlertSettings() end

    section("PVP")
    module("Enemies list", "the enemy players around you, KOS, avoid list, stealth warnings",
        function() return db().nearby end, function(v) ns.SetNearby(v) end, function() ns.OpenNearbySettings() end)
    module("Nameplates", "class, healer and KOS icons over enemy players' heads",
        function() return db().plateIcons == true end, function(v) db().plateIcons = v; ns.UpdatePlates() end,
        function() ns.OpenNearbySettings("plates") end)
    module("Enemy cooldowns", "a bar of the big cooldowns enemy players have used (Blind, Ice Block …), each until it's back  ·  /wx cds",
        function() return db().enemyCds ~= false end, function(v) if ns.EnemyCds then ns.EnemyCds.Set(v) else db().enemyCds = v end end,
        function() ns.OpenWindow("enemycds") end)
    module("WANTED bounties", "a reward on an enemy player's head, with a note – shared with your guild and friends",
        function() return db().wantedOn ~= false end, function(v) db().wantedOn = v end,
        function() ns.OpenNearbySettings("kos") end)
    module("PvP planner bar", "a bar with your rank and the battlegrounds left for your gear – click it: the planner  ·  /wx plan",
        function() return db().planBar ~= false end, function(v) db().planBar = v; if ns.RefreshPlanBar then ns.RefreshPlanBar() end end,
        function() ns.OpenWindow("planner") end)

    section("YOUR BARS")
    module("Health & power", "your health and mana on bars mid-screen: the mana / energy ticks, the 5-second rule, combo points  ·  /wx res",
        function() return db().resBar == true end, function(v) db().resBar = v; if ns.RefreshResources then ns.RefreshResources() end end,
        function() ns.OpenWindow("resources") end)
    if select(2, UnitClass("player")) == "DRUID" then
        module("Mana in forms (druid)", "your mana in a small bar while bear or cat form shows rage or energy  ·  /wx res",
            function() return db().druidMana ~= false end, function(v) db().druidMana = v; if ns.RefreshResources then ns.RefreshResources() end end,
            function() ns.OpenWindow("resources") end)
    end
    module("Cast bar", "your casts: icon, name, time and latency  ·  /wx cast to test",
        function() return db().castBar == true end, function(v) db().castBar = v; if ns.RefreshCast then ns.RefreshCast() end end,
        function() ns.OpenCastSettings() end)
    module("Swing timer", "your next melee swing, mid-screen  ·  /wx swing to test",
        function() return db().swingTimer ~= false end, function(v) db().swingTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end,
        function() ns.OpenSwingSettings() end)
    module("Wand timer", "your next wand shot (a hunter's: Auto Shot)",
        function() return db().wandTimer ~= false end, function(v) db().wandTimer = v; if ns.RefreshSwing then ns.RefreshSwing() end end,
        function() ns.OpenSwingSettings() end)
    module("Shield", "a bar: how much your shields still soak up – Power Word: Shield, Ice Barrier, Mana Shield, wards, potions",
        function() return db().shieldBar ~= false end, function(v) db().shieldBar = v; if ns.UpdateShield then ns.UpdateShield() end end,
        function() ns.OpenShieldSettings() end)
    module("Range", "a small box: how far your target is – melee, in range, the yards (a friend: your heals)",
        function() return db().plateRange ~= false end, function(v) db().plateRange = v; if ns.StartRange then ns.StartRange() end end,
        function() ns.OpenRangeSettings() end)

    module("Combat text", "hits, heals, loot, XP, honor and your DPS rising mid-screen, with icons – in place of the game's own  ·  /wx flow",
        function() return db().flowOn == true end, function(v) if ns.Flow then ns.Flow.Set(v) end end,
        function() ns.OpenWindow("flow") end)
    module("Gear & trinkets", "your gear and trinkets on bars – swap with a click, sets, a trinket queue, riding gear  ·  /wx gear",
        function() return db().gearOn == true end, function(v) if ns.Gear then ns.Gear.Set(v) else db().gearOn = v end end,
        function() ns.OpenWindow("gear") end)
    module("Dispels", "a line when you dispel something, and when an enemy dispels a buff off you  ·  /wx dispel to test",
        function() return db().dispels ~= false end, function(v) db().dispels = v end,
        function() ns.OpenWindow("flow") end)
    module("Low health", "pulsing, amber under 20%, red under 10% – an icon, or the words LOW HEALTH 18%  ·  /wx hp to test",
        function() return db().lowHp ~= false end, function(v) db().lowHp = v; if ns.UpdateLowHP then ns.UpdateLowHP() end end,
        function() end,
        { "Low health shows as", { { "icon", "An icon" }, { "text", "The words" } }, function() return db().lowHpStyle == "text" and "text" or "icon" end,
          function(v) if ns.LowHPStyle then ns.LowHPStyle(v) else db().lowHpStyle = v end end })
    module("Cooldown ready", "a cooldown back: its icon mid-screen, fading  ·  /wx pulse to test",
        function() return db().cdPulse ~= false end, function(v) db().cdPulse = v; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end,
        function() ns.OpenProcSettings() end)
    module("Eating & drinking timer", "mid-screen while you eat or drink: time left, the health / mana you'll get  ·  the Health & power bar shows it too",
        function() return db().eatTimer ~= false end, function(v) db().eatTimer = v; if ns.RefreshEating then ns.RefreshEating() end end)
    module("Well Fed timer", "\"Well Fed in 7s\" while you eat a Well Fed or XP food – also with the eating timer off",
        function() return db().eatFedTimer ~= false end, function(v) db().eatFedTimer = v; if ns.RefreshEating then ns.RefreshEating() end end)

    section("YOUR CLASS")
    module("Class procs", "a big icon mid-screen when a proc lights up – Overpower, Revenge, Execute, Clearcasting, Shadow Trance …  ·  /wx procs",
        function() return db().procs ~= false end,
        function(v) db().procs = v; if ns.ProcScan then ns.Safe("procs", ns.ProcScan) end end, function() ns.OpenProcSettings() end)
    module("Buffs & procs", "your gear's procs (Mark of the Chosen, Crusader …), your race's own and buffs you add, as icons in a place of their own",
        function() return db().procBuffs ~= false end,
        function(v) if v then db().procBuffs = nil else db().procBuffs = false end; if ns.ProcRewatch then ns.ProcRewatch() end; if ns.ProcLayout then ns.ProcLayout() end end,
        function() ns.OpenProcSettings() end)
    module("Right-click scrolls (mage)", "a \"Scroll: …\" in your bags: right-click casts Comprehend Scroll on it",
        function() return db().comprehendClick ~= false end, function(v) db().comprehendClick = v end)
    module("Purple scrolls in your bags", "every \"Scroll: …\" in your bags with a light purple edge – found at a glance",
        function() return db().scrollMark ~= false end, function(v) db().scrollMark = v; if ns.MarkScrolls then ns.Safe("scrolls", ns.MarkScrolls) end end)
    module("Right-click lockboxes (rogue)", "a locked box in your bags: right-click casts Pick Lock on it – then right-click opens it",
        function() return db().pickLockClick ~= false end, function(v) db().pickLockClick = v end)
    module("Teleports & portals (mage)", "a button with all your teleports and portals – click one to cast it  ·  /wx ports macro: one for your bars",
        function() return db().portsButton ~= false end, function(v) db().portsButton = v; if ns.RefreshPorts then ns.RefreshPorts() end end)
    module("Restock", "at a vendor: your reagents, poisons and your own items, bought up to your max  ·  /wx restock",
        function() return db().restockOn == true end, function(v) db().restockOn = v end,
        function() ns.OpenWindow("restock") end)
    module("Portal seller (mage)", "who wants a portal, from chat – click one, it's cast; your price whispered  ·  /wx sell",
        function() return db().sellOn ~= false end,
        function(v) db().sellOn = v; if not v and ns.Sell then ns.Sell.SetSelling(false, true) end end,
        function() ns.OpenWindow("sell") end)

    section("LEVELING")
    module("XP boosts", "icons for rested, XP food, the sleeping bag … – what you have and what you could use, below max level",
        function() return db().levelHelper ~= false end,
        function(v) db().levelHelper = v; if ns.RefreshLevel then ns.RefreshLevel() end end,
        function() ns.OpenLevelSettings() end)
    module("Buff warnings", "a warning mid-screen before a buff runs out, and when it has",
        function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end,
        function() ns.OpenBuffSettings() end)
    module("Rebuff icons", "an icon for each of your own buffs you're missing – click it to cast",
        function() return db().rebuffOn ~= false end,
        function(v) db().rebuffOn = v; if ns.RefreshRebuff then ns.Safe("rebuff icons", ns.RefreshRebuff) end end,
        function() ns.OpenWindow("rebuff") end)
    module("Spell ranks", "learned a new rank: put it on your action bars? Yes or No (No is remembered)  ·  /wx spells",
        function() return db().rankCheck ~= false end, function(v) db().rankCheck = v; if v and ns.Ranks then ns.Ranks.Check("learn") end end,
        function() ns.OpenWindow("ranks") end)
    module("Sleeping bag & campfire", "mid-screen while you camp: the sleeping bag's stacks (3/3: get up!) and the campfire's time",
        function() return db().campTimer ~= false end, function(v) db().campTimer = v; if ns.RefreshEating then ns.RefreshEating() end end)
    module("Journal", "your dungeon runs – time, gold and items looted, XP, how many this hour of 5 – and every copper in and out, trades too  ·  /wx journal",
        function() return db().journalRuns ~= false or db().journalGold ~= false end,
        function(v) db().journalRuns = v; db().journalGold = v; if ns.Journal then ns.Safe("journal", ns.Journal.Check) end end,
        function() ns.OpenWindow("journal") end)
    module("Liminal Passage", "the scroll to a town: finds someone resting there and asks them for an invite  ·  /wx liminal",
        function() return db().liminalOn ~= false end, function(v) db().liminalOn = v; if not v and WatchXLiminal then WatchXLiminal:Hide() end end,
        function() if ns.Liminal then ns.Liminal.Open() end end, function() return "Open" end)

    section("ALERTS & SCAN")
    module("Rare scan", "rare mobs and the names you add – a big target button when one is up",
        function() return db().scanOn ~= false end, function(v) ns.SetScan(v) end, openAlerts)
    module("Attacked while idle or AFK", "a phone alert when something attacks you while you're idle or away",
        function() return db().attackAlert end, function(v) db().attackAlert = v end)
    module("AFK logout warning", "a phone alert 5 min before the game logs you out for being away",
        function() return db().afkWarn end, function(v) db().afkWarn = v end)

    section("GUILD")
    module("Guild on the map", "guild members with WatchX as dots on your map, and you on theirs  ·  /wx guild · /wx online",
        function() return db().guildMap ~= false end, function(v) if ns.SetGuildMap then ns.SetGuildMap(v) else db().guildMap = v end end,
        function() ns.OpenWindow("guildmap") end)

    section("CHAT")
    module("Chat window", "your whispers, your guild's chat and your friends in one window – Enter to write, emoji; an icon on screen to open it  ·  /wx w",
        function() return db().whispersOn ~= false end,
        function(v) db().whispersOn = v; if not v and WatchXWhispers then WatchXWhispers:Hide() end; if ns.Whispers then ns.Whispers.RefreshButton() end end,
        function() ns.OpenWindow("whispers") end)

    section("MINIMAP & THE GAME")
    module("WatchX's minimap button", "click: the Enemies window  ·  right-click: the settings",
        function() return not db().minimap.hide end, function(v) ns.SetMinimapShown(v) end)
    module("Minimap buttons in one", "the other minimap buttons in one, under WatchX's icon: click it – they open beside it · Shift-drag one out or back in",
        function() return db().mapGather == true end, function(v) if ns.MapButtons then ns.MapButtons.Set(v) else db().mapGather = v end end)
    module("Move the game's windows", "drag Character, the quest log, a vendor … by the title – they stay  ·  Shift-right-click: back  ·  /wx snapback",
        function() return db().moveWindows == true end, function(v) if ns.SetMoveWindows then ns.SetMoveWindows(v) else db().moveWindows = v end end,
        function() if ns.SnapBackWindows then ns.SnapBackWindows() end end, function() return "Snap back" end)
    module("Bags where you put them", "the game's own bags: drag one by its title anywhere – they open there  ·  /wx bags",
        function() return db().bagMove == true end, function(v) if ns.BagsSet then ns.BagsSet(v) else db().bagMove = v end end)
    module("The game's settings follow you", "the game's own options – combat text, nameplates, names, camera, auto loot … – the same on all your PCs",
        function() return db().gameSync ~= false end, function(v) if ns.GameSync then ns.GameSync.Set(v) else db().gameSync = v end end)
    module("Clear view", "the game's extras off – weather, fog, the screen's glow, sun shafts, the camera shaking – in raids and battlegrounds too  ·  off: each as it was",
        function() return db().clearView == true end, function(v) if ns.GameSync then ns.GameSync.SetClear(v) else db().clearView = v or nil end end)


    section("LOOK")
    do   -- WoW Forever's gold, the old Classic Era UI's silver, or dark (after a reload) – a choice like the others
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 2, y - 4)
        lab:SetText("Look")
        local b = Button(o, "", 180, 22)
        b:SetPoint("TOPLEFT", o, "TOPLEFT", L + 130, y - 1)
        local opts = {}
        for _, key in ipairs(ns.THEME_ORDER) do opts[#opts + 1] = { key, ns.THEMES[key].label } end
        ns.PickButton(b, "Look", opts, ns.ThemeName, function(v) ns.SetTheme(v) end)
        local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("LEFT", b, "RIGHT", 10, 0)
        h:SetWidth(W - 130 - 180 - 14)   -- (inside the box: two lines at most)
        h:SetJustifyH("LEFT")
        h:SetText(ns.ThemeAuto() == "era" and "silver by itself beside the game's classic look · after a reload"
            or "WatchX's windows, bars and menus · after a reload")
        ns.lookButton = b
        y = y - 32
    end
    module("WatchX's own icons", "KOS, bounty, kill … in WatchX's own style – in the Enemies window and its list's title  ·  off: the game's icons",
        function() return db().gameIcons ~= true end, function(v)
            db().gameIcons = (not v) or nil
            ns.UseIcons()
            if ns.RefreshHistory then ns.RefreshHistory() end
        end)
    module("The whole game dark too", "with the Dark look: the game's own bars, frames, chat and bags in grey too  ·  /wx dark",
        function() return db().darkGame ~= false end, function(v) if ns.SetDarkGame then ns.SetDarkGame(v) else db().darkGame = v end end)
    module("Settings open where you left them", "the page you were on, as far down as you were – after a reload too  ·  off: the first page, at the top",
        function() return db().settingsResume ~= false end, function(v) db().settingsResume = v end)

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

    local status   -- (the phone's line: under Phone, on the Alerts & scan page – where the phone is set up)

    -- Start over: the bars, or all the settings (your lists stay)
    section("START OVER")
    do
        local b1 = Button(o, "The bars back to the start", 220, 24, function() StaticPopup_Show("WATCHX_RESETLAYOUT") end)
        b1:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
        local h1 = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h1:SetPoint("LEFT", b1, "RIGHT", 10, 0)
        h1:SetText("every bar where WatchX first puts it – its size and look too")
        y = y - 30
        local b2 = Button(o, "All settings back to the start", 220, 24, function() StaticPopup_Show("WATCHX_RESETALL") end)
        b2:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
        local h2 = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h2:SetPoint("LEFT", b2, "RIGHT", 10, 0)
        h2:SetText("your lists stay – KOS, enemies, bounties, notes, the rare list, phone setup")
        y = y - 34
    end
    closeCard()

    -- About: who made it (only here – not on every window), and a coffee if you like it
    section("ABOUT")
    do
        local a = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        a:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
        a:SetText("WatchX " .. tostring(ns.GetVersion and ns.GetVersion() or "") .. "  ·  Made by " .. ns.AUTHOR)
        y = y - 22
        if ns.COFFEE_URL then
            local c = o:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            c:SetPoint("TOPLEFT", o, "TOPLEFT", L, y - 4)
            c:SetText("Like WatchX? Buy me a coffee:")
            local box = CreateFrame("EditBox", nil, o, "InputBoxTemplate")
            box:SetSize(300, 20)
            box:SetPoint("LEFT", c, "RIGHT", 12, 0)
            box:SetAutoFocus(false)
            box:SetText(ns.COFFEE_URL)
            box:SetCursorPosition(0)
            box:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
            box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(ns.COFFEE_URL); self:HighlightText() end end)
            box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
            local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -6)
            h:SetText("click it, Ctrl+C, and paste it in your browser")
            y = y - 46
        end
    end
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
    local alertsPage = NewPage(nil, "Alerts & scan", "Alerts & scan", "the rare scan, what it watches, alerts on your screen and phone")
    section("SCAN & ALERT PROFILE")
    check("Rare scan", "looks for rare mobs and the names you add – an alert when one is near",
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
        profileLabels[#profileLabels + 1] = function(name) ns.DropText(pb, name) end
        local ph = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        ph:SetPoint("LEFT", pb, "RIGHT", 10, 0)
        ph:SetText("a saved set of this page – Camping, Leveling, PvP … – switch or make one")
        y = y - 30
    end
    section("WHAT IT WATCHES")
    check("Alert on any enemy player", "an alert when any enemy player shows up – not in instances",
        function() return db().enemyPlayers end, function(v) ns.SetEnemyPlayers(v) end)
    check("Alert on any friendly player", "an alert when any friendly player shows up – not in cities",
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
        Tip(self, "Browse rares", "Every rare mob in the game – search by name or zone, near your level or in "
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
        bg:SetColorTexture(ns.Tone(0.13, 0.10, 0.06, 0.95))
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

    check("Spots on the map", "where to stand for the rares you watch",
        function() return db().mapSpots ~= false end,
        function(v) db().mapSpots = v; if ns.UpdateMapPins then ns.Safe("map pins", ns.UpdateMapPins) end end)
    do
        local reset = Button(o, "Forget respawn times", 150, 22, function() StaticPopup_Show("WATCHX_RESET") end)
        reset:SetPoint("TOPLEFT", o, "TOPLEFT", L, y - 4)
        local rh = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        rh:SetPoint("LEFT", reset, "RIGHT", 10, 0)
        rh:SetText("when each rare was last killed – its respawn timer starts over")
        y = y - 34
    end

    section("ALERTS")
    check("Phone alerts", "each alert to your phone – set it up under Phone, below",
        function() return db().whisper end, function(v) db().whisper = v end)
    check("Instant alerts", "a screenshot to your phone within a second – set up under Phone, below",
        function() return db().instant ~= false end, function(v) db().instant = v; db().instantOK = nil end, true)
    check("Alert when it dies", "a watched mob is killed",
        function() return db().notifyDeath end, function(v) db().notifyDeath = v end)
    check("Alert sound", "the raid-warning sound with each alert",
        function() return db().sound end, function(v) db().sound = v end, true)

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

    status = o:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
    status:SetWidth(W - 4)
    status:SetJustifyH("LEFT")
    status:SetJustifyV("TOP")
    status:SetSpacing(3)
    y = y - 52
    closeCard()

    section("DISPLAY")
    check("Mini bar", "a small bar: what the scan watches and what it finds",
        function() return db().show end, function(v) ns.SetMiniShown(v) end)
    check("…only on alerts", "hidden until one comes",
        function() return db().miniQuiet end, function(v) db().miniQuiet = v end, true)
    check("Auto-hide", "the mini bar hides when nothing is watched",
        function() return db().hideIdle end, function(v) db().hideIdle = v end)
    check("Red alert where the mini bar is", "off: its own place (Unlock bars)",
        function() return db().alertSame ~= false end, function(v) db().alertSame = v end, true)
    y = y - 8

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
    if ns.BuildCastSettings then ns.BuildCastSettings() end
    if ns.BuildRangeSettings then ns.BuildRangeSettings() end
    if ns.BuildShieldSettings then ns.BuildShieldSettings() end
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
    if ns.BuildWhispersSettings then ns.BuildWhispersSettings() end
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
    return "  |cff9d9282· with|r " .. table.concat(t, ", ") .. (#with > (max or 2) and (" |cff9d9282+" .. (#with - (max or 2)) .. "|r") or "")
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
        items[#items + 1] = { (o[1] == cur and "|cffffd100> |r" or "   ") .. o[2], function() f.filter[f.tab] = (o[1] ~= "all") and o[1] or nil; ns.RefreshHistory() end }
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
            { "avoid", "|cffff9a40Avoid|r", "pass" }, { "good", "|cff40ff40Good|r", "friend" }, { "me", "|cffffd100Me|r", "head" } }) do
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
            b:SetScript("OnEnter", function(self) Tip(self, "Good", "Players on your side you'd gladly play with again – invite them, whisper them.") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
        elseif t[1] == "me" then   -- you: beside Good, with your own face
            b:SetPoint("RIGHT", f.goodTab, "LEFT", -4, 0)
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
    -- Filter (All players, KOS): who's shown – on KOS, WANTED, seen today …; on the KOS tab, whose KOS
    f.filter = {}
    f.filterBtn = FlatButton(f, "", 150, 22, function(self) ns.ListFilterMenu(self) end)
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
        local bg = h:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(ns.Tone(0.22, 0.17, 0.09, 1))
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
        or f.tab == "good" and "Click a player: their card – invite, whisper  ·  right-click: note, off the list, forget"
        or f.tab == "notes" and "Click a player: their card  ·  right-click: note, KOS, forget"
        or wantedTab and "Click a bounty: its card  ·  right-click: edit, take down, mark paid"
        or huntersView and "Hover: who they've killed, and who's killed them"
        or standTab and "Hover: who they've killed and who's hunted them  ·  click: KOS, note, bounty"
        or "Click: details on the right  ·  double-click: full page  ·  right-click: KOS, bounty, note, forget")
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
        if label then SetButtonText(f.filterBtn, (active and "|cffffd100" or "") .. "Show: " .. label .. (active and "|r" or "") .. "  |cff999999»|r") end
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
        L:Line(nil, "|cff9d9282Last|r   " .. ((a and a.t) and (Ago(a.t) .. " ago" .. by) or (r.lastSeen and (Ago(r.lastSeen) .. " ago")) or "never"))
        if a and a.z then
            local wl = L:Line(nil, "|cff9d9282Where|r   " .. ns.ShortPlace(a.z) .. ((a.x and a.y) and ("  |cffffd100" .. ("%.1f, %.1f"):format(a.x * 100, a.y * 100) .. "|r") or ""),
                (a.m and a.x) and "|cffffd100on the map »|r" or nil)
            if a.m and a.x and ns.ShowSeenOnMap then L:Click(wl, function() ns.ShowSeenOnMap(key) end) end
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
        L:Head("Latest fights", TH.head[1], TH.head[2], TH.head[3])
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
                elseif e.kind == "death" then text, icon = "they killed " .. (who[1] or "?") .. ns.DeathPct(e.p) .. ns.DeathWith(e.with, 1), BONE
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
            return (e.kb and "|cffffd100Killing blow|r on " or "You killed ") .. who
                .. (#with > 0 and (" |cff9d9282with|r " .. table.concat(with, ", ")) or ""), e.kb and KB or SWORDS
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
        L:Head("Your fights", TH.head[1], TH.head[2], TH.head[3])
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
        L:Head("Your lists & warnings", TH.head[1], TH.head[2], TH.head[3])
        L:Line(nil, "|cff9d9282KOS you added|r", (s.kosAdded or 0) .. " players · " .. (s.kosGuilds or 0) .. " guilds")
        L:Line(nil, "|cff9d9282Notes written|r", tostring(s.notes or 0))
        L:Line(nil, "|cff9d9282Avoid|r", tostring(s.avoid or 0))
        L:Line(nil, "|cff9d9282Enemies met|r", (s.met or 0) .. " · " .. (s.guilds or 0) .. " guilds")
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
    local TABARD, NOTE, SWORDS, PASS, FRIEND = ns.IC.tabard, ns.IC.note, ns.IC.swords, ns.IC.pass, ns.IC.friend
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
            line:SetColorTexture(ns.Tone(0.8, 0.64, 0.3, 1))
            line:SetPoint(side[1], r, side[1], 0, 0)
            line:SetPoint(side[2], r, side[2], 0, 0)
            if side[3] then line:SetHeight(1) else line:SetWidth(1) end
            r.sel[j] = line
        end
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(ns.Tone(0.227, 0.18, 0.106, 0.6))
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
        r.barBg:SetColorTexture(ns.Tone(0.29, 0.23, 0.12, 1))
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
        r.mark2:Hide()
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
        if r.kos then badges[#badges + 1] = "|cffff3030KOS|r  |cff9d9282" .. ns.KOSWho(r, Ago) .. "|r"
        elseif r.guild and select(2, ns.IsKOS(key, nil, r.guild)) == "guild" then badges[#badges + 1] = "|cffff3030KOS|r  |cff9d9282the guild <" .. r.guild .. "> is on KOS|r" end
        local w = ns.Wanted and ns.Wanted(key)
        if w then
            local st = ns.WantedState(w)
            badges[#badges + 1] = "|cffffa000WANTED " .. (ns.WantedReward(w) or "") .. "|r" .. (st.limit > 1 and (" |cff9d9282" .. st.kills .. "/" .. st.limit .. "|r") or "")
        end
        if r.avoid then badges[#badges + 1] = "|cffff9a40Avoid|r" end
        if r.good then badges[#badges + 1] = "|cff40ff40Good to play with|r" end
        if #badges > 0 then L:Line(nil, table.concat(badges, "   ")) end
        L:Head("Seen", TH.head[1], TH.head[2], TH.head[3])
        local a = r.seenAt
        local by = (type(a) == "table" and type(a.by) == "string" and not ns.IsMe(a.by)) and (" by " .. Who(a.by)) or ""
        L:Line(nil, "|cff9d9282Last|r  " .. ((a and a.t) and (Ago(a.t) .. " ago" .. by) or (r.lastSeen and (Ago(r.lastSeen) .. " ago")) or "never"))
        if a and a.z then
            local wl = L:Line(nil, "|cff9d9282Where|r  " .. ns.ShortPlace(a.z) .. ((a.x and a.y) and ("  |cffffd100" .. ("%.1f, %.1f"):format(a.x * 100, a.y * 100) .. "|r") or ""),
                (a.m and a.x) and "|cffffd100on the map »|r" or nil)
            if a.m and a.x and ns.ShowSeenOnMap then L:Click(wl, function() ns.ShowSeenOnMap(key) end) end
        end
        local usual = ns.UsualPlaces and ns.UsualPlaces(key, 2) or {}
        if #usual > 0 then
            local t = {}
            for _, u in ipairs(usual) do t[#t + 1] = ns.ShortPlace(u[1]) .. " " .. u[2] .. "×" end
            L:Line(nil, "|cff9d9282Usually|r  " .. table.concat(t, " · "))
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
            L:Line(nil, "|cffff5a5aKilled you and yours " .. us .. "×|r  |cff9d9282(you " .. me .. "×)|r")
            L:Line(nil, "|cff5fdc5fYou and yours killed them " .. them .. "×|r  |cff9d9282(you " .. mine .. "×)|r")
            if (r.kbs or 0) > 0 then L:Line(nil, "|cffffd100Your killing blows: " .. r.kbs .. "|r") end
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
                    if r.wanted and not ns.WantedMine(r.wanted) then ns.Print("That bounty is " .. ((r.wanted.by or "someone"):gsub("%-", " ")) .. "'s – only they can change it.") return end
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
            L:Head("Last seen", TH.head[1], TH.head[2], TH.head[3])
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
        L:Head("Players, last seen first", TH.head[1], TH.head[2], TH.head[3])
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
                            r.cells[1]:SetText(Ago(rec.lastSeen) .. (rec.zone and ("  |cff9d9282· " .. ns.ShortPlace(rec.zone) .. "|r") or ""))
                        elseif sa and sa.t then
                            local who = sa.by and not ns.IsMe(sa.by) and ((sa.by:gsub("%-.*$", ""))) or nil
                            r.cells[1]:SetText(Ago(sa.t) .. (sa.z and ("  |cff9d9282· " .. ns.ShortPlace(sa.z) .. "|r") or "")
                                .. (who and (" |cff9d9282(" .. who .. ")|r") or ""))
                        else
                            r.cells[1]:SetText("|cff808080–|r")
                        end
                        r.cells[2]:SetText("|cff5fdc5f" .. ns.IT("swords") .. " " .. (rec.kills or 0) .. "|r  |cffff5a5a" .. ns.IT("bone") .. " " .. (rec.deaths or 0) .. "|r")
                        local wst = rec.wanted and ns.WantedState(rec.wanted)
                        local by, _, when = ns.KOSBy(rec, it.kos)
                        local top, under
                        if kind == "kos" then   -- who added them, and when under it
                            top = by and ((by == "you" and "|cffffd100you|r") or ("|cffe8dcc4" .. by .. "|r")) or "|cff808080?|r"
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
                            r.mark2:SetText("|cffb8a888" .. under .. "|r")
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
            if kind == "wanted" and it.group == 1 then r.bg:SetColorTexture(0.23, 0.14, 0.07, 0.95)
            elseif kind == "wanted" and it.group == 2 then r.bg:SetColorTexture(0.18, 0.16, 0.07, 0.95)
            elseif on then r.bg:SetColorTexture(ns.Tone(0.227, 0.18, 0.106, 0.95))
            else r.bg:SetColorTexture(ns.Tone(0.165, 0.133, 0.098, 0.95)) end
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
        bg:SetColorTexture(ns.Tone(r or 0.133, g or 0.11, b or 0.082, a or 0.95))
        fr.edges = {}
        for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                                { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
            local line = fr:CreateTexture(nil, "BORDER")
            line:SetColorTexture(ns.Tone(0.227, 0.184, 0.114, 1))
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
        bg:SetColorTexture(ns.Tone(0.165, 0.133, 0.098, 0.95))
        r.bg = bg
        r.sel = {}
        for j, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                                { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
            local line = r:CreateTexture(nil, "BORDER")
            line:SetColorTexture(ns.Tone(0.8, 0.64, 0.3, 1))
            line:SetPoint(side[1], r, side[1], 0, 0)
            line:SetPoint(side[2], r, side[2], 0, 0)
            if side[3] then line:SetHeight(1) else line:SetWidth(1) end
            r.sel[j] = line
        end
        local hl = r:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(ns.Tone(0.227, 0.18, 0.106, 0.6))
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
            r.bg:SetColorTexture(ns.Tone(on and 0.227 or 0.165, on and 0.18 or 0.133, on and 0.106 or 0.098, 0.95))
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
                text, icon = ns.EnemyText(e.key, true) .. ns.DeathPct(e.p) .. " killed " .. who .. ns.DeathWith(e.with) .. z, BONE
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
        local function show() val:SetText(get()) end
        P.steps = P.steps or {}   -- (each one's number, every time its page shows – kept or not by the caller)
        P.steps[#P.steps + 1] = show
        return show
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
        -- (wrapped onto more lines: what comes after it that much lower – it isn't written over)
        local h = tonumber(fs:GetStringHeight()) or 12
        if h > 14 then y = y - (h - 12) end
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
    do   -- the list's title: buttons, ping and fps, or nothing (a click: the next one)
        local NAMES = { buttons = "Buttons", stats = "Ping & fps", none = "Nothing" }
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 24, y - 4)
        lab:SetText("In the list's title")
        local b = FlatButton(o, "", 130, 20)
        b:SetPoint("TOPLEFT", o, "TOPLEFT", CTRL, y - 1)
        ns.PickButton(b, "In the list's title", { { "buttons", NAMES.buttons }, { "stats", NAMES.stats }, { "none", NAMES.none } },
            ns.NearbyTitleMode, function(v) db().nearbyTitle = v end, function() ns.RefreshUI() end)
        b.get = ns.NearbyTitleMode
        function b:SetChecked() self.Paint() end
        checks[#checks + 1] = b
        local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("LEFT", b, "RIGHT", 10, 0)
        h:SetText("your buttons (below) – or ping and fps")
        y = y - 27
        -- its buttons: four places – a click: what goes there; the settings always last, at the right end
        local lab2 = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab2:SetPoint("TOPLEFT", o, "TOPLEFT", L + 24, y - 6)
        lab2:SetText("Its buttons")
        P.titleSlots = {}
        for i = 1, ns.TITLE_SLOTS + 1 do
            local sb = FlatButton(o, "", 26, 26)
            sb:SetPoint("TOPLEFT", o, "TOPLEFT", CTRL + (i - 1) * 30, y)
            sb.icon = sb:CreateTexture(nil, "ARTWORK")
            sb.icon:SetPoint("TOPLEFT", sb, "TOPLEFT", 4, -4)
            sb.icon:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", -4, 4)
            sb.slot = i <= ns.TITLE_SLOTS and i or nil
            sb.get = function() return sb.slot and ns.TitleBtns()[sb.slot] or "settings" end
            function sb:SetChecked(k)
                local e = ns.TitleBtnSpec(k)
                self.spec = e
                ns.TitleBtnPaint(self.icon, e)
                self:SetText(e and "" or "|cff808080+|r")
                self:SetAlpha(self.slot and 1 or 0.6)
            end
            sb:SetScript("OnClick", function(self) if self.slot then ns.TitleBtnMenu(self, self.slot) end end)
            sb:SetScript("OnEnter", function(self)
                if not self.slot then Tip(self, "Settings", "always there – the last one, at the right end") return end
                Tip(self, (self.spec and self.spec.name or "Nothing here") .. "  |cff808080(button " .. self.slot .. ")|r",
                    "click: put another button here – or nothing")
            end)
            sb:SetScript("OnLeave", GameTooltip_Hide)
            checks[#checks + 1] = sb
            P.titleSlots[i] = sb
        end
        local h2 = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h2:SetPoint("LEFT", P.titleSlots[ns.TITLE_SLOTS + 1], "RIGHT", 10, 0)
        h2:SetText("click a slot to pick its button – or right-click it on the list")
        y = y - 32
    end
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
    local hist = Button(o, "Enemies window...", 130, 24, function() HideBlizzardMenus(); ns.ShowHistory() end)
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
    check("A card for every enemy", "off: only KOS, WANTED and stealth get the card mid-screen – the others are in the list only",
        function() return db().newEnemyCard == true end, function(v) db().newEnemyCard = v end)
    check("Stealth warning", "a card mid-screen when a player goes into stealth, or a rogue saps you · /wx cards: a test",
        function() return db().stealthWarn ~= false end, function(v) db().stealthWarn = v end)
    check("Guess stealth too", "a rogue's (or a druid's in Cat Form) nameplate gone right after a hidden cast, under 30 yards off – can be wrong",
        function() return db().stealthGuess == true end, function(v) db().stealthGuess = v end)
    check("KOS alert", "a red card + sound when a KOS player shows up",
        function() return db().kosAlert ~= false end, function(v) db().kosAlert = v end)
    check("Warnings on top of the list", "off: top of the screen (Unlock bars to move them)",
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
            ns.DropText(b, cur == "off" and "|cff808080Off|r" or ns.SoundLabel(cur))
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

    heading("SOUNDS")
    check("Sounds", "off: no sound for any of these",
        function() return db().stealthSound ~= false end, function(v) db().stealthSound = v end)
    for _, k in ipairs(ns.SOUND_KINDS) do soundRow(k.kind, k.label, k.hint) end

    heading("TELL OTHERS")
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
        do   -- or from your friends list: a click puts one in (ticked) or takes them out; the list opens again to pick more
            local pick = FlatButton(o, "Friends list…", 110, 22)
            pick:SetPoint("LEFT", eb, "RIGHT", 10, 0)
            P.friendsPick = pick
            local function ClassHex(className)
                for _, t in ipairs({ LOCALIZED_CLASS_NAMES_MALE or {}, LOCALIZED_CLASS_NAMES_FEMALE or {} }) do
                    for token, loc in pairs(t) do
                        if loc == className then
                            local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
                            return c and c.colorStr
                        end
                    end
                end
            end
            local function Toggle(name)
                local out, had = {}, false
                for _, n in ipairs(type(db().shareFriendNames) == "table" and db().shareFriendNames or {}) do
                    if n:lower() == name:lower() then had = true else out[#out + 1] = n end
                end
                if not had then out[#out + 1] = name end
                db().shareFriendNames = out
                show()
            end
            local function Open()
                local chosen = {}
                for _, n in ipairs(type(db().shareFriendNames) == "table" and db().shareFriendNames or {}) do chosen[n:lower()] = true end
                local FL = C_FriendList
                local okN, num = pcall(FL and FL.GetNumFriends or function() return 0 end)
                local on, off = {}, {}
                for i = 1, (okN and tonumber(num) or 0) do
                    local ok, info = pcall(FL.GetFriendInfoByIndex, i)
                    local n = ok and type(info) == "table" and info.name or nil
                    if issecretvalue and n ~= nil and issecretvalue(n) then n = nil end
                    if type(n) == "string" and n ~= "" then
                        local lvl, cls, online = info.level, info.className, info.connected
                        if issecretvalue then
                            if lvl ~= nil and issecretvalue(lvl) then lvl = nil end
                            if cls ~= nil and issecretvalue(cls) then cls = nil end
                            if online ~= nil and issecretvalue(online) then online = nil end
                        end
                        local hex = online and ClassHex(cls) or nil
                        local box = chosen[n:lower()] and "|TInterface\\Buttons\\UI-CheckBox-Check:16:16|t " or "|TInterface\\Buttons\\UI-CheckBox-Up:16:16|t "
                        local label = box .. (hex and ("|c" .. hex .. n .. "|r") or online and n or ("|cff808080" .. n .. "|r"))
                            .. ((tonumber(lvl) or 0) > 0 and ("  |cff999999" .. lvl .. "|r") or "")
                        local row = { label, function() Toggle(n); Open() end }
                        if online then on[#on + 1] = row else off[#off + 1] = row end
                    end
                end
                local items = {}
                if #on > 0 then items[#items + 1] = { "Online", head = true } end
                for _, r in ipairs(on) do items[#items + 1] = r end
                if #off > 0 then items[#items + 1] = { "Offline", head = true } end
                for i = 1, math.min(#off, math.max(0, 30 - #on)) do items[#items + 1] = off[i] end
                if #items == 0 then
                    items[1] = { "|cff999999Your friends list is empty – add friends in the game's Social window (O).|r", function() end }
                end
                ns.ShowMenu(pick, "Whisper them: click to put in or take out", items)
            end
            P.friendsOpen = Open
            pick:SetScript("OnClick", function(self)
                if WatchXMenu and WatchXMenu:IsShown() and WatchXMenu.anchor == self then WatchXMenu:Hide() return end
                if C_FriendList and C_FriendList.ShowFriends then pcall(C_FriendList.ShowFriends) end   -- (the latest who's on)
                Open()
            end)
            pick:SetScript("OnEnter", function(self) Tip(self, "Friends list", "Pick the friends to whisper from your friends list – ticked: whispered.") end)
            pick:SetScript("OnLeave", GameTooltip_Hide)
        end
        y = y - 26
        note("Names with a comma between (Name-Realm for another realm), or pick them from your friends list. Friends you know are offline are skipped.")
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
        "|cffaaaaaa•|r  |cffffd100The Enemies window|r: everyone you've seen, with kills, deaths, last seen and notes.",
        "|cffaaaaaa•|r  Nothing goes to your phone – for that: Alert on any enemy player (Alerts & scan).",
        "|cff808080/wx enemies on · off · test|r",
    }, "\n"))
    y = y - (help:GetStringHeight() or 200) - 12

    -- ===== Nameplates
    NewSub("plates", "WatchXPlateOptions", "Nameplates", "icons over players' heads – works without the Enemies list")
    heading("NAMEPLATE ICONS")
    check("Nameplates from farther away", "enemy nameplates out as far as the game allows – the Enemies list and the warnings see them sooner",
        function() return db().plateFar ~= false end, function(v) db().plateFar = v; ns.Safe("far plates", ns.FarPlates) end)
    check("Class icon over enemy players", "on their nameplates",
        function() return db().plateIcons == true end, function(v) db().plateIcons = v; ns.UpdatePlates() end)
    check("Class icon over friendly players", "needs friendly nameplates (Shift+V)",
        function() return db().plateFriendly == true end, function(v) db().plateFriendly = v; ns.UpdatePlates() end)
    check("Healer mark", "a green + on proven healers, on nameplates and in the list",
        function() return db().plateHealer ~= false end, function(v) db().plateHealer = v; ns.UpdatePlates() end)
    check("KOS mark", "a red ring and a skull on KOS players and guilds",
        function() return db().plateKOS ~= false end, function(v) db().plateKOS = v; ns.UpdatePlates() end)
    check("Potions they drink", "Free Action, Invulnerability, Swiftness … while they last",
        function() return db().platePotions ~= false end, function(v) db().platePotions = v; ns.UpdatePlates() end)
    ns.GoRow(o, L + 24, CTRL, y, "Combo points", "combo", "Combo points", "their own page – Your class")
    y = y - 27
    check("Warriors' stance, druids' form", "Defensive, Berserker, Cat, Bear … on their class icon's corner  ·  /wx stance",
        function() return db().plateStance ~= false end, function(v) db().plateStance = v; ns.UpdatePlates() end)
    check("Cooldowns they use", "Blind, Vanish, Ice Block, trinket … until they're back",
        function() return db().plateCooldowns ~= false end, function(v) db().plateCooldowns = v; ns.UpdatePlates() end)
    check("Buffs on them", "Blessing of Freedom, Ice Block, Evasion … while they last, whoever gave them – the ones ticked below",
        function() return db().plateBuffs ~= false end, function(v) db().plateBuffs = v; ns.UpdatePlates() end)
    check("Hide the game's buffs on enemy players", "the game's buff icons left of their health bar (Arcane Intellect …) – mobs and friends keep them",
        function() return db().plateHideBuffs == true end, function(v) db().plateHideBuffs = v; ns.UpdatePlates() end)
    check("Hide the game's stun icon", "a stun, root or silence on them, right of their health bar – or drag it, size it, glow it below  ·  /wx stun",
        function() return db().plateHideCC == true end, function(v) db().plateHideCC = v or nil; ns.UpdatePlates(); if P.size then P.size() end end)
    check("Ranged mobs marked", "an amber sight (shoots, throws) or a violet spark (casts) right before a mob's name on its nameplate – or drag it below  ·  /wx ranged",
        function() return db().mobRange ~= false end, function(v) if ns.MobRange then ns.MobRange.Set(v) else db().mobRange = v end end)
    -- where each group goes and how big: dragged on a drawn nameplate (PlateLayout.lua)
    heading("WHERE THE ICONS GO")
    do
        local h, refresh = ns.PlateLayout.BuildEditor(o, L, y, W)
        P.size = refresh
        y = y - h
    end
    heading("BUFFS ON THEM")
    note("Ticked: shown on an enemy player's nameplate while it's on them, whoever gave it – in a fight too. Click a class: all of it on or off.")
    y = y - 24
    do
        local h, refresh = ns.PlateLayout.BuildChooser(o, L, y)
        P.buffChoice = refresh
        y = y - h
    end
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
    note("|cffffd100/wx plates test|r – test potions, a stance, cooldowns and combo points on your target's nameplate (any target).")
    y = y - 20
    potionList = note("")
    potionList:SetText("|cffaaaaaaWatched:|r " .. ns.PotionListText())
    y = y - (potionList:GetStringHeight() or 40) - 60   -- (room for a few of yours)

    -- ===== Combo points (Your class): one page for them – on your target's nameplate and with your health & power
    NewSub("combo", "WatchXComboOptions", "Combo points", "rogues and druids – on your target's nameplate and with your bars")
    heading("WHERE THEY SHOW")
    check("On your target's nameplate", "combo points under your target's nameplate (players and mobs)",
        function() return db().plateCombo ~= false end, function(v) db().plateCombo = v; if ns.UpdateCombo then ns.UpdateCombo() end end)
    do   -- on the nameplate: below its bar (down under the cast bar while it casts) or above its name – a click: the other;
        -- then up / down and left / right by hand. Each click shows them on your target for a moment (all five lit).
        local NAMES = { under = "Below the bar", over = "Above the name" }
        local function Where() return db().plateComboWhere == "over" and "over" or "under" end
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 24, y - 4)
        lab:SetText("…on the nameplate")
        local b = FlatButton(o, "", 140, 20)
        b:SetPoint("TOPLEFT", o, "TOPLEFT", CTRL, y - 1)
        ns.PickButton(b, "Combo points on the nameplate", { { "under", NAMES.under }, { "over", NAMES.over } }, Where,
            function(v) db().plateComboWhere = v end, function() if ns.ComboPeek then ns.ComboPeek() end end)
        local function paint() b.Paint() end
        local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("LEFT", b, "RIGHT", 10, 0)
        h:SetText("below the bar: under its cast bar while it casts – drag them by it: Settings > Nameplates")
        P.plateWhere, P.plateWhereBtn = paint, b
        paint()
        y = y - 27
        local function Px(v) v = tonumber(v) or 0; return v > 0 and ("+" .. v) or tostring(v) end
        local function nudge(key)
            return function(dir)
                db()[key] = math.max(-60, math.min(60, (tonumber(db()[key]) or 0) + dir * 2))
                if db()[key] == 0 then db()[key] = nil end
                if ns.ComboPeek then ns.ComboPeek() end
            end
        end
        P.plateUp = stepper("…up / down", "2 px a click – shown on your target", function() return Px(db().plateComboY) end, nudge("plateComboY"))
        P.plateSide = stepper("…left / right", "0: where it goes by itself", function() return Px(db().plateComboX) end, nudge("plateComboX"))
    end
    check("With your health & power", "combo points with those bars mid-screen (Your bars › Health & power switched on)",
        function() return db().resCombo == true end, function(v) db().resCombo = v; if ns.RefreshResources then ns.RefreshResources() end end)
    do   -- with your bars: under them or on top (a click: the other)
        local NAMES = { under = "Under", top = "On top" }
        local function Where() return db().resComboWhere == "top" and "top" or "under" end
        local lab = o:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", o, "TOPLEFT", L + 24, y - 4)
        lab:SetText("…where")
        local b = FlatButton(o, "", 140, 20)
        b:SetPoint("TOPLEFT", o, "TOPLEFT", CTRL, y - 1)
        ns.PickButton(b, "Combo points with your bars", { { "under", NAMES.under }, { "top", NAMES.top } }, Where,
            function(v) db().resComboWhere = v end, function() if ns.RefreshResources then ns.RefreshResources() end end)
        local function paint() b.Paint() end
        local h = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("LEFT", b, "RIGHT", 10, 0)
        h:SetText("under your health & power, or on top of them")
        paint()
        P.comboWhere, P.comboWhereBtn = paint, b
        y = y - 27
    end
    heading("LOOK")
    check("Charging glow", "the lit points glow, brighter along the strip, a shine running through them – like a battery",
        function() return db().comboGlow ~= false end, function(v) db().comboGlow = v; if ns.UpdateCombo then ns.UpdateCombo() end end)
    do   -- one colour per point (click one: the game's colour picker), or one for all
        P.comboPaint = ns.ComboColorRow(o, L + 24, CTRL, y)
        y = y - 27
    end
    note("|cffffd100/wx plates test|r – combo points on your target's nameplate (any target)  ·  |cffffd100/wx res|r – your "
        .. "health & power, with 3 points")
    y = y - 30

    -- ===== KOS & bounties
    local kosPage = NewSub("kos", "WatchXKOSOptions", "KOS & bounties", "kill on sight, and WANTED – shared with your guild and friends")
    heading("KILL ON SIGHT")
    check("Share my KOS list", "your KOS list, kills and deaths (Killboard) – to the guild and friends below",
        function() return db().kosShare ~= false end, function(v) db().kosShare = v end)
    check("Take their KOS lists", "their KOS players become yours, marked who from – take one off and it stays off",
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
    do   -- the whole list, in the Enemies window (the chips below: the first ones)
        local kl = Button(o, "KOS list...", 120, 22, function() ns.ShowHistory("kos") end)
        kl:SetPoint("TOPLEFT", o, "TOPLEFT", L, y)
        local kh = o:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        kh:SetPoint("LEFT", kl, "RIGHT", 10, 0)
        kh:SetText("everyone on it, in the Enemies window – click a name below: off KOS")
        y = y - 30
    end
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
                    c.text:SetText("|cffaaaaaa+" .. (more + 1) .. " more – KOS list...|r")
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
    check("WANTED bounties", "a reward on an enemy player's head, with a note – shared with your guild and friends",
        function() return db().wantedOn ~= false end, function(v) db().wantedOn = v end)
    check("Share with my guild", "send to and take from your guild",
        function() return db().wantedGuild ~= false end, function(v) db().wantedGuild = v end)
    check("Share with my friends", "online friends who run WatchX",
        function() return db().wantedFriends ~= false end, function(v) db().wantedFriends = v end)
    check("Card + sound when one shows up", "a gold card and a sound when a WANTED player shows up",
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
    NewSub("avoid", "WatchXAvoidOptions", "Avoid & Good", "friendly players you don't want to group with – and the ones you'd gladly play with again")
    heading("AVOID LIST")
    check("Warn when they invite you or are in your group", "mid-screen + sound",
        function() return db().avoidGroup ~= false end, function(v) db().avoidGroup = v end)
    check("Mark their chat lines", "a red [Avoid] in front: say, yell, whispers, channels, group, guild",
        function() return db().avoidChat ~= false end, function(v) db().avoidChat = v end)
    y = y - 4
    addRow("Avoid player", "Name: note (Bob: ninja looter)", function(t)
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
            or (n .. (n == 1 and " player" or " players") .. " on your avoid list. Their notes are the same notes as in the Enemies window."))
    end
    y = y - 36
    -- Good to play with: the other way round – who you'd gladly group with again (one list or the other)
    heading("GOOD TO PLAY WITH")
    check("Mark their chat lines", "a green [Good] in front: say, yell, whispers, channels, group, guild – spot them asking for a group",
        function() return db().goodChat ~= false end, function(v) db().goodChat = v end)
    y = y - 4
    addRow("Good player", "Name: note (Kari: great healer)", function(t)
        local name, noteText = t:match("^([^:]+):%s*(.*)$")
        if not ns.SetGood(name or t, true, noteText) then ns.Print("That isn't a player name: " .. (name or t)) return false end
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
    local goodList = Button(o, "Good list...", 120, 22, function() ns.ShowHistory("good") end)
    goodList:SetPoint("TOPLEFT", o, "TOPLEFT", L + W - 122, y)
    local goodCount = note("")
    ns.RefreshGoodCount = function()
        local n = 0
        for _, r in pairs(db().enemies) do if r.good then n = n + 1 end end
        goodCount:SetText(n == 0 and "Nobody yet – right-click a player (their frame, the target, a name in chat): Good. Or add one above."
            or (n .. (n == 1 and " player" or " players") .. " on your good list – the Enemies window's Good tab: invite them, whisper them."))
    end
    y = y - 36
    closeCard()
    o:SetHeight(-y + 30)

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
            .. ") · click: settings · right-click: normal size")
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
    text:SetText("|cffffd100WatchX unlocked|r – drag the bars · click one: its settings · right-click: hide")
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
        Tip(self, "To the middle", "Moves everything back to the middle of the screen – after a new resolution or UI scale.",
            "|cffaaaaaaThe ones in a column down the middle go exactly to the middle; the ones off to the side keep their place beside them.|r")
    end)
    f.center:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetWidth(770)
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
    if ns.CastMove then ns.CastMove(true) end
    if ns.CdPulseMove then ns.CdPulseMove(true) end
    if ns.EnemyCdsMove then ns.EnemyCdsMove(true) end
    if ns.GearMove then ns.GearMove(true) end
    if ns.FlowMove then ns.FlowMove(true) end
    if ns.RangeMove then ns.RangeMove(true) end
    if ns.ShieldMove then ns.ShieldMove(true) end
    if ns.LowHPMove then ns.LowHPMove(true) end
    if ns.ProcsMove then ns.ProcsMove(true) end
    if ns.PortsMove then ns.PortsMove(true) end
    if ns.SellMove then ns.SellMove(true) end
    if ns.KBMove then ns.KBMove(true) end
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
    if ns.LowHPMove then ns.LowHPMove(false) end
    if ns.ProcsMove then ns.ProcsMove(false) end
    if ns.PortsMove then ns.PortsMove(false) end
    if ns.SellMove then ns.SellMove(false) end
    if ns.KBMove then ns.KBMove(false) end
    if ns.DispelMove then ns.DispelMove(false) end
    if ns.PlanMove then ns.PlanMove(false) end
    if ns.ResMove then ns.ResMove(false) end
    if ns.WhispersMove then ns.WhispersMove(false) end
    ns.Print(why or "Locked.")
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
    local TB_SIZE, TB_GAP = 14, 3
    for i = 1, ns.TITLE_SLOTS + 1 do
        local b = CreateFrame("Button", nil, f)
        b:SetSize(TB_SIZE, TB_SIZE)
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        hl:SetColorTexture(1, 1, 1, 0.2)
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
            local e = self.spec
            if not e then return end
            Tip(self, e.name, e.tip, e.now and e.now() or nil, self.slot and "|cffffd100Right-click:|r another button here" or "|cffffd100Right-click:|r unlock bars  ·  always here, on the right")
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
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
    -- (only what can't wait: stealth, and one who has you targeted. Their potions and stance are on their nameplate,
    -- and in this row's tooltip – in the list they pushed the name out of the row)
    local tags = ""
    if e.stealth and now - e.stealth < 60 then tags = tags .. "|cffd8a0ffSTEALTH|r  " end
    if e.targetingMe and now - e.targetingMe < 10 then tags = tags .. "|cffff5050> you|r  " end
    local lvl = (e.level and e.level > 0) and tostring(e.level) or "??"
    local info = tags .. lvl .. " " .. ClassName(e.class) .. (near and "" or ("  |cffaaaaaa" .. Ago(now - e.last) .. "|r"))
    -- in its class's colour; gone out of sight (not seen for a while): the same row, faded (its alpha, at the end)
    local look = e.class or ""
    if r.look ~= look then
        r.look = look
        r.bar:SetColorTexture(cr * 0.6, cg * 0.6, cb * 0.6, 0.9)
        r.name:SetTextColor(1, 1, 1)
        r.info:SetTextColor(1, 1, 1)
    end
    if r.nameText ~= name then r.nameText = name; r.name:SetText(name) end
    if r.infoText ~= info then   -- (never over the name: at most the row less room for a few letters of it)
        r.infoText = info
        r.info:SetWidth(0)
        r.info:SetText(info)
        local most = (r:GetWidth() or 0) - 70
        if most > 40 and (r.info:GetStringWidth() or 0) > most then r.info:SetWidth(most) end
    end
    r.shownKey = e.key
    local a = near and 1 or 0.4   -- (alpha: fine in a fight too)
    if r:GetAlpha() ~= a then r:SetAlpha(a) end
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
        cardBtn:SetScript("OnUpdate", function(self)   -- fades with the card (alpha is allowed in combat)
            if toast then self:SetAlpha(toast:IsShown() and toast:GetAlpha() or 0) end
        end)
    end
    cardBtn:SetAttribute("macrotext1", ns.TargetMacro(e.first or e.name, e.name, e.key or e.name))
    cardBtn.player = e
    if not ns.PlaceCard() then return end
    cardBtn:Show()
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
    { kind = "enemy",   label = "New enemy nearby", def = "ping", hint = "at most every 5 s" },
    { kind = "bounty",  label = "Bounty news",      def = "coins", hint = "posted, claimed, paid" },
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
-- a sound to pick on any settings page: Label ....... [ Ready check v ] [>]  hint – the picker's list, > plays it
function ns.SoundRow(page, x, ctrl, y, kind, label, hint)
    local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lab:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 4)
    lab:SetText(label)
    local b = FlatButton(page, "", 150, 20)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", ctrl, y - 1)
    function b.Paint()
        local cur = ns.SoundChoice(kind)
        ns.DropText(b, cur == "off" and "|cff808080Off|r" or ns.SoundLabel(cur))
    end
    b:SetScript("OnClick", function(self) ns.ToggleSoundMenu(self, kind, b.Paint) end)
    local play = FlatButton(page, ">", 24, 20, function() ns.TrySound(ns.SoundChoice(kind)) end)
    play:SetPoint("LEFT", b, "RIGHT", 4, 0)
    play:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Play it", label) end)
    play:SetScript("OnLeave", GameTooltip_Hide)
    if hint then
        local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("LEFT", play, "RIGHT", 10, 0)
        h:SetText(hint)
    end
    b.Paint()
    return b
end
-- a row pointing to another page: Label ....... [ Its page » ]  hint
function ns.GoRow(page, x, ctrl, y, label, key, button, hint)
    local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lab:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 4)
    lab:SetText(label)
    local b = FlatButton(page, button .. "  |cff999999»|r", 130, 20, function() ns.OpenWindow(key) end)
    b:SetPoint("TOPLEFT", page, "TOPLEFT", ctrl, y - 1)
    if hint then
        local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("LEFT", b, "RIGHT", 10, 0)
        h:SetText(hint)
    end
    return b
end
-- the combo points' colours, on any page: Colours [1][2][3][4][5] [All] [Normal] – a point: its own colour; All:
-- one colour for every point; Normal: red to green again. paint: the swatches again (each page shown: its own)
function ns.ComboColorRow(page, x, ctrl, y)
    local EDGE = ns.Kit.EDGE
    local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lab:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 4)
    lab:SetText("Combo colours")
    local fills = {}
    local function paint() for i, t in ipairs(fills) do local c = ns.ComboColor(i); t:SetColorTexture(c[1], c[2], c[3], 1) end end
    for i = 1, 5 do
        local b = CreateFrame("Button", nil, page)
        b:SetSize(34, 18)
        b:SetPoint("TOPLEFT", page, "TOPLEFT", ctrl + (i - 1) * 40, y - 2)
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
        b:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Combo point " .. i, "Click: pick its colour – All: one for every point") end)
        b:SetScript("OnLeave", GameTooltip_Hide)
    end
    local all = FlatButton(page, "All", 44, 20, function()
        ns.PickColor(ns.ComboColor(5), function(r, g, bl) ns.SetComboColorAll(r, g, bl); paint() end)
    end)
    all:SetPoint("TOPLEFT", page, "TOPLEFT", ctrl + 5 * 40 + 6, y - 1)
    all:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "One colour for all", "Click: pick it – every point gets it") end)
    all:SetScript("OnLeave", GameTooltip_Hide)
    local reset = FlatButton(page, "Normal", 70, 20, function() ns.SetComboColorAll(nil); paint() end)
    reset:SetPoint("LEFT", all, "RIGHT", 4, 0)
    reset:SetScript("OnEnter", function(self) ns.Kit.Tip(self, "Normal colours", "red to green, as they build up") end)
    reset:SetScript("OnLeave", GameTooltip_Hide)
    paint()
    page:HookScript("OnShow", paint)
    return paint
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
    ns.Print("Cards: New enemy " .. OnOff(d.newEnemyCard == true) .. " · KOS " .. OnOff(d.kosAlert ~= false) .. " · WANTED " .. OnOff(d.wantedAlert ~= false)
        .. " · Stealth " .. OnOff(d.stealthWarn ~= false) .. " · Enemies list " .. OnOff(d.nearby)
        .. (d.nearby and "" or " |cffffd100(the cards need it: /wx nearby on)|r")
        .. (plates and (" · nameplates out to " .. tostring(GetCVar and GetCVar("nameplateMaxDistance") or "?") .. " yd") or " · |cffffd100enemy nameplates off|r (V) – only your target and mouseover are seen"))
    local function Names(t) return (t and #t > 0) and (" (" .. table.concat(t, ", ") .. ")") or "" end
    ns.Print(("This session: %d enemy players seen · KOS %d%s · WANTED %d%s · stealths %d%s"):format(
        s.enemies or 0, s.kos and #s.kos or 0, Names(s.kos), s.wanted and #s.wanted or 0, Names(s.wanted),
        s.stealth or 0, ((s.stealthPlate or 0) + (s.stealthBuff or 0)) > 0 and (" (" .. (s.stealthBuff or 0) .. " by their buff, "
            .. (s.stealthPlate or 0) .. " after a hidden cast)") or ""))
    ns.Print(("Casts the game told of around you: %d · their spell hidden: %d · read from the cast instead: %d"):format(s.casts or 0, s.hidden or 0, s.fromGuid or 0)
        .. ((s.casts or 0) == 0 and " |cffaaaaaa(none: a stealth is seen by its buff then)|r" or ""))
    -- what can be read of an enemy's cast: its spell plainly, from the cast's GUID, or nothing – out of a fight and in one
    local function Row(w) return ("%d plain · %d from the cast · %d hidden"):format(s["plain" .. w] or 0, s["guid" .. w] or 0, s["hidden" .. w] or 0) end
    ns.Print("Enemy casts, out of a fight: " .. Row("Calm") .. "  |  in a fight: " .. Row("Fight"))
    local by = s.tricksBy or {}   -- (their potions and cooldowns: how each was seen)
    ns.Print(("Their potions & cooldowns seen: %d from their casts · %d from the news of their buffs · %d on them when their plate came · %d from debuffs on you and yours · %d from a stun, fear or silence on you · %d from an interrupt on you")
        :format(by.cast or 0, by.buff or 0, by.scan or 0, by.debuff or 0, by.cc or 0, by.interrupt or 0))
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
    for _, g in ipairs(BAR_BUTTONS) do for i = 1, g[2] do add(_G[g[1] .. i]) end end
    for bar = 1, 15 do for i = 1, 12 do add(_G["ElvUI_Bar" .. bar .. "Button" .. i]) end end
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
    "WatchXEating", "WatchXCombatText", "WatchXSwing", "WatchXCastBar", "WatchXCdPulse", "WatchXRange", "WatchXShield", "WatchXLowHP", "WatchXPorts",
    "WatchXKillingBlow", "WatchXProc", "WatchXProc2", "WatchXProc3", "WatchXRebuff", "WatchXDispels", "WatchXPlanBar", "WatchXResources", "WatchXSell",
    "WatchXFlowIn", "WatchXFlowOut", "WatchXFlowNote", "WatchXDruidMana", "WatchXEnemyCds", "WatchXGearBar", "WatchXGearTrinkets", "WatchXGearAll", "WatchXGearSetBar",
    "WatchXWhisperNote", "WatchXChatButton" }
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
            local l, t, r, b = Rect(f)
            if p and (rel == nil or rel == UIParent) and l then
                list[#list + 1] = { f = f, key = key, cx = (l + r) / 2, moved = db()[key] ~= nil }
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
        elseif e.moved then
            SavePoint(e.f, e.key)   -- (kept against the middle from now on)
        end
    end
    if ns.PlaceCard then ns.PlaceCard() end
    if ns.RefreshUI then ns.RefreshUI() end
    ns.Print(moved > 0 and ("To the middle: " .. moved .. " moved.") or "Already in the middle.")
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
        WatchXEating = { "Eating, drinking & camp", "main", function()   -- (all three: the food, Well Fed, the camp)
            db().eatTimer, db().eatFedTimer, db().campTimer = false, false, false
            if ns.RefreshEating then ns.Safe("hide", ns.RefreshEating) end
        end },
        WatchXCombatText = { "+Combat / -Combat", "flow", Off("combatText") },
        WatchXRange = { "Range", "range", Off("plateRange", function() if ns.StartRange then ns.StartRange() end end) },
        WatchXShield = { "Shield", "shield", Off("shieldBar", function() if ns.UpdateShield then ns.UpdateShield() end end) },
        WatchXLowHP = { "Low health", "main", Off("lowHp", function() if ns.UpdateLowHP then ns.UpdateLowHP() end end),
            extra = { "Icon / text  |cff9d9282(the words LOW HEALTH 18% in its place)|r", function()
                if ns.LowHPStyle then ns.LowHPStyle(db().lowHpStyle == "text" and "icon" or "text") end
            end } },
        WatchXPorts = { "Teleports & portals", "main", Off("portsButton", function() if ns.RefreshPorts then ns.RefreshPorts() end end) },
        WatchXKillingBlow = { "Killing blow", "flow", Off("kbSplash") },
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
        WatchXWhisperNote = { "Whisper note", "whispers", Off("whispersNote", function() if WatchXWhisperNote then WatchXWhisperNote:Hide() end end) },
        WatchXChatButton = { "Chat button", "whispers", Off("whispersButton", function() if ns.Whispers then ns.Whispers.RefreshButton() end end) },
        WatchXPlanBar = { "PvP planner bar", "planner", Off("planBar", function() if ns.RefreshPlanBar then ns.RefreshPlanBar() end end) },
        WatchXResources = { "Health & power", "resources", Off("resBar", function() if ns.RefreshResources then ns.RefreshResources() end end),
            extra = { function()
                if db().resOrder == "mp" then return "Flip: health on top" end
                return "Flip: " .. (ns.Res and ns.Res.PowerWord and ns.Res.PowerWord() or "Mana"):lower() .. " on top"
            end, function()
                db().resOrder = db().resOrder ~= "mp" and "mp" or nil
                if ns.RefreshResources then ns.RefreshResources() end
            end } },
    }
    ns.MOVE_MENUS = MENUS
    -- this one's middle on the screen's middle – as high as it is
    function ns.CenterOne(f)
        if not f or InCombatLockdown() then return end
        local l, t, r, b = Rect(f)
        local p, rel, rp, x, y = f:GetPoint()
        if not (l and p) or (rel and rel ~= UIParent) then return end
        local shift = UIParent:GetWidth() / 2 - (l + r) / 2
        f:ClearAllPoints()
        f:SetPoint(p, UIParent, rp or p, (x or 0) + shift / (f:GetScale() or 1), y or 0)
        local key = ns.pointFrames[f]
        if key then SavePoint(f, key) end
        if ns.PlaceCard then ns.PlaceCard() end
    end
    function ns.MoveMenu(f)
        local m = f and f.GetName and MENUS[f:GetName() or ""]
        if not m then return end
        local items = { { "Center  |cff9d9282(left – right; as high as it is)|r", function() ns.CenterOne(f) end } }
        if m.extra then   -- (its words can be a function: said as things are now)
            items[#items + 1] = { type(m.extra[1]) == "function" and m.extra[1]() or m.extra[1], m.extra[2] }
        end
        if m[3] then
            items[#items + 1] = { "Hide " .. m[1]:lower() .. "  |cff9d9282(back: Settings)|r", function()
                m[3]()
                f:Hide()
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

local Y, G = "|cffffd100", "|cffaaaaaa"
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
        Bullet(Y .. "Enemies|r – its own page under WatchX (PvP): a list of enemy players around you."),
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
        icon = LOGO,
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
                        tt:AddDoubleLine(mob.name, short .. (detail ~= "" and ("|cffaaaaaa · " .. detail .. "|r") or ""), 1, 1, 1)
                    end
                end
                if not any then tt:AddLine("No mobs watched", 0.6, 0.6, 0.6) end
            end
            tt:AddLine(" ")
            tt:AddLine("|cffffd100Click:|r the Enemies window   |cffffd100Right-click:|r settings", 1, 1, 1)
            tt:AddLine("|cffffd100Ctrl-click:|r PvP planner   |cffffd100Shift-click:|r how it works", 1, 1, 1)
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
        if not sb then P("The game's XP bar: not found.") return end
        local fill = sb.GetStatusBarTexture and sb:GetStatusBarTexture()
        local function R(r) local l, t, w, h = r:GetLeft(), r:GetTop(), r:GetWidth(), r:GetHeight() return ("%s,%s %sx%s"):format(tostring(l and math.floor(l)), tostring(t and math.floor(t)), tostring(w and math.floor(w)), tostring(h and math.floor(h))) end
        P(("The game's XP bar: %s (%s) · its fill: %s, layer %s"):format(tostring(sb.GetName and sb:GetName()), R(sb),
            fill and R(fill) or "none", fill and table.concat({ tostring((fill:GetDrawLayer())), tostring(select(2, fill:GetDrawLayer())) }, " ") or "?"))
        for _, k in ipairs({ "done", "todo", "rest", "tint" }) do
            local t = blizz[k]
            if t then P(("  %s: %s · layer %s %s · %s"):format(k, t:IsShown() and "shown" or "hidden", tostring((t:GetDrawLayer())),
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
        -- it came while you ate: that food gives a buff, after that many seconds – kept with the food you ate (by the
        -- item, below: the "Food" buff itself is the same for many foods, plain ones too)
        if s.fedAt then
            for _, e in ipairs(s.list) do
                if (e.kind == "hp" or e.kind == "both") and e.sid and e.ex and e.dur and e.dur > 0 then
                    local wait = s.fedAt - (e.ex - e.dur)
                    if wait > 1 and wait <= e.dur + 1 then e.fedWait = math.floor(wait + 0.5) end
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
        c.sure = sure or (#bySid == 1 and not next(byName))   -- (the one item that casts it: that one)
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

    -- a food that makes you Well Fed though its text doesn't say (an XP food on Forever): learned as it does – by the
    -- item you ate, only when it's sure which one – and its wait. (Learned by the "Food" buff before: that buff is
    -- many foods' – plain ones were taken for buff food. Those are forgotten.)
    local function LearnedWait(a, fi)
        local d = db()
        if not (fi and fi.id) then return nil end
        if fi.sure and a.src and a.src.fedWait then
            d.fedItems = d.fedItems or {}
            d.fedItems[fi.id] = a.src.fedWait
        end
        return d.fedItems and d.fedItems[fi.id]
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
            local learned = LearnedWait(a, fi)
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

    -- Three switches, each on its own (Settings > WatchX): the food and drink you're on (eatTimer), a food that gives
    -- Well Fed or more kill XP – its "Well Fed in 7s" – even with that off (eatFedTimer), and the camp: the sleeping
    -- bag and the campfire (campTimer). One place on the screen for all of them.
    local function BuffFood(a)
        if not (a.src and a.src.sid) then return false end
        local fi = FoodInfo(a)
        if not fi then return false end
        return fi.buff == true or LearnedWait(a, fi) ~= nil
    end
    function Draw()
        if not ns.db then return end
        local d = db()
        local eat, fed, camp = d.eatTimer ~= false, d.eatFedTimer ~= false, d.campTimer ~= false
        if d.fedFood ~= nil then d.fedFood = nil end   -- (learned by the "Food" buff: not to be trusted – see LearnedWait)
        local function hide()
            if f then f:Hide() end
            if ft then ft:Hide() end   -- (the "drag to move" label goes with it when you lock)
        end
        if not (eat or fed or camp) and not moving then hide() return end
        local list = Find()
        if #list == 0 then wipe(seen) end
        local lines = {}
        for _, a in ipairs(list) do   -- drink first (the one you sit for), then food
            if eat and (a.kind == "mp" or a.kind == "both") then lines[#lines + 1] = { a, "mp", "mana", "|cff4da6ff" } end
        end
        for _, a in ipairs(list) do   -- (eating off: a buff food's tile all the same, for its Well Fed)
            if (a.kind == "hp" or a.kind == "both") and (eat or (fed and BuffFood(a))) then
                lines[#lines + 1] = { a, "hp", "health", "|cff40ff40" }
            end
        end
        for _, a in ipairs(list) do   -- the camp: the sleeping bag's next stack, the fire's time
            if camp and (a.kind == "bag" or a.kind == "fire") then lines[#lines + 1] = { a, "camp" } end
        end
        if #lines == 0 and not moving then hide() return end
        if not f then Build() end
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
    -- What the food and drink you're on will still give: { hp = n, mp = n } – each buff's rate from its own text
    -- ("restores 4410 mana over 30 sec") × the time it has left, the tile's own numbers – and the first one's icon and
    -- time (mpIcon, mpStart, mpDur …): the health & power bar shows it
    function ns.EatingGain()
        local out = {}
        for _, a in ipairs(Find()) do
            for _, w in ipairs({ { "mp", "mana" }, { "hp", "health" } }) do
                if (a.kind == w[1] or a.kind == "both") and a.left and a.left > 0 and a.index then
                    local tk
                    local key = "tick" .. w[2]
                    if a.src then
                        if a.src[key] == nil then
                            local ps, amount, period = RateFromText(a.index, w[2])
                            a.src[key] = ps and { ps = ps, amount = amount, period = period } or false
                        end
                        tk = a.src[key] or nil
                    end
                    if tk and tk.ps then
                        out[w[1]] = (out[w[1]] or 0) + tk.ps * a.left
                        if not out[w[1] .. "Icon"] then
                            out[w[1] .. "Icon"] = a.icon or (w[1] == "mp" and WATER or FOOD)
                            if a.dur and a.dur > 0 then out[w[1] .. "Start"], out[w[1] .. "Dur"] = GetTime() + a.left - a.dur, a.dur end
                        end
                    end
                end
            end
        end
        return out
    end

    -- one tick of what you're on, from its own words: { hp = { amount, period }, mp = … } (the combat text, when the
    -- game hides your health or mana from addons)
    function ns.EatingTicks()
        local out
        for _, a in ipairs(Find()) do
            for _, w in ipairs({ { "mp", "mana" }, { "hp", "health" } }) do
                if (a.kind == w[1] or a.kind == "both") and (a.left == nil or a.left > 0) and a.index and a.src then
                    local key = "tick" .. w[2]
                    if a.src[key] == nil then
                        local ps, amount, period = RateFromText(a.index, w[2])
                        a.src[key] = ps and { ps = ps, amount = amount, period = period } or false
                    end
                    local tk = a.src[key]
                    if tk and tk.amount and not (out and out[w[1]]) then
                        out = out or {}
                        out[w[1]] = { amount = math.floor(tk.amount + 0.5), period = tk.period or 1 }
                    end
                end
            end
        end
        return out
    end
    -- what you're on now: { hp = the food's icon, mp = the drink's } – nil: neither (the combat text's ticks)
    function ns.EatingNow()
        local out
        for _, a in ipairs(Find()) do
            if (a.kind == "hp" or a.kind == "mp" or a.kind == "both") and (a.left == nil or a.left > 0) then
                out = out or {}
                if a.kind ~= "mp" then out.hp = out.hp or a.icon or FOOD end
                if a.kind ~= "hp" then out.mp = out.mp or a.icon or WATER end
            end
        end
        return out
    end

    -- Your buffs changed: looked at again on the next tick – or, while nothing shows, once a moment later (a burst
    -- of aura changes in a fight is one look, not dozens).
    -- In a fight none of it starts (no eating, drinking or camping): with nothing shown, one look after it.
    local ev, waiting, afterFight = CreateFrame("Frame"), false, false
    if not pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") then ev:RegisterEvent("UNIT_AURA") end
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_REGEN_ENABLED" then
            if not afterFight then return end
            afterFight = false
        elseif unit ~= "player" then return
        elseif not (f and f:IsShown()) and InCombatLockdown() then afterFight = true return end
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
    check("XP boost icons", "on every character below level " .. ns.MaxLevel(),
        function() return db().levelHelper ~= false end, function(v) db().levelHelper = v end)
    check("Only what's missing", "hides what you have and the grey tips (and the icons when all is set)",
        function() return db().levelMissing == true end, function(v) db().levelMissing = v end)
    check("Flash what's missing", "the missing icons pulse red",
        function() return db().levelFlash ~= false end, function(v) db().levelFlash = v end)
    check("Warn when a boost runs out", "mid-screen + sound: Well Fed, Well-Rested, tent and bag ready again",
        function() return db().levelWarn ~= false end, function(v) db().levelWarn = v end)
    check("Warnings in cities and inns too", "off: quiet while you're resting in town (XP boosts and buff warnings)",
        function() return db().warnInCity == true end, function(v) db().warnInCity = v end)
    check("Sound with warnings", "for XP boosts and buff warnings – off: the warnings without a sound",
        function() return db().buffSound ~= false end, function(v) db().buffSound = v end)
    check("XP bar", "under the icons: XP, rested, quests, time this level, when you'll level",
        function() return db().xpBar ~= false end, function(v) db().xpBar = v; ns.RefreshXPBar() end)
    check("XP bar between the mini bar and the Enemies list", "just level and %, same width – the rest when you hover it",
        function() return db().xpBarAttach ~= false end,
        function(v) db().xpBarAttach = v; ns.RefreshXPBar(); if ns.AttachNearby then ns.AttachNearby() end end)
    check("Quests on the game's XP bar", "the one at the bottom: ready to hand in (gold), in progress (faint) – and WatchX's lines when you hover it",
        function() return db().blizzXPBar ~= false end, function(v) db().blizzXPBar = v; ns.RefreshXPBar() end)
    check("XP an hour on the XP bar", "your XP an hour on the bar – Shift-click it: count again from now (what a farming spot gives)",
        function() return db().xpRateOnBar ~= false end, function(v) db().xpRateOnBar = v; ns.RefreshXPBar() end)
    check("Quest log: XP by zone", "at its top: your quests of the most (18/25) · each zone: its quests, then XP ready to hand in / in all – green: one to hand in",
        function() return db().questZones ~= false end, function(v) if ns.QuestZones then ns.QuestZones.Set(v) else db().questZones = v end end)
    check("Quest log: zones shut until you open them", "every zone shut as you log in, a new one as it comes – open the ones you want",
        function() return db().questShut ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetShut(v) else db().questShut = v end end)
    check("Quest log: ready to hand in", "a gold ? in its search box – click it: only the quests ready to hand in, by zone, who to take each to",
        function() return db().questReady ~= false end, function(v) if ns.QuestZones then ns.QuestZones.SetReady(v) else db().questReady = v end end)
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
        "With Hide in combat on, the icons hide when a fight starts and come back after it.",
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
        ns.SectionHead(page, L, y, text, W)
        y = y - 22
    end
    local function groups() local d = db(); if type(d.buffGroups) ~= "table" then d.buffGroups = {} end return d.buffGroups end

    check("Buff warnings", "mid-screen + chat (+ a sound, below), also in combat",
        function() return db().buffWarn ~= false end, function(v) db().buffWarn = v end)
    check("Warnings in cities and inns too", "off: quiet while you're resting in town (XP boosts and buff warnings)",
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
    soonHint:SetText("off: only when it's gone")
    y = y - 28
    check("Warn when it has run out", nil,
        function() return db().buffGone ~= false end, function(v) db().buffGone = v end)
    check("Sound with warnings", "for buff warnings and XP boosts – off: the warnings without a sound",
        function() return db().buffSound ~= false end, function(v) db().buffSound = v end)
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
    -- Your buffs as last read: name -> { ends, inst }. Forever can leave buffs you have out of a read for a while (a
    -- dungeon, the time after a fight): Ice Armor and Arcane Intellect were asked for while both were up. One seen with
    -- time left stays on until its time is up, the game says it went (the aura gone, or its combat text "<Ice Armor>
    -- fades" – a dispel in a fight), or you die.
    local kept = {}
    local function ReadHave()
        if haveGen == ns.auraGen and GetTime() - haveAt < 10 then return true end
        -- a fight (or its first seconds after): not now. "In combat" alone isn't enough to wait for – the game can
        -- keep you in it a long while after (a mob that won't let go): then the buffs count as long as all of them
        -- can be read, or the icons would stay as they were until something else changed.
        if InCombatLockdown() or (ns.combatEnd and GetTime() - ns.combatEnd < 3) then return false end
        local list = ns.ReadBuffs and ns.ReadBuffs() or {}
        if ns.AurasUnsure and ns.AurasUnsure() and (list.unreadable or #list == 0) then return false end
        wipe(have)
        local now = GetTime()
        for _, a in ipairs(list) do
            if type(a.name) == "string" then
                local k = a.name:lower()
                have[k] = true
                if (a.expires or 0) > now then
                    local e = kept[k] or {}
                    e.ends, e.inst = a.expires, a.inst
                    kept[k] = e
                end
            end
        end
        for k, e in pairs(kept) do
            if e.ends <= now + 1 then kept[k] = nil else have[k] = true end   -- (not in this read, but its time isn't up)
        end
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
    -- the game's word that a buff went (out of a fight the aura's instance is named; in one, its combat text) – and in a
    -- fight, a buff that came on you (yours, or given): its icon goes quiet at once (the icons themselves are secure, laid out
    -- again only after the fight; their alpha may change in one)
    local function Gone(name)
        if type(name) ~= "string" then return end
        kept[name:lower()] = nil
        haveGen = nil
    end
    local function Quiet(name)
        if type(name) ~= "string" or not (f and f.icons) then return end
        local low = name:lower()
        for _, b in ipairs(f.icons) do
            if b.line and not b.have and not b.slot and b:IsShown() then
                for _, n in ipairs(Names(b.line)) do
                    if n:lower() == low then
                        b.have = true
                        if b.pulse and b.pulse:IsPlaying() then b.pulse:Stop() end
                        b.flash:SetAlpha(0)
                        b.icon:SetDesaturated(true)
                        b.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
                        b:SetAlpha(db().rebuffAll == true and 0.4 or 0)
                        break
                    end
                end
            end
        end
    end
    local function Readable(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    function ns.RebuffNews(event, unit, a2)
        if event == "COMBAT_TEXT_UPDATE" then
            if unit ~= "AURA_END" or not GetCurrentCombatTextEventInfo then return end
            local ok, what = pcall(GetCurrentCombatTextEventInfo)
            Gone(ok and Readable(what) or nil)
        elseif event == "PLAYER_DEAD" then
            wipe(kept)
        elseif event == "UNIT_AURA" and unit == "player" and type(a2) == "table" then
            local gone = Readable(a2.removedAuraInstanceIDs)
            if type(gone) == "table" then
                for _, inst in ipairs(gone) do
                    inst = Readable(inst)
                    for k, e in pairs(kept) do if inst ~= nil and e.inst == inst then kept[k] = nil end end
                end
            end
            local added = Readable(a2.addedAuras)
            if type(added) == "table" and InCombatLockdown() then
                local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
                for _, a in ipairs(added) do
                    if type(a) == "table" and Readable(a.isHelpful) ~= false then
                        local n = Readable(a.name)
                        local id = tonumber(Readable(a.spellId))
                        if type(n) ~= "string" and id and get then local ok, r = pcall(get, id); n = ok and Readable(r) or nil end
                        Quiet(n)
                    end
                end
            end
        end
    end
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
                    local k = kept[n:lower()]
                    parts[#parts + 1] = ("%s: %s%s%s"):format(n,
                        k and ("|cff40ff40on|r |cff808080(%d s left)|r"):format(math.max(0, k.ends - GetTime()))
                            or have[n:lower()] and "|cff40ff40read|r" or "|cff808080not read|r",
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
                         "PLAYER_ALIVE", "BAG_UPDATE_DELAYED", "COMBAT_TEXT_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, event, unit, a2)
        if event == "COMBAT_TEXT_UPDATE" and unit ~= "AURA_END" then return end   -- (a fight's every number: nothing)
        if event == "COMBAT_TEXT_UPDATE" or event == "UNIT_AURA" or event == "PLAYER_DEAD" then
            ns.Safe("rebuff news", ns.RebuffNews, event, unit, a2)
        end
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
                hl:SetColorTexture(ns.Tone(1, 0.82, 0.25, 0.12))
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
        check("Show rebuff icons", "an icon for each of your own buffs you're missing – click it to cast", function() return db().rebuffOn ~= false end, function(v) db().rebuffOn = v end)
        check("In a column", "off: in a row (saved per character)", function() return db().rebuffVertical == true end, function(v) db().rebuffVertical = v end)
        check("Also the ones you have", "dimmed, with a green edge", function() return db().rebuffAll == true end, function(v) db().rebuffAll = v end)
        check("Always show the weapon icons", "main hand and off hand: the poison on it, faded, with its minutes left",
            function() return db().rebuffWeaponAlways ~= false end, function(v) db().rebuffWeaponAlways = v end)
        check("Pulse in cities and inns too", "off: the icons stay still while you're resting (in a city or an inn)",
            function() return db().rebuffRestQuiet ~= true end, function(v) db().rebuffRestQuiet = (not v) or nil end)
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
    -- /wx swing why: what the game said lately – kept as it came (a ring of 14, its tables used again), written out
    -- only when asked: nothing made on each swing
    local function Plain(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return v end
    local log, logAt = {}, 0
    local function Kept(v) if v ~= nil and Plain(v) == nil then return "hidden" end return v end   -- (hidden: said so)
    local function Note(e, a, b, c)
        logAt = logAt % 14 + 1
        local r = log[logAt] or {}
        log[logAt] = r
        r[1], r[2], r[3], r[4], r[5] = GetTime(), e, Kept(a), Kept(b), Kept(c)
    end

    local function SwingOn() return demo ~= nil or (db() and db().swingTimer ~= false) end
    local function WandOn() return demo ~= nil or (db() and db().wandTimer ~= false) end
    -- the shots timed: for the wand's own bar, the cast bar (Settings > Cast bar: Wand shots) or both
    local function ShotsOn() return WandOn() or (ns.CastWandOn and ns.CastWandOn()) or false end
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
        back:SetColorTexture(ns.Tone(0.08, 0.06, 0.04, 0.9))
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
            if label then label:Set(self, "|cffffd100Swing & wand timer|r · drag to move · wheel: size · right-click: hide a bar (" .. Pct(self:GetScale()) .. ")") end
        end)
        -- unlocked, right-click: hide (or show) the swing bar or the wand bar – a caster may want only the wand's;
        -- a click: its settings
        box:SetScript("OnMouseDown", function(self) ns.MoveDown(self) end)
        box:SetScript("OnMouseUp", function(self, button)
            if not moving then return end
            if button == "LeftButton" then if ns.MoveClicked(self) then ns.OpenSwingSettings() end return end
            if button ~= "RightButton" then return end
            ns.ShowMenu(self, "Swing & wand timer", {
                { "Center  |cff9d9282(left – right; as high as it is)|r", function() ns.CenterOne(self) end },
                { SwingOn() and "Hide the swing bar" or "Show the swing bar", function() db().swingTimer = not SwingOn(); ns.RefreshSwing() end },
                { WandOn() and "Hide the wand bar" or "Show the wand bar", function() db().wandTimer = not WandOn(); ns.RefreshSwing() end },
                { "Settings…", function() ns.OpenSwingSettings() end },
            })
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
            if b.ends and b.ends > now and b:IsShown() then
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
        if b.key ~= "r" or WandOn() then b:Show() end   -- (the wand's own bar off: timed still, for the cast bar)
        Layout()
        if left <= 0 then Done(b) return end
        if b.key == "r" and ns.CastWandShot then ns.CastWandShot(shotKind, total, left) end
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
        elseif ShotsOn() and Repeating() then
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
        if not ShotsOn() then return end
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
        if e == "PLAYER_SWING" or (e ~= "UNIT_COMBAT" and (unit == "player" or e:find("AUTOREPEAT") or e:find("COMBAT"))) then
            Note(e, unit, a2, a3)
        end
        if demo then return end
        if e == "PLAYER_SWING" then
            -- the game: a swing went, the next in dur seconds (0 main hand, 1 off hand, 2 ranged)
            local dur, kind = Plain(unit), Plain(a2)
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
                if not ShotsOn() then return end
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
            if ns.CastWandStop then ns.CastWandStop() end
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
            elseif id == nil and a3 ~= nil and Repeating() and ShotsOn() and not native.ranged then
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
    -- the game's bars themselves (Main Hand, Off Hand, Ranged): hidden too – the setting alone left them on screen
    -- until the next login. One the game shows again meanwhile goes again; put back as they were when it's off.
    local GAME_SWING = { "SwingTimerMainHandFrame", "SwingTimerOffHandFrame", "SwingTimerRangedFrame" }
    local gameHid, gameWasShown = false, {}
    local function GameBars(hide)
        gameHid = false   -- (put back: its own OnShow mustn't hide it again)
        for _, n in ipairs(GAME_SWING) do
            local f = _G[n]
            if type(f) == "table" and f.Hide and f.HookScript then
                if not f.wxSwingHook then
                    f.wxSwingHook = true
                    f:HookScript("OnShow", function(self)
                        if gameHid and not (InCombatLockdown() and self.IsProtected and self:IsProtected()) then pcall(self.Hide, self) end
                    end)
                end
                if hide then
                    if not f.wxSwingHid then f.wxSwingHid = true; gameWasShown[n] = f:IsShown() and true or nil end
                    pcall(f.Hide, f)
                elseif f.wxSwingHid then
                    f.wxSwingHid = nil
                    if gameWasShown[n] then pcall(f.Show, f) end
                    gameWasShown[n] = nil
                end
            end
        end
        gameHid = hide and true or false
    end
    ns.SwingGameBars = GameBars   -- (tests)
    function BlizzBar()
        if not db() then return end
        local d = db()
        local want = (d.swingTimer ~= false or d.wandTimer ~= false or (ns.CastWandOn and ns.CastWandOn()))
            and d.swingHideBlizz ~= false   -- (your shots in the cast bar count: the game's Ranged bar off too)
        if InCombatLockdown and InCombatLockdown() then return end
        if want or gameHid then GameBars(want) end
        if not GetCVar or not SetCVar then return end
        local cur = GetCVar("showSwingTimer")
        if cur == nil then return end   -- (a client without it)
        if want and cur ~= "0" then
            if pcall(SetCVar, "showSwingTimer", "0") then d.blizzSwingWas = cur end
        elseif not want and d.blizzSwingWas then
            if pcall(SetCVar, "showSwingTimer", d.blizzSwingWas) then d.blizzSwingWas = nil end
        end
    end
    ns.SwingBlizzBar = BlizzBar

    -- (a line of it, written out)
    local function NoteText(r)
        local e, a, b, c = r[2], r[3], r[4], r[5]
        if e == "PLAYER_SWING" then
            return ("%.1f  SWING  %s s  %s"):format(r[1] % 1000, tostring(a or "hidden"), tostring(b or "hidden"))
        end
        local id = c ~= nil and c or ""
        return ("%.1f  %s"):format(r[1] % 1000, e:gsub("^UNIT_SPELLCAST_", ""):gsub("^PLAYER_", "")
            .. (id ~= "" and ("  " .. tostring(id) .. " " .. (type(c) == "number" and SpellName(c) or "")) or ""))
    end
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
        for i = 0, #log - 1 do P("  " .. NoteText(log[(logAt - 1 - i) % #log + 1])) end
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
            if b.name.SetFontObject then ns.BarFont(b.name, font); ns.BarFont(b.left, font) end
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
            if i == 3 and not WandOn() and ShotsOn() then
                b:Hide()   -- (its own bar off; timed still, for the cast bar)
            elseif not (i == 3 and WandOn() or i == 1 and SwingOn() or i == 2 and SwingOn() and OffOn()) then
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
            label:Set(box, "|cffffd100Swing & wand timer|r · drag to move · wheel: size · right-click: hide a bar (" .. Pct(box:GetScale()) .. ")")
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
            local h = ns.SectionHead(page, L, y, text)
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
        check("Wand timer", "your next wand shot (a hunter: Auto Shot) on a bar of its own  ·  or in the cast bar: the Cast bar page", "wandTimer", true)
        check("Hide the game's own swing bar", "while WatchX's is on – put back when you switch WatchX's off", "swingHideBlizz", true)
        heading("LOOK")
        refresh[#refresh + 1] = ns.BarFontRow(page, L + 4, CTRL, y); y = y - 27   -- (one font for all the bars)
        check("Names on the bars", "Swing / Main hand / Off hand / Wand", "swingNames", true)
        check("Seconds left on the bars", nil, "swingTime", true)
        check("Flat colour", "off: the game's shiny bar", "swingFlat", false)
        do
            local NAMES = { gold = "Gold", thin = "Thin", none = "None" }
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Frame")
            local b = FlatButton(page, "", 98, 20)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            ns.PickButton(b, "Frame", { { "gold", NAMES.gold }, { "thin", NAMES.thin }, { "none", NAMES.none } }, FrameStyle, function(v) db().swingFrame = v; changed() end)
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", b, "RIGHT", 10, 0)
            h:SetText("the edge round the bars")
            refresh[#refresh + 1] = function() b.Paint() end
            y = y - 27
        end
        stepper("Width", "normal 220", "swingWidth", 220, 20, 100, 400, function(v) return tostring(math.floor(v)) end)
        stepper("Height", "normal 14", "swingHeight", 14, 2, 8, 30, function(v) return tostring(math.floor(v)) end)
        stepper("Size", "or the wheel over it, unlocked", "swingScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
        heading("COLOURS")
        swatch("Main hand", "mh", L); swatch("Off hand", "oh", L + 200); y = y - 26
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
                .. "WatchX hides it while its bars are on (switch it off above to keep both).",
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

-- ---------------------------------------------------------------- cast bar (like Quartz's): your own casts
-- Off unless switched on. The spell's icon (its size yours, or none), its name, the time ("1.2 / 2.5") and your
-- latency at the end, in red: the time from sending the cast to the server starting it (Quartz's) – start the next
-- one when the fill reaches the red and it goes off without a gap. Channels run the other way. Interrupted: red.
-- Forever hides your own spells in a fight: the spell is read from the cast's GUID (plain), its cast time from the
-- spell's info; the game's own start and end when it gives them (they hold haste and pushback). The fill slides on
-- an animation and the time is written ten times a second, only while a cast runs – no per-frame Lua.
do (function()
    local box, bar, label, ticker, previewing
    local cur              -- the cast going: { name, icon, dur, start, channel, lag, guid }
    local sent, sentAt = {}, nil   -- castGUID -> when it was sent; the last one sent
    local sentTo = {}              -- castGUID -> who it was cast at (its name, as the game sent it)
    local COLORS = { cast = { 1, 0.7, 0 }, channel = { 0.35, 0.85, 0.35 }, fail = { 0.9, 0.15, 0.15 }, wand = { 0.68, 0.48, 1 } }
    local function Color(k)   -- (yours from its settings, or the normal one)
        local c = db().castColors and db().castColors[k]
        if type(c) == "table" and c[1] then return c end
        return COLORS[k]
    end
    -- its look, like the shield bar's: the frame (gold – a little outside it – thin, none), the bar (matte, shiny, flat)
    local function FrameStyle() local f = db().castFrame return (f == "thin" or f == "none") and f or "gold" end
    local function BarLook() local v = db().castTexture return (v == "shiny" or v == "flat") and v or "matte" end
    -- its style: Blizzard (the game's new cast bar – its own textures, its pip, a flash when it's done), Solid (one full
    -- colour, a flash when done), Flat, Matte, Shiny – or an effect (Glow, Ember …: heating up as it runs)
    local STYLES = { "blizzard", "solid", "flat", "matte", "shiny", "glow", "ember", "frost", "arcane", "fel", "holy" }
    local STYLE_NAMES = { blizzard = "Blizzard", solid = "Solid", flat = "Flat", matte = "Matte", shiny = "Shiny" }
    for k, v in pairs(ns.FX_NAMES) do STYLE_NAMES[k] = STYLE_NAMES[k] or v end
    local function Style()
        local v = db().castFX
        if v == "plain" then return BarLook() end   -- (2.38's first Plain: its Bar look)
        for _, k in ipairs(STYLES) do if k == v then return v end end
        return "blizzard"
    end
    ns.CastStyle = Style
    local ATLAS = { cast = { "ui-castingbar-filling-standard" }, channel = { "ui-castingbar-filling-channel" },
        fail = { "ui-castingbar-filling-interrupted", "ui-castingbar-interrupted" } }
    local function HasAtlas(a)
        if not (C_Texture and C_Texture.GetAtlasInfo) then return false end
        local ok, info = pcall(C_Texture.GetAtlasInfo, a)
        return ok and info ~= nil
    end
    local function AtlasFor(kind)
        for _, a in ipairs(ATLAS[kind] or {}) do if HasAtlas(a) then return a end end
    end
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
    local function D() return db() end
    local function On() return D() and D().castBar == true end
    local function Opt(k) return D()[k] ~= false end
    local function W() return math.max(120, math.min(500, tonumber(D().castWidth) or 240)) end
    local function H() return math.max(12, math.min(40, tonumber(D().castHeight) or 20)) end
    -- the spell's icon: "inside" (in the bar, at its left end – as tall as the fill), "beside" (left of the bar, its
    -- own size) or "none"; in the bar to begin with
    local function IconWhere()
        local v = db().castIconWhere
        if v == "inside" or v == "beside" or v == "none" then return v end
        if db().castIconShow == false then return "none" end   -- (the old Icon switch, off)
        return "inside"
    end
    ns.CastIconWhere = IconWhere
    function ns.CastIconSize()   -- beside the bar: its size (0: none); in it or none: 0
        if IconWhere() ~= "beside" then return 0 end
        return math.max(0, math.min(64, tonumber(db().castIcon) or 24))
    end
    local function IconOn() return IconWhere() == "inside" or ns.CastIconSize() > 0 end
    local function Secret(v) return issecretvalue and issecretvalue(v) or false end
    local function Plain(v) if Secret(v) then return nil end return v end
    local CW = 0   -- the fill's full width (the bar's inside)
    local Colorize   -- (below: its colours)

    local function Place(frac)
        frac = math.max(0, math.min(1, frac))
        bar.mover:ClearAllPoints()
        bar.mover:SetPoint("LEFT", bar.clip, "LEFT", -CW * (1 - frac), 0)
    end
    -- A new size keeps its middle where it was – the icon into the bar, a new width …: not just its left edge, so a bar
    -- you centred stays centred. (Before 2.51 the icon was beside it, in its size: the first time, from that size.)
    local function KeepMiddle(bw, bh, w, h, style)
        local d = D()
        local ow, oh = tonumber(d.castBoxW), tonumber(d.castBoxH)
        if not ow and d.castIconWhere == nil then
            local oic = d.castIconShow == false and 0 or math.max(0, math.min(64, tonumber(d.castIcon) or 24))
            ow, oh = oic + (oic > 0 and (style == "gold" and 11 or 5) or 0) + w, math.max(h, oic)
        end
        d.castBoxW, d.castBoxH = bw, bh
        local pt = d.castPoint
        if not (ow and oh) or type(pt) ~= "table" or type(pt[1]) ~= "string" or type(pt[3]) ~= "number" then return end
        local p = pt[1]
        local dx = p:find("LEFT") and (ow - bw) / 2 or p:find("RIGHT") and (bw - ow) / 2 or 0
        local dy = p:find("TOP") and (bh - oh) / 2 or p:find("BOTTOM") and (oh - bh) / 2 or 0
        if math.abs(dx) < 0.01 and math.abs(dy) < 0.01 then return end
        d.castPoint = { p, pt[2], pt[3] + dx, (pt[4] or 0) + dy }
        box:ClearAllPoints()
        box:SetPoint(p, UIParent, pt[2] or p, pt[3] + dx, (pt[4] or 0) + dy)
    end
    -- its size and look, from the settings
    local function Look()
        if not box then return end
        local w, h, ic = W(), H(), ns.CastIconSize()
        local inside = IconWhere() == "inside"
        local style = FrameStyle()
        local gap = ic > 0 and (style == "gold" and 11 or 5) or 0
        box:SetSize(ic + gap + w, math.max(h, ic))
        KeepMiddle(ic + gap + w, math.max(h, ic), w, h, style)
        box:SetScale(ClampScale(D().castScale))
        -- in the bar: on the bar (over its back), its left end, as tall as the fill – the fill starts after it
        local isz = inside and (h - 4) or ic
        local iw = inside and (isz + 1) or 0
        if box.icon.SetParent then box.icon:SetParent(inside and bar or box) end
        if box.iconRed and box.iconRed.SetParent then box.iconRed:SetParent(inside and bar or box) end   -- (its red with it)
        box.icon:SetDrawLayer("ARTWORK", 2)
        box.icon:ClearAllPoints()
        if inside then box.icon:SetPoint("LEFT", bar, "LEFT", 2, 0) else box.icon:SetPoint("LEFT", box, "LEFT", 0, 0) end
        box.icon:SetSize(math.max(1, isz), math.max(1, isz))
        box.icon:SetShown(IconOn() and (cur or box.example) and true or false)
        box.iconEdge:SetShown(ic > 0)
        box.iconFrame:SetShown(ic > 0)
        Edge(bar.edgeF, bar, style)
        Edge(box.iconFrame, box.icon, style)
        box.iconEdge:SetShown(ic > 0 and style == "none")   -- (no frame: a thin line round the icon all the same)
        bar.back:SetColorTexture(ns.Tone(0.08, 0.06, 0.04, math.max(0, math.min(1, tonumber(D().castBg) or 0.9))))
        Colorize(cur and (cur.wand and "wand" or cur.channel and "channel" or "cast") or "cast")
        box:SetAlpha(math.max(0.1, math.min(1, tonumber(D().castAlpha) or 1)))
        bar:ClearAllPoints()
        bar:SetPoint("RIGHT", box, "RIGHT", 0, 0)
        bar:SetSize(w, h)
        bar.clip:ClearAllPoints()
        bar.clip:SetPoint("TOPLEFT", bar, "TOPLEFT", 2 + iw, -2)
        bar.clip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -2, 2)
        CW = w - 4 - iw
        bar.mover:SetSize(CW, h - 4)
        bar.name:ClearAllPoints()
        bar.name:SetPoint("LEFT", bar, "LEFT", 6 + iw, 0)
        bar.spark:SetSize(16, h * 2)
        local font = h >= 20 and "GameFontHighlight" or "GameFontHighlightSmall"
        ns.BarFont(bar.name, font); ns.BarFont(bar.time, font)
        bar.name:SetShown(Opt("castName"))
        bar.time:SetShown(Opt("castTime"))
        bar.name:SetPoint("RIGHT", bar.time, "LEFT", -6, 0)
    end
    ns.CastLook = Look   -- (a new bar font: this one again too)
    local function Build()
        if box then return end
        box = CreateFrame("Frame", "WatchXCastBar", UIParent)
        box:SetFrameStrata("MEDIUM")
        box:SetClampedToScreen(true)
        box:SetMovable(true)
        LoadPoint(box, "castPoint", { "CENTER", "CENTER", 0, -210 })
        box:RegisterForDrag("LeftButton")
        ns.MoveHover(box)
        box:SetScript("OnDragStart", function(self) if moving then self.dragging = true; self:StartMoving() end end)
        box:SetScript("OnDragStop", function(self)
            if not self.dragging then return end
            self.dragging = nil
            self:StopMovingOrSizing()
            if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
            SavePoint(self, "castPoint")
        end)
        box:SetScript("OnMouseWheel", function(self, delta)
            if not moving then return end
            Rescale(self, "castScale", delta)
            SavePoint(self, "castPoint")
            if label then label:Set(self, "|cffffd100Cast bar|r · drag to move · wheel: size · right-click: hide it (" .. Pct(self:GetScale()) .. ")") end
        end)
        box:SetScript("OnMouseDown", function(self) ns.MoveDown(self) end)
        box:SetScript("OnMouseUp", function(self, button)
            if not moving then return end
            if button == "LeftButton" then if ns.MoveClicked(self) then ns.OpenCastSettings() end return end
            if button ~= "RightButton" then return end
            ns.ShowMenu(self, "Cast bar", {
                { "Center  |cff9d9282(left – right; as high as it is)|r", function() ns.CenterOne(self) end },
                { (IconWhere() == "inside" and ns.PICK_TICK or ns.PICK_NONE) .. "Icon in the bar", function() db().castIconWhere, db().castIconShow = "inside", nil; ns.RefreshCast() end },
                { (IconWhere() == "beside" and ns.PICK_TICK or ns.PICK_NONE) .. "Icon beside the bar", function() db().castIconWhere, db().castIconShow = "beside", nil; ns.RefreshCast() end },
                { (IconWhere() == "none" and ns.PICK_TICK or ns.PICK_NONE) .. "No icon", function() db().castIconWhere, db().castIconShow = "none", nil; ns.RefreshCast() end },
                { "Hide the cast bar", function() db().castBar = false; ns.RefreshCast() end },
                { "Settings…", function() ns.OpenCastSettings() end },
            })
        end)
        box:EnableMouse(false)
        -- the icon, left, in a thin edge
        box.iconEdge = box:CreateTexture(nil, "BACKGROUND")
        box.icon = box:CreateTexture(nil, "ARTWORK")
        box.icon:SetPoint("LEFT", box, "LEFT", 0, 0)
        box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        box.iconEdge:SetPoint("TOPLEFT", box.icon, "TOPLEFT", -1, 1)
        box.iconEdge:SetPoint("BOTTOMRIGHT", box.icon, "BOTTOMRIGHT", 1, -1)
        box.iconEdge:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.9)
        -- the bar
        bar = CreateFrame("Frame", nil, box)
        local back = bar:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(ns.Tone(0.08, 0.06, 0.04, 0.9))
        bar.back = back
        bar.clip = CreateFrame("Frame", nil, bar)
        bar.clip:SetPoint("TOPLEFT", bar, "TOPLEFT", 2, -2)
        bar.clip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", -2, 2)
        if bar.clip.SetClipsChildren then bar.clip:SetClipsChildren(true) end
        bar.mover = CreateFrame("Frame", nil, bar.clip)   -- the fill and its spark, slid in from the left
        bar.fill = bar.mover:CreateTexture(nil, "ARTWORK")
        bar.fill:SetAllPoints()
        bar.fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        -- matte: a soft shade over the fill – a little light on top, a little dark below
        bar.shade = bar.mover:CreateTexture(nil, "ARTWORK", nil, 1)
        bar.shade:SetAllPoints(bar.fill)
        bar.shade:SetColorTexture(1, 1, 1, 1)
        if not (CreateColor and bar.shade.SetGradient
                and pcall(bar.shade.SetGradient, bar.shade, "VERTICAL", CreateColor(0, 0, 0, 0.3), CreateColor(1, 1, 1, 0.12))) then
            bar.shade:SetColorTexture(0, 0, 0, 0.12)
        end
        -- the effect (Glow, Ember …): crisp, a glow on its leading edge that flickers a little, and the heat fading in
        -- as the cast runs – animations, only while a cast runs
        bar.fx = ns.FXParts(bar.mover, bar.fill, false)
        if bar.fx.heat.CreateAnimationGroup then
            bar.heatAg = bar.fx.heat:CreateAnimationGroup()
            bar.heatA = bar.heatAg:CreateAnimation("Alpha")
            if bar.heatAg.SetToFinalAlpha then bar.heatAg:SetToFinalAlpha(true) end
            bar.flickAg = bar.fx.glow:CreateAnimationGroup()
            bar.flickAg:SetLooping("BOUNCE")
            local fa = bar.flickAg:CreateAnimation("Alpha")
            fa:SetFromAlpha(1); fa:SetToAlpha(0.55); fa:SetDuration(0.22)
            if fa.SetSmoothing then fa:SetSmoothing("IN_OUT") end
        end
        bar.spark = bar.mover:CreateTexture(nil, "OVERLAY")
        bar.spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
        bar.spark:SetBlendMode("ADD")
        bar.spark:SetPoint("CENTER", bar.mover, "RIGHT", 0, 0)
        if bar.mover.CreateAnimationGroup then
            bar.ag = bar.mover:CreateAnimationGroup()
            bar.slide = bar.ag:CreateAnimation("Translation")
            bar.ag:SetScript("OnFinished", function() if cur then Place(cur.channel and 0 or 1) end end)   -- (it'd spring back)
        end
        -- a channel's ticks: notches over the fill (under the text)
        bar.tickF = CreateFrame("Frame", nil, bar.clip)
        bar.tickF:SetAllPoints(bar.clip)
        bar.tickF:SetFrameLevel((bar.mover:GetFrameLevel() or 1) + 1)
        bar.notch = {}
        -- your target out of the spell's reach while you cast at it: red over the bar, and over its icon
        bar.oor = bar.tickF:CreateTexture(nil, "OVERLAY", nil, 7)
        bar.oor:SetAllPoints(bar.clip)
        bar.oor:SetColorTexture(0.9, 0.08, 0.08, 0.55)
        bar.oor:Hide()
        box.iconRed = box:CreateTexture(nil, "OVERLAY")
        box.iconRed:SetAllPoints(box.icon)
        box.iconRed:SetTexture("Interface\\Buttons\\WHITE8X8")
        box.iconRed:SetVertexColor(1, 0.22, 0.22, 1)
        box.iconRed:SetBlendMode("MOD")
        box.iconRed:Hide()
        -- done: a short flash over the bar (an animation)
        bar.flash = bar.clip:CreateTexture(nil, "OVERLAY", nil, 3)
        bar.flash:SetAllPoints(bar.clip)
        bar.flash:SetTexture("Interface\\Buttons\\WHITE8X8")
        bar.flash:SetBlendMode("ADD")
        bar.flash:SetVertexColor(1, 0.95, 0.75, 1)
        bar.flash:SetAlpha(0)
        if bar.flash.CreateAnimationGroup then
            bar.flashAg = bar.flash:CreateAnimationGroup()
            local up = bar.flashAg:CreateAnimation("Alpha")
            up:SetFromAlpha(0); up:SetToAlpha(0.6); up:SetDuration(0.06); up:SetOrder(1)
            local down = bar.flashAg:CreateAnimation("Alpha")
            down:SetFromAlpha(0.6); down:SetToAlpha(0); down:SetDuration(0.35); down:SetOrder(2)
        end
        -- the latency: red at the end (a channel's: at its start)
        bar.lag = bar.clip:CreateTexture(nil, "OVERLAY")
        bar.lag:SetColorTexture(1, 0.1, 0.1, 0.55)
        local edge = CreateFrame("Frame", nil, bar)
        edge:SetAllPoints()
        edge:SetFrameLevel((bar:GetFrameLevel() or 1) + 4)
        bar.edgeF = CreateFrame("Frame", nil, bar)   -- its frame (Settings: gold, thin, none)
        bar.edgeF:SetFrameLevel((bar:GetFrameLevel() or 1) + 3)
        box.iconFrame = CreateFrame("Frame", nil, box)
        box.iconFrame:SetFrameLevel((box:GetFrameLevel() or 1) + 3)
        bar.name = edge:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        bar.name:SetPoint("LEFT", bar, "LEFT", 6, 0)
        bar.name:SetJustifyH("LEFT")
        bar.name:SetWordWrap(false)
        bar.time = edge:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        bar.time:SetPoint("RIGHT", bar, "RIGHT", -6, 0)
        bar.lagText = edge:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        bar.lagText:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", -2, -1)
        -- gone: a short fade (an animation too)
        if box.CreateAnimationGroup then
            box.fade = box:CreateAnimationGroup()
            local a = box.fade:CreateAnimation("Alpha")
            a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(0.35)
            box.fade:SetScript("OnFinished", function()
                if not cur and not box.example then box:Hide() end
                box:SetAlpha(math.max(0.1, math.min(1, tonumber(D().castAlpha) or 1)))
            end)
        end
        box:Hide()
        Look()
    end
    ns.CastBarFrame = function() return box, bar end   -- (tests)

    -- its colours: Plain (one colour, the bar's look) or the effect's – kind: "cast", "channel" or "fail"
    local SPARK = "Interface\\CastingBar\\UI-CastingBar-Spark"
    local function Spark(pip, r, g, b)
        local h = H()
        if pip and HasAtlas("ui-castingbar-pip") and pcall(bar.spark.SetAtlas, bar.spark, "ui-castingbar-pip", false) then
            bar.spark:SetBlendMode("BLEND")
            bar.spark:SetSize(math.max(4, math.floor(h * 0.35 + 0.5)), h + 4)
            bar.spark:SetVertexColor(1, 1, 1, 1)
            return
        end
        bar.spark:SetTexture(SPARK)
        bar.spark:SetBlendMode("ADD")
        bar.spark:SetSize(16, h * 2)
        bar.spark:SetVertexColor(r or 1, g or 1, b or 1, 1)
    end
    -- its colours in its style; what it does when done: "flash", "fx" (the effect's animations, and a flash), or nil.
    -- A wand shot: its own colour in every style (the game's cast texture greyed and tinted; an effect in its colour)
    function Colorize(kind)
        local style = Style()
        local col = Color(kind)
        local wand = kind == "wand"
        if bar.fill.SetDesaturated then bar.fill:SetDesaturated(false) end
        if style == "blizzard" then
            local a = AtlasFor(wand and "cast" or kind)
            if a and pcall(bar.fill.SetAtlas, bar.fill, a, false) then
                if wand and bar.fill.SetDesaturated then bar.fill:SetDesaturated(true) end
                bar.fill:SetVertexColor(wand and math.min(1, col[1] * 1.25) or 1, wand and math.min(1, col[2] * 1.25) or 1,
                    wand and math.min(1, col[3] * 1.25) or 1, 1)
                bar.shade:Hide()
                ns.FXPaint(bar.fx, false)
                Spark(true)
                return "flash"
            end
            style = "solid"   -- (the game's textures not there: one full colour)
        end
        if style == "solid" then
            bar.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
            bar.fill:SetVertexColor(1, 1, 1, 1)
            ns.FXGradient(bar.fill, { col[1] * 0.78, col[2] * 0.78, col[3] * 0.78 }, col, "VERTICAL")   -- (a little darker below)
            bar.shade:Hide()
            ns.FXPaint(bar.fx, true, col, col, col, H() - 4)
            bar.fx.glow:Hide(); bar.fx.heat:Hide()   -- (the light along its top only)
            Spark(false)
            return "flash"
        end
        if style == "flat" or style == "matte" or style == "shiny" then
            bar.fill:SetTexture(style == "shiny" and "Interface\\TargetingFrame\\UI-StatusBar" or "Interface\\Buttons\\WHITE8X8")
            bar.fill:SetVertexColor(col[1], col[2], col[3], 1)
            bar.shade:SetShown(style == "matte")
            ns.FXPaint(bar.fx, false)
            Spark(false)
            return nil
        end
        local base, hot, light = ns.FXColors(kind == "fail" and "glow" or wand and "own" or style, col)
        bar.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        bar.fill:SetVertexColor(1, 1, 1, 1)
        ns.FXGradient(bar.fill, base, hot)
        bar.shade:Hide()
        ns.FXPaint(bar.fx, true, base, hot, light, H() - 4)
        Spark(false, light[1], light[2], light[3])
        return "fx"
    end
    local function FXStop()
        if bar.heatAg then bar.heatAg:Stop() end
        if bar.flickAg then bar.flickAg:Stop() end
    end
    local function Lag(c)
        local show = Opt("castLag") and c.lag and c.lag > 0 and c.dur > 0
        bar.lag:SetShown(show and true or false)
        bar.lagText:SetShown(show and D().castLagText == true or false)
        if not show then return end
        local w = math.max(1, math.min(CW, CW * c.lag / c.dur))
        bar.lag:ClearAllPoints()
        if c.channel then
            bar.lag:SetPoint("TOPLEFT", bar.clip, "TOPLEFT", 0, 0); bar.lag:SetPoint("BOTTOMLEFT", bar.clip, "BOTTOMLEFT", 0, 0)
        else
            bar.lag:SetPoint("TOPRIGHT", bar.clip, "TOPRIGHT", 0, 0); bar.lag:SetPoint("BOTTOMRIGHT", bar.clip, "BOTTOMRIGHT", 0, 0)
        end
        bar.lag:SetWidth(w)
        bar.lagText:SetText(math.floor(c.lag * 1000 + 0.5) .. " ms")
    end
    -- Channels that tick: one rank of each – its name, in your game's language, finds every rank – and how many ticks;
    -- or every = a tick each so many seconds, however long it runs (Arcane Missiles' ranks, the bandages)
    local TICKS = {
        [10] = 8,                  -- Blizzard
        [5143] = { every = 1 },    -- Arcane Missiles (3, 4, 5 by rank)
        [12051] = 4,               -- Evocation
        [689] = 5,                 -- Drain Life
        [5138] = 5,                -- Drain Mana
        [1120] = 5,                -- Drain Soul
        [755] = 10,                -- Health Funnel
        [1949] = 15,               -- Hellfire
        [5740] = 4,                -- Rain of Fire
        [15407] = 3,               -- Mind Flay
        [16914] = 10,              -- Hurricane
        [740] = 5,                 -- Tranquility
        [1510] = 6,                -- Volley
        [746] = { every = 1 },     -- First Aid (the bandages)
        [20577] = 5,               -- Cannibalize
    }
    ns.CAST_TICKS = TICKS
    local tickNames, tickNamesAll
    local function NameOf(id)
        if C_Spell and C_Spell.GetSpellName then
            local ok, n = pcall(C_Spell.GetSpellName, id)
            n = ok and Plain(n)
            if type(n) == "string" then return n end
        end
        if C_Spell and C_Spell.GetSpellInfo then
            local ok, i = pcall(C_Spell.GetSpellInfo, id)
            local n = ok and type(i) == "table" and not Secret(i) and Plain(i.name)
            if type(n) == "string" then return n end
        end
    end
    -- its ticks and the time between them (0: none known)
    local function TicksFor(c)
        if not (c and c.channel and not c.wand and type(c.dur) == "number" and c.dur > 0) then return 0, 0 end
        local t = type(c.spell) == "number" and TICKS[c.spell]
        if not t and type(c.name) == "string" and not Secret(c.name) then
            if not tickNamesAll then
                tickNames, tickNamesAll = tickNames or {}, true
                for id, v in pairs(TICKS) do
                    local n = NameOf(id)
                    if n then tickNames[n] = v else tickNamesAll = false end
                end
            end
            t = tickNames[c.name]
        end
        if type(t) == "table" then
            local n = math.floor(c.dur / t.every + 0.5)
            return n, n > 0 and t.every or 0
        end
        if type(t) == "number" then return t, c.dur / t end
        return 0, 0
    end
    -- the notches: where each tick lands, the fill running out from the right; cut short (a hit), the ones past its
    -- new end go – the ticks keep their time
    local function Notches(c)
        local n, every = 0, 0
        if c and c.channel and not c.wand and Opt("castTicks") and (c.ticks or 0) > 1 then n, every = c.ticks, c.every or 0 end
        local shown = 0
        for i = 1, n - 1 do
            local t = i * every
            if t < c.dur - 0.05 then
                shown = shown + 1
                local k = bar.notch[shown]
                if not k then
                    k = bar.tickF:CreateTexture(nil, "OVERLAY")
                    k:SetColorTexture(0, 0, 0, 0.7)
                    k:SetWidth(2)
                    k.lit = bar.tickF:CreateTexture(nil, "OVERLAY")
                    k.lit:SetColorTexture(1, 0.95, 0.8, 0.35)
                    k.lit:SetWidth(1)
                    k.lit:SetPoint("TOPLEFT", k, "TOPRIGHT", 0, 0)
                    k.lit:SetPoint("BOTTOMLEFT", k, "BOTTOMRIGHT", 0, 0)
                    bar.notch[shown] = k
                end
                local x = math.floor(CW * (1 - t / c.dur) + 0.5) - 1
                k:ClearAllPoints()
                k:SetPoint("TOPLEFT", bar.tickF, "TOPLEFT", x, 0)
                k:SetPoint("BOTTOMLEFT", bar.tickF, "BOTTOMLEFT", x, 0)
                k:Show(); k.lit:Show()
            end
        end
        for i = shown + 1, #bar.notch do bar.notch[i]:Hide(); bar.notch[i].lit:Hide() end
    end
    -- Red when out of range (its settings): does the spell reach your target, cast at it – true, false, nil (can't
    -- tell: no target, cast at someone else, a spell without a range) or the game's hidden answer in a fight
    local function InReach(c)
        if not (c and c.spell) or c.wand or D().castRange == false then return nil end
        if Plain(UnitExists("target")) ~= true then return nil end
        if type(c.to) == "string" and c.to ~= "" then   -- (cast at someone else – a mouseover, your focus: not your target)
            local n = Plain(UnitName("target"))
            if type(n) == "string" and c.to:match("^[^%-]+") ~= n then return nil end
        end
        if not (C_Spell and C_Spell.IsSpellInRange) then return nil end
        local ok, v = pcall(C_Spell.IsSpellInRange, c.spell, "target")
        if not ok then return nil end
        if v == 1 then return true elseif v == 0 then return false end
        return v
    end
    ns.CastInReach = function() return InReach(cur) end   -- (tests)
    local function Reach(c)
        if not (bar and bar.oor) then return end
        local v = InReach(c)
        if Secret(v) then   -- (hidden in a fight: shown by it as the game allows)
            if bar.oor.SetAlphaFromBoolean then
                bar.oor:SetAlphaFromBoolean(v, 0, 1); bar.oor:Show()
                box.iconRed:SetAlphaFromBoolean(v, 0, 1); box.iconRed:SetShown(box.icon:IsShown())
            else bar.oor:Hide(); box.iconRed:Hide() end
            return
        end
        bar.oor:SetAlpha(1); box.iconRed:SetAlpha(1)
        bar.oor:SetShown(v == false)
        box.iconRed:SetShown(v == false and box.icon:IsShown())
    end
    -- the time: "1.2 / 2.5" (or just what's left)
    local function Tick()
        local c = cur
        if not (c and box) then
            if ticker then ticker:Cancel(); ticker = nil end
            return
        end
        local left = math.max(0, c.start + c.dur - GetTime())
        bar.time:SetText(Opt("castTotal") and ("%.1f / %.1f"):format(left, c.dur) or ("%.1f"):format(left))
        Reach(c)
    end
    local function Run()
        local c = cur
        local now = GetTime()
        local done = math.max(0, math.min(1, (now - c.start) / c.dur))
        FXStop()
        bar.mode = Colorize(c.wand and "wand" or c.channel and "channel" or "cast")
        if bar.mode == "fx" and bar.heatAg then   -- heating up: from where it is to full
            bar.fx.heat:SetAlpha(done)
            local left = c.dur * (1 - done)
            if left > 0 then
                bar.heatA:SetFromAlpha(done); bar.heatA:SetToAlpha(1); bar.heatA:SetDuration(left)
                bar.heatAg:Play()
            end
            bar.flickAg:Play()
        end
        if box.fade then box.fade:Stop() end
        box:SetAlpha(math.max(0.1, math.min(1, tonumber(D().castAlpha) or 1)))
        Place(c.channel and (1 - done) or done)
        if bar.ag then
            bar.ag:Stop()
            local left = c.dur * (1 - done)
            if left > 0 then
                bar.slide:SetOffset((c.channel and -1 or 1) * CW * (1 - done), 0)
                bar.slide:SetDuration(left)
                bar.ag:Play()
            end
        end
        bar.spark:Show()
        pcall(bar.name.SetText, bar.name, c.name or "")      -- (in a fight it may be hidden: the text takes it)
        if not pcall(box.icon.SetTexture, box.icon, c.icon or 136243) then box.icon:SetTexture(136243) end
        box.icon:SetShown(IconOn())
        Lag(c)
        if c.channel and c.ticks == nil then c.ticks, c.every = TicksFor(c) end
        Notches(c)
        box:Show()
        Tick()
        if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(0.1, function() ns.Safe("cast bar", Tick) end) end
    end
    local function Finish(how)
        local c = cur
        if not c then return end
        cur = nil
        if ticker then ticker:Cancel(); ticker = nil end
        Reach(nil)
        if bar.ag then bar.ag:Stop() end
        FXStop()
        bar.spark:Hide()
        if how ~= "done" then Notches(nil) end
        if how == "fail" then
            Place(1)
            if Colorize("fail") == "fx" then bar.fx.heat:SetAlpha(0); bar.fx.glow:Hide() end
            bar.name:SetText(c.why or "Interrupted")
            bar.time:SetText("")
            C_Timer.After(0.7, function() if not cur and box.fade then box.fade:Play() elseif not cur then box:Hide() end end)
        elseif how == "stop" then   -- (you stopped shooting: that shot never goes – just gone, where it stood)
            Place((GetTime() - c.start) / c.dur)
            bar.time:SetText("")
            if box.fade then box.fade:Play() else box:Hide() end
        else
            Place(c.channel and 0 or 1)
            bar.fx.heat:SetAlpha(1)   -- (done: full heat as it fades)
            if bar.mode and bar.flashAg then bar.flashAg:Stop(); bar.flashAg:Play() end   -- (a flash, like the game's)
            if box.fade then box.fade:Play() else box:Hide() end
        end
    end
    ns.CastFinish = Finish

    -- Wand shots (Settings > Cast bar, off to begin with): while you shoot your wand – a hunter: Auto Shot – the
    -- bar fills to the next shot, in its own colour. The swing timer's clock times them (the game's own time for each
    -- shot, PLAYER_SWING), the wand's own bar on or off. A spell you cast goes first; the next shot after it.
    local wandTimer
    function ns.CastWandOn() return On() and D().castWand == true or false end
    -- switched on: the wand's own bar (Swing & wand timer) off meanwhile – one place for them – and the cast bar on;
    -- switched off: the wand's own bar back as it was
    function ns.SetCastWand(v)
        local d = D()
        if v then
            if d.castWand ~= true then d.wandTimerWas = d.wandTimer ~= false end
            d.castWand, d.wandTimer = true, false
            d.castBar = true
        else
            d.castWand = false
            if d.wandTimerWas then d.wandTimer = nil end
            d.wandTimerWas = nil
        end
        ns.RefreshCast()
        if ns.RefreshSwing then ns.RefreshSwing() end
    end
    local function WandIcon(kind)
        local ok, t = pcall(GetInventoryItemTexture, "player", 18)   -- (the wand itself, in the ranged slot)
        t = ok and Plain(t) or nil
        if t then return t end
        if C_Spell and C_Spell.GetSpellTexture then
            local ok2, t2 = pcall(C_Spell.GetSpellTexture, kind == "Auto Shot" and 75 or 5019)
            t2 = ok2 and Plain(t2) or nil
            if t2 then return t2 end
        end
        return "Interface\\Icons\\INV_Wand_07"
    end
    function ns.CastWandShot(kind, total, left)
        if not ns.CastWandOn() or not (type(total) == "number" and total > 0) then return end
        if cur and not cur.wand then return end   -- (a spell going: that one)
        Build()
        left = math.max(0, math.min(tonumber(left) or total, total))
        box.example = nil
        cur = { name = kind == "Auto Shot" and "Auto Shot" or "Wand", icon = WandIcon(kind), dur = total,
            start = GetTime() - (total - left), wand = true }
        local c = cur
        Run()
        if wandTimer then wandTimer:Cancel() end
        wandTimer = C_Timer.NewTimer(left, function()
            wandTimer = nil
            if cur == c then ns.Safe("cast bar", Finish, "done") end
        end)
    end
    function ns.CastWandStop()
        if not (cur and cur.wand) then return end
        if wandTimer then wandTimer:Cancel(); wandTimer = nil end
        Finish("stop")
    end

    -- the spell: plain, or read from the cast's GUID ("Cast-3-4170-0-7-<spell>-…") when the game hides it
    local function SpellOf(guid, id)
        id = Plain(id)
        if type(id) == "number" then return id end
        local g = Plain(guid)
        return type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
    end
    local function Info(id)
        if not (id and C_Spell and C_Spell.GetSpellInfo) then return end
        local ok, i = pcall(C_Spell.GetSpellInfo, id)
        if not ok or type(i) ~= "table" or Secret(i) then return end
        return Plain(i.name), Plain(i.iconID), tonumber(Plain(i.castTime))
    end
    -- a channel's length from its text ("… for 5 sec", "over 3 sec") when the game doesn't say
    local function ChannelGuess(id)
        local ok, t = pcall(C_Spell and C_Spell.GetSpellDescription or function() end, id)
        t = ok and Plain(t)
        if type(t) ~= "string" then return nil end
        local n = t:match("[Ff]or (%d+%.?%d*) sec") or t:match("[Oo]ver (%d+%.?%d*) sec")
        return tonumber(n)
    end
    local function Begin(channel, guid, id)
        if not On() then return end
        Build()
        local spell = SpellOf(guid, id)
        if (spell == 5019 or spell == 75) and ns.CastWandOn() then return end   -- (a shot: the wand shots show it)
        local iname, iicon, ctime = Info(spell)
        local f = channel and UnitChannelInfo or UnitCastingInfo
        local name, tex, s, e
        if f then
            local ok, n, _, t, st, en = pcall(f, "player")
            if ok then name, tex, s, e = n, t, Plain(st), Plain(en) end
        end
        local now = GetTime()
        local dur, start
        if type(s) == "number" and type(e) == "number" and e > s then dur, start = (e - s) / 1000, s / 1000
        elseif not channel and ctime and ctime > 0 then dur, start = ctime / 1000, now
        elseif channel then dur, start = ChannelGuess(spell), now end
        if not (dur and dur > 0) then return end
        -- the latency: from sending it to the server starting it (or the game's own figure)
        local g = Plain(guid)
        local at = (type(g) == "string" and sent[g]) or sentAt
        local lag = (at and now - at >= 0 and now - at < 1.5) and (now - at) or nil
        if not lag and GetNetStats then
            local ok, _, _, home, world = pcall(GetNetStats)
            local ms = ok and tonumber(Plain(world)) or nil
            if ms and ms > 0 then lag = ms / 1000 end
        end
        box.example = nil
        cur = { name = iname or name, icon = iicon or tex, dur = dur, start = start, channel = channel, lag = lag,
            guid = type(g) == "string" and g or nil, spell = spell, to = type(g) == "string" and sentTo[g] or nil }
        Run()
    end
    -- pushed back (a hit while casting) or a channel cut short: the game's new times, when it gives them
    local function Moved()
        local c = cur
        if not c then return end
        local f = c.channel and UnitChannelInfo or UnitCastingInfo
        if not f then return end
        local ok, _, _, _, s, e = pcall(f, "player")
        s, e = ok and Plain(s), ok and Plain(e)
        if type(s) == "number" and type(e) == "number" and e > s then
            c.start, c.dur = s / 1000, (e - s) / 1000
            Run()
        end
    end
    local function Mine(guid) local g = Plain(guid) return not (cur and cur.guid and type(g) == "string") or g == cur.guid end

    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
            "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_CHANNEL_START",
            "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
        if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, e, "player") else pcall(ev.RegisterEvent, ev, e) end
    end
    ev:SetScript("OnEvent", function(_, e, unit, a1, a2, a3)
        if unit ~= "player" or not db() then return end
        ns.Safe("cast bar", function()
            if e == "UNIT_SPELLCAST_SENT" then   -- (unit, target, castGUID, spellID)
                local g = Plain(a2)
                sentAt = GetTime()
                if type(g) == "string" then sent[g] = sentAt; sentTo[g] = Plain(a1) end
            elseif not On() then
                if cur then cur = nil; if box then box:Hide() end end
            elseif e == "UNIT_SPELLCAST_START" then Begin(false, a1, a2)
            elseif e == "UNIT_SPELLCAST_CHANNEL_START" then Begin(true, a1, a2)
            elseif e == "UNIT_SPELLCAST_DELAYED" or e == "UNIT_SPELLCAST_CHANNEL_UPDATE" then Moved()
            elseif e == "UNIT_SPELLCAST_SUCCEEDED" then
                if cur and not cur.channel and not cur.wand and Mine(a1) then Finish("done") end
                local g = Plain(a1)
                if type(g) == "string" then sent[g] = nil; sentTo[g] = nil end
            elseif e == "UNIT_SPELLCAST_INTERRUPTED" then
                if cur and not cur.wand and Mine(a1) then cur.why = "Interrupted"; Finish("fail") end
            elseif e == "UNIT_SPELLCAST_FAILED" then
                if cur and not cur.channel and cur.guid and Plain(a1) == cur.guid then cur.why = "Failed"; Finish("fail") end
            elseif e == "UNIT_SPELLCAST_STOP" then
                if cur and not cur.channel and not cur.wand and Mine(a1) then Finish("done") end
            elseif e == "UNIT_SPELLCAST_CHANNEL_STOP" then
                if cur and cur.channel then Finish("done") end
            end
        end)
    end)

    -- the game's own cast bar: off while WatchX's is on (its events let go, so it never shows – as Quartz does it),
    -- back when WatchX's is off. Done at login too, and after each loading screen (the game may set it up again).
    local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
        "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_CHANNEL_STOP",
        "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE", "PLAYER_ENTERING_WORLD" }
    local blizzOff
    local function BlizzCast()
        local bf = PlayerCastingBarFrame or CastingBarFrame
        if not bf or not db() then return end
        local hide = On() and Opt("castHideBlizz")
        if hide then
            blizzOff = true
            local ok = bf.SetUnit and pcall(bf.SetUnit, bf, nil)          -- (the game's own way: no unit, no events)
            if not ok then pcall(bf.UnregisterAllEvents, bf) end
            pcall(bf.Hide, bf)
        elseif blizzOff then
            blizzOff = nil
            local ok = bf.SetUnit and pcall(bf.SetUnit, bf, "player", true, false)
            if not ok and CastingBarFrame_SetUnit then ok = pcall(CastingBarFrame_SetUnit, bf, "player", true, false) end
            if not ok then
                for _, e in ipairs(CAST_EVENTS) do
                    if e == "PLAYER_ENTERING_WORLD" or not bf.RegisterUnitEvent then pcall(bf.RegisterEvent, bf, e)
                    else pcall(bf.RegisterUnitEvent, bf, e, "player") end
                end
            end
        end
    end
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:HookScript("OnEvent", function(_, e)
        if e ~= "PLAYER_ENTERING_WORLD" then return end
        local d = db()   -- (Wand shots on from before it took the wand's own bar off: off now, once)
        if d and d.castWand == true and d.wandTimerWas == nil and d.wandTimer ~= false then
            d.wandTimer, d.wandTimerWas = false, true
            if ns.RefreshSwing then ns.RefreshSwing() end
        end
        if C_Timer then C_Timer.After(1, function() ns.Safe("cast bar", BlizzCast) end) end
    end)
    ns.CastBlizzBar = BlizzCast

    -- an example: to place it (unlocked) or to see your look (its settings page open)
    local function Example(on)
        if on and On() then
            Build()
            if cur then return end
            box.example = true
            FXStop()
            Colorize("cast")
            bar.fx.heat:SetAlpha(0.6)
            Place(0.6)
            bar.spark:Show()
            bar.name:SetText("Frostbolt")
            bar.time:SetText(Opt("castTotal") and "1.2 / 3.0" or "1.2")
            box.icon:SetTexture("Interface\\Icons\\Spell_Frost_FrostBolt02")
            box.icon:SetShown(IconOn())
            Lag({ dur = 3, lag = 0.12 })
            Notches(nil)
            if box.fade then box.fade:Stop() end
            box:SetAlpha(math.max(0.1, math.min(1, tonumber(D().castAlpha) or 1)))
            box:Show()
        elseif box and box.example then
            box.example = nil
            if not cur then box:Hide() end
        end
    end
    function ns.RefreshCast()
        BlizzCast()
        if ns.SwingBlizzBar then ns.SwingBlizzBar() end   -- (the game's Ranged bar: off while your shots are in here)
        if not On() then
            cur = nil
            if ticker then ticker:Cancel(); ticker = nil end
            if box then box.example = nil; box:Hide() end
            return
        end
        Build()
        if cur and cur.wand and not ns.CastWandOn() then   -- (wand shots switched off: that one goes)
            cur = nil
            if ticker then ticker:Cancel(); ticker = nil end
            box:Hide()
        end
        Look()
        if cur then Run() elseif moving or previewing then Example(true) end
    end
    function ns.CastPreview(on)
        previewing = on and true or false
        Example(on or moving)
    end
    -- unlocked: drag it, wheel: size
    function ns.CastMove(on)
        if on then
            if not On() then return end
            Build()
            Example(true)
            box:EnableMouse(true)
            box:EnableMouseWheel(true)
            label = label or MakeLabel("WatchXCastBarLabel")
            label:Set(box, "|cffffd100Cast bar|r · drag to move · wheel: size · right-click: hide it (" .. Pct(box:GetScale()) .. ")")
        elseif box then
            if box.dragging then box.dragging = nil; box:StopMovingOrSizing() end
            box:EnableMouse(false)
            box:EnableMouseWheel(false)
            if label then label:Hide() end
            Example(previewing)
        end
    end
    -- /wx cast: a made-up 2.5 s cast with 120 ms of latency, then a 3 s channel, then one interrupted
    function ns.CastDemo()
        if not On() then ns.Print("The cast bar is off – Settings > Cast bar (or the WatchX page) switches it on.") return end
        if moving then ns.StopMove() end
        Build(); Look()
        box.example = nil
        cur = { name = "Frostbolt", icon = "Interface\\Icons\\Spell_Frost_FrostBolt02", dur = 2.5, start = GetTime(), lag = 0.12 }
        Run()
        C_Timer.After(2.6, function()
            if cur and cur.name == "Frostbolt" then Finish("done") end
            C_Timer.After(0.6, function()
                cur = { name = "Arcane Missiles", icon = "Interface\\Icons\\Spell_Nature_StarFall", dur = 3, start = GetTime(), channel = true, lag = 0.12,
                    ticks = 3, every = 1 }
                Run()
                C_Timer.After(3.1, function()
                    if cur and cur.channel then Finish("done") end
                    C_Timer.After(0.6, function()
                        cur = { name = "Fireball", icon = "Interface\\Icons\\Spell_Fire_FlameBolt", dur = 3.5, start = GetTime(), lag = 0.12, why = "Interrupted" }
                        Run()
                        C_Timer.After(1.4, function() if cur and cur.name == "Fireball" then Finish("fail") end end)
                        if ns.CastWandOn() then   -- (then two wand shots)
                            C_Timer.After(2.6, function() ns.CastWandShot("Wand", 1.6, 1.6) end)
                            C_Timer.After(4.3, function() ns.CastWandShot("Wand", 1.6, 1.6) end)
                        end
                    end)
                end)
            end)
        end)
        ns.Print("Cast bar: a test – a 2.5 s cast (the red: 120 ms of latency), a 3 s channel, then one interrupted"
            .. (ns.CastWandOn() and ", and two wand shots" or "") .. ". Unlock bars to move it.")
    end

    -- Settings > WatchX > Cast bar
    function ns.OpenCastSettings() ns.OpenWindow("castbar") end
    function ns.BuildCastSettings()
        local page = CreateFrame("Frame", "WatchXCastOptions", UIParent)
        page:Hide()
        local L, CTRL = 20, 200
        local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
        title:SetText("Cast bar")
        local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
        sub:SetText("your casts: icon, name, time and latency  ·  it shows here while this page is open")
        local y, refresh = -50, {}
        local function changed() ns.RefreshCast(); for _, fn in ipairs(refresh) do fn() end end
        local function heading(text)
            y = y - 8
            local h = ns.SectionHead(page, L, y, text)
            y = y - 22
        end
        local function check(label, hint, key, default)
            local cb, name, rowH = ns.SwitchRow(page, L - 4, y + 2, label, hint)
            local function get() if default then return db()[key] ~= false end return db()[key] == true end
            cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; changed() end)
            refresh[#refresh + 1] = function() cb:SetChecked(get()) end
            y = y - rowH
            return cb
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
        heading("CAST BAR")
        check("Cast bar", "your own casts and channels, mid-screen", "castBar", false)
        check("Hide the game's cast bar", "while WatchX's is on – back when you switch it off", "castHideBlizz", true)
        check("Red when out of range", "your target out of the spell's reach while you cast at it: red over the bar and its icon", "castRange", true)
        check("Wand shots", "the cast bar times your wand shots too, in their own colour (a hunter: Auto Shot) – the wand's own bar off meanwhile", "castWand", false)
            :SetScript("OnClick", function(self) ns.SetCastWand(self:GetChecked() and true or false); changed() end)
        heading("ON THE BAR")
        do   -- the icon: in the bar, beside it, or none
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText("Icon")
            local b = FlatButton(page, "", 130, 20)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            ns.PickButton(b, "Icon", { { "inside", "In the bar" }, { "beside", "Beside the bar" }, { "none", "None" } }, IconWhere,
                function(v) db().castIconWhere, db().castIconShow = v, nil; changed() end)
            local ih = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            ih:SetPoint("LEFT", b, "RIGHT", 10, 0)
            ih:SetText("the spell's icon – at the bar's left end, or beside it (its size: below)")
            refresh[#refresh + 1] = function() b.Paint() end
            y = y - 27
        end
        check("Spell name", nil, "castName", true)
        check("Time", "what's left", "castTime", true)
        check("Total time too", "\"1.2 / 2.5\"", "castTotal", true)
        check("Channel ticks", "a notch where each tick lands – Blizzard, Drain Life, Arcane Missiles, Mind Flay …  ·  /wx cast shows one", "castTicks", true)
        check("Latency", "a red end on the bar: your latency – start your next cast when the fill reaches it", "castLag", true)
        check("Latency in ms", "under the bar", "castLagText", false)
        heading("LOOK")
        refresh[#refresh + 1] = ns.BarFontRow(page, L + 4, CTRL, y); y = y - 27   -- (one font for all the bars)
        local function cycle(label, key, names, order, get, hint)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", L + 4, y - 4)
            lab:SetText(label)
            local b = FlatButton(page, "", 98, 20)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", CTRL, y - 1)
            local opts = {}
            for _, k in ipairs(order) do opts[#opts + 1] = { k, names[k] } end
            ns.PickButton(b, label, opts, get, function(v) db()[key] = v; changed() end)
            local h = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
            h:SetPoint("LEFT", b, "RIGHT", 10, 0)
            h:SetText(hint)
            refresh[#refresh + 1] = function() b.Paint() end
            y = y - 27
        end
        cycle("Frame", "castFrame", { gold = "Gold", thin = "Thin", none = "None" }, { "gold", "thin", "none" }, FrameStyle,
            "the edge round the bar")
        cycle("Style", "castFX", STYLE_NAMES, STYLES, Style,
            "how the bar looks – Blizzard: the game's new cast bar")
        stepper("Background", "the dark box behind the bar – 0%: none", "castBg", 0.9, 0.1, 0, 1, function(v) return Pct(v) end)
        stepper("Opacity", "100%: solid · lower: see-through", "castAlpha", 1, 0.1, 0.1, 1, function(v) return Pct(v) end)
        -- the colours: a swatch each to click (the game's colour picker)
        local function swatch(label, key, x)
            local b = CreateFrame("Button", nil, page)
            b:SetSize(44, 18)
            b:SetPoint("TOPLEFT", page, "TOPLEFT", x + 92, y)
            local e = b:CreateTexture(nil, "BACKGROUND")
            e:SetAllPoints()
            e:SetColorTexture(EDGE[1], EDGE[2], EDGE[3], 0.9)
            local fill = b:CreateTexture(nil, "ARTWORK")
            fill:SetPoint("TOPLEFT", 2, -2); fill:SetPoint("BOTTOMRIGHT", -2, 2)
            local hl = b:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.2)
            b:SetScript("OnClick", function()
                ns.PickColor(Color(key), function(r, g, bl)
                    db().castColors = type(db().castColors) == "table" and db().castColors or {}
                    db().castColors[key] = { r, g, bl }
                    changed()
                end)
            end)
            b:SetScript("OnEnter", function(self) Tip(self, label, "Click: pick its colour") end)
            b:SetScript("OnLeave", GameTooltip_Hide)
            local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            lab:SetPoint("TOPLEFT", page, "TOPLEFT", x + 4, y - 2)
            lab:SetText(label)
            refresh[#refresh + 1] = function() local c = Color(key); fill:SetColorTexture(c[1], c[2], c[3], 1) end
        end
        swatch("Cast", "cast", L); swatch("Channel", "channel", L + 160); swatch("Interrupted", "fail", L + 320)
        swatch("Wand", "wand", L + 480); y = y - 26
        local normal = Button(page, "Normal colours", 130, 22, function() db().castColors = nil; changed() end)
        normal:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        y = y - 30
        heading("SIZE")
        stepper("Icon size", "beside the bar: 0 – 64 · in the bar: as tall as it", "castIcon", 24, 2, 0, 64, function(v) return tostring(math.floor(v)) end)
        stepper("Width", "120 – 500", "castWidth", 240, 20, 120, 500, function(v) return tostring(math.floor(v)) end)
        stepper("Height", "12 – 40", "castHeight", 20, 2, 12, 40, function(v) return tostring(math.floor(v)) end)
        stepper("Size", "or the wheel over it, unlocked", "castScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
        y = y - 6
        local test = Button(page, "Test", 80, 22, function() ns.CastDemo() end)
        test:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
        local th = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        th:SetPoint("LEFT", test, "RIGHT", 10, 0)
        th:SetText("a cast, a channel, one interrupted (and wand shots)  ·  /wx cast  ·  Unlock bars (top) to move it")
        y = y - 34
        page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.CastPreview(true) end)
        page:SetScript("OnHide", function() ns.CastPreview(false) end)
        page.contentH = -y + 40
        ns.AddTab("castbar", page, true)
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
                            if not mine.avoid then mine.good = mine.good or r.good end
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
        if ns.Setups then ns.Setups.AfterImport() end   -- (this character keeps its profile: what came in goes into it)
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
-- (where each group of icons goes and how big: PlateLayout.lua – Settings > Nameplates, dragged on a drawn nameplate)
local plateIcons, plateUnits = {}, {}   -- nameplate frame -> icon; nameplate unit -> true while it's up

local function Readable(v)
    local secret = issecretvalue
    if secret and v ~= nil and secret(v) then return nil end
    return v
end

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
            local _, class = UnitClass(unit)
            class = Readable(class)
            if type(class) == "string" then coords = (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) or CLASS_COORDS[class]; cls = class end
        end
    end
    ns.PlateGameBuffs(plate, hostile and d.plateHideBuffs == true)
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
    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls or "WARRIOR"]
    ns.PlateLayout.Effect(f, "class", size, true, cc and { cc.r, cc.g, cc.b } or nil)   -- (round it: as picked)
    f.heal:SetShown(isPlayer and d.plateHealer ~= false and ns.IsHealer(ns.PlayerKey(unit), unit) == true)
    if fresh and d.plateStance ~= false then ns.Safe("stance", ns.ScanStance, unit, true) end   -- (friend or foe)
    ns.PaintPlateExtras(f, unit, hostile)
    f:Show()
    if fresh and hostile and ns.ScanTricks then ns.Safe("enemy buffs", ns.ScanTricks, unit) end   -- (a potion on him already)
end
ns.UpdatePlateUnit = UpdatePlate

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
    local pots = d.platePotions ~= false and ns.ActivePotions(e) or {}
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
    local cds = d.plateCooldowns ~= false and ns.ActiveCooldowns(e) or {}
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
    -- the buffs on them you follow (Blessing of Freedom, Ice Block …): a glow, the time they have left
    local buffs = PL.On() and PL.Active(e) or {}
    f.buffs = f.buffs or {}
    local nb = math.min(#buffs, PL.MAX_BUFFS)
    for i = 1, math.max(nb, #f.buffs) do
        local q, b = buffs[i], f.buffs[i]
        if q and i <= nb then
            if not b then b = PL.BuffIcon(f); f.buffs[i] = b end
            PL.Effect(b, "buffs", PL.Place(b, "buffs", i, nb, under, plate).s)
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
function ns.ActiveCooldowns(e)
    local out, now = {}, GetTime()
    for _, c in pairs(e and e.cds or {}) do
        if c.untilT > now and (not ns.EnemyCdWanted or ns.EnemyCdWanted(c.label)) then out[#out + 1] = c end   -- (the ones you follow)
    end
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
        P("Stance: target a warrior first (a friend works too – Shift+V shows friends' nameplates).")
        return
    end
    local _, class = UnitClass(u)
    class = Readable(class)
    local hostile = ns.IsHostilePlayer(u)
    P(("Stance – %s: %s, %s."):format(Readable((UnitName(u))) or "your target", class and class:lower() or "class hidden",
        hostile and "an enemy" or "a friend"))
    if class and class ~= "WARRIOR" and class ~= "DRUID" then P("Only warriors have a stance (and druids a form).") end
    -- their buffs, as the game gives them to addons
    local A = C_UnitAuras
    local n, hidden, names = 0, 0, {}
    for i = 1, 40 do
        local ok, a = pcall(A and A.GetBuffDataByIndex or function() end, u, i)
        if not ok or type(a) ~= "table" then break end
        n = n + 1
        local nm, id = Readable(a.name), Readable(a.spellId)
        if nm or id then
            if #names < 6 then names[#names + 1] = tostring(nm or "?") .. (id and (" (" .. id .. ")") or "") end
        else
            hidden = hidden + 1
        end
    end
    P(("Their buffs: %d%s%s"):format(n, hidden > 0 and (", " .. hidden .. " |cffff8040hidden by the game|r") or "",
        #names > 0 and (" – " .. table.concat(names, ", ")) or ""))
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
        asked[#asked + 1] = k .. ": " .. (ok and (has and "|cff40ff40yes|r" or "no") or "|cffff8040can't ask|r")
    end
    P("Asked by name: " .. table.concat(asked, "  ·  "))
    if A and A.GetUnitAuraInstanceIDs then   -- (every buff by instance – the hidden one may be there)
        local ok, list = pcall(A.GetUnitAuraInstanceIDs, u, "HELPFUL")
        local seen = {}
        for _, inst in ipairs(ok and type(list) == "table" and list or {}) do
            local ok2, a = pcall(A.GetAuraDataByAuraInstanceID, u, inst)
            local nm = ok2 and type(a) == "table" and Readable(a.name)
            if nm and #seen < 8 then seen[#seen + 1] = tostring(nm) end
        end
        P("By instance: " .. (ok and type(list) == "table" and (#list .. (#seen > 0 and (" – " .. table.concat(seen, ", ")) or "")) or "|cffff8040can't ask|r"))
    end
    if ns.ScanStance then ns.ScanStance(u) end
    local key = ns.PlayerKey(u)
    local s = key and ns.stances and ns.stances[key]
    P("WatchX knows: " .. (s and ("|cffc8a878" .. s.st .. "|r – from " .. (s.how == "buff" and "his stance buff" or "a cast")
        .. ", " .. (time() - s.at < 60 and "just now" or (ns.AgoLong(time() - s.at) .. " ago"))) or "nothing yet – it's seen when he changes stance (the game's news of his buffs), "
        .. "or uses an ability only one stance allows (Overpower, Charge, Shield Block, Taunt, Whirlwind, Intercept …)"))
    local d = db()
    if d.plateStance == false then P("|cffff8040Warriors' stance is switched off|r – Settings > Nameplates.") end
    if hostile and not d.plateIcons then P("|cffff8040Class icon over enemy players is off|r – the stance shows on it (Settings > Nameplates).") end
    if not hostile and not d.plateFriendly then P("|cffff8040Class icon over friendly players is off|r – the stance shows on it (Settings > Nameplates).") end
    if C_NamePlate and C_NamePlate.GetNamePlateForUnit and not C_NamePlate.GetNamePlateForUnit(u) then
        P("|cffff8040No nameplate on them|r – V shows enemies' nameplates, Shift+V friends'.")
    end
    if not s then P("What the game tells WatchX when he changes stance: |cffffd100/wx stance watch|r (a minute, in chat).") end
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
                if type(info) ~= "table" then what = "auras changed (no details)"
                elseif Readable(info.isFullUpdate) == true then what = "auras: all read again"
                else
                    local parts = {}
                    for _, a in ipairs(Readable(info.addedAuras) or {}) do
                        local nm, id = type(a) == "table" and Readable(a.name), type(a) == "table" and Readable(a.spellId)
                        parts[#parts + 1] = "+" .. tostring(nm or "hidden") .. (id and (" (" .. id .. ")") or "")
                    end
                    local gone = Readable(info.removedAuraInstanceIDs)
                    if type(gone) == "table" and #gone > 0 then parts[#parts + 1] = "-" .. #gone .. " gone" end
                    if #parts == 0 then return end   -- (only their times or stacks: not news)
                    what = "auras " .. table.concat(parts, ", ")
                end
            else
                local id, how = Readable(a3), ""
                if type(id) ~= "number" then
                    local g = Readable(a2)
                    id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
                    how = id and " (read from the cast's ID)" or ""
                end
                local nm = id and C_Spell and C_Spell.GetSpellName and Readable(C_Spell.GetSpellName(id))
                what = event:gsub("UNIT_SPELLCAST_", ""):lower() .. ": " .. tostring(nm or "a hidden spell") .. (id and (" " .. id) or "") .. how
            end
            local now = GetTime()
            if f.last == what and now - (f.lastAt or 0) < 0.5 then return end   -- (the target and its nameplate: once)
            f.last, f.lastAt = what, now
            P("|cff9d9282[stance watch]|r " .. unit .. " – " .. what)
        end) end)
    end
    for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_AURA" }) do
        pcall(f.RegisterEvent, f, e)
    end
    local mine = GetTime() + 60
    f.untilT = mine
    P("Stance watch: for 60 s, every cast and buff or debuff change of your target in chat. Have him change stance – and use "
        .. "something else too (Battle Shout …), to see if his casts come through at all.")
    if C_Timer then C_Timer.After(60, function() if f.untilT == mine then f:UnregisterAllEvents(); P("Stance watch: over.") end end) end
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
    P(("A test on %s's nameplate for %d s: the stance (Defensive), potions (Free Action – it glows, Swiftness 12 s), cooldowns they've used (Kick, Blind, Vanish), buffs on them (Blessing of Freedom 10 s, Blessing of Protection), combo points (1 to 5) – each where you've put it: Settings > Nameplates.")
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
-- when it's over, the list's row too
function ns.OnEnemyTrickSeen(unit, e, newPot)
    if ns.UpdatePlateUnit then ns.Safe("nameplate icons", ns.UpdatePlateUnit, unit) end
    if ns.EnemyCds and e and e.cdLatest then ns.Safe("enemy cooldowns", ns.EnemyCds.Paint) end   -- (the bar)
    if newPot and C_Timer then C_Timer.After(newPot.dur + 0.2, ns.PlatesSoon) end
    local c = e and e.cdLatest
    if c and C_Timer and not c.timed then   -- (its icon away when it's back)
        c.timed = true
        C_Timer.After(math.max(0.2, c.untilT - GetTime() + 0.2), ns.PlatesSoon)
    end
    if ns.RefreshUI then ns.RefreshUI() end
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
        if ns.DebuffsFromAuras then ns.DebuffsFromAuras(unit, info) end   -- (a Blind on you: whose, his cooldown)
        if changed and plate then UpdatePlate(unit) end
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
                ns.Print("Combo points: target something with a nameplate to see where they go.")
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
    if ns.RefreshCast then ns.Safe("cast bar", ns.RefreshCast) end   -- (WatchX's on: the game's off, from the start)
    if ns.InitPlanner then ns.Safe("pvp planner", ns.InitPlanner) end
    if ns.InitResources then ns.Safe("health & power", ns.InitResources) end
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
