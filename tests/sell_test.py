# The portal seller (PortalSeller.lua): while you sell, who wants a portal in Say, Yell, whispers and your channels is
# listed – a click casts that portal (the game's spell button). By itself: your price and where you are whispered, and
# an invite – once per player in 5 minutes, only for a portal you know, never to one on "Don't sell to". No town:
# "where to?", their answer fills it in. Test mode: nothing sent. A portal cast: its buyers faint for a minute, then
# gone, noted as sales; a trade notes what they paid. Not in instances; a fight: the rows wait (the game's rule).
import sys
from harness import load, errors

STUBS = r'''
KNOWN = { [10059] = true, [11416] = true }   -- Stormwind and Ironforge (not Darnassus)
function IsPlayerSpell(id) return KNOWN[id] == true end
C_Spell.GetSpellName = function(id) return ({ [10059] = "Portal: Stormwind", [11416] = "Portal: Ironforge", [11419] = "Portal: Darnassus" })[id] end
WHISPERS, INVITES = {}, {}
C_ChatInfo.SendChatMessage = function(text, kind, _, to) if kind == "WHISPER" then WHISPERS[#WHISPERS + 1] = { to = to, text = text } end end
C_PartyInfo = C_PartyInfo or {}
C_PartyInfo.InviteUnit = function(name) INVITES[#INVITES + 1] = name end
ZONE = "Elwynn Forest"   -- (just outside Stormwind: all three towns for sale)
function GetRealZoneText() return ZONE end
function GetSubZoneText() return "Goldshire" end
INST = false
function IsInInstance() return INST, INST and "party" or "none" end
GROUP, LEAD, NGROUP = {}, true, 1
function IsInGroup() return next(GROUP) ~= nil end
function UnitInParty(n) return GROUP[n] or false end
function GetNumGroupMembers() return NGROUP end
function UnitIsGroupLeader() return LEAD end
function IsShiftKeyDown() return false end
COMBAT = false
function InCombatLockdown() return COMBAT end
RUNES = 7
C_Item.GetItemCount = function(id) return id == 17032 and RUNES or 0 end
ERR_TRADE_COMPLETE = "Trade complete."
TRADEMONEY, NPCNAME = 0, nil
function GetTargetTradeMoney() return TRADEMONEY end
local un = UnitName
function UnitName(u) if u == "NPC" then return NPCNAME end return un(u) end
function GetMerchantNumItems() return 2 end
function GetMerchantItemID(i) return i == 2 and 17032 or 4470 end
function GetMerchantItemInfo(i) return "Item", 1, i == 2 and 2000 or 50, 1 end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function hear(msg, from, kind) fire(kind or "CHAT_MSG_CHANNEL", msg, from or "Kari-Berg") end
function row(i) local r = _G["WatchXSellRow" .. i]; return r and r:IsShown() and r or nil end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
function wto(n) local t = {} for _, w in ipairs(WHISPERS) do if w.to == n then t[#t + 1] = w.text end end return t end
''')
S = 'NS.Sell'

# 1) reading a line: a request or not, and the town
def parse(msg, whisper=False):
    r = ev('{ %s.Parse(%r, %s) }' % (S, msg, 'true' if whisper else 'false'))
    return r[1], r[2] if 2 in r else None
cases = [
    ("WTB port to IF", False, True, "Ironforge"),
    ("LF mage SW pls", False, True, "Stormwind"),
    ("anyone port darn?", False, True, "Darnassus"),
    ("WTS portals SW IF Darn, PST", False, False, None),
    ("if anyone has a port to sw", False, True, "Stormwind"),
    ("teleport to sw", False, False, "Stormwind"),
    ("WTB Rune of Portals x10", False, False, None),
    ("can i get to the port in menethil", False, False, None),
    ("LF healer for SM", False, False, None),
    ("WTB |cffffffff|Hitem:17032::::|h[Rune of Portals]|h|r", False, False, None),
    ("port to if?", True, True, "Ironforge"),
    ("SW port from IF please", False, True, "Stormwind"),
    ("LFW [Tailoring] \\ [Enchanting]  your mats+fee. Portals. 55lvl water. SW. /w [inv] if you need something", False, False, None),
    ("LFW portals, cheap, /w me", False, False, None),
    ("need port to IF, will tip", False, True, "Ironforge"),
]
for msg, wh, req, town in cases:
    got = parse(msg, wh)
    check(got[0] == req and got[1] == town, "%s%r: %s, %s" % ("whisper " if wh else "", msg, "a request" if req else "not one", town or "no town"))

