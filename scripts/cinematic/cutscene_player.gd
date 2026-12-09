class_name CutscenePlayer
extends Node3D
## Le lecteur de cinématiques (ticket #262, docs/systemes/08-mise-en-scene.md) : il lit un fichier de
## data/cinematiques/ (voir CutsceneData) et joue ses plans l'un après l'autre : la caméra (plans fixes, mouvements,
## travellings, caméra à l'épaule), les acteurs (CutsceneCast), les répliques en sous-titres avec le nom de qui parle,
## les sons, les cartons (TitleCard), les fondus. Bandes noires pendant la cinématique ; l'interface du jeu est cachée
## par celui qui la lance (main.gd).
##
## Jouée localement sur chaque ordinateur, d'après le temps de la cinématique (`advance`) : on peut sauter en avant
## (passer, `--cinematique-depuis`) et retrouver exactement la même scène. Passer : maintenir Échap (ou B) 1 s ; avec
## un régisseur (Cutscenes), quand tous les joueurs l'ont fait. La première fois, pas avant la première reprise.
## À la fin, la caméra rejoint en douceur celle du jeu et le signal `finished` rend la main.

signal finished

const SKIP_HOLD := 1.0  ## secondes d'Échap maintenu pour demander à passer
const DIP_OUT := 0.3  ## (passer) fondu au noir…
const DIP_IN := 0.5  ## … puis retour à l'image
const HANDOFF_TIME := 1.1  ## la caméra rejoint celle du jeu
const LAYER := 25  ## au-dessus de l'interface du jeu (10 à 20) ; sous l'écran de dialogue (30)
const FIRST_TIME_TEXT := "Première fois : on regarde l'histoire"
const WAITING_TEXT := "En attente des autres"
const SETTINGS := "user://reglages.cfg"

var id := ""
var data: Dictionary = {}
var timeline: Dictionary = {}
var cast: CutsceneCast
var camera: Camera3D
var t := 0.0  ## temps de la cinématique (secondes)
var speed := 1.0  ## (tests, partie scriptée) tout va plus vite
var first_time := false  ## pas de passage avant la première reprise
var director: Cutscenes  ## le régisseur réseau (null : on passe seul)
var ambiance: Ambiance
var done := false
var step := ""  ## le plan en cours (tests, captures), « rendu » pendant le retour au jeu, « fin »

var bars: CinemaBars
var subtitles: Subtitles
var card: TitleCard
var prompt: SkipPrompt
var veil: ColorRect
var _layer: CanvasLayer
var _next_event := 0
var _shot := -1
var _hold := 0.0
var _voted := false
var _veil := {"from": 0.0, "to": 0.0, "start": 0.0, "length": 0.0, "from_color": Color.BLACK, "to_color": Color.BLACK}
var _line := {}  ## la réplique affichée {speaker, text, start, end}
var _card := {}  ## le carton affiché {start, length}
var _dip := -1.0  ## (passer) temps écoulé dans le fondu au noir, -1 : pas de fondu
var _dip_target := 0.0
var _seeking_to := 0.0  ## (sauter) la cible : un carton déjà fini à cet instant ne s'affiche pas
var _handoff := -1.0  ## temps écoulé dans le retour à la caméra du jeu, -1 : pas encore
var _handoff_from: Transform3D
var _handoff_fov := 50.0
var _previous_camera: Camera3D
var _ambient: AudioStreamPlayer
var _names: Dictionary = {}  ## acteur -> nom de l'habitant qu'il joue
var _roles: Dictionary = {}  ## acteur -> rôle (le nom du joueur qui l'a dans les sous-titres)
var _walk := {}  ## les joueurs qui sortent sur le perron {player, to}
var _replay := {}  ## l'accéléré du chantier en cours : {phase, start, length} (ticket #290)
var _cutaway_before := -1  ## la vue en coupe de la mairie avant la cinématique (-1 : pas touchée)


func _init() -> void:
	name = "Cinematique"


