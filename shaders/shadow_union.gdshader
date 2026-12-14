shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/clouds.gdshaderinc"

// A CanvasGroup contains all projected slices together. Filter the union once
// to keep translucent edges from accumulating once per sprite layer.
uniform sampler2D silhouettes : hint_screen_texture, repeat_disable, filter_linear;
uniform float u_penumbra = 1.3;
varying vec2 world_xy;

void vertex() {
	world_xy = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 d = SCREEN_PIXEL_SIZE * u_penumbra;
	float mask = texture(silhouettes, SCREEN_UV).a * 0.32;
	mask += texture(silhouettes, SCREEN_UV + d).a * 0.17;
	mask += texture(silhouettes, SCREEN_UV - d).a * 0.17;
	mask += texture(silhouettes, SCREEN_UV + vec2(d.x, -d.y)).a * 0.17;
	mask += texture(silhouettes, SCREEN_UV + vec2(-d.x, d.y)).a * 0.17;
	if (mask < 0.002) { discard; }
	float transmission = 1.0 - cloud_cover(world_xy) * 0.76;
	COLOR = vec4(0.024, 0.033, 0.058, COLOR.a * mask * transmission);
}
