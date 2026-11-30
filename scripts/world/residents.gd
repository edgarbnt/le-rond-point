class_name Residents
extends RefCounted
## Les habitants de Bourg-les-Dossiers, lus dans data/habitants.json (ticket #123, fiche 12) : identité, métier,
## traits, goûts, apparence, place, relations entre eux. Le village les fait apparaître (Village._build_residents) ;
## le moteur de relations (#124) s'en servira.

const DATA_PATH := "res://data/habitants.json"
const RELATION_KINDS := ["amis", "famille", "voisins", "rivaux", "collegues"]

static var _all: Array = []


## Tous les habitants (lus une fois).
static func all() -> Array:
	if _all.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if d is Dictionary:
			_all = (d as Dictionary).get("habitants", [])
		else:
			Log.error("habitants", "Fichier illisible : " + DATA_PATH)
	return _all


## L'habitant qu'est ce PNJ du village (« conseil_0 »…), ou {}.
static func by_npc(npc_role: String) -> Dictionary:
	for h: Dictionary in all():
		if h.get("pnj", "") == npc_role:
			return h
	return {}


static func by_id(id: String) -> Dictionary:
	for h: Dictionary in all():
		if h["id"] == id:
			return h
	return {}


## La relation entre deux habitants (« voisins »…), ou "".
static func relation(a: String, b: String) -> String:
	return str((by_id(a).get("relations", {}) as Dictionary).get(b, ""))


## Les options de Village.npc() tirées de l'apparence (pur).
static func look_options(h: Dictionary) -> Dictionary:
	var a: Dictionary = h.get("apparence", {})
	var o := {"hair_style": str(a.get("coiffure", "short"))}
	if a.has("pantalon"):
		o["pants"] = Color(str(a["pantalon"]))
	for k: Array in [["expression", "expression"], ["casque", "helmet"], ["gilet", "vest"], ["lunettes", "glasses"]]:
		if a.has(k[0]):
			o[k[1]] = a[k[0]]
	return o
