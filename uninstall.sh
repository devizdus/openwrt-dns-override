#!/bin/sh
# uninstall.sh — remove openwrt-dns-override and restore dnsmasq state

set -e

GEN="/usr/bin/dns-override-generate"
LIST="/etc/dnsmasq-overrides.list"
CONF_DIR="/etc/dnsmasq.d"
CONF_DIR_LINE="conf-dir=${CONF_DIR}"

echo "=== dns-override uninstall ==="

echo "1. Keeping a backup of your records..."
[ -f "$LIST" ] && cp "$LIST" "$LIST.bak" && echo "    backup: $LIST.bak"

echo "2. Removing files..."
rm -f "$GEN"
rm -f /usr/lib/lua/luci/controller/dns-override.lua
rm -f /usr/lib/lua/luci/view/dns_override.htm
rm -f /usr/lib/lua/luci/po/ru/dns-override.po
rm -f "$CONF_DIR/dns-override.conf"

echo "3. Removing conf-dir hook from /etc/dnsmasq.conf..."
if [ -f /etc/dnsmasq.conf ] && grep -Eq "^${CONF_DIR_LINE}[[:space:]]*$" /etc/dnsmasq.conf; then
    grep -Ev "^${CONF_DIR_LINE}[[:space:]]*$" /etc/dnsmasq.conf > /etc/dnsmasq.conf.tmp
    mv /etc/dnsmasq.conf.tmp /etc/dnsmasq.conf
fi

echo "4. Restarting services..."
rm -rf /tmp/luci-indexcache* 2>/dev/null || true
/etc/init.d/rpcd restart 2>/dev/null || true
/etc/init.d/dnsmasq restart 2>/dev/null || true

echo ""
echo "=== Done ==="
echo "Your records were saved to $LIST.bak and can be deleted manually."
