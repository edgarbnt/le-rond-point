"""Les voix en charabia du Rond-Point (ticket #282) : des syllabes synthétisées par formants, cinq timbres.

    python3 tools/audio/voix.py assets/sons           (ou : tools/godot.sh son)

Écrit assets/sons/voix_<timbre>_<n>.ogg (16 syllabes par timbre) et les déclare dans data/sons.json (bus Voix).
Le jeu en joue une toutes les deux ou trois lettres pendant que le texte s'écrit (scripts/ui/dialogue.gd).
"""
import json
import os
import subprocess
import sys
import tempfile

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import synth  # noqa: E402
from synth import RATE, band, normalize, resonate, write_wav  # noqa: E402

# timbre -> (hauteur de base en Hz, vibrato, souffle)
TIMBRES = {"grave": (98.0, 0.0, 0.015), "medium": (140.0, 0.0, 0.012), "aigu": (205.0, 0.0, 0.01),
           "tres_aigu": (270.0, 0.0, 0.01), "chevrotant": (122.0, 6.5, 0.02)}
VOWELS = {"a": ([800, 1250, 2600], [110, 130, 180]), "e": ([480, 1850, 2600], [80, 120, 170]),
          "i": ([310, 2250, 3000], [70, 120, 170]), "o": ([500, 900, 2500], [90, 110, 170]),
          "ou": ([330, 820, 2400], [70, 100, 160])}
CONSONANTS = ["b", "p", "m", "s", "ch", "t", "l", "k"]
SYLLABLES = 16


def glottal(f0, dur, vibrato):
    """La source : une suite d'impulsions douces (comme les cordes vocales), hauteur qui descend un peu."""
    t = np.arange(int(dur * RATE)) / RATE
    f = f0 * (1.06 - 0.12 * t / dur) * (1 + 0.03 * np.sin(2 * np.pi * vibrato * t))
    phase = np.cumsum(f) / RATE
    saw = 2 * (phase % 1.0) - 1
    return saw - np.convolve(saw, np.ones(6) / 6, mode="same") * 0.6


def syllable(timbre, k):
    f0, vib, breath = TIMBRES[timbre]
    rng = np.random.default_rng(hash(timbre) % 1000 + k)
    vowel = list(VOWELS)[k % len(VOWELS)]
    cons = CONSONANTS[(k * 3) % len(CONSONANTS)]
    dur = rng.uniform(0.085, 0.13)
    v = glottal(f0 * rng.uniform(0.94, 1.1), dur, vib)
    freqs, widths = VOWELS[vowel]
    scale = 1.0 + (f0 - 140) / 900.0  # voix aiguë : formants un peu plus hauts
    v = resonate(v, [f * scale for f in freqs], widths, [1.0, 0.6, 0.25])
    v += rng.standard_normal(len(v)) * breath * np.abs(v).max()
    v = band(v, 70, 4200)  # une voix douce, pas de sifflement
    n = len(v)
    e = np.minimum(1, np.arange(n) / (0.012 * RATE)) * np.minimum(1, (n - np.arange(n)) / (0.03 * RATE))
    v *= e
    lead = np.zeros(int(0.02 * RATE))
    if cons in ("s", "ch"):
        lead = band(rng.standard_normal(int(0.035 * RATE)), 2500 if cons == "s" else 1800, 7000) * 0.25
        lead *= np.linspace(0.2, 1, len(lead))
    elif cons in ("p", "t", "k", "b"):
        lead = band(rng.standard_normal(int(0.012 * RATE)), 800, 4000) * 0.4 * np.exp(-np.arange(int(0.012 * RATE)) / 120)
    return normalize(np.concatenate([lead, v]), 0.8)


def build(out_dir, data_path):
    os.makedirs(out_dir, exist_ok=True)
    data = json.load(open(data_path)) if os.path.exists(data_path) else {"sons": {}}
    with tempfile.TemporaryDirectory() as tmp:
        for timbre in TIMBRES:
            for k in range(SYLLABLES):
                wav = os.path.join(tmp, "v.wav")
                write_wav(wav, syllable(timbre, k))
                subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "4",
                                os.path.join(out_dir, "voix_%s_%d.ogg" % (timbre, k))], check=True)
            data["sons"]["voix_" + timbre] = {"bus": "Voix", "volume": -14.0, "variantes": SYLLABLES, "hauteur": 0.05,
                                              "boucle": False}
    json.dump(data, open(data_path, "w"), ensure_ascii=False, indent=1)
    open(data_path, "a").write("\n")
    print("Voix :", len(TIMBRES), "timbres,", SYLLABLES, "syllabes chacun")


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    build(sys.argv[1] if len(sys.argv) > 1 else os.path.join(root, "assets", "sons"), os.path.join(root, "data", "sons.json"))
