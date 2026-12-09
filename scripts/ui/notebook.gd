class_name Notebook
extends Control
## Le carnet du maire (tickets #127, #273 ; docs/systemes/04-carnet-et-carte.md), touches Tab ou J : un carnet à
## spirale ouvert au milieu de l'écran, avec des intercalaires de couleur :
##   Carte      le plan du village dessiné, les joueurs, et OÙ faire ce que demande la mission (QuestEngine.targets)
##   Mission    les quêtes : la principale, puis les secondaires découvertes, cochées au fil de l'eau
##   Mairie     budget, popularité, date et heure (ils ne sont plus à l'écran en permanence, ticket #260)
##   Habitants  ceux qu'on a rencontrés et ce qu'ils pensent de nous
## Changer d'onglet : 1 à 4, flèches gauche et droite, ou clic sur un intercalaire. Le jeu continue derrière, mais
## on ne marche pas en lisant.

const PAGE := Vector2(400, 470)
const TABS: Array[String] = ["Carte", "Mission", "Mairie", "Habitants"]
const TAB_COLORS: Array[Color] = [Color("e8b84a"), Color("8fb36a"), Color("e98a6a"), Color("7fa6d6")]
const MAP_HALF := 26.0  ## la carte montre le village de -26 à 26 m (x et z)
const PLAN_INK := Color("6d5f4d")
const TARGET := Color("d8402f")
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
var _plan: ImageTexture  ## le plan du village (calculé une fois, depuis la grille des chemins)
var _pulse := 0.0
var _hits: Array = []  ## les symboles dessinés sur la carte : [{rect, monde, texte}] (clic : épingler)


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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # le plan, lissé
	add_to_group(InputMode.GROUP_MODAL)  # ouvert : le curseur pour cliquer sur la carte (ticket #275)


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
		if tab == 0:  # un symbole de la carte : l'épingler (ou désépingler)
			for h: Dictionary in _hits:
				if (h["rect"] as Rect2).has_point(local) and WorldPin.current() != null:
					var pin := WorldPin.current()
					if pin.has_pin() and pin.target.distance_to(h["monde"]) < 0.5:
						pin.clear()
					else:
						pin.pin(h["monde"], str(h["texte"]))
					queue_redraw()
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
	_pulse += delta
	if tab == 0:
		queue_redraw()  # (les cibles pulsent, les joueurs bougent)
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
			var stance := rel.stance(str(h["id"])) if Relations.project_in_progress() else ""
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
	for i in TABS.size():  # les intercalaires (celui ouvert, plus haut et plus vif)
		var r := tab_rect(i)
		if i == tab:
			r = r.grow_individual(0, 6, 0, 0)
		draw_rect(r, TAB_COLORS[i] if i == tab else TAB_COLORS[i].darkened(0.18))
		draw_string(Fonts.heading(), r.position + Vector2(10, 24), "%d  %s" % [i + 1, TABS[i].to_upper()], HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
			INK if i == tab else Color(INK, 0.6))
	match tab:
		0:
			_draw_map(Rect2(Vector2(14, 14), Vector2(w - 28, PAGE.y - 28)))
		1:
			draw_string(Fonts.title(), Vector2(22, 44), "LA MISSION", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
			_draw_quests(Vector2(22, 66))
			draw_string(Fonts.title(), Vector2(PAGE.x + RING + 22, 44), "OÙ ALLER", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
			_text(Fonts.hand(), Vector2(PAGE.x + RING + 22, 66), "Chaque point rouge de la carte (onglet 1) est un endroit où avancer la mission. Rien ne presse : les habitants aussi ont besoin de vous.", PAGE.x - 44, 19, INK)
			_draw_heard(Vector2(PAGE.x + RING + 22, 190), PAGE.x - 44)
		2:
			_draw_town_hall(w)
		3:
			draw_string(Fonts.title(), Vector2(22, 44), "HABITANTS", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, BLUE)
			_draw_residents(Vector2(22, 66))
	draw_string(Fonts.mono(), Vector2(w - 400, PAGE.y - 10), "clic : épingler · [1-4] onglets · [Tab] fermer", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)


# ---------------------------------------------------------------- la carte (ticket #273)

## Le monde (x, z) vers la carte (pur).
static func map_point(world: Vector3, area: Rect2) -> Vector2:
	var side := minf(area.size.x, area.size.y)
	var origin := area.position + (area.size - Vector2(side, side)) / 2.0
	return origin + Vector2((world.x + MAP_HALF) / (2.0 * MAP_HALF), (world.z + MAP_HALF) / (2.0 * MAP_HALF)) * side


func _draw_map(area: Rect2) -> void:
	var village := get_tree().get_first_node_in_group("village") as Village
	if village == null:
		return
	var side := minf(area.size.x, area.size.y)
	var square := Rect2(area.position + (area.size - Vector2(side, side)) / 2.0, Vector2(side, side))
	draw_circle(square.get_center(), side / 2.0 * 0.995, Color("efe6cf"))  # le village, rond comme sur un plan
	var road := Color("c9bda3")
	var rw := Village.ROAD_W / (2.0 * MAP_HALF) * side
	var a := map_point(Vector3(-MAP_HALF, 0, Village.ROAD_Z), area)
	var b := map_point(Vector3(MAP_HALF, 0, Village.ROAD_Z), area)
	draw_line(a, b, road, rw)
	draw_line(map_point(Vector3(Village.ROAD_X, 0, -MAP_HALF), area), map_point(Vector3(Village.ROAD_X, 0, MAP_HALF), area), road, rw)
	if _plan == null:
		var nav := NavGrid.build(village, false)  # (sans les habitants : un plan, pas une photo)
		_plan = ImageTexture.create_from_image(nav.plan_image(PLAN_INK))
	var plan_rect := Rect2(map_point(Vector3(-NavGrid.HALF, 0, -NavGrid.HALF), area), Vector2.ZERO)
	plan_rect.end = map_point(Vector3(NavGrid.HALF, 0, NavGrid.HALF), area)
	draw_texture_rect(_plan, plan_rect, false, Color(1, 1, 1, 0.75))
	for n: String in village.buildings:  # les lieux, en toutes lettres
		var bd: Node3D = village.buildings[n]
		_map_label(map_point(bd.global_position, area), PLACE_NAMES.get(n, n))
	_map_label(map_point(Vector3(0, 0, -6.5), area), "Mairie")
	_map_label(map_point(Vector3(Village.ROAD_X, 0, Village.ROAD_Z + 1.6), area), "Le carrefour")
	var q := QuestEngine.current()
	var goals := _goals()  # [{texte, cibles}] : un symbole et une couleur par objectif
	var count := 0
	_hits = []
	var pin := WorldPin.current()
	for gi in goals.size():
		for at: Vector3 in goals[gi]["cibles"]:
			var mp := map_point(at, area)
			var pinned := pin != null and pin.has_pin() and Vector2(pin.target.x - at.x, pin.target.z - at.z).length() < 0.5
			if pinned:  # l'épingle : un anneau autour du symbole
				draw_arc(mp, 13.0, 0, TAU, 24, Color("2a2118"), 2.5)
			_marker(mp, int(goals[gi]["forme"]), (1.4 if pinned else 1.0) + 0.25 * sin(_pulse * 4.0 + count))
			_hits.append({"rect": Rect2(mp - Vector2(12, 12), Vector2(24, 24)), "monde": at, "texte": goals[gi]["texte"]})
			count += 1
	for pl in get_tree().get_nodes_in_group("player"):
		var player := pl as Player
		if player == null:
			continue
		var p := map_point(player.global_position, area)
		var color: Color = PLAYER_COLORS[player.slot % PLAYER_COLORS.size()]
		draw_circle(p, 8.0, Color.WHITE)
		draw_circle(p, 6.0, color)
		if player.is_local():
			draw_string(Fonts.heading(), p + Vector2(10, 5), "Vous", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	# la légende, en bas à gauche : un objectif par ligne, avec son symbole
	var lx := area.position.x + 8.0
	var ly := area.end.y - 14.0 - 26.0 * maxf(goals.size() - 1, 0)
	if goals.is_empty():
		draw_string(Fonts.hand(), Vector2(lx + 18, ly + 6), "Rien à faire ici pour la mission : profitez-en !",
			HORIZONTAL_ALIGNMENT_LEFT, area.size.x - 40, 19, INK)
	for gi in goals.size():
		_marker(Vector2(lx + 7, ly + 26.0 * gi), int(goals[gi]["forme"]), 1.0)
		draw_string(Fonts.hand(), Vector2(lx + 22, ly + 26.0 * gi + 6), str(goals[gi]["texte"]), HORIZONTAL_ALIGNMENT_LEFT,
			PAGE.x - 60, 19, INK)


const GOAL_COLORS: Array[Color] = [Color("e0a92e"), Color("d8402f"), Color("2d55a5"), Color("e8712a")]


## Le symbole d'un objectif : carré, rond, losange (et sa couleur), un peu plus gros quand il pulse.
func _marker(at: Vector2, kind: int, scale: float) -> void:
	var c := GOAL_COLORS[kind % GOAL_COLORS.size()]
	var r := 5.0 * scale
	match kind:
		3:  # un moment de son rôle (ticket #295) : une étoile orange
			var outer := PackedVector2Array()
			var inner := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + i * PI / 5.0
				var k := 1.0 if i % 2 == 0 else 0.45
				outer.append(at + Vector2(cos(a), sin(a)) * (r + 3.0) * k * 1.25)
				inner.append(at + Vector2(cos(a), sin(a)) * (r + 1.0) * k * 1.25)
			draw_colored_polygon(outer, Color.WHITE)
			draw_colored_polygon(inner, c)
		0:
			draw_rect(Rect2(at - Vector2(r + 2, r + 2), Vector2(r + 2, r + 2) * 2), Color.WHITE)
			draw_rect(Rect2(at - Vector2(r, r), Vector2(r, r) * 2), c)
		1:
			draw_circle(at, r + 2.0, Color.WHITE)
			draw_circle(at, r, c)
		2:
			var pts := PackedVector2Array([at + Vector2(0, -r - 2), at + Vector2(r + 2, 0), at + Vector2(0, r + 2), at + Vector2(-r - 2, 0)])
			draw_colored_polygon(pts, Color.WHITE)
			draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)]), c)


