class_name DecorCheck
extends RefCounted
## Le contrôle géométrique du décor (ticket #160) : sans captures ni jugement à l'œil, par le calcul.
## Chaque pièce d'un assemblage (MeshInstance3D : bloc, bloc biseauté, cylindre, sphère, prisme, demi-disque…) devient
## le polyèdre convexe de son vrai maillage, dans le repère de l'assemblage. Entre deux pièces, le théorème des axes
## séparateurs (normales des faces et produits vectoriels des arêtes) donne la profondeur de traversée, ou l'écart.
## Une pièce très détaillée (plus de `MAX_DIRS` directions : un feuillage, un toit de tuiles) est approchée par un k-DOP à
## 26 faces et ses directions dominantes (`_main_directions`).
## Erreurs :
##   traverse   deux pièces se traversent de plus de TOL, sans que l'une se déclare encastrée dans l'autre ;
##   encastre   une pièce déclarée encastrée l'est plus profondément que déclaré ;
##   flotte     un groupe de pièces ne touche ni le sol de l'assemblage ni le reste (graphe de contacts) ;
##   scintille  deux faces dans le même plan, tournées du même côté, se recouvrent (z-fighting).
## Déclarer un encastrement voulu : `DecorCheck.embed(noeud, "Caisse", 0.03)` (dans « Caisse », 3 cm au plus ;
## "" : dans n'importe quelle pièce). Une pièce ancrée ailleurs (accrochée au mur d'un autre assemblage) : `anchor()`.

const TOL := 0.002  ## en dessous de 2 mm, deux pièces se touchent (pas d'erreur)
const CONTACT := 0.006  ## à moins de 6 mm, elles sont en contact (graphe : rien ne flotte)
const COPLANAR := 0.0006  ## deux faces à moins de 0,6 mm du même plan : elles scintillent
const META_EMBED := "encastre"
const META_FLOOR := "sol"
const META_ANCHOR := "ancre"
const META_WELDED := "soude"  ## sur un nœud : ses pièces forment un seul objet (une roue : pneu, jante, moyeu)
## Au-delà de ce nombre de directions d'arêtes, une pièce est « détaillée » (un feuillage, une sculpture) : son
## enveloppe exacte coûterait (arêtes × arêtes × sommets) par paire, des milliards de calculs (les tilleuls du #318,
## 2 000 directions : le test ne finissait plus). Elle est approchée par le polyèdre à 26 faces (k-DOP) des directions
## `KDOP` et ses directions dominantes, sans contrôle de scintillement. La pièce la plus fine de la mairie en a 434.
const MAX_DIRS := 600
const KDOP: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1),
	Vector3(0.7071068, 0.7071068, 0), Vector3(0.7071068, -0.7071068, 0), Vector3(0.7071068, 0, 0.7071068),
	Vector3(0.7071068, 0, -0.7071068), Vector3(0, 0.7071068, 0.7071068), Vector3(0, 0.7071068, -0.7071068),
	Vector3(0.5773503, 0.5773503, 0.5773503), Vector3(0.5773503, 0.5773503, -0.5773503),
	Vector3(0.5773503, -0.5773503, 0.5773503), Vector3(-0.5773503, 0.5773503, 0.5773503)]


## Déclare qu'une pièce est encastrée (volontairement) dans une autre, jusqu'à `depth` mètres.
static func embed(node: Node, into := "", depth := 0.03) -> Node:
	node.set_meta(META_EMBED, {"dans": into, "max": depth})
	return node


## Déclare un sol (un plancher) : ce qui est posé au niveau de l'herbe s'y enfonce, jusqu'à `depth` mètres (son dessus
## est un peu plus haut que l'herbe pour ne pas scintiller avec elle, ticket #387 ; un pied de meuble 6 mm dans le
## plancher ne se voit pas).
static func floor_of(node: Node, depth := Proportions.FLOOR_TOP) -> Node:
	node.set_meta(META_FLOOR, depth)
	return node


