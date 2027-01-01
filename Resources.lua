-- WatchX – your health and mana (energy, rage) mid-screen, with the regen ticks: a spark runs across the mana or
-- energy bar to the next tick (every 2 s), and after you spend mana a second one counts down the 5-second rule.
-- While you eat or drink, how far it still takes you is lit after the fill (and "54% » 95%"), like the eating
-- timer's icon says. While you cast, the part of your mana the spell will take lights up on the bar (pulsing). Your shields on the
-- health bar if you like, like Blizzard's own: a striped field after your health as far as they'd soak up, a glow at
-- its end when they'd take more than you're missing – what doesn't fit there lies striped over the end of your health,
-- so a shield shows at full health too (Settings > Shield or Health & power: "Where"). Combo points under it (or on top) if
-- you like (rogues, druids). At low health the health bar's edge glows and pulses, amber then red (Low health's
-- levels). Off unless switched on: the setup guide, or Settings > Health & power. Unlock bars: drag it (it lines up with the others), the wheel sizes it.
--
-- No Lua per frame: the sparks are the game's own animations, restarted at each tick; the bars change on the game's
-- events. Health and power the game hides from addons go straight into the bars (the game draws them) and the % is
-- the game's; a tick is then told from spending by the time since your last cast.
local _, ns = ...

local R = {}
ns.Res = R
local TICK, FIVE = 2, 5                                  -- the regen tick, the 5-second rule
local POWER = { MANA = 0, RAGE = 1, ENERGY = 3 }         -- (the game's power types)
-- the game's own bars as they look on screen (measured off them, Dec 2026): health's green, mana's blue … at the bar's
-- bright end – it starts at 60 % of that on the left (the Game bar)
local PCOLOR = { [0] = { 0.21, 0.27, 0.83 }, [1] = { 0.78, 0.2, 0.15 }, [3] = { 0.82, 0.74, 0.16 } }
local HCOLOR = { 0.26, 0.69, 0.15 }
R.MAX_FIELDS = 5   -- (kinds of shield shown apart on the health bar: yours for all damage, then up to 4 wards)
local fr, label
local last = {}        -- the last power read, per type (when the game lets it be read)
local lastCast = -99   -- your last cast: a drop just after it is spending, not a tick
local casting          -- the spell you're casting now: { id, cost } (its cost lit on the bar)

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Opt(k, def)
    local d = db()
    local v = d and d[k]
    if v == nil then return def end
    return v
end
local function On() return Opt("resBar", false) == true end
local function Moving() return ns.IsMoving and ns.IsMoving() and true or false end
local function UsesCombo()
    local _, c = UnitClass("player")
    c = Plain(c)
    return c == "ROGUE" or c == "DRUID"
end
local function PowerType()
    local ok, pt = pcall(UnitPowerType, "player")
    pt = ok and tonumber(Plain(pt)) or 0
    return pt
end
local function Short(n)
    n = math.floor((tonumber(n) or 0) + 0.5)
    local s = tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (s:gsub("^,", ""))
end
-- unlocked, the settings page open, the test: every part shows (with sample values where there are none)
local function Sample()
    return Moving() or R.preview or (R.demoUntil or 0) > GetTime()
end
-- your shields: on their own bar (WatchX's shield bar), on the health bar here, or both
local function ShieldWhere()
    local v = Opt("shieldWhere", "bar")
    return (v == "health" or v == "both") and v or "bar"
end
-- on the health bar: on a thin strip of their own over it (to start), or in the bar after your health
local function StripOn() return Opt("shieldStrip", true) ~= false end
-- the game's total of your shields (a hidden one comes back as it is: only drawn)
local function Absorbs()
    if type(UnitGetTotalAbsorbs) ~= "function" then return nil end
    local ok, v = pcall(UnitGetTotalAbsorbs, "player")
    if not ok then return nil end
    return v
end
local function Width() return math.max(80, math.min(500, tonumber(Opt("resWidth", 200)) or 200)) end
local function Height() return math.max(6, math.min(40, tonumber(Opt("resHeight", 12)) or 12)) end

-- ---------------------------------------------------------------- the frame
local function Spark(sb, r, g, b, loop, dur)
    local t = sb:CreateTexture(nil, "OVERLAY", nil, 5)
    t:SetColorTexture(r, g, b, 0.95)
    t:SetWidth(2)
    t:SetPoint("TOP", sb, "TOPLEFT", 0, 2)
    t:SetPoint("BOTTOM", sb, "BOTTOMLEFT", 0, -2)
    t.ag = t:CreateAnimationGroup()
    t.mv = t.ag:CreateAnimation("Translation")
    t.mv:SetDuration(dur)
    if loop then t.ag:SetLooping("REPEAT") end
    t.ag:SetScript("OnFinished", function() t:Hide() end)
    t:Hide()
    return t
end
-- ---------------------------------------------------------------- its look: the same choices as WatchX's other bars
-- The frame (gold / thin / none), the background, the opacity, the effect (Glow: the bars' own colours – or a set:
-- Ember, Frost, Arcane, Fel, Holy – or Plain) and with Plain the bar itself (matte / shiny / flat); health's and
-- mana's colours your own if you like (energy and rage keep theirs).
local function FrameStyle() local f = Opt("resFrame", "gold") return (f == "thin" or f == "none") and f or "gold" end
local function BarLook() local v = Opt("resTexture", "game") return (v == "matte" or v == "flat" or v == "shiny") and v or "game" end
local function OwnColor(key, def)
    local c = db() and db()[key]
    if type(c) ~= "table" then return def end
    -- (asked at every health and power event: the same table while what was saved is the same – a new one when it
    -- changed, never the old one filled again: a caller may still hold it)
    local k = R.own[key]
    if k and k.src == c and k.def == def and k[1] == c[1] and k[2] == c[2] and k[3] == c[3] then return k.out end
    k = { c[1], c[2], c[3], src = c, def = def,
        out = { tonumber(c[1]) or def[1], tonumber(c[2]) or def[2], tonumber(c[3]) or def[3] } }
    R.own[key] = k
    return k.out
end
R.own, R.none = {}, {}
R.FrameStyle, R.BarLook, R.OwnColor = FrameStyle, BarLook, OwnColor
-- 2.50.0, once: Plain on Flat or Matte with the normal colours goes onto the Game bar – the game's look (your own
-- colours keep your bar)
function R.GameLookOnce(d)
    if type(d) ~= "table" or d.resGameOnce then return end
    d.resGameOnce = true
    if d.resFX == "plain" and (d.resTexture == "flat" or d.resTexture == "matte") and d.resHpColor == nil and d.resMpColor == nil then
        d.resTexture = nil
    end
end
-- a frame's edge: gold (a little outside it, like WatchX's others), thin, none
local function Edge(e, around, style)
    local K = ns.Kit
    e.wxStyle = style
    e:ClearAllPoints()
    if style == "gold" then
        e:SetPoint("TOPLEFT", around, "TOPLEFT", -4, 4); e:SetPoint("BOTTOMRIGHT", around, "BOTTOMRIGHT", 4, -4)
    else
        e:SetAllPoints(around)
    end
    if style == "none" then
        if e.SetBackdrop then e:SetBackdrop(nil) end
    elseif K.Backdrop(e, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = style == "gold" and 12 or 8 }) then
        e:SetBackdropBorderColor(K.EDGE[1], K.EDGE[2], K.EDGE[3], style == "gold" and 1 or 0.9)
    end
end
-- a box (a bar's, a combo point's): its background and its edge
local function Box(parent)
    local b = CreateFrame("Frame", nil, parent)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.edge = CreateFrame("Frame", nil, b)
    b.edge:SetFrameLevel((b:GetFrameLevel() or 1) + 3)
    return b
end
local function BoxLook(b, style)
    b.bg:SetColorTexture(0.06, 0.05, 0.04, math.max(0, math.min(1, tonumber(Opt("resBg", 0.85)) or 0.85)))
    Edge(b.edge, b, style)
end
-- The status bar only holds the value (a hidden one too: the game draws it); what you see is a texture of its own on
-- the bar's fill, like the cast bar's – a colour run on the status bar's own texture doesn't show on Forever.
local function Bar(parent)
    local holder = Box(parent or fr)
    local sb = CreateFrame("StatusBar", nil, holder)
    sb:SetMinMaxValues(0, 1)
    sb:SetValue(1)
    sb:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    sb:SetStatusBarColor(1, 1, 1, 0)                  -- (its own fill: there, sized by the value, not seen)
    local bfill = sb:GetStatusBarTexture()
    sb.fill = sb:CreateTexture(nil, "ARTWORK")
    sb.fill:SetPoint("TOPLEFT", bfill, "TOPLEFT", 0, 0)
    sb.fill:SetPoint("BOTTOMRIGHT", bfill, "BOTTOMRIGHT", 0, 0)
    sb.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    sb.fx = ns.FXParts and ns.FXParts(sb, sb.fill, false) or nil
    sb.shade = sb:CreateTexture(nil, "ARTWORK", nil, 1)   -- (Matte: a soft shade over the fill)
    sb.shade:SetAllPoints(sb.fill)
    sb.shade:SetColorTexture(1, 1, 1, 1)
    if not (CreateColor and sb.shade.SetGradient
            and pcall(sb.shade.SetGradient, sb.shade, "VERTICAL", CreateColor(0, 0, 0, 0.3), CreateColor(1, 1, 1, 0.12))) then
        sb.shade:SetColorTexture(0, 0, 0, 0.12)
    end
    sb.shade:Hide()
    sb.over = CreateFrame("Frame", nil, sb)   -- (the words over all of it – the absorb field too)
    sb.over:SetAllPoints(sb)
    sb.over:SetFrameLevel((sb:GetFrameLevel() or 1) + 5)
    sb.text = sb.over:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- (right: the %)
    sb.text:SetPoint("RIGHT", sb, "RIGHT", -4, 0)
    sb.left = sb.over:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- (left: 2,340 / 3,000)
    sb.left:SetPoint("LEFT", sb, "LEFT", 4, 0)
    holder.sb = sb
    return holder
