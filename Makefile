.PHONY: all apple project build frameworks check-signing-identity debug-signing
.PHONY: linux windows bundle verify release clean

.EXPORT_ALL_VARIABLES:

OPENSSL_VERSION=3.6.5
MARKETING_VERSION=3.6.5000
IPHONEOS_DEPLOYMENT_VERSION=15.0
MACOSX_DEPLOYMENT_TARGET=12.0
XROS_DEPLOYMENT_VERSION=1.0
APPLETVOS_DEPLOYMENT_VERSION=15.0
WATCHOS_DEPLOYMENT_VERSION=9.0

CWD := $(abspath $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST))))))

# Signing identity detection is Apple-only.
ifeq ($(shell uname -s),Darwin)
TEMP_IDENTITIES_FILE := $(shell mktemp)
SECURITY_OUTPUT := $(shell security find-identity -v -p codesigning 2>/dev/null | grep "Apple Distribution" | sort -u > $(TEMP_IDENTITIES_FILE))
APPLE_DIST_COUNT := $(shell cut -d '"' -f 2 $(TEMP_IDENTITIES_FILE) | sort -u | wc -l | tr -d ' ')
ifndef SIGNING_IDENTITY
    ifeq ($(APPLE_DIST_COUNT),1)
        SIGNING_IDENTITY := $(shell cut -d '"' -f 2 $(TEMP_IDENTITIES_FILE) | sort -u)
    endif
endif
endif

# Apple platform: rebuild static libraries and the XCFramework (upstream pipeline).
all: check-signing-identity project build frameworks

apple: all

project: check-signing-identity
ifdef SIGNING_IDENTITY
	$(eval TEAM_ID := $(shell echo "$(SIGNING_IDENTITY)" | grep -o '([A-Z0-9]\+)' | tr -d '()'))
	@if [ -z "$(TEAM_ID)" ]; then \
		echo "Error: Could not extract Team ID from signing identity: $(SIGNING_IDENTITY)"; \
		exit 1; \
	fi
	TUIST_DEVELOPMENT_TEAM="$(TEAM_ID)" TUIST_MARKETING_VERSION="$(MARKETING_VERSION)" tuist generate --no-open --no-binary-cache -p $(CWD)
else
	@echo "Error: SIGNING_IDENTITY is not set. Cannot update Project.swift."
	@exit 1
endif

build:
	$(CWD)/scripts/build.sh

frameworks:
	$(CWD)/scripts/create-frameworks.sh "$(SIGNING_IDENTITY)"

check-signing-identity:
ifdef SIGNING_IDENTITY
	@if ! security find-identity -v -p codesigning | grep -q "$(SIGNING_IDENTITY)"; then \
		echo "Error: The specified signing identity does not exist in keychain: \"$(SIGNING_IDENTITY)\""; \
		exit 1; \
	fi
	$(eval TEAM_ID := $(shell echo "$(SIGNING_IDENTITY)" | grep -o '([A-Z0-9]\+)' | tr -d '()'))
	@if [ -z "$(TEAM_ID)" ]; then \
		echo "Error: Could not extract Team ID from signing identity: $(SIGNING_IDENTITY)"; \
		exit 1; \
	fi
	@echo "Using signing identity: $(SIGNING_IDENTITY) (Team ID: $(TEAM_ID))"
else
	@echo "Error: No signing identity specified or auto-detected."
	@echo "Please set SIGNING_IDENTITY=\"Apple Distribution: YourCompany (TEAMID)\""
	@exit 1
endif

debug-signing:
	@echo "Currently selected identity: $(SIGNING_IDENTITY)"

# Linux: build x86_64 + aarch64 static libraries (Docker on macOS, native on Linux).
linux:
ifeq ($(shell uname -s),Darwin)
	docker run --rm -v "$(CWD):/work" -w /work swift:6.3-jammy ./scripts/build-linux.sh
else
	$(CWD)/scripts/build-linux.sh
endif

# Windows: run in PowerShell with Visual Studio + Strawberry Perl + NASM installed.
windows:
	powershell -NoProfile -ExecutionPolicy Bypass -File "$(CWD)\scripts\build-windows.ps1" -Arch x64
	powershell -NoProfile -ExecutionPolicy Bypass -File "$(CWD)\scripts\build-windows.ps1" -Arch arm64

# Assemble the SE-0482 artifact bundle from staged platform outputs.
bundle:
	$(CWD)/scripts/package-artifactbundle.sh --zip

verify:
	swift package --disable-sandbox --package-path "$(CWD)" dump-package > /dev/null
	swift build --disable-sandbox --package-path "$(CWD)/Integration-Examples/SwiftPM"

release:
	@echo "Creating/updating release $(MARKETING_VERSION)..."
	$(CWD)/scripts/package-release-assets.sh
	@if gh release view "$(MARKETING_VERSION)" >/dev/null 2>&1; then \
		gh release upload "$(MARKETING_VERSION)" --clobber \
			"Artifacts/OpenSSL.xcframework.zip#OpenSSL.xcframework.zip" \
			"Artifacts/OpenSSL.artifactbundle.zip#OpenSSL.artifactbundle.zip" \
			"Artifacts/release/checksums.txt#checksums.txt"; \
	else \
		gh release create "$(MARKETING_VERSION)" \
			--title "OpenSSL $(MARKETING_VERSION)" \
			--notes "OpenSSL $(OPENSSL_VERSION) for Apple, Linux and Windows (see checksums.txt)" \
			"Artifacts/OpenSSL.xcframework.zip#OpenSSL.xcframework.zip" \
			"Artifacts/OpenSSL.artifactbundle.zip#OpenSSL.artifactbundle.zip" \
			"Artifacts/release/checksums.txt#checksums.txt"; \
	fi

clean:
	rm -rf "$(CWD)/build"
