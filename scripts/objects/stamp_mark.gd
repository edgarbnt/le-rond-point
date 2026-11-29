class_name StampMark
extends Node3D
## Une marque de tampon (ticket #31) : le texte du tampon encadré, à l'encre, un peu de travers, collée sur ce qu'on a
## tamponné (document, mur, bureau, collègue, PNJ). Construite par le code : un texte à plat et un cadre fin, sans
## lumière (l'encre ne brille pas). Ses axes : z = la normale de la surface (le texte se lit de face).

## Tampons cités dans docs/roles-et-mecaniques.md. « dateur » : la date de l'éphéméride.
const TEXTS := {"vu": "VU", "recu": "REÇU LE", "copie": "COPIE CONFORME", "dateur": "REÇU LE\n%s",
	"officiel": "MAIRIE DE\nBOURG-LES-DOSSIERS"}
const MONTHS := ["JANV.", "FÉVR.", "MARS", "AVRIL", "MAI", "JUIN", "JUIL.", "AOÛT", "SEPT.", "OCT.", "NOV.", "DÉC."]
const PIXEL := 0.0025  ## taille d'un pixel du texte, en mètres (lettres d'environ 16 cm)
const MAX_WIDTH := 0.34  ## un texte long est réduit pour tenir sur une chemise ou un torse
const FONT_SIZE := 64

var text := ""
var ink := Palette.STAMP_INK


## Le texte d'un tampon : « dateur » prend la date de la partie (AAAA-MM-JJ) : « REÇU LE\n14 MARS 2026 ».
static func text_for(kind: String, date := "") -> String:
	var t: String = TEXTS.get(kind, kind.to_upper())
	if kind == "dateur":
		var p := date.split("-")
		var when := "%d %s %s" % [int(p[2]), MONTHS[int(p[1]) - 1], p[0]] if p.size() == 3 else "?"
		t = t % when
	return t


## Crée la marque (avant de l'ajouter à l'arbre). `roll` : de combien elle est de travers (radians).
static func make(mark_text: String, ink_color: Color, roll: float) -> StampMark:
	var m := StampMark.new()
	m.name = "Marque"
	m.text = mark_text
	m.ink = ink_color
	var face := Node3D.new()
	face.rotation.z = roll
	m.add_child(face)
	var label := Label3D.new()
	label.text = mark_text
	label.font = Fonts.title()
	label.font_size = FONT_SIZE
	label.pixel_size = PIXEL
	label.modulate = ink_color
	label.outline_size = 0
	label.shaded = false
	label.double_sided = false
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.line_spacing = -8
	face.add_child(label)
	# cadre fin autour du texte
	var lines := mark_text.split("\n")
	var longest := 0
	for l in lines:
		longest = maxi(longest, l.length())
	var w := longest * FONT_SIZE * 0.5 * PIXEL + 0.03
	var h := lines.size() * FONT_SIZE * 0.95 * PIXEL + 0.02
	face.scale = Vector3.ONE * minf(1.0, MAX_WIDTH / w)
	for side in [[Vector3(0, h / 2, 0), Vector2(w, 0.008)], [Vector3(0, -h / 2, 0), Vector2(w, 0.008)],
			[Vector3(-w / 2, 0, 0), Vector2(0.008, h)], [Vector3(w / 2, 0, 0), Vector2(0.008, h)]]:
		var q := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = side[1]
		q.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = ink_color
		q.material_override = mat
		q.position = side[0]
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.add_child(q)
	return m


## Repère d'une marque posée en `point` sur une surface de normale `normal` (repère du monde).
static func basis_on(normal: Vector3) -> Basis:
	var z := normal.normalized()
	var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.95 else Vector3.FORWARD
	var x := up.cross(z).normalized()
	return Basis(x, z.cross(x), z)
