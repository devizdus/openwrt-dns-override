#!/bin/sh
# Test harness for dns-override-generate. POSIX sh, no external dependencies.
# Usage: SH=/bin/dash tests/run-tests.sh

REPO_ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
GEN="$REPO_ROOT/files/usr/bin/dns-override-generate"
SH_BIN="${SH:-sh}"

PASS=0
FAIL=0
CURRENT=""
WORK=""

begin() {
    CURRENT="$1"
    WORK=$(mktemp -d /tmp/dns-override-test.XXXXXX)
    LIST="$WORK/overrides.list"
    OUT="$WORK/dnsmasq.d/dns-override.conf"
    CONFDIR="$WORK/dnsmasq.d"
    DCONF="$WORK/dnsmasq.conf"
    FLAG="$WORK/restart.flag"
    export FLAG
}

end() {
    rm -rf "$WORK"
    WORK=""
}

assert_fail() {
    FAIL=$((FAIL + 1))
    printf 'FAIL %s: %s\n' "$CURRENT" "$1"
}

assert_ok() {
    PASS=$((PASS + 1))
}

assert_file_contains() {
    if grep -Fq -- "$2" "$1" 2>/dev/null; then assert_ok; else assert_fail "expected '$2' in $1"; fi
}

assert_file_lacks() {
    if grep -Fq -- "$2" "$1" 2>/dev/null; then assert_fail "unexpected '$2' in $1"; else assert_ok; fi
}

assert_file_eq() {
    printf '%s' "$2" > "$WORK/.expected"
    if cmp -s "$WORK/.expected" "$1"; then assert_ok; else assert_fail "content mismatch in $1"; fi
}

assert_file_exists() {
    if [ -f "$1" ]; then assert_ok; else assert_fail "file $1 does not exist"; fi
}

assert_flag_set() {
    if [ -f "$FLAG" ]; then assert_ok; else assert_fail "dnsmasq restart was not triggered"; fi
}

assert_flag_unset() {
    if [ -f "$FLAG" ]; then assert_fail "dnsmasq restart triggered unexpectedly"; else assert_ok; fi
}

write_list() {
    printf '%b' "$1" > "$LIST"
}

run_gen() {
    DNS_OVERRIDE_LIST="$LIST" \
    DNS_OVERRIDE_OUT="$OUT" \
    DNS_OVERRIDE_CONF_DIR="$CONFDIR" \
    DNS_OVERRIDE_DNSMASQ_CONF="$DCONF" \
    DNS_OVERRIDE_RESTART_CMD=': > "$FLAG"' \
    "$SH_BIN" "$GEN"
}

# 1. valid records produce server=/domain/server lines
begin "valid records are generated"
write_list 'example.com 77.88.8.8\ngitlab.corp.example 10.0.0.53 # comment\n'
run_gen
assert_file_eq "$OUT" 'server=/example.com/77.88.8.8
server=/gitlab.corp.example/10.0.0.53
'
assert_flag_set
end

# 2. CRLF, comments, blank lines, uppercase domains
begin "CRLF comments blanks handled"
printf 'example.com 77.88.8.8\r\n# full comment line\r\n\r\n  # indented comment\r\nSub.Example.COM 1.1.1.1\r\n' > "$LIST"
run_gen
assert_file_eq "$OUT" 'server=/example.com/77.88.8.8
server=/sub.example.com/1.1.1.1
'
end

# 3. duplicates removed
begin "duplicates removed"
write_list 'example.com 77.88.8.8\nexample.com 77.88.8.8\nexample.com 77.88.8.8\n'
run_gen
assert_file_eq "$OUT" 'server=/example.com/77.88.8.8
'
end

# 4. invalid domains rejected
begin "invalid domains rejected"
write_list 'bad_domain.example 77.88.8.8\n-dot-start.example 77.88.8.8\nnodots 77.88.8.8\nexample.com/../../etc 77.88.8.8\ngood.example.org 77.88.8.8\n'
run_gen
assert_file_eq "$OUT" 'server=/good.example.org/77.88.8.8
'
end

# 5. invalid servers rejected (incl. injection attempts)
begin "invalid servers rejected"
write_list 'a.example.com 999.1.1.1\nb.example.com not-an-ip\nc.example.com 8.8.8.8;reboot\nd.example.com 1.2.3.4.5\ne.example.com 2001:db8::1\n'
run_gen
assert_file_eq "$OUT" 'server=/e.example.com/2001:db8::1
'
end

# 6. malformed lines (missing server, extra fields) rejected
begin "malformed lines rejected"
write_list 'only-domain.example\ndomain.example 77.88.8.8 extra\nok.example.com 77.88.8.8\n'
run_gen
assert_file_eq "$OUT" 'server=/ok.example.com/77.88.8.8
'
end

# 7. empty list writes empty conf; creation of the file is a change -> restart
begin "empty list writes empty conf"
write_list '# only comments\n\n'
run_gen
assert_file_eq "$OUT" ''
assert_flag_set
rm -f "$FLAG"
run_gen
assert_flag_unset
end

# 8. conf-dir marker added to dnsmasq.conf exactly once
begin "conf-dir marker idempotent"
write_list 'example.com 77.88.8.8\n'
printf '# main dnsmasq conf\n' > "$DCONF"
run_gen
run_gen
assert_file_contains "$DCONF" 'conf-dir='"$CONFDIR"
if [ "$(grep -c 'conf-dir=' "$DCONF")" = "1" ]; then assert_ok; else assert_fail "conf-dir line duplicated"; fi
end

# 9. no restart when nothing changed
begin "no restart when unchanged"
write_list 'example.com 77.88.8.8\n'
run_gen
assert_flag_set
rm -f "$FLAG"
run_gen
assert_flag_unset
end

# 10. restart triggered when marker added even if records unchanged
begin "restart when marker added"
write_list 'example.com 77.88.8.8\n'
printf '# main dnsmasq conf\n' > "$DCONF"
run_gen
rm -f "$FLAG"
printf '# main dnsmasq conf\n' > "$DCONF"
run_gen
assert_flag_set
end

# 11. missing list file aborts without touching output
begin "missing list aborts"
write_list 'example.com 77.88.8.8\n'
run_gen
assert_file_exists "$OUT"
printf 'sentinel\n' > "$OUT"
rm -f "$LIST"
if run_gen; then assert_fail "expected non-zero exit on missing list"; else assert_ok; fi
assert_file_eq "$OUT" 'sentinel
'
end

# 12. dry-run touches nothing
begin "dry-run touches nothing"
write_list 'example.com 77.88.8.8\n'
DNS_OVERRIDE_LIST="$LIST" \
DNS_OVERRIDE_OUT="$OUT" \
DNS_OVERRIDE_CONF_DIR="$CONFDIR" \
DNS_OVERRIDE_DNSMASQ_CONF="$DCONF" \
DNS_OVERRIDE_RESTART_CMD=': > "$FLAG"' \
DNS_OVERRIDE_DRY_RUN=1 \
"$SH_BIN" "$GEN"
if [ -d "$CONFDIR" ]; then assert_fail "conf dir created in dry-run"; else assert_ok; fi
assert_file_lacks "$DCONF" 'conf-dir='
assert_flag_unset
end

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
