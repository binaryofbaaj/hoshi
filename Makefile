SWIFTC ?= xcrun swiftc
PREFIX ?= $(HOME)/.local
export MACOSX_DEPLOYMENT_TARGET = 13.0
COMMON = -swift-version 5 -O -parse-as-library -module-cache-path .build/module-cache
SOURCES := $(wildcard Sources/*.swift)

.build/hoshi: $(SOURCES) Makefile
	@mkdir -p .build
	$(SWIFTC) -target $(shell uname -m)-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o $@

# One binary for Apple Silicon and Intel Macs, packaged as the installer expects.
.PHONY: dist install uninstall
dist: $(SOURCES) Makefile
	@mkdir -p .build/universal
	$(SWIFTC) -target arm64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o .build/universal/hoshi-arm64
	$(SWIFTC) -target x86_64-apple-macosx$(MACOSX_DEPLOYMENT_TARGET) $(COMMON) $(SOURCES) -o .build/universal/hoshi-x86_64
	lipo -create .build/universal/hoshi-arm64 .build/universal/hoshi-x86_64 -output .build/universal/hoshi
	codesign --force --sign - .build/universal/hoshi
	@rm -rf dist && mkdir -p dist/hoshi/bin && cp .build/universal/hoshi dist/hoshi/bin/
	tar -czf dist/hoshi-macos.tar.gz -C dist hoshi
	@shasum -a 256 dist/hoshi-macos.tar.gz

install: .build/hoshi
	mkdir -p "$(PREFIX)/bin"
	cp .build/hoshi "$(PREFIX)/bin/hoshi"
	@echo "Installed: $(PREFIX)/bin/hoshi"

uninstall:
	rm -f "$(PREFIX)/bin/hoshi"
