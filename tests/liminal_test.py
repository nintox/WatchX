# Liminal Passage (Liminal.lua): pick a town with an inn (or a city), Search – the game's /who in its zone, on a click,
# a few seconds apart, its own Who window left shut – Ask one (a whisper, {town} filled in), nobody twice; one you
# asked invites you: accepted; in their group: a secure button uses the scroll on them; Thanks & leave.
import sys
from harness import load, errors, ui_source

STUBS = r'''
WHOS, WHOQ, WHISPERS, ACCEPTED, LEFT = {}, {}, {}, 0, 0
C_FriendList = C_FriendList or {}
C_FriendList.SendWho = function(q) WHOQ[#WHOQ + 1] = q end
C_FriendList.SetWhoToUi = function(v) WHOTOUI = v end
C_FriendList.GetNumWhoResults = function() return #WHOS, #WHOS end
C_FriendList.GetWhoInfo = function(i) return WHOS[i] end
C_ChatInfo.SendChatMessage = function(t, chan, _, to) WHISPERS[#WHISPERS + 1] = chan .. ">" .. tostring(to) .. ":" .. t end
function AcceptGroup() ACCEPTED = ACCEPTED + 1 end
C_PartyInfo = C_PartyInfo or {}
C_PartyInfo.LeaveParty = function() LEFT = LEFT + 1 end
RESTING = true
function IsResting() return RESTING end
PARTY = {}
'''
lua, ex, ev = load(STUBS)
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
FriendsFrame = CreateFrame("Frame", "FriendsFrame"); FriendsFrame:RegisterEvent("WHO_LIST_UPDATE")
LFGWhoListFrame = CreateFrame("Frame", "LFGWhoListFrame"); LFGWhoListFrame:RegisterEvent("WHO_LIST_UPDATE")
local oE, oN = UnitExists, UnitName
UnitExists = function(u) if PARTY[u] then return true end return oE(u) end
UnitName = function(u) if PARTY[u] then return PARTY[u] end return oN(u) end
SCROLL = { id = 990001, name = "Scroll of Liminal Passage", count = 3, icon = 777 }
NS.PortScroll = function() return SCROLL end
L = NS.Liminal
function click(f) f:GetScript("OnClick")(f, "LeftButton") end
function who(list) WHOS = list; fire("WHO_LIST_UPDATE") end
function rows()
    local out = {}
    for _, e in ipairs(L.found) do out[#out + 1] = e.name end
    return table.concat(out, ",")
end
function last() return WHISPERS[#WHISPERS] or "" end
''')
check(ev('NS.Liminal ~= nil') and errors(ev) == [], "loaded (Liminal.lua in the toc), no errors: " + str(errors(ev)))
check(ev('WatchXLiminal == nil'), "nothing made until you open it")
check(not any("liminal" in str(k).lower() for k in ev('(function() local t = {} for f in pairs(ONUPDATE) do t[#t+1] = tostring(f.__name) end return t end)()').values()),
      "no OnUpdate of its own")

# the towns: your side's and the neutral ones (cities first) – never the other side's
ex('UnitFactionGroup = function() return "Alliance", "Alliance" end')
towns = ev('(function() local t = {} for _, x in ipairs(L.Towns()) do t[#t+1] = x[1] end return table.concat(t, ",") end)()')
check(towns.startswith("Stormwind,Ironforge,Darnassus,") and "Booty Bay" in towns and "Goldshire" in towns
      and "Orgrimmar" not in towns and "Brill" not in towns, "Alliance: cities first, neutral and Alliance towns, no Horde ones")
ex('UnitFactionGroup = function() return "Horde", "Horde" end')
towns = ev('(function() local t = {} for _, x in ipairs(L.Towns()) do t[#t+1] = x[1] end return table.concat(t, ",") end)()')
check(towns.startswith("Orgrimmar,Thunder Bluff,Undercity,") and "Gadgetzan" in towns and "Goldshire" not in towns,
      "Horde: theirs and the neutral ones")
ex('UnitFactionGroup = function() return "Alliance", "Alliance" end')

# /wx liminal: the window
ex('SlashCmdList.WATCHX("liminal")')
check(ev('WatchXLiminal ~= nil and WatchXLiminal:IsShown()'), "/wx liminal opens it")
check(ev('(function() for _, n in ipairs(UISpecialFrames) do if n == "WatchXLiminal" then return true end end end)()'), "Esc closes it")
check(ev('(function() for _, f in ipairs(NS.snapFrames or {}) do if f == WatchXLiminal then return true end end end)()')
      and "ns.Snap(self)" in open("../Liminal.lua", encoding="utf-8").read(), "it snaps (dragged: to the others; the others to it)")
check(ev('L.Search()') is False and "Pick a town" in str(ev('WatchXLiminal.foot:GetText()')), "Search with no town: pick one first")
# the town menu: two columns, a click picks
ex('click(WatchXLiminal.dest)')
check(ev('WatchXLiminalTowns ~= nil and WatchXLiminalTowns:IsShown()'), "the town button opens the towns")
ex('''for _, r in ipairs(L.menu.rows) do if r:IsShown() and r.town == "Booty Bay" then click(r) end end''')
check(ev('NS.db.liminalDest') == "Booty Bay" and not ev('WatchXLiminalTowns:IsShown()'), "a town clicked: where to, the menu shut")
check("Booty Bay" in str(ev('WatchXLiminal.dest:GetText()')), "the button says it")

# Search: /who in its zone, the Who window not told
ex('T = T + 10')
check(ev('L.Search()') is True, "Search on a click")
check(ev('WHOQ[#WHOQ]') == 'z-"Stranglethorn Vale"', "the game asked who's in its zone: " + str(ev('WHOQ[#WHOQ]')))
check(not ev('FriendsFrame:IsEventRegistered("WHO_LIST_UPDATE")') and ev('WHOTOUI') is True, "its answer to us only: the Who window not opened by it")
check(not ev('LFGWhoListFrame:IsEventRegistered("WHO_LIST_UPDATE")'), "…nor the group finder's Who list")
check(ev('L.Search()') is False and ev('#WHOQ') == 1, "again at once: no second /who")
ex(r'''NS.db.avoid = NS.db.avoid or {}''')
ex(r'''who({
    { fullName = "Zed", level = 60, filename = "WARRIOR", area = "Stranglethorn Vale", fullGuildName = "" },
    { fullName = "Anna", level = 41, filename = "PRIEST", area = "Stranglethorn Vale", fullGuildName = "Inn Crowd" },
    { fullName = "Rikerud", level = 60, filename = "MAGE", area = "Stranglethorn Vale" },
    { fullName = "Far", level = 30, filename = "ROGUE", area = "Elwynn Forest" },
    { fullName = "Bo", level = 22, filename = "DRUID", area = "Stranglethorn Vale" } })''')
check(ev('rows()') == "Anna,Bo,Zed", "the answer: in that zone, not you, in order: " + str(ev('rows()')))
check(ev('WatchXLiminal.state:GetText()').find("3 found") >= 0 and "resting" in ev('WatchXLiminal.state:GetText()')
      and "3 scrolls" in ev('WatchXLiminal.state:GetText()'), "the top line: resting, the scrolls, how many found")
check("·" not in ev('WatchXLiminal.state:GetText()') and "–" not in ev('WatchXLiminal.state:GetText()'), "…in plain sentences, no dots or dashes between")
ex('tick(1.5, 0.25)')
check(ev('FriendsFrame:IsEventRegistered("WHO_LIST_UPDATE")') and ev('LFGWhoListFrame:IsEventRegistered("WHO_LIST_UPDATE")'),
      "the Who windows hear their event again after")
check(ev('WHOTOUI') is False, "…and the game's Who setting put back (never set by anyone: its own, off)")
ex('WHOS = {}; fire("WHO_LIST_UPDATE")')
check(ev('rows()') == "Anna,Bo,Zed", "a /who of someone else (not ours): the list stays")
# no answer, Search again in the second after: the Who windows still get their event back after
ex('T = T + 10; L.Search(); tick(8.2, 0.1)')
check(ev('L.Search()') is True, "no answer from the game, Search again at once: searched")
ex('tick(1.2, 0.1)')   # (its answer takes a moment)
ex(r'''who({ { fullName = "Anna", level = 41, filename = "PRIEST", area = "Stranglethorn Vale", fullGuildName = "Inn Crowd" },
    { fullName = "Bo", level = 22, filename = "DRUID", area = "Stranglethorn Vale" },
    { fullName = "Zed", level = 60, filename = "WARRIOR", area = "Stranglethorn Vale" } }); tick(1.5, 0.25)''')
check(ev('FriendsFrame:IsEventRegistered("WHO_LIST_UPDATE")') and ev('LFGWhoListFrame:IsEventRegistered("WHO_LIST_UPDATE")'),
      "…the Who windows hear their event again after (not lost till a /reload)")
# another town picked while the answer is on its way: Stranglethorn's players not listed (and asked) for Gadgetzan
ex('T = T + 10; L.Search(); L.SetDest("Gadgetzan"); tick(0.5, 0.1)')
ex(r'''who({ { fullName = "Anna", level = 41, filename = "PRIEST", area = "Booty Bay", fullGuildName = "Inn Crowd" } }); tick(1.5, 0.25)''')
check(ev('#L.found') == 0, "another town picked before the answer came: one in Booty Bay not listed for Gadgetzan (%s)" % ev('#L.found'))
check(ev('FriendsFrame:IsEventRegistered("WHO_LIST_UPDATE")'), "…and the Who window hears its event again")
ex(r'''L.SetDest("Booty Bay"); T = T + 10; L.Search(); who({
    { fullName = "Zed", level = 60, filename = "WARRIOR", area = "Stranglethorn Vale", fullGuildName = "" },
    { fullName = "Anna", level = 41, filename = "PRIEST", area = "Stranglethorn Vale", fullGuildName = "Inn Crowd" },
    { fullName = "Bo", level = 22, filename = "DRUID", area = "Stranglethorn Vale" } }); tick(1.5, 0.25)''')
check(ev('rows()') == "Anna,Bo,Zed", "…Booty Bay again: its list as before (%s)" % ev('rows()'))

# Ask: a whisper, {town} filled in; nobody twice
check(ev('L.Ask(L.found[1])') is True, "Ask")
check(ev('last()').startswith("WHISPER>Anna:") and "Booty Bay" in ev('last()') and "{town}" not in ev('last()'),
      "a whisper to them, the town in it: " + ev('last()'))
check(ev('L.Ask(L.found[1])') is False and ev('#WHISPERS') == 1, "not twice")
check(ev('L.AskNext()') is True and ev('last()').startswith("WHISPER>Bo:"), "Ask the next: the next one not asked")
ex('NS.db.liminalText = "Yo, in {town}? inv pls"')
check(ev('L.AskNext()') is True and ev('last()') == "WHISPER>Zed:Yo, in Booty Bay? inv pls", "your own words: " + ev('last()'))
check(ev('L.AskNext()') is False and ev('#WHISPERS') == 3, "everyone asked: no more")
ex('T = T + 1801')
check(ev('L.Asked("Anna")') is None, "half an hour later: one can be asked again")
ex('T = T - 1801; NS.db.liminalText = nil')

# a reply on their line
ex('fire("CHAT_MSG_WHISPER", "yes, at the inn – inviting", "Anna-Forever")')
check(ev('L.asked.anna.reply') == "yes, at the inn – inviting", "a reply from one you asked: kept for their line")
ex('fire("CHAT_MSG_WHISPER", "hi", "Stranger")')
check(ev('L.asked.stranger') is None, "someone else's whisper: nothing")

# an invite from one you asked: accepted; anyone else: not
ex('fire("PARTY_INVITE_REQUEST", "Stranger")')
check(ev('ACCEPTED') == 0, "an invite from someone you didn't ask: yours to answer")
ex('NS.db.liminalAccept = false; fire("PARTY_INVITE_REQUEST", "Anna")')
check(ev('ACCEPTED') == 0, "the tick off: not accepted")
ex('NS.db.liminalAccept = nil; fire("PARTY_INVITE_REQUEST", "Anna")')
check(ev('ACCEPTED') == 1, "from one you asked: accepted")

# in their group: Passage to them – the secure button with the scroll on them
ex('PARTY = { party1 = "Anna" }; fire("GROUP_ROSTER_UPDATE")')
check(ev('WatchXLiminalPass ~= nil and WatchXLiminalPass:IsShown()'), "in their group: the Passage button")
check(ev('WatchXLiminalPass.__tmpl') == "SecureActionButtonTemplate" and ev('WatchXLiminalPass:GetAttribute("type")') == "macro"
      and ev('WatchXLiminalPass:GetAttribute("macrotext")') == "/target party1\n/use item:990001" and ev('WatchXLiminalPass:GetAttribute("unit")') == "party1",
      "the game's own item use: the scroll on party1")
check("Anna" in str(ev('WatchXLiminalPass:GetText()')), "it says to whom")
check(ev('WatchXLiminalPass:GetParent() == UIParent'), "not in the window (a secure frame would lock it in a fight)")
check(ev('WatchXLiminal.thanks:IsShown()'), "Thanks & leave is there")
# Forever's names: "Ivoka" in your group, "Ivoka Soul" when asked – the same one
ex('L.asked["ivoka soul"] = { at = time(), name = "Ivoka Soul" }; PARTY = { party1 = "Ivoka" }; fire("GROUP_ROSTER_UPDATE")')
check(ev('L.target and L.target.name') == "Ivoka Soul" and ev('WatchXLiminalPass:IsShown()') and "Ivoka" in str(ev('WatchXLiminalPass:GetText()')),
      "asked as Ivoka Soul, in your group as Ivoka: found – the Passage button")
ex('L.asked["ivoka soul"] = nil; PARTY = { party1 = "Anna" }; fire("GROUP_ROSTER_UPDATE")')
ex('SCROLL = nil; L.PlacePass()')
check(not ev('WatchXLiminalPass:IsShown()'), "no scroll in your bags: no button")
ex('SCROLL = { id = 990001, name = "Scroll of Liminal Passage", count = 3 }')
# in a fight: nothing moved till after
ex('COMBAT = true; WatchXLiminalPass:Hide(); L.PlacePass()')
check(not ev('WatchXLiminalPass:IsShown()'), "in a fight: the secure button left alone")
ex('COMBAT = false; fire("PLAYER_REGEN_ENABLED")')
check(ev('WatchXLiminalPass:IsShown()'), "after the fight: placed")
ex('WatchXLiminal:Hide()')
check(not ev('WatchXLiminalPass:IsShown()'), "the window shut: the button with it")
ex(r'''BAGLOOKS = 0
local ps = NS.PortScroll
NS.PortScroll = function() BAGLOOKS = BAGLOOKS + 1 return SCROLL end
for i = 1, 20 do fire("GROUP_ROSTER_UPDATE") end
NS.PortScroll = ps''')
check(ev('BAGLOOKS') == 0, "the window shut: 20 group changes (a battleground), your bags not looked through (%s)" % ev('BAGLOOKS'))
ex('L.Open()')
check(ev('WatchXLiminalPass:IsShown()'), "open again: still in their group, the button back")

# Thanks & leave
ex('click(WatchXLiminal.thanks)')
check(ev('last()') == "WHISPER>Anna:thanks a lot!" and ev('LEFT') == 1, "Thanks & leave: a thank-you and out of the group")
check(not ev('WatchXLiminalPass:IsShown()') and not ev('WatchXLiminal.thanks:IsShown()'), "the button gone")

# Passage used on one you asked: there, thanked and out of the group by itself – only once you've really moved
ex('PARTY = { party1 = "Anna" }; fire("GROUP_ROSTER_UPDATE"); IsInGroup = function() return true end')
ex('LEFT = 0; WHISPERS = {}; WatchXLiminalPass:GetScript("PostClick")(WatchXLiminalPass, "LeftButton")')
check(ev('L.going and L.going.name') == "Anna", "Passage clicked: going to Anna")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-1", 12345); tick(5)')
check(ev('LEFT') == 0, "the cast went off, but you're where you were: no thanks yet")
ex('ZONE = "Winterspring"; local o = GetRealZoneText; GetRealZoneText = function() return ZONE or o() end; tick(3)')
check(ev('last()') == "WHISPER>Anna:thanks a lot!" and ev('LEFT') == 1 and not ev('L.going'), "there (another zone): thanked and out of the group by itself")
ex('ZONE = nil')
# the cast, no passage, and they leave the group: nothing said
ex('PARTY = { party1 = "Anna" }; fire("GROUP_ROSTER_UPDATE"); LEFT = 0; WHISPERS = {}; WatchXLiminalPass:GetScript("PostClick")(WatchXLiminalPass, "LeftButton")')
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-9", 12345); PARTY = {}; tick(25)')
check(ev('LEFT') == 0 and ev('#WHISPERS') == 0 and not ev('L.going'), "no passage, they left: no thanks, nothing")
ex('PARTY = { party1 = "Anna" }; fire("GROUP_ROSTER_UPDATE")')
# a loading screen: there
ex('LEFT = 0; WatchXLiminalPass:GetScript("PostClick")(WatchXLiminalPass, "LeftButton"); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "c", 1); fire("PLAYER_ENTERING_WORLD"); tick(3)')
check(ev('LEFT') == 1, "a loading screen after the cast: there, thanked")
# the cast stopped: still in the group
ex('PARTY = { party1 = "Anna" }; fire("GROUP_ROSTER_UPDATE"); LEFT = 0; WatchXLiminalPass:GetScript("PostClick")(WatchXLiminalPass, "LeftButton")')
ex('fire("UNIT_SPELLCAST_INTERRUPTED", "player", "cast-2", 12345); tick(5)')
check(ev('LEFT') == 0 and not ev('L.going'), "the cast stopped: still in the group")
# the tick off: left to you
ex('NS.db.liminalThanks = false; WatchXLiminalPass:GetScript("PostClick")(WatchXLiminalPass, "LeftButton"); fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast-3", 1); fire("PLAYER_ENTERING_WORLD"); tick(5)')
check(ev('LEFT') == 0, "the tick off: left to you")
ex('NS.db.liminalThanks = nil; L.Open()')
check(ev('WatchXLiminal.auto:GetChecked()'), "the window's tick: on at first")
# a long name: the button's words fit it
ex('WatchXLiminalPass:GetFontString().GetStringWidth = function(fs) return #(WatchXLiminalPass:GetText() or "") * 7 end; L.FitPass("Dieter Grimsdijk")')
check(ev('WatchXLiminalPass:GetText()') == "To Dieter Grimsdijk", "a long name: shorter words – " + str(ev('WatchXLiminalPass:GetText()')))
ex('L.FitPass("Anna")')
check(ev('WatchXLiminalPass:GetText()') == "Passage to Anna", "a short one: Passage to Anna")
# a new button (no words yet, so nothing to measure at first): fitted the first time too
ex('''NB = { w = 156, GetWidth = function() return 156 end, SetNormalFontObject = function() end, SetHighlightFontObject = function() end,
    GetFontString = function(b) return b.fs end, GetText = function(b) return b.t end }
NB.SetText = function(b, t) b.t = t; b.fs = b.fs or { SetWidth = function(_, w) b.fw = w end, SetWordWrap = function() end,
    GetStringWidth = function() return #b.t * 8 end } end
L.Fit(NB, { "Passage to Baryon Lodousty", "To Baryon Lodousty" }, true)''')
check(ev('NB.t') == "To Baryon Lodousty" and ev('NB.fw') == 144, "a new button: fitted the first time, never past its edges (%s)" % ev('NB.t'))
# a long town and zone: the town alone in the button (not over Where to, nor Search)
ex('local fs = WatchXLiminal.dest:GetFontString(); fs.GetStringWidth = function() return #(WatchXLiminal.dest:GetText() or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") * 7 end')
ex('NS.db.liminalDest = "Light\'s Hope Chapel"; L.Paint()')
check(ev('WatchXLiminal.dest:GetText()').startswith("Light's Hope Chapel") and "Eastern" not in ev('WatchXLiminal.dest:GetText()'),
      "a long pair: the town alone – " + str(ev('WatchXLiminal.dest:GetText()')))
ex('click(WatchXLiminal.thanks)')

# not resting, no scroll: said at the top
ex('RESTING = false; SCROLL = nil; L.Paint()')
st = ev('WatchXLiminal.state:GetText()')
check("not resting" in st and "no scroll" in st, "not resting, no scroll: said – " + st)

# off: it doesn't open; the ports list has no button for it
ex('WatchXLiminal:Hide(); NS.db.liminalOn = false; CHATLINES = {}; SlashCmdList.WATCHX("liminal")')
check(not ev('WatchXLiminal:IsShown()'), "switched off: /wx liminal doesn't open it")
ex('NS.db.liminalOn = nil')
# in a fight: not opened
ex('COMBAT = true; L.Open()')
check(not ev('WatchXLiminal:IsShown()'), "in a fight: not opened")
ex('COMBAT = false')
# /wx liminal <town>: straight there
ex('SlashCmdList.WATCHX("liminal gadget")')
check(ev('NS.db.liminalDest') == "Gadgetzan" and ev('WatchXLiminal:IsShown()'), "/wx liminal gadget: Gadgetzan picked")

# a town: the ones in it (its own area, its inn's) first, gold; the zone's other places kept (the game names them)
ex('WatchXLiminal:Hide(); NS.db.liminalDest = "Kharanos"; T = T + 20; L.Search()')
check(ev('WHOQ[#WHOQ]') == 'z-"Dun Morogh"', "Kharanos: who's in Dun Morogh")
ex(r'''who({
    { fullName = "Odd", level = 20, filename = "WARRIOR", area = "Amberstill Ranch" },
    { fullName = "Bree", level = 30, filename = "MAGE", area = "Thunderbrew Distillery" },
    { fullName = "Cal", level = 40, filename = "PRIEST", area = "Kharanos" },
    { fullName = "Ash", level = 10, filename = "HUNTER", area = "Dun Morogh" },
    { fullName = "Gone", level = 12, filename = "ROGUE", area = "Elwynn Forest" } })''')
check(ev('rows()') == "Bree,Cal,Ash,Odd", "in Kharanos (its inn too) first, the zone's subzones kept, another zone not: " + str(ev('rows()')))
ex('L.Open(); L.Paint()')
check("2 in Kharanos" in ev('WatchXLiminal.state:GetText()') and "4 found" in ev('WatchXLiminal.state:GetText()'),
      "the top line: how many in the town: " + ev('WatchXLiminal.state:GetText()'))
check("Thunderbrew Distillery" in str(ev('L.found[1].area')) and ev('L.found[1].inTown'), "their place kept, in town marked")
# a whisper you write yourself, in the chat, to one in the list: asked – their line says so, no Ask button
ex('fire("CHAT_MSG_WHISPER_INFORM", "hi, inv me to Kharanos?", "Cal-Forever"); L.Paint()')
check(ev('L.Asked("Cal") ~= nil'), "your own whisper to Cal: he's asked")
# the chat on the right: your whisper and their answer as bubbles; a home by the ones in the town; write back from it
ex('L.Paint()')
check(ev('L.chatWith') == "Cal" and ev('WatchXLiminal.chat.bubbles[1]:IsShown()') and ev('WatchXLiminal.chat.bubbles[1].me') is True
      and ev('WatchXLiminal.chat.bubbles[1].fs:GetText()') == "hi, inv me to Kharanos?", "your whisper to Cal: a bubble of yours in the chat")
ex('fire("CHAT_MSG_WHISPER", "sure, sec", "Cal-Forever"); L.Paint()')
check(ev('WatchXLiminal.chat.bubbles[1].fs:GetText()') == "sure, sec" and not ev('WatchXLiminal.chat.bubbles[1].me')
      and ev('WatchXLiminal.chat.bubbles[2].fs:GetText()') == "hi, inv me to Kharanos?", "…his answer: his bubble under it (newest at the bottom)")
ex('WatchXLiminal.chat.box:SetText("ty! inviting?"); WatchXLiminal.chat.box:GetScript("OnEnterPressed")(WatchXLiminal.chat.box)')
check("WHISPER>Cal:ty! inviting?" in str(ev('last()')) and ev('WatchXLiminal.chat.bubbles[1].fs:GetText()') == "ty! inviting?",
      "write in the chat's box, Enter: a whisper to him, your bubble (%s)" % ev('last()'))
check(ev('L.RowHome(1)') is True and ev('L.RowHome(3)') is False, "a house by the ones in the town (Bree), not by one outside it (Ash)")
ex('fire("CHAT_MSG_WHISPER_INFORM", "hey", "Somebody-Else")')
check(ev('L.Asked("Somebody") == nil'), "a whisper to one not in the list: nothing")
ex('L.AskNext()')
check(ev('L.AskNext()') is True and "WHISPER>Ash" in ev('last()'), "Ask the next: Bree, then Ash – Cal skipped: " + ev('last()'))
check(ev('L.InTown(L.Dest(), "Thunderbrew Distillery")') and not ev('L.InTown(L.Dest(), "Amberstill Ranch")'), "its inn is in town, a ranch isn't")
check(ev('L.InTown({ "Stormwind", "Stormwind City", "Alliance", city = true }, "Trade District")'), "a city: anywhere in it")
# Forever's towns in the menu (not Moonglade: no innkeeper)
names = ev('(function() local o = {} for _, t in ipairs(L.Towns()) do o[#o + 1] = t[1] end return table.concat(o, ",") end)()')
check(all(n in names for n in ["Summit of Eternity", "Elderwild", "Farholde Keep", "Talrendis Point", "Valanaar"]),
      "Forever's new towns: " + names)
check("Nighthaven" not in names, "not Moonglade: no inn there")
ex('click(WatchXLiminal.dest)')
check(ev('WatchXLiminalTowns:GetWidth()') > 500, "many towns: three columns")
heads = ev('(function() local o = {} for _, h in ipairs(L.menu.heads) do if h:IsShown() then o[#o + 1] = h:GetText() end end return table.concat(o, ",") end)()')
check(all(h in str(heads) for h in ["CITIES", "EASTERN KINGDOMS", "KALIMDOR", "NEW LANDS"]), "by land: cities, Eastern Kingdoms, Kalimdor, new lands (%s)" % heads)
SHOWN = '(function() local o = {} for _, r in ipairs(L.menu.rows) do if r:IsShown() then o[#o + 1] = r.town end end return table.concat(o, ",") end)()'
ek = str(ev('(function() local c = L.TownColumns("")[2]; local o = {} for _, t in ipairs(c) do if t[2] then o[#o + 1] = t[1] end end return table.concat(o, ",") end)()')).split(",")
check(ek == sorted(ek) and "Booty Bay" in ek and "Goldshire" in ek, "each land A to Z: " + ",".join(ek[:5]) + " …")
ex('L.menu.box:SetText("boot"); L.menu.box:GetScript("OnTextChanged")(L.menu.box)')
check(ev(SHOWN) == "Booty Bay", "search \"boot\": Booty Bay only (%s)" % ev(SHOWN))
ex('L.menu.box:SetText("gad"); L.menu.box:GetScript("OnTextChanged")(L.menu.box)')
check(ev(SHOWN) == "Gadgetzan" and ev('(select(4, L.menu.rows[1]:GetPoint(1)))') == 8 and ev('WatchXLiminalTowns:GetWidth()') < 500,
      "search \"gad\": Gadgetzan at the left, the list narrow – not off in Kalimdor's column (x %s, %s wide)"
      % (ev('(select(4, L.menu.rows[1]:GetPoint(1)))'), ev('WatchXLiminalTowns:GetWidth()')))
ex('L.menu.box:SetText("riverglades"); L.menu.box:GetScript("OnTextChanged")(L.menu.box)')
check(set(str(ev(SHOWN)).split(",")) == {"Powderfuse Port", "Farholde Keep"}, "a zone: its towns (%s)" % ev(SHOWN))
ex('L.menu.box:GetScript("OnEnterPressed")(L.menu.box)')
check(ev('NS.db.liminalDest') == "Farholde Keep" and not ev('WatchXLiminalTowns:IsShown()'), "Enter: the first – picked, the menu shut")
ex('click(WatchXLiminal.dest)')
check(ev('L.menu.box:GetText()') == "" and len(str(ev(SHOWN)).split(",")) > 20, "opened again: the search empty, all the towns")
ex('WatchXLiminalTowns:Hide()')

# right-click one in your group: "Liminal Passage to …" – a secure button of WatchX's over the menu's entry
ex(r'''
SCROLL = { id = 990001, name = "Scroll of Liminal Passage", count = 3, icon = 777 }
PARTY.party1 = "Kim"
UnitIsUnit = function(a, b) if a == b then return true end
    if (a == "target" and b == "party1") or (a == "party1" and b == "target") then return TARGETKIM == true end
    return false end
function Root() local r = { items = {} }
    function r:CreateButton(text, fn) local b = { text = text, fn = fn } function b:AddInitializer(f) self.init = f end
        self.items[#self.items + 1] = b return b end
    return r end
R1 = Root(); B1 = L.MenuEntry(R1, "party1")
F1 = CreateFrame("Frame", nil, UIParent); F1:Show()
if B1 then B1.init(F1) end
''')
check(ev('B1 ~= nil') and "Liminal Passage to Kim" in str(ev('B1.text')), "a party member's menu: Liminal Passage to Kim")
ex('tick(0.1)')
check(ev('WatchXLiminalMenuPass ~= nil and WatchXLiminalMenuPass:IsShown()'), "a secure button over the entry")
check(ev('WatchXLiminalMenuPass:GetAttribute("type")') == "macro" and ev('WatchXLiminalMenuPass:GetAttribute("macrotext")') == "/target party1\n/use item:990001"
      and ev('WatchXLiminalMenuPass:GetAttribute("unit")') == "party1", "…the game's own item use: the scroll, on Kim")
ex('F1:Hide(); tick(0.5)')
check(not ev('WatchXLiminalMenuPass:IsShown()'), "the menu gone: the button too")
ex('TARGETKIM = true; PARTY.target = "Kim"; R2 = Root(); B2 = L.MenuEntry(R2, "target"); F2 = CreateFrame("Frame", nil, UIParent); F2:Show(); B2.init(F2); tick(0.1)')
check(ev('WatchXLiminalMenuPass:GetAttribute("unit")') == "party1", "your target is Kim: on Kim's party token (stays hers)")
ex('fire("PLAYER_REGEN_DISABLED")')
check(not ev('WatchXLiminalMenuPass:IsShown()'), "a fight starts: away, while it still can be")
check(ev('L.MenuEntry(Root(), "nameplate9")') is None, "not in your group: no entry")
ex('COMBAT = true')
check(ev('L.MenuEntry(Root(), "party1")') is None, "in a fight: no entry")
ex('COMBAT = false; SCROLL = nil')
check(ev('L.MenuEntry(Root(), "party1")') is None, "no scroll: no entry")
ex('SCROLL = { id = 990001, name = "Scroll of Liminal Passage", count = 3, icon = 777 }; PARTY.party1 = nil; PARTY.target = nil; TARGETKIM = nil')
check("ns.Liminal.MenuEntry(root, unit)" in ui_source(), "in the game's right-click menu on a player")

# the settings: the main page, the setup guide's Teleports page, What's new, /wx help
ui = ui_source()
check('module("Liminal Passage"' in ui, "a line of its own on the main page")
check('Tick("Liminal Passage helper"' in ui and "/wx liminal|r" in ui, "the setup guide: a tick and a how-line")
check('"Liminal Passage: someone to go to"' in ui, "What's new")
check("liminal [town" in open("../WatchX.lua", encoding="utf-8").read(), "/wx help names it")
check("Liminal.lua" in open("../WatchX.toc", encoding="utf-8").read(), "in the toc")

# the two ticks at the bottom: each on its own line (the first one's words ran into the second), the whisper under them
ay, by_, my = ev('(select(5, WatchXLiminal.accept:GetPoint(1)))'), ev('(select(5, WatchXLiminal.auto:GetPoint(1)))'), 0
ax, bx = ev('(select(4, WatchXLiminal.accept:GetPoint(1)))'), ev('(select(4, WatchXLiminal.auto:GetPoint(1)))')
check(ax == bx and by_ <= ay - 22, "the second tick under the first, not beside it (%s,%s / %s,%s)" % (ax, ay, bx, by_))
check(not any(c in ev('WatchXLiminal.empty:GetText()') for c in "–·"), "the line in the empty list: plain sentences – " + str(ev('WatchXLiminal.empty:GetText()')))
# half an hour on: the ones asked let go – your group not looked through for them on each change after
ex('FT = 0; local o = L.FindTarget; L.FindTarget = function(...) FT = FT + 1 return o(...) end; T = T + 1801; for i = 1, 5 do fire("GROUP_ROSTER_UPDATE") end; L.FindTarget = o')
check(ev('FT') <= 1 and ev('next(L.asked)') is None, "asked half an hour ago: let go, your group looked through once more at most, for the Passage button (%s)" % ev('FT'))
check(errors(ev) == [], "no errors: " + str(errors(ev)))
if fails:
    print("\n%d FAILED" % len(fails)); sys.exit(1)
print("\nall passed")
