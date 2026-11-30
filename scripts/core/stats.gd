class_name Stats
extends Node
## Statistiques de chaos pour les trophées de fin (ticket #32), nœud « Statistiques ».
## « Tout est compté pour les trophées de fin » (docs/roles-et-mecaniques.md, docs/fiches/11-trophees-et-bilan.md).
## Les trophées eux-mêmes viendront avec le bilan (P13) ; leurs seuils sont dans data/trophees.json.
##
## L'hôte tient les compteurs (c'est chez lui que se décident les lancers, les passes, les chutes de pile, les coups de
## tampon) et les envoie à tous. Une bousculade est vue par le coureur : il la signale à l'hôte.

const TROPHIES_PATH := "res://data/trophees.json"

## Compteurs par joueur. Les « documents perdus » : ceux qui sont tombés d'une pile (pile renversée ou joueur bousculé).
const COUNTERS := {
	"lancers": "Lancers",
	"passes": "Passes réussies (attrapées par un coéquipier)",
	"chutes": "Chutes (bousculé)",
	"bousculades": "Bousculades données",
	"piles_tombees": "Piles tombées",
	"documents_perdus": "Documents perdus",
	"tampon_documents": "Coups de tampon sur un document",
	"tampon_collegues": "Coups de tampon sur un collègue",
	"tampon_pnj": "Coups de tampon sur un PNJ",
	"tampon_decor": "Coups de tampon sur le décor",
	"distance_chaise": "Mètres parcourus en chaise à roulettes",
	"chutes_chaise": "Éjections de chaise",
	"emote_applaudir": "Applaudissements",
	"emote_raler": "Râleries",
	"emote_montrer": "Doigts pointés",
	"emote_klaxon": "Coups de klaxon",
	"cest_vrai": "« C'est vrai ? » consultés",
	"points_petanque": "Points de pétanque (boule la plus proche du cochonnet)",
	"paniers": "Boulettes de papier dans la corbeille",
}

var table := {}  ## (synchronisé, écrit par l'hôte) identifiant réseau (texte) -> {compteur: nombre, "pnj_tamponnes": {rôle: nombre}}


