shader_type spatial;
// Procedural asphalt + lane markings. UV.x = lateral metres from centre, UV.y = distance along road (m).
uniform float half_width = 3.5;
void fragment() {
	float x = UV.x;
	float s = UV.y;
	vec3 asphalt = vec3(0.105, 0.108, 0.12);
	float lane = 1.0 - smoothstep(0.25, 0.95, abs(abs(x) - 1.75));
	asphalt *= 1.0 - 0.16 * lane;                       // darker tyre lanes
	asphalt *= 0.94 + 0.06 * sin(s * 0.37) * sin(x * 2.1 + s * 0.05);  // broad patchiness
	float edge = 1.0 - smoothstep(0.05, 0.09, abs(abs(x) - (half_width - 0.3)));
	float dash = step(fract(s / 9.0), 0.45);
	float centre = (1.0 - smoothstep(0.05, 0.09, abs(x))) * dash;
	vec3 col = mix(asphalt, vec3(0.82, 0.82, 0.8), edge);
	col = mix(col, vec3(0.9, 0.68, 0.12), centre);
	ALBEDO = col;
	ROUGHNESS = 0.82;
	SPECULAR = 0.35;
}
