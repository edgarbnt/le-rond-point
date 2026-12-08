extends RefCounted
## Les réglages de qualité de l'image (ticket #250) : choix automatique selon la carte graphique, niveaux complets.

const QualityScript := preload("res://scripts/core/quality.gd")


func test_choix_automatique_selon_la_carte() -> String:
	var cases := [
		["AMD Radeon RX 5600 XT", RenderingDevice.DEVICE_TYPE_DISCRETE_GPU, "haut"],
		["Apple M4", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "haut"],
		["AMD Radeon(TM) Graphics", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "bas"],
		["Intel(R) Iris(R) Xe Graphics", RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, "bas"],
		["llvmpipe (LLVM 19.1.1, 256 bits)", RenderingDevice.DEVICE_TYPE_CPU, "bas"],
		["Intel(R) UHD Graphics 620", -1, "bas"],
		["NVIDIA GeForce RTX 3060", -1, "haut"],
		["Carte inconnue", -1, "moyen"],
	]
	for c: Array in cases:
		var got: String = QualityScript.auto_level(c[0], c[1])
		if got != c[2]:
			return "%s : %s attendu, %s obtenu" % [c[0], c[2], got]
	return ""


func test_les_niveaux_sont_complets_et_ordonnes() -> String:
	var keys := ["scale", "fsr", "msaa", "fxaa", "shadow_size", "shadow_splits", "soft_shadows", "ssao_quality", "detail", "env"]
	for lv: String in QualityScript.LEVELS:
		for k: String in keys:
			if not (QualityScript.PRESETS[lv] as Dictionary).has(k):
				return "%s : il manque « %s »" % [lv, k]
	var lo: Dictionary = QualityScript.PRESETS["bas"]
	var hi: Dictionary = QualityScript.PRESETS["haut"]
	if float(lo["scale"]) > float(hi["scale"]) or float(lo["detail"]) > float(hi["detail"]):
		return "« bas » doit coûter moins que « haut »"
	if QualityScript.next_level("haut") != "bas" or QualityScript.next_level("bas") != "moyen":
		return "F9 doit faire bas → moyen → haut → bas"
	return ""


func test_captures_en_haut() -> String:
	# les tests tournent sans écran : le niveau est celui de référence
	return "" if QualityScript.level() == "haut" else "niveau attendu en test : haut, obtenu %s" % QualityScript.level()


## Godot 4.5 se figeait en compilant des shaders neufs quand les fils de travail (un par cœur) étaient tous pris
## (ticket #318, docs/qualite.md) : on en garde assez, même sur une petite machine.
func test_assez_de_fils_pour_compiler_les_shaders() -> String:
	var n := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
	if n < 12:
		return "threading/worker_pool/max_threads vaut %d : au moins 12 attendus" % n
	return ""
