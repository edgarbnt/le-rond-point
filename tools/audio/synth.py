"""Synthèse sonore pour Le Rond-Point (ticket #281) : de petits outils numpy pour fabriquer des bruitages soignés.

Tout est fabriqué ici (aucun fichier venu d'ailleurs) : bruit sculpté par filtrage spectral, oscillateurs, enveloppes,
cloches à partiels inharmoniques, chants d'oiseaux en FM, boucles sans couture. Les sons sont écrits en WAV 16 bits
puis convertis en OGG (ffmpeg) par sfx.py.
"""
import numpy as np

RATE = 44100
RNG = np.random.default_rng(7)


def t_axis(dur):
    return np.arange(int(dur * RATE)) / RATE


def seed(n):
    global RNG
    RNG = np.random.default_rng(n)


# ---------------------------------------------------------------- sources

def noise(dur):
    return RNG.standard_normal(int(dur * RATE))


def pink(dur):
    """Bruit rose (plus doux que le blanc) : spectre en 1/f."""
    n = int(dur * RATE)
    spec = np.fft.rfft(RNG.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / RATE)
    spec[1:] /= np.sqrt(f[1:])
    out = np.fft.irfft(spec, n)
    return out / (np.abs(out).max() + 1e-9)


def sine(freq, dur, phase=0.0):
    t = t_axis(dur)
    f = np.broadcast_to(np.asarray(freq, dtype=float), t.shape) if np.ndim(freq) else np.full(t.shape, float(freq))
    return np.sin(2 * np.pi * np.cumsum(f) / RATE + phase)


def glide(f0, f1, dur, curve=1.0):
    """Une fréquence qui va de f0 à f1 (courbe : >1 = lent au début)."""
    k = np.linspace(0, 1, int(dur * RATE)) ** curve
    return f0 + (f1 - f0) * k


# ---------------------------------------------------------------- filtres (par spectre : précis et rapides)

def band(x, lo=None, hi=None, soft=1.0):
    """Garde les fréquences entre lo et hi (Hz), avec des flancs adoucis (soft : largeur en octaves)."""
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1 / RATE) + 1e-6
    gain = np.ones_like(f)
    if lo:
        gain *= 1 / (1 + (lo / f) ** (4 / soft))
    if hi:
        gain *= 1 / (1 + (f / hi) ** (4 / soft))
    return np.fft.irfft(spec * gain, n)


def resonate(x, freqs, widths, gains=None):
    """Des résonances (formants, corps creux) : somme de bosses dans le spectre."""
    n = len(x)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1 / RATE)
    g = np.zeros_like(f)
    gains = gains or [1.0] * len(freqs)
    for fc, w, a in zip(freqs, widths, gains):
        g += a / (1 + ((f - fc) / (w / 2)) ** 2)
    return np.fft.irfft(spec * g, n)


# ---------------------------------------------------------------- enveloppes

def env(dur, attack=0.005, decay=None, hold=0.0, release=0.05, curve=3.0):
    """Attaque linéaire, maintien, puis décroissance exponentielle jusqu'à la fin (ou `release` en fondu)."""
    n = int(dur * RATE)
    t = np.arange(n) / RATE
    e = np.ones(n)
    a = max(attack, 1e-4)
    e = np.minimum(e, t / a)
    if decay:
        after = np.clip(t - a - hold, 0, None)
        e *= np.exp(-after * curve / decay)
    r = int(release * RATE)
    if r > 0 and r < n:
        e[-r:] *= np.linspace(1, 0, r) ** 2
    return e


def place(total, parts):
    """Mixe des morceaux (instant, signal) dans un son de `total` secondes."""
    out = np.zeros(int(total * RATE))
    for at, sig in parts:
        i = int(at * RATE)
        j = min(len(out), i + len(sig))
        if i < len(out):
            out[i:j] += sig[: j - i]
    return out


# ---------------------------------------------------------------- briques de bruitages

def knock(freq=180.0, dur=0.12, body=0.6, click=0.4):
    """Un choc boisé : une résonance grave qui s'éteint vite, plus un clic."""
    t = t_axis(dur)
    tone = np.sin(2 * np.pi * freq * t * (1 + 0.15 * np.exp(-t * 60))) * np.exp(-t * 45)
    c = band(noise(dur), 1500, 6000) * np.exp(-t * 400)
    return body * tone + click * c


def paper(dur=0.25, density=60, bright=3500.0):
    """Du papier froissé : une pluie de petits craquements filtrés."""
    n = int(dur * RATE)
    x = np.zeros(n)
    k = max(1, int(density * dur))
    for _ in range(k):
        at = RNG.integers(0, max(1, n - 400))
        L = RNG.integers(60, 400)
        x[at:at + L] += RNG.standard_normal(L) * np.exp(-np.arange(L) / (L / 4)) * RNG.uniform(0.3, 1.0)
    return band(x, 900, bright * 2, soft=1.5)


def whoosh(dur=0.35, f0=500.0, f1=2500.0):
    """Un souffle qui passe : bruit dont la bande monte (ou descend), en cloche."""
    x = noise(dur)
    n = len(x)
    out = np.zeros(n)
    steps = 12
    for s in range(steps):
        a, b = s * n // steps, (s + 1) * n // steps
        fc = f0 + (f1 - f0) * s / (steps - 1)
        seg = band(x, fc * 0.6, fc * 1.6)[a:b]
        out[a:b] = seg
    k = np.linspace(0, np.pi, n)
    return out * np.sin(k) ** 1.5


def bell(freq=440.0, dur=1.2, partials=((1, 1), (2.0, 0.5), (2.76, 0.35), (5.4, 0.2), (8.93, 0.08)), decay=1.0):
    """Une cloche ou un carillon : partiels inharmoniques qui s'éteignent chacun à leur vitesse."""
    t = t_axis(dur)
    out = np.zeros_like(t)
    for ratio, amp in partials:
        out += amp * np.sin(2 * np.pi * freq * ratio * t) * np.exp(-t * (1.5 + ratio * 0.9) / decay)
    return out * np.minimum(1, t / 0.002)


def chirp(dur=0.12, f0=3200.0, f1=4600.0, wobble=40.0, depth=300.0):
    """Un petit cri d'oiseau : sinus qui glisse, avec un trille."""
    t = t_axis(dur)
    f = glide(f0, f1, dur) + depth * np.sin(2 * np.pi * wobble * t)
    return sine(f, dur) * np.sin(np.pi * np.linspace(0, 1, len(t))) ** 2


def loopify(x, fade=0.5):
    """Une boucle sans couture : la fin se fond dans le début."""
    n = int(fade * RATE)
    head, tail = x[:n].copy(), x[-n:].copy()
    k = np.linspace(0, 1, n)
    x = x[n:].copy()
    x[-n:] = tail * (1 - k) + head * k
    return x


def normalize(x, peak=0.89):
    m = np.abs(x).max()
    return x * (peak / m) if m > 0 else x


def write_wav(path, x):
    import wave
    data = (np.clip(x, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
