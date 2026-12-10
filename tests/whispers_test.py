# The chat: your whispers, your guild's chat and your friends in one window. A whisper in or out is kept (this
# character's, a month by default, 200 lines each); one not read gets a dot, a red number on the icon on screen and a
# note (click: the window), a sound only if picked and never in a fight; the window: your guild on top, who (newest
# first, their class's colour, KOS / Good / Avoid), your friends (online first); the talk with its times, Enter in the
# line sends a whisper or to your guild; emoji as pictures (the picker by the line); away / not online from the game
# in the talk; a secret name or the switch off: nothing kept. /wx w [name], Unlock bars (the icon, the note), Settings
# > Chat (keep: a week … always), the title button, the setup guide, What's new, README.
import os
from harness import load, errors, ROOT

lua, ex, ev = load(extra_stubs=r'''
GetPlayerInfoByGUID = function(g)
  if g == "Player-1-00AB" then return "Priest", "PRIEST", "Human", "Human", 3, "Kari", "Heal" end
  if g == "Player-1-00CD" then return "Warrior", "WARRIOR", "Dwarf", "Dwarf", 2, "Bram", "Stone" end
end
FRIENDS = {}
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end,
  ShowFriends = function() SHOWN_FRIENDS = true end }
GUILDNAME = "Night Watch"
GetGuildInfo = function(u) return GUILDNAME end
GetNumGuildMembers = function() return 40, 12 end
function UnitName(u) if u == "player" then return "Rikerud", "Strand" end return nil end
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
methods.Insert = function(self, t) self.__text = (self.__text or "") .. t end
function talk() return table.concat(WatchXWhispers.msg.__msgs or {}, "\n") end
SENT = {}
SendChatMessage = function(text, kind, lang, to) SENT[#SENT + 1] = { text, kind, to } end
PLAYED = 0
PlaySound = function() PLAYED = PLAYED + 1 return true end
SOUNDKIT.READY_CHECK = 8960
ERR_CHAT_PLAYER_NOT_FOUND_S = "No player named '%s' is currently playing."
W = NS.Whispers
function C(k) return W.All()[k] end
function rows() local t = {} for _, r in ipairs(WatchXWhispers.rows) do if r:IsShown() then t[#t + 1] = tostring(r.name:GetText()) .. (r.dot:IsShown() and "*" or "") end end return table.concat(t, ",") end
function row(name) for _, r in ipairs(WatchXWhispers.rows) do if r:IsShown() and tostring(r.name:GetText()):find(name, 1, true) then return r end end end
function click(name, b) local r = row(name); r:GetScript("OnClick")(r, b or "LeftButton") end
function enter(text) WatchXWhispersInput:SetText(text); WatchXWhispersInput:GetScript("OnEnterPressed")(WatchXWhispersInput) end
function badge() local b = WatchXChatButton return b and b:IsShown() and b.badge:IsShown() and b.badge.text:GetText() or nil end
''')
check(ev('W ~= nil and W.All() ~= nil'), "the chat: one for this character")
check(ev('NS.KEEP_KEYS.whispers') is True, "…kept through Start over, out of the profiles")
check("Whispers.lua" in open(ROOT + "WatchX.toc").read(), "Whispers.lua in the TOC")
check(ev('WatchXChatButton ~= nil and WatchXChatButton:IsShown()'), "an icon on screen to open it")
check(ev('badge()') is None, "…no number on it: nothing new")

