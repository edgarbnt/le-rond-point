#!/usr/bin/env bash
# Captures du jeu pour la vidéo 1 (stills 1920x1080 + clips)
cd /home/user/le-rond-point
O=videos/work/raw
export SHOT_SIZE=1920x1080
BIN=.tools/godot/Godot_v4.5-stable_linux.x86_64
clip() { # nom frames args...
  n=$1; f=$2; shift 2
  xvfb-run -a -s "-screen 0 1920x1080x24" $BIN --rendering-driver opengl3 --resolution 1920x1080 --path . \
    --write-movie $O/$n.avi --fixed-fps 30 --quit-after $f -- "$@" >/dev/null 2>&1
}
tools/godot.sh shot $O/menu.png --menu --shot-at=1 >/dev/null &
tools/godot.sh shot $O/roles.png --vitrine --spawn=-6,6 --shot-at=1 >/dev/null &
tools/godot.sh shot $O/expr.png --vitrine=expressions --spawn=-6,6 --shot-at=1 >/dev/null &
wait
tools/godot.sh shot $O/ui.png --cocher=2 --action="Tamponner" --saison=elections --heure=8:30 --yaw=0.5 --shot-at=3 >/dev/null &
tools/godot.sh shot $O/travaux.png --saison=travaux --heure=16:45 --yaw=0.5 --shot-at=1.5 >/dev/null &
tools/godot.sh shot $O/reception.png --saison=reception --heure=12:30 --yaw=0.5 --shot-at=1.5 >/dev/null &
wait
clip c1 120 --solo --sans-interface --spawn=5,6 --yaw=0.8 --autowalk=3.5 --saison=elections --heure=8:30 --quit-at=4 &
clip c2 120 --solo --spawn=0,1 --autowalk=3.5 --saison=elections --heure=8:30 --quit-at=4 &
wait
echo FINI > $O/fini.txt
