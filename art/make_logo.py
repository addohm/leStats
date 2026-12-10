"""Draws the leStats icon into art/ (512, 400, 256 and 128 px PNGs; 400 is the CurseForge and Wago
avatar), the in-game icon leStats/Media/Icon.tga (128 px; the game reads TGA with power-of-two
sizes; the .toc's IconTexture uses it for the AddOns list and the addon compartment, and the
window and minimap button show it), and the listing banner art/lestats-banner.png (1600x500: the
icon, the name, the tagline and a sample readout).

The design: the readout itself, as a glance at it reads. Three stat bars on a dark slate rounded
square, in the readout's own colours, against a gold target line: one reaches it (green), one is
just short (amber), one is well short (red). Showing the stats, highlighting what's lacking.

Needs Pillow, and the Inter font for the banner (bold and semibold): point LESTATS_FONT_BOLD and
LESTATS_FONT_SEMI at the files (the default looks in .scratch/fonts), then run:
python3 art/make_logo.py
"""
import os
import pathlib

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = pathlib.Path(__file__).resolve().parent.parent
ART = ROOT / "art"
GAME_ICON = ROOT / "leStats" / "Media" / "Icon.tga"
S = 2048  # draw big, downsample for smooth edges

BG_TOP = (40, 58, 74)
BG_BOT = (10, 15, 22)
RIM = (120, 150, 170)
TRACK = (255, 255, 255, 34)
# The readout's status colours (UI/Readout.lua), a touch brighter for a small icon.
GREEN = (91, 209, 107)
AMBER = (230, 184, 77)
RED = (224, 90, 90)
PLAIN = (216, 216, 216)
GOLD_TOP = (255, 228, 140)
GOLD_BOT = (220, 160, 50)


def vgrad(w, h, top, bot):
    g = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        g.putpixel((0, y), tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    return g.resize((w, h))


def rounded_mask(box, radius, size=S):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, radius=radius, fill=255)
    return mask


def lit(color, amount):
    return tuple(min(255, int(c + (255 - c) * amount)) for c in color)


