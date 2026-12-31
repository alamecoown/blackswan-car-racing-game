#!/usr/bin/env python3
"""Generate TRUE HD 2026 seamless PBR textures & bright showroom HDRI for SUHAILA v10.1.0."""
import os, math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

TEX_DIR = "/workspace/blackswan-racing-game/godot/assets/textures"
HDRI_DIR = "/workspace/blackswan-racing-game/godot/assets/hdri"
os.makedirs(TEX_DIR, exist_ok=True)
os.makedirs(HDRI_DIR, exist_ok=True)

rng = np.random.default_rng(2026101)

def tileable_noise(size, grid, seed_offset=0):
    r = np.random.default_rng(20260 + seed_offset)
    base = r.random((grid, grid), dtype=np.float32)
    # Bilinear periodic upsampling
    y = np.linspace(0, grid, size, endpoint=False)
    x = np.linspace(0, grid, size, endpoint=False)
    xi = np.floor(x).astype(np.int32) % grid
    yi = np.floor(y).astype(np.int32) % grid
    xf = (x - np.floor(x)).astype(np.float32)
    yf = (y - np.floor(y)).astype(np.float32)
    # Smoothstep
    xf = xf * xf * (3.0 - 2.0 * xf)
    yf = yf * yf * (3.0 - 2.0 * yf)
    x1 = (xi + 1) % grid
    y1 = (yi + 1) % grid
    v00 = base[yi[:, None], xi[None, :]]
    v10 = base[yi[:, None], x1[None, :]]
    v01 = base[y1[:, None], xi[None, :]]
    v11 = base[y1[:, None], x1[None, :]]
    top = v00 * (1.0 - xf[None, :]) + v10 * xf[None, :]
    bot = v01 * (1.0 - xf[None, :]) + v11 * xf[None, :]
    return top * (1.0 - yf[:, None]) + bot * yf[:, None]

def fbm(size, octaves=((8, 0.45), (16, 0.28), (32, 0.16), (64, 0.08), (128, 0.03)), seed=0):
    acc = np.zeros((size, size), dtype=np.float32)
    wsum = 0.0
    for idx, (g, w) in enumerate(octaves):
        acc += tileable_noise(size, g, seed * 31 + idx) * w
        wsum += w
    return acc / max(wsum, 1e-6)

def height_to_normal(h, strength=2.6):
    # Periodic Sobel derivatives
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * strength
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * strength
    dz = np.ones_like(h)
    inv_len = 1.0 / np.sqrt(dx * dx + dy * dy + dz * dz + 1e-8)
    nx = (-dx * inv_len) * 0.5 + 0.5
    ny = (-dy * inv_len) * 0.5 + 0.5
    nz = (dz * inv_len) * 0.5 + 0.5
    rgb = np.stack([nx, ny, nz], axis=-1)
    return Image.fromarray(np.clip(rgb * 255.0, 0, 255).astype(np.uint8), "RGB")

def save_jpg(img, path, quality=92):
    img.convert("RGB").save(path, "JPEG", quality=quality, optimize=True)
    print("Saved:", os.path.basename(path), img.size)

# ==============================================================================
# 1. GRASS 2026 PBR (1024x1024) — Lush natural meadow grass + clover + soil variation
# ==============================================================================
S = 1024
n_macro = fbm(S, ((4, 0.5), (8, 0.3), (16, 0.2)), seed=1)
n_mid = fbm(S, ((16, 0.4), (32, 0.35), (64, 0.25)), seed=2)
# Directional micro-blade noise
n_blade = tileable_noise(S, 128, 3) * 0.55 + tileable_noise(S, 256, 4) * 0.45
n_soil = fbm(S, ((8, 0.5), (24, 0.3), (64, 0.2)), seed=5)

