# /// script
# requires-python = ">=3.9"
# dependencies = ["pillow>=10"]
# ///
"""Draw the Mana Insight logo and write both icons:

    uv run tools/make_logo.py

  media/MI_logo.png  CurseForge project icon, 512x512.
  media/MI_logo.tga  In-game icon (TOC IconTexture), 64x64, uncompressed TGA. Same drawing with
                     bigger letters and arrow, so it stays readable at addon list size.

Needs the Impact font (or Arial Bold / Segoe UI Bold) from C:/Windows/Fonts.
"""

from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
S = 1024  # drawn large, then downscaled for smooth edges


@dataclass
class Style:
    text_scale: float = 1.0  # letter size, around the letters' centre
    text_stretch: float = 1.0  # extra vertical stretch of the letters (strokes keep their width)
    letter_gap: int = 0  # extra space between the M and the I
    arrow_scale: float = 1.0  # arrow size
    arrow_base: int = 835  # y of the arrow's base line
    border_inset: int = 20  # gap between the image edge and the border (its inner edge stays put)


STORE = Style()
# In game (one in-game pixel = 16 drawing pixels): letters x1.17, then taller and further apart
# so more black shows between the strokes; arrow x1.47, moved down to make room; border widened
# outwards over the dark margin around it.
GAME = Style(
    text_scale=1.1733,
    text_stretch=1.2,
    letter_gap=48,
    arrow_scale=1.4667,
    arrow_base=965,
    border_inset=0,
)

CORNER_RADIUS = 190  # rounded square
BORDER_INNER = 46  # distance from the image edge to the inner edge of the border


def vertical_gradient(top, bottom):
    bg = Image.new("RGB", (S, S))
    px = bg.load()
    for y in range(S):
        t = y / (S - 1)
        c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(S):
            px[x, y] = c
    return bg


def diagonal_gradient(start, end):
    grad = Image.new("RGB", (S, S))
    gp = grad.load()
    for y in range(S):
        for x in range(S):
            t = (x + y) / (2 * (S - 1))
            gp[x, y] = tuple(int(start[i] + (end[i] - start[i]) * t) for i in range(3))
    return grad


def load_font(size):
    for name in ("impact.ttf", "arialbd.ttf", "segoeuib.ttf"):
        try:
            return ImageFont.truetype("C:/Windows/Fonts/" + name, size)
        except OSError:
            pass
    raise SystemExit("no font found")


def draw(style: Style, background, border) -> Image.Image:
    # Rounded square, vertical gradient: deep blue (mana) to violet.
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, S - 1, S - 1), radius=CORNER_RADIUS, fill=255)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    img.paste(background, (0, 0), mask)

    # Border: diagonal blue -> pink gradient, through a ring-shaped mask.
    # Concentric with the rounded square: the radius shrinks by the inset.
    inset = style.border_inset
    ring = Image.new("L", (S, S), 0)
    ImageDraw.Draw(ring).rounded_rectangle(
        (inset, inset, S - 1 - inset, S - 1 - inset),
        radius=CORNER_RADIUS - inset,
        outline=255,
        width=BORDER_INNER - inset,
    )
    ring = ImageChops.darker(ring, mask)  # stay inside the rounded square
    img.paste(border, (0, 0), ring)

    # Mana droplet glow behind the letters.
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((212, 212, 812, 812), fill=(120, 90, 255, 90))
    img = Image.alpha_composite(img, glow.filter(ImageFilter.GaussianBlur(70)))
    d = ImageDraw.Draw(img)

    # Letters, centred (20 px above the middle) whatever their size.
    k = style.text_scale
    font = load_font(round(520 * k))
    text = "MI"
    box = d.textbbox((0, 0), text, font=font)
    w, h = box[2] - box[0], box[3] - box[1]
    pos = ((S - w) / 2 - box[0], (S - h) / 2 - box[1] - 20)

    def letters(draw, spread):
        # Each letter moves `spread` / 2 away from the middle.
        placed = [(text[0], pos[0] - spread / 2), (text[1:], pos[0] + font.getlength(text[0]) + spread / 2)]
        for part, x in placed:  # shadow
            draw.text((x + 12 * k, pos[1] + 14 * k), part, font=font, fill=(10, 20, 50, 200))
        for part, x in placed:
            draw.text(
                (x, pos[1]), part, font=font, fill=(245, 248, 255, 255),
                stroke_width=round(6 * k), stroke_fill=(130, 150, 255, 255),
            )

    if style.text_stretch == 1 and style.letter_gap == 0:
        letters(d, 0)
    else:
        # Drawn apart, stretched vertically around the letters' centre line, then laid on top.
        layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        letters(ImageDraw.Draw(layer), style.letter_gap)
        tall = layer.resize((S, round(S * style.text_stretch)), Image.LANCZOS)
        middle = S / 2 - 20
        stretched = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        stretched.paste(tall, (0, round(middle - middle * style.text_stretch)))
        img = Image.alpha_composite(img, stretched)
        d = ImageDraw.Draw(img)

    # Small up-arrow (efficiency) under the letters.
    a = style.arrow_scale
    cx, base = S // 2, style.arrow_base
    d.polygon(
        [(cx, base - 70 * a), (cx - 55 * a, base), (cx + 55 * a, base)],
        fill=(120, 230, 160, 255),
    )
    return img


def main() -> None:
    background = vertical_gradient((16, 18, 30), (8, 8, 16))
    border = diagonal_gradient((40, 150, 255), (255, 70, 180))

    store = ROOT / "media" / "MI_logo.png"
    draw(STORE, background, border).resize((512, 512), Image.LANCZOS).save(store)
    print(f"wrote {store.relative_to(ROOT)} (512x512)")

    game = ROOT / "media" / "MI_logo.tga"
    draw(GAME, background, border).resize((64, 64), Image.LANCZOS).save(game, compression=None)
    print(f"wrote {game.relative_to(ROOT)} (64x64)")


if __name__ == "__main__":
    main()
