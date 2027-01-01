# A mage's "Scroll: …" in the bags: hovering it puts a secure button over it whose right-click casts Comprehend
# Scroll on that very slot; not for other items, not without the spell, not while writing a letter, not in a fight.
import sys
from harness import load, errors, ui_source

lua, ex, ev = load()
fails = []
def check(cond, what):
    print(("ok   " if cond else "FAIL ") + what)
    if not cond: fails.append(what)

ex(r'''
ITEMS = { [0] = { [3] = "|cffffffff|Hitem:900001::|h[Scroll: Arcane Ward]|h|r", [4] = "|cffffffff|Hitem:2589::|h[Linen Cloth]|h|r" } }
C_Container.GetContainerItemInfo = function(bag, slot) local l = ITEMS[bag] and ITEMS[bag][slot] if l then return { hyperlink = l, itemID = 1 } end end
KNOWS = true
IsPlayerSpell = function(id) return KNOWS and id == 1310030 end
C_Spell.GetSpellName = function(id) if id == 1310030 then return "Comprehend Scroll" end return "Spell" .. id end
OWNER = CreateFrame("Button", "BagSlot", UIParent); OWNER:SetSize(37, 37)
OWNER.GetLeft = function() return 500 end; OWNER.GetBottom = function() return 300 end
LINES = {}
GameTooltip.GetOwner = function() return OWNER end
GameTooltip.AddLine = function(self, t) table.insert(LINES, t) end
function hover(bag, slot) LINES = {}; NS.ComprehendHover(GameTooltip, bag, slot) end
''')
ex('hover(0, 4)')
check(ev('WatchXComprehend == nil or not WatchXComprehend:IsShown()'), "linen cloth: nothing")
ex('hover(0, 3)')
check(ev('WatchXComprehend ~= nil and WatchXComprehend:IsShown()'), "a scroll: the button over it")
check(ev('WatchXComprehend:GetAttribute("macrotext2")') == "/cast Comprehend Scroll\n/use 0 3", "right-click: the spell onto bag 0 slot 3")
check(ev('WatchXComprehend:GetAttribute("type2")') == "macro" and ev('WatchXComprehend:GetAttribute("type1")') is None, "left-click isn't ours (the bag's own)")
check(ev('LINES[1]') == "Right-click: Comprehend Scroll", "the tooltip says so")
ex('NS.ComprehendHover(GameTooltip, 0, 3)')
check(ev('#LINES') == 1, "the same tooltip twice: the line once")
ex('WatchXComprehend:GetScript("OnLeave")(WatchXComprehend)')
check(not ev('WatchXComprehend:IsShown()'), "mouse away: gone")
ex('KNOWS = false; C_Spell.GetSpellInfo = function() return nil end; fire("SPELLS_CHANGED"); tick(1); hover(0, 3)')   # (the spell kept till the game says your spells changed)
check(not ev('WatchXComprehend:IsShown()'), "without the spell (not a mage): nothing")
ex('KNOWS = true; fire("SPELLS_CHANGED"); SendMailFrame = CreateFrame("Frame"); SendMailFrame:Show(); tick(1); hover(0, 3)')
check(not ev('WatchXComprehend:IsShown()'), "writing a letter: right-click is the mail's")
# the mailbox shut after a letter: its Send tab's own flag still "shown" (the game's) – not writing: right-click again
ex('''MailFrame = CreateFrame("Frame"); MailFrame:Hide(); SendMailFrame = CreateFrame("Frame", nil, MailFrame); SendMailFrame:Show()
SendMailFrame.IsVisible = function(self) return self:IsShown() and MailFrame:IsShown() end; tick(1); hover(0, 3)''')
check(ev('WatchXComprehend:IsShown()'), "the mailbox shut after a letter (Send Mail's own flag still on): right-click works again")
ex('MailFrame:Show(); WatchXComprehend:Hide(); tick(1); hover(0, 3)')
check(not ev('WatchXComprehend:IsShown()'), "…the mailbox open on Send Mail: the mail's")
ex('MailFrame:Hide(); SendMailFrame = CreateFrame("Frame"); SendMailFrame:Show()')
_ui = ui_source()
check("Right-click a lockbox or a scroll: after a letter too" in _ui[_ui.index('{ v = "2.52.5"'):_ui.index('{ v = "2.52.4"')], "What's new 2.52.5")
ex('SendMailFrame:Hide(); local c = InCombatLockdown; InCombatLockdown = function() return true end; tick(1); hover(0, 3); InCombatLockdown = c')
check(not ev('WatchXComprehend:IsShown()'), "in a fight: nothing")
ex('NS.db.comprehendClick = false; tick(1); hover(0, 3)')
check(not ev('WatchXComprehend:IsShown()'), "switched off: nothing")
# /wx scroll: says what it sees
ex('NS.db.comprehendClick = nil; PRINTED = {}; local p = NS.Print; NS.Print = function(m) table.insert(PRINTED, m) end; NS.ScrollDebug(); NS.Print = p')
out = str(ev('table.concat(PRINTED, "\\n")'))
print("    " + out.replace("\n", "\n    "))
check("known" in out and "Scroll: Arcane Ward" in out and "can be comprehended" in out, "/wx scroll: the spell, your scrolls")
ex('IsPlayerSpell = function() return false end; C_SpellBook = { IsSpellKnown = function(id) return id == 1309973 end }; fire("SPELLS_CHANGED")')
check(ev('NS.ComprehendSpell()') is not None, "known through C_SpellBook too (IsPlayerSpell saying no)")
# every "Scroll: …" in your bags: a light purple mark – as the bag opens and as your bags change; not on other items
ex(r'''
NS.db.comprehendClick = nil
BTNS = {}
for slot = 1, 4 do local b = CreateFrame("Button", nil, UIParent); b.GetBagID = function() return 0 end; b.GetID = function() return slot end; BTNS[slot] = b end
BAG = CreateFrame("Frame", nil, UIParent); BAG:Show()
BAG.EnumerateValidItems = function() local i = 0 return function() i = i + 1; if BTNS[i] then return i, BTNS[i] end end end
ContainerFrameUtil_EnumerateContainerFrames = function() local d = false return function() if not d then d = true return 1, BAG end end end
function marked(slot) local m = NS.ScrollMarkOf(BTNS[slot]) return m ~= nil and m:IsShown() and m:GetParent() == BTNS[slot] end
fire("BAG_UPDATE_DELAYED")
''')
check(ev('marked(3)') and not ev('marked(4)') and not ev('marked(1)'), "a scroll in your bags: marked purple – linen cloth and empty slots not")
ex('ITEMS[0][1] = "|cffffffff|Hitem:900002::|h[Scroll: Frost Ward]|h|r"; ITEMS[0][3] = nil; fire("BAG_UPDATE_DELAYED")')
check(ev('marked(1)') and not ev('marked(3)'), "…moved to another slot: the mark with it")
ex('BAG:Hide(); ITEMS[0][2] = ITEMS[0][1]; BAG:Show(); tick(0.1)')
check(ev('marked(2)'), "…a bag opened: looked at again")
ex('NS.db.scrollMark = false; NS.MarkScrolls()')
check(not ev('marked(1)') and not ev('marked(2)'), "\"Purple scrolls in your bags\" off: none")
ex('NS.db.scrollMark = nil; NS.MarkScrolls()')
check(ev('marked(1)'), "…on again: back")
# a fight: the game hides your bags' items – the marks stay as they are, looked at again after
ex('''local items = ITEMS[0]; ITEMS[0] = {}; local c = InCombatLockdown; InCombatLockdown = function() return true end
fire("BAG_UPDATE_DELAYED"); INFIGHT = marked(1); InCombatLockdown = c; ITEMS[0] = items; fire("PLAYER_REGEN_ENABLED")''')
check(ev('INFIGHT') and ev('marked(1)'), "a fight (the bags hidden): the purple marks kept")
# the button over a scroll as a fight begins: gone (its right-click a cast otherwise, all the fight)
ex('hover(0, 1); SHOWN = WatchXComprehend:IsShown(); fire("PLAYER_REGEN_DISABLED")')
check(ev('SHOWN') and not ev('WatchXComprehend:IsShown()'), "the button over a scroll: gone as a fight begins")
# a rogue: right-click a locked box – Pick Lock on it; picked (the tooltip says so), the bag's own right-click opens it
ex(r'''
NS.db.scrollMark = false; NS.MarkScrolls()
UnitClass = function() return "Rogue", "ROGUE" end
IsPlayerSpell = function(id) return id == 1804 end
C_SpellBook = nil
C_Spell.GetSpellName = function(id) if id == 1804 then return "Pick Lock" end return "Spell" .. id end
ITEMS[0][5] = "|cffffffff|Hitem:4632::|h[Ornate Bronze Lockbox]|h|r"
ITEMS[0][6] = "|cffffffff|Hitem:4633::|h[Heavy Bronze Lockbox]|h|r"
LOCKEDBOX = { [5] = true }
C_TooltipInfo.GetBagItem = function(bag, slot)
    local l = ITEMS[bag] and ITEMS[bag][slot]
    if not l then return { lines = {} } end
    return { lines = { { leftText = l:match("%[(.-)%]") }, { leftText = LOCKEDBOX[slot] and "Locked" or "<Right Click to Open>" } } }
end
fire("SPELLS_CHANGED")
tick(1)
''')
ex('hover(0, 5)')
check(ev('WatchXComprehend:IsShown()') and ev('WatchXComprehend:GetAttribute("macrotext2")') == "/cast Pick Lock\n/use 0 5",
      "a rogue, a locked box: right-click casts Pick Lock on bag 0 slot 5")
