"""Regenerate every platform app icon from the Gokko logo SVGs.

Source art: assets/logos/gokko.svg (Yamabuki glyph on an ink tile) and
assets/logos/gokko_mono.svg (the bare glyph). The glyph paths are read from
gokko_mono.svg, so editing that file and re-running this script updates all
icons.

Rendering uses headless Microsoft Edge (SVG -> 1024px PNG) and Pillow for
resizing and the Windows .ico. Run from the repository root on Windows:

    python scripts/generate_app_icons.py
"""

from __future__ import annotations

import math
import re
import shutil
import subprocess
import tempfile
import time
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
INK = "#141218"
YAMABUKI = "#F2B544"
MASTER = 1024

EDGE_CANDIDATES = [
    Path(r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe"),
    Path(r"C:\Program Files\Microsoft\Edge\Application\msedge.exe"),
]

# The glyph's placement on the 200-unit tile, as in assets/logos/gokko.svg.
TILE_SIZE = 200.0
TILE_X, TILE_Y, TILE_SCALE = 20.47, 13.84, 0.787
TILE_TRANSFORM = f"translate({TILE_X} {TILE_Y}) scale({TILE_SCALE})"

# Android adaptive icons: a 108dp layer, masked to as little as a 66dp circle.
ADAPTIVE_SIZE = 108.0
ADAPTIVE_GLYPH_RADIUS = 34.0  # circle masks cut at 36dp
ADAPTIVE_VISIBLE = 72.0  # what launchers show of the 108dp layer

# Tile size of the launch splash logo, matching the 288dp Android splash icon.
# Keep in step with AppLaunchSplash and LaunchScreen.storyboard.
SPLASH_LOGO_SIZE = 161


def glyph_paths() -> list[str]:
    svg = (ROOT / "assets/logos/gokko_mono.svg").read_text(encoding="utf-8")
    return re.findall(r' d="([^"]+)"', svg)


def adaptive_transform(paths: list[str]) -> tuple[float, float, float]:
    """(scale, tx, ty) of the glyph in the 108dp adaptive layer.

    Keeps the optical centring of the approved tile (TILE_*): the tile is
    shrunk about its centre until the dakuten clear a circular mask. Do not
    centre the glyph's own bounds instead: the dakuten stick out top-right, so
    that pushes the body down and to the left.
    """
    centre = TILE_SIZE / 2
    reach = max(
        math.hypot(x * TILE_SCALE + TILE_X - centre, y * TILE_SCALE + TILE_Y - centre)
        for d in paths
        for x, y in path_points(d)
    )
    shrink = ADAPTIVE_GLYPH_RADIUS / reach
    half = ADAPTIVE_SIZE / 2
    return (
        TILE_SCALE * shrink,
        half + (TILE_X - centre) * shrink,
        half + (TILE_Y - centre) * shrink,
    )


def path_points(d: str) -> list[tuple[float, float]]:
    nums = [float(n) for n in re.findall(r"-?\d+(?:\.\d+)?", d)]
    return list(zip(nums[0::2], nums[1::2]))


def glyph_group(paths: list[str], transform: str, fill: str) -> str:
    body = "".join(f'<path d="{d}"/>' for d in paths)
    return f'<g transform="{transform}" fill="{fill}">{body}</g>'


def tile_svg(paths: list[str], *, rx: float) -> str:
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200">'
        f'<rect width="200" height="200" rx="{rx}" fill="{INK}"/>'
        f"{glyph_group(paths, TILE_TRANSFORM, YAMABUKI)}</svg>"
    )


def glyph_svg(paths: list[str]) -> str:
    """The Yamabuki glyph on transparent, framed like the 200-unit tile."""
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200">'
        f"{glyph_group(paths, TILE_TRANSFORM, YAMABUKI)}</svg>"
    )


def adaptive_svg(paths: list[str], *, background: bool, fill: str) -> str:
    """The 108-unit adaptive layer (foreground glyph, optionally on ink)."""
    scale, tx, ty = adaptive_transform(paths)
    bg = f'<rect width="108" height="108" fill="{INK}"/>' if background else ""
    group = glyph_group(paths, f"translate({tx:.4f} {ty:.4f}) scale({scale:.6f})", fill)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 108 108">'
        f"{bg}{group}</svg>"
    )


def find_edge() -> Path:
    for path in EDGE_CANDIDATES:
        if path.exists():
            return path
    raise SystemExit("Microsoft Edge not found; it renders the SVGs.")


def render(svg: str, out: Path, work: Path) -> Image.Image:
    src = work / (out.stem + ".svg")
    src.write_text(svg, encoding="utf-8")
    html = work / (out.stem + ".html")
    html.write_text(
        '<html><body style="margin:0;background:transparent">'
        f'<img src="{src.as_uri()}" width="{MASTER}" height="{MASTER}" '
        'style="display:block"></body></html>',
        encoding="utf-8",
    )
    subprocess.run(
        [
            str(find_edge()),
            "--headless=new",
            "--disable-gpu",
            "--hide-scrollbars",
            "--default-background-color=00000000",
            f"--window-size={MASTER},{MASTER}",
            f"--screenshot={out}",
            html.as_uri(),
        ],
        check=True,
        capture_output=True,
    )
    return wait_for_image(out)


def wait_for_image(path: Path, timeout: float = 30) -> Image.Image:
    """Edge can exit before its screenshot is on disk, so wait for a whole PNG."""
    deadline = time.monotonic() + timeout
    while True:
        try:
            return Image.open(path).convert("RGBA")
        except OSError:
            if time.monotonic() > deadline:
                raise
            time.sleep(0.2)


