class_name KeyPills
extends Control
## Les pastilles de touche (docs/systemes/03-interface.md, « Version 2 », ticket #335) : ce qu'on peut faire est dit
## dans le monde, près de la chose ou de la personne (« E · Parler à Gérard »), à la place de la liste en bas à droite.
##
## - Les actions sur une cible s'empilent au-dessus d'elle : la principale en premier et plus grande, les autres en
##   dessous, plus petites ; jamais plus de trois.
## - Les actions sur ce qu'on porte (poser, lancer, tamponner, lire) se posent à côté du personnage, et seulement les
##   deux premières fois (le tuto) : ensuite, on sait. Une action impossible (grisée, avec sa raison) reste toujours.
## - Pendant la lecture d'une feuille, ses actions (remplir, ranger, le mini-jeu) restent sous la feuille, en bas.
## - Une action sans cible (se lever, descendre du rouleau, glisser dans la boîte aux lettres) : à côté du personnage.
## - Une pastille suit sa cible, ne sort jamais de l'écran, ne chevauche pas une autre pastille ; les bulles des
##   habitants s'écartent d'elles (UiAudit.obstacles). Elle arrive et part en douceur (UiMotion).
##
##   key_pills.set_rows([{"id": "parler", "texte": "Parler à Gérard", "touche": "interact", "prio": 70,
##                        "ancre": gerard}, …])

const CARRY_IDS: Array[String] = ["poser", "viser", "tamponner", "lire", "glisser", "poste:monter"]  ## les gestes rappelés au dos de l'ordre de mission
## Ce que disent les actions apprises au dos de l'ordre de mission, « Ce que je sais faire » (ticket #364) : id -> [verbe, touche]
const CARRY_VERBS := {"lire": ["Lire la feuille (rien devant)", "interact"], "poser": ["Poser", "drop"],
	"viser": ["Lancer (maintenir, molette : la force)", "throw"], "tamponner": ["Tamponner", "interact"],
	"glisser": ["Glisser dans une boîte aux lettres", "interact"], "poste:monter": ["Conduire un engin", "interact"]}
const DOCUMENT_IDS: Array[String] = ["remplir", "ranger", "signer", "abattre", "choisir"]  ## la feuille ouverte
const TUTO_TIMES := 3  ## la touche d'un verbe : les trois premières fois seulement (ticket #403)
const MAX_PER_TARGET := 2  ## deux pastilles au plus par cible (ticket #364, docs/systemes/17-clarte.md)
const LEARNED := "appris"  ## section des réglages où l'on retient ce que le joueur sait déjà faire
const SCREEN := "ecran"  ## ancre des actions de la feuille ouverte (sous la feuille, en bas de l'écran)
const MARGIN := 16.0  ## une pastille reste à cette distance du bord de l'écran
const GAP := 6.0  ## entre deux pastilles d'une même pile
const ABOVE := 0.62  ## (mètres) au-dessus du haut de la cible : au-dessus du chevron du marqueur (TargetMarker)
const OVER_HEAD := 0.45  ## (mètres) au-dessus de la tête du maire : l'action voulue qui porte sur soi (ticket #382)
const FOLLOW := 18.0  ## vitesse à laquelle une pile rejoint sa place (pas de tremblement)
const SLIDE := Vector2(0, 8)
const BOTTOM := 20.0  ## la rangée de la feuille ouverte : à cette distance du bas de l'écran
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB"}

## Combien de fois chaque action sur ce qu'on porte a servi depuis le lancement du jeu (le tuto des pastilles).
static var uses := {}
static var _loaded := false

var using_gamepad := false
var player: Node3D = null  ## le personnage du joueur local (ancre des actions sur ce qu'on porte)
var rows: Array[Dictionary] = []  ## ce qui est demandé (voir Interactions.to_rows)
var _pills := {}  ## clé de pastille -> KeyPill
var _stacks := {}  ## ancre (id d'instance, ou SCREEN) -> position lissée du haut de la pile (pixels)
var _tops := {}  ## id d'instance d'une ancre -> le haut de ses maillages (mètres), mesuré une fois


