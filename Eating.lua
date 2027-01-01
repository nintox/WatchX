-- WatchX – Eating & drinking timer
-- While you eat or drink: the buff's icon and the seconds left in the middle of the screen, and how much more health
-- or mana you'll get – and whether you'll be full. The rate comes from the buff's text ("... mana per second"), or is
-- measured while you sit. Moves with the other bars (Unlock).

local _, ns = ...
local K = ns.Kit
local Backdrop, EDGE, LoadPoint, MakeLabel, SavePoint = K.Backdrop, K.EDGE, K.LoadPoint, K.MakeLabel, K.SavePoint
local db = function() return ns.db end

local f, ft, Draw
local KINDS = { Food = "hp", Drink = "mp", ["Food & Drink"] = "both", Refreshment = "both" }
local seen = {}   -- kind -> { start value, start time } while it's up

local function N(v) if issecretvalue and v ~= nil and issecretvalue(v) then return nil end return tonumber(v) end
local function Short(n)
    n = math.floor(n + 0.5)
    if n >= 10000 then return ("%.1fk"):format(n / 1000) end
    return tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
end
-- "Restores 151 mana per second." / "Restoring 4410 mana over 30 sec." / "... 45 health every 3 sec."
local function RateFromText(i, what)
    if not (C_TooltipInfo and C_TooltipInfo.GetUnitAura) then return nil end
    local ok, data = pcall(C_TooltipInfo.GetUnitAura, "player", i, "HELPFUL")
    if not ok or type(data) ~= "table" then return nil end
    for _, line in ipairs(data.lines or {}) do
        local t = line.leftText
        if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then
            t = t:lower():gsub(",", "")
            -- returns: per second, one tick's amount, seconds between ticks
            local n = tonumber(t:match("(%d+) " .. what .. " per second"))
            if n then return n, n, 1 end
            local m, sec = t:match("(%d+) " .. what .. " every (%d+%.?%d*) sec")
            if m then
                sec = math.max(1, tonumber(sec))
                return tonumber(m) / sec, tonumber(m), sec
            end
            local tot, over = t:match("(%d+) " .. what .. " over (%d+%.?%d*) sec")
            if tot then
                local ps = tonumber(tot) / math.max(1, tonumber(over))
                return ps, ps, 1
            end
        end
    end
end

-- The sleeping bag: one Well-Rested stack a minute, up to 3. You lie down by clicking the bag on the ground (no
-- cast to see), so the count starts at a "sleep" buff, a new stack, or using the bag item (ns.bagStart).
local bag = {}
-- The bag was put down within the last 10 minutes (its 1-hour cooldown just started): "Resting" is the bag then,
-- not an inn.
local function BagUsedLately()
    local f = C_Container and C_Container.GetItemCooldown
    if not f then return true end
    local ok, start, dur = pcall(f, 211527)
    start, dur = ok and N(start), ok and N(dur)
    return start and dur and start > 0 and dur > 60 and GetTime() - start < 600 or false
