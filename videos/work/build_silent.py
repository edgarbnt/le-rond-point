"""Montage SANS voix, version simple : plans fixes, zoom lent, un seul texte à l'écran à la fois.
Usage : build_silent.py still 1.5 8 20 | build_silent.py full
La voix et les sous-titres s'ajoutent après validation (la durée des plans s'ajustera alors à la voix)."""
import os, sys, subprocess
from lib import *

# (nom, durée en s, fonction)
SCENES = []


def scene(name, dur):
    def deco(fn):
        SCENES.append((name, dur, fn)); return fn
    return deco


def label(img, lines, y=300, color=INK, bg=PAPER):
    """Un seul bandeau de texte, en haut, jamais sur la zone des sous-titres (bas de l'écran)."""
    big = text_img(lines[0], font("barlow", 120), color)
    parts = [big]
    if len(lines) > 1:
        parts.append(text_img(lines[1], font("barlow", 66), color))
    w = max(p.width for p in parts) + 90; h = sum(p.height for p in parts) + 40 + 10 * (len(parts) - 1)
    pl = rounded((w, h), bg, 16); yy = 20
    for p in parts:
        pl.alpha_composite(p, ((w - p.width) // 2, yy)); yy += p.height + 10
    img.paste(pl, (int((W - w) / 2), int(y - h / 2)), pl)


def zoom_at(lt, d, z0, z1): return lerp(z0, z1, ease_io(lt / d))


# ---------------------------------------------------------------- 1. accroche : le carrefour (titre de la série)
@scene("accroche", 3.6)
def s_hook(lt, d):
    src = clip_frame("c1", 10 + int(lt * FPS))
    img, _, _ = kb(src, 960, 520, zoom_at(lt, d, 1.0, 1.1))
    l1 = plate("JOUR 1", font("barlow", 200), PAPER, RED, 60, 4, 18)
    l2 = plate("POUR DÉVELOPPER UN JEU", font("barlow", 70), PAPER, INK, 36, 8, 14)
    l3 = plate("aujourd'hui : les règles et le visuel", font("barlow", 56), INK, YELLOW, 30, 6, 12)
    for pl, y in ((l1, 290), (l2, 470), (l3, 570)):
        img.paste(pl, (int((W - pl.width) / 2), int(y - pl.height / 2)), pl)
    return img


# ---------------------------------------------------------------- 2. la mairie
@scene("mairie", 3.0)
def s_mairie(lt, d):
    src = clip_frame("c2", 10 + int(lt * FPS * 0.9))
    img, _, _ = kb(src, 960, 520, zoom_at(lt, d, 1.1, 1.2))
    return img


# ---------------------------------------------------------------- 3. le jeu : logo puis menu
@scene("logo", 1.3)
def s_logo(lt, d):
    img = Image.new("RGB", (W, H), BLUE)
    img.paste(logo(620), (230, 430), logo(620))
    t = text_img("LE ROND-POINT", font("barlow", 170), PAPER)
    img.paste(t, (int((W - t.width) / 2), 1080), t)
    return img


@scene("menu", 2.7)
def s_menu(lt, d):
    src = load("menu.png"); bg = blurbg(src, "menu")
    c = card_from(src, (600, 230, 1320, 850), 960)
    place(bg, c, 540, 860, scale=zoom_at(lt, d, 1.0, 1.05), with_shadow=False)
    return bg


# ---------------------------------------------------------------- 4. coop
@scene("coop", 3.0)
def s_coop(lt, d):
    src = load("roles4k.png"); k = src.width / 1920
    bg = blurbg(src, "roles")
    heads = [(700, 530), (878, 532), (1045, 525), (1210, 535)]
    for n, (cx, cy) in enumerate(heads):
        crop = src.crop(tuple(int(v * k) for v in (cx - 95, cy - 95, cx + 95, cy + 95))).resize((220, 220), Image.LANCZOS)
        fr = Image.new("RGBA", (252, 252), PLAYER_COLORS[n] + (255,)); fr.paste(crop, (16, 16))
        bg.paste(fr, (int(540 + (n - 1.5) * 255 - 126), 700), fr)
    label(bg, ["COOP · 2 À 4", "ou solo"], y=360)
    return bg


# ---------------------------------------------------------------- 5. les rôles
CH = {"maire": (700, 560), "adjointe": (878, 560), "secretaire": (1042, 560), "agent": (1208, 565)}
ROLES = [("maire", "LE MAIRE", "signe"), ("secretaire", "LA SECRÉTAIRE", "garde le tampon"),
         ("agent", "L'AGENT", "conduit les engins"), ("adjointe", "L'ADJOINTE", "reçoit les habitants")]


@scene("roles-large", 2.2)
def s_roles_wide(lt, d):
    src = load("roles4k.png"); bg = blurbg(src, "roles")
    c = card_from(src, (380, 120, 1540, 780), 1000)
    place(bg, c, 540, 800, scale=zoom_at(lt, d, 1.0, 1.04), with_shadow=False)
    label(bg, ["4 RÔLES"], y=330)
    return bg


def role_scene(nm, name, verb):
    @scene("role-" + nm, 2.4)
    def f(lt, d):
        src = load("roles4k.png"); cx, cy = CH[nm]
        img, _, _ = kb(src, cx, cy + 60, zoom_at(lt, d, 2.0, 2.15))
        label(img, [name, verb], y=330)
        return img
    return f


for nm, name, verb in ROLES: role_scene(nm, name, verb)


# ---------------------------------------------------------------- 6. les règles : « C'est vrai ? »
@scene("regles", 5.0)
def s_regles(lt, d):
    src = load("travaux.png"); bg = blurbg(src, "travaux")
    card = Image.new("RGBA", (900, 760), PAPER + (255,)); dd = ImageDraw.Draw(card)
    dd.rectangle((0, 0, 899, 110), fill=(0xf1, 0xdc, 0xa7, 255))
    dd.text((40, 56), "C'EST VRAI ?", font=font("mono", 50), fill=INK + (255,), anchor="lm")
    f = font("elite", 50); y = 170
    for ln in ["Les agents salariés d'une", "commune ne peuvent pas être", "élus au conseil municipal", "de cette commune."]:
        dd.text((50, y), ln, font=f, fill=INK + (255,)); y += 78
    dd.text((50, 660), "Code électoral, art. L231", font=font("mono", 38), fill=(0x55, 0x4a, 0x3c, 255))
    place(bg, card, 540, 800, with_shadow=False)
    if lt > 2.6:  # le tampon, sans animation, sur l'en-tête (rien dessous à lire)
        st = Image.new("RGBA", (400, 170), (0, 0, 0, 0)); sd = ImageDraw.Draw(st)
        sd.rounded_rectangle((3, 3, 396, 166), 18, outline=GREEN + (255,), width=12)
        sd.text((200, 90), "VRAI", font=font("barlow", 150), fill=GREEN + (255,), anchor="mm")
        st = st.rotate(-8, resample=Image.BICUBIC, expand=True)
        bg.paste(st, (int(740 - st.width / 2), int(455 - st.height / 2)), st)
    return bg


# ---------------------------------------------------------------- 7. la DA
@scene("da-1", 1.5)
def s_da1(lt, d):
    img, _, _ = kb(load("travaux.png"), 900 + lt * 20, 520, zoom_at(lt, d, 1.0, 1.1)); label(img, ["LA DA"], y=330); return img


@scene("da-2", 1.5)
def s_da2(lt, d):
    img, _, _ = kb(load("roles4k.png"), 1208, 590, zoom_at(lt, d, 2.4, 2.6)); label(img, ["LA DA"], y=330); return img


@scene("da-3", 1.5)
def s_da3(lt, d):
    img, _, _ = kb(load("expr4k.png"), 880 + lt * 20, 560, zoom_at(lt, d, 2.2, 2.35)); label(img, ["LA DA"], y=330); return img


@scene("da-4", 1.5)
def s_da4(lt, d):
    img, _, _ = kb(load("reception.png"), 960, 560, zoom_at(lt, d, 1.0, 1.08)); label(img, ["LA DA"], y=330); return img


# ---------------------------------------------------------------- 8. l'interface
def ui_scene(name, dur, title, box=None, wide=1000):
    @scene(name, dur)
    def f(lt, d):
        src = load("ui4k.png"); bg = blurbg(src, "ui")
        c = card_from(src, box or (0, 0, 1920, 1080), wide)
        place(bg, c, 540, 800, scale=zoom_at(lt, d, 1.0, 1.04), with_shadow=False)
        label(bg, [title], y=330)
        return bg
    return f


ui_scene("ui-large", 2.2, "L'INTERFACE")
ui_scene("ui-postit", 2.0, "LE POST-IT", (1480, 25, 1880, 245), 960)
ui_scene("ui-ephemeride", 2.0, "L'ÉPHÉMÉRIDE", (25, 20, 300, 300), 700)
ui_scene("ui-fiche", 2.0, "LA FICHE", (1480, 415, 1880, 720), 960)


# ---------------------------------------------------------------- 9. fin
@scene("fin", 2.2)
def s_fin(lt, d):
    img = Image.new("RGB", (W, H), BLUE)
    g = logo(520); img.paste(g, (280, 450), g)
    t = text_img("À DEMAIN", font("barlow", 190), PAPER)
    img.paste(t, (int((W - t.width) / 2), 1060), t)
    return img


# ---------------------------------------------------------------- rendu
def timeline():
    out = []; t = 0.0
    for name, d, fn in SCENES:
        out.append((name, t, t + d, d, fn)); t += d
    return out, t


def render(t, tl):
    for name, a, b, d, fn in tl:
        if a <= t < b: return fn(t - a, d)
    name, a, b, d, fn = tl[-1]; return fn(d - 0.01, d)


def main():
    tl, total = timeline()
    if sys.argv[1] == "still":
        for x in sys.argv[2:]:
            render(float(x), tl).save(os.path.join(HERE, "check_%05.2f.png" % float(x)))
        return
    out = os.path.join(HERE, "..", "2026-11-25", "video-1-sans-voix.mp4")
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
                          "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    for i in range(int(total * FPS)):
        p.stdin.write(render(i / FPS, tl).tobytes())
    p.stdin.close(); p.wait()
    with open(os.path.join(HERE, "..", "2026-11-25", "plan-des-plans.txt"), "w") as f:
        for name, a, b, d, fn in tl: f.write("%5.1f - %5.1f s  %s\n" % (a, b, name))
    print("ok", out, round(total, 1))


if __name__ == "__main__":
    main()
