#!/usr/bin/env bash
# Starts a card's system in a container, as a Pi would for the first time: `make test-image`. It can't
# show that the Pi's own firmware and kernel start, or that the card is filled: that takes a Pi.
set -euo pipefail
[ -f "$1" ] || { echo "$1 isn't there: make image" >&2; exit 1; }
IMG=$(cd "$(dirname "$1")" && pwd)/$(basename "$1")
C=yw-test-image-$$ T=yw-test-image:$$
trap 'docker rm -f $C >/dev/null 2>&1 || true; docker rmi $T >/dev/null 2>&1 || true' EXIT
echo "On the card:"
docker run --rm --privileged --platform linux/arm64 -v "$IMG:/card.xz:ro" debian:trixie-slim bash -c '
  set -e; exec 3>&1 >&2
  apt-get update -qq; apt-get install -y -qq --no-install-recommends xz-utils parted fdisk >/dev/null 2>&1
  xz -dc -T0 /card.xz > /root/card.img
  o=$(parted -sm /root/card.img unit B print | awk -F: "\$1==2 {gsub(\"B\",\"\"); print \$2, \$4}"); set -- $o
  mount -o ro,loop,offset=$1,sizelimit=$2 /root/card.img /mnt
  ok() { if eval "$2"; then echo "  ok    $1"; else echo "  FAIL  $1"; exit 1; fi; }
  id=$(fdisk -l /root/card.img | sed -n "s/^Disk identifier: 0x//p"); mkdir /fw
  f=$(parted -sm /root/card.img unit B print | awk -F: "\$1==1 {gsub(\"B\",\"\"); print \$2, \$4}"); set -- $f
  mount -o ro,loop,offset=$1,sizelimit=$2 /root/card.img /fw
  ok "a Pi finds its partitions" "grep -q root=PARTUUID=$id-02 /fw/cmdline.txt && grep -q PARTUUID=$id-01 /mnt/etc/fstab && grep -q PARTUUID=$id-02 /mnt/etc/fstab"
  ok "and makes the last one as big as the card" "grep -qw resize /fw/cmdline.txt"
  ok "it is called yardwatch" "[ \$(cat /mnt/etc/hostname) = yardwatch ] && grep -q yardwatch /mnt/etc/hosts"
  ok "no machine-id that every card would share" "[ \$(cat /mnt/etc/machine-id) = uninitialized ]"
  ok "nor SSH keys" "! ls /mnt/etc/ssh/ssh_host_* 2>/dev/null"
  tar -C /mnt --numeric-owner -c . >&3' | docker import --platform linux/arm64 - $T >/dev/null
in_c() { docker exec $C bash -c "$1"; }
ok() {
  for _ in $(seq 60); do if in_c "$2" >/dev/null 2>&1; then echo "  ok    $1"; return; fi; sleep 1; done
  echo "  FAIL  $1: $2" >&2; in_c 'systemctl list-jobs --no-pager; systemctl --failed --no-pager; journalctl -n 60 --no-pager' >&2; exit 1
}
echo "The first start:"
# No fstab and no swap: it would wait for a boot partition and zram, which a container has none of.
# Nor systemd-binfmt, which would take the host's emulation of other architectures away.
docker run -d --name $C --platform linux/arm64 --privileged --cgroupns=private --tmpfs /run --tmpfs /tmp \
  -v /dev/null:/etc/fstab:ro -v /dev/null:/etc/systemd/system/systemd-binfmt.service:ro $T \
  sh -c 'mkdir -p /etc/rpi/swap.conf.d && printf "[Main]\nMechanism=none\n" > /etc/rpi/swap.conf.d/test.conf && exec /sbin/init' >/dev/null
ok "opens the setup page" 'curl -fsS http://127.0.0.1/ | grep -qi yardwatch'
ok "has what setup needs" 'curl -fsS http://127.0.0.1/api/state && command -v ffmpeg ffprobe wg-quick'
ok "leaves the network to NetworkManager" 'systemctl is-active NetworkManager && ! systemctl is-active systemd-networkd'
ok "finishes starting" 'systemctl is-system-running | grep -qE "running|degraded"'
ok "doesn't start the Gateway yet" '! systemctl is-enabled yardwatch-gateway && ! systemctl is-active yardwatch-gateway'
ok "asks nobody to make a user" '! systemctl is-enabled userconfig && ! systemctl is-active userconfig'
ok "nor questions on a screen" '[ "$(systemctl is-enabled systemd-firstboot)" = masked ]'
ok "is on South African time" '[ "$(date +%Z)" = SAST ]'
ok "installs Debian's security updates" 'systemctl is-enabled apt-daily-upgrade.timer && apt-config dump | grep -q "Unattended-Upgrade \"1\""'
ok "lets nobody in with a password" '! getent shadow | cut -d: -f2 | grep -q "^\\$"'
if in_c 'id yardwatch' >/dev/null 2>&1; then
  ok "lets the key in by SSH, with keys of its own" 'systemctl is-active ssh && ls /etc/ssh/ssh_host_ed25519_key && sshd -T | grep -qx "passwordauthentication no" && su yardwatch -c "sudo -n true"'
else
  ok "has no SSH" '! systemctl is-enabled ssh && ! systemctl is-active ssh && ! systemctl is-active ssh.socket'
fi
in_c 'systemctl --failed --no-legend --plain' | sed 's/^/  (in this container only?) failed: /'
