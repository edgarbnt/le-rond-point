class_name Notebook
extends Control
## Le carnet du maire (tickets #127, #273 ; docs/systemes/04-carnet-et-carte.md), touches Tab ou J : un carnet à
## spirale ouvert au milieu de l'écran, avec des intercalaires de couleur :
##   Mission    les quêtes : la principale, puis les secondaires découvertes, cochées au fil de l'eau
##   Mairie     budget, popularité, date et heure (ils ne sont plus à l'écran en permanence, ticket #260)
##   Habitants  ceux qu'on a rencontrés et ce qu'ils pensent de nous
## La carte du village n'y est plus : elle a son écran à elle, touche M (ticket #366, `ui/map/map_screen.gd`).
## Changer d'onglet : 1 à 3, flèches gauche et droite, ou clic sur un intercalaire. Le jeu continue derrière, mais
## on ne marche pas en lisant.

const PAGE := Vector2(400, 470)
const TABS: Array[String] = ["Mission", "Mairie", "Habitants"]
const TAB_COLORS: Array[Color] = [Color("8fb36a"), Color("e98a6a"), Color("7fa6d6")]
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
var tab := 0  ## onglet ouvert (TABS)


func _init() -> void:
	add_to_group(Notifications.FULL_VIEWS)  # les notifications attendent qu'il soit refermé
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
	add_to_group(InputMode.GROUP_MODAL)  # ouvert : le curseur pour cliquer sur les intercalaires (ticket #275)


func _unhandled_input(event: InputEvent) -> void:
	var ui := get_tree().get_first_node_in_group("interface") as CanvasLayer
	if event.is_action_pressed("carnet") and ui != null and ui.visible and not StepCard.blocks():  # (la carte d'étape d'abord)
		toggle()
		get_viewport().set_input_as_handled()
		return
	if not visible or UiMotion.is_leaving(self):
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.physical_keycode >= KEY_1 and key.physical_keycode < KEY_1 + TABS.size():
		set_tab(key.physical_keycode - KEY_1)
	elif event.is_action_pressed("ui_right"):
		set_tab((tab + 1) % TABS.size())
	elif event.is_action_pressed("ui_left"):
		set_tab((tab + TABS.size() - 1) % TABS.size())
	elif event.is_action_pressed("ui_cancel"):
		toggle()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var local: Vector2 = get_global_transform_with_canvas().affine_inverse() * (event as InputEventMouseButton).position
		for i in TABS.size():
			if tab_rect(i).has_point(local):
				set_tab(i)
	else:
		return
	get_viewport().set_input_as_handled()


func set_tab(i: int) -> void:
	if i == tab:
		return
	tab = i
	Audio.play("onglet")
	UiMotion.pulse(self, 1.01)
	queue_redraw()


## L'intercalaire d'un onglet, au-dessus des pages (repère du carnet).
func tab_rect(i: int) -> Rect2:
	return Rect2(Vector2(24 + i * 118, -38), Vector2(110, 34))


## Ouvre ou range le carnet : il arrive en glissant depuis le bas et repart de même (UiMotion, ticket #252).
func toggle() -> void:
	Audio.play("carnet")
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


## Les habitants que ce joueur a rencontrés (ils ont une relation avec lui) : [{nom, metier, humeur, projet, souci}] ;
## « souci » : ce qui le ferait changer d'avis, tant qu'il n'est pas pour (ticket #383) ;
## « demande » : il a un service à nous demander, qu'il garde pour quand on aura fini le nôtre (ticket #384) ;
## « projet » : leur avis sur le rond-point pendant la quête (« pour », « hesite », « contre » ; "" sinon, ticket #172).
const WAITING_NOTE := "» a quelque chose à vous demander"


