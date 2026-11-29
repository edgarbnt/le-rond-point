class_name Documents
extends RefCounted
## Les types de documents (ticket #58), lus dans data/documents.json : titre, chemise, cases à remplir, règles citées.
## L'état des cases d'un document précis est porté par sa chemise (`Prop.boxes`), et c'est l'hôte qui le modifie.

const DATA_PATH := "res://data/documents.json"
const BOX_KINDS := ["champ", "signature", "tampon", "date", "agrafe", "mention"]
## État d'une case. « travers » : rempli, mais de travers ou griffonné (ça compte, tant que c'est dans la case :
## planche de DA, section 4). « faux » : rempli avec une mauvaise valeur (le document reviendra).
const STATES := ["vide", "ok", "travers", "faux"]
## Quel tampon remplit une case « tampon » qui attend tel tampon.
const STAMPS_ACCEPTED := {"recu": ["recu", "dateur"], "officiel": ["officiel"], "vu": ["vu"], "copie": ["copie"]}

static var _types: Dictionary = {}


static func types() -> Dictionary:
	if _types.is_empty():
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
		if not d is Dictionary or not (d as Dictionary).get("documents") is Array:
			Log.error("documents", "Fichier illisible : " + DATA_PATH)
			return {}
		for t: Dictionary in d["documents"]:
			_types[t["id"]] = t
	return _types


static func get_type(id: String) -> Dictionary:
	return types().get(id, {})


## Cases vides au départ : {identifiant de case: {"etat": "vide"}}.
static func empty_boxes(type_id: String) -> Dictionary:
	var out := {}
	for c: Dictionary in get_type(type_id).get("cases", []):
		out[c["id"]] = {"etat": "vide"}
	return out


## La case « tampon » libre qui accepte ce tampon, ou "".
static func stamp_box(type_id: String, boxes: Dictionary, stamp_kind: String) -> String:
	for c: Dictionary in get_type(type_id).get("cases", []):
		if c["type"] != "tampon" or (boxes.get(c["id"], {}) as Dictionary).get("etat", "vide") != "vide":
			continue
		if (STAMPS_ACCEPTED.get(c.get("attendu", ""), []) as Array).has(stamp_kind):
			return c["id"]
	return ""
