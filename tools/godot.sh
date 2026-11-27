#!/usr/bin/env bash
# Outil unique pour piloter Godot en ligne de commande (local, CI, Claude Code).
#   tools/godot.sh test                         lance les tests automatiques
#   tools/godot.sh shot sortie.png [--args]     capture d'écran (écran virtuel xvfb ; SHOT_SIZE=1920x1080 pour changer la taille)
#   tools/godot.sh run                          lance le jeu (avec écran)
#   tools/godot.sh coop-test                    lance un hôte + un client en local et vérifie la coop
#   tools/godot.sh captures [dossier]           série de captures de référence (lieux, menu, rôles, expressions, ambiances, interface, objets)
#   tools/godot.sh journaux                     affiche le dernier journal de partie
#   tools/godot.sh import                       importe les ressources
set -euo pipefail
GODOT_VERSION="4.5-stable"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="$ROOT/.tools/godot"
BIN="$DIR/Godot_v${GODOT_VERSION}_linux.x86_64"

ensure() {
  if [ ! -x "$BIN" ]; then
    mkdir -p "$DIR"
    tmp="$(mktemp -d)"
    echo "Téléchargement de Godot ${GODOT_VERSION}…" >&2
    curl -sSL -o "$tmp/godot.zip" "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_linux.x86_64.zip"
    unzip -oq "$tmp/godot.zip" -d "$DIR"
    rm -rf "$tmp"
  fi
}

import() { "$BIN" --headless --path "$ROOT" --import >/dev/null 2>&1 || true; }

