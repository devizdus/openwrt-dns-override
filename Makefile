NAME    := openwrt-dns-override
VERSION := 1.0.0
SH      ?= sh
ROUTER  ?= root@192.168.1.1

SCRIPTS := files/usr/bin/dns-override-generate install.sh uninstall.sh tests/run-tests.sh

.PHONY: help lint test check package install-remote clean

help:
	@echo "Targets:"
	@echo "  lint           shell syntax check of all scripts"
	@echo "  test           run test suite (SH=sh by default, try SH=/bin/dash)"
	@echo "  check          lint + test"
	@echo "  package        build dist/$(NAME)-$(VERSION).tar.gz"
	@echo "  install-remote install on router over ssh (ROUTER=root@192.168.1.1)"
	@echo "  clean          remove dist/"

lint:
	@set -e; for f in $(SCRIPTS); do echo "  SH $$f"; $(SH) -n "$$f"; done

test:
	@SH=$(SH) tests/run-tests.sh

check: lint test

package:
	mkdir -p dist
	tar czf dist/$(NAME)-$(VERSION).tar.gz \
		--exclude='./dist' --exclude='./.git' \
		--transform 's,^\.,$(NAME)-$(VERSION),' .
	@echo "dist/$(NAME)-$(VERSION).tar.gz"

install-remote:
	tar czf - --exclude='./dist' --exclude='./.git' . | \
		ssh $(ROUTER) 'rm -rf /tmp/dns-override && mkdir -p /tmp/dns-override && tar xzf - -C /tmp/dns-override && sh /tmp/dns-override/install.sh'

clean:
	rm -rf dist
