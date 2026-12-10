shader_type canvas_item;

// Single-Pass 3-Layer Parallax Silky Rain + Drifting Storm Mist + Soft Lightning Shader!
// Zero CPU particle overhead: renders Far, Mid & Near wind-slanted tapered rain streaks in 1 GPU draw call.

uniform float u_rain_intensity : hint_range(0.0, 1.0) = 0.0;
uniform float u_wind = 0.22;              // Dynamic horizontal wind slant
uniform vec2 u_cam_pos = vec2(0.0, 0.0);  // Camera world position for true 3D parallax!
uniform float u_indoor_mix = 0.0;         // Softens foreground rain when player is inside RV/Shop
uniform float u_night_mix = 0.0;          // Tints rain cool moonlight-silver at night
uniform float u_lightning = 0.0;          // Occasional soft distant thunderstorm flash

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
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
float rain_layer(vec2 uv, float cols, float rows, float speed, float slant, float density_cut, float thickness, vec2 parallax_off, float t) {
	vec2 p = uv + parallax_off;
	// Wind shear so streaks slant naturally
	p.x += p.y * slant;
	// Vertical fall
	p.y -= t * speed;

	vec2 grid = vec2(p.x * cols, p.y * rows);
	vec2 cell = floor(grid);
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
	float streak_w = smoothstep(thickness, thickness * 0.25, dx);

	// Tapered raindrop streak: bright head at bottom (high f.y), silky fading tail upward!
	float len = 0.36 + h3 * 0.44;
	float y_start = 0.08 + (1.0 - len) * h2 * 0.6;
	float y_u = (f.y - y_start) / len;
	float in_y = step(0.0, y_u) * step(y_u, 1.0);
	// Softly tapered tail -> crisp luminous head
	float taper = pow(clamp(y_u, 0.0, 1.0), 1.65) * smoothstep(1.0, 0.88, y_u);

	return streak_w * in_y * taper * (0.65 + 0.35 * h3);
}

void fragment() {
	if (u_rain_intensity <= 0.005) {
		discard;
	}

	vec2 uv = UV;
	// Subtle pixel-art resolution quantization (640x360 half-res crispness, silky at 60fps!)
	vec2 q_uv = floor(uv * vec2(640.0, 360.0)) / vec2(640.0, 360.0);
	float t = TIME;
	float slant = u_wind;
	vec2 cam_uv = u_cam_pos * 0.0018;

	// 1. Far drizzle layer (fine, slow, atmospheric depth)
	float r_far = rain_layer(q_uv, 138.0, 11.0, 1.55, slant * 0.85, mix(0.90, 0.62, u_rain_intensity), 0.14, cam_uv * 0.25, t);
	// 2. Mid primary rain layer (crisp, rhythmic)
	float r_mid = rain_layer(q_uv + vec2(0.37, 0.19), 90.0, 7.2, 2.35, slant, mix(0.92, 0.58, u_rain_intensity), 0.135, cam_uv * 0.55, t);
	// 3. Near foreground hero streaks (fast, longer, close to lens; softens when indoors)
	float r_near = rain_layer(q_uv + vec2(0.71, 0.53), 50.0, 4.4, 3.45, slant * 1.15, mix(0.94, 0.72, u_rain_intensity), 0.115, cam_uv * 0.95, t);

	float indoor_k = mix(1.0, 0.26, u_indoor_mix);
	float streaks = (r_far * 0.28 + r_mid * 0.46 + r_near * 0.58 * indoor_k) * u_rain_intensity;

	// 4. Subtle drifting storm mist / humid air veil
	float mist_n = vnoise(uv * vec2(3.5, 2.2) + vec2(t * 0.09, t * 0.03) + cam_uv * 0.35);
	float mist = mist_n * 0.075 * u_rain_intensity * mix(1.0, 0.35, u_indoor_mix);

	// Day rain = crisp silver-slate; Night rain = cool moonlight blue-silver
	vec3 streak_col = mix(vec3(0.78, 0.88, 0.96), vec3(0.58, 0.74, 0.94), u_night_mix);
	vec3 mist_col = mix(vec3(0.46, 0.56, 0.66), vec3(0.18, 0.26, 0.40), u_night_mix);

	vec3 final_col = streak_col * streaks + mist_col * mist + vec3(0.82, 0.90, 1.0) * (u_lightning * 0.28);
	float final_a = clamp(streaks * 0.88 + mist + u_lightning * 0.22, 0.0, 0.85);

	COLOR = vec4(final_col, final_a);
}
