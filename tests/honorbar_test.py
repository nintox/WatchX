# The game's honor bar in a battleground: Forever has no honor levels, so it only says "Honor 0 / 5500" there – hidden
# (Settings > Battlegrounds, on as standard). Nothing of the game's moved, hidden or written: while the honor bar is
# the one its frame shows, that frame's parts are see-through and let the mouse through, and the frame next to no
# height (the game stacks your action bars over it by its height: they don't go up for it); put back as they were
# (their own alpha, its height) out of the battleground, another bar in it, in Edit Mode or the switch off. Again each time the game
# changes its bars (hooked, in a fight too). Outside a battleground (the game's own switch for it): left as it is.
from harness import load, errors, ROOT

lua, ex, ev = load(r'''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
LE_PARTY_CATEGORY_INSTANCE = 2; LE_PARTY_CATEGORY_HOME = 1
function IsInGroup(cat) return true end
methods.EnableMouse = function(self, v) self.__mouse = v and true or false end
methods.IsMouseEnabled = function(self) return self.__mouse == true end
hooksecurefunc = function(t, k, f)
  if type(t) == "string" then return end
  local o = t[k]
  t[k] = function(...) local r = { o(...) } f(...) return unpack(r) end
end
StatusTrackingBarInfo = { BarsEnum = { None = -1, Reputation = 1, Honor = 2, Experience = 4 } }
EDIT = false
EditModeManagerFrame = { IsEditModeActive = function() return EDIT end }
local function container(name)
  local c = CreateFrame("Frame", name, UIParent)
  c.frameTex = c:CreateTexture(); c.frameTex:SetAlpha(1)
  c.divider = CreateFrame("Frame", nil, c); c.divider:SetAlpha(0.5)
  c.bar = CreateFrame("Frame", nil, c); c.bar:SetAlpha(1); c.bar:EnableMouse(true)
  c.GetRegions = function(self) return self.frameTex end
  c.GetChildren = function(self) return self.divider, self.bar end
  c.shownBarIndex = -1
  c:SetHeight(13)
  c.ApplyPendingBarToShow = function(self) APPLIED = (APPLIED or 0) + 1 end
  c.UpdateShownState = function(self) end
  return c
end
MAIN = container("MainStatusTrackingBarContainer")
SECOND = container("SecondaryStatusTrackingBarContainer")
StatusTrackingBarManager = { barContainers = { MAIN, SECOND } }
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

def seen(c="MAIN"):
    return (ev('%s.frameTex:GetAlpha()' % c), ev('%s.divider:GetAlpha()' % c), ev('%s.bar:GetAlpha()' % c), ev('%s.bar:IsMouseEnabled()' % c),
            ev('%s:GetHeight() > 1' % c))
SHOWN = (1, 0.5, 1, True, True)
HIDDEN = (0, 0, 0, False, False)
keys_before = ev('(function() local t = {} for k in pairs(MAIN) do t[#t + 1] = tostring(k) end table.sort(t) return table.concat(t, ",") end)()')

# hooked as WatchX loads (a /reload in a battleground: the game shows its bar before WatchX's first event)
check(ev('(function() local n = 0 for _ in pairs(NS.BG.honorHooked) do n = n + 1 end return n end)()') == 2
      and "pcall(B.HookHonor)\nlocal ev = CreateFrame" in open(ROOT + "BG.lua", encoding="utf-8").read(),
      "hooked on both of the game's frames as WatchX loads (not at its first event)")

# outside a battleground, the honor bar on (the game's own switch for it): left as it is
ex('MAIN.shownBarIndex = 2; fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
check(seen() == SHOWN, "outside a battleground, the honor bar shown by the game's switch: left as it is %s" % (seen(),))

# in a battleground: see-through, the mouse let through
ex('INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(seen() == HIDDEN, "in a battleground: the honor bar and its frame see-through, the mouse let through, its frame next to no height (your bars not pushed up for it) %s" % (seen(),))
check(seen("SECOND") == SHOWN, "…the other frame (no honor bar in it): as it is")
# the game changes its bars: looked at again (hooked) – another bar in it: back as it was, its own alpha too
ex('MAIN.shownBarIndex = 1; MAIN:ApplyPendingBarToShow()')
check(seen() == SHOWN, "the game shows another bar there: back as it was (its own alpha too) %s" % (seen(),))
check(ev('APPLIED') == 1, "…the game's own doing still done (hooked after it)")
ex('MAIN.shownBarIndex = 2; MAIN:ApplyPendingBarToShow()')
check(seen() == HIDDEN, "…the honor bar again: see-through again")
# in a fight too (only see-through)
ex('COMBAT = true; INFIGHT = true; MAIN.shownBarIndex = 1; MAIN:ApplyPendingBarToShow(); MAIN.shownBarIndex = 2; MAIN:ApplyPendingBarToShow()')
check(seen() == HIDDEN, "in a fight too")
ex('COMBAT = false; INFIGHT = false')
# the game sizes its frame again: next to no height again
ex('MAIN:SetHeight(13); MAIN:ApplyPendingBarToShow()')
check(ev('MAIN:GetHeight()') < 1, "the game sizes its frame again: next to none again")
# Edit Mode: shown, to move it
ex('EDIT = true; MAIN:UpdateShownState()')
check(seen() == SHOWN, "Edit Mode: shown (to move it)")
ex('EDIT = false; MAIN:UpdateShownState()')
check(seen() == HIDDEN, "…out of it: see-through again")
# the switch off: back
ex('NS.db.bgHideHonor = false; NS.BG.HideHonor()')
check(seen() == SHOWN, "Settings > Battlegrounds, off: shown")
ex('NS.db.bgHideHonor = nil; NS.BG.HideHonor()')
check(seen() == HIDDEN, "…on (as standard): see-through")
# out of the battleground: back as it was
ex('INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(seen() == SHOWN and ev('MAIN:GetHeight()') == 13, "out of the battleground: back as it was, its height too %s" % (seen(),))
keys_after = ev('(function() local t = {} for k in pairs(MAIN) do t[#t + 1] = tostring(k) end table.sort(t) return table.concat(t, ",") end)()')
check(keys_before == keys_after, "nothing written in the game's frame (no taint)")

ui = open(ROOT + "UI.lua", encoding="utf-8").read()
check('check("Hide it in battlegrounds", "Forever has no honor levels, so it only shows Honor 0 / 5500 there"' in ui
      and 'heading("THE GAME\'S HONOR BAR")' in ui, "Settings > Battlegrounds: its switch")
check('Tick("Hide the game\'s honor bar"' in open(ROOT + "SetupGuide.lua", encoding="utf-8").read(), "the setup guide: a tick")
news = open(ROOT + "WhatsNew.lua", encoding="utf-8").read()
v = news[news.find('"2.52.18"'):]
v = v[:v.find('{ v = "', 20)]
check("The honor bar in battlegrounds" in v, "What's new 2.52.18")
check("honor bar" in " ".join(open(ROOT + "README.md", encoding="utf-8").read().split()), "README")

errs = errors(ev)
check(not errs, "no errors (%s)" % errs[:3])
if fails:
    print("\n%d FAILED" % len(fails))
    raise SystemExit(1)
print("\nall honor bar checks passed")
