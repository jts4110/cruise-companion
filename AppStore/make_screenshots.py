#!/usr/bin/env python3
"""
Turns plain Simulator screenshots into App Store screenshots:
a navy-to-ocean background, a caption on top, and your screen below in rounded corners.

Usage (from the folder that contains a "raw" folder of screenshots):
    python3 make_screenshots.py            # iPhone 6.9 inch: 1320 x 2868
    python3 make_screenshots.py --ipad     # iPad 13 inch:     2064 x 2752

Screenshots are used in file-name order (01-..., 02-..., and so on).
Install the one dependency first if needed:  pip3 install pillow
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

IPAD = "--ipad" in sys.argv
WIDTH, HEIGHT = (2064, 2752) if IPAD else (1320, 2868)

# One caption per screenshot, in order. Edit these freely.
CAPTIONS = [
    "Every cruise, beautifully organized",
    "Never miss all aboard",
    "Your route, port by port",
    "Forecasts for every port",
    "Know where your ship is",
    "Pack with confidence",
]

TOP_COLOR = (11, 60, 93)      # deep sea
BOTTOM_COLOR = (11, 122, 158) # shallows

FONT_PATHS = [
    "/System/Library/Fonts/SFNSRounded.ttf",
    "/System/Library/Fonts/Supplemental/Arial Rounded Bold.ttf",
    "/System/Library/Fonts/Helvetica.ttc",
]


def load_font(size):
    for path in FONT_PATHS:
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def gradient(width, height):
    image = Image.new("RGB", (width, height))
    pixels = image.load()
    for y in range(height):
        t = y / (height - 1)
        row = tuple(int(TOP_COLOR[i] + (BOTTOM_COLOR[i] - TOP_COLOR[i]) * t) for i in range(3))
        for x in range(width):
            pixels[x, y] = row
    return image


def wrap(draw, text, font, max_width):
    lines, line = [], ""
    for word in text.split():
        trial = f"{line} {word}".strip()
        if draw.textlength(trial, font=font) <= max_width:
            line = trial
        else:
            lines.append(line)
            line = word
    lines.append(line)
    return lines


def rounded(image, radius):
    mask = Image.new("L", image.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, image.width, image.height], radius=radius, fill=255)
    result = image.convert("RGBA")
    result.putalpha(mask)
    return result


def make(source_path, caption, output_path):
    canvas = gradient(WIDTH, HEIGHT)
    draw = ImageDraw.Draw(canvas)

    # Caption
    font = load_font(int(WIDTH * 0.085))
    lines = wrap(draw, caption, font, WIDTH * 0.84)
    line_height = int(font.size * 1.25) if hasattr(font, "size") else 100
    y = int(HEIGHT * 0.055)
    for line in lines:
        width = draw.textlength(line, font=font)
        draw.text(((WIDTH - width) / 2, y), line, font=font, fill=(255, 255, 255))
        y += line_height

    # The screenshot, scaled to fit below the caption
    screen = Image.open(source_path).convert("RGB")
    top = y + int(HEIGHT * 0.03)
    available_height = HEIGHT - top - int(HEIGHT * 0.03)
    scale = min((WIDTH * 0.82) / screen.width, available_height / screen.height)
    screen = screen.resize((int(screen.width * scale), int(screen.height * scale)), Image.LANCZOS)
    screen = rounded(screen, radius=int(screen.width * 0.07))

    x = (WIDTH - screen.width) // 2
    shadow = Image.new("RGBA", (screen.width + 80, screen.height + 80), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        [40, 50, shadow.width - 40, shadow.height - 30], radius=int(screen.width * 0.07), fill=(0, 0, 0, 90)
    )
    canvas.paste(shadow, (x - 40, top - 40), shadow)
    canvas.paste(screen, (x, top), screen)

    canvas.save(output_path, "PNG")  # RGB, no transparency
    print("Saved", output_path)


def main():
    if not os.path.isdir("raw"):
        sys.exit('Put your screenshots in a folder named "raw" next to this script.')
    files = sorted(f for f in os.listdir("raw") if f.lower().endswith((".png", ".jpg", ".jpeg")))
    if not files:
        sys.exit('The "raw" folder has no screenshots.')
    out_dir = "AppStoreScreenshots-iPad" if IPAD else "AppStoreScreenshots-iPhone"
    os.makedirs(out_dir, exist_ok=True)
    for index, name in enumerate(files[:10]):
        caption = CAPTIONS[index] if index < len(CAPTIONS) else ""
        make(os.path.join("raw", name), caption, os.path.join(out_dir, f"{index + 1:02d}.png"))


if __name__ == "__main__":
    main()
