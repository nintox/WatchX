# Enemy players: a potion they drink (their cast) shows on their nameplate (and in their Enemies-list tooltip) while it lasts;
# a warrior's stance (his stance cast, an ability only that stance allows, or his stance buff out of combat).
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.nearby = true; NS.db.plateIcons = true
ENEMY = { nameplate1 = { "Gorm", "WARRIOR" }, nameplate2 = { "Lissa", "DRUID" } }
local oN, oC, oE, oP, oA, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitCanAttack, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], nil end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitLevel = function() return 40 end
SPELLS = { [6615] = "Free Action", [3169] = "Invulnerability", [71] = "Defensive Stance", [1680] = "Whirlwind", [100] = "Charge", [2457] = "Battle Stance", [2379] = "Speed" }
C_Spell.GetSpellName = function(id) return SPELLS[id] or ("Spell" .. id) end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
PLATES = {}
C_NamePlate.GetNamePlateForUnit = function(u) if ENEMY[u] then PLATES[u] = PLATES[u] or CreateFrame("Frame", nil, UIParent) return PLATES[u] end end
local pe = NS.PaintPlateExtras; NS.PaintPlateExtras = function(f, u, ...) PF = PF or {}; PF[u] = f; return pe(f, u, ...) end
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
function key(u) return (NS.PlayerKey(u)) end
function cast(u, id) fire("UNIT_SPELLCAST_SUCCEEDED", u, "Cast-1", id) end
function rowText() local t = {} for _, r in ipairs(WatchXNearby and WatchXNearby.rows or {}) do if r:IsShown() then t[#t + 1] = tostring(r.info:GetText()) end end return table.concat(t, " | ") end
-- the row's tooltip (hover): its lines
TIPLINES = {}
local oAdd, oSet = GameTooltip.AddLine, GameTooltip.SetOwner
GameTooltip.AddLine = function(self, t, r, g, b) TIPLINES[#TIPLINES + 1] = string.format("%s@%.2f,%.2f,%.2f", tostring(t), r or 1, g or 1, b or 1) end
GameTooltip.SetOwner = function(self) TIPLINES = {} end
function tipText()
    for _, r in ipairs(WatchXNearby and WatchXNearby.rows or {}) do
        if r.shownKey == key("nameplate1") then r:GetScript("OnEnter")(r) return table.concat(TIPLINES, " | ") end
    end
    return ""
end
''')
ex('cast("nameplate1", 6615); tick(0.5)')
e = 'NS.nearby[key("nameplate1")]'
check(ev(e + ' ~= nil and ' + e + '.potion ~= nil and ' + e + '.potion.label') == "Free Action", "Free Action Potion seen")
ex('f = nil; for p, i in pairs(PLATES) do end; PI = nil')
check(ev('PF and PF.nameplate1 and PF.nameplate1.pot and PF.nameplate1.pot:IsShown()'), "its icon on Gorm's nameplate")
ex('NS.RefreshUI(); tick(1.2)')
print("    rows:", ev('rowText()'))
check("FREE ACTION" not in str(ev('rowText()')).upper(), "not in the list's row (it pushed the name out)")
check("Free Action  " in ev('tipText()') and " s@" in ev('tipText()'), "in the row's tooltip, with its seconds: " + ev('tipText()'))
ex('cast("nameplate1", 6615); cast("nameplate1", 6615)')
check(ev(e + '.potion.dur') == 30, "the same cast on every token: once")
ex('tick(31, 1)')
check("Free Action" not in ev('tipText()'), "over after 30 s: gone from the tooltip")
# the row's words never over the name: at most the row less room for a few letters of it
ex('for _, r in ipairs(WatchXNearby.rows) do r.__w = 240 end; local e = NS.nearby[key("nameplate1")]; e.stealth = time(); e.targetingMe = time(); NS.RefreshUI(); tick(1.2)')
check(ev('(function() for _, r in ipairs(WatchXNearby.rows) do if r.shownKey == key("nameplate1") then return select(2, r.name:GetPoint(2)) == r.tags and r.tags:GetText():find("stealth", 1, true) ~= nil end end end)()') == True,
      "the stealth and has-you-targeted icons: in their own text, the name ends where they start (never over it)")
# stances
ex('cast("nameplate1", 71); tick(0.3)')
check(ev(e + '.stance') == "Defensive", "Defensive Stance cast: Defensive")
ex('cast("nameplate1", 1680); tick(0.3)')
check(ev(e + '.stance') == "Berserker", "Whirlwind (only in Berserker): Berserker")
ex('NS.RefreshUI(); tick(1.2)')
check("BERS" not in str(ev('rowText()')) and "Berserker Stance" in ev('tipText()'), "the stance: in the tooltip, not the row")
check(ev('PF.nameplate1.stance and PF.nameplate1.stance:IsShown()'), "a stance icon on the plate")
check(not ev('PF.nameplate1.pot:IsShown()'), "the potion's icon gone when it's over")
ex('cast("nameplate2", 100); tick(0.3)')
check(not ev('NS.nearby[key("nameplate2")] and NS.nearby[key("nameplate2")].stance'), "a druid's Charge: no stance")
ex('NS.db.plateStance = false; NS.RefreshUI(); tick(1.2)')
check("Berserker" not in ev('tipText()'), "switched off: not shown")
# several potions at once: each its own icon, the list shows both
ex('NS.db.plateStance = true; cast("nameplate1", 6615); tick(0.2); cast("nameplate1", 2379); tick(0.3)')
check(ev('PF.nameplate1.pots[1] and PF.nameplate1.pots[1]:IsShown() and PF.nameplate1.pots[2] and PF.nameplate1.pots[2]:IsShown()'), "Free Action and Swiftness: two icons on the plate")
ex('NS.RefreshUI(); tick(1.2)')
check("Free Action" in ev('tipText()') and "Swiftness" in ev('tipText()'), "both in the tooltip")
ex('tick(15, 1); NS.RefreshUI(); tick(1)')
check("Swiftness" not in ev('tipText()') and "Free Action" in ev('tipText()'), "Swiftness over (15 s), Free Action still on")
check(ev('PF.nameplate1.pots[1]:IsShown()') and not ev('PF.nameplate1.pots[2]:IsShown()'), "the plate: one icon left")
ex('tick(16, 1)')
# your order: Free Action before Swiftness (default), though Swiftness is over sooner; then your own; how many
ex('cast("nameplate1", 2379); tick(0.3); cast("nameplate1", 6615); tick(0.3)')
check(ev('NS.ActivePotions(NS.nearby[key("nameplate1")])[1].label') == "Free Action", "default order: Free Action first")
ex('NS.PickPotion("Free Action", false); NS.PickPotion("Swiftness", true)')
check(ev('NS.ActivePotions(NS.nearby[key("nameplate1")])[1].label') == "Swiftness", "Swiftness ticked, Free Action not: Swiftness first")
check(ev('NS.PotionGlows("Swiftness") and not NS.PotionGlows("Free Action")'), "...and the glow with it")
ex('NS.PickPotion("Free Action", true); NS.PickPotion("Swiftness", false)')
ex('NS.db.platePotionMax = 1; NS.UpdatePlates()')
check(ev('PF.nameplate1.pots[1]:IsShown()') and not ev('PF.nameplate1.pots[2]:IsShown()'), "at most 1 on a plate: one icon")
ex('NS.db.platePotionMax = 4; NS.UpdatePlates(); tick(31, 1)')
# your own potion: an item's name -> the spell it casts; then it shows like the others
ex('''
SPELLS[11405] = "Elixir of the Giants"; SPELLS[17549] = "Arcane Protection"
C_Item.GetItemSpell = function(n) if n == "Elixir of Giants" then return "Elixir of the Giants", 11405 end end
CHATLINES = {}
''')
check(ev('NS.AddCustomPotion("Elixir of Giants: 60")') == True, "added: Elixir of Giants: 60")
check(ev('NS.db.customPotions[1].spell') == "Elixir of the Giants" and ev('NS.db.customPotions[1].secs') == 60, "its spell and seconds")
check("Elixir of Giants 60s" in str(ev('NS.PotionListText()')), "in the list of watched ones")
check("Free Action 30s" in str(ev('NS.PotionListText()')), "the built-in ones in that list too")
ex('cast("nameplate1", 11405); tick(0.3)')
check(ev('NS.ActivePotions(NS.nearby[key("nameplate1")])[1].label') == "Elixir of Giants", "seen when they drink it")
check(ev('PF.nameplate1.pots[1]:IsShown()'), "on the plate")
ex('SETOK = NS.PotionAlerts.BuildPicks(CreateFrame("Frame", nil, UIParent), 0, 0)')
check(ev('NS.PotionAlerts.picks["Elixir of Giants"] ~= nil and NS.PotionAlerts.picks["Free Action"]:GetChecked() and not NS.PotionAlerts.picks["Swiftness"]:GetChecked()'), "Settings: a tick for each, yours too, on as they are")
ex('B = NS.PotionAlerts.picks["Elixir of Giants"]; B:SetChecked(true); B:GetScript("OnClick")(B)')
check(ev('NS.PotionGlows("Elixir of Giants") and NS.PotionGlows("Invulnerability")'), "ticked there: it counts, the others kept")
ex('B:SetChecked(false); B:GetScript("OnClick")(B)')
check(not ev('NS.PotionGlows("Elixir of Giants")'), "...and off again")
check(ev('NS.AddCustomPotion("17549: 20")') == True and ev('NS.db.customPotions[2].label') == "Arcane Protection", "by spell ID")
check(ev('NS.AddCustomPotion("Elixir of Giants: 45")') and ev('#NS.db.customPotions') == 2 and ev('NS.db.customPotions[2].secs') == 45, "added again: its seconds changed, not twice")
check(ev('NS.RemoveCustomPotion("elixir of giants")') == True and ev('#NS.db.customPotions') == 1, "removed")
check(ev('NS.RemoveCustomPotion("Free Action")') == False, "a built-in one can't be removed")
ex('tick(61, 1); cast("nameplate1", 11405); tick(0.3)')
check(len(list(ev('NS.ActivePotions(NS.nearby[key("nameplate1")])').values())) == 0, "removed: not watched")
# the important ones: a glow on the plate, gold in the list, a sound when drunk
ex('''SOUNDS = {}; local oPS = PlaySound; PlaySound = function(id, ch) SOUNDS[#SOUNDS + 1] = id; return true end
SOUNDKIT = SOUNDKIT or {}; SOUNDKIT.ALARM_CLOCK_WARNING_2 = 12867''')
ex('tick(31, 1); cast("nameplate1", 2379); tick(0.3)')
check(ev('#SOUNDS') == 0, "Swiftness (no glow): no sound")
check(not ev('PF.nameplate1.pots[1].glow and PF.nameplate1.pots[1].glow:IsShown()'), "and no glow")
ex('cast("nameplate1", 6615); tick(0.3)')
check(ev('#SOUNDS') == 1, "Free Action (glow): a sound")
check(ev('PF.nameplate1.pots[1].glow:IsShown()'), "Free Action's icon (first): a glow")
check(not ev('PF.nameplate1.pots[2].glow and PF.nameplate1.pots[2].glow:IsShown()'), "Swiftness's: none")
ex('NS.RefreshUI(); tick(1.2)')
check("Free Action" in ev('tipText()') and "@1.00,0.80,0.20" in ev('tipText()').split("Free Action", 1)[1].split(" | ")[0], "gold in the tooltip")
ex('cast("nameplate1", 3169); tick(0.3)')
check(ev('#SOUNDS') == 1, "Invulnerability right after: no second sound (1.5 s)")
ex('NS.db.sounds = { potion = "off" }; tick(31, 1); cast("nameplate1", 6615); tick(0.3)')
check(ev('#SOUNDS') == 1, "sound off: none")
ex('NS.db.sounds = {}; NS.PickPotion("Swiftness", true); tick(2); cast("nameplate1", 2379); tick(0.3)')
check(ev('NS.PotionGlows("Swiftness")') and ev('#SOUNDS') == 2, "Swiftness ticked: it sounds")
ex('NS.PickPotion("Swiftness", false); tick(31, 1)')
# /wx plates test: a made-up potion and stance on your target's plate, a friend's too (friendly icons off)
ex('''
NS.db.plateStance = true; NS.db.plateFriendly = false
ENEMY.nameplate3 = { "Venn", "MAGE" }
local oCA = UnitCanAttack
UnitCanAttack = function(a, u) if u == "nameplate3" or u == "target" then return false end return oCA(a, u) end
local oIU, oG2, oP2, oN2, oC2 = UnitIsUnit, UnitGUID, UnitIsPlayer, UnitName, UnitClass
UnitIsUnit = function(a, b) if (a == "nameplate3" and b == "target") or (a == "target" and b == "nameplate3") then return true end return oIU(a, b) end
UnitGUID = function(u) if u == "target" then return "Player-1-Venn" end return oG2(u) end
UnitIsPlayer = function(u) if u == "target" then return true end return oP2(u) end
UnitName = function(u) if u == "target" then return "Venn", nil end return oN2(u) end
local oE2 = UnitExists
UnitExists = function(u) if u == "target" then return true end return oE2(u) end
fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
''')
check(not ev('PF.nameplate3 and PF.nameplate3:IsShown()'), "a friend's plate: no icon (friendly icons off)")
ex('SlashCmdList.WATCHX("plates test"); tick(0.3)')
check(ev('PF.nameplate3 and PF.nameplate3:IsShown() and PF.nameplate3.pot and PF.nameplate3.pot:IsShown()'), "/wx plates test: the potion on the friend's plate")
check(ev('PF.nameplate3.stance and PF.nameplate3.stance:IsShown()'), "and the stance")
check(ev('PF.nameplate3.pots[2] and PF.nameplate3.pots[2]:IsShown()'), "two test potions")
check(not ev('PF.nameplate1.pot:IsShown()'), "not on another player's plate")
ex('tick(21, 1)')
check(not ev('PF.nameplate3:IsShown()'), "after 20 s: gone again")
check(not ev('NS.nearby[key("nameplate3")]'), "the friend isn't put in the Enemies list")
# ... and on a mob
ex('''
MOB = CreateFrame("Frame", nil, UIParent)
local gp = C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlateForUnit = function(u) if u == "nameplate4" or u == "target" then return MOB end return gp(u) end
local oE3, oIU3, oG3, oP3, oN3 = UnitExists, UnitIsUnit, UnitGUID, UnitIsPlayer, UnitName
UnitExists = function(u) if u == "nameplate4" or u == "target" then return true end return oE3(u) end
UnitIsPlayer = function(u) if u == "nameplate4" or u == "target" then return false end return oP3(u) end
UnitGUID = function(u) if u == "nameplate4" or u == "target" then return "Creature-0-1-2-3-1234-0001" end return oG3(u) end
UnitName = function(u) if u == "target" then return "Kobold Miner", nil end return oN3(u) end
fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
''')
check(not ev('PF.nameplate4 and PF.nameplate4:IsShown()'), "a mob's plate: no icon")
ex('CHATLINES = {}; SlashCmdList.WATCHX("plates test"); tick(0.3)')
check(ev('PF.nameplate4 and PF.nameplate4:IsShown() and PF.nameplate4.pot:IsShown() and PF.nameplate4.stance:IsShown()'), "/wx plates test on a mob: icon, potion and stance")
check(not ev('PF.nameplate4.heal:IsShown()'), "no healer mark on the mob")
ex('tick(21, 1)')
check(not ev('PF.nameplate4:IsShown()'), "the mob's: gone after 20 s")
# where they go: from the health bar, as Settings > Nameplates has them – normal: the class icon left of the bar and up,
# the potions in a row over the plate; the stance (a druid's form) in the class icon itself
ex(r"""
for u, p in pairs(PLATES) do p.UnitFrame = CreateFrame("Frame", nil, p); p.UnitFrame.healthBar = CreateFrame("StatusBar", nil, p.UnitFrame) end
cast("nameplate1", 6615); cast("nameplate1", 71); tick(0.3); NS.UpdatePlates()
HB = PLATES.nameplate1.UnitFrame.healthBar
function AT(f) local p, rel, rp, x, y = f:GetPoint(1) return p, rel, rp, x, y end
""")
f1 = 'PF.nameplate1'
check(ev('select(2, AT(%s)) == HB' % f1) and ev('(select(3, AT(%s)))' % f1) == "TOPLEFT" and ev('(select(4, AT(%s)))' % f1) < 0
      and ev('(select(5, AT(%s)))' % f1) > 0, "class icon left of the health bar and up (clear of the game's own icon left of the bar)")
check(ev('%s.stance:IsShown() and select(2, AT(%s.stance)) == %s.class and (select(3, AT(%s.stance))) == "TOPRIGHT"' % (f1, f1, f1, f1))
      and ev('(select(4, AT(%s.stance)))' % f1) < 0 and ev('(select(5, AT(%s.stance)))' % f1) < 0, "the stance on the class icon's top right corner")
check(ev('%s.stance:GetWidth() * 2' % f1) == ev('%s:GetWidth()' % f1), "…half as wide: a quarter of it (%s of %s)" % (ev('%s.stance:GetWidth()' % f1), ev('%s:GetWidth()' % f1)))
check(ev('%s.stance.ring:IsShown() and %s.class:IsShown() and %s.class:GetAlpha()' % (f1, f1, f1)) == 1, "…in its ring, the class picture still seen under it")
ex('NS.db.plateStance = false; NS.UpdatePlates()')
check(not ev('%s.stance:IsShown() or %s.stance.ring:IsShown()' % (f1, f1)), "no stance (switched off): none on it")
ex('NS.db.plateStance = nil; NS.UpdatePlates()')
check(ev('%s.stance.icon:GetTexture()' % f1) == "Interface\\Icons\\Ability_Warrior_DefensiveStance", "…its icon (Defensive)")
check(ev('%s.pots[1]:IsShown() and select(2, AT(%s.pots[1])) == HB and select(3, AT(%s.pots[1])) == "TOP"' % (f1, f1, f1))
      and ev('(select(4, AT(%s.pots[1])))' % f1) == 0, "the potion in the row over the bar's middle")
check(ev('select(5, AT(%s.pots[1])) > select(5, AT(%s))' % (f1, f1)), "the row over the class icon")
ex('NS.db.plateClassSide = false; NS.UpdatePlates()')
check(ev('(select(3, AT(%s)))' % f1) == "TOP" and ev('select(4, AT(%s)) < select(4, AT(%s.pots[1]))' % (f1, f1)),
      "the old \"over the plate\" kept: the class icon over it, the potions right of it")
ex('NS.db.plateClassSide = nil')
ex('NS.PlateLayout.Set("pots", { p = "RIGHT", x = 20, y = 0, s = 30, g = "r" })')
check(ev('(select(3, AT(%s.pots[1])))' % f1) == "RIGHT" and ev('(select(4, AT(%s.pots[1])))' % f1) == 20 and ev('%s.pots[1]:GetWidth()' % f1) == 30,
      "put somewhere else (Settings > Nameplates): there at once, at its size")
ex('NS.PlateLayout.ResetAll()')
# a warrior's stance on a friend's plate too (friendly icons on): from his stance cast
ex(r"""
NS.db.plateFriendly = true; NS.db.plateClassSide = nil
ENEMY.nameplate5 = { "Brakk", "WARRIOR" }
local oCA5 = UnitCanAttack
UnitCanAttack = function(a, u) if u == "nameplate5" or u == "nameplate6" then return false end return oCA5(a, u) end
fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
""")
ex('cast("nameplate5", 71); tick(0.3)')
check(ev('PF.nameplate5 and PF.nameplate5:IsShown() and PF.nameplate5.stance and PF.nameplate5.stance:IsShown()'), "a friend's Defensive Stance cast: the stance on his plate")
check(ev('NS.stances[key("nameplate5")].st') == "Defensive", "…kept for him (%s)" % ev('NS.stances[key("nameplate5")] and NS.stances[key("nameplate5")].st'))
# without the Enemies list (or in a battleground with it hidden there): still seen
ex('NS.db.nearby = false; cast("nameplate1", 2457); tick(0.3)')
check(ev('NS.stances[key("nameplate1")].st') == "Battle", "the Enemies list off: Battle Stance still seen")
check(ev('PF.nameplate1.stance:IsShown() and PF.nameplate1.stance.icon:GetTexture()') == "Interface\\Icons\\Ability_Warrior_OffensiveStance", "…its icon on his plate at once")
ex('NS.db.nearby = true')
# out of a fight: his stance buff, read when the plate comes and again when his buffs change
ex(r"""
ENEMY.nameplate6 = { "Holt", "WARRIOR" }
BUFFS6 = { { name = "Battle Shout", spellId = 6673 }, { name = "Defensive Stance", spellId = 71 } }
C_UnitAuras.GetBuffDataByIndex = function(u, i) if u == "nameplate6" then return BUFFS6[i] end return nil end
fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
""")
check(ev('NS.stances[key("nameplate6")] and NS.stances[key("nameplate6")].st') == "Defensive" and ev('PF.nameplate6.stance:IsShown()'), "his stance buff: Defensive, on his plate")
# Forever: the stance buff left out of his buffs, but the game's news of what came says it (seen in game)
ex('BUFFS6 = { { name = "Battle Shout", spellId = 6673 } }; fire("UNIT_AURA", "nameplate6", { addedAuras = { { name = "Berserker Stance", spellId = 2458, auraInstanceID = 91 } }, removedAuraInstanceIDs = { 90 } }); tick(0.1)')
check(ev('NS.stances[key("nameplate6")].st') == "Berserker" and ev('PF.nameplate6.stance.icon:GetTexture()') == "Interface\\Icons\\Ability_Racial_Avatar", "he changes stance: the game's news says Berserker – on his plate at once")
ex('fire("UNIT_AURA", "target", { addedAuras = { { name = "Battle Stance", spellId = 2457 } } }); tick(0.1)')
check(ev('NS.stances[key("nameplate6")].st') == "Berserker", "news for someone else (your target, not a warrior here): his stays")
ex('fire("UNIT_AURA", "nameplate6", { addedAuras = { { name = "Power Word: Fortitude", spellId = 2791 } } }); tick(0.1)')
check(ev('NS.stances[key("nameplate6")].st') == "Berserker", "another buff: his stance stays")
# in a fight his casts are hidden, the news of his buffs isn't: Shield Block (only in Defensive) says it
ex('fire("UNIT_AURA", "nameplate6", { addedAuras = { { name = "Shield Block", spellId = 2565, isHelpful = true } } }); tick(0.1)')
check(ev('NS.stances[key("nameplate6")].st') == "Defensive", "Shield Block on him: Defensive")
ex('fire("UNIT_AURA", "nameplate6", { addedAuras = { { name = "Recklessness", spellId = 1719, isHelpful = true } } }); tick(0.1)')
check(ev('NS.stances[key("nameplate6")].st') == "Berserker", "Recklessness: Berserker")
ex('fire("UNIT_AURA", "nameplate6", { addedAuras = { { name = "Thunder Clap", spellId = 6343, isHelpful = false } } }); tick(0.1)')
check(ev('NS.stances[key("nameplate6")].st') == "Berserker", "a Thunder Clap on him (someone else's): his stays")
ex('fire("UNIT_AURA", "nameplate2", { addedAuras = { { name = "Shield Block", spellId = 2565, isHelpful = true } } }); tick(0.1)')
check(not ev('NS.stances[key("nameplate2")]'), "not a warrior: no stance")
# the game hiding the buffs' names: asked by name
ex(r"""
local sn, sid = {}, {} SECRET[sn] = true SECRET[sid] = true
BUFFS6 = { { name = sn, spellId = sid } }
C_UnitAuras.GetAuraDataBySpellName = function(u, name, f) if u == "nameplate6" and name == "Battle Stance" then return { name = sn } end return nil end
fire("NAME_PLATE_UNIT_REMOVED", "nameplate6"); fire("NAME_PLATE_UNIT_ADDED", "nameplate6"); tick(0.1)
""")
check(ev('NS.stances[key("nameplate6")].st') == "Battle", "his plate comes, the names hidden: asked by name – Battle")
ex('''C_UnitAuras.GetAuraDataBySpellName = nil
-- (like Forever's: its third argument is how many – every buff comes back, whatever it's given)
C_UnitAuras.GetUnitAuraInstanceIDs = function(u, f, n) if u == "nameplate6" then return { 7 } end return {} end
C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, inst) if u == "nameplate6" and inst == 7 then return { name = "Battle Shout", spellId = 6673 } end end
NS.stances[key("nameplate6")] = nil
fire("NAME_PLATE_UNIT_REMOVED", "nameplate6"); fire("NAME_PLATE_UNIT_ADDED", "nameplate6"); tick(0.1)''')
check(ev('NS.stances[key("nameplate6")] == nil'), "the list by instance answering for any spell: no stance made up from it")
ex('''C_UnitAuras.GetUnitAuraInstanceIDs = function(u, f, id) if u == "nameplate6" and id == nil then return { 8 } end return {} end
C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, inst) if u == "nameplate6" and inst == 8 then return { name = "Berserker Stance", spellId = 2458 } end end
fire("NAME_PLATE_UNIT_REMOVED", "nameplate6"); fire("NAME_PLATE_UNIT_ADDED", "nameplate6"); tick(0.1)''')
check(ev('NS.stances[key("nameplate6")].st') == "Berserker", "…or among his buffs by instance – Berserker")
ex('''C_UnitAuras.GetUnitAuraInstanceIDs = nil; C_UnitAuras.GetAuraDataByAuraInstanceID = nil
C_UnitAuras.GetAuraDataBySpellName = function(u, name, f) if u == "nameplate6" and name == "Battle Stance" then return { name = "x" } end return nil end
fire("NAME_PLATE_UNIT_REMOVED", "nameplate6"); fire("NAME_PLATE_UNIT_ADDED", "nameplate6"); tick(0.1)''')
# /wx stance: what WatchX can see of your target's stance
ex(r"""
local oU, oN6, oC6, oP6, oE6, oCA6, oG6 = UnitIsUnit, UnitName, UnitClass, UnitIsPlayer, UnitExists, UnitCanAttack, UnitGUID
local function T(u) return u == "target" and "nameplate6" or u end
UnitName = function(u) return oN6(T(u)) end
UnitClass = function(u) return oC6(T(u)) end
UnitIsPlayer = function(u) return oP6(T(u)) end
UnitExists = function(u) return oE6(T(u)) end
UnitCanAttack = function(a, u) return oCA6(a, T(u)) end
UnitGUID = function(u) return oG6(T(u)) end
local oB, oS = C_UnitAuras.GetBuffDataByIndex, C_UnitAuras.GetAuraDataBySpellName
C_UnitAuras.GetBuffDataByIndex = function(u, i) return oB(T(u), i) end
C_UnitAuras.GetAuraDataBySpellName = function(u, n, f) return oS(T(u), n, f) end
CHATLINES = {}
SlashCmdList.WATCHX("stance")
""")
said = " ".join(str(v) for v in ev('CHATLINES').values())
check("Holt" in said and "a friend" in said and "hidden by the game" in said and "Battle Stance |cff40ff40yes" in said and "his stance is |cffc8a878Battle" in said,
      "/wx stance: who, his buffs (hidden), asked by name, what WatchX knows")
print("    /wx stance:", said[:400])
# /wx stance watch: a minute of what the game tells about your target's casts and buffs, in chat
ex('SPELLS[2458] = "Berserker Stance"; CHATLINES = {}; SlashCmdList.WATCHX("stance watch"); fire("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-3-1-0-7-2458-0001", 2458); fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate6", "Cast-3-1-0-7-2458-0001", 2458)')
ex('local h = {} SECRET[h] = true; fire("UNIT_SPELLCAST_SUCCEEDED", "target", "Cast-3-1-0-7-71-0002", h); tick(0.6); fire("UNIT_AURA", "target", { addedAuras = { { name = "Battle Shout", spellId = 6673 } } })')
said = [str(v) for v in ev('CHATLINES').values()]
print("    watch:", " | ".join(said)[:500])
check(sum("cast Berserker Stance 2458" in l for l in said) == 1, "the watch: his cast, once (the target and his nameplate are one)")
check(any("Defensive Stance 71 (read from the cast's ID)" in l for l in said), "…a hidden spell read from the cast's ID")
check(any("gained Battle Shout 6673" in l for l in said), "…his buffs (and debuffs) coming")
check(ev('NS.stances[key("nameplate6")].st') == "Defensive", "…and WatchX took the stance from it")
ex('tick(61, 1)')
check(any("Stance watch is over" in str(v) for v in ev('CHATLINES').values()), "over after a minute")
C_UnitAuras_reset = ex('C_UnitAuras.GetBuffDataByIndex = nil; C_UnitAuras.GetAuraDataBySpellName = nil')
# in a fight their casts are hidden, the news of their buffs isn't: potions and cooldowns from it
ex(r"""
NS.db.nearby = true; NS.db.plateCooldowns = nil; NS.db.platePotions = nil
SPELLS[5277] = "Evasion"; SPELLS[1022] = "Blessing of Protection"; SPELLS[768] = "Cat Form"; SPELLS[9634] = "Dire Bear Form"
local oUU = UnitIsUnit
UnitIsUnit = function(a, b) if a == b then return true end return oUU(a, b) end
function news(u, list, gone) fire("UNIT_AURA", u, { addedAuras = list, removedAuraInstanceIDs = gone }) end
""")
ex('news("nameplate1", { { name = "Free Action", spellId = 6615, isHelpful = true, expirationTime = GetTime() + 30, duration = 30, auraInstanceID = 61 } }); tick(0.2)')
check(ev('NS.ActivePotions(NS.nearby[key("nameplate1")])[1] and NS.ActivePotions(NS.nearby[key("nameplate1")])[1].label') == "Free Action",
      "a fight (his cast hidden): Free Action from the news of his buffs")
check(ev('PF.nameplate1.pots[1]:IsShown()'), "…on his plate")
ex('news("nameplate1", { { name = "Evasion", spellId = 5277, isHelpful = true, auraInstanceID = 62 } }); tick(0.2)')
check(ev('NS.nearby[key("nameplate1")].cds and NS.nearby[key("nameplate1")].cds.Evasion ~= nil'), "Evasion on him: his cooldown, from the news")
ex('news("nameplate1", { { name = "Blessing of Protection", spellId = 1022, isHelpful = true, sourceUnit = "nameplate9", auraInstanceID = 63 } }); tick(0.2)')
check(ev('NS.nearby[key("nameplate1")].cds["Blessing of Protection"] == nil'), "a Blessing of Protection a paladin gave him: not his cooldown")
ex('news("nameplate1", { { name = "Blessing of Protection", spellId = 1022, isHelpful = true, sourceUnit = "nameplate1", auraInstanceID = 64 } }); tick(0.2)')
check(ev('NS.nearby[key("nameplate1")].cds["Blessing of Protection"] ~= nil'), "…one he gave himself: his")
ex('news("nameplate1", { { name = "Dazed", spellId = 1604, isHelpful = false, auraInstanceID = 65 } }); tick(0.2)')
check(ev('NS.nearby[key("nameplate1")].cds.Dazed == nil'), "a debuff on him: nothing of his")
# no Enemies list here (a battleground): kept for his plate only – no list entry, no cards
ex('NS.db.nearby = false; ENEMY.nameplate7 = { "Brute", "ROGUE" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate7"); news("nameplate7", { { name = "Speed", spellId = 2379, isHelpful = true, auraInstanceID = 71 } }); tick(0.2)')
check(ev('NS.nearby[key("nameplate7")] == nil') and ev('NS.plateOnly[key("nameplate7")] ~= nil'), "the list off: kept for his plate only (no list entry)")
check(ev('PF.nameplate7 and PF.nameplate7.pots[1] and PF.nameplate7.pots[1]:IsShown()'), "…Swiftness on his plate all the same")
ex('NS.db.nearby = true')
# a druid's form: from the news (and his cast out of a fight), gone again when its buff goes
ex('news("nameplate2", { { name = "Cat Form", spellId = 768, isHelpful = true, auraInstanceID = 81 } }); tick(0.2)')
check(ev('NS.stances[key("nameplate2")] and NS.stances[key("nameplate2")].st') == "Cat", "a druid in Cat Form: Cat")
check(ev('PF.nameplate2.stance:IsShown() and PF.nameplate2.stance.icon:GetTexture()') == "Interface\\Icons\\Ability_Druid_CatForm", "…its icon on his plate")
ex('news("nameplate2", { { name = "Dire Bear Form", spellId = 9634, isHelpful = true, auraInstanceID = 82 } }, { 81 }); tick(0.2)')
check(ev('NS.stances[key("nameplate2")].st') == "Bear", "Cat to Dire Bear: Bear")
ex('news("nameplate2", {}, { 82 }); tick(0.2)')
check(ev('NS.stances[key("nameplate2")] == nil') and not ev('PF.nameplate2.stance:IsShown()'), "the form's buff gone: caster form – no icon")
ex('cast("nameplate2", 768); tick(0.2)')
check(ev('NS.stances[key("nameplate2")].st') == "Cat", "his Cat Form cast (out of a fight): Cat")
check(ev('NS.STANCE_TAGS.Cat') == "CAT" and ev('NS.STANCE_TAGS.Defensive') == "DEF", "the list's words: CAT, DEF …")
# his plate comes: what's on him already (an Evasion he used 5 s ago) – its time run back to when he used it
ex(r"""
SPELLS[2094] = "Blind"; SPELLS[7922] = "Charge Stun"; SPELLS[1833] = "Cheap Shot"
ENEMY.nameplate8 = { "Sneak", "ROGUE" }
local oB8 = C_UnitAuras.GetBuffDataByIndex
C_UnitAuras.GetBuffDataByIndex = function(u, i) if u == "nameplate8" then return ({ { name = "Evasion", spellId = 5277, expirationTime = GetTime() + 10, duration = 15, isHelpful = true } })[i] end if oB8 then return oB8(u, i) end end
fire("NAME_PLATE_UNIT_ADDED", "nameplate8")
""")
E8 = '(NS.nearby[key("nameplate8")] or NS.plateOnly[key("nameplate8")])'
check(ev(E8 + '.cds and ' + E8 + '.cds.Evasion and math.floor(' + E8 + '.cds.Evasion.untilT - GetTime() + 0.5)') == 295, "Evasion on him when his plate came (used 5 s ago): back in 295 s")
ex('fire("NAME_PLATE_UNIT_REMOVED", "nameplate8"); fire("NAME_PLATE_UNIT_ADDED", "nameplate8"); tick(0.1)')
check(ev(E8 + '.cds.Evasion and math.floor(' + E8 + '.cds.Evasion.untilT - GetTime() + 0.5)') == 295, "his plate again: the same one, not counted again")
# a debuff he put on you: whose it was – his cooldown (Blind), his stance (a Charge Stun: Battle)
ex('fire("UNIT_AURA", "player", { addedAuras = { { name = "Blind", spellId = 2094, isHarmful = true, isHelpful = false, sourceUnit = "nameplate8", auraInstanceID = 501 } } }); tick(0.1)')
check(ev(E8 + '.cds.Blind ~= nil'), "Blind on you from him: his Blind's cooldown")
ex('fire("UNIT_AURA", "party1", { addedAuras = { { name = "Charge Stun", spellId = 7922, isHarmful = true, sourceUnit = "nameplate1", auraInstanceID = 502 } } }); tick(0.1)')
check(ev('NS.nearby[key("nameplate1")].cds.Charge ~= nil') and ev('NS.stances[key("nameplate1")].st') == "Battle", "a Charge Stun on your group from a warrior: his Charge, Battle Stance")
ex('fire("UNIT_AURA", "player", { addedAuras = { { name = "Blind", spellId = 2094, isHarmful = true, sourceUnit = "nameplate5", auraInstanceID = 503 } } }); tick(0.1)')
check(ev('NS.nearby[key("nameplate5")] == nil and (NS.plateOnly or {})[key("nameplate5")] == nil'), "from a friend (a duel …): nothing")
ex('CHATLINES = {}; SlashCmdList.WATCHX("cards"); tick(0.1)')
line = [str(v) for v in ev('CHATLINES').values() if "potions and cooldowns seen" in str(v)]
print("    cards:", line[:1])
check(line and "from debuffs on you and your group" in line[0] and " 1 already on them when their nameplate showed" in line[0] and " 2 from debuffs" in line[0], "/wx cards: how they were seen, each way counted")
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
# a row: in its class's colour while they're near; gone out of sight a while – the same row, faded (not grey)
ex(r'''
function rowOf(k) for _, r in ipairs(WatchXNearby.rows) do if r.shownKey == k and r:IsShown() then return r end end end
for _, r in ipairs(WatchXNearby.rows) do
    r.bar.SetColorTexture = function(self, a, b, c, d) self.col = { a, b, c, d } end
    r.name.SetTextColor = function(self, a, b, c) self.col = { a, b, c } end
    r.info.SetTextColor = function(self, a, b, c) self.col = { a, b, c } end
    r.look = nil
end
RAID_CLASS_COLORS.DRUID = { r = 1, g = 0.49, b = 0.04 }; NS.nearby["Ren-Kol"] = { key = "Ren-Kol", name = "Ren Kol", class = "DRUID", level = 59, last = time() }; NS.RefreshUI(); tick(1.2)
''')
check(ev('rowOf("Ren-Kol") and rowOf("Ren-Kol").bar.col[1] > rowOf("Ren-Kol").bar.col[3] + 0.2'), "near: the row in its class's colour (a druid's orange)")
ex('NS.nearby["Ren-Kol"].last = time() - 120; NS.RefreshUI(); tick(1.2); R = rowOf("Ren-Kol")')
check(ev('R and R.bar.col[1] > R.bar.col[3] + 0.2'), "out of sight: still its class's colour, not grey (%s)" % ev('R and table.concat(R.bar.col, ",")'))
check(ev('R and R:GetAlpha() > 0 and R:GetAlpha() < 0.6'), "…the whole row faded (alpha %s)" % ev('R and R:GetAlpha()'))
ex('NS.nearby["Ren-Kol"].last = time(); NS.RefreshUI(); tick(1.2); R = rowOf("Ren-Kol")')
check(ev('R and R:GetAlpha() == 1'), "seen again: in full again")
print("potions:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
