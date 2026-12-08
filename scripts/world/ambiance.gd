class_name Ambiance
extends Node
## Lumière selon l'heure et couleurs selon la saison (décision DA « saisons + heure du jour »).
## Règle le soleil (angle, couleur, intensité), la lumière ambiante, le ciel et le brouillard,
## et recolore le village : sol, feuillages, fleurs, arbres nus (groupes posés par Village).
## Données : data/ambiances.json (planche de DA, section 5).
##
##   ambiance.set_season("travaux")   ou un nom de saison : set_season("automne")
##   ambiance.set_hour(16.75)         passage en douceur ; set_hour(h, false) pour sauter
##
## Pour l'instant chaque ordinateur règle sa propre ambiance ; l'horloge de partie (P6) la pilotera depuis l'hôte.

const DATA_PATH := "res://data/ambiances.json"
const SUNRISE := 6.5  ## lever et coucher du soleil (ticket #199) ; la nuit, la lune éclaire (bleutée, jamais noir)
const SUNSET := 20.0
const MOON_COLOR := Color("8ea2f0")
const GROUP_NIGHT_LIGHT := "ambiance_lumiere_nuit"  ## OmniLight3D des lampadaires (allumés la nuit)
const LAMP_GLOW := Color("ffe6a3")  ## la lanterne des lampadaires (village.gd)
const HOURS_PER_SECOND := 1.5  ## vitesse maximale du passage de l'heure (en heures de jeu par seconde)
const SUN_BASE := Color("fff3e2")
const SUN_PEAK := 55.0  ## la hauteur du soleil à midi (degrés)
const CLOUD_COVER := 0.36  ## beau temps : des nuages de traîne, le bleu domine (ticket #319, la maquette)
const SKY_DEPTH := 2.2  ## la saturation rendue au haut du ciel (voir `_deepen`)
const SKY_TINT := 0.35  ## la part de la teinte du moment dans le haut du ciel : il reste bleu, l'horizon se dore

## Groupes de nœuds du village recolorés selon la saison.
const GROUP_GROUND := "ambiance_sol"
const GROUP_LEAVES := "ambiance_feuillage"
const GROUP_ACCENT := "ambiance_accent"
const GROUP_BRANCHES := "ambiance_branches"
const GROUP_COUNTRY := "ambiance_campagne"  ## la campagne autour du village (Countryside, ticket #318) : set_season

var hour := 12.5  ## heure affichée (suit target_hour en douceur)
var target_hour := 12.5
var season: Dictionary = {}
var environment: Environment
var extra_fog := 0.0:  ## brouillard en plus (la cinématique d'ouverture, ticket #77)
	set(v):
		if environment != null:
			environment.fog_density += v - extra_fog
		extra_fog = v
var sun: DirectionalLight3D
var _sky: ShaderMaterial  ## le ciel peint (assets/shaders/ciel.gdshader, ticket #251)
var sun_gain := 1.0  ## multiplie l'énergie du soleil (réglage du rendu)
var ambient_gain := 1.0  ## multiplie la lumière ambiante
var _data: Dictionary = {}


static func load_data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
	if not parsed is Dictionary:
		Log.error("ambiance", "Fichier illisible : " + DATA_PATH)
		return {}
	return parsed


## Lit « 16:45 », « 16h45 » ou « 16.75 » ; renvoie -1 si illisible.
static func parse_hour(text: String) -> float:
	var t := text.strip_edges().replace("h", ":")
	if t.contains(":"):
		var parts := t.split(":")
		if parts[0].is_valid_int() and (parts[1] == "" or parts[1].is_valid_int()):
			return int(parts[0]) + (int(parts[1]) if parts[1] != "" else 0) / 60.0
		return -1.0
	return float(t) if t.is_valid_float() else -1.0


static func format_hour(h: float) -> String:
	var minutes := int(round(h * 60.0))
	return "%dh%02d" % [minutes / 60, minutes % 60]


## Hauteur du soleil en degrés : bas le matin et en fin d'après-midi, haut à midi (0 avant le lever, après le coucher).
## Le Nord : jamais très haut (55° à midi) et vite rasant l'après-midi (31° à 16h45, la lumière de référence de la
## maquette, ticket #319 : ombres longues ; venu de la gauche, il prend la mairie de biais).
static func sun_elevation(h: float) -> float:
	return SUN_PEAK * pow(sin(PI * clampf((h - SUNRISE) / (SUNSET - SUNRISE), 0.0, 1.0)), 1.5)


## Direction du soleil (degrés autour de l'axe vertical) : de l'est le matin vers l'ouest le soir.
static func sun_azimuth(h: float) -> float:
	return 40.0 + (12.5 - clampf(h, SUNRISE, SUNSET)) * 18.0  # 16h45 : de face et de la gauche, comme la maquette


