# Gear bars hung together (Unlock bars): racials let go beside your trinkets – a button's width from them or less,
# level with them – go right next to them, as far apart as the trinkets' buttons, tops lined up, and hang on them:
# the trinkets moved, the racials come along. Over or under: left edges lined up. Dragged away: on their own again.
# Kept (gearGlue) and hung on again after a reload. Never in a circle (the trinkets let go by the racials hung on them
# don't hang on those). What's new, README, the setup guide.
from harness import load, errors, ROOT

STUBS = r'''
function UnitRace() return "Undead", "Scourge" end
BOOK = {
  { name = "Will of the Forsaken", subName = "Racial", spellID = 7744, iconID = 136187, itemType = 1 },
  { name = "Cannibalize", subName = "Racial", spellID = 20577, iconID = 136187, itemType = 1 },
}
Enum = Enum or {}
Enum.SpellBookSpellBank = { Player = 0 }
Enum.SpellBookItemType = { Spell = 1, FutureSpell = 2 }
C_SpellBook = { GetNumSpellBookSkillLines = function() return 1 end,
  GetSpellBookSkillLineInfo = function() return { itemIndexOffset = 0, numSpellBookItems = #BOOK } end,
  GetSpellBookItemInfo = function(i) return BOOK[i] end }
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('NS.Gear.Set(true); NS.Gear.SetOpt("gearRacial", true); NS.db.gearBar = false; NS.db.gearAll = false; NS.db.gearSets = false; NS.Gear.Layout(); tick(0.3, 0.1)')
check(ev('WatchXGearTrinkets:IsShown() and WatchXGearRacials:IsShown()'), "your trinkets and racials both on")
# where each one is on screen (the harness has no layout): set by hand
ex(r'''
function at(f, l, t) f.GetLeft = function(s) return l end; f.GetRight = function(s) return l + s:GetWidth() end
  f.GetTop = function(s) return t end; f.GetBottom = function(s) return t - s:GetHeight() end end
function drag(f) f.box:GetScript("OnDragStart")(f.box) end
function drop(f) f.box:GetScript("OnDragStop")(f.box) end
function rel(f) local p, r, rp, x, y = f:GetPoint() return p, r and r:GetName(), rp, x, y end
NS.StartMove(); tick(0.3, 0.1)
''')
gap = ev('NS.Gear.Gap("active")')
tw = ev('WatchXGearTrinkets:GetWidth()')
check(tw == 2 * 44 + gap, "(the trinkets: two side by side, %s wide)" % tw)

# 1) let go just right of the trinkets, a little off: beside them, hung on them
ex('at(WatchXGearTrinkets, 500, 200); drag(WatchXGearRacials); at(WatchXGearRacials, 500 + %d + 15, 207); drop(WatchXGearRacials)' % tw)
p = ev('table.concat({ tostring(select(1, rel(WatchXGearRacials))), tostring(select(2, rel(WatchXGearRacials))), tostring(select(3, rel(WatchXGearRacials))), tostring(select(4, rel(WatchXGearRacials))), tostring(select(5, rel(WatchXGearRacials))) }, ",")')
check(p == "TOPLEFT,WatchXGearTrinkets,TOPRIGHT,%s,0" % gap, "racials let go by your trinkets: right next to them, the trinkets' spacing, tops lined up (%s)" % p)
check(ev('NS.db.gearGlue and NS.db.gearGlue.racial and NS.db.gearGlue.racial.to') == "active" and ev('NS.db.gearGlue.racial.side') == "right",
      "…kept: they hang on your trinkets")
check(ev('NS.db.gearRacialPoint ~= nil'), "…their place on screen kept too (for the trinkets turned off)")

# 2) the trinkets moved: the racials hang on them still (they come along)
ex('drag(WatchXGearTrinkets); at(WatchXGearTrinkets, 900, 400); drop(WatchXGearTrinkets)')
check(ev('(select(2, rel(WatchXGearRacials)))') == "WatchXGearTrinkets", "the trinkets moved: the racials come along")
check(not (ev('NS.db.gearGlue.active') or False), "…the trinkets don't hang on the racials hung on them (no circle)")

# 3) a reload: hung on them again
ex('WatchXGearRacials:ClearAllPoints(); WatchXGearRacials:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", 10, 10); NS.Gear.Layout()')
check(ev('(select(2, rel(WatchXGearRacials)))') == "WatchXGearTrinkets" and ev('(select(3, rel(WatchXGearRacials)))') == "TOPRIGHT",
      "after a reload: on the trinkets again")

# 4) under them: left edges lined up
ex('at(WatchXGearTrinkets, 500, 200); drag(WatchXGearRacials); at(WatchXGearRacials, 506, 200 - 44 - 20); drop(WatchXGearRacials)')
p = ev('table.concat({ tostring(select(1, rel(WatchXGearRacials))), tostring(select(3, rel(WatchXGearRacials))), tostring(select(4, rel(WatchXGearRacials))), tostring(select(5, rel(WatchXGearRacials))) }, ",")')
check(p == "TOPLEFT,BOTTOMLEFT,0,%s" % (-gap), "let go under them: right under, left edges lined up (%s)" % p)
check(ev('NS.db.gearGlue.racial.side') == "below", "…kept as under")

# 5) dragged away: on their own again
ex('drag(WatchXGearRacials); at(WatchXGearRacials, 1300, 700); drop(WatchXGearRacials)')
check(ev('(select(2, rel(WatchXGearRacials)))') in ("UIParent", None) and not (ev('NS.db.gearGlue.racial') or False),
      "dragged away: on their own again (%s)" % ev('(select(2, rel(WatchXGearRacials)))'))

# 6) the trinkets let go beside the racials: the trinkets hang on them (either way round)
ex('at(WatchXGearRacials, 500, 200); drag(WatchXGearTrinkets); at(WatchXGearTrinkets, 500 - %d - 10, 196); drop(WatchXGearTrinkets)' % tw)
check(ev('(select(2, rel(WatchXGearTrinkets)))') == "WatchXGearRacials" and ev('(select(3, rel(WatchXGearTrinkets)))') == "TOPLEFT"
      and ev('NS.db.gearGlue.active.side') == "left", "the trinkets let go left of the racials: they hang on those")
ex('drag(WatchXGearTrinkets); at(WatchXGearTrinkets, 100, 900); drop(WatchXGearTrinkets)')

# 7) too far, or not level: on their own
ex('at(WatchXGearTrinkets, 500, 200); drag(WatchXGearRacials); at(WatchXGearRacials, 500 + %d + 60, 200); drop(WatchXGearRacials)' % tw)
check(not (ev('NS.db.gearGlue.racial') or False), "more than a button's width away: on their own")
ex('drag(WatchXGearRacials); at(WatchXGearRacials, 500 + %d + 4, 200 + 80); drop(WatchXGearRacials)' % tw)
check(not (ev('NS.db.gearGlue.racial') or False), "beside but not level with them: on their own")

# 8) hung together, they line up and go to the middle as one: the racials right of the trinkets – the pair's middle
# on the screen's, not the trinkets' alone. (Where each one is, worked out from its points now: a small layout.)
ex('drag(WatchXGearRacials); at(WatchXGearRacials, 500 + %d + 6, 200); drop(WatchXGearRacials)' % tw)
check((ev('(select(2, rel(WatchXGearRacials)))')) == "WatchXGearTrinkets", "(the racials hung on the trinkets again)")
ex(r'''
local function xf(p) return p:find("LEFT") and 0 or p:find("RIGHT") and 1 or 0.5 end
local function yf(p) return p:find("TOP") and 1 or p:find("BOTTOM") and 0 or 0.5 end
function live(f)
  local function box(s)
    local p, rel, rp, x, y = s:GetPoint()
    rp = rp or p
    local w, h = s:GetWidth(), s:GetHeight()
    local rl, rb, rw, rh = 0, 0, UIParent:GetWidth(), UIParent:GetHeight()
    if rel and rel ~= UIParent then rl, rb, rw, rh = rel:GetLeft(), rel:GetBottom(), rel:GetWidth(), rel:GetHeight() end
    return rl + xf(rp) * rw + (x or 0) - xf(p) * w, rb + yf(rp) * rh + (y or 0) - yf(p) * h, w, h
  end
  f.GetLeft = function(s) local l = box(s) return l end
  f.GetRight = function(s) local l, b, w = box(s) return l + w end
  f.GetBottom = function(s) local l, b = box(s) return b end
  f.GetTop = function(s) local l, b, w, h = box(s) return b + h end
