extends RefCounted
## Rien ne scintille (ticket #387) : deux surfaces visibles, du même côté, à moins de 2 mm l'une de l'autre, se battent
## à l'écran (le « z-fighting »). Le contrôle les trouve, sur des cas faits à la main ; puis le village entier, mailles
## du kit comprises, n'en a aucune.

const DC := preload("res://scripts/core/decor_check.gd")
const VillageScript := preload("res://scripts/world/village.gd")
const P := preload("res://scripts/core/proportions.gd")

var tree: SceneTree


func _slab(root: Node3D, n: String, top: float, color: Color, x := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = n
	var b := BoxMesh.new()
	b.size = Vector3(1, 0.06, 1.0 if x == 0.0 else 0.8)  # (la seconde plus étroite : leurs côtés ne sont pas au même plan)
	m.mesh = b
	m.position = Vector3(x, top - 0.03, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	root.add_child(m)
	return m


func test_deux_dessus_au_meme_niveau_scintillent() -> String:
	var r := Node3D.new()
	_slab(r, "Herbe", 0.0, Color.GREEN)
	_slab(r, "Plancher", 0.001, Color.BROWN, 0.5)  # 1 mm au-dessus, recouvre la moitié
	var found: Array = DC.coplanar(r)
	r.free()
	if found.size() != 1:
		return "attendu une paire qui scintille : %s" % [found]
	var names := "%s %s" % [found[0]["a"], found[0]["b"]]  # (l'aire : au moins le seuil, le contrôle s'arrête là)
	return "" if names.contains("Herbe") and names.contains("Plancher") else "la paire : %s" % names


## Ticket #399 (retour sur 0.4.0 : « le panneau STOP scintille ») : deux plaques d'un même modèle, leurs dos dans le
## même plan, côté poteau. Le contrôle croyait ces dos tournés vers l'intérieur (vers le milieu du modèle entier).
func test_les_dos_de_deux_plaques_d_un_meme_modele() -> String:
	var r := Node3D.new()
	var mesh := ArrayMesh.new()
	for piece: Array in [[Vector3(0.5, 0.5, 0.03), Vector3(0, 0, 0), Color.WHITE],  # la plaque blanche
			[Vector3(0.45, 0.45, 0.034), Vector3(0, 0, -0.002), Color.RED],  # la rouge : 2 mm devant, même dos
			[Vector3(0.07, 2.0, 0.07), Vector3(0, -0.8, 0.06), Color.GRAY]]:  # le poteau, derrière
		var box := BoxMesh.new()
		box.size = piece[0]
		var st := SurfaceTool.new()
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, piece[1]))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = piece[2]
		st.set_material(mat)
		st.commit(mesh)
	var m := MeshInstance3D.new()
	m.name = "Stop"
	m.mesh = mesh
	for i in 3:
		m.set_surface_override_material(i, mesh.surface_get_material(i))
	r.add_child(m)
	var found: Array = DC.coplanar(r)
	r.free()
	return "" if found.size() == 1 else "attendu une paire (les deux dos) : %s" % [found]


func test_un_ecart_de_couche_suffit() -> String:
	var r := Node3D.new()
	_slab(r, "Herbe", P.GROUND_TOP, Color.GREEN)
	_slab(r, "Plancher", P.FLOOR_TOP, Color.BROWN, 0.5)
	var found: Array = DC.coplanar(r)
	r.free()
	return "" if found.is_empty() else "%.0f mm d'écart : rien ne devrait scintiller (%s)" % [P.FLOOR_TOP * 1000, found]


func test_la_meme_matiere_ne_se_voit_pas() -> String:
	var r := Node3D.new()
	_slab(r, "Pavé A", 0.0, Color.GRAY)
	_slab(r, "Pavé B", 0.0005, Color.GRAY, 0.5)  # la même couleur l'une sur l'autre : on ne voit rien
	var found: Array = DC.coplanar(r)
	r.free()
	return "" if found.is_empty() else "même matière : rien attendu (%s)" % [found]


func test_les_couches_au_sol_sont_espacees() -> String:
	var layers: Array[float] = [P.GROUND_TOP, P.FLOOR_TOP, P.PAVING_TOP, P.ROAD_CROSS_TOP, P.ROAD_TOP, P.MARKING_TOP]
	for i in range(1, layers.size()):
		if layers[i] - layers[i - 1] < P.LAYER_GAP - 0.0001:
			return "couches %d et %d à %.1f mm (au moins %.0f mm)" % [i - 1, i, (layers[i] - layers[i - 1]) * 1000,
				P.LAYER_GAP * 1000]
	return ""


func test_rien_ne_scintille_dans_le_village() -> String:
	var v: Node3D = VillageScript.new()
	tree.root.add_child(v)
	await tree.process_frame
	var found: Array = DC.coplanar(v)
	v.free()
	if found.is_empty():
		return ""
	var lines := []
	for f: Dictionary in found.slice(0, 12):
		lines.append("%s / %s (%.4f m², à %.3f m)" % [f["a"], f["b"], f["aire"], f["hauteur"]])
	return "%d paire(s) de surfaces scintillent :\n    %s" % [found.size(), "\n    ".join(lines)]
