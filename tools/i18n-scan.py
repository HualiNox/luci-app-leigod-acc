#!/usr/bin/env python3
"""Collect every translatable string in luci-app-leigod-acc into a .pot template.

Scans LuCI JS views under htdocs/ for _('...') / _("...") calls (including
multi-line '+' string concatenation) and menu titles in root/usr/share/luci/menu.d/*.json.

Usage: tools/i18n-scan.py [output.pot]
       (default: luci-app-leigod-acc/po/templates/leigod.pot)
"""

import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PKG_DIR = os.path.join(ROOT, "luci-app-leigod-acc")
HTDOCS_DIR = os.path.join(PKG_DIR, "htdocs")
MENU_DIR = os.path.join(PKG_DIR, "root", "usr", "share", "luci", "menu.d")
OUT = (
    sys.argv[1]
    if len(sys.argv) > 1
    else os.path.join(PKG_DIR, "po", "templates", "leigod.pot")
)

# Match _('...') or _("...") with optional + concatenation
JS_STR = r"""(?:'(?:[^'\\]|\\.)*'|"(?:[^"\\]|\\.)*")"""
JS_CALL = re.compile(
    r"""(?<![A-Za-z0-9_$])_\(\s*(%s(?:\s*\+\s*%s)*)\s*(?:,|\))""" % (JS_STR, JS_STR)
)
JS_PART = re.compile(JS_STR)


def walk(root, exts):
    if not os.path.isdir(root):
        return
    for base, _dirs, files in os.walk(root):
        for f in sorted(files):
            if f.endswith(exts):
                yield os.path.join(base, f)


def js_unescape(literal):
    quote = literal[0]
    body = literal[1:-1]
    out = []
    i = 0
    while i < len(body):
        ch = body[i]
        if ch == "\\" and i + 1 < len(body):
            nxt = body[i + 1]
            if nxt == "n":
                out.append("\n")
            elif nxt == "t":
                out.append("\t")
            elif nxt == "r":
                out.append("\r")
            elif nxt in ("\\", "'", '"'):
                out.append(nxt)
            else:
                out.append("\\" + nxt)
            i += 2
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def collect():
    """Return [(string, [locations])] in the order the strings were found."""
    found = {}
    order = []

    def add(text, where):
        text = text.strip()
        if not text:
            return
        if text not in found:
            found[text] = []
            order.append(text)
        if where not in found[text]:
            found[text].append(where)

    for path in walk(MENU_DIR, (".json",)):
        rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        data = json.load(open(path, encoding="utf-8"))
        if isinstance(data, dict):
            for entry in data.values():
                if isinstance(entry, dict) and isinstance(entry.get("title"), str):
                    add(entry["title"], rel)

    for path in walk(HTDOCS_DIR, (".js",)):
        rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
        src = open(path, encoding="utf-8").read()
        for m in JS_CALL.finditer(src):
            joined = "".join(js_unescape(part) for part in JS_PART.findall(m.group(1)))
            add(joined, "%s:%d" % (rel, src.count("\n", 0, m.start()) + 1))

    return [(s, found[s]) for s in order]


def po_escape(s):
    return (
        s.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\t", "\\t")
    )


def main():
    entries = collect()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write('msgid ""\nmsgstr ""\n"Content-Type: text/plain; charset=UTF-8\\n"\n\n')
        for text, where in entries:
            for w in where:
                f.write("#: %s\n" % w)
            f.write('msgid "%s"\nmsgstr ""\n\n' % po_escape(text))
    print("wrote %s (%d strings)" % (OUT, len(entries)))


if __name__ == "__main__":
    main()
