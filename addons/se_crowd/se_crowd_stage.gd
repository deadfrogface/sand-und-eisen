class_name SeCrowdStage
extends Node
## Einstieg des Systems „Gunst der Menge“ (addons/se_crowd): Ablauf um die Regel SeCrowd. Meldet über Signale, was die
## Menge tut; das Spiel verdrahtet Ton, Meldungen und das Herunterwerfen von Gegenständen. Hängt nur an se_shared.

signal cheered  ## Die Stimmung ist gestiegen (Jubel).
signal appealed(gift: String)  ## Angefeuert; gift ist "" oder die ID dessen, was gleich herunterfliegt.
signal appeal_ignored  ## Angefeuert, aber die Menge gibt nichts.
signal caught(id: String, excited: bool)  ## Etwas wurde in die Ränge geworfen und gefangen.
signal gift_thrown(id: String)  ## Die Menge wirft etwas in die Arena (Geschenk oder Belohnung für einen Fang).

var crowd := SeCrowd.new()
var rng := RandomNumberGenerator.new()


func tick(delta: float) -> void:
	crowd.tick(delta)


## Ereignis melden (Schlüssel aus crowd.json → gains). factor verstärkt nur Zuwachs. Rückgabe: tatsächliche Änderung.
func event(kind: String, factor: float = 1.0) -> float:
	var before := crowd.mood()
	var d := crowd.event(kind)
	if d > 0.0 and factor > 1.0:
		var plus := minf(d * (factor - 1.0), 100.0 - crowd.favor)
		crowd.favor += plus
		d += plus
	if crowd.mood() > before:
		cheered.emit()
	return d


## Darf gerade angefeuert werden (Abklingzeit)?
func can_appeal() -> bool:
	return crowd.appeal_cd <= 0.0


## Menge anfeuern (die Pose des Kämpfers macht das Spiel). Rückgabe: was geworfen wird ("" = nichts).
func appeal() -> String:
	var gift := String(crowd.appeal(rng)["gift"])
	appealed.emit(gift)
	if gift != "":
		gift_thrown.emit(gift)
	else:
		appeal_ignored.emit()
	return gift


## Etwas in die Ränge geworfen. Rückgabe: Belohnung, die zurückfliegt ("" = nichts).
func catch_item(id: String) -> String:
	var before := crowd.mood()
	var reward := crowd.catch_item(id, rng)
	var excited: Array = SeCrowd.cfg()["excitedBy"]
	caught.emit(id, crowd.mood() > before or excited.has(id))
	if reward != "":
		gift_thrown.emit(reward)
	return reward
