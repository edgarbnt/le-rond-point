"""La banque de bruitages du Rond-Point (ticket #281), fabriquée par le code (synth.py) : chaque son a 3 à 5 variantes.

    python3 tools/audio/sfx.py assets/sons            (ou : tools/godot.sh son)
    python3 tools/audio/sfx.py assets/sons --seulement=ailes,miaou   (ces sons-là seulement)

Écrit assets/sons/<nom>_<n>.ogg et met à jour data/sons.json (nom -> bus, volume, variantes, hauteur).
"""
import json
import os
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from synth import (RATE, band, bell, chirp, env, glide, knock, loopify, noise, normalize, paper, pink, place,  # noqa
                   resonate, seed, sine, t_axis, whoosh, write_wav)

SOUNDS = {}  # nom -> (fabrique(variante) -> signal, bus, volume dB, variantes, variation de hauteur, boucle)


def sound(name, bus="Effets", db=0.0, variants=4, pitch=0.06, loop=False):
    def deco(fn):
        SOUNDS[name] = (fn, bus, db, variants, pitch, loop)
        return fn
    return deco


# ---------------------------------------------------------------- les mains : papiers et objets

@sound("prendre", variants=4)
def _prendre(v):
    return place(0.2, [(0.0, paper(0.18, density=70) * env(0.18, 0.003, 0.12)), (0.0, 0.4 * knock(220 + v * 15, 0.06, 0.3, 0.2))])


@sound("poser", variants=4)
def _poser(v):
    return place(0.25, [(0.0, 0.6 * paper(0.1, 40, 2500) * env(0.1, 0.002, 0.06)), (0.02, knock(150 + v * 12, 0.15, 0.8, 0.25))])


@sound("glisser", variants=3)
def _glisser(v):
    slide = paper(0.35, 90, 3000) * env(0.35, 0.03, 0.3, release=0.05) * 0.7
    flap = knock(520 + v * 30, 0.18, 0.5, 0.6) + 0.3 * band(noise(0.18), 2500, 7000) * env(0.18, 0.001, 0.03)
    return place(0.7, [(0.0, slide), (0.36, flap)])


@sound("donner", variants=3)
def _donner(v):
    return place(0.5, [(0.0, 0.8 * paper(0.25, 60) * env(0.25, 0.01, 0.2)),
                       (0.18, 0.35 * bell(880 * (1 + v * 0.06), 0.35, ((1, 1), (2.0, 0.3)), 0.4))])


@sound("lancer", variants=4)
def _lancer(v):
    return whoosh(0.32, 400 + v * 60, 2200 + v * 200)


@sound("tamponner", variants=4, db=2.0)
def _tamponner(v):
    t = t_axis(0.3)
    thump = np.sin(2 * np.pi * np.cumsum(glide(140, 55, 0.3, 0.5)) / RATE) * np.exp(-t * 18)
    wood = knock(300 + v * 20, 0.12, 0.6, 0.8)
    splat = band(noise(0.12), 400, 2500) * env(0.12, 0.001, 0.05) * 0.4
    return place(0.35, [(0.0, wood), (0.0, thump * 0.9), (0.01, splat)])


@sound("souffle", variants=3, db=-6.0, pitch=0.08)
def _souffle(v):
    """On souffle sur l'encre du tampon (petite scène, ticket #332) : un « pfff » doux, deux fois."""
    puff = band(noise(0.28), 500 + v * 60, 3200) * env(0.28, 0.04, 0.2) * 0.8
    return place(0.62, [(0.0, puff), (0.3, 0.6 * puff)])


@sound("bousculer", variants=4)
def _bousculer(v):
    t = t_axis(0.25)
    thud = np.sin(2 * np.pi * np.cumsum(glide(110 + v * 10, 60, 0.25)) / RATE) * np.exp(-t * 14)
    cloth = band(noise(0.25), 300, 2000) * env(0.25, 0.002, 0.12) * 0.5
    return thud + cloth


@sound("chute", variants=3)
def _chute(v):
    return place(0.8, [(0.0, _bousculer(v)), (0.15, 0.7 * paper(0.5, 120) * env(0.5, 0.01, 0.4))])


