# A look over WatchX's windows as the game would place them: every frame's anchors worked out (sizes, text widths from
# the font's size), then what's wrong reported – texts over texts or over buttons, labels wider than their button, text
# out of its window, controls on controls, and a rounded box on the same frame level as a fill under it (the game draws
# frames of one level together, layer by layer: the fill's plain strip can end up over the box's round corners).
#   PY tests/layout_check.py [--png DIR] [what …]      what: settings, liminal, wizard, all (default: all)
# Not part of the suite: a tool (text widths are guessed from the font size).
import os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import load

STUBS = r'''
SIZES = { GameFontHighlight = 13, GameFontHighlightSmall = 12, GameFontHighlightLeft = 13, GameFontHighlightSmallLeft = 12,
  GameFontWhite = 12, GameFontWhiteSmall = 11, GameFontHighlightMedium = 14, GameFontHighlightLarge = 16, GameFontHighlightHuge = 20,
  GameFontNormalHuge = 20, GameFontNormal = 13, GameFontNormalSmall = 11, GameFontNormalLeft = 13, GameFontNormalMed3 = 14,
  GameFontNormalLarge = 17, GameFontNormalMed2 = 14, GameFontDisable = 13, GameFontDisableSmall = 12, GameFontDisableLarge = 16,
  GameFontDisableSmallLeft = 12, GameFontGreen = 13, GameFontGreenSmall = 12, GameFontRed = 13, GameFontRedSmall = 12,
  GameFontNormalSmall2 = 11, ChatFontNormal = 13, ChatFontSmall = 12, NumberFontNormal = 12, NumberFontNormalSmall = 11 }
local NF = NewFrame
function NewFrame(kind, name, parent, tmpl)
  local f = NF(kind, name, parent, tmpl)
  if type(parent) == "string" then parent = _G[parent]; f.__parent = parent end
  f.__kids, f.__regs = {}, {}
  if type(parent) == "table" then
    f.__level = (parent.__level or 0) + 1
    parent.__kids = parent.__kids or {}
    table.insert(parent.__kids, f)
  end
  return f
end
local function Reg(self, kind, layer, sub, tmpl)
  local t = NF(kind); t.__parent = self; t.__layer = layer or "ARTWORK"; t.__sub = sub or 0; t.__fobj = tmpl
  self.__regs = self.__regs or {}; table.insert(self.__regs, t); return t
end
function methods:CreateTexture(name, layer, tmpl, sub) return Reg(self, "Texture", layer, sub) end
function methods:CreateFontString(name, layer, tmpl) return Reg(self, "FontString", layer, 0, tmpl) end
function methods:SetDrawLayer(l, s) self.__layer = l; self.__sub = s or 0 end
function methods:GetDrawLayer() return self.__layer, self.__sub end
function methods:SetFrameLevel(l)
  local d = (tonumber(l) or 0) - (self.__level or 0)
  local function shift(f, n) if n > 60 then return end for _, k in ipairs(f.__kids or {}) do k.__level = (k.__level or 0) + d; shift(k, n + 1) end end
  self.__level = tonumber(l) or 0
  if d ~= 0 then shift(self, 0) end
end
function methods:SetParent(p)
  if type(p) == "string" then p = _G[p] end
  local old = self.__parent
  local list = (self.__kind == "Texture" or self.__kind == "FontString") and "__regs" or "__kids"
  if type(old) == "table" and old[list] then for i, k in ipairs(old[list]) do if k == self then table.remove(old[list], i) break end end end
  self.__parent = p
  if type(p) == "table" then
    p[list] = p[list] or {}; table.insert(p[list], self)
    if list == "__kids" then self:SetFrameLevel((p.__level or 0) + 1) end
  end
end
function methods:SetAllPoints(rel) rel = rel or self.__parent; self.__points = { { "TOPLEFT", rel, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", rel, "BOTTOMRIGHT", 0, 0 } } end
function methods:SetWidth(w) self.__w = w; self.__wset = true end
function methods:SetHeight(h) self.__h = h; self.__hset = true end
function methods:SetSize(w, h) self.__w = w; self.__h = h or w; self.__wset = true; self.__hset = true end
function methods:SetFont(path, size, flags) self.__fpath, self.__fsize = path, size; return true end
function methods:GetFont() return self.__fpath or "Fonts\\FRIZQT__.TTF", self.__fsize or 12, "" end
function methods:SetFontObject(o) self.__fobj = o end
function methods:GetFontObject() local o = self.__fobj; if type(o) == "string" then return _G[o] end return o end
function methods:SetNormalFontObject(o) self.__nfont = o; if self.__fs then self.__fs.__nfont = o end end
-- a button's text in its font string, as in the game (its width read from it)
function methods:SetText(t) self.__text = t; if self.__fs then self.__fs.__text = t end end
function methods:GetFontString()
  if not self.__fs then local fs = NF("FontString"); fs.__parent, fs.__text, fs.__nfont = self, self.__text, self.__nfont; self.__fs = fs end
  return self.__fs
end
function methods:GetNormalFontObject() return self.__nfont end
function methods:SetJustifyH(j) self.__jh = j end
function methods:GetJustifyH() return self.__jh end
function methods:SetJustifyV(j) self.__jv = j end
function methods:SetWordWrap(v) self.__wrap = v end
function methods:SetSpacing(s) self.__spacing = s end
function methods:SetScrollChild(c) self.__child = c; if type(c) == "table" then c.__scrollOf = self end end
function methods:GetScrollChild() return self.__child end
function methods:EnableMouse(v) self.__mouse = v and true or false end
function methods:SetTextInsets(l, r, t, b) self.__insets = { l or 0, r or 0 } end
function PLAIN(s) s = tostring(s or ""); s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "WW"):gsub("|A.-|a", "WW"):gsub("|n", "\n"); return s end
function FSIZE(f)
  if f.__fsize then return f.__fsize end
  local o = f.__fobj or f.__nfont
  if type(o) == "table" then return o.__fsize or SIZES[o.__name and o.__name:gsub("^WatchXFont_", "") or ""] or 12 end
  if type(o) == "string" then return SIZES[o] or 12 end
  return 12
end
local function Chars(s) return select(2, s:gsub("[^\128-\191]", "")) end
function LINEW(f, line) return Chars(line) * FSIZE(f) * 0.55 end
function TEXTW(f, s) local n = 0; for line in (PLAIN(s) .. "\n"):gmatch("(.-)\n") do n = math.max(n, LINEW(f, line)) end return n end
function NLINES(f, w)
  local n = 0
  for line in (PLAIN(f.__text) .. "\n"):gmatch("(.-)\n") do
    local lw = LINEW(f, line)
    if w and w > 0 and f.__wrap ~= false then n = n + math.max(1, math.ceil(lw / w - 0.001)) else n = n + 1 end
  end
  return math.max(1, n)
end
function STRH(f, w) local n = NLINES(f, w); return n * math.floor(FSIZE(f) * 1.2 + 0.5) + (n - 1) * (f.__spacing or 0) end
function methods:GetStringWidth() return TEXTW(self, self.__text) end
function methods:GetUnboundedStringWidth() return TEXTW(self, self.__text) end
function methods:GetStringHeight() return STRH(self, self.__wset and self.__w or nil) end
function methods:GetLineHeight() return math.floor(FSIZE(self) * 1.2 + 0.5) end
function methods:GetNumLines() return NLINES(self, self.__wset and self.__w or nil) end
'''

