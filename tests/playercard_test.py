# An enemy's card: click one in the lists (or on the Killboard) – KOS and the bounty up top with the buttons; Seen
# (last, by whom, where, lately, usual places, the note), Fights (who they killed, who killed them), Bounty & latest,
# and the whole history under it with filters. Right-click: the old menu.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
IsInGuild = function() return true end
GetNumGuildMembers = function() return 2 end
GetGuildRosterInfo = function(i) if i == 1 then return "Kari-Berg", "Officer", 1, 60, "Mage", "Tarren Mill", "", "", true, 0, "MAGE" end return "Ola-Nord", "Member", 2, 58, "Priest", "", "", "", false, 0, "PRIEST" end
function now() return time() end
function hear(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "GUILD", from) end
function shown(L) local t = {} for _, b in ipairs(L.pool) do if b:IsShown() then t[#t + 1] = (b.text:GetText() or "") .. " " .. (b.right:GetText() or "") end end return table.concat(t, " | ") end
local r = NS.EnemyRecord("Vex-Ash", "Vex Ash")
r.class, r.level, r.race, r.guild = "ROGUE", 60, "Undead", "Night Talons"
r.note = "camps the flight path"
r.firstSeen, r.seen = time() - 86400 * 3, 5
''')
ex('NS.SetKOS("Vex-Ash", true)')
ex('NS.EnemyRecord("Vex-Ash").wanted = { copper = 500000, by = "Tor-Lund", kills = 5, t = now() - 3600, claims = { { by = "Kari", full = "Kari-Berg", t = now() - 600, zone = "Tarren Mill, Hillsbrad Foothills" } } }')
ex('hear("Kari-Berg", "X", "Vex-Ash", "Vex Ash", "ROGUE", "Kari-Berg", now() - 600, "Tarren Mill, Hillsbrad Foothills"); tick(1)')
ex('hear("Ola-Nord", "Y", "Vex-Ash", "Vex Ash", "ROGUE", "Ola-Nord", now() - 7200, "Southshore, Hillsbrad Foothills"); tick(1)')
ex('hear("Kari-Berg", "S", "Vex-Ash", "Vex Ash", "ROGUE", "Kari-Berg", now() - 300, 1424, 563, 204, "Tarren Mill, Hillsbrad Foothills"); tick(1)')
# from the lists: a click opens the card
ex('NS.ShowHistory("kos"); tick(0.3, 0.1)')
key = ev('WatchXHistory.lp.rows[1].key')
check(key == "Vex-Ash", "the KOS list: Vex first")
ex('WatchXHistory.lp.rows[1]:GetScript("OnDoubleClick")(WatchXHistory.lp.rows[1], "LeftButton"); tick(0.2, 0.1)')
check(ev('WatchXHistory.pc:IsShown()') and not ev('WatchXHistory.lp:IsShown()'), "double-click: the whole card instead of the list")
check(ev('WatchXHistory.pc.name:GetText()') == "Vex Ash", "his name")
line = str(ev('WatchXHistory.pc.line:GetText()'))
check("60 Undead" in line and "Night Talons" in line, "level, race, class, guild: " + line)
badges = str(ev('WatchXHistory.pc.badges:GetText()'))
print("    badges: " + badges)
check("KOS" in badges and "WANTED" in badges and "1/5 kills" in badges and "Tor Lund" in badges, "KOS and the bounty (reward, kills, by whom)")
seen = str(ev('shown(WatchXHistory.pc.boxes[1].lines)'))
print("    seen: " + seen)
check("Kari Berg" in seen and "Tarren Mill" in seen and "56.3, 20.4" in seen, "seen: by Kari, where, the spot")
check("camps the flight path" in seen, "and the note")
fights = str(ev('shown(WatchXHistory.pc.boxes[2].lines)'))
print("    fights: " + fights)
check("Killed you and yours 1" in fights and "You and yours killed them 1" in fights and "(you 0" in fights and "Ola Nord" in fights and "Kari Berg" in fights, "fights: you and yours (yours alone in brackets), who he killed, who killed him")
bounty = str(ev('shown(WatchXHistory.pc.boxes[3].lines)'))
print("    bounty: " + bounty)
check("a kill" in bounty and "1/5 kills" in bounty and "owed" in bounty and "Tor Lund" in bounty, "bounty: reward a kill, kills, posted by Tor, Kari's claim owed")
hist = str(ev('shown(WatchXHistory.pc.hist.lines)'))
print("    history: " + hist[:300])
check("TODAY" in hist and "claimed" in hist and "killed them" in hist and "they killed" in hist, "the history: kills, deaths, bounty, by day")
ex('for _, b in ipairs(WatchXHistory.pc.hist.filters) do if b.key == "death" then b:GetScript("OnClick")(b) end end; tick(0.1, 0.1)')
hist = str(ev('shown(WatchXHistory.pc.hist.lines)'))
check("they killed" in hist and "claimed" not in hist, "filter: deaths only")
# the buttons
ex('WatchXHistory.pc.kos:GetScript("OnClick")(WatchXHistory.pc.kos); tick(0.1, 0.1)')
check(not ev('NS.db.enemies["Vex-Ash"].kos'), "the KOS button: off KOS")
ex('WatchXHistory.pc.back:GetScript("OnClick")(WatchXHistory.pc.back); tick(0.1, 0.1)')
check(not ev('WatchXHistory.pc:IsShown()') and ev('WatchXHistory.lp:IsShown()'), "Back: the list again")
# right-click: the old menu, not the card
ex('NS.SetKOS("Vex-Ash", true); NS.RefreshHistory(); MENU = nil; local m = NS.EnemyMenu; NS.EnemyMenu = function(_, k) MENU = k end; WatchXHistory.lp.rows[1]:GetScript("OnClick")(WatchXHistory.lp.rows[1], "RightButton"); NS.EnemyMenu = m; tick(0.1, 0.1)')
check(ev('MENU') == "Vex-Ash" and not ev('WatchXHistory.pc:IsShown()'), "right-click: the menu")
# from the Killboard's card: an enemy's line opens his card
ex('NS.ShowHistory("standings"); tick(0.2, 0.1)')
ex('for _, b in ipairs(WatchXHistory.kb.lines.pool) do if b:IsShown() and b.key == "Vex-Ash" then b:GetScript("OnClick")(b) break end end; tick(0.1, 0.1)')
check(ev('WatchXHistory.pc:IsShown() and WatchXHistory.pcKey') == "Vex-Ash", "Killboard: click an enemy on a card – his card")
ex('WatchXHistory.tabs[1]:GetScript("OnClick")(WatchXHistory.tabs[1]); tick(0.1, 0.1)')
check(not ev('WatchXHistory.pc:IsShown()'), "a tab: the card goes")
# the Killboard: Kari (guild roster) is Guild, an officer, online
ex('NS.ShowHistory("standings"); tick(0.2, 0.1)')
check("Officer" in str(ev('WatchXHistory.kb.cardRel:GetText()')) and "online" in str(ev('WatchXHistory.kb.cardRel:GetText()')), "Kari from the guild roster: Guild · Officer · online")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("player card:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
