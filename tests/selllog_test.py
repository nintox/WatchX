# The portal ledger (PortalSeller.lua): a window of its own while you sell – every buyer (where to, how far, what they
# paid; "ported · not paid" in red, "paid · no portal yet" in gold), today's numbers, a trade open now (a buyer or not),
# and What happened: every request, whisper, invite, join, portal and trade. Right-click a buyer: paid by your word.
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
STUBS += r"""
PLAYERMONEY = 0
function GetPlayerTradeMoney() return PLAYERMONEY end
"""
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r"""
function hear(msg, from, kind) fire(kind or "CHAT_MSG_CHANNEL", msg, from or "Kari-Berg") end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
function brow(i) local r = WatchXSellBook.rows[i]; return r and r:IsShown() and r or nil end
function btext(i) local r = brow(i); return r and (r.name:GetText() .. " | " .. r.town:GetText() .. " | " .. r.st:GetText() .. " | " .. r.paid:GetText()) or "" end
function lines() local t = {} for _, l in ipairs(WatchXSellBook.lines) do t[#t + 1] = tostring(l:GetText()) end return table.concat(t, "\n") end
function trade(who, money, gave)
    NPCNAME = who; fire("TRADE_SHOW"); TRADEMONEY = money; PLAYERMONEY = gave or 0; fire("TRADE_MONEY_CHANGED")
end
function done() fire("TRADE_CLOSED"); fire("UI_INFO_MESSAGE", 0, "Trade complete."); PLAYERMONEY = 0 end
""")

# 1) start selling: the ledger opens by itself (Settings: Open the ledger when you start)
ex('NS.db.sellPrice = 10000; SlashCmdList.WATCHX("sell")')
check(ev('WatchXSellBook == nil or not WatchXSellBook:IsShown()'), "/wx sell: the panel only – the ledger doesn't open by itself (normal)")
ex('SlashCmdList.WATCHX("sell off"); NS.db.sellBookOpen = true; SlashCmdList.WATCHX("sell")')
check(ev('WatchXSellBook ~= nil and WatchXSellBook:IsShown()'), "…Open the ledger when you start ticked: it opens with it")
check("Selling" in str(ev('WatchXSellBook.state:GetText()')) and "1g a portal" in str(ev('WatchXSellBook.state:GetText()')),
      "…its top: selling, your portals, 1g a portal – " + str(ev('WatchXSellBook.state:GetText()')))
check("Started selling" in ev('lines()'), "…What happened: started selling")
check(ev('WatchXSellBook.none:IsShown()'), "…no buyers yet")

# 2) a request: a buyer, asked → whispered/invited; the log says so
ex('hear("WTB port to IF")')
check("Kari" in ev('btext(1)') and "Ironforge" in ev('btext(1)') and "invited" in ev('btext(1)'), "a request: Kari › Ironforge, invited – " + ev('btext(1)'))
log = ev('lines()')
check("Kari" in log and "wants" in log and "Ironforge" in log and "WTB port to IF" in log, "…logged: Kari wants Ironforge 'WTB port to IF'")
check("Invited" in log and "Whispered" in log, "…logged: invited, whispered")

# 3) joins your group: "in your group"; the log says so
ex('GROUP = { ["Kari-Berg"] = true }; NGROUP = 2; fire("GROUP_ROSTER_UPDATE")')
check("in your group" in ev('btext(1)') and "joined your group" in ev('lines()'), "Kari joins: 'in your group', logged")

# 4) a trade open now: who, what's in it, a buyer
ex('trade("Kari", 10000)')
check("Trading with Kari" in str(ev('WatchXSellBook.trade:GetText()')) and "a buyer, Ironforge" in str(ev('WatchXSellBook.trade:GetText()'))
      and "no portal yet" in str(ev('WatchXSellBook.trade:GetText()')), "a trade open: Trading with Kari: +1g · a buyer, Ironforge – no portal yet")
