# The quick reply: the reply key shows a small box over the game (not the whole chat window) – who wrote to you last,
# their name and the line under it, their last lines in the whisper's colours (new ones come in it, no note, not
# unread), a line ready a moment after the key (its letter not in it). Enter sends and it's gone; Enter with nothing,
# Esc or the X: gone; Open chat: the whole window on them, the line ready; a fight starting with nothing written lets
# go of your keys; a shift-clicked item goes in its line. The window open already: the window's way, as before.
# Settings > Chat: Reply in a popup (on as standard; off: the window). What's new, README, the setup guide.
from harness import load, ROOT

lua, ex, ev = load(extra_stubs=r'''
methods.RegisterForClicks = function(self, ...) self.__clicks = { ... } end
GetPlayerInfoByGUID = function(g)
  if g == "Player-1-00AB" then return "Priest", "PRIEST", "Human", "Human", 3, "Kari", "Heal" end
end
FRIENDS = {}
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end,
  ShowFriends = function() end }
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
methods.AddMessage = function(self, m, r, g, b) self.__msgs = self.__msgs or {}; self.__msgs[#self.__msgs + 1] = tostring(m); self.__col = { r, g, b } end
local oClear = methods.Clear
methods.Clear = function(self) oClear(self); self.__msgs = {} end
methods.Insert = function(self, t) self.__text = (self.__text or "") .. t end
FOCUS = nil
methods.SetFocus = function(self) FOCUS = self end
methods.HasFocus = function(self) return FOCUS == self end
methods.ClearFocus = function(self) if FOCUS == self then FOCUS = nil end end
SENT = {}
SendChatMessage = function(text, kind, lang, to) SENT[#SENT + 1] = { text, kind, to } end
W = NS.Whispers
function C(k) return W.All()[k] end
function quick() return table.concat(WatchXQuickReply and WatchXQuickReply.msg.__msgs or {}, "\n") end
function press() WatchXChatReply:GetScript("OnClick")(WatchXChatReply, "Keybind") end
CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
methods.SetGradient = function(self, o, a, b) self.__grad = { o, a, b } end
''')

ex('fire("CHAT_MSG_WHISPER", "LF tank BRD? :)", "Kari-Heal", "", "", "Kari-Heal", "", 0, 0, "", 0, 11, "Player-1-00AB")')
ex('NOW = NOW + 60; fire("CHAT_MSG_WHISPER_INFORM", "maybe, what level?", "Kari-Heal", "", "", "Kari-Heal", "", 0, 0, "", 0, 12, "Player-1-00AB")')
ex('NOW = NOW + 60; fire("CHAT_MSG_WHISPER", "58, need you in 5", "Kari-Heal", "", "", "Kari-Heal", "", 0, 0, "", 0, 13, "Player-1-00AB")')
check(ev('C("Kari-Heal").unread') == 1, "Kari wrote, not read yet")

# the reply key: the small box, not the window
ex('WatchXWhisperNote:Hide(); press()')
check(ev('WatchXQuickReply ~= nil and WatchXQuickReply:IsShown()'), "the reply key: the quick reply shows")
check(not ev('WatchXWhispers ~= nil and WatchXWhispers:IsShown()'), "…not the whole chat window")
check(ev('WatchXQuickReply:GetFrameStrata()') is not None and 'SetFrameStrata("DIALOG")' in open(ROOT + "Whispers.lua", encoding="utf-8").read(),
      "…over the game (a dialog's layer)")
check(ev('WatchXQuickReply.pop.__playing') is True, "…quick in (it pops in)")
check(ev('WatchXQuickReply.k') == "Kari-Heal", "…on who wrote last")
check("Kari Heal" in str(ev('WatchXQuickReply.head:GetText()')), "…their name on top (%s)" % ev('WatchXQuickReply.head:GetText()'))
q = ev('quick()')
check("LF tank BRD?" in q and "maybe, what level?" in q and "58, need you in 5" in q, "…their last lines, yours too")
check("[|cffffd100Rikerud Strand|r]" in q or "Rikerud Strand" in q, "…your lines with your name in gold")
check(q.index("LF tank") < q.index("58, need"), "…oldest first, the newest at the bottom")
check(ev('WatchXQuickReply.veil:IsShown()') and ev('WatchXQuickReply.veil.tex.__grad[1]') == "VERTICAL"
      and ev('WatchXQuickReply.veil.tex.__grad[2].a') == 0 and ev('WatchXQuickReply.veil.tex.__grad[3].a') == 1
      and ev('WatchXQuickReply.veil.tex.__grad[3].r') == ev('NS.C.card[1]'),
      "…the top of the lines fades into the card (the line the game cuts there fades out, not cut off)")
check(ev('C("Kari-Heal").unread') == 0, "…read now (the icon's number gone)")
check(ev('FOCUS') is None, "…the line not ready at once (the key's letter would go in it)")
ex('tick(0.1, 0.05)')
check(ev('FOCUS == WatchXQuickReplyInput'), "…a moment after: the line ready to write in")
check(ev('WatchXQuickReplyInput.hint:GetText()') == "Enter sends, Esc closes", "…its hint")

# a new line from them while it's open: in it, no note, not unread
ex('NOW = NOW + 30; WatchXWhisperNote:Hide(); fire("CHAT_MSG_WHISPER", "u there?", "Kari-Heal", "", "", "Kari-Heal", "", 0, 0, "", 0, 14, "Player-1-00AB")')
check("u there?" in ev('quick()'), "a new line from them: in the quick reply at once")
check(not ev('WatchXWhisperNote:IsShown()') and ev('C("Kari-Heal").unread') == 0, "…no note for it, not unread")

