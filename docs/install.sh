#!/bin/sh
# Installs (or updates) Kettlebell Buddy: downloads the newest release, puts it in Applications and opens it.
#
#   curl -fsSL https://petermiles.github.io/kettlebuddy/install.sh | sh
#
# Files fetched this way don't get macOS's download quarantine flag, so there is no "can't verify the developer"
# warning and no trip to Privacy & Security. KBB_DEST=/some/folder installs somewhere else (used for testing).
set -eu

repo=petermiles/kettlebuddy
echo "Finding the newest Kettlebell Buddy…"
url=$(curl -fsSL "https://api.github.com/repos/$repo/releases/latest" |
    grep -o '"browser_download_url": *"[^"]*/KettlebellBuddy-[^"]*\.dmg"' | head -n 1 | sed 's/.*"\(https[^"]*\)"$/\1/')
if [ -z "$url" ]; then
    echo "Couldn't find the download. Get it from https://github.com/$repo/releases/latest instead."
    exit 1
fi

tmp=$(mktemp -d)
cleanup() {
    hdiutil detach -quiet "$tmp/disk" 2>/dev/null || true
    rm -rf "$tmp"
}
trap cleanup EXIT

echo "Downloading $(basename "$url")…"
curl -fL --progress-bar -o "$tmp/app.dmg" "$url"
hdiutil attach -nobrowse -readonly -quiet -mountpoint "$tmp/disk" "$tmp/app.dmg"

dest=${KBB_DEST:-/Applications}
if [ -z "${KBB_DEST:-}" ] && [ ! -w "$dest" ]; then dest="$HOME/Applications"; fi
mkdir -p "$dest"
app="$dest/Kettlebell Buddy.app"

if [ -z "${KBB_DEST:-}" ]; then
    # Quit a running copy so it can be replaced.
    osascript -e 'tell application "Kettlebell Buddy" to quit' >/dev/null 2>&1 || true
    sleep 1
fi
rm -rf "$app"
ditto "$tmp/disk/Kettlebell Buddy.app" "$app"
xattr -dr com.apple.quarantine "$app" 2>/dev/null || true

if [ -z "${KBB_DEST:-}" ]; then
    open "$app"
    echo "Done. Kettlebell Buddy is open: look for the kettlebell in your menu bar, and allow notifications when it asks."
else
    echo "Installed to $app"
fi
