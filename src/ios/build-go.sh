#!/bin/sh
# Xcode build phase: builds the frontend and the Go code as a static library.
set -eu

# Xcode started from the Dock does not inherit the shell PATH.
PATH="$PATH:/usr/local/go/bin:/opt/homebrew/bin:/opt/homebrew/opt/node@24/bin:/usr/local/bin"

cd "$SRCROOT/.."
npm --prefix frontend run build

target="arm64-apple-ios${IPHONEOS_DEPLOYMENT_TARGET}"
if [ "$PLATFORM_NAME" = iphonesimulator ]; then
	target="$target-simulator"
fi
flags="-isysroot $SDKROOT -target $target"

env GOOS=ios GOARCH=arm64 CGO_ENABLED=1 \
	CC="$(xcrun --sdk "$PLATFORM_NAME" --find clang)" \
	CGO_CFLAGS="$flags" CGO_LDFLAGS="$flags" \
	go build -buildmode=c-archive -tags ios,production -trimpath -buildvcs=false -ldflags="-w -s" \
	-o "$DERIVED_FILE_DIR/libtomorrow.a" .
