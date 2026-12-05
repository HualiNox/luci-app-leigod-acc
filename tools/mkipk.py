#!/usr/bin/env python3
"""Build a standalone luci-app-leigod-acc .ipk without the OpenWrt SDK.

Everything in this package is architecture-neutral (LuCI JS view, rpcd/shell
scripts, translations and QR images); the official acc-gw.router bundle is
downloaded on first start. Hence a single _all.ipk covers every supported
router architecture (x86_64, aarch64, arm, mipsel).

Usage: tools/mkipk.py [output.ipk]
"""

import gzip
import io
import os
import sys
import tarfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import po2lmo

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "luci-app-leigod-acc")
PKG = "luci-app-leigod-acc"
ARCH = "all"
MTIME = 0  # reproducible

argv = sys.argv[1:]
if "--arch" in argv:
    i = argv.index("--arch")
    if argv[i + 1] != "all":
        sys.exit(
            "luci-app-leigod-acc ships a single architecture-neutral 'all' package"
        )
    del argv[i : i + 2]
OUT_ARG = argv[0] if argv else None


def read_makefile(key, default=None):
    """Single source of truth for version and dependencies."""
    mk = open(os.path.join(SRC, "Makefile"), encoding="utf-8").read()
    for raw in mk.splitlines():
        if raw.startswith(key + ":="):
            return raw.split(":=", 1)[1].strip()
    if default is None:
        sys.exit("could not find %s in the Makefile" % key)
    return default


def read_depends():
    line = read_makefile("LUCI_DEPENDS")
    deps = [d.lstrip("+") for d in line.split() if d.strip()]
    return ["libc", "luci-base"] + deps


VER = "%s-%s" % (read_makefile("PKG_VERSION"), read_makefile("PKG_RELEASE", "1"))
OUT = OUT_ARG or "%s_%s_%s.ipk" % (PKG, VER, ARCH)

# published path -> (source file relative to SRC, mode)
FILES = {
    "./etc/config/accelerator": ("root/etc/config/accelerator", 0o644),
    "./etc/init.d/acc": ("root/etc/init.d/acc", 0o755),
    "./etc/uci-defaults/45_luci-leigod": (
        "root/etc/uci-defaults/45_luci-leigod",
        0o755,
    ),
    "./usr/share/luci/menu.d/luci-app-leigod-acc.json": (
        "root/usr/share/luci/menu.d/luci-app-leigod-acc.json",
        0o644,
    ),
    "./usr/share/rpcd/acl.d/luci-app-leigod-acc.json": (
        "root/usr/share/rpcd/acl.d/luci-app-leigod-acc.json",
        0o644,
    ),
    "./usr/libexec/rpcd/luci.leigod": (
        "root/usr/libexec/rpcd/luci.leigod",
        0o755,
    ),
    "./usr/libexec/leigod/leigod-lib.sh": (
        "root/usr/libexec/leigod/leigod-lib.sh",
        0o644,
    ),
    "./usr/libexec/leigod/leigod-sync": ("root/usr/libexec/leigod/leigod-sync", 0o755),
    "./usr/libexec/leigod/leigod-sync.d/openclash.sh": (
        "root/usr/libexec/leigod/leigod-sync.d/openclash.sh",
        0o644,
    ),
    "./usr/libexec/leigod/leigod-sync.d/nikki.sh": (
        "root/usr/libexec/leigod/leigod-sync.d/nikki.sh",
        0o644,
    ),
    "./usr/libexec/leigod/leigod-sync.d/homeproxy.sh": (
        "root/usr/libexec/leigod/leigod-sync.d/homeproxy.sh",
        0o644,
    ),
    "./usr/libexec/leigod/leigod-sync.d/ssrplus.sh": (
        "root/usr/libexec/leigod/leigod-sync.d/ssrplus.sh",
        0o644,
    ),
    "./usr/libexec/leigod/leigod-sync.d/ua3f.sh": (
        "root/usr/libexec/leigod/leigod-sync.d/ua3f.sh",
        0o644,
    ),
    "./usr/libexec/leigod/leigod-detect": (
        "root/usr/libexec/leigod/leigod-detect",
        0o755,
    ),
    "./usr/libexec/leigod/leigod-watchdog": (
        "root/usr/libexec/leigod/leigod-watchdog",
        0o755,
    ),
    "./usr/libexec/leigod/leigod-pause": (
        "root/usr/libexec/leigod/leigod-pause",
        0o755,
    ),
    "./usr/libexec/leigod/leigod-route-check": (
        "root/usr/libexec/leigod/leigod-route-check",
        0o755,
    ),
    "./www/luci-static/resources/view/leigod/main.js": (
        "htdocs/luci-static/resources/view/leigod/main.js",
        0o644,
    ),
    "./www/luci-static/resources/leigod/leigod.css": (
        "htdocs/luci-static/resources/leigod/leigod.css",
        0o644,
    ),
    "./www/luci-static/resources/leigod/leigodapp.png": (
        "htdocs/luci-static/resources/leigod/leigodapp.png",
        0o644,
    ),
    "./www/luci-static/resources/leigod/leigodbind.png": (
        "htdocs/luci-static/resources/leigod/leigodbind.png",
        0o644,
    ),
}

