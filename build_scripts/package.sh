#!/bin/sh
# Makes a package for packs:  package.sh NAME VERSION "DEPENDS" FOLDER OUT
#
# FOLDER has the files as they will be in the system. If it has a manifest already, that is
# used, and says where the files belong. The archive is the same each time.
set -e

name=$1 version=$2 depends=$3 folder=$4 out=$5

if [ ! -e "$folder/manifest" ]; then
    # 1.2.3 becomes 1002003, and a letter behind it the last digits: 3.8a is 3008001.
    # A fourth number, as in 1.9.17p2, gets the last digit: 1009172. A program that has one needs
    # one in each version, if necessary p0, as the next would be lower otherwise.
    # Candidates for 2.0.0 come before it: 2.0.0-rc1 is 1999910, and 2.0.0-rc1-2 is 1999912.
    number=$(echo "$version" | awk '{
        letter = match($0, /[a-z]$/) ? index("abcdefghijklmnopqrstuvwxyz", substr($0, RSTART)) : 0
        candidate = match($0, /-rc[0-9](-[0-9])?$/) ? substr($0, RSTART + 3, 1) * 10 + substr($0, RSTART + 5) : 0
        parts = split($0, part, /[^0-9]+/)
        number = part[1] * 1000000 + part[2] * 1000 + part[3] + letter
        if ($0 ~ /^20[0-9][0-9][0-9][0-9][0-9][0-9]$/) number = $0    # a date
        if (!candidate && parts > 3 && part[4] != "") number += part[3] * 9 + part[4]
        printf "%d", candidate && !part[3] ? number - 100 + candidate : number
    }')

    # Programs with several names: one file, and links to it
    find "$folder" -type f -links +1 -printf '%i %p\n' | sort | while read -r inode path; do
        if [ "$inode" = "$last" ] && [ "${path%/*}" = "${first%/*}" ]; then
            ln -sf "${first##*/}" "$path"
        else
            last=$inode first=$path
        fi
    done

    {
        echo "name=$name"
        echo "version=$version"
        echo "intversion=$number"
        [ -z "$depends" ] || echo "depends=$depends"
        echo "files="
        # Directories are only needed if they are empty, or not like others
        cd "$folder"
        find . -mindepth 1 \( ! -type d -o -empty -o ! -perm 755 \) -printf '%P\n' | LC_ALL=C sort |
            sed 's#.*#&>/&#'
    } >"$out.tmp"
    mv "$out.tmp" "$folder/manifest"
fi

{ echo manifest; sed '1,/^files=/d; s/>[^>]*$//' "$folder/manifest"; } |
    tar -C "$folder" -cf - --no-recursion --mtime=@0 --owner=0 --group=0 --numeric-owner --format=gnu -T - >"$out.tar"
gzip -9n <"$out.tar" >"$out.tmp"
rm "$out.tar"
mv "$out.tmp" "$out"
