# Ranged mobs marked: a small mark right in front of a mob's name on its nameplate, on its line (no name: left of its
# health bar – right of it the game has its own marks) when it fights from afar – WatchX's own: an amber sight (shoots,
# throws), a violet spark (casts). Known by its kind (the game's caster class), its name (whole words: Archer,
# Geomancer … – not the "seer" in Overseer), or once seen shooting or casting a spell at you from afar – kept by its
# NPC ID (every one of its kind, all characters); not: a roar, a bite, a heal or buff at its side, a cast the game
# hides (no guess – a Diemetradon was taken for a bow); a melee mob: no mark. Players, pets and friendly ones: never. Not
# listened to in battlegrounds. In a fight the game can hide who a mob is: what its nameplate said as it came is used
# (its cast still learned). Off: every mark gone. /wx ranged: what they mean, what this session saw; forget: gone.
import sys
from harness import load, errors

STUBS = r'''
-- the mobs (nameplate units): GUID, name, class – and what kind of unit
UNITS = {
    nameplate1 = { guid = "Creature-0-1-2-3-100-0001", name = "Defias Pathstalker", class = "WARRIOR" },
    nameplate2 = { guid = "Creature-0-1-2-3-200-0002", name = "Kobold Tunneler", class = "MAGE" },
    nameplate3 = { guid = "Creature-0-1-2-3-300-0003", name = "Riverpaw Archer", class = "WARRIOR" },
    nameplate4 = { guid = "Player-1-0002", name = "Gankalot", class = "ROGUE", player = true },
    nameplate5 = { guid = "Creature-0-1-2-3-500-0005", name = "Stormwind Guard", class = "WARRIOR", friend = true },
    nameplate6 = { guid = "Creature-0-1-2-3-600-0006", name = "Defias Overseer", class = "WARRIOR" },
    nameplate7 = { guid = "Creature-0-1-2-3-700-0007", name = "Scarlet Paladin", class = "PALADIN" },
    nameplate8 = { guid = "Creature-0-1-2-3-800-0008", name = "Murloc Forager", class = "WARRIOR" },
    nameplate9 = { guid = "Creature-0-1-2-3-100-0009", name = "Defias Pathstalker", class = "WARRIOR" },
    nameplate10 = { guid = "Creature-0-1-2-3-900-0010", name = "Gnoll Geomancer", class = "WARRIOR" },
    nameplate11 = { guid = "Creature-0-1-2-3-1100-0011", name = "Dunemaul Enforcer", class = "WARRIOR" },
}
UNITS.nameplate12 = { guid = "Creature-0-1-2-3-9163-0012", name = "Diemetradon", class = "WARRIOR" }
UNITS.nameplate13 = { guid = "Creature-0-1-2-3-1300-0013", name = "Shadowmaw Panther", class = "WARRIOR" }
UNITS.nameplate14 = { guid = "Creature-0-1-2-3-1400-0014", name = "Bloodscalp Berserker", class = "WARRIOR" }
-- in a fight the game can hide who a mob is (hidden = true): every answer about it a secret
HID = {}; SECRET[HID] = true; SECRET["hidden-guid"] = true; SECRET["hidden-name"] = true
local baseGUID, baseName, baseClass = UnitGUID, UnitName, UnitClass
function UnitGUID(u) local d = UNITS[u] if d then if d.hidden then return "hidden-guid" end return d.guid end return baseGUID(u) end
function UnitName(u) local d = UNITS[u] if d then if d.hidden then return "hidden-name" end return d.name end return baseName(u) end
function UnitClass(u) local d = UNITS[u] if d then if d.hidden then return HID, HID end return d.class, d.class end return baseClass(u) end
function UnitIsPlayer(u) local d = UNITS[u] if d and d.hidden then return HID end return d and d.player or false end
function UnitPlayerControlled(u) local d = UNITS[u] if d and d.hidden then return HID end return d and d.player or false end
function UnitCanAttack(a, u) local d = UNITS[u] if d and d.hidden then return HID end return d ~= nil and not d.friend end
-- their nameplates: a health bar and a name on each (the Geomancer's: no name)
PLATES = {}
for u in pairs(UNITS) do
    local p = CreateFrame("Frame", nil, UIParent)
    p.namePlateUnitToken = u
    p.UnitFrame = CreateFrame("Frame", nil, p); p.UnitFrame.healthBar = CreateFrame("StatusBar", nil, p.UnitFrame)
    if u ~= "nameplate10" then p.UnitFrame.name = p.UnitFrame:CreateFontString() end
    PLATES[u] = p
end
C_NamePlate = { GetNamePlateForUnit = function(u) return PLATES[u] end,
    GetNamePlates = function() local t = {} for _, p in pairs(PLATES) do t[#t + 1] = p end return t end }
-- spells by ID: a shot and a fireball, a heal, a melee hit; a roar (on itself), a bite with a cast bar, a buff at its side
local SPELLS = { [6660] = "Shoot", [133] = "Fireball", [635] = "Holy Light", [78] = "Heroic Strike", [5781] = "Threatening Growl",
    [3604] = "Tendon Rip", [6742] = "Bloodlust" }
local REACH = { [6660] = 30, [133] = 35, [635] = 40, [78] = 5, [5781] = 0, [3604] = 5, [6742] = 30 }
local HARM = { [6660] = true, [133] = true, [635] = false, [78] = true, [5781] = true, [3604] = true, [6742] = false }
C_Spell.GetSpellName = function(id) return SPELLS[id] end
C_Spell.GetSpellInfo = function(id) if SPELLS[id] then return { name = SPELLS[id], minRange = 0, maxRange = REACH[id] } end end
C_Spell.IsSpellHarmful = function(id) return HARM[id] end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
function mark(u) local f for _, c in ipairs(FRAMES) do if c.__parent == PLATES[u] and c.icon then f = c end end
    if f and f:IsShown() then return f.kind end return "none" end
function said(s) for _, l in ipairs(CHATLINES) do if tostring(l):find(s, 1, true) then return true end end return false end
''')
def mark(u): return ev('mark("%s")' % u)
def add(*us):
    for u in us: ex('fire("NAME_PLATE_UNIT_ADDED", "%s")' % u)

