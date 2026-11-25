import sys, json, difflib
from faster_whisper import WhisperModel
from voice_common import *
vdir = sys.argv[1]
m = WhisperModel("small", device="cpu", compute_type="int8")
res = []
for i, n in enumerate(N):
    a = load16(f"{W}{vdir}/{i:02d}.wav"); dur = len(a) / 16000 - 0.12
    seg, _ = m.transcribe(a, language="fr", beam_size=3, word_timestamps=True)
    ww = [(nw(w.word), w.start, w.end) for s in seg for w in s.words if nw(w.word)]
    sw = n["show"].split(); sn = [nw(w) for w in sw]
    t = [None] * len(sw)
    sm = difflib.SequenceMatcher(None, sn, [x[0] for x in ww], autojunk=False)
    for a0, b0, k in sm.get_matching_blocks():
        for j in range(k): t[a0 + j] = (min(ww[b0 + j][1], dur), min(ww[b0 + j][2], dur))
    known = [k for k, v in enumerate(t) if v]
    if not known: t = [(dur * k / len(sw), dur * (k + 1) / len(sw)) for k in range(len(sw))]
    else:
        for k in range(len(sw)):
            if t[k]: continue
            prev = max([j for j in known if j < k], default=None); nxt = min([j for j in known if j > k], default=None)
            lo = t[prev][1] if prev is not None else 0.0; hi = t[nxt][0] if nxt is not None else dur
            gaps = [j for j in range(len(sw)) if t[j] is None and (prev is None or j > prev) and (nxt is None or j < nxt)]
            idx = gaps.index(k); w = (hi - lo) / len(gaps); t[k] = (lo + idx * w, lo + (idx + 1) * w)
    res.append(t); print(i, "reconnus", len(known), "/", len(sw), flush=True)
json.dump(res, open(W + "align_v2.json", "w"))