# 2) not selling yet (off after each login): nothing heard
ex('hear("WTB port to IF")')
check(ev('#%s.list' % S) == 0 and not ev('WatchXSell and WatchXSell:IsShown()'), "not selling (off after login): nothing listed, no panel")

# 3) /wx sell: on; a price; a request from a channel: listed, invited, whispered the price and where you are
ex('NS.db.sellPrice = 10000; CHATLINES = {}; SlashCmdList.WATCHX("sell")')
check(ev('%s.on' % S) and ev('said("The portal seller is |cff40ff40on|r")') and ev('said("Stormwind, Ironforge")'), "/wx sell: on – says which portals you know")
check(ev('WatchXSell:IsShown()'), "…the panel")
ex('hear("WTB port to IF")')
check(ev('#%s.list' % S) == 1 and ev('row(1) ~= nil') and "Ironforge" in str(ev('row(1).name:GetText()')), "a request: listed – Kari › Ironforge")
check(ev('row(1):GetAttribute("type1")') == "spell" and ev('row(1):GetAttribute("spell1")') == "Portal: Ironforge", "…its row casts Portal: Ironforge (the game's spell button)")
check(ev('INVITES[1]') == "Kari-Berg", "…invited")
w = ev('wto("Kari-Berg")')
print("    whisper: " + str(w[1]))
check(len(list(w.values())) == 1 and "Portal to Ironforge for 1g" in str(w[1]) and "invite sent" in str(w[1]) and "Elwynn Forest (Goldshire)" in str(w[1]),
      "…whispered: the portal, your price, invite sent, where you are")
ex('tick(30, 5); hear("WTB port to IF!!")')
check(len(list(ev('wto("Kari-Berg")').values())) == 1 and ev('#INVITES') == 1, "asks again within 5 minutes: no second whisper or invite")

# 4) no town said: "where to?" – their whispered answer fills it in, and they're told
ex('hear("LF mage port", "Ola-Dag", "CHAT_MSG_YELL")')
w = ev('wto("Ola-Dag")')
check(ev('row(2) ~= nil') and "where to" in str(ev('row(2).name:GetText()')) and not ev('row(2):GetAttribute("type1")'),
      "no town: listed as 'where to?' – its click casts nothing")
check("where to? Stormwind or Ironforge, 1g each" in str(w[1]), "…asked: where to? Stormwind or Ironforge, 1g each – " + str(w[1]))
ex('hear("if", "Ola-Dag", "CHAT_MSG_WHISPER")')
w = ev('wto("Ola-Dag")')
check(ev('row(2):GetAttribute("spell1")') == "Portal: Ironforge" and len(list(w.values())) == 2 and "Portal to Ironforge" in str(w[2]),
      "…they whisper 'if': Ironforge, and told the price")

# 5) a town whose portal you don't know, another mage's ad, yourself, one on your list, an instance: nothing
ex('hear("WTB port to darnassus", "Lys-Dag"); hear("WTS portals to all cities", "Mage-Two"); hear("WTB port to SW", "Rikerud-Forever")')
ex('NS.Sell.SetBlocked("Sly", "didn\'t pay"); hear("WTB port to SW", "Sly-Fox")')
ex('INST = true; hear("WTB port to SW", "Inn-Side"); INST = false')
check(ev('#%s.list' % S) == 2, "Darnassus (not known), a WTS ad, yourself, a blocked player, an instance: none listed")
check(len(list(ev('wto("Sly-Fox")').values())) == 0 and ev('#INVITES') == 2, "…the blocked one: never whispered or invited")

# 6) a party that's full: no invite – the whisper says "in a moment"
ex('GROUP = { ["Kari-Berg"] = true, Ola = true }; NGROUP = 5; hear("WTB port to SW", "Per-Hill")')
check(ev('#INVITES') == 2 and "in a moment" in str(ev('wto("Per-Hill")')[1]), "your party full: not invited – told 'in a moment'")
check("in group" in str(ev('row(1).info:GetText()')), "Kari joined: 'in group'")