## Déclare que les pièces sous ce nœud forment un seul objet : elles peuvent se chevaucher entre elles.
static func weld(node: Node) -> Node:
	node.set_meta(META_WELDED, true)
	return node


## Déclare qu'une pièce tient à quelque chose hors de l'assemblage (elle ne flotte pas).
static func anchor(node: Node) -> Node:
	node.set_meta(META_ANCHOR, true)
	return node


# ---------------------------------------------------------------- les pièces

## Les pièces visibles d'un assemblage, dans le repère de `root` : [{nom, noeud, points, axes, aretes, faces, boite}].
static func pieces(root: Node3D) -> Array:
	var out := []
	for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not _visible_in(m, root) or m.has_meta("decor_ignore") or _in_person(m, root):
			continue  # (les personnages ne sont pas du décor)
		var t := _relative(m, root)
		var parts: Array = torus_parts(m.mesh as TorusMesh, t) if m.mesh is TorusMesh else [piece_from_mesh(m.mesh, t)]
		for p: Dictionary in parts:  # un anneau (pneu de vélo) : son enveloppe convexe boucherait le trou, on le découpe
			if p.is_empty():
				continue
			p["noeud"] = m
			p["nom"] = name_of(m, root)
			p["soude"] = _welded_ancestor(m, root)
			out.append(p)
	return out


static func _in_person(n: Node, root: Node3D) -> bool:
	var x: Node = n.get_parent()
	while x != null and x != root:
		if x.has_method("animate_walk"):  # un personnage (PersonModel)
			return true
		x = x.get_parent()
	return false


static func _welded_ancestor(n: Node, root: Node3D) -> Node:
	var x: Node = n.get_parent()
	while x != null and x != root:
		if x.has_meta(META_WELDED):
			return x
		x = x.get_parent()
	return null


static func _visible_in(n: Node3D, root: Node3D) -> bool:
	var x: Node = n
	while x != null and x != root:
		if x is Node3D and not (x as Node3D).visible:
			return false
		x = x.get_parent()
	return true


static func _relative(n: Node3D, root: Node3D) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != root:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


## Un nom lisible : le nom du nœud s'il en a un, sinon sa forme, sa couleur et sa place.
static func name_of(m: MeshInstance3D, root: Node3D) -> String:
	if not str(m.name).begins_with("@"):  # « RoueAvantGauche/Pneu » : le chemin depuis la racine
		var names := [str(m.name)]
		var x := m.get_parent()
		while x != null and x != root:
			if not str(x.name).begins_with("@"):
				names.push_front(str(x.name))
			x = x.get_parent()
		return "/".join(names)
	var shape := m.mesh.get_class().trim_suffix("Mesh").to_lower()
	if m.mesh is ArrayMesh:
		shape = "bloc biseauté"
	var c := ""
	if m.material_override is StandardMaterial3D:
		c = (m.material_override as StandardMaterial3D).albedo_color.to_html(false)
	var at := _relative(m, root).origin
	return "%s #%s en (%.2f ; %.2f ; %.2f)" % [shape, c, at.x, at.y, at.z]