ex('done()')
check("paid · no portal yet" in ev('btext(1)') and "1g" in ev('btext(1)'), "paid before the portal: 'paid · no portal yet', 1g – " + ev('btext(1)'))
check("Trade with" in ev('lines()') and "+1g" in ev('lines()'), "…logged: Trade with Kari: +1g")
check("1 paid, no portal yet" in str(ev('WatchXSellBook.sum:GetText()')), "…today: 1 paid, no portal yet")

# 5) another asks, gets the portal, doesn't pay: red; Kari: ported · paid
ex('hear("LF mage IF", "Ola-Dag"); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c1", 11416)')
rows = [ev('btext(%d)' % i) for i in (1, 2, 3)]
kari = [r for r in rows if "Kari" in r][0]
ola = [r for r in rows if "Ola" in r][0]
check("ported · paid" in kari, "Portal: Ironforge – Kari: ported · paid")
check("ported · not paid" in ola and "ff5050" in ola, "…Ola: ported · not paid (red)")
check("Portal: Ironforge" in ev('lines()') and "for Kari, Ola" in ev('lines()'), "…logged: Portal: Ironforge – for Kari, Ola")
s = str(ev('WatchXSellBook.sum:GetText()'))
check("2 ported" in s and "1g in" in s and "1 ported, not paid" in s, "…today: 2 ported · 1g in · 1 ported, not paid – " + s)

# 6) your word: Ola paid (a trade WatchX didn't see)
ex('local b; for _, o in ipairs(NS.Sell.Book()) do if o.n == "Ola" then b = o end end; NS.Sell.Mark(b, true)')
ola = [ev('btext(%d)' % i) for i in (1, 2, 3) if "Ola" in ev('btext(%d)' % i)][0]
check("ported · paid" in ola and "1g" in ola and "marked paid" in ev('lines()'), "Ola marked paid by you: ported · paid, 1g – logged")
check(ev('(function() for _, s in ipairs(NS.db.sellLog) do if s.n == "Ola" then return s.c end end end)()') == 10000, "…her sale too: 1g")

# 7) a trade with someone not on the list: noted 'not a buyer'; money you gave: noted
ex('trade("Random", 500)')
check("not a buyer" in str(ev('WatchXSellBook.trade:GetText()')), "a trade open with someone else: 'not a buyer on your list'")
ex('done()')
check("Random" in ev('lines()') and "not a buyer" in ev('lines()'), "…logged: Trade with Random: +5s (not a buyer)")
ex('trade("Kari", 0, 5000); done()')
check("you gave" in ev('lines()') and "50s" in ev('lines()'), "you give Kari 50s back: logged")
kari = [ev('btext(%d)' % i) for i in (1, 2, 3) if "Kari" in ev('btext(%d)' % i)][0]
check("1g" in kari, "…Kari's paid still 1g (what you gave: in her tooltip)")

# 8) she leaves the group after the portal: noted, no warning
ex('GROUP = {}; NGROUP = 1; fire("GROUP_ROSTER_UPDATE")')
check("left your group" in ev('lines()') and "no portal yet" not in ev('lines()').split("\n")[0], "Kari leaves after her portal: logged, no warning")

# 9) after a reload: the list is gone, the ledger isn't – a trade still finds the buyer
ex('wipe(NS.Sell.list); for _, b in ipairs(NS.Sell.Book()) do end')
ex('CHATLINES = {}; trade("Ola", 2000); done()')
check(ev('said("Ola paid 20s")'), "after a reload (list empty): Ola's trade still noted on her – 'Ola paid 20s'")

