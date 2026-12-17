# Combat text: three lanes of words rising and fading, with icons – to you (left), from you (right), what you get
# (top). Off unless switched on; on, the game's own combat text is off (its settings kept), and back when it's off.
# Hits and heals from UNIT_COMBAT (player, target), loot / rep / honor / skill from the chat, money and XP as they
# change, a fight's damage and DPS after it. Hidden numbers still drawn. Each lane moves with Unlock bars.
import sys
from harness import load, errors, ui_source

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
methods.SetTextColor = function(self, r, g, b) self.__tc = { r, g, b } end
methods.SetFormattedText = function(self, fmt, ...) self.__text = string.format(fmt, ...) end
-- like Forever's client: the numbers' settings by their "_v2" names only
CV = { enableFloatingCombatText = "1", floatingCombatTextCombatDamage_v2 = "1", floatingCombatTextCombatHealing_v2 = "1",
    floatingCombatTextCombatLogPeriodicSpells_v2 = "1", floatingCombatTextPetMeleeDamage_v2 = "1", floatingCombatTextPetSpellDamage_v2 = "1" }
CombatText = NewFrame("Frame", "CombatText")
function strip(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
GetCVar = function(k) return CV[k] end
SetCVar = function(k, v) CV[k] = v end
UnitPowerType = function() return 0, "MANA" end
MANA = "Mana"; DODGE = "Dodge"; RESIST = "Resist"
PowerBarColor = { MANA = { r = 0, g = 0, b = 1 } }
C_Spell.GetSpellTexture = function(id) return ({ [116] = 135846, [133] = 135812, [5143] = 136096, [999] = 999 })[id] or 1 end
C_Spell.IsSpellHarmful = function(id) return id == 116 or id == 133 or id == 3110 or id == 5143 or id == 999 end
C_Spell.IsSpellHelpful = function(id) return id == 2050 end
GROUP, SWING = false, false
IsInGroup = function() return GROUP end
IsCurrentSpell = function(id) return id == 6603 and SWING end
LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
LOOT_ITEM_SELF = "You receive loot: %s."
LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
FACTION_STANDING_INCREASED = "Reputation with %s increased by %d."
FACTION_STANDING_DECREASED = "Reputation with %s decreased by %d."
FACTION_STANDING_CHANGED = "You are now %s with %s."
FACTION_STANDING_LABEL6 = "Honored"
SKILL_RANK_UP = "Your skill in %s has increased to %d."
C_Reputation = { GetNumFactions = function() return 1 end, GetFactionDataByIndex = function(i)
    return { name = "Stormwind", reaction = 6, currentReactionThreshold = 9000, nextReactionThreshold = 21000, currentStanding = 13560 } end }
QUAL = { [4306] = 1, [19019] = 5 }
C_Item.GetItemIconByID = function(id) return ({ [4306] = 132905 })[id] or 1 end
C_Item.GetItemQualityByID = function(id) return QUAL[id] end
C_Item.GetItemQualityColor = function(q) if q == 5 then return 1, 0.5, 0 end return 1, 1, 1 end
HAVE = {}
C_Item.GetItemCount = function(id) return HAVE[id] or 0 end
MONEY = 0
GetMoney = function() return MONEY end
XP, XPMAX, LVL = 24000, 47000, 31
UnitXP = function() return XP end UnitXPMax = function() return XPMAX end UnitLevel = function() return LVL end
NS.db.flowLand = false   -- (the bolts' flight: its own checks below)
LOG = {}
local add = NS.Flow.Add
NS.Flow.Add = function(k, o)
    local l = add(k, o)
    if l then LOG[#LOG + 1] = { k = k, text = l.fs:GetText(), rgb = l.fs.__tc, icon = l.icon:IsShown() and l.icon:GetTexture() or nil, size = l.size, line = l } end
    return l
end
function last(k) for i = #LOG, 1, -1 do if not k or LOG[i].k == k then return LOG[i] end end end
function hit(u, action, flag, n, school) fire("UNIT_COMBAT", u, action, flag or "", n, school or 1) end
function txt(k) local l = last(k) return l and l.text or "" end
function clearLanes() NS.Flow.Clear() end
''')
C = lambda name: [round(x, 2) for x in ev('NS.Flow.C.%s' % name).values()]
def txt(k): return str(ev('txt("%s")' % k))
def rgb(k):
    l = ev('last("%s")' % k)
    return [round(x, 2) for x in l.rgb.values()] if l and l.rgb else None

# off: nothing, and the game's own as it was
ex('hit("player", "WOUND", "", 213)')
check(ev('#LOG') == 0 and ev('NS.Flow.Lane("in")') is None, "off unless switched on: nothing")
ex('function heard(e) local n = 0 for _ in pairs(EVENTS[e] or {}) do n = n + 1 end return n end; HEARD = heard("UNIT_POWER_UPDATE") + heard("UNIT_COMBAT")')
check(ev('CV.enableFloatingCombatText') == "1", "…the game's own combat text as it was")

# on: the game's own off, its settings kept
ex('NS.Flow.Set(true)')
check(ev('heard("UNIT_POWER_UPDATE") + heard("UNIT_COMBAT")') >= ev('HEARD') + 3,   # (+ the hits around you, already so)
      "the hits and mana ticks of a fight heard only while it's on (%s more)" % (ev('heard("UNIT_POWER_UPDATE") + heard("UNIT_COMBAT")') - ev('HEARD')))
check(ev('CV.enableFloatingCombatText') == "0" and ev('CV.floatingCombatTextCombatDamage_v2') == "0" and ev('CV.floatingCombatTextCombatHealing_v2') == "0"
      and ev('CV.floatingCombatTextCombatLogPeriodicSpells_v2') == "0" and ev('CV.floatingCombatTextPetSpellDamage_v2') == "0",
      "on: the game's own combat text off – its numbers over your target too (Forever's _v2 names)")
check(ev('CV.floatingCombatTextCombatDamage') is None, "…a name the game hasn't: not made up")
check(not ev('CombatText:IsShown()'), "…the words over you hidden")
check(ev('NS.db.flowWas.enableFloatingCombatText') == "1", "…what it was, kept")

# to you
ex('hit("player", "WOUND", "", 213)')
check(txt("in") == "-213" and rgb("in") == C("hurt"), "a hit on you: -213 in red, the left lane (%s)" % txt("in"))
check(ev('last("in").icon') == "Interface\\Icons\\Spell_Magic_FeatherFall", "…no enemy at you: the world did it – a fall, a feather (not a sword)")
# what hit you: an enemy's spell cast at you a moment before, else the one hitting you (its face), else the world
ex(r"""
SetPortraitTexture = function(tex, unit) tex:SetTexture("face:" .. unit) end
FOE = nil; AT_ME = {}
local oCA, oII = UnitCanAttack, UnitIsUnit
UnitCanAttack = function(a, u) if a == "player" and (u == "target" or u == "nameplate4") then return FOE == u or AT_ME[u] ~= nil end return oCA(a, u) end
UnitIsUnit = function(a, b) if b == "player" and (a == "targettarget" or a == "nameplate4target") then return AT_ME[a == "targettarget" and "target" or "nameplate4"] == true end return oII(a, b) end
""")
ex('AT_ME.target = true; hit("player", "WOUND", "", 61)')
check(ev('last("in").icon') == "face:target", "your target hitting you: its face")
ex('AT_ME = { nameplate4 = true }; C_NamePlate.GetNamePlates = function() return { { namePlateUnitToken = "nameplate4" } } end; hit("player", "WOUND", "", 62)')
check(ev('last("in").icon') == "face:nameplate4", "…another enemy at you (its nameplate): its face")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-F", 133); tick(1.5); hit("player", "WOUND", "", 330, 4)')
check(ev('last("in").icon') == 135812, "its Fireball at you, landing 1.5 s later: the Fireball's icon")
ex('hit("player", "WOUND", "", 331, 4)')
check(ev('last("in").icon') == "face:nameplate4", "…one cast, one hit: the next fire hit isn't it")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-G", 133); tick(1); hit("player", "WOUND", "", 63)')
check(ev('last("in").icon') == "face:nameplate4", "…a swing a moment after its cast: its face, not the spell")
ex('tick(1); hit("player", "WOUND", "", 332, 4)')
check(ev('last("in").icon') == 135812, "…its Fireball still in flight past the swing: when it lands, the Fireball")
ex('AT_ME = {}; tick(4); fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-H", 133); tick(1); hit("player", "WOUND", "", 64, 4)')
check(ev('last("in").icon') == "Interface\\Icons\\Spell_Fire_FlameBolt", "…a cast at someone else: not yours – fire in its school")
# two enemies at you: a Shadow Bolt and a Fireball in flight – each hit gets its own (the schools learnt above)
ex(r"""
C_Spell.GetSpellTexture = (function(o) return function(id) if id == 686 then return 136197 end if id == 172 then return 136118 end return o(id) end end)(C_Spell.GetSpellTexture)
AT_ME = { nameplate4 = true }; tick(4)
fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-S", 686); tick(0.5); hit("player", "WOUND", "", 400, 32)
""")
check(ev('last("in").icon') == 136197, "a Shadow Bolt at you: the Shadow Bolt")
ex('tick(4); fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-S2", 686); fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-F2", 133); tick(1); hit("player", "WOUND", "", 401, 32)')
check(ev('last("in").icon') == 136197, "…a Shadow Bolt and a Fireball on their way: the shadow hit is the Shadow Bolt")
ex('hit("player", "WOUND", "", 333, 4)')
check(ev('last("in").icon') == 135812, "…the fire hit the Fireball")
# a DoT on you ticking: its debuff's icon
ex(r"""
AT_ME = {}; tick(4)
local og = C_UnitAuras.GetAuraDataByIndex
C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "player" and f == "HARMFUL" and i == 1 and CORR then return { spellId = 172, icon = 136118, duration = 18, auraInstanceID = 50 } end if f == "HARMFUL" then return nil end return og(u, i, f) end
CORR = true; hit("player", "WOUND", "", 40, 32)
""")
check(ev('last("in").icon') == 136118, "Corruption on you ticking: Corruption's icon")
ex('tick(3); hit("player", "WOUND", "", 41, 32)')
check(ev('last("in").icon') == 136118, "…each tick")
ex('C_Spell.GetSpellTexture = (function(o) return function(id) if id == 116 then return 135846 end return o(id) end end)(C_Spell.GetSpellTexture); AT_ME = { nameplate4 = true }; fire("UNIT_SPELLCAST_SUCCEEDED", "nameplate4", "Cast-B", 116); tick(1); hit("player", "WOUND", "", 42, 32)')
check(ev('last("in").icon') == 136118, "…a Frostbolt on its way as Corruption ticks: the tick is Corruption's (known), not the bolt's")
ex('hit("player", "WOUND", "", 210, 16)')
check(ev('last("in").icon') == 135846, "…then the Frostbolt lands: the Frostbolt")
ex('CORR = nil; AT_ME = {}; tick(4)')
ex('IsSwimming = function() return true end; hit("player", "WOUND", "", 9)')
check(ev('last("in").icon') == "Interface\\Icons\\Spell_Shadow_DemonBreath", "under water, no enemy: drowning, the breath")
ex('IsSwimming = nil; C_NamePlate.GetNamePlates = function() return {} end; SetPortraitTexture = nil')
normal = ev('last("in").size')
ex('hit("player", "WOUND", "CRITICAL", 480, 4)')
check(txt("in") == "-480" and ev('last("in").size') > normal and rgb("in") == C("hurtCrit"), "a crit on you: big, deep red")
check(ev('last("in").icon') == "Interface\\Icons\\Spell_Fire_FlameBolt", "…fire: the fire icon")
ex('hit("player", "HEAL", "", 640)')
check(txt("in") == "+640" and rgb("in") == C("healIn"), "a heal on you: +640 in green")
ex('hit("player", "ENERGIZE", "", 35)')
check(txt("in") == "+35 Mana" and rgb("in") == [0.4, 0.62, 1], "mana: +35 Mana in the mana bar's blue, a little lighter – not the game's dark blue (%s %s)" % (txt("in"), rgb("in")))
ex('NS.db.resMpColor = { 0.6, 0.2, 1 }; hit("player", "ENERGIZE", "", 36)')
check(rgb("in") == [0.7, 0.4, 1], "…your own mana bar colour: that (%s)" % rgb("in"))
ex('NS.db.resMpColor = nil')
ex('hit("player", "DODGE")')
check(txt("in") == "Dodge" and rgb("in") == C("dodgeIn"), "dodged: the word, blue")

# from you – alone: your target's hits are yours; a spell's: its school's colour, its icon
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", 116); hit("target", "WOUND", "", 482, 16)')
check(txt("out") == "482" and rgb("out") == [0.45, 0.8, 1], "your Frostbolt: 482 in frost's colour, the right lane (%s %s)" % (txt("out"), rgb("out")))
check(ev('last("out").icon') == 135846, "…the spell's own icon")
ex('tick(2); hit("target", "WOUND", "CRITICAL", 1206, 4)')
check(txt("out") == "1206!" and rgb("out") == C("crit") and ev('last("out").size') > normal, "a crit: 1206! gold and big")
ex('hit("target", "RESIST", "", 0, 16)')
check(txt("out") == "Resist" and rgb("out") == C("missOut"), "resisted: the word, grey")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-2", 2050); hit("target", "HEAL", "", 410, 2)')
check(txt("out") == "+410" and rgb("out") == C("healOut"), "your heal on your target: +410 light green")
ex('n = #LOG; hit("player", "WOUND", "", 0)')
check(ev('#LOG') == ev('n'), "a 0: nothing")

# one Frostbolt: one hit with its icon – a physical hit and someone's frost just then: no Frostbolt icon
ex('tick(3); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-5", 116); hit("target", "WOUND", "", 50, 1)')
check(txt("out") == "50" and ev('last("out").icon') is None, "a physical 50 just after your Frostbolt: not given its icon (%s)" % ev('last("out").icon'))
ex('hit("target", "WOUND", "", 342, 16)')
check(txt("out") == "342" and ev('last("out").icon') == 135846, "…the Frostbolt itself: its icon")
ex('hit("target", "WOUND", "", 200, 16)')
check(txt("out") == "200" and ev('last("out").icon') is None, "…another frost hit then: one Frostbolt, one hit – no icon")
ex('tick(3); hit("target", "WOUND", "", 210, 16)')
check(ev('last("out").icon') is None, "a frost hit WatchX can't put a name to: no icon (not the Frostbolt one)")
# a Frostbolt and an Ice Lance right after it: two frost hits – the first the Frostbolt's, the next the Ice Lance's,
# each its own icon (the later cast doesn't take the earlier one's place)
ex(r"""
C_Spell.IsSpellHarmful = (function(o) return function(id) if id == 30455 then return true end return o(id) end end)(C_Spell.IsSpellHarmful)
C_Spell.GetSpellTexture = (function(o) return function(id) if id == 30455 then return 135844 end return o(id) end end)(C_Spell.GetSpellTexture)
tick(3); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-FB", 116); tick(0.1); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-IL", 30455)
hit("target", "WOUND", "", 337, 16)
""")
check(txt("out") == "337" and ev('last("out").icon') == 135846, "Frostbolt then Ice Lance at once: the first frost hit, the Frostbolt's icon")
ex('hit("target", "WOUND", "", 108, 16)')
check(txt("out") == "108" and ev('last("out").icon') == 135844, "…the next, the Ice Lance's (%s)" % ev('last("out").icon'))
ex('hit("target", "WOUND", "", 99, 16)')
check(ev('last("out").icon') is None, "…a third frost hit: neither (one hit each)")
ex('tick(3); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-F", 133); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-IL2", 30455); hit("target", "WOUND", "", 120, 16)')
check(ev('last("out").icon') == 135844, "a Fireball then an Ice Lance, the frost hit first: the Ice Lance (the Fireball waits for its fire)")
ex('hit("target", "WOUND", "", 520, 4)')
check(ev('last("out").icon') == 135812, "…then the fire hit: the Fireball")
# your white hits: auto-attack on (the game's word on it – the old question for it gone on this client), your weapon's icon
ex(r"""
local oCS = IsCurrentSpell; IsCurrentSpell = nil
GetInventoryItemTexture = function(u, slot) if u == "player" and slot == 16 then return 135150 end end
tick(3); fire("PLAYER_ENTER_COMBAT"); hit("target", "WOUND", "", 3, 1)
CHECK1 = last("out").icon
GROUP = true; hit("target", "WOUND", "", 4, 1); CHECK2 = last("out").icon; CHECKN = last("out").text
fire("PLAYER_LEAVE_COMBAT"); n = #LOG; hit("target", "WOUND", "", 5, 1); CHECK3 = #LOG - n
GROUP = false; IsCurrentSpell = oCS
""")
check(ev('CHECK1') == 135150, "your swing, auto-attack on: your weapon's icon (%s)" % ev('CHECK1'))
check(ev('CHECK2') == 135150 and ev('CHECKN') == "4", "…in a group too: yours")
check(ev('CHECK3') == 0, "…auto-attack off, in a group: a physical hit isn't yours")
# a spell's school: the most votes (a stray first hit outvoted)
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-6", 999); hit("target", "WOUND", "", 20, 1); tick(2)')
ex('for i = 1, 2 do fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-7", 999); hit("target", "WOUND", "", 80, 16); tick(2) end')
check(ev('NS.Flow.schoolOf[999]') == 16, "a spell whose first hit once was a stray physical one: frost after two more casts")
# a channel: each tick
ex('fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-8", 5143); n = #LOG; for i = 1, 3 do tick(1); hit("target", "WOUND", "", 90, 64) end')
check(ev('#LOG') == ev('n') + 3 and ev('last("out").icon') == 136096, "Arcane Missiles: each missile, its icon")
ex('fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-8", 5143); tick(0.3); hit("target", "WOUND", "", 91, 64)')
check(ev('last("out").icon') == 136096, "…the last, just as it ends")
ex('tick(1); hit("target", "WOUND", "", 92, 64)')
check(ev('last("out").icon') is None, "…after it: not its")

# a bolt that flies: its number as it lands (how far / how fast) – the game tells of it as it's cast
ex('NS.db.flowLand = true; NS.MeasureRange = function() return false, 20, 30 end; clearLanes(); tick(3); n = #LOG; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-L", 116); hit("target", "WOUND", "", 345, 16)')
check(ev('#LOG') == ev('n'), "your Frostbolt 25 yd off: not yet as the game tells of it")
ex('tick(0.8, 0.1)')
check(ev('#LOG') == ev('n'), "…still flying at 0.8 s")
ex('tick(0.2, 0.1)')
check(ev('#LOG') == ev('n') + 1 and txt("out") == "345" and ev('last("out").icon') == 135846, "…landed (25 yd at 28 yd/s ≈ 0.9 s): 345, its icon")
ex('n = #LOG; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-M", 116); tick(0.9, 0.1); hit("target", "WOUND", "", 346, 16)')
check(ev('#LOG') == ev('n') + 1, "a server that tells of it as it lands: shown at once")
ex('C_Spell.GetSpellName = (function(o) return function(id) if id == 8407 or id == 116 then return "Frostbolt" end return o(id) end end)(C_Spell.GetSpellName); NS.MeasureRange = function() return true, 0, 5 end')
ex('n = #LOG; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-N", 8407); hit("target", "WOUND", "", 400, 16); tick(0.2, 0.1)')
check(ev('#LOG') == ev('n') + 1, "Frostbolt of another rank (by its name), in melee range: lands at once (0.1 s)")
ex('n = #LOG; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-O", 133); NS.db.flowLand = false; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-O", 116); hit("target", "WOUND", "", 347, 16)')
check(ev('#LOG') == ev('n') + 1, "\"As your spells land\" unticked: as the game tells of it")

# in a group: others' hits on your target only if you want them
ex('clearLanes(); tick(3); GROUP = true; n = #LOG; hit("target", "WOUND", "", 77, 32)')
check(ev('#LOG') == ev('n'), "in a group: someone else's shadow bolt on your target – not yours, not shown")
ex('SWING = true; hit("target", "WOUND", "", 95, 1)')
check(txt("out") == "95", "…your swing while you attack: shown")
ex('SWING = false; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3", 133); hit("target", "WOUND", "", 300, 4)')
check(txt("out") == "300" and ev('last("out").icon') == 135812, "…just after your cast: yours, its icon")
ex('tick(3); NS.db.flowGroupAll = true; hit("target", "WOUND", "", 77, 32)')
check(txt("out") == "77", "…everyone's, if you want them")
ex('NS.db.flowGroupAll = false')

# out of a group, someone else on it all the same: only yours, as in a group
ex('''clearLanes(); tick(3); GROUP = false; TAPPED = true; UnitIsTapDenied = function(u) return u == "target" and TAPPED end
n = #LOG; hit("target", "WOUND", "", 66, 32); CROWD1 = #LOG - n
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-C", 133); hit("target", "WOUND", "", 301, 4); CROWD2 = txt("out")
TAPPED = false; local oIP, oUU = UnitIsPlayer, UnitIsUnit
UnitIsPlayer = function(u) if u == "targettarget" then return true end return oIP(u) end
tick(3); n = #LOG; hit("target", "WOUND", "", 67, 32); CROWD3 = #LOG - n
UnitIsPlayer = function(u) if u == "target" then return true end return oIP(u) end
tick(3); n = #LOG; hit("target", "WOUND", "", 69, 32); CROWD5 = #LOG - n
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-P", 133); hit("target", "WOUND", "", 302, 4); CROWD6 = txt("out")
UnitIsPlayer = oIP; tick(3); n = #LOG; hit("target", "WOUND", "", 68, 32); CROWD4 = #LOG - n
UnitIsTapDenied = nil; GROUP = true''')
check(ev('CROWD1') == 0, "alone, a mob someone else tagged: their shadow bolt on it isn't yours")
check(ev('CROWD2') == "301", "…your own Fireball on it still shows")
check(ev('CROWD3') == 0, "alone, a mob fighting another player: their hit isn't yours")
check(ev('CROWD5') == 0, "alone, PvP: another's hit on the enemy player isn't yours")
check(ev('CROWD6') == "302", "…your own Fireball on them shows")
check(ev('CROWD4') == 1, "alone, nobody else on it: shown (as before)")

# your DoTs: each tick yours – in a group too – with the spell's icon (its school learnt from your cast)
ex(r'''
TAURA = {}
local oget = C_UnitAuras.GetAuraDataByIndex
C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u == "target" then return TAURA[i] end return oget(u, i, f) end
local oex = UnitExists
UnitExists = function(u) if u == "target" then return true end return oex(u) end
function dot(inst, id, icon, src) fire("UNIT_AURA", "target", { addedAuras = { { auraInstanceID = inst, spellId = id, icon = icon, isHarmful = true, sourceUnit = src or "player" } } }) end
function undot(inst) fire("UNIT_AURA", "target", { removedAuraInstanceIDs = { inst } }) end
''')
check(ev('NS.Flow.schoolOf[133]') == 4, "your Fireball's school learnt from its first hit (fire)")
ex('tick(3); dot(51, 133, 135812); n = #LOG; for i = 1, 4 do tick(2); hit("target", "WOUND", "", 40 + i, 4) end')
check(ev('#LOG') == ev('n') + 4 and txt("out") == "44" and ev('last("out").icon') == 135812, "in a group: your Fireball's burn – each of its 4 ticks, with its icon (%s)" % txt("out"))
ex('n = #LOG; hit("target", "WOUND", "", 300, 16)')
check(ev('#LOG') == ev('n'), "…someone else's frost on it: not yours")
ex('dot(52, 133, 135812, "party1"); undot(51); n = #LOG; hit("target", "WOUND", "", 40, 4)')
check(ev('#LOG') == ev('n'), "another mage's burn (not yours) / yours gone: its ticks not shown")
ex('dot(53, 172, 136118); n = #LOG; tick(3); hit("target", "WOUND", "", 30, 32)')
check(ev('#LOG') == ev('n') + 1 and ev('last("out").icon') == 136118, "a pure DoT of yours (its school not known): a spell's tick is yours, its icon")
ex('n = #LOG; hit("target", "WOUND", "", 95, 1)')
check(ev('#LOG') == ev('n'), "…a physical hit (someone's sword): not yours")
ex('TAURA = {}; fire("PLAYER_TARGET_CHANGED"); n = #LOG; hit("target", "WOUND", "", 30, 32)')
check(ev('#LOG') == ev('n') and ev('next(NS.Flow.dots) == nil'), "a new target: your DoTs on the old one forgotten")
ex('TAURA = { { auraInstanceID = 61, spellId = 133, icon = 135812 } }; fire("PLAYER_TARGET_CHANGED"); n = #LOG; hit("target", "WOUND", "", 41, 4)')
check(ev('#LOG') == ev('n') + 1, "…back to one with your DoT on: read from the target, its ticks shown")
# alone: a DoT's tick with its own icon (not the school's)
ex('GROUP = false; hit("target", "WOUND", "", 42, 4)')
check(ev('last("out").icon') == 135812, "alone: a tick with your DoT's icon")
# /wx flow why: the next hits, and why shown or not
ex('GROUP = true; CHATLINES = {}; SlashCmdList.WATCHX("flow why"); hit("target", "WOUND", "", 41, 4); hit("target", "WOUND", "", 300, 16)')
said = " / ".join(str(l) for l in ev('CHATLINES').values())
check("your DoT on it" in said and "Not shown" in said and "frost" in said, "/wx flow why: each hit and why – " + said[-200:])
ex('CHATLINES = {}; SlashCmdList.WATCHX("flow why"); tick(31, 1)')
check("no hit on your target" in " ".join(str(l) for l in ev('CHATLINES').values()), "…nothing heard in 30 s: said")
ex('GROUP = false; TAURA = {}; fire("PLAYER_TARGET_CHANGED")')

# the game's numbers: WatchX's icon by each, rising from the mob's nameplate – no number of ours; no nameplate: none
ex(r'''
PLATE = CreateFrame("Frame", nil, UIParent); PLATE_ON = true
local og = C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlateForUnit = function(u) if (u == "target" or u == "nameplate3") and PLATE_ON then return PLATE end return og(u) end
NS.db.flowGame = true; NS.Flow.Refresh()
function px(k) local _, _, _, x = last(k).line:GetPoint(1) return x end
clearLanes()
''')
ex('tick(3); hit("target", "WOUND", "", 120, 16)')
check(ev('select(2, last("out").line:GetPoint(1)) == PLATE') and txt("out") in ("", None) and ev('last("out").icon') is not None,
      "The game's numbers: your hit's icon rises from its nameplate – no number of ours (%s)" % txt("out"))
check(ev('px("out")') == -40, "…left of the middle, beside the game's number (%s)" % ev('px("out")'))
ex('NS.db.flowIconSide = 70; clearLanes(); hit("target", "WOUND", "", 121, 16)')
check(ev('px("out")') == -70, "…how far left: its setting")
ex('NS.db.flowIconSide = nil')
# one column, the newest at the bottom: quick hits stack up, never on each other; moved by their place
ex('function py(l) local _, _, _, x, y = l:GetPoint(1) return x, y end')
ex('clearLanes(); tick(3); for i = 1, 5 do hit("target", "WOUND", "", 200 + i, 1); tick(0.1) end; hit("target", "WOUND", "CRITICAL", 900, 16)')
spots = [ev('(function(i) local l = LOG[#LOG - 6 + i].line; local z = l.__scale or 1; local x, y = py(l) return x * z .. "," .. y * z .. "," .. l.h end)(%d)' % i).split(",") for i in range(1, 7)]
xs = set(float(x) for x, _, _ in spots); ys = [float(y) for _, y, _ in spots]; hs = [float(h) for _, _, h in spots]
check(xs == {-40.0}, "…one column (%s)" % xs)
check(all(ys[i] > ys[i + 1] for i in range(5)), "…the first on top, the newest at the bottom (%s)" % [round(y) for y in ys])
check(all(ys[i] - ys[i + 1] >= (hs[i] + hs[i + 1]) / 2 for i in range(5)), "…never on each other")
check(ev('last("out").size') > normal and ev('select(2, last("out").line:GetPoint(1)) == PLATE'), "…a crit's icon big, at the bottom")
y1 = ev('select(5, LOG[#LOG - 1].line:GetPoint(1))')
ex('tick(0.5)')
check(ev('select(5, LOG[#LOG - 1].line:GetPoint(1))') > y1, "…rising: moved by its place")
ex('tick(3)')
check(not ev('last("out").line:IsShown()') and ev('NS.Flow.Lane("out").n') == 0, "…their time over: gone, back in the pool")
ex('clearLanes(); tick(3); for i = 1, 6 do hit("target", "WOUND", "", 300 + i, 1) end')
check(ev('NS.Flow.Lane("out").onPlates') >= 5, "…counted on the plate")
ex('tick(0.2); fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")')
check(ev('NS.Flow.Lane("out").onPlates') == 0 and not ev('last("out").line:IsShown()'),
      "its nameplate gone (dead): its icons with it – the game's own number shows the killing blow")
ex('PLATE_ON = false; n = #LOG; hit("target", "WOUND", "", 122, 16)')
check(ev('#LOG') == ev('n'), "no nameplate: nothing of ours (the game's number alone)")
ex('PLATE_ON = true; NS.db.flowIcons = false; n = #LOG; hit("target", "WOUND", "", 124, 16)')
check(ev('#LOG') == ev('n'), "Icons off: the game's numbers alone")
ex('NS.db.flowIcons = nil; NS.Flow.SetWhere("lane"); hit("target", "WOUND", "", 123, 16)')
check(ev('select(2, last("out").line:GetPoint(1)) == NS.Flow.Lane("out")') and txt("out") == "123", "In your own place: the right lane, with the number")
ex('hit("player", "WOUND", "", 60); NS.Flow.SetWhere("game"); hit("player", "WOUND", "", 61)')
check(ev('select(2, last("in").line:GetPoint(1)) == NS.Flow.Lane("in")'), "hits on you: their own lane still")
ex('NS.Flow.SetWhere("lane")')
ex('NS.db.flowGame = true; NS.db.flowOnTarget = nil; NS.db.flowTargetBack = nil; NS.Flow.Refresh()')
check(ev('NS.Flow.Where()') == "target" and not ev('NS.db.flowGame'), "once: the game's numbers that had taken its place – WatchX's over your target again")
ex('NS.Flow.SetWhere("game"); NS.Flow.Refresh()')
check(ev('NS.Flow.Where()') == "game", "…then the game's numbers chosen: kept (remembered)")

# over your target (the first choice): your hits rise from its nameplate, numbers and icons; no nameplate: the lane
ex('NS.Flow.SetWhere("target"); clearLanes(); PLATE_ON = true; tick(3); hit("target", "WOUND", "", 120, 16)')
check(ev('select(2, last("out").line:GetPoint(1)) == PLATE') and txt("out") == "120", "Over your target: your hit – its number – rises from its nameplate")
ex('clearLanes(); tick(3); for i = 1, 5 do hit("target", "WOUND", "", 200 + i, 1); tick(0.1) end; hit("target", "WOUND", "CRITICAL", 900, 16)')
spots = [ev('(function(i) local l = LOG[#LOG - 6 + i].line; local z = l.__scale or 1; local x, y = py(l) return x * z .. "," .. y * z .. "," .. l.h end)(%d)' % i).split(",") for i in range(1, 7)]
xs = set(float(x) for x, _, _ in spots); ys = [float(y) for _, y, _ in spots]; hs = [float(h) for _, _, h in spots]
check(xs == {0.0}, "…one column, in the middle (%s)" % xs)
check(all(ys[i] > ys[i + 1] for i in range(5)) and all(ys[i] - ys[i + 1] >= (hs[i] + hs[i + 1]) / 2 for i in range(5)), "…the first on top, the newest at the bottom, never on each other")
check(ev('(function() local l = NS.Flow.Add("out", { n = 7, icon = 1 }); local _, a = l.icon:GetPoint(1); local _, b = l.fs:GetPoint(1); return a == l and b == l end)()'),
      "…the icon and the words on the line itself, side by side")
ex('tick(3); clearLanes(); tick(3); for i = 1, 6 do hit("target", "WOUND", "", 300 + i, 1) end')
ex('PLATE:SetScale(1); tick(0.2); fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")')
check(ev('NS.Flow.Lane("out").onPlates') == 0 and ev('last("out").line:IsShown()') and ev('select(2, last("out").line:GetPoint(1)) ~= PLATE'),
      "its nameplate gone (dead – the killing blow): its lines stay where it was, not gone at once")
ex('tick(1.75)')
check(ev('last("out").line:IsShown()'), "…a moment longer than the others (1.95 s after the hit: still up)")
ex('tick(3)')
check(not ev('last("out").line:IsShown()') and ev('NS.Flow.Lane("out").n') == 0, "…then gone, their time over")
ex('tick(3); clearLanes(); PLATE_ON = true; hit("target", "WOUND", "", 130, 16); local oUU = UnitIsUnit; UnitIsUnit = function(a, b) if a == "nameplate3" and b == "target" then return true end return oUU(a, b) end; fire("NAME_PLATE_UNIT_REMOVED", "nameplate3"); UnitIsUnit = oUU; PLATE_ON = false; tick(0.1); hit("target", "WOUND", "", 131, 16)')
check(ev('select(2, last("out").line:GetPoint(1)) ~= NS.Flow.Lane("out") and select(2, last("out").line:GetPoint(1)) ~= PLATE'),
      "the killing blow told of just after its nameplate went: where it fell, not in the right lane")
ex('tick(2); hit("target", "WOUND", "", 132, 16)')
check(ev('select(2, last("out").line:GetPoint(1)) == NS.Flow.Lane("out")'), "…long after, no nameplate: the right lane")
ex('PLATE_ON = true; NS.Flow.SetWhere("lane")')

# your pet: its swings and casts on your target – a little smaller, its face beside them; on another mob too
ex(r'''
clearLanes()
PET, PETON, PORTRAITS = true, "target", {}
local oE, oU = UnitExists, UnitIsUnit
UnitExists = function(u) if u == "pet" then return PET end if u == "pettarget" then return PET and PETON ~= nil end
    if u:match("^party%d$") then return OTHERS ~= nil end return oE(u) end
UnitIsUnit = function(a, b)
    if a == "pettarget" then return PET and PETON == b end
    if b == "pettarget" then return PET and PETON == a end
    if a and b and a:match("^party%dtarget$") then return OTHERS and OTHERS[a] == b end
    return oU(a, b)
end
SetPortraitTexture = function(tex, unit) tex.__tex = "PORTRAIT:" .. unit; PORTRAITS[#PORTRAITS + 1] = unit end
function pethit(n, school, flag) fire("UNIT_COMBAT", "target", "WOUND", flag or "", n, school or 1) end
''')
ex('tick(3); SWING = false; pethit(55)')
check(txt("out") == "55" and rgb("out") == C("pet") and ev('last("out").icon') == "PORTRAIT:pet", "your pet's swing: 55, its own colour, its face beside it (%s %s)" % (txt("out"), ev('last("out").icon')))
check(ev('last("out").size') < normal, "…a little smaller than yours")
ex('SWING = true; pethit(70)')
check(txt("out") == "70" and ev('last("out").icon') != "PORTRAIT:pet", "you swinging too: a physical hit is yours")
ex('SWING = false; fire("UNIT_SPELLCAST_SUCCEEDED", "pet", "Cast-9", 3110); C_Spell.GetSpellTexture = (function(o) return function(id) if id == 3110 then return 135809 end return o(id) end end)(C_Spell.GetSpellTexture); fire("UNIT_SPELLCAST_SUCCEEDED", "pet", "Cast-9", 3110); pethit(38, 4)')
check(txt("out") == "38" and ev('last("out").icon') == 135809 and ev('last("out").size') < normal, "your imp's Firebolt: its icon, the fire colour, smaller")
ex('pethit(90, 1, "CRITICAL")')
check(txt("out") == "90!" and rgb("out") == C("petCrit"), "your pet's crit: 90!, deeper orange")
# in a group: its swings only if no one else is on that mob
ex('GROUP = true; OTHERS = { party1target = "target" }; n = #LOG; pethit(56)')
check(ev('#LOG') == ev('n'), "in a group, someone else on it too: a physical hit can't be told – not shown")
ex('OTHERS = {}; n = #LOG; pethit(57)')
check(ev('#LOG') == ev('n') + 1 and ev('last("out").icon') == "PORTRAIT:pet", "…no one else on it: your pet's")
ex('GROUP = false')
# on another mob: its nameplate's unit, heard on its own
ex(r'''
PLATE5 = CreateFrame("Frame", nil, UIParent); PLATE5.namePlateUnitToken = "nameplate5"
C_NamePlate.GetNamePlates = function() return { PLATE5 } end
PETON = "nameplate5"; fire("UNIT_TARGET", "pet")
''')
check(ev('NS.Flow.petUnit') == "nameplate5", "your pet on another mob: its nameplate's unit watched")
ex('n = #LOG; fire("UNIT_COMBAT", "nameplate5", "WOUND", "", 61, 1)')
check(ev('#LOG') == ev('n') + 1 and txt("out") == "61" and ev('last("out").icon') == "PORTRAIT:pet", "…its swing there: shown")
ex('n = #LOG; fire("UNIT_COMBAT", "nameplate5", "WOUND", "", 300, 16)')
check(ev('#LOG') == ev('n'), "…a frost bolt on it (not its): not shown")
ex('n = #LOG; fire("UNIT_COMBAT", "nameplate7", "WOUND", "", 61, 1)')
check(ev('#LOG') == ev('n'), "…another mob's hits: not")
ex('NS.Flow.SetWhere("target"); C_NamePlate.GetNamePlateForUnit = (function(o) return function(u) if u == "nameplate5" then return PLATE5 end return o(u) end end)(C_NamePlate.GetNamePlateForUnit); fire("UNIT_COMBAT", "nameplate5", "WOUND", "", 62, 1)')
check(ev('select(2, last("out").line:GetPoint(1)) == PLATE5'), "…over your target chosen: rising from that mob's nameplate")
ex('NS.Flow.SetWhere("lane"); fire("NAME_PLATE_UNIT_REMOVED", "nameplate5"); C_NamePlate.GetNamePlates = function() return {} end; tick(0.2)')
check(ev('NS.Flow.petUnit') is None, "its nameplate gone: not watched")
ex('PETON = "target"; fire("UNIT_TARGET", "pet")')
check(ev('NS.Flow.petUnit') is None, "back on your target: heard as your target")
# a fight: the pet's share
ex('fire("PLAYER_REGEN_DISABLED"); hit("target", "WOUND", "", 1000, 16); SWING = false; pethit(500); tick(10); fire("PLAYER_REGEN_ENABLED")')
check("1500 damage" in txt("note") and "pet 500" in txt("note"), "after a fight: yours and your pet's (%s)" % txt("note"))
# off: its hits not shown (and not taken for yours)
ex('NS.db.flowPet = false; n = #LOG; pethit(58)')
check(ev('#LOG') == ev('n'), "\"Your pet's hits\" unticked: not shown")
ex('NS.db.flowPet = true; PET = false')

# Your hits on other mobs (Arcane Explosion, Blizzard …): each nameplate's – yours just after your cast in that school,
# your channel's ticks, or (alone) on a mob that's fighting you; never your target twice, nor a friend
ex(r'''
NS.Flow.Clear(); GROUP = false; SWING = false; THREAT = {}
FOES = { nameplate8 = true, nameplate9 = true, nameplate3 = true }
UnitCanAttack = function(a, u) return FOES[u] == true end
UnitThreatSituation = function(a, u) return THREAT[u] end
local oUU = UnitIsUnit
UnitIsUnit = function(a, b) if a == "nameplate3" and b == "target" then return true end return oUU(a, b) end
PLATE8 = CreateFrame("Frame", nil, UIParent)
C_NamePlate.GetNamePlateForUnit = (function(o) return function(u) if u == "nameplate8" then return PLATE8 end return o(u) end end)(C_NamePlate.GetNamePlateForUnit)
C_Spell.IsSpellHarmful = (function(o) return function(id) return id == 1449 or o(id) end end)(C_Spell.IsSpellHarmful)
C_Spell.IsSpellHarmful = (function(o) return function(id) return id == 10 or o(id) end end)(C_Spell.IsSpellHarmful)
C_Spell.GetSpellTexture = (function(o) return function(id) if id == 1449 then return 136116 end if id == 10 then return 135857 end return o(id) end end)(C_Spell.GetSpellTexture)
C_Spell.GetSpellName = (function(o) return function(id) if id == 1449 then return "Arcane Explosion" end if id == 10 then return "Blizzard" end return o(id) end end)(C_Spell.GetSpellName)
function aoe(u, n, school, flag) fire("UNIT_COMBAT", u, "WOUND", flag or "", n, school or 64) end
''')
check(ev('NS.Flow.hearingAoe') is True, "on: every nameplate's hits heard")
ex('tick(3); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-20", 1449); n = #LOG; aoe("nameplate8", 207); aoe("nameplate9", 300, 64, "CRITICAL")')
check(ev('#LOG') == ev('n') + 2 and ev('LOG[#LOG - 1].text') == "207" and ev('last("out").text') == "300!" and ev('last("out").icon') == 136116,
      "Arcane Explosion on two mobs: both, with its icon")
check(ev('LOG[#LOG - 1].size') < normal and ev('last("out").size') == normal and ev('NS.Flow.schoolOf[1449]') == 64,
      "…a little smaller than your target's, the crit not big (%s, %s); arcane known by its name" % (ev('LOG[#LOG - 1].size'), ev('last("out").size')))
ex('n = #LOG; aoe("nameplate3", 199)')
check(ev('#LOG') == ev('n'), "…on your target's nameplate: not twice (your target's own news shows it)")
ex('n = #LOG; FOES.nameplate9 = nil; aoe("nameplate9", 150); FOES.nameplate9 = true')
check(ev('#LOG') == ev('n'), "…a friend's nameplate: nothing")
ex('tick(2); n = #LOG; aoe("nameplate8", 120)')
check(ev('#LOG') == ev('n'), "alone, long after your cast, the mob not fighting you: not yours")
ex('THREAT.nameplate8 = 1; n = #LOG; aoe("nameplate8", 121)')
check(ev('#LOG') == ev('n') + 1, "alone, a mob fighting you (your DoT, your area spell): yours")
# in a group: only just after your cast (its school, once known) or your channel
ex('GROUP = true; OTHERS = {}; n = #LOG; aoe("nameplate8", 122)')
check(ev('#LOG') == ev('n'), "in a group, no cast of yours: others' hits left out")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-21", 1449); n = #LOG; aoe("nameplate8", 90, 1); aoe("nameplate9", 205)')
check(ev('#LOG') == ev('n') + 1 and ev('last("out").text') == "205", "…just after your cast: its arcane hit yours, a warrior's swing not")
ex('NS.Flow.schoolOf[1449] = 64; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-22", 1449); n = #LOG; aoe("nameplate8", 300, 16); aoe("nameplate8", 210, 64)')
check(ev('#LOG') == ev('n') + 1 and ev('last("out").text') == "210", "…its school known (arcane): a frost hit then isn't yours")
ex('tick(2); fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-23", 5143); n = #LOG; tick(0.3); aoe("nameplate9", 76, 4)')
check(ev('#LOG') == ev('n'), "a channel whose school isn't known: a hit as it begins (before its first tick) – not its")
ex('tick(0.7); aoe("nameplate9", 77, 64)')
check(ev('#LOG') == ev('n') + 1 and ev('last("out").icon') == 136096, "…its tick a second in, on another mob: yours, its icon")
ex('tick(0.5); n = #LOG; aoe("nameplate9", 78, 64)')
check(ev('#LOG') == ev('n'), "…a hit half-way between two ticks: not its")
ex('tick(0.5); n = #LOG; aoe("nameplate9", 79, 4); aoe("nameplate8", 80, 64)')
check(ev('#LOG') == ev('n') + 1 and ev('last("out").text') == "80", "…once learnt (arcane): a fire hit on the beat isn't its")
ex('fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-23", 5143); tick(1)')
# your Blizzard as a shaman's Magma Totem pulses (fire, on every mob): the totem's hits never yours – Blizzard is frost
ex('fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-B", 10); n = #LOG; tick(0.4); aoe("nameplate8", 54, 4); aoe("nameplate9", 54, 4); hit("target", "WOUND", "", 54, 4)')
check(ev('#LOG') == ev('n') and ev('NS.Flow.schoolOf[10]') == 16, "Blizzard in a group: a Magma Totem's fire pulse on the mobs and your target – not yours")
ex('tick(0.6); aoe("nameplate8", 53, 16); aoe("nameplate9", 53, 16); hit("target", "WOUND", "", 53, 16)')
check(ev('#LOG') == ev('n') + 3 and ev('last("out").icon') == 135857, "…its frost ticks: yours, on each mob and your target, the Blizzard icon")
ex('for i = 1, 4 do NS.Flow.Vote(10, 4) end')
check(ev('NS.Flow.schoolOf[10]') == 16, "…a school known by its name: no stray hits change it")
ex('fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-B", 10); tick(2)')
# a Frostbolt hits one mob: another mage's Blizzard ticks on the others just then aren't yours
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-FB", 116); n = #LOG; aoe("nameplate8", 55, 16)')
check(ev('#LOG') == ev('n'), "your Frostbolt (one mob): another's frost hit on a mob beside it – not yours")
ex('tick(2); NS.Flow.lastHarm = nil')
# not known by its name, in a group: only once learnt from its hit on your target
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-U", 999); n = #LOG; aoe("nameplate8", 56, 8)')
check(ev('#LOG') == ev('n'), "in a group, a cast WatchX doesn't know yet: a nature hit on another mob – not taken for it")
ex('tick(2); GROUP = false')
# the game's numbers: the icon over each mob it hit; the fight's damage counts them; off: none
ex('NS.Flow.SetWhere("game"); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-24", 1449); aoe("nameplate8", 211)')
check(ev('select(2, last("out").line:GetPoint(1)) == PLATE8') and txt("out") in ("", None), "the game's numbers: the icon rising from the mob it hit, no number of ours")
check(ev('select(5, last("out").line:GetPoint(1))') <= ev('last("out").line.h') / 2 - 8 + 6.01,
      "…just over its nameplate (%s)" % ev('select(5, last("out").line:GetPoint(1))'))
ex('Y0 = select(5, last("out").line:GetPoint(1)); X0 = (select(4, last("out").line:GetPoint(1))); tick(1.5, 0.1)')
check(ev('select(5, last("out").line:GetPoint(1)) - Y0') < 50, "…rising a little, as the game's own do (%s)" % ev('select(5, last("out").line:GetPoint(1)) - Y0'))
check(ev('X0') != 0 and abs(ev('X0')) <= 42 and abs(ev('(select(4, last("out").line:GetPoint(1)))')) > abs(ev('X0')),
      "…scattered to a side, drifting out a little (%s)" % ev('X0'))
ex('math.randomseed(7); tick(3); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-24b", 1449); XS = {}; for i = 1, 8 do aoe("nameplate8", 100 + i); XS[i] = (select(4, last("out").line:GetPoint(1))) end')
xs8 = [round(ev('XS[%d]' % i)) for i in range(1, 9)]
check(len(set(xs8)) > 1 and any(x < 0 for x in xs8) and any(x > 0 for x in xs8), "…mobs in a heap: their numbers spread, both sides (%s)" % xs8)
ex('NS.Flow.SetWhere("lane"); tick(5); fire("PLAYER_REGEN_DISABLED"); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-25", 1449); aoe("nameplate8", 400); aoe("nameplate9", 600); tick(10); fire("PLAYER_REGEN_ENABLED")')
check("1000 damage" in txt("note"), "after a fight: the other mobs' hits in your damage (%s)" % txt("note"))
ex('NS.db.flowAoe = false; NS.Flow.Refresh(); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-26", 1449); n = #LOG; aoe("nameplate8", 212)')
check(ev('#LOG') == ev('n') and ev('NS.Flow.hearingAoe') is False, "\"Your hits on other mobs too\" off: not heard, none")
ex('NS.db.flowAoe = nil; NS.Flow.Refresh(); THREAT = {}')
check('"Your hits on other mobs too"' in open("../CombatFlow.lua", encoding="utf-8").read(), "its switch on the Combat text page")
uitext = ui_source()
check('{ "Combat text: your area spells on every mob"' in uitext and 'Tick("…your hits on other mobs too"' in uitext
      and "area spells on every mob" in open("../README.md", encoding="utf-8").read(), "What's new, the setup guide, README")

# eating and drinking: each tick, with the food's / the drink's icon – from your health and mana as they rise
ex(r'''
clearLanes()
HPV, MPV, EAT = 1000, 500, nil
UnitHealth = function(u) return HPV end
local oP = UnitPower
UnitPower = function(u, t) if u == "player" and t == 0 then return MPV end return oP(u, t) end
NS.EatingNow = function() return EAT end
fire("PLAYER_REGEN_ENABLED")
''')
ex('EAT = { hp = 133950 }; n = #LOG; for i = 1, 4 do tick(2); HPV = HPV + 61; fire("UNIT_HEALTH", "player") end')
check(ev('#LOG') == ev('n') + 4 and txt("in") == "+61" and ev('last("in").icon') == 133950 and rgb("in") == C("healIn"),
      "eating: each of 4 ticks, +61 with the food's icon (%d)" % (ev('#LOG') - ev('n')))
ex('n = #LOG; fire("UNIT_COMBAT", "player", "HEAL", "", 61, 2)')
check(ev('#LOG') == ev('n'), "…the game's word on a tick too: not shown twice")
ex('EAT = { mp = 132794 }; n = #LOG; for i = 1, 3 do tick(2); MPV = MPV + 120; fire("UNIT_POWER_UPDATE", "player", "MANA") end')
check(ev('#LOG') == ev('n') + 3 and txt("in") == "+120 Mana" and ev('last("in").icon') == 132794, "drinking: +120 Mana each tick, the drink's icon")
ex('n = #LOG; fire("UNIT_COMBAT", "player", "ENERGIZE", "", 120, 0)')
check(ev('#LOG') == ev('n'), "…not twice")
ex('EAT = nil; n = #LOG; tick(2); HPV = HPV + 20; fire("UNIT_HEALTH", "player"); MPV = MPV + 30; fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(ev('#LOG') == ev('n'), "not eating: your regen isn't shown")
ex('EAT = { hp = 133950 }; n = #LOG; HPV = HPV - 300; fire("UNIT_HEALTH", "player")')
check(ev('#LOG') == ev('n'), "health going down while eating: nothing")
ex('EAT = nil')
# the game hides your health from addons (Forever may): a tick's worth from the food's own words, once a tick
ex(r"""
HSECRET = {}; SECRET = SECRET or {}
local oS = issecretvalue
issecretvalue = function(v) if v == HSECRET then return true end return oS and oS(v) or false end
UnitHealth = function(u) return HSECRET end
NS.EatingTicks = function() return EAT and EAT.hp and { hp = { amount = 61, period = 3 } } or nil end
EAT = { hp = 133950 }; n = #LOG
for i = 1, 3 do tick(3); fire("UNIT_HEALTH", "player"); tick(0.5); fire("UNIT_HEALTH", "player") end
""")
check(ev('#LOG') == ev('n') + 3 and txt("in") == "+61" and ev('last("in").icon') == 133950,
      "health hidden by the game: +61 a tick from the food's words – once a tick, not on its regen between (%d)" % (ev('#LOG') - ev('n')))
ex('CHATLINES = {}; NS.Flow.why = 3; tick(3); fire("UNIT_HEALTH", "player")')
check(any("the game hides your health" in str(l) for l in ev('CHATLINES').values()), "/wx flow why: says so for an eating tick")
ex('NS.Flow.why = nil; EAT = nil; UnitHealth = function(u) return HPV end; NS.EatingTicks = nil')

# crits: bigger, in and out; the sizes your own
ex('clearLanes(); hit("player", "WOUND", "", 100); N1 = last("in").size; hit("player", "WOUND", "CRITICAL", 300); C1 = last("in").size')
check(ev('C1') >= ev('N1') * 1.7, "a crit on you: %d against %d – 175%%" % (ev('C1'), ev('N1')))
ex('NS.db.flowSize = 24; NS.db.flowCrit = 2.2; hit("player", "WOUND", "", 100); N2 = last("in").size; hit("target", "WOUND", "CRITICAL", 999, 4); C2 = last("out").size')
check(ev('N2') == 24 and ev('C2') == 53, "Text size 24, Crits 220%%: %d and %d" % (ev('N2'), ev('C2')))
ex('NS.db.flowCritIn = 1; hit("player", "WOUND", "CRITICAL", 300); CI = last("in").size; CIB = last("in").line.big; hit("target", "WOUND", "CRITICAL", 998, 4); CO = last("out").size')
check(ev('CI') == 24 and not ev('CIB') and ev('CO') == 53, "Crits: to you 100%%: a crit on you as big as a hit, no pop (%s); yours still 220%% (%s)" % (ev('CI'), ev('CO')))
ex('NS.db.flowCritIn = nil')
ex('NS.db.flowSize = nil; NS.db.flowCrit = nil')
ex('clearLanes(); hit("player", "WOUND", "CRITICAL", 301); Z = last("in").line.__scale')
check(ev('Z') <= 1.5, "…a crit's pop: at most 1.5 times its size as it comes (%s)" % ev('Z'))
ex('hit("player", "HEAL", "CRITICAL", 12)')
check(txt("in") == "+12" and ev('last("in").size') == ev('N1'), "a crit heal on you: not big (%s)" % ev('last("in").size'))
ex('LOG = {}; NS.Flow.Sample(); tick(0.5, 0.1)')
check(ev('#LOG') == 4, "a size changed: a hit and a crit in each lane to see it")

# hidden numbers: still drawn
ex('HID = 555; local o = issecretvalue; issecretvalue = function(v) return v == HID or o(v) end; hit("player", "WOUND", "", HID)')
check(txt("in") == "-555", "a number hidden from addons: drawn all the same (%s)" % txt("in"))
ex('issecretvalue = function(v) return false end')

# a fight: damage, DPS, how long
ex('tick(3); fire("PLAYER_REGEN_DISABLED"); hit("target", "WOUND", "", 1000); tick(5); hit("target", "WOUND", "", 1000); tick(5); fire("PLAYER_REGEN_ENABLED")')
check("2000 damage" in txt("note") and "200 DPS" in txt("note") and "0:10" in txt("note"), "after a fight: 2000 damage · 200 DPS · 0:10 (%s)" % txt("note"))

# what you get
ex(r'fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:4306::::::::|h[Silk Cloth]|h|rx2.")')
check(txt("note") == "Silk Cloth ×2" and ev('last("note").icon') == 132905, "loot: Silk Cloth ×2 with its icon (%s)" % txt("note"))
ex('HAVE[4306] = 14; tick(0.5)')
check("(14)" in str(ev('last("note").line.fs:GetText()')), "…a moment later: how many you have (14)")
ex(r'fire("CHAT_MSG_LOOT", "You receive loot: |cffff8000|Hitem:19019::::::::|h[Thunderfury]|h|r.")')
check(txt("note") == "Thunderfury" and rgb("note") == [1, 0.5, 0], "one item: its name in its quality's colour")
ex(r'n = #LOG; fire("CHAT_MSG_LOOT", "Bob receives loot: |cffffffff|Hitem:4306::::::::|h[Silk Cloth]|h|r.")')
check(ev('#LOG') == ev('n'), "someone else's loot: not yours, not shown")
ex('MONEY = 12345; fire("PLAYER_MONEY")')
check(ev('strip(last("note").text)') == "+1g 23s 45c" and rgb("note") == C("money"), "money in: +1g 23s 45c, gold (%s)" % ev('strip(last("note").text)'))
check(ev('last("note").icon') == "Interface\\Icons\\INV_Misc_Coin_01", "…a gold coin beside it")
ex('MONEY = 12000; fire("PLAYER_MONEY")')
check(ev('strip(last("note").text)') == "-3s 45c" and rgb("note") == C("spend"), "money out: -3s 45c, red")
ex('MONEY = 12080; fire("PLAYER_MONEY")')
check(ev('strip(last("note").text)') == "+80c" and ev('last("note").icon') == "Interface\\Icons\\INV_Misc_Coin_05", "80 copper: +80c – not a coin picture that reads as a 0")
ex('MONEY = 22080; fire("PLAYER_MONEY")')
check(ev('strip(last("note").text)') == "+1g", "a gold: +1g")
ex('XP = 24340; fire("PLAYER_XP_UPDATE", "player")')
check(txt("note").startswith("+340 XP") and ("22660 to go" in txt("note") or "22 660 to go" in txt("note")),
      "XP: +340 and how much to go (%s)" % txt("note"))
ex('fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Stormwind increased by 25.")')
check(txt("note").startswith("+25 Stormwind") and "Honored 38%" in txt("note") and rgb("note") == C("rep"), "reputation: +25 Stormwind (Honored 38%%) – %s" % txt("note"))
ex('fire("CHAT_MSG_COMBAT_FACTION_CHANGE", "Reputation with Stormwind decreased by 10.")')
check(txt("note").startswith("-10 Stormwind") and rgb("note") == C("repDown"), "reputation down: -10, red")
ex('fire("CHAT_MSG_COMBAT_HONOR_GAIN", "Grunt dies, honorable kill Rank: Scout (Estimated Honor Points: 12)")')
check(txt("note").startswith("+12 Honor") and "Grunt" in txt("note"), "honor: +12 and for whom (%s)" % txt("note"))
ex('fire("CHAT_MSG_SKILL", "Your skill in Cooking has increased to 75.")')
check(txt("note") == "Cooking 75", "a skill up: Cooking 75")
ex('LVL = 32; fire("PLAYER_LEVEL_UP", 32)')
check(txt("note") == "Level 32!" and ev('last("note").size') > ev('NS.Flow.Lane("note") and 15'), "a new level: big")

# each off on its own
ex('NS.db.flowLoot = false; n = #LOG; fire("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:4306::::::::|h[Silk Cloth]|h|r.")')
check(ev('#LOG') == ev('n'), "Loot unticked: no loot lines")
ex('NS.db.flowLoot = true; NS.db.flowIn = false; n = #LOG; hit("player", "WOUND", "", 99)')
check(ev('#LOG') == ev('n'), "Hits on you unticked: none")
ex('NS.db.flowIn = true')

# a line done: back in its lane's pool
ex('hit("player", "WOUND", "", 77); L1 = last("in").line; lane = NS.Flow.Lane("in"); was = lane.n; NS.Flow.Finish(L1)')
check(ev('lane.n') == ev('was') - 1 and not ev('L1:IsShown()'), "a line done: hidden, used again")
ex('hit("player", "WOUND", "", 50)')
check(ev('last("in").line == L1'), "…the next one reuses it")

# a flood: at most 16 at once (a crit still gets in)
ex('for i = 1, 30 do hit("player", "WOUND", "", 10 + i) end')
check(ev('NS.Flow.Lane("in").n') <= 16, "a flood: at most 16 lines up at once (%s)" % ev('NS.Flow.Lane("in").n'))
ex('n = #LOG; hit("player", "WOUND", "CRITICAL", 999)')
check(ev('#LOG') == ev('n') + 1, "…a crit still shown")

# Unlock bars: each lane a box to drag, snapping like the others
ex('NS.StartMove(true)')
check(all(ev('WatchX%s.box:IsShown() and WatchX%s:IsMouseEnabled() ~= false' % (n, n)) for n in ("FlowIn", "FlowOut", "FlowNote")), "Unlock bars: each lane a box to drag")
check(ev('NS.IsMoving()') and "Combat text" in str(ev('WatchXFlowInLabel and WatchXFlowInLabel.text and WatchXFlowInLabel.text:GetText() or WatchXFlowIn.label and "Combat text"')), "…its name over it")
ex('WatchXFlowIn:GetScript("OnMouseWheel")(WatchXFlowIn, 1)')
check(abs(ev('NS.db.flowScale["in"]') - 1.1) < 0.01, "…the wheel: its size (110%)")
ex('OUT0 = WatchXFlowOut:GetScale(); NS.Flow.SetLaneScale("in", 1.5)')
check(abs(ev('WatchXFlowIn:GetScale()') - 1.5) < 0.01 and abs(ev('WatchXFlowOut:GetScale()') - ev('OUT0')) < 0.01,
      "Size: to you – the hits on you bigger (150%%), yours as they were (%s)" % ev('WatchXFlowOut:GetScale()'))
ex('NS.Flow.SetLaneScale("in", 9)')
check(abs(ev('NS.db.flowScale["in"]') - 2) < 0.01, "…up to 200%")
ex('NS.Flow.SetLaneScale("in", 1)')
ex('WatchXFlowOut:GetScript("OnDragStart")(WatchXFlowOut); WatchXFlowOut:GetScript("OnDragStop")(WatchXFlowOut)')
check(ev('NS.db.flowoutPoint ~= nil'), "…dragged: its place kept")
ex('NS.StopMove()')
check(not ev('WatchXFlowIn.box:IsShown()'), "locked: the boxes away")
ui = ui_source()
check('"WatchXFlowIn", "WatchXFlowOut", "WatchXFlowNote"' in ui and 'WatchXFlowIn = { "Combat text"' in ui, "snaps with the others; right-click menu")

# "The game's own numbers on your target": those left to the game (they land with the bolt), the rest WatchX's
ex('clearLanes(); NS.db.flowGame = true; NS.Flow.Refresh()')
check(ev('CV.floatingCombatTextCombatDamage_v2') == "1" and ev('CV.floatingCombatTextPetMeleeDamage_v2') == "1" and ev('CV.floatingCombatTextCombatHealing_v2') == "1",
      "the game's own numbers on your target: back on (damage, pet, healing)")
check(ev('CV.enableFloatingCombatText') == "0" and not ev('CombatText:IsShown()'), "…the words over you still WatchX's")
check(ev('NS.db.flowWas.floatingCombatTextCombatDamage_v2') == "1" and ev('NS.db.flowWas.enableFloatingCombatText') == "1", "…what they were kept, for when it's off")
ex('CV.floatingCombatTextCombatDamage_v2 = "0"; CV.floatingCombatTextCombatHealing_v2 = "0"; NS.Flow.Refresh()')
check(ev('CV.floatingCombatTextCombatDamage_v2') == "1" and ev('CV.floatingCombatTextCombatHealing_v2') == "1",
      "another PC where the game's numbers were off: switched on (each login)")
ex('PLATE_ON = false; fire("PLAYER_REGEN_DISABLED"); n = #LOG; hit("target", "WOUND", "", 500, 16); hit("player", "WOUND", "", 40)')
check(ev('#LOG') == ev('n') + 1 and ev('last().k') == "in", "your hit: drawn by the game (no nameplate: no icon) – a hit on you: WatchX's")
ex('tick(5); fire("PLAYER_REGEN_ENABLED")')
check("500 damage" in txt("note"), "…your damage still summed after the fight (%s)" % txt("note"))
ex('NS.db.flowGame = false; NS.Flow.Refresh()')
check(ev('CV.floatingCombatTextCombatDamage_v2') == "0" and ev('NS.db.flowWas.floatingCombatTextCombatDamage_v2') == "1", "unticked: off again, what it was kept")

# off: the game's own back as it was
ex('NS.db.flowWas.floatingCombatTextCombatHealing_v2 = "0"; NS.Flow.Set(false)')
check(ev('CV.enableFloatingCombatText') == "1" and ev('CV.floatingCombatTextCombatDamage_v2') == "1" and ev('CV.floatingCombatTextCombatHealing_v2') == "0",
      "off: the game's own back – as it was (healing was off: stays off)")
check(ev('CombatText:IsShown()'), "…the words over you back")
check(ev('NS.db.flowWas') is None and not ev('WatchXFlowIn:IsShown()'), "…the lanes away")
# an old "The game's own off" unticked (the switch is gone – OFF read as "the game's own on"): off all the same
ex('NS.db.flowBlizz = false; NS.Flow.Set(true)')
check(ev('CV.enableFloatingCombatText') == "0" and ev('CV.floatingCombatTextCombatDamage_v2') == "0",
      "combat text on: the game's own off – an old unticked switch for it no longer counts")
ex('NS.db.flowBlizz = nil')
# in a fight: not touched until after
ex('InCombatLockdown = function() return true end; NS.Flow.Set(false)')
check(ev('CV.enableFloatingCombatText') == "0", "switched off in a fight: the game's own back after it")
ex('InCombatLockdown = function() return false end; fire("PLAYER_REGEN_ENABLED")')
check(ev('CV.enableFloatingCombatText') == "1", "…the fight over: back")

# /wx flow: on and a test
ex('clearLanes()')
ex('LOG = {}; SlashCmdList.WATCHX("flow"); tick(5, 0.1)')
check(ev('NS.db.flowOn') == True and ev('#LOG') >= 10, "/wx flow: on, a test of each (%d lines)" % ev('#LOG'))
check(len(set(ev('LOG[%d].k' % i) for i in range(1, ev('#LOG') + 1))) == 3, "…in all three lanes")
ex('SlashCmdList.WATCHX("flow off")')
check(ev('NS.db.flowOn') == False, "/wx flow off")

# your buffs and debuffs: a new one (+), one renewed while you have it (Arcane Intellect again: the game calls it a
# change), one going (-); what you had before a reload read quietly – its renewal and its going show too
ex(r"""
NS.Flow.Set(true); NS.db.flowAuras = true; clearLanes()
AURAS = { [7] = { auraInstanceID = 7, name = "Mark of the Wild", icon = 136078, isHelpful = true, duration = 1800, expirationTime = 2000 } }
C_UnitAuras = C_UnitAuras or {}
C_UnitAuras.GetAuraDataByIndex = function(u, i, f) if u ~= "player" or f ~= "HELPFUL" then return nil end local k = 0 for _, a in pairs(AURAS) do k = k + 1; if k == i then return a end end end
C_UnitAuras.GetAuraDataByAuraInstanceID = function(u, inst) return u == "player" and AURAS[inst] or nil end
fire("PLAYER_ENTERING_WORLD")
""")
check(ev('NS.Flow.auras[7] ~= nil'), "buffs you had (a reload): read, quietly")
ex('n = #LOG; AURAS[9] = { auraInstanceID = 9, name = "Arcane Intellect", icon = 135932, isHelpful = true, duration = 1800, expirationTime = 2100 }; fire("UNIT_AURA", "player", { addedAuras = { AURAS[9] } })')
check(txt("in") == "+Arcane Intellect" and ev('last("in").icon') == 135932, "a new buff: +Arcane Intellect, its icon")
ex('n = #LOG; AURAS[9].expirationTime = 3900; fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 9 } })')
check(ev('#LOG') == ev('n') + 1 and txt("in") == "+Arcane Intellect", "cast again while you have it: +Arcane Intellect again")
ex('n = #LOG; fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 9 } })')
check(ev('#LOG') == ev('n'), "…a change with the same end (a stack, a tooltip): nothing")
ex('AURAS[7].expirationTime = 3800; fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 7 } })')
check(txt("in") == "+Mark of the Wild", "one you had before the reload, renewed: shown")
ex('AURAS[7] = nil; fire("UNIT_AURA", "player", { removedAuraInstanceIDs = { 7 } })')
check(txt("in") == "-Mark of the Wild", "…and its going")
ex('n = #LOG; fire("UNIT_AURA", "player", { addedAuras = { { auraInstanceID = 11, name = "Stealth", icon = 1, isHelpful = true, duration = 0 } } })')
check(ev('#LOG') == ev('n'), "one with no end (a form, Stealth): not")
ex('NS.db.flowAuras = false; n = #LOG; AURAS[9].expirationTime = 5000; fire("UNIT_AURA", "player", { updatedAuraInstanceIDs = { 9 } })')
check(ev('#LOG') == ev('n'), "unticked: none")
ex('NS.db.flowAuras = nil; NS.Flow.Set(false)')

# its page
ex('NS.OpenWindow("flow")')
check(ev('WatchXFlowOptions:IsShown()') and ev('NS.SettingsShown()') == "flow", "Settings > Combat text: its page")
labels = [str(f.GetText(f)) for f in ev('(function() local t = {} for _, f in ipairs(FRAMES) do if f.__kind == "FontString" and type(f.__text) == "string" then t[#t + 1] = f end end return t end)()').values()]
for want in ("Text size", "Crits: from you", "Crits: to you", "Size: to you", "Size: from you", "Your hits on a mob", "Icon beside the number", "As your spells land", "Your pet's hits", "Hits and heals on you", "Your hits and heals", "Loot", "Reputation", "After a fight: damage and DPS"):
    check(want in labels, "…a switch: " + want)

# where your hits show: one of three, picked from a list (the chosen one ticked), and the Test button up top showing it
pg = 'WatchXFlowOptions'
check(ev(pg + '.test ~= nil') and ev('select(5, %s.test:GetPoint(1)) > select(5, %s.where:GetPoint(1))' % (pg, pg)),
      "a Test button at the top of the page (over the choice)")
ex('NS.Flow.SetWhere("target"); ' + pg + '.where.Paint()')
check("Over your target" in str(ev(pg + '.where:GetText()')), "Your hits on a mob: Over your target, the first choice (%s)" % ev(pg + '.where:GetText()'))
ex(pg + '.where:GetScript("OnClick")(' + pg + '.where)')
rows = [str(ev('WatchXMenu.buttons[%d]:GetText()' % i)) for i in range(1, int(ev('#WatchXMenu.buttons')) + 1) if ev('WatchXMenu.buttons[%d]:IsShown()' % i)]
check(len(rows) == 3 and "ReadyCheck" in rows[0] and "Over your target" in rows[0] and "The game's numbers" in rows[1] and "In your own place" in rows[2],
      "…a click: the three, the chosen one ticked")
ex('for i = 1, #WatchXMenu.buttons do local b = WatchXMenu.buttons[i]; if b:IsShown() and tostring(b:GetText()):find("The game", 1, true) then b:GetScript("OnClick")(b) break end end')
check(ev('NS.db.flowGame == true') and ev('NS.Flow.Where()') == "game" and "The game's numbers" in str(ev(pg + '.where:GetText()')), "…the game's numbers picked: kept, shown on the button")
ex('NS.Flow.SetWhere("lane")')
# Test, the game's numbers with no target: a stand-in mob, the icons on it, hits on you in their lane
ex('NS.Flow.SetWhere("game"); clearLanes(); PLATE_ON = false; LOG = {}; ' + pg + '.test:GetScript("OnClick")(' + pg + '.test); tick(7, 0.1)')
check(ev('NS.db.flowOn') == True, "Test: combat text on to show it")
outs = ev('(function() local t = {} for _, e in ipairs(LOG) do if e.k == "out" then t[#t + 1] = select(2, e.line:GetPoint(1)) == WatchXFlowDummy and (e.text == nil or e.text == "") end end return t end)()')
outs = list(outs.values())
check(ev('WatchXFlowDummy ~= nil') and len(outs) >= 6 and all(outs), "…no target: a stand-in target, the icons on it, no numbers of ours (%d)" % len(outs))
check(ev('WatchXFlowDummy:IsShown() and WatchXFlowDummy.hp < 100'), "…its health going down as you hit it")
check(any(ev('LOG[%d].k' % i) == "in" for i in range(1, ev('#LOG') + 1)), "…hits on you: their lane")
ex('tick(3, 0.5)')
check(not ev('WatchXFlowDummy:IsShown()'), "…the test over: the stand-in gone")
ex('clearLanes(); PLATE_ON = true; LOG = {}; ' + pg + '.test:GetScript("OnClick")(' + pg + '.test); tick(7, 0.1)')
outs = list(ev('(function() local t = {} for _, e in ipairs(LOG) do if e.k == "out" then t[#t + 1] = select(2, e.line:GetPoint(1)) == PLATE end end return t end)()').values())
check(len(outs) >= 6 and all(outs) and not ev('WatchXFlowDummy:IsShown()'), "…a target: on its own nameplate, no stand-in")
ex('tick(3); NS.Flow.SetWhere("target"); clearLanes(); PLATE_ON = false; LOG = {}; ' + pg + '.test:GetScript("OnClick")(' + pg + '.test); tick(7, 0.1)')
outs = list(ev('(function() local t = {} for _, e in ipairs(LOG) do if e.k == "out" then t[#t + 1] = select(2, e.line:GetPoint(1)) == WatchXFlowDummy end end return t end)()').values())
check(len(outs) >= 6 and all(outs) and any(str(ev('LOG[%d].text' % i)) not in ("", "None") for i in range(1, ev('#LOG') + 1) if ev('LOG[%d].k' % i) == "out"),
      "Over your target, no target: your numbers on a stand-in")
ex('tick(3, 0.5); PLATE_ON = true')
ex('NS.Flow.SetWhere("lane"); clearLanes(); LOG = {}; ' + pg + '.test:GetScript("OnClick")(' + pg + '.test); tick(7, 0.1)')
outs = list(ev('(function() local t = {} for _, e in ipairs(LOG) do if e.k == "out" then t[#t + 1] = select(2, e.line:GetPoint(1)) == NS.Flow.Lane("out") end end return t end)()').values())
check(len(outs) >= 6 and all(outs), "In your own place: the right lane")
# the lanes the same: the newest at the bottom, the older ones pushed up
ex('NS.Flow.SetWhere("lane"); clearLanes(); for i = 1, 4 do hit("player", "WOUND", "", 40 + i) end')
ys = [ev('select(5, LOG[#LOG - 4 + %d].line:GetPoint(1))' % i) for i in range(1, 5)]
check(all(ys[i] > ys[i + 1] for i in range(3)) and ys[3] == 0, "a lane: the newest at its place, the older ones over it (%s)" % ys)
# its font: like the bars – set straight from the font's file (read back after a font object, the game gave WoW text)
ex(r'''
function methods:SetFont(f, s, fl) self.__own = { f, s, fl } return true end
function methods:SetFontObject(o) self.__own = nil end
function methods:GetFont() local t = self.__own or { "Fonts\\FRIZQT__.TTF", 16, "" } return t[1], t[2], t[3] end
function fnt(x) local a, b, c = x:GetFont() return tostring(a) .. "|" .. tostring(b) .. "|" .. tostring(c) end
function lastFont(k) return fnt(last(k).line.fs) end
function menuRows() local t = {} for _, r in ipairs(WatchXFontMenu.rows) do if r.__shown then t[#t + 1] = r end end return t end
function menuRow(k) for _, r in ipairs(menuRows()) do if r.key == k then return r end end end
''')
# (the harness kept no font before: each line fonted again)
ex('NS.db.barFont = nil; NS.db.flowFont = nil; NS.db.flowSize = 18; clearLanes(); for _, l in ipairs(NS.Flow.Lane("in").free) do l.fontKey = nil end; hit("player", "WOUND", "", 50)')
check(ev('lastFont("in")') == "Fonts\\ARIALN.TTF|21|OUTLINE", "font: like the bars – the game's bars' font, its points more as on the bars (%s)" % ev('lastFont("in")'))
ex('NS.SetBarFont("bebas"); hit("player", "WOUND", "", 51)')
check(ev('lastFont("in")').startswith(r"Interface\AddOns\WatchX\Media\Fonts\BebasNeue"), "…another font on the bars: the combat text's too, on a line used before (%s)" % ev('lastFont("in")'))
ex(pg + '.font:GetScript("OnClick")(' + pg + '.font)')
check(ev('WatchXFontMenu:IsShown()') and ev('menuRows()[1].key') == "bars" and "> Like the bars" in str(ev('menuRows()[1].words:GetText()')),
      "Font, under Look: the bars' list, \"Like the bars\" first and marked")
check("-1 206!" in str(ev('menuRow("cinzel").words:GetText()')), "…each written in itself, with a hit's number")
ex('local r = menuRow("cinzel"); r:GetScript("OnClick")(r); hit("player", "WOUND", "", 52)')
check(ev('NS.db.flowFont') == "cinzel" and ev('NS.db.barFont') == "bebas" and ev('WatchXFontMenu:IsShown()'),
      "…one picked: the combat text's own, the bars keep theirs (the list stays open)")
check(ev('lastFont("in")').startswith(r"Interface\AddOns\WatchX\Media\Fonts\Cinzel"), "…its lines in it (%s)" % ev('lastFont("in")'))
check("> Cinzel" in str(ev('menuRow("cinzel").words:GetText()')) and "Cinzel" in str(ev(pg + '.font:GetText()')), "…marked, and on the button")
ex('local r = menuRow("bars"); r:GetScript("OnClick")(r); hit("player", "WOUND", "", 53)')
check(ev('NS.db.flowFont') is None and ev('lastFont("in")').startswith(r"Interface\AddOns\WatchX\Media\Fonts\BebasNeue")
      and "Like the bars" in str(ev(pg + '.font:GetText()')) and "Bebas" in str(ev(pg + '.font:GetText()')), "…Like the bars again: the bars' (%s)" % ev(pg + '.font:GetText()'))
ex('NS.db.flowFont = "lsm:Gone Now"; hit("player", "WOUND", "", 54)')
check(ev('lastFont("in")').startswith(r"Interface\AddOns\WatchX\Media\Fonts\BebasNeue"), "…a font that's gone: the bars'")
ex('WatchXFontMenu:Hide(); NS.db.flowFont = nil; NS.SetBarFont("game")')
# nothing each frame once they're gone
ex('tick(5)')
check(not ev('NS.Flow.Busy()'), "all gone: the mover stops")
check('"Combat text: what hit you"' in ui, "What's new: what hit you")
check('"Combat text: its own font"' in ui and "**Combat text**" in open("../README.md", encoding="utf-8").read(), "What's new and README: its font")
check('"Combat text: a Test button, and where your hits show"' in ui and '"Combat text: each number rises with its icon"' in ui, "What's new")

check("The game's own off" not in labels, "…no \"The game's own off\" switch (OFF read as on)")
# In a fight: +Combat / -Combat, the killing blow and dispels, with their sounds – here, with combat text on or off
for want in ("+Combat / -Combat", "Killing blow", "Dispels", "    Your dispels", "    Dispelled off you", "Sound: +Combat", "Sound: killing blow", "Sound: dispelled off you"):
    check(want in labels, "In a fight: " + want.strip())
check(ev(pg + '.fightTest ~= nil'), "…its Test (+Combat, then -Combat)")
ex('function switchFor(text) for _, f in ipairs(FRAMES) do if f.nameFS and f.nameFS.GetText and f.nameFS:GetText() == text then return f end end end')
ex('NS.db.combatText = nil; NS.RefreshFlowPage(); local sw = switchFor("+Combat / -Combat"); SWWAS = sw:GetChecked(); sw:SetChecked(true); sw:GetScript("OnClick")(sw)')
check(not ev('SWWAS') and ev('NS.db.combatText') == True, "…+Combat / -Combat: off to start, a click: on")
ex('NS.db.combatText = nil')
check('{ "Combat text", "WatchX\'s own combat text' in ui and 'Tick("Combat text"' in ui and 'module("Combat text"' in ui, "What's new, the setup guide, the main page")
readme = open("../README.md", encoding="utf-8").read()
check("/wx flow" in readme, "README")
for word in ("Spy", "MikScrollingBattleText", "MSBT", "Parrot", "SCT"):
    check(word not in open("../CombatFlow.lua", encoding="utf-8").read(), "no other addon named: " + word)
# an AoE pull: 10 mobs with your numbers on them dying at once – each its own spot (not the first's moved to the 7th)
ex(r'''PINSEEN = {}
local pl = CreateFrame("Frame", nil, UIParent)
for i = 1, 10 do local p = NS.Flow.Pin(pl); if p then PINSEEN[p] = true end end
NPINS = 0; for _ in pairs(PINSEEN) do NPINS = NPINS + 1 end''')
check(ev('NPINS') == 10, "10 nameplates gone at once: 10 spots of their own (%s)" % ev('NPINS'))
check(errors(ev) == [], "no errors: " + str(errors(ev)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
