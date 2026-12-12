# Enemy cooldowns (EnemyCds.lua): a bar of the cooldowns enemy players have used, each until it's back – from a buff on
# them (the game's news of their buffs), a stun / fear / silence on you (loss of control: the one of that class in sight,
# else the class alone), an interrupt on you (the game names who); only those in sight; Unlock, the settings, /wx cds.
import sys
from harness import load, errors, ui_source

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.nearby = true; NS.db.plateIcons = true
ENEMY = { nameplate1 = { "Shixa", "ROGUE" }, nameplate2 = { "Vel", "MAGE" } }
local oN, oC, oE, oP, oA, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], nil end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) if u:find("^nameplate") or u == "target" or u == "focus" then return ENEMY[u] ~= nil end return oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitLevel = function() return 60 end
SPELLS = { [45438] = "Ice Block", [408] = "Kidney Shot", [2139] = "Counterspell", [1766] = "Kick", [116] = "Frostbolt" }
C_Spell.GetSpellName = function(id) return SPELLS[id] or ("Spell" .. id) end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
GetSpellBaseCooldown = function(id) return 0, 1500 end
C_NamePlate.GetNamePlateForUnit = function(u) if ENEMY[u] then return CreateFrame("Frame", nil, UIParent) end end
GetPlayerInfoByGUID = function(g) local n = g:match("Player%-1%-(.+)") for _, v in pairs(ENEMY) do if v[1] == n then return v[2], v[2], "Human", "Human", 2, n, "" end end end
LOC = {}
rawset(LOCALIZED_CLASS_NAMES_MALE, "ROGUE", "Rogue")
C_LossOfControl = { GetActiveLossOfControlDataCount = function() return #LOC end, GetActiveLossOfControlData = function(i) return LOC[i] end }
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
B = NS.EnemyCds
function key(u) return (NS.PlayerKey(u)) end
function E(u) return NS.nearby[key(u)] or (NS.plateOnly and NS.plateOnly[key(u)]) end
function shown()
    local out = {}
    for _, b in ipairs(B.Icons()) do if b:IsShown() and b.c then out[#out + 1] = b.c.label .. "/" .. tostring(b.e.first or b.e.name) end end
    return table.concat(out, ",")
end
''')
check(ev('B ~= nil and B.On()'), "on to begin with")
check(ev('B.Frame() == nil or not B.Frame():IsShown()'), "nothing used: no bar")

# a buff on him (the game's news of his buffs): Ice Block – its time run back to when it came
ex('''fire("UNIT_AURA", "nameplate2", { addedAuras = { { spellId = 45438, name = "Ice Block", isHelpful = true,
    expirationTime = GetTime() + 8, duration = 10, auraInstanceID = 7, sourceUnit = "nameplate2" } } }); tick(0.2)''')
check(ev('E("nameplate2") and E("nameplate2").cds and E("nameplate2").cds["Ice Block"] ~= nil'), "Ice Block seen on Vel (a buff)")
check(ev('B.Frame():IsShown()') and ev('shown()') == "Ice Block/Vel", "on the bar, his name over it: " + str(ev('shown()')))
check(abs(ev('E("nameplate2").cds["Ice Block"].at - (T - 2)')) < 0.3, "its start: when the buff came (2 s ago)")
check(ev('B.Icons()[1].time:GetText()') in ("5m",), "the time left: " + str(ev('B.Icons()[1].time:GetText()')))

# a stun on you: Kidney Shot – the one rogue in sight
ex('LOC = { { spellID = 408, startTime = GetTime(), locType = "STUN_MECHANIC" } }; fire("LOSS_OF_CONTROL_ADDED"); tick(0.2)')
check(ev('E("nameplate1").cds and E("nameplate1").cds["Kidney Shot"] ~= nil'), "Kidney Shot on you: Shixa's, the one rogue in sight")
check(ev('shown()') == "Kidney Shot/Shixa,Ice Block/Vel", "the soonest back first: " + ev('shown()'))
ex('fire("LOSS_OF_CONTROL_UPDATE"); tick(0.2)')
check(ev('NS.cardSeen.tricksBy.cc') == 1, "the same effect again: once")

# two rogues in sight: the class alone
ex('ENEMY.nameplate3 = { "Nox", "ROGUE" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); T = T + 30')
ex('LOC = { { spellID = 408, startTime = GetTime(), locType = "STUN_MECHANIC" } }; fire("LOSS_OF_CONTROL_ADDED"); tick(0.2)')
check(ev('B.anon.ROGUE and B.anon.ROGUE.cds["Kidney Shot"] ~= nil'), "two rogues in sight: the class alone")
check("Kidney Shot/Rogue" in ev('shown()'), "shown as \"Rogue\": " + ev('shown()'))

# an interrupt on you: the game names who
ex('''fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116, "Player-1-Vel")
LOC = { { spellID = 2139, startTime = GetTime(), locType = "SCHOOL_INTERRUPT" } }; fire("LOSS_OF_CONTROL_ADDED"); tick(0.2)''')
check(ev('E("nameplate2").cds.Counterspell ~= nil'), "Counterspell on you: Vel's, as the game says")
ex('''fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116, "Player-1-Vel"); fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-1", 116, "Player-1-Vel")''')
check(ev('NS.cardSeen.tricksBy.interrupt') == 1, "the game's repeats of one interrupt: once")
# the loss of control first, the name a moment after
ex('''T = T + 40; ENEMY.nameplate4 = { "Ann", "ROGUE" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
LOC = { { spellID = 1766, startTime = GetTime(), locType = "SCHOOL_INTERRUPT" } }; fire("LOSS_OF_CONTROL_ADDED"); tick(0.2)
fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-2", 116, "Player-1-Ann"); tick(0.2)''')
check(ev('E("nameplate4") and E("nameplate4").cds.Kick ~= nil'),
      "a Kick named after its loss of control: Ann's")