## La part de jour (pur, 0 la nuit, 1 le jour) : une transition douce d'une heure autour du lever et du coucher.
static func daylight(h: float) -> float:
	var x := fposmod(h, 24.0)
	return smoothstep(SUNRISE - 0.5, SUNRISE + 0.75, x) * (1.0 - smoothstep(SUNSET - 1.0, SUNSET + 0.5, x))


func _init() -> void:
	name = "Ambiance"
	_data = load_data()


func _ready() -> void:
	add_to_group("ambiance")
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://assets/shaders/ciel.gdshader")
	_sky.set_shader_parameter("clouds", _cloud_texture())
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = _sky
	environment.sky = sky
	# l'étalonnage de la maquette (ticket #318, docs/systemes/13-nouvelle-image.md) : le ciel éclaire les ombres
	# (bleutées, le soleil reste chaud), un peu de reflet sur les vitres et l'ardoise, tonemapping filmique
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = SKY_AMBIENT
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.fog_enabled = true
	environment.fog_density = 0.002
	environment.fog_sky_affect = 0.5  # le ciel garde ses couleurs et ses nuages
	_configure_render()
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 35.0
	sun.light_angular_distance = 1.2  # pénombre douce (rendu complet)
	Quality.apply_sun(sun)
	add_child(sun)
	if season.is_empty():
		set_season(str(_data.get("saison_par_defaut", "")))
	_apply_light()


## Les effets du rendu complet (ticket #249), choisis sur captures comparées : ombre de contact (SSAO), lumière
## rebondie (SSIL), halo doux (glow), couleurs un peu plus franches. Sans effet si le jeu retombe sur le rendu OpenGL.
## Les réglages de qualité (ticket #250) en coupent une partie (`Quality.PRESETS`).
const RENDER := {
	"ssao_enabled": true, "ssao_intensity": 2.0, "ssao_radius": 1.5,
	"ssil_enabled": true, "ssil_intensity": 1.2,
	"glow_enabled": true, "glow_intensity": 0.5, "glow_bloom": 0.05,
	"adjustment_enabled": true, "adjustment_saturation": 1.1, "adjustment_contrast": 1.1,
	"tonemap_mode": Environment.TONE_MAPPER_AGX, "tonemap_exposure": 1.0, "tonemap_white": 6.0,
}
const SKY_AMBIENT := 0.55  ## la part du ciel dans la lumière ambiante (le reste : la couleur du moment)
const SUN_GAIN := 2.8  ## le soleil franc de la maquette (ticket #318) : ombres nettes, volumes lisibles
const AMBIENT_GAIN := 0.45  ## (ticket #319 : des ombres plus franches, la lumière de la maquette)


## Applique RENDER, puis, pour régler l'image à l'œil, les clés de la variable d'environnement AMB_TEST
## (JSON : propriétés d'Environment, plus « gain_soleil » et « gain_ambiant »).
func _configure_render() -> void:
	sun_gain = SUN_GAIN
	ambient_gain = AMBIENT_GAIN
	var test: Variant = JSON.parse_string(OS.get_environment("AMB_TEST")) if OS.get_environment("AMB_TEST") != "" else {}
	var settings := RENDER.duplicate()
	settings.merge(Quality.preset()["env"], true)  # le niveau de qualité coupe une partie des effets (ticket #250)
	if test is Dictionary and not (test as Dictionary).is_empty():
		settings.merge(test, true)
		Log.info("ambiance", "Réglage à l'œil (AMB_TEST) : %s" % JSON.stringify(test))
	for k: String in settings:
		if k == "gain_soleil":
			sun_gain = float(settings[k])
		elif k == "gain_ambiant":
			ambient_gain = float(settings[k])
		else:
			environment.set(k, settings[k])


## Le niveau de qualité a changé (touche F9, options) : on réapplique les effets.
func refresh_quality() -> void:
	if environment == null:
		return
	_configure_render()
	if sun != null:
		Quality.apply_sun(sun)
	_apply_light()


## La texture des nuages : un bruit doux raccordable, calculé une fois (pas de génération en tâche de fond : les
## captures doivent voir les nuages dès la première image).
static func _cloud_texture() -> ImageTexture:
	var noise := FastNoiseLite.new()
	noise.seed = 3
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.45
	var img := noise.get_seamless_image(256, 256)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func season_ids() -> Array:
	var ids := []
	for s: Dictionary in _data.get("saisons", []):
		ids.append(s["id"])
	return ids


## Trouve une ambiance par identifiant (« travaux ») ou par nom de saison (« automne »).
func find_season(key: String) -> Dictionary:
	var k := key.to_lower()
	for s: Dictionary in _data.get("saisons", []):
		if s["id"] == k:
			return s
	for s: Dictionary in _data.get("saisons", []):
		if str(s["saison"]).to_lower() == k:
			return s
	return {}


