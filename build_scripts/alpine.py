#!/usr/bin/env python3
"""Packages for packs, made from those of Alpine Linux: Flatpak, Wine, GCC, Rust and others that
take hours to build. Alpine uses musl as Cytosol does, so its programs run here, too.

    python3 build_scripts/alpine.py list [RELEASE]     writes alpine.list, for new versions
    python3 build_scripts/alpine.py build OUT OWN...   makes the packages; OWN are packages of Cytosol

Alpine only keeps the newest version of each package. Run "list" when a download fails, and
commit the result. The list has the checksums, so everybody who builds Cytosol gets the same.

What Cytosol has itself is never taken from Alpine: a package that needs libX11.so.6 depends on
xlibs instead. More files for a package, such as its scripts, are in build_scripts/alpine/NAME/.
After a change there, make the number of the package in alpine.list higher, or packs does not see it.
"""
import concurrent.futures, gzip, hashlib, io, os, posixpath, re, sys, tarfile, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
LIST = os.path.join(HERE, "alpine.list")
MORE = os.path.join(HERE, "alpine")
FILES = os.path.join(HERE, "..", "downloads", "alpine")

# What the user can ask for. The rest is what they need.
WANTED = """
    flatpak xdg-desktop-portal-gtk wine
    pipewire pipewire-pulse pipewire-alsa pipewire-tools pipewire-spa-tools wireplumber pavucontrol pulseaudio-utils
    mpv ffmpeg
    gcc g++ linux-headers gdb clang21 rust cargo go python3 py3-pip perl nodejs npm
    cmake samurai meson pkgconf autoconf automake libtool bison flex
    dbus dbus-daemon-launch-helper dbus-x11 polkit cronie chrony bind-tools netcat-openbsd usbutils hdparm ethtool nftables wpa_supplicant
    7zip zip unzip mandoc ripgrep fd fzf btop neovim ed dos2unix lsof
""".split()

# What they do not say that they need, or only use if it is there
ALSO = {
    "gcc": "linux-headers",
    "flatpak": "dbus dbus-daemon-launch-helper polkit xdg-desktop-portal-gtk",
    "pipewire": "wireplumber pipewire-pulse pipewire-alsa pipewire-tools",
    "wine": "gnutls mesa",
}

# Names that others ask for, and what has it here
OWN = {"musl": "musl", "musl-dev": "musl", "libc-dev": "musl", "musl-utils": "musl", "/bin/sh": "bash",
       "xkeyboard-config": "xorg", "font-dejavu": "dejavu", "ncurses-terminfo-base": "", "ncurses-terminfo": ""}

# Only for Alpine itself, or parts of the desktop that nobody needs here
SKIP = re.compile(r"alpine-.*|busybox.*|apk-tools.*|.*-doc|.*-openrc|ifupdown.*|eudev.*|mesa.*|cups.*|.*-lang|"
                  r"systemd.*|elogind.*|libelogind|polkit-elogind.*|mdev.*|openrc.*")

# Directories that Cytosol has in one place, and what is left out
MOVED = [("usr/sbin", "bin"), ("usr/bin", "bin"), ("sbin", "bin"), ("lib", "usr/lib")]
LEFT_OUT = re.compile(r"usr/share/(man|doc|info|gtk-doc|locale|help|bash-completion|zsh|fish|devhelp|vala|gir-1\.0)(/|$)|"
                      r"\.|(usr/)?lib/(udev|modules|systemd|sysusers\.d|tmpfiles\.d)(/|$)|var/(cache|run|lib/flatpak)(/|$)|etc/(init|conf)\.d/")


def fetch(url):
    with urllib.request.urlopen(url, timeout=60) as answer:
        return answer.read()


def read_list():
    """release, {name: (checksum, path, number, what it needs)}"""
    release, packages = "v3.23", {}
    try:
        with open(LIST) as file:
            for line in file:
                if line.startswith("# release "):
                    release = line.split()[2]
                elif not line.startswith("#"):
                    total, path, number, *needs = line.split()
                    packages[re.sub(r"-[^-]+-r\d+\.apk$", "", path.rsplit("/", 1)[1])] = (total, path, int(number), needs)
    except FileNotFoundError:
        pass
    return release, packages


def read_index(release):
    packages, provides = {}, {}
    for folder in ("main", "community"):
        data = fetch(f"https://dl-cdn.alpinelinux.org/alpine/{release}/{folder}/x86_64/APKINDEX.tar.gz")
        with tarfile.open(fileobj=io.BytesIO(data)) as archive:
            index = archive.extractfile("APKINDEX").read().decode()
        for block in index.split("\n\n"):
            fields = dict(line.split(":", 1) for line in block.splitlines() if ":" in line)
            if "P" not in fields:
                continue
            name = fields["P"]
            packages[name] = (f"{folder}/x86_64/{name}-{fields['V']}.apk", fields.get("D", "").split())
            for text in fields.get("p", "").split():
                provides.setdefault(plain(text), []).append(name)
    return packages, provides


