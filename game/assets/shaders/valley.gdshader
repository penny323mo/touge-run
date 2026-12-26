shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
// The skyline is on a shelf behind the tree line. Use the real city
// coordinates for view angle and parallax, as in the mountain ranges.
uniform vec3 sun_direction;
uniform vec3 haze : source_color;
uniform float dusk;
uniform float mist;
uniform bool night;
varying vec3 world;
varying vec3 axis;
varying vec2 windows;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	// The unit forms stretch further in Y than XZ. Use inverse scale before
	// rotating the normals, particularly on the tilted crowns and pod.
	axis = normalize(mat3(MODEL_MATRIX) * (NORMAL / (size * size)));
	windows = vec2(UV.x * size.x, (VERTEX.y + 0.5) * size.y);
	// Preserve bearing while keeping depth monotone. A fixed-radius sphere
	// put entire blocks in one depth bin on WebGL and made their sides crawl.
	vec3 eye = (VIEW_MATRIX * vec4(world, 1.0)).xyz;
	float compress = 762.0 / (436.0 + max(0.0, -eye.z));
	POSITION = PROJECTION_MATRIX * vec4(eye * compress, 1.0);
}

void fragment() {
	vec3 eye = normalize(world - CAMERA_POSITION_WORLD);
	float light = max(0.0, dot(axis, sun_direction));
	float glass = max(dot(reflect(eye, axis), sun_direction), 0.0);
	vec3 face = mix(vec3(0.16, 0.215, 0.278), vec3(0.37, 0.405, 0.441), COLOR.r);
	float finish = floor(UV2.x + 0.5);
	float curtain = float(finish == 8.0 || finish == 9.0);
	float occupied = float(finish < 3.0 || curtain > 0.0);
	float band = float(finish == 16.0);
	vec3 mirror = reflect(eye, axis);
	float skyward = smoothstep(-0.12, 0.26, mirror.y);
	vec3 panel = mix(vec3(0.094, 0.171, 0.22), vec3(0.382, 0.535, 0.664), skyward);
	face = mix(face * (0.88 + 0.39 * COLOR.b), panel, 0.65 * curtain);
	vec2 grid = windows * vec2(0.29, 0.265);
	float storey = smoothstep(0.12, 0.32, fract(grid.y));
	float detail = 1.0 - smoothstep(0.25, 0.88, max(fwidth(grid.y), fwidth(grid.x) * 0.45));
	face *= (0.74 + 0.76 * light) * (1.0 - occupied * 0.39 * (1.0 - storey) * detail);
	face += vec3(0.51, 0.55, 0.62) * pow(glass, 28.0) * curtain * (1.0 - mist);
	face += vec3(0.58, 0.41, 0.19) * dusk * (0.43 * light + 0.68 * pow(glass, 16.0));
	float toward = max(0.0, dot(eye, sun_direction));
	float glow = dusk * pow(toward, 13.0);
	float basin = 1.0 - smoothstep(-0.01, 0.115, eye.y);
	vec3 air = haze * (0.69 + 0.19 * basin) + vec3(0.48, 0.255, 0.098) * glow;
	float fog = clamp(0.212 + 0.128 * COLOR.g + mist * 0.36 + 0.205 * basin, 0.0, 0.94);
	if (finish > 17.0) {
		face = mix(vec3(0.12, 0.196, 0.177), vec3(0.18, 0.198, 0.185), step(18.5, finish));
		face *= 0.69 + 0.63 * light + 0.33 * COLOR.r;
	}
	if (night) {
		face *= vec3(0.20, 0.26, 0.31);
		air *= 0.81;
	}
	vec3 colour = mix(face, air, fog);
	if (night || dusk > 0.0) {
		// Integer room identifiers avoid a noisy trig hash on mediump phones.
		vec3 key = fract(vec3(floor(grid.xyx)) * vec3(0.1031, 0.11369, 0.13787) + COLOR.b);
		key += dot(key, key.yzx + 17.7);
		float room = fract((key.x + key.y) * key.z);
		float lamp = smoothstep(0.67, 0.74, room) * storey * smoothstep(0.07, 0.22, fract(grid.x));
		colour += mix(vec3(1.0, 0.63, 0.25), vec3(0.55, 0.76, 1.0), COLOR.b)
			* (night ? 0.9 : 0.26) * (occupied * mix(0.105, lamp, detail) + band) * (1.0 - 0.57 * fog);
	}
	ALBEDO = colour;
}
