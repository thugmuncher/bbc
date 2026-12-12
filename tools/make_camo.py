"""Generates the tileable camo textures in assets/camo/.

Run: python3 tools/make_camo.py
Every pattern is made from periodic noise, so it tiles seamlessly when a
Roblox Texture repeats it across a part. Upload each PNG to Roblox (Creator
Hub > Development Items > Decals) and paste the image id into
Config.CamoTextures.
"""

import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 512
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "camo")


def noise(seed, scale, stretch=(1.0, 1.0)):
    """Smooth periodic noise in 0..1. `scale` ~ blob size in pixels."""
    rng = np.random.default_rng(seed)
    white = rng.standard_normal((SIZE, SIZE))
    fy = np.fft.fftfreq(SIZE)[:, None] * stretch[1]
    fx = np.fft.fftfreq(SIZE)[None, :] * stretch[0]
    f = np.sqrt(fx * fx + fy * fy)
    sigma = 1.0 / scale
    spectrum = np.fft.fft2(white) * np.exp(-(f / sigma) ** 2)
    n = np.real(np.fft.ifft2(spectrum))
    n -= n.min()
    return n / n.max()


def layered(base, layers):
    """base: RGB tuple. layers: list of (mask bool array, RGB)."""
    img = np.zeros((SIZE, SIZE, 3), dtype=np.uint8)
    img[:] = base
    for mask, color in layers:
        img[mask] = color
    return img


def grain(img, seed, amount=10):
    rng = np.random.default_rng(seed)
    g = rng.integers(-amount, amount + 1, (SIZE, SIZE, 1))
    return np.clip(img.astype(int) + g, 0, 255).astype(np.uint8)


def save(name, arr):
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray(arr).save(os.path.join(OUT, name + ".png"))
    print("wrote", name)


def desert():
    a, b = noise(11, 40), noise(12, 22)
    return grain(layered((196, 172, 128), [
        (a > 0.58, (158, 128, 90)),
        (b > 0.66, (120, 94, 66)),
        ((a < 0.3) & (b < 0.45), (214, 196, 156)),
    ]), 1)


def snow():
    # Our own snow pattern: white base, cold grey branch shapes, a few dark
    # twig flecks. Stretched noise gives the broken, vertical "branch" look.
    a = noise(21, 28, (0.8, 2.2))
    b = noise(22, 12, (1.0, 1.6))
    c = noise(23, 6)
    return grain(layered((232, 235, 238), [
        (a > 0.6, (176, 184, 192)),
        ((b > 0.7) & (a > 0.45), (120, 128, 134)),
        (c > 0.82, (78, 82, 80)),
    ]), 2, 6)


def jet_black_white():
    # Jet black with white markings: clusters of short parallel slashes
    # (like claw / tally marks) at two angles, plus thin chevrons.
    img = Image.new("RGB", (SIZE, SIZE), (14, 14, 16))
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(31)

    def wrapped_line(p1, p2, w):
        for ox in (-SIZE, 0, SIZE):  # wrapped copies so it tiles
            for oy in (-SIZE, 0, SIZE):
                d.line([(p1[0] + ox, p1[1] + oy), (p2[0] + ox, p2[1] + oy)], fill=(228, 228, 228), width=w)

    for i in range(14):
        cx, cy = rng.integers(0, SIZE, 2)
        ang = np.radians(35 if i % 2 == 0 else -55)
        dx, dy = np.cos(ang), np.sin(ang)
        length = rng.integers(26, 48)
        for k in range(3):
            ox, oy = -dy * k * 9, dx * k * 9
            wrapped_line((cx + ox, cy + oy), (cx + ox + dx * length, cy + oy + dy * length), 4)
    for _ in range(6):
        cx, cy = rng.integers(0, SIZE, 2)
        wrapped_line((cx - 18, cy), (cx, cy + 14), 3)
        wrapped_line((cx, cy + 14), (cx + 18, cy), 3)
    return grain(np.array(img), 3, 5)


