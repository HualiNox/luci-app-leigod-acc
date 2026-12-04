#!/bin/sh
# SSR+ backend for leigod-sync. Sourced by the engine, never run.
#
# SSR+ uses independent prerouting hooks for TCP REDIRECT (inet/ss_spec) and
# UDP TPROXY (ip/ss_spec_mangle). SYNC_LEASE=1 guards every inserted rule with
# a renewing meta time lease so an SSR+ table snapshot cannot resurrect stale
# exemptions after Leigod stops.

NAME=ssrplus
LABEL="SSR+"
CONFIG=/etc/config/shadowsocksr
SYNC_LEASE=1
SYNC_DIRECT=0

sync_tables() {
	printf '%s\n' inet/ss_spec ip/ss_spec_mangle
}

sync_chains() {
	local chain
	case "$TBL" in
		ss_spec) chain=ss_spec_prerouting ;;
		ss_spec_mangle) chain=prerouting ;;
		*) return ;;
	esac
	nft -t list chain "$FAMILY" "$TBL" "$chain" >/dev/null 2>&1 && echo "$chain"
}

sync_coop_rules() {
	local tuns="$2" marks="$3" tcsv mcsv
	tcsv="$(tuns_csv "$tuns")"
	mcsv="$(marks_csv "$marks")"
	[ -n "$tcsv" ] && echo "$TAG_FIB|ip saddr @$SET_SRC fib daddr . mark oifname { $tcsv }"
	[ -n "$mcsv" ] && echo "$TAG_MARK|ip saddr @$SET_SRC meta mark { $mcsv }"
}
