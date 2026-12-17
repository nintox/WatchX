# Performance in a fight: the work a battleground brings (40 plates, every unit's auras, the same aura on several
# tokens) done once, and only where it shows – checked by counting the work, not by timing it.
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
SPELLS = { [6615] = "Free Action" }
C_Spell.GetSpellName = function(id) return SPELLS[id] or ("Spell" .. id) end
C_Spell.GetSpellTexture = function(id) return 5000 + id end
PLATES = {}
C_NamePlate.GetNamePlateForUnit = function(u) if ENEMY[u] then PLATES[u] = PLATES[u] or CreateFrame("Frame", nil, UIParent) return PLATES[u] end end
fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
tick(0.5)
-- counters
N = { unit = 0, sweep = 0, timers = 0, safe = {}, combo = 0 }
local up, ups = NS.UpdatePlateUnit, NS.UpdatePlates
NS.UpdatePlateUnit = function(...) N.unit = N.unit + 1 return up(...) end
NS.UpdatePlates = function(...) N.sweep = N.sweep + 1 return ups(...) end
local after = C_Timer.After
C_Timer.After = function(...) N.timers = N.timers + 1 return after(...) end
local safe = NS.Safe
NS.Safe = function(label, ...) N.safe[label] = (N.safe[label] or 0) + 1 return safe(label, ...) end
local uc = NS.UpdateCombo
NS.UpdateCombo = function(...) N.combo = N.combo + 1 if uc then return uc(...) end end
function reset() N.unit, N.sweep, N.timers, N.safe, N.combo = 0, 0, 0, {}, 0 end
''')

# 1) a potion: the plate once – the same one again on every token: nothing more
ex('reset(); fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-1", 6615)')
check(ev('N.unit') == 1, "a potion drunk: his plate painted (%s)" % ev('N.unit'))
ex('reset(); for i = 1, 3 do fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate1", "Cast-1", 6615) end')
check(ev('N.unit') == 0 and ev('N.timers') == 0, "…the same one again on other tokens: no repaint, no timer (%s, %s)" % (ev('N.unit'), ev('N.timers')))

# 2) all the plates again: asked many times in one frame – done once
ex('reset(); for i = 1, 6 do NS.PlatesSoon() end')
check(ev('N.sweep') == 0, "plates again: not at once")
ex('tick(0.1)')
check(ev('N.sweep') == 1, "…once on the next frame for six asks (%s)" % ev('N.sweep'))

# 3) UNIT_AURA for a unit no one reads (a boss, an arena enemy, the pet): not even into ns.Safe
ex('reset(); fire("UNIT_AURA", "boss1", {}); fire("UNIT_AURA", "arena2", {}); fire("UNIT_AURA", "pet", {})')
check((ev('N.safe["nameplate icons"]') or 0) == 0, "auras of units no one reads: dropped at the door")
ex('reset(); fire("UNIT_AURA", "nameplate1", { addedAuras = {} })')
check((ev('N.safe["nameplate icons"]') or 0) == 1, "…a plate's: read")
ex('reset(); IsInRaid = function() return true end; fire("UNIT_AURA", "party2", { addedAuras = {} }); fire("UNIT_AURA", "raid7", { addedAuras = {} }); IsInRaid = function() return false end')
check((ev('N.safe["nameplate icons"]') or 0) == 1, "…in a raid the party's not again (they come as raidN too)")

# 4) combo points: anyone's plate coming or going – only your target's matters
ex('reset(); TGT = nil; UnitIsUnit = function(a, b) return a == b or (TGT and ((a == TGT and b == "target") or (b == TGT and a == "target"))) or false end')
ex('fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")')
check(ev('N.combo') == 0, "combo points: someone else's plate – nothing laid out (%s)" % ev('N.combo'))
ex('TGT = "nameplate1"; fire("NAME_PLATE_UNIT_ADDED", "nameplate1")')
check(ev('N.combo') == 1, "…your target's plate: laid out")

# 5) a fight: no eating, drinking or camping starts – your buffs not read for it (nothing of it shown); once after
ex('''NREAD = 0; local g = C_UnitAuras.GetAuraDataByIndex   -- (the eating timer's reads only: the shield's need them)
C_UnitAuras.GetAuraDataByIndex = function(...) local tb = debug.traceback(); if tb:find("'Scan'") and (tb:find("'Find'") or tb:find("EatingGain")) then NREAD = NREAD + 1 end return g(...) end''')
ex('COMBAT = true; fire("PLAYER_REGEN_DISABLED"); NREAD = 0; for i = 1, 5 do fire("UNIT_AURA", "player", {}) end; tick(0.5)')
eat_in = ev('NREAD')
ex('COMBAT = false; NREAD = 0; fire("PLAYER_REGEN_ENABLED"); tick(0.5)')
check(ev('NREAD') >= 1, "…after the fight: looked at once (%s reads)" % ev('NREAD'))
ex('COMBAT = true; NREAD = 0; G1 = NS.Resources and NS.Resources.Gain and NS.Resources.Gain()')
check(ev('NREAD') == 0, "…the health bar's food gain in a fight: nothing read")
ex('COMBAT = false')

# 6) a battleground with the Enemies list hidden there and nothing watched: the 40 plates not gone over each second
ex('''NPL = 0; local gp = C_NamePlate.GetNamePlates
C_NamePlate.GetNamePlates = function(...) NPL = NPL + 1 return gp(...) end
IsInInstance = function() return true, "pvp" end; NS.db.nearbyNoBG = true; NS.db.enemyPlayers = false; NS.db.friendlyPlayers = false''')
ex('NPL = 0; tick(3, 0.25)')
check(ev('NPL') == 0, "battleground, list hidden, nothing watched: the plates not scanned (%s)" % ev('NPL'))
# …a friendly rogue's plate there: their buffs not read for stealth
ex('''NBUFF = 0; C_UnitAuras.GetBuffDataByIndex = function() NBUFF = NBUFF + 1 return nil end
IsInInstance = function() return false, "none" end
ENEMY.nameplate3 = { "Ally", "ROGUE" }; local oc = UnitCanAttack; UnitCanAttack = function(a, u) return u ~= "nameplate3" and oc(a, u) end
NS.StealthScan("nameplate3")''')
check(ev('NBUFF') == 0, "a friendly rogue: their buffs not read for stealth")

# 7) a spell's name and its base cooldown asked of the game once
ex('''NNAME, NBASE = 0, 0; local gn = C_Spell.GetSpellName
C_Spell.GetSpellName = function(id) NNAME = NNAME + 1 return gn(id) end
C_Spell.GetSpellBaseCooldown = function(id) NBASE = NBASE + 1 return 120000 end
for i = 1, 5 do NS.SpellName(31224); NS.CooldownOf(31224, "Cloak of Shadows X") end''')
check(ev('NNAME') == 1 and ev('NBASE') == 1, "a spell's name and base cooldown: asked once for five (%s, %s)" % (ev('NNAME'), ev('NBASE')))

# 8) ns.Safe: no memory reading on every call (only after /wx mem reset)
ex('''NGC = 0; local cg = collectgarbage; collectgarbage = function(...) NGC = NGC + 1 return cg(...) end
for i = 1, 10 do NS.Safe("x", function() end) end''')
check(ev('NGC') == 0, "ns.Safe: no memory reading on each call (%s)" % ev('NGC'))
ex('SlashCmdList.WATCHX("mem reset"); NGC = 0; NS.Safe("x", function() end)')
check(ev('NGC') == 2, "…after /wx mem reset: measured")
ex('NS.cpu.mem = nil; collectgarbage = cg or collectgarbage')

# 9) the chat button: a battleground's roster changing doesn't count your unread whispers again
ex('''NUNREAD = 0; local un = NS.Whispers.Unread; NS.Whispers.Unread = function(...) NUNREAD = NUNREAD + 1 return un(...) end
for i = 1, 5 do fire("GROUP_ROSTER_UPDATE") end''')
check(ev('NUNREAD') == 0, "roster changes: unread not counted again (%s)" % ev('NUNREAD'))

# 10) marks on ranged mobs: nothing in a battleground
ex('''NMOB = 0; local ms = NS.MobRange.Show; NS.MobRange.Show = function(...) NMOB = NMOB + 1 return ms(...) end
IsInInstance = function() return true, "pvp" end; NS.db.mobRange = true; fire("PLAYER_ENTERING_WORLD", false, true)
fire("NAME_PLATE_UNIT_ADDED", "nameplate2"); fire("PLAYER_TARGET_CHANGED"); tick(0.2)
IsInInstance = function() return false, "none" end''')
check(ev('NMOB') == 0, "ranged mob marks in a battleground: nothing looked at (%s)" % ev('NMOB'))

# 11) range on action buttons: the buttons looked up once
ex('CreateFrame("CheckButton", "ActionButton1", UIParent); NS.ActionRange.list = nil')
check(ev('#NS.ActionRange.Buttons() == 1 and NS.ActionRange.Buttons() == NS.ActionRange.Buttons()'), "the action buttons: one list, kept")

# 12) procs off (and buff icons off): no 4-a-second look in a fight
ex('''NTICK = 0; local nt = C_Timer.NewTicker; C_Timer.NewTicker = function(d, f) if d == 0.25 then NTICK = NTICK + 1 end return nt(d, f) end
NS.db.procs = false; NS.db.procBuffs = false
COMBAT = true; fire("PLAYER_REGEN_DISABLED")''')
check(ev('NTICK') == 0, "procs and buff icons off: no look 4 times a second in a fight (%s)" % ev('NTICK'))
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED"); NS.db.procs = true; NTICK = 0; COMBAT = true; fire("PLAYER_REGEN_DISABLED"); COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('NTICK') >= 1, "…procs on: looked at in a fight")
# 13) an icon on a nameplate drawn again just as it was: not moved or coloured again (only when its place or look changes)
ex('''local PL = NS.PlateLayout
local b, bar = CreateFrame("Frame", nil, UIParent), CreateFrame("Frame", nil, UIParent)
NSP = 0; local sp = methods.SetPoint; methods.SetPoint = function(...) NSP = NSP + 1 return sp(...) end
local function Draw() PL.Effect(b, "buffs", PL.Place(b, "buffs", 1, 2, bar).s) end
Draw(); FIRST = NSP; NSP = 0
for i = 1, 5 do Draw() end; AGAIN = NSP; NSP = 0
NSP = 0; PL.Changed(); Draw(); MOVED = NSP
NSP = 0; Draw(); PL.Place(b, "buffs", 2, 2, bar); SECOND = NSP
methods.SetPoint = sp''')
check(ev('FIRST') > 0 and ev('AGAIN') == 0, "a plate icon drawn again as it was: not moved again (%s, then %s)" % (ev('FIRST'), ev('AGAIN')))
check(ev('MOVED') > 0 and ev('SECOND') > 0, "…moved when its place changes (%s, %s)" % (ev('MOVED'), ev('SECOND')))
# 14) your bags' cooldowns changing several times at once (every spell you cast): Gear's buttons painted once
ex('''NPAINT = 0; local gp = NS.Gear.Paint; NS.Gear.Paint = function(...) NPAINT = NPAINT + 1 return gp(...) end
NS.db.gearOn = true; for i = 1, 4 do fire("BAG_UPDATE_COOLDOWN") end; BEFORE = NPAINT; tick(0.1); NS.Gear.Paint = gp''')
check(ev('BEFORE') == 0 and ev('NPAINT') == 1, "bag cooldowns changing 4 times at once: Gear painted once (%s, %s)" % (ev('BEFORE'), ev('NPAINT')))
# 15) an enemy noted many times in one second (his plate, his auras, his casts): looked up once
ex('''UnitIsDead = UnitIsDead or function() return false end; tick(2); NREC = 0; local er = NS.EnemyRecord; NS.EnemyRecord = function(...) NREC = NREC + 1 return er(...) end
for i = 1, 4 do fire("NAME_PLATE_UNIT_ADDED", "nameplate1") end; ONCE = NREC
tick(1.1); fire("NAME_PLATE_UNIT_ADDED", "nameplate1"); NEXT = NREC; NS.EnemyRecord = er''')
check(ev('ONCE') == 1, "an enemy seen 4 times in a second: his record looked up once (%s)" % ev('ONCE'))
check(ev('NEXT') == 2, "…again the next second (%s)" % ev('NEXT'))
# 16) at max level: the game's XP bar left alone (nothing drawn on it, not looked for every second)
ex('''UnitLevel = function() return 60 end
XPB = CreateFrame("Frame", nil, UIParent); XPB.StatusBar = CreateFrame("StatusBar", nil, XPB); XPB.ExhaustionTick = CreateFrame("Frame", nil, XPB)
XPB.StatusBar.GetWidth = function() return 500 end; XPB.StatusBar.IsVisible = function() return true end
StatusTrackingBarManager = { barContainers = { { bars = { [4] = XPB } } } }
tick(3, 0.5)''')
check(ev('XPB.StatusBar:GetScript("OnEnter") == nil'), "max level: nothing hung on the game's XP bar")
ex('StatusTrackingBarManager = nil; UnitLevel = function() return 40 end')
# 17) item info arriving in a burst (an auction house page), none of it yours: Gear's bags not read at all
ex('''NSCAN = 0; local gs = NS.Gear.Scan; NS.Gear.Scan = function(...) NSCAN = NSCAN + 1 return gs(...) end
NS.db.gearOn = true; for i = 1, 50 do fire("GET_ITEM_INFO_RECEIVED", 1000 + i, true) end; SCAN0 = NSCAN; tick(0.5, 0.1)
NS.Gear.Scan = gs''')
check(ev('SCAN0') == 0 and ev('NSCAN') == 0, "50 items' info at once, none yours: the bags not read (%s, %s)" % (ev('SCAN0'), ev('NSCAN')))
print("    (eating reads in a fight: %s)" % eat_in)
check(eat_in == 0, "a fight: no buff reads for eating with nothing of it shown")

# 18) the game's news of your auras: read once, though three parts of WatchX are handed it
ex(r'''NS.AuraNews("player", { addedAuras = { { spellId = 12536, auraInstanceID = 4242, expirationTime = GetTime() + 15 } } })
NS.db.shieldBar = true; NS.db.procs = true
NGET = 0; local g = C_UnitAuras.GetAuraDataByAuraInstanceID
C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, inst) if inst == 4242 then if debug.traceback():find("AuraNews.lua") then NGET = NGET + 1 end return { spellId = 12536, auraInstanceID = 4242, expirationTime = GetTime() + 15 } end if g then return g(u, inst) end end
fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 4242 } })
C_UnitAuras.GetAuraDataByAuraInstanceID = g''')
check(ev('NGET') == 1, "your auras' news: read once, not once for each part handed it (%s)" % ev('NGET'))
errs = errors(ev)
check(not errs, "no Lua errors " + str(errs))
print("perf:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
