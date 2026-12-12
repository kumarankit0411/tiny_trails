"""
Generates seamless 512x512 hand-painted Studio Ghibli gouache architectural textures
for our Himalayan villages & landmarks (Hanle, IAO Observatory, Monastery, Demchok & Spiti).
"""

import math
import os
import random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = "/Users/ankitk/Desktop/projects/adv-camp-slice/Art/Textures/Ghibli"
os.makedirs(OUT_DIR, exist_ok=True)
SIZE = 512


def tileable_noise(size: int, scale: int, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    grid = rng.random((scale, scale), dtype=np.float32)
    img = Image.fromarray((grid * 255).astype(np.uint8), mode="L")
    img = img.resize((size, size), resample=Image.Resampling.BICUBIC)
    return np.asarray(img, dtype=np.float32) / 255.0


def fbm_tile(size: int, seed: int) -> np.ndarray:
    a = tileable_noise(size, 6, seed)
    b = tileable_noise(size, 14, seed + 17)
    c = tileable_noise(size, 32, seed + 43)
    d = tileable_noise(size, 64, seed + 89)
    return a * 0.45 + b * 0.30 + c * 0.17 + d * 0.08


def save_rgb(arr: np.ndarray, name: str):
    arr = np.clip(arr * 255.0, 0, 255).astype(np.uint8)
    path = os.path.join(OUT_DIR, name)
    Image.fromarray(arr, mode="RGB").save(path)
    print(f"[TEX] Saved {path}")


def paint_ladakhi_plaster(filename: str, base_rgb, warm_rgb, cool_rgb, seed: int):
    """Hand-troweled Ghibli lime mud-plaster with painterly brush dabs & warm base weathering."""
    n1 = fbm_tile(SIZE, seed)
    n2 = fbm_tile(SIZE, seed + 101)
    # Soft quantized gouache value variation
    step = np.clip((n1 - 0.32) / 0.36, 0.0, 1.0)
    step = step * step * (3.0 - 2.0 * step)

    img = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    for c in range(3):
        col = cool_rgb[c] * (1.0 - step) + warm_rgb[c] * step
        col = col * 0.65 + base_rgb[c] * 0.35
        col *= (0.94 + n2 * 0.12)
        img[:, :, c] = col

    # Subtle painterly trowel brush streaks + faint plaster weathering flecks
    pil = Image.fromarray(np.clip(img * 255, 0, 255).astype(np.uint8))
    draw = ImageDraw.Draw(pil, "RGBA")
    rng = random.Random(seed + 55)
    for _ in range(180):
        x = rng.randint(0, SIZE)
        y = rng.randint(0, SIZE)
        w = rng.randint(18, 64)
        h = rng.randint(6, 20)
        shade = rng.choice([(255, 248, 232, 22), (185, 162, 134, 24), (212, 198, 178, 18)])
        draw.ellipse((x - w, y - h, x + w, y + h), fill=shade)
    # Fine hand-drawn plaster crack wisps
    for _ in range(14):
        cx, cy = rng.randint(20, SIZE - 20), rng.randint(20, SIZE - 20)
        pts = [(cx, cy)]
        for _ in range(5):
            cx += rng.randint(-14, 14)
            cy += rng.randint(6, 20)
            pts.append((cx, cy))
        draw.line(pts, fill=(138, 118, 96, 65), width=2)

    pil = pil.filter(ImageFilter.GaussianBlur(radius=0.6))
    pil.save(os.path.join(OUT_DIR, filename))
    print(f"[TEX] Saved {os.path.join(OUT_DIR, filename)}")


def paint_stone_masonry():
    """Cozy Image-1 style hand-painted coursed river-stone & slate wall with mortar & ochre dust."""
    mortar_n = fbm_tile(SIZE, 301)
    bg = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    bg[:, :, 0] = 0.42 + mortar_n * 0.10
    bg[:, :, 1] = 0.38 + mortar_n * 0.09
    bg[:, :, 2] = 0.33 + mortar_n * 0.08
    pil = Image.fromarray(np.clip(bg * 255, 0, 255).astype(np.uint8))
    draw = ImageDraw.Draw(pil, "RGBA")

    rng = random.Random(309)
    palette = [
        (178, 162, 138),
        (158, 146, 132),
        (192, 172, 142),
        (142, 138, 136),
        (168, 145, 118),
        (134, 126, 118),
    ]
    rows = 9
    row_h = SIZE // rows
    for r in range(rows):
        y0 = r * row_h + 3
        y1 = (r + 1) * row_h - 3
        x = -rng.randint(0, 45)
        while x < SIZE + 20:
            w = rng.randint(46, 98)
            col = list(rng.choice(palette))
            # Subtle per-stone warmth
            jitter = rng.randint(-10, 10)
            col = tuple(max(40, min(235, c + jitter)) for c in col)
            box = (x + 3, y0 + rng.randint(-2, 2), x + w - 3, y1 + rng.randint(-2, 2))
            draw.rounded_rectangle(box, radius=11, fill=col + (255,), outline=(86, 76, 66, 200), width=2)
            # Top sunlit gouache highlight dab on each stone!
            hi = tuple(min(250, c + 24) for c in col) + (115,)
            draw.rounded_rectangle((box[0] + 6, box[1] + 4, box[2] - 8, box[1] + 14), radius=6, fill=hi)
            # Bottom shadow bevel
            sh = tuple(max(30, c - 26) for c in col) + (100,)
            draw.rounded_rectangle((box[0] + 6, box[3] - 11, box[2] - 6, box[3] - 3), radius=5, fill=sh)
            x += w

    pil = pil.filter(ImageFilter.GaussianBlur(radius=0.5))
    pil.save(os.path.join(OUT_DIR, "ladakhi_stone_masonry.png"))
    print(f"[TEX] Saved ladakhi_stone_masonry.png")


def paint_carved_timber():
    """Warm hand-painted Himalayan cedar planks with wood grain & iron nail heads."""
    n = fbm_tile(SIZE, 411)
    pil = Image.new("RGB", (SIZE, SIZE), (104, 68, 42))
    draw = ImageDraw.Draw(pil, "RGBA")
    rng = random.Random(419)
    n_planks = 8
    ph = SIZE // n_planks
    for p in range(n_planks):
        y0 = p * ph
        y1 = (p + 1) * ph
        tone = rng.randint(-14, 14)
        base = (max(40, 106 + tone), max(28, 70 + tone // 2), max(20, 44 + tone // 3))
        draw.rectangle((0, y0, SIZE, y1), fill=base)
        # Painterly wood grain streaks
        for _ in range(18):
            gy = rng.randint(y0 + 3, y1 - 3)
            gcol = (base[0] + 18, base[1] + 12, base[2] + 8, 55) if rng.random() > 0.45 else (base[0] - 20, base[1] - 14, base[2] - 10, 75)
            draw.line((0, gy, SIZE, gy + rng.randint(-4, 4)), fill=gcol, width=rng.randint(2, 4))
        # Dark plank seam & edge highlight
        draw.line((0, y0, SIZE, y0), fill=(46, 30, 18, 220), width=3)
        draw.line((0, y0 + 3, SIZE, y0 + 3), fill=(154, 108, 70, 95), width=2)
        # Occasional hand-forged nail heads
        for nx in [64 + (p % 2) * 120, 320 + (p % 3) * 45]:
            draw.ellipse((nx - 4, y0 + ph // 2 - 4, nx + 4, y0 + ph // 2 + 4), fill=(52, 44, 38, 190))

    arr = np.asarray(pil, dtype=np.float32) / 255.0
    arr *= (0.92 + n[:, :, None] * 0.16)
    save_rgb(arr, "carved_timber.png")


def paint_tibetan_frieze():
    """Deep crimson Himalayan shing-tsag frieze with woven twig texture & painted gold border motifs."""
    n = fbm_tile(SIZE, 521)
    pil = Image.new("RGB", (SIZE, SIZE), (132, 34, 32))
    draw = ImageDraw.Draw(pil, "RGBA")
    rng = random.Random(523)
    # Bundled dark crimson-mahogany twig horizontals (traditional Ladakhi shing-tsag)
    for y in range(0, SIZE, 8):
        shade = rng.choice([(104, 24, 22, 160), (156, 44, 38, 120), (84, 20, 18, 140)])
        draw.line((0, y, SIZE, y), fill=shade, width=rng.randint(2, 5))
    # Painted ochre-gold diamond frieze band along bottom & top trims
    draw.rectangle((0, SIZE - 92, SIZE, SIZE), fill=(92, 22, 20, 230))
    draw.rectangle((0, SIZE - 96, SIZE, SIZE - 84), fill=(232, 182, 56, 240))
    draw.rectangle((0, SIZE - 20, SIZE, SIZE - 10), fill=(232, 182, 56, 240))
    for x in range(16, SIZE, 48):
        poly = [(x + 20, SIZE - 76), (x + 36, SIZE - 52), (x + 20, SIZE - 28), (x + 4, SIZE - 52)]
        draw.polygon(poly, fill=(242, 196, 68, 235), outline=(64, 18, 16, 220))
        draw.ellipse((x + 14, SIZE - 58, x + 26, SIZE - 46), fill=(48, 118, 172, 230))

    arr = np.asarray(pil, dtype=np.float32) / 255.0
    arr *= (0.93 + n[:, :, None] * 0.14)
    save_rgb(arr, "tibetan_frieze.png")


def paint_corrugated_metal(filename: str, base_rgb, hi_rgb, sh_rgb, seed: int):
    """Hand-painted Himalayan corrugated tin roof (emerald-teal or BRO highway yellow)."""
    n = fbm_tile(SIZE, seed)
    x = np.linspace(0, 18 * math.tau, SIZE, dtype=np.float32)
    wave = (np.sin(x) * 0.5 + 0.5)[None, :, None]
    # Soft gouache rib contrast
    rib = np.clip((wave - 0.25) / 0.50, 0.0, 1.0)
    img = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    for c in range(3):
        col = sh_rgb[c] * (1.0 - rib[:, :, 0]) + hi_rgb[c] * rib[:, :, 0]
        col = col * 0.65 + base_rgb[c] * 0.35
        col = col * (0.92 + n * 0.16)
        img[:, :, c] = col
    # Horizontal roof sheet lap seam + bolt dots
    pil = Image.fromarray(np.clip(img * 255, 0, 255).astype(np.uint8))
    draw = ImageDraw.Draw(pil, "RGBA")
    for sy in [170, 340]:
        draw.line((0, sy, SIZE, sy), fill=(35, 38, 42, 120), width=3)
    pil.save(os.path.join(OUT_DIR, filename))
    print(f"[TEX] Saved {filename}")


def paint_observatory_panels():
    """Crisp paneled aerospace white observatory dome texture with seams, rivets & subtle panel tint."""
    n = fbm_tile(SIZE, 701)
    pil = Image.new("RGB", (SIZE, SIZE), (240, 243, 247))
    draw = ImageDraw.Draw(pil, "RGBA")
    rng = random.Random(709)
    # Subtle rectangular/trapezoidal metal panel grid
    cols, rows = 8, 6
    cw, rh = SIZE // cols, SIZE // rows
    for r in range(rows):
        for c in range(cols):
            tint = rng.randint(-9, 7)
            col = (238 + tint, 242 + tint, 247 + tint)
            draw.rectangle((c * cw, r * rh, (c + 1) * cw, (r + 1) * rh), fill=col, outline=(156, 168, 184, 190), width=2)
            # Corner rivets
            for rx in [c * cw + 6, (c + 1) * cw - 6]:
                for ry in [r * rh + 6, (r + 1) * rh - 6]:
                    draw.ellipse((rx - 2, ry - 2, rx + 2, ry + 2), fill=(138, 150, 166, 170))
    arr = np.asarray(pil, dtype=np.float32) / 255.0
    arr *= (0.96 + n[:, :, None] * 0.08)
    save_rgb(arr, "observatory_panels.png")


if __name__ == "__main__":
    paint_ladakhi_plaster("ladakhi_plaster.png", (0.93, 0.89, 0.81), (0.97, 0.93, 0.85), (0.84, 0.79, 0.72), 101)
    paint_ladakhi_plaster("saffron_plaster.png", (0.86, 0.52, 0.20), (0.93, 0.62, 0.26), (0.74, 0.40, 0.16), 202)
    paint_stone_masonry()
    paint_carved_timber()
    paint_tibetan_frieze()
    paint_corrugated_metal("corrugated_teal.png", (0.14, 0.46, 0.40), (0.24, 0.60, 0.52), (0.09, 0.30, 0.28), 601)
    paint_corrugated_metal("corrugated_yellow.png", (0.95, 0.76, 0.16), (0.99, 0.86, 0.30), (0.76, 0.56, 0.10), 607)
    paint_observatory_panels()
    print("[TEX] All 8 hand-painted Ghibli architectural textures generated!")
