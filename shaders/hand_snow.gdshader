shader_type canvas_item;
render_mode unshaded;
uniform float elapsed;
uniform float amount;
uniform vec2 drift;

float salt(vec2 p) {
	vec3 h=fract(p.xyx*vec3(.1031,.1030,.0973));
	h+=dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}
float flurry(vec2 px,float span,vec2 velocity,float scale) {
	vec2 grid=(px-velocity*elapsed+drift*scale)/span;
	vec2 k=floor(grid);
	vec2 h=vec2(salt(k),salt(k+17.));
	vec2 center=.20+.57*h+vec2(.095*sin(elapsed*1.2+6.3*h.y),0.);
	float r=length((fract(grid)-center)*span);
	return (1.-smoothstep(scale*.5,scale*1.48,r))*(.29+.62*h.y);
}
void fragment(){
	vec2 p=SCREEN_UV/SCREEN_PIXEL_SIZE;
	float f=flurry(p,29.,vec2(9.,26.),.86);
	f+=flurry(p,46.,vec2(15.,44.),1.38);
	f+=flurry(p,86.,vec2(25.,79.),2.32);
	COLOR=vec4(.84,.90,1.,min(.93,f)*amount);
}