# a whisper in: kept, not read, their class, the note, the number on the icon
ex('fire("CHAT_MSG_WHISPER", "LF tank BRD? :)", "Kari-Heal", "", "", "Kari-Heal", "", 0, 0, "", 0, 11, "Player-1-00AB")')
check(ev('C("Kari-Heal") ~= nil and #C("Kari-Heal").lines') == 1, "a whisper in: kept with Kari-Heal")
check(ev('C("Kari-Heal").lines[1].m') == "LF tank BRD? :)" and not ev('C("Kari-Heal").lines[1].me'), "…what they wrote, theirs (the words kept)")
check(ev('C("Kari-Heal").unread') == 1 and ev('badge()') == "1", "…not read yet – a 1 on the icon (%s)" % ev('badge()'))
check(ev('C("Kari-Heal").class') == "PRIEST", "…their class, from who sent it")
check(ev('WatchXWhisperNote ~= nil and WatchXWhisperNote:IsShown()'), "a note on screen")
nt = ev('WatchXWhisperNote.text:GetText()')
check("Kari Heal" in ev('WatchXWhisperNote.head:GetText()') and "LF tank BRD?" in nt and "Emoji\\1f642" in nt, "…who and what, the smile a picture (%s)" % nt)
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
ex('COMBAT = false; NS.db.sounds.whispers = nil; WatchXWhisperNote:Hide()')
check(ev('C("Kari-Heal").unread') == 3 and ev('badge()') == "3", "three not read – a 3 on the icon")

# you write (from anywhere): your line, theirs read
ex('NOW = NOW + 60; fire("CHAT_MSG_WHISPER_INFORM", "5 min", "Kari-Heal", "", "", "", "", 0, 0, "", 0, 14, "Player-1-00AB")')
check(ev('#C("Kari-Heal").lines') == 4 and ev('C("Kari-Heal").lines[4].me') is True, "your whisper: kept as yours")
check(ev('C("Kari-Heal").unread') == 0 and ev('badge()') is None, "…theirs read, no number")
# to someone new: a talk of its own
ex('NOW = NOW + 1; fire("CHAT_MSG_WHISPER_INFORM", "wts mats", "Ola-Nord", "", "", "", "", 0, 0, "", 0, 15, "")')
check(ev('C("Ola-Nord") ~= nil and C("Ola-Nord").lines[1].me') is True and ev('C("Ola-Nord").unread') == 0, "a whisper to someone new: their talk, yours in it, nothing new")

# your guild's chat: kept, yours too
ex('NOW = NOW + 10; fire("CHAT_MSG_GUILD", "anyone for BRD?", "Bram-Stone", "", "", "", "", 0, 0, "", 0, 20, "Player-1-00CD")')
ex('fire("CHAT_MSG_GUILD", "me!", "Rikerud-Strand", "", "", "", "", 0, 0, "", 0, 21, "Player-1-0001")')
check(ev('#W.GuildLog().lines') == 2 and ev('W.GuildLog().lines[1].w') == "Bram-Stone" and ev('W.GuildLog().lines[2].me') is True,
      "your guild's chat: kept, your own line as yours")
check(ev('W.GuildLog().unread') == 1 and ev('badge()') is None, "…one new from them – not a number on the icon (whispers only)")
check(not ev('WatchXWhisperNote:IsShown()'), "…no note for your guild's chat")

# your friends
ex('''FRIENDS = { { name = "Tor-Tank", connected = true, level = 60, className = "Warrior", area = "Orgrimmar" },
  { name = "Lise-Fjell", connected = false, className = "Mage" }, { name = "Kari-Heal", connected = true, level = 58, className = "Priest", area = "Stormwind" } }''')

# the window
ex('W.friendsAt = nil; W.Open()')
check(ev('WatchXWhispers:IsShown()') and ev('SHOWN_FRIENDS') is True, "the window opens (your friends asked for, fresh)")
r = ev('rows()')
check(r == "Night Watch*,Ola Nord,Kari Heal*,FRIENDS  |cff8080801 online|r,Tor Tank*,Lise Fjell",
      "…your guild on top, the talks newest first, then your friends online first (%s)" % r)
check(ev('W.sel') == "Ola-Nord", "…on the newest talk")
ex('click("Kari Heal")')
t = ev('talk()')
check(ev('W.sel') == "Kari-Heal" and "LF tank BRD?" in t and "You:|r 5 min" in t, "a click on Kari: her talk, yours in it (%s)" % t)
check("Emoji\\1f642" in t and ":)" not in t, "…her smile a picture")
check(":" in t.split("\n")[0], "…each line with its time")
sub = ev('WatchXWhispers.sub:GetText()')
check("Kari Heal" in ev('WatchXWhispers.head:GetText()') and "priest" in sub.lower() and "Stormwind" in sub and "58" in sub,
      "…her name, level, class and where (a friend online) up top (%s)" % sub)

