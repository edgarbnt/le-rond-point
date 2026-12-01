# Vidéos de développement

> **01/12/2026 : la législation réelle est retirée du jeu** (décision de l'auteur, `cadrage.md`). Tout ce qui parle ici
> de « C'est vrai ? », de règles sourcées ou de procédures réelles est caduc.

> Une vidéo par jour sur ce qui a été ajouté au jeu. Elle est montée **par la tâche planifiée de minuit** (heure de Paris),
> avec les outils de `tools/video/`. Ce document est la procédure à suivre, que ce soit la tâche ou une personne qui monte.

## Le format

- **Vertical 1080 × 1920**, **20 à 45 secondes**, **sans voix** : une petite musique de fond et des **sous-titres**.
- **Un seul sujet** : la fonctionnalité principale de la journée, la plus visible pour un joueur.
- **Titre** : « Jour N pour développer un jeu : aujourd'hui, *le sujet* ». Le « Jour 1 » est une vidéo de présentation du jeu,
  montée à la main le 25/11/2026 (textes dans `videos/2026-11-25/`) avant la création de cet outil. La première vidéo automatique
  traite la journée du 25/11 et s'appelle « Jour 2 » : N = nombre de jours écoulés depuis le 25/11/2026, plus deux.
- Chaque vidéo dit que **le jeu est en développement** (c'est dans `description.md`, ajouté automatiquement).

## Le texte : ce qu'il faut et ce qu'il ne faut pas

- Phrases courtes, concrètes, un peu pince-sans-rire. On montre un détail précis (« cocher, c'est barrer à la main »), pas un slogan.
- **Interdit** : les formules toutes faites (« découvrez », « plongez dans », « révolutionnaire », « à ne pas manquer »…),
  les superlatifs, les points d'exclamation à la chaîne, et **toute mention de Claude ou d'une IA**.
- **Vrai ou rien** : une règle administrative n'est dite « vraie » que si elle est dans `data/regles.json` avec sa source
  (statut `verifie` ou `source_officielle`). Jamais d'article de loi inventé, aucune vraie personne politique ni vrai parti.
- Pas de texte important du jeu inventé (dialogues, lettres) : ça se décide avec l'auteur. Montrer ce qui existe.
- Une seule idée par sous-titre, 70 caractères au plus. Un mot clé entre *étoiles* est surligné en jaune.
- Un seul bandeau en haut (`label`) et un seul sous-titre en bas à la fois. Rien ne doit se superposer. Pas d'animations d'apparition.

## La recette

1. **Date et jour** : la date D est la veille, en heure de Paris. Pas de vidéo si D est avant le 25/11/2026, ni si la release
   `video-D` ou la branche `videos/D` existe déjà.
2. **Ce qui s'est passé** : `TZ=Europe/Paris git log origin/main --since="D 00:00" --until="D 23:59:59"`, les PR fusionnées ce jour-là,
   `docs/journal.md` (entrées datées D). S'il n'y a rien qui change le jeu pour un joueur (docs, outils, tests seuls) : pas de vidéo.
   Choisir **un** sujet.
3. **Capturer** avec `tools/video/capture.sh` (voir plus bas) dans le dossier `videos/D/`. Regarder chaque capture avant de continuer.
4. **Écrire `videos/D/plan.json`** (voir le schéma ; un modèle est dans `tools/video/exemple-plan.json`).
5. `tools/video/render.py videos/D/plan.json --check` : durée, sous-titres trop longs ou trop rapides. Corriger jusqu'à zéro avertissement.
6. `tools/video/render.py videos/D/plan.json --still` : crée des images de contrôle dans `videos/D/_check/`. **Les ouvrir et les regarder** :
   personnage centré, aucun texte qui en cache un autre, rien de coupé, sous-titres lisibles.
7. `tools/video/render.py videos/D/plan.json` : rend `video.mp4`, `sous-titres.srt`, `titre.txt`, `description.md`.
8. **Publier** : voir « Publication ».

## Le plan (`plan.json`)

```json
{
  "date": "2026-11-26", "day": 2, "title": "le post-it du pense-bête",
  "description": "Deux ou trois phrases sur ce qui a été ajouté, sans slogan. Le ticket ou la PR peuvent être cités.",
  "intro":  { "type": "clip", "src": "raw/marche", "dur": 3.4 },
  "shots": [
    { "type": "framed", "src": "raw/ui4k.png", "box": [1480, 25, 1880, 245], "width": 960, "dur": 4.5,
      "label": "LE POST-IT", "caption": ["Trois objectifs *au plus*", "Cocher, c'est *barrer* à la main"] }
  ],
  "outro": { "text": "À DEMAIN" }
}
```

- `intro` : un plan (n'importe quel type) sur lequel s'affichent « JOUR N / pour développer un jeu / aujourd'hui : le sujet ».
  Sans `intro`, c'est une carte bleue avec le logo. La fin (« À DEMAIN ») est ajoutée toute seule.
- Types de plans (`type`), tous avec `dur` (secondes), `label` (bandeau du haut, « TITRE » ou « TITRE|sous-titre ») et `caption`
  (texte ou liste de textes qui se partagent le plan) :
  - `still` : une capture plein cadre. `src`, `focus` [x, y] (en coordonnées 1920×1080), `zoom` [début, fin] (1.0 = tout le cadre).
  - `clip` : une séquence de jeu. `src` = dossier d'images (voir `capture.sh clip`), `start` (images sautées, 10 par défaut :
    la caméra met un instant à se caler sur le personnage), `speed`, `focus`, `zoom`.
  - `framed` : une capture, ou un morceau (`box` [x1, y1, x2, y2]), dans un cadre papier sur fond flou. Idéal pour l'interface.
  - `card` : une carte sans capture (`heading`, `lines`, `color` parmi bleu, rouge, orange, jaune, toit, vert, encre, papier, beige,
    `logo`). Pour ce qui ne se voit pas dans le jeu : outils, tests, règles.
- Compter 3 à 5 plans, 2 à 5 s chacun. Il faut au moins `0,8 s + 1 s pour 16 caractères` par sous-titre (l'outil le vérifie).

## Capturer le jeu

`tools/video/capture.sh` (Godot se télécharge tout seul au premier lancement ; `git lfs pull` d'abord pour les polices et les textures) :

```bash
tools/video/capture.sh still   videos/D nom [options]          # raw/nom.png, 1920×1080
tools/video/capture.sh still4k videos/D nom [options]          # raw/nom.png, 3840×2160 (pour zoomer sur l'interface)
tools/video/capture.sh clip    videos/D nom 4 [options]        # raw/nom/0001.png…, 4 s de jeu (≈ 2 min de calcul : rester court)
```

Options du jeu : `--spawn=x,z` `--yaw=radians` `--autowalk=secondes` `--saison=elections|travaux|reception` `--heure=8:30`
`--cocher=N` (objectifs cochés) `--action="Tamponner"` (étiquette d'action) `--vitrine` (les rôles) `--vitrine=expressions`
`--menu` `--sans-interface` `--expression=fier` `--budget=` `--popularite=` `--shot-at=secondes`. Ajouter ce qui manque
pour montrer la nouveauté du jour (une option de capture fait partie de la fonctionnalité). Le rendu est logiciel et lent.

## Publication

Les vidéos ne sont pas dans l'historique du jeu. La tâche pousse une branche **`videos/AAAA-MM-JJ`** qui contient seulement
`videos/AAAA-MM-JJ/` : `video.mp4`, `sous-titres.srt`, `titre.txt`, `description.md`, `plan.json` (jamais `raw/` ni `_check/`).
L'action `.github/workflows/video-release.yml` publie alors directement la release `video-AAAA-MM-JJ` (vidéo et sous-titres en
pièces jointes, `description.md` comme texte), puis supprime la branche. Pas de PR, jamais de poussée sur `main`.
La vidéo est donc publique dès qu'elle est poussée : la vérification (`--check`, images de contrôle regardées) est la dernière étape
avant publication, il n'y a pas de relecture après.

## En cas de problème

- Texte vide dans les captures : les polices sont des pointeurs LFS → `git lfs pull`.
- `render.py` refuse de rendre : lire les avertissements. `--force` seulement pour une durée de 19 s, jamais pour un texte illisible.
- Une capture échoue : faire une vidéo avec des plans `card` plutôt que rien ; ne jamais publier une vidéo douteuse.
- Rien à montrer pour un joueur : pas de vidéo ce jour-là, et le dire.
