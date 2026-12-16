# Auto accept (AutoAccept.lua): each part off until turned on. A group invite from a friend (the game's list or
# Battle.net) or your guild is taken, and its window goes once you're in the group; never from someone on your Avoid
# list, a stranger, a role invite, or while a queue could be lost. Friends and guild who whisper your word ("inv",
# words after it fine, not inside another word) are invited, if you can invite. A summon is taken at once, or as soon
# as a fight is over. A resurrection is taken once the game's own wait is over, and can leave out a fight or a
# battleground.
import sys
from harness import load, errors

STUBS = r'''
ACCEPTED, INVITED, BNINVITED, SUMMONED, RESSED, HIDDEN = 0, {}, {}, 0, 0, {}
function AcceptGroup() ACCEPTED = ACCEPTED + 1 end
C_PartyInfo = { InviteUnit = function(n) INVITED[#INVITED + 1] = n end }
function BNInviteFriend(id) BNINVITED[#BNINVITED + 1] = id end
FRIENDGUIDS = { ["Player-1-0002"] = true }
GUILDGUIDS = { ["Player-1-0003"] = true }
FRIENDS = { { name = "Lena", connected = true } }
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end,
  IsFriend = function(g) return FRIENDGUIDS[g] == true end }
function IsGuildMember(g) return GUILDGUIDS[g] == true end
BNFRIENDS = { { battleTag = "Toma#2211", bnetAccountID = 7, gameAccountInfo = { isOnline = true, clientProgram = "WoW",
    characterName = "Tovald", realmName = "Forever", gameAccountID = 70 } } }
BNGetNumFriends = function() return #BNFRIENDS end
C_BattleNet = { GetFriendAccountInfo = function(i) return BNFRIENDS[i] end,
  GetAccountInfoByID = function(id) for _, a in ipairs(BNFRIENDS) do if a.bnetAccountID == id then return a end end end }
BNET_CLIENT_WOW = "WoW"
function StaticPopup_Hide(w) HIDDEN[#HIDDEN + 1] = w end
INGROUP, LEADER = false, true
function IsInGroup() return INGROUP end
function UnitIsGroupLeader() return LEADER end
BGSTATUS = "none"
function GetBattlefieldStatus(i) if i == 1 then return BGSTATUS end return "none" end
function GetMaxBattlefieldID() return 2 end
SUMMON_LEFT = 0
C_SummonInfo = { GetSummonConfirmTimeLeft = function() return SUMMON_LEFT end, GetSummonConfirmSummoner = function() return "Bram" end,
  ConfirmSummon = function() SUMMONED = SUMMONED + 1; SUMMON_LEFT = 0 end }
function PlayerCanTeleport() return true end
DELAY, OFFERER = 0, nil
function GetCorpseRecoveryDelay() return DELAY end
function ResurrectGetOfferer() return OFFERER end
function AcceptResurrect() RESSED = RESSED + 1 end
INSTANCE = "none"
function IsInInstance() return INSTANCE ~= "none", INSTANCE end
PARTYNAMES, FIGHTING = {}, {}
local un = UnitName
function UnitName(u) if PARTYNAMES[u] then return PARTYNAMES[u] end return un(u) end
function UnitAffectingCombat(u) if FIGHTING[u] then return true end return INFIGHT or COMBAT or false end
function GetNumSubgroupMembers() local n = 0 for _ in pairs(PARTYNAMES) do n = n + 1 end return n end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end')
def said(): return str(ev('PRINTS[#PRINTS] or ""'))
def invite(name, guid="", tank=False):
    ex('fire("PARTY_INVITE_REQUEST", "%s", %s, false, false, false, false, false, "%s", false)' % (name, "true" if tank else "false", guid))
def whisper(msg, name, guid=""):
    ex('fire("CHAT_MSG_WHISPER", "%s", "%s", "", "", "%s", "", 0, 0, "", 0, 1, "%s")' % (msg, name, name, guid))

check(ev('NS.Auto ~= nil'), "Auto accept is loaded")
# ---- all off until turned on
invite("Kari", "Player-1-0002")
whisper("inv", "Kari", "Player-1-0002")
ex('SUMMON_LEFT = 60; fire("CONFIRM_SUMMON"); fire("RESURRECT_REQUEST", "Bram")')
check(ev('ACCEPTED') == 0 and ev('#INVITED') == 0 and ev('SUMMONED') == 0 and ev('RESSED') == 0 and not ev('NS.Auto.Any()'),
      "a new install: nothing taken, nobody invited (each part off)")
ex('SUMMON_LEFT = 0')

# ---- invites to you
ex('NS.db.autoInvite = true')
invite("Kari", "Player-1-0002")
check(ev('ACCEPTED') == 1 and said() == "Invite from Kari accepted.", "a friend's invite: taken, and said (%s)" % said())
check(ev('#HIDDEN') == 0, "…its window stays until you're in (the game's Hide would decline it)")
ex('INGROUP = true; fire("GROUP_ROSTER_UPDATE")')
check(ev('HIDDEN[1]') == "PARTY_INVITE", "…in the group: the game's invite window goes")
ex('INGROUP = false; HIDDEN = {}; fire("GROUP_ROSTER_UPDATE")')
check(ev('#HIDDEN') == 0, "…once: a later group change leaves the game's windows alone")
invite("Bram", "Player-1-0003")
check(ev('ACCEPTED') == 2, "a guildmate's invite: taken")
invite("Lena")
check(ev('ACCEPTED') == 3, "a friend by name only (no GUID from the game): taken")
invite("Stranger", "Player-1-0099")
check(ev('ACCEPTED') == 3, "a stranger's invite: left to you")
invite("Kari", "Player-1-0002", tank=True)
check(ev('ACCEPTED') == 3, "an invite with a role to pick: the game's own window")
ex('NS.SetAvoid("Kari", true)')
invite("Kari", "Player-1-0002")
check(ev('ACCEPTED') == 3, "a friend on your Avoid list: never taken")
ex('NS.SetAvoid("Kari", false)')
ex('BGSTATUS = "queued"')
invite("Kari", "Player-1-0002")
check(ev('ACCEPTED') == 3 and "queue" in said(), "in a battleground queue: left to you, and said why (%s)" % said())
ex('BGSTATUS = "none"; WillAcceptInviteRemoveQueues = function() return true end')
invite("Kari", "Player-1-0002")
check(ev('ACCEPTED') == 3, "the game says the invite drops a queue: left to you")
ex('WillAcceptInviteRemoveQueues = nil')
invite("Kari", "Player-1-0002")
check(ev('ACCEPTED') == 4, "out of the queue again: taken")

# ---- your word in a whisper
whisper("inv", "Kari", "Player-1-0002")
check(ev('#INVITED') == 0, "Invite on a word off: nobody invited")
ex('NS.db.autoInvWord = true')
whisper("inv", "Kari", "Player-1-0002")
check(ev('#INVITED') == 1 and ev('INVITED[1]') == "Kari" and "Kari" in said() and "inv" in said(),
      "a friend whispers inv: invited, and said (%s)" % said())
whisper("inv", "Kari", "Player-1-0002")
check(ev('#INVITED') == 1, "…asked again at once: one invite in 10 seconds")
whisper("Inv pls", "Bram", "Player-1-0003")
check(ev('#INVITED') == 2, "a guildmate: \"Inv pls\" works (any case, more words after it)")
whisper("invite me?", "Lena")
whisper("can you inv", "Lena")
check(ev('#INVITED') == 2, "the word inside another word or later in the line: nothing")
whisper("inv?", "Lena")
check(ev('#INVITED') == 3, "\"inv?\": invited")
whisper("inv", "Stranger", "Player-1-0099")
check(ev('#INVITED') == 3, "a stranger whispers inv: nothing")
ex('C_BattleNet.GetGameAccountInfoByGUID = function(g) if g == "Player-1-0042" then return { characterName = "Tovald" } end end')
whisper("inv", "Tovald", "Player-1-0042")
check(ev('#INVITED') == 4, "a Battle.net friend's character whispers inv: invited")
ex('fire("CHAT_MSG_BN_WHISPER", "inv", "Toma", "", "", "", "", 0, 0, "", 0, 1, "", 7)')
check(ev('BNINVITED[1]') == 70, "a Battle.net whisper: invited through Battle.net")
ex('tick(11); INGROUP = true; LEADER = false')
whisper("inv", "Kari", "Player-1-0002")
check(ev('#INVITED') == 4 and "leader" in said(), "in a group you don't lead: no invite, and said (%s)" % said())
ex('INGROUP = false; LEADER = true; tick(11)')
# your own word, from its box on the settings page
ex('NS.OpenWindow("auto"); local b = WatchXAutoOptions.wordBox; b:SetText("  Raid1 "); b:GetScript("OnEnterPressed")(b)')
check(ev('NS.db.autoWord') == "Raid1" and ev('WatchXAutoOptions.wordBox:GetText()') == "Raid1", "your own word from the settings: kept (%s)" % ev('NS.db.autoWord'))
whisper("inv", "Kari", "Player-1-0002")
check(ev('#INVITED') == 4, "…then inv does nothing")
whisper("RAID1", "Kari", "Player-1-0002")
check(ev('#INVITED') == 5, "…and your word invites")
ex('local b = WatchXAutoOptions.wordBox; b:SetText(""); b:GetScript("OnEnterPressed")(b)')
check(ev('NS.db.autoWord') is None and ev('WatchXAutoOptions.wordBox:GetText()') == "inv", "an empty box: back to inv")

# ---- summons
ex('NS.db.autoSummon = true; INFIGHT = true; SUMMON_LEFT = 60; fire("CONFIRM_SUMMON")')
check(ev('SUMMONED') == 0, "a summon in a fight: not yet")
ex('tick(2.5)')
check(ev('SUMMONED') == 0, "…still fighting: waits")
ex('INFIGHT = false; tick(1.2)')
check(ev('SUMMONED') == 1 and said() == "Summon from Bram accepted." and ev('HIDDEN[#HIDDEN]') == "CONFIRM_SUMMON",
      "…the fight over: taken, its window closed, and said (%s)" % said())
ex('INFIGHT = true; SUMMON_LEFT = 60; fire("CONFIRM_SUMMON"); tick(1.5); SUMMON_LEFT = 0; tick(1.5); INFIGHT = false; tick(3)')
check(ev('SUMMONED') == 1, "a summon that ran out (or was declined) in the fight: not taken after")
ex('SUMMON_LEFT = 60; fire("CONFIRM_SUMMON")')
check(ev('SUMMONED') == 2, "out of a fight: taken at once")

# ---- resurrection
ex('NS.db.autoRes = true; fire("RESURRECT_REQUEST", "Bram")')
check(ev('RESSED') == 1 and said() == "Resurrection from Bram accepted.", "a res: taken, and said (%s)" % said())
ex('DELAY = 5; OFFERER = "Bram"; fire("RESURRECT_REQUEST", "Bram")')
check(ev('RESSED') == 1, "the game's own wait first (its Accept greyed out)")
ex('tick(3); DELAY = 0; tick(2.5)')
check(ev('RESSED') == 2, "…then taken")
ex('DELAY = 5; fire("RESURRECT_REQUEST", "Bram"); OFFERER = nil; tick(3); DELAY = 0; tick(2.5); OFFERER = "Bram"')
check(ev('RESSED') == 2, "…a res that went away while waiting: not taken")
ex('INSTANCE = "pvp"; fire("RESURRECT_REQUEST", "Bram")')
check(ev('RESSED') == 3, "in a battleground: taken (on unless you turn it off)")
ex('NS.db.autoResBG = false; fire("RESURRECT_REQUEST", "Bram")')
check(ev('RESSED') == 3, "…in battlegrounds too off: left to you")
ex('INSTANCE = "none"; PARTYNAMES.party1 = "Bram"; FIGHTING.party1 = true; fire("RESURRECT_REQUEST", "Bram")')
check(ev('RESSED') == 4, "the one who res you in a fight: taken (on unless you turn it off)")
ex('NS.db.autoResFight = false; fire("RESURRECT_REQUEST", "Bram")')
check(ev('RESSED') == 4, "…in a fight too off: left to you")
ex('FIGHTING.party1 = nil; fire("RESURRECT_REQUEST", "Bram")')
check(ev('RESSED') == 5, "…out of the fight: taken")

# ---- the settings: the page, the first page's switch (all four), the guide's ticks
ex('NS.OpenWindow("auto")')
check(ev('WatchXAutoOptions:IsShown()'), "Settings > Auto accept opens")
ex('NS.Auto.SetAll(false)')
check(not ev('NS.Auto.Any()') and ev('NS.db.autoResFight') == False, "the first page's switch off: all four off, the res choices kept")
ex('NS.Auto.SetAll(true)')
check(ev('NS.db.autoInvite and NS.db.autoInvWord and NS.db.autoSummon and NS.db.autoRes') == True, "…on: all four on")
titles = [str(ev('NS.WizardPages()[%d].title' % i)) for i in range(1, int(ev('#NS.WizardPages()')) + 1)]
check("Invites, summons and res" in titles, "a page of its own in the setup guide")
src = open(__file__.replace("tests/autoaccept_test.py", "WhatsNew.lua"), encoding="utf-8").read()
check('"Auto accept"' in src, "a line in What's new")
check(not errors(ev), "no errors (%s)" % errors(ev)[:3])
if fails:
    print("%d FAILED" % len(fails)); raise SystemExit(1)
print("all auto accept checks passed")
