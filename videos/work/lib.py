"""Outils communs du montage : polices, animations, recadrages, sous-titres."""
import json, math, os, re
from functools import lru_cache
from PIL import Image, ImageDraw, ImageFont, ImageFilter

W, H, FPS = 1080, 1920, 30
HERE = os.path.dirname(os.path.abspath(__file__))
RAW = os.path.join(HERE, "raw")
FONTS = "/home/user/le-rond-point/assets/fonts/"

# Palette du jeu (scripts/core/palette.gd)
BG = (0xe9, 0xdf, 0xcf); PAPER = (0xfb, 0xf8, 0xf0); INK = (0x2a, 0x21, 0x18)
BLUE = (0x2d, 0x55, 0xa5); RED = (0xd8, 0x45, 0x3a); ORANGE = (0xf0, 0x8a, 0x24)
YELLOW = (0xf2, 0xc2, 0x30); ROOF = (0xc8, 0x55, 0x3d); GREEN = (0x3f, 0x8a, 0x4f)
FOLDERS = [(0xf1, 0xdc, 0xa7), (0xf4, 0xb8, 0xb0), (0xa9, 0xc7, 0xea), (0xb9, 0xde, 0xa6), (0xf3, 0xe2, 0x8a)]
PLAYER_COLORS = [(0x2d, 0x55, 0xa5), (0xc8, 0x55, 0x3d), (0x3f, 0x8a, 0x4f), (0xe0, 0xa5, 0x26)]


@lru_cache(None)
def font(name, size):
    f = {"barlow": "BarlowCondensed-Bold.ttf", "elite": "SpecialElite-Regular.ttf",
         "mono": "IBMPlexMono-SemiBold.ttf", "caveat": "Caveat-Variable.ttf",
         "archivo": "Archivo-Variable.ttf"}[name]
    return ImageFont.truetype(FONTS + f, size)


# ------------------------------------------------------------ animations
def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def ease_out(x): x = clamp(x); return 1 - (1 - x) ** 3
def ease_io(x): x = clamp(x); return 3 * x * x - 2 * x ** 3
def back(x, s=1.9):
    x = clamp(x); return 1 + (s + 1) * (x - 1) ** 3 + s * (x - 1) ** 2
def pop(t, t0, d=0.28):
    """0 avant t0, puis 0→1 avec un petit dépassement."""
    return 0.0 if t < t0 else back((t - t0) / d)
def lerp(a, b, x): return a + (b - a) * x


# ------------------------------------------------------------ images
_img = {}
def load(name):
    if name not in _img:
        _img[name] = Image.open(os.path.join(RAW, name)).convert("RGB")
    return _img[name]


_clip = {}
def clip_frame(name, i):
    d = os.path.join(RAW, name)
    n = len([f for f in os.listdir(d) if f.endswith(".png")])
    i = max(0, min(n - 1, i))
    key = (name, i)
    if key not in _clip:
        if len(_clip) > 40: _clip.clear()
        _clip[key] = Image.open(os.path.join(d, "%04d.png" % (i + 1))).convert("RGB")
    return _clip[key]


def kb(src, cx, cy, zoom):
    """Recadre `src` (référence 1920x1080) en 1080x1920 centré sur (cx,cy). Renvoie (image, fonction source→écran)."""
    k = src.width / 1920.0
    ch = 1080 * k / zoom; cw = ch * 9 / 16
    x0 = clamp(cx * k - cw / 2, 0, src.width - cw); y0 = clamp(cy * k - ch / 2, 0, src.height - ch)
    img = src.resize((W, H), Image.BILINEAR, box=(x0, y0, x0 + cw, y0 + ch))
    s = W / cw
    return img, (lambda x, y: ((x * k - x0) * s, (y * k - y0) * s)), s / k


_blur = {}
def blurbg(src, key, dark=0.55, cx=960):
    if key not in _blur:
        img, _, _ = kb(src, cx, 540, 1.0)
        small = img.resize((W // 6, H // 6), Image.BILINEAR).filter(ImageFilter.GaussianBlur(7))
        img = small.resize((W, H), Image.BILINEAR)
        _blur[key] = Image.eval(img, lambda v: int(v * dark))
    return _blur[key].copy()


def rounded(size, color, r):
    m = Image.new("L", size, 0); ImageDraw.Draw(m).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), r, fill=255)
    out = Image.new("RGBA", size, color + (255,)); out.putalpha(m); return out


