#!/bin/sh
# UA3F backend for leigod-sync. Sourced by the engine, never run.
#
# UA3F diverts LAN TCP inside inet UA3F PREROUTING to rewrite User-Agent headers
# and leaves UDP untouched, so only TCP traffic routed to Leigod is exempted.

NAME=ua3f
LABEL="UA3F"
CONFIG=/etc/config/ua3f
SYNC_DIRECT=1

sync_family() { echo inet; }
sync_table()  { echo UA3F; }

sync_chains() {
	nft list chain inet UA3F PREROUTING >/dev/null 2>&1 && echo PREROUTING
}

sync_coop_rules() {
	local tuns="$2" marks="$3" has_direct="$4" mcsv tcsv
	mcsv="$(marks_csv "$marks")"
	tcsv="$(tuns_csv "$tuns")"
	[ -n "$mcsv" ] && echo "$TAG_MARK|meta l4proto tcp ip saddr @$SET_SRC meta mark { $mcsv }"
	[ -n "$tcsv" ] && echo "$TAG_FIB|meta l4proto tcp ip saddr @$SET_SRC fib daddr . mark oifname { $tcsv }"
	if [ "$has_direct" = "1" ]; then
		echo "$TAG_DIRECT|meta l4proto tcp ip saddr @$SET_SRC ip daddr != @$SET_DIRECT"
	fi
}
