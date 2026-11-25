"""Montage de la vidéo 1. Usage : build.py still 1.5 12 30 | build.py full"""
import sys, math, subprocess, os
import numpy as np
from lib import *

# ---------------------------------------------------------------- positions des personnages (référence 1920x1080, planche « rôles »)
CH = {"maire": (700, 560), "adjointe": (878, 560), "secretaire": (1042, 560), "agent": (1208, 565)}
HEAD = {"maire": (700, 530), "adjointe": (878, 532), "secretaire": (1045, 525), "agent": (1210, 535)}
LABEL = {"maire": ("LE MAIRE", "signe"), "adjointe": ("L'ADJOINTE", "reçoit les habitants"),
         "secretaire": ("LA SECRÉTAIRE", "garde le tampon"), "agent": ("L'AGENT", "conduit les engins")}

SFX = []  # (temps, type)
STAMP_T = START[9] + DUR[9] + 0.1


def hold(i): return START[i], START[i] + DUR[i] + GAP


# ================================================================= PLAN : une liste de plans (début, fin, fonction)
SHOTS = []


def shot(a, b, fn, sfx="whoosh"):
    SHOTS.append((a, b, fn))
    if sfx: SFX.append((a, sfx))


def corner_tag(img):
    p = plate("JOUR 1 · JEU EN DÉVELOPPEMENT", font("mono", 30), PAPER, INK, 26, 10, 10)
    img.paste(p, (46, 92), p)


def paper_vignette(img):
    return img


# ---------- beat 0 : le carrefour
def s0(t, lt, a, b):
    i = 10 + int(lt * FPS)
    src = clip_frame("c1", i)
    z = lerp(1.0, 1.18, ease_io(lt / (b - a)))
    img, _, _ = kb(src, 960, 520, z * (1 + 0.05 * max(0, 1 - lt / 0.3)))
    # « 20 min » : un panneau qui tombe
    t0 = T(0, "vingt")
    if t >= t0:
        p = plate("20 MIN", font("barlow", 150), PAPER, RED, 50, 6, 16)
        x = t - t0
        place(img, p, 540, lerp(520, 430, ease_out(x / 0.25)), scale=pop(t, t0, 0.3), rot=-6)
        SFX_once("stamp", t0)
    return img


# ---------- beat 1 : se présenter aux municipales
def s1(t, lt, a, b):
    src = clip_frame("c2", 10 + int(lt * FPS * 0.9))
    z = lerp(1.1, 1.25, ease_io(lt / (b - a)))
    img, _, _ = kb(src, 960, 520, z * (1 + 0.05 * max(0, 1 - lt / 0.3)))
    p = plate("15 mars 2026 · municipales", font("barlow", 64), PAPER, INK, 34, 10, 14)
    place(img, p, 540, 330, scale=pop(t, T(1, "municipales") - 0.3, 0.3), rot=3)
    return img


# ---------- beat 2 : logo + menu
def s2a(t, lt, a, b):
    img = Image.new("RGB", (W, H), BLUE)
    g = logo(620)
    sc = back(lt / 0.35)
    place(img, g, 540, 700, scale=sc, with_shadow=False)
    ttl = text_img("LE ROND-POINT", font("barlow", 170), PAPER)
    place(img, ttl, 540, 1130, scale=pop(lt, 0.18, 0.3), with_shadow=False)
    return img


def s2b(t, lt, a, b):
    src = load("menu.png")
    bg = blurbg(src, "menu")
    z = lerp(1.0, 1.1, lt / (b - a))
    c = card_from(src, (600, 230, 1320, 850), 960)
    place(bg, c, 540, 800, scale=z * pop(lt, 0, 0.3), rot=-1.5)
    corner_tag(bg)
    return bg


