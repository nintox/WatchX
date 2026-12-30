# Battlegrounds: call-outs and the flags. Arathi Basin: a row for each base (1, 2-3, BIG, SAFE); Warsong Gulch:
# where the enemy flag carrier is on either side, and midfield. Forever lets addons send chat only on
# your own click, so each is a secure button whose macro is the line ("/i WATCHX: INC Stables"), set out of a fight. Warsong
# Gulch's flags: who carries each (the slots arena1/arena2, one a team; a click targets them, in a fight too) and the
# seconds until a dropped flag is back or both are after a capture. Each only in its battleground (or /wx bg, or
# unlocked); its own settings page, the setup guide, Unlock.
import sys
from harness import load, errors, ROOT

lua, ex, ev = load('''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
SLOTS = {}
function UnitExists(u) return SLOTS[u] ~= nil end
local oName = UnitName
function UnitName(u) if SLOTS[u] then return SLOTS[u].name, SLOTS[u].realm end return oName(u) end
local oClass = UnitClass
function UnitClass(u) if SLOTS[u] then return SLOTS[u].class, SLOTS[u].class end return oClass(u) end
function UnitIsEnemy(a, u) return SLOTS[u] ~= nil and SLOTS[u].enemy == true end
function UnitIsFriend(a, u) return SLOTS[u] ~= nil and not SLOTS[u].enemy end
LE_PARTY_CATEGORY_INSTANCE = 2; LE_PARTY_CATEGORY_HOME = 1
INSTGROUP = false
function IsInGroup(cat) if cat == LE_PARTY_CATEGORY_INSTANCE then return INSTGROUP end return INSTGROUP end
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)
def shown(n): return bool(ev('%s ~= nil and %s:IsShown()' % (n, n)))

ex('fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
check(not shown("WatchXABCalls") and not shown("WatchXWSGCalls") and not shown("WatchXWSGFlags"), "out in the world: none of them")

# Arathi Basin
ex('INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; INSTGROUP = true; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(shown("WatchXABCalls") and not shown("WatchXWSGCalls") and not shown("WatchXWSGFlags"), "Arathi Basin: its call-outs only")
rows = ev('''(function() local t = {} for _, n in ipairs(WatchXABCalls.nodes) do t[#t + 1] = n.node end return table.concat(t, "|") end)()''')
check(all(n in rows for n in ("Stables", "Gold Mine", "Blacksmith", "Lumber Mill", "Farm")), "a row for each base (%s)" % rows)
macros = ev('''(function() local t = {} for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == WatchXABCalls then t[#t + 1] = b:GetText() .. "=" .. tostring(b:GetAttribute("macrotext1")) end end return table.concat(t, "|") end)()''')
check("1|r=/i WATCHX: 1 INC Stables" in macros and "2-3|r=/i WATCHX: 2-3 INC Gold Mine" in macros and "BIG|r=/i WATCHX: BIG INC Blacksmith" in macros and "SAFE|r=/i WATCHX: Farm SAFE" in macros
      and "HELP" not in macros,
      "each button: the game's secure button, its line to battleground chat (%s…)" % macros[:120])
check(ev('''(function() for _, b in ipairs(NS.BG.buttons) do if b:GetAttribute("type1") ~= "macro" then return false end end return true end)()'''),
      "…all of them run as a macro on your click (Forever sends chat only on a click)")
check(macros.count("=/i ") == 20, "…20 in all, 4 for each base (%d)" % macros.count("=/i "))
# in a fight: the bar and its lines stay (can't change); after it, they're put right
ex('local oIC = InCombatLockdown; InCombatLockdown = function() return true end; INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; fire("ZONE_CHANGED_NEW_AREA"); InCombatLockdown = oIC')
check(shown("WatchXABCalls"), "in a fight: left as it is (its secure buttons can't change then)")
ex('fire("PLAYER_REGEN_ENABLED"); tick(0.2)')
check(not shown("WatchXABCalls"), "…after the fight: put right (gone, out of the battleground)")
check(ev('''(function() for _, b in ipairs(NS.BG.buttons) do if b:GetAttribute("macrotext1") ~= "" then return false end end return true end)()'''),
      "…out of a battleground: no line in any macro (a click says what it would send instead)")

# Warsong Gulch, as Horde
ex('UnitFactionGroup = function(u) return "Horde" end; INST = { "Warsong Gulch", "pvp", 0, "", 10, 0, false, 489 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(not shown("WatchXABCalls") and shown("WatchXWSGCalls") and shown("WatchXWSGFlags"), "Warsong Gulch: its call-outs and the flags")
check(ev('WatchXWSGCalls.head.mine:GetText()') == "Horde base" and ev('WatchXWSGCalls.head.theirs:GetText()') == "Alliance base",
      "the columns: your base first, then theirs")
wm = ev('''(function() local t = {} for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == WatchXWSGCalls then t[#t + 1] = tostring(b:GetAttribute("macrotext1")) end end return table.concat(t, "|") end)()''')
check("/i WATCHX: EFC in Horde flag room" in wm and "/i WATCHX: EFC on Alliance roof" in wm and "/i WATCHX: EFC midfield" in wm,
      "where the enemy flag carrier is, on each side, and midfield")
check("/i WATCHX: TACTIC: RUSH AND CONTROL MIDDLE - KILL HEALERS FIRST - WATCH FOR PINGS WHERE THE FC IS" in wm, "a Tactic button: the plan to the team (%s)" % wm[-120:])
# FC: the call, your focus on their carrier, the ping on them; a skull over them on the click (not twice: that'd take it off)
fm = ev('tostring(WatchXWSGCalls.fc:GetAttribute("macrotext1"))')
check(fm.startswith("/i WATCHX: FOCUS FC") and "/focus [@arena1,harm,exists] arena1; [@arena2,harm,exists] arena2" in fm, "an FC button: the call and your focus on their carrier (%r)" % fm)
check(ev('NS.db.bgPing') == False or "/ping [@arena1,harm,exists] attack" in fm, "…and a ping on them, as the other calls (%r)" % fm)
check(abs(ev('WatchXWSGCalls.fc:GetWidth()') - 100) < 1, "…beside Midfield, half the row")
check(ev('WatchXWSGCalls.fc:GetScript("PreClick")') is None and "SetRaidTarget" not in open(ROOT + "BG.lua", encoding="utf-8").read(),
      "…no mark of its own on the click (the game blocks an addon's SetRaidTarget)")
# Assist FC: the call, your target what your own carrier has targeted, the ping on them; a right-click with no chat
am = ev('tostring(WatchXWSGCalls.assist:GetAttribute("macrotext1"))')
al = "/assist [@arena1,help,exists] arena1; [@arena2,help,exists] arena2"
check(am.startswith("/i WATCHX: ASSIST OUR FC") and "\n" + al in am and len(am) <= 255, "an Assist FC button: the call and your carrier's target (%r)" % am)
check(ev('NS.db.bgPing') == False or "/ping [@arena1,help,exists] assist" in am, "…and a ping on your carrier")
check(ev('WatchXWSGCalls.assist:GetAttribute("type2")') == "macro" and ev('WatchXWSGCalls.assist:GetAttribute("macrotext2")') == al,
      "…a right-click: only the target, no chat or ping")
check(abs(ev('WatchXWSGCalls.assist:GetWidth()') - 100) < 1 and abs(ev('WatchXWSGCalls.tactic:GetWidth()') - 100) < 1, "…beside Tactic, half the row each")
# your own words for it (Settings > Battlegrounds): one line – no new line (that'd be a second command), no codes
ex('NS.BG.SetTactic("Def 3, rest go O\\n/dance |cffff0000now|r")')
tm = ev('''(function() for _, b in ipairs(NS.BG.buttons) do if b.wxTactic then return tostring(b:GetAttribute("macrotext1")) end end end)()''')
check(tm.startswith("/i WATCHX: Def 3, rest go O") and "\n" not in tm and "|c" not in tm, "…your own words, one line, no codes (%r)" % tm)
ex('NS.BG.SetTactic("")')
check(ev('NS.db.bgWsgTactic') is None and "RUSH AND CONTROL" in ev('''(function() for _, b in ipairs(NS.BG.buttons) do if b.wxTactic then return tostring(b:GetAttribute("macrotext1")) end end end)()'''),
      "…emptied (or Default): WatchX's words again")
check("Cap now!" not in wm and "Pick up the flag!" not in wm and "EFC is low" not in wm,
      "…no pick up, cap now or EFC low row under them any more")
# the look: the enemy team list's rows – flat, each side's spots tinted in its colour, no rounded button
check(ev('''(function() for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == WatchXWSGCalls and b.wxBg == nil then return false end end return true end)()'''),
      "the call-outs: flat rows, as the enemy team list")
hr, hg, hb = ev('WatchXWSGCalls.cols.mine[1].wxBg:GetVertexColor()')[:3]
check(hr > hb, "…your base's spots tinted in your colour (Horde red: %.2f, %.2f, %.2f)" % (hr, hg, hb))
check(ev('WatchXWSGCalls:GetHeight()') < 212, "…the box no taller than the rows (a row more: Tactic) (%s)" % ev('WatchXWSGCalls:GetHeight()'))
# the flags: nobody carries one
ex('NS.BG.OnMessage("Let the battle for Warsong Gulch begin!"); tick(0.3)')
r1 = ev('WatchXWSGFlags.rows[1].name:GetText()'); r2 = ev('WatchXWSGFlags.rows[2].name:GetText()')
check(r1 == "" and r2 == "", "the start: both flags at base, no words (the game's flags show it) (%s / %s)" % (r1, r2))
check(ev('WatchXWSGFlags.rows[1].tag == nil and WatchXWSGFlags.rows[1].icon == nil and WatchXWSGFlags.wxBox == nil and WatchXWSGFlags.rows[1].kind == "efc"'),
      "the first row: the enemy carrier, no flag, tag or box of our own (the game's flags show them)")
# an Alliance rogue takes your flag: in a carrier slot
ex('SLOTS.arena2 = { name = "Vexmora", realm = "Ashgrave", class = "ROGUE", enemy = true }; NS.BG.OnMessage("The Horde Flag was picked up by Vexmora Ashgrave!"); tick(0.3)')
check(ev('WatchXWSGFlags.rows[1].name:GetText()') == "Vexmora Ashgrave", "the enemy carrier's name, from their slot (%s)" % ev('WatchXWSGFlags.rows[1].name:GetText()'))
check(ev('WatchXWSGFlags.rows[2].name:GetText()') == "", "…your carrier's row: their flag still at base, no words")
check("@arena1,harm,exists" in ev('WatchXWSGFlags.rows[1]:GetAttribute("macrotext1")'),
      "a click on it targets the hostile slot (a macro, so in a fight too)")
# the messages hidden from us: the names still come from the slots
ex('SLOTS.arena1 = { name = "Brannoc", class = "WARRIOR", enemy = false }; NS.BG.OnMessage(setmetatable({}, {})); tick(0.3)')
check(ev('WatchXWSGFlags.rows[2].name:GetText()') == "Brannoc", "your carrier from the other slot, with no message (%s)" % ev('WatchXWSGFlags.rows[2].name:GetText()'))
# dropped: the seconds until it's back
ex('SLOTS.arena2 = nil; NS.BG.OnMessage("The Horde Flag was dropped by Vexmora Ashgrave!"); tick(0.3)')
check(ev('WatchXWSGFlags.rows[1].name:GetText()') == "" and ev('WatchXWSGFlags.rows[1].hp:GetText()') == "", "dropped: nobody carries it, no words")
ex('tick(12.5)')
check(ev('WatchXWSGFlags.rows[1].name:GetText()') == "", "12 seconds on: back at base, no words")
# a capture: both back in 12
ex('SLOTS.arena1 = nil; NS.BG.OnMessage("Brannoc captured the Alliance flag!"); NS.BG.OnMessage("Brannoc captured the Alliance flag!"); tick(0.3)')
check(ev('WatchXWSGFlags.rows[1].name:GetText()') == "" and ev('WatchXWSGFlags.rows[2].name:GetText()') == "", "a capture: nobody carries them, no words")
ex('NS.BG.OnMessage("The flags are now placed at their bases."); tick(0.3)')
check(ev('WatchXWSGFlags.rows[2].name:GetText()') == "", "placed at their bases: no words")

# switches
ex('NS.db.bgCarriers = false; NS.BG.Refresh()')
check(not shown("WatchXWSGFlags") and not ev('NS.BG.Ticking()'), "Who carries the flags off: gone, no ticker")
ex('NS.db.bgCarriers = nil; NS.db.bgWsgCalls = false; NS.BG.Refresh()')
check(shown("WatchXWSGFlags") and not shown("WatchXWSGCalls"), "Warsong Gulch call-outs off: just the flags")
ex('NS.db.bgWsgCalls = nil; NS.BG.Refresh()')
# out of the battleground: gone, no ticker
ex('INST = { "Orgrimmar", "none", 0, "", 0, 0, false, 1 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(not shown("WatchXWSGCalls") and not shown("WatchXWSGFlags") and not ev('NS.BG.Ticking()'), "left the battleground: gone, the ticker off")

# /wx bg: all of them for 30 seconds; a click there says what it would send
ex('PRINTS = {}; local oP = NS.Print; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("bg"); tick(0.3)')
check(shown("WatchXBGCalls") and shown("WatchXABCalls") and not shown("WatchXWSGCalls") and not shown("WatchXWSGFlags"),
      "/wx bg: the call-outs' bar outside a battleground (Arathi Basin's in it), the flag carriers only by the game's flags")
ex('for _, b in ipairs(NS.BG.buttons) do if b:GetParent() == WatchXABCalls then b:GetScript("PostClick")(b, "LeftButton") break end end')
check(any("INC Stables" in str(p) for p in ev('PRINTS').values()), "…a click: what it would send, in chat to you")
ex('tick(31)')
check(not shown("WatchXABCalls"), "…gone after 30 seconds")

# Unlock: the enabled ones there to drag, buttons not catching the mouse
ex('for _, b in ipairs(NS.BG.buttons) do b.EnableMouse = function(self, v) self.__m = v end end')   # (the harness keeps no mouse state)
ex('NS.StartMove(); tick(0.2)')
check(shown("WatchXBGCalls") and shown("WatchXABCalls") and not shown("WatchXWSGCalls") and not shown("WatchXWSGFlags"),
      "Unlock bars: one bar for the call-outs there to move, not the flag carriers")
check(ev('(function() for _, b in ipairs(NS.BG.buttons) do if b.__m ~= false then return false end end return true end)()'), "…its buttons let the drag through")
ex('WatchXBGCalls.dragging = true; WatchXBGCalls:GetScript("OnDragStop")(WatchXBGCalls)')
check(ev('NS.db.bgCallPoint ~= nil'), "…dragged: its place kept")
ex('NS.StopMove(); tick(0.2)')
check(not shown("WatchXBGCalls") and not shown("WatchXABCalls") and ev('(function() for _, b in ipairs(NS.BG.buttons) do if b.__m ~= true then return false end end return true end)()'),
      "locked: gone again, the buttons clickable")

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('NewSub("bg", "WatchXBGOptions", "Battlegrounds"' in ui and '{ "bg", "Battlegrounds"' in ui, "its own settings page, Battlegrounds")
check(all(('check("%s"' % s) in ui for s in ("Arathi Basin call-outs", "Warsong Gulch call-outs", "Who carries the flags", "Resurrection timer")) and 'check("Flag timers"' not in ui,
      "…a switch for each, and the resurrection timer there")
check('"WatchXBGCalls", "WatchXBGWin",' in ui and "ns.BGMove(true)" in ui and "WatchXWSGFlags" not in ui,
      "in Unlock: they snap with the others (not the flag carriers: on the game's flags)")
sg = open(ROOT + "SetupGuide.lua", encoding="utf-8").read()
check('{ title = "Battlegrounds", img = "bg"' in sg, "a page in the setup guide")
import os
check(os.path.exists(ROOT + "Media/Wizard/bg.tga"), "…with its picture")
check("BG.lua" in open(ROOT + "WatchX.toc", encoding="utf-8").read(), "in the TOC")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("battlegrounds:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
