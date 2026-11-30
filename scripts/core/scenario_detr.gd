class_name DetrScenario
extends Node
## Partie scriptée de la quête DETR (ticket #65) : `--scenario=detr`, lancée par `tools/godot.sh partie-detr` (un hôte
## et un client sur le même ordinateur, en CI). Critère du palier P5 : « la quête DETR se joue de bout en bout à partir de
## fichiers de données ». Le script fait ce que feraient les joueurs (sans les mini-jeux, remplis comme à leur issue) :
##   1. l'hôte donne le plan de situation au client ; le client va voir M. Calculo et le lui montre (vraie remise, par
##      le réseau) ;
##   2. les 30 s où M. Calculo « affine » sont sautées ; il donne l'estimation et l'échéancier ;
##   3. les pièces sont remplies, sauf le tampon de l'attestation ; la délibération est transmise par la plateforme
##      (après « Votre session a expiré »), puis les 7 pièces y sont déposées ;
##   4. le dossier revient avec une lettre de retour qui cite le tampon manquant ; on tamponne, on redépose ;
##   5. l'accusé de réception arrive : la quête est finie. Chacun écrit QUETE_TEST et vérifie ce qu'il voit.
## `--serie=DOSSIER` (hôte, avec écran) : une capture à chaque étape clé, pour l'auteur.

const GIVE_AT := 0.5
const GO_AT := 1.0
const TIMEOUT := 60.0

var players: Node
var objects: Props
var quests: QuestEngine
var mail: Mail
var serie := ""  ## dossier des captures (hôte avec écran), ou ""
var _t := -1.0
var _done := {}
var _queue: Array = []  ## (hôte) documents à poser sur la plateforme, un par un
var _next_drop := 0.0
var _report_at := -1.0


func _init() -> void:
	name = "ScenarioDetr"


func _physics_process(delta: float) -> void:
	var me := _me()
	var other := _other()
	if me == null or other == null:
		if _t > 0.0 and multiplayer.is_server():
			_t += delta
			if _report_at < 0.0 or _t > _report_at + (3.0 if serie != "" else 0.0):
				get_tree().quit()  # le client est parti après son rapport (la dernière capture est prise)
		return
	if _t < 0.0:
		_t = 0.0
		Log.info("scenario", "Partie DETR : les deux joueurs sont là")
	_t += delta
	if not multiplayer.is_server():
		return
	if _t >= GIVE_AT and _once("donner"):
		objects.pick(other.peer_id, "carrefour_orange", false)
		var count := objects.spawn_document("comptage_trafic", other.global_position + Vector3.UP, {"resultat": TrafficCount.RESULT})
		objects.pick(other.peer_id, count.prop_id, false)  # comme au bout du clicker
		quests.notify("tuyau_decroche", other.peer_id)  # le tuyau compteur, arraché au premier tracteur
		for i in Photocopier.COPIES:  # les convocations, photocopiées et distribuées
			quests.notify("convocation_distribuee", 1)
	if _t >= GO_AT and _once("aller"):
		_rpc_show_plan.rpc_id(other.peer_id)
	if quests.step_index == 1 and not _done.has("affiner") and not _done.has("vu_affiner"):
		_done["vu_affiner"] = _t
	if quests.step_index == 1 and _t >= float(_done.get("vu_affiner", 0.0)) + (2.5 if serie != "" else 0.0) \
			and _once("affiner"):
		Log.info("scenario", "M. Calculo affine (30 s sautées)")
		quests.force_next_step()
	if quests.step_index == 1 and serie != "" and _once("vue_calculo"):
		_shot("1-calculo", 0.6)
	if quests.step_index == 2 and serie != "" and _once("vue_mairie"):
		me.global_position = Vector3(-0.1, 0.0, -4.6)  # l'hôte va voir l'ordinateur de la mairie
		me.model.rotation.y = -1.3
		_shot("2-session-expiree", 0.9)
	if quests.step_index == 2 and _once("remplir"):
		_fill_all(true)
		_queue = ["conseil_vert", "conseil_vert", "conseil_vert"]  # session expirée, transmission, dépôt
		for t: String in ["maire_note", "maire_rose", "estimation", "carrefour_orange", "echeancier", "secretariat_bleu"]:
			_queue.append(t)
	if _done.has("remplir") and not _done.has("corriger") and _letter() != null and _once("corriger"):
		var letter := _letter()
		Log.info("scenario", "Lettre de retour : « %s »" % str(letter.letter.get("objet", "")))
		Log.info("scenario", "LETTRE_TEST %s %s" % [letter.letter.get("id", ""), "tampon" if "tampon" in str(letter.letter.get("corps", "")) else "?"])
		if serie != "":
			_show(letter, "3-lettre-de-retour")
		_fill_all(false)  # on tamponne l'attestation revenue
		var pieces := []
		for pc: Dictionary in quests.current_step()["objectifs"][0]["condition"]["pieces"]:
			pieces.append(pc["document"])
		for p in objects.all():  # les pièces revenues (et seulement elles) repartent
			if pieces.has(p.doc_type) and Mail.in_arrival(p):
				_queue.append(p.prop_id)
	_drop_next()
	if quests.is_finished() and serie != "" and _once("vue_accuse"):
		for p in objects.all():
			if p.doc_type == "accuse_reception":
				_show(p, "4-accuse-de-reception")
	if (quests.is_finished() or _t > TIMEOUT) and _once("rapport"):
		_report_at = _t
		_rpc_report.rpc_id(other.peer_id)
		_report()
	if _report_at >= 0.0 and _t > _report_at + (3.0 if serie != "" else 1.5):
		get_tree().quit()  # l'hôte part après le client


