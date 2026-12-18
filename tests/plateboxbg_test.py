# Buffs on them in battlegrounds (PlateBox.lua): there the game hides enemy players' buffs from addons, so each
# nameplate gets one of the game's AuraContainers, its aura group told the spell IDs of the buffs you follow – the
# game draws them. An enemy player's plate shows it, a friend's or a mob's doesn't; made out of a fight only (a plate
# from a fight gets one after it); a buff ticked off leaves the group; out of a battleground the groups are off.
# WatchX's own buff icons leave the buffs to the game's there. Spell IDs seen on enemies elsewhere are learnt.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
NS.db.nearby = true; NS.db.plateIcons = true; NS.db.plateSize = 30
ENEMY = { nameplate1 = { "Gorm", "PALADIN" }, nameplate4 = { "Late", "MAGE" } }
FRIEND = { nameplate2 = { "Pal", "PRIEST" } }
MOB = { nameplate3 = true }
local oN, oC, oE, oP, oG = UnitName, UnitClass, UnitExists, UnitIsPlayer, UnitGUID
UnitName = function(u) local t = ENEMY[u] or FRIEND[u] if t then return t[1], nil end if MOB[u] then return "Wolf", nil end return oN(u) end
UnitClass = function(u) local t = ENEMY[u] or FRIEND[u] if t then return t[2], t[2] end return oC(u) end
UnitExists = function(u) return ENEMY[u] ~= nil or FRIEND[u] ~= nil or MOB[u] ~= nil or oE(u) end
UnitIsPlayer = function(u) return ENEMY[u] ~= nil or FRIEND[u] ~= nil or oP(u) end
UnitCanAttack = function(a, u) return ENEMY[u] ~= nil or MOB[u] ~= nil end
UnitIsEnemy = function(a, u) return ENEMY[u] ~= nil or MOB[u] ~= nil end
UnitGUID = function(u) local t = ENEMY[u] or FRIEND[u] if t then return "Player-1-" .. t[1] end return oG(u) end
UnitIsUnit = function(a, b) return a == b end
UnitLevel = function() return 60 end
SPELLS = { [1044] = "Blessing of Freedom", [99044] = "Blessing of Freedom", [642] = "Divine Shield",
    [1020] = "Holy Light",   -- (another spell under that number in this game)
    [11958] = "Ice Block", [45438] = "Ice Block" }
