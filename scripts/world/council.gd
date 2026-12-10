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
const TABLE := Vector2(-2.4, -7.25)  ## la table du conseil (x, z) : on y pose le projet pour le mettre au vote (#173)
const TABLE_REACH := 1.2
const ELECTED := 2  ## le maire et l'adjoint (joués) votent pour
const VOTE_AGAIN := 20.0  ## secondes avant de pouvoir remettre au vote un projet rejeté
const VOTE_DOC := "projet_rond_point"

## État synchronisé (écrit par l'hôte).
var gauges := {}  ## identifiant du conseiller -> jauge (0 à 100)
var adopted := false  ## le projet du rond-point est voté (ticket #173)
var last_vote := {}  ## le dernier vote : {pour, contre, abstention, adopte}

var vote_again := VOTE_AGAIN
var staged := true  ## le vote se joue en cinématique (data/cinematiques/conseil.json) ; (tests) sans
var _since_vote := INF  ## (hôte) secondes depuis le dernier vote
var _check := 0.0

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
	for prop in [":gauges", ":adopted", ":last_vote"]:
		var path := NodePath("." + prop)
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


# ---------------------------------------------------------------- le vote (ticket #173)

## Le vote de chaque conseiller et le résultat (pur). Un conseiller vote pour si sa jauge le dit, ou s'il soutient
## le projet (moteur de relations, `stances` : identifiant -> « pour », « hesite », « contre ») ; contre si sa jauge
## dit contre et qu'il n'a pas été convaincu autrement ; sinon il s'abstient. Jean-Pierre Opposant vote toujours contre.
## Les conseillers « sans lubie » suivent la majorité. Le maire et l'adjoint votent pour. Adopté : plus de pour que de
## contre. Renvoie {votes: {id: vote}, pour, contre, abstention, adopte}.
static func tally(member_list: Array, gauge_of: Dictionary, limits: Dictionary, stances: Dictionary, elected := ELECTED) -> Dictionary:
	var votes := {}
	var pour := elected
	var contre := 0
	var abstention := 0
	for m: Dictionary in member_list:
		if m.get("majorite", false):
			continue
		votes[m["id"]] = member_vote(m, int(gauge_of.get(m["id"], 50)), limits, str(stances.get(m["id"], "")))
	for v: String in votes.values():
		pour += 1 if v == "pour" else 0
		contre += 1 if v == "contre" else 0
		abstention += 1 if v == "abstention" else 0
	var follow := "pour" if pour > contre else "contre"
	for m: Dictionary in member_list:
		if m.get("majorite", false):
			votes[m["id"]] = follow
			pour += 1 if follow == "pour" else 0
			contre += 1 if follow == "contre" else 0
	return {"votes": votes, "pour": pour, "contre": contre, "abstention": abstention, "adopte": pour > contre}


## Le vote d'un conseiller (pur) : « pour », « contre » ou « abstention » (voir `tally`).
static func member_vote(m: Dictionary, gauge: int, limits: Dictionary, stance: String) -> String:
	if m.get("impossible", false):
		return "contre"
	if gauge >= int(limits["pour"]) or stance == "pour":
		return "pour"
	return "contre" if gauge < int(limits["contre"]) or stance == "contre" else "abstention"


## Ce que voterait ce conseiller aujourd'hui (étiquette au-dessus de sa tête) : « pour », « hesite » ou « contre ».
func intent(m: Dictionary) -> String:
	if m.get("majorite", false):
		return opinion(m["id"])
	var rel := Relations.current()
	var stance := rel.stance(str(m["id"])) if rel != null else ""
	var v := member_vote(m, int(gauges.get(m["id"], 50)), thresholds, stance)
	return "hesite" if v == "abstention" else v


## Hôte : le conseil vote le projet. Les avis des habitants viennent du moteur de relations.
func hold_vote() -> Dictionary:
	var stances := {}
	var rel := Relations.current()
	for m: Dictionary in members:
		if rel != null:
			stances[m["id"]] = rel.stance(str(m["id"]))
	var r := tally(members, gauges, thresholds, stances)
	_since_vote = 0.0
	last_vote = {"pour": r["pour"], "contre": r["contre"], "abstention": r["abstention"], "adopte": r["adopte"],
		"votes": r["votes"]}
	if r["adopte"]:
		adopted = true
	Log.info("conseil", "Vote du projet : %d pour, %d contre, %d abstentions : %s" % [r["pour"], r["contre"],
		r["abstention"], "adopté" if r["adopte"] else "rejeté"])
	var cs := Cutscenes.current() if staged else null
	if cs != null and cs.playing == "":  # la séance mise en scène, chez tout le monde (ticket #288)
		cs.start("conseil", last_vote)
	var village := get_tree().get_first_node_in_group("village") as Village if is_inside_tree() else null
	if village != null and (cs == null or cs.playing != "conseil"):  # (sans cinématique : les bulles disent le résultat)
		var params := {"pour": r["pour"], "contre": r["contre"], "abstention": r["abstention"]}
		var doyen: PersonModel = village.npcs.get("conseil_0", null)
		if doyen != null:
			Dialogue.say_line(doyen, "conseil_vote_adopte" if r["adopte"] else "conseil_vote_rejete", "conseil_0", params,
				Dialogue.SCENE, "vote")
		var jp: PersonModel = village.npcs.get("opposant", null)
		if jp != null:
			Dialogue.say_line(jp, "opposant_vote_adopte" if r["adopte"] else "opposant_vote_rejete", "opposant", {},
				Dialogue.SCENE, "vote")
	var quests := QuestEngine.current()
	if quests != null:
		quests.notify("vote_adopte" if r["adopte"] else "vote_rejete")
	return r


