class_name Mail
extends Node
## Le courrier (ticket #62), nœud « Courrier ». « Retour à l'envoyeur : le dossier revient plus tard avec une lettre
## absurde ; perte de temps et d'un peu de popularité. Jamais bloquant. » (cadrage ; docs/fiches/10-lettres-de-retour.md)
##
## Hôte seulement : un document posé dans la bannette « départ » de la mairie (ou sur la boîte aux lettres de la place)
## part au courrier. Le facteur le rapporte à son prochain passage (8h30 ou 13h30, data/journees.json), ou au bout de
## `delay` secondes (tests, captures), dans la bannette « arrivée » :
##   - attendu par la quête (objectif « envoyer ») et juste : la réponse prévue (accusé de réception…), objectif fait ;
##   - incomplet ou faux : le document revient, avec une lettre de retour (chemise rouge, data/lettres.json) qui cite
##     ce qui ne va pas ; popularité −1 ;
##   - attendu par personne : il revient avec une lettre « destinataire inconnu ».
##
## La plateforme de la préfecture (ticket #65) : un document posé sur le bureau de l'ordinateur de la mairie est déposé
## en ligne (comme au courrier). La première fois : « Votre session a expiré » (le seul gag systématique, fiche 02) ;
## on le reprend, on le repose. Une délibération pas encore transmise y est transmise au contrôle de légalité.
## Un dossier (condition « dossier ») se dépose pièce par pièce ; il part quand toutes les pièces sont là, et revient
## en entier (avec la lettre de la première pièce qui ne va pas) s'il est incomplet.

signal sent(doc_id: String)
signal delivered(kind: String, doc_type: String)  ## « reponse », « retour » ou « destinataire »

const LETTERS_PATH := "res://data/lettres.json"
const TRAYS := {"depart": Vector3(1.35, 0.81, -6.67), "arrivee": Vector3(1.35, 0.81, -7.13)}
const MAILBOX := Vector3(-5.6, 0.7, 1.5)  ## dessus de la boîte aux lettres de la place
const PLATFORM := Vector3(-0.85, 0.75, -5.2)  ## bureau de l'ordinateur de la mairie (dépôt en ligne)
const PLATFORM_HEADER := "Plateforme en ligne · préfecture"
const DROP_RADIUS := 0.22  ## distance (à plat) au centre de la bannette pour qu'un document parte
const SETTLE_SPEED := 0.15  ## un document qui bouge encore (il tombe dans la bannette) ne part pas tout de suite
const DEFAULT_DELAY := 30.0
const POPULARITY_LOSS := 1.0

var delay := DEFAULT_DELAY  ## secondes ; négatif : le facteur passe aux heures de data/journees.json (ticket #76)
var pending: Array = []  ## (hôte) [{at, items: [{doc_type, family, boxes}], verdict, objective}]
var session_expired := false  ## (hôte) le gag de la plateforme a eu lieu
var dossiers := {}  ## (hôte) objectif « dossier » -> pièces déjà déposées [{doc_type, family, boxes}]
var _ignored := {}  ## (hôte) documents posés sur la plateforme et déjà traités (à reprendre et reposer)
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
		if not p.is_document() or p.doc_type == "lettre_retour" or p.is_carried() or p.is_flying() \
				or p.linear_velocity.length() >= SETTLE_SPEED:
			if p.is_carried():
				_ignored.erase(p.prop_id)
			continue
		if p.doc_type in ["tract", "convocation"] and in_house_mailbox(p):
			_distribute(p)
		elif in_outbox(p):
			send(p)
		elif on_platform(p) and not _ignored.has(p.prop_id):
			platform(p)
	while not pending.is_empty() and _now() >= float(pending[0]["at"]):
		_deliver(pending.pop_front())


## Le document est-il dans la bannette « départ » ou sur la boîte aux lettres ?
static func in_outbox(p: Prop) -> bool:
	for at: Vector3 in [TRAYS["depart"], MAILBOX]:
		if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < DROP_RADIUS \
				and absf(p.global_position.y - at.y) < 0.25:
			return true
	return false


## Le document est-il (encore) dans la bannette « arrivée » ? (Une pile peut s'y être étalée : 40 cm autour.)
static func in_arrival(p: Prop) -> bool:
	var at: Vector3 = TRAYS["arrivee"]
	return Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < 0.4


## Un tract posé sur la boîte aux lettres d'une maison (ticket #78) ?
static func in_house_mailbox(p: Prop) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	var village := tree.get_first_node_in_group("village") as Village if tree != null else null
	if village == null:
		return false
	for at: Vector3 in village.house_mailboxes:
		if Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length() < DROP_RADIUS \
				and absf(p.global_position.y - at.y) < 0.25:
			return true
	return false


