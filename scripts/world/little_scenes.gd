class_name LittleScenes
extends Node3D
## Le moteur des petites scènes (ticket #332, docs/systemes/12-personnages-vivants.md). Présent sur tous les
## ordinateurs ; une scène part d'un événement déjà envoyé à tous par l'hôte (la remise d'un document, un document
## glissé dans une boîte, un coup de tampon) : chacun la joue chez lui, à partir du même instant, avec les mêmes
## données (LittleScene) : le déroulé est le même partout. Rien n'est bloqué : le jeu a déjà compté le geste, la
## scène le montre. Le joueur peut partir pendant ; partir ou tomber au mauvais moment a sa suite drôle.

const GROUP := "petites_scenes"
const FALL_TIME := 0.35  ## (sortie « tombe ») l'objet tombe…
const PICK_AT := 0.6  ## … l'habitant se penche…
const BACK_AT := 0.85  ## … le ramasse…
const GRUMBLE_AT := 1.0  ## … râle…
const EXIT_END := 1.9  ## … et le range
const SWALLOW_TIME := 0.25  ## (sortie « avale ») la boîte aspire la feuille
const RELEASE_TIME := 0.25  ## (sortie « aucune ») le corps revient

var runs: Array = []  ## les scènes en cours (voir play)
var history: Array = []  ## [[id, "jouee" ou "interrompue:<sortie>"], …] (tests, F3)


static func current() -> LittleScenes:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.get_first_node_in_group(GROUP) as LittleScenes if tree != null else null


func _init() -> void:
	name = "PetitesScenes"
	add_to_group(GROUP)


## Joue la scène `scene_id` sur cet ordinateur. `cast` : rôle -> PersonModel ; `look` : l'objet qui passe de main en
## main {kind, family} ({} : pas d'objet à montrer) ; `places` : lieu -> Transform3D (la fente d'une boîte…) ;
## `extra` : {cacher: Node3D (le vrai objet, caché le temps de la scène), boite: Node3D (la boîte qui saute)}.
## Renvoie la scène en cours ({} si elle n'a pas pu partir). Un rôle déjà pris par une scène en cours la termine.
func play(scene_id: String, cast: Dictionary, look := {}, places := {}, extra := {}) -> Dictionary:
	var scene := LittleScene.load_scene(scene_id)
	if scene == null:
		return {}
	for role: String in scene.roles():
		if not cast.has(role) or not is_instance_valid(cast[role]):
			Log.warn("personnages", "Petite scène %s : il manque « %s »" % [scene_id, role])
			return {}
	for r: Dictionary in runs.duplicate():  # un même corps ne joue qu'une scène à la fois
		for m: Variant in cast.values():
			if r["cast"].values().has(m):
				_finish(r)
				break
	var run := {"scene": scene, "t": -0.0001, "cast": cast, "places": places, "extra": extra, "exit": "", "exit_t": 0.0,
		"object": null, "held": [], "said": false}
	if not look.is_empty():
		var obj := PropModels.build(str(look.get("kind", "chemise")), str(look.get("family", PropModels.DEFAULT_FAMILY)))
		obj.name = "Objet_" + scene_id
		add_child(obj)
		run["object"] = obj
	var hidden: Node3D = extra.get("cacher", null)
	if hidden != null and is_instance_valid(hidden):
		hidden.visible = false
	for role: String in scene.roles():  # un habitant s'arrête et se tourne vers le joueur (son occupation attend)
		var m: PersonModel = cast[role]
		if str(scene.data["roles"][role]) == "habitant" and not Schedules.held.has(m):
			var other := _first_player(run)
			if other != null:
				Schedules.hold(m, other)
				run["held"].append(m)
	runs.append(run)
	_step(run, 0.0)
	Log.info("personnages", "Petite scène « %s » (%.1f s)" % [scene_id, scene.total])
	return run


func _process(delta: float) -> void:
	for r: Dictionary in runs.duplicate():
		_step(r, delta)


## Avance une scène de `delta` secondes (appelé chaque image ; les tests l'appellent directement).
func _step(run: Dictionary, delta: float) -> void:
	var scene: LittleScene = run["scene"]
	var t0 := float(run["t"])
	var t := t0 + delta
	run["t"] = t
	if run["exit"] != "":
		_play_exit(run, delta)
		return
	for s: Dictionary in scene.events_between(t0, t):
		_event(run, s)
	var w := scene.weight_at(t)
	for role: String in scene.roles():
		var m: PersonModel = run["cast"][role]
		if not is_instance_valid(m):
			continue
		m.scene_pose = scene.pose_at(role, t)
		m.scene_weight = w
		m.scene_time = t
	_place_object(run, scene.holder_at(t), scene.object_scale(t))
	if scene.fragile_at(t) and _broken(run):
		_interrupt(run)
	elif t >= scene.total:
		history.append([scene.id, "jouee"])
		_finish(run)


