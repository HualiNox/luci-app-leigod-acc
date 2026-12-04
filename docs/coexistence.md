# Proxy Coexistence & Network Architecture

## How Leigod (`acc-gw`) Routes Accelerated Traffic

In **TUN mode** (`--mode tun`, recommended for OpenWrt 22.03+ and proxy coexistence), `acc-gw` routes traffic per device category:

1. **Device membership (`ipset`)**: accelerated LAN client IPs are placed in `target_PC`, `target_Phone`, `target_Game`, or `target_Other`. Excluded/direct destinations are stored in `direct_PC`, `direct_Phone`, `direct_Game`, or `direct_Other`.
2. **Packet marking (`iptables -t mangle -L GAMEACC`)**: outbound packets from a `target_*` device that do not match `direct_*` receive a category `fwmark` (for example `0x102`).
3. **Policy routing (`ip rule` + `ip route`)**: marked packets look up a dedicated routing table (for example `table 102`) whose default route forwards into the matching TUN device (`tun_PC`, `tun_Phone`, `tun_Game`, `tun_Other`).

## How `leigod-sync` Shares the LAN with Transparent Proxies

Both Leigod and transparent proxies (OpenClash, Nikki, HomeProxy, SSR+, UA3F) hook netfilter prerouting chains. Rather than rewriting proxy configs or restarting proxies, [`leigod-sync`](../luci-app-leigod-acc/root/usr/libexec/leigod/leigod-sync) manages temporary nftables sets (`leigod_boosted`, and optionally `leigod_direct`) and idempotent `return` rules tagged `leigod-sync-*` at the head of each proxy's chains:

- **`cooperative` (Split traffic, default)**:
  - Exempts traffic from `@leigod_boosted` carrying Leigod's live `fwmark` (`meta mark { ... }`), or whose kernel FIB lookup routes out a `tun_*` device (`fib daddr . mark oifname { ... }`).
  - For proxies whose mangle hook runs at the same priority (`-150`) as `GAMEACC` (OpenClash, Nikki, HomeProxy, UA3F), mirrors Leigod's `direct_*` sets into `@leigod_direct` and exempts destinations outside `@leigod_direct`.
  - For **SSR+**, guards rules with a renewing `meta time` lease so table snapshot restores can never leave stale exemptions behind.
  - For **UA3F**, restricts exemptions to `meta l4proto tcp` because UA3F does not intercept UDP.
- **`bypass` (Whole-device bypass)**:
  - Exempts all IPv4 traffic from `@leigod_boosted` while the device is actively accelerated, and removes the rule automatically when acceleration stops.

### Important Proxy Settings

- **OpenClash & Nikki**: use **`redir-host`** DNS mode. **`fake-ip`** assigns synthetic `198.18.0.0/16` addresses that break Leigod's IP-based routing and `direct_*` matching.
- **HomeProxy**: only sing-box TUN mode with `auto_redirect` (`table inet sing-box`) is intercepted by `homeproxy.sh`. If you use fw4 redirect/TPROXY modes, exclude the gaming device in HomeProxy's Access Control.
- **OpenWrt `fw4` Firewall**: keep **Open the firewall for Leigod tunnels** enabled so the `Leigod` zone (`tun_+`) accepts forwarding from `lan`. The zone stays in place across service restarts to avoid triggering `fw4 reload` and wiping runtime proxy chains.

## TUN Mode Self-Healing

1. **Mode cache repair**: toggling between `tproxy` and `tun` leaves stale `acc_mode` / `tproxy_ip` fields in `/tmp/acc/acc_core_conf.json`, causing `acc-gw`'s web child to fail to bind port `5588`. `/etc/init.d/acc` repairs this JSON automatically via `jq` before every start.
2. **Stale `ipset` watchdog (`leigod-watchdog`)**: upstream `acc-gw` in TUN mode can leave a host IP inside `target_*` after stopping acceleration from the app, blackholing IPv4 into a downed `tun_*` link. `leigod-watchdog` confirms across two consecutive 5-second checks that all acceleration states are idle, `acc_core_conf.json` has no active entries, no `-r acc` worker is running, and no `tun_*` link is UP before flushing `target_*` and `direct_*`.
