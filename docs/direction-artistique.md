# Direction artistique

> Décisions du 24/11/2026. Planche interactive : [`prototypes/web/da/rond-point-da.html`](../prototypes/web/da/rond-point-da.html)
> (logo, personnages 3D, interface, documents, saisons, voix et musique). La capture de fond de la maquette
> d'interface (`hud-bg.jpg`) n'est pas dans le dépôt : l'envoi de fichiers LFS est bloqué depuis l'environnement cloud.

## Les 8 choix

| Sujet | Décision | Détail |
|---|---|---|
| Base visuelle | **Piste H** (déjà retenue) | Volumes cubiques, couleurs chaudes et matière peinte à la main, ombre douce, sans contour |
| Personnages | **Grosse tête** | Tête ≈ 1/3 du corps, corps cubique. Lisible de loin, drôle quand ça tombe |
| Visages | **Expressions peintes** | Yeux et bouche peints sur la face avant de la tête ; une texture par émotion : content, énervé, endormi, paniqué, fier |
| Interface | **Papeterie administrative** | Éphéméride (date, heure, guichet), post-it (pense-bête), fiche cartonnée (budget en cubes, popularité), bulles tapées à la machine (dialogues), fiche bristol tamponnée VRAI (« C'est vrai ? »), étiquette Dymo (action possible) |
| Ambiance | **Saisons + heure du jour** | Chaque journée a sa saison (printemps des élections, été du marché, automne des travaux, novembre gris de la réception, printemps de l'inauguration), la lumière suit l'heure |
| Documents | **Chemises de couleur** | Couleur + pictogramme visibles de loin ; vrai formulaire avec ses cases de près |
| Musique | **Fanfare + bal musette** | Accordéon, cuivres, clarinette ; le tempo s'accélère en cas d'urgence |
| Voix | **Charabia + texte** | Syllabes sans sens, hauteur propre à chaque personnage, texte dans la bulle |
| Logo | **Panneau routier** | Rond bleu « sens giratoire », trois flèches blanches dans le sens inverse des aiguilles d'une montre, lettrage condensé |

## Le code couleur des chemises

| Couleur | Famille | Exemples |
|---|---|---|
| Vert | Actes de la commune | Délibérations, arrêtés, convocations |
| Rose | Argent | Devis, estimations, budget, factures |
| Bleu | Courrier de l'État | Préfecture, subvention DETR, accusés de réception |
| Jaune | Département et voirie | Convention, règlement de voirie |
| Orange | Chantier et technique | Plans, déclaration aux réseaux, comptes rendus |
| Violet | État civil | Naissances, mariages, PACS |
| Kraft | Demandes des habitants | Doléances, formulaires, pétitions |
| Rouge | Lettres de retour | Tout ce qui revient : à traiter vite |

## Les personnages (propositions de tenue)

| Rôle | Attributs fixes (pour reconnaître le rôle de loin) | Proposition |
|---|---|---|
| Maire | Écharpe tricolore | Costume bleu marine, moustache, cheveux gris |
| Adjoint(e) | (à définir : badge ? carnet ?) | Gilet moutarde, lunettes, coupe au carré |
| Secrétaire générale | Chemise verte à la main | Chemisier vert d'eau, chignon, lunettes |
| Agent technique | Gilet orange à bandes, casquette | Tenue de travail verte |

Apparence, prénom et genre se personnalisent au lobby ; seuls les attributs de rôle sont fixes.

## Typographies (planche)

Titres : lettrage condensé façon signalisation (Barlow Condensed) · Texte : Archivo · Post-it : manuscrite (Caveat) ·
Documents et dialogues : machine à écrire (Special Elite) · Étiquettes et données : IBM Plex Mono.
À valider : licences pour le jeu (toutes ces polices sont sous licence libre OFL, à confirmer avant intégration).

## Prochaines étapes

- Retours sur la planche, puis intégration dans Godot : visages peints, proportions, textures par saison.
- L'attribut fixe de l'adjoint(e) reste à trouver.
- Composer (ou commander) la vraie musique ; les sons de la planche sont des esquisses synthétisées.