def flora():
    # Vertical stripes of green and brown over a light khaki-green base.
    a = noise(41, 30, (0.35, 3.5))
    b = noise(42, 20, (0.35, 3.5))
    return grain(layered((168, 170, 120), [
        (a > 0.6, (92, 112, 66)),
        (b > 0.68, (118, 84, 58)),
    ]), 4)


def berezka():
    # Birch-leaf look: pale grey-green base with small dark-green leaf dashes.
    a = noise(51, 7, (2.4, 1.0))
    b = noise(52, 30)
    return grain(layered((176, 184, 156), [
        (b > 0.6, (150, 160, 124)),
        (a > 0.74, (74, 96, 62)),
    ]), 5)


def ttsko():
    # Big blobs: green base, brown and sand patches.
    a, b = noise(61, 34), noise(62, 30)
    return grain(layered((104, 120, 70), [
        (a > 0.6, (110, 82, 54)),
        (b > 0.66, (182, 166, 118)),
    ]), 6)


def partizan():
    # Dark leaf shapes: olive-brown base, darker leaves and a few light gaps.
    a = noise(71, 18, (1.0, 1.4))
    b = noise(72, 26)
    img = layered((92, 88, 60), [
        (a > 0.62, (52, 58, 38)),
        (b > 0.72, (140, 128, 92)),
    ])
    blur = Image.fromarray(img).filter(ImageFilter.ModeFilter(5))
    return grain(np.array(blur), 7)


def snow_woodland():
    # From the reference photo: dark woodland underneath (charcoal, olive,
    # brown) with big broken white snow patches and light grey edges.
    a, b, c = noise(81, 30), noise(82, 26), noise(83, 22, (1.0, 1.4))
    d = noise(84, 9)
    return grain(layered((58, 60, 54), [
        (a > 0.55, (92, 96, 70)),
        (b > 0.62, (84, 70, 54)),
        ((c > 0.53) & (d > 0.38), (176, 180, 182)),
        ((c > 0.58) & (d > 0.45), (236, 238, 240)),
    ]), 8)


def oak(seed, base, mid, light, dark):
    """Spotted oak-leaf camo (the patrol pants reference): clusters of small
    spots in light, mid and dark colours that gather in larger patches."""
    patch, patch2 = noise(seed, 40), noise(seed + 4, 30)
    s1, s2, s3 = noise(seed + 1, 16), noise(seed + 2, 7), noise(seed + 3, 7)
    return grain(layered(base, [
        (s1 > 0.5, mid),
        ((patch > 0.35) & (s2 > 0.55), light),
        ((patch2 > 0.3) & (s3 > 0.56), dark),
    ]), seed, 9)


def preview(names):
    tile = 160
    sheet = Image.new("RGB", (tile * len(names), tile + 24), (30, 30, 30))
    d = ImageDraw.Draw(sheet)
    for i, n in enumerate(names):
        img = Image.open(os.path.join(OUT, n + ".png")).resize((tile, tile))
        sheet.paste(img, (i * tile, 0))
        d.text((i * tile + 6, tile + 6), n, fill=(230, 230, 230))
    sheet.save(os.path.join(OUT, "_preview.png"))


if __name__ == "__main__":
    patterns = {
        "DesertCamo": desert,
        "SnowCamo": snow,
        "JetBlackWhite": jet_black_white,
        "Flora": flora,
        "Berezka": berezka,
        "TTsKO": ttsko,
        "Partizan": partizan,
        "SnowWoodland": snow_woodland,
        "OakGreen": lambda: oak(91, (70, 104, 60), (52, 80, 46), (196, 160, 104), (36, 34, 30)),
        "OakBrown": lambda: oak(95, (112, 96, 74), (82, 70, 56), (200, 170, 120), (40, 38, 42)),
    }
    for name, fn in patterns.items():
        save(name, fn())
    preview(list(patterns))
