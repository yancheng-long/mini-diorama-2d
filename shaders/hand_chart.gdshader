shader_type canvas_item;
render_mode unshaded;
varying float terrain;

void vertex() {
	terrain=1.-COLOR.r;
}

void fragment() {
	vec4 px=texture(TEXTURE,UV);
	if (px.a<.001) discard;
	// Ground alpha is an invasion threshold. Sprite alpha stores material tags.
	COLOR=vec4(px.rgb*mix(vec3(1.02,1.,.92),vec3(.90,.91,.86),terrain),1.);
}
