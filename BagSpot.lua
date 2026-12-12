-- WatchX – The game's own bags where you put them: the first one open (the one bag, or the backpack with the others
-- hung on it by the game) hangs on a box of WatchX's, never seen – the bag itself dragged any time (its title, its edge
-- – not a slot), the box moved under it. Not in Unlock bars: the box as big as every bag open lay over the screen
-- there. The game places them as they open: that one's place set again then – nothing else, nothing every frame. Off,
-- or never moved: the game's own place. Another addon that places the bags itself: left to it (one that only nudges
-- them where the game has them leaves a bag WatchX has moved alone – both fine together).

local _, ns = ...
local K = ns.Kit
local LoadPoint, SavePoint = K.LoadPoint, K.SavePoint
local db = function() return ns.db end

local box
local function Other() return ns.GameWin and ns.GameWin.BagsLeftTo and ns.GameWin.BagsLeftTo() end
local function On() return db() and db().bagMove == true and not Other() end
-- the bags open now, the first one first
local function Bags()
    local m = ContainerFrameSettingsManager
    if m and m.GetBagsShown then
        local ok, list = pcall(m.GetBagsShown, m)
        if ok and type(list) == "table" and list[1] then return list end
    end
    local list = {}
    local c = ContainerFrameCombinedBags
    if c and c:IsShown() then list[1] = c return list end
    for i = 1, 13 do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then list[#list + 1] = f end
    end
    return list
end
-- a frame's edges against the screen (WatchX's units)
local function Edges(f)
    local l, r, t, b = f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
    if not (l and r and t and b) then return nil end
    local k = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    return l * k, r * k, t * k, b * k
end
-- the box hangs by its bottom right corner (where the first bag hangs): growing, it grows up and to the left
local function ByCorner(r, b)
    box:ClearAllPoints()
    box:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMLEFT", r, b)
end
local function Build()
    box = CreateFrame("Frame", "WatchXBags", UIParent)
    box:SetSize(360, 420)
    box:SetFrameStrata("HIGH")
    box:SetClampedToScreen(true)
    box:SetMovable(true)
    if db().bagPoint then
        LoadPoint(box, "bagPoint", db().bagPoint)
    else
        ByCorner(UIParent:GetWidth() - 100, 100)
    end
    box:EnableMouse(false)
    box:Hide()
end
-- the first bag on the box (saved, or being placed now)
local function Place(force)
    if not (On() and (force or db().bagPoint)) then return end
    if not box then Build() end
    local first = Bags()[1]
    if not first then return end
    if InCombatLockdown() and first.IsProtected and first:IsProtected() then return end
    local p, rel, rp, x, y = first:GetPoint(1)
    if p == "BOTTOMRIGHT" and rel == box and rp == "BOTTOMRIGHT" and x == 0 and y == 0 and first:GetNumPoints() == 1 then return end
    first:ClearAllPoints()
    first:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
end
ns.PlaceBags = Place
-- the box as big as the bags open, under them (never moved: where the game has them)
local function Fit(force)
    local list = Bags()
    if not list[1] then return end
    if not db().bagPoint and (select(2, list[1]:GetPoint(1))) ~= box then
        local _, r, _, b = Edges(list[1])
        if r then ByCorner(r, b) end
    end
    Place(force)
    local right, bottom = box:GetRight(), box:GetBottom()
    if not (right and bottom) then return end
    local left, top = right, bottom
    for _, f in ipairs(list) do
        local l, _, t = Edges(f)
        if l then left, top = math.min(left, l), math.max(top, t) end
    end
    box:SetSize(math.max(60, right - left), math.max(60, top - bottom))
end
-- the bag itself held (no Unlock): the box under it moves, the bags with it – a click alone moves nothing
local held
local function Hold(_, button)
    if button ~= "LeftButton" or held or not On() or not Bags()[1] then return end
    if CursorHasItem and CursorHasItem() then return end   -- (an item carried: put down, not a move)
    if not box then Build() end
    Fit(true)
    local r, b = box:GetRight(), box:GetBottom()
    if not (r and b) then return end
    held = { r, b }
    box:SetAlpha(0)
    box:Show()
    box:StartMoving()
end
local function Let()
    if not held then return end
    local from = held
    held = nil
    box:StopMovingOrSizing()
    local r, b = box:GetRight(), box:GetBottom()
    box:Hide()
    box:SetAlpha(1)
    if not (r and b) or (math.abs(r - from[1]) < 2 and math.abs(b - from[2]) < 2) then   -- (a click, not a move)
        ByCorner(from[1], from[2])
        if not db().bagPoint and type(UpdateContainerFrameAnchors) == "function" then pcall(UpdateContainerFrameAnchors) end
        return
    end
    ByCorner(r, b)
    SavePoint(box, "bagPoint")
    if not db().bagTipSeen then
        db().bagTipSeen = true
        ns.Print("Bags moved, and they open there from now on. To put them back where the game has them, untick Bags where you put them in Settings > WatchX.")
    end
end
ns.BagsHold, ns.BagsLet = Hold, Let   -- (tests)
for _, n in ipairs({ "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2", "ContainerFrame3", "ContainerFrame4",
    "ContainerFrame5", "ContainerFrame6", "ContainerFrame7", "ContainerFrame8", "ContainerFrame9", "ContainerFrame10",
    "ContainerFrame11", "ContainerFrame12", "ContainerFrame13" }) do
    local f = _G[n]
    if type(f) == "table" and f.HookScript then
        pcall(f.HookScript, f, "OnMouseDown", Hold)
        pcall(f.HookScript, f, "OnMouseUp", function(_, button) if button == "LeftButton" then Let() end end)
        pcall(f.HookScript, f, "OnHide", Let)   -- (shut while held)
    end
end
-- on / off (the settings, the setup guide): off – the game's own place again
function ns.BagsSet(v)
    db().bagMove = v and true or false
    if v then
        ns.Safe("bags", Place)
    else
        if held then Let() end
        if box then box:Hide() end
        if type(UpdateContainerFrameAnchors) == "function" then pcall(UpdateContainerFrameAnchors) end
    end
end
-- /wx bags: on, the bags open – drag one by its title
function ns.BagsSlash()
    if InCombatLockdown() then ns.Print("Bags can't be moved in a fight. Try again after it.") return end
    if Other() then ns.Print("Another addon already places your bags, so WatchX leaves them to it.") return end
    if not On() then ns.BagsSet(true) end
    if not Bags()[1] and OpenAllBags then pcall(OpenAllBags) end
    ns.Print("Drag a bag by its title (or its edge) to where you want your bags. They open there from then on. To stop it, untick Bags where you put them in Settings > WatchX.")
end
if hooksecurefunc and type(UpdateContainerFrameAnchors) == "function" then
    hooksecurefunc("UpdateContainerFrameAnchors", function() if On() then ns.Safe("bags", Place) end end)
end
