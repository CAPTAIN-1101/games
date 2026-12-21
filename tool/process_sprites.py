#!/usr/bin/env python3
"""Slice 2x2 magenta sprite sheets into transparent character PNGs.

Usage: python3 tool/process_sprites.py
Reads the 4 generated sheets in assets/characters_raw/ (idle + action for
two groups of four), chroma-keys the magenta background, trims, normalises
height to 512px and writes assets/characters/<id>.png / <id>_action.png.
Also writes /tmp/neta_contact_sheet.png for visual checking.
"""
import os
from PIL import Image, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RAW = os.path.join(ROOT, "assets", "characters_raw")
OUT = os.path.join(ROOT, "assets", "characters")

SHEETS = [
    # (filename fragment, [ids TL, TR, BL, BR], suffix)
    ("dbcf226f", ["jogi", "harul", "mota", "didi"], ""),
    ("9d7fa3de", ["cyclewala", "jhaadu", "anna", "thalaiva"], ""),
    ("b4b33b99", ["jogi", "harul", "mota", "didi"], "_action"),
    ("c412498b", ["cyclewala", "jhaadu", "anna", "thalaiva"], "_action"),
]
# 1x2 sheet: Pradhan Ji idle (left) + action (right)
WIDE_SHEETS = [
    ("acebf053", [("pradhan", ""), ("pradhan", "_action")]),
]


def key_magenta(img: Image.Image) -> Image.Image:
    """Remove only edge-connected magenta background (flood fill), so
    magenta-ish clothing (purple kurta) inside the silhouette survives."""
    import numpy as np
    from scipy import ndimage

    arr = np.asarray(img.convert("RGB")).astype(np.int16)
    r, g, b = arr[..., 0], arr[..., 1], arr[..., 2]
    magenta = (np.minimum(r, b) - g > 38) & (r > 125) & (b > 95)
    labels, _ = ndimage.label(magenta)
    border = set(np.unique(np.concatenate(
        [labels[0, :], labels[-1, :], labels[:, 0], labels[:, -1]]))) - {0}
    bg = np.isin(labels, list(border))
    # Enclosed background pockets (between arm and body) are pure magenta;
    # remove those too, but keep softer magenta-ish clothing highlights.
    pure = (np.minimum(r, b) - g > 115) & (r > 185) & (b > 155)
    bg = bg | pure
    # Fringe: non-bg pixels adjacent to bg with magenta tint get partial
    # alpha + despill.
    near_bg = ndimage.binary_dilation(bg, iterations=2) & ~bg
    tint = (np.minimum(r, b) - g > 28) & (r > 105) & (b > 85)
    fringe = near_bg & tint
    alpha = np.full(r.shape, 255, dtype=np.uint8)
    alpha[bg] = 0
    m = (np.minimum(r, b) - g).astype(np.float32)
    alpha[fringe] = np.clip(255 - (m[fringe] - 28) * 3.4, 40, 255).astype(np.uint8)
    out = np.dstack([arr.astype(np.uint8), alpha])
    # Despill fringe pixels toward neutral grey.
    avg = arr.mean(axis=2, keepdims=True)
    despilled = (arr * 0.5 + avg * 0.5).astype(np.uint8)
    out[..., 0] = np.where(fringe, despilled[..., 0], out[..., 0])
    out[..., 2] = np.where(fringe, despilled[..., 2], out[..., 2])
    img = Image.fromarray(out, "RGBA")
    soft = img.split()[3].filter(ImageFilter.GaussianBlur(0.6))
    img.putalpha(soft)
    return img


def save_sprite(cell, cid, suffix, results):
    keyed = key_magenta(cell)
    bbox = keyed.split()[3].point(lambda v: 255 if v > 24 else 0).getbbox()
    if not bbox:
        raise SystemExit(f"empty sprite {cid}{suffix}")
    pad = 12
    bbox = (max(0, bbox[0] - pad), max(0, bbox[1] - pad),
            min(keyed.width, bbox[2] + pad), min(keyed.height, bbox[3] + pad))
    sprite = keyed.crop(bbox)
    scale = 512 / sprite.height
    sprite = sprite.resize(
        (max(1, round(sprite.width * scale)), 512), Image.LANCZOS)
    path = os.path.join(OUT, f"{cid}{suffix}.png")
    sprite.save(path, optimize=True)
    results.append((path, sprite))
    print(f"{cid}{suffix}: {sprite.width}x{sprite.height} "
          f"{os.path.getsize(path)//1024} KB corner_alpha={sprite.getpixel((2,2))[3]}")


def process() -> None:
    os.makedirs(OUT, exist_ok=True)
    files = os.listdir(RAW)
    results = []
    for fragment, ids, suffix in SHEETS:
        name = next((f for f in files if fragment in f), None)
        if not name:
            raise SystemExit(f"sheet not found: {fragment}")
        sheet = Image.open(os.path.join(RAW, name)).convert("RGB")
        w, h = sheet.size
        quads = [(0, 0), (w // 2, 0), (0, h // 2), (w // 2, h // 2)]
        for cid, (qx, qy) in zip(ids, quads):
            cell = sheet.crop((qx, qy, qx + w // 2, qy + h // 2))
            save_sprite(cell, cid, suffix, results)
    for fragment, pairs in WIDE_SHEETS:
        name = next((f for f in files if fragment in f), None)
        if not name:
            raise SystemExit(f"sheet not found: {fragment}")
        sheet = Image.open(os.path.join(RAW, name)).convert("RGB")
        w, h = sheet.size
        for i, (cid, suffix) in enumerate(pairs):
            cell = sheet.crop((i * w // 2, 0, (i + 1) * w // 2, h))
            save_sprite(cell, cid, suffix, results)
    # Contact sheet on dark + light.
    cols, cw, ch = 4, 260, 300
    rows = (len(results) + cols - 1) // cols
    sheet_img = Image.new("RGB", (cols * cw, rows * ch), (24, 24, 40))
    for i, (_, sprite) in enumerate(results):
        thumb = sprite.copy()
        thumb.thumbnail((cw - 20, ch - 20), Image.LANCZOS)
        x = (i % cols) * cw + (cw - thumb.width) // 2
        y = (i // cols) * ch + (ch - thumb.height) // 2
        if i >= 8:
            from PIL import ImageDraw
            ImageDraw.Draw(sheet_img).rectangle(
                [(i % cols) * cw, (i // cols) * ch,
                 (i % cols + 1) * cw, (i // cols + 1) * ch],
                fill=(240, 238, 230))
        sheet_img.paste(thumb, (x, y), thumb)
    sheet_img.save("/tmp/neta_contact_sheet.png")
    print("contact sheet: /tmp/neta_contact_sheet.png")


if __name__ == "__main__":
    process()
