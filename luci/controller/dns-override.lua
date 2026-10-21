module("luci.controller.dns-override", package.seeall)

function index()
    entry({"admin", "network", "dns_override"},
          template("dns_override"),
          _("DNS Overrides"), 60)
    entry({"admin", "network", "dns_override", "save"},
          call("action_save"))
end

function action_save()
    local input = luci.http.formvalue("overrides") or ""
    local file = io.open("/etc/dnsmasq-overrides.list", "w")
    if file then
        file:write(input)
        file:close()
    end
    os.execute("/usr/bin/dns-override-generate >/dev/null 2>&1")
    luci.http.redirect(luci.dispatcher.build_url("admin/network/dns_override"))
end
