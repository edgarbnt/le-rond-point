extends Node3D
## Point d'entrée : lumière, village, caméra, menu, et apparition des joueurs.
##
## Arguments utiles, à passer après « -- » (voir tools/godot.sh) :
##   --solo                     démarre directement en solo (sans menu)
##   --menu                     force l'affichage du menu (captures du menu)
##   --host                     héberge une partie en réseau local (sans menu)
##   --join=127.0.0.1           rejoint une partie (sans menu)
##   --screenshot=/chemin.png   capture une image puis quitte (et vérifie l'interface : chemin.interface.json)
##   --audit-tailles=1280x720,1920x1080   vérifie aussi l'interface à ces tailles d'écran (sans écran : sans image)
##   --shot-at=1.0              moment de la capture (secondes de jeu)
##   --autowalk=2.5             le joueur local marche tout droit pendant N secondes (comptées depuis son apparition) ;
##                              « 3+8 » : à partir de 3 s, pendant 8 s
##   --spawn=x,z                position de départ du joueur local
##   --yaw=0.6                  angle de la caméra (radians)
##   --vue=x,y,z:cx,cy,cz       une caméra fixe, placée en (x, y, z), qui regarde (cx, cy, cz) (captures de référence,
##                              le cadrage des maquettes : ticket #317)
##   --vitrine                  les 4 rôles côte à côte devant la caméra (captures des personnages)
##   --vitrine=expressions      les 9 visages côte à côte (#315)
##   --saison=automne           ambiance imposée (identifiant ou saison, voir data/ambiances.json ; sinon : celle de la journée)
##   --heure=16:45              heure de départ (éphéméride et lumière)
##   --budget=180000            budget de départ (captures, tests réseau)
##   --popularite=46            popularité de départ (captures)
##   --expect-budget=180000     avec --net-report : vérifie que le budget reçu de l'hôte est celui-là
##   --cocher=1                 coche les N premiers objectifs du pense-bête (captures)
##   --action="Texte"           affiche l'étiquette d'action (captures)
##   --dire=4                   (hôte) M. Calculo parle à 4 s de jeu (test de coop des bulles)
##   --parler=kevin@1.5         le joueur local parle à cet habitant à 1,5 s (ticket #206 ; il doit être à portée)
##   --repondre=0@4             et choisit cette réponse à 4 s (captures, test de coop)
##   --avancer=6                à partir de 6 s, le joueur local passe les répliques (E) jusqu'aux réponses (captures)
##   --saisir=1                 le joueur local saisit le bout de charge le plus proche à 1 s (ticket #207)
##   --geste=haie_discorde:mesure@1   le joueur local commence le geste de ce poste à 1 s (captures, ticket #207)
##   --geste-auto               les gestes se jouent tout seuls (tests)
##   --tutoriel                 le tutoriel, même s'il a déjà été fait (captures) ; --tutoriel-etape=5 : à cette étape
##   --dormir=2                 le joueur local va se coucher à 2 s (s'il est devant une maison, la nuit)
##   --bavardage=1              (hôte) plusieurs habitants de la place parlent ensemble à 1 s (bulles, ticket #193)
##   --dialogue-en-grand=3      ouvre l'écran de dialogue sur la bulle la plus récente à 3 s (captures, ticket #193)
##   --expect-dialogue          avec --net-report : vérifie qu'une réplique est arrivée
##   --essai-chapitre           (avec --essai) il joue tout le chapitre en suivant la mission (ticket #286)
##   --essai-profil=distrait    (avec --essai) le joueur qui ne lit rien et se perd (ticket #337)
##   --graine=N                 le hasard de la partie fixé (la même partie à chaque fois)
##   --essai[=SECONDES]         le joueur virtuel joue le tuto puis l'étape 1, comme un débutant (ticket #269 ; voir
##                              tools/godot.sh film) ; il s'arrête au plus tard après SECONDES (300 par défaut)
##   --sans-interface           cache l'éphéméride et la fiche (captures du décor)
##   --expression=fier          expression du joueur local au départ
##   --expect-expression=fier   avec --net-report : vérifie que l'autre joueur a cette expression
##   --pousser=3.5              (hôte) donne un coup à l'objet « place_kraft » à 3,5 s de jeu (test de coop des objets)
##   --expect-objets=13         avec --net-report : vérifie le nombre d'objets (et avec --expect-pousse, qu'il a bougé)
##   --expect-pousse            avec --expect-objets : vérifie que « place_kraft » a bougé et qu'il est arrivé de l'hôte
##   --porter=maire_tampon,maire_rose   le joueur local reçoit ces objets au départ (captures)
##   --prendre=3.6              le joueur local prend les 2 objets les plus proches, 3,6 s après son apparition (test de coop)
##   --expect-porte             avec --net-report : vérifie que le joueur client porte un objet (chez l'hôte et chez lui)
##   --face=1.57                orientation du joueur local au départ (radians, 0 : vers la route) (captures)
##   --viser=0.7                le joueur local vise avec cette force (0 à 1) : trajectoire affichée (captures)
##   --lancer=4.6               le joueur local lance ce qu'il porte 4,6 s après son apparition, force 0,7 (test de coop)
##   --expect-lancer            avec --net-report : affiche LANCER_TEST (position de l'objet lancé), comparée par coop-test
##   --pencher=0.3,0.2          la pile du joueur local penche de cet angle (radians, x et z du monde) (captures)
##   --renverser=6              la pile du joueur local tombe 6 s après son apparition (test de coop)
##   --expect-renverse          avec --net-report : affiche PILE_TEST (position d'un document tombé), comparée par coop-test
##   --tomber=1.2               le joueur local est renversé 1,2 s après son apparition (captures)
##   --bousculer                (hôte) bouscule l'autre joueur 0,6 s après l'avoir vu lancer un objet (test de coop)
##   --expect-chute             avec --net-report : le joueur client est tombé et a tout lâché ; CHUTE_TEST comparée par coop-test
##   --prendre-aussi=id         le joueur local demande aussi cet objet, 0,8 s après --prendre (test de coop)
##   --tamponner=4.5            le joueur local tamponne l'hôte (ou devant lui, en solo) à 4,5 s (test de coop, captures)
##   --expect-tampon            avec --net-report : vérifie que l'hôte porte une marque de tampon (TAMPON_TEST)
##   --marques                  (hôte) pose des marques de tampon sur une chemise et sur M. Calculo (captures)
##   --expect-stats             avec --net-report : affiche STATS (compteurs du joueur client), comparés par coop-test
##   --assis=place_chaise       (hôte) le joueur local s'assoit sur cette chaise à 1 s (test de coop, captures)
##   --pousser-chaise=4         (hôte) la chaise du joueur local reçoit un coup à 4 s (test de coop)
##   --expect-chaise            avec --net-report : CHAISE_TEST (position de la chaise, l'hôte assis dessus), comparée par coop-test
##   --emote=montrer@5.2        le joueur local fait cette émote à 5,2 s après son apparition (test de coop)
##   --expect-emote             avec --net-report : EMOTE_TEST (l'émote du client et son repère, vus d'ici), comparée par coop-test
##   --vitrine=emotes           les 4 émotes côte à côte (captures)
##   --scenario=partie-a-deux   partie scriptée à 2 (passe, tampon, bousculade), voir scripts/core/scenario.gd
##   --scenario=chapitre1       tout le chapitre 1 à 2 (voir scripts/core/scenario_chapitre1.gd)
##   --serie=/dossier           avec --scenario (hôte, avec écran) : une capture à chaque étape
##   --remplir=maire_rose:signature   (hôte) remplit cette case de ce document au départ (test de coop) ;
##                              plusieurs : « id:case=valeur;id:case2~travers » (~travers, ~faux : l'état)
##   --expect-document=maire_rose     avec --net-report : DOC_TEST (état des cases du document), comparé par coop-test
##   --examiner=conseil_vert    le joueur local porte ce document et le regarde de près (captures)
##   --signer=secretariat_vert@4.7   le joueur local signe ce document qu'il porte à 4,7 s (test de coop)
##   --minijeu=champ            avec --examiner : le mini-jeu en cours sur la feuille (captures : signature, tampon, champ)
##   --jour=3                   (hôte) commence à cette journée (data/journees.json) : date, saison, quête
##   --cinematique              avec --jour=1 et une capture : joue quand même la cinématique d'ouverture
##   --cinematique-depuis=carton avec --cinematique : commence à ce plan de data/cinematiques/ouverture.json (« large »,
##                              « titre », « carton », « mairie »…) ou au plan d'une réplique (« voiture_4 ») (captures)
##   --voter=0.3                (hôte) à 0,3 s, le conseil vote le projet : la séance mise en scène (captures, #288) ;
##                              avec --cinematique-depuis=pour : à partir de ce plan de data/cinematiques/conseil.json
##   --petanque=5               (hôte) à 5 s, la caisse de boules sort et l'hôte lance les 6 boules (test de coop, captures)
##   --expect-petanque          avec --net-report : PETANQUE_TEST (position d'une boule, ardoise), comparée par coop-test
##   --lobby                    (hôte) le lobby avant la partie, même sans passer par le menu (captures)
##   --faux-joueur=Camille      (hôte) un deuxième joueur fictif dans le lobby (captures)
##   --equipe=Camille:2:3       le joueur local demande ce prénom, cette couleur et cette coiffure (test de coop)
##   --expect-equipe            avec --net-report : EQUIPE_TEST (l'équipe vue d'ici), comparée par coop-test
##   --sauvegarde=/chemin.json  le fichier de sauvegarde (sinon user://partie.json)
##   --reprendre                (hôte) reprend la partie enregistrée (test de coop)
##   --sans-cinematique         (hôte) pas de cinématique d'ouverture à la journée 1 ; les scènes de quête (conseil,
##                              chantier, inauguration…) ne se jouent pas non plus
##   --horloge-arretee          (hôte) l'heure ne tourne pas (elle est toujours arrêtée pendant une capture)
##   --fin-de-journee=2         (hôte) il est 17h à 2 s : carton d'ellipse, puis journée suivante (captures, tests)
##   --quete=rond_point         (hôte) commence cette quête (data/quetes/rond_point.json) au départ (par défaut : celle
##                              de la journée ; « aucune » : pas de quête)
##   --indice-delai=2           secondes sans progrès avant un indice de la secrétaire générale (captures)
##   --quete-etape=2            avec --quete : commence à cette étape (0 : la première)
##   --quete-avancer=4          (hôte) l'étape en cours est considérée comme faite à 4 s (test de coop)
##   --expect-quete=1           avec --net-report : QUETE_TEST (quête, étape, objectifs faits), comparée par coop-test ;
##                              vérifie que l'étape en cours est celle-là
##   --courrier-delai=0.2       délai du facteur (secondes) : un envoi revient au bout de ce temps (captures, tests)
##   --envoyer=secretariat_bleu (hôte) envoie ce document au courrier à 0,2 s (captures : une lettre de retour)
##   --plateforme=maire_note    (hôte) pose ce document sur le bureau de l'ordinateur à 0,3 s (captures : la plateforme)
##   --nouveau=accuse_reception (hôte) un document neuf de ce type apparaît (id « accuse_reception_1 ») (captures)
##   --expect-jour=2            avec --net-report : JOUR_TEST (journée et date), comparée par coop-test
##   --expect-defi              avec --net-report : DEFI_TEST (le défi secret du client, vu par l'hôte et par lui)
##   --quitter-avec-hote        (client, tests) quitte quand l'hôte part (au lieu de revenir au menu)
##   --partir-apres-rapport=2   (hôte, tests) quitte 2 s après son rapport
##   --montrer=conseil_0:maire_rose   (hôte) à 3 s, montre ce document à ce conseiller (test de coop)
##   --decouvrir=chat_monique   (hôte) à 0,5 s, ces quêtes secondaires sont découvertes (captures, tests)
##   --conduire=velo            le joueur local monte sur ce véhicule à 0,8 s (velo, voiturette, tracteur ; captures)
##   --rumeur=kevin:bouscule    (hôte) dès le début, le joueur local a renversé Kévin, et tout le village le sait (captures)
##   --mode=une_heure           (hôte) le mode de partie : libre (par défaut) ou une_heure (ticket #135)
##   --poste=fete_du_village:tables   (hôte) à 1 s, l'hôte utilise ces postes de quête (captures)
##   --chantier=creuser@3       (hôte) à 3 s, le chantier passe à cette phase (--chantier-faits=1 : emplacements faits)
##   --expect-chantier=1:1      avec --net-report : CHANTIER_TEST (phase, emplacements faits), comparé à ces valeurs
##   --ruban=3                  (hôte) à 3 s, le joueur local coupe le ruban du rond-point fini (inauguration, captures)
##   --seance=2                 (hôte) à 2 s : le conseil est convoqué et le projet posé sur sa table (vote, captures)
##   --carnet=1.5               le carnet (J) s'ouvre à 1,5 s (captures)
##   --glisser=1.5              à 1,5 s, le joueur local se met devant la boîte aux lettres la plus proche et y glisse le
##                              document du dessus de sa pile (captures des gestes, ticket #252)
##   --donner=1.5               à 1,5 s, le joueur local se met face à l'habitant le plus proche et lui donne le document
##                              du dessus de sa pile (captures des gestes, ticket #252)
##   --relation=kevin:-50:bouscule   (hôte) ce que pense cet habitant du joueur local : sympathie, souvenir (captures) ;
##                              plusieurs habitants séparés par des virgules (kevin:20,gerard:-30)
##   --expect-conseil           avec --net-report : CONSEIL_TEST (les jauges des conseillers), comparé par coop-test
##   --date=2026-11-30          (hôte) une nouvelle partie commence à cette date (sinon : aujourd'hui ; captures et
##                              tests : les dates de l'histoire)
##   --net-report=8             affiche l'état des joueurs à N secondes (tests réseau)
##   --expect-players=2         avec --net-report : vérifie la coop, affiche COOP OK / COOP ÉCHEC
##   --quit-at=12               quitte à N secondes

