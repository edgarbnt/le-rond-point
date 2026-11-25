#!/usr/bin/env bash
cd /home/user/le-rond-point
O=videos/work/raw
export SHOT_SIZE=3840x2160
tools/godot.sh shot $O/roles4k.png --vitrine --spawn=-6,6 --shot-at=1 >/dev/null
tools/godot.sh shot $O/ui4k.png --cocher=2 --action="Tamponner" --saison=elections --heure=8:30 --yaw=0.5 --shot-at=3 >/dev/null
tools/godot.sh shot $O/expr4k.png --vitrine=expressions --spawn=-6,6 --shot-at=1 >/dev/null
echo FINI > $O/fini4k.txt