# 1) as their nameplates come: by kind and by name
add(*["nameplate%d" % i for i in range(1, 11)])
check(mark("nameplate2") == "cast", "a mob of the caster kind (class mage): a bolt at once")
check(mark("nameplate3") == "bow", "\"Riverpaw Archer\": a bow (its name)")
check(mark("nameplate10") == "cast", "\"Gnoll Geomancer\": a bolt (its name)")
check(mark("nameplate1") == "none" and mark("nameplate8") == "none", "a melee mob (not known): no mark")
check(mark("nameplate6") == "none", "\"Defias Overseer\": no mark (a whole word – not the seer in Overseer)")
check(mark("nameplate4") == "none" and mark("nameplate5") == "none", "a player, a friendly guard: never")
ex('function markOf(u) for _, c in ipairs(FRAMES) do if c.__parent == PLATES[u] and c.icon then return c end end end')
p = ev('{ markOf("nameplate3"):GetPoint(1) }')
check(p[1] == "RIGHT" and p[3] == "LEFT" and ev('select(2, markOf("nameplate3"):GetPoint(1)) == PLATES.nameplate3.UnitFrame.name'),
      "…before its name (not right of the health bar, where the game has its own marks)")
p = ev('{ markOf("nameplate10"):GetPoint(1) }')
check(p[1] == "RIGHT" and p[3] == "LEFT" and ev('select(2, markOf("nameplate10"):GetPoint(1)) == PLATES.nameplate10.UnitFrame.healthBar'),
      "…a nameplate with no name: left of its health bar")

# 1b) right in front of its name's words, on their line (the name's box is the bar's width, its words in its middle);
# WatchX's own marks, not a game icon
ex('fire("NAME_PLATE_UNIT_REMOVED", "nameplate3"); PLATES.nameplate3.UnitFrame.name:SetText("Riverpaw Archer"); fire("NAME_PLATE_UNIT_ADDED", "nameplate3")')
p = ev('{ markOf("nameplate3"):GetPoint(1) }')
check(p[1] == "RIGHT" and p[3] == "CENTER" and abs(p[4] - (-(15 * 6) / 2 - 3)) < 0.01 and p[5] == 0,
      "its name's words in the middle: right in front of them, on their line – " + str(list(p.values())[2:]))
