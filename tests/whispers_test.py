# Whispers: one window for them. A whisper in or out is kept (this character's, a week, 50 lines each); one not read
# gets a dot and a note on screen (click: the window), a sound only if picked and never in a fight; the window: who on
# the left (newest first, their class's colour, KOS / Good / Avoid), the talk on the right with its times, Enter in the
# line sends a whisper; away / not online from the game in the talk; a secret name or the switch off: nothing kept.
# /wx w [name], Unlock bars (the note), Settings > Whispers, the title button, the setup guide, What's new, README.
import os
from harness import load, errors, ROOT

lua, ex, ev = load(extra_stubs=r'''
GetPlayerInfoByGUID = function(g) if g == "Player-1-00AB" then return "Priest", "PRIEST", "Human", "Human", 3, "Kari", "Heal" end end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NOW = 1765400000
time = function() return NOW end
date = function(fmt, t) return os.date(fmt, t or NOW) end
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
-- the talk's lines (a ScrollingMessageFrame)
methods.AddMessage = function(self, m) self.__msgs = self.__msgs or {}; self.__msgs[#self.__msgs + 1] = tostring(m) end
local oClear = methods.Clear
methods.Clear = function(self) oClear(self); self.__msgs = {} end
function talk() return table.concat(WatchXWhispers.msg.__msgs or {}, "\n") end
SENT = {}
SendChatMessage = function(text, kind, lang, to) SENT[#SENT + 1] = { text, kind, to } end
PLAYED = 0
PlaySound = function() PLAYED = PLAYED + 1 return true end
SOUNDKIT.READY_CHECK = 8960
ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
W = NS.Whispers
function C(k) return W.All()[k] end
function rows() local t = {} for _, r in ipairs(WatchXWhispers.rows) do if r:IsShown() then t[#t + 1] = r.name:GetText() .. (r.dot:IsShown() and "*" or "") end end return table.concat(t, ",") end
''')
check(ev('W ~= nil and W.All() ~= nil'), "the whispers: one list for this character")
check(ev('NS.KEEP_KEYS.whispers') is True, "…kept through Start over, out of the profiles")
check("Whispers.lua" in open(ROOT + "WatchX.toc").read(), "Whispers.lua in the TOC")

# a whisper in: kept, not read, their class, the note
ex('fire("CHAT_MSG_WHISPER", "LF tank BRD?", "Kari-Heal", "", "", "Kari-Heal", "", 0, 0, "", 0, 11, "Player-1-00AB")')
check(ev('C("Kari-Heal") ~= nil and #C("Kari-Heal").lines') == 1, "a whisper in: kept with Kari-Heal")
check(ev('C("Kari-Heal").lines[1].m') == "LF tank BRD?" and not ev('C("Kari-Heal").lines[1].me'), "…what they wrote, theirs")
check(ev('C("Kari-Heal").unread') == 1, "…not read yet")
check(ev('C("Kari-Heal").class') == "PRIEST", "…their class, from who sent it")
check(ev('WatchXWhisperNote ~= nil and WatchXWhisperNote:IsShown()'), "a note on screen")
check("Kari Heal" in ev('WatchXWhisperNote.head:GetText()') and ev('WatchXWhisperNote.text:GetText()') == "LF tank BRD?",
      "…who and what (%s)" % ev('WatchXWhisperNote.head:GetText()'))
check(ev('PLAYED') == 0, "no sound of WatchX's own unless you pick one (the game plays its own)")
ex('tick(8)')
check(not ev('WatchXWhisperNote:IsShown()'), "the note gone a few seconds later")

# a sound picked: out of a fight, not in one (the note still)
ex('NS.db.sounds = NS.db.sounds or {}; NS.db.sounds.whispers = "ready"; T = T + 5')
ex('fire("CHAT_MSG_WHISPER", "you there?", "Kari-Heal", "", "", "", "", 0, 0, "", 0, 12, "Player-1-00AB")')
check(ev('PLAYED') == 1, "a sound picked: played")
ex('COMBAT = true; T = T + 5; WatchXWhisperNote:Hide()')
ex('fire("CHAT_MSG_WHISPER", "hello??", "Kari-Heal", "", "", "", "", 0, 0, "", 0, 13, "Player-1-00AB")')
check(ev('PLAYED') == 1 and ev('WatchXWhisperNote:IsShown()'), "in a fight: the note, no sound")
ex('COMBAT = false; NS.db.sounds.whispers = nil')
check(ev('C("Kari-Heal").unread') == 3, "three not read")

# you write back (from anywhere): your line, read
ex('NOW = NOW + 60; fire("CHAT_MSG_WHISPER_INFORM", "5 min", "Kari-Heal", "", "", "", "", 0, 0, "", 0, 14, "Player-1-00AB")')
check(ev('#C("Kari-Heal").lines') == 4 and ev('C("Kari-Heal").lines[4].me') is True, "your whisper back: kept as yours")
check(ev('C("Kari-Heal").unread') == 0, "…and theirs read")

