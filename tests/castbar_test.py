# The cast bar (like Quartz's): off unless switched on; your casts and channels with the spell's icon (its size
# yours), name, "1.2 / 2.5" and the latency in red at the end (from sending the cast to the server starting it).
# In a fight Forever hides your spell: read from the cast's GUID, its cast time from the spell's info.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
CASTING = nil   -- { name, tex, startMS, endMS } (UnitCastingInfo) or a hidden one
UnitCastingInfo = function(u) if u == "player" and CASTING then return CASTING[1], "", CASTING[2], CASTING[3], CASTING[4] end end
CHANNEL = nil
UnitChannelInfo = function(u) if u == "player" and CHANNEL then return CHANNEL[1], "", CHANNEL[2], CHANNEL[3], CHANNEL[4] end end
C_Spell.GetSpellInfo = function(id) if id == 116 then return { name = "Frostbolt", iconID = 135846, castTime = 3000 } end
    if id == 5143 then return { name = "Arcane Missiles", iconID = 136096, castTime = 0 } end return { name = "Spell" .. id, iconID = 1, castTime = 1500 } end
C_Spell.GetSpellDescription = function(id) if id == 5143 then return "Launches Arcane Missiles at the enemy, causing 24 Arcane damage each second for 3 sec." end return "" end
function cb() local box, bar = NS.CastBarFrame() return box, bar end
function shown() local box = NS.CastBarFrame() return box ~= nil and box:IsShown() and box:GetAlpha() > 0 end
''')
# 1) off: nothing
ex('fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-3-1-0-7-116-0001", 116); CASTING = { "Frostbolt", 135846, GetTime() * 1000, GetTime() * 1000 + 3000 }; fire("UNIT_SPELLCAST_START", "player", "Cast-3-1-0-7-116-0001", 116)')
check(not ev('shown()'), "off (normal): no cast bar")
ex('CASTING = nil; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-116-0001", 116); tick(1)')
# 2) on: a cast – name, icon, time, the latency at the end
ex('NS.db.castBar = true; NS.RefreshCast()')
ex(r'''
fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-3-1-0-7-116-0002", 116)
tick(0.12, 0.04)
CASTING = { "Frostbolt", 135846, GetTime() * 1000, GetTime() * 1000 + 2500 }
fire("UNIT_SPELLCAST_START", "player", "Cast-3-1-0-7-116-0002", 116)
tick(0.5, 0.1)
''')
check(ev('shown()'), "on: your cast shows")
check(str(ev('select(2, NS.CastBarFrame()).name:GetText()')) == "Frostbolt", "its name")
t = str(ev('select(2, NS.CastBarFrame()).time:GetText()'))
print("    time: " + t)
check(t.endswith("/ 2.5") and t.startswith("2.0") or t.startswith("1.9"), "the time: '2.0 / 2.5' (the game's 2.5 s – haste and all)")
lw = ev('select(2, NS.CastBarFrame()).lag:GetWidth()')
print("    latency width: %s of %s" % (lw, ev('select(2, NS.CastBarFrame()).mover:GetWidth()')))
check(ev('select(2, NS.CastBarFrame()).lag:IsShown()') and abs(lw - 236 * 0.12 / 2.5) < 2, "the latency (120 ms sent → started) in red at the end: its share of the bar")
check(ev('(select(1, select(2, NS.CastBarFrame()).lag:GetPoint(1)))') == "TOPRIGHT", "…at the end")
check(ev('NS.CastBarFrame().icon:IsShown()') and ev('NS.CastBarFrame().icon:GetWidth()') == 16, "the icon in the bar (normal): as tall as the fill, 16")
check(ev('(select(2, NS.CastBarFrame()).clip:GetPoint(1))') == "TOPLEFT" and ev('(function() local _, bar = NS.CastBarFrame(); local _, _, _, x = bar.clip:GetPoint(1); return x end)()') == 19,
      "…the fill starts after it")
check(ev('select(2, NS.CastBarFrame()).ag:IsPlaying()'), "the fill runs on an animation (no per-frame Lua)")
# done: fades out
ex('CASTING = nil; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-116-0002", 116); fire("UNIT_SPELLCAST_STOP", "player", "Cast-3-1-0-7-116-0002", 116)')
check(ev('NS.CastBarFrame().fade:IsPlaying()'), "cast: it fades out")
ex('local box = NS.CastBarFrame(); box.fade:GetScript("OnFinished")(box.fade)')
check(not ev('shown()'), "…and it's gone")
# 3) in a fight: the spell hidden, the game's times hidden – the GUID and the spell's info
ex(r'''
local id = {} SECRET[id] = true
local st = {} SECRET[st] = true
CASTING = { "x", 1, st, st }
fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-3-1-0-7-116-0003", id)
fire("UNIT_SPELLCAST_START", "player", "Cast-3-1-0-7-116-0003", id)
tick(0.2, 0.1)
''')
check(ev('shown()') and str(ev('select(2, NS.CastBarFrame()).name:GetText()')) == "Frostbolt", "in a fight (the spell hidden): read from the cast's GUID – Frostbolt")
check(str(ev('select(2, NS.CastBarFrame()).time:GetText()')).endswith("/ 3.0"), "…its cast time from the spell's info (3.0)")
# interrupted: red, "Interrupted"
ex('CASTING = nil; fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-3-1-0-7-116-0003", 116)')
check(str(ev('select(2, NS.CastBarFrame()).name:GetText()')) == "Interrupted", "interrupted: 'Interrupted'")
ex('tick(1.5, 0.1); local box = NS.CastBarFrame(); if box.fade:IsPlaying() then box.fade:GetScript("OnFinished")(box.fade) end')
# 4) a channel: from its text when the game doesn't say; the latency at its start
ex(r'''
local st = {} SECRET[st] = true
CHANNEL = { "x", 1, st, st }
fire("UNIT_SPELLCAST_SENT", "player", "", "Cast-3-1-0-7-5143-0004", 5143)
tick(0.1, 0.05)
fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-3-1-0-7-5143-0004", 5143)
tick(0.2, 0.1)
''')
check(ev('shown()') and str(ev('select(2, NS.CastBarFrame()).name:GetText()')) == "Arcane Missiles", "a channel: shows")
check(str(ev('select(2, NS.CastBarFrame()).time:GetText()')).endswith("/ 3.0"), "…3 s, from its text")
check(ev('(select(1, select(2, NS.CastBarFrame()).lag:GetPoint(1)))') == "TOPLEFT", "…the latency at its start")
ex('CHANNEL = nil; fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-3-1-0-7-5143-0004", 5143); local box = NS.CastBarFrame(); box.fade:GetScript("OnFinished")(box.fade)')
check(not ev('shown()'), "channel over: gone")
# 5) the icon: in the bar, beside it (its size yours), or none
ex('NS.db.castIconWhere = "beside"; NS.RefreshCast()')
check(ev('NS.CastIconSize()') == 24 and ev('(function() local _, bar = NS.CastBarFrame(); local _, _, _, x = bar.clip:GetPoint(1); return x end)()') == 2, "beside the bar: 24, the fill the whole bar")
ex('NS.db.castIcon = 40; NS.RefreshCast(); NS.CastPreview(true)')
check(ev('NS.CastBarFrame().icon:GetWidth()') == 40 and ev('shown()'), "icon size 40 (the settings page open: an example)")
ex('NS.db.castIcon = 0; NS.RefreshCast()')
check(not ev('NS.CastBarFrame().icon:IsShown()'), "icon size 0: no icon")
ex('NS.db.castIcon = nil; NS.db.castIconWhere = "none"; NS.RefreshCast()')
check(not ev('NS.CastBarFrame().icon:IsShown()'), "Icon: None – no icon")
ex('NS.db.castIconWhere = nil; NS.db.castIconShow = false; NS.RefreshCast()')
check(not ev('NS.CastBarFrame().icon:IsShown()'), "the old Icon switch off: no icon still")
ex('NS.db.castIconShow = nil; NS.RefreshCast()')
check(ev('NS.CastIconWhere()') == "inside" and ev('NS.CastBarFrame().icon:IsShown()'), "to begin with: in the bar")
ex('NS.CastPreview(false); NS.db.castIcon = nil; NS.db.castIconShow = nil; NS.db.castIconWhere = nil; NS.RefreshCast()')
# 6) the game's own cast bar: see-through while WatchX's is on, back when it's off
ex(r'''
PlayerCastingBarFrame = CreateFrame("StatusBar", "PlayerCastingBarFrame", UIParent)
PlayerCastingBarFrame.unit = "player"
function PlayerCastingBarFrame:SetUnit(u) self.unit = u; if not u then self:Hide() end end
PlayerCastingBarFrame:Show()
NS.RefreshCast()
''')
check(ev('PlayerCastingBarFrame.unit') is None and not ev('PlayerCastingBarFrame:IsShown()'), "the game's cast bar off while WatchX's is on")
ex('PlayerCastingBarFrame.unit = "player"; fire("PLAYER_ENTERING_WORLD", false, true); tick(1.5, 0.5)')
check(ev('PlayerCastingBarFrame.unit') is None, "…again after a loading screen (the game set it up again)")
ex('NS.db.castBar = false; NS.RefreshCast()')
check(ev('PlayerCastingBarFrame.unit') == "player", "…back when WatchX's is off")
# its look, like the shield bar's: the frame (gold, thin, none), the bar (matte, shiny, flat), background, opacity
ex('NS.db.castBar = true; NS.RefreshCast()')
check(ev('(select(4, select(2, NS.CastBarFrame()).edgeF:GetPoint(1)))') == -4, "the frame: gold (normal) – a little outside the bar, like the shield's")
ex('NS.db.castFrame = "thin"; NS.RefreshCast()')
check(ev('(select(4, select(2, NS.CastBarFrame()).edgeF:GetPoint(1)))') in (None, 0), "thin: on the bar")
ex('NS.db.castFX = "plain"; NS.db.castTexture = "flat"; NS.RefreshCast()')
check("WHITE8X8" in str(ev('select(2, NS.CastBarFrame()).fill:GetTexture()')) and not ev('select(2, NS.CastBarFrame()).shade:IsShown()'), "the bar: flat – one colour")
ex('NS.db.castTexture = "shiny"; NS.RefreshCast()')
check("UI-StatusBar" in str(ev('select(2, NS.CastBarFrame()).fill:GetTexture()')), "…shiny: the game's bar")
ex('NS.db.castAlpha = 0.5; NS.RefreshCast()')
check(ev('NS.CastBarFrame():GetAlpha()') == 0.5, "opacity 50%")
ex('NS.db.castFrame = nil; NS.db.castTexture = nil; NS.db.castAlpha = nil; NS.db.castFX = nil; NS.RefreshCast()')
# its style – Blizzard (normal): the game's new cast bar, its own textures and pip, a flash when it's done
ex(r'''
C_Texture = { GetAtlasInfo = function(a) if a:find("^ui%-castingbar") then return { width = 10 } end end }
CASTING = { "Frostbolt", 135846, GetTime() * 1000, GetTime() * 1000 + 3000 }
fire("UNIT_SPELLCAST_START", "player", "Cast-3-1-0-7-116-0008", 116)
tick(0.2, 0.1)
''')
check(ev('NS.CastStyle()') == "blizzard" and ev('select(2, NS.CastBarFrame()).fill:GetAtlas()') == "ui-castingbar-filling-standard", "Style: Blizzard (normal) – the game's own cast bar texture")
check(ev('select(2, NS.CastBarFrame()).spark:GetAtlas()') == "ui-castingbar-pip", "…its pip")
ex('CASTING = nil; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-116-0008", 116)')
check(ev('select(2, NS.CastBarFrame()).flashAg:IsPlaying()'), "…a flash when it's done")
ex('local box = NS.CastBarFrame(); box.fade:GetScript("OnFinished")(box.fade); C_Texture = nil')
# the game's textures not there: one full colour (Solid)
ex('NS.RefreshCast(); NS.CastPreview(true)')
check("WHITE8X8" in str(ev('select(2, NS.CastBarFrame()).fill:GetTexture()')) and ev('select(2, NS.CastBarFrame()).fx.hi:IsShown()') and not ev('select(2, NS.CastBarFrame()).fx.glow:IsShown()'), "no game textures: Solid – one full colour, a light along its top")
ex('NS.CastPreview(false); NS.db.castFX = "flat"; NS.RefreshCast(); NS.CastPreview(true)')
check(not ev('select(2, NS.CastBarFrame()).fx.hi:IsShown()') and not ev('select(2, NS.CastBarFrame()).shade:IsShown()'), "Flat: one flat colour")
ex('NS.CastPreview(false); NS.db.castFX = "glow"')
# an effect (Glow): crisp, a glow on its leading edge flickering a little, heating up as the cast runs – all
# animations (no Lua per frame), only while it runs
ex(r'''
CASTING = { "Frostbolt", 135846, GetTime() * 1000, GetTime() * 1000 + 3000 }
fire("UNIT_SPELLCAST_START", "player", "Cast-3-1-0-7-116-0009", 116)
tick(0.2, 0.1)
''')
check(ev('select(2, NS.CastBarFrame()).fx.glow:IsShown() and select(2, NS.CastBarFrame()).fx.hi:IsShown()'), "Glow: the edge's glow and the light along its top")
check(ev('select(2, NS.CastBarFrame()).heatAg:IsPlaying() and select(2, NS.CastBarFrame()).flickAg:IsPlaying()'), "…heating up and flickering: animations, while it runs")
check(abs(ev('select(2, NS.CastBarFrame()).heatA:GetDuration()') - 3.0) < 0.05, "…the heat over the whole cast (3 s)")
ex('CASTING = nil; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-116-0009", 116)')
check(not ev('select(2, NS.CastBarFrame()).flickAg:IsPlaying()') and not ev('select(2, NS.CastBarFrame()).heatAg:IsPlaying()'), "done: the animations stop")
ex('local box = NS.CastBarFrame(); box.fade:GetScript("OnFinished")(box.fade)')
ex('NS.db.castFX = "plain"; NS.RefreshCast(); NS.CastPreview(true)')
check(not ev('select(2, NS.CastBarFrame()).fx.glow:IsShown()'), "Plain: no effect")
ex('NS.CastPreview(false); NS.db.castFX = "ember"; NS.RefreshCast(); NS.CastPreview(true)')
check(ev('select(2, NS.CastBarFrame()).fx.glow:IsShown()'), "Ember: the effect, in its own colours")
ex('NS.CastPreview(false); NS.db.castFX = nil; NS.RefreshCast()')
# 7) the settings page and /wx cast
ex('NS.db.castBar = true; NS.RefreshCast(); NS.OpenCastSettings(); tick(0.2, 0.1)')
check(ev('WatchXCastOptions and WatchXCastOptions:IsShown()'), "Settings > Cast bar")
ex('CHATLINES = {}; SlashCmdList["WATCHX"]("cast"); tick(0.5, 0.1)')
check(ev('shown()') and "a test" in str(ev('table.concat(CHATLINES, " ")')), "/wx cast: a test")
ex('tick(12, 0.2)')
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
# 8) wand shots in it (off to begin with): each shot fills it to the next, in its own colour – the wand's own bar
# on or off; a spell you cast goes first; stopped: gone
ex(r'''
UnitRangedDamage = function(u) return 1.5, 10, 20 end
C_Spell.GetSpellName = function(id) if id == 5019 then return "Shoot" end if id == 116 then return "Frostbolt" end end
WatchXCastOptions:Hide()   -- (its page shut: no example on it)
local box = NS.CastBarFrame(); if box.fade then box.fade:Stop() end; box:Hide(); NS.CastFinish("done"); box:Hide()
NS.db.castBar = true; NS.db.castFX = "flat"; NS.db.castWand = nil; NS.db.wandTimer = false; NS.RefreshCast(); NS.RefreshSwing()
fire("START_AUTOREPEAT_SPELL"); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-5019-00w1", 5019); tick(0.2, 0.1)
''')
check(not ev('shown()'), "wand shots off (normal): not in the cast bar")
ex('fire("STOP_AUTOREPEAT_SPELL"); tick(3, 0.1); NS.db.castWand = true; NS.RefreshCast(); fire("START_AUTOREPEAT_SPELL"); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-5019-00w2", 5019); tick(0.5, 0.1)')
check(ev('shown()') and str(ev('select(2, NS.CastBarFrame()).name:GetText()')) == "Wand", "on: a wand shot fills the cast bar, named Wand")
check(str(ev('select(2, NS.CastBarFrame()).time:GetText()')).endswith("/ 1.5"), "…to the next shot (your wand's speed: 1.5 s)")
check(not ev('NS.SwingBars()[3]:IsShown()'), "…the wand's own bar off: not shown (timed all the same)")
check(ev('(function() local r, g, b = select(2, NS.CastBarFrame()).fill:GetVertexColor(); return math.abs(r - 0.68) < 0.01 and math.abs(b - 1) < 0.01 end)()'), "…in its own colour (purple)")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-5019-00w2", 5019)')
check(ev('shown()') and not ev('NS.CastBarFrame().fade:IsPlaying()'), "the shot's own 'succeeded': not taken for the end of a cast")
ex('tick(1.3, 0.1)')
check(ev('shown()') and str(ev('select(2, NS.CastBarFrame()).name:GetText()')) == "Wand" and not ev('NS.CastBarFrame().fade:IsPlaying()'), "still shooting: the next shot runs by itself")
ex('NS.db.castColors = { wand = { 0.2, 0.9, 0.3 } }; NS.RefreshCast()')
check(ev('(function() local r, g, b = select(2, NS.CastBarFrame()).fill:GetVertexColor(); return math.abs(r - 0.2) < 0.01 and math.abs(g - 0.9) < 0.01 end)()'), "…its colour yours (Settings: the Wand swatch)")
ex('NS.db.castColors = nil; NS.RefreshCast()')
# a spell while shooting: that one goes first
ex(r'''
CASTING = { "Frostbolt", 135846, GetTime() * 1000, GetTime() * 1000 + 3000 }
fire("UNIT_SPELLCAST_START", "player", "Cast-3-1-0-7-116-00w3", 116); tick(0.1, 0.1)
fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-5019-00w4", 5019); tick(0.2, 0.1)
''')
check(str(ev('select(2, NS.CastBarFrame()).name:GetText()')) == "Frostbolt", "a spell while you shoot: the spell shows (the shot doesn't take its place)")
ex('CASTING = nil; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-116-00w3", 116); fire("UNIT_SPELLCAST_STOP", "player", "Cast-3-1-0-7-116-00w3", 116); tick(0.4, 0.1)')
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-5019-00w5", 5019); tick(0.1, 0.1)')
check(ev('shown()') and str(ev('select(2, NS.CastBarFrame()).name:GetText()')) == "Wand", "…the next shot after it: Wand again")
# the game's own time for each shot (PLAYER_SWING, ranged)
ex('fire("PLAYER_SWING", 1.38, 2); tick(0.1, 0.1)')
check(str(ev('select(2, NS.CastBarFrame()).time:GetText()')).endswith("/ 1.4"), "the game's own time for a shot (1.38 s)")
ex('fire("STOP_AUTOREPEAT_SPELL"); tick(0.1, 0.1)')
check(ev('NS.CastBarFrame().fade:IsPlaying()'), "stopped shooting: gone")
ex('local box = NS.CastBarFrame(); box.fade:GetScript("OnFinished")(box.fade); tick(3, 0.1)')
# the wand's own bar on as well: both
ex('NS.db.wandTimer = nil; NS.RefreshSwing(); fire("START_AUTOREPEAT_SPELL"); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-5019-00w6", 5019); fire("PLAYER_SWING", 1.38, 2); tick(0.2, 0.1)')
check(ev('shown()') and ev('NS.SwingBars()[3]:IsShown()'), "the wand's own bar on too: both")
ex('NS.db.castWand = false; NS.RefreshCast(); tick(0.1, 0.1)')
check(not ev('shown()') and ev('NS.SwingBars()[3]:IsShown()'), "wand shots switched off: out of the cast bar at once, the wand's own bar kept")
ex('fire("STOP_AUTOREPEAT_SPELL"); tick(3, 0.1); NS.db.castFX = nil; NS.db.castWand = nil')
# switched on (its switch): the wand's own bar off meanwhile – one place for them; off: back as it was
ex('NS.db.castWand = nil; NS.db.wandTimer = nil; NS.db.wandTimerWas = nil; NS.SetCastWand(true); NS.StartMove(); tick(0.2, 0.1)')
check(ev('NS.db.castWand') is True and ev('NS.db.wandTimer') is False, "Wand shots on: the wand timer's own bar off")
check(not ev('NS.SwingBars()[3]:IsShown()'), "…unlocked: no wand bar of its own to place (the swing bar's only)")
ex('NS.StopMove(); NS.SetCastWand(false)')
check(ev('NS.db.castWand') is False and ev('NS.db.wandTimer') is not False, "Wand shots off: the wand's own bar back")
ex('NS.db.wandTimer = false; NS.SetCastWand(true); NS.SetCastWand(false)')
check(ev('NS.db.wandTimer') is False, "…as it was (off before: off still)")
ex('NS.db.wandTimer = nil; NS.db.castWand = nil')
# melee swings (Settings > Cast bar: Swings): the main hand's next swing in its own colour, the swing timer's own bar
# off meanwhile; a spell goes first; off: out at once, that bar back as it was
NAME = 'str(select(2, NS.CastBarFrame()).name:GetText())'
TIME = 'str(select(2, NS.CastBarFrame()).time:GetText())'
ex(r'''
UnitAttackSpeed = function(u) return 2.6, nil end
local box = NS.CastBarFrame(); if box.fade then box.fade:Stop() end; box:Hide(); NS.CastFinish("done"); box:Hide()
NS.db.castBar = true; NS.db.castFX = "flat"; NS.db.castSwing = nil; NS.db.swingTimer = nil; NS.db.swingTimerWas = nil
NS.RefreshCast(); NS.RefreshSwing()
fire("PLAYER_ENTER_COMBAT"); fire("PLAYER_SWING", 2.6, 0); tick(0.2, 0.1)
''')
check(not ev('shown()') and ev('NS.SwingBars()[1]:IsShown()'), "swings off (normal): not in the cast bar, on the swing timer's bar")
ex('fire("PLAYER_LEAVE_COMBAT"); tick(4, 0.1); NS.SetCastSwing(true); fire("PLAYER_ENTER_COMBAT"); fire("PLAYER_SWING", 2.6, 0); tick(0.3, 0.1)')
check(ev('NS.db.castSwing') is True and ev('NS.db.swingTimer') is False, "Swings on: the swing timer's own bar off")
check(ev('shown()') and ev(NAME) == "Swing", "…a swing fills the cast bar, named Swing (%s)" % ev(NAME))
check(ev(TIME).endswith("/ 2.6"), "…to the next swing, the game's own time (%s)" % ev(TIME))
check(not ev('NS.SwingBars()[1]:IsShown()'), "…the swing timer's own bar not shown (timed all the same)")
check(ev('(function() local r, g, b = select(2, NS.CastBarFrame()).fill:GetVertexColor(); return math.abs(r - 0.5) < 0.01 and math.abs(b - 1) < 0.01 end)()'), "…in its own colour (blue)")
ex('fire("PLAYER_SWING", 1.9, 1); tick(0.1, 0.1)')
check(ev(NAME) == "Swing" and ev(TIME).endswith("/ 2.6") and not ev('NS.SwingBars()[2]:IsShown()'),
      "the off hand's swing: not in the cast bar, and no bar of its own")
ex(r'''
CASTING = { "Frostbolt", 135846, GetTime() * 1000, GetTime() * 1000 + 3000 }
fire("UNIT_SPELLCAST_START", "player", "Cast-3-1-0-7-116-00s1", 116); tick(0.1, 0.1)
fire("PLAYER_SWING", 2.6, 0); tick(0.1, 0.1)
''')
check(ev(NAME) == "Frostbolt", "a spell while you attack: the spell shows (a swing doesn't take its place)")
ex('CASTING = nil; fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-116-00s1", 116); fire("UNIT_SPELLCAST_STOP", "player", "Cast-3-1-0-7-116-00s1", 116); tick(0.4, 0.1)')
ex('fire("PLAYER_SWING", 2.6, 0); tick(0.1, 0.1)')
check(ev('shown()') and ev(NAME) == "Swing", "…the next swing after it: Swing again")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-1-0-7-6603-00s2", 6603); tick(0.1, 0.1)')
check(ev('shown()') and not ev('NS.CastBarFrame().fade:IsPlaying()'), "an instant spell's 'succeeded': the swing runs on")
ex('NS.SetCastSwing(false); tick(0.1, 0.1)')
check(not ev('shown()') and ev('NS.db.castSwing') is False and ev('NS.db.swingTimer') is not False and ev('NS.SwingBars()[1]:IsShown()'),
      "Swings off: out of the cast bar at once, the swing timer's own bar back")
ex('NS.db.swingTimer = false; NS.SetCastSwing(true); NS.SetCastSwing(false)')
check(ev('NS.db.swingTimer') is False, "…as it was (off before: off still)")
ex('fire("PLAYER_LEAVE_COMBAT"); tick(4, 0.1); NS.db.castFX = nil; NS.db.castSwing = nil; NS.db.swingTimer = nil; NS.RefreshSwing()')
# the settings: its switch, the Wand swatch
ex('NS.OpenCastSettings(); tick(0.2, 0.1)')
txt = ev('''(function() local out = {} for _, f in ipairs(FRAMES) do local p = f while p and p ~= WatchXCastOptions do p = p.__parent end
  if p and f.__text then out[#out + 1] = tostring(f.__text) end end return table.concat(out, "|") end)()''')
check("Wand shots" in txt and "|Wand|" in ("|" + txt + "|"), "Settings > Cast bar: Wand shots, and a Wand colour")
check("Swings" in txt and "|Swing|" in ("|" + txt + "|"), "Settings > Cast bar: Swings, and a Swing colour")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
# unlocked, right-click: hide the swing bar or the wand bar (a caster may want only the wand's), or the cast bar
ex(r'''
MENU = nil; NS.ShowMenu = function(a, title, items) MENU = { title = title, items = items } end
NS.db.castBar = true; NS.RefreshCast(); NS.StartMove(); tick(0.3, 0.1)
WatchXSwing:GetScript("OnMouseUp")(WatchXSwing, "RightButton")
''')
check(ev('MENU and MENU.items[2][1]') == "Hide the swing bar" and ev('MENU.items[3][1]') == "Hide the wand bar", "unlocked, right-click the swing & wand timer: hide the swing bar / the wand bar")
ex('MENU.items[2][2]()')
check(ev('NS.db.swingTimer') is False and ev('NS.db.wandTimer') is not False, "…the swing bar off, the wand bar kept")
ex('WatchXCastBar:GetScript("OnMouseUp")(WatchXCastBar, "RightButton"); for _, it in ipairs(MENU.items) do if it[1] == "Hide the cast bar" then it[2]() end end')
check(ev('NS.db.castBar') is False, "right-click the cast bar: hide it")
ex('NS.StopMove(); NS.db.swingTimer = nil')
# logging in with it on: the game's cast bar off from the start (it showed both – seen in game)
lua, ex, ev = load(extra_stubs='''
WatchXDB = { castBar = true, castWand = true }
PlayerCastingBarFrame = CreateFrame("StatusBar", "PlayerCastingBarFrame", UIParent)
PlayerCastingBarFrame.unit = "player"
function PlayerCastingBarFrame:SetUnit(u) self.unit = u; if not u then self:Hide() end end
''')
check(ev('PlayerCastingBarFrame.unit') is None, "logged in with WatchX's on: the game's cast bar off from the start")
check(ev('NS.db.wandTimer') is False and ev('NS.db.wandTimerWas') is True, "Wand shots on from before: the wand's own bar off now (once), back when they're switched off")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
# 9) a channel's ticks: a notch where each one lands (Blizzard: 8 – its name finds every rank); cut short, the ones
# past its new end go; Arcane Missiles: one a second, however many its rank has; off: none
lua, ex, ev = load(extra_stubs='WatchXDB = { castBar = true }')
ex(r"""
CHANNEL = nil
UnitChannelInfo = function(u) if u == "player" and CHANNEL then return CHANNEL[1], "", CHANNEL[2], CHANNEL[3], CHANNEL[4] end end
CASTING = nil
UnitCastingInfo = function(u) if u == "player" and CASTING then return CASTING[1], "", CASTING[2], CASTING[3], CASTING[4] end end
C_Spell.GetSpellInfo = function(id)
    if id == 10 or id == 10187 then return { name = "Blizzard", iconID = 1, castTime = 0 } end
    if id == 5143 or id == 5145 then return { name = "Arcane Missiles", iconID = 1, castTime = 0 } end
    return { name = "Spell" .. id, iconID = 1, castTime = 1500 } end
C_Spell.GetSpellName = function(id) return C_Spell.GetSpellInfo(id).name end
function notches() local _, bar = NS.CastBarFrame(); local xs = {}
    for _, k in ipairs(bar.notch or {}) do if k:IsShown() then local _, _, _, x = k:GetPoint(1); xs[#xs + 1] = x end end
    return #xs, table.concat(xs, ",") end
NS.RefreshCast()
local now = GetTime() * 1000
CHANNEL = { "Blizzard", 1, now, now + 8000 }
fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-3-1-0-7-10187-0001", 10187)
tick(0.2, 0.1)
""")
n, xs = ev('notches()')
print("    Blizzard notches: %s (%s)" % (n, xs))
check(n == 7 and xs.split(",")[0] == "191", "Blizzard (rank 7, found by its name): 8 ticks – 7 notches, the first an eighth in from the right")
ex('CHANNEL[4] = CHANNEL[3] + 5000; fire("UNIT_SPELLCAST_CHANNEL_UPDATE", "player", "Cast-3-1-0-7-10187-0001", 10187); tick(0.1, 0.1)')
n, xs = ev('notches()')
print("    cut to 5 s: %s (%s)" % (n, xs))
check(n == 4 and xs.split(",")[0] == "174", "hit, cut to 5 s: the ticks keep their time – 4 left, spread out")
ex('CHANNEL = nil; fire("UNIT_SPELLCAST_CHANNEL_STOP", "player", "Cast-3-1-0-7-10187-0001", 10187); tick(1, 0.1)')
ex(r"""
local now = GetTime() * 1000
CHANNEL = { "Arcane Missiles", 1, now, now + 5000 }
fire("UNIT_SPELLCAST_CHANNEL_START", "player", "Cast-3-1-0-7-5145-0002", 5145)
tick(0.2, 0.1)
""")
check(ev('(notches())') == 4, "Arcane Missiles, 5 s: a tick a second – 4 notches")
ex('NS.db.castTicks = false; NS.RefreshCast()')
check(ev('(notches())') == 0, "Channel ticks off: none")
ex('NS.db.castTicks = nil; NS.RefreshCast()')
check(ev('(notches())') == 4, "…on again: back")
ex('fire("UNIT_SPELLCAST_INTERRUPTED", "player", "Cast-3-1-0-7-5145-0002", 5145); CHANNEL = nil')
check(ev('(notches())') == 0, "interrupted: gone with it")
ex(r"""
tick(2, 0.1)
local now = GetTime() * 1000
CASTING = { "Spell116", 1, now, now + 2000 }
fire("UNIT_SPELLCAST_START", "player", "Cast-3-1-0-7-116-0003", 116)
tick(0.2, 0.1)
""")
check(ev('(notches())') == 0, "a cast (not a channel): no notches")
ex('CASTING = nil; fire("UNIT_SPELLCAST_STOP", "player", "Cast-3-1-0-7-116-0003", 116); tick(1, 0.1)')
ex('NS.CastDemo(); tick(3.7, 0.1)')
check(ev('(notches())') == 2, "/wx cast: its channel shows them (3 ticks: 2 notches)")
check(ev('NS.CAST_TICKS[10]') == 8 and ev('NS.CAST_TICKS[15407]') == 3, "the ticks known: Blizzard 8, Mind Flay 3 …")
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
# 10) a new size keeps its middle: the icon from beside the bar (before 2.51) into it, a new width
lua, ex, ev = load(extra_stubs='WatchXDB = { castBar = true, castPoint = { "TOPLEFT", "CENTER", -150, -200 } }')
ex('NS.RefreshCast()')
pt = ev('(function() local p = NS.db.castPoint return p[1] .. "," .. p[3] .. "," .. p[4] end)()')
print("    point: " + str(pt))
check(pt == "TOPLEFT,-132.5,-202", "the icon into the bar: the bar's middle where the whole was (17.5 right, 2 down)")
check(ev('(function() local _, _, _, x, y = WatchXCastBar:GetPoint(1) return x == -132.5 and y == -202 end)()'), "…the bar there now")
ex('NS.RefreshCast()')
check(ev('NS.db.castPoint[3]') == -132.5, "…once (no further each time)")
ex('NS.db.castWidth = 300; NS.RefreshCast()')
check(ev('NS.db.castPoint[3]') == -162.5, "a new width (240 → 300): grows both ways, its middle kept")
ex('NS.db.castIconWhere = "beside"; NS.RefreshCast()')
check(ev('NS.db.castPoint[3]') == -180, "the icon beside it (24 + 11): the whole kept on that middle")
ex('NS.db.castPoint = { "CENTER", "CENTER", 0, -210 }; WatchXCastBar:ClearAllPoints(); WatchXCastBar:SetPoint("CENTER", UIParent, "CENTER", 0, -210); NS.db.castIconWhere = nil; NS.RefreshCast()')
check(ev('NS.db.castPoint[3]') == 0 and ev('NS.db.castPoint[4]') == -210, "kept by its middle: nothing to move")
lua, ex, ev = load(extra_stubs='WatchXDB = { castBar = true, castIconShow = false, castPoint = { "TOPLEFT", "CENTER", -150, -200, 1 } }')
ex('NS.RefreshCast()')
check(ev('NS.db.castPoint[3]') == -150, "no icon before: nothing moves")
# casts sent that never went off (moved, stopped, the target gone): let go after a while, not kept all session
ex(r'''
for i = 1, 200 do fire("UNIT_SPELLCAST_SENT", "player", "Bob", "Cast-3-1-0-7-133-" .. i, 133) end
tick(31, 1)
fire("UNIT_SPELLCAST_SENT", "player", "Bob", "Cast-3-1-0-7-133-x", 133)
SENTLEFT = 0; for _ in pairs(NS.CastSent()) do SENTLEFT = SENTLEFT + 1 end
''')
check(ev('SENTLEFT') == 1, "200 casts sent that never went off: let go after 30 s (%s kept)" % ev('SENTLEFT'))
err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
print("castbar:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