check(not ev('B.anon.ROGUE.cds.Kick ~= nil and B.anon.ROGUE.cds.Kick.untilT > GetTime()'), "…not left as \"Rogue\" too")

# out of sight: gone from the bar after 10 s; everyone's with that off
ex('ENEMY = {}; tick(11, 1)')
check(not ev('B.Frame():IsShown()'), "nobody in sight for 10 s: the bar empty")
ex('NS.db.enemyCdsNear = false; B.Paint()')
check(ev('B.Frame():IsShown()') and "Ice Block/Vel" in ev('shown()'), "Only in sight off: everyone's, until they're back")
ex('NS.db.enemyCdsNear = nil')

# Unlock: made-up ones, mouse on; locked again: as it was
ex('NS.StartMove()')
check(ev('B.Frame():IsShown()') and "Kick/Shixa" in ev('shown()') and ev('WatchXEnemyCdsLabel ~= nil'), "Unlock: made-up ones to move, its label")
ex('NS.StopMove(); NS.db.enemyCdsNear = nil; ENEMY = {}; B.Paint()')
check("Shixa" not in ev('shown()'), "locked again: the made-up ones gone")
# /wx cds: a test for 20 s
ex('SlashCmdList.WATCHX("cds")')
check(ev('B.Frame():IsShown()') and ev('shown()').count(",") == 5, "/wx cds: six made-up ones")
ex('tick(21, 1)')
check(not ev('B.Frame():IsShown()'), "…gone after 20 s")
# off: none; the cooldowns still kept for the plates
ex('SlashCmdList.WATCHX("cds off")')
check(ev('NS.db.enemyCds') is False and not ev('B.Frame():IsShown()'), "/wx cds off")
ex('SlashCmdList.WATCHX("cds on")')
check(ev('NS.db.enemyCds') is True, "/wx cds on")
# the test while switched off: shown, not switched on for good – and Kick, back after 6 s, gone from it (not "-1")
ex('NS.db.enemyCds = false; B.Paint(); B.Demo(); tick(8, 1)')
times = str(ev('(function() local t = {} for _, b in ipairs(B.Icons()) do if b:IsShown() then t[#t + 1] = b.time:GetText() end end return table.concat(t, ",") end)()'))
check(ev('B.Frame():IsShown()') and "Kick/" not in ev('shown()') and "-" not in times, "the test, 8 s on: Kick back – gone from it, no time below 0 (%s)" % times)
check(ev('NS.db.enemyCds') is False, "…the test while switched off: still off after (not on for good)")
ex('tick(14, 1)')
check(not ev('B.Frame():IsShown()'), "…and gone after its 20 s")
ex('NS.db.enemyCds = nil')
# more than one row (a busy fight): the bar as tall as its rows – kept on the screen and moved whole; hung by its top
ex(r'''local act = B.Active
local many = {}
for i = 1, 12 do many[i] = { e = { name = "E" .. i, first = "E" .. i, class = "ROGUE" }, c = { label = "Kick", icon = 1, at = GetTime(), dur = 60, untilT = GetTime() + 60 } } end
B.Active = function() return many end
B.Paint(true)
B.Active = act''')
h1 = 34 + 12
check(abs(ev('B.Frame():GetHeight()') - (2 * h1 + 4)) < 0.01 and ev('(B.Frame():GetPoint())') == "TOP",
      "12 at once, 10 a row: the bar two rows tall (%s), hung by its top (%s)" % (ev('B.Frame():GetHeight()'), ev('(B.Frame():GetPoint())')))
