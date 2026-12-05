"""Procedural, tileable, weathered PBR textures for Dead Sailors ships (colour + normal maps, 512 px).

Run: py -I tools/textures/make_ship_textures.py
Writes assets/ships/textures/<name>_color.png and <name>_normal.png. Every pattern is built from FFT-filtered noise, so
it tiles seamlessly in both directions (the ship UVs are box-projected in studs; see ds_export.TILE_STUDS).
Look target: "Steamboat reference.png" - rusty black steel with plate seams and rivets, red antifouling, worn white
paint with grime runs, weathered vertical wheelhouse planks, a sooty funnel, oiled deck planks.
"""
import os

import cv2
import numpy as np

N = 512
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "ships", "textures")
rng = np.random.default_rng(1913)


def noise(scale, aniso=(1.0, 1.0), seed=None):
    """Tileable fractal-ish noise: white noise low-passed in the frequency domain. scale ~ feature size in px."""
    r = np.random.default_rng(seed) if seed is not None else rng
    w = r.standard_normal((N, N))
    fy = np.fft.fftfreq(N)[:, None] * aniso[1]
    fx = np.fft.fftfreq(N)[None, :] * aniso[0]
    f2 = fx * fx + fy * fy
    sigma = 1.0 / max(scale, 1e-3)
    filt = np.exp(-f2 / (2 * sigma * sigma))
    out = np.real(np.fft.ifft2(np.fft.fft2(w) * filt))
    out -= out.min()
    return out / (out.max() + 1e-9)


def fbm(scales, weights, aniso=(1.0, 1.0)):
    acc = sum(w * noise(s, aniso) for s, w in zip(scales, weights))
    acc -= acc.min()
    return acc / (acc.max() + 1e-9)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = t[..., None] if t.ndim == 2 else t
    return a * (1 - t) + b * t


def col(rgb):
    return np.array(rgb, dtype=np.float64)[None, None, :] / 255.0


def streaks(length=60, width=1.5, density=0.5, seed=None):
    """Vertical runs (rust / grime drips), tileable: noise stretched along Y."""
    n = noise(2.2, aniso=(1.0 / width, length / 6.0), seed=seed)
    return smoothstep(1 - density * 0.35, 1.0, n)


def drips(count, length=(40, 220), width=(1, 4), seed=None, top_heavy=True):
    """Explicit runs (rust bleed, grime, soot): vertical strokes fading downwards, wrapped so they tile."""
    r = np.random.default_rng(seed)
    img = np.zeros((N, N))
    for _ in range(count):
        x, y = r.integers(0, N, 2)
        l = r.uniform(*length)
        w = r.uniform(*width)
        a = r.uniform(0.35, 1.0)
        steps = int(l)
        wob = np.cumsum(r.normal(0, 0.25, steps))
        for i in range(steps):
            fade = (1 - i / steps) if top_heavy else 1.0
            cx, cy = int(x + wob[i]) % N, int(y + i) % N
            cv2.circle(img, (cx, cy), max(1, int(w * (0.6 + 0.4 * fade))), a * fade, -1)
    img = cv2.GaussianBlur(img, (0, 0), 1.2)
    return np.clip(img, 0, 1)


def seams_h(count, thickness=1.5):
    y = np.arange(N)[:, None] * np.ones((1, N))
    period = N / count
    d = np.abs(((y + period / 2) % period) - period / 2)
    return np.clip(1 - d / thickness, 0, 1)


def seams_v(count, thickness=1.5, offsets=None):
    x = np.ones((N, 1)) * np.arange(N)[None, :]
    period = N / count
    d = np.abs(((x + period / 2) % period) - period / 2)
    return np.clip(1 - d / thickness, 0, 1)


def rivets_along(mask_lines, spacing=14, radius=1.6, axis="h", count=8, offset=0.0):
    img = np.zeros((N, N))
    period = N / count
    for k in range(count):
        c = (k + 0.5) * period + offset
        for t in np.arange(0, N, spacing):
            y, x = (c, t) if axis == "h" else (t, c)
            cv2.circle(img, (int(x) % N, int(y) % N), int(radius), 1.0, -1, lineType=cv2.LINE_AA)
    return cv2.GaussianBlur(img, (0, 0), 0.6)