check("WatchX\\Media\\Icons\\ranged" in str(ev('markOf("nameplate3").icon:GetTexture()')), "…WatchX's own mark (an amber sight), not a game icon")
check("WatchX\\Media\\Icons\\caster" in str(ev('markOf("nameplate2").icon:GetTexture()')), "…a caster's: WatchX's violet spark")
ex('local n = PLATES.nameplate3.UnitFrame.name; n.GetJustifyH = function() return "LEFT" end; NS.MobRange.Show("nameplate3")')
p = ev('{ markOf("nameplate3"):GetPoint(1) }')
check(p[1] == "RIGHT" and p[3] == "LEFT", "…its words from the left: before the box's left edge")
ex('local n = PLATES.nameplate3.UnitFrame.name; n.GetJustifyH = nil; n:SetText("Riverpaw Archer of the Very Long Name"); NS.MobRange.Show("nameplate3")')
p = ev('{ markOf("nameplate3"):GetPoint(1) }')
check(p[3] == "CENTER" and abs(p[4] - (-100 / 2 - 3)) < 0.01, "…a name wider than its box (cut by the game): before the box")
ex('local n = PLATES.nameplate3.UnitFrame.name; n.GetStringWidth = function() return HID end; NS.MobRange.Show("nameplate3")')
p = ev('{ markOf("nameplate3"):GetPoint(1) }')
check(p[3] == "LEFT", "…its width hidden by the game: before the box's left edge")
ex('local n = PLATES.nameplate3.UnitFrame.name; n.GetStringWidth = nil; n:SetText("Riverpaw Archer"); NS.MobRange.Show("nameplate3")')

# 2) seen with a cast bar: a Shoot – a bow; a Fireball – a bolt; kept for its kind (another of them: marked at once)
ex('fire("UNIT_SPELLCAST_START", "nameplate1", "Cast-3-1-0-7-6660-0001", 6660)')
check(mark("nameplate1") == "bow", "a Defias Pathstalker seen casting Shoot: a bow at once")
check(mark("nameplate9") == "none", "(another one already up: when its nameplate comes again)")
add("nameplate9")
check(mark("nameplate9") == "bow", "…another of its kind: a bow too (kept by its NPC ID)")
check(ev('NS.db.mobRanged[100]') == "bow", "…kept for all your characters")
# the spell hidden: read from the cast's GUID
ex('SECRET[133] = true; fire("UNIT_SPELLCAST_START", "nameplate8", "Cast-3-1-0-7-133-0002", 133); SECRET[133] = nil')
check(mark("nameplate8") == "cast", "a Murloc Forager seen casting a Fireball (the spell hidden, read from the cast): a bolt")

# 2b) in a fight the game hides who a mob is (its GUID, name, class – even that it's no player): its cast still learned,
# by what its nameplate said as it came – and marked
add("nameplate11")
check(mark("nameplate11") == "none", "(a Dunemaul Enforcer: melee by its name)")
ex('UNITS.nameplate11.hidden = true; fire("UNIT_SPELLCAST_START", "nameplate11", "Cast-3-1-0-7-133-0011", 133)')
check(ev('NS.db.mobRanged[1100]') == "cast" and mark("nameplate11") == "cast",
      "in a fight, who it is hidden: its Fireball still learned (by its nameplate) – a bolt (%s)" % mark("nameplate11"))
ex('UNITS.nameplate11.hidden = nil')

