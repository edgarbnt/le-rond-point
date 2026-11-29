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
const MIN_HOUR := 7.0
const MAX_HOUR := 19.0
const HOURS_PER_SECOND := 1.5  ## vitesse maximale du passage de l'heure (en heures de jeu par seconde)
const SUN_BASE := Color("fff0da")

## Groupes de nœuds du village recolorés selon la saison.
const GROUP_GROUND := "ambiance_sol"
const GROUP_LEAVES := "ambiance_feuillage"
const GROUP_ACCENT := "ambiance_accent"
const GROUP_BRANCHES := "ambiance_branches"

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
var _sky: ProceduralSkyMaterial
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


## Hauteur du soleil en degrés : bas le matin et en fin d'après-midi, haut à midi.
static func sun_elevation(h: float) -> float:
	return 8.0 + 54.0 * sin(PI * clampf((h - 7.0) / 11.5, 0.0, 1.0))


## Direction du soleil (degrés autour de l'axe vertical) : de l'est le matin vers l'ouest le soir.
static func sun_azimuth(h: float) -> float:
	return 40.0 + (12.5 - h) * 18.0


func _init() -> void:
	name = "Ambiance"
	_data = load_data()


func _ready() -> void:
	add_to_group("ambiance")
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	_sky = ProceduralSkyMaterial.new()
	_sky.sun_angle_max = 8.0
	var sky := Sky.new()
	sky.sky_material = _sky
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED  # le ciel ne doit pas délaver la matière peinte
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	environment.fog_enabled = true
	environment.fog_density = 0.006
	var we := WorldEnvironment.new()
	we.environment = environment
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 35.0
	add_child(sun)
	if season.is_empty():
		set_season(str(_data.get("saison_par_defaut", "")))
	_apply_light()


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
	target_hour = clampf(h, MIN_HOUR, MAX_HOUR)
	if not smooth:
		hour = target_hour
		if is_inside_tree():
			_apply_light()


func _process(delta: float) -> void:
	if is_equal_approx(hour, target_hour):
		return
	var step := (target_hour - hour) * (1.0 - exp(-2.5 * delta))
	var max_step := HOURS_PER_SECOND * delta
	hour += clampf(step, -max_step, max_step)
	if absf(target_hour - hour) < 0.002:
		hour = target_hour
	_apply_light()


## Teinte du moment de la journée : interpolée entre matin, midi et fin d'après-midi.
func moment_tint(h: float) -> Color:
	var moments: Array = _data.get("moments", [])
	if moments.is_empty():
		return Color.WHITE
	var tints := []
	for m: Dictionary in moments:
		tints.append(Color.WHITE.lerp(Color(m["teinte"]), float(m["force"])))
	if h <= float(moments[0]["heure"]):
		return tints[0]
	for i in moments.size() - 1:
		var a: float = moments[i]["heure"]
		var b: float = moments[i + 1]["heure"]
		if h <= b:
			return (tints[i] as Color).lerp(tints[i + 1], (h - a) / (b - a))
	return tints[tints.size() - 1]


func _apply_light() -> void:
	if sun == null or season.is_empty():
		return
	var tint := moment_tint(hour)
	var overcast: bool = season.get("couvert", false)
	sun.rotation_degrees = Vector3(-sun_elevation(hour), sun_azimuth(hour), 0)
	# plus le soleil est bas, plus il est chaud et doux
	var height := clampf(sun_elevation(hour) / 62.0, 0.0, 1.0)
	sun.light_color = SUN_BASE * tint * tint
	sun.light_energy = (0.6 + 0.1 * height) * (0.55 if overcast else 1.0)
	sun.shadow_opacity = 0.55 if overcast else 1.0
	var top := Color(season["ciel_haut"]) * tint
	var horizon := Color(season["ciel_horizon"]) * tint
	_sky.sky_top_color = top
	_sky.sky_horizon_color = horizon
	_sky.ground_horizon_color = horizon
	_sky.ground_bottom_color = Color(season["sol"]) * tint
	_sky.sun_angle_max = 0.0 if overcast else 8.0  # pas de disque de soleil par temps couvert
	environment.ambient_light_color = Color("fff6e8") * tint
	environment.ambient_light_energy = 0.4 if overcast else 0.32
	environment.fog_light_color = horizon
	environment.fog_density = (0.008 if overcast else 0.006) + extra_fog


## Recolore le village selon la saison (les matériaux peints sont partagés par couleur).
func _apply_season_colors() -> void:
	var tree := get_tree()
	var ground := Color(season["sol"])
	for n in tree.get_nodes_in_group(GROUP_GROUND):
		(n as MeshInstance3D).material_override = Painted.material(ground)
	var leaves := Color(season["feuillage"])
	var bare: bool = season.get("arbres_nus", false)
	for n in tree.get_nodes_in_group(GROUP_LEAVES):
		var mi := n as MeshInstance3D
		var shade: float = mi.get_meta("nuance", 0.0)  # petites variations d'un arbre à l'autre
		mi.material_override = Painted.material(leaves.lightened(shade) if shade > 0.0 else leaves.darkened(-shade))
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
