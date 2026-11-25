import sys, os, json, difflib, subprocess
from faster_whisper import WhisperModel
from voice_common import *
cand, out, speed = sys.argv[1], sys.argv[2], sys.argv[3]
ONLY = [int(x) for x in sys.argv[4].split(",")] if len(sys.argv) > 4 else None
m = WhisperModel("small", device="cpu", compute_type="int8")
os.makedirs(W + out, exist_ok=True); durs = []; rep = []
for i, n in enumerate(N):
    if ONLY is not None and i not in ONLY:
        d = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", f"{W}{out}/{i:02d}.wav"])) - 0.12
        durs.append(d); continue
    best = None
    for f in sorted(x for x in os.listdir(W + cand) if x.startswith("%02d_" % i)):
        a = load16(f"{W}{cand}/{f}"); dur = len(a) / 16000
        seg, _ = m.transcribe(a, language="fr", beam_size=3); txt = " ".join(s.text for s in seg).strip()
        ref = norm(n["show"]); got = norm(txt)
        score = difflib.SequenceMatcher(None, ref, got).ratio()
        if n["must"] and n["must"] not in got: score -= 1
        # une prise bien plus longue que le texte = bégaiement ou charabia
        score -= 0.04 * max(0.0, dur - (len(n["show"]) / 12.0 + 1.0))
        print(i, f, round(score, 3), round(dur, 1), "|", txt[:70], flush=True)
        if best is None or score > best[0]: best = (score, f, txt)
    src = f"{W}{cand}/{best[1]}"; dst = f"{W}{out}/{i:02d}.wav"
    subprocess.check_call(["ffmpeg", "-v", "error", "-y", "-i", src, "-af",
        f"silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,atempo={speed},apad=pad_dur=0.12",
        "-ar", "44100", "-ac", "1", dst])
    d = float(subprocess.check_output(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", dst])) - 0.12
    durs.append(d); rep.append((i, best[1], round(best[0], 3), best[2]))
    print("=> choisi", i, best[1], round(best[0], 3), flush=True)
json.dump(durs, open(W + "durees_v2.json", "w")); json.dump(rep, open(W + "choix_v2.json", "w"), ensure_ascii=False)
print("total", round(sum(durs), 1))
