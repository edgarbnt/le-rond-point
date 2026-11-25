"""Vidéo 1 finale : images validées + musique + sous-titres (timing prévu du texte ; à recaler sur la vraie voix)."""
import os, subprocess
import build_silent as bs
import build_voice as bv
from lib import FPS

HERE = os.path.dirname(os.path.abspath(__file__))


def main():
    tl, total = bs.timeline()
    starts = bv.sentence_starts(tl); CH = bv.chunks(starts)
    out_dir = os.path.join(HERE, "..", "2026-11-25")
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", "1080x1920", "-r", str(FPS), "-i", "-",
                          "-i", os.path.join(out_dir, "musique.wav"), "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
                          "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", os.path.join(out_dir, "video-1.mp4")], stdin=subprocess.PIPE)
    for i in range(int(total * FPS)):
        t = i / FPS; img = bs.render(t, tl); bv.caption(img, t, CH); p.stdin.write(img.tobytes())
    p.stdin.close(); p.wait()
    def ts(x): return "%02d:%02d:%06.3f" % (x // 3600, x % 3600 // 60, x % 60)
    with open(os.path.join(out_dir, "sous-titres.srt"), "w") as f:
        f.write("\n".join(f"{k}\n{ts(ch[0][1]).replace('.', ',')} --> {ts(ch[-1][2]).replace('.', ',')}\n{' '.join(w for w, _, _ in ch)}\n" for k, (i, ch) in enumerate(CH, 1)))
    print("ok", round(total, 1))


if __name__ == "__main__":
    main()
