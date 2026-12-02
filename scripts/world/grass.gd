class_name Grass
extends MultiMeshInstance3D
## L'herbe des pelouses (ticket #251) : des touffes qui bougent au vent, posées là où rien d'autre ne couvre le sol.
## Une seule MultiMesh (un seul appel de dessin). La couleur suit la saison (Ambiance, groupe GROUP_GRASS), la
## densité suit le réglage de qualité (Quality.detail_density()).
##
## Où pousser : on lit l'emprise au sol (rectangle XZ de la boîte) de chaque maillage du village posé au sol (bas de la
## boîte sous SOIL_TOP) : routes, chemins, place, murs, troncs… sauf le sol lui-même, l'herbe et les habitants.
## Une grille légèrement décalée au hasard garde une herbe régulière, sans trous ni paquets.

const GROUP_GRASS := "ambiance_herbe"
const SPACING := 0.3  ## distance entre deux touffes (densité 1)
const MARGIN := 0.12  ## l'herbe s'arrête un peu avant un bord (chemin, mur)
const SOIL_TOP := 0.3  ## un maillage dont le bas est sous cette hauteur couvre le sol
const CELL := 2.0  ## taille des cases de recherche des emprises

var radius := 25.5
var points := PackedVector3Array()  ## les pieds des touffes (repère du village) : aussi pour les tests, sans écran


## Les emprises au sol des maillages de `root` (repère du monde), sauf ceux exclus.
static func footprints(root: Node3D, exclude: Array[Node]) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if _excluded(mi, exclude):
			continue
		var box := mi.global_transform * mi.get_aabb()
		if box.position.y > SOIL_TOP or box.end.y < 0.01:
			continue  # en l'air (toits, feuillages) ou sous le sol (le sol lui-même, son bord)
		rects.append(Rect2(box.position.x - MARGIN, box.position.z - MARGIN, box.size.x + 2.0 * MARGIN, box.size.z + 2.0 * MARGIN))
	# les bâtiments entiers (pas seulement leurs murs) : pas d'herbe à l'intérieur
	for b in root.find_children("*", "Building", true, false):
		var box := CameraRig.box_of(b as Node3D)
		rects.append(Rect2(box.position.x - MARGIN, box.position.z - MARGIN, box.size.x + 2.0 * MARGIN, box.size.z + 2.0 * MARGIN))
	return rects


static func _excluded(mi: MeshInstance3D, exclude: Array[Node]) -> bool:
	for e in exclude:
		if e == mi or e.is_ancestor_of(mi):
			return true
	var p := mi.get_parent()
	while p != null:
		if p is PersonModel:
			return true  # les habitants bougent : pas de trou d'herbe à leur place de départ
		p = p.get_parent()
	return false


## Les positions des touffes (pur) : grille décalée au hasard dans le disque, hors des emprises.
static func scatter(rects: Array[Rect2], disc_radius: float, density: float, seed_value: int) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var buckets := {}
	for r in rects:
		for cx in range(floori(r.position.x / CELL), floori(r.end.x / CELL) + 1):
			for cz in range(floori(r.position.y / CELL), floori(r.end.y / CELL) + 1):
				var k := Vector2i(cx, cz)
				if not buckets.has(k):
					buckets[k] = []
				(buckets[k] as Array).append(r)
	var step := SPACING / sqrt(maxf(density, 0.05))
	var out := PackedVector3Array()
	var x := -disc_radius
	while x <= disc_radius:
		var z := -disc_radius
		while z <= disc_radius:
			var p := Vector2(x + rng.randf_range(-0.45, 0.45) * step, z + rng.randf_range(-0.45, 0.45) * step)
			z += step
			if p.length() > disc_radius:
				continue
			var free := true
			for r: Rect2 in buckets.get(Vector2i(floori(p.x / CELL), floori(p.y / CELL)), []):
				if r.has_point(p):
					free = false
					break
			if free:
				out.append(Vector3(p.x, 0.0, p.y))
		x += step
	return out


## Une touffe : 7 brins fins en éventail, la pointe en UV.y = 1 (c'est elle qui bouge et s'éclaircit). Les normales
## regardent toutes vers le haut : l'herbe est éclairée comme le sol, sans brins sombres.
static func tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := TAU * i / 7.0 + 0.4 * i
		var h := 0.09 + 0.03 * ((i * 7) % 3)
		var lean := Vector3(cos(a), 0, sin(a)) * 0.05
		var side := Vector3(-sin(a), 0, cos(a)) * 0.022
		var base := Vector3(cos(a), 0, sin(a)) * 0.025
		var tip_pos := base + lean + Vector3(0, h, 0)
		var n := Vector3.UP
		st.set_normal(n)
		st.set_uv(Vector2(0, 0))
		st.add_vertex(base - side)
		st.set_normal(n)
		st.set_uv(Vector2(1, 0))
		st.add_vertex(base + side)
		st.set_normal(n)
		st.set_uv(Vector2(0.5, 1))
		st.add_vertex(tip_pos)
	return st.commit()


## Pousse l'herbe sur le village (à appeler une fois le village construit).
## `extra` : des zones sans herbe en plus (la mairie, dont l'intérieur n'a pas de plancher).
func grow(village: Node3D, extra: Array[Rect2] = []) -> void:
	name = "Herbe"
	add_to_group(GROUP_GRASS)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rects := footprints(village, [self])
	rects.append_array(extra)
	points = scatter(rects, radius, Quality.detail_density(), 11)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true  # une nuance par touffe : la pelouse n'est pas un aplat
	mm.mesh = tuft_mesh()
	mm.instance_count = points.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in points.size():
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.75, 1.3))
		mm.set_instance_transform(i, Transform3D(b, points[i]))
		var v := rng.randf_range(0.86, 1.12)
		mm.set_instance_color(i, Color(v, v * rng.randf_range(0.97, 1.03), v * 0.97))
	multimesh = mm
	var amb := get_tree().get_first_node_in_group("ambiance") as Ambiance
	set_colors(Color(amb.season["sol"]) if amb != null and not amb.season.is_empty() else Palette.GROUND)
	Log.info("decor", "Herbe : %d touffes (densité %.2f)" % [points.size(), Quality.detail_density()])


## La couleur de la saison : le pied de la couleur du sol, la pointe plus claire et un peu dorée.
func set_colors(ground_color: Color) -> void:
	material_override = Painted.grass(ground_color, ground_color.lightened(0.3).lerp(Color("f2e27a"), 0.12))
