class_name Quality
extends RefCounted
## Réglages de qualité de l'image (ticket #250, docs/systemes/05-image.md) : « bas », « moyen », « haut ».
## Choisis automatiquement au premier lancement d'après la carte graphique (carte intégrée → bas), retenus dans
## user://reglages.cfg (section « image », clé « qualite » : « auto » ou un niveau), changeables avec F9.
## Captures et tests : « haut » par défaut (l'image de référence), ou --qualite=bas|moyen|haut.
##
## Ce que règle un niveau : l'échelle de rendu (FSR), l'anticrénelage, les ombres du soleil, l'ombre de contact
## (SSAO), la lumière rebondie (SSIL), la densité des détails animés (herbe : `detail_density()`), et (ticket #319,
## d'après le banc de mesure `Bench`) le seuil des modèles simplifiés au loin (« lod », en pixels d'erreur tolérés) et la
## distance des ombres du soleil.

const LEVELS: Array[String] = ["bas", "moyen", "haut"]
const SECTION := "image"
const KEY := "qualite"

## Les niveaux. « env » : propriétés d'Environment (fusionnées par Ambiance après ses propres réglages).
const PRESETS := {
	"bas": {
		"scale": 0.75, "fsr": true, "msaa": Viewport.MSAA_DISABLED, "fxaa": true,
		"shadow_size": 2048, "shadow_splits": 2, "soft_shadows": RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		"ssao_quality": RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, "detail": 0.5,
		"lod": 4.0, "shadow_distance": 24.0,
		"env": {"ssao_enabled": false, "ssil_enabled": false},
	},
	"moyen": {
		"scale": 1.0, "fsr": false, "msaa": Viewport.MSAA_2X, "fxaa": false,
		"shadow_size": 4096, "shadow_splits": 4, "soft_shadows": RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
		"ssao_quality": RenderingServer.ENV_SSAO_QUALITY_MEDIUM, "detail": 0.75,
		"lod": 2.0, "shadow_distance": 30.0,
		"env": {"ssao_enabled": true, "ssil_enabled": false},
	},
	"haut": {
		"scale": 1.0, "fsr": false, "msaa": Viewport.MSAA_4X, "fxaa": false,
		"shadow_size": 4096, "shadow_splits": 4, "soft_shadows": RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
		"ssao_quality": RenderingServer.ENV_SSAO_QUALITY_HIGH, "detail": 1.0,
		"lod": 1.0, "shadow_distance": 35.0,
		"env": {"ssao_enabled": true, "ssil_enabled": true},
	},
}

static var _level := ""
static var _automatic := false


## Le niveau en cours (calculé à la première demande).
static func level() -> String:
	if _level == "":
		_level = _initial_level()
	return _level


static func is_automatic() -> bool:
	level()
	return _automatic


static func preset() -> Dictionary:
	return PRESETS[level()]


## Densité des détails animés (herbe, feuilles) : 0,5 à 1.
static func detail_density() -> float:
	return float(preset()["detail"])


## Le niveau conseillé pour une carte graphique (pur). `device_type` : RenderingDevice.DeviceType (-1 : inconnu,
## par exemple avec le rendu OpenGL de secours).
static func auto_level(adapter: String, device_type: int) -> String:
	var name := adapter.to_lower()
	if name.contains("apple"):
		return "haut"  # puces Apple (M1 à M4) : carte intégrée mais puissante
	for soft: String in ["llvmpipe", "lavapipe", "swiftshader", "software", "microsoft basic"]:
		if name.contains(soft):
			return "bas"
	match device_type:
		RenderingDevice.DEVICE_TYPE_DISCRETE_GPU:
			return "haut"
		RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU, RenderingDevice.DEVICE_TYPE_CPU:
			return "bas"
	# type inconnu : on se fie au nom
	for weak: String in ["intel", "uhd", "iris", "radeon(tm) graphics", "radeon graphics", "vega", "mali", "adreno"]:
		if name.contains(weak):
			return "bas"
	for strong: String in ["geforce", "rtx", "gtx", "radeon rx", "rx 5", "rx 6", "rx 7", "arc a"]:
		if name.contains(strong):
			return "haut"
	return "moyen"


## Le niveau suivant (bas → moyen → haut → bas), pour la touche F9 (pur).
static func next_level(current: String) -> String:
	return LEVELS[(LEVELS.find(current) + 1) % LEVELS.size()]


## Change de niveau, le retient et l'applique tout de suite.
static func set_level(value: String, remember := true) -> void:
	if not LEVELS.has(value):
		return
	_level = value
	_automatic = false
	if remember:
		var cfg := ConfigFile.new()
		cfg.load(Controls.SETTINGS)
		cfg.set_value(SECTION, KEY, value)
		cfg.save(Controls.SETTINGS)
	Log.info("image", "Qualité de l'image : %s" % value)
	apply_all()


## Applique le niveau à la fenêtre, aux ombres et à toutes les ambiances.
static func apply_all() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	apply_viewport(tree.root)
	for n in tree.get_nodes_in_group("ambiance"):
		(n as Ambiance).refresh_quality()


static func apply_viewport(vp: Viewport) -> void:
	var p := preset()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if p["fsr"] else Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = float(p["scale"])
	vp.msaa_3d = p["msaa"]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if p["fxaa"] else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.mesh_lod_threshold = float(p["lod"])
	RenderingServer.directional_shadow_atlas_set_size(int(p["shadow_size"]), true)
	RenderingServer.directional_soft_shadow_filter_set_quality(p["soft_shadows"])
	RenderingServer.positional_soft_shadow_filter_set_quality(p["soft_shadows"])
	RenderingServer.environment_set_ssao_quality(p["ssao_quality"], true, 0.5, 2, 50.0, 300.0)


## Le soleil : nombre de découpes de l'ombre (plus de découpes = ombres nettes de près comme de loin).
static func apply_sun(sun: DirectionalLight3D) -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(preset()["shadow_splits"]) >= 4 \
		else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = float(preset()["shadow_distance"])


## Ligne du débogage (F3).
static func describe() -> String:
	var p := preset()
	return "%s%s · rendu ×%.2f%s" % [level(), " (auto)" if is_automatic() else "", float(p["scale"]), " FSR" if p["fsr"] else ""]


static func _initial_level() -> String:
	for a: String in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a.begins_with("--qualite="):
			var v := a.get_slice("=", 1)
			if LEVELS.has(v):
				return v
	if Controls._automated():
		return "haut"  # captures et tests : toujours l'image de référence
	var cfg := ConfigFile.new()
	cfg.load(Controls.SETTINGS)
	var saved := str(cfg.get_value(SECTION, KEY, "auto"))
	if LEVELS.has(saved):
		return saved
	_automatic = true
	var detected := auto_level(RenderingServer.get_video_adapter_name(), _device_type())
	Log.info("image", "Qualité choisie automatiquement : %s (%s)" % [detected, RenderingServer.get_video_adapter_name()])
	return detected


static func _device_type() -> int:
	if RenderingServer.get_rendering_device() == null:
		return -1  # rendu OpenGL de secours : type inconnu
	return RenderingServer.get_video_adapter_type()
