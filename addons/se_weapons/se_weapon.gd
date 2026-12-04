class_name SeWeapon
extends RefCounted
## Eine Waffe in der Hand (oder am Boden): Art und Haltbarkeit. Fäuste sind unzerstörbar. Werte aus SeWeapons (weapons.json).

var id: String
var durability: float
var max_durability: float


func _init(p_id: String, p_durability: float = -1.0) -> void:
	id = p_id
	max_durability = float(SeWeapons.def(id).get("durability", 0))
	durability = max_durability if p_durability < 0.0 else minf(p_durability, max_durability)


static func fists() -> SeWeapon:
	return SeWeapon.new("fists")


func def() -> Dictionary:
	return SeWeapons.def(id)


func is_fists() -> bool:
	return id == "fists"


func unbreakable() -> bool:
	return max_durability <= 0.0


## Haltbarkeit 0..1 (Fäuste immer 1).
func ratio() -> float:
	return 1.0 if unbreakable() else durability / max_durability


## Abnutzen. true, wenn die Waffe dabei bricht.
func wear(amount: float) -> bool:
	if unbreakable() or amount <= 0.0 or durability <= 0.0:
		return false
	durability = maxf(0.0, durability - amount)
	return durability <= 0.0


func broken() -> bool:
	return not unbreakable() and durability <= 0.0
