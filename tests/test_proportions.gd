extends RefCounted
## Le monde à la taille des grosses têtes (ticket #312, docs/systemes/13-nouvelle-image.md) : une seule table des
## cotes (Proportions), lue par le kit Blender et par le jeu ; chaque meuble et chaque porte la respectent ; un
## personnage passe toutes les portes ; les mains tombent sur les objets qu'on prend ; les objets de départ sont posés
## sur leur meuble.

const VillageScript := preload("res://scripts/world/village.gd")
const PropsScript := preload("res://scripts/objects/props.gd")
const PlayerScript := preload("res://scripts/player/player.gd")

var tree: SceneTree


func _village() -> Node3D:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	await tree.process_frame
	return v


## Le kit relit le fichier ligne à ligne (« const NOM := nombre ») : chaque cote doit s'y lire telle que le jeu la voit.
func test_le_kit_lit_la_table() -> String:
	var text := FileAccess.get_file_as_string("res://scripts/core/proportions.gd")
	var re := RegEx.create_from_string("(?m)^const (\\w+) := (-?[0-9.]+)")
	var read := {}
	for m in re.search_all(text):
		read[m.get_string(1)] = float(m.get_string(2))
	var consts: Dictionary = (load("res://scripts/core/proportions.gd") as Script).get_script_constant_map()
	for k: String in consts:
		if not read.has(k):
			return "%s : le kit ne la lit pas (une constante par ligne, un nombre)" % k
		if absf(float(read[k]) - float(consts[k])) > 0.0001:
			return "%s : le kit lit %s, le jeu %s" % [k, read[k], consts[k]]
	for f in DirAccess.get_files_at("res://tools/kit/"):  # les meubles du kit lisent la table, pas d'anciennes cotes
		if f.ends_with(".py") and FileAccess.get_file_as_string("res://tools/kit/" + f).contains("_proportions()") and f != "kit.py":
			return "%s : la table se lit dans kit.py seulement (COTES)" % f
	return ""


## Chaque meuble du village (groupe « meubles ») a une cote de la table ; son plateau est là où l'on pose, et le
## modèle du kit a son dessus à cette hauteur.
func test_chaque_meuble_respecte_la_table() -> String:
	var v: Node3D = await _village()
	var tops := [Proportions.TABLE_TOP, Proportions.COUNTER_TOP, Proportions.CABINET_TOP]
	var msg := ""
	var n := 0
	for m: Node3D in tree.get_nodes_in_group(VillageScript.GROUP_FURNITURE):
		if msg != "" or not v.is_ancestor_of(m):
			continue
		n += 1
		var top := float(m.get_meta("plateau", m.get_meta("assise", -1.0)))
		var allowed: Array = tops if m.has_meta("plateau") else [Proportions.SEAT]
		if not allowed.any(func(t: float) -> bool: return absf(t - top) < 0.001):
			msg = "%s : cote %.3f hors de la table %s" % [m.name, top, allowed]
		elif m.get_child_count() > 0 and not _has_face_at(m, top):
			msg = "%s : le modèle n'a pas son dessus à %.2f m" % [m.name, top]
		elif m.has_meta("plateau") and absf(v.surface_top(m.global_position.x, m.global_position.z) - top) > Proportions.TOLERANCE \
				and str(m.name) != "Table":
			msg = "%s : on ne pose pas à la hauteur du plateau (%.3f au lieu de %.3f)" % [m.name,
				v.surface_top(m.global_position.x, m.global_position.z), top]
	v.free()
	if msg == "" and n < 12:
		msg = "seulement %d meubles vérifiés" % n
	return msg


## Le modèle (kit ou boîte) a-t-il une face horizontale à la hauteur `top` (au moins quatre sommets à cette hauteur) ?
static func _has_face_at(m: Node3D, top: float) -> bool:
	var found := 0
	var meshes: Array = m.find_children("*", "MeshInstance3D", true, false)
	if m is MeshInstance3D:
		meshes.append(m)
	for mi: MeshInstance3D in meshes:
		if mi.mesh == null:
			continue
		var xf := m.global_transform.affine_inverse() * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var verts: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for p in verts:
				if absf((xf * p).y - top) < Proportions.TOLERANCE:
					found += 1
					if found >= 4:
						return true
	return false