# Rich natural greens: deep emerald, sunlit meadow green, warm olive/clover, subtle earth
r = 0.20 + n_macro * 0.14 + n_blade * 0.10 + np.clip(n_soil - 0.62, 0, 1) * 0.38
g = 0.38 + n_macro * 0.18 + n_mid * 0.12 + n_blade * 0.11 - np.clip(n_soil - 0.68, 0, 1) * 0.18
b = 0.11 + n_macro * 0.06 + n_blade * 0.05 + np.clip(n_soil - 0.66, 0, 1) * 0.14

# Add crisp individual micro-grass strokes for photorealistic close-up detail
grass_rgb = np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8)
grass_im = Image.fromarray(grass_rgb, "RGB")
draw = ImageDraw.Draw(grass_im)
for _ in range(9000):
    x0 = int(rng.integers(0, S))
    y0 = int(rng.integers(0, S))
    dx = int(rng.integers(-5, 6))
    dy = int(rng.integers(-14, -4))
    shade = rng.uniform(0.72, 1.28)
    col = (
        int(np.clip(58 * shade, 18, 165)),
        int(np.clip(118 * shade, 48, 215)),
        int(np.clip(32 * shade, 10, 95)),
    )
    draw.line([(x0, y0), (x0 + dx, y0 + dy)], fill=col, width=1)
save_jpg(grass_im, f"{TEX_DIR}/grass_2026_diff.jpg", 92)

grass_h = n_mid * 0.45 + n_blade * 0.55
save_jpg(height_to_normal(grass_h, strength=3.8), f"{TEX_DIR}/grass_2026_nor.jpg", 90)
grass_rough = np.clip((0.72 + (1.0 - n_blade) * 0.22) * 255.0, 0, 255).astype(np.uint8)
save_jpg(Image.fromarray(grass_rough, "L"), f"{TEX_DIR}/grass_2026_rough.jpg", 88)

# ==============================================================================
# 2. 3D TRACKSIDE GRASS TUFT ALPHA CUTOUT (512x512 RGBA)
# ==============================================================================
TS = 512
tuft = Image.new("RGBA", (TS, TS), (0, 0, 0, 0))
tdraw = ImageDraw.Draw(tuft)
# Draw 36 lush overlapping curved grass blades rooted along the bottom
for i in range(42):
    bx = int(rng.uniform(48, TS - 48))
    by = TS - 2
    h_len = rng.uniform(220, 460)
    lean = rng.uniform(-110, 110)
    base_w = rng.uniform(11, 22)
    # Color from deep rich root green to sunlit tip yellow-green
    tint = rng.uniform(0.82, 1.22)
    segs = 10
    pts_l, pts_r = [], []
    for s in range(segs + 1):
        t = s / segs
        cx = bx + lean * (t ** 1.55)
        cy = by - h_len * t
        w = base_w * (1.0 - t) ** 0.85
        pts_l.append((cx - w * 0.5, cy))
        pts_r.append((cx + w * 0.5, cy))
    for s in range(segs):
        t = s / segs
        cr = int(np.clip((38 + 72 * t) * tint, 15, 195))
        cg = int(np.clip((88 + 98 * t) * tint, 45, 235))
        cb = int(np.clip((20 + 26 * t) * tint, 8, 95))
        poly = [pts_l[s], pts_r[s], pts_r[s + 1], pts_l[s + 1]]
        tdraw.polygon(poly, fill=(cr, cg, cb, 255))
tuft.save(f"{TEX_DIR}/grass_tuft_2026.png", "PNG", optimize=True)
print("Saved: grass_tuft_2026.png", tuft.size)

