"""Draws the app icon and writes every platform's icon files.

Run from anywhere, with Pillow installed (pip install pillow):

    python tool/app_icon/generate_app_icon.py

The icon is a white invoice with a rupee sign, a folded corner and two lines
of text, on the brand indigo (AppTheme.seed), with a green "paid" tick.
Sizes of 32 px and below drop the lines and the tick so the rupee stays
legible.

Writes:
- Android: legacy launcher icons, and an adaptive icon (background,
  foreground and a monochrome layer for themed icons on Android 13+).
- iOS and macOS: every size in the asset catalogues' Contents.json; iOS
  icons are opaque, as the App Store requires.
- Web: favicon, PWA icons (plain and maskable) and an Apple touch icon.
- Windows: app_icon.ico with sizes from 16 to 256.
- App: assets/brand/logo.png at 1x to 3x, the logo in the sidebar and on
  the sign-in screens.
"""

import json
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONT = ROOT / "assets" / "fonts" / "NotoSans-Bold.ttf"

INDIGO_LIGHT = (99, 102, 241)  # #6366F1
INDIGO = (79, 70, 229)  # #4F46E5, AppTheme.seed
INDIGO_DARK = (55, 48, 163)  # #3730A3
FLAP = (199, 210, 254)  # #C7D2FE
TEXT_LINE = (165, 180, 252)  # #A5B4FC
GREEN = (22, 163, 74)  # #16A34A
WHITE = (255, 255, 255)
SHADOW = (30, 27, 75)  # #1E1B4B

# Every icon is drawn at this size and scaled down.
MASTER = 2048

# Sizes at or below this use the simple drawing.
SMALL = 32


# ── Drawing ──────────────────────────────────────────────────────────────────


def solid(size, color, mask):
    """[color] where [mask] is set, transparent elsewhere."""
    layer = Image.new("RGBA", (size, size), color + (255,))
    layer.putalpha(mask)
    return layer


def gradient(size):
    """The brand indigo, lighter at the top left."""
    n = 64
    ramp = Image.new("L", (n, n))
    ramp.putdata(
        [round((x + y) / (2 * (n - 1)) * 255) for y in range(n) for x in range(n)]
    )
    ramp = ramp.resize((size, size), Image.Resampling.BILINEAR)
    return Image.composite(
        Image.new("RGBA", (size, size), INDIGO_DARK + (255,)),
        Image.new("RGBA", (size, size), INDIGO_LIGHT + (255,)),
        ramp,
    )


