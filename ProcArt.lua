-- WatchX: /wx procart – a test of the game's own proc art (the pictures it shows round you on a proc). Every name
-- we know of, each in a box with its name: the ones your client has show a picture, the rest stay blank. Tells us
-- which can be used for the class procs' "the game's proc art" look.
local _, ns = ...
local A = {}
ns.ProcArt = A

local DIR = "Interface\\SpellActivationOverlay\\"
-- every name seen in the game's proc art (classic and newer), some spelt two ways: the test shows which are there
A.NAMES = {
    "Arcane_Missiles", "Art_of_War", "Backlash", "Bandits_Guile", "Berserk", "Blood_Surge", "Brain_Freeze",
    "Clearcasting", "Daybreak", "Dark_Tiger", "Dark_Transformation", "Demonic_Core", "Denounce",
    "Echo_of_the_Elements", "Eclipse_Moon", "Eclipse_Sun", "Feral_OmenOfClarity", "Focus_Fire", "Frozen_Fingers",
    "Fulmination", "Fury_of_Stormrage", "GenericArc_01", "GenericArc_02", "GenericArc_03", "GenericArc_04",
    "GenericArc_05", "GenericArc_06", "GenericTop_01", "GenericTop_02", "Generic_Arc_01", "Generic_Top_01",
    "Grand_Crusader", "Hand_of_Light", "Hot_Streak", "Imp_Empowerment", "Impact", "Killing_Machine",
    "Lock_and_Load", "Maelstrom_Weapon", "Master_Marksman", "Missile_Barrage", "Molten_Core", "Monk_Ox",
    "Monk_Ox_2", "Monk_Serpent", "Monk_Tiger", "Natures_Grace", "Necropolis", "Nightfall", "Omen_of_Clarity",
    "Predatory_Swiftness", "Raging_Blow", "Rime", "Serendipity", "Shadow_of_Death", "Shadow_Trance",
    "Shooting_Stars", "Sudden_Death", "Sudden_Doom", "Surge_of_Darkness", "Surge_of_Light", "Sword_and_Board",
    "Thrill_of_the_Hunt", "Tooth_and_Claw", "Ultimatum", "White_Tiger",
}
local COLS, ROWS, CELL = 6, 4, 104
local PER = COLS * ROWS

-- what the client says it has: "file" (a picture it knows), "atlas" (by that name), or nil (not known – it may still
-- draw: the picture tells)
function A.Has(name)
    local T = C_Texture
    if T and T.GetAtlasInfo then
        local ok, info = pcall(T.GetAtlasInfo, name)
        if ok and type(info) == "table" then return "atlas" end
    end
    if GetFileIDFromPath then
        local ok, id = pcall(GetFileIDFromPath, DIR .. name)
        if ok and tonumber(id) and tonumber(id) > 0 then return "file" end
    end
    return nil
end

local win, page = nil, 1
local function Paint()
    local first = (page - 1) * PER
    local pages = math.ceil(#A.NAMES / PER)
    for i, c in ipairs(win.cells) do
        local name = A.NAMES[first + i]
        if name then
            local has = A.Has(name)
            c.tex:SetTexture(nil)
            if has == "atlas" and c.tex.SetAtlas then pcall(c.tex.SetAtlas, c.tex, name) else c.tex:SetTexture(DIR .. name) end
            c.tex:SetVertexColor(1, 1, 1, 1)
            c.name:SetText((has and "|cff40ff40" or "|cffaaaaaa") .. name:gsub("_", " ") .. "|r")
            c.kind:SetText(has == "atlas" and "atlas" or has == "file" and "file" or "")
            c.full = name
            c:Show()
        else
            c:Hide()
        end
    end
    win.pageText:SetText(("Page %d of %d · %d names"):format(page, pages, #A.NAMES))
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
    hint:SetText("A picture: your client has it. Blank: it hasn't. Green name: the game says it knows it. Hover one for its path.")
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
            K.Tip(self, self.full and self.full:gsub("_", " ") or "", DIR .. tostring(self.full),
                A.Has(self.full) and "|cff40ff40The game says it has it.|r" or "|cffaaaaaaThe game doesn't say – the picture tells.|r")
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
-- /wx procart: the window, and in chat the names the game says it has
function A.Test()
    if not win then Build() end
    page = 1
    win:Show()
    Paint()
    local yes = {}
    for _, n in ipairs(A.NAMES) do if A.Has(n) then yes[#yes + 1] = n end end
    local P = ns.Print or print
    P(("Proc art: the game says it has %d of %d names%s"):format(#yes, #A.NAMES, #yes > 0 and (": " .. table.concat(yes, ", ")) or
        " (it may not say – the pictures in the window tell)"))
end
function A.Page(n) page = n; if win then Paint() end end   -- (tests)
