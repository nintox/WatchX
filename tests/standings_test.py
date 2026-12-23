# Standings: every kill one of you makes on an enemy player and every time one kills one of you (a gank), shared with
# guild and friends like KOS – a kill told by two in a group is one kill with both in it; each tells only their own;
# the History's Standings tab: the Killboard (you, your guild and friends ranked by KOS kills, then bounties).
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
# the History's Standings tab: the Killboard – ranked by KOS kills, then bounties
ex('NS.SetKOS("Grim-Hex", true)')
ex('NS.EnemyRecord("Bram-Stone").wanted = { copper = 50000, by = "Ola-Nord", kills = 3, t = now(), claims = { { by = "Lise", full = "Lise-Dal", t = now(), paid = now() } } }')
ex('NS.ShowHistory("standings"); tick(0.5, 0.1)')
check(ev('WatchXHistory:IsShown() and WatchXHistory.tab') == "standings", "History > Standings opens (/wx standings too)")
check(ev('WatchXHistory.kb:IsShown()') and not ev('WatchXHistory.scroll:IsShown()'), "the Killboard instead of the list")
kb = ev('(function() local t = {} for i, r in ipairs(WatchXHistory.kb.rows) do if r:IsShown() then t[#t + 1] = r.name:GetText() end end return table.concat(t, ",") end)()')
print("    board: " + str(kb))
check(str(kb).startswith("Kari Berg,Rikerud,Lise Dal"), "ranked: Kari (2 KOS kills), you (1), Lise (a bounty)")
check(ev('WatchXHistory.kb.rows[1].crown:IsShown()'), "#1 wears the crown")
check("5g" in str(ev('WatchXHistory.kb.rows[3].cells[5]:GetText()')), "Lise's bounty gold: 5g")
check("|cffff3030" in str(ev('WatchXHistory.kb.tiles[1].value:GetText()')) and "2" in str(ev('WatchXHistory.kb.tiles[1].value:GetText()')), "tile: 2 KOS kills")
check("Kari" in str(ev('WatchXHistory.kb.tiles[4].value:GetText()')), "GAMER #1: Kari")
check(ev('WatchXHistory.kb.cardName:GetText()') == "Kari Berg", "the card beside it: the first one's")
ex('WatchXHistory.kb.rows[2]:GetScript("OnClick")(WatchXHistory.kb.rows[2]); tick(0.2, 0.1)')
check(ev('WatchXHistory.kb.cardName:GetText()') == "Rikerud", "click a row: their card")
lines = ev('(function() local t = {} for _, b in ipairs(WatchXHistory.kb.lines.pool) do if b:IsShown() then t[#t + 1] = b.text:GetText() end end return table.concat(t, " | ") end)()')
print("    card: " + str(lines)[:300])
check("Grim Hex" in str(lines) and "Bram Stone" in str(lines), "your card: the KOS player you killed, who killed you")
feed = ev('(function() local t = {} for _, b in ipairs(WatchXHistory.kb.feed.pool) do if b:IsShown() then t[#t + 1] = b.text:GetText() end end return table.concat(t, " | ") end)()')
print("    latest: " + str(feed)[:300])
check("claimed the bounty on" in str(feed) and "killed" in str(feed), "the latest: bounties, kills, deaths")
ex('WatchXHistory:Hide()')
# the tooltip: who they've killed, who's killed them
ex('TIPL = {}; local oA = GameTooltip.AddLine; GameTooltip.AddLine = function(self, t, ...) TIPL[#TIPL + 1] = tostring(t) end; NS.AddEnemyHistoryLines("Bram-Stone"); GameTooltip.AddLine = oA')
tip = " | ".join(str(v) for v in ev('TIPL').values())
check("Killed you and yours 3" in tip and "Kari 1" in tip, "the tooltip: killed you and yours 3×, Kari 1, … " + tip[:160])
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
ex('fire("PARTY_KILL", "Player-1-0002", "G3"); tick(0.2, 0.1)')
check(ev('NS.db.enemies["Zed-Fox"].kbs') == 1, "a groupmate's killing blow: not yours")
# alone in the world: what isn't another player's is yours; in a group a hidden one can't be told
ex('''KB_G, KB_S, KB_I = UnitGUID, issecretvalue, IsInGroup
UnitGUID = function(u) if u == "pet" then return "Pet-0-7" end return KB_G(u) end
HID = {}; issecretvalue = function(v) return v == HID end''')
def by(att, group):
    ex('IsInGroup = function() return %s end' % group)
    return ev('NS.KillBy(%s) == true' % att)
