import json, sys, wave
from piper import PiperVoice, SynthesisConfig
name = sys.argv[1]; scale=float(sys.argv[2])
v = PiperVoice.load(f"/home/user/le-rond-point/videos/voix/fr_FR-{name}-medium.onnx")
cfg = SynthesisConfig(length_scale=scale, noise_scale=0.8, noise_w_scale=0.9)
import os; os.makedirs(f"voix_{name}", exist_ok=True)
for i, t in enumerate(json.load(open("script.json"))):
    with wave.open(f"voix_{name}/{i:02d}.wav","wb") as w:
        v.synthesize_wav(t, w, syn_config=cfg)
print("ok")