PLACE = r'''
RC = {}
local function HZ(p) p = tostring(p) if p:find("LEFT") then return "l" elseif p:find("RIGHT") then return "r" end return "c" end
local function VT(p) p = tostring(p) if p:find("TOP") then return "t" elseif p:find("BOTTOM") then return "b" end return "m" end
function RECT(f, depth)
  depth = depth or 0
  if f == nil or f == UIParent then return 0, 1920, 1080, 0 end
  local c = RC[f]
  if c == false then return nil end
  if c then return c[1], c[2], c[3], c[4] end
  if depth > 80 then return nil end
  RC[f] = false
  local parent = f.__parent
  if type(parent) == "string" then parent = _G[parent] end
  local pts = f.__points or {}
  local L, R, T, B, CX, CY
  for _, p in ipairs(pts) do
    local point, rel, rp, x, y = p[1], p[2], p[3], p[4], p[5]
    if type(rel) == "number" then x, y, rel, rp = rel, rp, nil, nil end
    if type(rel) == "string" then rel = _G[rel] end
    rel = rel or parent or UIParent
    rp = rp or point
    local l, r, t, b = RECT(rel, depth + 1)
    if l then
      local hx, vy = HZ(rp), VT(rp)
      local ax = (hx == "l" and l or hx == "r" and r or (l + r) / 2) + (tonumber(x) or 0)
      local ay = (vy == "t" and t or vy == "b" and b or (t + b) / 2) + (tonumber(y) or 0)
      local h2, v2 = HZ(point), VT(point)
      if h2 == "l" then L = ax elseif h2 == "r" then R = ax else CX = ax end
      if v2 == "t" then T = ay elseif v2 == "b" then B = ay else CY = ay end
    end
  end
  if #pts == 0 and f.__scrollOf then local l, r, t, b = RECT(f.__scrollOf, depth + 1); if l then L, T = l, t end end
  local w, h = tonumber(f.__w) or 0, tonumber(f.__h) or 0
  if f.__kind == "FontString" then
    if not f.__wset then if L and R then w = R - L elseif CX and (L or R) then w = math.abs(CX - (L or R)) * 2 else w = TEXTW(f, f.__text) end end
    if not f.__hset then h = STRH(f, w) end
  end
  if L and R then elseif L then R = L + w elseif R then L = R - w elseif CX then L, R = CX - w / 2, CX + w / 2 end
  if T and B then elseif T then B = T - h elseif B then T = B + h elseif CY then T, B = CY + h / 2, CY - h / 2 end
  if not (L and T) then return nil end
  RC[f] = { L, R, T, B }
  return L, R, T, B
end
local function Name(f) return tostring(f):gsub("table: ", "") end
local CONTROL = { Button = true, CheckButton = true, EditBox = true, Slider = true }
function DUMP(root)
  RC = {}
  local out = {}
  local CLIP
  local function add(e)
    local c = CLIP or { -1e9, 1e9, 1e9, -1e9 }
    e[#e + 1] = "|" .. table.concat(c, "|")
    out[#out + 1] = table.concat(e, "\t")
  end
  local function tex(t, owner)
    if t.__shown == false then return end
    local l, r, tp, b = RECT(t)
    if not l or (CLIP and not (r > CLIP[1] + 1 and l < CLIP[2] - 1 and b < CLIP[3] - 1 and tp > CLIP[4] + 1)) then return end
    local vc = t.__vc or { 1, 1, 1, 1 }
    local file = tostring(t.__tex or t.__atlas or "?"):match("([^\\/]+)$") or "?"
    if t.__ctex then file = "COLOR" end
    add({ "T", Name(t), Name(owner), owner.__level or 0, t.__layer or "ARTWORK", t.__sub or 0, l, r, tp, b, file,
      (vc[4] or 1) * (t.__alpha or 1), vc[1] or 1, vc[2] or 1, vc[3] or 1 })
  end
  local function text(fs, owner, s, size)
    local l, r, tp, b = RECT(fs)
    if not l or (CLIP and not (r > CLIP[1] + 1 and l < CLIP[2] - 1 and b < CLIP[3] - 1 and tp > CLIP[4] + 1)) then return end
    add({ "S", Name(fs), Name(owner), owner.__level or 0, fs.__layer or "ARTWORK", 0, l, r, tp, b,
      (PLAIN(s):gsub("[\t\n]", " ")), fs.__alpha or 1, size, fs.__jh or "CENTER", TEXTW(fs, s), STRH(fs, r - l) })
  end
  local function inside(l, r, tp, b) return not CLIP or (r > CLIP[1] + 1 and l < CLIP[2] - 1 and b < CLIP[3] - 1 and tp > CLIP[4] + 1) end
  local function walk(f, depth)
    if depth > 60 or f.__shown == false then return end
    local l, r, tp, b = RECT(f)
    if l and inside(l, r, tp, b) then
      add({ "F", Name(f), Name(f.__parent or UIParent), f.__level or 0, f.__kind or "Frame", CONTROL[f.__kind] and 1 or 0, l, r, tp, b,
        f.__name or "", f.__alpha or 1, (f.__kind == "EditBox" and "" or PLAIN(f.__text or ""):gsub("[\t\n]", " ")), f.__scrollOf and 1 or 0 })
      for _, reg in ipairs(f.__regs or {}) do
        if reg.__kind == "Texture" then tex(reg, f)
        elseif reg.__kind == "FontString" and reg.__shown ~= false and PLAIN(reg.__text) ~= "" then text(reg, f, reg.__text, FSIZE(reg)) end
      end
      if (f.__kind == "Button" or f.__kind == "CheckButton") and PLAIN(f.__text or "") ~= "" then   -- (its label: centred, or where it's put)
        local fs = f.__fs
        if not (fs and #(fs.__points or {}) > 0) then fs = { __points = { { "CENTER", f, "CENTER", 0, 0 } }, __kind = "FontString" } end
        fs.__parent, fs.__text, fs.__nfont = f, f.__text, f.__nfont
        if fs.__fsize == nil and fs.__fobj == nil then fs.__fobj = f.__nfont end
        RC[fs] = nil
        text(fs, f, f.__text, FSIZE(fs))
      end
    end
    local was = CLIP
    if (f.__child or f.__clips) and l then   -- (a scroll frame: what's scrolled out of it isn't seen)
      CLIP = { math.max(l, was and was[1] or -1e9), math.min(r, was and was[2] or 1e9), math.min(tp, was and was[3] or 1e9), math.max(b, was and was[4] or -1e9) }
    end
    local seen = {}
    for _, k in ipairs(f.__kids or {}) do seen[k] = true; walk(k, depth + 1) end
    if f.__child and not seen[f.__child] then walk(f.__child, depth + 1) end
    CLIP = was
  end
  walk(root, 0)
  return table.concat(out, "\n")
end
'''
# a texture's colour as given by SetColorTexture: kept (a "COLOR" picture, the same as a plain one)
STUBS += r'''
function methods:SetColorTexture(r, g, b, a) self.__ctex = true; self.__vc = { r, g, b, a or 1 } end
'''


