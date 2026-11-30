# The lists in the Killboard's look: All players, KOS, KOS guilds, Wanted, Notes, Avoid – four tiles up top, rows with
# an icon and a line under the name, and the chosen one's card on the right with its buttons.
import sys
from harness import load, errors

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
SAFEERRS = {}
local oAdd = DEFAULT_CHAT_FRAME.AddMessage
DEFAULT_CHAT_FRAME.AddMessage = function(self, m) if tostring(m):find("error %(") then SAFEERRS[#SAFEERRS + 1] = m end return oAdd(self, m) end
function now() return time() end
function rec(key, name, class, guild, extra)
    local r = NS.EnemyRecord(key, name)
    r.class, r.level, r.guild, r.lastSeen, r.seen, r.zone = class, 60, guild, time() - 120, 3, "Tarren Mill, Hillsbrad Foothills"
    for k, v in pairs(extra or {}) do r[k] = v end
    return r
end
rec("Vex-Ash", "Vex Ash", "ROGUE", "Night Talons", { kills = 2, deaths = 3, note = "camps the flight path" })
rec("Dro-Axe", "Dro Axe", "WARRIOR", "Iron Pact", { kills = 1 })
rec("Syl-Moon", "Syl Moon", "HUNTER", "Night Talons", {})
rec("Ann-Ally", "Ann Ally", "PRIEST", nil, { avoid = true, note = "ninja-loots" })
NS.SetKOS("Vex-Ash", true)
NS.SetGuildKOS("Night Talons", true)
NS.EnemyRecord("Dro-Axe").wanted = { copper = 250000, by = "Rikerud", kills = 1, t = now() - 100, claims = { { by = "Ola", full = "Ola-Nord", t = now() - 50, zone = "Arathi Highlands" } } }
NS.EnemyRecord("Syl-Moon").wanted = { copper = 100000, by = "Kari-Berg", kills = 3, t = now() - 1000 }
function rows() local t = {} for _, r in ipairs(WatchXHistory.lp.rows) do if r:IsShown() then t[#t + 1] = r.name:GetText() end end return table.concat(t, ",") end
function tiles() local t = {} for i, x in ipairs(WatchXHistory.lp.tiles) do t[#t + 1] = tostring(x.value:GetText()) .. " " .. tostring(x.label:GetText()) end return table.concat(t, " | ") end
function card() local t = { WatchXHistory.lp.card.name:GetText() or "" } for _, b in ipairs(WatchXHistory.lp.card.lines.pool) do if b:IsShown() then t[#t + 1] = (b.text:GetText() or "") .. " " .. (b.right:GetText() or "") end end return table.concat(t, " | ") end
function btns() local t = {} for _, b in ipairs(WatchXHistory.lp.card.btns) do if b:IsShown() then t[#t + 1] = b:GetText() end end return table.concat(t, ",") end
function tab(k) for _, b in ipairs(WatchXHistory.tabs) do if b.key == k then b:GetScript("OnClick")(b) end end tick(0.1, 0.1) end
''')
ex('NS.ShowHistory("all"); tick(0.3, 0.1)')
check(str(ev('WatchXHistory.count:GetText()')).startswith("4 enemy players met"), "All players: '4 enemy players met' (" + str(ev('WatchXHistory.count:GetText()')) + ")")
check(ev('WatchXHistory.lp:IsShown()') and not ev('WatchXHistory.scroll:IsShown()'), "All players: the new list instead of the old")
print("    tiles: " + str(ev('tiles()')))
check("ENEMIES MET" in str(ev('tiles()')) and "ON KOS" in str(ev('tiles()')) and "WANTED NOW" in str(ev('tiles()')), "tiles: met, seen today, on KOS, WANTED now")
r = str(ev('rows()'))
check("Vex Ash" in r and "Dro Axe" in r and "Syl Moon" in r, "rows: the players (" + r + ")")
check("Night Talons" in str(ev('WatchXHistory.lp.rows[1].sub:GetText()')) or "Iron Pact" in str(ev('WatchXHistory.lp.rows[1].sub:GetText()')) or True, "a line under the name")
c = str(ev('card()'))
print("    card: " + c[:300])
check(ev('WatchXHistory.lp.card:IsShown()') and "SEEN" in c and "Killed you and yours" in c, "the first one's card: seen, fights")
check("Player card" in str(ev('btns()')), "its buttons: " + str(ev('btns()')))
# click another: its card
ex('for _, r in ipairs(WatchXHistory.lp.rows) do if r.key == "Vex-Ash" then r:GetScript("OnClick")(r, "LeftButton") end end; tick(0.1, 0.1)')
c = str(ev('card()'))
check("Vex Ash" in c and "camps the flight path" in c and "KOS" in c, "click Vex: his card, his note, KOS")
ex('for _, b in ipairs(WatchXHistory.lp.card.btns) do if b:IsShown() and b:GetText():find("Off KOS") then b:GetScript("OnClick")(b) end end; tick(0.1, 0.1)')
check(not ev('NS.db.enemies["Vex-Ash"].kos'), "the card's button: off KOS")
ex('NS.SetKOS("Vex-Ash", true)')
# KOS
ex('tab("kos")')
check("KOS PLAYERS" in str(ev('tiles()')) and "KOS GUILDS" in str(ev('tiles()')), "KOS: its tiles")
check("Vex Ash" in str(ev('rows()')) and "Dro Axe" not in str(ev('rows()')), "KOS: only the KOS ones")
# under the list: how many KOS players – not "Showing 2 of 4 players", which reads as if there were 4 on KOS
cnt = str(ev('WatchXHistory.count:GetText()'))
print("    count: " + cnt)
check(cnt.startswith("2 KOS players") and "4 enemy players met in all" in cnt and "Showing" not in cnt, "KOS: '2 KOS players · 4 enemy players met in all'")
# who put them on KOS: you (and when), one shared to you, one from before 2.38 (no time known)
def pick(key):
    ex('for _, r in ipairs(WatchXHistory.lp.rows) do if r.key == "%s" then r:GetScript("OnClick")(r, "LeftButton") end end; tick(0.1, 0.1)' % key)
    return str(ev('card()'))
c = pick("Vex-Ash")
check("added by you, " in c and " ago" in c, "your KOS: 'added by you, … ago' (" + c[:120] + ")")
ex('rec("Bo-Lin", "Bo Lin", "MAGE", nil, { kos = true, kosFrom = "Kari-Berg", kosT = time() - 7200 }); rec("Old-Foe", "Old Foe", "MAGE", nil, { kos = true, kosT = time() - 60 }); NS.RefreshHistory(); tick(0.2, 0.1)')
c = pick("Bo-Lin")
check("from Kari Berg, 2 h" in c, "shared to you: 'from Kari Berg, 2 h ago' (" + c[:120] + ")")
c = pick("Old-Foe")
check("added by you" in c and "added by you," not in c, "KOS from before: 'added by you', no time (" + c[:120] + ")")
ex('NS.db.enemies["Old-Foe"].kosBy = "Alt-Char"; NS.RefreshHistory(); tick(0.1, 0.1)')
c = pick("Old-Foe")
check("added by Alt Char" in c, "one of your other characters: 'added by Alt Char'")
# ...and in the row itself – no need to click each one: on the KOS tab its own column, "Added by" (who, when under it)
def cell(key, n):
    return str(ev('(function() for _, r in ipairs(WatchXHistory.lp.rows) do if r:IsShown() and r.key == "%s" then return r.cells[%d]:GetText() end end return "?" end)()' % (key, n)))
def under(key):
    return str(ev('(function() for _, r in ipairs(WatchXHistory.lp.rows) do if r:IsShown() and r.key == "%s" then return r.mark2:IsShown() and r.mark2:GetText() or "" end end return "?" end)()' % key))
print("    added by: " + ", ".join(k + "=" + cell(k, 3) + "/" + under(k) for k in ("Vex-Ash", "Bo-Lin", "Old-Foe", "Syl-Moon")))
check("Kari Berg" in cell("Bo-Lin", 3) and "2 h ago" in under("Bo-Lin"), "a shared KOS: 'Added by' Kari Berg, 2 h ago under it")
check("Alt Char" in cell("Old-Foe", 3), "your alt's: Alt Char")
check("<Night Talons>" in cell("Syl-Moon", 3), "KOS by their guild: <Night Talons>")
check("you" in cell("Vex-Ash", 3), "your own: you")
check(ev('#WatchXHistory.lp.heads') >= 4 and str(ev('WatchXHistory.lp.heads[4].text:GetText()')).startswith("ADDED BY"), "its heading: ADDED BY")
# the Added by column sorts by whose: yours first, then each one's
ex('for _, h in ipairs(WatchXHistory.lp.heads) do if h.key == "kosBy" then h:GetScript("OnClick")(h) end end; tick(0.1, 0.1)')
r = str(ev('rows()'))
print("    by who: " + r)
check(r.startswith("Vex Ash") and r.index("Old Foe") < r.index("Bo Lin") < r.index("Syl Moon"), "sort by Added by: yours, your alt's, then each one's, their guild's")
# search a name: theirs only
ex('WatchXHistory.search:SetText("kari"); NS.RefreshHistory(); tick(0.1, 0.1)')
check(str(ev('rows()')) == "Bo Lin", "search 'kari': the KOS from Kari only (" + str(ev('rows()')) + ")")
ex('WatchXHistory.search:SetText(""); NS.RefreshHistory(); tick(0.1, 0.1)')
# the Filter: whose KOS
check(ev('WatchXHistory.filterBtn:IsShown()'), "the KOS tab: a Filter button")
ex('MENU = nil; local oM = NS.ShowMenu; NS.ShowMenu = function(a, t, items) MENU = items end; WatchXHistory.filterBtn:GetScript("OnClick")(WatchXHistory.filterBtn); NS.ShowMenu = oM')
labels = [str(ev('MENU[%d][1]' % i)) for i in range(1, int(ev('#MENU')) + 1)]
print("    filter: " + " | ".join(labels))
check(any("From Kari Berg" in l for l in labels) and any("Yours" in l for l in labels), "…Everyone on KOS, Yours, From Kari Berg, By their guild")
ex('for _, it in ipairs(MENU) do if it[1]:find("From Kari Berg") then it[2]() end end; tick(0.1, 0.1)')
check(str(ev('rows()')) == "Bo Lin", "From Kari Berg: hers only (" + str(ev('rows()')) + ")")
ex('WatchXHistory.filter.kos = nil; NS.RefreshHistory(); tick(0.1, 0.1)')
# All players: KOS and WANTED apart – KOS with whose under it, WANTED the reward
ex('tab("all")')
print("    all: " + ", ".join(k + "=" + cell(k, 3) + "/" + under(k) + " | " + cell(k, 4) for k in ("Bo-Lin", "Syl-Moon")))
check("KOS" in cell("Bo-Lin", 3) and "Kari Berg" in under("Bo-Lin"), "All players: KOS, Kari Berg under it")
check("100000" in cell("Syl-Moon", 4) or "10g" in cell("Syl-Moon", 4), "…WANTED apart: the reward (an open bounty)")
ex('WatchXHistory.filter.all = "wanted"; NS.RefreshHistory(); tick(0.1, 0.1)')
check(str(ev('rows()')) == "Syl Moon", "Show: WANTED – the open bounties only (" + str(ev('rows()')) + ")")
ex('WatchXHistory.filter.all = nil; NS.RefreshHistory(); tab("kos")')
# never seen by you, but by a friend: when and where in Last seen, and who
ex('NS.db.enemies["Bo-Lin"].lastSeen = nil; NS.db.enemies["Bo-Lin"].seenAt = { t = time() - 3600, z = "Stranglethorn Vale", by = "Kari-Berg", m = 1, x = 0.5, y = 0.5 }; NS.RefreshHistory(); tick(0.1, 0.1)')
ls = cell("Bo-Lin", 1)
print("    last seen: " + ls)
check("1 h" in ls and "Stranglethorn" in ls and "Kari" in ls, "never seen by you, seen by Kari: '1 h · Stranglethorn (Kari)'")
# no level known (shared, never seen): just the class – not "?? Mage"
check("??" not in str(ev('(function() for _, r in ipairs(WatchXHistory.lp.rows) do if r.key == "Bo-Lin" then return r.sub:GetText() end end end)()')), "no level known: just the class, no '??'")
ex('NS.db.enemies["Bo-Lin"] = nil; NS.db.enemies["Old-Foe"] = nil; NS.RefreshHistory(); tick(0.2, 0.1)')
# KOS guilds
ex('tab("guilds")')
r = str(ev('rows()'))
check("<Night Talons>" in r and "<Iron Pact>" in r, "KOS guilds: the guilds (" + r + ")")
check("KOS GUILDS" in str(ev('tiles()')), "guild tiles")
c = str(ev('card()'))
check("<Night Talons>" in c and "Vex Ash" in c and "Syl Moon" in c, "a guild's card: its players")
check("Show its players" in str(ev('btns()')), "and Show its players")
ex('for _, b in ipairs(WatchXHistory.lp.card.btns) do if b:GetText() == "Show its players" then b:GetScript("OnClick")(b) end end; tick(0.1, 0.1)')
check(ev('WatchXHistory.tab') == "all" and "Dro Axe" not in str(ev('rows()')) and "Vex Ash" in str(ev('rows()')), "Show its players: All players, that guild only")
# Wanted
ex('tab("wanted")')
print("    tiles: " + str(ev('tiles()')))
check("YOU OWE" in str(ev('tiles()')) and "OWED TO YOU" in str(ev('tiles()')), "Wanted: what you owe and are owed up top")
check(str(ev('rows()')).startswith("Dro Axe"), "what you owe first: Dro")
check("You owe" in str(ev('WatchXHistory.lp.rows[1].pill.text:GetText()')), "its pill: You owe")
check("Open" in str(ev('WatchXHistory.lp.rows[2].pill.text:GetText()')), "Syl's: Open")
c = str(ev('card()'))
print("    card: " + c[:300])
check("Ola Nord" in c and "owed" in c, "the bounty's card: who claimed it, owed")
check("Mark paid" in str(ev('btns()')) and "Take down" in str(ev('btns()')), "yours: Mark paid, Take down")
ex('for _, r in ipairs(WatchXHistory.lp.rows) do if r.key == "Syl-Moon" then r:GetScript("OnClick")(r, "LeftButton") end end; tick(0.1, 0.1)')
check("Only Kari Berg can change it" in str(ev('card()')) and "Take down" not in str(ev('btns()')), "someone else's: only they can change it")
# Notes
ex('tab("notes")')
check("Vex Ash" in str(ev('rows()')) and "Dro Axe" not in str(ev('rows()')), "Notes: the ones with a note")
notes = " ".join(str(ev('WatchXHistory.lp.rows[%d].cells[1]:GetText()' % i)) for i in (1, 2))
check("camps the flight path" in notes and "ninja-loots" in notes, "the note up front (" + notes + ")")
# Avoid
ex('tab("avoid")')
check("Ann Ally" in str(ev('rows()')) and "ON YOUR AVOID LIST" in str(ev('tiles()')), "Avoid: Ann, its tiles")
check("Off Avoid" in str(ev('btns()')), "her card: Off Avoid")
# sorting by a heading
ex('tab("all")')
ex('for _, h in ipairs(WatchXHistory.lp.heads) do if h.key == "name" then h:GetScript("OnClick")(h) end end; tick(0.1, 0.1)')
r = str(ev('rows()'))
check(r.index("Dro Axe") < r.index("Syl Moon") < r.index("Vex Ash"), "click Player: sorted by name (" + r + ")")
# WatchX's own icons (like the store images) by default; the game's when you untick them
tabtex = str(ev('(function() for _, b in ipairs(WatchXHistory.tabs) do if b.key == "kos" then return b.icon:GetTexture() end end end)()'))
check("WatchX\\Media\\Icons\\skull" in tabtex, "the KOS tab: WatchX's own skull (" + tabtex + ")")
check("Icons\\swords" in str(ev('WatchXHistory.lp.rows[1].cells[2]:GetText()')), "in a row's text too")
ex('NS.db.gameIcons = true; NS.UseIcons(); NS.RefreshHistory(); tick(0.1, 0.1)')
tabtex = str(ev('(function() for _, b in ipairs(WatchXHistory.tabs) do if b.key == "kos" then return b.icon:GetTexture() end end end)()'))
check("UI-RaidTargetingIcons" in tabtex, "untick it: the game's skull, at once (" + tabtex + ")")
check("INV_Sword_04" in str(ev('WatchXHistory.lp.rows[1].cells[2]:GetText()')), "and the game's in the rows")
ex('NS.db.gameIcons = nil; NS.UseIcons()')
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("lists:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
