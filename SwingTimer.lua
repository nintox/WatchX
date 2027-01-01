-- WatchX – Swing timer & wand timer (Settings > WatchX > MORE)
-- Thin bars mid-screen: your melee swing (and the off hand's when you dual-wield), and your wand (Shoot) or a
-- hunter's Auto Shot. Forever's client says when each of your swings goes and how long the next takes (PLAYER_SWING:
-- main hand, off hand, ranged – haste, parries and all): the bars run on that, exact. Until it has said so once (or
-- on a client without it) they're worked out: the melee bar starts with your auto-attack and runs at your attack
-- speed (haste, parries; Heroic Strike / Cleave / Maul / Raptor Strike and a finished cast set it right again), and
-- each wand shot / Auto Shot is a cast the game tells us about. The game's own swing bar can be hidden meanwhile.
-- The fill slides by the game's own animation (no Lua each frame); the seconds left are written 10 times a second
-- while a bar runs. Unlocked: drag it, wheel: size. /wx swing: a test.
-- An attack that waits for your next swing (Heroic Strike, Cleave, Maul, Raptor Strike): the main hand's bar takes its
-- name and a colour of its own until it goes, or you take it back.

local _, ns = ...
local K = ns.Kit
local Backdrop, Button, ClampScale, EDGE, FlatButton = K.Backdrop, K.PanelButton, K.ClampScale, K.EDGE, K.Button
local LoadPoint, MakeLabel, Pct, Rescale, SavePoint = K.LoadPoint, K.MakeLabel, K.Pct, K.Rescale, K.SavePoint
local Tip = K.Tip
local db = function() return ns.db end

local BAR_W, BAR_H, GAP = 220, 14, 3
local CW = BAR_W - 4   -- the inside: the fill's room
local NEXT_SWING = { ["Heroic Strike"] = true, ["Cleave"] = true, ["Maul"] = true, ["Raptor Strike"] = true }
local SHOTS = { [5019] = "Wand", [75] = "Auto Shot" }
local SHOT_NAMES = { ["Shoot"] = "Wand", ["Auto Shot"] = "Auto Shot" }
local COLORS = { mh = { 1, 0.74, 0.18 }, oh = { 0.92, 0.48, 0.12 }, Wand = { 0.68, 0.48, 1 },
    ["Auto Shot"] = { 0.4, 0.86, 0.35 }, ["Heroic Strike"] = { 1, 0.22, 0.16 }, ["Cleave"] = { 0.96, 0.32, 0.78 },
    ["Maul"] = { 0.26, 0.66, 1 }, ["Raptor Strike"] = { 0.16, 0.84, 0.7 }, queued = { 0.88, 0.88, 0.92 } }
-- the attacks that wait for your next swing: every rank (the game is asked about each: is it the one waiting?)
local QUEUE = {
    { key = "Heroic Strike", class = "WARRIOR", ids = { 78, 284, 285, 1608, 11564, 11565, 11566, 11567, 25286 } },
    { key = "Cleave", class = "WARRIOR", ids = { 845, 7369, 11608, 11609, 20569 } },
    { key = "Maul", class = "DRUID", ids = { 6807, 6808, 6809, 8972, 9745, 9880, 9881 } },
    { key = "Raptor Strike", class = "HUNTER", ids = { 2973, 14260, 14261, 14262, 14263, 14264, 14265, 14266 } },
}
local box, label, bars, ticker
local autoOn, repeatOn, demo, previewing = false, false, nil, false
local casts, nCasts = {}, 0   -- the casts with a cast time (by castGUID): finishing one starts the swing over
local Done, Layout, Tick, BlizzBar, Requeue
local known = {}   -- the last speeds read plainly (in a fight the game may hide them)
local shotKind, shotAt = (select(2, UnitClass("player")) == "HUNTER") and "Auto Shot" or "Wand", 0
local native = { melee = false, ranged = false }   -- the game has told us a swing (PLAYER_SWING): no guessing
-- /wx swing why: what the game said lately – kept as it came (a ring of 14, its tables used again), written out
-- only when asked: nothing made on each swing
local Plain = ns.Plain   -- (a hidden value -> nil)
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
-- the swings timed: for the swing timer's own bar, the cast bar (Settings > Cast bar: Swings) or both
local function MeleeOn() return SwingOn() or (ns.CastSwingOn and ns.CastSwingOn()) or false end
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
-- The attack waiting for your next swing. Any other one your spellbook has (its text says "Next melee", in the game's
-- own words) counts too, in one colour for them all; the spellbook is read out of a fight, each spell once.
local queued, queuedId, queueHidden, dual = nil, nil, false, false
local others, looked = { key = "queued", ids = {} }, {}
local function FindOthers()
    local SB, TI = C_SpellBook, C_TooltipInfo
    if not (SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo and TI and TI.GetSpellByID) then return end
    if InCombatLockdown() then return end
    if not next(looked) then for _, q in ipairs(QUEUE) do for _, id in ipairs(q.ids) do looked[id] = true end end end
    local words = type(SPELL_ON_NEXT_SWING) == "string" and SPELL_ON_NEXT_SWING or "Next melee"
    local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
    local okN, lines = pcall(SB.GetNumSpellBookSkillLines)
    for line = 1, okN and tonumber(Plain(lines)) or 0 do
        local okL, li = pcall(SB.GetSpellBookSkillLineInfo, line)
        if okL and type(li) == "table" then
            local off, num = tonumber(Plain(li.itemIndexOffset)) or 0, tonumber(Plain(li.numSpellBookItems)) or 0
            for i = off + 1, off + math.min(num, 500) do
                local okI, info = pcall(SB.GetSpellBookItemInfo, i, bank)
                local id = okI and type(info) == "table" and Plain(info.isPassive) ~= true and tonumber(Plain(info.spellID))
                if id and not looked[id] then
                    looked[id] = true
                    local okT, data = pcall(TI.GetSpellByID, id)
                    for _, l in ipairs(okT and type(data) == "table" and type(data.lines) == "table" and data.lines or {}) do
                        if type(l) == "table" and (Plain(l.leftText) == words or Plain(l.rightText) == words) then
                            others.ids[#others.ids + 1] = id
                            break
                        end
                    end
                end
            end
        end
    end
end
local MELEE = { WARRIOR = true, DRUID = true, HUNTER = true, PALADIN = true, ROGUE = true, SHAMAN = true }
local findSoon = false
local function FindSoon()   -- (many spells learned at once: one look)
    if findSoon or not MELEE[select(2, UnitClass("player")) or ""] then return end
    findSoon = true
    C_Timer.After(2, function() findSoon = false; ns.Safe("swing timer", FindOthers) end)
end
-- which one waits now: its entry and its rank's spell; nil: none (or switched off)
local function AskQueue()
    if demo then return demo.queued, demo.queued and demo.queued.ids[1] end
    if not (db() and db().swingQueue ~= false) or not MeleeOn() then return nil end
    local ask = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
    if type(ask) ~= "function" then return nil end
    local _, class = UnitClass("player")
    queueHidden = false
    local function Waits(q)
        for _, id in ipairs(q.ids) do
            local ok, v = pcall(ask, id)
            if ok and v ~= nil and Plain(v) == nil then queueHidden = true end   -- (the game won't say: /wx swing why does)
            v = ok and Plain(v)
            if v == true or v == 1 then return id end
        end
    end
    for _, q in ipairs(QUEUE) do
        local id = q.class == class and Waits(q)
        if id then return q, id end
    end
    local id = Waits(others)
    if id then return others, id end
end
-- the main hand's bar: what it's called and its colour
local function MainName()
    if queued then return SpellName(queuedId) or queued.key, queued.key end
    return dual and "Main hand" or "Swing", "mh"
end
function Requeue()
    local q, id = AskQueue()
    if q == queued and id == queuedId then return end
    queued, queuedId = q, id
    if bars then Paint(bars[1], MainName()) end
    if ns.CastSwingQueue then ns.CastSwingQueue() end
end
-- for the cast bar (Swings in it): the waiting attack's name, icon and colour; nil: none
function ns.SwingQueued()
    if not queued then return nil end
    local ok, tex = pcall(C_Spell and C_Spell.GetSpellTexture or GetSpellTexture, queuedId)
    return (MainName()), ok and Plain(tex) or nil, Color(queued.key)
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
    box:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    box:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        SavePoint(self, "swingPoint")
    end)
    box:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, "swingScale", delta)
        SavePoint(self, "swingPoint")
        if label then label:Set(self, "|cffffd100Swing & wand timer|r · drag to move · wheel: size · right-click: hide a bar (" .. Pct(self:GetScale()) .. ")") end
    end)
    -- unlocked, right-click: hide (or show) the swing bar or the wand bar – a caster may want only the wand's;
    -- a click: its settings
    box:SetScript("OnMouseDown", function(self) ns.MoveDown(self) end)
    box:SetScript("OnMouseUp", function(self, button)
        if not ns.IsMoving() then return end
        if button == "LeftButton" then if ns.MoveClicked(self) then ns.OpenSwingSettings() end return end
        if button ~= "RightButton" then return end
        ns.ShowMenu(self, "Swing & wand timer", {
            { "Centre on screen  |cff9d9282(same height)|r", function() ns.CenterOne(self) end },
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
    if queued then Requeue() end   -- (it went, or you took it back)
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
        if b.fadeToken ~= token or b.ends or (b.example and (ns.IsMoving() or previewing)) then return end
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
    if b.key == "r" and WandOn() or b.key ~= "r" and SwingOn() then b:Show() end   -- (its own bar off: timed still, for the cast bar)
    Layout()
    if left <= 0 then Done(b) return end
    if b.key == "r" and ns.CastWandShot then ns.CastWandShot(shotKind, total, left) end
    if b.key == "mh" and ns.CastSwingShot then ns.CastSwingShot(total, left) end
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
        if autoOn and MeleeOn() and native.melee then Tick() return end   -- full: the game says when it swings
        local mh, oh = Speeds()
        local s = b.key == "mh" and mh or (OffOn() and SwingOn() and oh)
        if autoOn and s and MeleeOn() then Run(b, s, s) return end   -- still attacking: the next swing
    elseif ShotsOn() and Repeating() then
        if native.ranged then Tick() return end
        local s = RangedSpeed()   -- still shooting: the next shot (each shot the game shows sets it right)
        if s then Run(b, s, s) return end
    end
    Tick()
    Fade(b)
end

local function Names(oh)
    dual = oh and true or false
    Paint(bars[1], MainName())
    Paint(bars[2], "Off hand", "oh")
end
-- the auto-attack started: a swing now (unless the last one's time isn't up yet – then that one goes first)
local function StartSwing()
    if not MeleeOn() then return end
    Build()
    local mh, oh = Speeds()
    if not (OffOn() and SwingOn()) then oh = nil end   -- (the off hand: on its own bar only)
    Names(oh)
    if native.melee and not demo then return end   -- (the game's PLAYER_SWING starts the bars – a test's made-up ones run here)
    if mh and not bars[1].ends then Run(bars[1], mh, mh) end
    if oh and not bars[2].ends then Run(bars[2], oh, oh) end
end
-- a swing went now (Heroic Strike …), or a cast finished (both hands start over)
local function Swung(both)
    if not (MeleeOn() and bars) or native.melee then return end
    local mh, oh = Speeds()
    if not (OffOn() and SwingOn()) then oh = nil end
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
    if native.ranged and not demo then return end   -- (just its name: the game's PLAYER_SWING runs the bar – not in a test)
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
    if not (autoOn and MeleeOn() and bars) then return end
    if not (OffOn() and SwingOn()) then o = nil end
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
    if demo then   -- (the test: the real word on attacking and shooting kept for after it)
        if e == "PLAYER_ENTER_COMBAT" then demo.auto = true elseif e == "PLAYER_LEAVE_COMBAT" then demo.auto = false
        elseif e == "START_AUTOREPEAT_SPELL" then demo.rep = true elseif e == "STOP_AUTOREPEAT_SPELL" then demo.rep = false end
        return
    end
    if e == "PLAYER_SWING" then
        -- the game: a swing went, the next in dur seconds (0 main hand, 1 off hand, 2 ranged)
        local dur, kind = Plain(unit), Plain(a2)
        if type(dur) ~= "number" or dur <= 0 or dur ~= dur or dur == math.huge then return end
        if kind == 0 or kind == 1 then   -- (a swing that went: you're in melee of who you hit – the range box)
            ns.meleeSwing = { at = GetTime(), dur = dur, guid = UnitGUID and Plain(UnitGUID("target")) }
            if not MeleeOn() or (kind == 1 and not (OffOn() and SwingOn())) then return end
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
    elseif e == "CURRENT_SPELL_CAST_CHANGED" then
        Requeue()
        return
    elseif e == "SPELLS_CHANGED" then
        FindSoon()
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
        Requeue()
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
                     "PLAYER_REGEN_ENABLED", "CURRENT_SPELL_CAST_CHANGED", "SPELLS_CHANGED" }) do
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
    local want = (d.swingTimer ~= false or d.wandTimer ~= false or (ns.CastWandOn and ns.CastWandOn())
        or (ns.CastSwingOn and ns.CastSwingOn()))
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
        return ("%.1f  SWING, %s, %s."):format(r[1] % 1000,
            b == 0 and "main hand" or b == 1 and "off hand" or b == 2 and "ranged" or ("hand " .. tostring(b or "hidden")),
            (a ~= nil and a ~= "hidden") and ("the next in " .. tostring(a) .. " s") or "the time hidden")
    end
    local id = c ~= nil and c or ""
    return ("%.1f  %s"):format(r[1] % 1000, e:gsub("^UNIT_SPELLCAST_", ""):gsub("^PLAYER_", "")
        .. (id ~= "" and (", " .. tostring(id) .. (type(c) == "number" and (" " .. tostring(SpellName(c) or "")) or "")) or "") .. ".")
end
-- /wx swing why: what the game told the timer lately
function ns.SwingWhy()
    local P = ns.Print or print
    local function plain(v) return v == nil and "none" or (issecretvalue and issecretvalue(v)) and "hidden" or tostring(v) end
    local okA, mh, oh = pcall(UnitAttackSpeed, "player")
    local okR, r = pcall(UnitRangedDamage, "player")
    P(("Swing timer is %s and Wand timer is %s."):format(SwingOn() and "on" or "|cffff6060off|r", WandOn() and "on" or "|cffff6060off|r")
        .. ((ns.CastSwingOn and ns.CastSwingOn()) and " Your swings show in the cast bar." or ""))
    P(("Speeds now: main hand %s, off hand %s, ranged %s. The last ones read plainly: %s, %s and %s."):format(okA and plain(mh) or "?",
        okA and plain(oh) or "?", okR and plain(r) or "?", tostring(known.mh), tostring(known.oh), tostring(known.r)))
    P(("Your weapons' own speed: main hand %s, off hand %s."):format(tostring(WeaponSpeed(16)), tostring(WeaponSpeed(17))))
    P(("You're %s and %s."):format(autoOn and "attacking" or "not attacking", Repeating() and "shooting" or "not shooting"))
    P(("Exact swings from the game: melee %s, ranged %s. The game's own swing bar (showSwingTimer) is %s."):format(
        native.melee and "|cff40ff40yes|r" or "not yet", native.ranged and "|cff40ff40yes|r" or "not yet",
        tostring(GetCVar and GetCVar("showSwingTimer") or "none")))
    P("Waiting for your next swing: " .. (queued and (MainName()) or queueHidden and "hidden by the game" or "nothing") .. ".")
    P("Lately, newest first:")
    for i = 0, #log - 1 do P("  " .. NoteText(log[(logAt - 1 - i) % #log + 1])) end
    if #log == 0 then P("  Nothing yet. Attack or shoot something, then type /wx swing why again.") end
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
        local shown = i == 3 and WandOn() or i == 1 and SwingOn() or i == 2 and SwingOn() and OffOn()
        if not shown and (i == 3 and ShotsOn() or i == 1 and MeleeOn()) then
            b:Hide()   -- (its own bar off; timed still, for the cast bar)
        elseif not shown then
            if b.timer then b.timer:Cancel(); b.timer = nil end
            if b.ag then b.ag:Stop() end
            b.ends, b.example = nil, nil
            b:Hide()
        end
    end
    Requeue()
    if ns.IsMoving() or previewing then ns.SwingExamples(true, previewing) end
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
    elseif ns.IsMoving() then ns.SwingExamples(true) else ns.SwingExamples(false) end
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
    sub:SetText("Your next melee swing and wand shot. While they're on, this page shows a preview")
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
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 108)
        local function get() return tonumber(db()[key]) or default end
        local st = ns.Stepper(page, function(d)
            local v = math.max(lo, math.min(hi, get() + d * step))
            db()[key] = math.floor(v * 100 + 0.5) / 100
            if key == "swingScale" and box then box:SetScale(ClampScale(db().swingScale)) end
            changed()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() st.val:SetText(fmt(get())) end
        y = y - rowH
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
        local b = ns.Swatch(page, 26)
        b:SetPoint("TOPLEFT", page, "TOPLEFT", x + 92, y - 2)
        b:SetScript("OnClick", function() Pick(key) end)
        b:SetScript("OnEnter", function(self) Tip(self, label, "Click to pick a colour") end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        local lab = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        lab:SetPoint("TOPLEFT", page, "TOPLEFT", x, y - 8)
        lab:SetText(label)
        refresh[#refresh + 1] = function() local c = Color(key); b:Paint(c[1], c[2], c[3]) end
    end

    heading("SHOW")
    check("Swing timer", "A bar for your next melee swing. Or turn on Swings on the Cast bar page", "swingTimer", true)
    check("Off-hand bar", "A second bar for the off hand when you dual-wield", "swingOffhand", true)
    check("Wand timer", "Your next wand shot (or Auto Shot) on its own bar. Or turn on Wand shots on the Cast bar page", "wandTimer", true)
    check("Hide the game's swing bar", "Only while WatchX's swing or wand bars are on. Turn them off and the game's comes back", "swingHideBlizz", true)
    heading("ON THE BARS")
    check("Names on the bars", "Swing, Main hand, Off hand or Wand on each bar", "swingNames", true)
    check("Seconds left on the bars", nil, "swingTime", true)
    check("Attacks waiting for your swing", "Heroic Strike, Cleave, Maul or Raptor Strike: the bar takes its name and colour until it goes off", "swingQueue", true)
    heading("LOOK")
    do local fn, h = ns.BarFontRow(page, L + 4, CTRL, y); refresh[#refresh + 1] = fn; y = y - h end   -- (one font for all the bars)
    do
        local NAMES = { gold = "Gold", thin = "Thin", none = "None" }
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Frame", "The edge round the bars", 180)
        local b = FlatButton(page, "", 180, 26)
        b:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        ns.PickButton(b, "Frame", { { "gold", NAMES.gold }, { "thin", NAMES.thin }, { "none", NAMES.none } }, FrameStyle, function(v) db().swingFrame = v; changed() end)
        refresh[#refresh + 1] = function() b.Paint() end
        y = y - rowH
    end
    check("Flat colour", "A plain fill instead of the game's shiny bar", "swingFlat", false)
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Colours", "Click one below to pick it", 130)
        local reset = Button(page, "Normal colours", 130, 26, function() db().swingColors = nil; changed() end)
        reset:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end
    swatch("Main hand", "mh", L); swatch("Off hand", "oh", L + 150); swatch("Wand", "Wand", L + 300)
    swatch("Auto Shot", "Auto Shot", L + 450); y = y - 38
    swatch("Heroic Strike", "Heroic Strike", L); swatch("Cleave", "Cleave", L + 150); swatch("Maul", "Maul", L + 300)
    swatch("Raptor Strike", "Raptor Strike", L + 450); y = y - 38
    heading("SIZE")
    stepper("Width", "100 to 400", "swingWidth", 220, 20, 100, 400, function(v) return tostring(math.floor(v)) end)
    stepper("Height", "8 to 30", "swingHeight", 14, 2, 8, 30, function(v) return tostring(math.floor(v)) end)
    stepper("Size", "Or scroll on it while bars are unlocked", "swingScale", 1, 0.1, 0.6, 3, function(v) return Pct(v) end)
    do
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Test",
            "Plays 12 seconds of swings and wand shots. Move them with Unlock bars at the top", 90)
        local test = Button(page, "Test", 90, 26, function() ns.SwingDemo() end)
        test:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        y = y - rowH
    end
    heading("HOW IT KNOWS")
    local help = page:CreateFontString(nil, "OVERLAY")
    help:SetFontObject(ns.FontObj("GameFontHighlight"))   -- (Inter now: its height right as it's measured)
    help.wxFont = true
    help:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
    help:SetWidth(592)
    help:SetJustifyH("LEFT")
    help:SetSpacing(4)
    help:SetText(table.concat({
        "WoW Forever tells addons when each of your swings and shots goes off and how long the next one takes, "
            .. "with haste and parries counted. The bars run on that, so they're exact. The game's own swing bar "
            .. "shows the same thing, so WatchX hides it while its bars are on. Turn off Hide the game's swing bar "
            .. "above to keep both.",
        "|cff808080/wx swing plays a test. /wx swing why shows what the game reported lately.|r",
    }, "\n"))
    page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.SwingPreview(true) end)
    page:SetScript("OnHide", function() ns.SwingPreview(false) end)
    page.contentH = -y + (ns.TextH(help) or 100) + 40
    ns.AddTab("swing", page, true)
end

-- /wx swing: 12 s of made-up swings (main hand 2.6 s, off hand 1.9 s) and wand shots (1.6 s)
function ns.SwingDemo()
    if ns.IsMoving() then ns.StopMove() end
    Build()
    local token = {}
    local wasAuto, wasRep = autoOn, repeatOn
    if demo then wasAuto, wasRep = demo.auto, demo.rep end   -- (a test on top of a test: the real ones, not the made-up)
    demo = { mh = 2.6, oh = 1.9, r = 1.6, token = token, auto = wasAuto, rep = wasRep }
    autoOn, repeatOn = true, true
    for _, b in ipairs(bars) do b.ends = nil end
    StartSwing()
    Shot("Wand")
    -- your class's own waiting attack, on the second and third swing
    local _, class = UnitClass("player")
    for _, q in ipairs(QUEUE) do
        if q.class == class and db().swingQueue ~= false then
            local function put(v) if demo and demo.token == token then demo.queued = v; ns.Safe("swing timer", Requeue) end end
            C_Timer.After(3, function() put(q) end)
            C_Timer.After(7.8, function() put(nil) end)
            break
        end
    end
    local shots = C_Timer.NewTicker(1.6, function() if demo and demo.token == token then Shot("Wand") end end)
    ns.Print("The swing and wand timer runs a 12 s test with main hand 2.6 s, off hand 1.9 s and wand 1.6 s. Use Unlock bars to move it.")
    C_Timer.After(12, function()
        shots:Cancel()
        if not (demo and demo.token == token) then return end
        autoOn, repeatOn = false, false   -- (each bar fills up once more, then goes)
        C_Timer.After(4, function()
            if not (demo and demo.token == token) then return end
            local d = demo
            demo = nil
            -- (still attacking or shooting, as the game said before or during the test: the bars go on)
            autoOn, repeatOn = d.auto and true or false, d.rep and true or false
            if autoOn then ns.Safe("swing timer", StartSwing) end
        end)
    end)
end
