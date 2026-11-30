class_name DecorAssemblies
extends RefCounted
## Les assemblages que contrôle DecorCheck (ticket #160) : chacun se construit à part, à l'origine, comme dans le jeu.
## `strict` : ceux qui doivent être sans erreur (le test le garantit) ; les autres sont dans le rapport seulement.

## Ceux qui doivent être sans erreur (le test le garantit) : au fil des corrections (#162, #163), ils passent ici.
const STRICT: Array[String] = ["voiture_bleue", "camionnette", "tracteur", "camion", "velo", "voiture_sans_permis"]

## Les règles de chaque type d'objet (ticket #161) : pièces obligatoires, et où est l'avant (les phares y sont).
const RULES := {
	"voiture_bleue": {"requis": {"Roue": 4, "Phare": 2, "PareChocsAvant": 1, "PareChocsArriere": 1, "Montant": 4, "Toit": 1,
		"PareBrise": 1, "Capot": 1}, "avant": Vector3(0, 0, -1)},
	"camionnette": {"requis": {"Roue": 4, "Phare": 2, "PareChocsAvant": 1, "PareChocsArriere": 1, "PareBrise": 1, "Retro": 2},
		"avant": Vector3(1, 0, 0)},
	"tracteur": {"requis": {"Roue": 4, "Phare": 2, "Montant": 4, "Toit": 1, "Siege": 1, "Echappement": 1}, "avant": Vector3(1, 0, 0)},
	"camion": {"requis": {"Roue": 6, "Phare": 2, "PareBrise": 1}, "avant": Vector3(1, 0, 0)},
	"velo": {"requis": {"Roue": 2, "Selle": 1, "Guidon": 1}},
	"voiture_sans_permis": {"requis": {"Roue": 4, "Phare": 2, "PareChocsAvant": 1, "PareChocsArriere": 1, "Montant": 4, "Toit": 1,
		"PareBrise": 1}, "avant": Vector3(0, 0, 1)},
}


static func all() -> Dictionary:
	return {
		"voiture_bleue": func(r: Node3D) -> void: VehicleStyle.car(r, Palette.BLUE),
		"camionnette": func(r: Node3D) -> void: VehicleStyle.van(r),
		"tracteur": func(r: Node3D) -> void: VehicleStyle.tractor(r, Color("6aa36f")),
		"camion": func(r: Node3D) -> void: VehicleStyle.truck(r, Color("e9e1d2")),
		"velo": func(r: Node3D) -> void: VehicleStyle.bike(r),
		"voiture_sans_permis": func(r: Node3D) -> void: VehicleStyle.microcar(r),
		"maison": func(r: Node3D) -> void: HouseStyle.build(r, 3.5, 2.7, Color("f3e2c4"), 0),
	}


## Toutes les erreurs d'un assemblage : la géométrie, puis les règles de son type.
static func errors_of(name: String, root: Node3D) -> Array:
	return DecorCheck.check(root) + DecorCheck.check_rules(root, RULES.get(name, {}))


## Construit un assemblage (hors de l'arbre) : sa racine.
static func build(name: String) -> Node3D:
	var root := Node3D.new()
	root.name = name
	(all()[name] as Callable).call(root)
	return root
