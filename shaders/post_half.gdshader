shader_type canvas_item;
// Direkt auf einer Bildhälfte (Koop): spart gegenüber post.gdshader die Kopie des Bildschirms.
#include "post.gdshaderinc"

void fragment() {
	COLOR = vec4(grade(texture(TEXTURE, UV).rgb, UV, SCREEN_UV * 731.0 + TIME), 1.0);
}
