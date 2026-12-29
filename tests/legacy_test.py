# The Legacy guide (Legacy.lua): the 65 challenges found among the game's achievements by name, done ones and the
# dungeons left from the game, what this character has reached counted too, the easiest next ones first.
import sys
from harness import load, errors
STUBS = r'''
ACH = { { 1, "Novice Druid", true }, { 2, "Novice Druid", false }, { 3, "Novice Spelunker", false }, { 4, "Rank 3", false },
    { 5, "Explore Azeroth", true }, { 6, "Something Else", true } }
CRIT = { [3] = { { "Wailing Caverns", true }, { "The Deadmines", true }, { "Shadowfang Keep", false } } }
function GetCategoryList() return { 100 } end
function GetCategoryNumAchievements() return #ACH end
function GetAchievementInfo(a, i)
    if i then a = ACH[i][1] end
    for _, x in ipairs(ACH) do if x[1] == a then return x[1], x[2], 10, x[3] end end
end
function GetAchievementNumCriteria(id) return CRIT[id] and #CRIT[id] or 0 end
function GetAchievementCriteriaInfo(id, i) local c = CRIT[id][i] return c[1], 0, c[2] end
function GetProfessions() return 1, 2 end
function GetProfessionInfo(i) if i == 1 then return "Tailoring", 1, 140, 150, 0, 0, 197 end return "Mining", 1, 80, 150, 0, 0, 186 end
'''
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

lua, ex, ev = load(STUBS)
ex('function C(n) for _, c in ipairs(NS.Legacy.ALL) do if c.name == n then return c end end end')
check(ev('#NS.Legacy.ALL') == 65, "65 challenges (%s)" % ev('#NS.Legacy.ALL'))
ex('SlashCmdList.WATCHX("legacy"); tick(0.3, 0.1)')
check(ev('NS.SettingsShown()') == "legacy" and ev('WatchXLegacyOptions:IsShown()'), "/wx legacy: its page")
check(ev('C("Novice Druid").done'), "there twice, one of them done: done")
check(ev('C("Explorer").done'), "Explorer, by Explore Azeroth's name")
check(ev('C("Novice Mage").done') and not ev('C("Experienced Mage").done'), "this character's own level counts (31, a mage)")
check("1 of 3 points" in str(ev('NS.Legacy.tiers[3].right:GetText()')) and "0 of 3 points" in str(ev('NS.Legacy.tiers[6].right:GetText()')),
      "each class's row says its points (mage 1 of 3, rogue 0 of 3)")
check(not ev('C("Novice Rogue").done'), "another class: not")
check(ev('C("Novice Spelunker").part') == 2 and ev('C("Novice Spelunker").of') == 3, "2 of 3 dungeons done")
ex('ME, N = NS.Legacy.Read(); ST, ANY = NS.Legacy.Steps(ME)')
check(ev('N') == 3, "three points (%s)" % ev('N'))
def names(l): return [str(s) for s in ev('(function() local t = {} for i, s in ipairs(%s) do t[i] = s.name end return t end)()' % l).values()]
own, anyc = names("ST"), names("ANY")
print("    " + " | ".join(own)); print("    " + " | ".join(anyc))
check(own[0] == "Journeyman Tailor" and "Experienced Mage" in own and "Rank 3" in own, "this character: Tailoring 140 of 150 first, its class and its rank")
check("Learn a crafting profession" not in own and "A new crafting profession" in anyc, "two professions already: a new one is for another character")
check(anyc[0] == "Novice Spelunker" and "Novice Spelunker" not in own, "any character: the last dungeon first")
check("Another class to level 25" in anyc and "A class from level 25 to 45" in anyc, "any character: another class, and the druid that's been to 25")
check(anyc.index("Novice Spelunker") < anyc.index("Conqueror of the Lair"), "a raid far down")
check(sum(s.startswith("Field of Honor") for s in anyc) == 1, "Field of Honor: only the next week")
check(ev('(function() for _, s in ipairs(ANY) do if s.name == "Novice Spelunker" then return s.how end end end)()') == "Left: Shadowfang Keep", "the dungeon left, by name")
check("Journeyman Tailor" in str(ev('NS.Legacy.own[1].name:GetText()')) and "Novice Spelunker" in str(ev('NS.Legacy.any[1].name:GetText()')), "both lists on the page")
check(ev('(NS.Legacy.Reward(3))') == 15 and ev('(NS.Legacy.Reward(15))') == 25 and ev('(NS.Legacy.Reward(60))') is None, "the next reward")
check("Level 25+" == str(ev('NS.Legacy.any[1].level:GetText()')) and "2 / 3" == str(ev('NS.Legacy.any[1].right:GetText()')), "the level and how far you are, each in its column")
check(not ev('NS.Legacy.any[1].line:IsShown()') and ev('NS.Legacy.any[2].line:IsShown()'), "a line between two, none over the first")
ex('ACH[4][3] = true; fire("ACHIEVEMENT_EARNED", 4); tick(1.5, 0.1)')
check(ev('C("Rank 3").done'), "one earned with the page open: read again")
ex('CHATLINES = {}; SlashCmdList.WATCHX("legacy why")')
check(any("Tailoring 140" in str(l) for l in ev('CHATLINES').values()), "/wx legacy why: what the game said")
check(len(errors(ev)) == 0, "no Lua errors " + str(errors(ev)[:1])[:300])

lua, ex, ev = load()
ex('SlashCmdList.WATCHX("legacy"); tick(0.3, 0.1)')
check(ev('WatchXLegacyOptions:IsShown()') and not ev('NS.Legacy.known'), "no achievements from the game: the page still opens")
check(len(errors(ev)) == 0, "no Lua errors " + str(errors(ev)[:1])[:300])
print("legacy:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
