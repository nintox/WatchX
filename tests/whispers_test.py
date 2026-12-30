# The chat: your whispers, your guild's chat and your friends in one window. A whisper in or out is kept (this
# character's, a month by default, 500 lines each); one not read gets a number by the name, a red number on the icon on
# screen and a note (click: the window), a sound only if picked and never in a fight; the window's tabs: Chats (your
# guild's chat on top, then who – newest first, their class's colour, KOS / Good / Avoid), Guild (who's online in it:
# a round class picture, a green dot, away / busy), Friends (yours and Battle.net's, online first, offline faded); the
# talk with its times, Enter or Send sends a whisper, to your guild or to a Battle.net friend; what the game's chat
# held already comes in once; emoji as pictures (the picker by the line); away / not online from the game in the
# talk; a secret name or the switch off: nothing kept. Any size (its corner, kept), big at a click and back, as
# see-through as picked. /wx w [name], Unlock bars (the icon, the note), Settings > Chat, the title button, the setup
# guide, What's new, README.
import os
from harness import load, errors, ROOT, ui_source

lua, ex, ev = load(extra_stubs=r'''
-- the game's newer link way (ChatFrameUtil) – and the hooks put on things noted (still none run)
ChatFrameUtil = ChatFrameUtil or {}
ChatFrameUtil.InsertLink = function(t) return false end
HOOKS = {}
hooksecurefunc = function(a, b, c) HOOKS[#HOOKS + 1] = { a, b, c } end
methods.RegisterForClicks = function(self, ...) self.__clicks = { ... } end
GetPlayerInfoByGUID = function(g)
  if g == "Player-1-00AB" then return "Priest", "PRIEST", "Human", "Human", 3, "Kari", "Heal" end
  if g == "Player-1-00CD" then return "Warrior", "WARRIOR", "Dwarf", "Dwarf", 2, "Bram", "Stone" end
end
FRIENDS = {}
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end,
  ShowFriends = function() SHOWN_FRIENDS = true end }
GUILDNAME = "Night Watch"
GetGuildInfo = function(u) return GUILDNAME end
GetNumGuildMembers = function() return #ROSTER, 12 end
ROSTER = {
  { "Bram-Stone", "Officer", 1, 60, "Warrior", "Blackrock Depths", "tank", "", true, 0, "WARRIOR" },
  { "Rikerud-Strand", "Guild Master", 0, 60, "Rogue", "Ironforge", "", "", true, 0, "ROGUE" },
  { "Ane-Lys", "Member", 4, 42, "Druid", "Ashenvale", "", "", true, 1, "DRUID" },
  { "Old-Timer", "Member", 4, 60, "Mage", "Stormwind", "", "", false, 0, "MAGE" },
}
GetGuildRosterInfo = function(i) local r = ROSTER[i] if r then return unpack(r) end end
C_GuildInfo = { GuildRoster = function() ASKED_ROSTER = (ASKED_ROSTER or 0) + 1 end }
BNFRIENDS = {}
BNGetNumFriends = function() return #BNFRIENDS end
C_BattleNet = { GetFriendAccountInfo = function(i) return BNFRIENDS[i] end,
  GetAccountInfoByID = function(id) for _, a in ipairs(BNFRIENDS) do if a.bnetAccountID == id then return a end end end }
BNET_CLIENT_WOW = "WoW"
C_Texture = C_Texture or {}
C_Texture.GetAtlasInfo = function(a) if a == "Battlenet-ClientIcon-App" then return { width = 32, height = 32 } end end
BN_SENT = {}
BNSendWhisper = function(id, text) BN_SENT[#BN_SENT + 1] = { id, text } end
function UnitName(u) if u == "player" then return "Rikerud", "Strand" end return nil end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NOW = 1765400000
time = function(t) if type(t) == "table" then return os.time(t) end return NOW end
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
function bare(s) return (tostring(s):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
function rows() local t = {} for _, r in ipairs(WatchXWhispers.rows) do if r:IsShown() then t[#t + 1] = bare(r.name:GetText()) .. (r.badge:IsShown() and "*" or "") end end return table.concat(t, ",") end
function tab(key) for _, b in ipairs(WatchXWhispers.tabs) do if b.key == key then b:GetScript("OnClick")(b) return b end end end
function row(name) for _, r in ipairs(WatchXWhispers.rows) do if r:IsShown() and tostring(r.name:GetText()):find(name, 1, true) then return r end end end
function click(name, b) local r = row(name); r:GetScript("OnClick")(r, b or "LeftButton") end
function enter(text) WatchXWhispersInput:SetText(text); WatchXWhispersInput:GetScript("OnEnterPressed")(WatchXWhispersInput) end
function badge() local b = WatchXChatButton return b and b:IsShown() and b.badge:IsShown() and b.badge.text:GetText() or nil end
''')
check(ev('W ~= nil and W.All() ~= nil'), "the chat: one for this character")
check(ev('NS.KEEP_KEYS.whispers') is True, "…kept through Start over, out of the profiles")
check("Whispers.lua" in open(ROOT + "WatchX.toc").read(), "Whispers.lua in the TOC")
check(ev('WatchXChatButton ~= nil and WatchXChatButton:IsShown()'), "an icon on screen to open it")
# snappy: the window made a moment after you're in (not as you first open it); its keys act as they go down
check(ev('WatchXWhispers ~= nil and not WatchXWhispers:IsShown()'), "the window made already, a moment after logging in – it opens at once")
check(ev('WatchXChatKey.__clicks[1]') == "AnyDown" and ev('WatchXChatReply.__clicks[1]') == "AnyDown", "…the chat key and the reply key act as they go down (not as you let go)")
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
check(r == "Night Watch*,Party / Raid,Ola Nord,Kari Heal", "Chats: your guild's chat on top (one new), your party's / raid's under it, the talks newest first (%s)" % r)
check("Not in a group" in ev('row("Party / Raid").prev:GetText()') and ev('row("Party / Raid").av:GetAlpha()') < 0.6, "…out of a group: faded, \"Not in a group\"")
check(ev('ASKED_ROSTER') is not None and ev('ASKED_ROSTER') >= 1, "…your guild's list asked for, fresh")
tabs = ev('(function() local t = {} for _, b in ipairs(WatchXWhispers.tabs) do if b:IsShown() then t[#t + 1] = bare(b.fs:GetText()) end end return table.concat(t, ",") end)()')
check(tabs == "Chats,Friends  2,Guild  2", "the tabs: Chats, Friends (2 online), Guild (2 others online) (%s)" % tabs)
check(ev('WatchXWhispers.rows[1].k') == "#guild" and ev('WatchXWhispers.pinLine:IsShown()'),
      "your guild's chat fast on top, a line under it")
check(ev('W.sel') == "Kari-Heal" and ev('(W.LastWriter())') == "Kari-Heal", "…on who wrote to you last (Kari – not Ola, whom you wrote to after)")
ex('click("Kari Heal")')
t = ev('talk()')
check(ev('W.sel') == "Kari-Heal" and "LF tank BRD?" in t and "|r]: 5 min" in t, "a click on Kari: her talk, yours in it (%s)" % t)
# names on the lines: [58:Kari Heal] – her level, her whole name in her class's colour (a link); yours: [level:your
# whole name] in gold, not "You"
check("|Hplayer:Kari-Heal|h[" in t and "58|r:" in t and "Kari Heal|r]|h: LF tank BRD?" in t, "…each name: [level:the whole name], a link (%s)" % t)
me = ev('W.Show(W.MyFull())')
check(("|cffffd100" + me + "|r]: 5 min") in t and "You" not in t, "…yours: your whole name in gold, with your level – not \"You\" (%s)" % me)
ex('NS.db.whispersFullNames = false; W.Paint()')
t2 = ev('talk()')
check("|cffffd100You|r: 5 min" in t2 and "Kari|r|h: LF tank BRD?" in t2 and "[58:" not in t2, "…switched off (Settings > Chat): the first name, \"You\"")
ex('NS.db.whispersFullNames = nil; W.Paint()')
# the same talk, nothing new in it (your guild's list, your friends' changed; opened again): its lines not written again
ex('MSGN = 0; local o = WatchXWhispers.msg.AddMessage; WatchXWhispers.msg.AddMessage = function(self, ...) MSGN = MSGN + 1 return o(self, ...) end')
ex('W.rosterAt = nil; W.Paint(); WatchXWhispers:Hide(); W.Open()')
check(ev('MSGN') == 0 and "LF tank BRD?" in ev('talk()'), "the same talk, nothing new: its lines left as they are (none written again)")
ex('fire("CHAT_MSG_WHISPER", "still need a tank?", "Kari-Heal", "", "", "Kari-Heal", "", 0, 0, "", 0, 12, "Player-1-00AB"); W.Paint()')
check(ev('MSGN') > 0 and "still need a tank?" in ev('talk()'), "…a new line in it: written again, the new one in")
ex('WatchXWhispers.msg.AddMessage = nil; table.remove(C("Kari-Heal").lines); W.Paint()')
check('"Chat: [60:First Last] on every line"' in ui_source()
      and "`[60:First Last]`" in open(os.path.join(ROOT, "README.md"), encoding="utf-8").read(), "names on the lines: in What's new and the README")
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

# Friends: online first, offline faded
ex('tab("friends")')
r = ev('rows()')
check(r == "Kari Heal,Tor Tank,Lise Fjell", "Friends: online first, by name (%s)" % r)
check(ev('row("Tor Tank").av.state') == "wow" and ev('row("Tor Tank").av:GetAlpha()') == 1, "…a green dot on one online")
check(ev('row("Lise Fjell").av.state') is None and ev('row("Lise Fjell").av:GetAlpha()') < 0.6, "…one offline: no dot, faded")
# a friend you've no talk with: click – write to them
ex('click("Tor Tank")')
check(ev('W.sel') == "Tor-Tank" and "No whispers with Tor yet" in ev('talk()'), "a click on a friend: an empty talk (%s)" % ev('talk()'))
check("Orgrimmar" in ev('WatchXWhispers.sub:GetText()'), "…where they are")
ex('enter("inv?")')
check(ev('SENT[#SENT][3]') == "Tor-Tank" and ev('SENT[#SENT][2]') == "WHISPER", "…Enter: a whisper to them")

# Guild: who's online (not you, not one offline) – a click: write to them
ex('tab("guild")')
r = ev('rows()')
check(r == "Night Watch,Ane Lys,Bram Stone", "Guild: its chat on top, then who's online by name – not you, not one offline (%s)" % r)
check(ev('W.sel') == "#guild", "…on its chat")
check(ev('row("Bram Stone").av.state') == "wow" and ev('row("Ane Lys").av.state') == "afk", "…a green dot – yellow: away")
check(ev('row("Bram Stone").when:GetText()') == "Officer" and "Blackrock Depths" in ev('row("Bram Stone").prev:GetText()'),
      "…their rank, level and where")