## Charge une cinématique par son identifiant (data/cinematiques/<id>.json) ou ses données.
func load_cutscene(source: Variant) -> bool:
	data = source if source is Dictionary else CutsceneData.read(str(source))
	if data.is_empty():
		return false
	id = str(data.get("id", source if source is String else ""))
	timeline = CutsceneData.compile(data)
	cast = CutsceneCast.new()
	add_child(cast)
	cast.build(data.get("acteurs", []))
	cast.hide_stand_ins()
	for a: Dictionary in data.get("acteurs", []):
		if a.has("role"):
			_roles[str(a["id"])] = str(a["role"])
		elif a.has("pnj"):  # l'habitant joué : son nom sous ses répliques (une réplique sans personnage, ticket #291)
			_names[str(a["id"])] = str(Residents.by_npc(str(a["pnj"])).get("nom", ""))
	return true


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "Camera"
	camera.fov = 50.0
	add_child(camera)
	_build_overlay()


## Lance la cinématique. `from` : commencer à ce plan, ou au plan de cette réplique (captures).
func play(amb: Ambiance = null, from := "") -> void:
	ambiance = amb
	_previous_camera = get_viewport().get_camera_3d()
	camera.current = true
	if Dialogue.current() != null:  # le village se tait : on n'entend que la cinématique (ticket #218)
		Dialogue.clear()
		Dialogue.current().muted = true
	for p in get_tree().get_nodes_in_group("player"):  # les joueurs apparaissent plus tard (sur le perron)
		(p as Node3D).visible = false
	if director != null and not director.skip_decided.is_connected(skip):
		director.skip_decided.connect(skip)
	bars.set_shown(true, from != "")
	Log.info("cinematique", "Cinématique « %s » (%.0f s)" % [id, total_length()])
	var start := shot_start(from) if from != "" else 0.0
	if start > 0.0:
		_seek(start)
	advance(0.0)


func total_length() -> float:
	return float(timeline.get("length", 0.0))


## Le début d'un plan (par son identifiant, ou celui d'une réplique qu'il contient) ; 0 s'il n'existe pas.
func shot_start(shot_or_line: String) -> float:
	for s: Dictionary in timeline.get("shots", []):
		if s["id"] == shot_or_line:
			return float(s["start"])
	for e: Dictionary in timeline.get("events", []):
		if str(e.get("replique", "")) == shot_or_line:
			return float(timeline["shots"][int(e["shot"])]["start"])
	return 0.0


## A-t-elle ce plan (ou cette réplique) ?
func has_shot(shot_or_line: String) -> bool:
	return (timeline.get("shots", []) as Array).any(func(s: Dictionary) -> bool: return s["id"] == shot_or_line) \
		or (timeline.get("events", []) as Array).any(func(e: Dictionary) -> bool:
			return str(e.get("replique", "")) == shot_or_line)


## L'indice du plan à l'instant t.
func shot_at(time: float) -> int:
	var shots: Array = timeline.get("shots", [])
	for i in shots.size():
		if time < float(shots[i]["start"]) + float(shots[i]["length"]):
			return i
	return shots.size() - 1


func current_shot_id() -> String:
	return str(timeline["shots"][_shot]["id"]) if _shot >= 0 else ""


## Peut-on demander à passer en ce moment ?
func can_skip() -> bool:
	if done or _handoff >= 0.0 or _dip >= 0.0:
		return false
	return not first_time or _shot >= first_reprise()


func first_reprise() -> int:
	var shots: Array = timeline.get("shots", [])
	for i in shots.size():
		if shots[i]["reprise"]:
			return i
	return shots.size()


## Passe : fondu au noir, saut à la reprise suivante (ou à la fin), retour à l'image.
func skip() -> void:
	if done or _handoff >= 0.0 or _dip >= 0.0:
		return
	_voted = false
	_hold = 0.0
	_dip_target = total_length()
	var shots: Array = timeline["shots"]
	for i in range(_shot + 1, shots.size()):
		if shots[i]["reprise"]:
			_dip_target = float(shots[i]["start"])
			break
	_dip = 0.0
	Log.info("cinematique", "Passée (vers %.1f s)" % _dip_target)


# ---------------------------------------------------------------- le temps

func _process(delta: float) -> void:
	if done:
		return
	_skip_input(delta)
	advance(delta * speed)


## Avance la cinématique de `dt` secondes (de son temps).
func advance(dt: float) -> void:
	if done:
		return
	if _dip >= 0.0:  # passer : le noir, le saut, le retour
		var before := _dip
		_dip += dt
		if before < DIP_OUT and _dip >= DIP_OUT:
			_seek(_dip_target)
		if _dip >= DIP_OUT + DIP_IN:
			_dip = -1.0
		_update_overlay()
		_update_camera()
		return
	if _handoff >= 0.0:
		_handoff += dt
		_update_handoff()
		_update_overlay()
		return
	t += dt
	_fire_until(t, false)
	_update_replay()
	cast.update(t)
	_update_walk()
	_shot = shot_at(t)
	if _shot >= 0:
		step = current_shot_id()
	_update_camera()
	_update_overlay()
	if t >= total_length():
		_start_handoff()


