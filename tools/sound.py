"""Makes the sounds Horny Clipper plays, from recordings and from nothing: python tools/sound.py

assets/sounds/camera.wav  one shot of a digital SLR, by Smial (CC0)
    commons.wikimedia.org/wiki/File:Auslösegeräusch_SLR_Serienaufnahme_bis_Puffer_voll.oga
assets/sounds/water.wav   one drop of water, by Joseph Sardin (CC0)
    bigsoundbank.com/drops-of-water-1-s1384.html
"""
import wave
import numpy as np

HERE = "assets/sounds/"


def read(path):
    with wave.open(path) as w:
        return np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768, w.getframerate()


def write(path, x, rate):
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def band(x, rate, low, high):
    """Keeps what is between two frequencies, with soft edges."""
    n = len(x) * 2
    f = np.fft.rfftfreq(n, 1 / rate)
    gain = 1 / np.sqrt(1 + (low / np.maximum(f, 1e-3)) ** 6) / np.sqrt(1 + (f / high) ** 4)
    return np.fft.irfft(np.fft.rfft(x, n) * gain, n)[:len(x)]


def fade(x, rate, start, end):
    a, b = int(start * rate), int(end * rate)
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x


def shutter():
    x, rate = read(HERE + "camera.wav")
    x = fade(band(x, rate, 90, 15000), rate, 0.002, 0.03)
    return x / abs(x).max() * 0.9, rate


def drop():
    """Blood is thicker than water: the drop falls at half speed, into a dark stone room."""
    x, rate = read(HERE + "water.wav")
    x = fade(band(x, rate, 500, 9000), rate, 0.004, 0.12)
    slow = 0.52
    x = np.interp(np.arange(0, len(x) - 1, slow), np.arange(len(x)), x)
    x = np.concatenate([x, np.zeros(int(0.45 * rate))])
    t = np.arange(int(0.6 * rate)) / rate
    room = band(np.random.default_rng(3).normal(size=len(t)), rate, 150, 1500) * np.exp(-t * 9) * np.minimum(1, t / 0.012)
    n = len(x) + len(room)
    wet = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(room, n), n)[:len(x)]
    x = band(x / abs(x).max() + 0.22 * wet / abs(wet).max(), rate, 120, 4500)
    x = fade(x[::2], rate // 2, 0.002, 0.3)
    return x / abs(x).max() * 0.9, rate // 2


RATE = 44100


def seconds(n):
    return np.arange(int(n * RATE)) / RATE


def noise(n, seed):
    return np.random.default_rng(seed).normal(size=int(n * RATE))


def sweep(f):
    """A sine with the frequency `f` has at each sample."""
    return np.sin(2 * np.pi * np.cumsum(f) / RATE)


def put(out, x, at, gain=1.0):
    i = int(at * RATE)
    x = x[:len(out) - i]
    out[i:i + len(x)] += x * gain


def small_room(x, wet, seed=5, low=300, high=5000, decay=38):
    """A few early echoes and a short tail, so that it does not sound cut off."""
    t = seconds(0.16)
    room = band(noise(0.16, seed), RATE, low, high) * np.exp(-t * decay) * np.minimum(1, t / 0.004)
    n = len(x) + len(room)
    y = np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(room, n), n)
    return np.concatenate([x, np.zeros(len(room))]) + wet * y / abs(y).max() * abs(x).max()


def snap():
    """Fingers: two bursts right after each other, and a hollow hand."""
    out = np.zeros(int(0.12 * RATE))
    for at, gain, seed in ((0, 0.35, 1), (0.009, 1.0, 2)):
        t = seconds(0.09)
        put(out, band(noise(0.09, seed), RATE, 1300, 5200) * np.exp(-t * 190), at, gain)
        put(out, np.sin(2 * np.pi * 1750 * t) * np.exp(-t * 130), at, gain * 0.55)
    return small_room(out, 0.28)


def pop():
    t = seconds(0.14)
    f = 330 + 900 * (1 - np.exp(-t * 26))
    return sweep(f) * np.exp(-t * 34) * np.minimum(1, t / 0.002) + 0.12 * np.append(band(noise(0.01, 4), RATE, 900, 6000), np.zeros(len(t) - int(0.01 * RATE)))


def thump():
    t = seconds(0.32)
    body = np.tanh(3 * sweep(72 + 170 * np.exp(-t * 38)) * np.exp(-t * 13))
    click = band(noise(0.32, 6), RATE, 700, 3500) * np.exp(-t * 260)
    return body + 0.5 * click / abs(click).max()