check(ev('LINES[1]') == "Right-click: Pick Lock", "…the tooltip says so")
check(ev('WatchXComprehend.kind') == "lock", "…lit gold, not a scroll's purple")
ex('fire("UNIT_SPELLCAST_SUCCEEDED", "player")')
check(not ev('WatchXComprehend:IsShown()'), "…picked (the cast done): gone – the next hover looks again")
ex('LOCKEDBOX[5] = nil; tick(1); hover(0, 5)')
check(not ev('WatchXComprehend:IsShown()'), "…an open box: nothing – right-click is the bag's, to open it")
ex('tick(1); hover(0, 6)')
check(not ev('WatchXComprehend:IsShown()'), "a box already picked: nothing")
ex('tick(1); hover(0, 4)')
check(not ev('WatchXComprehend:IsShown()'), "linen cloth: nothing")
ex('LOCKEDBOX[5] = true; NS.db.pickLockClick = false; tick(1); hover(0, 5)')
check(not ev('WatchXComprehend:IsShown()'), "\"Right-click lockboxes\" off: nothing")
ex('NS.db.pickLockClick = nil; UnitClass = function() return "Mage", "MAGE" end; tick(1); hover(0, 5)')
check(not ev('WatchXComprehend:IsShown()'), "not a rogue: nothing")
ex('UnitClass = function() return "Rogue", "ROGUE" end; local o = C_TooltipInfo; C_TooltipInfo = nil; tick(1); hover(0, 5); C_TooltipInfo = o')
check(ev('WatchXComprehend:IsShown()') is not None, "no tooltip data from the game: read off the tooltip itself (no error)")
ui = ui_source()
check('module("Right-click lockboxes (rogue)"' in ui and 'Tick("Right-click lockboxes"' in ui and '{ "Rogues: right-click a lockbox"' in ui
      and "**Lockboxes**" in open("../README.md", encoding="utf-8").read(), "lockboxes: Settings, the setup guide, What's new, README")
check('module("Purple scrolls in your bags"' in ui and 'Tick("Purple scrolls in your bags"' in ui and '{ "Scrolls in purple"' in ui
      and "marked purple" in open("../README.md", encoding="utf-8").read(), "Settings, the setup guide, What's new, README")

errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("scrolls:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
