class_name Stamps
extends Node3D
## Les coups de tampon (ticket #31), nœud « Tampons » (même chemin sur tous les ordinateurs).
## « On peut l'utiliser sur n'importe quoi, y compris un collègue » (docs/roles-et-mecaniques.md).
##
## Le joueur vise devant lui et demande à l'hôte (`request_stamp`) ; l'hôte vérifie qu'il tient un tampon, choisit le
## texte (« VU », le tampon dateur avec la date de l'éphéméride…) et envoie la marque à tous (`_rpc_mark`). La marque est
## collée à ce qu'on a tamponné et le suit : document, collègue (sur son personnage), PNJ, ou le décor.
## Le nombre de marques est plafonné : la plus ancienne s'efface. Sur un collègue, la marque reste 30 s.

signal stamped(stamper: int, target_kind: String, target_id: String)  ## pour les statistiques (ticket #32)

const MAX_MARKS := 40
const REACH := 0.9  ## portée du tampon devant soi
const INKS := {"vu": Color("c8372d"), "copie": Color("c8372d"), "recu": Color("2d55a5"), "dateur": Color("2d55a5"),
	"officiel": Color("2d55a5")}
const ASKEW := 0.18  ## au-delà (radians), un coup de tampon est « de travers » (ça compte quand même)

var players_root: Node
var marks: Array[StampMark] = []
var stamp_count := 0  ## coups de tampon reçus ici (tests)
var _until := {}  ## marque sur un personnage -> [jour, heure] où elle a été posée : elle s'efface le soir (#299)
var _check := 0.0


func _init() -> void:
	name = "Tampons"


func _ready() -> void:
	add_to_group("tampons")


static func current() -> Stamps:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group("tampons") as Stamps if tree != null else null


# ---------------------------------------------------------------- viser

## Ce que le joueur tamponnerait maintenant : {kind, id, pos, normal} (pos et normal dans le repère de la cible :
## pour un personnage, le repère de son corps, voir PersonModel.mark_anchor),
## ou {} s'il n'y a rien devant lui. kind : "objet", "joueur", "pnj" ou "decor".
func aim(player: Player) -> Dictionary:
	var space := player.get_world_3d().direct_space_state
	var from := player.global_position + Vector3.UP * 0.6
	var fwd := player.forward()
	var q := PhysicsRayQueryParameters3D.create(from, from + fwd * REACH, Prop.LAYER_WORLD | Prop.LAYER_PROPS)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():  # rien devant : on tamponne le sol (ou ce qui est posé dessus)
		var ahead := from + fwd * 0.55
		q = PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * 1.2, Prop.LAYER_WORLD | Prop.LAYER_PROPS)
		q.exclude = [player.get_rid()]
		hit = space.intersect_ray(q)
	if hit.is_empty():
		return {}
	return describe_hit(hit["collider"], hit["position"], hit["normal"])


## Traduit un point touché en cible : l'objet, le joueur ou le PNJ touché, sinon le décor.
func describe_hit(collider: Object, point: Vector3, normal: Vector3) -> Dictionary:
	var anchor: Node3D = self
	var kind := "decor"
	var id := ""
	if collider is Prop:
		kind = "objet"
		id = (collider as Prop).prop_id
		anchor = collider
	elif collider is Player:
		kind = "joueur"
		id = str((collider as Player).peer_id)
		anchor = (collider as Player).model.mark_anchor()
	else:
		var npc := _npc_near(point)
		if npc >= 0:
			kind = "pnj"
			id = str(npc)
			anchor = _village().all_npcs[npc].mark_anchor()
	var inv := anchor.global_transform.affine_inverse()
	return {"kind": kind, "id": id, "pos": inv * point, "normal": (inv.basis * normal).normalized()}


