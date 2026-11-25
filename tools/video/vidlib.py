"""Briques de dessin pour les vidéos : polices et couleurs du jeu, recadrage vertical, bandeaux, logo."""
import math, os
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H, FPS = 1080, 1920, 30
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONTS = os.path.join(ROOT, "assets", "fonts") + os.sep

# Couleurs du jeu (scripts/core/palette.gd)
BG = (0xe9, 0xdf, 0xcf); PAPER = (0xfb, 0xf8, 0xf0); INK = (0x2a, 0x21, 0x18)
BLUE = (0x2d, 0x55, 0xa5); RED = (0xd8, 0x45, 0x3a); ORANGE = (0xf0, 0x8a, 0x24)
YELLOW = (0xf2, 0xc2, 0x30); ROOF = (0xc8, 0x55, 0x3d); GREEN = (0x3f, 0x8a, 0x4f)
DYMO = (0x1c, 0x1a, 0x18)
COLORS = {"bleu": BLUE, "rouge": RED, "orange": ORANGE, "jaune": YELLOW, "toit": ROOF, "vert": GREEN, "encre": INK, "papier": PAPER, "beige": BG}


@lru_cache(None)
def font(name, size):
    f = {"barlow": "BarlowCondensed-Bold.ttf", "elite": "SpecialElite-Regular.ttf", "mono": "IBMPlexMono-SemiBold.ttf",
         "caveat": "Caveat-Variable.ttf", "archivo": "Archivo-Variable.ttf"}[name]
    return ImageFont.truetype(FONTS + f, size)


def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def lerp(a, b, x): return a + (b - a) * x
def ease_io(x): x = clamp(x); return 3 * x * x - 2 * x ** 3


_img = {}
def load(path):
    if path not in _img: _img[path] = Image.open(path).convert("RGB")
    return _img[path]


def kb(src, cx, cy, zoom):
    """Recadre `src` en 1080x1920 centré sur (cx, cy) ; coordonnées en référence 1920x1080 quelle que soit la taille réelle."""
    k = src.width / 1920.0
    ch = 1080 * k / zoom; cw = ch * 9 / 16
    x0 = clamp(cx * k - cw / 2, 0, src.width - cw); y0 = clamp(cy * k - ch / 2, 0, src.height - ch)
    return src.resize((W, H), Image.BILINEAR, box=(x0, y0, x0 + cw, y0 + ch))


_blur = {}
def blurbg(src, key, dark=0.55):
    if key not in _blur:
        small = kb(src, 960, 540, 1.0).resize((W // 6, H // 6), Image.BILINEAR).filter(ImageFilter.GaussianBlur(7))
        _blur[key] = Image.eval(small.resize((W, H), Image.BILINEAR), lambda v: int(v * dark))
    return _blur[key].copy()


def rounded(size, color, r):
    m = Image.new("L", size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), r, fill=255)
    out = Image.new("RGBA", size, tuple(color) + (255,)); out.putalpha(m); return out


def text_img(txt, f, color):
    d = ImageDraw.Draw(Image.new("L", (1, 1))); l, t, r, b = d.textbbox((0, 0), txt, font=f)
    img = Image.new("RGBA", (r - l + 8, b - t + 8), (0, 0, 0, 0))
    ImageDraw.Draw(img).text((4 - l, 4 - t), txt, font=f, fill=tuple(color) + (255,)); return img


def plate(txt, f, fg, bg, padx=34, pady=14, r=14):
    t = text_img(txt, f, fg); out = rounded((t.width + padx * 2, t.height + pady * 2), bg, r)
    out.alpha_composite(t, (padx, pady)); return out


def paste_c(base, img, cx, cy):
    base.paste(img, (int(cx - img.width / 2), int(cy - img.height / 2)), img)


def card_from(src, box, width, border=14):
    """Zone `box` (référence 1920x1080) de la capture, dans un cadre papier de `width` px de large."""
    k = src.width / 1920.0
    crop = src.crop(tuple(int(v * k) for v in box)); h = int(crop.height * width / crop.width)
    crop = crop.resize((width, h), Image.LANCZOS)
    out = Image.new("RGBA", (width + border * 2, h + border * 2), PAPER + (255,)); out.paste(crop, (border, border)); return out


def logo(size=600):
    """Panneau « sens giratoire » : rond bleu, trois flèches blanches dans le sens inverse des aiguilles."""
    S = size * 3; im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse((0, 0, S - 1, S - 1), fill=(255, 255, 255, 255)); m = S * 0.035
    d.ellipse((m, m, S - 1 - m, S - 1 - m), fill=BLUE + (255,))
    c = S / 2; R = S * 0.27; w = int(S * 0.062)
    for k in range(3):
        a_end = 90 + 120 * k; a_start = a_end + 75
        d.arc((c - R, c - R, c + R, c + R), a_end, a_start, fill=(255, 255, 255, 255), width=w)
        ang = math.radians(a_end); px, py = c + R * math.cos(ang), c + R * math.sin(ang)
        tx, ty = math.sin(ang), -math.cos(ang); nx, ny = math.cos(ang), math.sin(ang); L, B = S * 0.085, S * 0.075
        d.polygon([(px + tx * L, py + ty * L), (px + nx * B, py + ny * B), (px - nx * B, py - ny * B)], fill=(255, 255, 255, 255))
    return im.resize((size, size), Image.LANCZOS)