POSTINST = """#!/bin/sh
[ -n "${IPKG_INSTROOT}" ] || {
\tchmod +x /etc/init.d/acc 2>/dev/null
\tchmod +x /usr/libexec/leigod/* 2>/dev/null
\tchmod +x /usr/libexec/rpcd/luci.leigod 2>/dev/null
\t( . /etc/uci-defaults/45_luci-leigod ) && rm -f /etc/uci-defaults/45_luci-leigod
\trm -rf /tmp/luci-indexcache* /tmp/luci-modulecache/* 2>/dev/null
\t/etc/init.d/rpcd reload >/dev/null 2>&1
\tif [ "$(uci -q get accelerator.base.enabled)" = "1" ]; then
\t\t/etc/init.d/acc enable >/dev/null 2>&1
\t\t/etc/init.d/acc start >/dev/null 2>&1
\tfi
\texit 0
}
exit 0
"""

PRERM = """#!/bin/sh
[ -n "${IPKG_INSTROOT}" ] || {
\t/etc/init.d/acc stop >/dev/null 2>&1
\t[ "$1" = "upgrade" ] || /etc/init.d/acc disable >/dev/null 2>&1
}
exit 0
"""

CONFFILES = "/etc/config/accelerator\n"


def norm(data: bytes, path: str) -> bytes:
    if path.endswith(".png"):
        return data
    return data.replace(b"\r\n", b"\n")


def add(tf, name, data, mode, typ=tarfile.REGTYPE):
    ti = tarfile.TarInfo(name)
    ti.size = len(data)
    ti.mode = mode
    ti.mtime = MTIME
    ti.uid = ti.gid = 0
    ti.uname = ti.gname = "root"
    ti.type = typ
    tf.addfile(ti, io.BytesIO(data))


def adddir(tf, name):
    ti = tarfile.TarInfo(name)
    ti.type = tarfile.DIRTYPE
    ti.mode = 0o755
    ti.mtime = MTIME
    ti.uid = ti.gid = 0
    ti.uname = ti.gname = "root"
    tf.addfile(ti)


def make_tgz(entries, dirs):
    raw = io.BytesIO()
    with tarfile.open(fileobj=raw, mode="w", format=tarfile.GNU_FORMAT) as tf:
        for d in dirs:
            adddir(tf, d)
        for name, ent in entries.items():
            add(tf, name, ent[0], ent[1])
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode="wb", mtime=MTIME) as gz:
        gz.write(raw.getvalue())
    return buf.getvalue()


entries, total = {}, 0
for dest, (rel, mode) in FILES.items():
    p = os.path.join(SRC, rel.replace("/", os.sep))
    if not os.path.exists(p):
        sys.exit("missing source file: %s" % p)
    data = norm(open(p, "rb").read(), dest)
    entries[dest] = (data, mode)
    total += len(data)

LANG_SUFFIX = {"zh_Hans": "zh-cn", "zh_Hant": "zh-tw"}
po_root = os.path.join(SRC, "po")
if os.path.isdir(po_root):
    for lang in sorted(os.listdir(po_root)):
        po = os.path.join(po_root, lang, "leigod.po")
        if not os.path.exists(po):
            continue
        suffix = LANG_SUFFIX.get(lang, lang.lower().replace("_", "-"))
        blob, count = po2lmo.build(po2lmo.parse_po(po))
        dest = "./usr/lib/lua/luci/i18n/leigod.%s.lmo" % suffix
        entries[dest] = (blob, 0o644)
        total += len(blob)
        print("  %s -> %s (%d translations)" % (lang, suffix, count))

dirs = set()
for dest in entries:
    parts = dest.split("/")[1:-1]
    for i in range(1, len(parts) + 1):
        dirs.add("./" + "/".join(parts[:i]))
data_tgz = make_tgz(entries, sorted(dirs))

control = (
    "Package: %s\n"
    "Version: %s\n"
    "Depends: %s\n"
    "Section: luci\n"
    "Category: LuCI\n"
    "Architecture: %s\n"
    "Installed-Size: %d\n"
    "Maintainer: Leigod Accelerator LuCI integration\n"
    "Description: LuCI support for Leigod Game Accelerator on OpenWrt.\n"
    " Native nftables TProxy / TUN modes on OpenWrt 22.03+/25.12 (fw4),\n"
    " scheduled pause, and cooperative coexistence with OpenClash, Nikki,\n"
    " HomeProxy, SSR+ and UA3F.\n"
) % (PKG, VER, ", ".join(read_depends()), ARCH, total)

ctl_entries = {
    "./control": (control.encode(), 0o644),
    "./postinst": (POSTINST.encode(), 0o755),
    "./prerm": (PRERM.encode(), 0o755),
    "./conffiles": (CONFFILES.encode(), 0o644),
}
ctl_tgz = make_tgz(ctl_entries, [])

outer_raw = io.BytesIO()
with tarfile.open(fileobj=outer_raw, mode="w", format=tarfile.GNU_FORMAT) as tf:
    for name, blob in (
        ("./debian-binary", b"2.0\n"),
        ("./data.tar.gz", data_tgz),
        ("./control.tar.gz", ctl_tgz),
    ):
        ti = tarfile.TarInfo(name)
        ti.size = len(blob)
        ti.mode = 0o644
        ti.mtime = MTIME
        ti.uid = ti.gid = 0
        ti.uname = ti.gname = ""
        tf.addfile(ti, io.BytesIO(blob))

with open(OUT, "wb") as f:
    with gzip.GzipFile(fileobj=f, mode="wb", mtime=MTIME) as gz:
        gz.write(outer_raw.getvalue())

print("wrote %s (%d bytes, installed-size %d)" % (OUT, os.path.getsize(OUT), total))
for d in sorted(entries):
    print("   %-58s %o" % (d, entries[d][1]))
