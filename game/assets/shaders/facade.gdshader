shader_type spatial;
// Procedural night-city facade for box buildings: window grid from world position, some lit.
// Instance colour = per-building random seed.
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}
void fragment() {
	vec3 n = normalize(wn);
	float roof = step(0.5, abs(n.y));
	float along = abs(n.x) > abs(n.z) ? wp.z : wp.x;
	vec2 uv = vec2(along, wp.y) / vec2(2.8 + COLOR.r * 1.2, 3.3);
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	float win = step(0.16, f.x) * step(f.x, 0.84) * step(0.28, f.y) * step(f.y, 0.82) * (1.0 - roof) * step(1.0, cell.y);
	float h = fract(sin(dot(cell + COLOR.rg * 53.0, vec2(12.9898, 78.233))) * 43758.5453);
	float lit = step(0.58 + COLOR.b * 0.25, h);
	vec3 wall = mix(vec3(0.07, 0.075, 0.09), vec3(0.16, 0.15, 0.14), COLOR.g);
	ALBEDO = mix(wall, vec3(0.02, 0.03, 0.05), win);
	ROUGHNESS = mix(0.92, 0.12, win);
	METALLIC = win * 0.5;
	vec3 warm = mix(vec3(1.0, 0.8, 0.48), vec3(0.62, 0.8, 1.0), step(0.8, fract(h * 7.3)));
	EMISSION = win * lit * warm * (0.9 + 1.4 * fract(h * 3.1));
}
