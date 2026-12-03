class_name Cutscenes
extends Node
## Le régisseur des cinématiques (ticket #262), nœud « Cinematiques », au même chemin sur tous les ordinateurs.
## L'hôte fait autorité : il lance une cinématique (`start`), chacun la joue chez lui (CutscenePlayer) ; pour la
## passer, chaque joueur maintient Échap et envoie son vote à l'hôte ; quand **tous** les joueurs ont voté, l'hôte
## compte un « passage » (`skips`), et chaque ordinateur saute au même endroit. Les votes repartent de zéro après.

signal skip_decided  ## sur chaque ordinateur : tout le monde veut passer

## État synchronisé (écrit par l'hôte).
var playing := ""  ## la cinématique en cours ("" : aucune)
var votes: Array = []  ## les joueurs (identifiants réseau) qui veulent passer
var skips := 0  ## combien de fois on a passé (chaque passage saute à la reprise suivante)
var params := {}  ## ce dont la cinématique a besoin (le conseil : les votes de chacun, ticket #288)
var runs := 0  ## combien de cinématiques lancées depuis le début de la partie (chacune se joue une fois)

var disabled := false  ## (hôte) --sans-cinematique : aucune scène ne se joue (essais, captures du jeu seul)
var participants_override: Array = []  ## (tests) les joueurs, sans réseau
var _seen_skips := 0
var _queue: Array = []  ## (hôte) les scènes qui attendent leur tour [[id, params]]


func _init() -> void:
	name = "Cinematiques"
	var cfg := SceneReplicationConfig.new()
	for prop in [":playing", ":votes", ":skips", ":params", ":runs"]:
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
	add_to_group("cinematiques")
	add_to_group("bug_state")


static func current() -> Cutscenes:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("cinematiques") as Cutscenes if tree != null else null


## Hôte : lance cette cinématique chez tout le monde.
func start(id: String, with_params := {}) -> void:
	if disabled:
		Log.info("cinematique", "Cinématique « %s » passée (--sans-cinematique)" % id)
		return
	if playing != "":  # une scène à la fois : celle-ci attend la fin de l'autre
		_queue.append([id, with_params])
		return
	params = with_params  # (avant `playing` : les deux partent dans le même envoi)
	playing = id
	runs += 1
	votes = []
	skips = 0
	_seen_skips = 0
	Log.info("cinematique", "Cinématique lancée : " + id)


## Ce que joue le lecteur : le fichier de la cinématique, ou ses données construites d'après la partie (le conseil :
## d'après les votes, ticket #288 ; le chantier : d'après la phase finie et la suivante, ticket #290).
static func source_for(id: String, with_params: Dictionary) -> Variant:
	if id == "conseil":
		return CouncilCutscene.build(with_params)
	if id == "chantier":
		return ChantierCutscene.build(with_params)
	if id == "inauguration":
		return InaugurationCutscene.build(with_params)
	return id


## Hôte : la cinématique est finie.
func end() -> void:
	playing = ""
	votes = []
	if not _queue.is_empty():
		var next: Array = _queue.pop_front()
		start(str(next[0]), next[1])


## Les joueurs de la partie : l'équipe (synchronisée), ou l'hôte seul.
func participants() -> Array:
	if not participants_override.is_empty():
		return participants_override
	var r := Roster.current()
	var out := []
	if r != null:
		for k: String in r.members:
			out.append(int(k))
	if out.is_empty():
		out.append(multiplayer.get_unique_id() if multiplayer.has_multiplayer_peer() else 1)
	out.sort()
	return out


func has_voted(peer: int) -> bool:
	return votes.has(peer)


## Pur : tous ceux qui jouent ont-ils voté ?
static func everyone_voted(vote_list: Array, players: Array) -> bool:
	if players.is_empty():
		return false
	for p: Variant in players:
		if not vote_list.has(int(p)):
			return false
	return true


## Ce joueur (celui de cet ordinateur) veut passer.
func vote() -> void:
	if multiplayer.is_server():
		host_vote(multiplayer.get_unique_id())
	else:
		_rpc_vote.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_vote() -> void:
	if multiplayer.is_server():
		host_vote(multiplayer.get_remote_sender_id())


## Hôte : un vote arrive ; si tout le monde a voté, on passe.
func host_vote(peer: int) -> void:
	if playing == "" or votes.has(peer):
		return
	votes = votes + [peer]  # (un nouveau tableau : la synchronisation voit le changement)
	Log.info("cinematique", "Le joueur %d veut passer (%d/%d)" % [peer, votes.size(), participants().size()])
	if everyone_voted(votes, participants()):
		votes = []
		skips += 1
		Log.info("cinematique", "Tout le monde veut passer : passage %d" % skips)


func _process(_delta: float) -> void:
	if skips > _seen_skips:
		_seen_skips = skips
		skip_decided.emit()
	elif skips < _seen_skips:  # une nouvelle cinématique
		_seen_skips = skips


func bug_state() -> Dictionary:
	return {"cinematique": playing, "votes": votes, "passages": skips, "lancees": runs}
