# Horny Clipper

Clips and records your games on Windows. Press a key and the last seconds are a clip. Native, small, and written in
[Blood](https://github.com/anomalyco/blood).

![The window of Horny Clipper](assets/window.png)

## Get it

Download **[HornyClipper-Setup.exe](https://github.com/oisaso/horny-clipper/releases/latest/download/HornyClipper-Setup.exe)** and run it.
Windows 10 or 11, 64-bit. The file is not signed, so Windows may say that it does not know it: *More info*, then *Run anyway*.

At first, `Alt + F6` saves the last 30 seconds, `Alt + F7` takes a screenshot, `Alt + F8` starts and stops a recording, and `Alt + F5` marks a
moment. All of them can be changed in Settings, and your games still get the keys.

It updates itself, when no game runs and nobody is at the computer for a moment.

## What it can do

- Clips and screenshots by day and game, by day or by game, sorted by newest, oldest, longest, largest or name.
- Filters by game and favorites, next to the search; a star on a card or in the menu makes a clip a favorite.
- Black and white at first, or one of seven other themes (Daylight, Blood, Ember, Frost, Toxic, Royal, Bubblegum), or six colors of your own under
  Settings > Appearance, with a picker and `#RRGGBB`. Words stay readable on whatever is picked.
- A picture of your own behind the window, under Settings > Appearance. A copy is kept beside the settings, and dimmed where words could not be
  read on it (`library/wall.blood`).
- Twelve sounds to pick from for clips, screenshots, the start and end of a recording and markers, or a file of your own, under
  Settings > Sound effects (`clip/tunes.blood`, `win/tune.blood`). `python tools/sound.py` makes them.
- Three card sizes, and a clean style or glass with a soft or strong glow. The notices wear the same colors.
- Motion blur under Settings > Recording: Light, Medium or Strong. `win/blur.blood` works out on the graphics card how things
  moved between captured pictures and fills that in. `python tools/shaders.py` compiles `tools/blur.hlsl` (needs the Windows SDK).
- Motion blur, under an open clip or with a right click on one, does the same to a clip that is already saved: a new clip beside it, always
  made from the one without, so that its strength can be changed as often as one likes. What was recorded into it stays, and uneven steps of the camera are evened out (`library/blurred.blood`, `win/film.blood`).
- Copy link, under an open clip or with a right click on one: only then the clip goes to catbox.moe, as `clip.mp4`, and its link
  to the clipboard (`library/link.blood`). Pressed again on the way, it stops. catbox.moe takes up to 200 MB.

## What it sends

Your clips stay on your computer, in `Videos\Horny Clipper`. There are no accounts, and nothing is counted or reported. Two things use the internet:

- It asks GitHub for a new version a few times a day.
- **Copy link** sends that one clip to catbox.moe, only when you press it. Anyone who has the link can watch.

## Build it

With Blood 0.0.23, Python with Pillow, and Velopack's `vpk`:

    blood check --all-errors
    blood test clip            (also win, recorder, library, streamdeck)
    bash tools/pack.sh 0.1.22 dist/0.1.22

A release here is tagged `v0.1.22` and has three files from that folder: `release/HornyClipper-Setup.exe`, `packed/HornyClipper-0.1.22-full.nupkg` and
`packed/releases.win.json`. `recorder/online.blood` finds them. `bash tools/ship.sh dist/0.1.22` tries a version on this computer first.

From a script: `HornyClipper.exe clip 30`, `screenshot`, `record` (starts and stops), `mark`, `quit`.
Icons: `tools/monogram.py` draws the logo, `tools/icon.py` cuts every size from it and `tools/skin.py` the window's own.

## Thanks

Horny Clipper is made from [Vial](https://github.com/bentsignal/vial) by bentsignal, under its MIT licence ([LICENSE](LICENSE)). It has its own name,
settings, clips and Stream Deck plugin, so it can be installed next to Vial.
