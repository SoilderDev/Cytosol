#!/bin/sh
# Makes a folder for a web server from packages:  repository.sh KEY CONF OUT PACKAGE...
#
# KEY is the secret key that signs the list of packages, and CONF the packs.conf with its
# public half. The name of each file has a part of its checksum, so that a file never changes.
set -e

key=$1 conf=$2 out=$3
shift 3

if [ ! -e "$key" ]; then
    echo "There is no key to sign the packages with: $key"
    echo "Copy yours there. If there never was one, \"make key\" creates it."
    exit 1
fi

public=$(openssl pkey -in "$key" -pubout -outform DER | tail -c 32 | od -An -v -tx1 | tr -d ' \n')

if ! grep -q "^repository=[^ ]* $public\$" "$conf"; then
    echo "$key does not belong to the key in $conf,"
    echo "so no system would accept these packages. Its public half is:"
    echo "$public"
    exit 1
fi

rm -rf "$out"
mkdir -p "$out"
echo "packs-index 1" >"$out/list"

for package; do
    manifest=$(tar -xzOf "$package" manifest | sed '/^files=/q')
    field() { echo "$manifest" | sed -n "s/^$1=//p"; }
    hash=$(sha512sum <"$package" | cut -d' ' -f1)
    # GitHub does not keep all characters
    file=$(basename "$package" .tar.gz | tr -c 'A-Za-z0-9._\n-' _).$(echo "$hash" | cut -c1-12).tar.gz

    # A wrong line would make the whole list useless
    line="$(field name) $(field version) $(field intversion)"
    echo "$line" | grep -qE '^[^ ]+ [^ ]+ [0-9]+$' || { echo "$package: bad name or version: $line"; exit 1; }

    cp "$package" "$out/$file"
    echo $line $(stat -c %s "$package") $hash $file $(field depends) >>"$out/list"
done

openssl pkeyutl -sign -rawin -inkey "$key" -in "$out/list" -out "$out/signature"
{ od -An -v -tx1 "$out/signature" | tr -d ' \n'; echo; cat "$out/list"; } >"$out/index"
rm "$out/signature" "$out/list"
