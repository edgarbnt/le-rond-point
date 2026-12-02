# Système · La mise en scène

> Chantiers Q2 (ouverture) et Q5 (moments forts). Référence : les cinématiques et les cartons de GTA VI.

## Les moments mis en scène du chapitre 1

| Moment | Forme | Durée |
|---|---|---|
| **Ouverture** : le bouchon | Cinématique : plans larges d'une longue file, klaxons, chaleur ; puis la voiture des quatre amis ; « Il faudrait un rond-point. » → « Et si on s'en occupait nous-mêmes ? » | 60 à 90 s |
| **Carton** : « Six semaines plus tard… » | Écran noir, lettrage condensé, musique ; puis « Bourg-les-Dossiers a une nouvelle équipe municipale. » et le nom des joueurs comme un générique | 6 s |
| **Arrivée à la mairie** | Plan qui descend sur la mairie, les joueurs apparaissent sur le perron, la secrétaire sort | 5 s, puis le joueur a la main |
| **Le conseil municipal** | Plans de la salle, les conseillers qui lèvent la main un par un, le résultat | 20 s |
| **Chaque phase du chantier** | Carton « Trois jours plus tard… » + accéléré du carrefour qui change | 8 s |
| **L'inauguration** | La foule, le ruban, la première voiture qui tourne, les applaudissements | 40 s |
| **Le bilan** | La note, les trophées des joueurs | Au rythme des joueurs |

## Les règles

- **Passer** : maintenir Échap (ou B) 1 s ; en coop, la cinématique se passe quand **tous** les joueurs ont maintenu
  (une pastille par joueur montre qui veut passer). La première fois qu'on lance le jeu, on ne peut pas passer
  l'ouverture avant le carton (elle explique l'histoire).
- **Bandes noires** (format cinéma) pendant les cinématiques ; aucune interface de jeu.
- Les répliques des cinématiques sont des **sous-titres** en bas, avec le nom de qui parle ; plus de bulles.
- Les plans sont **écrits en données** (`data/cinematiques/*.json` : plans, mouvements de caméra, répliques,
  attentes, sons), joués par un lecteur commun, pour qu'on puisse les retoucher sans toucher au code.

## Comment c'est construit

- `CutscenePlayer` (`scripts/cinematic/cutscene_player.gd`) : lit un fichier de cinématique et joue ses pistes :
  caméra (positions, visées, durées, courbes), acteurs (déplacements, gestes, expressions), répliques, sons, cartons.
- `TitleCard` : les cartons (« Six semaines plus tard… »), animés, avec la musique.
- `world/cinematic.gd` est réécrit comme un fichier de données + des actions d'acteur réutilisables.

## Tests

- Chaque fichier de cinématique se lit sans erreur, tous les acteurs et sons existent.
- La partie scriptée joue les cinématiques en accéléré.
- Captures : un plan de chaque cinématique, le carton.
