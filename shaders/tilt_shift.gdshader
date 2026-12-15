shader_type canvas_item;

// The world is already composited here. The HUD is in a later canvas layer.
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform bool blur_enabled = true;
uniform float focus_amount : hint_range(0.0, 1.0) = 1.0;
uniform vec4 lens_camera; // projected center, half extents
uniform vec2 lens_down = vec2(0.0, 1.0);
uniform vec3 lens_actor;
uniform float lens_indoor = 0.0;
const int MAX_BLOCKS = 16;
uniform int block_count = 0;
uniform vec4 blocks[MAX_BLOCKS];
uniform vec4 planes[MAX_BLOCKS]; // height, X slope, screen center X and half-width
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

// Intersect a parallel sight line with the visible buildings only. The
// upper intersection is either a roof or a point partway up the facade.
// All depths are continuous world heights, including half-storey landings.
float focus_radius(vec2 uv) {
	vec2 p = (uv - 0.5) * lens_camera.zw * 2.0;
	vec2 right = vec2(lens_down.y, -lens_down.x);
	vec2 projected = lens_camera.xy + right * p.x + lens_down * p.y;
	vec2 ray = mix(vec2(-1.0), vec2(1.0), step(vec2(0.0), lens_down)) / max(vec2(0.0001), abs(lens_down));
	float z = 0.0;
	for (int i = 0; i < MAX_BLOCKS; i++) {
		if (i >= block_count) { break; }
		// Adjacent pixels usually skip the same buildings. The projected
		// width is also a stable edge ramp when looking along a facade.
		vec4 plane = planes[i];
		float margin = plane.w - abs(p.x - plane.z);
		if (margin <= 0.0) { continue; }
		vec2 a = (blocks[i].xy - projected) * ray;
		vec2 b = (blocks[i].zw - projected) * ray;
		vec2 enter = min(a, b);
		vec2 leave = max(a, b);
		float top = min(plane.x + plane.y * projected.x, min(leave.x, leave.y));
		float thickness = top - max(max(enter.x, enter.y), 0.0);
		z = max(z, top * smoothstep(0.0, 3.5, min(thickness, margin)));
	}
	vec2 delta = projected - lens_actor.xy + lens_down * (lens_actor.z + 9.0);
	vec2 local = vec2(dot(delta, right), dot(delta, lens_down));
	vec2 frame = local / max(2.0 * lens_camera.zw, vec2(1.0));
	float field = length(frame * vec2(0.80, 1.12));
	float edge = smoothstep(mix(0.19, 0.13, lens_indoor), 0.55, field);
	float levels = abs(z - (lens_actor.z + 10.0));
	float vertical = smoothstep(12.0, 111.0, levels);
	float r = edge * mix(2.65, 3.45, lens_indoor) + vertical * (2.15 - edge * 1.3);
	return min(3.9, r) * smoothstep(24.0, 57.0, length(local));
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float radius = blur_enabled ? focus_radius(uv) * focus_amount : 0.0;
	// Keep the optical radius relative to the game's 720-line design
	// canvas. Changing the window size must not pull the scene into focus.
	float size_ratio = clamp(1.0 / (720.0 * SCREEN_PIXEL_SIZE.y), .62, 2.64);
	float scale = log2(size_ratio);
	vec3 col = textureLod(screen_texture, uv, 0.0).rgb;
	// Blend four broad, mip-filtered samples. Avoid repeated wire silhouettes
	// at the edge of the lens while keeping the player at native resolution.
	if (radius > 0.04) {
		float lod = max(0.0, log2(1.0 + radius * 0.83) + scale);
		vec2 o = SCREEN_PIXEL_SIZE * (radius * size_ratio * 0.54);
		vec2 s = vec2(o.x, -o.y);
		vec3 soft = textureLod(screen_texture, uv + o, lod).rgb;
		soft += textureLod(screen_texture, uv - o, lod).rgb;
		soft += textureLod(screen_texture, uv + s, lod).rgb;
		soft += textureLod(screen_texture, uv - s, lod).rgb;
		col = mix(col, soft * 0.25, smoothstep(0.04, 1.6, radius));
	}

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
