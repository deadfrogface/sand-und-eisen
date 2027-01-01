class_name SeSplitView
extends CanvasLayer
## Geteiltes Bild im Koop: zwei Bildhälften nebeneinander, beide zeigen dieselbe Welt mit eigener Kamera. Das Hauptbild
## zeichnet dann selbst kein 3D mehr. Auflösung und Grafikstufe folgen dem Fenster und dem Hauptbild (SeQuality).

const COPIED: Array[StringName] = [&"anisotropic_filtering_level", &"msaa_3d", &"screen_space_aa", &"scaling_3d_mode",
	&"positional_shadow_atlas_size"]
## Zwei Bilder zeichnen Schatten und Figuren doppelt; etwas weniger Auflösung je Hälfte hält die Bildrate (tools/bench --coop).
const SHARPNESS := 0.86

var _ports: Array[SubViewport] = []
var _panes: Array[TextureRect] = []
var _root: Viewport


func build(world: World3D) -> void:
	layer = -1
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = get_viewport()
	_root.disable_3d = true
	for i in 2:
		var p := SubViewport.new()
		p.name = "Haelfte%d" % (i + 1)
		p.world_3d = world
		p.gui_disable_input = true
		p.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(p)
		_ports.append(p)
		var pane := TextureRect.new()
		pane.texture = p.get_texture()
		pane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pane.stretch_mode = TextureRect.STRETCH_SCALE
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pane)
		_panes.append(pane)
		half(pane, i)
	_fit()


## Control auf die Bildhälfte i legen.
static func half(c: Control, i: int) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.anchor_left = 0.5 * i
	c.anchor_right = 0.5 * (i + 1)


func port(i: int) -> SubViewport:
	return _ports[i]


## Bildfläche der Hälfte (für den Farb-Shader).
func pane(i: int) -> TextureRect:
	return _panes[i]


func _process(_delta: float) -> void:
	_fit()


func _fit() -> void:
	var px := _root.get_visible_rect().size * _root.get_screen_transform().get_scale().abs()
	var want := Vector2i(maxi(2, roundi(px.x * 0.5)), maxi(2, roundi(px.y)))
	for p in _ports:
		if p.size != want:
			p.size = want
		var fine := _root.scaling_3d_scale * SHARPNESS
		if not is_equal_approx(p.scaling_3d_scale, fine):
			p.scaling_3d_scale = fine
		for key in COPIED:
			if p.get(key) != _root.get(key):
				p.set(key, _root.get(key))


func _exit_tree() -> void:
	_root.disable_3d = false