## Le début d'une étape : son son, les visages, la boîte qui saute.
func _event(run: Dictionary, s: Dictionary) -> void:
	var scene: LittleScene = run["scene"]
	if s.has("son"):
		var who: Variant = run["cast"].get(str(s.get("son_a", scene.roles()[0])), null)
		Audio.play(str(s["son"]), (who as Node3D).global_position if who != null else global_position)
	for role: String in (s.get("visages", {}) as Dictionary):
		var m: PersonModel = run["cast"].get(role, null)
		if m != null and is_instance_valid(m):
			m.face_react(str(s["visages"][role]))
	if s.has("effet"):  # des cœurs au-dessus de la tête de l'habitant content (ticket #252)
		var e: Dictionary = s["effet"]
		var m2: PersonModel = run["cast"].get(str(e.get("role", "")), null)
		if m2 != null and is_instance_valid(m2):
			var at := m2.right_hand().origin if bool(e.get("main", false)) \
				else m2.global_position + Vector3.UP * (PersonModel.HEIGHT + 0.1)
			Feel.burst(str(e["burst"]), at, Color(0, 0, 0, 0), float(e.get("retard", 0.25)))
	if str(s.get("boite", "")) == "saute":
		_box_jump(run, 1.2)


func _box_jump(run: Dictionary, amount: float) -> void:
	var box: Variant = run["extra"].get("boite", null)
	if is_instance_valid(box):
		Feel.pop(box as Node3D, amount)
	var at: Variant = run["places"].get("fente", null)
	if at != null:
		Feel.burst("papier", (at as Transform3D).origin + Vector3.UP * 0.05, Color(0, 0, 0, 0), 0.2)


## Où est l'objet : dans une main, entre deux mains, dans la fente ; il suit les corps à chaque image.
func _place_object(run: Dictionary, holder: Dictionary, size: float) -> void:
	var obj: Node3D = run["object"]
	if obj == null or holder.is_empty():
		return
	var a := _spot_transform(run, holder["de"])
	var b := _spot_transform(run, holder["a"])
	var k := float(holder["k"])
	obj.global_transform = Transform3D(a.basis.slerp(b.basis, k), a.origin.lerp(b.origin, k))
	obj.scale = Vector3.ONE * maxf(size, 0.001)


## Le repère d'une main d'un rôle (« droite », « gauche », « deux » : entre les deux mains) ou d'un lieu.
func _spot_transform(run: Dictionary, spot: Dictionary) -> Transform3D:
	var role := str(spot["role"])
	if run["places"].has(role):
		return run["places"][role]
	var m: PersonModel = run["cast"].get(role, null)
	if m == null or not is_instance_valid(m):
		return Transform3D.IDENTITY
	var r := m.right_hand().origin
	var l := m.left_hand().origin
	var at := r
	match str(spot.get("main", "droite")):
		"gauche":
			at = l
		"deux":
			at = (r + l) * 0.5
	var yaw := Basis(Vector3.UP, m.global_rotation.y)
	return Transform3D(yaw * Basis(Vector3.RIGHT, -0.35), at)  # la feuille tenue devant soi, un peu inclinée


## L'objet est-il en train de passer de main en main alors que le joueur est parti ou tombé ?
func _broken(run: Dictionary) -> bool:
	var scene: LittleScene = run["scene"]
	var out := scene.interruption()
	if str(out.get("sortie", "aucune")) == "aucune":
		return false
	var p := _first_player(run)
	if p == null:
		return true
	if p.is_tumbling():
		return true
	var max_d := float(out.get("distance", 2.0))
	for role: String in scene.roles():
		var m: PersonModel = run["cast"][role]
		if m != p and is_instance_valid(m) and _flat(m.global_position).distance_to(_flat(p.global_position)) > max_d:
			return true
	var spot: Variant = run["places"].get("fente", null)
	return spot != null and _flat((spot as Transform3D).origin).distance_to(_flat(p.global_position)) > max_d


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _first_player(run: Dictionary) -> PersonModel:
	var scene: LittleScene = run["scene"]
	for role: String in scene.roles():
		if str(scene.data["roles"][role]) == "joueur":
			return run["cast"][role]
	return null


func _first_resident(run: Dictionary) -> PersonModel:
	var scene: LittleScene = run["scene"]
	for role: String in scene.roles():
		if str(scene.data["roles"][role]) == "habitant":
			return run["cast"][role]
	return null


## La scène est interrompue : sa sortie drôle commence (data : « interruption »).
func _interrupt(run: Dictionary) -> void:
	var scene: LittleScene = run["scene"]
	run["exit"] = str(scene.interruption().get("sortie", "aucune"))
	run["exit_t"] = 0.0
	var obj: Node3D = run["object"]
	run["exit_from"] = obj.global_transform if obj != null else Transform3D.IDENTITY
	var p := _first_player(run)
	if p != null:  # le joueur reprend son corps tout de suite
		p.scene_weight = 0.0
		p.scene_pose = {}
	Log.info("personnages", "Petite scène « %s » interrompue : %s" % [scene.id, run["exit"]])


