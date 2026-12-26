shader_type spatial;
render_mode unshaded;
// The 96 px shop type is baked at 0.0065 m/px. Each ideograph occupies
// a square advance. Stack them without turning or mirroring individual glyphs.
void vertex() {
	if (length(MODEL_MATRIX[1].xyz) < 0.96) {
		float centre = (floor(VERTEX.x / 0.624) + 0.5) * 0.624;
		VERTEX.xy -= vec2(centre);
	}
}
void fragment() {
	ALBEDO = vec3(1.0, 0.941, 0.798);
}
