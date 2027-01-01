#!/usr/bin/env python3
# The tests' checks on the source text itself, without Lua: every  "words" in ui  /  "words" not in src  and
# src.count("words") == N  in tests/*_test.py, looked up in the file that variable was read from. Many tests pin
# exact lines of the code this way, and a tidy-up that moves or rewords one turns GitHub red with nothing broken.
# This finds those before an upload, on a machine with no lupa:  python3 tools/source_checks.py
# It does not run the tests: what they do in the game's stub world still only shows on GitHub. A check inside an
# "if" it can't follow may be named here wrongly (a line with "or" is left out): read it before changing anything.
import glob, os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
os.chdir(os.path.join(ROOT, "tests"))

def ui_parts():
    m = re.search(r"^UI_PARTS\s*=\s*\[(.*?)\]", open("harness.py", encoding="utf-8").read(), re.M | re.S)
    return re.findall(r'["\']([\w./]+)["\']', m.group(1)) if m else ["UI.lua"]

def read(name):
    for p in (name, os.path.join("..", name.replace("../", ""))):
        if os.path.isfile(p):
            return open(p, encoding="utf-8").read()
    return None

def unescape(s):
    return re.sub(r"\\(.)", lambda m: {"n": "\n", "t": "\t"}.get(m.group(1), m.group(1)), s)

LIT = r'''(["'])((?:(?!\1)[^\\\n]|\\.)*)\1'''
bad = 0
for f in sorted(glob.glob("*_test.py")):
    s = open(f, encoding="utf-8").read()
    texts = {}
    for m in re.finditer(r'^(\w+)\s*=\s*open\((?:ROOT\s*\+\s*)?["\'](?:\.\./)?([\w./]+\.(?:lua|toc|xml))["\']', s, re.M):
        t = read(m.group(2))
        if t is not None: texts[m.group(1)] = t
    for m in re.finditer(r"^(\w+)\s*=\s*ui_source\(\)", s, re.M):
        texts[m.group(1)] = "\n".join(read(p) or "" for p in ui_parts())
    for v, text in texts.items():
        for m in re.finditer(LIT + r"\s+(not\s+)?in\s+" + re.escape(v) + r"\b", s):
            lit, neg = unescape(m.group(2)), bool(m.group(3))
            line = s[s.rfind("\n", 0, m.start()) + 1:s.find("\n", m.end())]
            if " or " in line: continue   # (one of several ways to pass: not followed here)
            if (lit in text) == neg:
                bad += 1
                print("%s: %r %s %s" % (f, lit[:100], "is in" if neg else "is not in", v))
        for m in re.finditer(re.escape(v) + r"\.count\(" + LIT + r"\)\s*==\s*(\d+)", s):
            n = text.count(unescape(m.group(2)))
            if n != int(m.group(3)):
                bad += 1
                print("%s: %s.count(%r) is %d, the test wants %s" % (f, v, m.group(2)[:80], n, m.group(3)))
print("source checks that don't hold: %d" % bad)
sys.exit(1 if bad else 0)