static func known_residents(peer: int) -> Array:
	var rel := Relations.current()
	if rel == null:
		return []
	var roster := Roster.current()
	var place := int(roster.member(peer).get("place", peer)) if roster != null else peer
	var out := []
	var side := SideQuests.current()  # « a quelque chose à vous demander » (ticket #384)
	for h: Dictionary in Residents.all():
		if rel.table.has("%s:%d" % [h["id"], place]):
			var r := rel.get_relation(str(h["id"]), place)
			var stance := rel.stance(str(h["id"])) if Relations.project_in_progress() else ""
			out.append({"nom": h["nom"], "metier": h.get("metier", ""), "humeur": Relations.mood(r["sympathie"]),
				"projet": stance, "souci": str(h.get("souci", "")) if stance != "" and stance != "pour" else "",
				"demande": side != null and side.waiting_for(str(h["id"])) != ""})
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
	for i in TABS.size():  # les intercalaires (celui ouvert, plus haut et plus vif)
		var r := tab_rect(i)
		if i == tab:
			r = r.grow_individual(0, 6, 0, 0)
		draw_rect(r, TAB_COLORS[i] if i == tab else TAB_COLORS[i].darkened(0.18))
		draw_string(Fonts.heading(), r.position + Vector2(10, 24), "%d  %s" % [i + 1, TABS[i].to_upper()], HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			INK if i == tab else Color(INK, 0.6))
	match tab:
		0:
			draw_string(Fonts.title(), Vector2(22, 44), "LA MISSION", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
			_draw_quests(Vector2(22, 66))
			draw_string(Fonts.title(), Vector2(PAGE.x + RING + 22, 44), "OÙ ALLER", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
			_text(Fonts.hand(), Vector2(PAGE.x + RING + 22, 66), "Chaque point doré de la carte (touche M) est un endroit où avancer la mission. Rien ne presse : les habitants aussi ont besoin de vous.", PAGE.x - 44, 19, INK)
			_draw_heard(Vector2(PAGE.x + RING + 22, 190), PAGE.x - 44)
		1:
			_draw_town_hall(w)
		2:
			draw_string(Fonts.title(), Vector2(22, 44), "HABITANTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
			_draw_residents(Vector2(22, 66))
	draw_string(Fonts.mono(), Vector2(w - 400, PAGE.y - 10), "[1-3] onglets · [M] la carte · [Tab] fermer", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)


# ---------------------------------------------------------------- la mairie : budget, popularité, date

func _draw_town_hall(w: float) -> void:
	var state := get_tree().get_first_node_in_group("etat_partie") as GameState
	draw_string(Fonts.title(), Vector2(22, 44), "LA MAIRIE", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
	if state == null:
		return
	draw_string(Fonts.text_bold(), Vector2(22, 92), "Budget communal", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, MUTED)
	draw_string(Fonts.title(), Vector2(22, 136), GameState.format_euros(state.budget), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, INK)
	draw_string(Fonts.text_bold(), Vector2(22, 192), "Popularité", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, MUTED)
	draw_string(Fonts.title(), Vector2(22, 236), "%d %%" % roundi(state.popularity), HORIZONTAL_ALIGNMENT_LEFT, -1, 40,
		DONE if state.popularity >= state.popularity_threshold else Palette.RED)
	var bar := Rect2(Vector2(22, 252), Vector2(PAGE.x - 60, 14))
	draw_rect(bar, Color("e8e0cc"))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(state.popularity / 100.0, 0, 1), bar.size.y)),
		DONE if state.popularity >= state.popularity_threshold else Palette.RED)
	var x := PAGE.x + RING + 22
	draw_string(Fonts.title(), Vector2(x, 44), "AUJOURD'HUI", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
	_text(Fonts.text_bold(), Vector2(x, 70), GameState.long_date(state.date).capitalize(), PAGE.x - 44, 20, INK)
	draw_string(Fonts.title(), Vector2(x, 150), Ambiance.format_hour(state.hour), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, INK)
	var open := state.counter_state() == GameState.Counter.OPEN
	_text(Fonts.hand(), Vector2(x, 170), "Le secrétariat est " + ("ouvert." if open else "fermé."), PAGE.x - 44, 19, MUTED)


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
		if str(r.get("souci", "")) != "":  # ce qui le ferait changer d'avis (ticket #383)
			y += _text(Fonts.hand(), Vector2(at.x + 10, y), "» " + str(r["souci"]), PAGE.x - 54, 16, INK)
		if r.get("demande", false):  # un service qui attend qu'on ait fini le nôtre (ticket #384)
			y += _text(Fonts.hand(), Vector2(at.x + 10, y), WAITING_NOTE, PAGE.x - 54, 16, MUTED)
		y += 6.0


static func _side_objective_mine(side: SideQuests, quest: String, objective: String) -> bool:
	for st: Dictionary in (side.defs.get(quest, {}) as Dictionary).get("etapes", []):
		for o: Dictionary in st.get("objectifs", []):
			if str(o.get("id", "")) == objective:
				return SideQuests.objective_shown(o, SideQuests.my_roles())
	return true


## « Ce qu'on m'a dit » (ticket #336) : les phrases utiles des répliques, les plus récentes en haut, à relire.
func _draw_heard(at: Vector2, width: float) -> void:
	var quests := QuestEngine.current()
	var heard: Array = quests.memo if quests != null else []
	draw_string(Fonts.title(), at, "CE QU'ON M'A DIT", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, BLUE)
	var y := at.y + 18.0
	if heard.is_empty():
		_text(Fonts.hand(), Vector2(at.x, y), "Rien pour l'instant. Les habitants parlent beaucoup ; ce qui compte s'écrit ici.", width, 18, MUTED)
		return
	for i in range(heard.size() - 1, maxi(heard.size() - 8, 0) - 1, -1):
		var h := _text(Fonts.hand(), Vector2(at.x, y), "» " + str(heard[i]), width, 18, INK)
		y += h + 6.0
		if y > PAGE.y - 40.0:
			break
