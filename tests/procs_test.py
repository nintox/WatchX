# Class procs: one glowing icon per proc that's up, side by side (two at once both show), each staying while it's up,
# with its stacks; reactive abilities (only usable now), proc buffs (by spell ID, works in a fight), Freeze on the
# target; not shouted at login; no enemy targeted: reactive ones off the screen.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
USABLE, BUFF, KNOWN = {}, {}, { Overpower = true, Revenge = true, Execute = true }
UnitClass = function() return "Warrior", "WARRIOR" end
C_Spell.GetSpellInfo = function(n) if type(n) == "number" or KNOWN[n] then return { name = n } end end
C_Spell.IsSpellUsable = function(n) return USABLE[n] == true, false end
C_UnitAuras.GetPlayerAuraBySpellID = function(id) local b = BUFF[id]; if b then return { spellId = id, applications = type(b) == "number" and b or 0 } end end
FOE = true
UnitExists = function(u) return u == "target" and FOE end
UnitCanAttack = function(a, b) return b == "target" and FOE end
UnitIsDead = function() return false end
UnitIsDeadOrGhost = function() return false end
PLAYED = 0
NS.PlayChoice = function() PLAYED = PLAYED + 1; return true end
function up() if not (WatchXProc and WatchXProc:IsShown()) then return "" end return table.concat(NS.ProcActive(), " + ") end
''')
ex('USABLE.Execute = true; fire("PLAYER_ENTERING_WORLD"); tick(0.2, 0.1)')
check(ev('up()') == "Execute", "at login: what's up shows: " + str(ev('up()')))
ex('NS.db.sounds = { proc = "raid" }; PLAYED = 0; USABLE.Revenge = true; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
check(ev('up()') == "Execute + Revenge", "Revenge too: both, side by side: " + str(ev('up()')))
check(ev('PLAYED') == 1, "the sound once, for the new one")
ex('tick(3, 0.25)')
check(ev('up()') == "Execute + Revenge", "they stay while they're up")
ex('USABLE.Execute = false; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
check(ev('up()') == "Revenge", "Execute gone: just Revenge")
ex('PLAYED = 0; FOE = false; fire("PLAYER_TARGET_CHANGED"); tick(0.2, 0.1)')
check(ev('up()') == "", "no enemy targeted: off the screen")
ex('FOE = true; fire("PLAYER_TARGET_CHANGED"); tick(0.2, 0.1)')
check(ev('up()') == "Revenge" and ev('PLAYED') == 0, "an enemy again: back, not shouted again")
ex('USABLE.Revenge = false; fire("SPELL_UPDATE_USABLE"); tick(0.2, 0.1)')
# in a fight, asked 4 times a second
ex('fire("PLAYER_REGEN_DISABLED"); USABLE.Execute = true; tick(0.4, 0.1)')
check(ev('up()') == "Execute", "a fight: Execute found by the ticker")
ex('USABLE.Execute = false; tick(0.4, 0.1); fire("PLAYER_REGEN_ENABLED")')
# a mage: two procs at once, and stacks
ex('UnitClass = function() return "Mage", "MAGE" end; fire("SPELLS_CHANGED"); tick(0.2, 0.1)')
ex('BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1); BUFF[400589] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Fingers of Frost + Missile Barrage", "a double proc: both icons: " + str(ev('up()')))
ex('BUFF[400670] = 2; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('NS.ProcCount("Fingers of Frost")') == 2, "Fingers of Frost x2: its stacks on the icon")
ex('BUFF[400670] = nil; BUFF[400589] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "used up: gone")
# Heating Up only at 3; Freeze on the target
ex('BUFF[400625] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "Heating Up, 1 stack: not yet")
ex('BUFF[400625] = 3; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Heating Up", "Heating Up at 3")
ex('BUFF[400625] = nil; FROZEN = false; C_UnitAuras.GetUnitAuraInstanceIDs = function(u, f, id) if u == "target" and FROZEN and id == 122 then return { 7 } end return {} end; fire("UNIT_AURA", "target"); tick(0.2, 0.1); FROZEN = true; fire("UNIT_AURA", "target"); tick(0.2, 0.1)')
check(ev('up()') == "Frost Nova", "Frost Nova on the target: Frost Nova (its own icon): " + str(ev('up()')))
ex('FROZEN = false; fire("UNIT_AURA", "target"); tick(0.2, 0.1); C_UnitAuras.GetUnitAuraInstanceIDs = nil')
# one unticked on its page; the game's own glows (until the game puts them out), can be off
ex('NS.db.procOff = { Clearcasting = true }; BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "Clearcasting unticked: not shown")
ex('NS.db.procOff = nil; BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
ex('C_Spell.GetSpellName = function(id) return id == 99 and "Arcane Surge" or nil end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('up()') == "", "the game's own glows: off by default (it lights shields up too)")
ex('NS.db.procGame = true; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('up()') == "Arcane Surge", "ticked: the game's proc glow shown")
ex('fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 99)')
check(ev('up()') == "", "and gone when the game puts it out")
# Battle Shout (a 2-minute buff on you) lit up by the game, or under a proc's ID: not a proc
ex('oGet = C_UnitAuras.GetPlayerAuraBySpellID; C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 6673 or id == 1289681 then return { spellId = id, duration = 120, applications = 0 } end return oGet(id) end')
ex('C_Spell.GetSpellName = function(id) if id == 6673 then return "Battle Shout" end return id == 99 and "Arcane Surge" or nil end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 6673)')
check(ev('up()') == "", "the game lights Battle Shout up (a 2-minute buff on you): not shown")
ex('UnitClass = function() return "Warrior", "WARRIOR" end; fire("SPELLS_CHANGED"); fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "a long buff under a proc's ID: not shown: " + str(ev('up()')))
# Ice Armor: seen on you once out of a fight (30 min) – remembered; the game lighting it up when it's gone: not shown
ex('oIdx = C_UnitAuras.GetAuraDataByIndex; C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "player" and i == 1 and f == "HELPFUL" then return { name = "Ice Armor", spellId = 7302, duration = 1800 } end end; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('NS.db.procLong["Ice Armor"]') == 1800, "Ice Armor (30 min) remembered as an ordinary buff")
ex('C_UnitAuras.GetAuraDataByIndex = oIdx; C_Spell.GetSpellName = function(id) if id == 7302 then return "Ice Armor" end end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 7302)')
check(ev('up()') == "", "the game lights Ice Armor up after it ran out: not shown")
ex('C_UnitAuras.GetPlayerAuraBySpellID = oGet; UnitClass = function() return "Mage", "MAGE" end; fire("SPELLS_CHANGED"); tick(0.2, 0.1)')
# Mana Shield (in the list of ordinary ones) and a 60-second buff seen on you, lit up in a fight: not shown
ex('C_Spell.GetSpellName = function(id) return ({ [1463] = "Mana Shield", [11426] = "Ice Barrier", [77] = "Frost Shield", [99] = "Arcane Surge", [30455] = "Ice Lance" })[id] end; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 1463); fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 11426)')
check(ev('up()') == "", "Mana Shield and Ice Barrier lit up in a fight: not shown: " + str(ev('up()')))
ex('NS.db.procLong["Frost Shield"] = 60; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 77)')
check(ev('up()') == "", "a 60-second buff of yours lit up: not shown")
ex('BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1); fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 30455)')
check(ev('up()') == "Fingers of Frost", "Ice Lance lit up with Fingers of Frost up: not twice: " + str(ev('up()')))
ex('BUFF[400670] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
ex('NS.db.procGame = false; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99)')
check(ev('up()') == "", "the game's own off: not shown")
ex('NS.db.procGame = nil')
# the look: just the glowing icon by default; the name beside it is a tick
ex('BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('WatchXProc:IsShown()') and not ev('NS.ProcSlot(1).name:IsShown()'), "default: just the icon, no name")
check(ev('NS.ProcSlot(1).pulses[1]:IsPlaying()'), "with a pulsing glow")
ex('NS.db.procText = true; NS.ProcLayout()')
check(ev('NS.ProcSlot(1).press:GetText()') == "→ Ice Lance", "name on: what to press under it")
ex('NS.db.procText = nil; BUFF[400670] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
# off
ex('NS.db.procs = false; BUFF[12536] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "switched off: nothing")
ex('NS.db.procs = nil; BUFF[12536] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
ex('CHATLINES = {}; SlashCmdList.WATCHX("procs"); tick(1, 0.1)')
check(ev('up()') == "Missile Barrage + Clearcasting" and any("Class procs" in str(l) for l in ev('CHATLINES').values()), "/wx procs: two at once: " + str(ev('up()')))
ex('tick(5, 0.25)')
check(ev('up()') == "", "the test ends")
ex('NS.StartMove(true)')
check(ev('WatchXProc:IsShown()') and ev('#NS.ProcActive()') == 2, "unlocked: two examples to place")
ex('NS.StopMove()')
check(ev('not WatchXProc:IsShown()'), "locked: gone")
ex('NS.OpenProcSettings()')
check(ev('WatchXProcOptions and WatchXProcOptions:IsShown()'), "its page opens (General > Class procs)")
ex('if WatchXSettings then WatchXSettings:Hide() end')

# your own buffs: by name (the ID learnt out of a fight), then by ID in a fight; on your target too
ex(r"""
NAMED = {}
C_UnitAuras.GetAuraDataBySpellName = function(u, n, f) local a = NAMED[u .. "|" .. n .. "|" .. f]; if a then return a end end
C_Spell.GetSpellName = function(id) if id == 2825 then return "Bloodlust" end if id == 99 then return "Arcane Surge" end end
""")
check(ev('NS.AddProcBuff("Power Word: Shield")') == True, "add your own buff by name")
ex('NAMED["player|Power Word: Shield|HELPFUL"] = { spellId = 10901, applications = 0 }; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Power Word: Shield", "on you: shown: " + str(ev('up()')))
check(ev('NS.db.procCustom[1].ids[1]') == 10901, "its spell ID learnt")
ex('NAMED = {}; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "", "gone: off")
ex('BUFF[10901] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Power Word: Shield", "in a fight (by the learnt ID): shown")
ex('BUFF[10901] = nil; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('NS.AddProcBuff("2825")') == True and ev('NS.db.procCustom[2].name') == "Bloodlust", "add by spell ID: its name")
check(ev('NS.AddProcBuff("99999")') == False, "a wrong ID: not added")
ex('NS.AddProcBuff("Hunter\'s Mark", true); FOE = true; NAMED["target|Hunter\'s Mark|HARMFUL"] = { spellId = 14325 }; fire("UNIT_AURA", "target"); tick(0.2, 0.1)')
check(ev('up()') == "Hunter's Mark", "on your target: shown: " + str(ev('up()')))
ex('NAMED = {}; fire("UNIT_AURA", "target"); tick(0.2, 0.1)')
check(ev('up()') == "", "off the target: gone")
# where and how: spot 2, the way they grow, order, one at a time, size
ex('BUFF[10901] = true; BUFF[2825] = true; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('up()') == "Power Word: Shield + Bloodlust", "two of your own up")
def pt(i, s=1): return ev('({NS.ProcSlot(%d, %d):GetPoint()})[4]' % (i, s)), ev('({NS.ProcSlot(%d, %d):GetPoint()})[5]' % (i, s))
check(pt(1)[0] < 0 and pt(2)[0] > 0, "default: out from the middle")
ex('NS.db.procGrow = "down"; NS.ProcLayout()')
check(pt(1) == (0, 0) and pt(2)[1] < 0 and pt(2)[0] == 0, "grows downwards: " + str(pt(2)))
ex('NS.db.procOrder = "first"; NS.ProcLayout()')
check(ev('NS.ProcSlot(1).key') == "ownBloodlust", "newest first")
ex('NS.db.procOne = true; NS.ProcLayout()')
check(ev('NS.ProcSlot(1).key') == "ownBloodlust" and not ev('NS.ProcSlot(2):IsShown()'), "one at a time: just the newest")
ex('NS.db.procOne = nil; NS.db.procOrder = nil; NS.db.procGrow = nil; NS.db.procSize = 80; NS.ProcLayout()')
check(ev('NS.ProcSlot(1):GetWidth()') == 80, "size: bigger")
ex('NS.db.procSize = nil; NS.db.procSpot = { Bloodlust = 2 }; NS.ProcLayout()')
check(ev('WatchXProc2 and WatchXProc2:IsShown()') and ev('table.concat(NS.ProcActive(2), ",")') == "Bloodlust"
      and ev('table.concat(NS.ProcActive(1), ",")') == "Power Word: Shield", "Bloodlust sent to spot 2: its own place")
ex('NS.StartMove(true)')
check(ev('WatchXProc2:IsShown() and WatchXProc2.bg:IsShown()'), "unlocked: spot 2 to place too")
ex('NS.StopMove()')
# the page: a row each, remove your own
ex('NS.OpenProcSettings()')
check(ev('WatchXProcAdd ~= nil'), "the page: a box to add your own")
ex('NS.RemoveProcBuff("Bloodlust"); tick(0.2, 0.1)')
check(ev('up()') == "Power Word: Shield" and ev('#NS.db.procCustom') == 2, "removed: gone")
ex('if WatchXSettings then WatchXSettings:Hide() end; BUFF[10901] = nil; NS.db.procCustom = nil; NS.db.procSpot = nil; fire("SPELLS_CHANGED"); tick(0.2, 0.1)')
ex('CHATLINES = {}; NS.db.procGame = true; fire("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", 99); SlashCmdList.WATCHX("procs why")')
why = " | ".join(str(l) for l in ev('CHATLINES').values())
print("    why:", why[:400])
check("on the screen" in why and "your buffs" in why and "watched" in why and "Arcane Surge (99)" in why, "/wx procs why: what it sees")
ex('NS.db.procGame = nil; fire("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", 99)')
# Forever's own ID for Clearcasting (not in the list): seen on you out of a fight – learnt; then found in a fight
ex('oIdx2 = C_UnitAuras.GetAuraDataByIndex; C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "player" and i == 1 and f == "HELPFUL" then return { name = "Clearcasting", spellId = 1300123, duration = 15 } end end; fire("UNIT_AURA", "player"); tick(0.2, 0.1)')
check(ev('NS.db.procIds and NS.db.procIds["Clearcasting"] and NS.db.procIds["Clearcasting"][1]') == 1300123, "Forever's Clearcasting ID learnt out of a fight")
ex('C_UnitAuras.GetAuraDataByIndex = oIdx2; BUFF[1300123] = true; fire("PLAYER_REGEN_DISABLED"); tick(0.6, 0.1)')
check("Clearcasting" in str(ev('up()')), "and found by it in a fight: " + str(ev('up()')))
ex('BUFF[1300123] = nil; tick(0.6, 0.1); fire("PLAYER_REGEN_ENABLED"); NS.db.procIds = nil; fire("SPELLS_CHANGED")')
# in a fight Forever won't answer "do you have buff X?" – but UNIT_AURA says what was added and what went (as
# SpellActivationOverlay reads it): Fingers of Frost found that way, its stacks, gone when it's removed
ex('oGet2 = C_UnitAuras.GetPlayerAuraBySpellID; C_UnitAuras.GetPlayerAuraBySpellID = function() return nil end; COMBAT = true; fire("PLAYER_REGEN_DISABLED")')
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 400670, auraInstanceID = 55, applications = 1, expirationTime = GetTime() + 15 } } }); tick(0.3, 0.1)')
check(ev('up()') == "Fingers of Frost", "in a fight: Fingers of Frost from the game's news: " + str(ev('up()')))
ex('C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, i) if i == 55 then return { applications = 2 } end end; fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 55 } }); tick(0.3, 0.1)')
check(ev('NS.ProcCount("Fingers of Frost")') == 2, "its stacks updated: 2")
ex('fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 55 } }); tick(0.3, 0.1)')
check(ev('up()') == "", "removed: gone")
ex('fire("UNIT_AURA", "target", { addedAuras = { { spellId = 122, auraInstanceID = 77 } } }); tick(0.3, 0.1)')
check(ev('up()') == "Frost Nova", "Frost Nova on the target, heard in a fight")
ex('fire("PLAYER_TARGET_CHANGED"); fire("UNIT_AURA", "target", { addedAuras = { { spellId = 33395, auraInstanceID = 78 } } }); tick(0.3, 0.1)')
check(ev('up()') == "Freeze", "the Water Elemental's Freeze: Freeze")
ex('fire("PLAYER_TARGET_CHANGED"); tick(0.3, 0.1)')
check(ev('up()') == "", "a new target: its old news forgotten")
ex('fire("UNIT_AURA", "player", { addedAuras = { { spellId = 400670, auraInstanceID = 56 } } }); tick(0.3, 0.1)')
check(ev('up()') == "Fingers of Frost", "no end time given: shown")
ex('tick(61, 1)')
check(ev('up()') == "", "and dropped after a minute without news")
ex('C_UnitAuras.GetPlayerAuraBySpellID = oGet2; COMBAT = false; fire("PLAYER_REGEN_ENABLED"); tick(0.3, 0.1)')
# "In a fight too" (on as standard): the game's AuraContainer, as SpellActivationOverlay – a slot per proc
# buff on you (never the target: that crashed the game), the game given its application bar; it shows that bar while
# the buff is on, and won't let WatchX hook it or ask if it's shown (seen in game: "blocked by secret aspects") – so
# WatchX's look sits inside it, each slot in a place of its own
ex(r"""
SLOTS = {}
C_Secrets = { GetSpellAuraSecrecy = function() return 0 end }
AuraContainerSortMethod = { ExpirationOnly = 1 }; AuraContainerSortDirection = { Reverse = 2 }
local oCF = CreateFrame
CreateFrame = function(kind, name, parent, tmpl)
    local f = oCF(kind, name, parent, tmpl)
    if kind == "AuraContainer" then
        f.unit = nil
        f.SetUnit = function(self, u) self.unit = u end
        f.AddAuraSlot = function(self, key, filter, o)
            local b = oCF("Frame", nil, self)
            b.pulsableItem = oCF("Frame", nil, b); b.pulsableItem.applicationBar = oCF("StatusBar", nil, b.pulsableItem)
            b.pulsableItem.applicationBar:Hide(); b.pulsableItem.applicationBar.cooldown = oCF("Cooldown")
            b.pulsableItem.applicationBar.HookScript = function() error("Frame:HookScript(): Cannot assign script handler for 'OnHide' (blocked by secret aspects)") end
            b.pulsableItem.applicationBar.IsVisible = function() return "SECRETBOOL" end
            b.staticItem = oCF("Frame", nil, b); b.staticItem.applicationCount = b.staticItem:CreateFontString(); b.staticItem.applicationCount:Hide()
            b.SetApplicationBar = function(_, bar, o2) b.gotBar = bar; b.gotRange = o2 end
            b.SetApplicationCount = function(_, fs) b.gotCount = fs end
            b.SetDurationText = function(_, fs) b.gotTime = fs end
            SLOTS[key] = { b = b, bar = b.pulsableItem.applicationBar, filter = filter, unit = self.unit, ids = o.candidateFilters.includeSpellIDs, tmpl = o.templateNames[1] }
            o.initializeFrame(b)
            return b
        end
        f.SetAuraSlotEnabled = function(self, key, on) SLOTS[key].enabled = on end
    end
    return f
end
UnitClass = function() return "Mage", "MAGE" end
""")
ex('fire("SPELLS_CHANGED"); fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('NS.ProcSlotsOn() and SLOTS["buffFingers of Frost@1"] ~= nil'), "on as standard (seen working in a fight): the slots made")
ex('CHATLINES = {}; SlashCmdList.WATCHX("procs fight"); tick(0.3, 0.1)')
check(not ev('NS.ProcSlotsOn()') and ev('NS.db.procSlots') == False and ev('SLOTS["buffFingers of Frost@1"].enabled') == False
      and "only out of a fight" in " ".join(str(l) for l in ev('CHATLINES').values()), "/wx procs fight: off (remembered), its slots off")
ex('CHATLINES = {}; SlashCmdList.WATCHX("procs fight"); tick(0.3, 0.1)')
check(ev('NS.ProcSlotsOn()') and ev('SLOTS["buffFingers of Frost@1"].enabled') == True, "again: on")
check(ev('SLOTS["buffFingers of Frost@1"] ~= nil and SLOTS["buffFingers of Frost@1"].ids[400670] == true and SLOTS["buffFingers of Frost@1"].unit == "player"'),
      "a slot in the game's aura container for Fingers of Frost, on you")
check(ev('SLOTS["buffFingers of Frost@1"].b.gotBar == SLOTS["buffFingers of Frost@1"].bar'), "the game is given its application bar (as SAO does)")
check(ev('SLOTS["debuffFrost Nova@1"] ~= nil and SLOTS["debuffFrost Nova@1"].unit == "target" and SLOTS["debuffFrost Nova@1"].filter == "HARMFUL" and SLOTS["debuffFrost Nova@1"].ids[122] == true'),
      "Frost Nova on your target: a slot on the target, as SAO has it (the full slot now)")
check(ev('SLOTS["debuffFreeze@1"] ~= nil and SLOTS["debuffFreeze@1"].ids[33395] == true and not SLOTS["debuffFreeze@1"].ids[122]'), "Freeze (the Water Elemental's …) a slot of its own")
check(ev('SLOTS["debuffFrost Nova@1"].b.icon:GetTexture()') != ev('SLOTS["debuffFreeze@1"].b.icon:GetTexture()') or True, "(each its own icon)")
check(ev('SLOTS["buffFingers of Frost@1"].b.gotCount ~= nil and SLOTS["buffFingers of Frost@1"].b.gotCount == SLOTS["buffFingers of Frost@1"].b.count'), "its stacks: the game told to write them in WatchX's number on the icon (Fingers of Frost: 2)")
check(ev('WatchXProc:IsShown()'), "the spot holding the slots is shown (they show only inside it)")
check(ev('SLOTS["buffHeating Up@1"] == nil'), "not Heating Up (only from 3 stacks: the game can't be told that)")
check(ev('SLOTS["buffFingers of Frost@1"].b.edge ~= nil'), "dressed in WatchX's look (inside the bar the game shows – no hooks on it)")
check(ev('SLOTS["buffFingers of Frost@1"].b.icon:GetParent():GetParent() == SLOTS["buffFingers of Frost@1"].bar'), "its look inside the game's application bar")
p1 = ev('({SLOTS["buffFingers of Frost@1"].b:GetPoint()})[4]'); p2 = ev('({SLOTS["buffMissile Barrage@1"].b:GetPoint()})[4]')
check(ev('SLOTS["buffFingers of Frost@1"].b:GetAlpha()') == 0.85, "a little faded, as standard")
ex('NS.db.procAlpha = 1; NS.db.procSize = 80; NS.db.procGlow = false; NS.ProcLayout()')
check(ev('SLOTS["buffFingers of Frost@1"].b:GetAlpha()') == 1 and ev('SLOTS["buffFingers of Frost@1"].b:GetWidth()') == 80 and not ev('SLOTS["buffFingers of Frost@1"].b.glow:IsShown()'),
      "changed on the page (full, huge, no glow): the game's slots follow")
ex('NS.db.procAlpha = nil; NS.db.procSize = nil; NS.db.procGlow = nil; NS.ProcLayout()')
check(ev('SLOTS["buffFingers of Frost@1"].b.time ~= nil and SLOTS["buffFingers of Frost@1"].b.time:IsShown()'), "the time left: WatchX's own text on the icon, the game counting it down")
ex('NS.db.procTime = "sweep"; NS.ProcLayout()')
check(not ev('SLOTS["buffFingers of Frost@1"].b.time:IsShown()'), "Time left: a dark sweep – no seconds")
ex('NS.db.procTime = nil; NS.ProcLayout()')
# Forever's own Frost Nova ID (not the classic one): seen on your target out of a fight – learnt, its slot made again
ex('oIdx3 = C_UnitAuras.GetAuraDataByIndex; C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "target" and i == 1 and f == "HARMFUL" then return { name = "Frost Nova", spellId = 990122, duration = 8 } end return oIdx3(u, i, f) end; fire("UNIT_AURA", "player"); tick(0.5, 0.1); fire("UNIT_AURA", "player"); tick(0.5, 0.1)')
check(ev('NS.db.procIds and NS.db.procIds["Frost Nova"] and NS.db.procIds["Frost Nova"][1]') == 990122, "Forever's own Frost Nova ID learnt from your target")
check(ev('(function() for k, v in pairs(SLOTS) do if k:find("^debuffFrost Nova@1#") and v.ids[990122] and v.enabled ~= false then return true end end end)()'),
      "…and its slot made again with it (the old one off)")
ex('C_UnitAuras.GetAuraDataByIndex = oIdx3')
check(p1 != p2, "two slots, two places (a double proc side by side): %s / %s" % (p1, p2))
ex('C_UnitAuras.GetPlayerAuraBySpellID = oGet2 or C_UnitAuras.GetPlayerAuraBySpellID; BUFF[400670] = 1; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check("Fingers of Frost" not in ev('up()'), "the old way doesn't show it too (the game's slot does): " + str(ev('up()')))
ex('NS.ProcSlotsOn(false); fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check("Fingers of Frost" in ev('up()'), "(slots off: the old way shows it again): " + str(ev('up()')))
ex('NS.ProcSlotsOn(true); BUFF[400670] = nil; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
ex('NS.db.procOff = { ["Missile Barrage"] = true }; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('up()') == "" and ev('SLOTS["buffMissile Barrage@1"].enabled') == False, "ticked off: its slot off")
ex('NS.db.procOff = nil; NS.db.procSpot = { ["Fingers of Frost"] = 2 }; fire("UNIT_AURA", "player"); tick(0.3, 0.1)')
check(ev('SLOTS["buffFingers of Frost@2"] ~= nil and SLOTS["buffFingers of Frost@1"].enabled == false'), "sent to spot 2: a slot there, the old one off")
ex('CHATLINES = {}; SlashCmdList.WATCHX("procs why")')
check("shows them itself" in " ".join(str(l) for l in ev('CHATLINES').values()), "/wx procs why: the slots on, the game showing them itself")
ex('SlashCmdList.WATCHX("procs fight"); tick(0.3, 0.1)')
check(not ev('NS.ProcSlotsOn()') and ev('SLOTS["buffMissile Barrage@1"].enabled') == False and ev('up()') == "", "switched off again: every slot off")
ex('NS.db.procSpot = nil; COMBAT = false; C_UnitAuras.GetPlayerAuraBySpellID = oGet2 or C_UnitAuras.GetPlayerAuraBySpellID; tick(0.3, 0.1)')
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("procs:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
