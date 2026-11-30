class_name Council
extends Node
## Les conseillers municipaux et leurs lubies (ticket #103), nœud « Conseil ». Données : data/conseillers.json.
## Chaque conseiller PNJ a une jauge « pour / contre » (0 à 100) que les joueurs font bouger : on lui montre le bon
## document (remettre, sans qu'il le garde), ou il se passe ce qu'il attend (la convocation par courriel pour Nadia).
## Jean-Pierre Opposant ne bouge pas. Les conseillers « sans lubie » suivront la majorité au vote (#105).
## L'hôte fait autorité : les jauges sont synchronisées. Près d'un conseiller, une petite étiquette dit « Pour »,
## « Hésite » ou « Contre ».

const DATA_PATH := "res://data/conseillers.json"
const LABEL_RANGE := 3.0

## État synchronisé (écrit par l'hôte).
var gauges := {}  ## identifiant du conseiller -> jauge (0 à 100)

var members: Array = []
var thresholds := {"pour": 60, "contre": 40}
var _labels := {}  ## identifiant -> Label3D au-dessus de la tête


func _init() -> void:
	name = "Conseil"
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if d is Dictionary:
		members = (d as Dictionary).get("conseillers", [])
		thresholds = (d as Dictionary).get("seuils", thresholds)
	else:
		Log.error("conseil", "Fichier illisible : " + DATA_PATH)
	for m: Dictionary in members:
		gauges[m["id"]] = int(m.get("jauge", 50))
	var cfg := SceneReplicationConfig.new()
	var path := NodePath(".:gauges")
	cfg.add_property(path)
	cfg.property_set_replication_mode(path, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	cfg.property_set_spawn(path, true)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.5
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("conseil")
	add_to_group("bug_state")


static func current() -> Council:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("conseil") as Council if tree != null else null


## Le conseiller qu'est ce PNJ (par son rôle dans le village), ou {}.
func member_for(role: String) -> Dictionary:
	for m: Dictionary in members:
		if m["pnj"] == role:
			return m
	return {}


## Ce que pense un conseiller : « pour », « hesite » ou « contre ».
func opinion(id: String) -> String:
	var g := int(gauges.get(id, 50))
	if g >= int(thresholds["pour"]):
		return "pour"
	return "contre" if g < int(thresholds["contre"]) else "hesite"


func _change(id: String, delta: int) -> void:
	var copy := gauges.duplicate()
	copy[id] = clampi(int(copy.get(id, 50)) + delta, 0, 100)
	gauges = copy


## Hôte : un joueur montre un document à ce conseiller. Renvoie ce qu'il répond (sa lubie s'il n'est pas convaincu,
## « Et c'est l'État qui paie ? » s'il l'est), ou "" si ce PNJ n'est pas conseiller.
func show(peer: int, role: String, doc: Prop) -> String:
	var m := member_for(role)
	if m.is_empty():
		return ""
	var c: Dictionary = m.get("convaincre", {})
	if not m.get("impossible", false) and not c.is_empty() and c.get("document", "") == doc.doc_type \
			and not _shown.has("%s:%s" % [m["id"], doc.doc_type]):
		_shown["%s:%s" % [m["id"], doc.doc_type]] = true  # le même document ne le convainc qu'une fois
		_change(m["id"], int(c.get("delta", 30)))
		var resident := Residents.by_npc(role)
		if Relations.current() != null and not resident.is_empty():
			Relations.current().record(peer, str(resident["id"]), "convaincu")
		Log.info("conseil", "%s : %s montré par le joueur %d, jauge %d" % [m["nom"], doc.doc_type, peer, gauges[m["id"]]])
		return str(m.get("convaincu", m["lubie"]))
	return str(m["lubie"])


var _shown := {}  ## (hôte) « conseiller:document » déjà montrés


## Hôte : un événement du jeu (« convocation_courriel »…) fait bouger les conseillers qui l'attendent.
func notify(event_name: String) -> void:
	for m: Dictionary in members:
		var e: Dictionary = m.get("evenement", {})
		if e.get("nom", "") == event_name and not _shown.has("%s:%s" % [m["id"], event_name]):
			_shown["%s:%s" % [m["id"], event_name]] = true
			_change(m["id"], int(e.get("delta", 30)))
			Log.info("conseil", "%s : %s, jauge %d" % [m["nom"], event_name, gauges[m["id"]]])


## L'en-tête de bulle d'un conseiller : « Gérard Pinçon · doyen ».
func header_for(role: String) -> String:
	var m := member_for(role)
	return "%s · %s" % [m["nom"], m.get("fonction", "conseil municipal")] if not m.is_empty() else ""


## Chez tout le monde : l'étiquette « Pour / Hésite / Contre » au-dessus des conseillers proches du joueur local.
func _process(_delta: float) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return
	var me: Node3D = null
	for p in get_tree().get_nodes_in_group("player"):
		if p is Player and (p as Player).is_local():
			me = p
	for m: Dictionary in members:
		var npc: PersonModel = village.npcs.get(m["pnj"], null)
		if npc == null:
			continue
		var label: Label3D = _labels.get(m["id"], null)
		if label == null:
			label = Label3D.new()
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.font = Fonts.title()
			label.font_size = 34
			label.pixel_size = 0.004
			label.outline_size = 10
			label.position.y = PersonModel.HEIGHT + 0.2
			npc.add_child(label)
			_labels[m["id"]] = label
		var near := me != null and me.global_position.distance_to(npc.global_position) < LABEL_RANGE
		label.visible = near
		if near:
			var o := opinion(m["id"])
			label.text = {"pour": "Pour", "hesite": "Hésite", "contre": "Contre"}[o]
			label.outline_modulate = {"pour": Color("3f8a4f"), "hesite": Color("6d5f4d"), "contre": Palette.RED}[o]


func bug_state() -> Dictionary:
	return {"jauges": gauges}
