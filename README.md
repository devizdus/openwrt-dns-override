# openwrt-dns-override — per-domain DNS forwarders for OpenWRT

LuCI-editable per-domain DNS forwarders for dnsmasq on OpenWRT 24.10.
Records are stored in a **plain file outside UCI**, so other packages
(e.g. [podkop](https://github.com/itdoginfo/podkop), which rewrites the
dnsmasq `server` list on every start) cannot remove or disable them.

Designed with podkop in mind (VPN endpoints that must bypass the tunnel),
but works standalone — podkop is not required.

## Quick install

```sh
sh <(wget -O - https://raw.githubusercontent.com/devizdus/openwrt-dns-override/main/install.sh)
```

Requires dnsmasq and LuCI with the Lua runtime (default on OpenWRT 24.10).

## How it works

1. You maintain records in `/etc/dnsmasq-overrides.list` (via LuCI or SSH)
2. The generator validates them and writes `/etc/dnsmasq.d/dns-override.conf`
3. `/etc/dnsmasq.conf` gets a one-time `conf-dir=/etc/dnsmasq.d` hook
4. dnsmasq restarts **only if something actually changed**

All of it survives podkop start/stop/restart: podkop only touches the UCI
`dhcp` config, never `/etc/dnsmasq.conf` or `/etc/dnsmasq.d/`.

## Record format

One record per line:

```
domain  server  # optional comment
```

- `domain` — FQDN; matches the domain **and all subdomains** (dnsmasq
  `server=/domain/...` semantics)
- `server` — IPv4 or IPv6 address of the upstream resolver (no hostnames)
- lines starting with `#`, blank lines and inline comments are ignored
- duplicate records are dropped, invalid lines are logged and skipped
  (they never reach the dnsmasq config)

Example:

```
vpn01.example.com  77.88.8.8       # VPN endpoint, must bypass podkop
vpn02.example.com  77.88.8.8
gitlab.corp.example    10.0.0.53   # internal corp DNS
```

## Usage

1. Open **Network → DNS Overrides** in LuCI
2. Edit records in the textarea, click **Save and Apply**
3. Check the integration status and generated config on the same page

Or via SSH:

```sh
vi /etc/dnsmasq-overrides.list
/usr/bin/dns-override-generate
```

Verify a record took effect:

```sh
nslookup your.domain 127.0.0.1   # must return a real IP, not 198.18.x.x (podkop fakeip)
```

## Files

| Path | Purpose |
|---|---|
| `/etc/dnsmasq-overrides.list` | Your records (source of truth) |
| `/usr/bin/dns-override-generate` | Validates records, generates dnsmasq config |
| `/etc/dnsmasq.d/dns-override.conf` | Generated `server=/domain/ip` lines (do not edit) |
| `/etc/dnsmasq.conf` | One `conf-dir=/etc/dnsmasq.d` line is added |
| `/usr/lib/lua/luci/controller/dns-override.lua` | LuCI controller |
| `/usr/lib/lua/luci/view/dns_override.htm` | LuCI page |

## Why not the UCI "DNS forwardings" field?

Podkop (and similar packages) move all `dhcp.@dnsmasq[0].server` entries
into their own backup list on start and put back only their own DNS inbound.
Records stored there are invisible and **inactive** while podkop is running.
This package keeps records in a place nobody else touches.

## Development

```sh
make lint            # sh -n over all scripts
make test            # POSIX test suite (try SH=/bin/dash, SH=/bin/bash)
make check           # lint + test
make package         # dist/openwrt-dns-override-<version>.tar.gz
make install-remote ROUTER=root@192.168.1.1   # install over ssh
```

The generator accepts `DNS_OVERRIDE_*` environment variables for paths,
a custom restart command and a dry-run mode — see the header comment in
`files/usr/bin/dns-override-generate`. Tests rely on these overrides and
need no root, no OpenWRT and no dnsmasq.

## Uninstall

```sh
sh <(wget -O - https://raw.githubusercontent.com/devizdus/openwrt-dns-override/main/uninstall.sh)
```

Removes all files, strips the `conf-dir` hook and restarts dnsmasq.
Your records are kept as `/etc/dnsmasq-overrides.list.bak`.

## License

MIT
