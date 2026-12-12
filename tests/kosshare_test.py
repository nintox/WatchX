# KOS shared with guild and friends: yours go out (and again when someone says hello), theirs come in marked who
# from; one you take off stays off; one they take off goes off; settings; the game's right-click menu (Avoid, KOS).
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAID = {}
C_ChatInfo.SendAddonMessage = function(p, msg, chan, to) table.insert(SAID, chan .. "|" .. msg) end
IsInGuild = function() return true end
function now() return time() end
function hear(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "GUILD", from) end
function sent(s) local n = 0 for _, m in ipairs(SAID) do if m:find(s, 1, true) then n = n + 1 end end return n end
CL = {}; local oP = NS.Print; NS.Print = function(m) CL[#CL + 1] = tostring(m) end
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) CL[#CL + 1] = tostring(m) return oAdd(self, m) end
function chat(s) for _, m in ipairs(CL) do if m:find(s, 1, true) then return true end end return false end
''')
# yours go out
ex('SAID = {}; NS.EnemyRecord("Grim-Hex", "Grim Hex"); NS.SetKOS("Grim-Hex", true); tick(2)')
check(ev('sent("GUILD|W1~K~Grim-Hex~Grim Hex~")') == 1, "your KOS goes to the guild")
ex('SAID = {}; NS.SetKOS("Grim-Hex", false); tick(2)')
check(ev('sent("~U~Grim-Hex~")') == 1, "taken off: that goes out too")
# theirs come in
ex('hear("Kari-Berg", "K", "Bram-Stone", "Bram Stone", "WARRIOR", "Kari-Berg", now(), "camps the flight path"); tick(7)')
check(ev('NS.db.enemies["Bram-Stone"] and NS.db.enemies["Bram-Stone"].kos == true'), "theirs: KOS for you too")
check(ev('NS.db.enemies["Bram-Stone"].kosFrom') == "Kari-Berg", "marked who from")
check(ev('NS.IsKOS("Bram-Stone")'), "counts as KOS everywhere (nameplates, alerts)")
check(ev('chat("You got 1 new |cffff3030KOS|r player from Kari Berg")'), "one line in chat")
check(ev('NS.db.enemies["Bram-Stone"].note') == "camps the flight path", "their note, when you have none")
# you take theirs off: stays off, not sent out
ex('SAID = {}; NS.SetKOS("Bram-Stone", false); tick(2)')
check(ev('sent("~U~")') == 0, "taking off someone else's: nothing sent")
ex('hear("Kari-Berg", "K", "Bram-Stone", "Bram Stone", "WARRIOR", "Kari-Berg", now() - 5, ""); tick(2)')
check(ev('not NS.db.enemies["Bram-Stone"].kos'), "it doesn't come back")
# they take theirs off
ex('hear("Kari-Berg", "K", "Tor-Lund", "Tor Lund", "ROGUE", "Kari-Berg", now() - 100, "", "58", "Undead", "Night Talons"); tick(2)')
check(ev('NS.db.enemies["Tor-Lund"].level') == 58 and ev('NS.db.enemies["Tor-Lund"].race') == "Undead" and ev('NS.db.enemies["Tor-Lund"].guild') == "Night Talons",
      "a shared KOS with what they know of them: level 58, Undead, <Night Talons> (not '?? Rogue')")
# one you have already, sent again with what they know now: taken (it got none of it before – "Shaman", no level)
ex('NS.db.enemies["Tor-Lund"].level, NS.db.enemies["Tor-Lund"].guild = nil, nil; hear("Kari-Berg", "K", "Tor-Lund", "Tor Lund", "ROGUE", "Kari-Berg", now() - 100, "", "59", "", "Iron Pact"); tick(2)')
check(ev('NS.db.enemies["Tor-Lund"].level') == 59 and ev('NS.db.enemies["Tor-Lund"].guild') == "Iron Pact", "a KOS you had already, sent again: its level and guild taken all the same")
check(ev('NS.db.enemies["Tor-Lund"].kos == true'), "another of Kari's")
ex('hear("Ola-Nord", "U", "Tor-Lund", "Ola-Nord", now()); tick(1)')
check(ev('NS.db.enemies["Tor-Lund"].kos == true'), "someone else can't take Kari's off")
ex('hear("Kari-Berg", "U", "Tor-Lund", "Kari-Berg", now()); tick(1)')
check(ev('not NS.db.enemies["Tor-Lund"].kos'), "Kari takes it off: off for you too")
# yours aren't taken over by theirs
ex('NS.EnemyRecord("Zed-Fox", "Zed Fox"); NS.SetKOS("Zed-Fox", true); hear("Kari-Berg", "K", "Zed-Fox", "Zed Fox", "MAGE", "Kari-Berg", now() + 10, ""); tick(1)')
check(ev('NS.db.enemies["Zed-Fox"].kosFrom == nil'), "yours stay yours")
# hello: your own KOS (not others') go out again
ex('NS.db.enemies["Old-Foe"] = { name = "Old Foe", kos = true, seen = 1, kills = 0, deaths = 0 }; SAID = {}; hear("Lise-Dal", "H", "123"); tick(75, 0.5)')
check(ev('sent("~K~Old-Foe~")') >= 1 and ev('sent("~K~Bram-Stone~")') == 0 and ev('sent("~K~Tor-Lund~")') == 0, "someone says hello: your own KOS go out (from before sharing too), not others'")
# logging in: your own list goes to those already online too (before, only to whoever logged in after you)
ex('SAID = {}; fire("PLAYER_LOGIN"); tick(25, 0.5)')
check(ev('sent("~H~")') >= 1, "logging in: hello")
check(ev('sent("~K~Zed-Fox~")') >= 1 and ev('sent("~K~Old-Foe~")') >= 1, "logging in: your own KOS go out at once, nobody needs to log in after you")
# a hello right after: not skipped – the list again once the minute's up
ex('SAID = {}; hear("Ny-Mann", "H", "555"); tick(10, 0.5)')
n_early = ev('sent("~K~Zed-Fox~")')
ex('tick(70, 0.5)')
check(ev('sent("~K~Zed-Fox~")') >= 1, "someone logs in a moment after you: they get your list a minute later, not never (early %d)" % n_early)
# /wx kos: what went and came, and why some wasn't taken
ex('IsFriend_Names = {}; hear2 = function(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "WHISPER", from) end')
ex('hear2("Stranger-Dude", "K", "Mox-Ree", "Mox Ree", "MAGE", "Stranger-Dude", now(), ""); tick(1)')
check(ev('NS.db.enemies["Mox-Ree"] == nil'), "a whisper from someone not on your friends list: not taken")
ex('hear("Kari-Berg", "K", "Fin-Dor", "Fin Dor", "MAGE", "Kari-Berg", now(), ""); tick(1)')
ex('CL = {}; SlashCmdList["WATCHX"]("kos")')
out = "\n".join(str(ev('CL[%d]' % i)) for i in range(1, int(ev('#CL')) + 1))
print("    " + out.replace("\n", "\n    "))
check("KOS sharing" in out and "goes to your guild" in out, "/wx kos: the settings and where it goes")
check("KOS players of your own" in out and "went out this session" in out, "/wx kos: your own, how many sent")
check("KOS from Kari Berg:" in out and "new" in out, "/wx kos: what came from whom")
check("Stranger Dude" in out and "not on your friends list" in out, "/wx kos: why one wasn't taken")
ex('SAID = {}; CL = {}; SlashCmdList["WATCHX"]("kos send"); tick(30, 0.5)')
check(ev('sent("~K~Zed-Fox~")') >= 1 and ev('chat("Sending your")'), "/wx kos send: your list out now")
# settings: take off / share off
ex('NS.db.kosTake = false; hear("Kari-Berg", "K", "New-One", "New One", "MAGE", "Kari-Berg", now(), ""); tick(1)')
check(ev('NS.db.enemies["New-One"] == nil'), "'Take KOS from them' off: nothing taken")
ex('NS.db.kosTake = nil; NS.db.kosShare = false; SAID = {}; NS.EnemyRecord("Pip-Ash", "Pip Ash"); NS.SetKOS("Pip-Ash", true); tick(2)')
check(ev('sent("~K~Pip-Ash~")') == 0, "'Share my KOS list' off: nothing sent")
ex('NS.db.kosShare = nil; NS.db.kosGuild = false; hear("Kari-Berg", "K", "Guild-One", "Guild One", "MAGE", "Kari-Berg", now(), ""); tick(1)')
check(ev('NS.db.enemies["Guild-One"] == nil'), "guild off: nothing from the guild")
ex('NS.db.kosGuild = nil')
# a flood is dropped
ex('for i = 1, 120 do hear("Spam-Mer", "K", "Aa" .. string.char(97 + i % 26) .. string.char(97 + math.floor(i / 26)), "X", "MAGE", "Spam-Mer", now(), "") end')
n = ev('(function() local n = 0 for k, r in pairs(NS.db.enemies) do if r.kosFrom == "Spam-Mer" then n = n + 1 end end return n end)()')
check(n <= 90, "a flood from one sender: at most 90 a minute taken: " + str(n))
# a long KOS list, hellos a minute apart: sent by a timer (nothing each frame), the same one not put in twice
ex(r'''
for i = 1, 120 do local k = "Foe" .. i .. "-X"; NS.EnemyRecord(k, "Foe" .. i .. " X"); NS.SetKOS(k, true) end
tick(200, 0.5); SAID = {}
function busy() local n = 0 for f in pairs(ONUPDATE) do if f.IsShown and f:IsShown() then n = n + 1 end end return n end
B0 = busy(); hear("Ola-Berg", "H", "111", "2.52.6"); tick(20, 0.5); B1 = busy(); tick(45, 0.5)
hear("Kari-Berg", "H", "222", "2.52.6"); tick(400, 0.5)
''')
check(ev('B1') == ev('B0'), "KOS going out: nothing running each frame while it does")
check(0 < ev('sent("~K~")') < 220, "…a second hello while the list still goes out: what's waiting not put in again (%s)" % ev('sent("~K~")'))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("kos share:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
