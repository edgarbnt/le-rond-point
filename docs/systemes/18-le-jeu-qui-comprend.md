# Système · Le jeu qui comprend : l'action voulue, convaincre, une demande à la fois

> Chantier **Q5d** (retour de l'auteur sur le build 0.3.0, 09/12/2026). Il prolonge `17-clarte.md` : la clarté est
> là (carte d'étape, ligne d'objectif, carte), mais « il y a toujours trop d'interactions », « je ne sais pas comment
> les convaincre », « ils enchaînent à me demander des choses », « les PNJ disent tous la même chose », « des
> voitures passent à travers moi », « des textures scintillent », « la carte ne s'ouvre pas avec M ».

## Les retours, et le système qui manquait

| Retour (0.3.0) | Ce qui manquait | Section |
|---|---|---|
| « Dès qu'on bouge, de nouvelles actions apparaissent partout » | Le jeu montre **la cible la plus proche**, pas **ce que le joueur veut faire** | 1 |
| « La carte ne s'ouvre pas avec M » | Les touches sont des positions (ZQSD) ; une touche choisie **pour sa lettre** doit suivre la lettre | 2 |
| « Même quand je vais dans leur sens, il ne change pas d'avis » ; « le compte monte, descend » | Convaincre n'a pas de règle lisible ; le soutien suit la sympathie au point près, sans le dire | 3 |
| « Ils enchaînent à me demander des choses » | Aucune limite aux demandes ouvertes ; chaque conversation peut en ouvrir une | 4 |
| « Les PNJ disent toujours la même chose, entre différents PNJ » | Un fonds commun de répliques partagé par tous ; pas de mémoire de ce qui vient d'être dit | 5 |
| « Des voitures passent à travers moi et les habitants » | Les voitures suivent l'horloge sans regarder la route | 6 |
| « Des textures sont au même niveau et scintillent » | Aucun contrôle des surfaces confondues | 7 |

## 1. L'action voulue

> **Remplacé en partie par [`19-trois-touches.md`](19-trois-touches.md)** (Q5e, 10/12/2026) : trois touches
> (Faire, Poser, Lancer), plus de liste en bas à droite, une étiquette seulement à l'arrêt.

Décision de l'auteur (09/12/2026) : « un système intelligent qui comprend l'action que la personne veut faire ou
devrait faire, et la propose au-dessus de la chose désirée ou de la tête du maire ; les autres petites actions en bas à
droite, tout le temps affichées ». Remplace « une action à la fois » (`17-clarte.md` §2).

### Ce que voit le joueur

- **Au plus une pastille dans le monde** : *l'action voulue*, grande, au-dessus de sa cible (une personne, un objet,
  une boîte aux lettres, un véhicule) ou **au-dessus de la tête du maire** quand elle porte sur soi (lire la feuille
  qu'on vient de prendre). Elle ne saute pas d'une cible à l'autre quand on fait un pas : elle change quand
  l'intention change.
- **Les petites actions, en bas à droite**, toujours au même endroit : tout ce qu'on peut faire d'autre ici (voir le
  projet, poser, lancer, parler à quelqu'un d'autre, s'asseoir…), une ligne par action avec sa touche, quatre lignes
  au plus, dans un ordre stable (celui des touches). Une ligne arrive en glissant, part en fondu. Rien à faire : la
  liste se replie.
- **Rien n'est en double** : l'action voulue n'est pas répétée dans la liste.

### Comment le jeu devine l'intention

Chaque action possible reçoit une **note d'intention**, la plus haute gagne la pastille, si elle dépasse un seuil :

1. **Ce que demande la mission** (le plus fort) : l'action fait avancer l'objectif en cours (donner le projet à un
   habitant qui ne l'a pas, parler à celui qui a une demande, glisser dans une boîte non servie, rendre l'objet d'une
   quête…). Ces actions viennent des cibles de mission (`QuestTargets`), déjà connues de la carte.
2. **Ce qu'on regarde de près** : une cible à moins de 1,2 m, droit devant (le joueur s'est arrêté devant : il veut
   agir dessus).
3. **Ce qu'on vient de faire** : la suite logique (on vient de prendre une feuille : la lire ; on tient un tampon
   devant un dossier : tamponner).

Une cible seulement « à portée » (à 2 m sur le côté) ne prend pas la pastille : ses actions vont dans la liste.
**Hystérésis** : la pastille ne change que pour une intention nettement plus forte (+30 %) ou si sa cible sort de
portée ; le chevron du marqueur suit la cible de la pastille, ou celle de la première ligne de la liste quand il n'y a
pas de pastille.

### Comment c'est construit

