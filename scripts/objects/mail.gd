class_name Mail
extends Node
## Le courrier (ticket #62), nœud « Courrier ». « Retour à l'envoyeur : le dossier revient plus tard avec une lettre
## absurde ; perte de temps et d'un peu de popularité. Jamais bloquant. » (cadrage ; docs/fiches/10-lettres-de-retour.md)
##
## Hôte seulement : un document posé dans la bannette « départ » de la mairie (ou sur la boîte aux lettres de la place)
## part au courrier. Le facteur le rapporte au bout de `delay` secondes dans la bannette « arrivée » :
##   - attendu par la quête (objectif « envoyer ») et juste : la réponse prévue (accusé de réception…), objectif fait ;
##   - incomplet ou faux : le document revient, avec une lettre de retour (chemise rouge, data/lettres.json) qui cite
##     ce qui ne va pas ; popularité −1 ;
##   - attendu par personne : il revient avec une lettre « destinataire inconnu ».
## En attendant le système de journées (P6), le facteur passe après un délai réglable (`--courrier-delai`).

signal sent(doc_id: String)
signal delivered(kind: String, doc_type: String)  ## « reponse », « retour » ou « destinataire »

const LETTERS_PATH := "res://data/lettres.json"
const TRAYS := {"depart": Vector3(1.35, 0.81, -6.67), "arrivee": Vector3(1.35, 0.81, -7.13)}
const MAILBOX := Vector3(-5.6, 0.7, 1.5)  ## dessus de la boîte aux lettres de la place
const DROP_RADIUS := 0.22  ## distance (à plat) au centre de la bannette pour qu'un document parte
const SETTLE_SPEED := 0.15  ## un document qui bouge encore (il tombe dans la bannette) ne part pas tout de suite
const DEFAULT_DELAY := 30.0
const POPULARITY_LOSS := 1.0

var delay := DEFAULT_DELAY
var pending: Array = []  ## (hôte) [{at, doc_type, family, boxes, verdict}]
var _time := 0.0
var _letters: Array = []


func _init() -> void:
	name = "Courrier"
	_letters = load_letters()


func _ready() -> void:
	add_to_group("courrier")
	add_to_group("bug_state")


static func current() -> Mail:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("courrier") as Mail if tree != null else null


static func load_letters() -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(LETTERS_PATH))
	if not d is Dictionary:
		Log.error("courrier", "Fichier illisible : " + LETTERS_PATH)
		return []
	return (d as Dictionary).get("lettres", [])


func _physics_process(delta: float) -> void:
	if not is_multiplayer_authority():
		return
	_time += delta
	var props := Props.current()
	if props == null:
		return
	for p in props.all():
		if p.is_document() and p.doc_type != "lettre_retour" and in_outbox(p) and not p.is_carried() and not p.is_flying() \
				and p.linear_velocity.length() < SETTLE_SPEED:
			send(p)
	while not pending.is_empty() and _time >= float(pending[0]["at"]):
		_deliver(pending.pop_front())


## Le document est-il dans la bannette « départ » ou sur la boîte aux lettres ?
static func in_outbox(p: Prop) -> bool:
	for at: Vector3 in [TRAYS["depart"], MAILBOX]:
		if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < DROP_RADIUS \
				and absf(p.global_position.y - at.y) < 0.25:
			return true
	return false


## Hôte : le document part au courrier (il disparaît ; il reviendra, ou sa réponse, au passage du facteur).
func send(doc: Prop) -> void:
	var quests := QuestEngine.current()
	var objective: Dictionary = quests.sent_objective(doc) if quests != null else {}
	var verdict := judge(doc, objective)
	pending.append({"at": _time + delay, "doc_type": doc.doc_type, "family": doc.family, "boxes": doc.boxes.duplicate(true),
		"verdict": verdict, "objective": objective.get("id", "")})
	Log.info("courrier", "%s part au courrier (%s), retour dans %.0f s" % [doc.prop_id, verdict["kind"], delay])
	sent.emit(doc.prop_id)
	var props := Props.current()
	if props != null:
		props.remove_prop(doc.prop_id)


## Ce que l'administration en pensera (pur) : {kind: "reponse" | "retour" | "destinataire", manque, faux, reponse}.
static func judge(doc: Prop, objective: Dictionary) -> Dictionary:
	if objective.is_empty():
		return {"kind": "destinataire"}
	var c: Dictionary = objective["condition"]
	var missing := doc.missing_boxes()
	var wrong := doc.wrong_boxes()
	if c.has("cases"):
		missing = missing.filter(func(b: String) -> bool: return (c["cases"] as Array).has(b))
		wrong = wrong.filter(func(b: String) -> bool: return (c["cases"] as Array).has(b))
	if missing.is_empty() and wrong.is_empty():
		return {"kind": "reponse", "reponse": str(c.get("reponse", ""))}
	return {"kind": "retour", "manque": missing, "faux": wrong}


