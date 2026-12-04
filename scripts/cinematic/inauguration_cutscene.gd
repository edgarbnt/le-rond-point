class_name InaugurationCutscene
extends RefCounted
## L'inauguration mise en scène (ticket #291) : `data/cinematiques/inauguration.json` complété d'après la partie
## (params {avis: {habitant: « pour » | « neutre » | « contre »}, roles: [rôles présents]}). Pur : les mêmes
## paramètres donnent la même cinématique sur tous les ordinateurs.
## - La foule : chaque habitant qui n'est pas contre, des deux côtés de la route, en rangs, tourné vers le ruban
##   (« @foule » dans les évènements) ; les pour devant, les indécis derrière.
## - Les boudeurs : les habitants contre, au fond, de dos, l'air fâché (« @boudeurs » ; « @boudeur » : le premier) ;
##   un plan « si »: "boudeurs" n'est gardé que s'il y en a.
## - Les rôles absents de la partie sont retirés (« @officiels » : ceux qui restent ; le maire reste toujours).

const ID := "inauguration"
const ROLES := ["maire", "adjoint", "secretaire", "agent"]
const RIBBON := Vector2(7.0, 6.0)  ## où regarde la foule
const WEST_X := [5.0, 4.4, 3.8]  ## les rangs du côté ouest (du plus près au plus loin de la route)
const EAST_X := [9.0, 9.6, 10.2]
const FIRST_Z := 6.9
const ROW_STEP := 0.7
const SULK := Vector2(10.9, 10.3)  ## le coin des boudeurs, au fond
const SULK_STEP := Vector2(0.65, 0.25)


static func build(params: Dictionary) -> Dictionary:
	var data := CutsceneData.read(ID).duplicate(true)
	if data.is_empty():
		return {}
	var opinions: Dictionary = params.get("avis", {})
	var present: Array = params.get("roles", ROLES)
	var officials: Array = ROLES.filter(func(r: String) -> bool: return r == "maire" or present.has(r))
	var actors: Array = (data["acteurs"] as Array).filter(func(a: Dictionary) -> bool:
		return not ROLES.has(a.get("role", "")) or officials.has(a["role"]))
	var crowd := crowd_of(opinions)
	var sulkers := sulkers_of(opinions)
	for i in crowd.size():
		actors.append(_person(crowd[i], _crowd_spot(i), "content"))
	for i in sulkers.size():
		var at := SULK + SULK_STEP * i
		var a := _person(sulkers[i], Vector3(at.x, 0, at.y), "enerve")
		a["angle"] = 2.2  # de dos : il regarde ailleurs (vers l'est)
		actors.append(a)
	data["acteurs"] = actors
	var known := {}
	for a: Dictionary in actors:
		known[str(a["id"])] = true
	var groups := {"@foule": crowd, "@boudeurs": sulkers, "@officiels": officials}
	var first := str(sulkers[0]) if not sulkers.is_empty() else ""
	var plans: Array = []
	for s: Dictionary in data.get("plans", []):
		if str(s.get("si", "")) == "boudeurs" and sulkers.is_empty():
			continue
		var shot: Dictionary = _fill(s, groups, first)
		shot.erase("si")
		shot["evenements"] = (shot["evenements"] as Array).filter(func(e: Dictionary) -> bool:
			return _keeps(e, known))
		plans.append(shot)
	data["plans"] = plans
	return data


## Les habitants de la foule (pas contre), les pour d'abord, dans l'ordre de data/habitants.json.
static func crowd_of(opinions: Dictionary) -> Array:
	var keen := []
	var unsure := []
	for h: Dictionary in Residents.all():
		var id := str(h["id"])
		match str(opinions.get(id, "neutre")):
			"pour":
				keen.append(id)
			"contre":
				pass
			_:
				unsure.append(id)
	return keen + unsure


static func sulkers_of(opinions: Dictionary) -> Array:
	var out := []
	for h: Dictionary in Residents.all():
		if str(opinions.get(str(h["id"]), "")) == "contre":
			out.append(str(h["id"]))
	return out


## La place du i-ème de la foule : un côté puis l'autre, rang par rang (du plus près de la route au plus loin).
static func _crowd_spot(i: int) -> Vector3:
	var side: Array = WEST_X if i % 2 == 0 else EAST_X
	var k := i / 2
	var x: float = side[k % side.size()]
	var z := FIRST_Z + ROW_STEP * (k / side.size()) + (0.2 if k % 2 == 1 else 0.0)
	return Vector3(x, 0, z)


static func _person(resident: String, at: Vector3, face: String) -> Dictionary:
	var angle := atan2(RIBBON.x - at.x, RIBBON.y - at.z)  # (un personnage regarde vers +z)
	return {"id": resident, "type": "personne", "pnj": str(Residents.by_id(resident).get("pnj", resident)),
		"position": [at.x, 0, at.z], "angle": angle, "expression": face}


## Un évènement est-il encore utile ? (Ses acteurs existent ; une liste vide ne fait rien.)
static func _keeps(e: Dictionary, known: Dictionary) -> bool:
	if e.has("acteurs") and e["acteurs"] is Array:
		var who: Array = (e["acteurs"] as Array).filter(func(id: Variant) -> bool: return known.has(str(id)))
		e["acteurs"] = who
		return not who.is_empty()
	if e.has("acteur") and not known.has(str(e["acteur"])):
		return false
	return true


## Remplace les groupes (« @foule »…) et « @boudeur » partout (récursif).
static func _fill(v: Variant, groups: Dictionary, first: String) -> Variant:
	if v is String:
		if groups.has(v):
			return (groups[v] as Array).duplicate()
		return first if v == "@boudeur" else v
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = _fill(v[k], groups, first)
		return out
	if v is Array:
		return (v as Array).map(func(x: Variant) -> Variant: return _fill(x, groups, first))
	return v
