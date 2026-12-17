-- WatchX: /wx procart – a test of the game's own proc art (the pictures it shows round you on a proc). Every one
-- we know of, each in a box with its name: the ones your client has show a picture, the rest stay blank. Tells us
-- which can be used for the class procs' "the game's proc art" look.
local _, ns = ...
local A = {}
ns.ProcArt = A

-- the game's proc art pictures by file number (the client draws them by number, not by name: Backlash is 460830)
A.ART = {
    { "Arcane_Missiles", 449486 }, { "Blood_Surge", 449487 }, { "Brain_Freeze", 449488 }, { "Frozen_Fingers", 449489 },
    { "Hot_Streak", 449490 }, { "Imp_Empowerment", 449491 }, { "Nightfall", 449492 }, { "Sudden_Death", 449493 },
    { "Sword_and_Board", 449494 }, { "Art_of_War", 450913 }, { "Eclipse_Moon", 450914 }, { "Eclipse_Sun", 450915 },
    { "Focus_Fire", 450916 }, { "GenericArc_01", 450917 }, { "GenericArc_02", 450918 }, { "GenericArc_03", 450919 },
    { "GenericArc_04", 450920 }, { "GenericArc_05", 450921 }, { "GenericArc_06", 450922 }, { "GenericTop_01", 450923 },
    { "GenericTop_02", 450924 }, { "Grand_Crusader", 450925 }, { "Lock_and_Load", 450926 },
    { "Maelstrom_Weapon", 450927 }, { "Master_Marksman", 450928 }, { "Natures_Grace", 450929 }, { "Rime", 450930 },
    { "Slice_and_Dice", 450931 }, { "Sudden_Doom", 450932 }, { "Surge_of_Light", 450933 }, { "Impact", 457658 },
    { "Killing_Machine", 458740 }, { "Molten_Core", 458741 }, { "Daybreak", 459313 }, { "Hand_of_Light", 459314 },
    { "Backlash", 460830 }, { "Fury_of_Stormrage", 460831 }, { "Dark_Transformation", 461878 },
    { "Shooting_Stars", 463452 }, { "Fulmination", 467696 }, { "Serendipity", 469752 }, { "Berserk", 510822 },
    { "Feral_OmenOfClarity", 510823 }, { "Blood_Boil", 511104 }, { "Necropolis", 511105 }, { "Denounce", 511469 },
    { "Surge_of_Darkness", 592058 }, { "Dark_Tiger", 603338 }, { "White_Tiger", 603339 }, { "Monk_Ox", 623950 },
    { "Monk_Serpent", 623951 }, { "Monk_Tiger", 623952 }, { "Shadow_of_Death", 627609 }, { "Ultimatum", 627610 },
    { "Shadow_Word_Insanity", 656728 }, { "Tooth_and_Claw", 774420 }, { "Backlash_Green", 801266 },
    { "Imp_Empowerment_Green", 801267 }, { "Molten_Core_Green", 801268 }, { "Predatory_Swiftness", 898423 },
    { "Raging_Blow", 962497 }, { "Monk_BlackoutKick", 1001511 }, { "Monk_TigerPalm", 1001512 },
    { "Arcane_Missiles_1", 1027131 }, { "Arcane_Missiles_2", 1027132 }, { "Arcane_Missiles_3", 1027133 },
    { "Monk_Ox_2", 1028091 }, { "Monk_Ox_3", 1028092 }, { "Maelstrom_Weapon_1", 1028136 },
    { "Maelstrom_Weapon_2", 1028137 }, { "Maelstrom_Weapon_3", 1028138 }, { "Maelstrom_Weapon_4", 1028139 },
    { "Thrill_of_the_Hunt_1", 1029138 }, { "Thrill_of_the_Hunt_2", 1029139 }, { "Thrill_of_the_Hunt_3", 1029140 },
    { "Bandits_Guile", 1030393 }, { "Echo_of_the_Elements", 1057288 }, { "Predatory_Swiftness_Green", 1518303 },
    { "Demonic_Core", 2851787 }, { "High_Tide", 2851788 }, { "Demonic_Core_Vertical", 2888300 },
    { "Essence_Burst", 4699056 }, { "Snapfire", 4699057 }, { "Arcane_Soul", 6160020 }, { "Hyperthermia", 6160021 },
}
A.NAMES, A.ID, A.BYID = {}, {}, {}
for i, a in ipairs(A.ART) do A.NAMES[i] = a[1]; A.ID[a[1]] = a[2]; A.BYID[a[2]] = a[1] end