## Les objectifs pas encore faits de l'étape qui ont un lieu : [{texte, cibles}] ; en dernier, les demandes des
## habitants (quêtes secondaires découvertes), toutes ensemble sous un même symbole (losange bleu).
func _goals() -> Array:
	var out := []
	var q := QuestEngine.current()
	if q != null:
		for o: Dictionary in q.current_step().get("objectifs", []):
			var id := str(o.get("id", ""))
			if not q.done.has(id) and q.targets.has(id):
				out.append({"texte": str(o.get("texte", "")), "cibles": q.targets[id], "forme": mini(out.size(), 1)})
	var side := SideQuests.current()
	var spots: Array = []
	var names: Array = []
	var moments: Array = []
	if side != null:
		for id: String in side.targets:
			if SideQuests.is_moments(side.defs.get(id, {})):  # ses moments à lui (ticket #295), sous une étoile
				for oid: String in side.targets[id]["cibles"]:
					if _side_objective_mine(side, id, oid):
						moments.append_array(side.targets[id]["cibles"][oid])
				continue
			names.append(str(side.targets[id]["titre"]))
			for oid: String in side.targets[id]["cibles"]:
				spots.append_array(side.targets[id]["cibles"][oid])
	if not spots.is_empty():
		out.append({"texte": "Les demandes des habitants : " + ", ".join(names), "cibles": spots, "forme": 2})
	if not moments.is_empty():
		out.append({"texte": "Vos moments", "cibles": moments, "forme": 3})
	return out.filter(func(g: Dictionary) -> bool: return not (g["cibles"] as Array).is_empty())


const PLAYER_COLORS: Array[Color] = [Color("2d55a5"), Color("c8372d"), Color("3f8a4f"), Color("d9a441")]
const PLACE_NAMES := {"Eglise": "Église", "Boulangerie": "Boulangerie", "Cafe": "Café-tabac"}


func _map_label(at: Vector2, text: String) -> void:
	var font := Fonts.heading()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, at - Vector2(w / 2.0, -4), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(INK, 0.8))


## Le premier objectif pas encore fait de la mission (ce que montrent les points rouges).
func _current_goal() -> String:
	var q := QuestEngine.current()
	if q == null:
		return ""
	for o: Dictionary in q.current_step().get("objectifs", []):
		var id := str(o.get("id", ""))
		if not q.done.has(id) and q.targets.has(id):
			return str(o.get("texte", ""))
	return ""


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
