class_name SeHud
extends CanvasLayer
## Anzeige: Leben, Waffe mit Haltbarkeit, Schild, Gunst der Menge (Marke bei „Geschenk“), Gegner übrig, Meldungen,
## Aufheben-Hinweis, Steuerung am Anfang, Ende mit Werten. Darunter der Stil-Shader (Vignette, warme Farbe, Korn).

var arena: SeArena
var _hp: ProgressBar
var _weapon: Label
var _dur: ProgressBar
var _shield: Label
var _sdur: ProgressBar
var _favor: ProgressBar
var _favor_label: Label
var _helm: Label
var _left: Label
var _msg: Label
var _prompt: Label
var _help: PanelContainer
var _end: PanelContainer
var _end_title: Label
var _end_text: Label
var _post: ShaderMaterial
var _post_rect: ColorRect
var _help_label: Label
var ui_theme: Theme  # auch fürs Pausenmenü


func _ready() -> void:
	layer = 1
	var post_layer := CanvasLayer.new()
	post_layer.layer = 0
	add_child(post_layer)
	var post := ColorRect.new()
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_post = ShaderMaterial.new()
	_post.shader = load("res://shaders/post.gdshader")
	post.material = _post
	_post_rect = post
	post_layer.add_child(post)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_theme = _theme()
	root.theme = ui_theme
	add_child(root)
	var tl := VBoxContainer.new()
	tl.position = Vector2(24, 20)
	tl.custom_minimum_size.x = 300
	root.add_child(tl)
	tl.add_child(_label(tr("HUD_LIFE")))
	_hp = _bar(Color("a8322a"))
	tl.add_child(_hp)
	_weapon = _label("")
	tl.add_child(_weapon)
	_dur = _bar(Color("c9c2b0"))
	tl.add_child(_dur)
	_shield = _label("")
	tl.add_child(_shield)
	_sdur = _bar(Color("7a4b26"))
	tl.add_child(_sdur)
	_helm = _label("")
	tl.add_child(_helm)
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.custom_minimum_size.x = 420
	top.position = Vector2(-210, 20)
	root.add_child(top)
	_favor_label = _label(tr("HUD_FAVOR"))
	_favor_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_favor_label)
	_favor = _bar(Color("e8b04a"))
	top.add_child(_favor)
	_left = _label("")
	_left.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_left.position = Vector2(-220, 20)
	_left.custom_minimum_size.x = 200
	_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_left)
	_msg = _label("")
	_msg.set_anchors_preset(Control.PRESET_CENTER)
	_msg.custom_minimum_size = Vector2(800, 60)
	_msg.position = Vector2(-400, -200)
	_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_msg.add_theme_font_size_override("font_size", 34)
	_msg.add_theme_color_override("font_color", Color("f0c766"))
	_msg.add_theme_constant_override("outline_size", 8)
	root.add_child(_msg)
	_prompt = _label("")
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.custom_minimum_size = Vector2(600, 40)
	_prompt.position = Vector2(-300, -120)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_prompt)
	_help = PanelContainer.new()
	_help.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_help.position = Vector2(24, -230)
	var hl := _label(_t("HUD_HELP"))
	_help_label = hl
	_help.add_child(hl)
	root.add_child(_help)
	_end = PanelContainer.new()
	_end.set_anchors_preset(Control.PRESET_CENTER)
	_end.custom_minimum_size = Vector2(520, 260)
	_end.position = Vector2(-260, -130)
	var ev := VBoxContainer.new()
	_end.add_child(ev)
	_end_title = _label("")
	_end_title.add_theme_font_size_override("font_size", 56)
	_end_title.add_theme_color_override("font_color", Color("e2b45a"))
	_end_title.add_theme_constant_override("outline_size", 8)
	_end.add_theme_stylebox_override("panel", _plate(Color(0.09, 0.05, 0.04, 0.9), 3, 26.0))
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_title)
	_end_text = _label("")
	_end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_text)
	_end.visible = false
	root.add_child(_end)


## Text mit Controller-Variante (<KEY>_PAD), wenn zuletzt der Controller benutzt wurde.
func _t(key: String) -> String:
	if SeInput.pad:
		var k := key + "_PAD"
		var s := tr(k)
		if s != k:
			return s
	return tr(key)


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l


