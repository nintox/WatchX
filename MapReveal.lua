-- WatchX – The whole map, and the flight masters on it (Settings > WatchX > MINIMAP & THE GAME)
-- The whole map: the world map shows the parts of each zone you haven't explored too. The game tells addons only
-- the parts you have (C_MapExplorationInfo); the rest comes from the game's own tables (Data/WorldMap.lua, made by
-- tools/make_worldmap.py). They're drawn as the game draws the explored ones, from the same textures, a little
-- darker if you like (so you still see where you haven't been). Drawn each time the game draws its own (its
-- exploration pin's RefreshOverlays): nothing runs otherwise.
-- Flight masters: your side's on the world map, and those both sides use. The ones you know as they are, the ones
-- you haven't found grey – learnt each time you open a flight master's map, for each character.
local _, ns = ...
local K = ns.Kit
local db = function() return ns.db end
local Plain = ns.Plain   -- (a hidden value -> nil)

local R = {}
ns.MapReveal = R
local TILE = 256   -- (the overlays' tiles: 256 a side, as the game's data has them)

function R.On() local d = db() return d ~= nil and d.mapReveal ~= false end
function R.Dim() local d = db() return d ~= nil and d.mapRevealDim ~= false end
function R.TaxiOn() local d = db() return d ~= nil and d.mapTaxi ~= false end

-- ---------------------------------------------------------------- the whole map
-- a map art's parts, read from its line the first time it's shown
local parsed = {}
function R.Parts(art)
    local p = parsed[art]
    if p then return p end
    p = {}
    local s = ns.MAP_OVERLAYS and ns.MAP_OVERLAYS[art]
    if type(s) == "string" then
        for w, h, x, y, ids in s:gmatch("(%d+):(%d+):(%d+):(%d+):([%d,]+)") do
            local o = { w = tonumber(w), h = tonumber(h), x = tonumber(x), y = tonumber(y), ids = {} }
            for id in ids:gmatch("%d+") do o.ids[#o.ids + 1] = tonumber(id) end
            p[#p + 1] = o
        end
    end
    parsed[art] = p
    return p
end
-- the parts of a map you've explored ("x:y" of each), as the game says; kept, for when it won't say (a fight)
local seen = {}
function R.Explored(mapID)
    local E = C_MapExplorationInfo
    if E and E.GetExploredMapTextures then
        local ok, list = pcall(E.GetExploredMapTextures, mapID)
        if ok and type(list) == "table" and not (issecretvalue and issecretvalue(list)) then
            local set = {}
            for _, e in ipairs(list) do
                local x, y = type(e) == "table" and Plain(e.offsetX), type(e) == "table" and Plain(e.offsetY)
                if type(x) == "number" and type(y) == "number" then set[x .. ":" .. y] = true end
            end
            seen[mapID] = set
        end
    end
    return seen[mapID]
end
-- the size a texture file has for a piece this big: a power of two, 16 at least (as the game works it out)
local function FileSize(px)
    local f = 16
    while f < px do f = f * 2 end
    return f
end
-- Where they're drawn: a frame of WatchX's own on the game's exploration pin (so it has its place, size and zoom),
-- but at the depth of the map's own art – one over the map's picture, under every pin. On the pin itself they lay at
-- the pin's depth, over what another addon puts on the map under the game's pins (a taxi's name by its pin). If the
-- map's depth can't be read, nil: they go on the pin as before.
function R.Under(pin)
    local W = WorldMapFrame
    local canvas = W and W.GetCanvas and W:GetCanvas()
    if type(canvas) ~= "table" or not canvas.GetFrameLevel then return nil end
    local h = pin.wxUnder
    if not h then
        local ok, f = pcall(CreateFrame, "Frame", nil, pin)
        if not (ok and f) then return nil end
        h = f
        h:SetAllPoints(pin)
        if h.EnableMouse then h:EnableMouse(false) end
        if h.SetFixedFrameLevel then pcall(h.SetFixedFrameLevel, h, true) end   -- (kept when the game gives the pin its depth)
        pin.wxUnder = h
    end
    local top = (tonumber(Plain(canvas:GetFrameLevel())) or 1) + 1
    local pool = W.detailLayerPool   -- (the map's picture: its layers, children of the canvas)
    if type(pool) == "table" and type(pool.EnumerateActive) == "function" then
        pcall(function()
            for layer in pool:EnumerateActive() do
                local l = tonumber(Plain(layer:GetFrameLevel()))
                if l and l > top then top = l end
            end
        end)
    end
    local level = top + 1
    local mine = pin.GetFrameLevel and tonumber(Plain(pin:GetFrameLevel()))
    -- (no room under the pin: on the pin itself as before, where the -1 layer keeps them under the game's own)
    if mine and level >= mine then return nil end
    if h:GetFrameLevel() ~= level then h:SetFrameLevel(level) end
    return h
end
-- the parts not explored (under the game's own, which cover the same spots)
function R.Draw(pin)
    local pool = pin.wxReveal
    if type(pool) ~= "table" then pool = {}; pin.wxReveal = pool end
    for _, t in ipairs(pool) do t:Hide() end
    if not R.On() then return 0 end
    local map = pin.GetMap and pin:GetMap()
    local mapID = map and map.GetMapID and Plain(map:GetMapID())
    if type(mapID) ~= "number" or not (C_Map and C_Map.GetMapArtID) then return 0 end
    local ok, art = pcall(C_Map.GetMapArtID, mapID)
    art = ok and Plain(art)
    local parts = type(art) == "number" and R.Parts(art)
    if not parts or #parts == 0 then return 0 end
    local explored = R.Explored(mapID) or {}
    local shade = R.Dim() and 0.72 or 1
    local on = R.Under(pin) or pin
    local n = 0
    for _, o in ipairs(parts) do
        if not explored[o.x .. ":" .. o.y] then
            local wide, tall = math.ceil(o.w / TILE), math.ceil(o.h / TILE)
            for j = 1, tall do
                local ph = j < tall and TILE or (o.h % TILE == 0 and TILE or o.h % TILE)
                local fh = j < tall and TILE or FileSize(ph)
                for k = 1, wide do
                    local pw = k < wide and TILE or (o.w % TILE == 0 and TILE or o.w % TILE)
                    local fw = k < wide and TILE or FileSize(pw)
                    local id = o.ids[(j - 1) * wide + k]
                    if id then
                        n = n + 1
                        local t = pool[n]
                        if not t then
                            t = on:CreateTexture(nil, "ARTWORK", nil, -1)
                            pool[n] = t
                        end
                        t:ClearAllPoints()
                        t:SetSize(pw, ph)
                        t:SetTexCoord(0, pw / fw, 0, ph / fh)
                        t:SetPoint("TOPLEFT", on, "TOPLEFT", o.x + TILE * (k - 1), -(o.y + TILE * (j - 1)))
                        t:SetTexture(id, nil, nil, "TRILINEAR")
                        t:SetVertexColor(shade, shade, shade, 1)
                        t:Show()
                    end
                end
            end
        end
    end
    return n
end
-- the game's exploration pin(s) on the world map: drawn now, and again each time the game draws its own
function R.Hook()
    local W = WorldMapFrame
    if not (W and W.EnumeratePinsByTemplate) then return end
    local each, list, first = W:EnumeratePinsByTemplate("MapExplorationPinTemplate")
    if type(each) ~= "function" then return end   -- (no pins to go through)
    for pin in each, list, first do
        if type(pin) == "table" and pin.RefreshOverlays and not pin.wxRevealHooked then
            pin.wxRevealHooked = true
            hooksecurefunc(pin, "RefreshOverlays", function(self) ns.Safe("the whole map", R.Draw, self) end)
        end
        if type(pin) == "table" then ns.Safe("the whole map", R.Draw, pin) end
    end
end
function R.Set(v)
    db().mapReveal = v and true or false
    R.Hook()
end
function R.SetDim(v)
    if v then db().mapRevealDim = nil else db().mapRevealDim = false end
    R.Hook()
end

-- ---------------------------------------------------------------- the flight masters
local ICON = "Interface\\Minimap\\Tracking\\FlightMaster"
local REF = "WatchX-taxi"
local pins, byName = {}, nil
local function HBDP() return LibStub and LibStub("HereBeDragons-Pins-2.0", true) end
local function Side()
    local f = UnitFactionGroup and Plain(UnitFactionGroup("player"))
    return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end
-- this character's: { nodes = { [node ID] = true }, cont = { [continent] = true – its flight map seen } }
function R.Mine(make)
    local d = db()
    if not d then return nil end
    if type(d.taxiKnown) ~= "table" then
        if not make then return nil end
        d.taxiKnown = {}
    end
    local key = ns.CharKey and ns.CharKey() or "?"
    if key:sub(1, 1) == "?" then return nil end
    local m = d.taxiKnown[key]
    if type(m) ~= "table" and make then m = { nodes = {}, cont = {} }; d.taxiKnown[key] = m end
    return type(m) == "table" and m or nil
end
local CONT = {}   -- node ID -> its continent
for _, n in ipairs(ns.TAXI_NODES or {}) do CONT[n[1]] = n[2] end
-- a flight master's map open: which of them you know (the game's own word for each), on its continent
function R.Learn()
    local m = R.Mine(true)
    if not m then return end
    local got, conts = {}, {}
    local T = C_TaxiMap
    if T and T.GetAllTaxiNodes and GetTaxiMapID then
        local okM, mapID = pcall(GetTaxiMapID)
        local ok, list = pcall(T.GetAllTaxiNodes, okM and Plain(mapID) or nil)
        if ok and type(list) == "table" and not (issecretvalue and issecretvalue(list)) then
            local S = Enum and Enum.FlightPathState
            for _, n in ipairs(list) do
                local id, st = type(n) == "table" and Plain(n.nodeID), type(n) == "table" and Plain(n.state)
                if type(id) == "number" and CONT[id] then
                    got[id] = st == (S and S.Current or 0) or st == (S and S.Reachable or 1)
                    conts[CONT[id]] = true
                end
            end
        end
    end
    if not next(got) and NumTaxiNodes and TaxiNodeName and TaxiNodeGetType then   -- (the older way: by name)
        if not byName then
            byName = {}
            for _, n in ipairs(ns.TAXI_NODES or {}) do byName[n[6]] = byName[n[6]] or {}; table.insert(byName[n[6]], n[1]) end
        end
        local mine = Side()
        local okN, count = pcall(NumTaxiNodes)
        for i = 1, (okN and tonumber(Plain(count)) or 0) do
            local okA, name = pcall(TaxiNodeName, i)
            local okB, kind = pcall(TaxiNodeGetType, i)
            name, kind = okA and Plain(name), okB and Plain(kind)
            for _, id in ipairs(type(name) == "string" and byName[name] or {}) do
                for _, n in ipairs(ns.TAXI_NODES) do
                    if n[1] == id and (n[5] == "B" or not mine or n[5] == mine) then
                        got[id] = kind == "CURRENT" or kind == "REACHABLE"
                        conts[n[2]] = true
                    end
                end
            end
        end
    end
    if not next(got) then return end
    for c in pairs(conts) do   -- (that continent's: as the game said now)
        m.cont[c] = true
        for id, cont in pairs(CONT) do if cont == c and got[id] == nil then m.nodes[id] = nil end end
    end
    for id, yes in pairs(got) do m.nodes[id] = yes or nil end
    R.Pins()
end
local function Tip(self)
    local n = self.node
    local m = R.Mine()
    local state
    if not (m and m.cont[n[2]]) then state = "|cff9d9282Open a flight master's map on this continent once, and WatchX knows if you have it|r"
    elseif m.nodes[n[1]] then state = "|cff40ff40You have this flight path|r"
    else state = "|cffff8040Not found yet|r" end
    -- (up and to the left of the pin: another addon's pin on the same spot may open its own words to the right)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(n[6])
    GameTooltip:AddLine("Flight master", 1, 1, 1, true)
    GameTooltip:AddLine(state, 1, 1, 1, true)
    GameTooltip:Show()
end
local function Pin(n)
    local f = pins[n[1]]
    if f then return f end
    f = CreateFrame("Frame")
    f:SetSize(16, 16)
    f.node = n
    f.tex = f:CreateTexture(nil, "OVERLAY")
    f.tex:SetAllPoints()
    f.tex:SetTexture(ICON)
    f:EnableMouse(true)
    -- Only the mouse over it, for its tip: a click goes through to what's under it, and the mouse over it is told to
    -- what's under it too – another addon's pin on the same town (a taxi to call there) still answers.
    if f.SetMouseClickEnabled then pcall(f.SetMouseClickEnabled, f, false) end
    f.wxPass = false   -- (not in a fight: R.Pins tries again after it)
    f:SetScript("OnEnter", Tip)
    f:SetScript("OnLeave", GameTooltip_Hide)
    pins[n[1]] = f
    return f
end
-- the pins: your side's and both sides', as you know them
function R.Pins()
    local P = HBDP()
    if not P then return 0 end
    pcall(P.RemoveAllWorldMapIcons, P, REF)
    if not R.TaxiOn() then return 0 end
    local mine, m = Side(), R.Mine()
    local n = 0
    for _, node in ipairs(ns.TAXI_NODES or {}) do
        if node[5] == "B" or not mine or node[5] == mine then
            local f = Pin(node)
            if f.wxPass == false and f.SetPropagateMouseMotion and not InCombatLockdown() then
                f.wxPass = pcall(f.SetPropagateMouseMotion, f, true) and true or nil
            end
            local missing = m and m.cont[node[2]] and not m.nodes[node[1]]
            f.tex:SetDesaturated(missing and true or false)
            f.tex:SetVertexColor(1, 1, 1, missing and 0.55 or 1)
            if pcall(P.AddWorldMapIconWorld, P, REF, f, node[2], node[3], node[4], HBD_PINS_WORLDMAP_SHOW_CONTINENT or 2) then
                n = n + 1
            end
        end
    end
    return n
end
function R.SetTaxi(v)
    db().mapTaxi = v and true or false
    R.Pins()
end

-- the map opened: its pins looked at (hooked once – now if the map is made already, else as you come into the world)
local mapHooked
local function HookMap()
    if mapHooked or not (WorldMapFrame and WorldMapFrame.HookScript) then return end
    mapHooked = true
    WorldMapFrame:HookScript("OnShow", function() ns.Safe("the whole map", R.Hook) end)
end
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("TAXIMAP_OPENED")
ev:SetScript("OnEvent", function(_, e)
    if e ~= "TAXIMAP_OPENED" then HookMap() end
    if not db() then return end
    if e == "TAXIMAP_OPENED" then ns.Safe("flight masters", R.Learn)
    else C_Timer.After(2, function() ns.Safe("flight masters", R.Pins); ns.Safe("the whole map", R.Hook) end) end
end)
HookMap()
