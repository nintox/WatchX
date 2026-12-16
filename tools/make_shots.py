# Pictures of WatchX for the README and CurseForge, drawn from its own code: the test harness builds the real frames
# (tests/harness.py), tests/layout_check.py works out where each one is, and this draws them as the game would, with
# the look's colours, its rounded corners and icons (Media/UI, Media/Icons), the Inter font and the game's spell icons
# (fetched once from the web into a cache, not kept in the repo). Each scene fills WatchX with made-up players and data
# and opens a window or shows a bar.
#   ~/Developer/WatchX-venv/bin/python tools/make_shots.py [scene …]     -> Media/Shots/<scene>.png (not in the addon)
import io, os, re, sys, urllib.request
from PIL import ImageChops, Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tests"))
os.chdir(os.path.join(ROOT, "tests"))
import layout_check as LC
from harness import load

OUT = os.path.join(ROOT, "Media", "Shots")
CACHE = os.path.expanduser("~/Library/Caches/WatchX-shots")
S = 2   # pixels per game unit

MORE = r'''
function methods:SetTexCoord(...) self.__coord = { ... } end
function methods:SetDesaturated(v) self.__desat = v and true or false end
function methods:SetBlendMode(m) self.__blend = m end
function methods:SetFrameStrata(s) self.__strata = s end
function methods:GetFrameStrata() return self.__strata or "MEDIUM" end
-- a status bar's fill, as the game draws it: a texture of its own, as wide as its value (DUMP2 lays it out)
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a or 1, GetRGB = function(c) return c.r, c.g, c.b end,
  GetRGBA = function(c) return c.r, c.g, c.b, c.a end } end
function methods:SetGradient(o, a, b) self.__grad = { o, a, b } end
-- a made-up character of your own in the pictures
do local un = UnitName; UnitName = function(u, ...) if u == "player" then return "Tovald", "Brann" end return un(u, ...) end end
-- money as the game writes it: each coin's amount with its icon
function GetCoinTextureString(c)
  c = math.floor(tonumber(c) or 0)
  local g, sv, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local t = {}
  if g > 0 then t[#t + 1] = g .. "|TInterface\\MoneyFrame\\UI-GoldIcon:0:0:2:0|t" end
  if sv > 0 then t[#t + 1] = sv .. "|TInterface\\MoneyFrame\\UI-SilverIcon:0:0:2:0|t" end
  if cp > 0 or #t == 0 then t[#t + 1] = cp .. "|TInterface\\MoneyFrame\\UI-CopperIcon:0:0:2:0|t" end
  return table.concat(t, " ")
end
if C_CurrencyInfo then C_CurrencyInfo.GetCoinTextureString = GetCoinTextureString end
local setVC = methods.SetVertexColor
function methods:SetVertexColor(...) self.__grad = nil; return setVC(self, ...) end
function methods:GetStatusBarTexture()
  if not self.__sbt then self.__sbt = self:CreateTexture(nil, "ARTWORK"); self.__sbt.__tex = self.__sbtex or "Interface\\TargetingFrame\\UI-StatusBar" end
  return self.__sbt
end
function methods:SetStatusBarTexture(t)
  if type(t) == "table" then self.__sbt = t; return end
  self.__sbtex = t; self:GetStatusBarTexture().__tex = t
end
function methods:SetStatusBarColor(r, g, b, a) self.__sbc = { r, g, b, a }; self:GetStatusBarTexture():SetVertexColor(r, g, b, a) end
function methods:SetMinMaxValues(a, b) self.__min, self.__max = tonumber(a), tonumber(b) end
function methods:GetMinMaxValues() return self.__min or 0, self.__max or 1 end
function methods:SetValue(v) self.__val = tonumber(v) end
function methods:GetValue() return self.__val or 0 end
function methods:SetOrientation(o) self.__orient = o end
function methods:SetReverseFill(v) self.__rev = v end
do   -- the classes' colours and names, as the game has them
  local CC = { WARRIOR = { 0.78, 0.61, 0.43 }, PALADIN = { 0.96, 0.55, 0.73 }, HUNTER = { 0.67, 0.83, 0.45 },
    ROGUE = { 1, 0.96, 0.41 }, PRIEST = { 1, 1, 1 }, SHAMAN = { 0, 0.44, 0.87 }, MAGE = { 0.25, 0.78, 0.92 },
    WARLOCK = { 0.53, 0.53, 0.93 }, DRUID = { 1, 0.49, 0.04 } }
  local function GetRGB(c) return c.r, c.g, c.b end
  RAID_CLASS_COLORS = setmetatable({}, { __index = function() return { r = 1, g = 1, b = 1, colorStr = "ffffffff", GetRGB = GetRGB } end })
  LOCALIZED_CLASS_NAMES_MALE = setmetatable({}, { __index = function(t, k) return k end })
  for k, c in pairs(CC) do
    RAID_CLASS_COLORS[k] = { r = c[1], g = c[2], b = c[3], GetRGB = GetRGB,
      colorStr = string.format("ff%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255)) }
    LOCALIZED_CLASS_NAMES_MALE[k] = k:sub(1, 1) .. k:sub(2):lower()
  end
  LOCALIZED_CLASS_NAMES_FEMALE = LOCALIZED_CLASS_NAMES_MALE
  CLASS_ICON_TCOORDS = { WARRIOR = { 0, 0.25, 0, 0.25 }, MAGE = { 0.25, 0.49609375, 0, 0.25 },
    ROGUE = { 0.49609375, 0.7421875, 0, 0.25 }, DRUID = { 0.7421875, 0.98828125, 0, 0.25 },
    HUNTER = { 0, 0.25, 0.25, 0.5 }, SHAMAN = { 0.25, 0.49609375, 0.25, 0.5 }, PRIEST = { 0.49609375, 0.7421875, 0.25, 0.5 },
    WARLOCK = { 0.7421875, 0.98828125, 0.25, 0.5 }, PALADIN = { 0, 0.25, 0.5, 0.75 } }
end
'''

