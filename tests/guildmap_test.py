# Your guild on the map (GuildMap.lua), like OpenMap: where you are goes to your guild (prefix WatchXPos) when you
# moved, else every 30 s – nothing from inside an instance ("gone" once); theirs come back as dots in their class
# colour on the world map and the minimap, with their name. Your own messages back are skipped, a "Q" from someone
# makes you send at once, "X" takes a dot off, one not heard from for 75 s goes, members of your group get no dot.
# One switch for both ways: off, you send nothing and see nobody. "Share my position" off: you send nothing, still see them.
import sys
from harness import load, errors

STUBS = r'''
SENT = {}
C_ChatInfo.SendAddonMessage = function(p, m, ch) if p == "WatchXPos" then SENT[#SENT + 1] = { m = m, ch = ch } end end
POS = { x = 0.5, y = 0.5 }
C_Map.GetPlayerMapPosition = function() return { x = POS.x, y = POS.y, GetXY = function(s) return s.x, s.y end } end
C_Map.GetMapInfo = function(m) return { name = (m == 1429 and "Elwynn Forest" or "Map " .. m) } end
INST = false
function IsInInstance() return INST, INST and "pvp" or "none" end
GROUP = {}
function IsInGroup() return next(GROUP) ~= nil end
function UnitInParty(n) return GROUP[n] or false end
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
PINS, MINI = {}, {}
local HBDP = LibStub and LibStub("HereBeDragons-Pins-2.0", true)
HAVE_HBD = HBDP ~= nil
if HBDP then
  HBDP.AddWorldMapIconMap = function(self, ref, f, m, x, y, flag) if ref == "WatchX-guild" then PINS[f.who] = { m = m, x = x, y = y, f = f, flag = flag } end return true end
  HBDP.AddMinimapIconMap = function(self, ref, f, m, x, y) if ref == "WatchX-guild" then MINI[f.who] = { m = m, x = x, y = y } end return true end
  HBDP.RemoveWorldMapIcon = function(self, ref, f) if ref == "WatchX-guild" then PINS[f.who] = nil end end
  HBDP.RemoveMinimapIcon = function(self, ref, f) if ref == "WatchX-guild" then MINI[f.who] = nil end end
end
function sent(kind) local t = {} for _, s in ipairs(SENT) do if s.m:sub(1, 1) == kind then t[#t + 1] = s end end return t end
function lastP() local p = sent("P"); return p[#p] and p[#p].m end
function hear(m, ch, from, prefix) fire("CHAT_MSG_ADDON", prefix or "WatchXPos", m, ch or "GUILD", from or "Bram-Stone") end
''')
check(ev('HAVE_HBD'), "HereBeDragons is there (the dots are its pins)")

# 1) logging in: asks the others once, and says where you are – to the guild
check(ev('#sent("Q")') == 1 and ev('sent("Q")[1].ch') == "GUILD", "logging in: asks the guild once (Q)")
p = str(ev('lastP()'))
print("    sent: " + p.replace("\t", " | "))
check(p.startswith("P\t1424\t5000\t5000\tMAGE\t31\t"), "…and sends your spot: map, x, y, class, level (to the guild)")
token = p.split("\t")[-1]

# 2) standing still: every 30 s only; moved: within 3 s
ex('SENT = {}; tick(20, 1)')
check(ev('#sent("P")') == 0, "standing still: nothing new for 20 s")
ex('tick(12, 1)')
check(ev('#sent("P")') == 1, "…then one after 30 s (still there)")
ex('SENT = {}; POS.x = 0.52; tick(3.5, 0.5)')
check(str(ev('lastP()')).startswith("P\t1424\t5200\t5000"), "moved: sent within 3 s")
ex('SENT = {}; POS.x = 0.5201; tick(4, 0.5)')
check(ev('#sent("P")') == 0, "a tiny step: not sent")

# 3) a guild member's spot: a dot on the world map and the minimap, in their class colour, their name under it
ex('hear("P\\t1429\\t4000\\t6000\\tWARRIOR\\t40\\tabcdef")')
check(ev('PINS["Bram-Stone"] ~= nil and PINS["Bram-Stone"].m') == 1429 and abs(ev('PINS["Bram-Stone"].x') - 0.4) < 1e-9
      and abs(ev('PINS["Bram-Stone"].y') - 0.6) < 1e-9, "their spot: a dot on the world map (Elwynn 40, 60)")