# ---------- beat 3 : coop de 2 à 4, ou solo
def s3(t, lt, a, b):
    src = load("roles4k.png"); k = src.width / 1920
    bg = blurbg(src, "roles")
    t_deux, t_quatre, t_solo = T(3, "deux"), T(3, "quatre"), T(3, "solo")
    names = ["maire", "adjointe", "secretaire", "agent"]
    xs = [-1.5, -0.5, 0.5, 1.5]
    for n, (nm, xx) in enumerate(zip(names, xs)):
        t0 = [t_deux - 0.15, t_deux + 0.1, t_quatre - 0.2, t_quatre + 0.05][n]
        cx, cy = HEAD[nm]
        crop = src.crop(tuple(int(v * k) for v in (cx - 95, cy - 95, cx + 95, cy + 95))).resize((230, 230), Image.LANCZOS)
        fr = Image.new("RGBA", (262, 262), PLAYER_COLORS[n] + (255,)); fr.paste(crop, (16, 16))
        label = text_img("J%d" % (n + 1), font("barlow", 70), PAPER)
        x = 540 + xx * 252
        if t >= t_solo - 0.05 and n > 0:  # solo : les autres s'effacent
            sc = max(0.0, 1 - (t - t_solo) / 0.2) * 0.9
        elif t >= t_solo - 0.05 and n == 0:
            sc = lerp(1.0, 1.5, ease_out((t - t_solo) / 0.3))
            x = lerp(x, 540, ease_out((t - t_solo) / 0.3))
        else:
            sc = pop(t, t0, 0.3)
        if sc > 0:
            place(bg, fr, x, 760 if True else 0, scale=sc, rot=[-4, 3, -2, 4][n])
            place(bg, label, x, 760 + 190 * sc, scale=sc, with_shadow=False)
    if t >= t_solo - 0.05:
        p = plate("SOLO", font("barlow", 120), INK, YELLOW, 40, 4, 14)
        place(bg, p, 540, 1020, scale=pop(t, t_solo, 0.3), rot=2)
    else:
        n = "COOP · 2 À 4" if t >= t_deux - 0.1 else "COOP"
        p = plate(n, font("barlow", 120), PAPER, ROOF, 40, 4, 14)
        place(bg, p, 540, 1020 if t >= t_deux - 0.1 else 760, scale=pop(t, 0.05, 0.3), rot=-2)
    corner_tag(bg)
    return bg


# ---------- beat 4 : les rôles
def s4_wide(t, lt, a, b):
    src = load("roles4k.png")
    bg = blurbg(src, "roles")
    c = card_from(src, (380, 120, 1540, 780), 1000)
    place(bg, c, 540, 800, scale=lerp(1.0, 1.06, lt / (b - a)) * pop(lt, 0, 0.25), rot=-1)
    p = plate("4 RÔLES", font("barlow", 130), PAPER, ROOF, 44, 4, 16)
    place(bg, p, 540, 1120, scale=pop(lt, 0.15, 0.3), rot=-2)
    corner_tag(bg)
    return bg


def s4_char(nm):
    def f(t, lt, a, b):
        src = load("roles4k.png")
        cx, cy = CH[nm]
        img, m, s = kb(src, cx, cy + 60, lerp(2.0, 2.25, lt / (b - a)) * (1 + 0.05 * max(0, 1 - lt / 0.25)))
        bold = plate(LABEL[nm][0], font("barlow", 120), PAPER, INK, 40, 6, 14)
        sub = plate(LABEL[nm][1], font("barlow", 78), INK, YELLOW, 30, 4, 12)
        sc = pop(lt, 0.05, 0.28)
        place(img, bold, 540, 360, scale=sc, rot=-2)
        place(img, sub, 540, 500, scale=pop(lt, 0.15, 0.28), rot=1.5)
        return img
    return f


# ---------- beat 5 : se passer les dossiers
def arc_pos(p0, p1, x, lift=260):
    px = lerp(p0[0], p1[0], x); py = lerp(p0[1], p1[1], x) - math.sin(math.pi * x) * lift
    return px, py


def s5(t, lt, a, b):
    src = load("roles4k.png")
    bg = blurbg(src, "roles")
    c = card_from(src, (380, 120, 1540, 780), 1000)
    place(bg, c, 540, 800, scale=1.0, rot=-1)
    # position écran des têtes : carte 1000 px de large pour 1160 px source
    k = 1000 / 1160.0
    def scr(nm):
        return (540 - 500 + 14 + (HEAD[nm][0] - 380) * k, 800 - (c.height / 2) + 14 + (HEAD[nm][1] - 120) * k)
    order = ["maire", "secretaire", "agent", "adjointe", "maire"]
    t0 = START[5] + 0.45
    seg = (DUR[5] - 0.7) / 4
    for j in range(len(order) - 1):
        x = (t - (t0 + j * seg)) / seg
        if 0 <= x <= 1:
            px, py = arc_pos(scr(order[j]), scr(order[j + 1]), x, 200)
            f = folder_img(FOLDERS[j % 5], 150, 105)
            place(bg, f, px, py - 60, scale=1.0, rot=lerp(-18, 18, x))
    # petit compteur "tout le monde"
    p = plate("TOUT LE MONDE", font("barlow", 96), PAPER, ROOF, 36, 4, 12)
    place(bg, p, 540, 1130, scale=pop(t, T(5, "tout", 1) - 0.1, 0.3), rot=-2)
    corner_tag(bg)
    return bg


