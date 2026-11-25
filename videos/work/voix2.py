import json, wave, os, subprocess, sys
from piper import PiperVoice, SynthesisConfig
out="voix_pierre"; os.makedirs(out,exist_ok=True)
v=PiperVoice.load("essais/fr_FR-upmc-medium.onnx")
cfg=SynthesisConfig(speaker_id=1,length_scale=0.95)
durs=[]
for i,t in enumerate(json.load(open("script.json"))):
    raw=f"{out}/{i:02d}.wav"
    with wave.open(raw,"wb") as w: v.synthesize_wav(t,w,syn_config=cfg)
    # détourage du silence puis accélération x1.5 (hauteur conservée)
    subprocess.check_call(["ffmpeg","-v","error","-y","-i",raw,"-af","silenceremove=start_periods=1:start_threshold=-45dB,areverse,silenceremove=start_periods=1:start_threshold=-45dB,areverse,atempo=1.5","-ar","44100","-ac","1",f"{out}/{i:02d}_t.wav"])
    durs.append(float(subprocess.check_output(["ffprobe","-v","error","-show_entries","format=duration","-of","csv=p=0",f"{out}/{i:02d}_t.wav"])))
json.dump(durs,open("durees.json","w")); print([round(d,2) for d in durs], round(sum(durs),1))
