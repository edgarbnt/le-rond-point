class_name NavGrid
extends RefCounted
## Les chemins dans le village (ticket #269) : une grille de cases de 25 cm, bouchées là où un obstacle solide est à
## hauteur de personnage (murs, bancs, boîtes aux lettres, véhicules garés…), élargies de la largeur d'un personnage ;
## le plus court chemin entre deux points par AStarGrid2D (diagonales permises quand elles ne coupent pas un coin).
## Sert au joueur virtuel ; pourra servir aux habitants.
##
##   var nav := NavGrid.build(village)          (une fois : ~1 s)
##   var points := nav.path(from, to)           [Vector3…] (vide : pas de chemin)

const CELL := 0.25
const HALF := 27.0  ## la grille couvre [-HALF, HALF] en x et en z
const BODY := Proportions.BODY_RADIUS + 0.03  ## demi-largeur d'un personnage : on élargit chaque obstacle d'autant
const LOW := 0.15  ## un obstacle dont le haut est sous cette hauteur ne gêne pas (sol, routes)
const HIGH := Proportions.CHARACTER_HEIGHT + 0.1  ## ni un obstacle dont le bas est au-dessus (toits, branches)

var grid := AStarGrid2D.new()
var size := 0

static var _shared: NavGrid
static var _shared_root: Node
static var _built_at := 0
const REFRESH := 10.0
## Les obstacles qui ne sont pas des corps (les voitures du carrefour : elles poussent le joueur hors de leur emprise) :
## nœuds du groupe, avec `nav_footprints() -> [[Transform3D, taille], …]` ; comptés comme les habitants.
const GROUP_MOBILE := "obstacle_mobile"


## La grille du village, partagée (joueur virtuel, carte du carnet, épingle) ; recalculée toutes les REFRESH secondes
## au plus : les habitants immobiles changent de place au fil de la journée (conseillers assis, invités d'un mariage).
static func for_root(root: Node) -> NavGrid:
	var now := Time.get_ticks_msec()
	if _shared == null or not is_instance_valid(_shared_root) or _shared_root != root or now - _built_at > REFRESH * 1000.0:
		_shared = build(root)
		_shared_root = root
		_built_at = now
	return _shared


## Le plan, en image (une case = un pixel) : les obstacles en `ink`, le reste transparent (carte du carnet).
func plan_image(ink: Color) -> Image:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for x in size:
		for z in size:
			if grid.is_point_solid(Vector2i(x, z)):
				img.set_pixel(x, z, ink)
	return img


## La grille d'un nœud (le village) : tous ses StaticBody3D (boîtes ; cylindres, capsules et sphères comptés en carré).
## `people` faux : sans les habitants (obstacle_pnj) ni les obstacles mobiles (GROUP_MOBILE), pour le plan de la carte.
static func build(root: Node, people := true) -> NavGrid:
	var nav := NavGrid.new()
	nav.size = int(ceil(HALF * 2.0 / CELL))
	nav.grid.region = Rect2i(0, 0, nav.size, nav.size)
	nav.grid.cell_size = Vector2(CELL, CELL)
	nav.grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.grid.update()
	var count := 0
	for body in root.find_children("*", "StaticBody3D", true, false):
		if not people and (body as Node).is_in_group("obstacle_pnj"):
			continue
		for shape_node in (body as Node).find_children("*", "CollisionShape3D", true, false):
			var cs := shape_node as CollisionShape3D
			if cs.disabled or cs.shape == null:
				continue
			var size := _footprint(cs.shape)
			if size != Vector3.ZERO:
				count += nav._block(cs.global_transform, size)
	if people and root.is_inside_tree():
		for n in root.get_tree().get_nodes_in_group(GROUP_MOBILE):
			if n.has_method("nav_footprints"):
				for fp: Array in n.call("nav_footprints"):
					count += nav._block(fp[0], fp[1])
	Log.info("chemins", "Grille des chemins : %d × %d cases, %d obstacles" % [nav.size, nav.size, count])
	return nav


## L'encombrement (boîte) d'une forme : une boîte telle quelle ; un cylindre, une capsule (les habitants immobiles),
## une sphère : le carré de leur rayon. Vecteur nul : forme ignorée.
static func _footprint(shape: Shape3D) -> Vector3:
	if shape is BoxShape3D:
		return (shape as BoxShape3D).size
	if shape is CylinderShape3D:
		var c := shape as CylinderShape3D
		return Vector3(c.radius * 2.0, c.height, c.radius * 2.0)
	if shape is CapsuleShape3D:
		var k := shape as CapsuleShape3D
		return Vector3(k.radius * 2.0, k.height, k.radius * 2.0)
	if shape is SphereShape3D:
		var r := (shape as SphereShape3D).radius
		return Vector3(r, r, r) * 2.0
	return Vector3.ZERO


