-- WatchX – Teleports & portals (mage): a button of its own – click it for all the teleports and portals you know,
-- teleports in one row and portals under, each with its town's name; click one and the game casts it. A macro on your
-- bars can click it too (/click WatchXPorts – /wx ports macro makes one). The spells are the game's own secure buttons;
-- the list is read from your spellbook each time it opens (out of a fight – it closes when one starts). Moves with
-- Unlock bars.

local _, ns = ...
local K = ns.Kit
local Backdrop, ClampScale, EDGE, FlatButton, LoadPoint = K.Backdrop, K.ClampScale, K.EDGE, K.Button, K.LoadPoint
local MakeLabel, Pct, Rescale, SavePoint, SetButtonText = K.MakeLabel, K.Pct, K.Rescale, K.SavePoint, K.SetText
local Tip = K.Tip
local db = function() return ns.db end

local btn, menu, esc, label, pending, Dropped
local closedAt = 0   -- (closed by a click outside it: that same click on a macro mustn't open it again)
local CELL, ICON_SZ = 70, 34
local FALLBACK = "Interface\\Icons\\Spell_Arcane_PortalStormWind"
local RUNES = { tele = 17031, portal = 17032 }   -- Rune of Teleportation, Rune of Portals
local Plain = ns.Plain   -- (a hidden value -> nil)
local function Mage() local _, c = UnitClass("player"); return c == "MAGE" end
local function Shown() return db() and db().portsButton ~= false end
-- the towns in the game's order (Alliance, Horde, then the rest); one not listed goes last
local TOWNS = { "Stormwind", "Ironforge", "Darnassus", "Exodar", "Theramore", "Orgrimmar", "Undercity",
    "Thunder Bluff", "Silvermoon", "Stonard", "Shattrath", "Dalaran" }
local ORDER = {}
for i, t in ipairs(TOWNS) do ORDER[t] = i end
-- their spell IDs (classic, TBC, Wrath): asked too, in case the spellbook can't be read
local IDS = { 3561, 3562, 3565, 32271, 49359, 3567, 3563, 3566, 32272, 49358, 33690, 35715, 53140,
    10059, 11416, 11419, 32266, 49360, 11417, 11418, 11420, 32267, 49361, 33691, 35717, 53142 }
local function Name(id)
    local f = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    if not f then return nil end
    local ok, n = pcall(f, id)
    n = ok and Plain(n)
    return type(n) == "string" and n or nil
end
local function Texture(id)
    local f = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
    if not (f and id) then return nil end
    local ok, t = pcall(f, id)
    return ok and Plain(t) or nil
end
-- "tele" / "portal" and its town, from its name ("Teleport: Stormwind", "Portal: Dalaran")
local function Kind(name)
    local town = name:match("^Teleport:%s*(.+)$") or name:match("^Ancient Teleport:%s*(.+)$")
    if town then return "tele", town end
    town = name:match("^Portal:%s*(.+)$") or name:match("^Ancient Portal:%s*(.+)$")
    if town then return "portal", town end
end
local function Known(id)
    for _, f in ipairs({ IsPlayerSpell or false, IsSpellKnown or false }) do
        if f then
            local ok, v = pcall(f, id)
            if ok and Plain(v) then return true end
        end
    end
    return false
end
-- your spellbook (the new way, else the old)
local function BookIDs()
    local out = {}
    local SB = C_SpellBook
    if SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo then
        local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
        local okN, lines = pcall(SB.GetNumSpellBookSkillLines)
        for l = 1, okN and tonumber(lines) or 0 do
            local okL, li = pcall(SB.GetSpellBookSkillLineInfo, l)
            if okL and type(li) == "table" then
                local off, n = tonumber(li.itemIndexOffset) or 0, tonumber(li.numSpellBookItems) or 0
                for i = off + 1, off + n do
                    local okI, it = pcall(SB.GetSpellBookItemInfo, i, bank)
                    if okI and type(it) == "table" and it.spellID and not it.isPassive then out[#out + 1] = it.spellID end
                end
            end
        end
    elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemInfo then
        local okT, tabs = pcall(GetNumSpellTabs)
        for t = 1, okT and tonumber(tabs) or 0 do
            local _, _, off, n = GetSpellTabInfo(t)
            for i = (off or 0) + 1, (off or 0) + (n or 0) do
                local kind, id = GetSpellBookItemInfo(i, "spell")
                if kind == "SPELL" and id then out[#out + 1] = id end
            end
        end
    end
    return out
end
-- yours: { tele = { { id, name, town }, … }, portal = { … } }, each in the towns' order
local function Spells()
    local out, seen = { tele = {}, portal = {} }, {}
    local function Add(id)
        local n = Name(id)
        if not n or seen[n] then return end
        local k, town = Kind(n)
        if not k then return end
        seen[n] = true
        table.insert(out[k], { id = id, name = n, town = town })
    end
    for _, id in ipairs(BookIDs()) do Add(id) end
    for _, id in ipairs(IDS) do if Known(id) then Add(id) end end
    local function Before(a, b)
        local x, y = ORDER[a.town] or 99, ORDER[b.town] or 99
        if x ~= y then return x < y end
        return a.town < b.town
    end
    table.sort(out.tele, Before)
    table.sort(out.portal, Before)
    return out
end
ns.PortSpells = Spells
local function Count(item)
    local f = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not f then return 0 end
    local ok, n = pcall(f, item)
    return ok and tonumber(Plain(n)) or 0
end
-- Forever's Scroll of Liminal Passage (mages): to a party member, anywhere – both of you resting, at an inn or in a
-- city. Found in your bags by its name; { id, icon, name, count } or nil.
local LIMINAL = "liminal passage"
local function Scroll()
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return nil end
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local okN, n = pcall(C.GetContainerNumSlots, bag)
        for slot = 1, okN and tonumber(Plain(n)) or 0 do
            local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
            local id = ok and type(info) == "table" and Plain(info.itemID)
            if id then
                local nm = Plain(info.itemName)
                if type(nm) ~= "string" and C_Item and C_Item.GetItemNameByID then nm = Plain(C_Item.GetItemNameByID(id)) end
                if type(nm) ~= "string" and type(Plain(info.hyperlink)) == "string" then nm = info.hyperlink:match("%[(.-)%]") end
                if type(nm) == "string" and nm:lower():find(LIMINAL, 1, true) then
                    local icon = Plain(info.iconFileID) or (GetItemIcon and Plain(GetItemIcon(id)))
                    return { id = id, icon = icon, name = nm, count = math.max(1, Count(id)) }
                end
            end
        end
    end
end
ns.PortScroll = Scroll

ns.PORTS_ARC = { 0.6, 0.48, 1 }   -- (the menu's colour: arcane violet – it's no gear or trinket list)
-- the menu: two rows of the game's secure spell buttons
local function Cell(i)
    local b = CreateFrame("Button", "WatchXPortsSpell" .. i, menu, "SecureActionButtonTemplate")
    b:SetSize(ICON_SZ, ICON_SZ)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "spell")
    -- a thin violet edge (the menu's arcane colour), a dark line inside it, the icon; under the mouse the game's own
    -- action-button light
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetPoint("TOPLEFT", -2, 2); b.border:SetPoint("BOTTOMRIGHT", 2, -2)
    b.border:SetColorTexture(ns.PORTS_ARC[1], ns.PORTS_ARC[2], ns.PORTS_ARC[3], 0.95)
    b.inner = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.inner:SetPoint("TOPLEFT", -1, 1); b.inner:SetPoint("BOTTOMRIGHT", 1, -1)
    b.inner:SetColorTexture(0, 0, 0, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    hl:SetBlendMode("ADD")
    b.town = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.town:SetPoint("TOP", b, "BOTTOM", 0, -3)
    b.town:SetWidth(CELL - 4)
    b.town:SetWordWrap(false)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.itemID then   -- the scroll: to a party member
            if not (GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID)) then
                GameTooltip:SetText(self.itemName or "Scroll of Liminal Passage")
            end
            GameTooltip:AddLine(self.who and ("To " .. self.who) or "To a party member – join a party first", 1, 0.82, 0)
            GameTooltip:AddLine("Both of you resting – at an inn or in a city.", 0.7, 0.7, 0.7, true)
        elseif not (GameTooltip.SetSpellByID and self.id and pcall(GameTooltip.SetSpellByID, GameTooltip, self.id)) then
            GameTooltip:SetText(self.spell or "")
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
    b:SetScript("PostClick", function() if not InCombatLockdown() then menu:Hide() end end)
    return b
end
local function BuildMenu()
    menu = CreateFrame("Frame", "WatchXPortsMenu", UIParent)
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:SetMovable(true)
    menu:RegisterForDrag("LeftButton")   -- (Shift-drag on its back or a heading: not on a spell – that would cast it)
    menu:SetScript("OnDragStart", function(self)
        if IsShiftKeyDown() and not InCombatLockdown() and btn and btn:IsShown() then self.dragging = true; self:StartMoving() end
    end)
    menu:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if not InCombatLockdown() then ns.Safe("ports", Dropped) end
    end)
    -- the arcane's own colours (not the gold of the gear and trinket lists): solid deep violet (nothing shows
    -- through), a violet edge, an arcane light along its top; each row's name in the title font, a line under it
    local ARC, ARC_TEXT = ns.PORTS_ARC, { 0.8, 0.76, 1 }
    if Backdrop(menu, { bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } }) then
        menu:SetBackdropColor(0.06, 0.035, 0.12, 0.97)
        menu:SetBackdropBorderColor(ARC[1], ARC[2], ARC[3], 1)
    end
    menu.glow = menu:CreateTexture(nil, "BORDER")
    menu.glow:SetPoint("TOPLEFT", menu, "TOPLEFT", 3, -3)
    menu.glow:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -3, -3)
    menu.glow:SetHeight(46)
    menu.glow:SetColorTexture(1, 1, 1, 1)
    if not (CreateColor and menu.glow.SetGradient and pcall(menu.glow.SetGradient, menu.glow, "VERTICAL",
            CreateColor(ARC[1], ARC[2], ARC[3], 0), CreateColor(ARC[1], ARC[2], ARC[3], 0.2))) then
        menu.glow:SetColorTexture(ARC[1], ARC[2], ARC[3], 0.08)
    end
    menu.heads, menu.lines = {}, {}
    for _, k in ipairs({ "tele", "portal", "scroll" }) do
        local h = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        ns.TitleFont(h, 13)
        h:SetTextColor(ARC_TEXT[1], ARC_TEXT[2], ARC_TEXT[3])
        menu.heads[k] = h
        local l = menu:CreateTexture(nil, "ARTWORK")
        l:SetColorTexture(ARC[1], ARC[2], ARC[3], 0.4)
        l:SetHeight(1)
        menu.lines[k] = l
    end
    -- under the scroll: someone resting where you want to go, asked for a moment in their group (Liminal.lua)
    menu.find = FlatButton(menu, "Find someone there \194\187", 160, 20, function()
        if not InCombatLockdown() then menu:Hide() end
        if ns.Liminal then ns.Liminal.Open() end
    end)
    menu.find:SetScript("OnEnter", function(self)
        Tip(self, "Find someone there", "Pick a town with an inn or a city. WatchX finds who's there (/who) and whispers the one you choose. When they invite you, use the scroll and you're there.")
    end)
    menu.find:SetScript("OnLeave", GameTooltip_Hide)
    menu.find:Hide()
    -- under the portals: start or stop selling them (PortalSeller.lua) – also a right-click on the button, /wx sell
    menu.sell = FlatButton(menu, "Sell portals \194\187", 160, 20, function()
        if not InCombatLockdown() then menu:Hide() end
        if ns.SellToggle then ns.SellToggle() end
    end)
    menu.sell:SetScript("OnEnter", function(self)
        Tip(self, (ns.Sell and ns.Sell.on) and "Stop selling" or "Sell portals",
            "WatchX hears who wants a portal in chat (WTB port to IF), whispers your price and invites them – the ledger lists them: click one, the portal's cast.",
            "|cff999999Your price: Settings > Portal seller · also a right-click on the teleports button, or /wx sell|r")
    end)
    menu.sell:SetScript("OnLeave", GameTooltip_Hide)
    menu.sell:Hide()
    menu.none = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    menu.none:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, -12)
    menu.none:SetText("No teleports or portals learnt yet.")
    menu.cells = {}
    menu:Hide()
    -- Esc closes it: a plain frame of its own in the game's list (the menu holds secure buttons – Esc in a
    -- fight must not touch it)
    esc = CreateFrame("Frame", "WatchXPortsEsc", UIParent)
    esc:Hide()
    tinsert(UISpecialFrames, "WatchXPortsEsc")
    esc:SetScript("OnHide", function(self)
        pcall(self.UnregisterEvent, self, "GLOBAL_MOUSE_DOWN")
        if menu:IsShown() and not InCombatLockdown() then menu:Hide() end
    end)
    -- a click anywhere else (the world too) closes it – the game tells of every click only while it's open
    esc:SetScript("OnShow", function(self) pcall(self.RegisterEvent, self, "GLOBAL_MOUSE_DOWN") end)
    esc:SetScript("OnEvent", function()
        if not menu:IsShown() or InCombatLockdown() or menu:IsMouseOver() then return end
        if btn and btn:IsShown() and btn:IsMouseOver() then return end   -- (the button: its own click closes it)
        closedAt = GetTime()
        menu:Hide()
    end)
    menu:SetScript("OnShow", function() esc:Show() end)
    menu:SetScript("OnHide", function(self)
        esc:Hide()
        if self.dragging then self.dragging = nil; self:StopMovingOrSizing() end
    end)
