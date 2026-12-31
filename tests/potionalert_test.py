# Potion alert (PotionAlert.lua): an enemy drinks Free Action: big mid-screen with who, and its sound. In a battleground
# the game hides it: the game plays WatchX's sound itself, and draws their short magic buffs on the nameplate.
import os, sys
from harness import load, errors, ROOT

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
LATER = NS.PlateBox.Later; NS.PlateBox.Later = function(_, fn) fn() end   -- (made at once here; one a frame: plateboxbg_test)
NS.db.nearby = true; NS.db.plateIcons = true
ENEMY = { nameplate1 = { "Gorm", "WARRIOR" }, target = { "Gorm", "WARRIOR" } }
local oN, oC, oE, oP, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitGUID
UnitName = function(u) if ENEMY[u] then return ENEMY[u][1], nil end return oN(u) end
UnitClass = function(u) if ENEMY[u] then return ENEMY[u][2], ENEMY[u][2] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil end
UnitIsEnemy = function(a, u) return ENEMY[u] ~= nil end
UnitGUID = function(u) if ENEMY[u] then return "Player-1-" .. ENEMY[u][1] end return oG(u) end
UnitLevel = function() return 60 end
SPELLS = { [6615] = "Free Action", [2379] = "Speed" }
C_Spell.GetSpellName = function(id) return SPELLS[id] end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
PLATE = CreateFrame("Frame", nil, UIParent); PLATE.namePlateUnitToken = "nameplate1"
C_NamePlate.GetNamePlateForUnit = function(u) if u == "nameplate1" then return PLATE elseif u == "nameplate2" then return PLATE2 end end
PLATE2 = CreateFrame("Frame", nil, UIParent)
C_NamePlate.GetNamePlates = function() return { PLATE } end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
C_Secrets = { GetSpellAuraSecrecy = function() return 2 end }
C_AddOns = C_AddOns or {}; C_AddOns.LoadAddOn = function() return true end
LIVE, SN = {}, 0
C_UnitAuras.AddAuraSound = function(_, i) SN = SN + 1; LIVE[SN] = i return SN end
C_UnitAuras.RemoveAuraSound = function(h) LIVE[h] = nil end
function SOUNDED(id) for _, x in pairs(LIVE) do if x.unitToken == "nameplate1" and x.spellID == id then return x.soundFileName end end end
local oCF = CreateFrame
oCF0 = oCF
CreateFrame = function(kind, name, parent, tmpl)
    local f = oCF(kind, name, parent, tmpl)
    if kind == "AuraContainer" then
        f.SetUnit = function(self, u) self.unit = u end
        f.SetEnabled = function() end
        f.AddAuraGroup = function(self, key, filter, o) if key:find("^wxshort") then self.fs = (self.fs or "") .. filter .. ";" self.max = self.max or {}; self.max[key] = o.maxFrameCount; self.filter, self.o, self.early = filter, o, self:IsShown() end end
        f.SetAuraGroupEnabled = function() end
        f.SetAuraGroupLayout = function(self, _, l) self.lay = l end
        f.SetAuraGroupMaxFrameCount = function(self, k, n) self.n = self.n or {}; self.n[k] = n end
        f.SetAuraGroupCandidateFilters = function(self, k, cf) self.cf = cf; self.cfs = self.cfs or {}; self.cfs[k] = cf end
    end
    return f
