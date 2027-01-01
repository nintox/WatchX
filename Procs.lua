-- WatchX – Class procs: big text and the spell's icon mid-screen when one of your class's procs is up – an ability that
-- only works now (Overpower, Revenge, Riposte …), a buff (Missile Barrage, Fingers of Frost, Clearcasting, Shadow
-- Trance …), Freeze on your target – with what to press under it (Ice Lance), and anything the game lights up itself.
-- Asked when the game says something changed, and 4 times a second in a fight (not every frame). It fades with the
-- game's own animation. Moves with Unlock bars.

local _, ns = ...
local K = ns.Kit
local Backdrop, Button, ClampScale, EDGE, FlatButton = K.Backdrop, K.PanelButton, K.ClampScale, K.EDGE, K.Button
local LoadPoint, Rescale, SavePoint = K.LoadPoint, K.Rescale, K.SavePoint
local db = function() return ns.db end

local fr
local Plain = ns.Plain   -- (a hidden value -> nil)
-- a field of the game's aura data: its value – or nil, and true, when the game hides it: a secret value, or the
-- whole table locked away (forbidden: in a fight the game can hand back one that can't even be read – "Attempt to
-- access forbidden object", seen in game with a trinket's buff)
local function Index(t, k) return t[k] end
local function Field(a, k)
    if type(a) ~= "table" then return nil end
    local ok, v = pcall(Index, a, k)
    if not ok then return nil, true end
    local p = Plain(v)
    return p, (p == nil and v ~= nil) or nil
end
ns.ProcField = Field   -- (tests)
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
        { "buff", "Remorseless Attacks", { 14143, 14149 } },   -- (Cutthroat: gone from Forever)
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
local function Fighting() return (ns.AurasHidden or InCombatLockdown)() and true or false end   -- (your auras hidden: a fight, a battleground)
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
            n = tonumber((Field(a, "applications")))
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
-- a list of IDs as a set, made once for each list (again when it grew): not a new table at every look
local WANT = setmetatable({}, { __mode = "k" })
local function WantSet(ids)
    local c = WANT[ids]
    if not c or c.n ~= #ids then
        c = { n = #ids, set = {} }
        for _, id in ipairs(ids) do c.set[id] = true end
        WANT[ids] = c
    end
    return c.set
end
-- on your target (any of these IDs; its debuffs, or with "HELPFUL" its buffs)
local function TargetHas(ids, filter)
    for _, id in ipairs(ids) do if Held("target", id) then return true, id end end   -- (the game's news, in a fight)
    filter = filter or "HARMFUL"
    local A = C_UnitAuras
    if not A then return nil end
    local want = WantSet(ids)
    -- its auras by instance, each one's spell compared here (the list's third argument is how many, not a spell:
    -- asked "Frost Nova?" it gave every debuff – seen in game, /wx stance); one hidden: asked the other way
    if A.GetUnitAuraInstanceIDs and A.GetAuraDataByAuraInstanceID then
        local ok, list = pcall(A.GetUnitAuraInstanceIDs, "target", filter)
        if ok and type(list) == "table" then
            local hidden = false
            for _, inst in ipairs(list) do
                local ok2, a = pcall(A.GetAuraDataByAuraInstanceID, "target", inst)
                if ok2 and type(a) == "table" then
                    local id = Field(a, "spellId")
                    if want[id] then return true, id end
                    if id == nil then hidden = true end
                end
            end
            if not hidden then return false end
        end
    end
    if not A.GetAuraDataByIndex then return nil end
    for i = 1, 40 do
        local ok, a = pcall(A.GetAuraDataByIndex, "target", i, filter)
        if not ok or type(a) ~= "table" then break end
        local id, hid = Field(a, "spellId")
        if hid then return nil end   -- (hidden)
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
    { name = "WatchXProc",  point = "procPoint",  scale = "procScale",  grow = "procGrow",  growDef = "down", def = { "CENTER", "CENTER", 220, 40 },
      artDef = { "CENTER", "CENTER", 0, 0 } },   -- (the game's proc art: the middle of the screen, as the game)
    { name = "WatchXProc2", point = "procPoint2", scale = "procScale2", grow = "procGrow2", growDef = "center", def = { "CENTER", "CENTER", 0, 160 } },
    -- Buffs & procs: your own buffs and your trinkets' procs – always icons (with the game's proc art too), left of
    -- you, lining up to the left
    { name = "WatchXProc3", point = "procPoint3", scale = "procScale3", grow = "procGrow3", growDef = "left", def = { "CENTER", "CENTER", -220, 40 },
      buffs = true },
}
SPOTS.buffs = {}   -- (names of your own buffs and your trinkets' procs: they go to Buffs & procs – Watch() fills it)
function SPOTS.BuffsOn() return db().procBuffs ~= false end
-- a trinket's buff: { name, spell ID } – a few whose buff isn't named as the trinket; riding ones: none
SPOTS.GEAR_BUFF = { [17774] = { "Mark of the Chosen", 21970 }, [19288] = { "Aura of the Blue Dragon", 23684 },
    [17112] = { "Haste", 21165 }, [12590] = { "Felstriker", 16551 } }   -- (Empyrean Demolisher, Felstriker)
-- (Carrot on a Stick, Riding Crop, Charm of Swift Flight; Nightfall, Annihilator – theirs land on your target)
SPOTS.GEAR_SKIP = { [11122] = true, [25653] = true, [32481] = true, [19169] = true, [12798] = true }
-- (weapon: its Chance on hit:'s buff only – a weapon's name is never its buff's)
function SPOTS.GearBuff(item, weapon)
    if not item or SPOTS.GEAR_SKIP[item] then return nil end
    local known = SPOTS.GEAR_BUFF[item]
    if known then return known[1], known[2] end
    local f = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if f then
        local ok, nm, sid = pcall(f, item)
        nm = ok and Plain(nm) or nil
        if type(nm) == "string" and nm ~= "" then return nm, ok and tonumber(Plain(sid)) or nil end
    end
    if weapon then return nil end
    local ok, n = pcall((C_Item and C_Item.GetItemNameByID) or GetItemInfo or function() end, item)
    n = ok and Plain(n) or nil
    if type(n) == "string" and n ~= "" then return n end
end
-- a weapon's enchant that lights up on you: { buff, spell ID } by the enchant's number in the item's link
SPOTS.ENCHANT = { [1900] = { "Holy Strength", 20007 } }   -- (Crusader)
function SPOTS.EnchantBuff(slot)
    local ok, link = pcall(GetInventoryItemLink or function() end, "player", slot)
    link = ok and Plain(link) or nil
    if type(link) ~= "string" then return nil end
    local e = SPOTS.ENCHANT[tonumber(link:match("item:%-?%d+:(%-?%d+)") or "")]
    if e then return e[1], e[2] end
end
-- your race's own that you light up (Blood Fury, Berserking, Stoneform …): { name, spell ID or nil }
function SPOTS.Racials()
    local ok, _, race = pcall(UnitRace or function() end, "player")
    local list = ok and ns.ProcSuggest and ns.ProcSuggest.RACE and ns.ProcSuggest.RACE[Plain(race) or ""]
    local out = {}
    for _, r in ipairs(list or {}) do
        if r[1] ~= "Cannibalize" then out[#out + 1] = r end   -- (a channel, not something that lights up)
    end
    return out
end
for _, S in ipairs(SPOTS) do   -- (where it goes: the art its own place – the middle – apart from the icons')
    S.Where = function()
        if S.artDef and ns.ProcArt and ns.ProcArt.On() then return "procPointArt", S.artDef end
        return S.point, S.def
    end
end
local frames, slots, active = {}, { {}, {}, {} }, {}   -- active: { key, name, icon, press, count, spot } as they came up
-- where one goes: your own buffs and your trinkets' procs to Buffs & procs (3) – unless you sent one to spot 1 or 2;
-- the rest to spot 1, or 2 if you sent it there; with the game's proc art all of those in the middle (spot 1)
local function SpotOf(name)
    local t = type(db().procSpot) == "table" and db().procSpot
    local pick = t and t[name]
    local art = ns.ProcArt and ns.ProcArt.On()
    if SPOTS.buffs[name] and SPOTS.BuffsOn() and pick ~= 1 and not (pick == 2 and not art) then return 3 end
    if art then return 1 end   -- (the game's proc art: all in the middle, as the game)
    return (pick == 2) and 2 or 1
end
local function Uses2()
    if ns.ProcArt and ns.ProcArt.On() then return false end
    local t = db().procSpot
    if type(t) == "table" then for _, v in pairs(t) do if v == 2 then return true end end end
    return false
end
local function Build(s)
    local S = SPOTS[s]
    local f = CreateFrame("Frame", S.name, UIParent)
    f:SetSize(SIZE + 12, SIZE + 12)
    -- (under the game's windows and bags – a proc never covers what you opened; above them while unlocked, to grab)
    f:SetFrameStrata(ns.IsMoving() and "HIGH" or "LOW")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetScale(ClampScale(db()[S.scale]))
    LoadPoint(f, S.Where())
    f.bg = f:CreateTexture(nil, "BACKGROUND")   -- only while unlocked: something to grab
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0, 0, 0, 0.45)
    f.bg:Hide()
    f.tag = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")   -- (unlocked: which spot)
    f.tag:SetPoint("BOTTOM", f, "TOP", 0, 3)
    f.tag:SetText(S.buffs and "Buffs & procs" or ("Procs – spot " .. s))
    f.tag:Hide()
    f:RegisterForDrag("LeftButton")
    ns.MoveHover(f)
    f:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        SavePoint(self, (S.Where()))
    end)
    f:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, S.scale, delta)
        SavePoint(self, (S.Where()))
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
    ns.GlowSoft(f.glow)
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
    for s = 1, #SPOTS do
        local list = {}
        for _, e in ipairs(active) do if (e.spot or SpotOf(e.name)) == s then list[#list + 1] = e end end
        if d.procOne and #list > 1 then list = { list[#list] } end   -- one at a time: the newest
        if d.procOrder == "first" then
            local r = {}
            for i = #list, 1, -1 do r[#r + 1] = list[i] end
            list = r
        end
        local need = #list > 0 or (ns.IsMoving() and ((On() and (s == 1 or (s == 2 and Uses2()))) or (s == 3 and SPOTS.BuffsOn())))
            or (ns.ProcBoxes and ns.ProcBoxes(s))
        local PA = not SPOTS[s].buffs and ns.ProcArt and ns.ProcArt.On() and ns.ProcArt   -- (Buffs & procs: icons always)
        local places
        if PA then   -- (the game's proc art: each in its own place round the spot – the list's order, then the rest)
            local names = {}
            local off = type(d.procOff) == "table" and d.procOff or {}
            for _, w in ipairs(ns.ProcWatch and ns.ProcWatch() or {}) do if SpotOf(w.name) == s and not off[w.name] then names[#names + 1] = w.name end end
            for _, e in ipairs(list) do names[#names + 1] = e.name end
            places = PA.Places(names)
        end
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
                    if places then x, y = 0, 0 end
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
                    if ns.ProcArt and (places or f.wxArt) and not e.box then ns.ProcArt.Wear(f, box, e.name, places and places[e.name], size, lit, e.count,
                        TimeMode() ~= "off" and e.t0 or nil, e.dur) end
                    f:SetAlpha(Alpha())
                    f.order:SetText(e.order and tostring(e.order) or ""); f.order:SetShown(e.order ~= nil and not places)
                    SlideTo(f.pop, s, Alpha())
                    if not e.box then f:Show() end   -- (the game shows its own while the buff is on)
                    for _, g in ipairs(f.pulses) do if lit and not places and not g:IsPlaying() then g:Play() elseif not lit or places then g:Stop() end end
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
        for s = 1, #SPOTS do for _, f in ipairs(slots[s]) do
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
    local id = tonumber((Field(a, "spellId")))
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
    if a then Learn(c, a); return true, tonumber((Field(a, "applications"))) end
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
    if not (A and A.GetAuraDataByIndex) or Fighting() then return end
    local long = LongSet()
    for i = 1, 40 do
        local ok, a = pcall(A.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or type(a) ~= "table" then break end
        local d, n, id = tonumber((Field(a, "duration"))), (Field(a, "name")), tonumber((Field(a, "spellId")))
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
    local d = a and tonumber((Field(a, "duration")))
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
    SPOTS.buffs = {}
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
            if not own.target then SPOTS.buffs[own.name] = true end
        end
    end
    -- by themselves: your gear's procs – the buff of each trinket you wear (its Use:, or one that lights up by
    -- itself: the buff named as it is – Mark of the Chosen), each weapon's Chance on hit: and its enchant's
    -- (Crusader's Holy Strength) – and your race's own (Blood Fury, Berserking …); the IDs seen on you kept, for a fight
    local d = db()
    d.procGear = type(d.procGear) == "table" and d.procGear or {}
    local function auto(name, sid, tex, from)
        if not name or SPOTS.buffs[name] then return end
        local g = d.procGear[name]
        if type(g) ~= "table" then g = { name = name, ids = {} }; d.procGear[name] = g end
        g.ids = type(g.ids) == "table" and g.ids or {}
        if sid then Learn(g, { spellId = sid }) end
        if from == "race" then for _, x in ipairs(MoreIds(name, {}, true)) do Learn(g, { spellId = x }) end end   -- (yours: its ID in your spellbook)
        watch[#watch + 1] = { key = "gear" .. name, name = name, gear = from, icon = g.ids[1] or name, ids = g.ids,
            tex = tex, check = function() return OwnCheck(g) end }
        SPOTS.buffs[name] = true
    end
    if d.procGearOn ~= false then
        for _, slot in ipairs({ 13, 14, 16, 17, 18 }) do
            local ok, item = pcall(GetInventoryItemID, "player", slot)
            item = ok and tonumber(Plain(item)) or nil
            local okI, tex = pcall((C_Item and C_Item.GetItemIconByID) or GetItemIcon or function() end, item)
            tex = item and okI and Plain(tex) or nil
            local from = slot >= 16 and "weapon" or "trinket"
            local name, sid = SPOTS.GearBuff(item, slot >= 16)
            if name then auto(name, sid, tex, from) end
            if slot >= 16 then
                local en, eid = SPOTS.EnchantBuff(slot)
                auto(en, eid, nil, "weapon")
            end
        end
    end
    if d.procRaceOn ~= false then
        for _, r in ipairs(SPOTS.Racials()) do auto(r[1], r[2], nil, "race") end
    end
    return watch
end
ns.ProcWatch = Watch
-- In a fight Forever hides your buffs from addons – the game still shows them itself, in its AuraContainer (as
-- SpellActivationOverlay and ForeverAuras do). Each spot gets one of the game's aura groups for your procs, and one
-- for Frost Nova / Freeze on your target: the game puts up a button for each one that's on – with its own icon,
-- close together the way the spot grows – and WatchX dresses each in its look, the game writing its stacks and
-- time left on it. WatchX can't see them (secret) and doesn't need to.
-- On unless switched off (/wx procs fight, or the tick on the page).
local BOX = { boxes = {}, groups = {}, buttons = {}, art = {} }   -- boxes / groups: unit .. spot -> container / { key, on }
-- (art: with the game's proc art, one of the game's groups for each proc – so each button knows its picture)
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
        if not ok or (not loaded and why ~= "ALREADY_LOADED") then BOX.why = "The game's Blizzard_AuraContainer didn't load, " .. tostring(why or loaded) return false end
    end
    boxReady = true
    return true
end
local function Box(unit, s)
    local k = unit .. s
    if BOX.boxes[k] ~= nil then return BOX.boxes[k] end
    local ok, c = pcall(CreateFrame, "AuraContainer", nil, Frame(s), "CustomAuraContainerTemplate")
    if not ok or type(c) ~= "table" or type(c.AddAuraGroup) ~= "function" then
        BOX.why = ok and "The game's container has no aura groups" or ("The game's container failed, " .. tostring(c))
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
    for _, g in pairs(BOX.art) do if g and g.on and g.s == s then return true end end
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
-- one of the game's own buttons WatchX may touch: not one the game has locked away (forbidden – touched, it's an
-- error, "Attempt to access forbidden object")
local function Open(o)
    if type(o) ~= "table" then return false end
    local ok, no = pcall(function() return o.IsForbidden and o:IsForbidden() end)
    return ok and not no
end
BOX.Open = Open   -- (tests)
-- (the name and time left are written by the game in WatchX's texts, and in a battleground it can lock them – touched,
-- "Attempt to access forbidden object", seen in game. So each touched on its own, the font taken from WatchX's own font,
-- and a button that errors all the same left as it is: no error each look)
local function BoxLook(e)
    if e.locked or not Open(e.b) then return end
    local ok, err = pcall(BOX.BoxDress, e)
    if not ok then
        e.locked = true
        BOX.boxLocks = (BOX.boxLocks or 0) + 1
        ns.Log("proc", "box locked", tostring(err))
    end
end
function BOX.BoxDress(e)
    local d = db()
    local size = Sizes()
    local mode, lit, text = TimeMode(), d.procGlow ~= false, d.procText == true
    local f = e.face
    -- (nothing about their look changed: left as they are – this is asked at every new target and buff out of a fight)
    local look = table.concat({ size, tostring(mode), tostring(lit), tostring(text), tostring(ns.FontObj and ns.FontObj("GameFontHighlight")) }, "|")
    if e.look == look and e.gamePlays then return end
    local all = true   -- (one the game had locked: tried again next time)
    local function Try(...) if not pcall(...) then all = false end end
    Try(e.b.SetSize, e.b, size, size)
    local fo = ns.FontObj and ns.FontObj("GameFontHighlight") or "GameFontHighlight"
    if type(fo) == "string" then fo = _G[fo] end
    local okF, tf = false, nil
    if type(fo) == "table" and fo.GetFont then okF, tf = pcall(fo.GetFont, fo) end
    if okF and tf then Try(f.time.SetFont, f.time, tf, math.max(11, math.floor(size * 0.36 + 0.5)), "OUTLINE") end
    Try(f.time.SetShown, f.time, mode == "num" or mode == "both")
    Try(e.cd.SetDrawSwipe, e.cd, mode == "sweep" or mode == "both")
    Try(f.glow2.SetShown, f.glow2, lit)
    if not e.gamePlays then   -- (the game plays its light while it's shown – else WatchX starts it once)
        for _, g in ipairs(f.pulses) do if lit then pcall(g.Play, g) else pcall(g.Stop, g) end end
    end
    Try(f.name.SetShown, f.name, text)
    e.look = all and look or nil
end
local function BoxButton(b, s)
    if not Open(b) or b.wxDressed then return end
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
    if b.SetIcon and not pcall(b.SetIcon, b, face.icon) then BOX.why = "The game wouldn't draw an icon" end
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
    if b.SetApplicationCount and not pcall(b.SetApplicationCount, b, face.count) then BOX.why = "The game wouldn't write the stacks" end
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
-- in a battleground or arena the game hides your own buffs' time left too, and the pictures hung on it get locked
-- ("Attempt to access forbidden object" each time they're touched, seen in game: no procs at all there). There the
-- pictures stay whole, nothing hung on the time left.
function BOX.PvP()
    if not IsInInstance then return false end
    local ok, _, kind = pcall(IsInInstance)
    kind = ok and Plain(kind) or nil
    return kind == "pvp" or kind == "arena"
end
-- a button's pictures the game has locked all the same: left out of sight, new ones made (whole, no count down for
-- the rest of the session). True: it had to. Locked again after two new ones: that button left without, and its
-- group made anew out of a fight (a fresh button from the game: seen in game in Alterac Valley, the proc gone for the
-- rest of the game). force: locked though the game doesn't say so (touched, an error all the same)
function BOX.Mend(b, g, force)
    local face, A = b.wxFace, ns.ProcArt
    if not (face and face.p) then return false end
    local d = face.drain
    if not (force or A.Locked(face.p.a) or A.Locked(face.p.b) or (d and (A.Locked(d.mL) or A.Locked(d.mR)))) then return false end
    BOX.mends = (BOX.mends or 0) + 1   -- (/wx procs why)
    A.noDrain = true
    local dim = face.dim or {}
    local all = { face.p.a, face.p.b, dim.a, dim.b, face.clipL, face.clipR, face.tbar, face.count, face }
    for i = 1, 9 do
        local x = all[i]
        if x and not A.Locked(x) then pcall(x.Hide, x) end
    end
    if b.ClearDurationBar then pcall(b.ClearDurationBar, b) end
    b.wxFace = nil
    for i = #g.buttons, 1, -1 do if g.buttons[i] == b then table.remove(g.buttons, i) end end
    b.wxMends = (b.wxMends or 0) + 1
    if b.wxMends > 2 then b.wxLost, g.broken = true, true; BOX.dirty = true return true end
    -- (in a battleground the game locks its button once made: dressing it again is refused – seen in game, an error
    -- at each try. Then it's given up, and the group made anew after the fight)
    local ok, err = pcall(BOX.ArtButton, b, g)
    if not ok then
        b.wxLost, g.broken = true, true
        BOX.dirty = true
        BOX.LogOnce("art button locked", g.name, err)
    end
    return true
end
-- a lock the game put on: in the log once a session for each proc (seen in game: it filled the whole log, two lines a
-- proc every 2 seconds in a battleground, and nothing else could be read there)
function BOX.LogOnce(what, name, err)
    BOX.logged = BOX.logged or {}
    local k = what .. tostring(name)
    if BOX.logged[k] then return end
    BOX.logged[k] = true
    ns.Log("proc", what, name, tostring(err))
end
ns.ProcLogOnce = BOX.LogOnce   -- (the tests)
-- into a battleground or arena: the pictures already hung on the time left taken off it, before a proc comes (the
-- game's time left off the hidden bar too: there it's hidden, and what hangs on it got locked). A new place: a group
-- lost to the game's locks may be made anew again
function BOX.Unhook()
    BOX.remade = {}
    if not BOX.PvP() then return end
    for _, g in pairs(BOX.art) do
        for _, b in ipairs({ unpack(g and g.buttons or {}) }) do
            local face = b.wxFace
            if face and Open(b) and not BOX.Mend(b, g) then
                if face.drain then
                    ns.ProcArt.Drain(face.drain, face.p, nil, false)
                    ns.ProcArt.Shade(face.p, face.dim, false)
                end
                if face.timed then
                    if b.ClearDurationBar then pcall(b.ClearDurationBar, b) end
                    face.timed = nil
                end
            end
        end
    end
end
-- the game's proc art in a fight: the game's button for one proc (it shows it while the proc is on), WatchX's
-- picture for that proc round the spot, the stacks the game writes on it
function BOX.ArtFace(b, g)
    if not Open(b) then return end
    if BOX.Mend(b, g) then return end
    if not b.wxFace then return end
    -- (a piece the game has locked without saying so: touched, an error – seen in game in Alterac Valley, 154 of them
    -- at ProcArt.lua:273 and the proc gone. Then mended as a locked one)
    local ok, err = pcall(BOX.ArtDress, b, g)
    if not ok then
        BOX.LogOnce("art locked", g.name, err)
        BOX.Mend(b, g, true)
    end
end
function BOX.ArtDress(b, g)
    local face = b.wxFace
    local size = Sizes()
    pcall(b.SetSize, b, size, size)
    local art = ns.ProcArt.ArtOf(g.name)
    ns.ProcArt.Fit(face.p, Frame(g.s), art, g.top)
    face.count:ClearAllPoints()
    face.count:SetPoint("CENTER", face.p.a, "CENTER", 0, 0)
    -- one stack: the left one alone, two: both, no number (Fingers of Frost) – the game shows the right one's bar
    -- from 2 stacks (we can't read them in a fight); one shown only from so many (Heating Up: 3): all of it in the
    -- bar, shown by the game from them; the rest: both sides always, and their stacks
    local need = tonumber(g.stacks)
    local half = not need and ns.ProcArt.HALF[art] and not g.top and face.bar and b.SetApplicationBar and true or false
    if face.clipL then   -- (left: in the stacks bar when shown from so many; right: in it too, or from 2 for the half ones)
        local L, R = need and face.bar or face, (need or half) and face.bar or face
        face.clipL:SetParent(L); face.dim.a:SetParent(L)
        face.clipR:SetParent(R); face.dim.b:SetParent(R)
    end
    if face.tbar then
        -- (not in a battleground or arena: the game hides your buffs' time left there, and locked what hung on it)
        local want = TimeMode() ~= "off" and not BOX.PvP() and b.SetDurationBar and face.timeOk ~= false
        if want and not face.timed then
            local ok = pcall(b.SetDurationBar, b, face.tbar, { direction = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime or 1,
                interpolation = ns.ProcArt.Exact() })   -- (the time left as it is, each frame: the game sets it again on
                -- each change to your buffs in a fight – eased, each of those started an ease over: it stuttered)
            face.timed, face.timeOk = ok or nil, ok
        elseif not want and face.timed then
            if b.ClearDurationBar then pcall(b.ClearDurationBar, b) end
            face.timed = nil
            pcall(face.tbar.SetValue, face.tbar, 1)
        end
        if face.tbar.SetOrientation then pcall(face.tbar.SetOrientation, face.tbar, g.top and "HORIZONTAL" or "VERTICAL") end
        face.tbar:ClearAllPoints()
        face.tbar:SetPoint("TOPLEFT", face.p.a, "TOPLEFT")
        face.tbar:SetPoint("BOTTOMRIGHT", g.top and face.p.a or face.p.b, "BOTTOMRIGHT")
        local fill = face.tbar.GetStatusBarTexture and face.tbar:GetStatusBarTexture()
        for _, c in ipairs({ face.clipL, face.clipR }) do c:ClearAllPoints(); c:SetAllPoints(face.tbar) end
        face.drain = face.drain or { L = face.clipL, R = face.clipR }
        local drain = face.timed and not BOX.PvP() and true or false
        ns.ProcArt.Drain(face.drain, face.p, fill, drain)
        ns.ProcArt.Shade(face.p, face.dim, drain)
    end
    if face.bar and b.SetApplicationBar then
        local ok = pcall(b.SetApplicationBar, b, face.bar, { minApplications = need or (half and 2 or 0), maxApplications = math.max(need or 2, 2) })
        if not ok then
            half = false   -- (the game wouldn't: both sides and the number, as before)
            if need then face:Hide(); BOX.noBar = true; C_Timer.After(0, function() ns.Safe("procs", ns.ProcScan) end) end
        end
    elseif need then face:Hide(); BOX.noBar = true; C_Timer.After(0, function() ns.Safe("procs", ns.ProcScan) end) end
    if half ~= face.half then
        face.half = half
        if half then
            if b.ClearApplicationCount then pcall(b.ClearApplicationCount, b) end
            pcall(face.count.SetText, face.count, "")
        elseif b.SetApplicationCount then pcall(b.SetApplicationCount, b, face.count) end
    end
    if not g.gamePlays then ns.ProcArt.Pulse(face.p, db().procGlow ~= false) end
end
function BOX.ArtButton(b, g)
    if not Open(b) or b.wxFace or b.wxLost then return end
    if g.name then   -- (the game made a frame for it: yours for real – the examples show these first)
        if type(db().procHad) ~= "table" then db().procHad = {} end
        db().procHad[g.name] = time()
    end
    pcall(b.EnableMouse, b, false)
    local face = CreateFrame("Frame", nil, b)
    face:SetAllPoints(b)
    face.p = ns.ProcArt.Pieces(face)
    local bar = CreateFrame("StatusBar", nil, face)   -- (the right one in it: shown by the game from 2 stacks, when asked)
    bar:SetAllPoints(face)
    if bar.SetStatusBarTexture then pcall(bar.SetStatusBarTexture, bar, "Interface\\Buttons\\WHITE8x8") end
    if bar.SetStatusBarColor then pcall(bar.SetStatusBarColor, bar, 0, 0, 0, 0) end
    face.bar = bar
    -- the count down (Time left not Off): the game's own time left drives a bar no one sees, the pictures cut to
    -- its fill (clipping frames) – they drain from the top as the proc runs out, a faint copy shows what's gone
    local tbar = CreateFrame("StatusBar", nil, face)
    if tbar.SetFillStyle then   -- (from the middle out: as it runs out, each picture empties toward its middle)
        local center = Enum and Enum.StatusBarFillStyle and Enum.StatusBarFillStyle.Center
        if not (center and pcall(tbar.SetFillStyle, tbar, center)) then pcall(tbar.SetFillStyle, tbar, "CENTER") end
    end
    if tbar.SetStatusBarTexture then pcall(tbar.SetStatusBarTexture, tbar, "Interface\\Buttons\\WHITE8x8") end
    if tbar.SetStatusBarColor then pcall(tbar.SetStatusBarColor, tbar, 0, 0, 0, 0) end
    face.tbar = tbar
    face.clipL, face.clipR = CreateFrame("Frame", nil, face), CreateFrame("Frame", nil, bar)
    face.p.a:SetParent(face.clipL); face.p.b:SetParent(face.clipR)
    face.dim = {}
    for _, k in ipairs({ "a", "b" }) do
        local t = face:CreateTexture(nil, "ARTWORK", nil, 2)
        t:SetBlendMode("ADD"); t:SetVertexColor(0.3, 0.3, 0.3); t:Hide()
        face.dim[k] = t
    end
    face.count = face:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
    local cf = face.count:GetFont()
    if cf then face.count:SetFont(cf, 20, "OUTLINE") end
    face.count:SetText("")
    if b.SetApplicationCount then pcall(b.SetApplicationCount, b, face.count) end
    b.wxFace = face
    if b.AddAuraShownAnimation then   -- (the game plays the breath while it's shown: it runs no scripts of ours)
        local all = true
        for _, ag in ipairs(face.p.anims) do if not pcall(b.AddAuraShownAnimation, b, ag) then all = false end end
        g.gamePlays = all
    end
    g.buttons[#g.buttons + 1] = b
    BOX.ArtFace(b, g)
end
-- want: { { w, s, place } } – one group each, on; the rest off
function BOX.ArtSync(want)
    local seen = {}
    for _, x in ipairs(want) do
        local w, s = x.w, x.s
        local unit = w.aura and "target" or "player"
        local k = unit .. "|" .. w.key
        seen[k] = true
        local set, key = {}, table.concat(w.ids, ",")
        for _, id in ipairs(w.ids) do set[id] = true end
        local g = BOX.art[k]
        -- (its button lost to the game's locks: the group made anew, a fresh button – three times in one place at most)
        BOX.remade = BOX.remade or {}
        if g and g.broken and (BOX.remade[k] or 0) < 3 then
            BOX.remade[k] = (BOX.remade[k] or 0) + 1
            BOX.remakes = (BOX.remakes or 0) + 1
            pcall(g.c.SetAuraGroupEnabled, g.c, GROUP, false)
            pcall(g.c.Hide, g.c)
            BOX.art[k], g = nil, nil
        end
        if not g then
            local ok, c = pcall(CreateFrame, "AuraContainer", nil, Frame(s), "CustomAuraContainerTemplate")
            if ok and type(c) == "table" and type(c.AddAuraGroup) == "function" then
                pcall(c.SetUnit, c, unit)
                if CustomAuraContainerAuraProcessingPolicy then
                    pcall(c.SetAuraProcessingPolicy, c, CustomAuraContainerAuraProcessingPolicy.None)
                end
                pcall(c.SetEnabled, c, true)
                local ng = { c = c, s = s, name = w.name, buttons = {}, on = false, top = x.place.top, step = x.place.step,
                             stacks = w.stacks }
                local ok2, err = pcall(c.AddAuraGroup, c, GROUP, unit == "target" and "HARMFUL" or "HELPFUL", {
                    maxFrameCount = 1,
                    candidateFilters = { includeSpellIDs = set },
                    initializeFrame = function(b) ns.Safe("procs", BOX.ArtButton, b, ng) end,
                })
                if ok2 then ng.key = key; BOX.art[k] = ng; g = ng else BOX.why = "An art group failed, " .. tostring(err) end
            else
                BOX.why = "An art container failed, " .. tostring(c)
                BOX.art[k] = false
            end
        elseif g and g.key ~= key then
            pcall(g.c.SetAuraGroupCandidateFilters, g.c, GROUP, { includeSpellIDs = set })
            g.key = key
        end
        if g then
            local size = Sizes()
            g.s, g.top, g.step = s, x.place.top, x.place.step
            pcall(function()
                g.c:SetParent(Frame(s))
                g.c:ClearAllPoints()
                g.c:SetPoint("CENTER", Frame(s), "CENTER", 0, 0)
            end)
            pcall(g.c.SetAuraGroupLayout, g.c, GROUP, { elementWidth = size, elementHeight = size, elementSpacing = 0, lineSpacing = 0 })
            pcall(g.c.SetAlpha, g.c, Alpha())
            if not g.on then
                g.on = true
                pcall(g.c.SetAuraGroupEnabled, g.c, GROUP, true)
                pcall(g.c.Show, g.c)
            end
            for _, b in ipairs(g.buttons) do BOX.ArtFace(b, g) end
            w.inBox = true
        end
    end
    for k, g in pairs(BOX.art) do
        if g and g.on and not seen[k] then
            g.on = false
            pcall(g.c.SetAuraGroupEnabled, g.c, GROUP, false)
            pcall(g.c.Hide, g.c)
        end
    end
end
-- a change on the page: the groups' flow, size, light, name and how see-through, again (out of a fight)
function ns.ProcBoxLook()
    if InCombatLockdown() then return end
    for k, c in pairs(BOX.boxes) do
        if c then BoxLayout(c, tonumber(k:sub(-1)), k:sub(1, -2)) end
    end
    for _, e in ipairs(BOX.buttons) do BoxLook(e) end
    for _, g in pairs(BOX.art) do
        if g then
            pcall(g.c.SetAlpha, g.c, Alpha())
            for _, b in ipairs(g.buttons) do ns.Safe("procs", BOX.ArtFace, b, g) end
        end
    end
end
-- the groups wanted now: the proc buffs with their spell IDs (not one shown only from so many stacks – the game
-- can't be told that), not ticked off, not an ordinary long buff; each in its spot. Made and changed out of a
-- fight only (the game's own frames).
local function BoxSync()
    if InCombatLockdown() then return end
    BOX.syncs = (BOX.syncs or 0) + 1   -- (how often: /wx procs why, the tests)
    local list = Watch()
    for _, w in ipairs(list) do w.inBox = nil end
    local sets, members, artWant = {}, {}, {}
    local PA = ns.ProcArt and ns.ProcArt.On() and ns.ProcArt
    local places = {}
    if PA then
        for s = 1, 2 do
            local names = {}
            local off = type(db().procOff) == "table" and db().procOff or {}
            for _, w in ipairs(list) do if SpotOf(w.name) == s and not off[w.name] then names[#names + 1] = w.name end end
            places[s] = PA.Places(names)
        end
    end
    if BoxReady() and (On() or SPOTS.BuffsOn()) then
        local off = type(db().procOff) == "table" and db().procOff or {}
        for _, w in ipairs(list) do
            -- (one shown only from so many stacks: with the art, in a group too – the game shows it from them, below;
            -- not where the game wouldn't take the bar)
            local fit = w.ids and #w.ids > 0 and (not w.stacks or (PA and not BOX.noBar)) and (not w.reactive or w.aura) and not off[w.name]
                    and (On() or SPOTS.buffs[w.name] == true)   -- (Class procs off: Buffs & procs' alone)
                    and not (w.own and w.aura)   -- (your own on the target may be its buff: not in the harmful group)
                    and not (not w.own and not w.aura and LongBuff(w.name, w.ids[1]))
            if fit and PA and SpotOf(w.name) ~= 3 then   -- (the game's proc art: a group of its own; Buffs & procs: icons)
                local s = SpotOf(w.name)
                artWant[#artWant + 1] = { w = w, s = s, place = places[s][w.name] }
            elseif fit then
                local k = (w.aura and "target" or "player") .. SpotOf(w.name)
                sets[k] = sets[k] or {}
                members[k] = members[k] or {}
                for _, id in ipairs(w.ids) do sets[k][id] = true end
                table.insert(members[k], w)
            end
        end
    end
    for _, unit in ipairs({ "player", "target" }) do
        for s = 1, #SPOTS do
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
                    else BOX.why = "A group failed, " .. tostring(err) end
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
    if PA or next(BOX.art) then BOX.ArtSync(artWant) end
    for _, e in ipairs(BOX.buttons) do BoxLook(e) end   -- (a change made in a fight: now on them too)
    if next(BOX.groups) or next(BOX.art) then Paint() end   -- (the spot holding them shown – they show only inside it)
end
-- shown by one of the game's groups? (asked of the groups themselves – right even when the list was made anew)
function InGroup(w)
    if not (w and w.ids and w.ids[1]) or not BoxReady() then return false end
    local ak = w.artKey   -- (the same for as long as the entry lives: made once, not at every scan)
    if not ak then ak = (w.aura and "target" or "player") .. "|" .. tostring(w.key); w.artKey = ak end
    local art = BOX.art[ak]
    if art and art.on then return true end
    local g = BOX.groups[(w.aura and "target" or "player") .. SpotOf(w.name)]
    return g ~= nil and g.on == true and g.set ~= nil and g.set[w.ids[1]] == true
end
function ns.ProcBoxInfo()
    local t = {}
    for k, g in pairs(BOX.groups) do
        t[#t + 1] = (k:find("^target") and "on your target" or "yours") .. " in spot " .. k:sub(-1) .. (g.on and "" or " (off)")
    end
    table.sort(t)
    return BoxReady(), nil, t, BOX.why
end
local function Scan()
    -- the game's groups made again only when something they hang on changed (the list, a setting, your buffs, a fight
    -- over) – not on every mana or energy tick, out of a fight several times a second
    local list = Watch()
    if (BOX.dirty ~= false or BOX.syncedFor ~= list) and not InCombatLockdown() then
        BOX.dirty, BOX.syncedFor = false, list
        ns.Safe("procs", BoxSync)
    end
    if not On() and not SPOTS.BuffsOn() then Clear() return end
    local dead = Plain(UnitIsDeadOrGhost("player")) == true
    local foe = Plain(UnitExists("target")) == true and Plain(UnitCanAttack("player", "target")) == true
        and not (UnitIsDead and Plain(UnitIsDead("target")) == true)
    local off = type(db().procOff) == "table" and db().procOff or {}
    for _, w in ipairs(Watch()) do
        if w.known == nil then w.known = not w.reactive or w.aura or Known(w.name) end
        if not On() and not SPOTS.buffs[w.name] then
            Drop(w.key)   -- (Class procs off: Buffs & procs' alone)
        elseif InGroup(w) then
            Drop(w.key)   -- (the game shows it itself, in its group)
        elseif not w.known or off[w.name] then
            Drop(w.key)
        elseif w.reactive and not foe then
            Drop(w.key)   -- (nothing to use it on: off the screen, but not shouted again when you target one; not asked either)
        else
            local v, count = w.check()
            if v ~= nil then
                local new = v and not state[w.key]
                state[w.key] = v
                if new then   -- (yours for real: the examples show these first)
                    if type(db().procHad) ~= "table" then db().procHad = {} end
                    db().procHad[w.name] = time()
                end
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
ns.ProcScan = function() BOX.dirty = true; Scan() end   -- (a setting changed: the groups too)
ns.ProcSyncs = function() return BOX.syncs or 0 end
-- a proc of your class on you out of a fight (just after one: they last 15 s) under an ID the list doesn't have:
-- that ID is learnt (saved), so it's found in the next fight – Forever's own IDs, whatever they are
local function LearnIds()
    local A = C_UnitAuras
    if not (A and A.GetAuraDataByIndex) or Fighting() then return end
    local byName = {}
    for _, w in ipairs(Watch()) do
        if w.ids and not w.gear then byName[w.name] = w; for _, nm in ipairs(w.names or {}) do byName[nm] = w end end
    end
    if not next(byName) then return end
    -- (your buffs, then your target's debuffs: Frost Nova …)
    for _, look in ipairs({ { "player", "HELPFUL", false }, { "target", "HARMFUL", true } }) do
        for i = 1, 40 do
            local ok, a = pcall(A.GetAuraDataByIndex, look[1], i, look[2])
            if not ok or type(a) ~= "table" then break end
            local n, id, d = (Field(a, "name")), tonumber((Field(a, "spellId"))), tonumber((Field(a, "duration")))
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
local queued, scannedAt = nil, 0
local function Soon()
    if queued then return end
    queued = true
    -- (in a fight the game says "usable" and "your auras" nearly every frame: one look in a tenth of a second there –
    --  the one asked for is never lost, only a little later; out of a fight: the next frame, as before)
    local wait = Fighting() and math.max(0, 0.1 - (GetTime() - scannedAt)) or 0
    C_Timer.After(wait, function() queued = nil; scannedAt = GetTime(); ns.Safe("procs", Scan) end)
end
local ticker
local function Fight(on)
    if on and not (On() or SPOTS.BuffsOn()) then return end   -- (both off: nothing to look at in a fight)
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
        "SPELL_ACTIVATION_OVERLAY_SHOW", "SPELL_ACTIVATION_OVERLAY_HIDE", "PLAYER_EQUIPMENT_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
if ev.RegisterUnitEvent then pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player", "target") else pcall(ev.RegisterEvent, ev, "UNIT_AURA") end
ev:SetScript("OnEvent", function(_, e, a1, a2)
    if e == "UNIT_AURA" and a1 ~= "player" and a1 ~= "target" then return end
    -- (the game's news read here too: this frame may hear it before the news frame does – read twice, it's the same)
    if e == "UNIT_AURA" and a2 and ns.AuraNews then ns.Safe("aura news", ns.AuraNews, a1, a2) end
    if (e == "UNIT_AURA" and a1 == "player") or e == "PLAYER_ENTERING_WORLD" then
        BOX.dirty = true
        -- your buffs read through (three times 40) twice a second at most, and only with procs or Buffs & procs on
        if not BOX.learnDue and (On() or SPOTS.BuffsOn()) and not Fighting() then
            BOX.learnDue = true
            C_Timer.After(0.5, function() BOX.learnDue = nil; ns.Safe("procs", LearnLong); ns.Safe("procs", LearnIds); Soon() end)
        end
    end
    if e == "PLAYER_REGEN_ENABLED" or e == "PLAYER_TARGET_CHANGED" or e == "SPELLS_CHANGED" then BOX.dirty = true end
    if e == "SPELLS_CHANGED" then for _, w in ipairs(watch or {}) do w.known = nil end end
    -- (another trinket on: its procs watched instead; at login once more, a moment on – the items' names known then)
    if e == "PLAYER_EQUIPMENT_CHANGED" then
        if a1 ~= 13 and a1 ~= 14 and a1 ~= 16 and a1 ~= 17 and a1 ~= 18 then return end
        watch = nil
    end
    if e == "PLAYER_ENTERING_WORLD" then
        ns.Safe("procs", BOX.Unhook)
        C_Timer.After(3, function() watch = nil; Soon() end)
    end
    if e == "PLAYER_REGEN_DISABLED" then Fight(true) elseif e == "PLAYER_REGEN_ENABLED" then Fight(false) end
    if e == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or e == "SPELL_ACTIVATION_OVERLAY_SHOW" then ns.Safe("procs", Glow, a1, true) return end
    if e == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" or e == "SPELL_ACTIVATION_OVERLAY_HIDE" then ns.Safe("procs", Glow, a1, false) return end
    Soon()
end)
-- (a switch on the page: the list made again – your trinkets' procs in it or not, Buffs & procs' or not)
function ns.ProcRewatch() watch = nil; Soon() end
-- add / remove one of your own (a name or a spell ID; on you, or on your target)
function ns.AddProcBuff(text, target)
    text = ns.Trim(tostring(text or ""))
    if text == "" then return false end
    local id, name, ids = tonumber(text), text, {}
    if id then
        local get = C_Spell and C_Spell.GetSpellName
        local ok, n = pcall(get or GetSpellInfo, id)
        n = ok and Plain(n)
        if type(n) ~= "string" or n == "" then ns.Print("There's no spell with ID " .. id .. ".") return false end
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
    ns.Print(name .. " added to your own buffs. It shows while it's " .. (target and "on your target." or "on you."))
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
-- (round: with the art, the round'th of each place – the Test goes round them all, none on each other; the
-- second return: how many rounds there are)
local function Examples(round)
    round = round or 1
    local t, seen = {}, {}
    local off = type(db().procOff) == "table" and db().procOff or {}
    local PA = ns.ProcArt and ns.ProcArt.On() and ns.ProcArt
    local took = {}   -- (the art: one in each place – the side, just outside it, above – not all on each other)
    local rounds = 1
    local had = type(db().procHad) == "table" and db().procHad or {}
    local order = {}   -- (the ones you've had first: a frost mage sees Fingers of Frost, not Missile Barrage)
    for i, w in ipairs(Watch()) do order[#order + 1] = { w = w, i = i, t = PA and tonumber(had[w.name]) or 0 } end
    table.sort(order, function(a, b) if a.t ~= b.t then return a.t > b.t end return a.i < b.i end)   -- (the latest you've had first)
    for i, o in ipairs(order) do order[i] = o.w end
    for _, w in ipairs(order) do
        if not seen[w.name] and not off[w.name] and SpotOf(w.name) == 1 then
            local art = PA and PA.ArtOf(w.name)
            local place = art and (PA.TOP[art] and "top" or PA.OUT[art] and "out" or "side")
            seen[w.name] = true
            if place then
                took[place] = (took[place] or 0) + 1
                rounds = math.max(rounds, took[place])
                if took[place] == round then t[#t + 1] = w end
            elseif #t < 3 then t[#t + 1] = w end
        end
    end
    if #t == 0 and round == 1 then t = { { name = "Clearcasting", icon = 12536 } } end
    return t, rounds
end
local function Example2()
    local off = type(db().procOff) == "table" and db().procOff or {}
    for _, w in ipairs(Watch()) do if SpotOf(w.name) == 2 and not off[w.name] then return w end end
    return { name = "Spot 2", icon = 12536 }
end
-- Buffs & procs' example: one of yours that goes there, else a buff's picture
function SPOTS.Example3()
    local off = type(db().procOff) == "table" and db().procOff or {}
    for _, w in ipairs(Watch()) do if SpotOf(w.name) == 3 and not off[w.name] then return w end end
    return { name = "Buffs & procs", tex = "Interface\\Icons\\Spell_Holy_WordFortitude" }
end
function SPOTS.Show3(k)   -- (unlocked, the page open, the Test: its example, while the place is on)
    if not SPOTS.BuffsOn() then return end
    local w = SPOTS.Example3()
    Show(k, w.name, EntryIcon(w), nil, nil, true, 3, nil, 1, true)
end
function ns.ProcsMove(on)
    if on then
        if not On() and not SPOTS.BuffsOn() then return end
        for _, k in ipairs({ "pv1", "pv2", "pv3", "pv4", "pv5", "pv6", "pvB", "pvC" }) do Drop(k) end   -- (the page's examples make way)
        if On() then
            for i, w in ipairs((Examples())) do Show("ex" .. i, w.name, EntryIcon(w), w.press, (i == 2 and not (ns.ProcArt and ns.ProcArt.On())) and 2 or nil, true, 1, nil, i) end
            if Uses2() then local w = Example2(); Show("exB", w.name, EntryIcon(w), w.press, nil, true, 2, nil, 1) end
        end
        SPOTS.Show3("exC")
        Paint()
        local art = ns.ProcArt and ns.ProcArt.On()   -- (the art: one spot, the middle the pictures go round)
        for s, f in pairs(frames) do
            f:SetFrameStrata("HIGH")
            f.tag:SetText(SPOTS[s].buffs and "Buffs & procs" or art and "Class procs – their middle" or ("Procs – spot " .. s))
            if (art and s == 2) or (SPOTS[s].buffs and not SPOTS.BuffsOn()) then f.bg:Hide(); f.tag:Hide(); f:EnableMouse(false)   -- (the art: no spot 2)
            elseif f:IsShown() then f.bg:Show(); f.tag:Show(); f:EnableMouse(true); f:EnableMouseWheel(true) end
        end
    else
        for _, f in pairs(frames) do
            if f.dragging then f.dragging = nil; f:StopMovingOrSizing() end
            f:SetFrameStrata("LOW")
            f.bg:Hide(); f.tag:Hide()
            f:EnableMouse(false)
            f:EnableMouseWheel(false)
        end
        for _, k in ipairs({ "ex1", "ex2", "ex3", "ex4", "ex5", "ex6", "exB", "exC" }) do Drop(k) end
        if frames[1] then Paint() end
    end
end
-- /wx procs: two of your class's at once (the second with 2 stacks), 5 seconds
function ns.ProcsDemo()
    if ns.IsMoving() then ns.Print("Lock the bars first.") return end
    local names, seen = {}, {}
    for _, x in ipairs(Watch()) do if not seen[x.name] then seen[x.name] = true; names[#names + 1] = x.name end end
    ns.Print((On() and "Class procs are on." or "|cffff6060Class procs are off. Turn them on in Settings > Procs & cooldowns.|r")
        .. (#names > 0 and (" Watching " .. table.concat(names, ", ") .. ".") or " Nothing is watched for your class yet."))
    local PA = ns.ProcArt and ns.ProcArt.On()
    local _, rounds = Examples()
    if PA then   -- (the art: round them all, a place each – the side, outside, above – 4 s a round, counting down)
        local ROUND = 4
        for r = 1, rounds do
            C_Timer.After((r - 1) * ROUND, function()
                for i = 1, 6 do Drop("demo" .. i) end
                for i, w in ipairs((Examples(r))) do
                    Show("demo" .. i, w.name, EntryIcon(w), w.press, nil, i > 1, 1, nil, nil, true)
                    local _, e = Find("demo" .. i)
                    if e then e.t0, e.dur = GetTime(), ROUND end
                end
                Paint()
            end)
        end
        SPOTS.Show3("demoC")   -- (Buffs & procs: icons, beside the art)
        C_Timer.After(rounds * ROUND, function() for i = 1, 6 do Drop("demo" .. i) end; Drop("demoC") end)
        return
    end
    -- one after another, numbered in the order they line up (1, 2, 3), each sliding in
    for i, w in ipairs((Examples())) do
        C_Timer.After((i - 1) * 0.6, function()
            Show("demo" .. i, w.name, EntryIcon(w), w.press, (i == 2 and not (ns.ProcArt and ns.ProcArt.On())) and 2 or nil, i > 1, 1, nil, i, true)
        end)
    end
    if Uses2() then
        local w = Example2()
        C_Timer.After(1.8, function() Show("demoB", w.name, EntryIcon(w), w.press, nil, true, 2, nil, 1, true) end)
    end
    C_Timer.After(1.2, function() SPOTS.Show3("demoC") end)
    C_Timer.After(6, function() for _, k in ipairs({ "demo1", "demo2", "demo3", "demo4", "demo5", "demo6", "demoB", "demoC" }) do Drop(k) end end)
end
-- while the Class procs page is open: the examples where they'd be, numbered 1, 2, 3 in the order they line up –
-- a change on the page (space between, size, which way) shows at once
local preview
function ns.ProcsPreview(on)
    preview = on and true or nil
    if ns.IsMoving() then return end
    if on and (On() or SPOTS.BuffsOn()) then
        for i, w in ipairs(On() and (Examples()) or {}) do
            C_Timer.After((i - 1) * 0.25, function()
                if preview and not ns.IsMoving() then Show("pv" .. i, w.name, EntryIcon(w), w.press, (i == 2 and not (ns.ProcArt and ns.ProcArt.On())) and 2 or nil, true, 1, nil, i, true) end
            end)
        end
        if On() and Uses2() then local w = Example2(); Show("pvB", w.name, EntryIcon(w), w.press, nil, true, 2, nil, 1, true) end
        SPOTS.Show3("pvC")
    else
        for _, k in ipairs({ "pv1", "pv2", "pv3", "pv4", "pv5", "pv6", "pvB", "pvC" }) do Drop(k) end
    end
end
-- the look: "art" (the game's proc art round you) or icons; spot 1 not placed by you yet: to where that look
-- wants it (on you for the art, beside you for icons)
function ns.ProcLookSet(v)
    db().procLook = (v == "art") and "art" or nil
    if frames[1] then LoadPoint(frames[1], SPOTS[1].Where()) end   -- (each look its own place: the art the middle)
    BOX.dirty = true
    ns.Safe("procs", Scan)
    ns.ProcLayout()
end
-- /wx procs why: what WatchX sees – what's on the screen and why, your buffs now (name, ID, how long), what each
-- watched one says, and what the game lit up lately. Typed in a fight with a proc up, it shows that proc's ID.
function ns.ProcsWhy()
    local P = function(t) ns.Print("|cffffd100procs|r " .. t) end
    P("Class procs are " .. (On() and "on" or "off") .. " and Glowing action buttons " .. (db().procGame == true and "are on" or "are off")
        .. ". Your class is " .. tostring(Class()) .. ", and you're " .. ((InCombatLockdown and InCombatLockdown()) and "in a fight." or "out of a fight."))
    local up = {}
    for _, e in ipairs(active) do up[#up + 1] = e.name .. " [" .. e.key .. "]" end
    P(#up > 0 and ("Up on the screen now: " .. table.concat(up, ", ") .. ".") or "Nothing is up on the screen.")
    local buffs, A = {}, C_UnitAuras
    if A and A.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, a = pcall(A.GetAuraDataByIndex, "player", i, "HELPFUL")
            if not ok or type(a) ~= "table" then break end
            local d = tonumber((Field(a, "duration")))
            buffs[#buffs + 1] = tostring((Field(a, "name")) or "(hidden)") .. " " .. tostring((Field(a, "spellId")) or "?")
                .. (d and d > 0 and (" " .. math.floor(d) .. "s") or "")
        end
    end
    P(#buffs > 0 and ("Your buffs: " .. table.concat(buffs, ", ") .. ".") or "None of your buffs can be read now.")
    -- other ways in (in a fight the list above is hidden): your buffs by instance, and every known ID of the procs
    -- (classic, TBC, Wrath, Season of Discovery) asked one by one – the ones that answer are the ones Forever uses
    if A and A.GetUnitAuraInstanceIDs then
        local ok, list = pcall(A.GetUnitAuraInstanceIDs, "player", "HELPFUL")
        local ids = {}
        if ok and type(list) == "table" then
            for _, inst in ipairs(list) do
                local ok2, a = pcall(A.GetAuraDataByAuraInstanceID, "player", inst)
                ids[#ids + 1] = (ok2 and type(a) == "table") and (tostring((Field(a, "name")) or "?") .. " " .. tostring((Field(a, "spellId")) or "?")) or "?"
            end
        end
        P(ok and type(list) == "table" and ("Your buffs asked by instance (" .. #list .. "): " .. (#ids > 0 and table.concat(ids, ", ") or "none") .. ".")
            or "Your buffs can't be asked for by instance.")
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
        P(#hits > 0 and ("Known proc IDs on you now: " .. table.concat(hits, ", ") .. ".") or "No known proc ID is on you now.")
    end
    local said = {}
    for _, w in ipairs(Watch()) do
        local ok, v = pcall(w.check)
        said[#said + 1] = w.name .. " " .. (ok and (v == true and "yes" or v == false and "no" or v == nil and "can't tell" or tostring(v)) or "error")
    end
    P(#said > 0 and ("Procs watched, and whether each is up: " .. table.concat(said, ", ") .. ".") or "No procs are watched for your class.")
    P(#glows > 0 and ("The game lit up lately: " .. table.concat(glows, ", ") .. ".") or "The game hasn't lit up anything yet.")
    -- how secret the game keeps each one (Forever: some buffs can't be read by addons in a fight at all)
    local G = C_Secrets and C_Secrets.GetSpellAuraSecrecy
    if G then
        local names = {}
        for k, v in pairs(Enum and Enum.SecrecyLevel or {}) do names[v] = k end
        local sec = {}
        for _, w in ipairs(Watch()) do
            if w.ids and w.ids[1] then
                local ok, lv = pcall(G, w.ids[1])
                sec[#sec + 1] = w.name .. " " .. (ok and tostring(names[lv] or lv) or "?")
            end
        end
        local ok, ib = pcall(G, 11426)
        sec[#sec + 1] = "Ice Barrier " .. (ok and tostring(names[ib] or ib) or "?") .. " (to compare)"
        P("How secret the game keeps each one in a fight: " .. table.concat(sec, ", ") .. ".")
    end
    local ready, works, list, why = ns.ProcBoxInfo()
    P((ready and "The game's aura groups are on (In a fight too). The game shows them itself, so WatchX can't see when they're up."
            or "The game's aura groups are off, so most procs only show out of a fight.")
        .. (#list > 0 and (" Groups: " .. table.concat(list, ", ") .. ".") or " No groups are made yet.")
        .. (why and (" |cffff6060" .. why .. ".|r") or ""))
    if (BOX.mends or 0) > 0 then
        P(("The game locked the proc pictures %d times this session, so WatchX made new ones%s."):format(BOX.mends,
            (BOX.remakes or 0) > 0 and (", and made %d of the game's groups anew"):format(BOX.remakes) or ""))
    end
    local news = ns.AuraHeldList()
    P(#news > 0 and ("Auras WatchX picked up from the game's aura updates (UNIT_AURA): " .. table.concat(news, ", ") .. ".")
        or "No auras picked up from the game's aura updates (UNIT_AURA).")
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
    title:SetText("Procs & cooldowns")
    local sub = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
    sub:SetText("Procs, buffs you pick and spells coming off cooldown, shown mid-screen")
    local y, refresh = -50, {}
    local host = page   -- (where the rows go: the page, or Cooldown ready's own part – last, under the list)
    local function heading(text)
        y = y - 8
        local h = ns.SectionHead(host, L, y, text)
        y = y - 22
        return h
    end
    local function check(label, hint, get, set)
        local cb, name, rowH = ns.SwitchRow(host, L - 4, y + 2, label, hint)
        cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
        refresh[#refresh + 1] = function() cb:SetChecked(get()) end
        y = y - rowH
        return cb
    end
    -- a row with a button that steps through its choices
    local function choice(label, hint, opts, get, set)
        local right, _, rowH, cy = ns.CtrlRow(host, L - 4, y + 2, label, hint, 180)
        local b = Button(host, "", 180, 26)
        b:SetPoint("TOPRIGHT", host, "TOPLEFT", right, cy)
        ns.PickButton(b, label, opts, get, set, function() ns.ProcLayout() end)
        b:SetScript("OnShow", function() b.Paint() end)
        refresh[#refresh + 1] = function() b:GetScript("OnShow")(b) end
        y = y - rowH
        return b
    end
    -- an action on the right of its row (buttons: { text, width, onClick, tip } from the right)
    local function action(label, hint, buttons)
        local w = 0
        for i, t in ipairs(buttons) do w = w + t[2] + (i > 1 and 8 or 0) end
        local right, _, rowH, cy = ns.CtrlRow(host, L - 4, y + 2, label, hint, w)
        local out, x = {}, right
        for i, t in ipairs(buttons) do
            local b = Button(host, t[1], t[2], 26, t[3])
            b:SetPoint("TOPRIGHT", host, "TOPLEFT", x, cy)
            if t[4] then
                b:SetScript("OnEnter", function(self) K.Tip(self, t[1], t[4]) end)
                b:SetScript("OnLeave", GameTooltip_Hide)
            end
            x = x - t[2] - 8
            out[i] = b
        end
        y = y - rowH
        return unpack(out)
    end
    local function key(k) return function() return db()[k] ~= false end, function(v) db()[k] = v end end
    local function val(k, def) return function() return db()[k] or def end, function(v) db()[k] = (v ~= def) and v or nil end end
    -- a number you step yourself: – and +
    local function stepper(label, hint, key, def, step, lo, hi, unit)
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, label, hint, 108)
        local function get() return tonumber(db()[key]) or def end
        local st
        st = ns.Stepper(page, function(d)
            local v = math.max(lo, math.min(hi, get() + d * step))
            db()[key] = (v ~= def) and v or nil
            st.val:SetText(get() .. unit)
            ns.ProcLayout()
        end)
        st:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        refresh[#refresh + 1] = function() st.val:SetText(get() .. unit) end
        y = y - rowH
    end
    heading("SHOW")
    check("Class procs", "Shows it mid-screen when one of your class's procs comes up (Overpower, Clearcasting)", function() return db().procs ~= false end,
        function(v) db().procs = v; ns.Safe("procs", ns.ProcScan) end)
    choice("Look", "Icons, or the game's own patterns mid-screen",
        { { "icons", "Icons" }, { "art", "The game's proc art" } },
        function() return db().procLook == "art" and "art" or "icons" end, function(v) ns.ProcLookSet(v); if page.list then page.list() end end)
    check("In a fight too", "Keeps them showing while you fight. Off, most only show out of a fight",
        function() return ns.ProcSlotsOn() end, function(v) ns.ProcSlotsOn(v); ns.Safe("procs", ns.ProcScan) end)
    check("Glowing action buttons", "A spell the game makes glow on your action bars shows here too",
        function() return db().procGame == true end, function(v) db().procGame = v or nil end)
    do   -- its sound (here, not with the Enemies list's): the list, and a button to hear it, on the right
        local right, _, rowH, cy = ns.CtrlRow(page, L - 4, y + 2, "Sound", "Plays when a proc or buff comes up", 180)
        local play = FlatButton(page, ">", 26, 26, function() ns.TrySound(ns.SoundChoice("proc")) end)
        play:SetPoint("TOPRIGHT", page, "TOPLEFT", right, cy)
        play:SetScript("OnEnter", function(self) K.Tip(self, "Play it", "Sound") end)
        play:SetScript("OnLeave", GameTooltip_Hide)
        local sb = FlatButton(page, "", 148, 26)
        sb:SetPoint("TOPRIGHT", play, "TOPLEFT", -6, 0)
        function sb.Paint()
            local cur = ns.SoundChoice("proc")
            ns.DropText(sb, cur == "off" and "|cff808080Off|r" or ns.SoundLabel(cur))
        end
        sb:SetScript("OnClick", function(self) ns.ToggleSoundMenu(self, "proc", sb.Paint) end)
        sb.Paint()
        refresh[#refresh + 1] = sb.Paint
        y = y - rowH
    end
    action("Place them", "Move them with Unlock bars, and scroll on one to resize it", {
        { "Put them back", 120, function()
            for s, S in ipairs(SPOTS) do
                db()[(S.Where())] = nil
                if frames[s] then LoadPoint(frames[s], S.Where()) end
            end
        end, "Moves every proc spot back to where it started" },
        { "Test", 90, function() ns.ProcsDemo() end, "Shows a few of your procs for a moment (/wx procs)" } })
    local snd = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    snd:SetPoint("TOPLEFT", page, "TOPLEFT", L, y - 2)
    snd:SetText("Missing a proc of your class? Tell us its name on WatchX's CurseForge page")
    y = y - 26
    heading("LOOK")
    check("Glow round the icon", "A soft gold light that pulses on and around it",
        function() return db().procGlow ~= false end, function(v) db().procGlow = v; ns.ProcLayout() end)
    check("Name under the icon", "Its name, and what to press with it (Ice Lance)",
        function() return db().procText == true end, function(v) db().procText = v or nil; ns.ProcLayout() end)
    stepper("Size", "28 to 96, default 52", "procSize", 52, 4, 28, 96, " px")
    stepper("Proc art size", "50 to 200%. 100% is the game's own size", "procArtSize", 100, 10, 50, 200, " %")
    stepper("Proc art distance", "Further from the middle. 0 is where the game puts them", "procArtGap", 0, 5, -60, 160, " px")
    choice("Time left", "On each icon. Proc art drains toward its middle",
        { { "num", "Seconds" }, { "sweep", "A dark sweep" }, { "both", "Both" }, { "off", "Off" } }, TimeMode,
        function(v) db().procTime = (v ~= "num") and v or nil; ns.ProcLayout() end)
    choice("Opacity", nil, { { 1, "Full" }, { 0.85, "A little faded" }, { 0.7, "Faded" }, { 0.55, "Very faded" } }, val("procAlpha", 0.85))
    heading("PROC ICONS: HOW THEY LINE UP")
    choice("Spot 1 grows", "Where your procs go first", GROW, val("procGrow", "down"))
    choice("Spot 2 grows", "For the ones you send to spot 2 below", GROW, val("procGrow2", "center"))
    choice("Order", nil, { { "last", "In turn (newest last)" }, { "first", "Newest first" } }, val("procOrder", "last"))
    stepper("Space between", "-8 to 80, default 8. Below 0 their edges overlap", "procGap", 8, 2, -8, 80, " px")
    check("One at a time", "Only the newest in each spot. The next shows when it's gone",
        function() return db().procOne == true end, function(v) db().procOne = v or nil; ns.ProcLayout() end)
    heading("BUFFS & PROCS")
    local list   -- (the rows: last on the page, it grows when you add one)
    check("Buffs & procs", "Your own buffs, gear procs and racial in a spot of their own, as icons even with proc art. Off, they go with your class procs",
        function() return SPOTS.BuffsOn() end,
        function(v) if v then db().procBuffs = nil else db().procBuffs = false end; ns.ProcRewatch(); ns.ProcLayout(); if list then list() end end)
    check("Your gear's procs", "Buffs from the trinkets and weapons you wear, and from enchants like Crusader. No need to add them",
        function() return db().procGearOn ~= false end,
        function(v) if v then db().procGearOn = nil else db().procGearOn = false end; ns.ProcRewatch(); C_Timer.After(0.05, function() if list then list() end end) end)
    check("Your race's own", "Your racial (Blood Fury, Berserking, Stoneform) while it's on you",
        function() return db().procRaceOn ~= false end,
        function(v) if v then db().procRaceOn = nil else db().procRaceOn = false end; ns.ProcRewatch(); C_Timer.After(0.05, function() if list then list() end end) end)
    choice("Buffs & procs grow", nil, GROW, val("procGrow3", "left"))
    heading("YOUR OWN BUFFS")
    local target = false
    -- (the box on the left, its buttons ending where the switches do)
    local eb = CreateFrame("EditBox", "WatchXProcAdd", page, "InputBoxTemplate")
    eb:SetSize(256, 20)   -- (to 14 short of On me)
    eb:SetPoint("TOPLEFT", page, "TOPLEFT", L + 6, y - 3)
    eb:SetAutoFocus(false)
    eb:SetMaxLetters(60)
    local where = Button(page, "", 130, 26)   -- (a buff on you, or on your target – picked from a list)
    ns.PickButton(where, "Watch it", { { "me", "On me" }, { "target", "On my target" } },
        function() return target and "target" or "me" end, function(v) target = v == "target" end)
    local function add()
        if ns.AddProcBuff(eb:GetText(), target) then eb:SetText(""); if list then list() end end
        eb:ClearFocus()
    end
    eb:SetScript("OnEnterPressed", add)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    local addB = Button(page, "Add", 60, 26, add)
    -- or picked from a list: your race's, your trinkets' and weapons', weapon enchants, potions
    local sug = Button(page, "Suggestions", 110, 26, function(self)
        if ns.ProcSuggest then ns.ProcSuggest.Menu(self, function() if list then list() end end) end
    end)
    sug:SetPoint("TOPRIGHT", page, "TOPLEFT", L + 592, y)
    addB:SetPoint("RIGHT", sug, "LEFT", -8, 0)
    where:SetPoint("RIGHT", addB, "LEFT", -8, 0)
    page.procSuggest = sug
    y = y - 34
    local note = page:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", page, "TOPLEFT", L, y)
    note:SetWidth(588)
    note:SetJustifyH("LEFT")
    local A = ns.C.accent
    local acc = ("|cff%02x%02x%02x"):format(math.floor(A[1] * 255), math.floor(A[2] * 255), math.floor(A[3] * 255))
    note:SetText("A buff's name or spell ID, like " .. acc .. "Bloodlust|r, or " .. acc .. "Hunter's Mark|r on your target. "
        .. acc .. "Suggestions|r has your racial, gear procs, enchants and potions. "
        .. "Once WatchX has seen it out of a fight, it finds it in fights too.")
    y = y - 38
    -- Cooldown ready: a part of its own, last on the page – under the list (it grows when you add a buff)
    local cdBox = CreateFrame("Frame", nil, page)
    cdBox:SetSize(10, 10)
    local cdH, cdHead
    do
        local keepY = y
        host, y = cdBox, 0
        cdHead = ns.SectionHead(page, L, -8, "COOLDOWN READY")   -- (on the page for a card of its own: placed with the box)
        y = y - 30
        check("Cooldown ready", "When one of your spells is off cooldown, its icon pops up mid-screen and fades",
            function() return db().cdPulse ~= false end, function(v) db().cdPulse = v; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end)
        check("Its name under it", nil, function() return db().cdPulseName ~= false end,
            function(v) db().cdPulseName = v; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end)
        check("A sound with it", nil, function() return db().cdPulseSound == true end, function(v) db().cdPulseSound = v end)
        check("A frame round it", "A gold edge like WoW Forever's frames. Off, just the icon and its glow",
            function() return db().cdPulseFrame == true end, function(v) db().cdPulseFrame = v; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end)
        choice("Its size", "Or scroll on it in Unlock bars", { { 40, "Small (40)" }, { 56, "Medium (56)" }, { 72, "Big (72)" }, { 96, "Huge (96)" } },
            function() return ns.CdPulseSize() end, function(v) db().cdPulseSize = v; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end)
        choice("It stays", "Before it starts to fade", { { 0, "No time" }, { 0.45, "A moment (0.5 s)" }, { 1, "1 s" }, { 2, "2 s" }, { 3, "3 s" } },
            function() return ns.CdPulseHold() end, function(v) db().cdPulseHold = (v ~= 0.45) and v or nil; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end)
        choice("Fade-out time", "Default 0.6 s", { { 0.3, "0.3 s" }, { 0.6, "0.6 s" }, { 1, "1 s" }, { 1.5, "1.5 s" }, { 2.5, "2.5 s" } },
            function() return ns.CdPulseFade() end, function(v) db().cdPulseFade = (v ~= 0.6) and v or nil; if ns.RefreshCdPulse then ns.RefreshCdPulse() end end)
        choice("Cooldowns from", "Shorter cooldowns are left out. Default 5 s", { { 3, "3 s" }, { 5, "5 s" }, { 10, "10 s" }, { 20, "20 s" }, { 30, "30 s" } },
            function() return tonumber(db().cdPulseMin) or 5 end, function(v) db().cdPulseMin = v end)
        action("Test", "Shows three for a moment (/wx pulse). Move it with Unlock bars", { { "Test", 90, function() ns.CdPulseDemo() end } })
        y = y - 6
        cdH = -y
        host, y = page, keepY
    end
    local _, cls = UnitClass("player")
    heading("WHAT SHOWS")
    local top, rows = y, {}
    local RIGHT, ROWH = L + 592, 32   -- (the rows' buttons end where the switches do)
    local function Row(i)
        if rows[i] then return rows[i] end
        local r = {}
        r.cb = ns.CheckBox(page); r.cb:SetSize(26, 26)
        r.icon = page:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(22, 22); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.icon:SetPoint("LEFT", r.cb, "RIGHT", 4, 0)
        r.spot = Button(page, "", 140, 26)   -- (where it shows: Spot 1, Spot 2 – a buff: Buffs & procs too)
        ns.PickButton(r.spot, "Where it shows", function()
                local art = ns.ProcArt and ns.ProcArt.On()
                if r.nm and SPOTS.buffs[r.nm] and SPOTS.BuffsOn() then
                    return art and { { 3, "Buffs & procs" }, { 1, "Proc art" } } or { { 3, "Buffs & procs" }, { 1, "Spot 1" }, { 2, "Spot 2" } }
                end
                return { { 1, "Spot 1" }, { 2, "Spot 2" } }
            end,
            function() return r.nm and SpotOf(r.nm) or 1 end,
            function(v)
                if not r.nm then return end
                db().procSpot = type(db().procSpot) == "table" and db().procSpot or {}
                if SPOTS.buffs[r.nm] and SPOTS.BuffsOn() then db().procSpot[r.nm] = (v == 1 or v == 2) and v or nil   -- (3: as standard)
                else db().procSpot[r.nm] = v == 2 and 2 or nil end
            end, function() ns.Safe("procs", ns.ProcScan); ns.ProcLayout(); if list then list() end end)
        r.x = Button(page, "x", 26, 26)   -- (one of yours: off the list – a cross; its text kept for a test or a macro)
        local xfs = r.x.GetFontString and r.x:GetFontString()
        if xfs then xfs:SetAlpha(0) end
        local cross = ns.Icon(r.x, "close", 10, ns.C.muted, "OVERLAY")
        cross:SetPoint("CENTER", r.x, "CENTER", 0, 0)
        r.pic = Button(page, "", 140, 26)   -- (the game's proc art: which picture)
        r.name = page:CreateFontString(nil, "OVERLAY")
        r.name:SetFontObject(ns.FontObj("GameFontHighlight"))
        r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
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
                local ry = top - (n - 1) * ROWH
                r.cb:ClearAllPoints(); r.cb:SetPoint("TOPLEFT", page, "TOPLEFT", L - 4, ry)
                r.icon:SetTexture((w.ids and EntryIcon(w)) or Icon(w.icon or nm) or "Interface\\Icons\\INV_Misc_QuestionMark")
                local hint = w.own and ("added by you, " .. (w.own.target and "on your target" or "on you"))
                    or (w.gear and (w.gear == "race" and "your race's own" or w.gear == "weapon" and "your weapon's proc" or "your trinket's proc"))
                    or (w.aura and "on your target" or w.reactive and "when you can use it" or "a buff on you")
                r.name:SetText(nm .. "  |cffa0a0a0" .. hint .. (w.press and (", press " .. w.press) or "") .. "|r")
                r.cb:SetChecked(not (type(db().procOff) == "table" and db().procOff[nm]))
                r.cb:SetScript("OnClick", function(self)
                    db().procOff = type(db().procOff) == "table" and db().procOff or {}
                    db().procOff[nm] = (not self:GetChecked()) or nil
                    ns.Safe("procs", ns.ProcScan)
                end)
                r.nm = nm
                r.spot.Paint()
                r.x:SetShown(w.own ~= nil)
                r.x:SetScript("OnClick", function() ns.RemoveProcBuff(nm); list() end)
                for _, o in ipairs({ r.cb, r.icon, r.spot, r.name }) do o:Show() end
                local PA = ns.ProcArt and ns.ProcArt.On() and ns.ProcArt
                -- (with the art: a picture to pick – a buff of yours: where it goes too, the picture beside it)
                local buff = SPOTS.buffs[nm] and SPOTS.BuffsOn()
                local picOn, spotOn = PA and (not buff or SpotOf(nm) == 1) and true or false, (not PA or buff) and true or false
                r.pic:SetShown(picOn)
                r.spot:SetShown(spotOn)
                -- (from the right: the picture, or the spot in its place – a buff of yours with the art: the spot left of
                -- the picture – then the cross, on one of yours)
                r.pic:ClearAllPoints(); r.pic:SetPoint("TOPRIGHT", page, "TOPLEFT", RIGHT, ry)
                r.spot:ClearAllPoints(); r.spot:SetPoint("TOPRIGHT", page, "TOPLEFT", RIGHT - ((PA and buff) and 148 or 0), ry)
                local first = spotOn and r.spot or r.pic
                r.x:ClearAllPoints(); r.x:SetPoint("RIGHT", first, "LEFT", -8, 0)
                r.name:ClearAllPoints()
                r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
                r.name:SetPoint("RIGHT", w.own and r.x or first, "LEFT", -12, 0)
                if PA then
                    ns.DropText(r.pic, (PA.ArtOf(nm):gsub("_", " ")))
                    r.pic:SetScript("OnClick", function()
                        PA.Pick(nm, function(art)
                            db().procArtFor = type(db().procArtFor) == "table" and db().procArtFor or {}
                            db().procArtFor[nm] = art
                            list()
                            ns.Safe("procs", ns.ProcScan)   -- (a side one for a top one: the places again)
                            ns.ProcLayout()
                        end)
                    end)
                end
            end
        end
        for i = n + 1, #rows do
            local r = rows[i]
            for _, o in ipairs({ r.cb, r.icon, r.spot, r.x, r.name, r.pic }) do o:Hide() end
        end
        if n == 0 then n = 1 end
        page.noneText = page.noneText or page:CreateFontString(nil, "OVERLAY", "GameFontDisable")
        page.noneText:SetPoint("TOPLEFT", page, "TOPLEFT", L, top)
        page.noneText:SetText("None for your " .. tostring(cls or "class"):lower() .. " yet. Add your own above")
        page.noneText:SetShown(not next(seen))
        local bottom = top - n * ROWH - 18
        cdBox:ClearAllPoints()
        cdBox:SetPoint("TOPLEFT", page, "TOPLEFT", 0, bottom)
        cdHead:ClearAllPoints()
        cdHead:SetPoint("TOPLEFT", page, "TOPLEFT", L, bottom - 8)
        page.contentH = -bottom + cdH + 24
        page:SetHeight(math.max(200, page.contentH))
        if ns.PageCards then ns.PageCards(page) end
    end
    refresh[#refresh + 1] = list
    page.list = list
    list()
    page:SetScript("OnShow", function() for _, fn in ipairs(refresh) do fn() end; ns.ProcsPreview(true) end)
    page:SetScript("OnHide", function() ns.ProcsPreview(false) end)
    ns.AddTab("procs", page, true)
end