DUMP2 = r'''
local LAYER = { BACKGROUND = 0, BORDER = 1, ARTWORK = 2, OVERLAY = 3, HIGHLIGHT = 9 }
local STRATA = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7 }
local function esc(s) return (tostring(s or ""):gsub("[\t\n]", function(c) return c == "\n" and "\1" or " " end)) end
local function fontOf(fs)
  local o = fs.__fobj or fs.__nfont
  if type(o) == "string" then o = _G[o] or o end
  local path, size = fs.__fpath, FSIZE(fs)
  local tc = fs.__tc
  local name = ""
  if type(o) == "table" then path = path or o.__fpath; tc = tc or o.__tc; name = o.__name or "" elseif type(o) == "string" then name = o end
  return path or "", size, tc, name
end
function SIDES(fs)   -- a width of its own: set, or anchored on both sides
  if fs.__wset then return true end
  local L, R = false, false
  for _, p in ipairs(fs.__points or {}) do
    local pt = tostring(p[1])
    if pt:find("LEFT") then L = true end
    if pt:find("RIGHT") then R = true end
  end
  return L and R
end
function FILLS()
  for _, f in ipairs(FRAMES) do
    if f.__kind == "StatusBar" then
      local t = f:GetStatusBarTexture()
      RC = {}
      local l, r, tp, b = RECT(f)
      if l then
        local lo, hi = f.__min or 0, f.__max or 1
        local frac = hi > lo and math.max(0, math.min(1, ((f.__val or 0) - lo) / (hi - lo))) or 0
        t.__points = {}
        if f.__orient == "VERTICAL" then
          local h = (tp - b) * frac
          if f.__rev then t.__points = { { "TOPLEFT", f, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", f, "TOPRIGHT", 0, -h } }
          else t.__points = { { "TOPLEFT", f, "BOTTOMLEFT", 0, h }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0 } } end
        else
          local w = (r - l) * frac
          if f.__rev then t.__points = { { "TOPLEFT", f, "TOPRIGHT", -w, 0 }, { "BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0 } }
          else t.__points = { { "TOPLEFT", f, "TOPLEFT", 0, 0 }, { "BOTTOMRIGHT", f, "BOTTOMLEFT", w, 0 } } end
        end
        t.__shown = frac > 0 and t.__shown
      end
    end
  end
end
local function grad(g)
  if not g then return "" end
  local a, b = g[2] or {}, g[3] or {}
  return table.concat({ g[1] or "HORIZONTAL", a.r or 1, a.g or 1, a.b or 1, a.a or 1, b.r or 1, b.g or 1, b.b or 1, b.a or 1 }, ",")
end
function DUMP2(roots)
  FILLS()
  RC = {}
  local out, n = {}, 0
  local CLIP
  local function add(e) n = n + 1; local c = CLIP or { -1e9, 1e9, 1e9, -1e9 }; e[#e + 1] = table.concat(c, "|"); out[#out + 1] = table.concat(e, "\t") end
  local function walk(f, depth, alpha, strata)
    if depth > 60 or f.__shown == false then return end
    alpha = alpha * (tonumber(f.__alpha) or 1)
    strata = f.__strata or strata
    if alpha <= 0.02 then return end
    local l, r, tp, b = RECT(f)
    local lv = (STRATA[strata] or 2) * 1000 + (f.__level or 0)
    if l then
      for i, reg in ipairs(f.__regs or {}) do
        if reg.__shown ~= false then
          local rl, rr, rt, rb = RECT(reg)
          if rl and (reg.__layer or "ARTWORK") ~= "HIGHLIGHT" then
            local a = alpha * (tonumber(reg.__alpha) or 1)
            if reg.__kind == "Texture" then
              local vc = reg.__vc or { 1, 1, 1, 1 }
              local co = reg.__coord or {}
              add({ "T", lv, LAYER[reg.__layer or "ARTWORK"] or 2, reg.__sub or 0, n, rl, rr, rt, rb,
                reg.__ctex and "COLOR" or esc(reg.__tex or reg.__atlas or ""), a * (vc[4] or 1), vc[1] or 1, vc[2] or 1, vc[3] or 1,
                table.concat(co, ","), reg.__desat and 1 or 0, reg.__blend or "", grad(reg.__grad) })
            elseif reg.__kind == "FontString" and PLAIN(reg.__text or "") ~= "" then
              local path, size, tc, name = fontOf(reg)
              tc = tc or {}
              add({ "S", lv, LAYER[reg.__layer or "ARTWORK"] or 2, 0, n, rl, rr, rt, rb, esc(reg.__text), a * (tc[4] or 1),
                tc[1] or -1, tc[2] or -1, tc[3] or -1, esc(path), size, reg.__jh or "CENTER", reg.__jv or "MIDDLE",
                (reg.__wrap ~= false and SIDES(reg)) and 1 or 0, esc(name), SIDES(reg) and 1 or 0 })
            end
          end
        end
      end
      if (f.__kind == "Button" or f.__kind == "CheckButton") and PLAIN(f.__text or "") ~= "" then
        local fs = f.__fs
        if not (fs and #(fs.__points or {}) > 0) then fs = { __points = { { "CENTER", f, "CENTER", 0, 0 } }, __kind = "FontString" } end
        fs.__parent, fs.__text, fs.__nfont = f, f.__text, f.__nfont
        if fs.__fsize == nil and fs.__fobj == nil then fs.__fobj = f.__nfont end
        RC[fs] = nil
        local fl, fr, ft, fb = RECT(fs)
        if fl then
          local path, size, tc, name = fontOf(fs)
          tc = tc or {}
          add({ "S", lv, 3, 0, n, fl, fr, ft, fb, esc(f.__text), alpha * (tc[4] or 1), tc[1] or -1, tc[2] or -1, tc[3] or -1,
            esc(path), size, fs.__jh or "CENTER", "MIDDLE", 0, esc(name) })
        end
      end
      if f.__msgs and #f.__msgs > 0 then   -- a ScrollingMessageFrame: its lines from the bottom up
        local path, size, tc, name = fontOf(f)
        tc = tc or {}
        add({ "S", lv, 3, 0, n, l, r, tp, b, esc(table.concat(f.__msgs, "\n")), alpha, tc[1] or -1, tc[2] or -1, tc[3] or -1,
          esc(path), size, f.__jh or "LEFT", "BOTTOM", 1, esc(name), 1 })
      end
      if f.__kind == "EditBox" and PLAIN(f.__text or "") ~= "" then
        local ins = f.__insets or { 0, 0 }
        local path, size, tc, name = fontOf(f)
        tc = tc or {}
        add({ "S", lv, 3, 0, n, l + ins[1], r - ins[2], tp, b, esc(f.__text), alpha, tc[1] or -1, tc[2] or -1, tc[3] or -1,
          esc(path), size, "LEFT", "MIDDLE", 0, esc(name) })
      end
    end
    local was = CLIP
    if (f.__child or f.__clips) and l then
      CLIP = { math.max(l, was and was[1] or -1e9), math.min(r, was and was[2] or 1e9), math.min(tp, was and was[3] or 1e9), math.max(b, was and was[4] or -1e9) }
    end
    local seen = {}
    for _, k in ipairs(f.__kids or {}) do seen[k] = true; walk(k, depth + 1, alpha, strata) end
    if f.__child and not seen[f.__child] then walk(f.__child, depth + 1, alpha, strata) end
    CLIP = was
  end
  for _, f in ipairs(roots) do
    local a, p = 1, f.__parent
    while type(p) == "table" and p ~= UIParent do a = a * (tonumber(p.__alpha) or 1); p = p.__parent end
    walk(f, 0, a, f.__strata)
  end
  return table.concat(out, "\n")
end
'''