@sound("atterrir", variants=4, db=-6.0)
def _atterrir(v):
    return knock(90 + v * 8, 0.18, 0.9, 0.15)


@sound("ballon", variants=3)
def _ballon(v):
    return knock(260 + v * 25, 0.2, 0.7, 0.2)


# ---------------------------------------------------------------- les pas (route, herbe, plancher)

@sound("pas_route", variants=5, db=-12.0, pitch=0.1)
def _pas_route(v):
    return band(noise(0.09), 900, 5000) * env(0.09, 0.002, 0.05) * (0.7 + 0.1 * v)


@sound("pas_herbe", variants=5, db=-16.0, pitch=0.1)
def _pas_herbe(v):
    return band(noise(0.12), 2000, 8000, soft=2) * env(0.12, 0.01, 0.08)


@sound("pas_bois", variants=5, db=-10.0, pitch=0.1)
def _pas_bois(v):
    return knock(140 + v * 9, 0.1, 0.6, 0.15)


# ---------------------------------------------------------------- l'interface (douce, jamais criarde)

@sound("ui_entree", bus="Interface", db=-14.0, variants=3, pitch=0.03)
def _ui_entree(v):
    return whoosh(0.18, 900, 3500) * 0.6


@sound("ui_sortie", bus="Interface", db=-16.0, variants=3, pitch=0.03)
def _ui_sortie(v):
    return whoosh(0.15, 3000, 800) * 0.5


@sound("ui_action", bus="Interface", db=-18.0, variants=3, pitch=0.04)
def _ui_action(v):
    return knock(900 + v * 60, 0.05, 0.6, 0.2)


@sound("notification", bus="Interface", db=-8.0, variants=2, pitch=0.0)
def _notification(v):
    return place(0.8, [(0.0, bell(784, 0.6, ((1, 1), (2.0, 0.25)), 0.5)), (0.11, bell(1175, 0.6, ((1, 1), (2.0, 0.25)), 0.5))])


@sound("carnet", bus="Interface", db=-8.0, variants=3, pitch=0.05)
def _carnet(v):
    return paper(0.35, 50, 2200) * env(0.35, 0.04, 0.25)


@sound("onglet", bus="Interface", db=-12.0, variants=3, pitch=0.05)
def _onglet(v):
    return paper(0.1, 40, 3000) * env(0.1, 0.002, 0.06)


@sound("epingle", bus="Interface", db=-8.0, variants=2, pitch=0.02)
def _epingle(v):
    return place(0.4, [(0.0, knock(1200, 0.06, 0.5, 0.4)), (0.05, 0.6 * bell(1568, 0.3, ((1, 1),), 0.3))])


@sound("arrivee", bus="Interface", db=-8.0, variants=2, pitch=0.0)
def _arrivee(v):
    notes = [659, 784, 1047]
    return place(1.0, [(i * 0.09, 0.7 * bell(f, 0.6, ((1, 1), (2.0, 0.2)), 0.5)) for i, f in enumerate(notes)])


@sound("moment", bus="Interface", db=-7.0, variants=2, pitch=0.0)
def _moment(v):
    """Un moment fort vécu (ticket #295) : une petite fanfare de cloches, ta-ta-ta-taaa, la dernière tenue."""
    notes = [(0.0, 523, 0.35), (0.12, 659, 0.35), (0.24, 784, 0.35), (0.40, 1047, 1.1)] if v == 0 else \
        [(0.0, 587, 0.35), (0.12, 740, 0.35), (0.24, 880, 0.35), (0.40, 1175, 1.1)]
    return place(1.6, [(at, (0.55 if d < 1 else 0.8) * bell(f, d, ((1, 1), (2.0, 0.3), (3.0, 0.12)), d * 0.8))
                       for at, f, d in notes])


@sound("papier", bus="Interface", db=-9.0, variants=3, pitch=0.05)
def _papier(v):
    """L'ordre de mission qu'on sort de sa poche (ticket #334) : un froissement court, puis la feuille qui se déplie."""
    rustle = paper(0.16, 80, 3200) * env(0.16, 0.005, 0.12) * 0.7
    unfold = paper(0.22, 45, 2000 + v * 150) * env(0.22, 0.02, 0.16)
    return place(0.42, [(0.0, rustle), (0.13, unfold)])


