"""Petite musique de fond : valse-musette synthétique (basse + accords), discrète. Le tempo et les accords varient selon la date."""
import hashlib, wave
import numpy as np
from numpy.fft import rfft, irfft, rfftfreq

SR = 44100
PROGS = [  # (basse, accord) en Hz
    [(130.81, [261.63, 329.63, 392.0]), (98.0, [246.94, 293.66, 392.0]), (110.0, [261.63, 329.63, 440.0]), (87.31, [261.63, 349.23, 440.0])],  # Do Sol La- Fa
    [(110.0, [261.63, 329.63, 440.0]), (87.31, [261.63, 349.23, 440.0]), (130.81, [261.63, 329.63, 392.0]), (98.0, [246.94, 293.66, 392.0])],  # La- Fa Do Sol
    [(87.31, [261.63, 349.23, 440.0]), (130.81, [261.63, 329.63, 392.0]), (98.0, [246.94, 293.66, 392.0]), (110.0, [261.63, 329.63, 440.0])],  # Fa Do Sol La-
]


def make(total, date="2026-11-25", level=0.35):
    h = int(hashlib.md5(date.encode()).hexdigest(), 16)
    bpm = [104, 108, 112, 116][h % 4]; prog = PROGS[(h // 4) % 3]; beat = 60 / bpm
    mus = np.zeros(int((total + 1) * SR))
    for k in range(int(total / beat) + 2):
        root, chord = prog[(k // 4) % 4]
        st = int(k * beat * SR); dur = int(beat * 0.9 * SR); tt = np.arange(dur) / SR
        if k % 2 == 0:
            f0 = root * (1.5 if (k // 2) % 2 else 1.0)
            sig = (np.sign(np.sin(2 * np.pi * f0 * tt)) * 0.3 + np.sin(2 * np.pi * f0 * tt) * 0.7) * np.exp(-tt * 7) * 0.9
        else:
            sig = sum(np.sin(2 * np.pi * f * tt + 0.4 * np.sin(2 * np.pi * 5.5 * tt)) + 0.5 * np.sin(2 * np.pi * 2 * f * tt) for f in chord) * np.exp(-tt * 9) * 0.28
        n = max(0, min(dur, len(mus) - st)); mus[st:st + n] += sig[:n]
    sp = rfft(mus); sp[rfftfreq(len(mus), 1 / SR) > 3200] *= 0.2; mus = irfft(sp, len(mus)); mus /= np.max(np.abs(mus)) + 1e-9
    t = np.arange(len(mus)) / SR
    fade = np.minimum(1, t / 0.5) * np.minimum(1, np.maximum(0, total - t) / 1.2)
    return (mus * fade * level)[:int(total * SR)]


def write_wav(path, samples):
    pcm = (np.clip(samples, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes(pcm.tobytes())
