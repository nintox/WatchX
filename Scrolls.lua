-- WatchX: right-click a scroll you can't read yet (a mage's "Scroll: …") to cast Comprehend Scroll on it – one
-- click instead of the spell and then the scroll. A rogue's the same for a locked box: right-click, Pick Lock on it.
--
-- How: while the mouse is over such a scroll in your bags (out of combat), a secure button sits over it whose
-- right-click is "/cast Comprehend Scroll" + "/use <bag> <slot>" (the pending spell then lands on that item). A
-- left-click goes through to the bag as usual (drag, move). Never in a fight (the game hides it then), and not
-- while you're writing a letter (right-click puts the scroll in the mail).
local _, ns = ...

-- Comprehend Scroll's IDs on WoW Forever (the client has several ranks / versions of it)
local SPELL_IDS = { 1309973, 1310030, 1296017, 1309965, 1310029 }
local SPELL_NAME = "Comprehend Scroll"
-- Pick Lock (rogues): on a box whose tooltip says Locked
local LOCK_IDS = { 1804 }
local LOCK_NAME = "Pick Lock"

local function On()
    return ns.db and ns.db.comprehendClick ~= false
end
local function LockOn()
    return ns.db and ns.db.pickLockClick ~= false
end
local Plain = ns.Plain   -- (a hidden value -> nil)

-- The spell's name if you know it, else nil. Asked of the game once and kept: till the game says your spells
-- changed (a new rank counts at once), and a "no" for 10 seconds at most (the spellbook not yet read at login).
local kept, keptAt = {}, {}   -- the list of IDs -> the name, or false
local function Ask(ids, fallback)
    local SB = C_SpellBook or {}
    local ways = { SB.IsSpellKnown or false, SB.IsSpellInSpellBook or false, IsPlayerSpell or false, IsSpellKnown or false }
    for _, id in ipairs(ids) do
        local known = false
        for _, f in ipairs(ways) do
            if f then
                local ok, yes = pcall(f, id)
                if ok and Plain(yes) == true then known = true break end
            end
        end
        if known then
            local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
            local ok, n = pcall(get or function() end, id)
            n = ok and Plain(n)
            return type(n) == "string" and n or fallback
        end
    end
    -- not found by ID: by name (the spellbook answers only for spells you have)
    local info = C_Spell and C_Spell.GetSpellInfo
    if info then
        local ok, t = pcall(info, fallback)
        if ok and type(t) == "table" and Plain(t.name) then return fallback end
    end
    return nil
end
local function Known(ids, fallback)
    local k = kept[ids]
    if k then return k end
    if k == false and GetTime() - (keptAt[ids] or 0) < 10 then return nil end
    local n = Ask(ids, fallback)
    kept[ids], keptAt[ids] = n or false, GetTime()
    return n
end
do
    local ev = CreateFrame("Frame")
    for _, e in ipairs({ "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_ENTERING_WORLD", "PLAYER_TALENT_UPDATE" }) do
        pcall(ev.RegisterEvent, ev, e)
    end
    ev:SetScript("OnEvent", function() kept[SPELL_IDS], kept[LOCK_IDS] = nil, nil end)
end
function ns.ComprehendSpell() return Known(SPELL_IDS, SPELL_NAME) end
function ns.PickLockSpell()
    local _, c = UnitClass("player")
    if Plain(c) ~= "ROGUE" then return nil end
    return Known(LOCK_IDS, LOCK_NAME)
end

-- Is the item in that bag slot a scroll you can't read yet? Its name starts with "Scroll:". (Being moved: not for
-- the right-click – evenLocked for the purple mark.)
function ns.IsUnreadScroll(bag, slot, evenLocked)
    if not (C_Container and C_Container.GetContainerItemInfo) then return false end
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if not ok or type(info) ~= "table" then return false end
    if Plain(info.isLocked) == true and not evenLocked then return false end
    local link = Plain(info.hyperlink)
    local name = type(link) == "string" and link:match("%[(.-)%]") or nil
    if not name and C_Item and C_Item.GetItemNameByID and Plain(info.itemID) then
        local okN, n = pcall(C_Item.GetItemNameByID, Plain(info.itemID))
        name = okN and Plain(n) or nil
    end
    return type(name) == "string" and name:match("^Scroll:%s") ~= nil
end