check(ev('PINS["Bram-Stone"].flag') == 2, "…shown on the zone and its continent")
check(ev('MINI["Bram-Stone"] ~= nil'), "…and on the minimap")
check(ev('PINS["Bram-Stone"].f.label:GetText()') == "Bram", "…their first name under it")
check(ev('NS.GuildMapCount()') == 1, "one guild member on the map")
ex('hear("P\\t1429\\t4100\\t6000\\tWARRIOR\\t40\\tabcdef")')
check(abs(ev('PINS["Bram-Stone"].x') - 0.41) < 1e-9, "they move: the dot moves")
# hover: who, level, class, zone
ex('GameTooltip.__lines = {}; GameTooltip.AddLine = function(self, t) self.__lines[#self.__lines + 1] = t end; GameTooltip.AddDoubleLine = GameTooltip.AddLine')
ex('local f = PINS["Bram-Stone"].f; f:GetScript("OnEnter")(f)')
tip = " | ".join(str(v) for v in ev('GameTooltip.__lines').values())
print("    tooltip: " + tip)
check("Bram Stone" in tip and "Level 40" in tip and "Elwynn Forest" in tip, "hover: who, level and class, the zone")

# 4) not theirs: your own message back, another channel, another addon
ex('hear("P\\t1429\\t1000\\t1000\\tMAGE\\t31\\t%s", "GUILD", "Rikerud-Berg")' % token)
check(ev('PINS["Rikerud-Berg"] == nil'), "your own message back from the guild: no dot for you")
ex('hear("P\\t1429\\t1000\\t1000\\tROGUE\\t31\\t123456", "WHISPER", "Sly-Fox")')
ex('hear("P\\t1429\\t1000\\t1000\\tROGUE\\t31\\t123456", "GUILD", "Sly-Fox", "OtherAddon")')
check(ev('PINS["Sly-Fox"] == nil'), "a whisper, another addon's prefix: nothing")
ex('hear("P\\tx\\t\\t", "GUILD", "Odd-One"); hear("P\\t1429\\t99999\\t1\\tMAGE\\t1\\t1", "GUILD", "Odd-One")')
check(ev('PINS["Odd-One"] == nil'), "a broken message: nothing")

# 5) someone asks (Q): you send at once, moved or not
ex('SENT = {}; hear("Q\\t777777", "GUILD", "Kari-Berg"); tick(3.5, 0.5)')
check(ev('#sent("P")') == 1, "someone switched it on (Q): your spot goes at once")

# 6) in your group: the game's own dot – none from WatchX
ex('GROUP["Bram-Stone"] = true; fire("GROUP_ROSTER_UPDATE"); tick(0.5, 0.1)')
check(ev('PINS["Bram-Stone"] == nil') and ev('MINI["Bram-Stone"] == nil'), "in your group: no WatchX dot (the game shows them)")
ex('GROUP = {}; fire("GROUP_ROSTER_UPDATE"); tick(0.5, 0.1)')
check(ev('PINS["Bram-Stone"] ~= nil'), "…left the group: back")
ex('PLACED = 0; local oP = NS.GuildMap.PlaceAll; NS.GuildMap.PlaceAll = function(...) PLACED = PLACED + 1 return oP(...) end; for i = 1, 20 do fire("GROUP_ROSTER_UPDATE") end; tick(0.5, 0.1); NS.GuildMap.PlaceAll = oP')
check(ev('PLACED') == 1, "…a burst of the group's news (a battleground filling): their dots placed once (%s)" % ev('PLACED'))

# 7) gone (X): the dot goes; not heard from for 75 s: it goes too
ex('hear("X\\tabcdef")')
check(ev('PINS["Bram-Stone"] == nil') and ev('NS.GuildMap.members["Bram-Stone"] == nil'), "X (gone): their dot goes")
# in and out of battlegrounds all evening (P, X, P, X …): their dots used again, not two new frames each time
ex(r'''PINFRAMES = 0
local cf = CreateFrame
CreateFrame = function(...) PINFRAMES = PINFRAMES + 1 return cf(...) end
for i = 1, 10 do hear("P\t1429\t4000\t6000\tWARRIOR\t40\tabcdef"); hear("X\tabcdef") end
CreateFrame = cf''')
check(ev('PINFRAMES') <= 2, "in and out of a battleground 10 times: their dots used again (%s new frames)" % ev('PINFRAMES'))
ex('hear("P\\t1429\\t4000\\t6000\\tPRIEST\\t60\\t222222", "GUILD", "Lys-Dag"); tick(45, 1)')
check(ev('PINS["Lys-Dag"] ~= nil') and ev('PINS["Lys-Dag"].f:GetAlpha()') < 1, "not heard from for 45 s: still there, fainter")
ex('tick(35, 1)')
check(ev('PINS["Lys-Dag"] == nil'), "…75 s: gone")