## Saute à l'instant `target` : les évènements d'avant se font sans bruit (pas de sons, de sous-titres ni de
## cartons), les déplacements arrivent où ils devaient arriver.
func _seek(target: float) -> void:
	_seeking_to = target
	_fire_until(target, true, true)
	t = target
	_update_replay()
	cast.update(t)
	_shot = shot_at(t)
	step = current_shot_id()
	if not _line.is_empty():
		_lips(_line, INF)  # (passer : la bouche se tait)
	_line = {}
	subtitles.show_line("", "")
	if not _card.is_empty() and float(_card["start"]) + float(_card["length"]) <= t:
		_card = {}
		card.hide_card()
	_update_camera()


func _fire_until(until: float, silent: bool, strict := false) -> void:
	var events: Array = timeline.get("events", [])
	while _next_event < events.size():
		var e: Dictionary = events[_next_event]
		var at := float(e["time"])
		if at > until or (strict and at >= until):
			break
		_next_event += 1
		cast.update(at)
		_fire(e, at, silent)


# ---------------------------------------------------------------- les évènements

func _fire(e: Dictionary, at: float, silent: bool) -> void:
	if e.has("replique"):
		if not silent:
			var text := CutsceneData.event_text(e)
			_line = {"speaker": speaker_name(str(e.get("acteur", "")), str(e["replique"])), "text": text,
				"start": at, "end": at + CutsceneData.reading_time(text), "actor": str(e.get("acteur", ""))}
			subtitles.show_line(str(_line["speaker"]), text)
			Log.info("cinematique", "%s : %s" % [_line["speaker"], text])
		return
	if e.has("klaxon"):
		if not silent:
			cast.honk(e["klaxon"], str(e.get("texte", "")), str(e.get("son", "")), randf_range(0.95, 1.05))
		return
	if e.has("carton"):
		var length := float(e.get("duree", 3.0))
		if silent and at + length <= _seeking_to:
			return
		_card = {"start": at, "length": length}
		card.show_card(str(e["carton"]), str(e.get("texte", "")), _format(str(e.get("sous_titre", "")), e),
			_credits(e) if bool(e.get("generique", false)) else [], length)
		return
	if e.has("son"):
		if not silent:
			_play_sound(str(e["son"]), str(e.get("acteur", "")))
		return
	if e.has("ambiance"):
		_set_ambient(str(e["ambiance"]))
		return
	if e.has("voile"):
		var now := _veil_state(at)
		_veil = {"from": float(e.get("de", now["alpha"])), "to": float(e["voile"]), "start": at,
			"length": float(e.get("duree", 0.0)), "from_color": now["color"],
			"to_color": Color(str(e["couleur"])) if e.has("couleur") else now["color"]}
		return
	if e.has("brouillard"):
		if ambiance != null:
			ambiance.extra_fog = float(e["brouillard"])
		return
	if e.has("coupe"):
		_set_cutaway(bool(e["coupe"]))
		return
	if e.has("mains"):  # (remplacé par CouncilCutscene avant de jouer)
		return
	if e.has("photo"):  # la photo souvenir du bilan (ticket #292) : l'écran tel qu'il est, à la fin de l'image
		if not silent:
			_take_photo()
		return
	if e.has("confettis"):  # une pluie de confettis (l'inauguration, ticket #291)
		if not silent:
			_confetti(CutsceneData.vec(e["confettis"]), int(e.get("nombre", 160)))
		return
	if e.has("chantier"):  # l'accéléré : la phase finie se refait sous nos yeux, puis le carrefour d'aujourd'hui
		var ch := Chantier.current()
		if str(e["chantier"]) == "ruban" and ch != null:  # le rond-point fini, ruban encore tendu (on le coupe après)
			_replay = {}
			ch.show_ribbon()
		elif str(e["chantier"]) == "rejouer":
			_replay = {"phase": str(e.get("phase", "")), "start": at, "length": maxf(float(e.get("duree", 2.0)), 0.01)}
			_update_replay()
		elif ch != null:
			_replay = {}
			ch.show_live()
		return
	if e.has("joueurs"):
		_players_out(CutsceneData.vec(e["joueurs"]), float(e.get("marche", 1.5)), silent)
		return
	var who: Variant = e.get("acteurs", e.get("acteur", ""))
	if e.has("visible"):
		cast.set_shown(who, bool(e["visible"]))
	if e.has("avancer"):
		var d := float(e["avancer"])
		var length := float(e["duree"]) if e.has("duree") else absf(d) / maxf(float(e.get("vitesse", 1.0)), 0.01)
		cast.advance(who, d, at, length, str(e.get("courbe", "lineaire")))
	if e.has("aller"):
		cast.go_to(who, CutsceneData.vec(e["aller"]), at, float(e.get("duree", 1.0)), str(e.get("courbe", "douce")),
			bool(e.get("tourner", false)))
	if e.has("regarder"):
		cast.look(who, str(e["regarder"]), at)
	if e.has("expression"):
		cast.set_expression(who, str(e["expression"]))
	if e.has("geste") and not silent:
		cast.gesture(who, str(e["geste"]))
	if e.has("emote") and not silent:
		cast.emote(who, str(e["emote"]))