def draw_icon():
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    pad, radius = 40, 360
    body = rounded_mask([pad, pad, S - pad, S - pad], radius)

    # Background: slate gradient, a soft light from the top, a thin bright rim.
    bg = vgrad(S, S, BG_TOP, BG_BOT).convert("RGBA")
    light = Image.new("L", (S, S), 0)
    ImageDraw.Draw(light).ellipse([-S * 0.2, -S * 0.75, S * 1.2, S * 0.55], fill=55)
    light = light.filter(ImageFilter.GaussianBlur(160))
    bg = Image.composite(Image.new("RGBA", (S, S), (255, 255, 255, 255)), bg, light)
    img.paste(bg, (0, 0), body)
    rim = ImageChops.subtract(body, rounded_mask([pad + 30, pad + 30, S - pad - 30, S - pad - 30], radius - 30))
    img.paste(Image.new("RGBA", (S, S), RIM + (255,)), (0, 0), rim.point(lambda v: v * 0.55))

    # Three bars, left aligned, against the target line.
    left, target, right = 330, 1520, 1740
    bar_h, gap = 250, 120
    top = (S - (3 * bar_h + 2 * gap)) // 2 + 30
    bars = [(GREEN, target + 0), (AMBER, target - 170), (RED, left + 560)]
    d = ImageDraw.Draw(img)
    for i, (color, end) in enumerate(bars):
        y = top + i * (bar_h + gap)
        # The empty track the bar fills, then the bar with a lighter top half.
        track = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        ImageDraw.Draw(track).rounded_rectangle([left, y, right, y + bar_h], radius=bar_h // 2, fill=TRACK)
        img.alpha_composite(track)
        glow = Image.new("L", (S, S), 0)
        ImageDraw.Draw(glow).rounded_rectangle([left - 10, y - 10, end + 10, y + bar_h + 10], radius=bar_h // 2 + 10, fill=120)
        img.paste(Image.new("RGBA", (S, S), color + (255,)), (0, 0), glow.filter(ImageFilter.GaussianBlur(40)))
        d.rounded_rectangle([left, y, end, y + bar_h], radius=bar_h // 2, fill=color + (255,))
        shine = Image.new("L", (S, S), 0)
        ImageDraw.Draw(shine).rounded_rectangle([left + 30, y + 22, end - 30, y + bar_h // 2 - 10], radius=bar_h // 4, fill=80)
        img.paste(Image.new("RGBA", (S, S), lit(color, 0.6) + (255,)), (0, 0), shine.filter(ImageFilter.GaussianBlur(14)))

    # The target: a gold line through all three, standing a little above and below.
    line_top, line_bot = top - 120, top + 3 * bar_h + 2 * gap + 120
    glow = Image.new("L", (S, S), 0)
    ImageDraw.Draw(glow).rounded_rectangle([target - 40, line_top, target + 40, line_bot], radius=40, fill=200)
    img.paste(Image.new("RGBA", (S, S), GOLD_BOT + (255,)), (0, 0), glow.filter(ImageFilter.GaussianBlur(36)))
    line = vgrad(64, line_bot - line_top, GOLD_TOP, GOLD_BOT).convert("RGBA")
    mask = Image.new("L", line.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, 63, line.size[1] - 1], radius=32, fill=255)
    img.paste(line, (target - 32, line_top), mask)

    # Keep everything inside the rounded square.
    img.putalpha(ImageChops.multiply(img.getchannel("A"), body))
    return img


FONTS = ROOT / ".scratch" / "fonts"
BOLD = os.environ.get("LESTATS_FONT_BOLD", str(FONTS / "Inter-Bold.ttf"))
SEMI = os.environ.get("LESTATS_FONT_SEMI", str(FONTS / "Inter-SemiBold.ttf"))
TAGLINE = "Raid readiness at a glance."
# A sample compact readout, as a Protection warrior a little short of the boss would see it.
SAMPLE = [("Def 432", AMBER), ("Avoid 40.9", PLAIN), ("Exp 6.5", GREEN), ("Hit 6.3", RED), ("Crit 24.7", GREEN),
          ("Skill 300", GREEN)]


def banner(icon):
    from PIL import ImageFont
    W, H = 1600, 500
    img = vgrad(W, H, BG_TOP, BG_BOT).convert("RGBA")
    light = Image.new("L", (W, H), 0)
    ImageDraw.Draw(light).ellipse([-200, -500, 1100, 300], fill=50)
    img = Image.composite(Image.new("RGBA", (W, H), (255, 255, 255, 255)), img, light.filter(ImageFilter.GaussianBlur(120)))
    img.alpha_composite(icon.resize((380, 380), Image.LANCZOS), (60, 60))
    d = ImageDraw.Draw(img)
    title = ImageFont.truetype(BOLD, 140)
    tag = ImageFont.truetype(SEMI, 46)
    stat = ImageFont.truetype(SEMI, 34)
    d.text((500, 52), "leStats", font=title, fill=GOLD_TOP)
    d.line([(506, 228), (1530, 228)], fill=GOLD_BOT + (255,), width=3)
    d.text((506, 244), TAGLINE, font=tag, fill=(222, 230, 238))
    # The readout: one line on its dark panel, each stat in its colour.
    x, y = 530, 346
    parts = []
    for text, color in SAMPLE:
        w = d.textlength(text, font=stat)
        parts.append((x, text, color))
        x += w + 30
    panel = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(panel).rounded_rectangle([506, y - 22, x - 6, y + 62], radius=10, fill=(0, 0, 0, 120))
    img.alpha_composite(panel)
    d = ImageDraw.Draw(img)
    for px, text, color in parts:
        d.text((px, y), text, font=stat, fill=color + (255,))
    img.convert("RGB").save(ART / "lestats-banner.png")
    # Checks without looking at it: the text fits, the readout sits inside the canvas.
    tb = d.textbbox((500, 52), "leStats", font=title)
    tg = d.textbbox((506, 244), TAGLINE, font=tag)
    print("title", tb, "tagline", tg, "fits:", tg[2] < W - 40 and tb[3] < 228, "readout ends at x", int(x), "of", W - 40)


def main():
    big = draw_icon()
    ART.mkdir(exist_ok=True)
    for px in (512, 400, 256, 128):
        big.resize((px, px), Image.LANCZOS).save(ART / f"lestats-icon-{px}.png")
    GAME_ICON.parent.mkdir(exist_ok=True)
    big.resize((128, 128), Image.LANCZOS).save(GAME_ICON)
    print(f"Wrote art/lestats-icon-{{512,400,256,128}}.png and {GAME_ICON.relative_to(ROOT)}")
    if os.path.exists(BOLD) and os.path.exists(SEMI):
        banner(big)
        print("Wrote art/lestats-banner.png")
    else:
        print("No Inter font files (LESTATS_FONT_BOLD, LESTATS_FONT_SEMI): skipped the banner")


if __name__ == "__main__":
    main()