-- A box still locked in that bag slot? Its tooltip says Locked (picked, it says right-click to open – that's the
-- bag's own then). tip: the tooltip on screen, read when the game's tooltip data isn't there.
local LOCK_TEXT = LOCKED or "Locked"
function ns.IsLockedBox(bag, slot, tip)
    if not (C_Container and C_Container.GetContainerItemInfo) then return false end
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if not ok or type(info) ~= "table" or Plain(info.isLocked) == true then return false end
    local TI = C_TooltipInfo
    if TI and TI.GetBagItem then
        local okT, data = pcall(TI.GetBagItem, bag, slot)
        if okT and type(data) == "table" and type(data.lines) == "table" then
            for _, l in ipairs(data.lines) do
                if type(l) == "table" and Plain(l.leftText) == LOCK_TEXT then return true end
            end
            return false
        end
    end
    local name = tip and tip.GetName and tip:GetName()
    if name and tip.NumLines then
        for i = 2, tip:NumLines() or 0 do
            local fs = _G[name .. "TextLeft" .. i]
            if fs and Plain(fs:GetText()) == LOCK_TEXT then return true end
        end
    end
    return false
end

-- writing a letter: the mail's Send tab on screen. IsVisible – its own flag stays "shown" once Send Mail was opened,
-- the mailbox long shut (IsShown said yes till a reload: no right-click on a box or a scroll after one letter)
local function WritingMail()
    local f = SendMailFrame
    if not (f and f.IsVisible) then return false end
    local ok, v = pcall(f.IsVisible, f)
    return ok and v == true
end

local btn
local function Build()
    btn = CreateFrame("Button", "WatchXComprehend", UIParent, "SecureActionButtonTemplate")
    btn:SetFrameStrata("TOOLTIP")
    btn:RegisterForClicks("RightButtonUp", "RightButtonDown")   -- (either: the "cast on key down" setting)
    btn:SetAttribute("type2", "macro")
    if btn.SetPassThroughButtons then pcall(btn.SetPassThroughButtons, btn, "LeftButton") end   -- left: the bag's own
    -- the item under the mouse: a clear fill and an edge, gently pulsing (the game's animation) – purple for a scroll,
    -- gold for a locked box
    local glow = btn:CreateTexture(nil, "OVERLAY")
    glow:SetAllPoints()
    btn.glow, btn.edges = glow, {}
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                         { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local t = btn:CreateTexture(nil, "OVERLAY", nil, 1)
        t:SetPoint(e[1]); t:SetPoint(e[2])
        if e[3] then t:SetHeight(2) else t:SetWidth(2) end
        btn.edges[#btn.edges + 1] = t
    end
    if glow.CreateAnimationGroup then
        local ag = glow:CreateAnimationGroup()
        ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha")
        a:SetFromAlpha(1); a:SetToAlpha(0.45); a:SetDuration(0.6)
        btn:SetScript("OnShow", function() ag:Play() end)
        btn:SetScript("OnHide", function() ag:Stop() end)
    end
    btn:SetScript("OnEnter", function(self)
        if not self.bag then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetBagItem(self.bag, self.slot)
    end)
    btn:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        if not InCombatLockdown() then self:Hide() end
        self.bag, self.slot = nil, nil
    end)
    btn:Hide()
    -- a fight: hidden as it begins – the game says so just before it locks such buttons (a state driver on "visibility"
    -- set an attribute nothing read: it stayed over the slot, its right-click a cast, all the fight)
    btn:RegisterEvent("PLAYER_REGEN_DISABLED")
    btn:SetScript("OnEvent", function(self) self:Hide(); self.bag, self.slot = nil, nil end)
end

-- Over that bag button, in UIParent's coordinates (anchored to it, the bag button would turn protected).
local function Cover(owner)
    local l, b, w, h
    if owner.GetScaledRect then l, b, w, h = owner:GetScaledRect() end
    if not (l and b and w and h) then
        local s = owner:GetEffectiveScale() or 1
        l, b = owner:GetLeft(), owner:GetBottom()
        w, h = owner:GetWidth(), owner:GetHeight()
        if not (l and b and w and h) then return false end
        l, b, w, h = l * s, b * s, w * s, h * s
    end
    if w <= 0 or h <= 0 then return false end
    local u = UIParent:GetEffectiveScale() or 1
    btn:ClearAllPoints()
    btn:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l / u, b / u)
    btn:SetSize(w / u, h / u)
    return true
end

local LOOK = {   -- fill, edge, the tooltip line
    scroll = { { 0.7, 0.4, 1, 0.38 }, { 0.85, 0.6, 1, 1 }, { 0.75, 0.55, 1 } },
    lock = { { 1, 0.78, 0.15, 0.34 }, { 1, 0.88, 0.4, 1 }, { 1, 0.82, 0 } },
}
local function Paint(kind)
    local l = LOOK[kind] or LOOK.scroll
    btn.kind = kind
    btn.glow:SetColorTexture(unpack(l[1]))
    for _, t in ipairs(btn.edges) do t:SetColorTexture(unpack(l[2])) end
end
local function Line(tip, spell, kind)
    local c = (LOOK[kind] or LOOK.scroll)[3]
    tip:AddLine("Right-click: " .. spell, c[1], c[2], c[3])
    tip:Show()
end
local saidAt, saidFor   -- (both ways below may see one tooltip: its line once)
local function Why(text) ns.comprehendWhy = text end
-- what a right-click does on that slot: Comprehend Scroll on a scroll you can't read, Pick Lock on a locked box
local function Action(bag, slot, tip)
    local why
    if On() then
        local spell = ns.ComprehendSpell()
        if spell and ns.IsUnreadScroll(bag, slot) then return spell, "scroll" end
        why = spell and ("bag %s slot %s isn't a \"Scroll: …\""):format(tostring(bag), tostring(slot))
            or "Comprehend Scroll isn't in your spellbook"
    end
    if LockOn() then
        local spell = ns.PickLockSpell()
        if spell and ns.IsLockedBox(bag, slot, tip) then return spell, "lock" end
        if spell then why = ("bag %s slot %s is neither a \"Scroll: …\" nor a locked box"):format(tostring(bag), tostring(slot)) end
    end
    Why(why or "it's switched off in Settings > WatchX")
end
local function Hover(tip, bag, slot)
    ns.comprehendSeen = (ns.comprehendSeen or 0) + 1
    if tip ~= GameTooltip then return end
    if not On() and not LockOn() then Why("it's switched off in Settings > WatchX") return end
    if InCombatLockdown() then Why("you were in a fight") return end
    local owner = tip:GetOwner()
    if owner and owner.wxOwnTip then return end   -- (a row of WatchX's own showing that item, not a bag slot: its right-click is its own)
    if btn and owner == btn then bag, slot = btn.bag, btn.slot end
    local key = tostring(owner) .. ":" .. tostring(bag) .. ":" .. tostring(slot)
    if saidAt == GetTime() and saidFor == key then return end
    if btn and owner == btn then   -- (our own tooltip, over the item)
        if not bag then return end
        saidAt, saidFor = GetTime(), key
        Line(tip, btn.spell or SPELL_NAME, btn.kind)
        return
    end
    if not (owner and bag and slot) then Why("the bag didn't say which slot it was") return end
    if WritingMail() then Why("you were writing a letter") return end
    local spell, kind = Action(bag, slot, tip)
    if not spell then return end
    if not btn then Build() end
    if not Cover(owner) then Why("WatchX couldn't find where the bag slot is on the screen") return end
    Why(("it was ready over bag %d slot %d for a right-click"):format(bag, slot))
    btn.bag, btn.slot, btn.spell = bag, slot, spell
    Paint(kind)
    btn:SetAttribute("macrotext2", ("/cast %s\n/use %d %d"):format(spell, bag, slot))
    btn:Show()
    saidAt, saidFor = GetTime(), key
    Line(tip, spell, kind)
end
ns.ComprehendHover = Hover   -- (tests)

-- The bag's tooltip says which slot the mouse is over.
if GameTooltip and hooksecurefunc then
    hooksecurefunc(GameTooltip, "SetBagItem", function(tip, bag, slot) ns.Safe("comprehend", Hover, tip, bag, slot) end)
end
-- Bag addons that show the item another way: the slot from the button under it.
if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tip)
        if tip ~= GameTooltip then return end
        local owner = tip.GetOwner and tip:GetOwner()
        if not owner then return end
        if owner == btn then ns.Safe("comprehend", Hover, tip) return end
        local bag, slot
        if owner.GetSlotAndBagID then slot, bag = owner:GetSlotAndBagID()
        elseif owner.GetBagID and owner.GetID then bag, slot = owner:GetBagID(), owner:GetID() end
        if type(bag) == "number" and type(slot) == "number" and bag >= 0 and bag <= 5 then
            ns.Safe("comprehend", Hover, tip, bag, slot)
        end
    end)
end
-- a letter opened while it's up: away (right-click is the mail's then); and once a cast's done (the box picked: the
-- next hover finds it open, and right-click is the bag's – to open it)
do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("MAIL_SHOW")
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")
    ev:SetScript("OnEvent", function()
        if btn and btn:IsShown() and not InCombatLockdown() then btn:Hide(); btn.bag, btn.slot = nil, nil end
    end)