def parse(dump):
    els = []
    for line in dump.splitlines():
        p = line.split("\t")
        clip = [float(v) for v in p.pop().strip("|").split("|")]
        k = p[0]
        e = {"k": k, "id": p[1], "owner": p[2], "level": int(float(p[3]))}
        if k == "F":
            e.update(kind=p[4], control=p[5] == "1", l=float(p[6]), r=float(p[7]), t=float(p[8]), b=float(p[9]), name=p[10],
                     alpha=float(p[11]), text=p[12] if len(p) > 12 else "", scroll=len(p) > 13 and p[13] == "1")
        elif k == "T":
            e.update(layer=p[4], sub=int(float(p[5])), l=float(p[6]), r=float(p[7]), t=float(p[8]), b=float(p[9]), file=p[10],
                     alpha=float(p[11]), rgb=(float(p[12]), float(p[13]), float(p[14])))
        else:
            e.update(layer=p[4], l=float(p[6]), r=float(p[7]), t=float(p[8]), b=float(p[9]), text=p[10], alpha=float(p[11]),
                     size=float(p[12]), jh=p[13], tw=float(p[14]), th=float(p[15]))
        e["clip"] = clip
        els.append(e)
    return els


def ink(s):
    """Where a text's letters are: its width (centred, left or right in its box), its lines in the middle."""
    w = min(s["tw"], s["r"] - s["l"]) if s["r"] - s["l"] > 1 else s["tw"]
    if s["jh"] == "LEFT":
        l = s["l"]
    elif s["jh"] == "RIGHT":
        l = s["r"] - w
    else:
        l = (s["l"] + s["r"]) / 2 - w / 2
    h = min(s["th"], s["t"] - s["b"]) if s["t"] - s["b"] > 1 else s["th"]
    cy = (s["t"] + s["b"]) / 2
    return cut((l, l + w, cy + h / 2, cy - h / 2), s["clip"])


