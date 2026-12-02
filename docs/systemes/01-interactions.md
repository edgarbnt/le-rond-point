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
- **La cible est montrée dans le monde** : l'objet ou la personne visée a un léger halo clair qui pulse doucement ;
  une personne a son prénom au-dessus de la tête. On sait toujours *à quoi* s'applique « [E] ».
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

## Comment c'est construit

- **`Interactable`** (composant, `scripts/interaction/interactable.gd`) : un nœud qu'on ajoute à tout ce qui propose
  des actions (objet, habitant, boîte aux lettres, poste de travail, véhicule). Il déclare :
  `actions_for(player: Player) -> Array[InteractionAction]`.
- **`InteractionAction`** (ressource légère) : `id`, `label` (« Donner le projet à Gérard »), `input` (« interact »),
  `fallback_input`, `priority`, `hold_time` (0 = appui simple), `enabled`, `reason` (si grisée), `run: Callable`.
- **Actions du joueur lui-même** : `player/hands.gd` devient un fournisseur comme les autres (poser, lancer, lire,
  tamponner) au lieu de décider de tout.
- **`Interactions`** (un par joueur local, `scripts/interaction/interactions.gd`) : à chaque image physique, il
  ramasse les `Interactable` à portée (groupe « interactable », grille spatiale si besoin), choisit la cible, fusionne
  les actions, résout les touches, publie la liste. Sur appui, il exécute l'action (qui envoie sa demande à l'hôte
  comme aujourd'hui : rien ne change côté réseau).
- **`ActionList`** (interface, `scripts/ui/action_list.gd`) : affiche la liste, anime les entrées, dessine les
  touches (`ui/key_cap.gd`, glyphes clavier et manette).
- **`TargetHighlight`** : le halo de la cible (léger rebord émissif) et le nom.

## Ce qui disparaît

`Interface.show_action` / `hide_action`, `ActionLabel`, les variables `talk_to`, `give_to`, `post_to`, `_station()`
dans `hands.gd`, les priorités écrites à la main. Chaque cas devient un `Interactable`.

## Tests

- Pur : résolution des touches (conflit → repli), choix de cible avec hystérésis, ordre stable.
- Scène : devant un habitant avec une feuille en main → la liste contient « Donner … », « Parler à … » sur une autre
  touche ou en second choix, « Poser », « Lancer ».
- Partie scriptée : le robot passe par `Interactions` pour tout ce qu'il fait.
- Capture : la liste en bas à droite avec 1, 2 et 4 actions.
