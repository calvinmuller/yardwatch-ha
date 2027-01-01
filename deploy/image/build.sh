#!/usr/bin/env bash
# The SD card of a new Gateway (a Pi 4 or 5): Raspberry Pi OS Lite with the Gateway's package in it, set
# up so that nobody has to log in to it. `make image` runs this. It works inside a container, so it
# does on a Mac too; it needs about 8 GB free in Docker.
set -euo pipefail
VERSION=$1
cd "$(dirname "$0")/../.."
BASE=https://downloads.raspberrypi.com/raspios_lite_arm64/images/raspios_lite_arm64-2026-12-16/2026-12-16-raspios-trixie-arm64-lite.img.xz
SHA=2e140981dbf6fd89b1eaae434229b35cd263a25347a95d7bd87021fcf7da970f
OUT=yardwatch-gateway-$VERSION.img.xz
DEB=yardwatch-gateway_${VERSION}_arm64.deb
[ -f "dist/$DEB" ] || { echo "dist/$DEB isn't there: make debs" >&2; exit 1; }

mkdir -p dist/cache
XZ=dist/cache/$(basename $BASE)
[ -f "$XZ" ] || { curl -fL -o "$XZ.part" "$BASE" && mv "$XZ.part" "$XZ"; }
echo "$SHA  $XZ" | shasum -a 256 -c - >/dev/null || { echo "$XZ isn't what it should be: remove it and try again" >&2; exit 1; }
KEY=
SSH_KEY=${SSH_KEY:-}
SSH_KEY=${SSH_KEY/#\~/$HOME} # make passes a ~ on as it is
if [ -n "$SSH_KEY" ]; then
  KEY=$(cat "$SSH_KEY")
  case $KEY in ssh-*|ecdsa-*|sk-*) ;; *) echo "$SSH_KEY isn't a public key" >&2; exit 1;; esac
fi

docker run --rm --privileged --platform linux/arm64 -v "$PWD/dist:/dist" -v "$PWD/deploy/image:/image:ro" \
  -e KEY="$KEY" debian:trixie-slim bash /image/inside.sh "/$XZ" "/dist/$DEB" "/dist/$OUT"
(cd dist && shasum -a 256 "$OUT" > "$OUT.sha256")
ls -lh "dist/$OUT"
if [ -n "$KEY" ]; then echo "SSH: yardwatch@yardwatch.local, with $SSH_KEY"; else echo "SSH is off on this card."; fi
