shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// The rings keep their true bearing and parallax, projected just inside the
// 900 m chase-camera far clip. The foreground still depth-tests normally.
uniform vec3 to_sun;
uniform vec3 haze : source_color;
uniform float mist;
uniform bool snow;
uniform bool coast;
uniform float twilight;
uniform bool night;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
varying vec3 world;
void vertex() {
	world = VERTEX;
	vec3 delta = VERTEX - CAMERA_POSITION_WORLD;
	VERTEX = CAMERA_POSITION_WORLD + normalize(delta) * (805.0 + UV.x * 34.0);
}
void fragment() {
	vec3 dir = normalize(world - CAMERA_POSITION_WORLD);
	float layer = UV.x * 0.5;
	vec2 p = world.xz * 0.0011;
	float folds = texture(dapple, p + world.y * vec2(0.0004, -0.00018)).r;
	float vein = texture(dapple, p * 3.1 + vec2(0.0, world.y * 0.0012)).r;
	float lit = 0.24 * folds + 0.26 * vein + 0.5 * smoothstep(-0.6, 0.6, dot(dir, to_sun));
	vec3 rock = mix(vec3(0.145, 0.23, 0.29), vec3(0.235, 0.32, 0.36), lit);
	if (snow) {
		float ice = smoothstep(0.68, 0.9, UV.y + 0.26 * (vein - 0.5));
		rock = mix(rock, vec3(0.76, 0.82, 0.89) * (0.77 + 0.22 * lit), ice);
	}
	if (twilight > 0.0) {
		rock = mix(vec3(0.13, 0.145, 0.28), vec3(0.31, 0.235, 0.34), lit);
	}
	if (night) {
		rock *= vec3(0.11, 0.16, 0.22);
	}
	float valley = 1.0 - smoothstep(-0.035, 0.16, dir.y);
	// Separate the near foothills from the far ridge. Haze settles in
	// the valleys, leaving the higher contours cool against the warm sky.
	float basin = valley * (1.0 - smoothstep(0.30, 0.96, UV.y + 0.13 * (folds - 0.5)));
	float fog = mix(0.24, 0.76, layer) + 0.10 * valley + 0.14 * basin;
	if (coast) {
		fog = mix(fog, 0.88, 0.36);
	}
	vec3 air = haze * (coast ? 0.83 : 1.0);
	if (twilight > 0.0) {
		float glow = pow(max(0.0, dot(dir, to_sun)), 8.0);
		air += twilight * vec3(0.58, 0.22, 0.085) * glow * (0.56 + 0.44 * layer + 0.32 * basin);
	}
	ALBEDO = mix(rock, air, mix(fog, 0.94, mist));
}
