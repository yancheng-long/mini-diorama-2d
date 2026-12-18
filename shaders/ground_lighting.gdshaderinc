
// Real-time 2.5D lighting + Physically Grounded Rain Effects:
// - Porous asphalt/concrete: raindrops leave SMALL DARK WET DOTS that slowly fade back to lighter tone!
// - Standing puddles ONLY: delicate concentric water ripples + glossy sky/streetlight/headlight sheen!
// - Zero extra draw calls, zero CPU overhead.

#include "res://shaders/clouds.gdshaderinc"
#ifdef HAND_SURFACE
#include "res://shaders/hand_finish.gdshaderinc"
#endif
uniform vec2 u_up_dir = vec2(0.0, -1.0);
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

const int MAX_LIGHTS = 16;
const int MAX_DARK_Z = 8;

uniform vec3 u_sun_dir = vec3(0.55, 0.35, 0.75);
uniform vec3 u_sun_color = vec3(1.10, 0.92, 0.74);
uniform vec3 u_ambient_color = vec3(0.38, 0.40, 0.46);

uniform int u_light_count = 0;
uniform vec4 u_light_pos[MAX_LIGHTS];
uniform vec4 u_light_col[MAX_LIGHTS];
uniform vec2 u_light_dir[MAX_LIGHTS];

uniform int u_dark_z_count = 0;
uniform vec4 u_dark_z_pos[MAX_DARK_Z];
uniform vec2 u_dark_z_dir[MAX_DARK_Z];

uniform float u_weather_time = 0.0;
uniform float u_rain_intensity = 0.0;
uniform float u_wetness = 0.0;
uniform vec4 u_shop_rect = vec4(88.0, -165.0, 88.0, 60.0); // Indoor shop floor stays dry!

// Unified Rotated-Frame Wall/Window Occupancy Map (Street + Convenience Store + RV Floor!)
uniform sampler2D u_occ_map : filter_nearest, repeat_disable;
uniform vec2 u_occ_origin = vec2(0.0, 0.0);
uniform vec2 u_occ_ax = vec2(1.0, 0.0);
uniform vec2 u_occ_ay = vec2(0.0, 1.0);
uniform vec2 u_occ_size = vec2(1.0, 1.0);
uniform vec4 u_occ_params = vec4(0.0, 0.0, 2.0, 0.0); // floor, ceiling, step, active
uniform vec3 u_player_pos = vec3(0.0);

varying vec2 v_world_pos;