## Balken als schräger Pinselstrich mit Bronzerahmen und Tuscheschatten.
func _bar(c: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 18)
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = c
	fill.skew = Vector2(0.35, 0)
	fill.border_width_top = 3
	fill.border_color = c.lightened(0.25)
	fill.border_blend = true
	b.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.09, 0.05, 0.04, 0.82)
	bg.skew = Vector2(0.35, 0)
	bg.set_border_width_all(2)
	bg.border_color = SeLook.BRONZE
	bg.shadow_color = Color(0.05, 0.02, 0.01, 0.6)
	bg.shadow_size = 3
	bg.shadow_offset = Vector2(2, 3)
	bg.expand_margin_left = 2
	bg.expand_margin_right = 2
	bg.expand_margin_top = 2
	bg.expand_margin_bottom = 2
	b.add_theme_stylebox_override("background", bg)
	return b


## Tafel: dunkle Tusche, doppelter Bronzerand (innen dunkler), leicht abgerundet.
func _plate(c: Color, border: int, margin: float) -> StyleBoxFlat:
	var p := StyleBoxFlat.new()
	p.bg_color = c
	p.set_border_width_all(border)
	p.border_color = SeLook.BRONZE
	p.set_corner_radius_all(3)
	p.shadow_color = Color(0.05, 0.02, 0.01, 0.55)
	p.shadow_size = 10
	p.content_margin_left = margin
	p.content_margin_right = margin
	p.content_margin_top = margin * 0.7
	p.content_margin_bottom = margin * 0.7
	return p


## Schrift mit Serifen (in Windows vorhanden, sonst Ersatz), Rest wie ui/theme.tres.
func _theme() -> Theme:
	var th := (load("res://ui/theme.tres") as Theme).duplicate() as Theme
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "serif"])
	f.font_weight = 600
	th.default_font = f
	th.default_font_size = 22
	th.set_color("font_color", "Label", Color("f1e4c6"))
	th.set_constant("outline_size", "Label", 6)
	th.set_stylebox("panel", "PanelContainer", _plate(Color(0.09, 0.05, 0.04, 0.84), 2, 18.0))
	return th


func _process(_delta: float) -> void:
	if arena == null or arena.player == null:
		return
	var p := arena.player
	_hp.value = 100.0 * p.hp / p.max_hp
	_weapon.text = tr(String(p.weapon.def()["name"]))
	_dur.visible = not p.weapon.unbreakable()
	_dur.value = 100.0 * p.weapon.ratio()
	_shield.visible = p.shield != null
	_sdur.visible = p.shield != null
	if p.shield != null:
		_shield.text = tr("WEAPON_SHIELD")
		_sdur.value = 100.0 * p.shield.ratio()
	_favor.value = arena.crowd.favor
	var boost := arena.crowd.boost_t > 0.0
	_favor_label.text = tr("HUD_BOOST") if boost else tr("HUD_FAVOR")
	_favor.modulate = Color(1.3, 1.15, 0.8) if boost else Color.WHITE
	var hm := SeGore.helmet_max(p.look)
	_helm.visible = hm > 0.0
	_helm.text = "%s %d %%" % [tr("HUD_HELMET"), roundi(100.0 * maxf(p.helmet, 0.0) / hm)] if hm > 0.0 else ""
	_left.text = tr("HUD_LEFT") % arena.alive_enemies().size()
	_msg.text = arena.message if arena.message_t > 0.0 else ""
	_msg.modulate.a = clampf(arena.message_t, 0.0, 1.0)
	var here := arena.pickup_here()
	var g := arena.grab_here()
	if g != "":
		_prompt.text = _t("HUD_GRAB_" + g.to_upper())
	elif here != "":
		_prompt.text = _t("HUD_PICKUP") % tr(String(SeWeapons.def(here)["name"]))
	elif arena.crowd.can_gift() and arena.crowd.appeal_cd <= 0.0:
		_prompt.text = _t("HUD_APPEAL")
	else:
		_prompt.text = ""
	_help.visible = arena.time < 12.0 and not arena.autoplay
	if _help.visible:
		_help_label.text = _t("HUD_HELP")
	_post.set_shader_parameter("hurt", 1.0 - p.hp / p.max_hp)
	_post_rect.visible = SeQuality.current != 0
	if arena.result != "":
		_end.visible = true
		_end_title.text = tr("END_WON") if arena.result == "won" else tr("END_LOST")
		_end_text.text = _t("END_STATS") % [arena.kills, int(arena.stats["hits"]), int(arena.stats["parries"]), int(arena.stats["breaks"]), int(arena.stats["gifts"])]
