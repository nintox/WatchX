# Invite timer: your battleground's queue pops, and a small bar right under the game's invite says how long you have
# left to enter (white, gold at 30 seconds, red at 10, a line under it that runs out). The game says it in whole
# seconds (GetBattlefieldPortExpiration): ours runs down smoothly between them. Two invites: the one that runs out
# first. Fixed under the invite and as wide as it: the invite hidden, the bar goes with it. Not in Unlock bars, never
# moved. Its ticker only while an invite is open.
# /wx queue tests it, and it's a switch in Settings > Battlegrounds and in the setup guide.
import re
import sys
from harness import load, errors, ROOT

lua, ex, ev = load('''
QUEUE = {}   -- [i] = { status, name, ends }; MS: the client says milliseconds
function GetMaxBattlefieldID() return 3 end
function GetBattlefieldStatus(i) local q = QUEUE[i]; if q then return q.status, q.name end return "none" end
function GetBattlefieldPortExpiration(i)
    local q = QUEUE[i]
    if not (q and q.status == "confirm") then return 0 end
    if q.secret then return q.secret end
    local s = math.max(0, math.floor(q.ends - GetTime()))
    return MS and s * 1000 or s
end
for n = 1, 4 do local p = CreateFrame("Frame", "StaticPopup" .. n, UIParent); p:Hide() end
function POP(n, i) local p = _G["StaticPopup" .. n]; p.which = "CONFIRM_BATTLEFIELD_ENTRY"; p.data = i; p:Show() end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

def shown(): return bool(ev('WatchXBGInvite ~= nil and WatchXBGInvite:IsShown()'))
def ticking(): return bool(ev('NS.Queue.Ticking()'))
def text(): return ev('((WatchXBGInvite.text:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))')
def right(): return ev('((WatchXBGInvite.right:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))')
def colour(): return ev('WatchXBGInvite.text:GetText():sub(5, 10)')
def anchor(): return ev('(function() local p, rel, rp = WatchXBGInvite:GetPoint(1) return p .. " " .. ((rel and rel.GetName and rel:GetName()) or "?") .. " " .. tostring(rp) end)()')
def part(): return ev('WatchXBGInvite.line:GetWidth() / (WatchXBGInvite:GetWidth() - 10)')
def pop(): ex('fire("UPDATE_BATTLEFIELD_STATUS"); tick(0.3)')

# nothing queued, or waiting in the queue: no bar, no ticker
ex('fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(not shown() and not ticking(), "no queue: no bar, no ticker")
ex('QUEUE[1] = { status = "queued", name = "Arathi Basin" }'); pop()
check(not shown() and not ticking(), "waiting in the queue: nothing yet")

# it pops: 1:25 to enter, right under the game's invite, white, its line full
ex('PHONED = {}; NS.Phone = function(kind, subject, text) PHONED[#PHONED + 1] = { kind, subject, text } end')
ex('QUEUE[1] = { status = "confirm", name = "Arathi Basin", ends = GetTime() + 85.5 }; POP(1, 1)'); pop()
check(ev('#PHONED') == 1 and ev('PHONED[1][1]') == "QUEUE" and ev('PHONED[1][2]') == "Arathi Basin" and re.match(r"1:2[45] left to enter – by .+\.$", ev('PHONED[1][3]')),
      "the queue pops: your phone told, the battleground and the seconds to enter (%s)" % (ev('PHONED[1] and PHONED[1][3]'),))
check(shown() and ticking(), "the queue pops: the bar, its ticker")
check(text() in ("Enter in 1:25", "Enter in 1:24") and right() == "Arathi Basin", "…how long to enter, the battleground (%s | %s)" % (text(), right()))
check(anchor() == "TOP StaticPopup1 BOTTOM", "…right under the game's invite (%s)" % anchor())
check(colour() == "ffffff" and part() > 0.97, "…white, its line full (%s, %.2f)" % (colour(), part()))
ex('tick(1.4, 0.2)')
check(text() in ("Enter in 1:24", "Enter in 1:23"), "…runs down between the game's whole seconds (%s)" % text())
# 30 seconds left: gold, the line about a third; 10: red
ex('tick(54, 0.5)')
check(ev('#PHONED') == 1, "…once a pop, not again as it runs down")
check(text() in ("Enter in 0:30", "Enter in 0:29", "Enter in 0:31") and colour() == "ffd100", "30 seconds left: gold (%s, %s)" % (text(), colour()))
check(0.3 < part() < 0.4, "…its line a third left (%.2f)" % part())
ex('tick(20, 0.5)')
check(colour() == "ff4c3f" and part() < 0.13, "10 seconds left: red, its line nearly gone (%s, %s, %.2f)" % (text(), colour(), part()))

# the invite hidden (its Hide button): the bar goes with it, still watching
ex('StaticPopup1:Hide(); tick(0.3)')
check(not shown() and ticking(), "the invite hidden: the bar goes with it, still watching")
ex('POP(2, 1); tick(0.3)')
check(anchor() == "TOP StaticPopup2 BOTTOM", "…shown again (another popup slot): under it again (%s)" % anchor())

# two invites: the one that runs out first
ex('QUEUE[2] = { status = "confirm", name = "Warsong Gulch", ends = GetTime() + 5.5 }; POP(3, 2)'); pop()
check(right() == "Warsong Gulch" and text() in ("Enter in 0:05", "Enter in 0:04") and anchor() == "TOP StaticPopup3 BOTTOM",
      "two invites: the one that runs out first, under its own invite (%s | %s, %s)" % (text(), right(), anchor()))
# it runs out: the other one again
ex('tick(6, 0.5); QUEUE[2] = nil; StaticPopup3:Hide()'); pop()
check(right() == "Arathi Basin", "…that one ran out: the other again (%s)" % right())

# entered: gone, no ticker
ex('QUEUE[1].status = "active"; StaticPopup2:Hide()'); pop()
check(not shown() and not ticking(), "entered: gone, its ticker off")
check(ev('NS.Queue.ends[1] == nil'), "…its time forgotten")

# the game's newer ready dialog: under that
ex('PVPReadyDialog = CreateFrame("Frame", "PVPReadyDialog", UIParent); PVPReadyDialog:SetSize(400, 210); PVPReadyDialog:Show(); QUEUE[1] = { status = "confirm", name = "Alterac Valley", ends = GetTime() + 60.5 }'); pop()
check(anchor() == "TOP PVPReadyDialog BOTTOM" and right() == "Alterac Valley", "the game's ready dialog: under it (%s)" % anchor())
check(ev("WatchXBGInvite:GetWidth()") == 400, "…as wide as it (%s)" % ev('WatchXBGInvite:GetWidth()'))
ex('PVPReadyDialog:Hide(); tick(0.3)')
check(not shown(), "…hidden: the bar with it")
ex('PVPReadyDialog = nil; POP(1, 1)')
# a client that says milliseconds: the same
ex('MS = true; tick(0.5)')
check(text() in ("Enter in 0:59", "Enter in 1:00", "Enter in 0:58"), "a client that says milliseconds: the same time (%s)" % text())
ex('MS = nil')
# a hidden value from the game: nothing, no error
ex('QUEUE[1].secret = setmetatable({}, { __secret = true }); local oP = NS.Plain; NS.Plain = function(v) if type(v) == "table" then return nil end return v end; tick(0.6); NS.Plain = oP')
check(not shown() and ticking(), "a hidden value from the game: no bar, no error, still watching")
ex('QUEUE[1].secret = nil; tick(0.5)')
check(shown(), "…told again: back")

# switched off: nothing; on again: there
ex('NS.db.bgInvite = false; NS.Queue.Check(); tick(0.3)')
check(not shown() and not ticking(), "switched off: nothing, no ticker")
ex('NS.db.bgInvite = nil; NS.Queue.Check(); tick(0.3)')
check(shown() and ticking(), "on again (standard): there")
# the battleground bars' background: this one too
ex('NS.db.bgAlpha = 0.5; NS.BG.Alpha()')
check(ev('WatchXBGInvite.wxBgA') == 0.5, "Settings > Battlegrounds > Background: this one too")
ex('NS.db.bgAlpha = nil; NS.BG.Alpha(); QUEUE[1] = nil; StaticPopup1:Hide()'); pop()
check(not shown() and not ticking(), "no invite: gone")

# /wx queue: a test that runs down for 30 seconds, then gone; /wx bg shows it too
ex('SlashCmdList.WATCHX("queue"); tick(0.2)')
check(shown() and text() in ("Enter in 0:40", "Enter in 0:39") and right() == "Arathi Basin", "/wx queue: a test, from 40 seconds (%s)" % text())
ex('tick(30.5)')
check(not shown() and not ticking(), "…gone when it's over, its ticker off")
ex('SlashCmdList.WATCHX("bg"); tick(0.2)')
check(shown(), "/wx bg: there too")
ex('tick(31)')

# Unlock: not there, nothing to drag (it goes with the game's invite)
ex('NS.StartMove(); tick(0.2)')
check(not shown() and ev('WatchXBGInvite:GetScript("OnDragStop") == nil'), "Unlock bars: not there, nothing to drag")
ex('NS.StopMove(); tick(0.2)')
check(not shown(), "locked again: still nothing")

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check("WatchXBGInvite" not in ui and "QueueMove" not in ui, "not in Unlock: no snap, no right-click menu")
check('check("Invite timer", "How long you have left to enter, right under the battleground\'s invite"' in ui and 'heading("THE QUEUE")' in ui,
      "its switch in Settings > Battlegrounds")
check("D().bgInvite ~= false" in ui, "…the page's dot counts it")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("Invite timer", "How long you have left to enter, under the invite"' in sg and "how long you have left to enter" in sg, "the setup guide: its tick, its line")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.14"')[0]
check('v = "2.52.15"' in news and '{ "Invite timer",' in news and "ns.QueueTest()" in news, "What's new under 2.52.15")
check('{ "Invite timer: with the invite",' in open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.17"')[0], "What's new: it goes with the invite")
toc = open(ROOT + "WatchX.toc", encoding="utf-8").read()
check("BG.lua\nQueue.lua\n" in toc and tuple(int(x) for x in re.search(r"## Version: (\S+)", toc).group(1).split(".")) >= (2, 52, 15), "in the TOC, 2.52.15 or later")
check("**Invite timer**" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")
check('"queue"' in open(ROOT + "WatchX.lua", encoding="utf-8").read(), "/wx queue")

wx = open(ROOT + "WatchX.lua", encoding="utf-8").read()
check('QUEUE = "Q"' in wx and 'if kind == "QUEUE" then return db.notifyQueue ~= false end' in wx, "its own kind for the phone (Q), off with its switch")
check("QUEUE)" in open(ROOT + "bridge/watchx_bridge.sh", encoding="utf-8").read() and "Q: 'QUEUE'" in open(ROOT + "bridge/watchx_decode.js", encoding="utf-8").read()
      and "'Q' = 'QUEUE'" in open(ROOT + "bridge/watchx_bridge.ps1", encoding="utf-8").read(), "the bridge knows it (Mac and Windows)")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("invite timer:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