def parse(dump):
    els = []
    for line in dump.splitlines():
        p = line.split("\t")
        clip = [float(v) for v in p.pop().split("|")]
        e = {"k": p[0], "lv": float(p[1]), "layer": int(float(p[2])), "sub": float(p[3]), "n": int(float(p[4])),
             "l": float(p[5]), "r": float(p[6]), "t": float(p[7]), "b": float(p[8]), "clip": clip}
        if p[0] == "T":
            e.update(file=p[9], alpha=float(p[10]), rgb=(float(p[11]), float(p[12]), float(p[13])),
                     coord=[float(v) for v in p[14].split(",") if v], desat=p[15] == "1", blend=p[16],
                     grad=p[17].split(",") if len(p) > 17 and p[17] else None)
        else:
            e.update(text=p[9].replace("\x01", "\n"), alpha=float(p[10]), rgb=(float(p[11]), float(p[12]), float(p[13])),
                     font=p[14], size=float(p[15]), jh=p[16], jv=p[17], wrap=p[18] == "1", fobj=p[19],
                     fixed=len(p) > 20 and p[20] == "1")
        els.append(e)
    return els


def gradient(src, g, w, h, alpha):
    """A texture coloured by a run from one colour to another (SetGradient): left to right, or bottom to top."""
    o = g[0]
    a, b = [float(v) for v in g[1:5]], [float(v) for v in g[5:9]]
    n = h if o == "VERTICAL" else w
    ramp = Image.new("RGBA", (1, n) if o == "VERTICAL" else (n, 1))
    for i in range(n):
        f = i / max(1, n - 1)
        if o == "VERTICAL":
            f = 1 - f   # (from the bottom up)
        c = [a[k] + (b[k] - a[k]) * f for k in range(4)]
        ramp.putpixel((0, i) if o == "VERTICAL" else (i, 0), tuple(int(255 * max(0, min(1, v))) for v in c[:3]) + (int(255 * max(0, min(1, c[3] * alpha))),))
    ramp = ramp.resize((w, h))
    if src is None:
        return ramp
    return ImageChops.multiply(src.resize((w, h), Image.LANCZOS), ramp)


def game_texture(low):
    """The game's own few textures WatchX draws with, made to look like them."""
    if low.endswith("ui-statusbar"):
        im = Image.new("RGBA", (64, 16))
        for y in range(16):
            v = 1.0 - 0.28 * (y / 15) + (0.12 if y < 3 else 0)
            for x in range(64):
                im.putpixel((x, y), (int(255 * min(1, v)),) * 3 + (255,))
        return im
    coin = {"ui-goldicon": (255, 209, 0), "ui-silvericon": (215, 215, 222), "ui-coppericon": (237, 165, 95)}
    for k, c in coin.items():
        if low.endswith(k):
            im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            d = ImageDraw.Draw(im)
            d.ellipse((6, 6, 58, 58), fill=tuple(int(v * 0.62) for v in c) + (255,))
            d.ellipse((10, 8, 56, 54), fill=c + (255,))
            d.ellipse((20, 16, 36, 30), fill=tuple(min(255, int(v * 1.2 + 40)) for v in c) + (255,))
            return im
    if low.endswith("ui-castingbar-spark"):
        im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        for x in range(32):
            d = abs(x - 15.5) / 6
            a = max(0, 1 - d * d)
            for y in range(4, 28):
                im.putpixel((x, y), (255, 255, 255, int(255 * a)))
        return im
    return None


# ---------------------------------------------------------------- textures
_tex = {}
MISSING = set()


def wowhead(name):
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, name + ".jpg")
    if not os.path.exists(path):
        try:
            data = urllib.request.urlopen("https://wow.zamimg.com/images/wow/icons/large/%s.jpg" % name, timeout=10).read()
            open(path, "wb").write(data)
        except Exception:
            open(path, "wb").write(b"")
    if os.path.getsize(path) == 0:
        return None
    return Image.open(path).convert("RGBA")


def poi_icons():
    """The game's map icons (Arathi Basin's bases …): from wago.tools once, kept in the cache."""
    path = os.path.join(CACHE, "poiicons.png")
    if not os.path.exists(path):
        try:
            os.makedirs(CACHE, exist_ok=True)
            req = urllib.request.Request("https://wago.tools/api/casc/136441?download", headers={"User-Agent": "Mozilla/5.0"})
            Image.open(io.BytesIO(urllib.request.urlopen(req, timeout=20).read())).convert("RGBA").save(path)
        except Exception:
            return None
    return Image.open(path).convert("RGBA")


def texture(file):
    """The picture for a texture path, or None (one of the game's own this can't draw)."""
    if file in _tex:
        return _tex[file]
    im = None
    f = file.replace("\\", "/")
    low = f.lower()
    if "addons/watchx/" in low:
        rel = f[low.index("addons/watchx/") + len("addons/watchx/"):]
        for ext in ("", ".tga", ".png", ".blp"):
            p = os.path.join(ROOT, rel + ext)
            if os.path.isfile(p):
                try:
                    im = Image.open(p).convert("RGBA")
                except Exception:
                    im = None
                break
    elif low.startswith("interface/icons/"):
        im = wowhead(os.path.basename(low))
    elif low.endswith("ui-classes-circles"):
        im = class_circles()
    elif low.endswith("minimap/poiicons"):
        im = poi_icons()
    elif re.fullmatch(r"\d+", f):
        im = None
    else:
        im = game_texture(low)
    _tex[file] = im
    return im


CIRCLES = {"warrior": (0, 0), "mage": (1, 0), "rogue": (2, 0), "druid": (3, 0), "hunter": (0, 1), "shaman": (1, 1),
           "priest": (2, 1), "warlock": (3, 1), "paladin": (0, 2)}