check("Emoji" not in ev('rows()') and ev('row("Bram Stone").av.icon:IsShown()'), "…their class's round picture")
ex('click("Bram Stone")')
sub = ev('WatchXWhispers.sub:GetText()')
check(ev('W.sel') == "Bram-Stone" and "Officer" in sub and "Blackrock Depths" in sub and "warrior" in sub.lower(),
      "a click on Bram: his level, class, where and rank up top (%s)" % sub)
ex('enter("need a tank?")')
check(ev('SENT[#SENT][3]') == "Bram-Stone" and ev('SENT[#SENT][2]') == "WHISPER", "…Enter: a whisper to him")
ex('WatchXWhispersInput:SetText("Send works too"); WatchXWhispers.send:GetScript("OnClick")(WatchXWhispers.send)')
check(ev('SENT[#SENT][1]') == "Send works too" and ev('WatchXWhispersInput:GetText()') == "", "…Send: the same")
ex('tab("chats")')

# your guild: read it, write to it
ex('click("Night Watch")')
t = ev('talk()')
check(ev('W.sel') == "#guild" and "anyone for BRD?" in t and "|Hplayer:Bram-Stone|h" in t and "Bram Stone|r]|h: " in t and "|r]: me!" in t,
      "a click on your guild: its chat – each name a link (%s)" % t)
check(ev('W.GuildLog().unread') == 0, "…read")
check("Night Watch" in ev('WatchXWhispers.head:GetText()') and "12 online" in ev('WatchXWhispers.sub:GetText()'), "…its name, how many online")
check(not ev('WatchXWhispers.invite:IsShown()'), "…no Invite for it")
ex('enter("omw :)")')
check(ev('SENT[#SENT][2]') == "GUILD" and ev('SENT[#SENT][1]') == "omw :)", "…Enter: to your guild")

# from another while it's open: a note, a dot
ex('NOW = NOW + 30; fire("CHAT_MSG_WHISPER", "inv pls", "Sid-Vale", "", "", "", "", 0, 0, "", 0, 17, "")')
ex('tick(0.5)')
check(ev('C("Sid-Vale").unread') == 1 and ev('WatchXWhisperNote:IsShown()'), "another while it's open: a note, not read")
check(ev('rows()').split(",")[2] == "Sid Vale*", "…first of the talks, how many new by the name (%s)" % ev('rows()'))
check(ev('row("Sid Vale").badge.text:GetText()') == "1", "…1")

# the note: click it – the window on that talk
ex('WatchXWhispers:Hide(); WatchXWhisperNote:GetScript("OnClick")(WatchXWhisperNote, "LeftButton")')
check(ev('WatchXWhispers:IsShown()') and ev('W.sel') == "Sid-Vale", "a click on the note: the window on Sid's talk")
# the icon: click it – shut, again – open
ex('WatchXChatButton:GetScript("OnClick")(WatchXChatButton, "LeftButton")')
check(not ev('WatchXWhispers:IsShown()'), "a click on the icon: shut")
ex('WatchXChatButton:GetScript("OnClick")(WatchXChatButton, "LeftButton")')
check(ev('WatchXWhispers:IsShown()'), "…again: open")

# a Battle.net friend: in the Friends tab, their whisper by their BattleTag, written back through Battle.net
ex('''BNFRIENDS = { { battleTag = "Mona#1234", bnetAccountID = 77, isAFK = false, isDND = false,
  gameAccountInfo = { isOnline = true, clientProgram = "WoW", gameAccountID = 501, characterName = "Mona-Fyr", characterLevel = 55, className = "Mage", areaName = "Tanaris" } } }
W.friendsAt = nil
BN_INVITED = nil; BNInviteFriend = function(id) BN_INVITED = id end''')
ex('NOW = NOW + 5; fire("CHAT_MSG_BN_WHISPER", "duel? :)", "Mona", "", "", "", "", 0, 0, "", 0, 40, "", 77)')
check(ev('C("BN:Mona#1234") ~= nil and C("BN:Mona#1234").lines[1].m') == "duel? :)", "a Battle.net whisper: kept by their BattleTag")
ex('W.Open("BN:Mona#1234")')
check("Mona" in ev('WatchXWhispers.head:GetText()') and "Tanaris" in ev('WatchXWhispers.sub:GetText()') and "Battle.net" in ev('WatchXWhispers.sub:GetText()'),
      "…their name and where up top (%s)" % ev('WatchXWhispers.sub:GetText()'))
check(ev('WatchXWhispers.invite:IsShown()') and ev('WatchXWhispers.more:IsShown()') and not ev('WatchXWhispers.copyB:IsShown()'),
      "…in WoW: Invite and More")
ex('WatchXWhispers.invite:GetScript("OnClick")(WatchXWhispers.invite)')
check(ev('BN_INVITED') == 501, "…Invite: through Battle.net, to the game account they're on")
ex('BN_INVITED = nil; MENU = nil; NS.ShowMenu = function(a, t, items) MENU = items end; tab("chats"); click("Mona", "RightButton")')
inv = ev('(function() for _, it in ipairs(MENU or {}) do if tostring(it[1]):find("Invite") then return it end end end)()')
check(inv is not None, "…right-click them: Invite in the menu")
ex('(function() for _, it in ipairs(MENU) do if tostring(it[1]):find("Invite") then it[2]() end end end)()')
check(ev('BN_INVITED') == 501, "…it asks them in")
ex('BNFRIENDS[1].gameAccountInfo = { isOnline = true, clientProgram = "App" }; W.friendsAt = nil; MENU = nil; click("Mona", "RightButton")')
check(ev('(function() for _, it in ipairs(MENU or {}) do if tostring(it[1]):find("Invite") then return true end end return false end)()') is False,
      "…not in WoW: no Invite")
ex('W.Open("BN:Mona#1234")')
check(not ev('WatchXWhispers.invite:IsShown()'), "…nor up top")
ex('BNFRIENDS[1].gameAccountInfo = { isOnline = true, clientProgram = "WoW", gameAccountID = 501, characterName = "Mona-Fyr", characterLevel = 55, className = "Mage", areaName = "Tanaris" }; W.friendsAt = nil; W.Paint()')
ex('enter("sure")')
check(ev('#BN_SENT') == 1 and ev('BN_SENT[1][1]') == 77 and ev('BN_SENT[1][2]') == "sure", "…Enter: through Battle.net")
ex('tab("friends")')
check(ev('row("Mona") ~= nil and row("Mona").av.state') == "wow", "…in the Friends tab, in WoW: a green dot")
check(ev('row("Mona").av.icon:GetTexture()') == "Interface\\TargetingFrame\\UI-Classes-Circles" and ev('row("Mona").av.bn:IsShown()'),
      "…in WoW: the class of the character they're on, Battle.net's mark on it")
ex('W.Open("BN:Mona#1234")')
sub = ev('WatchXWhispers.sub:GetText()')
check("mage" in sub.lower() and "Mona" in sub and ev('WatchXWhispers.av.icon:GetTexture()') == "Interface\\TargetingFrame\\UI-Classes-Circles",
      "…their talk: their character's class up top, its picture (%s)" % sub)
ex('methods.SetAtlas = function(self, a) self.__atlas = a end; BNFRIENDS[1].gameAccountInfo = { isOnline = true, clientProgram = "App" }; W.friendsAt = nil; W.Paint()')
check(ev('WatchXWhispers.av.icon.__atlas') == "Battlenet-ClientIcon-App" and ev('WatchXWhispers.av.icon:IsShown()') and ev('WatchXWhispers.av.letter:GetText()') == ""
      and not ev('WatchXWhispers.av.bn:IsShown()'), "…not in WoW: Battle.net's logo, not a letter")
ex('BNFRIENDS[1].gameAccountInfo = { isOnline = true, clientProgram = "WoW", characterName = "Mona-Fyr", characterLevel = 55, className = "Mage", areaName = "Tanaris" }; W.friendsAt = nil')
ex('tab("chats")')

# what the game's chat held already (from before you logged in): in, once
ex('''ChatFrame1.GetNumMessages = function() return #CHATHELD end
ChatFrame1.GetMessageInfo = function(self, i) return CHATHELD[i] end
CHATHELD = {
  "|cff40ff40[22:47:17] [Guild] |Hplayer:Ane-Lys:51:GUILD|h[Ane]|h: ready for ZF?|r",
  "[22:48:02] |Hplayer:Pia-Vik:52:WHISPER|h[Pia-Vik]|h whispers: got your mail?",
  "[22:48:40] To |Hplayer:Pia-Vik:53:WHISPER|h[Pia-Vik]|h: yes thanks",
  "|Hplayer:Rand-Om:54:CHANNEL|h[Rand]|h: lfg",
}''')
n = ev('W.Backfill(true)')
check(ev('C("Pia-Vik") ~= nil and #C("Pia-Vik").lines') == 2 and ev('C("Pia-Vik").lines[1].m') == "got your mail?" and ev('C("Pia-Vik").lines[2].me') is True,
      "the game's chat: whispers in and out, in their talk (%s)" % n)
g = ev('W.GuildLog().lines[#W.GuildLog().lines].m')
check(any(ev('W.GuildLog().lines[%d].m' % i) == "ready for ZF?" for i in range(1, ev('#W.GuildLog().lines') + 1)), "…your guild's lines too")
check(ev('W.Backfill(true)') == 0, "…once: not again")
G0 = ev('#W.GuildLog().lines')

# any size: its corner, kept; big at a click, and back; as see-through as picked
ex('WatchXWhispers:SetSize(900, 700); WatchXWhispers.grip:GetScript("OnMouseUp")(WatchXWhispers.grip)')
check(list(ev('NS.db.whispersSize').values()) == [900, 700], "dragged bigger: its size kept")
check(ev('W.fit') == 13 and ev('#WatchXWhispers.rows') >= 13, "…more names fit on the left (%s)" % ev('W.fit'))
# the tabs up on the title's row, beside "Chat" (a row more for the list); how many new after them
check(ev('select(2, WatchXWhispers.tabRow:GetPoint(1)) == WatchXWhispers.plateText'),
      "the tabs up beside the title")
check('"Chat: snappier, the tabs up top"' in ui_source() and "quick to open with tabs up top" in open(os.path.join(ROOT, "README.md"), encoding="utf-8").read(),
      "snappier, the tabs up top: in What's new and the README")
ex('W.Maximize()')
check(ev('WatchXWhispers.max') is True and ev('WatchXWhispers:GetWidth()') > 1500 and not ev('WatchXWhispers.grip:IsShown()'),
      "the square by the X: as big as the screen allows")
ex('WatchXWhispers.maxB:GetScript("OnClick")(WatchXWhispers.maxB)')
check(not ev('WatchXWhispers.max') and ev('WatchXWhispers:GetWidth()') == 900 and ev('WatchXWhispers:GetHeight()') == 700, "…again: back to its size")
check(ev('WatchXWhispers.alpha') == 1, "solid to begin with")
ex('NS.db.whispersAlpha = 0.96; W.ApplyAlpha()')
check(ev('WatchXWhispers.alpha') == 0.96, "96 %: the background as see-through")
ex('NS.db.whispersAlpha = 0.6; W.ApplyAlpha()')
check(ev('WatchXWhispers.alpha') == 0.92, "60 % from before: no more than what can be read through")
ex('WatchXWhispers:SetSize(900, 1300)')   # (tall from here on: every chat in view, headings and all)
ex('NS.db.whispersAlpha = nil; W.ApplyAlpha()')

