#!/usr/bin/env bash
# Hands a packed version to the Horny Clipper installed here: bash tools/ship.sh FOLDER
#
# FOLDER is the one tools/pack.sh made. Horny Clipper finds the package within half a minute and installs it once no
# game runs, nothing is being saved, and nobody touches the computer for a moment.
set -euo pipefail
work="${1:?which folder?}"
to="${HORNYCLIPPER_UPDATES:-$USERPROFILE/.hornyclipper/updates}"
packages=("$work"/packed/*-full.nupkg)
[[ -f "${packages[0]}" && -f "$work/packed/releases.win.json" ]] || { echo "$work holds no package." >&2; exit 1; }
mkdir -p "$to"
name="$(basename "${packages[0]}")"
# The list goes last and in one piece, so that it never names what is not there yet.
cp -- "${packages[0]}" "$to/$name.part" && mv -f -- "$to/$name.part" "$to/$name"
cp -- "$work/packed/releases.win.json" "$to/releases.part" && mv -f -- "$to/releases.part" "$to/releases.win.json"
for old in "$to"/*-full.nupkg; do [[ "$(basename "$old")" == "$name" ]] || rm -f -- "$old"; done
echo "Handed over $name."
