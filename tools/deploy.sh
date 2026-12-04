#!/bin/sh
# Push luci-app-leigod-acc runtime files straight to an OpenWrt router over SSH.
#
# Usage: tools/deploy.sh [user@]host [--dry-run]
set -e

HOST="${1:-}"
if [ -z "$HOST" ]; then
	echo "usage: tools/deploy.sh user@host [--dry-run]" >&2
	exit 1
fi
DRY=0
[ "${2:-}" = "--dry-run" ] && DRY=1

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC="$ROOT/luci-app-leigod-acc"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

say() { printf '\033[1m==> %s\033[0m\n' "$*"; }

say "compiling translation catalogues"
for po in "$SRC"/po/*/leigod.po; do
	[ -f "$po" ] || continue
	lang=$(basename "$(dirname "$po")")
	case "$lang" in
		zh_Hans) suffix=zh-cn ;;
		zh_Hant) suffix=zh-tw ;;
		*)       suffix=$(echo "$lang" | tr '_' '-') ;;
	esac
	python3 "$ROOT/tools/po2lmo.py" "$po" "$TMP/leigod.$suffix.lmo"
	echo "    $lang -> leigod.$suffix.lmo"
done

say "staging files"
mkdir -p "$TMP/stage" "$TMP/stage/tmp"
cp -a "$SRC/root/." "$TMP/stage/"
# Keep the default UCI config aside so an existing router config is never overwritten,
# while fresh installations still receive the default /etc/config/accelerator.
if [ -f "$TMP/stage/etc/config/accelerator" ]; then
	mv "$TMP/stage/etc/config/accelerator" "$TMP/stage/tmp/leigod-accelerator.default"
fi
mkdir -p "$TMP/stage/usr/lib/lua/luci/controller" \
         "$TMP/stage/usr/lib/lua/luci/model/cbi" \
         "$TMP/stage/usr/lib/lua/luci/view/leigod" \
         "$TMP/stage/usr/lib/lua/luci/i18n"
cp "$SRC/luasrc/controller/leigod.lua"  "$TMP/stage/usr/lib/lua/luci/controller/"
cp "$SRC/luasrc/model/cbi/leigod.lua"   "$TMP/stage/usr/lib/lua/luci/model/cbi/"
cp "$SRC"/luasrc/view/leigod/*.htm      "$TMP/stage/usr/lib/lua/luci/view/leigod/"
cp "$TMP"/*.lmo                         "$TMP/stage/usr/lib/lua/luci/i18n/"

say "normalising line endings"
python3 - "$TMP/stage" <<'PY'
import pathlib, sys
stage = pathlib.Path(sys.argv[1])
for p in stage.rglob('*'):
    if not p.is_file():
        continue
    if p.suffix in ('.png', '.lmo'):
        continue
    data = p.read_bytes()
    if b'\r\n' in data:
        p.write_bytes(data.replace(b'\r\n', b'\n'))
PY

if [ "$DRY" = "1" ]; then
	say "dry run - would push:"
	(cd "$TMP/stage" && find . -type f | sort | sed 's/^/    /')
	exit 0
fi

say "uploading to $HOST and reloading"
python3 - "$TMP/stage" <<'PY' | ssh "$HOST" '
set -e
mkdir -p /etc/config /etc/init.d /etc/uci-defaults \
         /usr/lib/lua/luci/controller /usr/lib/lua/luci/model/cbi \
         /usr/lib/lua/luci/view/leigod /usr/lib/lua/luci/i18n \
         /usr/libexec/leigod/leigod-sync.d /www
tar -xzf - -C /
if [ ! -f /etc/config/accelerator ] && [ -f /tmp/leigod-accelerator.default ]; then
	mv /tmp/leigod-accelerator.default /etc/config/accelerator
else
	rm -f /tmp/leigod-accelerator.default
fi
chmod 755 /etc/init.d/acc /etc/uci-defaults/45_luci-leigod \
          /usr/libexec/leigod/leigod-detect \
          /usr/libexec/leigod/leigod-sync \
          /usr/libexec/leigod/leigod-watchdog \
          /usr/libexec/leigod/leigod-pause \
          /usr/libexec/leigod/leigod-route-check 2>/dev/null || true
chmod 644 /usr/libexec/leigod/leigod-lib.sh \
          /usr/libexec/leigod/leigod-sync.d/*.sh 2>/dev/null || true
[ -f /etc/uci-defaults/45_luci-leigod ] && ( . /etc/uci-defaults/45_luci-leigod ) && rm -f /etc/uci-defaults/45_luci-leigod
rm -f /tmp/luci-indexcache /tmp/luci-modulecache/* 2>/dev/null || true
/etc/init.d/acc reload >/dev/null 2>&1 || true
'
import os, sys, tarfile

stage = sys.argv[1]
with tarfile.open(fileobj=sys.stdout.buffer, mode="w|gz", format=tarfile.USTAR_FORMAT) as tf:
    for root, dirs, files in os.walk(stage):
        dirs.sort()
        files.sort()
        for name in files:
            full = os.path.join(root, name)
            rel = os.path.relpath(full, stage).replace(os.sep, "/")
            ti = tf.gettarinfo(full, arcname=rel)
            ti.uid = ti.gid = 0
            ti.uname = ti.gname = "root"
            with open(full, "rb") as f:
                tf.addfile(ti, f)
PY

say "done"
