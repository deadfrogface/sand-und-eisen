class_name SeHud
extends CanvasLayer
## Kampfanzeige, kontextabhängige Eingabehilfe, Auswertung und Farbkorrektur.

var arena: SeArena
var ui_theme: Theme
var _post: ShaderMaterial
var _post_rect: ColorRect
var _prompt: Label
var _end: ColorRect
var _title: Label
var _stats: Label
var _again: Label
var _fame: Label
var _banner: Label
var _banner_t := 0.0


func _ready() -> void:
	layer = 1
	var post_layer := CanvasLayer.new()
	post_layer.layer = 0
	add_child(post_layer)
	_post_rect = ColorRect.new()
	_post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post = ShaderMaterial.new()
	_post.shader = load("res://shaders/post.gdshader")
	_post_rect.material = _post
	post_layer.add_child(_post_rect)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_theme = _theme()
	root.theme = ui_theme
	add_child(root)
	var display := SeCombatDisplay.new()
	display.arena = arena
	root.add_child(display)
	var bottom := CenterContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -86
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom)
	_prompt = _label(18)
	var ribbon := StyleBoxFlat.new()
	ribbon.bg_color = Color(SeLook.INK, 0.83)
	ribbon.border_color = SeLook.BRONZE
	ribbon.border_width_bottom = 2
	ribbon.skew = Vector2(0.13, 0)
	ribbon.set_content_margin_all(10)
	ribbon.content_margin_left = 22
	ribbon.content_margin_right = 22
	_prompt.add_theme_stylebox_override("normal", ribbon)
	bottom.add_child(_prompt)
	_banner = _label(46, SeCombatDisplay.GOLD)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 150
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.add_theme_color_override("font_outline_color", Color(SeLook.INK, 0.85))
	root.add_child(_banner)
	arena.round_started.connect(func(_i: int) -> void: announce())
	arena.round_won.connect(func(_i: int, _f: int) -> void: _banner_t = minf(_banner_t, 0.2))
	if not arena.duel:
		announce()
	_end = ColorRect.new()
	_end.color = Color(SeLook.INK, 0.5)
	_end.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end.hide()
	root.add_child(_end)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end.add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 20)
	panel.add_child(box)
	_title = _label(56, SeCombatDisplay.GOLD)
	box.add_child(_title)
	_stats = _label(21)
	box.add_child(_stats)
	_fame = _label(24, SeCombatDisplay.PALE)
	box.add_child(_fame)
	_again = _label(20, SeCombatDisplay.PALE)
	box.add_child(_again)


func _label(px: int, color: Color = SeCombatDisplay.IVORY) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	return label


func _theme() -> Theme:
	var th := (load("res://ui/theme.tres") as Theme).duplicate() as Theme
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "DejaVu Serif", "serif"])
	f.font_weight = 600
	th.default_font = f
	th.default_font_size = 22
	th.set_color("font_color", "Label", SeCombatDisplay.IVORY)
	th.set_constant("outline_size", "Label", 2)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(SeLook.INK, 0.94)
	plate.border_width_top = 2
	plate.border_width_bottom = 2
	plate.border_color = SeLook.BRONZE
	plate.set_content_margin_all(25)
	plate.shadow_size = 14
	plate.shadow_color = Color(SeLook.INK, 0.55)
	th.set_stylebox("panel", "PanelContainer", plate)
	for style: String in ["normal", "pressed", "hover", "focus"]:
		var button := StyleBoxFlat.new()
		button.bg_color = Color(SeLook.BRONZE, 0.1 if style == "normal" else 0.26)
		button.border_color = SeCombatDisplay.GOLD
		if style != "normal":
			button.border_width_left = 3
			button.border_width_right = 3
		th.set_stylebox(style, "Button", button)
		th.set_color("font_color" if style == "normal" else "font_" + style + "_color", "Button", SeCombatDisplay.IVORY)
	return th


## Runde ansagen (blendet von selbst aus).
func announce() -> void:
	_banner_t = 2.8
	_banner.text = tr("HUD_ROUND_LAST") if arena.run.is_last() else tr("HUD_ROUND") % [arena.run.index + 1, arena.run.count()]


func _t(key: String) -> String:
	return tr(key + "_PAD" if SeInput.pad else key)


func _hint() -> String:
	var g := arena.grab_here()
	if g != "":
		return _t("HUD_GRAB_" + g.to_upper())
	var here := arena.pickup_here()
	if here != "":
		return _t("HUD_PICKUP") % tr(String(SeWeapons.def(here)["name"]))
	if arena.crowd.can_gift() and arena.crowd.appeal_cd <= 0.0:
		return _t("HUD_APPEAL")
	if not arena.autoplay and arena.time < 12.0:
		return _t("HUD_MOVE" if arena.time < 4.0 else ("HUD_ATTACK" if arena.time < 8.0 else "HUD_LOCK"))
	return ""


func _process(delta: float) -> void:
	_banner_t = maxf(0.0, _banner_t - delta)
	_banner.modulate.a = minf(_banner_t * 1.6, 1.0)
	_post.set_shader_parameter("hurt", 1.0 - arena.player.hp / arena.player.max_hp)
	_post_rect.visible = SeQuality.current != 0
	if arena.result == "":
		_prompt.text = _hint() if arena.phase != SeArena.GIFT else ""
		_prompt.visible = not _prompt.text.is_empty()
		return
	if not _end.visible:
		_prompt.hide()
		_end.show()
		_title.text = tr("END_WON" if arena.result == "won" else "END_LOST").to_upper()
		_stats.text = tr("END_SCORE") % [int(arena.time / 60.0), int(arena.time) % 60, arena.kills,
			int(arena.stats["hits"]), int(arena.stats["parries"]), int(arena.stats["breaks"]), int(arena.stats["gifts"])]
		_banner.hide()
		_fame.visible = not arena.duel
		_fame.text = tr("END_RECORD") % arena.run.fame if arena.new_best else tr("END_FAME") % [arena.run.index + 1, arena.run.count(), arena.run.fame, SeRun.best()]
	_end.modulate.a = smoothstep(0.0, 0.42, arena.end_time)
	_again.text = _t("END_AGAIN")
	_again.modulate.a = smoothstep(1.0, 1.2, arena.end_time)
