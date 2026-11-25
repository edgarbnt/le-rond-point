#!/usr/bin/env bash
# Captures du jeu pour une vidéo. Tout va dans <dossier>/raw/ (non suivi par git).
#   capture.sh still   <dossier> <nom> [options du jeu]          image 1920x1080       → raw/<nom>.png
#   capture.sh still4k <dossier> <nom> [options du jeu]          image 3840x2160       → raw/<nom>.png  (pour zoomer sur l'interface)
#   capture.sh clip    <dossier> <nom> <secondes> [options]      vidéo 1920x1080 30 i/s → raw/<nom>/0001.png, 0002.png…
# Options du jeu (voir docs/videos.md) : --solo --autowalk=S --spawn=x,z --yaw=R --saison=… --heure=8:30 --cocher=N --action="…"
#   --vitrine --vitrine=expressions --menu --sans-interface --shot-at=S --expression=…
# Un clip de 4 s demande ~2 min de calcul (rendu logiciel) : restez court. Les ~10 premières images d'un clip sont sautées au montage.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
mode="$1"; dir="$2"; name="$3"; shift 3
mkdir -p "$dir/raw"; dir="$(cd "$dir" && pwd)"
BIN="$ROOT/.tools/godot/Godot_v4.5-stable_linux.x86_64"
case "$mode" in
  still)   SHOT_SIZE=1920x1080 "$ROOT/tools/godot.sh" shot "$dir/raw/$name.png" "$@" ;;
  still4k) SHOT_SIZE=3840x2160 "$ROOT/tools/godot.sh" shot "$dir/raw/$name.png" "$@" ;;
  clip)
    secs="$1"; shift
    "$ROOT/tools/godot.sh" import
    frames=$(( ${secs%.*} * 30 ))
    xvfb-run -a -s "-screen 0 1920x1080x24" "$BIN" --rendering-driver opengl3 --resolution 1920x1080 --path "$ROOT" \
      --write-movie "$dir/raw/$name.avi" --fixed-fps 30 --quit-after "$frames" -- --solo --quit-at="$secs" "$@" >/dev/null 2>&1 || true
    mkdir -p "$dir/raw/$name"
    ffmpeg -v error -y -i "$dir/raw/$name.avi" -vf fps=30 "$dir/raw/$name/%04d.png"
    rm -f "$dir/raw/$name.avi"
    echo "Clip : $dir/raw/$name ($(ls "$dir/raw/$name" | wc -l) images)" ;;
  *) sed -n '2,8p' "$0"; exit 1 ;;
esac
