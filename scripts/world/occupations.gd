class_name Occupations
extends RefCounted
## Les occupations des habitants (ticket #298, docs/systemes/12-personnages-vivants.md) : ce que chacun fait de ses
## mains quand il ne marche pas. Les activités (data/occupations.json) : un objet en main, une boucle de poses
## (« cles ») jouée en douceur, des sons. Qui fait quoi et quand : « occupations » de data/habitants.json.
## Pur calcul (testé) ; le joueur des poses et de l'objet est `OccupationPlayer`.

const PATH := "res://data/occupations.json"
## Les champs d'une pose : bras [vers l'avant (négatif : levé devant), écarté du corps], coudes (négatif : plié vers
## l'avant), buste (positif : penché en avant), tour (le buste tourne), tete (positif : baissée), tete_y, genoux,
## incline (l'objet bascule vers l'avant : l'arrosoir verse).
const ARM_FIELDS := ["bras_d", "bras_g"]
const FLOAT_FIELDS := ["coude_d", "coude_g", "buste", "tour", "tete", "tete_y", "genoux", "incline"]

static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			Log.warn("personnages", "Occupations introuvables : %s" % PATH)
			return {"activites": {}}
		_data = JSON.parse_string(f.get_as_text())
	return _data


static func activity(activity_name: String) -> Dictionary:
	return (data()["activites"] as Dictionary).get(activity_name, {})


static func names() -> Array:
	return (data()["activites"] as Dictionary).keys()


## Ce que fait cet habitant à cette heure de la journée (« heure » de `Schedules.full_day` : après minuit, + 24).
## "" : rien (il marche, il dort).
static func for_hour(h: Dictionary, weekday: String, hour: float) -> String:
	var list: Array = h.get("occupations", [])
	if Schedules.WEEKEND.has(weekday) and h.has("occupations_week_end"):
		list = h["occupations_week_end"]
	var day_hour := float(Schedules.full_day(h, weekday, hour)["heure"])
	var found := ""
	for o: Dictionary in list:
		if day_hour >= float(o.get("de", 0.0)):
			found = str(o.get("faire", ""))
	return found


## La pose de l'activité à l'instant t (en boucle sur sa « duree ») : chaque champ passe en douceur d'une clé à
## la suivante. Les bras : Vector2(vers l'avant, écarté).
static func pose(activity_name: String, t: float) -> Dictionary:
	var a := activity(activity_name)
	var keys: Array = a.get("cles", [])
	if keys.is_empty():
		return {}
	var d := maxf(float(a.get("duree", 1.0)), 0.01)
	var u := fposmod(t, d)
	var i := 0
	for k in keys.size():
		if float(keys[k].get("t", 0.0)) <= u:
			i = k
	var from: Dictionary = keys[i]
	var to: Dictionary = keys[(i + 1) % keys.size()]
	var t0 := float(from.get("t", 0.0))
	var t1 := float(to.get("t", 0.0)) if i + 1 < keys.size() else d
	var k := smoothstep(0.0, 1.0, (u - t0) / maxf(t1 - t0, 0.001))
	var out := {}
	for f: String in ARM_FIELDS:
		if from.has(f):
			out[f] = _v(from[f]).lerp(_v(to.get(f, from[f])), k)
	for f: String in FLOAT_FIELDS:
		if from.has(f) or to.has(f):
			out[f] = lerpf(float(from.get(f, 0.0)), float(to.get(f, 0.0)), k)
	return out


## Les sons de la boucle franchis entre t - delta et t : [[son, volume], …].
static func sounds_between(activity_name: String, t: float, delta: float) -> Array:
	var a := activity(activity_name)
	var d := maxf(float(a.get("duree", 1.0)), 0.01)
	var out := []
	if delta <= 0.0:
		return out
	for key: Dictionary in a.get("cles", []):
		if not key.has("son"):
			continue
		var at := float(key.get("t", 0.0))
		var before := fposmod(t - delta, d)
		var now := fposmod(t, d)
		var crossed := (before < at and at <= now) if before <= now else (at > before or at <= now)
		if crossed:
			out.append([str(key["son"]), float(a.get("volume", -14.0))])
	return out


static func _v(a: Variant) -> Vector2:
	var arr: Array = a
	return Vector2(float(arr[0]), float(arr[1]))


static func euler(a: Variant) -> Vector3:
	var arr: Array = a if a is Array else [0, 0, 0]
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
