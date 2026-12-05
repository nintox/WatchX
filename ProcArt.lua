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
function A.Has(name) return A.ID[name] end

-- the game's own proc shown on you: its picture's file number, kept (/wx procart lists them) – the way to know the
-- ones we haven't got
do
    local f = CreateFrame("Frame")
    pcall(f.RegisterEvent, f, "SPELL_ACTIVATION_OVERLAY_SHOW")
    f:SetScript("OnEvent", function(_, _, spellID, file)
        spellID, file = tonumber(spellID), file
        if issecretvalue and (issecretvalue(spellID) or issecretvalue(file)) then return end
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
        local bg = c:CreateTexture(nil, "BACKGROUND")
        bg:SetPoint("TOPLEFT"); bg:SetPoint("TOPRIGHT")
        bg:SetHeight(CELL - 6)
        bg:SetColorTexture(0.04, 0.04, 0.07, 0.95)
        c.tex = c:CreateTexture(nil, "ARTWORK")
        c.tex:SetPoint("TOP", c, "TOP", 0, -4)
        c.tex:SetSize(CELL - 14, CELL - 14)
        c.tex:SetBlendMode("ADD")
        c.name = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        c.name:SetPoint("BOTTOM", c, "BOTTOM", 0, 0)
        c.name:SetWidth(CELL - 4)
        c.name:SetWordWrap(false)
        c.kind = c:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        c.kind:SetPoint("TOPRIGHT", c, "TOPRIGHT", -3, -3)
        c:SetScript("OnEnter", function(self)
            K.Tip(self, self.full and self.full:gsub("_", " ") or "", "File " .. tostring(A.ID[self.full]))
        end)
        c:SetScript("OnLeave", GameTooltip_Hide)
        win.cells[i] = c
    end
    win.prev = K.Button(win, "< Back", 90, 22, function() page = math.max(1, page - 1); Paint() end)
    win.prev:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 18, 16)
    win.next = K.Button(win, "Next >", 90, 22, function() page = page + 1; Paint() end)
    win.next:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -18, 16)
    win.pageText = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    win.pageText:SetPoint("BOTTOM", win, "BOTTOM", 0, 22)
    win:Hide()
end
-- /wx procart: the window, and in chat the procs the game has shown you
function A.Test()
    if not win then Build() end
    page = 1
    win:Show()
    Paint()
    local P = ns.Print or print
    P(("Proc art: %d of the game's pictures, by file number – a blank box is one your client hasn't."):format(#A.NAMES))
    local seen = {}
    for id, file in pairs(type(ns.db and ns.db.procArtSeen) == "table" and ns.db.procArtSeen or {}) do
        local n = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
        seen[#seen + 1] = tostring(n or id) .. " = " .. tostring(A.BYID[tonumber(file)] or file)
    end
    P("Proc art the game has shown you: " .. (#seen > 0 and table.concat(seen, ", ") or "none yet – get a proc (Clearcasting …), then /wx procart again"))
end
function A.Page(n) page = n; if win then Paint() end end   -- (tests)
