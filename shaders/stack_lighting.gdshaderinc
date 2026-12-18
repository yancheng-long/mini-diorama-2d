
// Unified 2.5D Sprite-Stack Lighting Shader (Street + Convenience Store + RV + 5-Story Apartment):
// - True 3D surface normals from slice alpha gradients
// - Unified rotated-frame 2.5D Occupancy-Map Ray-Marching (Nyquist-safe step_len < wall_thickness):
//   * Real-time direct sunlight shafts moving with day/night cycle through real windows/balconies/doors
//   * Soft indirect diffuse sky/window bounce (never flat black!)
//   * Real-time wall-occluded flashlight & spotlight shadow-casting everywhere (street, shop, RV, apartments!)

#include "res://shaders/clouds.gdshaderinc"
#ifdef HAND_SURFACE
#include "res://shaders/hand_finish.gdshaderinc"
#endif
uniform float u_opening = 0.0;
uniform vec4 u_room_extent = vec4(0.0); // center and half extents of the active room
uniform float u_room_reveal = 0.0;
uniform vec4 u_annexes[4]; // foyer, dining bay, bedroom lobby and loggia
uniform int u_annex_count = 0;
uniform vec3 u_plate_origin = vec3(0.0, 0.0, 1.0); // centre line, northing, pitch
uniform vec4 u_plate_run = vec4(0.0); // half width/depth, centre offset, last solid height
uniform float u_wetness = 0.0;
uniform float u_night = 0.0;
uniform vec4 u_hands = vec4(0.,1.,0.,1.);
#ifdef RESIDENCE_WINDOWS
const bool MEASURE_APERTURES = true;
#else
const bool MEASURE_APERTURES = false;
#endif

const vec3 LUMA = vec3(0.299, 0.587, 0.114);

const int MAX_LIGHTS = 16;
const int MAX_DARK_Z = 8;

uniform vec3 u_sun_dir = vec3(0.55, 0.35, 0.75);
uniform vec3 u_sun_color = vec3(1.10, 0.92, 0.74);
uniform vec3 u_ambient_color = vec3(0.38, 0.40, 0.46);
uniform vec2 u_up_dir = vec2(0.0, -1.0);
uniform float u_wind_strength = 1.0;
uniform float u_wind_phase = 0.0;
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
uniform vec4 u_occ_params = vec4(0.0, 0.0, 2.0, 0.0); // floor, ceiling, ray step, field (0 off, 1 R, 2 RG, 3 RG + sill/head)

varying vec2 v_world_pos;
varying vec2 v_local;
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

// Map a sun ray to the real vertical opening. RGB/A stores occupancy,
// sky exposure, sill and lintel. A mullion is an empty height interval.
float aperture_weight(vec2 p, float height) {
	vec4 pane = texture(u_occ_map, (p-u_occ_origin)/u_occ_size);
	float lo = pane.b*32.0;
	float hi = pane.a*32.0;
	float transmission = smoothstep(lo-.65,lo+.65,height)*(1.-smoothstep(hi-.65,hi+.65,height));
	float transom = smoothstep(.35,1.25,abs(height-(hi-5.)));
	return transmission * mix(.30,1.,transom);
}


