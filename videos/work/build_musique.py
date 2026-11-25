"""Vidéo 1 finale sans voix : les images validées + la musique de fond (valse-musette synthétique, discrète)."""
import os, subprocess, wave
import numpy as np
from numpy.fft import rfft, irfft
import build_silent as bs
from lib import FPS

HERE = os.path.dirname(os.path.abspath(__file__)); SR = 44100


def musique(total):
    bpm = 112; beat = 60 / bpm
    prog = [(130.81, [261.63, 329.63, 392.0]), (98.0, [246.94, 293.66, 392.0]), (110.0, [261.63, 329.63, 440.0]), (87.31, [261.63, 349.23, 440.0])]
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
    sp = rfft(mus); fr = np.fft.rfftfreq(len(mus), 1 / SR); sp[fr > 3200] *= 0.2; mus = irfft(sp, len(mus))
    mus /= np.max(np.abs(mus)) + 1e-9
    t = np.arange(len(mus)) / SR
    fade = np.minimum(1, t / 0.5) * np.minimum(1, np.maximum(0, total - t) / 1.2)
    return (mus * fade * 0.35)[:int(total * SR)]   # niveau discret : de la place pour la voix qu'on ajoutera


def main():
    tl, total = bs.timeline()
    m = musique(total); pcm = (m * 32767).astype(np.int16)
    out_dir = os.path.join(HERE, "..", "2026-11-25")
    wav = os.path.join(out_dir, "musique.wav")
    with wave.open(wav, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes(pcm.tobytes())
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "1080x1920", "-r", str(FPS), "-i", "-", "-i", wav,
                          "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart",
                          os.path.join(out_dir, "video-1.mp4")], stdin=subprocess.PIPE)
    for i in range(int(total * FPS)): p.stdin.write(bs.render(i / FPS, tl).tobytes())
    p.stdin.close(); p.wait(); print("ok", round(total, 1))


if __name__ == "__main__":
    main()
