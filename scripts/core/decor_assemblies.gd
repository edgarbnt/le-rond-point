class_name DecorAssemblies
extends RefCounted
## Les assemblages que contrôle DecorCheck (ticket #160) : chacun se construit à part, à l'origine, comme dans le jeu.
## `strict` : ceux qui doivent être sans erreur (le test le garantit) ; les autres sont dans le rapport seulement.

## Ceux qui doivent être sans erreur (le test le garantit) : au fil des corrections (#162, #163), ils passent ici.
const STRICT: Array[String] = ["voiture_bleue", "camionnette", "tracteur", "camion", "velo", "voiture_sans_permis", "pelleteuse", "rouleau", "maison",
	"lampadaire", "banc", "arbre", "mairie", "lieux_visitables", "chantier_attente", "chantier_baliser",
	"chantier_creuser", "chantier_creuse", "chantier_bordures", "chantier_enrobe", "chantier_centre", "chantier_fini",
	"chantier_fini_sans_fontaine", "chantier_ruban"]

## Les règles de chaque type d'objet (ticket #161) : pièces obligatoires, et où est l'avant (les phares y sont).
const RULES := {
	"voiture_bleue": {"requis": {"Roue": 4, "Phare": 2, "PareChocsAvant": 1, "PareChocsArriere": 1, "Montant": 4, "Toit": 1,
		"PareBrise": 1, "Capot": 1}, "avant": Vector3(0, 0, -1)},
	"camionnette": {"requis": {"Roue": 4, "Phare": 2, "PareChocsAvant": 1, "PareChocsArriere": 1, "PareBrise": 1, "Retro": 2},
		"avant": Vector3(1, 0, 0)},
	"tracteur": {"requis": {"Roue": 4, "Phare": 2, "Montant": 4, "Toit": 1, "Siege": 1, "Echappement": 1}, "avant": Vector3(1, 0, 0)},
	"camion": {"requis": {"Roue": 6, "Phare": 2, "PareBrise": 1}, "avant": Vector3(1, 0, 0)},
	"velo": {"requis": {"Roue": 2, "Selle": 1, "Guidon": 1}},
	"rouleau": {"requis": {"Roue": 2, "Phare": 2, "Cylindre": 1, "Siege": 1}},
	"pelleteuse": {"requis": {"Chenille": 2, "Phare": 2, "Cabine": 1, "Godet": 1}},  ## pas de règle « avant » : le bras tendu dépasse des phares
	"voiture_sans_permis": {"requis": {"Roue": 4, "Phare": 2, "PareChocsAvant": 1, "PareChocsArriere": 1, "Montant": 4, "Toit": 1,
		"PareBrise": 1}, "avant": Vector3(0, 0, 1)},
	"maison": {"requis": {"Fenetre": 2, "Porte": 1, "Volet": 4, "Cheminee": 1, "Toit": 1, "Pignons": 1, "Corniche": 1}},
}


static func all() -> Dictionary:
	return {
		"voiture_bleue": func(r: Node3D) -> void: VehicleStyle.car(r, Palette.BLUE),
		"camionnette": func(r: Node3D) -> void: VehicleStyle.van(r),
		"tracteur": func(r: Node3D) -> void: VehicleStyle.tractor(r, Color("6aa36f")),
		"camion": func(r: Node3D) -> void: VehicleStyle.truck(r, Color("e9e1d2")),
		"velo": func(r: Node3D) -> void: VehicleStyle.bike(r),
		"pelleteuse": func(r: Node3D) -> void: VehicleStyle.excavator(r, Palette.YELLOW),
		"rouleau": func(r: Node3D) -> void: VehicleStyle.roller(r, Palette.YELLOW),
		"voiture_sans_permis": func(r: Node3D) -> void: VehicleStyle.microcar(r),
		"maison": func(r: Node3D) -> void: HouseStyle.build(r, 3.5, 2.7, Color("f3e2c4"), 0),
		# le village, morceau par morceau (construits par un village « vide », hors de l'arbre)
		"mairie": func(r: Node3D) -> void: _in_village(r, func(v: Village) -> void: v._build_mairie(); v._build_interior()),
		"lieux_visitables": func(r: Node3D) -> void: _in_village(r, func(v: Village) -> void: v._build_new_places()),
		"lampadaire": func(r: Node3D) -> void: _in_village(r, func(v: Village) -> void: v._lamp(Vector3.ZERO)),
		"banc": func(r: Node3D) -> void: _in_village(r, func(v: Village) -> void: v._bench(Vector3.ZERO, 0.0)),
		# le chantier du rond-point, phase par phase (ticket #175)
		"chantier_attente": func(r: Node3D) -> void: _chantier(r, -1, []),
		"chantier_baliser": func(r: Node3D) -> void: _chantier(r, 0, [1, 2]),
		"chantier_creuser": func(r: Node3D) -> void: _chantier(r, 1, [0, 2]),
		"chantier_bordures": func(r: Node3D) -> void: _chantier(r, 2, [0, 3]),
		"chantier_enrobe": func(r: Node3D) -> void: _chantier(r, 3, [1, 4, 6]),
		"chantier_centre": func(r: Node3D) -> void: _chantier(r, 4, [0, 2]),
		"chantier_fini": func(r: Node3D) -> void: _chantier(r, 5, [], true),
		"chantier_fini_sans_fontaine": func(r: Node3D) -> void: _chantier(r, 5, []),
		"chantier_ruban": func(r: Node3D) -> void: _chantier(r, 5, [], true, true),
		"arbre": func(r: Node3D) -> void: _in_village(r, func(v: Village) -> void: v._tree_shape(Vector3.ZERO, 1.4, Palette.LEAVES[0], 0.0, 0.3)),
	}


## Le carrefour du chantier à une phase donnée (emplacements `faits` de cette phase).
static func _chantier(root: Node3D, phase: int, faits: Array, fountain := false, ribbon := false) -> void:
	var c := Chantier.new()
	c.build_visual(root, phase, faits, fountain, ribbon)
	c.free()


## Un village vide (sans _ready : rien n'est construit), avec les groupes de la mairie, où l'on construit un morceau.
static func _in_village(root: Node3D, build_part: Callable) -> void:
	var v := Village.new()
	v.cutaway = v._group("Murs de la mairie")
	v.roof = v._group("Toit de la mairie")
	v.facade = v._group("Façade de la mairie")
	root.add_child(v)
	build_part.call(v)


## Toutes les erreurs d'un assemblage : la géométrie, puis les règles de son type.
static func errors_of(name: String, root: Node3D) -> Array:
	return DecorCheck.check(root) + DecorCheck.check_rules(root, RULES.get(name, {}))


## Construit un assemblage (hors de l'arbre) : sa racine.
static func build(name: String) -> Node3D:
	var root := Node3D.new()
	root.name = name
	(all()[name] as Callable).call(root)
	return root
