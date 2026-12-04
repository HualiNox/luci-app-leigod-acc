#!/bin/sh
# leigod-lib.sh - shared discovery and helper routines for leigod-sync and backends.
# Sourced, never executed directly: set LOG_TAG before sourcing.

DETECT="/usr/libexec/leigod/leigod-detect"
SYNC_DIR="/usr/libexec/leigod/leigod-sync.d"

# Log to syslog with real severity; mirror to stderr only on an interactive tty
# so procd's stderr forwarding never duplicates lines as errors.
log() { logger -t "$LOG_TAG" -p daemon.info "$@"; [ -t 2 ] && echo "[$LOG_TAG] $@" >&2; return 0; }
err() { logger -t "$LOG_TAG" -p daemon.err  "$@"; [ -t 2 ] && echo "[$LOG_TAG] $@" >&2; return 0; }

uci_get() { uci -q get "accelerator.base.$1"; }

# Interruptible sleep so procd SIGTERM runs the cleanup trap immediately.
nap() { sleep "$1" & wait $!; }

INTERVAL="$(uci_get sync_interval)"; [ -z "$INTERVAL" ] && INTERVAL=5

# -------------------------------------------------------------------- backends

backends() {
	local f
	for f in "$SYNC_DIR"/*.sh; do
		[ -f "$f" ] || continue
		basename "$f" .sh
	done
}

backend_var() {
	( . "$SYNC_DIR/$1.sh" >/dev/null 2>&1; eval "printf '%s' \"\$$2\"" )
}

backend_installed() {
	[ -f "$(backend_var "$1" CONFIG)" ]
}

backend_mode() {
	local m
	m="$(uci_get "${1}_mode")"
	[ -z "$m" ] && m=cooperative
	echo "$m"
}

# ------------------------------------------------------------------- discovery

# Boosted LAN device IPv4 addresses, delegated to leigod-detect.
boosted_ips() {
	"$DETECT" 2>/dev/null | sed -n 's/^boosted=//p' | tr ' ' '\n' | grep -v '^$'
}

# Active Leigod TUN interfaces (tun_PC, tun_Phone, tun_Game, tun_Other, ...)
find_tuns() {
	"$DETECT" 2>/dev/null | sed -n 's/^tun=//p' | tr ' ' '\n' | grep -v '^$'
}

# Live fwmarks set by Leigod's mangle/GAMEACC chain or policy rules.
leigod_marks() {
	"$DETECT" 2>/dev/null | sed -n 's/^marks=//p' | tr ' ' '\n' | grep -v '^$'
}

# Comma-separated nftables set literals for marks (e.g. "0x101, 0x102").
marks_csv() {
	printf '%s\n' $1 | awk 'NF { printf "%s%s", (n++ ? ", " : ""), $0 }'
}

# Comma-separated quoted interface names for nftables (e.g. "\"tun_PC\", \"tun_Game\"").
tuns_csv() {
	local dev names=""
	for dev in $1; do
		case "$dev" in
			*[!a-zA-Z0-9_.-]*) continue ;;
			tun_*) ;;
			*) continue ;;
		esac
		names="${names:+$names, }\"$dev\""
	done
	printf '%s' "$names"
}

# Leigod's direct_* ipsets hold destination CIDRs/IPs excluded from acceleration.
# Deduplicated and de-nested so they load cleanly into an nftables interval set.
direct_prefixes() {
	command -v ipset >/dev/null 2>&1 || return 0
	{
		for s in direct_PC direct_Phone direct_Game direct_Other; do
			ipset list "$s" 2>/dev/null | awk '
				/^Members:/ { m = 1; next }
				m && /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(\/[0-9]+)?$/ {
					if ($1 ~ /\//) print $1; else print $1 "/32"
				}
			'
		done
	} | sort -u | awk -F'[./]' '
		{ printf "%010.0f %02d %s\n", (($1 * 256 + $2) * 256 + $3) * 256 + $4, $5, $0 }
	' | sort | awk '
		{ start = $1; size = 1
		  for (k = $2; k < 32; k++) size *= 2
		  end = start + size - 1
		  if (n++ && start <= last) next
		  last = end; print $3 }
	'
}

# Chunked "add element" statements for an ipv4_addr interval set.
prefix_batches() {
	printf '%s\n' "$2" | awk -v t="$1" '
		NF { l = l (n ? "," : "") $0
		     if (++n >= 2000) { print "add element " t " { " l " }"; l = ""; n = 0 } }
		END { if (n) print "add element " t " { " l " }" }'
}