def save(img: Image.Image, size: int, dest: Path, *, opaque: bool = False) -> None:
    resized = img.resize((size, size), Image.LANCZOS)
    if opaque:
        flat = Image.new("RGB", resized.size, INK)
        flat.paste(resized, mask=resized.split()[3])
        resized = flat
    dest.parent.mkdir(parents=True, exist_ok=True)
    resized.save(dest, optimize=True)


def circle_crop(adaptive: Image.Image) -> Image.Image:
    """Legacy round icon: the launcher-visible 72dp of the layer, circled."""
    inset = round(MASTER * (ADAPTIVE_SIZE - ADAPTIVE_VISIBLE) / 2 / ADAPTIVE_SIZE)
    visible = adaptive.crop((inset, inset, MASTER - inset, MASTER - inset))
    visible = visible.resize((MASTER, MASTER), Image.LANCZOS)
    big = MASTER * 4
    mask = Image.new("L", (big, big), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, big - 1, big - 1), fill=255)
    out = Image.new("RGBA", (MASTER, MASTER), (0, 0, 0, 0))
    out.paste(visible, mask=mask.resize((MASTER, MASTER), Image.LANCZOS))
    return out


def vector_drawable(paths: list[str], fill: str) -> str:
    scale, tx, ty = adaptive_transform(paths)
    body = "\n".join(
        f'        <path\n            android:fillColor="{fill}"\n'
        f'            android:pathData="{d}" />'
        for d in paths
    )
    return (
        '<?xml version="1.0" encoding="utf-8"?>\n'
        "<!-- Generated by scripts/generate_app_icons.py from "
        "assets/logos/gokko_mono.svg. -->\n"
        '<vector xmlns:android="http://schemas.android.com/apk/res/android"\n'
        '    android:width="108dp"\n'
        '    android:height="108dp"\n'
        '    android:viewportWidth="108"\n'
        '    android:viewportHeight="108">\n'
        "    <group\n"
        f'        android:translateX="{tx:.4f}"\n'
        f'        android:translateY="{ty:.4f}"\n'
        f'        android:scaleX="{scale:.6f}"\n'
        f'        android:scaleY="{scale:.6f}">\n'
        f"{body}\n"
        "    </group>\n"
        "</vector>\n"
    )


def main() -> None:
    paths = glyph_paths()
    work = Path(tempfile.mkdtemp(prefix="gokko_icons_"))
    try:
        rounded = render(tile_svg(paths, rx=44), work / "rounded.png", work)
        square = render(tile_svg(paths, rx=0), work / "square.png", work)
        adaptive = render(
            adaptive_svg(paths, background=True, fill=YAMABUKI),
            work / "adaptive.png",
            work,
        )
        round_icon = circle_crop(adaptive)

        # Android: vector adaptive layers + legacy mipmaps.
        res = ROOT / "android/app/src/main/res"
        (res / "drawable/ic_launcher_foreground.xml").write_text(
            vector_drawable(paths, YAMABUKI), encoding="utf-8"
        )
        (res / "drawable/ic_launcher_monochrome.xml").write_text(
            vector_drawable(paths, "#FFFFFFFF"), encoding="utf-8"
        )
        for density, px in {
            "mdpi": 48,
            "hdpi": 72,
            "xhdpi": 96,
            "xxhdpi": 144,
            "xxxhdpi": 192,
        }.items():
            save(rounded, px, res / f"mipmap-{density}/ic_launcher.png")
            save(round_icon, px, res / f"mipmap-{density}/ic_launcher_round.png")

        # iOS: full-bleed opaque square; the OS applies the mask.
        ios = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
        for name in sorted(p.name for p in ios.glob("Icon-App-*.png")):
            m = re.match(r"Icon-App-([\d.]+)x[\d.]+@(\d)x\.png", name)
            px = round(float(m.group(1)) * int(m.group(2)))
            save(square, px, ios / name, opaque=True)

        # macOS: full-bleed square, same as iOS.
        mac = ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset"
        for px in (16, 32, 64, 128, 256, 512, 1024):
            save(square, px, mac / f"app_icon_{px}.png", opaque=True)

        # Windows: the app (also used by the installer launcher) and the
        # installer's own window. Windows does not mask, so keep the rounded tile.
        ico_sizes = [(s, s) for s in (16, 24, 32, 48, 64, 256)]
        for ico in (
            ROOT / "windows/runner/resources/app_icon.ico",
            ROOT / "windows/installer/app/windows/runner/resources/app_icon.ico",
        ):
            rounded.save(ico, format="ICO", sizes=ico_sizes)
        save(rounded, 256, ROOT / "windows/installer/app/assets/gokko.png")

        # iOS launch screen: the glyph centred on ink (LaunchScreen.storyboard),
        # sized to match the in-app splash and the Android 12 splash icon.
        glyph = render(glyph_svg(paths), work / "glyph.png", work)
        launch = ROOT / "ios/Runner/Assets.xcassets/LaunchImage.imageset"
        for suffix, scale in (("", 1), ("@2x", 2), ("@3x", 3)):
            save(glyph, SPLASH_LOGO_SIZE * scale, launch / f"LaunchImage{suffix}.png")

        # Linux packages and the README.
        save(rounded, 512, ROOT / "assets/logos/gokko.png")
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print("Icons regenerated.")


if __name__ == "__main__":
    main()