const TEST_PROP := "place_kraft"  ## chemise poussée par le test de coop

var rig: CameraRig
var ambiance: Ambiance
var village: Village
var players: Node3D
var objects: Props
var stamps: Stamps
var stats: Stats
var quests: QuestEngine
var mail: Mail
var days: Days
var challenges: Challenges
var roster: Roster
var lobby: Lobby
var _use_lobby := false
var _resume := {}  ## la sauvegarde à reprendre (ticket #94), {} pour une nouvelle partie
var lunch: LunchBreak
var _boules_thrown := 0
var _boule_next := -1.0
var spawner: MultiplayerSpawner
var menu: MainMenu
var game_state: GameState
var interface: Interface
var _slots := {}  ## (hôte) identifiant réseau -> place
var _args := {}
var _sim_time := 0.0
var _shooting := false
var _reported := false
var _expression_set := false
var _said := false
var _chatted := false
var _talked := false
var _slept := false
var _grabbed := false
var _gestured := false
var _answered := false
var _focused := false
var _kicked := false
var _given := false
var _picks := 0
var _thrown := false
var _toppled := false
var _first_picked := ""
var _fell := false
var _face_seen := false
var _also_picked := false
var _stamped := false
var _posted := false
var _handed := false
var _marked := false
var _seated := false
var _chair_kicked := false
var _emoted := false
var _filled := false
var _examined := false
var _quest_started := false
var _quest_advanced := false
var _mail_sent := false
var _voted := false
var _platform_done := false
var _day_ended := false
var _team_set := false
var _shown_council := false
var _relation_set := false
var _session_held := false
var _chantier_set := false
var _discovered := false
var _notebook_open := false
var _map_open := false
var _destination_set := false
var _drive_started := false
var _rumor_set := false
var _spots_done := false
var _reported_at := 0.0
var _cinematic_runs := 0  ## les cinématiques déjà jouées sur cet ordinateur (Cutscenes.runs)
var _tutorial_started := false
var _playtest: Playtest  ## le joueur virtuel (--essai, ticket #269)
var _clock_after_cinematic := false
var cinematic: CutscenePlayer
var cutscenes: Cutscenes  ## « Cinematiques » : l'hôte lance les cinématiques, les votes pour passer (ticket #262)
var _new_doc_done := false
var _signed := false
var _bumped := false
var _fall_seen_at := -1.0
var _throw_seen_at := -1.0
var _me_since := -1.0  ## moment où le joueur local est apparu (un client attend la connexion : durée variable)


