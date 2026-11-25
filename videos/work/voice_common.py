import json, re, unicodedata, subprocess, numpy as np
W = "/home/user/le-rond-point/videos/work/"
N = json.load(open(W + "narration.json"))
def norm(s):
    s = unicodedata.normalize("NFD", s.lower()); s = "".join(c for c in s if unicodedata.category(c) != "Mn")
    for a, b in [("vingt", "20"), ("deux", "2"), ("quatre", "4"), ("post-it", "postit"), ("-", " "), ("de a", "da")]: s = s.replace(a, b)
    return re.sub(r"[^a-z0-9]", "", s)
def nw(w):
    s = unicodedata.normalize("NFD", w.lower()); s = "".join(c for c in s if unicodedata.category(c) != "Mn")
    s = re.sub(r"[^a-z0-9]", "", s)
    return {"vingt": "20", "deux": "2", "quatre": "4"}.get(s, s)
def load16(p):
    b = subprocess.check_output(["ffmpeg", "-v", "error", "-i", p, "-f", "f32le", "-ac", "1", "-ar", "16000", "-"]); return np.frombuffer(b, dtype=np.float32)
