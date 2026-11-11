shader_type spatial;
// Scanned ground (CC0 Poly Haven "leafy_grass" + "forrest_ground_01"), world-projected.
// Vertex colour: rgb = bare ground tint, a = grass weight.
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform float shade_strength = 0.0;
uniform vec3 green_tint = vec3(0.5, 0.74, 0.36);
varying vec3 wp;
void vertex() {
	wp = VERTEX;
}
void fragment() {
	vec3 g = texture(grass_tex, wp.xz * 0.19).rgb;
	vec3 f = texture(ground_tex, wp.xz * 0.14).rgb;
	float patch = texture(dapple, wp.xz * 0.011 + vec2(0.37, 0.11)).r;
	float broad = texture(grass_tex, wp.xz * 0.013).g;
	vec3 green = mix(g, f, patch * 0.55) * green_tint * (0.7 + 0.75 * broad);
	vec3 bare = f * (COLOR.rgb * 1.7);
	vec3 col = mix(bare, green, COLOR.a);
	col *= 1.0 - texture(dapple, wp.xz * 0.03).r * shade_strength;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
