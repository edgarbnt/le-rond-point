class_name GaugeCard
extends Control
## Fiche cartonnée à droite (planche de DA, section 3) : budget communal (montant + cubes, 1 cube = 10 000 €,
## comme sur la table du budget de la fiche 03) et popularité (barre).
## Papier ligné, légèrement penché. Dessinée par le code, cotes pour 1280 × 720.

const WIDTH := 256.0
const GROUP := "fiche_cartonnee"  ## les notifications s'en écartent (Notifications._right_limit)
const PAD := Vector2(15, 13)
const CUBE := 14.0
const CUBE_GAP := 3.0
const CUBES_PER_ROW := 13
const MAX_CUBES := 39  ## au-delà, on affiche « + » (budget exceptionnel)
const INK := Color("2a2118")
const MUTED := Color("6d5f4d")
const RED := Color("c8372d")
const GREEN := Color("3f8a4f")
const WOOD := Color("b98856")
const EMPTY := Color("eadfca")
const LINE := Color("d7e3f3")

## Ce qui est affiché (lisible par les tests).
var budget_text := ""
var popularity_text := ""
var cubes_full := 0  ## cubes pleins : le budget disponible
var cubes_empty := 0  ## cubes vides : ce qui a été dépensé depuis le départ
var popularity := 0.0
var threshold := 50.0
## Ce qui est dessiné (ticket #252) : quand le budget ou la popularité changent, les chiffres défilent jusqu'à la
## nouvelle valeur (UiMotion.count) et la fiche se gonfle un instant ; les valeurs ci-dessus sont déjà les nouvelles.
var shown_budget := 0.0
var shown_popularity := 0.0
var _bound := false
var _state: GameState


func _init() -> void:
	name = "FicheCartonnee"
	add_to_group(GROUP)
	custom_minimum_size = Vector2(WIDTH, 196)
	size = custom_minimum_size
	# ancrée en haut à droite : 2,5 % du bord droit, 39 % du haut (sous le post-it)
	anchor_left = 1.0
	anchor_right = 1.0
	offset_left = -32.0 - WIDTH
	offset_right = -32.0
	offset_top = 281.0
	offset_bottom = 281.0 + size.y
	pivot_offset = size / 2.0
	rotation = deg_to_rad(-1.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(state: GameState) -> void:
	_state = state
	state.changed.connect(refresh)
	refresh()


func refresh() -> void:
	if _state == null:
		return
	var budget_before := shown_budget
	var popularity_before := shown_popularity
	budget_text = GameState.format_euros(_state.budget)
	var value := maxi(_state.cube_value, 1)
	cubes_full = clampi(int(floor(float(_state.budget) / value)), 0, MAX_CUBES)
	var start := clampi(int(ceil(float(_state.start_budget) / value)), 0, MAX_CUBES)
	cubes_empty = maxi(start - cubes_full, 0)
	popularity = _state.popularity
	threshold = _state.popularity_threshold
	popularity_text = "%d %%" % roundi(popularity)
	if not _bound:  # le premier affichage : pas de défilement
		_bound = true
		shown_budget = _state.budget
		shown_popularity = popularity
	else:
		var moved := false
		if not is_equal_approx(budget_before, float(_state.budget)):
			UiMotion.count(self, "shown_budget", budget_before, float(_state.budget), queue_redraw)
			moved = true
		if not is_equal_approx(popularity_before, popularity):
			UiMotion.count(self, "shown_popularity", popularity_before, popularity, queue_redraw)
			moved = true
		if moved:
			UiMotion.pulse(self, 1.05)
	queue_redraw()


func _cube_rows() -> int:
	return maxi(1, ceili(float(mini(cubes_full + cubes_empty, MAX_CUBES)) / CUBES_PER_ROW))


func _draw() -> void:
	var rows := _cube_rows()
	# pendant le défilement : les chiffres et les cubes suivent la valeur affichée
	var value := maxi(_state.cube_value, 1) if _state != null else 10000
	var shown_full := clampi(int(floor(shown_budget / value)), 0, MAX_CUBES)
	var shown_text := GameState.format_euros(roundi(shown_budget)) if _state != null else budget_text
	var h := 178.0 + (rows - 1) * (CUBE + CUBE_GAP)
	var card := Rect2(Vector2.ZERO, Vector2(size.x, h))
	for i in 4:  # ombre douce
		draw_rect(Rect2(card.position + Vector2(-i, 3 - i * 0.5), card.size + Vector2(i * 2, i * 2)), Color(0, 0, 0, 0.045))
	draw_rect(card, Color.WHITE)
	var y := 25.6
	while y < h:  # papier ligné
		draw_line(Vector2(0, y), Vector2(size.x, y), LINE, 1.0)
		y += 25.6
	draw_rect(card, Color("d9ccb4"), false, 1.0)
	var x := PAD.x
	y = PAD.y + 12.0
	_text(Fonts.mono_bold(), "BUDGET COMMUNAL", 12, Vector2(x, y), MUTED)
	y += 27.0
	_text(Fonts.title(), shown_text, 27, Vector2(x, y), INK)
	y += 9.0
	var total := mini(cubes_full + cubes_empty, MAX_CUBES)
	for i in total:
		var p := Vector2(x + (i % CUBES_PER_ROW) * (CUBE + CUBE_GAP), y + (i / CUBES_PER_ROW) * (CUBE + CUBE_GAP))
		var full := i < shown_full
		draw_rect(Rect2(p, Vector2(CUBE, CUBE)), WOOD if full else EMPTY)
		if full:  # petite face ombrée, comme un cube en bois
			draw_rect(Rect2(p + Vector2(0, CUBE - 2.5), Vector2(CUBE, 2.5)), Color(0, 0, 0, 0.2))
			draw_rect(Rect2(p + Vector2(CUBE - 2.5, 0), Vector2(2.5, CUBE - 2.5)), Color(0, 0, 0, 0.2))
	y += rows * (CUBE + CUBE_GAP) + 22.0
	_text(Fonts.mono_bold(), "POPULARITÉ", 12, Vector2(x, y), MUTED)
	y += 27.0
	_text(Fonts.title(), "%d %%" % roundi(shown_popularity) if _state != null else popularity_text, 27, Vector2(x, y), INK)
	y += 9.0
	var bar := Rect2(Vector2(x, y), Vector2(size.x - PAD.x * 2.0, 15))
	draw_rect(bar, EMPTY)
	var pop_shown := shown_popularity if _state != null else popularity
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * pop_shown / 100.0, bar.size.y)), GREEN if pop_shown >= threshold else RED)
	# plus de « Réélection sous 50 % » : l'élection est sortie du jeu (décision du 01/12/2026, ticket #177)


func _text(font: Font, text: String, font_size: int, pos: Vector2, color: Color) -> void:
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
