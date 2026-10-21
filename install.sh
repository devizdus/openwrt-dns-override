#!/bin/sh
# install.sh — install openwrt-dns-override (per-domain DNS forwarders for dnsmasq)
# Requirements: OpenWRT 24.10, dnsmasq, LuCI (Lua runtime)

set -e

REPO="https://github.com/devizdus/openwrt-dns-override"
BRANCH="main"
TMP_DIR="/tmp/dns-override-install"
GEN="/usr/bin/dns-override-generate"
LIST="/etc/dnsmasq-overrides.list"
CONF_DIR="/etc/dnsmasq.d"
CONF_DIR_LINE="conf-dir=${CONF_DIR}"

fix_crlf_file() {
    f="$1"
    [ -f "$f" ] || return 0
    tr -d '\r' < "$f" > "$f.tmp" && mv "$f.tmp" "$f"
}

echo "=== dns-override install ==="

if ! [ -x /etc/init.d/dnsmasq ]; then
    echo "ERROR: dnsmasq init script not found. This package requires dnsmasq."
    exit 1
fi

echo "1. Downloading repository..."
rm -rf "$TMP_DIR"
mkdir -p "$TMP_DIR"
wget -q -O "$TMP_DIR/source.tar.gz" "${REPO}/archive/refs/heads/${BRANCH}.tar.gz"
tar xzf "$TMP_DIR/source.tar.gz" -C "$TMP_DIR"
SRC_DIR="$TMP_DIR/openwrt-dns-override-${BRANCH}"

echo "2. Installing generator script..."
cp "$SRC_DIR/files/usr/bin/dns-override-generate" "$GEN"
fix_crlf_file "$GEN"
chmod +x "$GEN"

echo "3. Installing default overrides list..."
if [ ! -f "$LIST" ]; then
    cp "$SRC_DIR/files/etc/dnsmasq-overrides.list" "$LIST"
else
    echo "    $LIST already exists, keeping current records"
fi
fix_crlf_file "$LIST"

echo "4. Installing LuCI page..."
mkdir -p /usr/lib/lua/luci/controller
cp "$SRC_DIR/luci/controller/dns-override.lua" /usr/lib/lua/luci/controller/dns-override.lua

mkdir -p /usr/lib/lua/luci/view
cp "$SRC_DIR/luci/view/dns_override.htm" /usr/lib/lua/luci/view/dns_override.htm

if [ -f "$SRC_DIR/luci/po/ru/dns_override.po" ]; then
    mkdir -p /usr/lib/lua/luci/po/ru
    cp "$SRC_DIR/luci/po/ru/dns_override.po" /usr/lib/lua/luci/po/ru/dns-override.po
fi

echo "5. Preparing dnsmasq integration..."
mkdir -p "$CONF_DIR"
if [ -f /etc/dnsmasq.conf ]; then
    fix_crlf_file /etc/dnsmasq.conf
    if ! grep -Eq "^${CONF_DIR_LINE}[[:space:]]*$" /etc/dnsmasq.conf; then
        echo "$CONF_DIR_LINE" >> /etc/dnsmasq.conf
        echo "    added '$CONF_DIR_LINE' to /etc/dnsmasq.conf"
    else
        echo "    conf-dir hook already present"
    fi
else
    echo "    WARNING: /etc/dnsmasq.conf not found, add '$CONF_DIR_LINE' manually"
fi

echo "6. Generating overrides..."
"$GEN"

echo "7. Cleaning temp files..."
rm -rf "$TMP_DIR"

echo "8. Restarting services..."
rm -rf /tmp/luci-indexcache* 2>/dev/null || true
/etc/init.d/rpcd restart 2>/dev/null || true
/etc/init.d/dnsmasq restart

echo ""
echo "=== Done ==="
echo "LuCI page: Network → DNS Overrides"
echo "Records file: $LIST"
echo "Generated conf: $CONF_DIR/dns-override.conf"