def class_circles():
    """The game's sheet of round class icons (4 a row, 64 each), from its class icons."""
    sheet = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    mask = Image.new("L", (256, 256), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, 255, 255), fill=255)
    mask = mask.resize((62, 62), Image.LANCZOS)
    for cls, (cx, cy) in CIRCLES.items():
        ic = wowhead("classicon_" + cls)
        if ic is None:
            continue
        ic = ic.resize((62, 62), Image.LANCZOS)
        ic.putalpha(mask)
        sheet.alpha_composite(ic, (cx * 64 + 1, cy * 64 + 1))
    return sheet


def tint(im, rgb, alpha, desat=False):
    im = im.copy()
    if desat:
        g = ImageOps.grayscale(im.convert("RGB"))
        im = Image.merge("RGBA", (g, g, g, im.getchannel("A")))
    r, g, b, a = im.split()
    r = r.point(lambda v: int(v * rgb[0]))
    g = g.point(lambda v: int(v * rgb[1]))
    b = b.point(lambda v: int(v * rgb[2]))
    a = a.point(lambda v: int(v * alpha))
    return Image.merge("RGBA", (r, g, b, a))


# ---------------------------------------------------------------- text
_fonts = {}
FONTS = os.path.join(ROOT, "Media", "Fonts")


def font(path, size, bold=False):
    base = os.path.basename(path.replace("\\", "/"))
    if not base or not os.path.exists(os.path.join(FONTS, base)):
        base = "Inter-SemiBold.ttf" if bold else "Inter-Medium.ttf"
    key = (base, size)
    if key not in _fonts:
        _fonts[key] = ImageFont.truetype(os.path.join(FONTS, base), max(6, int(round(size))))
    return _fonts[key]


BLIZZ = {"normal": (1, 0.82, 0), "highlight": (1, 1, 1), "white": (1, 1, 1), "disable": (0.5, 0.5, 0.5),
         "green": (0.1, 1, 0.1), "red": (1, 0.1, 0.1)}


def base_colour(e):
    if e["rgb"][0] >= 0:
        return e["rgb"]
    name = e["fobj"].lower()
    for k, c in BLIZZ.items():
        if k in name:
            return c
    return (1, 1, 1)


def runs(text, colour):
    """A line's coloured runs: |cAARRGGBB … |r, |T…|t (an inline picture: [path, size]), the rest plain."""
    out, stack = [], [colour]
    i = 0
    while i < len(text):
        m = re.match(r"\|c([0-9a-fA-F]{8})", text[i:])
        if m:
            h = m.group(1)
            stack.append((int(h[2:4], 16) / 255, int(h[4:6], 16) / 255, int(h[6:8], 16) / 255))
            i += 10
            continue
        if text.startswith("|r", i):
            if len(stack) > 1:
                stack.pop()
            i += 2
            continue
        m = re.match(r"\|T([^|]*)\|t", text[i:])
        if m:
            parts = m.group(1).split(":")
            out.append(("T", parts[0], float(parts[1]) if len(parts) > 1 and parts[1] not in ("", "0") else 0))
            i += len(m.group(0))
            continue
        m = re.match(r"\|H[^|]*\|h|\|h", text[i:])   # a link: what it shows, no more
        if m:
            i += len(m.group(0))
            continue
        m = re.match(r"\|A([^|]*)\|a", text[i:])
        if m:
            i += len(m.group(0))
            continue
        j = i
        while j < len(text) and text[j] != "|":
            j += 1
        if j == i:
            j = i + 1
        out.append(("s", text[i:j], stack[-1]))
        i = j
    return out


def run_width(rs, f, size):
    w = 0
    for r in rs:
        w += (r[2] or size) * S if r[0] == "T" else f.getlength(r[1])
    return w


def wrap_runs(rs, f, size, width):
    """Lines of runs no wider than width (words kept whole)."""
    words = []
    for r in rs:
        if r[0] == "T":
            words.append([r])
            continue
        for piece in re.split(r"(\s+)", r[1]):
            if piece:
                words.append([("s", piece, r[2])])
    lines, cur, cw = [], [], 0
    for w in words:
        ww = run_width(w, f, size)
        if cur and cw + ww > width and not (w[0][0] == "s" and w[0][1].isspace()):
            lines.append(cur)
            cur, cw = [], 0
            if w[0][0] == "s" and w[0][1].isspace():
                continue
        cur += w
        cw += ww
    if cur:
        lines.append(cur)
    return lines


def cut_runs(rs, f, size, width):
    """The runs cut to fit width, ending in "..." (the game's way with a line too long for its box)."""
    out, w = [], 0
    dots = f.getlength("...")
    for r in rs:
        rw = run_width([r], f, size)
        if w + rw + dots <= width:
            out.append(r)
            w += rw
            continue
        if r[0] == "s":
            t = r[1]
            while t and w + f.getlength(t) + dots > width:
                t = t[:-1]
            out.append(("s", t.rstrip() + "...", r[2]))
        else:
            out.append(("s", "...", (1, 1, 1)))
        break
    return out


def draw_text(canvas, e, X, Y):
    size = e["size"]
    f = font(e["font"], size * S)
    col = base_colour(e)
    a = e["alpha"]
    box_l, box_r, box_t, box_b = X(e["l"]), X(e["r"]), Y(e["t"]), Y(e["b"])
    width = box_r - box_l
    lines = []
    for raw in e["text"].split("\n"):
        rs = runs(raw, col)
        if e["wrap"] and width > 4 and run_width(rs, f, size) > width + 1:
            lines += wrap_runs(rs, f, size, width)
        elif e["fixed"] and width > 4 and run_width(rs, f, size) > width + 2:
            lines.append(cut_runs(rs, f, size, width))
        else:
            lines.append(rs)
    lh = round(size * 1.2) * S
    total = lh * len(lines)
    if e["jv"] == "TOP":
        y = box_t
    elif e["jv"] == "BOTTOM":
        y = box_b - total
    else:
        y = (box_t + box_b) / 2 - total / 2
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for rs in lines:
        w = run_width(rs, f, size)
        if e["jh"] == "LEFT":
            x = box_l
        elif e["jh"] == "RIGHT":
            x = box_r - w
        else:
            x = (box_l + box_r) / 2 - w / 2
        for r in rs:
            if r[0] == "T":
                px = int((r[2] or size) * S)
                im = texture(r[1])
                if im:
                    canvas_paste(layer, im.resize((px, px), Image.LANCZOS), int(x), int(y + (lh - px) / 2))
                x += px
            else:
                c = tuple(int(255 * v) for v in r[2]) + (int(255 * a),)
                d.text((x, y + lh / 2), r[1], font=f, fill=c, anchor="lm")
                x += f.getlength(r[1])
        y += lh
    return layer


