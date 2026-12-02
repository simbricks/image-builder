#!/bin/bash -eux
#
# Replaces scripts/install-boot-artifacts.sh: installs the kernel
# from `make kernel`, passed via INPUT (-> /var/tmp/input) as the linux-image/-headers
# debs and the vmlinux ELF.
# A later component stage can build against /lib/modules/<ver>/build.
set -eux
export DEBIAN_FRONTEND=noninteractive

apt-get update
apt-get install -y --no-install-recommends /var/tmp/input/linux-image-*.deb /var/tmp/input/linux-headers-*.deb

# Boot this kernel only: drop every other installed kernel. The cloud image's own
# is linux-*-kvm up to 22.04 and linux-virtual (the -generic flavour) from 23.10
# on. Left in place, it is the newer version: GRUB boots it, and everything that
# looks for the newest /boot/vmlinuz-* picks it over the kernel installed above.
keep=$(for deb in /var/tmp/input/linux-*.deb; do dpkg-deb -f "$deb" Package; done)
stock=$(dpkg-query -W -f='${db:Status-Abbrev}${Package}\n' \
            'linux-image*' 'linux-modules*' 'linux-headers*' \
            linux-virtual linux-generic linux-kvm 2>/dev/null \
        | sed -n 's/^ii //p' | grep -vxF "$keep" || true)
if [ -n "$stock" ]; then
    apt-get purge -y $stock
fi
update-grub

# Stage the ELF vmlinux (e.g. gem5 --kernel) where extract-boot-artifacts.sh copies it.
kver=$(ls /boot/vmlinuz-* | sed 's|.*/vmlinuz-||' | sort -V | tail -1)
mkdir -p /usr/lib/debug/boot
cp /var/tmp/input/vmlinux "/usr/lib/debug/boot/vmlinux-$kver"
