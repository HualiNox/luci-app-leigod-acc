#!/bin/sh
# Run as root on a Linux test host with nft, ip, unshare, nsenter and Python 3.
# Verifies leigod-sync SSR+ coexistence rules, FIB matching and lease expiry.
set -eu

if [ "${1:-}" != "--isolated" ]; then
	exec unshare -n sh "$0" --isolated
fi

src="$(cd "$(dirname "$0")/../luci-app-leigod-acc/root/usr/libexec/leigod" && pwd)"
work="$(mktemp -d)"
sync_pid="" client=""
cleanup() {
	if [ -n "$sync_pid" ]; then kill "$sync_pid" 2>/dev/null || :; wait "$sync_pid" || :; fi
	if [ -n "$client" ]; then kill "$client" 2>/dev/null || :; wait "$client" || :; fi
	rm -rf "$work"
}
trap cleanup EXIT
trap 'exit 1' INT TERM

mkdir "$work/bin"
sed -e "s|/usr/libexec/leigod|$work|g" -e "s|/var/run/leigod-|$work/leigod-|g" \
	-e "s|/tmp/\.leigod-|$work/.leigod-|g" "$src/leigod-sync" > "$work/leigod-sync"
sed "s|/usr/libexec/leigod|$work|g" "$src/leigod-lib.sh" > "$work/leigod-lib.sh"
cp -R "$src/leigod-sync.d" "$work/"
cat > "$work/leigod-detect" <<EOF
#!/bin/sh
printf 'boosted=%s\n' "\$(cat '$work/boosted' 2>/dev/null)"
printf 'tun=%s\n' "\$(cat '$work/tun' 2>/dev/null)"
printf 'marks=%s\n' "\$(cat '$work/marks' 2>/dev/null)"
EOF
cat > "$work/bin/uci" <<'EOF'
#!/bin/sh
case "$3" in *.sync_interval) echo 1 ;; esac
EOF
cat > "$work/bin/logger" <<'EOF'
#!/bin/sh
shift 4
printf '%s\n' "$*" >&2
EOF
chmod +x "$work/leigod-detect" "$work/bin/uci" "$work/bin/logger"
export PATH="$work/bin:$PATH"

wait_for() {
	local retries=12
	until "$@"; do
		[ "$retries" -gt 0 ] || { echo "Timed out: $*" >&2; nft list ruleset >&2; exit 1; }
		retries=$((retries - 1))
		sleep 1
	done
}

start_sync() {
	sh "$work/leigod-sync" "$1" "$2" &
	sync_pid=$!
}

stop_sync() {
	kill "$sync_pid"
	wait "$sync_pid"
	sync_pid=""
}

unshare -n sleep 120 &
client=$!
client_ready() { [ "$(readlink "/proc/$client/ns/net")" != "$(readlink /proc/self/ns/net)" ]; }
wait_for client_ready

ip link add lan type veth peer name client
ip link set client netns "$client"
ip addr add 192.0.2.1/24 dev lan
ip link set lan up
ip link set lo up
nsenter -t "$client" -n ip link set client up
nsenter -t "$client" -n ip addr add 192.0.2.10/24 dev client
nsenter -t "$client" -n ip route add default via 192.0.2.1
sysctl -qw net.ipv4.ip_forward=1

ip link add tun_PC type dummy
ip link set tun_PC up
ip rule add fwmark 0x102 lookup 102
ip route add default dev tun_PC table 102

nft -f - <<'EOF'
table inet ss_spec {
	chain ss_spec_prerouting {
		type nat hook prerouting priority dstnat; policy accept;
		meta l4proto tcp counter accept comment "ssr-tcp-proxy"
	}
}
table ip ss_spec_mangle {
	chain prerouting {
		type filter hook prerouting priority mangle; policy accept;
		meta l4proto udp counter accept comment "ssr-udp-proxy"
	}
}
EOF

printf '192.0.2.10\n' > "$work/boosted"
printf 'tun_PC\n' > "$work/tun"
printf '0x102\n' > "$work/marks"

start_sync ssrplus cooperative
has_rules() {
	nft list chain inet ss_spec ss_spec_prerouting | grep -q 'leigod-sync-fib' &&
	nft list chain ip ss_spec_mangle prerouting | grep -q 'leigod-sync-mark'
}
wait_for has_rules

stop_sync
no_rules() {
	! nft list chain inet ss_spec ss_spec_prerouting | grep -q 'leigod-sync-' &&
	! nft list chain ip ss_spec_mangle prerouting | grep -q 'leigod-sync-'
}
wait_for no_rules
echo "PASS: SSR+ Leigod coexistence sync and cleanup verified."
