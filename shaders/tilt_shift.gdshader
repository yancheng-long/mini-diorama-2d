shader_type canvas_item;

// Cinematic Miniature Tilt-Shift & Warm/Cool Split-Tone Post-Process:
// - Pronounced peripheral macro-lens blur (keeps center player area razor-sharp!)
// - Subtle cool-shadow / warm-highlight filmic split toning + vignette

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform bool blur_enabled = true;
uniform float focus_y = 0.50;
uniform float focus_band = 0.14;
uniform float blur_strength = 5.8;
uniform float vignette_strength = 0.36;
uniform float night_mix = 0.0;
uniform vec3 atmo_tint = vec3(1.0, 1.0, 1.0);

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE;

	// Combine vertical tilt-shift + subtle radial corner falloff so all outer edges softly blur
	vec2 centered = uv - vec2(0.5, focus_y);
	float vert_d = abs(centered.y);
	float rad_d = length(centered * vec2(0.82, 1.18));
	float dist_focus = mix(vert_d, rad_d, 0.55);
	float blur_amt = blur_enabled ? smoothstep(focus_band, 0.48, dist_focus) * blur_strength : 0.0;

	vec4 col = texture(screen_texture, uv);
	if (blur_amt > 0.08) {
		// Smooth 2-ring 13-tap bokeh blur kernel (single-pass, ultra-fast!)
		vec2 o1 = px * (blur_amt * 0.55);
		vec2 o2 = px * blur_amt;
		vec4 sum = col * 0.16;

		// Inner ring (4 cardinal)
		sum += texture(screen_texture, uv + vec2( o1.x,  0.0)) * 0.09;
		sum += texture(screen_texture, uv + vec2(-o1.x,  0.0)) * 0.09;
		sum += texture(screen_texture, uv + vec2( 0.0,  o1.y)) * 0.09;
		sum += texture(screen_texture, uv + vec2( 0.0, -o1.y)) * 0.09;

		// Outer ring (8 octants)
		sum += texture(screen_texture, uv + vec2( o2.x,  0.0)) * 0.06;
		sum += texture(screen_texture, uv + vec2(-o2.x,  0.0)) * 0.06;
		sum += texture(screen_texture, uv + vec2( 0.0,  o2.y)) * 0.06;
		sum += texture(screen_texture, uv + vec2( 0.0, -o2.y)) * 0.06;
		sum += texture(screen_texture, uv + vec2( o2.x * 0.72,  o2.y * 0.72)) * 0.06;
		sum += texture(screen_texture, uv + vec2(-o2.x * 0.72,  o2.y * 0.72)) * 0.06;
		sum += texture(screen_texture, uv + vec2( o2.x * 0.72, -o2.y * 0.72)) * 0.06;
		sum += texture(screen_texture, uv + vec2(-o2.x * 0.72, -o2.y * 0.72)) * 0.06;
		col = sum;
	}

	// Filmic warm-highlight / cool-shadow split toning (冷暖光质感!)
	float luma = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	vec3 shadow_tint = mix(vec3(0.86, 0.94, 1.12), vec3(0.76, 0.88, 1.18), night_mix);
	vec3 hi_tint = mix(vec3(1.08, 1.01, 0.92), vec3(1.14, 0.98, 0.84), night_mix);
	vec3 graded = col.rgb * mix(shadow_tint, hi_tint, smoothstep(0.12, 0.68, luma));
	graded *= mix(vec3(1.0), atmo_tint, 0.34);
	// Keep realistic post-apocalyptic restraint while preserving rich warm/cool contrast
	col.rgb = mix(graded, vec3(luma), 0.05);

	// Soft atmospheric vignette
	vec2 vd = (uv - vec2(0.5)) * vec2(1.12, 1.0);
	float vig = 1.0 - smoothstep(0.36, 0.94, length(vd)) * (vignette_strength + night_mix * 0.12);
	col.rgb *= vig;

	COLOR = vec4(col.rgb, 1.0);
}