end

-- Every "Scroll: …" in your bags marked: a light purple fill and edge, to find it at once (Settings: Mark scrolls in
-- your bags). On a frame of ours over the bag's own button (never a field on the game's button); looked at as a bag
-- opens and as your bags change – never each frame.
local marks = setmetatable({}, { __mode = "k" })   -- the bag's item button -> our mark over it
local function MarkOn() return ns.db and ns.db.scrollMark ~= false end
local function Mark(button)
    local m = marks[button]
    if m then return m end
    m = CreateFrame("Frame", nil, button)
    m:SetAllPoints()
    m:SetFrameLevel((button:GetFrameLevel() or 1) + 1)
    local fill = m:CreateTexture(nil, "OVERLAY")
    fill:SetAllPoints()
    fill:SetColorTexture(0.7, 0.4, 1, 0.2)
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
                         { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false } }) do
        local t = m:CreateTexture(nil, "OVERLAY", nil, 1)
        t:SetColorTexture(0.78, 0.52, 1, 0.9)
        t:SetPoint(e[1]); t:SetPoint(e[2])
        if e[3] then t:SetHeight(2) else t:SetWidth(2) end
    end
    marks[button] = m
    return m
end
local function MarkButton(button, on)
    local bag = button.GetBagID and button:GetBagID()
    local slot = button.GetID and button:GetID()
    local yes = on and type(bag) == "number" and type(slot) == "number" and ns.IsUnreadScroll(bag, slot, true)
    if yes then Mark(button):Show() elseif marks[button] then marks[button]:Hide() end
