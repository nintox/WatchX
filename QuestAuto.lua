-- WatchX – Quests taken and handed in for you (Settings > XP boosts, QUEST LOG: Auto accept and turn in). A mode:
--   Off              as the game is (the default)
--   Accept           a quest offered is taken: an NPC's quest picked for you from its list, its page accepted
--   Turn in          a quest that's done is handed in: picked from the NPC's list, completed, its reward taken
--   Accept and turn in   both
-- Hold Shift as you talk to them: left to you that time. Never: a quest that asks for gold (or marks, tokens) to hand
-- in, one that isn't in your quest log (a repeatable hand-in of cloth or marks – never spent for you), a grey quest (too
-- low to give XP) or one that flags you for PvP offered. One it leaves to you isn't picked again from that NPC's list
-- (their vendor, trainer and the rest still reachable). A reward to choose from: left to you, or the one that sells for
-- the most (…a reward to choose).
local _, ns = ...
local A = {}
ns.QuestAuto = A
local function db() return ns.db or {} end
local Plain = ns.Plain or function(v) return v end
local function N(v) return tonumber(Plain(v)) end
local function Ok(ok, ...) if ok then return ... end end
local function Call(f, ...) if type(f) == "function" then return Ok(pcall(f, ...)) end end

A.MODES = { { "off", "Off" }, { "accept", "Accept" }, { "turnin", "Turn in" }, { "both", "Accept and turn in" } }
A.REWARDS = { { "you", "You pick" }, { "gold", "The one worth most gold" } }
function A.Mode()
    local v = db().questAuto
    return (v == "accept" or v == "turnin" or v == "both") and v or "off"
end
function A.SetMode(v) db().questAuto = v ~= "off" and v or nil end
function A.Reward() return db().questAutoReward == "gold" and "gold" or "you" end
function A.SetReward(v) db().questAutoReward = v == "gold" and "gold" or nil end
-- this time: taking quests, handing them in (Shift held: neither)
local function Held() return IsShiftKeyDown and Plain(IsShiftKeyDown()) == true end
function A.Accepts() local m = A.Mode() return (m == "accept" or m == "both") and not Held() end
function A.TurnsIn() local m = A.Mode() return (m == "turnin" or m == "both") and not Held() end
-- the ones it left to you (till you log out): not picked again from a list, so the NPC's own menu stays reachable
A.skip = {}
local function QuestID() return N(Call(GetQuestID)) end
local function Leave(id) if id then A.skip[id] = true end end
-- one it took, or took the reward of, that the NPC's list offers again: the game said no (your quest log full, no room in
-- your bags) – not picked from the list again, so their vendor and the rest stay reachable. Its own page, opened by you,
-- is still taken. Forgotten when a quest is taken, handed in or dropped (there may be room now).
A.tried, A.gave = {}, {}
-- in your quest log (unknown: no)
local function InLog(id)
    local C = C_QuestLog
    if not (id and C) then return false end
    if C.IsOnQuest then return Plain(Call(C.IsOnQuest, id)) == true end
    if C.GetLogIndexForQuestID then return N(Call(C.GetLogIndexForQuestID, id)) ~= nil end
    return false
end

-- an NPC's list (the gossip kind): one done to hand in first, then one to take
function A.Gossip()
    local G = C_GossipInfo
    if not G then return end
    if A.TurnsIn() then
        for _, q in ipairs(Call(G.GetActiveQuests) or {}) do
            if type(q) == "table" and Plain(q.isComplete) == true and N(q.questID) and not A.skip[N(q.questID)]
                and not A.gave[N(q.questID)] then
                Call(G.SelectActiveQuest, N(q.questID))
                return
            end
        end
    end
    if A.Accepts() then
        for _, q in ipairs(Call(G.GetAvailableQuests) or {}) do
            -- (not grey, not a repeatable hand-in – cloth, marks: those never spent for you)
            if type(q) == "table" and Plain(q.isTrivial) ~= true and Plain(q.repeatable) ~= true and N(q.questID)
                and not A.skip[N(q.questID)] and not A.tried[N(q.questID)] then
                Call(G.SelectAvailableQuest, N(q.questID))
                return
            end
        end
    end
