# Buff warnings, your own list: a buff on it you can cast yourself gets a Rebuff icon when you don't have it (it
# pulses, a click casts it); with that icon off, it's said instead (after dying, logging in, Inner Fire's charges used
# up) – out of a fight, after a few seconds, one line for all, again every 5 minutes. World buffs you can't cast: only
# when they run out. Another's version counts.
import sys
from harness import load, errors

lua, ex, ev = load()
ex('local show = NS.Notice; NS.Notice = function(m, c) WARNS[#WARNS+1] = m; return show(m, c) end')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
-- the spells you know, by name (the game finds a name only for a spell in your spellbook)
KNOWN = { ["power word: fortitude"] = "Power Word: Fortitude", ["inner fire"] = "Inner Fire" }
C_Spell.GetSpellInfo = function(x)
  if type(x) == "string" then local n = KNOWN[x:lower()]; return n and { name = n, iconID = 1 } or nil end
  return { name = "Spell" .. tostring(x), iconID = 1 }
end
GetSpellInfo = function(x) if type(x) == "string" then return KNOWN[x:lower()] end return "Spell" .. tostring(x) end
function A(name, id, left, dur)
  return { name = name, spellId = id, expirationTime = T + left, duration = dur, applications = 0, sourceUnit = "player" }
end
function missing() local t = {} for _, w in ipairs(WARNS) do if w:find("issing") then t[#t+1] = w end end return t end
function look(sec) for i = 1, math.floor(sec) do tick(1, 0.25); NS.CheckBuffs() end end
NS.db.buffCustom = { "Power Word: Fortitude", "inner fire", "Rallying Cry of the Dragonslayer", "Might of Stormwind" }
NS.db.warnInCity = true
NS.db.buffMissIcon = false   -- (1-10: the line in chat; the icons below)
WARNS = {}
''')
def miss(): return list(ev('missing()').values())

# 1. all there: nothing
ex('AURAS = { A("Power Word: Fortitude", 10938, 3000, 3600), A("Inner Fire", 10952, 500, 600) }; look(10)')
check(miss() == [], "all there: nothing " + str(miss()))

# 2. died: back to life with none of them -> one line for both, after a few seconds, not the world buffs
ex('DEAD = true; local o = UnitIsDeadOrGhost; UnitIsDeadOrGhost = function() return DEAD end; AURAS = {}; look(5); DEAD = false')
check(miss() == [], "dead: nothing " + str(miss()))
ex('look(2)')
check(miss() == [], "just back to life: not yet (a res can read empty for a moment) " + str(miss()))
ex('look(6)')
w = miss()
check(len(w) == 1 and "Power Word: Fortitude" in w[0] and "Inner Fire" in w[0], "back to life without them: one line, both " + str(w))
check(not any("Rallying" in x or "Stormwind" in x for x in w), "world buffs you can't cast: not said missing " + str(w))
check(len(w) == 1 and w[0].startswith("Missing: "), "as 'Missing: …' " + str(w))

# 3. not again at once; again after 5 minutes if still missing
ex('WARNS = {}; look(120)')
check(miss() == [], "not again within 5 minutes " + str(miss()))
ex('look(200)')
check(len(miss()) == 1, "again after 5 minutes, still missing " + str(miss()))

# 4. in a fight: never
ex('WARNS = {}; INFIGHT = true; COMBAT = true; look(400); COMBAT = false; INFIGHT = false; fire("PLAYER_REGEN_ENABLED")')
check(miss() == [], "in a fight: nothing " + str(miss()))

# 5. Prayer of Fortitude from another priest counts for Fortitude; Inner Fire back on -> quiet
ex('WARNS = {}; AURAS = { A("Prayer of Fortitude", 21564, 3000, 3600), A("Inner Fire", 10952, 500, 600) }; look(400)')
check(miss() == [], "Prayer of Fortitude counts for Fortitude: nothing " + str(miss()))

# 6. Inner Fire's charges used up (gone early: no 'has run out') -> said missing, once, by itself
ex('WARNS = {}; AURAS = { A("Prayer of Fortitude", 21564, 2600, 3600) }; look(10)')
w = miss()
check(len(w) == 1 and w[0] == "Inner Fire is missing!", "Inner Fire's charges used up: 'Inner Fire is missing!' " + str(w))

# 7. one that runs out at its time: its own 'has run out', not also 'missing' right after
ex('WARNS = {}; AURAS = { A("Prayer of Fortitude", 21564, 2500, 3600), A("Inner Fire", 10952, 3, 600) }; look(2)')
ex('look(4); AURAS = { A("Prayer of Fortitude", 21564, 2490, 3600) }; look(30)')
ran = [x for x in ev('WARNS').values() if "has run out" in x]
check(sum("Inner Fire" in x for x in ran) == 1, "ran out at its time: 'Inner Fire has run out!' " + str(ran))
check(miss() == [], "…and no 'missing' on top of it " + str(miss()))

# 8. in a city (resting), with warnings there off: quiet; out of it: said
ex('WARNS = {}; NS.db.warnInCity = false; RESTING = true; IsResting = function() return RESTING end; look(400)')
check(miss() == [], "resting in town, town warnings off: nothing " + str(miss()))
ex('RESTING = false; look(2)')
check(len(miss()) == 1, "out of town: said " + str(miss()))

# 9. switched off: nothing
ex('WARNS = {}; NS.db.buffMissing = false; look(400); NS.db.buffMissing = nil')
check(miss() == [], "'Warn when one is missing' off: nothing " + str(miss()))

# 10. a buff you can't cast on a character that knows none of them (the list is the same on every character): nothing
ex('WARNS = {}; KNOWN = {}; fire("SPELLS_CHANGED"); look(400)')   # (the game's word that your spells are others: the kept list is made again)
check(miss() == [], "a character that can't cast them: nothing " + str(miss()))

# 10b. one on your Rebuff icons: its icon shows it – no line for it (the other still said)
ex('KNOWN = { ["power word: fortitude"] = "Power Word: Fortitude", ["inner fire"] = "Inner Fire" }; fire("SPELLS_CHANGED")')
ex('WARNS = {}; NS.MissingBuffsReset(); local l = NS.RebuffList(); l[#l+1] = "Power Word: Fortitude / Prayer of Fortitude"; AURAS = {}; look(10)')
w = miss()
check(len(w) == 1 and w[0] == "Inner Fire is missing!", "Fortitude on Rebuff icons: only Inner Fire said " + str(w))
ex('NS.db.rebuffOn = false; WARNS = {}; NS.MissingBuffsReset(); look(10); NS.db.rebuffOn = nil')
check(len(miss()) == 1 and "Fortitude" in miss()[0], "…Rebuff icons off: Fortitude said again " + str(miss()))
ex('local l = NS.RebuffList(); l[#l] = "Power Word: Fortitude"; WARNS = {}; NS.MissingBuffsReset(); look(10)')
w = miss()
check(len(w) == 1 and w[0] == "Inner Fire is missing!", "…a line with just 'Power Word: Fortitude' (a colon in the name): only Inner Fire " + str(w))
ex('wipe(NS.RebuffList())')

# 12. as it comes: an icon for each one you can cast that's missing – no line in chat
ex(r'''
NS.db.buffMissIcon = nil
function shown()
  local t = {}
  for _, b in ipairs(WatchXRebuff and WatchXRebuff.icons or {}) do if b:IsShown() and WatchXRebuff:IsShown() then t[#t + 1] = b.line end end
  return table.concat(t, ",")
end
-- like the game: each buff its aura instance, and one that went is named in UNIT_AURA's news (Rebuff icons keep a
-- buff seen with time left until then: the game can hide your buffs)
INST = 100
function B(name, id, left, dur) INST = INST + 1; local a = A(name, id, left, dur); a.auraInstanceID = INST; return a end
function SET(t)
  local now, gone = {}, {}
  for _, a in ipairs(t) do if a.auraInstanceID then now[a.auraInstanceID] = true end end
  for _, a in ipairs(AURAS or {}) do if a.auraInstanceID and not now[a.auraInstanceID] then gone[#gone + 1] = a.auraInstanceID end end
  AURAS = t
  fire("UNIT_AURA", "player", #gone > 0 and { removedAuraInstanceIDs = gone } or nil)
  look(2); NS.RefreshRebuff()
end
fire("PLAYER_DEAD")   -- (the buffs the tests above swapped without that news: gone)
WARNS = {}; NS.MissingBuffsReset(); SET({}); look(8); NS.RefreshRebuff()
''')
check(ev('shown()') == "Power Word: Fortitude,Inner Fire", "none on: an icon each for Fortitude and Inner Fire, not the world buffs: " + str(ev('shown()')))
check(ev('WatchXRebuff.icons[1]:GetAttribute("spell1")') == "Power Word: Fortitude", "…a click casts Fortitude")
check(ev('WatchXRebuff.icons[1].pulse == nil or WatchXRebuff.icons[1].pulse:IsPlaying()'), "…it pulses")
check(ev('WatchXRebuff.icons[2].own') == True, "…it's known to come from Buff warnings (right-click: that page)")
check(miss() == [], "…and no 'missing' line in chat " + str(miss()))
logs = [v for v in ev('NS.db.log or {}').values() if "rebuff" in v]
check(any("Power Word: Fortitude: missing" in v for v in logs), "/wx log says why: 'Power Word: Fortitude: missing' " + str(logs[-3:]))
n0 = len(logs)
ex('look(20); NS.RefreshRebuff(); NS.RefreshRebuff()')
check(len([v for v in ev('NS.db.log or {}').values() if "rebuff" in v]) == n0, "…only when it changes, not each look")
ex('local ok, e = pcall(NS.RebuffWhy); WHY_ERR = not ok and tostring(e) or nil')
check(ev('WHY_ERR') is None, "/wx rebuff why runs " + str(ev('WHY_ERR')))
ex('SET({ B("Prayer of Fortitude", 21564, 3000, 3600) })')
ex('KNOWN["find herbs"] = "Find Herbs"; local l = NS.RebuffList(); l[#l + 1] = "Find Herbs"; SET({ B("Prayer of Fortitude", 21564, 3000, 3600), B("Find Herbs", 2383, -T, 0) })')
ex('local ok, e = pcall(NS.RebuffWhy); WHY_ERR = not ok and tostring(e) or nil; wipe(NS.RebuffList()); SET({ B("Prayer of Fortitude", 21564, 3000, 3600) })')
check(ev('WHY_ERR') is None, "/wx rebuff why with a buff that has no end (Find Herbs) " + str(ev('WHY_ERR')))
check(ev('shown()') == "Inner Fire", "Prayer of Fortitude from another priest: only Inner Fire left " + str(ev('shown()')))
ex('SET({ B("Power Word: Fortitude", 10938, 3000, 3600), B("Inner Fire", 10952, 500, 600) })')
check(ev('shown()') == "", "both on: no icons " + str(ev('shown()')))
ex('local l = NS.RebuffList(); l[1] = "Power Word: Fortitude / Prayer of Fortitude"; SET({})')
check(ev('shown()') == "Power Word: Fortitude / Prayer of Fortitude,Inner Fire", "Fortitude on Rebuff icons' own list too: one icon for it, not two " + str(ev('shown()')))
ex('wipe(NS.RebuffList()); NS.db.buffMissIcon = false; NS.RefreshRebuff(); WARNS = {}; NS.MissingBuffsReset(); look(10)')
check(ev('shown()') == "", "'An icon when one is missing' off: no icons " + str(ev('shown()')))
check(len(miss()) == 1, "…the line in chat instead " + str(miss()))
ex('NS.db.buffMissIcon = nil; NS.db.rebuffOn = false; NS.RefreshRebuff(); WARNS = {}; NS.MissingBuffsReset(); look(10)')
check(len(miss()) == 1, "Rebuff icons switched off: the line in chat " + str(miss()))
ex('NS.db.rebuffOn = nil; NS.db.buffCustom = { "Rallying Cry of the Dragonslayer" }; SET({})')
check(ev('shown()') == "", "only world buffs on the list: no icons " + str(ev('shown()')))
ex('NS.db.buffCustom = { "Power Word: Fortitude", "inner fire" }; NS.RemoveBuffWatch(2)')
check(ev('shown()') == "Power Word: Fortitude", "taken off the list: its icon goes at once " + str(ev('shown()')))

# 13. a buff cast in a fight that went in it (Inner Fire's charges used up, its going not named): its icon after the
# fight, not when its 10 minutes would have been up (seen in game: kept "on" by the clock, no icon, cast again by hand)
ex(r"""
C_UnitAuras.GetAuraDataBySpellName = function(u, name)
  if OMITTED and OMITTED[name] then return { name = name } end
  for _, a in ipairs(AURAS or {}) do if a.name == name then return a end end
  return nil
end
NS.db.buffCustom = { "Power Word: Fortitude", "Inner Fire" }
SET({ B("Power Word: Fortitude", 10938, 3000, 3600), B("Inner Fire", 10952, 500, 600) })
""")
check(ev('shown()') == "", "both on: no icons " + str(ev('shown()')))
ex('COMBAT = true; INFIGHT = true; AURAS = { AURAS[1] }; look(2); COMBAT = false; INFIGHT = false; fire("PLAYER_REGEN_ENABLED"); look(4); NS.RefreshRebuff()')
check(ev('shown()') == "", "Inner Fire gone in a fight: not at once after it (a read can leave one out for a moment) " + str(ev('shown()')))
ex('look(5); NS.RefreshRebuff()')
check(ev('shown()') == "Inner Fire", "…a few seconds on, not on you and the game says no by name: its icon " + str(ev('shown()')))
logs = [v for v in ev('NS.db.log or {}').values() if "rebuff Inner Fire" in v]
check(any("missing" in v and "gone before its time" in v for v in logs), "/wx log: 'Inner Fire: missing, … gone before its time' " + str(logs[-2:]))
# left out of a read, but there by name: still on
ex('SET({ B("Power Word: Fortitude", 10938, 3000, 3600), B("Inner Fire", 10952, 500, 600) }); OMITTED = { ["Inner Fire"] = true }; AURAS = { AURAS[1] }; look(6); NS.RefreshRebuff(); look(6); NS.RefreshRebuff()')
check(ev('shown()') == "", "left out of a read, but the game finds it by name: still on " + str(ev('shown()')))
# a dungeon: 20 s (Forever was seen leaving buffs out of a read there)
ex('OMITTED = nil; IsInInstance = function() return true, "party" end; NS.RefreshRebuff(); look(6); NS.RefreshRebuff()')
check(ev('shown()') == "", "in a dungeon: not after a few seconds " + str(ev('shown()')))
ex('look(16); NS.RefreshRebuff()')
check(ev('shown()') == "Inner Fire", "…after 20 s: its icon " + str(ev('shown()')))
ex('IsInInstance = function() return false, "none" end')

# 11. the settings page has the switch
ex('if NS.BuildBuffSettings and not WatchXBuffOptions then NS.BuildBuffSettings() end')
found = ev('''(function() for _, f in ipairs(FRAMES) do if f.GetText and f:GetText() == "Warn when one is missing" then return true end end return false end)()''')
check(found, "Buff warnings page: 'Warn when one is missing'")
found = ev('''(function() for _, f in ipairs(FRAMES) do if f.GetText and f:GetText() == "An icon when one is missing" then return true end end return false end)()''')
check(found, "…and 'An icon when one is missing'")
found = ev('''(function() for _, f in ipairs(FRAMES) do if f.GetText and f:GetText() == "The icons' size and place" then return true end end return false end)()''')
check(found, "…and a way to Rebuff icons: 'The icons' size and place'")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("buffmissing:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
