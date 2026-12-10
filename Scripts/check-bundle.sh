#!/bin/sh
# Fails if the built app is missing something it can't run properly without.
set -eu
plist="$1/Contents/Info.plist"
get() { plutil -extract "$1" raw "$plist" 2>/dev/null || true; }
[ "$(get CFBundleIdentifier)" = com.jasonskinner.ramble-flow ] || { echo "error: wrong bundle ID" >&2; exit 1; }
[ "$(get LSUIElement)" = true ] || { echo "error: LSUIElement is not set" >&2; exit 1; }
[ -n "$(get NSMicrophoneUsageDescription)" ] || { echo "error: no microphone usage text" >&2; exit 1; }
