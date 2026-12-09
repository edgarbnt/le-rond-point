class_name LittleScene
extends RefCounted
## Une petite scène (ticket #332, docs/systemes/12-personnages-vivants.md) : 1,5 à 3 secondes où deux personnages
## jouent un geste qui compte (donner, glisser dans la boîte, tamponner). Pur calcul, à partir de
## data/scenes/<id>.json : à l'instant t, l'étape en cours, la pose de chaque rôle (et son poids) et où est l'objet.
## Le moteur (LittleScenes) l'applique aux corps ; tout le déroulé ne dépend que de t, donc il est le même chez tous
## les joueurs qui l'ont lancé au même moment.

const DIR := "res://data/scenes/"
const BLEND := 0.18  ## secondes pour passer d'une pose à la suivante
const FADE_IN := 0.2  ## la scène prend le corps en douceur…
const FADE_OUT := 0.35  ## … et le rend en douceur
## Les champs d'une pose (comme une occupation, ticket #298) : bras [avant, écart], coudes, buste, tête, genoux.
const FIELDS := ["bras_d", "bras_g", "coude_d", "coude_g", "buste", "tour", "tete", "tete_y", "genoux", "agite"]

static var _cache := {}

var id := ""
var data := {}
var steps: Array = []  ## [{nom, duree, debut, poses, objet, …}]
var total := 0.0


static func load_scene(scene_id: String) -> LittleScene:
	if not _cache.has(scene_id):
		var f := FileAccess.open(DIR + scene_id + ".json", FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		if not parsed is Dictionary:
			Log.error("personnages", "Petite scène illisible : %s" % scene_id)
			return null
		_cache[scene_id] = parsed
	var s := LittleScene.new()
	s.id = scene_id
	s.data = _cache[scene_id]
	var at := 0.0
	for e: Dictionary in s.data.get("etapes", []):
		var step := e.duplicate()
		step["debut"] = at
		at += float(e.get("duree", 0.5))
		s.steps.append(step)
	s.total = at
	return s


## Toutes les scènes de data/scenes/ (pour les tests).
static func all_ids() -> Array:
	var ids := []
	for f in DirAccess.get_files_at(DIR):
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	ids.sort()
	return ids


func roles() -> Array:
	return (data.get("roles", {}) as Dictionary).keys()


## L'index de l'étape à l'instant t (la dernière au-delà de la fin).
func step_index(t: float) -> int:
	for i in steps.size():
		if t < float(steps[i]["debut"]) + float(steps[i]["duree"]):
			return i
	return steps.size() - 1


func step_at(t: float) -> Dictionary:
	return steps[step_index(t)] if not steps.is_empty() else {}


## Où on en est dans l'étape (0 au début, 1 à la fin).
func step_progress(t: float) -> float:
	var s := step_at(t)
	return clampf((t - float(s.get("debut", 0.0))) / maxf(float(s.get("duree", 1.0)), 0.001), 0.0, 1.0)


## La pose nommée d'un rôle ({} : aucune, le corps fait ce qu'il faisait).
func pose_named(pose_name: String) -> Dictionary:
	return (data.get("poses", {}) as Dictionary).get(pose_name, {})


func _pose_of(step: Dictionary, role: String) -> Dictionary:
	return pose_named(str((step.get("poses", {}) as Dictionary).get(role, "")))


## La pose d'un rôle à l'instant t, fondue avec celle de l'étape d'avant : {champ: [valeur, part]}, la valeur étant un
## float ou un Vector2 (bras), la part (0..1) ce qu'elle prend au corps : un champ qui n'est que dans l'une des deux
## poses arrive ou s'efface en douceur au lieu de sauter.
func pose_at(role: String, t: float) -> Dictionary:
	var i := step_index(t)
	var now := _pose_of(steps[i], role)
	var before := _pose_of(steps[i - 1], role) if i > 0 else {}
	var k := smoothstep(0.0, minf(BLEND, float(steps[i]["duree"])), t - float(steps[i]["debut"])) if i > 0 else 1.0
	var out := {}
	for f: String in FIELDS:
		var in_now := now.has(f)
		var in_before := before.has(f)
		if in_now and in_before:
			out[f] = [lerp(_value(before, f), _value(now, f), k), 1.0]
		elif in_now:
			out[f] = [_value(now, f), k]
		elif in_before and k < 1.0:
			out[f] = [_value(before, f), 1.0 - k]
	return out


static func _value(pose: Dictionary, f: String) -> Variant:
	var v: Variant = pose.get(f, 0.0)
	if v is Array:
		return Vector2(float(v[0]), float(v[1]))
	return float(v)


## Le poids de la scène sur les corps à l'instant t : elle les prend en douceur et les rend en douceur (0 hors scène).
## (Ce qui change d'une étape à l'autre se fond champ par champ, voir pose_at.)
func weight_at(t: float) -> float:
	if t < 0.0 or t > total:
		return 0.0
	return smoothstep(0.0, FADE_IN, t) * (1.0 - smoothstep(total - FADE_OUT, total, t))


## Qui tient l'objet à l'instant t : {de: {role, main}, a: {role, main}, k: 0..1} (de == a : il ne bouge pas).
## Un « role » peut être un lieu de la scène (« fente » : la boîte aux lettres). {} : pas d'objet dans cette scène.
func holder_at(t: float) -> Dictionary:
	var s := step_at(t)
	var o: Variant = s.get("objet", null)
	if o == null:
		return {}
	if o is Dictionary:
		var spot := _spot(o)
		return {"de": spot, "a": spot, "k": 1.0}
	var from := _spot(o[0])
	var to := _spot(o[1])
	var k := step_progress(t)
	return {"de": from, "a": to, "k": k * k * (3.0 - 2.0 * k)}


static func _spot(v: Variant) -> Dictionary:
	if v is Dictionary:
		return {"role": str(v.get("role", "")), "main": str(v.get("main", "droite"))}
	return {"role": str(v), "main": "droite"}


## La taille de l'objet à l'instant t (il se range en douceur à la fin : sous le bras, dans la fente).
func object_scale(t: float) -> float:
	var hide := float(data.get("objet_range", 0.0))  # secondes avant la fin où il se range
	if hide <= 0.0:
		return 1.0
	return 1.0 - smoothstep(total - hide, total, t)


## Les étapes fragiles (partir ou tomber les interrompt) : l'objet passe de main en main.
func fragile_at(t: float) -> bool:
	return bool(step_at(t).get("fragile", false))


## Les choses qui arrivent entre t0 (exclu) et t1 (inclus) : le début d'une étape avec son son, ses visages, son geste.
func events_between(t0: float, t1: float) -> Array:
	var out := []
	for s: Dictionary in steps:
		var at := float(s["debut"])
		if at > t0 and at <= t1 or (t0 < 0.0 and at == 0.0 and t1 >= 0.0):
			out.append(s)
	return out


## La sortie quand la scène est interrompue (« tombe », « avale », « aucune »).
func interruption() -> Dictionary:
	return data.get("interruption", {"sortie": "aucune"})
