-- WatchX – Nameplate layout: where WatchX's icons go on a nameplate and how big – the class icon (a warrior's stance,
-- a druid's form shows on it), the potions they drink, the cooldowns they've used and the buffs on them. Each group is dragged on a drawn nameplate
-- in Settings > Nameplates (the game's own parts drawn grey round it, where the game puts them); the wheel over one:
-- its size; right-click: which way it grows, or back to normal.
-- And "Buffs on them": a buff you pick (Blessing of Freedom, Ice Block, Evasion …) on an enemy player's nameplate
-- while it lasts – whoever gave it. From the game's news of their buffs, which comes in a fight too (seen in game);
-- the news of one going ends it early (a dispel). WatchX.lua keeps them (e.buffs), UI.lua draws them.
local _, ns = ...

local PL = {}
ns.PlateLayout = PL

local function db() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)

-- The game's nameplate (Medium size, its modern look), in its own units: the health bar 206 × 12, its top 38 under
-- the plate's top (your debuffs on them and their name over it). WatchX's icons hang from the health bar.
PL.BAR_W, PL.BAR_H, PL.BAR_TOP = 206, 12, 38
-- The game's cast bar on it: right under the health bar (this gap, this high) – drawn in the editor; WatchX's combo
-- points keep clear of it
PL.CAST_GAP, PL.CAST_H = 2, 10
-- WatchX's combo points on your target's plate (UI.lua draws them): as wide as the bar and its edge, 11 high – below
-- the bar 4 under it, or above the name 18 over it; then up / down, left / right by hand (plateComboX / Y, ±60)
PL.COMBO_H, PL.COMBO_UNDER, PL.COMBO_OVER, PL.COMBO_MAX = 11, 4, 18, 60
PL.GAP = 3          -- between two icons of a group
PL.MAX_BUFFS = 4    -- buffs on one nameplate at most
PL.GROUPS = { "class", "pots", "cds", "buffs", "cc", "ranged", "top" }
PL.NAMES = { class = "Class icon (with a warrior's stance)", pots = "Potions they drink", cds = "Cooldowns they've used",
    buffs = "Buffs on them", cc = "The game's stun icon (stun, root or silence)",
    ranged = "Ranged mobs' mark (amber shoots, violet casts)", top = "Their buffs on top (every buff they have)" }
PL.SAMPLE = { class = 1, pots = 2, cds = 3, buffs = 2, cc = 1, ranged = 1, top = 4 }   -- how many each shows in the editor
local SIZE = { class = { 12, 48 }, pots = { 10, 48 }, cds = { 10, 48 }, buffs = { 10, 48 }, cc = { 16, 48 }, ranged = { 10, 40 }, top = { 12, 40 } }
function PL.SizeRange(name) local r = SIZE[name] or SIZE.pots return r[1], r[2] end

-- Where on the health bar a group hangs from: its left, middle or right third, and over, beside or under it.
PL.POINTS = { TOPLEFT = { -1, 1 }, TOP = { 0, 1 }, TOPRIGHT = { 1, 1 }, LEFT = { -1, 0 }, CENTER = { 0, 0 },
    RIGHT = { 1, 0 }, BOTTOMLEFT = { -1, -1 }, BOTTOM = { 0, -1 }, BOTTOMRIGHT = { 1, -1 } }
-- that point, from the bar's middle
function PL.PointXY(p, w, h)
    local q = PL.POINTS[p] or PL.POINTS.CENTER
    return q[1] * (w or PL.BAR_W) / 2, q[2] * (h or PL.BAR_H) / 2
end
-- the point a spot (from the bar's middle) hangs from: so it keeps its place on a wider or taller bar
function PL.PointFor(x, y, w, h)
    w, h = w or PL.BAR_W, h or PL.BAR_H
    local hz = (x < -w / 6 and "LEFT") or (x > w / 6 and "RIGHT") or ""
    local vt = (y > h / 2 and "TOP") or (y < -h / 2 and "BOTTOM") or ""
    local p = vt .. hz
    return p ~= "" and p or "CENTER"
end
-- the combo points' strip (d: the settings): its left, right, bottom, top in units from the bar's middle
function PL.ComboBox(d)
    d = d or db() or {}
    local x, y = tonumber(d.plateComboX) or 0, tonumber(d.plateComboY) or 0
    local hw, hh = PL.BAR_W / 2 + 3, PL.BAR_H / 2
    local bottom, top
    if d.plateComboWhere == "over" then
        bottom = hh + PL.COMBO_OVER + y
        top = bottom + PL.COMBO_H
    else
        top = -hh - PL.COMBO_UNDER + y
        bottom = top - PL.COMBO_H
    end
    return -hw + x, hw + x, bottom, top
end
-- below the bar, in the cast bar's way? (castTop, castBottom: from the health bar's bottom, down negative – the game's
-- where it says, else where it goes) Then it moves down under the cast while they cast; put clear of it, it stays.
function PL.ComboInCast(d, castTop, castBottom)
    d = d or db() or {}
    if d.plateComboWhere == "over" then return false end
    castTop = castTop or -PL.CAST_GAP
    castBottom = castBottom or -(PL.CAST_GAP + PL.CAST_H)
    local top = -PL.COMBO_UNDER + (tonumber(d.plateComboY) or 0)
    return top > castBottom and top - PL.COMBO_H < castTop
end

-- the i-th of n icons, from the group's own spot: "l" grows to the left of it, "r" to the right, "c" both ways
function PL.IconOffset(g, i, n, s)
    local step = s + PL.GAP
    if g == "l" then return -(i - 1) * step end
    if g == "r" then return (i - 1) * step end
    return (i - ((n or 1) + 1) / 2) * step
end

-- Where they've been until now – the class icon at the side of the health bar or over the plate, the rows moved up /
-- down and left / right, the icon's size – the start, and "back to normal". (The stance has no place of its own: it
-- shows on the class icon.)
function PL.Default(d)
    d = d or db() or {}
    local s = math.max(12, math.min(40, tonumber(d.plateSize) or 22))
    local ps = math.floor(s * 0.72 + 0.5)
    local ox = math.max(-80, math.min(80, tonumber(d.plateX) or 0))
    local oy = math.max(-60, math.min(100, tonumber(d.plateY) or 8))
    local top = PL.BAR_TOP + oy   -- (the plate's top and yours, over the bar's top)
    local t = {}
    if d.plateClassSide ~= false then   -- left of the bar and up; the potions in a row over the plate
        t.class = { p = "TOPLEFT", x = -4 - s / 2, y = 7 + s / 2, s = s, g = "c" }
        t.pots = { p = "TOP", x = ox, y = top + ps / 2, s = ps, g = "c" }
        t.cds = { p = "TOP", x = ox, y = top + ps + 4 + ps / 2, s = ps, g = "c" }
    else                                -- over the plate: the potions right of it, the cooldowns over
        t.class = { p = "TOP", x = ox, y = top + s / 2, s = s, g = "c" }
        t.pots = { p = "TOP", x = ox + s / 2 + 4 + ps / 2, y = top + s / 2, s = ps, g = "r" }
        t.cds = { p = "TOP", x = ox, y = top + s + 4 + ps / 2, s = ps, g = "c" }
    end
    -- the game's stun icon: right of the bar, where the game puts it (its 30)
    t.cc = { p = "RIGHT", x = 5 + 15, y = 0, s = 30, g = "r" }
    -- the buffs: right of the bar, clear of the game's own stun icon there – as big as the class icon
    t.buffs = { p = "RIGHT", x = 39 + s / 2, y = 0, s = s, g = "r" }
    -- a ranged mob's mark: right before its name, on the name's line (its 15) – until you move it (then from the bar)
    t.ranged = { p = "TOPLEFT", x = -10.5, y = 7, s = 15, g = "c" }
    -- their buffs on top (PlateBox.lua): right over the plate's top – PL.All puts them over the potions and cooldowns
    -- where those stand over the bar, until you move them
    t.top = { p = "TOPLEFT", x = 10, y = PL.BAR_TOP + 10, s = 20, g = "r" }
    return t
end

