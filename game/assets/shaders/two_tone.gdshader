shader_type spatial;
// Two-tone "panda" paint: `top` above the split height, `bottom` below it (sills, bumpers, lower doors).
// Height is taken in the mesh's own space, so the line stays level on the body as the car rolls.
uniform vec3 top : source_color = vec3(0.9, 0.9, 0.88);
uniform vec3 bottom : source_color = vec3(0.03, 0.03, 0.035);
uniform float split = 0.5;
varying float h;
void vertex() {
	h = VERTEX.y;
}
void fragment() {
	float t = smoothstep(split - 0.006, split + 0.006, h);
	ALBEDO = mix(bottom, top, t);
	METALLIC = 0.18;
	ROUGHNESS = mix(0.5, 0.44, t);
	SPECULAR = 0.45;
	CLEARCOAT = 0.3;
	CLEARCOAT_ROUGHNESS = 0.28;
}
