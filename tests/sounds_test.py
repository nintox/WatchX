# PvP sounds: one choice per kind, "Sounds" off silences all, the new-enemy one at most every 5 s.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SOUNDKIT.ALARM_CLOCK_WARNING_3 = 11; SOUNDKIT.UI_RAID_BOSS_WHISPER_WARNING = 12; SOUNDKIT.MAP_PING = 13
PLAYED = {}
function PlaySound(id) table.insert(PLAYED, id) end
function played() local t = PLAYED; PLAYED = {}; return table.concat(t, ",") end
''')
ns = 'NS'
ex('NS.AlertSound("stealth")'); check(ev('played()') == "1", "stealth: raid warning")
ex('NS.AlertSound("kos")'); check(ev('played()') == "11", "KOS: alarm")
ex('NS.AlertSound("wanted")'); check(ev('played()') == "12", "WANTED: boss whisper")
ex('NS.AlertSound("bounty")'); check(ev('played()') == "3", "bounty news: coins")
ex('NS.AlertSound("enemy"); NS.AlertSound("enemy")')
check(ev('played()') == "13", "new enemy: a map ping by default, once in 5 s")
ex('tick(6, 1); NS.db.sounds.enemy = "off"; NS.AlertSound("enemy")'); check(ev('played()') == "", "new enemy: off when you pick off")
ex('NS.db.sounds.enemy = "ping"')
ex('tick(6, 1); NS.AlertSound("enemy")'); check(ev('played()') == "13", "and again after 5 s")
ex('NS.db.sounds.kos = "quest"; NS.AlertSound("kos")'); check(ev('played()') == "2", "a choice: quest done")
ex('NS.db.sounds.kos = "pvp"; NS.AlertSound("kos")'); check(ev('played()') == "8459", "its name missing on the client: its number is used")
ex('local p = PlaySound; PlaySound = function(id) table.insert(PLAYED, id); return id ~= 12 end; NS.db.sounds.kos = "boss"; NS.AlertSound("kos"); PlaySound = p')
check(ev('played()') == "12,37666", "the game says it won't play it: the next one is tried")
ex('PlaySound = function(id) table.insert(PLAYED, id); return false end; OUTN = 0; local pr = NS.Print; NS.Print = function(m) OUTN = OUTN + 1 end; NS.TrySound("raid"); NS.Print = pr; PlaySound = function(id) table.insert(PLAYED, id) end')
check(ev('OUTN') == 1, "nothing played when you test it: it says so")
ex('played()')
ex('local g = GetCVar; GetCVar = function(k) if k == "Sound_EnableAllSound" then return "0" end return g(k) end; OUTS = ""; local pr = NS.Print; NS.Print = function(m) OUTS = OUTS .. m end; NS.TrySound("raid"); NS.Print = pr; GetCVar = g; played()')
check("sound is off" in str(ev('OUTS')), "game sound off: testing a sound says so")
ex('NS.db.stealthSound = false; NS.AlertSound("stealth"); NS.AlertSound("bounty")'); check(ev('played()') == "", "Sounds off: none")
ex('NS.db.stealthSound = true')
# the settings page: a click picks the next sound and plays it, right-click goes back
ex('if not WatchXNearbyOptions then NS.BuildNearbySettings() end; SB = NS.soundBtns; PLAYED = {}; NS.db.sounds.kos = "alarm"')
check(ev('#SB') == 7, "seven sound rows: the list's five, and the glow potion's and Grounding Totem's on Nameplates (%s)" % ev('#SB'))
check([ev('NS.SoundChoice("%s")' % k) for k in ("kb", "dispel", "dispelled", "proc", "potion")] == ["pvp", "off", "alarm1", "off", "alarm2"],
      "the sounds on their own pages keep their normal (killing blow, dispels, procs, glow potion)")
check(not ev('NS.SoundListed("kb")') and ev('NS.SoundListed("stealth")'), "…not in the Enemies list's sounds (its Sounds switch: its own list)")
ex('SB[2]:GetScript("OnClick")(SB[2], "LeftButton")')
check(ev('WatchXSoundMenu and WatchXSoundMenu:IsShown()'), "click: the list of sounds opens")
rows = ev('(function() local t = {} for _, r in ipairs(WatchXSoundMenu.rows) do if r:IsShown() then t[#t + 1] = r.key end end return table.concat(t, ",") end)()')
print("    in the list:", rows)
check("raid" in rows and "boss" in rows and "off" in rows, "the sounds this client has")
check("horn" not in rows, "a sound the client doesn't have isn't listed")
ex('PLAYED = {}; for _, r in ipairs(WatchXSoundMenu.rows) do if r.key == "boss" then r:GetScript("OnClick")(r) end end')
check(ev('NS.db.sounds.kos') == "boss" and ev('played()') == "12", "click one: chosen, and you hear it")
check(ev('WatchXSoundMenu:IsShown()'), "the list stays open to try more")
check("Boss whisper" in str(ev('SB[2]:GetText()')), "the button says it: " + str(ev('SB[2]:GetText()')))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("sounds:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
