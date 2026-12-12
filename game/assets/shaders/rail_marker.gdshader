shader_type spatial;
render_mode unshaded;

// Keep the amber lens legible through a bend on a low-resolution phone.
// Scale around the mounting point so the base remains seated on the rail.
varying float response;
void vertex() {
	vec3 centre = MODELVIEW_MATRIX[3].xyz;
	float d = length(centre);
	float scale = clamp(d * 0.057, 1.0, 3.1);
	VERTEX.xz *= scale;
	VERTEX.y = (VERTEX.y + 0.063) * scale - 0.063;
	float towards = -centre.z / max(d, 0.01);
	response = smoothstep(0.6, 0.96, towards) * (1.0 - smoothstep(48.0, 100.0, d));
}
void fragment() {
	float trim = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float lens = smoothstep(0.035, 0.13, trim + min(fwidth(UV.y) * 0.18, 0.15));
	ALBEDO = mix(vec3(0.035), vec3(1.0, 0.44, 0.055) * (0.24 + 1.25 * response), lens);
}