cmd="${1:-help}"; shift || true
case "$cmd" in
  import) ensure; import ;;
  test) ensure; import; "$BIN" --headless --path "$ROOT" -s res://tests/run_tests.gd ;;
  shot)
    ensure; import
    out="$(realpath -m "${1:-$ROOT/.tools/shot.png}")"; shift || true
    size="${SHOT_SIZE:-1280x720}"  # ex. SHOT_SIZE=1920x1080 tools/godot.sh shot …
    xvfb-run -a -s "-screen 0 ${size}x24" "$BIN" --rendering-driver opengl3 --resolution "$size" \
      --path "$ROOT" -- --screenshot="$out" "$@" 2>&1 | grep -v -E "ALSA|audio|^\s*at: " || true
    [ -f "$out" ] && echo "Capture : $out" ;;
  coop-test)
    ensure; import
    logs="$(mktemp -d)"
    "$BIN" --headless --path "$ROOT" -- --host --net-report=11 --expect-players=2 --expression=fier --expect-expression=panique --budget=123000 --dire=4 --expect-dialogue --pousser=3.5 --expect-objets=13 --expect-pousse --expect-porte --expect-lancer --quit-at=13 >"$logs/hote.txt" 2>&1 &
    host_pid=$!
    sleep 2
    "$BIN" --headless --path "$ROOT" -- --join=127.0.0.1 --autowalk=3 --net-report=7.5 --expect-players=2 --expression=panique --expect-expression=fier --expect-budget=123000 --expect-dialogue --expect-objets=13 --expect-pousse --prendre=3.6 --expect-porte --lancer=4.8 --expect-lancer --quit-at=10 >"$logs/client.txt" 2>&1 || true
    wait "$host_pid" || true
    echo "--- hôte";   grep -E "RAPPORT|COOP|OBJET_TEST|LANCER_TEST|PORTE|prend|lance|attrape|ERROR" "$logs/hote.txt" || true
    echo "--- client"; grep -E "RAPPORT|COOP|OBJET_TEST|LANCER_TEST|PORTE|prend|lance|attrape|ERROR" "$logs/client.txt" || true
    # la chemise poussée par l'hôte est au même endroit chez l'hôte et chez le client (écart < 0,3 m)
    obj() { grep -o "OBJET_TEST [-0-9.]* [-0-9.]* [-0-9.]*" "$1" | head -1 | cut -d' ' -f2-; }
    ecart="$(echo "$(obj "$logs/hote.txt") $(obj "$logs/client.txt")" | awk 'NF == 6 { printf "%.3f", sqrt(($1-$4)^2 + ($2-$5)^2 + ($3-$6)^2) }')"
    echo "--- objet poussé : écart hôte / client = ${ecart:-inconnu} m"
    objets_ok="$(awk -v e="${ecart:-99}" 'BEGIN { print (e < 0.3 ? "oui" : "non") }')"
    # l'objet lancé par le client est au même endroit chez l'hôte et chez le client (écart < 0,3 m)
    lan() { grep -o "LANCER_TEST [-0-9.]* [-0-9.]* [-0-9.]*" "$1" | head -1 | cut -d' ' -f2-; }
    ecart_l="$(echo "$(lan "$logs/hote.txt") $(lan "$logs/client.txt")" | awk 'NF == 6 { printf "%.3f", sqrt(($1-$4)^2 + ($2-$5)^2 + ($3-$6)^2) }')"
    echo "--- objet lancé par le client : écart hôte / client = ${ecart_l:-inconnu} m"
    lancer_ok="$(awk -v e="${ecart_l:-99}" 'BEGIN { print (e < 0.3 ? "oui" : "non") }')"
    grep -q "COOP OK" "$logs/hote.txt" && grep -q "COOP OK" "$logs/client.txt" && [ "$objets_ok" = "oui" ] && [ "$lancer_ok" = "oui" ] && echo "Coop : OK" || { echo "Coop : ÉCHEC"; exit 1; } ;;
  captures)
    ensure; import
    dir="$(realpath -m "${1:-$ROOT/.tools/captures}")"; mkdir -p "$dir"
    "$0" shot "$dir/01-place.png" --shot-at=1.5 >/dev/null
    "$0" shot "$dir/02-mairie.png" --spawn=0,1 --autowalk=3 >/dev/null
    "$0" shot "$dir/03-carrefour.png" --spawn=5,6 --yaw=0.8 --shot-at=1.5 >/dev/null
    "$0" shot "$dir/04-menu.png" --menu --shot-at=1 >/dev/null
    "$0" shot "$dir/05-roles.png" --vitrine --spawn=-6,6 --shot-at=1 >/dev/null
    "$0" shot "$dir/06-expressions.png" --vitrine=expressions --spawn=-6,6 --shot-at=1 >/dev/null
    "$0" shot "$dir/07-matin-elections.png" --saison=elections --heure=8:30 --yaw=0.5 --shot-at=1.5 >/dev/null
    "$0" shot "$dir/08-fin-apres-midi-travaux.png" --saison=travaux --heure=16:45 --yaw=0.5 --shot-at=1.5 >/dev/null
    "$0" shot "$dir/09-midi-reception.png" --saison=reception --heure=12:30 --yaw=0.5 --shot-at=1.5 >/dev/null
    "$0" shot "$dir/10-interface.png" --dire=0.5 --cocher=1 --action="Remettre le plan de situation" --yaw=0.3 --shot-at=4 >/dev/null
    "$0" shot "$dir/11-objets-mairie.png" --spawn=0.3,-4.9 --shot-at=2.5 --sans-interface >/dev/null
    "$0" shot "$dir/12-porter.png" --porter=maire_tampon,conseil_vert,maire_rose,carrefour_orange --yaw=0.7 --shot-at=2 >/dev/null
    "$0" shot "$dir/13-viser.png" --porter=maire_rose --viser=0.3 --face=0.9 --shot-at=2 >/dev/null
    ls "$dir" ;;
  journaux)
    d="$HOME/.local/share/godot/app_userdata/Le Rond-Point/logs"
    f="$(ls -t "$d"/*.log 2>/dev/null | head -1)"; [ -n "$f" ] && { echo "$f"; cat "$f"; } || echo "Aucun journal." ;;
  run) ensure; "$BIN" --path "$ROOT" ;;
  *) sed -n '2,6p' "$0" ;;
esac
