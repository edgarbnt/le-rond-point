# Système · Trois touches

> Chantier **Q5e** (retour de l'auteur sur le build 0.4.0, 10/12/2026). Il remplace la manière de *proposer* les
> actions décrite dans `01-interactions.md` (la liste), `17-clarte.md` §2 (une action à la fois) et
> `18-le-jeu-qui-comprend.md` §1 (l'action voulue et les petites actions en bas à droite). Le cœur technique
> (`InteractionAction`, `Interactions.intent`, les fournisseurs de `player/hands.gd`) reste.

## Le retour, et ce qui manquait

« Pour le nombre d'interactions c'est un peu mieux, mais c'est toujours pas ça ; il faudrait pas que toutes les
interactions soient possibles au début, peut-être pour y aller crescendo. » L'auteur a demandé comment font les
autres jeux, puis a validé la proposition ci-dessous (« ok on tente ça », 10/12/2026).

Trois itérations (Q2, Q5c, Q5d) ont changé **la façon d'afficher** les actions. Le problème vient d'ailleurs : il y a
**trop de verbes**. « Glisser dans la boîte aux lettres », « Donner le projet à Gérard », « Tamponner », « Lire la
feuille », « Remplir au stylo » sont un seul geste : *se servir de ce que je tiens sur ce qui est devant moi*. Cinq
touches d'action (E, T, F, R, V), deux repliements (« parler passe sur T ») et une liste permanente en bas à droite
font un tableau de bord, pas un jeu.

### Ce que font les autres

| Jeu | Ce qu'on en retient |
|---|---|
| *Untitled Goose Game*, *Overcooked*, *Moving Out* | Une poignée de verbes (prendre/poser, utiliser, lancer). La variété vient du monde, jamais d'un menu. |
| Les jeux d'aventure (de 12 verbes à l'écran au seul clic) | Le verbe se déduit de la chose : on clique, le jeu fait ce qui a du sens. |
| *Zelda : Breath of the Wild* (le plateau), *Animal Crossing*, *Overcooked* | Une chose nouvelle à la fois, amenée par un moment du monde (un personnage, un outil), jamais par un écran de règles. |
| *Red Dead Redemption 2*, *Les Sims* | Rien à l'écran tant qu'on ne marque pas d'intérêt pour quelque chose ; alors, une ou deux options, là où l'on regarde. |

## Ce que voit et fait le joueur

### Trois touches

| Touche | Clavier | Manette | Ce qu'elle fait |
|---|---|---|---|
| **Faire** | E (ou Espace, Entrée) | A | La chose sensée avec ce qui est devant, selon ce qu'on tient (tableau ci-dessous). Sans rien devant : se servir de ce qu'on tient. |
| **Poser** | F | B | Pose ce qu'on tient (le dessus de la pile, sinon l'outil). |
| **Lancer** | R, maintenir | RB | Viser en maintenant, lancer en relâchant (molette : la force, clic droit : annuler). |

T (utiliser l'outil) et V (lire) disparaissent : leurs verbes passent sur **Faire**. Les touches qui ne sont pas des
actions sur le monde restent (déplacements, courir, carnet, carte, mission, émotes, Échap, F3 à F11).

### Ce que fait « Faire »

Une seule règle : **la chose devant décide du verbe, ce qu'on tient le précise.**

| Devant moi | Mains vides | Je tiens une feuille | Je tiens un tampon | Je tiens un stylo |
|---|---|---|---|---|
| Un habitant | Parler | **Donner** s'il l'attend (la mission ou sa demande) ; sinon Parler, et la conversation propose « Lui montrer … » | Parler | Parler |
| Un copain | — | — | **Tamponner** (la bêtise : le tampon vise ce qui est devant) | — |
| Une feuille ou un objet posé | Prendre | Prendre (sur la pile) | **Tamponner** une feuille ; prendre un objet | Prendre (on remplit la feuille ouverte) |
| Une boîte aux lettres | — | Glisser | — | — |
| Un poste (bureau de vote, ramette, photocopieuse, véhicule, charge, lit…) | Son verbe | Son verbe | Son verbe | Son verbe |
| Une chaise | S'asseoir | S'asseoir | S'asseoir | S'asseoir |
| Rien | — | **Lire** la feuille (la sortir, la ranger) | Tamponner en l'air (un coup sec) | — |

- **Assis, au volant, en train de porter à deux** : « Faire » en sort d'abord (se lever, descendre, lâcher), comme
  aujourd'hui.
- **La feuille ouverte** : « Faire » la remplit avec l'outil tenu (le mini-jeu de document passe sur E : signer en
  maintenant, tamponner, écrire), la range sinon ; marcher la range aussi. Pendant le mini-jeu, Échap ou Poser la
  range sans rien écrire.