# ---------- beat 6 : la pile qui tombe
def s6(t, lt, a, b):
    src = load("roles4k.png")
    nm = "adjointe"
    cx, cy = CH[nm]
    img, m, s = kb(src, cx, cy - 40, 2.0)
    hx, hy = m(HEAD[nm][0], HEAD[nm][1] - 62)
    t_fall = T(6, "virage") + 0.05
    n_fold = 1 + int(lt / 0.17)
    n_fold = min(n_fold, 8)
    for j in range(n_fold):
        t_in = j * 0.17
        drop = ease_out((lt - t_in) / 0.12)
        wob = 0.0 if lt >= (t_fall - a) else math.sin(lt * 9 + j) * (3 + 1.2 * j) * min(1, lt / 1.2) * (j / 4)
        off = lerp(-280, 0, drop)
        f = folder_img(FOLDERS[j % 5], 250, 160)
        yy = hy - 18 - j * 46 + off
        xx = hx + wob * (j + 1) * 1.1
        if t >= t_fall:
            q = t - t_fall
            xx += (j - 3.5) * 150 * q * 2.2 + (j % 3 - 1) * 60 * q
            yy += (q * 900 * q) - 400 * q * (1 - j / 10) * 0.5
            rot = (j - 3.5) * 220 * q
        else:
            rot = wob * 0.6
        place(img, f, xx, yy, rot=rot)
    return img


# ---------- beat 7 : pas d'écran de défaite → lettre de retour
def s7(t, lt, a, b):
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    # chemise rouge (« lettres de retour ») derrière
    folder = folder_img(RED, 900, 640)
    place(img, folder, 540, 760, scale=1.0, rot=-3)
    # Game over barré
    t_go = 0.0
    g = text_img("GAME OVER", font("barlow", 230), INK)
    place(img, g, 540, 360, scale=pop(lt, 0.0, 0.25) * (1 - 0.3 * ease_io((lt - 0.8) / 0.3)), with_shadow=False, alpha=1 - 0.55 * ease_io((lt - 0.8) / 0.3))
    x = ease_out((lt - 0.3) / 0.2)
    if x > 0:
        d.line((130, 360, 130 + 820 * x, 360), fill=RED, width=22)
    # lettre
    sheet = Image.new("RGBA", (760, 700), PAPER + (255,)); sd = ImageDraw.Draw(sheet)
    lines = ["Madame, Monsieur,", "", "Votre dossier est incomplet.", "Il manque : le dossier."]
    f = font("elite", 46)
    tt = max(0, lt - 0.7)
    nchar = int(tt * 48)
    y = 60
    for ln in lines:
        sd.text((50, y), ln[:nchar], font=f, fill=INK + (255,)); nchar -= len(ln); y += 78
    sy = lerp(2300, 940, ease_out((lt - 0.35) / 0.35))
    place(img, sheet, 540, sy, scale=1.0, rot=2.5)
    ts = T(7, "revient")
    if t >= ts:
        st = Image.new("RGBA", (860, 190), (0, 0, 0, 0)); sd2 = ImageDraw.Draw(st)
        sd2.rounded_rectangle((4, 4, 855, 185), 18, outline=RED + (255,), width=12)
        sd2.text((430, 96), "RETOUR À L'ENVOYEUR", font=font("barlow", 98), fill=RED + (255,), anchor="mm")
        k = 1 + 1.2 * max(0, 1 - (t - ts) / 0.12)
        place(img, st, 540, 1215, scale=k * min(1, (t - ts) / 0.05 + 0.01), rot=-9, with_shadow=False, alpha=0.93)
        SFX_once("stamp", ts)
    corner_tag(img)
    return img


