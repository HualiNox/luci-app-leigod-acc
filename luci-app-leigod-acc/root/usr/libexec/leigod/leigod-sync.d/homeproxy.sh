#!/bin/sh
# HomeProxy backend for leigod-sync. Sourced by the engine, never run.
#
# Handles HomeProxy running sing-box TUN inbound with auto_redirect (table
# inet sing-box). Official redirect/TPROXY modes hook fw4 directly and should
# use HomeProxy's own Access Control if needed.

NAME=homeproxy
LABEL="HomeProxy"
CONFIG=/etc/config/homeproxy
SYNC_DIRECT=1

sync_family() { echo inet; }
sync_table()  { echo sing-box; }

sync_chains() {
	local c
	for c in prerouting_prematch prerouting; do
		nft list chain inet sing-box "$c" >/dev/null 2>&1 && echo "$c"
	done
}