func _init() -> void:
	name = "Pastilles"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiAudit.mark(self, UiAudit.GROUP)  # chaque pastille est vérifiée à part
	process_priority = 110  # après les bulles (Dialogue, 100) : les pastilles se placent selon leur place de cette image


## Une action sur ce qu'on porte vient de servir (le tuto des pastilles compte).
static func note_use(action_id: String) -> void:
	var verb := Interactions.verb_of(action_id)
	_load_uses()
	uses[verb] = int(uses.get(verb, 0)) + 1
	if Controls._automated():
		return  # tests et captures : rien n'est retenu d'une partie à l'autre
	var cfg := ConfigFile.new()
	cfg.load(Controls.SETTINGS)
	cfg.set_value(LEARNED, verb, int(uses[verb]))
	cfg.save(Controls.SETTINGS)


## Ce verbe a-t-il servi assez de fois pour qu'on n'en montre plus la touche (ticket #403) ?
static func learned(verb: String) -> bool:
	_load_uses()
	return int(uses.get(verb, 0)) >= TUTO_TIMES


## Les verbes appris.
static func learned_verbs() -> Array:
	_load_uses()
	var out := []
	for k: String in uses:
		if int(uses[k]) >= TUTO_TIMES:
			out.append(k)
	return out


## Ce que le joueur a appris lors des parties précédentes (ticket #364) : lu une fois, au premier besoin.
static func _load_uses() -> void:
	if _loaded:
		return
	_loaded = true
	if Controls._automated():
		return
	var cfg := ConfigFile.new()
	if cfg.load(Controls.SETTINGS) != OK or not cfg.has_section(LEARNED):
		return
	for k: String in cfg.get_section_keys(LEARNED):
		uses[k] = maxi(int(uses.get(k, 0)), int(cfg.get_value(LEARNED, k, 0)))


## Ce que le joueur sait faire : les actions sur ce qu'on porte déjà apprises (plus de pastille), [{texte, touche}].
static func known(gamepad := false) -> Array:
	_load_uses()
	var out := []
	for id: String in CARRY_IDS:
		if int(uses.get(id, 0)) >= TUTO_TIMES and CARRY_VERBS.has(id):
			out.append({"texte": str(CARRY_VERBS[id][0]), "touche": key_name(str(CARRY_VERBS[id][1]), gamepad)})
	return out


## Cette action a-t-elle sa pastille dans le monde ? Seule celle que les mains marquent « voulue » (l'étiquette à
## l'arrêt, Poser et Lancer pendant l'apprentissage : ticket #403) et celles de la feuille ouverte. Il n'y a plus de
## liste en bas à droite. Une ligne sans « voulue » (captures) : oui.
static func wanted(r: Dictionary) -> bool:
	return bool(r.get("voulue", true)) or DOCUMENT_IDS.has(str(r.get("id", "")))


## L'ancre d'une ligne : la cible, le personnage pour ce qu'on porte, l'écran pour la feuille ouverte.
func anchor_of(r: Dictionary) -> Variant:
	var a: Variant = r.get("ancre", null)
	if a is Node3D and is_instance_valid(a):
		return a
	if DOCUMENT_IDS.has(str(r.get("id", ""))) or player == null or not is_instance_valid(player):
		return SCREEN
	return player  # ce qu'on porte, se lever, descendre, la boîte aux lettres où l'on est : à côté de soi


## Les piles à afficher : ancre -> lignes (la principale d'abord, trois au plus).
func stacks() -> Dictionary:
	var out := {}
	for r in rows:
		if not wanted(r):
			continue
		var key: Variant = anchor_of(r)
		var k: Variant = SCREEN if key is String else (key as Node).get_instance_id()
		if not out.has(k):
			out[k] = {"ancre": key, "lignes": []}
		(out[k]["lignes"] as Array).append(r)
	for k: Variant in out:
		var lines: Array = out[k]["lignes"]
		lines.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return int(a.get("prio", 0)) > int(b.get("prio", 0)) if int(a.get("prio", 0)) != int(b.get("prio", 0)) \
				else str(a.get("id", "")) < str(b.get("id", "")))
		out[k]["lignes"] = lines.slice(0, MAX_PER_TARGET)
	return out


