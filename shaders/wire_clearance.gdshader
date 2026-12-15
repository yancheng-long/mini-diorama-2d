shader_type canvas_item;

// Cables are sparse, cached polylines above the stack. A small clearance
// keeps a crossing wire readable on either side without redrawing the span.
uniform vec2 body;
varying vec2 offset;

void vertex() {
	offset = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy - body;
}

void fragment() {
	COLOR.a *= smoothstep(6.5, 22.0, length(offset));
}
