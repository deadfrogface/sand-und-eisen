extends SceneTree
## Backt die Rauschtextur für alle Shader (assets/textures/noise.png, nahtlos, 512 px = 64 Einheiten).
## R: fbm (3 Oktaven), G: einfaches Rauschen, B: grobes fbm, A: Zufallswert je Pixel.
## godot --headless --path . -s res://tools/bake_noise.gd

const SIZE := 512


func _init() -> void:
	var chans: Array[Image] = []
	for c in 3:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC if c == 1 else FastNoiseLite.TYPE_PERLIN
		n.seed = 11 + c * 7
		n.frequency = (64.0 if c != 2 else 16.0) / SIZE
		n.fractal_type = FastNoiseLite.FRACTAL_NONE if c == 1 else FastNoiseLite.FRACTAL_FBM
		n.fractal_octaves = 3
		chans.append(n.get_seamless_image(SIZE, SIZE, false, false, 0.12, true))
	var out := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for y in SIZE:
		for x in SIZE:
			out.set_pixel(x, y, Color(chans[0].get_pixel(x, y).r, chans[1].get_pixel(x, y).r, chans[2].get_pixel(x, y).r, rng.randf()))
	out.save_png("res://assets/textures/noise.png")
	print("NOISE: ok")
	quit()