def canvas_paste(canvas, im, x, y):
    sx, sy = max(0, -x), max(0, -y)
    if sx >= im.size[0] or sy >= im.size[1] or x >= canvas.size[0] or y >= canvas.size[1]:
        return
    canvas.alpha_composite(im, (max(0, x), max(0, y)), (sx, sy))


# ---------------------------------------------------------------- a scene
def render(els, pad=24, bg=None, crop=None):
    if not els:
        return None
    vis = [e for e in els if e["r"] > e["l"] and e["t"] > e["b"]]
    if crop:
        l0, r0, t0, b0 = crop
    else:
        l0 = min(e["l"] for e in vis); r0 = max(e["r"] for e in vis)
        t0 = max(e["t"] for e in vis); b0 = min(e["b"] for e in vis)
    W, H = int((r0 - l0 + 2 * pad) * S), int((t0 - b0 + 2 * pad) * S)
    X = lambda x: (x - l0 + pad) * S
    Y = lambda y: (t0 - y + pad) * S
    canvas = backdrop(W, H) if bg is None else bg.resize((W, H))
    for e in sorted(els, key=lambda e: (e["lv"], e["layer"], e["sub"], e["n"])):
        c = e["clip"]
        cl, cr, ct, cb = max(e["l"], c[0]), min(e["r"], c[1]), min(e["t"], c[2]), max(e["b"], c[3])
        if e["k"] == "T":
            if cr <= cl or ct <= cb or e["alpha"] <= 0.01:
                continue
            x0, y0, x1, y1 = X(e["l"]), Y(e["t"]), X(e["r"]), Y(e["b"])
            w, h = max(1, int(round(x1 - x0))), max(1, int(round(y1 - y0)))
            if e["grad"]:
                src = None if e["file"] == "COLOR" or e["file"].lower().endswith("white8x8") else texture(e["file"])
                im = gradient(src, e["grad"], w, h, e["alpha"])
            elif e["file"] in ("COLOR",) or e["file"].lower().endswith("white8x8"):
                im = Image.new("RGBA", (w, h), tuple(int(255 * v) for v in e["rgb"]) + (int(255 * e["alpha"]),))
            else:
                src = texture(e["file"])
                if src is None:
                    MISSING.add(e["file"])
                    continue
                co = e["coord"]
                if len(co) == 4:
                    sw, sh = src.size
                    box = (int(co[0] * sw), int(co[2] * sh), int(round(co[1] * sw)), int(round(co[3] * sh)))
                    flipx, flipy = box[2] < box[0], box[3] < box[1]
                    box = (min(box[0], box[2]), min(box[1], box[3]), max(box[0], box[2]), max(box[1], box[3]))
                    if box[2] - box[0] >= 1 and box[3] - box[1] >= 1:
                        src = src.crop(box)
                        if flipx: src = ImageOps.mirror(src)
                        if flipy: src = ImageOps.flip(src)
                im = tint(src.resize((w, h), Image.LANCZOS), e["rgb"], e["alpha"], e["desat"])
            if e["blend"] == "ADD":
                im = add_glow(im)
            # clipped by a scroll frame
            if (cl, cr, ct, cb) != (e["l"], e["r"], e["t"], e["b"]):
                mask = Image.new("L", im.size, 0)
                ImageDraw.Draw(mask).rectangle((X(cl) - x0, Y(ct) - y0, X(cr) - x0, Y(cb) - y0), fill=255)
                im.putalpha(Image.composite(im.getchannel("A"), Image.new("L", im.size, 0), mask))
            canvas_paste(canvas, im, int(round(x0)), int(round(y0)))
        else:
            if cr <= cl or ct <= cb:
                continue
            layer = draw_text(canvas, e, X, Y)
            if (cl, cr, ct, cb) != (e["l"], e["r"], e["t"], e["b"]) or True:
                mask = Image.new("L", canvas.size, 0)
                ImageDraw.Draw(mask).rectangle((X(cl) - 2, Y(ct) - 2, X(cr) + 2, Y(cb) + 2), fill=255) if (cl, cr, ct, cb) != (e["l"], e["r"], e["t"], e["b"]) else ImageDraw.Draw(mask).rectangle((0, 0) + canvas.size, fill=255)
                layer.putalpha(Image.composite(layer.getchannel("A"), Image.new("L", canvas.size, 0), mask))
            canvas.alpha_composite(layer)
    return canvas


def add_glow(im):
    return im


def backdrop(W, H):
    """A dim, blurred evening in the game behind the windows (no game art): a dark sky to a dark ground, soft lights."""
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / max(1, H - 1)
        c = tuple(int(a + (b - a) * t) for a, b in zip((30, 34, 40), (14, 15, 16)))
        d.line((0, y, W, y), fill=c)
    glow = Image.new("RGB", (W, H), (0, 0, 0))
    g = ImageDraw.Draw(glow)
    for (fx, fy, fr, col) in ((0.18, 0.25, 0.30, (70, 60, 40)), (0.82, 0.70, 0.35, (40, 55, 70)), (0.55, 0.10, 0.22, (50, 50, 55))):
        r = fr * max(W, H)
        g.ellipse((fx * W - r, fy * H - r, fx * W + r, fy * H + r), fill=col)
    glow = glow.filter(ImageFilter.GaussianBlur(max(W, H) / 10))
    im = Image.blend(im, Image.eval(glow, lambda v: v), 0.35)
    return im.convert("RGBA")


# ---------------------------------------------------------------- scenes
VERSION = re.search(r"^## Version: *(\S+)", open(os.path.join(ROOT, "WatchX.toc")).read(), re.M).group(1)


def width_table():
    """Lua: each Inter font's letter widths (at size 1000), so the harness lays text out by the real font from the
    start (the settings are built at login). Kerning is left out."""
    chars = [chr(c) for c in range(32, 127)] + list("’‘“”…•·×–—»«é")
    rows = []
    for base in ("Inter-Regular.ttf", "Inter-Medium.ttf", "Inter-SemiBold.ttf", "Inter-Bold.ttf"):
        f = ImageFont.truetype(os.path.join(FONTS, base), 1000)
        cells = ",".join("[%d]=%d" % (ord(c), round(f.getlength(c))) for c in chars)
        rows.append('["%s"]={%s}' % (base, cells))
    return "INTERW={" + ",".join(rows) + "}"


