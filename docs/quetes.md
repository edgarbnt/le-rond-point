# Écrire une quête

> Format des fichiers `data/quetes/<id>.json`, lus par le moteur de quêtes (`scripts/core/quest_engine.gd`, nœud
> « Quetes », ticket #61). Les quêtes des actes (P8 à P13) s'écrivent ici, sans toucher au code.
> Exemple complet : [`data/quetes/rond_point.json`](../data/quetes/rond_point.json) (la quête du chapitre 1) ; petites
> quêtes d'essai des tests : `tests/quetes/`.

## Principe

Une quête est une suite d'**étapes**. Chaque étape a des **objectifs** (affichés sur le pense-bête) ; quand tous sont
faits, l'étape joue ses **actions de fin** et la suivante commence. Quand la dernière est finie, la quête est terminée.

L'hôte fait autorité : c'est lui qui vérifie les objectifs. L'étape en cours et les objectifs faits sont synchronisés
avec les autres joueurs. Un fichier mal écrit est refusé au chargement avec un avertissement clair dans le journal
(`tools/godot.sh journaux`, catégorie `quetes`), sans planter le jeu ; un test vérifie toutes les quêtes du dossier.

## Format

```json
{
  "id": "exemple",                       // = nom du fichier
  "titre": "Une première estimation",
  "etapes": [
    {
      "id": "plan",
      "titre": "Faire chiffrer le carrefour",            // titre de l'étape (pense-bête)
      "objectifs": [
        {
          "id": "plan_a_calculo",
          "texte": "Apporter le plan de situation à M. Calculo",   // ligne du pense-bête
          "condition": {"type": "remettre", "document": "plan_situation", "pnj": "calculo"},
          "reponse": "calculo_estimation"                // réplique du PNJ qui accepte (facultatif)
        }
      ],
      "indices": ["Un bureau d'études chiffre les travaux…", "Le plan de situation traîne près du carrefour…"],
                                             // indices de la secrétaire générale, du plus vague au plus précis
      "a_la_fin": [{"type": "donner_document", "document": "estimation", "pnj": "calculo", "famille": "orange"}]
    }
  ]
}
```

## Conditions (`objectifs[].condition`)

| `type` | Champs | Fait quand |
|---|---|---|
| `remettre` | `document` (type de `data/documents.json`), `pnj` (rôle), `cases` (facultatif), `garde` (défaut `true`) | Un joueur remet ce document au PNJ (touche d'action face à lui, document en haut de la pile). Toutes les cases doivent être remplies et justes, ou seulement celles de `cases`. Sinon le PNJ le refuse (« Il manque : … »). Avec `garde`, le PNJ garde le document. |
| `envoyer` | `document`, `reponse` (type de document, facultatif), `cases` (facultatif) | Le document, posé dans la bannette « départ » ou sur la boîte aux lettres, revient juste au passage du facteur : l'objectif est fait et la `reponse` (accusé de réception…) arrive dans la bannette « arrivée ». Incomplet ou faux : il revient avec une lettre de retour (`data/lettres.json`), popularité −1. |
| `dossier` | `pieces` ([{`document`, `cases` (facultatif)}]), `reponse` | Les pièces sont déposées une à une (plateforme, bannette ou boîte aux lettres) ; le pense-bête montre l'avancement (« 3/7 »). Quand toutes sont là, le dossier part : complet, la `reponse` arrive et l'objectif est fait ; sinon tout revient avec la lettre de la première pièce qui ne va pas. |
| `document_complet` | `document` | Un document de ce type a toutes ses cases remplies, sans case fausse. |
| `poser` | `document`, `pres_de` [x, z], `rayon` (défaut 1 m) | Un document de ce type est posé (pas porté) à cet endroit. |
| `evenement` | `nom` | Le jeu signale cet événement (`QuestEngine.notify(nom)`) : courrier posté (#62), réplique dite, etc. |
| `delai` | `secondes` | Ce temps est écoulé depuis le début de l'étape. |
| `soutien` | `nombre`, `seuil` (défaut 8) | Au moins `nombre` habitants soutiennent le projet : leur sympathie pour au moins un joueur atteint `seuil` (moteur de relations, ticket #172 ; un habitant aidé une fois suffit, un habitant fâché est contre). Le pense-bête montre « 2/5 », le carnet l'avis de chacun. |
| `vote` | — | Le conseil municipal a adopté le projet (ticket #173) : quand les autres objectifs de l'étape sont faits, un projet (`projet_rond_point`) posé sur la table du conseil est mis au vote (`Council.tally`). Rejeté, il s'envole de la table ; on peut revoter 20 s plus tard. |
| `budget` | `montant`, `don` (facultatif) | Le budget communal atteint `montant` € (ticket #174) ; le pense-bête montre « 268 000 € / 285 000 € ». Avec `don`, chaque habitant qui soutient le projet donne cette somme, une fois, quand on le croise. |
| `accompagner` | `habitant`, `destination` [x, z], `rayon` (défaut 1,8) | L'habitant suit le joueur le plus proche (à moins de 6 m) jusqu'à destination, puis y attend (ticket #205). L'action `liberer_habitant` {`habitant`} lui rend sa journée (à mettre à la fin de la quête). |
| `chantier` | `phase` | Cette phase du chantier est finie (ticket #175, `data/chantier.json`) ; le pense-bête montre « 3/8 ». L'action `chantier` {`phase`} la commence. |

Rôles des PNJ : `secretaire`, `maire`, `entrepreneur`, `calculo`, `conseil_0` à `conseil_3` (`scripts/world/village.gd`).

## Compter (`nombre`) et récompenser (`effet`)

Les conditions `remettre`, `evenement`, `document_complet` et `poser` acceptent `"nombre": 3` : il en faut trois (le
pense-bête affiche « 0/3 », « 1/3 »…). `remettre` à `"pnj": "habitant"` vise n'importe quel habitant sans rôle, et un
habitant ne compte qu'une fois. `"effet": {"popularite": 0.5}` : ce que rapporte chaque réussite.
Événements du jeu : `tract_distribue` (un tract posé sur la boîte aux lettres d'une maison).

## Actions de début (`au_debut`) et de fin (`a_la_fin`)

`au_debut` : jouées quand l'étape commence (mêmes actions que `a_la_fin`). En plus :
`poser_documents` {`document`, `nombre`, `position` [x, y, z], `famille`} pose des documents neufs (une pile de tracts) ; avec `reassort` {`pnj`, `replique`}, la pile revient (et la réplique est dite) quand il n'en reste plus une
feuille depuis 6 s et que l'étape n'est pas finie : des joueurs qui ont tout glissé dans les boîtes ou tout jeté ne
restent jamais bloqués.

## Actions de fin (`a_la_fin`)

| `type` | Champs | Effet |
|---|---|---|
| `donner_document` | `document`, `pnj`, `famille`, `cases` ({case: valeur} déjà remplies) | Un document neuf, dans les bras du joueur qui a fait avancer la quête (sinon posé devant le PNJ). |
| `dire` | `pnj`, `replique` (identifiant de `data/dialogues.json`) | Le PNJ dit cette réplique. |
| `popularite` | `delta` | Popularité (en points). |
| `budget` | `delta` | Budget (en euros). |
| `evenement` | `nom` | Signale un événement (peut faire un objectif de l'étape suivante). |

## Répliques

Les répliques sont dans `data/dialogues.json`. Les réponses communes à tous les PNJ (`remise_merci`,
`remise_incomplet`, `remise_pas_pour_moi`) n'ont pas de `personnage` : l'en-tête de la bulle est celui du PNJ qui
parle. `{manque}` est remplacé par les cases manquantes.

## Pense-bête et indices

Le post-it (en haut à droite) montre les objectifs de l'étape en cours (3 au plus) et les coche quand ils sont faits.
Si l'équipe ne progresse pas pendant 90 s (`--indice-delai`), la secrétaire générale donne l'indice suivant de l'étape
dès qu'un joueur est à portée de voix (8 m) ; la première fois, elle rappelle son titre (règle `secretaire-general`).
Écrire au moins deux indices par étape, du plus vague au plus précis. F7 (hôte) : étape suivante.

## Courrier et lettres de retour

Le courrier (`scripts/objects/mail.gd`, ticket #62) : un document posé dans la bannette « départ » (au bout du comptoir)
ou sur la boîte aux lettres de la place part ; le facteur le rapporte au bout d'un délai (30 s, `--courrier-delai`)
dans la bannette « arrivée ». Un document que personne n'attend revient avec la lettre « destinataire inconnu ».
Les lettres sont dans `data/lettres.json` : `quand` = `probleme` (`manque`, `faux`, `destinataire`), et éventuellement
`document` et `case` ; la plus précise gagne. `{document}`, `{manque}`, `{faux}` sont remplis par le jeu.

## La plateforme en ligne

Le bureau de l'ordinateur de la mairie : un document posé dessus est déposé en ligne (comme au courrier). La première
fois de la partie : « Votre session a expiré » (le document reste, on le reprend et on le repose). Une délibération
dont la mention « transmis » est vide y est transmise au Service des Carrefours (administration inventée), et reste là.

## Gestes, postes à deux et charges lourdes (ticket #207)

Un **poste** de quête secondaire (`"postes"`, voir `scripts/world/quest_spots.gd`) peut demander un geste au lieu d'un
simple appui, avec le texte de son raté (une bêtise drôle ; on réessaie) :

```json
{"id": "reparer", "texte": "Réparer le tracteur", "geste": {"type": "maintenir", "zone": [0.62, 0.82], "duree": 2.2},
 "rate": "CRAC. L'écrou a cassé.", "a_deux": false, "evenement": "tracteur_repare"}
```

- `maintenir` (`zone`, `duree`) : maintenir [E], lâcher dans le vert. `marteler` (`coups`, `tempo`) : [E] quand le
  curseur passe au milieu. `alterner` (`coups`, `duree`) : ◀ ▶ l'un après l'autre. `sequence` (`touches`) : les
  flèches dans l'ordre.
- `"a_deux": true` : la jauge (celle de l'hôte) n'avance que si deux joueurs font le geste ensemble au même poste ;
  en partie solo, on peut le faire seul, plus lentement.

Une étape peut aussi avoir des **charges lourdes** (`scripts/world/heavy_loads.gd`) :

```json
"charges": [{"id": "piano", "forme": "piano", "texte": "le piano de Monique", "depart": [-12.5, 10.8], "angle": 0.0,
             "destination": [3.0, 5.6], "rayon": 1.8, "evenement": "piano_livre"}]
```

Formes : piano, armoire, table, tronc, panneau, canape, statue. Chacun saisit un bout (poignées jaunes) : à deux, on la
soulève et on avance ensemble (trop loin l'un de l'autre, elle tombe) ; seul, on la traîne, très lentement. Arrivée à
destination : l'événement, et elle y reste. Une quête qui ne se découvre qu'en conversation :
`"decouverte": {"type": "conversation"}`.

## Des quêtes variées (ticket #205)

- `poser_objet` accepte `positions` (plusieurs objets du même genre : les quatre poules échappées), et `poser` compte
  les objets avec `nombre`.
- Une étape peut avoir son décor : `"decor": [{"forme": "enclos_troue", "position": [x, z]}]` ; un poste peut
  rapporter ou coûter (`"budget": 4000`, `"popularite": 1`).
- Une réponse de conversation peut faire avancer une quête (`"evenement"`), et un sujet peut attendre une étape
  (`"si": {"quete_etape": "poules_sylvie:oeufs"}`) : voir `docs/conversations.md`.
- Nouvelles quêtes : les poules de Sylvie (chercher, réparer à deux, décider), la promenade de Gérard (accompagner,
  écouter, accompagner, offrir), le tronc de la VC 3 (scier à deux, porter à deux, choisir), le serveur de Nadia
  (porter, brancher, redémarrer, expliquer à Brigitte), la statue du fondateur (porter, nettoyer, raconter, inaugurer),
  la rampe de Kévin (porter, assembler à deux, accompagner, essayer), le piano de Monique ; le tracteur de Sylvie
  rallongé (réparer, pousser à deux, ramener Sylvie).

## Tester une quête

- `tools/godot.sh test` : toutes les quêtes du dossier sont validées.
- `tools/godot.sh partie-chapitre1` : la quête du rond-point jouée de bout en bout à deux (en CI).
- En jeu (hôte) : `--quete=rond_point` commence la quête (`--quete-etape=2` : à la 3e étape) ; `--quete-avancer=4` termine l'étape en cours à 4 s.
- `QuestEngine.force_next_step()` (débogage) termine l'étape en cours.
