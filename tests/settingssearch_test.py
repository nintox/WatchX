# Search the settings: a box on top of the settings' list – a word or two, every place it's in (any page) listed in
# place of the page; click one (or Enter: the first): its page, scrolled to it, the line lit up. Empty: the page back.
# /wx find <words>. The pages' words read once a search, again after the window was shut.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex('UnitClass = function() return "Rogue", "ROGUE" end')   # (a rogue: the Combo points page is in the list)
ex(r'''
-- like the game: a frame's children and regions (the stand-in frames know their parent)
function kids()
    KIDS, REGS = {}, {}
    for _, f in ipairs(FRAMES) do
        local p = f.__parent
        if p then
            if f.__kind == "FontString" or f.__kind == "Texture" then REGS[p] = REGS[p] or {}; table.insert(REGS[p], f)
            else KIDS[p] = KIDS[p] or {}; table.insert(KIDS[p], f) end
        end
    end
end
function methods:GetChildren() if not KIDS then kids() end return unpack(KIDS[self] or {}) end
function methods:GetRegions() if not KIDS then kids() end return unpack(REGS[self] or {}) end
function methods:SetParent(p) self.__parent = p; KIDS = nil end
local oNew = NewFrame
NewFrame = function(...) KIDS = nil return oNew(...) end
NS.OpenWindow("main"); kids()
box = WatchXSettings.search; res = WatchXSettings.results
function search(q) box:SetText(q); box:GetScript("OnTextChanged")(box); tick(0.3, 0.1) end
function shown() local t = {} for _, r in ipairs(res.rows) do if r:IsShown() and r.e then t[#t + 1] = r.e.title .. ":" .. r.e.text end end return t end
''')
check(ev('box ~= nil and box:GetParent() == WatchXSettings.nav'), "a search box on top of the settings' list")
# its list and its light inside the window, where the pages are – never a frame of their own over the screen
check(ev('res:GetParent() ~= nil and res:GetParent():GetParent() == WatchXSettings'), "the found places inside the window (not over the whole screen)")
check(ev('WatchXSettings.flash:GetParent() ~= nil'), "…the light too")
bottom = ev('(function() local _, _, _, _, y = WatchXSettings.navButtons[#WatchXSettings.navButtons]:GetPoint(1) return y end)()')
check(bottom - 22 > -(660 - 49 - 6) + 26, "the pages still fit under it, over the /wx line (last at %s)" % bottom)

ex('search("combo")')
hits = list(ev('shown()').values())
print("    combo:", hits[:6])
check(res_shown := ev('res:IsShown()'), "typed: the places listed instead of the page")
check(hits and hits[0] == "Combo points:Combo points", "the page itself first")
check(any(h.startswith("Health & power:") for h in hits) and any(h.startswith("Nameplates:") for h in hits),
      "and lines on other pages (Health & power, Nameplates): " + str(hits[:8]))
check(not ev('WatchXComboOptions:IsShown()'), "the page under it hidden")

ex('search("charging glow")')
hits = list(ev('shown()').values())
check(len(hits) >= 1 and all("charging" in h.lower() and "glow" in h.lower() for h in hits), "two words: lines with both – " + str(hits))

ex('search("zzzqqq")')
check(ev('res.empty:IsShown()') and len(list(ev('shown()').values())) == 0, "nothing found: said")

# click one: its page, scrolled to it, lit up
ex('search("sound")')
e = 'res.rows[1].e'
first_title = ev(e + '.title'); first_key = ev(e + '.key')
ex('res.rows[1]:GetScript("OnClick")(res.rows[1]); tick(0.2, 0.1)')
check(not ev('res:IsShown()') and ev('NS.SettingsShown()') == first_key, "a click: its page (%s)" % first_title)
ex('search("swing timer"); local r = res.rows[1]; for _, x in ipairs(res.rows) do if x.e and x.e.obj then r = x break end end; PICK = r.e; r:GetScript("OnClick")(r); tick(0.2, 0.1)')
check(ev('WatchXSettings.flash:IsShown() and WatchXSettings.flash.ag:IsPlaying()'), "the line lit up, fading")
check(ev('select(2, WatchXSettings.flash:GetPoint(1)) == PICK.obj'), "…round the line found")
check(ev('NS.SettingsShown()') == ev('PICK.key'), "on its page")

# Enter: the first; Esc empties it, the page back
ex('search("cast bar"); box:GetScript("OnEnterPressed")(box); tick(0.2, 0.1)')
check(ev('NS.SettingsShown()') == "castbar" and not ev('res:IsShown()'), "Enter: the first – Cast bar")
ex('search("stealth"); box:GetScript("OnEscapePressed")(box); box:GetScript("OnTextChanged")(box); tick(0.3, 0.1)')
check(ev('box:GetText()') == "" and not ev('res:IsShown()') and ev('NS.SettingsShown()') == "castbar", "Esc: empty, the page you were on back")

# a page from the list: the search's list away
ex('search("stealth"); NS.OpenWindow("main")')
check(not ev('res:IsShown()') and ev('NS.SettingsShown()') == "main", "a page clicked in the list: shown, the search's list away")

# /wx find
ex('WatchXSettings:Hide(); SlashCmdList.WATCHX("find rare scan"); tick(0.3, 0.1)')
check(ev('WatchXSettings:IsShown() and res:IsShown()') and ev('box:GetText()') == "rare scan", "/wx find rare scan: the settings, searched")
check(any("rare scan" in h.lower() for h in ev('shown()').values()), "…its places listed")

# the index: read once, again after the window was shut
ex('search("kos")')
check(ev('WatchXSettings.index ~= nil'), "read once")
ex('WatchXSettings:Hide()')
check(ev('WatchXSettings.index == nil'), "shut: read again next time")

ui = open("../UI.lua", encoding="utf-8").read()
check('"Search the settings"' in ui and "/wx find <words>" in ui, "What's new and the setup guide")
check(errors(ev) == [], "no errors: " + str(errors(ev)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
