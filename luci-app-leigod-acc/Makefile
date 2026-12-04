# Copyright (C) 2021-2026 OpenWrt.org
#
# This is free software, licensed under the Apache License, Version 2.0.

include $(TOPDIR)/rules.mk

LUCI_TITLE:=LuCI support for Leigod Game Accelerator (OpenWrt / fw4 / Proxy Coexistence)
# tools/mkipk.py parses LUCI_DEPENDS, PKG_VERSION and PKG_RELEASE from this
# file so the SDK build and the standalone .ipk build can never drift apart.
#
#   libpcap              used by acc-gw for LAN device discovery
#   iptables             resolves to iptables-nft on OpenWrt 22.03+ (fw4)
#   iptables-mod-tproxy  required for TProxy acceleration mode
#   kmod-ipt-tproxy      kernel TProxy support
#   kmod-ipt-nat         NAT rules
#   kmod-ipt-ipset/ipset target_* and direct_* device/route sets used by acc-gw
#   kmod-tun             required for TUN acceleration mode (--mode tun)
#   ip-full              provides full iproute2 including "ip tuntap" and "ip rule"
#   curl / ca-bundle     binary download & Leigod scheduled-pause Web API
#   jq                   acc_core_conf.json repair, watchdog & scheduled pause
#   nftables             proxy coexistence engine (OpenClash/Nikki/HomeProxy/SSR+/UA3F)
#   miniupnpd            LAN UPnP discovery required by the Leigod mobile app
#   tcpdump-mini         optional packet capture for leigod-route-check diagnostics
LUCI_DEPENDS:=+libpcap +iptables +kmod-ipt-nat +iptables-mod-tproxy +kmod-ipt-tproxy +kmod-ipt-ipset +ipset +kmod-tun +ip-full +curl +ca-bundle +jq +nftables +luci-compat +miniupnpd +tcpdump-mini
LUCI_PKGARCH:=all

PKG_NAME:=luci-app-leigod-acc
PKG_VERSION:=2.0
PKG_RELEASE:=1
PKG_MAINTAINER:=Leigod Accelerator LuCI integration

define Package/$(PKG_NAME)/postinst
#!/bin/sh
chmod +x /etc/init.d/acc 2>/dev/null
chmod +x /usr/libexec/leigod/* 2>/dev/null
exit 0
endef

include $(TOPDIR)/feeds/luci/luci.mk
# call BuildPackage - OpenWrt buildroot signature