# ---------- beat 8 : « C'est vrai ? »
def s8(t, lt, a, b):
    src = load("travaux.png")
    bg = blurbg(src, "travaux")
    card = Image.new("RGBA", (900, 820), PAPER + (255,)); d = ImageDraw.Draw(card)
    d.rectangle((0, 0, 899, 110), fill=(0xf1, 0xdc, 0xa7, 255))
    d.text((40, 56), "C'EST VRAI ?", font=font("mono", 50), fill=INK + (255,), anchor="lm")
    f = font("elite", 50)
    txt = ["Les agents salariés d'une", "commune ne peuvent pas être", "élus au conseil municipal", "de cette commune."]
    t_txt = T(9, "employé") - 0.1
    nchar = int(max(0, t - t_txt) * 48)
    y = 170
    for ln in txt:
        d.text((50, y), ln[:max(0, nchar)], font=f, fill=INK + (255,)); nchar -= len(ln); y += 78
    t_src = T(9, "propre") - 0.1
    if t >= t_src:
        d.text((50, 700), "Source : Code électoral, art. L231", font=font("mono", 38), fill=(0x55, 0x4a, 0x3c, 255))
    sc = pop(lt, 0.0, 0.3)
    place(bg, card, 540, 820, scale=sc, rot=-2)
    t_v = STAMP_T
    if t >= t_v:
        st = Image.new("RGBA", (520, 230), (0, 0, 0, 0)); sd = ImageDraw.Draw(st)
        sd.rounded_rectangle((4, 4, 515, 225), 22, outline=GREEN + (255,), width=16)
        sd.text((260, 120), "VRAI", font=font("barlow", 200), fill=GREEN + (255,), anchor="mm")
        k = 1 + 1.4 * max(0, 1 - (t - t_v) / 0.12)
        place(bg, st, 700, 1195, scale=k, rot=-12, with_shadow=False, alpha=0.95)
        SFX_once("stamp", t_v)
    corner_tag(bg)
    return bg


# ---------- beat 9 : le style
def s9_a(t, lt, a, b):
    src = load("travaux.png")
    img, _, _ = kb(src, 900 + lt * 25, 520, lerp(1.0, 1.25, lt / (b - a)))
    return img


def s9_b(t, lt, a, b):
    src = load("roles4k.png")
    img, _, _ = kb(src, 1208, 590, lerp(2.4, 2.9, lt / (b - a)))
    return img


def s9_c(t, lt, a, b):
    src = load("expr4k.png")
    img, _, _ = kb(src, 880 + lt * 35, 560, lerp(2.2, 2.5, lt / (b - a)))
    return img


def s9_d(t, lt, a, b):
    src = load("reception.png")
    img, _, _ = kb(src, 960, 560, lerp(1.0, 1.12, lt / (b - a)))
    cols = [(0xe9, 0xdf, 0xcf), (0x9c, 0xc2, 0x7e), (0xc8, 0x55, 0x3d), (0x2d, 0x55, 0xa5), (0xf2, 0xc2, 0x30), (0x9c, 0x6b, 0x45)]
    for j, c in enumerate(cols):
        sq = Image.new("RGBA", (130, 130), c + (255,))
        place(img, sq, 540 + (j - 2.5) * 150, 330, scale=pop(lt, j * 0.07, 0.3), rot=(j % 2 * 2 - 1) * 3)
    return img


# ---------- beat 10 : l'interface
def ui_card(box, name, sub, rot, wide):
    def f(t, lt, a, b):
        src = load("ui4k.png")
        bg = blurbg(src, "ui")
        c = card_from(src, box, wide)
        sc = lerp(1.0, 1.05, lt / (b - a)) * pop(lt, 0, 0.28)
        place(bg, c, 540, 740, scale=sc, rot=rot)
        p = plate(name, font("barlow", 100), PAPER, INK, 36, 4, 12)
        place(bg, p, 540, 1215, scale=pop(lt, 0.1, 0.28), rot=-rot)
        corner_tag(bg)
        return bg
    return f


# ---------- beat 11 : à demain
def s11(t, lt, a, b):
    img = Image.new("RGB", (W, H), BLUE)
    g = logo(520)
    place(img, g, 540, 700, scale=back(lt / 0.3), with_shadow=False)
    ttl = text_img("À DEMAIN", font("barlow", 190), PAPER)
    place(img, ttl, 540, 1080, scale=pop(lt, 0.15, 0.3), with_shadow=False)
    return img


