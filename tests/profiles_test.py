# Profiles (Profiles.lua): all of the settings and bars kept by name in WatchXDB (so the sync takes them along); each
# character has its own, made the first time it logs in; at login its own in place, at logout what you changed kept.
# The menu at the top of the settings: use another one (a reload), copy one into yours (a reload), a new one (a copy
# of this one), delete one. Not in a profile: what WatchX gathers, the phone links, the alert profiles, the rebuff
# icons' places (each character's already) – and a big table is never one.
import sys
from harness import load, errors, ui_source

fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

# 1) the first login with profiles: this character's own, a copy of the settings as they are
lua, ex, ev = load(extra_stubs='''WatchXDB = { castWidth = 222, theme = "dark", wizardSeen = true, scanOn = true,
    enemies = { ["Kel-Shade"] = { name = "Kel Shade", kos = true } }, rebuffScale = 1.4, ntfyUrl = "https://ntfy.sh/x" }
BIGDATA = {} for i = 1, 400 do BIGDATA[i] = i end WatchXDB.someGathered = BIGDATA''')
ex('P = NS.Setups; RELOADED = 0; ReloadUI = function() RELOADED = RELOADED + 1 end')
check(ev('P.live') == "Rikerud" and ev('NS.db.setupChar["Rikerud-Forever"]') == "Rikerud", "its own profile, named after it")
check(ev('NS.db.setups.Rikerud.castWidth') == 222 and ev('NS.db.setups.Rikerud.theme') == "dark", "…a copy of the settings as they were")
check(ev('NS.db.setups.Rikerud.enemies == nil and NS.db.setups.Rikerud.ntfyUrl == nil and NS.db.setups.Rikerud.wizardSeen == nil'),
      "…without what WatchX gathers, the phone links, the guide's seen")
check(ev('NS.db.setups.Rikerud.scanOn == nil and NS.db.setups.Rikerud.rebuffScale == nil and NS.db.setups.Rikerud.setups == nil'),
      "…nor the alert profiles' own, the rebuff icons' (each character's already), the profiles")
check(ev('NS.db.setups.Rikerud.someGathered == nil and #NS.db.someGathered == 400'), "a big table: never in a profile, and kept")

# 1b) a big list gathered live, an older small copy in a profile: the live one stays (it was swapped for the small one)
ex('''BIG2 = {} for i = 1, 400 do BIG2[i] = i end
local d = { castWidth = 1, myGathered = BIG2, clearWas = nil }
P.Apply(d, { castWidth = 2, myGathered = { 1, 2, 3 }, clearWas = { weatherDensity = "3" } })
APPLIED = d''')
check(ev('#APPLIED.myGathered') == 400 and ev('APPLIED.castWidth') == 2, "a big list live, a small old copy in the profile: the live one kept")
check(ev('APPLIED.clearWas and APPLIED.clearWas.weatherDensity') == "3", "…an account key a profile kept from before: taken when there's none")
check(ev('NS.db.setups.Rikerud.clearWas == nil') and ev('P.InProfile("clearWas", {}) == false and P.InProfile("mobRanged", {}) == false'),
      "Clear view's saved settings and the ranged mobs learnt: the account's, not a profile's")

# 2) logout: what you changed goes into it
ex('NS.db.castWidth = 260; fire("PLAYER_LOGOUT")')
check(ev('NS.db.setups.Rikerud.castWidth') == 260, "logout: what you changed, kept in it")

# 3) a new one: a copy of this one, this character on it (no reload)
ex('ok, why = P.New("  Raid  ")')
check(ev('ok') is True and ev('P.live') == "Raid" and ev('NS.db.setupChar["Rikerud-Forever"]') == "Raid"
      and ev('NS.db.setups.Raid.castWidth') == 260 and ev('RELOADED') == 0, "a new profile: a copy of this one, used now")
ex('ok2, why2 = P.New("raid"); ok3, why3 = P.New(""); ok4, why4 = P.New(string.rep("x", 30))')
check(ev('ok2') is False and "already" in ev('why2') and ev('ok3') is False and ev('ok4') is False, "…a name taken, none, too long: no")

# 4) use another one: kept, switched, a reload
ex('NS.db.castWidth = 300; done = P.Use("Rikerud")')
check(ev('done') is True and ev('NS.db.setupChar["Rikerud-Forever"]') == "Rikerud" and ev('RELOADED') == 1, "use another one: this character on it, a reload")
check(ev('NS.db.setups.Raid.castWidth') == 300, "…the one it left keeps what you changed")
check(ev('P.Use("Nope")') is False and ev('RELOADED') == 1, "…one that isn't there: nothing")

