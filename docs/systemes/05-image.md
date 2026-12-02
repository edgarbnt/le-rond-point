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

| Effet | Bas | Moyen | Haut |
|---|---|---|---|
| Échelle de rendu (FSR) | 0,7 | 0,85 | 1 |
| Ombres du soleil | 2 cascades, 2048 | 3 cascades, 4096 | 4 cascades, 4096, douces |
| Occlusion ambiante (SSAO) | — | oui | oui, haute |
| Lumière rebondie (SSIL / SDFGI) | — | SSIL | SDFGI |
| Brouillard de distance | léger | oui | volumétrique doux |
| Bloom (glow) | oui | oui | oui |
| Herbe et détails animés | moins dense | normal | dense |
| Anticrénelage | FXAA | MSAA 2× | MSAA 4× + TAA léger |

## L'ambiance

- **Tonalité** : AgX ou ACES, exposition fixe, **étalonnage par moment de la journée** (matin doré, midi neutre,
  soir orangé, nuit bleutée) dans `data/ambiances.json`.
- **Ciel** : ciel procédural dégradé, quelques nuages peints (planes texturées qui dérivent), soleil qui suit l'heure.
- **Matière peinte** (`core/painted.gd`) : léger dégradé vertical, bruit de pinceau très doux, rebord éclairé
  (rim) pour détacher les personnages du fond. Pas de contour.
- **Vie** : herbe et feuillage qui bougent au vent (shader de sommet), fumée des cheminées, oiseaux, feuilles qui
  tombent en automne, poussière du chantier.

## Les captures (vérification ici)

Le rendu de ce conteneur est logiciel. Forward+ demande Vulkan : on installe le pilote logiciel
(`mesa-vulkan-drivers`, lavapipe) pour les captures, ici et en CI. **Premier ticket du chantier : vérifier que les
captures Forward+ marchent ici et en CI.** Si c'est impossible ou trop lent, les captures restent en Compatibility
avec un rendu le plus proche possible, et l'auteur juge le rendu complet sur les builds.

## Tests

- Le réglage automatique choisit « bas » pour une carte intégrée (table de cartes connues, pur).
- Captures de référence en « haut » ; comparaison pixel à pixel avec `main` à chaque changement visuel.
- Mesure de performance dans le menu de débogage (F3) : images par seconde, temps GPU.