_once = set()
def SFX_once(kind, t0):
    pass


# ================================================================= assemblage du plan
def ui_wide(t, lt, a, b):
    src = load("ui4k.png")
    bg = blurbg(src, "ui")
    c = card_from(src, (0, 0, 1920, 1080), 1000)
    place(bg, c, 540, 800, scale=lerp(1.0, 1.05, lt / (b - a)) * pop(lt, 0, 0.28), rot=-1)
    corner_tag(bg)
    return bg


def plan():
    SHOTS.clear(); SFX.clear()
    shot(0, START[1], s0, None)
    shot(START[1], START[2], s1)
    shot(START[2], START[2] + 0.95, s2a)
    shot(START[2] + 0.95, START[3], s2b)
    shot(START[3], START[4], s3)
    # rôles : « Quatre rôles » (plan large), puis un plan par personnage, chacun le temps de sa phrase
    shot(START[4], START[5], s4_wide)
    for k, nm in zip(range(5, 9), ["maire", "secretaire", "agent", "adjointe"]):
        shot(START[k], START[k + 1], s4_char(nm))
    shot(START[9], START[10], s8)
    t_cub, t_pe, t_con = T(10, "cubes"), T(10, "peinture"), T(10, "contours")
    shot(START[10], t_cub - 0.1, s9_a)
    shot(t_cub - 0.1, t_pe - 0.1, s9_b)
    shot(t_pe - 0.1, t_con - 0.1, s9_c)
    shot(t_con - 0.1, START[11], s9_d)
    shot(START[11], START[12], ui_wide)
    shot(START[12], START[13], ui_card((1480, 25, 1880, 245), "LE POST-IT : les objectifs", "", -2.5, 960))
    shot(START[13], START[14], ui_card((25, 20, 300, 300), "L'ÉPHÉMÉRIDE : la date", "", 2.5, 700))
    shot(START[14], START[15], ui_card((1480, 415, 1880, 720), "LA FICHE : budget, popularité", "", -2, 960))
    shot(START[15], TOTAL + 1, s11)
    SHOTS[0] = (0, START[1], s0)
    SFX.append((T(0, "vingt"), "stamp")); SFX.append((STAMP_T, "stamp"))
    return SHOTS


def title_overlay(img, t):
    """Titre de la série, affiché dans les premières secondes."""
    T_END = 3.9
    if t > T_END + 0.3: return
    fade = 1.0 if t < T_END else max(0.0, 1 - (t - T_END) / 0.3)
    l1 = plate("JOUR 1", font("barlow", 260), PAPER, RED, 60, 6, 22)
    l2 = plate("POUR DÉVELOPPER UN JEU", font("barlow", 92), PAPER, INK, 40, 10, 16)
    l3 = plate("aujourd'hui : les règles et le visuel", font("barlow", 74), INK, YELLOW, 34, 8, 14)
    place(img, l1, 540, 330, scale=pop(t, 0.1, 0.35), rot=-2, alpha=fade)
    place(img, l2, 540, 560, scale=pop(t, 0.3, 0.3), rot=1, alpha=fade)
    place(img, l3, 540, 690, scale=pop(t, 0.5, 0.3), rot=-1, alpha=fade)


def render(t):
    for a, b, fn in SHOTS:
        if a <= t < b: break
    else:
        a, b, fn = SHOTS[-1]
    img = fn(t, t - a, a, b)
    title_overlay(img, t)
    if True:
        if fn not in (s2a, s11):
            caption(img, t)
        else:
            caption(img, t, y=1500)
    return img


# ================================================================= audio
SR = 44100