## Le polyèdre d'un maillage, transformé : ses sommets, ses directions de faces et d'arêtes, ses faces planes.
static func piece_from_mesh(mesh: Mesh, t: Transform3D) -> Dictionary:
	var arrays: Array = []
	if mesh is PrimitiveMesh:
		arrays = (mesh as PrimitiveMesh).get_mesh_arrays()
	elif mesh is ArrayMesh and (mesh as ArrayMesh).get_surface_count() > 0:
		arrays = (mesh as ArrayMesh).surface_get_arrays(0)
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
		return {}
	var raw: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if mesh is ArrayMesh and idx.size() > 0:  # un modèle du kit (ticket #214) : une surface par couleur, toutes comptent
		raw = raw.duplicate()
		idx = idx.duplicate()
		for s in range(1, (mesh as ArrayMesh).get_surface_count()):
			var more: Array = (mesh as ArrayMesh).surface_get_arrays(s)
			var base := raw.size()
			raw.append_array(more[Mesh.ARRAY_VERTEX])
			if more[Mesh.ARRAY_INDEX] != null:
				for k: int in more[Mesh.ARRAY_INDEX]:
					idx.append(base + k)
	var verts := PackedVector3Array()
	for v in raw:
		verts.append(t * v)
	var tris := []
	if idx.is_empty():
		for i in range(0, verts.size() - 2, 3):
			tris.append([i, i + 1, i + 2])
	else:
		for i in range(0, idx.size() - 2, 3):
			tris.append([idx[i], idx[i + 1], idx[i + 2]])
	var axes: Array[Vector3] = []
	var edges: Array[Vector3] = []
	var planes := {}  ## « normale|distance » -> {n, d, points}
	var detailed := false
	for tri: Array in tris:
		var a := verts[tri[0]]
		var b := verts[tri[1]]
		var c := verts[tri[2]]
		var n := (b - a).cross(c - a)
		if n.length() < 1e-9:
			continue
		n = n.normalized()
		_add_dir(axes, n)
		for e: Vector3 in [b - a, c - b, a - c]:
			if e.length() > 1e-6:
				_add_dir(edges, e.normalized())
		if edges.size() > MAX_DIRS or axes.size() > MAX_DIRS:
			detailed = true  # (on s'arrête là : le reste ne servirait pas)
			break
		var d := n.dot(a)
		var key := "%d|%d|%d|%d" % [roundi(n.x * 2000), roundi(n.y * 2000), roundi(n.z * 2000), roundi(d / COPLANAR)]
		if not planes.has(key):
			planes[key] = {"n": n, "d": d, "points": PackedVector3Array()}
		var pts: PackedVector3Array = planes[key]["points"]  # (un tableau packé se copie : on le remet)
		pts.append_array(PackedVector3Array([a, b, c]))
		planes[key]["points"] = pts
	var unique := PackedVector3Array()  # des sommets sans doublons (les projections vont plus vite)
	var seen := {}
	for v in verts:
		var k := Vector3i(roundi(v.x * 10000), roundi(v.y * 10000), roundi(v.z * 10000))
		if not seen.has(k):
			seen[k] = true
			unique.append(v)
	var box := AABB(unique[0], Vector3.ZERO)
	for v in unique:
		box = box.expand(v)
	if detailed:
		var main := _main_directions(verts, tris)
		var kdop: Array[Vector3] = KDOP.duplicate()
		for d: Vector3 in main[0]:
			_add_dir(kdop, d)
		return {"points": unique, "axes": kdop, "aretes": main[1], "faces": [], "boite": box, "detaillee": true}
	return {"points": unique, "axes": axes, "aretes": edges, "faces": planes.values(), "boite": box}


## Un anneau (TorusMesh, à plat dans le plan xz) découpé en 16 blocs le long du cercle : chacun est convexe.
static func torus_parts(t: TorusMesh, xf: Transform3D) -> Array:
	var out := []
	var r := (t.inner_radius + t.outer_radius) / 2.0
	var thick := t.outer_radius - t.inner_radius
	var n := 16
	for k in n:
		var a := TAU * k / n
		var seg := BoxMesh.new()
		seg.size = Vector3(thick, thick, 2.0 * r * sin(PI / n) + 0.002)
		var local := Transform3D(Basis(Vector3.UP, a), Vector3(cos(a) * r, 0, -sin(a) * r))
		out.append(piece_from_mesh(seg, xf * local))
	return out


## Les directions dominantes d'une pièce détaillée, en un seul passage (table de hachage, pas de comparaison deux à deux) :
## les `MAIN_DIRS` normales qui couvrent le plus de surface (les deux pentes d'un toit de tuiles) et les `MAIN_DIRS`
## directions d'arêtes les plus longues. Avec le k-DOP, l'enveloppe approchée colle à la pièce (un sous-ensemble des
## axes exacts : elle ne peut que grossir un peu, jamais rater une traversée).
const MAIN_DIRS := 32


