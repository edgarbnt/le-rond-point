class_name ActionList
extends Control
## Les petites actions, en bas à droite (docs/systemes/18-le-jeu-qui-comprend.md, partie 1, ticket #382) : tout ce
## qu'on peut faire ici en plus de l'action voulue (qui, elle, est une pastille dans le monde, KeyPills). Une ligne par
## action, sa touche et son verbe, sur la même capsule d'encre que les pastilles, en plus petit ; quatre lignes au
## plus, dans l'ordre des touches (Interactions.KEY_ORDER : la liste ne saute pas) ; l'action voulue n'y est jamais
## répétée. Une ligne arrive en glissant depuis la droite, part en fondu (UiMotion). Rien à faire : la liste se replie.
## Elle se range pendant une conversation et la lecture d'une feuille (ses actions sont alors sous la feuille).
## Fixe : les bulles et les pastilles s'écartent d'elle ; elle ne s'écarte que des éléments fixes (la carte d'un
## geste, en bas au centre) en remontant au-dessus d'eux.
##
##   action_list.set_rows(Interactions.to_rows(actions, voulue))   (elle ne garde que les lignes à lister)

const MARGIN := Vector2(26, 26)  ## distance au coin bas droit de l'écran
const GAP := 6.0  ## entre deux lignes
const SLIDE := Vector2(12, 0)  ## une ligne arrive de la droite
const MAX_LINES := 4

var using_gamepad := false
var rows: Array[Dictionary] = []  ## les lignes affichées, dans l'ordre
var _lines := {}  ## clé de ligne -> KeyPill


func _init() -> void:
	name = "ListeActions"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiAudit.mark(self, UiAudit.GROUP)  # chaque ligne est vérifiée à part
	process_priority = 105  # avant les pastilles (110) : elles s'écartent de la liste à sa place de cette image


## Une ligne va-t-elle dans la liste ? (Pas l'action voulue, pas celles de la feuille ouverte : pur.)
static func listed(r: Dictionary) -> bool:
	return not bool(r.get("voulue", true)) and not KeyPills.DOCUMENT_IDS.has(str(r.get("id", "")))


## Affiche les lignes à lister parmi ces actions. Les lignes inchangées ne bougent pas.
func set_rows(all: Array) -> void:
	var kept: Array[Dictionary] = []
	for r: Dictionary in all:
		if listed(r) and kept.size() < MAX_LINES:
			kept.append(r)
	rows = kept
	var wanted := {}
	for r in rows:
		wanted[_key_of(r)] = r
	for k: String in _lines.keys():
		if not wanted.has(k):
			var gone: KeyPill = _lines[k]
			_lines.erase(k)
			UiAudit.mark(gone, UiAudit.IGNORED)  # elle s'efface : elle ne compte plus
			UiMotion.leave(gone, true, SLIDE, true)
	for k: String in wanted:
		if _lines.has(k):
			continue
		var line := KeyPill.new()
		line.pills = self
		line.data = wanted[k]
		line.main = false
		line.yields = false  # fixe : les bulles s'écartent d'elle
		add_child(line)
		_lines[k] = line
		line.refresh()
		_layout()
		UiMotion.enter(line, SLIDE, true)
	_layout()


static func _key_of(r: Dictionary) -> String:
	return "%s|%s|%s|%s|%s" % [r.get("id", ""), r.get("touche", ""), r.get("texte", ""), r.get("actif", true),
		r.get("raison", "")]


func _process(_delta: float) -> void:
	if not _lines.is_empty():
		_layout()


## Ce que la liste montre (tests et audit) : [{id, texte, touche, rect}], de haut en bas.
func shown() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in rows:
		var line: KeyPill = _lines.get(_key_of(r))
		if line != null and line.visible:
			out.append({"id": str(r.get("id", "")), "texte": line.text, "touche": line.key_text,
				"rect": line.get_global_rect()})
	return out


## Les lignes, de haut en bas dans l'ordre de `rows`, calées à droite dans le coin bas droit ; au-dessus de la carte
## d'un geste ou d'un autre élément fixe qui occuperait le coin.
func _layout() -> void:
	var screen := get_viewport_rect().size if is_inside_tree() else Vector2(1280, 720)
	var shown_lines: Array[KeyPill] = []
	for r in rows:
		var line: KeyPill = _lines.get(_key_of(r))
		if line != null:
			shown_lines.append(line)
	var focus := DialogueFocus.current()
	var hidden := (focus != null and focus.visible) or Interface.shown_document() != null
	for line: KeyPill in _lines.values():
		line.visible = not hidden
	if hidden or shown_lines.is_empty():
		return
	var w := 0.0
	var h := 0.0
	for line in shown_lines:
		w = maxf(w, line.size.x)
		h += line.size.y + GAP
	h -= GAP
	var box := Rect2(screen.x - MARGIN.x - w, screen.y - MARGIN.y - h, w, h)
	var taken: Array[Rect2] = []
	var gesture := Gestures.current()
	if gesture != null and gesture.on_screen():
		taken.append_array(gesture.screen_shapes())
	if is_inside_tree():
		taken.append_array(UiAudit.fixed_others(get_viewport(), self))
	for r in taken:  # au-dessus de ce qui occupe le coin (jamais dessous : le bas de l'écran)
		if r.grow(GAP).intersects(box):
			box.position.y = minf(box.position.y, r.position.y - GAP * 2.0 - h)
	box.position.y = maxf(box.position.y, MARGIN.y)
	var y := box.position.y
	for line in shown_lines:
		line.position = Vector2(screen.x - MARGIN.x - line.size.x, y) + UiMotion.offset(line)
		y += line.size.y + GAP


func _input(event: InputEvent) -> void:
	var pad := event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4)
	var keys := event is InputEventKey or event is InputEventMouseButton
	if (pad and not using_gamepad) or (keys and using_gamepad):
		using_gamepad = pad
		for line: KeyPill in _lines.values():
			line.refresh()