end
-- where it opens: on the side of the button you put it (Shift-drag it there); at first above it (under it in the
-- top half of the screen). Without the button: at the mouse. Placed against the screen, not hung on the button (a
-- secure frame hung on a plain one would lock it in a fight).
local SIDES = { top = true, bottom = true, left = true, right = true }
local function Side() local v = db().portsSide; return SIDES[v] and v or nil end
local function ButtonRect(from)
    if not (from and from.IsShown and from:IsShown() and from.GetCenter) then return nil end
    local cx, cy = from:GetCenter()
    if not (cx and cy) then return nil end
    local sc = from:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return cx * sc, cy * sc, (from:GetWidth() or 36) * sc / 2, (from:GetHeight() or 36) * sc / 2
end
local function Place(from)
    menu:ClearAllPoints()
    local cx, cy, hw, hh = ButtonRect(from)
    if cx then
        local side = Side() or (cy > (UIParent:GetHeight() or 768) / 2 and "bottom" or "top")
        if side == "top" then menu:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", cx, cy + hh + 8)
        elseif side == "bottom" then menu:SetPoint("TOP", UIParent, "BOTTOMLEFT", cx, cy - hh - 8)
        elseif side == "left" then menu:SetPoint("RIGHT", UIParent, "BOTTOMLEFT", cx - hw - 8, cy)
        else menu:SetPoint("LEFT", UIParent, "BOTTOMLEFT", cx + hw + 8, cy) end
    else
        local ui = UIParent:GetEffectiveScale()
        local x, my = GetCursorPosition()
        menu:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", (x or 0) / ui, (my or 0) / ui + 12)
    end
