"""Calage des mots : Whisper donne les instants réels, alignés sur les mots du texte affiché."""
import json, re, sys, subprocess, unicodedata, difflib, numpy as np
from faster_whisper import WhisperModel
vdir = sys.argv[1]
from lib import show_words
m = WhisperModel("small", device="cpu", compute_type="int8")
def nw(w):
    s = unicodedata.normalize("NFD", w.lower()); s = "".join(c for c in s if unicodedata.category(c) != "Mn")
    s = re.sub(r"[^a-z0-9]", "", s)
    return {"vingt": "20", "deux": "2", "quatre": "4", "postit": "postit"}.get(s, s)
def load(p):
    b = subprocess.check_output(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-ac", "1", "-ar", "16000", "-"]); return np.frombuffer(b, dtype=np.float32)
res = []
for i in range(len(json.load(open("script.json")))):
    a = load(f"{vdir}/{i:02d}_t.wav"); dur = len(a) / 16000
    seg, _ = m.transcribe(a, language="fr", beam_size=3, word_timestamps=True)
    ww = [(nw(w.word), w.start, w.end) for s in seg for w in s.words if nw(w.word)]
    sw = show_words(i); sn = [nw(w) for w in sw]
    t = [None] * len(sw)
    sm = difflib.SequenceMatcher(None, sn, [x[0] for x in ww], autojunk=False)
    for a0, b0, n in sm.get_matching_blocks():
        for k in range(n): t[a0 + k] = (ww[b0 + k][1], ww[b0 + k][2])
    # interpolation des mots non reconnus
    known = [k for k, v in enumerate(t) if v]
    if not known: t = [(dur * k / len(sw), dur * (k + 1) / len(sw)) for k in range(len(sw))]
    else:
        for k in range(len(sw)):
            if t[k]: continue
            prev = max([j for j in known if j < k], default=None); nxt = min([j for j in known if j > k], default=None)
            lo = t[prev][1] if prev is not None else 0.0; hi = t[nxt][0] if nxt is not None else dur
            gaps = [j for j in range(len(sw)) if t[j] is None and (prev is None or j > prev) and (nxt is None or j < nxt)]
            idx = gaps.index(k); w = (hi - lo) / len(gaps)
            t[k] = (lo + idx * w, lo + (idx + 1) * w)
    res.append(t); print(i, "reconnus", len(known), "/", len(sw), flush=True)
json.dump(res, open("align.json", "w"))
