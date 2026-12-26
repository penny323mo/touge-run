// Shared occupancy of the two real tree fields. Low rays enter the
// canopy earlier than rays near the zenith. Keep the clearings in both
// footprints, including the right-hand verge when driving in reverse.
uniform sampler2D crown_map : filter_linear_mipmap, repeat_disable;
uniform vec3 crown_uv = vec3(0.0); // world XZ origin, inverse size in metres

float canopy_cover(vec3 point, vec3 ray, float blur) {
	vec2 start = (point.xz - crown_uv.xy) * crown_uv.z;
	vec2 direction = ray.xz * (crown_uv.z / max(0.21, ray.y));
	float close = textureLod(crown_map, start + direction * 5.3, blur).r;
	float high = textureLod(crown_map, start + direction * 9.6, blur + 0.20).r;
	return smoothstep(0.048, 0.81, max(0.86 * close, high));
}