func _init() -> void:
	name = "Statistiques"
	var cfg := SceneReplicationConfig.new()
	cfg.add_property(NodePath(".:table"))
	cfg.property_set_replication_mode(NodePath(".:table"), SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	var sync := MultiplayerSynchronizer.new()
	sync.name = "Sync"
	sync.replication_config = cfg
	sync.replication_interval = 0.25  # des compteurs : pas besoin de plus
	add_child(sync)


func _enter_tree() -> void:
	set_multiplayer_authority(1)


func _ready() -> void:
	add_to_group("bug_state")
	add_to_group("statistiques")


static func current() -> Stats:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("statistiques") as Stats if tree != null else null


func is_authority() -> bool:
	return is_multiplayer_authority()


## Hôte : ajoute `amount` au compteur d'un joueur.
func add(peer: int, counter: String, amount := 1) -> void:
	if not is_authority() or amount == 0:
		return
	var row: Dictionary = table.get(str(peer), {})
	row[counter] = int(row.get(counter, 0)) + amount
	var copy := table.duplicate(true)  # un nouveau dictionnaire : le synchroniseur voit le changement
	copy[str(peer)] = row
	table = copy


## Hôte : un PNJ tamponné (par son rôle : « calculo », « maire »… ; le sous-préfet viendra en P13).
func add_stamped_npc(peer: int, role: String) -> void:
	add(peer, "tampon_pnj")
	if role == "":
		return
	var copy := table.duplicate(true)
	var row: Dictionary = copy.get(str(peer), {})
	var names: Dictionary = row.get("pnj_tamponnes", {})
	names[role] = int(names.get(role, 0)) + 1
	row["pnj_tamponnes"] = names
	copy[str(peer)] = row
	table = copy


func get_count(peer: int, counter: String) -> int:
	return int((table.get(str(peer), {}) as Dictionary).get(counter, 0))


## Le joueur local signale une émote à l'hôte (il fait autorité sur son personnage).
func report_emote(emote_name: String) -> void:
	if is_authority():
		add(multiplayer.get_unique_id(), "emote_" + emote_name)
		if Relations.current() != null:  # les habitants proches l'ont vu (ticket #124)
			Relations.current().record_emote(multiplayer.get_unique_id(), emote_name)
	else:
		_rpc_emote.rpc_id(1, emote_name)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_emote(emote_name: String) -> void:
	if is_authority() and PersonModel.EMOTES.has(emote_name):
		add(multiplayer.get_remote_sender_id(), "emote_" + emote_name)
		if Relations.current() != null:
			Relations.current().record_emote(multiplayer.get_remote_sender_id(), emote_name)


## Le joueur local a consulté « C'est vrai ? » (ticket #63).
func report_truth() -> void:
	if is_authority():
		add(multiplayer.get_unique_id(), "cest_vrai")
	else:
		_rpc_truth.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_truth() -> void:
	if is_authority():
		add(multiplayer.get_remote_sender_id(), "cest_vrai")


## Le coureur signale une bousculade à l'hôte (c'est lui qui l'a vue). Cible : un joueur (son identifiant) ou -1 (PNJ).
func report_bump(victim: int) -> void:
	if is_authority():
		_count_bump(multiplayer.get_unique_id(), victim)
	else:
		_rpc_bump.rpc_id(1, victim)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_bump(victim: int) -> void:
	if is_authority():
		_count_bump(multiplayer.get_remote_sender_id(), victim)


func _count_bump(runner: int, victim: int) -> void:
	add(runner, "bousculades")
	if victim > 0:
		add(victim, "chutes")


# ---------------------------------------------------------------- branchements (hôte)

## Branche les compteurs sur ce qui se passe chez l'hôte : lancers, passes, piles, coups de tampon.
func watch(props: Props, stamps: Stamps, village: Village) -> void:
	props.thrown.connect(func(peer: int, _id: String) -> void: add(peer, "lancers"))
	props.caught.connect(func(catcher: int, thrower: int, _id: String) -> void:
		if thrower != 0 and thrower != catcher:
			add(thrower, "passes"))
	props.chair_ride.connect(func(peer: int, meters: int) -> void: add(peer, "distance_chaise", meters))
	props.chair_fall.connect(func(peer: int) -> void: add(peer, "chutes_chaise"))
	props.knocked.connect(func(peer: int) -> void: add(peer, "chutes"))
	props.toppled.connect(func(peer: int, count: int, knocked: bool) -> void:
		if not knocked:
			add(peer, "piles_tombees")
		add(peer, "documents_perdus", count))
	stamps.stamped.connect(func(stamper: int, kind: String, id: String) -> void:
		count_stamp(stamper, kind, village.role_of(int(id)) if village != null and kind == "pnj" else ""))


## Hôte : un coup de tampon, selon ce qui a été tamponné (« objet », « joueur », « pnj », « decor »).
func count_stamp(stamper: int, kind: String, npc_role := "") -> void:
	if kind == "objet":
		add(stamper, "tampon_documents")
	elif kind == "joueur":
		add(stamper, "tampon_collegues")
	elif kind == "pnj":
		add_stamped_npc(stamper, npc_role)
	else:
		add(stamper, "tampon_decor")


# ---------------------------------------------------------------- trophées (seuils, pour le bilan en P13)

static func load_trophies(path := TROPHIES_PATH) -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or not (d as Dictionary).get("trophees") is Array:
		Log.error("statistiques", "Fichier illisible : " + path)
		return []
	return d["trophees"]


## Les trophées déjà mérités par ce joueur (noms), d'après les compteurs.
func earned(peer: int) -> Array:
	var out := []
	var row: Dictionary = table.get(str(peer), {})
	for t: Dictionary in load_trophies():
		if t.has("pnj"):
			if int((row.get("pnj_tamponnes", {}) as Dictionary).get(t["pnj"], 0)) > 0:
				out.append(t["nom"])
		elif int(row.get(t.get("compteur", ""), 0)) >= int(t.get("seuil", 1 << 30)):
			out.append(t["nom"])
	return out


## Une ligne pour l'affichage F3 : les compteurs non nuls de ce joueur.
func describe(peer: int) -> String:
	var row: Dictionary = table.get(str(peer), {})
	var parts := []
	for c: String in COUNTERS:
		if int(row.get(c, 0)) > 0:
			parts.append("%s %d" % [c.replace("_", " "), int(row[c])])
	return ", ".join(parts) if not parts.is_empty() else "rien pour l'instant"


## Pour les rapports de bug (F8) : tous les compteurs.
func bug_state() -> Dictionary:
	return {"compteurs": table}
