# ArchPup 26.12 experimental x86_64

This live ISO recipe uses Woof-CE's initrd builder, Puppy kernel kit,
zdrv modules and fdrv firmware. An Arch Linux container supplies the main
SquashFS through Pacman. This custom build bypasses merge2out and 3builddistro.
Arch packages follow rolling repositories, so builds can differ.

## Build

Put these files including .github on the default branch of a GitHub repository.
Under Actions choose ArchPup and Run workflow. Download the run artifact.
A failed smoke test can still leave an experimental ISO and boot.log there.

Alternatively use an x86_64 Ubuntu 24.04 host with Docker running, a Linux
filesystem and at least 15 GB free. From the project directory run

    sudo apt-get update
    sudo apt-get install -y curl cpio squashfs-tools grub-pc-bin grub-efi-amd64-bin xorriso mtools qemu-system-x86
    sudo bash build.sh --test
    cd out
    sha256sum -c ArchPup-26.12-x86_64.iso.sha256

The test starts QEMU with the kernel and initrd directly, mounts the ISO
as a CD and waits for IceWM startup with Puppy state present. To check
the GRUB menu separately, boot the ISO in a VM with 4 GB RAM and Secure
Boot off. Test BIOS and UEFI separately before trying physical hardware.

## Live session

The desktop logs in as pup with passwordless sudo. Use on a trusted machine.
Use nmtui for networking. Wait for archpup-keyring.service to finish before
using Pacman. The default boot ignores save files. Changes disappear on
shutdown. No installer or Puppy save-session tools are included.