end
local function BagState(lying, wr, wrAge)
    local now = GetTime()
    lying = lying and BagUsedLately()
    -- a stack less than 70 s ago means you're on the bag: the next one is a minute after it
    if wr and wr > 0 and wr < 3 and wrAge and wrAge < 70 then
        if not ns.bagStart then ns.bagStart = now - wrAge end
        bag.start, bag.at, bag.stacks = ns.bagStart, now - wrAge, wr
    end
    local stacks = wr or 0   -- Well-Rested's stacks, found by name in Find (its spell ID differs between clients)
    if bag.stacks == nil then bag.stacks = stacks end                       -- first look: just the baseline
    if lying and not ns.bagStart then ns.bagStart = now end
    if ns.bagStart and bag.start ~= ns.bagStart then bag.start, bag.at = ns.bagStart, ns.bagStart end
    if stacks > bag.stacks and not (wrAge and wrAge >= 70) then              -- a new stack: you're lying on it
        if not ns.bagStart then ns.bagStart = now; bag.start = now end
        bag.at = now
    end
    bag.stacks = stacks
    -- full: the tile blinks "get up!" while you still lie on the bag (Resting, bag put down lately)
    -- full: blink "get up!" for 2 minutes after the 3rd stack (its time since then comes from Well-Rested's clock),
    -- longer while WatchX can tell you still lie there
    if stacks >= 3 then
        ns.bagStart = nil
        -- you moved: you're up (nobody walks lying on a bag) – the tile goes for this round, even in town, where
        -- Forever's "Resting" looks just like the bag's, and even if Well-Rested's clock still renews
        if not bag.up and GetUnitSpeed and (N(GetUnitSpeed("player")) or 0) > 0 then bag.up = true end
        if bag.up then return nil end
        local fresh = wrAge and wrAge < 120
        if fresh or lying then return { kind = "bag", stacks = 3, done = true } end
        return nil
    end
    bag.up = nil   -- under 3/3 again: a new round
    bag.doneAt = nil
    if not ns.bagStart then return nil end
    local nextAt = (bag.at or now) + 60
    if now > nextAt + 15 and not lying then ns.bagStart = nil return nil end -- no new stack: you got up
    return { kind = "bag", stacks = stacks, left = math.max(0, nextAt - now), full = math.max(0, nextAt - now) + (2 - stacks) * 60 }
end

-- One look at your buffs: when they change (UNIT_AURA, gathered), not on every tick. The ticks work out the
-- times from it (the end times don't change between two looks).
local scan
local function Scan()
    local s = { list = {} }
    scan = s
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return s end
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or type(a) ~= "table" then break end
        local name = a.name
        if issecretvalue and issecretvalue(name) then name = nil end
        local kind = name and KINDS[name]
        local lower = name and name:lower() or ""
        -- the fire's own buff (with a clock, by the fire); "Campfire Nearby" reaches far and lingers: only a hint
        if not kind and lower:find("campfire", 1, true) then
            if lower:find("nearby", 1, true) then s.nearFire = true else kind = "fire" end
        end
        -- lying on the bag: Forever gives "Resting" (no end); a "sleep" buff counts too
        if not kind and (lower == "resting" or N(a.spellId) == 1331671
                or (lower:find("sleep", 1, true) and not lower:find("well", 1, true))) then s.lying = true end
        if lower == "well-rested" or lower == "well rested" or N(a.spellId) == 429959 then
            s.wr = math.max(s.wr or 0, N(a.applications) or 1)
            -- each new stack gives it its full time again: its end time says how long since the last stack
            local ex, dur = N(a.expirationTime), N(a.duration)
            if ex and ex > 0 and dur and dur > 0 then s.wrEx, s.wrDur = ex, dur end
        end
        if kind then
            s.list[#s.list + 1] = { kind = kind, index = i, icon = a.icon, ex = N(a.expirationTime), dur = N(a.duration),
                sid = N(a.spellId), name = name }
        end
        -- a Well Fed (any food's, or an XP food's learned buff): when it came
        local xb = db().xpBuffs
        if lower:find("well fed", 1, true) or (type(xb) == "table" and N(a.spellId) and xb[N(a.spellId)]) then
            local ex, dur = N(a.expirationTime), N(a.duration)
            if ex and ex > 0 and dur and dur > 0 then s.fedAt = math.max(s.fedAt or 0, ex - dur) end
        end
    end
    -- it came while you ate: that food gives a buff, after that many seconds – kept with the food you ate (by the
    -- item, below: the "Food" buff itself is the same for many foods, plain ones too)
    if s.fedAt then
        for _, e in ipairs(s.list) do
            if (e.kind == "hp" or e.kind == "both") and e.sid and e.ex and e.dur and e.dur > 0 then
                local wait = s.fedAt - (e.ex - e.dur)
                if wait > 1 and wait <= e.dur + 1 then e.fedWait = math.floor(wait + 0.5) end
            end
        end
    end
    return s
end

-- What you're eating or drinking: the item in your bags whose Use: is this buff's spell – its name, icon, and
-- whether it makes you Well Fed (its text says "well fed", or XP from kills). Looked up once per buff; not found
-- (you ate the last one) is tried again in 20 s. The buff's own text is asked too, for "well fed".
-- What you just ate or drank: the item that went one down in your bags (however it was used – an action button,
-- a macro, a bag click), and the item you used (bag click, action button, /use). The last few, newest first.
do
    local recent = {}
    ns.recentUsed = recent
    local function Rec(id)
        id = N(id)
        if not id then return end
        table.insert(recent, 1, { id = id, at = GetTime() })
        while #recent > 6 do table.remove(recent) end
    end
    ns.NoteUsedItem = Rec   -- (tests)
    if hooksecurefunc then
        if C_Container and C_Container.UseContainerItem then
            hooksecurefunc(C_Container, "UseContainerItem", function(bag, slot) Rec(ns.SlotItem and ns.SlotItem(bag, slot)) end)
        end
        if UseAction and GetActionInfo then
            hooksecurefunc("UseAction", function(slot)
                local ok, t, id = pcall(GetActionInfo, slot)
                if ok and t == "item" then Rec(id) end
            end)
        end
        if UseItemByName then
            hooksecurefunc("UseItemByName", function(name)
                local get = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
                local ok, id = pcall(get or function() end, name)
                if ok then Rec(id) end
            end)
        end
    end
    local counts, spare   -- (spare: the count before the last, used again for the next – no new table at every bag change)
    local function Count()
        local t = spare or {}
        spare = nil
        for k in pairs(t) do t[k] = nil end
        local C = C_Container
        if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return t end
        for bag = 0, 4 do
            local okN, n = pcall(C.GetContainerNumSlots, bag)
            for slot = 1, (okN and N(n) or 0) do
                local ok, info = pcall(C.GetContainerItemInfo, bag, slot)
                local id = ok and type(info) == "table" and N(info.itemID)
                if id then t[id] = (t[id] or 0) + (N(info.stackCount) or 1) end
            end
        end
        return t
    end
    function ns.BagCountsChanged()
        -- (in a fight the bags are hidden – each slot reads empty: nothing learnt then, counted fresh as it ends;
        -- with both food timers off nothing reads what was used)
        local d = db()
        if InCombatLockdown() or (d and d.eatTimer == false and d.eatFedTimer == false) then spare = counts or spare; counts = nil return end
        local new = Count()
        if counts then
            for id, c in pairs(counts) do if (new[id] or 0) < c then Rec(id) end end
        end
        spare = counts or spare
        counts = new
    end
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "BAG_UPDATE_DELAYED")
    pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
    pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
    -- your bags changing (looting, a vendor, the mail: many in a row): one count 0.3 s after the first, for all of
    -- them – what was used is matched to its buff within 6 s, so that much later is the same answer. A fight's end
    -- and a loading screen: at once (they start the count afresh).
    local due
    local function Later() due = nil; ns.Safe("eating", ns.BagCountsChanged) end
    ev:SetScript("OnEvent", function(_, event)
        if event == "BAG_UPDATE_DELAYED" and C_Timer and C_Timer.After then
            if not due then due = true; C_Timer.After(0.3, Later) end
            return
        end
        if event == "PLAYER_ENTERING_WORLD" then spare = counts or spare; counts = nil end   -- (bags loading: counted fresh)
        ns.Safe("eating", ns.BagCountsChanged)
    end)
end
local foodInfo = {}
local function FoodInfo(a)
    local sid = a and a.src and a.src.sid
    if not sid then return nil end
    local src = a.src
    local started = (src.ex and src.dur and src.dur > 0) and math.floor(src.ex - src.dur + 0.5) or 0
    local key = sid .. "@" .. started   -- (one meal: the same "Drink" can be another water next time)
    local c = foodInfo[key]
    if c and ((c.id and c.read) or GetTime() < c.retry) then return c end
    c = { retry = GetTime() + 20, tries = (c and c.tries or 0) + 1 }
    if not foodInfo[key] then
        local n = 0
        for _ in pairs(foodInfo) do n = n + 1 end
        if n > 40 then wipe(foodInfo) end
    end
    foodInfo[key] = c
    local C, I = C_Container, C_Item
    local want = type(src.name) == "string" and src.name:lower() or nil
    -- several items can share one spell (many waters cast the same "Drink"): the item you used just as it
    -- started wins, if it's one of them (or none is left: you ate the last one); else the first with that spell
    local bySid, byName = {}, {}
    if C and C.GetContainerNumSlots and I and I.GetItemSpell then
        for bag = 0, 4 do
            local okN, n = pcall(C.GetContainerNumSlots, bag)
            for slot = 1, (okN and N(n) or 0) do
                local id = ns.SlotItem and ns.SlotItem(bag, slot)
                if id and not bySid[id] and not byName[id] then
                    local okS, sname, spell = pcall(I.GetItemSpell, id)
                    if okS and N(spell) == sid then bySid[id] = true; bySid[#bySid + 1] = id
                    elseif okS and want and type(N(sname)) == "string" and N(sname):lower() == want then byName[id] = true end
                end
            end
        end
    end
    -- the item that went down (or was used) as it started, if it casts this buff: that's the one
    local at = started > 0 and started or GetTime()
    for _, r in ipairs(ns.recentUsed or {}) do
        if not c.id and math.abs(at - r.at) < 6 then
            local okS, sname, spell = pcall(I and I.GetItemSpell or function() end, r.id)
            sname, spell = okS and N(sname), okS and N(spell)
            if spell == sid or bySid[r.id] or byName[r.id]
                    or (want and type(sname) == "string" and sname:lower() == want) then c.id = r.id end
        end
    end
    -- none of them casts this buff (a Well Fed food casts a spell of its own, and the "Food" buff comes from it):
    -- the newest food & drink item that went down (or was used) as it started
    if not c.id then
        local get = (I and I.GetItemInfoInstant) or GetItemInfoInstant
        for _, r in ipairs(ns.recentUsed or {}) do
            if not c.id and get and math.abs(at - r.at) < 6 then
                local okI, _, _, _, _, _, classID, subID = pcall(get, r.id)
                if okI and N(classID) == 0 and N(subID) == 5 then c.id = r.id end
            end
        end
    end
    local sure = c.id ~= nil
    if not c.id then c.id = bySid[1] end
    c.sure = sure or (#bySid == 1 and not next(byName))   -- (the one item that casts it: that one)
    -- not sure yet (the bags tell a moment after it starts): looked at again shortly
    if not sure and GetTime() - at < 4 then c.unsure = true end
    local text = c.id and ns.ItemTooltipText and ns.ItemTooltipText(c.id)
    -- found, and its text read (or tried 5 times): kept; not loaded yet: again in 2 s
    if c.id then c.read = text ~= nil or c.tries >= 5; if not c.read then c.retry = GetTime() + 2 end end
    if c.unsure then c.read = false; c.retry = GetTime() + 0.5; c.tries = 0 end
    if c.id then
        c.name = ns.ItemName and ns.ItemName(c.id, nil)
        c.icon = ns.ItemIcon and ns.ItemIcon(c.id)
    end
    if not text and C_TooltipInfo and C_TooltipInfo.GetUnitAura and a.index then   -- the buff's own words
        local ok, data = pcall(C_TooltipInfo.GetUnitAura, "player", a.index, "HELPFUL")
        if ok and type(data) == "table" and not (issecretvalue and issecretvalue(data)) then
            local parts = {}
            for _, l in ipairs(type(data.lines) == "table" and data.lines or {}) do
                local t = type(l) == "table" and l.leftText
                if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then parts[#parts + 1] = t end
            end
            text = table.concat(parts, " ")
        end
    end
    text = type(text) == "string" and text:lower() or ""
    c.buff = text:find("well fed", 1, true) ~= nil or text:find("experience gained from kills", 1, true) ~= nil
        or text:find("experience from kills", 1, true) ~= nil
    return c
end

-- a food that makes you Well Fed though its text doesn't say (an XP food on Forever): learned as it does – by the
-- item you ate, only when it's sure which one – and its wait. (Learned by the "Food" buff before: that buff is
-- many foods' – plain ones were taken for buff food. Those are forgotten.)
local function LearnedWait(a, fi)
    local d = db()
    if not (fi and fi.id) then return nil end
    if fi.sure and a.src and a.src.fedWait then
        d.fedItems = d.fedItems or {}
        d.fedItems[fi.id] = a.src.fedWait
    end
    return d.fedItems and d.fedItems[fi.id]
end

local function Find()
    local s = scan or Scan()
    local now = GetTime()
    local out = {}
    for _, a in ipairs(s.list) do
        local left = (a.ex and a.ex > 0) and math.max(0, a.ex - now) or nil   -- nil = no end
        out[#out + 1] = { kind = a.kind, index = a.index, icon = a.icon, left = left, dur = a.dur, src = a }
    end
    -- one Campfire tile, however many campfire buffs: the one with a clock (it renews each minute by the fire)
    local fire, keep = nil, {}
    for _, a in ipairs(out) do
        if a.kind == "fire" then
            if not fire or (a.left and not fire.left) then fire = a end
        else
            keep[#keep + 1] = a
        end
    end
    if fire then keep[#keep + 1] = fire end
    out = keep
    local wrAge = (s.wrEx and s.wrDur) and math.max(0, s.wrDur - (s.wrEx - now)) or nil
    local b = BagState(s.lying, s.wr, wrAge)
    if b then out[#out + 1] = b end
    -- a fire you lit here, when there's no Campfire buff to show
    local hasFire = false
    for _, a in ipairs(out) do if a.kind == "fire" then hasFire = true end end
    if not hasFire and s.nearFire and ns.CampFireLit then
        local ago = ns.CampFireLit()
        if ago then out[#out + 1] = { kind = "fire", lit = ago } end
    end
    return out
end

-- One icon per buff, like the classic drinking aura: the % above it, the seconds left big on it, and under it
-- whether you'll be full (or where you'll end).
local ICON = 46
local function Big(fs, size)
    local font = fs:GetFont()
    if font then fs:SetFont(font, size, "OUTLINE") end
    fs:SetShadowOffset(0, 0)
end
local WATER, FOOD = "Interface\\Icons\\INV_Drink_18", "Interface\\Icons\\INV_Misc_Fork&Knife"   -- high-level water and food
local function Tile(parent)
    local t = CreateFrame("Frame", nil, parent)
    t:SetSize(ICON, ICON)
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetAllPoints()
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    -- how full you are, as a colour rising in the icon (blue mana, green health)
    t.fill = t:CreateTexture(nil, "ARTWORK", nil, 2)
    t.fill:SetPoint("BOTTOMLEFT", t, "BOTTOMLEFT", 0, 0)
    t.fill:SetPoint("BOTTOMRIGHT", t, "BOTTOMRIGHT", 0, 0)
    t.fill:SetTexture("Interface\\Buttons\\WHITE8X8")
    t.fill:SetHeight(1)
    t.fillTop = t:CreateTexture(nil, "ARTWORK", nil, 3)   -- a bright line on the surface
    t.fillTop:SetPoint("BOTTOMLEFT", t.fill, "TOPLEFT", 0, -1)
    t.fillTop:SetPoint("BOTTOMRIGHT", t.fill, "TOPRIGHT", 0, -1)
    t.fillTop:SetHeight(1)
    t.fillTop:SetTexture("Interface\\Buttons\\WHITE8X8")
    -- WoW Forever's gold edge, a little outside the icon
    t.frame = CreateFrame("Frame", nil, t)
    t.frame:SetPoint("TOPLEFT", -4, 4); t.frame:SetPoint("BOTTOMRIGHT", 4, -4)
    t.frame:SetFrameLevel(t:GetFrameLevel() + 1)
    if Backdrop(t.frame, { edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
            bgFile = nil }) then
        t.frame:SetBackdropBorderColor(EDGE[1], EDGE[2], EDGE[3], 1)
    end
    t.time = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    t.time:SetPoint("CENTER", t, "CENTER", 0, 0)
    Big(t.time, 17)
    t.pct = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t.pct:SetPoint("BOTTOM", t, "TOP", 0, 6)
    Big(t.pct, 14)
    t.food = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")   -- what it is, and Well Fed in 7s
    t.food:SetPoint("TOP", t, "BOTTOM", 0, -6)
    t.food:SetWidth(ICON + 44)
    t.food:SetWordWrap(false)   -- a long name ends in "…" (explicit lines still break)
    Big(t.food, 10)
    t.info = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    t.info:SetPoint("TOP", t.food, "BOTTOM", 0, -2)
    Big(t.info, 10)
    -- a tick: "+151" rises from above the icon and fades, each time the food or drink gives (the game's own
    -- animation – no Lua per frame)
    t.tick = t.frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t.tick:SetPoint("BOTTOM", t, "TOP", 0, 6)
    Big(t.tick, 13)
    t.tick:SetAlpha(0)
    if t.tick.CreateAnimationGroup then
        -- from its spot it fades in and rises, then fades out up there – and stays gone (it doesn't drop back
        -- to its spot when the animation ends: that looked like "down again, then up")
        local ag = t.tick:CreateAnimationGroup()
        local show = ag:CreateAnimation("Alpha")
        show:SetFromAlpha(0); show:SetToAlpha(1); show:SetDuration(0.15)
        local up = ag:CreateAnimation("Translation")
        if up.SetOffset then up:SetOffset(0, 18) end
        up:SetDuration(0.9)
        if up.SetSmoothing then up:SetSmoothing("OUT") end
        local fade = ag:CreateAnimation("Alpha")
        fade:SetFromAlpha(1); fade:SetToAlpha(0)
        fade:SetStartDelay(0.5); fade:SetDuration(0.4)
        if ag.SetToFinalAlpha then ag:SetToFinalAlpha(true) end
        ag:SetScript("OnFinished", function() t.tick:SetAlpha(0) end)
        ag:SetScript("OnStop", function() t.tick:SetAlpha(0) end)
        t.tickAnim = ag
    end
    -- the fill when your health/mana can only be read by the game itself (hidden values): a status bar takes them
    t.bar = CreateFrame("StatusBar", nil, t)
    t.bar:SetAllPoints(t)
    t.bar:SetFrameLevel(t:GetFrameLevel())
    if t.bar.SetOrientation then t.bar:SetOrientation("VERTICAL") end
    t.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    t.bar:Hide()
    return t
end

local function Build()
    f = CreateFrame("Frame", "WatchXEating", UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetSize(ICON * 4 + 110, ICON + 40)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(false)
    f:RegisterForDrag("LeftButton")
    LoadPoint(f, "eatPoint", { "CENTER", "CENTER", 0, -170 })
    f.rows = { Tile(f), Tile(f), Tile(f), Tile(f) }
    ns.MoveHover(f)
    f:SetScript("OnDragStart", function(self) if ns.IsMoving() then self.dragging = true; self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        if not self.dragging then return end
        self.dragging = nil
        self:StopMovingOrSizing()
        if ns.Snap then ns.Snap(self) end
        SavePoint(self, "eatPoint")
    end)
    -- a timer while it shows – tenths (eating, blinking) or a quarter second (camp) – nothing every frame
    local work = ns.Timed(function() ns.Safe("eating timer", Draw) end, "eating timer")
    f.Pace = function(self)
        if self.tick and self.tickEvery == (self.every or 0.1) then return end
        if self.tick then self.tick:Cancel() end
        self.tickEvery = self.every or 0.1
        self.tick = C_Timer.NewTicker(self.tickEvery, work)
    end
    f:SetScript("OnShow", f.Pace)
    f:SetScript("OnHide", function(self) if self.tick then self.tick:Cancel(); self.tick = nil end end)
    f:Hide()
end

-- Damage over time on you (debuffs with a clock): how many. Counted once per look at the auras.
local function Dots()
    if scan and scan.dots then return scan.dots end
    local n = 0
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HARMFUL")
            if not ok or type(a) ~= "table" then break end
            local ex = N(a.expirationTime)
            if ex and ex > 0 then n = n + 1 end
        end
    end
    if scan then scan.dots = n end
    return n
end
-- The real change per second over the last few seconds (food minus whatever is hurting you).
local function NetRate(s, cur)
    local now = GetTime()
    s.samples = s.samples or {}
    local list = s.samples
    list[#list + 1] = { now, cur }
    while #list > 2 and now - list[1][1] > 4 do table.remove(list, 1) end
    local first = list[1]
    if now - first[1] < 1.5 then return nil end
    return (cur - first[2]) / (now - first[1])
end

-- Where you'll end, when your numbers are hidden from addons: the game itself runs your % through a curve
-- "now + gain, at most 100" (addons may not add to a hidden number). One curve per gain, made once.
local endCurves = {}
local function EndCurve(gain)
    gain = math.floor(gain + 0.5)
    if endCurves[gain] == nil then
        local ok, c = pcall(function()
            local c = C_CurveUtil.CreateCurve()
            if c.SetType and Enum and Enum.LuaCurveType then c:SetType(Enum.LuaCurveType.Linear) end
            c:AddPoint(0, gain)
            if gain < 100 then c:AddPoint(1 - gain / 100, 100) end
            c:AddPoint(1, 100)
            return c
        end)
        endCurves[gain] = ok and c or false
    end
    return endCurves[gain] or nil
end

-- One tile: the power it restores (health or mana), what's left of the buff, and how far it'll get you.
local function Paint(r, a, what, label, color)
    local cur, max   -- (not "a and b or c": mana that can't be read must not turn into health)
    if what == "mp" then cur, max = N(UnitPower("player", 0)), N(UnitPowerMax("player", 0))
    else cur, max = N(UnitHealth("player")), N(UnitHealthMax("player")) end
    -- the food or drink itself: its icon, its name under the tile, and for buff food the 10 seconds until Well Fed
    local fi = a.src and FoodInfo(a)
    r.icon:SetTexture((fi and fi.icon) or (what == "mp" and WATER or FOOD))
    local foodLine = ""
    if fi and not (a.kind == "both" and what == "mp") then   -- (food & drink: said once, on the food)
        foodLine = fi.name and ("|cffdddddd" .. fi.name .. "|r") or ""
        local learned = LearnedWait(a, fi)
        if (fi.buff or learned) and a.dur and a.left then
            local ate = a.dur - a.left
            local fed = scan and scan.fedAt and scan.fedAt >= GetTime() - ate - 1   -- (it came while you ate this)
            local wait = (tonumber(learned) or 10) - ate
            local wf = (fed or wait <= 0) and "|cff40ff40Well Fed!|r" or ("|cffffd100Well Fed in " .. math.ceil(wait) .. "s|r")
            foodLine = foodLine ~= "" and (foodLine .. "\n" .. wf) or wf
        end
    end
    if r.foodLine ~= foodLine then r.foodLine = foodLine; r.food:SetText(foodLine) end
    r.time:SetText(a.left and ("%.1f"):format(a.left) or "")
    -- what the buff gives, from its own text (read once, then kept with it): per second, a tick, its interval
    local tk
    if a.src and a.index then
        local k = "tick" .. label
        if a.src[k] == nil then
            local ps, amount, period = RateFromText(a.index, label)
            a.src[k] = ps and { ps = ps, amount = amount, period = period } or false
        end
        tk = a.src[k] or nil
    end
    -- the tick over the icon: one "+N" per interval while it lasts
    local id = (a.src and (tostring(a.kind) .. label .. tostring(a.src.ex))) or a
    if r.tickFor ~= id then r.tickFor, r.nextTick = id, nil end
    local tickY = (cur and max and max > 0) and 24 or 6
    if r.tick and r.tickY ~= tickY then
        r.tickY = tickY
        r.tick:ClearAllPoints()
        r.tick:SetPoint("BOTTOM", r, "TOP", 0, tickY)
    end
    if tk and a.left and a.left > 0 and r.tick then
        local now = GetTime()
        if not r.nextTick or now >= r.nextTick then
            r.nextTick = (r.nextTick and now - r.nextTick < tk.period) and (r.nextTick + tk.period) or (now + tk.period)
            r.tick:SetText(color .. "+" .. Short(tk.amount) .. "|r")
            if r.tickAnim then r.tickAnim:Stop(); r.tick:SetAlpha(1); r.tickAnim:Play()   -- (it fades itself in)
            else r.tick:SetAlpha(1) end
        end
    end
    if r.bar then r.bar:Hide() end
    if not (cur and max and max > 0) then
        -- your health / mana can't be read here: what's still to come, from the buff's own words – and the fill
        -- and % as far as the game shows hidden values itself
        r.pct:SetText(""); r.fill:Hide(); r.fillTop:Hide()
        local rawCur, rawMax
        if what == "mp" then rawCur, rawMax = UnitPower("player", 0), UnitPowerMax("player", 0)
        else rawCur, rawMax = UnitHealth("player"), UnitHealthMax("player") end
        if r.bar and rawCur ~= nil and rawMax ~= nil
                and pcall(r.bar.SetMinMaxValues, r.bar, 0, rawMax) and pcall(r.bar.SetValue, r.bar, rawCur) then
            if what == "mp" then r.bar:SetStatusBarColor(0.15, 0.45, 1, 0.45) else r.bar:SetStatusBarColor(0.15, 0.8, 0.2, 0.45) end
            r.bar:Show()
        end
        local pf = (what == "mp") and UnitPowerPercent or UnitHealthPercent
        local scale = CurveConstants and CurveConstants.ScaleTo100
        local function P(curve)   -- your % through a curve (a hidden number the game can show)
            if what == "mp" then return pf("player", 0, false, curve) end
            return pf("player", false, curve)
        end
        -- what the rest of the buff gives, as % of your maximum (the maximum may be readable when the value isn't)
        local maxR = N(rawMax)
        local gain = (tk and a.left and maxR and maxR > 0) and math.min(100, tk.ps * a.left / maxR * 100) or nil
        local pctShown = false
        if pf and scale then
            -- "26% » 95%": now, and where you'll be when it's done; else "26% +69%"; else just "26%"
            local curve = gain and EndCurve(gain)
            pctShown = (curve and pcall(function()
                    r.pct:SetFormattedText(color .. "%d%%|r |cffcccccc»|r " .. color .. "%d%%|r", P(scale), P(curve))
                end))
                or (gain and pcall(function()
                    r.pct:SetFormattedText(color .. "%d%%|r |cffcccccc+" .. math.floor(gain + 0.5) .. "%%|r", P(scale))
                end))
                or pcall(function() r.pct:SetFormattedText(color .. "%d%%|r", P(scale)) end)
        end
        -- the tick over the %, when the game could show it
        local y = pctShown and 24 or 6
        if r.tick and r.tickY ~= y then r.tickY = y; r.tick:ClearAllPoints(); r.tick:SetPoint("BOTTOM", r, "TOP", 0, y) end
        r.info:SetText("")   -- (the % and the tick say it; a line under each icon only crowded them)
        return
    end
    r.pct:SetText(color .. math.floor(cur / max * 100 + 0.5) .. "%|r")   -- (with where you'll end, below)
    local fr, fg, fb = (what == "mp") and 0.15 or 0.15, (what == "mp") and 0.45 or 0.8, (what == "mp") and 1 or 0.2
    r.fill:SetVertexColor(fr, fg, fb, 0.45)
    r.fillTop:SetVertexColor(fr + 0.4, fg + 0.3, fb, 0.9)
    r.fill:SetHeight(math.max(1, ICON * math.min(1, cur / max)))
    r.fill:Show(); r.fillTop:Show()
    local s = seen[what]
    if not s then s = { v = cur, t = GetTime() }; seen[what] = s end
    if cur < s.v then s.v, s.t = cur, GetTime() end   -- took damage / cast: measure from here
    -- per second ("X over Y sec" is divided already); read from the buff's text once, then kept with it
    local rate = tk and tk.ps
    if not rate and not a.src and a.index then rate = RateFromText(a.index, label) end
    if not rate and GetTime() - s.t >= 2 then rate = (cur - s.v) / (GetTime() - s.t) end
    local missing = max - cur
    -- eating with damage over time on you: will the food keep you alive?
    local dots = what == "hp" and Dots() or 0
    local net = what == "hp" and NetRate(s, cur) or nil
    r.danger = nil
    if dots > 0 and a.left then
        local tag = "|cffaaaaaa" .. dots .. (dots == 1 and " debuff" or " debuffs") .. "|r  "
        if not net then
            r.info:SetText(tag .. "|cffccccccchecking...|r")
        elseif net < 0 then
            local deadIn = cur / -net
            if deadIn < a.left then
                r.danger = true
                r.info:SetText(tag .. "|cffff3030dies in " .. math.ceil(deadIn) .. "s!|r")
            else
                r.info:SetText(tag .. ("|cffff8040%d/s · ends at %d%%|r"):format(math.floor(net), math.max(0, math.floor((cur + net * a.left) / max * 100))))
            end
        else
            local fullIn = net > 0 and missing / net or math.huge
            r.info:SetText(tag .. "|cff40ff40survives|r " .. (fullIn <= a.left and ("|cff40ff40· full in " .. math.ceil(fullIn) .. "s|r")
                or ("|cffcccccc· ends at " .. math.min(100, math.floor((cur + net * a.left) / max * 100)) .. "%|r")))
        end
        return
    end
    -- now » where you'll be when it's done (or full)
    if rate and rate > 0 and a.left and missing > 0 then
        local endPct = math.min(100, math.floor((cur + rate * a.left) / max * 100))
        r.pct:SetText(color .. math.floor(cur / max * 100 + 0.5) .. "%|r |cffcccccc»|r " .. color .. endPct .. "%|r")
    end
    if missing <= 0 then
        r.info:SetText("|cff40ff40full|r")
    elseif rate and rate > 0 and a.left and missing / rate <= a.left then
        r.info:SetText("|cff40ff40full in " .. math.ceil(missing / rate) .. "s|r")
    else
        r.info:SetText("")
    end
end

local BAGICON, FIREICON = "Interface\\Icons\\INV_Misc_Bag_08", "Interface\\Icons\\Spell_Fire_Fire"
local function PaintCamp(r, a)
    if r.foodLine ~= "" then r.foodLine = ""; r.food:SetText("") end   -- (the tile may have shown a food before)
    r.fill:Hide(); r.fillTop:Hide()
    r:SetAlpha(1)
    if a.kind == "bag" and a.done then
        r.icon:SetTexture((ns.ItemIcon and ns.ItemIcon(211527)) or BAGICON)
        r.pct:SetText("|cff40ff403/3|r")
        r.time:SetText("|cff40ff40OK|r")
        r.info:SetText("|cff40ff40get up!|r")
        r:SetAlpha(0.35 + 0.65 * math.abs(math.sin(GetTime() * 4)))   -- blinks until you get up
    elseif a.kind == "bag" then
        r.icon:SetTexture((ns.ItemIcon and ns.ItemIcon(211527)) or BAGICON)
        r.pct:SetText("|cffffd100" .. a.stacks .. "/3|r")
        r.time:SetText(tostring(math.ceil(a.left)))
        r.info:SetText(("|cffccccccfull in %d:%02d|r"):format(math.floor(a.full / 60), math.floor(a.full % 60)))
    else
        r.icon:SetTexture(a.icon or FIREICON)
        r.pct:SetText("|cffff9030Campfire|r")
        if a.lit then   -- one you lit: how long ago
            r.time:SetText(a.lit >= 60 and (math.floor(a.lit / 60) .. "m") or tostring(math.floor(a.lit)))
            r.info:SetText("|cffcccccclit " .. (a.lit >= 60 and (math.floor(a.lit / 60) .. " min") or (math.floor(a.lit) .. " s")) .. " ago|r")
        elseif a.left then
            local l = a.left
            r.time:SetText(l >= 60 and (math.floor(l / 60) .. "m") or tostring(math.ceil(l)))
            r.info:SetText("|cffccccccby the fire|r")
        else
            r.time:SetText("")
            r.info:SetText("|cffccccccby the fire|r")
        end
    end
end

-- Three switches, each on its own (Settings > WatchX): the food and drink you're on (eatTimer), a food that gives
-- Well Fed or more kill XP – its "Well Fed in 7s" – even with that off (eatFedTimer), and the camp: the sleeping
-- bag and the campfire (campTimer). One place on the screen for all of them.
local function BuffFood(a)
    if not (a.src and a.src.sid) then return false end
    local fi = FoodInfo(a)
    if not fi then return false end
    return fi.buff == true or LearnedWait(a, fi) ~= nil
end
function Draw()
    if not ns.db then return end
    local d = db()
    local eat, fed, camp = d.eatTimer ~= false, d.eatFedTimer ~= false, d.campTimer ~= false
    if d.fedFood ~= nil then d.fedFood = nil end   -- (learned by the "Food" buff: not to be trusted – see LearnedWait)
    local function hide()
        if f then f:Hide() end
        if ft then ft:Hide() end   -- (the "drag to move" label goes with it when you lock)
    end
    if not (eat or fed or camp) and not ns.IsMoving() then hide() return end
    local list = Find()
    if #list == 0 then wipe(seen) end
    local lines = {}
    for _, a in ipairs(list) do   -- drink first (the one you sit for), then food
        if eat and (a.kind == "mp" or a.kind == "both") then lines[#lines + 1] = { a, "mp", "mana", "|cff4da6ff" } end
    end
    for _, a in ipairs(list) do   -- (eating off: a buff food's tile all the same, for its Well Fed)
        if (a.kind == "hp" or a.kind == "both") and (eat or (fed and BuffFood(a))) then
            lines[#lines + 1] = { a, "hp", "health", "|cff40ff40" }
        end
    end
    for _, a in ipairs(list) do   -- the camp: the sleeping bag's next stack, the fire's time
        if camp and (a.kind == "bag" or a.kind == "fire") then lines[#lines + 1] = { a, "camp" } end
    end
    if #lines == 0 and not ns.IsMoving() then hide() return end
    if not f then Build() end
    if #lines == 0 and ns.IsMoving() then   -- unlocked: an example to place it by
        lines[1] = { { left = 20.2 }, "mp", "mana", "|cff4da6ff" }
    end
    local n = math.min(#f.rows, #lines)
    for i, r in ipairs(f.rows) do
        local l = lines[i]
        if l then
            if l[2] == "camp" then PaintCamp(r, l[1]) else
                r:SetAlpha(1)
                Paint(r, l[1], l[2], l[3], l[4])
                if r.danger then r:SetAlpha(0.35 + 0.65 * math.abs(math.sin(GetTime() * 6))) end
            end
            local x = (i - (n + 1) / 2) * (ICON + 48)   -- (just room for "100% » 100%" over each, side by side)
            if r.x ~= x then r.x = x; r:ClearAllPoints(); r:SetPoint("CENTER", f, "CENTER", x, 0) end
            r:Show()
        else
            r:Hide()
        end
    end
    -- the tick: tenths while eating or drinking (and for blinking), else a quarter second is plenty
    local quick = false
    for i = 1, n do
        local l = lines[i]
        if l[2] ~= "camp" or l[1].done or f.rows[i].danger then quick = true end
    end
    f.every = quick and 0.1 or 0.25
    f:EnableMouse(ns.IsMoving() and true or false)
    f:Show()
    f:Pace()   -- (its pace changed: the timer to it)
    if ns.IsMoving() then
        ft = ft or MakeLabel("WatchXEatingLabel")
        ft:Set(f, "|cffffd100Eating, drinking & camp|r · drag to move")
    elseif ft then
        ft:Hide()
    end
end
function ns.RefreshEating() scan = nil; Draw() end   -- a fresh look at the buffs, drawn now
function ns.EatingMove() ns.RefreshEating() end
-- What the food and drink you're on will still give: { hp = n, mp = n } – each buff's rate from its own text
-- ("restores 4410 mana over 30 sec") × the time it has left, the tile's own numbers – and the first one's icon and
-- time (mpIcon, mpStart, mpDur …): the health & power bar shows it
function ns.EatingGain()
    local out = {}
    for _, a in ipairs(Find()) do
        for _, w in ipairs({ { "mp", "mana" }, { "hp", "health" } }) do
            if (a.kind == w[1] or a.kind == "both") and a.left and a.left > 0 and a.index then
                local tk
                local key = "tick" .. w[2]
                if a.src then
                    if a.src[key] == nil then
                        local ps, amount, period = RateFromText(a.index, w[2])
                        a.src[key] = ps and { ps = ps, amount = amount, period = period } or false
                    end
                    tk = a.src[key] or nil
                end
                if tk and tk.ps then
                    out[w[1]] = (out[w[1]] or 0) + tk.ps * a.left
                    if not out[w[1] .. "Icon"] then
                        out[w[1] .. "Icon"] = a.icon or (w[1] == "mp" and WATER or FOOD)
                        if a.dur and a.dur > 0 then out[w[1] .. "Start"], out[w[1] .. "Dur"] = GetTime() + a.left - a.dur, a.dur end
                    end
                end
            end
        end
    end
    return out
end

-- one tick of what you're on, from its own words: { hp = { amount, period }, mp = … } (the combat text, when the
-- game hides your health or mana from addons)
function ns.EatingTicks()
    local out
    for _, a in ipairs(Find()) do
        for _, w in ipairs({ { "mp", "mana" }, { "hp", "health" } }) do
            if (a.kind == w[1] or a.kind == "both") and (a.left == nil or a.left > 0) and a.index and a.src then
                local key = "tick" .. w[2]
                if a.src[key] == nil then
                    local ps, amount, period = RateFromText(a.index, w[2])
                    a.src[key] = ps and { ps = ps, amount = amount, period = period } or false
                end
                local tk = a.src[key]
                if tk and tk.amount and not (out and out[w[1]]) then
                    out = out or {}
                    out[w[1]] = { amount = math.floor(tk.amount + 0.5), period = tk.period or 1 }
                end
            end
        end
    end
    return out
end
-- what you're on now: { hp = the food's icon, mp = the drink's } – nil: neither (the combat text's ticks)
function ns.EatingNow()
    local out
    for _, a in ipairs(Find()) do
        if (a.kind == "hp" or a.kind == "mp" or a.kind == "both") and (a.left == nil or a.left > 0) then
            out = out or {}
            if a.kind ~= "mp" then out.hp = out.hp or a.icon or FOOD end
            if a.kind ~= "hp" then out.mp = out.mp or a.icon or WATER end
        end
    end
    return out
end

-- Your buffs changed: looked at again on the next tick – or, while nothing shows, once a moment later (a burst
-- of aura changes in a fight is one look, not dozens).
-- In a fight none of it starts (no eating, drinking or camping): with nothing shown, one look after it.
local ev, waiting, afterFight = CreateFrame("Frame"), false, false
if not pcall(ev.RegisterUnitEvent, ev, "UNIT_AURA", "player") then ev:RegisterEvent("UNIT_AURA") end
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event, unit)
    if event == "PLAYER_REGEN_ENABLED" then
        if not afterFight then return end
        afterFight = false
    elseif unit ~= "player" then return
    elseif not (f and f:IsShown()) and InCombatLockdown() then afterFight = true return end
    scan = nil
    if (f and f:IsShown()) or waiting or not C_Timer then return end
    waiting = true
    C_Timer.After(0.2, function() waiting = false; ns.Safe("eating timer", Draw) end)
end)