float sample_occ(vec2 world_xy) {
	vec2 rel = world_xy - u_occ_origin;
	vec2 loc = vec2(dot(rel, u_occ_ax), dot(rel, u_occ_ay));
	vec2 uv = loc / max(u_occ_size, vec2(1.0));
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(u_occ_map, uv).r;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// 1. Porous ground dark raindrop impact dots: darkens on impact, then slowly fades back to lighter ground!
float rain_dark_dots(vec2 wp, float t, float scale) {
	vec2 gp = wp / scale;
	vec2 cell = floor(gp);
	vec2 f = fract(gp);
	float h = hash21(cell);
	float h2 = hash21(cell + vec2(31.7, 14.3));
	if (h < 0.28) {
		return 0.0;
	}
	float phase = fract(t * (0.48 + h2 * 0.36) + h * 9.73);
	vec2 center = vec2(0.22 + h * 0.56, 0.22 + h2 * 0.56);
	float d = length(f - center);
	// Small crisp wet dot (radius ~0.13..0.22 of cell) that spreads slightly then slowly evaporates/fades back to light!
	float rad = 0.11 + smoothstep(0.0, 0.18, phase) * 0.08;
	float spot = 1.0 - smoothstep(rad * 0.35, rad, d);
	float appear = smoothstep(0.0, 0.05, phase);
	float fade_back = pow(1.0 - phase, 1.75);
	return spot * appear * fade_back;
}

// 2. Standing puddle ripples ONLY: fine, delicate concentric wave rings inside pooled water!
float puddle_ripples(vec2 wp, float t, float scale) {
	vec2 gp = wp / scale;
	vec2 cell = floor(gp);
	vec2 f = fract(gp);
	float h = hash21(cell);
	float h2 = hash21(cell + vec2(17.3, 9.1));
	if (h < 0.45) {
		return 0.0;
	}
	float phase = fract(t * (0.78 + h2 * 0.42) + h * 7.13);
	vec2 center = vec2(0.26 + h * 0.48, 0.26 + h2 * 0.48);
	float d = length(f - center);
	float rad = phase * 0.40;
	// Delicate thin meniscus ring (never oversized cartoon circles)
	float ring = (1.0 - smoothstep(0.0, 0.036, abs(d - rad)));
	float ring2 = (1.0 - smoothstep(0.0, 0.026, abs(d - rad * 0.58))) * 0.42;
	float fade = (1.0 - phase) * (1.0 - phase) * smoothstep(0.0, 0.07, phase);
	return (ring + ring2) * fade;
}

#ifdef HAND_SURFACE
uniform sampler2D hand_grass : filter_nearest, repeat_enable;
uniform sampler2D hand_soil : filter_nearest, repeat_enable;
// Atlas origin and opt-in flag. The same source coordinate reaches the
// lighting and material samplers regardless of slope, zoom or camera yaw.
instance uniform vec3 hand_map = vec3(0.);

#endif
void vertex() {
#ifdef HAND_SURFACE
	// Only hand-painted terrain nodes opt in. Real alpha on all other
	// surfaces (vehicle, shop floors, lamps) keeps its original meaning.
	v_world_pos = hand_map.z > .5 ? hand_map.xy + UV / TEXTURE_PIXEL_SIZE
		: (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
#else
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
#endif
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
#ifdef HAND_SURFACE
	bool river = false;
	if (hand_map.z > .5) {
		int pigment = int(round(tex.a*255.));
		tex.a=1.;
		river = pigment==251;
		vec2 p = floor(v_world_pos);
		vec2 cell = (p+.5)/192.;
		// Paint changes material at a fixed world cell, never its opacity.
		// Every eligible texel makes at most two transitions, pavement -> soil -> grass.
		if (pigment>0 && pigment<=200) {
			float phase=hand_finish.x-float(pigment)/200.;
			if (phase>=.0) {
				tex.rgb = phase>=.085 ? texture(hand_grass,cell).rgb : texture(hand_soil,cell).rgb;
			}
		}
		if (river) {
			float flow=u_weather_time*.42;
			float ripples=enamel_field(vec2(p.x*.082-flow,p.y*.61+.19*flow));
			float lines=enamel_field(vec2(p.x*.037+flow*.4,p.y*.097-flow*.24));
			float glint=smoothstep(.735,.90,ripples*.73+lines*.27);
			tex.rgb=tex.rgb*(.87+.26*lines)+vec3(.17,.24,.25)*glint;
		}
	}
#endif
	// Low relief follows adjacent pavement texels, not screen derivatives.
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x, 0.0);
	vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
	float h_l = dot(texture(TEXTURE, UV - dx).rgb, LUMA);
	float h_r = dot(texture(TEXTURE, UV + dx).rgb, LUMA);
	float h_u = dot(texture(TEXTURE, UV - dy).rgb, LUMA);
	float h_d = dot(texture(TEXTURE, UV + dy).rgb, LUMA);
	float cavity = max(0.0, 0.25 * (h_l + h_r + h_u + h_d) - dot(tex.rgb, LUMA));
	vec2 bevel = clamp(vec2(h_l - h_r, h_u - h_d), vec2(-0.11), vec2(0.11));
	vec3 normal = normalize(vec3(bevel * 2.1, 1.0));
	vec3 pos_3d = vec3(v_world_pos, 0.0);

	// Keep convenience store & RV indoor floors completely dry!
	float in_shop = step(u_shop_rect.x, v_world_pos.x)
		* step(v_world_pos.x, u_shop_rect.x + u_shop_rect.z)
		* step(u_shop_rect.y, v_world_pos.y)
		* step(v_world_pos.y, u_shop_rect.y + u_shop_rect.w);
	float occ_active = u_occ_params.w;
	float occ_step = max(u_occ_params.z, 1.4);
	float g_occ = (occ_active > 0.5) ? sample_occ(v_world_pos) : 0.0;
	bool g_indoor = (occ_active > 0.5 && g_occ > 0.10 && g_occ < 0.85);
	float outdoor = (1.0 - in_shop) * (g_indoor ? 0.0 : 1.0);
#ifdef HAND_SURFACE
	float wet = river ? 1. : u_wetness * outdoor;
#else
	float wet = u_wetness * outdoor;
#endif
	float rain = u_rain_intensity * outdoor;

	float puddle = 0.0;
	float dark_dot = 0.0;
	float ripple_val = 0.0;

	if (wet > 0.01 || rain > 0.01) {
		float n1 = vnoise(v_world_pos * 0.022);
		float n2 = vnoise(v_world_pos * 0.064 + vec2(3.1, 7.4));
		float pn = n1 * 0.72 + n2 * 0.28;
		float thresh = mix(0.84, 0.56, wet);
		puddle = smoothstep(thresh, thresh + 0.12, pn) * wet;

		if (rain > 0.02) {
			// A) Non-puddle porous ground -> dark wet raindrop dots that gradually lighten back!
			float d1 = rain_dark_dots(v_world_pos, u_weather_time, 9.5);
			float d2 = rain_dark_dots(v_world_pos + vec2(4.7, 2.9), u_weather_time * 1.12, 14.0);
			dark_dot = clamp(d1 + d2 * 0.78, 0.0, 1.0) * rain * (1.0 - smoothstep(0.15, 0.45, puddle));

			// B) Standing puddles ONLY -> fine delicate concentric ripples!
			float puddle_mask = smoothstep(0.22, 0.48, puddle);
			if (puddle_mask > 0.01) {
				float r1 = puddle_ripples(v_world_pos, u_weather_time, 14.0);
				float r2 = puddle_ripples(v_world_pos + vec2(6.5, 3.8), u_weather_time * 1.15, 9.5);
				ripple_val = (r1 + r2 * 0.60) * rain * puddle_mask;
			}
		}
	}

	vec3 sun_d = normalize(u_sun_dir);
	float sun_ndl = max(dot(normal, sun_d), 0.0);
	float cloud = cloud_cover(v_world_pos);
	vec3 direct = transmitted_sun(u_sun_color, cloud);
	vec3 total_light = u_ambient_color + direct * sun_ndl;
	if (g_indoor) {
		float is_portal = step(0.42, g_occ) * step(g_occ, 0.72);
		float sun_vis = is_portal;
		if (is_portal < 0.5) {
			vec2 sun_xy = length(sun_d.xy) > 0.01 ? normalize(sun_d.xy) : vec2(0.0, 1.0);
			float max_reach = clamp(0.72 / max(sun_d.z, 0.28), 0.70, 1.50) * (occ_step * 22.0);
			for (int s = 1; s <= 26; s++) {
				float dist_s = float(s) * occ_step;
				if (dist_s > max_reach) {
					break;
				}
				float so = sample_occ(v_world_pos + sun_xy * dist_s);
				if (so >= 0.85) {
					sun_vis = 0.0;
					break;
				}
				if (so < 0.10 || (so > 0.42 && so < 0.72)) {
					sun_vis = clamp(1.0 - (dist_s / max_reach) * 0.65, 0.20, 1.0);
					break;
				}
			}
		}
		float bounce = is_portal * 0.85;
		vec2 dirs[4] = vec2[4](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
		float b_step = occ_step * 1.1;
		float b_max = b_step * 13.0;
		for (int d = 0; d < 4; d++) {
			for (int k = 1; k <= 12; k++) {
				float kd = float(k) * b_step;
				float ok = sample_occ(v_world_pos + dirs[d] * kd);
				if (ok >= 0.85) {
					break;
				}
				if (ok < 0.10 || (ok > 0.42 && ok < 0.72)) {
					bounce += (1.0 - kd / b_max) * 0.45;
					break;
				}
			}
		}
		bounce = clamp(bounce, 0.0, 1.0);
		float day_lum = clamp(dot(u_sun_color, vec3(0.30, 0.55, 0.15)), 0.0, 1.2);
		float day_k = smoothstep(0.18, 0.78, day_lum);
		vec3 base_fill = u_ambient_color * mix(0.18, 0.62, day_k);
		vec3 indirect_bounce = (u_sun_color * 0.45 + u_ambient_color * 0.55) * bounce * mix(0.18, 0.86, day_k);
		vec3 direct_shaft = direct * (sun_ndl * 0.78 + 0.22) * sun_vis * mix(0.45, 0.96, day_k);
		total_light = base_fill + indirect_bounce + direct_shaft;
	}
	// Human-Eye Dark Adaptation near-field floor visibility (< 26u around player, blocked by walls!)
	float gp_dist = length(v_world_pos - u_player_pos.xy);
	if (gp_dist < 26.0 && u_player_pos.z < 6.0) {
		float g_dark = (1.0 - smoothstep(0.14, 0.55, dot(total_light, vec3(0.30, 0.55, 0.15))));
		if (g_dark > 0.01) {
			float g_wall_ok = (u_occ_params.w < 0.5 || gp_dist < 7.0 || sample_occ(mix(v_world_pos, u_player_pos.xy, 0.5)) < 0.85) ? 1.0 : 0.0;
			total_light += vec3(0.11, 0.14, 0.19) * (1.0 - smoothstep(5.0, 26.0, gp_dist)) * g_wall_ok * g_dark;
		}
	}
	// Dark-Environment Zombie Directional Green Floor Glow (ground-level zombies only, blocked by walls!)
	if (u_dark_z_count > 0) {
		float gz_dark = (1.0 - smoothstep(0.14, 0.55, dot(total_light, vec3(0.30, 0.55, 0.15))));
		if (gz_dark > 0.01) {
			for (int zi = 0; zi < MAX_DARK_Z; zi++) {
				if (zi >= u_dark_z_count) {
					break;
				}
				vec4 zp = u_dark_z_pos[zi];
				if (zp.z < 6.0) {
					vec2 d_xy = v_world_pos - zp.xy;
					float z_dist = length(d_xy);
					if (z_dist < 26.0) {
						float gz_wall = (u_occ_params.w < 0.5 || z_dist < 6.5 || sample_occ(mix(v_world_pos, zp.xy, 0.5)) < 0.85) ? 1.0 : 0.0;
						if (gz_wall > 0.5) {
							float fwd_dot = (z_dist > 1.0) ? dot(d_xy / z_dist, u_dark_z_dir[zi]) : 1.0;
							float cone = smoothstep(0.18, 0.80, fwd_dot);
							float self_z = (1.0 - smoothstep(3.2, 8.0, z_dist));
							total_light += vec3(0.07, 0.22, 0.10) * (1.0 - smoothstep(4.0, 26.0, z_dist)) * max(cone, self_z * 0.40) * zp.w * gz_dark;
						}
					}
				}
			}
		}
	}
	// The reflected light moves along the view axis on wet asphalt.
	vec3 eye = vec3(-u_up_dir * 0.62, 0.785);
	vec3 wet_spec_light = vec3(0.0);
	if (outdoor > 0.0) {
		float facing = max(0.0, dot(normal, normalize(sun_d + eye)));
		float lobe = pow(facing, 12.0);
		wet_spec_light += direct * lobe * (0.018 + 0.048 * wet + 0.09 * puddle);
	}

	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= u_light_count) {
			break;
		}
		vec3 lpos = u_light_pos[i].xyz;
		float rad = u_light_pos[i].w;
		vec3 to_l = lpos - pos_3d;
		float dist = length(to_l);
		if (dist < rad) {
			float l_vis = 1.0;
			float cone_cos = u_light_col[i].w;
			float cone_weight = 1.0;
			if (cone_cos > -0.5) {
				vec2 d_xy = v_world_pos - lpos.xy;
				float d_len = length(d_xy);
				vec2 to_px_xy = d_xy / max(d_len, 0.0001);
				float spot_dot = dot(to_px_xy, u_light_dir[i]);
				float eff_cone = mix(cone_cos, -0.25, (1.0 - smoothstep(5.0, 24.0, d_len)));
				cone_weight = smoothstep(eff_cone, eff_cone + 0.28, spot_dot);
				if (cone_weight == 0.0) {
					continue;
				}
			}
			if (occ_active > 0.5 && cone_cos > -0.5) {
				vec2 seg = lpos.xy - v_world_pos;
				float seg_len = length(seg);
				vec2 seg_dir = seg / max(seg_len, 0.001);
				float l_step = max(occ_step * 1.1, seg_len / 28.0);
				for (int s = 1; s <= 28; s++) {
					float ds = float(s) * l_step;
					if (ds >= seg_len - occ_step * 0.8) {
						break;
					}
					if (sample_occ(v_world_pos + seg_dir * ds) >= 0.85) {
						l_vis = 0.0;
						break;
					}
				}
			}
			if (l_vis > 0.01) {
				vec3 ldir = to_l / max(dist, 0.001);
				float att = 1.0 - (dist / rad);
				att = att * att;

				att *= cone_weight;

				float l_ndl = max(dot(normal, ldir), 0.15);
				vec3 contrib = u_light_col[i].rgb * att * l_vis * l_ndl;
				total_light += contrib;
				// Glossy mirror sheen on puddles & wet road reflecting streetlights/headlights!
				if (wet > 0.01) {
					vec3 H = normalize(ldir + eye);
					float spark = pow(max(dot(H, normal), 0.0), 40.0);
					float film = 0.14 * wet + 0.60 * puddle;
					float streak = spark * (0.38 * wet + 1.24 * puddle);
					wet_spec_light += u_light_col[i].rgb * att * l_vis * (film * att + streak) * (1.0 + ripple_val);
				}
			}
		}
	}

	// Base wet albedo darkening + dark raindrop impact spots fading back to lighter pavement!
#ifdef HAND_SURFACE
	if (hand_treated && outdoor>.5 && !river) {
		// Dark asphalt holds thinner mottled snow. Keep its grain and
		// the brighter remaining lane paint visible through the hard mask.
		float retention=.67+.21*smoothstep(.25,.48,dot(tex.rgb,LUMA));
		tex.rgb = enamel(tex.rgb, v_world_pos, 0., retention, 4., 0., hand_finish);
	}
#endif
	vec3 base_rgb = tex.rgb * (1.0 - min(0.19, 1.65 * cavity));
	if (wet > 0.01) {
		base_rgb *= mix(1.0, 0.78, wet * 0.80);
		vec3 sky_refl = u_ambient_color * 1.12 + vec3(0.025, 0.05, 0.085);
		// Reflected sky is incident radiance, not material albedo.
		base_rgb *= 1.0 - 0.29 * puddle;
		wet_spec_light += sky_refl * (0.145 * puddle + 0.024 * wet);
	}
	if (dark_dot > 0.005) {
		// Dark wet raindrop spot on porous ground, gradually recovering to lighter tone!
		base_rgb *= (1.0 - dark_dot * 0.34);
	}

	vec3 final_rgb = base_rgb * total_light + wet_spec_light;
	// Thin low-angle airlight. Sample two points along the view ray projected
	// through the same cloud field, so shafts move with gaps in the cloud.
	float grazing = (1.0 - smoothstep(0.36, 0.86, sun_d.z)) * u_cloud_strength * outdoor;
	if (grazing > 0.005) {
		vec2 sweep = -u_up_dir * 0.70 - sun_d.xy / max(0.38, sun_d.z);
		float mid = cloud_cover(v_world_pos + sweep * 8.0);
		float high = cloud_cover(v_world_pos + sweep * 19.0);
		float shaft = 1.0 - (cloud + 2.0 * mid + high) * 0.25;
		final_rgb += grazing * shaft * u_sun_color * vec3(0.072, 0.069, 0.065);
	}
	// Subtle specular highlight strictly on standing puddle ripples!
	if (ripple_val > 0.005) {
		vec3 rip_col = mix(vec3(0.56, 0.72, 0.86), vec3(0.90, 0.95, 1.0), clamp(length(total_light) * 0.55, 0.0, 1.0));
		final_rgb += rip_col * ripple_val * 0.28;
	}

	vec3 excess = max(final_rgb - vec3(0.68), vec3(0.0));
	final_rgb = min(final_rgb, vec3(0.68)) + excess / (1.0 + excess * 3.125);
	COLOR = vec4(final_rgb, tex.a);
}
