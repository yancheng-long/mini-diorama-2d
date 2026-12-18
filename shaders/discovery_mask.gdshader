shader_type canvas_item;
render_mode unshaded;

// One color per stack. Overlapping slices must not accumulate opacity.
varying vec4 ink;
void vertex() {
	ink = COLOR;
}

void fragment() {
	if (texture(TEXTURE, UV).a < 0.15) { discard; }
	// Store RGB565 plus strength in an opaque pixel. Disabling blending on
	// a CanvasGroup child breaks the following passes on GL Compatibility.
	vec3 rgb = floor(ink.rgb * vec3(31.0, 63.0, 31.0) + 0.5);
	vec2 bits = vec2(rgb.r * 8.0 + floor(rgb.g / 8.0), mod(rgb.g, 8.0) * 32.0 + rgb.b);
	COLOR = vec4(bits / 255.0, ink.a, 1.0);
}
