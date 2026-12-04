#!/bin/sh
# Nikki backend for leigod-sync. Sourced by the engine, never run.
#
# Nikki drives mihomo inside its own nftables table (inet nikki). Both dstnat
# and mangle_prerouting_lan are exempted. Use redir-host DNS mode in Nikki:
# fake-ip prevents Leigod from seeing real game server destinations.

NAME=nikki
LABEL="Nikki"
CONFIG=/etc/config/nikki
SYNC_DIRECT=1

sync_family() { echo inet; }
sync_table()  { echo nikki; }

sync_chains() {
	local c found=""
	for c in dstnat mangle_prerouting_lan; do
		nft list chain inet nikki "$c" >/dev/null 2>&1 && { echo "$c"; found=1; }
	done
	[ -n "$found" ] && return 0

	for c in lan_redirect lan_tproxy lan_tun lan_dns_hijack; do
		nft list chain inet nikki "$c" >/dev/null 2>&1 && echo "$c"
	done
}