- **Qui prend Faire**, quand plusieurs choses sont proches (`Interactions.per_key`) : une sortie d'état, puis la
  feuille ouverte, l'engin sur lequel on est debout, l'action voulue, ce qui est devant (dans le regard, à portée de
  voix), ce qu'on tient (lire, tamponner), enfin le plus proche.
- **« Attendre une feuille »** (`QuestEngine.wants`) : l'étape en cours ou une quête secondaire la destine à cet
  habitant, ou c'est un conseiller qu'elle peut convaincre (le projet, le document de sa lubie). Après la lui avoir
  donnée, Faire redevient Parler devant lui.
- **Un seul verbe par cible** : il n'y a plus de touche de repli. Quand deux verbes visent la même chose (donner et
  parler), la règle du tableau tranche ; l'autre reste possible autrement (« Lui montrer … » dans la conversation).
- Ce qui marche est ce qui est proposé, et inversement (règle 4 de `01-interactions.md`, inchangée).

### Lire tout seul

- **La première fois qu'on prend une feuille d'un genre nouveau**, elle se lève devant les yeux du maire (la vue de la
  feuille), le temps de la lire ; elle se range quand on se remet à marcher ou qu'on appuie sur Faire.
- Ensuite, la lire est **Faire sans rien devant** (le geste naturel : je regarde ce que je tiens). Une feuille qu'un
  habitant tend, une lettre qu'on reçoit : idem, lue d'elle-même la première fois.

### Au plus une étiquette, et seulement quand on s'arrête

- **En marchant : rien.** On traverse la Grand-Place sans qu'une étiquette s'allume.
- **Quand on ralentit près de quelque chose** (vitesse sous un pas lent, la chose à moins de 1,4 m, dans le regard),
  une seule étiquette s'ouvre au-dessus d'elle : le verbe et son objet (« Parler à Gérard », « Glisser la convocation »),
  avec la touche dessinée **tant que ce verbe n'est pas appris**. Le chevron du marqueur l'accompagne. Elle s'ouvre
  en 0,15 s, se referme en fondu quand on repart.
- **La liste en bas à droite disparaît**, et avec elle les pastilles « à côté du personnage » sauf pendant
  l'apprentissage (ci-dessous).
