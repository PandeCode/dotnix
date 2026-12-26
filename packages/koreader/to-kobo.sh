#!/usr/bin/env bash
# koreader-to-kobo [mount]: puts the paperless and suwayomi plugins, the
# certificate patch and the home CA on a kobo, by default the one mounted for
# you
set -euo pipefail

target=${1:-/run/media/$USER/KOBOeReader}/.adds/koreader
if [ ! -d "$target" ]; then
	echo "no koreader at $target" >&2
	exit 1
fi

# store files are read-only, and vfat would keep them that way
cp -r --no-preserve=mode @kobo@/. "$target/"
sync
echo "copied to $target, restart koreader on the kobo"
