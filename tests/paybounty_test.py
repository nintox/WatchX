# Paying bounties by mail: at a mailbox one button under the mail window – one bounty, or all you owe at once; a click
# asks once, then the mails go one after the other (the next when the game says the last went), each marked paid.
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
SAID = {}
C_ChatInfo.SendAddonMessage = function(p, msg, chan, to) table.insert(SAID, chan .. "|" .. msg) end
IsInGuild = function() return true end
function hear(from, ...) fire("CHAT_MSG_ADDON", "WatchX", table.concat({ "W1", ... }, "~"), "GUILD", from) end
MailFrame = CreateFrame("Frame", "MailFrame", UIParent); MailFrame:Hide()
MAILS = {}; MONEY = 10000000
SetSendMailMoney = function(c) NEXTMONEY = c; return true end
SendMail = function(to, subj, body) MAILS[#MAILS + 1] = { to = to, subj = subj, money = NEXTMONEY } end
GetMoney = function() return MONEY end
POPUP = nil; StaticPopup_Show = function(name, a) POPUP = { name = name, text = StaticPopupDialogs[name].text:format(a) } end
function btn() return WatchXPayBounty and WatchXPayBounty:IsShown() and WatchXPayBounty:GetText() or "" end
''')
# your bounty, two kills claimed by two others: you owe them both
ex('NS.EnemyRecord("Grim-Hex", "Grim Hex"); NS.SetWanted("Grim-Hex", "Grim Hex", 500000, "camper", false, 2); tick(1)')
ex('local w = NS.db.enemies["Grim-Hex"].wanted; hear("Kari-Berg", "C", "Grim-Hex", "Kari-Berg", time() - 60, w.t, "Kari-Berg", "Southshore"); hear("Ola-Nord", "C", "Grim-Hex", "Ola-Nord", time() - 30, w.t, "Ola-Nord", "Tarren Mill"); tick(1)')
check(ev('#NS.OwedBounties()') == 2, "two kills claimed on your bounty: you owe two")
ex('MailFrame:Show(); fire("MAIL_SHOW"); tick(0.3, 0.1)')
check(ev('btn()').startswith("Pay all 2 bounties"), "at the mailbox: one button – pay all: " + ev('btn()'))
ex('WatchXPayBounty:GetScript("OnClick")(WatchXPayBounty)')
check(ev('POPUP and POPUP.name') == "WATCHX_PAYBOUNTY" and "Kari Berg" in ev('POPUP.text') and "Ola Nord" in ev('POPUP.text'), "asks once, listing who gets what: " + str(ev('POPUP and POPUP.text')))
ex('StaticPopupDialogs.WATCHX_PAYBOUNTY.OnAccept(); tick(0.2, 0.1)')
check(ev('#MAILS') == 1 and ev('MAILS[1].money') == 500000 and ev('MAILS[1].subj') == "Bounty: Grim Hex", "the first mail goes: 50g to " + str(ev('MAILS[1] and MAILS[1].to')))
check(ev('btn()').startswith("Sending to"), "the button says it's sending: " + ev('btn()'))
ex('SAID = {}; fire("MAIL_SEND_SUCCESS"); tick(2, 0.2)')
check(ev('#MAILS') == 2 and ev('MAILS[2].to') != ev('MAILS[1].to'), "sent: marked paid, and the next goes by itself: " + str(ev('MAILS[2] and MAILS[2].to')))
check(any("~P~Grim-Hex~" in str(m) for m in ev('SAID').values()), "the first marked paid for everyone (P sent)")
ex('fire("MAIL_SEND_SUCCESS"); tick(2, 0.2)')
check(ev('#NS.OwedBounties()') == 0 and ev('btn()') == "" and ev('#MAILS') == 2, "both paid: the button goes, no more mails")
# a mail that fails: the rest wait
ex('NS.EnemyRecord("Bram-Stone", "Bram Stone"); NS.SetWanted("Bram-Stone", "Bram Stone", 100000, "", false, 2); tick(1)')
ex('local w = NS.db.enemies["Bram-Stone"].wanted; hear("Kari-Berg", "C", "Bram-Stone", "Kari-Berg", time() - 20, w.t, "Kari-Berg", ""); hear("Ola-Nord", "C", "Bram-Stone", "Ola-Nord", time() - 10, w.t, "Ola-Nord", ""); tick(1)')
ex('fire("MAIL_SHOW"); tick(0.3, 0.1); WatchXPayBounty:GetScript("OnClick")(WatchXPayBounty); StaticPopupDialogs.WATCHX_PAYBOUNTY.OnAccept(); tick(0.2, 0.1); fire("MAIL_FAILED"); tick(2, 0.2)')
check(ev('#MAILS') == 3 and ev('#NS.OwedBounties()') == 2, "a mail fails: nothing marked paid, the rest wait")
# not enough gold: says so, sends nothing
ex('MONEY = 50; WatchXPayBounty:GetScript("OnClick")(WatchXPayBounty); StaticPopupDialogs.WATCHX_PAYBOUNTY.OnAccept(); tick(0.2, 0.1)')
check(ev('#MAILS') == 3, "not enough gold: nothing sent")
ex('MailFrame:Hide(); fire("MAIL_CLOSED"); tick(0.2, 0.1)')
check(ev('btn()') == "", "mailbox closed: no button")
serrs = list(ev('SAFEERRS').values())
check(len(serrs) == 0, "no errors caught by WatchX either " + (str(serrs[0])[:300] if serrs else ""))
errs = errors(ev)
check(len(errs) == 0, "no Lua errors " + (str(errs[0])[:300] if errs else ""))
print("paybounty:", "ALL PASSED" if not fails else "%d FAILED" % len(fails))
sys.exit(1 if fails else 0)
