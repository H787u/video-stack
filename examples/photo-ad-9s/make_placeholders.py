#!/usr/bin/env python3
"""Generate the placeholder photos + logo for the example ad (missing files only, unless --force).

  python3 make_placeholders.py [AD_DIR] [--force]

AD_DIR defaults to the folder of this script. Needs Pillow (the stack's ghost venv has it):
  "$VIDEO_STACK_DIR/.venvs/ghost/bin/python" make_placeholders.py
Replace the generated files with real product photos before publishing anything.
"""
import os
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
_args = [a for a in sys.argv[1:] if not a.startswith("--")]
AD_DIR = Path(_args[0]).resolve() if _args else HERE
FORCE = "--force" in sys.argv
STACK = Path(os.environ.get("VIDEO_STACK_DIR") or HERE.parents[1])
IMG_DIR = AD_DIR / "film/assets/img"
LOGO = AD_DIR / "assets/logo.png"


def font(name, size):
    for cand in (STACK / "fonts" / name, Path("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")):
        if cand.exists():
            try:
                return ImageFont.truetype(str(cand), size)
            except Exception:
                pass
    return ImageFont.load_default()


def gradient(c1, c2, size=1080):
    im = Image.new("RGB", (size, size))
    px = im.load()
    for y in range(size):
        for x in range(size):
            t = (x + y) / (2 * size)
            px[x, y] = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
    return im


def photo(name, c1, c2, label, fg, accent):
    out = IMG_DIR / name
    if out.exists() and not FORCE:
        return False
    im = gradient(c1, c2)
    d = ImageDraw.Draw(im)
    d.ellipse((620, -140, 1220, 460), fill=accent)
    d.ellipse((-200, 700, 300, 1200), outline=accent, width=26)
    f1 = font("BarlowCondensed-Black.ttf", 230)
    f2 = font("InterVariable.ttf", 40)
    w = d.textlength(label, font=f1)
    d.text(((1080 - w) / 2, 400), label, font=f1, fill=fg)
    sub = f"replace film/assets/img/{name}"
    w = d.textlength(sub, font=f2)
    d.text(((1080 - w) / 2, 650), sub, font=f2, fill=fg)
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out, quality=88)
    return True


def logo():
    if LOGO.exists() and not FORCE:
        return False
    im = Image.new("RGB", (512, 512), (19, 24, 32))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((26, 26, 486, 486), radius=96, outline=(198, 244, 50), width=18)
    f1 = font("BarlowCondensed-Black.ttf", 190)
    f2 = font("InterVariable.ttf", 44)
    w = d.textlength("LOGO", font=f1)
    d.text(((512 - w) / 2, 165), "LOGO", font=f1, fill=(255, 255, 255))
    w = d.textlength("replace me", font=f2)
    d.text(((512 - w) / 2, 370), "replace me", font=f2, fill=(198, 244, 50))
    LOGO.parent.mkdir(parents=True, exist_ok=True)
    im.save(LOGO)
    return True


made = []
if photo("photo1.jpg", (28, 44, 64), (10, 16, 24), "PHOTO 1", (255, 255, 255), (198, 244, 50)):
    made.append("photo1.jpg")
if photo("photo2.jpg", (246, 238, 222), (214, 200, 176), "PHOTO 2", (26, 32, 44), (240, 20, 106)):
    made.append("photo2.jpg")
if photo("photo3.jpg", (34, 52, 72), (14, 20, 30), "PHOTO 3", (255, 255, 255), (198, 244, 50)):
    made.append("photo3.jpg")
if logo():
    made.append("assets/logo.png")
print("placeholders: " + (", ".join(made) if made else "already present"))
