// Both cloud layers live on the ground plane. Project elevated receivers
// onto that plane along the same ray as the directional shadow caster.
uniform sampler2D u_cloud_map : filter_linear, repeat_enable;
uniform vec3 u_cloud_scale;
uniform vec2 u_cloud_edge;
uniform vec4 u_cloud_drift;
uniform float u_cloud_strength = 0.0;

float cloud_cover(vec2 ground_xy) {
	if (u_cloud_strength <= 0.0001) {
		return 0.0;
	}
	vec2 uv = ground_xy * u_cloud_scale.xy;
	float body = texture(u_cloud_map, uv + u_cloud_drift.xy).r;
	float detail = texture(u_cloud_map, vec2(uv.y, -uv.x) * u_cloud_scale.z + u_cloud_drift.zw).r;
	return smoothstep(u_cloud_edge.x, u_cloud_edge.y, mix(body, detail, 0.21)) * u_cloud_strength;
}

vec3 transmitted_sun(vec3 sun, float cloud) {
	return sun * (1.0 - cloud * vec3(0.79, 0.735, 0.64));
}
