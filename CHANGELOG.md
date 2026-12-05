# Changelog

## 2.1 (2026-12-05)

- **2026 `acc-gw.router` native nftables engine**: upgraded the core service to `acc-gw.router` native `inet tproxy_table` with automatic `nftables` / `iptables` backend detection, TUN mode fallback, `leigod-detect` runtime state parsing, and `arch_force` support in `/etc/init.d/acc`.
- **Linux 6.x & OpenClash coexistence fixes**: seeded and maintained RFC1918/link-local `throw` routes in TProxy policy routing tables (`100` / `99`) to prevent `fib_validate_source` martian drops, and exempted Leigod-marked DNS packets from OpenClash `openclash_dns_redirect`.
- **Standard OpenWrt LuCI JS + `rpcd` migration**: replaced legacy Lua/CBI views and `luci-compat` dependencies with pure client-side LuCI JS (`main.js`), CSS (`leigod.css`), `menu.d`/`acl.d` descriptors, and an `rpcd` ubus plugin (`/usr/libexec/rpcd/luci.leigod`).
- **Enhanced live Status panel**: added DHCP/hosts hostname resolution for boosted devices, active relay nodes with latency and packet loss, active Leigod bandwidth rate limits, live proxy route speed (`Down` / `Up` + session traffic tooltip via `table inet leigod_stat` / `tun_*` interface counters), and unified status row alignment.
- **UI, packaging & docs polish**: restricted the **Pause now** button visibility to when scheduled pause is enabled, updated `mkipk.py`, `i18n-scan.py`, `deploy.sh` and CI build workflows for LuCI JS packaging, and added References & Credits and Disclaimer sections to `README.md`.

## 2.0 (2026-12-04)

- Migrated package from NetEase UU (`luci-app-uugamebooster`) to **Leigod Game Accelerator** (`luci-app-leigod-acc`), preserving `/etc/config/accelerator` and `/etc/init.d/acc` compatibility with official `acc-gw` binaries.
- Added on-demand architecture detection (`amd64` / `arm64` / `arm` / `mipsle`), ELF validation and SHA256 verification — one universal `all` package with zero bundled proprietary blobs or QEMU emulation.
- Added OpenWrt 22.03+ (`fw4`) persistent `Leigod` (`tun_+`) firewall zone that survives restarts without flushing proxy tables.
- Added automatic `/tmp/acc/acc_core_conf.json` mode-cache repair when toggling TUN/TProxy modes, plus `leigod-watchdog` to auto-flush stranded `target_*`/`direct_*` ipsets after unclean TUN stops.
- Ported the unified nftables coexistence engine (`leigod-sync` + `leigod-sync.d/`) for OpenClash, Nikki, HomeProxy, SSR+ and UA3F, adapting packet matching to Leigod's `target_*` ipsets, `mangle/GAMEACC` fwmarks, `tun_*` FIB routes and `direct_*` exclusions.
- Fixed scheduled pause (`leigod-pause` + cron sync): corrected UCI section (`base`), removed credential exposure from cron command lines, and added a LuCI **Pause now** action.
- Unified LuCI interface with 1-second native XHR status panel, category acceleration chips, LAN device classification (fixing hostname `*` fallback and Pico VR categorization), and full English / Simplified Chinese translations.
