shader_type canvas_item;
// Über dem ganzen Bild (allein). Zu zweit: post_half.gdshader.
#include "post.gdshaderinc"

uniform sampler2D screen : hint_screen_texture, filter_nearest;  // ohne Mipmaps: sonst baut Godot jedes Bild eine Mip-Kette

void fragment() {
	COLOR = vec4(grade(texture(screen, SCREEN_UV).rgb, UV, SCREEN_UV * 731.0 + TIME), 1.0);
}
