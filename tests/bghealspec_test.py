# Healers on the enemy list while a battleground is on: the game hides the scoreboard's talent spec, role, damage and
# healing till the game ends (Forever's API: SecretInActivePvPMatch). A healing class's spec is then kept unread and
# handed to the game, which draws the + itself from a picture named after the spec (Media/Spec: a + for Holy,
# Discipline and Restoration, nothing for the rest). Known healers keep WatchX's own +. /wx bg check says it.
import os
import sys
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
SCORES = {}
GetNumBattlefieldScores = function() return #SCORES end
C_PvP = C_PvP or {}
C_PvP.GetScoreInfo = function(i) return SCORES[i] end
RequestBattlefieldScoreData = function() end
U = {}
local oN, oC = UnitName, UnitClass
UnitName = function(u) if U[u] then return U[u][1], U[u][2] end return oN(u) end
UnitClass = function(u) if U[u] then return U[u][3], U[u][3] end return oC(u) end
UnitExists = function(u) return U[u] ~= nil end
UnitIsPlayer = function(u) return U[u] ~= nil end
UnitIsEnemy = function(a, u) return U[u] ~= nil and U[u].enemy == true end
UnitCanAttack = function(a, u) return U[u] ~= nil and U[u].enemy == true end
function methods:SetFormattedText(fmt, v) self.__fmt = fmt; self.__arg = v; self.__text = "SECRET" end
-- a hidden value: never to be tested, compared or read (the test errors if it is); joined to text it gives a hidden one
SMETA = { __concat = function(a, b) local o = setmetatable({ s = (type(a) == "table" and a.s or a) .. (type(b) == "table" and b.s or b) }, SMETA); SECRET[o] = true; return o end,
  __eq = function() error("a hidden value compared") end, __lt = function() error("a hidden value compared") end,
  __len = function() error("a hidden value measured") end }
function HS(v) local o = setmetatable({ s = v }, SMETA); SECRET[o] = true; return o end
function HN() local o = {}; SECRET[o] = true; return o end
function ROW(n) for _, r in ipairs(NS.BGE.rows) do if r:IsShown() and r.e and r.e.name == n then return r end end end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

def team(spec_holy, spec_ret, spec_arms, concat=True):
    mk = "HS" if concat else "HN"
    ex('''SCORES = {
  { name = "Rikerud", classToken = "MAGE", faction = 1 },
  { name = "Thalen Brightwood", classToken = "PRIEST", className = "Priest", faction = 0, damageDone = HN(), healingDone = HN(), talentSpec = %s, roleAssigned = HN() },
  { name = "Aldric Hale", classToken = "PALADIN", className = "Paladin", faction = 0, damageDone = HN(), healingDone = HN(), talentSpec = %s, roleAssigned = HN() },
  { name = "Brakk Stonefist", classToken = "WARRIOR", className = "Warrior", faction = 0, damageDone = HN(), healingDone = HN(), talentSpec = %s, roleAssigned = HN() } }
fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)''' % tuple(
        (('%s("%s")' % (mk, v)) if mk == "HS" else "HN()") if v is not None else "nil" for v in (spec_holy, spec_ret, spec_arms)))