def scratches(count=60, length=(10, 60), seed=None):
    r = np.random.default_rng(seed)
    img = np.zeros((N, N))
    for _ in range(count):
        x, y = r.integers(0, N, 2)
        a = r.uniform(0, np.pi)
        l = r.uniform(*length)
        x2, y2 = int(x + np.cos(a) * l), int(y + np.sin(a) * l)
        for dx in (-N, 0, N):
            for dy in (-N, 0, N):
                cv2.line(img, (int(x + dx), int(y + dy)), (x2 + dx, y2 + dy), 1.0, 1, lineType=cv2.LINE_AA)
    return img


def normal_from_height(h, strength=4.0):
    gx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    gy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    n = np.dstack([-gx, gy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return (n * 0.5 + 0.5)


def save(name, color, height, strength=4.0):
    os.makedirs(OUT, exist_ok=True)
    c = np.clip(color, 0, 1)
    cv2.imwrite(os.path.join(OUT, name + "_color.png"), (c[..., ::-1] * 255).astype(np.uint8))
    n = normal_from_height(height, strength)
    cv2.imwrite(os.path.join(OUT, name + "_normal.png"), (n[..., ::-1] * 255).astype(np.uint8))
    print("wrote", name)


# --------------------------------------------------------------------------------------------------------------------

def hull_steel():
    base = mix(col((34, 35, 38)), col((66, 66, 68)), fbm([50, 14, 4], [0.55, 0.3, 0.15]))
    worn = smoothstep(0.55, 0.75, fbm([20, 6], [0.7, 0.3]))
    base = mix(base, col((88, 86, 84)), worn * 0.35)
    rust_mask = smoothstep(0.66, 0.86, fbm([60, 20, 5], [0.55, 0.3, 0.15]))
    rust = mix(col((74, 42, 28)), col((128, 72, 40)), noise(3))
    runs = drips(45, (80, 300), (1, 3), seed=3)
    c = mix(base, rust, np.clip(rust_mask * 0.7, 0, 1))
    c = mix(c, col((112, 62, 36)), runs * 0.6)
    c = mix(c, col((22, 20, 19)), drips(40, (80, 300), (2, 6), seed=4) * 0.45)
    seam = np.maximum(seams_h(2, 1.8), seams_v(3, 1.8))
    riv = rivets_along(None, 13, 2.2, "h", 2) + rivets_along(None, 13, 2.2, "v", 3)
    c = mix(c, col((16, 15, 15)), seam * 0.85)
    c = mix(c, col((120, 80, 52)), np.clip(riv, 0, 1) * 0.55)
    c = mix(c, col((120, 116, 110)), scratches(60, (8, 40), 5) * 0.3)
    h = -seam * 0.8 + riv * 0.7 + rust_mask * 0.35 * noise(2) + fbm([6, 2], [0.5, 0.5]) * 0.15
    save("hull_steel", c, h, 5)


def antifouling():
    base = mix(col((118, 24, 20)), col((176, 46, 32)), fbm([30, 8, 3], [0.5, 0.35, 0.15]))
    dirt = smoothstep(0.5, 0.8, fbm([25, 6], [0.6, 0.4]))
    c = mix(base, col((74, 38, 28)), dirt * 0.55)
    c = mix(c, col((60, 18, 14)), drips(50, (60, 260), (1, 4), seed=8) * 0.55)
    c = mix(c, col((210, 140, 120)), scratches(90, (6, 40), 9) * 0.55)
    c = mix(c, col((40, 36, 32)), smoothstep(0.86, 0.92, fbm([5, 2], [0.7, 0.3])) * 0.8)  # bare patches
    seam = seams_h(2, 1.4)
    c = mix(c, col((70, 16, 14)), seam * 0.6)
    h = -seam * 0.6 + dirt * 0.2 + fbm([3, 1.5], [0.5, 0.5]) * 0.15
    save("antifouling", c, h, 4)


def white_paint(name="white_paint", tint=(214, 208, 192)):
    base = mix(col(tint), col(tuple(v * 0.86 for v in tint)), fbm([40, 10, 3], [0.5, 0.3, 0.2]))
    grime = smoothstep(0.45, 0.9, fbm([50, 15], [0.7, 0.3])) * 0.5
    c = mix(base, col((124, 112, 92)), grime)
    c = mix(c, col((128, 84, 48)), drips(45, (50, 240), (1, 3), seed=12) * 0.7)
    c = mix(c, col((92, 84, 72)), drips(30, (80, 300), (2, 5), seed=13) * 0.35)
    chips = smoothstep(0.8, 0.86, fbm([6, 2], [0.7, 0.3]))
    c = mix(c, col((64, 52, 42)), chips * 0.9)
    seam = np.maximum(seams_h(2, 1.2), seams_v(2, 1.2))
    riv = rivets_along(None, 16, 1.8, "h", 2)
    c = mix(c, col((140, 130, 110)), seam * 0.65)
    c = mix(c, col((150, 140, 120)), np.clip(riv, 0, 1) * 0.5)
    h = -seam * 0.5 + riv * 0.5 - chips * 0.4 + fbm([3, 1.2], [0.5, 0.5]) * 0.08
    save(name, c, h, 4)


def planks(name, light, dark, count, vertical, grain_len=90):
    # Planks are rows along X (or columns along Y when vertical); each plank its own tone, grain along its length.
    p = np.zeros((N, N))
    tones = rng.uniform(0, 1, count)
    idx = (np.arange(N) * count // N)
    tone = tones[idx][:, None] * np.ones((1, N))
    g1 = noise(1.4, aniso=(grain_len / 4.0, 1.0))
    g2 = noise(0.7, aniso=(grain_len / 2.0, 1.0))
    grain = np.clip((g1 * 0.6 + g2 * 0.4 - 0.5) * 2.6 + 0.5, 0, 1)
    knots = smoothstep(0.93, 0.98, noise(5)) * 0.8
    seam = seams_h(count, 1.4)
    # butt joints at random positions along each plank
    butts = np.zeros((N, N))
    for k in range(count):
        y0, y1 = k * N // count, (k + 1) * N // count
        for x in rng.integers(0, N, 2):
            butts[y0:y1, max(0, x - 1):x + 1] = 1.0
    base = mix(col(dark), col(light), np.clip(tone * 0.55 + grain * 0.55 - 0.05, 0, 1))
    base = mix(base, col(tuple(v * 0.55 for v in dark)), knots)
    wear = smoothstep(0.55, 0.9, fbm([40, 12], [0.6, 0.4]))
    base = mix(base, col((128, 120, 104)), wear * 0.3)
    base = mix(base, col((40, 30, 22)), drips(25, (40, 160), (1, 3), seed=count) * 0.3)
    base = mix(base, col((30, 22, 16)), np.maximum(seam, butts) * 0.85)
    nails = rivets_along(None, N // 3, 1.2, "h", count, offset=N / count * 0.0)
    base = mix(base, col((40, 38, 36)), np.clip(nails, 0, 1) * 0.7)
    h = -np.maximum(seam, butts) * 0.9 + grain * 0.15 - knots * 0.2
    if vertical:
        base = np.transpose(base, (1, 0, 2))
        h = h.T
    save(name, base, h, 5)


def funnel_black():
    base = mix(col((22, 22, 24)), col((50, 48, 48)), fbm([40, 10, 3], [0.5, 0.3, 0.2]))
    c = mix(base, col((8, 8, 8)), drips(60, (60, 300), (2, 6), seed=21) * 0.6)
    c = mix(c, col((98, 58, 34)), smoothstep(0.72, 0.9, fbm([12, 4], [0.6, 0.4])) * 0.7)
    c = mix(c, col((96, 60, 38)), drips(30, (40, 160), (1, 2.5), seed=22) * 0.5)
    seam = seams_h(3, 1.4)
    riv = rivets_along(None, 12, 1.8, "h", 3)
    c = mix(c, col((80, 76, 72)), np.clip(riv, 0, 1) * 0.5)
    h = -seam * 0.6 + riv * 0.6 + fbm([3], [1]) * 0.1
    save("funnel_black", c, h, 4)


def red_paint():
    base = mix(col((150, 34, 26)), col((186, 52, 36)), fbm([30, 8, 3], [0.5, 0.35, 0.15]))
    c = mix(base, col((60, 24, 20)), drips(40, (40, 200), (1, 3), seed=31) * 0.6)
    c = mix(c, col((20, 18, 18)), drips(25, (60, 260), (2, 5), seed=32) * 0.45)
    c = mix(c, col((50, 40, 36)), smoothstep(0.84, 0.9, fbm([6, 2], [0.7, 0.3])) * 0.8)
    h = fbm([3, 1.2], [0.5, 0.5]) * 0.1
    save("red_paint", c, h, 3)


def iron():
    base = mix(col((34, 34, 36)), col((56, 54, 52)), fbm([20, 6, 2], [0.5, 0.3, 0.2]))
    rust = smoothstep(0.6, 0.85, fbm([14, 4], [0.6, 0.4]))
    c = mix(base, col((112, 62, 34)), rust * 0.85)
    c = mix(c, col((126, 70, 38)), drips(30, (30, 140), (1, 3), seed=42) * 0.6)
    c = mix(c, col((120, 116, 110)), scratches(60, (4, 20), 41) * 0.35)
    h = rust * 0.3 * noise(1.5) + fbm([2], [1]) * 0.1
    save("iron", c, h, 4)


def rail_metal():
    base = mix(col((120, 118, 112)), col((166, 162, 154)), fbm([20, 5, 2], [0.5, 0.3, 0.2]))
    c = mix(base, col((104, 66, 40)), smoothstep(0.7, 0.9, fbm([10, 3], [0.6, 0.4])) * 0.7)
    h = fbm([2], [1]) * 0.08
    save("rail_metal", c, h, 2)


def brass():
    base = mix(col((150, 112, 48)), col((214, 172, 90)), fbm([20, 5], [0.6, 0.4]))
    c = mix(base, col((70, 96, 70)), smoothstep(0.72, 0.9, fbm([10, 3], [0.6, 0.4])) * 0.6)  # verdigris
    h = fbm([2], [1]) * 0.08
    save("brass", c, h, 2)


def rope():
    x = np.arange(N)[None, :] * np.ones((N, 1))
    y = np.arange(N)[:, None] * np.ones((1, N))
    twist = (np.sin((x + y) * 2 * np.pi / 16) * 0.5 + 0.5)
    base = mix(col((128, 104, 70)), col((188, 160, 112)), twist * 0.7 + noise(1) * 0.3)
    save("rope", base, twist * 0.6, 4)


def rubber():
    base = mix(col((22, 22, 22)), col((44, 44, 44)), fbm([10, 2], [0.5, 0.5]))
    x = np.ones((N, 1)) * np.arange(N)[None, :]
    tread = (np.sin(x * 2 * np.pi / 24) > 0.6).astype(float)
    c = mix(base, col((14, 14, 14)), tread * 0.6)
    save("rubber", c, -tread * 0.5 + noise(1) * 0.1, 4)


if __name__ == "__main__":
    hull_steel()
    antifouling()
    white_paint()
    white_paint("cream_paint", (200, 188, 160))
    planks("deck_planks", (176, 136, 92), (104, 74, 48), 8, vertical=False)
    planks("wheelhouse_planks", (150, 104, 64), (82, 54, 34), 10, vertical=True, grain_len=120)
    planks("dark_wood", (98, 68, 44), (54, 36, 24), 6, vertical=False)
    funnel_black()
    red_paint()
    iron()
    rail_metal()
    brass()
    rope()
    rubber()
