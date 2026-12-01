# Les conversations avec les habitants (ticket #206)

Touche d'action devant un habitant (les mains vides, ou sans document à remettre) : il aborde un **sujet**, et on
répond en choisissant une **carte** (1 à 4, clic, flèches + action ; Échap : partir sans répondre, il le prend mal).
Quand il n'a plus de sujet, il **bavarde** (une ligne, sans choix). Les passants anonymes ont leurs propres sujets :
de petites demandes du quotidien, inventées, dont les réponses font bouger la popularité.

Moteur : `scripts/world/conversations.gd` (hôte). Écran : `scripts/ui/dialogue_focus.gd`. Données :
`data/conversations/*.json`, un fichier par habitant, plus `passants.json` et `commun.json`.

## Un sujet

```json
{"id": "gerard_bruit", "habitants": ["gerard"], "si": {"etape_max": "financer"}, "priorite": 0,
 "dit": ["Vous entendez ça ? Le klaxon…", "Si votre rond-point fait taire les klaxons…"],
 "choix": [
   {"texte": "Le rond-point, c'est moins de bruit.", "ton": "franchise", "reponse": "Hm. Je n'ai pas dit oui.",
    "effets": {"sympathie": 4, "confiance": 4}},
   {"texte": "Les travaux seront faits en silence.", "ton": "promet", "reponse": "Je note la promesse.",
    "promesse": {"id": "gerard_silence", "jours": 6, "tenue_si": {"etape": "enrobe"}}},
   {"texte": "Achetez des bouchons d'oreille.", "ton": "bouler", "reponse": "Pour un doyen !", "effets": {"sympathie": -4}}]}
```

- `habitants` : identifiants de `data/habitants.json`, ou `"tous"` (les habitants nommés), ou `"passants"`.
- `priorite` : le plus haut d'abord (présentation : 5 ; fâché : 6 ; suites de promesse : 8 à 9 ; communs : -1 à -2).
- Un sujet n'est abordé qu'**une fois** par joueur, sauf `"repetable": true` (avec `"pause_jours"`).
- `"seulement_suite": true` : n'arrive que par la `suite` d'un choix.
- Dans le texte : `{prenom}`, `{budget}`, `{popularite}`.

## Les conditions (`si`)

`humeur` (["ami", "neutre", "fache"]) · `sympathie_min/max` · `confiance_min/max` · `dette_min` · `heure_min/max`
(22 → 2 : à cheval sur minuit) · `nuit` · `jour_min` · `week_end` · `saison` · `etapes` (étape en cours du rond-point,
« fini » après) · `etape_min/max` · `avis` (["pour", "hesite", "contre"]) · `apres` / `pas_apres` (un sujet déjà
abordé) · `quete_finie` / `quete_pas_finie` · `promesse` (en cours ; une liste = l'une d'elles) · `promesse_tenue` ·
`promesse_rompue`.

## Une réponse

- `ton` : l'événement de relations joué d'abord (`data/relations.json`, avec ses souvenirs, rumeurs et goûts) :
  `ecoute`, `aide`, `promet`, `esquive`, `bouler`, `paye`, `blague` (mal pris par qui déteste les moqueries),
  `flatte`, `franchise` (un peu moins de sympathie, plus de confiance).
- `effets` : `sympathie`, `confiance`, `dette`, `popularite`, `budget` (négatif : la carte affiche le coût),
  `autres` : `{"bernard": -5}` (voisins, rivaux).
- `promesse` : `{id, jours, tenue_si: {quete | etape | sujet}}`. Tenue (quête finie, étape atteinte, ou une réponse
  `"tient": id` dans un sujet de suite) : gros bonus et souvenir « a tenu parole ». Échue : grosse perte, souvenir
  « m'avait promis », rumeur au village. Les sujets `promesse_tenue` / `promesse_rompue` permettent d'en reparler.
- `quete` : découvre une quête secondaire. `evenement` : fait avancer une quête (`QuestEngine.notify`). `suite` :
  enchaîne sur un autre sujet. Condition `quete_etape` : `"poules_sylvie:oeufs"` (la quête en est à cette étape).

## Le bavardage

`"bavardage": [{"habitants": ["gerard"], "si": {...}, "lignes": [...]}]` : les lignes qui conviennent, sans se répéter
avant d'avoir fait le tour.

## Vérifier

`tests/test_conversations.gd` valide toutes les données (habitants, tons, quêtes, suites, conditions). En jeu :
`--parler=kevin@1 --repondre=0@9` (captures 78 et 79).
