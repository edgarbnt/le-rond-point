# Système · L'image

> Chantier Q1. Décision de l'auteur (02/12/2026) : rendu complet de Godot (Forward+) avec réglages de qualité.
> Le style reste celui du kit (volumes simples, couleurs chaudes, sans contour) : on gagne en qualité par la lumière,
> les matières et la vie, pas par plus de polygones.

## Les machines visées

| Machine | Réglage par défaut | Objectif |
|---|---|---|
| PC, Radeon RX 5600 XT | Haut | 60 i/s en 1080p |
| Mac M4 | Haut | 60 i/s (moteur Metal de Godot) |
| Zenbook, carte graphique intégrée | Bas | 30 i/s au moins en 1080p (rendu interne réduit + FSR) |

Le réglage est choisi **automatiquement au premier lancement** (d'après la carte graphique détectée et une mesure de
2 s sur le menu), puis modifiable dans les options.

## Les réglages

Fait (ticket #250, `scripts/core/quality.gd`). Touche **F9** : niveau suivant ; F3 affiche le niveau, les images par
seconde et le temps GPU.

| Effet | Bas | Moyen | Haut |
|---|---|---|---|
| Échelle de rendu | 0,75 (FSR) | 1 | 1 |
| Anticrénelage | FXAA | MSAA 2× | MSAA 4× |
| Ombres du soleil | 2 découpes, 2048, douceur basse | 4 découpes, 4096, douceur moyenne | 4 découpes, 4096, douceur haute |
| Ombre de contact (SSAO) | — | moyenne | haute |
| Lumière rebondie (SSIL) | — | — | oui |
| Halo doux (glow), couleurs | oui | oui | oui |
| Herbe et détails animés | moitié | 3/4 | tout |

Essayés et écartés (captures comparées, ticket #249) : la lumière globale SDFGI (ombres trop sombres et sales sur
ce style), les tonalités ACES, Filmic et AgX (image délavée ou terne avec la palette chaude) : on garde la tonalité
linéaire, un soleil plus fort et un léger gain de saturation et de contraste.

## L'ambiance

- **Tonalité** : AgX ou ACES, exposition fixe, **étalonnage par moment de la journée** (matin doré, midi neutre,
  soir orangé, nuit bleutée) dans `data/ambiances.json`.
- **Ciel** (fait, ticket #251, `assets/shaders/ciel.gdshader`) : dégradé, soleil doux avec halo, nuages aux bords
  nets qui dérivent (plus nombreux et gris par temps couvert, dorés le soir), étoiles la nuit.
- **Matière peinte** (`core/painted.gd`) : bruit de pinceau ; rebord éclairé (rim) sur ce qui bouge (personnages,
  objets) pour le détacher du décor (fait, #251). Pas de contour.
- **Saturation par moment** (fait, #251) : `saturation` des moments de `data/ambiances.json` (soir doré plus vif,
  nuit éteinte).
- **Vie** : herbe et feuillage qui bougent au vent (faits, #251 : `assets/shaders/feuillage.gdshader`, `world/grass.gd`
  pose ~15 000 touffes là où rien ne couvre le sol, une seule MultiMesh, densité selon la qualité) ; à venir : fumée
  des cheminées, oiseaux, feuilles qui tombent en automne, poussière du chantier.

## Les captures (vérification ici)

Le rendu de ce conteneur est logiciel. Forward+ demande Vulkan : on installe le pilote logiciel
(`mesa-vulkan-drivers`, lavapipe) pour les captures, ici et en CI. **Premier ticket du chantier : vérifier que les
captures Forward+ marchent ici et en CI.** Si c'est impossible ou trop lent, les captures restent en Compatibility
avec un rendu le plus proche possible, et l'auteur juge le rendu complet sur les builds.

## Tests

- Le réglage automatique choisit « bas » pour une carte intégrée (table de cartes connues, pur).
- Captures de référence en « haut » ; comparaison pixel à pixel avec `main` à chaque changement visuel.
- Mesure de performance dans le menu de débogage (F3) : images par seconde, temps GPU.