func _ready() -> void:
	_args = _parse_args()
	if _args.has("screenshot") and DisplayServer.get_name() == "headless":  # vérification sans écran (ticket #253)
		var sizes := _audit_sizes()
		get_window().size = UiAudit.parse_size(sizes[0] if not sizes.is_empty() else "1280x720")
	if _args.has("graine"):  # (essai du chapitre : la même partie à chaque fois, ticket #286)
		seed(int(str(_args["graine"])))
	elif _args.has("screenshot"):
		seed(47)  # captures : le même hasard à chaque fois (animations des PNJ…), pour comparer avant / après
	Fonts.apply_to_interface()  # polices de la planche pour toute l'interface
	add_to_group("bug_state")
	Log.info("jeu", "Démarrage, arguments : %s" % [_args])
	_build_environment()
	if _args.has("vitrine-perso"):
		ambiance.set_hour(10.5, false)
		add_child(CharacterShowcase.new(_args))
		set_process(false)
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	game_state = GameState.new()  # « EtatPartie » : même chemin sur tous les ordinateurs, l'hôte fait autorité
	add_child(game_state)
	add_child(Dialogue.new())  # « Dialogues » : même chemin partout, l'hôte y envoie les répliques des PNJ
	interface = Interface.new()
	interface.visible = false  # affichée une fois la partie lancée
	add_child(interface)
	add_child(Tutorial.new())  # « Tutoriel » : la première fois, le guide pas à pas (ticket #217)
	interface.bind(game_state)
	add_child(Notifications.new())  # en haut au centre, une à la fois (ticket #253)
	add_child(DebugOverlay.new())
	village = Village.new()
	add_child(village)
	_setup_ambiance()
	objects = Props.new()  # « Objets » : même chemin partout, l'hôte les crée et fait autorité
	add_child(objects)
	rig = CameraRig.new()
	rig.yaw = float(_args.get("yaw", 0.0))
	add_child(rig)
	players = Node3D.new()
	players.name = "Players"
	add_child(players)
	objects.players_root = players
	stamps = Stamps.new()  # « Tampons » : même chemin partout, l'hôte y envoie les coups de tampon
	add_child(stamps)
	stamps.players_root = players
	add_child(LittleScenes.new())  # « PetitesScenes » : les gestes qui comptent, joués chez chacun (ticket #332)
	var mischief := Mischief.new()  # « Betises » : les bêtises en chaîne, menées par l'hôte (ticket #299)
	mischief.enabled = not _args.has("sans-betises")  # (le test de coop compare un monde immobile)
	add_child(mischief)
	var pompon := Pompon.new()  # « Pompon » : le chat de Mme Clocher vit sa vie (ticket #300)
	pompon.village = village
	add_child(pompon)
	stats = Stats.new()  # « Statistiques » : tenues par l'hôte, pour les trophées de fin
	add_child(stats)
	stats.watch(objects, stamps, village)
	stamps.stamped.connect(func(stamper: int, kind: String, id: String) -> void:  # un habitant tamponné s'en souvient
		if kind == "pnj" and Relations.current() != null:
			Relations.current().record_npc(stamper, int(id), "tamponne"))
	quests = QuestEngine.new()  # « Quetes » : l'hôte mène la quête en cours (ticket #61)
	quests.hint_delay = float(_args.get("indice-delai", QuestEngine.HINT_DELAY))
	add_child(quests)
	interface.post_it.follow(quests)
	mail = Mail.new()  # « Courrier » : bannettes, facteur, lettres de retour (ticket #62)
	mail.delay = float(_args.get("courrier-delai", -1.0))  # sans délai imposé : le facteur passe à heures fixes
	add_child(mail)
	roster = Roster.new()  # « Equipe » : rôles, prénoms, apparences (ticket #90)
	add_child(roster)
	if _args.has("mode"):  # partie libre ou d'une heure (ticket #135)
		roster.mode = str(_args["mode"])
	add_child(TrafficCount.new())
	add_child(CrossroadsTraffic.new())  # le carrefour vivant : la file, la déviation, le rond-point (ticket #287)
	add_child(Photocopier.new())
	add_child(Council.new())  # « Conseil » : les conseillers municipaux et leurs jauges (ticket #103)
	add_child(Chantier.new())  # « Chantier » : le rond-point en phases (tickets #175, #176)
	add_child(Relations.new())  # « Relations » : ce que chaque habitant pense de chaque joueur (ticket #124)
	add_child(Attention.new())  # « Attention » : qui a le droit de parler sans qu'on le lui demande (ticket #276)
	add_child(Audio.new())  # « Audio » : bruitages, ambiances, cloche (tickets #280, #281)
	add_child(Conversations.new())
	add_child(Sleep.new())
	add_child(Gestures.new())
	add_child(HeavyLoads.new())  # « Charges » : piano, armoire, tronc… à porter à deux (ticket #207)  # « Gestes » : maintenir, marteler, alterner, suite de touches ; à deux (ticket #207)  # « Sommeil » : la nuit, rentrer dormir devant une maison ; tous couchés : le lendemain 7h  # « Conversations » : reparler aux habitants, répondre, promettre (ticket #206)
	add_child(Presentations.new())  # le crescendo : chaque verbe présenté par un personnage (ticket #404)
	add_child(SideQuests.new())  # « QuetesSecondaires » : les quêtes à découvrir (ticket #127)
	add_child(QuestSpots.new())  # « PostesDeQuete » : ce qu'on fait pour elles (ticket #128)
	add_child(Schedules.new())  # « EmploisDuTemps » : les habitants vont et viennent selon l'heure (ticket #129)
	add_child(Vehicles.new())  # « Vehicules » : vélo, voiture sans permis, tracteur de l'agent (ticket #131)
	lunch = LunchBreak.new()  # « PauseDejeuner » : pétanque et boulettes (ticket #38)
	lunch.stats = stats
	lunch.players_root = players
	add_child(lunch)
	days = Days.new()  # « Journees » : horloge, fin de journée, ellipses (ticket #76)
	days.state = game_state
	days.ambiance = ambiance
	days.season_override = str(_args.get("saison", ""))
	add_child(days)
	days.day_started.connect(_on_day_started)
	cutscenes = Cutscenes.new()
	cutscenes.disabled = _args.has("sans-cinematique")
	add_child(cutscenes)
	days.day_ended.connect(_on_day_ended)
	if _args.has("sauvegarde"):
		SaveGame.path = str(_args["sauvegarde"])
	if _args.has("reprendre"):
		_resume = SaveGame.read()
	challenges = Challenges.new()  # « Defis » : un défi secret par joueur et par journée (ticket #37)
	challenges.players_root = players
	challenges.stats = stats
	add_child(challenges)
	if _args.get("scenario", "") == "partie-a-deux":
		var sc := Scenario.new()
		sc.players = players
		sc.objects = objects
		sc.stamps = stamps
		sc.stats = stats
		sc.serie = str(_args.get("serie", ""))
		add_child(sc)
	elif _args.get("scenario", "") == "chapitre1":
		var s1 := Chapter1Scenario.new()
		s1.players = players
		s1.objects = objects
		s1.quests = quests
		s1.serie = str(_args.get("serie", ""))
		add_child(s1)
	spawner = MultiplayerSpawner.new()
	spawner.name = "PlayerSpawner"
	add_child(spawner)
	spawner.spawn_path = spawner.get_path_to(players)
	spawner.spawn_function = _spawn_player
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: _back_to_menu("Impossible de rejoindre cette adresse."))
	multiplayer.server_disconnected.connect(func() -> void:
		if _args.has("quitter-avec-hote"):
			if _args.has("net-report") and not _reported:  # (tests) pas encore de rapport : on dit ce qu'on a vu
				_reported = true
				Log.warn("test", "L'hôte est parti avant le rapport de ce client")
				_net_report()
			get_tree().quit()  # (tests) le client reste jusqu'au départ de l'hôte, puis s'en va
		else:
			_back_to_menu("L'hôte a quitté la partie."))
	rig.position = Vector3.ZERO
	rig.camera.position = Vector3(0, 6, 9)
	rig.camera.look_at(Vector3(0, 0.5, -3))
	if _args.has("vitrine"):
		_build_showcase()
	if _args.has("host"):
		_start_host()
	elif _args.has("join"):
		_start_join(str(_args["join"]))
	elif not _args.has("menu") and (_args.has("solo") or _args.has("screenshot") or _args.has("autowalk") or _args.has("banc")):
		_start_solo()
		if _args.has("banc"):  # le banc de mesure des performances (ticket #319)
			add_child(Bench.new(Bench.parse_levels(str(_args["banc"]) if str(_args["banc"]) != "true" else "")))
	else:
		_show_menu()


# ---------------------------------------------------------------- démarrage

func _show_menu() -> void:
	menu = MainMenu.new()
	add_child(menu)
	menu.solo_requested.connect(_start_solo)
	menu.host_requested.connect(_start_host)
	menu.join_requested.connect(_start_join)
	menu.resume_requested.connect(func() -> void:
		_resume = SaveGame.read()
		if _resume.is_empty():
			_fail("Cette sauvegarde est illisible : nouvelle partie.")
		_start_host())


func _close_menu() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	interface.visible = not _args.has("vitrine") and not _args.has("sans-interface")
	for i in int(_args.get("cocher", 0)):  # captures : objectifs déjà cochés
		interface.post_it.check_next()
	if _args.has("ordre-de-mission"):  # captures : l'ordre de mission tenu en main (touche A maintenue, ticket #334)
		Input.action_press("mission")
	if _args.has("action"):  # captures : étiquette d'action affichée
		Interface.show_action(str(_args["action"]))


func _start_solo() -> void:
	Log.info("reseau", "Partie solo")
	Net.leave()
	_close_menu()
	_spawn_for(1)
	objects.spawn_all()
	roster.start()


func _start_host() -> void:
	var err := Net.host()
	Log.info("reseau", "Hébergement sur le port %d : %s" % [Net.port(), error_string(err)])
	if err != OK:
		_fail("Impossible d'héberger (le port %d est peut-être déjà utilisé)." % Net.port())
		return
	_use_lobby = menu != null or _args.has("lobby")  # depuis le menu : le lobby ; tests et captures : tout de suite
	_close_menu()
	_spawn_for(1)
	objects.spawn_all()
	if _use_lobby:
		_open_lobby()
	else:
		roster.start()
	var ips := Net.lan_addresses()
	Notifications.push("Adresse à donner aux amis : %s (F3 pour la revoir)" % (ips[0] if ips.size() > 0 else "pas de réseau local détecté"), 8.0)


func _start_join(address: String) -> void:
	if address == "":
		_fail("Indique l'adresse de l'hôte.")
		return
	var err := Net.join(address)
	Log.info("reseau", "Connexion à %s : %s" % [address, error_string(err)])
	if err != OK:
		_fail("Adresse invalide.")
		return
	if menu != null:
		menu.set_busy(true)
		menu.set_status("Connexion à %s…" % address)


func _on_connected() -> void:
	_use_lobby = menu != null or _args.has("lobby")
	_close_menu()  # le personnage arrive tout seul : c'est l'hôte qui le crée


## Le lobby (ticket #90) : choisir son rôle, son prénom, son apparence ; l'hôte lance la partie.
func _open_lobby() -> void:
	if lobby != null:
		return
	lobby = Lobby.new()
	lobby.roster = roster
	lobby.start_requested.connect(func() -> void: roster.start())
	add_child(lobby)
	interface.visible = false  # la papeterie de la partie attend le lancement


func _close_lobby() -> void:
	if lobby != null:
		lobby.queue_free()
		lobby = null
		interface.visible = not _args.has("vitrine") and not _args.has("sans-interface")


func _fail(message: String) -> void:
	if menu != null:
		menu.set_status(message)
		menu.set_busy(false)
	else:
		Log.error("menu", message)


func _back_to_menu(message: String) -> void:
	Log.warn("reseau", "Retour au menu : " + message)
	Net.last_message = message
	Net.leave()
	get_tree().reload_current_scene()


# ---------------------------------------------------------------- joueurs (côté hôte)

func _on_peer_connected(id: int) -> void:
	Log.info("reseau", "Pair connecté : %d" % id)
	if multiplayer.is_server():
		_spawn_for(id)


func _on_peer_disconnected(id: int) -> void:
	Log.info("reseau", "Pair déconnecté : %d" % id)
	if not multiplayer.is_server():
		return
	_slots.erase(id)
	roster.remove_member(id)
	objects.release_all(id)  # il lâche tout là où il est
	var p := players.get_node_or_null(str(id))
	if p != null:
		p.queue_free()


func _spawn_for(id: int) -> void:
	var slot := Slots.first_free(_slots.values(), Net.MAX_PLAYERS)
	if slot < 0:
		Log.warn("joueurs", "Partie pleine, le joueur %d n'a pas de place" % id)
		return
	_slots[id] = slot
	roster.add_member(id, slot)
	Log.info("joueurs", "Apparition du joueur %d (place J%d)" % [id, slot + 1])
	spawner.spawn({"id": id, "slot": slot})


## Appelée sur TOUS les ordinateurs avec les mêmes données : le personnage existe partout.
func _spawn_player(data: Variant) -> Node:
	var d: Dictionary = data
	var p := Player.new()
	p.name = str(d["id"])
	p.peer_id = d["id"]
	p.slot = d["slot"]
	p.position = Slots.spawn_position(p.slot)
	if _args.has("spawn") and p.peer_id == multiplayer.get_unique_id():
		var xz := str(_args["spawn"]).split(",")
		p.position = Vector3(float(xz[0]), 0, float(xz[1]))
	return p


