"""Ajoute la voix et les sous-titres à la vidéo validée (les images ne changent pas).
Chaque phrase est posée au début de son plan ; si elle est plus longue que le plan, le plan est prolongé."""
import json, os, subprocess, sys, wave
import numpy as np
import build_silent as bs
from lib import W, H, FPS, font, rounded, YELLOW, PAPER, INK
from PIL import Image, ImageDraw
from voice_common import N, W as WD

HERE = os.path.dirname(os.path.abspath(__file__))
DUR = json.load(open(WD + "durees_v2.json")); ALIGN = json.load(open(WD + "align_v2.json"))
LEAD_IN = 0.15   # la voix démarre un peu après le début du plan
TAIL = 0.30      # et se termine un peu avant le changement de plan


def timeline():
    base = {name: d for name, d, fn in bs.SCENES}
    dur = dict(base)
    for i, n in enumerate(N):  # prolonge le dernier plan du groupe si la phrase déborde
        first, last = n["scenes"][0], n["scenes"][-1]
        span = sum(base[s] for s in n["scenes"])
        need = LEAD_IN + DUR[i] + TAIL
        if need > span: dur[last] = base[last] + (need - span)
    tl = []; t = 0.0
    for name, d0, fn in bs.SCENES:
        d = dur[name]; tl.append((name, t, t + d, d, fn)); t += d
    return tl, t


def sentence_starts(tl):
    start = {name: a for name, a, b, d, fn in tl}
    return [start[n["scenes"][0]] + LEAD_IN for n in N]


def chunks(starts):
    out = []
    for i, n in enumerate(N):
        words = n["show"].split(); cur = []
        for w, (a, b) in zip(words, ALIGN[i]):
            cur.append((w, starts[i] + a, starts[i] + b))
            if len(cur) >= 3 or sum(len(x[0]) for x in cur) + len(cur) - 1 >= 20 or w[-1] in ".:,?!":
                out.append((i, cur)); cur = []
        if cur: out.append((i, cur))
    return out


def caption(img, t, CH, y=1380):
    cur = None
    for k, (i, ch) in enumerate(CH):
        a = ch[0][1]
        nxt = CH[k + 1] if k + 1 < len(CH) else None
        b = nxt[1][0][1] if nxt and nxt[0] == i else ch[-1][2] + 0.35
        if a - 0.02 <= t < b: cur = ch; break
    if cur is None: return
    f = font("barlow", 120)
    words = [w.upper().rstrip(".,") if w[-1] in ".," else w.upper() for w, _, _ in cur]
    d = ImageDraw.Draw(Image.new("L", (1, 1)))
    sp = 28; ws = [d.textlength(w, font=f) for w in words]; total = sum(ws) + sp * (len(ws) - 1)
    if total > 920:
        f = font("barlow", int(120 * 920 / total)); ws = [d.textlength(w, font=f) for w in words]; total = sum(ws) + sp * (len(ws) - 1)
    ph = 180; pw = int(total + 90)
    pl = rounded((pw, ph), (0x1c, 0x1a, 0x18), 20); dd = ImageDraw.Draw(pl); x = 45
    for (w, s, e), word, wd in zip(cur, words, ws):
        active = s - 0.02 <= t < e + 0.02
        if active: dd.rounded_rectangle((x - 14, 20, x + wd + 14, ph - 20), 12, fill=YELLOW + (255,))
        dd.text((x, ph / 2 + 4), word, font=f, fill=(INK if active else PAPER) + (255,), anchor="lm"); x += wd + sp
    img.paste(pl, (int((1080 - pw) / 2), int(y - ph / 2)), pl)


def audio(starts, total):
    SR = 44100; out = np.zeros(int((total + 1) * SR))
    for i, st in enumerate(starts):
        w = wave.open(f"{WD}voix_v2/{i:02d}.wav"); x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768
        s = int(st * SR); out[s:s + len(x)] += x
    pcm = (np.clip(out[:int(total * SR)] * 0.95, -1, 1) * 32767).astype(np.int16)
    p = os.path.join(HERE, "mix_v2.wav")
    with wave.open(p, "wb") as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(SR); f.writeframes(pcm.tobytes())
    return p


def main():
    tl, total = timeline(); starts = sentence_starts(tl); CH = chunks(starts)
    if sys.argv[1] == "still":
        for x in sys.argv[2:]:
            img = bs.render(float(x), tl); caption(img, float(x), CH); img.save(os.path.join(HERE, "check_%05.2f.png" % float(x)))
        return
    wav = audio(starts, total)
    out = os.path.join(HERE, "..", "2026-11-25", "video-1.mp4")
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"1080x1920", "-r", str(FPS), "-i", "-", "-i", wav,
                          "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
                          "-af", "loudnorm=I=-14:TP=-1.5:LRA=9", "-shortest", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    for i in range(int(total * FPS)):
        t = i / FPS; img = bs.render(t, tl); caption(img, t, CH); p.stdin.write(img.tobytes())
    p.stdin.close(); p.wait()
    def ts(x): return "%02d:%02d:%06.3f" % (x // 3600, x % 3600 // 60, x % 60)
    with open(os.path.join(HERE, "..", "2026-11-25", "sous-titres.srt"), "w") as f:
        f.write("\n".join(f"{k}\n{ts(ch[0][1]).replace('.', ',')} --> {ts(ch[-1][2]).replace('.', ',')}\n{' '.join(w for w, _, _ in ch)}\n" for k, (i, ch) in enumerate(CH, 1)))
    open(os.path.join(HERE, "..", "2026-11-25", "texte-voix.txt"), "w").write("\n\n".join(n["show"] for n in N) + "\n")
    print("ok", out, round(total, 1))


if __name__ == "__main__":
    main()
