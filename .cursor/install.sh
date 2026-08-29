#!/usr/bin/env bash
# Idempotent Cloud Agent bootstrap for the Codeg Android app.
#
# GitHub CI relies on the Android SDK preinstalled on the hosted runners, so the
# repository ships no SDK setup of its own. Cloud Agent VMs start from a generic
# image without an Android SDK, so this script installs the pieces the Gradle
# build needs (command-line tools, platform 36, build-tools, platform-tools),
# accepts the licenses, and points the build at the SDK via local.properties.
#
# It is safe to re-run: every step is skipped when its output already exists.
set -euo pipefail

ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/android-sdk}"
CMDLINE_TOOLS_VERSION="11076708"
PLATFORM="platforms;android-36"
BUILD_TOOLS="build-tools;35.0.0"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

log() { printf '[install] %s\n' "$*"; }

install_cmdline_tools() {
  local dest="$ANDROID_SDK_ROOT/cmdline-tools/latest"
  if [[ -x "$dest/bin/sdkmanager" ]]; then
    log "command-line tools already present at $dest"
    return
  fi
  log "installing Android command-line tools"
  local zip
  zip="$(mktemp /tmp/cmdline-tools.XXXXXX.zip)"
  curl -fsSL -o "$zip" \
    "https://dl.google.com/android/repository/commandlinetools-linux-${CMDLINE_TOOLS_VERSION}_latest.zip"
  mkdir -p "$ANDROID_SDK_ROOT/cmdline-tools"
  local tmp
  tmp="$(mktemp -d)"
  unzip -q "$zip" -d "$tmp"
  rm -rf "$dest"
  mv "$tmp/cmdline-tools" "$dest"
  rm -rf "$tmp" "$zip"
}

main() {
  command -v curl >/dev/null || { echo "curl is required" >&2; exit 1; }
  command -v unzip >/dev/null || { echo "unzip is required" >&2; exit 1; }

  mkdir -p "$ANDROID_SDK_ROOT"
  install_cmdline_tools

  local sdkmanager="$ANDROID_SDK_ROOT/cmdline-tools/latest/bin/sdkmanager"
  export ANDROID_SDK_ROOT ANDROID_HOME="$ANDROID_SDK_ROOT"

  log "accepting SDK licenses"
  yes | "$sdkmanager" --licenses >/dev/null 2>&1 || true

  log "installing platform-tools, $PLATFORM, $BUILD_TOOLS"
  "$sdkmanager" "platform-tools" "$PLATFORM" "$BUILD_TOOLS" >/dev/null

  log "writing $PROJECT_DIR/local.properties"
  printf 'sdk.dir=%s\n' "$ANDROID_SDK_ROOT" > "$PROJECT_DIR/local.properties"

  log "priming Gradle dependencies"
  (cd "$PROJECT_DIR" && ./gradlew --no-daemon help >/dev/null)

  log "done. Android SDK ready at $ANDROID_SDK_ROOT"
}

main "$@"