## La sortie drôle, image par image.
func _play_exit(run: Dictionary, delta: float) -> void:
	var scene: LittleScene = run["scene"]
	var t0 := float(run["exit_t"])
	var t := t0 + delta
	run["exit_t"] = t
	var obj: Node3D = run["object"]
	var from: Transform3D = run["exit_from"]
	match str(run["exit"]):
		"tombe":  # l'objet tombe, l'habitant se penche, le ramasse en râlant et le range
			var npc := _first_resident(run)
			if npc == null:
				_end_interrupted(run)
				return
			var fade := 1.0 - smoothstep(0.0, 0.25, t)  # ses bras lâchent la pose d'accueil
			npc.scene_weight = minf(npc.scene_weight, fade)
			var ground := Transform3D(Basis(Vector3.UP, from.basis.get_euler().y),
				Vector3(from.origin.x, npc.global_position.y + 0.02, from.origin.z))
			if obj != null:
				if t < FALL_TIME:  # elle tombe (de plus en plus vite) et se met à plat
					var k := t / FALL_TIME
					obj.global_transform = Transform3D(from.basis.slerp(ground.basis, k), from.origin.lerp(ground.origin, k * k))
				elif t < BACK_AT:
					obj.global_transform = ground
				else:
					var k2 := smoothstep(BACK_AT, BACK_AT + 0.3, t)
					var hand := _spot_transform(run, {"role": _role_of(run, npc), "main": "droite"})
					obj.global_transform = Transform3D(ground.basis.slerp(hand.basis, k2), ground.origin.lerp(hand.origin, k2))
					obj.scale = Vector3.ONE * maxf(1.0 - smoothstep(EXIT_END - 0.3, EXIT_END, t), 0.001)
			if t0 < FALL_TIME and t >= FALL_TIME:
				Audio.play("poser", ground.origin)
				Feel.burst("papier", ground.origin + Vector3.UP * 0.05, Color(0, 0, 0, 0), 0.2)
			if t0 < PICK_AT and t >= PICK_AT:
				npc.play_gesture("pencher")
				npc.face_react(str(scene.interruption().get("visage", "rale")))
			if t0 < GRUMBLE_AT and t >= GRUMBLE_AT and scene.interruption().has("replique"):
				Dialogue.say_line_local(npc, str(scene.interruption()["replique"]))
			if t >= EXIT_END:
				_end_interrupted(run)
		"avale":  # la boîte aspire la feuille toute seule, d'un coup, et en saute de contentement
			var inside: Variant = run["places"].get("dedans", null)
			if obj != null and inside != null:
				var k := smoothstep(0.0, SWALLOW_TIME, t)
				var to: Transform3D = inside
				obj.global_transform = Transform3D(from.basis.slerp(to.basis, k), from.origin.lerp(to.origin, k * k))
				obj.scale = Vector3.ONE * maxf(1.0 - k, 0.001)
			if t0 < SWALLOW_TIME and t >= SWALLOW_TIME:
				_box_jump(run, 1.6)
				Audio.play("glisser", (inside as Transform3D).origin if inside != null else global_position)
			if t >= SWALLOW_TIME + 0.2:
				_end_interrupted(run)
		_:  # rien de drôle à faire : le corps revient en douceur
			for m: Variant in run["cast"].values():
				if is_instance_valid(m):
					(m as PersonModel).scene_weight = maxf(0.0, (m as PersonModel).scene_weight - delta / RELEASE_TIME)
			if t >= RELEASE_TIME:
				_end_interrupted(run)


func _role_of(run: Dictionary, m: PersonModel) -> String:
	for role: String in run["cast"]:
		if run["cast"][role] == m:
			return role
	return ""


func _end_interrupted(run: Dictionary) -> void:
	history.append([(run["scene"] as LittleScene).id, "interrompue:" + str(run["exit"])])
	_finish(run)


## La scène est finie : chacun reprend son corps et sa journée, l'objet de la scène s'en va (il est déjà rangé).
func _finish(run: Dictionary) -> void:
	runs.erase(run)
	for m: Variant in run["cast"].values():
		if is_instance_valid(m):
			(m as PersonModel).scene_weight = 0.0
			(m as PersonModel).scene_pose = {}
	for m: PersonModel in run["held"]:
		if is_instance_valid(m):
			Schedules.release(m)
	var obj: Variant = run["object"]  # (Variant : un objet déjà libéré ne s'assigne pas à une variable typée)
	if is_instance_valid(obj):
		(obj as Node3D).queue_free()
	var hidden: Variant = run["extra"].get("cacher", null)
	if is_instance_valid(hidden):
		(hidden as Node3D).visible = true  # (d'habitude parti avant : la boîte l'a déjà avalé pour de bon)


## Une scène en cours pour ce corps ? (La caméra se rapproche, F3.)
func playing_for(m: PersonModel) -> bool:
	for r: Dictionary in runs:
		if r["cast"].values().has(m):
			return true
	return false


func describe() -> String:
	var names := []
	for r: Dictionary in runs:
		names.append("%s %.1f s" % [(r["scene"] as LittleScene).id, float(r["t"])])
	return ", ".join(names) if not names.is_empty() else "aucune"
