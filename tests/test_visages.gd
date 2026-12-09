extends RefCounted
## Les visages qui réagissent (ticket #297, docs/systemes/12-personnages-vivants.md) : ce que voit le joueur.
## Le personnage est mené image par image à 60 i/s (son _process appelé à la main).

const PM := preload("res://scripts/world/person_model.gd")
const FR := preload("res://scripts/world/face_reactions.gd")
const Focus := preload("res://scripts/ui/dialogue_focus.gd")
const DT := 1.0 / 60.0
const MAX_TOTAL := 4.0  ## (s) une réaction est courte : on revient vite à l'humeur du moment

var tree: SceneTree


func _npc(expression := "neutre") -> PersonModel:
	var m: PersonModel = PM.new()
	m.set_meta("habitant", "monique")
	m.expression = expression
	tree.root.add_child(m)
	m.set_process(false)
	return m


func _live(m: PersonModel, seconds: float) -> void:
	for i in int(round(seconds / DT)):
		m._process(DT)


func _total(event_name: String) -> float:
	var t := 0.0
	for s: Array in FR.sequence(event_name):
		t += float(s[1])
	return t


## La table est saine : des visages qui existent, des réactions courtes.
func test_la_table_des_reactions_est_saine() -> String:
	for e: String in FR.data()["reactions"]:
		var seq := FR.sequence(e)
		if seq.is_empty():
			return "« %s » n'a pas de suite d'expressions" % e
		for s: Array in seq:
			if not PersonRig.FACE_OF.has(str(s[0])):
				return "« %s » : visage inconnu « %s »" % [e, s[0]]
		if _total(e) > MAX_TOTAL:
			return "« %s » dure %.1f s (au plus %.1f)" % [e, _total(e), MAX_TOTAL]
	for e: String in ["bouscule", "projet_presente", "dossier_jete", "attente"]:  # les cas du ticket
		if FR.sequence(e).is_empty():
			return "« %s » ne fait rien au visage" % e
	return ""


## Chaque événement donne, dans l'ordre, les visages de sa suite, puis le visage d'avant.
func test_chaque_evenement_donne_la_bonne_expression() -> String:
	for e: String in FR.data()["reactions"]:
		var m := _npc()
		m.face_react(e)
		for s: Array in FR.sequence(e):
			_live(m, float(s[1]) * 0.5)
			if m.expression != str(s[0]):
				var got := m.expression
				m.free()
				return "« %s » : on attendait « %s », on voit « %s »" % [e, s[0], got]
			_live(m, float(s[1]) * 0.5)
		_live(m, 0.1)
		var back := m.expression
		m.free()
		if back != "neutre":
			return "après « %s », le visage ne revient pas au repos (« %s »)" % [e, back]
	return ""


## Bousculé : étonné, puis fâché ; le projet donné : la joie ; un dossier jeté : la colère ; on attend : l'ennui.
func test_les_cas_du_ticket() -> String:
	var want := {"bouscule": "fache", "projet_presente": "content", "dossier_jete": "fache", "attente": "ennuye"}
	for e: String in want:
		var m := _npc()
		m.face_react(e)
		_live(m, _total(e) - 0.3)
		var got := m.expression
		m.free()
		if got != want[e]:
			return "« %s » : on attendait « %s » avant le retour au repos, on voit « %s »" % [e, want[e], got]
	return ""


## Le visage du modèle change pendant un clignement : jamais d'un coup, mais vite (moins d'un dixième de seconde).
func test_le_visage_change_en_douceur() -> String:
	var m := _npc("content")
	await tree.process_frame  # (le modèle de la fabrique s'attache à l'image suivante)
	_live(m, 0.2)
	if m.rig == null:
		m.free()
		return "l'habitante n'a pas son modèle"
	var before := m.rig.face
	m.face_react("bouscule")
	var same_frame := m.rig.face
	_live(m, PersonRig.BLINK)
	var after := m.rig.face
	m.free()
	if same_frame != before:
		return "le visage saute d'un coup, sans clignement"
	if after != "etonne":
		return "le visage ne change pas pendant le clignement (« %s »)" % after
	return ""


