extends RefCounted

const P := preload("res://scripts/core/painted.gd")


func test_texture_generee() -> String:
	var t: ImageTexture = P.texture()
	return "" if t.get_width() == 256 and t.get_height() == 256 else "taille inattendue"


func test_materiaux_partages() -> String:
	var a: StandardMaterial3D = P.material(Color("c8553d"))
	var b: StandardMaterial3D = P.material(Color("c8553d"))
	var c: StandardMaterial3D = P.material(Color("c8553d"), false)
	if a != b:
		return "deux matériaux pour la même couleur"
	if a == c:
		return "le matériau monde et le matériau objet devraient différer"
	return ""
