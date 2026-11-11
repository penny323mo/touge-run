shader_type spatial;
// Textured asphalt + painted lines + leaf-shadow dapples. UV.x = lateral metres, UV.y = metres along road.
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform float half_width = 3.5;
uniform float shade_strength = 0.42;
varying vec3 wp;
void vertex() {
	wp = VERTEX;
}
void fragment() {
	float x = UV.x;
	vec3 tex = texture(asphalt, UV * 0.31).rgb;
	float broad = texture(asphalt, UV * 0.023).g;
	vec3 col = tex * (0.78 + 0.55 * broad);
	float lane = 1.0 - smoothstep(0.3, 1.0, abs(abs(x) - 1.7));
	col *= 1.0 - 0.2 * lane;                                     // rubbered-in tyre lanes
	float wear = 0.7 + 0.5 * tex.r;
	float edge = 1.0 - smoothstep(0.06, 0.1, abs(abs(x) - (half_width - 0.28)));
	float centre = 1.0 - smoothstep(0.065, 0.105, abs(x));
	col = mix(col, vec3(0.86, 0.86, 0.82) * wear, edge * 0.92);
	col = mix(col, vec3(0.93, 0.55, 0.1) * wear, centre * 0.92);    // solid orange centre line
	float shade = texture(dapple, wp.xz * 0.03).r;
	col *= 1.0 - shade * shade_strength;
	ALBEDO = col;
	ROUGHNESS = 0.78;
	SPECULAR = 0.3;
}
