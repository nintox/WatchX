# Every settings page, every button on it: a click does something without a Lua error (as a rogue, a mage and a
# druid – their own pages too). A choice is picked from a list (a "v" on it), a "»" only ever takes you to another
# page. Unlocked from the settings: the window shrinks to its top line and fades; locked: back as it was.
import sys
from harness import load, errors

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond:
        fails.append(what)

KEYS = ["main", "alerts", "resources", "castbar", "swing", "shield", "range", "flow", "gear", "combo", "procs", "sell", "restock",
        "enemies", "plates", "enemycds", "kos", "planner", "avoid", "level", "buffs", "rebuff", "ranks", "legacy", "guildmap"]
for cls in ("ROGUE", "MAGE", "DRUID"):
    lua, ex, ev = load(extra_stubs='function UnitClass() return "X", "%s" end; GetCursorInfo = function() end' % cls)
    ex(r'''
    function VIS(f, top) local p = f while p do if not p.__shown then return false end if p == top then return true end p = p.__parent end return false end
    function CLEAN(t) return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end
    StaticPopup_Show = function() end
    ''')
    ex('NS.OpenSettings()')
    bad, dead, links, total = [], [], [], 0
    for k in KEYS:
        ex('NS.OpenWindow("%s")' % k)
        n = int(ev(r'''(function() BTNS = {}
          for _, f in ipairs(FRAMES) do
            if (f.__kind == "Button" or f.__kind == "CheckButton") and VIS(f, WatchXSettings) then BTNS[#BTNS + 1] = f end
          end return #BTNS end)()'''))
        for i in range(1, n + 1):
            r = ev(r'''(function(i, key)
              local b = BTNS[i]
              local name = CLEAN(b.__text)
              local fn = b.__scripts.OnClick or b.__scripts.OnMouseDown or b.__scripts.OnMouseUp
              if not fn then return "DEAD|" .. name end
              local before, page = #ERRS, NS.SettingsShown()
              local ok, err = pcall(fn, b, "LeftButton", false)
              local moved = NS.SettingsShown() ~= key
              if moved then NS.OpenWindow(key) end
              if WatchXMenu then WatchXMenu:Hide() end
              if not ok then return "ERR|" .. name .. " :: " .. tostring(err):sub(1, 160) end
              if #ERRS > before then return "ERR|" .. name .. " :: " .. tostring(ERRS[#ERRS]):sub(1, 160) end
              if name:find("»", 1, true) and not moved then return "LINK|" .. name end
              return "ok"
            end)(%d, "%s")''' % (i, k))
            total += 1
            kind, _, what = r.partition("|")
            if kind == "ERR": bad.append("%s: %s" % (k, what))
            if kind == "DEAD": dead.append("%s: %s" % (k, what))
            if kind == "LINK": links.append("%s: %s" % (k, what))
    check(total > 300, "%s: %d buttons on the settings pages clicked" % (cls.lower(), total))
    check(not bad, "%s: …none with a Lua error %s" % (cls.lower(), bad[:3]))
    check(not dead, "%s: …none that does nothing %s" % (cls.lower(), dead[:3]))
    check(not links, "%s: …a » takes you to another page %s" % (cls.lower(), links[:3]))
    check(errors(ev) == [], "%s: no Lua errors %s" % (cls.lower(), errors(ev)[:1]))

# unlocked from the settings: out of the way; locked: back
lua, ex, ev = load()
ex('NS.OpenSettings(); NS.OpenWindow("main"); WatchXSettings.lock:GetScript("OnClick")(WatchXSettings.lock)')
check(ev('NS.IsMoving()') and ev('WatchXSettings:IsShown()') and ev('WatchXSettings:GetHeight()') == 50 and ev('WatchXSettings:GetAlpha()') < 1,
      "Unlock bars in the settings: the window shrinks to its top line, faded")
ex('WatchXSettings.IsMouseOver = function() return true end; tick(0.3, 0.1)')
check(ev('WatchXSettings:GetAlpha()') == 1, "…pointed at: seen in full")
ex('WatchXSettings.IsMouseOver = function() return false end; tick(0.3, 0.1)')
check(ev('WatchXSettings:GetAlpha()') < 1, "…the mouse off it: faded again")
ex('WatchXSettings.lock:GetScript("OnClick")(WatchXSettings.lock)')
check(not ev('NS.IsMoving()') and ev('WatchXSettings:GetHeight()') == 720 and ev('WatchXSettings:GetAlpha()') == 1 and ev('WatchXSettings:GetScript("OnUpdate")') is None,
      "Lock bars: the window back as it was")
# the page list: an icon on each, a dot on each part with a switch (green on, grey off) – kept as things are
ex('NS.OpenWindow("castbar")')
check(ev('(function() for _, b in ipairs(WatchXSettings.navButtons) do if not b.icon:GetTexture() then return false end end return true end)()'),
      "the page list: an icon on every page")
ex('function NAVB(k) for _, b in ipairs(WatchXSettings.navButtons) do if b.key == k then return b end end end')
check(ev('NAVB("castbar").dot ~= nil') and ev('NAVB("main").dot == nil'), "…a dot on a part with a switch (not on the WatchX page)")
ex('NS.db.castBar = false; NS.PaintNav()')
check(ev('(function() local r, g = NAVB("castbar").dot:GetVertexColor() return g < 0.5 end)()'), "…the cast bar off: grey")
ex('''local cb
for _, f in ipairs(FRAMES) do
  local p = f.__parent
  while p and p ~= WatchXCastOptions do p = p.__parent end
  if p and f.__kind == "CheckButton" and not cb then cb = f end
end
cb:SetChecked(true); cb:GetScript("OnClick")(cb); cb:GetScript("PostClick")(cb)''')
check(ev('NS.db.castBar') is True and ev('(function() local r, g = NAVB("castbar").dot:GetVertexColor() return g > 0.7 and r < 0.5 end)()'), "…switched on on its page: green at once")
ex('NAVB("castbar"):GetScript("OnEnter")(NAVB("castbar"))')
check(errors(ev) == [], "…pointing at it: what the page is, and on or off")
print("settings clicks:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