end
-- Shift-drag it: let go, and it sits on the side of the button nearest where you let go
function Dropped()
    local cx, cy, hw, hh = ButtonRect(btn)
    local mx, my = menu:GetCenter()
    if cx and mx and my then
        local dx, dy = mx - cx, my - cy
        local w, h = (menu:GetWidth() or 100) / 2 + hw, (menu:GetHeight() or 100) / 2 + hh
        local side
        if math.abs(dx) / w > math.abs(dy) / h then side = dx > 0 and "right" or "left"
        else side = dy > 0 and "top" or "bottom" end
        db().portsSide = side
    end
    Place(btn)
end
-- open (by the button, else at the mouse) or close it
function ns.TogglePorts(from)
    if not Mage() then ns.Print("The teleports and portals menu is only for mages.") return end
    if menu and menu:IsShown() then
        if not InCombatLockdown() then menu:Hide() end
        return
    end
    if InCombatLockdown() then ns.Print("The teleports and portals menu can't open in a fight. Try again after it.") return end
    if GetTime() - closedAt < 0.4 then return end   -- (a macro's click just closed it)
    if not menu then BuildMenu() end
    local s = Spells()
    local rows = {}
    if #s.tele > 0 then rows[#rows + 1] = { key = "tele", list = s.tele, head = "Teleports" } end
    if #s.portal > 0 then rows[#rows + 1] = { key = "portal", list = s.portal, head = "Portals" } end
    -- the scroll: one for each in your party (your group in a raid)
    local sc = Scroll()
    if sc then
        local list = {}
        for p = 1, 4 do
            local u = "party" .. p
            if Plain(UnitExists(u)) == true then
                local nm = Plain((UnitName(u)))
                if type(nm) == "string" and nm ~= "" then list[#list + 1] = { scroll = sc, unit = u, town = nm } end
            end
        end
        if #list == 0 then list[1] = { scroll = sc, town = "|cff999999No party|r" } end
        rows[#rows + 1] = { key = "scroll", list = list, head = sc.name, count = sc.count }
    end
    local most, i, y = 0, 0, -11
    for _, h in pairs(menu.heads) do h:Hide() end
    for _, l in pairs(menu.lines) do l:Hide() end
    for _, r in ipairs(rows) do
        most = math.max(most, #r.list)
        local h, n = menu.heads[r.key], RUNES[r.key] and Count(RUNES[r.key]) or 0
        if r.count then h:SetText(r.head .. "  |cff999999×" .. r.count .. "|r")
        else h:SetText(r.head .. (n > 0 and ("  |cff999999" .. n .. (n == 1 and " rune" or " runes") .. "|r") or "")) end
        h:ClearAllPoints()
        h:SetPoint("TOPLEFT", menu, "TOPLEFT", 12, y)
        h:Show()
        local l = menu.lines[r.key]
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, y - 17)
        l:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -10, y - 17)
        l:Show()
        y = y - 26
        for k, sp in ipairs(r.list) do
            i = i + 1
            local b = menu.cells[i] or Cell(i)
            menu.cells[i] = b
            if sp.scroll then   -- the scroll on a party member (the game's own item use, on that unit)
                b.id, b.spell, b.itemID, b.itemName, b.who = nil, nil, sp.scroll.id, sp.scroll.name, sp.unit and sp.town or nil
                b:SetAttribute("type", "item")
                b:SetAttribute("spell", nil)
                b:SetAttribute("item", "item:" .. sp.scroll.id)
                b:SetAttribute("unit", sp.unit)
                b.icon:SetTexture(sp.scroll.icon or "Interface\\Icons\\INV_Scroll_05")
            else
                b.id, b.spell, b.itemID, b.itemName, b.who = sp.id, sp.name, nil, nil, nil
                b:SetAttribute("type", "spell")
                b:SetAttribute("item", nil)
                b:SetAttribute("unit", nil)
                b:SetAttribute("spell", sp.name)
                b.icon:SetTexture(Texture(sp.id) or FALLBACK)
            end
            b.town:SetText(sp.town)
            b:ClearAllPoints()
            b:SetPoint("TOP", menu, "TOPLEFT", 8 + (k - 0.5) * CELL, y)
            b:Show()
        end
        y = y - ICON_SZ - 24
        if r.key == "portal" and ns.SellToggle and db().sellOn ~= false then
            SetButtonText(menu.sell, (ns.Sell and ns.Sell.on) and "|cff40ff40Selling|r – stop" or "Sell portals \194\187")
            menu.sell:ClearAllPoints()
            menu.sell:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, y + 4)
            y = y - 22
        end
        if r.key == "scroll" and ns.Liminal and db().liminalOn ~= false then
            menu.find:ClearAllPoints()
            menu.find:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, y + 4)
            y = y - 22
        end
    end
    menu.find:SetShown(sc ~= nil and ns.Liminal ~= nil and db().liminalOn ~= false)
    menu.sell:SetShown(#s.portal > 0 and ns.SellToggle ~= nil and db().sellOn ~= false)
    for j = i + 1, #menu.cells do menu.cells[j]:Hide() end
    menu.none:SetShown(#rows == 0)
    if #rows == 0 then y = -38 end
    menu:SetSize(math.max(#rows == 0 and 250 or (menu.find:IsShown() or menu.sell:IsShown()) and 180 or 150, most * CELL + 16), -y + 6)
    menu.sell:SetWidth(menu:GetWidth() - 20)   -- (the buttons as wide as the rows)
    menu.find:SetWidth(menu:GetWidth() - 20)
    Place(from)
    menu:Show()
end

-- the button
local function Title() return "|cffffd100Teleports & portals|r · drag to move · wheel: size (" .. Pct(btn:GetScale()) .. ")" end
local function BuildButton()
    btn = CreateFrame("Button", "WatchXPorts", UIParent)
    -- its box is what you see, edge and all (the icon 36, its edge 4 round it): lined up with an action button,
    -- the edges meet theirs
    btn:SetSize(44, 44)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(30)   -- (put on an empty slot of a bar: over that button, clicks come here)
    btn:SetClampedToScreen(true)
    btn:SetMovable(true)
    btn:SetScale(ClampScale(db().portsScale))
    local pt = db().portsPoint
    if type(pt) == "table" and not db().portsBox then   -- (saved when its box was the icon alone: same place)
        local p = tostring(pt[1] or "")
        pt[3] = (tonumber(pt[3]) or 0) + (p:find("LEFT") and -4 or p:find("RIGHT") and 4 or 0)
        pt[4] = (tonumber(pt[4]) or 0) + (p:find("TOP") and 4 or p:find("BOTTOM") and -4 or 0)
    end
    db().portsBox = true
    LoadPoint(btn, "portsPoint", { "CENTER", "CENTER", 330, -180 })
    btn.back = btn:CreateTexture(nil, "BACKGROUND")
    btn.back:SetPoint("TOPLEFT", 4, -4); btn.back:SetPoint("BOTTOMRIGHT", -4, 4)
    btn.back:SetColorTexture(0, 0, 0, 1)
    btn.icon = btn:CreateTexture(nil, "ARTWORK")
    btn.icon:SetPoint("TOPLEFT", 4, -4); btn.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    btn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.icon:SetTexture(FALLBACK)
    btn.frame = CreateFrame("Frame", nil, btn)
    btn.frame:SetAllPoints(btn)
    btn.frame:SetFrameLevel(btn:GetFrameLevel() + 1)
    if Backdrop(btn.frame, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 }) then
        btn.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
    end
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 4, -4); hl:SetPoint("BOTTOMRIGHT", -4, 4)
    hl:SetColorTexture(1, 1, 1, 0.15)
    btn:RegisterForClicks("AnyUp")
    btn:RegisterForDrag("LeftButton")
    ns.MoveHover(btn)
    btn:SetScript("OnClick", function(self, button)
        if ns.IsMoving() then return end
        if button == "RightButton" and ns.SellToggle and db().sellOn ~= false then ns.SellToggle() return end   -- (selling portals: on / off)
        ns.Safe("ports", ns.TogglePorts, self)
    end)
    btn:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    btn:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        -- near an action button: its size, in its grid; else lined up with the others, or the grid
        if not (ns.SnapToButtons and ns.SnapToButtons(self, "portsScale")) and ns.Snap then ns.Snap(self) end
        SavePoint(self, "portsPoint")
        if label then label:Set(self, Title()) end
    end)
    btn:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        Rescale(self, "portsScale", delta)
        SavePoint(self, "portsPoint")
        if label then label:Set(self, Title()) end
    end)
    btn:SetScript("OnEnter", function(self)
        if ns.IsMoving() then return end
        Tip(self, "Teleports & portals", "Click to list all the ones you know, then click one to cast it.",
            "Shift-drag the list by its edge or a heading to choose which side it opens on.",
            (db().sellOn ~= false and ("Right-click to sell portals, now " .. ((ns.Sell and ns.Sell.on) and "|cff40ff40on|r" or "off")) or nil),
            "|cff999999A macro on your bars can open it too: /click WatchXPorts|r")
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    btn:EnableMouseWheel(false)
    btn:Hide()
end
-- shown for a mage who knows one (or while the bars are unlocked); made for every mage, so the macro works
-- with the button switched off too
local known, spellsNew   -- your ports as last read; true: the spellbook changed since (read again)
local function Refresh()
    pending = nil
    if not Mage() then return end
    if not btn then BuildButton() end
    if spellsNew or not known then known, spellsNew = Spells(), nil end   -- (a bag change: not the spellbook again)
    local s = known
    local first = s.portal[1] or s.tele[1]
    local sc = not first and Scroll() or nil   -- (only the scroll: the button for it alone)
    btn.icon:SetTexture((first and Texture(first.id)) or (sc and sc.icon) or FALLBACK)
    btn:SetShown(Shown() and (first ~= nil or sc ~= nil or ns.IsMoving()))
end
function ns.RefreshPorts() ns.Safe("ports", Refresh) end
function ns.PortsMove(on)
    if on then
        if not (Mage() and Shown()) then return end
        if not btn then BuildButton() end
        btn:Show()
        btn:EnableMouseWheel(true)
        label = label or MakeLabel("WatchXPortsLabel")
        label:Set(btn, Title())
    elseif btn then
        if btn.dragging then btn.dragging = nil; btn:StopMovingOrSizing() end
        btn:EnableMouseWheel(false)
        if label then label:Hide() end
        ns.RefreshPorts()
    end
end
-- /wx ports macro: a macro for your bars ("WX Ports": /click WatchXPorts), on your cursor to drop on one
function ns.PortsMacro()
    if InCombatLockdown() then ns.Print("Macros can't be made in a fight. Try /wx ports macro again after it.") return end
    if not (CreateMacro and GetMacroIndexByName) then
        ns.Print("Make a macro yourself (Esc > Macros) with the line /click WatchXPorts in it.") return
    end
    local idx = GetMacroIndexByName("WX Ports")
    if not idx or idx == 0 then
        local s = Spells()
        local first = s.portal[1] or s.tele[1]
        local ok, r = pcall(CreateMacro, "WX Ports", (first and Texture(first.id)) or "Spell_Arcane_PortalStormWind",
            "/click WatchXPorts", true)
        idx = ok and tonumber(r)
        if not idx or idx == 0 then
            ns.Print("Couldn't make the macro. Your character's macros may be full. Make one yourself (Esc > Macros) with the line /click WatchXPorts in it.")
            return
        end
    end
    if PickupMacro then pcall(PickupMacro, idx) end
    ns.Print("The macro \"WX Ports\" is on your mouse. Drop it on one of your bars (it's under Esc > Macros too).")
end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_REGEN_DISABLED", "BAG_UPDATE_DELAYED" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_REGEN_DISABLED" then   -- (a fight: closed while the game still lets it)
        if menu and menu:IsShown() then pcall(menu.Hide, menu) end
        return
    end
    if e ~= "BAG_UPDATE_DELAYED" then spellsNew = true end
    if pending then return end   -- (the spellbook can change a lot at once: read once, a moment later)
    pending = true
    C_Timer.After(0.5, ns.RefreshPorts)
end)
