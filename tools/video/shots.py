"""Les types de plans d'une vidéo. Chaque fonction renvoie une image 1080x1920 pour l'instant `lt` d'un plan de durée `d`."""
import os
from vidlib import *


def _path(spec, base):
    p = spec["src"]; return p if os.path.isabs(p) else os.path.join(base, p)


def _zoom(spec, lt, d, default=(1.0, 1.1)):
    z = spec.get("zoom", default)
    z0, z1 = (z[0], z[1]) if isinstance(z, (list, tuple)) else (z, z)
    return lerp(z0, z1, ease_io(lt / d))


def shot_still(spec, lt, d, base):
    cx, cy = spec.get("focus", [960, 540]); return kb(load(_path(spec, base)), cx, cy, _zoom(spec, lt, d))


_frames = {}
def shot_clip(spec, lt, d, base):
    """`src` : dossier d'images 0001.png, 0002.png… (voir capture.sh clip). Les ~10 premières images, où la caméra n'est pas encore calée sur le personnage, sont sautées."""
    folder = _path(spec, base)
    if folder not in _frames: _frames[folder] = len([f for f in os.listdir(folder) if f.endswith(".png")])
    i = int(spec.get("start", 10) + lt * FPS * spec.get("speed", 1.0)); i = max(0, min(_frames[folder] - 1, i))
    cx, cy = spec.get("focus", [960, 520])   # le personnage est au centre de l'image (≈ 960, 540)
    return kb(load(os.path.join(folder, "%04d.png" % (i + 1))), cx, cy, _zoom(spec, lt, d, (1.0, 1.1)))


def shot_framed(spec, lt, d, base):
    src = load(_path(spec, base)); bg = blurbg(src, _path(spec, base))
    c = card_from(src, spec.get("box", [0, 0, 1920, 1080]), spec.get("width", 1000))
    s = _zoom(spec, lt, d, (1.0, 1.04)); c = c.resize((int(c.width * s), int(c.height * s)), Image.BILINEAR)
    paste_c(bg, c, 540, spec.get("y", 800)); return bg


def shot_card(spec, lt, d, base):
    """Plan sans capture : un fond uni, un titre et quelques lignes (pour ce qui ne se voit pas : outils, tests, règles…)."""
    col = COLORS.get(spec.get("color", "bleu"), BLUE); dark = col in (BLUE, RED, INK, ROOF, GREEN)
    fg = PAPER if dark else INK
    img = Image.new("RGB", (W, H), col)
    head = spec.get("heading", ""); f = font("barlow", 170)
    while f.size > 70 and ImageDraw.Draw(Image.new("L", (1, 1))).textlength(head, font=f) > 940: f = font("barlow", f.size - 10)
    y = 640
    if spec.get("logo"):
        paste_c(img, logo(420), 540, 420); y = 800
    h = text_img(head, f, fg); paste_c(img, h, 540, y)
    for k, ln in enumerate(spec.get("lines", [])):
        t = text_img(ln, font("barlow", 70), fg); paste_c(img, t, 540, y + 150 + k * 95)
    return img


SHOTS = {"still": shot_still, "clip": shot_clip, "framed": shot_framed, "card": shot_card}


# ---------------------------------------------------------------- textes superposés
def label(img, text, y=330):
    """Bandeau du haut : « TITRE » ou « TITRE|sous-titre ». Un seul à la fois, loin des sous-titres."""
    lines = text.split("|"); parts = [text_img(lines[0], font("barlow", 120), INK)]
    if len(lines) > 1: parts.append(text_img(lines[1], font("barlow", 66), INK))
    w = max(p.width for p in parts) + 90; h = sum(p.height for p in parts) + 40 + 10 * (len(parts) - 1)
    pl = rounded((w, h), PAPER, 16); yy = 20
    for p in parts: pl.alpha_composite(p, ((w - p.width) // 2, yy)); yy += p.height + 10
    img.paste(pl, (int((W - w) / 2), int(y - h / 2)), pl)


def _tokens(text):
    """« Les objectifs *collés* à l'écran » → [(mot, surligné)]."""
    out = []; hl = False
    for w in text.split():
        start = w.startswith("*"); end = w.endswith("*") and len(w) > 1
        out.append((w.strip("*"), hl or start))
        if start and not end: hl = True
        if end: hl = False
    return out


def caption(img, text, y=1380):
    """Sous-titre : étiquette noire, texte blanc, mots entre *étoiles* surlignés en jaune. Jusqu'à 2 lignes."""
    toks = _tokens(text); size = 84; d = ImageDraw.Draw(Image.new("L", (1, 1)))
    while True:
        f = font("barlow", size); sp = d.textlength(" ", font=f); lines = [[]]; wid = [0.0]
        for w, hl in toks:
            ww = d.textlength(w, font=f)
            if lines[-1] and wid[-1] + sp + ww > 900: lines.append([]); wid.append(0.0)
            wid[-1] += (sp if lines[-1] else 0) + ww; lines[-1].append((w, hl, ww))
        if len(lines) <= 2 or size <= 56: break
        size -= 6
    lh = int(size * 1.25); ph = lh * len(lines) + 50; pw = int(max(wid) + 90)
    pl = rounded((pw, ph), DYMO, 20); dd = ImageDraw.Draw(pl)
    for r, ln in enumerate(lines):
        x = (pw - wid[r]) / 2 + 45 - 45; yy = 25 + lh * r + lh / 2
        x = (pw - wid[r]) / 2
        for w, hl, ww in ln:
            if hl: dd.rounded_rectangle((x - 10, yy - lh / 2 + 6, x + ww + 10, yy + lh / 2 - 2), 10, fill=YELLOW + (255,))
            dd.text((x, yy + 3), w, font=f, fill=(INK if hl else PAPER) + (255,), anchor="lm"); x += ww + sp
    img.paste(pl, (int((W - pw) / 2), int(y - ph / 2)), pl)


def title_overlay(img, day, title):
    l1 = plate("JOUR %d" % day, font("barlow", 200), PAPER, RED, 60, 4, 18)
    l2 = plate("POUR DÉVELOPPER UN JEU", font("barlow", 70), PAPER, INK, 36, 8, 14)
    txt = "aujourd'hui : " + title; size = 56; d = ImageDraw.Draw(Image.new("L", (1, 1)))
    while size > 36 and d.textlength(txt, font=font("barlow", size)) > 900: size -= 4
    l3 = plate(txt, font("barlow", size), INK, YELLOW, 30, 6, 12)
    for pl, y in ((l1, 290), (l2, 470), (l3, 570)): paste_c(img, pl, 540, y)