# 2c) a beast's cast the game hides (in a fight: the spell and the cast's GUID both hidden): nothing learned, no mark
# (it was taken for a shot – every Diemetradon a bow); a roar on itself, a bite with a cast bar: no mark; a buff at
# its side: no mark
add("nameplate12", "nameplate13", "nameplate14")
ex('SECRET[5781] = true; SECRET["Cast-3-1-0-7-5781-0012"] = true; fire("UNIT_SPELLCAST_START", "nameplate12", "Cast-3-1-0-7-5781-0012", 5781)')
check(mark("nameplate12") == "none" and ev('NS.db.mobRanged[9163]') is None, "a Diemetradon's cast, hidden by the game: nothing learned, no mark (%s)" % mark("nameplate12"))
ex('SECRET[5781] = nil; SECRET["Cast-3-1-0-7-5781-0012"] = nil; fire("UNIT_SPELLCAST_START", "nameplate12", "Cast-3-1-0-7-5781-0013", 5781)')
check(mark("nameplate12") == "none" and ev('NS.db.mobRanged[9163]') is None, "…its Threatening Growl seen (on itself): no mark")
ex('fire("UNIT_SPELLCAST_START", "nameplate13", "Cast-3-1-0-7-3604-0014", 3604)')
check(mark("nameplate13") == "none", "a panther's Tendon Rip with a cast bar (at arm's length): no mark")
ex('fire("UNIT_SPELLCAST_START", "nameplate14", "Cast-3-1-0-7-6742-0015", 6742)')
check(mark("nameplate14") == "none", "a Berserker's Bloodlust on a friend (a buff, not at you): no mark")
# learned the old way (a Diemetradon a bow): forgotten once, as you log in with this version
ex('NS.db.mobRangedV = nil; NS.db.mobRanged = { [9163] = "bow" }; fire("NAME_PLATE_UNIT_ADDED", "nameplate12")')
check(mark("nameplate12") == "none" and ev('NS.db.mobRangedV') == 2 and ev('NS.db.mobRanged[9163]') is None, "learned before (a Diemetradon a bow): forgotten once")
ex('NS.db.mobRanged[100] = "bow"; NS.db.mobRanged[1100] = "cast"; NS.MobRange.Refresh()')
check(ev('NS.db.mobRanged[100]') == "bow", "…once only: learned since, kept")

# 3) a paladin mob's cast (a heal): no mark; an instant melee hit: no mark; an instant shot: a bow
ex('fire("UNIT_SPELLCAST_START", "nameplate7", "Cast-3-1-0-7-635-0003", 635)')
check(mark("nameplate7") == "none", "a paladin mob's Holy Light (at your side): no mark")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate6", "Cast-3-1-0-7-78-0004", 78)')
check(mark("nameplate6") == "none", "an instant Heroic Strike: no mark")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate6", "Cast-3-1-0-7-6660-0005", 6660)')
check(mark("nameplate6") == "bow", "an instant Shoot: a bow")

# 4) a player's cast: not looked at
ex('fire("UNIT_SPELLCAST_START", "nameplate4", "Cast-3-1-0-7-133-0006", 133)')
check(mark("nameplate4") == "none" and ev('NS.db.mobRanged["Gankalot"]') is None, "a player's cast: not looked at")

# 5) a nameplate gone, its plate used for a player: no mark left over
ex('fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")')
check(mark("nameplate3") == "none", "a nameplate gone: its mark gone")

# 6) off: every mark gone, nothing learned; on: back
ex('NS.MobRange.Set(false)')
check(all(mark("nameplate%d" % i) == "none" for i in range(1, 11)), "off: every mark gone")
ex('fire("UNIT_SPELLCAST_START", "nameplate2", "Cast-3-1-0-7-133-0007", 133)')
check(ev('NS.db.mobRanged[200]') is None, "…and nothing learned")
ex('NS.MobRange.Set(true)')
check(mark("nameplate2") == "cast" and mark("nameplate1") == "bow", "on: the marks back")

# 7) a battleground: the casts not listened to
ex('IsInInstance = function() return true, "pvp" end; fire("PLAYER_ENTERING_WORLD", false, false)')
ex('fire("UNIT_SPELLCAST_START", "nameplate8", "Cast-3-1-0-7-6660-0008", 6660); fire("UNIT_SPELLCAST_START", "nameplate6", "Cast-3-1-0-7-133-0009", 133)')
check(ev('NS.db.mobRanged[600]') == "bow", "(learned before)")
ex('NS.db.mobRanged[600] = nil; fire("UNIT_SPELLCAST_START", "nameplate6", "Cast-3-1-0-7-133-0009", 133)')
check(ev('NS.db.mobRanged[600]') is None, "in a battleground: the casts not listened to")
ex('IsInInstance = function() return false, "none" end; fire("PLAYER_ENTERING_WORLD", false, false)')

