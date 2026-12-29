# The health & power bar mid-screen (Resources.lua): off to start; on, it shows your health and power; the regen tick
# spark starts over at each tick, the 5-second rule's after mana is spent – also when the game hides the numbers
# (told by the last cast); rage has no ticks; combo points under it; hidden out of a fight when full; Unlock bars:
# shown, it lines up; its settings page, the setup guide's page, /wx res.
import sys
from harness import load, errors, ROOT

STUBS = r'''
HP, HPMAX, MP, MPMAX, PT = 2340, 3000, 1500, 2760, 0
function UnitHealth(u) return HP end function UnitHealthMax(u) return HPMAX end
function UnitPower(u, t) if t == 4 then return CP or 0 end if t == nil or t == PT then return MP end return 0 end
function UnitPowerMax(u, t) if t == 4 then return 5 end return MPMAX end
function UnitPowerType() return PT, PT == 0 and "MANA" or PT == 3 and "ENERGY" or "RAGE" end
function UnitClass() return "Rogue", CLASS or "ROGUE" end
function GetComboPoints() return CP or 0 end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

check(ev('WatchXResources == nil or not WatchXResources:IsShown()'), "off to start")
ex('NS.db.resBar = true; NS.RefreshResources(); tick(0.2)')
check(ev('WatchXResources ~= nil and WatchXResources:IsShown()'), "on: shown (not full)")
check(ev('WatchXResources.hp.sb.text:GetText()') == "78%", "health: 78%% (%s)" % ev('WatchXResources.hp.sb.text:GetText()'))
check(ev('WatchXResources.mp.sb.text:GetText()') == "54%", "mana: 54%")
check(ev('WatchXResources.hp.sb.left:GetText()') == "2,340 / 3,000" and ev('WatchXResources.mp.sb.left:GetText()') == "1,500 / 2,760",
      "and the values on the left (both, to start)")
ex('NS.db.resText = "value"; NS.RefreshResources()')
check(ev('WatchXResources.hp.sb.text:GetText()') == "2,340 / 3,000", "or the values (%s)" % ev('WatchXResources.hp.sb.text:GetText()'))
check(ev('WatchXResources.hp.sb.left:GetText()') == "", "…then nothing on the left")
ex('NS.db.resText = "none"; NS.RefreshResources()')
check(ev('WatchXResources.hp.sb.text:GetText()') == "" and ev('WatchXResources.hp.sb.left:GetText()') == "", "or no numbers")
ex('NS.db.resText = nil; NS.RefreshResources()')

# ticks: mana up = a tick (the spark starts over); mana down = spent (the 5-second rule)
ex('MP = 1520; fire("UNIT_POWER_UPDATE", "player", "MANA")')   # (the first reading: a start)
ex('MP = 1540; fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(ev('WatchXResources.tick:IsShown() and WatchXResources.tick.ag:IsPlaying()'), "mana up: a tick – the spark runs")
ex('tick(2.0, 0.5)')
check(ev('WatchXResources.tick:IsShown()'), "within the 2 s to the next tick: still running")
ex('tick(1.0, 0.5)')
check(not ev('WatchXResources.tick:IsShown()'), "no tick after it (full, the number hidden or not): the spark stops")
ex('MP = 1560; fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(ev('WatchXResources.tick:IsShown()'), "the next tick: it runs again")
check(not ev('WatchXResources.five:IsShown()'), "no 5-second rule yet")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player"); MP = 1300; fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(ev('WatchXResources.five:IsShown() and WatchXResources.five.ag:IsPlaying()'), "mana spent: the 5-second rule runs")
# the game hides the numbers: a change just after a cast is spending, else a tick
ex('''SECRET_MP = {}; SECRET[SECRET_MP] = true
local real = UnitPower; UnitPower = function(u, t) if t == 0 then return SECRET_MP end return real(u, t) end
WatchXResources.five.ag:Stop(); WatchXResources.five:Hide(); WatchXResources.tick.ag:Stop(); WatchXResources.tick:Hide()
tick(1, 0.5); fire("UNIT_POWER_UPDATE", "player", "MANA")''')
check(ev('WatchXResources.tick:IsShown()') and not ev('WatchXResources.five:IsShown()'), "hidden numbers, no cast: a tick")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player"); fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(ev('WatchXResources.five:IsShown()'), "hidden numbers, just after a cast: spent – the 5-second rule")
ex('UnitPower = function(u, t) if t == 4 then return CP or 0 end if t == nil or t == PT then return MP end return 0 end')

# full mana: no tick spark to wait for (the bar always shown, too)
ex('MP = 1500; NS.RefreshResources(); fire("UNIT_POWER_UPDATE", "player", "MANA"); MP = 1520; fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(ev('WatchXResources.tick:IsShown()'), "a tick: the spark runs")
ex('MP = MPMAX; fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(not ev('WatchXResources.tick:IsShown()'), "full mana: no tick spark")
ex('NS.db.resShow = "always"; MP = 1500; fire("UNIT_POWER_UPDATE", "player", "MANA"); MP = 1520; fire("UNIT_POWER_UPDATE", "player", "MANA"); MP = MPMAX; NS.RefreshResources()')
check(not ev('WatchXResources.tick:IsShown()'), "full mana, the bar always shown: still no spark")
ex('NS.db.resShow = nil; MP = 1500; NS.RefreshResources(); WatchXResources.five.ag:Stop(); WatchXResources.five:Hide()')

# rage: no ticks; energy: ticks, no 5-second rule
ex('PT = 1; MP = 40; MPMAX = 100; fire("UNIT_DISPLAYPOWER", "player")')
check(not ev('WatchXResources.tick:IsShown()') and not ev('WatchXResources.five:IsShown()'), "rage: no sparks")
ex('PT = 3; MP = 40; fire("UNIT_DISPLAYPOWER", "player"); fire("UNIT_POWER_UPDATE", "player", "ENERGY"); MP = 60; fire("UNIT_POWER_UPDATE", "player", "ENERGY")')
check(ev('WatchXResources.tick:IsShown()'), "energy up: a tick")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player"); MP = 20; fire("UNIT_POWER_UPDATE", "player", "ENERGY")')
check(not ev('WatchXResources.five:IsShown()'), "energy spent: no 5-second rule")
ex('PT = 0; MP = 1500; MPMAX = 2760; fire("UNIT_DISPLAYPOWER", "player")')

# combo points under it
ex('NS.db.resCombo = true; CP = 3; NS.RefreshResources()')
check(ev('WatchXResources.cp:IsShown()'), "combo points: shown under it (a rogue)")
lit = ev('(function() local n = 0 for _, p in ipairs(WatchXResources.cp.pips) do local _, _, _, a = p.fill:GetVertexColor() if a == 1 then n = n + 1 end end return n end)()')
check(lit == 3, "3 points: 3 pips lit (%s)" % lit)
ex(r'''
function ys() local _, _, _, _, c = WatchXResources.cp:GetPoint(1); local _, _, _, _, h = WatchXResources.hp:GetPoint(1)
  local _, _, _, _, m = WatchXResources.mp:GetPoint(1) return c, h, m end
