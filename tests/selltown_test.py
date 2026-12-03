# The portal seller in a town: never the town you're in – in Darnassus you sell Stormwind and Ironforge, in Ironforge
# Stormwind and Darnassus, in Stormwind Ironforge and Darnassus. A request for the town you stand in is left alone,
# "where to?" names only the others, and what you sell (the start line, the ledger) says where you are. Outside a
# town: all you know.
import sys
from harness import load, errors

STUBS = r'''
KNOWN = { [10059] = true, [11416] = true, [11419] = true }   -- Stormwind, Ironforge, Darnassus
function IsPlayerSpell(id) return KNOWN[id] == true end
C_Spell.GetSpellName = function(id) return ({ [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge", [11419] = "Portal: Darnassus" })[id] end
WHISPERS = {}
C_ChatInfo.SendChatMessage = function(text, kind, _, to) if kind == "WHISPER" then WHISPERS[#WHISPERS + 1] = { to = to, text = text } end end
C_PartyInfo = C_PartyInfo or {}
C_PartyInfo.InviteUnit = function() end
ZONE = "Darnassus"
function GetRealZoneText() return ZONE end
function GetSubZoneText() return "" end
function UnitFactionGroup() return "Alliance", "Alliance" end
function IsInInstance() return false, "none" end
function IsInGroup() return false end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function hear(msg, from) fire("CHAT_MSG_CHANNEL", msg, from) end
function towns() return table.concat(NS.Sell.MyTowns(), ", ") end
function listed(n) for _, e in ipairs(NS.Sell.list) do if e.name == n then return e end end end
function wto(n) local t = {} for _, w in ipairs(WHISPERS) do if w.to == n then t[#t + 1] = w.text end end return table.concat(t, " | ") end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
''')
for zone, want in [("Darnassus", "Stormwind, Ironforge"), ("Ironforge", "Stormwind, Darnassus"),
                   ("Stormwind City", "Ironforge, Darnassus"), ("Elwynn Forest", "Stormwind, Ironforge, Darnassus")]:
    ex('ZONE = %r' % zone)
    check(ev('towns()') == want, "in %s: you sell %s" % (zone, want))

ex('ZONE = "Ironforge"; NS.db.sellPrice = 50000; CHATLINES = {}; SlashCmdList.WATCHX("sell")')
check(ev('said("Stormwind, Darnassus")') and ev('said("you\'re in Ironforge")'), "start selling in Ironforge: 'Stormwind, Darnassus (you're in Ironforge)'")
hear = lambda m, n: ex('hear(%r, %r)' % (m, n))
hear("WTB port to IF", "Kari-Berg")
check(not ev('listed("Kari-Berg")') and ev('wto("Kari-Berg")') == "", "in Ironforge, 'WTB port to IF': left alone (not listed, nothing whispered)")
hear("WTB port to darn pls", "Per-Berg")
check(ev('listed("Per-Berg") ~= nil') and "Portal to Darnassus" in str(ev('wto("Per-Berg")')), "'WTB port to darn': listed, told the price")
hear("anyone port pls", "Lys-Berg")
w = str(ev('wto("Lys-Berg")'))
print("    " + w)
check("where to? Stormwind or Darnassus" in w and "Ironforge" not in w.split("I'm")[0], "no town said: 'where to? Stormwind or Darnassus' – not Ironforge")
ex('fire("CHAT_MSG_WHISPER", "IF", "Lys-Berg")')
check(ev('listed("Lys-Berg").town') is None, "…their answer 'IF' (where you are): not taken as a sale")
# you fly to Darnassus: what you sell changes with you
ex('ZONE = "Darnassus"; fire("ZONE_CHANGED_NEW_AREA")')
hear("WTB port to IF", "Bram-Berg")
check(ev('listed("Bram-Berg") ~= nil') and "Portal to Ironforge" in str(ev('wto("Bram-Berg")')), "in Darnassus now: a port to IF is yours to sell")
ex('NS.Sell.ShowBook(true)')
check("you're in Darnassus" in str(ev('WatchXSellBook and WatchXSellBook.state:GetText()')) and "Stormwind, Ironforge" in str(ev('WatchXSellBook.state:GetText()')),
      "the ledger: 'Selling – Stormwind, Ironforge (you're in Darnassus)'")
# only the town you're in known: nothing to sell here
ex('KNOWN = { [11419] = true }; NS.Sell.Forget()')
check("no portal to sell from here" in str(ev('NS.Sell.OfferText()')), "only Darnassus known, in Darnassus: 'no portal to sell from here'")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("portal seller in a town: " + ("ALL PASSED" if not fails else "%d FAILED" % len(fails)))
sys.exit(1 if fails else 0)