@sound("coche", bus="Interface", db=-10.0, variants=3, pitch=0.04)
def _coche(v):
    """Le pense-bête qu'on raye : un trait de crayon."""
    return band(noise(0.22), 1500, 6000) * env(0.22, 0.01, 0.18) * np.linspace(0.6, 1, int(0.22 * RATE))


# ---------------------------------------------------------------- le village

@sound("cloche", bus="Ambiance", db=-6.0, variants=2, pitch=0.0)
def _cloche(v):
    return bell(220 * (1 + 0.05 * v), 4.0, ((0.5, 0.6), (1, 1), (1.19, 0.5), (1.5, 0.4), (2.0, 0.6), (2.5, 0.25), (3.0, 0.2)), 2.5)


@sound("oiseau", bus="Ambiance", db=-14.0, variants=5, pitch=0.08)
def _oiseau(v):
    parts = []
    at = 0.0
    for k in range(2 + v % 3):
        f0 = 2800 + 300 * v + 200 * k
        parts.append((at, chirp(0.08 + 0.02 * (k % 2), f0, f0 * 1.35, 35 + 5 * k, 250)))
        at += 0.11
    return place(at + 0.1, parts)


# ---------------------------------------------------------------- les animaux (ticket #300)

@sound("ailes", db=-4.0, variants=4, pitch=0.08)
def _ailes(v):
    """Une volée de pigeons qui part : des battements secs et rapides (une douzaine par seconde), qui s'éloignent."""
    dur = 0.9
    t = t_axis(dur)
    rate = 11.0 + v * 1.5
    beats = np.clip(np.sin(2 * np.pi * rate * t), 0, None) ** 6  # un claquement par battement
    flaps = band(noise(dur), 500, 4500) * beats * np.exp(-t * 2.6)
    return flaps + 0.25 * whoosh(dur, 300, 1500)


@sound("miaou", db=-6.0, variants=3, pitch=0.05)
def _miaou(v):
    """Pompon râle : « miaa-ou », une voix qui monte puis retombe, nasale (formants)."""
    dur = 0.55 + 0.08 * v
    t = t_axis(dur)
    k = t / dur
    f = 480 + 260 * np.sin(np.pi * np.clip(k * 1.3, 0, 1)) - 120 * k + 8 * np.sin(2 * np.pi * 6 * t)
    voice = sum(np.sin(2 * np.pi * h * np.cumsum(f) / RATE) / h ** 1.2 for h in range(1, 9))
    voice = resonate(voice, [900 + 300 * v, 1900, 3000], [250, 400, 600], [1.0, 0.6, 0.3])
    return voice * env(dur, 0.04, hold=dur * 0.4, release=0.15)


@sound("ronron", db=-14.0, variants=2, pitch=0.03)
def _ronron(v):
    """Pompon qu'on porte : un ronron grave, au rythme d'une respiration (inspire, expire)."""
    dur = 1.6
    t = t_axis(dur)
    buzz = band(noise(dur), 40, 400) * (0.5 + 0.5 * np.sin(2 * np.pi * (24 + 2 * v) * t)) ** 3
    breath = np.where(t < 0.75, np.sin(np.pi * t / 0.75), 0.6 * np.sin(np.pi * np.clip((t - 0.8) / 0.75, 0, 1)))
    return buzz * breath


def _ambience(dur, layers):
    out = np.zeros(int(dur * RATE))
    for sig in layers:
        out[: len(sig)] += sig[: len(out)]
    return loopify(out, 1.0)


@sound("amb_place", bus="Ambiance", db=-12.0, variants=1, pitch=0.0, loop=True)
def _amb_place(v):
    seed(11)
    wind = band(pink(14.0), 80, 900) * (0.25 + 0.1 * np.sin(np.linspace(0, 4 * np.pi, int(14 * RATE))))
    birds = np.zeros(int(14 * RATE))
    for k in range(9):
        b = _oiseau(k % 5) * 0.25
        at = int(RNG_UNIFORM(0.5, 12.5) * RATE)
        birds[at:at + len(b)] += b[: len(birds) - at]
    return _ambience(14.0, [wind * 0.6, birds])


