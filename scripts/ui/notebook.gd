class_name Notebook
extends Control
## Le carnet (ticket #127, fiche 12), touche J : un carnet à spirale ouvert au milieu de l'écran.
## Page de gauche : les quêtes (la quête principale, puis les quêtes secondaires découvertes, cochées au fil de
## l'eau). Page de droite : les habitants qu'on a rencontrés, avec ce qu'ils pensent de nous. Le jeu continue derrière.

const PAGE := Vector2(330, 420)
const RING := 22.0
const COVER := Color("c9a87c")  ## kraft (Palette.KRAFT)
const PAPER := Color("fbf8f0")
const LINES := Color("dbe6f5")
const INK := Color("2a2118")
const BLUE := Color("2d55a5")
const MUTED := Color("6d5f4d")
const DONE := Color("3f8a4f")
const MOODS := {"ami": "vous apprécie", "neutre": "vous connaît", "fache": "vous en veut"}
const STANCES := {"pour": "pour le rond-point", "hesite": "hésite", "contre": "contre le rond-point"}

var quests: Array = []  ## [{titre, objectifs: [{texte, fait}], finie, principale}]
var residents: Array = []  ## [{nom, metier, humeur}]
var _refresh := 0.0


func _init() -> void:
	name = "Carnet"
	set_anchors_preset(Control.PRESET_CENTER)
	var w := PAGE.x * 2 + RING
	offset_left = -w / 2.0
	offset_right = w / 2.0
	offset_top = -PAGE.y / 2.0
	offset_bottom = PAGE.y / 2.0
	pivot_offset = Vector2(w / 2.0, PAGE.y / 2.0)
	rotation = deg_to_rad(-0.8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _unhandled_input(event: InputEvent) -> void:
	var ui := get_tree().get_first_node_in_group("interface") as CanvasLayer
	if event.is_action_pressed("carnet") and ui != null and ui.visible:
		toggle()


## Ouvre ou range le carnet : il arrive en glissant depuis le bas et repart de même (UiMotion, ticket #252).
func toggle() -> void:
	if visible and not UiMotion.is_leaving(self):
		UiMotion.leave(self, false, Vector2(0, 30))
	else:
		refresh()
		UiMotion.enter(self, Vector2(0, 40))


func _process(delta: float) -> void:
	if not visible:
		return
	_refresh += delta
	if _refresh >= 0.5:
		_refresh = 0.0
		refresh()


## Relit les quêtes et les habitants (sur cet ordinateur, à partir de l'état synchronisé).
func refresh() -> void:
	quests = []
	var main := QuestEngine.current()
	if main != null and not main.quest.is_empty():
		quests.append({"titre": str(main.quest.get("titre", main.quest_id)), "objectifs": main.objectives(),
			"finie": main.is_finished(), "principale": true})
	var side := SideQuests.current()
	if side != null:
		quests.append_array(side.entries())
	residents = known_residents(multiplayer.get_unique_id())
	queue_redraw()


## Les habitants que ce joueur a rencontrés (ils ont une relation avec lui) : [{nom, metier, humeur, projet}] ;
## « projet » : leur avis sur le rond-point pendant la quête (« pour », « hesite », « contre » ; "" sinon, ticket #172).
static func known_residents(peer: int) -> Array:
	var rel := Relations.current()
	if rel == null:
		return []
	var roster := Roster.current()
	var place := int(roster.member(peer).get("place", peer)) if roster != null else peer
	var out := []
	for h: Dictionary in Residents.all():
		if rel.table.has("%s:%d" % [h["id"], place]):
			var r := rel.get_relation(str(h["id"]), place)
			var stance := Relations.project_stance(rel.best_sympathy(str(h["id"]))) if Relations.project_in_progress() else ""
			out.append({"nom": h["nom"], "metier": h.get("metier", ""), "humeur": Relations.mood(r["sympathie"]),
				"projet": stance})
	return out


func _draw() -> void:
	var w := PAGE.x * 2 + RING
	draw_rect(Rect2(Vector2(-10, -10), Vector2(w + 20, PAGE.y + 20)), COVER)  # la couverture kraft
	draw_rect(Rect2(Vector2(6, 8), Vector2(w, PAGE.y)), Color(0, 0, 0, 0.18))
	for side in 2:
		var x := side * (PAGE.x + RING)
		draw_rect(Rect2(Vector2(x, 0), PAGE), PAPER)
		var y := 70.0
		while y < PAGE.y - 10:
			draw_line(Vector2(x + 12, y), Vector2(x + PAGE.x - 12, y), LINES, 1.2)
			y += 24.0
	for i in 12:  # la spirale
		var cy := 24.0 + i * (PAGE.y - 48) / 11.0
		draw_circle(Vector2(PAGE.x + RING / 2.0, cy), 6.0, Palette.METAL)
		draw_circle(Vector2(PAGE.x + RING / 2.0, cy), 3.0, COVER)
	draw_string(Fonts.title(), Vector2(22, 44), "QUÊTES", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
	draw_string(Fonts.title(), Vector2(PAGE.x + RING + 22, 44), "HABITANTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
	_draw_quests(Vector2(22, 66))
	_draw_residents(Vector2(PAGE.x + RING + 22, 66))
	draw_string(Fonts.mono(), Vector2(w - 120, PAGE.y - 10), "[J] fermer", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)


func _draw_quests(at: Vector2) -> void:
	var y := at.y
	if quests.is_empty():
		draw_string(Fonts.hand(), Vector2(at.x, y + 18), "Rien pour l'instant. Parlez aux gens !",
			HORIZONTAL_ALIGNMENT_LEFT, PAGE.x - 40, 20, MUTED)
		return
	for q: Dictionary in quests:
		if y > PAGE.y - 40:
			break
		var title := str(q["titre"]) + (" · quête principale" if q.get("principale", false) else "")
		y += _text(Fonts.text_bold(), Vector2(at.x, y), title, PAGE.x - 44, 16, DONE if q["finie"] else INK)
		if q["finie"]:
			draw_string(Fonts.hand(), Vector2(at.x + 14, y + 16), "Terminée !", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DONE)
			y += 24.0
			continue
		for o: Dictionary in q["objectifs"]:
			draw_rect(Rect2(Vector2(at.x + 2, y + 4), Vector2(12, 12)), INK, false, 1.5)
			if o["fait"]:
				draw_line(Vector2(at.x + 4, y + 10), Vector2(at.x + 8, y + 15), DONE, 2.5)
				draw_line(Vector2(at.x + 8, y + 15), Vector2(at.x + 16, y + 2), DONE, 2.5)
			y += _text(Fonts.hand(), Vector2(at.x + 22, y), str(o["texte"]), PAGE.x - 66, 18, MUTED if o["fait"] else INK)


## Écrit un texte qui passe à la ligne dans `width` ; renvoie la hauteur prise (par lignes de 24 px, celles du papier).
func _text(font: Font, at: Vector2, text: String, width: float, font_size: int, color: Color) -> float:
	var h := font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
	var lines := maxi(1, roundi(h / font.get_height(font_size)))
	draw_multiline_string(font, Vector2(at.x, at.y + 17), text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size, -1, color)
	return lines * font.get_height(font_size) + 6.0


func _draw_residents(at: Vector2) -> void:
	var y := at.y
	if residents.is_empty():
		draw_string(Fonts.hand(), Vector2(at.x, y + 18), "Vous ne connaissez encore personne.",
			HORIZONTAL_ALIGNMENT_LEFT, PAGE.x - 40, 20, MUTED)
		return
	for r: Dictionary in residents:
		if y > PAGE.y - 40:
			break
		y += _text(Fonts.text_bold(), Vector2(at.x, y), str(r["nom"]), PAGE.x - 44, 15, INK)
		var mood := str(r["humeur"])
		var color := DONE if mood == "ami" else (Palette.RED if mood == "fache" else MUTED)
		var line := "%s · %s" % [r["metier"], MOODS.get(mood, "")]
		if str(r.get("projet", "")) != "":
			line += " · " + str(STANCES.get(r["projet"], ""))
		y += _text(Fonts.hand(), Vector2(at.x + 10, y), line, PAGE.x - 54, 17, color)
		y += 6.0
