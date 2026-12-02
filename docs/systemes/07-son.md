# Système · Le son

> Chantier Q4. Aujourd'hui, les sons sont des bips synthétisés (`core/sounds.gd`) et il n'y a pas de musique :
> c'est sans doute la première cause de l'impression « jeu web ». Direction artistique : fanfare et bal musette,
> voix en charabia (`../direction-artistique.md`).

## Ce qu'on entend

- **Ambiances** par lieu et par heure : oiseaux et vent sur la place, moteurs au carrefour (qui se calment quand le
  rond-point est fini), cloche de l'église, intérieur de la mairie (horloge, photocopieuse, téléphone), nuit
  (grillons).
- **Bruitages** de chaque action (voir le tableau de `06-sensations.md`), en 3D (spatialisés), avec 3 à 5 variantes
  et une légère variation de hauteur pour ne jamais entendre deux fois exactement le même son.
- **Voix en charabia** : chaque personnage a sa hauteur et son timbre ; les syllabes suivent le texte qui s'écrit.
- **Musique** : un thème principal (accordéon, cuivres, clarinette) décliné selon le moment : exploration calme,
  conseil municipal (solennel ridicule), chantier (énergique), urgence (tempo plus rapide), inauguration (fanfare).
  Transitions en fondu enchaîné, la musique baisse pendant les conversations.

## D'où viennent les sons (tout fait par Claude)

1. **Musique** : composée en code (partitions MIDI écrites par script, `tools/audio/`), puis jouée avec une banque de
   sons d'instruments libre (format SoundFont, licence libre à vérifier) par FluidSynth, en OGG. On peut ainsi
   corriger la musique comme du code.
2. **Bruitages** : banques libres de droits **CC0** (domaine public, sans obligation) quand elles existent, retouchées
   (découpe, normalisation) par script ; sinon synthèse plus travaillée qu'aujourd'hui (couches, enveloppes, bruit
   filtré).
3. **Voix** : syllabes synthétisées (formants) par personnage.

Toutes les licences sont notées dans `assets/sons/LICENCES.md`. Aucun son dont la licence n'est pas claire.

## Comment c'est construit

- Bus audio : `Musique`, `Ambiance`, `Effets`, `Voix`, `Interface`, chacun réglable dans les options.
- `Audio` (remplace `core/sounds.gd`) : `Audio.play("tampon", at)`, choix de variante, limite de voix simultanées,
  baisse de la musique pendant les dialogues.
- `MusicDirector` : choisit le morceau selon l'étape, l'heure et les événements.
- `data/sons.json` : chaque nom de son → fichiers, volume, variation, bus.

## Tests

- Chaque son nommé dans `data/sons.json` existe ; chaque action a un son (test de `06-sensations.md`).
- Le partage réseau : un son déclenché par un joueur est entendu chez les autres, à la bonne position.
