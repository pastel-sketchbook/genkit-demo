#!/usr/bin/env bash
set -euo pipefail

# Boot and open an iOS Simulator.
# Usage:
#   ./scripts/open-simulator.sh              # boots the default (first available iPhone)
#   ./scripts/open-simulator.sh "iPhone 17 Pro"  # boots a specific device by name

DEVICE_NAME="${1:-}"

if [[ -z "$DEVICE_NAME" ]]; then
  # Pick the first available iPhone simulator
  DEVICE_NAME=$(xcrun simctl list devices available \
    | grep -m1 'iPhone' \
    | sed 's/^ *//' \
    | sed 's/ (.*//')
fi

if [[ -z "$DEVICE_NAME" ]]; then
  echo "Error: no available iPhone simulator found." >&2
  exit 1
fi

UDID=$(xcrun simctl list devices available \
  | grep "$DEVICE_NAME" \
  | head -1 \
  | grep -oE '[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}')

if [[ -z "$UDID" ]]; then
  echo "Error: simulator '$DEVICE_NAME' not found." >&2
  echo "Available devices:"
  xcrun simctl list devices available | grep -E '^\s+\w'
  exit 1
fi

echo "Booting $DEVICE_NAME ($UDID)..."
xcrun simctl boot "$UDID" 2>/dev/null || true
open -a Simulator
echo "Simulator ready."
