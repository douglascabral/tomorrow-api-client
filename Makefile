GO ?= go
NPM ?= npm
WAILS ?= wails3
LIZARD ?= lizard
LIZARD_DUPLICATE_RATE ?= 5
GITLEAKS ?= gitleaks
TRIVY ?= trivy

FRONTEND_DIR := src/frontend
GO_DIR := src
BUILD_DIR := build
BINARY := $(BUILD_DIR)/tomorrow
LINUX_SHARE_DIR := $(BUILD_DIR)/share
LINUX_DESKTOP_ENTRY := $(LINUX_SHARE_DIR)/applications/org.tomorrow.Tomorrow.desktop
PACKAGE_VERSION ?= 1.1.0
PACKAGE_ROOT := $(BUILD_DIR)/linux-deb-root
APP_ICON_SIZES := 16 32 48 128 256
RELEASE_ICONS := $(BUILD_DIR)/release-icons
APP_NAME := Tomorrow API Client
WINDOWS_INFO := $(BUILD_DIR)/windows/info.json
IOS_DEVICE ?=
IOS_TEAM ?=
IOS_BUNDLE_ID ?= org.tomorrow.Tomorrow
IOS_APP := $(BUILD_DIR)/ios/Build/Products/Release-iphoneos/Tomorrow.app
IOS_IPAD_FILTER := hardwareProperties.deviceType == 'iPad' AND hardwareProperties.reality == 'physical' AND connectionProperties.pairingState == 'paired'
XCODEBUILD_IOS = xcodebuild -project src/ios/Tomorrow.xcodeproj -scheme Tomorrow -derivedDataPath $(BUILD_DIR)/ios MARKETING_VERSION=$(PACKAGE_VERSION) CURRENT_PROJECT_VERSION=$(PACKAGE_VERSION)
WINDOWS_RESOURCE := $(GO_DIR)/tomorrow_windows_amd64.syso

.DEFAULT_GOAL := help
.PHONY: frontend-build release-icons help install dev frontend-dev storybook build-storybook build linux-desktop-data build-windows build-macos build-ipados install-ios package-macos package-linux-deb release run test check e2e lint security clean

help: ## Show available commands
	@awk 'BEGIN {FS = ":.*##"; print "Tomorrow development commands:"} /^[a-zA-Z0-9_-]+:.*##/ {printf "  %-16s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

install: ## Install frontend dependencies from the lockfile
	$(NPM) --prefix $(FRONTEND_DIR) ci

dev: ## Start the frontend development server
	$(NPM) --prefix $(FRONTEND_DIR) run dev

frontend-dev: dev ## Alias for dev

storybook: ## Start the frontend component documentation
	$(NPM) --prefix $(FRONTEND_DIR) run storybook

build-storybook: ## Build the frontend component documentation
	$(NPM) --prefix $(FRONTEND_DIR) run build-storybook

frontend-build:
	$(NPM) --prefix $(FRONTEND_DIR) run build

build: frontend-build ## Build the frontend and desktop application
	mkdir -p $(BUILD_DIR)
	cd $(GO_DIR) && $(GO) build -o ../$(BINARY) .
	$(MAKE) linux-desktop-data

linux-desktop-data: ## Prepare Linux desktop metadata and icon theme assets
	mkdir -p $(LINUX_SHARE_DIR)/applications
	sed 's|@EXEC_PATH@|$(abspath $(BINARY))|g' src/linux/org.tomorrow.Tomorrow.desktop > $(LINUX_DESKTOP_ENTRY)
	for size in $(APP_ICON_SIZES); do \
		icon_dir="$(LINUX_SHARE_DIR)/icons/hicolor/$${size}x$${size}/apps"; \
		mkdir -p "$$icon_dir"; \
		cp "src/icons/tomorrow-$${size}.png" "$$icon_dir/tomorrow.png"; \
	done

release-icons:
	mkdir -p $(RELEASE_ICONS)
	$(WAILS) generate icons -input src/icons/tomorrow-256.png -macfilename $(RELEASE_ICONS)/Tomorrow.icns -windowsfilename $(RELEASE_ICONS)/Tomorrow.ico

