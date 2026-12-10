class_name MapCard
extends Control
## La fiche d'un point de la carte (ticket #367, docs/systemes/16-la-carte.md, « Survoler, cliquer, lire la fiche ») :
## elle glisse depuis la droite de la feuille, sur un papier scotché (PaperSlip), et dit en peu de mots qui est cette
## personne, ce qu'est ce lieu ou cette chose, ce qu'il faut y faire. Son contenu se calcule à part (`content`, sans
## dessin) : les tests le lisent.
##
## Le contenu : {surtitre, titre, sous_titre, habitant (portrait : "" sans), lignes: [{etiquette, texte, couleur}]}.

const WIDTH := 330.0
const PAD := Vector2(20, 18)
const PORTRAIT := 76.0  ## (pixels) le diamètre du portrait
const ENTER := 0.25
const LEAVE := 0.18
const SLIDE := 60.0  ## (pixels) elle arrive de la droite
const INK := Color("2b2a26")
const MUTED := Color("6d5f4d")
const BLUE_INK := Color("1d4fa0")
const GOLD := Color("c9961a")
const GREEN := Color("3f8a4f")
const RED := Color("b9412c")
const STANCES := {"pour": ["Pour le rond-point", GREEN], "hesite": ["Hésite encore", MUTED],
	"contre": ["Contre le rond-point", RED]}
const MOODS := {"ami": ["Vous apprécie", GREEN], "neutre": ["Vous connaît", MUTED], "fache": ["Vous en veut", RED]}

var point := {}  ## le point montré ({} : aucun)
var data := {}  ## son contenu (`content`)
var portraits: PortraitCache
var _t := 0.0
var _leave_t := -1.0
var _refresh := 0.0
var _paras := {}


func _init() -> void:
	name = "Fiche"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func is_open() -> bool:
	return visible and _leave_t < 0.0


## Montre la fiche de ce point (une autre fiche déjà ouverte est remplacée sur place, sans repartir).
func show_point(p: Dictionary) -> void:
	var was_open := is_open()
	point = p
	data = content(p, _me())
	_paras.clear()
	if not was_open:
		_t = 0.0
	_leave_t = -1.0
	visible = true
	if portraits != null and str(data.get("habitant", "")) != "":
		portraits.request(str(data["habitant"]))
	queue_redraw()


func close() -> void:
	if is_open():
		_leave_t = 0.0


## Où en est l'entrée (0 à 1).
func shown() -> float:
	if _leave_t >= 0.0:
		return 1.0 - UiMotion.ease_in(clampf(_leave_t / LEAVE, 0.0, 1.0))
	return UiMotion.ease_out(clampf(_t / ENTER, 0.0, 1.0))


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _leave_t >= 0.0:
		_leave_t += delta
		if _leave_t >= LEAVE:
			visible = false
			point = {}
			_leave_t = -1.0
	_refresh += delta
	if _refresh >= 1.0 and is_open():  # (l'habitant marche, l'heure tourne : la fiche suit)
		_refresh = 0.0
		data = content(point, _me())
		_paras.clear()
	queue_redraw()


## La hauteur qu'aura la fiche (selon son contenu).
func card_height() -> float:
	var h := PAD.y + 16.0 + 6.0
	h += maxf(_title_block(), PORTRAIT if str(data.get("habitant", "")) != "" else 0.0) + 14.0
	for l: Dictionary in data.get("lignes", []):
		h += 16.0 + _para(str(l["texte"]), 15).get_size().y + 10.0
	return h + 34.0 + PAD.y


func _title_block() -> float:
	var h := _para_title().get_size().y
	if str(data.get("sous_titre", "")) != "":
		h += 4.0 + _para(str(data["sous_titre"]), 17, Fonts.hand(), _title_width()).get_size().y
	return h


func _title_width() -> float:
	return WIDTH - PAD.x * 2.0 - (PORTRAIT + 14.0 if str(data.get("habitant", "")) != "" else 0.0)


func _para(text: String, font_size: int, font: Font = null, width := -1.0) -> TextParagraph:
	var f := font if font != null else Fonts.text()
	var w := width if width > 0.0 else WIDTH - PAD.x * 2.0
	var key := "%s|%d|%s|%d" % [text, font_size, f.get_instance_id(), int(w)]
	if not _paras.has(key):
		var p := TextParagraph.new()
		p.width = w
		p.add_string(text, f, font_size)
		_paras[key] = p
	return _paras[key]


func _para_title() -> TextParagraph:
	return _para(str(data.get("titre", "")), 24, Fonts.title(), _title_width())


