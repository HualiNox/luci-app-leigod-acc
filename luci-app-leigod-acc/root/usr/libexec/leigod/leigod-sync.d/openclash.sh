#!/bin/sh
# OpenClash backend for leigod-sync. Sourced by the engine, never run.
#
# OpenClash hooks LAN traffic inside inet fw4 via chains "openclash" (nat
# redirect), "openclash_mangle" (TPROXY), and "openclash_dns_redirect" (DNS
# hijack to :7874). Exempting openclash_dns_redirect prevents OpenClash's
# dstnat (-100) DNS hijack from overriding Leigod's prerouting (-150) TProxy
# DNS capture for boosted devices that are not on lan_ac_black_macs.
# SYNC_DIRECT=1 mirrors Leigod's direct_* exclusion prefixes so even a mangle
# chain evaluated before GAMEACC splits boosted traffic cleanly.

NAME=openclash
LABEL="OpenClash"
CONFIG=/etc/config/openclash
SYNC_DIRECT=1

sync_family() { echo inet; }
sync_table()  { echo fw4; }

sync_chains() {
	local c
	for c in openclash_mangle openclash openclash_dns_redirect; do
		nft list chain inet fw4 "$c" >/dev/null 2>&1 && echo "$c"
	done
}

# ------------------------------------------------------------- lan_ac handling

LANAC_STATE="/var/run/leigod-openclash.lanac"
LANAC_WARN="/var/run/leigod-openclash.lanwarn"

sync_before_apply() {
	local ips="$1" ip changed=0

	if [ "$(uci_get oc_manage_lan_ac)" != "1" ]; then
		[ -f "$LANAC_WARN" ] && return 0
		for ip in $ips; do
			if uci -q get openclash.config.lan_ac_black_ips | grep -qw "$ip"; then
				: > "$LANAC_WARN"
				log "$ip is in OpenClash's lan_ac_black_ips, so it bypasses the" \
				    "proxy entirely and cooperative mode cannot refine it." \
				    "Remove it there, or enable 'OpenClash: move boosted devices off its bypass list'."
				return 0
			fi
		done
		return 0
	fi

	for ip in $ips; do
		uci -q get openclash.config.lan_ac_black_ips | grep -qw "$ip" || continue
		uci -q del_list openclash.config.lan_ac_black_ips="$ip" && {
			grep -qx "$ip" "$LANAC_STATE" 2>/dev/null || echo "$ip" >> "$LANAC_STATE"
			changed=1
			log "Removed $ip from lan_ac_black_ips so its non-game traffic can use the proxy."
		}
	done
	if [ "$changed" = "1" ]; then
		uci commit openclash
		nft delete element inet fw4 lan_ac_black_ips \
			"{ $(echo $ips | tr ' ' ',') }" 2>/dev/null
	fi
	return 0
}

sync_on_cleanup() {
	local ip changed=0
	rm -f "$LANAC_WARN"
	[ -f "$LANAC_STATE" ] || return 0
	while read -r ip; do
		[ -n "$ip" ] || continue
		uci -q get openclash.config.lan_ac_black_ips | grep -qw "$ip" && continue
		uci -q add_list openclash.config.lan_ac_black_ips="$ip" && changed=1
	done < "$LANAC_STATE"
	if [ "$changed" = "1" ]; then
		uci commit openclash
		log "Restored previously bypassed devices to lan_ac_black_ips."
	fi
	rm -f "$LANAC_STATE"
}