static func _main_directions(verts: PackedVector3Array, tris: Array) -> Array:
	var normals := {}  ## direction quantifiée -> [poids, somme des directions]
	var edges := {}
	for tri: Array in tris:
		var a := verts[tri[0]]
		var b := verts[tri[1]]
		var c := verts[tri[2]]
		var n := (b - a).cross(c - a)
		var area := n.length()
		if area < 1e-9:
			continue
		_weigh(normals, n / area, area)
		for e: Vector3 in [b - a, c - b, a - c]:
			var l := e.length()
			if l > 1e-6:
				_weigh(edges, e / l, l)
	return [_heaviest(normals), _heaviest(edges)]


static func _weigh(table: Dictionary, d: Vector3, w: float) -> void:
	if d.x < -1e-6 or (absf(d.x) <= 1e-6 and (d.y < -1e-6 or (absf(d.y) <= 1e-6 and d.z < 0.0))):
		d = -d  # (au signe près)
	var k := Vector3i(roundi(d.x * 40.0), roundi(d.y * 40.0), roundi(d.z * 40.0))
	if not table.has(k):
		table[k] = [0.0, Vector3.ZERO]
	table[k][0] += w
	table[k][1] += d * w


static func _heaviest(table: Dictionary) -> Array[Vector3]:
	var cells: Array = table.values()
	cells.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var out: Array[Vector3] = []
	for cell: Array in cells:
		if out.size() >= MAIN_DIRS:
			break
		var d: Vector3 = cell[1]
		if d.length() > 1e-9:
			_add_dir(out, d.normalized())
	return out


## Ajoute une direction (au signe près) si elle n'y est pas déjà.
static func _add_dir(list: Array[Vector3], d: Vector3) -> void:
	for x in list:
		if absf(x.dot(d)) > 0.9995:
			return
	list.append(d)


# ---------------------------------------------------------------- le calcul

static func _project(points: PackedVector3Array, axis: Vector3) -> Vector2:
	var lo := INF
	var hi := -INF
	for p in points:
		var x := p.dot(axis)
		lo = minf(lo, x)
		hi = maxf(hi, x)
	return Vector2(lo, hi)


## Le recouvrement de deux polyèdres convexes (théorème des axes séparateurs) : > 0, la profondeur de traversée ;
## < 0, l'écart (au moins) qui les sépare. On s'arrête dès qu'un axe les sépare de plus de `stop`.
static func overlap(a: Dictionary, b: Dictionary, stop := CONTACT) -> float:
	var best := INF
	var tested: Array[Vector3] = []
	for list: Array in [a["axes"], b["axes"]]:
		for axis: Vector3 in list:
			var o := _axis_overlap(a, b, axis)
			best = minf(best, o)
			if best < -stop:
				return best
			tested.append(axis)
	for ea: Vector3 in a["aretes"]:
		for eb: Vector3 in b["aretes"]:
			var axis := ea.cross(eb)
			if axis.length() < 1e-4:
				continue
			axis = axis.normalized()
			var o := _axis_overlap(a, b, axis)
			best = minf(best, o)
			if best < -stop:
				return best
	return best


static func _axis_overlap(a: Dictionary, b: Dictionary, axis: Vector3) -> float:
	var pa := _project(a["points"], axis)
	var pb := _project(b["points"], axis)
	return minf(pa.y, pb.y) - maxf(pa.x, pb.x)


## Deux faces de ces pièces sont-elles dans le même plan, du même côté, et se recouvrent-elles ? (scintillement)
static func coplanar_overlap(a: Dictionary, b: Dictionary) -> bool:
	for fa: Dictionary in a["faces"]:
		for fb: Dictionary in b["faces"]:
			var na: Vector3 = fa["n"]
			var nb: Vector3 = fb["n"]
			if na.dot(nb) < 0.9995 or absf(float(fa["d"]) - float(fb["d"])) > COPLANAR:
				continue
			var u := na.cross(Vector3.UP if absf(na.y) < 0.9 else Vector3.RIGHT).normalized()
			var v := na.cross(u)
			var inter := Geometry2D.intersect_polygons(_hull2(fa["points"], u, v), _hull2(fb["points"], u, v))
			for poly: PackedVector2Array in inter:
				if _area(poly) > 1e-4:  # plus d'1 cm² en commun
					return true
	return false