# the harness lays text out by the real font's widths, as the game does (it only guesses otherwise: 0.55 of the size)
REAL_WIDTHS = width_table() + r'''
local function pathOf(f)
  local o = f.__fobj or f.__nfont
  if type(o) == "string" then o = _G[o] or o end
  return f.__fpath or (type(o) == "table" and o.__fpath) or ""
end
function LINEW(f, line)
  local base = tostring(pathOf(f)):match("([^\\/]+)$") or ""
  local t = INTERW[base] or INTERW["Inter-Medium.ttf"]
  local n = 0
  for ch in line:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
    local code = ch:byte(1)
    if #ch > 1 then
      local b1, b2, b3 = ch:byte(1, 3)
      if #ch == 2 then code = (b1 - 192) * 64 + (b2 - 128) elseif #ch == 3 then code = ((b1 - 224) * 64 + (b2 - 128)) * 64 + (b3 - 128) end
    end
    n = n + (t[code] or 600)
  end
  return n * FSIZE(f) / 1000
end
'''


# where a frame is, asked by WatchX itself (the harness answers 100, 500 … for every frame otherwise)
WHERE = r'''
function methods:SetWidth(w) self.__w = w; self.__wset = (tonumber(w) or 0) > 0 end
local function R(self) RC = {} return RECT(self) end
function methods:GetLeft() local l = R(self) return l end
function methods:GetRight() local _, r = R(self) return r end
function methods:GetTop() local _, _, t = R(self) return t end
function methods:GetBottom() local _, _, _, b = R(self) return b end
function methods:GetCenter() local l, r, t, b = R(self) if l then return (l + r) / 2, (t + b) / 2 end end
function methods:GetRect() local l, r, t, b = R(self) if l then return l, b, r - l, t - b end end
function methods:GetWidth() if self.__wset or self.__kind ~= "FontString" then local l, r = R(self) if l and (self.__points and #self.__points > 1) then return r - l end end return self.__w or 0 end
'''


def start(extra=""):
    lua, ex, ev = load(LC.STUBS + MORE + REAL_WIDTHS + LC.PLACE + WHERE + extra)
    ex(DUMP2)
    ex('C_AddOns.GetAddOnMetadata = function(a, k) if k == "Version" then return "%s" end return "" end; '
       'GetAddOnMetadata = C_AddOns.GetAddOnMetadata' % VERSION)
    return lua, ex, ev


def shot(ev, roots, name, frame=None, **kw):
    dump = ev('DUMP2({ %s })' % roots)
    els = parse(str(dump or ""))
    if frame and "crop" not in kw:   # the picture is that frame's box (what's scrolled out of it isn't counted)
        r = ev('(function() RC = {} local l, r, t, b = RECT(%s) return l and (l .. "," .. r .. "," .. t .. "," .. b) or "" end)()' % frame)
        if r:
            kw["crop"] = tuple(float(v) for v in str(r).split(","))
    im = render(els, **kw)
    if im is None:
        print("? %s: nothing to draw" % name)
        return
    if MISSING:
        print("  (not drawn: %s)" % ", ".join(sorted(MISSING))[:600])
        MISSING.clear()
    os.makedirs(OUT, exist_ok=True)
    im.convert("RGB").save(os.path.join(OUT, name + ".png"), optimize=True)
    print("%-14s %dx%d" % (name, im.size[0], im.size[1]))


def scene_settings():
    lua, ex, ev = start()
    ex('NS.OpenSettings(); tick(0.3, 0.1); NS.OpenWindow("main"); tick(0.3, 0.1)')
    shot(ev, "WatchXSettings", "settings", frame="WatchXSettings")


# made-up players (Forever has surnames): name, class, level, and what they're up to
PLAYERS = r'''
function PLAYERS(list)
  local now = time()
  for i, x in ipairs(list) do
    local key = x[1]:gsub(" ", "-")
    local e = { key = key, name = x[1], first = x[1]:match("^%S+"), class = x[2], level = x[3], firstSeen = now - i * 40,
      last = x.gone and (now - x.gone) or (now - i), guild = x.guild, kos = x.kos or nil }
    if x.stealth then e.stealth, e.stealthHow = now - 2, "Stealth" end
    if x.target then e.targetingMe = now - 1 end
    NS.nearby[key] = e
    local r = NS.EnemyRecord(key, x[1])
    r.class, r.level, r.guild = x[2], x[3], x.guild
    if x.kos then r.kos = true end
    if x.wanted then r.wanted = { copper = x.wanted * 10000, by = x.by or "Brannoc", t = now - 3600 } end
    if x.healer then NS.roles[key] = { role = "healer", how = x.healer, at = now } end
  end
end
'''


def scene_enemies():
    lua, ex, ev = start()
    ex(PLAYERS)
    ex(r'''
NS.db.nearby = true; NS.db.show = true; NS.db.bounties = true; NS.db.warnDock = true; NS.db.nearbyWidth = 300
PLAYERS({
  { "Vexmora Ashgrave", "ROGUE", 60, kos = true, stealth = true },
  { "Thrandok Ironjaw", "WARRIOR", 60, guild = "Iron Vanguard", target = true, wanted = 25 },
  { "Kaelith Dawnmere", "MAGE", 59 },
  { "Sylvessa Moonbrook", "DRUID", 60, healer = "Rejuvenation" },
  { "Orlen Graves", "PRIEST", 58, healer = "Flash Heal" },
  { "Morkuth Vane", "WARLOCK", 57, gone = 150 },
})
NS.RefreshUI(); tick(0.3, 0.1)
NS.ShowStealthToast(NS.nearby["Vexmora-Ashgrave"], "kos"); tick(0.2, 0.1)
''')
    shot(ev, "WatchXMini, WatchXNearby, WatchXStealthToast", "enemies")


def scene_wizard():
    lua, ex, ev = start()
    ex('NS.ShowWizard(1); tick(0.3, 0.1)')
    shot(ev, "WatchXWizard", "guide", frame="WatchXWizard")


