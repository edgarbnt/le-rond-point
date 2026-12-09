class_name UiAudit
extends RefCounted
## Le vérificateur d'interface (ticket #253, docs/qualite.md) : deux éléments d'interface visibles ne se chevauchent
## jamais, rien ne sort de l'écran, les bulles des habitants ne se chevauchent pas entre elles.
##
##   var r := UiAudit.audit(get_viewport())     {"ecran": [l, h], "elements": [...], "defauts": [...]}
##   UiAudit.report_text(r)                     le rapport lisible (une ligne par défaut)
##
## Ce qu'est un « élément d'interface » (sans liste à tenir à jour) : chaque Control visible posé directement dans un
## CanvasLayer du jeu. Les simples conteneurs de mise en page (Control nu, BoxContainer, CenterContainer…) ne comptent
## pas : on regarde leurs enfants. Un élément peut préciser ce qu'il dessine vraiment, et le vérificateur ne connaît
## aucun élément par son nom : tout passe par des marques posées par l'élément lui-même.
##
## - `UiAudit.mark(c, UiAudit.VEIL)` : un voile ou un fond plein écran voulu (tuto, écran de dialogue, cinématique,
##   menu). Il n'est pas un élément ; ce qui est dessiné avant lui (dessous) passe à l'arrière-plan : on vérifie
##   chaque plan à part (le dessous d'un voile n'est pas comparé au dessus).
## - `UiAudit.mark(c, UiAudit.BUBBLE)` : une bulle d'habitant (défaut « bulles » si deux bulles se chevauchent).
## - `UiAudit.mark(c, UiAudit.GROUP)` : un conteneur dont on vérifie les enfants un par un.
## - `UiAudit.mark(c, UiAudit.IGNORED)` : hors vérification (affichage de débogage F3).
## - `UiAudit.set_shapes(c, func() -> Array: ...)` : les rectangles réellement dessinés (repère local du Control),
##   pour un Control plein écran qui ne dessine qu'une carte. [] : il ne dessine rien en ce moment.
##
## Un élément est visible s'il l'est dans l'arbre, que son CanvasLayer l'est, et que son opacité dépasse MIN_ALPHA.
## Les rectangles sont tournés avec l'élément (post-it penché) et comparés exactement (axes séparateurs) ; un
## chevauchement compte au-delà de TOLERANCE pixels d'interface (base 1280 × 720).

const META := "ui_audit"
const META_SHAPES := "ui_audit_formes"
## Un élément qui cède aux bulles (les pastilles de touche, ticket #335) : c'est lui qui s'écarte des bulles, elles ne
## s'écartent pas de lui (sinon les deux se poursuivent au-dessus d'une même tête).
const META_YIELDS := "cede_aux_bulles"
const ELEMENT := ""
const VEIL := "voile"
const BUBBLE := "bulle"
const GROUP := "conteneur"
const IGNORED := "ignorer"
const TOLERANCE := 2.0  ## pixels d'interface : en dessous, deux éléments qui se frôlent ne se chevauchent pas
const EDGE_TOLERANCE := 1.0  ## dépasser du bord d'un pixel ne compte pas (arrondis)
const MIN_ALPHA := 0.05

const OVERLAP := "chevauchement"
const BUBBLES := "bulles"
const OFF_SCREEN := "hors_ecran"


## Pose une marque (VEIL, BUBBLE, GROUP, IGNORED ; ELEMENT l'enlève).
static func mark(item: CanvasItem, kind: String) -> void:
	if kind != ELEMENT:
		item.set_meta(META, kind)
	elif item.has_meta(META):
		item.remove_meta(META)


## Ce que dessine vraiment ce Control : `shapes` renvoie des Rect2 dans son repère local.
static func set_shapes(item: Control, shapes: Callable) -> void:
	item.set_meta(META_SHAPES, shapes)


# ---------------------------------------------------------------- géométrie (pure)

