extends RefCounted
## À qui l'on parle : on vise l'habitant qu'on regarde, pas à travers un mur, et chaque habitant posté du village a une
## place d'où lui parler (essai du chapitre du 04/12 : Gérard et Nadia, au fond de la table du conseil, étaient hors de
## portée ; le joueur virtuel restait 158 s à chercher).

const HandsScript := preload("res://scripts/player/hands.gd")
const NavScript := preload("res://scripts/core/nav_grid.gd")
const VillageScript := preload("res://scripts/world/village.gd")

const MIN_SPOTS := 4  ## (25 cm de côté chacune : un bon pas de large)

var tree: SceneTree


func _body(root: Node3D, body: StaticBody3D, size: Vector3, at: Vector3) -> void:
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	body.position = at
	root.add_child(body)


## Deux habitants devant soi : celui qu'on regarde l'emporte sur un plus proche, un peu de côté (Monique, assise
## devant Gérard) ; à écart égal, le plus proche.
func test_on_vise_celui_qu_on_regarde() -> String:
	if HandsScript.front_score(1.0, 1.9) >= HandsScript.front_score(0.92, 0.9):
		return "celui qu'on regarde (1,9 m, dans l'axe) devrait passer avant le voisin (0,9 m, à 23°)"
	if HandsScript.front_score(0.95, 1.0) >= HandsScript.front_score(0.95, 2.0):
		return "à écart égal, le plus proche"
	return ""


## Un mur cache l'habitant ; une table, un comptoir ou un autre habitant, non.
func test_un_mur_cache_une_table_non() -> String:
	var root := Node3D.new()
	tree.root.add_child(root)
	_body(root, StaticBody3D.new(), Vector3(0.16, 2.4, 3.0), Vector3(0, 1.2, 0))  # une cloison en x = 0
	_body(root, StaticBody3D.new(), Vector3(0.8, 0.72, 1.8), Vector3(0, 0.36, 5))  # une table en z = 5
	var person := AnimatableBody3D.new()
	person.add_to_group("obstacle_pnj")
	_body(root, person, Vector3(0.48, 1.4, 0.48), Vector3(0, 0.7, 10))  # un habitant en z = 10
	await tree.physics_frame
	await tree.physics_frame
	var space := root.get_world_3d().direct_space_state
	var msg := ""
	if HandsScript.sight_clear(space, Vector3(-1, 0, 0), Vector3(1, 0, 0)):
		msg = "on ne parle pas à travers une cloison"
	elif not HandsScript.sight_clear(space, Vector3(-1, 0, 5), Vector3(1, 0, 5)):
		msg = "on parle par-dessus une table"
	elif not HandsScript.sight_clear(space, Vector3(-1, 0, 10), Vector3(1, 0, 10)):
		msg = "un habitant n'en cache pas un autre"
	root.free()
	return msg


## Test d'expérience : chaque habitant posté au début de la journée (mairie, conseil, commerces) a au moins une place
## libre, qu'on atteint à pied depuis la place du village, d'où lui parler : à portée de voix, sans mur entre les deux.
func test_chaque_habitant_a_une_place_d_ou_lui_parler() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	for _i in 3:
		await tree.physics_frame
	var nav: NavGrid = NavScript.build(v)
	var space := v.get_world_3d().direct_space_state
	var reach := _reachable(nav, nav.nearest_free(Vector3(0, 0, 2)))
	var lost: Array[String] = []
	for i: int in v.all_npcs.size():
		var at: Vector3 = v.all_npcs[i].global_position
		if absf(at.x) > NavScript.HALF - 1.0 or absf(at.z) > NavScript.HALF - 1.0:
			continue  # (hors du village)
		if not _has_spot(nav, reach, space, at):
			lost.append("%s (%.1f ; %.1f)" % [v.role_of(i), at.x, at.z])
	v.free()
	return "" if lost.is_empty() else "personne ne peut parler à : " + ", ".join(lost)