func _npc_near(point: Vector3) -> int:
	var v := _village()
	if v == null:
		return -1
	for i in v.all_npcs.size():
		var p := v.all_npcs[i].global_position
		if Vector2(point.x - p.x, point.z - p.z).length() < 0.4 and point.y < p.y + PersonModel.HEIGHT + 0.1:
			return i
	return -1


func _village() -> Village:
	return get_tree().get_first_node_in_group("village") as Village


# ---------------------------------------------------------------- réseau

## Le joueur local tamponne cette cible (voir `aim`).
func request_stamp(target: Dictionary) -> void:
	if target.is_empty():
		return
	if is_multiplayer_authority():
		stamp(multiplayer.get_unique_id(), target)
	else:
		_rpc_stamp.rpc_id(1, target["kind"], target["id"], target["pos"], target["normal"])


@rpc("any_peer", "call_remote", "reliable")
func _rpc_stamp(kind: String, id: String, pos: Vector3, normal: Vector3) -> void:
	if is_multiplayer_authority():
		stamp(multiplayer.get_remote_sender_id(), {"kind": kind, "id": id, "pos": pos, "normal": normal})


## Hôte : le joueur `peer` tamponne la cible, s'il a un tampon en main. Renvoie le texte tamponné (ou "").
func stamp(peer: int, target: Dictionary) -> String:
	var props := Props.current()
	var tool: Prop = props.carried_by(peer)["outil"] if props != null else null
	if tool == null or tool.kind != "tampon":
		return ""
	var date := "2026-03-14"
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	if state != null:
		date = state.date
	if (target["kind"] == "joueur" or target["kind"] == "pnj") and Mischief.value("tampon_copain", "sur", "") == "front":
		target = target.duplicate()  # un copain tamponné : sur le front, jusqu'au soir (les bêtises en chaîne, #299)
		target["pos"] = PersonModel.FOREHEAD
		target["normal"] = Vector3.BACK
	var text := StampMark.text_for(tool.stamp_kind, date)
	var ink: Color = INKS.get(tool.stamp_kind, Palette.STAMP_INK)
	var roll := randf_range(-0.25, 0.25)
	# l'hôte date la marque (elle s'efface le soir venu) : un client qui vient d'arriver n'a peut-être pas encore reçu la
	# date de la partie, et sa marque, datée du jour par défaut, s'effacerait dès que la vraie date arrive
	var born_hour := state.hour if state != null else 0.0
	_rpc_mark.rpc(peer, target["kind"], target["id"], target["pos"], target["normal"], text, ink, roll,
		Mischief.day_number(date), born_hour)
	if target["kind"] == "objet" and props != null:  # un document : le tampon remplit sa case, si c'est le bon (ticket #58)
		var doc := props.find(target["id"])
		if doc != null and doc.is_document():
			var box := Documents.stamp_box(doc.doc_type, doc.boxes, tool.stamp_kind)
			if box != "":
				doc.fill_box(box, "travers" if absf(roll) > ASKEW else "ok", peer, text)
	return text


