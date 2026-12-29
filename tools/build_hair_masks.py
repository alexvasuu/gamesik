#!/usr/bin/env python3
"""Build hair tint and secondary-motion UV masks from the original rigged GLBs."""
from pathlib import Path
import json
import struct
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

def read_glb(path: Path):
    data = path.read_bytes()
    if data[:4] != b"glTF":
        raise RuntimeError(f"Not a GLB file: {path}")
    json_len = struct.unpack_from("<I", data, 12)[0]
    gltf = json.loads(data[20:20 + json_len].decode("utf-8").rstrip("\0"))
    bin_start = 20 + json_len + 8
    return data, gltf, bin_start

def accessor_array(data, gltf, bin_start, accessor_index):
    acc = gltf["accessors"][accessor_index]
    view = gltf["bufferViews"][acc["bufferView"]]
    dtype = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[acc["componentType"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[acc["type"]]
    item_size = np.dtype(dtype).itemsize
    offset = bin_start + view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride", n * item_size)
    if stride == n * item_size:
        return np.frombuffer(data, dtype=dtype, count=acc["count"] * n, offset=offset).reshape(-1, n).copy()
    return np.ndarray((acc["count"], n), dtype=dtype, buffer=data, offset=offset,
                      strides=(stride, item_size)).copy()

def build_masks(glb_path: Path, prefix: str, output_dir: Path, head_threshold: float):
    data, gltf, bin_start = read_glb(glb_path)
    primitive = gltf["meshes"][0]["primitives"][0]
    position = accessor_array(data, gltf, bin_start, primitive["attributes"]["POSITION"])
    uv = accessor_array(data, gltf, bin_start, primitive["attributes"]["TEXCOORD_0"])
    indices = accessor_array(data, gltf, bin_start, primitive["indices"]).reshape(-1).astype(np.int64)
    texture_index = gltf["textures"][gltf["materials"][0]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]
    image_info = gltf["images"][texture_index]
    view = gltf["bufferViews"][image_info["bufferView"]]
    start = bin_start + view.get("byteOffset", 0)
    base_image = Image.open(__import__("io").BytesIO(data[start:start + view["byteLength"]])).convert("RGB")
    rgb = np.asarray(base_image, dtype=np.uint8)
    hsv = np.asarray(base_image.convert("HSV"), dtype=np.uint8)
    h, s, v = hsv[..., 0], hsv[..., 1], hsv[..., 2]
    r, g, b = rgb[..., 0].astype(np.float32), rgb[..., 1].astype(np.float32), rgb[..., 2].astype(np.float32)
    # Dark, saturated brown atlas islands. Neutral cloth and skin are excluded.
    tint = ((h >= 5) & (h <= 34) & (s >= 66) & (v <= 148) &
            (r > g * 1.17) & (g > b * 1.06)).astype(np.uint8) * 255
    tint_image = Image.fromarray(tint, mode="L")
    tint_image = tint_image.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.75))
    tint_image.save(output_dir / f"{prefix}_hair_tint.png", optimize=True)

    # Build a stricter head-only motion map from textured triangles above the shoulder line.
    height, width = tint.shape
    mask = Image.new("L", (width, height), 0)
    draw = ImageDraw.Draw(mask)
    tri_indices = indices.reshape(-1, 3)
    tri_positions = position[tri_indices]
    tri_uv = uv[tri_indices]
    valid = tri_positions[:, :, 1].mean(axis=1) >= head_threshold
    candidates = np.flatnonzero(valid)
    for tri_id in candidates:
        uv_tri = tri_uv[tri_id]
        sample_uv = np.vstack((uv_tri, uv_tri.mean(axis=0)))
        xs = np.clip((sample_uv[:, 0] * width).astype(np.int64), 0, width - 1)
        ys = np.clip(((1.0 - sample_uv[:, 1]) * height).astype(np.int64), 0, height - 1)
        votes = int((tint[ys, xs] > 128).sum())
        if votes >= 2:
            polygon = [(int(u * width), int((1.0 - vv) * height)) for u, vv in uv_tri]
            draw.polygon(polygon, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(0.9))
    mask.save(output_dir / f"{prefix}_hair_motion.png", optimize=True)
    print(f"{prefix}: texture={base_image.width}x{base_image.height}, tint={tint_image.getbbox()}, motion={mask.getbbox()}")

def main():
    root = Path(__file__).resolve().parents[1]
    assets = root / "assets"
    build_masks(assets / "man_base_rigged.glb", "man", assets, 1.18)
    build_masks(assets / "woman_base_rigged.glb", "woman", assets, 1.08)

if __name__ == "__main__":
    main()
