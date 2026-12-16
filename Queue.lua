-- WatchX – Invite timer: your battleground's queue has popped, and a small bar right under the game's invite says
-- how long you have left to enter (it counts down, with a line that runs out under it: white, gold at 30 seconds,
-- red at 10). The game says the seconds (GetBattlefieldPortExpiration, whole ones): ours runs down smoothly between
-- them. Two invites at once: the one that runs out first. Under the invite while it shows (the game's StaticPopup,
-- or its newer ready dialog); hidden with its Hide button, the bar stays at a place of its own (Unlock bars moves it).
-- A light ticker only while an invite is open.

local _, ns = ...
local K = ns.Kit
local db = function() return ns.db end
local Q = {}
ns.Queue = Q
Q.WHICH = "CONFIRM_BATTLEFIELD_ENTRY"   -- (the game's popup for a battleground's invite)
Q.TEST = { name = "Arathi Basin", left = 40, total = 90 }

local fr, label, ticker
Q.ends, Q.total = {}, {}
function Q.On() return db() and db().bgInvite ~= false end
function Q.Alpha() if fr and ns.PanelAlpha then ns.PanelAlpha(fr, ns.BGAlpha and ns.BGAlpha() or 1) end end   -- (the battleground bars' background)
local function Num(v) return tonumber(ns.Plain and ns.Plain(v) or v) end
local function Clock(sec)
    sec = math.max(0, math.ceil(sec - 0.05))
    return ("%d:%02d"):format(math.floor(sec / 60), sec % 60)
end

-- the invite that runs out first: { i, name, left, total } (nil: none known), and whether one is open at all
function Q.Invite(now)
    if not (GetBattlefieldStatus and GetBattlefieldPortExpiration) then return nil end
    local n = tonumber(GetMaxBattlefieldID and GetMaxBattlefieldID()) or MAX_BATTLEFIELD_QUEUES or 3
    local best, open
    for i = 1, n do
        local ok, status, name = pcall(GetBattlefieldStatus, i)
        if ok and (ns.Plain and ns.Plain(status) or status) == "confirm" then
            open = true
            local ok2, t = pcall(GetBattlefieldPortExpiration, i)
            t = ok2 and Num(t)
            if t and t > 600 then t = t / 1000 end   -- (a client that says it in milliseconds)
            if t and t > 0 then
                local shown = Q.ends[i] and (Q.ends[i] - now)
                if not shown or shown < 0 or math.abs(shown - t) > 1.05 then Q.ends[i] = now + t end
                Q.total[i] = math.max(Q.total[i] or 0, t)
                local left = math.max(0, Q.ends[i] - now)
                if not best or left < best.left then
                    best = { i = i, name = ns.Plain and ns.Plain(name) or name, left = left, total = Q.total[i] }
                end
            end
        else
            Q.ends[i], Q.total[i] = nil, nil
        end
    end
    return best, open
end

-- the game's invite on the screen, for that battleground if it says (nil: hidden)
function Q.Popup(i)
    local d = PVPReadyDialog
    if d and d.IsShown and d:IsShown() then return d end
    local any
    for n = 1, (STATICPOPUP_NUMDIALOGS or 4) do
        local p = _G["StaticPopup" .. n]
        if p and p:IsShown() and p.which == Q.WHICH then
            if p.data == i then return p end
            any = any or p
        end
    end
    return any
end

local function Title() return "|cffffd100Invite timer|r · drag to move · wheel: size (" .. K.Pct(fr:GetScale()) .. ")" end
local function Text(obj, justify)
    local fs = fr:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(ns.FontObj and ns.FontObj(obj) or obj)
    fs.wxFont = true
    fs:SetWordWrap(false)
    fs:SetJustifyH(justify or "LEFT")
    return fs
end
local function Build()
    fr = CreateFrame("Frame", "WatchXBGInvite", UIParent)
    fr:SetSize(220, 26)
    fr:SetFrameStrata("DIALOG")
    fr:SetClampedToScreen(true)
    fr:SetMovable(true)
    fr:SetScale(K.ClampScale(db().bgInviteScale))
    K.LoadPoint(fr, "bgInvitePoint", { "TOP", "TOP", 0, -250 })
    fr.wxName = "Invite timer"
    K.Flat(fr)
    Q.Alpha()
    fr.icon = fr:CreateTexture(nil, "ARTWORK")
    fr.icon:SetSize(16, 16)
    fr.icon:SetPoint("LEFT", fr, "LEFT", 5, 1)
    fr.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    fr.right = Text("GameFontHighlightSmall", "RIGHT")
    fr.right:SetPoint("RIGHT", fr, "RIGHT", -7, 1)
    fr.text = Text("GameFontHighlight")
    fr.text:SetPoint("LEFT", fr.icon, "RIGHT", 6, 0)
    fr.text:SetPoint("RIGHT", fr.right, "LEFT", -10, 0)
    -- the time left as a line that runs out, under the text
    fr.line = fr:CreateTexture(nil, "ARTWORK")
    fr.line:SetHeight(2)
    fr.line:SetPoint("BOTTOMLEFT", fr, "BOTTOMLEFT", 5, 3)
    fr.line:SetColorTexture(1, 1, 1, 0.85)
    fr:RegisterForDrag("LeftButton")
    if ns.MoveHover then ns.MoveHover(fr) end
    fr:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    fr:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end   -- (lined up with the others, or the grid)
        K.SavePoint(self, "bgInvitePoint")
    end)
    fr:SetScript("OnMouseWheel", function(self, delta)
        if not ns.IsMoving() then return end
        K.Rescale(self, "bgInviteScale", delta)
        K.SavePoint(self, "bgInvitePoint")
        if label then label:Set(self, Title()) end
    end)
    fr:EnableMouse(false)   -- (never in the way of the invite's buttons)
    fr:Hide()
end

-- where it sits: right under the invite while that shows, else its own place
local function Place(popup)
    if fr.wxOn == popup then return end
    fr.wxOn = popup
    fr:ClearAllPoints()
    if popup then fr:SetPoint("TOP", popup, "BOTTOM", 0, -4)
    else K.LoadPoint(fr, "bgInvitePoint", { "TOP", "TOP", 0, -250 }) end
end

-- inv: { name, left, total }; popup: the game's invite to sit under (nil: its own place)
local function Paint(inv, popup)
    if not fr then Build() end
    Place(popup)
    local left = inv.left
    local r, g, b = 1, 1, 1
    if left <= 10 then r, g, b = 1, 0.3, 0.25 elseif left <= 30 then r, g, b = 1, 0.82, 0 end   -- (gold, then red: hurry)
    local hex = ("|cff%02x%02x%02x"):format(math.floor(r * 255), math.floor(g * 255), math.floor(b * 255))
    fr.text:SetText(hex .. "Enter in " .. Clock(left) .. "|r")
    fr.right:SetText("|cff999999" .. tostring(inv.name or "Battleground") .. "|r")
    local fac = ns.BG and ns.BG.Mine and ns.BG.Mine() or "Alliance"
    fr.icon:SetTexture(ns.BG and ns.BG.BANNER and ns.BG.BANNER[fac] or "Interface\\Icons\\INV_BannerPVP_02")
    -- as wide as its line, 220 at the least
    local tw = tonumber(fr.text:GetStringWidth()) or 0
    local rw = tonumber(fr.right:GetStringWidth()) or 0
    local w = math.max(220, math.ceil(5 + 16 + 6 + math.max(tw, 90) + 10 + rw + 7))
    if fr.wxW ~= w then fr.wxW = w; fr:SetWidth(w) end
    local full = w - 10
    local part = (inv.total and inv.total > 0) and math.max(0, math.min(1, left / inv.total)) or 1
    fr.line:SetWidth(math.max(1, full * part))
    fr.line:SetVertexColor(r, g, b)
    fr.line:SetShown(part > 0)
    fr.wxLeft, fr.wxName2 = math.ceil(left - 0.05), inv.name
    if not fr:IsShown() then fr:Show() end
end
local function Hide()
    if fr and fr:IsShown() and not fr.moving then fr:Hide() end
end

-- five times a second while an invite is open (and for a test): the time left
function Q.Tick()
    if fr and fr.moving then return end
    local now = GetTime()
    if Q.testEnd then
        local left = Q.testEnd - now
        if left > 0 then
            Paint({ name = Q.TEST.name, left = left + Q.TEST.left - 30, total = Q.TEST.total }, nil)
            return
        end
        Q.testEnd = nil
        Hide()
        Q.Check()
        return
    end
    local inv, open
    if Q.On() then inv, open = Q.Invite(now) end
    if not inv then   -- (one open, its time not told now: hidden till it is)
        Hide()
        if not open then Q.Check() end
        return
    end
    Paint(inv, Q.Popup(inv.i))
end
local function Start()
    if ticker then return end
    ticker = C_Timer.NewTicker(0.2, function() ns.Safe("invite timer", Q.Tick) end)
end
local function Stop()
    if ticker then ticker:Cancel(); ticker = nil end
end
-- an invite open: the ticker on; otherwise off and the bar gone
function Q.Check()
    if Q.testEnd or (fr and fr.moving) then Start() return end
    if Q.On() and select(2, Q.Invite(GetTime())) then
        Start()
        Q.Tick()
    else
        Stop()
        Hide()
    end
end
Q.Ticking = function() return ticker ~= nil end

-- /wx queue (and /wx bg): an invite that runs down for 30 seconds, to see it
function ns.QueueTest()
    if not fr then Build() end
    if ns.IsMoving() then return end
    Q.testEnd = GetTime() + 30
    Q.Check()
    Q.Tick()
end

function ns.QueueMove(on)
    if on then
        if not Q.On() then return end
        if not fr then Build() end
        Q.testEnd = nil
        fr.moving = true
        Paint({ name = Q.TEST.name, left = 75, total = Q.TEST.total }, nil)
        fr:EnableMouse(true)
        fr:EnableMouseWheel(true)
        label = label or K.MakeLabel("WatchXBGInviteLabel")
        label:Set(fr, Title())
    elseif fr then
        if fr.dragging then fr.dragging = nil; fr:StopMovingOrSizing() end
        fr.moving = nil
        fr:EnableMouse(false)
        fr:EnableMouseWheel(false)
        if label then label:Hide() end
        fr:Hide()
        Q.Check()
    end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "UPDATE_BATTLEFIELD_STATUS" }) do
    pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function()
    if not db() then return end
    ns.Safe("invite timer", Q.Check)
end)
