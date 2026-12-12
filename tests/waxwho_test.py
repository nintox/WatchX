# Who in your guild runs WatchX: a hello carries the version, and each one online answers "here too" (I); the
# Enemies window counts your guild's online ones – "● 3 run WatchX in your guild", who and which version on hover.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAID = {}
C_ChatInfo.SendAddonMessage = function(p, msg, chan, to) table.insert(SAID, chan .. "|" .. msg) end
IsInGuild = function() return true end
ROSTER = { { "Kari-Berg", true }, { "Ola-Nord", false }, { "Lise-Dal", true }, { "Tor-Lund", true } }
GetNumGuildMembers = function() return #ROSTER end
GetGuildRosterInfo = function(i) local r = ROSTER[i]; return r[1], "", 0, 60, "", "", "", "", r[2] end
function hear(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "GUILD", from) end
function sent(s) local n = 0 for _, m in ipairs(SAID) do if m:find(s, 1, true) then n = n + 1 end end return n end
''')
ex('hear("Kari-Berg", "H", "123", "2.39.0"); tick(3, 0.5)')
check(ev('sent("GUILD|W1~I~")') == 1, "a guildmate's hello: 'here too' (I) back to the guild, with your version")
ex('hear("Lise-Dal", "I", "2.37.0"); hear("Ola-Nord", "I", "2.39.0"); tick(6, 1)')
names = ev('(function() local t = {} for _, u in ipairs(NS.WatchXGuild()) do t[#t + 1] = u.name .. " " .. tostring(u.ver) end return table.concat(t, ", ") end)()')
print("    online: " + str(names))
check(str(names) == "Kari-Berg 2.39.0, Lise-Dal 2.37.0", "your guild's online ones heard from: Kari and Lise (Ola's offline), their versions")
ex('NS.ShowHistory("all"); tick(0.3, 0.1)')
check("3 run WatchX in your guild" in str(ev('WatchXHistory.wax.text:GetText()')), "the Enemies window: '3 run WatchX in your guild' (you too)")
ex('NS.GetVersion = function() return "2.39.0" end')
ex('TIPL = {}; local oA, oD = GameTooltip.AddLine, GameTooltip.AddDoubleLine; GameTooltip.AddLine = function(self, t) TIPL[#TIPL + 1] = tostring(t) end; GameTooltip.AddDoubleLine = function(self, a, b) TIPL[#TIPL + 1] = tostring(a) .. " = " .. tostring(b) end; WatchXHistory.wax:GetScript("OnEnter")(WatchXHistory.wax); GameTooltip.AddLine, GameTooltip.AddDoubleLine = oA, oD')
tip = " | ".join(str(v) for v in ev('TIPL').values())
print("    tip: " + tip)
check("Lise Dal = 2.37.0" in tip and "older" in tip, "hover: who and which version – an older one marked")
ex('CHATLINES = {}; SlashCmdList["WATCHX"]("who")')
said = str(ev('table.concat(CHATLINES, " ")'))
check("3 online in your guild run WatchX" in said and "Kari Berg 2.39.0" in said, "/wx who: " + said[-120:])
# a second hello within the minute: no second "here too"
ex('SAID = {}; hear("Tor-Lund", "H", "456", "2.39.0"); tick(2, 0.5)')
check(ev('sent("~I~")') == 0, "another hello within a minute: no second 'here too'")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("wax who:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
