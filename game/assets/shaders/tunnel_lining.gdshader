shader_type spatial;
render_mode cull_disabled;
#include "tunnel_light.gdshaderinc"
// UV.x spans 0..4 around the vault. Each unit of UV.y is 4 m along
// the bore. Use the same 12 m cadence as the paired ceiling fittings.
uniform sampler2D concrete : source_color, filter_linear_mipmap, repeat_enable;
void fragment() {
	float wall = min(UV.x, 4.0 - UV.x);
	float spill = tube_spill(UV.y * 4.0);
	float aa = clamp(fwidth(UV.y), 0.008, 0.18);
	float seam = 1.0 - smoothstep(0.01, 0.015 + aa, abs(fract(UV.y + 0.5) - 0.5));
	float band = smoothstep(0.28, 0.31, wall) * (1.0 - smoothstep(0.4, 0.42, wall));
	float soffit = smoothstep(0.53, 1.12, wall);
	float fixture = 1.0 - smoothstep(0.015, 0.43, abs(wall - 1.57));
	vec3 grain = texture(concrete, UV * vec2(1.4, 1.0)).rgb;
	vec3 pigment = mix(vec3(0.72, 0.74, 0.76), vec3(0.28, 0.3, 0.33), soffit);
	pigment = mix(pigment, vec3(0.1, 0.31, 0.43), band);
	ALBEDO = pigment * (0.29 + grain * 0.6) * (1.0 - 0.47 * seam);
	// A cool wash along the lower wall keeps the kerb distinct from the vault.
	float wash = 1.0 - smoothstep(0.05, 0.86, wall);
	float rail = 1.0 - smoothstep(0.008, 0.023 + aa * 0.16, abs(wall - 0.31));
	EMISSION = TUBE_WARM * (0.038 + 0.14 * spill + 0.57 * fixture * spill) * (1.0 - 0.7 * band);
	EMISSION += TUBE_COOL * (0.19 * wash + 0.44 * rail) * (0.77 + 0.23 * spill);
	ROUGHNESS = 0.78;
	SPECULAR = 0.12;
}