- `Interactions.intent(actions, ctx) -> {voulue, autres}` (pur) : note chaque action (`mission`, `regard`, `suite`,
  priorité), applique le seuil et l'hystérésis. `ctx` : position et regard du joueur, cibles de mission, dernière
  action faite.
- `KeyPills` n'affiche plus que la voulue ; un nouveau `ActionList` (bas à droite, thème papeterie) affiche les autres
  (UiAudit : jamais sous la ligne d'objectif, les notifications ni la carte d'un geste).
- `KeyPills.uses` (les gestes appris) ne cache plus rien : la liste est l'aide permanente.

**Fait (ticket #382).** `Interactions.intent_score` : mission +3 (chaque point de mission désigne la cible la plus
proche de lui, à moins de 1,8 m : deux habitants côte à côte, seul celui du point compte), regard +2 (plein à 0,9 m du
bord de la cible, nul à 1,4 m, à moins de 60° du regard : pas de bascule nette, donc pas de clignotement), suite
logique +2 (prendre une feuille : la lire, pendant 8 s ; un tampon en main : tamponner ; assis, au volant, en visée :
en sortir), proximité +0,5 au plus, priorité / 100 ; seuil 2. `Interactions.arrange` : les touches se donnent encore
par priorité (descendre du rouleau garde E même quand le cône à ses pieds est voulu ; le cône passe sur T), puis la
voulue et les quatre suivantes dans l'ordre d'intention, rangées par touche. `ActionList` (bas à droite) reprend la
capsule d'encre des pastilles, en petit ; les bulles et les pastilles s'écartent d'elle, elle ne remonte qu'au-dessus
des éléments fixes (la carte d'un geste). Tests : `tests/test_action_voulue.gd` ; captures 49k et 49l.

## 2. Les touches par leur lettre

Les déplacements sont des **positions** (ZQSD en AZERTY = WASD en QWERTY : touches physiques). Mais une touche
choisie **pour sa lettre** (M pour la carte) doit suivre la lettre, où qu'elle soit sur le clavier : sur un AZERTY, la
touche physique « M » du QWERTY est la virgule, et la carte attendait la virgule.

- `Controls.LETTERS` : les actions mnémoniques, déclarées par leur étiquette (`InputEventKey.key_label`) ; `KEYS`
  garde les positions. `KeyPills.key_name` sait nommer les deux.
- Test : un appui sur la lettre M d'un AZERTY (physique « ; », étiquette M) ouvre la carte ; la virgule non.

## 3. Convaincre, pour de vrai

### Ce que voit le joueur

- **Chaque habitant qui hésite dit ce qui le ferait changer d'avis** : une fois qu'on lui a parlé du projet, sa fiche
  (carte, carnet) et la conversation le disent en une ligne : « Gérard : il veut être sûr que les enfants traverseront
  sans danger » ; « Monique : elle a perdu son chat, elle n'a pas la tête au rond-point ».
- **Deux façons de convaincre**, toutes deux annoncées :
  - **le bon argument** en conversation (le sujet « Le projet » propose trois arguments ; celui qui répond à son
    souci le convainc ; un mauvais ne fâche pas : « Mouais… » et on pourra réessayer le lendemain) ;
  - **lui rendre service** (sa demande, section 4).
- **Une nouvelle personne convaincue s'annonce clairement** : son visage s'illumine, une petite fanfare, et une
  notification « Gérard est pour le projet ! (3 sur 5) » ; le compteur de la ligne d'objectif rebondit.
- **Un soutien acquis reste acquis** pendant l'étape : le compteur ne redescend jamais en silence. Bousculer ou
  tamponner un partisan fâche (sympathie, rumeur, réplique drôle), mais ne lui fait pas retirer son soutien ; seul
  « l'envoyer bouler » en conversation le fait, et c'est annoncé (« Bernard retire son soutien… (2 sur 5) »).

### Comment c'est construit

- `data/habitants.json` : chaque habitant a un `souci` (le texte de sa fiche) et l'`argument` qui y répond (l'id
  d'une réponse du sujet projet), ou `service` (sa quête).
- `Relations` garde les **partisans acquis** (`acquired`, synchronisé, enregistré) : on y entre par l'événement
  `convaincu` (bon argument) ou `aide` (service rendu) ; on n'en sort que par `envoye_bouler`. La condition de quête
  `soutien` compte `acquired`, plus ceux qui sont pour de caractère (M. Calculo).
- Un signal `supporter_changed(id, gained)` : la notification, le son et l'expression du visage.

**Fait (ticket #383).** Le souci et l'argument de chaque habitant sont dans `data/habitants.json` (`souci`, `souci_dit`,
`argument`, `convaincu_dit` ; Jean-Pierre n'a pas d'argument : seul un service le convainc). Le sujet commun
`commun_convaincre` (« Le projet ») dit le souci et propose trois arguments (`Conversations.argument_choices` : le bon
et deux autres, toujours les mêmes pour un habitant), plus « Qu'est-ce qui vous ferait changer d'avis ? » ; un
argument a le ton `argumente` (un peu de confiance, pas de sympathie perdue). `Relations.acquired` (synchronisé,
enregistré : « partisans ») ; `stance()` le lit d'abord, donc la condition `soutien` le compte. L'annonce
(`Relations.announcement`) passe sur chaque ordinateur par une notification et le son « moment ». Le carnet (« » son
souci ») et la fiche de la carte (« Son souci ») le disent tant que l'habitant n'est pas pour. Tests :
`tests/test_convaincre.gd`.

## 4. Une demande à la fois

### Ce que voit le joueur

- **Une demande ouverte à la fois** par joueur (en solo : une ; à quatre : quatre au plus, une chacun ou partagées).
- Un habitant qui a un problème **en parle**, mais ne le confie pas tant qu'on a déjà une demande en cours : « J'aurais
  bien un service à vous demander… mais vous avez déjà fort à faire avec Monique. Revenez me voir ! » Sa fiche le
  note (« a quelque chose à vous demander »), un petit point discret sur la carte.
- **Une seule demande par conversation**, jamais deux de suite.
- Quand une demande est rendue : notification, l'habitant convaincu (section 3), et le prochain habitant qui attendait
  peut confier la sienne. Les demandes s'enchaînent ainsi **au fur et à mesure qu'on en réussit**.

### Comment c'est construit

- `SideQuests` : une demande découverte n'est **ouverte** que s'il reste une place (`open_slots`) ; sinon elle est
  **en attente** (`waiting`, synchronisé) et sa conversation dit la réplique d'attente. Les quêtes de moments et les
  événements du chapitre ne comptent pas.
- Les données de conversation gardent leur `quete` ; le moteur choisit la réplique d'attente commune
  (`attente_demande`, une par caractère).

**Fait (ticket #384).** `SideQuests.offer(quête, habitant)` remplace `discover` pour tout ce qui se découvre en jeu
(en parlant, en conversation, par l'amitié ou un événement). Une demande est une quête découverte par un habitant
(« parler », « relation ») ou en conversation ; `"demande": false` dans la quête l'exclut (la fête, la cloche), et les
moments n'en sont jamais. Places : une par joueur (`slots`). `waiting` et `givers` sont synchronisés et enregistrés
(« en_attente », « confiees_par »). La réplique d'attente est propre à chaque habitant (`attente_dit` dans
`data/habitants.json`, « {occupe} » : le nom de qui nous a confié la demande en cours), plutôt qu'une par caractère :
c'est sa voix (section 5). Quand on revient le voir avec une place libre, il la confie (« Vous avez un moment,
maintenant ? ») et la carte de la quête s'annonce. Le carnet et la fiche de la carte : « a quelque chose à vous
demander ». Pas encore de point sur la carte : la fiche suffit, à revoir au retour de l'auteur. Tests :
`tests/test_une_demande.gd`.

## 5. Chacun sa voix

### Ce que voit le joueur

- Chaque habitant parle **avec sa voix** : ses salutations, ses avis sur le projet, sa météo, ses ragots sont à lui
  (Monique parle de son chat et de son piano, Bernard du conseil, Sylvie de ses poules). Deux habitants ne disent
  jamais la même phrase.
- On n'entend jamais deux fois la même réplique de suite, même chez deux habitants différents.

### Comment c'est construit

- `data/conversations/commun.json` ne garde que la **structure** (les sujets communs : bonjour, le projet, la météo,
  au revoir) ; les textes sont dans le fichier de chaque habitant (au moins trois variantes par sujet commun), et
  `passants.json` a ses propres variantes par figurant.
- `Conversations` garde les répliques dites récemment dans tout le village (les 40 dernières) et choisit une variante
  qui n'y est pas.
- Test : aucune phrase n'est partagée par deux habitants ; chaque habitant a ses variantes pour chaque sujet commun.

**Fait (ticket #385).** Les voix sont dans `data/voix/<habitant>.json` (douze habitants, 756 répliques, aucune en
double) : `repliques` (salut ami, neutre, fâché ; avis sur le projet pour, hésitant, contre ; réaction au projet ;
don ; bousculé ; dossier rendu), `sujets` (pour chaque sujet commun, trois façons de l'ouvrir et une réponse à chaque
choix) et `bavardage`. `Voices` (statique) les lit et choisit une variante qui n'est pas parmi les 40 dernières
répliques du village (à défaut, la plus ancienne). Branchés : `Dialogue.say_line` (la voix de l'habitant passe avant
le texte commun), les salutations et remarques de `Relations`, l'ouverture et les réponses des sujets communs de
`Conversations`, le bavardage ; un habitant qui nous connaît nous salue à sa façon, une fois par jour, en début de
conversation. `commun.json` garde ses textes comme secours (un habitant sans voix). Tests :
`tests/test_chacun_sa_voix.gd`.

## 6. Les voitures font attention

### Ce que voit le joueur

- **Une voiture ne passe jamais à travers quelqu'un.** Quand le joueur ou un habitant est devant elle (à moins de
  4 m, dans sa voie), elle **freine**, s'arrête, klaxonne une fois, et repart quand la voie est libre.