# guild members who whisper you: marked Guild – one offline too
ex('NOW = NOW + 5; W.rosterAt = nil; fire("CHAT_MSG_WHISPER", "u coming?", "Old-Timer", "", "", "", "", 0, 0, "", 0, 60, "")')
ex('NOW = NOW + 1; fire("CHAT_MSG_WHISPER", "ty for the tank", "Bram-Stone", "", "", "", "", 0, 0, "", 0, 61, "Player-1-00CD")')
ex('W.Paint()')
check("Guild" in (ev('row("Old Timer").mark:GetText()') or "") and "Guild" in (ev('row("Bram Stone").mark:GetText()') or ""),
      "one in your guild whispers you: Guild by the name – online or not")
check("Guild" not in (ev('row("Ola Nord").mark:GetText()') or ""), "…not by one who isn't")
ex('click("Old Timer")')
check("Member" in ev('WatchXWhispers.sub:GetText()') and "offline" in ev('WatchXWhispers.sub:GetText()') and "Guild" in ev('WatchXWhispers.head:GetText()'),
      "…up top: their rank (offline) (%s)" % ev('WatchXWhispers.sub:GetText()'))

# the list's headings, in words: New, Favourites, Recent, History; the newest first in each
def heads(): return ev('(function() local t = {} for _, h in ipairs(WatchXWhispers.heads) do if h:IsShown() then t[#t + 1] = bare(h.fs:GetText()) end end return table.concat(t, ",") end)()')
order = ev('rows()').split(",")
order = [o.rstrip("*") for o in order]
check(order[0] == "Night Watch" and order[1] == "Party / Raid" and order[2] == "Bram Stone" and order[3] == "Old Timer", "newest first, under your guild's and group's chat (%s)" % order)
ex('W.SetFav("Ola-Nord", true); W.Paint()')
order = ev('rows()').split(",")
bare_order = [o.rstrip("*") for o in order]
check(heads() == "New,Favourites,Recent" and bare_order.index("Bram Stone") < bare_order.index("Ola Nord") < bare_order.index("Kari Heal"),
      "a favourite: under its own heading, after the new ones, before the rest (%s: %s)" % (heads(), order))
check("|T" not in (ev('row("Ola Nord").mark:GetText()') or "") + ev('row("Ola Nord").name:GetText()'), "…no star to wonder about in the list")
ex('click("Ola Nord")')
check("RaidTargetingIcon_1" in ev('WatchXWhispers.head:GetText()'), "…a star by the name up top")
ex('MENU = nil; NS.ShowMenu = function(a, t, items) MENU = items end; WatchXWhispers.more:GetScript("OnClick")(WatchXWhispers.more)')
more = list(ev('(function() local t = {} for i, it in ipairs(MENU) do t[i] = tostring(it[1]) end return t end)()').values())
check(more[0] == "Take off favourites" and "Put on your Good list" in more and "Copy the chat" in more, "…More: favourite, Good, copy (%s)" % more)
ex('MENU[1][2]()')
check(not ev('W.IsFav("Ola-Nord")') and "Favourites" not in heads(), "…click it: no longer a favourite, back in its place (%s)" % heads())
# nothing said for a week: in History, folded – a click on it shows them; found by a search all the same
ex('OLA_LAST = C("Ola-Nord").last; C("Ola-Nord").last = NOW - 8 * 86400; W.sel = "#guild"; W.Paint()')
check("History  1" in heads() and ev('row("Ola Nord")') is None, "a week with nothing said: in History, folded (%s)" % heads())
ex('for _, h in ipairs(WatchXWhispers.heads) do if h:IsShown() and h.folds then HIST = h end end; HIST:GetScript("OnClick")(HIST)')
check(ev('row("Ola Nord") ~= nil'), "…a click: shown")
ex('W.histOpen = nil; W.query = "ola"')
check(ev('#W.Entries()') == 1 and ev('W.Entries()[1].k') == "Ola-Nord", "…folded, a search finds them still")
ex('W.query = nil; C("Ola-Nord").last = OLA_LAST; W.sel = "Ola-Nord"; W.Paint()')
# another character's guild's lines (from the game's chat windows): not in this guild's chat; kept, only not shown
ex('''local g = W.GuildLog().lines
g[#g + 1] = { t = NOW, m = "other guild hello", w = "Far-Stranger" }
g[#g + 1] = { t = NOW, m = "old guild hello", w = "Bram-Stone", g = "Day Watch" }
W.rosterAt = nil; GSEEN = "" for _, l in ipairs(W.GuildLines()) do GSEEN = GSEEN .. l.m .. "\\n" end
g[#g] = nil; g[#g] = nil''')
check("other guild hello" not in ev('GSEEN') and "old guild hello" not in ev('GSEEN') and "anyone for BRD?" in ev('GSEEN'), "your guild's chat: only the guild you're in on this character")
ex('MENU = nil; NS.ShowMenu = function(a, t, items) MENU = items end; click("Ola Nord", "RightButton")')
def menu_has(word): return ev('(function() for _, it in ipairs(MENU or {}) do if tostring(it[1]):find("%s") then return true end end return false end)()' % word) is True
check(menu_has("Invite") and menu_has("Add friend"), "right-click one who whispered you: Invite, Add friend")
ex('FRIEND_ADDED = nil; C_FriendList.AddFriend = function(n) FRIEND_ADDED = n end; (function() for _, it in ipairs(MENU) do if tostring(it[1]):find("Add friend") then it[2]() end end end)()')
check(ev('FRIEND_ADDED') == "Ola-Nord", "…Add friend: onto the game's friends list (%s)" % ev('FRIEND_ADDED'))
ex('MENU = nil; tab("friends"); click("Tor Tank", "RightButton"); tab("chats")')
check(menu_has("Invite") and not menu_has("Add friend"), "…a friend already: Invite, no Add friend")
ex('MENU = nil; click("Ola Nord", "RightButton")')
check(ev('MENU ~= nil and MENU[1][1]:find("Favourite") ~= nil'), "right-click a name: Favourite first in its menu")
ex('MENU[1][2]()')
check(ev('W.IsFav("Ola-Nord")') is True, "…a click: a favourite")
ex('W.SetFav("Tor-Tank", true)')
check(ev('C("Tor-Tank") ~= nil and W.IsFav("Tor-Tank")') is True, "a friend with no talk yet: a favourite all the same")
ex('NS.db.whispersKeep = "always"; NOW = NOW + 40 * 86400; W.Prune(); NOW = NOW - 40 * 86400; NS.db.whispersKeep = nil')
check(ev('C("Tor-Tank") ~= nil'), "…kept however old")

# copy: a line's time – that line; the button – the whole talk; links
ex('click("Night Watch")')
t = ev('talk()')
check("|Haddon:WatchX:copy:" in t, "each line's time: a link to copy it")
ex('W.LinkClick(WatchXWhispers.msg, "addon:WatchX:copy:1", "", "LeftButton")')
c = ev('WatchXChatCopyText:GetText()')
check(ev('WatchXChatCopy:IsShown()') and "ready for ZF?" in c and "[42:Ane Lys]: " in c and "|" not in c and "\n" not in c, "a click on a time: that line in a box to copy, as plain words (%s)" % c)
ACC = ev('(function() local a = NS.C.accent return ("|cff%02x%02x%02x"):format(a[1] * 255, a[2] * 255, a[3] * 255) end)()')
check(ev('W.mark') == 1 and (ACC + "» ") in ev('talk()') and ev('select(2, WatchXChatCopy:GetSize())') == 120, "…the line marked in the talk (the look's accent, an arrow), the box small")
ex('IsControlKeyDown = function() return true end; WatchXChatCopyText:GetScript("OnKeyDown")(WatchXChatCopyText, "C"); IsControlKeyDown = function() return false end')
check("Copied" in ev('WatchXChatCopy.hint:GetText()'), "…Ctrl+C: \"Copied\"")
ex('tick(1)')
check(not ev('WatchXChatCopy:IsShown()') and ev('W.mark') is None and "» " not in ev('talk()'), "…then the box away, the line as it was")
ex('W.LinkClick(WatchXWhispers.msg, "addon:WatchX:copy:1", "", "LeftButton")')
ex('WatchXChatCopy:Hide(); WatchXWhispers.copyB:GetScript("OnClick")(WatchXWhispers.copyB)')
c = ev('WatchXChatCopyText:GetText()')
check(ev('WatchXChatCopy:IsShown()') and "anyone for BRD?" in c and "me!" in c and "\n" in c, "the copy button: the whole talk (%s)" % c[:80])
check("mark what you want" in ev('WatchXChatCopy.hint:GetText()') and ev('W.mark') is None and ev('select(2, WatchXChatCopy:GetSize())') == 320,
      "…mark what you want of it with the mouse; no line marked, the big box")
ex('WatchXChatCopy:Hide()')
ex('NOW = NOW + 2; fire("CHAT_MSG_GUILD", "guide: https://example.org/bis?x=1 gl", "Bram-Stone", "", "", "", "", 0, 0, "", 0, 70, "Player-1-00CD"); W.Paint()')
t = ev('talk()')
check("|Haddon:WatchX:url:https://example.org/bis?x=1|h[https://example.org/bis?x=1]|h" in t, "a web address: blue, a link")
ex('W.LinkClick(WatchXWhispers.msg, "addon:WatchX:url:https://example.org/bis?x=1", "", "LeftButton")')
check(ev('WatchXChatCopyText:GetText()') == "https://example.org/bis?x=1", "…click it: the address to copy")
ex('WatchXChatCopy:Hide(); W.LinkClick(WatchXWhispers.msg, "player:Bram-Stone", "", "LeftButton")')
check(ev('W.sel') == "Bram-Stone", "a click on a name in the talk: write to them")
ex('ITEMREF = nil; SetItemRef = function(l, t, b) ITEMREF = l end; W.LinkClick(WatchXWhispers.msg, "item:19019", "|cffff8000|Hitem:19019|h[Thunderfury]|h|r", "LeftButton")')
check(ev('ITEMREF') == "item:19019", "an item's link: the game shows it")
ex('FOCUS = nil; methods.SetFocus = function(self) FOCUS = self end; methods.HasFocus = function(self) return FOCUS == self end')
ex('methods.ClearFocus = function(self) if FOCUS == self then FOCUS = nil end end; IsShiftKeyDown = function() return true end; WatchXWhispersInput:SetText("")')
ex('W.LinkClick(WatchXWhispers.msg, "item:19019", "|cffff8000|Hitem:19019|h[Thunderfury]|h|r", "LeftButton"); IsShiftKeyDown = function() return false end')
check(ev('WatchXWhispersInput:GetText()') == "|cffff8000|Hitem:19019|h[Thunderfury]|h|r", "shift-click an item's link: it into your line")
ex('WatchXWhispersInput:SetText(""); WatchXWhispersInput:SetFocus()')
check(ev('W.InsertLink("|cff1eff00|Hitem:2589|h[Linen Cloth]|h|r")') is True and "Linen Cloth" in ev('WatchXWhispersInput:GetText()'),
      "an item shift-clicked in your bags while you write: into your line")