## Bouche les cases couvertes par une boîte (transformée), élargie de BODY. Renvoie 1 si elle gêne, 0 sinon.
func _block(t: Transform3D, s: Vector3) -> int:
	var aabb := t * AABB(-s / 2.0, s)
	if aabb.end.y < LOW or aabb.position.y > HIGH:
		return 0
	if aabb.size.x > HALF or aabb.size.z > HALF:
		return 0  # (le sol entier, le bord du monde vu en grand : pas un obstacle de passage)
	var inv := t.affine_inverse()
	var half := s / 2.0 + Vector3(BODY, 0, BODY)
	var c0 := cell_of(aabb.position - Vector3(BODY, 0, BODY))
	var c1 := cell_of(aabb.end + Vector3(BODY, 0, BODY))
	for cx in range(maxi(c0.x, 0), mini(c1.x, size - 1) + 1):
		for cz in range(maxi(c0.y, 0), mini(c1.y, size - 1) + 1):
			var w := center_of(Vector2i(cx, cz))
			var local := inv * Vector3(w.x, t.origin.y, w.z)
			if absf(local.x) <= half.x and absf(local.z) <= half.z:
				grid.set_point_solid(Vector2i(cx, cz), true)
	return 1


func cell_of(at: Vector3) -> Vector2i:
	return Vector2i(int(floor((at.x + HALF) / CELL)), int(floor((at.z + HALF) / CELL)))


func center_of(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL - HALF + CELL / 2.0, 0.0, c.y * CELL - HALF + CELL / 2.0)


func is_free(at: Vector3) -> bool:
	var c := cell_of(at)
	return grid.is_in_boundsv(c) and not grid.is_point_solid(c)


## La case libre la plus proche (en spirale, jusqu'à 2 m), ou la case elle-même.
func nearest_free(at: Vector3, accept := Callable()) -> Vector2i:
	var c := cell_of(at)
	if grid.is_in_boundsv(c) and not grid.is_point_solid(c) and (not accept.is_valid() or accept.call(center_of(c))):
		return c
	for r in range(1, int(2.0 / CELL)):
		for dx in range(-r, r + 1):
			for dz in [-r, r]:
				for p: Vector2i in [Vector2i(c.x + dx, c.y + dz), Vector2i(c.x + dz, c.y + dx)]:
					if grid.is_in_boundsv(p) and not grid.is_point_solid(p) \
							and (not accept.is_valid() or accept.call(center_of(p))):
						return p
	return c


## Le chemin (points du monde, au sol), du départ à la case libre la plus proche de l'arrivée ; simplifié (on ne
## garde que les points où la direction change). Vide si rien ne mène là.
## `simplify` faux : toutes les cases (le joueur virtuel les suit en visant la plus lointaine qu'il voit, voir
## `segment_free`).
## `sees(point) -> bool` (ticket #326) : l'arrivée doit voir la cible, pas la case libre la plus proche de l'autre côté
## d'un mur (la salle du conseil pleine : le chemin menait derrière la façade, on poussait contre elle sans fin) ; et
## si cette arrivée est hors d'atteinte, le chemin est vide plutôt que de mener au plus près à vol d'oiseau.
## `starts(point) -> bool` : la case de départ doit être atteignable tout droit d'ici (coincé dans un recoin entre une
## chaise et un habitant, la case libre la plus proche était derrière la chaise : chaque chemin l'y ramenait, 131 s
## sans progrès, essai du 04/12).
func path(from: Vector3, to: Vector3, simplify := true, sees := Callable(), starts := Callable()) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a := nearest_free(from, starts)
	var b := nearest_free(to, sees)
	if not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b) or grid.is_point_solid(b):
		return out
	var ids := grid.get_id_path(a, b, not sees.is_valid())
	if sees.is_valid() and (ids.is_empty() or ids[ids.size() - 1] != b):
		return out
	for i in ids.size():
		var turn := i == 0 or i == ids.size() - 1 or (ids[i + 1] - ids[i]) != (ids[i] - ids[i - 1])
		if turn or not simplify:
			out.append(center_of(ids[i]))
	return out


## La ligne droite de `from` à `to` ne traverse-t-elle que des cases libres ? (Les premiers `skip` mètres ne comptent
## pas : on peut être collé à un mur, dans sa marge.)
func segment_free(from: Vector3, to: Vector3, skip := 0.3) -> bool:
	var a := Vector3(from.x, 0, from.z)
	var b := Vector3(to.x, 0, to.z)
	var length := a.distance_to(b)
	var steps := int(ceil(length / (CELL * 0.5)))
	for i in range(1, steps + 1):
		var at := a.lerp(b, float(i) / float(steps))
		if a.distance_to(at) >= skip and not is_free(at):
			return false
	return true