## Pour les rapports de bug (F8) : l'état de la partie.
func bug_state() -> Dictionary:
	var ps := []
	for p: Player in players.get_children():
		ps.append({"id": p.peer_id, "place": p.slot + 1, "local": p.is_local(), "position": str(p.global_position)})
	return {"temps_simule": _sim_time, "joueurs": ps, "camera_yaw": rig.yaw if rig != null else 0.0}


func _local_player() -> Player:
	for p in players.get_children():
		if p is Player and (p as Player).is_local():
			return p
	return null


## La cinématique d'ouverture, sur cet ordinateur (tickets #77, #262) : le joueur attend, l'interface du jeu se cache
## (aucune interface pendant une cinématique), puis revient quand la main est rendue (le post-it se recolle).
func _play_cinematic(me: Player) -> void:
	cinematic = CutscenePlayer.new()
	add_child(cinematic)
	if not cinematic.load_cutscene(Cutscenes.source_for(cutscenes.playing, cutscenes.params)):
		cinematic.queue_free()
		if multiplayer.is_server():
			cutscenes.end()
		return
	var from := str(_args.get("cinematique-depuis", ""))
	if from != "" and not cinematic.has_shot(from):  # (captures) on attend la scène qui a ce plan : les autres passent
		cinematic.queue_free()
		if multiplayer.is_server():
			cutscenes.end()
		return
	cinematic.director = cutscenes
	cinematic.first_time = not Controls._automated() and not CutscenePlayer.seen(cutscenes.playing)
	if _args.has("scenario"):
		cinematic.speed = 40.0  # la partie scriptée joue les cinématiques en accéléré
	if multiplayer.is_server() and cutscenes.playing != "ouverture":  # l'heure attend la fin de la cinématique
		_clock_after_cinematic = days.running
		days.running = false
	me.frozen = true
	interface.hud_hidden = true  # l'interface de jeu se range (le défi secret attend aussi, ticket #260)
	var notes := get_tree().get_first_node_in_group("notifications") as Notifications
	if notes != null:  # les notifications attendent aussi (ticket #262)
		notes.visible = false
		notes.process_mode = Node.PROCESS_MODE_DISABLED
	var then_report := cutscenes.playing == "inauguration"  # le bilan suit : l'interface de jeu l'attend (ticket #292)
	cinematic.finished.connect(func() -> void:
		me.frozen = false
		if then_report:
			interface.hold_for_report()
		interface.hud_hidden = false
		if notes != null:
			notes.visible = true
			notes.process_mode = Node.PROCESS_MODE_INHERIT
		if multiplayer.is_server():
			cutscenes.end()
			days.running = _clock_after_cinematic)
	cinematic.play(ambiance, from)


## Hôte : le décalage du calendrier de la partie (ticket #117). Une partie reprise garde le sien ; une nouvelle partie
## commence à la date réelle (ou `--date=AAAA-MM-JJ`) ; les parties automatiques (captures, tests) gardent les dates
## de l'histoire, pour des résultats identiques d'un jour à l'autre.
func _date_offset() -> int:
	if not _resume.is_empty():
		var automated_resume := ["scenario", "net-report", "quit-at", "screenshot", "banc"].any(func(k: String) -> bool: return _args.has(k))
		return GameState.resume_offset(int(_resume.get("decalage_date", 0)), str(_resume.get("enregistree_le", "")),
			"" if automated_resume else GameState.today())  # les jours passés sans jouer passent aussi (ticket #136)
	var first := str(days.days[0]["date"]) if not days.days.is_empty() else "2026-03-14"
	if _args.has("date"):
		return GameState.days_between(first, str(_args["date"]))
	var automated := ["scenario", "net-report", "quit-at", "screenshot", "banc"].any(func(k: String) -> bool: return _args.has(k))
	return 0 if automated else GameState.days_between(first, GameState.today())


## Hôte : 17h, fin de journée : la partie est enregistrée pour reprendre à la suivante (ticket #94).
func _on_day_ended(index: int) -> void:
	var automated := ["scenario", "net-report", "quit-at", "screenshot", "banc"].any(func(k: String) -> bool: return _args.has(k))
	if multiplayer.is_server() and index + 1 < days.days.size() and (_args.has("sauvegarde") or not automated):
		# (les tests et les captures n'écrasent jamais la vraie sauvegarde : seulement un fichier donné)
		SaveGame.write(SaveGame.snapshot(index + 1, game_state, quests, objects, stats, challenges, roster))


## Une journée commence (sur tous les ordinateurs) : l'hôte lance sa quête si aucune n'est en cours (ticket #76).
func _on_day_started(index: int) -> void:
	if index < 0 or not multiplayer.is_server() or not _quest_started:
		return
	challenges.new_day(index)  # un nouveau défi secret pour chacun
	var q := str(days.days[index].get("quete", ""))
	if q != "" and q != quests.quest_id and (quests.quest.is_empty() or quests.is_finished()) and _args.get("quete", "") != "aucune":
		quests.start(q)


# ---------------------------------------------------------------- monde

func _build_environment() -> void:
	ambiance = Ambiance.new()
	add_child(ambiance)


## Saison et heure de départ (arguments de capture), une fois le village construit.
func _setup_ambiance() -> void:
	ambiance.set_season(str(_args.get("saison", ambiance.season.get("id", ""))))
	if _args.has("heure"):
		var h := Ambiance.parse_hour(str(_args["heure"]))
		if h < 0.0:
			Log.warn("ambiance", "Heure illisible : « %s » (attendu : 16:45)" % _args["heure"])
		else:
			game_state.hour = h
	if _args.has("budget"):  # réglages de test et de capture
		game_state.budget = int(_args["budget"])
	if _args.has("popularite"):
		game_state.popularity = float(_args["popularite"])
	ambiance.set_hour(game_state.hour, false)
	# la lumière suit l'heure de la partie (reçue de l'hôte chez les clients), en douceur
	game_state.changed.connect(func() -> void:
		ambiance.set_hour(game_state.hour)
		village.set_counter_closed(game_state.counter_state() == GameState.Counter.CLOSED))  # la nuit (ticket #199)
	village.set_counter_closed(game_state.counter_state() == GameState.Counter.CLOSED)


## Le n-ième passant sans nom du village (pas un habitant de data/habitants.json).
func _anonymous_npc(n: int) -> Node3D:
	var k := 0
	for p: PersonModel in village.all_npcs:
		if not p.has_meta("habitant") and not village.npcs.values().has(p):
			if k == n:
				return p
			k += 1
	return null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_hour") and game_state.is_authority():  # F5 : une heure plus tard (hôte, débogage)
		game_state.hour = fposmod(game_state.hour + 1.0, 24.0)
	elif event.is_action_pressed("debug_season"):  # F6 : saison suivante (débogage)
		ambiance.next_season()


# ---------------------------------------------------------------- automatisation (tests, captures)

## Les 4 rôles alignés sur la place, face à la caméra, pour comparer à la planche de DA.
func _build_showcase() -> void:
	var showcase := Node3D.new()
	showcase.name = "Vitrine"
	showcase.position = Vector3(0.3, 0, 1.45)
	add_child(showcase)
	var faces := str(_args["vitrine"]) == "expressions"
	var emotes := str(_args["vitrine"]) == "emotes"
	var count := PersonRig.FACES.size() if faces else PersonModel.ROLES.size()  # (les neuf visages de la fabrique, #315)
	for i in count:
		var m := PersonModel.new()
		m.apply_role(PersonModel.ROLES[i % PersonModel.ROLES.size()])
		if faces:
			m.expression = PersonRig.FACES[i]
		elif _args.has("expression"):
			m.expression = str(_args["expression"])
		m.position = Vector3((i - (count - 1) / 2.0) * 0.95, 0, 0)
		showcase.add_child(m)
		if emotes:  # chacun son émote, rejouée en boucle pour les captures
			var e: String = PersonModel.EMOTES[i]
			m.set_expression({"applaudir": "fier", "raler": "enerve", "klaxon": "content", "montrer": "content"}[e])
			var t := Timer.new()
			t.wait_time = 1.2  # première fois à 1,2 s, puis en boucle
			t.autostart = true
			t.timeout.connect(func() -> void: m.play_emote(e))
			m.add_child(t)
			if e == "montrer":
				var ping := PingMarker.new()
				showcase.add_child(ping)
				ping.position = m.position + Vector3(0.6, 0, 1.4)
	rig.target = showcase
	rig.snap()


