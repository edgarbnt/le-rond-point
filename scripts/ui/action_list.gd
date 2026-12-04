class_name ActionList
extends Control
## La liste des actions possibles, en bas à droite (docs/systemes/01-interactions.md, ticket #258 ; référence : GTA).
## Une ligne par action : la touche (clavier ou manette, selon le dernier appareil utilisé) et le verbe, sur une
## étiquette Dymo (planche de DA). Ordre stable (par touche) ; une ligne qui arrive glisse depuis la droite, une ligne
## qui part s'efface (UiMotion) ; une action grisée dit pourquoi ; une action à maintenir le dit.
##
##   action_list.set_rows([{"id": "prendre", "texte": "Prendre le projet", "touche": "interact"}, …])

const BG := Color("1b1b1d")
const BG_OFF := Color("4a4a4e")
const FG := Color("f4f4f4")
const FG_OFF := Color("b9b9bd")
const FONT_SIZE := 15
const LETTER_SPACING := 1.3
const PAD := Vector2(14, 7)
const ROW_H := 32.0
const GAP := 8.0
const MARGIN := Vector2(26, 26)  ## distance au coin bas droit de l'écran
const CLEARANCE := 20.0  ## l'écart avec un élément évité (les lignes sont un peu penchées)
const MIN_ROW_W := 200.0  ## une ligne plus étroite que ça n'est plus lisible : la liste change de côté
const MAX_WIDTH := 0.36  ## une ligne ne dépasse pas ce morceau de la largeur de l'écran (le texte s'abrège : « … »)
## Une ligne arrive de côté : glissée de bas en haut (10 px pour 8 px d'écart), elle mordait sur sa
## voisine (essai du chapitre du 04/12). Jamais hors de l'écran : la marge est plus large.
const SLIDE := Vector2(12, 0)
const PAD_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB"}

var using_gamepad := false
var avoid: Array[Control] = []  ## éléments à ne jamais recouvrir : la liste s'abrège à côté d'eux (« Dans les bras »),
## ou passe à gauche s'ils touchent le bord droit (la feuille ouverte)
var rows: Array[Dictionary] = []  ## ce qui est affiché (voir Interactions.to_rows)
var _lines := {}  ## clé de ligne -> ActionRow


func _init() -> void:
	name = "ListeActions"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiAudit.mark(self, UiAudit.GROUP)  # chaque ligne est vérifiée à part


## Affiche ces actions (dans cet ordre). Les lignes inchangées ne bougent pas.
func set_rows(new_rows: Array) -> void:
	rows.assign(new_rows)
	var wanted := {}
	for r: Dictionary in rows:
		wanted[_key_of(r)] = r
	for k: String in _lines.keys():
		if not wanted.has(k):
			var gone: ActionRow = _lines[k]
			_lines.erase(k)
			UiAudit.mark(gone, UiAudit.IGNORED)  # elle s'efface : elle ne compte plus (une autre prend sa place)
			UiMotion.leave(gone, true, SLIDE, true)
	if _lines.is_empty() and not wanted.is_empty():
		Audio.play("ui_action")  # une action devient possible : un petit « tic » (#281)
	for k: String in wanted:
		if not _lines.has(k):
			var line := ActionRow.new()
			line.list = self
			line.data = wanted[k]
			add_child(line)
			_lines[k] = line
			line.refresh()
			_layout()
			UiMotion.enter(line, SLIDE, true)
	_layout()


func _key_of(r: Dictionary) -> String:
	return "%s|%s|%s|%s" % [r.get("id", ""), r.get("touche", ""), r.get("texte", ""), r.get("actif", true)]


func _process(_delta: float) -> void:
	if not _lines.is_empty():
		_layout()


