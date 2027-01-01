#!/usr/bin/env bash
# build.sh runs this in a container: <base image .xz> <package> <image to make .xz>.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq && apt-get install -y -qq --no-install-recommends xz-utils parted e2fsprogs util-linux >/dev/null
IMG=/root/card.img M=/mnt/card LOOP='' FW=''
done_() {
  umount -R $M 2>/dev/null || true
  for l in $LOOP $FW; do losetup -d "$l" 2>/dev/null || true; done
}
trap done_ EXIT

echo "Unpacking Pi OS..."
xz -dc -T0 "$1" > $IMG
# Room for ffmpeg. On its first start the Pi makes it as big as the card.
truncate -s +1500M $IMG
parted -s $IMG resizepart 2 100%
part() { parted -sm $IMG unit B print | awk -F: -v n="$1" '$1==n {gsub("B",""); print $2, $4}'; }
read -r start size < <(part 2); LOOP=$(losetup -f --show -o "$start" --sizelimit "$size" $IMG)
read -r start size < <(part 1); FW=$(losetup -f --show -o "$start" --sizelimit "$size" $IMG)
e2fsck -fp "$LOOP" >/dev/null || [ $? -le 1 ]
resize2fs "$LOOP" 2>/dev/null
mkdir -p $M && mount "$LOOP" $M && mount "$FW" $M/boot/firmware
mount -t proc proc $M/proc; mount -t sysfs sys $M/sys; mount --bind /dev $M/dev; mount -t tmpfs tmpfs $M/run; mount -t tmpfs tmpfs $M/tmp
in_() { chroot $M /usr/bin/env -i PATH=/usr/sbin:/usr/bin:/sbin:/bin HOME=/root LC_ALL=C DEBIAN_FRONTEND=noninteractive "$@"; }

echo "Installing the Gateway..."
# cp, as /etc/resolv.conf in the image may be a link to something that isn't running here.
mv $M/etc/resolv.conf /root/resolv.conf 2>/dev/null || true
cat /etc/resolv.conf > $M/etc/resolv.conf
printf '#!/bin/sh\nexit 101\n' > $M/usr/sbin/policy-rc.d && chmod +x $M/usr/sbin/policy-rc.d # start nothing here
cp "$2" $M/tmp/gateway.deb
in_ apt-get update -qq
in_ apt-get install -y -qq --no-install-recommends /tmp/gateway.deb unattended-upgrades >/dev/null
in_ apt-get clean
rm -rf $M/var/lib/apt/lists/* $M/usr/sbin/policy-rc.d $M/etc/resolv.conf
if [ -L /root/resolv.conf ] || [ -e /root/resolv.conf ]; then mv /root/resolv.conf $M/etc/resolv.conf; fi

echo "Setting it up..."
# http://yardwatch.local
echo yardwatch > $M/etc/hostname
sed -i 's/\braspberrypi\b/yardwatch/g' $M/etc/hosts
# Clips are named by local time.
ln -sf /usr/share/zoneinfo/Africa/Johannesburg $M/etc/localtime
echo Africa/Johannesburg > $M/etc/timezone
# Debian's own security fixes, daily. The Gateway's updates don't come this way.
printf 'APT::Periodic::Update-Package-Lists "1";\nAPT::Periodic::Unattended-Upgrade "1";\n' > $M/etc/apt/apt.conf.d/20auto-upgrades
# Nobody is there to answer Pi OS's questions about a user, and nothing on the card configures it.
touch $M/etc/cloud/cloud-init.disabled
in_ systemctl disable -q userconfig sshswitch
in_ systemctl mask -q systemd-firstboot
rm -f $M/etc/ssh/sshd_config.d/rename_user.conf
mkdir -p $M/etc/systemd/system-preset
PRESET=$M/etc/systemd/system-preset/10-yardwatch-card.preset
printf '%s\n' '# The first start enables what nothing says this of.' 'disable userconfig.service' 'disable sshswitch.service' \
  'disable systemd-networkd*' 'disable ssh.socket' > $PRESET # NetworkManager does that here
if [ -n "${KEY:-}" ]; then
  # A user without a password: only the key gets in, and needs no password for sudo.
  in_ useradd -m -s /bin/bash -G sudo,adm yardwatch
  install -d -m 700 $M/home/yardwatch/.ssh
  printf '%s\n' "$KEY" > $M/home/yardwatch/.ssh/authorized_keys
  chmod 600 $M/home/yardwatch/.ssh/authorized_keys
  in_ chown -R yardwatch:yardwatch /home/yardwatch/.ssh
  echo 'yardwatch ALL=(ALL) NOPASSWD:ALL' > $M/etc/sudoers.d/020_yardwatch && chmod 440 $M/etc/sudoers.d/020_yardwatch
  printf 'PasswordAuthentication no\nKbdInteractiveAuthentication no\nPermitRootLogin no\n' > $M/etc/ssh/sshd_config.d/10-yardwatch.conf
  in_ systemctl enable -q ssh
  echo 'enable ssh.service' >> $PRESET
else
  in_ systemctl disable -q ssh
  echo 'disable ssh.service' >> $PRESET
fi
# Every card makes its own of these, at its first start.
rm -f $M/etc/ssh/ssh_host_*_key* $M/var/lib/dbus/machine-id $M/var/lib/systemd/random-seed
echo uninitialized > $M/etc/machine-id

echo "Packing it..."
fstrim $M || true # what was deleted would be packed too
umount -R $M
e2fsck -fp "$LOOP" >/dev/null || [ $? -le 1 ]
losetup -d "$LOOP"; losetup -d "$FW"; LOOP='' FW=''
xz -T0 -3 -c $IMG > "$3.part"
mv "$3.part" "$3"
