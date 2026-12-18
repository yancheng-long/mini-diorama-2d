shader_type canvas_item;
render_mode unshaded;
uniform sampler2D field : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	// Draw exactly the outside pixel. The alpha is the per-item envelope,
	// never the number of slices or the original material's brightness.
	vec4 center = texture(field, SCREEN_UV);
	float rank = center.a > 0.5 ? floor((center.b * 255.0 + 0.5) / 64.0) : -1.0;
	vec4 best = vec4(0.0);
	for (int j = -1; j <= 1; ++j) {
		for (int i = -1; i <= 1; ++i) {
			vec4 tap = texture(field, SCREEN_UV + vec2(float(i), float(j)) * SCREEN_PIXEL_SIZE);
			if (tap.a > 0.5 && tap.b > best.b && floor((tap.b * 255.0 + 0.5) / 64.0) > rank) { best = tap; }
		}
	}
	float strength = mod(floor(best.b * 255.0 + 0.5), 64.0) / 63.0;
	if (strength <= 0.0) { discard; }
	vec2 bits = floor(best.rg * 255.0 + 0.5);
	vec3 rgb = vec3(floor(bits.x / 8.0), mod(bits.x, 8.0) * 8.0 + floor(bits.y / 32.0), mod(bits.y, 32.0));
	COLOR = vec4(rgb / vec3(31.0, 63.0, 31.0), strength);
}
