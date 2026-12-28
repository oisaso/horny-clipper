"""Horny Clipper's logo: an H woven through a ring, white on black. `tools/icon.py` and `tools/skin.py` cut
every picture from it, and it is drawn anew for each size so that small ones stay clear.
"""
import numpy as np
from PIL import Image

def monogram(size, stroke=45.0, gap=13.0, bar=37.0, room=1.0):
    """How white each point is, from 0 to 1, `size` by `size`. The H is 538 high; `room` is how much space
    there is around it, 1 for none. `stroke`, `gap` and `bar` are how thick its lines, the cuts and the bar are."""
    n = 8
    side = 538.0 * room
    y, x = np.mgrid[0:size * n, 0:size * n]
    x, y = ((x + .5) / (size * n) - .5) * side, ((y + .5) / (size * n) - .5) * side
    r = np.hypot(x, y)
    mid = 207.0
    ring = np.abs(r - mid) <= stroke / 2
    near_ring = np.abs(r - mid) <= stroke / 2 + gap
    tall = np.abs(y) <= 269
    left, right = np.abs(x + 83) <= stroke / 2, np.abs(x - 83) <= stroke / 2
    near_left, near_right = np.abs(x + 83) <= stroke / 2 + gap, np.abs(x - 83) <= stroke / 2 + gap
    # The left leg is in front at the top and behind at the foot, the right one the other way round.
    legs = tall & ((left & ~(near_ring & (y > 0))) | (right & ~(near_ring & (y < 0))))
    ring &= ~((near_left & (y < 0)) | (near_right & (y > 0)))
    cross = (np.abs(y) <= bar / 2) & (np.abs(x) <= 83)
    out = (legs | ring | cross).astype(float)
    return out.reshape(size, n, size, n).mean((1, 3))

def picture(level, ink=(255, 255, 255), alpha=None):
    """`level` in one colour, clear where it is 0."""
    out = np.zeros(level.shape + (4,), np.uint8)
    out[..., :3] = ink
    out[..., 3] = (level * 255).round()
    return Image.fromarray(out, "RGBA")

def for_size(size, room=1.0):
    """The logo as it is clearest in a picture `size` across: thicker lines and wider cuts when it is small."""
    if size <= 20: return monogram(size, 72, 30, 60, room)
    if size <= 32: return monogram(size, 60, 24, 50, room)
    if size <= 48: return monogram(size, 52, 18, 42, room)
    return monogram(size, room=room)
