#!/bin/bash
# Build Latch and package a compressed, drag-to-Applications DMG.
set -euo pipefail

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
PROJECT="$ROOT/Latch.xcodeproj"
APP_NAME="Latch"
SCHEME="Latch"
DIST_DIR="${DIST_DIR:-$ROOT/dist}"
BUILD_DIR="$ROOT/.build-tools/dmg"
DERIVED_DATA="$ROOT/.derived-data/dmg"
IDENTITY="${SIGNING_IDENTITY:--}"
NOTARY_PROFILE="${NOTARY_PROFILE:-LatchNotary}"
TEAM_ID="${DEVELOPMENT_TEAM:-}"
RELEASE=0
FORCE=0
LAYOUT=1
OUTPUT=""
WORK=""
MOUNT=""
DEVICE=""

usage() {
    cat <<'USAGE'
Usage: ./build.sh [options]

Without options, builds a universal, ad-hoc-signed DMG for local testing.
For a DMG that opens normally on other Macs, use --release (see README.md).

Options:
  --release              Require Developer ID signing and Apple notarization.
  --identity NAME        Code-signing identity (default: - locally,
                         "Developer ID Application" for --release).
  --team-id ID           Apple Developer Team ID for a release build.
  --notary-profile NAME  notarytool Keychain profile (default: LatchNotary).
  --output PATH          DMG destination (default: dist/Latch-VERSION.dmg
                         for release, dist/Latch-VERSION-local.dmg locally).
  --force                Replace an existing DMG at the output path.
  --no-layout            Do not ask Finder to arrange the installer window.
  -h, --help             Show this help.

Environment:
  DEVELOPER_DIR             Xcode's Contents/Developer directory.
  DIST_DIR                  Default directory for the DMG.
  SIGNING_IDENTITY          Same as --identity.
  DEVELOPMENT_TEAM          Same as --team-id.
  NOTARY_PROFILE            Same as --notary-profile.
  APP_STORE_CONNECT_API_KEY_PATH, APP_STORE_CONNECT_API_KEY_ID,
  APP_STORE_CONNECT_API_ISSUER_ID
                           Optional App Store Connect API credentials used
                           by --release instead of --notary-profile.

Examples:
  ./build.sh
  ./build.sh --release --team-id ABCDE12345 --notary-profile LatchNotary
  ./build.sh --no-layout --force
USAGE
}

fail() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}

detach_image() {
    if [ -n "$DEVICE" ]; then
        diskutil eject "$DEVICE" >/dev/null 2>&1 || printf 'Warning: Could not eject %s. Close Finder and eject it manually.\n' "$DEVICE" >&2
        DEVICE=""
    fi
    if [ -n "$MOUNT" ] && [ -d "$MOUNT" ]; then
        diskutil unmount "$MOUNT" >/dev/null 2>&1 || true
        rmdir "$MOUNT" 2>/dev/null || true
    fi
    MOUNT=""
}

cleanup() {
    detach_image
}
trap cleanup EXIT INT TERM

mount_image() {
    local image="$1"
    local mount_point="$2"
    local read_only="${3:-}"
    local attach_args=(image attach --nobrowse --mountPoint "$mount_point")
    if [ "$read_only" = "readonly" ]; then
        attach_args+=(--readOnly)
    fi
    attach_args+=("$image")
    MOUNT="$mount_point"
    mkdir "$MOUNT"
    # Read only the outer disk created by this invocation, never an arbitrary disk.
    DEVICE=$(diskutil "${attach_args[@]}" | awk '/GUID_partition_scheme/{sub("^/dev/", "", $1); print $1; exit}')
    case "$DEVICE" in disk[0-9]*) ;; *) fail "Could not identify the mounted image device." ;; esac
    [ -d "$MOUNT" ] || fail "The image was not mounted at $MOUNT."
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --release) RELEASE=1 ;;
        --identity) [ "$#" -ge 2 ] || fail "--identity needs a value"; IDENTITY="$2"; shift ;;
        --team-id) [ "$#" -ge 2 ] || fail "--team-id needs a value"; TEAM_ID="$2"; shift ;;
        --notary-profile) [ "$#" -ge 2 ] || fail "--notary-profile needs a value"; NOTARY_PROFILE="$2"; shift ;;
        --output) [ "$#" -ge 2 ] || fail "--output needs a value"; OUTPUT="$2"; shift ;;
        --force) FORCE=1 ;;
        --no-layout) LAYOUT=0 ;;
        -h|--help) usage; exit 0 ;;
        *) fail "Unknown option: $1 (try --help)" ;;
    esac
    shift
