-- The whole game dark: with WatchX's Dark look the game's own frames take its grey too – the action bars, the unit
-- frames and cast bars, the raid's frames and its panel, the name plates' edges, the minimap, chat, bags, the quest
-- tracker and the windows (character, spellbook, merchant, mail, a ready check …), like a dark-mode addon. Icons, portraits, health and mana, class and item-quality colours, glows, parchment
-- pages, maps and pictures keep theirs.
-- Only a picture's colour is changed – never a frame's place, size, script or what it shows – so a fight is no matter.
-- Switched off, each one is put back as it was (no reload). The frames are gone through once, as you log in or
-- /reload (behind the loading screen), and a window as it opens – never in a fight: after that each grey picture
-- watches itself – the game puts it back white, greys it no more or gives it another picture: that one alone, at once.
-- Nothing at all while it's off. /wx dark here: what WatchX made of the frame under your mouse.
local _, ns = ...
local D = {}
ns.DarkGame = D

local SHADE = { 0.36, 0.36, 0.375 }          -- the grey: the art's own light and shade, about a third as bright
local BUDGET, DEPTH, AGAIN, BIG = 1.0, 14, 0.5, 200
-- (once: as you log in or /reload – the game's frames are new then – all in one go while the loading screen is still
-- up – the game says you're in the world before it takes it away – so the screen is dark as it shows, the work hidden
-- behind it; as it goes: 3 ms a frame for a few seconds, only the parts with more in them than at the first go (the
-- rest is dark already); 3 s on all once more, slowly (1 ms a frame), for what the game built late deep inside. A loading screen after that – an
-- instance, a portal – keeps the frames as they were, dark already: nothing is done then)
local RUSH, RUSH_S = 3.0, 4
local weak = { __mode = "k" }
local tinted = setmetatable({}, weak)        -- picture -> was it greyed by the game (to put it back)
local named = setmetatable({}, weak)         -- picture -> why its name keeps its colour, or false
local anonymous = setmetatable({}, weak)     -- picture -> no name, no key (an addon's, most likely)
local own = setmetatable({}, weak)           -- WatchX's own pictures on the game's frames (its quests on the XP bar)
local walked = setmetatable({}, weak)        -- frame -> when it was last gone through
local hooked = setmetatable({}, weak)
local stackF, stackD, n = {}, {}, 0          -- what's left to go through (a frame, how deep)
local queued = setmetatable({}, weak)
local watched = setmetatable({}, weak)       -- picture -> its own changes hooked
local kids = setmetatable({}, weak)          -- frame -> how many frames it held when last gone through
local running = false
local busy = false                           -- (WatchX's own change: not one of the game's)
local isSecret = type(issecretvalue) == "function" and issecretvalue or nil

local function db() return ns.db end
local function Secret(a, b, c, d)
    if not isSecret then return false end
    return isSecret(a) or isSecret(b) or isSecret(c) or isSecret(d) or false
end
function D.On() return db() ~= nil and ns.ThemeName ~= nil and ns.ThemeName() == "dark" and db().darkGame ~= false end

-- ---------------------------------------------------------------- what's darkened
-- The game's frames by name (one this client hasn't got is passed over). "a.b": only that part of a.
local ROOTS = {
    -- the bars
    "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
    "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "PetActionBar", "PossessActionBar", "BagsBar",
    "StatusTrackingBarManager", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer",
    -- unit frames, cast bars
    "PlayerFrame", "TargetFrame", "FocusFrame", "PetFrame", "PartyFrame", "TargetFrameToT", "FocusFrameToT",
    "BossTargetFrameContainer", "PlayerCastingBarFrame", "PetCastingBarFrame", "TargetFrameSpellBar", "FocusFrameSpellBar",
    "CastingBarFrame",
    -- the raid: its frames, and the panel at the left edge (the groups, the roles, Leave Party)
    "CompactRaidFrameContainer", "CompactRaidFrameManager",
    -- the micro menu (its frame round the buttons), the bags' buttons
    "MicroMenuContainer", "MicroMenu", "MicroButtonAndBagsBar", "KeyRingButton", "MainMenuBarBackpackButton",
    "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot", "CharacterBag3Slot", "CharacterReagentBag0Slot",
    -- the minimap
    "MinimapCluster", "Minimap", "GameTimeFrame", "TimeManagerClockButton", "QueueStatusButton",
    -- chat (and each window's tab, box and buttons, below)
    "GeneralDockManager", "ChatFrameMenuButton", "ChatFrameChannelButton", "QuickJoinToastButton",
    -- the quest tracker
    "ObjectiveTrackerFrame",
}
for i = 1, 10 do
    ROOTS[#ROOTS + 1] = "ChatFrame" .. i .. "Tab"
    ROOTS[#ROOTS + 1] = "ChatFrame" .. i .. "EditBox"
    ROOTS[#ROOTS + 1] = "ChatFrame" .. i .. "ButtonFrame"
end
-- the windows: darkened as they open (and the game's other windows, opened the usual way – ShowUIPanel)
local WINDOWS = {
    "CharacterFrame", "SpellBookFrame", "PlayerSpellsFrame", "PlayerTalentFrame", "TalentFrame", "ClassTalentFrame",
    "FriendsFrame", "GuildFrame", "CommunitiesFrame", "PVEFrame", "LFGParentFrame", "PVPFrame", "HonorFrame",
    "BattlefieldFrame", "RaidParentFrame", "WorldMapFrame.BorderFrame", "QuestLogFrame", "QuestFrame", "GossipFrame",
    "MerchantFrame", "MailFrame", "OpenMailFrame", "TradeFrame", "BankFrame", "GuildBankFrame", "ContainerFrameCombinedBags",
    "LootFrame", "GroupLootContainer", "GameMenuFrame", "SettingsPanel", "AddonList", "TaxiFrame", "ClassTrainerFrame",
    "TradeSkillFrame", "ProfessionsFrame", "CraftFrame", "AuctionHouseFrame", "AuctionFrame", "MacroFrame", "InspectFrame",
    "DressUpFrame", "ItemTextFrame", "PetStableFrame", "TabardFrame", "GuildRegistrarFrame", "PetitionFrame",
    "ReadyCheckFrame", "HelpFrame", "TimeManagerFrame", "CalendarFrame", "ChatConfigFrame", "ColorPickerFrame",
    "ItemSocketingFrame", "KeyBindingFrame", "EncounterJournal", "LFGListFrame", "StackSplitFrame", "BattlefieldMapFrame",
    "StaticPopup1", "StaticPopup2", "StaticPopup3", "StaticPopup4",
}
for i = 1, 13 do WINDOWS[#WINDOWS + 1] = "ContainerFrame" .. i end
D.ROOTS, D.WINDOWS = ROOTS, WINDOWS

local function Resolve(path)
    local f
    for part in path:gmatch("[^%.]+") do
        if f == nil then f = _G[part] else f = type(f) == "table" and f[part] or nil end
        if type(f) ~= "table" then return nil end
    end
    return f
end

-- ---------------------------------------------------------------- what keeps its colour
-- A picture keeps its colour when its name says what it is (an icon, a portrait, a glow …) …
local NAME_KEEP = { "icon", "portrait", "cooldown", "flash", "glow", "highlight", "spark", "shine", "sheen", "swipe",
    "model", "checked", "mask", "shadow", "alert", "reticle", "newaction", "autocast", "statustexture", "fill", "rested",
    "exhaustion", "picture", "image", "splash", "preview", "thumbnail", "illustration", "parchment", "paper",
    "stationery", "leader", "pvp", "restloop", "threat", "aggro", "selection", "selected", "classcolor", "reputationcolor", "level",
    "coin", "money", "wheel", "swatch", "absorb", "isdead", "disconnect", "readycheck%s", "readycheck$", "earned", "check%s", "^class%s",
    "flare", "pulse", "flakes", "charged", "watermark", "marker", "alarm", "invites", "emblem", "tabard", "battlepay",
    "material[tb]" }   -- (a quest's or book's page – bronze, stone, marble: its four pieces alike, as parchment)
-- … a frame of these isn't gone into at all
local FRAME_KEEP = { "glow", "flash", "highlight", "alert", "anim", "cooldown", "portrait", "model", "classpower", "combopoint",
    "powerbar", "runeframe", "totem", "essence", "harmony", "charges", "alternatepower", "nameplate", "scrollcontainer",
    "canvas", "spellactivation", "restloop", "threat", "aggro", "autocast", "jumphint", "spinner", "availabletrait",
    "comboframe", "readycheck%s", "readycheck$" }   -- (a unit frame's ready check mark – not the Ready Check window, ReadyCheckListenerFrame)
-- The game's frame art by its atlas: these families take the grey (even an "iconframe" or "portraiton" – the edge round
-- an icon, a unit frame's ring) …
local FAMILY = { "^ui%-hud%-actionbar%-", "^ui%-hud%-unitframe%-", "^ui%-frame%-", "^uiframe%-", "^ui%-hud%-minimap%-",
    "^ui%-castingbar%-", "^ui%-hud%-experiencebar%-", "^spellbook%-item%-iconframe", "^128%-redbutton", "^common%-",
    "^minimal%-scrollbar", "^chatframe%-", "^ui%-character%-info%-", "^options_", "^questlog%-frame", "^ui%-questtracker",
    "^bag%-", "^ui%-panel", "^auctionhouse%-", "^professions%-", "^ui%-hud%-micromenu%-buttonbg", "^chatbubble" }
-- … unless they're a glow, a fill, a state's light
local NEVER = { "glow", "highlight", "selected", "mouseover", "hover", "flash", "mask", "shadow", "fill", "status", "spark",
    "flipbook", "anim", "pulse", "%-bar%-", "mail", "tracking", "calendar", "craftingorder", "eye", "daycycle", "zoom" }
-- any other atlas keeps its colour with one of these in its name; the rest take the grey
local ATLAS_KEEP = { "icon", "portrait", "glow", "highlight", "selected", "flash", "mask", "shadow", "shine", "sheen", "spark",
    "particle", "swirl", "poi", "waypoint", "splash", "preview", "thumbnail", "illustration", "tutorial", "loadingscreen",
    "campaign", "fill", "parchment", "paper", "questbg", "questdetail", "stationery", "book", "talents%-background",
    "talents%-node", "^spec%-", "^ui%-ej%-", "map", "coin", "class", "role", "combo", "rune", "status", "bar%-",
    "nameplate", "achievement", "petbattle", "honor", "faction", "banner", "crest", "emblem", "background", "button",
    "calendar", "eye", "sort", "exit", "close", "micromenu" }
-- a picture file: kept with one of these in its path
local FILE_KEEP = { "icons", "icon", "portrait", "highlight", "parchment", "paper", "questbg", "questframe\\ui%-questdetails",
    "stationery", "itemtextframe", "book", "talentframe", "worldmap", "taxi", "loadingscreen", "glues", "pictures",
    "statusbar", "spellbook%-page", "moneyframe", "white8x8", "achievement", "bossframe", "lfgframe", "pvpframe",
    "encounterjournal", "backgrounds", "tooltip", "microbutton", "readycheck%-" }   -- (ReadyCheck-Ready …: the marks, not UI-ReadyCheckFrame)

local function Listed(s, list)
    for i = 1, #list do
        local w = list[i]
        if s:find(w) then return (w:gsub("[%^%%%$]", "")) end
    end
end
-- its name, without its parent's (ActionButton1Icon: "icon"), and its key (self.Icon)
local function OwnName(t, parent)
    local key = t.GetParentKey and t:GetParentKey()
    local name = t.GetName and t:GetName()
    if Secret(key, name) then return nil end
    local pname = parent and parent.GetName and parent:GetName()
    if Secret(pname) then pname = nil end
    if type(name) == "string" and type(pname) == "string" and name:sub(1, #pname) == pname then name = name:sub(#pname + 1) end
    local s = ((type(key) == "string" and key or "") .. " " .. (type(name) == "string" and name or "")):lower()
    return s ~= " " and s or nil
end
-- the raid panel's own art (GM-…): its whole panel with its gold edge in one picture, its tabs (the one picked too),
-- the edges round the marker buttons – always its frame, whatever else their names say (its icons and marks keep theirs)
local ALWAYS = { "^gm%-bg", "^gm%-tab%-", "^gm%-button%-" }
D.ALWAYS = ALWAYS
local atlasKind = {}
local function AtlasKind(atlas)
    local k = atlasKind[atlas]
    if k then return k end
    local a = atlas:lower():gsub("^[_!]+", "")
    if Listed(a, ALWAYS) then
        k = "frame"
    elseif Listed(a, FAMILY) then
        k = Listed(a, NEVER) or "frame"
    else
        k = Listed(a, ATLAS_KEEP) or "art"
    end
    atlasKind[atlas] = k
    return k
end
D.AtlasKind = AtlasKind

-- A plain white picture (coloured by its code – a fill, a strip, a gradient): this client gives it as a number, not
-- its path, so it's asked once what the white one's number is
local probe
local MONEY = { "Interface\\MoneyFrame\\UI-GoldIcon", "Interface\\MoneyFrame\\UI-SilverIcon", "Interface\\MoneyFrame\\UI-CopperIcon" }
local function Probe()
    if probe then return probe end
    probe = {}
    local ok = pcall(function()
        local t = CreateFrame("Frame"):CreateTexture()
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        probe.white = t:GetTexture()
        if t.SetColorTexture then t:SetColorTexture(1, 1, 1, 1); probe.colour = t:GetTexture() end
        -- the coins (an addon's mark on the best reward, a price): their numbers too
        probe.money = {}
        for _, c in ipairs(MONEY) do
            t:SetTexture(c)
            local id = t:GetTexture()
            if id ~= nil and not Secret(id) then probe.money[id] = true end
        end
    end)
    if not ok or Secret(probe.white, probe.colour) then probe = { } end
    return probe
end
-- a button's own state pictures (normal, pushed, disabled): the game's, with or without a name
local STATE_GETS = { "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture" }   -- (made once: asked each time the game recolours a picture)
local function State(parent, t)
    if not parent then return false end
    for _, get in ipairs(STATE_GETS) do
        local fn = parent[get]
        if fn then
            local ok, r = pcall(fn, parent)
            if ok and r == t then return true end
        end
    end
    return false
end

-- a small, square button: its picture is a symbol (Clean Up Bags, the calendar, a close X) – not a frame's edge
local function Symbol(parent)
    if not (parent and parent.IsObjectType and parent:IsObjectType("Button")) then return false end
    local w, h = parent:GetWidth(), parent:GetHeight()
    if Secret(w, h) then return false end
    w, h = tonumber(w) or 0, tonumber(h) or 0
    return w > 0 and h > 0 and w <= 40 and h <= 40 and math.abs(w - h) <= 8
end

-- Why a picture keeps its colour – nil: it takes the grey.
local chosen = setmetatable({}, weak)    -- a picked gear set's card -> true (below)
function D.Why(t, parent)
    if own[t] then return "WatchX's own" end
    if chosen[t] then return "the gear set you picked" end
    if t:GetObjectType() ~= "Texture" then return "not a picture" end
    if t:GetDrawLayer() == "HIGHLIGHT" then return "a highlight" end
    local why = named[t]
    if why == nil then
        local s = OwnName(t, parent)
        anonymous[t] = s == nil or nil
        why = s and Listed(s, NAME_KEEP) or false
        named[t] = why
    end
    if why then return why end
    if parent then
        -- (a price's icon at a vendor – marks, Honor: its own name is only "Texture", its frame's says what it is)
        local pn = parent.GetName and parent:GetName()
        if type(pn) == "string" and not Secret(pn) and pn:find("CurrencyFrameItem%d+$") then return "a price's icon" end
        if parent.IsObjectType and parent:IsObjectType("StatusBar") and parent:GetStatusBarTexture() == t then return "a bar's fill" end
        if parent.GetCheckedTexture and parent:GetCheckedTexture() == t then return "checked" end
    end
    -- (a micro menu button's own picture – its symbol, whatever it's drawn with; its background takes the grey)
    if parent and State(parent, t) then
        local pn = parent.GetName and parent:GetName()
        if type(pn) == "string" and not Secret(pn) and pn:find("MicroButton$") then return "a menu button's symbol" end
    end
    local atlas, family = t.GetAtlas and t:GetAtlas(), false
    if Secret(atlas) then return "secret" end
    if type(atlas) == "string" and atlas ~= "" then
        local k = AtlasKind(atlas)
        if k ~= "frame" and k ~= "art" then return k end
        family = k == "frame"
        if not family and State(parent, t) and Symbol(parent) then return "a button's symbol" end
    else
        -- (no atlas, no name, no key: an addon's picture on the game's frame – a map pin, a bar's strip – not the game's art)
        local state = State(parent, t)
        if anonymous[t] and not state then return "no name, so an addon's" end
        if state and Symbol(parent) then return "a button's symbol" end
        local file = t:GetTexture()
        if Secret(file) then return "secret" end
        if file == nil or file == "" then return "a colour, no picture" end
        local pr = Probe()
        if (pr.white ~= nil and file == pr.white) or (pr.colour ~= nil and file == pr.colour) then return "plain white, a colour" end
        if pr.money and pr.money[file] then return "a coin" end
        local path = t.GetTextureFilePath and t:GetTextureFilePath()
        if Secret(path) then path = nil end
        if type(path) ~= "string" then path = type(file) == "string" and file or nil end
        if path then
            local p = path:lower()
            if p:find("^color") then return "a colour, no picture" end
            local w = Listed(p, FILE_KEEP)
            if w then return w end
        end
    end
    if not family then   -- (a big one in a window: a page, a picture – the art's edges are thin)
        local w, h = t:GetWidth(), t:GetHeight()
        if not Secret(w, h) and (tonumber(w) or 0) > BIG and (tonumber(h) or 0) > BIG then return "a big picture" end
    end
    if tinted[t] ~= nil then return nil end
    local r, g, b = t:GetVertexColor()
    if Secret(r, g, b) then return "secret" end
    if (r or 1) < 0.9 or (g or 1) < 0.9 or (b or 1) < 0.9 then return "coloured by the game" end
    local desat = t.IsDesaturated and t:IsDesaturated()
    if Secret(desat) then return "secret" end
    if desat then return "greyed by the game" end
    return nil
end

-- ---------------------------------------------------------------- grey, and back
local function Desat(t, v)
    local was = busy
    busy = true
    pcall(t.SetDesaturated, t, v)
    busy = was
end
local function Paint(t, desat, r, g, b)
    local was = busy
    busy = true
    pcall(t.SetDesaturated, t, desat)
    pcall(t.SetVertexColor, t, r, g, b)
    busy = was
end
local function Tint(t) Paint(t, true, SHADE[1], SHADE[2], SHADE[3]) end
local function Untint(t)
    local was = tinted[t]
    tinted[t] = nil
    Paint(t, was == true, 1, 1, 1)
end
local function Near(a, b) return math.abs((tonumber(a) or 0) - b) < 0.02 end
-- kept now, but for a reason the game can change (its colour, its greying, no picture yet): watched too
local CHANGES = { ["coloured by the game"] = true, ["greyed by the game"] = true, ["a colour, no picture"] = true }
local Watch, Note
local function Consider(t, parent)
    if tinted[t] ~= nil then   -- (greyed before: still? The game may have put it back white, or coloured it)
        local r, g, b = t:GetVertexColor()
        if Secret(r, g, b) then return end
        if Near(r, SHADE[1]) and Near(g, SHADE[2]) and Near(b, SHADE[3]) then
            if not t:IsDesaturated() then Desat(t, true) end
        elseif (r or 0) >= 0.9 and (g or 0) >= 0.9 and (b or 0) >= 0.9 then
            if D.Why(t, parent) then Untint(t) else Tint(t) end
        else
            Desat(t, tinted[t] == true)   -- (the game's colour now: its own – and its greying as it was)
            tinted[t] = nil
        end
        return
    end
    local why = D.Why(t, parent)
    if why == nil then
        tinted[t] = t:IsDesaturated() and true or false
        Tint(t)
        Watch(t)
        if D.recording then Note(t, "grey") end
    elseif CHANGES[why] then
        Watch(t)
        if D.recording then Note(t, "watch") end
    end
end
-- The game changes a picture it greyed (in a fight too): that one alone, at once – no frame gone through again.
-- Its colour or greying: as it should be again; another picture in it: judged anew.
local function Recolour(t)
    if busy or not D.On() then return end
    busy = true
    pcall(Consider, t, t:GetParent())
    busy = false
end
local function Judge(t)
    local parent = t:GetParent()
    if tinted[t] ~= nil then
        if D.Why(t, parent) then Untint(t) else Tint(t) end
    else
        Consider(t, parent)
    end
end
local function Repicture(t)
    if busy or not D.On() then return end
    busy = true
    pcall(Judge, t)
    busy = false
end
function Watch(t)
    if watched[t] or not hooksecurefunc then return end
    watched[t] = true
    pcall(hooksecurefunc, t, "SetVertexColor", Recolour)
    pcall(hooksecurefunc, t, "SetDesaturated", Recolour)
    pcall(hooksecurefunc, t, "SetAtlas", Repicture)
    pcall(hooksecurefunc, t, "SetTexture", Repicture)
end

-- ---------------------------------------------------------------- the game's name plates
-- The edge round a plate's health bar, its level box, its cast bar's edge – each greyed whatever its name says (the
-- rules would keep "a bar's"). The bars, the target's yellow edge, icons and marks keep theirs. The game shows the
-- same plates again and again: each greyed once, the first time it's shown – then nothing (a table looked at).
local PLATE = { { "HealthBarsContainer", "healthBar", "bgTexture" }, { "PlayerLevelDiffFrame", "playerLevelDiffIcon" },
    { "CastBarsContainer", "castBar", "Background" }, { "CastBarsContainer", "castBar", "Border" } }
local plated = setmetatable({}, weak)       -- a plate's unit frame -> its pictures greyed
local plateArt = setmetatable({}, weak)     -- picture -> one of a plate's (its own hooks)
-- the game puts one back (white, or not grey): grey again at once; a colour of its own it keeps (its greying as it was)
local function PlateBack(t)
    if busy or not D.On() then return end
    local r, g, b = t:GetVertexColor()
    if Secret(r, g, b) then return end
    local shade = Near(r, SHADE[1]) and Near(g, SHADE[2]) and Near(b, SHADE[3])
    if shade and t:IsDesaturated() then return end
    if shade or ((r or 0) >= 0.9 and (g or 0) >= 0.9 and (b or 0) >= 0.9) then
        if tinted[t] == nil then tinted[t] = t:IsDesaturated() and true or false end
        Tint(t)
    elseif tinted[t] ~= nil then
        Desat(t, tinted[t] == true)
        tinted[t] = nil
    end
end
local function PlatePaint(plate)
    local uf = type(plate) == "table" and rawget(plate, "UnitFrame")
    if type(uf) ~= "table" or plated[uf] or (uf.IsForbidden and uf:IsForbidden()) then return end
    plated[uf] = true
    for _, path in ipairs(PLATE) do
        local o = uf
        for _, k in ipairs(path) do o = type(o) == "table" and rawget(o, k) or nil end
        if type(o) == "table" and o.GetObjectType and o:GetObjectType() == "Texture" and not own[o] then
            if tinted[o] == nil then tinted[o] = o:IsDesaturated() and true or false end
            Tint(o)
            if not plateArt[o] and hooksecurefunc then
                plateArt[o] = true
                pcall(hooksecurefunc, o, "SetVertexColor", PlateBack)
                pcall(hooksecurefunc, o, "SetDesaturated", PlateBack)
                pcall(hooksecurefunc, o, "SetAtlas", PlateBack)
                pcall(hooksecurefunc, o, "SetTexture", PlateBack)
            end
        end
    end
end
-- ---------------------------------------------------------------- the minimap's north arrow
-- The ring round the minimap is one picture, its north arrow on top: the ring grey, the arrow in its own colour – a
-- copy of only the strip above the ring (the arrow's tip: nothing else is drawn there) laid over it, WatchX's own.
-- Not with a turning minimap (the ring turns then).
local north
function D.North()
    local c = rawget(_G, "MinimapCompassTexture")
    local atlas = type(c) == "table" and c.GetAtlas and c:GetAtlas()
    local info, w, h
    if D.On() and type(atlas) == "string" and not Secret(atlas) and atlas ~= "" and c:IsShown()
        and not (GetCVar and GetCVar("rotateMinimap") == "1") and C_Texture and C_Texture.GetAtlasInfo then
        local ok, i = pcall(C_Texture.GetAtlasInfo, atlas)
        info = ok and type(i) == "table" and i or nil
        w, h = info and tonumber(info.width), info and tonumber(info.height)
    end
    if not (w and h and h > w and info.topTexCoord and info.bottomTexCoord) then
        if north then north:Hide() end
        return
    end
    local f = (h - w) / h
    if not north then
        north = c:GetParent():CreateTexture(nil, "OVERLAY")
        own[north] = true
        D.north = north
        for _, m in ipairs({ "Show", "Hide", "SetShown" }) do
            pcall(hooksecurefunc, c, m, function() if not busy then ns.Safe("dark game", D.North) end end)
        end
    end
    local layer, sub = c:GetDrawLayer()
    north:SetDrawLayer(layer or "OVERLAY", math.min(7, (tonumber(sub) or 0) + 1))
    north:SetAtlas(atlas)
    local top, bottom = info.topTexCoord, info.bottomTexCoord
    north:SetTexCoord(info.leftTexCoord or 0, info.rightTexCoord or 1, top, top + (bottom - top) * f)
    north:ClearAllPoints()
    north:SetPoint("TOPLEFT", c, "TOPLEFT")
    north:SetPoint("TOPRIGHT", c, "TOPRIGHT")
    north:SetHeight(c:GetHeight() * f)
    north:Show()
end

-- a plate shown: greyed if it's new (in a fight too – a lookup, once a plate's done)
function D.PlateShown(unit)
    local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
    if not ok or type(plate) ~= "table" then return end
    local uf = rawget(plate, "UnitFrame")
    if type(uf) == "table" and not plated[uf] then ns.Safe("dark game", PlatePaint, plate) end
end
-- every plate shown now
function D.Plates()
    if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
    local ok, all = pcall(C_NamePlate.GetNamePlates)
    if not ok or type(all) ~= "table" then return end
    for _, plate in ipairs(all) do PlatePaint(plate) end
end
local function KeepFrame(f, parent)
    if f.IsForbidden and f:IsForbidden() then return true end
    local kind = f.GetObjectType and f:GetObjectType()
    if kind == "Model" or kind == "PlayerModel" or kind == "DressUpModel" or kind == "CinematicModel" or kind == "TabardModel"
        or kind == "ModelScene" or kind == "Cooldown" or kind == "MovieFrame" or kind == "Minimap"
        or kind == "ColorSelect" then return true end   -- (the colour picker's wheel and its brightness: their colours)
    local name = f.GetName and f:GetName()
    if Secret(name) then return true end
    if type(name) == "string" then
        if name:find("^WatchX") then return true end   -- (WatchX's own: in its look already)
        if issecurevariable then   -- (a name an addon gave it: an addon's frame – a minimap button – left as it is)
            local ok, secure = pcall(issecurevariable, name)
            if ok and secure == false then return true end
        end
    end
    local s = OwnName(f, parent)
    return s ~= nil and Listed(s, FRAME_KEEP) ~= nil
end
D.KeepFrame = KeepFrame

local function Push(f, depth)
    n = n + 1
    stackF[n], stackD[n] = f, depth
end
local function Regions(f, ...)
    for i = 1, select("#", ...) do
        local t = select(i, ...)
        if t and t.SetVertexColor then pcall(Consider, t, f) end
    end
end
local function Children(f, depth, ...)
    for i = 1, select("#", ...) do
        local c = select(i, ...)
        local ok, keep = pcall(KeepFrame, c, f)
        if ok and not keep then Push(c, depth) end
    end
end
local function Walk(f, depth)
    if f.IsForbidden and f:IsForbidden() then return end
    Regions(f, f:GetRegions())
    if depth < DEPTH then Children(f, depth + 1, f:GetChildren()) end
end

-- a little each frame drawn (a frame's worth of work: BUDGET ms), the rest on the next – all of it at once when asked
-- (behind the loading screen)
function D.Work(all)
    running = false
    if not D.On() then n = 0; wipe(queued) return end
    local stop = (all == true) and math.huge or (debugprofilestop() + ((D.rushTo and GetTime() < D.rushTo) and RUSH or BUDGET))
    while n > 0 do
        local f, depth = stackF[n], stackD[n]
        stackF[n], stackD[n] = nil, nil
        n = n - 1
        queued[f] = nil
        pcall(Walk, f, depth)
        if debugprofilestop() > stop and n > 0 then
            running = true
            C_Timer.After(0, D.Work)
            return
        end
    end
end
local function Kick()
    if running or n == 0 then return end
    running = true
    C_Timer.After(0, D.Work)
end
-- go through a frame (soon): not again within half a second, unless now is asked
function D.Queue(f, now)
    if type(f) ~= "table" or not f.GetRegions or not D.On() or queued[f] then return end
    local t = GetTime()
    if not now and walked[f] and t - walked[f] < AGAIN then return end
    walked[f], queued[f] = t, true
    Push(f, 0)
    Kick()
end
-- how many frames one holds (a new one built: gone through again)
local function Kids(f)
    local c = f.GetNumChildren and f:GetNumChildren()
    if type(c) ~= "number" or Secret(c) then c = select("#", f:GetChildren()) end
    return c
end

-- ---------------------------------------------------------------- the list (DarkList.lua)
-- Each grey picture of the game's frames by its place, recorded in the game (/wx dark record) – the way a hand-written
-- list says it: gone to directly, no frame searched. Each is still judged as it's met (an icon in its place now:
-- kept) and then watches itself. What the list hasn't got (a window never recorded, a frame it never met) is searched
-- as before. Not used while recording (then all is searched, to find more), nor with darkWalk set.
local done = {}   -- a root of the list -> all of its pictures found (a window not loaded yet, rows not built: not yet)
local tried = {}  -- a root of the list -> gone to once (a new one – a window just loaded – is gone to at once)
local rootOf = setmetatable({}, weak)   -- a hooked window -> its name in the list
function D.List()
    local L = ns.DARK_LIST
    if D.recording or type(L) ~= "table" or (db() and db().darkWalk == true) then return nil end
    return L
end
local function Apply(node, obj)
    local missing, regs, frames = 0, nil, nil
    for k, v in pairs(node) do
        local o
        if type(k) == "number" then
            if k < 0 then regs = regs or { obj:GetRegions() }; o = regs[-k]
            else frames = frames or { obj:GetChildren() }; o = frames[k] end
        else
            o = rawget(obj, k)
        end
        if type(o) ~= "table" or (o.IsForbidden and o:IsForbidden()) then
            missing = missing + 1
        elseif type(v) == "table" then
            missing = missing + Apply(v, o)
        elseif o.GetObjectType and o:GetObjectType() == "Texture" then
            pcall(Consider, o, o:GetParent())
        end
    end
    return missing
end
function D.ApplyRoot(name, node)
    local obj = rawget(_G, name)
    if type(obj) ~= "table" then return false end
    tried[name] = true
    if type(node) == "table" then
        local ok, miss = pcall(Apply, node, obj)
        done[name] = (ok and miss == 0) or nil
    else
        if obj.GetObjectType and obj:GetObjectType() == "Texture" then pcall(Consider, obj, obj:GetParent()) end
        done[name] = true
    end
    return true
end
-- every root of the list that's there now and not all found yet – "shown": those on screen (a window opened),
-- "new": those not gone to before (a window's addon just loaded)
function D.ApplyList(which)
    local L = D.List()
    if not L or not D.On() then return end
    for name, node in pairs(L) do
        if not done[name] and not (which == "new" and tried[name]) then
            local obj = rawget(_G, name)
            if type(obj) == "table" and (which ~= "shown" or not obj.IsVisible or obj:IsVisible()) then D.ApplyRoot(name, node) end
        end
    end
end
local soon = false
function D.ListSoon()   -- (next frame: the window has built its rows by then)
    if soon then return end
    soon = true
    C_Timer.After(0, function() soon = false; ns.Safe("dark game", D.ApplyList, "shown") end)
end
-- a window opened: by the list if it has it, else searched
local function Opened(f, name)
    local L = D.List()
    if L and type(name) == "string" and L[name] ~= nil then D.ListSoon() else D.Queue(f) end
end
local function OnShow(self) Opened(self, rootOf[self]) end
local function Hook(f, name)
    if type(f) ~= "table" or not f.HookScript then return end
    if name then rootOf[f] = name end
    if hooked[f] then return end
    hooked[f] = true
    pcall(f.HookScript, f, "OnShow", OnShow)
end
-- ---------------------------------------------------------------- the gear sets (Character > Equipment Manager)
-- Their cards all grey alike, the one you pick wouldn't stand out: its card keeps its colour, a warm light on it – as
-- you pick it, the one before grey again.
local setLight = setmetatable({}, weak)   -- a set's row -> WatchX's light on it
local setRows = setmetatable({}, weak)    -- a row -> its clicks and its selected bar heard
local setsQueued, setsHooked
local function SetPane() return (PaperDollFrame and PaperDollFrame.EquipmentManagerPane) or _G.PaperDollEquipmentManagerPane end
local function Card(row)
    for _, r in ipairs({ row:GetRegions() }) do
        if r ~= row.SelectedBar and r ~= row.HighlightBar and not own[r] and r.GetObjectType and r:GetObjectType() == "Texture" then
            local a = r.GetAtlas and r:GetAtlas()
            if type(a) == "string" and not Secret(a) and a:lower():find("outfitcard", 1, true) then return r end
        end
    end
end
local function Picked(pane, row)
    local id, sel = row.setID, pane.selectedSetID
    if not Secret(id, sel) and id ~= nil and sel ~= nil then return id == sel end
    local bar = row.SelectedBar
    if type(bar) == "table" and bar.IsShown then
        local shown = bar:IsShown()
        return not Secret(shown) and shown == true
    end
    return false
end
function D.SetsSoon()
    if setsQueued then return end
    setsQueued = true
    if C_Timer and C_Timer.After then C_Timer.After(0, function() ns.Safe("dark game", D.Sets) end) else ns.Safe("dark game", D.Sets) end
end
function D.Sets()
    setsQueued = nil
    local pane = SetPane()
    if type(pane) ~= "table" then return end
    if not setsHooked then
        setsHooked = true
        if pane.HookScript then pcall(pane.HookScript, pane, "OnShow", D.SetsSoon) end
        if type(PaperDollEquipmentManagerPane_Update) == "function" then pcall(hooksecurefunc, "PaperDollEquipmentManagerPane_Update", D.SetsSoon) end
    end
    local box = pane.ScrollBox
    if not (type(box) == "table" and box.EnumerateFrames) then return end
    local on = D.On()
    for _, row in box:EnumerateFrames() do
        if not setRows[row] then
            setRows[row] = true
            if row.HookScript then pcall(row.HookScript, row, "OnClick", D.SetsSoon) end
            local bar = row.SelectedBar
            if type(bar) == "table" then
                for _, m in ipairs({ "Show", "Hide", "SetShown" }) do pcall(hooksecurefunc, bar, m, D.SetsSoon) end
            end
        end
        local card = Card(row)
        local pick = on and card ~= nil and Picked(pane, row)
        if card then
            if pick and not chosen[card] then
                chosen[card] = true
                if tinted[card] ~= nil then Untint(card) end
            elseif not pick and chosen[card] then
                chosen[card] = nil
                if on then Consider(card, row) end
            end
        end
        local light = setLight[row]
        if pick then
            if not light then
                light = row:CreateTexture(nil, "BACKGROUND")
                own[light] = true
                light:SetBlendMode("ADD")
                setLight[row] = light
            end
            light:SetAtlas(card:GetAtlas())
            light:ClearAllPoints()
            light:SetAllPoints(card)
            local layer, sub = card:GetDrawLayer()
            light:SetDrawLayer(layer or "BACKGROUND", math.min(7, (tonumber(sub) or 0) + 1))
            light:SetVertexColor(1, 0.72, 0.2, 0.55)
            light:Show()
        elseif light then
            light:Hide()
        end
    end
end

-- every root, and the windows open now – the last queued is gone through first: the windows, then the roots from
-- the top of the list (your action bars first, chat last). With the list: all of it from there, at once – only a
-- root it hasn't got at all is searched.
-- again: a look once more after the first (the loading screen gone, a moment later) – only a part with more frames
-- in it than it had then is gone through again; a window open then (its own showing hook does it as it opens)
function D.All(again)
    if not D.On() then return end
    local L = D.List()
    for _, path in ipairs(WINDOWS) do
        local f = Resolve(path)
        if f then
            local name = path:match("^[^%.]+")
            Hook(f, name)
            if not again and f.IsShown and f:IsShown() and not (L and L[name] ~= nil) then D.Queue(f, true) end
        end
    end
    for i = #ROOTS, 1, -1 do
        local f = Resolve(ROOTS[i])
        if f then
            local ok, c = pcall(Kids, f)
            c = ok and c or nil
            local grew = c == nil or kids[f] == nil or c ~= kids[f]
            kids[f] = c
            if (not again or grew) and not (L and L[ROOTS[i]:match("^[^%.]+")] ~= nil) then D.Queue(f, true) end
        end
    end
    if L then D.ApplyList() end
    D.Plates()
    D.North()
    D.Sets()
end
-- a root the game builds late (its addon loaded after you logged in – the raid's, as you join one): gone through
-- as it's there – once; the list's from there
function D.LateRoots()
    if not D.On() or not D.entered then return end
    local L = D.List()
    for _, path in ipairs(ROOTS) do
        local f = Resolve(path)
        if f and kids[f] == nil then
            local ok, c = pcall(Kids, f)
            kids[f] = ok and c or 0
            if not (L and L[path:match("^[^%.]+")] ~= nil) then D.Queue(f, true) end
        end
    end
end
-- every picture back as it was
function D.Restore()
    n = 0
    wipe(queued)
    wipe(walked)
    wipe(done)
    wipe(tried)
    wipe(plated)
    if north then north:Hide() end
    wipe(chosen)
    for _, light in pairs(setLight) do light:Hide() end
    for t in pairs(tinted) do pcall(Untint, t) end
end
function D.Count() local c = 0 for _ in pairs(tinted) do c = c + 1 end return c end
-- WatchX's own picture on a game's frame: never greyed (its colours mean something)
function ns.DarkKeep(t)
    if type(t) ~= "table" then return end
    own[t] = true
    if tinted[t] ~= nil then pcall(Untint, t) end
end
function D.Refresh()
    if D.On() then D.All() else D.Restore() end
end
function ns.SetDarkGame(v)
    if not db() then return end
    db().darkGame = v and true or false
    D.Refresh()
    if v and ns.ThemeName() ~= "dark" and ns.Print then
        ns.Print("The whole game only goes dark with the Dark look. Pick it at Look in Settings > WatchX (the game reloads).")
    end
end

-- ---------------------------------------------------------------- when
-- Once as you log in or /reload; a window as it opens. In play nothing is gone through again – a new target, a page
-- of the bar, a form: the pictures already grey watch themselves. Only a frame the game may build more in (a party
-- member, a new bar, a chat window) is looked at as it changes – and gone through only when it holds a new frame.
local AFTER = {
    GROUP_ROSTER_UPDATE = { "PartyFrame", "CompactPartyFrame", "CompactRaidFrameContainer" },
    PLAYER_LEVEL_UP = { "StatusTrackingBarManager", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" },
    UPDATE_FACTION = { "StatusTrackingBarManager", "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" },
    UPDATE_CHAT_WINDOWS = { "GeneralDockManager" },
}
local ev = CreateFrame("Frame")
for e in pairs(AFTER) do pcall(ev.RegisterEvent, ev, e) end
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(ev.RegisterEvent, ev, "LOADING_SCREEN_DISABLED")
ev:RegisterEvent("ADDON_LOADED")
pcall(ev.RegisterEvent, ev, "NAME_PLATE_UNIT_ADDED")
pcall(ev.RegisterEvent, ev, "CVAR_UPDATE")
ev:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "PLAYER_ENTERING_WORLD" then
        -- only as you log in or /reload (the first time, if the game doesn't say which): any other loading screen keeps
        -- the frames as they were – dark already – so nothing is done then
        local first = not D.entered
        D.entered = true
        if first then ns.Safe("dark game", D.Tidy) end
        if not (a1 == true or a2 == true or first) or not D.On() then return end
        -- (all of it now, behind the loading screen; again as it goes and a little later – faster for a few seconds –
        -- for a bar the game built late)
        D.fresh = true
        if db() and db().darkRecording then D.recording = true end
        D.rushTo = GetTime() + RUSH_S
        ns.Safe("dark game", function() D.All(); D.Work(true) end)
        -- (a full look once more 3 s on, for what the game built late deep inside – slowly: 1 ms a frame, not felt)
        if C_Timer and C_Timer.After then C_Timer.After(3, function() D.rushTo = nil; ns.Safe("dark game", D.All) end) end
        return
    end
    if not D.On() then return end
    if event == "NAME_PLATE_UNIT_ADDED" then D.PlateShown(a1) return end
    if event == "CVAR_UPDATE" then   -- (the minimap set to turn, or not: the north arrow)
        if type(a1) == "string" and not Secret(a1) and a1:lower():find("rotate") then ns.Safe("dark game", D.North) end
        return
    end
    if event == "LOADING_SCREEN_DISABLED" then
        if not D.fresh then return end
        D.fresh = false
        D.rushTo = GetTime() + RUSH_S
        ns.Safe("dark game", D.All, true)
    elseif event == "ADDON_LOADED" then   -- (a window of the game's that loads late: hooked now – from the list at once)
        if type(a1) == "string" and a1:find("^Blizzard_") then
            for _, path in ipairs(WINDOWS) do Hook(Resolve(path), path:match("^[^%.]+")) end
            ns.Safe("dark game", D.ApplyList, "new")
            ns.Safe("dark game", D.LateRoots)
        end
    else
        local L, more = D.List(), false
        for _, path in ipairs(AFTER[event]) do
            local f = Resolve(path)
            if f then
                local ok, c = pcall(Kids, f)
                if ok and c ~= kids[f] then
                    kids[f] = c
                    if L and L[path] ~= nil then done[path], tried[path] = nil, nil; more = true else D.Queue(f, true) end
                end
            end
        end
        if more then ns.Safe("dark game", D.ApplyList, "new") end
    end
end)
-- a window opened the usual way (the game's, not an addon's)
local function Blizz(f)
    local name = type(f) == "table" and f.GetName and f:GetName()
    if type(name) ~= "string" or Secret(name) then return false end
    return not issecurevariable or issecurevariable(name) == true
end
if hooksecurefunc then
    pcall(hooksecurefunc, "ShowUIPanel", function(f) if D.On() and Blizz(f) then Opened(f, f:GetName()) end end)
end

-- ---------------------------------------------------------------- /wx dark here: the frame under your mouse
local function Label(t, parent, i)
    local s = OwnName(t, parent)
    s = s and s:gsub("^%s+", ""):gsub("%s+$", "") or ""
    return s ~= "" and s or ("#" .. i)
end
function D.Here()
    local foci = GetMouseFoci and GetMouseFoci()
    local f = (type(foci) == "table" and foci[1]) or (GetMouseFocus and GetMouseFocus())
    local say = ns.Print or print
    if type(f) ~= "table" or f == WorldFrame or f == UIParent then
        say("Type /wx dark here, hold the mouse over a part of the game's frames and then press Enter.")
        return
    end
    local path, p = {}, f
    for _ = 1, 5 do
        if type(p) ~= "table" or p == UIParent then break end
        local name = p.GetName and p:GetName()
        local key = p.GetParentKey and p:GetParentKey()
        table.insert(path, 1, (type(name) == "string" and not Secret(name)) and name or (type(key) == "string" and not Secret(key)) and ("." .. key)
            or ("(" .. tostring(p.GetObjectType and p:GetObjectType()) .. ")"))
        p = p.GetParent and p:GetParent()
    end
    say("The mouse is on " .. table.concat(path, " › ") .. "." .. (D.On() and "" or " |cffff6060The whole game dark is off now.|r"))
    local lines = 0
    local frames = { f, f.GetParent and f:GetParent() or nil }
    -- (and what lies on it without taking the mouse: an addon's mark on a reward, a border)
    if f.GetChildren then
        for _, c in ipairs({ f:GetChildren() }) do
            if #frames >= 5 then break end
            local shown, mouse = c.IsShown and c:IsShown(), c.IsMouseEnabled and c:IsMouseEnabled()
            if not Secret(shown, mouse) and shown and not mouse then frames[#frames + 1] = c end
        end
    end
    for _, fr in ipairs(frames) do
        if type(fr) == "table" and fr.GetRegions then
            local regions = { fr:GetRegions() }
            for i, t in ipairs(regions) do
                if lines >= 18 then break end
                if t.GetObjectType and t:GetObjectType() == "Texture" then
                    local ok, why = pcall(D.Why, t, fr)
                    local atlas = t.GetAtlas and t:GetAtlas()
                    local file = t.GetTexture and t:GetTexture()
                    local r, g, b = t:GetVertexColor()
                    local what = (type(atlas) == "string" and not Secret(atlas) and atlas ~= "") and atlas or (not Secret(file) and tostring(file)) or "?"
                    local col = Secret(r, g, b) and "secret" or ("%.2f %.2f %.2f"):format(r or 0, g or 0, b or 0)
                    say(("  %s is %s, |cff9d9d9d%s layer, colour %s|r, %s."):format(Label(t, fr, i), tostring(what), tostring(t:GetDrawLayer()), col,
                        tinted[t] ~= nil and "|cff40ff40grey|r" or ok and why and ("|cffffd100kept (" .. tostring(why) .. ")|r")
                        or ok and "|cffaaaaaanot grey yet|r" or "|cffff6060unknown|r"))
                    lines = lines + 1
                end
            end
        end
    end
    if lines == 0 then say("  It has no pictures of its own.") end
end

-- ---------------------------------------------------------------- the list (/wx dark record)
-- Each grey picture's place, the way a hand-written list says it – from a frame with a name, by its keys:
-- "PlayerFrame.PlayerFrameContainer.FrameTexture"; one without a key by its place: "MainActionBar#3" (its 3rd
-- picture), "PartyFrame@2" (its 2nd frame). Kept in the saved settings (written as you /reload or log out).
local function Index(o, ...)
    for i = 1, select("#", ...) do if select(i, ...) == o then return i end end
end
function D.Path(o, depth)
    depth = depth or 0
    if type(o) ~= "table" or depth > 24 then return nil end
    local name = o.GetName and o:GetName()
    if Secret(name) then return nil end
    if type(name) == "string" and name ~= "" and _G[name] == o then return name end
    local parent = o.GetParent and o:GetParent()
    if type(parent) ~= "table" then return nil end
    local pp = D.Path(parent, depth + 1)
    if not pp then return nil end
    local key = o.GetParentKey and o:GetParentKey()
    if not Secret(key) and type(key) == "string" and key ~= "" and parent[key] == o then return pp .. "." .. key end
    if o.GetObjectType and o:GetObjectType() == "Texture" then
        local i = Index(o, parent:GetRegions())
        return i and (pp .. "#" .. i) or nil
    end
    local i = Index(o, parent:GetChildren())
    return i and (pp .. "@" .. i) or nil
end
function Note(t, kind)
    local rec = db() and db().darkRecord
    if type(rec) ~= "table" then return end
    local ok, p = pcall(D.Path, t)
    if ok and type(p) == "string" and rec[p] ~= "grey" then rec[p] = kind end
end
function D.Recorded()
    local rec, c = db() and db().darkRecord, 0
    if type(rec) == "table" then for _ in pairs(rec) do c = c + 1 end end
    return c
end
-- a recording, once taken into the list (tools/make_darklist.py keeps it, in tools/darkrecord.txt): out of the saved
-- settings a week after it stopped – it's big, and they're read at each login and written at each /reload
local KEEP_RECORD = 7 * 24 * 3600
function D.Tidy()
    local d = db()
    if not d or d.darkRecording or type(d.darkRecord) ~= "table" then return end
    local done = tonumber(d.darkRecordDone)
    if done and time() - done < KEEP_RECORD then return end
    d.darkRecord, d.darkRecordDone = nil, nil
end
function D.Record()
    local say = ns.Print or print
    if not db() then return end
    if D.recording then
        D.recording, db().darkRecording, db().darkRecordDone = nil, nil, time()
        say(("%d pictures recorded. Type /reload to save them, then run tools/make_darklist.py within a week."):format(D.Recorded()))
        say("The tool keeps them, and WatchX drops them from its saved settings after that week.")
        return
    end
    if not D.On() then say("Recording needs the Dark look with the whole game dark on (/wx dark on).") return end
    if type(db().darkRecord) ~= "table" then db().darkRecord = {} end
    D.recording, db().darkRecording, db().darkRecordDone = true, true, nil
    for t in pairs(tinted) do if not plateArt[t] then Note(t, "grey") end end
    for t in pairs(watched) do if tinted[t] == nil then Note(t, "watch") end end
    D.All()
    say("Recording now. Open every window you use, then type /wx dark record again to stop.")
    say("Think of character, spellbook, talents, bags, bank, mail, merchant, auction house, quests, groups, PvP, "
        .. "friends, guild, the map, the game menu and settings.")
end

-- /wx dark plate: every picture of the target's name plate (or the first shown) (its place, art, layer, colour, size) written down – to
-- see what makes its edge before the plates are taken in. Kept in the saved settings (written as you /reload).
-- one line for a picture: its place, its art, its layer, its colour, its size, grey or why kept
local function Str(v) if Secret(v) then return "secret" end return tostring(v) end
local function Line(t, f, label)
    local okA, atlas = pcall(t.GetAtlas, t)
    local okF, file = pcall(t.GetTexture, t)
    local okC, r, g, b = pcall(t.GetVertexColor, t)
    local okS, w, h = pcall(t.GetSize, t)
    local okV, shown = pcall(t.IsShown, t)
    local okW, why = pcall(D.Why, t, f)
    local what = (okA and atlas and not Secret(atlas) and atlas ~= "") and ("atlas " .. atlas) or ("file " .. (okF and Str(file) or "?"))
    local col = (okC and not Secret(r, g, b) and r) and ("%.2f %.2f %.2f"):format(r, g, b) or "secret"
    local size = (okS and not Secret(w, h) and w) and ("%.0fx%.0f"):format(w, h) or "?"
    return ("%s | %s | %s | %s | %s%s%s"):format(label, what, Str(t.GetDrawLayer and t:GetDrawLayer()), col, size,
        (okV and not Secret(shown) and shown == false) and " | hidden" or "",
        tinted[t] ~= nil and " | grey" or (okW and why) and (" | kept: " .. tostring(why)) or "")
end
-- every picture of a frame and the frames in it (but those skip says no to), up to cap lines
local function DumpWalk(out, f, path, depth, cap, skip)
    if depth > 10 or #out >= cap or type(f) ~= "table" then return end
    local regs = f.GetRegions and { f:GetRegions() } or {}
    for i, t in ipairs(regs) do
        if #out >= cap then return end
        if t.GetObjectType and t:GetObjectType() == "Texture" then
            local key = t.GetParentKey and t:GetParentKey()
            out[#out + 1] = Line(t, f, path .. ((type(key) == "string" and not Secret(key)) and ("." .. key) or ("#" .. i)))
        end
    end
    local kidsOf = f.GetChildren and { f:GetChildren() } or {}
    for i, c in ipairs(kidsOf) do
        if not (skip and skip(c, f)) then
            local key = c.GetParentKey and c:GetParentKey()
            DumpWalk(out, c, path .. ((type(key) == "string" and not Secret(key)) and ("." .. key) or ("@" .. i)), depth + 1, cap, skip)
        end
    end
end
function D.Plate()
    local say = ns.Print or print
    if not db() then return end
    -- the target's plate, or else the first one shown
    local ok, plate = pcall(function() return C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("target") end)
    local okAll, all = pcall(function() return C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() end)
    local count = (okAll and type(all) == "table") and #all or 0
    local from = "target"
    if not ok or type(plate) ~= "table" then
        plate, from = (okAll and type(all) == "table") and all[1] or nil, "the first shown"
    end
    local out = { ("from %s · %d plates shown · target's plate: %s"):format(from, count, ok and tostring(plate ~= nil and from == "target") or "error") }
    db().darkPlate = out
    if type(plate) ~= "table" then
        say("No nameplate is shown. Stand where nameplates show (press V), then type /wx dark plate.")
        return
    end
    local name = plate.GetName and plate:GetName()
    DumpWalk(out, plate, (type(name) == "string" and not Secret(name)) and name or "plate", 0, 300)
    say(("Recorded %d pictures of %s nameplate. Type /reload to save them."):format(#out - 1,
        from == "target" and "the target's" or "a"))
end
-- /wx dark map: every picture of the game's minimap (its ring, the north arrow, the buttons round it) written down –
-- not the addons' buttons, not the map's pins
function D.Map()
    local say = ns.Print or print
    if not db() then return end
    local out = {}
    local function Skip(c, parent)
        local name = c.GetName and c:GetName()
        if type(name) == "string" and not Secret(name) then
            return issecurevariable ~= nil and issecurevariable(name) ~= true   -- (an addon's)
        end
        local key = c.GetParentKey and c:GetParentKey()
        return parent == rawget(_G, "Minimap") and not (type(key) == "string" and not Secret(key))   -- (a pin)
    end
    local function Inside(f, top)
        local p = f
        for _ = 1, 20 do if p == nil then return false end if p == top then return true end p = p.GetParent and p:GetParent() end
        return false
    end
    local cluster = rawget(_G, "MinimapCluster")
    if type(cluster) == "table" then DumpWalk(out, cluster, "MinimapCluster", 0, 500, Skip) end
    for _, n in ipairs({ "MinimapBackdrop", "GameTimeFrame", "TimeManagerClockButton" }) do
        local f = rawget(_G, n)
        if type(f) == "table" and not (type(cluster) == "table" and Inside(f, cluster)) then DumpWalk(out, f, n, 0, 500, Skip) end
    end
    for _, n in ipairs({ "MinimapCompassTexture", "MinimapCompassTextureUnderlay", "MinimapNorthTag" }) do
        local t = rawget(_G, n)
        if type(t) == "table" and t.GetObjectType and t:GetObjectType() == "Texture" then
            local parent = t:GetParent()
            out[#out + 1] = Line(t, parent, n) .. " | in " .. tostring(D.Path(parent) or "?")
        end
    end
    db().darkMap = out
    say(("Recorded %d pictures of the minimap. Type /reload to save them."):format(#out))
end

-- /wx dark frame: every picture of the window under the mouse (the whole of it, from its top frame), or of one by its
-- name (/wx dark frame CompactRaidFrameManager), written down – to see what keeps a part of it gold
function D.Frame(name)
    local say = ns.Print or print
    if not db() then return end
    local f
    if name and name ~= "" then
        f = rawget(_G, name)
    else
        local foci = GetMouseFoci and GetMouseFoci()
        f = (type(foci) == "table" and foci[1]) or (GetMouseFocus and GetMouseFocus())
        for _ = 1, 30 do   -- (up to the frame just under UIParent: the window, all of it)
            local p = type(f) == "table" and f.GetParent and f:GetParent()
            if type(p) ~= "table" or p == UIParent or p == WorldFrame then break end
            f = p
        end
    end
    if type(f) ~= "table" or f == WorldFrame or f == UIParent or not f.GetRegions then
        say("Type /wx dark frame, hold the mouse over the window and press Enter – or /wx dark frame <its name>.")
        return
    end
    local n = f.GetName and f:GetName()
    n = (type(n) == "string" and not Secret(n)) and n or "frame"
    local out = { "frame " .. n .. (D.On() and "" or " · the whole game dark is off") }
    DumpWalk(out, f, n, 0, 600)
    db().darkFrame = out
    say(("Recorded %d pictures of %s. Type /reload to save them."):format(#out - 1, n))
end

-- /wx dark: on / off · /wx dark on|off · /wx dark here · /wx dark record · /wx dark plate · /wx dark map · /wx dark frame
function D.Command(rest)
    local raw = rest or ""
    rest = raw:lower()
    if rest == "frame" or rest:find("^frame ") then D.Frame((raw:match("^%S+%s+(%S+)"))) return end
    if rest == "here" or rest == "why" then D.Here() return end
    if rest == "record" then D.Record() return end
    if rest == "plate" then D.Plate() return end
    if rest == "map" then D.Map() return end
    local v
    if rest == "on" then v = true elseif rest == "off" then v = false else v = db() and db().darkGame == false end
    ns.SetDarkGame(v)
    if ns.Print then
        ns.Print("The whole game dark is " .. (v and "|cff40ff40on|r." or "|cffff6060off|r, and the game's own colours are back."))
    end
end
