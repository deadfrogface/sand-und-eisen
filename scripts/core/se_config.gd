class_name SeConfig
extends RefCounted
## Spielwerte dieses Spiels aus config/rules.json (Arena, Kämpfer, Ausweichen, Spielgefühl). Die Werte der Systeme
## (Waffen, Menge, Verletzungen, Aufheben, Werfen, KI) liegen in deren eigenen Dateien unter addons/.

const RULES := "res://config/rules.json"


static func rules() -> Dictionary:
	return SeData.load_json(RULES)