def shadow(img, off=(0, 14), blur=18, op=0.45):
    pad = blur * 3
    sh = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
    a = img.getchannel("A").point(lambda v: int(v * op))
    sh.paste((20, 14, 8, 255), (pad, pad), a)
    sh = sh.filter(ImageFilter.GaussianBlur(blur))
    sh.alpha_composite(img, (pad, pad))
    return sh, pad


def place(base, img, cx, cy, scale=1.0, rot=0.0, with_shadow=True, alpha=1.0):
    """Colle `img` (RGBA) centré en (cx,cy), avec échelle/rotation/ombre douce. Modifie `base` (RGB)."""
    if scale <= 0.02 or alpha <= 0: return
    if with_shadow: img, _ = shadow(img)
    if scale != 1.0:
        img = img.resize((max(1, int(img.width * scale)), max(1, int(img.height * scale))), Image.BILINEAR)
    if rot: img = img.rotate(rot, resample=Image.BICUBIC, expand=True)
    if alpha < 1: img.putalpha(img.getchannel("A").point(lambda v: int(v * alpha)))
    base.paste(img, (int(cx - img.width / 2), int(cy - img.height / 2)), img)


def card_from(src, box, width, border=14):
    """Découpe une zone de la capture (référence 1920x1080) et la met dans un cadre papier."""
    k = src.width / 1920.0
    crop = src.crop(tuple(int(v * k) for v in box))
    h = int(crop.height * width / crop.width)
    crop = crop.resize((width, h), Image.LANCZOS)
    out = Image.new("RGBA", (width + border * 2, h + border * 2), PAPER + (255,))
    out.paste(crop, (border, border))
    return out


def text_img(txt, f, color, stroke=0, stroke_color=None):
    d = ImageDraw.Draw(Image.new("L", (1, 1)))
    l, t, r, b = d.textbbox((0, 0), txt, font=f, stroke_width=stroke)
    img = Image.new("RGBA", (r - l + 8, b - t + 8), (0, 0, 0, 0))
    ImageDraw.Draw(img).text((4 - l, 4 - t), txt, font=f, fill=color, stroke_width=stroke, stroke_fill=stroke_color)
    return img


def plate(txt, f, fg, bg, padx=34, pady=14, r=14):
    t = text_img(txt, f, fg)
    out = rounded((t.width + padx * 2, t.height + pady * 2), bg, r)
    out.alpha_composite(t, (padx, pady)); return out


