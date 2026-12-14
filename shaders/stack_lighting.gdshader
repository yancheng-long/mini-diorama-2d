shader_type canvas_item;

// Unified 2.5D Sprite-Stack Lighting Shader (Street + Convenience Store + RV + 5-Story Apartment):
// - True 3D surface normals from slice alpha gradients
// - Unified rotated-frame 2.5D Occupancy-Map Ray-Marching (Nyquist-safe step_len < wall_thickness):
//   * Real-time direct sunlight shafts moving with day/night cycle through real windows/balconies/doors
//   * Soft indirect diffuse sky/window bounce (never flat black!)
//   * Real-time wall-occluded flashlight & spotlight shadow-casting everywhere (street, shop, RV, apartments!)

#include "res://shaders/clouds.gdshaderinc"
uniform float u_wetness = 0.0;
uniform float u_night = 0.0;
const vec3 LUMA = vec3(0.299, 0.587, 0.114);

const int MAX_LIGHTS = 16;
const int MAX_DARK_Z = 8;

uniform vec3 u_sun_dir = vec3(0.55, 0.35, 0.75);
uniform vec3 u_sun_color = vec3(1.10, 0.92, 0.74);
uniform vec3 u_ambient_color = vec3(0.38, 0.40, 0.46);
uniform vec2 u_up_dir = vec2(0.0, -1.0);
uniform float u_wind_strength = 1.0;
uniform float u_leaf_phase = 0.0;
uniform vec2 u_sun_proj = vec2(0.5, 0.3);
uniform float u_shadow_step = 0.85;
uniform vec3 u_player_pos = vec3(0.0, 0.0, 0.0);

uniform int u_dark_z_count = 0;
uniform vec4 u_dark_z_pos[MAX_DARK_Z]; // xy=world pos, z=world z, w=darkness alpha
uniform vec2 u_dark_z_dir[MAX_DARK_Z]; // xy=normalized head/facing direction

uniform int u_light_count = 0;
uniform vec4 u_light_pos[MAX_LIGHTS];
uniform vec4 u_light_col[MAX_LIGHTS];
uniform vec2 u_light_dir[MAX_LIGHTS];

// Unified Rotated-Frame Wall/Window Occupancy Map (0.0=outdoor, 0.25=indoor, 0.53=window/door portal, 1.0=solid wall)
uniform sampler2D u_occ_map : filter_nearest, repeat_disable;
uniform vec2 u_occ_origin = vec2(0.0, 0.0);
uniform vec2 u_occ_ax = vec2(1.0, 0.0);
uniform vec2 u_occ_ay = vec2(0.0, 1.0);
uniform vec2 u_occ_size = vec2(1.0, 1.0);
uniform vec4 u_occ_params = vec4(0.0, 0.0, 2.0, 0.0); // x=floor_z, y=ceil_z, z=step_len, w=active(0/1)

varying vec2 v_world_pos;
varying vec2 v_axis_x;
varying vec2 v_axis_y;
varying vec4 v_custom; // standard slice: (z + 32) / 320, hit flash, material key, opacity

float sample_occ(vec2 world_xy) {
	vec2 rel = world_xy - u_occ_origin;
	vec2 loc = vec2(dot(rel, u_occ_ax), dot(rel, u_occ_ay));
	vec2 uv = loc / max(u_occ_size, vec2(1.0));
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(u_occ_map, uv).r;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vec2 ax = MODEL_MATRIX[0].xy;
	vec2 ay = MODEL_MATRIX[1].xy;
	v_axis_x = length(ax) > 0.0001 ? normalize(ax) : vec2(1.0, 0.0);
	v_axis_y = length(ay) > 0.0001 ? normalize(ay) : vec2(0.0, 1.0);
	v_custom = COLOR;
}

