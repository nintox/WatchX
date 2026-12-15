# Tell your group > Friends list…: Battle.net friends in WoW are in it too (by their character, Name-Realm on another
# realm, the BattleTag after), ones not in WoW aren't, and a list that was empty because the game didn't have the
# friends yet comes again once it does.
import sys
from harness import load, errors

STUBS = r'''
FRIENDS = {}
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end,
  GetFriendInfo = function(n) for _, f in ipairs(FRIENDS) do if f.name == n then return f end end end, ShowFriends = function() end }
BNFRIENDS = {
  { battleTag = "Kari#2211", bnetAccountID = 7, gameAccountInfo = { isOnline = true, clientProgram = "WoW",
    characterName = "Tovald", realmName = "Forever", characterLevel = 80, className = "Warrior", gameAccountID = 70 } },
  { battleTag = "Bram#1044", bnetAccountID = 8, gameAccountInfo = { isOnline = true, clientProgram = "WoW",
    characterName = "Stein", realmName = "Silver Hand", characterLevel = 70, className = "Mage", gameAccountID = 80 } },
  { battleTag = "Ola#9001", bnetAccountID = 9, gameAccountInfo = { isOnline = true, clientProgram = "App" } },
  { battleTag = "Siri#5005", bnetAccountID = 10, gameAccountInfo = { isOnline = false } },
}
BNGetNumFriends = function() return #BNFRIENDS end
C_BattleNet = { GetFriendAccountInfo = function(i) return BNFRIENDS[i] end }
BNET_CLIENT_WOW = "WoW"
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.db.shareFriendNames = {}; NS.OpenWindow("enemies"); tick(0.5)')
ex('for _, f in ipairs(FRAMES) do if f.GetText and f:GetText() == "Friends list…" then PICK = f end end')
check(ev('PICK ~= nil'), "Settings > Enemies list: 'Friends list…' beside the names")
ROWS = '(function() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = b:GetText() end end return t end)()'
ex('PICK:GetScript("OnClick")(PICK)')
rows = list(ev(ROWS).values())
check(len(rows) == 2, "the two in WoW (%d): %s" % (len(rows), " | ".join(r[:60] for r in rows)))
txt = " | ".join(rows)
check(any("Tovald" in r and "Kari" in r for r in rows), "a Battle.net friend by their character, the BattleTag after")
check(any("Stein-SilverHand" in r for r in rows), "another realm: Name-Realm, as a whisper needs it")
check("Ola" not in txt and "Siri" not in txt, "not in WoW: not in it (no character to whisper)")
cc = ev('RAID_CLASS_COLORS.WARRIOR.colorStr')
check(any(("|c%sTovald" % cc) in r for r in rows), "in their class colour")
ex('for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() and b:GetText():find("Stein") then b:GetScript("OnClick")(b) break end end')
check(ev('table.concat(NS.db.shareFriendNames, ",")') == "Stein-SilverHand", "a click puts them in (%s)" % ev('table.concat(NS.db.shareFriendNames, ",")'))
ex('PICK:GetScript("OnClick")(PICK)')   # (closes it)

# nobody in WoW: it says so, not "empty"
ex('BNFRIENDS = { BNFRIENDS[3], BNFRIENDS[4] }; PICK:GetScript("OnClick")(PICK)')
rows = list(ev(ROWS).values())
check(len(rows) == 1 and "in WoW right now" in rows[0], "friends but none in WoW: says that (%s)" % (rows[0][:60] if rows else ""))
ex('PICK:GetScript("OnClick")(PICK)')

# the game hasn't got them yet: empty, then once it has, the list again
ex('BNFRIENDS = {}; FRIENDS = {}; PICK:GetScript("OnClick")(PICK)')
rows = list(ev(ROWS).values())
check(len(rows) == 1 and "friends list is empty" in rows[0], "nothing yet: empty")
ex('FRIENDS = { { name = "Ann", connected = true, level = 60, className = "PRIEST" } }; fire("FRIENDLIST_UPDATE")')
rows = list(ev(ROWS).values())
check(ev('WatchXMenu:IsShown()') and any("Ann" in r for r in rows), "the friends come: the list again, with them")
ex('FRIENDS[2] = { name = "Bo", connected = true, level = 60, className = "MAGE" }; fire("FRIENDLIST_UPDATE")')
rows = list(ev(ROWS).values())
check(not any("Bo" in r for r in rows), "once it has them it stays put (no new list each time one comes on)")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("friends bn:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
