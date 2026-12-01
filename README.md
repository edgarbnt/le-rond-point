# Le Rond-Point

Jeu coopératif (1 à 4 joueurs) en 3ᵉ personne, satirique **et exact** sur l'administration française.
Objectif de la partie : faire construire **un rond-point** à Bourg-les-Dossiers. Il faudra des heures.

Le but numéro un : **rigoler entre potes**. Les procédures sont vraies, le chaos vient des joueurs.

- **Plan de production et état d'avancement : [`docs/plan.md`](docs/plan.md)** · journal de bord : [`docs/journal.md`](docs/journal.md)
- Qualité (journaux, bugs, tests) : [`docs/qualite.md`](docs/qualite.md)
- Décisions de cadrage (font autorité) : [`docs/cadrage.md`](docs/cadrage.md)
- Direction artistique : [`docs/direction-artistique.md`](docs/direction-artistique.md)
- Rôles et mécaniques : [`docs/roles-et-mecaniques.md`](docs/roles-et-mecaniques.md)
- Fiches d'étape (le déroulé complet d'une partie) : [`docs/fiches/`](docs/fiches/00-vue-d-ensemble.md)
- Conception, piliers, mécaniques, easter eggs : [`docs/conception.md`](docs/conception.md)
- Procédures réelles et sources : [`docs/procedures.md`](docs/procedures.md) et [`data/regles.json`](data/regles.json)
- Prototypes web d'origine (direction artistique, prototype jouable) : [`prototypes/web/`](prototypes/web/)

## Lancer le projet

Moteur : **Godot 4.5** (rendu « Compatibility »). Le script `tools/godot.sh` télécharge Godot tout seul sous Linux.

```bash
tools/godot.sh run      # jouer (il faut un écran)
tools/godot.sh test     # tests automatiques
tools/godot.sh coop-test   # lance un hôte + un client et vérifie la coop
tools/godot.sh shot capture.png --autowalk=3   # capture d'écran sans écran (xvfb)
```

Sous Windows ou Mac : installer Godot 4.5, puis ouvrir `project.godot`.

## Le jeu exporté (Linux)

```bash
tools/godot.sh export-linux   # build/le-rond-point-<version>-linux.tar.gz (un seul fichier exécutable)
```

Pour jouer : décompresser l'archive, puis lancer `./le-rond-point.x86_64` (aucune installation, Godot inclus).
L'export Windows viendra avec le ticket #196.

## Jouer à plusieurs (réseau local)

1. Un joueur clique **Héberger une partie**. Son adresse s'affiche en haut à gauche (ex. `192.168.1.20`).
2. Les autres (jusqu'à 3) tapent cette adresse et cliquent **Rejoindre**.
3. Tout le monde doit être sur le même réseau (Wi-Fi). Si ça ne connecte pas, autoriser Godot dans le pare-feu
   (port **UDP 7350**). Le jeu via Steam, sans adresse à taper, viendra plus tard.

## Contrôles

| Action | Clavier | Manette |
|---|---|---|
| Marcher | ZQSD (AZERTY) / WASD (QWERTY) / flèches | Stick gauche |
| Tourner la caméra | Glisser avec la souris | Stick droit |
| Agir | E, Espace, Entrée | A |
| Rapport de bug | F8 | |
| Débogage | F3 | |
| Plein écran / fenêtre | F11 | |

## Structure

```
scenes/          scène principale (construite par le code)
scripts/core/    contrôles, palette, matière peinte
scripts/world/   village, personnages
scripts/player/  joueur, caméra, calculs de déplacement
scripts/net/     réseau (héberger / rejoindre), places des joueurs
scripts/ui/      menu, encart réseau
tests/           tests automatiques (tools/godot.sh test)
tools/           outils en ligne de commande
docs/            conception
prototypes/web/  prototypes HTML d'origine
```