ex('WatchXWhispersInput:ClearFocus(); WatchXWhispersInput:SetText("")')
check(ev('W.InsertLink("x")') is False, "…not while you aren't writing in it")
# a link put in the game's newer way (another addon's quest window calls it straight): into your line too – a click
# that goes through both ways (one calls the other): in once
ex('for _, h in ipairs(HOOKS) do if h[1] == ChatFrameUtil and h[2] == "InsertLink" then UTILHOOK = h[3] end end')
check(ev('UTILHOOK ~= nil'), "the game's newer link way (other addons' windows): caught too")
ex('WatchXWhispersInput:SetText(""); WatchXWhispersInput:SetFocus()')
ex('UTILHOOK("|cffffff00|Hquest:123|h[A Quest]|h|r"); W.InsertLink("|cffffff00|Hquest:123|h[A Quest]|h|r")')
got = ev('WatchXWhispersInput:GetText()') or ""
check(got.count("[A Quest]") == 1, "…one click through both ways: in once (%r)" % got)
ex('WatchXWhispersInput:ClearFocus(); WatchXWhispersInput:SetText("")')
# the line at the bottom: never takes your keys by itself (W A S D walk) – Enter while the window's open: the line;
# Enter again: sent (if you wrote something), the keys back
ex('''OVR = {}; SetOverrideBindingClick = function(owner, prio, key, btn) OVR[key] = btn end
ClearOverrideBindings = function(owner) OVR = {} end
GetBindingKey = function(cmd) if cmd == "OPENCHAT" then return "ENTER", "NUMPADENTER" end end
WatchXWhispers:Hide(); W.sel = "Kari-Heal"; FOCUS = nil; W.Open()''')
check(ev('FOCUS') is None, "the window opens: the line not taken – you walk with W A S D")
check(ev('OVR.ENTER') == "WatchXChatEnter" and ev('OVR.NUMPADENTER') == "WatchXChatEnter", "…the game's chat keys (Enter) point at the window's line while it's open")
ex('FOCUS = nil; click("Ola Nord")')
check(ev('FOCUS') is None, "click a talk: still your keys")
ex('WatchXChatEnter:GetScript("OnClick")(WatchXChatEnter, "LeftButton")')
check(ev('FOCUS == WatchXWhispersInput'), "Enter: the line, to write in")
n0 = ev('#SENT')
ex('WatchXWhispersInput:SetText("one"); WatchXWhispersInput:GetScript("OnEnterPressed")(WatchXWhispersInput)')
check(ev('#SENT') == n0 + 1 and ev('FOCUS') is None and ev('WatchXWhispersInput:GetText()') == "", "…Enter again: sent – the keys back, you walk again")
ex('WatchXChatEnter:GetScript("OnClick")(WatchXChatEnter, "LeftButton"); WatchXWhispersInput:GetScript("OnEnterPressed")(WatchXWhispersInput)')
check(ev('#SENT') == n0 + 1 and ev('FOCUS') is None, "…Enter on an empty line: nothing sent, the keys back")
check("Enter: write to" in ev('WatchXWhispersInput.hint:GetText()'), "…the line says so (%s)" % ev('WatchXWhispersInput.hint:GetText()'))
ex('WatchXChatEnter:GetScript("OnClick")(WatchXChatEnter, "LeftButton"); W.OnEvent("PLAYER_REGEN_DISABLED")')
check(ev('FOCUS') is None, "a fight starts, nothing written: the keys back to you")
ex('WatchXWhispersInput:SetFocus(); WatchXWhispersInput:SetText("brb"); W.OnEvent("PLAYER_REGEN_DISABLED")')
check(ev('FOCUS == WatchXWhispersInput'), "…something written: kept")
ex('WatchXWhispersInput:SetText(""); WatchXWhispers:Hide()')
check(ev('FOCUS') is None and ev('next(OVR)') is None, "the window shut: the keys back, Enter the game's chat again")
ex('InCombatLockdown = function() return true end; W.Open()')
check(ev('next(OVR)') is None, "opened in a fight: Enter left as it is (the game's rule)")
ex('InCombatLockdown = function() return false end; fire("PLAYER_REGEN_ENABLED")')
check(ev('OVR.ENTER') == "WatchXChatEnter", "…after it: Enter the line's")
ex('WatchXWhispers:Hide(); W.Open("Kari-Heal", true)')
check(ev('FOCUS == WatchXWhispersInput'), "/wx w Name (to write to them): the line at once")
# writing: the line in the talk's colour – its edge bright, the field tinted, your words in it; else quiet
ex('''OLD_CT, OLD_TC = methods.SetColorTexture, methods.SetTextColor
methods.SetColorTexture = function(self, r, g, b, a) self.__ct = { r, g, b, a } end
methods.SetTextColor = function(self, r, g, b, a) self.__tc = { r, g, b, a } end
local i = WatchXWhispersInput; i:SetText(""); i:GetScript("OnEditFocusGained")(i)''')
def col(x): return [round(v, 2) for v in ev('(function() local c = %s return { c[1], c[2], c[3], c[4] or 1 } end)()' % x).values()]
GLOW, EDGE = 'WatchXWhispers.bar.glow.fill[1].__vc', 'WatchXWhispers.bar.edges[%d].__vc'
FD = [v for v in ev('NS.C.field').values()]
def tint(c): return [round(f * 0.88 + x * 0.12, 2) for f, x in zip(FD, c)] + [1]   # (drawn solid: the field, the colour mixed in)
check(not ev('WatchXWhispers.bar.glow.hidden') and col(GLOW) == tint([1, 0.5, 1]),
      "writing to Kari: the field tinted a whisper's pink (%s)" % col(GLOW))
check(col(EDGE % 1) == [1, 0.5, 1, 1] and col(EDGE % 8) == [1, 0.5, 1, 1], "…its edge pink and bright, all round")
check(col('WatchXWhispersInput.__tc')[:3] == [1, 0.5, 1] and ev('WatchXWhispersInput.live:IsShown()') and "Writing" in ev('WatchXWhispersInput.live:GetText()'),
      "…your words pink, \"Writing – Enter sends\" on the empty line")
ex('local i = WatchXWhispersInput; i:SetText("hi"); i:GetScript("OnTextChanged")(i)')
check(not ev('WatchXWhispersInput.live:IsShown()'), "…a word in it: that gone")
ex('W.sel = W.GUILD; W.Paint()')
check(col(GLOW) == tint([0.25, 1, 0.25]) and col(EDGE % 2) == [0.25, 1, 0.25, 1], "…your guild's chat while writing: its green")
ex('W.sel = "BN:Mona#1234"; W.Paint()')
check(col(GLOW) == tint([0, 1, 0.96]), "…a Battle.net friend: Battle.net's blue")
ex('local i = WatchXWhispersInput; i:SetText(""); FOCUS = nil; i:GetScript("OnEditFocusLost")(i)')
FE = [round(v, 2) for v in ev('NS.C.fieldEdge').values()] + [1]
TX = [round(v, 2) for v in ev('NS.C.text').values()]
check(ev('WatchXWhispers.bar.glow.hidden') and col(EDGE % 1) == FE and col(EDGE % 6) == FE
      and col('WatchXWhispersInput.__tc')[:3] == TX and not ev('WatchXWhispersInput.live:IsShown()'),
      "Enter (the keys back): the field quiet again – its own dim edge, plain words")
ex('methods.SetColorTexture = OLD_CT; methods.SetTextColor = OLD_TC; W.sel = "Kari-Heal"')   # (the harness's own back)
ex('WatchXWhispersInput:ClearFocus(); WatchXWhispers:Hide(); W.Open()')
tipped = ev('(function() local got; local o = GameTooltip.SetHyperlink; GameTooltip.SetHyperlink = function(self, l) got = l end; WatchXWhispers.msg:GetScript("OnHyperlinkEnter")(WatchXWhispers.msg, "item:19019", "x"); GameTooltip.SetHyperlink = o; return got end)()')
check(tipped == "item:19019", "point at an item's link: its tooltip")

# Twitch's words as pictures (case as on Twitch) – switch them off: words
p = ev('W.Pretty("KEKW Kappa ez EZ monkaS!")')
check(p.count("|T") == 4 and "Emoji\\1f923" in p and "Emoji\\1f60f" in p and " ez " in p, "KEKW, Kappa, EZ, monkaS as pictures – \"ez\" left (%s)" % p)
codes = list(ev('(function() local t = {} for i, e in ipairs(W.TWITCH) do t[i] = e[1] end return t end)()').values())
check(all(os.path.exists(ROOT + "Media/Emoji/%s.tga" % c) for c in codes), "every Twitch word's picture there")
ex('NS.db.whispersTwitch = false')
check("|T" not in ev('W.Pretty("KEKW Kappa")'), "switched off: the words as they are")
ex('NS.db.whispersTwitch = nil')

# the same guild line seen as it came and in the game's chat ("4g " / "4g"): once; times from the lines
ex('NOW = NOW + 3; fire("CHAT_MSG_GUILD", "4g ", "Bram Stone", "", "", "", "", 0, 0, "", 0, 80, "Player-1-00CD")')
check(ev('W.GuildLog().lines[#W.GuildLog().lines].m') == "4g", "kept without the space after it")
ex('CHATHELD = { "[" .. date("%H:%M:%S", NOW) .. "] |Hplayer:Bram Stone:81:GUILD|h[Bram]|h: 4g", "|Hplayer:Nils-Fe:82:WHISPER|h[Nils]|h whispers: no time on me" }')
before = ev('#W.GuildLog().lines')
ex('W.Backfill(true)')
check(ev('#W.GuildLog().lines') == before, "…in the game's chat again: not twice")
check(ev('C("Nils-Fe")') is None, "a line without its time in front: left out (it'd be put at now)")
ex('local g = W.GuildLog().lines; g[#g + 1] = { t = NOW + 1, m = "4g", w = "Bram-Stone" }')
ex('W.Prune()')
check(ev('#W.GuildLog().lines') == before, "one already there twice (an older build): once again")
check(ev('C("Pia-Vik").last') < ev('NOW') - 60, "a talk from the game's chat: when its newest line was – not now")

