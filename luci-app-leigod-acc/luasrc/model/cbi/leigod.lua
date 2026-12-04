local mp, s, d, o, fs, ctl, uci, util
util = require("luci.util")
require("luci.sys")

fs = require("nixio.fs")
uci = require("luci.model.uci").cursor()
ctl = require("luci.controller.leigod")

local show_all = uci:get("accelerator", "base", "coex_tabs") == "all"
local proxies = {}
for _, b in ipairs(ctl.backends()) do
    if show_all or (b.config ~= "" and fs.access(b.config)) then
        proxies[#proxies + 1] = b
    end
end

mp = Map("accelerator")
mp.title = translate("Leigod Game Accelerator")
mp.description = translate(
    "Runs Leigod's official router accelerator (acc-gw) on OpenWrt with fw4 " ..
    "support, multi-proxy coexistence and scheduled pause. See the " ..
    "<strong>How to use</strong> tab to bind your router.")

mp:section(SimpleSection).template = "leigod/leigod_status"

-- Primary configuration section (accelerator.base)
s = mp:section(NamedSection, "base", "system")
s.anonymous = true
s.addremove = false

s:tab("general", translate("General"))
s:tab("schedule", translate("Scheduled pause"))
if #proxies > 0 then s:tab("coexist", translate("Coexistence")) end
s:tab("howto", translate("How to use"))

-- ------------------------------------------------------------------- general

o = s:taboption("general", Flag, "enabled", translate("Enable"))
o.default = 0
o.rmempty = false

o = s:taboption("general", ListValue, "tun", translate("Acceleration mode"))
o:value("1", translate("TUN mode (recommended for fw4 and proxy coexistence)"))
o:value("0", translate("TProxy mode (lower overhead, may conflict with proxies)"))
o.default = "1"
o.description = translate(
    "TUN mode creates per-category tunnel interfaces (tun_PC, tun_Phone, tun_Game) " ..
    "and cooperates cleanly with OpenClash, Nikki, HomeProxy and SSR+. " ..
    "Mode cache in /tmp/acc/acc_core_conf.json is repaired automatically when switching.")

o = s:taboption("general", ListValue, "neigh", translate("Monitored LAN interface"),
    translate("Interface scanned for LAN devices. Keep br-lan on a main router, " ..
        "or pick the active interface on a bypass / single-arm router."))
o:value("br-lan", "br-lan")
local net_ifaces = util.exec("ls /sys/class/net 2>/dev/null") or ""
for ifc in net_ifaces:gmatch("[^\r\n]+") do
    if ifc ~= "lo" and ifc ~= "br-lan" and not ifc:match("^tun_") then
        o:value(ifc, ifc)
    end
end
o.default = "br-lan"

o = s:taboption("general", Flag, "addfw",
    translate("Open the firewall for Leigod tunnels"),
    translate("Adds a firewall zone for Leigod's TUN interfaces (tun_+) and " ..
        "allows LAN forwarding into it. Required on OpenWrt 22.03 and newer " ..
        "where forwarding is rejected by default."))
o.default = 1

o = s:taboption("general", Flag, "watchdog",
    translate("Auto-clean stale ipset rules after TUN stop"),
    translate("Guards against an upstream acc-gw bug in TUN mode where stopping " ..
        "acceleration leaves device IPs in target_* ipsets and cuts off IPv4."))
o.default = 1
o:depends("tun", "1")

o = s:taboption("general", ListValue, "coex_tabs", translate("Proxies on the Coexistence tab"),
    translate("Takes effect after Save &amp; Apply."))
o:value("auto", translate("Only those installed on this router"))
o:value("all", translate("Every supported proxy"))
o.default = "auto"

o = s:taboption("general", Flag, "verify_hash",
    translate("Verify binary SHA256 on download"),
    translate("Checks downloaded acc-gw binaries against known official digests. " ..
        "Disable only if Leigod publishes a newer binary before this package updates."))
o.default = 1

o = s:taboption("general", ListValue, "arch_force", translate("CPU architecture"),
    translate("Only needed if automatic detection fails."))
o:value("", translate("Detect automatically"))
o:value("amd64", "amd64 (x86_64)")
o:value("arm64", "arm64 (aarch64)")
o:value("arm", "arm (armv7/arm)")
o:value("mipsle", "mipsle (mipsel)")
o.default = ""
o.rmempty = true

-- ----------------------------------------------------------- scheduled pause

o = s:taboption("schedule", Flag, "schedule_enabled", translate("Enable scheduled pause"),
    translate("Automatically pauses your Leigod account billing time every day " ..
        "at the selected hour via cron. Credentials are read from UCI at runtime " ..
        "and never exposed on the cron command line."))
o.default = 0
o.rmempty = false

o = s:taboption("schedule", ListValue, "pause_time", translate("Daily pause time"))
for i = 0, 23 do
    local t = string.format("%02d:00", i)
    o:value(t, t)
end
o.default = "01:00"
o:depends("schedule_enabled", "1")

o = s:taboption("schedule", Value, "username", translate("Phone number"),
    translate("Leigod account phone number (mainland China +86)."))
o:depends("schedule_enabled", "1")

o = s:taboption("schedule", Value, "password", translate("Account password"))
o.password = true
o:depends("schedule_enabled", "1")

o = s:taboption("schedule", Button, "_pause_now", translate("Pause billing now"),
    translate("Test your saved credentials immediately by sending a pause request to Leigod."))
o.inputtitle = translate("Pause now")
o.inputstyle = "apply"
o.write = function()
    luci.sys.exec("/usr/libexec/leigod/leigod-pause >/dev/null 2>&1 &")
end

-- --------------------------------------------------------------- coexistence

if #proxies > 0 then
    o = s:taboption("coexist", DummyValue, "_coexist_why",
        translate("How coexistence works"))
    o.description = translate(
        "Leigod and transparent proxies both intercept LAN traffic in netfilter. " ..
        "Without coexistence rules one silently overrides the other. " ..
        "This engine inserts temporary nftables return rules at the head of each " ..
        "proxy's chains only while a device is actively accelerated, and removes " ..
        "them automatically once acceleration stops." ..
        "<br /><br /><strong>Split the traffic</strong> - exempts packets marked by " ..
        "Leigod's GAMEACC chain, routed into tun_*, or outside Leigod's direct_* " ..
        "bypass list. Non-game traffic stays on the proxy." ..
        "<br /><strong>Take whole devices off the proxy</strong> - the blunt fallback: " ..
        "a boosted device skips the proxy completely while accelerated, and returns " ..
        "to the proxy once stopped." ..
        "<br /><strong>Leave it alone</strong> - no rules are injected into this proxy.")

    local NOTE = {
        openclash = translate(
            "Hooks openclash and openclash_mangle inside inet fw4. Disable Fake-IP " ..
            "and use Redir-Host mode in OpenClash so Leigod sees real game server IPs."),
        nikki = translate(
            "Hooks dstnat and mangle_prerouting_lan inside inet nikki. Use redir-host " ..
            "DNS mode: fake-ip breaks game acceleration."),
        homeproxy = translate(
            "Only sing-box TUN mode with auto-redirect (table inet sing-box) is handled. " ..
            "For fw4 redirect/TPROXY modes, exclude the device in HomeProxy Access Control."),
        ssrplus = translate(
            "Hooks inet ss_spec and ip ss_spec_mangle with a renewing lease guard so " ..
            "SSR+ table snapshots cannot resurrect stale exemptions."),
        ua3f = translate(
            "Hooks inet UA3F PREROUTING for TCP only, since UA3F does not touch UDP."),
    }

    local has_openclash = false
    for _, b in ipairs(proxies) do
        if b.id == "openclash" then has_openclash = true end

        o = s:taboption("coexist", ListValue, b.id .. "_mode", b.label)
        o:value("cooperative", translate("Split the traffic (recommended)"))
        if b.id ~= "ua3f" then
            o:value("bypass", translate("Take whole devices off the proxy"))
        end
        o:value("off", translate("Leave it alone"))
        o.default = "cooperative"
        o.description = NOTE[b.id]
    end

    if has_openclash then
        o = s:taboption("coexist", Flag, "oc_manage_lan_ac",
            translate("OpenClash: move boosted devices off its bypass list"),
            translate("A device listed in OpenClash's lan_ac_black_ips skips the proxy " ..
                "entirely before split rules run. Turn this on to temporarily remove " ..
                "boosted devices from that list and restore them when stopped."))
        o.default = 0
        o:depends("openclash_mode", "cooperative")
    end

    o = s:taboption("coexist", Value, "sync_interval",
        translate("Re-check interval"),
        translate("Seconds between polls of Leigod's active ipsets, fwmarks and tunnels."))
    o.datatype = "range(1,60)"
    o.default = "5"
end

-- ---------------------------------------------------------------- how to use

o = s:taboption("howto", DummyValue, "_howto")
o.template = "leigod/leigod_howto"

-- ------------------------------------------------- LAN device classification
-- Uses accelerator.device (hardware section) directly as expected by acc-gw.

d = mp:section(NamedSection, "device", "hardware",
    translate("LAN Device Classification"),
    translate("Leigod accelerates devices by category (Console, PC, Phone, VR). " ..
        "Devices discovered on the monitored LAN interface appear below; set a " ..
        "device to None to exclude it from acceleration."))
d.anonymous = true
d.addremove = false

d:tab("game_catalog", translate("Game Consoles"))
d:tab("pc_catalog", translate("PC / Handheld"))
d:tab("phone_catalog", translate("Phones"))
d:tab("vr_catalog", translate("VR Headsets"))
d:tab("unknown_catalog", translate("Unclassified"))
d:tab("none_catalog", translate("Excluded (None)"))

local dhcp_map = {}
if fs.access("/tmp/dhcp.leases") then
    for line in io.lines("/tmp/dhcp.leases") do
        local _, mac, ip, hostname = line:match("^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)")
        if mac and ip then
            local key = mac:lower():gsub(":", "")
            dhcp_map[key] = { mac = mac:lower(), ip = ip, name = hostname }
        end
    end
end

local monitor_if = uci:get("accelerator", "base", "neigh") or "br-lan"
local arp_list = {}
if fs.access("/proc/net/arp") then
    local first = true
    for line in io.lines("/proc/net/arp") do
        if first then
            first = false
        else
            local ip, _, flag, mac, _, dev = line:match("^(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)%s+(%S+)")
            if ip and mac and dev == monitor_if and flag == "0x2" and mac ~= "00:00:00:00:00:00" then
                local key = mac:lower():gsub(":", "")
                local label = mac:upper()
                if dhcp_map[key] and dhcp_map[key].name and dhcp_map[key].name ~= "*" then
                    label = dhcp_map[key].name .. " (" .. ip .. ")"
                else
                    label = mac:upper() .. " (" .. ip .. ")"
                end
                arp_list[#arp_list + 1] = { key = key, label = label }
            end
        end
    end
end
table.sort(arp_list, function(a, b) return a.label < b.label end)

for _, item in ipairs(arp_list) do
    local raw = uci:get("accelerator", "device", item.key)
    local typ = tonumber(raw)
    local catalog
    if typ == 0 then
        catalog = "none_catalog"
    elseif typ and typ >= 1 and typ <= 3 then
        catalog = "game_catalog"
    elseif typ and typ >= 4 and typ <= 6 then
        catalog = "pc_catalog"
    elseif typ and typ >= 7 and typ <= 8 then
        catalog = "phone_catalog"
    elseif typ and typ >= 20 and typ <= 22 then
        catalog = "vr_catalog"
    else
        catalog = "unknown_catalog"
    end

    local dev_opt = d:taboption(catalog, ListValue, item.key, item.label)
    dev_opt:value("0", translate("None (Do not accelerate)"))
    dev_opt:value("1", "Xbox")
    dev_opt:value("2", "Nintendo Switch")
    dev_opt:value("3", "PlayStation")
    dev_opt:value("4", "Steam Deck")
    dev_opt:value("5", "Windows")
    dev_opt:value("6", "MacBook")
    dev_opt:value("7", "Android")
    dev_opt:value("8", "iPhone")
    dev_opt:value("20", "Oculus / Meta Quest")
    dev_opt:value("21", "HTC Vive")
    dev_opt:value("22", "Pico")
    dev_opt:value("9", translate("Unknown"))
    dev_opt.default = "9"
end

mp.apply_on_parse = true
mp.on_after_apply = function(self, map)
    luci.sys.exec("/etc/init.d/acc reload >/dev/null 2>&1 &")
end

return mp