end
live(WatchXGearTrinkets); live(WatchXGearRacials)
function mid() return (WatchXGearTrinkets:GetLeft() + WatchXGearRacials:GetRight()) / 2 end
function put(x) WatchXGearTrinkets:ClearAllPoints(); WatchXGearTrinkets:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, 300) end
''')
W2 = ev('UIParent:GetWidth()') / 2
gw = ev('WatchXGearRacials:GetRight() - WatchXGearTrinkets:GetLeft()')
check(gw == tw + gap + ev('WatchXGearRacials:GetWidth()'), "(the pair %s wide)" % gw)
ex('drag(WatchXGearTrinkets); put(%s); drop(WatchXGearTrinkets)' % (W2 - gw / 2 + 6))
check(abs(ev('mid()') - W2) < 0.5, "the trinkets let go near the middle, racials on them: both together in the middle (theirs %s, the screen's %s)" % (ev('mid()'), W2))
check((ev('(select(2, rel(WatchXGearRacials)))')) == "WatchXGearTrinkets", "…the racials still on them")
ex('put(700); NS.CenterLayout()')
check(abs(ev('mid()') - W2) < 0.5, "To the middle: both together in the middle (theirs %s, the screen's %s)" % (ev('mid()'), W2))
# Center (the bar's tools, or Centre on screen): the pair to the middle as one, not the clicked bar alone (seen in game:
# the trinkets centred, the racials off to the side) – clicked on the racials too, the trinkets they hang on move
ex('put(700); NS.CenterOne(WatchXGearTrinkets)')
check(abs(ev('mid()') - W2) < 0.5, "Center on the trinkets: both together in the middle (theirs %s, the screen's %s)" % (ev('mid()'), W2))
ex('put(700); NS.CenterOne(WatchXGearRacials)')
check(abs(ev('mid()') - W2) < 0.5 and (ev('(select(2, rel(WatchXGearRacials)))')) == "WatchXGearTrinkets",
      "Center on the racials: the trinkets they hang on move, both in the middle, still hung (theirs %s)" % ev('mid()'))
ex('NS.StopMove(); tick(0.3, 0.1)')

news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read()
v = news[news.find('"2.52.18"'):]
v = v[:v.find('{ v = "', 20)]
check("line up with your trinkets" in v, "What's new 2.52.18: the racials line up with your trinkets")
check("line up with your trinkets" in " ".join(open(ROOT + "README.md", encoding="utf-8").read().split()), "README: the same")
check("line up with your trinkets" in open(ROOT + "SetupGuide.lua", encoding="utf-8").read(), "the setup guide: the same")

errs = errors(ev)
check(not errs, "no errors (%s)" % errs[:3])
if fails:
    print("\n%d FAILED" % len(fails))
    raise SystemExit(1)
print("\nall gear glue checks passed")