# scrolled up in a talk: kept where you were as lines come – "New lines" takes you down
ex('''methods.GetNumMessages = function(self) return #(self.__msgs or {}) end
methods.GetScrollOffset = function(self) return self.__off or 0 end
methods.SetScrollOffset = function(self, o) self.__off = o end
methods.ScrollToBottom = function(self) self.__off = 0 end
methods.ScrollUp = function(self) self.__off = (self.__off or 0) + 1 end
methods.ScrollDown = function(self) self.__off = math.max(0, (self.__off or 0) - 1) end
W.Open("#guild")''')
check(ev('WatchXWhispers.msg:GetScrollOffset()') == 0 and not ev('WatchXWhispers.newB:IsShown()'), "a talk opens at its end")
ex('WatchXWhispers.msg:SetScrollOffset(5); NOW = NOW + 1; fire("CHAT_MSG_GUILD", "anyone up for UBRS?", "Bram-Stone", "", "", "", "", 0, 0, "", 0, 300, ""); tick(0.3)')
check(ev('WatchXWhispers.msg:GetScrollOffset()') == 6 and ev('WatchXWhispers.newB:IsShown()'), "…scrolled up: someone writes – you stay where you were, \"New lines\" shows")
ex('WatchXWhispers.newB:GetScript("OnClick")(WatchXWhispers.newB)')
check(ev('WatchXWhispers.msg:GetScrollOffset()') == 0 and not ev('WatchXWhispers.newB:IsShown()'), "…click it: down to them")
ex('NOW = NOW + 1; fire("CHAT_MSG_GUILD", "me", "Ane-Lys", "", "", "", "", 0, 0, "", 0, 301, ""); tick(0.3)')
check(ev('WatchXWhispers.msg:GetScrollOffset()') == 0 and not ev('WatchXWhispers.newB:IsShown()'), "…at the end: a new line, still at the end")
ex('local m = WatchXWhispers.msg; m:SetScrollOffset(2); NOW = NOW + 1; fire("CHAT_MSG_GUILD", "k", "Ane-Lys", "", "", "", "", 0, 0, "", 0, 302, ""); tick(0.3); m:GetScript("OnMouseWheel")(m, -1); m:GetScript("OnMouseWheel")(m, -1); m:GetScript("OnMouseWheel")(m, -1)')
check(ev('WatchXWhispers.msg:GetScrollOffset()') == 0 and not ev('WatchXWhispers.newB:IsShown()'), "…the wheel down to the end: the button gone")
ex('WatchXWhispers.msg:SetScrollOffset(4); click("Ola Nord")')
check(ev('WatchXWhispers.msg:GetScrollOffset()') == 0, "another talk: at its end")
ex('methods.GetScrollOffset = nil; methods.SetScrollOffset = nil; methods.ScrollToBottom = nil; methods.ScrollUp = nil; methods.ScrollDown = nil; methods.GetNumMessages = nil')

# the right button through the window (to turn as you walk) – the names on the left keep theirs; in a fight: after it
ex('methods.SetPassThroughButtons = function(self, ...) self.__pass = { ... } end; WatchXWhispers.passed = nil; W.PassRight()')
passed = [ev('(%s.__pass or {})[1]' % f) for f in ("WatchXWhispers", "WatchXWhispers.msg", "WatchXWhispers.bar")]
check(passed == ["RightButton"] * 3 and ev('WatchXWhispers.rows[1].__pass') is None, "the right button through the window, the talk, the line's bar – not the names (%s)" % passed)
ex('WatchXWhispers.msg.__pass = nil; InCombatLockdown = function() return true end')
check(ev('W.PassRight()') is False and ev('WatchXWhispers.msg.__pass') is None, "…in a fight: not then (the game's rule)")
ex('InCombatLockdown = function() return false end; fire("PLAYER_REGEN_ENABLED")')
check(ev('WatchXWhispers.msg.__pass[1]') == "RightButton", "…after it")
ex('methods.SetPassThroughButtons = nil')
# one Esc: out of the chat – from the line or the search too
ex('W.Open("#guild"); WatchXWhispersInput:SetFocus(); WatchXWhispersInput:GetScript("OnEscapePressed")(WatchXWhispersInput)')
check(not ev('WatchXWhispers:IsShown()') and ev('FOCUS') is None, "Esc in the line: the chat shut, the keys back – one Esc")
ex('W.Open(); WatchXWhispersSearch:SetText("ab"); WatchXWhispersSearch:GetScript("OnEscapePressed")(WatchXWhispersSearch)')
check(not ev('WatchXWhispers:IsShown()') and ev('WatchXWhispersSearch:GetText()') == "", "…in the search: shut too")
ex('W.Open()')

# the days apart in the talk: with their dates
d0, d1, d7 = ev('W.DayName(NOW)'), ev('W.DayName(NOW - 86400)'), ev('W.DayName(NOW - 7 * 86400)')
check(d0.startswith("Today  ·  ") and d1.startswith("Yesterday  ·  ") and len(d0) > 14 and not d7.startswith(("Today", "Yesterday")) and any(ch.isdigit() for ch in d7),
      "a day apart: Today / Yesterday with its date, older ones their date (%s / %s / %s)" % (d0, d1, d7))
check(ev('W.DayName(NOW - 400 * 86400)')[-4:].isdigit(), "…another year's: the year too (%s)" % ev('W.DayName(NOW - 400 * 86400)'))
check(" 0" not in ev('W.DayName(os.time({ year = 2026, month = 12, day = 3, hour = 12 }), os.time({ year = 2026, month = 12, day = 20, hour = 12 }))'), "…no leading nought (3 Dec, not 03 Dec)")

# the icon: WatchX's eye with a bubble; point at it – who's written; the note pops out of it
check(ev('WatchXChatButton.icon:GetTexture()').endswith("Media\\Icons\\chat"), "the icon: WatchX's own, with a speech bubble")
check(os.path.exists(ROOT + "Media/Icons/chat.tga"), "…its picture there")
ex('NOW = NOW + 5; WatchXWhispers:Hide(); fire("CHAT_MSG_WHISPER", "gz on 60!", "Sid-Vale", "", "", "", "", 0, 0, "", 0, 90, "")')
TIP = ev('(function() local t = {} local o1, o2, o3 = GameTooltip.AddLine, GameTooltip.AddDoubleLine, GameTooltip.SetText; GameTooltip.AddLine = function(self, s) t[#t + 1] = s end; GameTooltip.AddDoubleLine = function(self, a, b) t[#t + 1] = a .. "|" .. b end; GameTooltip.SetText = function(self, s) t[#t + 1] = s end; WatchXChatButton:GetScript("OnEnter")(WatchXChatButton); GameTooltip.AddLine, GameTooltip.AddDoubleLine, GameTooltip.SetText = o1, o2, o3; return table.concat(t, "\\n") end)()')
check("new whisper" in TIP and "Sid Vale" in TIP and "gz on 60!" in TIP, "point at the icon: who's written and what (%s)" % TIP.replace("\n", " / "))
check(ev('WatchXWhisperNote:IsShown() and WatchXWhisperNote.byIcon') is True, "the note pops out of the icon")
check(not ev('WatchXWhisperNote.icon:IsShown()') and ev('WatchXWhisperNote:GetWidth()') <= ev('W.NOTE_MAX_W'), "…by the icon: no second icon in it, no wider than its words")
ex('methods.GetUnboundedStringWidth = function(self) return #((self.__text or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) * 6 end; NOW = NOW + 5; fire("CHAT_MSG_WHISPER", "ok", "Sid-Vale", "", "", "", "", 0, 0, "", 0, 92, "")')
w_short = ev('WatchXWhisperNote:GetWidth()')
check(w_short < 200, "…a short one: a small note, no empty dark (%s wide)" % w_short)
ex('NOW = NOW + 5; fire("CHAT_MSG_WHISPER", "' + "so here is a very long whisper that goes on and on about the run tonight and who brings what" + '", "Sid-Vale", "", "", "", "", 0, 0, "", 0, 93, "")')
pv = ev('WatchXWhisperNote.text:GetText()')
check(pv.endswith("…") and len(pv) <= ev('W.NOTE_PREVIEW') + 3 and ev('WatchXWhisperNote:GetWidth()') == ev('W.NOTE_MAX_W'), "…a long one: a look at it (%s), the note no wider than %s" % (pv, ev('W.NOTE_MAX_W')))
ex('methods.GetUnboundedStringWidth = nil')
check("Shift-drag" in TIP, "…and how to move it")
ex('IsShiftKeyDown = function() return false end; WatchXChatButton.unlocked = nil; NS.db.whispersButtonPoint = nil; WatchXChatButton:GetScript("OnDragStart")(WatchXChatButton)')
check(not ev('WatchXChatButton.dragging'), "drag the icon (no shift): it stays where it is")
ex('IsShiftKeyDown = function() return true end; WatchXChatButton:GetScript("OnDragStart")(WatchXChatButton)')
check(ev('WatchXChatButton.dragging') is True, "shift-drag it: it moves")
ex('WatchXChatButton:GetScript("OnDragStop")(WatchXChatButton); IsShiftKeyDown = function() return false end')
check(ev('WatchXChatButton.dragging') is None and ev('NS.db.whispersButtonPoint ~= nil'), "…let go: kept where you put it")
ex('NS.db.whispersNoteAt = "own"; WatchXWhisperNote:Hide(); NOW = NOW + 5; fire("CHAT_MSG_WHISPER", "hello?", "Sid-Vale", "", "", "", "", 0, 0, "", 0, 91, "")')
check(ev('WatchXWhisperNote:IsShown()') and not ev('WatchXWhisperNote.byIcon'), "…or in its own place (Settings > Chat)")
ex('NS.db.whispersNoteAt = nil; WatchXWhisperNote:Hide()')

# old talks (from the game's chat, before WatchX knew them): their class from their name's colour there – a round
# class picture, not a letter; one in your guild, offline: from its list
ex('RAID_CLASS_COLORS = { PALADIN = { r = 0.96, g = 0.55, b = 0.73, colorStr = "fff48cba" }, WARRIOR = { r = 0.78, g = 0.61, b = 0.43, colorStr = "ffc69b6d" }, MAGE = { r = 0.25, g = 0.78, b = 0.92, colorStr = "ff3fc7eb" } }')
ex('C("Pia-Vik").class = nil')
ex('CHATHELD = { "[" .. date("%H:%M:%S", NOW - 30) .. "] |Hplayer:Vera Lux:95:WHISPER|h[|cff8b8b8b46|r:|cfff48cbaVera Lux|r]|h whispers: got a sec?", "[22:48:02] |Hplayer:Pia-Vik:52:WHISPER|h[|cffc69b6dPia|r]|h whispers: got your mail?" }')
ex("W.Backfill(true); W.Open()")
check(ev('C("Vera-Lux") ~= nil and C("Vera-Lux").class') == "PALADIN", "a talk from the game's chat: their class from their name's colour (%s)" % ev('C("Vera-Lux") and C("Vera-Lux").class'))
check(ev('C("Pia-Vik").class') == "WARRIOR", "…one already kept, without a class: it now")
check(ev('row("Vera Lux") ~= nil and row("Vera Lux").av.icon:IsShown()') and ev('row("Vera Lux").av.letter:GetText()') == "", "…a round class picture, not a letter")
check(ev('row("Old Timer") ~= nil and row("Old Timer").av.icon:IsShown()'), "one in your guild, offline: their class from its list")

