#!/usr/bin/env bash
# Builds and packs Horny Clipper: bash tools/pack.sh VERSION FOLDER
#
# What to hand out ends up in FOLDER/release. Needs blood, python (with Pillow) and Velopack's packer, vpk;
# VPK can name another way to start it, such as VPK="dotnet C:/tools/vpk.dll".
# To sign the files, name a script that takes -Path FILES: git config hornyclipper.sign C:/path/to/sign-files.ps1
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
version="${1:?which version?}"
work="${2:?into which folder?}"
read -ra vpk <<< "${VPK:-vpk}"
sign="$(git config --get hornyclipper.sign 2>/dev/null || true)"

[[ ! -e "$work" ]] || { echo "$work is already there." >&2; exit 1; }
mkdir -p "$work/app" "$work/plugin" "$work/packed" "$work/release"

build() { blood build "$1.main" -o "$2" --release; python tools/finish.py "$2" "$3" "$version"; }
build recorder "$work/app/HornyClipper.exe" "Horny Clipper"
build library "$work/app/HornyClipperLibrary.exe" "Horny Clipper"
build streamdeck "$work/plugin/HornyClipperDeck.exe" "Horny Clipper for Stream Deck"

# Blood programs need Microsoft's C runtime, which a fresh Windows does not have.
runtime=("/c/Program Files (x86)/Microsoft Visual Studio/"*/*/VC/Redist/MSVC/*/x64/*CRT/vcruntime140.dll)
cp -- "${runtime[-1]}" "$work/app/"
cp -- "${runtime[-1]}" "$work/plugin/"
# The licence of the code Horny Clipper is made from goes wherever Horny Clipper goes.
cp -- LICENSE "$work/app/LICENSE.txt"
cp -- LICENSE "$work/plugin/LICENSE.txt"

extra=()
if [[ -n "$sign" ]]; then
  powershell -NoProfile -ExecutionPolicy Bypass -File "$sign" -Path "$work/plugin/HornyClipperDeck.exe"
  extra=(--signTemplate "powershell -NoProfile -ExecutionPolicy Bypass -File \"$sign\" -Path {{file}}")
fi
python tools/plugin.py "$work/plugin" "$version" "$work/app/HornyClipper.streamDeckPlugin"

"${vpk[@]}" pack -u HornyClipper -v "$version" -p "$work/app" -e HornyClipper.exe --packTitle "Horny Clipper" --packAuthors dockz \
  -i assets/hornyclipper.ico -c win -r win-x64 -o "$work/packed" --delta None --noPortable --skipVeloAppCheck \
  --shortcuts StartMenuRoot "${extra[@]}"

cp -- "$work"/packed/*Setup.exe "$work/release/HornyClipper-Setup.exe"
[[ -n "$sign" ]] || echo "Not signed: Windows SmartScreen will warn about HornyClipper-Setup.exe on other computers."
ls -l "$work/release"
