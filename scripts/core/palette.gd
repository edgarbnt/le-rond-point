class_name Palette
extends RefCounted
## Couleurs de la direction artistique retenue (piste H : cubes de la piste D,
## couleurs et matières peintes de la piste B). Voir docs/conception.md.

const BG := Color("e9dfcf")
const GROUND := Color("9cc27e")
const GROUND_EDGE := Color("f0e6d2")
const ROAD := Color("a79e90")
const ROAD_LINE := Color("f6f1e6")
const STONE := Color("d8ccb5")
const WALL := Color("efe2c8")
const WALL_INNER := Color("f5ead4")
const ROOF := Color("c8553d")
const ROOF_DARK := Color("b84a35")
const FLOOR_WOOD := Color("c9a57a")
const WOOD := Color("9c6b45")
const WOOD_DARK := Color("7a5236")
const WINDOW := Color("4a5b78")
const METAL := Color("3a3f4a")
const PAPER := Color("fbf8f0")
const BLUE := Color("2d55a5")
const WHITE := Color("f7f5ef")
const RED := Color("d8453a")
const ORANGE := Color("f08a24")
const YELLOW := Color("f2c230")
const TRUNK := Color("8c6a4a")
const LEAVES := [Color("6fb36a"), Color("8fc56f"), Color("58a07a")]
const FOLDERS := [Color("f1dca7"), Color("f4b8b0"), Color("a9c7ea"), Color("b9dea6"), Color("f3e28a")]
## Code couleur des chemises (docs/direction-artistique.md, planche de DA section 4) : famille -> couleur.
const FOLDER_FAMILIES := {
	"vert": Color("9cc58f"),  # actes de la commune
	"rose": Color("e9a0a9"),  # argent
	"bleu": Color("8fb3e0"),  # courrier de l'État
	"jaune": Color("f0d36a"),  # département et voirie
	"orange": Color("f0a25a"),  # chantier et technique
	"violet": Color("b9a3d9"),  # état civil
	"kraft": Color("c9a87c"),  # demandes des habitants
	"rouge": Color("e0533f"),  # lettres de retour
}
const STAMP_INK := Color("c8372d")  ## encre du tampon (rouge de la planche)
const PEN_BLUE := Color("2d55a5")
const PLAYER := Color("2d55a5")
const PLAYER_COLORS := [Color("2d55a5"), Color("c8553d"), Color("3f8a4f"), Color("e0a526")]  ## J1 à J4
const MARKER := Color("f2c230")

# Tenues des rôles (planche de DA, section « Les personnages »)
const MAYOR_SUIT := Color("2f3a5c")
const MAYOR_HAIR := Color("bdb6ad")
const DEPUTY_CARDIGAN := Color("d9a441")
const DEPUTY_PANTS := Color("4a5b78")
const SECRETARY_BLOUSE := Color("3f8f86")
const AGENT_WORKWEAR := Color("5b6b4a")
const AGENT_PANTS := Color("3d4a35")
const FOLDER_GREEN := Color("9cc58f")  ## la chemise verte de la secrétaire générale
const VEST_STRIPE := Color("e8e8e0")
const INK := Color("2a2118")
const SKINS := [Color("f0c9a6"), Color("d9a07a"), Color("f2d2b6"), Color("c88b62")]

# Interface « papeterie » et logo (planche de DA)
const SIGN_BLUE := Color("1f5fae")  ## bleu des panneaux routiers (logo « sens giratoire »)
const KRAFT := Color("c9a87c")  ## chemise cartonnée
const CARD := Color("fbf7ef")