# write in the line: Enter sends a whisper to the one shown – the words as written
ex('enter("on my way <3")')
check(ev('#SENT') == 1 and ev('SENT[1][1]') == "on my way <3" and ev('SENT[1][2]') == "WHISPER" and ev('SENT[1][3]') == "Kari-Heal",
      "Enter: a whisper to Kari-Heal – the words as you wrote them")
check(ev('WatchXWhispersInput:GetText()') == "", "…the line empty again")
ex('enter("   ")')
check(ev('#SENT') == 1, "nothing written: nothing sent")
# the emoji picker: a click puts its words in the line
ex('WatchXWhispers.smile:GetScript("OnClick")(WatchXWhispers.smile)')
check(ev('WatchXEmojiPicker ~= nil and WatchXEmojiPicker:IsShown()'), "the smile by the line: the emoji to pick")
ex('WatchXWhispersInput:SetText("gg")')
ex('for _, f in ipairs(FRAMES) do if f.__parent == WatchXEmojiPicker and f.code == ":gg:" then f:GetScript("OnClick")(f) end end')
check(ev('WatchXWhispersInput:GetText()') == "gg :gg: " and not ev('WatchXEmojiPicker:IsShown()'),
      "…a click on the trophy: its words in the line (%s)" % ev('WatchXWhispersInput:GetText()'))
ex('WatchXWhispersInput:SetText("")')

# a whisper back goes to the name as the game gave it (with what's after it)
ex('NOW = NOW + 5; fire("CHAT_MSG_WHISPER", "brb", "Kari-Heal-Forever", "", "", "", "", 0, 0, "", 0, 30, "Player-1-00AB")')
check(ev('#C("Kari-Heal").lines') == 5, "her name with the realm after: the same talk")
ex('W.Paint(); enter("ok")')
check(ev('SENT[#SENT][3]') == "Kari-Heal-Forever", "…a whisper back to her name as the game gave it (%s)" % ev('SENT[#SENT][3]'))
check(ev('C("Kari-Heal").unread') == 0 and not ev('WatchXWhisperNote:IsShown()'), "her talk shown: read at once, no note")

# a friend you've no talk with: click – write to them
ex('click("Tor Tank")')
check(ev('W.sel') == "Tor-Tank" and "No whispers with Tor yet" in ev('talk()'), "a click on a friend: an empty talk (%s)" % ev('talk()'))
check("Orgrimmar" in ev('WatchXWhispers.sub:GetText()'), "…where they are")
ex('enter("inv?")')
check(ev('SENT[#SENT][3]') == "Tor-Tank" and ev('SENT[#SENT][2]') == "WHISPER", "…Enter: a whisper to them")

# your guild: read it, write to it
ex('click("Night Watch")')
t = ev('talk()')
check(ev('W.sel') == "#guild" and "anyone for BRD?" in t and "Bram|r: " in t and "You|r: me!" in t, "a click on your guild: its chat (%s)" % t)
check(ev('W.GuildLog().unread') == 0, "…read")
check("Night Watch" in ev('WatchXWhispers.head:GetText()') and "12 online" in ev('WatchXWhispers.sub:GetText()'), "…its name, how many online")
check(not ev('WatchXWhispers.invite:IsShown()'), "…no Invite / Card / Good for it")
ex('enter("omw :)")')
check(ev('SENT[#SENT][2]') == "GUILD" and ev('SENT[#SENT][1]') == "omw :)", "…Enter: to your guild")

# from another while it's open: a note, a dot
ex('NOW = NOW + 30; fire("CHAT_MSG_WHISPER", "inv pls", "Sid-Vale", "", "", "", "", 0, 0, "", 0, 17, "")')
ex('tick(0.5)')
check(ev('C("Sid-Vale").unread') == 1 and ev('WatchXWhisperNote:IsShown()'), "another while it's open: a note, not read")
check(ev('rows()').split(",")[1] == "Sid Vale*", "…first of the talks, a dot (%s)" % ev('rows()'))