## Le nom affiché sous un sous-titre : le prénom du joueur qui a ce rôle, sinon le nom du personnage.
func speaker_name(actor_id: String, line_id: String) -> String:
	var role := str(_roles.get(actor_id, ""))
	var r := Roster.current()
	if role != "" and r != null:
		for k: String in r.members:
			var m: Dictionary = r.members[k]
			if str(m.get("role", "")) == role and str(m.get("prenom", "")) != "":
				return str(m["prenom"])
	var n := CutsceneData.character_name(CutsceneData.line_character(line_id))
	if n == "" and str(_names.get(actor_id, "")) != "":
		n = str(_names[actor_id])
	return n if n != "" else actor_id.capitalize()


## Le générique : chaque joueur (dans l'ordre des places), son prénom et ses rôles.
func _credits(e: Dictionary) -> Array:
	var titles: Dictionary = e.get("roles", {})
	var r := Roster.current()
	var out := []
	if r == null:
		return out
	var keys: Array = r.members.keys()
	keys.sort_custom(func(a: String, b: String) -> bool:
		return int(r.members[a].get("place", 0)) < int(r.members[b].get("place", 0)))
	for k: String in keys:
		var names := []
		for role: String in r.roles_of(int(k)):
			names.append(str(titles.get(role, role)))
		var role := ""
		if names.size() > 1:
			role = ", ".join(names.slice(0, -1)) + " et " + str(names[-1])
		elif names.size() == 1:
			role = str(names[0])
		out.append({"name": str(r.members[k].get("prenom", "")), "role": role})
	return out


## Les {clés} d'un texte : {date} (la date de l'évènement, décalée à la date réelle de la partie ; « avant_jours » : tant
## de jours avant le jour de jeu, pour que « six semaines plus tard » tombe juste).
func _format(text: String, e: Dictionary) -> String:
	if text.contains("{date}"):
		var d := str(e.get("date", ""))
		var state := get_tree().get_first_node_in_group("etat_partie") as GameState
		if state != null and e.has("avant_jours"):  # tant de jours avant le jour de jeu (« six semaines plus tard »)
			d = GameState.shift_date(state.date, -int(e["avant_jours"]))
		elif state != null:
			d = state.story_date(d)
		var long := GameState.long_date(d)
		text = text.replace("{date}", long.left(1).to_upper() + long.substr(1))
	if text.contains("{budget}"):  # le budget communal (la recette de la fête, ticket #289)
		var state := get_tree().get_first_node_in_group("etat_partie") as GameState
		text = text.replace("{budget}", GameState.format_euros(state.budget if state != null else 0))
	return text


func _play_sound(sound: String, actor_id: String) -> void:
	var s := Sounds.named(sound)
	if s == null:
		return
	var a := cast.actor(actor_id) if actor_id != "" else null
	if a != null:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = s
		add_child(p3)
		p3.global_position = a.global_position + Vector3.UP
		p3.play()
		p3.finished.connect(p3.queue_free)
	else:
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -4.0
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)


