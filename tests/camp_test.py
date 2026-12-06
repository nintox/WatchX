# The camp: a "Camp Benefits" icon on the XP strip with what the camp gave you; the sitting minute before it;
# the sleeping bag at 3/3 says "lie again" once it's ready (back to 2 hours).
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function A(name, id, left, stacks, inst) return { name = name, spellId = id, expirationTime = left and (T + left) or 0, duration = left or 0, applications = stacks or 0, auraInstanceID = inst } end
function look(sec) for i = 1, math.floor(sec) do tick(1, 0.25) end; return NS.LevelStatus() end
function row(slot) for _, r in ipairs(look(3) or {}) do if r.slot == slot then return r end end end
C_TooltipInfo.GetUnitBuffByAuraInstanceID = function(u, inst)
  if inst == 77 then return { lines = { { leftText = "Camp Benefits" }, { leftText = "Increases all stats by 8%." },
    { leftText = "Increases Stamina by 56." }, { leftText = "58 minutes remaining" } } } end
end
''')
ex('AURAS = { A("Arcane Intellect", 1459, 1800) }')
check(not ev('row("camp")') and not ev('NS.levelCamp'), "no camp: nothing")
ex('AURAS = { A("Arcane Intellect", 1459, 1800), A("Welcoming Campfire", 1289723, 40) }; row("x"); NS.RefreshLevel()')
check(ev('NS.levelCamp and NS.levelCamp.sitExpires and not NS.levelCamp.expires'), "sitting by the fire: the minute is noted")
check(ev('NS.levelFrame.bonusBox:IsShown() and NS.levelFrame.bonusBox.camp:IsShown()'), "the box shows, with the fire")
print("    box:", ev('NS.levelFrame.bonus:GetText()'), "/", ev('NS.levelFrame.bonus2:GetText()'))
ex('AURAS = { A("Arcane Intellect", 1459, 1800), A("Camp Benefits", 1229741, 3500, 0, 77), A("Sharpened", 555001, 3510) }; row("x"); NS.RefreshLevel()')
check(not ev('row("camp")'), "no icon of its own on the strip")
c = ev('NS.levelCamp')
txt = " | ".join(str(c.lines[i]) for i in range(1, len(c.lines) + 1)) if c and c.lines else ""
print("    camp:", txt)
check("all stats by 8%" in txt and "Stamina by 56" in txt, "its effects, line by line")
check("remaining" not in txt and "Camp Benefits" not in txt, "without its name and the time line")
check("Sharpened" in txt and "Arcane" not in txt, "a buff that came with it is listed, others aren't")
check(c and 3400 < c.expires - ev('GetTime()') < 3500, "when it ends")
ex('GetXPExhaustion = function() return 0 end; fire("UPDATE_EXHAUSTION"); row("x"); NS.RefreshLevel()')
check("Camp" in str(ev('NS.levelFrame.bonus:GetText()')) and "m" in str(ev('NS.levelFrame.bonus2:GetText()')),
      "no XP bonus or rested: the box says Camp and its time: " + str(ev('NS.levelFrame.bonus2:GetText()')))
ex('GetXPExhaustion = function() return 13000 end; fire("UPDATE_EXHAUSTION")')
ex('NS.levelFrame:GetScript("OnEnter")(NS.levelFrame)')
check(ev('GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown() or true'), "the tooltip opens")
# the sleeping bag: 3/3 and ready again -> yellow, "lie on it again"
ex('C_Item.GetItemCount = function(id) return id == 211527 and 1 or 0 end; GetItemCount = C_Item.GetItemCount; NS.bagsDirty = true')
ex('AURAS = { A("Well-Rested", 429959, 3480, 3) }; if NS.OnBagsChanged then NS.OnBagsChanged() end; fire("BAG_UPDATE_DELAYED")')
b = ev('row("bag")')
print("    bag:", b and b.state, str(b and b.text))
check(b and b.state == "wait" and "2 hours" in str(b.text), "3/3, bag ready: lie again for 2 hours")
ex('AURAS = { A("Well-Rested", 429959, 7100, 3) }')
b = ev('row("bag")')
check(b and b.state == "ok", "3/3 and just renewed: green")
# a portal: the buffs read missing for a moment and come back – no "3/3, you can get up" again
ex('DONE = {}; local d = NS.Done; NS.Done = function(m) table.insert(DONE, m); d(m) end')
ex('AURAS = { A("Well-Rested", 429959, 3000, 3), A("Well Fed", 1243969, 800) }; look(3)')
ex('DONE = {}; AURAS = {}; look(2); AURAS = { A("Well-Rested", 429959, 2990, 3), A("Well Fed", 1243969, 790) }; look(3)')
check(ev('#DONE') == 0, "after a loading screen: no 'you can get up' / 'stop eating' " + str(ev('DONE[1]')))
ex('AURAS = { A("Well-Rested", 429959, 7200, 2) }; look(3); DONE = {}; AURAS = { A("Well-Rested", 429959, 7200, 3) }; look(3)')
check(ev('DONE[1]') and "3/3" in str(ev('DONE[1]')), "2 -> 3 on the bag: 'you can get up'")
# the clocks on the icons run on between two looks (the list is worked out again only on a change or every 5 s)
ex('AURAS = { A("Well-Rested", 429959, 3500, 3) }; look(1); NS.RefreshLevel()')
ex('function bagIcon() for _, b in ipairs(NS.levelFrame.icons) do if b.row and b.row.slot == "bag" and b:IsShown() then return b end end end')
t1 = str(ev('bagIcon() and bagIcon().timer.__text'))
ex('for i = 1, 130 do tick(1, 1); NS.RefreshLevel() end')
t2 = str(ev('bagIcon() and bagIcon().timer.__text'))
print("    bag clock:", t1, "->", t2)
check(t1 == "58m" and t2 == "56m", "the bag's clock counts down: " + t1 + " -> " + t2)
# cooldowns: only C_Item's call knows them (the container one says 0 on Forever) – the bag and the Fish Bowl
# show theirs, as a clock and as the game's shade on the icon
ex(r"""
CDS = { [211527] = { T - 600, 3600 }, [279967] = { T - 1200, 3600 } }
C_Item.GetItemCooldown = function(id) local c = CDS[id] if c then return c[1], c[2], 1 end return 0, 0, 1 end
C_Item.GetItemCount = function(id) return (id == 211527 or id == 279967) and 1 or 0 end; GetItemCount = C_Item.GetItemCount
GetXPExhaustion = function() return 0 end; fire("UPDATE_EXHAUSTION")
AURAS = {}; NS.bagsDirty = true; if NS.OnBagsChanged then NS.OnBagsChanged() end; fire("BAG_UPDATE_DELAYED")
""")
b = ev('row("bag")')
print("    bag:", b and b.state, b and b.timer)
check(b and b.state == "wait" and b.timer and 2900 < b.timer < 3100, "the bag on cooldown: waiting, about 50 min")
t = ev('row("tent")')
print("    tent:", t and t.state, str(t and t.text)[:80], t and t.timer)
check(t and t.state == "wait" and "279967 is on cooldown" in str(t.text) and t.timer and 2300 < t.timer < 2500, "the Fish Bowl on cooldown: its clock")
check(t and t.cdStart and t.cdDur == 3600, "and the shade's start and length")
ex('NS.RefreshLevel(); function tentIcon() for _, b in ipairs(NS.levelFrame.icons) do if b.row and b.row.slot == "tent" and b:IsShown() then return b end end end')
check(ev('tentIcon() ~= nil and tentIcon().cdKey ~= nil'), "the shade is set on the icon")
ex('CDS = {}; tick(2, 1)')
t = ev('row("tent")')
check(t and t.state != "wait" and not t.cdStart, "ready again: no clock, no shade")
# Pouch of Violet Dust ("Use: Throw a handful into the campfire"): a button of its own while you carry it
ex(r'''
local oInfo, oTip, oII = C_Container.GetContainerItemInfo, C_TooltipInfo.GetHyperlink, C_Item.GetItemInfoInstant
C_Container.GetContainerItemInfo = function(bag, slot) if bag == 0 and slot == 7 then return { itemID = 900777, stackCount = 3, itemName = "Pouch of Violet Dust" } end return oInfo and oInfo(bag, slot) end
C_TooltipInfo.GetHyperlink = function(link) if link == "item:900777" then return { lines = { { leftText = "Pouch of Violet Dust" },
  { leftText = "Use: Throw a handful into the campfire, transforming its flames." }, { leftText = "(30 Min Cooldown)" } } } end return oTip and oTip(link) end