## Les lignes, de haut en bas dans l'ordre de `rows`, collées au coin bas droit.
func _layout() -> void:
	var screen := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	var shown: Array[ActionRow] = []
	for r in rows:
		var line: ActionRow = _lines.get(_key_of(r))
		if line != null:
			shown.append(line)
	var top := screen.y - MARGIN.y - shown.size() * ROW_H - maxf(shown.size() - 1, 0) * GAP
	var widest := 0.0
	for line in shown:
		widest = maxf(widest, line.natural_width)
	var right_edge := screen.x - MARGIN.x
	var band_top := top - GAP
	var blockers: Array[Rect2] = []  # les éléments à éviter à la hauteur des lignes
	var avoided: Array[Rect2] = []
	for c in avoid:
		if c != null and c.is_visible_in_tree() and c.modulate.a > 0.05:
			avoided.append(c.get_global_rect())
	var gesture := Gestures.current()
	if gesture != null and gesture.on_screen():  # la carte d'un geste, en bas au centre (l'essai du chapitre, ticket #286)
		avoided.append_array(gesture.screen_shapes())
	for r in avoided:
		if r.end.y > band_top and r.position.y < screen.y:
			blockers.append(r)
	# le côté : en bas à droite, sauf si un élément y laisse moins qu'une ligne lisible (la feuille ouverte, qui touche le
	# bord droit) : alors en bas à gauche
	var left := false
	for r in blockers:
		if r.end.x > right_edge - widest and right_edge - r.end.x - CLEARANCE < MIN_ROW_W:
			left = true
	# la place : les lignes s'abrègent pour s'arrêter avant chaque élément de ce côté (« Dans les bras » au centre, la
	# feuille ouverte ; l'essai du chapitre les voyait se chevaucher, ticket #286)
	var room := 0.0
	var lift_to := INF  # quand un élément ne laisse même pas une demi-ligne, les lignes passent au-dessus de lui
	for r in blockers:
		var free := 0.0
		if not left and r.end.x > right_edge - widest:
			free = right_edge - r.end.x - CLEARANCE
		elif left and r.position.x < MARGIN.x + widest:
			free = r.position.x - MARGIN.x - CLEARANCE
		else:
			continue
		if free < MIN_ROW_W * 0.5:  # « Dans les bras » chargé, sur presque toute la largeur (essai du chapitre, #286)
			lift_to = minf(lift_to, r.position.y - CLEARANCE * 0.5)
			continue
		room = free if room <= 0.0 else minf(room, free)
	if lift_to < INF:
		top = minf(top, lift_to - shown.size() * ROW_H - maxf(shown.size() - 1, 0) * GAP)
		for r in blockers:  # au-dessus, seuls comptent les éléments à cette nouvelle hauteur
			if r.position.y < lift_to and r.end.y > top - GAP:
				var free := right_edge - r.end.x - CLEARANCE if not left else r.position.x - MARGIN.x - CLEARANCE
				free = maxf(free, MIN_ROW_W * 0.5)
				room = free if room <= 0.0 else minf(room, free)
	for line in shown:
		if not is_equal_approx(line.max_px, room):
			line.max_px = room
			line.refresh()
	var y := top
	for line in shown:
		var x := MARGIN.x if left else screen.x - MARGIN.x - line.size.x
		line.position = Vector2(x, y) + UiMotion.offset(line)
		y += ROW_H + GAP


func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4)
	var keys := event is InputEventKey or event is InputEventMouseButton
	if (pad and not using_gamepad) or (keys and using_gamepad):
		using_gamepad = pad
		for line: ActionRow in _lines.values():
			line.refresh()


## Le nom de la touche d'une action, pour l'appareil utilisé (touche physique traduite selon la disposition).
static func key_name(action: String, gamepad: bool) -> String:
	for ev in InputMap.action_get_events(action) if InputMap.has_action(action) else []:
		if gamepad and ev is InputEventJoypadButton:
			return PAD_NAMES.get((ev as InputEventJoypadButton).button_index, str((ev as InputEventJoypadButton).button_index))
		if not gamepad and ev is InputEventKey:
			var phys := (ev as InputEventKey).physical_keycode
			var t := ""
			if DisplayServer.get_name() != "headless":  # sans écran, pas de disposition de clavier
				t = OS.get_keycode_string(DisplayServer.keyboard_get_label_from_physical(phys)).to_upper()
			return t if t != "" else OS.get_keycode_string(phys).to_upper()
	return "?"


static func spaced_width(t: String, font: Font) -> float:
	var w := 0.0
	for ch in t:
		w += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + LETTER_SPACING
	return w


static func draw_spaced(c: CanvasItem, font: Font, t: String, pos: Vector2, color: Color) -> void:
	var x := pos.x
	for ch in t:
		c.draw_string(font, Vector2(x, pos.y), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
		x += font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + LETTER_SPACING