def audio():
    out = np.zeros(int(TOTAL * SR) + SR)
    voice = np.zeros_like(out)
    import wave
    for i, st in enumerate(START):
        w = wave.open(os.path.join(HERE, "voix_g3", "%02d_t.wav" % i))
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768
        s = int(st * SR); voice[s:s + len(x)] += x
    voice *= 0.9
    # musique : valse-musette simple en 4/4 (basse + accords), très discrète
    bpm = 112; beat = 60 / bpm
    prog = [(130.81, [261.63, 329.63, 392.0]), (98.0, [246.94, 293.66, 392.0]), (110.0, [261.63, 329.63, 440.0]), (87.31, [261.63, 349.23, 440.0])]
    mus = np.zeros_like(out)
    n_beats = int(TOTAL / beat) + 2
    for k in range(n_beats):
        root, chord = prog[(k // 4) % 4]
        st = int(k * beat * SR)
        dur = int(beat * 0.9 * SR)
        tt = np.arange(dur) / SR
        env = np.exp(-tt * 7)
        if k % 2 == 0:
            f0 = root * (1.5 if (k // 2) % 2 else 1.0)
            sig = (np.sign(np.sin(2 * np.pi * f0 * tt)) * 0.3 + np.sin(2 * np.pi * f0 * tt) * 0.7) * env * 0.9
        else:
            sig = sum(np.sin(2 * np.pi * f * tt + 0.4 * np.sin(2 * np.pi * 5.5 * tt)) + 0.5 * np.sin(2 * np.pi * 2 * f * tt) for f in chord) * np.exp(-tt * 9) * 0.28
        mus[st:st + dur] += sig[:max(0, min(dur, len(mus) - st))]
    # filtre passe-bas doux
    from numpy.fft import rfft, irfft
    sp = rfft(mus); fr = np.fft.rfftfreq(len(mus), 1 / SR); sp[fr > 3200] *= 0.2; mus = irfft(sp, len(mus))
    mus /= np.max(np.abs(mus)) + 1e-9
    # ducking sous la voix
    env = np.abs(voice); k = int(0.12 * SR)
    env = np.convolve(env, np.ones(k) / k, mode="same"); env = np.clip(env * 12, 0, 1)
    env = np.convolve(env, np.ones(int(0.15 * SR)) / int(0.15 * SR), mode="same")
    gain = 0.22 - 0.14 * env
    fade = np.minimum(1, np.arange(len(mus)) / (0.4 * SR)) * np.minimum(1, np.maximum(0, (TOTAL - np.arange(len(mus)) / SR)) / 1.0)
    mus = mus * gain * fade
    # bruitages
    rng = np.random.default_rng(3)
    sfx = np.zeros_like(out)
    for t0, kind in SFX:
        s = int(t0 * SR)
        if kind == "whoosh":
            n = int(0.28 * SR); tt = np.arange(n) / SR
            nz = rng.standard_normal(n); env = np.sin(np.pi * tt / 0.28) ** 2
            sp = rfft(nz); fr = np.fft.rfftfreq(n, 1 / SR); sp[(fr < 500) | (fr > 4500)] *= 0.1
            x = irfft(sp, n) * env; x /= np.max(np.abs(x)) + 1e-9; x *= 0.18
        elif kind == "stamp":
            n = int(0.35 * SR); tt = np.arange(n) / SR
            x = np.sin(2 * np.pi * (95 - 40 * tt) * tt) * np.exp(-tt * 14) * 0.9 + rng.standard_normal(n) * np.exp(-tt * 60) * 0.35
            x *= 0.7
        else:
            continue
        sfx[s:s + len(x)] += x[:max(0, len(sfx) - s)]
    mix = voice + mus + sfx
    mix = np.tanh(mix * 1.1) * 0.95
    pcm = (mix[:int(TOTAL * SR)] * 32767).astype(np.int16)
    import wave as w2
    p = os.path.join(HERE, "mix.wav")
    with w2.open(p, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes(pcm.tobytes())
    return p


def main():
    plan()
    mode = sys.argv[1]
    if mode == "still":
        for tt in sys.argv[2:]:
            tt = float(tt); render(tt).save(os.path.join(HERE, "check_%05.2f.png" % tt))
        return
    wav = audio()
    out = os.path.join(HERE, "..", "2026-11-25", "video-1.mp4")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    n = int(TOTAL * FPS)
    cmd = ["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
           "-i", wav, "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
           "-af", "loudnorm=I=-14:TP=-1.5:LRA=9", "-shortest", "-movflags", "+faststart", out]
    p = subprocess.Popen(cmd, stdin=subprocess.PIPE)
    for i in range(n):
        p.stdin.write(render(i / FPS).tobytes())
        if i % 150 == 0: print(i, "/", n, flush=True)
    p.stdin.close(); p.wait(); print("ok", out)


if __name__ == "__main__":
    main()
