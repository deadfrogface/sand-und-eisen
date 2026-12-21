class_name SeQuality
extends RefCounted
## Grafikstufen: 0 niedrig, 1 mittel, 2 hoch. Ohne gespeicherte Wahl: eingebaute Grafik (Laptop) → mittel, sonst hoch.
## F10 wechselt im Spiel, gespeichert in user://grafik.cfg.
## Stufe hoch: Forward+ mit allen Effekten. mittel/niedrig: Mobile-Renderer, kleinere Auflösung bilinear, harte/weiche
## Schatten in 2 Stufen, ohne Glanz; niedrig zusätzlich ohne Bildschirm-Shader. Messen: tools/bench.tscn.

const NAMES: Array[String] = ["niedrig", "mittel", "hoch"]
const FILE := "user://grafik.cfg"

## zuletzt angewandte Stufe (−1 = noch keine); HUD blendet danach den Bildschirm-Shader aus
static var current := -1


static func auto() -> int:
	return 1 if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU else 2


static func level() -> int:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) == OK:
		var v := int(cfg.get_value("grafik", "stufe", -1))
		if v >= 0 and v < NAMES.size():
			return v
	return auto()


## Renderer je Stufe: „hoch“ braucht Forward+ (SSAO, SSIL, Volumen-Staub), sonst ist der Mobile-Renderer auf
## Laptop-Grafik rund 20 % schneller. Der Renderer steht beim Start fest – Wechsel nur mit Neustart.
static func method_for(lv: int) -> String:
	return "forward_plus" if lv >= 2 else "mobile"


static func needs_restart(lv: int) -> bool:
	return RenderingServer.get_current_rendering_method() != method_for(lv)


## Beim Spielstart: läuft der falsche Renderer, mit dem richtigen neu starten. Rückgabe true = Spiel beendet sich gleich.
static func ensure_renderer(tree: SceneTree) -> bool:
	if DisplayServer.get_name() == "headless" or Engine.is_editor_hint() or not needs_restart(level()):
		return false
	OS.set_restart_on_exit(true, PackedStringArray(["--rendering-method", method_for(level())]))
	tree.quit()
	return true


static func save(lv: int) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("grafik", "stufe", lv)
	cfg.save(FILE)


## Stufe auf Bild, Umgebung und Sonne anwenden. Teuer sind auf schwacher Grafik vor allem Volumen-Staub, SSIL, SSAO
## und MSAA; mittel/niedrig rechnen in kleinerer Auflösung und skalieren bilinear hoch.
static func apply(vp: Viewport, e: Environment, sun: DirectionalLight3D, lv: int) -> void:
	current = lv
	var high := lv >= 2 and RenderingServer.get_current_rendering_method() == "forward_plus"
	e.ssil_enabled = high
	e.ssao_enabled = high
	e.volumetric_fog_enabled = high
	e.glow_enabled = high
	# ohne Volumen-Staub etwas mehr einfacher Dunst, damit die Tiefe bleibt
	e.fog_density = 0.003 if high else 0.0045
	# jede Schattenstufe zeichnet die Szene noch einmal
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if high else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = [26.0, 32.0, 40.0][lv] as float
	RenderingServer.global_shader_parameter_set("se_detail", 1.0 if high else 0.0)
	# Schattenfilter kostet in jedem beleuchteten Pixel; das Schattenbild wird jedes Bild neu gezeichnet
	RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_HARD,
		RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][lv] as RenderingServer.ShadowQuality)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_HARD if lv < 2 else RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 8192][lv] as int, true)
	if vp == null:
		return
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X][lv] as Viewport.AnisotropicFiltering
	vp.msaa_3d = Viewport.MSAA_2X if high else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if high else Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = [0.67, 0.75, 1.0][lv] as float
