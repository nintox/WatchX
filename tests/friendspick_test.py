# Tell your group > Friends to whisper: picked from your friends list ('Friends list…' beside the names) – a click puts
# a friend in (ticked) or takes them out, the list opens again to pick more; online first (by name), in their class colour.
import sys
from harness import load, errors

STUBS = r'''
FRIENDS = {
  { name = "Supeboe", connected = true, level = 60, className = "MAGE" },
  { name = "Ann", connected = false, level = 42, className = "PRIEST" },
  { name = "Bob-Otherrealm", connected = true, level = 58, className = "ROGUE" },
}
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end,
  GetFriendInfo = function(n) for _, f in ipairs(FRIENDS) do if f.name == n then return f end end end, ShowFriends = function() end }
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.db.shareFriendNames = { "Supeboe" }; NS.OpenWindow("enemies"); tick(0.5)')
ex('for _, f in ipairs(FRAMES) do if f.GetText and f:GetText() == "Friends list…" then PICK = f end end')
check(ev('PICK ~= nil'), "Settings > Enemies list: 'Friends list…' beside the names")
ex('PICK:GetScript("OnClick")(PICK)')
check(ev('WatchXMenu ~= nil and WatchXMenu:IsShown() and WatchXMenu.anchor == PICK'), "a click: your friends list")
ROWS = '(function() local t = {} for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() then t[#t + 1] = b:GetText() end end return t end)()'
rows = list(ev(ROWS).values())
check(len(rows) == 3, "every friend in it (%d)" % len(rows))
check("Bob-Otherrealm" in rows[0] and "ReadyCheck" not in rows[0], "online first, by name, not ticked: " + rows[0][:70])
check("Supeboe" in rows[1] and "ReadyCheck-Ready" in rows[1], "another online, the one you whisper ticked")
check("Ann" in rows[2] and "|cff808080Ann" in rows[2], "the offline ones after, greyed")
# a click on Bob: in; the list comes again, Bob ticked
ex('for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() and b:GetText():find("Bob") then b:GetScript("OnClick")(b) break end end')
check(ev('table.concat(NS.db.shareFriendNames, ",")') == "Supeboe,Bob-Otherrealm", "a click: put in (%s)" % ev('table.concat(NS.db.shareFriendNames, ",")'))
check(ev('WatchXMenu:IsShown()'), "the list opens again, to pick more")
rows = list(ev(ROWS).values())
check("Bob-Otherrealm" in rows[0] and "ReadyCheck-Ready" in rows[0], "Bob ticked now")
check(ev('WatchXShareFriends:GetText()') == "Supeboe, Bob-Otherrealm", "the names box shows it (%s)" % ev('WatchXShareFriends:GetText()'))
# again on Supeboe: out
ex('for _, b in ipairs(WatchXMenu.buttons) do if b:IsShown() and b:GetText():find("Supeboe") then b:GetScript("OnClick")(b) break end end')
check(ev('table.concat(NS.db.shareFriendNames, ",")') == "Bob-Otherrealm", "a click on a ticked one: taken out")
# the button again: closes it
ex('PICK:GetScript("OnClick")(PICK)')
check(not ev('WatchXMenu:IsShown()'), "the button again: the list closes")
# no friends: says so
ex('FRIENDS = {}; PICK:GetScript("OnClick")(PICK)')
rows = list(ev(ROWS).values())
check(len(rows) == 1 and "friends list is empty" in rows[0], "no friends: it says where to add them")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("friends pick:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