''')
c, h, m = ev('{ ys() }').values()
check(c < m < h, "…under health and mana (%s, %s, %s)" % (h, m, c))
ex('NS.db.resComboWhere = "top"; NS.RefreshResources()')
c, h, m = ev('{ ys() }').values()
check(c == 0 and h < 0 and m < h, "on top: the pips first, then health, then mana (%s, %s, %s)" % (c, h, m))
ex('NS.db.resOrder = "mp"; NS.RefreshResources()')
c, h, m = ev('{ ys() }').values()
check(c == 0 and m < 0 and h < m, "…mana on top: pips, mana, health")
ex('NS.db.resOrder = nil; NS.db.resComboWhere = nil; NS.RefreshResources()')
c, h, m = ev('{ ys() }').values()
check(c < m < h, "back under: the normal")
ex('CLASS = "MAGE"; NS.RefreshResources()')
check(not ev('WatchXResources.cp:IsShown()'), "a mage: no pips")
ex('CLASS = nil; NS.db.resCombo = nil; NS.RefreshResources()')

# full, out of a fight: hidden; in one: shown; "always": shown
ex('HP, MP = 3000, 2760; NS.RefreshResources()')
check(not ev('WatchXResources:IsShown()'), "full and out of a fight: hidden")
ex('INFIGHT = true; fire("PLAYER_REGEN_DISABLED")')
check(ev('WatchXResources:IsShown()'), "a fight: shown")
ex('INFIGHT = false; fire("PLAYER_REGEN_ENABLED")')
ex('NS.db.resShow = "always"; NS.RefreshResources()')
check(ev('WatchXResources:IsShown()'), "always: shown")
# only in a fight: gone out of one, even when not full
ex('NS.db.resShow = "combat"; HP = 1500; NS.RefreshResources()')
check(not ev('WatchXResources:IsShown()'), "only in a fight: out of one, not full – hidden")
ex('INFIGHT = true; fire("PLAYER_REGEN_DISABLED")')
check(ev('WatchXResources:IsShown()'), "…a fight: shown")
ex('INFIGHT = false; fire("PLAYER_REGEN_ENABLED")')
check(not ev('WatchXResources:IsShown()'), "…the fight over: gone again")
# faded out of a fight: there, see-through (Faded's share of the Opacity); a fight: full
ex('NS.db.resShow = "fade"; HP = 3000; NS.RefreshResources()')
check(ev('WatchXResources:IsShown()') and abs(ev('WatchXResources:GetAlpha()') - 0.3) < 0.01, "faded out of a fight: there, at 30%")
ex('INFIGHT = true; fire("PLAYER_REGEN_DISABLED")')
check(abs(ev('WatchXResources:GetAlpha()') - 1) < 0.01, "…a fight: full")
ex('INFIGHT = false; fire("PLAYER_REGEN_ENABLED"); NS.db.resFade = 0.5; NS.db.resAlpha = 0.8; NS.RefreshResources()')
check(abs(ev('WatchXResources:GetAlpha()') - 0.4) < 0.01, "…out of it again: Faded 50% of an Opacity of 80% = 40%")
ex('NS.StartMove(); tick(0.2, 0.1)')
check(abs(ev('WatchXResources:GetAlpha()') - 0.8) < 0.01, "…unlocked (to move it): not faded")
ex('NS.StopMove(); NS.db.resFade = nil; NS.db.resAlpha = nil; HP = 3000')
ex('NS.db.resShow = nil; NS.RefreshResources()')

# what your cast will cost: lit on the mana bar while you cast (shown for it, full and out of a fight too)
ex('C_Spell.GetSpellPowerCost = function(id) if id == 116 then return { { type = 0, cost = 276 } } end if id == 2 then return { { type = 0, cost = 0, costPercent = 25 } } end return {} end')
ex('HP, MP, MPMAX = 3000, 2760, 2760; NS.RefreshResources()')
check(not ev('WatchXResources:IsShown()'), "full, no cast: hidden")
ex('fire("UNIT_SPELLCAST_START", "player", "g1", 116)')
check(ev('WatchXResources:IsShown() and WatchXResources.mp.sb.cost:IsShown()'), "a Frostbolt cast: the bar shows, its cost lit")
W = ev('WatchXResources.mp.sb:GetWidth()')
check(abs(ev('WatchXResources.mp.sb.cost:GetWidth()') - W * 276 / 2760) < 0.01, "as much as it costs: 276 of 2,760 = a tenth of the bar")
check(ev('select(2, WatchXResources.mp.sb.cost:GetPoint(1)) == WatchXResources.mp.sb:GetStatusBarTexture()'), "from the end of your mana, back")
check(ev('WatchXResources.mp.sb.cost.ag:IsPlaying()'), "pulsing")
ex('fire("UNIT_SPELLCAST_STOP", "player", "g1", 116)')
check(not ev('WatchXResources.mp.sb.cost:IsShown()') and not ev('WatchXResources:IsShown()'), "the cast stopped: gone (and the bar, full)")
ex('fire("UNIT_SPELLCAST_START", "player", "g2", 116); fire("UNIT_SPELLCAST_INTERRUPTED", "player", "g2", 116)')
check(not ev('WatchXResources.mp.sb.cost:IsShown()'), "interrupted: gone")
ex('fire("UNIT_SPELLCAST_START", "player", "g3", 116); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "g3", 116)')
check(not ev('WatchXResources.mp.sb.cost:IsShown()'), "cast: gone")
ex('fire("UNIT_SPELLCAST_START", "player", "g4", 2)')
check(abs(ev('WatchXResources.mp.sb.cost:GetWidth()') - W * 0.25) < 0.01, "a cost in % of your mana: counted out (25 %)")
ex('fire("UNIT_SPELLCAST_STOP", "player", "g4", 2); MP = 100')
ex('fire("UNIT_SPELLCAST_START", "player", "g5", 116)')
check(abs(ev('WatchXResources.mp.sb.cost:GetWidth()') - W * 100 / 2760) < 0.01, "not more than there is (100 mana left)")
ex('fire("UNIT_SPELLCAST_STOP", "player", "g5", 116); MP = 2760')
ex('fire("UNIT_SPELLCAST_START", "player", "g6", 999)')
check(not ev('WatchXResources.mp.sb.cost:IsShown()'), "a spell that costs no mana: nothing lit")
ex('fire("UNIT_SPELLCAST_STOP", "player", "g6", 999); NS.db.resCost = false; fire("UNIT_SPELLCAST_START", "player", "g7", 116)')
check(not ev('WatchXResources.mp.sb.cost:IsShown()'), "switched off: nothing lit")
ex('fire("UNIT_SPELLCAST_STOP", "player", "g7", 116); NS.db.resCost = nil')

# food and drink: how far it still takes you, lit after the fill, and "54% » 91%"
ex('NS.db.resShow = "always"; HP, MP, MPMAX = 3000, 1500, 2760; ORIG_EG = NS.EatingGain; NS.EatingGain = function() return { mp = 1000, mpIcon = 132794, mpStart = T - 6, mpDur = 30 } end; NS.Res.gainAt = nil; NS.RefreshResources()')
check(ev('WatchXResources.mp.sb.incoming:IsShown()'), "drinking: the rest lit after the mana")
check(ev('WatchXResources.mp.sb.incoming.ag:IsPlaying()'), "…pulsing softly")
check(ev('WatchXResources.mp.eat:IsShown() and WatchXResources.mp.eat.icon:GetTexture()') == 132794, "the drink's icon beside the mana bar")
check(ev('WatchXResources.mp.eat.cd.__cd[2]') == 30, "…its 30 seconds counted down on it by the game")
check(ev('(function() local p, rel, rp = WatchXResources.mp.eat:GetPoint(1) return p .. " " .. rp .. " " .. tostring(rel == WatchXResources.mp) end)()') == "RIGHT LEFT true",
      "…left of the bar")
check(not ev('WatchXResources.hp.eat:IsShown()'), "no food: no icon by the health bar")
check(ev('(function() local p, rel, rp = WatchXResources.mp.sb.incoming:GetPoint(1) return p .. " " .. rp .. " " .. tostring(rel == WatchXResources.mp.sb:GetStatusBarTexture()) end)()') == "TOPLEFT TOPRIGHT true",
      "…after the fill")
check(ev('WatchXResources.mp.sb.text:GetText()') == "54% |cffcccccc»|r 91%", "where it ends: 54%% » 91%% (%s)" % ev('WatchXResources.mp.sb.text:GetText()'))
check(not ev('WatchXResources.hp.sb.incoming:IsShown()'), "no food: nothing on the health bar")
ex('NS.EatingGain = function() return {} end; NS.Res.gainAt = nil; NS.RefreshResources()')
check(not ev('WatchXResources.mp.sb.incoming:IsShown()') and ev('WatchXResources.mp.sb.text:GetText()') == "54%", "done drinking: gone")
check(not ev('WatchXResources.mp.eat:IsShown()'), "…the icon too")
ex('NS.EatingGain = ORIG_EG; NS.Res.gainAt = nil; NS.db.resShow = nil; HP, MP = 3000, 2760; NS.RefreshResources()')

# heals on their way to you: a lighter field after your health; your shields come after it
HL = 'WatchXResources.hp.sb.heal'
AFTER = '(function() local _, rel = WatchXResources.hp.sb.absorb:GetPoint(1) return rel == %s:GetStatusBarTexture() end)()'
ex('HEAL = 0; UnitGetIncomingHeals = function() return HEAL end; HP, HPMAX, MP = 2000, 3000, 1500; NS.RefreshResources()')
check(not ev(HL + ':IsShown()'), "no heal coming: no field")
ex('WatchXResources.hp.sb.heal.SetValue = function(self, v) self.__v = v end; HEAL = 600; fire("UNIT_HEAL_PREDICTION", "player")')
check(ev(HL + ':IsShown()') and ev(HL + '.__v') == 600, "a heal of 600 on its way: the field shows it")
check(ev(AFTER % HL), "…your shields start where it ends")
ex('HEAL = 0; fire("UNIT_HEAL_PREDICTION", "player")')
check(not ev(HL + ':IsShown()') and ev(AFTER % 'WatchXResources.hp.sb'), "it landed: gone, your shields after your health again")
ex('HP, MP, HEAL = 3000, 2760, 600; fire("UNIT_HEAL_PREDICTION", "player")')
check(ev('WatchXResources:IsShown() and WatchXResources.hp.sb.healRev:IsShown()'), "full health, out of a fight: shown for the heal, over the end of the bar")
ex('HEAL = 0; fire("UNIT_HEAL_PREDICTION", "player")')
check(not ev('WatchXResources:IsShown()'), "…it landed: hidden again")
ex('HP, HEAL = 2000, 600; NS.db.resHeal = false; NS.RefreshResources()')
check(not ev(HL + ':IsShown()'), "switched off: none")
ex('NS.db.resHeal = nil; UnitGetIncomingHeals = nil; HP, MP = 3000, 2760; NS.RefreshResources()')

# your shields on a strip of their own over the health bar (as it comes): the bar itself is left to your health and heals
ST = 'WatchXResources.hp.sb.strip'
ex('ABS = 0; UnitGetTotalAbsorbs = function() return ABS end; NS.db.shieldWhere = "health"; HP, HPMAX, MP = 2000, 3000, 1500; NS.RefreshResources()')
check(not ev(ST + ':IsShown()'), "no shield: no strip")
ex('ABS = 453; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev(ST + ':IsShown() and ' + ST + '.fields[1]:IsShown()'), "a shield: on the strip")
check(not ev('WatchXResources.hp.sb.absorb:IsShown() or WatchXResources.hp.sb.absorbRev:IsShown() or WatchXResources.hp.sb.overAbsorb:IsShown()'), "...not in the bar too")
check(ev('(function() local p, rel, rp = ' + ST + ':GetPoint(1) return p .. " " .. rp .. " " .. tostring(rel == WatchXResources.hp) end)()') == "BOTTOMLEFT TOPLEFT true", "...over the health bar, outside it")
ex('NS.db.shieldStrip = false; NS.RefreshResources()')
check(not ev(ST + ':IsShown()') and ev('WatchXResources.hp.sb.absorb:IsShown()'), "switched off: in the bar, as below")

# your shields on the health bar, like Blizzard's: a striped field after your health, a glow when they'd take more
ex('ABS = 0; UnitGetTotalAbsorbs = function() return ABS end; NS.db.shieldWhere = "health"; HP, HPMAX, MP = 2000, 3000, 1500; NS.RefreshResources()')
AB = 'WatchXResources.hp.sb.absorb'
check(not ev(AB + ':IsShown()'), "no shield: no field")
ex('ABS = 453; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev(AB + ':IsShown()'), "a shield (453): the field shows")
check(ev('(function() local p, rel, rp = ' + AB + ':GetPoint(1) return p .. " " .. rp .. " " .. tostring(rel == WatchXResources.hp.sb:GetStatusBarTexture()) end)()') == "TOPLEFT TOPRIGHT true",
      "after your health (from the end of its fill)")
check((ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip() == "|cffffd100+453|r", "the amount on it: +453, in WatchX's gold (clear on the stripes)")
check(ev('(function() local p, rel, rp, x = WatchXResources.hp.sb.shieldText:GetPoint(1) return p .. " " .. rp .. " " .. x .. " " .. tostring(rel == WatchXResources.hp) end)()') == "LEFT RIGHT 9 true",
      "…right of the bar, outside it – never over your health's numbers (%s)" % ev('(function() local p, rel, rp, x = WatchXResources.hp.sb.shieldText:GetPoint(1) return p .. " " .. rp .. " " .. x end)()'))
RV = 'WatchXResources.hp.sb.absorbRev'
check(ev(RV + ':IsShown()'), "the part that doesn't fit: a bar from the bar's end back (seen only over your health)")
check(ev('(function() local p, rel, rp = ' + RV + ':GetPoint(1) return p .. " " .. rp .. " " .. tostring(rel == WatchXResources.hp.sb) end)()') == "TOPRIGHT TOPRIGHT true",
      "…from the bar's end")
HC = RV + ':GetParent()'
check(ev('(function() local hc = ' + HC + ' local p, rel, rp = hc:GetPoint(2) return p .. " " .. rp .. " " .. tostring(rel == WatchXResources.hp.sb:GetStatusBarTexture()) end)()') == "BOTTOMRIGHT BOTTOMRIGHT true",
      "…cut to your health's fill: only what lies over your health shows (no number read)")
check(ev('WatchXResources.hp.sb.overAbsorb:IsShown()'), "the light at the bar's end (seen only at full health: it's in your health's fill)")
ex('ABS = 1500; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev(AB + ':IsShown()') and ev(RV + ':IsShown()'), "more than you're missing: both parts")
ex('HP, MP, ABS = 3000, 2760, 453; NS.RefreshResources()')
check(ev('WatchXResources:IsShown()') and ev(AB + ':IsShown()'), "full and out of a fight, a shield up: shown for it")
check(ev(RV + ':IsShown()') and ev('WatchXResources.hp.sb.overAbsorb:IsShown()'), "full health: the shield over the end of the bar, the light at its end")
check(ev('NS.ResHealthOn()') == True, "the shield module knows the health bar takes your shields")
# a ward (one kind of damage only): the field in its colour, apart in the text
ex('ORIG_SR = NS.ShieldRead; SHIELDS = { { name = "Fire Ward", amount = 600, school = "Fire", color = { 1, 0.45, 0.2 } } }; NS.ShieldRead = function() return SHIELDS end')
ex('HP, ABS = 2000, 600; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev('table.concat({ ' + AB + ':GetStatusBarColor() }, ",")') == "0.95,0.25,0.15,1", "only a Fire Ward: the field fire red")
check((ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip() == "|cfff24026+600|r", "…and +600 in its red (%s)" % (ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip())
ex('SHIELDS = { { name = "Ice Barrier", amount = 456 }, { name = "Fire Ward", amount = 600, school = "Fire", color = { 1, 0.45, 0.2 } } }; ABS = 1056; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev('table.concat({ ' + AB + ':GetStatusBarColor() }, ",")') == "0.58,0.6,0.875,1", "a shield for all damage too: it first, lavender")
F2 = 'WatchXResources.hp.sb.absorbs[2]'
check(ev(F2 + ':IsShown() and table.concat({ ' + F2 + ':GetStatusBarColor() }, ",")') == "0.95,0.25,0.15,1", "…then the Fire Ward's field, red")
check(ev('select(2, ' + F2 + ':GetPoint(1)) == ' + AB + ':GetStatusBarTexture()'), "…right after the barrier's (each as long as it soaks up)")
R2 = 'WatchXResources.hp.sb.absorbRevs[2]'
check(ev(R2 + ':IsShown() and select(2, ' + R2 + ':GetPoint(1)) == WatchXResources.hp.sb.absorbRevs[1]:GetStatusBarTexture()'),
      "over the end of your health: the same kinds, from the bar's end back")
check(not ev('WatchXResources.hp.sb.absorbs[3]:IsShown()'), "two kinds: two fields")
check((ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip() == "|cffffd100+1,056|r", "…one number for them all, in gold: +1,056")
ex('SHIELDS = {}; ABS = 453; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check((ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip() == "|cffffd100+453|r", "not known apart (a fight): the game's total")
# how long your shield lasts: a thin line along the top of the health bar, shrinking to nothing as it runs out
TL = 'WatchXResources.hp.sb.shieldTime'
ex('GATE = nil; WatchXResources.hp.sb.shieldGate.SetValue = function(self, v) GATE = v end')
ex('ORIG_SE = NS.ShieldEnds; ENDS, SDUR = T + 18, 30; NS.ShieldEnds = function() return ENDS, SDUR end; ABS = 453; NS.Res.timeKey = nil; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev(TL + ':IsShown()') and ev(TL + '.ag:IsPlaying()'), "a shield with 18 of its 30 s left: a line on the health bar, running down")
bw = ev('WatchXResources.hp.sb:GetWidth()') or 100
check(abs(ev(TL + ':GetWidth()') - bw * 18 / 30) < 0.01, "…as long as the time it has left (%s of %s)" % (ev(TL + ':GetWidth()'), bw))
check(ev(TL + '.shrink:GetDuration()') == 18, "…to nothing in those 18 s (the game's animation, no Lua each frame)")
check(ev('(select(1, %s:GetPoint(1)))' % TL) == "TOPLEFT" and ev(TL + ':GetHeight()') == 3, "…a thin line along the top of the bar")
check(ev('GATE') == 453, "…seen only while the game says a shield holds (the game's amount, not read)")
check(ev('(select(1, %s.line:GetVertexColor()))' % TL) < 0.95, "…pale while it has time")
ex('tick(13.5, 0.5)')
check(ev('(select(1, %s.line:GetVertexColor()))' % TL) == 1 and ev('(select(2, %s.line:GetVertexColor()))' % TL) < 0.5, "…red in its last 5 seconds")
ex('ENDS, SDUR = T + 30, 30; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(abs(ev(TL + ':GetWidth()') - bw) < 0.01 and ev(TL + '.shrink:GetDuration()') == 30 and ev('(select(2, %s.line:GetVertexColor()))' % TL) > 0.5,
      "cast again: the whole bar, its full time, pale again")
ex('ENDS = nil; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(not ev(TL + ':IsShown()'), "gone: no line")
ex('NS.db.shieldTimeLine = false; ENDS = T + 20; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(not ev(TL + ':IsShown()'), "Time left on the health bar off: no line")
# cheap: your auras read only when something about your shields changed – not on each health or power tick
ex('''NS.db.shieldTimeLine = nil; READS = 0; ENDS, SDUR = T + 20, 30; ABS = 453
NS.ShieldEnds = function() READS = READS + 1 return ENDS, SDUR end
fire("UNIT_ABSORB_AMOUNT_CHANGED", "player"); READS_FIRST = READS
for i = 1, 8 do fire("UNIT_HEALTH", "player"); fire("UNIT_POWER_UPDATE", "player", "MANA") end''')
check(ev('READS_FIRST') == 1 and ev('READS') == 1, "health and mana ticks: the shield not looked at again (%s looks)" % ev('READS'))
ex('tick(1.1, 0.5); fire("UNIT_HEALTH", "player")')
check(ev('READS') == 2, "…once a second at most, to be sure (%s)" % ev('READS'))
ex('PLAYS = 0; local ag = %s.ag; local p = ag.Play; ag.Play = function(self) PLAYS = PLAYS + 1 return p(self) end' % TL)
ex('ENDS = ENDS + 0.3; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev('PLAYS') == 0 and ev(TL + '.ag:IsPlaying()'), "the same shield, its end told a little differently: left running down, not started again")
ex('ENDS = T + 30; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev('PLAYS') == 1, "…a new cast: started again")
ex('ABS = 0; READS = 0; fire("UNIT_ABSORB_AMOUNT_CHANGED", "player")')
check(ev('READS') == 0 and not ev(TL + ':IsShown()'), "no shield held: nothing read, no line")
ex('PLAYS = 0; NS.Res.preview = true; NS.RefreshResources(); fire("UNIT_HEALTH", "player"); tick(1, 0.5); fire("UNIT_POWER_UPDATE", "player", "MANA")')
check(ev('PLAYS') == 1 and ev(TL + '.ag:IsPlaying()'), "the sample (settings open): left running down through the ticks, not started at each (%s)" % ev('PLAYS'))
ex('NS.Res.preview = nil; NS.RefreshResources()')
ex('ABS = 453; NS.ShieldEnds = function() return ENDS, SDUR end; NS.db.shieldTimeLine = nil; NS.ShieldEnds = ORIG_SE')
check('check("Time left on the health bar"' in open(ROOT + "Shield.lua", encoding="utf-8").read(), "Settings > Shield: Time left on the health bar")
ex('NS.ShieldRead = ORIG_SR; HP = 3000; NS.RefreshResources()')
ex('NS.db.shieldWhere = nil; NS.RefreshResources()')
check(not ev(AB + ':IsShown()'), "their own bar again: no field here")
check(not ev('WatchXResources:IsShown()'), "…and the bar, full: hidden (%s %s %s)" % (ev('UnitHealth()'), ev('UnitPower("player", 0)'), ev('UnitPowerMax("player", 0)')))
ex('ABS = 0; NS.RefreshResources()')

# the game hiding your shields' total: no shield (its hidden 0) – no "+0", no light at the end, not shown for it
ex(r"""
VAL = {}
local function Secret(n) local t = {} SECRET[t] = true VAL[t] = n return t end
S0, S453 = Secret(0), Secret(453)
C_StringUtil = {
  TruncateWhenZero = function(v) local n = VAL[v] or v if n == 0 then return "" end return tostring(n) end,
  WrapString = function(s, a, b) if s == "" then return "" end return a .. s .. b end }
NS.Res.wrapOK = nil
UnitGetTotalAbsorbs = function() return ABSX or ABS end
ORIG_SR = NS.ShieldRead
SHIELDS, READ = {}, true
NS.ShieldRead = function() return SHIELDS, 0, 0, READ end
WatchXResources.hp.sb.overAbsorb.SetValue = function(self, v) self.__val = v end
NS.db.shieldWhere = "health"; HP, MP, ABS, ABSX = 3000, 2760, 0, S0
NS.Res.kindsAt = nil; NS.RefreshResources()
""")
check(not ev('WatchXResources:IsShown()'), "full, the game's hidden 0, no shield among your buffs: not shown for it")
ex('NS.db.resShow = "always"; NS.Res.kindsAt = nil; NS.RefreshResources()')
check((ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip() == "", "no \"+0\" (%s)" % (ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip())
check(ev('WatchXResources.hp.sb.overAbsorb.__val == S0'), "the light at the end: a bar of its own, given the game's number (0: none)")
check(ev('WatchXResources.hp.sb.overAbsorb:GetObjectType() == "StatusBar" or WatchXResources.hp.sb.overAbsorb.__kind == "StatusBar"'), "…a status bar, not a texture shown by hand")
# a fight (your buffs hidden): the game writes it – nothing for 0, "+453" for 453
ex('COMBAT = true; READ = false; NS.Res.kindsAt = nil; NS.RefreshResources()')
check((ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip() == "", "a fight, the hidden 0: nothing written (the game's own helpers)")
ex('ABSX = S453; NS.Res.kindsAt = nil; NS.RefreshResources()')
check((ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip() == "|cffffd100+453|r", "a fight, a hidden 453: +453 (%s)" % (ev('WatchXResources.hp.sb.shieldText:GetText()') or '').strip())
ex('COMBAT = nil; READ = true; ABSX = nil')
# three at once (Ice Barrier, Mana Shield, a Fire Ward): one number, "+938" – the game's total
ex(r"""
SHIELDS = { { name = "Ice Barrier", amount = 553 }, { name = "Mana Shield", amount = 210, school = "Physical", color = { 0.8, 0.8, 0.8 } },
  { name = "Fire Ward", amount = 175, school = "Fire", color = { 1, 0.45, 0.2 } } }
ABS = 938
for i = 1, 5 do WatchXResources.hp.sb.absorbs[i].SetValue = function(self, v) self.__v = v end end
NS.Res.kindsAt = nil; NS.RefreshResources()
""")
ST = 'WatchXResources.hp.sb.shieldText:GetText()'
check(ev(ST) == "|cffffd100+938|r", "three at once: +938, one number (%s)" % ev(ST))
COLS = '(function() local t = {} for i = 1, 5 do local b = WatchXResources.hp.sb.absorbs[i] if b:IsShown() then local r, g = b:GetStatusBarColor() t[#t + 1] = r .. "/" .. g end end return table.concat(t, " ") end)()'
check(ev(COLS) == "0.58/0.6 0.7/0.72 0.95/0.25", "the barrier lavender, the Mana Shield steel, the Fire Ward red (%s)" % ev(COLS))
VALS = '(function() local t = {} for i = 1, 3 do t[i] = math.floor(WatchXResources.hp.sb.absorbs[i].__v + 0.5) end return table.concat(t, " ") end)()'
check(ev(VALS) == "553 210 175", "each as long as it soaks up: 553 · 210 · 175 (%s)" % ev(VALS))
ex('ABS = 1000; NS.Res.kindsAt = nil; NS.RefreshResources()')
check(ev(ST) == "|cffffd100+1,000|r" and ev(VALS) == "615 210 175", "the game says more than WatchX counted: its total, the rest to the barrier's (%s)" % ev(VALS))
ex('ABSX = {} SECRET[ABSX] = true; NS.Res.kindsAt = nil; NS.RefreshResources()')
check(ev(ST) == "|cffffd100+938|r", "the game's total hidden: WatchX's own count of them, +938 (%s)" % ev(ST))
check(ev('WatchXResources.hp.sb.shieldBg == nil'), "no dark plate (it shaded the bar twice)")
ex('ABSX = nil; SHIELDS = {}; ABS = 0; NS.ShieldRead = ORIG_SR; C_StringUtil = nil; NS.db.shieldWhere = nil; NS.db.resShow = nil; NS.RefreshResources()')

# the seconds on the food's / drink's icon: small, in its corner
check(ev('(function() local fs = WatchXResources.mp.eat.cd:GetCountdownFontString() local p = fs:GetPoint(1) return p end)()') == "BOTTOMRIGHT",
      "the drink's seconds in the icon's lower right corner (the icon plain to see)")

# low health: the health bar's edge glows and pulses – amber, then red (Low health's levels)
LW, LD = 'WatchXResources.hp.warn', 'WatchXResources.hp.danger'
def lit(l): return ev(l + ':IsShown() and ' + l + '.pulse:IsPlaying()')
ex('HP = 2000; NS.RefreshResources()')
check(not ev(LW + ':IsShown()') and not ev(LD + ':IsShown()'), "67%: no glow")
ex('HP = 500; fire("UNIT_HEALTH", "player")')
check(lit(LW) and not ev(LD + ':IsShown()'), "17% (under 20%): amber, pulsing")
ex('HP = 200; fire("UNIT_HEALTH", "player")')
check(lit(LD) and not ev(LW + ':IsShown()'), "7% (under 10%): red")
check(ev('#' + LD + '.slices') == 8, "a soft light round the bar (8 pieces, no middle)")
check(ev('(function() for _, t in ipairs(' + LD + '.slices) do if t.at[1] == -1 and t.at[2] == -1 then local p, rel, rp, x, y = t:GetPoint(1) return table.concat({ p, rp, x, y }, " ") end end end)()') == "TOPLEFT TOPLEFT -12 12",
      "…outside the gold frame")
ex('NS.db.lowHpWarn = 50; HP = 1400; NS.RefreshResources()')
check(lit(LW), "Low health's own levels (set to 50%: 47% is low)")
ex('NS.db.lowHpWarn = nil; NS.db.resLowHp = false; HP = 200; NS.RefreshResources()')
check(not ev(LW + ':IsShown()') and not ev(LD + ':IsShown()'), "switched off: no glow")
ex('NS.db.resLowHp = nil; HP = 2000; NS.RefreshResources()')
# a fight: looked at 5 times a second (the game's word of your health doesn't always come)
ex('COMBAT = true; fire("PLAYER_REGEN_DISABLED"); HP = 200; tick(0.5, 0.1)')
check(lit(LD), "a fight, no word from the game: red within a fifth of a second")
ex('COMBAT = nil; fire("PLAYER_REGEN_ENABLED"); HP = 3000; NS.RefreshResources()')
check(ev('NS.Res.lowTicker == nil'), "out of the fight: the timer stops")
# /wx hp tests it on the bar too: amber, then red, then gone
ex('NS.LowHPDemo()')
check(ev('WatchXResources:IsShown()') and lit(LW), "/wx hp: the bar shows, amber")
ex('tick(4.2, 0.2)')
check(lit(LD), "…then red")
ex('tick(4.2, 0.2)')
check(not ev(LD + ':IsShown()') and not ev('WatchXResources:IsShown()'), "…then gone (full: the bar hidden again)")

# Unlock bars: shown, every part, and it lines up when you let go
ex(r'''
SNAPPED = {}
local s = NS.Snap
NS.Snap = function(f) SNAPPED[#SNAPPED + 1] = f:GetName() or "?" return s(f) end
NS.StartMove(); tick(0.3, 0.1)
''')
check(ev('WatchXResources:IsShown()'), "unlocked: shown (full and out of a fight)")
ex('WatchXResources.dragging = true; WatchXResources:GetScript("OnDragStop")(WatchXResources)')
check(ev('SNAPPED[1]') == "WatchXResources" and ev('NS.db.resPoint ~= nil'), "it lines up when you let go; its spot is saved")
check(ev('NS.MOVE_MENUS.WatchXResources ~= nil'), "unlocked, right-click: its menu")
ex('NS.StopMove()')
check(not ev('WatchXResources:IsShown()'), "locked again: hidden (full)")

# size
ex('NS.db.resWidth = 260; NS.db.resHeight = 16; NS.RefreshResources()')
check(ev('WatchXResources:GetWidth()') == 260, "the width you set")
check(ev('WatchXResources.hp:GetHeight()') == 20, "the height you set (16 + a dark rim, like the cast bar's)")

# the look, like the other bars: frame, background, opacity, size, effect, the bar, your colours
ex('NS.db.resWidth, NS.db.resHeight = nil, nil; NS.db.resShow = "always"; NS.RefreshResources()')
EP = '(function() local p, _, rp, x, y = WatchXResources.hp.edge:GetPoint(1) return tostring(p) .. " " .. tostring(x) .. " " .. tostring(y) end)()'
check(ev('WatchXResources.hp.edge.wxStyle') == "gold" and ev(EP) == "TOPLEFT -4 4", "gold frame to start (like the others), a little outside it (%s %s)" % (ev('WatchXResources.hp.edge.wxStyle'), ev(EP)))
check(ev('WatchXResources.hp:GetHeight()') == 16, "gold: a dark rim round the bar, the edge outside it")
ex('NS.db.resFrame = "thin"; NS.RefreshResources()')
check(ev('WatchXResources.hp.edge.wxStyle') == "thin" and ev('WatchXResources.hp:GetHeight()') == 16, "thin: a thin edge on the box, the same rim as the others")
ex('NS.db.resFrame = "none"; NS.RefreshResources()')
check(ev('WatchXResources.hp.edge.wxStyle') == "none", "none: no edge")
ex('NS.db.resFrame = nil; NS.db.resAlpha = 0.5; NS.db.resScale = 1.3; NS.RefreshResources()')
check(ev('WatchXResources:GetAlpha()') == 0.5 and ev('WatchXResources:GetScale()') == 1.3, "opacity and size")
ex('NS.db.resAlpha, NS.db.resScale = nil, nil; NS.db.resFX = "plain"; NS.db.resTexture = "flat"; NS.db.resHpColor = { 1, 0, 0 }; NS.RefreshResources()')
check(ev('table.concat({ WatchXResources.hp.sb.fill:GetVertexColor() }, ",")') == "1,0,0,1", "Plain, Flat: health in your colour")
check(ev('select(4, WatchXResources.hp.sb:GetStatusBarColor())') == 0, "the status bar's own fill unseen (it holds the value)")
check(ev('select(2, WatchXResources.hp.sb.fill:GetPoint(1)) == WatchXResources.hp.sb:GetStatusBarTexture()'), "the fill on the status bar's fill (follows the value)")
check(ev('WatchXResources.hp.sb.fx.glow:IsShown()') == False, "Plain: no glow")
ex('NS.db.resTexture = "shiny"; NS.RefreshResources()')
check(ev('WatchXResources.hp.sb.fill:GetTexture()') == "Interface\\TargetingFrame\\UI-StatusBar", "Plain, shiny: the game's bar")
ex('NS.db.resFX = "frost"; NS.db.resTexture = nil; NS.RefreshResources()')
check(ev('WatchXResources.hp.sb.fx.glow:IsShown()') == True, "an effect (Frost): crisp, its glow on")
check(str(ev('WatchXResources.hp.sb.colorKey')).startswith("frost"), "painted in it")
ex('NS.db.resFX = nil; NS.db.resHpColor = nil; NS.db.resShow = nil; NS.RefreshResources()')
# the game's colours: its health green, its energy yellow – on its shiny bar (Plain's bar to start)
VC = '(function(b) local k = b.sb.colorKey or "" return (k:gsub("^%a+", "")) end)'
ex('_oPT2 = PT; PT = 3; NS.db.resShow = "always"; NS.db.resFX = "plain"; NS.db.resTexture = nil; NS.RefreshResources()')
check(ev(VC + '(WatchXResources.hp)') == "0.26,0.69,0.15" and ev(VC + '(WatchXResources.mp)') == "0.82,0.74,0.16",
      "the game's colours as they look: health green, energy yellow (%s · %s)" % (ev(VC + '(WatchXResources.hp)'), ev(VC + '(WatchXResources.mp)')))
check(str(ev('WatchXResources.hp.sb.colorKey')).startswith("plaingame") and ev('WatchXResources.hp.sb.fill:GetTexture()') == "Interface\\Buttons\\WHITE8X8",
      "…on the Game bar to start: smooth, no shine")
ex('PT = 0; NS.RefreshResources()')
check(ev(VC + '(WatchXResources.mp)') == "0.21,0.27,0.83", "…mana: the game's blue")
ex('NS.db.resFX = "frost"; NS.db.resTexture = "flat"; NS.db.resHpColor = { 1, 0, 0 }; NS.OpenWindow("resources"); tick(0.3)')
ex('local g = WatchXResourceOptions.gameLook; g:GetScript("OnClick")(g)')
check(ev('NS.db.resFX') == "plain" and ev('NS.db.resTexture') == "game" and ev('NS.db.resHpColor') is None
      and ev(VC + '(WatchXResources.hp)') == "0.26,0.69,0.15", "The game's look: Plain, the Game bar, the game's colours – in one click")
# once: Plain on Flat or Matte with the normal colours onto the game's shiny bar (they're made for it); your own colours keep yours
ex('D1 = { resFX = "plain", resTexture = "flat" }; D2 = { resFX = "plain", resTexture = "flat", resHpColor = { 1, 0, 0 } }; D3 = { resTexture = "flat" }')
ex('NS.Res.GameLookOnce(D1); NS.Res.GameLookOnce(D2); NS.Res.GameLookOnce(D3); D1.resTexture = "flat"; NS.Res.GameLookOnce(D1)')
check(ev('D2.resTexture') == "flat" and ev('D3.resTexture') == "flat" and ev('D1.resGameOnce') is True and ev('D1.resTexture') == "flat",
      "…once only, and your own colours (or another effect) keep your bar")
ex('D4 = { resFX = "plain", resTexture = "matte" }; NS.Res.GameLookOnce(D4)')
check(ev('D4.resTexture') is None, "Plain on Matte, the normal colours: onto the game's shiny bar")
ex('NS.CloseWindow(); WatchXResourceOptions:Hide(); tick(0.3); PT = _oPT2; NS.db.resFX, NS.db.resTexture, NS.db.resShow = nil, nil, nil; NS.RefreshResources()')

# the order: health on top – or flipped, your mana on top (Settings: Order; unlocked, right-click: Flip; the guide's tick)
TOPY = '(function(h) local _, _, _, _, y = h:GetPoint(1) return y end)'
check(ev(TOPY + '(WatchXResources.hp)') == 0 and ev(TOPY + '(WatchXResources.mp)') < 0, "health on top, your mana under it")
ex('NS.db.resOrder = "mp"; NS.RefreshResources()')
check(ev(TOPY + '(WatchXResources.mp)') == 0 and ev(TOPY + '(WatchXResources.hp)') < 0, "flipped: your mana on top, your health under it")
check(ev(TOPY + '(WatchXResources.hp)') == ev('(function() NS.db.resOrder = nil; NS.RefreshResources(); return ' + TOPY + '(WatchXResources.mp) end)()'),
      "…each where the other was")
ex('NS.MOVE_MENUS.WatchXResources.extra[2]()')
check(ev('NS.db.resOrder') == "mp" and ev(TOPY + '(WatchXResources.mp)') == 0, "unlocked, right-click it: Flip")
ex('NS.MOVE_MENUS.WatchXResources.extra[2]()')
check(ev('NS.db.resOrder') is None and ev(TOPY + '(WatchXResources.hp)') == 0, "…and back")
TICK = '(function() for _, p in ipairs(NS.WizardPages()) do for _, t in ipairs(p.ticks or {}) do local l = type(t[1]) == "function" and t[1]() or t[1]; if tostring(l):find("^%a+ on top$") then return l end end end end)()'
check(ev(TICK) == "Mana on top", "a tick in the setup guide: Mana on top (a mage)")
# a warrior's is rage, a rogue's energy – not "mana" (the button, the menu, the guide's tick)
ex('NS.MOVE_MENUS.WatchXResources.extra[2](); NS.MOVE_MENUS.WatchXResources.extra[2]()')   # (as it was)
ex('_oPT = UnitPowerType; UnitPowerType = function() return 1, "RAGE" end')
check(ev(TICK) == "Rage on top", "a warrior: Rage on top")
check(ev('NS.MOVE_MENUS.WatchXResources.extra[1]()') == "Put rage on top", "…and in the menu: Put rage on top")
ex('UnitPowerType = function() return 3, "ENERGY" end')
check(ev(TICK) == "Energy on top", "a rogue: Energy on top")
ex('NS.db.resOrder = "mp"')
check(ev('NS.MOVE_MENUS.WatchXResources.extra[1]()') == "Put health on top", "flipped: the menu says it flips back")
ex('NS.db.resOrder = nil; UnitPowerType = _oPT; NS.RefreshResources()')

# its settings page, the setup guide's page, /wx res
check(ev('WatchXResourceOptions ~= nil'), "Settings > Health & power")
ex('NS.OpenWindow("resources"); tick(0.3)')
check(ev('NS.SettingsShown()') == "resources" and ev('WatchXResources:IsShown()'), "the page open: the bar shows (to see it)")
ex('NS.CloseWindow(); WatchXResourceOptions:Hide(); tick(0.3)')   # (the game hides the page with its window)
pages = [str(ev('NS.WizardPages()[%d].title' % i)) for i in range(1, int(ev('#NS.WizardPages()')) + 1)]
check("Health & power" in pages, "a page in the setup guide")
ex('CHATLINES = {}; SlashCmdList.WATCHX("res")')
check(ev('WatchXResources:IsShown()') and any("a test for 10 seconds" in str(v) for v in ev('CHATLINES').values()), "/wx res: a test")
ex('tick(11, 1)')
check(not ev('WatchXResources:IsShown()'), "after it: hidden again (full)")
ex('NS.db.resBar = false; NS.RefreshResources()')
check(not ev('WatchXResources:IsShown()'), "switched off: hidden")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("health & power:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
