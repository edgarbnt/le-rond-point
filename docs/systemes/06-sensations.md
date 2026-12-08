# Système · Les sensations (« le jeu répond »)

> Chantier Q1 pour la bibliothèque, puis chaque chantier l'utilise. C'est ce qui sépare un jeu « travaillé » d'un
> prototype : **chaque action du joueur produit un retour qu'on voit et qu'on entend**.

## La règle

Toute action de la liste d'actions (voir `01-interactions.md`) déclare son retour : **animation** du personnage,
**son**, et selon le cas **particules**, **secousse** de caméra, **mouvement d'interface**. Un test refuse une action
sans retour.

| Action | Animation | Son | En plus |
|---|---|---|---|
| Prendre | Le personnage se penche, tend le bras | Froissement / objet selon la matière | L'objet « saute » dans la main (petit rebond) |
| Poser | Il se penche, dépose | Petit choc selon la matière | Poussière légère |
| Glisser dans une boîte | Il enfonce la feuille dans la fente | Clapet de la boîte | Le drapeau de la boîte se lève ; ligne rayée sur le pense-bête |
| Donner | Il tend la feuille, l'habitant la prend | « Merci » en charabia | Petit cœur ou point d'interrogation selon la réaction |
| Lancer | Élan, bras qui fouette | Souffle | Arc de visée, impact |
| Tamponner | Bras levé, frappe | **Clac** sonore | Secousse légère, encre qui gicle |
| Bousculer | Épaule en avant | Choc + cri en charabia | Le copain part en culbute, ses feuilles volent |
| Courir | Penché, bras plus amples | Pas plus rapides | Petits nuages de poussière |

## La bibliothèque `Feel`

`scripts/core/feel.gd` : de petites fonctions qu'on appelle partout, réglées une fois pour toutes.

- `Feel.pop(node)` : petit rebond d'échelle (1 → 1,15 → 1 en 0,2 s).
- `Feel.squash(node, axis)` : écrasement à l'atterrissage, à l'impact.
- `Feel.shake(strength)` : secousse de la caméra du joueur local (faible par défaut, réglable dans les options,
  désactivable).
- `Feel.burst(kind, at)` : particules (`poussiere`, `papier`, `encre`, `etincelles`, `coeurs`, `feuilles`, et
  `questions`, le « ? » d'un habitant perplexe), couleurs de `palette.gd`. Émetteurs `CPUParticles3D` réutilisés
  (4 par sorte, chacun à son tour) : ils marchent pareil en Forward+ et en Compatibilité (captures, petites cartes).
  Les particules sont des volumes peints (matière de `painted.gd`) qui grossissent puis rapetissent, sans transparence.
- `Feel.hitstop(seconds)` : micro-arrêt (0,05 s) pour les chocs forts (tampon, bousculade).

**Réglage** : « Secousses de caméra : oui / non » dans le menu principal, retenu dans `user://reglages.cfg`
(section `affichage`, clé `secousses_camera`). La secousse est un « trauma » (0 à 1) qui s'éteint en un peu plus d'une
demi-seconde ; le décalage suit son carré (une petite secousse reste discrète). Elle avance en temps réel (elle continue
pendant un micro-arrêt).

**Réseau** : les fonctions de `Feel` sont locales. Le retour d'un geste se joue chez **tous** les joueurs par ce qui
est déjà partagé : l'hôte envoie l'évènement (`Props.play_feel` : prendre, poser, glisser, lancer, attraper,
éparpiller, donner, refuser, montrer ; `Stamps._rpc_mark` : tamponner ; `Village.npc_bumped` : habitant bousculé) ; une
chute se voit au compteur de chutes du joueur ; un atterrissage, à sa position. **La secousse et le micro-arrêt ne
concernent que le joueur de cet ordinateur** (celui qui tamponne, qui est tamponné, qui tombe).

## Les mouvements d'interface `UiMotion`

`scripts/ui/ui_motion.gd` : toutes les apparitions et disparitions d'interface passent par là, avec les mêmes
durées et courbes (cohérence = impression de soin).

| Mouvement | Durée | Courbe |
|---|---|---|
| Entrer (glisser + fondu) | 0,2 s | sortie douce (ease out back léger) |
| Sortir | 0,15 s | ease in |
| Mettre en avant (pulse) | 0,3 s | ease in out |
| Compter (un nombre qui change : +3 popularité) | 0,6 s | ease out, chiffres qui défilent |

Rien n'apparaît ni ne disparaît d'un coup. En pratique :

- `UiMotion.enter(c)` / `UiMotion.leave(c)` sur un élément (`Control`) : il glisse par sa `position` (remise en place à la
  fin), grandit depuis son `pivot_offset`, et passe par `modulate` en fondu. Un élément qui **se place lui-même** à
  chaque image (une bulle qui suit une tête) passe `self_placed` et ajoute `UiMotion.offset(c)` à sa place.
- `UiMotion.fade_in` / `fade_out` : fondu seul (un voile sombre, un écran entier).
- Ce qui est **dessiné** par `_draw()` (carton d'ellipse, cartes de réponse, carte du tutoriel, lignes du pense-bête)
  lit les courbes pures `enter_at(t)` / `leave_at(t)` et s'en sert pour l'alpha, le décalage et l'échelle.
- Ce qui disparaît en logique (une feuille qu'on range) compte comme parti **tout de suite** (`is_leaving`), même si on
  le voit encore s'effacer pendant 0,15 s.
- Branché : bulles, conversation dans le monde (réponses en cascade, survol, clic qui s'enfonce et rebondit, #349), pense-bête (objectif
  qui arrive, papier qui grandit, gonflement), défi secret, fiche budget et popularité (chiffres et cubes qui défilent),
  indicateur des bras, carnet, feuille de près, carte des gestes, tutoriel, carton d'ellipse, notifications.
  L'étiquette d'action et l'arrivée de l'interface (`action_label.gd`, `interface.gd`) gardent leurs tweens : elles
  sont refaites en Q2.

## Les animations des personnages

Elles restent procédurales (`world/person_model.gd`). En place : `play_gesture(nom)` avec « pencher » (prendre,
poser), « tendre » (donner), « enfoncer » (glisser dans une boîte), « lancer » (élan puis fouet) ; chaque geste se
prépare vite, tient, puis revient en douceur (`gesture_weight`), le buste pliant aux hanches. Elles gagneront ensuite : **anticipation** (on se prépare avant de
lancer), **poids** (le corps suit avec un léger retard), **gestes d'interaction** (se pencher, tendre, enfoncer,
frapper), **regard** (la tête se tourne vers la cible de l'action et vers celui qui parle).

## Tests

- Chaque `InteractionAction` déclare `feedback` (non vide) : test sur toutes les actions de la partie scriptée.
- Pur : les courbes de `UiMotion` et `Feel.pop` (valeurs aux instants clés).
- Captures : un instant au milieu de chaque geste (prendre, glisser, donner, tamponner).
