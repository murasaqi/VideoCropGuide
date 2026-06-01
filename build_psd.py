"""Builds video_crop_guide_layers.psd — a 1920x1080 PSD where every crop overlay
is a separate, individually toggleable layer.

Layers (bottom to top):
  1. background_16x9_source_placeholder  (solid light gray)
  2. cinemascope_2.39x1   (frame + label only, no mask)
  3. vertical_9x16
  4. ig_square_1x1
  5. ig_portrait_4x5
  6. ig_landscape_1.91x1

Run after installing dependencies:
    python -m pip install --user pytoshop Pillow
    python build_psd.py
"""

from __future__ import annotations

import math
import os
from dataclasses import dataclass
from typing import List

import numpy as np
from PIL import Image, ImageDraw, ImageFont

# pytoshop ships PackBits RLE compression as a Cython extension. On some Python
# 3.13 / Windows installs the .pyx file fails to build into an importable
# module, leaving codecs.compress_rle with a NameError. Install a pure-Python
# PackBits shim before importing the rest of pytoshop so RLE compression works.
def _install_packbits_shim() -> None:
    import sys
    import types
    from pytoshop import codecs as _codecs

    if getattr(_codecs, "packbits", None) is not None:
        return

    def encode(data) -> bytes:
        if hasattr(data, "tobytes"):
            data = data.tobytes()
        elif not isinstance(data, (bytes, bytearray)):
            data = bytes(data)
        out = bytearray()
        n = len(data)
        i = 0
        while i < n:
            run = 1
            while i + run < n and run < 128 and data[i + run] == data[i]:
                run += 1
            if run >= 3:
                out.append(256 - (run - 1))
                out.append(data[i])
                i += run
                continue
            lit_start = i
            while i < n and i - lit_start < 128:
                if i + 2 < n and data[i] == data[i + 1] == data[i + 2]:
                    break
                i += 1
            out.append((i - lit_start) - 1)
            out.extend(data[lit_start:i])
        return bytes(out)

    shim = types.ModuleType("pytoshop.packbits")
    shim.encode = encode  # type: ignore[attr-defined]
    sys.modules["pytoshop.packbits"] = shim
    _codecs.packbits = shim  # type: ignore[attr-defined]


_install_packbits_shim()

from pytoshop import enums
from pytoshop.user import nested_layers


SRC_W, SRC_H = 1920, 1080
BORDER_PX = 4
LABEL_W, LABEL_H = 260, 32
LABEL_PAD = 8


@dataclass(frozen=True)
class Crop:
    name: str
    ratio: float
    colour: str          # "#RRGGBB"
    safe: str            # filesystem-safe slug
    label: str           # human label drawn on the tag

    def rect(self) -> tuple[int, int, int, int]:
        src_ratio = SRC_W / SRC_H
        if self.ratio >= src_ratio:
            w = SRC_W
            h = round(SRC_W / self.ratio)
        else:
            h = SRC_H
            w = round(SRC_H * self.ratio)
        x = round((SRC_W - w) / 2)
        y = round((SRC_H - h) / 2)
        return x, y, w, h


CROPS: List[Crop] = [
    Crop("Cinemascope",       2.39,  "#E8B547", "cinemascope_2.39x1",  "Cinemascope (2.39:1)"),
    Crop("9:16 Vertical",     9 / 16, "#FF3B5C", "vertical_9x16",       "9:16 Vertical (9:16)"),
    Crop("IG Feed Square",    1.0,   "#9B59B6", "ig_square_1x1",       "IG Feed Square (1:1)"),
    Crop("IG Feed Portrait",  4 / 5, "#E91E63", "ig_portrait_4x5",     "IG Feed Portrait (4:5)"),
    Crop("IG Feed Landscape", 1.91,  "#3897F0", "ig_landscape_1.91x1", "IG Feed Landscape (1.91:1)"),
]


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def load_label_font(size: int = 18) -> ImageFont.FreeTypeFont:
    candidates = [
        r"C:\Windows\Fonts\segoeuib.ttf",  # Segoe UI Bold
        r"C:\Windows\Fonts\arialbd.ttf",   # Arial Bold
        r"C:\Windows\Fonts\segoeui.ttf",
        r"C:\Windows\Fonts\arial.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


FONT = load_label_font(18)


def render_crop_layer(crop: Crop) -> Image.Image:
    """Render a 1920x1080 RGBA layer: colored frame + label tag, no mask."""
    img = Image.new("RGBA", (SRC_W, SRC_H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    r, g, b = hex_rgb(crop.colour)
    colour = (r, g, b, 255)
    x, y, w, h = crop.rect()

    # Frame border (outline). Pillow rectangle outline draws inside the bbox.
    draw.rectangle((x, y, x + w - 1, y + h - 1), outline=colour, width=BORDER_PX)

    # Label tag (clamp to canvas if crop touches the edge)
    lx = x + BORDER_PX
    ly = y + BORDER_PX
    if ly + LABEL_H > SRC_H:
        ly = SRC_H - LABEL_H - 4
    draw.rectangle((lx, ly, lx + LABEL_W - 1, ly + LABEL_H - 1), fill=colour)
    draw.text((lx + LABEL_PAD, ly + 6), crop.label, font=FONT, fill=(255, 255, 255, 255))

    return img


def render_background_layer() -> Image.Image:
    """Solid #E5E5E5 background as a visual reference for the 16:9 source frame."""
    return Image.new("RGBA", (SRC_W, SRC_H), (229, 229, 229, 255))


def image_to_layer(name: str, img: Image.Image, visible: bool = True) -> nested_layers.Image:
    """Convert a Pillow RGBA image to a pytoshop nested-layers Image layer."""
    if img.mode != "RGBA":
        img = img.convert("RGBA")
    arr = np.array(img)  # shape (H, W, 4) uint8
    r = arr[:, :, 0]
    g = arr[:, :, 1]
    b = arr[:, :, 2]
    a = arr[:, :, 3]
    return nested_layers.Image(
        name=name,
        top=0,
        left=0,
        bottom=SRC_H,
        right=SRC_W,
        channels={
            0: r,
            1: g,
            2: b,
            -1: a,
        },
        visible=visible,
    )


def main() -> None:
    layers: List[nested_layers.Layer] = []

    # Bottom: gray source placeholder (visible so the layer stack looks meaningful when opened)
    layers.append(image_to_layer("background_16x9_source_placeholder", render_background_layer()))

    # Crop layers stacked above the background.
    for crop in CROPS:
        layers.append(image_to_layer(crop.safe, render_crop_layer(crop)))

    # pytoshop draws layer index 0 as TOP of the stack. Reverse so the background sits below.
    layers.reverse()

    # NOTE: pytoshop's docstring says size=(height, width), but the implementation
    # actually unpacks `width, height = size`. Pass (W, H).
    psd = nested_layers.nested_layers_to_psd(
        layers,
        color_mode=enums.ColorMode.rgb,
        version=enums.Version.psd,
        size=(SRC_W, SRC_H),
    )

    out_path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "video_crop_guide_layers.psd")
    with open(out_path, "wb") as f:
        psd.write(f)

    bytes_written = os.path.getsize(out_path)
    print(f"Wrote {out_path} ({bytes_written:,} bytes)")
    print(f"Layers: {len(layers)} (top -> bottom)")
    for layer in layers:
        print(f"  - {layer.name}")


if __name__ == "__main__":
    main()
