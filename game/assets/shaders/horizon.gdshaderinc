// Common sky radiance for the background, environment cubemap and clear coat.
// Rain softens the horizon independently of the direct solar disc.
vec3 horizon_light(vec3 cloud, vec3 ray, vec3 sun_dir, float twilight) {
	float band = 1.0 - smoothstep(0.015, 0.46, abs(ray.y));
	float alignment = max(dot(ray, sun_dir), 0.0);
	if (twilight <= 0.0) {
		return cloud * vec3(0.45, 0.59, 1.05) + vec3(0.2, 0.19, 0.46) * band;
	}
	if (twilight > 0.95) {
		// Use the structure of the photographed cumulus. Blue sky admits
		// shorter wavelengths overhead, the low horizon scatters amber light.
		float vapour = smoothstep(0.035, 0.25, cloud.b - cloud.r);
		float warm = 1.0 - smoothstep(0.06, 0.35, abs(ray.y));
		float value = dot(cloud, vec3(0.30, 0.57, 0.13));
		vec3 air = mix(vec3(0.355, 0.485, 0.665), vec3(1.06, 0.754, 0.47), warm);
		vec3 light = mix(vec3(0.57, 0.63, 0.745), vec3(1.06, 0.81, 0.56), warm);
		vec3 cumulus = light * (0.14 + 0.99 * value);
		vec3 blue = air * (0.56 + 0.53 * value);
		vec3 tint = mix(cumulus, blue, vapour);
		float aureole = 1.0 / (1.0 + 16.0 * (1.0 - alignment));
		return tint + (vec3(1.0, 0.70, 0.37) * (0.08 + 0.18 * value) - vec3(0.0,0.025,0.04)) * aureole;
	}
	if (twilight > 0.75) {
		// Cold overhead light on cloud tops, extremely low warm light
		// across their bases. The opposite horizon holds a violet belt.
		float vapor = smoothstep(0.062, 0.265, cloud.b - cloud.r);
		float y = max(ray.y, 0.0);
		float value = dot(cloud, vec3(0.30, 0.57, 0.13));
		float east = alignment * alignment * alignment;
		float veil = 1.0 - smoothstep(0.01, 0.35, y);
		vec3 air = mix(vec3(0.335, 0.49, 0.70), vec3(0.75, 0.67, 0.735), veil);
		air += vec3(0.41, 0.093, -0.142) * east * veil;
		vec3 vapour = mix(vec3(0.515, 0.561, 0.695), vec3(1.02, 0.73, 0.62), veil * (0.48 + 0.52 * east));
		vec3 tint = mix(vapour * (0.18 + value), air * (0.61 + 0.53 * value), vapor);
		return tint + vec3(0.36, 0.176, 0.066) / (1.0 + 20.0 * (1.0 - alignment));
	}
	float forward = alignment * alignment;
	vec3 high = cloud * vec3(0.51, 0.64, 0.98) + vec3(0.035, 0.048, 0.105);
	vec3 low = cloud * vec3(1.04, 0.64, 0.53) + vec3(0.28, 0.088, 0.068);
	vec3 sky_tint = mix(high, low, twilight * band * (0.68 + 0.32 * forward));
	return sky_tint + vec3(1.0, 0.43, 0.16) * (0.14 + 0.86 * band) * twilight / (1.0 + 12.0 * (1.0 - alignment));
}


// Godot panoramas start at -Z. The engine's built-in SKY_COORDS and a
// reflected world ray must agree, including just either side of north.
// X rotates the meridian. YZ are the cosine and sine of the altitude
// correction computed for this deck. W distinguishes clear, covered and night.
uniform vec4 celestial = vec4(0.0, 1.0, 0.0, 0.0);

vec2 sky_uv(vec3 ray, vec3 sun_dir) {
	if (celestial.w > 0.0) {
		// Rotate the entire sunward bank in 3D. Stretching the UV latitude
		// down towards the horizon makes flat streaks beneath a low sun.
		vec2 forward = sun_dir.xz * inversesqrt(max(0.00001, dot(sun_dir.xz, sun_dir.xz)));
		float range = dot(ray.xz, forward);
		float axial = celestial.y * range - celestial.z * ray.y;
		vec3 tilted = ray;
		tilted.xz += forward * (axial - range);
		tilted.y = celestial.z * range + celestial.y * ray.y;
		ray = normalize(mix(ray, tilted, smoothstep(-0.45, 0.77, range)));
	}
	float bearing = dot(ray.xz, ray.xz) > 0.0000001 ? atan(ray.x, -ray.z) / TAU : 0.0;
	float v = acos(clamp(ray.y, -1.0, 1.0)) / PI;
	return vec2(fract(bearing + celestial.x), clamp(v, 0.0005, 0.9995));
}

vec3 sky_radiance(vec3 cloud, vec3 ray, vec3 sun_dir, float phase) {
	vec3 radiance = phase > 0.0 || celestial.w < 0.0 ? horizon_light(cloud, ray, sun_dir, phase) : cloud;
	if (celestial.w > 0.0) {
		float off_axis = max(0.0, 1.0 - dot(ray, sun_dir));
		vec3 light = mix(vec3(1.0, 0.93, 0.80), vec3(1.0, 0.68, 0.37), phase);
		radiance += light * (0.32 + phase * 0.31) / (1.0 + 780.0 * off_axis);
	}
	return radiance;
}