## Les quatre coins d'un rectangle, transformé (rotation, échelle, position).
static func quad(xform: Transform2D, r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([xform * r.position, xform * Vector2(r.end.x, r.position.y), xform * r.end,
		xform * Vector2(r.position.x, r.end.y)])


## De combien deux polygones convexes s'interpénètrent (axes séparateurs) : > 0, la profondeur du chevauchement ;
## <= 0, ils sont séparés (de cette distance au moins).
static func penetration(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var depth := INF
	for poly: PackedVector2Array in [a, b]:
		for i in poly.size():
			var edge := poly[(i + 1) % poly.size()] - poly[i]
			if edge.length_squared() < 0.000001:
				continue
			var axis := edge.orthogonal().normalized()
			var ra := _project(a, axis)
			var rb := _project(b, axis)
			depth = minf(depth, minf(ra.y, rb.y) - maxf(ra.x, rb.x))
	return depth if depth != INF else 0.0


## De combien un polygone sort de l'écran (0 : il est dedans).
static func outside(poly: PackedVector2Array, screen: Rect2) -> float:
	var worst := 0.0
	for p in poly:
		worst = maxf(worst, maxf(maxf(screen.position.x - p.x, p.x - screen.end.x), maxf(screen.position.y - p.y, p.y - screen.end.y)))
	return worst


## Le rectangle droit qui contient le polygone.
static func bounds(poly: PackedVector2Array) -> Rect2:
	if poly.is_empty():
		return Rect2()
	var r := Rect2(poly[0], Vector2.ZERO)
	for p in poly:
		r = r.expand(p)
	return r


## Les défauts d'une liste d'éléments (pure). Chaque élément : {"nom", "type" (ELEMENT ou BUBBLE), "plan" (int),
## "coins" (PackedVector2Array)}. Renvoie [{"defaut", "a", "b", "profondeur"}] ("b" vide pour « hors écran »).
static func find_defects(elements: Array, screen: Rect2, tolerance := TOLERANCE) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in elements.size():
		var a: Dictionary = elements[i]
		var off := outside(a["coins"], screen)
		if off > EDGE_TOLERANCE:
			out.append({"defaut": OFF_SCREEN, "a": a["nom"], "b": "", "profondeur": snappedf(off, 0.1)})
		for j in range(i + 1, elements.size()):
			var b: Dictionary = elements[j]
			if int(a["plan"]) != int(b["plan"]):
				continue
			var d := penetration(a["coins"], b["coins"])
			if d > tolerance:
				var both := str(a["type"]) == BUBBLE and str(b["type"]) == BUBBLE
				out.append({"defaut": BUBBLES if both else OVERLAP, "a": a["nom"], "b": b["nom"], "profondeur": snappedf(d, 0.1)})
	return out


static func _project(poly: PackedVector2Array, axis: Vector2) -> Vector2:
	var lo := INF
	var hi := -INF
	for p in poly:
		var d := p.dot(axis)
		lo = minf(lo, d)
		hi = maxf(hi, d)
	return Vector2(lo, hi)


# ---------------------------------------------------------------- dans le jeu

## Vérifie l'interface affichée dans ce viewport, tout de suite.
static func audit(viewport: Viewport) -> Dictionary:
	var screen := viewport.get_visible_rect()
	var elements := collect(viewport)
	var defects := find_defects(elements, screen)
	var listed := []
	for e: Dictionary in elements:
		var r := bounds(e["coins"])
		listed.append({"nom": e["nom"], "type": e["type"], "plan": e["plan"],
			"rect": [snappedf(r.position.x, 0.1), snappedf(r.position.y, 0.1), snappedf(r.size.x, 0.1), snappedf(r.size.y, 0.1)]})
	var win := viewport.get_window() if viewport is Window else null
	return {"ecran": [screen.size.x, screen.size.y], "fenetre": [win.size.x, win.size.y] if win != null else [0, 0],
		"elements": listed, "defauts": defects}


## Les éléments visibles, dans l'ordre où ils sont dessinés (couche par couche), avec leur plan.
## `min_alpha` : en dessous, l'élément ne compte pas (les bulles évitent aussi ce qui commence son entrée : -1).
static func collect(viewport: Viewport, min_alpha := MIN_ALPHA) -> Array[Dictionary]:
	var layers: Array[CanvasLayer] = []
	for n in viewport.find_children("*", "CanvasLayer", true, false):
		var l := n as CanvasLayer
		if l.get_viewport() == viewport and l.visible and _ancestors_visible(l):
			layers.append(l)
	var order := {}
	for i in layers.size():
		order[layers[i]] = i
	layers.sort_custom(func(a: CanvasLayer, b: CanvasLayer) -> bool:
		return a.layer < b.layer or (a.layer == b.layer and int(order[a]) < int(order[b])))
	var out: Array[Dictionary] = []
	var plane := [0]
	for l in layers:
		for c in l.get_children():
			if c is Control:
				_visit(c as Control, l, out, plane, min_alpha)
	return out


## Ce que les bulles des habitants (couche `bubble_layer`) évitent : les rectangles droits (coordonnées d'interface)
## des éléments visibles dessinés au-dessus d'elles, dans le même plan (pas ceux posés sur un voile).
static func obstacles(viewport: Viewport, bubble_layer: int) -> Array[Rect2]:
	var out: Array[Rect2] = []
	# (un élément qui commence son entrée, encore transparent, compte déjà : la bulle s'écarte avant qu'il se voie ;
	# la fiche cartonnée revenait sur une bulle après un dialogue en grand, essai du chapitre du 04/12)
	var elements := collect(viewport, -1.0)
	var plane := -1
	for e: Dictionary in elements:
		if str(e["type"]) == BUBBLE and int(e["couche"]) == bubble_layer:
			plane = int(e["plan"])
			break
	for e: Dictionary in elements:
		if str(e["type"]) != BUBBLE and int(e["couche"]) > bubble_layer and int(e["plan"]) == plane and not e.get("cede", false):
			var r := bounds(e["coins"])
			out.append(r)
			# (un élément qui glisse encore vers sa place, UiMotion : la bulle évite aussi sa place d'arrivée ; une ligne
			# de la liste des actions glissait sous une bulle placée juste avant, joueur virtuel, ticket #295)
			var slide: Vector2 = e.get("glisse", Vector2.ZERO)
			if slide != Vector2.ZERO:
				out.append(Rect2(r.position - slide, r.size))
	return out


## Le glissement d'entrée ou de sortie en cours (UiMotion) d'un élément et de ses parents : sa place d'arrivée est à
## sa position moins ce décalage.
static func _sliding(c: CanvasItem) -> Vector2:
	var total := Vector2.ZERO
	var n: Node = c
	while n is CanvasItem:
		total += UiMotion.offset(n as CanvasItem)
		n = n.get_parent()
	return total


## Le rapport lisible : une ligne par défaut (vide : aucun défaut).
static func report_text(result: Dictionary) -> String:
	var lines := PackedStringArray()
	for d: Dictionary in result.get("defauts", []):
		match str(d["defaut"]):
			OFF_SCREEN: lines.append("hors de l'écran : %s (%s px)" % [d["a"], d["profondeur"]])
			BUBBLES: lines.append("bulles qui se chevauchent : %s / %s (%s px)" % [d["a"], d["b"], d["profondeur"]])
			_: lines.append("chevauchement : %s / %s (%s px)" % [d["a"], d["b"], d["profondeur"]])
	return "\n".join(lines)


## Vérifie, écrit le rapport dans le journal et dans `json_path` (s'il est donné). Renvoie le résultat.
static func audit_and_report(viewport: Viewport, json_path := "", label := "") -> Dictionary:
	var r := audit(viewport)
	var win: Array = r["fenetre"]
	var where := "%s%dx%d" % [label + " · " if label != "" else "", int(win[0]), int(win[1])]
	var defects: Array = r["defauts"]
	if defects.is_empty():
		Log.info("interface", "Vérification (%s) : %d élément(s), aucun défaut" % [where, (r["elements"] as Array).size()])
	else:
		Log.warn("interface", "Vérification (%s) : %d défaut(s)\n%s" % [where, defects.size(), report_text(r)])
	if json_path != "":
		var f := FileAccess.open(json_path, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(r, "\t"))
	return r


## La capture d'écran vérifiée (`--screenshot`) : l'image (sauf sans écran), la vérification à côté
## (`capture.interface.json`, et `capture.interface.png` avec les défauts entourés s'il y en a), puis la même
## vérification aux autres tailles d'écran demandées (`sizes` : « 1920x1080 »… ; la fenêtre est redimensionnée).
## Renvoie le nombre de défauts trouvés.
static func capture(viewport: Viewport, path: String, sizes: PackedStringArray = []) -> int:
	var headless := DisplayServer.get_name() == "headless"
	if not headless:
		await RenderingServer.frame_post_draw
	var base := path.get_basename()
	var results := [audit_and_report(viewport, "", path.get_file())]
	if not headless:
		var image := viewport.get_texture().get_image()
		image.save_png(path)
		Log.info("outils", "Capture enregistrée : " + path)
		if not (results[0]["defauts"] as Array).is_empty():
			draw_defects(image, results[0], image.get_width() / maxf(1.0, float(results[0]["ecran"][0])))
			image.save_png(base + ".interface.png")
	var win := viewport.get_window() if viewport is Window else null
	for s in sizes:
		var want := parse_size(s)
		if win == null or want == Vector2i.ZERO or want == win.size:
			continue
		win.size = want
		for _i in 3:  # la mise en page suit (ancres, bulles qui glissent à leur place)
			await viewport.get_tree().process_frame
		results.append(audit_and_report(viewport, "", path.get_file()))
	var count := 0
	for r: Dictionary in results:
		count += (r["defauts"] as Array).size()
	var f := FileAccess.open(base + ".interface.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"capture": path.get_file().get_basename(), "resultats": results}, "\t"))
	return count


## « 1920x1080 » → Vector2i(1920, 1080) ; ZERO si illisible.
static func parse_size(text: String) -> Vector2i:
	var parts := text.strip_edges().split("x")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i.ZERO
	return Vector2i(int(parts[0]), int(parts[1]))


## Dessine les défauts sur une capture (rouge : chevauchement et bulles, orange : hors de l'écran) ; `scale` :
## pixels de l'image par pixel d'interface.
static func draw_defects(image: Image, result: Dictionary, scale: float) -> void:
	var rects := {}
	for e: Dictionary in result.get("elements", []):
		var a: Array = e["rect"]
		rects[e["nom"]] = Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	for d: Dictionary in result.get("defauts", []):
		var color := Color("ff8c00") if str(d["defaut"]) == OFF_SCREEN else Color("e0201b")
		for key in ["a", "b"]:
			if rects.has(d[key]):
				var r: Rect2 = rects[d[key]]
				_outline(image, Rect2(r.position * scale, r.size * scale), color)


static func _outline(image: Image, r: Rect2, color: Color) -> void:
	var full := Rect2i(Vector2i.ZERO, image.get_size())
	var x0 := int(r.position.x)
	var y0 := int(r.position.y)
	var x1 := int(r.end.x)
	var y1 := int(r.end.y)
	for band: Rect2i in [Rect2i(x0, y0, x1 - x0, 3), Rect2i(x0, y1 - 3, x1 - x0, 3), Rect2i(x0, y0, 3, y1 - y0), Rect2i(x1 - 3, y0, 3, y1 - y0)]:
		var clipped := band.intersection(full)
		if clipped.size.x > 0 and clipped.size.y > 0:
			image.fill_rect(clipped, color)


static func _visit(c: Control, layer: CanvasLayer, out: Array[Dictionary], plane: Array, min_alpha := MIN_ALPHA) -> void:
	if not c.is_visible_in_tree() or _alpha(c) < min_alpha:
		return
	var kind := str(c.get_meta(META, ELEMENT))
	if kind == IGNORED:
		return
	var shapes: Array = []
	var has_shapes := c.has_meta(META_SHAPES)
	if has_shapes:
		shapes = (c.get_meta(META_SHAPES) as Callable).call()
	if kind == VEIL:
		plane[0] += 1  # ce qui est dessous passe à l'arrière-plan
	if kind == GROUP or (kind == ELEMENT and not has_shapes and _is_layout(c)):
		for child in c.get_children():
			if child is Control and not (child as Control).top_level:
				_visit(child as Control, layer, out, plane, min_alpha)
		return
	if kind == VEIL and not has_shapes:
		for child in c.get_children():  # ce qui est posé sur le voile
			if child is Control:
				_visit(child as Control, layer, out, plane, min_alpha)
		return
	if not has_shapes:
		shapes = [Rect2(Vector2.ZERO, c.size)]
	var xform := c.get_global_transform_with_canvas()
	var name := "%s/%s" % [layer.name, layer.get_path_to(c)]
	for k in shapes.size():
		var r: Rect2 = shapes[k]
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		out.append({"nom": name + ("#%d" % k if shapes.size() > 1 else ""), "type": BUBBLE if kind == BUBBLE else ELEMENT,
			"plan": plane[0], "couche": layer.layer, "coins": quad(xform, r), "glisse": _sliding(c),
			"cede": c.has_meta(META_YIELDS)})


## Un simple conteneur de mise en page (qui ne dessine rien lui-même) : on regarde ses enfants.
static func _is_layout(c: Control) -> bool:
	if c.get_script() != null or not c.draw.get_connections().is_empty():
		return false
	return c.get_class() == "Control" or c is BoxContainer or c is CenterContainer or c is MarginContainer \
		or c is GridContainer or c is FlowContainer or c is AspectRatioContainer


static func _alpha(c: CanvasItem) -> float:
	var a := 1.0
	var n: Node = c
	while n is CanvasItem:
		a *= (n as CanvasItem).modulate.a * ((n as CanvasItem).self_modulate.a if n == c else 1.0)
		n = n.get_parent()
	return a


static func _ancestors_visible(l: CanvasLayer) -> bool:
	var n := l.get_parent()
	while n != null:
		if n is CanvasLayer and not (n as CanvasLayer).visible:
			return false
		if n is CanvasItem and not (n as CanvasItem).visible:
			return false
		n = n.get_parent()
	return true


## Les bulles visibles (rectangles droits, coordonnées d'interface).
static func bubbles(viewport: Viewport) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for e: Dictionary in collect(viewport, -1.0):
		if str(e["type"]) == BUBBLE:
			out.append(bounds(e["coins"]))
	return out


## Comme `others`, sans les bulles ni ce qui cède aux bulles (les pastilles) : ce dont s'écarte un élément fixe (la
## liste des actions en bas à droite, ticket #382 ; les bulles et les pastilles s'écartent de lui, pas l'inverse).
static func fixed_others(viewport: Viewport, own: Node) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var prefix := ""
	var layer := own.get_parent() as CanvasLayer
	if layer != null:
		prefix = "%s/%s" % [layer.name, layer.get_path_to(own)]
	for e: Dictionary in collect(viewport, -1.0):
		if (prefix != "" and str(e["nom"]).begins_with(prefix)) or str(e["type"]) == BUBBLE or e.get("cede", false):
			continue
		out.append(bounds(e["coins"]))
	return out


## Tout ce qui est visible à l'écran sauf `own` et ce qu'il contient : ce dont s'écarte un élément qui cède la place
## (les pastilles de touche, ticket #335). Rectangles droits, coordonnées d'interface.
static func others(viewport: Viewport, own: Node) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var prefix := ""
	var layer := own.get_parent() as CanvasLayer
	if layer != null:
		prefix = "%s/%s" % [layer.name, layer.get_path_to(own)]
	for e: Dictionary in collect(viewport, -1.0):
		var n := str(e["nom"])
		if prefix != "" and n.begins_with(prefix):
			continue
		var r := bounds(e["coins"])
		out.append(r)
		var slide: Vector2 = e.get("glisse", Vector2.ZERO)
		if slide != Vector2.ZERO:  # (ce qui glisse encore : sa place d'arrivée compte aussi)
			out.append(Rect2(r.position - slide, r.size))
	return out
