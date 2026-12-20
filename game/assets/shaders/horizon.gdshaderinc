// Common sky radiance for the background, environment cubemap and clear coat.
// Rain softens the horizon independently of the direct solar disc.
vec3 horizon_light(vec3 cloud, vec3 ray, vec3 sun_dir, float twilight) {
	float band = 1.0 - smoothstep(0.015, 0.46, abs(ray.y));
	float alignment = max(dot(ray, sun_dir), 0.0);
	if (twilight <= 0.0) {
		return cloud * vec3(0.45, 0.59, 1.05) + vec3(0.2, 0.19, 0.46) * band;
	}
	float forward = alignment * alignment;
	vec3 high = cloud * vec3(0.51, 0.64, 0.98) + vec3(0.035, 0.048, 0.105);
	vec3 low = cloud * vec3(1.04, 0.64, 0.53) + vec3(0.28, 0.088, 0.068);
	vec3 sky_tint = mix(high, low, twilight * band * (0.68 + 0.32 * forward));
	return sky_tint + vec3(1.0, 0.43, 0.16) * (0.14 + 0.86 * band) * twilight / (1.0 + 12.0 * (1.0 - alignment));
}