## Hôte : le tract (ou la convocation, ticket #102) est glissé dans la boîte aux lettres (il disparaît) ; la quête le
## compte. La date d'envoi des convocations est gardée (« 3 jours francs », voir `convocation_sent_on`).
func _distribute(p: Prop) -> void:
	var props := Props.current()
	if props != null:
		props.remove_prop(p.prop_id)
	var quests := QuestEngine.current()
	if p.doc_type == "convocation":
		_convocation_sent(p.last_carrier)
	elif quests != null:
		quests.notify("tract_distribue")
	Log.info("courrier", "%s distribué (%s)" % [p.doc_type.capitalize(), p.prop_id])


## Hôte : la date du premier envoi des convocations (AAAA-MM-JJ), "" si elles ne sont pas parties.
var convocation_sent_on := ""


func _convocation_sent(peer: int, count := 1) -> void:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if convocation_sent_on == "" and state != null:
		convocation_sent_on = state.date
		Log.info("courrier", "Convocations envoyées le %s" % convocation_sent_on)
	var quests := QuestEngine.current()
	if quests != null:
		for i in count:
			quests.notify("convocation_distribuee", peer)


static func on_platform(p: Prop) -> bool:
	return Vector2(p.global_position.x - PLATFORM.x, p.global_position.z - PLATFORM.z).length() < DROP_RADIUS \
		and absf(p.global_position.y - PLATFORM.y) < 0.25


## Hôte : un document posé sur le bureau de l'ordinateur : déposé en ligne (sauf la première fois, et sauf une
## délibération pas encore transmise, qui est transmise au contrôle de légalité et reste là).
func platform(doc: Prop) -> void:
	_ignored[doc.prop_id] = true
	if doc.last_carrier != 0 and not Props.may(doc.last_carrier, "secretaire"):
		# l'ordinateur est à la secrétaire générale (ticket #92) : les autres n'ont pas le mot de passe
		_platform_says("Identifiant ou mot de passe incorrect. Veuillez contacter votre secrétaire générale.")
		Log.info("courrier", "Plateforme : %s posé par le joueur %d, qui n'a pas le mot de passe" % [doc.prop_id, doc.last_carrier])
		return
	if not session_expired:
		session_expired = true
		_platform_says("Votre session a expiré. Veuillez vous reconnecter.")
		Log.info("courrier", "Plateforme : session expirée (%s reste sur le bureau)" % doc.prop_id)
		return
	if doc.doc_type == "convocation":  # par courriel, à tous les conseillers d'un coup (ticket #102)
		_convocation_sent(doc.last_carrier, Photocopier.COPIES)
		if Council.current() != null:
			Council.current().notify("convocation_courriel")  # Nadia Fibre aime les courriels
		_platform_says("Convocation envoyée par courriel aux conseillers municipaux.")
		Log.info("courrier", "Plateforme : convocation envoyée par courriel")
		return
	if (doc.boxes.get("transmission", {}) as Dictionary).get("etat", "") == "vide":
		var state := get_tree().get_first_node_in_group("etat_partie") as GameState
		var d := (state.date if state != null else "2026-03-14").split("-")
		doc.fill_box("transmission", "ok", 0, "Transmis en préfecture le %s/%s/%s" % [d[2], d[1], d[0]])
		_platform_says("Acte transmis au contrôle de légalité. Accusé de transmission enregistré.")
		Log.info("courrier", "Plateforme : %s transmise au contrôle de légalité" % doc.prop_id)
		return
	send(doc, true)


func _platform_says(text: String) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village != null and village.computer != null:
		Dialogue.say(village.computer, text, PLATFORM_HEADER)


## Hôte : le document part (il disparaît ; il reviendra, ou sa réponse, au passage du facteur).
## Une pièce de dossier attend les autres pièces avant de partir.
func send(doc: Prop, online := false) -> void:
	var quests := QuestEngine.current()
	var objective: Dictionary = quests.sent_objective(doc) if quests != null else {}
	var item := {"doc_type": doc.doc_type, "family": doc.family, "boxes": doc.boxes.duplicate(true)}
	var props := Props.current()
	if props != null:
		props.remove_prop(doc.prop_id)
	sent.emit(doc.prop_id)
	if not objective.is_empty() and objective["condition"]["type"] == "dossier":
		var oid: String = objective["id"]
		var got: Array = dossiers.get(oid, [])
		got.append(item)
		dossiers[oid] = got
		var total := (objective["condition"]["pieces"] as Array).size()
		quests.set_progress(oid, "%d/%d" % [got.size(), total])  # le pense-bête montre l'avancement
		Log.info("courrier", "Pièce du dossier : %s (%d/%d)" % [doc.doc_type, got.size(), total])
		if got.size() < total:
			return
		dossiers.erase(oid)
		quests.set_progress(oid, "")
		if online:
			_platform_says("Dossier complet : %d pièces transmises. Un accusé de réception vous sera adressé." % total)
		_queue(got, judge_dossier(got, objective), oid)
		return
	_queue([item], judge(item, objective), objective.get("id", ""))


