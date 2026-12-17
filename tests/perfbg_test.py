# Battlegrounds, light to run: work only where something changed. Each row of the enemy list painted once a look
# round (not twice); the units looked at made once, not 80 new strings each 0.4 s; the scoreboard asked for every 5 s
# only while it brings new players (a team short of players: not all game long); the call buttons' macros set only
# when they change; your group changing (in bursts in a battleground) doesn't redo the bars unless the chat for the
# calls changed; the resurrection timer's numbers drawn when they change (once a second, not five times); the
# scoreboard's names looked up once each, not twice a second each.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 }, ROGUE = { r = 1, g = 0.96, b = 0.41 }, MAGE = { r = 0.41, g = 0.8, b = 0.94 },
  PRIEST = { r = 1, g = 1, b = 1 }, DRUID = { r = 1, g = 0.49, b = 0.04 }, HUNTER = { r = 0.67, g = 0.83, b = 0.45 },
  WARLOCK = { r = 0.58, g = 0.51, b = 0.79 }, PALADIN = { r = 0.96, g = 0.55, b = 0.73 }, SHAMAN = { r = 0, g = 0.44, b = 0.87 } }
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
SCORES = {}
GetNumBattlefieldScores = function() return #SCORES end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SCORES[i] end
ASKED = 0
RequestBattlefieldScoreData = function() ASKED = ASKED + 1 end
U = {}
local oN, oC = UnitName, UnitClass
UnitName = function(u) if U[u] then return U[u][1], U[u][2] end return oN(u) end
UnitClass = function(u) if U[u] then return U[u][3], U[u][3] end return oC(u) end
UnitExists = function(u) return U[u] ~= nil end
UnitIsPlayer = function(u) return U[u] ~= nil end
UnitIsEnemy = function(a, u) return U[u] ~= nil and U[u].enemy == true end
UnitCanAttack = function(a, u) return U[u] ~= nil and U[u].enemy == true end
UnitHealth = function(u) if U[u] then return U[u].hp or 100 end return 3000 end
UnitHealthMax = function(u) if U[u] then return U[u].max or 100 end return 3000 end
UnitIsDeadOrGhost = function(u) return U[u] ~= nil and U[u].dead == true end
UnitPowerType = function(u) return 0 end
GROUP = 0
GetNumGroupMembers = function() return GROUP end
IsInRaid = function() return GROUP > 5 end
CurveConstants = { ScaleTo100 = "scale" }
UnitHealthPercent = function(u, p, c) local s = {}; SECRET[s] = true; return s end
function methods:SetValue(v) self.__v = v end
function methods:GetValue() return self.__v or 0 end
function methods:SetMinMaxValues(a, b) self.__mm = { a, b } end
function methods:SetFormattedText(fmt, v) if issecretvalue(v) then self.__text = "SECRET%" else self.__text = fmt:format(v) end end
function methods:EnableMouse(v) self.__mouse = v end
function methods:IsMouseEnabled() return self.__mouse end
-- the game's scoreboard: names as FontStrings in it
WorldStateScoreFrame = CreateFrame("Frame", "WorldStateScoreFrame", UIParent)
WorldStateScoreFrame:Hide()
BOARD = {}
WorldStateScoreFrame.GetRegions = function() return unpack(BOARD) end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('''
MAC = 0
local oSet = methods.SetAttribute
methods.SetAttribute = function(self, k, v) if k == "macrotext1" and self.wxLive ~= nil then MAC = MAC + 1 end return oSet(self, k, v) end
''')
rows = ['{ name = "Rikerud", classToken = "MAGE", faction = 1 }'] + ['{ name = "Foe%s Far", classToken = "ROGUE", faction = 0 }' % c for c in "abcdefghij"]
ex('SCORES = { %s }' % ", ".join(rows))
ex('GROUP = 10; INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
n = ev('(function() local n = 0 for _, r in ipairs(NS.BGE.rows) do if r:IsShown() and r.e then n = n + 1 end end return n end)()')
check(n == 10, "Warsong Gulch, 10 of them on the list (%d)" % n)

# each row painted once a look round
ex('''PAINTS = 0; local o = NS.BGE.PaintRow; NS.BGE.PaintRow = function(...) PAINTS = PAINTS + 1 return o(...) end''')
ex('NS.BGE.Paint(GetTime())')
check(ev('PAINTS') == 10, "the enemy list: each row painted once a look round (%d paints for 10 rows)" % ev('PAINTS'))

# the units looked at: made once
ex('''READS = {}; local o = NS.BGE.Read; NS.BGE.Read = function(u, now) READS[#READS + 1] = u return o(u, now) end''')
ex('NS.BGE.Scan(GetTime())')
first = ev('READS[1]')
ex('local a = READS[1]; READS = {}; NS.BGE.Scan(GetTime()); SAME = rawequal(a, READS[1])')
check(ev('#READS') == 10 + 5 + 40 and first == "raid1target", "a look round: your team's 10 targets, yours and the like, 40 nameplates (%d)" % ev('#READS'))
check(ev('NS.BGE.RAID_TGT ~= nil and NS.BGE.PLATES[40] == "nameplate40" and NS.BGE.RAID_TGT[3] == "raid3target"'),
      "…their names made once, not new strings each 0.4 s")

# the scoreboard: a team short of players (5 of your 10): asked for every 5 s only while it brings new ones
ex('fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
ex('SCORES = { %s }' % ", ".join(rows[:6]))
ex('fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5); ASKED = 0; tick(120, 0.4)')
asked = ev('ASKED')
check(asked <= 12, "a team short of players for 2 minutes: the scoreboard asked for %d times (not every 5 s all game)" % asked)
ex('SCORES = { %s }; fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)' % ", ".join(rows))
check(ev('#NS.BGE.list') == 10, "…the 20 s ask still brings the rest")

# the call buttons' macros: set only when they change
ex('NS.BG.Refresh(); MAC = 0; NS.BG.Refresh(); NS.BG.Refresh()')
check(ev('MAC') == 0, "the call buttons: their macros not set again when nothing changed (%d)" % ev('MAC'))

# your group changing in bursts: the bars not redone unless the chat for the calls changed
ex('''REFRESH = 0; local o = NS.BG.Refresh; NS.BG.Refresh = function(...) REFRESH = REFRESH + 1 return o(...) end''')
ex('for i = 1, 10 do fire("GROUP_ROSTER_UPDATE") end')
check(ev('REFRESH') == 0, "your group changes 10 times, the same chat for the calls: the bars not redone (%d)" % ev('REFRESH'))
ex('NS.BG.lastSlash = "/p "; fire("GROUP_ROSTER_UPDATE")')
check(ev('REFRESH') == 1, "…the chat for the calls changed: redone")

# the resurrection timer: its numbers drawn when they change
ex('GetBattlefieldInstanceRunTime = function() return 95000 + GetTime() * 1000 end; NS.Rez.Check(); tick(1); local fs = WatchXRezTimer.num; local o = fs.SetText; NUMS = 0; fs.SetText = function(self, t) NUMS = NUMS + 1 return o(self, t) end')
ex('tick(3, 0.2)')
check(ev('NUMS') <= 4, "the resurrection timer: its number drawn once a second, not five times (%d in 3 s)" % ev('NUMS'))
check(ev('WatchXRezTimer.num:GetText()') not in (None, ""), "…still on it")

# the scoreboard's names: each looked up once while it's open
ex('''local a, b = UIParent:CreateFontString(), UIParent:CreateFontString()
a:SetText("Foeb Far"); b:SetText("Killing Blows"); BOARD = { a, b }
NS.score.names["Foeb-Far"] = "ROGUE"
LOOKS = 0; local o = NS.BGE.ClassByName; NS.BGE.ClassByName = function(t) LOOKS = LOOKS + 1 return o(t) end''')
ex('WorldStateScoreFrame:Show(); tick(2.1, 0.1)')
check(ev('LOOKS') == 2, "the scoreboard open 2 s: each line looked up once, not twice a second (%d)" % ev('LOOKS'))
check(abs(ev('(select(3, BOARD[1]:GetTextColor()))') - 0.41) < 0.01, "…the name still in its class colour")
ex('BOARD[1]:SetText("Foec Far"); NS.score.names["Foec-Far"] = "MAGE"; tick(0.6)')
check(ev('LOOKS') == 3, "…a line with new text: looked up")
ex('WorldStateScoreFrame:Hide(); tick(0.6)')

errs = errors(ev)
check(not errs, "no errors %s" % (errs[:2],))
print("battlegrounds, light:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
