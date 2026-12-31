// C1 roof envelope, in metres. R stores the upper surface, GBA the
// highest shaded floor at the three WorldEnvironment sun positions.
// Use the same coordinates on the return run. A zero channel (rain or
// night) removes direct sun while retaining the reflected skyline.
uniform sampler2D solar : filter_linear, repeat_disable;
uniform vec4 solar_uv = vec4(0.);
uniform vec3 solar_channel = vec3(0.);

vec2 city_point(vec2 world) {
	return (world-solar_uv.xy)*solar_uv.zw;
}

float chart_edge(vec2 uv) {
	vec2 d = min(uv,vec2(1.)-uv);
	return smoothstep(.001,.034,min(d.x,d.y));
}

float shade_at(vec3 p,vec3 n) {
	// Sample outside a vertical facade. Offset horizontally only, to
	// avoid shifting the shadow up or down the street-facing wall.
	vec2 uv = city_point(p.xz+1.70*n.xz);
	vec3 envelope = textureLod(solar,uv,0.).gba;
	float boundary = 350.*dot(envelope,solar_channel);
	return chart_edge(uv)*step(.8,boundary)*smoothstep(-.45,2.45,boundary-p.y);
}

// Occlusion of a single reflected sky ray by the next block. This is a
// height approximation rather than a screen-space copy of the driving view.
float city_silhouette(vec3 p, vec3 ray) {
	vec2 uv = city_point(p.xz+ray.xz*31.);
	float roof = textureLod(solar,uv,0.).r*350.;
	return chart_edge(uv)*step(1.,roof)*smoothstep(.4,5.,roof-p.y-ray.y*31.);
}
