shader_type spatial;
render_mode unshaded, cull_disabled;
// Start / finish banner: chequered flag band with a coloured stripe along the bottom.
uniform vec3 stripe : source_color = vec3(0.86, 0.12, 0.1);
uniform vec2 cells = vec2(22.0, 2.0);
uniform float stripe_h = 0.16;        // share of the height taken by the coloured stripe (0 = plain chequers)
void fragment() {
	vec2 g = floor(UV * cells);
	float c = mod(g.x + g.y, 2.0);
	vec3 col = mix(vec3(0.04), vec3(0.92), c);
	ALBEDO = mix(col, stripe, step(1.0 - stripe_h, UV.y) * step(0.001, stripe_h));
}
