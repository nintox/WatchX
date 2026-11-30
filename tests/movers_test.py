# The Killboard: who's gone up and who's gone down since a week ago, what each did this week – and who's been quiet.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
IsInGuild = function() return true end
function now() return time() end
function hear(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "GUILD", from) end
for _, k in ipairs({ "Vex-Ash", "Nyx-Fen", "Dro-Axe" }) do NS.EnemyRecord(k, (k:gsub("-", " "))).class = "ROGUE"; NS.SetKOS(k, true) end
local day = 86400
-- Old-Guy: three KOS kills ten days ago, nothing since
for i = 1, 3 do hear("Old-Guy", "X", "Vex-Ash", "Vex Ash", "ROGUE", "Old-Guy", now() - 10 * day - i * 100, "Tarren Mill") end
-- New-Guy: four KOS kills the last two days
for i = 1, 4 do hear("New-Guy", "X", "Nyx-Fen", "Nyx Fen", "ROGUE", "New-Guy", now() - i * 3600, "Southshore") end
''')
ex('tick(1)')
kb = ev('NS.Killboard()')
ex('KB = NS.Killboard(); function P(n) for i, p in ipairs(KB.people) do if p.name == n then return p, i end end end')
check(ev('select(2, P("New-Guy"))') < ev('select(2, P("Old-Guy"))'), "now: New-Guy above Old-Guy")
check(ev('P("New-Guy").move') in (1, "new") and ev('P("Old-Guy").move') == -1 if ev('P("New-Guy").move') == 1 else ev('P("New-Guy").move') == "new",
      "New-Guy up (or new), Old-Guy down: " + str(ev('tostring(P("New-Guy").move)')) + " / " + str(ev('tostring(P("Old-Guy").move)')))
check(ev('P("New-Guy").weekKos') == 4, "New-Guy: 4 KOS kills this week")
check(ev('P("Old-Guy").quiet') == 10, "Old-Guy: quiet for 10 days")
ex('NS.ShowHistory("standings"); tick(0.3, 0.1)')
rows = ev('(function() local t = {} for _, r in ipairs(WatchXHistory.kb.rows) do if r:IsShown() then t[#t + 1] = r.name:GetText() .. " [" .. r.rel:GetText() .. "]" end end return table.concat(t, " | ") end)()')
print("    " + str(rows))
check("+4 KOS this week" in str(rows) and "quiet 10 d" in str(rows), "under the names: the week's work, and who's been quiet")
check("Media\\Icons\\down" in str(rows), "Old-Guy's red arrow down")
feed = ev('(function() local t = {} for _, b in ipairs(WatchXHistory.kb.feed.pool) do if b:IsShown() then t[#t + 1] = b.text:GetText() end end return table.concat(t, " | ") end)()')
check("THIS WEEK" in str(feed), "the latest: who's gone up and down most this week")
ex('for _, r in ipairs(WatchXHistory.kb.rows) do if r.name:GetText() == "Old Guy" then r:GetScript("OnClick")(r) end end; tick(0.1, 0.1)')
card = ev('(function() local t = {} for _, b in ipairs(WatchXHistory.kb.lines.pool) do if b:IsShown() then t[#t + 1] = (b.text:GetText() or "") .. " " .. (b.right:GetText() or "") end end return table.concat(t, " | ") end)()')
print("    card: " + str(card)[:200])
check("Quiet for 10 days" in str(card) and "since last week" in str(card), "his card: quiet for 10 days, down since last week")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("movers:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