## La lettre de retour (pure) : la plus précise de data/lettres.json qui convient, remplie avec les détails de la partie.
## Renvoie {id, expediteur, objet, corps, demande, regles}.
static func letter_for(doc_type: String, boxes: Dictionary, verdict: Dictionary, letters: Array) -> Dictionary:
	var problem := "destinataire"
	var box := ""
	if verdict["kind"] == "retour":
		var wrong: Array = verdict.get("faux", [])
		problem = "faux" if not wrong.is_empty() else "manque"
		box = str(wrong[0]) if not wrong.is_empty() else str((verdict.get("manque", [""]) as Array)[0])
	var best := {}
	var best_score := -1
	for l: Dictionary in letters:
		var q: Dictionary = l.get("quand", {})
		if q.get("probleme", "") != problem:
			continue
		if q.has("document") and q["document"] != doc_type:
			continue
		if q.has("case") and q["case"] != box:
			continue
		var score := int(q.has("document")) + int(q.has("case"))
		if score > best_score:
			best = l
			best_score = score
	if best.is_empty():
		return {}
	var params := {"document": str(Documents.get_type(doc_type).get("titre", doc_type)).to_lower(),
		"manque": _labels(doc_type, verdict.get("manque", [])), "faux": _wrong_values(doc_type, boxes, verdict.get("faux", []))}
	var body := []
	for line: String in best.get("corps", []):
		body.append(line.format(params))
	return {"id": best["id"], "expediteur": best.get("expediteur", ""), "objet": str(best.get("objet", "")).format(params),
		"corps": "\n".join(body), "demande": str(best.get("demande", "")).format(params), "regles": best.get("regles", [])}


static func _labels(doc_type: String, ids: Array) -> String:
	var names := []
	for c: Dictionary in Documents.get_type(doc_type).get("cases", []):
		if ids.has(c["id"]):
			names.append(str(c.get("libelle", c["id"])).to_lower())
	return ", ".join(names)


## « commune : 0 % » : ce qui a été écrit de faux, pour que la lettre le cite.
static func _wrong_values(doc_type: String, boxes: Dictionary, ids: Array) -> String:
	var parts := []
	for c: Dictionary in Documents.get_type(doc_type).get("cases", []):
		if ids.has(c["id"]):
			var value := str((boxes.get(c["id"], {}) as Dictionary).get("valeur", ""))
			parts.append("%s : %s" % [str(c.get("libelle", c["id"])).to_lower(), value] if value != "" else str(c.get("libelle", c["id"])).to_lower())
	return ", ".join(parts)


## Hôte : le facteur dépose ce qui revient dans la bannette « arrivée ».
func _deliver(item: Dictionary) -> void:
	var props := Props.current()
	if props == null:
		return
	var verdict: Dictionary = item["verdict"]
	var at := _arrival_spot()
	if verdict["kind"] == "reponse":
		var quests := QuestEngine.current()
		if quests != null and item["objective"] != "":
			quests.complete_objective(item["objective"])
		if str(verdict.get("reponse", "")) != "":
			props.spawn_document(str(verdict["reponse"]), at, {}, str(Documents.get_type(verdict["reponse"]).get("famille", "bleu")))
		Log.info("courrier", "Réponse au courrier : %s" % verdict.get("reponse", "rien"))
		delivered.emit("reponse", item["doc_type"])
		return
	var letter := letter_for(item["doc_type"], item["boxes"], verdict, _letters)
	props.spawn_document(item["doc_type"], at, {}, item["family"], {"etat_cases": item["boxes"]})
	props.spawn_document("lettre_retour", at + Vector3.UP * 0.05, {}, "rouge", {"lettre": letter})
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state != null:
		state.popularity -= POPULARITY_LOSS
	Log.info("courrier", "Retour à l'envoyeur : %s, lettre « %s »" % [item["doc_type"], letter.get("id", "?")])
	delivered.emit(verdict["kind"], item["doc_type"])


## Au-dessus de la pile déjà dans la bannette « arrivée ».
func _arrival_spot() -> Vector3:
	var at: Vector3 = TRAYS["arrivee"]
	var n := 0
	var props := Props.current()
	if props != null:
		for p in props.all():
			if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < DROP_RADIUS:
				n += 1
	return at + Vector3.UP * (0.05 + n * 0.05)


## Pour l'affichage F3 et les rapports de bug.
func bug_state() -> Dictionary:
	var list := []
	for it: Dictionary in pending:
		list.append("%s (%s) dans %.0f s" % [it["doc_type"], it["verdict"]["kind"], float(it["at"]) - _time])
	return {"courrier": list}