## Les portes : simples ou à deux battants, à la hauteur de la table ; un personnage y passe avec de la marge, et le
## joueur virtuel trouve un chemin de la place jusqu'à l'intérieur de chaque bâtiment.
func test_un_personnage_passe_toutes_les_portes() -> String:
	if Proportions.DOOR_HEIGHT < Proportions.CHARACTER_HEIGHT + 0.4:
		return "porte trop basse pour une grosse tête"
	if Proportions.DOOR_WIDTH < 2.0 * Proportions.BODY_RADIUS + 0.3:
		return "porte trop étroite"
	var v: Node3D = await _village()
	var nav := NavGrid.build(v)
	var from := Vector3(0.5, 0, 0.5)
	var msg := ""
	var inside := {"la mairie": Vector3(0, 0, -5.4)}
	for b: Building in (v.buildings as Dictionary).values():
		if not [Proportions.DOOR_WIDTH, Proportions.DOUBLE_DOOR_WIDTH].has(b.door_width):
			msg = "%s : porte de %.2f m, hors de la table" % [b.name, b.door_width]
		inside[str(b.name)] = b.transform * Vector3(0, 0, b.size.y / 2.0 - 1.0)
	for k: String in inside:
		var at: Vector3 = inside[k]
		var path: Array[Vector3] = nav.path(from, at)
		if msg == "" and (path.is_empty() or Vector2(path.back().x - at.x, path.back().z - at.z).length() > 0.5):
			msg = "%s : pas de chemin jusqu'à l'intérieur (porte trop étroite ?)" % k
	v.free()
	return msg


## Les mains tombent sur les objets : bras le long du corps, la main est à la hauteur de la table ; une table et un
## comptoir sont entre la main et le menton (on prend et on pose sans lever les bras) ; la pile repose sur les mains
## tendues, sous le menton, et passe devant le visage.
func test_les_mains_tombent_sur_les_objets() -> String:
	var m := PersonModel.new()
	tree.root.add_child(m)
	await tree.process_frame
	var rest := m.right_hand().origin
	m.hold = 2
	for i in 40:
		await tree.process_frame
	var held := m.right_hand().origin
	m.free()
	var chin := Proportions.CHARACTER_HEIGHT - Proportions.HEAD_HEIGHT
	if absf(rest.y - Proportions.HAND_HEIGHT) > 0.03:
		return "main au repos à %.2f m (table : %.2f m)" % [rest.y, Proportions.HAND_HEIGHT]
	for t: float in [Proportions.TABLE_TOP, Proportions.COUNTER_TOP]:
		if t < Proportions.HAND_HEIGHT or t > chin:
			return "plateau à %.2f m : hors de la main (%.2f) et du menton (%.2f)" % [t, Proportions.HAND_HEIGHT, chin]
	if absf(PlayerScript.STACK_BASE - held.y) > 0.05:
		return "le bas de la pile (%.2f m) n'est pas sur les mains (%.2f m)" % [PlayerScript.STACK_BASE, held.y]
	if PlayerScript.STACK_BASE > chin:
		return "la pile commence au-dessus du menton"
	var back := PlayerScript.STACK_AHEAD - PropModels.size("chemise").z / 2.0
	if absf(back - held.z) > 0.06:
		return "le bord arrière de la pile (%.2f m devant) n'est pas sur les mains (%.2f m)" % [back, held.z]
	return ""


## Les objets de départ (data/objets.json, [x, z]) sont posés sur la surface sous eux : sur la table du conseil, le
## comptoir, le bureau du maire ; les piles s'empilent.
func test_les_objets_de_depart_sont_poses() -> String:
	var v: Node3D = await _village()
	var msg := ""
	var on_furniture := 0
	for raw: Dictionary in PropsScript.load_data():
		if (raw["position"] as Array).size() != 2:
			msg = "%s : position [x, z] attendue" % raw["id"]
			break
		var d: Dictionary = PropsScript.placed(raw, v)
		var h := PropModels.size(str(d["type"])).y
		var top: float = v.surface_top(float(d["position"][0]), float(d["position"][2]))
		var bottom := float(d["position"][1]) - h / 2.0
		var want := top + int(d.get("pile", 0)) * (h + PropsScript.STACK_GAP) + PropsScript.STACK_GAP
		if absf(bottom - want) > 0.001:
			msg = "%s : posé à %.3f au lieu de %.3f" % [d["id"], bottom, want]
			break
		if [Proportions.TABLE_TOP, Proportions.COUNTER_TOP].any(func(t: float) -> bool: return absf(t - top) < 0.001):
			on_furniture += 1
	v.free()
	if msg == "" and on_furniture < 8:
		msg = "seulement %d objets sur une table ou un comptoir" % on_furniture
	return msg
