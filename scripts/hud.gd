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
var _left: Label
var _msg: Label
var _prompt: Label
var _help: PanelContainer
var _end: PanelContainer
var _end_title: Label
var _end_text: Label
var _post: ShaderMaterial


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
	post_layer.add_child(post)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.custom_minimum_size.x = 420
	top.position = Vector2(-210, 20)
	root.add_child(top)
	var fl := _label(tr("HUD_FAVOR"))
	fl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(fl)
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
	_msg.add_theme_font_size_override("font_size", 30)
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
	var hl := _label(tr("HUD_HELP"))
	_help.add_child(hl)
	root.add_child(_help)
	_end = PanelContainer.new()
	_end.set_anchors_preset(Control.PRESET_CENTER)
	_end.custom_minimum_size = Vector2(520, 260)
	_end.position = Vector2(-260, -130)
	var ev := VBoxContainer.new()
	_end.add_child(ev)
	_end_title = _label("")
	_end_title.add_theme_font_size_override("font_size", 44)
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_title)
	_end_text = _label("")
	_end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ev.add_child(_end_text)
	_end.visible = false
	root.add_child(_end)


func _label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	return l


func _bar(c: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(0, 16)
	b.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = c
	b.add_theme_stylebox_override("fill", fill)
	return b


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
	_left.text = tr("HUD_LEFT") % arena.alive_enemies().size()
	_msg.text = arena.message if arena.message_t > 0.0 else ""
	_msg.modulate.a = clampf(arena.message_t, 0.0, 1.0)
	var here := arena.pickup_here()
	_prompt.text = tr("HUD_PICKUP") % tr(String(SeConfig.weapon(here)["name"])) if here != "" else ""
	_help.visible = arena.time < 12.0 and not arena.autoplay
	_post.set_shader_parameter("hurt", 1.0 - p.hp / p.max_hp)
	if arena.result != "":
		_end.visible = true
		_end_title.text = tr("END_WON") if arena.result == "won" else tr("END_LOST")
		_end_text.text = tr("END_STATS") % [arena.kills, int(arena.stats["hits"]), int(arena.stats["parries"]), int(arena.stats["breaks"]), int(arena.stats["gifts"])]
