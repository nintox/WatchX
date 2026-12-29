-- WatchX – Cast bar (like Quartz's): your own casts
-- Off unless switched on. The spell's icon (its size yours, or none), its name, the time ("1.2 / 2.5") and your
-- latency at the end, in red: the time from sending the cast to the server starting it (Quartz's) – start the next
-- one when the fill reaches the red and it goes off without a gap. Channels run the other way. Interrupted: red.
-- Forever hides your own spells in a fight: the spell is read from the cast's GUID (plain), its cast time from the
-- spell's info; the game's own start and end when it gives them (they hold haste and pushback). The fill slides on
-- an animation and the time is written ten times a second, only while a cast runs – no per-frame Lua.

local _, ns = ...
local K = ns.Kit
local Backdrop, Button, ClampScale, EDGE, FlatButton = K.Backdrop, K.PanelButton, K.ClampScale, K.EDGE, K.Button
local LoadPoint, MakeLabel, Pct, Rescale, SavePoint = K.LoadPoint, K.MakeLabel, K.Pct, K.Rescale, K.SavePoint
local Tip = K.Tip
local db = function() return ns.db end

local box, bar, label, ticker, previewing
local cur              -- the cast going: { name, icon, dur, start, channel, lag, guid }
local sent, sentAt = {}, nil   -- castGUID -> when it was sent; the last one sent
local sentTo = {}              -- castGUID -> who it was cast at (its name, as the game sent it)
local COLORS = { cast = { 1, 0.7, 0 }, channel = { 0.35, 0.85, 0.35 }, fail = { 0.9, 0.15, 0.15 }, wand = { 0.68, 0.48, 1 },
    swing = { 0.5, 0.72, 1 } }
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
local Plain = ns.Plain   -- (a hidden value -> nil)
local CW = 0   -- the fill's full width (the bar's inside)
local Colorize   -- (below: its colours)
-- what runs, for its colour: a melee swing, a wand shot (both: wand – not a spell), a channel or a cast
local function Kind(c) return c and (c.swing and "swing" or c.wand and "wand" or c.channel and "channel") or "cast" end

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
    d.castPoint = { p, pt[2], pt[3] + dx, (pt[4] or 0) + dy, pt[5] }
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
    Colorize(Kind(cur))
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
    box:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    box:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        SavePoint(self, "castPoint")
    end)
    box:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, "castScale", delta)
        SavePoint(self, "castPoint")
        if label then label:Set(self, "|cffffd100Cast bar|r · drag to move · wheel: size · right-click: hide it (" .. Pct(self:GetScale()) .. ")") end
    end)
    box:SetScript("OnMouseDown", function(self) ns.MoveDown(self) end)
    box:SetScript("OnMouseUp", function(self, button)
        if not ns.IsMoving() then return end
        if button == "LeftButton" then if ns.MoveClicked(self) then ns.OpenCastSettings() end return end
        if button ~= "RightButton" then return end
        ns.ShowMenu(self, "Cast bar", {
            { "Centre on screen  |cff9d9282(same height)|r", function() ns.CenterOne(self) end },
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
-- A wand shot or a swing: its own colour in every style (the game's cast texture greyed and tinted; an effect in its
-- colour)
function Colorize(kind)
    local style = Style()
    local col = Color(kind)
    if kind == "swing" and ns.SwingQueued then   -- (Heroic Strike, Maul … waiting for it: that one's colour)
        local _, _, waiting = ns.SwingQueued()
        col = waiting or col
    end
    local wand = kind == "wand" or kind == "swing"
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
    bar.mode = Colorize(Kind(c))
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
    if cur and not cur.wand then return end   -- (a spell going: that one; a swing gives way)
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
    if not (cur and cur.wand) or cur.swing then return end
    if wandTimer then wandTimer:Cancel(); wandTimer = nil end
    Finish("stop")
end

-- Melee swings (Settings > Cast bar, off to begin with): while you attack, the bar fills to your next main-hand
-- swing, in its own colour – the swing timer's clock (the game's own time for each swing, PLAYER_SWING), the
-- swing timer's own bar off meanwhile. A spell you cast or a wand shot goes first; the next swing after it.
function ns.CastSwingOn() return On() and D().castSwing == true or false end
-- switched on: the swing timer's own bar off meanwhile and the cast bar on; off: that bar back as it was
function ns.SetCastSwing(v)
    local d = D()
    if v then
        if d.castSwing ~= true then d.swingTimerWas = d.swingTimer ~= false end
        d.castSwing, d.swingTimer = true, false
        d.castBar = true
    else
        d.castSwing = false
        if d.swingTimerWas then d.swingTimer = nil end
        d.swingTimerWas = nil
    end
    ns.RefreshCast()
    if ns.RefreshSwing then ns.RefreshSwing() end
end
local function SwingIcon()
    local ok, t = pcall(GetInventoryItemTexture, "player", 16)   -- (the weapon in your main hand)
    t = ok and Plain(t) or nil
    if t then return t end
    if C_Spell and C_Spell.GetSpellTexture then
        local ok2, t2 = pcall(C_Spell.GetSpellTexture, 6603)   -- (Attack)
        t2 = ok2 and Plain(t2) or nil
        if t2 then return t2 end
    end
    return "Interface\\Icons\\INV_Sword_04"
end
-- an attack waits for that swing (Heroic Strike, Maul …), or no longer: its name, icon and colour, the swing runs on
local function SwingFace()
    local name, icon
    if ns.SwingQueued then name, icon = ns.SwingQueued() end
    return name or "Swing", icon or SwingIcon()
end
function ns.CastSwingQueue()
    if not (cur and cur.swing and ns.CastSwingOn()) then return end
    cur.name, cur.icon = SwingFace()
    Run()
end
-- total: the swing's seconds; left: those still to go
function ns.CastSwingShot(total, left)
    if not ns.CastSwingOn() or not (type(total) == "number" and total > 0) then return end
    if cur and not cur.swing then return end   -- (a spell or a wand shot going: that one)
    Build()
    left = math.max(0, math.min(tonumber(left) or total, total))
    box.example = nil
    local name, icon = SwingFace()
    cur = { name = name, icon = icon, dur = total, start = GetTime() - (total - left), wand = true, swing = true }
    local c = cur
    Run()
    if wandTimer then wandTimer:Cancel() end
    wandTimer = C_Timer.NewTimer(left, function()
        wandTimer = nil
        if cur == c then ns.Safe("cast bar", Finish, "done") end
    end)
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
local function OnEvent(e, a1, a2)
    if e == "UNIT_SPELLCAST_SENT" then   -- (unit, target, castGUID, spellID)
        local g = Plain(a2)
        sentAt = GetTime()
        for k, t in pairs(sent) do   -- (one that never went off – stopped, moved – let go after a while)
            if sentAt - t > 30 then sent[k] = nil; sentTo[k] = nil end
        end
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
end
ns.CastSent = function() return sent end   -- (tests)
ev:SetScript("OnEvent", function(_, e, unit, a1, a2)
    if unit ~= "player" or not db() then return end
    ns.Safe("cast bar", OnEvent, e, a1, a2)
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
    if cur and cur.wand and not (cur.swing and ns.CastSwingOn() or not cur.swing and ns.CastWandOn()) then   -- (switched off: that one goes)
        cur = nil
        if ticker then ticker:Cancel(); ticker = nil end
        box:Hide()
    end
    Look()
    if cur then Run() elseif ns.IsMoving() or previewing then Example(true) end
end
function ns.CastPreview(on)
    previewing = on and true or false
    Example(on or ns.IsMoving())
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
    if not On() then ns.Print("The cast bar is off. Turn it on in Settings > Cast bar.") return end
    if ns.IsMoving() then ns.StopMove() end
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
                    elseif ns.CastSwingOn() then   -- (or two swings)
                        C_Timer.After(2.6, function() ns.CastSwingShot(2.6, 2.6) end)
                        C_Timer.After(5.3, function() ns.CastSwingShot(2.6, 2.6) end)
                    end
                end)
            end)
        end)
    end)
    ns.Print("The cast bar runs a test with a 2.5 s cast" .. (Opt("castLag") and " (the red end is 120 ms of latency)" or "")
        .. ", a 3 s channel and an interrupted cast" .. (ns.CastWandOn() and ", then two wand shots" or ns.CastSwingOn() and ", then two swings" or "")
        .. ". Use Unlock bars to move it.")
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
    sub:SetText("Your own casts and channels, with latency. While it's on, this page shows a preview")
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
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 108)
        local function get() return tonumber(db()[key]) or default end
        local st = ns.Stepper(page, function(d)
            db()[key] = math.floor(math.max(lo, math.min(hi, get() + d * step)) * 100 + 0.5) / 100
            changed()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() st.val:SetText(fmt(get())) end
        y = y - rowH
    end
    heading("SHOW")
    check("Cast bar", "Your own casts and channels on a bar of their own", "castBar", false)
    check("Hide the game's cast bar", "Only while WatchX's cast bar is on. Turn it off and the game's comes back", "castHideBlizz", true)
    check("Red when out of range", "The bar and its icon turn red when your target is out of the spell's range", "castRange", true)
    check("Wand shots", "Your wand shots (or Auto Shot) fill this bar in their own colour, in place of the wand timer's bar", "castWand", false)
        :SetScript("OnClick", function(self) ns.SetCastWand(self:GetChecked() and true or false); changed() end)
    check("Swings", "Your melee swings fill this bar in their own colour, in place of the swing timer's bar. A spell or wand shot goes first", "castSwing", false)
        :SetScript("OnClick", function(self) ns.SetCastSwing(self:GetChecked() and true or false); changed() end)
    heading("ON THE BAR")
    do   -- the icon: in the bar, beside it, or none
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Icon", "The spell's icon, inside the bar or beside it", 180)
        local b = FlatButton(page, "", 180, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        ns.PickButton(b, "Icon", { { "inside", "In the bar" }, { "beside", "Beside the bar" }, { "none", "None" } }, IconWhere,
            function(v) db().castIconWhere, db().castIconShow = v, nil; changed() end)
        refresh[#refresh + 1] = function() b.Paint() end
        y = y - rowH
    end
    check("Spell name", nil, "castName", true)
    check("Time", "Seconds left in the cast", "castTime", true)
    check("Total time too", "Adds the full cast time, like 1.2 / 2.5", "castTotal", true)
    check("Channel ticks", "Marks where each tick lands on channels like Blizzard, Drain Life and Mind Flay", "castTicks", true)
    check("Latency", "A red end on the bar. Start your next cast when the fill reaches it", "castLag", true)
    check("Latency in ms", "The milliseconds under the bar. Needs Latency on", "castLagText", false)
    heading("LOOK")
    do local fn, h = ns.BarFontRow(page, L + 4, CTRL, y); refresh[#refresh + 1] = fn; y = y - h end   -- (one font for all the bars)
    local function cycle(label, key, names, order, get, hint)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 180)
        local b = FlatButton(page, "", 180, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        local opts = {}
        for _, k in ipairs(order) do opts[#opts + 1] = { k, names[k] } end
        ns.PickButton(b, label, opts, get, function(v) db()[key] = v; changed() end)
        refresh[#refresh + 1] = function() b.Paint() end
        y = y - rowH
    end
    cycle("Frame", "castFrame", { gold = "Gold", thin = "Thin", none = "None" }, { "gold", "thin", "none" }, FrameStyle,
        "The edge round the bar")
    stepper("Background", "Set to 0% for no background", "castBg", 0.9, 0.1, 0, 1, function(v) return Pct(v) end)
    stepper("Opacity", "100% is solid, lower is see-through", "castAlpha", 1, 0.1, 0.1, 1, function(v) return Pct(v) end)
    cycle("Style", "castFX", STYLE_NAMES, STYLES, Style,
        "Blizzard looks like the game's own cast bar")
    -- the colours: a swatch each to click (the game's colour picker)
    local function swatch(label, key, x)
        local b = ns.Swatch(page, 26)
        b:SetPoint("TOPLEFT", page, "TOPLEFT", x + 92, y - 2)
        b:SetScript("OnClick", function()
            ns.PickColor(Color(key), function(r, g, bl)
                db().castColors = type(db().castColors) == "table" and db().castColors or {}
                db().castColors[key] = { r, g, bl }
                changed()
            end)
        end)
        b:SetScript("OnEnter", function(self) Tip(self, label, "Click to pick a colour") end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 8)
        lab:SetText(label)
        refresh[#refresh + 1] = function() local c = Color(key); b:Paint(c[1], c[2], c[3]) end
    end
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Colours",
            "Click one below to pick it. Blizzard and Ember styles use their own", 130)
        local normal = Button(page, "Normal colours", 130, 26, function() db().castColors = nil; changed() end)
        normal:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end
    swatch("Cast", "cast", L); swatch("Channel", "channel", L + 150); swatch("Interrupted", "fail", L + 300)
    swatch("Wand", "wand", L + 450); y = y - 38
    swatch("Swing", "swing", L); y = y - 38
    heading("SIZE")
    stepper("Width", "120 to 500", "castWidth", 240, 20, 120, 500, function(v) return tostring(math.floor(v)) end)
    stepper("Height", "12 to 40", "castHeight", 20, 2, 12, 40, function(v) return tostring(math.floor(v)) end)
    stepper("Size", "Or scroll on it while bars are unlocked", "castScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
    stepper("Icon size", "With the icon beside the bar, 0 to 64", "castIcon", 24, 2, 0, 64, function(v) return tostring(math.floor(v)) end)
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Test",
            "Plays a cast, a channel and an interrupted cast. Move it with Unlock bars at the top", 90)
        local test = Button(page, "Test", 90, 26, function() ns.CastDemo() end)
        test:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH - 6
    end
    page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.CastPreview(true) end)
    page:SetScript("OnHide", function() ns.CastPreview(false) end)
    page.contentH = -y + 40
    ns.AddTab("castbar", page, true)
end
