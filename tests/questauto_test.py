# Quests taken and handed in for you: a mode (off, accept, turn in, both) in Settings > XP boosts. An NPC's list (gossip
# or greeting): one done to hand in first, then one to take (not a grey one); its page accepted; what it asks for
# handed in (not when it asks for gold); its reward taken – one to choose from: left to you, or the one worth most.
# Shift held: left to you. Off by default.
import sys
from harness import load, errors, ROOT

STUBS = r'''
DID = {}
local function did(s) DID[#DID + 1] = s end
SHIFT = false
function IsShiftKeyDown() return SHIFT end
ACTIVE, AVAIL = {}, {}
C_GossipInfo = {
    GetActiveQuests = function() return ACTIVE end, GetAvailableQuests = function() return AVAIL end,
    SelectActiveQuest = function(id) did("turnin:" .. id) end, SelectAvailableQuest = function(id) did("take:" .. id) end,
}
GACTIVE, GAVAIL = {}, {}
function GetNumActiveQuests() return #GACTIVE end
function GetActiveTitle(i) return GACTIVE[i][1], GACTIVE[i][2] end
function SelectActiveQuest(i) did("g-turnin:" .. i) end
function GetNumAvailableQuests() return #GAVAIL end
function GetAvailableQuestInfo(i) local v = GAVAIL[i] if type(v) == "table" then return unpack(v) end return v end
function GetActiveQuestID(i) return GACTIVE[i][3] end
QID, INLOG, PVP, TRIVIAL, CURR = 100, true, false, false, 0
function GetQuestID() return QID end
C_QuestLog = C_QuestLog or {}
C_QuestLog.IsOnQuest = function(id) return INLOG end
C_QuestLog.IsQuestTrivial = function(id) return TRIVIAL end
function QuestFlagsPVP() return PVP end
function GetNumQuestCurrencies() return CURR end
HIDDEN = {}
function StaticPopup_Hide(w) HIDDEN[#HIDDEN + 1] = w end
function SelectAvailableQuest(i) did("g-take:" .. i) end
function QuestGetAutoAccept() return false end
function AcceptQuest() did("accept") end
function ConfirmAcceptQuest() did("confirm") end
COMPLETABLE, MONEY = true, 0
function IsQuestCompletable() return COMPLETABLE end
function GetQuestMoneyToGet() return MONEY end
function CompleteQuest() did("complete") end
CHOICES, PRICES = 0, {}
function GetNumQuestChoices() return CHOICES end
function GetQuestItemLink(kind, i) if PRICES[i] ~= nil then return "item:" .. i end end
C_Item = C_Item or {}
C_Item.GetItemInfo = function(link) local i = tonumber(link:match("%d+")) return "x", link, 1, 1, 1, "", "", 1, "", 0, PRICES[i] end
function GetQuestReward(i) did("reward:" .. tostring(i)) end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def did(): return ev('table.concat(DID, ",")')
def run(e): ex('DID = {}; fire("%s")' % e); return did()

ex('fire("PLAYER_ENTERING_WORLD")')
ex('ACTIVE = { { questID = 5, isComplete = false }, { questID = 6, isComplete = true } }; AVAIL = { { questID = 7, isTrivial = true }, { questID = 8, isTrivial = false } }')
check(ev('NS.QuestAuto.Mode()') == "off" and run("GOSSIP_SHOW") == "" and run("QUEST_DETAIL") == "" and run("QUEST_COMPLETE") == "",
      "off by default: nothing done for you")

ex('NS.QuestAuto.SetMode("both")')
check(run("GOSSIP_SHOW") == "turnin:6", "both: an NPC's list – the one that's done handed in first (%s)" % did())
ex('ACTIVE = {}')
check(run("GOSSIP_SHOW") == "take:8", "…then one to take – not a grey one (%s)" % did())
check(run("QUEST_DETAIL") == "accept", "…its page: accepted")
check(run("QUEST_PROGRESS") == "complete", "…what it asks for: handed in")
ex('MONEY = 500')
check(run("QUEST_PROGRESS") == "", "…not when it asks for gold")
ex('MONEY = 0; COMPLETABLE = false')
check(run("QUEST_PROGRESS") == "", "…not one that isn't done")
ex('COMPLETABLE = true')
check(run("QUEST_COMPLETE") == "reward:0", "its reward: taken (none to choose)")
ex('CHOICES = 1')
check(run("QUEST_COMPLETE") == "reward:1", "…one: taken")
ex('CHOICES = 3; PRICES = { [1] = 50, [2] = 900, [3] = 120 }')
check(run("QUEST_COMPLETE") == "", "…several to choose from: left to you")
ex('NS.QuestAuto.SetReward("gold")')
check(run("QUEST_COMPLETE") == "reward:2", "…or the one worth most gold, if you'd rather (%s)" % did())
ex('PRICES = { [1] = 50, [3] = 120 }; PRICES[2] = nil')
check(run("QUEST_COMPLETE") == "", "…one not known yet: left to you")
check(run("QUEST_ACCEPT_CONFIRM") == "confirm", "another player's escort quest: joined")
ex('GACTIVE = { { "A", false }, { "B", true } }; GAVAIL = { true, false }')
check(run("QUEST_GREETING") == "g-turnin:2", "the older kind of list: the one that's done (%s)" % did())
ex('GACTIVE = {}')
check(run("QUEST_GREETING") == "g-take:2", "…then one to take, not a grey one (%s)" % did())

# never spent for you: a repeatable hand-in (cloth, marks) – not taken from a list, not handed in when it's not in your log
ex('ACTIVE = {}; AVAIL = { { questID = 9, isTrivial = false, repeatable = true } }; GAVAIL = { { false, 0, true, false, 31 } }')
check(run("GOSSIP_SHOW") == "" and run("QUEST_GREETING") == "", "a repeatable hand-in (cloth, marks): not picked from the list, either kind (%s)" % did())
ex('INLOG = false')
check(run("QUEST_PROGRESS") == "" and ev('NS.QuestAuto.skip[100]'), "…its page opened anyway: not handed in (not in your log)")
ex('ACTIVE = { { questID = 100, isComplete = true } }; AVAIL = {}')
check(run("GOSSIP_SHOW") == "", "one it left to you: not picked again – the NPC's own menu reachable")
ex('ACTIVE = {}; INLOG = true; QID = 101; CURR = 2')
check(run("QUEST_PROGRESS") == "", "…nor one that asks for marks or tokens")
ex('CURR = 0; QID = 200; PVP = true')
check(run("QUEST_DETAIL") == "" and ev('NS.QuestAuto.skip[200]'), "a quest that flags you for PvP: left to you (the game asks first)")
ex('PVP = false; QID = 201; TRIVIAL = true')
check(run("QUEST_DETAIL") == "", "a grey quest's page (from an item, a friend): not taken")
ex('TRIVIAL = false; QID = 202')
check(run("QUEST_DETAIL") == "accept", "…a good one: taken")
ex('HIDDEN = {}')
check(run("QUEST_ACCEPT_CONFIRM") == "confirm" and ev('HIDDEN[1]') == "QUEST_ACCEPT", "an escort joined: the game's question put away")
ex('tick(0.1)')
check(ev('#HIDDEN') >= 2, "…and again a moment later (in case it came up after)")
# the worth-most reward, its price still loading: looked at again while the page is open
ex('''QID = 300; REWARD_SHOWN = true
QuestFrameRewardPanel = { IsShown = function() return REWARD_SHOWN end }
CHOICES = 3; PRICES = { [1] = 50, [3] = 120 }''')
check(run("QUEST_COMPLETE") == "", "the one worth most: a price still loading – nothing yet")
ex('PRICES[2] = 900; tick(0.5, 0.1)')
check(did() == "reward:2", "…the price came: the one worth most taken (%s)" % did())
ex('DID = {}; PRICES = { [1] = 50, [3] = 120 }; fire("QUEST_COMPLETE"); REWARD_SHOWN = false; PRICES[2] = 900; tick(0.5, 0.1)')
check(did() == "", "…the page closed meanwhile: nothing taken (%s)" % did())
ex('DID = {}; REWARD_SHOWN = true; PRICES = { [1] = 50, [3] = 120 }; fire("QUEST_COMPLETE"); tick(3, 0.1)')
check(did() == "", "…it never comes: left to you, given up after a few looks (%s)" % did())
ex('CHOICES = 0; PRICES = {}; QuestFrameRewardPanel = nil; NS.QuestAuto.SetReward("you"); QID = 100')
ex('AVAIL = { { questID = 7, isTrivial = true }, { questID = 8, isTrivial = false } }')

ex('SHIFT = true; ACTIVE = { { questID = 6, isComplete = true } }')
check(run("GOSSIP_SHOW") == "" and run("QUEST_DETAIL") == "" and run("QUEST_PROGRESS") == "" and run("QUEST_COMPLETE") == "",
      "Shift held: left to you")
ex('SHIFT = false')

ex('NS.QuestAuto.SetMode("accept")')
check(run("GOSSIP_SHOW") == "take:8" and run("QUEST_DETAIL") == "accept" and run("QUEST_PROGRESS") == "" and run("QUEST_COMPLETE") == "",
      "Accept: only taken (%s)" % did())
ex('NS.QuestAuto.SetMode("turnin")')
check(run("GOSSIP_SHOW") == "turnin:6" and run("QUEST_DETAIL") == "" and run("QUEST_PROGRESS") == "complete",
      "Turn in: only handed in")
ex('ACTIVE = {}')
check(run("GOSSIP_SHOW") == "", "…none done: nothing taken")
ex('NS.QuestAuto.SetMode("off")')
check(ev('NS.db.questAuto') is None and run("GOSSIP_SHOW") == "", "Off again: nothing kept")

# the setup guide: its Quests page, the mode as two ticks – take, hand in
ex('''function wtick(label) for _, p in ipairs(NS.WizardPages()) do if p.title == "Quests" then
    for _, t in ipairs(p.ticks) do if t[1] == label then return t end end end end end''')
check(ev('wtick("Take quests for you") ~= nil and wtick("Hand quests in for you") ~= nil and wtick("Quests on screen") ~= nil and wtick("…arrow to the quest") ~= nil'),
      "the setup guide: a Quests page – the panel, its arrow, taking and handing in")
ex('wtick("Take quests for you")[4](true)')
check(ev('NS.QuestAuto.Mode()') == "accept" and ev('wtick("Take quests for you")[3]()') and not ev('wtick("Hand quests in for you")[3]()'), "…Take ticked: Accept")
ex('wtick("Hand quests in for you")[4](true)')
check(ev('NS.QuestAuto.Mode()') == "both", "…both ticked: Accept and turn in")
ex('wtick("Take quests for you")[4](false)')
check(ev('NS.QuestAuto.Mode()') == "turnin", "…Take off: Turn in only")
ex('wtick("Hand quests in for you")[4](false)')
check(ev('NS.QuestAuto.Mode()') == "off", "…both off: Off")

src = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"Auto accept and turn in",' in src and '"…a reward to choose",' in src and "QA.SetMode(v)" in src, "Settings > XP boosts: the mode, and a reward to choose")
check("QuestAuto.lua" in open(ROOT + "WatchX.toc", encoding="utf-8").read(), "in the TOC")
check("**Auto accept and turn in**" in open(ROOT + "README.md", encoding="utf-8").read(), "in the README")
check('"Auto accept and turn in"' in open(ROOT + "WhatsNew.lua", encoding="utf-8").read(), "in What's new")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("quest auto:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