# ==============================================================================
# 3. WEATHERED PBR CONCRETE (1024x1024) — FIA barriers & stadium tiers
# ==============================================================================
c_macro = fbm(S, ((4, 0.45), (12, 0.35), (32, 0.2)), seed=11)
c_fine = tileable_noise(S, 128, 12) * 0.6 + tileable_noise(S, 256, 13) * 0.4
c_base = 0.56 + (c_macro - 0.5) * 0.22 + (c_fine - 0.5) * 0.12
# Subtle panel seam lines & bottom tire scuffs
yy = np.linspace(0, 1, S)[:, None]
xx = np.linspace(0, 1, S)[None, :]
seam_v = ((np.abs((xx * 4.0) % 1.0 - 0.5) > 0.494)).astype(np.float32) * 0.16
seam_h = ((np.abs((yy * 2.0) % 1.0 - 0.5) > 0.494)).astype(np.float32) * 0.12
scuff = np.clip((yy - 0.72) / 0.28, 0, 1) * (0.14 + 0.12 * c_macro)
c_val = np.clip(c_base - seam_v - seam_h - scuff, 0.18, 0.88)
conc_rgb = np.stack([c_val * 0.99, c_val * 0.98, c_val * 0.95], axis=-1)
save_jpg(Image.fromarray((conc_rgb * 255).astype(np.uint8), "RGB"), f"{TEX_DIR}/concrete_2026_diff.jpg", 90)
save_jpg(height_to_normal(c_val, strength=3.0), f"{TEX_DIR}/concrete_2026_nor.jpg", 88)

# ==============================================================================
# 4. WEATHERED PBR FIA RED-WHITE CURBS (512x512)
# ==============================================================================
CS = 512
cu_n = fbm(CS, ((8, 0.5), (32, 0.3), (96, 0.2)), seed=15)
cu_y = np.linspace(0, 1, CS)[:, None]
cu_x = np.linspace(0, 1, CS)[None, :]
# Alternating bold FIA red & crisp white stripes along V (y)
is_red = ((cu_y * 4.0).astype(np.int32) % 2) == 0
# Subtle beveled edge darkening + rubber tire streaks
bevel = 1.0 - 0.18 * (np.abs(cu_x - 0.5) * 2.0) ** 3
tire = np.clip(cu_n - 0.58, 0, 1) * 0.45
cr = np.where(is_red, 0.86, 0.94) * bevel - tire * 0.55 + (cu_n - 0.5) * 0.08
cg = np.where(is_red, 0.13, 0.95) * bevel - tire * 0.55 + (cu_n - 0.5) * 0.08
cb = np.where(is_red, 0.10, 0.97) * bevel - tire * 0.55 + (cu_n - 0.5) * 0.08
curb_rgb = np.clip(np.stack([cr, cg, cb], axis=-1) * 255.0, 0, 255).astype(np.uint8)
save_jpg(Image.fromarray(curb_rgb, "RGB"), f"{TEX_DIR}/curb_2026_diff.jpg", 92)
curb_h = cu_n * 0.5 + bevel * 0.5
save_jpg(height_to_normal(curb_h, strength=2.8), f"{TEX_DIR}/curb_2026_nor.jpg", 88)

# ==============================================================================
# 5. ULTRA-CRISP PBR HIGHWAY ASPHALT (1024x1024) — Aggregate + Tire Grooves
# ==============================================================================
a_macro = fbm(S, ((4, 0.45), (12, 0.35), (32, 0.2)), seed=21)
a_agg = tileable_noise(S, 128, 22) * 0.5 + tileable_noise(S, 256, 23) * 0.5
# Subtle darker wheel-track tire grooves across 4 lanes
lane_u = np.linspace(0, 1, S)[None, :]
grooves = (
    np.exp(-((lane_u - 0.15) / 0.055) ** 2) +
    np.exp(-((lane_u - 0.38) / 0.055) ** 2) +
    np.exp(-((lane_u - 0.62) / 0.055) ** 2) +
    np.exp(-((lane_u - 0.85) / 0.055) ** 2)
)
a_val = 0.25 + (a_macro - 0.5) * 0.08 + (a_agg - 0.5) * 0.11 - grooves * 0.045
a_val = np.clip(a_val, 0.11, 0.42)
asph_rgb = np.stack([a_val * 0.96, a_val * 0.98, a_val * 1.03], axis=-1)
save_jpg(Image.fromarray((asph_rgb * 255).astype(np.uint8), "RGB"), f"{TEX_DIR}/asphalt_2026_diff.jpg", 92)
save_jpg(height_to_normal(a_agg * 0.75 + a_macro * 0.25, strength=3.4), f"{TEX_DIR}/asphalt_2026_nor.jpg", 90)
# Tire grooves are smoother (lower roughness -> realistic wet/sun sheen!)
a_rough = np.clip(0.76 - grooves * 0.28 + (a_agg - 0.5) * 0.16, 0.24, 0.94)
save_jpg(Image.fromarray((a_rough * 255).astype(np.uint8), "L"), f"{TEX_DIR}/asphalt_2026_rough.jpg", 88)