void fragment() {
	if (v_custom.b > 0.76 && v_custom.b < 0.84) {
		// Crisp flat dark fracture crack line pass (zero extra textures!)
		COLOR = vec4(0.03, 0.02, 0.02, v_custom.a);
	} else if (v_custom.b > 0.52 && v_custom.b < 0.76) {
		// Exact 1-Pass 24-Slice Pixel-Art Shadow Union (100% identical to outdoor CanvasGroup shadow!):
		// Zero stripes, zero overlap darkening, exact floor Z-bucket sorting, 1 draw call per indoor character!
		float row_f = floor(v_custom.r * 25.0 + 0.5);
		float rows_f = max(1.0, floor(v_custom.g * 25.0 + 0.5));
		vec2 norm_uv = vec2(UV.x * 24.0, UV.y * rows_f - row_f);
		vec2 local_xy = (norm_uv - vec2(0.5)) * 76.0;
		vec2 sun_local = vec2(dot(u_sun_proj, v_axis_x), dot(u_sun_proj, v_axis_y));
		bool hit = false;
		for (int s = 0; s < 24; s++) {
			vec2 p_s = local_xy - sun_local * (float(s) * u_shadow_step);
			if (abs(p_s.x) <= 6.0 && abs(p_s.y) <= 6.0) {
				vec2 s_uv = vec2((float(s) + (p_s.x + 6.0) / 12.0) / 24.0, (row_f + (p_s.y + 6.0) / 12.0) / rows_f);
				if (texture(TEXTURE, s_uv).a > 0.5) {
					hit = true;
					break;
				}
			}
		}
		if (!hit || v_custom.a < 0.01) {
			discard;
		}
		float receiver_z = (v_custom.b - 0.54) * 1000.0;
		vec2 floor_ray = v_world_pos + (u_sun_proj - u_up_dir) * receiver_z;
		COLOR = vec4(0.02, 0.03, 0.05, v_custom.a * (1.0 - cloud_cover(floor_ray) * 0.76));
	} else {
	vec2 sample_uv = UV;
	bool is_foliage = (v_custom.b > 0.01 && v_custom.b < 0.5);
	float leaf_w = is_foliage ? clamp(v_custom.b / 0.45, 0.0, 1.0) : 0.0;
	if (is_foliage) {
		// Level 2 GPU Micro Leaf Flutter: gentle natural leaf-only rustle with ZERO whole-tree wobble!
		vec2 cell = floor(UV / (TEXTURE_PIXEL_SIZE * 3.0));
		float f_phase = u_leaf_phase + dot(cell, vec2(12.7, 31.3)) + v_custom.r * 95.0;
		vec2 flutter = vec2(sin(f_phase), cos(f_phase * 0.87 + 1.3)) * (TEXTURE_PIXEL_SIZE * 0.42 * leaf_w * clamp(u_wind_strength, 0.5, 1.6));
		sample_uv += flutter;
	}
	vec4 tex = texture(TEXTURE, sample_uv);
	float out_alpha = tex.a * v_custom.a;
	if (out_alpha < 0.04) {
		discard;
	}

	if (v_custom.b > 0.85) {
		// Translucent cyan-blue engineering blueprint hologram ghost!
		float pulse = 0.84 + 0.16 * sin(TIME * 3.8 + v_custom.r * 16.0);
		vec3 bp_col = mix(vec3(0.16, 0.54, 0.96), vec3(0.66, 0.92, 1.0), clamp(tex.r * 0.35 + tex.g * 0.65, 0.0, 1.0));
		COLOR = vec4(bp_col * pulse, out_alpha * 0.58);
	} else {
		// 1. Reconstruct true 3D surface normal from slice alpha gradient + sprite rotation
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec4 right = texture(TEXTURE, sample_uv + vec2(px.x, 0.0));
		vec4 left = texture(TEXTURE, sample_uv - vec2(px.x, 0.0));
		vec4 down = texture(TEXTURE, sample_uv + vec2(0.0, px.y));
		vec4 up = texture(TEXTURE, sample_uv - vec2(0.0, px.y));
		vec2 grad_local = vec2(left.a - right.a, up.a - down.a);
		float edge_mag = length(grad_local);
		// Reuse the silhouette taps for a shallow bevel on adjacent opaque texels.
		vec2 relief = vec2(dot(left.rgb - right.rgb, LUMA), dot(up.rgb - down.rgb, LUMA));
		float continuous = min(min(left.a, right.a), min(up.a, down.a));
		vec2 slope = grad_local * 2.3 + clamp(relief, vec2(-0.15), vec2(0.15)) * continuous * 1.45;
		vec2 n_xy = slope.x * v_axis_x + slope.y * v_axis_y;
		vec3 normal = normalize(vec3(n_xy, mix(1.0, 0.40, clamp(edge_mag * 1.45, 0.0, 1.0))));
		float inset = max(0.0, dot((left.rgb + right.rgb + up.rgb + down.rgb) * 0.25 - tex.rgb, LUMA));
		float ao = 1.0 - min(inset * continuous * 1.35, 0.22);

		float world_z = v_custom.r * 320.0 - 32.0;
		vec2 base_xy = v_world_pos - u_up_dir * world_z;
		vec3 pos_3d = vec3(base_xy, world_z);

		// 2. Real 3D Directional Sunlight + Unified Occupancy-Map Indoor Direct & Diffuse Bounce!
		vec3 sun_d = normalize(u_sun_dir);
		float ndl = dot(normal, sun_d);
		float sun_lit = smoothstep(-0.16, 0.92, ndl);
		float cloud = cloud_cover(base_xy + u_sun_proj * world_z);
		vec3 direct = transmitted_sun(u_sun_color, cloud);
		float through_window = 1.0;
		float occ_active = u_occ_params.w;
		float floor_z = u_occ_params.x;
		float ceil_z = u_occ_params.y;
		float step_len = max(u_occ_params.z, 1.4);
		float height_ao = (ceil_z - floor_z > 40.0)
			? mix(0.84, 1.04, fract(max(0.0, world_z - floor_z) / 28.56))
			: mix(0.74, 1.06, clamp((world_z - floor_z) / 28.0, 0.0, 1.0));

		bool occ_vol = (occ_active > 0.5 && world_z >= floor_z - 1.5 && world_z < ceil_z - 0.6);
		bool is_indoor = false;
		// Upward faces see cool sky, vertical faces see a little warm ground bounce.
		vec3 hemi = mix(vec3(0.86, 0.82, 0.76), vec3(1.0), normal.z);
		vec3 total_light = u_ambient_color * height_ao * hemi + direct * sun_lit;

		if (occ_vol) {
			float occ = sample_occ(base_xy);
			if (occ > 0.10) {
				if (occ < 0.85) {
					is_indoor = true;
				} else if (length(normal.xy) > 0.15) {
					// Solid wall vertical face: ONLY shade as indoor if facing an indoor room (0.12..0.85),
					// NEVER when facing the outside street (0.0)!
					float front_occ = sample_occ(base_xy + normalize(normal.xy) * (step_len * 1.4));
					if (front_occ > 0.12 && front_occ < 0.85) {
						is_indoor = true;
					}
				} else {
					// Solid wall horizontal base/seam pixel (normal.xy == 0):
					// If none of the 4 surrounding cardinal neighbors touch outdoor (0.0), this is strictly an
					// INTERIOR wall seam -> MUST be shaded indoor (eliminates bright yellow wall-floor leak lines at all angles!)
					float r_chk = 3.2;
					float min_n = min(
						min(sample_occ(base_xy + vec2(r_chk, 0.0)), sample_occ(base_xy - vec2(r_chk, 0.0))),
						min(sample_occ(base_xy + vec2(0.0, r_chk)), sample_occ(base_xy - vec2(0.0, r_chk)))
					);
					if (min_n > 0.10) {
						is_indoor = true;
					}
				}
			}

			if (is_indoor) {
				float is_portal = step(0.42, occ) * step(occ, 0.72);
				// (A) Nyquist-safe Direct Sunlight Ray-March (fast 18-step budget -> zero stripes & high FPS!)
				float sun_vis = is_portal;
				if (is_portal < 0.5) {
					vec2 sun_xy = length(sun_d.xy) > 0.01 ? normalize(sun_d.xy) : vec2(0.0, 1.0);
					float s_step = max(step_len, 2.2);
					float max_reach = clamp(0.72 / max(sun_d.z, 0.28), 0.70, 1.45) * (s_step * 14.0);
					vec2 ray_p = base_xy + normal.xy * (step_len * 0.8);
					for (int s = 1; s <= 18; s++) {
						float dist_s = float(s) * s_step;
						if (dist_s > max_reach) {
							break;
						}
						float so = sample_occ(ray_p + sun_xy * dist_s);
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

				// (B) Fast Nyquist-safe 4-dir Indirect Sky/Window Diffuse Bounce (b_step=2.6 < 3px wall -> ZERO grid, 6 steps -> high FPS!)
				float bounce = is_portal * 0.85;
				vec2 dirs[4] = vec2[4](vec2(1.0, 0.0), vec2(-1.0, 0.0), vec2(0.0, 1.0), vec2(0.0, -1.0));
				vec2 start_p = base_xy + normal.xy * (step_len * 0.7);
				float b_step = 2.6;
				float b_max = b_step * 6.5;
				for (int d = 0; d < 4; d++) {
					for (int k = 1; k <= 6; k++) {
						float kd = float(k) * b_step;
						float ok = sample_occ(start_p + dirs[d] * kd);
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
				// Daytime: comfortable bright indoor daylight bounce (unified across RV, Shop & Apartments!)
				// Nighttime: deep moody shadow requiring flashlight!
				vec3 base_fill = u_ambient_color * mix(0.18, 0.62, day_k) * height_ao;
				vec3 indirect_bounce = (u_sun_color * 0.45 + u_ambient_color * 0.55) * bounce * mix(0.18, 0.86, day_k);
				through_window = sun_vis;
				vec3 direct_shaft = direct * (sun_lit * 0.78 + 0.22) * sun_vis * mix(0.45, 0.96, day_k);
				total_light = base_fill + indirect_bounce + direct_shaft;
			}
		}

		// Human-Eye Dark Adaptation + Subtle Dark Silhouette Rim (zero extra lights, 1 midpoint wall check!):
		// Keeps the player & immediate 1-2m surroundings readable in pitch darkness while preserving horror & flashlight need!
		float p_dist = length(base_xy - u_player_pos.xy);
		if (p_dist < 28.0 && abs(world_z - u_player_pos.z) < 26.0) {
			float dark_need = (1.0 - smoothstep(0.14, 0.62, dot(total_light, vec3(0.30, 0.55, 0.15))));
			if (dark_need > 0.01) {
				float wall_ok = (!occ_vol || p_dist < 7.0 || sample_occ(mix(base_xy, u_player_pos.xy, 0.5)) < 0.85) ? 1.0 : 0.0;
				float adapt = (1.0 - smoothstep(5.0, 28.0, p_dist)) * wall_ok * dark_need;
				// Subtle smartwatch/dark-adaptation near-field fill + crisp cool rim on player & close-up zombies
				total_light += vec3(0.13, 0.16, 0.22) * adapt;
				float rim_k = smoothstep(0.18, 0.85, edge_mag) * wall_ok * dark_need;
				float self_boost = (1.0 - smoothstep(4.0, 9.0, p_dist));
				total_light += vec3(0.18, 0.24, 0.34) * rim_k * mix(adapt * 0.85, 1.15, self_boost);
			}
		}

		// Dark-Environment Zombie Directional Green Glow + Self Outer-Contour Rim (identical zero-cost pattern as player!):
		if (u_dark_z_count > 0) {
			float z_dark_need = (1.0 - smoothstep(0.14, 0.56, dot(total_light, vec3(0.30, 0.55, 0.15))));
			if (z_dark_need > 0.01) {
				for (int zi = 0; zi < MAX_DARK_Z; zi++) {
					if (zi >= u_dark_z_count) {
						break;
					}
					vec4 zp = u_dark_z_pos[zi];
					vec2 d_xy = base_xy - zp.xy;
					float z_dist = length(d_xy);
					if (z_dist < 28.0 && abs(world_z - zp.z) < 24.0) {
						float z_wall_ok = (!occ_vol || z_dist < 6.5 || sample_occ(mix(base_xy, zp.xy, 0.5)) < 0.85) ? 1.0 : 0.0;
						if (z_wall_ok > 0.5) {
							float z_a = zp.w * z_dark_need;
							float fwd_dot = (z_dist > 1.0) ? dot(d_xy / z_dist, u_dark_z_dir[zi]) : 1.0;
							float cone = smoothstep(0.18, 0.80, fwd_dot);
							float self_zone = (1.0 - smoothstep(3.2, 8.0, z_dist));
							float dir_glow = (1.0 - smoothstep(4.0, 28.0, z_dist)) * max(cone, self_zone * 0.45) * z_a;
							total_light += vec3(0.08, 0.26, 0.11) * dir_glow;
							if (self_zone > 0.01) {
								float z_rim = smoothstep(0.18, 0.85, edge_mag) * self_zone * z_a;
								total_light += vec3(0.14, 0.44, 0.18) * z_rim;
							}
						}
					}
				}
			}
		}

		bool is_glass = (tex.a > 0.06 && tex.a < 0.72);
		bool painted = v_custom.b > 0.84 && v_custom.b < 0.85;
		bool bulb = v_custom.b > 0.50 && v_custom.b < 0.52;
		float film = is_indoor ? 0.0 : u_wetness * (0.22 + normal.z * 0.78);
		vec3 view_dir = normalize(vec3(-u_up_dir.x * 0.55, -u_up_dir.y * 0.55, 0.84));
		vec3 spec_accum = vec3(0.0);
		float gloss = is_glass ? 0.54 : ((painted ? 0.105 : 0.018) + film * 0.07);
		float gloss_power = is_glass ? 30.0 : (painted ? 18.0 : 9.0);
		vec3 h_sun = normalize(sun_d + view_dir);
		float s_spec = pow(max(dot(normal, h_sun), 0.0), gloss_power);
		spec_accum += direct * (s_spec * gloss * through_window);

		// 3. Real Dynamic 3D Point & Spot Lights (with unified Nyquist-safe wall occlusion EVERYWHERE!)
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
					vec2 d_xy = base_xy - lpos.xy;
					float d_len = length(d_xy);
					vec2 to_px_xy = d_xy / max(d_len, 0.0001);
					float spot_dot = dot(to_px_xy, u_light_dir[i]);
					float eff_cone = mix(cone_cos, -0.25, (1.0 - smoothstep(5.0, 24.0, d_len)));
					cone_weight = smoothstep(eff_cone, eff_cone + 0.28, spot_dot);
					if (cone_weight == 0.0) {
						continue;
					}
				}
				if (occ_vol && cone_cos > -0.5) {
					vec2 p_from = base_xy + normal.xy * (step_len * 0.8);
					vec2 seg = lpos.xy - p_from;
					float seg_len = length(seg);
					vec2 seg_dir = seg / max(seg_len, 0.001);
					float l_step = max(step_len * 1.1, seg_len / 30.0);
					for (int s = 1; s <= 30; s++) {
						float ds = float(s) * l_step;
						if (ds >= seg_len - step_len * 0.8) {
							break;
						}
						if (sample_occ(p_from + seg_dir * ds) >= 0.85) {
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
					float l_ndl = max(dot(normal, ldir), 0.0);
					total_light += u_light_col[i].rgb * att * l_vis * (l_ndl * 0.88 + 0.12);
					if (is_glass || painted || film > 0.1) {
						vec3 h_l = normalize(ldir + view_dir);
						float l_spec = pow(max(dot(normal, h_l), 0.0), gloss_power);
						spec_accum += u_light_col[i].rgb * (l_spec * att * l_vis * gloss * 1.7);
					}
				}
			}
		}

		vec3 lit = tex.rgb * total_light * ao * (1.0 - 0.10 * film) + spec_accum;
		if (bulb && tex.r > 0.60) {
			lit += vec3(2.9, 1.52, 0.44) * u_night;
		}
		if (is_foliage && tex.g > tex.b * 1.08 && tex.g > tex.r * 0.82) {
			// Subtle natural sunlit leaf rim (restrained filmic warmth, never over-bright!)
			float sun_up = smoothstep(0.08, 0.72, sun_d.z);
			float leaf_sss = leaf_w * sun_up * (0.06 + 0.10 * smoothstep(-0.1, 0.85, ndl));
			lit += tex.rgb * direct * vec3(0.28, 0.34, 0.12) * leaf_sss;
		}
		if (is_glass) {
			// A reflection samples sky in the reflected viewing direction rather
			// than reusing the patch that casts a shadow at the pane.
			vec3 reflected = reflect(-view_dir, normal);
			float sky = cloud_cover(base_xy + reflected.xy * 94.0);
			float fres = pow(1.0 - clamp(dot(normal, view_dir), 0.0, 1.0), 2.5);
			vec3 sky_color = mix(u_ambient_color * vec3(0.65, 0.94, 1.24), vec3(0.77, 0.82, 0.86), sky);
			lit += sky_color * (0.14 + 0.18 * fres) * through_window;
			lit += mix(u_ambient_color, direct * through_window, 0.45) * (0.16 + fres * 0.43);
			out_alpha = clamp(out_alpha + fres * 0.18, 0.0, 0.92);
		}

		// Soft filmic highlight shoulder: prevents noon sunlight white-out while keeping shadows & night untouched!
		vec3 excess = max(lit - vec3(0.68), vec3(0.0));
		lit = min(lit, vec3(0.68)) + excess / (1.0 + excess * 3.125);
		lit = mix(lit, vec3(1.0, 0.96, 0.90), clamp(v_custom.g, 0.0, 1.0));
		COLOR = vec4(lit, out_alpha);
	}
	}
}