# 5) the second login (another PC, the file synced): this character's own in place
lua, ex, ev = load(extra_stubs='''WatchXDB = { castWidth = 111, theme = "era", nearbyMax = 3, wizardSeen = true,
    enemies = { ["Kel-Shade"] = { name = "Kel Shade", kos = true } },
    setups = { Main = { castWidth = 333, castBar = true }, Alt = { castWidth = 150 } },
    setupChar = { ["Rikerud-Forever"] = "Main", ["Kim-Forever"] = "Alt", ["Bob-Forever"] = "Alt", ["Zed-Other"] = "Alt" } }''')
ex('P = NS.Setups; RELOADED = 0; ReloadUI = function() RELOADED = RELOADED + 1 end')
check(ev('P.live') == "Main" and ev('NS.db.castWidth') == 333 and ev('NS.db.castBar') is True, "login: its profile in place")
check(ev('NS.db.theme') is None, "…what it hasn't: WatchX's own (not the last character's)")
check(ev('NS.db.nearbyMax') == ev('NS.DEFAULTS.nearbyMax'), "…a setting with a start value: that")
check(ev('NS.db.enemies["Kel-Shade"].kos') is True and ev('NS.db.wizardSeen') is True, "…what WatchX gathers stays")
check(ev('P.Who("Alt")') == "Bob, Kim, Zed-Other", "who uses one (another realm's with it)")

# 6) copy another into yours: the same, a reload, and the reload's logout doesn't undo it
ex('NS.db.castWidth = 999; done = P.CopyInto("Alt"); fire("PLAYER_LOGOUT")')
check(ev('done') is True and ev('NS.db.setups.Main.castWidth') == 150 and ev('RELOADED') == 1,
      "copy one into yours: the same (the reload's logout leaves it)")
check(ev('NS.db.setups.Alt.castWidth') == 150 and ev('NS.db.setupChar["Rikerud-Forever"]') == "Main", "…the other as it was, yours still yours")

# 7) delete: not your own; who used it gets their own again
check(ev('P.Delete("Main")') is False, "your own: can't be deleted")
check(ev('P.Delete("Alt")') is True and ev('NS.db.setups.Alt == nil and NS.db.setupChar["Kim-Forever"] == nil'), "delete another: gone, its characters free")

# 8) a new character (the file from another): its own, a copy of the settings as they are; the others untouched
lua, ex, ev = load(extra_stubs='''WatchXDB = { castWidth = 222, wizardSeen = true, setups = { Kim = { castWidth = 150 }, Rikerud = { castWidth = 5 } },
    setupChar = { ["Kim-Forever"] = "Kim", ["Rikerud-Other"] = "Rikerud" } }''')
ex('P = NS.Setups')
check(ev('P.live') == "Rikerud 2" and ev('NS.db.castWidth') == 222 and ev('NS.db.setups["Rikerud 2"].castWidth') == 222,
      "a new character: its own (the name taken: a 2), as the settings are")
check(ev('NS.db.setups.Kim.castWidth') == 150 and ev('NS.db.setups.Rikerud.castWidth') == 5, "…the others untouched")

# 9) Start over: the profiles stay; an import: this character keeps its profile
ex('NS.ResetSettings()')
check(ev('NS.db.setups.Kim ~= nil and NS.db.setupChar["Kim-Forever"]') == "Kim", "Start over: the profiles stay")
ex('NS.db.setupChar["Rikerud-Forever"] = "Kim"; NS.Setups.AfterImport()')
check(ev('NS.db.setupChar["Rikerud-Forever"]') == "Rikerud 2", "an import: this character stays on its own")