C_Spell.GetSpellName = function(id) return SPELLS[id] end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
PLATES, ORDER = {}, {}
local function Plate(u)
    if not (ENEMY[u] or FRIEND[u] or MOB[u]) then return nil end
    if not PLATES[u] then
        local p = CreateFrame("Frame", nil, UIParent)
        p.namePlateUnitToken = u
        p.UnitFrame = CreateFrame("Frame", nil, p); p.UnitFrame.healthBar = CreateFrame("StatusBar", nil, p.UnitFrame)
        PLATES[u] = p; ORDER[#ORDER + 1] = p
    end
    return PLATES[u]
end
C_NamePlate.GetNamePlateForUnit = function(u) return Plate(u) end
C_NamePlate.GetNamePlates = function() return ORDER end
-- the game's AuraContainer, as procs_test has it
C_Secrets = { GetSpellAuraSecrecy = function(id) if id == 2983 then return 0 end return 2 end }
AuraUtil = AuraUtil or {}
AuraUtil.AuraFilters = { Helpful = "HELPFUL", BigDefensive = "BIG_DEFENSIVE", ExternalDefensive = "EXTERNAL_DEFENSIVE", Important = "IMPORTANT" }
C_UnitAuras.AuraIsBigDefensive = function(id) return id == 642 or id == 45438 end
-- the game's aura sounds: what WatchX asked it to play, and for whom
LIVE, SN = {}, 0
C_UnitAuras.AddAuraSound = function(trig, info) SN = SN + 1; LIVE[SN] = { trig = trig, unit = info.unitToken, id = info.spellID, file = info.soundFileName, throttle = info.throttleSeconds }; return SN end
C_UnitAuras.RemoveAuraSound = function(h) LIVE[h] = nil end
function SOUNDED(u, id) for _, x in pairs(LIVE) do if x.unit == u and (id == nil or x.id == id) then return x end end end
function NLIVE() local n = 0 for _ in pairs(LIVE) do n = n + 1 end return n end
AnchorUtil = { FlowLayoutAxis = { Horizontal = 1, Vertical = 2 }, FlowDirection = { Left = 1, Right = 2, Up = 3, Down = 4 } }
LOADED = {}
C_AddOns = C_AddOns or {}
C_AddOns.LoadAddOn = function(n) LOADED[n] = true return true end
MADE = 0
local oCF = CreateFrame
CreateFrame = function(kind, name, parent, tmpl)
    local f = oCF(kind, name, parent, tmpl)
    if kind == "AuraContainer" then
        MADE = MADE + 1
        f.tmpl = tmpl
        f.SetUnit = function(self, u) self.unit = u end
        f.SetAuraProcessingPolicy = function(self, p) self.policy = p end
        f.SetEnabled = function(self, on) self.on = on end
        f.gs = {}
        f.AddAuraGroup = function(self, key, filter, o)
            local g = { key = key, filter = filter, ids = o.candidateFilters and o.candidateFilters.includeSpellIDs, max = o.maxFrameCount, enabled = true }
            self.gs[key] = g
            if key == "wxbuffs" then self.g = g end
            local b = oCF("Button", nil, self)
            b.SetIcon = function(_, tex) b.gotIcon = tex end
            b.SetDurationCooldown = function(_, cd) b.gotCd = cd end
            g.b = b
            o.initializeFrame(b)
        end
        f.SetAuraGroupEnabled = function(self, key, on) self.gs[key].enabled = on end
        f.SetAuraGroupCandidateFilters = function(self, key, cf) self.gs[key].ids = cf.includeSpellIDs end
        f.SetAuraGroupLayout = function(self, key, l) self.gs[key].layout = l end
        f.SetFlowLayoutAxis = function(self, a) self.axis = a end
        f.SetFlowLayoutAnchorPoint = function(self, p) self.anchor = p end
        f.SetFlowLayoutGrowthDirection = function(self, a, b) self.grow = a end
    end
    return f
end
local pe = NS.PaintPlateExtras; NS.PaintPlateExtras = function(f, u, ...) PF = PF or {}; PF[u] = f; return pe(f, u, ...) end
function aura(u, id, inst, dur)
    local now = GetTime()
    fire("UNIT_AURA", u, { addedAuras = { { name = SPELLS[id], spellId = id, isHelpful = true, auraInstanceID = inst,
        sourceUnit = u, duration = dur or 10, expirationTime = now + (dur or 10) } } })
end
function BOX(u) return PLATES[u] and NS.PlateBox.boxes[PLATES[u]] end
function IDS(u) local c = BOX(u) return c and c.g and c.g.ids or {} end
function B1() return PF.nameplate1 and PF.nameplate1.buffs and PF.nameplate1.buffs[1] end
''')

# 1) out of a battleground: nothing made, WatchX's own icons as always; a rank seen on an enemy is learnt
ex('fire("PLAYER_ENTERING_WORLD"); tick(1.5); fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); tick(0.2)')
check(ev('next(NS.PlateBox.boxes) == nil') and not ev('NS.PlateBox.On()'), "out of a battleground: no container made")
ex('aura("nameplate1", 99044, 70, 10); tick(0.2)')
check(ev('B1() ~= nil and B1():IsShown()'), "WatchX's own buff icon there, as always")
check(ev('NS.db.plateBuffIds and NS.db.plateBuffIds["Blessing of Freedom"] and NS.db.plateBuffIds["Blessing of Freedom"][99044] == true'),
      "a rank of Blessing of Freedom seen on an enemy: its spell ID learnt")
ex('fire("UNIT_AURA", "nameplate1", { removedAuraInstanceIDs = { 70 } }); tick(0.2)')

# 2) into a battleground: a container for each plate, bound to its unit
ex('INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); tick(0.2)')
check(ev('LOADED.Blizzard_AuraContainer == true'), "the game's aura container loaded")
check(ev('NS.PlateBox.On()'), "on in a battleground")
c1 = 'BOX("nameplate1")'
check(ev(c1 + ' and ' + c1 + '.tmpl == "CustomAuraContainerTemplate" and ' + c1 + ':GetParent() == PLATES.nameplate1'),
      "the enemy's plate has the game's container, a child of the plate")
check(ev(c1 + '.unit') == "nameplate1" and ev(c1 + '.on == true'), "bound to the plate's unit, switched on")
# on an enemy the game tests only its own sorts of buff where it hides them (not a spell ID): those groups first
check(ev(c1 + '.gs.wxbig and ' + c1 + '.gs.wxbig.filter') == "HELPFUL|BIG_DEFENSIVE" and ev(c1 + '.gs.wxbig.ids == nil'),
      "a group for the game's big defensives (Divine Shield, Ice Block …), no spell IDs")
check(ev(c1 + '.gs.wxext and ' + c1 + '.gs.wxext.filter') == "HELPFUL|!BIG_DEFENSIVE|EXTERNAL_DEFENSIVE", "one for external defensives, not twice")
check(ev(c1 + '.gs.wximp and ' + c1 + '.gs.wximp.filter') == "HELPFUL|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE|IMPORTANT", "one for what the game calls important")
check(ev(c1 + '.g.filter') == "HELPFUL|!BIG_DEFENSIVE|!EXTERNAL_DEFENSIVE|!IMPORTANT" and ev(c1 + '.g.max') == 4,
      "then the one by spell ID (the buffs you follow the game never hides), 4 at most")
check(ev('IDS("nameplate1")[642] == true and IDS("nameplate1")[1044] == true and IDS("nameplate1")[45438] == true'),
      "told the buffs you follow by spell ID (Divine Shield, Blessing of Freedom, Ice Block)")
check(ev('IDS("nameplate1")[99044] == true'), "the learnt rank too")
check(ev('IDS("nameplate1")[1020] == nil'), "a number that's another spell in this game: left out")
check(ev('IDS("nameplate1")[12042] == nil'), "a buff you don't follow (Arcane Power): left out")
check(ev(c1 + ':GetAlpha()') == 1, "an enemy player's plate: shown")
check(ev('BOX("nameplate2") and BOX("nameplate2"):GetAlpha()') == 0, "a friend's plate: not shown")
check(ev('BOX("nameplate3") and BOX("nameplate3"):GetAlpha()') == 0, "a mob's plate: not shown")
check(ev(c1 + '.g.b.wxEdge ~= nil and ' + c1 + '.g.b.gotIcon == ' + c1 + '.g.b.wxIcon and ' + c1 + '.g.b.gotCd ~= nil'),
      "a button the game puts up: WatchX's green edge, the game's icon and time in it")
check(ev(c1 + '.g.layout and ' + c1 + '.g.layout.elementWidth') == ev('NS.PlateLayout.Get("buffs").s'),
      "sized as Buffs on them in Settings > Nameplates")

# a sound the game plays itself when one of them gets a buff you follow (WatchX never sees it)
check(ev('SOUNDED("nameplate1", 642) ~= nil and SOUNDED("nameplate1", 1044) ~= nil and SOUNDED("nameplate1", 45438) ~= nil'),
      "the enemy's nameplate: the game told to play a sound for each buff you follow (Divine Shield, Freedom, Ice Block)")
x = 'SOUNDED("nameplate1", 642)'
check(ev(x + '.trig') == 0 and ev(x + '.file') == "Interface\\AddOns\\WatchX\\Media\\Sounds\\defensive.ogg" and ev(x + '.throttle') == 1,
      "…when it comes on them, WatchX's own sound, at most once a second")
check(ev('SOUNDED("nameplate1", 12042) == nil'), "…not for one you don't follow")
check(ev('SOUNDED("nameplate2") == nil and SOUNDED("nameplate3") == nil'), "a friend's or a mob's nameplate: no sounds")
import os
from harness import ROOT
check(os.path.exists(ROOT + "Media/Sounds/defensive.ogg"), "the sound file is there")

# 3) WatchX's own buff icons leave them to the game's there
ex('aura("nameplate1", 1044, 71, 10); tick(0.2)')
check(not ev('B1() and B1():IsShown()'), "WatchX's own buff icon not drawn as well")

# 4) a buff ticked off: left out of the group (out of a fight)
ex('NS.PlateLayout.SetWanted("Ice Block", false); tick(0.1)')
check(ev('IDS("nameplate1")[45438] == nil and IDS("nameplate1")[11958] == nil'), "Ice Block unticked: out of the group")
check(ev('IDS("nameplate1")[642] == true'), "the others stay")
check(ev('SOUNDED("nameplate1", 45438) == nil and SOUNDED("nameplate1", 642) ~= nil'), "…its sound gone too, the others kept")
ex('NS.db.plateBuffSound = false; NS.PlateBox.Changed(); tick(0.1)')
check(ev('NLIVE()') == 0, "the sound switched off: all gone")
ex('NS.db.plateBuffSound = nil; NS.PlateBox.Changed(); tick(0.1)')
check(ev('SOUNDED("nameplate1", 642) ~= nil'), "…on again: back")

# 5) a plate that comes in a fight: its container after it
ex('COMBAT = true; fire("PLAYER_REGEN_DISABLED"); fire("NAME_PLATE_UNIT_ADDED", "nameplate4"); tick(0.2)')
check(ev('BOX("nameplate4") == nil'), "a plate that comes in a fight: nothing made in it")
check(ev('SOUNDED("nameplate4", 642) ~= nil'), "…but its sounds at once (the game takes them in a fight here)")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.2)')
check(ev('BOX("nameplate4") and BOX("nameplate4").unit') == "nameplate4" and ev('BOX("nameplate4"):GetAlpha()') == 1,
      "after the fight: made, bound and shown")

# 6) a plate lent to someone else: in a fight hidden, after it bound to them
ex('PLATES.nameplate5 = PLATES.nameplate1; ENEMY.nameplate5 = { "Next", "WARRIOR" }')
ex('COMBAT = true; fire("NAME_PLATE_UNIT_ADDED", "nameplate5"); tick(0.1)')
check(ev(c1 + ':GetAlpha()') == 0 and ev(c1 + '.unit') == "nameplate1", "the plate on someone else in a fight: hidden, not rebound")
ex('PLATES.nameplate5.namePlateUnitToken = "nameplate5"; COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.1)')
check(ev(c1 + '.unit') == "nameplate5" and ev(c1 + ':GetAlpha()') == 1, "after the fight: bound to them, shown")

# a nameplate that comes on a friend: its sounds gone (a friend's bubble isn't news)
ex('FRIEND.nameplate4 = ENEMY.nameplate4; ENEMY.nameplate4 = nil; fire("NAME_PLATE_UNIT_ADDED", "nameplate4"); tick(0.1)')
check(ev('SOUNDED("nameplate4") == nil'), "the nameplate on a friend next: its sounds gone")
check(ev('SOUNDED("nameplate1", 642) ~= nil'), "…the enemies' kept")

# 7) out of the battleground again: the groups off, hidden; WatchX's own icons back
ex('INSIDE = "none"; fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
check(not ev('NS.PlateBox.On()'), "out of the battleground: off")
check(ev('NLIVE()') == 0, "…every sound taken back from the game")
check(ev(c1 + '.g.enabled') == False and ev(c1 + '.gs.wxbig.enabled') == False and ev(c1 + ':GetAlpha()') == 0, "its groups switched off, hidden")
ex('PLATES.nameplate5 = nil; ENEMY.nameplate5 = nil; fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); tick(0.1)')
check(ev(c1 + ':GetAlpha()') == 0, "a plate shown out of a battleground: still hidden")
ex('aura("nameplate1", 1044, 72, 10); tick(0.2)')
check(ev('B1() ~= nil and B1():IsShown()'), "WatchX's own buff icon back")

# 8) the switch off (Buffs on them): nothing in a battleground either
ex('NS.db.plateBuffs = false; INSIDE = "pvp"; fire("PLAYER_ENTERING_WORLD"); tick(1.5)')
check(not ev('NS.PlateBox.On()') and ev(c1 + '.g.enabled') == False and ev(c1 + '.gs.wximp.enabled') == False, "Buffs on them off: the game's groups off too")
ex('NS.db.plateBuffs = nil')

# 9) /wx plates check says so in a battleground
ex('fire("PLAYER_ENTERING_WORLD"); tick(1.5); OUT = {}; NS.Print = function(m) OUT[#OUT + 1] = tostring(m) end')
ex('if NS.PlateCheck then NS.PlateCheck("nameplate1") end')
said = ev('table.concat(OUT, " ")') or ""
check("draws their big defensives" in said, "/wx plates check: the game draws them here")
check("A sound plays when one of them gets a buff you follow" in said, "…and that a sound plays")
check("counts Divine Shield as big defensives" in said and "never hides Sprint" in said,
      "…which of the buffs you follow it counts as big defensives, and which it never hides")

errs = errors(ev)
check(not errs, "no Lua errors " + "; ".join(errs[:3]))
if fails:
    print("platebox bg: FAILED", len(fails)); sys.exit(1)
print("platebox bg: ALL PASSED")
