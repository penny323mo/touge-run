shader_type spatial;
// Two-tone "panda" paint: `top` above the split height, `bottom` below it (sills, bumpers, lower doors),
// plus what makes a painted shell read as a car and not a toy: shut lines (doors, bonnet, hatch,
// fuel flap), a little road grime low down and behind the wheels, and a clear-coat gloss.
// Everything is placed in the mesh's own space (metres; front = -Z), so it stays put as the car rolls.
uniform vec3 top : source_color = vec3(0.9, 0.9, 0.88);
uniform vec3 bottom : source_color = vec3(0.03, 0.03, 0.035);
uniform float split = 0.5;
uniform float lines = 1.0;          // 0 = plain two-tone (other bodies), 1 = liftback shut lines
varying vec3 mp;
varying vec3 mn;
void vertex() {
	mp = VERTEX;
	mn = NORMAL;
}
float ln(float v, float at) {
	return 1.0 - smoothstep(0.0035, 0.0075, abs(v - at));
}
float span(float v, float a, float b) {
	return step(a, v) * step(v, b);
}
void fragment() {
	float t = smoothstep(split - 0.006, split + 0.006, mp.y);
	vec3 col = mix(bottom, top, t);
	float side = step(0.55, abs(mn.x));
	float topf = step(0.55, mn.y);
	float gap = 0.0;
	// doors
	gap = max(gap, side * span(mp.y, 0.25, 0.885) * max(ln(mp.z, -0.665), ln(mp.z, 0.265)));
	gap = max(gap, side * span(mp.z, -0.665, 0.265) * ln(mp.y, 0.25));
	// bonnet: rear edge and the two wing seams
	gap = max(gap, topf * span(abs(mp.x), 0.0, 0.705) * ln(mp.z, -0.86));
	gap = max(gap, topf * span(mp.z, -2.03, -0.86) * ln(abs(mp.x), 0.705));
	// hatch foot and fuel flap (left rear quarter)
	gap = max(gap, topf * span(abs(mp.x), 0.0, 0.62) * ln(mp.z, 1.745));
	float flap = side * step(mp.x, 0.0);
	gap = max(gap, flap * span(mp.y, 0.62, 0.75) * max(ln(mp.z, 1.36), ln(mp.z, 1.53)));
	gap = max(gap, flap * span(mp.z, 1.36, 1.53) * max(ln(mp.y, 0.62), ln(mp.y, 0.75)));
	gap *= lines;
	// grime: faint dust on the lower body, a touch more behind each wheel
	float low = 1.0 - smoothstep(0.22, 0.62, mp.y);
	float behind = max(1.0 - smoothstep(0.0, 0.55, mp.z - 1.2 + 0.36), 0.0) * step(1.2 + 0.30, mp.z)
		+ max(1.0 - smoothstep(0.0, 0.55, mp.z + 1.2 + 0.36), 0.0) * step(-1.2 + 0.30, mp.z) * step(mp.z, 0.0);
	float dirt = clamp(low * 0.22 + low * behind * 0.3, 0.0, 0.4) * side * lines;
	col = mix(col, vec3(0.28, 0.25, 0.21), dirt);
	col = mix(col, vec3(0.015), gap * 0.9);
	ALBEDO = col;
	// coloured base under clear lacquer: a light flake only (Penny 2026-11-24: at 0.55 the lit white
	// panels mirrored the grey surroundings and the car turned grey)
	METALLIC = 0.4 * t;      // (0.2 left a sunlit white panel flat and glowing, 2026-11-24)
	ROUGHNESS = mix(mix(0.45, 0.28, t), 0.7, max(dirt * 1.6, gap));
	SPECULAR = 0.5;
	CLEARCOAT = 0.55 * (1.0 - gap);
	CLEARCOAT_ROUGHNESS = 0.12;
}