## Test d'expérience (ticket #353) : chaque habitant posté a une place libre, atteignable, d'où, en le regardant, c'est
## **lui** qu'on vise, et pas un voisin assis devant (Gérard derrière Monique, Nadia derrière le conseiller, à la table
## du conseil).
func test_aucun_habitant_poste_n_est_cache_par_un_autre() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	for _i in 3:
		await tree.physics_frame
	var nav: NavGrid = NavScript.build(v)
	var space := v.get_world_3d().direct_space_state
	var reach := _reachable(nav, nav.nearest_free(Vector3(0, 0, 2)))
	var at: Array[Vector3] = []
	for n: Node3D in v.all_npcs:
		at.append(n.global_position)
	var hidden: Array[String] = []
	var roles: Array[String] = []
	for i: int in at.size():
		roles.append(str(v.role_of(i)))
		if absf(at[i].x) > NavScript.HALF - 1.0 or absf(at[i].z) > NavScript.HALF - 1.0:
			continue  # (hors du village)
		if not _has_spot(nav, reach, space, at[i], at, i):
			hidden.append("%s (%.1f ; %.1f)" % [v.role_of(i), at[i].x, at[i].z])
	v.free()
	for who: String in ["conseil_0", "conseil_1", "conseil_2", "conseil_3"]:  # (Gérard, Monique, Nadia, le conseiller)
		if not roles.has(who):
			return "%s n'est pas assis à la table du conseil (habitants : %s)" % [who, ", ".join(roles)]
	return "" if hidden.is_empty() else "toujours un autre devant : " + ", ".join(hidden)


## Une place d'où parler à l'habitant en `at` ; avec `all` et `me`, des places (au moins `MIN_SPOTS` cases de la grille,
## pas un seul carreau à trouver au centimètre près) d'où, en le regardant, c'est lui qu'on vise.
func _has_spot(nav: NavGrid, reach: Dictionary, space: PhysicsDirectSpaceState3D, at: Vector3, all: Array[Vector3] = [],
		me := -1) -> bool:
	var seen := func(from: Vector3, to: Vector3) -> bool: return HandsScript.sight_clear(space, from, to)
	var found := 0
	var c := nav.cell_of(at)
	var r := int(ceil(HandsScript.TALK_REACH / NavScript.CELL))
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var cell := Vector2i(c.x + dx, c.y + dz)
			if not reach.has(cell):
				continue
			var p := nav.center_of(cell)
			if Vector2(p.x - at.x, p.z - at.z).length() >= HandsScript.TALK_REACH - 0.1 or not seen.call(p, at):
				continue
			if me < 0:
				return true
			var fwd := Vector3(at.x - p.x, 0, at.z - p.z).normalized()
			var from_here := func(to: Vector3) -> bool: return HandsScript.sight_clear(space, p, to)
			if HandsScript.pick_npc(p, fwd, all, from_here) == me:
				found += 1
	return found >= MIN_SPOTS


## Les cases libres reliées au départ (parcours en largeur, quatre voisines).
func _reachable(nav: NavGrid, start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if not seen.has(n) and nav.grid.is_in_boundsv(n) and not nav.grid.is_point_solid(n):
				seen[n] = true
				todo.append(n)
	return seen


## Test d'expérience : aucun habitant n'est posté dans un obstacle du kit (banc, appentis, pots : `kit.solid`). Bernard
## attendait debout dans le banc de sa maison, son haut blanc passé à travers le dossier (retour de l'auteur, #318).
func test_aucun_habitant_dans_un_meuble_du_kit() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	var solids: Array[Node] = v.find_children("Solide*", "StaticBody3D", true, false)
	var inside: Array[String] = []
	for i: int in v.all_npcs.size():
		var at: Vector3 = v.all_npcs[i].global_position
		for b: Node in solids:
			var cs := (b as Node3D).get_child(0) as CollisionShape3D
			var local: Vector3 = (b as Node3D).global_transform.affine_inverse() * at
			var half: Vector3 = (cs.shape as BoxShape3D).size / 2.0 + Vector3.ONE * Proportions.BODY_RADIUS
			if absf(local.x) < half.x and absf(local.z) < half.z:
				inside.append("%s (%.1f ; %.1f) dans %s" % [v.role_of(i), at.x, at.z, b.get_parent().get_parent().name])
	var n := solids.size()
	v.free()
	if n < 3:
		return "les meubles du kit devant les maisons devraient être des obstacles : %d trouvé(s)" % n
	return "" if inside.is_empty() else "habitants dans un meuble : " + ", ".join(inside)
