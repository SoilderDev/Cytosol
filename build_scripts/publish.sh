#!/bin/sh
# Puts a repository on GitHub, as the files of a release:  publish.sh FOLDER OWNER/NAME TAG
#
# New packages come first, then the list that names them, and at last the old ones go. So the
# repository works at all times, also if this is interrupted.
set -e

folder=$1 repo=$2 tag=$3

if ! gh release view "$tag" -R "$repo" >/dev/null 2>&1; then
    gh release create "$tag" -R "$repo" --latest=false --title "Packages" \
        --notes "The packages of Cytosol, for \`packs\`. They are replaced with each update."
fi

there=$(gh release view "$tag" -R "$repo" --json assets --jq '.assets[] | select(.state == "uploaded") | .name')
has() { echo "$there" | grep -qxF "$1"; }
new=0

for path in "$folder"/*.tar.gz; do
    has "${path##*/}" && continue
    echo "  UPLOAD    ${path##*/}"
    gh release upload "$tag" -R "$repo" --clobber "$path"
    new=$((new + 1))
done

gh release upload "$tag" -R "$repo" --clobber "$folder/index"

for name in $there; do
    [ "$name" = index ] || [ -e "$folder/$name" ] || gh release delete-asset "$tag" "$name" -R "$repo" --yes
done

echo "Published: $new new packages in https://github.com/$repo/releases/tag/$tag"