def item_names():
    """Lua: the PvP gear's names. The game gives them (WatchX keeps only IDs): here they're read from another addon's
    data if it's installed next to WatchX, for the pictures only."""
    p = os.path.join(os.path.dirname(ROOT.rstrip("/")), "ForeverDungeonJournal", "Data", "PvPRewards.lua")
    game = "/Applications/World of Warcraft/_forever_/Interface/AddOns/ForeverDungeonJournal/Data/PvPRewards.lua"
    src = open(p if os.path.exists(p) else game, encoding="utf-8").read() if (os.path.exists(p) or os.path.exists(game)) else ""
    pairs = re.findall(r'\[(\d+)\]\s*=\s*"([^"]+)"', src)
    body = ",".join('[%s]="%s"' % (i, n.replace('"', "")) for i, n in pairs)
    return ("NAMES = {%s}\n" % body) + r'''
local oN, oI = C_Item.GetItemNameByID, GetItemInfo
C_Item.GetItemNameByID = function(id) return NAMES[tonumber(id)] or oN(id) end
GetItemInfo = function(id) local n = NAMES[tonumber(id)] if n then return n, "|cff0070dd|Hitem:" .. id .. "|h[" .. n .. "]|h|r", 3 end return oI(id) end
'''


PLANNER = r'''
function UnitLevel() return 60 end
function UnitClass() return "Rogue", "ROGUE" end
function UnitFactionGroup() return "Alliance" end
C_CurrencyInfo = { GetCurrencyInfo = function(id) if id == 1792 then return { quantity = 14820, maxQuantity = 25000, iconFileID = 463450 } end end }
C_MajorFactions = { GetMajorFactionProgressionInfo = function(id) if id == 2800 then return { renownLevel = 7, renownReputationEarned = 950, renownLevelThreshold = 1800 } end end }
COUNTS = { [20558] = 12, [20559] = 10, [20560] = 3, [274895] = 6, [272706] = 1, [272708] = 1, [272710] = 1, [274445] = 1, [272698] = 1 }
C_Item.GetItemCount = function(id) return COUNTS[id] or 0 end
GetItemCount = C_Item.GetItemCount
'''


def scene_planner():
    lua, ex, ev = start(PLANNER + item_names())
    ex(r'''
local P = NS.Plan
P.SetWeek(6)
local st = P.Store()
st.games = {}
for i = 1, 20 do st.games[i] = { t = 0, secs = 1080, honor = 1150, rp = 420, marks = i <= 11 and 3 or 1, won = i <= 11 } end
NS.TogglePlanner(); tick(0.3, 0.1)
''')
    shot(ev, "WatchXPlanner", "planner", frame="WatchXPlanner")


BAR_COLS = [
    # (left x, top y, frames top to bottom): the screen is 1920 x 1080, y counts up from the bottom
    (300, 900, ["WatchXEnemyCds", "WatchXCastBar", "WatchXSwing", "WatchXShield", "WatchXResources", "WatchXRange"]),
    (700, 900, ["WatchXKillingBlow", "WatchXDispels"]),
]
BAR_ROW = [(760, 640, ["WatchXCdPulse", "WatchXLowHP"])]


def scene_bars():
    lua, ex, ev = start()
    ex(r"""
UnitClass = function(u) return "Rogue", "ROGUE" end
NS.db.castBar, NS.db.swingTimer, NS.db.shieldBar, NS.db.resBar = true, true, true, true
NS.db.rangeOn, NS.db.lowHp, NS.db.flowOn, NS.db.procs = true, true, true, true
NS.db.wizardSeen = true; if WatchXWizard then WatchXWizard:Hide() end
NS.RefreshUI(); tick(0.3, 0.1)
NS.StartMove(); tick(0.5, 0.1)
for _, f in ipairs(FRAMES) do
  if f.__name and f.__parent == UIParent and (f.__name:find("Label$") or f.__name == "WatchXGrid" or f.__name == "WatchXLockBar") then f:Hide() end
end
function STACK(x, y, names, across)
  for _, n in ipairs(names) do
    local f = _G[n]
    if f then
      f:ClearAllPoints(); f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
      if across then x = x + (f.__w or 0) + 24 else y = y - (f.__h or 0) - 22 end
    end
  end
end
""")
    roots = []
    for x, y, names in BAR_COLS:
        ex('STACK(%d, %d, {%s})' % (x, y, ",".join('"%s"' % n for n in names)))
        roots += names
    for x, y, names in BAR_ROW:
        ex('STACK(%d, %d, {%s}, true)' % (x, y, ",".join('"%s"' % n for n in names)))
        roots += names
    shot(ev, ",".join(roots), "bars", crop=(270, 1110, 930, 520))


# made-up enemies in the list you keep: name, class, level, guild, and what you know of them
HISTORY = r"""
local now = time()
local E = NS.db.enemies
local function P(name, class, lvl, guild, t)
  local key = name:gsub(" ", "-")
  E[key] = { name = name, class = class, level = lvl, guild = guild, seen = t.seen or 3, lastSeen = now - (t.ago or 600),
    zone = t.zone, kills = t.kills or 0, deaths = t.deaths or 0, kos = t.kos, kosT = t.kos and now - 86400 * 3 or nil,
    kosFrom = t.from, note = t.note, wanted = t.wanted, firstSeen = now - 86400 * 9 }
end
P("Vexmora Ashgrave", "ROGUE", 60, "Crimson Oath", { kos = true, kills = 4, deaths = 7, seen = 23, ago = 120, zone = "Tarren Mill", note = "camps the flight master" })
P("Thrandok Ironjaw", "WARRIOR", 60, "Crimson Oath", { kills = 2, deaths = 3, seen = 14, ago = 900, zone = "Hillsbrad Foothills",
  wanted = { copper = 500000, by = "Arnhild-Stone", t = now - 7200, note = "ganked our healer" } })
P("Kaelith Dawnmere", "MAGE", 59, "Night Wardens", { kills = 6, deaths = 1, seen = 11, ago = 1800, zone = "Alterac Mountains" })
P("Sylvessa Moonbrook", "DRUID", 60, "Night Wardens", { seen = 9, ago = 3600, zone = "Ashenvale", kos = true, from = "Arnhild-Stone" })
P("Orlen Graves", "PRIEST", 58, nil, { kills = 1, seen = 4, ago = 7200, zone = "Arathi Highlands" })
P("Morkuth Vane", "WARLOCK", 57, "Ironbark", { kills = 3, deaths = 2, seen = 8, ago = 86400, zone = "Stranglethorn Vale", note = "fears into guards" })
P("Brenna Coldhollow", "HUNTER", 60, "Ironbark", { deaths = 2, seen = 6, ago = 86400 * 2, zone = "Searing Gorge" })
P("Dagmar Fellstone", "PALADIN", 55, nil, { kills = 2, seen = 3, ago = 86400 * 3, zone = "Badlands" })
P("Ysolde Brightwater", "SHAMAN", 60, "Crimson Oath", { kills = 1, deaths = 1, seen = 5, ago = 86400 * 4, zone = "Tarren Mill" })
P("Corvin Blackmoor", "ROGUE", 52, nil, { deaths = 1, seen = 2, ago = 86400 * 6, zone = "Duskwood" })
"""