# 7) you cast Portal: Ironforge: their rows faint, 'portal up'; a minute later gone, noted as sales
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 11416)')
check("portal up" in str(ev('row(1).info:GetText()')) and ev('row(1):GetAlpha()') < 1, "Portal: Ironforge cast: Kari's row faint, 'portal up'")
check(ev('#NS.db.sellLog') == 2 and ev('NS.db.sellLog[1].d') == "Ironforge", "…both Ironforge buyers noted as sales")
# a trade with Kari: what she paid
ex('NPCNAME = "Kari"; fire("TRADE_SHOW"); TRADEMONEY = 15000; fire("TRADE_MONEY_CHANGED"); fire("TRADE_CLOSED"); fire("UI_INFO_MESSAGE", 0, "Trade complete.")')
check(ev('NS.db.sellLog[1].c') == 15000 and ev('said("Kari paid 1g 50s")'), "a trade with Kari: 1g 50s noted on her sale")
ex('tick(62, 2)')
names = [str(ev('row(%d).name:GetText()' % i)) for i in (1, 2, 3) if ev('row(%d) ~= nil' % i)]
check(len(names) == 1 and "Per" in names[0], "a minute later: the Ironforge buyers gone – Per (Stormwind) still there")
# a trade from someone who bought nothing: not noted
ex('NPCNAME = "Random"; fire("TRADE_SHOW"); TRADEMONEY = 500; fire("TRADE_MONEY_CHANGED"); fire("UI_INFO_MESSAGE", 0, "Trade complete.")')
check(ev('#NS.db.sellLog') == 2 and not ev('said("Random paid")'), "a trade with someone who bought nothing: not a sale")

# 8) not heard from for 3 minutes (not in your group): off the list
ex('GROUP = {}; NGROUP = 1; tick(185, 5)')
check(ev('#%s.list' % S) == 0 and ev('WatchXSell.empty:IsShown()'), "not heard from in 3 minutes: gone – 'listening …'")

# 9) test mode: nothing sent, said in your chat
ex('NS.db.sellTest = true; CHATLINES = {}; hear("need a port to stormwind", "Tess-Ting")')
check(len(list(ev('wto("Tess-Ting")').values())) == 0 and ev('#INVITES') == 2 and ev('said("In test mode nothing is sent.")') and ev('said("Portal to Stormwind")'),
      "test mode: nothing sent – what would be, in your chat")
check("TEST" in str(ev('WatchXSell.title:GetText()')), "…TEST in the panel's title")
ex('NS.db.sellTest = nil')

# 10) in a fight: the rows wait (the game won't let addons change spell buttons); after it, there
ex('COMBAT = true; hear("WTB port to SW", "Fight-Er")')
check(ev('row(2) == nil'), "a request in a fight: its row waits")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('row(2) ~= nil') and ev('row(2):GetAttribute("spell1")') == "Portal: Stormwind", "…after the fight: there")

# 11) /wx sell test: a pretend buyer, nothing sent
ex('WHISPERS = {}; SlashCmdList.WATCHX("sell test")')
check(ev('row(3) ~= nil') and "Testbuyer" in str(ev('row(3).name:GetText()')) and len(list(ev('WHISPERS').values())) == 0, "/wx sell test: a pretend buyer – nothing sent")

# 11b) Don't sell to a name with a space (Forever's "Moms Mistake"): off the list at once, and not listed again
ex('hear("WTB port to SW", "Moms Mistake-Forever"); tick(0.2, 0.1)')
check(ev('NS.Sell.Find("Moms Mistake") ~= nil'), "Moms Mistake asks: on the list")
ex('NS.Sell.SetBlocked("Moms Mistake", "from the list")')
check(ev('NS.Sell.Find("Moms Mistake") == nil') and ev('NS.Sell.Blocked("Moms Mistake-Forever") ~= nil') and ev('NS.Sell.Blocked("MomsMistake") ~= nil'),
      "Don't sell to Moms Mistake: off the list – and known with or without the space")
ex('tick(400, 30); hear("WTB port to SW pls", "Moms Mistake-Forever"); tick(0.2, 0.1)')
check(ev('NS.Sell.Find("Moms Mistake") == nil'), "…asks again: not listed")
ex('NS.Sell.SetBlocked("Moms Mistake", false)')