-- Round each group's icons (right-click it in Settings > Nameplates): nothing, an edge, an edge and a glow, or an edge
-- and a pulsing glow (the game's animation, no Lua each frame) – in their normal colours or one you pick.
PL.FX = { { "none", "Nothing round them" }, { "edge", "An edge" }, { "glow", "An edge and a glow" },
    { "pulse", "An edge and a pulsing glow" } }
PL.FX_START = { class = "none", pots = "edge", cds = "edge", buffs = "pulse", cc = "none", ranged = "none", top = "edge" }   -- (as they've always looked)
PL.FC = { { "own" }, { "gold", "Gold", 1, 0.8, 0.25 }, { "red", "Red", 1, 0.25, 0.2 }, { "green", "Green", 0.35, 1, 0.45 },
    { "blue", "Blue", 0.25, 0.85, 1 }, { "white", "White", 1, 1, 1 } }
PL.OWN_WORD = { class = "the class's colour", pots = "blue", cds = "red", buffs = "green", cc = "red", ranged = "gold" }
PL.FX_OK, PL.FC_OK = {}, {}
for _, o in ipairs(PL.FX) do PL.FX_OK[o[1]] = true end
for _, o in ipairs(PL.FC) do PL.FC_OK[o[1]] = true end
local OWN = { pots = { 0.25, 0.85, 1 }, cds = { 1, 0.25, 0.2 }, buffs = { 0.35, 1, 0.45 }, cc = { 1, 0.25, 0.2 } }
local GOLD = { 1, 0.8, 0.25 }
local picked = {}   -- (each colour's three numbers, made once – read for every icon drawn)
local function Picked(v)
    local p = picked[v]
    if p == nil then
        p = false
        for _, c in ipairs(PL.FC) do if c[1] == v and c[3] then p = { c[3], c[4], c[5] } break end end
        picked[v] = p
    end
    return p or nil
end
-- a group's effect and colour: yours, or as it's always been
function PL.FxOf(name)
    local L = PL.Get(name)
    return (L and L.fx) or PL.FX_START[name] or "edge", (L and L.fc) or "own"
end
-- b: one icon; name: its group; size: its size; round: a round picture (the class icon); own: its normal edge colour
-- (the class's); hot: an important one (a potion you've marked to glow) – a pulsing glow whatever's picked.
-- Drawn again only when something it's drawn from has changed (the group's place and look, the size, the colour):
-- nameplates are redrawn many times a second in a fight, the same icon the same way.
local classRGB = {}   -- class -> { r, g, b }: the same table each time (an icon drawn again only when it changes)
function PL.ClassRGB(cls)
    local c = classRGB[cls]
    if c then return c end
    local cc = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
    if not cc then return nil end
    c = { cc.r, cc.g, cc.b }
    classRGB[cls] = c
    return c
end
function PL.Effect(b, name, size, round, own, hot)
    local L, s = PL.Get(name), tonumber(size) or 22
    local k = b.wxFxKey
    if k and k[1] == L and k[2] == s and k[3] == round and k[4] == own and k[5] == hot and k[6] == b.glow then
        return PL.Pulse(b)
    end
    PL.Draw(b, name, s, round, own, hot)
    if not k then k = {}; b.wxFxKey = k end
    k[1], k[2], k[3], k[4], k[5], k[6] = L, s, round, own, hot, b.glow
    return PL.Pulse(b)
end
function PL.Draw(b, name, s, round, own, hot)
    local fx, fc = PL.FxOf(name)
    local pick = Picked(fc)
    local ec, gc = pick or own or OWN[name] or GOLD, pick or GOLD
    local e = b.edge
    if not e then
        e = b:CreateTexture(nil, "BACKGROUND", nil, -2)
        if round then e:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask") end
        b.edge = e
    end
    local w = round and math.max(1, math.floor(s / 14 + 0.5)) or 1
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", b, "TOPLEFT", -w, w)
    e:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", w, -w)
    if not round then e:SetColorTexture(1, 1, 1, 1) end   -- (white, coloured below)
    e:SetVertexColor(ec[1], ec[2], ec[3], 1)
    e:SetShown(fx ~= "none")
    local glow, pulse = hot or fx == "glow" or fx == "pulse", hot or fx == "pulse"
    b.pulse = glow and pulse or nil
    local g = b.glow or (glow and PL.Glow(b, round)) or nil
    if not g then return end
    local tint = pick ~= nil and fc ~= "gold"
    if g.proc then
        -- moving: the game's proc glow (half as wide again as the icon, round its edge, over it); still: the game's
        -- still glow round a button – each in its own gold, or the colour you picked (made grey first)
        local o = s * 0.2
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", b, "TOPLEFT", -o, o)
        g:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", o, -o)
        if g.SetDesaturated then g:SetDesaturated(tint) end
        if tint then g:SetVertexColor(gc[1], gc[2], gc[3], 1) else g:SetVertexColor(1, 1, 1, 1) end
        g.still:ClearAllPoints()
        g.still:SetPoint("CENTER", b, "CENTER", 0, 0)
        ns.GlowStill(g.still, s, s, tint and gc[1] or nil, tint and gc[2] or nil, tint and gc[3] or nil)
        g:SetShown(glow and b.pulse == true)
        g.still:SetShown(glow and not b.pulse)
        g.host:SetShown(glow)
    else             -- a soft round glow behind the round icon
        local o = math.max(8, math.floor(s * 0.5 + 0.5))
        g:ClearAllPoints()
        g:SetPoint("TOPLEFT", b, "TOPLEFT", -o, o)
        g:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", o, -o)
        g:SetVertexColor(gc[1], gc[2], gc[3], 1)
        g:SetShown(glow)
    end
end
-- its pulse going (or stopped), as it should be
function PL.Pulse(b)
    local ag, g = b.glowAnim, b.glow
    if ag and g then
        if b.pulse then
            if not (ag.IsPlaying and ag:IsPlaying()) then ag:Play() end
        else
            ag:Stop()
            if g.SetAlpha then g:SetAlpha(1) end
        end
    end
end
-- The glow itself, made once for an icon. Square: the game's own proc glow (the gold round a button that lights up –
-- its loop, 30 pictures a second) when it pulses, the game's still glow round a button when not; round: a soft round
-- glow behind it, its strength going and coming when it pulses.
PL.PROC = "UI-HUD-ActionBar-Proc-Loop-Flipbook"
function PL.ProcInfo() return ns.AtlasInfo and ns.AtlasInfo(PL.PROC) or nil end
function PL.Glow(b, round)
    local g
    if not round and PL.ProcInfo() and b.CreateTexture then
        -- over the icon and its cooldown shade: on a frame of its own, above them – or, round the game's own icon
        -- (b.glowUnder), behind it: only the glow round its edge shows, the icon itself clean
        local host = CreateFrame("Frame", nil, b)
        host:SetAllPoints(b)
        host:SetFrameLevel((tonumber(Plain(b:GetFrameLevel())) or 0) + (b.glowUnder and 0 or 4))
        g = host:CreateTexture(nil, "OVERLAY")
        g:SetAtlas(PL.PROC)
        g.proc, g.host = true, host
        g.still = host:CreateTexture(nil, "OVERLAY")
        if g.CreateAnimationGroup then
            local ag = g:CreateAnimationGroup()
            ag:SetLooping("REPEAT")
            local fb = ag:CreateAnimation("FlipBook")
            if fb and fb.SetFlipBookRows then
                fb:SetFlipBookRows(6); fb:SetFlipBookColumns(5); fb:SetFlipBookFrames(30)
                fb:SetFlipBookFrameWidth(0); fb:SetFlipBookFrameHeight(0)
            end
            if fb and fb.SetDuration then fb:SetDuration(1) end
            b.glowAnim = ag
        end
    else
        g = b:CreateTexture(nil, "BACKGROUND", nil, -3)
        ns.GlowSoft(g)
        if g.CreateAnimationGroup then
            local ag = g:CreateAnimationGroup()
            ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha")
            a:SetFromAlpha(1); a:SetToAlpha(0.4); a:SetDuration(0.7)
            b.glowAnim = ag
        end
    end
    b.glow = g
    return g
end

-- all five as they are (yours over the start), kept until something changes (read for every nameplate drawn)
PL.ver = 0
local cache, ck = nil, {}
-- The game's stun icon "moved" a unit or two from its place, as big as ever: a click that shook a little (before 2.52.1
-- a click was a move) – not put there by you: where the game puts it again (past a level shown by the bar's end), its
-- glow and colour kept.
function PL.Nudged(name, own, def)
    if name ~= "cc" or own.m ~= true or own.p ~= def.p then return false end
    local x, y, s = tonumber(own.x), tonumber(own.y), tonumber(own.s)
    return x ~= nil and y ~= nil and s == def.s and math.abs(x - def.x) <= 2 and math.abs(y - def.y) <= 2
end
local function Clean(own, def, name)
    if type(own) ~= "table" then return def end
    local lo, hi = PL.SizeRange(name)
    local g = own.g
    return { p = PL.POINTS[own.p] and own.p or def.p, x = tonumber(own.x) or def.x, y = tonumber(own.y) or def.y,
        s = math.max(lo, math.min(hi, tonumber(own.s) or def.s)), g = (g == "l" or g == "r" or g == "c") and g or def.g,
        fx = PL.FX_OK[own.fx] and own.fx or nil, fc = PL.FC_OK[own.fc] and own.fc or nil,
        m = (own.m == true and not PL.Nudged(name, own, def)) or nil }
end
function PL.All()
    local d = db() or {}
    local lay = type(d.plateLayout) == "table" and d.plateLayout or nil
    if cache and ck[1] == d and ck[2] == lay and ck[3] == d.plateSize and ck[4] == d.plateX and ck[5] == d.plateY
            and ck[6] == d.plateClassSide and ck[7] == PL.ver then
        return cache
    end
    local def, out = PL.Default(d), {}
    for _, name in ipairs(PL.GROUPS) do out[name] = Clean(lay and lay[name], def[name], name) end
    if not (lay and type(lay.top) == "table") then out.top = PL.TopStart(out) end
    cache = out
    ck[1], ck[2], ck[3], ck[4], ck[5], ck[6], ck[7] = d, lay, d.plateSize, d.plateX, d.plateY, d.plateClassSide, PL.ver
    return out
end
function PL.Get(name) return PL.All()[name] end
-- their buffs on top, until you move them: right over the plate's top (the game's debuffs and the name under it), or
-- over the potions and the cooldowns where those stand over the bar – from the bar's left, as the debuffs, growing
-- right. all: every group as it is.
function PL.TopStart(all)
    local s, top = 20, PL.BAR_TOP   -- (from the bar's top: the plate's top)
    for _, n in ipairs({ "pots", "cds" }) do
        local L = all[n]
        local px, py = PL.PointXY(L.p)
        if math.abs(px + L.x) < PL.BAR_W / 2 and py + L.y > 0 then
            local ps = n == "pots" and ns.PotionAlerts and ns.PotionAlerts.PlateOn() and math.max(L.s, ns.PotionAlerts.Size()) or L.s
            top = math.max(top, py + L.y - L.s / 2 + ps - PL.BAR_H / 2 + 4)
        end
    end
    return { p = "TOPLEFT", x = s / 2, y = top + s / 2, s = s, g = "r" }
end
local function Round(v) return math.floor(v * 2 + 0.5) / 2 end
-- yours for one group (nil: back to normal); every nameplate at once
function PL.Set(name, L)
    local d = db()
    if not d then return end
    if L then
        if type(d.plateLayout) ~= "table" then d.plateLayout = {} end
        d.plateLayout[name] = { p = L.p, x = Round(L.x), y = Round(L.y), s = L.s, g = L.g, fx = L.fx, fc = L.fc, m = L.m }
    elseif type(d.plateLayout) == "table" then
        d.plateLayout[name] = nil
        if not next(d.plateLayout) then d.plateLayout = nil end
    end
    PL.Changed()
end
-- back to normal, one group or all: as on a new install (WatchX.lua, ns.DEFAULT_LAYOUT)
local function Normal() return ns.DEFAULT_LAYOUT and ns.DEFAULT_LAYOUT.plateLayout or {} end
function PL.Reset(name)
    local d = db()
    if not d then return end
    if type(d.plateLayout) ~= "table" then d.plateLayout = {} end
    local n = Normal()[name]
    d.plateLayout[name] = n and CopyTable(n) or nil
    PL.Changed()
end
function PL.ResetAll()
    local d = db()
    if d then d.plateLayout = CopyTable(Normal()) end
    PL.Changed()
end
-- every nameplate at once: WatchX's icons, the ranged mobs' marks
function PL.Changed()
    PL.ver = PL.ver + 1
    if ns.UpdatePlates then ns.Safe("nameplate icons", ns.UpdatePlates) end
    if ns.PlateBox then ns.PlateBox.Changed() end
    if ns.MobRange and ns.MobRange.Refresh then ns.Safe("ranged mobs", ns.MobRange.Refresh) end
