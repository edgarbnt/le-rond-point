#!/usr/bin/env python3
"""Monte une vidéo à partir d'un plan JSON (voir docs/videos.md).
  render.py videos/2026-11-26/plan.json            → video.mp4, sous-titres.srt, titre.txt, description.md
  render.py plan.json --still 1.5 6 12             → images de contrôle dans _check/ (à REGARDER avant de rendre)
  render.py plan.json --check                      → chronologie et avertissements, sans rendre"""
import argparse, json, os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from vidlib import *
import shots as S
import music

MIN_S, MAX_S = 20.0, 45.0


def build(plan):
    """Liste de plans : (nom, début, fin, spec, rôle). L'intro porte le titre ; la fin est une carte « À demain »."""
    items = []; t = 0.0
    intro = dict(plan.get("intro") or {"type": "card", "color": "bleu", "logo": True, "heading": ""})
    d = float(intro.get("dur", 3.4)); items.append(("intro", t, t + d, intro, "intro")); t += d
    for i, sh in enumerate(plan["shots"]):
        d = float(sh["dur"]); items.append(("plan %d" % (i + 1), t, t + d, sh, "shot")); t += d
    out = dict(plan.get("outro") or {}); d = float(out.get("dur", 2.2))
    items.append(("fin", t, t + d, {"type": "card", "color": "bleu", "logo": True, "heading": out.get("text", "À DEMAIN"), "dur": d}, "outro"))
    return items, t + d


def parts_of(sh):
    c = sh.get("caption")
    return [] if not c else ([c] if isinstance(c, str) else list(c))


def captions(items):
    """[(début, fin, texte)] : les parties d'un sous-titre se partagent le plan à égalité."""
    out = []
    for name, a, b, sh, role in items:
        ps = parts_of(sh)
        if not ps: continue
        lo, hi = a + 0.2, b - 0.1; w = (hi - lo) / len(ps)
        for k, p in enumerate(ps): out.append((lo + k * w, lo + (k + 1) * w, p))
    return out


def check(plan, items, total):
    warn = []
    if not MIN_S <= total <= MAX_S: warn.append("durée %.1f s : elle doit être entre %d et %d s" % (total, MIN_S, MAX_S))
    for a, b, txt in captions(items):
        plain = txt.replace("*", ""); need = 0.8 + len(plain) / 16.0
        if len(plain) > 70: warn.append("sous-titre trop long (%d car.) : %s" % (len(plain), plain))
        if b - a < need - 0.05: warn.append("sous-titre trop vite (%.1f s, il en faut %.1f) : %s" % (b - a, need, plain))
    for name, a, b, sh, role in items:
        if role == "shot" and b - a < 1.8: warn.append("%s dure %.1f s (< 1,8 s)" % (name, b - a))
        if role == "shot" and sh.get("type") not in S.SHOTS: warn.append("%s : type inconnu %r" % (name, sh.get("type")))
        if role == "shot" and sh.get("label") and "caption" not in sh: pass
    if "claude" in json.dumps(plan, ensure_ascii=False).lower(): warn.append("le plan mentionne « claude » : interdit")
    return warn


def frame(items, t, base, plan, caps):
    for name, a, b, sh, role in items:
        if a <= t < b: break
    else:
        name, a, b, sh, role = items[-1]; t = b - 0.01
    lt, d = t - a, b - a
    img = S.SHOTS[sh.get("type", "card")](sh, lt, d, base)
    if role == "intro": S.title_overlay(img, int(plan["day"]), plan["title"])
    elif role == "shot" and sh.get("label"): S.label(img, sh["label"])
    for ca, cb, txt in caps:
        if ca <= t < cb: S.caption(img, txt); break
    return img


def srt(caps):
    def ts(x): return "%02d:%02d:%06.3f" % (x // 3600, x % 3600 // 60, x % 60)
    return "\n".join("%d\n%s --> %s\n%s\n" % (k, ts(a).replace(".", ","), ts(b).replace(".", ","), c.replace("*", "")) for k, (a, b, c) in enumerate(caps, 1))


def main():
    ap = argparse.ArgumentParser(); ap.add_argument("plan"); ap.add_argument("--still", nargs="*", type=float); ap.add_argument("--check", action="store_true"); ap.add_argument("--force", action="store_true")
    a = ap.parse_args()
    plan = json.load(open(a.plan)); base = os.path.dirname(os.path.abspath(a.plan))
    items, total = build(plan); caps = captions(items); warns = check(plan, items, total)
    for name, s, e, sh, role in items: print("%5.1f - %5.1f  %-8s %s %s" % (s, e, name, sh.get("type", ""), (parts_of(sh) or [""])[0][:50]))
    print("durée totale : %.1f s" % total)
    for w in warns: print("AVERTISSEMENT :", w)
    if a.check: return 1 if warns else 0
    if a.still is not None:
        os.makedirs(os.path.join(base, "_check"), exist_ok=True)
        for t in (a.still or [it[1] + (it[2] - it[1]) / 2 for it in items]):
            frame(items, t, base, plan, caps).save(os.path.join(base, "_check", "t%05.1f.png" % t)); print("image", t)
        return 0
    if warns and not a.force: print("Rendu annulé (corriger ou --force)."); return 1
    wav = os.path.join(base, "_musique.wav"); music.write_wav(wav, music.make(total, plan.get("date", "")))
    out = os.path.join(base, "video.mp4")
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "%dx%d" % (W, H), "-r", str(FPS), "-i", "-", "-i", wav,
                          "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k", "-shortest", "-movflags", "+faststart", out], stdin=subprocess.PIPE)
    for i in range(int(total * FPS)): p.stdin.write(frame(items, i / FPS, base, plan, caps).tobytes())
    p.stdin.close(); p.wait(); os.remove(wav)
    open(os.path.join(base, "sous-titres.srt"), "w").write(srt(caps))
    title = "Jour %d pour développer un jeu : aujourd'hui, %s" % (plan["day"], plan["title"])
    open(os.path.join(base, "titre.txt"), "w").write(title + "\n")
    desc = plan.get("description") or ""
    open(os.path.join(base, "description.md"), "w").write(desc.strip() + "\n\nLe jeu est en développement.\n")
    print("ok", out); return 0


if __name__ == "__main__":
    sys.exit(main())
