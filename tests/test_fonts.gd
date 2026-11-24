extends RefCounted
## Polices de la planche : présentes, importées, avec leur licence, utilisées par le jeu.

const F := preload("res://scripts/core/fonts.gd")

var tree: SceneTree


func test_toutes_les_polices_se_chargent() -> String:
	for key: String in F.FILES:
		var path: String = F.DIR + F.FILES[key]
		if not ResourceLoader.exists(path):
			return "fichier absent ou non importé : %s (Git LFS récupéré ?)" % path
		if not load(path) is FontFile:
			return "pas une police : " + path
	return ""


func test_pas_d_avertissement_de_police() -> String:
	var before := Log.warning_count
	for f: Font in [F.title(), F.heading(), F.text(), F.text_bold(), F.hand(), F.typewriter(), F.mono(), F.mono_bold()]:
		if F.is_engine_fallback(f):
			return "une police est remplacée par celle du moteur"
	return "" if Log.warning_count == before else "avertissement de police dans le journal"


func test_bonnes_familles() -> String:
	var expected := [[F.title(), "Barlow Condensed"], [F.text(), "Archivo"], [F.hand(), "Caveat"],
		[F.typewriter(), "Special Elite"], [F.mono(), "IBM Plex Mono"]]
	for pair: Array in expected:
		var font: Font = pair[0]
		var base: Font = font.base_font if font is FontVariation else font
		if not (base as FontFile).font_name.begins_with(pair[1]):
			return "« %s » au lieu de « %s »" % [(base as FontFile).font_name, pair[1]]
	return ""


func test_chaque_police_a_sa_licence() -> String:
	var licences := FileAccess.get_file_as_string(F.DIR + "LICENCES.md")
	for file: String in F.FILES.values():
		if not licences.contains(file.get_basename()):
			return "%s n'est pas dans LICENCES.md" % file
	for txt: String in ["OFL-barlowcondensed.txt", "OFL-archivo.txt", "OFL-caveat.txt", "OFL-ibmplexmono.txt", "LICENSE-specialelite.txt"]:
		if not FileAccess.file_exists(F.DIR + txt):
			return "texte de licence absent : " + txt
	return ""


func test_interface_en_archivo() -> String:
	var engine_font := ThemeDB.fallback_font
	var default_theme := ThemeDB.get_default_theme()
	var default_font := default_theme.default_font
	F.apply_to_interface()
	var ok := ThemeDB.fallback_font == F.text() and default_theme.default_font == F.text()
	ThemeDB.fallback_font = engine_font  # ne pas changer la police des autres tests
	default_theme.default_font = default_font
	return "" if ok else "Archivo doit devenir la police par défaut de l'interface"


func test_theme_en_archivo() -> String:
	var t: Theme = F.theme()
	var base: Font = t.default_font.base_font if t.default_font is FontVariation else t.default_font
	return "" if (base as FontFile).font_name.begins_with("Archivo") else "le thème n'utilise pas Archivo"


func test_panneaux_du_village_en_barlow() -> String:
	var v: Node3D = load("res://scripts/world/village.gd").new()
	tree.root.add_child(v)
	var stop: Label3D = v.find_child("TexteStop", true, false)
	var ok := stop != null and stop.font == F.title()
	v.free()
	return "" if ok else "le panneau STOP n'utilise pas Barlow Condensed"