# search: in your guild a name, class, zone, rank or level; in your chats and friends a name – Enter: the one found
ex('W.Open(); function search(t) WatchXWhispersSearch:SetText(t); WatchXWhispersSearch:GetScript("OnTextChanged")(WatchXWhispersSearch) end')
ex('tab("guild"); search("druid")')
check(ev('rows()') == "Ane Lys", "Guild, \"druid\": the druids online – your guild's chat not on top while you search (%s)" % ev('rows()'))
ex('search("officer")')
check(ev('rows()') == "Bram Stone", "…\"officer\": by rank (%s)" % ev('rows()'))
ex('search("ASHEN")')
check(ev('rows()') == "Ane Lys", "…\"ASHEN\": by zone, any case (%s)" % ev('rows()'))
ex('search("42")')
check(ev('rows()') == "Ane Lys", "…\"42\": by level (%s)" % ev('rows()'))
ex('search("nobody")')
check(ev('rows()') == "" and "Nobody found" in ev('WatchXWhispers.none:GetText()') and ev('WatchXWhispers.none:IsShown()'), "…nobody: said so")
ex('search("bram"); WatchXWhispersSearch:GetScript("OnEnterPressed")(WatchXWhispersSearch)')
check(ev('W.sel') == "Bram-Stone", "…Enter, one found: theirs")
ex('tab("chats")')
check(ev('WatchXWhispersSearch:GetText()') == "" and ev('W.query') is None and ev('rows()').startswith("Night Watch"), "another tab: the search empty again")
for box in ("WatchXWhispersSearch", "WatchXWhispersInput"):   # its grey hint: held inside the box (cut at its right edge, never over it)
    check(ev(box + '.hint:GetNumPoints()') == 2 and ev('(' + box + '.hint:GetPoint(2))') == "RIGHT", "%s: its hint kept inside the box (%s)" % (box, ev(box + '.hint:GetNumPoints()')))
ex('tab("guild")')
check(len(ev('WatchXWhispersSearch.hint:GetText()')) <= 28, "Guild: a short search hint (%s)" % ev('WatchXWhispersSearch.hint:GetText()'))
ex('tab("chats")')
ex('search("kari")')
check(ev('rows()') == "Kari Heal", "Chats, \"kari\": her talk (%s)" % ev('rows()'))
ex('tab("friends"); search("tank")')
check(ev('rows()').endswith("Tor Tank") and "," not in ev('rows()'), "Friends, \"tank\" (%s)" % ev('rows()'))
ex('tab("chats")')

# your party's / raid's chat: on top under your guild's while you're in a group – read it, write to it
ex('INGROUP, INRAID = true, false; IsInGroup = function() return INGROUP end; IsInRaid = function() return INRAID end; GetNumGroupMembers = function() return INRAID and 12 or 4 end')
ex('NOW = NOW + 5; fire("CHAT_MSG_PARTY_LEADER", "pull in 5 :)", "Ane-Lys", "", "", "", "", 0, 0, "", 0, 200, "")')
ex('fire("CHAT_MSG_PARTY", "rdy", "Rikerud-Strand", "", "", "", "", 0, 0, "", 0, 201, "")')
g = ev('W.GroupLog()')
check(ev('#W.GroupLog().lines') == 2 and ev('W.GroupLog().lines[1].c') == "PARTY_LEADER" and ev('W.GroupLog().lines[2].me') is True,
      "your party's chat: kept, the leader's line as the leader's, yours as yours")
check(ev('W.GroupLog().unread') == 1 and ev('badge()') == ev('badge()'), "…one new from them")
TIPG = ev('(function() local t = {} local o = GameTooltip.AddLine; GameTooltip.AddLine = function(self, s) t[#t + 1] = s end; WatchXChatButton:GetScript("OnEnter")(WatchXChatButton); GameTooltip.AddLine = o; return table.concat(t, "\\n") end)()')
check("1 new in your party's chat" in TIPG, "…point at the icon: your party's new ones too (%s)" % TIPG.replace("\n", " / "))
ex('W.Paint()')
r = ev('rows()').split(",")
check(r[0] == "Night Watch" and r[1] == "Party*" , "on top under your guild's chat (%s)" % r[:3])
# your group's picture, as your guild has its tabard
check(ev('WatchXWhispers.rows[2].av.icon:GetTexture()') == "Interface\\Icons\\INV_Misc_GroupNeedMore" and ev('WatchXWhispers.rows[2].av.icon:IsShown()')
      and ev('WatchXWhispers.rows[2].av.letter:GetText()') == "", "…a party's picture (as your guild has its tabard) – not a letter")
ex('click("Party")')
t = ev('talk()')
check(ev('W.sel') == "#group" and "pull in 5" in t and "Emoji" in t and "|r]: rdy" in t and "4 in it" in ev('WatchXWhispers.sub:GetText()'),
      "a click: its chat, how many in the group (%s)" % ev('WatchXWhispers.sub:GetText()'))
check(not ev('WatchXWhispers.invite:IsShown()') and not ev('WatchXWhispers.more:IsShown()') and ev('WatchXWhispers.copyB:IsShown()'), "…no Invite, no More: Copy")
ex('enter("omw")')
check(ev('SENT[#SENT][2]') == "PARTY" and ev('SENT[#SENT][1]') == "omw", "…Enter: to your party")
ex('INRAID = true; NOW = NOW + 5; fire("CHAT_MSG_RAID_WARNING", "STACK", "Ane-Lys", "", "", "", "", 0, 0, "", 0, 202, ""); W.Paint()')
check("Raid" in ev('WatchXWhispers.head:GetText()') and "12 in it" in ev('WatchXWhispers.sub:GetText()') and "STACK" in ev('talk()'), "a raid: its name, its warning in it")
check(ev('WatchXWhispers.av.icon:GetTexture()') == "Interface\\Icons\\INV_Misc_GroupLooking" and ev('WatchXWhispers.rows[2].av.icon:GetTexture()') == "Interface\\Icons\\INV_Misc_GroupLooking",
      "…a raid's own picture, up top and on the left")
ex('enter("ok")')
check(ev('SENT[#SENT][2]') == "RAID", "…Enter: to your raid")
ex('INGROUP, INRAID = false, false; NOW = NOW + 7200; W.sel = nil; W.Paint()')
check(ev('row("Party / Raid") ~= nil') and "Not in a group" in ev('row("Party / Raid").prev:GetText()'), "out of a group (an hour after its last line): still there, \"Not in a group\"")
check(ev('row("Party / Raid").av.icon:GetTexture()') == "Interface\\Icons\\INV_Misc_GroupNeedMore" and ev('row("Party / Raid").av:GetAlpha()') < 0.6,
      "…the party's picture faded")
ex('NS.db.whispersGroup = false; INGROUP = true; fire("CHAT_MSG_PARTY", "x", "Ane-Lys", "", "", "", "", 0, 0, "", 0, 203, "")')
check(ev('#W.GroupLog().lines') == 3 and ev('W.GroupTab()') is False, "switched off: not kept, not there")
ex('NS.db.whispersGroup = nil; INGROUP = false; NOW = NOW - 7200 - 15')

# KOS / Good / Avoid by the name
ex('NS.SetGood("Kari Heal", true); NS.SetKOS("Sid-Vale", true)')
check("Good" in (ev('(W.Mark("Kari-Heal"))') or ""), "Good by Kari's name")
check("KOS" in (ev('(W.Mark("Sid-Vale"))') or ""), "KOS by Sid's name")
check(ev('(W.Mark("Ola-Nord"))') is None, "nothing by Ola's")
ex('W.Open("Kari-Heal")')
ex('MENU = nil; WatchXWhispers.more:GetScript("OnClick")(WatchXWhispers.more)')
check("Good" in ev('WatchXWhispers.head:GetText()') and menu_has("Take off your Good list") and menu_has("Player card"), "…by her name up top; More: take it off, her card")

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
G0 = ev('#W.GuildLog().lines')
ex('NS.db.whispersOn = nil; NS.db.whispersGuild = false; fire("CHAT_MSG_GUILD", "x", "Bram-Stone", "", "", "", "", 0, 0, "", 0, 22, "")')
check(ev('#W.GuildLog().lines') == G0, "your guild's chat switched off: not kept")
ex('NS.db.whispersGuild = nil; W.RefreshButton()')

# 500 lines each; a month (a week, 3 months, always)
ex('for i = 1, 510 do fire("CHAT_MSG_WHISPER", "line " .. i, "Spam-Mer", "", "", "", "", 0, 0, "", 0, 100 + i, "") end')
check(ev('#C("Spam-Mer").lines') == 500 and ev('C("Spam-Mer").lines[1].m') == "line 11", "500 lines each, the newest")
ex('NOW = NOW + 8 * 86400; W.Prune()')
check(ev('C("Spam-Mer")') is not None and ev('#W.GuildLog().lines') == G0, "8 days later: all still kept (a month)")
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
check(ev('WatchXWhispersOptions.alpha ~= nil') and ev('WatchXWhispersOptions.noteAt ~= nil'), "…how see-through, where the note shows")
check(ev('(function() for _, cb in ipairs(WatchXWhispersOptions.switches) do if cb.key == "whispersTwitch" then return true end end end)()') is True, "…Twitch's words: a switch")
check(ev('(function() for _, cb in ipairs(WatchXWhispersOptions.switches) do if cb.key == "whispersGroup" then return true end end end)()') is True, "…your group's chat: a switch")
# a key for the chat: the game's Key Bindings (Bindings.xml) or Settings > Chat – click, press the key
binds = open(ROOT + "Bindings.xml", encoding="utf-8").read()
check('name="CLICK WatchXChatKey:Keybind"' in binds and ev('_G["BINDING_NAME_CLICK WatchXChatKey:Keybind"]') == "Open / close the chat",
      "a key for the chat: in the game's Key Bindings > AddOns > WatchX")
