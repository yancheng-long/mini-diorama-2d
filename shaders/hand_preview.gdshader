shader_type canvas_item;
render_mode unshaded;
#include "res://shaders/hand_finish.gdshaderinc"
uniform float wet = 0.;
uniform float night = 0.;
uniform float split = -1.;
uniform float kind = 0.;
varying vec2 coord;
varying vec4 layer;

void vertex() {
	coord=VERTEX;
	layer=COLOR;
}
void fragment() {
	vec4 t=texture(TEXTURE,UV);
	if (t.a<.02) discard;
	int tag=int(round(t.a*255.));
	bool sign=tag==128 || tag==160 || tag==192;
	bool coded=layer.g > .1 && (layer.g<.75 || sign || tag>=224);
	if (coded) t.a = 1.;
	float z=layer.r*320.;
	float height=layer.b;
	float weather=wet;
	vec4 fx=hand_finish;
	float dark=night;
	if (split>0. && SCREEN_UV.x<split) {
		fx=vec4(0.);
		weather=0.;
		dark=0.;
	}
	if (layer.a<.9) {
		COLOR=vec4(t.rgb,t.a);
	} else {
		float top=smoothstep(.47,.98,height);
		bool glass=coded && (sign || tag==224);
		if (!glass && hand_treated) {
			t.rgb=enamel(t.rgb,coord,z,mix(.08,1.,top),kind,weather,fx);
		}
		vec3 albedo=t.rgb*(.85+.19*height);
		albedo*=mix(vec3(1.036,1.015,1.),vec3(.38,.47,.70),dark);
		albedo*=1.-weather*.13;
		if (coded && sign) albedo+=t.rgb*dark*1.2;
		if (glass && !sign) albedo+=vec3(.06,.095,.14)*(1.-dark);
		COLOR=vec4(albedo,t.a);
	}
}