def rupee(size, height, center):
    """A mask of the rupee sign, its ink [height] tall, centred on [center]."""
    probe_px = round(height / 0.7)
    for _ in range(2):
        font = ImageFont.truetype(str(FONT), probe_px)
        canvas = Image.new("L", (probe_px * 2, probe_px * 2))
        ImageDraw.Draw(canvas).text((probe_px // 2, 0), "₹", font=font, fill=255)
        box = canvas.getbbox()
        ink = box[3] - box[1]
        if abs(ink - height) <= 1:
            break
        probe_px = round(probe_px * height / ink)
    glyph = canvas.crop(box)
    mask = Image.new("L", (size, size))
    mask.paste(
        glyph,
        (round(center[0] - glyph.width / 2), round(center[1] - glyph.height / 2)),
    )
    return mask


def art(size, height, *, simple=False, mono=False):
    """The invoice and tick on a transparent square, the sheet [height] (a
    fraction of [size]) tall.

    [mono] draws one opaque colour with the details cut out, for Android's
    themed icons.
    """
    s = size
    h = height * s
    w = 0.78 * h
    # The tick sticks out at the bottom right; nudge the sheet the other way
    # so the whole drawing sits in the middle.
    shift = 0 if simple else 0.06 * h
    cx, cy = s / 2 - shift, s / 2 - shift
    x0, y0, x1, y1 = cx - w / 2, cy - h / 2, cx + w / 2, cy + h / 2
    fold = 0.26 * w

    # The sheet, with its top right corner folded over.
    sheet = Image.new("L", (s, s))
    d = ImageDraw.Draw(sheet)
    d.rounded_rectangle((x0, y0, x1, y1), radius=0.09 * h, fill=255)
    e = 0.02 * h
    d.polygon(
        [(x1 - fold - e, y0 - e), (x1 + e, y0 - e), (x1 + e, y0 + fold + e)],
        fill=0,
    )
    flap = Image.new("L", (s, s))
    ImageDraw.Draw(flap).polygon(
        [(x1 - fold, y0), (x1 - fold, y0 + fold), (x1, y0 + fold)], fill=255
    )

    # The tick's badge, with a gap cut into the sheet around it.
    badge = Image.new("L", (s, s))
    tick = Image.new("L", (s, s))
    if not simple:
        r = 0.19 * h
        bx, by = x1 - 0.04 * h, y1 - 0.04 * h
        gap = r + 0.05 * h
        d.ellipse((bx - gap, by - gap, bx + gap, by + gap), fill=0)
        ImageDraw.Draw(badge).ellipse((bx - r, by - r, bx + r, by + r), fill=255)
        points = [(-0.40, 0.02), (-0.12, 0.29), (0.40, -0.24)]
        points = [(bx + px * r, by + py * r) for px, py in points]
        stroke = 0.17 * r
        td = ImageDraw.Draw(tick)
        td.line(points, fill=255, width=round(stroke), joint="curve")
        for px, py in (points[0], points[-1]):
            td.ellipse(
                (px - stroke / 2, py - stroke / 2, px + stroke / 2, py + stroke / 2),
                fill=255,
            )

    # Two lines of text under the rupee.
    lines = Image.new("L", (s, s))
    if not simple:
        ld = ImageDraw.Draw(lines)
        t = 0.06 * h
        for top, length in ((0.68, 0.62), (0.81, 0.38)):
            ly = y0 + top * h
            ld.rounded_rectangle(
                (x0 + 0.17 * w, ly, x0 + (0.17 + length) * w, ly + t),
                radius=t / 2,
                fill=255,
            )

    sign = rupee(
        s,
        (0.52 if simple else 0.40) * h,
        (cx - 0.02 * w, cy + 0.03 * h if simple else y0 + 0.37 * h),
    )

    if mono:
        shape = ImageChops.subtract(sheet, sign)
        shape = ImageChops.subtract(shape, lines)
        # The fold shows as a thin cut along its edges.
        fd = ImageDraw.Draw(shape)
        fd.line(
            [(x1 - fold, y0), (x1 - fold, y0 + fold), (x1, y0 + fold)],
            fill=0,
            width=round(0.035 * h),
        )
        shape = ImageChops.lighter(shape, ImageChops.subtract(badge, tick))
        return solid(s, WHITE, shape)

    layer = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    if not simple:
        shadow = sheet.filter(ImageFilter.GaussianBlur(0.035 * h))
        shadow = ImageChops.offset(shadow, 0, round(0.03 * h))
        layer = Image.alpha_composite(
            layer, solid(s, SHADOW, shadow.point(lambda v: round(v * 0.35)))
        )
    layer = Image.alpha_composite(layer, solid(s, WHITE, sheet))
    layer = Image.alpha_composite(layer, solid(s, FLAP, flap))
    layer = Image.alpha_composite(layer, solid(s, TEXT_LINE, lines))
    layer = Image.alpha_composite(layer, solid(s, INDIGO, sign))
    layer = Image.alpha_composite(layer, solid(s, GREEN, badge))
    layer = Image.alpha_composite(layer, solid(s, WHITE, tick))
    return layer


def rounded_tile(size, *, inset, radius, shadow=False):
    """The gradient in a rounded square [inset] from each edge, on
    transparency."""
    s = size
    box = (inset * s, inset * s, s - inset * s, s - inset * s)
    mask = Image.new("L", (s, s))
    ImageDraw.Draw(mask).rounded_rectangle(box, radius=radius * s, fill=255)
    tile = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    if shadow:
        blur = mask.filter(ImageFilter.GaussianBlur(0.02 * s))
        blur = ImageChops.offset(blur, 0, round(0.012 * s))
        tile = solid(s, (0, 0, 0), blur.point(lambda v: round(v * 0.30)))
    fill = gradient(s)
    fill.putalpha(mask)
    return Image.alpha_composite(tile, fill)


# Each style is a function of (master size, simple) giving the master image.
STYLES = {
    # Full bleed: iOS and the Apple touch icon, where the system rounds it.
    "square": lambda s, simple: Image.alpha_composite(
        gradient(s), art(s, 0.64 if simple else 0.56, simple=simple)
    ),
    # A rounded tile on transparency: web, Windows, older Android.
    "rounded": lambda s, simple: Image.alpha_composite(
        rounded_tile(s, inset=0.035, radius=0.21),
        art(s, 0.66 if simple else 0.52, simple=simple),
    ),
    # Apple's macOS grid: an 824 px tile in 1024, with a soft shadow.
    "macos": lambda s, simple: Image.alpha_composite(
        rounded_tile(s, inset=100 / 1024, radius=185 / 1024, shadow=True),
        art(s, 0.56 if simple else 0.46, simple=simple),
    ),
    # Full bleed with everything inside the central 80% circle that web
    # maskable icons keep.
    "maskable": lambda s, simple: Image.alpha_composite(
        gradient(s), art(s, 0.50, simple=simple)
    ),
    # Android adaptive layers, 108 dp with everything inside the central
    # 66 dp circle that every mask keeps.
    "adaptive_background": lambda s, simple: gradient(s),
    "adaptive_foreground": lambda s, simple: art(s, 0.37),
    "adaptive_monochrome": lambda s, simple: art(s, 0.37, mono=True),
}

_masters = {}


def icon(style, px):
    """The icon in [style], [px] square."""
    simple = px <= SMALL
    key = (style, simple)
    if key not in _masters:
        _masters[key] = STYLES[style](MASTER, simple)
    return _masters[key].resize((px, px), Image.Resampling.LANCZOS)


def save(image, path, *, opaque=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    if opaque:
        image = image.convert("RGB")
    image.save(path, optimize=True)
    print(f"  {path.relative_to(ROOT).as_posix()} ({image.width}px)")


# ── Platforms ────────────────────────────────────────────────────────────────


def android():
    res = ROOT / "android" / "app" / "src" / "main" / "res"
    densities = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
    for name, scale in densities.items():
        folder = res / f"mipmap-{name}"
        save(icon("rounded", round(48 * scale)), folder / "ic_launcher.png")
        layer = round(108 * scale)
        for part in ("background", "foreground", "monochrome"):
            save(
                icon(f"adaptive_{part}", layer),
                folder / f"ic_launcher_{part}.png",
            )
    adaptive = res / "mipmap-anydpi-v26" / "ic_launcher.xml"
    adaptive.parent.mkdir(parents=True, exist_ok=True)
    adaptive.write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<!-- Written by tool/app_icon/generate_app_icon.py -->\n"
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background" />\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
        "</adaptive-icon>\n",
        encoding="utf-8",
    )
    print(f"  {adaptive.relative_to(ROOT).as_posix()}")


def asset_catalogue(folder, style, *, opaque):
    """Every image a Contents.json lists, at its size times its scale. A file
    listed for two idioms (iPhone and iPad) is written once."""
    contents = json.loads((folder / "Contents.json").read_text(encoding="utf-8"))
    written = set()
    for entry in contents["images"]:
        if "filename" not in entry or entry["filename"] in written:
            continue
        written.add(entry["filename"])
        points = float(entry["size"].split("x")[0])
        scale = int(entry["scale"].rstrip("x"))
        save(
            icon(style, round(points * scale)),
            folder / entry["filename"],
            opaque=opaque,
        )


def ios():
    folder = ROOT / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    asset_catalogue(folder, "square", opaque=True)


def macos():
    folder = ROOT / "macos" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    asset_catalogue(folder, "macos", opaque=False)


def web():
    web = ROOT / "web"
    save(icon("rounded", 32), web / "favicon.png")
    for px in (192, 512):
        save(icon("rounded", px), web / "icons" / f"Icon-{px}.png")
        save(icon("maskable", px), web / "icons" / f"Icon-maskable-{px}.png")
    save(icon("square", 180), web / "icons" / "apple-touch-icon.png", opaque=True)


def windows():
    path = ROOT / "windows" / "runner" / "resources" / "app_icon.ico"
    sizes = [16, 20, 24, 32, 40, 48, 64, 256]
    images = [icon("rounded", px) for px in sizes]
    # The largest goes first; the encoder takes the others as they are.
    images[-1].save(
        path,
        sizes=[(px, px) for px in sizes],
        append_images=images[:-1],
    )
    print(f"  {path.relative_to(ROOT).as_posix()} ({', '.join(map(str, sizes))}px)")


def app():
    """The logo the app itself shows, 64 logical px at each resolution."""
    folder = ROOT / "assets" / "brand"
    for scale in (1, 2, 3):
        variant = folder if scale == 1 else folder / f"{scale}.0x"
        save(icon("rounded", 64 * scale), variant / "logo.png")


if __name__ == "__main__":
    for platform in (android, ios, macos, web, windows, app):
        print(f"{platform.__name__}:")
        platform()