func _queue(items: Array, verdict: Dictionary, objective_id: String) -> void:
	var at := _time + delay
	var days := Days.current()
	if delay < 0.0:
		at = days.next_round() if days != null and days.day >= 0 else _time + DEFAULT_DELAY
	pending.append({"at": at, "items": items, "verdict": verdict, "objective": objective_id})
	Log.info("courrier", "Envoi de %d document(s) (%s), retour au passage du facteur" % [items.size(), verdict["kind"]])


## L'heure du courrier : en secondes avec un délai fixe ; sinon le temps de la partie (Days.now).
func _now() -> float:
	var days := Days.current()
	if delay < 0.0 and days != null and days.day >= 0:
		return days.now()
	return _time


## Ce que l'administration pensera d'un document (pur) : {kind: "reponse" | "retour" | "destinataire", manque, faux,
## reponse, piece}. `item` : {doc_type, boxes}.
static func judge(item: Dictionary, objective: Dictionary) -> Dictionary:
	if objective.is_empty():
		return {"kind": "destinataire", "piece": 0}
	var c: Dictionary = objective["condition"]
	var problems := problems_of(item, c.get("cases", null))
	if problems.is_empty():
		return {"kind": "reponse", "reponse": str(c.get("reponse", ""))}
	problems["kind"] = "retour"
	problems["piece"] = 0
	return problems


## Un dossier (pur) : toutes ses pièces, chacune avec ses cases obligatoires. Le premier problème le fait revenir.
static func judge_dossier(items: Array, objective: Dictionary) -> Dictionary:
	var c: Dictionary = objective["condition"]
	for i in items.size():
		var piece := {}
		for p: Dictionary in c["pieces"]:
			if p["document"] == items[i]["doc_type"]:
				piece = p
		var problems := problems_of(items[i], piece.get("cases", null))
		if not problems.is_empty():
			problems["kind"] = "retour"
			problems["piece"] = i
			return problems
	return {"kind": "reponse", "reponse": str(c.get("reponse", ""))}


## Les cases vides ou fausses d'un document (seulement celles de `cases` si c'est une liste) : {manque, faux}, ou {}.
static func problems_of(item: Dictionary, cases: Variant) -> Dictionary:
	var missing := []
	var wrong := []
	for id: String in item["boxes"]:
		if cases is Array and not (cases as Array).has(id):
			continue
		match (item["boxes"][id] as Dictionary).get("etat", "vide"):
			"vide":
				missing.append(id)
			"faux":
				wrong.append(id)
	return {} if missing.is_empty() and wrong.is_empty() else {"manque": missing, "faux": wrong}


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


## Les cases d'un document qui revient (pur) : une case fausse qui porte « si_faux_vider » vide ces cases-là (la
## convention signée sans habilitation revient à refaire parapher et signer).
static func to_redo(doc_type: String, boxes: Dictionary) -> Dictionary:
	var out := boxes.duplicate(true)
	for c: Dictionary in Documents.get_type(doc_type).get("cases", []):
		if (boxes.get(c["id"], {}) as Dictionary).get("etat", "vide") != "faux":
			continue
		for id: String in c.get("si_faux_vider", []):
			out[id] = {"etat": "vide"}
	return out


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
	var items: Array = item["items"]
	var at := _arrival_spot()
	if verdict["kind"] == "reponse":
		var quests := QuestEngine.current()
		if quests != null and item["objective"] != "":
			quests.complete_objective(item["objective"])
		if str(verdict.get("reponse", "")) != "":
			props.spawn_document(str(verdict["reponse"]), at, {}, str(Documents.get_type(verdict["reponse"]).get("famille", "bleu")))
		Log.info("courrier", "Réponse au courrier : %s" % verdict.get("reponse", "rien"))
		delivered.emit("reponse", str(items[0]["doc_type"]))
		return
	var faulty: Dictionary = items[int(verdict.get("piece", 0))]
	var letter := letter_for(faulty["doc_type"], faulty["boxes"], verdict, _letters)
	for it: Dictionary in items:  # tout revient, la lettre par-dessus (les cases à refaire, vidées : ticket #104)
		props.spawn_document(it["doc_type"], at, {}, it["family"], {"etat_cases": to_redo(it["doc_type"], it["boxes"])})
		at += Vector3.UP * 0.05
	props.spawn_document("lettre_retour", at, {}, "rouge", {"lettre": letter})
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state != null:
		state.popularity -= POPULARITY_LOSS
	Log.info("courrier", "Retour à l'envoyeur : %s, lettre « %s »" % [faulty["doc_type"], letter.get("id", "?")])
	delivered.emit(verdict["kind"], str(faulty["doc_type"]))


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
		list.append("%d document(s) (%s), arrivée à %.2f" % [(it["items"] as Array).size(), it["verdict"]["kind"], float(it["at"])])
	return {"courrier": list}