func _physics_process(delta: float) -> void:
	_sim_time += delta
	var me := _local_player()
	if me != null and _args.has("expression") and not _expression_set:
		_expression_set = true
		me.set_expression(str(_args["expression"]))
	if _args.has("dire") and not _said and _sim_time >= float(_args["dire"]) and multiplayer.is_server():
		_said = true  # test de coop : l'hôte fait parler M. Calculo
		Dialogue.say_line(village.npcs["calculo"], "calculo_estimation")
	if _args.has("bavardage") and not _chatted and _sim_time >= float(_args["bavardage"]) and multiplayer.is_server():
		_chatted = true  # captures : quatre personnes de la place parlent en même temps, les bulles s'écartent
		var chat := [["calculo", "calculo_estimation"], [0, "avis_projet_pour"], [1, "avis_projet_hesite"], ["kevin", "habitant_projet"]]
		for c: Array in chat:
			var who: Node3D = village.npcs.get(c[0]) if c[0] is String else _anonymous_npc(int(c[0]))
			if who != null:
				Dialogue.say_line(who, str(c[1]), "habitant")  # (des réactions : quatre à la fois, pour la disposition)
	if me != null and _args.has("parler") and not _talked and _sim_time >= float(str(_args["parler"]).get_slice("@", 1)):
		_talked = true  # le joueur local parle à un habitant (ticket #206)
		var who := str(_args["parler"]).get_slice("@", 0)
		for i in village.all_npcs.size():
			if str(village.all_npcs[i].get_meta("habitant", "")) == who:
				Conversations.current().request_talk(i)
	if _args.has("avancer") and _sim_time >= float(_args["avancer"]) and fmod(_sim_time, 0.5) < 0.1:
		var f := DialogueFocus.current()
		if f != null and f.is_open() and not f.choices_ready():
			f.press()  # (la conversation attend le joueur, ticket #259)
	if me != null and _args.has("saisir") and not _grabbed and _sim_time >= float(_args["saisir"]):
		_grabbed = true
		var pr := HeavyLoads.current().prompt_for(me)
		if not pr.is_empty():
			HeavyLoads.current().request(str(pr["action"]))
	if _args.has("geste-auto") and Gestures.current() != null:
		Gestures.current().auto_play = true
	if me != null and _args.has("geste") and not _gestured and _sim_time >= float(str(_args["geste"]).get_slice("@", 1)):
		_gestured = true
		QuestSpots.current().request(str(_args["geste"]).get_slice("@", 0))
	if me != null and _args.has("dormir") and not _slept and _sim_time >= float(_args["dormir"]):
		_slept = true
		Sleep.current().request("dormir")
	if _args.has("repondre") and not _answered and _sim_time >= float(str(_args["repondre"]).get_slice("@", 1)) \
			and DialogueFocus.current() != null and DialogueFocus.current().has_choices():
		_answered = true
		DialogueFocus.current().pick(int(str(_args["repondre"]).get_slice("@", 0)))
	if _args.has("dialogue-en-grand") and not _focused and _sim_time >= float(_args["dialogue-en-grand"]):
		_focused = true  # captures : comme un clic sur la bulle la plus récente
		var d := Dialogue.current()
		var newest: SpeechBubble = null
		for b in d.get_children():
			if b is SpeechBubble and (newest == null or (b as SpeechBubble).born > newest.born):
				newest = b
		if newest != null:
			d.focus(newest.speaker)
	if _args.has("pousser") and not _kicked and _sim_time >= float(_args["pousser"]) and multiplayer.is_server():
		_kicked = true  # test de coop : l'hôte pousse une chemise de la place
		objects.kick(TEST_PROP, Vector3(2.2, 1.2, 0.5))
	if me != null and _args.has("porter") and not _given and multiplayer.is_server() \
			and Array(str(_args["porter"]).split(",")).all(func(id: String) -> bool: return objects.find(id) != null):
		_given = true  # captures : le joueur local porte déjà ces objets (dès qu'ils existent : ceux d'une quête aussi)
		for id in str(_args["porter"]).split(","):
			objects.pick(me.peer_id, id, false)
	if me != null and _me_since < 0.0:
		_me_since = _sim_time
	var me_time := _sim_time - _me_since  # temps depuis l'apparition : la marche ne dépend pas de la durée de connexion
	if me != null and _args.has("prendre") and _picks < 2 and me_time >= float(_args["prendre"]) + _picks * 0.4:
		_picks += 1  # test de coop : prendre l'objet le plus proche, comme avec la touche d'action (deux fois)
		var target := objects.best_target(me)
		Log.info("test", "Le joueur %d prend %s" % [me.peer_id, target.prop_id if target != null else "rien (aucun objet à portée)"])
		if target != null:
			if _first_picked == "":
				_first_picked = target.prop_id
			objects.request_pick(target.prop_id)
	if me != null and _args.has("face") and me_time < 0.1:
		me.model.rotation.y = float(_args["face"])
	if me != null and _args.has("viser"):
		(me.get_node("Mains") as Hands).forced_power = float(_args["viser"])
	if me != null and _args.has("lancer") and not _thrown and me_time >= float(_args["lancer"]):
		_thrown = true  # test de coop : lancer ce qu'on porte, comme en relâchant la touche
		Log.info("test", "Le joueur %d lance" % me.peer_id)
		(me.get_node("Mains") as Hands).throw_now(0.7)
	if me != null and _args.has("pencher"):
		var xz := str(_args["pencher"]).split(",")
		(me.get_node("Mains") as Hands).forced_tilt = Vector2(float(xz[0]), float(xz[1]) if xz.size() > 1 else 0.0)
	if me != null and _args.has("renverser") and not _toppled and me_time >= float(_args["renverser"]):
		_toppled = true  # test de coop : la pile tombe, comme dans un virage trop serré
		Log.info("test", "La pile du joueur %d tombe (test)" % me.peer_id)
		(me.get_node("Mains") as Hands).topple_now(objects)
	if me != null and _args.has("prendre-aussi") and not _also_picked and _args.has("prendre") \
			and me_time >= float(_args["prendre"]) + 0.8:
		_also_picked = true
		objects.request_pick(str(_args["prendre-aussi"]))
	if me != null and _args.has("tamponner") and not _stamped and me_time >= float(_args["tamponner"]):
		_stamped = true  # test de coop : le client tamponne l'hôte (en solo : ce qui est devant soi)
		var host := players.get_node_or_null("1") as Player
		var hands := me.get_node("Mains") as Hands
		if host != null and host != me:
			hands.stamp_now({"kind": "joueur", "id": "1", "pos": Vector3(0, 0.6, 0.17), "normal": Vector3.BACK})
		else:
			hands.stamp_now()
		Log.info("test", "Le joueur %d tamponne" % me.peer_id)
	if me != null and _args.has("marques") and not _marked and me_time >= 0.5 and multiplayer.is_server():
		_marked = true  # captures : une chemise et M. Calculo tamponnés « VU »
		objects.pick(me.peer_id, "maire_tampon", false)
		stamps.stamp(me.peer_id, {"kind": "objet", "id": "place_kraft", "pos": Vector3(0.05, 0.021, 0.0), "normal": Vector3.UP})
		var calculo := village.all_npcs.find(village.npcs["calculo"])
		stamps.stamp(me.peer_id, {"kind": "pnj", "id": str(calculo), "pos": Vector3(0.0, 1.15, 0.295), "normal": Vector3.BACK})  # sur le front (repère du corps)
	if me != null and _args.has("assis") and not _seated and me_time >= 1.0 and multiplayer.is_server():
		_seated = true
		objects.request_sit(str(_args["assis"]))
	if me != null and _args.has("pousser-chaise") and not _chair_kicked and _sim_time >= float(_args["pousser-chaise"]) \
			and multiplayer.is_server():
		_chair_kicked = true  # test de coop : comme si un collègue avait poussé la chaise de l'hôte
		var chair := objects.chair_of(me.peer_id)
		if chair != null:
			objects.kick(chair.prop_id, Vector3(0, 0, -2.2) * chair.mass)
	if me != null and _args.has("emote") and not _emoted:
		var e := str(_args["emote"]).split("@")
		if me_time >= (float(e[1]) if e.size() > 1 else 1.0):
			_emoted = true
			me.emote(e[0])
	if _args.has("remplir") and not _filled and multiplayer.is_server() and objects.count() > 0:
		_filled = true
		for item in str(_args["remplir"]).split(";"):
			var parts := item.split(":")
			var doc := objects.find(parts[0])
			if doc == null or parts.size() < 2:
				continue
			var state := "ok"
			var box := parts[1]
			var value := "J. Bouchon"
			if "=" in box:
				value = box.split("=", true, 1)[1].replace("\\n", "\n")
				box = box.split("=")[0]
			if "~" in box:
				state = box.split("~")[1]
				box = box.split("~")[0]
			doc.fill_box(box, state, 1, value)
	if _use_lobby and not roster.started and lobby == null and me != null:
		_open_lobby()  # (le client : dès que son personnage est là)
	elif roster.started and lobby != null:
		_close_lobby()
	if _args.has("faux-joueur") and multiplayer.is_server() and not roster.members.has("99"):
		roster.add_member(99, 1)  # captures : un deuxième joueur dans le lobby
		roster.apply(99, "prenom", str(_args["faux-joueur"]))
	if me != null and _args.has("equipe") and not _team_set and roster.member(me.peer_id).size() > 0:
		_team_set = true  # test de coop : prénom:couleur:coiffure demandés à l'hôte
		var e := str(_args["equipe"]).split(":")
		roster.request("prenom", e[0])
		if e.size() > 1:
			roster.request("couleur", int(e[1]))
		if e.size() > 2:
			roster.request("coiffure", int(e[2]) - 1)
	if me != null and not _quest_started and multiplayer.is_server() and roster.started:
		_quest_started = true  # la partie commence : la journée (--jour=N), puis sa quête (--quete= ; « aucune » : rien)
		game_state.date_offset = _date_offset()  # la journée 1 tombe aujourd'hui (ticket #117)
		if not _resume.is_empty():  # une partie reprise : sa journée, son budget, sa quête… (ticket #94)
			days.start_day(clampi(int(_resume["journee"]), 0, days.days.size() - 1))
			SaveGame.restore(_resume, game_state, quests, objects, stats, challenges, roster)  # (où en était-on ? la
			# carte de l'étape reprise s'ouvre, puis la ligne d'objectif le dit : ticket #363)
		else:
			days.start_day(maxi(days.index_of(int(_args.get("jour", days.default_day))), 0))
		if _args.has("heure") and Ambiance.parse_hour(str(_args["heure"])) >= 0.0:
			game_state.hour = Ambiance.parse_hour(str(_args["heure"]))
		if _args.has("popularite"):  # après la journée 1, qui remet la popularité de campagne
			game_state.popularity = float(_args["popularite"])
		days.running = not _args.has("screenshot") and not _args.has("horloge-arretee") and not _args.has("banc")  # captures : l'heure ne bouge pas
		if int(days.current_day().get("numero", 0)) == 1 and not _args.has("sans-cinematique") \
				and (not _args.has("screenshot") or _args.has("cinematique")) and not _args.has("banc"):
			cutscenes.start("ouverture")  # la cinématique d'ouverture, chez tout le monde (tickets #77, #262) ; l'heure attend
			_clock_after_cinematic = days.running
			days.running = false
		var q := str(_args.get("quete", days.current_day().get("quete", "")))
		if q != "" and q != "aucune" and quests.quest.is_empty():
			quests.start(q, int(_args.get("quete-etape", 0)))
	if me != null and _args.has("quete-avancer") and not _quest_advanced and multiplayer.is_server() \
			and me_time >= float(_args["quete-avancer"]):
		_quest_advanced = true
		quests.force_next_step()
	if me != null and _args.has("voter") and not _voted and me_time >= float(_args["voter"]) and multiplayer.is_server():
		_voted = true
		Council.current().hold_vote()
	if me != null and _args.has("envoyer") and not _mail_sent and me_time >= 0.2 and multiplayer.is_server():
		_mail_sent = true
		var sent := objects.find(str(_args["envoyer"]))
		if sent != null:
			mail.send(sent)
	if me != null and cutscenes.playing != "" and cutscenes.runs > _cinematic_runs and (cinematic == null or not is_instance_valid(cinematic) or cinematic.done):
		_cinematic_runs = cutscenes.runs
		_play_cinematic(me)
	if me != null and cutscenes.playing == "" and not _tutorial_started and me_time >= 1.0 and not me.frozen \
			and (_args.has("tutoriel") or not Controls._automated()):
		_tutorial_started = true  # après la cinématique : le tutoriel, la première fois (ticket #217)
		Tutorial.current().start(_args.has("tutoriel"))
		if _args.has("tutoriel-etape"):  # captures : directement à cette étape
			Tutorial.current()._go(int(_args["tutoriel-etape"]))
	if me != null and _args.has("petanque") and multiplayer.is_server() and _boules_thrown < LunchBreak.BOULES \
			and me_time >= float(_args["petanque"]):
		if _boule_next < 0.0:
			if not lunch.open:
				lunch.open_lunch(days.day)
			_boule_next = me_time + 0.3
		elif _boule_next >= 0.0 and me_time >= _boule_next:  # une boule de plus, toujours le même geste
			var b := objects.find("boule_%d" % (_boules_thrown + 1))
			if b != null and objects.pick(me.peer_id, b.prop_id, false):
				var to := LunchBreak.JACK - me.global_position
				to.y = 0.0
				objects.throw(me.peer_id, to.normalized() * (2.2 + 0.15 * _boules_thrown) + Vector3.UP * 2.2)
			_boules_thrown += 1
			_boule_next = me_time + 0.35
	if me != null and _args.has("decouvrir") and not _discovered and me_time >= 0.5 and multiplayer.is_server():
		_discovered = true  # captures, tests : ces quêtes secondaires sont découvertes (id,id2…)
		for id: String in str(_args["decouvrir"]).split(","):
			SideQuests.current().discover(id)
	if me != null and _args.has("conduire") and not _drive_started and me_time >= 0.8:
		_drive_started = true  # captures, tests : le joueur local monte dans ce véhicule (il est téléporté à côté)
		var vid := str(_args["conduire"])
		if Vehicles.DEFS.has(vid):
			me.global_position = Vehicles.current().state[vid]["position"] + Vector3(0.6, 0, 0)
			Vehicles.current().request("monter:" + vid)
	if me != null and _args.has("poste") and not _spots_done and me_time >= 1.0 and multiplayer.is_server():
		_spots_done = true  # captures : l'hôte utilise ces postes de quête (quete:poste,quete:poste2…)
		for sp: String in str(_args["poste"]).split(","):
			QuestSpots.current().act(me.peer_id, sp)
			SideQuests.current()._refresh_states()
	if me != null and _args.has("glisser") and not _posted and me_time >= float(_args["glisser"]):
		_posted = true  # captures : glisser le document dans la boîte aux lettres la plus proche
		var best := -1
		for i in village.house_mailboxes.size():
			if best < 0 or me.global_position.distance_to(village.house_mailboxes[i]) \
					< me.global_position.distance_to(village.house_mailboxes[best]):
				best = i
		if best >= 0:
			var box: Vector3 = village.house_mailboxes[best]
			me.global_position = Vector3(box.x, me.global_position.y, box.z + 0.7)
			me.model.rotation.y = PI  # face à la boîte
			objects.request_post(best)
	if me != null and _args.has("donner") and not _handed and me_time >= float(_args["donner"]):
		_handed = true  # captures : donner le document à l'habitant le plus proche
		var best := -1
		for i in village.all_npcs.size():
			if village.all_npcs[i].is_inside_tree() and (best < 0 or me.global_position.distance_to(village.all_npcs[i].global_position) \
					< me.global_position.distance_to(village.all_npcs[best].global_position)):
				best = i
		var held: Array = objects.carried_by(me.peer_id)["pile"]
		if best >= 0 and not held.is_empty() and QuestEngine.current() != null:
			var npc := village.all_npcs[best]
			var fwd := Vector3(sin(npc.global_rotation.y), 0, cos(npc.global_rotation.y))
			me.global_position = Vector3(npc.global_position.x, me.global_position.y, npc.global_position.z) + fwd * 1.0
			me.model.rotation.y = atan2(-fwd.x, -fwd.z)
			QuestEngine.current().request_give((held.back() as Prop).prop_id, best)
	if me != null and _args.has("destination") and not _destination_set and me_time >= 0.5:
		_destination_set = true  # captures : --destination=x,z, une destination libre (ticket #368) : marques au sol
		var dd := str(_args["destination"]).split(",")
		var dw := Vector3(float(dd[0]), 0, float(dd[1]))
		interface.destination.pin(dw, str(MapCard.place_of(dw).get("nom", "Ici")), Destination.FREE)
	if me != null and _args.has("carte") and not _map_open and me_time >= float(_args["carte"]):
		_map_open = true  # captures : la carte ouverte (ticket #366) ; --carte-zoom=K (fois le village entier),
		# --carte-centre=x,z (le point du monde au centre)
		var ms := interface.map_screen
		ms.open()
		if _args.has("carte-zoom"):
			ms.set_zoom(ms.fit_zoom() * float(_args["carte-zoom"]))
		if _args.has("carte-centre"):
			var cc := str(_args["carte-centre"]).split(",")
			ms.center = MapRender.world_to_map(Vector3(float(cc[0]), 0, float(cc[1])))
		elif not _args.has("carte-zoom"):
			ms.set_zoom(ms.fit_zoom())
			ms.center = MapRender.world_to_map(Vector3.ZERO)
		if _args.has("carte-fiche"):  # --carte-fiche=habitant : sa fiche ouverte (ticket #367)
			var who := str(_args["carte-fiche"])
			ms.card.show_point({"cle": "habitant:" + who, "niveau": 3, "sorte": "habitant", "habitant": who,
				"nom": str(Residents.by_id(who).get("nom", who)), "monde": MapCard._npc_position(who)})
	if me != null and _args.has("carnet") and not _notebook_open and me_time >= float(_args["carnet"]):
		_notebook_open = true  # captures : le carnet ouvert
		interface.notebook.toggle()
	if me != null and _args.has("rumeur") and not _rumor_set and multiplayer.is_server():
		_rumor_set = true  # captures : le joueur local a fait ça à cet habitant (habitant:événement), le village le sait
		var ru := str(_args["rumeur"]).split(":")
		Relations.current().record(me.peer_id, ru[0], ru[1])
		Relations.current()._spread_rumors()
	if me != null and _args.has("chantier") and not _chantier_set and multiplayer.is_server() \
			and me_time >= float(str(_args["chantier"]).get_slice("@", 1)):
		_chantier_set = true  # test de coop, captures : le chantier passe à cette phase, et un premier emplacement est fait
		var ch := Chantier.current()
		ch.begin(str(_args["chantier"]).get_slice("@", 0))
		if _args.has("chantier-faits"):
			for k in int(_args["chantier-faits"]):
				ch.mark_done(k)
	if me != null and _args.has("ruban") and me_time >= float(_args["ruban"]) and multiplayer.is_server() \
			and Chantier.current().finished() and not Chantier.current().inaugurated:
		Chantier.current().cut_ribbon(me.peer_id)  # captures : le joueur local coupe le ruban (ticket #177)
	if me != null and _args.has("seance") and not _session_held and me_time >= float(_args["seance"]) and multiplayer.is_server():
		_session_held = true  # captures : le conseil est convoqué, le projet posé sur la table du conseil (ticket #173)
		quests.notify("convocation_distribuee", me.peer_id)
		objects.spawn_document("projet_rond_point", Vector3(Council.TABLE.x, 0.8, Council.TABLE.y), {})
	if me != null and _args.has("relation") and not _relation_set and multiplayer.is_server():
		_relation_set = true  # captures : ce que pensent des habitants du joueur local (habitant:sympathie[:souvenir],…)
		for one in str(_args["relation"]).split(","):
			var rr := one.split(":")
			Relations.current().set_sympathy(rr[0], int(roster.member(me.peer_id).get("place", 0)), int(rr[1]),
				rr[2] if rr.size() > 2 else "")
	if me != null and _args.has("montrer") and not _shown_council and me_time >= 3.0 and multiplayer.is_server():
		_shown_council = true  # test de coop : l'hôte montre un document à un conseiller (rôle:document)
		var mm := str(_args["montrer"]).split(":")
		var shown := objects.find(mm[1])
		if shown != null and village.npcs.has(mm[0]):
			Dialogue.say(village.npcs[mm[0]], Council.current().show(me.peer_id, mm[0], shown), Council.current().header_for(mm[0]))
	if me != null and _args.has("fin-de-journee") and not _day_ended and me_time >= float(_args["fin-de-journee"]) \
			and multiplayer.is_server():
		_day_ended = true
		days.running = true
		game_state.hour = days.end_hour
		days.end_day()
	if me != null and _args.has("plateforme") and not _platform_done and me_time >= 0.3 and multiplayer.is_server():
		_platform_done = true  # captures : le document posé sur le bureau de l'ordinateur
		var pd := objects.find(str(_args["plateforme"]))
		if pd != null:
			pd.teleport(Transform3D(Basis(Vector3.UP, 0.2), Mail.PLATFORM + Vector3.UP * 0.03))
	if me != null and _args.has("nouveau") and not _new_doc_done and me_time >= 0.3 and multiplayer.is_server():
		_new_doc_done = true
		var nt := str(_args["nouveau"])
		objects.spawn_document(nt, me.global_position + me.forward() * 0.6 + Vector3.UP * 0.3, {},
			str(Documents.get_type(nt).get("famille", PropModels.DEFAULT_FAMILY)))
	if me != null and _args.has("examiner") and not _examined and me_time >= 0.5 and multiplayer.is_server() \
			and objects.find(str(_args["examiner"])) != null:
		_examined = true  # captures : la feuille ouverte
		objects.pick(me.peer_id, str(_args["examiner"]), false)
		var hands := me.get_node("Mains") as Hands
		hands.keep_document_open = true
		Interface.show_document(objects.find(str(_args["examiner"])))
	if me != null and _args.has("signer") and not _signed:
		var sg := str(_args["signer"]).split("@")
		if me_time >= float(sg[1]):
			_signed = true  # test de coop : comme au bout du mini-jeu de la signature
			objects.request_fill(sg[0], "signature", "ok", "C. Dupli")
			Log.info("test", "Le joueur %d signe %s" % [me.peer_id, sg[0]])
	if me != null and _args.has("minijeu") and _examined and multiplayer.is_server():
		var hands := me.get_node("Mains") as Hands
		if not hands.in_game():  # captures : l'outil qui va avec le mini-jeu, puis on le lance
			var mg := str(_args["minijeu"])
			objects.pick(me.peer_id, "tampon_officiel" if mg == "tampon" else "secretariat_stylo", false)
			hands.start_game(objects)
			if mg == "signature":
				hands.game["hold"] = 1.1
			elif mg == "champ":
				hands.game["choice"] = 1
			_args.erase("minijeu")
	if me != null and _args.has("tomber") and not _fell and me_time >= float(_args["tomber"]):
		_fell = true  # captures : le joueur local est renversé
		me.knock_down(me.forward())
	if me != null and _args.has("bousculer") and not _bumped and multiplayer.is_server():
		if objects.last_throw_id != "" and _throw_seen_at < 0.0:
			_throw_seen_at = _sim_time
		if _throw_seen_at >= 0.0 and _sim_time >= _throw_seen_at + 0.6:
			for p: Player in players.get_children():
				if p != me:
					_bumped = true  # test de coop : comme si l'hôte lui avait foncé dessus en courant
					me.bump(p, (p.global_position - me.global_position).normalized())
	if _args.has("expect-expression") and not _face_seen:
		for p: Player in players.get_children():
			if not p.is_local() and p.model.expression == str(_args["expect-expression"]):
				_face_seen = true
	if me != null and _args.has("essai") and _playtest == null:  # le joueur virtuel (ticket #269)
		_playtest = Playtest.new()
		_playtest.player = me
		if str(_args["essai"]).is_valid_float():
			_playtest.max_time = float(_args["essai"])
		_playtest.chapter = _args.has("essai-chapitre")  # tout le chapitre, en suivant la mission (ticket #286)
		_playtest.distracted = str(_args.get("essai-profil", "")) == "distrait"  # qui ne lit rien (ticket #337)
		_playtest.seed_value = int(str(_args.get("graine", "1")))
		add_child(_playtest)
	if me != null and _args.has("autowalk"):  # « 3 » : pendant 3 s ; « 2+6 » : à partir de 2 s, pendant 6 s
		var aw := str(_args["autowalk"])
		var from := float(aw.get_slice("+", 0)) if aw.contains("+") else 0.0
		var span := float(aw.get_slice("+", 1)) if aw.contains("+") else float(aw)
		me.forced_input = Vector2(0, 1) if me_time >= from and me_time < from + span else Vector2.ZERO
	if _args.has("net-report") and not _reported and _sim_time >= float(_args["net-report"]) and _all_there():
		_reported = true
		_reported_at = _sim_time
		_net_report()
	if _args.has("partir-apres-rapport") and _reported and _sim_time >= _reported_at + float(_args["partir-apres-rapport"]):
		get_tree().quit()  # (tests) l'hôte part un peu après son rapport : les clients partent avec lui
	if _args.has("quit-at") and _sim_time >= float(_args["quit-at"]) \
			and (not _args.has("net-report") or not multiplayer.is_server() or (_reported and _sim_time >= _reported_at + 2.0)):
		get_tree().quit()  # l'hôte laisse 2 s aux clients après son rapport (le sien a pu attendre une chute)


