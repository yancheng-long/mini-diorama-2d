shader_type canvas_item;

// Directional Aim-Cone Peripheral Dark Mask (120 deg -> 45 deg smooth convergence):
// - Keeps the aiming sector crystal clear while smoothly darkening peripheral vision outside the cone
// - Preserves a soft personal awareness halo around the character so the player is never obscured
// - Adds ultra-subtle converging sight-edge rays along +/- half_angle for crisp tactical readability!

uniform vec2 u_origin_uv = vec2(0.5, 0.5);
uniform vec2 u_aim_dir = vec2(1.0, 0.0);
uniform float u_half_angle = 1.0472;    // rad: 60 deg (120 total) -> 22.5 deg (45 total)
uniform float u_mask_alpha = 0.0;       // 0.0 when hip-fire, smoothly eases -> 1.0 when aiming
uniform float u_aspect = 1.7778;

void fragment() {
	if (u_mask_alpha <= 0.002) {
		COLOR = vec4(0.0);
	} else {
		vec2 d = SCREEN_UV - u_origin_uv;
		d.x *= u_aspect;
		float dist = length(d);
		vec2 dir_px = d / max(dist, 0.0001);
		float cos_a = clamp(dot(dir_px, normalize(u_aim_dir)), -1.0, 1.0);
		float ang = acos(cos_a);

		// Soft personal halo right around the character so they stay 100% readable
		float near_keep = smoothstep(0.032, 0.115, dist);
		// Smooth feathered dark mask outside the aiming sector
		float outside = smoothstep(u_half_angle - 0.045, u_half_angle + 0.175, ang);
		float far_boost = mix(0.82, 1.0, smoothstep(0.12, 0.52, dist));
		float dark_a = outside * near_keep * far_boost * 0.72 * u_mask_alpha;

		// Subtle converging diegetic sight-boundary hairlines right along +/- u_half_angle
		float edge_band = exp(-pow((ang - u_half_angle) / 0.014, 2.0));
		float edge_dist = smoothstep(0.045, 0.11, dist) * (1.0 - smoothstep(0.28, 0.62, dist));
		float edge_a = edge_band * edge_dist * 0.24 * u_mask_alpha;

		vec3 mask_col = vec3(0.014, 0.020, 0.034);
		vec3 edge_col = vec3(0.92, 0.84, 0.62);
		float out_a = clamp(dark_a + edge_a, 0.0, 0.85);
		vec3 out_rgb = mix(mask_col, edge_col, clamp(edge_a / max(out_a, 0.001), 0.0, 1.0));
		COLOR = vec4(out_rgb, out_a);
	}
}
