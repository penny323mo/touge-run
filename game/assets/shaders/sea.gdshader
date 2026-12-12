shader_type spatial;
// Open sea seen from a cliff road: two layers of travelling ripples perturb the normal so the sky
// reflection breaks up and glints; ripples fade with distance so the horizon does not shimmer.
uniform vec3 deep : source_color = vec3(0.02, 0.16, 0.26);
uniform vec3 shallow : source_color = vec3(0.05, 0.3, 0.36);
uniform bool golden_hour = false;
uniform vec3 to_sun;
varying vec3 wp;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	vec2 p = wp.xz;
	float t = TIME;
	// d(height)/dx and d/dz of a sum of sines (analytic, no texture)
	float dx = 0.21 * cos(p.x * 0.21 + t * 0.9) + 0.11 * cos((p.x + p.y) * 0.11 + t * 0.5) + 0.9 * cos(p.x * 0.9 - p.y * 0.4 + t * 1.7) * 0.25;
	float dz = 0.17 * cos(p.y * 0.17 - t * 0.7) + 0.11 * cos((p.x + p.y) * 0.11 + t * 0.5) - 0.4 * cos(p.x * 0.9 - p.y * 0.4 + t * 1.7) * 0.25;
	float dist = length(wp - CAMERA_POSITION_WORLD);
	float k = 1.6 * (1.0 - smoothstep(120.0, 900.0, dist));
	vec3 n = normalize(vec3(-dx * k, 1.0, -dz * k));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float swell = 0.5 + 0.5 * sin(p.x * 0.05 + p.y * 0.03 + t * 0.3);
	ALBEDO = mix(deep, shallow, swell * 0.5);
	ROUGHNESS = 0.14;
	METALLIC = 0.35;
	SPECULAR = 0.7;
	if (golden_hour) {
		// A broken path of warm light on the water, aligned with the sun's azimuth.
		vec3 eye = normalize(CAMERA_POSITION_WORLD - wp);
		vec3 mirrored = reflect(-eye, n);
		float along = max(dot(normalize(mirrored.xz), normalize(to_sun.xz)), 0.0);
		float sheen = pow(along, 130.0) * (1.0 - smoothstep(0.02, 0.35, abs(mirrored.y - to_sun.y)));
		EMISSION = vec3(1.0, 0.58, 0.22) * sheen * 0.62;
	}
}
