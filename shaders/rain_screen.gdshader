shader_type canvas_item;

// Single-Pass 3-Layer Parallax Silky Rain + Drifting Storm Mist + Soft Lightning Shader!
// Zero CPU particle overhead: renders Far, Mid & Near wind-slanted tapered rain streaks in 1 GPU draw call.

uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.0;
// Reuse the mip chain of the world before UI and weather compositing.
uniform sampler2D world_light : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec3 u_fall = vec3(0.0); // phase in grid cells, modulo 1024 on the CPU
uniform vec2 u_mist_offset = vec2(0.0);
uniform float u_wind = 0.22;              // Dynamic horizontal wind slant
uniform vec2 u_cam_pos = vec2(0.0, 0.0);  // Camera world position for true 3D parallax!
uniform float u_indoor_mix = 0.0;         // Softens foreground rain when player is inside RV/Shop
uniform float u_night_mix = 0.0;          // Tints rain cool moonlight-silver at night
uniform float u_lightning = 0.0;          // Occasional soft distant thunderstorm flash

float hash21(vec2 p) {
	p = fract(mod(p, vec2(1024.0)) * vec2(0.1031, 0.11369));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

// One parallax layer of crisp, wind-slanted, tapered rain streaks
float rain_layer(vec2 uv, float cols, float rows, float phase, float slant, float density_cut, float thickness, vec2 parallax_off) {
	vec2 p = uv + parallax_off;
	// Wind shear so streaks slant naturally
	p.x += (uv.y - 0.5) * slant;
	// The fractional position of a drop stays precise even after hours of play.
	vec2 grid = vec2(p.x * cols, p.y * rows - phase);
	vec2 cell = mod(floor(grid), vec2(1024.0));
	vec2 f = fract(grid);

	float h1 = hash21(cell);
	if (h1 < density_cut) {
		return 0.0;
	}
	float h2 = hash21(cell + vec2(19.7, 43.1));
	float h3 = hash21(cell + vec2(71.3, 11.9));

	// Slight per-column horizontal jitter & length variation
	float x_pos = 0.22 + h2 * 0.56;
	float dx = abs(f.x - x_pos);
	float streak_w = 1.0 - smoothstep(thickness * 0.25, thickness, dx);

	// Tapered raindrop streak: bright head at bottom (high f.y), silky fading tail upward!
	float len = 0.36 + h3 * 0.44;
	float y_start = 0.08 + (1.0 - len) * h2 * 0.6;
	float y_u = (f.y - y_start) / len;
	float in_y = step(0.0, y_u) * step(y_u, 1.0);
	// Softly tapered tail -> crisp luminous head
	float taper = pow(clamp(y_u, 0.0, 1.0), 1.65) * (1.0 - smoothstep(0.88, 1.0, y_u));

	return streak_w * in_y * taper * (0.65 + 0.35 * h3);
}

void fragment() {
	if (u_rain_intensity <= 0.005) {
		discard;
	}

	vec2 uv = UV;
	// Continuous subpixel travel prevents thin streaks blinking between texels.
	float slant = u_wind;
	vec2 cam_uv = u_cam_pos * 0.0018;

	// 1. Far drizzle layer (fine, slow, atmospheric depth)
	float r_far = rain_layer(uv, 138.0, 11.0, u_fall.x, slant * 0.85, mix(0.90, 0.62, u_rain_intensity), 0.14, cam_uv * 0.25);
	// 2. Mid primary rain layer (crisp, rhythmic)
	float r_mid = rain_layer(uv + vec2(0.37, 0.19), 90.0, 7.2, u_fall.y, slant, mix(0.92, 0.58, u_rain_intensity), 0.135, cam_uv * 0.55);
	// 3. Near foreground hero streaks (fast, longer, close to lens; softens when indoors)
	float r_near = rain_layer(uv + vec2(0.71, 0.53), 50.0, 4.4, u_fall.z, slant * 1.15, mix(0.94, 0.72, u_rain_intensity), 0.115, cam_uv * 0.95);

	float indoor_k = mix(1.0, 0.12, u_indoor_mix);
	float streaks = (r_far * 0.085 + r_mid * 0.15 + r_near * 0.19) * u_rain_intensity * indoor_k;

	// 4. Subtle drifting storm mist / humid air veil
	float mist_n = vnoise(uv * vec2(3.5, 2.2) + u_mist_offset + cam_uv * 0.35);
	float mist = (0.022 + mist_n * 0.067) * u_rain_intensity * mix(1.0, 0.35, u_indoor_mix);

	// Day rain = crisp silver-slate; Night rain = cool moonlight blue-silver
	vec3 streak_col = mix(vec3(0.78, 0.88, 0.96), vec3(0.58, 0.74, 0.94), u_night_mix);
	vec3 mist_col = mix(vec3(0.46, 0.56, 0.66), vec3(0.18, 0.26, 0.40), u_night_mix);

	// A drop crossing a light pool catches its color. Low-pass the scene so
	// individual windows and bits of moving pixel art do not imprint on rain.
	vec3 pool = textureLod(world_light, SCREEN_UV, 4.5).rgb;
	float peak = max(max(pool.r, pool.g), pool.b);
	float spill = smoothstep(0.18, 0.73, peak) * u_night_mix * (1.0 - u_indoor_mix);
	vec3 scatter = pool / max(0.1, peak);
	streak_col = mix(streak_col, vec3(0.40) + scatter * 0.86, spill);
	streaks *= 1.0 + 0.68 * spill;
	mist_col = mix(mist_col, scatter, 0.72 * spill);

	// Straight alpha. Apply coverage only once in the canvas blend.
	float flash = u_lightning * mix(0.105, 0.045, u_indoor_mix);
	float coverage = streaks + mist + flash;
	vec3 radiance = streak_col * streaks + mist_col * mist + vec3(0.76, 0.86, 1.0) * flash;
	COLOR = vec4(radiance / max(coverage, 0.00001), min(coverage, 0.68));
}
