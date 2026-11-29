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
check(ev('chat("KOS|r from Kari Berg: 1 player")'), "one line in chat")
check(ev('NS.db.enemies["Bram-Stone"].note') == "camps the flight path", "their note, when you have none")
# you take theirs off: stays off, not sent out
ex('SAID = {}; NS.SetKOS("Bram-Stone", false); tick(2)')
check(ev('sent("~U~")') == 0, "taking off someone else's: nothing sent")
ex('hear("Kari-Berg", "K", "Bram-Stone", "Bram Stone", "WARRIOR", "Kari-Berg", now() - 5, ""); tick(2)')
check(ev('not NS.db.enemies["Bram-Stone"].kos'), "it doesn't come back")
# they take theirs off
ex('hear("Kari-Berg", "K", "Tor-Lund", "Tor Lund", "ROGUE", "Kari-Berg", now() - 100, ""); tick(2)')
check(ev('NS.db.enemies["Tor-Lund"].kos == true'), "another of Kari's")
ex('hear("Ola-Nord", "U", "Tor-Lund", "Ola-Nord", now()); tick(1)')
check(ev('NS.db.enemies["Tor-Lund"].kos == true'), "someone else can't take Kari's off")
ex('hear("Kari-Berg", "U", "Tor-Lund", "Kari-Berg", now()); tick(1)')
check(ev('not NS.db.enemies["Tor-Lund"].kos'), "Kari takes it off: off for you too")
# yours aren't taken over by theirs
ex('NS.EnemyRecord("Zed-Fox", "Zed Fox"); NS.SetKOS("Zed-Fox", true); hear("Kari-Berg", "K", "Zed-Fox", "Zed Fox", "MAGE", "Kari-Berg", now() + 10, ""); tick(1)')
check(ev('NS.db.enemies["Zed-Fox"].kosFrom == nil'), "yours stay yours")
# hello: your own KOS (not others') go out again
ex('NS.db.enemies["Old-Foe"] = { name = "Old Foe", kos = true, seen = 1, kills = 0, deaths = 0 }; SAID = {}; hear("Lise-Dal", "H", "123"); tick(10)')
check(ev('sent("~K~Old-Foe~")') >= 1 and ev('sent("~K~Bram-Stone~")') == 0 and ev('sent("~K~Tor-Lund~")') == 0, "someone says hello: your own KOS go out (from before sharing too), not others'")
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
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("kos share:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