## Affiche ces actions. Les pastilles inchangées ne bougent pas ; une nouvelle arrive, une ancienne s'efface.
func set_rows(new_rows: Array) -> void:
	rows.assign(new_rows)
	_sync()


func _sync() -> void:
	var wanted_pills := {}
	var s := stacks()
	for k: Variant in s:
		var lines: Array = s[k]["lignes"]
		for i in lines.size():
			var r: Dictionary = lines[i]
			wanted_pills[_key_of(r, k, i == 0)] = {"ligne": r, "pile": k, "principale": i == 0}
	for key: String in _pills.keys():
		if not wanted_pills.has(key):
			var gone: KeyPill = _pills[key]
			_pills.erase(key)
			UiAudit.mark(gone, UiAudit.IGNORED)  # elle s'efface : elle ne compte plus
			UiMotion.leave(gone, true, SLIDE, true)
	if _pills.is_empty() and not wanted_pills.is_empty():
		Audio.play("ui_action")  # une action devient possible : un petit « tic » (#281)
	for key: String in wanted_pills:
		var w: Dictionary = wanted_pills[key]
		if _pills.has(key):
			continue
		var pill := KeyPill.new()
		pill.pills = self
		pill.data = w["ligne"]
		pill.stack_key = w["pile"]
		pill.main = w["principale"]
		add_child(pill)
		_pills[key] = pill
		pill.refresh()
		_layout(0.0)
		UiMotion.enter(pill, SLIDE, true)
	_layout(0.0)


static func _key_of(r: Dictionary, stack: Variant, main: bool) -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%s" % [str(stack), r.get("id", ""), r.get("touche", ""), r.get("texte", ""),
		r.get("actif", true), r.get("raison", ""), main, r.get("sans_touche", false)]


func _process(delta: float) -> void:
	if not _pills.is_empty():
		for p: KeyPill in _pills.values():
			if not wanted(p.data):
				_sync()  # (une ligne qui n'est plus voulue : sa pastille part)
				break
		_layout(delta)


## Le point d'écran où se pose une pile (en pixels), ou null si l'ancre est derrière la caméra.
func _screen_point(anchor: Variant, screen: Vector2) -> Variant:
	if anchor is String:
		return Vector2(screen.x / 2.0, screen.y - BOTTOM)
	var node := anchor as Node3D
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null or not node.is_inside_tree():
		return Vector2(screen.x / 2.0, screen.y / 2.0)
	var id := node.get_instance_id()
	if not _tops.has(id):
		_tops[id] = TargetMarker.top_of(node)
	var p := node.global_position
	var world: Vector3
	if node == player:  # au-dessus de la tête du maire (ticket #382 : l'action voulue porte sur soi)
		world = Vector3(p.x, p.y + Proportions.CHARACTER_HEIGHT + OVER_HEAD, p.z)
	else:
		world = Vector3(p.x, float(_tops[id]) + ABOVE, p.z)
	if cam.is_position_behind(world):
		return null
	return cam.unproject_position(world)