# 10) the ledger: right-click menu, tooltip, Clear done, close and open again (/wx sell log, the book on the panel)
ex('MENUITEMS = nil; local s = NS.ShowMenu; NS.ShowMenu = function(a, t, items) MENUITEMS = items; return s(a, t, items) end')
ex('brow(1):GetScript("OnClick")(brow(1), "RightButton")')
items = ev('(function() local t = {} for _, i in ipairs(MENUITEMS or {}) do t[#t + 1] = i[1] end return table.concat(t, " | ") end)()')
check("Take it off the ledger" in str(items) and "sell to" in str(items), "right-click a buyer: a menu – " + str(items))
ex('brow(1):GetScript("OnEnter")(brow(1))')
check(ev('GameTooltip:IsShown()'), "hover a buyer: the tooltip")
ex('WatchXSellBook.clear:GetScript("OnClick")(WatchXSellBook.clear)')
check(ev('WatchXSellBook.none:IsShown()') and len(ev('lines()')) > 50, "Clear done: the ported ones off – What happened stays")
ex('SlashCmdList.WATCHX("sell log")')
check(not ev('WatchXSellBook:IsShown()'), "/wx sell log: closes it")
ex('WatchXSell.book:GetScript("OnClick")(WatchXSell.book)')
check(ev('WatchXSellBook:IsShown()'), "…the book on the panel: opens it")

# 11) test mode and the pretend buyer: in the ledger, marked (test), not a sale
ex('NS.db.sellTest = true; SlashCmdList.WATCHX("sell test")')
check("Testbuyer" in ev('btext(1)') and "(test)" in ev('lines()'), "/wx sell test: the pretend buyer in the ledger, (test)")
ex('local n = #NS.db.sellLog; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c2", 10059); NSLOG = n')
check(ev('#NS.db.sellLog == NSLOG') and "ported" in ev('btext(1)') + ev('btext(2)'), "…its portal: ported in the ledger, not a sale")
ex('NS.db.sellTest = nil')

# 12) stop: the ledger stays open, says not selling; the open ones gone; switched off: no auto-open
ex('hear("WTB port to SW", "Late-Guy"); SlashCmdList.WATCHX("sell off")')
check(ev('WatchXSellBook:IsShown()') and "Not selling" in str(ev('WatchXSellBook.state:GetText()')), "stop selling: the ledger stays, 'Not selling now'")
check(any("Late" in ev('btext(%d)' % i) and "gone" in ev('btext(%d)' % i) for i in (1, 2, 3)), "…Late-Guy (no portal): gone")
check("Stopped selling" in ev('lines()'), "…logged: stopped selling")
ex('WatchXSellBook:Hide(); NS.db.sellBookOpen = false; SlashCmdList.WATCHX("sell")')
check(not ev('WatchXSellBook:IsShown()'), "Open the ledger unticked: it doesn't open by itself")
check(ev('type(NS.db.sellBook)') == "table" and ev('#NS.db.sellBook') > 0, "…and the ledger itself kept (the switch has its own key)")
ex('SlashCmdList.WATCHX("sell off")')

# 13) the settings page: its switch and button; the window drags and lines up
ex('NS.OpenWindow("sell"); tick(0.2, 0.1)')
page = ev('(function() local t = {} for _, f in ipairs(FRAMES) do if (f.__parent == WatchXSellOptions or (f.__parent and f.__parent.__parent == WatchXSellOptions)) and f.__kind == "FontString" then t[#t + 1] = tostring(f:GetText()) end end return table.concat(t, " | ") end)()')
check("Open the ledger when you start" in str(page) and "/wx sell log" in str(page), "Settings > Portal seller: 'Open the ledger when you start', /wx sell log")
ex('SNAPPED = 0; local s = NS.Snap; NS.Snap = function(f) if f == WatchXSellBook then SNAPPED = SNAPPED + 1 end return s(f) end')
ex('WatchXSellBook:Show(); WatchXSellBook:GetScript("OnDragStart")(WatchXSellBook); WatchXSellBook:GetScript("OnDragStop")(WatchXSellBook)')
check(ev('SNAPPED') == 1 and ev('NS.db.sellBookPoint ~= nil'), "the ledger: dragged, lined up, saved")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
print("portal ledger:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
