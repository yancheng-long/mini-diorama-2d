// Identical source-pixel treatment in the game and in the catalogue.
// age, physical damage, snow cover, colour temperature (-1..1).
uniform vec4 hand_finish = vec4(0.0);
uniform bool hand_treated = false;

float enamel_hash(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float enamel_field(vec2 p) {
	vec2 a = floor(p);
	vec2 t = fract(p);
	t = t*t*(3.0-2.0*t);
	return mix(mix(enamel_hash(a), enamel_hash(a+vec2(1.,0.)),t.x),
		mix(enamel_hash(a+vec2(0.,1.)),enamel_hash(a+1.),t.x),t.y);
}

// Each mark chooses one opaque pigment. No reduction of sprite coverage.
// Coordinates stay on object-local texels as the camera rotates and zooms.
// kind: 0 stone, 1 metal, 2 wood, 3 living foliage, 4 ground.
vec3 enamel(vec3 base, vec2 px, float z, float exposed, float kind, float wet, vec4 recipe) {
	vec2 cell = floor(px);
	float course = floor(z/.85+.15);
	vec2 p = cell + vec2(.13,-1.) * course;
	float grain = enamel_hash(cell+course*vec2(17.,1.));
	float patch = enamel_field(p*.112)*.61+enamel_field(p*.39)*.25+grain*.14;
	float luma = dot(base,vec3(.255,.65,.095));
	vec3 pigment = base * (vec3(1.)+vec3(.17,.024,-.15)*recipe.w);
	if (kind != 3. && (recipe.x > .001 || recipe.y > .001 || wet > .001)) {
		float age = recipe.x;
		float wear = recipe.y;
		float streak = enamel_field(p*vec2(.5,.037)+vec2(12.,2.));
		float low = .12 * (1. - smoothstep(0.,20.,z));
		float stain = .62*patch + .38*streak - low;
		pigment = mix(pigment,vec3(luma)*vec3(1.05,1.0,.90),age*.44);
		pigment *= 1. - age*(.055+.10*(1.-patch));
		if (stain < age*.46) {
			pigment *= vec3(.70,.71,.67) + .16*grain;
			if (stain < age*.27 && kind != 1.) {
				pigment = mix(pigment,vec3(.23,.258,.145)*(.67+.62*grain),.56);
			}
		}
		if (1.-patch < wear*.48) {
			vec3 undercoat = kind==1.?vec3(.475,.251,.14):kind==2.?vec3(.43,.325,.219):vec3(.65,.596,.48);
			pigment = undercoat * (.51 + .38*grain + .38*luma);
			if (1.-patch < wear*.38) pigment *= vec3(.54,.51,.48);
		}
		if (wet>.001 && streak > .73-wet*.23 && kind!=4.) {
			pigment *= 1.-wet*.17;
		}
	}
	if (recipe.z > .001 && exposed > .015 && patch < recipe.z*exposed) {
		pigment=vec3(.78,.84,.90) * (.78 + grain*.15 + .12*exposed);
		if (kind==4.) pigment *= .75 + .37*luma + .08*patch;
	}
	return clamp(pigment,vec3(0.),vec3(1.));
}