def plain(text):
    """The name in "name>=1.2-r3" """
    return re.split("[=<>~]", text)[0]


def download(release, path):
    place = os.path.join(FILES, os.path.basename(path))
    if not os.path.exists(place):
        os.makedirs(FILES, exist_ok=True)
        for attempt in range(3):
            try:
                data = fetch(f"https://dl-cdn.alpinelinux.org/alpine/{release}/{path}")
                break
            except OSError:
                if attempt == 2:
                    raise
        with open(place + ".tmp", "wb") as file:
            file.write(data)
        os.replace(place + ".tmp", place)
    with open(place, "rb") as file:
        return place, hashlib.file_digest(file, "sha256").hexdigest()


class Own:
    """What the packages of Cytosol have"""
    def __init__(self, paths):
        self.files, self.names, self.libraries, self.programs, self.old = {}, set(), {}, {}, {}
        for path in paths:
            with tarfile.open(path) as archive:
                manifest = archive.extractfile("manifest").read().decode()
            name = re.search("^name=(.*)", manifest, re.M).group(1)
            self.names.add(name)
            for line in manifest.split("files=\n", 1)[1].splitlines():
                target = line.rsplit(">", 1)[1].strip("/")
                if name in ("busybox", "tcc", "firefox"):
                    # Only there for compatibility, or for itself
                    self.old[target] = name
                    continue
                self.files[target] = name
                if target.startswith("bin/"):
                    self.programs[target[4:]] = name
                elif re.fullmatch(r"usr/lib/[^/]*\.so[.\d]*", target):
                    self.libraries[target[8:]] = name

    def find(self, need, provides):
        """The package here that has it, or None"""
        if need in OWN:
            return OWN[need]
        if need.startswith("so:"):
            return "musl" if "musl" in need else self.libraries.get(need[3:])
        if need.startswith("cmd:"):
            return self.programs.get(need[4:])
        if need in self.names:
            return need
        libraries = [text[3:] for text in provides.get(need, ()) if text.startswith("so:")]
        if libraries and all(library in self.libraries for library in libraries):
            return self.libraries[libraries[0]]
        return None


def choose(own, packages, provides):
    """{name: names of what it needs} for everything that is taken from Alpine"""
    by_package = {}
    for text, names in provides.items():
        for name in names:
            by_package.setdefault(name, []).append(text)
    chosen, todo = {}, list(WANTED)
    for name in todo:
        if name not in packages:
            sys.exit(f"Alpine has no {name}")
    while todo:
        name = todo.pop(0)
        if name in chosen:
            continue
        needs = chosen[name] = set()
        for text in packages[name][1] + ALSO.get(name, "").split():
            need = plain(text)
            if need[0] == "!":
                continue
            mine = own.find(need, by_package)
            if mine is not None:
                needs.add(mine)
                continue
            if need not in packages:
                others = [x for x in provides.get(need, ()) if not SKIP.fullmatch(x)]
                if not others:
                    if any(SKIP.fullmatch(x) for x in provides.get(need, ())) or SKIP.fullmatch(need):
                        continue
                    sys.exit(f"{name} needs {need}, which nothing provides")
                need = next((x for x in others if x in chosen or x in WANTED), min(others, key=len))
                mine = own.find(need, by_package)
                if mine is not None:
                    needs.add(mine)
                    continue
            if SKIP.fullmatch(need):
                continue
            needs.add(need)
            todo.append(need)
        needs -= {"", name}
    return chosen


def write_list(release, own):
    packages, provides = read_index(release)
    chosen = choose(own, packages, provides)
    old = read_list()[1]
    paths = {name: packages[name][0] for name in chosen}
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        totals = dict(zip(paths, pool.map(lambda path: download(release, path)[1], paths.values())))
    with open(LIST, "w") as file:
        file.write("# Made by alpine.py: the packages of Alpine Linux that Cytosol offers. The number is higher\n"
                   "# for each new version, as packs compares it. Behind it is what the package needs.\n"
                   f"# release {release}\n")
        for name in sorted(paths):
            before = old.get(name)
            number = 1 if not before else before[2] + (before[0] != totals[name])
            file.write(" ".join([totals[name], paths[name], str(number), *sorted(chosen[name])]) + "\n")
    size = sum(os.path.getsize(os.path.join(FILES, os.path.basename(path))) for path in paths.values())
    print(f"{len(paths)} packages, {size >> 20} MB")


def moved(path):
    for old, new in MOVED:
        if path == old or path.startswith(old + "/"):
            return new + path[len(old):]
    return path


