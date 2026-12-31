#!/usr/bin/env python3
import json, os, sys
import numpy as np
from PIL import Image

OUT_DIR = "/workspace/blackswan-racing-game/godot/assets/cars_showcase"
os.makedirs(OUT_DIR, exist_ok=True)

with open("/workspace/blackswan-racing-game/tools/v103_car_map.json", "r") as f:
    car_map = json.load(f)

W, H = 1024, 576

# Precompute smooth elliptical radial feather mask so the entire car + its glossy floor
# reflection stay 100% crisp and opaque while outer corners & edges melt seamlessly
# into the dark-graphite 3D luxury showroom with ZERO rectangular seams or chewed tires!
yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
nx = (xx - W * 0.50) / (W * 0.49)
ny = (yy - H * 0.53) / (H * 0.46)

# Superellipse (p=3.2) matches wide horizontal supercar + floor silhouette nicely
r = (np.abs(nx) ** 3.2 + np.abs(ny) ** 3.2) ** (1.0 / 3.2)

# Smoothstep fade from r=0.76 (opaque) to r=1.00 (transparent)
t = np.clip((r - 0.74) / (1.00 - 0.74), 0.0, 1.0)
alpha = 1.0 - (t * t * (3.0 - 2.0 * t))

# Extra soft fade along very top/bottom/sides to guarantee 0 alpha at border
border_x = np.minimum(xx / 48.0, (W - 1 - xx) / 48.0)
border_y = np.minimum(yy / 42.0, (H - 1 - yy) / 36.0)
border = np.clip(np.minimum(border_x, border_y), 0.0, 1.0)
border = border * border * (3.0 - 2.0 * border)
alpha_u8 = np.clip(np.round(alpha * border * 255.0), 0, 255).astype(np.uint8)

total_bytes = 0
for car_id, src_path in car_map.items():
    if not os.path.isfile(src_path):
        print(f"MISSING: {car_id} -> {src_path}", file=sys.stderr)
        sys.exit(1)
    im = Image.open(src_path).convert("RGB")
    im = im.resize((W, H), Image.Resampling.LANCZOS)
    arr = np.array(im, dtype=np.uint8)
    rgba = np.dstack([arr, alpha_u8])
    out_path = os.path.join(OUT_DIR, f"{car_id}.png")
    Image.fromarray(rgba, mode="RGBA").save(out_path, optimize=True)
    total_bytes += os.path.getsize(out_path)
    print(f"OK {car_id}.png ({os.path.getsize(out_path)//1024} KB)")

print(f"ALL {len(car_map)} CAR SHOWCASES PROCESSED — total {total_bytes/1024/1024:.2f} MB on disk")
