shader_type spatial;
render_mode unshaded, cull_disabled;
// Start / finish banner: chequered flag band with a coloured stripe along the bottom.
uniform vec3 stripe : source_color = vec3(0.86, 0.12, 0.1);
void fragment() {
	vec2 g = floor(UV * vec2(22.0, 2.0));
	float c = mod(g.x + g.y, 2.0);
	vec3 col = mix(vec3(0.04), vec3(0.92), c);
	ALBEDO = mix(col, stripe, step(0.84, UV.y));
}