- Une voiture arrêtée est un obstacle (déjà : elle pousse le joueur hors de son emprise ; désormais aussi les
  habitants, qui la contournent par la grille des chemins).
- Bousculer reste drôle : un joueur qui **court** dans une voiture qui roule au pas tombe (comme avant), mais aucune
  voiture ne fonce à travers un personnage.

### Comment c'est construit

- `CrossroadsTraffic` : les voitures suivent une **horloge du trafic** (et non plus l'heure de la partie directement),
  qui ne s'écoule que quand la voie est libre ; l'hôte la fait avancer et la synchronise (une valeur), chaque
  ordinateur en déduit les mêmes poses. Chaque voie a la sienne (la file, la déviation, l'anneau).
- `TrafficCount` (le tracteur) : pareil.
- Test : un personnage posé sur la voie arrête la voiture qui arrive à au moins 1 m de lui ; elle repart quand il
  s'en va.

**Fait (ticket #386).** `TrafficClock` (nouveau, un nœud par voie, synchronisé toutes les 0,25 s) : l'hôte avance
l'horloge par petits pas et, avant chaque pas, regarde où chaque véhicule en mouvement sera dans les 4 m à venir
(sa trajectoire future, échantillonnée) ; si un joueur ou un habitant est dans cette bande (largeur de la voiture
+ 0,45 m), l'horloge s'arrête, la voiture attend, klaxonne une fois et le conducteur lance « Attention ! » ou « On traverse ? », puis repart quand
la voie est libre. `CrossroadsTraffic` (la file, la déviation, l'anneau) et `TrafficCount` (le tracteur) suivent
chacun sa propre horloge. Tests : `tests/test_voitures_attentives.gd`.

## 7. Rien ne scintille

- Deux surfaces visibles **dans le même plan** (à moins de 2 mm), qui se recouvrent et regardent du même côté,
  scintillent. Un contrôle du décor (`DecorCheck.coplanar`) les cherche dans tout le village (mailles du kit comprises)
  et le test échoue en les nommant ; on corrige en surélevant la plus fine (au moins 4 mm) ou en la retirant.
- Les marquages au sol (pointillés, passage piéton, pavés de la place, plancher) ont chacun leur hauteur, déclarée
  dans `Proportions` (une échelle : route 0,05, marquage +6 mm, pavés…).

> **Fait (ticket #387).** `DecorCheck.coplanar` compare les faces planes de toutes les mailles visibles (le kit
> compris) : même plan à 2 mm près, même côté (la normale des sommets), matières différentes, recouvrement d'au moins
> 4 cm². Il ignore les faces tournées vers l'intérieur de leur objet et les dessous posés au sol. Au départ : 85 paires
> (l'herbe sous les planchers, le croisement des deux routes, la terre de la jardinière, les chaînages de la mairie,
> les bandes du panneau du projet, les affiches superposées, les bords des vitres contre leur bois…) ; aujourd'hui
> aucune. L'échelle des hauteurs au sol est dans `Proportions` (herbe 0, plancher 6 mm, pavés 4 cm, route du
> carrefour 4,6 cm, RD 12 5 cm, marquages 5,75 cm, au moins 4 mm entre deux couches). Un plancher est déclaré
> `DecorCheck.floor_of` : un meuble posé au niveau de l'herbe peut s'y enfoncer de ces 6 mm.

## Tests d'expérience

- Devant un habitant qui n'a pas le projet, feuille en main : une seule pastille « Donner le projet », la liste en bas
  à droite contient « Lire », « Poser », « Lancer » ; en marchant le long de la place sans s'arrêter, la pastille ne
  change pas plus d'une fois par seconde.
- Un appui sur la lettre M (AZERTY) ouvre la carte.
- Le bon argument convainc (notification, compteur +1) ; bousculer un partisan ne fait pas baisser le compteur.
- Deux demandes découvertes en solo : une ouverte, une en attente ; la seconde s'ouvre quand la première est rendue.
- Aucune phrase de conversation partagée par deux habitants.
- Personne n'est jamais à l'intérieur de l'emprise d'une voiture qui roule (essai du chapitre, à chaque contrôle).
- Aucune paire de surfaces confondues dans le village.
