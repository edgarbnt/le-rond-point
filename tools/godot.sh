#!/usr/bin/env bash
# Outil unique pour piloter Godot en ligne de commande (local, CI, Claude Code).
#   tools/godot.sh test                         lance les tests automatiques
#   tools/godot.sh decor [assemblage]          contrôle géométrique du décor (traversées, flotte, scintille)
#   tools/godot.sh shot sortie.png [--args]     capture d'écran (écran virtuel xvfb ; SHOT_SIZE=1920x1080 pour changer la taille)
#   tools/godot.sh run                          lance le jeu (avec écran)
#   tools/godot.sh coop-test                    lance un hôte + un client en local et vérifie la coop
#   tools/godot.sh partie-a-deux                partie scriptée à 2 : passe, tampon, bousculade (SERIE=/dossier : captures)
#   tools/godot.sh partie-roles                 la partie démarre à 1, 2, 3 et 4 joueurs avec les bons rôles
#   tools/godot.sh partie-chapitre1             tout le chapitre 1 à 2, jusqu'à l'inauguration (SERIE=/dossier : captures ;
#                                               HEURE=22:00 : de nuit)
#   tools/godot.sh captures [dossier]           série de captures de référence (liste : tools/captures.json)
#   tools/godot.sh comparer [--noms N1,N2]      compare les captures à celles de main, pixel par pixel (ticket #164) :
#                                               rapport et images de différence dans .tools/captures/differences/
#   tools/godot.sh audit-interface [--noms N]   vérifie l'interface de chaque capture de référence, sans écran, en
#                                               1280×720, 1920×1080 et 2560×1080 (ticket #253) : aucun chevauchement,
#                                               rien hors de l'écran ; échoue s'il y a un défaut
#   tools/godot.sh journaux                    affiche le dernier journal de partie
#   tools/godot.sh exports                      les jeux à partager : Linux, Windows, Mac (build/*.tar.gz, *.zip)
#   tools/godot.sh film [dossier]              le joueur virtuel joue le début, filmé (vidéo, planches, rapport)
#   tools/godot.sh son                          refait les sons : bruitages, voix, musique (assets/sons)
#   tools/godot.sh import                       importe les ressources
set -euo pipefail
GODOT_VERSION="4.5-stable"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="$ROOT/.tools/godot"
PROJECT="${GODOT_PROJECT:-$ROOT}"  # le projet à lancer (la galerie des PR prend aussi les captures d'un checkout de main)
BIN="$DIR/Godot_v${GODOT_VERSION}_linux.x86_64"
# Un port réseau par lancement : deux tests de coop en même temps (copies de travail, agents) ne se mélangent pas.
export ROND_POINT_PORT="${ROND_POINT_PORT:-$((20000 + RANDOM % 20000))}"
# Rendu des captures (ticket #249) : le jeu est en Forward+ (Vulkan) ; ici, sans carte graphique, Vulkan est logiciel
# (lavapipe, paquet mesa-vulkan-drivers, installé au besoin). RENDU=compat : l'ancien rendu OpenGL, plus rapide.
if [ "${RENDU:-}" = "compat" ]; then
  RENDER=(--rendering-driver opengl3 --rendering-method gl_compatibility)
else
  RENDER=(--rendering-driver vulkan)
fi

ensure_vulkan() {
  [ "${RENDU:-}" = "compat" ] && return 0
  ls /usr/share/vulkan/icd.d/lvp_icd*.json >/dev/null 2>&1 && return 0
  echo "Installation de Vulkan logiciel (mesa-vulkan-drivers)…" >&2
  local sudo=""; [ "$(id -u)" != "0" ] && sudo="sudo"
  $sudo apt-get install -y -q mesa-vulkan-drivers >/dev/null 2>&1 \
    || { $sudo apt-get update -q >/dev/null 2>&1 && $sudo apt-get install -y -q mesa-vulkan-drivers >/dev/null 2>&1; } \
    || echo "Vulkan logiciel indisponible : relancer avec RENDU=compat" >&2
}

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

import() { "$BIN" --headless --path "$PROJECT" --import >/dev/null 2>&1 || true; }