def logo(size=600):
    """Panneau « sens giratoire » : rond bleu, trois flèches blanches dans le sens inverse des aiguilles."""
    S = size * 3
    im = Image.new("RGBA", (S, S), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.ellipse((0, 0, S - 1, S - 1), fill=(255, 255, 255, 255))
    m = S * 0.035
    d.ellipse((m, m, S - 1 - m, S - 1 - m), fill=BLUE + (255,))
    c = S / 2; R = S * 0.27; w = int(S * 0.062)
    for k in range(3):
        a_end = 90 + 120 * k  # PIL : angles dans le sens horaire ; on va vers les angles décroissants (anti-horaire)
        a_start = a_end + 75
        d.arc((c - R, c - R, c + R, c + R), a_end, a_start, fill=(255, 255, 255, 255), width=w)
        ang = math.radians(a_end)
        px, py = c + R * math.cos(ang), c + R * math.sin(ang)
        tx, ty = math.sin(ang), -math.cos(ang)  # direction anti-horaire (angle décroissant)
        nx, ny = math.cos(ang), math.sin(ang)
        L, B = S * 0.085, S * 0.075
        tip = (px + tx * L, py + ty * L)
        d.polygon([tip, (px + nx * B, py + ny * B), (px - nx * B, py - ny * B)], fill=(255, 255, 255, 255))
    return im.resize((size, size), Image.LANCZOS)


def folder_img(color, w=170, h=120):
    """Une chemise : dos, languette, feuille qui dépasse."""
    out = Image.new("RGBA", (w, h + 16), (0, 0, 0, 0)); d = ImageDraw.Draw(out)
    dark = tuple(int(v * 0.82) for v in color)
    d.rounded_rectangle((0, 16, w - 1, h + 15), 8, fill=dark + (255,))
    d.rounded_rectangle((8, 0, 8 + w * 0.38, 26), 6, fill=dark + (255,))
    d.rectangle((14, 10, w - 16, 40), fill=PAPER + (255,))
    d.rounded_rectangle((0, 30, w - 1, h + 15), 8, fill=color + (255,))
    d.line((14, 52, w - 14, 52), fill=tuple(int(v * 0.9) for v in color) + (255,), width=3)
    return out


# ------------------------------------------------------------ chronologie (voix)
SAY = json.load(open(os.path.join(HERE, "script.json")))
SHOW_FIX = {"L deux cent trente et un": "L231"}
GAP = 0.5; LEAD = 0.4
EXTRA = {4: 0.6, 5: 1.0, 6: 1.0, 7: 1.0, 8: 1.2, 9: 0.7, 12: 0.9, 13: 0.9, 14: 0.9}  # respiration ajoutée après une phrase (laisse le temps de voir)
DUR = json.load(open(os.path.join(HERE, "durees.json")))  # durées des phrases (voix détourée)
START = []
_t = LEAD
for d in DUR:
    START.append(_t); _t += d + GAP + EXTRA.get(len(START) - 1, 0)
TOTAL = _t + 0.7


def show_words(i):
    s = SAY[i]
    for a, b in SHOW_FIX.items(): s = s.replace(a, b)
    return s.split()


ALIGN = json.load(open(os.path.join(HERE, "align.json"))) if os.path.exists(os.path.join(HERE, "align.json")) else None


def word_times(i):
    """Début/fin de chaque mot : instants réels (Whisper) s'ils existent, sinon répartition selon la longueur."""
    ws = show_words(i)
    if ALIGN:
        st = [START[i] + a for a, b in ALIGN[i]]
        for k in range(1, len(st)): st[k] = max(st[k], st[k - 1] + 0.02)
        en = [st[k + 1] if k + 1 < len(st) else START[i] + DUR[i] for k in range(len(st))]
        return list(zip(ws, st, en))
    wt = []
    for w in ws:
        x = len(re.sub(r"\W", "", w)) + 1.5
        if w[-1] in ",:": x += 2.5
        if w[-1] in ".": x += 4
        wt.append(x)
    tot = sum(wt); t = START[i]; out = []
    for w, x in zip(ws, wt):
        d = DUR[i] * x / tot
        out.append((w, t, t + d)); t += d
    return out


def T(i, sub, nth=0):
    """Instant où commence le mot contenant `sub` dans la phrase i."""
    n = 0
    for w, a, b in word_times(i):
        if sub.lower() in w.lower():
            if n == nth: return a
            n += 1
    raise KeyError((i, sub))


# ------------------------------------------------------------ sous-titres
def chunks():
    out = []
    for i in range(len(SAY)):
        cur = []
        for w, a, b in word_times(i):
            cur.append((w, a, b))
            full = sum(len(x[0]) for x in cur) + len(cur) - 1
            if len(cur) >= 3 or full >= 20 or w[-1] in ".:,!?":
                out.append(cur); cur = []
        if cur: out.append(cur)
    return out


CHUNKS = chunks()


def caption(base, t, y=1380):
    cur = None
    for k, ch in enumerate(CHUNKS):
        a = ch[0][1]
        b = CHUNKS[k + 1][0][1] if k + 1 < len(CHUNKS) else ch[-1][2] + 0.4
        if a - 0.02 <= t < b: cur = (ch, a); break
    if cur is None: return
    ch, a = cur
    f = font("barlow", 128)
    words = [w.upper().rstrip(".,") if w[-1] in ".," else w.upper() for w, _, _ in ch]
    words = [w.replace("’", "'") for w in words]
    d = ImageDraw.Draw(Image.new("L", (1, 1)))
    sp = 30; ws = [d.textlength(w, font=f) for w in words]
    total = sum(ws) + sp * (len(ws) - 1)
    if total > 920:
        f = font("barlow", int(128 * 920 / total)); ws = [d.textlength(w, font=f) for w in words]
        total = sum(ws) + sp * (len(ws) - 1)
    ph = 190; pw = int(total + 90)
    img = rounded((pw, ph), (0x1c, 0x1a, 0x18), 20)
    dd = ImageDraw.Draw(img)
    x = 45
    for (w, s, e), word, wd in zip(ch, words, ws):
        if s - 0.02 <= t < e + 0.02 or (t >= e and word == words[-1] and False):
            dd.rounded_rectangle((x - 14, 22, x + wd + 14, ph - 22), 12, fill=YELLOW + (255,))
            col = INK
        else:
            col = PAPER
        dd.text((x, ph / 2 + 4), word, font=f, fill=col + (255,), anchor="lm")
        x += wd + sp
    sc = pop(t, a, 0.16) * 0.12 + 0.88 if t - a < 0.16 else 1.0
    place(base, img, W / 2, y, scale=sc, rot=-1.2, with_shadow=True)
