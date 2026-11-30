# Me (History > Me, /wx me): what's happened to you and what you've done – kills, killing blows, deaths, KOS kills,
# bounties won / posted / owed, your lists, the cards you got; and all of it in time with filters.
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
function now() return time() end
function hear(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "GUILD", from) end
function shown(L) local t = {} for _, b in ipairs(L.pool) do if b:IsShown() then t[#t + 1] = (b.text:GetText() or "") .. " " .. (b.right:GetText() or "") end end return table.concat(t, " | ") end
local r = NS.EnemyRecord("Nyx-Fen", "Nyx Fen"); r.class = "WARLOCK"
local d = NS.EnemyRecord("Dro-Axe", "Dro Axe"); d.class = "WARRIOR"
''')
# a killing blow on a KOS player
ex('NS.SetKOS("Nyx-Fen", true); NS.playerGuids["G1"] = "Nyx-Fen"; fire("PARTY_KILL", "Player-1-0001", "G1"); tick(3)')
# killed by Dro
ex('NS.nearby["Dro-Axe"] = { key = "Dro-Axe", name = "Dro Axe", targetingMe = time() }; NS.OnPlayerDead(); tick(2)')
# your bounty on Dro, claimed by Ola (you owe)
ex('NS.EnemyRecord("Dro-Axe").wanted = { copper = 250000, by = "Rikerud", kills = 1, t = now() - 100, claims = { { by = "Ola", full = "Ola-Nord", t = now() - 50 } } }')
# you claimed Kari's bounty on Nyx (Kari owes you)
ex('NS.EnemyRecord("Nyx-Fen").wanted = { copper = 300000, by = "Kari-Berg", kills = 3, t = now() - 1000, claims = { { by = "Rikerud", full = "Rikerud", t = now() - 40 } } }')
# a note, a card
ex('NS.SetNote("Dro-Axe", "charges from the hill")')
ex('NS.MyLog("card-stealth", "Nyx-Fen", "Vanish")')
ex('NS.ShowHistory("me"); tick(0.3, 0.1)')
check(ev('WatchXHistory.me:IsShown()') and not ev('WatchXHistory.scroll:IsShown()'), "Me: your own page")
tiles = [str(ev('WatchXHistory.me.tiles[%d].value:GetText()' % i)) for i in range(1, 7)]
print("    tiles: " + " / ".join(tiles))
check(tiles[0] == "1" and "1" in tiles[1] and tiles[2] == "1" and "1" in tiles[3], "kills 1, killing blows 1, deaths 1, KOS kills 1")
check("30g" in tiles[4] and "25g" in tiles[5], "bounties won 30g, posted 25g")
box2 = str(ev('shown(WatchXHistory.me.boxes[2].lines)'))
print("    bounties: " + box2)
check("Ola Nord" in box2 and "25g" in box2 and "Kari Berg" in box2 and "30g" in box2, "you owe Ola 25g, Kari owes you 30g")
check("pay at a mailbox" in str(ev('WatchXHistory.me.owe:GetText()')), "up top: you owe – pay at a mailbox")
box3 = str(ev('shown(WatchXHistory.me.boxes[3].lines)'))
check("1 players" in box3 and "Stealth 1" in box3.replace("  ", " ").replace(" 1", " 1"), "your lists: KOS 1, a stealth card")
hist = str(ev('shown(WatchXHistory.me.hist.lines)'))
print("    history: " + hist[:400])
check("Killing blow" in hist and "Killed by" in hist and "claimed your bounty" in hist and "You claimed" in hist
      and "Note on" in hist and "Stealth card" in hist and "on KOS" in hist, "your history: all of it")
check(hist.count("Killing blow") == 1 and "You killed" not in hist, "the killing blow and the kill: one line")
ex('for _, b in ipairs(WatchXHistory.me.hist.filters) do if b.key == "bounties" then b:GetScript("OnClick")(b) end end; tick(0.1, 0.1)')
hist = str(ev('shown(WatchXHistory.me.hist.lines)'))
check("claimed" in hist and "Killed by" not in hist, "filter: bounties only")
ex('SlashCmdList["WATCHX"]("standings"); tick(0.1, 0.1); SlashCmdList["WATCHX"]("me"); tick(0.1, 0.1)')
check(ev('WatchXHistory.tab') == "me" and ev('WatchXHistory.me:IsShown()'), "/wx me")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
# click an enemy on your page: their card in its place – your page not left under it (seen in game)
ex('NS.ShowHistory("me"); tick(0.3, 0.1); NS.ShowPlayerCard("Dro-Axe"); tick(0.3, 0.1)')
check(ev('WatchXHistory.pc:IsShown()') and not ev('WatchXHistory.me:IsShown()'), "an enemy's card from your page: in its place, your page hidden under it")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("me:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