def scene_history():
    lua, ex, ev = start()
    ex(HISTORY)
    ex('NS.ShowHistory("all"); tick(0.3, 0.1)')
    shot(ev, "WatchXHistory", "history", frame="WatchXHistory")


CHAT = r"""
GetPlayerInfoByGUID = function(g)
  local P = { ["Player-1-01"] = { "Priest", "PRIEST", "Elowen", "Brightleaf" }, ["Player-1-02"] = { "Warrior", "WARRIOR", "Bram", "Stone" },
    ["Player-1-03"] = { "Druid", "DRUID", "Ane", "Lys" }, ["Player-1-04"] = { "Mage", "MAGE", "Tamsin", "Reed" } }
  local x = P[g] if x then return x[1], x[2], "Human", "Human", 3, x[3], x[4] end
end
FRIENDS = { { name = "Tamsin-Reed", connected = true, className = "Mage", level = 60, area = "Ironforge" } }
C_FriendList = { GetNumFriends = function() return #FRIENDS end, GetFriendInfoByIndex = function(i) return FRIENDS[i] end, ShowFriends = function() end }
GetGuildInfo = function(u) return "Night Watch" end
IsInGuild = function() return true end
ROSTER = {
  { "Bram-Stone", "Officer", 1, 60, "Warrior", "Blackrock Depths", "", "", true, 0, "WARRIOR" },
  { "Elowen-Brightleaf", "Member", 4, 60, "Priest", "Searing Gorge", "", "", true, 0, "PRIEST" },
  { "Ane-Lys", "Member", 4, 42, "Druid", "Ashenvale", "", "", true, 1, "DRUID" },
  { "Old-Timer", "Member", 4, 60, "Mage", "Stormwind", "", "", false, 0, "MAGE" },
}
GetNumGuildMembers = function() return #ROSTER, 3 end
GetGuildRosterInfo = function(i) local r = ROSTER[i] if r then return unpack(r) end end
C_GuildInfo = { GuildRoster = function() end }
BNGetNumFriends = function() return 0 end
function UnitName(u) if u == "player" then return "Tovald", "Brann" end return nil end
methods.AddMessage = function(self, m) self.__msgs = self.__msgs or {}; self.__msgs[#self.__msgs + 1] = tostring(m) end
local oClear = methods.Clear
methods.Clear = function(self) if oClear then oClear(self) end self.__msgs = {} end
"""


def scene_chat():
    lua, ex, ev = start(CHAT)
    ex(r"""
NOW = os.time({ year = 2026, month = 12, day = 14, hour = 21, min = 30 })
local T = NOW - 1500
time = function(t) if type(t) == "table" then return os.time(t) end return T end
date = function(fmt, t) return os.date(fmt, t or T) end
UnitLevel = function() return 60 end
local function at(m) T = NOW - m * 60 end
local W = NS.Whispers
at(25); fire("CHAT_MSG_GUILD", "anyone up for Tarren Mill tonight?", "Bram-Stone", "", "", "Bram-Stone", "", 0, 0, "", 0, 1, "Player-1-02")
at(24); fire("CHAT_MSG_GUILD", "count me in :)", "Ane-Lys", "", "", "Ane-Lys", "", 0, 0, "", 0, 2, "Player-1-03")
at(16); fire("CHAT_MSG_WHISPER", "hey! are you still on your priest or the rogue tonight?", "Elowen-Brightleaf", "", "", "Elowen-Brightleaf", "", 0, 0, "", 0, 11, "Player-1-01")
at(15); fire("CHAT_MSG_WHISPER_INFORM", "rogue, levelling in Searing Gorge", "Elowen-Brightleaf", "", "", "Elowen-Brightleaf", "", 0, 0, "", 0, 12, "Player-1-01")
at(14); fire("CHAT_MSG_WHISPER", "nice, I'm just up the road at Thorium Point", "Elowen-Brightleaf", "", "", "Elowen-Brightleaf", "", 0, 0, "", 0, 13, "Player-1-01")
at(9); fire("CHAT_MSG_WHISPER", "Tamsin here, got your mail, thanks!", "Tamsin-Reed", "", "", "Tamsin-Reed", "", 0, 0, "", 0, 3, "Player-1-04")
at(6); fire("CHAT_MSG_WHISPER", "LF one more healer for BRD?", "Elowen-Brightleaf", "", "", "Elowen-Brightleaf", "", 0, 0, "", 0, 4, "Player-1-01")
at(5); fire("CHAT_MSG_WHISPER_INFORM", "sure, on my way", "Elowen-Brightleaf", "", "", "Elowen-Brightleaf", "", 0, 0, "", 0, 5, "Player-1-01")
at(4); fire("CHAT_MSG_WHISPER", "great, see you at the gate in 5? :)", "Elowen-Brightleaf", "", "", "Elowen-Brightleaf", "", 0, 0, "", 0, 6, "Player-1-01")
at(3); fire("CHAT_MSG_WHISPER_INFORM", "yes! bringing food and water", "Elowen-Brightleaf", "", "", "Elowen-Brightleaf", "", 0, 0, "", 0, 7, "Player-1-01")
at(1); fire("CHAT_MSG_WHISPER", "watch out, a Crimson Oath rogue is camping the gate", "Bram-Stone", "", "", "Bram-Stone", "", 0, 0, "", 0, 8, "Player-1-02")
T = NOW
tick(1, 0.2)
W.Open("Elowen-Brightleaf"); tick(0.5, 0.1)
""")
    shot(ev, "WatchXWhispers", "chat", frame="WatchXWhispers")


SCENES = {"settings": scene_settings, "enemies": scene_enemies, "guide": scene_wizard,
          "planner": scene_planner, "bars": scene_bars,
          "history": scene_history, "chat": scene_chat}

if __name__ == "__main__":
    want = sys.argv[1:] or list(SCENES)
    for k in want:
        SCENES[k]()