- Une **cible de mission** (le conseiller à convaincre, la boîte d'une maison non servie) ouvre son étiquette d'un
  peu plus loin (2 m) : le jeu montre ce qu'on devrait faire, sans le crier.
- Pendant une conversation, une cinématique, la carte ou le carnet : aucune étiquette.

### Le crescendo : montrer sans interdire

Décision de l'auteur (10/12/2026) : rien n'est verrouillé. Lancer, poser, tamponner marchent dès la première
seconde pour qui appuie (la règle « le fun d'abord » : on n'empêche jamais une bêtise). Ce qui change avec le temps,
c'est **ce que le jeu montre**.

1. **Au début** : marcher, et Faire (parler, prendre). Rien d'autre n'est montré.
2. **Chaque verbe nouveau arrive avec un petit moment du monde**, porté par un personnage, en une phrase :

   | Verbe | Le moment | Où dans le chapitre |
   |---|---|---|
   | Poser | Le premier objet en main : la secrétaire, « Posez ça où vous voulez, Monsieur le Maire, pas sur mon bureau. » | La prise de fonctions |
   | Lire | La première feuille : elle se lève d'elle-même (ci-dessus) | Le dossier du projet |
   | Glisser | La convocation : la secrétaire, « Une boîte aux lettres par conseiller. Ça se glisse, ça ne se jette pas. » | L'étape de la convocation |
   | Tamponner | Le premier tampon pris en main : la secrétaire le prête, « Il tamponne tout ce qui est devant lui. Tout. » | Le premier formulaire |
   | Lancer | Kévin, qui joue au ballon sur la Grand-Place, l'envoie au maire : « Renvoyez, Monsieur le Maire ! » ; le ballon tombe à ses pieds | La première promenade en dehors de la mairie |
   | Conduire | M. Dubéton : « Montez, c'est comme un vélo, en plus lourd. » | Le chantier |

3. **La touche s'affiche les trois premières fois** qu'un verbe sert (sur l'étiquette pour Faire ; à côté du
   personnage pour Poser et Lancer), puis plus jamais. Ce qu'on a appris est retenu d'une partie à l'autre (comme
   `KeyPills.uses` aujourd'hui) et rappelé au dos de l'ordre de mission, « Ce que je sais faire ».
4. **Un verbe utilisé avant son moment** compte comme appris : le moment ne le réexplique pas (il garde sa phrase, sans
   la touche).

## Comment c'est construit

- **`InteractionAction`** garde ses champs ; `fallback_input` disparaît ; `input` ne prend plus que `interact`, `drop`
  ou `throw`. Un nouveau champ `verb` (le verbe appris : « parler », « prendre », « glisser », « tamponner »…, plusieurs
  ids peuvent partager un verbe : tous les postes ont le leur).
- **`Controls`** : `use` et `examine` sont retirés de `KEYS` et des boutons de manette ; un test vérifie qu'aucune
  action du jeu ne les appelle plus.
- **`player/hands.gd`** : les fournisseurs restent, mais chaque cible donne **un seul** verbe sur Faire (la règle du
  tableau, en fonction pure `Hands.verb_for(devant, tenu, attend)`, testée seule) ; « lire », « ranger », « remplir »,
  « tamponner » deviennent des verbes de Faire ; le mini-jeu de document passe de T à E.
- **`Interactions.intent`** choisit toujours la cible ; il gagne la condition « on s'arrête » (`ctx.speed`) pour
  l'étiquette. `resolve` et les touches de repli disparaissent : `per_key` garde une action par touche.
- **`KeyPills`** affiche au plus une étiquette (la voulue, seulement à l'arrêt) et, pendant l'apprentissage, Poser et
  Lancer à côté du personnage ; **`ActionList` est supprimé**. `KeyPills.uses` devient `Learned` (par verbe, trois
  fois, retenu dans les réglages).
- **`Conversations`** : quand le joueur tient une feuille, la conversation propose un choix « Lui montrer … » (qui
  donne la feuille, comme l'ancien « Donner »).
- **Le crescendo** : les moments sont des données (`data/presentations.json` : verbe, déclencheur — une étape de
  quête, un événement comme `premier_objet`, `premiere_feuille`, `premier_tampon` —, qui parle, la réplique), joués
  par un petit `Presentations` chez l'hôte (dialogue dans le monde, `Dialogue.SCENE`), une fois par partie. Le ballon
  est un objet ordinaire (`data/objets.json`) lancé par Kévin ; il reste sur la place pour qui veut jouer.

## Tests

- **Pur** : `verb_for` donne le tableau ci-dessus, case par case ; un seul verbe par cible et par touche.
- **Touches** : aucune action candidate n'utilise une autre touche que Faire, Poser, Lancer ; `use` et `examine`
  n'existent plus dans l'`InputMap`.
- **Expérience, l'étiquette** : un joueur qui traverse la Grand-Place en marchant ne voit **aucune** étiquette ; arrêté
  devant Gérard, il en voit **une** en moins de 0,3 s ; jamais deux à la fois.
- **Expérience, lire** : prendre la première feuille l'ouvre ; marcher la range ; Faire sans rien devant la rouvre.
- **Expérience, le crescendo** : avant le moment du ballon de Kévin, aucune pastille « Lancer » ; R lance quand même ; après
  trois lancers, plus de pastille.
- **Partie scriptée** : le joueur virtuel finit le chapitre en n'appuyant que sur Faire, Poser, Lancer (et le carnet,
  la carte, Échap) ; l'essai du chapitre le vérifie en CI.
- **Captures** : arrêté devant un habitant (une étiquette), en marche sur la Grand-Place (rien), le moment du ballon.