build-windows: frontend-build release-icons ## Build the Windows x64 executable with the application icon
	mkdir -p $(BUILD_DIR)/windows
	sed 's|@VERSION@|$(PACKAGE_VERSION)|g' src/windows/info.json > $(WINDOWS_INFO)
	$(WAILS) generate syso -arch amd64 -icon $(RELEASE_ICONS)/Tomorrow.ico -manifest src/windows/Tomorrow.exe.manifest -info $(WINDOWS_INFO) -out $(WINDOWS_RESOURCE)
	cd $(GO_DIR) && CGO_ENABLED=0 GOOS=windows GOARCH=amd64 $(GO) build -ldflags="-H windowsgui" -o "../$(BUILD_DIR)/windows/$(APP_NAME).exe" .

build-macos: frontend-build release-icons ## Package the macOS app with its icon for Intel and Apple Silicon
	set -eu; for arch in amd64 arm64; do \
		package_dir="$(BUILD_DIR)/macos/$$arch"; \
		contents="$$package_dir/$(APP_NAME).app/Contents"; \
		rm -rf "$$package_dir"; \
		mkdir -p "$$contents/MacOS" "$$contents/Resources"; \
		sed 's|@VERSION@|$(PACKAGE_VERSION)|g' src/macos/Info.plist > "$$contents/Info.plist"; \
		cp "$(RELEASE_ICONS)/Tomorrow.icns" "$$contents/Resources/Tomorrow.icns"; \
		(cd $(GO_DIR) && CGO_ENABLED=0 GOOS=darwin GOARCH=$$arch $(GO) build -tags=purego -o "../$$contents/MacOS/Tomorrow" .); \
	done

build-ipados: ## Build the iPad app for the iOS Simulator with Xcode
	$(XCODEBUILD_IOS) -destination 'generic/platform=iOS Simulator' build

install-ios: ## Build, sign and install the app on a paired iPad over Wi-Fi or USB
	@set -eu; \
	device='$(IOS_DEVICE)'; \
	if [ -z "$$device" ]; then \
		device=$$(xcrun devicectl list devices --filter "$(IOS_IPAD_FILTER)" --columns hardwareProperties.udid --hide-default-columns --hide-headers | grep -E '^[0-9A-Fa-f-]+ *$$' | tr -d ' ' || true); \
		[ "$$(echo "$$device" | grep -c .)" = 1 ] || { echo "Expected one paired iPad. List them with 'xcrun devicectl list devices' and set IOS_DEVICE=<identifier>." >&2; exit 1; }; \
	fi; \
	team='$(IOS_TEAM)'; \
	if [ -z "$$team" ]; then \
		team=$$(security find-certificate -c 'Apple Development' -p | openssl x509 -noout -subject -nameopt multiline | sed -n 's/.*organizationalUnitName *= *//p'); \
	fi; \
	[ -n "$$team" ] || { echo "No Apple Development certificate found. Add your account in Xcode or set IOS_TEAM=<team id>." >&2; exit 1; }; \
	$(XCODEBUILD_IOS) -destination "id=$$device" -allowProvisioningUpdates -allowProvisioningDeviceRegistration DEVELOPMENT_TEAM="$$team" PRODUCT_BUNDLE_IDENTIFIER='$(IOS_BUNDLE_ID)' build; \
	xcrun devicectl device install app --device "$$device" $(IOS_APP)

package-macos: build-macos ## Create macOS disk images with the app bundle and an Applications shortcut
	set -eu; for arch in amd64 arm64; do \
		package_dir="$(BUILD_DIR)/macos/$$arch"; \
		app="$$package_dir/$(APP_NAME).app"; \
		image="$(BUILD_DIR)/macos/Tomorrow-$(PACKAGE_VERSION)-$$arch.dmg"; \
		plutil -lint "$$app/Contents/Info.plist"; \
		codesign --force --sign - "$$app"; \
		codesign --verify --strict --verbose=2 "$$app"; \
		ln -sfn /Applications "$$package_dir/Applications"; \
		hdiutil create -ov -format UDZO -volname "$(APP_NAME)" -srcfolder "$$package_dir" "$$image"; \
		hdiutil verify "$$image"; \
		( \
			mount_dir=$$(mktemp -d); \
			trap 'rmdir "$$mount_dir"' EXIT; \
			hdiutil attach -readonly -nobrowse -mountpoint "$$mount_dir" "$$image"; \
			trap 'hdiutil detach "$$mount_dir"; rmdir "$$mount_dir"' EXIT; \
			codesign --verify --strict --verbose=2 "$$mount_dir/$(APP_NAME).app" \
		); \
	done