## L'enveloppe convexe d'une face, dans son plan (repère u, v).
static func _hull2(points: PackedVector3Array, u: Vector3, v: Vector3) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for p in points:
		flat.append(Vector2(p.dot(u), p.dot(v)))
	return Geometry2D.convex_hull(flat)


static func _area(poly: PackedVector2Array) -> float:
	var a := 0.0
	for i in poly.size():
		a += poly[i].cross(poly[(i + 1) % poly.size()])
	return absf(a) / 2.0


# ---------------------------------------------------------------- le rapport

## Contrôle un assemblage : [{type, a, b, profondeur}] (vide : rien à redire).
static func check(root: Node3D) -> Array:
	var ps := pieces(root)
	var errors := []
	var parent := range(ps.size())  # union-find : les pièces en contact forment des groupes
	var find := func(i: int) -> int:
		while parent[i] != i:
			parent[i] = parent[parent[i]]
			i = parent[i]
		return i
	for i in ps.size():
		for j in range(i + 1, ps.size()):
			var a: Dictionary = ps[i]
			var b: Dictionary = ps[j]
			if not (a["boite"] as AABB).grow(CONTACT).intersects(b["boite"]):
				continue
			var o := overlap(a, b)
			if o < -CONTACT:
				continue
			parent[find.call(i)] = find.call(j)
			if a["soude"] != null and a["soude"] == b["soude"]:
				continue  # un seul objet (une roue) : ses pièces peuvent se chevaucher, mais aucune ne doit flotter
			if o > TOL:
				var e := _embed_error(a, b, o)
				if not e.is_empty():
					errors.append(e)
			if o > -TOL and coplanar_overlap(a, b):
				errors.append({"type": "scintille", "a": a["nom"], "b": b["nom"], "profondeur": 0.0})
	var anchored := {}
	for i in ps.size():
		var p: Dictionary = ps[i]
		if (p["boite"] as AABB).position.y <= CONTACT or (p["noeud"] as Node).has_meta(META_ANCHOR):
			anchored[find.call(i)] = true
	var groups := {}
	for i in ps.size():
		var g: int = find.call(i)
		if not anchored.has(g):
			if not groups.has(g):
				groups[g] = []
			groups[g].append(ps[i]["nom"])
	for g: int in groups:
		errors.append({"type": "flotte", "a": groups[g][0], "b": "%d pièce(s) : %s" % [groups[g].size(), ", ".join(groups[g].slice(0, 4))],
			"profondeur": 0.0})
	return errors


## L'erreur de traversée entre a et b (profondeur o), sauf si un encastrement déclaré la couvre.
static func _embed_error(a: Dictionary, b: Dictionary, o: float) -> Dictionary:
	for pair: Array in [[a, b], [b, a]]:
		var n: Node = pair[0]["noeud"]
		var host: Node = pair[1]["noeud"]
		if host.has_meta(META_FLOOR) and o <= float(host.get_meta(META_FLOOR)) + TOL:
			return {}  # (posé sur l'herbe, un peu dans le plancher)
		if not n.has_meta(META_EMBED):
			continue
		var decl: Dictionary = n.get_meta(META_EMBED)
		var into := str(decl.get("dans", ""))
		var other_name := str(pair[1]["nom"])
		if into == "" or other_name.contains(into):
			if o <= float(decl.get("max", 0.03)) + TOL:
				return {}
			return {"type": "encastre", "a": pair[0]["nom"], "b": other_name, "profondeur": o}
	return {"type": "traverse", "a": a["nom"], "b": b["nom"], "profondeur": o}