end

-- One icon of a group on a nameplate: from its health bar – or, a nameplate without one (another addon's), from the
-- plate, where the game's bar would be. Returns the group's place (its size: .s).
-- (moved only when it would go somewhere else)
function PL.Place(b, name, i, n, bar, plate)
    local L = PL.All()[name]
    i, n = i or 1, n or 1
    local k = b.wxPlace
    if k and k[1] == L and k[2] == i and k[3] == n and k[4] == bar and k[5] == plate then return L end
    if not k then k = {}; b.wxPlace = k end
    k[1], k[2], k[3], k[4], k[5] = L, i, n, bar, plate
    b.wxBuffAt = nil   -- (moved here: PL.PlaceBuff's own note of where it put this one no longer holds)
    local dx = L.x + PL.IconOffset(L.g, i, n, L.s)
    b:SetSize(L.s, L.s)
    b:ClearAllPoints()
    if bar then
        b:SetPoint("CENTER", bar, L.p, dx, L.y)
    elseif plate then
        local px, py = PL.PointXY(L.p)
        b:SetPoint("CENTER", plate, "TOP", px + dx, py - PL.BAR_TOP - PL.BAR_H / 2 + L.y)
    end
    return L
end

-- ---------------------------------------------------------------- the buffs on them
-- The ones WatchX knows, by class (by name: every rank is one); those ticked to begin with are the ones that change a
-- fight most – a stun, a root or a hit that won't work.
PL.BUFFS = {
    { "PALADIN", { "Blessing of Freedom", "Blessing of Protection", "Divine Shield", "Divine Protection", "Blessing of Sacrifice" } },
    { "MAGE", { "Ice Block", "Presence of Mind", "Arcane Power", "Combustion", "Ice Barrier", "Mana Shield" } },
    { "ROGUE", { "Evasion", "Sprint", "Adrenaline Rush", "Blade Flurry", "Cold Blood" } },
    { "WARRIOR", { "Berserker Rage", "Recklessness", "Shield Wall", "Retaliation", "Death Wish", "Last Stand", "Sweeping Strikes" } },
    { "DRUID", { "Barkskin", "Innervate", "Nature's Swiftness", "Dash", "Frenzied Regeneration" } },
    { "PRIEST", { "Power Infusion", "Fear Ward", "Inner Focus", "Power Word: Shield" } },
    { "HUNTER", { "Deterrence", "Bestial Wrath", "Rapid Fire" } },
    { "SHAMAN", { "Elemental Mastery", "Grounding Totem Effect" } },
    { "WARLOCK", { "Shadow Ward", "Sacrifice" } },
    { "OTHER", { "Will of the Forsaken", "Stoneform", "Perception", "Berserking", "Blood Fury" } },
}
PL.ON = { ["Blessing of Freedom"] = true, ["Blessing of Protection"] = true, ["Divine Shield"] = true,
    ["Divine Protection"] = true, ["Blessing of Sacrifice"] = true, ["Ice Block"] = true, Evasion = true, Sprint = true,
    ["Adrenaline Rush"] = true, ["Berserker Rage"] = true, Recklessness = true, ["Shield Wall"] = true, ["Death Wish"] = true,
    Barkskin = true, Innervate = true, ["Nature's Swiftness"] = true, ["Power Infusion"] = true, Deterrence = true,
    ["Will of the Forsaken"] = true }
-- how long each lasts, for one whose time the game doesn't say (classic's, without talents)
PL.SECS = { ["Blessing of Freedom"] = 10, ["Blessing of Protection"] = 10, ["Divine Shield"] = 12, ["Divine Protection"] = 8,
    ["Blessing of Sacrifice"] = 30, ["Ice Block"] = 10, ["Presence of Mind"] = 15, ["Arcane Power"] = 15, Combustion = 15,
    ["Ice Barrier"] = 60, ["Mana Shield"] = 60, Evasion = 15, Sprint = 15, ["Adrenaline Rush"] = 15, ["Blade Flurry"] = 15,
    ["Cold Blood"] = 15, ["Berserker Rage"] = 10, Recklessness = 15, ["Shield Wall"] = 10, Retaliation = 15,
    ["Death Wish"] = 30, ["Last Stand"] = 20, ["Sweeping Strikes"] = 10, Barkskin = 15, Innervate = 20,
    ["Nature's Swiftness"] = 15, Dash = 15, ["Frenzied Regeneration"] = 10, ["Power Infusion"] = 15, ["Fear Ward"] = 600,
    ["Inner Focus"] = 15, ["Power Word: Shield"] = 30, Deterrence = 10, ["Bestial Wrath"] = 18, ["Rapid Fire"] = 15,
    ["Elemental Mastery"] = 15, ["Grounding Totem Effect"] = 45, ["Shadow Ward"] = 30, Sacrifice = 30,
    ["Will of the Forsaken"] = 5, Stoneform = 8, Perception = 20, Berserking = 10, ["Blood Fury"] = 25 }
local known
function PL.Known(name)
    if not known then
        known = {}
        for _, g in ipairs(PL.BUFFS) do for _, n in ipairs(g[2]) do known[n] = g[1] end end
    end
    return type(name) == "string" and known[name] or nil
end
-- one you want on their nameplates: yours (plateBuffsOn[name]), else ticked to begin with
function PL.Wanted(name)
    if not PL.Known(name) then return false end
    local d, own = db(), nil
    if d and type(d.plateBuffsOn) == "table" then own = d.plateBuffsOn[name] end
    if own ~= nil then return own == true end
    return PL.ON[name] == true
end
function PL.SetWanted(name, on)
    local d = db()
    if not d then return end
    if type(d.plateBuffsOn) ~= "table" then d.plateBuffsOn = {} end
    if (PL.ON[name] == true) ~= on then d.plateBuffsOn[name] = on else d.plateBuffsOn[name] = nil end   -- (only what differs from the start)
    if not next(d.plateBuffsOn) then d.plateBuffsOn = nil end
    if ns.UpdatePlates then ns.Safe("nameplate icons", ns.UpdatePlates) end
    if ns.PlateBox then ns.PlateBox.Changed() end   -- (the game's own, in a battleground: told too)
end
-- the critical ones, drawn bigger and first: yours (plateBuffsBig[name]), else these to begin with
PL.BIG = { ["Divine Shield"] = true, ["Blessing of Protection"] = true, ["Ice Block"] = true }
function PL.Big(name)
    if not PL.Wanted(name) then return false end
    local d, own = db(), nil
    if d and type(d.plateBuffsBig) == "table" then own = d.plateBuffsBig[name] end
    if own ~= nil then return own == true end
    return PL.BIG[name] == true
end
function PL.SetBig(name, on)
    local d = db()
    if not d then return end
    if type(d.plateBuffsBig) ~= "table" then d.plateBuffsBig = {} end
    if (PL.BIG[name] == true) ~= on then d.plateBuffsBig[name] = on else d.plateBuffsBig[name] = nil end
    if not next(d.plateBuffsBig) then d.plateBuffsBig = nil end
    if on and not PL.Wanted(name) then PL.SetWanted(name, true) return end   -- (big: shown too)
    if ns.UpdatePlates then ns.Safe("nameplate icons", ns.UpdatePlates) end
end
-- how much bigger, in per cent of the others
function PL.BigPct() local d = db() return math.max(110, math.min(250, tonumber(d and d.plateBuffBigSize) or 130)) end
-- Where the i-th of the buffs goes, some bigger than others: side by side from the group's spot, their tops in line (a
-- big one grows down, not into the row over it). list: those shown. Its size, and how far from the group's spot.
function PL.BuffSpot(L, list, i, n)
    local k = PL.BigPct() / 100
    local function Size(q) return PL.Big(q.label) and math.floor(L.s * k + 0.5) or L.s end
    local s, before, all = Size(list[i]), 0, 0
    for j = 1, n do
        local w = Size(list[j]) + PL.GAP
        if j < i then before = before + w end
        all = all + w
    end
    local dx
    if L.g == "l" then dx = L.s / 2 - before - s / 2
    elseif L.g == "r" then dx = -L.s / 2 + before + s / 2
    else dx = -(all - PL.GAP) / 2 + before + s / 2 end
    return s, dx, -(s - L.s) / 2
end
-- the two buffs the editor shows: a big one first, if you've any (Blessing of Protection, if it is), and one that isn't
function PL.BuffSamples()
    local function Find(first, big)
        if PL.Big(first) == big and PL.Wanted(first) then return first end
        for _, g in ipairs(PL.BUFFS) do
            for _, n in ipairs(g[2]) do if PL.Wanted(n) and PL.Big(n) == big then return n end end
        end
    end
    local function Q(n)
        local ids = ns.PlateBox and ns.PlateBox.IDS and ns.PlateBox.IDS[n]
        return { label = n, spell = ids and ids[1] or nil }
    end
    local a, b = Find("Blessing of Protection", true), Find("Blessing of Freedom", false)
    if not a then a = b ~= "Blessing of Protection" and "Blessing of Protection" or "Blessing of Freedom" end
    if not b then b = a ~= "Blessing of Freedom" and "Blessing of Freedom" or "Blessing of Protection" end
    return { Q(a), Q(b) }
end
-- one of them on a plate. Returns its size.
function PL.PlaceBuff(b, list, i, n, bar, plate)
    local L = PL.All().buffs
    local s, dx, dy = PL.BuffSpot(L, list, i, n)
    local x, y = L.x + dx, L.y + dy
    -- (as PL.Place: only when it would go somewhere else – every plate is painted again at each sweep)
    local k = b.wxBuffAt
    if not (k and k[1] == L and k[2] == s and k[3] == x and k[4] == y and k[5] == bar and k[6] == plate) then
        if not k then k = {}; b.wxBuffAt = k end
        k[1], k[2], k[3], k[4], k[5], k[6] = L, s, x, y, bar, plate
        b.wxPlace = nil   -- (and PL.Place's note, should this one ever be placed by it)
        b:SetSize(s, s)
        b:ClearAllPoints()
        if bar then
            b:SetPoint("CENTER", bar, L.p, x, y)
        elseif plate then
            local px, py = PL.PointXY(L.p)
            b:SetPoint("CENTER", plate, "TOP", px + x, py - PL.BAR_TOP - PL.BAR_H / 2 + y)
        end
    end
    local font = s > L.s and "NumberFontNormalLarge" or "NumberFontNormal"
    if b.cd and b.cd.SetCountdownFont and b.wxFont ~= font then b.wxFont = font; pcall(b.cd.SetCountdownFont, b.cd, font) end
    return s
end
function PL.On() local d = db() return d ~= nil and d.plateBuffs ~= false end
function PL.Secs(name) return PL.SECS[name] or 10 end
-- (WatchX.lua: one to keep – every one WatchX knows, so one you tick later shows at once; the ticked ones are drawn)
ns.PlateBuffWanted = function(name) return PL.On() and PL.Known(name) ~= nil end
-- the buffs still on a player: your big ones first, then the ones that change a fight most first (PL.ON), so a Mana Shield never pushes a Divine
-- Shield out, the newest first among them
function PL.Active(e)
    if not (e and e.buffs and next(e.buffs)) then return ns.NONE or {} end   -- (most have none: no new list)
    local out, now = {}, GetTime()
    for _, q in pairs(e.buffs) do
        if q.untilT > now and PL.Wanted(q.label) then out[#out + 1] = q end
    end
    if #out > 1 then table.sort(out, function(a, b)
        local x, y = PL.Big(a.label), PL.Big(b.label)
        if x ~= y then return x end
        x, y = PL.ON[a.label] == true, PL.ON[b.label] == true
        if x ~= y then return x end
        return (a.untilT - a.dur) > (b.untilT - b.dur)
    end) end
    return out
end
-- A warrior's stance (a druid's form) on the class icon: the stance's own icon, small and round in a dark ring, on
-- the class picture's top right quarter – the class and the stance seen at once. f: the class icon's frame; tex: the
-- stance's icon; over: the class picture; size: the icon's size.
-- Returns the stance's texture (shown); PL.StanceOff takes it away again.
function PL.StanceIn(f, tex, over, size)
    if not f.stanceTex then
        local ring = f:CreateTexture(nil, "ARTWORK", nil, 3)
        ring:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        ring:SetVertexColor(0.05, 0.05, 0.05, 1)
        local t = f:CreateTexture(nil, "ARTWORK", nil, 4)
        t:SetTexCoord(0.08, 0.92, 0.08, 0.92)   -- (without the icon's own edge)
        local m = f.CreateMaskTexture and f:CreateMaskTexture() or nil
        if m and m.SetTexture and t.AddMaskTexture then
            m:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(t)
            t:AddMaskTexture(m)
        end
        t.icon, t.ring = t, ring   -- (its picture: itself)
        f.stanceTex = t
    end
    local t, ring = f.stanceTex, f.stanceTex.ring
    local s = tonumber(size) or 22
    local bs = math.max(8, math.floor(s * 0.5 + 0.5))   -- (half as wide: a quarter of the icon)
    local edge = s >= 30 and 2 or 1
    local off = math.floor(s * 0.22 + 0.5)
    t:ClearAllPoints()
    t:SetSize(bs, bs)
    t:SetPoint("CENTER", over or f, "TOPRIGHT", -off, -off)
    t:SetTexture(tex)
    ring:ClearAllPoints()
    ring:SetSize(bs + 2 * edge, bs + 2 * edge)
    ring:SetPoint("CENTER", t, "CENTER", 0, 0)
    ring:Show(); t:Show()
    return t
end
function PL.StanceOff(f)
    if not f.stanceTex then return end
    f.stanceTex:Hide(); f.stanceTex.ring:Hide()
end
-- One buff's icon on a plate: a green edge, a gold glow (gently pulsing – the game's animation), the time it has
-- left (the game's shade and seconds). PL.Effect sets the edge and glow as picked.
function PL.BuffIcon(f)
    local b = CreateFrame("Frame", nil, f)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(0.35, 1, 0.45, 1)
    -- (its glow: made by PL.Effect, as picked – and played again as it shows)
    b:SetScript("OnShow", function() if b.pulse and b.glowAnim then b.glowAnim:Play() end end)
    b:SetScript("OnHide", function() if b.glowAnim then b.glowAnim:Stop() end end)
    local ok, cd = pcall(CreateFrame, "Cooldown", nil, b, "CooldownFrameTemplate")
    if ok and cd then
        cd:SetAllPoints()
        if cd.SetReverse then cd:SetReverse(true) end
        if cd.SetDrawEdge then cd:SetDrawEdge(false) end
        if cd.SetCountdownFont then pcall(cd.SetCountdownFont, cd, "NumberFontNormal") end
        b.cd = cd
    end
    return b
end
local FALLBACK = { ["Blessing of Freedom"] = "Spell_Holy_SealOfValor", ["Blessing of Protection"] = "Spell_Holy_SealOfProtection",
    ["Divine Shield"] = "Spell_Holy_DivineIntervention", ["Ice Block"] = "Spell_Frost_Frost", Evasion = "Spell_Shadow_ShadowWard" }
function PL.Texture(q)
    local tex
    if q and q.spell and C_Spell and C_Spell.GetSpellTexture then
        local ok, t = pcall(C_Spell.GetSpellTexture, q.spell)
        tex = ok and Plain(t) or nil
    end
    return tex or ("Interface\\Icons\\" .. (q and FALLBACK[q.label] or "INV_Misc_QuestionMark"))
end
-- a buff on them seen: that plate now, and again when it runs out
function PL.Seen(q)
    if not (q and C_Timer) then return end
    if ns.PlatesSoon then C_Timer.After(math.max(0.2, q.untilT - GetTime() + 0.2), ns.PlatesSoon) end
end

-- ---------------------------------------------------------------- the game's stun icon
-- The game's own icon of a stun, root or silence on them (a player: one, right of the health bar; a mob: up to two
-- there) – the only one that knows it in a fight. Left where the game puts it until you drag or size it in Settings >
-- Nameplates; then moved there, again each time the game places or fills it. Hidden if you choose (Hide the game's
-- stun icon); an edge or glow round it as picked – behind it, shown with it.
-- A nameplate's frames can't always be measured – the game refuses ("restricted regions") and calls it an error:
-- every look at one through Try, nil when it says no.
local function Pass(ok, ...) if ok then return ... end return nil end
local function Try(f, m, ...)
    local fn = type(f) == "table" and f[m]
    if type(fn) ~= "function" then return nil end
    return Pass(pcall(fn, f, ...))
end
local function ES(f) return tonumber(Plain(Try(f, "GetEffectiveScale"))) end
local function Ratio(a, b)   -- (a's scale over b's – the same, as they're on one nameplate, if it can't say)
    local x, y = ES(a), ES(b)
    if x and y and y > 0 then return x / y end
    return 1
end
local function Home(list)   -- where the game has put its icons: nil if it won't say
    local h = { Try(list, "GetPoint", 1) }
    if h[1] then return h end
end
local function CCFx(item, want)
    if not (item and item.GetWidth) then return end
    local fx = item.wxFx
    if not fx then
        if not want then return end
        fx = CreateFrame("Frame", nil, item)
        fx:SetAllPoints(item)
        fx.glowUnder = true   -- (its glow behind the game's icon too, not over it)
        item.wxFx = fx
    end
    local lv = math.max(0, (tonumber(Plain(Try(item, "GetFrameLevel"))) or 1) - 1)
    fx:SetFrameLevel(lv)   -- (behind the icon)
    fx:SetShown(want)
    if want then PL.Effect(fx, "cc", tonumber(Plain(Try(item, "GetWidth"))) or 25) end
    if fx.glow and fx.glow.host then fx.glow.host:SetFrameLevel(lv) end
end
-- its edge / glow, as picked: the one on a player, the ones on a mob
local function CCEffects(af)
    local want = (db() or {}).plateHideCC ~= true and PL.FxOf("cc") ~= "none"
    local loc, list = af.LossOfControlFrame, af.CrowdControlListFrame
    if loc and loc.AuraItemFrame then CCFx(loc.AuraItemFrame, want) end
    if list and list.GetChildren and (want or af.wxFxUsed) then
        for _, it in ipairs({ list:GetChildren() }) do CCFx(it, want) end
        if want then af.wxFxUsed = true end
    end
end
function PL.GameCC(plate)
    local uf = type(plate) == "table" and type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
    local af = uf and type(uf.AurasFrame) == "table" and uf.AurasFrame or nil
    if not af then return end
    local loc, list = af.LossOfControlFrame, af.CrowdControlListFrame
    if not af.wxCC and hooksecurefunc then   -- once: after the game places or fills it, as you've put it again
        af.wxCC = true
        local function again() if ns.Safe then ns.Safe("the game's stun icon", PL.GameCC, plate) end end
        if type(uf.UpdateControlAnchors) == "function" then
            hooksecurefunc(uf, "UpdateControlAnchors", function()
                af.wxHome = Home(list) or af.wxHome   -- (where the game puts it)
                again()
            end)
        end
        if type(af.RefreshLossOfControl) == "function" then hooksecurefunc(af, "RefreshLossOfControl", again) end
        if type(af.RefreshList) == "function" then
            hooksecurefunc(af, "RefreshList", function(_, lf)
                if lf == list then
                    if af.wxFxUsed or PL.FxOf("cc") ~= "none" then ns.Safe("the game's stun icon", CCEffects, af) end
                elseif af.wxFxUsed and lf and lf.GetChildren then   -- (one of its icons a debuff now: no glow)
                    pcall(function() for _, it in ipairs({ lf:GetChildren() }) do if it.wxFx then it.wxFx:Hide() end end end)
                end
            end)
        end
    end
    local d = db() or {}
    local hide = d.plateHideCC == true
    for i = 1, 2 do   -- (the two, without a new list each time)
        local f = i == 1 and loc or list
        if f and f.SetAlpha then
            if hide then f:SetAlpha(0); f.wxHidden = true
            elseif f.wxHidden then f.wxHidden = nil; f:SetAlpha(1) end
        end
    end
    local bar = (type(uf.healthBar) == "table" and uf.healthBar) or (type(uf.HealthBar) == "table" and uf.HealthBar)
        or (type(uf.HealthBarsContainer) == "table" and uf.HealthBarsContainer) or nil
    local L = PL.Get("cc")
    if L.m and bar then   -- yours: where you've put it, as big
        if not af.wxHome then af.wxHome = Home(list) end
        if loc and loc.SetPoint then
            local r = Ratio(bar, loc)
            loc:ClearAllPoints()
            loc:SetPoint("CENTER", bar, L.p, L.x * r, L.y * r)
            loc:SetSize(L.s * r, L.s * r)
        end
        if list and list.SetPoint then   -- (its icons: the game's 25, its scale)
            local item = 25 * (tonumber(Plain(af.auraItemScale)) or 1)
            list:SetScale(math.max(0.2, L.s * Ratio(bar, Try(list, "GetParent") or af) / item))
            local r = Ratio(bar, list)
            list:ClearAllPoints()
            list:SetPoint("LEFT", bar, L.p, (L.x - L.s / 2) * r, L.y * r)
        end
        af.wxMoved = true
    elseif af.wxMoved then   -- back where the game puts it
        af.wxMoved = nil
        if loc and loc.SetSize then loc:SetSize(30, 30) end
        if list and list.SetScale then list:SetScale(1) end
        local h = af.wxHome
        if h and h[1] then
            if loc and loc.SetPoint then loc:ClearAllPoints(); loc:SetPoint(h[1], h[2], h[3], h[4], h[5]) end
            if list and list.SetPoint then list:ClearAllPoints(); list:SetPoint(h[1], h[2], h[3], h[4], h[5]) end
        end
    end
    CCEffects(af)
end

-- /wx stun: what WatchX finds of the game's stun icon on your target's nameplate – its frames, how many icons, the
-- edge / glow on them, where it is – to see in the game why one isn't as picked
function PL.StunReport()
    local say = ns.Print or print
    local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target")
    if type(plate) ~= "table" then say("Your target has no nameplate. Target something with its nameplate showing, then type /wx stun.") return end
    local uf = type(plate.UnitFrame) == "table" and plate.UnitFrame or nil
    local af = uf and type(uf.AurasFrame) == "table" and uf.AurasFrame or nil
    local fx, fc = PL.FxOf("cc")
    local L = PL.Get("cc")
    say(("Your stun icon has effect %s and colour %s, and it's %s.%s"):format(fx, fc, L.m and ("moved to " .. L.p .. " " .. L.x .. ", " .. L.y .. " at size " .. L.s)
        or "where the game puts it", (db() or {}).plateHideCC == true and " It's set to hidden." or ""))
    if not uf then say("  Its nameplate has no UnitFrame, so another addon may draw the nameplates.") return end
    if not af then say("  Its nameplate has no AurasFrame. This game builds its nameplates another way.") return end
    say(("  WatchX %s the stun frames, %s them now and %s a glow for them."):format(af.wxCC == true and "has hooked" or "hasn't hooked",
        af.wxMoved == true and "has moved" or "hasn't moved", af.wxFxUsed == true and "has made" or "hasn't made"))
    local function One(label, f)
        if type(f) ~= "table" then say("  " .. label .. " isn't there.") return end
        local p, _, rp, x, y = Try(f, "GetPoint", 1)
        say(("  %s is %s, alpha %.2f, scale %.2f, %dx%d, at %s %s %s %s."):format(label, f:IsShown() and "shown" or "hidden",
            tonumber(Plain(f:GetAlpha())) or -1, tonumber(Plain(f:GetScale())) or -1, tonumber(Plain(Try(f, "GetWidth"))) or -1,
            tonumber(Plain(Try(f, "GetHeight"))) or -1, p and tostring(p) or "a place the game won't say", tostring(rp), tostring(Plain(x)), tostring(Plain(y))))
    end
    local loc, list = af.LossOfControlFrame, af.CrowdControlListFrame
    One("A player's stun frame (LossOfControlFrame)", loc)
    if type(loc) == "table" and loc.AuraItemFrame then
        local it = loc.AuraItemFrame
        say(("    Its icon is %s, and WatchX's edge or glow on it is %s."):format(it:IsShown() and "shown" or "hidden",
            it.wxFx and (it.wxFx:IsShown() and "shown" or "hidden") or "missing"))
    end
    One("A mob's stun list (CrowdControlListFrame)", list)
    if type(list) == "table" and list.GetChildren then
        local kids = { list:GetChildren() }
        say(("    %d icon%s in it."):format(#kids, #kids == 1 and " is" or "s are"))
        for i, it in ipairs(kids) do
            say(("    Icon %d is %s, level %s, %dx%d, and WatchX's edge or glow on it is %s."):format(i, it:IsShown() and "shown" or "hidden",
                tostring(Plain(Try(it, "GetFrameLevel"))), tonumber(Plain(Try(it, "GetWidth"))) or -1, tonumber(Plain(Try(it, "GetHeight"))) or -1,
                it.wxFx and (it.wxFx:IsShown() and ("shown at level " .. tostring(Plain(it.wxFx:GetFrameLevel()))) or "hidden") or "missing"))
        end
    end
    local others = {}
    for k, v in pairs(af) do
        if type(k) == "string" and type(v) == "table" and v.GetObjectType and k:find("Frame$") then others[#others + 1] = k end
    end
    table.sort(others)
    say("  Its parts: " .. table.concat(others, ", ") .. ".")
end

-- ---------------------------------------------------------------- the editor (Settings > Nameplates)
local K_UNITS = 1.25     -- one of the game's units, in the editor's pixels
local BOTTOM_U = 50      -- the bar's middle: this far over the editor's bottom (units)
local function Copy(L) return { p = L.p, x = L.x, y = L.y, s = L.s, g = L.g, fx = L.fx, fc = L.fc, m = L.m } end
-- a group's box (units, from the bar's middle) for a place: left, right, bottom, top and its own spot
function PL.Box(L, n)
    local px, py = PL.PointXY(L.p)
    local rx, ry = px + L.x, py + L.y
    local a, b = PL.IconOffset(L.g, 1, n, L.s), PL.IconOffset(L.g, n, n, L.s)
    if a > b then a, b = b, a end
    return rx + a - L.s / 2, rx + b + L.s / 2, ry - L.s / 2, ry + L.s / 2, rx, ry
end
-- its spot for a box kept where it is, growing g
local function SpotFor(g, s, left, right)
    if g == "l" then return right - s / 2 elseif g == "r" then return left + s / 2 end
    return (left + right) / 2
end
-- a point's two halves: over / under ("TOP", "BOTTOM", "") and left / right ("LEFT", "RIGHT", "")
function PL.Parts(p)
    p = p or "CENTER"
    return p:match("^TOP") or p:match("^BOTTOM") or "", p:match("LEFT$") or p:match("RIGHT$") or ""
end
local function Join(vt, hz) local p = vt .. hz return p ~= "" and p or "CENTER" end
-- A group moved to (rx, ry) – its spot, from the bar's middle: the point it hangs from, and (one all left or right of
-- the bar) the way it grows: away from the bar. hz / vt: that half of the point given (the group it's put beside
-- hangs from it: on a wider or narrower bar in the game they move together, still side by side).
function PL.MoveTo(L, n, rx, ry, hz, vt)
    local half = PL.BAR_W / 2
    if n > 1 then
        local tmp = { p = "CENTER", x = rx, y = ry, s = L.s, g = L.g }
        local left, right = PL.Box(tmp, n)
        local g = (right < -half and "l") or (left > half and "r") or L.g
        if g ~= L.g then rx = SpotFor(g, L.s, left, right); L.g = g end
    end
    local v0, h0 = PL.Parts(PL.PointFor(rx, ry))
    L.p = Join(vt or v0, hz or h0)
    local px, py = PL.PointXY(L.p)
    L.x, L.y = rx - px, ry - py
    return L
end
-- How far to move a box (left, right, bottom, top – units from the bar's middle) to sit just right. Beside a group
-- (level with it): the gap between two icons, their middles level. Over or under one: a row's gap (4), its left, right
-- or middle on the other's. Only a group it's next to, not one across the bar. The bar the same way. The nearest within
-- 5 units; nothing near: its corner on whole units.
-- Returns the move, the lines it went to (drawn while dragging) and the group it went to on each axis (others[i]).
PL.ROWGAP = 4
local SNAP, NEAR = 5, 12
function PL.Snap(box, others)
    local l, r, b, t = box[1], box[2], box[3], box[4]
    local cx, cy = (l + r) / 2, (b + t) / 2
    local hw, hh = PL.BAR_W / 2, PL.BAR_H / 2
    local xs = { { l, -hw }, { r, hw }, { cx, 0 } }
    local ys = { { cy, 0 } }
    if b < hh and t > -hh then xs[#xs + 1] = { r, -hw - 4 }; xs[#xs + 1] = { l, hw + 4 } end   -- (beside the bar)
    if l < hw and r > -hw then ys[#ys + 1] = { b, hh + PL.ROWGAP }; ys[#ys + 1] = { t, -hh - PL.ROWGAP } end   -- (over / under it)
    for i, o in ipairs(others or {}) do
        local ol, orr, ob, ot = o[1], o[2], o[3], o[4]
        local vgap = math.max(ob - t, b - ot)    -- (under 0: level with it)
        local hgap = math.max(ol - r, l - orr)   -- (under 0: one over the other)
        if vgap < 0 and hgap <= NEAR then        -- beside it
            xs[#xs + 1] = { l, orr + PL.GAP, i }; xs[#xs + 1] = { r, ol - PL.GAP, i }
            ys[#ys + 1] = { cy, (ob + ot) / 2, i }
        end
        if hgap < 0 and vgap <= NEAR then        -- over or under it
            ys[#ys + 1] = { b, ot + PL.ROWGAP, i }; ys[#ys + 1] = { t, ob - PL.ROWGAP, i }
            xs[#xs + 1] = { l, ol, i }; xs[#xs + 1] = { r, orr, i }; xs[#xs + 1] = { cx, (ol + orr) / 2, i }
        end
    end
    local function Best(list)
        local d, line, who
        for _, q in ipairs(list) do
            local dv = q[2] - q[1]
            if math.abs(dv) <= SNAP and (not d or math.abs(dv) < math.abs(d) - 0.01) then d, line, who = dv, q[2], q[3] end
        end
        return d, line, who
    end
    local dx, lx, ox = Best(xs)
    local dy, ly, oy = Best(ys)
    if not dx then dx = math.floor(l + 0.5) - l end
    if not dy then dy = math.floor(b + 0.5) - b end
    return dx, dy, lx, ly, ox, oy
end

local SAMPLE_TEX = {
    class = { "Interface\\TargetingFrame\\UI-Classes-Circles" },
    pots = { "Interface\\Icons\\INV_Potion_04", "Interface\\Icons\\INV_Potion_95" },
    cds = { "Interface\\Icons\\Ability_Kick", "Interface\\Icons\\Spell_Shadow_MindSteal", "Interface\\Icons\\Ability_Vanish" },
    buffs = { "Interface\\Icons\\Spell_Holy_SealOfValor", "Interface\\Icons\\Spell_Holy_SealOfProtection" },
    cc = { "Interface\\Icons\\Ability_CheapShot" },
    ranged = { "Interface\\AddOns\\WatchX\\Media\\Icons\\caster" },
    top = { "Interface\\Icons\\Spell_Holy_MagicalSentry", "Interface\\Icons\\Ability_Warrior_BattleShout",   -- (magic, not, magic, not)
        "Interface\\Icons\\Spell_Nature_Regeneration", "Interface\\Icons\\Ability_TrueShot" },
}
local TOP_EDGE, TOP_MAGIC = { 0.05, 0.05, 0.05 }, { 0.25, 0.6, 1 }   -- (their buffs' edge, as the game's buttons get it)
local WARRIOR = { 0.78, 0.61, 0.43 }

-- The drawn nameplate and WatchX's groups on it. parent: the settings page; x, y: its top left there; w: its width.
-- Returns its height and a function that reads the groups again (a profile switched).
function PL.BuildEditor(parent, x, y, w)
    local K = ns.Kit
    local k = K_UNITS
    local H = 220
    local area = CreateFrame("Frame", "WatchXPlateEditor", parent)
    area:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    area:SetSize(w, H)
    local C = ns.C
    local bg = ns.RoundBox(area, 8)   -- (a dark field in the look, under the drawn plate)
    bg:Fill(C.field[1], C.field[2], C.field[3], 1)
    bg:Edge(C.fieldEdge[1], C.fieldEdge[2], C.fieldEdge[3], 1)
    local AC = ns.AccentCode()   -- (the look's accent, as it is when the page is made)
    local function Accent(t, a) local A = C.accent; t:SetColorTexture(A[1], A[2], A[3], a) end
    local OX, OY = w / 2, BOTTOM_U * k
    local halfW, topU = (w / 2) / k, H / k - BOTTOM_U
    local function At(obj, ux, uy, uw, uh)
        obj:ClearAllPoints()
        obj:SetPoint("CENTER", area, "BOTTOMLEFT", OX + ux * k, OY + uy * k)
        if uw then obj:SetSize(uw * k, (uh or uw) * k) end
    end
    -- the game's own parts, grey: where the game puts them (they can't be moved)
    local function Square(ux, uy, s, tex, round)
        local t = area:CreateTexture(nil, "BORDER")
        t:SetTexture(tex)
        if not round then t:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
        if t.SetDesaturated then t:SetDesaturated(true) end
        t:SetAlpha(0.45)
        At(t, ux, uy, s)
        return t
    end
    local function Label(text, ux, uy, justify)
        local fs = area:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        fs:SetText(text)
        fs:ClearAllPoints()
        fs:SetPoint(justify or "CENTER", area, "BOTTOMLEFT", OX + ux * k, OY + uy * k)
        return fs
    end
    local hw, hh = PL.BAR_W / 2, PL.BAR_H / 2
    local barBg = area:CreateTexture(nil, "BORDER")
    barBg:SetColorTexture(0.17, 0.06, 0.05, 0.9)
    At(barBg, 0, 0, PL.BAR_W, PL.BAR_H)
    local bar = area:CreateTexture(nil, "ARTWORK")
    bar:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
    bar:SetVertexColor(0.75, 0.2, 0.15, 0.85)
    At(bar, -hw + PL.BAR_W * 0.35, 0, PL.BAR_W * 0.7, PL.BAR_H)
    local castY = -hh - PL.CAST_GAP - PL.CAST_H / 2
    local cast = area:CreateTexture(nil, "BORDER")
    cast:SetColorTexture(0.55, 0.42, 0.15, 0.55)
    At(cast, 6, castY, PL.BAR_W - 12, PL.CAST_H)
    Square(-hw + 6, castY, PL.CAST_H, "Interface\\Icons\\Spell_Holy_FlashHeal")
    local castLabel = area:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")   -- (named: the combo points go by it)
    castLabel:SetText("Their cast bar, while they cast")
    castLabel:SetPoint("CENTER", cast, "CENTER", 0, 0)
    area.cast, area.castLabel = cast, castLabel
    local name = area:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetText("Enemy player")
    name:SetAlpha(0.6)
    name:SetPoint("BOTTOMLEFT", area, "BOTTOMLEFT", OX - hw * k, OY + (hh + 2) * k)
    local deb = { "Ability_Warrior_Sunder", "Ability_ShockWave", "Ability_Rogue_Rupture" }
    for i, t in ipairs(deb) do Square(-hw + 12.5 + (i - 1) * 25, hh + 14 + 12.5, 24, "Interface\\Icons\\" .. t) end
    Label("your debuffs on them", -hw + 80, hh + 26.5, "LEFT")
    local gameBuffs = { Square(-hw - 47 - 12.5, 0, 24, "Interface\\Icons\\Spell_Nature_Regeneration"),
        Square(-hw - 47 - 37.5, 0, 24, "Interface\\Icons\\Spell_Holy_MagicalSentry"),
        Label("the game's buffs (2 at most)", -hw - 72, -19) }
    Square(-hw - 11, 0, 20, "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1", true)
    -- a line it snapped to, while dragging
    local vline, hline = area:CreateTexture(nil, "OVERLAY"), area:CreateTexture(nil, "OVERLAY")
    Accent(vline, 0.6); Accent(hline, 0.6)
    vline:SetSize(1, H); hline:SetSize(w, 1)
    vline:Hide(); hline:Hide()
    local status = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    status:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 2, -6)
    status:SetWidth(w)
    status:SetJustifyH("LEFT")
    local HELP = AC .. "Drag|r a group where you want it and " .. AC .. "scroll|r on it to resize. "
        .. AC .. "Right-click|r for a glow, its colour and which way it grows. Grey ones are the game's own and stay where the game puts them."
    status:SetText(HELP)

    local groups = {}
    local GROW = { l = "grows to the left", r = "grows to the right", c = "grows from the middle" }
    local function Say(g)
        local L = g.L
        status:SetText((AC .. "%s|r, %d px%s. Drag to move, scroll to resize, right-click for more.")
            :format(PL.NAMES[g.name], L.s, PL.SAMPLE[g.name] > 1 and (", " .. GROW[L.g]) or ""))
    end
    local Paint
    function Paint(g)
        local n = PL.SAMPLE[g.name]
        local L = g.L
        local left, right, bottom, top, rx = PL.Box(L, n)
        At(g, (left + right) / 2, (bottom + top) / 2, right - left, top - bottom)
        local buffs = g.name == "buffs" and PL.BuffSamples() or nil   -- (the big one as big as in the game)
        local outL, outR, outB = 0, 0, 0   -- (how far they reach out of the group's box: there you can take hold of it too)
        for i = 1, n do
            local ic = g.icons[i]
            local off = rx + PL.IconOffset(L.g, i, n, L.s) - (left + right) / 2
            local s, up = L.s, 0
            if buffs then
                local dx
                s, dx, up = PL.BuffSpot(L, buffs, i, n)
                off = rx + dx - (left + right) / 2
                ic.tex:SetTexture(PL.Texture(buffs[i]))
                outL = math.max(outL, s / 2 - off - (right - left) / 2)
                outR = math.max(outR, off + s / 2 - (right - left) / 2)
                outB = math.max(outB, s / 2 - up - (top - bottom) / 2)
            end
            ic:ClearAllPoints()
            ic:SetPoint("CENTER", g, "CENTER", off * k, up * k)
            ic:SetSize(s * k, s * k)
            if g.name == "class" then   -- (a stance on it, as on a warrior)
                PL.StanceIn(ic, "Interface\\Icons\\Ability_Warrior_DefensiveStance", ic.tex, L.s * k)
            end
            local TB = g.name == "top" and ns.TargetBuffs or nil
            local magic = TB ~= nil and i % 2 == 1   -- (the samples a dispel takes: they glow, if so; the others faint with only those)
            PL.Effect(ic, g.name, s * k, g.name == "class", g.name == "class" and WARRIOR or (TB and (TB.Magic() and TOP_MAGIC or TOP_EDGE)) or nil,
                magic and TB.Glow() or nil)
            if TB then ic:SetAlpha((TB.On() and (magic or not TB.Magic())) and 1 or 0.3) end   -- (off: faint)
            if g.name == "cc" then ic:SetAlpha((db() or {}).plateHideCC == true and 0.3 or 1) end   -- (hidden: faint)
            if g.name == "ranged" then ic:SetAlpha((db() or {}).mobRange == false and 0.3 or 1) end   -- (off: faint)
        end
        if buffs and g.SetHitRectInsets then g:SetHitRectInsets(-outL * k, -outR * k, 0, -outB * k) end
        g.box = { left, right, bottom, top }
        if buffs then PL.EditorBuffs = function() if not g.drag then Paint(g) end end end
    end
    local function Others(g)
        local out = {}
        for _, o in ipairs(groups) do
            if o ~= g and o.box then out[#out + 1] = { o.box[1], o.box[2], o.box[3], o.box[4], p = o.L.p } end
        end
        return out
    end
    local function Drag(g)
        local d = g.drag
        if not d then return end
        local cx, cy = GetCursorPosition()
        local sc = area:GetEffectiveScale() or 1
        -- the box follows the mouse (its size stays): kept inside the drawing, snapped to a line near it
        local bx = d.bx + (cx / sc - d.x) / k
        local by = d.by + (cy / sc - d.y) / k
        bx = math.max(-halfW + 2 + d.w / 2, math.min(halfW - 2 - d.w / 2, bx))
        by = math.max(-BOTTOM_U + 2 + d.h / 2, math.min(topU - 2 - d.h / 2, by))
        local others = Others(g)
        local mx, my, lx, ly, ox, oy = PL.Snap({ bx - d.w / 2, bx + d.w / 2, by - d.h / 2, by + d.h / 2 }, others)
        bx, by = bx + mx, by + my
        -- beside or over another group: hung from the same point as it (left / right from its x, over / under from its y)
        local hz = ox and select(2, PL.Parts(others[ox].p)) or nil
        local vt = oy and (PL.Parts(others[oy].p)) or nil
        local L = Copy(g.L)
        g.L = PL.MoveTo(L, PL.SAMPLE[g.name], SpotFor(L.g, L.s, bx - d.w / 2, bx + d.w / 2), by, hz, vt)
        Paint(g)
        vline:SetShown(lx ~= nil); hline:SetShown(ly ~= nil)
        if lx then vline:ClearAllPoints(); vline:SetPoint("CENTER", area, "BOTTOMLEFT", OX + lx * k, H / 2) end
        if ly then hline:ClearAllPoints(); hline:SetPoint("CENTER", area, "BOTTOMLEFT", w / 2, OY + ly * k) end
        Say(g)
    end
    local function Stop(g)
        local d = g.drag
        if not d then return end
        local cx, cy = GetCursorPosition()
        local sc = area:GetEffectiveScale() or 1
        g.drag = nil
        g:SetScript("OnUpdate", nil)
        vline:Hide(); hline:Hide()
        local dx, dy = cx / sc - d.x, cy / sc - d.y
        if dx * dx + dy * dy < 16 then   -- a click (the hand shaking a little with it too): nothing moved
            g.L = d.was
            Paint(g)
            return
        end
        g.drag = d; Drag(g); g.drag = nil
        g.L.m = true
        PL.Set(g.name, g.L)
        g.L = Copy(PL.Get(g.name))   -- (as it's kept)
        Paint(g)
    end
    local function Menu(g)
        local items = {}
        local fx, fc = PL.FxOf(g.name)
        local function pick(field, v, text)
            items[#items + 1] = { (((field == "fx" and fx or fc) == v) and ns.PICK_TICK or ns.PICK_NONE) .. text, function()
                g.L[field] = v
                PL.Set(g.name, g.L); g.L = Copy(PL.Get(g.name)); Paint(g); Say(g)
            end }
        end
        if g.name == "top" then   -- (the game draws them: their look isn't picked; which ones show, is)
            local d = db() or {}
            local function opt(text, on, set)
                items[#items + 1] = { (on and ns.PICK_TICK or ns.PICK_NONE) .. text, function()
                    set(not on)
                    if ns.TargetBuffs then ns.Safe("their buffs", ns.TargetBuffs.Paint) end
                    if ns.UpdatePlates then ns.Safe("nameplate icons", ns.UpdatePlates) end
                    Paint(g); Say(g)
                end }
            end
            opt("Show their buffs on top", d.targetMagic == true, function(v) d.targetMagic = v or nil end)
            opt("Only those that can be dispelled", d.topBuffsMagic == true, function(v) d.topBuffsMagic = v or nil end)
            opt("A glow on those that can be dispelled", d.topBuffsGlow ~= false, function(v) d.topBuffsGlow = v and nil or false end)
            opt("Only on your target", d.topBuffsTarget == true, function(v) d.topBuffsTarget = v or nil end)
            items[#items + 1] = { "IN A ROW, THEN A ROW OVER IT", head = true }
            local per = ns.TargetBuffs and ns.TargetBuffs.PerRow() or 6
            for _, n in ipairs({ 4, 5, 6, 8, 10 }) do
                items[#items + 1] = { ((per == n) and ns.PICK_TICK or ns.PICK_NONE) .. n .. " in a row", function()
                    d.topBuffsRow = n ~= 6 and n or nil
                    if ns.TargetBuffs then ns.Safe("their buffs", ns.TargetBuffs.Paint) end
                    Say(g)
                end }
            end
            items[#items + 1] = { "", head = true }
        elseif g.name ~= "ranged" then   -- (the mark is see-through: an edge round it would be a box)
            items[#items + 1] = { "ROUND THEM", head = true }
            for _, o in ipairs(PL.FX) do pick("fx", o[1], o[2]) end
            items[#items + 1] = { "COLOUR", head = true }
            for _, o in ipairs(PL.FC) do
                if o[1] == "own" then
                    pick("fc", "own", g.name == "class" and "Normal (the class colour)"
                        or ("Normal (" .. PL.OWN_WORD[g.name] .. " edge, gold glow)"))
                else
                    pick("fc", o[1], ("|cff%02x%02x%02x%s|r"):format(o[3] * 255, o[4] * 255, o[5] * 255, o[2]))
                end
            end
            items[#items + 1] = { "", head = true }
        else
            local on = (db() or {}).mobRange ~= false
            items[#items + 1] = { (on and ns.PICK_TICK or ns.PICK_NONE) .. "Mark ranged mobs", function()
                if ns.MobRange then ns.MobRange.Set(not on) else local d = db() if d then d.mobRange = not on end end
                Paint(g); Say(g)
            end }
        end
        if g.name == "cc" then
            local hidden = (db() or {}).plateHideCC == true
            items[#items + 1] = { (hidden and ns.PICK_TICK or ns.PICK_NONE) .. "Hide the game's stun icon", function()
                local d = db()
                if d then d.plateHideCC = (not hidden) or nil end
                if ns.UpdatePlates then ns.Safe("nameplate icons", ns.UpdatePlates) end
                Paint(g); Say(g)
            end }
        end
        local function grow(v, text)
            items[#items + 1] = { ((g.L.g == v) and ns.PICK_TICK or ns.PICK_NONE) .. text, function()
                local n = PL.SAMPLE[g.name]
                local left, right, _, _, _, ry = PL.Box(g.L, n)
                g.L.g = v
                g.L = PL.MoveTo(g.L, 1, SpotFor(v, g.L.s, left, right), ry)
                PL.Set(g.name, g.L); Paint(g); Say(g)
            end }
        end
        if PL.SAMPLE[g.name] > 1 then
            grow("l", "Grows to the left"); grow("c", "Grows from the middle"); grow("r", "Grows to the right")
        end
        items[#items + 1] = { "Back to normal", function()
            PL.Reset(g.name); g.L = Copy(PL.Get(g.name)); Paint(g); Say(g)
        end }
        ns.ShowMenu(g, PL.NAMES[g.name], items)
    end
    for _, gname in ipairs(PL.GROUPS) do
        local g = CreateFrame("Frame", nil, area)
        g.name = gname
        g:SetFrameLevel((area:GetFrameLevel() or 0) + (gname == "ranged" and 6 or 5))   -- (the small mark over the class icon: never on one plate together)
        g:EnableMouse(true)
        if g.EnableMouseWheel then g:EnableMouseWheel(true) end
        g.edge = {}
        for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                                { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
            local line = g:CreateTexture(nil, "OVERLAY")
            Accent(line, 0.35)
            line:SetPoint(side[1], g, side[1], 0, 0)
            line:SetPoint(side[2], g, side[2], 0, 0)
            if side[3] then line:SetHeight(1) else line:SetWidth(1) end
            g.edge[#g.edge + 1] = line
        end
        g.icons = {}
        for i = 1, PL.SAMPLE[gname] do
            local ic = CreateFrame("Frame", nil, g)
            ic.tex = ic:CreateTexture(nil, "ARTWORK")
            ic.tex:SetAllPoints()
            ic.tex:SetTexture(SAMPLE_TEX[gname][i])
            if gname == "class" then
                local c = (CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS.WARRIOR) or { 0, 0.25, 0, 0.25 }
                ic.tex:SetTexCoord(c[1], c[2], c[3], c[4])
            elseif gname == "ranged" then
                ic.tex:SetTexCoord(0, 1, 0, 1)
            else
                ic.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            end
            g.icons[i] = ic
        end
        g:SetScript("OnEnter", function(self)
            for _, l in ipairs(self.edge) do Accent(l, 0.9) end
            Say(self)
        end)
        g:SetScript("OnLeave", function(self)
            for _, l in ipairs(self.edge) do Accent(l, 0.35) end
            if not self.drag then status:SetText(HELP) end
        end)
        g:SetScript("OnMouseDown", function(self, button)
            if button ~= "LeftButton" then return end
            local cx, cy = GetCursorPosition()
            local sc = area:GetEffectiveScale() or 1
            local left, right, bottom, top = PL.Box(self.L, PL.SAMPLE[self.name])
            self.drag = { x = cx / sc, y = cy / sc, bx = (left + right) / 2, by = (bottom + top) / 2,
                w = right - left, h = top - bottom, was = Copy(self.L) }
            self:SetScript("OnUpdate", Drag)
        end)
        g:SetScript("OnMouseUp", function(self, button)
            if button == "RightButton" then Menu(self) return end
            Stop(self)
        end)
        g:SetScript("OnHide", Stop)
        g:SetScript("OnMouseWheel", function(self, delta)
            local lo, hi = PL.SizeRange(self.name)
            local s = math.max(lo, math.min(hi, self.L.s + (delta > 0 and 2 or -2)))
            if s == self.L.s then return end
            self.L.s = s
            self.L.m = true   -- (yours now: the game's stun icon moved to it too)
            PL.Set(self.name, self.L)
            Paint(self); Say(self)
        end)
        groups[#groups + 1] = g
    end
    -- WatchX's combo points (a rogue's, a druid's): the strip on your target's plate, dragged by their cast bar – below
    -- the bar it moves down under the cast while they cast; put clear of it (under it, over the bar) it stays
    local combo = CreateFrame("Frame", nil, area)
    combo:SetFrameLevel((area:GetFrameLevel() or 0) + 4)
    combo:EnableMouse(true)
    combo.bg = combo:CreateTexture(nil, "BACKGROUND")
    combo.bg:SetAllPoints()
    combo.bg:SetColorTexture(0, 0, 0, 0.7)
    combo.parts, combo.edge = {}, {}
    for i = 1, 5 do combo.parts[i] = combo:CreateTexture(nil, "ARTWORK") end
    for _, side in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                            { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local line = combo:CreateTexture(nil, "OVERLAY")
        Accent(line, 0.35)
        line:SetPoint(side[1], combo, side[1], 0, 0)
        line:SetPoint(side[2], combo, side[2], 0, 0)
        if side[3] then line:SetHeight(1) else line:SetWidth(1) end
        combo.edge[#combo.edge + 1] = line
    end
    local function ComboClass()
        local _, c = UnitClass("player")
        c = Plain(c)
        return c == "ROGUE" or c == "DRUID"
    end
    local function PaintCombo(d)
        d = d or db() or {}
        local l, r, b, t = PL.ComboBox(d)
        At(combo, (l + r) / 2, (b + t) / 2, r - l, t - b)
        local inset, sep = 1.5, 1.5
        local pw = ((r - l) - inset * 2 - sep * 4) / 5
        for i, part in ipairs(combo.parts) do
            local c = ns.ComboColor and ns.ComboColor(i) or { 1, 0.8, 0.1 }
            part:SetColorTexture(c[1], c[2], c[3], 1)
            part:ClearAllPoints()
            part:SetPoint("TOPLEFT", combo, "TOPLEFT", (inset + (i - 1) * (pw + sep)) * k, -inset * k)
            part:SetSize(pw * k, (t - b - inset * 2) * k)
        end
        combo:SetAlpha(d.plateCombo == false and 0.3 or 1)   -- (switched off: faint)
        combo.box = { l, r, b, t }
        combo:SetShown(ComboClass())
    end
    local function SayCombo()
        local d = db() or {}
        status:SetText(AC .. "Combo points|r " .. (d.plateComboWhere == "over" and "above the name"
            or (PL.ComboInCast(d) and "below the bar, moving under their cast bar while they cast" or "clear of their cast bar, so they stay put"))
            .. ". Drag to move, right-click for more.")
    end
    -- dragged: a whole unit at a time, near a line it snaps to – right under the bar (where it goes), under the cast
    -- bar, in the middle
    local function ComboDrag(self)
        local dr = self.drag
        if not dr then return end
        local cx, cy = GetCursorPosition()
        local sc = area:GetEffectiveScale() or 1
        local d = db() or {}
        local over = d.plateComboWhere == "over"
        local x = dr.x0 + (cx / sc - dr.cx) / k
        local y = dr.y0 + (cy / sc - dr.cy) / k
        local base = over and (hh + PL.COMBO_OVER + PL.COMBO_H) or (-hh - PL.COMBO_UNDER)   -- (its top at y 0)
        local lines = { 0, -(PL.CAST_GAP + PL.CAST_H) }   -- (its top right under the bar; right under the cast bar)
        if over then lines = { 0 } end
        local snapY
        for _, ly in ipairs(lines) do
            if math.abs(y - ly) <= SNAP and (not snapY or math.abs(y - ly) < math.abs(y - snapY)) then snapY = ly end
        end
        y = snapY or y
        if math.abs(x) <= SNAP then x = 0 end
        x = math.max(-PL.COMBO_MAX, math.min(PL.COMBO_MAX, math.floor(x + 0.5)))
        y = math.max(-PL.COMBO_MAX, math.min(PL.COMBO_MAX, math.floor(y + 0.5)))
        d.plateComboX = x ~= 0 and x or nil
        d.plateComboY = y ~= 0 and y or nil
        PaintCombo(d)
        vline:SetShown(x == 0); hline:SetShown(snapY ~= nil)
        if x == 0 then vline:ClearAllPoints(); vline:SetPoint("CENTER", area, "BOTTOMLEFT", OX, H / 2) end
        if snapY then hline:ClearAllPoints(); hline:SetPoint("CENTER", area, "BOTTOMLEFT", w / 2, OY + (base + snapY) * k) end
        SayCombo()
    end
    local function ComboShow()   -- (on your target for a moment, if there is one – where they now go)
        if ns.UpdateCombo then ns.Safe("combo points", ns.UpdateCombo) end
        if ns.ComboPeek and UnitExists("target") then ns.ComboPeek() end
    end
    combo:SetScript("OnEnter", function(self)
        for _, l in ipairs(self.edge) do Accent(l, 0.9) end
        SayCombo()
    end)
    combo:SetScript("OnLeave", function(self)
        for _, l in ipairs(self.edge) do Accent(l, 0.35) end
        if not self.drag then status:SetText(HELP) end
    end)
    combo:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        local cx, cy = GetCursorPosition()
        local sc = area:GetEffectiveScale() or 1
        local d = db() or {}
        self.drag = { cx = cx / sc, cy = cy / sc, x0 = tonumber(d.plateComboX) or 0, y0 = tonumber(d.plateComboY) or 0,
            was = { d.plateComboX, d.plateComboY } }
        self:SetScript("OnUpdate", ComboDrag)
    end)
    local function ComboStop(self)
        local dr = self.drag
        if not dr then return end
        local cx, cy = GetCursorPosition()
        local sc = area:GetEffectiveScale() or 1
        self:SetScript("OnUpdate", nil)
        local dx, dy = cx / sc - dr.cx, cy / sc - dr.cy
        if dx * dx + dy * dy < 16 then   -- a click (a little shake with it): nothing moved
            self.drag = nil
            local d = db()
            if d then d.plateComboX, d.plateComboY = dr.was[1], dr.was[2] end
            PaintCombo()
            vline:Hide(); hline:Hide()
            return
        end
        ComboDrag(self)
        self.drag = nil
        vline:Hide(); hline:Hide()
        ComboShow()
    end
    combo:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            local d = db() or {}
            local over = d.plateComboWhere == "over"
            local function set(fn) return function() local dd = db() if dd then fn(dd) end PaintCombo(); SayCombo(); ComboShow() end end
            ns.ShowMenu(self, "Combo points", {
                { (d.plateCombo ~= false and ns.PICK_TICK or ns.PICK_NONE) .. "On your target's nameplate",
                    set(function(dd) dd.plateCombo = (dd.plateCombo == false) and nil or false end) },
                { "", head = true },
                { ((not over) and ns.PICK_TICK or ns.PICK_NONE) .. "Below the bar", set(function(dd) dd.plateComboWhere = nil end) },
                { (over and ns.PICK_TICK or ns.PICK_NONE) .. "Above the name", set(function(dd) dd.plateComboWhere = "over" end) },
                { "Back to normal", set(function(dd) dd.plateComboWhere, dd.plateComboX, dd.plateComboY = nil, nil, nil end) },
            })
            return
        end
        ComboStop(self)
    end)
    combo:SetScript("OnHide", ComboStop)
    area.combo = combo
    local function Refresh()
        for _, g in ipairs(groups) do g.L = Copy(PL.Get(g.name)); Paint(g) end
        PaintCombo()
    end
    Refresh()
    -- their buffs on top switched, or the game's own hidden: its group lit or faint, the game's two there or gone
    function PL.EditorTop()
        local TB = ns.TargetBuffs
        local game = not (TB and TB.HidesGame()) and (db() or {}).plateHideBuffs ~= true
        for _, x in ipairs(gameBuffs) do x:SetShown(game) end
        for _, g in ipairs(groups) do if g.name == "top" and g.L then Paint(g) end end
    end
    PL.EditorTop()
    area.groups, area.Refresh, area.status = groups, Refresh, status
    -- under it: try it on your target, and all of them back to normal (rows with the button on the right)
    local ry = y - H - math.max(44, 6 + (ns.TextH(area.status) or 30) + 12)   -- (the help's lines above it)
    local right, _, rowH, cy = ns.CtrlRow(parent, x - 4, ry, "Test", "Shows examples on your target's nameplate for 20 seconds", 160)
    local test = K.Button(parent, "Test on your target", 160, 26, function() if ns.PlateDemo then ns.PlateDemo() end end)
    test:SetPoint("TOPRIGHT", parent, "TOPLEFT", right, cy)
    ry = ry - rowH
    right, _, rowH, cy = ns.CtrlRow(parent, x - 4, ry, "Start over", "Every group back where it started", 160)
    local reset = K.Button(parent, "All back to normal", 160, 26, function() PL.ResetAll(); Refresh() end)
    reset:SetPoint("TOPRIGHT", parent, "TOPLEFT", right, cy)
    ry = ry - rowH
    area.test, area.reset = test, reset
    return y - ry + 4, Refresh
end

-- Which buffs: every one WatchX knows, by class (a click on a class: all of it on or off). Returns its height and a
-- function that ticks them as they are.
function PL.BuildChooser(parent, x, y)
    local refresh, COLS, COLW = {}, 3, 192
    local y0 = y
    local function paintAll()
        for _, fn in ipairs(refresh) do fn() end
        if PL.EditorBuffs then ns.Safe("nameplate editor", PL.EditorBuffs) end   -- (its samples: big or not)
    end
    for _, g in ipairs(PL.BUFFS) do
        local cls, names = g[1], g[2]
        local head = CreateFrame("Button", nil, parent)
        head:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 4, y)
        head:SetSize(220, 18)
        local ht = head:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        ht:SetPoint("LEFT", head, "LEFT", 0, 0)
        if cls == "OTHER" then
            ht:SetText("Racials")
        else
            ht:SetText((LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[cls]) or cls)
            local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
            if c then ht:SetTextColor(c.r, c.g, c.b) end
        end
        head:SetScript("OnClick", function()
            local any = false
            for _, n in ipairs(names) do if PL.Wanted(n) then any = true end end
            for _, n in ipairs(names) do PL.SetWanted(n, not any) end
            paintAll()
        end)
        head:SetScript("OnEnter", function(self) ns.Kit.Tip(self, ht:GetText(), "Click to turn all of these off, or back on when they're all off") end)
        head:SetScript("OnLeave", GameTooltip_Hide)
        y = y - 20
        for i, n in ipairs(names) do
            local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
            local cb = ns.CheckBox(parent)
            cb:SetPoint("TOPLEFT", parent, "TOPLEFT", x + col * COLW, y - row * 22)
            local t = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            t:SetPoint("LEFT", cb, "RIGHT", 2, 0)
            t:SetText(n)
            cb:SetScript("OnClick", function(self) PL.SetWanted(n, self:GetChecked() and true or false); paintAll() end)
            -- BIG by its name: gold when it's shown bigger, grey when not
            local big = CreateFrame("Button", nil, parent)
            big:SetSize(26, 18)
            big:SetPoint("LEFT", t, "RIGHT", 4, 0)
            local bt = big:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            bt:SetPoint("CENTER")
            bt:SetText("BIG")
            local function paintBig()
                if PL.Big(n) then bt:SetTextColor(1, 0.82, 0) else bt:SetTextColor(0.4, 0.4, 0.4) end
            end
            big:SetScript("OnClick", function() PL.SetBig(n, not PL.Big(n)); paintAll() end)
            big:SetScript("OnEnter", function(self) ns.Kit.Tip(self, n, "Click to show it bigger than the others, or normal again") end)
            big:SetScript("OnLeave", GameTooltip_Hide)
            refresh[#refresh + 1] = paintBig
            refresh[#refresh + 1] = function() cb:SetChecked(PL.Wanted(n)) end
            PL.boxes = PL.boxes or {}
            PL.boxes[n] = cb
        end
        y = y - math.ceil(#names / COLS) * 22 - 6
    end
    paintAll()
    return y0 - y, paintAll
end