ex('ENEMY = {}; B.Paint()')

# the settings: its page, the main page, the setup guide, Unlock's menu and snapping, What's new, /wx commands
ex('NS.OpenWindow("enemycds")')
check(ev('WatchXEnemyCdsOptions ~= nil and WatchXEnemyCdsOptions:IsShown()'), "Settings > Enemy cooldowns")
ex('WatchXEnemyCdsOptions.test:GetScript("OnClick")(WatchXEnemyCdsOptions.test)')
check(ev('B.Frame():IsShown()'), "its Test")

# which ones you follow, and how long they stay
ex(r'''NS.db.enemyCdsNear = false; T = T + 400
local now = GetTime()
NS.plateOnly = NS.plateOnly or {}
NS.plateOnly["Zed-Forever"] = { key = "Zed-Forever", name = "Zed", first = "Zed", class = "MAGE", cds = {
    ["Ice Block"] = { label = "Ice Block", spell = 45438, at = now - 20, dur = 300, untilT = now + 280 },
    Counterspell = { label = "Counterspell", spell = 2139, at = now - 5, dur = 30, untilT = now + 25 },
    ["Arcane Torrent"] = { label = "Arcane Torrent", spell = 999, at = now - 1, dur = 120, untilT = now + 119 },
    ["Immune Charm/Fear/Stun"] = { label = "Immune Charm/Fear/Stun", spell = 998, at = now - 1, dur = 300, untilT = now + 299 } } }
ZED = NS.plateOnly["Zed-Forever"]
function zed() local t = {} for _, x in ipairs(B.Active()) do if x.e == ZED then t[#t + 1] = x.c.label end end table.sort(t) return table.concat(t, ",") end
function plate() local t = {} for _, c in ipairs(NS.ActiveCooldowns(ZED)) do t[#t + 1] = c.label end table.sort(t) return table.concat(t, ",") end''')
check(ev('zed()') == "Arcane Torrent,Counterspell,Ice Block,Immune Charm/Fear/Stun", "every one to begin with: " + ev('zed()'))
ex('B.SetWanted("Ice Block", false)')
check("Ice Block" not in ev('zed()') and "Ice Block" not in ev('plate()'), "one switched off: not on the bar, nor on the nameplate")
ex('B.SetWanted("PvP Trinket", false)')
check("Immune" not in ev('zed()'), "the PvP trinket off: its buffs too")
ex('NS.db.enemyCdsOthers = false')
check(ev('zed()') == "Counterspell", "any other spell off: one not in the list goes – " + ev('zed()'))
ex('NS.db.enemyCdsOthers = nil; NS.db.enemyCdsOff = nil; NS.db.enemyCdsStay = 15')
check(ev('zed()') == "Arcane Torrent,Counterspell,Immune Charm/Fear/Stun", "Stay 15 s: one used 20 s ago gone – " + ev('zed()'))
check("Ice Block" in ev('plate()'), "…the nameplate keeps it till it's back")
ex('NS.db.enemyCdsStay = nil; NS.db.enemyCdsNear = nil; B.sight["Zed-Forever"] = GetTime() - 20')
check(ev('zed()') == "", "out of sight 20 s: gone (normal 10 s)")
ex('NS.db.enemyCdsSight = 30')
check(ev('zed()') != "", "Out of sight 30 s: still there")
ex('NS.db.enemyCdsSight = nil')
# your own time for one: written as you like; the next use takes it (WatchX's shortest-cooldown limit or not)
for txt, want in (("90", 90), ("90s", 90), ("5m", 300), ("1m30", 90), ("1m30s", 90), ("1:30", 90), (" 3:05 ", 185), ("1.5m", 90), ("1h", 3600), ("abc", None), ("0", None), ("", None)):
    got = ev('B.ParseTime(%r)' % txt)
    check(got == want, "the time '%s': %s" % (txt, got))