cmd="${1:-help}"; shift || true
case "$cmd" in
  import) ensure; import ;;
  test) ensure; import; "$BIN" --headless --path "$ROOT" -s res://tests/run_tests.gd ;;
  shot)
    ensure; import
    out="$(realpath -m "${1:-$ROOT/.tools/shot.png}")"; shift || true
    size="${SHOT_SIZE:-1280x720}"  # ex. SHOT_SIZE=1920x1080 tools/godot.sh shot …
    # --fixed-fps : le temps du jeu avance à pas fixe, quelle que soit la vitesse de la machine (captures identiques)
    ensure_vulkan; xvfb-run -a -s "-screen 0 ${size}x24" "$BIN" "${RENDER[@]}" --resolution "$size" --fixed-fps 10 \
      --path "$PROJECT" -- --screenshot="$out" "$@" 2>&1 | grep -v -E "ALSA|audio|^\s*at: " || true
    [ -f "$out" ] && echo "Capture : $out" ;;
  banc)
    # le banc de mesure des performances (ticket #319) : tools/godot.sh banc [bas,moyen,haut] ; le rapport dans le journal
    # (lignes « BANC ») et user://banc.txt. Ici, le rendu est logiciel : seuls les appels et les triangles comptent.
    ensure; import
    lv="${1:-bas,moyen,haut}"; shift || true
    size="${SHOT_SIZE:-1920x1080}"
    ensure_vulkan; xvfb-run -a -s "-screen 0 ${size}x24" "$BIN" "${RENDER[@]}" --resolution "$size" \
      --path "$PROJECT" -- --banc="$lv" --jour=2 --heure=16:45 --sans-interface "$@" 2>&1 | grep -E "BANC|\[banc\]|ERROR" || true ;;
  decor)
    # le contrôle géométrique du décor (ticket #160) : traversées, pièces qui flottent, scintillement
    ensure; import
    "$BIN" --headless --path "$ROOT" -s res://tools/decor.gd -- "$@" 2>&1 | grep -v -E "^Godot Engine|^$" ;;
  coop-test)
    # 27 objets : les 26 du village et le ballon que Kévin envoie à l'hôte quand il sort (crescendo, ticket #404)
    ensure; import
    logs="$(mktemp -d)"
    "$BIN" --headless --path "$ROOT" -- --host --net-report=11 --expect-players=2 --expression=fier --expect-expression=panique --budget=123000 --popularite=61.5 --dire=4 --expect-dialogue --pousser=3.5 --expect-objets=27 --quete=rond_point --quete-avancer=4 --expect-quete=1 --chantier=creuser@3 --chantier-faits=1 --expect-chantier=1:1 --jour=3 --expect-jour=3 --expect-defi --equipe=Dominique:2:3 --expect-equipe --montrer=conseil_0:maire_rose --expect-conseil --remplir=maire_rose:signature --expect-document=secretariat_vert --expect-pousse --expect-lancer --bousculer --expect-chute --expect-tampon --expect-stats --assis=place_chaise --pousser-chaise=4 --expect-chaise --expect-emote --sans-betises --quit-at=13 >"$logs/hote.txt" 2>&1 &
    host_pid=$!
    sleep 2
    "$BIN" --headless --path "$ROOT" -- --join=127.0.0.1 --autowalk=3 --net-report=7.5 --expect-players=2 --expression=panique --expect-expression=fier --expect-budget=123000 --expect-dialogue --expect-objets=27 --expect-quete=1 --expect-chantier=1:1 --expect-jour=3 --expect-defi --equipe=Camille:4:1 --expect-equipe --expect-conseil --expect-document=secretariat_vert --expect-pousse --prendre=3.6 --signer=secretariat_vert@4.7 --prendre-aussi=secretariat_dateur --tamponner=4.6 --lancer=4.9 --expect-lancer --expect-chute --expect-tampon --expect-stats --expect-chaise --emote=montrer@5.2 --expect-emote --quitter-avec-hote --quit-at=30 >"$logs/client.txt" 2>&1 || true
    wait "$host_pid" || true
    echo "--- hôte";   grep -E "RAPPORT|COOP|OBJET_TEST|LANCER_TEST|PILE_TEST|CHUTE_TEST|TAMPON_TEST|STATS|CHAISE_TEST|EMOTE_TEST|DOC_TEST|QUETE_TEST|CHANTIER_TEST|JOUR_TEST|POPULARITE_TEST|DEFI_TEST|PETANQUE_TEST|EQUIPE_TEST|CONSEIL_TEST|PORTE|prend|lance|attrape|tombe|bouscule|lâche|tamponne|ERROR" "$logs/hote.txt" || true
    echo "--- client"; grep -E "RAPPORT|COOP|OBJET_TEST|LANCER_TEST|PILE_TEST|CHUTE_TEST|TAMPON_TEST|STATS|CHAISE_TEST|EMOTE_TEST|DOC_TEST|QUETE_TEST|CHANTIER_TEST|JOUR_TEST|POPULARITE_TEST|DEFI_TEST|PETANQUE_TEST|EQUIPE_TEST|CONSEIL_TEST|PORTE|prend|lance|attrape|tombe|bouscule|lâche|tamponne|ERROR" "$logs/client.txt" || true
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
    # la chaise de l'hôte (poussée, l'hôte assis dessus) est au même endroit chez l'hôte et chez le client (écart < 0,3 m)
    cha() { grep -o "CHAISE_TEST [-0-9.]* [-0-9.]* [-0-9.]*" "$1" | head -1 | cut -d' ' -f2-; }
    ecart_c="$(echo "$(cha "$logs/hote.txt") $(cha "$logs/client.txt")" | awk 'NF == 6 { printf "%.3f", sqrt(($1-$4)^2 + ($2-$5)^2 + ($3-$6)^2) }')"
    echo "--- chaise de l'hôte : écart hôte / client = ${ecart_c:-inconnu} m"
    chaise_ok="$(awk -v e="${ecart_c:-99}" 'BEGIN { print (e < 0.3 ? "oui" : "non") }')"
    # le repère de l'émote « montrer » du client est au même endroit chez l'hôte et chez lui
    emo() { grep -o "EMOTE_TEST [-0-9.]* [-0-9.]* [-0-9.]*" "$1" | head -1 | cut -d' ' -f2-; }
    ecart_e="$(echo "$(emo "$logs/hote.txt") $(emo "$logs/client.txt")" | awk 'NF == 6 { printf "%.3f", sqrt(($1-$4)^2 + ($2-$5)^2 + ($3-$6)^2) }')"
    echo "--- repère de l'émote du client : écart hôte / client = ${ecart_e:-inconnu} m"
    emote_ok="$(awk -v e="${ecart_e:-99}" 'BEGIN { print (e < 0.05 ? "oui" : "non") }')"
    # l'état des cases du document est le même chez l'hôte et chez le client
    doc() { grep -o "DOC_TEST .*" "$1" | head -1; }
    doc_ok="$([ -n "$(doc "$logs/hote.txt")" ] && [ "$(doc "$logs/hote.txt")" = "$(doc "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- cases du document identiques chez l'hôte et le client : $doc_ok"
    # la quête en cours est à la même étape chez l'hôte et chez le client (ticket #61)
    que() { grep -o "QUETE_TEST .*" "$1" | head -1; }
    quete_ok="$([ -n "$(que "$logs/hote.txt")" ] && [ "$(que "$logs/hote.txt")" = "$(que "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- étape de la quête identique chez l'hôte et le client : $quete_ok"
    # la popularité est la même chez l'hôte et chez le client (ticket #80)
    pop() { grep -o "POPULARITE_TEST .*" "$1" | head -1; }
    pop_ok="$([ -n "$(pop "$logs/hote.txt")" ] && [ "$(pop "$logs/hote.txt")" = "$(pop "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- popularité identique chez l'hôte et le client : $pop_ok"
    # le défi secret du client : l'hôte l'a tiré, le client voit celui-là (ticket #37)
    def() { grep -o "DEFI_TEST .*" "$1" | head -1; }
    defi_ok="$([ -n "$(def "$logs/hote.txt")" ] && [ "$(def "$logs/hote.txt")" != "DEFI_TEST ?" ] && [ "$(def "$logs/hote.txt")" = "$(def "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- défi secret du client identique chez l'hôte et chez lui : $defi_ok"
    # l'équipe (rôles, prénoms) est la même chez l'hôte et le client (ticket #90)
    equ() { grep -o "EQUIPE_TEST .*" "$1" | head -1; }
    equipe_ok="$([ -n "$(equ "$logs/hote.txt")" ] && [ "$(equ "$logs/hote.txt")" = "$(equ "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- équipe identique chez l'hôte et le client : $equipe_ok ($(equ "$logs/hote.txt"))"
    # les jauges des conseillers sont les mêmes chez l'hôte et le client (ticket #103)
    con() { grep -o "CONSEIL_TEST .*" "$1" | head -1; }
    conseil_ok="$([ -n "$(con "$logs/hote.txt")" ] && [ "$(con "$logs/hote.txt")" = "$(con "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- jauges des conseillers identiques chez l'hôte et le client : $conseil_ok"
    # la journée et la date sont les mêmes chez l'hôte et chez le client (ticket #76)
    jou() { grep -o "JOUR_TEST .*" "$1" | head -1; }
    jour_ok="$([ -n "$(jou "$logs/hote.txt")" ] && [ "$(jou "$logs/hote.txt")" = "$(jou "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- journée identique chez l'hôte et le client : $jour_ok"
    # les compteurs du client sont les mêmes chez l'hôte et chez lui
    st() { grep -o "STATS .*" "$1" | head -1; }
    stats_ok="$([ -n "$(st "$logs/hote.txt")" ] && [ "$(st "$logs/hote.txt")" = "$(st "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- statistiques identiques chez l'hôte et le client : $stats_ok"
    # l'objet lâché par le client bousculé est au même endroit chez l'hôte et chez le client (écart < 0,3 m)
    pil() { grep -o "CHUTE_TEST [-0-9.]* [-0-9.]* [-0-9.]*" "$1" | head -1 | cut -d' ' -f2-; }
    ecart_p="$(echo "$(pil "$logs/hote.txt") $(pil "$logs/client.txt")" | awk 'NF == 6 { printf "%.3f", sqrt(($1-$4)^2 + ($2-$5)^2 + ($3-$6)^2) }')"
    echo "--- objet lâché par le client bousculé : écart hôte / client = ${ecart_p:-inconnu} m"
    pile_ok="$(awk -v e="${ecart_p:-99}" 'BEGIN { print (e < 0.3 ? "oui" : "non") }')"
    # pétanque (ticket #38), dans une petite partie à part : l'hôte lance les 6 boules ; une boule au même endroit
    # (écart < 0,3 m) et la même ardoise chez l'hôte et le client
    "$BIN" --headless --path "$ROOT" -- --host --jour=2 --heure=12:30 --sans-cinematique --spawn=0.6,-0.8 --face=2.6 --petanque=1 \
      --net-report=12 --expect-players=2 --expect-petanque --partir-apres-rapport=3 --quit-at=40 >"$logs/hote2.txt" 2>&1 &
    host_pid=$!
    sleep 2
    "$BIN" --headless --path "$ROOT" -- --join=127.0.0.1 --net-report=10 --expect-players=2 --expect-petanque \
      --quitter-avec-hote --quit-at=40 >"$logs/client2.txt" 2>&1 || true
    wait "$host_pid" || true
    pet() { grep -o "PETANQUE_TEST [-0-9.]* [-0-9.]* [-0-9.]*" "$1" | head -1 | cut -d' ' -f2-; }
    ard() { grep -o "PETANQUE_TEST .*" "$1" | head -1 | sed 's/.*| //'; }
    ecart_b="$(echo "$(pet "$logs/hote2.txt") $(pet "$logs/client2.txt")" | awk 'NF == 6 { printf "%.3f", sqrt(($1-$4)^2 + ($2-$5)^2 + ($3-$6)^2) }')"
    echo "--- boule de pétanque : écart hôte / client = ${ecart_b:-inconnu} m ; ardoise : « $(ard "$logs/hote2.txt") » / « $(ard "$logs/client2.txt") »"
    petanque_ok="$(awk -v e="${ecart_b:-99}" 'BEGIN { print (e < 0.3 ? "oui" : "non") }')"
    [ "$(ard "$logs/hote2.txt")" = "$(ard "$logs/client2.txt")" ] || petanque_ok=non
    # partie reprise (ticket #94) : une journée finie en solo est enregistrée ; l'hôte la reprend, le client voit le
    # même budget et la journée suivante
    "$BIN" --headless --path "$ROOT" -- --solo --jour=2 --budget=111000 --fin-de-journee=1 --sauvegarde="$logs/partie.json" \
      --quit-at=4 >"$logs/solo3.txt" 2>&1 || true
    "$BIN" --headless --path "$ROOT" -- --host --reprendre --sauvegarde="$logs/partie.json" --net-report=8 --expect-players=2 \
      --expect-jour=3 --partir-apres-rapport=3 --quit-at=40 >"$logs/hote3.txt" 2>&1 &
    host_pid=$!
    sleep 2
    "$BIN" --headless --path "$ROOT" -- --join=127.0.0.1 --autowalk=2 --net-report=5 --expect-players=2 --expect-budget=111000 \
      --expect-jour=3 --quitter-avec-hote --quit-at=40 >"$logs/client3.txt" 2>&1 || true
    wait "$host_pid" || true
    reprise_ok="$(grep -q "COOP OK" "$logs/client3.txt" && grep -q "Partie reprise" "$logs/hote3.txt" && echo oui || echo non)"
    echo "--- partie reprise, vue par le client (journée 3, budget 111 000 €) : $reprise_ok"
    grep -q "COOP OK" "$logs/hote.txt" && grep -q "COOP OK" "$logs/client.txt" && [ "$objets_ok" = "oui" ] && [ "$lancer_ok" = "oui" ] && [ "$pile_ok" = "oui" ] && [ "$stats_ok" = "oui" ] && [ "$chaise_ok" = "oui" ] && [ "$emote_ok" = "oui" ] && [ "$doc_ok" = "oui" ] && [ "$quete_ok" = "oui" ] && [ "$jour_ok" = "oui" ] && [ "$pop_ok" = "oui" ] && [ "$defi_ok" = "oui" ] && [ "$petanque_ok" = "oui" ] && [ "$equipe_ok" = "oui" ] && [ "$reprise_ok" = "oui" ] && [ "$conseil_ok" = "oui" ] && echo "Coop : OK" || { echo "Coop : ÉCHEC"; exit 1; } ;;
  partie-a-deux)
    # partie scriptée à 2 (ticket #33) : passe, tampon, bousculade ; statistiques identiques des deux côtés.
    # SERIE=/dossier : l'hôte joue avec un écran virtuel et prend une capture à chaque étape (plus lent).
    ensure; import
    logs="$(mktemp -d)"
    if [ -n "${SERIE:-}" ]; then
      mkdir -p "$SERIE"
      ensure_vulkan; xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" "${RENDER[@]}" --resolution 1280x720 --fixed-fps 10 --path "$ROOT" -- \
        --host --scenario=partie-a-deux --sans-cinematique --serie="$(realpath "$SERIE")" --sans-interface >"$logs/hote.txt" 2>&1 &
    else
      "$BIN" --headless --path "$ROOT" -- --host --scenario=partie-a-deux --sans-cinematique >"$logs/hote.txt" 2>&1 &
    fi
    host_pid=$!
    sleep 2
    "$BIN" --headless --path "$ROOT" -- --join=127.0.0.1 --scenario=partie-a-deux >"$logs/client.txt" 2>&1 || true
    wait "$host_pid" || true
    echo "--- hôte";   grep -E "\[scenario\]|ERROR" "$logs/hote.txt" || true
    echo "--- client"; grep -E "\[scenario\]|ERROR" "$logs/client.txt" || true
    j() { grep -o "STATS_$2 .*" "$1" | head -1; }
    same="$([ -n "$(j "$logs/hote.txt" J1)" ] && [ "$(j "$logs/hote.txt" J1)" = "$(j "$logs/client.txt" J1)" ] \
      && [ "$(j "$logs/hote.txt" J2)" = "$(j "$logs/client.txt" J2)" ] && echo oui || echo non)"
    echo "--- statistiques identiques des deux côtés : $same"
    grep -q "PARTIE OK" "$logs/hote.txt" && grep -q "PARTIE OK" "$logs/client.txt" && [ "$same" = "oui" ] \
      && echo "Partie à deux : OK" || { echo "Partie à deux : ÉCHEC"; exit 1; } ;;
  partie-roles)
    # une partie démarre à 1, 2, 3 et 4 joueurs avec les bons rôles (ticket #95, docs/roles-et-mecaniques.md)
    ensure; import
    logs="$(mktemp -d)"
    ok=oui
    for n in 1 2 3 4; do
      case $n in
        1) want="J1 maire+adjoint+secretaire+agent Dominique" ;;
        2) want="J1 maire+adjoint Dominique, J2 secretaire+agent Camille" ;;
        3) want="J1 maire+adjoint Dominique, J2 secretaire Camille, J3 agent Claude" ;;
        4) want="J1 maire Dominique, J2 secretaire Camille, J3 agent Claude, J4 adjoint Sacha" ;;
      esac
      # (--max-fps : cinq jeux sur une petite machine de CI, sans quoi le réseau étouffe et un client décroche)
      "$BIN" --headless --max-fps 30 --path "$ROOT" -- --host --sans-cinematique --net-report=3 --expect-players=$n \
        --expect-equipe --partir-apres-rapport=15 --quit-at=90 >"$logs/hote$n.txt" 2>&1 &
      host_pid=$!
      sleep 2
      pids=""
      for c in $(seq 2 $n); do
        "$BIN" --headless --max-fps 30 --path "$ROOT" -- --join=127.0.0.1 --net-report=0.5 --expect-players=$n --expect-equipe \
          --quitter-avec-hote --quit-at=60 >"$logs/client$n-$c.txt" 2>&1 &
        pids="$pids $!"
        sleep 1.5
      done
      for pid in $pids; do wait "$pid" || true; done
      wait "$host_pid" || true
      got="$(grep -o "EQUIPE_TEST .*" "$logs/hote$n.txt" | head -1 | sed 's/EQUIPE_TEST //' || true)"
      same=oui
      for c in $(seq 2 $n); do
        theirs="$(grep -o "EQUIPE_TEST .*" "$logs/client$n-$c.txt" | head -1 | sed 's/EQUIPE_TEST //' || true)"
        if [ "$theirs" != "$got" ]; then
          same=non
          echo "    client $c : « $theirs »"
          grep -E "ERROR|reseau|RAPPORT" "$logs/client$n-$c.txt" | tail -5 | sed 's/^/      /' || true
        fi
      done
      echo "--- à $n joueur(s) : « $got » (attendu « $want »), identique chez les clients : $same"
      [ "$got" = "$want" ] && [ "$same" = "oui" ] || ok=non
    done
    [ "$ok" = "oui" ] && echo "Partie à 1, 2, 3 et 4 : OK" || { echo "Partie à 1, 2, 3 et 4 : ÉCHEC"; exit 1; } ;;
  partie-chapitre1)
    # tout le chapitre 1 à 2 (ticket #178) : quête du rond-point, quêtes secondaires, chantier, inauguration ; et tout le
    # village accessible à pied. SERIE=/dossier : l'hôte joue avec un écran virtuel et capture chaque étape.
    ensure; import
    logs="$(mktemp -d)"
    args=(--host --scenario=chapitre1 --jour=1 --quete=rond_point --indice-delai=9999)
    [ -n "${HEURE:-}" ] && args+=(--heure="$HEURE")  # HEURE=22:00 : le chapitre joué de nuit (ticket #199)
    if [ -n "${SERIE:-}" ]; then
      mkdir -p "$SERIE"
      ensure_vulkan; xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" "${RENDER[@]}" --resolution 1280x720 --path "$ROOT" -- \
        "${args[@]}" --serie="$(realpath "$SERIE")" >"$logs/hote.txt" 2>&1 &
    else
      "$BIN" --headless --path "$ROOT" -- "${args[@]}" >"$logs/hote.txt" 2>&1 &
    fi
    host_pid=$!
    sleep 2
    "$BIN" --headless --path "$ROOT" -- --join=127.0.0.1 --scenario=chapitre1 >"$logs/client.txt" 2>&1 || true
    wait "$host_pid" || true
    echo "--- hôte";   grep -E "\[scenario\]|\[quetes\]|\[chantier\]|\[conseil\]|QUETE_TEST|CHANTIER_TEST|EXPLORATION_TEST|ERROR" "$logs/hote.txt" || true
    echo "--- client"; grep -E "\[scenario\]|QUETE_TEST|CHANTIER_TEST|ERROR" "$logs/client.txt" || true
    q() { grep -o "QUETE_TEST .*" "$1" | head -1; }
    c() { grep -o "CHANTIER_TEST .*" "$1" | head -1; }
    same="$([ -n "$(q "$logs/hote.txt")" ] && [ "$(q "$logs/hote.txt")" = "$(q "$logs/client.txt")" ] \
      && [ "$(c "$logs/hote.txt")" = "$(c "$logs/client.txt")" ] && echo oui || echo non)"
    echo "--- quête et chantier identiques des deux côtés : $same"
    grep -q "CHAPITRE1 OK" "$logs/hote.txt" && grep -q "CHAPITRE1 OK" "$logs/client.txt" && [ "$same" = "oui" ] \
      && echo "Chapitre 1 : OK" || { echo "Chapitre 1 : ÉCHEC"; exit 1; } ;;
  captures)
    ensure; import
    dir="$(realpath -m "${1:-$ROOT/.tools/captures}")"
    python3 "$ROOT/tools/captures.py" prendre "$dir"
    ls "$dir" ;;
  comparer) ensure; import; python3 "$ROOT/tools/captures.py" comparer "$@" ;;
  essai-chapitre)
    # le joueur virtuel joue tout le chapitre sans écran, en suivant la mission comme un joueur (ticket #286) ;
    # rapport : durée des étapes, plus long temps sans progrès (seuil 120 s), bulles non demandées, défauts d'interface ;
    # le hasard est fixé (GRAINE=1 par défaut) : la CI rejoue la même partie ; GRAINE=7 tools/godot.sh essai-chapitre
    # PROFIL=distrait : le joueur qui ne lit rien, n'ouvre pas le carnet et se perd (ticket #337)
    ensure; import
    out="$ROOT/.tools/essai"; mkdir -p "$out"
    timeout 3000 "$BIN" --headless --fixed-fps 60 --path "$ROOT" -- --solo --tutoriel --ecran-neuf --essai="${1:-3600}" --essai-chapitre \
      --graine="${GRAINE:-1}" --essai-profil="${PROFIL:-applique}" >"$out/chapitre.txt" 2>&1 &
    pid=$!
    # un script qui ne se charge pas : le jeu attendrait sans rien faire jusqu'à la limite ; on arrête tout de suite
    while kill -0 "$pid" 2>/dev/null; do
      if grep -qE "Parse Error|Failed to load script" "$out/chapitre.txt"; then kill "$pid"; break; fi
      sleep 2
    done
    wait "$pid" || true
    grep -E "\[essai\]|SCRIPT ERROR" "$out/chapitre.txt" | grep -vE "à [0-9]+ s : en \(" | sed -E 's/^[0-9-]+ [0-9:.]+ //' | tail -60
    grep -q "RAPPORT_CHAPITRE OK" "$out/chapitre.txt" && echo "Essai du chapitre : OK" || { echo "Essai du chapitre : ÉCHEC"; exit 1; } ;;
  film)
    # le joueur virtuel joue le tuto et l'étape 1, filmé (ticket #269) : .tools/film/partie.avi, une vidéo à partager
    # (partie.mp4) et des planches d'images (planche_*.png, une image toutes les 5 s) ; rapport dans partie.txt
    ensure; import
    out="$(realpath -m "${1:-$ROOT/.tools/film}")"; mkdir -p "$out"; rm -f "$out"/planche_*.png "$out"/image_*.png
    shift || true
    ensure_vulkan; xvfb-run -a -s "-screen 0 960x540x24" "$BIN" "${RENDER[@]}" --resolution 960x540 --fixed-fps 10 \
      --write-movie "$out/partie.avi" --path "$ROOT" -- --solo --tutoriel --ecran-neuf --essai "$@" \
      >"$out/partie.txt" 2>&1 || true
    grep -E "\[essai\]|\[tutoriel\]|SCRIPT ERROR" "$out/partie.txt" | sed -E 's/^[0-9-]+ [0-9:.]+ //' | tail -40
    if [ -f "$out/partie.avi" ]; then
      ffmpeg -loglevel error -y -i "$out/partie.avi" -vf "scale=640:-2" -c:v libx264 -crf 30 -preset veryfast "$out/partie.mp4"
      ffmpeg -loglevel error -y -i "$out/partie.avi" -vf "fps=1/5,scale=480:-2" "$out/image_%03d.png"
      python3 - "$out" <<'PY'
