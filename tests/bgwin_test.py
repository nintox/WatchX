# Battlegrounds, more: the win timer (in Arathi Basin, who gets to the most points first at the pace each side gets
# them now, when, and the score it ends at; afresh when bases change hands; gone when it's over or out of a game of
# points; as wide as its line), the call-outs 1, 2-3, BIG and SAFE in the colour of how bad it is, and one background for every battleground
# bar and the resurrection timer.
import re, sys
from harness import load, errors, ROOT

lua, ex, ev = load('''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
FACTION = "Alliance"
function UnitFactionGroup() return FACTION, FACTION end
WINNER = nil
function GetBattlefieldWinner() return WINNER end
-- the score at the top of the screen: a line a side ("Bases: 3  Resources: 120/2000"), from each side's pace
T0, A, H, AB, HB, AT, HT = 0, 0, 0, 3, 2, 6, 9     -- points, bases, seconds a tick (10 points a tick)
NEXT_A, NEXT_H = nil, nil
function SCORE()   -- (the game's ticks, up to now)
    local now = GetTime()
    NEXT_A = NEXT_A or (now + AT); NEXT_H = NEXT_H or (now + HT)
    while AB > 0 and now >= NEXT_A do A = A + 10; NEXT_A = NEXT_A + AT end
    while HB > 0 and now >= NEXT_H do H = H + 10; NEXT_H = NEXT_H + HT end
    if AB == 0 then NEXT_A = now + AT end
    if HB == 0 then NEXT_H = now + HT end
end
STYLE = "lines"
C_UIWidgetManager = {
    GetTopCenterWidgetSetID = function() return 1 end,
    GetAllWidgetsBySetID = function(set)
        if STYLE == "none" then return {} end
        if STYLE == "double" then return { { widgetID = 1671, widgetType = 3 } } end
        return { { widgetID = 1683, widgetType = 0 }, { widgetID = 1684, widgetType = 0 } }
    end,
    GetIconAndTextWidgetVisualizationInfo = function(id)
        SCORE()
        if id == 1683 then return { text = "Bases: " .. AB .. "  Resources: " .. A .. "/2000" } end
        if id == 1684 then return { text = "Bases: " .. HB .. "  Resources: " .. H .. "/2000" } end
    end,
    GetDoubleStatusBarWidgetVisualizationInfo = function(id)
        SCORE()
        return { leftBarValue = A, leftBarMax = 1500, rightBarValue = H, rightBarMax = 1500 }
    end,
}
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def shown(n): return bool(ev('%s ~= nil and %s:IsShown()' % (n, n)))
def win(): return str(ev('WatchXBGWin.text:GetText()')), str(ev('WatchXBGWin.right:GetText()'))
def secs(t):
    m = re.search(r"(\d+):(\d\d)", t)
    return int(m.group(1)) * 60 + int(m.group(2)) if m else -1

ex('fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
check(not shown("WatchXBGWin") and not ev('NS.BG.WinTicking()'), "out in the world: no win timer, no ticker")

# ---- Arathi Basin: the start, then the pace
ex('INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; fire("PLAYER_ENTERING_WORLD"); tick(1.2, 0.3)')
check(shown("WatchXBGWin") and ev('NS.BG.WinTicking()'), "Arathi Basin: the win timer, its ticker")
t, r = win()
check("Working out who wins" in t, "…no pace yet: working it out (%s | %s)" % (t, r))
ex('tick(60, 1)')
t, r = win()
# Alliance: 3 bases, 10 every 6 s (1.67 a second); Horde: 2 bases, 10 every 9 s (1.11)
a_left = (2000 - ev('A')) / (10 / 6)
check(t.startswith("|cff50e070You win in ") and abs(secs(t) - a_left) <= 20, "Alliance, 3 bases to 2: you win in about %d s (%s)" % (a_left, t))
h_then = ev('H') + (10 / 9) * a_left
final = re.search(r"(\d+) to (\d+)", re.sub(r"\|c\w{8}|\|r", "", r))
check(final and final.group(1) == "2000" and abs(int(final.group(2)) - h_then) <= 40, "…and it ends 2000 to about %d (%s)" % (h_then, r))
ex('tick(5, 1)')
t2, _ = win()
check(0 < secs(t) - secs(t2) <= 7, "…it counts down between the ticks (%s, then %s)" % (t, t2))
ex('FACTION = "Horde"; tick(1.1, 1)')
t, r = win()
check(t.startswith("|cffff6050They win in "), "the same game as the Horde: they win (%s)" % t)
ex('FACTION = "Alliance"')

# bases change hands: the pace afresh, and who wins with it
ex('AB, HB, AT, HT = 1, 4, 12, 3; NEXT_A, NEXT_H = nil, nil; tick(40, 1)')
t, r = win()
check(t.startswith("|cffff6050They win in "), "the Horde takes 4 bases: they win now (%s | %s)" % (t, r))
h_left = (2000 - ev('H')) / (10 / 3)
check(abs(secs(t) - h_left) <= 20, "…in about %d s, from the new pace (%s)" % (h_left, t))
ex('AB, HB = 0, 5; HT = 1; NEXT_H = nil; tick(30, 1)')
t, r = win()
check(t.startswith("|cffff6050They win in ") and "2000 to" in r, "no bases left for you: they win, your points stay (%s | %s)" % (t, r))

# it's over: gone
ex('WINNER = 0; tick(1.1, 1)')
check(not shown("WatchXBGWin"), "the game is over: gone")
ex('WINNER = nil')

# ---- the game's other score: a bar a side (Alliance on the left)
ex('fire("PLAYER_ENTERING_WORLD"); A, H, AB, HB, AT, HT = 0, 0, 2, 3, 9, 6; NEXT_A, NEXT_H = nil, nil; STYLE = "double"; tick(45, 1)')
t, r = win()
check(t.startswith("|cffff6050They win in ") and r.find(" to ") > 0 and "1500 to" in r, "a bar a side: read too, to 1500 (%s | %s)" % (t, r))
ex('STYLE = "lines"')

# as wide as its line: a long one (they win in 12:34, 2000 to 1980) makes it wider, never cut short
ex(r'''
local f = WatchXBGWin
MEAS = {}
for _, fs in ipairs({ f.text, f.right }) do fs.GetStringWidth = function(self) local t = (self:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") return #t * 7 end end
NS.BG.test = true; NS.BG.WIN_SAMPLE = { fac = "mine", left = 754, final = { mine = 2000, theirs = 1980 } }; NS.BG.Refresh(); NS.BG.PaintWin()
''')
t, r = win()
w = ev('WatchXBGWin:GetWidth()')
need = 5 + 16 + 6 + len("You win in 12:34") * 7 + 10 + len("2000 to 1980") * 7 + 7
check("12:34" in t and w >= need and w > 220, "a long line: the bar grows to fit it (%s wide, %s needed)" % (w, need))
ex('NS.BG.WIN_SAMPLE = { fac = "mine", left = 200, final = { mine = 2000, theirs = 1640 } }; WatchXBGWin.text.GetStringWidth = function() return 40 end; WatchXBGWin.right.GetStringWidth = function() return 40 end; NS.BG.PaintWin()')
check(ev('WatchXBGWin:GetWidth()') == 220, "…a short one: 220, its least")
ex('NS.BG.test = nil; NS.BG.Refresh()')

# ---- Warsong Gulch: none; another battleground without points: none; switched off: none
ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; fire("ZONE_CHANGED_NEW_AREA"); tick(1.1, 1)')
check(not shown("WatchXBGWin") and not ev('NS.BG.WinTicking()'), "Warsong Gulch: no win timer")
ex('INST = { "Alterac Valley", "pvp", 0, "", 40, 0, false, 30 }; STYLE = "none"; fire("PLAYER_ENTERING_WORLD"); tick(3, 1)')
check(not shown("WatchXBGWin"), "Alterac Valley, no points to read: none")
ex('STYLE = "lines"; INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; NS.db.bgWinTimer = false; fire("ZONE_CHANGED_NEW_AREA"); tick(3, 1)')
check(not shown("WatchXBGWin") and not ev('NS.BG.WinTicking()'), "switched off: none, no ticker")
ex('NS.db.bgWinTimer = nil; fire("ZONE_CHANGED_NEW_AREA"); tick(1.1, 1)')
check(shown("WatchXBGWin"), "…on again: back")

# ---- shift-click: tell your team; the times it lights up for that
ex(r"""
PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = tostring(m) end
function SAID() local t = table.concat(PRINTS, "\n"); PRINTS = {} return t end
BTN = WatchXBGWin.btn
function MAC() return BTN:GetAttribute("shift-macrotext1") end
fire("PLAYER_ENTERING_WORLD"); A, H, AB, HB, AT, HT = 0, 0, 3, 2, 6, 9; NEXT_A, NEXT_H = nil, nil; tick(40, 1)
""")
check(ev('BTN:GetAttribute("shift-type1")') == "macro" and ev('BTN:GetAttribute("type1")') is None, "the bar: shift-click runs its line, a plain click nothing")
m = str(ev('MAC()'))
check(m.startswith("/i WATCHX: Alliance wins in about ") and ", 2000 to " in m, "…its line for your team, in battleground chat (%s)" % m)
ex('tick(3, 1)')
check(str(ev('MAC()')) != m, "…kept fresh, every second (%s)" % ev('MAC()'))

# the times: off – nothing when 10 minutes left comes
ex('NS.db.bgWinCall = "off"; NS.BG.ResetWin(); A = 900; NEXT_A = nil; SAID(); tick(80, 1)')
check("wins in about 10 minutes" not in ev('SAID()') and not ev('WatchXBGWin.lit'), "Tell your team at: only when I click – nothing at 10 minutes")
# 10 and 5 (standard): lit up, a line in your chat, the click ready with it
ex('NS.db.bgWinCall = nil; NS.BG.ResetWin(); A = 900; NEXT_A = nil; tick(68, 1)')
said = ev('SAID()')
check("Alliance wins in about 10 minutes, 2000 to " in said and "Shift-click the win timer to tell your team." in said,
      "10 minutes left: a line in your chat (%s)" % said.replace("\n", " | ")[:160])
check(ev('WatchXBGWin.lit') and ev('MAC()').startswith("/i WATCHX: Alliance wins in about 10 minutes, 2000 to "), "…lit up, the click says 10 minutes (%s)" % ev('MAC()'))
ex('tick(22, 1)')
check(not ev('WatchXBGWin.lit') and "minutes" not in str(ev('MAC()')), "…20 seconds on: back to the time as it is (%s)" % ev('MAC()'))
check(ev('NS.BG.CallTimes()[1]') == 10 and ev('#NS.BG.CallTimes()') == 2, "the times as standard: 10 and 5")

# in a fight: the click keeps its line from before it; hidden once the fight ends
ex('m0 = MAC(); COMBAT = true; tick(5, 1)')
check(ev('MAC() == m0'), "in a fight: the click's line stays as it was (the game won't let it change)")
ex('WINNER = 1; tick(1.1, 1)')
check(shown("WatchXBGWin") and ev('NS.BG.after'), "…it's over in the fight: hidden once the fight ends")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(1.1, 1)')
check(not shown("WatchXBGWin"), "…and the fight over: gone")
# a fight starts: the click's line set fresh while it still can be
ex('WINNER = nil; fire("PLAYER_ENTERING_WORLD"); A, H = 0, 0; NEXT_A, NEXT_H = nil, nil; tick(40, 1)')
ex('BTN.wxMacro = nil; BTN:SetAttribute("shift-macrotext1", "old"); fire("PLAYER_REGEN_DISABLED"); COMBAT = true')
check(str(ev('MAC()')).startswith("/i WATCHX: Alliance wins in about "), "a fight starts: the line set fresh as it begins (%s)" % ev('MAC()'))
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(1.1, 1)')

# out of a battleground: a shift-click says what it would send
ex('INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3); NS.BGTest(); tick(1.1, 1); SAID()')
ex('IsShiftKeyDown = function() return true end; BTN:GetScript("PostClick")(BTN, "LeftButton"); IsShiftKeyDown = function() return false end')
said = ev('SAID()')
check("In a battleground this tells your team: WATCHX: Alliance wins in about 3:20, 2000 to 1640." in said and ev('MAC()') == "", "outside one: a shift-click says what it would send (%s)" % said)
ex('BTN:GetScript("PostClick")(BTN, "LeftButton")')
check(ev('SAID()') == "", "…a plain click: nothing")
ex('BTN.EnableMouse = function(self, v) self.__m = v end; NS.StartMove(); tick(0.3)')
check(ev('BTN.__m') is False, "Unlock: the click off, the bar drags")
ex('NS.StopMove(); tick(0.3)')
check(ev('BTN.__m') is True, "…locked: the click back")
ex('tick(31, 1); INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; fire("ZONE_CHANGED_NEW_AREA"); tick(1.1, 1)')

# ---- the call-outs: 1, 2-3, BIG, SAFE, each its colour
labels = ev('''(function() local t = {} for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == WatchXABCalls then t[#t + 1] = b:GetText() end end return table.concat(t, "#") end)()''')
first = labels.split("#")[:4]
check([re.sub(r"\|c\w{8}|\|r", "", x) for x in first] == ["1", "2-3", "BIG", "SAFE"], "each base: 1, 2-3, BIG, SAFE (%s)" % first)
cols = [x[4:10] for x in first]
check(cols[0][2:4] > cols[1][2:4] > cols[2][2:4] and cols[0][:2] == "ff" and cols[3][2:4] > cols[3][:2],
      "…yellow, orange, red, and SAFE green (%s)" % cols)
check(ev('NS.BG.buttons[1].wxRGB ~= nil'), "…a tint of it behind")

# ---- the background: one for all, the resurrection timer too – how solid the background is, what's on it stays solid
ex(r'''
NS.RezTest(); tick(0.3)
NS.OpenSettings(); tick(0.3, 0.1); NS.OpenWindow("bg"); tick(0.3, 0.1)
function ONPAGE(f) for i = 1, 6 do if not f then return false end if f.GetName and f:GetName() == "WatchXBGOptions" then return true end f = f:GetParent() end return false end
OP = nil
for _, f in ipairs(FRAMES) do
    if rawget(f, "minus") and rawget(f, "val") and ONPAGE(f:GetParent()) then
        OP = { st = f, step = function(d) local b = d < 0 and f.minus or f.plus; b:GetScript("OnClick")(b) end }
    end
end
''')
check(ev('OP ~= nil') and ev('OP.st.val:GetText()') == "100%", "Settings > Battlegrounds: Background, 100%% to start (%s)" % ev('OP and OP.st.val:GetText()'))
def bga(n): return ev('%s.wxBgA' % n)
def fill(n): return ev('(function() local _, _, _, a = %s.wxBox.fill[6]:GetVertexColor() return a end)()' % n)
def edge(n): return ev('(function() local _, _, _, a = %s.wxBox.edge[5]:GetVertexColor() return a end)()' % n)
ex('for i = 1, 3 do OP.step(-1) end')
check(ev('OP.st.val:GetText()') == "70%" and abs(ev('NS.db.bgAlpha') - 0.7) < 0.001, "…three steps down: 70%")
check(all(abs(bga(n) - 0.7) < 0.001 and abs(edge(n) - 0.7) < 0.001 for n in ("WatchXBGCalls", "WatchXBGWin", "WatchXRezTimer")),
      "…the call-outs', the win timer's and the resurrection timer's background and line at 70%")
check(all((ev('%s:GetAlpha()' % n) or 1) == 1 for n in ("WatchXBGCalls", "WatchXABCalls", "WatchXBGWin", "WatchXRezTimer")),
      "…the bars themselves solid: their text, buttons and icon untouched")
ex('for i = 1, 12 do OP.step(-1) end')
check(ev('OP.st.val:GetText()') == "0%" and fill("WatchXBGCalls") == 0 and edge("WatchXBGCalls") == 0, "…down to 0%: no background, no line, only the buttons and text")
ex('for i = 1, 12 do OP.step(1) end')
check(ev('OP.st.val:GetText()') == "100%", "…nor over 100%")
ex('NS.db.bgAlpha = 0.5; NS.BG.Alpha(); INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(abs(bga("WatchXBGCalls") - 0.5) < 0.001 and ev('WatchXWSGCalls.wxBox') is None, "Warsong Gulch's call-outs built later: in the bar they share, its background, none of their own")
check(ev('WatchXWSGFlags.wxBox') is None, "…the flag carriers never a box of their own, just the names")
ex('NS.db.bgAlpha = nil; NS.BG.Alpha()')

# ---- /wx bg shows it; Unlock moves it; the guide, What's new
ex('INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3); SlashCmdList.WATCHX("bg"); tick(1.1, 1)')
t, r = win()
check(shown("WatchXBGWin") and "You win in 3:20" in t and "2000 to 1640" in r, "/wx bg: an example (%s | %s)" % (t, r))
ex('tick(31, 1)')
check(not shown("WatchXBGWin"), "…gone after 30 seconds")
ex('NS.StartMove(); tick(0.3)')
check(shown("WatchXBGWin"), "Unlock bars: there to move")
ex('NS.StopMove(); tick(0.3)')
check(not shown("WatchXBGWin"), "…locked: gone")
ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('"WatchXBGWin",' in ui and 'WatchXBGWin = { "Win timer", "bg"' in ui and 'check("Win timer"' in ui and 'stepper("Background", "How solid the bars\' background is' in ui,
      "it snaps, a right-click menu, its switch and the background in Settings > Battlegrounds")
guide = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('Tick("Win timer", "Who wins and when in Arathi Basin, shift-click to tell your team"' in guide and "1, 2-3, BIG and SAFE" in guide, "the setup guide: the win timer, the new call-outs")
check('"Tell your team at"' in open(ROOT + "UI.lua", encoding="utf-8").read(), "Settings > Battlegrounds: the times to tell your team at")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.12"')[0]
check('"Win timer in Arathi Basin"' in news and '"Arathi Basin: 1, 2-3, BIG and SAFE"' in news and '"Battlegrounds: opacity"' in news, "What's new under 2.52.13")
news14 = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.13"')[0]
check('"Opacity: the background only"' in news14 and '"Win timer: the whole line shows"' in news14 and '"Win timer: tell your team"' in news14, "What's new under 2.52.14")
check(tuple(int(x) for x in re.search(r"## Version: (\S+)", open(ROOT + "WatchX.toc").read()).group(1).split(".")) >= (2, 52, 14), "the TOC says 2.52.14 or later")

e = errors(ev)
check(not e, "no Lua errors " + str(e[:3]))
print("\nbattleground win timer: %d FAILED" % len(fails) if fails else "\nbattleground win timer: ALL PASSED")
sys.exit(1 if fails else 0)