## La place de chaque pile, puis de chaque pastille. Une pile de cible se pose, centrée, au-dessus de sa cible ; celle
## du personnage commence à sa droite ; celle de la feuille, sous la feuille. Puis : dans l'écran, et deux piles ne se
## chevauchent jamais (celle du personnage s'écarte de celle de la cible).
func _layout(delta: float) -> void:
	var screen := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	var groups := {}  # pile -> [pastilles, dans l'ordre]
	for pill: KeyPill in _pills.values():
		if not groups.has(pill.stack_key):
			groups[pill.stack_key] = []
		(groups[pill.stack_key] as Array).append(pill)
	var placed: Array[Rect2] = []  # (la carte d'un geste, en bas au centre, tient sa place : les piles l'évitent)
	var gesture := Gestures.current()
	if gesture != null and gesture.on_screen():
		placed.append_array(gesture.screen_shapes())
	# ce qu'une pile ne recouvre jamais, même quand l'écran est plein : les bulles, la carte d'un geste, les autres piles
	# (la carte du tuto et l'écran de conversation qui s'efface prenaient toute la place : la pile revenait à sa place
	# voulue, sur la bulle d'à côté ; joueur distrait, ticket #337)
	var hard: Array[Rect2] = placed.duplicate()
	if is_inside_tree():  # les bulles et tout le reste de l'interface (la ligne du moment…) : les pastilles s'en écartent
		placed.append_array(UiAudit.others(get_viewport(), self))
		hard.append_array(UiAudit.bubbles(get_viewport()))
	var order := groups.keys()
	order.sort_custom(func(a: Variant, b: Variant) -> bool:  # les cibles d'abord : le personnage s'écarte d'elles
		return _rank(a) < _rank(b))
	for k: Variant in order:
		var pills: Array = groups[k]
		pills.sort_custom(func(a: KeyPill, b: KeyPill) -> bool: return a.main and not b.main)
		var anchor: Variant = SCREEN if k is String else instance_from_id(int(k))
		if anchor == null:
			continue
		var at: Variant = _screen_point(anchor, screen)
		# la feuille ouverte cache le monde ; l'écran de conversation aussi, jusqu'à la fin de son effacement (il couvre
		# tout l'écran : sans place libre, la pile se posait sur le nom en grand, joueur distrait, ticket #337)
		var focus := DialogueFocus.current()
		var talking := focus != null and focus.visible  # (toutes les piles : celle sous une feuille aussi, 4,5 px, #337)
		var reading := (Interface.shown_document() != null and not anchor is String) or talking
		for p: KeyPill in pills:
			p.visible = at != null and not reading
		if at == null or reading:
			continue
		var row := anchor is String  # sous la feuille ouverte, la place manque en hauteur : côte à côte
		var w := 0.0
		var h := 0.0
		for p: KeyPill in pills:
			if row:
				w += p.size.x + GAP
				h = maxf(h, p.size.y)
			else:
				w = maxf(w, p.size.x)
				h += p.size.y + GAP
		if row:
			w -= GAP
		else:
			h -= GAP
		var box := Rect2()
		var point: Vector2 = at
		if anchor is String:
			box = Rect2(point.x - w / 2.0, point.y - h, w, h)
		else:
			box = Rect2(point.x - w / 2.0, point.y - h, w, h)
		var area := Rect2(Vector2(MARGIN, MARGIN), screen - Vector2(MARGIN, MARGIN) * 2.0)
		var spot: Variant = free_place(box, _grown(placed), area)
		if spot == null:  # l'écran est plein : au moins ni sur une bulle ni sur une autre pile
			spot = free_place(box, _grown(hard), area)
		box.position = spot if spot != null else box.position.clamp(area.position, area.end - box.size)
		placed.append(box)
		hard.append(box)
		var key := str(k)
		var target_pos := box.position
		var cur: Vector2 = _stacks.get(key, target_pos)
		cur = target_pos if delta <= 0.0 else cur.lerp(target_pos, 1.0 - exp(-FOLLOW * delta))
		var now := Rect2(cur, box.size)
		if placed.slice(0, placed.size() - 1).any(func(r: Rect2) -> bool: return now.intersects(r)):
			cur = target_pos  # en glissant, elle passerait sur une bulle ou une autre pile : elle va droit à sa place
		if cur.distance_to(target_pos) > screen.y * 0.25:
			cur = target_pos  # la cible a sauté (on s'est retourné) : la pile ne traverse pas l'écran
		_stacks[key] = cur
		placed.append(Rect2(cur, box.size))  # (là où elle est dessinée, pendant qu'elle glisse : les suivantes l'évitent)
		hard.append(Rect2(cur, box.size))
		var y := cur.y
		var x := cur.x
		for p: KeyPill in pills:
			if row:
				p.position = Vector2(x, cur.y + (h - p.size.y) / 2.0) + UiMotion.offset(p)
				x += p.size.x + GAP
			else:
				p.position = Vector2(cur.x + (w - p.size.x) / 2.0, y) + UiMotion.offset(p)
				y += p.size.y + GAP