check(by('"Pet-0-7"', 'true'), "your pet's killing blow: yours, in a group too")
check(by('HID', 'false') and not by('HID', 'true'), "hidden: yours alone, not in a group")
check(not by('"Player-9-9"', 'false') and not by('nil', 'false'), "another player's, or not told: not yours")
ex('UnitGUID, issecretvalue, IsInGroup = KB_G, KB_S, KB_I')
# you die with three on you: the one targeting you last gets the kill, the others were with them – and the game's
# damage meter (Damage Taken, read once you're dead and out of the fight) gives how much each one dealt you
ex(r"""
METER = { totalAmount = 1000, combatSpells = {
  { spellID = 1, totalAmount = 600, combatSpellDetails = { unitName = "Vor Tusk", unitClassFilename = "WARRIOR", isMob = false, isPet = false, amount = 600 } },
  { spellID = 2, totalAmount = 300, combatSpellDetails = { unitName = "Kel Shade-Realm", unitClassFilename = "ROGUE", isMob = false, isPet = false, amount = 300 } },
  { spellID = 3, totalAmount = 100, combatSpellDetails = { unitName = "Venture Co. Laborer", unitClassFilename = "WARRIOR", isMob = true, amount = 100 } },
} }
INFIGHT = true
C_DamageMeter = { IsDamageMeterAvailable = function() return true end,
  GetCombatSessionSourceFromType = function(s, t, g) if t ~= 7 then return nil end if INFIGHT then local x = {} SECRET[x] = true return x end return METER end }
NS.EnemyRecord("Vor-Tusk", "Vor Tusk").class = "WARRIOR"
NS.EnemyRecord("Kel-Shade", "Kel Shade").class = "ROGUE"
NS.EnemyRecord("Pim-Lo", "Pim Lo").class = "MAGE"
NS.nearby["Kel-Shade"] = { key = "Kel-Shade", name = "Kel Shade", targetingMe = time() }
NS.nearby["Vor-Tusk"] = { key = "Vor-Tusk", name = "Vor Tusk", targetingMe = time() - 4 }
NS.nearby["Pim-Lo"] = { key = "Pim-Lo", name = "Pim Lo", targetingMe = time() - 12 }
SAID = {}; CHATLINES = {}
NS.OnPlayerDead()
""")
check(ev('sent("~Y~Kel-Shade~")') == 0, "the meter hidden (still in the fight): not told yet")
ex('tick(1, 0.5); INFIGHT = false; tick(1, 0.5)')
d = ev('NS.lastDeath')
print("    death: best=%s pct=%s" % (d.best, dict(d.pct.items()) if d.pct else None))
check(d.best == "Kel-Shade", "killed by the one targeting you last: Kel")
check(ev('NS.lastDeath.pct["Kel-Shade"]') == 30 and ev('NS.lastDeath.pct["Vor-Tusk"]') == 60, "their share of the damage: Kel 30%, Vor 60% (the mob's 10% counted, not shown)")
withs = [ev('NS.lastDeath.with[%d]' % i) for i in (1, 2)]
check(withs == ["Vor-Tusk", "Pim-Lo"], "with: Vor (most damage first), then Pim (only seen on you)")
said = str(ev('table.concat(CHATLINES, "\\n")'))
print("    " + said.replace("\n", "\n    ")[-300:])
check("Kel Shade 30%, with Vor Tusk 60%, Pim Lo" in said, "said in chat: 'Kel Shade 30%, with Vor Tusk 60%, Pim Lo'")
msg = [str(m) for m in ev('SAID').values() if "~Y~Kel-Shade~" in str(m)]
print("    sent: " + (msg[0] if msg else "-"))
check(len(msg) >= 1 and msg[0].endswith("~30~Vor-Tusk:60,Pim-Lo:"), "told with the damage: ~30~Vor-Tusk:60,Pim-Lo:")
# a friend hears it: the same in their log
ex('hear("Kari-Berg", "Y", "Kel-Shade", "Kel Shade", "ROGUE", "Kari-Berg", now(), "Crossroads", "45", "Vor-Tusk:40,Bad Key!:9")')
g = ev('(function() for _, g in ipairs(NS.KOSLogFor("Kel-Shade").g) do if g.who == "Kari-Berg" then return g end end end)()')
check(g and g.p == 45 and g["with"][1].k == "Vor-Tusk" and g["with"][1].p == 40 and g["with"][2] is None, "heard: Kari's death, Kel 45% with Vor 40% (a bad name dropped)")
# the Killboard's latest: the share and who was with them
ex('NS.ShowHistory("standings"); tick(0.5, 0.1)')
feed = ev('(function() local t = {} for _, b in ipairs(WatchXHistory.kb.feed.pool) do if b:IsShown() then t[#t + 1] = b.text:GetText() end end return table.concat(t, " | ") end)()')
print("    latest: " + str(feed)[:400])
check("30%" in str(feed) and "with" in str(feed) and "Vor Tusk" in str(feed) and "60%" in str(feed), "latest: 'Kel Shade 30% killed You · with Vor Tusk 60%, Pim Lo'")
ex('WatchXHistory:Hide()')
# no meter at all (or it's off): the names alone, told at once
ex('C_DamageMeter = nil; tick(30, 1); NS.nearby = {}; NS.nearby["Pim-Lo"] = { key = "Pim-Lo", name = "Pim Lo", targetingMe = time() }; SAID = {}; NS.OnPlayerDead(); tick(0.2, 0.1)')
check(ev('sent("~Y~Pim-Lo~")') == 1 and ev('NS.lastDeath.pct') is None, "no damage meter: told at once, no %")
ex('tick(3, 0.5)')
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("standings:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