def cut(r, c):
    return (max(r[0], c[0]), min(r[1], c[1]), min(r[2], c[2]), max(r[3], c[3]))


def rect(e):
    return cut((e["l"], e["r"], e["t"], e["b"]), e["clip"])


def over(a, b, m=1.5):
    return min(a[1], b[1]) - max(a[0], b[0]) > m and min(a[2], b[2]) - max(a[3], b[3]) > m


def check(els, label):
    frames = {e["id"]: e for e in els if e["k"] == "F"}
    def chain(i):
        out = []
        while i in frames and len(out) < 80:
            out.append(i)
            i = frames[i]["owner"]
        return out
    anc = {i: set(chain(i)) for i in frames}
    root = els[0] if els else None
    texts = [e for e in els if e["k"] == "S" and e["alpha"] > 0.05 and e["text"].strip()]
    found = []
    # texts over texts
    for i, a in enumerate(texts):
        ia = ink(a)
        for b in texts[i + 1:]:
            if a["owner"] == b["owner"] and a["id"] == b["id"]:
                continue
            if over(ia, ink(b), 2):
                found.append("text on text: %r and %r" % (a["text"][:40], b["text"][:40]))
    # texts over controls (not their own) and labels wider than their button
    ctrls = [f for f in frames.values() if f["control"] and f["alpha"] > 0.05]
    for s in texts:
        si = ink(s)
        mine = anc.get(s["owner"], set())
        for c in ctrls:
            if c["id"] in mine or s["owner"] == c["id"]:
                continue
            if over(si, rect(c), 2):
                found.append("text over a %s: %r (over %r)" % (c["kind"], s["text"][:40], c["text"][:30] or c["name"] or c["id"][-6:]))
        own = frames.get(s["owner"])
        if own and own["kind"] in ("Button", "CheckButton") and s["owner"] == own["id"] and own["text"] and s["text"] == own["text"]:
            if s["tw"] > (own["r"] - own["l"]) - 6:
                found.append("label wider than its button: %r (%d > %d)" % (s["text"][:40], s["tw"], own["r"] - own["l"] - 6))
        scrolled = any(frames[i].get("scroll") for i in mine if i in frames)
        if root and (si[0] < root["l"] - 1 or si[1] > root["r"] + 1 or (not scrolled and (si[3] < root["b"] - 1 or si[2] > root["t"] + 1))):
            found.append("text out of the window: %r" % s["text"][:50])
    # controls over controls
    for i, a in enumerate(ctrls):
        for b in ctrls[i + 1:]:
            if a["id"] in anc.get(b["id"], set()) or b["id"] in anc.get(a["id"], set()):
                continue
            if over(rect(a), rect(b), 2):
                found.append("%s on %s: %r / %r" % (a["kind"], b["kind"], a["text"][:25] or a["id"][-6:], b["text"][:25] or b["id"][-6:]))
    # a rounded box's corners on the same level as another frame's fill under them
    fills = [t for t in els if t["k"] == "T" and t["layer"] == "BACKGROUND" and t["alpha"] > 0.5]
    corners = [t for t in fills if t["file"] in ("corner", "circle")]
    plain = [t for t in fills if t["file"] in ("WHITE8X8", "COLOR")]
    seen = set()
    for c in corners:
        for p in plain:
            if p["owner"] == c["owner"] or p["level"] != c["level"]:
                continue
            if over(rect(c), rect(p), 0.5):
                key = (c["owner"], p["owner"])
                if key in seen:
                    continue
                seen.add(key)
                fo, fp = frames.get(c["owner"], {}), frames.get(p["owner"], {})
                found.append("same level %d: a box's corners (%s %r) and a fill of %s %r" % (
                    c["level"], fo.get("kind"), fo.get("text", "")[:20] or fo.get("name") or c["owner"][-6:],
                    fp.get("kind"), fp.get("text", "")[:20] or fp.get("name") or p["owner"][-6:]))
    return found


