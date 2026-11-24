class_name Fonts
extends RefCounted
## Polices de la planche de DA (assets/fonts/, licences dans assets/fonts/LICENCES.md) :
##   title()      Barlow Condensed Bold      : titres, logo, panneaux
##   heading()    Barlow Condensed SemiBold  : enseignes, étiquettes de pièces, noms
##   text()       Archivo                    : texte courant de l'interface
##   hand()       Caveat                     : écriture manuscrite (post-it)
##   typewriter() Special Elite              : documents, bulles de dialogue
##   mono()       IBM Plex Mono              : étiquettes Dymo, débogage
## Une police absente (fichier manquant ou non importé) est remplacée par celle du moteur, avec un avertissement.

const DIR := "res://assets/fonts/"
const FILES := {
	"title": "BarlowCondensed-Bold.ttf",
	"heading": "BarlowCondensed-SemiBold.ttf",
	"text": "Archivo-Variable.ttf",
	"hand": "Caveat-Variable.ttf",
	"typewriter": "SpecialElite-Regular.ttf",
	"mono": "IBMPlexMono-Regular.ttf",
	"mono_bold": "IBMPlexMono-SemiBold.ttf",
}
## Graisse choisie dans les polices variables (axe « wght »).
const WEIGHTS := {"text": 500, "text_bold": 650, "hand": 600}

static var _cache: Dictionary = {}
static var _theme: Theme
static var _engine_font: Font  ## police du moteur, gardée pour le repli


## Archivo devient la police par défaut de toute l'interface (y compris sous les CanvasLayer,
## où le thème de la fenêtre ne descend pas).
static func apply_to_interface() -> void:
	ThemeDB.fallback_font = text()
	ThemeDB.fallback_font_size = 16
	var default_theme := ThemeDB.get_default_theme()  # le thème du moteur a sa propre police : on la remplace aussi
	default_theme.default_font = text()
	default_theme.default_font_size = 16


## Vrai si `font` est la police de secours du moteur (une police de la planche manque).
static func is_engine_fallback(font: Font) -> bool:
	return font == _engine()


static func _engine() -> Font:
	if _engine_font == null:
		_engine_font = ThemeDB.fallback_font
	return _engine_font


static func title() -> Font:
	return _font("title")


static func heading() -> Font:
	return _font("heading")


static func text() -> Font:
	return _font("text")


static func text_bold() -> Font:
	return _font("text_bold")


static func hand() -> Font:
	return _font("hand")


static func typewriter() -> Font:
	return _font("typewriter")


static func mono() -> Font:
	return _font("mono")


static func mono_bold() -> Font:
	return _font("mono_bold")


## Vrai si toutes les polices se chargent (sinon le jeu tourne avec la police du moteur).
static func all_present() -> bool:
	for key: String in FILES:
		if not ResourceLoader.exists(DIR + FILES[key]) or not load(DIR + FILES[key]) is FontFile:
			return false
	return true


## Thème « papeterie » de base : Archivo pour tout le texte de l'interface.
static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = text()
		_theme.default_font_size = 16
	return _theme


static func _font(key: String) -> Font:
	_engine()  # mémorise la police du moteur avant qu'apply_to_interface ne la remplace
	if _cache.has(key):
		return _cache[key]
	var file_key := key.trim_suffix("_bold") if key == "text_bold" else key
	var path: String = DIR + FILES[file_key]
	var font: Font = null
	if ResourceLoader.exists(path):
		font = load(path) as FontFile
	if font == null:
		Log.warn("polices", "Police introuvable : %s (police du moteur à la place)" % path)
		font = _engine()
	elif WEIGHTS.has(key):
		var v := FontVariation.new()
		v.base_font = font
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): WEIGHTS[key]}
		font = v
	_cache[key] = font
	return font