end
-- Marks on the bags' item buttons, for this and for the gear sets' icons (BagSets): each bag window looked at as it
-- opens (a moment after: its buttons filled) and as the game fills it again. On(): the switch; Each(button, on):
-- shows or hides that button's mark; marks: the button -> its mark. Gives back the look at every bag window.
function ns.BagMarker(label, On, Each, marks)
    ns.bagMarkers = ns.bagMarkers or {}   -- (WatchX's own bag window puts them on its buttons: Bags.lua)
    ns.bagMarkers[#ns.bagMarkers + 1] = { On = On, Each = Each }
    local hooked = setmetatable({}, { __mode = "k" })
    local function Frame(frame)
        -- (in a fight the game hides your bags' items: the marks left as they are – looked at again after)
        if not (frame and frame.EnumerateValidItems and frame:IsShown()) or InCombatLockdown() then return end
        local on = On()
        if not on and next(marks) == nil then return end   -- (off, and none ever made: nothing to take away)
        for _, button in frame:EnumerateValidItems() do Each(button, on) end
    end
    local function Hook(frame)
        if hooked[frame] then return end
        hooked[frame] = true
        frame:HookScript("OnShow", function(self)
            C_Timer.After(0, function() ns.Safe(label, Frame, self) end)
        end)
        if frame.UpdateItems and hooksecurefunc then
            hooksecurefunc(frame, "UpdateItems", function(self) ns.Safe(label, Frame, self) end)
        end
    end
    return function()
        if not ContainerFrameUtil_EnumerateContainerFrames then return end
        for _, frame in ContainerFrameUtil_EnumerateContainerFrames() do
            Hook(frame)
            Frame(frame)
        end
        if not On() then for _, m in pairs(marks) do m:Hide() end end
    end
end
function ns.ScrollMarkOf(button) return marks[button] end   -- (tests)
ns.MarkScrolls = ns.BagMarker("scrolls", MarkOn, MarkButton, marks)
do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:RegisterEvent("BAG_UPDATE_DELAYED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function() ns.Safe("scrolls", ns.MarkScrolls) end)
end

-- /wx scroll: what the right-click sees (the spell, your scrolls, the last hover)
function ns.ScrollDebug()
    local P = ns.Print or print
    local spell = ns.ComprehendSpell()
    P(spell and ("Comprehend Scroll is |cff40ff40known|r (" .. spell .. ").") or "Comprehend Scroll is |cffff6060not in your spellbook|r.")
    P(On() and "Right-click scrolls is on." or "Right-click scrolls is |cffff6060off|r. Turn it on in Settings > WatchX.")
    local lock = ns.PickLockSpell()
    if lock or LockOn() == false then
        P("Pick Lock is " .. (lock and "|cff40ff40known|r" or "not one of your spells") .. ", and Right-click lockboxes is "
            .. (LockOn() and "on." or "|cffff6060off|r (Settings > WatchX)."))
    end
    local n = 0
    for bag = 0, 5 do
        local okN, slots = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, (okN and tonumber(Plain(slots)) or 0) do
            local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            local link = ok and type(info) == "table" and Plain(info.hyperlink)
            local name = type(link) == "string" and link:match("%[(.-)%]")
            if type(name) == "string" and name:lower():find("scroll", 1, true) then
                n = n + 1
                P(("  Bag %d slot %d, %s, %s."):format(bag, slot, name,
                    ns.IsUnreadScroll(bag, slot) and "|cff40ff40can be comprehended|r" or "|cff999999not a \"Scroll: …\"|r"))
            end
        end
    end
    if n == 0 then P("  No scrolls in your bags.") end
    P(("WatchX has seen %d item %s."):format(ns.comprehendSeen or 0, (ns.comprehendSeen or 0) == 1 and "tooltip" or "tooltips")
        .. (ns.comprehendWhy and (" For the last one, " .. ns.comprehendWhy .. ".") or " None of them was over a bag yet."))
    if C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("MageFamiliar") then
        P("|cffff8040Another addon also puts a button over scrolls.|r Both sit on the same one, so switch one of them off.")
    end
end