def png(els, path):
    from PIL import Image, ImageDraw
    fr = [e for e in els if e["k"] == "F"]
    if not fr:
        return
    l0, t0 = min(e["l"] for e in fr), max(e["t"] for e in fr)
    r0, b0 = max(e["r"] for e in fr), min(e["b"] for e in fr)
    S = 2
    W, H = int((r0 - l0) * S) + 20, int((t0 - b0) * S) + 20
    if W > 6000 or H > 6000:
        return
    im = Image.new("RGB", (W, H), (30, 30, 30))
    d = ImageDraw.Draw(im)
    X = lambda x: int((x - l0) * S) + 10
    Y = lambda y: int((t0 - y) * S) + 10
    _rect = d.rectangle
    def box(xy, **kw):
        x0, y0, x1, y1 = xy
        _rect((min(x0, x1), min(y0, y1), max(x0, x1), max(y0, y1)), **kw)
    d.rectangle = box
    order = {"BACKGROUND": 0, "BORDER": 1, "ARTWORK": 2, "OVERLAY": 3, "HIGHLIGHT": 9}
    for t in sorted([e for e in els if e["k"] == "T" and e["layer"] != "HIGHLIGHT" and e["alpha"] > 0.3],
                    key=lambda e: (e["level"], order.get(e["layer"], 2))):
        c = tuple(int(255 * v) for v in t["rgb"])
        if t["file"] in ("WHITE8X8", "COLOR", "corner", "circle"):
            d.rectangle((X(t["l"]), Y(t["t"]), X(t["r"]), Y(t["b"])), fill=c)
        else:
            d.rectangle((X(t["l"]), Y(t["t"]), X(t["r"]), Y(t["b"])), outline=c)
    for f in fr:
        if f["control"]:
            d.rectangle((X(f["l"]), Y(f["t"]), X(f["r"]), Y(f["b"])), outline=(90, 140, 220))
    for s in [e for e in els if e["k"] == "S" and e["alpha"] > 0.05]:
        i = ink(s)
        d.rectangle((X(i[0]), Y(i[2]), X(i[1]), Y(i[3])), outline=(220, 200, 90))
        d.text((X(i[0]) + 1, Y(i[2]) + 1), s["text"][:int(max(1, (i[1] - i[0]) / 5))], fill=(240, 240, 240))
    im.save(path)