# the note: click it – the window on that talk
ex('WatchXWhispers:Hide(); WatchXWhisperNote:GetScript("OnClick")(WatchXWhisperNote, "LeftButton")')
check(ev('WatchXWhispers:IsShown()') and ev('W.sel') == "Sid-Vale", "a click on the note: the window on Sid's talk")
# the icon: click it – shut, again – open
ex('WatchXChatButton:GetScript("OnClick")(WatchXChatButton, "LeftButton")')
check(not ev('WatchXWhispers:IsShown()'), "a click on the icon: shut")
ex('WatchXChatButton:GetScript("OnClick")(WatchXChatButton, "LeftButton")')
check(ev('WatchXWhispers:IsShown()'), "…again: open")

# KOS / Good / Avoid by the name
ex('NS.SetGood("Kari Heal", true); NS.SetKOS("Sid-Vale", true)')
check("Good" in (ev('(W.Mark("Kari-Heal"))') or ""), "Good by Kari's name")
check("KOS" in (ev('(W.Mark("Sid-Vale"))') or ""), "KOS by Sid's name")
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

# emoji: the words and the emoji itself as pictures – not inside other words
p = ev('W.Pretty("hi :D <3 :fire: (y) xD! http://x.com 8) \\240\\159\\152\\128 \\226\\157\\164\\239\\184\\143")')
check(p.count("|T") == 7 and all(("Emoji\\" + c) in p for c in ("1f600", "2764", "1f525", "1f44d", "1f602")),
      "emoji as pictures: :D <3 :fire: (y) xD! and the emoji themselves (%s)" % p)
check("http://x.com" in p and "8)" in p and "|t!" in p and "\239\184\143" not in p, "…a link, other words and the sign after one left as they are")

# what's kept: a secret name, the switch off – nothing
ex('S = "Sneaky-Rogue"; SECRET[S] = true')
ex('fire("CHAT_MSG_WHISPER", "hi", S, "", "", "", "", 0, 0, "", 0, 18, "")')
check(ev('C("Sneaky-Rogue")') is None, "a name the game hides: nothing kept, no error")
ex('NS.db.whispersOn = false; fire("CHAT_MSG_WHISPER", "hey", "Off-Person", "", "", "", "", 0, 0, "", 0, 19, "")')
check(ev('C("Off-Person")') is None, "switched off: nothing kept")
ex('W.RefreshButton()')
check(not ev('WatchXChatButton:IsShown()'), "…no icon")
ex('NS.db.whispersOn = nil; NS.db.whispersGuild = false; fire("CHAT_MSG_GUILD", "x", "Bram-Stone", "", "", "", "", 0, 0, "", 0, 22, "")')
check(ev('#W.GuildLog().lines') == 2, "your guild's chat switched off: not kept")
ex('NS.db.whispersGuild = nil; W.RefreshButton()')

# 200 lines each; a month (a week, 3 months, always)
ex('for i = 1, 210 do fire("CHAT_MSG_WHISPER", "line " .. i, "Spam-Mer", "", "", "", "", 0, 0, "", 0, 100 + i, "") end')
check(ev('#C("Spam-Mer").lines') == 200 and ev('C("Spam-Mer").lines[1].m') == "line 11", "200 lines each, the newest")
ex('NOW = NOW + 8 * 86400; W.Prune()')
check(ev('C("Spam-Mer")') is not None and ev('#W.GuildLog().lines') == 2, "8 days later: all still kept (a month)")
ex('NS.db.whispersKeep = "week"; W.Prune()')
check(ev('C("Spam-Mer")') is None and ev('#W.GuildLog().lines') == 0, "kept a week: the older ones gone, your guild's too")
ex('NS.db.whispersKeep = "always"; fire("CHAT_MSG_WHISPER", "still here", "Kari-Heal", "", "", "", "", 0, 0, "", 0, 300, ""); NOW = NOW + 400 * 86400; W.Prune()')
check(ev('C("Kari-Heal") ~= nil and C("Kari-Heal").lines[#C("Kari-Heal").lines].m') == "still here", "always: a year later still there")
ex('NS.db.whispersKeep = nil')