# another one, newer
ex('NOW = NOW + 60; fire("CHAT_MSG_WHISPER", "ty for the run", "Tor-Tank", "", "", "", "", 0, 0, "", 0, 15, "")')
check(ev('#W.List()') == 2 and ev('W.List()[1].k') == "Tor-Tank", "two talks, the newest first")
check(ev('W.Unread()') == 1, "one not read in all")

# the window
ex('W.Open()')
check(ev('WatchXWhispers:IsShown()'), "the window opens")
check(ev('W.sel') == "Tor-Tank", "…on the newest talk")
check(ev('rows()') == "Tor Tank,Kari Heal", "…who on the left, newest first, read now (%s)" % ev('rows()'))
check(ev('C("Tor-Tank").unread') == 0, "…the one shown: read")
t = ev('talk()')
check("ty for the run" in t and "Tor:" in t, "…the talk on the right, with who (%s)" % t)
ex('WatchXWhispers.rows[2]:GetScript("OnClick")(WatchXWhispers.rows[2], "LeftButton")')
t = ev('talk()')
check(ev('W.sel') == "Kari-Heal" and "LF tank BRD?" in t and "You:|r 5 min" in t, "a click on Kari: her talk, yours in it (%s)" % t)
check(":" in t.split("\n")[0], "…each line with its time")
check("Kari Heal" in ev('WatchXWhispers.head:GetText()') and "priest" in ev('WatchXWhispers.sub:GetText()').lower(),
      "…her name and class up top (%s / %s)" % (ev('WatchXWhispers.head:GetText()'), ev('WatchXWhispers.sub:GetText()')))

# write in the line: Enter sends a whisper to the one shown
ex('WatchXWhispersInput:SetText("on my way"); WatchXWhispersInput:GetScript("OnEnterPressed")(WatchXWhispersInput)')
check(ev('#SENT') == 1 and ev('SENT[1][1]') == "on my way" and ev('SENT[1][2]') == "WHISPER" and ev('SENT[1][3]') == "Kari-Heal",
      "Enter: a whisper to Kari-Heal")
check(ev('WatchXWhispersInput:GetText()') == "", "…the line empty again")
ex('WatchXWhispersInput:SetText("   "); WatchXWhispersInput:GetScript("OnEnterPressed")(WatchXWhispersInput)')
check(ev('#SENT') == 1, "nothing written: nothing sent")
# a whisper back goes to the name as the game gave it (with what's after it)
ex('NOW = NOW + 5; fire("CHAT_MSG_WHISPER", "brb", "Kari-Heal-Forever", "", "", "", "", 0, 0, "", 0, 30, "Player-1-00AB")')
check(ev('#W.List()') == 2 and ev('#C("Kari-Heal").lines') == 5, "her name with the realm after: the same talk")
ex('W.Paint(); WatchXWhispersInput:SetText("ok"); WatchXWhispersInput:GetScript("OnEnterPressed")(WatchXWhispersInput)')
check(ev('SENT[#SENT][3]') == "Kari-Heal-Forever", "…a whisper back to her name as the game gave it (%s)" % ev('SENT[#SENT][3]'))
ex('C("Kari-Heal").lines[5] = nil; C("Kari-Heal").to = nil; table.remove(SENT)')

# open on her talk: a new line from her is read at once, no note
ex('WatchXWhisperNote:Hide(); NOW = NOW + 30; fire("CHAT_MSG_WHISPER", "perfect, inv!", "Kari-Heal", "", "", "", "", 0, 0, "", 0, 16, "Player-1-00AB")')
check(ev('C("Kari-Heal").unread') == 0 and not ev('WatchXWhisperNote:IsShown()'), "her talk shown: read at once, no note")
ex('tick(0.5)')
check("perfect, inv!" in ev('talk()'), "…in the talk")
# from another while it's open: a note, a dot
ex('NOW = NOW + 30; fire("CHAT_MSG_WHISPER", "inv pls", "Ola-Nord", "", "", "", "", 0, 0, "", 0, 17, "")')
ex('tick(0.5)')
check(ev('C("Ola-Nord").unread') == 1 and ev('WatchXWhisperNote:IsShown()'), "another while it's open: a note, not read")
check(ev('rows()').startswith("Ola Nord*"), "…on top of the list with a dot (%s)" % ev('rows()'))

# the note: click it – the window on that talk
ex('WatchXWhispers:Hide(); WatchXWhisperNote:GetScript("OnClick")(WatchXWhisperNote, "LeftButton")')
check(ev('WatchXWhispers:IsShown()') and ev('W.sel') == "Ola-Nord", "a click on the note: the window on Ola's talk")

# KOS / Good / Avoid by the name
ex('NS.SetGood("Kari Heal", true); NS.SetKOS("Tor-Tank", true)')
check("Good" in (ev('(W.Mark("Kari-Heal"))') or ""), "Good by Kari's name")
check("KOS" in (ev('(W.Mark("Tor-Tank"))') or ""), "KOS by Tor's name")
check(ev('(W.Mark("Ola-Nord"))') is None, "nothing by Ola's")
ex('W.Open("Kari-Heal")')
check("Good" in ev('WatchXWhispers.head:GetText()') and "Off Good" in ev('WatchXWhispers.good:GetText()'), "…by her name up top, the button: Off Good")

