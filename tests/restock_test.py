# Restock at vendors: your class's reagents and your own, bought at a vendor up to the amount you keep (once a visit,
# within your gold and Spend at most); of a group only the best you can use; grey till your level. Rogues: the
# poisons' best ranks read from the Poisons window, their reagents bought with the rest, then Make your poisons by the
# vendor's window and Make in the Poisons – one kind a click.
import sys
from harness import load, errors, ui_source

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
CLS, LVL = "MAGE", 45
UnitClass = function() return CLS:sub(1, 1) .. CLS:sub(2):lower(), CLS end
UnitLevel = function() return LVL end
HAVE = {}
NAMES = { [17031] = "Rune of Teleportation", [17032] = "Rune of Portals", [17020] = "Arcane Powder", [2512] = "Rough Arrow",
    [5140] = "Flash Powder", [2928] = "Dust of Decay", [3371] = "Empty Vial", [3372] = "Leaded Vial", [2930] = "Essence of Pain",
    [6947] = "Instant Poison", [6949] = "Instant Poison II", [3775] = "Crippling Poison" }
MINLVL = { [6947] = 20, [6949] = 28, [3775] = 20 }
C_Item.GetItemCount = function(id) return HAVE[id] or 0 end
C_Item.GetItemNameByID = function(id) return NAMES[id] end
C_Item.GetItemInfo = function(id) return NAMES[id], nil, 1, 1, MINLVL[id] or 1, "Consumable" end
C_Spell.GetSpellName = function(id) if id == 2842 then return "Poisons" end return "Spell" .. id end
MONEY = 500000
GetMoney = function() return MONEY end
-- the vendor: { id, price (a purchase), how many a purchase, most a purchase }
MERCH = {}
GetMerchantNumItems = function() return #MERCH end
GetMerchantItemID = function(i) return MERCH[i] and MERCH[i][1] end
GetMerchantItemInfo = function(i) local m = MERCH[i] if m then return NAMES[m[1]], 1, m[2], m[3] or 1, -1 end end
GetMerchantItemMaxStack = function(i) return MERCH[i] and (MERCH[i][4] or 20) end
BUYS = {}
BuyMerchantItem = function(i, q)
    local m = MERCH[i]
    BUYS[#BUYS + 1] = { m[1], q }
    HAVE[m[1]] = (HAVE[m[1]] or 0) + q
    MONEY = MONEY - q * m[2] / (m[3] or 1)
end
function bought(id) local n = 0 for _, b in ipairs(BUYS) do if b[1] == id then n = n + b[2] end end return n end
PRINTED = {}
local p = NS.Print
NS.Print = function(m) PRINTED[#PRINTED + 1] = m; p(m) end
function said(w) for _, m in ipairs(PRINTED) do if tostring(m):find(w, 1, true) then return true end end return false end
MerchantFrame = CreateFrame("Frame", "MerchantFrame", UIParent)
MerchantFrame.GetLeft = function() return 100 end; MerchantFrame.GetBottom = function() return 300 end; MerchantFrame.GetWidth = function() return 340 end
function vendor() BUYS = {}; PRINTED = {}; MerchantFrame:Show(); fire("MERCHANT_SHOW"); tick(3, 0.1) end
function leave() MerchantFrame:Hide(); fire("MERCHANT_CLOSED") end
''')

# a mage at 45: the runes; Arcane Powder from 56
ex('R = NS.Restock; ROWS = R.Rows(); function row(id) for _, r in ipairs(ROWS) do if r.id == id then return r end end end')
check(ev('row(17031).buy') and ev('row(17031).want') == 10 and ev('row(17032).buy'), "a mage: Rune of Teleportation and Rune of Portals, 10 each")
check(not ev('row(17020).buy') and ev('row(17020).why') == "level 56+", "…Arcane Powder: level 56+")
# off until you switch it on
ex('MERCH = { { 17031, 1000 }, { 17032, 2000 }, { 17020, 1500 } }; HAVE[17031] = 3; vendor()')
check(ev('#BUYS') == 0, "off: nothing bought")
ex('leave(); NS.db.restockOn = true; vendor()')
check(ev('#BUYS') == 0 and ev('NS.Restock.AskShown()') and ev('NS.Restock.AskTotal()') == "27000c",
      "on: first what it'll buy, each price and the total (Ask first) – nothing bought yet (%s)" % ev('NS.Restock.AskTotal()'))
ex('NS.Restock.BuyAsked(); tick(3, 0.1)')
check(not ev('NS.Restock.AskShown()'), "…Buy: the box away")
check(ev('bought(17031)') == 7 and ev('bought(17032)') == 10 and ev('bought(17020)') == 0,
      "on: up to what you keep – 7 Rune of Teleportation (3 in your bags), 10 Rune of Portals; not Arcane Powder")
check(ev('said("Restocked 10 Rune of Portals, 7 Rune of Teleportation")'), "…says what it bought (%s)" % ev('PRINTED[#PRINTED]'))
ex('leave(); HAVE[17031] = 5; vendor()')
check(ev('NS.Restock.AskShown()'), "the next visit: the list again")
ex('NS.Restock.NotNow(); tick(2, 0.1)')
check(ev('#BUYS') == 0 and not ev('NS.Restock.AskShown()'), "…Not now: nothing bought")
ex('NS.Restock.Command("now"); tick(1, 0.1)')
check(ev('NS.Restock.AskShown()'), "…/wx restock now: the list again")
ex('leave()')
check(not ev('NS.Restock.AskShown()'), "…the vendor left: the box away")
ex('NS.db.restockAsk = false; HAVE[17031] = 10; vendor()')
ex('n = #BUYS; HAVE[17031] = 0; fire("MERCHANT_UPDATE"); tick(2, 0.1)')
check(ev('#BUYS') == ev('n'), "once a visit (/wx restock now: again)")
ex('NS.Restock.Command("now"); tick(2, 0.1)')
check(ev('bought(17031)') == 10, "…/wx restock now: again (%s)" % ev('bought(17031)'))
ex('CHATLINES = {}; local was = NS.db.restockOn; NS.db.restockOn = false; NS.Restock.Command("now"); NS.db.restockOn = was')
check("is off" in str(ev('CHATLINES[1]')), "/wx restock now while it's off: says so " + str(ev('CHATLINES[1]')))
ex('leave()')
# within Spend at most and your gold
ex('HAVE = {}; MERCH = { { 17031, 10000 } }; NS.db.restockMax = 5; vendor()')
check(ev('bought(17031)') == 5 and ev('said("Spend at most")'), "Spend at most 5g, a rune 1g: 5 bought – and it says why not all")
ex('leave(); NS.db.restockMax = nil; HAVE = {}; MONEY = 25000; vendor()')
check(ev('bought(17031)') == 2, "…your gold: what you can pay for (2)")
ex('leave(); MONEY = 500000')
# a group: only the best you can use (a priest: candles)
ex('CLS, LVL = "PRIEST", 60; ROWS = R.Rows()')
check(ev('row(17029).buy') and not ev('row(17028).buy') and ev('row(17028).why') == "Sacred Candle instead",
      "a priest at 60: Sacred Candle – Holy Candle not as well")
ex('CLS, LVL = "MAGE", 45')
# your own: an item dropped on the page – sold five at a time: a whole five
ex('GetCursorInfo = function() return "item", 2512 end; ClearCursor = function() end; R.AddCursor(); ROWS = R.Rows()')
check(ev('row(2512) ~= nil and row(2512).own') and ev('row(2512).want') == 20, "your own: dropped on the page, 20 kept")
ex('HAVE = { [17031] = 10, [17032] = 10, [2512] = 2 }; MERCH = { { 2512, 50, 5, 200 } }; vendor()')
check(ev('bought(2512)') == 15, "…sold five a purchase: 18 short – three purchases, 15 – never over your max of 20 (%s)" % ev('bought(2512)'))
ex('leave(); HAVE[2512] = 2; MERCH = { { 2512, 50, 200, 200 } }; vendor()')
check(ev('bought(2512)') == 0 and ev('said("only sells that many at a time")'), "…sold 200 a purchase, your max 20: none – and it says why")
ex('leave(); R.RemoveOwn(2512); ROWS = R.Rows()')
check(ev('row(2512)') is None, "…x: not kept any more")
ex('R.SetWant(17032, 0); HAVE = {}; MERCH = { { 17032, 1000 } }; vendor()')
check(ev('bought(17032)') == 0, "an amount of 0: none bought")
ex('leave(); R.SetWant(17032, 10)')

# a rogue: the poisons
ex(r'''
CLS, LVL = "ROGUE", 30
HAVE, BUYS = {}, {}
ProfessionsFrame = CreateFrame("Frame", "ProfessionsFrame", UIParent); ProfessionsFrame:Hide()
RECIPES = {
    [101] = { info = { name = "Instant Poison", learned = true, icon = 132273 }, out = 6947, need = { { 2928, 1 }, { 3371, 1 } } },
    [102] = { info = { name = "Instant Poison II", learned = true, icon = 132274 }, out = 6949, need = { { 2928, 3 }, { 3372, 1 } } },
    [103] = { info = { name = "Instant Poison III", learned = false, icon = 132275 }, out = 6950, need = { { 2928, 4 }, { 3372, 1 } } },
    [201] = { info = { name = "Crippling Poison", learned = true, icon = 132274 }, out = 3775, need = { { 2930, 1 }, { 3371, 1 } } },
}
CRAFTED = {}
C_TradeSkillUI = {
    GetBaseProfessionInfo = function() return { professionID = 40, professionName = "Poisons" } end,
    IsTradeSkillLinked = function() return false end,
    GetAllRecipeIDs = function() local t = {} for id in pairs(RECIPES) do t[#t + 1] = id end table.sort(t) return t end,
    GetRecipeInfo = function(id) return RECIPES[id] and RECIPES[id].info end,
    GetRecipeSchematic = function(id)
        local r = RECIPES[id]
        local slots = {}
        for _, g in ipairs(r.need) do slots[#slots + 1] = { reagents = { { itemID = g[1] } }, quantityRequired = g[2], required = true } end
        return { outputItemID = r.out, quantityMin = 1, reagentSlotSchematics = slots }
    end,
    CraftRecipe = function(id, n) CRAFTED[#CRAFTED + 1] = { id, n } end,
}
function poisons() ProfessionsFrame:Show(); fire("TRADE_SKILL_SHOW") end
''')
ex('poisons()')
check(ev('R.Recipes()["Instant Poison"].rid') == 102 and ev('R.Recipes()["Crippling Poison"].rid') == 201,
      "your Poisons opened: each kind's best rank you've learnt (Instant Poison II – not III, not learnt)")
check(ev('WatchXOpenPoisons == nil or not WatchXOpenPoisons:IsShown()'), "…nothing bought yet: no Make button with nothing to make")
ex('ProfessionsFrame:Hide(); fire("TRADE_SKILL_CLOSE")')
ex('MERCH = { { 2928, 50 }, { 3372, 80 }, { 3371, 20 }, { 2930, 40 }, { 5140, 25 } }; vendor()')
check(ev('bought(2928)') == 60 and ev('bought(3372)') == 20 and ev('bought(2930)') == 10 and ev('bought(3371)') == 10 and ev('bought(5140)') == 20,
      "at a poison vendor: the reagents for 20 Instant Poison II and 10 Crippling Poison, and 20 Flash Powder (%s)"
      % [ev('bought(%d)' % i) for i in (2928, 3372, 2930, 3371, 5140)])
check(ev('WatchXOpenPoisons ~= nil and WatchXOpenPoisons:IsShown()') and ev('WatchXOpenPoisons:GetAttribute("macrotext")') == "/cast Poisons",
      "…then Make your poisons under the vendor's window: it opens your Poisons")
ex('poisons()')
txt = ev('NS.Restock.MakeText() or ""')
check(txt == "Make 20 Instant Poison", "in your Poisons: Make 20 Instant Poison (%s)" % txt)
ex('NS.Restock.MakeNext()')
check(ev('CRAFTED[1] and CRAFTED[1][1]') == 102 and ev('CRAFTED[1][2]') == 20, "…a click: 20 made with your best rank")
ex('HAVE[6949] = 20; HAVE[2928] = 0; HAVE[3372] = 0; tick(1.2); fire("UNIT_SPELLCAST_STOP", "player"); fire("BAG_UPDATE_DELAYED")')
txt = ev('NS.Restock.MakeText()')
check(txt == "Make 10 Crippling Poison", "…the next kind: Make 10 Crippling Poison (%s)" % txt)
ex('NS.Restock.MakeNext(); HAVE[3775] = 10; tick(1.2); fire("UNIT_SPELLCAST_STOP", "player"); fire("BAG_UPDATE_DELAYED")')
check(not ev('NS.Restock.MakeShown()'), "…all made: the button gone")
ex('leave(); ProfessionsFrame:Hide(); fire("TRADE_SKILL_CLOSE")')
check(not ev('WatchXOpenPoisons:IsShown()'), "vendor left: Make your poisons gone")
ex('NS.db.restockPoisons = false; HAVE[6949] = 0; HAVE = {}; MERCH = { { 2928, 50 }, { 5140, 25 } }; vendor()')
check(ev('bought(2928)') == 0 and ev('bought(5140)') == 20, "\"Your poisons too\" off: no poison reagents – Flash Powder still")
ex('leave(); NS.db.restockPoisons = nil')
# a vendor selling poisons ready-made: of each kind the best for your level – then none of that kind's reagents
ex('HAVE = {}; MERCH = { { 6947, 30 }, { 6949, 60 }, { 2928, 50 }, { 3372, 80 }, { 3371, 20 }, { 2930, 40 }, { 5140, 25 } }; vendor()')
check(ev('bought(6949)') == 20 and ev('bought(6947)') == 0 and ev('bought(2928)') == 0 and ev('bought(3372)') == 0,
      "Instant Poison sold ready-made: 20 Instant Poison II (the best at level 30, not I) – no Dust of Decay, no Leaded Vial (%s)"
      % [ev('bought(%d)' % i) for i in (6949, 6947, 2928, 3372)])
check(ev('bought(2930)') == 10 and ev('bought(3371)') == 10, "…Crippling Poison not sold there: its reagents, to make it")
ex('leave(); HAVE = {}; LVL = 25; MERCH = { { 6947, 30 }, { 6949, 60 } }; vendor()')
check(ev('bought(6947)') == 20 and ev('bought(6949)') == 0, "…at level 25: Instant Poison (II is level 28)")
ex('leave(); LVL = 30; HAVE = {}')
# your Poisons in a window by another name, under another profession number: its recipes tell it's the Poisons
ex(r'''
NS.db.poisonRecipes = nil
C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = 999, professionName = "Rogue Skills" } end
fire("TRADE_SKILL_SHOW")
''')
check(ev('R.Recipes()["Instant Poison"] and R.Recipes()["Instant Poison"].rid') == 102,
      "your Poisons under another name and number, no Professions window: read by its recipes")
ex(r'''
fire("TRADE_SKILL_CLOSE")
SAVED = RECIPES; RECIPES = { [301] = { info = { name = "Linen Bandage", learned = true }, out = 1251, need = { { 2589, 1 } } } }
fire("TRADE_SKILL_SHOW")
''')
check(ev('R.PoisonsOpen()') is False and ev('R.Recipes()["Instant Poison"].rid') == 102, "…First Aid open: not the Poisons, what's read kept")
ex('fire("TRADE_SKILL_CLOSE"); RECIPES = SAVED; C_TradeSkillUI.GetBaseProfessionInfo = function() return { professionID = 40, professionName = "Poisons" } end')

# the page
def shown_text(t): return ev('(function(t) for _, f in ipairs(FRAMES) do if f.__kind == "FontString" and f.__text == t then return true end end return false end)("%s")' % t)
ex('NS.db.restockAsk = nil; NS.OpenWindow("restock")')
check(ev('WatchXRestockOptions ~= nil and WatchXRestockOptions:IsShown()'), "Settings > Restock")
check(ev('WatchXRestockOptions.on:GetChecked()') is True and ev('WatchXRestockOptions.maxVal:GetText()') == "20g", "…on, Spend at most 20g")
check(ev('WatchXRestockOptions.ask:GetChecked()') is True, "…Ask first: on")
ex('WatchXRestockOptions.maxPlus:GetScript("OnClick")(WatchXRestockOptions.maxPlus)')
check(ev('NS.db.restockMax') == 25, "…+: 25g")
ex('CLS, LVL = "ROGUE", 30; NS.Restock.Paint()')
check(shown_text("Instant Poison II") and shown_text("level 28, 3 Dust of Decay, 1 Leaded Vial"),
      "a rogue's page: the rank it's made with (Instant Poison II), its level and reagents")
ex('CLS, LVL = "MAGE", 45; HAVE = { [17031] = 1, [17020] = 3 }; NS.Restock.Paint()')
check(shown_text("|cff999999you have 3|r") and shown_text("|cff99999920|r"), "the page: Arcane Powder at 45 – not bought yet, all grey")
check(shown_text("|cffff9933you have 1|r"), "…Rune of Teleportation short: orange")
ex('CLS = "MAGE"; NS.Restock.Paint()')
ex('local o = GetCoinTextureString; GetCoinTextureString = nil; MONEYTXT = NS.Money(18000); GetCoinTextureString = o')
m = str(ev('MONEYTXT'))
check("UI-GoldIcon" in m and "UI-SilverIcon" in m and "|cffffd1001|r" in m, "prices with the coin icons, each in its colour – also when the game's own way to draw them is missing (%s)" % m)
ex('C_CurrencyInfo = { GetCoinTextureString = function(c) return "coins:" .. c end }')
check(ev('NS.Money(18000)') == "coins:18000", "…the game's own (C_CurrencyInfo) when it has it")
ex('C_CurrencyInfo = nil')
ui = ui_source()
check('module("Restock"' in ui and 'Tick("Restock"' in ui and '{ "Restock at vendors"' in ui
      and '{ "restock", "Restock",' in ui and "Restock at vendors" in open("../README.md", encoding="utf-8").read(),
      "Settings, the setup guide, What's new, README")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("restock:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