# forget a talk (right-click a name)
ex('StaticPopupDialogs.WATCHX_WHISPERS_FORGET.OnAccept(nil, "Kari-Heal")')
check(ev('C("Kari-Heal")') is None, "forget a talk: gone")

# the first build kept the talks right under the character: moved in
ex('NS.db.whispers[W.Key()] = { ["Old-Pal"] = { lines = { { t = NOW, m = "hey" } }, last = NOW, unread = 0 } }')
check(ev('C("Old-Pal") ~= nil and NS.db.whispers[W.Key()]["Old-Pal"] == nil'), "the first build's talks: moved in, kept")

# /wx w
ex('WatchXWhispers:Hide(); SlashCmdList.WATCHX("w bob smith")')
check(ev('WatchXWhispers:IsShown()') and ev('W.sel') == "Bob-Smith", "/wx w Bob Smith: the window, a talk with him")
ex('enter("hi bob")')
check(ev('SENT[#SENT][3]') == "Bob-Smith", "…written to him")
ex('SlashCmdList.WATCHX("w")')
check(not ev('WatchXWhispers:IsShown()'), "/wx w again: shut")

# Unlock bars: the icon and the note to move
ex('NS.StartMove()')
check(ev('WatchXWhisperNote:IsShown() and WatchXWhisperNote.sample') is True, "Unlock bars: the note shown to move")
check(ev('WatchXChatButton.unlocked') is True, "…the icon too")
check(ev('NS.MOVE_MENUS.WatchXWhisperNote ~= nil and NS.MOVE_MENUS.WatchXChatButton ~= nil'), "…their right-click menus (hide it, its settings)")
ex('NS.StopMove()')
check(not ev('WatchXWhisperNote:IsShown()') and not ev('WatchXChatButton.unlocked'), "Lock: the sample gone, the icon a button again")

# the settings, the title button, the setup guide, What's new, README, the emoji's licence
ex('NS.OpenWindow("whispers")')
check(ev('WatchXWhispersOptions ~= nil and WatchXWhispersOptions:IsShown()'), "Settings > Chat")
check(ev('WatchXWhispersOptions.keep ~= nil'), "…how long they're kept")
check(ev('NS.TitleBtnSpec("whispers") ~= nil'), "a title button")
ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('Tick("Chat window"' in ui and 'Tick("…its icon on screen"' in ui, "ticks in the setup guide")
news = ui[ui.index('{ v = "2.52.2"'):]
check(news.index('"Chat: whispers, your guild and your friends in one window"') < news.index('"The game\'s stun icon'), "What's new: at the top of 2.52.2")
check('ns.Whispers.Open(who)' in ui, "the Good card's Whisper: the window")
readme = open(ROOT + "README.md", encoding="utf-8").read()
check("Chat window" in readme and "Twemoji" in readme, "README (and the emoji's credit)")
codes = list(ev('(function() local t = {} for i, e in ipairs(W.EMOJI) do t[i] = e[1] end return t end)()').values())
check(os.path.exists(ROOT + "Media/Emoji/LICENSE.txt") and all(os.path.exists(ROOT + "Media/Emoji/%s.tga" % c) for c in codes),
      "every emoji's picture there (%d), and its licence" % len(codes))
snap = ui[ui.index("local SNAP_NAMES"):ui.index("function ns.SnapAdd")]
check('"WatchXWhisperNote"' in snap and '"WatchXChatButton"' in snap, "the note and the icon line up with the others (snap)")

e = errors(ev) + list(ev('SAFEERRS').values())
check(not e, "no errors (%s)" % e[:3])
if fails:
    print("%d FAILED" % len(fails)); raise SystemExit(1)
print("all chat checks passed")