## (tests) Tout le monde est-il là ? Avec --expect-players, le rapport attend les joueurs attendus (30 s au plus) :
## sur une machine lente, un joueur arrive plus tard, il ne faut pas faire le rapport sans lui.
func _all_there() -> bool:
	if not _args.has("expect-players"):
		return true
	var n := players.get_children().filter(func(p: Node) -> bool: return p is Player).size()
	var team_ok := not _args.has("expect-equipe") or roster.members.size() >= int(_args["expect-players"])
	return (n >= int(_args["expect-players"]) and team_ok and _fall_settled()) or _sim_time >= float(_args["net-report"]) + 30.0


## Test de coop : qui conduit quoi, et où sont garés les véhicules (ticket #131).
func _vehicles_line() -> String:
	var v := Vehicles.current()
	if v == null:
		return ""
	var out := []
	for id: String in v.state:
		var p: Vector3 = v.state[id]["position"]
		out.append("%s=%d@%.1f,%.1f" % [id, 1 if int(v.state[id]["conducteur"]) != 0 else 0, p.x, p.z])
	return " ".join(out)


## Test de coop : avec --expect-chute, on attend que le client soit tombé, et 2 s de plus (les objets lâchés
## retombent), avant le rapport : un client qui s'est connecté tard lance tard, et l'hôte le bouscule tard.
func _fall_settled() -> bool:
	if not _args.has("expect-chute"):
		return true
	if _fall_seen_at < 0.0:
		for p: Player in players.get_children():
			if p.peer_id != 1 and p.tumbles > 0:
				_fall_seen_at = _sim_time
	return _fall_seen_at >= 0.0 and _sim_time >= _fall_seen_at + 2.0


