#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
base=$PWD
[[ $EUID == 0 && $(uname -m) == x86_64 ]] || exit 1
# shellcheck source=profile/DISTRO_SPECS
source profile/DISTRO_SPECS
work=$(mktemp -d)
cid=
vm=
cleanup() {
    if [[ $vm ]]; then kill "$vm" 2>/dev/null || true; fi
    if [[ $cid ]]; then docker rm "$cid" >/dev/null || true; fi
    rm -rf "$work"
}
trap cleanup EXIT
mkdir -p out "$work"/{root,iso/boot/grub,woof}
cd "$work"
fetch() {
    curl -fL --retry 4 "$1" -o "$2"
    echo "$3  $2" | sha256sum -c -
}
org=https://github.com/puppylinux-woof-CE
rev=8ce4287839f1115e2232386d3b7a36f35209fe1e
fetch "https://codeload.github.com/puppylinux-woof-CE/woof-CE/tar.gz/$rev" source.gz a918bb18f013c9c6b4ac095ecdd7d2e3988bfb5fd19d30afb6ada750b9c75dae
tar -xzf source.gz -C woof --strip-components=1 "woof-CE-$rev/initrd-progs"
mkdir -p woof/initrd-progs/0sources
fetch "$org/initrd_progs/releases/download/20240725/initrd_progs-static.tar.xz" woof/initrd-progs/0sources/initrd_progs-static.tar.xz 454215665794bae04347eb2215083363c2bbace12d116275323c3787a4024f3b
cp "$base/profile/DISTRO_SPECS" woof/initrd-progs/
(cd woof/initrd-progs && ./build.sh -prebuilt -auto -arch x86_64)
cp woof/initrd-progs/initrd.gz iso/
fetch "$org/woof-CE/releases/download/Puppy-Kernel-6.18-x86_64-usrmerge/release-261224/huge-6.18.71-kernel-kit.tar.bz2" kernel.bz2 44adf4777b7e3b97ee8e1968d7ea9a9d775372115c80b8fc87791718bfe040ff
tar -xjf kernel.bz2
mv vmlinuz-* iso/vmlinuz
mv kernel-modules-*.sfs "iso/$DISTRO_ZDRVSFS"
mv fdrv-*.sfs "iso/$DISTRO_FDRVSFS"
docker build --pull --no-cache --iidfile image "$base/profile"
cid=$(docker create "$(cat image)" /bin/bash)
docker export "$cid" | tar --numeric-owner -xpf - -C root
rm -f root/.dockerenv root/etc/resolv.conf
touch root/etc/resolv.conf
printf '127.0.0.1 localhost archpup\n::1 localhost\n' >root/etc/hosts
test -x root/usr/lib/systemd/systemd
test -L root/usr/bin/init
mksquashfs root "iso/$DISTRO_PUPPYSFS" -noappend -comp zstd
cat >iso/boot/grub/grub.cfg <<'EOF'
set timeout=4
menuentry "ArchPup 26.12 - live desktop" {
    linux /vmlinuz pmedia=cd pfix=ram punionfs=overlay
    initrd /initrd.gz
}
EOF
name="$DISTRO_NAME-$DISTRO_VERSION-x86_64.iso"
grub-mkrescue -o "$base/out/$name" iso
cd "$base/out"
sha256sum "$name" >"$name.sha256"
if [[ ${1:-} == --test ]]; then
    : >boot.log
    qemu-system-x86_64 -m 4096 -smp 2 -cpu max -display none -serial file:boot.log \
      -no-reboot -cdrom "$name" -kernel "$work/iso/vmlinuz" -initrd "$work/iso/initrd.gz" \
      -append 'pmedia=cd pfix=ram punionfs=overlay console=ttyS0 console=tty0 archpup_test' &
    vm=$!
    for ((i=0;i<240;i++)); do
        if grep -qs ARCHPUP_DESKTOP_READY boot.log; then exit 0; fi
        kill -0 "$vm" || break
        sleep 2
    done
    tail -100 boot.log
    exit 1
fi