## Les règles d'un type d'objet (ticket #161) : {"requis": {préfixe de nom: nombre}, "avant": direction}. Erreurs :
##   manque  il manque des pièces obligatoires (une voiture a 4 roues, deux phares, des pare-chocs…) ;
##   phares  un phare n'est pas à l'avant (à plus de 8 cm de l'extrémité avant de l'assemblage).
static func check_rules(root: Node3D, rules: Dictionary) -> Array:
	var errors := []
	var all := root.find_children("*", "", true, false)
	for prefix: String in rules.get("requis", {}):
		var want := int(rules["requis"][prefix])
		var got := all.filter(func(n: Node) -> bool: return str(n.name).begins_with(prefix)).size()
		if got < want:
			errors.append({"type": "manque", "a": prefix, "b": "%d au lieu de %d" % [got, want], "profondeur": 0.0})
	if rules.has("avant"):
		var fwd: Vector3 = rules["avant"]
		var front := -INF
		for p: Dictionary in pieces(root):
			for v: Vector3 in p["points"]:
				front = maxf(front, v.dot(fwd))
		for p: Dictionary in pieces(root):
			if str(p["nom"]).get_file().begins_with("Phare"):
				var c := (p["boite"] as AABB).get_center().dot(fwd)
				if front - c > 0.08:
					errors.append({"type": "phares", "a": p["nom"], "b": "%.0f cm derrière l'avant" % ((front - c) * 100.0), "profondeur": 0.0})
		for c: float in lamp_depths(root, fwd, front):  # un modèle du kit (ticket #214) : ses phares, par leur couleur
			if c > 0.25:
				errors.append({"type": "phares", "a": "phares du modèle", "b": "%.0f cm derrière l'avant" % (c * 100.0), "profondeur": 0.0})
	return errors


## Les phares d'un modèle du kit (ticket #214) : les sommets de couleur « phare » (fff3c4) ; renvoie, pour le phare le
## plus en avant, sa distance à l'avant du véhicule ([] : pas de phare de cette couleur).
static func lamp_depths(root: Node3D, fwd: Vector3, front: float) -> Array:
	var best := -INF
	var lamp := Color("fff3c4")
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var t := _relative(mi, root)
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_surface_override_material(s) as StandardMaterial3D
			if mat == null or not mat.albedo_color.is_equal_approx(lamp):
				continue
			for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				best = maxf(best, (t * v).dot(fwd))
	return [] if best == -INF else [front - best]


## Le rapport lisible d'un assemblage.
static func report(name: String, errors: Array) -> String:
	if errors.is_empty():
		return "%s : aucune erreur" % name
	var lines := ["%s : %d erreur(s)" % [name, errors.size()]]
	var labels := {"traverse": "traverse", "encastre": "trop encastré dans", "flotte": "flotte", "scintille": "scintille avec"}
	for e: Dictionary in errors:
		match e["type"]:
			"flotte":
				lines.append("  - FLOTTE : %s" % e["b"])
			"manque":
				lines.append("  - MANQUE : %s (%s)" % [e["a"], e["b"]])
			"phares":
				lines.append("  - PHARE PAS À L'AVANT : %s (%s)" % [e["a"], e["b"]])
			"scintille":
				lines.append("  - SCINTILLE : %s / %s (faces dans le même plan)" % [e["a"], e["b"]])
			_:
				lines.append("  - %s : %s %s %s de %.1f cm" % [str(e["type"]).to_upper(), e["a"], labels[e["type"]], e["b"],
					float(e["profondeur"]) * 100.0])
	return "\n".join(lines)


# ---------------------------------------------------------------- rien ne scintille (ticket #387)

const FLICKER_TOL := 0.002  ## deux surfaces à moins de 2 mm du même plan, du même côté, scintillent
const FLICKER_MIN_FACE := 0.004  ## (m²) les facettes plus petites ne comptent pas (un clou, une vis)
const FLICKER_MIN_SHARED := 0.0004  ## (m²) recouvrement en dessous duquel on ne voit rien (2 cm × 2 cm)


