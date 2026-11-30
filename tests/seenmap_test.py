# A player's last spot, from their card ("Where … on the map »"): a pin on the world map and minimap (the game's own
# map pin too), the map turned to that zone if open – never opened by WatchX itself (it'd taint the game's windows).
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
PINS = {}
local HBDP = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
if HBDP then
  HBDP.AddWorldMapIconMap = function(self, ref, f, m, x, y) if ref == "WatchX-focus" then PINS.world = { m, x, y } end end
  HBDP.AddMinimapIconMap = function(self, ref, f, m, x, y) if ref == "WatchX-focus" then PINS.mini = { m, x, y } end end
end
WAY = nil
C_Map = C_Map or {}; C_Map.SetUserWaypoint = function(pt) WAY = pt end
UiMapPoint = { CreateFromCoordinates = function(m, x, y) return { m = m, x = x, y = y } end }
local r = NS.EnemyRecord("Bram-Stone", "Bram Stone"); r.class = "WARRIOR"; NS.SetKOS("Bram-Stone", true)
r.seenAt = { m = 1434, x = 0.452, y = 0.341, t = time() - 600, z = "Stranglethorn Vale", by = "Kari-Berg" }
if WorldMapFrame then WorldMapFrame:Hide() end   -- (the map shut)
NS.ShowHistory("kos"); tick(0.3, 0.1)
for _, row in ipairs(WatchXHistory.lp.rows) do if row.key == "Bram-Stone" then row:GetScript("OnClick")(row, "LeftButton") end end
tick(0.2, 0.1)
''')
# the side card's Where line: clickable
ok = ev('''(function()
  for _, b in ipairs(WatchXHistory.lp.card.lines.pool) do
    if b:IsShown() and (b.text:GetText() or ""):find("Where") then
      if (b.right:GetText() or ""):find("on the map") and b.run then b.run(); return true end
    end
  end
  return false end)()''')
check(ok, "the card's Where line: 'on the map »', clickable")
check(ev('PINS.world and PINS.world[1]') == 1434 and ev('PINS.mini ~= nil'), "a pin on the world map and the minimap, at that spot")
check(ev('WAY and WAY.m') == 1434, "…the game's own map pin too")
said = str(ev('table.concat(CHATLINES, " ")'))
check("on your map" in said and "45.2, 34.1" in said and "press M" in said, "it says where – and to press M (the map's not opened by WatchX)")
# the map open: turned to that zone
ex('MAPID = nil; WorldMapFrame:Show(); WorldMapFrame.SetMapID = function(self, m) MAPID = m end; NS.ShowSeenOnMap("Bram-Stone")')
check(ev('MAPID') == 1434, "the map open: turned to that zone")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("seen on map:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