## Une réaction importante n'est pas coupée par une petite ; une plus importante prend la place d'une petite.
func test_les_priorites() -> String:
	var m := _npc()
	m.face_react("bouscule")
	_live(m, 1.0)
	m.face_react("attente")
	_live(m, 0.1)
	if m.expression != "fache":
		var got := m.expression
		m.free()
		return "l'ennui coupe la colère d'avoir été bousculé (« %s »)" % got
	_live(m, 3.0)
	m.face_react("attente")
	_live(m, 0.5)
	m.face_react("dossier_jete")
	_live(m, 1.0)
	var got2 := m.expression
	m.free()
	if got2 != "fache":
		return "un dossier jeté ne fâche pas qui s'ennuyait (« %s »)" % got2
	return ""


## Le même événement reçu deux fois (localement, puis par le réseau) ne rejoue pas la réaction depuis le début.
func test_un_doublon_ne_rejoue_pas() -> String:
	var m := _npc()
	m.face_react("bouscule")
	_live(m, 0.5)
	m.face_react("bouscule")
	_live(m, 0.4)  # 0,9 s depuis le premier : on est passé à la colère
	var got := m.expression
	m.free()
	return "" if got == "fache" else "le doublon a fait rejouer la surprise (« %s »)" % got


## Un habitant fâché avec le joueur revient à un visage méfiant ; un ami, content ; un dormeur reste endormi.
func test_on_revient_a_l_humeur_du_moment() -> String:
	if FR.mood_for("fache", "neutre") != "mefiant" or FR.mood_for("ami", "neutre") != "content":
		return "l'humeur ne donne pas le bon visage (fâché : « %s », ami : « %s »)" % [FR.mood_for("fache", "neutre"), FR.mood_for("ami", "neutre")]
	if FR.mood_for("fache", "endormi") != "":
		return "l'humeur réveille Gérard qui dort"
	var m := _npc()
	m.reactions.mood_face = FR.mood_for("fache", "neutre")
	_live(m, 0.2)
	if m.expression != "mefiant":
		var got := m.expression
		m.free()
		return "fâché avec le joueur, son visage au repos n'est pas méfiant (« %s »)" % got
	m.face_react("projet_presente")
	_live(m, _total("projet_presente") + 0.2)
	var after := m.expression
	m.reactions.mood_face = ""
	_live(m, 0.2)
	var reconciled := m.expression
	m.free()
	if after != "mefiant":
		return "après sa réaction, l'habitant fâché ne revient pas méfiant (« %s »)" % after
	if reconciled != "neutre":
		return "réconcilié, il ne retrouve pas son visage de repos (« %s »)" % reconciled
	return ""


## Ce que le jeu impose ensuite (une cinématique, un joueur) garde la main : la réaction ne le défait pas.
func test_le_jeu_garde_la_main() -> String:
	var m := _npc()
	m.face_react("blague")
	_live(m, _total("blague") + 0.2)
	m.set_expression("fier")
	_live(m, 1.0)
	var got := m.expression
	m.free()
	return "" if got == "fier" else "la réaction a défait le visage posé par le jeu (« %s »)" % got


## On fait attendre l'habitant sans répondre : il s'ennuie au bout de quelques secondes, puis de temps en temps.
func test_on_le_fait_attendre_il_s_ennuie() -> String:
	var m := _npc()
	var f: DialogueFocus = Focus.new()
	f.speaker = m
	var first := float(FR.data()["attente_apres"])
	var every := float(FR.data()["attente_toutes"])
	f._bored(first - 1.0, first - 0.5)
	var early := m.reactions.event
	f._bored(first - 0.01, first + 0.01)
	var bored := m.reactions.event
	_live(m, _total("attente") + 0.2)
	f._bored(first + every - 0.01, first + every + 0.01)
	var again := m.reactions.event
	f.free()
	m.free()
	if early != "":
		return "il s'ennuie trop tôt"
	if bored != "attente" or again != "attente":
		return "il ne s'ennuie pas quand on le fait attendre (« %s », puis « %s »)" % [bored, again]
	return ""