## Toutes les paires de surfaces visibles de `root` qui scintillent (mailles du kit comprises) : [{a, b, aire, hauteur}].
## Une surface : les triangles d'une même surface de maillage dans un même plan ; deux surfaces du même maillage sont
## comparées aussi (un modèle du kit peut avoir deux couleurs l'une sur l'autre).
static func coplanar(root: Node3D) -> Array:
	var buckets := {}  ## direction de normale (arrondie) -> [{n, d, nom, tris (3D), boite}]
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		if m.mesh == null or not _visible_in(m, root) or m.has_meta("decor_ignore") or _in_person(m, root):
			continue
		var t := _relative(m, root)
		for s in m.mesh.get_surface_count():
			var faces := _flat_faces(m.mesh, s, t)
			# « vers l'intérieur » : par rapport au milieu de sa propre pièce (sa surface, une matière), pas du modèle
			# entier ; le dos de la plaque d'un STOP regarde le poteau et passait pour caché (ticket #399)
			var middle := _middle_of(faces) if not faces.is_empty() else t * m.mesh.get_aabb().get_center()
			for f: Dictionary in faces:
				if (f["n"] as Vector3).dot((f["boite"] as AABB).get_center() - middle) < -0.001:
					continue  # (une face tournée vers l'intérieur de sa pièce : le dessous d'un banc, caché sur le sol)
				if (f["n"] as Vector3).y < -0.5 and (f["boite"] as AABB).end.y < 0.08:
					continue  # (un dessous posé au sol : ni la caméra ni personne ne le voit)
				f["nom"] = "%s#%d" % [name_of(m, root), s] if m.mesh.get_surface_count() > 1 else name_of(m, root)
				f["matiere"] = _look(m.get_active_material(s))
				var n: Vector3 = f["n"]
				var key := Vector3i(roundi(n.x * 200), roundi(n.y * 200), roundi(n.z * 200))
				if not buckets.has(key):
					buckets[key] = []
				buckets[key].append(f)
	var out := []
	var seen := {}
	for key: Vector3i in buckets:
		var faces: Array = buckets[key]
		faces.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) < float(b["d"]))
		for i in faces.size():
			var a: Dictionary = faces[i]
			for j in range(i + 1, faces.size()):
				var b: Dictionary = faces[j]
				if float(b["d"]) - float(a["d"]) > FLICKER_TOL:
					break
				if a["nom"] == b["nom"] or a["matiere"] == b["matiere"] or (a["n"] as Vector3).dot(b["n"]) < 0.9995:
					continue  # (la même matière dans le même plan : rien ne se voit, deux pans du même mur à un angle)
				if not (a["boite"] as AABB).grow(FLICKER_TOL).intersects(b["boite"]):
					continue
				var pair := "%s|%s" % [a["nom"], b["nom"]] if str(a["nom"]) < str(b["nom"]) else "%s|%s" % [b["nom"], a["nom"]]
				var shared := _shared_area(a, b)
				if shared > FLICKER_MIN_SHARED and (not seen.has(pair) or shared > float(out[seen[pair]]["aire"])):
					if seen.has(pair):  # (deux pièces : leur plus grand recouvrement, une ligne par paire)
						out.remove_at(seen[pair])
						for k: String in seen:
							if int(seen[k]) > int(seen[pair]):
								seen[k] = int(seen[k]) - 1
					seen[pair] = out.size()
					out.append({"a": a["nom"], "b": b["nom"], "aire": shared, "hauteur": float(a["d"]) if absf((a["n"] as Vector3).y) > 0.99 else (a["boite"] as AABB).get_center().y, "n": a["n"]})
	return out


## Le milieu de la boîte qui englobe ces faces.
static func _middle_of(faces: Array) -> Vector3:
	var box: AABB = faces[0]["boite"]
	for f: Dictionary in faces:
		box = box.merge(f["boite"])
	return box.get_center()


