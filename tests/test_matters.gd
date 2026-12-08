extends RefCounted
## Les matières de la nouvelle image (ticket #316, scripts/core/matters.gd) : ce que voit le joueur.

const M := preload("res://scripts/core/matters.gd")
const Rig := preload("res://scripts/world/person_rig.gd")

var tree: SceneTree


## La brique : des joints clairs et en creux entre des briques plus sombres, aux teintes qui varient.
func test_la_brique_a_ses_joints() -> String:
	var maps := M.make_maps("brique", 128)
	var albedo: Image = maps["albedo"]
	var height: Image = maps["height"]
	var mortar := 0.0
	var brick := 0.0
	var nm := 0
	var nb := 0
	var shades := {}
	for y in 128:
		for x in 128:
			var lum := albedo.get_pixel(x, y).get_luminance()
			if height.get_pixel(x, y).r < 0.2:
				mortar += lum
				nm += 1
			else:
				brick += lum
				nb += 1
				shades[snappedf(albedo.get_pixel(x, y).r, 0.05)] = true
	if nm == 0 or nb == 0:
		return "ni joints ni briques (%d, %d)" % [nm, nb]
	if mortar / nm <= brick / nb + 0.15:
		return "les joints ne sont pas plus clairs que les briques"
	if shades.size() < 4:
		return "toutes les briques ont la même teinte"
	return ""


## Chaque matière existe et se règle avec la qualité : en « bas », ni relief ni translucidité.
func test_chaque_matiere_et_la_qualite() -> String:
	var before := Quality.level()
	var msg := ""
	for level: String in ["haut", "bas"]:
		Quality.set_level(level, false)
		for kind: String in M.KINDS:
			var mat := M.material(kind, Color("a0533c"))
			if mat == null:
				msg = "pas de matière « %s »" % kind
			elif level == "bas" and not mat is StandardMaterial3D:
				msg = "« %s » en qualité basse : la matière simple attendue" % kind
			elif mat is StandardMaterial3D:
				var sm := mat as StandardMaterial3D
				if level == "bas" and (sm.normal_enabled or sm.subsurf_scatter_enabled):
					msg = "« %s » en qualité basse : relief ou translucidité" % kind
				elif level == "haut" and not kind in ["lisse", "verre", "zinc"] and not sm.normal_enabled:
					msg = "« %s » en qualité haute : sans relief" % kind
			elif level == "haut" and kind in M.BATI:
				var sh := mat as ShaderMaterial
				if float(sh.get_shader_parameter("normal_strength")) <= 0.0:
					msg = "« %s » en qualité haute : sans relief" % kind
	Quality.set_level(before, false)
	return msg


## Les pièces des personnages prennent leur matière d'après le nom de la fabrique ; l'intérieur de la bouche garde la
## sienne.
func test_les_pieces_des_personnages() -> String:
	var cases := {"peau_e2b296": "peau", "peau_bouche_e2b296_0": "peau", "peau_bouche_e2b296_1": "",
		"tissu_2f3a5c": "tissu", "cheveux_bdb6ad": "cheveux", "lisse_1f1a17_35": "lisse", "tricolore_2": "tissu",
		"pupille": "lisse"}
	for name: String in cases:
		if Rig.matter_of(name) != cases[name]:
			return "« %s » : « %s » au lieu de « %s »" % [name, Rig.matter_of(name), cases[name]]
	return ""


## Le vécu (ticket #318) : le pied des murs de brique est humide et moussu, les toits ont leur mousse ; la route n'a
## ni l'un ni l'autre. Chaque bâtiment varie un peu.
func test_le_vecu_du_bati() -> String:
	var before := Quality.level()
	Quality.set_level("haut", false)
	var msg := ""
	var wall := M.material("brique", Color("a0533c"), true) as ShaderMaterial
	var roof := M.material("tuile", Color("b4603f"), true) as ShaderMaterial
	var road := M.material("enrobe", Color("6f6b66"), true) as ShaderMaterial
	if wall == null or roof == null or road == null:
		msg = "le bâti doit passer par le shader du vécu"
	elif float(wall.get_shader_parameter("damp")) <= 0.0 or float(wall.get_shader_parameter("streaks")) <= 0.0:
		msg = "la brique sans humidité au pied ni coulures"
	elif float(roof.get_shader_parameter("roof_moss")) <= 0.0:
		msg = "la tuile sans mousse"
	elif float(road.get_shader_parameter("damp")) > 0.0:
		msg = "la route ne doit pas mousser"
	elif float(wall.get_shader_parameter("variation")) <= 0.0:
		msg = "chaque bâtiment doit varier un peu"
	Quality.set_level(before, false)
	return msg


## Les nouvelles matières ont des cartes qui varient (pas d'aplat) : pierre, enduit, bois, enrobé, terre.
func test_les_nouvelles_matieres_ne_sont_pas_des_aplats() -> String:
	for kind: String in ["pierre", "enduit", "bois", "enrobe", "terre"]:
		var maps := M.make_maps(kind, 64)
		var lo := 1.0
		var hi := 0.0
		for y in 64:
			for x in 64:
				var l: float = (maps["albedo"] as Image).get_pixel(x, y).get_luminance()
				lo = minf(lo, l)
				hi = maxf(hi, l)
		if hi - lo < 0.06:
			return "« %s » est un aplat (%.2f à %.2f)" % [kind, lo, hi]
	return ""
