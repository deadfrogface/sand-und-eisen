class_name SeLook
extends RefCounted
## Einheitlicher Stil „Tusche und Bronze“: alle 3D-Teile nutzen toon.gdshader + Tuschekontur. Palette hier zentral.

const BRONZE := Color("b98a45")
const BRONZE_DARK := Color("7a5528")
const IRON := Color("9a958a")
const LEATHER := Color("6b4226")
const WOOD := Color("7e5330")
const LINEN := Color("e4d6b4")
const SKIN := Color("c98f63")
const SKIN_DARK := Color("9a6440")
const BLOOD_RED := Color("9c2b22")
const INK := Color("170d0a")
const SAND := Color("dcb47c")
const STONE := Color("b5a58a")

static var _cache: Dictionary = {}
static var _toon: Shader
static var _outline: Shader


## Material mit Kontur. shared = true teilt es (Arena); Figuren holen eigene (Aufblitzen, Abnutzung).
static func mat(c: Color, metal: float = 0.0, outline: float = 2.2, shared: bool = true, rim: float = 0.22) -> ShaderMaterial:
	var key := "%s|%.2f|%.2f|%.2f" % [c.to_html(), metal, outline, rim]
	if shared and _cache.has(key):
		return _cache[key]
	if _toon == null:
		_toon = load("res://shaders/toon.gdshader")
		_outline = load("res://shaders/outline.gdshader")
	var m := ShaderMaterial.new()
	m.shader = _toon
	m.set_shader_parameter("albedo", Vector3(c.r, c.g, c.b))
	m.set_shader_parameter("metal", metal)
	m.set_shader_parameter("rim", rim)
	if outline > 0.0:
		var o := ShaderMaterial.new()
		o.shader = _outline
		o.set_shader_parameter("width", outline)
		m.next_pass = o
	if shared:
		_cache[key] = m
	return m
