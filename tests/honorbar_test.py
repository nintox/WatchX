# The game's honor bar in a battleground: Forever has no honor levels, so it only says "Honor 0 / 5500" there – hidden
# (Settings > Battlegrounds, on as standard). The game stacks your bottom action bars over its frame while that's shown
# (its height and a 4 px gap), so the frame is hidden right as the game shows it: hooked on the game's own
# CheckForLayoutChange, which it runs after showing the frame and before it lays the bars out. Its alpha made whole too
# (no fade-in started on a hidden frame). Nothing of the game's written: only hidden and shown. Shown again as the
# game would have it out of the battleground, with another bar in it, in Edit Mode or the switch off. Outside a
# battleground (the game's own switch for it): left as it is.
from harness import load, errors, ROOT

# The game's frames, as Blizzard_StatusTrackingBar has them (only what matters here): a frame is shown while it has a
# bar in it (or in Edit Mode), then the manager's CheckForLayoutChange, then the bars stacked over each shown frame.
lua, ex, ev = load(r'''
INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }
function GetInstanceInfo() return unpack(INST) end
C_PvP = C_PvP or {}
C_PvP.IsActiveBattlefield = function() return INST[2] == "pvp" end
LE_PARTY_CATEGORY_INSTANCE = 2; LE_PARTY_CATEGORY_HOME = 1
function IsInGroup(cat) return true end
hooksecurefunc = function(t, k, f)
  if type(t) == "string" then return end
  local o = t[k]
  t[k] = function(...) local r = { o(...) } f(...) return unpack(r) end
end
NONE, HONOR, XP = -1, 2, 4
StatusTrackingBarInfo = { BarsEnum = { None = NONE, Reputation = 1, Honor = HONOR, Experience = XP } }
EDIT = false
EditModeManagerFrame = { IsEditModeActive = function() return EDIT end }
FADES = 0
-- the bars stacked over the main bar: each shown frame its height and a 4 px gap
function STACK()
  local y = 0
  for _, c in ipairs(StatusTrackingBarManager.barContainers) do
    if c:IsShown() then y = y + c:GetHeight() + 4 end
  end
  STACKED = y
end
local function container(name)
  local c = CreateFrame("Frame", name, UIParent)
  c:Hide(); c:SetAlpha(0); c:SetHeight(13)
  c.shownBarIndex = NONE
  c.ApplyPendingBarToShow = function(self)
    if not self.pendingBarToShowIndex then return end
    self.shownBarIndex = self.pendingBarToShowIndex; self.pendingBarToShowIndex = nil
  end
  c.UpdateShownState = function(self)
    self:SetShown(self.shownBarIndex ~= NONE or self.isInEditMode)
    StatusTrackingBarManager:CheckForLayoutChange()
    STACK()
  end
  c.FadeIn = function(self)
    self:ApplyPendingBarToShow(); self:UpdateShownState()
    if self.shownBarIndex == NONE or self:GetAlpha() >= 1 then return end
    FADES = FADES + 1; self:SetAlpha(1)   -- (the game's fade-in, finished at once)
  end
  c.SetShownBar = function(self, i)
    if self.shownBarIndex == i then self.pendingBarToShowIndex = nil return end
    self.pendingBarToShowIndex = i
    if not self:IsVisible() or self:GetAlpha() <= 0 then
      if i == NONE then self:ApplyPendingBarToShow() else self:FadeIn() end
    else
      self:SetAlpha(0); self:FadeIn()   -- (its fade-out, finished at once: then the new bar fades in)
    end
  end
  return c
end
MAIN = container("MainStatusTrackingBarContainer")
SECOND = container("SecondaryStatusTrackingBarContainer")
StatusTrackingBarManager = { barContainers = { MAIN, SECOND }, CheckForLayoutChange = function(self) LAYOUTS = (LAYOUTS or 0) + 1 end }
''')
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

GAME_OWN = "pendingBarToShowIndex isInEditMode IsProtected"   # (what the game, or this test, sets in them)
def keys(t):
    got = ev('(function() local t = {} for k in pairs(%s) do t[#t + 1] = tostring(k) end table.sort(t) return table.concat(t, ",") end)()' % t)
    return ",".join(k for k in got.split(",") if k not in GAME_OWN.split())
keys_before = (keys("MAIN"), keys("SECOND"), keys("StatusTrackingBarManager"))

# hooked as WatchX loads (a /reload in a battleground: the game shows its bar before WatchX's first event)
check(ev('(function() local n = 0 for _ in pairs(NS.BG.honorHooked) do n = n + 1 end return n end)()') == 3
      and "pcall(B.HookHonor)\nlocal ev = CreateFrame" in open(ROOT + "BG.lua", encoding="utf-8").read(),
      "hooked on the game's two frames and its layout as WatchX loads (not at its first event)")

