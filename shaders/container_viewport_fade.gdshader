shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_nearest;
uniform vec4 u_view_rect = vec4(0.0, 0.0, 1280.0, 720.0); // (x0, y0, x1, y1) in viewport pixels
uniform vec2 u_vp_size = vec2(1280.0, 720.0);
uniform float u_fade_px = 136.0;

void fragment() {
	vec4 c = textureLod(screen_texture, SCREEN_UV, 0.0);
	if (c.a > 0.0001) {
		c.rgb /= c.a;
	}
	vec2 px = SCREEN_UV * u_vp_size;
	float dx = max(u_view_rect.x - px.x, max(0.0, px.x - u_view_rect.z));
	float dy = max(u_view_rect.y - px.y, max(0.0, px.y - u_view_rect.w));
	float dist = length(vec2(dx, dy));
	float vis = 1.0;
	if (dist > 0.0) {
		float t = clamp(dist / max(1.0, u_fade_px), 0.0, 1.0);
		// Smoothly fade overflow from translucent right outside the main viewport to 0.0
		vis = pow(1.0 - t, 1.5) * 0.78;
	}
	COLOR = vec4(c.rgb, c.a * vis);
}