func _set_ambient(sound: String) -> void:
	if _ambient == null:
		_ambient = AudioStreamPlayer.new()
		_ambient.name = "Ambiance"
		_ambient.volume_db = -14.0
		add_child(_ambient)
	if sound == "":
		_ambient.stop()
		return
	_ambient.stream = Sounds.named(sound)
	_ambient.play()


## Les joueurs sortent de la mairie : chacun place le sien (il fait autorité sur son personnage) à sa place, le long
## de la porte, et le fait marcher de `walk` mètres vers la place ; les autres arrivent par le réseau.
func _players_out(at: Vector3, walk: float, silent: bool) -> void:
	for n in get_tree().get_nodes_in_group("player"):
		var p := n as Player
		if p == null:
			continue
		p.visible = true
		if not p.is_local():
			continue
		var start := Vector3(at.x + Slots.spawn_position(p.slot).x, at.y, at.z)
		var to := start + Vector3(0, 0, walk)
		p.global_position = to if silent else start
		p.model.rotation.y = 0.0  # face à la place (un personnage regarde vers +z)
		if not silent:
			_walk = {"player": p, "to": to}


func _update_walk() -> void:
	if _walk.is_empty():
		return
	var p: Player = _walk["player"]
	if not is_instance_valid(p):
		_walk = {}
		return
	var to: Vector3 = _walk["to"]
	if p.global_position.z < to.z - 0.05:
		var yaw: float = p.camera_rig.yaw if p.camera_rig != null else 0.0
		var dir := Vector3(0, 0, 1)  # vers la place : le contraire de « avancer » quand la caméra regarde la mairie
		var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		p.frozen = false  # (le temps de sortir : forcé, les touches ne comptent pas)
		p.forced_input = Vector2(dir.dot(right), dir.dot(forward)) * 0.55
	else:
		p.forced_input = Vector2.ZERO
		p.frozen = true
		_walk = {}


# ---------------------------------------------------------------- la caméra

func _update_camera() -> void:
	if _shot < 0 or timeline.get("shots", []).is_empty():
		return
	var s: Dictionary = timeline["shots"][_shot]
	var cam: Dictionary = s["camera"]
	var k := clampf((t - float(s["start"])) / maxf(float(s["length"]), 0.001), 0.0, 1.0)
	var pos: Vector3
	var aim: Vector3
	var fov: float
	if cam.has("de"):
		var e := CutsceneData.ease(str(cam.get("courbe", "douce")), k)
		var a: Dictionary = cam["de"]
		var b: Dictionary = cam["a"]
		pos = _point(a["position"]).lerp(_point(b["position"]), e)
		aim = _point(a["vise"]).lerp(_point(b["vise"]), e)
		fov = lerpf(float(a.get("fov", cam.get("fov", 50.0))), float(b.get("fov", cam.get("fov", 50.0))), e)
	else:
		pos = _point(cam["position"])
		aim = _point(cam["vise"])
		fov = float(cam.get("fov", 50.0))
	var sway := float(cam.get("respire", 0.0))
	if sway > 0.0:  # la caméra à l'épaule : une dérive lente, jamais deux fois la même
		pos += Vector3(sin(t * 0.9) + 0.5 * sin(t * 2.3 + 1.0), 0.6 * sin(t * 1.3 + 2.0), 0.4 * sin(t * 0.7 + 4.0)) * sway
		aim += Vector3(sin(t * 0.6 + 3.0), 0.5 * sin(t * 1.1), 0.0) * sway * 0.6
	camera.fov = fov
	if pos.distance_to(aim) > 0.01:
		camera.look_at_from_position(pos, aim)


## Un point : [x, y, z], ou {"acteur", "decalage"} (là où est l'acteur en ce moment).
func _point(v: Variant) -> Vector3:
	if v is Dictionary:
		var a := cast.actor(str((v as Dictionary).get("acteur", "")))
		var off := CutsceneData.vec((v as Dictionary).get("decalage"))
		return (a.global_position if a != null and a.is_inside_tree() else Vector3.ZERO) + off
	return CutsceneData.vec(v)


## La fin : les bandes sortent, la caméra rejoint en douceur celle du jeu.
func _start_handoff() -> void:
	_handoff = 0.0
	step = "rendu"
	_handoff_from = camera.global_transform
	_handoff_fov = camera.fov
	bars.set_shown(false)
	subtitles.show_line("", "")
	if _ambient != null:
		_ambient.stop()
	_update_handoff()