void vertex() {
	v_local = VERTEX;
	v_custom = COLOR;
	vec2 ax = MODEL_MATRIX[0].xy;
	vec2 ay = MODEL_MATRIX[1].xy;
	v_axis_x = length(ax) > 0.0001 ? normalize(ax) : vec2(1.0, 0.0);
	v_axis_y = length(ay) > 0.0001 ? normalize(ay) : vec2(0.0, 1.0);
	// Match the projected canopy shadow. Vertex motion keeps cached tree
	// slices live, independent of the camera and cache refreshes.
	if (v_custom.b > .01 && v_custom.b < .455 && v_custom.g > .0) {
		float h = v_custom.r * 320.0 - 32.0;
		vec2 origin = MODEL_MATRIX[3].xy - u_up_dir * h;
		float fraction = (v_custom.b - .02) / .42;
		float phase = u_wind_phase + dot(origin, vec2(.032, .021)) + fraction * 1.35;
		float wave = sin(phase) + .30 * sin(phase * 1.97 + 1.15);
		float amp = v_custom.g * clamp(u_wind_strength, .5, 1.65);
		vec2 delta = vec2(.22 * wave, .1 * cos(phase * .82 + .4)) * amp;
		float a = sin(phase * .75) * .004 * amp;
		mat2 spin = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
		VERTEX = spin * VERTEX + vec2(dot(delta, ax) / dot(ax, ax), dot(delta, ay) / dot(ay, ay));
		v_axis_x = spin * v_axis_x;
		v_axis_y = spin * v_axis_y;
		v_custom.b = min(.45, v_custom.g * .45);
		v_custom.g = 0.0;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float clock_hand(vec2 p, vec2 axis, float radius, float width) {
	float d = length(p-axis*clamp(dot(p,axis),-2.,radius));
	return 1. - smoothstep(width-.46,width+.46,d);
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
	bool is_foliage = (v_custom.b > 0.01 && v_custom.b < 0.455);
	float leaf_w = is_foliage ? clamp(v_custom.b / 0.45, 0.0, 1.0) : 0.0;
	if (is_foliage) {
		// Level 2 GPU Micro Leaf Flutter: gentle natural leaf-only rustle with ZERO whole-tree wobble!
		vec2 cell = floor(UV / (TEXTURE_PIXEL_SIZE * 3.0));
		float f_phase = u_leaf_phase + dot(cell, vec2(12.7, 31.3)) + v_custom.r * 95.0;
		vec2 flutter = vec2(sin(f_phase), cos(f_phase * 0.87 + 1.3)) * (TEXTURE_PIXEL_SIZE * 0.42 * leaf_w * clamp(u_wind_strength, 0.5, 1.6));
		sample_uv += flutter;
	}
	vec4 tex = texture(TEXTURE, sample_uv);
	// Only the new city strips encode a material in their alpha byte.
	// Ordinary sprites and translucent panes keep their coverage channel.
	bool stock = v_custom.b > .500 && v_custom.b < .508;
	bool facade = v_custom.b > .472 && v_custom.b < .476;
	int tag = (stock || facade) ? int(floor(tex.a * 255.0 + .5)) : 0;
	// Generated shops mix real translucent glass with opaque sign codes.
	bool coded = stock || (facade && (tag == 128 || tag == 160 || tag == 192 || tag >= 224));
	float out_alpha = (coded && tag != 0 ? 1.0 : tex.a) * v_custom.a;
	if (out_alpha < 0.04) {
		discard;
	}

	// The projected fragment already includes its height. Evaluate the same
	// soft aperture on every layer; keep the pavement and the far side intact.
	float world_z = v_custom.r * 320.0 - 32.0;
	// A lower slice projecting inside the next opaque floor will be painted
	// over. Reject it before tracing light rays. Preserve the entire soft
	// aperture, the stairwell, the outer edge and every crossfading floor.
	if (u_plate_run.w > 0.0 && world_z + 1.5 < u_plate_run.w) {
		float pitch = u_plate_origin.z;
		float plane_z = max(.5, floor((world_z + 1.5) / pitch + .5) + .5) * pitch;
		vec2 q = v_world_pos - u_up_dir * plane_z - u_plate_origin.xy;
		if (abs(abs(q.x) - u_plate_run.z) < u_plate_run.x && abs(q.y) < u_plate_run.y) {
			vec2 delta = v_world_pos - (u_player_pos.xy + u_up_dir * u_player_pos.z);
			if (u_opening <= .001 || dot(delta, delta) > 6400.0) {
				discard;
			}
		}
	}
	float visibility = 1.0;
	bool parked = stock && v_custom.b > .504;
	bool painted = parked || (v_custom.b > 0.84 && v_custom.b < 0.85);
	bool structure = v_custom.b > 0.455 && v_custom.b < 0.52;
	if (u_opening > 0.001 && (structure || is_foliage || painted)) {
		vec2 offset = v_world_pos - (u_player_pos.xy + u_up_dir * u_player_pos.z);
		float y = dot(offset, u_up_dir);
		float dz = world_z - u_player_pos.z;
		float front = min(dz - y, dz);
		vec2 q = vec2(dot(offset, vec2(-u_up_dir.y, u_up_dir.x)), y - 9.0);
		q /= vec2(66.0, 60.0);
		float r2 = dot(q, q);
		if (r2 < 1.0 && front > 0.4) {
			float radius = sqrt(r2 / u_opening);
			float open = smoothstep(0.4, 3.0, front) * (1.0 - smoothstep(.26, 1.0, radius));
			// Compensate for many overlapping slices on solid roofs. Thin
			// obstacles have fewer layers, so keep more of their edge detail.
			float layers = structure && v_custom.b > 0.465 && v_custom.b < 0.485 ? 9.0 : 3.0;
			visibility = (1.0 - open) / (1.0 + layers * open);
			if (visibility < 0.001) { discard; }
		}
	}
	// This section follows the fixed room boundary, never the player.
	// Keep the near sill. Fade only the upper part of a neighbouring
	// surface which actually projects across the current room's volume.
	// The opposite wall, room contents and neighbouring rooms stay intact.
	// A high street canopy crossing the exposed room is also above its cut plane.
	// This follows the room geometry at any camera angle. No actor-centred halo.
	bool overhang = MEASURE_APERTURES && u_occ_params.w > 2.5 && is_foliage;
	if (u_occ_params.w > 1.5 && (structure || overhang) && u_room_reveal > 0.001) {
		float h = world_z - u_occ_params.x;
		if (h > 6.0 && (overhang || h < 34.0)) {
			// A non-rectangular hall must not include the closed rooms
			// inside its bounding box. Test the same rectangles as its lid.
			vec2 foot = v_world_pos - u_up_dir * world_z;
			float z1 = max(0.0, h - 24.0);
			float z2 = h - 2.0;
			vec2 mid = foot + u_up_dir * ((z1 + z2) * 0.5);
			vec2 reach = abs(u_up_dir) * ((z2 - z1) * 0.5);
			vec2 side = vec2(-u_up_dir.y, u_up_dir.x);
			float mask = 0.0;
			for (int part = 0; part <= u_annex_count; ++part) {
				vec4 room = u_room_extent;
				if (part > 0) { room = u_annexes[part - 1]; }
				vec2 base = foot - room.xy;
				vec2 edge = abs(base) - room.zw;
				vec2 room_edge = room.zw + reach - abs(mid - room.xy);
				float clearance = dot(room.zw, abs(side)) - abs(dot(base, side));
				float weight = smoothstep(-0.75, 0.5, max(edge.x, edge.y))
					* smoothstep(0.0, 4.5, min(clearance, min(room_edge.x, room_edge.y)));
				mask = max(mask, weight);
			}
			mask *= smoothstep(6.0, 15.0, h) * u_room_reveal;
			visibility *= (1.0 - mask) / (1.0 + 7.0 * mask);
			if (visibility < 0.001) { discard; }
		}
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

		// Architectural pigments are authored on the source strips. Never
		// classify clothing, foliage, blood decals or signage by tint alone.
		bool casement = MEASURE_APERTURES && v_custom.b > .485 && v_custom.b < .488;
		bool shopfront = casement || (v_custom.b > .493 && v_custom.b < .50);
		bool masonry = v_custom.b > 0.465 && v_custom.b < 0.485;
		bool fired = masonry && tex.r > 0.245 && tex.r > tex.g * 1.68 && tex.g > tex.b * 1.10;
		bool tile = fired && v_custom.b > 0.475;
		bool inset_pane = masonry && tex.a > 0.99 && tex.r < .15 && tex.b < .26
				&& tex.b - tex.r > .058 && tex.g - tex.r > .028;
		bool is_glass = coded ? (tag == 224 || tag == 192) : (inset_pane || (tex.a > .06 && tex.a < .81 && tex.b > tex.r + .034));
		vec2 cell = floor(v_local) + vec2(.5);
		if (tile) {
			// Rolled clay profile across the pitch. Soften the original
			// high-frequency speckle without blurring the crest or gutters.
			float rib = mod(cell.x, 3.0) - 1.5;
			float lip = step(3.0, mod(abs(cell.y), 4.0));
			vec2 pitch = v_axis_y * sign(cell.y) * (.50 + lip * .19);
			normal = normalize(vec3(pitch + v_axis_x * rib * .27 + n_xy * .16, 1.0));
			vec3 wash = (left.rgb + right.rgb + up.rgb + down.rgb) * .25;
			tex.rgb = mix(tex.rgb, wash, continuous * .39) * (1.09 - .07 * abs(rib) - .15 * lip);
			ao = mix(ao, 1.0, .44);
		} else if (fired) {
			// Stretcher bond. Porous mortar keeps a matte, recessed seam.
			float course = floor(world_z / 1.7 + .01);
			float along = abs(grad_local.x) > abs(grad_local.y) ? cell.y : cell.x;
			float joint = step(4.0, mod(along + 2.0 * mod(course, 2.0), 5.0));
			float bevel = step(.48, fract(world_z / 1.7 + .01));
			tex.rgb = mix(tex.rgb, vec3(.39,.31,.26), joint * .29);
			ao *= 1.06 - bevel * .13 - joint * .095;
			normal = normalize(normal + vec3(0.0,0.0,.11 - bevel * .18));
		}
		// Thin two-sided panes often have air on both sides. Recover a
		// consistent vertical plane instead of reflecting as a horizontal lid.
		if (is_glass && (masonry || shopfront)) {
			vec2 across = !shopfront && abs(grad_local.x) > abs(grad_local.y) ? v_axis_x : v_axis_y;
			across *= dot(across, u_up_dir) > 0.0 ? -1.0 : 1.0;
			normal = normalize(vec3(across, 0.07));
		}
		vec2 base_xy = v_world_pos - u_up_dir * world_z;
		vec3 pos_3d = vec3(base_xy, world_z);
#ifdef HAND_SURFACE
		// Local, opaque pigment replacement. Keep real panes, actor layers,
		// lettering, emissive lamps and every opacity/coverage byte intact.
		bool fixture = v_custom.b > .455 && v_custom.b < .464;
		if (hand_treated && !is_glass && (masonry || stock || fixture || is_foliage)
				&& !(coded && (tag==128 || tag==160))) {
			float exposure = smoothstep(.61,.995,normal.z);
			if (masonry && v_custom.b<.475) exposure *= .15;
			if (is_foliage) exposure *= smoothstep(.42,1.,leaf_w);
			float kind = is_foliage ? 3. : (masonry ? 0. : (tex.r > tex.g*1.28 && !parked ? 2. : 1.));
			tex.rgb = enamel(tex.rgb, cell, world_z, exposure, kind, u_wetness, hand_finish);
		}
#endif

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
					bool measured = MEASURE_APERTURES && occ_active > 2.5;
					float s_step = measured ? 2.0 : max(step_len, 2.2);
					float max_reach = clamp(0.72 / max(sun_d.z, 0.28), 0.70, 1.45) * (s_step * 14.0);
					float slope = max(0.,sun_d.z)/max(.075,length(sun_d.xy));
					if (measured) max_reach = min(36.,max(.01,ceil_z-world_z)/max(.01,slope));
					vec2 ray_p = measured ? floor(base_xy)+.5 : base_xy + normal.xy * (step_len * 0.8);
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
							if (measured && so > .42) {
								float hit_z = (world_z - floor_z + dist_s * slope)*31./(ceil_z-floor_z);
								sun_vis = aperture_weight(ray_p + sun_xy*dist_s,hit_z) * (1.-dist_s*.009);
							}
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
				// A plan with a baked window field stores its longer-range sky
				// exposure in G. The R channel retains the same hard blockers.
				if (occ_active > 1.5) {
					vec2 uv = (base_xy - u_occ_origin) / u_occ_size;
					bounce = max(bounce, texture(u_occ_map, uv).g * day_k);
				}
				// Daytime: comfortable bright indoor daylight bounce (unified across RV, Shop & Apartments!)
				// Nighttime: deep moody shadow requiring flashlight!
				vec3 base_fill = u_ambient_color * mix(0.18, 0.62, day_k) * height_ao;
				vec3 indirect_bounce = (u_sun_color * 0.45 + u_ambient_color * 0.55) * bounce * mix(0.18, 0.86, day_k);
				through_window = sun_vis;
				vec3 direct_shaft = direct * (sun_lit * 0.78 + 0.22) * sun_vis * mix(0.45, 0.96, day_k);
				if (MEASURE_APERTURES && occ_active > 2.5) {
					// Diffuse sky stays neutral. Warm reflected sunlight is confined to lit panes.
					direct_shaft *= vec3(1.22,1.13,.98);
					indirect_bounce *= mix(vec3(1.),vec3(1.12,1.11,1.07),day_k);
				}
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

		bool bulb = !stock && v_custom.b > 0.50 && v_custom.b < 0.52;
		float film = is_indoor ? 0.0 : u_wetness * (0.22 + normal.z * 0.78);
		vec3 view_dir = normalize(vec3(-u_up_dir.x * 0.55, -u_up_dir.y * 0.55, 0.84));
		vec3 spec_accum = vec3(0.0);
		float gloss = is_glass ? 0.40 : ((painted ? 0.105 : (tile ? .049 : .018)) + film * (tile ? .13 : .07));
		float gloss_power = is_glass ? 38.0 : ((painted || tile) ? 18.0 : 9.0);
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
			float sky = cloud_cover(base_xy + reflected.xy * 94.0 + u_sun_proj * world_z);
			float fres = pow(1.0 - clamp(abs(dot(normal, view_dir)), 0.0, 1.0), 3.0);
			float sun_energy = dot(direct, LUMA);
			vec3 sky_color = u_ambient_color * mix(vec3(.69, .99, 1.30), vec3(1.02,1.07,1.12), sky);
			sky_color += direct * (0.11 + 0.13 * sky);
			// A soft sky stripe and a thinner edge, anchored to the pane
			// with only the reflection parallax responding to the camera.
			float tangent = dot(base_xy, vec2(-normal.y, normal.x));
			float z = world_z;
			float pane_weight = 1.0;
			if (casement) {
				// One two-texel pane per residential slice. Adjacent
				// projections share a smooth, complementary coverage ramp.
				// The 1.19 pitch is the one used by SlabPlan.
				float facing = dot(v_axis_y, u_up_dir);
				float pitch = clamp(abs(facing) * u_shadow_step * 1.19, .01, 1.9);
				float mid = max(.19, pitch * .5);
				float width = min(mid, 1. - mid);
				pane_weight = (1. - smoothstep(mid - width, mid + width, abs(v_local.y)))
					* min(1., pitch / .38);
				z += v_local.y * sign(facing) / max(.3, abs(facing));
			} else if (shopfront) {
				// The authored lobby has one translucent texel per slice.
				// Adjacent slices overlap when projected. Feather their shared
				// part so the pane has one optical thickness through a turn.
				float facing = dot(v_axis_y, u_up_dir);
				float pitch = clamp(abs(facing) * u_shadow_step, .01, .999);
				float edge = abs(fract(v_local.y) - .5);
				pane_weight = smoothstep(.0, min(.5, 1.0 - pitch), .5 - edge) * min(1.0, pitch * 2.0);
				z += (fract(v_local.y) - .5) * sign(facing) / max(.3, abs(facing));
			}
			float phase = tangent * .034 + z * (shopfront ? -.030 : .023)
					+ dot(view_dir.xy, vec2(-normal.y, normal.x)) * .46;
			float band = abs(fract(phase) - .5);
			float streak = .16 * (1.0 - smoothstep(.05, .21, band))
					+ .12 * (1.0 - smoothstep(.0,.037,abs(band - .24)));
			float gain = (inset_pane ? .20 : .10) + .30 * fres + streak * (.4 + sun_energy * .65);
			lit *= vec3(.88, .95, 1.0);
			if (shopfront) {
				// Reflected sky above a darker street. Keep the interior visible
				// below the transom and let only a thin highlight reach white.
				float horizon = smoothstep(3.0, 23.0, z + 2.0 * sky);
				gain += .08 + .37 * horizon + streak * 1.25;
				out_alpha = min(.62, out_alpha + .07 * horizon + fres * .18 + streak * .50) * pane_weight;
			} else if (!inset_pane) {
				out_alpha = min(.89, out_alpha * .95 + fres * .105 + streak * .28);
			}
			lit += sky_color * gain * through_window;
		}

		// All four dials carry signed pixel offsets in their G/B channels.
		if (stock && tag == 144) {
			vec2 dial = round(tex.gb*255.) - vec2(222.,143.);
			float hand = max(clock_hand(dial,u_hands.xy,7.6,1.21),clock_hand(dial,u_hands.zw,11.6,.82));
			lit = mix(lit + vec3(1.,.72,.26)*u_night*.67, vec3(.062,.10,.15), hand);
		}
		if (coded && !parked && (tag == 128 || tag == 160 || tag == 192)) {
			float strength = tag == 160 ? 1.75 : (tag == 128 ? 1.15 : .64);
			lit += tex.rgb * strength * smoothstep(.015, .77, u_night);
		}

		// Soft filmic highlight shoulder: prevents noon sunlight white-out while keeping shadows & night untouched!
		vec3 excess = max(lit - vec3(0.68), vec3(0.0));
		lit = min(lit, vec3(0.68)) + excess / (1.0 + excess * 3.125);
		lit = mix(lit, vec3(1.0, 0.96, 0.90), clamp(v_custom.g, 0.0, 1.0));
		COLOR = vec4(lit, out_alpha * visibility);
	}
	}
}