func _net_report() -> void:
	var parts := []
	var moved := {}
	for p: Player in players.get_children():
		var dist := p.global_position.distance_to(Slots.spawn_position(p.slot))
		moved[p.peer_id] = dist
		parts.append("J%d(id %d, local=%s) a bougé de %.1f m, expression %s" % [p.slot + 1, p.peer_id, p.is_local(), dist, p.model.expression])
	Log.info("test", "RAPPORT moi=%d joueurs=%d : %s" % [multiplayer.get_unique_id(), parts.size(), ", ".join(parts)])
	if _args.has("expect-players"):
		var ok := parts.size() == int(_args["expect-players"])
		var someone_moved := false
		for id: int in moved:
			if moved[id] > 1.5:
				someone_moved = true
		# l'expression de l'autre joueur est arrivée par le réseau (à un moment de la partie : une chute la change ensuite)
		var faces_ok := _face_seen or not _args.has("expect-expression")
		var dialogue_ok := true
		if _args.has("expect-dialogue"):  # la réplique de l'hôte est arrivée ici
			dialogue_ok = Dialogue.current().received_count > 0
		var objects_ok := true
		if _args.has("expect-objets"):  # les objets de l'hôte sont arrivés ici, au bon endroit
			objects_ok = _check_objects()
		var carry_ok := true
		if _args.has("expect-porte"):  # le joueur client porte un objet, chez lui comme chez l'hôte
			carry_ok = _check_carry()
		var throw_ok := true
		if _args.has("expect-lancer"):  # l'objet lancé par le client a atterri (même position chez les deux : coop-test)
			throw_ok = _check_throw()
		var topple_ok := true
		if _args.has("expect-renverse"):  # un document de la pile tombée (même position chez les deux : coop-test)
			topple_ok = _check_topple()
		var fall_ok := true
		if _args.has("expect-chute"):  # le client est tombé et a tout lâché, vu d'ici
			fall_ok = _check_fall()
		var stamp_ok := true
		if _args.has("expect-tampon"):  # le client a tamponné l'hôte : la marque est visible ici
			var host := players.get_node_or_null("1") as Player
			var n := stamps.marks_on(host.model) if host != null else 0
			Log.info("test", "TAMPON_TEST l'hôte porte %d marque(s) de tampon" % n)
			stamp_ok = n > 0
		var stats_ok := true
		if _args.has("expect-stats"):  # les compteurs du client, vus d'ici (les mêmes chez l'hôte et chez lui)
			for p: Player in players.get_children():
				if p.peer_id != 1:
					var line := ""
					for c: String in Stats.COUNTERS:
						line += "%s=%d " % [c, stats.get_count(p.peer_id, c)]
					Log.info("test", "STATS %s" % line.strip_edges())
					stats_ok = stats.get_count(p.peer_id, "lancers") > 0 and stats.get_count(p.peer_id, "tampon_collegues") > 0
		var chair_ok := true
		if _args.has("expect-chaise"):  # la chaise de l'hôte a roulé, l'hôte est assis dessus, vu d'ici
			var chair := objects.find("place_chaise")
			var host := players.get_node_or_null("1") as Player
			if chair == null or host == null:
				chair_ok = false
			else:
				var c := chair.global_position
				var gap := Vector2(host.global_position.x - c.x, host.global_position.z - c.z).length()
				Log.info("test", "CHAISE_TEST %.3f %.3f %.3f (passager %d, à %.2f m de l'assise, a roulé de %.2f m)"
					% [c.x, c.y, c.z, chair.rider, gap, c.distance_to(chair.home.origin)])
				chair_ok = chair.rider == 1 and gap < 0.4 and c.distance_to(chair.home.origin) > 0.8
		var emote_ok := true
		if _args.has("expect-emote"):  # l'émote « montrer » du client et son repère, vus d'ici
			emote_ok = false
			for p: Player in players.get_children():
				if p.peer_id != 1:
					Log.info("test", "EMOTE_TEST %.3f %.3f %.3f (joueur %d : %d émote(s), dernière « %s »)"
						% [p.net_ping.x, p.net_ping.y, p.net_ping.z, p.peer_id, p.emotes_seen, p.net_emote_name])
					emote_ok = p.emotes_seen > 0 and p.net_emote_name == "montrer" and p.net_ping != Vector3.ZERO
		var doc_ok := true
		if _args.has("expect-document"):  # l'état des cases du document, vu d'ici
			var doc := objects.find(str(_args["expect-document"]))
			doc_ok = doc != null and doc.is_document()
			if doc_ok:
				var keys := doc.boxes.keys()
				keys.sort()
				var line := ""
				for k: String in keys:
					line += "%s=%s " % [k, (doc.boxes[k] as Dictionary).get("etat", "?")]
				Log.info("test", "DOC_TEST %s %s" % [doc.prop_id, line.strip_edges()])
				doc_ok = not doc.missing_boxes().has("signature")
		Log.info("test", "POPULARITE_TEST %.1f" % game_state.popularity)
		if _args.has("expect-defi"):  # le défi secret du client : connu de l'hôte et de lui seul (ticket #37)
			for p in players.get_children():
				if p is Player and not (p as Player).is_local() and multiplayer.is_server():
					var cur: Dictionary = challenges._current.get((p as Player).peer_id, {})
					Log.info("test", "DEFI_TEST %s" % cur.get("id", "?"))
			if not multiplayer.is_server():
				Log.info("test", "DEFI_TEST %s" % challenges.mine.get("id", "?"))
		if _args.has("expect-petanque"):  # une boule lancée par l'hôte et l'ardoise, vues d'ici (ticket #38)
			var b := objects.find("boule_3")
			if b != null:
				Log.info("test", "PETANQUE_TEST %.3f %.3f %.3f | %s" % [b.global_position.x, b.global_position.y, b.global_position.z,
					lunch.score.replace("\n", " ")])
		if _args.has("expect-equipe"):
			Log.info("test", "EQUIPE_TEST %s" % roster.describe())
		if _args.has("expect-conseil"):  # les jauges des conseillers, vues d'ici (ticket #103)
			var g: Dictionary = Council.current().gauges
			var keys := g.keys()
			keys.sort()
			var rel: Dictionary = Relations.current().table  # et ce qu'en pensent les habitants (ticket #124)
			var rk := rel.keys()
			rk.sort()
			var sched := get_node_or_null("EmploisDuTemps") as Schedules  # et où sont les habitants (ticket #129)
			Log.info("test", "CONSEIL_TEST %s | habitants %s | relations %s" % [" ".join(keys.map(func(k: String) -> String: return "%s=%d" % [k, g[k]])),
				(sched.describe() if sched != null else "") + " " + _vehicles_line(), " ".join(rk.map(func(k: String) -> String: return "%s=%d/%d" % [k, rel[k].get("s", 0), rel[k].get("c", 0)]))])
		var day_ok := true
		if _args.has("expect-jour"):  # la journée et la date, vues d'ici
			Log.info("test", "JOUR_TEST %d %s" % [days.current_day().get("numero", 0), game_state.date])
			day_ok = int(days.current_day().get("numero", 0)) == int(_args["expect-jour"])
		var quest_ok := true
		if _args.has("expect-quete"):  # l'étape de la quête en cours, vue d'ici
			Log.info("test", "QUETE_TEST %s %d %s" % [quests.quest_id, quests.step_index, ",".join(quests.done)])
			quest_ok = quests.step_index == int(_args["expect-quete"])
		if _args.has("expect-chantier"):  # la phase du chantier et ses emplacements faits, vus d'ici (ticket #175)
			var ch := Chantier.current()
			Log.info("test", "CHANTIER_TEST %d %s" % [ch.phase, ch.done])
			quest_ok = quest_ok and "%d:%d" % [ch.phase, ch.done.size()] == str(_args["expect-chantier"])
		var state_ok := true
		if _args.has("expect-budget"):  # l'état de la partie est arrivé de l'hôte
			state_ok = game_state.budget == int(_args["expect-budget"])
		Log.info("test", "État : budget %d, popularité %.0f %%, %s" % [game_state.budget, game_state.popularity, Ambiance.format_hour(game_state.hour)])
		Log.info("test", "COOP OK" if ok and someone_moved and faces_ok and state_ok and dialogue_ok and objects_ok and carry_ok and throw_ok and topple_ok and fall_ok and stamp_ok and stats_ok and chair_ok and emote_ok and doc_ok and quest_ok and day_ok else "COOP ÉCHEC")
	if not _args.has("quit-at"):
		get_tree().quit()


