#!/usr/bin/env python3
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT_DIR = "/workspace/blackswan-racing-game/godot/assets/ui"
os.makedirs(OUT_DIR, exist_ok=True)
OUT_PATH = f"{OUT_DIR}/suhaila_title_aaa.png"

candidates = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-BoldOblique.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-BoldItalic.ttf",
    "/usr/share/fonts/truetype/freefont/FreeSansBoldOblique.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
]
font_path = next((p for p in candidates if os.path.exists(p)), None)
bold_path = next((p for p in [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
] if os.path.exists(p)), font_path)

W, H = 1600, 420
title_font = ImageFont.truetype(font_path, 215)
sub_font = ImageFont.truetype(bold_path, 34)

text = "SUHAILA"
mask = Image.new("L", (W, H), 0)
md = ImageDraw.Draw(mask)
bbox = md.textbbox((0, 0), text, font=title_font)
tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
tx = (W - tw) // 2 - bbox[0]
ty = 48 - bbox[1]
md.text((tx, ty), text, fill=255, font=title_font)
mask = mask.transform((W, H), Image.Transform.AFFINE, (1.0, 0.14, -36, 0.0, 1.0, 0), resample=Image.Resampling.BICUBIC)

arr_m = np.array(mask, dtype=np.float32) / 255.0
yy = np.linspace(0, 1, H)[:, None]
xx = np.linspace(0, 1, W)[None, :]
ly = np.clip((yy * H - 48.0) / 205.0, 0.0, 1.0)

chrome = np.zeros((H, W, 3), dtype=np.float32)
c_r = np.where(ly < 0.46, 0.96 - ly * 0.25, np.where(ly < 0.56, 0.36 + (ly - 0.46) * 4.8, 0.98 - (ly - 0.56) * 0.85))
c_g = np.where(ly < 0.46, 0.98 - ly * 0.22, np.where(ly < 0.56, 0.40 + (ly - 0.46) * 4.2, 0.82 - (ly - 0.56) * 0.95))
c_b = np.where(ly < 0.46, 1.00 - ly * 0.14, np.where(ly < 0.56, 0.50 + (ly - 0.46) * 2.2, 0.52 - (ly - 0.56) * 0.72))

rng = np.random.default_rng(777)
brush = rng.normal(0.0, 0.025, (H, 1)).astype(np.float32)
sheen = np.exp(-(((xx - 0.38) - (ly - 0.5) * 0.35) / 0.085) ** 2) * 0.28 + np.exp(-(((xx - 0.72) - (ly - 0.5) * 0.35) / 0.055) ** 2) * 0.22
chrome[..., 0] = np.clip(c_r + brush + sheen, 0, 1)
chrome[..., 1] = np.clip(c_g + brush + sheen * 0.95, 0, 1)
chrome[..., 2] = np.clip(c_b + brush + sheen * 0.85, 0, 1)

m_blur = np.array(mask.filter(ImageFilter.GaussianBlur(radius=3)), dtype=np.float32) / 255.0
gx = np.roll(m_blur, -2, axis=1) - np.roll(m_blur, 2, axis=1)
gy = np.roll(m_blur, -2, axis=0) - np.roll(m_blur, 2, axis=0)
bevel_hi = np.clip(-gy * 1.4 - gx * 0.8, 0, 1) * 0.45
bevel_lo = np.clip(gy * 1.4 + gx * 0.8, 0, 1) * 0.40
chrome = np.clip(chrome + bevel_hi[..., None] - bevel_lo[..., None], 0, 1)

canvas = Image.new("RGBA", (W, H), (0, 0, 0, 0))
glow_mask = mask.filter(ImageFilter.GaussianBlur(radius=22))
glow_arr = np.zeros((H, W, 4), dtype=np.uint8)
glow_arr[..., 0] = 255; glow_arr[..., 1] = 148; glow_arr[..., 2] = 24
glow_arr[..., 3] = np.clip(np.array(glow_mask, dtype=np.float32) * 0.95, 0, 220).astype(np.uint8)
canvas = Image.alpha_composite(canvas, Image.fromarray(glow_arr, "RGBA"))

sh_mask = mask.filter(ImageFilter.GaussianBlur(radius=8))
sh_arr = np.zeros((H, W, 4), dtype=np.uint8)
sh_arr[..., 0] = 6; sh_arr[..., 1] = 9; sh_arr[..., 2] = 16
sh_arr[..., 3] = np.clip(np.array(sh_mask, dtype=np.float32) * 0.92, 0, 240).astype(np.uint8)
canvas.alpha_composite(Image.fromarray(sh_arr, "RGBA"), (10, 14))

ext_mask = mask.filter(ImageFilter.MaxFilter(9))
ext_arr = np.zeros((H, W, 4), dtype=np.uint8)
ext_arr[..., 0] = 28; ext_arr[..., 1] = 32; ext_arr[..., 2] = 44
ext_arr[..., 3] = np.array(ext_mask, dtype=np.uint8)
canvas.alpha_composite(Image.fromarray(ext_arr, "RGBA"), (3, 5))

fill_arr = np.zeros((H, W, 4), dtype=np.uint8)
fill_arr[..., :3] = (chrome * 255.0).astype(np.uint8)
fill_arr[..., 3] = (arr_m * 255.0).astype(np.uint8)
canvas = Image.alpha_composite(canvas, Image.fromarray(fill_arr, "RGBA"))

d = ImageDraw.Draw(canvas)
d.polygon([(220, 286), (1380, 286), (1362, 296), (202, 296)], fill=(255, 165, 36, 245))
d.polygon([(380, 304), (1220, 304), (1210, 310), (370, 310)], fill=(45, 215, 255, 215))

d.rounded_rectangle([170, 324, 1430, 388], radius=18, fill=(8, 13, 24, 215), outline=(255, 175, 48, 225), width=2)
sub = "BLACKSWAN MOTORSPORT  •  www.blackswanofficial.xyz"
sb = d.textbbox((0, 0), sub, font=sub_font)
sw, sh = sb[2] - sb[0], sb[3] - sb[1]
d.text(((W - sw) // 2 - sb[0], 356 - sh // 2 - sb[1]), sub, fill=(255, 236, 185, 255), font=sub_font)

canvas.save(OUT_PATH, "PNG", optimize=True)
print("Saved AAA SUHAILA Emblem:", OUT_PATH, canvas.size)
