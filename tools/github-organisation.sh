#!/usr/bin/env bash
# Crée ou met à jour les étiquettes et les jalons du dépôt (exécuté par l'action « Organisation »).
# Modifier ce fichier puis le pousser sur main suffit à mettre GitHub à jour.
set -euo pipefail
REPO="${GITHUB_REPOSITORY:?}"

label() { gh label create "$1" -R "$REPO" --color "$2" --description "$3" --force; }
label "bug"              "d73a4a" "Quelque chose ne marche pas"
label "idée"             "a2eeef" "Idée de mécanique, de bêtise, de contenu"
label "technique"        "5319e7" "Moteur, réseau, outils, architecture"
label "contenu"          "0e8a16" "Quêtes, procédures, dialogues, données de jeu"
label "DA"               "fbca04" "Direction artistique, interface, sons"
label "à décider"        "e99695" "Attend une décision de l'auteur : pas de fusion automatique"
label "bloquant"         "b60205" "À traiter avant tout le reste"
label "ne pas fusionner" "000000" "Empêche la fusion automatique"
label "documentation"    "0075ca" "Docs, plan, journal"

milestone() {  # titre, description
  if gh api "repos/$REPO/milestones?state=all&per_page=100" --jq '.[].title' | grep -qxF "$1"; then
    echo "Jalon existant : $1"
  else
    gh api "repos/$REPO/milestones" -f title="$1" -f description="$2" --jq '"Jalon créé : #\(.number) \(.title)"'
  fi
}
milestone "P2 · Outillage qualité" "Journaux, bugs, tests, débogage, organisation"
milestone "P3 · Nouveau look" "La direction artistique dans Godot"
milestone "P4 · Objets physiques et chaos" "Porter, lancer, empiler, bousculer, tamponner, en coop"
milestone "P5 · Documents et quêtes" "Documents à cases, quêtes en données, C'est vrai ?"
milestone "P6 · Journée 1 jouable" "Cinématique dans la voiture + élections en tutoriel"
milestone "P7 · Lobby, rôles, solo" "Choix des rôles, stagiaire, sauvegarde"
milestone "P8 · Acte Le projet" "Journées 2 et 3"
milestone "P9 · Acte Le budget" "Journée 4"
milestone "P10 · Acte Le marché public" "Journées 5 et 6"
milestone "P11 · Acte Les autorisations" "Journée 7"
milestone "P12 · Acte Les travaux" "Journées 8 et 9"
milestone "P13 · Inauguration et fin" "Journée 10, épilogue, bilan, trophées"
milestone "C1 · Chapitre 1 : le rond-point" "Jouable à 2 jusqu'à la fin du chantier (dimanche 06/12/2026)"
milestone "Q1 · Image et sensations" "Forward+, réglages de qualité, lumière, Feel, UiMotion, tests d'interface"
milestone "Q2 · Prise en main" "Liste d'actions, conversations sur E, écran propre, interface progressive, ouverture"
milestone "Q3 · Carnet et carte" "Carnet du maire, carte et cibles de mission, jauges hors de l'écran"
milestone "Q4 · Son" "Bruitages, ambiances, voix, musique"
milestone "Q5 · Le chapitre de bout en bout" "8 quêtes finies, rôles, conseil, chantier, inauguration"
milestone "Q5a · La nouvelle image" "Grosses têtes en pâte à modeler peinte, proportions, matières, Grand-Place, lumière"
milestone "Q5b · Personnages vivants" "Animation avec élan, visages qui réagissent, occupations, bêtises en chaîne, animaux"
milestone "Q5c · Clarté et carte" "Carte d'étape et ligne d'objectif, une action à la fois, la parole en ordre, la carte du village"
milestone "Q5d · Le jeu qui comprend" "L'action voulue et les petites actions, convaincre, une demande à la fois, chacun sa voix, voitures attentives, rien ne scintille"
milestone "Q5e · Trois touches" "Faire, Poser, Lancer ; lire tout seul ; une étiquette à l'arrêt ; le crescendo qui montre sans interdire"
milestone "Q6 · Le village" "Plus grand, dense, vivant"
milestone "Q7 · Menus et builds" "Menus, options, manette, builds Windows/Mac/Linux, réseau"
milestone "P14 · Systèmes transverses" "Demandes courantes, imprévus, lettres de retour"
milestone "P15 · Audio" "Musique, charabia, bruitages"
milestone "P16 · Steam" "Lobbies, invitations, succès"
milestone "P17 · Vérification juridique" "Toutes les règles relues sur Légifrance"
milestone "P18 · Finitions" "Options, accessibilité, performances, anglais"
milestone "P19 · Démo et tests joueurs" "Démo Steam, retours de vrais joueurs"
milestone "P20 · Sortie" ""
gh api "repos/$REPO/milestones?state=all&per_page=100" --jq '.[] | "#\(.number) \(.title)"'
