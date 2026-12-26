shader_type spatial;
#include "street_beam.gdshaderinc"
// Recessed backlit enamel inside a narrow, folded metal case.
uniform bool night = false;
varying vec2 local;
varying vec2 radius;
varying float face;

void vertex() {
	radius = 0.5 * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	local = VERTEX.xy * radius * 2.0;
	face = abs(NORMAL.z);
}

void fragment() {
	vec2 dist = radius - abs(local);
	float edge = min(dist.x, dist.y);
	float aa = clamp(fwidth(edge), 0.012, 0.12);
	float panel = face * smoothstep(0.038 - aa, 0.038 + aa, edge);
	float rim = panel * (1.0 - smoothstep(0.052, 0.075 + aa, edge));
	vec3 enamel = mix(vec3(0.024, 0.035, 0.064), COLOR.rgb, 0.68);
	vec3 band = mix(enamel, vec3(1.0, 0.75, 0.39), rim * 0.78);
	EMISSION = band * panel * (night ? 0.94 : 0.29);
	ALBEDO = mix(vec3(0.072), enamel * 0.4, panel);
	ROUGHNESS = 0.57;
}
