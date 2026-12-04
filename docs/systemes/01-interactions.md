# Système · Les interactions

> Chantier Q2. Référence : GTA VI. Remplace l'étiquette d'action unique (`ui/action_label.gd`) et la logique de
> priorités dispersée dans `player/hands.gd`.

## Ce que voit le joueur

- **En bas à droite**, une liste courte (4 lignes au plus) : **ce que je peux faire ici, maintenant**, chaque ligne
  avec sa touche dessinée (clavier ou manette selon ce qu'on utilise) et un verbe clair :

  ```
  [E]  Donner le projet à Gérard
  [F]  Poser la feuille
  [R]  Lancer (maintenir)
  [V]  Lire la feuille
  ```

- La liste est **stable** : l'ordre des lignes suit l'ordre des touches (E, F, R, V, T…), pas l'importance ; elle ne
  saute pas d'une image à l'autre. Une ligne qui arrive glisse et apparaît en fondu (0,15 s), une ligne qui part
  s'efface.
- **La cible est montrée dans le monde** : un petit chevron jaune flotte au-dessus de l'objet ou de la personne visée
  (visible même derrière une haie), et une personne a son prénom au-dessus de la tête. On sait toujours *à quoi*
  s'applique « [E] ».
- **Rien à faire, rien d'affiché** : la liste disparaît.
- Une action **impossible mais attendue** s'affiche grisée avec la raison, en peu de mots (« [E] Signer · réservé au
  maire »). C'est rare : seulement quand le joueur ne comprendrait pas pourquoi rien ne se passe.
- Une action **à maintenir** a un petit anneau qui se remplit autour de la touche.

## Les règles

1. **Une touche = une action à la fois.** Si deux actions veulent la même touche, la plus prioritaire la prend ;
   l'autre passe sur sa touche de repli (déclarée), sinon elle n'est pas proposée.
2. **Une seule cible à la fois** pour les actions « vers quelque chose » (prendre, parler, donner, glisser, utiliser).
   Les actions « sur ce que je porte » (poser, lancer, lire, tamponner) s'y ajoutent.
3. **Choix de la cible** : parmi ce qui est à portée (2 m, 1,3 m pour les petits objets), la meilleure note
   = proximité + face au joueur (angle) + priorité du type. **Hystérésis** : on ne change de cible que si la nouvelle
   est nettement meilleure (+20 %) ou si l'ancienne sort de portée, pour éviter le clignotement.
4. **Ce qui est listé marche, ce qui marche est listé.** Exécuter une action passe *uniquement* par la liste.
5. **Les touches** (déclarées dans `core/controls.gd`) : E action principale, F poser, R lancer, V lire, T utiliser
   l'outil, Maj courir, 1-4 émotes. À la manette : A, B, X, Y et gâchettes.

## Comment c'est construit (fait, ticket #258)

- **`InteractionAction`** (`scripts/interaction/interaction_action.gd`) : `id`, `label`, `input`, `fallback_input`,
  `priority`, `hold`, `enabled` et `reason` (grisée), `feedback` (le retour joué, jamais vide), `target`, `run`.
- **`Interactions`** (`scripts/interaction/interactions.gd`, fonctions pures) : `resolve` (une touche par action,
  repli, ordre stable par touche E, T, F, R, V, 4 lignes au plus), `for_event` (l'action d'un appui),
  `keep_target` (hystérésis : on ne change de cible que pour une nettement meilleure, +20 %).
- **Les fournisseurs** : `player/hands.gd` rassemble les actions possibles à chaque image (`_refresh_actions`) :
  se lever, glisser dans une boîte aux lettres, les **postes** du décor (tout nœud du groupe « station » qui répond à
  `prompt_for(player)` : bureau de vote, ramette, véhicules, charges à deux, quêtes, sommeil, photocopieuse…),
  donner, prendre (repli sur T quand un poste voisin prend E : une feuille tombée près de la corbeille reste à prendre), parler (repli sur T quand E sert à prendre ou à donner), s'asseoir, lire ou ranger la feuille,
  la remplir, tamponner, poser, lancer (à maintenir). Pendant un mini-jeu de document, la liste dit quoi faire.
  Un appui recalcule la liste de l'instant puis exécute l'action de sa touche : ce qui est listé marche, ce qui marche
  est listé.
- **`ActionList`** et **`ActionRow`** (`scripts/ui/`) : la liste en bas à droite, une étiquette Dymo par ligne, entrées
  et sorties par UiMotion, glyphes clavier ou manette selon le dernier appareil utilisé.
- **`TargetMarker`** (`scripts/interaction/target_marker.gd`) : le chevron et le prénom (joueur local).

Priorités sur E : se lever et descendre d'un véhicule 100 (on n'est jamais coincé assis ni au volant) · glisser 90 · postes 80 · donner 70 · prendre 65 · parler 60 · s'asseoir 50.

## Ce qui a disparu

`ActionLabel`, `Interface.show_action` (gardé seulement pour les captures `--action=`), les priorités écrites en
cascade dans `hands.gd`.

## Ce qui reste

- Le robot de la partie scriptée agit encore par les fonctions de l'hôte, pas par la liste (à faire avec Q5).
- Les actions grisées avec leur raison (aucune pour l'instant : tout ce qui est listé est faisable) et l'anneau des
  actions à maintenir.

## Tests

- Pur : résolution des touches (conflit → repli), choix de cible avec hystérésis, ordre stable.
- Scène : devant un habitant avec une feuille en main → la liste contient « Donner … », « Parler à … » sur une autre
  touche ou en second choix, « Poser », « Lancer ».
- Partie scriptée : le robot passe par `Interactions` pour tout ce qu'il fait.
- Capture : la liste en bas à droite avec 1, 2 et 4 actions.