def main():
    args = [a for a in sys.argv[1:]]
    out_png = None
    if "--png" in args:
        i = args.index("--png")
        out_png = args[i + 1]
        del args[i:i + 2]
        os.makedirs(out_png, exist_ok=True)
    verbose = "-v" in args
    args = [a for a in args if a != "-v"]
    what = set(args or ["all"])
    lua, ex, ev = load(STUBS)
    ex(PLACE)
    targets = []   # (label, lua that opens it and returns its window)
    if what & {"all", "settings"}:
        ex('NS.OpenSettings(); tick(0.3, 0.1)')
        keys = ev('(function() local t = {} for _, b in ipairs(WatchXSettings.navButtons or {}) do t[#t + 1] = b.key end return table.concat(t, " ") end)()')
        for k in str(keys).split():
            targets.append(("settings:" + k, 'NS.OpenWindow("%s"); tick(0.3, 0.1); return WatchXSettings' % k))
    if what & {"all", "liminal"}:
        targets.append(("liminal", 'NS.Liminal.Open(); tick(0.3, 0.1); return WatchXLiminal'))
    if what & {"all", "wizard"}:
        n = ev('#NS.WizardPages()')
        for i in range(1, int(n) + 1):
            targets.append(("wizard:%d" % i, 'NS.ShowWizard(%d); tick(0.2, 0.1); return WatchXWizard' % i))
    if what & {"all", "windows"}:
        WINDOWS = [
            ("news", "NS.ShowNews()", "WatchXNews"),
            ("export", "NS.ShowExport()", "WatchXExport"),
            ("buffcatalog", "NS.ShowBuffCatalog()", "WatchXBuffCatalog"),
            ("rares", "NS.ShowRares()", "WatchXRares"),
            ("help", "NS.ShowHelp()", "WatchXHelp"),
            ("chat", "NS.Whispers.Toggle()", "WatchXWhispers"),
            ("planner", "NS.TogglePlanner()", "WatchXPlanner"),
            ("journal", "NS.Journal.Show()", "WatchXJournal"),
            ("nearby", "NS.db.nearby = true; NS.db.nearbyShowEmpty = true; NS.RefreshUI()", "WatchXNearby"),
        ]
        for tab in ("all", "kos", "guilds", "wanted", "standings", "me", "bounty", "notes", "avoid", "good", "death", "online"):
            WINDOWS.append(("history:" + tab, 'NS.ShowHistory("%s")' % tab, "WatchXHistory"))
        for label, code, name in WINDOWS:
            targets.append((label, 'pcall(function() %s end); tick(0.3, 0.1); return %s' % (code, name)))
    total = 0
    for label, code in targets:
        try:
            dump = ev('(function() local w = (function() %s end)() if not w then return "" end return DUMP(w) end)()' % code)
        except Exception as e:
            print("? %s: %s" % (label, e))
            continue
        els = parse(str(dump or ""))
        found = check(els, label)
        if verbose:
            print("%-22s %d elements" % (label, len(els)))
        if out_png:
            png(els, os.path.join(out_png, label.replace(":", "_") + ".png"))
        for f in sorted(set(found)):
            print("%-22s %s" % (label, f))
        total += len(set(found))
    print("%d found" % total)


if __name__ == "__main__":
    main()
