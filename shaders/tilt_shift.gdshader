shader_type canvas_item;

// The world is already composited here. The HUD is in a later canvas layer.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool blur_enabled = true;
uniform float focus_y = 0.50;
uniform float focus_band = 0.17;
uniform float blur_strength = 3.9;
uniform float vignette_strength = 0.31;
uniform float night_mix = 0.0;
uniform float mist = 0.0;
uniform float bloom_gain = 1.0;
uniform vec3 atmo_tint = vec3(1.0);
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

// Soft knee on local radiance, not a white overlay. A small amber emitter
// can bloom at night without turning blue ambient skylight into a veil.
vec3 spill(vec3 c, float threshold) {
	float peak = max(max(c.r, c.g), c.b);
	float luminance = dot(c, LUMA);
	float k = smoothstep(threshold, threshold + 0.33, mix(luminance, peak, 0.48));
	return c * k;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv - vec2(0.5, focus_y);
	float radial = length(centered * vec2(0.82, 1.18));
	float focus = mix(abs(centered.y), radial, 0.55);
	float radius = blur_enabled ? smoothstep(focus_band, 0.48, focus) * blur_strength : 0.0;
	vec3 col = textureLod(screen_texture, uv, 0.0).rgb;
	// Blend four broad, mip-filtered samples. Avoid repeated wire silhouettes
	// at the edge of the lens while keeping the player at native resolution.
	if (radius > 0.04) {
		float lod = log2(1.0 + radius * 0.83);
		vec2 o = SCREEN_PIXEL_SIZE * radius * 0.54;
		vec2 s = vec2(o.x, -o.y);
		vec3 soft = textureLod(screen_texture, uv + o, lod).rgb;
		soft += textureLod(screen_texture, uv - o, lod).rgb;
		soft += textureLod(screen_texture, uv + s, lod).rgb;
		soft += textureLod(screen_texture, uv - s, lod).rgb;
		col = mix(col, soft * 0.25, smoothstep(0.04, 1.6, radius));
	}

	float scale = clamp(log2(0.00138889 / SCREEN_PIXEL_SIZE.y), -0.7, 1.4);
	float knee = mix(0.57, 0.26, night_mix);
	vec3 small = textureLod(screen_texture, uv, 2.25 + scale).rgb;
	vec3 medium = textureLod(screen_texture, uv, 3.95 + scale).rgb;
	vec3 wide = textureLod(screen_texture, uv, 5.45 + scale).rgb;
	vec3 bloom = spill(small, knee) * 0.16 + spill(medium, knee - 0.055) * 0.26;
	bloom += spill(wide, knee - 0.095) * 0.21;
	bloom *= bloom_gain * (0.83 + 0.14 * night_mix + 0.16 * mist);

	// Preserve colored midtones, warm sun and cool shade. The toe is lifted
	// a little under moonlight to retain the worn detail of dark pavements.
	float luma = dot(col, LUMA);
	vec3 shadows = mix(vec3(0.91, 0.97, 1.085), vec3(0.84, 0.94, 1.105), night_mix);
	vec3 light = mix(vec3(1.075, 1.022, 0.93), vec3(1.125, 1.01, 0.865), night_mix);
	vec3 graded = col * mix(shadows, light, smoothstep(0.11, 0.68, luma));
	graded *= mix(vec3(1.0), atmo_tint, 0.30);
	graded = mix(graded, vec3(luma), 0.035);
	graded += vec3(0.007, 0.012, 0.019) * (0.46 + night_mix) * (1.0 - luma);
	// Soft screen blend leaves highlight texture visible at full exposure.
	graded += (1.0 - min(graded, vec3(1.0))) * bloom;
	vec2 vd = (uv - vec2(0.5)) * vec2(1.12, 1.0);
	float vig = 1.0 - smoothstep(0.36, 0.94, length(vd)) * (vignette_strength + night_mix * 0.10);
	COLOR = vec4(graded * vig, 1.0);
}
