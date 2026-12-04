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
mkdir -p "$TMP/stage"
cp -a "$SRC/root/." "$TMP/stage/"
# Preserve the router's existing /etc/config/accelerator
rm -f "$TMP/stage/etc/config/accelerator"
mkdir -p "$TMP/stage/usr/lib/lua/luci/controller" \
         "$TMP/stage/usr/lib/lua/luci/model/cbi" \
         "$TMP/stage/usr/lib/lua/luci/view/leigod" \
         "$TMP/stage/usr/lib/lua/luci/i18n"
cp "$SRC/luasrc/controller/leigod.lua"  "$TMP/stage/usr/lib/lua/luci/controller/"
cp "$SRC/luasrc/model/cbi/leigod.lua"   "$TMP/stage/usr/lib/lua/luci/model/cbi/"
cp "$SRC"/luasrc/view/leigod/*.htm      "$TMP/stage/usr/lib/lua/luci/view/leigod/"
cp "$TMP"/*.lmo                         "$TMP/stage/usr/lib/lua/luci/i18n/"

say "normalising line endings"
find "$TMP/stage" -type f \( -name '*.sh' -o -name 'leigod-*' \
	-o -name 'acc' -o -name '*.lua' -o -name '*.htm' \) -exec sed -i 's/\r$//' {} + 2>/dev/null || true

if [ "$DRY" = "1" ]; then
	say "dry run - would push:"
	(cd "$TMP/stage" && find . -type f | sort | sed 's/^/    /')
	exit 0
fi

say "uploading to $HOST"
scp -O -q -r "$TMP/stage/." "$HOST:/"

say "fixing permissions and reloading"
ssh "$HOST" '
	chmod +x /etc/init.d/acc /usr/libexec/leigod/* 2>/dev/null
	[ -f /etc/uci-defaults/45_luci-leigod ] && ( . /etc/uci-defaults/45_luci-leigod ) && rm -f /etc/uci-defaults/45_luci-leigod
	rm -f /tmp/luci-indexcache /tmp/luci-modulecache/* 2>/dev/null
	/etc/init.d/acc reload >/dev/null 2>&1 || true
'
say "done"