# ==============================================================================
# 6. GLASS-CURTAIN SKYSCRAPERS (1024x1024 Day + Night)
# ==============================================================================
def make_skyline(night=False):
    im = Image.new("RGB", (S, S), (12, 18, 30) if night else (112, 148, 182))
    d = ImageDraw.Draw(im)
    cols, rows = 16, 32
    cw, rh = S // cols, S // rows
    for ry in range(rows):
        floor_lit = rng.random() < (0.62 if night else 1.0)
        for cx in range(cols):
            x0, y0 = cx * cw + 4, ry * rh + 4
            x1, y1 = (cx + 1) * cw - 4, (ry + 1) * rh - 4
            if night:
                if floor_lit and rng.random() < 0.58:
                    palette = [
                        (255, 228, 165), (215, 240, 255), (140, 220, 255),
                        (255, 245, 220), (255, 198, 120)
                    ]
                    col = palette[int(rng.integers(0, len(palette)))]
                    br = rng.uniform(0.55, 1.0)
                    col = tuple(int(c * br) for c in col)
                else:
                    col = (18, 26, 44)
            else:
                # Reflective architectural blue-silver glass with subtle sky gradient
                sky_t = 1.0 - (ry / rows) * 0.32
                v = rng.uniform(0.84, 1.12) * sky_t
                col = (
                    int(np.clip(118 * v, 45, 225)),
                    int(np.clip(162 * v, 70, 240)),
                    int(np.clip(208 * v, 95, 255)),
                )
            d.rectangle([x0, y0, x1, y1], fill=col)
            # Subtle specular highlight stripe on glass
            if not night:
                d.line([(x0 + 2, y0 + 2), (x1 - 2, y0 + 2)], fill=(215, 236, 255), width=2)
        # Architectural floor spandrel mullion
        mcol = (24, 32, 48) if night else (62, 74, 92)
        d.rectangle([0, ry * rh, S, ry * rh + 3], fill=mcol)
    for cx in range(cols):
        mcol = (20, 28, 42) if night else (70, 82, 98)
        d.rectangle([cx * cw, 0, cx * cw + 3, S], fill=mcol)
    return im

save_jpg(make_skyline(False), f"{TEX_DIR}/skyline_2026_day.jpg", 92)
save_jpg(make_skyline(True), f"{TEX_DIR}/skyline_2026_night.jpg", 92)

# ==============================================================================
# 7. SOFT RADIAL CONTACT SHADOW (256x256 RGBA) — ZERO hard edges!
# ==============================================================================
CSH = 256
yy2, xx2 = np.mgrid[0:CSH, 0:CSH]
nx = (xx2 - CSH * 0.5) / (CSH * 0.44)
ny = (yy2 - CSH * 0.5) / (CSH * 0.46)
dist = np.sqrt(nx * nx + ny * ny)
# Smooth Gaussian-like falloff to 0 at edges
alpha = np.clip(1.0 - dist, 0.0, 1.0) ** 2.1 * 0.86
sh_rgba = np.zeros((CSH, CSH, 4), dtype=np.uint8)
sh_rgba[..., 3] = (alpha * 255.0).astype(np.uint8)
Image.fromarray(sh_rgba, "RGBA").save(f"{TEX_DIR}/contact_shadow_2026.png", "PNG", optimize=True)
print("Saved: contact_shadow_2026.png", (CSH, CSH))

