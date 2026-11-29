class_name Scrutin
extends Node3D
## Le scrutin du dimanche (ticket #79, fiche 01) : le bureau de vote de la salle des fêtes, nœud « Scrutin ».
##
## Quand la quête l'ouvre, une file d'électeurs attend devant la table. Un joueur à la table, face à la file, appuie sur
## la touche d'action : l'électeur vote (« A voté ! ») et laisse sa place. Quand tout le monde a voté, on dépouille à
## l'urne : chaque appui sort un bulletin, le tableau des voix se remplit, la tension monte. On gagne toujours
## (c'est le tutoriel) ; l'écart suit la popularité de départ.
## L'hôte fait autorité : ouverture, votes et bulletins sont synchronisés ; les électeurs sont construits pareil
## partout et n'apparaissent que pendant le scrutin.

signal voted(count: int)
signal counted(done: bool)

const VOTERS := 5
const BALLOTS := 15  ## bulletins dans l'urne (les électeurs de la file, et ceux du matin)
const REACH := 1.6  ## distance à la table (ou à l'urne) pour agir
const QUEUE_START := Vector3(3.0, 0, 5.15)  ## le premier de la file, face à la table
const LISTS := ["Un rond-point pour Bourg", "Comme Avant"]

## État synchronisé (écrit par l'hôte).
var open := false
var votes := 0  ## électeurs qui ont voté
var drawn := 0  ## bulletins sortis de l'urne
var tally := [0, 0]  ## voix : la liste des joueurs, la liste du maire sortant

var voters: Array[PersonModel] = []
var board: Label3D
var desk: Node3D  ## la table du bureau : c'est le bureau de vote qui dit « A voté ! »
var _popularity := 58.0  ## (hôte) fixée à l'ouverture : l'écart de la victoire


func _init() -> void:
	name = "Scrutin"
	var cfg := SceneReplicationConfig.new()
	for prop in [":open", ":votes", ":drawn", ":tally"]:
		var path := NodePath("." + prop)
		cfg.add_property(path)
		cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("scrutin")
	add_to_group("station")
	var colors := [Color("6aa36f"), Color("d9a441"), Color("9b6fa8"), Color("5b8a72"), Color("c8372d")]
	for i in VOTERS:
		var p := PersonModel.new()
		p.body_color = colors[i % colors.size()]
		p.hair_style = PersonModel.HAIR_STYLES[i % PersonModel.HAIR_STYLES.size()]
		p.position = QUEUE_START + Vector3(0, 0, -0.75 * i)
		p.visible = false
		add_child(p)
		voters.append(p)
	desk = Node3D.new()
	desk.name = "Bureau"
	desk.position = Village.VOTE_TABLE + Vector3(0, 0.6, 0)
	add_child(desk)
	board = Label3D.new()  # le tableau du dépouillement, accroché au mur du fond
	board.position = Vector3(1.55, 1.05, 5.57)  # sur le chevalet de la salle des fêtes (Village)
	board.rotation.y = PI
	board.font = Fonts.mono_bold()
	board.font_size = 24
	board.pixel_size = 0.004
	board.modulate = Palette.INK
	board.outline_size = 0
	board.visible = false
	add_child(board)


static func current() -> Scrutin:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("scrutin") as Scrutin if tree != null else null


## Hôte : le bureau de vote ouvre (la quête du dimanche).
func open_polls() -> void:
	open = true
	votes = 0
	drawn = 0
	tally = [0, 0]
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	_popularity = state.popularity if state != null else 58.0
	Log.info("scrutin", "Le bureau de vote est ouvert")


func _process(_delta: float) -> void:
	for i in voters.size():  # chez tout le monde : la file avance
		var v := voters[i]
		v.visible = open and i >= votes
		var place := QUEUE_START + Vector3(0, 0, -0.75 * (i - votes))
		v.position = v.position.lerp(place, 0.1)
	board.visible = open and votes >= VOTERS
	board.text = "ROND-POINT  %d\nCOMME AVANT  %d\n(%d / %d)" % [tally[0], tally[1], drawn, BALLOTS]


## Ce que ce joueur peut faire ici : {texte, action} (« Faire voter », « Dépouiller »), ou {}.
func prompt_for(player: Player) -> Dictionary:
	if not open:
		return {}
	var p := player.global_position
	if votes < VOTERS and Vector2(p.x - Village.VOTE_TABLE.x, p.z - Village.VOTE_TABLE.z).length() < REACH \
			and p.z > Village.VOTE_TABLE.z:
		return {"texte": "Faire voter", "action": "voter"}
	if votes >= VOTERS and drawn < BALLOTS \
			and Vector2(p.x - Village.BALLOT_BOX.x, p.z - Village.BALLOT_BOX.z).length() < REACH:
		return {"texte": "Dépouiller", "action": "depouiller"}
	return {}


## Le joueur local fait l'action du bureau de vote.
func request(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_unique_id(), action)
	else:
		_rpc_act.rpc_id(1, action)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_act(action: String) -> void:
	if is_multiplayer_authority():
		act(multiplayer.get_remote_sender_id(), action)


## Hôte : un électeur vote, ou un bulletin sort de l'urne.
func act(peer: int, action: String) -> void:
	if not open:
		return
	var quests := QuestEngine.current()
	if action == "voter" and votes < VOTERS:
		votes += 1
		_rpc_a_vote.rpc(votes - 1)
		Log.info("scrutin", "A voté ! (%d / %d, joueur %d)" % [votes, VOTERS, peer])
		voted.emit(votes)
		if quests != null:
			quests.notify("a_vote", peer)
	elif action == "depouiller" and votes >= VOTERS and drawn < BALLOTS:
		var copy := tally.duplicate()
		copy[0 if ballot_for(drawn, _popularity) else 1] += 1
		tally = copy
		drawn += 1
		counted.emit(drawn >= BALLOTS)
		if drawn >= BALLOTS:
			Log.info("scrutin", "Dépouillement fini : %d voix contre %d" % [tally[0], tally[1]])
			if quests != null:
				quests.notify("depouillement_fini", peer)


## Le bulletin n° `i` (pur) : pour la liste des joueurs ? On gagne toujours, plus ou moins largement selon la
## popularité : la part des voix est la popularité (au moins 55 %), répartie régulièrement dans l'urne.
static func ballot_for(i: int, popularity: float) -> bool:
	var share := clampf(popularity, 55.0, 90.0) / 100.0
	return floori((i + 1) * share) > floori(i * share)


## Sur tous les ordinateurs : « A voté ! » (le bureau de vote le dit, l'électeur s'en va).
@rpc("authority", "call_local", "reliable")
func _rpc_a_vote(_index: int) -> void:
	Dialogue.say_line_local(desk, "a_vote")