# 8) /wx ranged: what they mean; forget
ex('CHATLINES = {}; SlashCmdList.WATCHX("ranged")')
check(ev('said("shoots or throws")') and ev('said("on")'), "/wx ranged: what the marks mean, on")
check(ev('said("This session WatchX saw")') and ev('said("new kinds.")'), "…and what this session saw (casts seen, kinds learned)")
ex('CHATLINES = {}; SlashCmdList.WATCHX("ranged forget")')
check(ev('said("WatchX forgot")') and ev('next(NS.db.mobRanged) == nil'), "/wx ranged forget: what was learned, gone")
check(mark("nameplate1") == "none" and mark("nameplate2") == "cast", "…the learned marks gone, the kind's and name's kept")
ex('SlashCmdList.WATCHX("ranged off")')
check(ev('NS.db.mobRange') is False and mark("nameplate2") == "none", "/wx ranged off")
ex('SlashCmdList.WATCHX("ranged on")')

# your target changed: only its mark (and the last one's) put in front of its name again – not every plate's
ex(r'''
SHOWN = {}
local oS = NS.MobRange.Show
NS.MobRange.Show = function(u) SHOWN[#SHOWN + 1] = u return oS(u) end
local oG = C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" then return PLATES.nameplate2 end return oG(u) end
fire("PLAYER_TARGET_CHANGED")
FIRSTN = #SHOWN; SHOWN = {}
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" then return PLATES.nameplate3 end return oG(u) end
fire("PLAYER_TARGET_CHANGED")
C_NamePlate.GetNamePlateForUnit = oG; NS.MobRange.Show = oS
TWO = table.concat(SHOWN, ",")
''')
check(ev('FIRSTN') <= 2 and ev('TWO') == "nameplate2,nameplate3", "your target changed: the last one's mark and the new one's again, not all (%s; %s)" % (ev('FIRSTN'), ev('TWO')))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
serrs = list(ev('SAFEERRS').values()) if ev('SAFEERRS') else []
check(len(serrs) == 0, "no errors caught by WatchX " + (str(serrs[0])[:300] if serrs else ""))
# 9) placed in Settings > Nameplates (a group there): dragged – from the health bar, as big as you made it, on every
# nameplate at once; back to normal – before its name again
ex('NS.MobRange.Set(true); NS.MobRange.Show("nameplate3")')
check(ev('NS.PlateLayout.Get("ranged") ~= nil and NS.PlateLayout.Get("ranged").s') == 15 and ev('select(2, markOf("nameplate3"):GetPoint(1)) == PLATES.nameplate3.UnitFrame.name'),
      "a group of its own in Settings > Nameplates: not moved – before its name, as it was")
ex('NS.PlateLayout.Set("ranged", { p = "TOPRIGHT", x = -20, y = 9, s = 22, g = "c", m = true })')
p = ev('{ markOf("nameplate3"):GetPoint(1) }')
check(p[1] == "CENTER" and ev('select(2, markOf("nameplate3"):GetPoint(1)) == PLATES.nameplate3.UnitFrame.healthBar') and p[3] == "TOPRIGHT"
      and p[4] == -20 and p[5] == 9 and ev('markOf("nameplate3"):GetWidth()') == 22, "dragged there: from the health bar, its size – " + str(list(p.values())[2:]))
check(ev('select(2, markOf("nameplate2"):GetPoint(1)) == PLATES.nameplate2.UnitFrame.healthBar'), "…every nameplate at once")
ex('NS.PlateLayout.Set("ranged", nil)')
check(ev('select(2, markOf("nameplate3"):GetPoint(1)) == PLATES.nameplate3.UnitFrame.name') and ev('markOf("nameplate3"):GetWidth()') == 15,
      "back to normal: before its name again, 15")
# "Test on your target": a caster's mark on it too
ex('NS.PlateDemoFor = function(u) return u == "nameplate1" and {} or nil end; NS.MobRange.Show("nameplate1")')
check(mark("nameplate1") == "cast", "Test on your target: a mark on it too, where you've put it")
ex('NS.PlateDemoFor = function() return nil end; NS.MobRange.Show("nameplate1")')
print("ranged mobs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