func _update_handoff() -> void:
	var target := _previous_camera if _previous_camera != null and is_instance_valid(_previous_camera) else null
	var k := clampf(_handoff / HANDOFF_TIME, 0.0, 1.0)
	if target != null:
		var e := CutsceneData.ease("douce", k)
		camera.global_transform = _handoff_from.interpolate_with(target.global_transform, e)
		camera.fov = lerpf(_handoff_fov, target.fov, e)
	if k >= 1.0:
		finish()


## Fin (ou passée jusqu'au bout) : on rend la caméra, le brouillard, les joueurs ; on range tout.
func _take_photo() -> void:
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	img.resize(560, roundi(560.0 * img.get_height() / maxf(img.get_width(), 1.0)), Image.INTERPOLATE_BILINEAR)
	ReportView.photo = ImageTexture.create_from_image(img)
	Log.info("cinematique", "Photo souvenir prise")


## Des confettis aux couleurs du village qui jaillissent puis retombent en voletant (une fois).
func _confetti(at: Vector3, amount: int) -> void:
	var c := CPUParticles3D.new()
	c.name = "Confettis"
	var paper := QuadMesh.new()
	paper.size = Vector2(0.05, 0.035)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paper.material = mat
	c.mesh = paper
	c.amount = maxi(amount, 1)
	c.lifetime = 3.2
	c.one_shot = true
	c.explosiveness = 0.85
	c.direction = Vector3.UP
	c.spread = 55.0
	c.initial_velocity_min = 2.2
	c.initial_velocity_max = 4.0
	c.gravity = Vector3(0, -2.4, 0)
	c.damping_min = 1.2
	c.damping_max = 2.0
	c.angular_velocity_min = -360.0
	c.angular_velocity_max = 360.0
	c.particle_flag_rotate_y = true
	var colors := Gradient.new()
	colors.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	colors.colors = PackedColorArray([Palette.ORANGE, Color("d9483b"), Color("f2c14e"), Color("4f8fc0"), Color("6aa84f")])
	c.color_initial_ramp = colors
	c.position = at
	add_child(c)
	c.emitting = true


## L'accéléré : les emplacements de la phase se font un à un, à intervalles réguliers, sur sa durée.
func _update_replay() -> void:
	var ch := Chantier.current()
	if _replay.is_empty() or ch == null:
		return
	var i := ch.index_of(str(_replay["phase"]))
	if i < 0:
		return
	var k := clampf((t - float(_replay["start"])) / float(_replay["length"]), 0.0, 1.0)
	var count := int(floor(k * ch.spots(i).size() + 0.001))
	if ch.view.get("phase", -1) != i or (ch.view.get("faits", []) as Array).size() != count:
		ch.show_replay(str(_replay["phase"]), count)


## La vue en coupe de la mairie pendant la cinématique ; à la fin, celle que demande la place du joueur.
func _set_cutaway(on: bool) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return
	if _cutaway_before < 0:
		_cutaway_before = 1 if village._inside_local else 0
	if village._inside_local != on:
		village.set_inside(on)


func finish() -> void:
	if done:
		return
	done = true
	var village := get_tree().get_first_node_in_group("village") as Village
	if village != null and _cutaway_before >= 0 and village._inside_local != (_cutaway_before == 1):
		village.set_inside(_cutaway_before == 1)
	step = "fin"
	_replay = {}
	if Chantier.current() != null:
		Chantier.current().show_live()
	if Dialogue.current() != null:
		Dialogue.current().muted = false
	if ambiance != null:
		ambiance.extra_fog = 0.0
	for p in get_tree().get_nodes_in_group("player"):
		(p as Node3D).visible = true
		if p is Player and (p as Player).is_local():
			(p as Player).forced_input = Vector2.ZERO
	if _previous_camera != null and is_instance_valid(_previous_camera):
		_previous_camera.current = true
	_remember_seen()
	Log.info("cinematique", "Cinématique finie")
	finished.emit()
	bars.set_shown(false)
	prompt.dots = []
	var tw := create_tween()  # les bandes finissent de sortir, puis on range
	tw.tween_interval(CinemaBars.LEAVE_TIME + 0.1)
	tw.tween_callback(queue_free)


## Cet ordinateur a vu l'ouverture : la prochaine fois, on pourra la passer dès le début.
func _remember_seen() -> void:
	if Controls._automated():
		return
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("histoire", "vue_" + id, true)
	cfg.save(SETTINGS)