# ==============================================================================
# 8. SOFT ADDITIVE HEADLIGHT BEAM CONE (256x256 RGBA)
# ==============================================================================
HB = 256
hy, hx = np.mgrid[0:HB, 0:HB]
u = (hx / float(HB - 1)) * 2.0 - 1.0   # -1..+1 across width
v = hy / float(HB - 1)                 # 0 = far forward tip, 1 = car lamp base
# Cone widens as it goes forward (smaller v)
half_w = 0.14 + (1.0 - v) * 0.78
lateral = np.clip(1.0 - np.abs(u) / np.maximum(half_w, 0.05), 0.0, 1.0) ** 1.8
# Fade smoothly at far end (v->0) and right at bumper (v->1)
fwd_fade = (v ** 1.25) * np.clip((1.0 - v) * 9.0, 0.0, 1.0)
inten = np.clip(lateral * fwd_fade * 0.62, 0.0, 1.0)
hb_rgba = np.zeros((HB, HB, 4), dtype=np.uint8)
hb_rgba[..., 0] = 245
hb_rgba[..., 1] = 250
hb_rgba[..., 2] = 255
hb_rgba[..., 3] = (inten * 255.0).astype(np.uint8)
Image.fromarray(hb_rgba, "RGBA").save(f"{TEX_DIR}/headlight_beam_2026.png", "PNG", optimize=True)
print("Saved: headlight_beam_2026.png", (HB, HB))

# ==============================================================================
# 9. BRIGHT LUXURY DEALERSHIP SHOWROOM FLOOR (1024x1024)
# ==============================================================================
sf_n = fbm(S, ((4, 0.5), (16, 0.35), (64, 0.15)), seed=33)
sf_base = 0.84 + (sf_n - 0.5) * 0.07
# Large sleek porcelain architectural tile grid (4x4)
tile_v = ((np.abs((xx * 4.0) % 1.0 - 0.5) > 0.495)).astype(np.float32) * 0.10
tile_h = ((np.abs((yy * 4.0) % 1.0 - 0.5) > 0.495)).astype(np.float32) * 0.10
sf_val = np.clip(sf_base - tile_v - tile_h, 0.68, 0.96)
sf_rgb = np.stack([sf_val * 0.97, sf_val * 0.98, sf_val * 1.0], axis=-1)
save_jpg(Image.fromarray((sf_rgb * 255).astype(np.uint8), "RGB"), f"{TEX_DIR}/showroom_floor_2026.jpg", 92)

# ==============================================================================
# 10. BRIGHT SUNLIT AUTOMOTIVE DEALERSHIP SHOWROOM HDRI PANORAMA (1024x512)
# ==============================================================================
W, H = 1024, 512
py = np.linspace(0, 1, H)[:, None]
px = np.linspace(0, 1, W)[None, :]
# Bright clean architectural white-silver ceiling -> luminous daylight walls -> light grey reflective floor
hr = np.where(py < 0.48, 0.88 + (0.48 - py) * 0.25, 0.72 + (1.0 - py) * 0.20)
hg = np.where(py < 0.48, 0.91 + (0.48 - py) * 0.20, 0.75 + (1.0 - py) * 0.18)
hb = np.where(py < 0.48, 0.96 + (0.48 - py) * 0.10, 0.80 + (1.0 - py) * 0.16)
hdri = np.clip(np.stack([hr, hg, hb], axis=-1) * 255.0, 0, 255).astype(np.uint8)
him = Image.fromarray(hdri, "RGB")
hd = ImageDraw.Draw(him)
# Crisp overhead studio softbox strips for razor-sharp glossy clearcoat reflections on hypercars!
for sx0 in [80, 320, 560, 800]:
    hd.rectangle([sx0, 36, sx0 + 160, 130], fill=(255, 255, 255))
# Warm daylight showroom windows along the horizon band
for wx0 in [40, 290, 540, 790]:
    hd.rectangle([wx0, 170, wx0 + 190, 245], fill=(255, 252, 244))
him = him.filter(ImageFilter.GaussianBlur(radius=3))
save_jpg(him, f"{HDRI_DIR}/studio_showroom_2026.jpg", 94)

print("ALL_V101_HD_TEXTURES_DONE!")
