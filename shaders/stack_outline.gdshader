shader_type canvas_item;

// Pure outer-contour silhouette outline for a flattened CanvasGroup of 2.5D sprite-stack slices:
// - Completely discards interior pixels (zero internal slice lines!)
// - Draws a crisp 1-pixel outer border strictly around the union of ALL slices of the stack.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 outline_color : source_color = vec4(0.98, 0.88, 0.46, 0.96);
uniform float thickness = 1.5;

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * thickness;
	float center_a = texture(screen_texture, SCREEN_UV).a;
	if (center_a > 0.1) {
		discard;
	}
	float max_n = 0.0;
	max_n = max(max_n, texture(screen_texture, SCREEN_UV + vec2( px.x,  0.0)).a);
	max_n = max(max_n, texture(screen_texture, SCREEN_UV + vec2(-px.x,  0.0)).a);
	max_n = max(max_n, texture(screen_texture, SCREEN_UV + vec2( 0.0,  px.y)).a);
	max_n = max(max_n, texture(screen_texture, SCREEN_UV + vec2( 0.0, -px.y)).a);
	max_n = max(max_n, texture(screen_texture, SCREEN_UV + vec2( px.x,  px.y)).a);
	max_n = max(max_n, texture(screen_texture, SCREEN_UV + vec2(-px.x,  px.y)).a);
	max_n = max(max_n, texture(screen_texture, SCREEN_UV + vec2( px.x, -px.y)).a);
	max_n = max(max_n, texture(screen_texture, SCREEN_UV + vec2(-px.x, -px.y)).a);
	if (max_n > 0.1) {
		COLOR = outline_color;
	} else {
		discard;
	}
}