@sound("amb_carrefour", bus="Ambiance", db=-14.0, variants=1, pitch=0.0, loop=True)
def _amb_carrefour(v):
    seed(12)
    t = t_axis(12.0)
    hum = (np.sin(2 * np.pi * 38 * t) * 0.5 + np.sin(2 * np.pi * 76 * t) * 0.25) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.11 * t))
    rumble = band(pink(12.0), 40, 300) * 0.8
    return _ambience(12.0, [hum * 0.4, rumble * 0.6])


@sound("amb_nuit", bus="Ambiance", db=-16.0, variants=1, pitch=0.0, loop=True)
def _amb_nuit(v):
    seed(13)
    t = t_axis(12.0)
    cricket = np.zeros_like(t)
    for k in range(3):
        f = 4200 + 300 * k
        gate = (np.sin(2 * np.pi * (14 + k * 3) * t) > 0.6) * (np.sin(2 * np.pi * (0.4 + 0.1 * k) * t + k) > -0.2)
        cricket += np.sin(2 * np.pi * f * t) * gate * 0.15
    air = band(pink(12.0), 100, 600) * 0.3
    return _ambience(12.0, [band(cricket, 3000, 6000), air])


@sound("amb_mairie", bus="Ambiance", db=-18.0, variants=1, pitch=0.0, loop=True)
def _amb_mairie(v):
    seed(14)
    room = band(pink(12.0), 60, 500) * 0.25
    ticks = place(12.0, [(i * 1.0, 0.35 * knock(1800 if i % 2 else 1500, 0.03, 0.5, 0.5)) for i in range(12)])
    return _ambience(12.0, [room, ticks])


def RNG_UNIFORM(a, b):
    import synth
    return synth.RNG.uniform(a, b)


# ---------------------------------------------------------------- fabrication

def build(out_dir, data_path, only=None):
    """`only` : ne refabrique que ces sons (les autres fichiers ne bougent pas, leur entrée du manifeste est gardée)."""
    os.makedirs(out_dir, exist_ok=True)
    manifest = {"_description": "Les sons du jeu (ticket #281) : fabriqués par tools/audio/sfx.py (synthèse, aucun fichier "
                "venu d'ailleurs). nom -> {bus, volume (dB), variantes, hauteur (variation au hasard, ± part), boucle}.",
                "sons": {}}
    with tempfile.TemporaryDirectory() as tmp:
        for name, (fn, bus, db, variants, pitch, loop) in SOUNDS.items():
            if only and name not in only:
                continue
            for v in range(variants):
                seed(hash(name) % 10000 + v)
                x = normalize(fn(v))
                if not loop:  # jamais de clic : un fondu de 2 ms au début, de 15 ms à la fin
                    a, b = int(0.002 * RATE), int(0.015 * RATE)
                    x[:a] *= np.linspace(0, 1, a)
                    x[-b:] *= np.linspace(1, 0, b) ** 2
                wav = os.path.join(tmp, "%s_%d.wav" % (name, v))
                write_wav(wav, x)
                ogg = os.path.join(out_dir, "%s_%d.ogg" % (name, v))
                subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", ogg], check=True)
            manifest["sons"][name] = {"bus": bus, "volume": db, "variantes": variants, "hauteur": pitch, "boucle": loop}
    if os.path.exists(data_path):
        old = json.load(open(data_path))
        for k, v in old.get("sons", {}).items():
            if k not in manifest["sons"]:
                manifest["sons"][k] = v  # (sons venus d'ailleurs : musique, voix ; ou pas refabriqués : `only`)
    json.dump(manifest, open(data_path, "w"), ensure_ascii=False, indent=1)
    open(data_path, "a").write("\n")
    print("Sons :", len(SOUNDS), "noms,", sum(s[3] for s in SOUNDS.values()), "fichiers dans", out_dir)


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    args = [a for a in sys.argv[1:] if not a.startswith("--seulement=")]
    only = [a.split("=", 1)[1].split(",") for a in sys.argv[1:] if a.startswith("--seulement=")]
    build(args[0] if args else os.path.join(root, "assets", "sons"), os.path.join(root, "data", "sons.json"),
          only[0] if only else None)