done

[ "$(uname -s)" = "Darwin" ] || fail "This script must run on macOS."
[ -d "$PROJECT" ] || fail "Expected $PROJECT next to build.sh."
for tool in xcodebuild xcrun codesign hdiutil diskutil ditto plutil osascript; do
    command -v "$tool" >/dev/null 2>&1 || fail "Required tool not found: $tool"
done

# Honor DEVELOPER_DIR, otherwise use the selected Xcode or a locally named beta.
if [ -z "${DEVELOPER_DIR:-}" ]; then
    SELECTED=$(xcode-select -p 2>/dev/null || true)
    if [ -d "$SELECTED/usr/bin" ] && [ -x "$SELECTED/usr/bin/xcodebuild" ]; then
        export DEVELOPER_DIR="$SELECTED"
    else
        for candidate in /Applications/Xcode.app /Applications/Xcode-beta.app /Applications/Xcode-*.app; do
            if [ -x "$candidate/Contents/Developer/usr/bin/xcodebuild" ]; then
                export DEVELOPER_DIR="$candidate/Contents/Developer"
                break
            fi
        done
    fi
fi
[ -n "${DEVELOPER_DIR:-}" ] && [ -x "$DEVELOPER_DIR/usr/bin/xcodebuild" ] || \
    fail "Full Xcode is required. Set DEVELOPER_DIR to its Contents/Developer directory."

if [ "$RELEASE" -eq 1 ]; then
    if [ "$IDENTITY" = "-" ]; then
        IDENTITY="Developer ID Application"
    fi
    if ! security find-identity -v -p codesigning | grep -F "$IDENTITY" >/dev/null; then
        cat >&2 <<EOF
Error: No valid "$IDENTITY" signing identity was found.
Install a Developer ID Application certificate in your login Keychain.
In Xcode: Settings > Accounts > select your team > Manage Certificates > + > Developer ID.
This is separate from an Apple Development certificate. Then rerun --release.
EOF
        exit 1
    fi
fi

