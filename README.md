# Cytosol

Cytosol is an operating system on top of the [Nucleus](https://github.com/SoilderDev/Nucleus) kernel. This repository contains its userspace, and puts everything together into one image that boots in a virtual machine or on a real computer.

The image starts into Bash, and has everything to [install Cytosol](#installing) on a disk. All programs are packages:

| Program | Version | |
|---|---|---|
| [packs](#packages) | 1.4.0 | The package manager |
| [Bash](https://www.gnu.org/software/bash/) | 5.3 | The shell, also as `sh` |
| [GNU coreutils](https://www.gnu.org/software/coreutils/) | 9.13 | `ls`, `cp`, `sort` and so on |
| [GNU binutils](https://www.gnu.org/software/binutils/) | 2.46.1 | `as`, `ld`, `objdump`, `readelf` and so on |
| [TinyCC](https://github.com/TinyCC/tinycc) | 0.9.28rc | A small C compiler, `tcc` |
| [Lua](https://www.lua.org) | 5.4.9 | `lua` and `luac` |
| [shadow](https://github.com/shadow-maint/shadow) | 4.21.1 | Users: `login`, `su`, `useradd`, `passwd` and so on |
| [util-linux](https://github.com/util-linux/util-linux) | 2.42.4 | Disks and hardware: `lsblk`, `findmnt`, `blkid`, `lscpu`, `lsirq`, `fdisk`, `cfdisk`, `wipefs` and so on |
| [e2fsprogs](https://e2fsprogs.sourceforge.net) | 1.47.4 | ext2, ext3 and ext4: `mkfs.ext4`, `e2fsck`, `resize2fs`, `tune2fs` and so on |
| [dosfstools](https://github.com/dosfstools/dosfstools) | 4.2 | FAT: `mkfs.fat`, `fsck.fat`, `fatlabel` |
| [exfatprogs](https://github.com/exfatprogs/exfatprogs) | 1.4.5 | exFAT: `mkfs.exfat`, `fsck.exfat`, `exfatlabel` |
| [pciutils](https://github.com/pciutils/pciutils) | 3.15.0 | `lspci` and `setpci`, with the names of all devices |
| [htop](https://htop.dev) | 3.5.3 | Processes, memory and CPUs, live |
| [tmux](https://github.com/tmux/tmux) | 3.8a | Several command lines on one screen |
| [nano](https://www.nano-editor.org) | 9.4 | A simple text editor |
| [curl](https://curl.se) | 8.24.0 | Downloads over HTTPS and other protocols |
| [Git](https://git-scm.com) | 2.56.1 | Versions of sources, also over HTTPS and SSH |
| [sudo](https://www.sudo.ws) | 1.9.17p2 | Runs programs as root, for users in the group `wheel` |
| [OpenSSH](https://www.openssh.com) | 10.7p2 | `ssh`, `scp`, `sftp`, and the server `sshd` |
| [rsync](https://rsync.samba.org) | 3.5.3 | Copies only what has changed, also over SSH |
| [strace](https://strace.io) | 7.4 | Shows the system calls of a program |
| [GNU Make](https://www.gnu.org/software/make/) | 4.4.1 | Builds programs, together with `tcc` |
| [nnn](https://github.com/jarun/nnn) | 5.3 | A file manager |
| [ncdu](https://dev.yorhel.nl/ncdu) | 1.22 | What takes up space on a disk |
| [tree](https://github.com/Old-Man-Programmer/tree) | 2.3.2 | Folders as a tree |
| [jq](https://jqlang.org) | 1.8.2 | Reads and changes JSON |
| [iperf3](https://software.es.net/iperf/) | 3.22.2 | Measures the speed of a network |
| [fastfetch](https://github.com/fastfetch-cli/fastfetch) | 2.73.1 | Shows the system at a glance |
| [cmatrix](https://github.com/abishekvashok/cmatrix) | 2.0 | Green rain |
| [alsa-utils](https://www.alsa-project.org) | 1.2.16 | Sound: `aplay`, `arecord`, `alsamixer`, `amixer`, `speaker-test` |
| [IceWM](https://ice-wm.org) | 4.2.0 | The [desktop](#the-desktop): windows, taskbar and menu |
| [Firefox](https://www.firefox.com) | 140.17.0 ESR | The [web browser](#the-web-browser) |
| [Xorg](https://www.x.org) | 21.1.26 | The X server, with the drivers `modesetting`, `fbdev` and `evdev` |
| [Mesa](https://www.mesa3d.org) | 26.3.3 | [OpenGL and Vulkan](#3d), with `glxinfo` and `glxgears` |
| [xterm](https://invisible-island.net/xterm/) | 415 | A terminal for the desktop |
| [DejaVu](https://dejavu-fonts.github.io) | 2.37 | Fonts for the desktop |
| [NVIDIA firmware](https://gitlab.com/kernel-firmware/linux-firmware) | 570.144 | For [NVIDIA cards](kernel/docs/nvidia.md) from GTX 16xx to RTX 40xx |
| [Limine](https://github.com/limine-bootloader/limine) | 10.6.6 | The bootloader |
| [musl](https://musl.libc.org) | 1.2.6 | The C library, with headers for `tcc` |
| [OpenRC](https://github.com/OpenRC/openrc) | 0.64.4 | Starts the system and its services |
| [GNU grep](https://www.gnu.org/software/grep/), [sed](https://www.gnu.org/software/sed/), [gawk](https://www.gnu.org/software/gawk/) | 3.12, 4.10, 5.4.2 | Search and change text |
| [GNU findutils](https://www.gnu.org/software/findutils/), [diffutils](https://www.gnu.org/software/diffutils/), [patch](https://savannah.gnu.org/projects/patch/) | 4.11.0, 3.12, 2.8.1 | `find`, `xargs`, `diff`, `cmp`, `patch` |
| [GNU tar](https://www.gnu.org/software/tar/), [cpio](https://www.gnu.org/software/cpio/), [libarchive](https://libarchive.org) | 1.35, 2.15, 3.8.12 | Archives; `bsdtar` and `bsdunzip` read many more kinds |
| [gzip](https://www.gnu.org/software/gzip/), [bzip2](https://sourceware.org/bzip2/), [XZ](https://tukaani.org/xz/) | 1.15, 1.0.8, 5.8.5 | Compression |
| [less](https://www.greenwoodsoftware.com/less/), [Vim](https://www.vim.org), [bc](https://www.gnu.org/software/bc/), [file](https://www.darwinsys.com/file/), [which](https://carlowood.github.io/which/) | 710, 9.2.1638, 1.08.2, 5.48, 2.26 | Texts, `vi`, calculations and what a file is |
| [procps-ng](https://gitlab.com/procps-ng/procps), [psmisc](https://gitlab.com/psmisc/psmisc) | 4.0.8, 23.7 | Processes: `ps`, `top`, `free`, `pkill`, `killall`, `pstree` |
| [kbd](https://kbd-project.org), [ncurses](https://invisible-island.net/ncurses/) | 2.10.0, 6.6 | The console: `loadkeys`, `setfont`, `chvt`, `clear`, `tput` |
| [iproute2](https://wiki.linuxfoundation.org/networking/iproute2), [iputils](https://github.com/iputils/iputils), [inetutils](https://www.gnu.org/software/inetutils/) | 7.4.0, 20250605, 2.8 | The network: `ip`, `ss`, `ping`, `arping`, `hostname`, `telnet`, `traceroute` |
| [dhcpcd](https://github.com/NetworkConfiguration/dhcpcd), [GNU Wget](https://www.gnu.org/software/wget/) | 10.5.3, 1.25.0 | Addresses from the router, and downloads |

These are in the repository, too, but not needed any more: [BusyBox](https://busybox.net) 1.35.0 has small versions of many programs, and links for those that nothing else has.

Larger ones are [only on the internet](#programs-from-alpine-linux), as the live system is in memory: Flatpak, which also gets Steam, Wine, PipeWire, mpv, FFmpeg, GCC, Clang, Rust, Go, Python, Perl, Node.js, GDB, CMake, D-Bus, cron and others.

## Building

You need an x86_64 Linux with GCC, G++, GNU Make, Git, NASM, xorriso, cpio, curl, wget, OpenSSL, Bison, Flex, Python, pkg-config, and for the desktop also Meson, Ninja and CMake, and the development files of GMP, MPFR and MPC. `make run` also needs QEMU.

Mesa needs some more: Rust with the standard library for `x86_64-unknown-linux-musl`, bindgen, cbindgen, Clang, LLVM, libclc, SPIRV-Tools, SPIRV-LLVM-Translator, glslang, and the Python modules Mako and PyYAML. On Arch Linux:

```sh
sudo pacman -S --needed rust rust-musl rust-bindgen cbindgen clang llvm libclc spirv-tools spirv-llvm-translator glslang python-mako python-yaml
```

```sh
git clone --recurse-submodules <this repository>
cd Cytosol
make
```

This creates `out/cytosol.iso`. The first time, it downloads the sources of all programs and builds them, together with two cross-compilers: one for the kernel, and one for the desktop. That can take a quarter of an hour or more. After that, only what has changed is built.

| Target | Result |
|---|---|
| `make` | `out/cytosol.iso`, about 600 MB: has all packages, and needs no network |
| `make net` | `out/cytosol-net.iso`, about 145 MB: has what an installation needs, and gets packages from the internet |
| `make run`, `make run-net` | Builds one of them and starts it in QEMU; `QEMUFLAGS="..."` adds options |
| `make extras` | The [packages from Alpine Linux](#programs-from-alpine-linux), about 650 MB |
| `make repository` | `out/repository/`, all packages [for a web server](#packages-on-the-internet) |
| `make publish` | The same, and puts it on GitHub |
| `tests/packs.sh` | Tests packs on your Linux, in a temporary directory |
| `make clean` | Removes the images, the packages, your apps and the built kernel |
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

The image runs from memory. It does not touch your disks unless you [install it](#installing), and all files are gone after `poweroff`.

| Device | Name |
|---|---|
| SATA and IDE disks, USB sticks, card readers | `/dev/sda`, `/dev/sdb` and so on |
| NVMe SSDs | `/dev/nvme0n1`, partitions `/dev/nvme0n1p1` |
| CD drives | `/dev/sr0` |

`lsblk` lists them, and `lsblk -f` shows what is on them. The stick you booted from is one of them, too. `root` can write to disks, so use `mount -o ro /dev/sda1 /mnt` if you only want to look at your files. ext2, ext3, ext4, exFAT, FAT and CDs work. Sticks and SATA disks can be plugged in at any time; call `umount` before you pull one out.

Mice are in `/dev/input/mice`.

## The network

Cytosol has IPv4 and IPv6. At boot, each network card asks for an address with DHCP, and makes its own for IPv6. `/etc/network.conf` can set fixed addresses instead, and `guide network` shows [how to use it](packages/docs/usr/share/doc/cytosol/network.txt).

It works with a cable on most computers: there are drivers for [cards from Realtek and Intel](https://github.com/SoilderDev/Nucleus/blob/main/docs/networking.md#network-cards) with up to 2.5 Gbit/s, and for the virtio card of virtual machines. There is no WiFi yet. `make run` starts QEMU with a network card. To reach a server in Cytosol from your computer, let it pass on a port:

```sh
make run HOSTFWD=tcp::8080-:80        # http://localhost:8080 leads to port 80
```

## The desktop

Type `startx` for IceWM. `guide desktop` is about [starting it](packages/docs/usr/share/doc/cytosol/desktop.txt), and `guide icewm` about [keys, themes, wallpapers and settings](packages/docs/usr/share/doc/cytosol/icewm.txt). The small image does not include it, but `packs install icewm` gets it with everything it needs.

Xorg uses the DRM driver of the kernel for the screen (`modesetting`), and draws with the graphics card if [Mesa](#3d) can use it. Without a DRM driver, there is still `/dev/fb0`.

The X server loads its drivers while it runs, which static programs cannot do. So the programs of the desktop are the only ones with shared libraries. These are in the package `xlibs`, and `build_scripts/x11.mk` builds everything, with its own GCC for C++ and musl.

The themes "Cytosol" and "Cytosol-Light", the wallpapers and the icons are drawn by `build_scripts/art.py`. Its results are in `packages/icewm/`, so it only has to run to change them.

### 3D

Mesa is in a package of its own, which `build_scripts/mesa.mk` builds:

| Driver | For |
|---|---|
| NVK | Vulkan on [NVIDIA cards](kernel/docs/nvidia.md#3d) from GTX 16xx to RTX 40xx |
| Zink | OpenGL on top of it |
| virgl | OpenGL in virtual machines whose window has it: `make run QEMUFLAGS="-vga none -device virtio-vga-gl -display gtk,gl=on"` |
| softpipe | OpenGL without a card. It is slow, so Xorg does not use it to draw windows |

NVK also decodes videos in H.264 with the card, through the video extensions of Vulkan. FFmpeg and mpv can use them, [Firefox](#the-web-browser) cannot.

### The web browser

Firefox is not built here, as that takes hours and many gigabytes. The package is made from those of [Alpine Linux](https://pkgs.alpinelinux.org/packages?name=firefox-esr), which also uses musl. `build_scripts/firefox.list` has their names and checksums. Alpine only keeps the newest versions, so if a download fails, or for a security update:

```sh
python3 build_scripts/firefox-list.py       # writes a new list
```

Firefox and its own libraries are in `/usr/lib/firefox`, away from everything else. It is a dependency of `icewm`, but removed from the live system of `cytosol.iso`, as that is in memory: `packs install firefox` gets it from `/packages` there. The same goes for `nvidia-firmware`.

It has sound with the package `pipewire`, and plays H.264 with `ffmpeg`.

### Programs from Alpine Linux

GCC, Rust, Wine and others take hours to build. `make extras` makes packages from those of [Alpine Linux](https://pkgs.alpinelinux.org) instead, which uses musl as Cytosol does. They are about 360 with all that they need, and only `make repository` and `make publish` include them.

`build_scripts/alpine.py` converts them. It takes nothing from Alpine that Cytosol has itself: what needs `libX11.so.6` gets the package `xlibs`. The names in `WANTED` are what users can ask for, and the rest follows. `build_scripts/alpine/<name>/` has more files for a package, such as services for OpenRC.

The checksums are in `build_scripts/alpine.list`. As Alpine only keeps the newest versions, a download can fail after some weeks. This writes a new list, which also brings all updates:

```sh
make extras-list
```

## Installing

Start the image, and type `guide`. It shows the [installation guide](packages/docs/usr/share/doc/cytosol/install.txt) on the left and a command line on the right; F12 changes sides. `cytosol.iso` has all packages, so no network is needed. `cytosol-net.iso` downloads them. In short:

1. Make a boot and a root partition with `cfdisk`, format them, and mount them in `/mnt/root`.
2. `packs strap /mnt/root base nucleus limine ...` installs the packages with their default settings.
3. Copy the bootloader to the boot partition, and tell it the id of the root partition.
4. `chroot /mnt/root`, and set up the users.

This works on PCs with and without UEFI.

## Packages

`packs` installs, updates and removes packages, from the internet, a folder or an archive:

```sh
packs available             # what there is in /packages and on the internet
packs install htop          # by name, with everything it needs
packs install ./hello.tar.gz
packs update                # everything that is newer there
packs remove htop
```

The commands also have short forms: `-i` installs, `-r` removes, `-u` updates, `-l` lists.

`guide packs` shows [its manual](packages/docs/usr/share/doc/cytosol/packs.txt), which also explains how to make a package and how to update an installed system.

`make` creates a package of each port and app in `build/packages/`. These have no program of their own name:

| Package | Contents |
|---|---|
| `base` | The directories, and everything in `target/` |
| `nucleus` | The kernel and the console font |
| `busybox` | BusyBox, with links for programs that no other package has |
| `docs` | The guides |
| `xlibs`, `alsa-lib` | Shared libraries for the desktop and for sound |

Files in `packages/<name>/` are added to the package of that name, for example `packages/tmux/etc/tmux.conf`. Versions and dependencies are in `build_scripts/packages.mk`. `packs update` only sees a package as newer if its version is higher, so raise `CYTOSOL_VERSION` when you change `target/` or the guides.

### Packages on the internet

Systems get their packages from the [release `packages`](https://github.com/SoilderDev/Cytosol/releases/tag/packages) of this repository. To put new ones there, raise their versions, log in once with `gh auth login`, and run:

```sh
make publish
```

It only uploads packages that have changed. They can also be on any other web server: copy the contents of `out/repository/` there, and change the address in `bin/packs/packs.conf`.

The list of packages is signed, and has the checksum of each one. `packs` only accepts what fits to the key in `/etc/packs.conf`, so the server does not have to be trusted. The secret half is in `~/.config/cytosol/repository.key`:

- **Never publish it**, as it can sign packages for every system with Cytosol.
- **Keep a copy.** Without it, installed systems cannot get updates until someone changes the key on each of them.

`make key` creates a new one, for a repository of your own. Put the public half that it shows into `bin/packs/packs.conf`.

## Users

The first console of the image is logged in as `root`. Alt+F2 to Alt+F6 lead to five more that ask for a name. `root` has no password until you set one with `passwd`.

```sh
useradd anna        # creates the account, a group of the same name, and /home/anna
passwd anna         # without a password, nobody can log in as anna
su - anna           # or log in on another console
```

`useradd -G wheel,audio anna` also lets anna run commands as root with `sudo`, and use sound; `visudo` changes who may do what. `guide tools` explains this, and [the other tools](packages/docs/usr/share/doc/cytosol/tools.txt) such as `ssh`.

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

The program becomes a package of the same name, with version 0.1.0. For other files or a version, put a [`manifest`](packages/docs/usr/share/doc/cytosol/packs.txt) into the folder, as in `bin/packs/`.

Apps replace other programs of the same name. `bin/init/`, for example, takes over from OpenRC as the first program that the kernel starts.

## Services

OpenRC starts the system: `packages/openrc/` has its services for Cytosol, and links in `etc/runlevels/` for those that start by themselves. A port can have one in `packages/<port>/etc/init.d/`, as OpenSSH does. `guide services` shows [how to use them](packages/docs/usr/share/doc/cytosol/services.txt).

## Adding files

Everything in `target/` gets into the package `base`: `target/etc/motd` becomes `/etc/motd`. Files that belong to a port go into `packages/<port>/` instead, as a file can only be in one package.

Packages can have two kinds of scripts, which `packs` runs with `sh` in the new system after all files are there. `/usr/share/packs/setup/<name>` sets a package up, for example to add a user, and runs with each installation and update. `/usr/share/packs/hooks/<name>` runs after files have changed in the directories of its line `# after: /usr/share/icons`.

`live/` is copied over that, but only in the images and not in installed systems. It logs in `root` on the first console.

All programs are in `/bin`; `/sbin`, `/usr/bin` and `/usr/sbin` are links to it, and `/lib` is one to `/usr/lib`. So put files into `bin/` and `usr/lib/`.

## Adding a port

Programs of others are described in `build_scripts/ports.mk`: version, address, checksum, and the commands that build them. They are compiled with musl, and statically if possible. The basic tools are in `build_scripts/tools.mk`, and those for the desktop in `build_scripts/x11.mk` and `build_scripts/firefox.mk`. Add the name to `PORTS`, and the version and dependencies to `build_scripts/packages.mk`.

## Layout

| Path | Contents |
|---|---|
| `bin/` | The apps of Cytosol, one folder each |
| `target/` | Files for the root filesystem |
| `live/`, `live-net/` | Files that only the images have; `live-net/` is for the small one |
| `packages/` | More files for single packages, and the guides |
| `build_scripts/` | Rules for apps, ports and packages |
| `tests/` | Tests for packs |
| `iso/` | The Limine bootloader, its configuration, and the console font |
| `kernel/` | Nucleus, as a Git submodule |
| `build/`, `downloads/`, `out/` | Generated; ignored by Git |

## License

Cytosol is released under the [MIT License](LICENSE). The other programs in the image have their own: Bash, coreutils, binutils, grep, sed, gawk, findutils, diffutils, patch, tar, cpio, gzip, bc, which, less, inetutils, Wget, dosfstools and nano are under the GPL version 3; BusyBox, util-linux, procps-ng, psmisc, kbd, iproute2, e2fsprogs, exfatprogs, pciutils and htop under the GPL version 2, some of them also under later versions; TinyCC under the LGPL; Lua, musl and ncurses under the MIT License; tmux under the ISC License; curl under its own, similar to that of MIT; Mbed TLS under the Apache License 2.0; the list of root certificates under the MPL 2.0; shadow, OpenRC, dhcpcd, libarchive, file, iputils, libevent and Limine under BSD Licenses; Vim and bzip2 under their own; XZ under the 0BSD; IceWM and strace under the LGPL; Git under the GPL version 2; Firefox under the MPL 2.0; rsync, GNU Make and cmatrix under the GPL version 3, and tree under version 2; sudo under the ISC License; OpenSSH, iperf3 and nnn under BSD Licenses; jq, ncdu and fastfetch under the MIT License; and Xorg, xterm and most libraries of the desktop under the MIT License or similar ones. If you give the image to others, the GPL requires you to offer them the sources, too.