# the game's word: away, not online
ex('fire("CHAT_MSG_AFK", "gone fishing", "Kari-Heal")')
check(ev('C("Kari-Heal").lines[#C("Kari-Heal").lines].m') == "Away: gone fishing" and ev('C("Kari-Heal").lines[#C("Kari-Heal").lines].sys') is True,
      "away: the game's word in her talk")
ex('fire("CHAT_MSG_SYSTEM", "No player named \'Kari-Heal\' is currently playing.")')
check("Not online" in ev('C("Kari-Heal").lines[#C("Kari-Heal").lines].m'), "not online: said in her talk")
ex('fire("CHAT_MSG_SYSTEM", "No player named \'Nobody-Here\' is currently playing.")')
check(ev('C("Nobody-Here")') is None, "…no talk made for one you never wrote to")

# what's kept: a secret name, the switch off – nothing
ex('S = "Sneaky-Rogue"; SECRET[S] = true')
ex('fire("CHAT_MSG_WHISPER", "hi", S, "", "", "", "", 0, 0, "", 0, 18, "")')
check(ev('C("Sneaky-Rogue")') is None, "a name the game hides: nothing kept, no error")
ex('NS.db.whispersOn = false; fire("CHAT_MSG_WHISPER", "hey", "Off-Person", "", "", "", "", 0, 0, "", 0, 19, "")')
check(ev('C("Off-Person")') is None, "switched off: nothing kept")
ex('NS.db.whispersOn = nil')

# 50 lines each, a week
ex('for i = 1, 60 do fire("CHAT_MSG_WHISPER", "line " .. i, "Spam-Mer", "", "", "", "", 0, 0, "", 0, 100 + i, "") end')
check(ev('#C("Spam-Mer").lines') == 50 and ev('C("Spam-Mer").lines[1].m') == "line 11", "50 lines each, the newest")
ex('NOW = NOW + 8 * 86400; fire("CHAT_MSG_WHISPER", "back again", "Kari-Heal", "", "", "", "", 0, 0, "", 0, 200, "")')
ex('W.Prune()')
check(ev('C("Spam-Mer")') is None and ev('C("Tor-Tank")') is None, "a week later: the old talks gone")
check(ev('#C("Kari-Heal").lines') == 1 and ev('C("Kari-Heal").lines[1].m') == "back again", "…the old lines too, the new one kept")

# forget a talk (right-click a name)
ex('StaticPopupDialogs.WATCHX_WHISPERS_FORGET.OnAccept(nil, "Kari-Heal")')
check(ev('C("Kari-Heal")') is None, "forget a talk: gone")

# /wx w
ex('WatchXWhispers:Hide(); SlashCmdList.WATCHX("w bob smith")')
check(ev('WatchXWhispers:IsShown()') and ev('W.sel') == "Bob-Smith", "/wx w Bob Smith: the window, a talk with him")
ex('WatchXWhispersInput:SetText("hi bob"); WatchXWhispersInput:GetScript("OnEnterPressed")(WatchXWhispersInput)')
check(ev('SENT[#SENT][3]') == "Bob-Smith", "…written to him")
ex('SlashCmdList.WATCHX("w")')
check(not ev('WatchXWhispers:IsShown()'), "/wx w again: shut")

# Unlock bars: the note to move
ex('NS.StartMove()')
check(ev('WatchXWhisperNote:IsShown() and WatchXWhisperNote.sample') is True, "Unlock bars: the note shown to move")
check(ev('NS.MOVE_MENUS.WatchXWhisperNote ~= nil'), "…its right-click menu (hide it, its settings)")
ex('NS.StopMove()')
check(not ev('WatchXWhisperNote:IsShown()'), "Lock: the sample gone")

# the settings, the title button, the setup guide, What's new, README
ex('NS.OpenWindow("whispers")')
check(ev('WatchXWhispersOptions ~= nil and WatchXWhispersOptions:IsShown()'), "Settings > Whispers")
check(ev('NS.TitleBtnSpec("whispers") ~= nil'), "a title button")
ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('Tick("Whispers in a window"' in ui, "a tick in the setup guide")
news = ui[ui.index('{ v = "2.52.2"'):]
check(news.index('"Whispers: one window for them"') < news.index('"The game\'s stun icon'), "What's new: at the top of 2.52.2")
check('ns.Whispers.Open(who)' in ui, "the Good card's Whisper: the window")
check("Whispers in one window" in open(ROOT + "README.md", encoding="utf-8").read(), "README")
check('"WatchXWhisperNote"' in ui[ui.index("local SNAP_NAMES"):ui.index("function ns.SnapAdd")], "the note lines up with the others (snap)")

e = errors(ev) + list(ev('SAFEERRS').values())
check(not e, "no errors (%s)" % e[:3])
if fails:
    print("%d FAILED" % len(fails)); raise SystemExit(1)
print("all whispers checks passed")
