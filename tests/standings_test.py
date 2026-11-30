# Standings: every kill one of you makes on an enemy player and every time one kills one of you (a gank), shared with
# guild and friends like KOS – a kill told by two in a group is one kill with both in it; each tells only their own;
# the History's Standings tab: most wanted (who's killed you and yours the most) and hunters (who's killed the most).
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
SAID = {}
C_ChatInfo.SendAddonMessage = function(p, msg, chan, to) table.insert(SAID, chan .. "|" .. msg) end
IsInGuild = function() return true end
function now() return time() end
function hear(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "GUILD", from) end
function sent(s) local n = 0 for _, m in ipairs(SAID) do if m:find(s, 1, true) then n = n + 1 end end return n end
function st() return NS.Standings() end
function enemy(key) for _, e in ipairs(st().enemies) do if e.key == key then return e end end end
function hunter(name) for _, h in ipairs(st().hunters) do if h.name == name then return h end end end
''')
# your kill: told to the guild, in the log
ex('NS.EnemyRecord("Grim-Hex", "Grim Hex").class = "ROGUE"; NS.playerGuids["G1"] = "Grim-Hex"; SAID = {}; NS.OnPlayerKill("G1"); tick(2)')
check(ev('sent("GUILD|W1~X~Grim-Hex~Grim Hex~ROGUE~Rikerud~")') == 1, "your kill on an enemy player goes to the guild: " + str(ev('SAID[1]')))
check(ev('enemy("Grim-Hex").kills') == 1 and ev('enemy("Grim-Hex").hunters["Rikerud"]') == 1, "in the standings: 1 kill, by you")
# the same kill told by one in your group: one kill, both in it
ex('hear("Kari-Berg", "X", "Grim-Hex", "Grim Hex", "ROGUE", "Kari-Berg", now(), "Southshore"); tick(1)')
check(ev('enemy("Grim-Hex").kills') == 1 and ev('enemy("Grim-Hex").hunters["Kari-Berg"]') == 1, "a groupmate tells the same kill: still one kill, both of you in it")
ex('hear("Kari-Berg", "X", "Grim-Hex", "Grim Hex", "ROGUE", "Kari-Berg", now(), "Southshore"); tick(1)')
check(ev('enemy("Grim-Hex").hunters["Kari-Berg"]') == 1, "told twice: counted once")
# a later kill: another one
ex('tick(120, 10); hear("Kari-Berg", "X", "Grim-Hex", "Grim Hex", "ROGUE", "Kari-Berg", now(), "Tarren Mill"); tick(1)')
check(ev('enemy("Grim-Hex").kills') == 2 and ev('hunter("Kari-Berg").kills') == 2, "a later kill: two kills, Kari in both")
# only their own: a kill told "by" someone else is not taken
ex('hear("Ola-Nord", "X", "Grim-Hex", "Grim Hex", "ROGUE", "Kari-Berg", now() + 1000, ""); tick(1)')
check(ev('enemy("Grim-Hex").kills') == 2, "a kill told for someone else: not taken")
# ganks: Bram killed Kari, then Ola; then you
ex('hear("Kari-Berg", "Y", "Bram-Stone", "Bram Stone", "WARRIOR", "Kari-Berg", now(), "Hillsbrad Fields"); hear("Ola-Nord", "Y", "Bram-Stone", "Bram Stone", "WARRIOR", "Ola-Nord", now() - 300, ""); tick(1)')
check(ev('enemy("Bram-Stone").ganks') == 2 and ev('enemy("Bram-Stone").victims["Kari-Berg"]') == 1, "ganks: Bram killed Kari and Ola")
ex('NS.nearby["Bram-Stone"] = { key = "Bram-Stone", name = "Bram Stone", targetingMe = time() }; SAID = {}; NS.OnPlayerDead(); tick(2)')
check(ev('sent("~Y~Bram-Stone~Bram Stone~WARRIOR~Rikerud~")') == 1 and ev('enemy("Bram-Stone").ganks') == 3, "killed by Bram yourself: told, three ganks")
check(ev('hunter("Rikerud").deaths') == 1 and ev('hunter("Rikerud").kills') == 1, "you: 1 kill, killed once")
# too old: not taken
ex('hear("Kari-Berg", "Y", "Old-Foe", "Old Foe", "MAGE", "Kari-Berg", now() - 90 * 86400, ""); tick(1)')
check(ev('enemy("Old-Foe")') is None, "three months old: not taken")
# the History's Standings tab
ex('NS.ShowHistory("standings"); tick(0.5, 0.1)')
check(ev('WatchXHistory:IsShown() and WatchXHistory.tab') == "standings", "History > Standings opens (/wx standings too)")
row1 = ev('WatchXHistory.rows[1].key')
check(row1 == "Bram-Stone", "most wanted first: Bram (killed us 3 times) above Grim: " + str(row1))
check(ev('WatchXHistory.rows[1].cells[5]:GetText()').endswith("3|r"), "his row says killed us 3")
ex('WatchXHistory.stHunt:GetScript("OnClick")(WatchXHistory.stHunt); tick(0.2, 0.1)')
check(ev('WatchXHistory.rows[1].hunter and WatchXHistory.rows[1].hunter.name') == "Kari-Berg", "hunters: Kari first (2 kills)")
ex('WatchXHistory:Hide()')
# the tooltip: who they've killed, who's killed them
ex('TIPL = {}; local oA = GameTooltip.AddLine; GameTooltip.AddLine = function(self, t, ...) TIPL[#TIPL + 1] = tostring(t) end; NS.AddEnemyHistoryLines("Bram-Stone"); GameTooltip.AddLine = oA')
tip = " | ".join(str(v) for v in ev('TIPL').values())
check("Killed us 3" in tip and "Kari 1" in tip, "the tooltip: killed us 3×, Kari 1, … " + tip[:160])
# someone says hello: your own kills and ganks go out again, not others'
ex('tick(61, 1); SAID = {}; hear("Lise-Dal", "H", "123"); tick(12)')   # (a minute on: what was just sent isn't sent again)
check(ev('sent("~X~Grim-Hex~Grim Hex~ROGUE~Rikerud~")') >= 1 and ev('sent("~Y~Bram-Stone~Bram Stone~WARRIOR~Rikerud~")') >= 1, "hello: your own go out again")
check(ev('sent("~Kari-Berg~")') == 0, "…not others'")
# sharing off: nothing out
ex('NS.db.kosShare = false; SAID = {}; NS.EnemyRecord("Pip-Ash", "Pip Ash"); NS.playerGuids["G2"] = "Pip-Ash"; NS.OnPlayerKill("G2"); tick(2)')
check(ev('sent("~X~")') == 0, "'Share my KOS list' off: nothing sent")
ex('NS.db.kosShare = nil')
# a killing blow: yours only (the game names you as the one who landed it) – counted, shown big, not shared
ex('NS.EnemyRecord("Zed-Fox", "Zed Fox").class = "MAGE"; NS.playerGuids["G3"] = "Zed-Fox"; SAID = {}; PLAYED = 0; local oP = NS.PlayChoice; NS.PlayChoice = function() PLAYED = PLAYED + 1 end; fire("PARTY_KILL", "Player-1-0001", "G3"); NS.PlayChoice = oP; tick(2)')
check(ev('NS.db.enemies["Zed-Fox"].kbs') == 1 and ev('NS.db.killingBlows') == 1, "your killing blow: counted (on him, and all yours)")
check(ev('WatchXKillingBlow and WatchXKillingBlow:IsShown() and WatchXKillingBlow.who:GetText()') == "Zed Fox" and ev('PLAYED') == 1, "KILLING BLOW on the screen, his name, a sound")
check(ev('sent("~X~Zed-Fox~")') == 1 and ev('sent("Player-1")') == 0, "the kill is shared, the killing blow isn't (yours only)")
ex('fire("PARTY_KILL", "Party-1-0002", "G3"); tick(0.2, 0.1)')
check(ev('NS.db.enemies["Zed-Fox"].kbs') == 1, "a groupmate's killing blow: not yours")
ex('tick(3, 0.5)')
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("standings:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
