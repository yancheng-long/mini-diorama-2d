shader_type canvas_item;
render_mode unshaded;

uniform vec2 map_half;
uniform vec2 down;
varying vec2 p;

void vertex() {
	p = VERTEX;
}

float box_distance(vec2 at) {
	vec2 d = abs(at) - map_half;
	return length(max(d, vec2(0.0))) + min(max(d.x, d.y), 0.0);
}

void fragment() {
	// A narrow concrete slab over a matte ground. Only the lip projects
	// towards the camera. The contact shadow remains attached to the map.
	float edge = box_distance(p);
	float foot = box_distance(p - down * 8.0);
	float shadow = max(foot, 0.0);
	vec2 grain = fract(floor(p) * vec2(123.34, 456.21));
	grain += dot(grain, grain + 45.32);
	float speckle = fract(grain.x * grain.y) - .5;
	float stone = .64 + .44 * (1.0 - smoothstep(.0, 1.8, edge))
			- .33 * smoothstep(.5, 7.0, edge) + speckle * .21;
	float matte = .51 - .22 * exp(-shadow * .032) - .16 * exp(-shadow * .19) + speckle * .042;
	matte = mix(matte, 1.0, smoothstep(72.0, 253.0, edge));
	vec3 wall = COLOR.rgb * vec3(1.14,1.08,1.0) * stone;
	vec3 base = COLOR.rgb * matte;
	COLOR.rgb = mix(wall, base, smoothstep(-.6, .6, foot));
}
