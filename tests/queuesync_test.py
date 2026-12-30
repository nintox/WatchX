# The pop, checked with your guild: the game gives no number for a game, but groups that pop into the same game get
# their invite in the same second. When your queue pops WatchX tells guildmates who run it (a hidden addon message,
# once per pop) and shows under the invite who popped with you (green), or who popped a little before or after (orange,
# another game). Its own message coming back is not a guildmate. /wx queue check says all the game tells.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
STATUS = { "none", "none", "none" }
EXP = 85
GetBattlefieldStatus = function(i) return STATUS[i], STATUS[i] ~= "none" and "Warsong Gulch" or "", 10, 0 end
GetBattlefieldPortExpiration = function(i) return EXP end
GetMaxBattlefieldID = function() return 3 end
SENT = {}
C_ChatInfo.SendAddonMessage = function(p, t, c) if p == "WatchXQ" then SENT[#SENT + 1] = t .. "@" .. c end end
PREFIXES = {}
C_ChatInfo.RegisterAddonMessagePrefix = function(p) PREFIXES[p] = true; return true end
IsInGuild = function() return true end
PVPReadyDialog = CreateFrame("Frame", "PVPReadyDialog", UIParent); PVPReadyDialog:Show()   -- (the game's invite: the bar sits under it)
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def line(): return ev('WatchXBGInvite.sync:IsShown() and ((WatchXBGInvite.sync.text:GetText() or "") .. "\\n" .. (WatchXBGInvite.sync.text2:GetText() or "")) or ""').strip()
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end')

# your queue pops: your guild hears it, once
ex('STATUS[1] = "confirm"; fire("UPDATE_BATTLEFIELD_STATUS"); tick(1)')
sent = list(ev('SENT').values())
check(sent == ["POP;Warsong Gulch;85.0@GUILD"], "your queue pops: your guild hears it, once (%s)" % sent)
check(line() == "", "nobody heard from yet: no line under the bar")
# your own message back: not a guildmate
ex('fire("CHAT_MSG_ADDON", "WatchXQ", "POP;Warsong Gulch;85.0", "GUILD", "Rikerud"); tick(0.3)')
check(line() == "", "your own message coming back: nobody")
# a guildmate popped the same second: green
ex('fire("CHAT_MSG_ADDON", "WatchXQ", "POP;Warsong Gulch;84.2", "GUILD", "Kari-Stormhelm"); tick(0.3)')
check(line() == "|cff40ff40Same pop as Kari|r", "a guildmate who popped the same second: same pop, green (%s)" % line())
ex('fire("CHAT_MSG_ADDON", "WatchXQ", "POP;Warsong Gulch;83.9", "GUILD", "Ola-Brenn"); tick(0.3)')
check(line() == "|cff40ff40Same pop as Kari and Ola|r", "…two of them (%s)" % line())
# another battleground's pop: not counted
ex('fire("CHAT_MSG_ADDON", "WatchXQ", "POP;Arathi Basin;84.0", "GUILD", "Per-Lund"); tick(0.3)')
check("Per" not in line(), "one who popped for another battleground: not counted")
# the pop gone, a new one: told again
ex('STATUS[1] = "none"; fire("UPDATE_BATTLEFIELD_STATUS"); tick(0.5); SENT = {}; NS.Queue.guild = {}')
ex('STATUS[1] = "confirm"; EXP = 90; fire("UPDATE_BATTLEFIELD_STATUS"); tick(1)')
check(len(list(ev('SENT').values())) == 1, "a new pop: told again")
# a guildmate 14 seconds before you: another game, orange
ex('fire("CHAT_MSG_ADDON", "WatchXQ", "POP;Warsong Gulch;75.0", "GUILD", "Kari-Stormhelm"); tick(0.3)')
check(line() in ("|cffffa040Kari popped 14s before you, another game|r", "|cffffa040Kari popped 15s before you, another game|r"), "one who popped 14 seconds before you: another game, orange (%s)" % line())
# /wx queue check
ex('fire("CHAT_MSG_ADDON", "WatchXQ", "POP;Warsong Gulch;75.0", "GUILD", "Kari-Stormhelm"); NS.QueueCheck()')
said = " ".join(ev('PRINTS').values())
check("Queue 1 says confirm, Warsong Gulch, 10, 0." in said and "Pops heard from your guild: Kari (Warsong Gulch, 0s ago)." in said,
      "/wx queue check: what the game tells about the queue, and the pops heard (%s)" % said[:200])
ex('PRINTS = {}; STATUS[1] = "none"; NS.QueueCheck()')
check("You're in no queue now." in " ".join(ev('PRINTS').values()), "…in no queue: says so")
ex('PRINTS = {}; SlashCmdList.WATCHX("queue check")')
check(len(list(ev('PRINTS').values())) > 0, "…the command runs it")
# switched off: nothing sent, no line
ex('NS.db.bgQueueSync = false; SENT = {}; STATUS[1] = "confirm"; fire("UPDATE_BATTLEFIELD_STATUS"); tick(1)')
ex('fire("CHAT_MSG_ADDON", "WatchXQ", "POP;Warsong Gulch;90.0", "GUILD", "Kari-Stormhelm"); tick(0.3)')
check(len(list(ev('SENT').values())) == 0 and line() == "", "switched off: nothing sent, no line")
ex('NS.db.bgQueueSync = nil')
check(ev('PREFIXES["WatchXQ"] == true'), "its message prefix is registered")
# the example shows the line
ex('STATUS[1] = "none"; fire("UPDATE_BATTLEFIELD_STATUS"); NS.QueueTest(); tick(0.5)')
check(line().endswith("|cff40ff40Same pop as Kari and Ola|r"), "/wx queue: the example shows the line too")

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('check("Check the pop with your guild", "Shows under the invite who in your guild popped with you"' in ui, "its switch in Settings > Battlegrounds")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("Check the pop with your guild"' in sg and "who in your guild popped with you" in sg, "the setup guide: its tick, its line")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.16"')[0]
check('"Check the pop with your guild"' in news, "What's new under 2.52.17")
check("/wx queue check" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("queue check with the guild:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
