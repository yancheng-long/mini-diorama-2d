shader_type canvas_item;

// Matching real-time 2.5D lighting shader for the ground map (asphalt, sidewalks, park)
// so streetlights, car headlights, tactical flashlight & muzzle flash illuminate the road
// with exact spatial continuity with the stacked sprites!

const int MAX_LIGHTS = 16;

uniform vec3 u_sun_dir = vec3(0.55, 0.35, 0.75);
uniform vec3 u_sun_color = vec3(1.10, 0.92, 0.74);
uniform vec3 u_ambient_color = vec3(0.38, 0.40, 0.46);

uniform int u_light_count = 0;
uniform vec4 u_light_pos[MAX_LIGHTS];
uniform vec4 u_light_col[MAX_LIGHTS];
uniform vec2 u_light_dir[MAX_LIGHTS];

varying vec2 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	vec3 normal = vec3(0.0, 0.0, 1.0);
	vec3 pos_3d = vec3(v_world_pos, 0.0);

	float sun_ndl = max(dot(normal, normalize(u_sun_dir)), 0.0);
	vec3 total_light = u_ambient_color + u_sun_color * sun_ndl;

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
				vec2 d_xy = v_world_pos - lpos.xy;
				float d_len = length(d_xy);
				vec2 to_px_xy = d_xy / max(d_len, 0.0001);
				float spot_dot = dot(to_px_xy, u_light_dir[i]);
				att *= smoothstep(cone_cos, cone_cos + 0.28, spot_dot);
				att *= smoothstep(2.0, 18.0, d_len);
			}

			float l_ndl = max(dot(normal, ldir), 0.15);
			total_light += u_light_col[i].rgb * att * l_ndl;
		}
	}

	COLOR = vec4(tex.rgb * total_light, tex.a);
}
