# Changelog

## 2.0 (2026-12-04)

- Migrated package from NetEase UU (`luci-app-uugamebooster`) to **Leigod Game Accelerator** (`luci-app-leigod-acc`), preserving `/etc/config/accelerator` and `/etc/init.d/acc` compatibility with official `acc-gw` binaries.
- Added on-demand architecture detection (`amd64` / `arm64` / `arm` / `mipsle`), ELF validation and SHA256 verification — one universal `all` package with zero bundled proprietary blobs or QEMU emulation.
- Added OpenWrt 22.03+ (`fw4`) persistent `Leigod` (`tun_+`) firewall zone that survives restarts without flushing proxy tables.
- Added automatic `/tmp/acc/acc_core_conf.json` mode-cache repair when toggling TUN/TProxy modes, plus `leigod-watchdog` to auto-flush stranded `target_*`/`direct_*` ipsets after unclean TUN stops.
- Ported the unified nftables coexistence engine (`leigod-sync` + `leigod-sync.d/`) for OpenClash, Nikki, HomeProxy, SSR+ and UA3F, adapting packet matching to Leigod's `target_*` ipsets, `mangle/GAMEACC` fwmarks, `tun_*` FIB routes and `direct_*` exclusions.
- Fixed scheduled pause (`leigod-pause` + cron sync): corrected UCI section (`base`), removed credential exposure from cron command lines, and added a LuCI **Pause now** action.
- Unified LuCI interface with 1-second native XHR status panel, category acceleration chips, LAN device classification (fixing hostname `*` fallback and Pico VR categorization), and full English / Simplified Chinese translations.