ex('B.SetTime("Kick", 8)')
check(ev('NS.CooldownOf(1766, "Kick")') == 8 and ev('B.OwnTime("Kick")') == 8, "Kick your own 8 s: its next use takes it (under the 10 s limit too)")
check(ev('NS.CooldownOf(2094, "Blind")') == 300, "…the others WatchX's own")
ex('B.SetTime("PvP Trinket", 120)')
check(ev('NS.CooldownOf(42292, "Immune Charm/Fear/Stun")') == 120, "the PvP trinket's time: its buffs too")
ex('B.SetTime("Kick", nil); B.SetTime("PvP Trinket", nil)')
check(ev('NS.CooldownOf(1766, "Kick")') == 10 and ev('NS.db.enemyCdsTime') is None, "empty: WatchX's own again")
check(ev('''(function() for n in pairs(NS.COOLDOWNS) do local k = B.Key(n) local found = false
    for _, g in ipairs(B.GROUPS) do for _, x in ipairs(g[2]) do if x == k then found = true end end end
    if not found then return n end end return "all" end)()''') == "all", "every cooldown WatchX knows is in the list")
# its page: the ticks, a class at once, all on / off, how long
ex('P = WatchXEnemyCdsOptions; NS.OpenWindow("enemycds")')
check(ev('P.cdBoxes.Kick:GetChecked()') and ev('P.cdBoxes["PvP Trinket"] ~= nil'), "a tick for each, the PvP trinket too")
ex('P.cdBoxes.Blind:SetChecked(false); P.cdBoxes.Blind:GetScript("OnClick")(P.cdBoxes.Blind)')
check(ev('B.Wanted("Blind")') is False, "untick one: not followed")
ex('P.cdHeads.ROGUE:GetScript("OnClick")(P.cdHeads.ROGUE)')
check(ev('B.Wanted("Kick")') is False and ev('B.Wanted("Vanish")') is False and not ev('P.cdBoxes.Kick:GetChecked()'), "a click on Rogue: all of it off")
ex('P.cdHeads.ROGUE:GetScript("OnClick")(P.cdHeads.ROGUE)')
check(ev('B.Wanted("Kick")') is True and ev('B.Wanted("Blind")') is True, "…again: all on")
ex('P.allOff:GetScript("OnClick")(P.allOff)')
check(ev('B.Wanted("Ice Block")') is False and ev('B.Wanted("Hammer of Justice")') is False, "All off")
ex('P.allOn:GetScript("OnClick")(P.allOn)')
check(ev('B.Wanted("Ice Block")') is True and ev('NS.db.enemyCdsOff') is None, "All on")
check(ev('PICK(P.stay, "15 s")') and ev('NS.db.enemyCdsStay') == 15 and ev('P.stay:GetText()') == "15 s", "Stay on the bar: picked 15 s")
ex('P.stay:GetScript("OnClick")(P.stay)')
stay = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, int(ev('#WatchXMenu.buttons')) + 1) if ev('WatchXMenu.buttons[%d]:IsShown()' % i)]
ex('WatchXMenu:Hide()')
check(len(stay) == 8 and "10 min" in stay[-1], "…its list: till it's back, then 15 s to at most 10 min (%s)" % stay[-1:])
check(ev('PICK(P.stay, "10 min")') and ev('NS.db.enemyCdsStay') == 600 and ev('P.stay:GetText()') == "10 min", "…10 min")
check(ev('PICK(P.stay, "Till it\'s back")') and ev('NS.db.enemyCdsStay') is None and ev('P.stay:GetText()') == "Till it's back", "…back to till it's back")
# its time in the list: a click – your own (gold), empty – WatchX's again (grey)
check(ev('P.cdTimes.Blind.text:GetText()') == "5m", "the list: Blind 5m (WatchX's)")
ex('''SHOWN = nil; local oShow = StaticPopup_Show; StaticPopup_Show = function(w, a, b, d) SHOWN = w .. ":" .. tostring(a) .. ":" .. tostring(b) .. ":" .. tostring(d) end
P.cdTimes.Blind:GetScript("OnClick")(P.cdTimes.Blind); StaticPopup_Show = oShow''')
check(ev('SHOWN') == "WATCHX_ENEMYCD_TIME:Blind:5m:Blind", "click its time: your own? " + str(ev('SHOWN')))
ex('''POP = { data = "Blind", editBox = CreateFrame("EditBox") }
POP.editBox:SetText("3m30"); R1 = StaticPopupDialogs.WATCHX_ENEMYCD_TIME.OnAccept(POP, "Blind")''')
ACC = ev('(function() local A = NS.C.accent return ("%02x%02x%02x"):format(math.floor(A[1] * 255 + 0.5), math.floor(A[2] * 255 + 0.5), math.floor(A[3] * 255 + 0.5)) end)()')
check(ev('B.OwnTime("Blind")') == 210 and "3m30s" in ev('P.cdTimes.Blind.text:GetText()') and ACC in ev('P.cdTimes.Blind.text:GetText()'), "3m30: yours, in the accent – " + ev('P.cdTimes.Blind.text:GetText()'))
ex('POP.editBox:SetText("soon"); R2 = StaticPopupDialogs.WATCHX_ENEMYCD_TIME.OnAccept(POP, "Blind")')
check(ev('R2') is True and ev('B.OwnTime("Blind")') == 210, "…one it can't read: kept open, nothing changed")
ex('POP.editBox:SetText(""); StaticPopupDialogs.WATCHX_ENEMYCD_TIME.OnAccept(POP, "Blind")')
check(ev('B.OwnTime("Blind")') is None and ev('P.cdTimes.Blind.text:GetText()') == "5m", "…empty: WatchX's own again")
ui = ui_source()
check('module("Enemy cooldowns"' in ui, "on the main page")
check('Tick("Enemy cooldowns bar"' in ui, "a tick in the setup guide")
check('"WatchXEnemyCds",' in ui and 'WatchXEnemyCds = { "Enemy cooldowns", "enemycds"' in ui, "snaps, and its Unlock menu")
check('{ "Enemy cooldowns", "A bar of the cooldowns' in ui, "What's new")
check("cds [on/off]" in open("../WatchX.lua", encoding="utf-8").read(), "/wx commands names it")
check("EnemyCds.lua" in open("../WatchX.toc", encoding="utf-8").read(), "in the toc")
check("**Enemy cooldowns**" in open("../README.md", encoding="utf-8").read() and "pick which ones" in open("../README.md", encoding="utf-8").read(), "README")
check('{ "Enemy cooldowns: yours to pick"' in ui and "Settings > Enemy cooldowns|r sets which ones show, their times and how long they stay" in ui and "Click a time to set your own" in ui, "What's new, the setup guide: picking them")

check(errors(ev) == [], "no errors: " + str(errors(ev)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
