<div align="center">

# luci-app-leigod-acc

> Standard OpenWrt LuCI (JS + rpcd) for Leigod Game Accelerator (雷神游戏加速器) — native nftables TProxy on OpenWrt 22.03+/25.12 (fw4), Linux 6.x route guard, scheduled pause, and coexistence with OpenClash, Nikki, HomeProxy, SSR+ and UA3F

[![License](https://img.shields.io/badge/License-Apache--2.0-blue?style=flat-square)](https://www.apache.org/licenses/LICENSE-2.0)
[![OpenWrt](https://img.shields.io/badge/OpenWrt-22.03%2B%20%7C%2025.12-brightgreen?style=flat-square)](#requirements)
[![Arch](https://img.shields.io/badge/Arch-x86__64%20%7C%20aarch64%20%7C%20arm%20%7C%20mipsel-blueviolet?style=flat-square)](#requirements)
[![UI](https://img.shields.io/badge/UI-LuCI%20JS%20%7C%20English%20%7C%20%E4%B8%AD%E6%96%87-orange?style=flat-square)](#language)
[![Package](https://img.shields.io/badge/Package-IPK%20%7C%20APK-blue?style=flat-square)](#build--install)

</div>

---

A standard modern OpenWrt LuCI integration (`htdocs` JS view + `rpcd` ubus backend + `menu.d` + `acl.d`, **no `luci-compat` / Lua**) for **Leigod Game Accelerator** (`acc-gw.router`), with full compatibility for Leigod's official router plugin (`/etc/config/accelerator` & `/etc/init.d/acc`).

### Key Features

- **Standard OpenWrt LuCI JS architecture**: pure client-side LuCI JS view (`htdocs/luci-static/resources/view/leigod/main.js`) backed by a lightweight `rpcd` ubus plugin (`/usr/libexec/rpcd/luci.leigod`), `menu.d` and `acl.d` — zero Lua or `luci-compat` dependency.
- **Zero bundled proprietary binaries**: downloads the official `acc-bundle-<arch>.tar.gz` (`acc-gw.router.<arch>` + `ipdatacloud_country.xdb`) for your CPU (`amd64`, `arm64`, `arm`, `mipsel`) on first start and validates the ELF header. A single `all` package installs on every supported architecture.
- **Native `nftables` TProxy on OpenWrt 22.03+/25.12 (`fw4`)**:
  - Uses `acc-gw.router`'s native `inet tproxy_table` with automatic `backend` detection (`nftables` / `iptables`) and TUN mode fallback.
  - Built-in [`leigod-watchdog`](luci-app-leigod-acc/root/usr/libexec/leigod/leigod-watchdog) seeds and guards RFC1918/link-local `throw` routes in TProxy policy routing tables (`100` / `99`), preventing Linux 6.x `fib_validate_source` martian drops, and auto-cleans stranded `target_*` / `direct_*` ipset entries in TUN mode.
- **Unified multi-proxy coexistence engine** ([docs/coexistence.md](docs/coexistence.md)): one data-driven nftables engine (`leigod-sync` + `leigod-sync.d/`) for **OpenClash** (including `openclash_dns_redirect` exemption), **Nikki, HomeProxy, SSR+ and UA3F**, supporting both **Split traffic (`cooperative`)** and **Whole-device bypass (`bypass`)** without editing or restarting the proxy.
- **Fixed daily scheduled pause**: reads credentials securely from UCI at runtime (never putting passwords into crontab), formats JSON safely with `jq`, and provides a one-click **Pause now** RPC button in LuCI.
- **Live status panel & LAN device classification**: live `poll` status panel via `ubus call luci.leigod status` showing service readiness, mode/backend, per-category acceleration state, boosted devices, fwmarks and proxy coexistence chips, alongside per-MAC LAN device classification.
- **English and Simplified Chinese UI**, bundled directly in the main package.

---

## Requirements

- OpenWrt 22.03+ / 24.10 / 25.12 (`fw4` / `nftables`, standard `luci-base` + `rpcd`).
- Supported architectures: `x86_64` (`amd64`), `aarch64` (`arm64`), `arm` (`armv7`/`arm`), `mipsel`.
- Dependencies are declared in [`luci-app-leigod-acc/Makefile`](luci-app-leigod-acc/Makefile) and pulled automatically: `libpcap`, `kmod-nft-tproxy`, `kmod-tun`, `ip-full`, `curl`, `ca-bundle`, `jq`, `nftables`, `miniupnpd`, `tcpdump-mini`.

---

## Build & Install

### Standalone `.ipk` (no OpenWrt SDK needed)

```bash
python3 tools/mkipk.py
```

Produces a single architecture-neutral `luci-app-leigod-acc_<version>_all.ipk`. Install on the router:

```bash
opkg update
opkg install luci-app-leigod-acc_*_all.ipk
```

### OpenWrt SDK (`.ipk` or OpenWrt 25.12 / Snapshot `.apk`)

```bash
cp -a luci-app-leigod-acc <sdk>/package/luci-app-leigod-acc
cd <sdk>
./scripts/feeds update -a && ./scripts/feeds install -a
echo "CONFIG_PACKAGE_luci-app-leigod-acc=m" >> .config
make defconfig && make package/luci-app-leigod-acc/compile V=s
```

### Direct SSH Deploy (for live development)

```bash
sh tools/deploy.sh root@192.168.1.1
```

---

## Usage

1. Navigate to **Services → Leigod Accelerator**.
2. Under **General**, tick **Enable**, keep **TProxy mode (recommended, native nftables)** selected, and click **Save & Apply**.
3. Wait for the **Status** panel to display **Ready** (and verify UPnP is running).
4. Open the Leigod mobile app on the same LAN, bind your router, and start accelerating.
5. Optional: configure daily auto-pause under **Scheduled pause**, adjust proxy modes under **Coexistence**, and classify LAN devices under **LAN Device Classification**.

### Useful CLI Commands

```bash
/etc/init.d/acc takeover                # Adopt a competing/official Leigod install
/etc/init.d/acc pause_now               # Trigger Leigod account pause immediately
/etc/init.d/acc cleanup_legacy          # Clean stray processes & firewall/ipset rules
ubus call luci.leigod status            # Live JSON runtime status via rpcd
/usr/libexec/leigod/leigod-route-check  # Live diagnostic snapshot & packet capture
```

### Language

Simplified Chinese ships inside the main package. To switch LuCI itself to Chinese:

```bash
opkg install luci-i18n-base-zh-cn   # OpenWrt 22.03 / 23.05 / 24.10
apk add luci-i18n-base-zh-cn        # OpenWrt 25.12+ / Snapshot
```

---

## Credits

- Architecture & coexistence engine adapted from [xiaodoudou/luci-app-uugamebooster](https://github.com/xiaodoudou/luci-app-uugamebooster).
- Leigod OpenWrt integration reference: [miaoermua/luci-app-leigod-acc](https://github.com/miaoermua/luci-app-leigod-acc) and [coolsnowwolf/lede](https://github.com/coolsnowwolf/lede).
- Proprietary `acc-gw` binary belongs to Leigod (雷神网络技术有限公司) and is never redistributed in this repository.
