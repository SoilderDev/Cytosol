# Cytosol

Cytosol is an operating system on top of the [Nucleus](https://github.com/SoilderDev/Nucleus) kernel. This repository contains its userspace, and puts everything together into one image that boots in a virtual machine or on a real computer.

The image starts into Bash and has these programs:

| Program | Version | |
|---|---|---|
| [Bash](https://www.gnu.org/software/bash/) | 5.3 | The shell, also as `sh` |
| [GNU coreutils](https://www.gnu.org/software/coreutils/) | 9.13 | `ls`, `cp`, `sort` and so on |
| [GNU binutils](https://www.gnu.org/software/binutils/) | 2.46.1 | `as`, `ld`, `objdump`, `readelf` and so on |
| [TinyCC](https://github.com/TinyCC/tinycc) | 0.9.28rc | A small C compiler, `tcc` or `cc` |
| [Lua](https://www.lua.org) | 5.4.9 | `lua` and `luac` |
| [shadow](https://github.com/shadow-maint/shadow) | 4.21.1 | Users: `login`, `su`, `useradd`, `passwd` and so on |
| [util-linux](https://github.com/util-linux/util-linux) | 2.42.4 | Disks and hardware: `lsblk`, `findmnt`, `blkid`, `lscpu`, `lsirq`, `fdisk`, `cfdisk`, `wipefs` and so on |
| [e2fsprogs](https://e2fsprogs.sourceforge.net) | 1.47.4 | ext2, ext3 and ext4: `mkfs.ext4`, `e2fsck`, `resize2fs`, `tune2fs` and so on |
| [dosfstools](https://github.com/dosfstools/dosfstools) | 4.2 | FAT: `mkfs.fat`, `fsck.fat`, `fatlabel` |
| [exfatprogs](https://github.com/exfatprogs/exfatprogs) | 1.4.5 | exFAT: `mkfs.exfat`, `fsck.exfat`, `exfatlabel` |
| [pciutils](https://github.com/pciutils/pciutils) | 3.15.0 | `lspci` and `setpci`, with the names of all devices |
| [htop](https://htop.dev) | 3.5.3 | Processes, memory and CPUs, live |
| [musl](https://musl.libc.org) | 1.2.6 | The C library, with headers for `tcc` |
| [BusyBox](https://busybox.net) | 1.35.0 | Everything still missing, such as `init`, `mount`, `ps`, `grep` and `vi` |

## Building

You need an x86_64 Linux with GCC, G++, GNU Make, Git, NASM, xorriso, cpio, curl, wget, Bison, Flex, and the development files of GMP, MPFR and MPC. `make run` also needs QEMU.

```sh
git clone --recurse-submodules <this repository>
cd Cytosol
make
```

This creates `out/cytosol.iso`. The first time, it downloads the sources of all programs and builds them, together with a cross-compiler for the kernel. That takes several minutes. After that, only what has changed is built.

| Target | Result |
|---|---|
| `make` | `out/cytosol.iso` |
| `make run` | Builds it and starts it in QEMU; `QEMUFLAGS="..."` adds options |
| `make clean` | Removes the image, your apps and the built kernel |
| `make distclean` | Also removes the ports, but not the downloads and the cross-compiler |

If something fails, the end of its log is shown. The complete logs are in `build/logs/`.

## Trying it on a real computer

You need a 64-bit PC with UEFI, and a USB stick. **Everything on the stick will be erased.**

1. Find the name of the stick with `lsblk`, and write the image to it. Check the name twice, as the wrong one erases another disk:

   ```sh
   sudo dd if=out/cytosol.iso of=/dev/sdX bs=4M conv=fsync
   ```

2. Turn off Secure Boot in the firmware settings.
3. Restart, and choose the stick in the boot menu.

Cytosol runs from memory. It installs nothing and does not mount your disks, and all files are gone after `poweroff`.

| Device | Name |
|---|---|
| SATA and IDE disks, USB sticks, card readers | `/dev/sda`, `/dev/sdb` and so on |
| NVMe SSDs | `/dev/nvme0n1`, partitions `/dev/nvme0n1p1` |
| CD drives | `/dev/sr0` |

`lsblk` lists them, and `lsblk -f` shows what is on them. The stick you booted from is one of them, too. `root` can write to disks, so use `mount -o ro /dev/sda1 /mnt` if you only want to look at your files. ext2, ext3, ext4, exFAT, FAT and CDs work. Sticks and SATA disks can be plugged in at any time; call `umount` before you pull one out.

Mice are in `/dev/input/mice`.

## Users

The first console is logged in as `root`. Alt+F2 to Alt+F6 lead to five more that ask for a name. `root` has no password until you set one with `passwd`.

```sh
useradd anna        # creates the account, a group of the same name, and /home/anna
passwd anna         # without a password, nobody can log in as anna
su - anna           # or log in on another console
```

`usermod`, `userdel -r`, `groupadd` and the others work as on Linux. The defaults for new accounts are in `target/etc/login.defs` and `target/etc/default/useradd`, and the files that each home directory starts with in `target/etc/skel/`.

## Adding an app

Each folder in `bin/` becomes one program: `bin/hello/` becomes `/bin/hello`. All `*.c` files in the folder are compiled together, so this is enough:

```sh
mkdir bin/hello
$EDITOR bin/hello/main.c
make run
```

If a folder has its own `Makefile`, that is used instead. It has to write the finished program to `$(OUT)`, and can use `$(CC)` and `$(CFLAGS)`, which are set up for musl:

```make
$(OUT): main.c
	$(CC) $(CFLAGS) -o $@ $<
```

Apps replace other programs of the same name. `bin/init/`, for example, takes over from the init of BusyBox as the first program that the kernel starts. It then has to do what `target/etc/inittab` and `target/etc/rcS` do now.

## Adding files

Everything in `target/` is copied into the root filesystem as it is: `target/etc/motd` becomes `/etc/motd`. These files replace all others.

All programs are in `/bin`; `/sbin`, `/usr/bin` and `/usr/sbin` are links to it, and `/lib` is one to `/usr/lib`. So put files into `target/bin/` and `target/usr/lib/`.

## Adding a port

Programs of others are described in `build_scripts/ports.mk`: version, address, checksum, and the commands that build them. They are compiled with musl, and statically if possible.

## Layout

| Path | Contents |
|---|---|
| `bin/` | The apps of Cytosol, one folder each |
| `target/` | Files for the root filesystem |
| `build_scripts/` | Rules for apps and ports |
| `iso/` | The Limine bootloader, its configuration, and the console font |
| `kernel/` | Nucleus, as a Git submodule |
| `build/`, `downloads/`, `out/` | Generated; ignored by Git |

## License

Cytosol is released under the [MIT License](LICENSE). The other programs in the image have their own: Bash, coreutils, binutils and dosfstools are under the GPL version 3; BusyBox, util-linux, e2fsprogs, exfatprogs, pciutils and htop under the GPL version 2, some of them also under later versions; TinyCC under the LGPL; Lua, musl and ncurses under the MIT License; and shadow under the BSD License. If you give the image to others, the GPL requires you to offer them the sources, too.
