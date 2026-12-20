# Rebuff icons in a battleground, a buff from a friend: the game hides your buffs from addons the whole game there,
# a friend's too (another mage's Arcane Intellect at the start: its icon asked for it, seen in game), and locks its
# answer away. So over each icon asking for a buff there, one of the game's aura containers on you, its group told the
# spell IDs of that line's buffs (every rank, the group version, the ones seen on you before): when one is on you the
# game draws it there, grey with its time, over the pulsing icon. Not out in the world, not over a weapon's icon.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
UnitClass = function(u) return "Mage", "MAGE" end
KNOWN = { ["Ice Armor"] = 101, ["Arcane Intellect"] = 103 }
IDS = { [101] = "Ice Armor", [103] = "Arcane Intellect", [1459] = "Arcane Intellect", [27126] = "Arcane Intellect",
    [23028] = "Arcane Brilliance", [10157] = "Holy Light" }   -- (10157: another spell under that number here)
C_Spell.GetSpellInfo = function(n) if KNOWN[n] then return { name = n, iconID = KNOWN[n], spellID = KNOWN[n] } end end
C_Spell.GetSpellTexture = function(n) return KNOWN[n] end
C_Spell.GetSpellName = function(id) return IDS[id] end
GetSpellInfo = function(n) if KNOWN[n] then return n end return IDS[n] end
HIDDEN = false
C_Secrets = C_Secrets or {}
C_Secrets.ShouldAurasBeSecret = function() return HIDDEN end
C_Secrets.GetSpellAuraSecrecy = function() return 2 end
INSIDE = "none"
IsInInstance = function() return INSIDE ~= "none", INSIDE end
DEAD = false
UnitIsDeadOrGhost = function(u) return u == "player" and DEAD end
INST = 0
function A(name, id) INST = INST + 1; return { name = name, spellId = id or KNOWN[name] or 1, auraInstanceID = INST, expirationTime = T + 1500, duration = 1800, applications = 0 } end
function VIS(b) while b do if not b:IsShown() then return false end b = b:GetParent() end return true end
function ICONS() local t = {} for _, b in ipairs(WatchXRebuff and WatchXRebuff.icons or {}) do if VIS(b) then t[#t + 1] = b end end return t end
function shown() local t = {} for _, b in ipairs(ICONS()) do t[#t + 1] = b.line end return table.concat(t, ",") end
function ICON(line) for _, b in ipairs(ICONS()) do if b.line == line then return b end end end
function CAST(id, to, n) local g = "Cast-3-1-0-1-" .. id .. "-000" .. n
  fire("UNIT_SPELLCAST_SENT", "player", to, g, id); fire("UNIT_SPELLCAST_SUCCEEDED", "player", g, id) end
-- the game's AuraContainer
AnchorUtil = { FlowLayoutAxis = { Horizontal = 1, Vertical = 2 }, FlowDirection = { Left = 1, Right = 2, Up = 3, Down = 4 } }
C_AddOns = C_AddOns or {}
C_AddOns.LoadAddOn = function(n) return true end
methods.SetDesaturated = function(self, on) self.desat = on end
local oCF = CreateFrame
CreateFrame = function(kind, name, parent, tmpl)
    local f = oCF(kind, name, parent, tmpl)
    if kind == "AuraContainer" then
        f.gs = {}
        f.SetUnit = function(self, u) self.unit = u end
        local oShow = f.Show
        f.Show = function(self) self.shows = (self.shows or 0) + 1; oShow(self) end
        f.SetAuraProcessingPolicy = function() end
        f.SetEnabled = function(self, on) self.on = on end
        f.AddAuraGroup = function(self, key, filter, o)
            local g = { key = key, filter = filter, ids = o.candidateFilters.includeSpellIDs, max = o.maxFrameCount, enabled = true, shownWhenAdded = self:IsShown() }
            self.gs[key] = g; self.g = g
            local b = oCF("Button", nil, self)
            b.SetIcon = function(_, tex) b.gotIcon = tex end
            b.SetDurationText = function(_, fs) b.gotTime = fs end
            g.b = b
            o.initializeFrame(b)
        end
        f.SetAuraGroupEnabled = function(self, key, on) self.gs[key].enabled = on end
        f.SetAuraGroupCandidateFilters = function(self, key, cf) self.gs[key].ids = cf.includeSpellIDs end
        f.SetAuraGroupLayout = function(self, key, l) self.gs[key].layout = l end
        f.SetFlowLayoutAxis = function() end
        f.SetFlowLayoutAnchorPoint = function() end
        f.SetFlowLayoutGrowthDirection = function() end
    end
    return f
end
NS.AddRebuff("Ice Armor"); NS.AddRebuff("Arcane Intellect")
''')

# 1) out in the world: another mage's Arcane Intellect (a higher rank) seen on you, its spell ID learnt
ex('AURAS = { A("Arcane Intellect", 27126), A("Ice Armor") }; tick(1, 0.5)')
check(ev('shown()') == "", "out in the world, both up: no icons")
check(ev('NS.db.rebuffIds and NS.db.rebuffIds["arcane intellect"] and NS.db.rebuffIds["arcane intellect"][27126] == true'),
      "the rank on you learnt (27126)")
# missing out in the world: an icon, no cover
ex('AURAS = {}; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 1, 2 } }); NS.auraGen = (NS.auraGen or 0) + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "missing out in the world: both icons")
check(ev('not ICON("Arcane Intellect").wxCover'), "…without the game's cover (WatchX reads your buffs there)")

# 2) a battleground, after a death: both icons, each with the game's cover
ex('INSIDE = "pvp"; HIDDEN = true; AURAS = { A("Preparation") }; fire("PLAYER_ENTERING_WORLD")')
ex('DEAD = true; fire("PLAYER_DEAD"); tick(1, 0.5); DEAD = false; fire("PLAYER_ALIVE"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Ice Armor,Arcane Intellect", "in a battleground after a death: both icons")
c = 'ICON("Arcane Intellect").wxCover'
check(ev(c + ' and ' + c + ':GetParent() == ICON("Arcane Intellect")') and ev(c + '.unit') == "player",
      "Arcane Intellect's icon has the game's container on you")
check(ev(c + '.g.filter') == "HELPFUL" and ev(c + '.g.max') == 1 and ev(c + '.g.enabled') == True and ev(c + ':GetAlpha()') == 1,
      "one of your buffs at most, on")
check(ev(c + '.g.ids[1459] and ' + c + '.g.ids[103] and ' + c + '.g.ids[27126] and true'),
      "told every rank of Arcane Intellect, yours and the one learnt")
check(ev(c + '.g.ids[23028] == true'), "and Arcane Brilliance (the same buff)")
check(ev(c + '.g.ids[10157] == nil'), "a number that's another spell here: left out")
check(ev(c + '.g.shownWhenAdded') == False and ev(c + ':IsShown()'), "built hidden, shown once its group is there (the game keeps its first read)")
check(ev(c + '.g.ids[101] == nil'), "not Ice Armor")
check(ev(c + ':GetFrameLevel() > ICON("Arcane Intellect").frame:GetFrameLevel()'), "over the icon and its edge")
x = c + '.g.b'
check(ev(x + '.wxBack ~= nil and ' + x + '.gotIcon == ' + x + '.wxIcon and ' + x + '.wxIcon.desat and ' + x + '.gotTime == ' + x + '.wxTime'),
      "the game's button: a black back, the buff's icon grey, its time")
check(ev('ICON("Ice Armor").wxCover and ICON("Ice Armor").wxCover.g.ids[101] == true'), "Ice Armor's icon: its own")
# /wx rebuff why there: the game's drawing over the icons, and the spell IDs it's asked for
ex('PRINTS = {}; NS.Print = function(m) PRINTS[#PRINTS + 1] = m end; SlashCmdList.WATCHX("rebuff why")')
why = "\n".join(str(ev('PRINTS[%d]' % i)) for i in range(1, int(ev('#PRINTS')) + 1))
check("draws the ones you have over their icons (2 set up, 0 failed)" in why, "/wx rebuff why: the game's covers set up")
check("spell IDs 103, 1459," in why and "23028" in why, "…and the spell IDs each line asks the game for")

# 3) Ice Armor cast: its icon goes, the cover that was over it now Arcane Intellect's or switched off
ex('N0 = WatchXRebuff.icons[1].wxCover.shows; CAST(101, "", 1); tick(1, 0.5)')
check(ev('WatchXRebuff.icons[1].wxCover.shows') > ev('N0'), "a cover told new spell IDs: shown again, so the game reads your buffs afresh")
check(ev('shown()') == "Arcane Intellect", "Ice Armor cast: only Arcane Intellect's icon")
check(ev('ICON("Arcane Intellect").wxCover.g.ids[1459] == true and ICON("Arcane Intellect").wxCover.g.ids[101] == nil'),
      "the icon now for Arcane Intellect: its cover told Arcane Intellect")
check(ev('WatchXRebuff.icons[2].wxCover.g.enabled') == False, "the icon put away: its cover off")

# 4) out of the battleground: covers off
ex('INSIDE = "none"; HIDDEN = false; AURAS = {}; fire("PLAYER_ENTERING_WORLD"); NS.auraGen = NS.auraGen + 1; tick(12, 0.5)')
check(ev('shown()') == "Arcane Intellect", "out again: Arcane Intellect still asked for (Ice Armor cast there)")
check(ev('ICON("Arcane Intellect").wxCover.g.enabled') == False and ev('ICON("Arcane Intellect").wxCover:GetAlpha()') == 0,
      "the game's covers off out in the world")

# a lock the game puts on a proc's picture: in the log once a session for each proc, not every 2 seconds
ex('NS.db.log = {}; for i = 1, 20 do NS.ProcLogOnce("art locked", "Fingers of Frost", "locked") NS.ProcLogOnce("art locked", "Clearcasting", "locked") end')
check(ev('#NS.db.log') == 2, "a proc's lock: in the log once, not every time (%s lines)" % ev('#NS.db.log'))

errs = errors(ev)
check(not errs, "no Lua errors " + "; ".join(errs[:3]))
if fails:
    print("rebuff game: FAILED", len(fails)); sys.exit(1)
print("rebuff game: ALL PASSED")