package-linux-deb: build ## Package the Linux x64 application as a .deb with desktop and icon assets
	@test "$$(uname -s):$$(uname -m)" = Linux:x86_64 || { echo "The amd64 .deb requires an x86-64 Linux host." >&2; exit 1; }
	mkdir -p $(PACKAGE_ROOT)/DEBIAN $(PACKAGE_ROOT)/usr/bin $(PACKAGE_ROOT)/usr/share/applications
	install -m 0755 $(BINARY) $(PACKAGE_ROOT)/usr/bin/tomorrow
	sed 's|@EXEC_PATH@|tomorrow|g' src/linux/org.tomorrow.Tomorrow.desktop > $(PACKAGE_ROOT)/usr/share/applications/org.tomorrow.Tomorrow.desktop
	for size in $(APP_ICON_SIZES); do \
		icon_dir="$(PACKAGE_ROOT)/usr/share/icons/hicolor/$${size}x$${size}/apps"; \
		mkdir -p "$$icon_dir"; \
		install -m 0644 "src/icons/tomorrow-$${size}.png" "$$icon_dir/tomorrow.png"; \
	done
	printf 'Package: tomorrow-api-client\nVersion: $(PACKAGE_VERSION)\nSection: devel\nPriority: optional\nArchitecture: amd64\nMaintainer: Tomorrow API Client\nDepends: libgtk-4-1, libwebkitgtk-6.0-4\nDescription: Offline-first HTTP API client\n' > $(PACKAGE_ROOT)/DEBIAN/control
	dpkg-deb --root-owner-group --build $(PACKAGE_ROOT) $(BUILD_DIR)/tomorrow_$(PACKAGE_VERSION)_amd64.deb

ifeq ($(shell uname -s),Darwin)
release: package-macos ## Build macOS release artifacts
else
release: build-windows package-linux-deb ## Build Windows and Linux release artifacts
endif

ifeq ($(shell uname -s),Linux)
run: build ## Build and run the desktop application
	XDG_DATA_DIRS="$(abspath $(LINUX_SHARE_DIR)):$${XDG_DATA_DIRS:-/usr/local/share:/usr/share}" ./$(BINARY)
else
run: build ## Build and run the desktop application
	./$(BINARY)
endif

test: frontend-build ## Run Go unit tests and frontend type checks
	cd $(GO_DIR) && $(GO) test ./...
	$(NPM) --prefix $(FRONTEND_DIR) run check

check: test build ## Run tests, type checks, and production build

e2e: ## Run Playwright end-to-end tests
	$(NPM) --prefix $(FRONTEND_DIR) run test:e2e

lint: ## Run the configured Lizard complexity and duplication checks
	@report=$$(mktemp); \
	trap 'rm -f "$$report"' EXIT; \
	if ! $(LIZARD) . --CCN 15 --length 50 --Threshold nloc=50 --arguments 5 --extension cognitive --CogC 15 --extension duplicate --warnings_only --ignore_warnings 0 --exclude 'src/frontend/node_modules/*' --exclude 'src/frontend/dist/*' --exclude './src/frontend/storybook-static/*' --exclude './src/frontend/test-results/*' --exclude './src/frontend/playwright-report/*' --exclude './src/frontend/coverage/*' --exclude './src/frontend/src/**/*.stories.ts' --exclude 'src/node_modules/*' --exclude 'build/*' --exclude '.env' --exclude '**/.env.*' > "$$report"; then \
		cat "$$report"; \
		exit 1; \
	fi; \
	cat "$$report"; \
	awk -v limit='$(LIZARD_DUPLICATE_RATE)' '/^Total duplicate rate:/ { rate = $$4; sub(/%$$/, "", rate); found = 1; if (rate > limit) { printf "Duplicate rate %.2f%% exceeds limit %.2f%%\n", rate, limit; failed = 1 } } END { if (!found) { print "Lizard duplicate rate was not reported"; exit 1 } if (failed) exit 1 }' "$$report"

security: ## Scan tracked source with Gitleaks and dependencies/configuration with Trivy
	GITLEAKS=$(GITLEAKS) TRIVY=$(TRIVY) ./scripts/security-scan.sh

clean: ## Remove generated build and frontend output
	rm -rf $(BUILD_DIR) $(FRONTEND_DIR)/dist $(WINDOWS_RESOURCE)
