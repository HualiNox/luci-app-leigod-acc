# Copyright (C) 2021-2026 OpenWrt.org
#
# This is free software, licensed under the Apache License, Version 2.0.

include $(TOPDIR)/rules.mk

LUCI_TITLE:=LuCI support for Leigod Game Accelerator (OpenWrt / fw4 / Proxy Coexistence)
# tools/mkipk.py parses LUCI_DEPENDS, PKG_VERSION and PKG_RELEASE from this
# file so the SDK build and the standalone .ipk build can never drift apart.
#
#   libpcap          used by acc-gw.router for LAN device discovery
#   kmod-nft-tproxy  native nftables TProxy support on OpenWrt 22.03+/25.12 (fw4)
#   kmod-tun         TUN acceleration mode fallback (-m tun)
#   ip-full          full iproute2 including "ip tuntap" and "ip rule"
#   curl / ca-bundle bundle download & Leigod scheduled-pause Web API
#   jq               acc_core_conf.json repair, watchdog & scheduled pause
#   nftables         native Leigod tproxy_table & multi-proxy coexistence engine
#   miniupnpd        LAN UPnP discovery for the Leigod mobile app
#   tcpdump-mini     optional packet capture for leigod-route-check diagnostics
LUCI_DEPENDS:=+libpcap +kmod-nft-tproxy +kmod-tun +ip-full +curl +ca-bundle +jq +nftables +miniupnpd +tcpdump-mini
LUCI_PKGARCH:=all

PKG_NAME:=luci-app-leigod-acc
PKG_VERSION:=2.0
PKG_RELEASE:=1
PKG_MAINTAINER:=Leigod Accelerator LuCI integration

define Package/$(PKG_NAME)/postinst
#!/bin/sh
chmod +x /etc/init.d/acc 2>/dev/null
chmod +x /usr/libexec/leigod/* 2>/dev/null
chmod +x /usr/libexec/rpcd/luci.leigod 2>/dev/null
/etc/init.d/rpcd reload >/dev/null 2>&1 || true
exit 0
endef

include $(TOPDIR)/feeds/luci/luci.mk
# call BuildPackage - OpenWrt buildroot signature