local COLS, ROWS, CELL = 6, 4, 104
local PER = COLS * ROWS

-- its file number (nil: not one of ours)
-- a side picture turned to lie on top (its ice spikes down to you): Fingers of Frost's ice above, for a frozen target
A.TURN = { Frozen_Fingers_Top = "Frozen_Fingers" }
for k, from in pairs(A.TURN) do A.ID[k] = A.ID[from] end
function A.Has(name) return A.ID[name] end

-- the game's own proc shown on you: its picture's file number, kept (/wx procart lists them) – the way to know the
-- ones we haven't got
do
    local f = CreateFrame("Frame")
    pcall(f.RegisterEvent, f, "SPELL_ACTIVATION_OVERLAY_SHOW")
    f:SetScript("OnEvent", function(_, _, spellID, file)
        if issecretvalue and (issecretvalue(spellID) or issecretvalue(file)) then return end   -- (asked first: nothing done with a hidden one)
        spellID = tonumber(spellID)
        if not (spellID and file) or not ns.db then return end
        if type(ns.db.procArtSeen) ~= "table" then ns.db.procArtSeen = {} end
        ns.db.procArtSeen[spellID] = file
    end)
end

local win, page = nil, 1
local function Paint()
    local first = (page - 1) * PER
    local pages = math.ceil(#A.NAMES / PER)
    for i, c in ipairs(win.cells) do
        local name = A.NAMES[first + i]
        if name then
            local id = A.ID[name]
            c.tex:SetTexture(nil)
            c.tex:SetTexture(id)
            c.tex:SetVertexColor(1, 1, 1, 1)
            c.name:SetText((name:gsub("_", " ")))
            c.kind:SetText(tostring(id))
            c.full = name
            -- picking: the one it has now in the accent
            local ac, card, line = ns.C.accent, ns.C.card, ns.C.line
            if win.pick and name == win.cur then c.box:Fill(ac[1], ac[2], ac[3], 0.13); c.box:Edge(ac[1], ac[2], ac[3], 0.6)
            else c.box:Fill(card[1], card[2], card[3], 1); c.box:Edge(line[1], line[2], line[3], 1) end
            c:Show()
        else
            c:Hide()
        end
    end
    win.pageText:SetText(("Page %d of %d · %d pictures"):format(page, pages, #A.NAMES))
    win.prev:SetEnabled(page > 1)
    win.next:SetEnabled(page < pages)
end
local function Build()
    local K = ns.Kit
    win = CreateFrame("Frame", "WatchXProcArt", UIParent)
    win:SetSize(COLS * CELL + 36, ROWS * (CELL + 14) + 110)
    win:SetPoint("CENTER")
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(self) self:StartMoving() end)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    K.Window(win, "The game's proc art – a test")
    K.CloseX(win)
    tinsert(UISpecialFrames, "WatchXProcArt")
    local hint = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    hint:SetPoint("TOPLEFT", win, "TOPLEFT", 18, -40)
    hint:SetPoint("RIGHT", win, "RIGHT", -18, 0)
    hint:SetJustifyH("LEFT")
    hint:SetText("A picture: your client has it. Blank: it hasn't. The small number is the picture's file in the game.")
    win.cells = {}
    for i = 1, PER do
        local c = CreateFrame("Button", nil, win)
        c:SetSize(CELL - 6, CELL + 8)
        local col, row = (i - 1) % COLS, math.floor((i - 1) / COLS)
        c:SetPoint("TOPLEFT", win, "TOPLEFT", 18 + col * CELL, -62 - row * (CELL + 14))
        -- a card round the picture and its name, lighter under the mouse
        c.box = ns.RoundBox(c, 6)
        ns.RoundBox(c, 6, "HIGHLIGHT"):Fill(1, 1, 1, 0.05)
        c.tex = c:CreateTexture(nil, "ARTWORK")
        c.tex:SetPoint("TOP", c, "TOP", 0, -4)
        c.tex:SetSize(CELL - 14, CELL - 14)
        c.tex:SetBlendMode("ADD")
        c.name = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.name:SetFontObject(ns.FontObj("GameFontHighlightSmall"))
        c.name:SetPoint("BOTTOM", c, "BOTTOM", 0, 5)
        c.name:SetWidth(CELL - 14)
        c.name:SetWordWrap(false)
        c.kind = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        c.kind:SetFontObject(ns.FontObj("GameFontDisableSmall"))
        c.kind:SetPoint("TOPRIGHT", c, "TOPRIGHT", -6, -5)
        c:SetScript("OnEnter", function(self)
            K.Tip(self, self.full and self.full:gsub("_", " ") or "", "File " .. tostring(A.ID[self.full]))
        end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        c:SetScript("OnClick", function(self)   -- (picking one for a proc: that one)
            if win.pick and self.full then local done = win.pick; win.pick = nil; win:Hide(); done(self.full) end
        end)
        win.cells[i] = c
    end
    win.prev = K.Button(win, "< Back", 90, 24, function() page = math.max(1, page - 1); Paint() end)
    win.prev:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 18, 16)
    win.next = K.Button(win, "Next >", 90, 24, function() page = page + 1; Paint() end)
    win.next:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -18, 16)
    win.pageText = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    win.pageText:SetFontObject(ns.FontObj("GameFontDisableSmall"))
    win.pageText:SetPoint("BOTTOM", win, "BOTTOM", 0, 22)
    win.std = K.Button(win, "Standard", 90, 24, function()   -- (picking: back to the one WatchX picked)
        if win.pick then local done = win.pick; win.pick = nil; win:Hide(); done(nil) end
    end)
    win.std:SetPoint("LEFT", win.prev, "RIGHT", 8, 0)
    win.std:Hide()
    win.hint = hint
    win:HookScript("OnHide", function() win.pick = nil end)
    win:Hide()
end
-- /wx procart: the window, and in chat the procs the game has shown you
function A.Test()
    if not win then Build() end
    page = 1
    win.pick = nil
    win.std:Hide()
    win.hint:SetText("A picture: your client has it. Blank: it hasn't. The small number is the picture's file in the game.")
    win:Show()
    Paint()
    local P = ns.Print or print
    P(("The window shows %d of the game's proc art patterns, by file number. A blank box is one your client doesn't have."):format(#A.NAMES))
    local seen = {}
    for id, file in pairs(type(ns.db and ns.db.procArtSeen) == "table" and ns.db.procArtSeen or {}) do
        local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
        seen[#seen + 1] = tostring(n or id) .. " = " .. tostring(A.BYID[tonumber(file)] or file)
    end
    P(#seen > 0 and ("Proc art the game has shown you: " .. table.concat(seen, ", ") .. ".")
        or "The game hasn't shown you any proc art yet. Get a proc like Clearcasting, then type /wx procart again.")
end
function A.Page(n) page = n; if win then Paint() end end   -- (tests)
-- pick a picture for a proc: the window, a click on one – done(art) (nil: Standard, the one WatchX picked)
function A.Pick(name, done)
    if not win then Build() end
    local cur = A.ArtOf(name)
    page = 1
    for i, n in ipairs(A.NAMES) do if n == cur then page = math.floor((i - 1) / PER) + 1 end end
    win:Show()
    win.pick, win.cur = done, cur
    win.std:Show()
    local a = ns.C.accent
    win.hint:SetText(("|cff%02x%02x%02x%s|r: click a picture for it – now %s. Standard: the one WatchX picked."):format(
        math.floor(a[1] * 255), math.floor(a[2] * 255), math.floor(a[3] * 255), tostring(name), (cur:gsub("_", " "))))
    Paint()
end

-- ---------------------------------------------------------------- the class procs' look: the game's proc art
-- Settings > Procs & cooldowns > Look: "The game's proc art" – each proc as the game's own pattern round the spot
-- instead of an icon, as the game does: in the middle of the screen (spot 1 – all of them, no spot 2), a side one on
-- both sides (the right one mirrored), a top one above; two of a kind on top of each other.
-- (the ones drawn for the top: the rest are for the sides)
A.TOP = { Blood_Surge = true, Brain_Freeze = true, Rime = true, Frozen_Fingers_Top = true, Focus_Fire = true, GenericTop_01 = true, GenericTop_02 = true,
    Grand_Crusader = true, Maelstrom_Weapon = true, Maelstrom_Weapon_1 = true, Maelstrom_Weapon_2 = true,
    Maelstrom_Weapon_3 = true, Maelstrom_Weapon_4 = true, Sword_and_Board = true }
-- the big flame ones sit a little further out than the rest (Hot Streak round Fingers of Frost, as the game showed
-- them together) – by the picture, not by how many are up, so one never moves because another came
A.OUT = { Hot_Streak = true, Imp_Empowerment = true, Imp_Empowerment_Green = true, Molten_Core = true,
    Molten_Core_Green = true, Backlash = true, Backlash_Green = true, Sudden_Death = true, Art_of_War = true,
    Lock_and_Load = true, Killing_Machine = true }
-- one stack: the left one alone; two: both sides – no number (Fingers of Frost, as the game)
A.HALF = { Frozen_Fingers = true }
-- each proc's picture (the game's own where there is one)
A.FOR = {
    Execute = "Sudden_Death", Overpower = "Blood_Surge", Revenge = "Grand_Crusader", ["Victory Rush"] = "GenericArc_01",
    Bloodthrill = "GenericArc_04",
    Riposte = "GenericArc_02", Shank = "GenericArc_06", ["Remorseless Attacks"] = "GenericTop_01",
    Counterattack = "GenericArc_03", ["Mongoose Bite"] = "GenericArc_04", ["Rapid Killing"] = "Focus_Fire",
    ["Quick Shots"] = "Lock_and_Load",
    ["Missile Barrage"] = "Arcane_Missiles", ["Heating Up"] = "Hot_Streak", ["Fingers of Frost"] = "Frozen_Fingers",
    ["Frost Nova / Freeze"] = "Frozen_Fingers_Top",   -- (ice alone above: Brain Freeze has fire in it)
    ["Hammer of Wrath"] = "GenericArc_01", Exorcism = "Art_of_War", ["Infusion of Light"] = "GenericTop_01",
    ["Unsealed Wrath"] = "Grand_Crusader",
    ["Focused Casting"] = "GenericArc_06", ["Searing Light"] = "GenericTop_01",
    ["Maelstrom Weapon"] = "Maelstrom_Weapon",
    ["Shadow Trance"] = "Nightfall", Decimation = "Imp_Empowerment",
    Eclipse = "Eclipse_Sun", ["Nature's Grace"] = "GenericTop_01",
    Revelation = "GenericTop_02", Clearcasting = "GenericArc_05",
}
local SPARE = { "GenericArc_01", "GenericArc_02", "GenericArc_03", "GenericArc_04", "GenericArc_05", "GenericArc_06" }
function A.On() return ns.db ~= nil and ns.db.procLook == "art" end
-- a proc's picture: its own, else one of the plain arcs (the same one each time for the same name)
function A.ArtOf(name)
    name = tostring(name or "")
    local mine = ns.db and type(ns.db.procArtFor) == "table" and ns.db.procArtFor[name]
    if mine and A.ID[mine] then return mine end   -- (the one you picked)
    if A.FOR[name] then return A.FOR[name] end
    local n = 0
    for i = 1, #name do n = n + name:byte(i) end
    return SPARE[n % #SPARE + 1]
end
-- where each goes: names -> { art, top } (step: how many of its kind before it – kept for the record, not used)
function A.Places(names)
    local t, count = {}, { side = 0, top = 0 }
    for _, n in ipairs(names) do
        if not t[n] then
            local art = A.ArtOf(n)
            local kind = A.TOP[art] and "top" or "side"
            t[n] = { art = art, top = kind == "top", step = count[kind] }
            count[kind] = count[kind] + 1
        end
    end
    return t
end
-- the two pictures (left and right, or the top one) on a frame, each breathing slowly (the game's animation)
function A.Pieces(parent)
    local p = { anims = {} }
    for _, k in ipairs({ "a", "b" }) do
        local t = parent:CreateTexture(nil, "ARTWORK", nil, 3)
        t:SetBlendMode("ADD")
        t:Hide()
        local ag = t:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local x = ag:CreateAnimation("Alpha")
        x:SetFromAlpha(1); x:SetToAlpha(0.6); x:SetDuration(0.9)
        if x.SetSmoothing then x:SetSmoothing("IN_OUT") end
        p[k], p.anims[#p.anims + 1] = t, ag
    end
    return p
end
-- put them round `at` (the spot) as the game does: a frame 256 across in the middle; a side one 128 x 256 against its
-- left edge (and mirrored against its right), a top one 256 x 128 on its top edge. Two of a kind: on top of each
-- other, as in the game. Proc art size scales it, Proc art distance moves them out from the middle.
function A.Fit(p, at, art, top)
    local d = ns.db or {}
    local scale = math.max(50, math.min(200, tonumber(d.procArtSize) or 100)) / 100
    local long, short = 204.8 * scale, 102.4 * scale   -- (the game's own: 256 and 128 at 0.8)
    local R = long / 2 + math.max(-60, math.min(160, tonumber(d.procArtGap) or 0))
    local id = A.ID[art] or A.ID.GenericArc_05
    p.a:SetTexture(id); p.b:SetTexture(id)
    p.a:ClearAllPoints(); p.b:ClearAllPoints()
    if top then
        p.a:SetSize(long, short)
        p.ca = A.TURN[art] and { 0, 1, 1, 1, 0, 0, 1, 0 } or { 0, 1, 0, 1 }   -- (turned: the side one a quarter clockwise)
        p.a:SetTexCoord(unpack(p.ca))
        p.a:SetPoint("BOTTOM", at, "CENTER", 0, R)
        p.b:Hide()
    else
        p.a:SetSize(short, long); p.b:SetSize(short, long)
        p.ca, p.cb = { 0, 1, 0, 1 }, { 1, 0, 0, 1 }
        p.a:SetTexCoord(unpack(p.ca)); p.b:SetTexCoord(unpack(p.cb))
        local out = R + (A.OUT[art] and short or 0)   -- (the flame ones: outside the others – a picture's width further, as the game)
        p.a:SetPoint("RIGHT", at, "CENTER", -out, 0)
        p.b:SetPoint("LEFT", at, "CENTER", out, 0)
        p.b:Show()
    end
    p.a:Show()
    p.art, p.top, p.id = art, top, id
end
-- a faint copy of the pictures (what's run out, while they count down)
function A.Shade(p, d, on)
    d.a:SetTexture(p.id); d.b:SetTexture(p.id)
    d.a:ClearAllPoints(); d.a:SetAllPoints(p.a); d.a:SetTexCoord(unpack(p.ca or { 0, 1, 0, 1 }))
    d.b:ClearAllPoints(); d.b:SetAllPoints(p.b); d.b:SetTexCoord(unpack(p.cb or { 1, 0, 0, 1 }))
    d.a:SetShown(on); d.b:SetShown(on and not p.top)
end
function A.Pulse(p, on)
    for _, g in ipairs(p.anims) do
        if on and not g:IsPlaying() then g:Play() elseif not on then g:Stop() end
    end
end
-- one of WatchX's proc frames (Dress'd: icon, edge, glow …) worn as the art, or back as an icon
-- the pictures cut to the time left: a soft-edged mask on the bar's fill (the ones in Media/, made by make_masks.py)
-- – it glides between screen pixels, where a clipping frame moved a whole pixel at a time and stuttered on a long
-- proc. c: { L, R } the frames holding p.a and p.b; fill: the hidden bar's fill; on: counting down
local MASK = { v = "Interface\\AddOns\\WatchX\\Media\\drain_v", h = "Interface\\AddOns\\WatchX\\Media\\drain_h" }
function A.Drain(c, p, fill, on)
    for _, x in ipairs({ c.L, c.R }) do if x.SetClipsChildren then x:SetClipsChildren(false) end end
    if not (c.L.CreateMaskTexture and p.a.AddMaskTexture) then return end
    if not c.mL then
        c.mL, c.mR = c.L:CreateMaskTexture(), c.R:CreateMaskTexture()
        for _, m in ipairs({ c.mL, c.mR }) do
            if m.SetSnapToPixelGrid then m:SetSnapToPixelGrid(false) end
            if m.SetTexelSnappingBias then m:SetTexelSnappingBias(0) end
        end
    end
    if fill and A.Locked(fill) then A.noDrain = true end   -- (locked: nothing hung on it)
    on = on and fill and not A.noDrain and true or false
    if on and not c.fillFree then   -- (the bar's fill off the pixel grid too: the masks hang on it, and followed its steps)
        if fill.SetSnapToPixelGrid then pcall(fill.SetSnapToPixelGrid, fill, false) end
        if fill.SetTexelSnappingBias then pcall(fill.SetTexelSnappingBias, fill, 0) end
        c.fillFree = true
    end
    for _, x in ipairs({ { p.a, c.mL }, { p.b, c.mR } }) do
        local t, m = x[1], x[2]
        m:SetTexture(p.top and MASK.h or MASK.v, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:ClearAllPoints()
        if on then m:SetAllPoints(fill) else m:SetAllPoints(t) end
        if on and not c.masked then t:AddMaskTexture(m) elseif not on and c.masked then t:RemoveMaskTexture(m) end
    end
    c.masked = on
end
-- WatchX's own count down on a frame's pictures (the Test: the game has no time for it) – a duration of our own
-- (start, how long) driving a hidden bar from the middle out, the pictures cut to it as in a fight; nil: whole ones
function A.Clock(f, p, t0, dur)
    local c = f.wxTime
    if not c then
        c = { bar = CreateFrame("StatusBar", nil, f), L = CreateFrame("Frame", nil, f), R = CreateFrame("Frame", nil, f), dim = {} }
        local bar = c.bar
        if bar.SetFillStyle then
            local center = Enum and Enum.StatusBarFillStyle and Enum.StatusBarFillStyle.Center
            if not (center and pcall(bar.SetFillStyle, bar, center)) then pcall(bar.SetFillStyle, bar, "CENTER") end
        end
        if bar.SetStatusBarTexture then pcall(bar.SetStatusBarTexture, bar, "Interface\\Buttons\\WHITE8x8") end
        if bar.SetStatusBarColor then pcall(bar.SetStatusBarColor, bar, 0, 0, 0, 0) end
        p.a:SetParent(c.L); p.b:SetParent(c.R)
        for _, k in ipairs({ "a", "b" }) do
            local t = f:CreateTexture(nil, "ARTWORK", nil, 2)
            t:SetBlendMode("ADD"); t:SetVertexColor(0.3, 0.3, 0.3); t:Hide()
            c.dim[k] = t
        end
        f.wxTime = c
    end
    local on = t0 and dur and dur > 0 and p.id and true or false
    if c.bar.SetOrientation then pcall(c.bar.SetOrientation, c.bar, p.top and "HORIZONTAL" or "VERTICAL") end
    c.bar:ClearAllPoints()
    c.bar:SetPoint("TOPLEFT", p.a, "TOPLEFT")
    c.bar:SetPoint("BOTTOMRIGHT", p.top and p.a or p.b, "BOTTOMRIGHT")
    local timed = false
    if on and c.timed and c.t0 == t0 and c.dur == dur then
        timed = true   -- (running already: left to run – set again on each redraw it started over, and stuttered)
    elseif on and C_DurationUtil and C_DurationUtil.CreateDuration and c.bar.SetTimerDuration then
        local ok, d = pcall(C_DurationUtil.CreateDuration)
        if ok and d and pcall(d.SetTimeFromStart, d, t0, dur) then
            local dir = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime or 1
            timed = pcall(c.bar.SetTimerDuration, c.bar, d, A.Exact(), dir) and true or false
        end
    end
    local fill = c.bar.GetStatusBarTexture and c.bar:GetStatusBarTexture()
    for _, x in ipairs({ c.L, c.R }) do x:ClearAllPoints(); x:SetAllPoints(c.bar) end
    A.Drain(c, p, fill, timed)
    A.Shade(p, c.dim, timed)
    if timed and not p.b:IsShown() then c.dim.b:Hide() end
    c.timed, c.t0, c.dur = timed, timed and t0 or nil, timed and dur or nil
end
-- the bar at the time left as it is each frame (not eased toward it: set again and again, an ease stutters)
function A.Exact()
    return Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0
end
-- one the game has locked away (forbidden: touched, it's an error)
function A.Locked(o)
    local ok, no = pcall(function() return o ~= nil and o.IsForbidden ~= nil and o:IsForbidden() end)
    return (not ok) or no == true
end
-- A frame's pictures locked by the game ("Attempt to access forbidden object" at login, seen in game): the count down's
-- masks hang on the game's timer bar, and when it locks that, it locks what hangs on it. Those pieces are left (out of
-- sight, with what they hang in), new ones made, and the pictures go whole, no count down, for the rest of the session.
function A.Mend(f)
    local p, c = f.wxArt, f.wxTime
    if not (p and (A.Locked(p.a) or A.Locked(p.b) or (c and (A.Locked(c.mL) or A.Locked(c.mR))))) then return end
    A.noDrain = true
    if c then for _, x in ipairs({ c.L, c.R, c.bar }) do if not A.Locked(x) then x:Hide() end end end
    for _, t in ipairs({ p.a, p.b, c and c.dim and c.dim.a, c and c.dim and c.dim.b }) do if t and not A.Locked(t) then t:Hide() end end
    f.wxArt, f.wxTime = nil, nil
end
function A.Wear(f, at, name, place, size, lit, count, t0, dur)
    A.Mend(f)
    if not f.wxArt then f.wxArt = A.Pieces(f) end
    local p = f.wxArt
    local art = place ~= nil
    f.shadow:SetShown(not art); f.icon:SetShown(not art)
    if art then f.glow:Hide(); f.glow2:Hide() end
    if f.edge.GetBackdropBorderColor and f.wxEdge == nil then f.wxEdge = { f.edge:GetBackdropBorderColor() } end
    if f.edge.SetBackdropBorderColor and f.wxEdge then
        local e = f.wxEdge
        pcall(f.edge.SetBackdropBorderColor, f.edge, e[1], e[2], e[3], art and 0 or (e[4] or 1))
    end
    f.count:ClearAllPoints()
    f.name:ClearAllPoints()
    if art then
        A.Fit(p, at, place.art, place.top)
        f.name:Hide(); f.press:Hide()   -- (no names: as the game, and they'd sit on each other)
        f.count:SetPoint("CENTER", p.a, "CENTER", 0, 0)
        if f.order then f.order:ClearAllPoints(); f.order:SetPoint("BOTTOM", f.count, "TOP", 0, 2) end
        if place.top then f.name:SetPoint("BOTTOM", p.a, "TOP", 0, 2) else f.name:SetPoint("TOP", p.a, "BOTTOM", 0, -2) end
        local half = A.HALF[place.art] and not place.top
        if half then p.b:SetShown((tonumber(count) or 1) >= 2) end
        A.Clock(f, p, t0, dur)
        f.count:SetShown(not half)
        A.Pulse(p, lit ~= false)
    else
        f.count:Show()
        p.a:Hide(); p.b:Hide()
        if f.wxTime then A.Shade(p, f.wxTime.dim, false) end
        A.Pulse(p, false)
        f.count:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 4)
        if f.order then f.order:ClearAllPoints(); f.order:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -3) end
        f.name:SetPoint("TOP", f, "BOTTOM", 0, -9)
    end
end
