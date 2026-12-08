shader_type canvas_item;

// Pure 2.5D Sprite-Stack Lighting Shader:
// Reconstructs 3D surface normals per pixel from slice alpha gradients + MODEL_MATRIX,
// then evaluates real 3D directional sunlight + up to 16 dynamic 3D point/spot lights!

const int MAX_LIGHTS = 16;

uniform vec3 u_sun_dir = vec3(0.55, 0.35, 0.75);
uniform vec3 u_sun_color = vec3(1.10, 0.92, 0.74);
uniform vec3 u_ambient_color = vec3(0.38, 0.40, 0.46);
uniform vec2 u_up_dir = vec2(0.0, -1.0);

uniform int u_light_count = 0;
uniform vec4 u_light_pos[MAX_LIGHTS];   // xyz = world 3D pos, w = radius
uniform vec4 u_light_col[MAX_LIGHTS];   // rgb = color * intensity, w = cone_cos (-1 = omni, >0 = spot)
uniform vec2 u_light_dir[MAX_LIGHTS];   // xy = spotlight forward dir (normalized)

varying vec2 v_world_pos;
varying vec2 v_axis_x;
varying vec2 v_axis_y;
varying vec4 v_custom; // r = height_z / 64.0, g = hit_flash (0..1)

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	vec2 ax = MODEL_MATRIX[0].xy;
	vec2 ay = MODEL_MATRIX[1].xy;
	v_axis_x = length(ax) > 0.0001 ? normalize(ax) : vec2(1.0, 0.0);
	v_axis_y = length(ay) > 0.0001 ? normalize(ay) : vec2(0.0, 1.0);
	v_custom = COLOR;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	if (tex.a < 0.05) {
		discard;
	}

	// 1. Reconstruct true 3D surface normal from slice alpha gradient + sprite rotation
	vec2 px = TEXTURE_PIXEL_SIZE;
	float a_r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
	float a_l = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
	float a_d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
	float a_u = texture(TEXTURE, UV - vec2(0.0, px.y)).a;

	vec2 grad_local = vec2(a_l - a_r, a_u - a_d);
	float edge_mag = length(grad_local);
	vec2 n_xy = grad_local.x * v_axis_x + grad_local.y * v_axis_y;
	vec3 normal = normalize(vec3(n_xy * 2.5, mix(1.0, 0.28, clamp(edge_mag * 1.45, 0.0, 1.0))));

	// Reconstruct true 3D world position of this slice pixel
	float world_z = v_custom.r * 64.0;
	vec2 base_xy = v_world_pos - u_up_dir * world_z;
	vec3 pos_3d = vec3(base_xy, world_z);

	// 2. Real 3D Directional Sunlight + Self-Shadowing
	vec3 sun_d = normalize(u_sun_dir);
	float ndl = dot(normal, sun_d);
	// Crisp lit side vs shaded side (明暗交界线)
	float sun_lit = smoothstep(-0.18, 0.85, ndl);
	float height_ao = mix(0.74, 1.06, clamp(world_z / 28.0, 0.0, 1.0));
	vec3 total_light = u_ambient_color * height_ao + u_sun_color * sun_lit;

	// 3. Real Dynamic 3D Point & Spot Lights (streetlights, headlights, flashlight, muzzle flash)
	for (int i = 0; i < MAX_LIGHTS; i++) {
		if (i >= u_light_count) {
			break;
		}
		vec3 lpos = u_light_pos[i].xyz;
		float rad = u_light_pos[i].w;
		vec3 to_l = lpos - pos_3d;
		float dist = length(to_l);
		if (dist < rad) {
			vec3 ldir = to_l / max(dist, 0.001);
			float att = 1.0 - (dist / rad);
			att = att * att;

			float cone_cos = u_light_col[i].w;
			if (cone_cos > -0.5) {
				vec2 to_px_xy = normalize(base_xy - lpos.xy + vec2(0.0001));
				float spot_dot = dot(to_px_xy, u_light_dir[i]);
				att *= smoothstep(cone_cos, cone_cos + 0.28, spot_dot);
			}

			// True directional illumination on the light-facing side of the sprite stack!
			float l_ndl = max(dot(normal, ldir), 0.0);
			total_light += u_light_col[i].rgb * att * (l_ndl * 0.90 + 0.10);
		}
	}

	vec3 final_rgb = tex.rgb * total_light;
	final_rgb = mix(final_rgb, vec3(1.9, 1.85, 1.75), v_custom.g);
	COLOR = vec4(final_rgb, tex.a);
}