## Test de coop des objets : nombre d'objets, et la chemise poussée par l'hôte a bougé (et la position vient de lui).
## La ligne « OBJET_TEST » est comparée entre l'hôte et le client par tools/godot.sh coop-test.
func _check_objects() -> bool:
	var ok := objects.count() == int(_args["expect-objets"])
	var p := objects.find(TEST_PROP)
	if p == null:
		Log.warn("test", "Objet de test absent : " + TEST_PROP)
		return false
	var moved := p.global_position.distance_to(p.home.origin)
	Log.info("test", "OBJET_TEST %.3f %.3f %.3f (a bougé de %.2f m, objets : %d, haut : %s)" % [p.global_position.x, p.global_position.y,
		p.global_position.z, moved, objects.count(), p.global_basis.y.snapped(Vector3(0.01, 0.01, 0.01))])
	if _args.has("expect-pousse"):
		ok = ok and moved > 0.5 and (p.is_authority() or p.has_received())
	return ok


## Test de coop « lancer » : l'objet lancé par le client (le dernier lancé) ne vole plus et n'est plus porté.
## La ligne LANCER_TEST est comparée entre l'hôte et le client par tools/godot.sh coop-test.
func _check_throw() -> bool:
	var p := objects.find(objects.last_throw_id)
	if p == null:
		Log.warn("test", "Aucun objet lancé")
		return false
	var pos := p.global_position
	Log.info("test", "LANCER_TEST %.3f %.3f %.3f (%s, porté : %s)" % [pos.x, pos.y, pos.z, p.prop_id, p.is_carried()])
	return not p.is_carried() and pos.distance_to(p.home.origin) > 0.5


## Test de coop « bousculade » : le joueur client est tombé (vu d'ici), ne porte plus rien, et l'objet qu'il avait
## est par terre. La ligne CHUTE_TEST est comparée entre l'hôte et le client par tools/godot.sh coop-test.
func _check_fall() -> bool:
	for p: Player in players.get_children():
		if p.peer_id == 1:
			continue
		var held := objects.carried_by(p.peer_id)
		var n: int = (held["pile"] as Array).size() + (1 if held["outil"] != null else 0)
		var id: String = objects.last_scatter_ids[0] if not objects.last_scatter_ids.is_empty() else _first_picked
		var obj := objects.find(id)
		var pos := obj.global_position if obj != null else Vector3.ZERO
		Log.info("test", "CHUTE_TEST %.3f %.3f %.3f (joueur %d tombé %d fois, porte encore %d objet(s), %s)"
			% [pos.x, pos.y, pos.z, p.peer_id, p.tumbles, n, id])
		return p.tumbles > 0 and n == 0 and obj != null and not obj.is_carried()
	return false


## Test de coop « pile qui tombe » : le document qui était dans la pile du client est par terre (pas porté).
## Chez le client, on ne sait pas lequel est tombé : on prend le seul document qu'il portait avant (le premier pris).
func _check_topple() -> bool:
	var id: String = objects.last_topple_ids[0] if not objects.last_topple_ids.is_empty() else _first_picked
	var p := objects.find(id)
	if p == null:
		Log.warn("test", "Aucun document tombé")
		return false
	var pos := p.global_position
	Log.info("test", "PILE_TEST %.3f %.3f %.3f (%s, porté : %s)" % [pos.x, pos.y, pos.z, p.prop_id, p.is_carried()])
	return not p.is_carried()


## Test de coop « prendre » : le joueur client (pas l'hôte) porte au moins un objet, vu d'ici.
func _check_carry() -> bool:
	for p: Player in players.get_children():
		if p.peer_id == 1:
			continue
		var held := objects.carried_by(p.peer_id)
		var n: int = (held["pile"] as Array).size() + (1 if held["outil"] != null else 0)
		Log.info("test", "PORTE joueur %d : %d objet(s)" % [p.peer_id, n])
		return n > 0
	return false


func _process(_delta: float) -> void:
	if not _args.has("screenshot") or _shooting:
		return
	var at := float(_args.get("shot-at", 1.0))
	if _args.has("autowalk"):
		var aw := str(_args["autowalk"])
		at = maxf(at, (float(aw.get_slice("+", 0)) + float(aw.get_slice("+", 1)) if aw.contains("+") else float(aw)) + 1.0)
	if _args.has("vue"):
		_fixed_view(str(_args["vue"]))
	if _sim_time >= at:
		_shooting = true
		_take_screenshot(str(_args["screenshot"]))


## La caméra fixe de `--vue=x,y,z:cx,cy,cz` (ticket #317) : celle des maquettes, à hauteur d'homme.
func _fixed_view(spec: String) -> void:
	var cam := get_node_or_null("VueFixe") as Camera3D
	if cam == null:
		cam = Camera3D.new()
		cam.name = "VueFixe"
		cam.fov = 50.0
		cam.far = 400.0
		add_child(cam)
	var at := spec.get_slice(":", 0).split_floats(",")
	var to := spec.get_slice(":", 1).split_floats(",")
	cam.look_at_from_position(Vector3(at[0], at[1], at[2]), Vector3(to[0], to[1], to[2]))
	cam.make_current()


## La capture, avec la vérification de l'interface (ticket #253) : rapport à côté de l'image, et aux autres tailles
## d'écran de `--audit-tailles=1280x720,1920x1080,2560x1080` (sans écran : la vérification seule, sans image).
func _take_screenshot(path: String) -> void:
	await UiAudit.capture(get_viewport(), path, _audit_sizes())
	get_tree().quit()


func _audit_sizes() -> PackedStringArray:
	return str(_args.get("audit-tailles", "")).split(",", false)


func _parse_args() -> Dictionary:
	var out := {}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv := a.substr(2).split("=", true, 1)
			out[kv[0]] = kv[1] if kv.size() > 1 else "true"
	return out
