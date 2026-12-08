shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform bool blur_enabled = true;
uniform float focus_y = 0.50;
uniform float focus_band = 0.18;
uniform float blur_strength = 3.2;
uniform float vignette_strength = 0.34;
uniform float night_mix = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	float dist_focus = abs(uv.y - focus_y);
	float blur_amt = blur_enabled ? smoothstep(focus_band, 0.52, dist_focus) * blur_strength : 0.0;

	vec4 col = texture(screen_texture, uv);
	if (blur_amt > 0.05) {
		vec2 o = px * blur_amt;
		vec4 sum = col * 0.24;
		sum += texture(screen_texture, uv + vec2( o.x,  0.0)) * 0.11;
		sum += texture(screen_texture, uv + vec2(-o.x,  0.0)) * 0.11;
		sum += texture(screen_texture, uv + vec2( 0.0,  o.y)) * 0.11;
		sum += texture(screen_texture, uv + vec2( 0.0, -o.y)) * 0.11;
		sum += texture(screen_texture, uv + vec2( o.x * 0.72,  o.y * 0.72)) * 0.08;
		sum += texture(screen_texture, uv + vec2(-o.x * 0.72,  o.y * 0.72)) * 0.08;
		sum += texture(screen_texture, uv + vec2( o.x * 0.72, -o.y * 0.72)) * 0.08;
		sum += texture(screen_texture, uv + vec2(-o.x * 0.72, -o.y * 0.72)) * 0.08;
		col = sum;
	}

	vec2 d = (uv - vec2(0.5)) * vec2(1.15, 1.0);
	float vig = 1.0 - smoothstep(0.36, 0.92, length(d)) * (vignette_strength + night_mix * 0.14);
	col.rgb *= vig;

	float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	col.rgb = mix(col.rgb, vec3(luma), 0.12);

	COLOR = vec4(col.rgb, 1.0);
}
