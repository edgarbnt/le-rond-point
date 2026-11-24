#!/usr/bin/env bash
# Outil unique pour piloter Godot en ligne de commande (local, CI, Claude Code).
#   tools/godot.sh test                         lance les tests automatiques
#   tools/godot.sh shot sortie.png [--args]     capture d'écran (écran virtuel xvfb)
#   tools/godot.sh run                          lance le jeu (avec écran)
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
    xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" --rendering-driver opengl3 --resolution 1280x720 \
      --path "$ROOT" -- --screenshot="$out" "$@" 2>&1 | grep -v -E "ALSA|audio|^\s*at: " || true
    [ -f "$out" ] && echo "Capture : $out" ;;
  run) ensure; "$BIN" --path "$ROOT" ;;
  *) sed -n '2,6p' "$0" ;;
esac