# 10) the settings: the button at the top, its menu, the popups
ex('''SHOWN = {}; StaticPopup_Show = function(which, a, b, data) SHOWN[#SHOWN + 1] = which .. ":" .. tostring(a) .. ":" .. tostring(data) end
NS.OpenWindow("main")''')
check(ev('WatchXSettings.prof ~= nil') and "Rikerud 2" in ev('WatchXSettings.prof:GetText()'), "Settings: Profile: <yours> at the top")
ex('WatchXSettings.prof:GetScript("OnClick")(WatchXSettings.prof)')
check(ev('WatchXSetupMenu ~= nil and WatchXSetupMenu:IsShown()'), "…click: the menu")
ex('M = P.Menu(); names = {} for _, r in ipairs(M.rows) do if r:IsShown() then names[#names + 1] = r.profile end end')
check(ev('table.concat(names, ",")') == "Kim,Rikerud,Rikerud 2", "…every profile: " + str(ev('table.concat(names, ",")')))
check(ev('M.rows[1].copy:IsShown()') and not ev('M.rows[3].copy:IsShown()'), "…Copy on the others, not on yours")
ex('M.rows[1]:GetScript("OnClick")(M.rows[1], "LeftButton")')
check(ev('SHOWN[#SHOWN]') == "WATCHX_SETUP_USE:Kim:Kim", "…click one: use it? " + str(ev('SHOWN[#SHOWN]')))
ex('P.ToggleMenu(WatchXSettings.prof); M.rows[1].copy:GetScript("OnClick")(M.rows[1].copy)')
check(ev('SHOWN[#SHOWN]') == "WATCHX_SETUP_COPY:Kim:Kim", "…Copy: copy it into yours?")
ex('P.ToggleMenu(WatchXSettings.prof); M.rows[1]:GetScript("OnClick")(M.rows[1], "RightButton")')
check(ev('SHOWN[#SHOWN]') == "WATCHX_SETUP_DEL:Kim:Kim", "…right-click: delete it?")
ex('P.ToggleMenu(WatchXSettings.prof); n0 = #SHOWN; M.rows[3]:GetScript("OnClick")(M.rows[3], "RightButton"); M.rows[3]:GetScript("OnClick")(M.rows[3], "LeftButton")')
check(ev('#SHOWN == n0'), "…yours, clicked or right-clicked: nothing")
ex('P.ToggleMenu(WatchXSettings.prof); M.new:GetScript("OnClick")(M.new)')
check(ev('SHOWN[#SHOWN]') == "WATCHX_SETUP_NEW:Rikerud 2:nil", "…+ New profile: its name?")
for which in ("USE", "COPY", "DEL", "NEW"):
    check(ev('StaticPopupDialogs.WATCHX_SETUP_%s ~= nil and StaticPopupDialogs.WATCHX_SETUP_%s.OnAccept ~= nil' % (which, which)), "the popup " + which)
ex('RELOADED = 0; ReloadUI = function() RELOADED = RELOADED + 1 end; StaticPopupDialogs.WATCHX_SETUP_USE.OnAccept(nil, "Kim")')
check(ev('NS.db.setupChar["Rikerud-Forever"]') == "Kim" and ev('RELOADED') == 1, "Yes: used, a reload")

# 11) a new one from scratch: WatchX's own settings and bars, this character on it, a reload; yours keeps what it has
ex('P.ToggleMenu(WatchXSettings.prof); M.fresh:GetScript("OnClick")(M.fresh)')
check(ev('SHOWN[#SHOWN]') == "WATCHX_SETUP_FRESH:nil:nil", "…+ New profile from scratch: its name?")
check(ev('StaticPopupDialogs.WATCHX_SETUP_FRESH ~= nil and StaticPopupDialogs.WATCHX_SETUP_FRESH.OnAccept ~= nil'), "the popup FRESH")
ex('RELOADED = 0; NS.db.castWidth = 123; NS.db.theme = "dark"; ok = P.New("Clean", true); fire("PLAYER_LOGOUT")')
check(ev('ok') is True and ev('NS.db.setupChar["Rikerud-Forever"]') == "Clean" and ev('RELOADED') == 1, "from scratch: this character on it, a reload")
check(ev('NS.db.setups.Clean.castWidth') == 340 and ev('NS.db.setups.Clean.theme') is None, "…WatchX's own: the start layout, no look of yours")
check(ev('NS.db.setups["Rikerud 2"].castWidth') == 123 and ev('NS.db.setups["Rikerud 2"].theme') == "dark", "…the one you had keeps what's in it")
# the top of the settings: What's new · Setup guide · Unlock bars · Profile · Export / import
ex('function rel(b) local _, r = b:GetPoint(1) return r end')
check(ev('rel(WatchXSettings.prof) == WatchXSettings.guide and rel(WatchXSettings.lock) == WatchXSettings.prof'), "Profile next to the setup guide, Unlock bars next to it")

ui = ui_source()
check('{ "Profiles for each character"' in ui and '{ "A new start for the bars"' in ui, "What's new")
check('"|cffffd100Profile|r at the top of the settings' in ui, "the setup guide")
check("**Profiles**" in open("../README.md", encoding="utf-8").read(), "README")
check("Profiles.lua" in open("../WatchX.toc", encoding="utf-8").read(), "in the toc")

err = errors(ev)
check(not err, "no Lua errors" + ("" if not err else ": " + str(err)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