ex('INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
team("Holy", "Retribution", "Arms")
check(ev('ROW("Thalen Brightwood") ~= nil') and ev('ROW("Aldric Hale") ~= nil'), "in Warsong Gulch: the enemies on the list")
check(ev('ROW("Thalen Brightwood").healS:IsShown()') and ev('ROW("Thalen Brightwood").healS:GetTexture().s') == "Interface\\AddOns\\WatchX\\Media\\Spec\\sHoly",
      "a priest whose spec the game hides: the game's own + from her spec's picture (%s)" % ev('ROW("Thalen Brightwood").healS:GetTexture() and ROW("Thalen Brightwood").healS:GetTexture().s'))
check(ev('issecretvalue(ROW("Thalen Brightwood").healS:GetTexture())'), "…the path handed on hidden, never read")
check(not ev('ROW("Thalen Brightwood").heal:IsShown()'), "…WatchX's own + not on her (it doesn't know)")
check(ev('ROW("Thalen Brightwood").room') == 58, "…room for the + left of the %% (%s)" % ev('ROW("Thalen Brightwood").room'))
check(ev('ROW("Aldric Hale").healS:IsShown()') and ev('ROW("Aldric Hale").healS:GetTexture().s') == "Interface\\AddOns\\WatchX\\Media\\Spec\\sRetribution",
      "a paladin: his spec's picture too (Retribution's draws nothing)")
check(not ev('ROW("Brakk Stonefist").healS:IsShown()') and ev('ROW("Brakk Stonefist").room') == 44, "a warrior: nothing (not a healing class)")
check(ev('NS.Role("Thalen-Brightwood")') is None, "nothing learnt from it (the spec is never read)")

# known as a healer (her group role, a buff, last game's scoreboard): WatchX's own +
ex('NS.SetRole("Thalen-Brightwood", nil, "healer", "the battleground\'s scoreboard"); tick(0.5)')
check(ev('ROW("Thalen Brightwood").heal:IsShown()') and not ev('ROW("Thalen Brightwood").healS:IsShown()'), "known as a healer: WatchX's own +, not two")
ex('NS.db.roles["Thalen-Brightwood"] = nil; NS.roles["Thalen-Brightwood"] = nil; tick(0.5)')
check(ev('ROW("Thalen Brightwood").healS:IsShown()'), "…not known: the game's + again")

# dead: no +
ex('NS.BGE.Find("Thalen-Brightwood").dead = true; tick(0.5)')
check(not ev('ROW("Thalen Brightwood").healS:IsShown()'), "dead: no +")
ex('NS.BGE.Find("Thalen-Brightwood").dead = nil; tick(0.5)')
check(ev('ROW("Thalen Brightwood").healS:IsShown()'), "…alive: back")

# healer icons switched off
ex('NS.db.plateHealer = false; tick(0.5)')
check(not ev('ROW("Thalen Brightwood").healS:IsShown()'), "healer icons switched off: none")
ex('NS.db.plateHealer = nil; tick(0.5)')

# /wx bg check
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("bg check")')
said = " | ".join(str(ev('PRINTS[%d]' % i)) for i in range(1, ev('#PRINTS') + 1))
check("the game tells the talent spec of 0, the role of 0 and the healing of 0" in said
      and "It hides the talent spec of 2 healing classes till the game ends, so the game itself draws their + on the enemy list from it." in said,
      "/wx bg check: the game hides it, and draws the + (%s)" % said[-300:])

# the game over: the spec told plainly, WatchX's own + from it
ex('SCORES[2].talentSpec = "Holy"; SCORES[2].roleAssigned = 0; fire("UPDATE_BATTLEFIELD_SCORE"); tick(0.5)')
check(ev('ROW("Thalen Brightwood").heal:IsShown()') and not ev('ROW("Thalen Brightwood").healS:IsShown()'), "the game over, her spec told: WatchX's own +")
check(ev('NS.score.hid["Thalen-Brightwood"] == nil'), "…the hidden one let go")

# a new game: none kept
ex('fire("PLAYER_ENTERING_WORLD"); tick(0.5)')
check(ev('next(NS.score.hid) == nil'), "a new place: no hidden specs kept")

# if the game won't join hidden text: the + as a picture in hidden text instead
ex('NS.db.roles = {}; NS.roles = {}')
team("Restoration", "Holy", None, concat=False)
r = 'ROW("Thalen Brightwood")'
check(not ev(r + '.healS:IsShown()') and ev(r + '.healF:IsShown()') and ev(r + '.healF.__fmt') == "|TInterface\\AddOns\\WatchX\\Media\\Spec\\s%s:16:16|t"
      and ev('issecretvalue(%s.healF.__arg)' % r), "hidden text can't be joined: the picture drawn by the game in hidden text (%s)" % ev(r + '.healF.__fmt'))

# the pictures, and they ship
spec = ROOT + "Media/Spec/"
for n in ["", "Holy", "Discipline", "Restoration", "Shadow", "Protection", "Retribution", "Elemental", "Enhancement", "Balance",
          "Feral Combat", "Feral", "Guardian", "Priest", "Paladin", "Shaman", "Druid"]:
    check(os.path.exists(spec + "s" + n + ".tga"), "Media/Spec/s%s.tga" % n)
def alpha(n):
    b = open(spec + "s" + n + ".tga", "rb").read()
    return max(b[18 + 3:18 + 32 * 32 * 4:4])
check(all(alpha(n) == 255 for n in ("Holy", "Discipline", "Restoration")) and all(alpha(n) == 0 for n in ("", "Shadow", "Retribution", "Priest")),
      "a + for the healing specs, nothing for the rest")
check("Media/make_spec.py" in open(ROOT + ".pkgmeta", encoding="utf-8").read(), "the script that makes them stays out of the download")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read().split('v = "2.52.27"')[0]
check("the game hides who heals" in news, "What's new under 2.52.28")
check("while the game is on" in open(ROOT + "README.md", encoding="utf-8").read(), "a README line")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("healers on the enemy list:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