func set_season(key: String) -> void:
	var s := find_season(key)
	if s.is_empty():
		Log.warn("ambiance", "Saison inconnue : « %s », on garde « %s »" % [key, season.get("id", "?")])
		if not season.is_empty():
			return
		s = (_data.get("saisons", [{}]) as Array)[0]
	season = s
	Log.info("ambiance", "Saison : %s (%s)" % [s.get("nom", "?"), s.get("date", "?")])
	if is_inside_tree():
		_apply_season_colors()
		_apply_light()


func next_season() -> void:
	var ids := season_ids()
	set_season(ids[(ids.find(season.get("id", "")) + 1) % ids.size()])


## smooth = true : l'heure glisse vers la cible (jamais de saut de lumière en jeu).
func set_hour(h: float, smooth := true) -> void:
	target_hour = fposmod(h, 24.0)
	if not smooth:
		hour = target_hour
		if is_inside_tree():
			_apply_light()


func _process(delta: float) -> void:
	if is_equal_approx(hour, target_hour):
		return
	var gap := wrapf(target_hour - hour, -12.0, 12.0)  # minuit : 23h59 → 0h00 sans repartir en arrière
	var step := gap * (1.0 - exp(-2.5 * delta))
	var max_step := HOURS_PER_SECOND * delta
	hour = fposmod(hour + clampf(step, -max_step, max_step), 24.0)
	if absf(wrapf(target_hour - hour, -12.0, 12.0)) < 0.002:
		hour = target_hour
	_apply_light()


## Teinte du moment de la journée : interpolée entre les moments (nuit, aube, matin, midi, fin d'après-midi, crépuscule).
func moment_tint(h: float) -> Color:
	return _moment(h)["teinte"]


## Clarté du moment (1 le jour, moins la nuit) : ciel et lumière ambiante.
func moment_clarity(h: float) -> float:
	return _moment(h)["clarte"]


func _moment(h: float) -> Dictionary:
	var moments: Array = _data.get("moments", [])
	if moments.is_empty():
		return {"teinte": Color.WHITE, "clarte": 1.0, "saturation": 1.0}
	var pts := []
	for m: Dictionary in moments:
		pts.append({"h": float(m["heure"]), "teinte": Color.WHITE.lerp(Color(m["teinte"]), float(m["force"])),
			"clarte": float(m.get("clarte", 1.0)), "saturation": float(m.get("saturation", 1.0))})
	var x := fposmod(h, 24.0)
	var first: Dictionary = pts[0]
	var last: Dictionary = pts[pts.size() - 1]
	pts.push_front({"h": last["h"] - 24.0, "teinte": last["teinte"], "clarte": last["clarte"], "saturation": last["saturation"]})  # le cycle se referme
	pts.append({"h": first["h"] + 24.0, "teinte": first["teinte"], "clarte": first["clarte"], "saturation": first["saturation"]})
	for i in pts.size() - 1:
		var a: Dictionary = pts[i]
		var b: Dictionary = pts[i + 1]
		if x <= float(b["h"]):
			var t := (x - float(a["h"])) / maxf(float(b["h"]) - float(a["h"]), 0.001)
			return {"teinte": (a["teinte"] as Color).lerp(b["teinte"], t), "clarte": lerpf(a["clarte"], b["clarte"], t),
				"saturation": lerpf(a["saturation"], b["saturation"], t)}
	return last


