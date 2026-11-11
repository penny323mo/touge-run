shader_type spatial;
// Vertex colour: rgb = bare ground colour, a = grass weight. Grass comes from a tiled texture.
uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform float shade_strength = 0.3;
varying vec3 wp;
void vertex() {
	wp = VERTEX;
}
void fragment() {
	vec3 g = texture(grass, wp.xz * 0.13).rgb;
	float broad = texture(grass, wp.xz * 0.011).g;
	g *= 0.62 + 0.95 * broad;
	vec3 bare = COLOR.rgb * (0.75 + 0.6 * g.g);
	vec3 col = mix(bare, g, COLOR.a);
	col *= 1.0 - texture(dapple, wp.xz * 0.03).r * shade_strength;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