## La place libre la plus proche de `box` : dans `area`, sans toucher aucun des rectangles `taken` (à GAP près).
## On essaie la place voulue, puis dessous, dessus, à droite et à gauche de chaque obstacle (et de leurs coins) ; la
## plus proche gagne. Sans place libre (un écran plein), la place voulue, ramenée dans l'écran. (Pur : testé.)
static func free_spot(box: Rect2, taken: Array[Rect2], area: Rect2) -> Vector2:
	var p: Variant = free_place(box, taken, area)
	return p if p != null else box.position.clamp(area.position, area.end - box.size)


## Comme `free_spot`, mais null quand aucune place n'est libre.
static func free_place(box: Rect2, taken: Array[Rect2], area: Rect2) -> Variant:
	var want := box.position.clamp(area.position, area.end - box.size)
	var candidates: Array[Vector2] = [want]
	for r in taken:
		var xs := [want.x, r.end.x + GAP, r.position.x - GAP - box.size.x]
		var ys := [want.y, r.end.y + GAP, r.position.y - GAP - box.size.y]
		for x: float in xs:
			for y: float in ys:
				candidates.append(Vector2(x, y))
	var best: Variant = null
	var best_d := INF
	for c in candidates:
		var p := c.clamp(area.position, area.end - box.size)
		var at := Rect2(p, box.size)
		var free := true
		for r in taken:
			if at.intersects(r.grow(GAP * 0.5)):
				free = false
				break
		if free and p.distance_squared_to(want) < best_d:
			best_d = p.distance_squared_to(want)
			best = p
	return best


## La marge de glissement : une pastille qui arrive glisse de SLIDE (CI du 07/12).
static func _grown(rects: Array[Rect2]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for r in rects:
		out.append(r.grow(SLIDE.length()))
	return out


func _rank(k: Variant) -> int:
	if k is String:
		return 2
	return 1 if player != null and is_instance_valid(player) and int(k) == player.get_instance_id() else 0


func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4)
	var keys := event is InputEventKey or event is InputEventMouseButton
	if (pad and not using_gamepad) or (keys and using_gamepad):
		using_gamepad = pad
		for p: KeyPill in _pills.values():
			p.refresh()


## Les pastilles affichées (tests et audit) : [{texte, touche, principale, rect}].
func shown() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p: KeyPill in _pills.values():
		if p.visible:
			out.append({"texte": p.text, "touche": p.key_text, "principale": p.main, "rect": p.get_global_rect(),
				"id": str(p.data.get("id", ""))})
	return out


## Le nom de la touche d'une action, pour l'appareil utilisé (touche physique traduite selon la disposition ; une
## touche déclarée par sa lettre se nomme par elle).
static func key_name(action: String, gamepad: bool) -> String:
	for ev in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
		if gamepad and ev is InputEventJoypadButton:
			return PAD_NAMES.get((ev as InputEventJoypadButton).button_index, str((ev as InputEventJoypadButton).button_index))
		if not gamepad and ev is InputEventKey:
			if (ev as InputEventKey).physical_keycode == KEY_NONE and (ev as InputEventKey).key_label != KEY_NONE:
				return OS.get_keycode_string((ev as InputEventKey).key_label).to_upper()  # une lettre (Controls.LETTERS)
			var phys := (ev as InputEventKey).physical_keycode
			var t := ""
			if DisplayServer.get_name() != "headless":  # sans écran, pas de disposition de clavier
				t = OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(phys)).to_upper()
			return t if t != "" else OS.get_keycode_string(phys).to_upper()
	return "?"
