extends RefCounted
## Modèle de document : type, chemise, cases (ticket #58).

const DocsScript := preload("res://scripts/objects/documents.gd")
const PropsScript := preload("res://scripts/objects/props.gd")

var tree: SceneTree


func _rule_ids() -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/regles.json"))
	var out := {}
	for r: Dictionary in d["regles"]:
		out[r["id"]] = r
	return out


func test_chaque_type_de_document_est_bien_forme() -> String:
	var types: Dictionary = DocsScript.types()
	if types.size() < 8:
		return "seulement %d types de documents" % types.size()
	var rules := _rule_ids()
	for id: String in types:
		var t: Dictionary = types[id]
		if not Palette.FOLDER_FAMILIES.has(t.get("famille", "")):
			return "%s : famille de chemise inconnue « %s »" % [id, t.get("famille", "")]
		if str(t.get("titre", "")) == "":
			return "%s : sans titre" % id
		var seen := {}
		for c: Dictionary in t.get("cases", []):
			if not DocsScript.BOX_KINDS.has(c.get("type", "")):
				return "%s : type de case inconnu « %s »" % [id, c.get("type", "")]
			if seen.has(c["id"]):
				return "%s : case en double « %s »" % [id, c["id"]]
			seen[c["id"]] = true
			if c["type"] == "tampon" and not DocsScript.STAMPS_ACCEPTED.has(c.get("attendu", "")):
				return "%s : tampon attendu inconnu « %s »" % [id, c.get("attendu", "")]
		for r: String in t.get("regles", []):
			if not rules.has(r):
				return "%s : règle « %s » absente de data/regles.json (jamais de règle inventée)" % [id, r]
	return ""


func test_les_documents_du_village_sont_dans_la_bonne_chemise() -> String:
	for d: Dictionary in PropsScript.load_data():
		if not d.has("document"):
			continue
		var t: Dictionary = DocsScript.get_type(d["document"])
		if t.is_empty():
			return "%s : document inconnu « %s »" % [d["id"], d["document"]]
		if t["famille"] != d.get("famille", ""):
			return "%s : un(e) « %s » va dans une chemise %s, pas %s" % [d["id"], t["titre"], t["famille"], d.get("famille", "")]
	return ""


func _scene() -> Dictionary:
	var world := Node3D.new()
	tree.root.add_child(world)
	var players := Node3D.new()
	world.add_child(players)
	var props: Node3D = PropsScript.new()
	world.add_child(props)
	props.players_root = players
	var stamps: Stamps = Stamps.new()
	world.add_child(stamps)
	stamps.players_root = players
	return {"world": world, "props": props, "stamps": stamps}


func test_cases_vides_puis_remplies() -> String:
	var s := _scene()
	var doc: Prop = PropsScript.make_prop({"id": "att", "type": "chemise", "famille": "bleu",
		"document": "attestation_non_commencement", "position": [0, 0.02, 0]})
	s["props"].add_child(doc)
	var msg := ""
	if doc.is_complete() or doc.missing_boxes().size() != 3:
		msg = "une attestation neuve a 3 cases vides (%s)" % [doc.missing_boxes()]
	else:
		doc.fill_box("signature", "travers", 1, "griffonné")
		doc.fill_box("date", "ok", 1, "14/03/2026")
		doc.fill_box("tampon", "faux", 1, "VU")
		if not doc.is_complete():
			msg = "une case de travers compte comme remplie : le document doit être complet"
		elif doc.wrong_boxes() != ["tampon"]:
			msg = "le mauvais contenu doit être repéré (%s)" % [doc.wrong_boxes()]
	s["world"].queue_free()
	await tree.process_frame
	return msg


func test_le_bon_tampon_remplit_la_case_le_mauvais_non() -> String:
	var s := _scene()
	var props: Node3D = s["props"]
	var est: Prop = PropsScript.make_prop({"id": "est", "type": "chemise", "famille": "rose", "document": "estimation", "position": [0, 0.02, 0]})
	props.add_child(est)
	props.add_child(PropsScript.make_prop({"id": "vu", "type": "tampon", "tampon": "vu", "position": [2, 0.1, 0]}))
	props.add_child(PropsScript.make_prop({"id": "dateur", "type": "tampon", "tampon": "dateur", "position": [3, 0.1, 0]}))
	await tree.process_frame
	var target := {"kind": "objet", "id": "est", "pos": Vector3(0, 0.02, 0), "normal": Vector3.UP}
	props.pick(1, "vu", false)
	s["stamps"].stamp(1, target)
	var msg := ""
	if (est.boxes["tampon_recu"] as Dictionary)["etat"] != "vide":
		msg = "le tampon « VU » ne remplit pas la case « REÇU LE »"
	else:
		props.pick(1, "dateur", false)  # le tampon VU est posé, on prend le dateur
		s["stamps"].stamp(1, target)
		var state: String = (est.boxes["tampon_recu"] as Dictionary)["etat"]
		if state != "ok" and state != "travers":
			msg = "le tampon dateur doit remplir la case « REÇU LE » (%s)" % state
	s["world"].queue_free()
	await tree.process_frame
	return msg