## A-t-on déjà vu cette cinématique sur cet ordinateur ?
static func seen(cutscene_id: String) -> bool:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	return bool(cfg.get_value("histoire", "vue_" + cutscene_id, false))


# ---------------------------------------------------------------- l'écran

func _build_overlay() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "EcranCinematique"
	_layer.layer = LAYER
	add_child(_layer)
	veil = ColorRect.new()
	veil.name = "Voile"
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.color = Color(0, 0, 0, 0)
	UiAudit.mark(veil, UiAudit.VEIL)  # fondus et fonds des cartons : plein écran, voulu
	_layer.add_child(veil)
	card = TitleCard.new()
	_layer.add_child(card)
	bars = CinemaBars.new()
	_layer.add_child(bars)
	subtitles = Subtitles.new()
	_layer.add_child(subtitles)
	prompt = SkipPrompt.new()
	_layer.add_child(prompt)


func _veil_state(at: float) -> Dictionary:
	var length := float(_veil["length"])
	var k := 1.0 if length <= 0.0 else clampf((at - float(_veil["start"])) / length, 0.0, 1.0)
	var e := UiMotion.ease_in_out(k)
	return {"alpha": lerpf(float(_veil["from"]), float(_veil["to"]), e),
		"color": (_veil["from_color"] as Color).lerp(_veil["to_color"], e)}


func _update_overlay() -> void:
	var v := _veil_state(t)
	var a := float(v["alpha"])
	if _dip >= 0.0:
		var dip := UiMotion.ease_in_out(_dip / DIP_OUT) if _dip < DIP_OUT else 1.0 - UiMotion.ease_in_out((_dip - DIP_OUT) / DIP_IN)
		a = maxf(a, dip)
	var c: Color = v["color"]
	if a > float(v["alpha"]) + 0.001:  # le fondu pour passer : au noir
		c = CinemaBars.COLOR
	veil.color = Color(c.r, c.g, c.b, a)
	if not _line.is_empty():
		subtitles.set_time(t - float(_line["start"]), float(_line["end"]) - t)
		_lips(_line, t)
		if t >= float(_line["end"]):
			_line = {}
	if not _card.is_empty():
		card.set_time(t - float(_card["start"]))
		if t >= float(_card["start"]) + float(_card["length"]):
			_card = {}


## La bouche de qui parle suit les syllabes de sa réplique (#369), au temps de la cinématique (captures stables).
func _lips(line: Dictionary, t: float) -> void:
	var who := Lips.model_of(cast.actors.get(str(line.get("actor", "")), null) as Node)
	if who == null:
		return
	who.speak(str(line["text"]) if t < float(line["end"]) else "", t - float(line["start"]))


## Échap (ou B) maintenu : l'anneau se remplit ; plein, on demande à passer.
func _skip_input(delta: float) -> void:
	var pressed := Input.is_action_pressed("skip_cutscene")
	if pressed:
		prompt.poke()
	prompt.message = ""
	if _voted:
		_hold = SKIP_HOLD
		if director != null and director.participants().size() > 1:
			prompt.message = WAITING_TEXT
	elif pressed and can_skip():
		_hold += delta
		if _hold >= SKIP_HOLD:
			_hold = SKIP_HOLD
			_voted = true
			if director != null:
				director.vote()
			else:
				skip()
	else:
		_hold = maxf(0.0, _hold - delta * 3.0)
		if pressed and not can_skip() and first_time and _handoff < 0.0:
			prompt.message = FIRST_TIME_TEXT
	prompt.progress = _hold / SKIP_HOLD
	prompt.dots = _dots()


## Une pastille par joueur (s'ils sont plusieurs) : pleine s'il veut passer.
func _dots() -> Array:
	if director == null:
		return []
	var who := director.participants()
	if who.size() < 2:
		return []
	var out := []
	var r := Roster.current()
	for peer: Variant in who:
		var place := int(r.member(int(peer)).get("place", 0)) if r != null else out.size()
		out.append({"color": Palette.PLAYER_COLORS[place % Palette.PLAYER_COLORS.size()], "voted": director.has_voted(int(peer))})
	return out


func _input(event: InputEvent) -> void:
	if done:
		return
	if (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) \
			or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed):
		prompt.key_label = "B" if event is InputEventJoypadButton else "Échap"
		prompt.poke()