ex('WatchXWhispers:Hide(); WatchXChatKey:GetScript("OnClick")(WatchXChatKey, "Keybind")')
check(ev('WatchXWhispers:IsShown()'), "…pressed: the chat opens")
ex('WatchXChatKey:GetScript("OnClick")(WatchXChatKey, "Keybind")')
check(not ev('WatchXWhispers:IsShown()'), "…again: shut")
ex(r"""
BINDS = {}
GetBindingKey = function(cmd) local out = {} for k, c in pairs(BINDS) do if c == cmd then out[#out + 1] = k end end table.sort(out) return unpack(out) end
SetBinding = function(k, c) if k then BINDS[k] = c end return true end
GetBindingAction = function(k) return BINDS[k] or "" end
GetBindingText = function(a) return a == "MOVEFORWARD" and "Move Forward" or a end
SAVED = nil; SaveBindings = function() SAVED = true end; GetCurrentBindingSet = function() return 2 end
BINDS["W"] = "MOVEFORWARD"
""")
ex('local kb = WatchXWhispersOptions.key; kb:GetScript("OnClick")(kb, "LeftButton")')
check("press a key" in str(ev('WatchXWhispersOptions.key:GetText()')), "Settings > Chat: Key – click it: press a key…")
ex('local kb = WatchXWhispersOptions.key; kb:GetScript("OnKeyDown")(kb, "W")')
check(ev('BINDS["W"]') == "MOVEFORWARD" and "W again?" in str(ev('WatchXWhispersOptions.key:GetText()')), "…W (you walk with it): not taken by mistake – again?")
ex('local kb = WatchXWhispersOptions.key; kb:GetScript("OnKeyDown")(kb, "ESCAPE")')
check(ev('BINDS["W"]') == "MOVEFORWARD" and "none" in str(ev('WatchXWhispersOptions.key:GetText()')), "…Esc: never mind")
ex('IsShiftKeyDown = function() return true end; local kb = WatchXWhispersOptions.key; kb:GetScript("OnClick")(kb, "LeftButton"); kb:GetScript("OnKeyDown")(kb, "LSHIFT"); kb:GetScript("OnKeyDown")(kb, "C"); IsShiftKeyDown = function() return false end')
check(ev('BINDS["SHIFT-C"]') == "CLICK WatchXChatKey:Keybind" and ev('SAVED') is True and ev('W.BoundKey()') == "SHIFT-C" and "SHIFT-C" in str(ev('WatchXWhispersOptions.key:GetText()')),
      "…Shift-C: the chat's key (saved), the button says it")
ex('CHATLINES = {}; local kb = WatchXWhispersOptions.key; kb:GetScript("OnClick")(kb, "LeftButton"); kb:GetScript("OnKeyDown")(kb, "W"); kb:GetScript("OnKeyDown")(kb, "W")')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check(ev('BINDS["W"]') == "CLICK WatchXChatKey:Keybind" and ev('BINDS["SHIFT-C"]') is None and "W was Move Forward" in said,
      "…W twice: now the chat's (Shift-C let go), what it was said (%s)" % said[:90])
ex('local kb = WatchXWhispersOptions.key; kb:GetScript("OnClick")(kb, "RightButton")')
check(ev('BINDS["W"]') == "MOVEFORWARD" and ev('W.BoundKey()') is None and "none" in str(ev('WatchXWhispersOptions.key:GetText()')), "…right-click: no key – W walks again")
ex('InCombatLockdown = function() return true end; CHATLINES = {}')
check(ev('W.SetKey("K")') is False and ev('BINDS["K"]') is None, "…not in a fight (the game's rule)")
ex('InCombatLockdown = function() return false end; W.SetKey("K")')
TIPK = ev('(function() local t = {} local o = GameTooltip.AddLine; GameTooltip.AddLine = function(self, s) t[#t + 1] = s end; WatchXChatButton:GetScript("OnEnter")(WatchXChatButton); GameTooltip.AddLine = o; return table.concat(t, "\\n") end)()')
check("Key: K" in TIPK, "the icon's tip: its key")
ex('W.SetKey(nil)')
# opened, no one asked for: who wrote to you last – one who wrote while it was shut, one not read first
ex('WatchXWhispers:Show(); W.tab = "guild"; W.sel = W.GUILD; W.Paint(); NOW = NOW + 5; WatchXWhispers:Hide()')
ex('NOW = NOW + 5; fire("CHAT_MSG_WHISPER", "u there?", "Lin-Frost", "", "", "", "", 0, 0, "", 0, 91, "")')
ex('NOW = NOW + 5; fire("CHAT_MSG_WHISPER_INFORM", "omw", "Ola-Nord", "", "", "", "", 0, 0, "", 0, 92, "")')
ex('W.Open()')
check(ev('W.sel') == "Lin-Frost" and ev('W.tab') == "chats", "the chat opened (no one asked for): Lin, who wrote while it was shut – not your guild, where you left it")
check(ev('C("Lin-Frost").unread') == 0, "…read")
ex('W.tab = "guild"; W.sel = W.GUILD; W.Paint(); NOW = NOW + 5; WatchXWhispers:Hide(); NOW = NOW + 5; W.Open()')
check(ev('W.sel') == "#guild" and ev('W.tab') == "guild", "…no one new since: where you left it (your guild)")
ex('WatchXWhispers:Hide(); W.sel = nil; W.Open()')
check(ev('W.sel') == "Lin-Frost", "…nothing picked: who wrote last (Lin – not Ola, whom you wrote to after)")
ex('WatchXWhispers:Show(); W.sel = "Kari-Heal"; W.Paint(); NOW = NOW + 5; fire("CHAT_MSG_WHISPER", "inv?", "Sid-Vale", "", "", "", "", 0, 0, "", 0, 93, "")')
check(ev('W.sel') == "Kari-Heal", "…while it's open: it stays where you are (a new one is only marked)")
ex('W.tab = "guild"; W.sel = W.GUILD; W.Paint(); WatchXWhispers:Hide(); NOW = NOW + 5')
ex('fire("CHAT_MSG_WHISPER_INFORM", "1 sec", "Lin-Frost", "", "", "", "", 0, 0, "", 0, 94, "")')
check(ev('(W.LastWriter())') == "Sid-Vale" and ev('select(3, W.LastWriter())') is True, "…Sid not read: first (Lin's newer talk by yours)")
ex('W.Open()')
check(ev('W.sel') == "Sid-Vale", "…opened: Sid's")
# the reply key: the chat on who wrote to you last, the line ready – in the game's Key Bindings, or Settings > Chat
check('name="CLICK WatchXChatReply:Keybind"' in binds or 'name="CLICK WatchXChatReply:Keybind"' in open(ROOT + "Bindings.xml", encoding="utf-8").read(),
      "a reply key: in the game's Key Bindings > AddOns > WatchX")
check(ev('_G["BINDING_NAME_CLICK WatchXChatReply:Keybind"]') == "Reply to who wrote last", "…its name there")
# (Reply in a popup off: the window's way – the popup has its own test, quickreply_test.py)
ex('NS.db.whispersQuick = false')
ex('NOW = NOW + 5; fire("CHAT_MSG_WHISPER", "hey", "Lin-Frost", "", "", "", "", 0, 0, "", 0, 95, "")')
ex('WatchXWhispers:Hide(); W.tab = "guild"; W.sel = W.GUILD; FOCUS = nil; WatchXChatReply:GetScript("OnClick")(WatchXChatReply, "Keybind")')
check(ev('WatchXWhispers:IsShown()') and ev('W.sel') == "Lin-Frost" and ev('W.tab') == "chats" and ev('FOCUS') is None,
      "…pressed: the chat on Lin (who wrote last) at once, the line not yet (the key's letter, U from Shift+U, would go in it)")
ex('tick(0.1, 0.05)')
check(ev('FOCUS == WatchXWhispersInput'), "…a moment after: the line ready to write in")
ex('WatchXWhispersInput:ClearFocus(); FOCUS = nil; WatchXWhispers:Show(); W.sel = "Kari-Heal"; W.Paint(); WatchXChatReply:GetScript("OnClick")(WatchXChatReply, "Keybind"); tick(0.1, 0.05)')
check(ev('WatchXWhispers:IsShown()') and ev('W.sel') == "Lin-Frost" and ev('FOCUS == WatchXWhispersInput'), "…the window open on another: Lin's, the line ready")
ex('WatchXWhispersInput:ClearFocus(); FOCUS = nil; CHATLINES = {}; local lw = W.LastWriter; W.LastWriter = function() return nil end; R1 = W.Reply(); W.LastWriter = lw')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check(ev('R1') is False and "No one has written to you yet" in said and ev('FOCUS') is None, "…no one has written to you yet: said")
ex('BINDS["R"] = "REPLY"; GetBindingText = function(a) return a == "MOVEFORWARD" and "Move Forward" or a == "REPLY" and "Reply to a whisper" or a end')
ex('local kb = WatchXWhispersOptions.reply; kb:GetScript("OnClick")(kb, "LeftButton"); kb:GetScript("OnKeyDown")(kb, "R")')
check(ev('BINDS["R"]') == "REPLY" and "R again?" in str(ev('WatchXWhispersOptions.reply:GetText()')), "Settings > Chat: Reply key – R (the game's reply): again?")
ex('CHATLINES = {}; local kb = WatchXWhispersOptions.reply; kb:GetScript("OnKeyDown")(kb, "R")')
said = " ".join(str(v) for v in ev('CHATLINES').values()) if ev('CHATLINES') else ""
check(ev('BINDS["R"]') == "CLICK WatchXChatReply:Keybind" and ev('W.BoundKey(W.REPLYCMD)') == "R" and ev('W.BoundKey()') is None
      and "answers who wrote to you last" in said and "R" in str(ev('WatchXWhispersOptions.reply:GetText()')),
      "…twice: R answers in the chat, the chat's own key untouched (%s)" % said[:90])
TIPR = ev('(function() local t = {} local o = GameTooltip.AddLine; GameTooltip.AddLine = function(self, s) t[#t + 1] = s end; WatchXChatButton:GetScript("OnEnter")(WatchXChatButton); GameTooltip.AddLine = o; return table.concat(t, "\\n") end)()')
check("Reply: R" in TIPR, "the icon's tip: the reply key")
ex('local kb = WatchXWhispersOptions.reply; kb:GetScript("OnClick")(kb, "RightButton")')
check(ev('BINDS["R"]') == "REPLY" and ev('W.BoundKey(W.REPLYCMD)') is None and "none" in str(ev('WatchXWhispersOptions.reply:GetText()')), "…right-click: none – R the game's reply again")
ex('WatchXWhispers:Hide()')
ex('NS.db.whispersQuick = nil')
# the talk's font and size: the window's own font to begin with – pick one, and a size
ex('methods.SetFont = function(self, file, size, flags) self.__font = { file, size, flags } return true end; W.ApplyFont()')
check(ev('WatchXWhispers.msg.__font[1] == NS.FONTS.regular') and ev('W.FontName()') == "WatchX's own", "the talk's words: the window's own font to begin with")
ex('WatchXWhispersOptions.font:GetScript("OnClick")(WatchXWhispersOptions.font)')
check(ev('WatchXFontMenu ~= nil and WatchXFontMenu:IsShown()'), "Settings > Chat: Font – the list, each written in itself")
ex('WatchXFontMenu:Hide(); W.SetFont("morpheus"); W.SetFontSize(18)')
check(ev('WatchXWhispers.msg.__font[1]') == "Fonts\\MORPHEUS.TTF" and ev('WatchXWhispers.msg.__font[2]') == 18 and ev('WatchXWhispersInput.__font[2]') == 18,
      "…one picked, 18: the talk and your line in it")