func _draw() -> void:
	if data.is_empty():
		return
	var k := shown()
	var a := clampf(k * 1.3, 0.0, 1.0)
	draw_set_transform(Vector2((1.0 - k) * SLIDE, 0))
	var r := Rect2(Vector2.ZERO, Vector2(WIDTH, size.y))
	PaperSlip.draw_slip(self, r, a)
	var x := PAD.x
	var y := PAD.y
	draw_string(Fonts.mono_bold(), Vector2(x + 26, y + 11), str(data.get("surtitre", "")), HORIZONTAL_ALIGNMENT_LEFT,
		WIDTH - PAD.x * 2.0 - 26, 11, Color(MUTED, a))
	y += 16.0 + 6.0
	var tx := x
	var who := str(data.get("habitant", ""))
	if who != "":
		_draw_portrait(Vector2(x + PORTRAIT / 2.0, y + PORTRAIT / 2.0), who, a)
		tx += PORTRAIT + 14.0
	_para_title().draw(get_canvas_item(), Vector2(tx, y), Color(INK, a))
	var ty := y + _para_title().get_size().y + 4.0
	if str(data.get("sous_titre", "")) != "":
		_para(str(data["sous_titre"]), 17, Fonts.hand(), _title_width()).draw(get_canvas_item(), Vector2(tx, ty), Color(MUTED, a))
	y += maxf(_title_block(), PORTRAIT if who != "" else 0.0) + 14.0
	for l: Dictionary in data.get("lignes", []):
		draw_line(Vector2(x, y - 5), Vector2(WIDTH - PAD.x, y - 5), Color(MUTED, 0.18 * a), 1.0)
		draw_string(Fonts.mono_bold(), Vector2(x, y + 10), str(l["etiquette"]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1,
			10, Color(MUTED, a))
		y += 16.0
		var p := _para(str(l["texte"]), 15)
		p.draw(get_canvas_item(), Vector2(x, y), Color(l.get("couleur", INK), a))
		y += p.get_size().y + 10.0
	var foot := "Entrée : y aller · Échap : fermer"  # (la destination, ticket #368 ; d'ici là, l'épingle)
	draw_string(Fonts.mono(), Vector2(x, size.y - PAD.y - 2), foot, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, 0.75 * a))
	draw_set_transform(Vector2.ZERO)


