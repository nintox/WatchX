#!/usr/bin/env python3
"""Builds DarkList.lua – the whole game dark: each grey picture of the game's frames by its place – from a recording
made in the game (/wx dark record, then /reload: WatchXDB.darkRecord in the saved settings).

    python3 tools/make_darklist.py "<WoW>/_forever_/WTF/Account/<account>/SavedVariables/WatchX.lua"
    python3 tools/make_darklist.py            (no recording: the list again from the one kept)

Every recording is kept in tools/darkrecord.txt (a line each: grey or watch, a tab, its place) and a new one added to
it – so the list only grows. The game drops a recording from its saved settings a week after it stopped (big: read at
each login, written at each /reload): run this within the week.

A place: a frame with a name, then keys ("PlayerFrame.PlayerFrameContainer.FrameTexture"), a picture by its place
among its frame's pictures ("#3") or a frame among its frame's frames ("@2"). Written as a tree, each root once:
  L["PlayerFrame"] = { PlayerFrameContainer = { FrameTexture = 1 } }   ("#3" -> [-3], "@2" -> [2])
What keeps its colour by DarkGame.lua's own rules (a name: an icon, a ready check …; a frame of a glow, an autocast
…) is left out, so the list and the rules agree.
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def lua_list(src, name):
    m = re.search(r"local %s = \{(.*?)\}" % name, src, re.S)
    return re.findall(r'"((?:[^"\\]|\\.)*)"', m.group(1))


def lua_pat(p):
    # the few Lua pattern bits the lists use: ^, %s, %-, %.
    out, i = "", 0
    while i < len(p):
        c = p[i]
        if c == "%" and i + 1 < len(p):
            n = p[i + 1]
            out += r"\s" if n == "s" else re.escape(n)
            i += 2
            continue
        out += c if c == "^" else re.escape(c)
        i += 1
    return re.compile(out)


KEPT = os.path.join(ROOT, "tools", "darkrecord.txt")


def load_kept():
    rec = {}
    if os.path.exists(KEPT):
        for line in open(KEPT, encoding="utf-8").read().splitlines():
            kind, _, path = line.partition("\t")
            if path and kind in ("grey", "watch"):
                rec[path] = kind
    return rec


def add(rec, path, kind):
    if rec.get(path) != "grey":   # (as in the game: grey wins)
        rec[path] = kind


def main(sv_path=None):
    dark = open(os.path.join(ROOT, "DarkGame.lua"), encoding="utf-8").read()
    name_keep = [lua_pat(w) for w in lua_list(dark, "NAME_KEEP")]
    frame_keep = [lua_pat(w) for w in lua_list(dark, "FRAME_KEEP")]

    kept = load_kept()
    before = len(kept)
    if sv_path:
        sv = open(sv_path, encoding="utf-8", errors="replace").read()
        i = sv.find('["darkRecord"] = {')
        if i < 0:
            raise SystemExit("no recording in " + sv_path + " – /wx dark record in the game, then /reload")
        j = sv.find("\n}", i)
        for path, kind in re.findall(r'\["((?:[^"\\]|\\.)*)"\] = "(grey|watch)"', sv[i:j]):
            add(kept, path, kind)
        open(KEPT, "w", encoding="utf-8").write("".join("%s\t%s\n" % (kept[p], p) for p in sorted(kept)))
        print("kept: %d before · %d now (tools/darkrecord.txt)" % (before, len(kept)))
    elif not kept:
        raise SystemExit(__doc__)
    rec = sorted(kept.items())

    def kept(seg, words):
        s = seg.lower() + " "
        return any(w.search(s) for w in words)

    tree, dropped, taken = {}, 0, 0
    for path, _kind in rec:
        parts = re.findall(r"([.#@]?)([^.#@]+)", path)
        if not parts or parts[0][0] != "":
            continue
        names = [p for _, p in parts]
        # a frame of a glow, an autocast … (gone into by no search) – or a picture whose name keeps its colour
        frames = [p for sep, p in parts[:-1] if not p.isdigit()]
        last_sep, last = parts[-1]
        if any(kept(f, frame_keep) for f in frames) or (not last.isdigit() and kept(last, name_keep)) \
                or re.search(r"MicroButton#\d+$", path):
            dropped += 1
            continue
        node = tree
        for k, (sep, p) in enumerate(parts):
            key = (-int(p) if sep == "#" else int(p) if sep == "@" else p)
            leaf = k == len(parts) - 1
            if leaf:
                if key not in node:
                    node[key] = 1
            else:
                if node.get(key) == 1 or key not in node:
                    node[key] = {}
                node = node[key]
        taken += 1

    ident = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
    reserved = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil",
                "not", "or", "repeat", "return", "then", "true", "until", "while"}

    def key_s(k):
        if isinstance(k, int):
            return "[%d]" % k
        if ident.match(k) and k not in reserved:
            return k
        return '["%s"]' % k.replace("\\", "\\\\").replace('"', '\\"')

    def emit(node):
        if node == 1:
            return "1"
        items = sorted(node.items(), key=lambda kv: (isinstance(kv[0], int), str(kv[0])))
        return "{" + ",".join("%s=%s" % (key_s(k), emit(v)) for k, v in items) + "}"

    out = ["-- WatchX – The whole game dark: each grey picture of the game's frames by its place, gone to directly – no",
           "-- frame searched. Made by tools/make_darklist.py from a recording in the game (/wx dark record): %d pictures."
           % taken,
           "-- A key: the frame's own key; [-n]: its n-th picture; [n]: its n-th frame; 1: a picture.",
           "local _, ns = ...",
           "local L = {}"]
    for root in sorted(tree):
        out.append("L%s=%s" % (('["%s"]' % root) if not ident.match(root) else "." + root, emit(tree[root])))
    out.append("ns.DARK_LIST = L")
    open(os.path.join(ROOT, "DarkList.lua"), "w", encoding="utf-8").write("\n".join(out) + "\n")
    print("%d recorded · %d taken · %d left out (keep their colour) · %d roots" % (len(rec), taken, dropped, len(tree)))


if __name__ == "__main__":
    if len(sys.argv) > 2:
        raise SystemExit(__doc__)
    main(sys.argv[1] if len(sys.argv) == 2 else None)
