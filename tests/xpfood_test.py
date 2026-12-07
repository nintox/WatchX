# XP food whose buff isn't called "Well Fed": learned while you eat it; the "+N% XP" beside the icons.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function A(name, id, left, stacks, dur) return { name = name, spellId = id, expirationTime = left and (T + left) or 0, duration = dur or left or 0, applications = stacks or 0 } end
function look(sec) for i = 1, math.floor(sec) do tick(1, 0.25); NS.LevelStatus() end end
AURAS = { A("Arcane Intellect", 1459, 1500, 0, 1800) }; look(3)
''')
check(not ev('NS.levelBonus') or ev('NS.levelBonus.food') == 0, "no food buff: +0")
# eat through the strip's food icon: Food (20 s), then "Hearty Feast" for 15 min
ex('NS.foodUsedAt = GetTime(); AURAS = { A("Arcane Intellect", 1459, 1495, 0, 1800), A("Food", 433, 20, 0, 20) }; look(3)')
ex('AURAS = { A("Arcane Intellect", 1459, 1480, 0, 1800), A("Food", 433, 8, 0, 20), A("Hearty Feast", 777001, 900, 0, 900) }; look(3)')
check(ev('NS.db.xpBuffs and NS.db.xpBuffs[777001]') == "Hearty Feast", "the new 15-min buff is learned as the XP food's")
check(not (ev('NS.db.xpBuffs') and ev('NS.db.xpBuffs[1459]')), "a buff you already had isn't")
ex('AURAS = { A("Arcane Intellect", 1459, 1470, 0, 1800), A("Hearty Feast", 777001, 880, 0, 900), A("Well-Rested", 429959, 7000, 2, 7200) }; look(3)')
b = ev('NS.levelBonus')
check(b and b.food == 5 and b.bag == 2, "food + bag 2/3: +7%")
top, bottom = str(ev('NS.levelFrame and NS.levelFrame.bonus:GetText()')), str(ev('NS.levelFrame and NS.levelFrame.bonus2:GetText()'))
check("+7%" in top and "R " in bottom, "in the box beside the icons: " + top + " / " + bottom)
check(ev('NS.levelFrame.bonusBox:IsShown()'), "the box shows")
# Arcane Intellect cast while you eat (no Well Fed seen): not learned as the XP food's buff; one learned so by an
# older WatchX is thrown away – the icon doesn't show its 48 minutes
ex('NS.db.xpBuffs = { [1461] = "Arcane Intellect" }; AURAS = { A("Arcane Intellect", 1461, 2880, 0, 3600) }; look(3)')
check(not ev('NS.db.xpBuffs[1461]') and ev('NS.levelBonus.food') == 0, "Arcane Intellect learned by mistake: forgotten, not Well Fed")
ex('NS.db.xpBuffs = {}; AURAS = {}; look(2); NS.foodUsedAt = GetTime(); AURAS = { A("Food", 433, 20, 0, 20) }; look(2)')
ex('AURAS = { A("Food", 433, 10, 0, 20), A("Arcane Intellect", 1461, 1800, 0, 1800) }; look(3)')
check(not ev('NS.db.xpBuffs[1461]'), "Arcane Intellect cast while eating: not learned")
# Might of Stormwind (an hour): ticking under 21 minutes left while you eat isn't a new buff – not learned; one learned
# so before is forgotten, and Well Fed isn't shown with its time
ex('NS.db.xpBuffs = {}; AURAS = { A("Might of Stormwind", 460939, 1265, 0, 3600) }; look(2); NS.foodUsedAt = GetTime()')
ex('AURAS = { A("Might of Stormwind", 460939, 1262, 0, 3600), A("Food", 433, 20, 0, 20) }; look(2)')
ex('AURAS = { A("Might of Stormwind", 460939, 1250, 0, 3600), A("Food", 433, 8, 0, 20) }; look(3)')
check(not ev('NS.db.xpBuffs[460939]'), "an hour's buff ticking under 21 minutes while you eat: not learned as the food's")
ex('NS.db.xpBuffs = { [460939] = "Might of Stormwind" }; AURAS = { A("Might of Stormwind", 460939, 1200, 0, 3600) }; look(3)')
check(not ev('NS.db.xpBuffs[460939]') and ev('NS.levelBonus.food') == 0, "Might of Stormwind learned by mistake: forgotten, not Well Fed")
# an hour's buff whose text says more XP from kills: not the food's Well Fed either
ex('oDesc = C_Spell.GetSpellDescription; C_Spell.GetSpellDescription = function(id) if id == 460940 then return "Experience gained from kills increased by 10%." end return oDesc and oDesc(id) end')
ex('AURAS = { A("City Blessing", 460940, 3000, 0, 3600) }; look(3)')
check(ev('NS.levelBonus.food') == 0, "an hour's XP-from-kills buff: not Well Fed")
ex('AURAS = { A("Savory Stew", 460941, 880, 0, 900) }; C_Spell.GetSpellDescription = function(id) if id == 460941 then return "Experience gained from kills increased by 5%." end end; look(3)')
check(ev('NS.levelBonus.food') == 5, "…a 15-min one that says it: still Well Fed")
ex('C_Spell.GetSpellDescription = oDesc')
# a stat food's Well Fed (Clamlette Surprise: "Stamina and Spirit increased by 12"): not your XP food's – no
# "+5% XP from kills" as you eat it, not learned (eaten through the food icon or not); one learned so: forgotten
ex(r'''
DONES = {}; local oDone = NS.Done; NS.Done = function(m, ...) DONES[#DONES + 1] = m return oDone(m, ...) end
function saidXP() for _, m in ipairs(DONES) do if tostring(m):find("XP from kills", 1, true) then return true end end return false end
C_Spell.GetSpellDescription = function(id) if id == 24870 then return "Stamina and Spirit increased by 12." end return oDesc and oDesc(id) end
NS.db.xpBuffs = {}; AURAS = {}; look(2)
NS.foodUsedAt = GetTime(); AURAS = { A("Food", 433, 20, 0, 20) }; look(2)
AURAS = { A("Food", 433, 8, 0, 20), A("Well Fed", 24870, 900, 0, 900) }; look(3)
AURAS = { A("Well Fed", 24870, 890, 0, 900) }; look(3)
''')
check(not ev('saidXP()'), "a stat food's Well Fed while you eat: no \"+5% XP from kills\"")
check(ev('NS.levelBonus.food') == 0 and not ev('NS.db.xpBuffs[24870]'), "…not your XP food's Well Fed, not learned as it")
ex('NS.db.xpBuffs = { [24870] = "Well Fed" }; AURAS = { A("Well Fed", 24870, 880, 0, 900) }; look(3)')
check(not ev('NS.db.xpBuffs[24870]') and ev('NS.levelBonus.food') == 0, "…one learned so before: forgotten")
ex('C_Spell.GetSpellDescription = oDesc; AURAS = { A("Well Fed", 24871, 880, 0, 900) }; look(3)')
check(ev('NS.levelBonus.food') == 0, "a \"Well Fed\" whose words can't be read (not the XP food's own buff): not taken for it")
ex('AURAS = { A("Well Fed", 1243969, 880, 0, 900) }; look(3)')
check(ev('NS.levelBonus.food') == 5, "the XP food's own Well Fed: +5%")
ex('AURAS = {}; look(2)')
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("xp food:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