# 11c) what they wrote: on the panel's tooltip and the ledger's; the money (trades in, runes out); Don't sell to in the ledger
ex('hear("WTB port to SW, 1g ok?", "Hanne Lie-Forever"); tick(0.2, 0.1)')
w = ev('table.concat(NS.Sell.SaidLines(NS.Sell.Find("Hanne Lie").b), " / ")')
check("WTB port to SW, 1g ok?" in str(w), "what they wrote: kept for the tooltips (%s)" % w)
ex('NS.Sell.Bought(2, 20)')
c = ev('NS.Sell.Cash()[#NS.Sell.Cash()]')
check(c is not None and c.c == -40000 and "20 Rune of Portals" in str(c.n), "20 Runes of Portals bought: -4g in the money")
ex('NS.Sell.Bought(1, 5)')
check(ev('NS.Sell.Cash()[#NS.Sell.Cash()].c') == -40000, "…something else bought: not in it")
ex('NS.Sell.ShowBook(true)')
cash = ev('table.concat(NS.Sell.LowerLines("cash"), " || ")')
print("    money:", cash)
check("Today:" in str(cash) and "-4g" in str(cash) and "Rune of Portals" in str(cash), "the ledger's Money: today's in and out, each line")
check(any(("Kari" in str(cash) and "+" in str(cash)) for _ in [0]), "…the gold a buyer traded you (Kari)")
ex('NS.Sell.SetBlocked("Sly Fox", "didn\'t pay")')
blk = ev('table.concat(NS.Sell.LowerLines("block"), " || ")')
check("Sly Fox" in str(blk) and "didn't pay" in str(blk), "the ledger's Don't sell to: who and why (%s)" % blk)
ex('WatchXSellBook.tabs[2]:GetScript("OnClick")(WatchXSellBook.tabs[2])')
check(ev('WatchXSellBook.view') == "cash" and "Today:" in str(ev('WatchXSellBook.lines[1]:GetText()')), "the MONEY tab: the money in the list")
ex('WatchXSellBook.tabs[1]:GetScript("OnClick")(WatchXSellBook.tabs[1]); NS.Sell.SetBlocked("Sly Fox", false); NS.Sell.ShowBook(false)')

# 12) a vendor with Runes of Portals: its price noted; the runes in your bags on the panel
ex('fire("MERCHANT_SHOW")')
check(ev('NS.db.sellRune') == 2000, "a vendor's Rune of Portals: 20s noted")
check("7 runes" in str(ev('WatchXSell.runes:GetText()')), "the panel: 7 runes")

# 13) the settings page: price, the rune, the list, sales
ex('NS.OpenWindow("sell"); tick(0.2, 0.1)')
check(ev('WatchXSellOptions:IsShown()'), "Settings > Portal seller: its page")
check(ev('NS.Sell.ParseMoney("1g 50s")') == 15000 and ev('NS.Sell.ParseMoney("75s")') == 7500 and ev('NS.Sell.ParseMoney("2")') == 20000
      and ev('NS.Sell.ParseMoney("")') is None, "prices: 1g 50s, 75s, 2 (gold), blank")
page = ev('(function() local t = {} for _, f in ipairs(FRAMES) do if (f.__parent == WatchXSellOptions or (f.__parent and f.__parent.__parent == WatchXSellOptions)) and f.__kind == "FontString" and f:IsShown() ~= false then t[#t + 1] = tostring(f:GetText()) end end return table.concat(t, " | ") end)()')
check("you keep 80s a portal" in str(page), "the rune 20s, your price 1g: you keep 80s a portal")
check("Sly" in str(page) and "didn't pay" in str(page), "Don't sell to: Sly – didn't pay")
check("Kari" in str(page) and "1g 50s" in str(page), "Sales: Kari › Ironforge 1g 50s")

# 14) Unlock: it moves and lines up like the others
ex('SNAPPED = 0; local s = NS.Snap; NS.Snap = function(f) if f == WatchXSell then SNAPPED = SNAPPED + 1 end return s(f) end')
ex('NS.StartMove(); tick(0.2, 0.1); WatchXSell:GetScript("OnDragStart")(WatchXSell); WatchXSell:GetScript("OnDragStop")(WatchXSell); NS.StopMove()')
check(ev('SNAPPED') == 1 and ev('NS.db.sellPoint ~= nil'), "Unlock bars: dragged, lined up with the others, saved")

# 15) the teleports button's right-click: selling off (and on)
ex('CHATLINES = {}; WatchXPorts:GetScript("OnClick")(WatchXPorts, "RightButton")')
check(not ev('NS.Sell.on') and not ev('WatchXSell:IsShown()') and ev('#NS.Sell.list') == 0, "right-click the teleports button: selling off – the panel gone")
ex('WatchXPorts:GetScript("OnClick")(WatchXPorts, "RightButton")')
check(ev('NS.Sell.on'), "…and on again")
ex('SlashCmdList.WATCHX("sell off")')

# 16) not a mage: never
ex('UnitClass = function() return "Warrior", "WARRIOR" end; CHATLINES = {}; SlashCmdList.WATCHX("sell")')
check(not ev('NS.Sell.on') and ev('said("for mages")'), "a warrior: /wx sell – for mages")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("portal seller:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