## Le projet attend-il d'être voté ? (L'étape de la quête a un objectif « vote » pas encore fait, et les autres
## objectifs de l'étape, la convocation, sont faits.)
static func vote_expected(q: QuestEngine) -> bool:
	if q == null or q.quest.is_empty() or q.is_finished():
		return false
	var waiting := false
	for o: Dictionary in q.current_step().get("objectifs", []):
		if o["condition"]["type"] == "vote":
			waiting = waiting or not q.done.has(o["id"])
		elif not q.done.has(o["id"]):
			return false
	return waiting


## Le projet est-il sur la table du conseil ?
static func project_on_table(props: Props) -> Prop:
	if props == null:
		return null
	for p in props.all():
		if p.doc_type == VOTE_DOC and not p.is_carried() \
				and Vector2(p.global_position.x, p.global_position.z).distance_to(TABLE) <= TABLE_REACH:
			return p
	return null


## L'étape attend-elle le vote, sa convocation pas encore faite ? (Le projet posé trop tôt : on le dit, ticket #397.)
static func waiting_for_convocation(q: QuestEngine) -> bool:
	if q == null or q.quest.is_empty() or q.is_finished():
		return false
	var has_vote := false
	var missing := false
	for o: Dictionary in q.current_step().get("objectifs", []):
		if o["condition"]["type"] == "vote":
			has_vote = has_vote or not q.done.has(o["id"])
		elif not q.done.has(o["id"]):
			missing = true
	return has_vote and missing


const NOT_CONVENED_AGAIN := 25.0  ## (s) entre deux rappels « nous n'avons pas été convoqués »
var _not_convened := INF  ## (hôte) secondes depuis le dernier rappel


## Hôte : un projet posé sur la table du conseil, quand la quête l'attend, est mis au vote. Rejeté, le projet
## s'envole de la table (on le reprend, on convainc, on revient : jamais bloquant). Posé avant la convocation, il
## reste sur la table et le doyen dit ce qui manque ; la convocation partie, le vote a lieu tout seul (ticket #397).
func _check_table() -> void:
	if adopted or _since_vote < vote_again:
		return
	var quests := QuestEngine.current()
	if not vote_expected(quests):
		if waiting_for_convocation(quests) and _not_convened >= NOT_CONVENED_AGAIN \
				and project_on_table(Props.current()) != null:
			_not_convened = 0.0
			_say_not_convened()
		return
	var p := project_on_table(Props.current())
	if p != null:
		var r := hold_vote()
		if not r["adopte"]:
			p.sleeping = false
			p.apply_central_impulse(Vector3(randf_range(-0.6, 0.6), 1.6, 1.4) * p.mass)


## Le doyen (ou, absent, la secrétaire) rappelle qu'il manque la convocation.
func _say_not_convened() -> void:
	var village := get_tree().get_first_node_in_group("village") as Village if is_inside_tree() else null
	if village == null:
		return
	var who := "conseil_0"
	var speaker: PersonModel = village.npcs.get(who, null)
	if speaker == null or not speaker.visible:
		who = "secretaire"
		speaker = village.npcs.get(who, null)
	Log.info("conseil", "Projet sur la table, conseil pas convoqué : %s le rappelle" % who)
	if speaker != null:
		Dialogue.say_line(speaker, "conseil_pas_convoque", who, {}, Dialogue.SCENE, "vote")


## L'en-tête de bulle d'un conseiller : « Gérard Pinçon · doyen ».
func header_for(role: String) -> String:
	var m := member_for(role)
	return "%s · %s" % [m["nom"], m.get("fonction", "conseil municipal")] if not m.is_empty() else ""


## Chez tout le monde : l'étiquette « Pour / Hésite / Contre » au-dessus des conseillers proches du joueur local.
func _process(delta: float) -> void:
	_since_vote += delta
	_not_convened += delta
	_check += delta
	if _check >= 0.25 and is_multiplayer_authority():
		_check = 0.0
		_check_table()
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
			var o := intent(m)
			label.text = {"pour": "Pour", "hesite": "Hésite", "contre": "Contre"}[o]
			label.outline_modulate = {"pour": Color("3f8a4f"), "hesite": Color("6d5f4d"), "contre": Palette.RED}[o]


func bug_state() -> Dictionary:
	return {"jauges": gauges, "vote": last_vote, "adopte": adopted}
