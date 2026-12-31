class_name SeWounds
extends RefCounted
## Verletzungszustand eines Körpers (ohne Szene): abgetrennte und gebrochene Teile, Helm, Bluten.
## Die Folgen (Hände, Tempo, Ausweichen, Leben) rechnet SeGore.effects; was gehalten wird, entscheidet das Spiel.

var missing: Array[String] = []  # abgetrennte Teile (SeGore.PARTS)
var broken: Array[String] = []  # gebrochene Teile ("head" = zertrümmert)
var helmet := 0.0  # Haltbarkeit des Helms
var helmet_broke := false  # beim letzten helmet_absorb zerbrochen
var bleed := 0.0  # Leben pro Sekunde


## look: Rüstungsart (gore.json → helmet), bestimmt die Helm-Haltbarkeit.
func _init(look: String = "") -> void:
	helmet = SeGore.helmet_max(look)


func effects() -> Dictionary:
	return SeGore.effects(missing, broken)


## Verletzung eintragen (SeGore.SEVER, BREAK, CRUSH). Rückgabe: false, wenn es nichts zu verletzen gab.
func add(part: String, kind: String) -> bool:
	if missing.has(part) or (kind != SeGore.SEVER and broken.has(part)):
		return false
	if kind == SeGore.SEVER:
		missing.append(part)
	else:
		broken.append(part)
	if part == SeGore.HEAD:
		helmet = 0.0
	bleed = float(effects()["bleed"])
	return true


## Blutung stillen (die Verletzung bleibt).
func staunch() -> void:
	bleed = 0.0


## Kopftreffer: Helm fängt ab. Rückgabe: Schaden, der durchkommt; zerbricht der Helm, ist helmet_broke gesetzt.
func helmet_absorb(weapon_id: String, damage: float) -> float:
	helmet_broke = false
	if helmet <= 0.0:
		return damage
	var h := SeGore.helmet_hit(weapon_id, damage, helmet)
	helmet = maxf(0.0, helmet - h.y)
	helmet_broke = helmet <= 0.0
	return h.x


## Taumeln nach einer Verletzung an Arm oder Bein (Sekunden).
static func stagger_for(kind: String) -> float:
	return float(SeGore.cfg()["staggerSever"] if kind == SeGore.SEVER else SeGore.cfg()["staggerBreak"])
