# AGENTS.md — openwrt-dns-override

LuCI-editable per-domain DNS forwarders for dnsmasq on OpenWRT 24.10.
Records live outside UCI so that podkop (which rewrites the dnsmasq `server`
list on every start) cannot remove them.

## Layout

- `files/usr/bin/dns-override-generate` — core: list file → validated
  `server=/domain/ip` lines in `/etc/dnsmasq.d/dns-override.conf`; owns the
  `conf-dir` hook in `/etc/dnsmasq.conf`; restarts dnsmasq only on change
- `files/etc/dnsmasq-overrides.list` — default records file (commented examples)
- `luci/controller/dns-override.lua`, `luci/view/dns_override.htm` — LuCI page
  (Network → DNS Overrides); `luci/po/ru/` — Russian translations
- `install.sh` / `uninstall.sh` — wget|sh installers from GitHub, idempotent
- `tests/run-tests.sh` — POSIX test suite, no dependencies
- `Makefile` — lint / test / check / package / install-remote / clean

## Rules

- All runtime scripts are POSIX sh (busybox ash on the router): no bashisms,
  no arrays, no `$'...'`, no `local` — follow `podkop-macs` style
- Never write CRLF; the generator must *tolerate* CRLF in user data
  (wget|sh installs and textarea edits can introduce it)
- Every path the generator touches is overridable via `DNS_OVERRIDE_*` env
  vars; tests depend on that — do not hardcode paths in logic
- Idempotency contract: same input → byte-identical output file → **no**
  dnsmasq restart; `conf-dir` hook is appended at most once
- Validate everything before it reaches the dnsmasq config: strict FQDN
  regex, IPv4 with 0–255 octet check, permissive-but-safe IPv6; reject,
  log via `logger -t dns-override` (fallback: stderr), skip the line
- Missing/unreadable list file → abort without touching the generated conf
  (an *empty* file is a legitimate "clear all overrides")
- The temp file is created outside `/etc/dnsmasq.d` (conf-dir loads every
  file in the directory); never leave `*.tmp` inside it
- LuCI pages use the classic Lua runtime (controller + server-side `.htm`
  template), matching `podkop-macs`; user-facing strings go through
  `<%: %>` / `_()` and get a `msgstr` in `luci/po/ru/`
- install/uninstall must be safe to re-run and must CRLF-fix files they write

## Verification

```sh
make check          # must pass; SH=/bin/dash and SH=/bin/bash both green
```
