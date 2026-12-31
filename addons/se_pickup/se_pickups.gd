class_name SePickups
extends Node3D
## Einstieg des Systems „Aufheben“ (addons/se_pickup): alles, was am Boden liegt (Waffen, Geschenke, Abgetrenntes).
## Gegenstände können mit Flugbahn ankommen (from, fly, arc). Wer was halten kann, entscheidet das Spiel über einen
## Filter (Callable). Das Aussehen liefert das Spiel über make_node; ohne visual entstehen keine Knoten (Tests).
## Hängt an se_shared und se_weapons (SeWeapon).

signal dropped(item: Dictionary)  ## Etwas liegt (oder fliegt gleich) am Boden.
signal taken(item: Dictionary)  ## Etwas wurde aufgehoben.

const CONFIG := "res://addons/se_pickup/pickup.json"

## Einträge: {weapon: SeWeapon, pos, from, fly (Restflugzeit), fly_max, arc, node}
var items: Array[Dictionary] = []
var visual := false
## (id: String) -> Node3D: Aussehen eines liegenden Gegenstands (nur mit visual).
var make_node: Callable
## (pos: Vector3) -> Vector3: hält Gegenstände im Spielfeld (optional).
var bounds: Callable


static func cfg() -> Dictionary:
	return SeData.load_json(CONFIG)


## Essbares (weapons.json → heal) wird beim Aufheben sofort verbraucht.
static func is_consumable(w: SeWeapon) -> bool:
	return w.def().has("heal")


## Ablegen. Fäuste und Zerbrochenes bleiben nicht liegen. fly/arc < 0: Werte aus pickup.json.
func drop(w: SeWeapon, at: Vector3, from: Vector3 = Vector3.INF, node: Node3D = null, fly: float = -1.0, arc: float = -1.0) -> void:
	if w == null or w.is_fists() or w.broken():
		return
	var c := cfg()
	if fly < 0.0:
		fly = float(c["fly"])
	if arc < 0.0:
		arc = float(c["arc"])
	var at2: Vector3 = bounds.call(at) if bounds.is_valid() else at
	var p := {"weapon": w, "pos": at2, "from": from if from != Vector3.INF else at2, "fly": fly if from != Vector3.INF else 0.0,
		"fly_max": fly, "arc": arc, "node": null}
	if visual:
		p["node"] = node if node != null else make_node.call(w.id)
		add_child(p["node"])
	items.append(p)
	dropped.emit(p)


## Index des nächsten gelandeten Gegenstands (oder -1). can_take: (id: String) -> bool filtert, was jemand halten kann.
func nearest(at: Vector3, can_take: Callable = Callable()) -> int:
	var best := -1
	for i in items.size():
		if float(items[i]["fly"]) > 0.0:
			continue
		if can_take.is_valid() and not bool(can_take.call((items[i]["weapon"] as SeWeapon).id)):
			continue
		if best < 0 or (items[i]["pos"] as Vector3).distance_to(at) < (items[best]["pos"] as Vector3).distance_to(at):
			best = i
	return best


## Wie nearest, aber nur in Greifweite (pickup.json → range).
func in_reach(at: Vector3, can_take: Callable = Callable()) -> int:
	var p := nearest(at, can_take)
	if p < 0 or (items[p]["pos"] as Vector3).distance_to(at) > float(cfg()["range"]):
		return -1
	return p


func pos(i: int) -> Vector3:
	return items[i]["pos"]


func weapon(i: int) -> SeWeapon:
	return items[i]["weapon"]


## Aufheben: Eintrag entfernen, Rückgabe die Waffe (Tauschen und Essen macht das Spiel).
func take(i: int) -> SeWeapon:
	var p: Dictionary = items[i]
	items.remove_at(i)
	if p["node"] != null:
		(p["node"] as Node3D).queue_free()
	taken.emit(p)
	return p["weapon"]


## Aufräumen: nur die zuletzt abgelegten keep Gegenstände bleiben liegen.
func trim(keep: int) -> void:
	while items.size() > keep:
		var p: Dictionary = items.pop_front()
		if p["node"] != null:
			(p["node"] as Node3D).queue_free()


## Flug und Schimmern der liegenden Knoten.
func step(delta: float) -> void:
	var c := cfg()
	for p: Dictionary in items:
		if float(p["fly"]) > 0.0:
			p["fly"] = maxf(0.0, float(p["fly"]) - delta)
		var n: Node3D = p["node"]
		if n == null:
			continue
		var k := 1.0 - float(p["fly"]) / maxf(0.01, float(p.get("fly_max", c["fly"])))
		var at: Vector3 = (p["from"] as Vector3).lerp(p["pos"], k)
		var rest := float(c["restHeight"])
		at.y = rest + sin(k * PI) * float(p.get("arc", c["arc"])) if float(p["fly"]) > 0.0 else rest
		n.position = at
		n.rotation.y += delta * (float(c["spinFly"]) if float(p["fly"]) > 0.0 else float(c["spinRest"]))
