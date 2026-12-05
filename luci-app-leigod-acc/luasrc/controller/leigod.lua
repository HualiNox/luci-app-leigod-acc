module("luci.controller.leigod", package.seeall)

function index()
    if not nixio.fs.access("/etc/config/accelerator") then
        return
    end

    entry({ "admin", "services", "leigod" }, cbi("leigod"),
        _("Leigod Accelerator"), 99).dependent = true
    entry({ "admin", "services", "leigod", "status" }, call("act_status")).leaf = true
    entry({ "admin", "services", "leigod", "pause" }, call("act_pause")).leaf = true
end

-- Read proxy coexistence descriptors from leigod-sync.d/ so controller, CBI
-- form and init script all share one single source of truth.
function backends()
    local fs = require "nixio.fs"
    local list = {}
    local d = "/usr/libexec/leigod/leigod-sync.d"

    local p = io.popen("ls " .. d .. "/*.sh 2>/dev/null")
    if p then
        for path in p:read("*a"):gmatch("%S+") do
            local id = path:match("([^/]+)%.sh$")
            local body = fs.readfile(path) or ""
            if id then
                list[#list + 1] = {
                    id = id,
                    label = body:match("\nLABEL=\"([^\"]+)\"")
                        or body:match("\nLABEL=([^\r\n]+)")
                        or id,
                    config = body:match("\nCONFIG=([^\r\n]+)") or "",
                }
            end
        end
        p:close()
    end

    local rank = { openclash = 1, nikki = 2, homeproxy = 3, ssrplus = 4, ua3f = 5 }
    for i, b in ipairs(list) do
        b._rank = rank[b.id] or (100 + i)
    end
    table.sort(list, function(a, b) return a._rank < b._rank end)

    return list
end

function act_status()
    local sys = require "luci.sys"
    local fs  = require "nixio.fs"
    local uci = require "luci.model.uci".cursor()
    local e   = {}

    local det = sys.exec("/usr/libexec/leigod/leigod-detect 2>/dev/null") or ""
    e.running = det:match("ours=(%d+)") ~= nil
    e.foreign = det:match("foreign=([^\r\n]+)")
    e.arch    = sys.exec("uname -m"):gsub("%s+$", "")

    e.mode    = det:match("mode=([%w%-]*)")
    if e.mode == "" then e.mode = nil end
    e.backend = det:match("backend=([%w%-]*)")
    if e.backend == "" then e.backend = nil end
    if e.mode and e.backend then
        e.mode = e.mode .. " / " .. e.backend
    end

    e.web_port = det:match("web_port=1") ~= nil
    e.upnp = det:match("upnp=1") ~= nil

    if not e.running then
        e.phase = "stopped"
    elseif not e.web_port then
        e.phase = "starting"
    else
        e.phase = "ready"
    end

    e.categories = {
        phone   = det:match("cat_phone=(%d)") or "0",
        pc      = det:match("cat_pc=(%d)") or "0",
        game    = det:match("cat_game=(%d)") or "0",
        unknown = det:match("cat_unknown=(%d)") or "0",
    }

    e.tun = det:match("tun=([^\r\n]*)") or ""
    e.boosted = det:match("boosted=([^\r\n]*)")
    if e.boosted == "" then e.boosted = nil end

    e.marks = det:match("marks=([^\r\n]*)")
    if e.marks == "" then e.marks = nil end

    e.no_bootstart = uci:get("accelerator", "base", "enabled") == "1"
        and not fs.access("/etc/rc.d/S99acc")

    local pause_last = fs.readfile("/var/run/leigod-pause.last")
    if pause_last then
        pause_last = pause_last:gsub("%s+$", "")
        if pause_last ~= "" then
            e.last_pause = pause_last
        end
    end

    local function lines(path)
        local n, st = 0, fs.readfile(path)
        if st then
            for _ in st:gmatch("[^\r\n]+") do n = n + 1 end
        end
        return n
    end

    e.sync = {}
    for _, b in ipairs(backends()) do
        if b.config ~= "" and fs.access(b.config) then
            local state = det:match("\n" .. b.id .. "=(%S*)") or ""
            local entry = {
                id = b.id,
                label = b.label,
                running = (state ~= "" and state ~= "0"),
                mode = uci:get("accelerator", "base", b.id .. "_mode") or "cooperative",
                exempted = lines("/var/run/leigod-" .. b.id .. ".state"),
            }
            if b.id == "homeproxy" and entry.running and state ~= "tun" then
                entry.note = "tun-only"
            end
            e.sync[#e.sync + 1] = entry
        end
    end

    luci.http.prepare_content("application/json")
    luci.http.write_json(e)
end

function act_pause()
    local sys = require "luci.sys"
    local out = sys.exec("/usr/libexec/leigod/leigod-pause 2>&1") or ""
    out = out:gsub("%s+$", "")
    luci.http.prepare_content("application/json")
    luci.http.write_json({
        ok = (out:find("Pause succeeded") ~= nil or out:find("Pause returned") ~= nil),
        message = out,
    })
end
