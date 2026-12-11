# Combo points (rogue / druid): pips under your target's nameplate – an enemy player or a mob; filled up to your
# combo points (each pip a bar, so a number the game hides in a fight still fills them); none at 0, none for a mage.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
CLASS = "ROGUE"; CPN = 0; TARGET = true
UnitClass = function(u) return "Rogue", CLASS end
UnitPower = function(u, t) if t == 4 then return CPN end return 100 end
UnitPowerMax = function(u, t) if t == 4 then return 5 end return 100 end
local oE, oA = UnitExists, UnitCanAttack
UnitExists = function(u) if u == "target" then return TARGET end return oE(u) end
UnitCanAttack = function(a, u) if u == "target" then return TARGET end return oA(a, u) end
PLATE = CreateFrame("Frame", nil, UIParent); PLATE.UnitFrame = CreateFrame("Frame", nil, PLATE); PLATE.UnitFrame.healthBar = CreateFrame("StatusBar", nil, PLATE.UnitFrame)
PLATE.UnitFrame.castBar = CreateFrame("StatusBar", nil, PLATE.UnitFrame); PLATE.UnitFrame.castBar:Hide()   -- the game's, under the health bar
-- where the game puts its cast bar: 2 under the health bar, 10 high (the health bar's bottom at 480)
function GEO(p, top, bottom) local hb, cb = p.UnitFrame.healthBar, p.UnitFrame.castBar
    hb.GetBottom = function() return 480 end; cb.GetTop = function() return 480 - (top or 2) end; cb.GetBottom = function() return 480 - (bottom or 12) end end
GEO(PLATE)
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return PLATE end end
function pips() local n, f = 0, 0 for _, b in ipairs(WatchXComboPoints and WatchXComboPoints.pips or {}) do if b:IsShown() then n = n + 1; if (b.__value or b.VAL or 0) >= select(2, b:GetMinMaxValues()) then f = f + 1 end end end return n .. "/" .. f end
for _, b in ipairs({}) do end
''')
ex('fire("PLAYER_TARGET_CHANGED")')
check(not ev('WatchXComboPoints and WatchXComboPoints:IsShown()'), "0 combo points: nothing")
ex('CPN = 3; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")')
check(ev('WatchXComboPoints and WatchXComboPoints:IsShown()'), "3 combo points: the pips show")
check(ev('WatchXComboPoints:GetParent() == PLATE'), "on the target's nameplate")
check(ev('select(2, WatchXComboPoints:GetPoint(1)) == PLATE.UnitFrame.healthBar'), "under its health bar")
check(ev('select(1, WatchXComboPoints:GetPoint(1)) == "TOPLEFT" and select(1, WatchXComboPoints:GetPoint(2)) == "TOPRIGHT" and select(2, WatchXComboPoints:GetPoint(2)) == PLATE.UnitFrame.healthBar'),
      "as wide as the health bar (both its ends)")
# the game's cast bar sits right under the health bar: while the target casts, the strip moves down under it – the
# cast is never covered; the cast over (its fade too): back under the health bar
def under(): return ev('(function() local a, b = select(2, WatchXComboPoints:GetPoint(1)), select(2, WatchXComboPoints:GetPoint(2)) if a == b and a == PLATE.UnitFrame.castBar then return "cast" elseif a == b and a == PLATE.UnitFrame.healthBar then return "health" elseif PLATE2 and a == b and a == PLATE2.UnitFrame.castBar then return "cast2" end return tostring(a) end)()')
ex('PLATE.UnitFrame.castBar:Show()')
check(under() == "cast", "the target casts: the strip under the game's cast bar, as wide (%s)" % under())
ex('PLATE.UnitFrame.castBar:Hide()')
check(under() == "health", "…the cast over: back under the health bar (%s)" % under())
ex('PLATE.UnitFrame.castBar:Show(); PLATE.UnitFrame.castBar:Hide(); PLATE.UnitFrame.castBar:Show()')
check(under() == "cast", "…again and again: follows it (hooked once)")
ex('PLATE.UnitFrame.castBar:Hide()')
# another target already casting: under its cast bar at once; a forbidden cast bar: left alone
ex(r"""
PLATE2 = CreateFrame("Frame", nil, UIParent); PLATE2.UnitFrame = CreateFrame("Frame", nil, PLATE2)
PLATE2.UnitFrame.healthBar = CreateFrame("StatusBar", nil, PLATE2.UnitFrame); PLATE2.UnitFrame.castBar = CreateFrame("StatusBar", nil, PLATE2.UnitFrame)
GEO(PLATE2)
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return PLATE2 end end
fire("PLAYER_TARGET_CHANGED")
""")
check(ev('WatchXComboPoints:GetParent() == PLATE2') and under() == "cast2", "a new target mid-cast: under its cast bar at once (%s)" % under())
ex(r"""
PLATE3 = CreateFrame("Frame", nil, UIParent); PLATE3.UnitFrame = CreateFrame("Frame", nil, PLATE3)
PLATE3.UnitFrame.healthBar = CreateFrame("StatusBar", nil, PLATE3.UnitFrame); PLATE3.UnitFrame.castBar = CreateFrame("StatusBar", nil, PLATE3.UnitFrame)
PLATE3.UnitFrame.castBar.IsForbidden = function() return true end
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return PLATE3 end end
fire("PLAYER_TARGET_CHANGED")
""")
check(ev('select(2, WatchXComboPoints:GetPoint(1)) == PLATE3.UnitFrame.healthBar'), "a cast bar the game keeps from addons: under the health bar, no error")
# the newer plates: the bars only in their boxes (no short names) – found there all the same, the cast too
ex(r"""
PLATE4 = CreateFrame("Frame", nil, UIParent); PLATE4.UnitFrame = CreateFrame("Frame", nil, PLATE4)
PLATE4.UnitFrame.HealthBarsContainer = CreateFrame("Frame", nil, PLATE4.UnitFrame)
PLATE4.UnitFrame.HealthBarsContainer.healthBar = CreateFrame("StatusBar", nil, PLATE4.UnitFrame.HealthBarsContainer)
PLATE4.UnitFrame.CastBarsContainer = CreateFrame("Frame", nil, PLATE4.UnitFrame)
PLATE4.UnitFrame.CastBarsContainer.castBar = CreateFrame("StatusBar", nil, PLATE4.UnitFrame.CastBarsContainer)
PLATE4.UnitFrame.healthBar, PLATE4.UnitFrame.castBar = nil, nil
local hb4, cb4 = PLATE4.UnitFrame.HealthBarsContainer.healthBar, PLATE4.UnitFrame.CastBarsContainer.castBar
hb4.GetBottom = function() return 480 end; cb4.GetTop = function() return 478 end; cb4.GetBottom = function() return 468 end
cb4:Hide()
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return PLATE4 end end
fire("PLAYER_TARGET_CHANGED")
""")
check(ev('select(2, WatchXComboPoints:GetPoint(1)) == PLATE4.UnitFrame.HealthBarsContainer.healthBar'), "the newer plates (bars in boxes): under its health bar")
ex('PLATE4.UnitFrame.CastBarsContainer.castBar:Show()')
check(ev('select(2, WatchXComboPoints:GetPoint(1)) == PLATE4.UnitFrame.CastBarsContainer.castBar'), "…they cast: under the cast bar in its box")
ex('PLATE4.UnitFrame.CastBarsContainer.castBar:Hide()')
# the bars sized apart (another addon's look: the health bar 1.5 big, the cast bar not): measured on the screen – the
# cast still found right under the bar, the strip under it
ex(r"""
local hb4, cb4 = PLATE4.UnitFrame.HealthBarsContainer.healthBar, PLATE4.UnitFrame.CastBarsContainer.castBar
hb4.GetEffectiveScale = function() return 1.5 end; hb4.GetBottom = function() return 320 end   -- (480 on the screen)
cb4.GetEffectiveScale = function() return 1 end
cb4:Show()
""")
check(ev('select(2, WatchXComboPoints:GetPoint(1)) == PLATE4.UnitFrame.CastBarsContainer.castBar'), "the bars sized apart: the cast measured on the screen – the strip under it")
ex('PLATE4.UnitFrame.CastBarsContainer.castBar:Hide()')
ex('C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return PLATE end end; fire("PLAYER_TARGET_CHANGED")')
check(under() == "health", "back on the first: under its health bar")
ex('VALS = {} for i, b in ipairs(WatchXComboPoints.pips) do VALS[i] = b:IsShown() end')
check(ev('VALS[5] == true and VALS[6] == false'), "five pips (your max)")
check(ev('WatchXComboPoints.pips[5].clip == nil or (WatchXComboPoints.pips[5].clip:IsShown() and not WatchXComboPoints.pips[4].clip:IsShown())'), "the sparkle: on the last part only")
ex('CPN = 5; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")')
check(ev('WatchXComboPoints:IsShown()'), "5: still there (finish him)")
# a number the game hides in a fight: still shown (the bars fill themselves)
ex('local oS = issecretvalue; SECRET = { }; issecretvalue = function(v) return type(v) == "table" and v.secret == true end; CPN = { secret = true }; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")')
check(ev('WatchXComboPoints:IsShown()'), "hidden number in a fight: the pips still show")
ex('issecretvalue = nil; CPN = 2; TARGET = false; fire("PLAYER_TARGET_CHANGED")')
check(not ev('WatchXComboPoints:IsShown()'), "no target: gone")
ex('TARGET = true; CLASS = "MAGE"; fire("PLAYER_TARGET_CHANGED")')
check(not ev('WatchXComboPoints:IsShown()'), "a mage: never")
ex('CLASS = "ROGUE"; NS.db.plateCombo = false; fire("PLAYER_TARGET_CHANGED")')
check(not ev('WatchXComboPoints:IsShown()'), "switched off: gone")
# /wx plates test: 3 combo points on the target's plate – for a mage too
ex('NS.db.plateCombo = true; issecretvalue = function() return false end; CLASS = "MAGE"; TARGET = true; UnitIsPlayer = function() return true end; UnitName = function(u) return "Gorm", nil end; UnitGUID = function(u) return "Player-1-Gorm" end; SlashCmdList.WATCHX("plates test"); tick(0.3)')
check(ev('WatchXComboPoints:IsShown()'), "/wx plates test: combo points on the plate, for a mage too")
ex('tick(8.5, 0.5)')
check(ev('NS.plateDemo and NS.plateDemo.cp') == 5, "counted up to 5 in 8 s: all full")
ex('tick(21, 1)')
check(not ev('WatchXComboPoints:IsShown()'), "the test over: gone")
# 5 points on one, out of the fight, another targeted: none on the new one (they're the first one's); back: there again
ex(r"""
NS.db.plateCombo = true; NS.PlateDemoFor = function() return nil end
issecretvalue = function() return false end
CLASS = "ROGUE"; TARGET = true; TGUID = "Creature-A"
UnitGUID = function(u) if u == "target" then return TGUID end return "Player-1-0001" end
CPN = 0; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
for i = 1, 5 do CPN = i; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS") end
""")
check(ev('WatchXComboPoints:IsShown()'), "5 points on the one you built them on")
ex('TGUID = "Creature-B"; fire("PLAYER_TARGET_CHANGED")')
check(not ev('WatchXComboPoints:IsShown()'), "another targeted: none on it (still 5 on the first)")
ex('TGUID = "Creature-A"; fire("PLAYER_TARGET_CHANGED")')
check(ev('WatchXComboPoints:IsShown()'), "back on the first: its 5 again")
ex('TGUID = "Creature-B"; fire("PLAYER_TARGET_CHANGED"); CPN = 1; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")')
check(ev('WatchXComboPoints:IsShown()'), "a point built on the new one: shown there")
ex('TGUID = "Creature-A"; fire("PLAYER_TARGET_CHANGED")')
check(not ev('WatchXComboPoints:IsShown()'), "the first one's are gone now")
ex('TGUID = "Creature-B"; fire("PLAYER_TARGET_CHANGED"); GetComboPoints = function(u, t) return 0 end; fire("PLAYER_TARGET_CHANGED")')
check(not ev('WatchXComboPoints:IsShown()'), "the game says none on this target: none")
ex('GetComboPoints = nil; CPN = 0; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")')
# your own colours, and the charging glow (each lit point, brighter along the strip)
ex('issecretvalue = function() return false end; CLASS = "ROGUE"; TARGET = true; TGUID = "Creature-C"; CPN = 3; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")')
check(ev('WatchXComboPoints:IsShown()'), "3 points shown")
check(abs(ev('NS.ComboColor(1)[1]') - 1) < 0.01 and abs(ev('NS.ComboColor(5)[2]') - 1) < 0.01, "normal colours: red first, green last")
ex('NS.SetComboColor(2, 0.1, 0.2, 0.9)')
check(abs(ev('NS.ComboColor(2)[3]') - 0.9) < 0.001 and abs(ev('NS.ComboColor(1)[1]') - 1) < 0.01, "your own colour for point 2, the others kept")
check(ev('#NS.db.comboColors') == 5, "kept: one per point")
ex('NS.SetComboColorAll(0.2, 0.4, 1)')
check(all(abs(ev('NS.ComboColor(%d)[3]' % i) - 1) < 0.001 and abs(ev('NS.ComboColor(%d)[1]' % i) - 0.2) < 0.001 for i in range(1, 6)),
      "All: one colour for every point")
ex('NS.SetComboColor(3, 1, 0, 0)')
check(abs(ev('NS.ComboColor(3)[1]') - 1) < 0.001 and abs(ev('NS.ComboColor(2)[3]') - 1) < 0.001 and abs(ev('NS.ComboColor(4)[3]') - 1) < 0.001,
      "…then one point its own: the others keep the one colour")
ex('NS.SetComboColorAll(nil)')
check(ev('NS.ComboOwnColors() == nil') and abs(ev('NS.ComboColor(1)[1]') - 1) < 0.01, "Normal: red to green again")
# the row on a settings page: five points, All, Normal
ex(r'''
NS.PickColor = function(c, set) set(0.5, 0.25, 0.75) end
rowPage = NewFrame("Frame"); rowPaint = NS.ComboColorRow(rowPage, 20, 220, -100)
rowBtns = {} for _, f in ipairs(FRAMES) do if f.__parent == rowPage and f.__kind == "Button" then rowBtns[#rowBtns + 1] = f end end
''')
check(ev('#rowBtns') == 7, "the row: five points, All, Normal (%s buttons)" % ev('#rowBtns'))
ex('rowBtns[6]:GetScript("OnClick")(rowBtns[6])')
check(all(abs(ev('NS.ComboColor(%d)[3]' % i) - 0.75) < 0.001 for i in range(1, 6)), "All clicked, a colour picked: every point has it")
ex('rowBtns[2]:GetScript("OnClick")(rowBtns[2])')
check(abs(ev('NS.ComboColor(2)[2]') - 0.25) < 0.001, "a point clicked: that point")
ex('rowBtns[7]:GetScript("OnClick")(rowBtns[7])')
check(ev('NS.ComboOwnColors() == nil'), "Normal clicked: the normal colours")
ex('NS.db.comboColors = nil; NS.UpdateCombo()')
check(ev('NS.ComboOwnColors() == nil'), "Normal: your own colours gone")
# their own page (Your class › Combo points): on the nameplate, with your bars and where, the glow, the colours
ex('NS.OpenWindow("combo")')
check(ev('NS.SettingsShown()') == "combo" and ev('WatchXComboOptions:IsShown()'), "Settings › Combo points: a page of their own")
ex(r'''
function onPage(page, kind) local t = {} for _, f in ipairs(FRAMES) do local p = f.__parent
  while p and p ~= page do p = p.__parent end
  if p == page and f.__kind == kind then t[#t + 1] = f end end return t end
function labelled(page, s) for _, f in ipairs(onPage(page, "FontString")) do if tostring(f.__text or ""):find(s, 1, true) then return true end end return false end
''')
for s in ["On your target's nameplate", "With your health & power", "…where", "Charging glow", "Combo colours"]:
    check(ev('labelled(WatchXComboOptions, %r)' % s), "  on it: " + s)
ex('NS.db.resComboWhere = nil; local NSP = NS; local b; for _, f in ipairs(onPage(WatchXComboOptions, "Button")) do if f.__text and tostring(f.__text):find("Under", 1, true) then b = f end end; WHEREBTN = b')
ex('if WHEREBTN then PICK(WHEREBTN, "On top") end')
check(ev('NS.db.resComboWhere') == "top", "  …where: picked On top")
ex('if WHEREBTN then PICK(WHEREBTN, "Under") end')
check(ev('NS.db.resComboWhere') == "under", "  …again: Under")
check(not ev('labelled(WatchXPlateOptions, "Charging glow")') and ev('labelled(WatchXPlateOptions, "their own page")'),
      "Nameplates: no combo settings of its own any more – a button to their page")
check(not ev('labelled(WatchXResourceOptions, "…where")') and ev('labelled(WatchXResourceOptions, "their own page")'),
      "Health & power: the same – a button to their page")
check(ev('WatchXComboPoints.pips[1].charge == nil or (WatchXComboPoints.pips[1].charge:IsShown() and WatchXComboPoints.pips[1].charge.key ~= nil)'), "charging glow on the parts")
check(ev('WatchXComboPoints.pips[1].charge == nil or WatchXComboPoints.pips[1].charge.key ~= WatchXComboPoints.pips[5].charge.key'), "each part its own strength")
ex('NS.db.comboGlow = false; NS.UpdateCombo()')
check(ev('WatchXComboPoints.pips[1].charge == nil or not WatchXComboPoints.pips[1].charge:IsShown()'), "glow off: none")
ex('NS.db.comboGlow = nil; CPN = 0; fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")')
errs = errors(ev)
# where on the nameplate: below the bar (the normal) or above the name – a click on …on the nameplate; then up / down
# and left / right by hand, 2 at a time; each click shows all five on your target for a moment
ex(r"""
C_NamePlate.GetNamePlateForUnit = function(u) if u == "target" and TARGET then return PLATE end end
TARGET = true; CPN = 0; issecretvalue = function() return false end; NS.PlateDemoFor = function() return nil end
NS.db.plateCombo = true; NS.db.plateComboWhere = nil; NS.db.plateComboX = nil; NS.db.plateComboY = nil
PLATE.UnitFrame.castBar:Hide()
function btn(text, n) local k = 0 for _, f in ipairs(onPage(WatchXComboOptions, "Button")) do if tostring(f.__text or ""):find(text, 1, true) then k = k + 1; if k == (n or 1) then return f end end end end
function click(b) b:GetScript("OnClick")(b) end
function pt() local p, rel, rp, x, y = WatchXComboPoints:GetPoint(1) return p .. "," .. (rel == PLATE.UnitFrame.healthBar and "health" or rel == PLATE.UnitFrame.castBar and "cast" or tostring(rel)) .. "," .. rp .. "," .. x .. "," .. y end
fire("PLAYER_TARGET_CHANGED")
""")
check(not ev('WatchXComboPoints:IsShown()'), "no combo points: none")
for t in ["…on the nameplate", "…up / down", "…left / right"]:
    check(ev('labelled(WatchXComboOptions, %r)' % t), "  on its page: " + t)
ex('PICK(btn("Below the bar"), "Above the name")')
check(ev('NS.db.plateComboWhere') == "over" and ev('btn("Above the name") ~= nil'), "…on the nameplate, picked: Above the name")
check(ev('WatchXComboPoints:IsShown()'), "…shown on your target at once (all five), to see where")
check(ev('pt()') == "BOTTOMLEFT,health,TOPLEFT,-3,18", "…over its bar, clear of the name (%s)" % ev('pt()'))
ex('PLATE.UnitFrame.castBar:Show()')
check(ev('pt()').split(",")[1] == "health", "…a cast: stays up there (nothing to keep clear)")
ex('PLATE.UnitFrame.castBar:Hide()')
ex('local p = btn("+", 1); click(p); click(p); click(p)')
check(ev('NS.db.plateComboY') == 6 and ev('pt()') == "BOTTOMLEFT,health,TOPLEFT,-3,24", "…up / down +: 2 at a time, up (%s)" % ev('pt()'))
ex('local m = btn("-", 2); click(m); click(m)')
check(ev('NS.db.plateComboX') == -4 and ev('pt()') == "BOTTOMLEFT,health,TOPLEFT,-7,24", "…left / right -: to the left (%s)" % ev('pt()'))
check(ev('(select(4, WatchXComboPoints:GetPoint(2)))') == -1, "…still as wide as the bar")
ex('PICK(btn("Above the name"), "Below the bar")')
check(ev('NS.db.plateComboWhere') == "under" and ev('pt()') == "TOPLEFT,health,BOTTOMLEFT,-7,2", "…below the bar again, the nudge kept (%s)" % ev('pt()'))
ex('PLATE.UnitFrame.castBar:Show()')
check(ev('pt()') == "TOPLEFT,cast,BOTTOMLEFT,-7,2", "…a cast: under the cast bar, nudged the same (%s)" % ev('pt()'))
# put clear of the cast bar (dragged under it in Settings > Nameplates): it stays while they cast – no jump
ex('PLATE.UnitFrame.castBar:Hide(); NS.db.plateComboX = nil; NS.db.plateComboY = -12; NS.ComboPeek()')
check(ev('pt()') == "TOPLEFT,health,BOTTOMLEFT,-3,-16", "under the cast bar's place: 16 under the bar (%s)" % ev('pt()'))
ex('PLATE.UnitFrame.castBar:Show()')
check(ev('pt()') == "TOPLEFT,health,BOTTOMLEFT,-3,-16", "…they cast: it stays – clear of it already (%s)" % ev('pt()'))
ex('PLATE.UnitFrame.castBar:Hide(); GEO(PLATE, 2, 20); PLATE.UnitFrame.castBar:Show()')
check(ev('pt()') == "TOPLEFT,cast,BOTTOMLEFT,-3,-16", "…a taller cast bar (the game's, as measured) in its way: under it, nudged the same (%s)" % ev('pt()'))
ex('PLATE.UnitFrame.castBar:Hide(); GEO(PLATE); NS.db.plateComboY = 30; PLATE.UnitFrame.castBar:Show()')
check(ev('pt()').split(",")[1] == "health", "…up over the bar (below the bar, nudged up): stays")
ex('PLATE.UnitFrame.castBar:Hide(); NS.db.plateComboX = -4; NS.db.plateComboY = 6')
ex('PLATE.UnitFrame.castBar:Hide(); for i = 1, 40 do click(btn("+", 1)) end')
check(ev('NS.db.plateComboY') == 60, "…no further than 60")
ex('for i = 1, 30 do click(btn("-", 1)) end; click(btn("+", 2)); click(btn("+", 2))')
check(ev('NS.db.plateComboY') is None and ev('NS.db.plateComboX') is None, "…back to 0 0: none kept")
ex('tick(5, 0.5)')
check(not ev('WatchXComboPoints:IsShown()'), "…a few seconds later: gone again (no combo points)")
ex('TARGET = false; CHATLINES = {}; click(btn("+", 1))')
check("target something" in " ".join(str(l) for l in ev('CHATLINES').values()), "no target: said where to look")
ex('for i = 1, 1 do click(btn("-", 1)) end; TARGET = true')
check('"Combo points: above the name or below the bar, and by hand"' in open("../UI.lua", encoding="utf-8").read(), "What's new")
ui = open("../UI.lua", encoding="utf-8").read()
check('"Combo points no longer cover the enemy\'s cast"' in ui and "**Combo points**" in open("../README.md", encoding="utf-8").read(),
      "the cast bar move: in What's new and the README")
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("combo points:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
