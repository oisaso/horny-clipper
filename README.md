<div align="center">
<img src="assets/hornyclipper.png" width="96" alt="">
<h1>Horny Clipper</h1>
<p><b>Press a key and the last seconds of your game are a clip.</b><br>A native clipper and recorder for Windows. No account, no ads, no watermark.</p>
<p><a href="https://github.com/oisaso/horny-clipper/releases/latest/download/HornyClipper-Setup.exe"><b>Download for Windows</b></a> &nbsp;·&nbsp; <a href="https://github.com/oisaso/horny-clipper/releases">All versions</a> &nbsp;·&nbsp; <a href="#build-it">Build it</a></p>
<img src="assets/window.png" width="100%" alt="The library, with clips sorted by day and game">
</div>

## Get it

1. Download [HornyClipper-Setup.exe](https://github.com/oisaso/horny-clipper/releases/latest/download/HornyClipper-Setup.exe) and run it. It needs 64-bit Windows 10 or 11.
2. Windows may say it doesn't know the file, because it isn't signed yet. Pick **More info**, then **Run anyway**.
3. Play something and press `Alt + F6`.

| Press | To |
|---|---|
| `Alt + F6` | save the last 30 seconds |
| `Alt + F7` | take a screenshot |
| `Alt + F8` | start and stop a recording |
| `Alt + F5` | mark a moment |

You can change every hotkey in Settings, and your games still get the keys. It updates itself while no game is running and nobody is at the computer.

## Watch, edit and send

<img src="assets/player.png" width="100%" alt="An open clip with its trim handles, motion blur and Copy link">

- **Trim** with the two handles and watch in full screen.
- **Edit** cuts parts out of the middle or takes the sound away, and saves a new clip at the same quality.
- **Motion blur** while you record, or added later. It always starts from the original clip, so you can change the strength as often as you like.
- **Optimize** makes a copy under 20 MB, which Discord takes without Nitro.
- **Copy link** uploads one clip, up to 200 MB, and puts its link on your clipboard.
- **Find anything** by game, day, name, length or size, and star your favorites.

## Make it yours

<img src="assets/themes.png" width="100%" alt="The eight themes: Black and white, Blood, Ember, Daylight, Frost, Toxic, Royal and Bubblegum">

- **Eight themes**, or six colors of your own. Text stays readable on all of them.
- **Your own background**, from any PNG or JPEG.
- **Twelve sounds** for clips, screenshots, recordings and markers, or a file of your own.

<img src="assets/sounds.png" width="640" alt="Picking a sound for clips">

The clips in these pictures are made up.

## What it sends

Your clips stay on your computer, in `Videos\Horny Clipper`. Nothing is counted or reported. It uses the internet for two things:

- It asks GitHub for a new version a few times a day.
- **Copy link** sends that one clip to catbox.moe, only when you press it. Anyone who has the link can watch.

## Build it

With Blood 0.0.23, Python with Pillow, and Velopack's `vpk`:

    blood check --all-errors
    blood test clip            (also win, recorder, library, streamdeck)
    bash tools/pack.sh 0.1.22 dist/0.1.22

A release here is tagged `v0.1.22` and has three files from that folder: `release/HornyClipper-Setup.exe`, `packed/HornyClipper-0.1.22-full.nupkg` and
`packed/releases.win.json`. `recorder/online.blood` finds them. `bash tools/ship.sh dist/0.1.22` tries a version on this computer first.

Where things are: `recorder` captures and saves, `library` is the window, `win` talks to Windows and the graphics card (`win/blur.blood` is the
motion blur), `clip` has the settings, and `streamdeck` is the Stream Deck plugin. `tools/shaders.py` compiles `tools/blur.hlsl` and
`tools/sound.py` makes the sounds.

From a script: `HornyClipper.exe clip 30`, `screenshot`, `record` (starts and stops), `mark`, `quit`.
Icons: `tools/monogram.py` draws the logo, `tools/icon.py` cuts every size from it and `tools/skin.py` the window's own.

## Thanks

Horny Clipper is made from [Vial](https://github.com/bentsignal/vial) by bentsignal, under its MIT licence ([LICENSE](LICENSE)). It has its own name,
settings, clips and Stream Deck plugin, so it can be installed next to Vial.
