#!/usr/bin/env python3
"""Writes firefox.list: the files of Alpine Linux that the package "firefox" is made from.

    python3 build_scripts/firefox-list.py [RELEASE]     a new one, for example v3.23

Building Firefox takes hours and many gigabytes, and Alpine uses musl as Cytosol does, so its
programs run here, too. Alpine only keeps the newest version of each package. Run this when a
download fails, or for a new Firefox, and commit the result. The list has the checksums, so
everybody who builds Cytosol gets the same files.
"""
import concurrent.futures, hashlib, io, os, re, sys, tarfile, urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
LIST = os.path.join(HERE, "firefox.list")
FILES = os.path.join(HERE, "..", "downloads", "firefox")
WANTED = ["firefox-esr", "dbus", "shared-mime-info", "librsvg"]

# What Cytosol has itself, what is only for installing them, and codecs and drivers that Firefox
# can do without
SKIP = re.compile(r"musl|busybox.*|ca-certificates.*|hwdata.*|xkeyboard-config|gobject-introspection|pkgconf|"
                  r"gtk-update-icon-cache|x265.*|ffmpeg.*|mesa.*|llvm.*|cups.*")


def read_old():
    try:
        with open(LIST) as file:
            text = file.read()
    except FileNotFoundError:
        return "v3.23", None, None
    release = re.search(r"^# release (\S+)", text, re.M).group(1)
    version = re.search(r"^# version (\S+)-(\d+)", text, re.M)
    return release, version.group(1), int(version.group(2))


def fetch(url):
    with urllib.request.urlopen(url) as answer:
        return answer.read()


def main():
    release, old_version, count = read_old()
    if len(sys.argv) > 1:
        release = sys.argv[1]
    base = f"https://dl-cdn.alpinelinux.org/alpine/{release}"
    packages, provides = {}, {}

    for folder in ("main", "community"):
        with tarfile.open(fileobj=io.BytesIO(fetch(f"{base}/{folder}/x86_64/APKINDEX.tar.gz"))) as archive:
            index = archive.extractfile("APKINDEX").read().decode()
        for block in index.split("\n\n"):
            fields = dict(line.split(":", 1) for line in block.splitlines() if ":" in line)
            if "P" not in fields:
                continue
            name = fields["P"]
            packages[name] = (f"{folder}/x86_64/{name}-{fields['V']}.apk", fields.get("D", "").split(), fields["V"])
            for text in fields.get("p", "").split():
                provides.setdefault(re.split("[=<>~]", text)[0], []).append(name)

    chosen, todo = set(), list(WANTED)
    while todo:
        name = re.split("[=<>~]", todo.pop())[0]
        if name[0] in "!/":
            continue
        if name not in packages:
            others = provides.get(name)
            if not others:
                sys.exit(f"nothing provides {name}")
            # The small one, if there are several
            name = next((x for x in others if x in chosen or x.endswith("-en")), others[0])
        if name in chosen or SKIP.fullmatch(name):
            continue
        chosen.add(name)
        todo += packages[name][1]

    os.makedirs(FILES, exist_ok=True)

    def checksum(path):
        place = os.path.join(FILES, os.path.basename(path))
        if not os.path.exists(place):
            data = fetch(f"{base}/{path}")
            with open(place + ".tmp", "wb") as file:
                file.write(data)
            os.replace(place + ".tmp", place)
        with open(place, "rb") as file:
            return hashlib.sha256(file.read()).hexdigest()

    paths = sorted(packages[name][0] for name in chosen)
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        lines = [f"{total}  {path}\n" for total, path in zip(pool.map(checksum, paths), paths)]

    version = packages["firefox-esr"][2].split("-")[0]
    count = count + 1 if version == old_version else 1
    with open(LIST, "w") as file:
        file.write("# Made by firefox-list.py: what the package firefox consists of. The number behind the\n"
                   "# version counts the lists with the same Firefox.\n"
                   f"# release {release}\n# version {version}-{count}\n")
        file.writelines(lines)
    print(f"Firefox {version}-{count}: {len(lines)} files")


main()
