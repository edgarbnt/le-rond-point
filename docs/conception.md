# Le Rond-Point : document de conception

> **01/12/2026 : la législation réelle est retirée du jeu** (décision de l'auteur, `cadrage.md`). Tout ce qui parle ici
> de « C'est vrai ? », de règles sourcées ou de procédures réelles est caduc.

> Document vivant. On y note toutes les idées, même les plus bêtes : surtout les plus bêtes.

## Le pitch

Quatre habitants de **Bourg-les-Dossiers** perdent vingt minutes tous les matins au même carrefour. Deux se présentent
aux élections, les deux autres travaillent déjà à la mairie. Leur objectif : obtenir la construction d'**un rond-point**. Entre les subventions, le conseil municipal, l'architecte des Bâtiments de France,
la secrétaire qui ferme entre midi et deux et le maire qui doit inaugurer un parking, il vous faudra des heures.

Les procédures sont **vraies**. Le chaos vient des joueurs.

## Les quatre piliers

1. **On rigole entre potes.** C'est le but numéro un. Si une mécanique n'est pas drôle à plusieurs, on la change.
2. **Tout est vrai.** Chaque procédure, délai ou pièce justificative existe. Le bouton « C'est vrai ? » affiche la vraie règle
   et sa source. C'est ce qui rend la satire drôle, et ce qui fera partager le jeu.
3. **Liberté totale de mal faire.** On peut tamponner n'importe quoi, jeter les dossiers, monter sur la table du conseil.
   Une erreur a une conséquence drôle, jamais un « Game over » sec.
4. **Lisible dans le chaos.** À 4 joueurs qui courent partout, on comprend toujours qui fait quoi et ce qu'il reste à faire.

## La boucle de jeu

- **À court terme :** des journées (8h30 – 17h) pleines de demandes qui arrivent comme les commandes d'*Overcooked* :
  état civil, doléances, courrier, dossiers urgents, imprévus.
- **À long terme :** l'objectif de la partie, le giratoire, qui avance par grandes étapes réelles :
  subvention (DETR), délibérations, budget, marché public, travaux, inauguration.
- **Sanction douce :** les élections tous les X jours. Si les administrés sont mécontents, vous perdez la mairie
  (et vous reprenez avec un handicap ridicule).

## Les mécaniques

### Manipuler des objets physiques
- **Les dossiers sont des objets.** On les porte dans les bras ; une pile trop haute vacille et tombe ; on peut les lancer
  à un coéquipier. Les feuilles volantes s'envolent au moindre courant d'air.
- **Le tampon** est un outil qu'on vise. Il faut tamponner la bonne case. Un tampon au mauvais endroit, et le dossier
  revient trois jours plus tard avec « pièce non conforme ». On peut aussi tamponner « REFUSÉ » sur le front d'un copain.
- **Remplir un formulaire Cerfa à deux** : un joueur a l'information sur un autre document et doit la dicter
  à celui qui écrit (façon *Keep Talking*). Les vrais champs sont drôles tout seuls.
- **La photocopieuse capricieuse** : bourrages, trappes à ouvrir, papier à tirer, machine à secouer. On peut photocopier sa tête.
- Agrafeuse, trombones, enveloppes, timbres, lettre recommandée avec accusé de réception à faire signer au facteur avant qu'il reparte.

### Des moments d'équipe
- **Le conseil municipal** : les joueurs votent pour de vrai ; les conseillers PNJ ont des lubies
  (« Je vote contre tant qu'on n'a pas parlé du parking »).
- **Célébrer un mariage** : lire les articles du Code civil pendant qu'un autre cherche les alliances que le témoin a perdues.
- **Les engins** : tractopelle, peinture des marquages au sol, pose de la sculpture du giratoire
  (on choisit l'œuvre la plus absurde possible).
- **L'inauguration** : ruban tricolore, ciseaux géants, discours, et quelqu'un qui tombe dans la fontaine.

### Les imprévus (inspirés du réel)
- L'architecte des Bâtiments de France refuse la couleur du toit.
- Contrôle de la chambre régionale des comptes dans 10 minutes : on cache tout.
- Coupure de courant, chien perdu, file d'attente qui s'impatiente, imprimante en panne le jour du dépôt.
- La plateforme en ligne : « Votre session a expiré ».

### Ce qui fait rire entre potes
- **Chutes en poupée de chiffon** : sol glissant (avec son panneau jaune), bousculades, escalier avec 40 feuilles qui volent.
- **Chat vocal de proximité** : on n'entend que les joueurs proches. Gros morceau technique, à évaluer.
- **Mode « Opposition municipale »** (option) : un joueur secrètement saboteur dépose des recours et égare les pièces.
- **Costumes** : écharpe, moustaches, gilet orange, casque de chantier.

## Easter eggs et liberté

Tout ce qu'on peut faire « juste pour voir ». À compléter sans limite.

- Tamponner le front d'un copain (« REFUSÉ », « VU », « CONFORME À L'ORIGINAL »).
- Photocopier sa tête ; la photocopie finit affichée au panneau d'affichage légal.
- Mettre l'écharpe tricolore : tous les PNJ vous appellent « Monsieur le Maire » / « Madame la Maire ».
- Faire voter n'importe quoi en conseil municipal : l'abolition du lundi, un jumelage avec un village imaginaire.
- Monter sur le toit de la mairie et décrocher le drapeau.
- Le chien du village qui mange les dossiers laissés par terre.
- Jeter un dossier à la poubelle : il revient le lendemain, en recommandé.
- Sonner la cloche de l'église à 3h du matin : pétition des riverains le lendemain.
- La secrétaire générale de mairie a toujours raison. Toujours. (Et elle rappelle qu'on ne dit plus « secrétaire de mairie » depuis 2023.)
- Déplacer le panneau d'entrée du village : c'est le maire qui fixe les limites de l'agglomération, et donc qui a la police du carrefour. Encore faut-il prendre l'arrêté.
- Un pot de départ en retraite qui bloque la mairie tout un après-midi.

## Les procédures réelles (contenu)

Chaque procédure est un fichier de données : étapes, pièces, interlocuteurs, et **source** de chaque règle.
Les règles non vérifiées sont marquées `a_verifier` et ne s'affichent pas dans « C'est vrai ? ».

### Quête 1 : le dossier de subvention DETR (prototype)
La dotation d'équipement des territoires ruraux (DETR) est une aide de l'État aux investissements des communes rurales.
La liste exacte des pièces est publiée par **chaque préfecture**. Le prototype utilise les pièces les plus courantes :

| Pièce | Où dans le jeu | Statut |
|---|---|---|
| Devis estimatif détaillé | Entreprise de travaux publics | courant, à sourcer par préfecture |
| Plan de situation | Secrétariat de mairie | courant, à sourcer par préfecture |
| Délibération du conseil municipal (projet + plan de financement) | Salle du conseil, puis signature du maire | à sourcer |
| Attestation de non-commencement des travaux | Signature du maire | à sourcer (règle : pas de subvention si les travaux ont commencé avant que le dossier soit complet) |

Règles affichées dans le prototype, à relier à leur texte exact avant la sortie :
- Le conseil municipal adopte le projet et son plan de financement (pas le maire seul).
- Communes de moins de 3 500 habitants : convocation du conseil au moins 3 jours francs avant la séance.
- Subvention de l'État impossible si l'opération a commencé avant que le dossier soit complet.
- La subvention DETR est attribuée par le préfet après avis d'une commission d'élus.

## Direction artistique

Piste **H** retenue : volumes cubiques (piste D), couleurs chaudes et matière peinte avec bouts de papier journal (piste B),
ombre douce, sans contour. Comparatif visuel : `prototypes/web/rond-point-styles.html` et `rond-point-fusion.html`.
À retravailler plus tard : dossiers, interface des quêtes, objets.

## Technique

- **Moteur :** Godot 4.5, GDScript, rendu « Compatibility » (large compatibilité, Steam Deck).
- **Réseau :** un joueur héberge (hôte qui fait autorité), les autres rejoignent. Aucun serveur à payer.
  En développement : réseau local. Pour Steam : lobbies, invitations et transport via GodotSteam.
- **Contenus :** fichiers de données (quêtes, procédures, dialogues), avec les sources juridiques.
- **Tests :** `tools/godot.sh test` (logique) et `tools/godot.sh shot` (captures pour vérifier le rendu).
- **Builds :** GitHub Actions.

## Feuille de route

1. ✅ **Socle** : projet Godot, village porté du prototype, déplacement 3ᵉ personne, caméra, vue en coupe de la mairie, tests.
2. ✅ **Coop en réseau local** (jusqu'à 4) : menu héberger / rejoindre, déplacements synchronisés, test automatique hôte + client.
3. **Objets physiques synchronisés** : porter, lancer, empiler les dossiers ; le tampon.
4. **Système de quêtes en données** et portage de la quête DETR, avec « C'est vrai ? ».
5. **Chutes et chaos** : poupées de chiffon, feuilles volantes, sol glissant.
6. **Steam** : lobbies, invitations (GodotSteam).
7. **Contenu** : journées, demandes, imprévus, conseil, mariage, engins, inauguration, easter eggs.
