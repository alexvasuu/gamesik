#!/usr/bin/env python3
"""Build hair-only recolor texture atlases from the original rigged GLBs."""
from pathlib import Path
import io
import json
import struct
import numpy as np
from PIL import Image, ImageFilter

HAIR_COLORS = {
    "espresso": (43, 27, 22),
    "chestnut": (104, 59, 35),
    "black": (25, 23, 24),
    "blonde": (196, 151, 77),
    "platinum": (195, 188, 171),
    "auburn": (145, 55, 33),
    "copper": (176, 88, 47),
    "ash": (111, 111, 111),
    "blueblack": (40, 54, 77),
    "rose": (155, 112, 91),
}

def read_glb(path: Path):
    data = path.read_bytes()
    if data[:4] != b"glTF":
        raise RuntimeError(f"Not a GLB file: {path}")
    json_len = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + json_len].decode("utf-8").rstrip("\0"))
    bin_start = 20 + json_len + 8
    return data, gltf, bin_start

def base_color_image(data, gltf, bin_start):
    tex_index = gltf["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    image_index = gltf["textures"][tex_index]["source"]
    image_info = gltf["images"][image_index]
    view = gltf["bufferViews"][image_info["bufferView"]]
    start = bin_start + view.get("byteOffset", 0)
    payload = data[start:start + view["byteLength"]]
    return Image.open(io.BytesIO(payload)).convert("RGB")

def make_hair_mask(image: Image.Image) -> Image.Image:
    rgb = np.asarray(image, dtype=np.uint8)
    hsv = np.asarray(image.convert("HSV"), dtype=np.uint8)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    r = rgb[..., 0].astype(np.float32)
    g = rgb[..., 1].astype(np.float32)
    b = rgb[..., 2].astype(np.float32)

    # The source atlases paint hair islands in deep, warm brown.
    # This deliberately excludes skin (lighter), cloth (neutral), and dark grey clothing.
    mask = (
        (h >= 4) & (h <= 32) & (s >= 55) & (v <= 100) &
        (r > g * 1.14) & (g > b * 1.05)
    ).astype(np.uint8) * 255

    mask_image = Image.fromarray(mask, mode="L")
    mask_image = mask_image.filter(ImageFilter.MinFilter(3))
    mask_image = mask_image.filter(ImageFilter.GaussianBlur(0.55))
    return mask_image

def recolor_texture(base: Image.Image, mask_image: Image.Image, target_rgb):
    source = np.asarray(base, dtype=np.float32) / 255.0
    mask = np.asarray(mask_image, dtype=np.float32)[..., None] / 255.0
    luminance = (
        source[..., 0:1] * 0.2126 +
        source[..., 1:2] * 0.7152 +
        source[..., 2:3] * 0.0722
    )
    target = np.asarray(target_rgb, dtype=np.float32).reshape(1, 1, 3) / 255.0
    # Retain the original strand highlights and dark grooves in the hair atlas.
    shading = np.clip(0.52 + luminance * 1.75, 0.52, 1.0)
    dyed = np.clip(target * shading, 0.0, 1.0)
    result = source * (1.0 - mask) + dyed * mask
    return Image.fromarray(np.uint8(np.clip(result * 255.0, 0, 255)), mode="RGB")

def main():
    root = Path(__file__).resolve().parents[1]
    assets = root / "assets"
    output = assets / "hair_colours"
    output.mkdir(parents=True, exist_ok=True)

    for gender in ("man", "woman"):
        glb = assets / f"{gender}_base_rigged.glb"
        data, gltf, bin_start = read_glb(glb)
        base = base_color_image(data, gltf, bin_start)
        mask = make_hair_mask(base)
        mask.save(assets / f"{gender}_hair_tint.png", optimize=True)
        for key, rgb in HAIR_COLORS.items():
            dyed = recolor_texture(base, mask, rgb)
            out_path = output / f"{gender}_{key}.jpg"
            dyed.save(out_path, "JPEG", quality=94, subsampling=0, optimize=True)
            print(f"{out_path}: {base.width}x{base.height}, bytes={out_path.stat().st_size}")
        print(f"{gender}: hair mask coverage={np.asarray(mask).mean() / 255.0:.2%}")

if __name__ == "__main__":
    main()
