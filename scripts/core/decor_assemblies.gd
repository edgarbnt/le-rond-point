class_name DecorAssemblies
extends RefCounted
## Les assemblages que contrôle DecorCheck (ticket #160) : chacun se construit à part, à l'origine, comme dans le jeu.
## `strict` : ceux qui doivent être sans erreur (le test le garantit) ; les autres sont dans le rapport seulement.

const STRICT: Array[String] = []  ## au fil des corrections (#162, #163), les assemblages propres passent ici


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


## Construit un assemblage (hors de l'arbre) : sa racine.
static func build(name: String) -> Node3D:
	var root := Node3D.new()
	root.name = name
	(all()[name] as Callable).call(root)
	return root
