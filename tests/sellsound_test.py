# The portal seller's sounds: while you sell (not in an instance), someone invites you – Ready check – and someone
# joins your group – Quest done; each picked or off in Settings > Portal seller. Not while you don't sell, not for
# someone on your "Don't sell to" list, not for who's there already, one a second at most.
import sys
from harness import load, errors

STUBS = r'''
KNOWN = { [10059] = true, [11416] = true }
function IsPlayerSpell(id) return KNOWN[id] == true end
C_Spell.GetSpellName = function(id) return ({ [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge" })[id] end
C_ChatInfo.SendChatMessage = function() end
C_PartyInfo = C_PartyInfo or {}
C_PartyInfo.InviteUnit = function() end
function GetRealZoneText() return "Elwynn Forest" end
function GetSubZoneText() return "" end
function UnitFactionGroup() return "Alliance", "Alliance" end
INSTANCE = false
function IsInInstance() return INSTANCE, INSTANCE and "party" or "none" end
PARTY = {}
function IsInGroup() return #PARTY > 0 end
function IsInRaid() return false end
local oldName = UnitName
function UnitName(u) local i = type(u) == "string" and tonumber(u:match("^party(%d)$")) if i then return PARTY[i] end return oldName(u) end
PLAYED = {}
function PlaySound(id, chan) PLAYED[#PLAYED + 1] = tostring(id) .. "@" .. tostring(chan) return true end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function played() local t = table.concat(PLAYED, ","); PLAYED = {} return t end
function invite(n) fire("PARTY_INVITE_REQUEST", n, false, false, false, false, false, "") end
function roster(...) PARTY = { ... }; fire("GROUP_ROSTER_UPDATE") end
''')
READY, QUEST = "8960@Master", "2@Master"
ex('played(); invite("Bob")')
check(ev('played()') == "", "not selling: an invite makes no sound of WatchX's")
ex('roster("Kari")')
check(ev('played()') == "", "…nor someone joining")
ex('roster(); tick(2, 0.5); NS.db.sellPrice = 10000; SlashCmdList.WATCHX("sell"); played()')
check(ev('NS.Sell.on') == True, "selling")
ex('invite("Bob")')
check(ev('played()') == READY, "someone invites you: Ready check")
ex('tick(1.5, 0.5); NS.Sell.SetBlocked("Grief", "test"); invite("Grief")')
check(ev('played()') == "", "…one on your Don't sell to list: nothing")
ex('roster("Kari")')
check(ev('played()') == QUEST, "someone joins your group: Quest done")
ex('roster("Kari")')
check(ev('played()') == "", "…the same group again: nothing")
ex('roster("Kari", "Lys")')
check(ev('played()') == "", "…another within the second: once")
ex('tick(1.5, 0.5); roster("Kari", "Lys", "Odd")')
check(ev('played()') == QUEST, "…another after it: again")
ex('tick(1.5, 0.5); roster("Kari")')
check(ev('played()') == "", "someone leaves: nothing")
ex('tick(1.5, 0.5); PARTY = { "Kari", "Nils" }; fire("PLAYER_ENTERING_WORLD"); fire("GROUP_ROSTER_UPDATE")')
check(ev('played()') == "", "after a loading screen: who's there already makes no sound")
ex('NS.db.sounds = NS.db.sounds or {}; NS.db.sounds.sellJoin = "ping"; tick(1.5, 0.5); roster("Kari", "Nils", "Ola")')
check(ev('played()') == "3175@Master", "your own pick (Map ping) plays")
ex('NS.db.sounds.sellJoin = "off"; NS.db.sounds.sellInvite = "off"; tick(1.5, 0.5); roster("Kari", "Nils", "Ola", "Per"); invite("Bob")')
check(ev('played()') == "", "Off: none")
ex('NS.db.sounds.sellJoin, NS.db.sounds.sellInvite = nil, nil; INSTANCE = true; tick(1.5, 0.5); invite("Bob")')
check(ev('played()') == "", "in an instance: none")
ex('INSTANCE = false; SlashCmdList.WATCHX("sell"); tick(1.5, 0.5); invite("Bob")')
check(ev('NS.Sell.on') == False and ev('played()') == "", "selling stopped: none")
# in a battleground (not selling): the raid's news, all game long – the group not looked through for buyers
ex('GS = 0; local o = NS.Sell.GroupSet; NS.Sell.GroupSet = function(...) GS = GS + 1 return o(...) end; INSTANCE = true; for i = 1, 10 do fire("GROUP_ROSTER_UPDATE") end; INSTANCE = false; NS.Sell.GroupSet = o')
check(ev('GS') == 0, "in an instance, not selling: the group's news not looked through (%s)" % ev('GS'))
# the settings page: a row for each, with the choice on its button
ex('NS.OpenWindow("sellopt"); tick(0.2, 0.1)')
ex(r'''
function btnText(s) for _, f in ipairs(FRAMES) do if f.__kind == "Button" and f.Paint and f.GetFontString and tostring(f:GetFontString():GetText() or f.__text or ""):find(s, 1, true) then return true end end
  for _, f in ipairs(FRAMES) do if f.__kind == "Button" and f.Paint and tostring(f.__text or ""):find(s, 1, true) then return true end end return false end
''')
ex('if NS.BuildSellSettings and not WatchXSellOptions then NS.BuildSellSettings() end')
check(ev('WatchXSellOptions ~= nil') and ev('btnText("Ready check")') and ev('btnText("Quest done")'),
      "Settings > Portal seller: 'Someone invites you [Ready check]', 'Someone joins your group [Quest done]'")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("seller sounds: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