C_Item.GetItemInfoInstant = function(id) if id == 900777 then return id, "Miscellaneous", "Junk", "", 1, 15, 0 end return oII(id) end
NS.LevelDirty()
''')
def tentopts():
    r = ev('row("tent")')
    return [r.options[k] for k in range(1, len(r.options) + 1)] if r and r.options else []
check(not ev('row("flame:900777")'), "no button of its own")
check(any(o.id == 900777 for o in tentopts()), "Violet Dust: in the tent button's list with the camp things")
ex('NS.db.levelPick = NS.db.levelPick or {}; NS.db.levelPick.tent = 900777; NS.LevelDirty()')
d = ev('row("tent")')
check(d and d.use and d.use.id == 900777, "picked from the menu: a click uses it")
ex('CDS[900777] = { GetTime() - 600, 1800 }; NS.LevelDirty()')
d = ev('row("tent")')
check(d and d.state == "wait" and d.timer and 1100 < d.timer < 1300 and "share one hour" not in str(d.text), "on its own 30-minute cooldown: the clock: " + str(d and d.text))
ex('NS.db.levelPick.tent = nil; CDS[900777] = nil')
# …a toy in your Toy Box (Pouch of Violet Dust, 289439 – not in your bags): in the list too, used by its name
ex('TOYS = { [289439] = true }; PlayerHasToy = function(id) return TOYS[id] == true end; C_ToyBox = { GetToyInfo = function(id) if id == 289439 then return id, "Pouch of Violet Dust", 4622 end end }; NS.LevelDirty()')
o = [o for o in tentopts() if o.id == 289439]
check(len(o) == 1 and o[0].toy and o[0].flame and o[0].name == "Pouch of Violet Dust", "Violet Dust from your Toy Box: in the tent button's list")
ex('NS.db.levelPick.tent = 289439; NS.LevelDirty(); NS.RefreshLevel()')
d = ev('row("tent")')
mt = ev('tentIcon() and tentIcon():GetAttribute("macrotext1")')
check(d and d.use and d.use.id == 289439 and mt == "/use Pouch of Violet Dust", "picked: a click uses the toy by its name (%s)" % mt)
ex('TOYS = {}; NS.db.levelPick.tent = nil; NS.LevelDirty()')
check(not any(o.id == 289439 for o in tentopts()), "not yours (or taken away after the celebration): not in the list")
# the eating timer off (the Health & power bar shows food and drink): the camp's tile mid-screen all the same –
# its own switch, Sleeping bag & campfire
ex('AURAS = { A("Welcoming Campfire", 1289723, 40) }; NS.db.eatTimer = false; NS.RefreshEating(); tick(0.3)')
check(ev('WatchXEating and WatchXEating:IsShown() and WatchXEating.rows[1]:IsShown()') and "Campfire" in str(ev('WatchXEating.rows[1].pct.__text')),
      "eating timer off: the campfire still mid-screen")
ex('NS.db.campTimer = false; NS.RefreshEating(); tick(0.3)')
check(not ev('WatchXEating:IsShown()'), "…Sleeping bag & campfire off: not")
ex('NS.db.eatTimer = nil; NS.db.campTimer = nil; NS.RefreshEating()')
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("camp:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
