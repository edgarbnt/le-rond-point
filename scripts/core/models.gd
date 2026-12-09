class_name Models
extends RefCounted
## Les modèles du kit Blender (ticket #214) : assets/modeles/<nom>.glb, générés par tools/kit/ (tools/godot.sh kit).
## `Models.instance("maison_0")` : le modèle, prêt à poser. Chaque matériau « c_<hex> » devient la matière peinte de
## cette couleur (scripts/core/painted.gd), partagée : les vitres s'allument la nuit comme partout. Les pièces par rôle :
##   feuillage_0/1/2   recoloré selon la saison (groupe Ambiance.GROUP_LEAVES, nuance gardée : 0, +0,1, −0,08)
##   branches          les branches nues (novembre) : cachées par défaut (Ambiance.GROUP_BRANCHES)
##   accent            fleurs et fruits de saison : cachés par défaut (Ambiance.GROUP_ACCENT)
##   detail            les accessoires fins (gouttières, descentes de zinc) : hors du contrôle du décor. Joints en une
##                     pièce, leur enveloppe convexe irait du sol au faîtage et avalerait la boutique (#318)
## Un modèle est un seul objet pour le contrôle du décor (DecorCheck.weld).

const DIR := "res://assets/modeles/"
const SHADES := [0.0, 0.1, -0.08]

static var _cache := {}


static func exists(model: String) -> bool:
	return ResourceLoader.exists(DIR + model + ".glb")


## Le modèle, peint. `world` : la texture de pinceau fixée au monde (décor immobile) ; false : elle suit l'objet.
## `tint` : la couleur des matériaux « c_teinte » (et « c_teinte_sombre », plus foncée) : un véhicule et ses variantes.
static func instance(model: String, world := true, tint := Color("8fa0b0")) -> Node3D:
	var scene: PackedScene = _cache.get(model)
	if scene == null:
		scene = load(DIR + model + ".glb") as PackedScene
		if scene == null:
			Log.error("modeles", "Modèle introuvable : " + model)
			return Node3D.new()
		_cache[model] = scene
	var root := scene.instantiate() as Node3D
	root.name = "Kit_" + model  # (pas le nom de son groupe : « PanneauStop », « Maison0 »…)
	paint(root, world, tint)
	DecorCheck.weld(root)
	root.set_meta("kit", model)  ## (les tests reconnaissent un modèle du kit)
	return root


## Remplace les matériaux « c_<hex> » par la matière peinte (« c_<hex>_brique » : la matière de la nouvelle image,
## `Matters`, ticket #316), et range les pièces par rôle.
static func paint(root: Node, world := true, tint := Color("8fa0b0")) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			var nm := m.resource_name if m != null else ""
			if nm.begins_with("c_teinte"):
				mi.set_surface_override_material(s, Painted.material(tint.darkened(0.18) if nm.ends_with("sombre") else tint, world))
			elif nm.begins_with("c_") and Matters.is_kind(nm.substr(9)):  # « c_<hex>_<matière> » (ticket #316)
				mi.set_surface_override_material(s, Matters.material(nm.substr(9), Color(nm.substr(2, 6)), world))
			elif nm.begins_with("c_"):
				mi.set_surface_override_material(s, Painted.material(Color(nm.substr(2, 6)), world))
		var r := str(mi.name)
		if r.begins_with("feuillage"):
			mi.add_to_group(Ambiance.GROUP_LEAVES)
			mi.set_meta("nuance", SHADES[int(r.right(1)) % SHADES.size()] if r.right(1).is_valid_int() else 0.0)
		elif r.begins_with("branches"):
			mi.add_to_group(Ambiance.GROUP_BRANCHES)
			mi.visible = false
		elif r.begins_with("accent"):
			mi.add_to_group(Ambiance.GROUP_ACCENT)
			mi.visible = false
		elif r.begins_with("detail"):  # le zinc, fin et accroché au mur : pas un volume du contrôle du décor
			mi.set_meta("decor_ignore", true)
	for n in root.find_children("solide*", "MeshInstance3D", true, false):
		_make_solid(n as MeshInstance3D)


## Une boîte « solide_N » du kit (`kit.solid`) : invisible, elle devient une collision à sa place. On ne traverse plus
## un banc ou un appentis, la grille des chemins les contourne et aucun habitant ne s'y tient (#318).
static func _make_solid(mi: MeshInstance3D) -> void:
	var box := mi.get_aabb()
	var body := StaticBody3D.new()
	body.name = "Solide" + str(mi.name).trim_prefix("solide")
	body.transform = mi.transform.translated_local(box.get_center())
	var shape := BoxShape3D.new()
	shape.size = box.size
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	var parent := mi.get_parent()
	parent.add_child(body)
	parent.remove_child(mi)
	mi.free()
