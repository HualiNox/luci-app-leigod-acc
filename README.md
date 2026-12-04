<div align="center">

# luci-app-leigod-acc

> OpenWrt LuCI - Leigod Game Accelerator (雷神游戏加速器), with OpenWrt 22.03+ (fw4) support, TUN mode self-healing, scheduled pause, and coexistence with OpenClash, Nikki, HomeProxy, SSR+ and UA3F

[![License](https://img.shields.io/badge/License-Apache--2.0-blue?style=flat-square)](https://www.apache.org/licenses/LICENSE-2.0)
[![OpenWrt](https://img.shields.io/badge/OpenWrt-22.03%2B-brightgreen?style=flat-square)](#requirements)
[![Arch](https://img.shields.io/badge/Arch-x86__64%20%7C%20aarch64%20%7C%20arm%20%7C%20mipsel-blueviolet?style=flat-square)](#requirements)
[![UI](https://img.shields.io/badge/UI-English%20%7C%20%E4%B8%AD%E6%96%87-orange?style=flat-square)](#language)
[![Package](https://img.shields.io/badge/Package-IPK%20%7C%20APK-blue?style=flat-square)](#build--install)

</div>

---

A modern OpenWrt LuCI integration for **Leigod Game Accelerator** (`acc-gw`), combining the clean coexistence & procd architecture of `luci-app-uugamebooster` with full compatibility for Leigod's official router plugin (`/etc/config/accelerator` & `/etc/init.d/acc`).

### Key Features

- **Zero bundled proprietary binaries**: downloads the official `acc-gw.linux.<arch>` for your CPU (`amd64`, `arm64`, `arm`, `mipsle`) on first start, validates the ELF header and verifies SHA256. A single `all` package installs on every supported architecture.
- **Native multi-platform boosting**: Console, PC, Handheld (Steam Deck), Phone and VR supported natively without QEMU emulation.
- **OpenWrt 22.03+ (`fw4`) ready**: automatically manages a persistent `Leigod` (`tun_+`) firewall zone (kept intact across service restarts so `fw4 reload` never flushes proxy chains).
- **TUN mode self-healing**:
  - Repairs stale `acc_mode` / `tproxy_ip` cache in `/tmp/acc/acc_core_conf.json` when switching between TProxy and TUN modes.
  - Built-in [`leigod-watchdog`](luci-app-leigod-acc/root/usr/libexec/leigod/leigod-watchdog) detects and flushes stranded `target_*` / `direct_*` ipset entries if upstream `acc-gw` stops a TUN session uncleanly (preventing IPv4 blackholing).
- **Unified multi-proxy coexistence engine** ([docs/coexistence.md](docs/coexistence.md)): one data-driven nftables engine (`leigod-sync` + `leigod-sync.d/`) for **OpenClash, Nikki, HomeProxy, SSR+ and UA3F**, supporting both **Split traffic (`cooperative`)** and **Whole-device bypass (`bypass`)** without editing or restarting the proxy.
- **Fixed daily scheduled pause**: reads credentials securely from UCI at runtime (never putting passwords into crontab), formats JSON safely with `jq`, and provides a one-click **Pause now** button in LuCI.
- **Live status panel & LAN device classification**: 1-second native XHR status panel showing service readiness, mode, per-category acceleration state, tunnels, boosted devices and proxy coexistence chips, alongside per-MAC LAN device classification.
- **English and Simplified Chinese UI**, bundled directly in the main package.

---

## Requirements

- OpenWrt 22.03+ recommended (nftables / `fw4` required for proxy coexistence).
- Supported architectures: `x86_64` (`amd64`), `aarch64` (`arm64`), `arm` (`armv7`/`arm`), `mipsel` (`mipsle`). Big-endian MIPS is not published by Leigod.
- Dependencies are declared in [`luci-app-leigod-acc/Makefile`](luci-app-leigod-acc/Makefile) and pulled automatically: `libpcap`, `iptables`, `kmod-ipt-nat`, `iptables-mod-tproxy`, `kmod-ipt-tproxy`, `kmod-ipt-ipset`, `ipset`, `kmod-tun`, `ip-full`, `curl`, `ca-bundle`, `jq`, `nftables`, `luci-compat`, `miniupnpd`, `tcpdump-mini`.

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

### OpenWrt SDK (`.ipk` or Snapshot `.apk`)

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
2. Under **General**, enable the service, keep **TUN mode** selected, and click **Save & Apply**.
3. Wait for the **Status** panel to display **Ready** (and verify UPnP is running).
4. Open the Leigod mobile app on the same LAN, bind your router, and start accelerating.
5. Optional: configure daily auto-pause under **Scheduled pause**, adjust proxy modes under **Coexistence**, and classify LAN devices under **LAN Device Classification**.

### Useful CLI Commands

```bash
/etc/init.d/acc takeover              # Stop a competing/official Leigod install
/etc/init.d/acc pause_now             # Trigger Leigod account pause immediately
/etc/init.d/acc cleanup_legacy        # Inspect redundant hand-made tun_* firewall rules
/usr/libexec/leigod/leigod-route-check  # Live diagnostic snapshot & packet capture
```

### Language

Simplified Chinese ships inside the main package. To switch LuCI itself to Chinese:

```bash
opkg install luci-i18n-base-zh-cn
```

---

## Credits

- Architecture & coexistence engine adapted from [xiaodoudou/luci-app-uugamebooster](https://github.com/xiaodoudou/luci-app-uugamebooster).
- Leigod OpenWrt integration reference: [miaoermua/luci-app-leigod-acc](https://github.com/miaoermua/luci-app-leigod-acc) and [coolsnowwolf/lede](https://github.com/coolsnowwolf/lede).
- Proprietary `acc-gw` binary belongs to Leigod (雷神网络技术有限公司) and is never redistributed in this repository.