## Le portrait : le vrai visage rendu (PortraitCache) dans un médaillon ; en attendant (ou sans écran), ses initiales.
func _draw_portrait(c: Vector2, who: String, a: float) -> void:
	var rad := PORTRAIT / 2.0
	draw_circle(c + Vector2(1, 3), rad + 2.0, Color(0, 0, 0, 0.15 * a))
	draw_circle(c, rad + 2.5, Color(Color.WHITE, a))
	var tex := portraits.get_portrait(who) if portraits != null else null
	if tex != null:
		draw_circle(c, rad, Color("dfe8ee", a))
		draw_texture_rect(tex, Rect2(c - Vector2(rad, rad), Vector2(rad, rad) * 2.0), false, Color(1, 1, 1, a))
		draw_arc(c, rad + 1.0, 0, TAU, 48, Color(INK, 0.4 * a), 1.2, true)  # (le médaillon : la texture est déjà ronde)
	else:
		var h := Residents.by_id(who)
		var color := Color(str((h.get("apparence", {}) as Dictionary).get("corps", "7a9cc6")))
		draw_circle(c, rad, Color(color, a))
		var initials := ""
		for part in str(h.get("nom", who)).split(" ", false):
			initials += part.substr(0, 1)
		var w := Fonts.title().get_string_size(initials.substr(0, 2), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(Fonts.title(), c + Vector2(-w / 2.0, 10), initials.substr(0, 2), HORIZONTAL_ALIGNMENT_LEFT, -1, 28,
			Color(Color.WHITE, a))


func _me() -> Player:
	if not is_inside_tree():
		return null
	for p in get_tree().get_nodes_in_group("player"):
		if (p as Player).is_local():
			return p
	return null


# ---------------------------------------------------------------- le contenu

## Le contenu de la fiche d'un point (sans dessin ; lit les quêtes, les relations et l'heure s'ils existent).
static func content(p: Dictionary, me: Player = null) -> Dictionary:
	var sorte := str(p.get("sorte", ""))
	var who := str(p.get("habitant", ""))
	if who != "":
		var c := resident_content(who, me)
		if sorte == "mission":
			c["surtitre"] = "LA MISSION · " + str(c["surtitre"])
			(c["lignes"] as Array).push_front({"etiquette": "À faire", "texte": str(p.get("nom", "")), "couleur": GOLD.darkened(0.25)})
		return c
	match sorte:
		"mission":
			var q := QuestEngine.current()
			var step := str(q.current_step().get("titre", "")) if q != null and not q.quest.is_empty() else ""
			var lines: Array = [{"etiquette": "À faire", "texte": str(p.get("nom", "")), "couleur": INK}]
			var where := place_of(p.get("monde", Vector3.ZERO))
			if not where.is_empty():
				lines.append({"etiquette": "Où", "texte": _upper_first(str(where.get("ou", ""))), "couleur": INK})
			return {"surtitre": "LA MISSION", "titre": step if step != "" else "La mission", "sous_titre": "", "habitant": "",
				"lignes": lines}
		"quete", "moment":
			var side := SideQuests.current()
			var id := str(p.get("quete", ""))
			var lines: Array = []
			if side != null and side.defs.has(id):
				var e := SideQuests.entry_for(side.defs[id], side.states.get(id, {}), SideQuests.my_roles())
				for o: Dictionary in e["objectifs"]:
					if not bool(o["fait"]):
						lines.append({"etiquette": "À faire", "texte": str(o["texte"]), "couleur": INK})
			return {"surtitre": "VOS MOMENTS" if sorte == "moment" else "LA QUÊTE D'UN HABITANT", "titre": str(p.get("nom", "")),
				"sous_titre": "", "habitant": "", "lignes": lines}
		"lieu":
			return place_content(MapPoints.lieu(str(p.get("lieu", ""))))
		"chose":
			var ch: Dictionary = (MapPoints.data().get("choses", {}) as Dictionary).get(str(p.get("chose", "")), {})
			var lines: Array = [{"etiquette": "Ce que c'est", "texte": str(ch.get("description", "")), "couleur": INK}]
			var where := place_of(p.get("monde", Vector3.ZERO))
			if not where.is_empty():
				lines.append({"etiquette": "Où", "texte": _upper_first(str(where.get("ou", ""))), "couleur": INK})
			return {"surtitre": "UNE CHOSE DU VILLAGE", "titre": str(ch.get("nom", p.get("nom", ""))), "sous_titre": "",
				"habitant": "", "lignes": lines}
		"joueur":
			return {"surtitre": "L'ÉQUIPE MUNICIPALE", "titre": str(p.get("nom", "")), "sous_titre": "", "habitant": "",
				"lignes": [{"etiquette": "Où", "texte": _upper_first(str(place_of(p.get("monde", Vector3.ZERO)).get("ou", "dans le village"))), "couleur": INK}]}
	return {"surtitre": "", "titre": str(p.get("nom", "")), "sous_titre": "", "habitant": "", "lignes": []}


## La fiche d'un habitant : son métier, son avis sur le projet et sur nous, sa quête, où il est à cette heure-ci.
static func resident_content(who: String, me: Player = null) -> Dictionary:
	var h := Residents.by_id(who)
	var lines: Array = []
	var rel := Relations.current()
	if rel != null and Relations.project_in_progress():
		var st: Array = STANCES.get(rel.stance(who), STANCES["hesite"])
		lines.append({"etiquette": "Le projet", "texte": str(st[0]), "couleur": st[1]})
		var met := rel.table.has("%s:%d" % [who, rel.place_of(me.peer_id) if me != null else 1])
		if rel.stance(who) != "pour" and met and str(h.get("souci", "")) != "":  # ce qui le ferait changer d'avis (#383)
			lines.append({"etiquette": "Son souci", "texte": _upper_first(str(h["souci"])), "couleur": INK})
	var side := SideQuests.current()
	if side != null and side.waiting_for(who) != "":  # un service qu'il garde pour plus tard (ticket #384)
		lines.append({"etiquette": "Une demande", "texte": "A quelque chose à vous demander", "couleur": INK})
	if rel != null:
		var place := rel.place_of(me.peer_id) if me != null else 1
		if rel.table.has("%s:%d" % [who, place]):
			var mood: Array = MOODS.get(Relations.mood(int(rel.get_relation(who, place)["sympathie"])), MOODS["neutre"])
			lines.append({"etiquette": "Vous", "texte": str(mood[0]), "couleur": mood[1]})
		else:
			lines.append({"etiquette": "Vous", "texte": "Ne vous connaît pas encore", "couleur": MUTED})
	var quest := quest_of(who)
	if quest != "":
		lines.append({"etiquette": "Sa demande", "texte": quest, "couleur": BLUE_INK})
	var hour := Days.current().state.hour if Days.current() != null and Days.current().state != null else 10.0
	var npc_at := _npc_position(who)
	lines.append({"etiquette": "En ce moment", "texte": whereabouts(h, hour, npc_at), "couleur": INK})
	return {"surtitre": "HABITANT", "titre": str(h.get("nom", who)), "sous_titre": _upper_first(str(h.get("metier", ""))),
		"habitant": who, "lignes": lines}


## La fiche d'un lieu : sa phrase, ce qu'on y fait, qui y est en ce moment.
static func place_content(l: Dictionary) -> Dictionary:
	var lines: Array = [{"etiquette": "Le lieu", "texte": str(l.get("description", "")), "couleur": INK}]
	if str(l.get("faire", "")) != "":
		lines.append({"etiquette": "On peut y", "texte": str(l["faire"]), "couleur": INK})
	var here: Array = people_at(l)
	lines.append({"etiquette": "En ce moment", "texte": (", ".join(here) if not here.is_empty() else "Personne"),
		"couleur": INK if not here.is_empty() else MUTED})
	return {"surtitre": "LIEU", "titre": str(l.get("nom", "")), "sous_titre": "", "habitant": "", "lignes": lines}


## Où est un habitant et ce qu'il fait, à cette heure (pur sur ses données) : « Balaie, sur la Grand-Place, jusqu'à
## 12 h » ; la nuit : « À la maison, jusqu'à 7 h 30 ».
static func whereabouts(h: Dictionary, hour: float, at: Vector3) -> String:
	var night: Dictionary = h.get("nuit", {})
	if not night.is_empty() and (hour >= float(night.get("part", 24.0)) or hour < float(night.get("revient", 0.0))):
		return "À la maison, jusqu'à %s" % hour_text(float(night.get("revient", 8.0)))
	var occ: Array = h.get("occupations", [])
	var doing := ""
	var until := float(night.get("part", 24.0)) if not night.is_empty() else 24.0
	for i in occ.size():
		if float(occ[i].get("de", 0.0)) <= hour:
			doing = str(occ[i].get("faire", ""))
			until = float(occ[i + 1].get("de", until)) if i + 1 < occ.size() else until
	var verbs: Dictionary = MapPoints.data().get("activites", {})
	var text := str(verbs.get(doing, verbs.get("", "Se promène")))
	var where := place_of(at)
	text += ", " + (str(where.get("ou", "")) if not where.is_empty() else "dans le village")
	if until < 24.0:
		text += ", jusqu'à " + hour_text(until)
	return text


## « 12 h », « 13 h 30 » (pur).
static func hour_text(hour: float) -> String:
	var h := int(floor(hour))
	var m := int(round((hour - h) * 60.0))
	if m == 60:
		h += 1
		m = 0
	return "%d h" % h if m == 0 else "%d h %02d" % [h, m]


## Le lieu où se trouve ce point ({} : nulle part de nommé) : le plus proche dont il est dans le rayon (élargi un peu).
static func place_of(at: Vector3) -> Dictionary:
	var best := {}
	var best_d := INF
	for l: Dictionary in MapPoints.data().get("lieux", []):
		var c: Array = l.get("centre", [0, 0])
		var d := Vector2(at.x - float(c[0]), at.z - float(c[1])).length()
		if d <= float(l.get("rayon", 4.0)) * 1.4 and d < best_d:
			best = l
			best_d = d
	return best


## Les habitants présents dans un lieu, par leur prénom.
static func people_at(l: Dictionary) -> Array:
	var out: Array = []
	var tree := Engine.get_main_loop() as SceneTree
	var village := tree.get_first_node_in_group("village") as Village if tree != null else null
	if village == null:
		return out
	var c: Array = l.get("centre", [0, 0])
	for npc: PersonModel in village.all_npcs:
		var id := str(npc.get_meta("habitant", ""))
		var g := npc.global_position
		if id != "" and g.y > MapPoints.HIDDEN_Y and Vector2(g.x - float(c[0]), g.z - float(c[1])).length() <= float(l.get("rayon", 4.0)):
			out.append(str(Residents.by_id(id).get("nom", id)))
	return out


## La quête découverte que cet habitant a confiée, pas encore finie ("" : aucune ; on ne dévoile pas les autres).
static func quest_of(who: String) -> String:
	var side := SideQuests.current()
	if side == null:
		return ""
	for id: String in side.discovered:
		var q: Dictionary = side.defs.get(id, {})
		if str((q.get("decouverte", {}) as Dictionary).get("habitant", "")) == who \
				and not bool((side.states.get(id, {}) as Dictionary).get("finie", false)):
			return str(q.get("titre", id))
	return ""


static func _npc_position(who: String) -> Vector3:
	var tree := Engine.get_main_loop() as SceneTree
	var village := tree.get_first_node_in_group("village") as Village if tree != null else null
	if village != null:
		for npc: PersonModel in village.all_npcs:
			if str(npc.get_meta("habitant", "")) == who:
				return npc.global_position
	var at: Array = (Residents.by_id(who).get("lieu", {}) as Dictionary).get("position", [0, 0])
	return Vector3(float(at[0]), 0, float(at[1]))


static func _upper_first(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if s != "" else s