end
AuraUtil = AuraUtil or {}; AuraUtil.AuraFilters = { RaidInCombat = "RAID_IN_COMBAT", Raid = "RAID", Important = "IMPORTANT" }
C_Spell.IsSpellImportant = function(id) return id == 6615 end
function MINE() return NS.PotionAlerts.boxes[PLATE] end
SND = {}; NS.AlertSound = function(k) SND[#SND + 1] = k end
function POTS() local n = 0 for _, k in ipairs(SND) do if k == "potion" then n = n + 1 end end return n end
function cast(id) fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-1", id) end
function banner() return WatchXPotionAlert ~= nil and WatchXPotionAlert:IsShown() and WatchXPotionAlert.ban:IsShown() end
''')
ex('fire("PLAYER_ENTERING_WORLD"); tick(1.5); fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); tick(0.2)')
ex('cast(2379); tick(0.1)')
check(not ev('banner()'), "Swiftness: not one of the important ones, no alert")
ex('cast(6615); tick(0.1)')
check(ev('banner()') and ev('WatchXPotionAlert.ban.title:GetText()') == "FREE ACTION", "Free Action: big mid-screen")
check("Gorm" in ev('WatchXPotionAlert.ban.who:GetText()') and ev('POTS()') == 1, "…who drank it, and one sound")
ex('NS.db.potionAlert = false; WatchXPotionAlert.ban:Hide(); tick(40, 1); cast(6615); tick(0.1)')
check(not ev('banner()'), "switched off: no alert")
ex('NS.db.potionAlert = nil')

# their short magic buffs on the nameplate, drawn by the game: in a battleground, where WatchX can't see the potions
check(ev('MINE() == nil or not MINE():IsShown()'), "out in the world: WatchX's own potion icons, not the game's too")
ex('INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
check(ev('MINE() ~= nil and MINE():IsShown() and MINE().unit') == "nameplate1" and not ev('MINE().early'), "an enemy's nameplate: the game's container on it, shown once it's set up")
check(ev('MINE().o.candidateFilters.maxDuration') == 16 and ev('MINE().o.candidateFilters.includeDispelTypes.Magic') and ev('MINE().o.candidateFilters.includeSpellIDs == nil'),
      "...magic buffs by their length (the game takes no spell IDs on an enemy)")
check(ev('MINE().fs') == "HELPFUL|!RAID_IN_COMBAT|IMPORTANT;HELPFUL|!RAID_IN_COMBAT|!IMPORTANT;", "...only what the game marks as it marks the potions, no heals over time")
check(ev('NS.PotionAlerts.Filters()[1].secs') == 30 and ev('NS.PotionAlerts.Filters()[2].secs') == 16, "...each no longer than the longest you've ticked (Free Action 30, Freedom 16)")
ex('O1 = MINE(); NS.PickPotion("Free Action", false)')
check(ev('MINE() ~= O1 and #MINE().wxGroups == 1 and MINE().wxGroups[1][2]') == 16, "Free Action not ticked: its group gone, 16 s at most")
ex('NS.PlateLayout.SetWanted("Blessing of Freedom", false)')
check(ev('MINE().wxGroups[1][2]') == 6, "nor Freedom: Invulnerability's 6 s")
ex('NS.PlateLayout.SetWanted("Blessing of Freedom", true); NS.PickPotion("Free Action", true)')
# (a paladin's Freedom among the big buffs on them instead: PlateBox.lua, tested below. Not there: here)
ex('SHORTON = NS.PlateBox.ShortOn; NS.PlateBox.ShortOn = function() return false end')
ex('C0 = ENEMY.nameplate1[2]; ENEMY.nameplate1[1], ENEMY.nameplate1[2] = "Dark", "PALADIN"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('MINE():IsShown() and MINE().cfs.wxshort1.maxDuration') == 16 and ev('MINE().cfs.wxshort2.maxDuration') == 16 and ev('MINE().cf.includeDispelTypes.Magic'), "a paladin: not the seals (30 s)")
check(ev('MINE().n.wxshort2') == 2, "...two of the short ones, so Vengeance can't push Freedom out")
# the game hides the class in a battleground: the scoreboard's, by name, also when that comes in after the plate
ex('ENEMY.nameplate1[1], ENEMY.nameplate1[2] = "Uncle", nil; COMBAT = true; G1 = UnitGUID; UnitGUID = function() end; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('MINE().cfs.wxshort2.maxDuration') == 0, "class not known yet: no open group")
ex('NS.score.names.Uncle = "PALADIN"; fire("UPDATE_BATTLEFIELD_SCORE")')
check(ev('MINE():IsShown() and MINE().cfs.wxshort2.maxDuration') == 16, "...the scoreboard says a paladin: Freedom shows, in a fight too")
ex('ENEMY.nameplate1[1] = "Gorm"; ENEMY.nameplate1[2] = "WARRIOR"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); ENEMY.nameplate1[1], ENEMY.nameplate1[2] = "Uncle", nil; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('MINE().cfs.wxshort2.maxDuration') == 16 and ev('MINE().n.wxshort2') == 2, "...known by name from the start the next time")
ex('UnitGUID = G1; COMBAT = false; NS.PlateBox.ShortOn = SHORTON')
ex('ENEMY.nameplate1[1], ENEMY.nameplate1[2] = "Dark", "PALADIN"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('NS.PlateBox.On() and NS.PlateBox.ShortOn()') and ev('MINE().cfs.wxshort2.maxDuration') == 0 and ev('MINE().cfs.wxshort1.maxDuration') == 16,
      "a paladin's Freedom stands big among the buffs on them: not here as well")
ex('ENEMY.nameplate1[1], ENEMY.nameplate1[2] = "Hend", "PRIEST"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('MINE().cfs.wxshort2.maxDuration') == 0 and ev('MINE().cfs.wxshort1.maxDuration') == 30, "a priest: only what the game marks as Free Action, not every short magic buff")
check(ev('MINE().max.wxshort1') == 3 and ev('MINE().max.wxshort2') == 1, "...an open group shows one at most")
ex('ENEMY.nameplate1[1], ENEMY.nameplate1[2] = "Gorm", C0; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('MINE():IsShown() and MINE().cfs.wxshort1.maxDuration') == 30, "someone else on that plate: 30 s again")
check(ev('select(2, MINE():GetPoint()) == PLATE and MINE():GetPoint()') == "BOTTOM" and abs(ev('(function() local L, PL = NS.PlateLayout.Get("pots"), NS.PlateLayout; local _, py = PL.PointXY(L.p) return select(5, MINE():GetPoint()) * MINE():GetScale() - (py - PL.BAR_TOP - PL.BAR_H / 2 + L.y - L.s / 2) end)()')) < 0.01, "...on the plate where the potions go")
check(ev('math.floor(MINE():GetScale() * NS.PlateBox.BASE + 0.5)') == 24 and ev('#NS.PotionAlerts.spares') == 6, "...its size, and six more ready for a fight")
check(ev('MINE().lay.elementSpacing') == 4, "...side by side")
# a button as the game makes it: no size of its own, what's on it settled there and then
ex(r'''
function button(c) local b = oCF0("Button", nil, c); b:SetSize(0, 0)
  b.SetIcon = function(self, t) self.gi = t end; b.SetDurationCooldown = function(self, cd) self.gc = cd end
  b.SetCasterName = function(self, t, o) self.gw, self.go = t, o end; b.SetSpellName = function(self, t) self.gs = t end
  c.o.initializeFrame(b) return b end
B1 = button(MINE())''')
check(ev('B1:GetWidth()') == ev('NS.PlateBox.BASE') and ev('B1.gi ~= nil and B1.gc ~= nil'), "...each button has a size, an icon and its time left")
check(ev('B1.gw == nil and B1.gs == nil'), "...no names: the plate says whose it is")
ex('OLDBOX = MINE(); NS.db.potionWho = true; NS.PotionAlerts.Changed(); B2 = button(MINE())')
check(ev('MINE() ~= OLDBOX and not OLDBOX:IsShown() and MINE():IsShown()') and ev('B2.gw ~= nil and B2.go.useClassColors and B2.gi ~= nil'), "Who used it on: made anew, the game writes the name in class colour")
ex('NS.db.potionWho = nil; NS.PotionAlerts.Changed()')
ex('G0 = ENEMY.nameplate1; ENEMY.nameplate1 = nil; COMBAT = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(not ev('MINE():IsShown()'), "the plate on someone else: gone, in a fight too")
ex('ENEMY.nameplate1 = G0; ENEMY.nameplate2 = G0; fire("NAME_PLATE_UNIT_ADDED", "nameplate2")')
check(ev('NS.PotionAlerts.boxes[PLATE2] ~= nil and NS.PotionAlerts.boxes[PLATE2].unit') == "nameplate2" and ev('#NS.PotionAlerts.spares') == 5, "a new plate in a fight: a ready one moved onto it")
ex('COMBAT = false; ENEMY.nameplate2 = nil; NS.db.potionPlateSize = 60; fire("PLAYER_REGEN_ENABLED")')
check(ev('MINE():IsShown()') and ev('math.floor(MINE():GetScale() * NS.PlateBox.BASE + 0.5)') == 60, "a new size, after the fight")
ex('NS.db.potionPlate = false; NS.PotionAlerts.Changed()')
check(not ev('MINE():IsShown()'), "switched off: not shown")
ex('NS.db.potionPlate = nil')

# a battleground: the game's own sound for it
ex('INSIDE = "none"; fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
check(not ev('MINE():IsShown()'), "out of the battleground: gone")
check(ev('SOUNDED(6615) == nil'), "out of a battleground: none asked of the game")
ex('INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
check(ev('SOUNDED(6615)') == "Interface\\AddOns\\WatchX\\Media\\Sounds\\potion.ogg", "a battleground: the game plays WatchX's sound at Free Action (%s)" % ev('SOUNDED(6615)'))
check(ev('SOUNDED(2379) == nil') and "defensive" in str(ev('SOUNDED(642)')), "…not at Swiftness, the big defensives keep theirs")
ex('NS.db.plateIcons = false; NS.PlateBox.Changed(); tick(0.1)')
check(ev('SOUNDED(6615) ~= nil and SOUNDED(642) == nil'), "nameplate icons off: the potions' sound stays")
ex('NS.db.potionAlert = false; NS.PotionAlerts.Changed(); tick(0.1)')
check(ev('SOUNDED(6615) ~= nil'), "the mid-screen alert off, the big icons on: the sound stays")
ex('NS.db.potionPlate = false; NS.db.grounding = false; NS.PotionAlerts.Changed(); tick(0.1)')
check(ev('next(LIVE) == nil'), "both off: no sound")
ex('NS.db.potionPlate = nil; NS.db.grounding = nil')
ex('NS.db.potionAlert = nil; INSIDE = "none"; fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
check(ev('next(LIVE) == nil'), "out again: none left")
check(os.path.exists(ROOT + "Media/Sounds/potion.ogg"), "the sound file is there")

# moved with Unlock bars
ex('ENEMY.target = nil; fire("PLAYER_TARGET_CHANGED"); NS.StartMove(); tick(0.3, 0.1)')
check(ev('banner()'), "Unlock bars: shown to move")
ex('NS.StopMove(); tick(0.3, 0.1)')
check(not ev('WatchXPotionAlert:IsShown()'), "…gone when locked")
ex('SlashCmdList.WATCHX("fap")')
check(ev('banner()'), "/wx fap: a test")
e = errors(ev)
check(not e, "no Lua errors " + str(e[:3]))
print("potionalert:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