end
-- a bar's colour: the effect's (Glow: its own colour, dark at its start, bright at its edge, a light along its top;
-- a set: the set's), or Plain: its colour as it is, on the bar you chose. Painted again only when something changed.
local function Paint(holder, c)
    local sb = holder.sb
    local fx = ns.FXStyle(Opt("resFX", "glow"))
    local look = BarLook()
    -- (its parts compared, no text joined per event; colorKey emptied elsewhere: painted again)
    if sb.colorKey ~= nil and sb.keyFx == fx and sb.keyLook == look and sb.key1 == c[1] and sb.key2 == c[2] and sb.key3 == c[3] then return end
    sb.keyFx, sb.keyLook, sb.key1, sb.key2, sb.key3 = fx, look, c[1], c[2], c[3]
    sb.colorKey = fx .. look .. c[1] .. "," .. c[2] .. "," .. c[3]
    local fill = sb.fill
    if fx == "plain" and look == "game" then   -- (the game's: smooth, darker at its start, its colour at the end)
        fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        fill:SetVertexColor(1, 1, 1, 1)
        if not ns.FXGradient(fill, { c[1] * 0.6, c[2] * 0.6, c[3] * 0.6 }, c) then fill:SetVertexColor(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8, 1) end
        sb.shade:Hide()
        if sb.fx then ns.FXPaint(sb.fx, false) end
    elseif fx == "plain" then
        fill:SetTexture(look == "shiny" and "Interface\\TargetingFrame\\UI-StatusBar" or "Interface\\Buttons\\WHITE8X8")
        fill:SetVertexColor(c[1], c[2], c[3], 1)
        sb.shade:SetShown(look == "matte")
        if sb.fx then ns.FXPaint(sb.fx, false) end
    else   -- (like the cast bar: one clean run of colour, dark at its start, bright at its edge, a light along its top)
        local base, hot, light = ns.FXColors(fx, c)
        fill:SetTexture("Interface\\Buttons\\WHITE8X8")
        fill:SetVertexColor(1, 1, 1, 1)
        if not ns.FXGradient(fill, base, hot) then fill:SetVertexColor(hot[1], hot[2], hot[3], 1) end
        sb.shade:Hide()
        if sb.fx then ns.FXPaint(sb.fx, true, base, hot, light, holder.h or Height()) end
    end
    if sb.cost then   -- (what your cast will cost hangs on the fill's end)
        local bfill = sb:GetStatusBarTexture()
        sb.cost:ClearAllPoints()
        sb.cost:SetPoint("TOPRIGHT", bfill, "TOPRIGHT", 0, 0)
        sb.cost:SetPoint("BOTTOMRIGHT", bfill, "BOTTOMRIGHT", 0, 0)
    end
end
R.Paint = Paint
local function BarTitle()
    return "|cffffd100Health & power|r · drag to move · wheel: size (" .. math.floor((fr:GetScale() or 1) * 100 + 0.5) .. "%)"
end
local function Build()
    local K = ns.Kit
    fr = CreateFrame("Frame", "WatchXResources", UIParent)
    fr:SetFrameStrata("MEDIUM")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:EnableMouse(false)
    fr:SetSize(Width(), 40)
    K.LoadPoint(fr, "resPoint", { "TOP", "CENTER", 0, -150 })
    fr.hp = Bar()
    fr.mp = Bar()
    -- Low health: the health bar's edge in amber, then red, with a soft light round it – pulsing (the game's own
    -- animation), like the Low health icon. Each level's alpha says if it shows: a hidden health's % goes through the
    -- Low health curves to it (the game works it out).
    local function Alarm(r, g, b, speed, deep)
        local a = CreateFrame("Frame", nil, fr.hp)
        a:SetAllPoints(fr.hp)
        a:SetFrameLevel((fr.hp:GetFrameLevel() or 1) + 8)
        a.color = { r, g, b }
        local body = CreateFrame("Frame", nil, a)
        body:SetAllPoints()
        a.slices = {}
        local C = { [-1] = { 0, 0.25 }, [0] = { 0.4, 0.6 }, [1] = { 0.75, 1 } }   -- (WatchX's glow, cut in nine: no middle)
        for _, at in ipairs({ { -1, -1 }, { 0, -1 }, { 1, -1 }, { -1, 0 }, { 1, 0 }, { -1, 1 }, { 0, 1 }, { 1, 1 } }) do
            local t = body:CreateTexture(nil, "BACKGROUND")
            t:SetTexture("Interface\\AddOns\\WatchX\\Media\\glow")
            t:SetTexCoord(C[at[1]][1], C[at[1]][2], C[at[2]][1], C[at[2]][2])
            if t.SetBlendMode then t:SetBlendMode("ADD") end
            t:SetVertexColor(r, g, b, 0.9)
            t.at = at
            a.slices[#a.slices + 1] = t
        end
        a.edge = CreateFrame("Frame", nil, body)
        a.edge:SetFrameLevel((body:GetFrameLevel() or 1) + 1)
        a.pulse = body:CreateAnimationGroup()
        a.pulse:SetLooping("BOUNCE")
        local p = a.pulse:CreateAnimation("Alpha")
        p:SetFromAlpha(1)
        p:SetToAlpha(deep and 0.2 or 0.35)
        p:SetDuration(speed)
        if p.SetSmoothing then p:SetSmoothing("IN_OUT") end
        a:Hide()
        return a
    end
    fr.hp.warn = Alarm(1, 0.6, 0.1, 1.3)
    fr.hp.danger = Alarm(1, 0.12, 0.1, 0.7, true)
    -- what the food or drink you're on will still give: a lighter field after the fill, cut at the bar's end (like
    -- Blizzard's heal coming in) – the eating timer's own numbers, a hidden maximum drawn by the game
    for _, h in ipairs({ fr.hp, fr.mp }) do
        local sb = h.sb
        local clip = CreateFrame("Frame", nil, sb)
        clip:SetAllPoints(sb)
        if clip.SetClipsChildren then clip:SetClipsChildren(true) end
        clip:SetFrameLevel((sb:GetFrameLevel() or 1) + 1)
        local inc = CreateFrame("StatusBar", nil, clip)
        local bfill = sb:GetStatusBarTexture()
        inc:SetPoint("TOPLEFT", bfill, "TOPRIGHT", 0, 0)
        inc:SetPoint("BOTTOMLEFT", bfill, "BOTTOMRIGHT", 0, 0)
        inc:SetWidth(100)
        inc:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        inc:SetMinMaxValues(0, 1)
        inc:SetValue(0)
        inc.ag = inc:CreateAnimationGroup()   -- (a soft pulse while you eat or drink: the game's animation)
        inc.ag:SetLooping("BOUNCE")
        local pa = inc.ag:CreateAnimation("Alpha")
        pa:SetFromAlpha(1)
        pa:SetToAlpha(0.45)
        pa:SetDuration(0.8)
        inc:Hide()
        sb.incoming = inc
        -- what you're eating or drinking: its icon beside the bar (left), the game counting its seconds down on it
        local box = Box(fr)
        box.icon = box:CreateTexture(nil, "ARTWORK")
        box.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        box.cd = CreateFrame("Cooldown", nil, box, "CooldownFrameTemplate")
        box.cd:SetAllPoints(box.icon)
        if box.cd.SetReverse then box.cd:SetReverse(true) end
        if box.cd.SetDrawEdge then box.cd:SetDrawEdge(false) end
        box:EnableMouse(true)
        box:SetScript("OnEnter", function(self)
            if ns.Kit and ns.Kit.Tip then
                ns.Kit.Tip(self, self.what == "mp" and "Drinking" or "Eating", "Lit after the bar: how far it still takes you.")
            end
        end)
        box:SetScript("OnLeave", GameTooltip_Hide)
        box:Hide()
        h.eat = box
    end
    do   -- your shields on the health bar, like Blizzard's: a striped field after your health, a glow at the end
        local sb = fr.hp.sb
        local clip = CreateFrame("Frame", nil, sb)   -- (what'd go past the bar's end is cut there)
        clip:SetAllPoints(sb)
        if clip.SetClipsChildren then clip:SetClipsChildren(true) end
        clip:SetFrameLevel((sb:GetFrameLevel() or 1) + 1)
        local bfill = sb:GetStatusBarTexture()
        local function Stripes(owner, on)   -- (WatchX's own white stripes, tiled: Media/stripes)
            local t = owner:CreateTexture(nil, "ARTWORK", nil, 2)
            t:SetTexture("Interface\\AddOns\\WatchX\\Media\\stripes", "REPEAT", "REPEAT")
            if t.SetHorizTile then t:SetHorizTile(true); t:SetVertTile(true) end
            t:SetAllPoints(on)
            t:SetVertexColor(0.75, 0.75, 0.82, 1)   -- (… with grey-white stripes over it)
            return t
        end
        local function Field(parent)   -- (one kind of shield: a hidden amount goes straight in, the game draws it)
            local b = CreateFrame("StatusBar", nil, parent)
            b:SetWidth(100)
            b:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
            b:SetStatusBarColor(0.58, 0.6, 0.875, 1)   -- (Blizzard's absorb field: solid lavender blue …)
            b:SetMinMaxValues(0, 1)
            b:SetValue(0)
            b.overlay = Stripes(b, b:GetStatusBarTexture())
            b:Hide()
            return b
        end
        -- One field per kind, each as long as what it soaks up, one after the other: your shields for all damage
        -- (an Ice Barrier, a Power Word: Shield) in lavender, then each ward and protection potion in its school's
        -- colour (fire red, frost blue, shadow purple …). After your health, cut at the bar's end.
        sb.absorbs = {}
        for i = 1, R.MAX_FIELDS do
            local b = Field(clip)
            local after = i == 1 and bfill or sb.absorbs[i - 1]:GetStatusBarTexture()
            b:SetPoint("TOPLEFT", after, "TOPRIGHT", 0, 0)
            b:SetPoint("BOTTOMLEFT", after, "BOTTOMRIGHT", 0, 0)
            sb.absorbs[i] = b
        end
        sb.absorb = sb.absorbs[1]
        -- Heals on their way to you (yours and others'): a turquoise field right after your health, as far as they'd take
        -- it; what doesn't fit (full health too) lies over the end of your health, like the shields' (healRev, below);
        -- your shields come after it (R.Heal)
        local heal = CreateFrame("StatusBar", nil, clip)
        heal:SetPoint("TOPLEFT", bfill, "TOPRIGHT", 0, 0)
        heal:SetPoint("BOTTOMLEFT", bfill, "BOTTOMRIGHT", 0, 0)
        heal:SetWidth(100)
        heal:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        heal:SetMinMaxValues(0, 1)
        heal:SetValue(0)
        heal:Hide()
        sb.heal = heal
        -- More than you're missing (full health too): the rest striped over the end of your health. Drawn without
        -- reading a number (they're hidden on Forever): fields filled from the bar's end back, in the same order, seen
        -- only where they lie over your health – exactly the part that doesn't fit in what you're missing (the first
        -- kinds fill what you're missing, the rest lie over your health from there back): one striped block, as long
        -- as the shields, each kind as long as it is.
        local hc = CreateFrame("Frame", nil, sb)
        hc:SetPoint("TOPLEFT", sb, "TOPLEFT", 0, 0)
        hc:SetPoint("BOTTOMRIGHT", bfill, "BOTTOMRIGHT", 0, 0)   -- (your health's fill)
        if hc.SetClipsChildren then hc:SetClipsChildren(true) end
        hc:SetFrameLevel((sb:GetFrameLevel() or 1) + 2)
        sb.absorbRevs = {}
        for i = 1, R.MAX_FIELDS do
            local b = Field(hc)
            if b.SetReverseFill then b:SetReverseFill(true) end
            if i == 1 then
                b:SetPoint("TOPRIGHT", sb, "TOPRIGHT", 0, 0)
                b:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", 0, 0)
            else
                local before = sb.absorbRevs[i - 1]:GetStatusBarTexture()
                b:SetPoint("TOPRIGHT", before, "TOPLEFT", 0, 0)
                b:SetPoint("BOTTOMRIGHT", before, "BOTTOMLEFT", 0, 0)
            end
            sb.absorbRevs[i] = b
        end
        sb.absorbRev = sb.absorbRevs[1]
        -- Or on a strip of their own over the bar (asked in game: in the bar they were hard to tell from a heal on its
        -- way): from its left, full when they're new and shorter as they're hit. Its dark back is a bar full from 1 point of
        -- shield on, none at 0 (a hidden amount too): no shield, no strip. It lies outside the bar: nothing moves.
        local st = CreateFrame("Frame", nil, fr.hp)
        st.back = CreateFrame("StatusBar", nil, st)
        st.back:SetAllPoints(st)
        st.back:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        st.back:SetMinMaxValues(0, 1)
        st.back:SetValue(0)
        st.clip = CreateFrame("Frame", nil, st)
        if st.clip.SetClipsChildren then st.clip:SetClipsChildren(true) end
        st.clip:SetFrameLevel((st.back:GetFrameLevel() or 1) + 1)
        st.fields = {}
        for i = 1, R.MAX_FIELDS do
            local b = Field(st.clip)
            if i == 1 then
                b:SetPoint("TOPLEFT", st.clip, "TOPLEFT", 0, 0)
                b:SetPoint("BOTTOMLEFT", st.clip, "BOTTOMLEFT", 0, 0)
            else
                local before = st.fields[i - 1]:GetStatusBarTexture()
                b:SetPoint("TOPLEFT", before, "TOPRIGHT", 0, 0)
                b:SetPoint("BOTTOMLEFT", before, "BOTTOMRIGHT", 0, 0)
            end
            st.fields[i] = b
        end
        st:Hide()
        sb.strip = st
        local hr = CreateFrame("StatusBar", nil, hc)
        if hr.SetReverseFill then hr:SetReverseFill(true) end
        hr:SetPoint("TOPRIGHT", sb, "TOPRIGHT", 0, 0)
        hr:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", 0, 0)
        hr:SetWidth(100)
        hr:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        hr:SetMinMaxValues(0, 1)
        hr:SetValue(0)
        hr:Hide()
        sb.healRev = hr
        -- and at full health a light at the bar's end, like Blizzard's (inside your health's fill: only when it's full).
        -- A bar of its own, 8 px, full from 1 point of shield on: no shield (a hidden 0 too) – no light, no number read.
        local glow = CreateFrame("StatusBar", nil, hc)
        glow:SetFrameLevel((hc:GetFrameLevel() or 1) + 2)
        glow:SetWidth(8)
        glow:SetPoint("TOPRIGHT", sb, "TOPRIGHT", 0, 0)
        glow:SetPoint("BOTTOMRIGHT", sb, "BOTTOMRIGHT", 0, 0)
        if glow.SetReverseFill then glow:SetReverseFill(true) end
        glow:SetStatusBarTexture("Interface\\AddOns\\WatchX\\Media\\glow_end")   -- (WatchX's own: a light up to its edge)
        glow:SetStatusBarColor(0.9, 0.93, 1, 0.95)
        local gt = glow:GetStatusBarTexture()
        if gt and gt.SetBlendMode then gt:SetBlendMode("ADD") end
        glow:SetMinMaxValues(0, 1)
        glow:SetValue(0)
        glow:Hide()
        sb.overAbsorb = glow
        -- "+938": right of the bar, outside it (the food's icon is on the left) – never over your health's numbers, on
        -- the game's world it's clear without a plate (placed in R.Look)
        sb.shieldText = sb.over:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        -- How long your shield still lasts: a thin line along the top of the bar, shrinking from the right to nothing
        -- as it runs out (red in its last 5 seconds) – the game's own animation, no Lua each frame. Seen only while
        -- the game says a shield holds: it lies in a frame as wide as the bar from 1 point of shield on, none at 0 (a
        -- hidden amount too – the game draws it, nothing read).
        local gate = CreateFrame("StatusBar", nil, sb)
        gate:SetAllPoints(sb)
        gate:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        gate:SetStatusBarColor(0, 0, 0, 0)
        gate:SetMinMaxValues(0, 1)
        gate:SetValue(0)
        local gc = CreateFrame("Frame", nil, sb)
        gc:SetPoint("TOPLEFT", sb, "TOPLEFT", 0, 0)
        gc:SetPoint("BOTTOMRIGHT", gate:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
        if gc.SetClipsChildren then gc:SetClipsChildren(true) end
        gc:SetFrameLevel((sb:GetFrameLevel() or 1) + 6)
        local tl = CreateFrame("Frame", nil, gc)
        tl:SetPoint("TOPLEFT", sb, "TOPLEFT", 0, 0)
        tl:SetHeight(3)
        tl:SetWidth(100)
        tl.shade = tl:CreateTexture(nil, "ARTWORK")   -- (a dark line under it: it reads on any colour)
        tl.shade:SetColorTexture(0, 0, 0, 0.7)
        tl.shade:SetPoint("TOPLEFT", tl, "TOPLEFT", 0, -2)
        tl.shade:SetPoint("BOTTOMRIGHT", tl, "BOTTOMRIGHT", 0, 0)
        tl.line = tl:CreateTexture(nil, "OVERLAY")
        tl.line:SetColorTexture(1, 1, 1, 1)
        tl.line:SetPoint("TOPLEFT", tl, "TOPLEFT", 0, 0)
        tl.line:SetPoint("TOPRIGHT", tl, "TOPRIGHT", 0, 0)
        tl.line:SetHeight(2)
        tl.ag = tl:CreateAnimationGroup()
        tl.shrink = tl.ag:CreateAnimation("Scale")
        if tl.shrink.SetOrigin then tl.shrink:SetOrigin("LEFT", 0, 0) end
        if tl.shrink.SetScaleFrom then tl.shrink:SetScaleFrom(1, 1); tl.shrink:SetScaleTo(0.001, 1)
        elseif tl.shrink.SetFromScale then tl.shrink:SetFromScale(1, 1); tl.shrink:SetToScale(0.001, 1) end
        tl.ag:SetScript("OnFinished", function() tl:Hide(); R.timeKey, R.timeEnds = nil, nil end)
        tl:Hide()
        sb.shieldTime, sb.shieldGate = tl, gate
    end
    do   -- what your cast will take: the end of the fill, as much as it costs, lit and pulsing
        local sb = fr.mp.sb
        local o = sb:CreateTexture(nil, "OVERLAY", nil, 3)
        o:SetColorTexture(1, 1, 1, 0.5)
        o:SetWidth(1)
        o.ag = o:CreateAnimationGroup()
        o.ag:SetLooping("BOUNCE")
        local a = o.ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1)
        a:SetToAlpha(0.35)
        a:SetDuration(0.6)
        o:Hide()
        sb.cost = o
    end
    fr.tick = Spark(fr.mp.sb, 1, 1, 1, true, TICK)            -- the next regen tick
    fr.five = Spark(fr.mp.sb, 0.55, 0.85, 1, false, FIVE)     -- the 5-second rule
    fr.five:SetWidth(3)
    fr.cp = CreateFrame("Frame", nil, fr)
    fr.cp.pips = {}
    for i = 1, 5 do
        local p = Box(fr.cp)
        p.fill = p:CreateTexture(nil, "ARTWORK")
        p.fill:SetColorTexture(1, 1, 1, 1)
        fr.cp.pips[i] = p
    end
    -- moving it (Unlock bars): drag, the wheel, a right-click menu (UI.lua), lined up with the others
    fr:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(fr) end
    fr:SetScript("OnDragStart", function(self) if Moving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "resPoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not Moving() then return end
        K.Rescale(self, "resScale", delta)
        K.SavePoint(self, "resPoint")
        if label then label:Set(self, BarTitle()) end
    end)
    fr:EnableMouseWheel(false)
    fr:Hide()
    R.Look()
end

-- the layout: health on top, your power under it (or flipped: resOrder "mp"), combo points under both (or over both:
-- resComboWhere "top") – each only if it's on – in the look
function R.ManaOnTop() return Opt("resOrder", "hp") == "mp" end
function R.ComboOnTop() return Opt("resComboWhere", "under") == "top" end
-- what your power bar is: Rage (warriors, a bear), Energy (rogues, a cat), Mana – for the order's names
function R.PowerWord() local pt = PowerType() return pt == 1 and "Rage" or pt == 3 and "Energy" or "Mana" end
function R.Look()
    if not fr then return end
    local W, H = Width(), Height()
    local style = FrameStyle()
    local inset = 2                                                     -- (a dark rim round the fill: the cast bar's, the shield's)
    local gap = style == "gold" and 9 or 3                              -- (a gold edge sits outside it: room between)
    local showHp, showMp = Opt("resHealth", true) ~= false, Opt("resPower", true) ~= false
    local showCp = Opt("resCombo", false) == true and (UsesCombo() or Sample())
    local y = 0
    local stripH = math.max(4, math.floor(H / 3 + 0.5)) + inset         -- (the shields' strip over the health bar)
    local stripOff = style == "gold" and 5 or 0
    local function place(holder, show)
        holder:SetShown(show)
        if not show then return end
        -- (a bar or combo points over the health bar: room for the strip between them, a shield up or not)
        if holder == fr.hp and y > 0 and StripOn() and ShieldWhere() ~= "bar" then y = y + stripH + stripOff end
        holder:ClearAllPoints()
        holder:SetPoint("TOPLEFT", fr, "TOPLEFT", 0, -y)
        holder:SetSize(W, H + 2 * inset)
        BoxLook(holder, style)
        local sb = holder.sb
        sb:ClearAllPoints()
        sb:SetPoint("TOPLEFT", holder, "TOPLEFT", inset, -inset)
        sb:SetPoint("BOTTOMRIGHT", holder, "BOTTOMRIGHT", -inset, inset)
        y = y + H + 2 * inset + gap
    end
    local ch = math.max(6, math.floor(H * 0.6 + 0.5)) + 2 * inset
    local function placeCp()
        fr.cp:SetShown(showCp)
        if showCp then
            fr.cp:ClearAllPoints()
            fr.cp:SetPoint("TOPLEFT", fr, "TOPLEFT", 0, -y)
            fr.cp:SetSize(W, ch)
            local pgap = style == "gold" and 9 or 3
            local pw = (W - 4 * pgap) / 5
            for i, p in ipairs(fr.cp.pips) do
                p:ClearAllPoints()
                p:SetPoint("TOPLEFT", fr.cp, "TOPLEFT", (i - 1) * (pw + pgap), 0)
                p:SetSize(pw, ch)
                BoxLook(p, style)
                p.fill:ClearAllPoints()
                p.fill:SetPoint("TOPLEFT", p, "TOPLEFT", inset, -inset)
                p.fill:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -inset, inset)
            end
            y = y + ch + gap
        end
    end
    local cpTop = R.ComboOnTop()
    if cpTop then placeCp() end
    if R.ManaOnTop() then place(fr.mp, showMp); place(fr.hp, showHp) else place(fr.hp, showHp); place(fr.mp, showMp) end
    if not cpTop then placeCp() end
    fr:SetSize(W, math.max(10, y - gap))
    fr:SetScale(ns.Kit.ClampScale(Opt("resScale", 1)))
    fr:SetAlpha(R.Alpha())
    local font = H >= 20 and "GameFontHighlight" or "GameFontHighlightSmall"   -- (the cast bar's)
    -- the cast bar's font, with a thin black outline: on a bright fill and on the stripes a shadow alone was hard to read
    local function Words(fs) ns.BarFont(fs, font, true) end   -- (WatchX's bar font – Settings: Font)
    for _, h in ipairs({ fr.hp, fr.mp }) do
        Words(h.sb.text)
        Words(h.sb.left)
        h.sb.colorKey = nil   -- (painted again in the new look)
    end
    Words(fr.hp.sb.shieldText)
    fr.hp.sb.shieldText:ClearAllPoints()   -- (outside the bar's right end, clear of its edge – like the food's icon left)
    fr.hp.sb.shieldText:SetPoint("LEFT", fr.hp, "RIGHT", style == "gold" and 9 or 5, 0)
    for i = 1, R.MAX_FIELDS do   -- (as wide as the bar's inside: a field's value against your maximum)
        fr.hp.sb.absorbs[i]:SetWidth(math.max(1, W - 2 * inset))
        fr.hp.sb.absorbRevs[i]:SetWidth(math.max(1, W - 2 * inset))
    end
    do
        local st = fr.hp.sb.strip
        st:ClearAllPoints()
        st:SetPoint("BOTTOMLEFT", fr.hp, "TOPLEFT", 0, stripOff)
        st:SetPoint("BOTTOMRIGHT", fr.hp, "TOPRIGHT", 0, stripOff)
        st:SetHeight(stripH)
        st.back:SetStatusBarColor(0.06, 0.05, 0.04, math.max(0, math.min(1, tonumber(Opt("resBg", 0.85)) or 0.85)))
        st.clip:ClearAllPoints()
        st.clip:SetPoint("TOPLEFT", st, "TOPLEFT", inset, -inset)
        st.clip:SetPoint("BOTTOMRIGHT", st, "BOTTOMRIGHT", -inset, 0)
        for _, b in ipairs(st.fields) do b:SetWidth(math.max(1, W - 2 * inset)) end
    end
    fr.hp.sb.incoming:SetWidth(math.max(1, W - 2 * inset))
    fr.hp.sb.heal:SetWidth(math.max(1, W - 2 * inset))
    fr.hp.sb.healRev:SetWidth(math.max(1, W - 2 * inset))
    fr.mp.sb.incoming:SetWidth(math.max(1, W - 2 * inset))
    for _, h in ipairs({ fr.hp, fr.mp }) do   -- (the food's / drink's icon: as tall as the bar, left of it, clear of its edge)
        local b, side = h.eat, H + 2 * inset
        b:ClearAllPoints()
        b:SetPoint("RIGHT", h, "LEFT", -(style == "gold" and 11 or 5), 0)
        b:SetSize(side, side)
        BoxLook(b, style)
        b.icon:ClearAllPoints()
        b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -inset)
        b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)
        b.countSize = math.max(8, math.min(14, math.floor(side * 0.5 + 0.5)))
        R.CountLook(b)
    end
    -- the glow round the health bar at low health: round its box, outside its frame
    local out = style == "gold" and 12 or 9
    for _, a in ipairs({ fr.hp.warn, fr.hp.danger }) do
        for _, t in ipairs(a.slices) do
            t:ClearAllPoints()
            local L, T = t.at[1], t.at[2]   -- (-1 left / top, 0 along, 1 right / bottom)
            t:SetPoint("TOPLEFT", fr.hp, L < 0 and "TOPLEFT" or L > 0 and "TOPRIGHT" or "TOPLEFT",
                L < 0 and -out or 0, T < 0 and out or (T > 0 and -(H + 2 * inset) or 0))
            t:SetPoint("BOTTOMRIGHT", fr.hp, L > 0 and "TOPRIGHT" or L < 0 and "TOPLEFT" or "TOPRIGHT",
                L > 0 and out or 0, T < 0 and 0 or (T > 0 and -(H + 2 * inset) - out or -(H + 2 * inset)))
        end
        Edge(a.edge, fr.hp, style == "none" and "thin" or style)
        if a.edge.SetBackdropBorderColor then a.edge:SetBackdropBorderColor(a.color[1], a.color[2], a.color[3], 1) end
    end
    fr.tick.mv:SetOffset(W - 2 * inset - 2, 0)   -- (the sparks' run: the bar's inside)
    fr.five.mv:SetOffset(W - 2 * inset - 2, 0)
    Paint(fr.hp, OwnColor("resHpColor", HCOLOR))
end

-- ---------------------------------------------------------------- what it shows
-- the numbers on a bar: "Both" (the values on the left – 2,340 / 3,000 – and the % on the right), the % or the
-- values alone (on the right), or none. Hidden from addons: as the game shows them (hidden numbers it can draw).
local function TextMode()
    local v = Opt("resText", "both")
    return (v == "pct" or v == "value" or v == "none") and v or "both"
end
local function Values(fs, cur, max)
    local c, m = tonumber(Plain(cur)), tonumber(Plain(max))
    if c and m then fs:SetText(Short(c) .. " / " .. Short(m)) return end
    if not (cur ~= nil and max ~= nil and pcall(fs.SetFormattedText, fs, "%d / %d", cur, max)) then fs:SetText("") end
end
local function Percent(fs, cur, max, what, pt)
    local c, m = tonumber(Plain(cur)), tonumber(Plain(max))
    if c and m and m > 0 then fs:SetText(math.floor(c / m * 100 + 0.5) .. "%") return end
    local scale = CurveConstants and CurveConstants.ScaleTo100
    local ok, v = false, nil   -- (asked and written under pcall each, with no function made for it)
    if scale then
        if what == "hp" then ok, v = pcall(UnitHealthPercent, "player", false, scale)
        else ok, v = pcall(UnitPowerPercent, "player", pt, false, scale) end
        ok = ok and pcall(fs.SetFormattedText, fs, "%d%%", v)
    end
    if not ok then fs:SetText("") end
end
local function Text(sb, cur, max, what, pt)
    local mode = TextMode()
    if mode == "both" then
        Values(sb.left, cur, max)
        Percent(sb.text, cur, max, what, pt)
        -- eating or drinking: where it ends ("54% » 95%", the numbers readable)
        local c, m, g = tonumber(Plain(cur)), tonumber(Plain(max)), sb.gain
        if c and m and m > 0 and g and g > 0 then
            sb.text:SetText(math.floor(c / m * 100 + 0.5) .. "% |cffcccccc»|r " .. math.floor(math.min(m, c + g) / m * 100 + 0.5) .. "%")
        end
    elseif mode == "value" then
        sb.left:SetText("")
        Values(sb.text, cur, max)
    elseif mode == "pct" then
        sb.left:SetText("")
        Percent(sb.text, cur, max, what, pt)
    else
        sb.left:SetText("")
        sb.text:SetText("")
    end
end
local function Fill(sb, cur, max)   -- (hidden values go straight in: the game draws them)
    if cur == nil or max == nil then return end
    pcall(sb.SetMinMaxValues, sb, 0, max)
    pcall(sb.SetValue, sb, cur)
end
-- in a fight now (R.fight: from the game's fight events – it can say so before the lockdown does)
local function Fighting()
    if R.fight ~= nil then return R.fight end
    return InCombatLockdown() or Plain(UnitAffectingCombat("player")) == true
end
-- out of a fight and full: nothing to watch (unless it's always on)
local function Busy()
    if Fighting() then return true end
    if casting and Opt("resCost", true) ~= false then return true end   -- (casting: its cost on the bar)
    if ShieldWhere() ~= "bar" and Opt("resHealth", true) ~= false then   -- (a shield up: it's on the health bar)
        local a = Absorbs()
        local pa = tonumber(Plain(a))
        if pa and pa > 0 then return true end
        if a ~= nil and not pa then   -- (hidden: your buffs say – none a shield, nothing to show)
            local k = R.ShieldKinds()
            if not (k and k.none) then return true end
        end
    end
    if Opt("resHeal", true) ~= false and Opt("resHealth", true) ~= false and type(UnitGetIncomingHeals) == "function" then
        local ok, v = pcall(UnitGetIncomingHeals, "player")   -- (a heal on its way: shown at full health too)
        local pv = ok and tonumber(Plain(v))
        if pv and pv > 0 then return true end
    end
    local h, hm = tonumber(Plain(UnitHealth("player"))), tonumber(Plain(UnitHealthMax("player")))
    if not (h and hm) or h < hm then return true end
    local pt = PowerType()
    local p, pm = tonumber(Plain(UnitPower("player", pt))), tonumber(Plain(UnitPowerMax("player", pt)))
    if not (p and pm) then return true end
    if pt == 1 then if p > 0 then return true end
    elseif p < pm then return true end
    if Opt("resCombo", false) == true and UsesCombo() and ns.ComboTargetCP and (tonumber(ns.ComboTargetCP()) or 0) > 0 then return true end
    return false
end
function R.Shown()
    if not On() then return false end
    if Sample() then return true end
    if ns.lowHpDemo and Opt("resLowHp", true) ~= false then return true end   -- (/wx hp: the glow too)
    local when = Opt("resShow", "fight")
    if when == "always" or when == "fade" then return true end
    if when == "combat" then return Fighting() end   -- (only in a fight: gone out of one, full or not)
    return Busy()
end
-- how see-through it is: the Opacity – and "Faded out of a fight": out of one, Faded's share of that
function R.Alpha()
    local a = math.max(0.1, math.min(1, tonumber(Opt("resAlpha", 1)) or 1))
    if Opt("resShow", "fight") == "fade" and not Sample() and not Fighting() then
        a = a * math.max(0.1, math.min(0.9, tonumber(Opt("resFade", 0.3)) or 0.3))
    end
    return a
end
-- to that, softly (the game's own fade: nothing of ours runs per frame)
local function FadeTo(a)
    local now = fr:GetAlpha() or 1
    if math.abs(now - a) < 0.01 then return end
    local f = a < now and UIFrameFadeOut or UIFrameFadeIn
    if not (f and pcall(f, fr, 0.4, now, a)) then fr:SetAlpha(a) end
end
function R.Update()
    if not On() then
        if fr then fr:Hide() end
        return
    end
    if not fr then Build() end
    if not R.Shown() then   -- (hidden: nothing left running or lit on it)
        fr:Hide()
        R.ShowCost(nil)
        R.Fields(nil); fr.hp.sb.overAbsorb:Hide()
        R.timeKey = nil; fr.hp.sb.shieldTime.ag:Stop(); fr.hp.sb.shieldTime:Hide()
        for n = 1, 2 do   -- (health, then power: no list made for the two)
            local h = n == 1 and fr.hp or fr.mp
            h.sb.incoming.ag:Stop(); h.sb.incoming:Hide(); h.eat:Hide()
        end
        R.LowHP()
        return
    end
    if fr.cp:IsShown() ~= (Opt("resCombo", false) == true and (UsesCombo() or Sample())) then R.Look() end
    local was = fr:IsShown()
    fr:Show()
    if was then FadeTo(R.Alpha()) else fr:SetAlpha(R.Alpha()) end
    local sample = Sample()
    -- health
    local gain = (Opt("resEat", true) ~= false) and R.Gain() or R.none
    if fr.hp:IsShown() then
        local hc = OwnColor("resHpColor", HCOLOR)
        local hcur, hmax = UnitHealth("player"), UnitHealthMax("player")
        Paint(fr.hp, hc)
        R.Incoming(fr.hp, gain.hp, hmax, hc, gain.hpIcon, gain.hpStart, gain.hpDur, "hp")
        Fill(fr.hp.sb, hcur, hmax)
        Text(fr.hp.sb, hcur, hmax, "hp")
        R.Heal(sample)
        R.Absorb(sample)
    end
    R.LowHP()
    -- your power: mana, energy or rage, in its colour
    if fr.mp:IsShown() then
        local pt = PowerType()
        local mc = pt == 0 and OwnColor("resMpColor", PCOLOR[0]) or PCOLOR[pt] or PCOLOR[0]
        local pcur, pmax = UnitPower("player", pt), UnitPowerMax("player", pt)
        Paint(fr.mp, mc)
        R.Incoming(fr.mp, pt == 0 and gain.mp or nil, pmax, mc, gain.mpIcon, gain.mpStart, gain.mpDur, "mp")
        Fill(fr.mp.sb, pcur, pmax)
        Text(fr.mp.sb, pcur, pmax, "mp", pt)
        if pt ~= 0 and pt ~= 3 then fr.tick.ag:Stop(); fr.tick:Hide() end   -- (no ticks for rage)
        do   -- full: no tick to wait for (the spark comes back with the next one)
            local p, m = tonumber(Plain(UnitPower("player", pt))), tonumber(Plain(UnitPowerMax("player", pt)))
            if p and m and p >= m and fr.tick:IsShown() and not ((R.demoUntil or 0) > GetTime()) then   -- (only the test shows it)
                fr.tick.ag:Stop(); fr.tick:Hide()
            end
        end
        if pt ~= 0 then fr.five.ag:Stop(); fr.five:Hide() end
        -- what your cast will take (unlocked, the page open, the test: a sample, 15 %)
        if Opt("resCost", true) == false then R.ShowCost(nil)
        elseif casting then R.ShowCost(casting.cost)
        elseif sample then
            local m = tonumber(Plain(UnitPowerMax("player", pt)))
            R.ShowCost(m and m * 0.15 or nil)
        else R.ShowCost(nil) end
    else
        R.ShowCost(nil)
    end
    -- combo points on your target
    if fr.cp:IsShown() then
        local n = sample and not (ns.ComboTargetCP and (tonumber(ns.ComboTargetCP()) or 0) > 0) and 3
            or (ns.ComboTargetCP and tonumber(ns.ComboTargetCP()) or 0)
        for i, p in ipairs(fr.cp.pips) do
            local c = ns.ComboColor and ns.ComboColor(i) or { 1, 0.8, 0.1 }
            if i <= n then p.fill:SetVertexColor(c[1], c[2], c[3], 1) else p.fill:SetVertexColor(c[1] * 0.25, c[2] * 0.25, c[3] * 0.25, 0.5) end
        end
    end
end
function ns.RefreshResources()
    R.timeDirty = true
    R.Look()
    ns.Safe("health & power", R.Update)
    R.DmLook()
    ns.Safe("mana in forms", R.DruidMana)
    R.LowTicker(InCombatLockdown())   -- (switched on or off in a fight)
end
-- (the shield module: is the health bar here, to take your shields?)
function ns.ResHealthOn() return On() and Opt("resHealth", true) ~= false end

-- the heals on their way to you, after your health, what doesn't fit over its end (a hidden amount goes straight in:
-- the game draws it, nothing at 0); your shields' first field starts where they end – with none coming, at your
-- health's end (and over it, at the bar's end)
R.HEAL_COLOR = { 0.15, 0.9, 0.85 }   -- (turquoise: apart from health's green, the shields' lavender and the wards')
function R.Heal(sample)
    local sb = fr and fr.hp.sb
    if not sb then return end
    local heal, rev, hmax, a = sb.heal, sb.healRev, UnitHealthMax("player"), nil
    if Opt("resHeal", true) ~= false then
        if type(UnitGetIncomingHeals) == "function" then
            local ok, v = pcall(UnitGetIncomingHeals, "player")
            if ok then a = v end
        end
        local pa = tonumber(Plain(a))
        if sample and (a == nil or (pa and pa <= 0)) then   -- (to see it: 15 % of your health)
            local m = tonumber(Plain(hmax))
            a = m and m * 0.15 or nil
        elseif pa and pa <= 0 then
            a = nil
        end
    end
    local on = a ~= nil
    if on then
        local c = R.HEAL_COLOR
        for n = 1, 2 do   -- (the heal's field, then its other way round: no list made for the two)
            local b = n == 1 and heal or rev
            b:SetStatusBarColor(c[1], c[2], c[3], 0.9)
            on = pcall(b.SetMinMaxValues, b, 0, hmax) and pcall(b.SetValue, b, a) and on
        end
    end
    heal:SetShown(on)
    rev:SetShown(on)
    if sb.healOn ~= on then
        sb.healOn = on
        local after = (on and heal or sb):GetStatusBarTexture()
        local f = sb.absorbs[1]
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", after, "TOPRIGHT", 0, 0)
        f:SetPoint("BOTTOMLEFT", after, "BOTTOMRIGHT", 0, 0)
        local r, edge = sb.absorbRevs[1], on and "LEFT" or "RIGHT"
        local before = on and rev:GetStatusBarTexture() or sb
        r:ClearAllPoints()
        r:SetPoint("TOPRIGHT", before, "TOP" .. edge, 0, 0)
        r:SetPoint("BOTTOMRIGHT", before, "BOTTOM" .. edge, 0, 0)
    end
end

-- your shields on the health bar, like Blizzard's: the field after your health as far as they'd soak up (the game
-- draws a hidden amount), a glow at the bar's end when they'd take more than you're missing, "+453" right of the bar
-- Your shields apart, from the shield module (their names, amounts and kinds – out of a fight): the ones for all
-- damage, and the wards for one kind only (a Fire Ward, a protection potion) in its colour. Read at most once a second,
-- and again when the game's total changes. nil: not known (a fight hides your buffs) – then only the total.
local LAVENDER = { 0.58, 0.6, 0.875 }
-- each ward's field on the bar: its school's colour, strong enough to tell apart on the green and the dark
local WARD = { Fire = { 0.95, 0.25, 0.15 }, Frost = { 0.25, 0.6, 1 }, Shadow = { 0.6, 0.3, 0.95 }, Nature = { 0.55, 0.95, 0.15 },
    Arcane = { 0.95, 0.5, 1 }, Holy = { 1, 0.85, 0.35 }, Physical = { 0.7, 0.72, 0.78 } }
R.WARD = WARD
-- the fields: { amount, colour } in order (nil: none), against your maximum – after your health and, what doesn't fit,
-- over its end from the bar's end back (both drawn by the game: a hidden amount too); or on the strip over the bar,
-- against what they held when new (cap): a new shield fills it, and it gets shorter as it's hit
function R.Fields(list, hmax, cap)
    local sb = fr and fr.hp.sb
    if not sb then return end
    local strip = StripOn()
    local st = sb.strip
    if strip and list and list[1] then
        pcall(st.back.SetValue, st.back, list[1][1])
        st:Show()
    else
        st:Hide()
    end
    for i = 1, R.MAX_FIELDS do
        local f, r, g = sb.absorbs[i], sb.absorbRevs[i], list and list[i]
        if strip then f:Hide(); r:Hide(); f, r = st.fields[i], nil else st.fields[i]:Hide() end
        if g then
            local c = g[2]
            local lav = c == LAVENDER
            for n = 1, 2 do   -- (the field, then its other way round – none on the strip: no list made for the two)
                local b
                if n == 1 then b = f else b = r end
                if b then
                    b:SetStatusBarColor(c[1], c[2], c[3], 1)
                    if lav then b.overlay:SetVertexColor(0.75, 0.75, 0.82, 1)   -- (stripes: a lighter shade of it)
                    else b.overlay:SetVertexColor(c[1] + (1 - c[1]) * 0.45, c[2] + (1 - c[2]) * 0.45, c[3] + (1 - c[3]) * 0.45, 1) end
                    if not (strip and cap ~= nil and pcall(b.SetMinMaxValues, b, 0, cap)) then pcall(b.SetMinMaxValues, b, 0, hmax) end
                    pcall(b.SetValue, b, g[1])
                    b:Show()
                end
            end
        else
            f:Hide()
            if r then r:Hide() end
        end
    end
end
local function Hex(c) return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5), math.floor(c[3] * 255 + 0.5)) end
function R.ShieldKinds()
    local now = GetTime()
    if R.kindsAt and now - R.kindsAt < 1 then return R.kinds end
    R.kindsAt, R.kinds = now, nil
    if not ns.ShieldRead then return nil end
    local ok, list, _, _, readable = pcall(ns.ShieldRead)
    if not ok or type(list) ~= "table" then return nil end
    if #list == 0 then   -- (your buffs read, none a shield: none – out of a fight; else not known)
        if readable == true and not InCombatLockdown() then R.kinds = { main = 0, hasMain = false, wards = {}, none = true } end
        return R.kinds
    end
    local k = { main = 0, hasMain = false, wards = {}, top = 0, mainTop = 0 }   -- (top: what they held when new, all together)
    for _, s in ipairs(list) do
        local amt = tonumber(Plain(s.amount))
        local new = tonumber(Plain(s.top)) or amt or 0
        k.top = k.top + new
        if not s.school then k.mainTop = k.mainTop + new end
        if s.school then
            k.wards[#k.wards + 1] = { amount = amt, school = s.school, color = type(s.color) == "table" and s.color or { 1, 0.82, 0 } }
        else
            k.hasMain = true
            if amt then k.main = k.main + amt end
        end
    end
    R.kinds = k
    return k
end
-- the line for how long your shield lasts: started (or kept) as the shield module says when it runs out
R.TIME_COLOR, R.TIME_SOON = { 0.88, 0.9, 1 }, { 1, 0.3, 0.2 }
-- your shields looked at again (each look reads your auras) only when something about them changed – the game's
-- amount, your auras, a fight begun or ended, a setting, a cast seen late – else at most once a second: not on each
-- health, mana or energy tick
function R.ShieldTimeDirty() R.timeDirty = true end
-- (Shield.lua: a shield's cast seen – late, a moment after its amount came – its time looked at now)
function ns.ShieldTimeChanged()
    R.timeDirty = true
    if fr and fr.hp and fr.hp:IsShown() and fr:IsShown() then ns.Safe("health & power", R.ShieldTime, Sample()) end
end
function R.ShieldTime(sample)
    local sb = fr and fr.hp.sb
    local tl = sb and sb.shieldTime
    if not tl then return end
    local amount = Absorbs()
    -- (seen only while the game says a shield holds; to see it, as if one did)
    pcall(sb.shieldGate.SetValue, sb.shieldGate, sample and 1 or (amount or 0))
    local now = GetTime()
    if not sample and R.timeKey ~= "sample" and not R.timeDirty and R.timeAt and now >= R.timeAt and now - R.timeAt < 1 then return end
    R.timeDirty, R.timeAt = nil, now
    local on = Opt("shieldTimeLine", true) ~= false
    local ends, dur
    if sample and on then
        if R.timeKey == "sample" and tl.ag:IsPlaying() then return end   -- (already running down: left to run)
        ends, dur = now + 18, 30   -- (to see it: most of a Power Word: Shield left)
    elseif on and ns.ShieldEnds then
        local pa = tonumber(Plain(amount))
        if not (amount == nil or (pa and pa <= 0)) then   -- (none held: nothing to read)
            local ok, e, d = pcall(ns.ShieldEnds)
            if ok then ends, dur = tonumber(e), tonumber(d) end
        end
    end
    local left = ends and dur and dur > 0 and ends - now
    if not left or left <= 0 then
        R.timeKey, R.timeEnds = nil, nil
        if tl:IsShown() then tl.ag:Stop(); tl:Hide() end
        return
    end
    -- (the same shield, its end told a little differently from one look to the next: left running down)
    if not sample and R.timeKey == "live" and R.timeDur == dur and R.timeEnds and math.abs(ends - R.timeEnds) < 0.5
        and tl.ag:IsPlaying() then return end
    -- (one up that you weren't seen casting – at a /reload, or another's on you: what it holds now counts as full)
    if not sample and (R.capS == nil or not R.timeEnds or ends > R.timeEnds + 1) and now - (R.capAt or -99) > 2 then
        R.capS, R.capAt = amount, now
    end
    local key = sample and "sample" or "live"
    R.timeKey, R.timeEnds, R.timeDur = key, ends, dur
    R.timeN = (R.timeN or 0) + 1
    local n = R.timeN
    local w = sb:GetWidth() or 0
    tl:SetWidth(math.max(1, (w > 0 and w or 100) * math.min(1, left / dur)))
    local c = left <= 5 and R.TIME_SOON or R.TIME_COLOR
    tl.line:SetVertexColor(c[1], c[2], c[3], 1)
    tl.ag:Stop()
    tl.shrink:SetDuration(left)
    tl:Show()
    tl.ag:Play()
    if left > 5 and C_Timer and C_Timer.After then   -- (its last 5 seconds: red)
        C_Timer.After(left - 5, function()
            if R.timeN == n and R.timeKey then tl.line:SetVertexColor(R.TIME_SOON[1], R.TIME_SOON[2], R.TIME_SOON[3], 1) end
        end)
    end
end
-- What your shields held when new: the shield module's count when your buffs can be read, else the most the total has
-- been since they came. Both hidden (on Forever out of a fight too, seen in game): the hidden total itself, as it was
-- when you cast the shield (R.ShieldCast) or it was first seen up – never read, only handed to the bar, which the game
-- draws. nil: not known
function R.ShieldCap(pa, k, sample)
    if sample and pa then return pa end
    if k and (k.top or 0) > 0 then   -- (your buffs read: right even when the game hides the total)
        R.cap = math.max(k.top, pa or 0)
        if k.hasMain and k.mainTop > 0 and db().shieldFull ~= k.mainTop then db().shieldFull = k.mainTop end
    elseif pa then
        R.cap = math.max(R.cap or 0, pa)
    elseif k and k.none then
        R.cap = nil
    end
    if pa == nil and R.capS ~= nil then return R.capS end
    return R.cap or tonumber(db().shieldFull)
end
-- your own cast of a shield (its spell, or – hidden – the cast's GUID, which has it): the total now is a full one. It
-- may come a moment before its amount does: the next change of the amount is taken too
function R.ShieldCast(guid, id)
    id = Plain(id)
    if type(id) ~= "number" then
        local g = Plain(guid)
        id = type(g) == "string" and tonumber(g:match("^Cast%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")) or nil
    end
    if not (id and ns.IsShieldAura) then return end
    local ok, name = pcall(C_Spell and C_Spell.GetSpellName or GetSpellInfo, id)
    if not ns.IsShieldAura(id, ok and Plain(name) or nil) then return end
    R.capS, R.capAt, R.capNext = Absorbs(), GetTime(), true
    R.kindsAt = nil
    return true
end
function R.ShieldAmount()
    if R.capNext and GetTime() - (R.capAt or -99) <= 0.5 then R.capS = Absorbs() end
    R.capNext = nil
end
-- the fields R.Absorb hands to R.Fields (which keeps none of them): the same tables each time, one for each place
local FIELDS, FIELD = {}, {}
local function Field(i, amount, colour)
    local t = FIELD[i]
    if not t then t = {}; FIELD[i] = t end
    t[1], t[2] = amount, colour
    return t
end
function R.Absorb(sample)
    local sb = fr and fr.hp.sb
    if not sb then return end
    R.ShieldTime(sample)
    local a = ShieldWhere() ~= "bar" and Absorbs() or nil
    local hmax = UnitHealthMax("player")
    local pa = tonumber(Plain(a))
    if sample and ShieldWhere() ~= "bar" and not (pa and pa > 0) then   -- (to see it: a fifth of your health)
        local m = tonumber(Plain(hmax))
        a = m and math.floor(m * 0.2) or nil
        pa = a
    end
    if a == nil or (pa and pa <= 0) then
        R.cap = nil
        R.Fields(nil); sb.overAbsorb:Hide(); sb.shieldText:SetText("")
        return
    end
    -- what kinds, how much each (the shield module's, out of a fight): your shields for all damage first, then each
    -- ward in its colour – the game's total, when it can be read, shared out among them; not known: one field
    local k = not sample and R.ShieldKinds() or nil
    local fields = FIELDS
    for i = #fields, 1, -1 do fields[i] = nil end
    if k then
        if k.hasMain and k.main > 0 then fields[1] = Field(1, k.main, LAVENDER) end
        for _, w in ipairs(k.wards) do
            if w.amount and w.amount > 0 then
                local n = #fields + 1
                fields[n] = Field(n, w.amount, WARD[w.school] or w.color or LAVENDER)
            end
        end
        local sum = 0
        for _, f in ipairs(fields) do sum = sum + f[1] end
        if pa and sum > 0 and math.abs(pa - sum) > 0.5 then
            if pa > sum and k.hasMain and fields[1][2] == LAVENDER then fields[1][1] = fields[1][1] + (pa - sum)   -- (one WatchX can't count)
            else for _, f in ipairs(fields) do f[1] = f[1] * pa / sum end end
        end
        while #fields > R.MAX_FIELDS do   -- (more kinds than fields: the last ones together)
            fields[#fields - 1][1] = fields[#fields - 1][1] + fields[#fields][1]
            fields[#fields] = nil
        end
    elseif sample then   -- (to see it: your shield and a Fire Ward)
        fields[1], fields[2] = Field(1, a * 0.7, LAVENDER), Field(2, a * 0.3, WARD.Fire)
    end
    if #fields == 0 then fields[1] = Field(1, a, LAVENDER) end   -- (the game's total – maybe hidden: one field)
    R.Fields(fields, hmax, R.ShieldCap(pa, k, sample))
    local glow = sb.overAbsorb   -- (seen only when your health's fill reaches the bar's end, and only with a shield)
    pcall(glow.SetValue, glow, a)
    glow:SetShown(not StripOn())
    -- the amount, right of the bar: one number, "+938" – all your shields together (the game's total when it can be
    -- read, else WatchX's own count of them), in WatchX's gold; only wards up (a Fire Ward …): in the ward's colour
    if Opt("shieldAmount", true) == false then sb.shieldText:SetText("") return end
    local sum, color = 0, "|cffffd100"
    if k then
        sum = k.main
        for _, w in ipairs(k.wards) do sum = sum + (w.amount or 0) end
        if not k.hasMain and k.wards[1] then color = Hex(WARD[k.wards[1].school] or k.wards[1].color) end
    end
    if pa and pa > 0 then sb.shieldText:SetText(color .. "+" .. Short(pa) .. "|r")
    elseif sum > 0 then sb.shieldText:SetText(color .. "+" .. Short(sum) .. "|r")
    elseif k and k.none then sb.shieldText:SetText("")   -- (none up: no "+0")
    elseif not R.HiddenPlus(sb.shieldText, a) then sb.shieldText:SetText("") end
end
-- A hidden total: written by the game, nothing when it's 0 (its string helpers, tried once on plain numbers first –
-- without them, "+%d" as before)
function R.HiddenPlus(fs, a)
    local S = C_StringUtil
    if R.wrapOK == nil then
        R.wrapOK = false
        if S and S.TruncateWhenZero and S.WrapString then
            local ok, z, n, w = pcall(function() return S.TruncateWhenZero(0), S.TruncateWhenZero(453), S.WrapString("453", "<", ">") end)
            R.wrapOK = ok and z == "" and n == "453" and w == "<453>"
        end
    end
    if R.wrapOK then
        if pcall(function() fs:SetText(S.WrapString(S.TruncateWhenZero(a), "|cffffd100+", "|r")) end) then return true end
    end
    return pcall(fs.SetFormattedText, fs, "|cffffd100+%d|r", a)
end

-- ---------------------------------------------------------------- what the food and drink will still give
-- (read at most twice a second: the eating timer's buff list)
local NONE = {}
function R.Gain()
    if InCombatLockdown() or not ns.EatingGain then return NONE end   -- (a fight stops eating and drinking: nothing to read)
    local now = GetTime()
    if R.gainAt and now - R.gainAt < 0.5 then return R.gain end
    R.gainAt = now
    local ok, g = pcall(ns.EatingGain)
    R.gain = ok and type(g) == "table" and g or NONE
    return R.gain
end
-- lit after the fill: as far as it still takes you (the bar's end cuts the rest), pulsing softly; the drink's / the
-- food's icon beside the bar with its seconds (the game counts them down) – so it's plain you're eating or drinking
-- with the eating timer's icons switched off
function R.Incoming(holder, gain, max, c, icon, start, dur, what)
    local inc, box = holder.sb.incoming, holder.eat
    holder.sb.gain = gain
    if not (gain and gain > 0) or Opt("resEat", true) == false then
        if inc:IsShown() then inc.ag:Stop(); inc:Hide() end
        box:Hide()
        return
    end
    inc:SetStatusBarColor(c[1] + (1 - c[1]) * 0.45, c[2] + (1 - c[2]) * 0.45, c[3] + (1 - c[3]) * 0.45, 0.7)
    pcall(inc.SetMinMaxValues, inc, 0, max)
    pcall(inc.SetValue, inc, gain)
    inc:Show()
    if not inc.ag:IsPlaying() then inc.ag:Play() end
    box.what = what
    box.icon:SetTexture(icon or (what == "mp" and "Interface\\Icons\\INV_Drink_18" or "Interface\\Icons\\INV_Misc_Fork&Knife"))
    if start and dur and box.started ~= start then
        box.started = start
        pcall(box.cd.SetCooldown, box.cd, start, dur)
        R.CountLook(box)
    end
    box:Show()
end
-- the seconds on the food's / drink's icon: small, in its lower right corner – the icon stays plain to see
function R.CountLook(box)
    local size = box.countSize or 9
    local fs = box.cd.GetCountdownFontString and select(2, pcall(box.cd.GetCountdownFontString, box.cd))
    if type(fs) ~= "table" or not fs.SetFont then return end
    local file = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
    if fs.GetFont then file = fs:GetFont() or file end
    if CreateFont and box.cd.SetCountdownFont then   -- (its font for good: the game sets it again on each start)
        R.countFont = R.countFont or CreateFont("WatchXEatCount")
        pcall(R.countFont.SetFont, R.countFont, file, size, "OUTLINE")
        pcall(box.cd.SetCountdownFont, box.cd, "WatchXEatCount")
    end
    pcall(fs.SetFont, fs, file, size, "OUTLINE")
    fs:ClearAllPoints()
    fs:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 1, -1)
    if fs.SetJustifyH then fs:SetJustifyH("RIGHT") end
end

-- ---------------------------------------------------------------- low health: the bar's edge glows and pulses
-- Amber under Low health's first level, red and quicker under its second (Low health: 20% / 10% to
-- start). Your health hidden (a fight): the game puts your % through Low health's curves to how visible each is.
local function LowSet(layer, on, alpha)   -- (R.LowHP's own, out here: it runs 5 times a second in a fight)
    if on then
        layer:SetAlpha(alpha or 1)   -- (a hidden number goes straight in: the game sets it)
        layer:Show()
        if not layer.pulse:IsPlaying() then layer.pulse:Play() end
    elseif layer:IsShown() or layer.pulse:IsPlaying() then
        layer.pulse:Stop()
        layer:Hide()
    end
end
function R.LowHP()
    local hp = fr and fr.hp
    if not hp then return end
    local set = LowSet
    local test = ns.lowHpDemo
    if not test and (R.demoUntil or 0) > GetTime() then test = (R.demoUntil - GetTime() > 5) and "warn" or "danger" end
    if test and Opt("resLowHp", true) ~= false then set(hp.warn, test == "warn"); set(hp.danger, test == "danger") return end
    if Opt("resLowHp", true) == false or not (fr:IsShown() and hp:IsShown()) or Plain(UnitIsDeadOrGhost("player")) == true then
        set(hp.warn, false); set(hp.danger, false)
        return
    end
    local warn, danger = 0.2, 0.1
    if ns.LowHPLevels then warn, danger = ns.LowHPLevels() end
    local cur, max = tonumber(Plain(UnitHealth("player"))), tonumber(Plain(UnitHealthMax("player")))
    if cur and max and max > 0 then
        local p = cur / max
        set(hp.danger, p <= danger)
        set(hp.warn, p > danger and p <= warn)
        return
    end
    local c = UnitHealthPercent and ns.LowHPCurves and ns.LowHPCurves()
    local ok, a1, a2 = false, nil, nil   -- (each asked under pcall, with no function made for it)
    if type(c) == "table" then
        ok, a1 = pcall(UnitHealthPercent, "player", false, c[1])
        if ok then ok, a2 = pcall(UnitHealthPercent, "player", false, c[2]) end
    end
    if not ok then set(hp.warn, false); set(hp.danger, false) return end
    set(hp.warn, true, a1)
    set(hp.danger, true, a2)
end
-- in a fight: looked at 5 times a second too (the game's word of your health doesn't always come then, like Low
-- health found) – a timer, only the glow, nothing every frame
function R.LowTicker(on)
    on = on and On() and Opt("resLowHp", true) ~= false
    if on and not R.lowTicker and C_Timer and C_Timer.NewTicker then
        R.lowTicker = C_Timer.NewTicker(0.2, function() ns.Safe("health & power", R.LowHP) end)
    elseif not on and R.lowTicker then
        R.lowTicker:Cancel(); R.lowTicker = nil
    end
end

-- ---------------------------------------------------------------- what your cast will cost
-- the spell's cost in your power (the game's numbers: Frostbolt 276 mana …); a cost in % of your maximum counted out
function R.CostOf(spellID, pt)
    local get = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost
    if not (get and spellID) then return nil end
    local ok, costs = pcall(get, spellID)
    if not ok or type(costs) ~= "table" then return nil end
    for _, c in ipairs(costs) do
        if type(c) == "table" and tonumber(Plain(c.type)) == pt then
            local n = tonumber(Plain(c.cost)) or 0
            if n <= 0 then
                local pct, m = tonumber(Plain(c.costPercent)) or 0, tonumber(Plain(UnitPowerMax("player", pt)))
                if pct > 0 and m then n = m * pct / 100 end
            end
            return n > 0 and n or nil
        end
    end
    return nil
end
-- lit on the bar: from where your power is now, back as far as the cost (nil: none)
function R.ShowCost(cost)
    local o = fr and fr.mp.sb.cost
    if not o then return end
    local pt = PowerType()
    local m = tonumber(Plain(UnitPowerMax("player", pt)))
    if not (cost and m and m > 0 and fr.mp:IsShown()) then
        if o:IsShown() then o.ag:Stop(); o:Hide() end
        return
    end
    local W = tonumber(fr.mp.sb:GetWidth()) or 0
    local w = W * math.min(1, cost / m)
    local cur = tonumber(Plain(UnitPower("player", pt)))
    if cur then w = math.min(w, W * math.max(0, cur) / m) end   -- (not more than there is)
    o:SetWidth(math.max(1, w))
    o:Show()
    if not o.ag:IsPlaying() then o.ag:Play() end
end
local function CastStart(spellID)
    local id = tonumber(Plain(spellID))
    if not id and UnitCastingInfo then
        local ok, _, _, _, _, _, _, _, _, sid = pcall(UnitCastingInfo, "player")
        if ok then id = tonumber(Plain(sid)) end
    end
    local cost = id and R.CostOf(id, PowerType())
    casting = cost and { id = id, cost = cost } or nil
end

-- ---------------------------------------------------------------- the ticks
-- a regen tick: the spark starts over from the bar's start (it runs on by itself, a tick every 2 s, till the next)
function R.Tick(test)
    if not (fr and fr:IsShown() and fr.mp:IsShown()) or Opt("resTicks", true) == false then return end
    fr.tick:Show()
    fr.tick.ag:Stop()
    fr.tick.ag:Play()
    local at = GetTime()
    R.lastTick = at
    -- no tick within a little more than one: none are coming (full – the game may hide the number that says so)
    if not test and C_Timer then
        C_Timer.After(TICK + 0.4, function()
            if R.lastTick == at and fr and (R.demoUntil or 0) <= GetTime() then fr.tick.ag:Stop(); fr.tick:Hide() end
        end)
    end
end
-- mana spent: 5 seconds before your spirit regen comes back
function R.FiveSec()
    if not (fr and fr:IsShown() and fr.mp:IsShown()) or Opt("resFSR", true) == false then return end
    fr.five:Show()
    fr.five.ag:Stop()
    fr.five.ag:Play()
    R.lastFive = GetTime()
end
-- your power changed: up is a tick (mana, energy), down is spending (mana: the 5-second rule)
function R.Power(token)
    local pt = POWER[token or ""]
    if not pt or pt ~= PowerType() then return end
    local now = GetTime()
    local v = tonumber(Plain(UnitPower("player", pt)))
    local was = last[pt]
    last[pt] = v
    local up, down
    if v and was then
        up, down = v > was, v < was
    elseif v == nil then   -- hidden: told by the time since your last cast
        if now - lastCast < 0.35 then down = true else up = true end
    end
    if up and (pt == 0 or pt == 3) then
        local m = tonumber(Plain(UnitPowerMax("player", pt)))
        if v and m and v >= m then fr.tick.ag:Stop(); fr.tick:Hide() else R.Tick() end   -- (full: no more ticks to see)
    end
    if down and pt == 0 then R.FiveSec() end
    -- (spent from full: the spark waits for the next real tick – when it comes isn't known before)
end

-- ---------------------------------------------------------------- events
local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_ABSORB_AMOUNT_CHANGED", "UNIT_HEAL_PREDICTION", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
    "UNIT_AURA", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED" }
local CAST_END = { UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_INTERRUPTED = true }
local EVENTS = { "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "UPDATE_SHAPESHIFT_FORM",
    "PLAYER_TARGET_CHANGED" }
function R.OnEvent(e, unit, token, spellID)
    if e == "PLAYER_REGEN_DISABLED" then R.fight = true; R.LowTicker(true)
    elseif e == "PLAYER_REGEN_ENABLED" then R.fight = false; R.LowTicker(false)
    elseif e == "PLAYER_ENTERING_WORLD" then R.fight = nil end
    if R.DmOn() and (e == "UNIT_POWER_UPDATE" or e == "UNIT_MAXPOWER" or e == "UNIT_DISPLAYPOWER" or e == "UPDATE_SHAPESHIFT_FORM"
            or e == "PLAYER_ENTERING_WORLD") then
        R.DruidMana()
    end
    if not On() then return end
    if e == "UNIT_HEAL_PREDICTION" then R.Update() return end   -- (a heal on its way, or not any more: shown for it too)
    if e == "UNIT_SPELLCAST_START" then
        CastStart(spellID)
        if casting then casting.guid = Plain(token) end   -- (token: the cast's GUID here)
        R.Update()
        return
    end
    if CAST_END[e] then
        -- (another cast that failed – the same key pressed again mid-cast: the one going on keeps its cost lit)
        local g = e ~= "UNIT_SPELLCAST_STOP" and casting and casting.guid and Plain(token)
        if g and g ~= casting.guid then return end
        casting = nil; R.ShowCost(nil); R.Update() return   -- (gone at once: no pulse left behind)
    end
    if e == "UNIT_SPELLCAST_SUCCEEDED" then
        lastCast = GetTime()
        local shield = R.ShieldCast(token, spellID)   -- (token: the cast's GUID here)
        if casting then casting = nil; R.ShowCost(nil); R.Update() elseif shield then R.Update() end
        return
    end
    if e == "UNIT_POWER_UPDATE" and token == "COMBO_POINTS" then R.Update() return end
    if e == "UNIT_ABSORB_AMOUNT_CHANGED" then R.ShieldAmount() end
    if e == "UNIT_ABSORB_AMOUNT_CHANGED" then R.kindsAt = nil end   -- (your shields apart: read again)
    if e == "UNIT_ABSORB_AMOUNT_CHANGED" or e == "UNIT_AURA" or e == "PLAYER_ENTERING_WORLD" or e == "PLAYER_REGEN_DISABLED"
        or e == "PLAYER_REGEN_ENABLED" then R.timeDirty = true end   -- (its time left: looked at again)
    if e == "UNIT_AURA" then   -- (you sat down to eat or drink: shown at once – in a fight buffs change all the time: not then)
        if InCombatLockdown() then return end
        R.gainAt = nil
    end
    R.Update()
    if e == "UNIT_POWER_UPDATE" then R.Power(token) end
    if e == "UNIT_DISPLAYPOWER" or e == "UPDATE_SHAPESHIFT_FORM" then
        for k in pairs(last) do last[k] = nil end
        if fr then fr.tick.ag:Stop(); fr.tick:Hide(); fr.five.ag:Stop(); fr.five:Hide() end
    end
end
function ns.InitResources()
    if R.ev then return end
    R.ev = CreateFrame("Frame")
    for _, e in ipairs(UNIT_EVENTS) do
        if not pcall(R.ev.RegisterUnitEvent, R.ev, e, "player") then pcall(R.ev.RegisterEvent, R.ev, e) end
    end
    for _, e in ipairs(EVENTS) do pcall(R.ev.RegisterEvent, R.ev, e) end
    R.ev:SetScript("OnEvent", function(_, e, unit, a2, a3)
        if unit and type(unit) == "string" and e:find("^UNIT_") then
            if unit ~= "player" then return end
            if not On() and not R.DmOn() then return end   -- (the bar and the druid's mana both off: nothing of these is read)
        end
        ns.Safe("health & power", R.OnEvent, e, unit, a2, a3)
    end)
    ns.Safe("health & power", R.Update)
end

-- ---------------------------------------------------------------- a druid's mana in a form
-- Bear, cat, travel, aquatic: the power bar shows rage or energy, your mana goes on underneath – a small bar of its
-- own, in the Health & power bar's look (its frame, background, effect, mana colour, font), so you know what's left
-- for a heal when you shift out. Only while a form hides your mana (and unlocked, the page open, the test). Its own
-- place (Unlock bars: drag it, it lines up with the others; the wheel sizes it); on unless you switch it off.
local dm, dmLabel
local function Druid()
    if R.isDruid == nil then
        local _, c = UnitClass("player")
        c = Plain(c)
        if c then R.isDruid = c == "DRUID" end
    end
    return R.isDruid == true
end
R.Druid = Druid
local function DmOn() return Opt("druidMana", true) ~= false and Druid() end
R.DmOn = DmOn   -- (the events above: defined before it)
local function DmTitle()
    return "|cffffd100Mana in forms|r · drag to move · wheel: size (" .. math.floor((dm:GetScale() or 1) * 100 + 0.5) .. "%)"
end
local function DmBuild()
    local K = ns.Kit
    dm = CreateFrame("Frame", "WatchXDruidMana", UIParent)
    dm:SetFrameStrata("MEDIUM")
    dm:SetClampedToScreen(true)
    dm:SetMovable(true)
    dm:EnableMouse(false)
    K.LoadPoint(dm, "dmPoint", { "TOP", "CENTER", 0, -205 })
    dm.bar = Bar(dm)
    dm.bar.sb.left:SetText("")
    dm:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(dm) end
    dm:SetScript("OnDragStart", function(self) if Moving() then self.dragging = true; self:StartMoving() end end)
    dm:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        K.SavePoint(self, "dmPoint")
    end)
    dm:SetScript("OnMouseWheel", function(self, delta)
        if not Moving() then return end
        K.Rescale(self, "dmScale", delta)
        K.SavePoint(self, "dmPoint")
        if dmLabel then dmLabel:Set(self, DmTitle()) end
    end)
    dm:EnableMouseWheel(false)
    dm:Hide()
end
-- its look: the Health & power bar's, a little lower (75% of its bar height)
function R.DmLook()
    if not dm then return end
    local W, H = Width(), math.max(6, math.floor(Height() * 0.75 + 0.5))
    local inset = 2
    local h = dm.bar
    h.h = H
    h:ClearAllPoints()
    h:SetPoint("TOPLEFT", dm, "TOPLEFT", 0, 0)
    h:SetSize(W, H + 2 * inset)
    BoxLook(h, FrameStyle())
    h.sb:ClearAllPoints()
    h.sb:SetPoint("TOPLEFT", h, "TOPLEFT", inset, -inset)
    h.sb:SetPoint("BOTTOMRIGHT", h, "BOTTOMRIGHT", -inset, inset)
    dm:SetSize(W, H + 2 * inset)
    dm:SetScale(ns.Kit.ClampScale(Opt("dmScale", 1)))
    dm:SetAlpha(math.max(0.1, math.min(1, tonumber(Opt("resAlpha", 1)) or 1)))
    local font = H >= 20 and "GameFontHighlight" or "GameFontHighlightSmall"
    ns.BarFont(h.sb.text, font, true)
    ns.BarFont(h.sb.left, font, true)
    h.sb.colorKey = nil
end
function R.DmShown()
    if not DmOn() then return false end
    if Moving() or R.preview or (R.demoUntil or 0) > GetTime() then return true end
    return PowerType() ~= 0 and (tonumber(Plain(UnitPowerMax("player", 0))) or 1) > 0
end
function R.DruidMana()
    if not DmOn() then
        if dm then dm:Hide() end
        return
    end
    if not R.DmShown() then
        if dm then dm:Hide() end
        return
    end
    if not dm then DmBuild(); R.DmLook() end
    dm:Show()
    local sb = dm.bar.sb
    Paint(dm.bar, OwnColor("resMpColor", PCOLOR[0]))
    local cur, max = UnitPower("player", 0), UnitPowerMax("player", 0)
    Fill(sb, cur, max)
    Text(sb, cur, max, "mp", 0)
    if TextMode() == "pct" then sb.left:SetText("Mana") end   -- (the % alone: say what it is)
end
ns.DruidMana = R.DruidMana
function R.DmMove(on)
    if on then
        if not DmOn() then return end
        if not dm then DmBuild() end
        R.DmLook()
        R.DruidMana()
        dm:EnableMouse(true)
        dm:EnableMouseWheel(true)
        if ns.Kit and ns.Kit.MakeLabel then
            dmLabel = dmLabel or ns.Kit.MakeLabel("WatchXDruidManaLabel")
            dmLabel:Set(dm, DmTitle())
        end
    elseif dm then
        if dm.dragging then dm.dragging = nil; dm:StopMovingOrSizing() end
        dm:EnableMouse(false)
        dm:EnableMouseWheel(false)
        if dmLabel then dmLabel:Hide() end
        R.DruidMana()
    end
end
R.DmFrame = function() return dm end

-- Unlock bars: shown (if it's on) with every part, to move and size it
function ns.ResMove(on)
    R.DmMove(on)
    if on then
        if not On() then return end
        if not fr then Build() end
        R.Look()
        R.Update()
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        if ns.Kit and ns.Kit.MakeLabel then
            label = label or ns.Kit.MakeLabel("WatchXResourcesLabel")
            label:Set(fr, BarTitle())
        end
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        R.Look()
        R.Update()
    end
end

-- /wx res: 10 seconds of it, ticking (to see it and where it is)
function R.Demo()
    if not On() then
        if DmOn() then   -- (a druid with only the mana-in-forms bar: that, for 10 seconds)
            R.demoUntil = GetTime() + 10
            R.DruidMana()
            ns.Print("Mana in forms, the mana bar you get in bear or cat form, runs a 10 second test. Use Unlock bars to move it.")
            if C_Timer then C_Timer.After(10.1, function() ns.Safe("mana in forms", R.DruidMana) end) end
            return
        end
        ns.Print("The Health & power bar is off. Turn it on in Settings > Health & power or in the setup guide (/wx setup).")
        return
    end
    R.demoUntil = GetTime() + 10
    R.Look()
    R.Update()
    R.Tick(true)
    if PowerType() == 0 then R.FiveSec() end
    if C_Timer then C_Timer.After(5.05, function() ns.Safe("health & power", R.LowHP) end) end   -- (low health: amber, then red)
    ns.Print("The Health & power bar runs a test for 10 seconds."
        .. (Opt("resTicks", true) ~= false and " A white spark runs to the next regen tick." or "")
        .. (PowerType() == 0 and Opt("resFSR", true) ~= false and " A blue spark counts the 5-second rule." or "")
        .. (Opt("resLowHp", true) ~= false and " The edge glows as it does at low health, amber and then red." or ""))
    if C_Timer then C_Timer.After(10.1, function() R.Look(); ns.Safe("health & power", R.Update); ns.Safe("mana in forms", R.DruidMana) end) end
    R.DruidMana()
end
ns.ResDemo = R.Demo

-- ---------------------------------------------------------------- its settings page
function ns.BuildResourceSettings()
    local K = ns.Kit
    local page = CreateFrame("Frame", "WatchXResourceOptions", UIParent)
    page:Hide()
    local L, CTRL = 20, 220
    local title = page:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", page, "TOPLEFT", 16, -16)
    title:SetText("Health & power")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("Your health and your mana, rage or energy. While it's on, this page shows a preview")
    local y, refresh = -50, {}
    local function changed()
        ns.RefreshResources()
        if ns.UpdateShield then ns.UpdateShield() end   -- (your shields: on their own bar or here)
        for _, fn in ipairs(refresh) do fn() end
    end
    local function heading(text)
        y = y - 8
        local h = ns.SectionHead(page, L, y, text)
        y = y - 22
    end
    local function check(lab, hint, key, default)
        local cb, _, rowH = ns.SwitchRow(page, L - 4, y + 2, lab, hint)
        cb:SetScript("OnClick", function(self) db()[key] = self:GetChecked() and true or false; changed() end)
        refresh[#refresh + 1] = function() local v = db()[key]; if v == nil then v = default end; cb:SetChecked(v == true) end
        y = y - rowH
    end
    local function stepper(lab, hint, key, default, step, lo, hi, fmt)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, lab, hint, 108)
        local function get() return tonumber(db()[key]) or default end
        local st = ns.Stepper(page, function(d)
            db()[key] = math.floor(math.max(lo, math.min(hi, get() + d * step)) * 100 + 0.5) / 100
            changed()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() st.val:SetText(fmt and fmt(get()) or tostring(get())) end
        y = y - rowH
    end
    local function cycle(lab, hint, key, default, order, names)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, lab, hint, 180)
        local b = K.Button(page, "", 180, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        local function get() local v = db()[key]; return names[v or ""] and v or default end
        local opts = {}
        for _, v in ipairs(order) do opts[#opts + 1] = { v, names[v] } end
        ns.PickButton(b, lab, opts, get, function(v) db()[key] = v; changed() end)
        refresh[#refresh + 1] = function() b.Paint() end
        y = y - rowH
    end
    -- a button to another page: its name and what's there on the left, the button on the right
    local function goRow(lab, hint, key, button)
        local _, rowH = ns.GoRow(page, L + 4, CTRL, y, lab, key, button, hint)
        y = y - (rowH or 27)
    end

    local function pct(v) return math.floor(v * 100 + 0.5) .. "%" end
    heading("SHOW")
    check("Health & power bar", "Two bars mid-screen, one for health and one for your power", "resBar", false)
    check("Health", "Your health, in green", "resHealth", true)
    check("Mana / energy / rage", "Your power in its own colour. A druid's changes with the form", "resPower", true)
    if select(2, UnitClass("player")) == "DRUID" then   -- (the others: no forms)
        check("Mana in forms", "A small mana bar while you're in bear or cat form, even with the main bar off", "druidMana", true)
    end
    cycle("Order", "Which bar sits on top", "resOrder", "hp", { "hp", "mp" },
        setmetatable({ hp = "Health on top" }, { __index = function(_, k) if k == "mp" then return R.PowerWord() .. " on top" end end }))
    cycle("When", "Faded keeps them on screen, faint out of a fight", "resShow", "fight",
        { "fight", "combat", "fade", "always" },
        { fight = "In a fight or not full", combat = "Only in a fight", fade = "Faded out of a fight", always = "Always" })
    stepper("Faded to", "How faint they get with When set to Faded", "resFade", 0.3, 0.1, 0.1, 0.9, pct)
    heading("ON THE BARS")
    cycle("Numbers on it", "Values like 2,340 / 3,000, a percent, or both", "resText", "both",
        { "both", "pct", "value", "none" }, { both = "Values and percent", pct = "Percent", value = "Values", none = "None" })
    check("Glow at low health", "The health bar's edge pulses amber under 20% health and red under 10%", "resLowHp", true)
    check("Heals on their way", "A turquoise field shows the heals being cast on you. At full health it lies over the end of the bar", "resHeal", true)
    check("Regen ticks", "A white spark runs to the next mana or energy tick, every 2 seconds", "resTicks", true)
    check("The 5-second rule", "After you spend mana, a blue spark counts the 5 seconds until spirit regen starts again", "resFSR", true)
    check("What your cast will cost", "While you cast, the part of your mana the spell will use lights up", "resCost", true)
    check("While you eat or drink", "Lights up how far your food or drink will fill the bar", "resEat", true)
    goRow("Combo points", "For rogues and druids, set up on their own page", "combo", "Combo points")
    goRow("Your shields", "On the health bar, their own bar or both", "shield", "Shield")
    heading("LOOK")
    do local fn, h = ns.BarFontRow(page, L + 4, CTRL, y); refresh[#refresh + 1] = fn; y = y - h end   -- (one font for all the bars)
    cycle("Frame", "The edge round the bars", "resFrame", "gold", { "gold", "thin", "none" },
        { gold = "Gold", thin = "Thin", none = "None" })
    stepper("Background", "Set to 0% for no background", "resBg", 0.85, 0.1, 0, 1, pct)
    stepper("Opacity", "100% is solid, lower is see-through", "resAlpha", 1, 0.1, 0.1, 1, pct)
    cycle("Effect", "A glow along the fill, or Plain for none", "resFX", "glow",
        ns.FX_ORDER, ns.FX_NAMES)
    cycle("Bar", "The bar's texture, only with Effect set to Plain", "resTexture", "game", { "game", "shiny", "matte", "flat" },
        { game = "The game's", matte = "Matte", shiny = "Shiny", flat = "Flat colour" })
    local function swatch(lab, key, def, x)
        local b = ns.Swatch(page, 26)
        b:SetPoint("TOPLEFT", page, "TOPLEFT", x + 110, y - 2)
        b:SetScript("OnClick", function()
            ns.PickColor(R.OwnColor(key, def), function(r, g, bl) db()[key] = { r, g, bl }; changed() end)
        end)
        b:SetScript("OnEnter", function(self) K.Tip(self, lab, "Click to pick a colour. Used by the Glow and Plain effects") end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        local l = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        l:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 8)
        l:SetText(lab)
        refresh[#refresh + 1] = function() local c = R.OwnColor(key, def); b:Paint(c[1], c[2], c[3]) end
        return b
    end
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Colours",
            "Click one below to pick it. Energy and rage keep their own colours", 268)
        -- the game's own bars: its shiny bar in its colours (Plain, Shiny, the normal colours)
        local g = K.Button(page, "The game's look", 130, 26, function()
            db().resFX, db().resTexture, db().resHpColor, db().resMpColor = "plain", "game", nil, nil
            changed()
        end)
        g:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        g:HookScript("OnEnter", function(self) K.Tip(self, "The game's look", "Sets Effect to Plain, Bar to The game's and the normal colours") end)
        g:HookScript("OnLeave", GameTooltip_Hide)
        page.gameLook = g
        local b = K.Button(page, "Normal colours", 130, 26, function() db().resHpColor, db().resMpColor = nil, nil; changed() end)
        b:SetPoint("TOPRIGHT", g, "TOPLEFT", -8, 0)
        y = y - rowH
    end
    swatch("Health colour", "resHpColor", HCOLOR, L)
    swatch("Mana colour", "resMpColor", PCOLOR[0], L + 200)
    y = y - 38
    heading("SIZE")
    stepper("Width", "80 to 500", "resWidth", 200, 10, 80, 500)
    stepper("Height", "6 to 40 for each bar", "resHeight", 12, 1, 6, 40)
    stepper("Size", "Or scroll on it while bars are unlocked", "resScale", 1, 0.1, 0.6, 3, pct)
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Test",
            "Plays 10 seconds of sparks and the low health glow. Move it with Unlock bars at the top", 90)
        local b = K.Button(page, "Test", 90, 26, function() R.Demo() end)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end
    heading("HOW IT KNOWS")
    local help = page:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(ns.FontObj("GameFontHighlightSmall"))   -- (Inter now: its height right as it's measured)
    help.wxFont = true
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
    help:SetWidth(592)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "Mana and energy come back in ticks every 2 seconds. Each tick sends the white spark back to the start of the "
            .. "bar, so where it is shows how long until the next one. Spending mana stops your spirit regen for 5 "
            .. "seconds (the 5-second rule), and the blue spark runs those 5 seconds.",
        "While you cast, the end of your mana lights up as far as the spell costs, so the light starts where your "
            .. "mana will be after the cast.",
        "Shields on the health bar show as a striped field on a thin strip over it, full when new and shorter as they take hits, with "
            .. "wards in their school's colour. With the strip off (Settings > Shield) they're in the bar, after your health.",
        "When the game hides your health or mana from addons, the bars still show them because the game draws them. "
            .. "A tick is then told apart from spending by the time since your last cast.",
    }, "\n"))
    page:SetScript("OnShow", function()
        for _, fn in ipairs(refresh) do fn() end
        R.preview = true
        ns.RefreshResources()
    end)
    page:SetScript("OnHide", function() R.preview = nil; ns.RefreshResources() end)
    page.contentH = -y + (ns.TextH(help) or 130) + 40
    ns.AddTab("resources", page, true)
end
