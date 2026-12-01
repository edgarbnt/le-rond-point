extends RefCounted
## Les véhicules conduisibles (ticket #131).

const VehiclesScript := preload("res://scripts/world/vehicles.gd")

var tree: SceneTree


func _make() -> Node3D:
	var v: Node3D = VehiclesScript.new()
	tree.root.add_child(v)
	return v


func test_monter_et_descendre() -> String:
	var v := _make()
	var msg := ""
	if not v.act(1, "monter:velo"):
		msg = "on doit pouvoir monter sur le vélo"
	elif v.driven_by(1) != "velo" or v.speed_of(1) <= 5.6:
		msg = "à vélo, on va plus vite qu'en courant (%s)" % v.speed_of(1)
	elif v.act(2, "monter:velo"):
		msg = "le vélo est déjà pris"
	elif v.act(1, "monter:voiturette"):
		msg = "on ne conduit pas deux véhicules à la fois"
	elif not v.act(1, "descendre") or v.driven_by(1) != "" or v.speed_of(1) != 0.0:
		msg = "on doit pouvoir descendre"
	v.free()
	return msg


func test_vehicule_le_plus_proche() -> String:
	var v := _make()
	var at: Vector3 = VehiclesScript.DEFS["voiturette"]["position"] + Vector3(0.8, 0, 0)
	var got: String = v.nearest_free(at)
	var far: String = v.nearest_free(Vector3(0, 0, -30))
	v.free()
	return "" if got == "voiturette" and far == "" else "%s / %s" % [got, far]


func test_le_tracteur_est_un_engin() -> String:
	return "" if VehiclesScript.DEFS["tracteur"].get("role", "") == "agent" else "le tracteur doit être réservé à l'agent"


func test_les_modeles_se_construisent() -> String:
	for id: String in VehiclesScript.DEFS:
		var m: Node3D = VehiclesScript.build_model(id)
		var n := 0  # toutes les surfaces (un modèle du kit, ticket #214 : une par couleur)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			n += (mi as MeshInstance3D).mesh.get_surface_count()
		m.free()
		if n < 4:
			return "%s : modèle vide" % id
	return ""


func test_descendre_d_un_engin_precis() -> String:
	var v := _make()  # (ticket #178) une demande « descendre:velo » en retard ne fait pas descendre de la voiturette
	v.act(1, "monter:velo")
	var late: bool = v.act(1, "descendre:voiturette")
	var ok: bool = v.act(1, "descendre:velo")
	var msg := "" if not late and ok and v.driven_by(1) == "" else "descendre:<engin> : %s / %s" % [late, ok]
	v.free()
	return msg