## Les faces planes d'une surface de maillage, transformées : [{n, d, tris (PackedVector3Array, par trois), boite}].
static func _flat_faces(mesh: Mesh, surface: int, t: Transform3D) -> Array:
	var arrays: Array = (mesh as PrimitiveMesh).get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(surface)
	if mesh is PrimitiveMesh and surface > 0:
		return []
	if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
		return []
	var raw: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var count := idx.size() if not idx.is_empty() else raw.size()
	var planes := {}
	for i in range(0, count - 2, 3):
		var a := t * raw[idx[i] if not idx.is_empty() else i]
		var b := t * raw[idx[i + 1] if not idx.is_empty() else i + 1]
		var c := t * raw[idx[i + 2] if not idx.is_empty() else i + 2]
		var cr := (b - a).cross(c - a)
		if not normals.is_empty():  # le côté éclairé (les normales des sommets), quel que soit le sens des triangles
			var vn := Vector3.ZERO
			for k in 3:
				vn += normals[idx[i + k] if not idx.is_empty() else i + k]
			if cr.dot(t.basis * vn) < 0.0:
				cr = -cr
		var area := cr.length() / 2.0
		if area < 1e-7:
			continue
		var n := cr.normalized()
		var d := n.dot(a)
		var key := "%d|%d|%d|%d" % [roundi(n.x * 2000), roundi(n.y * 2000), roundi(n.z * 2000), roundi(d / 0.0002)]
		if not planes.has(key):
			planes[key] = {"n": n, "d": d, "tris": PackedVector3Array(), "aire": 0.0, "boite": AABB(a, Vector3.ZERO)}
		var f: Dictionary = planes[key]
		var tris: PackedVector3Array = f["tris"]
		tris.append_array(PackedVector3Array([a, b, c]))
		f["tris"] = tris
		f["aire"] = float(f["aire"]) + area
		f["boite"] = (f["boite"] as AABB).expand(a).expand(b).expand(c)
	return planes.values().filter(func(f: Dictionary) -> bool: return float(f["aire"]) >= FLICKER_MIN_FACE)


## L'aire commune de deux faces du même plan (somme des recouvrements de leurs triangles, projetés dans le plan).
static func _shared_area(a: Dictionary, b: Dictionary) -> float:
	var n: Vector3 = a["n"]
	var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := n.cross(u)
	var ta: PackedVector3Array = a["tris"]
	var tb: PackedVector3Array = b["tris"]
	var bb := (b["boite"] as AABB).grow(FLICKER_TOL)
	var ba := (a["boite"] as AABB).grow(FLICKER_TOL)
	var total := 0.0
	for i in range(0, ta.size(), 3):
		var box_a := AABB(ta[i], Vector3.ZERO).expand(ta[i + 1]).expand(ta[i + 2])
		if not box_a.intersects(bb):
			continue
		var pa := PackedVector2Array([Vector2(ta[i].dot(u), ta[i].dot(v)), Vector2(ta[i + 1].dot(u), ta[i + 1].dot(v)),
			Vector2(ta[i + 2].dot(u), ta[i + 2].dot(v))])
		for j in range(0, tb.size(), 3):
			var box_b := AABB(tb[j], Vector3.ZERO).expand(tb[j + 1]).expand(tb[j + 2])
			if not box_b.grow(FLICKER_TOL).intersects(box_a) or not box_b.intersects(ba):
				continue
			var pb := PackedVector2Array([Vector2(tb[j].dot(u), tb[j].dot(v)), Vector2(tb[j + 1].dot(u), tb[j + 1].dot(v)),
				Vector2(tb[j + 2].dot(u), tb[j + 2].dot(v))])
			for poly: PackedVector2Array in Geometry2D.intersect_polygons(pa, pb):
				total += _area(poly)
			if total > FLICKER_MIN_SHARED:
				return total
	return total


## Ce qu'on voit d'une matière (sa couleur et sa texture) : deux surfaces qui se ressemblent ne scintillent pas à l'œil.
static func _look(mat: Material) -> String:
	if mat is BaseMaterial3D:
		var b := mat as BaseMaterial3D
		return "%s|%s" % [b.albedo_color.to_html(), b.albedo_texture.resource_path if b.albedo_texture != null else ""]
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var col: Variant = sm.get_shader_parameter("albedo")
		var tex: Variant = sm.get_shader_parameter("texture_albedo")
		return "%s|%s|%s" % [sm.shader.resource_path if sm.shader != null else "", str(col),
			(tex as Texture2D).resource_path if tex is Texture2D else ""]
	return str(mat.get_instance_id()) if mat != null else ""