case "$BUILD_DIR" in "$ROOT"/.build-tools/*) ;; *) fail "Unsafe build directory" ;; esac
case "$DERIVED_DATA" in "$ROOT"/.derived-data/*) ;; *) fail "Unsafe DerivedData directory" ;; esac
mkdir -p "$DIST_DIR"
DIST_DIR=$(CDPATH= cd -- "$DIST_DIR" && pwd)
if [ -z "$OUTPUT" ]; then
    # Read the version through xcodebuild rather than duplicating it here.
    VERSION=$(xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release \
        -showBuildSettings 2>/dev/null | awk -F ' = ' '/^    MARKETING_VERSION =/{print $2; exit}')
    [ -n "$VERSION" ] || fail "Could not read MARKETING_VERSION."
    if [ "$RELEASE" -eq 1 ]; then
        OUTPUT="$DIST_DIR/$APP_NAME-$VERSION.dmg"
    else
        OUTPUT="$DIST_DIR/$APP_NAME-$VERSION-local.dmg"
    fi
else
    case "$OUTPUT" in /*) ;; *) OUTPUT="$PWD/$OUTPUT" ;; esac
fi
case "$OUTPUT" in *.dmg) ;; *) fail "Output must have a .dmg extension" ;; esac
case "$OUTPUT" in "$ROOT"/.build-tools/*|"$ROOT"/.derived-data/*) fail "Output must be outside build directories" ;; esac
mkdir -p "$(dirname "$OUTPUT")"
[ ! -e "$OUTPUT" ] || [ "$FORCE" -eq 1 ] || fail "$OUTPUT already exists. Use --force to replace it."

rm -rf "$BUILD_DIR" "$DERIVED_DATA"
mkdir -p "$BUILD_DIR/app" "$BUILD_DIR/stage" "$DERIVED_DATA"
WORK="$BUILD_DIR"
APP="$WORK/app/$APP_NAME.app"
BUILT_APP="$DERIVED_DATA/Build/Products/Release/$APP_NAME.app"

printf 'Building Latch (Release, Apple silicon + Intel)...\n'
BUILD_ARGS=(
    -project "$PROJECT" -scheme "$SCHEME" -configuration Release
    -destination 'generic/platform=macOS' -derivedDataPath "$DERIVED_DATA"
    ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO
)
if [ "$RELEASE" -eq 1 ]; then
    BUILD_ARGS+=(CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=$IDENTITY")
    if [ -n "$TEAM_ID" ]; then
        BUILD_ARGS+=("DEVELOPMENT_TEAM=$TEAM_ID")
    fi
else
    BUILD_ARGS+=(CODE_SIGNING_ALLOWED=NO)
fi
xcodebuild "${BUILD_ARGS[@]}" build
[ -d "$BUILT_APP" ] || fail "Build did not produce $BUILT_APP"
ditto "$BUILT_APP" "$APP"

# The local mode is ad-hoc signed after compilation, with the sandbox intact.
if [ "$RELEASE" -eq 0 ]; then
    codesign --force --sign - --options runtime \
        --entitlements "$ROOT/Latch/Latch.entitlements" "$APP"
fi
codesign --verify --deep --strict --verbose=2 "$APP"
if [ "$RELEASE" -eq 1 ]; then
    codesign -dv --verbose=4 "$APP" 2>&1 | grep -F 'Developer ID Application' >/dev/null || \
        fail "The packaged app is not Developer ID signed."
fi

# `lipo -archs` returns a space-separated list on one line.
lipo -archs "$APP/Contents/MacOS/$APP_NAME" | grep -E '(^| )arm64( |$)' >/dev/null || fail "Missing arm64 executable."
lipo -archs "$APP/Contents/MacOS/$APP_NAME" | grep -E '(^| )x86_64( |$)' >/dev/null || fail "Missing x86_64 executable."

# Stage only the app and the drag destination; never include build artifacts.
ditto "$APP" "$BUILD_DIR/stage/$APP_NAME.app"
ln -s /Applications "$BUILD_DIR/stage/Applications"
VOLUME_NAME="$APP_NAME"
if [ -d "/Volumes/$VOLUME_NAME" ]; then
    fail "/Volumes/$VOLUME_NAME is already mounted. Eject that volume before packaging."
fi

printf 'Creating the drag-to-Applications disk image...\n'
# diskutil is the supported disk-image interface on macOS 27 and later.
diskutil image create from --format RAW --volumeName "$VOLUME_NAME" \
    "$BUILD_DIR/stage" "$WORK/layout.dmg"
mount_image "$WORK/layout.dmg" "$WORK/mounted"

if [ "$LAYOUT" -eq 1 ]; then
    # Finder owns its saved window settings. This does not use UI scripting.
    if ! osascript <<EOF
        tell application "Finder"
            tell disk "$VOLUME_NAME"
                open
                delay 1
                set current view of container window to icon view
                set toolbar visible of container window to false
                set statusbar visible of container window to false
                set bounds of container window to {160, 160, 820, 520}
                set viewOptions to the icon view options of container window
                set arrangement of viewOptions to not arranged
                set icon size of viewOptions to 128
                set text size of viewOptions to 14
                set position of item "$APP_NAME.app" of container window to {190, 190}
                set position of item "Applications" of container window to {470, 190}
                update without registering applications
                delay 1
                close
            end tell
        end tell
EOF
    then
        printf 'Warning: Finder layout could not be applied. The app and Applications link are still valid.\n' >&2
        printf '         Run in an unlocked desktop session, or use --no-layout to skip this step.\n' >&2
    fi
fi
sync
detach_image

TEMP_OUTPUT="$WORK/$APP_NAME-compressed.dmg"
diskutil image create from --format ULFO "$WORK/layout.dmg" "$TEMP_OUTPUT"
hdiutil verify "$TEMP_OUTPUT"

if [ "$RELEASE" -eq 1 ]; then
    printf 'Signing and submitting the DMG for notarization...\n'
    codesign --force --sign "$IDENTITY" --timestamp "$TEMP_OUTPUT"
    NOTARY_ARGS=(submit "$TEMP_OUTPUT" --wait --timeout 1h)
    if [ -n "${APP_STORE_CONNECT_API_KEY_PATH:-}" ] || [ -n "${APP_STORE_CONNECT_API_KEY_ID:-}" ] || [ -n "${APP_STORE_CONNECT_API_ISSUER_ID:-}" ]; then
        [ -n "${APP_STORE_CONNECT_API_KEY_PATH:-}" ] && [ -n "${APP_STORE_CONNECT_API_KEY_ID:-}" ] && [ -n "${APP_STORE_CONNECT_API_ISSUER_ID:-}" ] || \
            fail "Set all three APP_STORE_CONNECT_API_KEY_PATH, APP_STORE_CONNECT_API_KEY_ID and APP_STORE_CONNECT_API_ISSUER_ID."
        NOTARY_ARGS+=(--key "$APP_STORE_CONNECT_API_KEY_PATH" --key-id "$APP_STORE_CONNECT_API_KEY_ID" --issuer "$APP_STORE_CONNECT_API_ISSUER_ID")
    else
        NOTARY_ARGS+=(--keychain-profile "$NOTARY_PROFILE")
    fi
    xcrun notarytool "${NOTARY_ARGS[@]}"
    xcrun stapler staple "$TEMP_OUTPUT"
    xcrun stapler validate "$TEMP_OUTPUT"
fi

mv -f "$TEMP_OUTPUT" "$OUTPUT"

# Mount the final image read-only and check the actual shareable payload.
mount_image "$OUTPUT" "$WORK/verify" readonly
[ -d "$MOUNT/$APP_NAME.app" ] || fail "The final DMG does not contain $APP_NAME.app."
[ -L "$MOUNT/Applications" ] && [ "$(readlink "$MOUNT/Applications")" = "/Applications" ] || \
    fail "The final DMG does not contain a valid Applications shortcut."
codesign --verify --deep --strict "$MOUNT/$APP_NAME.app"
if [ "$RELEASE" -eq 1 ]; then
    xcrun stapler validate "$MOUNT/$APP_NAME.app"
    spctl -a -t exec -vv "$MOUNT/$APP_NAME.app"
fi
detach_image

CHECKSUM=$(shasum -a 256 "$OUTPUT" | awk '{print $1}')
SIZE=$(du -h "$OUTPUT" | awk '{print $1}')
printf '\nCreated: %s\nSize: %s\nSHA-256: %s\n' "$OUTPUT" "$SIZE" "$CHECKSUM"
if [ "$RELEASE" -eq 1 ]; then
    printf 'Release verified: universal app, Developer ID signature, notarized and stapled.\n'
    printf 'Share the DMG file itself; do not upload anything automatically.\n'
else
    cat <<'EOF'
Local DMG verified: universal app and drag-to-Applications shortcut.
This is NOT notarized: Gatekeeper will warn/block it on other Macs.
For public sharing, configure a Developer ID certificate and notarization,
then run ./build.sh --release. See README.md for the one-time setup.
EOF
fi