# outside a battleground, the honor bar on (the game's own switch for it): left as it is
ex('MAIN:SetShownBar(HONOR); fire("PLAYER_ENTERING_WORLD"); tick(0.3)')
check(ev('MAIN:IsShown()') and ev('STACKED') == 17, "outside a battleground, the honor bar shown by the game's switch: left as it is")
ex('MAIN:SetShownBar(NONE); MAIN:Hide(); MAIN:SetAlpha(0); MAIN.shownBarIndex = NONE; STACK()')

# into a battleground: the game shows its honor bar, hidden before it lays out your bars
ex('INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
ex('FADES = 0; LAYOUTS = 0; MAIN:SetShownBar(HONOR)')
check(ev('MAIN.shownBarIndex') == 2 and ev('LAYOUTS') >= 1, "the game's own doing still done (hooked after it)")
check(not ev('MAIN:IsShown()'), "in a battleground: the honor bar's frame hidden")
check(ev('STACKED') == 0, "…before the game stacks your bars: no room made for it, not even the gap (%s px)" % ev('STACKED'))
check(ev('FADES') == 0 and ev('MAIN:GetAlpha()') == 1, "…no fade-in started on it hidden (its alpha whole)")
check(not ev('SECOND:IsShown()'), "…the other frame (no bar in it): as it is")

# the game looks at its bars again (same bar): stays hidden
ex('MAIN:SetShownBar(HONOR); MAIN:UpdateShownState()')
check(not ev('MAIN:IsShown()') and ev('STACKED') == 0, "the game looks at its bars again: still hidden")
# your XP bar in the other frame (under max level): that one shown, the honor bar not
ex('SECOND:SetShownBar(XP)')
check(ev('SECOND:IsShown()') and not ev('MAIN:IsShown()') and ev('STACKED') == 17, "your XP bar in the other frame: that one stays, room for it only")
ex('SECOND:SetShownBar(NONE); SECOND:Hide(); SECOND:SetAlpha(0); STACK()')

# in a fight too, unless the game guards its frame
ex('INFIGHT = true; COMBAT = true; MAIN:SetShownBar(XP)')
check(ev('MAIN:IsShown()'), "in a fight, the game shows another bar there: shown")
ex('MAIN:SetShownBar(HONOR)')
check(not ev('MAIN:IsShown()') and ev('STACKED') == 0, "…the honor bar again: hidden in a fight too")
ex('MAIN.IsProtected = function() return true end; MAIN:SetShownBar(XP); MAIN:SetShownBar(HONOR)')
check(ev('MAIN:IsShown()'), "…not if the game guards the frame then (one of your bars hung on it)")
ex('MAIN.IsProtected = nil; INFIGHT = false; COMBAT = false; MAIN:UpdateShownState()')
check(not ev('MAIN:IsShown()'), "…after the fight: hidden")

# Edit Mode: shown, to move it
ex('EDIT = true; MAIN.isInEditMode = true; MAIN:UpdateShownState()')
check(ev('MAIN:IsShown()'), "Edit Mode: shown (to move it)")
ex('EDIT = false; MAIN.isInEditMode = false; MAIN:UpdateShownState()')
check(not ev('MAIN:IsShown()') and ev('STACKED') == 0, "…out of it: hidden again, no room made")

# the switch: off shows it, on hides it
ex('NS.db.bgHideHonor = false; NS.BG.HideHonor()')
check(ev('MAIN:IsShown()') and ev('MAIN:GetAlpha()') == 1, "Settings > Battlegrounds, off: shown")
ex('NS.db.bgHideHonor = nil; NS.BG.HideHonor()')
check(not ev('MAIN:IsShown()'), "…on (as standard): hidden")

# out of the battleground: the game takes its honor bar away, its frame as the game has it
ex('INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; MAIN:SetShownBar(NONE); fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(not ev('MAIN:IsShown()') and ev('MAIN.shownBarIndex') == -1, "out of the battleground, no bar left: stays hidden as the game has it")
ex('MAIN:SetShownBar(XP)')
check(ev('MAIN:IsShown()') and ev('STACKED') == 17, "…your XP bar there later: shown, room made for it")
# out of it with the honor bar still in the frame (the game's own switch for it): shown again
ex('INST = { "Arathi Basin", "pvp", 0, "", 15, 0, false, 529 }; MAIN:SetShownBar(HONOR)')
check(not ev('MAIN:IsShown()'), "into a battleground again: hidden")
ex('INST = { "Elwynn Forest", "none", 0, "", 0, 0, false, 0 }; fire("ZONE_CHANGED_NEW_AREA"); tick(0.3)')
check(ev('MAIN:IsShown()'), "out of it, the honor bar kept by the game's switch: shown again")

check(keys_before == (keys("MAIN"), keys("SECOND"), keys("StatusTrackingBarManager")),
      "nothing written in the game's frames (no taint)")
src = open(ROOT + "BG.lua", encoding="utf-8").read()
honor = src[src.find("B.honorHid = "):src.find("-- /wx bg: all of them")]
check("SetHeight" not in honor and "SetPoint" not in honor and "UpdateBottomActionBarPositions" not in honor,
      "the game's frames not sized or moved, its layout not called")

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