def cassette():
    """A key goes down, and the catch falls in."""
    out = np.zeros(int(0.2 * RATE))
    for at, gain, seed, f in ((0, 0.6, 7, 520), (0.075, 1.0, 8, 340)):
        t = seconds(0.1)
        put(out, band(noise(0.1, seed), RATE, 500, 7000) * np.exp(-t * 210), at, gain * 0.7)
        for k, much in ((1, 0.8), (2.76, 0.4), (5.4, 0.2)):
            put(out, np.sin(2 * np.pi * f * k * t) * np.exp(-t * 75 * k ** 0.5), at + 0.001, gain * much)
    return small_room(out, 0.15, low=200, high=3500)


def whoosh():
    """Air going by: noise that gets brighter and darker again."""
    n = 0.42
    t = seconds(n)
    x, out = noise(n, 9), np.zeros(len(t))
    where = np.sin(np.pi * np.minimum(1, (t / n) ** 0.8))
    bands = [250, 500, 900, 1500, 2400, 3800]
    for i, f in enumerate(bands):
        out += band(x, RATE, f * 0.75, f * 1.35) * np.exp(-((where * (len(bands) - 1) - i) ** 2) / 1.1)
    return out * np.sin(np.pi * (t / n) ** 0.75) ** 2


def arcade():
    """Two notes of an old game, the second a fourth above."""
    out = np.zeros(int(0.27 * RATE))
    for at, f, long, fall in ((0, 987.8, 0.07, 6), (0.07, 1318.5, 0.2, 17)):
        t = seconds(long)
        x = sum(np.sin(2 * np.pi * f * k * t) / k for k in (1, 3, 5, 7))
        put(out, x * np.exp(-t * fall) * np.minimum(1, t / 0.001), at)
    return band(out, RATE, 200, 7000)


def laser():
    t = seconds(0.24)
    f = 160 + 2500 * np.exp(-t * 17)
    turn = np.cumsum(f) / RATE
    x = sum(np.sin(2 * np.pi * k * turn) / k for k in (1, 2, 3, 4))
    return band(x * np.exp(-t * 11) * np.minimum(1, t / 0.001), RATE, 150, 6000)


def wood(f, long=0.24, fall=20):
    """A bar of wood under a soft stick."""
    t = seconds(long)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t * fall) + 0.28 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t * fall * 3.4)
    return x * np.minimum(1, t / 0.0015)


def two(first, second):
    """Two notes: up for a start, down for an end."""
    out = np.zeros(int(0.36 * RATE))
    put(out, wood(first), 0)
    put(out, wood(second), 0.1)
    return out


def tick():
    """Small and high, for a marker: it must not be taken for a clip."""
    return small_room(wood(1480, 0.08, 85), 0.12)


def even(x, rate):
    """As loud as the others: what the loudest twentieth of a second has, as far as the peak allows. Ears hear
    less of what is low."""
    heard = band(x, rate, 180, 9000)
    k = int(0.05 * rate)
    power = np.sqrt(np.convolve(heard ** 2, np.ones(k) / k).max())
    return x * min(0.22 / power, 0.9 / abs(x).max())


def made(make, half):
    x = fade(band(make(), RATE, 35, 9500 if half else 16000), RATE, 0.0005, 0.03)
    return (x[::2], RATE // 2) if half else (x, RATE)


def lead(x, rate):
    """Starts with a moment of silence, 0.03 s in all. Windows leaves out the first hundredth of a second
    when it tells Horny Clipper what Horny Clipper plays, and what is missing there would stay in clips."""
    onset = np.argmax(abs(x) > 0.01 * abs(x).max())
    return np.concatenate([np.zeros(max(0, int(0.03 * rate) - onset)), x]), rate


# In the order of `clip.TUNES`. A number in the settings stands for each, so new ones go last.
TUNES = (("snap", lambda: made(snap, False)), ("pop", lambda: made(pop, True)), ("thump", lambda: made(thump, True)),
         ("cassette", lambda: made(cassette, False)), ("whoosh", lambda: made(whoosh, True)), ("arcade", lambda: made(arcade, True)),
         ("laser", lambda: made(laser, True)), ("rise", lambda: made(lambda: two(523.25, 783.99), True)),
         ("fall", lambda: made(lambda: two(783.99, 523.25), True)), ("tick", lambda: made(tick, True)), ("shutter", shutter), ("drop", drop))

with open("recorder/sounds.blood", "w", newline="\n") as f:
    f.write("// Generated by tools/sound.py. Do not edit.\nnamespace recorder\n\n")
    for name, make in TUNES:
        path = f"{HERE}{name}.wav"
        x, rate = make()
        write(path, *lead(even(x, rate), rate))
        data = open(path, "rb").read()
        text = "".join("\\x%02x" % b for b in data)
        f.write(f'pub const {name.upper()}: [u8; {len(data)}] = b"{text}"\n')
        print(name, len(data), "bytes")