func _apply_light() -> void:
	if sun == null or season.is_empty():
		return
	var m := _moment(hour)
	var tint: Color = m["teinte"]
	var clarity: float = m["clarte"]
	var day := daylight(hour)
	var overcast: bool = season.get("couvert", false)
	# le jour, le soleil ; la nuit, la lune (haute, au sud) ; l'éclairage s'efface au moment où l'un remplace l'autre
	var fade := absf(day - 0.5) * 2.0
	if day >= 0.5:
		sun.rotation_degrees = Vector3(-maxf(sun_elevation(hour), 8.0), sun_azimuth(hour), 0)
		var height := clampf(sun_elevation(hour) / SUN_PEAK, 0.0, 1.0)  # plus le soleil est bas, plus il est chaud et doux
		sun.light_color = SUN_BASE * tint
		sun.light_energy = (0.6 + 0.1 * height) * (0.55 if overcast else 1.0) * fade * sun_gain
	else:
		sun.rotation_degrees = Vector3(-38.0, 160.0, 0)
		sun.light_color = MOON_COLOR
		sun.light_energy = 0.2 * fade
	sun.shadow_opacity = (0.55 if overcast else 1.0) * (1.0 if day >= 0.5 else 0.6)
	var top := _deepen(Color(season["ciel_haut"])) * Color.WHITE.lerp(tint, SKY_TINT) * clarity
	var horizon := Color(season["ciel_horizon"]) * tint * clarity
	_sky.set_shader_parameter("top_color", top)
	_sky.set_shader_parameter("horizon_color", horizon)
	_sky.set_shader_parameter("ground_color", Color(season["sol"]) * tint * clarity)
	_sky.set_shader_parameter("sun_visible", 0.0 if overcast else clampf((day - 0.5) * 2.0, 0.0, 1.0))
	_sky.set_shader_parameter("sun_color", (SUN_BASE * tint).lightened(0.2))
	_sky.set_shader_parameter("night", 1.0 - day)
	# les nuages : blancs le jour, dorés le soir, gris-bleu la nuit ; nombreux et plus sombres par temps couvert
	_sky.set_shader_parameter("cloud_cover", 0.72 if overcast else CLOUD_COVER)
	_sky.set_shader_parameter("cloud_color", (Color(1, 0.99, 0.97) * tint * clarity).lerp(horizon, 0.15 if not overcast else 0.4))
	_sky.set_shader_parameter("cloud_shade", (horizon * Color(0.82, 0.84, 0.9)).darkened(0.08 if not overcast else 0.2))
	environment.adjustment_saturation = float(RENDER["adjustment_saturation"]) * float(m.get("saturation", 1.0))
	environment.ambient_light_color = Color("f4f1ea") * tint
	# la nuit, une lumière ambiante bleutée, assez forte : on doit toujours voir et jouer
	environment.ambient_light_energy = (0.4 if overcast else 0.32) * lerpf(0.85, 1.0, day) * ambient_gain
	_apply_night(1.0 - day)
	environment.fog_light_color = horizon
	# (beau temps : l'air clair de la maquette, la campagne nette jusqu'aux peupliers ; couvert : la brume du Nord)
	environment.fog_density = (0.006 if overcast else 0.002) + extra_fog
	environment.fog_sky_affect = 0.5 if overcast else 0.25


## La tonalité AgX délave les couleurs claires : le bleu pâle de la planche sortait gris. On le donne plus franc et un
## peu plus sombre au ciel, pour qu'il ressorte bleu pâle à l'écran (ticket #319, à côté de la maquette).
static func _deepen(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(c.s * SKY_DEPTH, 1.0), c.v * 0.86)


## Lampadaires et fenêtres : allumés la nuit (ticket #199). Les matériaux peints sont partagés par couleur : la vitre
## et la lanterne s'éclairent partout d'un coup.
func _apply_night(night: float) -> void:
	var lit := night > 0.05
	for c: Color in [Palette.WINDOW, LAMP_GLOW]:
		var mat := Painted.material(c)
		mat.emission_enabled = lit
		mat.emission = Color("ffc864") if c == Palette.WINDOW else LAMP_GLOW
		mat.emission_energy_multiplier = night * (0.9 if c == Palette.WINDOW else 0.7)
	Matters.set_night(night)  # (les vitres en matière « verre », ticket #318)
	if not is_inside_tree():
		return
	for n in get_tree().get_nodes_in_group(GROUP_NIGHT_LIGHT):
		var l := n as Light3D
		l.visible = lit
		l.light_energy = night * float(l.get_meta("energie", 1.0))


## La nuit (pur pour les autres systèmes) : vrai entre le coucher et le lever du soleil.
static func is_night(h: float) -> bool:
	return daylight(h) < 0.5


## Recolore le village selon la saison (les matériaux peints sont partagés par couleur).
func _apply_season_colors() -> void:
	var tree := get_tree()
	var ground := Color(season["sol"])
	for n in tree.get_nodes_in_group(GROUP_GROUND):
		(n as MeshInstance3D).material_override = Painted.material(ground)
	for n in tree.get_nodes_in_group(Grass.GROUP_GRASS):
		(n as Grass).set_colors(ground)
	for n in tree.get_nodes_in_group(GROUP_COUNTRY):
		n.call("set_season", season)
	var leaves := Color(season["feuillage"])
	var bare: bool = season.get("arbres_nus", false)
	for n in tree.get_nodes_in_group(GROUP_LEAVES):
		var mi := n as MeshInstance3D
		var shade: float = mi.get_meta("nuance", 0.0)  # petites variations d'un arbre à l'autre
		mi.material_override = Painted.foliage(leaves.lightened(shade) if shade > 0.0 else leaves.darkened(-shade))  # au vent (#251)
		mi.visible = not bare
	for n in tree.get_nodes_in_group(GROUP_BRANCHES):
		(n as Node3D).visible = bare
	var accent: Variant = season.get("accent")
	for n in tree.get_nodes_in_group(GROUP_ACCENT):
		var mi := n as MeshInstance3D
		mi.visible = accent != null and not bare
		if accent != null:
			mi.material_override = Painted.material(Color(accent))


func describe() -> String:
	return "%s · %s" % [season.get("nom", "?"), format_hour(hour)]
