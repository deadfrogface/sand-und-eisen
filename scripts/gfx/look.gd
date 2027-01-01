class_name SeLook
extends RefCounted
## Einheitlicher Look (PBR, siehe docs/stil.md): Figuren, Waffen und Requisiten nutzen prop.gdshader. Palette hier zentral.

const BRONZE := Color("b98a45")
const BRONZE_DARK := Color("7a5528")
const IRON := Color("9a958a")
const LEATHER := Color("6b4226")
const WOOD := Color("7e5330")
const LINEN := Color("e4d6b4")
const SKIN := Color("c98f63")
const SKIN_DARK := Color("9a6440")
const BLOOD_RED := Color("9c2b22")
const LAUREL := Color("4a7d2c")  # Stoff des zweiten Spielers
const INK := Color("170d0a")
const SAND := Color("dcb47c")
const STONE := Color("b5a58a")

static var _cache: Dictionary = {}
static var _prop: Shader


## Material für Figuren, Waffen, Requisiten. shared = true teilt es (Arena); Figuren holen eigene (Aufblitzen, Abnutzung).
## outline ist ohne Wirkung (alter Kontur-Stil, Schnittstelle bleibt); rim >= 1 lässt das Teil glühen (Kohle).
static func mat(c: Color, metal: float = 0.0, outline: float = 0.0, shared: bool = true, rim: float = 0.0) -> ShaderMaterial:
	var glow := rim if rim >= 1.0 else 0.0
	var key := "%s|%.2f|%.2f" % [c.to_html(), metal, glow]
	if shared and _cache.has(key):
		return _cache[key]
	if _prop == null:
		_prop = load("res://shaders/prop.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _prop
	m.set_shader_parameter("albedo", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rim", glow)
	if shared:
		_cache[key] = m
	return m