check(ev('NS.db.whispersFont') == "morpheus" and ev('NS.db.whispersFontSize') == 18 and "Morpheus" in str(ev('WatchXWhispersOptions.font:GetText()')), "…kept, the button says it")
ex('W.SetFont("bars"); W.SetFontSize(0)')
check(ev('NS.db.whispersFont') is None and ev('NS.db.whispersFontSize') is None and ev('WatchXWhispers.msg.__font[1] == NS.FONTS.regular'), "…the first line: the window's own again")
check(":0:0|t" in ev('W.Pretty(":)")'), "an emoji as tall as the words round it (any size)")
ex('methods.SetFont = nil')
ex('WatchXWhispers:Hide(); WatchXWhispers.gear:GetScript("OnClick")(WatchXWhispers.gear)')
check(ev('WatchXWhispersOptions:IsShown()'), "the gear in the window: here")
check(ev('NS.TitleBtnSpec("whispers") ~= nil'), "a title button")
ui = ui_source()
check('Tick("Chat window"' in ui and 'Tick("…its icon on screen"' in ui, "ticks in the setup guide")
news = ui[ui.index('{ v = "2.52.2"'):]
check(news.index('"Chat: whispers, your guild and your friends in one window"') < news.index('"The game\'s stun icon'), "What's new: at the top of 2.52.2")
check('ns.Whispers.Open(who, true)' in ui, "the Good card's Whisper: the window, its line ready")
news3 = ui[ui.index('{ v = "2.52.3"'):ui.index('{ v = "2.52.2"')]
check("Chat: opens on who wrote to you last – and a reply key" in news3 and "Reply key" in news3, "What's new 2.52.3: opens on who wrote last, the reply key")
check("Settings > Chat has a key for it and a reply key" in ui, "the setup guide: the keys")
check("Chat: you see when you're writing" in news3, "What's new 2.52.3: the line lit while you write")
news4 = ui[ui.index('{ v = "2.52.4"'):ui.index('{ v = "2.52.3"')]
check("Chat: your party and raid stand out" in news4, "What's new 2.52.4: your party's and raid's picture, their stripe")
readme = open(ROOT + "README.md", encoding="utf-8").read()
check("Chat window" in readme and "Twemoji" in readme, "README (and the emoji's credit)")
check("opens on who wrote to you last" in readme and "a reply key" in readme, "README: who wrote last, the reply key")
check("lit in the talk's colour while you do" in readme, "README: the line lit while you write")
check("with a picture of its own" in readme, "README: your group's picture")
codes = list(ev('(function() local t = {} for i, e in ipairs(W.EMOJI) do t[i] = e[1] end return t end)()').values())
check(os.path.exists(ROOT + "Media/Emoji/LICENSE.txt") and all(os.path.exists(ROOT + "Media/Emoji/%s.tga" % c) for c in codes),
      "every emoji's picture there (%d), and its licence" % len(codes))
snap = ui[ui.index("local SNAP_NAMES"):ui.index("function ns.SnapAdd")]
check('"WatchXWhisperNote"' in snap and '"WatchXChatButton"' in snap, "the note and the icon line up with the others (snap)")

# your guild's message of the day: once at the top of its talk – not again each time the roster or the window is painted
ex('''GetGuildRosterMOTD = function() return "Raid at 8" end
NOW = NOW + 10; fire("CHAT_MSG_GUILD", "anyone for BRD?", "Bram-Stone", "", "", "", "", 0, 0, "", 0, 920, "Player-1-00CD")
W.Open("#guild"); for i = 1, 3 do fire("GUILD_ROSTER_UPDATE"); tick(0.3); W.Paint() end
local _, n = talk():gsub("Message of the day", ""); NMOTD = n
GetGuildRosterMOTD = function() return "Raid at 9" end; W.Paint()
NEWMOTD = talk():find("Raid at 9", 1, true) ~= nil
GetGuildRosterMOTD = nil''')
check(ev('NMOTD') == 1, "the guild's message of the day: once, however often it's painted (%s)" % ev('NMOTD'))
check(ev('NEWMOTD'), "…a new one: shown")

# the classes kept for the names in your guild's / group's chat: only for the names still in it
ex('''local g = W.GuildLog(); g.cls = g.cls or {}; g.cls["Gone-Away"] = "MAGE"; STILL = g.lines[#g.lines].w; g.cls[STILL] = "WARRIOR"
W.Prune()''')
check(ev('W.GuildLog().cls["Gone-Away"] == nil') and ev('W.GuildLog().cls[STILL] == "WARRIOR"'), "the names' classes: only those still in the talk kept")

# who wrote last, at a glance: their last line bright and yours grey (no dot: nobody knew what it was)
ex('''W.Open("#guild"); tab("chats"); NOW = NOW + 5
fire("CHAT_MSG_WHISPER", "wts arcanite", "Una-Bright", "", "", "", "", 0, 0, "", 0, 930, "")
W.Paint()''')
TEXT, MUTED = ev('NS.C.text[1]'), ev('NS.C.muted[1]')
def prevc(n): return ev('(row("%s").prev:GetTextColor())' % n)
check(ev('row("Una Bright").badge:IsShown()') and "New" in heads(), "a new whisper: its number, under New")
ex('W.Open("Una-Bright"); W.Paint()')
check(ev('C("Una-Bright").unread') == 0 and not ev('row("Una Bright").badge:IsShown()') and "New" in heads(),
      "…read: no number, still under New while you're in it")
check(abs(prevc("Una Bright") - TEXT) < 0.01, "…their line bright")
ex('NOW = NOW + 5; fire("CHAT_MSG_WHISPER_INFORM", "how much?", "Una-Bright", "", "", "", "", 0, 0, "", 0, 931, ""); W.Paint()')
check(abs(prevc("Una Bright") - MUTED) < 0.01 and "You: how much?" in ev('row("Una Bright").prev:GetText()'),
      "you answered: \"You:\" and your line grey")
# the game's word after yours (not online): still yours last, no dot
ex('W.Add("Una-Bright", "Not online", nil, nil, true); W.Paint()')
check(abs(prevc("Una Bright") - MUTED) < 0.01, "the game's \"not online\" after your line: still grey")
check(ev('W.Waits({ lines = { { m = "hi" }, { m = "Not online", sys = true } } })') and not ev('W.Waits({ lines = {} })'),
      "theirs then the game's word: still waiting for you; an empty talk: not")
news28 = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.27"')[0]
check("gold dot shows who is waiting for your answer" in news28, "What's new: who wrote last")
check("under New, Favourites, Recent and History" in open(ROOT + "README.md", encoding="utf-8").read(), "README: the list's headings")

# what's new in a talk: a "New" line over the first unread one; yours greyer than theirs; long lines' rows indented
check(ev('''(function() local c = { unread = 2, lines = { { m = "a" }, { m = "b", me = true }, { m = "c" }, { m = "x", sys = true }, { m = "d" } } }
    return W.FirstNew(c) == c.lines[3] end)()'''), "first new: two of theirs back from the end (yours, the game's word skipped)")
check(ev('''(function() local c = { unread = 0, lines = { { m = "a" } } } return W.FirstNew(c) == nil end)()'''), "nothing unread: no New line")
check(ev('''(function() local c = { unread = 1, lines = { { m = "a" }, { m = "b" } } }
    W.MarkRead("Zed", c) local ok = W.newAt["Zed"] == c.lines[2] and c.unread == 0
    W.MarkRead("Zed", c) ok = ok and W.newAt["Zed"] == c.lines[2]   -- (read again: kept where it was)
    W.newAt["Zed"] = nil return ok end)()'''), "read: where the new lines began kept, unread 0")
check(ev('''(function() local them, me = W.TalkColors("Zed") return me[1] ~= them[1] or me[2] ~= them[2] or me[3] ~= them[3] end)()'''),
      "yours a greyer colour than theirs")
src = open(ROOT + "Whispers.lua", encoding="utf-8").read()
check(src.count("SetIndentedWordWrap(false)") == 2 and src.count("Put(f.msg, stamp") == 5 and src.count("Put(q.msg, stamp") == 3 and src.count("SetSpacing(4)") == 2, "both talks: a long line broken by WatchX, its rows under the words, lines apart")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.27"')[0]
check("A New line shows where" in news, "What's new: the New line")

# the overhaul: one writing again soon after – no name again; yours a light grey, theirs their colour; boxes readable
check(ev('''(function() local a, b = { w = "Zed", m = "a", t = 1000 }, { w = "Zed", m = "b", t = 1100 }
    return W.SameRun(a, b) end)()'''), "the same one again within 3 min: one run (no name again)")
check(not ev('''(function() return W.SameRun({ w = "Zed", t = 1000 }, { w = "Zed", t = 1000 + W.RUN }) end)()'''), "…3 min later: their name again")
check(not ev('''(function() return W.SameRun({ w = "Zed", t = 1000 }, { w = "Zed", me = true, t = 1010 }) end)()'''), "…you answering between: their name again")
check(not ev('''(function() return W.SameRun({ w = "Zed", t = 1000, sys = true }, { w = "Zed", t = 1010 }) end)()'''), "…after the game's word: their name again")
src = open(ROOT + "Whispers.lua", encoding="utf-8").read()
check('run and ""' not in src, "a run: the name on every line still (only its time quieter)")
check(ev('''(function() local them, me = W.TalkColors("Zed") return math.abs(me[1] - me[2]) < 0.15 and math.abs(me[2] - me[3]) < 0.15 end)()'''),
      "yours a light grey (a hint of theirs at most)")
ex('db = NS.db; local old = db.whispersAlpha; db.whispersAlpha = 0.3; W.ApplyAlpha(); WALPHA_OLD = old')
check(all(ev('(function() local t = {} for i, p in ipairs(WatchXWhispers.panels) do t[i] = p[1].fill[1].__vc[4] end return t end)()').values() and
      v >= 0.92 for v in ev('(function() local t = {} for i, p in ipairs(WatchXWhispers.panels) do t[i] = p[1].fill[1].__vc[4] end return t end)()').values()),
      "see-through window: the boxes with words in them stay readable")
ex('NS.db.whispersAlpha = WALPHA_OLD; W.ApplyAlpha()')

# Twitch's words, more of them: the frog's family by mood, one with none as Twemoji's frog – all WatchX's own pictures
check("1f438" in ev('W.Pretty("peepo")') and "1f620" in ev('W.Pretty("Madge")') and "1f5d1" in ev('W.Pretty("BinCat")'),
      "Twitch words: peepo a frog, Madge angry, BinCat a bin")
import os
miss = [c for c in ev('(function() local t = {} for i, e in ipairs(W.TWITCH) do t[i] = e[1] end return t end)()').values()
        if not os.path.exists(ROOT + "Media/Emoji/" + c + ".tga")]
check(not miss, "every Twitch word's picture is there (%s)" % miss)

e = errors(ev) + list(ev('SAFEERRS').values())
check(not e, "no errors (%s)" % e[:3])
if fails:
    print("%d FAILED" % len(fails)); raise SystemExit(1)
print("all chat checks passed")