def moved_link(path, target):
    """A link leads to the same file as before"""
    if not target.startswith("/"):
        target = "/" + posixpath.join(posixpath.dirname(path), target)
    target = posixpath.normpath(target).lstrip("/")
    if target.split("/")[0] in ("proc", "dev", "run", "var"):
        return "/" + target
    return posixpath.relpath(moved(target), posixpath.dirname(moved(path)))


def convert(name, version, number, needs, place, out, own, taken):
    items = {}
    with tarfile.open(place, "r:gz", ignore_zeros=True) as archive:
        for member in archive:
            path = posixpath.normpath(member.name)
            if LEFT_OUT.match(path) or path in ("bin", "usr"):
                continue
            target = moved(path)
            if target in own.files:
                # Cytosol has this file itself
                if not member.isdir():
                    needs.add(own.files[target])
                continue
            member.name = target
            data = None
            if member.isreg():
                data = archive.extractfile(member).read()
            elif member.issym():
                member.linkname = moved_link(path, member.linkname)
            elif member.islnk():
                member.linkname = moved(posixpath.normpath(member.linkname))
            elif not member.isdir():
                continue
            items[target] = (member, data)
    folder = os.path.join(MORE, name)
    for parent, _, files in os.walk(folder):
        for file in files:
            path = os.path.join(parent, file)
            target = os.path.relpath(path, folder)
            member = tarfile.TarInfo(target)
            if os.path.islink(path):
                member.type, member.linkname, data = tarfile.SYMTYPE, os.readlink(path), None
            else:
                member.mode = 0o755 if os.access(path, os.X_OK) else 0o644
                with open(path, "rb") as handle:
                    data = handle.read()
                member.size = len(data)
            items[target] = (member, data)
    # Directories are only needed if they are empty, or not like others
    parents = {posixpath.dirname(path) for path in items}
    items = {path: item for path, item in items.items()
             if not item[0].isdir() or path not in parents or item[0].mode & 0o7777 != 0o755}
    for path in items:
        if not items[path][0].isdir() and taken.setdefault(path, name) != name:
            raise SystemExit(f"{name}: /{path} is in {taken[path]}, too")
    # Hard links after what they lead to
    order = sorted(items, key=lambda path: (items[path][0].islnk(), path))
    manifest = f"name={name}\nversion={version}\nintversion={number}\n"
    if needs - {name}:
        manifest += "depends=" + " ".join(sorted(needs - {name})) + "\n"
    manifest += "files=\n" + "".join(f"{path}>/{path}\n" for path in sorted(items))
    with open(out + ".tmp", "wb") as raw, gzip.GzipFile("", "wb", 6, raw, 0) as packed, \
            tarfile.open(fileobj=packed, mode="w", format=tarfile.GNU_FORMAT) as archive:
        member = tarfile.TarInfo("manifest")
        member.size = len(manifest.encode())
        archive.addfile(member, io.BytesIO(manifest.encode()))
        for path in order:
            member, data = items[path]
            member.uid = member.gid = member.mtime = 0
            member.uname = member.gname = ""
            member.pax_headers = {}
            archive.addfile(member, io.BytesIO(data) if data is not None else None)
    os.replace(out + ".tmp", out)


def build_one(job):
    convert(*job)


def build(folder, own):
    release, listed = read_list()
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        got = dict(zip(listed, pool.map(lambda entry: download(release, entry[1]), listed.values())))
    os.makedirs(folder, exist_ok=True)
    jobs, wanted = [], set()
    for name, (total, path, number, needs) in listed.items():
        if got[name][1] != total:
            sys.exit(f"{path} has a wrong checksum")
        version = re.search(r"-([^-]+-r\d+)\.apk$", path).group(1)
        out = os.path.join(folder, f"{name}-{version}.tar.gz")
        wanted.add(os.path.basename(out))
        jobs.append((name, version, number, set(needs), got[name][0], out, own, {}))
    for file in os.listdir(folder):
        if file not in wanted and not file.startswith("."):
            os.unlink(os.path.join(folder, file))
    with concurrent.futures.ProcessPoolExecutor(min(6, os.cpu_count())) as pool:
        list(pool.map(build_one, jobs))
    owners = {}
    for job in jobs:
        with tarfile.open(job[5]) as archive:
            for member in archive:
                if member.name != "manifest" and not member.isdir() and owners.setdefault(member.name, job[0]) != job[0]:
                    print(f"/{member.name} is in {owners[member.name]} and {job[0]}")
    for path, name in sorted(owners.items()):
        if path in own.old:
            print(f"/{path} is in {name} and {own.old[path]}, which has to do without it")
    print(f"{len(jobs)} packages in {folder}")


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "list":
        release = next((x for x in sys.argv[2:] if re.fullmatch(r"v\d+\.\d+|edge", x)), read_list()[0])
        write_list(release, Own([x for x in sys.argv[2:] if x.endswith(".tar.gz")]))
    elif len(sys.argv) > 3 and sys.argv[1] == "build":
        build(sys.argv[2], Own(sys.argv[3:]))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