end
-- an NPC's list (the older greeting kind): the same
function A.Greeting()
    if A.TurnsIn() then
        for i = 1, N(Call(GetNumActiveQuests)) or 0 do
            local _, done = Call(GetActiveTitle, i)
            local id = N(Call(GetActiveQuestID, i)) or 0
            if Plain(done) == true and not A.skip[id] and not A.gave[id] then Call(SelectActiveQuest, i) return end
        end
    end
    if A.Accepts() then
        for i = 1, N(Call(GetNumAvailableQuests)) or 0 do
            local trivial, _, repeatable, _, id = Call(GetAvailableQuestInfo, i)   -- (grey; a repeatable hand-in)
            if Plain(trivial) ~= true and Plain(repeatable) ~= true and not A.skip[N(id) or 0] and not A.tried[N(id) or 0] then
                Call(SelectAvailableQuest, i)
                return
            end
        end
    end
end
-- its page: take it (not a grey one, from an item or a friend too; not one that flags you for PvP – the game asks first)
function A.Detail()
    if not A.Accepts() then return end
    local id = QuestID()
    if QuestFlagsPVP and Plain(Call(QuestFlagsPVP)) == true then Leave(id) return end
    if id and C_QuestLog and Plain(Call(C_QuestLog.IsQuestTrivial, id)) == true then Leave(id) return end
    if QuestGetAutoAccept and Plain(Call(QuestGetAutoAccept)) == true then Call(AcknowledgeAutoAcceptQuest)
    else
        Call(AcceptQuest)
        if id then A.tried[id] = true end   -- (in the list again after this: it wasn't taken)
    end
end
-- what it asks for: handed in – a quest in your log that's done, asking no gold, marks or tokens
function A.Progress()
    if not A.TurnsIn() then return end
    local id = QuestID()
    if not InLog(id) or Plain(Call(IsQuestCompletable)) ~= true or (N(Call(GetQuestMoneyToGet)) or 0) > 0
        or (N(Call(GetNumQuestCurrencies)) or 0) > 0 then
        Leave(id)
        return
    end
    Call(CompleteQuest)
end
-- what it gives: taken – one to choose from: left to you, or the one that sells for the most
function A.Price(i)
    local link = Call(GetQuestItemLink, "choice", i)
    if not link then return nil end
    local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local price = select(11, Call(f, link))
    return N(price)
end
-- (the game still loading a reward's price: looked at again, a few times, while the same reward page is open)
local function Open() return QuestFrameRewardPanel and Plain(Call(QuestFrameRewardPanel.IsShown, QuestFrameRewardPanel)) == true end
function A.Complete(tries, id)
    if not A.TurnsIn() then return end
    local qid = QuestID()
    if tries and (qid ~= id or not Open()) then return end
    local n = N(Call(GetNumQuestChoices)) or 0
    if n <= 1 then
        if qid then A.gave[qid] = true end   -- (done in the list again after this: the reward wasn't taken)
        Call(GetQuestReward, n)
        return
    end
    if A.Reward() ~= "gold" then return end
    local best, most = nil, -1
    for i = 1, n do
        local p = A.Price(i)
        if not p then   -- (one not known yet: looked at again soon – left to you if it never comes)
            tries = (tries or 0) + 1
            if tries <= 10 and Open() and C_Timer then
                C_Timer.After(0.2, function() if ns.Safe then ns.Safe("quest auto", A.Complete, tries, qid) end end)
            end
            return
        end
        if p > most then best, most = i, p end
    end
    if best then
        if qid then A.gave[qid] = true end
        Call(GetQuestReward, best)
    end
end
-- another player's escort quest: joined (and the game's question about it put away)
local function NoAsk() if StaticPopup_Hide then Call(StaticPopup_Hide, "QUEST_ACCEPT") end end
function A.Confirm()
    if not A.Accepts() then return end
    Call(ConfirmAcceptQuest)
    NoAsk()
    if C_Timer then C_Timer.After(0, NoAsk) end   -- (it may come up after this)
end

local ev = CreateFrame("Frame")
local DO = { GOSSIP_SHOW = A.Gossip, QUEST_GREETING = A.Greeting, QUEST_DETAIL = A.Detail, QUEST_PROGRESS = A.Progress,
    QUEST_COMPLETE = A.Complete, QUEST_ACCEPT_CONFIRM = A.Confirm }
for e in pairs(DO) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e)
    if not ns.db or A.Mode() == "off" then return end
    local f = DO[e]
    if f then if ns.Safe then ns.Safe("quest auto", f) else pcall(f) end end
end)
-- a quest taken, handed in or dropped: what the game said no to may go through now
local room = CreateFrame("Frame")
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED" }) do pcall(room.RegisterEvent, room, e) end
room:SetScript("OnEvent", function()
    for id in pairs(A.tried) do A.tried[id] = nil end
    for id in pairs(A.gave) do A.gave[id] = nil end
end)