import sys, glob
from PIL import Image, ImageDraw
out = sys.argv[1]
frames = sorted(glob.glob(out + "/image_*.png"))
for k in range(0, len(frames), 12):
    group = frames[k:k + 12]
    ims = [Image.open(f) for f in group]
    w, h = ims[0].size
    sheet = Image.new("RGB", (w * 3, h * 4), "white")
    for i, im in enumerate(ims):
        sheet.paste(im, ((i % 3) * w, (i // 3) * h))
        ImageDraw.Draw(sheet).text(((i % 3) * w + 6, (i // 3) * h + 4), "%d s" % ((k + i) * 5), fill="red")
    sheet.save("%s/planche_%02d.png" % (out, k // 12))
print("Film :", out + "/partie.mp4", "·", len(frames), "images,", (len(frames) + 11) // 12, "planche(s)")
PY
    fi ;;
  son)
    # les sons fabriqués par le code (tickets #281 à #283) : bruitages (synthèse), voix, musique (FluidSynth + FluidR3_GM)
    command -v fluidsynth >/dev/null || { sudo=""; [ "$(id -u)" != "0" ] && sudo="sudo"; $sudo apt-get install -y -q fluidsynth fluid-soundfont-gm >/dev/null; }
    python3 -c "import mido" 2>/dev/null || pip install -q mido
    python3 "$ROOT/tools/audio/sfx.py" "$ROOT/assets/sons"
    [ -f "$ROOT/tools/audio/voix.py" ] && python3 "$ROOT/tools/audio/voix.py" "$ROOT/assets/sons"
    python3 "$ROOT/tools/audio/musique.py" "$ROOT/assets/sons" ;;
  audit-interface) ensure; import; python3 "$ROOT/tools/captures.py" audit "$@" ;;
  audit-shot)  # (appelé par captures.py) une capture sans écran : la vérification de l'interface seule
    out="$(realpath -m "$1")"; shift
    "$BIN" --headless --fixed-fps 10 --path "$PROJECT" -- --screenshot="$out" "$@" >/dev/null 2>&1 || true ;;
  compare) "$BIN" --headless --path "$ROOT" -s res://tools/compare.gd -- "$@" ;;  # (appelé par captures.py)
  journaux)
    d="$HOME/.local/share/godot/app_userdata/Le Rond-Point/logs"
    f="$(ls -t "$d"/*.log 2>/dev/null | head -1)"; [ -n "$f" ] && { echo "$f"; cat "$f"; } || echo "Aucun journal." ;;
  kit)
    # les modèles du kit Blender (ticket #214) : tools/kit/*.py → assets/modeles/*.glb (Blender en module Python)
    if [ ! -x "$ROOT/.tools/bpy/bin/python" ]; then
      python3 -m venv "$ROOT/.tools/bpy" && "$ROOT/.tools/bpy/bin/pip" install -q bpy==5.3.0
    fi
    for f in "$ROOT"/tools/kit/*.py; do
      [ "$(basename "$f")" = kit.py ] && continue
      [ -n "${1:-}" ] && [ "$(basename "$f" .py)" != "$1" ] && continue
      echo "--- $(basename "$f")"
      "$ROOT/.tools/bpy/bin/python" "$f" 2>&1 | grep -E "faces|Error|error" || true
    done
    ensure; import ;;
  planche)
    # la planche catalogue : chaque modèle sous 4 angles (.tools/planche/<modèle>.png), à regarder avant de l'utiliser
    ensure; import
    out="$ROOT/.tools/planche"; mkdir -p "$out"
    ensure_vulkan; xvfb-run -a -s "-screen 0 1280x720x24" "$BIN" "${RENDER[@]}" --resolution 960x720 --path "$ROOT" \
      -s res://tools/planche.gd -- "$out" "$@" 2>&1 | grep -E "planche :|SCRIPT ERROR" || true ;;
  export-linux|export-windows|export-mac|exports)
    # les exécutables à faire jouer (tickets #212, #196) : build/<plateforme>/ et une archive par plateforme dans build/
    #   export-linux, export-windows, export-mac (Apple Silicon et Intel, signé ad hoc), ou « exports » : les trois
    ensure; import
    tpl="$HOME/.local/share/godot/export_templates/${GODOT_VERSION/-/.}"
    case "$cmd" in exports) plats=(linux windows mac) ;; *) plats=("${cmd#export-}") ;; esac
    need=(); for p in "${plats[@]}"; do case "$p" in linux) need+=(linux_release.x86_64) ;; windows) need+=(windows_release_x86_64.exe) ;; mac) need+=(macos.zip) ;; esac; done
    missing=0; for f in "${need[@]}"; do [ -f "$tpl/$f" ] || missing=1; done
    if [ "$missing" = 1 ]; then
      echo "Téléchargement des modèles d'export de Godot ${GODOT_VERSION} (~1,3 Go, une seule fois)…" >&2
      tmp="$(mktemp -d)"
      curl -sSL -o "$tmp/t.tpz" "https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}/Godot_v${GODOT_VERSION}_export_templates.tpz"
      mkdir -p "$tpl"
      unzip -o -j -q "$tmp/t.tpz" templates/version.txt $(printf 'templates/%s ' "${need[@]}") -d "$tpl"
      rm -rf "$tmp"
    fi
    version="$(grep -oP 'config/version="\K[^"]+' "$ROOT/project.godot")"
    for p in "${plats[@]}"; do
      case "$p" in
        linux)
          mkdir -p "$ROOT/build/linux"
          "$BIN" --headless --path "$ROOT" --export-release Linux "$ROOT/build/linux/le-rond-point.x86_64" 2>&1 | grep -E "ERROR|error" || true
          chmod +x "$ROOT/build/linux/le-rond-point.x86_64"
          tar -czf "$ROOT/build/le-rond-point-${version}-linux.tar.gz" -C "$ROOT/build/linux" le-rond-point.x86_64
          ls -la "$ROOT/build/le-rond-point-${version}-linux.tar.gz" ;;
        windows)
          mkdir -p "$ROOT/build/windows"
          "$BIN" --headless --path "$ROOT" --export-release Windows "$ROOT/build/windows/le-rond-point.exe" 2>&1 | grep -E "ERROR|error" || true
          (cd "$ROOT/build/windows" && rm -f "../le-rond-point-${version}-windows.zip" && python3 -m zipfile -c "../le-rond-point-${version}-windows.zip" le-rond-point.exe)
          ls -la "$ROOT/build/le-rond-point-${version}-windows.zip" ;;
        mac)
          mkdir -p "$ROOT/build/mac"
          "$BIN" --headless --path "$ROOT" --export-release Mac "$ROOT/build/mac/le-rond-point.zip" 2>&1 | grep -E "ERROR|error|WARNING" || true
          cp "$ROOT/build/mac/le-rond-point.zip" "$ROOT/build/le-rond-point-${version}-mac.zip"
          ls -la "$ROOT/build/le-rond-point-${version}-mac.zip" ;;
      esac
    done ;;
  run) ensure; "$BIN" --path "$ROOT" ;;
  *) sed -n '2,6p' "$0" ;;
esac