## Sur tous les ordinateurs : la marque apparaît, le tamponneur fait le geste, le collègue tamponné s'énerve.
@rpc("authority", "call_local", "reliable")
func _rpc_mark(stamper: int, kind: String, id: String, pos: Vector3, normal: Vector3, text: String, ink: Color,
		roll: float, born_day := -1, born_hour := 0.0) -> void:
	var anchor := _anchor(kind, id)
	if anchor == null:
		return
	var m := StampMark.make(text, ink, roll)
	anchor.add_child(m)
	m.transform = Transform3D(StampMark.basis_on(normal), pos + normal.normalized() * 0.004)
	if (kind == "joueur" or kind == "pnj") and anchor is Node3D and anchor.name == "Tete":
		m.scale = Vector3.ONE * PersonModel.FOREHEAD_MARK
	marks.append(m)
	stamp_count += 1
	while marks.size() > MAX_MARKS:
		var old: StampMark = marks.pop_front()
		if is_instance_valid(old):
			old.queue_free()
	var who := _player(stamper)
	if who != null:
		who.model.stamp_gesture()
		if LittleScenes.current() != null:  # puis on appuie, on regarde la marque, on souffle sur l'encre (#332)
			LittleScenes.current().play("tamponner", {"tamponneur": who.model})
	_feel(m, ink, who, _player(int(id)) if kind == "joueur" else null)
	if kind == "joueur":
		var victim := _player(int(id))
		if victim != null:
			victim.stamped_by(stamper)
	if kind == "joueur" or kind == "pnj":  # elle reste jusqu'au soir (data/betises.json, « tampon_copain »)
		var state := _state()
		if born_day < 0:  # (appel direct, sans date de l'hôte : celle d'ici)
			born_day = Mischief.day_number(state.date) if state != null else 0
			born_hour = state.hour if state != null else 0.0
		_until[m] = [born_day, born_hour]  # (datée par l'hôte)
	Log.info("objets", "Joueur %d tamponne « %s » (%s %s)" % [stamper, text.replace("\n", " "), kind, id])
	stamped.emit(stamper, kind, id)


## « Clac » (ticket #252) : l'encre gicle, la marque s'imprime d'un petit bond ; le tamponneur sent le coup (secousse
## légère et micro-arrêt), le collègue tamponné aussi. Sur chaque ordinateur ; la secousse, seulement chez le concerné.
func _feel(mark: StampMark, ink: Color, stamper: Player, victim: Player) -> void:
	Feel.burst("encre", mark.global_position, ink)
	Audio.play("tamponner", mark.global_position)  # clac (#281)
	Feel.pop(mark, 1.35)
	if stamper != null and stamper.is_local():
		Feel.shake(Feel.SHAKE_LIGHT)
		Feel.hitstop(Feel.HITSTOP)
	elif victim != null and victim.is_local():
		Feel.shake(Feel.SHAKE_MEDIUM)


func _anchor(kind: String, id: String) -> Node3D:
	match kind:
		"objet":
			var props := Props.current()
			return props.find(id) if props != null else null
		"joueur":
			var p := _player(int(id))
			return p.model.forehead_anchor() if p != null else null
		"pnj":
			var v := _village()
			var i := int(id)
			return v.all_npcs[i].forehead_anchor() if v != null and i >= 0 and i < v.all_npcs.size() else null
	return self


func _state() -> GameState:
	return get_tree().get_first_node_in_group("etat_partie") as GameState if is_inside_tree() else null


## Le soir venu, les marques sur les personnages s'effacent, en douceur (ticket #299).
func _process(delta: float) -> void:
	_check -= delta
	if _check > 0.0 or _until.is_empty():
		return
	_check = 0.5
	var state := _state()
	if state == null:
		return
	var day := Mischief.day_number(state.date)
	var evening := float(Mischief.value("tampon_copain", "heure", 19.0))
	for m: Variant in _until.keys():
		var born: Array = _until[m]
		if not is_instance_valid(m):
			_until.erase(m)
		elif Mischief.mark_gone(int(born[0]), float(born[1]), day, state.hour, evening):
			_until.erase(m)
			fade(m as StampMark)


## La marque s'efface (elle rétrécit et pâlit), puis disparaît.
func fade(m: StampMark) -> void:
	marks.erase(m)
	var tw := m.create_tween()
	tw.tween_property(m, "scale", m.scale * 0.05, float(Mischief.value("tampon_copain", "efface", 0.6))) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.tween_callback(m.queue_free)


func _player(peer: int) -> Player:
	if players_root == null:
		return null
	return players_root.get_node_or_null(str(peer)) as Player


## Marques collées sur ce nœud ou l'un de ses enfants (tests) : un personnage compte les marques de son corps.
func marks_on(anchor: Node) -> int:
	var n := 0
	for m in marks:
		if is_instance_valid(m) and (m.get_parent() == anchor or anchor.is_ancestor_of(m)):
			n += 1
	return n