## Hôte : pose le document suivant sur le bureau de l'ordinateur (comme un joueur qui le dépose).
func _drop_next() -> void:
	if _queue.is_empty() or _t < _next_drop:
		return
	var id: String = _queue.pop_front()
	var doc := objects.find(id)
	if doc == null:  # un document donné par la quête : on le retrouve par son type
		for p in objects.all():
			if p.doc_type == id:
				doc = p
	if doc == null:
		Log.warn("scenario", "Document introuvable : " + id)
		return
	mail.platform(doc)
	_next_drop = _t + 0.3


## Hôte : remplit les pièces comme à l'issue des mini-jeux. `first` : la première fois, on oublie le tampon officiel
## de l'attestation (le dossier reviendra).
func _fill_all(first: bool) -> void:
	var fills := {
		"note_explicative": {"texte": "Sécuriser le carrefour RD 12 / VC 3 par un giratoire", "signature": "J. Bouchon"},
		"deliberation": {"signature": "J. Bouchon"},
		"plan_financement": {"part_etat": "40 %", "part_departement": "40 %", "part_commune": "20 %", "signature": "J. Bouchon"},
		"estimation": {"tampon_recu": "REÇU LE\n14 MARS 2026", "date": "14/03/2026"},
		"echeancier": {"dates": "Travaux : octobre 2027"},
		"attestation_non_commencement": {"signature": "J. Bouchon", "date": "14/03/2026"},
	}
	if not first:
		fills = {"attestation_non_commencement": {"tampon": "MAIRIE DE\nBOURG-LES-DOSSIERS"}}
	for p in objects.all():
		for box: String in fills.get(p.doc_type, {}):
			if (p.boxes.get(box, {}) as Dictionary).get("etat", "vide") == "vide":
				p.fill_box(box, "ok", 1, fills[p.doc_type][box])


## Hôte avec écran : l'hôte prend ce document et le regarde de près, puis capture.
func _show(doc: Prop, shot: String) -> void:
	var me := _me()
	var stack: Array[Prop] = objects.carried_by(me.peer_id)["pile"]
	for p in stack:
		objects.drop(me.peer_id)
	objects.pick(me.peer_id, doc.prop_id, false)
	(me.get_node("Mains") as Hands).keep_document_open = true
	Interface.show_document(doc)
	_shot(shot, 0.8)


func _shot(shot: String, after: float) -> void:
	await get_tree().create_timer(after).timeout
	await RenderingServer.frame_post_draw
	var path := serie.path_join(shot + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	Log.info("scenario", "Capture : " + path)


func _letter() -> Prop:
	for p in objects.all():
		if p.doc_type == "lettre_retour":
			return p
	return null


func _once(step: String) -> bool:
	if _done.has(step):
		return false
	_done[step] = true
	return true


## Client : aller voir M. Calculo et lui montrer le plan de situation (par le réseau, comme en jeu).
@rpc("authority", "call_remote", "reliable")
func _rpc_show_plan() -> void:
	var me := _me()
	var village := get_tree().get_first_node_in_group("village") as Village
	if me == null or village == null:
		return
	var calculo: PersonModel = village.npcs["calculo"]
	me.global_position = calculo.global_position + calculo.global_basis.z * 1.0
	var to := calculo.global_position - me.global_position
	me.model.rotation.y = atan2(to.x, to.z)  # face à lui
	await get_tree().create_timer(0.8).timeout  # l'hôte voit le joueur arriver
	for i in 2:  # le comptage, puis le plan de situation
		var stack: Array[Prop] = objects.carried_by(me.peer_id)["pile"]
		if stack.is_empty():
			Log.warn("scenario", "Le client n'a plus rien à donner à M. Calculo")
			return
		quests.request_give(stack.back().prop_id, village.all_npcs.find(calculo))
		await get_tree().create_timer(0.6).timeout
	Log.info("scenario", "Le client donne le comptage et montre le plan de situation à M. Calculo")


## Client : écrire son rapport et partir.
@rpc("authority", "call_remote", "reliable")
func _rpc_report() -> void:
	await get_tree().create_timer(0.3).timeout  # les derniers objets arrivent
	_report()
	get_tree().quit()


func _report() -> void:
	Log.info("test", "QUETE_TEST %s %d %s" % [quests.quest_id, quests.step_index, ",".join(quests.done)])
	var accuse := false
	for p in objects.all():
		accuse = accuse or p.doc_type == "accuse_reception"
	var ok := quests.quest_id == "detr" and quests.is_finished() and accuse
	if multiplayer.is_server():
		ok = ok and _done.has("corriger")  # le dossier est revenu une fois
	if not quests.is_finished():
		Log.warn("scenario", "La quête n'est pas finie (étape %d)" % quests.step_index)
	if not accuse:
		Log.warn("scenario", "Pas d'accusé de réception")
	Log.info("scenario", "DETR OK" if ok else "DETR ÉCHEC")


func _me() -> Player:
	for p in players.get_children():
		if p is Player and (p as Player).is_local():
			return p
	return null


func _other() -> Player:
	for p in players.get_children():
		if p is Player and not (p as Player).is_local():
			return p
	return null
