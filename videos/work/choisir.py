import json, subprocess, re, sys, difflib, unicodedata, numpy as np, os
from faster_whisper import WhisperModel
cand, out = sys.argv[1], sys.argv[2]; speed = sys.argv[3] if len(sys.argv) > 3 else "1.2"
m = WhisperModel("small", device="cpu", compute_type="int8")
S = json.load(open("script.json"))
def norm(s):
    s = unicodedata.normalize("NFD", s.lower()); s = "".join(c for c in s if unicodedata.category(c) != "Mn")
    for a, b in [("vingt", "20"), ("deux cent trente et un", "231"), ("l 231", "l231"), ("deux", "2"), ("quatre", "4"), ("post-it", "postit"), ("-", " ")]: s = s.replace(a, b)
    return re.sub(r"[^a-z0-9]", "", s)
def load(p):
    b = subprocess.check_output(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-ac", "1", "-ar", "16000", "-"]); return np.frombuffer(b, dtype=np.float32)
os.makedirs(out, exist_ok=True); durs = []
for i, t in enumerate(S):
    best = None
    for f in sorted(x for x in os.listdir(cand) if x.startswith("%02d_" % i)):
        a = load(f"{cand}/{f}"); dur = len(a) / 16000
        seg, _ = m.transcribe(a, language="fr", beam_size=3); txt = " ".join(s.text for s in seg)
        score = difflib.SequenceMatcher(None, norm(t), norm(txt)).ratio() - 0.02 * max(0, dur - len(t) / 13.0)
        must = {2: "rondpoint", 5: "maire", 6: "secretaire", 7: "agent", 8: "adjoint", 10: "cubes", 12: "postit", 14: "fiche"}.get(i)
        if must and must not in norm(txt): score -= 1
        print(i, f, round(score, 3), round(dur, 1), "|", txt.strip()[:70], flush=True)
        if best is None or score > best[0]: best = (score, f)
    src = f"{cand}/{best[1]}"; dst = f"{out}/{i:02d}_t.wav"
    subprocess.check_call(["ffmpeg", "-v", "error", "-y", "-i", src, "-af", f"silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,atempo={speed}", "-ar", "44100", "-ac", "1", dst])
    durs.append(float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", dst])))
    print("=> choisi", best[1], flush=True)
json.dump(durs, open(out + "_durees.json", "w")); print("total", sum(durs))