# 8) inside an instance (a battleground): "gone" once, then nothing
ex('SENT = {}; INST = true; tick(10, 1)')
check(ev('#sent("X")') == 1 and ev('#sent("P")') == 0, "in an instance: 'gone' once, no spot")
ex('INST = false; tick(3.5, 0.5)')
check(ev('#sent("P")') == 1, "out again: your spot goes at once")

# 9) /wx guild: who's sharing
ex('hear("P\\t1429\\t4000\\t6000\\tWARRIOR\\t40\\tabcdef"); CHATLINES = {}; SlashCmdList.WATCHX("guild")')
said = " ".join(str(v) for v in ev('CHATLINES').values())
check("1 guild member shares" in said and "Bram Stone" in said and "Elwynn Forest" in said, "/wx guild: who shares, and where")

# 10) the settings page lists them
ex('NS.OpenWindow("guildmap"); tick(0.3, 0.1)')
check(ev('WatchXGuildMapOptions:IsShown()'), "Settings > Guild on the map: its page")
txt = str(ev('(function() for _, f in ipairs(FRAMES) do if f.__parent == WatchXGuildMapOptions and f.__kind == "FontString" and tostring(f:GetText()):find("Bram Stone", 1, true) then return f:GetText() end end end)()'))
check("Bram Stone" in txt, "…who's sharing now, listed")
ex('NS.db.guildMini = false; NS.GuildMap.PlaceAll()')
check(ev('MINI["Bram-Stone"] == nil') and ev('PINS["Bram-Stone"] ~= nil'), "minimap off: on the world map only")
ex('NS.db.guildMini = nil; NS.db.guildNames = false; NS.GuildMap.PlaceAll()')
check(ev('PINS["Bram-Stone"].f.label:GetText()') == "", "names off: just the dot")
ex('NS.db.guildNames = nil')

# 11) share my position off: "gone" once, nothing more from you – but you still see them
ex('SENT = {}; NS.SetGuildShare(false)')
check(ev('#sent("X")') == 1 and ev('NS.db.guildShare') == False, "share my position off: 'gone' sent once")
ex('SENT = {}; POS.x = 0.25; tick(40, 1); hear("Q\\t777777", "GUILD", "Kari-Berg"); tick(4, 0.5)')
check(ev('#sent("P")') == 0 and ev('#sent("X")') == 0, "…then nothing: moved, 30 s, someone asks – not sent")
ex('hear("P\\t1429\\t4200\\t6000\\tWARRIOR\\t40\\tabcdef")')
check(ev('PINS["Bram-Stone"] ~= nil') and abs(ev('PINS["Bram-Stone"].x') - 0.42) < 1e-9, "…and you still see theirs")
ex('CHATLINES = {}; SlashCmdList.WATCHX("guild")')
said = " ".join(str(v) for v in ev('CHATLINES').values())
check("You're hidden" in said, "/wx guild: says you're hidden")
ex('CHATLINES = {}; SlashCmdList.WATCHX("guild show"); tick(0.5, 0.5)')
check(ev('NS.db.guildShare') == True and str(ev('lastP()')).startswith("P\t1424\t2500\t5000"), "/wx guild show: your spot goes at once")
ex('SENT = {}; SlashCmdList.WATCHX("guild hide")')
check(ev('NS.db.guildShare') == False and ev('#sent("X")') == 1, "/wx guild hide: hidden again ('gone')")
ex('NS.OpenWindow("guildmap"); tick(0.1, 0.1)')
cbs = ev('(function() local t = {} for _, f in ipairs(FRAMES) do if f.__kind == "CheckButton" and f.__parent == WatchXGuildMapOptions then t[#t + 1] = f end end return t end)()')
print("    settings switches: %d" % len(list(cbs.values())))
ex('SENT = {}; NS.SetGuildShare(true)')
check(ev('#sent("P")') == 1, "share on again: sent")

# 12) switched off: you tell them you're gone, send nothing more, and see nobody
ex('SENT = {}; NS.SetGuildMap(false)')
check(ev('#sent("X")') == 1, "switched off: 'gone' sent once")
check(ev('PINS["Bram-Stone"] == nil') and ev('NS.GuildMapCount()') == 0, "…every dot gone")
ex('SENT = {}; POS.x = 0.3; tick(40, 1); hear("P\\t1429\\t4000\\t6000\\tWARRIOR\\t40\\tabcdef")')
check(ev('#sent("P")') == 0 and ev('PINS["Bram-Stone"] == nil'), "…nothing sent, nothing shown")
ex('CHATLINES = {}; SlashCmdList.WATCHX("guild on"); tick(1, 0.5)')
check(ev('NS.db.guildMap') == True and ev('#sent("P")') == 1 and ev('#sent("Q")') == 1,
      "/wx guild on: on again – asks, and sends your spot")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:400] if errs else ""))
print("guild map:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