# a shift-clicked item: in its line
ex('WatchXQuickReplyInput:SetText("got "); NS.Whispers.InsertLink("[Lionheart Helm]")')
check(ev('WatchXQuickReplyInput:GetText()') == "got [Lionheart Helm]", "a shift-clicked item goes in its line")

# Enter: sent, gone
ex('WatchXQuickReplyInput:SetText("omw"); WatchXQuickReplyInput:GetScript("OnEnterPressed")(WatchXQuickReplyInput)')
check(ev('#SENT') == 1 and ev('SENT[1][1]') == "omw" and ev('SENT[1][2]') == "WHISPER" and ev('SENT[1][3]') == "Kari-Heal",
      "Enter: the whisper sent to Kari (%s)" % ev('SENT[1] and (SENT[1][1] .. "/" .. tostring(SENT[1][3]))'))
check(not ev('WatchXQuickReply:IsShown()') and ev('FOCUS') is None, "…and the box gone, your keys back")
check(ev('WatchXQuickReplyInput:GetText()') == "", "…its line empty for next time")

# Enter with nothing, Esc, the X: gone, nothing sent
ex('press(); tick(0.1, 0.05); WatchXQuickReplyInput:SetText("  "); WatchXQuickReplyInput:GetScript("OnEnterPressed")(WatchXQuickReplyInput)')
check(not ev('WatchXQuickReply:IsShown()') and ev('#SENT') == 1, "Enter with nothing written: gone, nothing sent")
ex('press(); tick(0.1, 0.05); WatchXQuickReplyInput:GetScript("OnEscapePressed")(WatchXQuickReplyInput)')
check(not ev('WatchXQuickReply:IsShown()') and ev('FOCUS') is None, "Esc: gone")
check("WatchXQuickReply" in [ev('UISpecialFrames[%d]' % i) for i in range(1, (ev('#UISpecialFrames') or 0) + 1)], "…Esc shuts it with the line not in use too")

# Open chat: the whole window on them, the line there ready
ex('press(); tick(0.1, 0.05); WatchXQuickReply.open:GetScript("OnClick")(WatchXQuickReply.open, "LeftButton")')
check(not ev('WatchXQuickReply:IsShown()') and ev('WatchXWhispers:IsShown()') and ev('W.sel') == "Kari-Heal",
      "Open chat: the whole chat window on Kari, the box gone")
check(ev('FOCUS == WatchXWhispersInput'), "…its line ready to write in")

# the window open already: the reply key uses it, as before
ex('FOCUS = nil; press(); tick(0.1, 0.05)')
check(not ev('WatchXQuickReply:IsShown()') and ev('WatchXWhispers:IsShown()') and ev('FOCUS == WatchXWhispersInput'),
      "the chat window open already: the reply key writes in it")
ex('WatchXWhispers:Hide(); FOCUS = nil')

# a fight starts with nothing written: your keys back
ex('press(); tick(0.1, 0.05)')
check(ev('FOCUS == WatchXQuickReplyInput'), "(the box again, its line ready)")
ex('W.FightStarts()')
check(ev('FOCUS') is None and ev('WatchXQuickReply:IsShown()'), "a fight starts, nothing written: the line lets go of your keys, the box stays")
ex('WatchXQuickReply:Hide()')

# Settings > Chat: Reply in a popup – on as standard; off: the window
ex('NS.EnsureSettings()')
ex('NS.ShowSettings("whispers")' if ev('NS.ShowSettings ~= nil') else 'WatchXWhispersOptions:GetScript("OnShow")(WatchXWhispersOptions)')
ex('WatchXWhispersOptions:GetScript("OnShow")(WatchXWhispersOptions)')
check(ev('WatchXWhispersOptions.quick ~= nil and WatchXWhispersOptions.quick.key') == "whispersQuick", "Settings > Chat: Reply in a popup")
check(ev('WatchXWhispersOptions.quick:GetChecked()') is True, "…on as standard")
ex('press(); local cb = WatchXWhispersOptions.quick; cb:SetChecked(false); cb:GetScript("OnClick")(cb)')
check(ev('NS.db.whispersQuick') is False and not ev('WatchXQuickReply:IsShown()'), "…off: the box shut")
ex('FOCUS = nil; press(); tick(0.1, 0.05)')
check(ev('WatchXWhispers:IsShown()') and not ev('WatchXQuickReply:IsShown()') and ev('FOCUS == WatchXWhispersInput'),
      "…and the reply key opens the whole window again")
ex('WatchXWhispers:Hide(); NS.db.whispersQuick = nil')

src = open(ROOT + "Whispers.lua", encoding="utf-8").read()
hint = src[src.find('Switch("whispersQuick"'):].split("\n")[0]
check("The reply key opens a small box with their last lines, not the whole window" in hint, "…its hint")

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read()
v = news[news.find('"2.52.18"'):]
v = v[:v.find('version = "', 20)] if 'version = "' in v[20:] else v[:4000]
check("Quick reply" in v, "What's new 2.52.18: Quick reply")
check("quick reply, a small box over the game" in open(ROOT + "README.md", encoding="utf-8").read(), "README: the quick reply")
check("a reply key that pops up a small box to answer in" in open(ROOT + "SetupGuide.lua", encoding="utf-8").read(), "the setup guide tells of it")

if fails:
    print("\n%d FAILED" % len(fails))
    raise SystemExit(1)
print("\nall quick reply checks passed")
