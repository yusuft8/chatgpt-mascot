"""Turn a six-pose magenta contact sheet into a looping preview GIF.

Usage: python build_carry_gif.py INPUT.png OUTPUT.gif
Requires Pillow.
"""

import argparse
from pathlib import Path

from PIL import Image


def build(input_path: Path, output_path: Path) -> None:
    strip = Image.open(input_path).convert("RGB")
    if strip.width % 6:
        raise ValueError("The contact sheet must contain six equal-width frames")

    frame_width = strip.width // 6
    frames = []
    for index in range(6):
        frame = strip.crop((index * frame_width, 0, (index + 1) * frame_width, strip.height))
        frame.thumbnail((300, 500), Image.Resampling.LANCZOS)
        rgba = frame.convert("RGBA")
        pixels = rgba.load()
        for y in range(rgba.height):
            for x in range(rgba.width):
                red, green, blue, _ = pixels[x, y]
                if red > 185 and blue > 150 and green < 125 and red > green * 1.5:
                    pixels[x, y] = (0, 0, 0, 0)
        canvas = Image.new("RGBA", (300, 500), (0, 0, 0, 0))
        canvas.alpha_composite(rgba, ((300 - rgba.width) // 2, (500 - rgba.height) // 2))
        frames.append(canvas)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    frames[0].save(
        output_path,
        save_all=True,
        append_images=frames[1:],
        duration=[400, 450, 400, 250, 450, 900],
        loop=0,
        disposal=2,
        optimize=True,
        transparency=0,
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("input", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    build(args.input, args.output)
