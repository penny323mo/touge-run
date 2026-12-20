// TrackBuilder places an 8 m fitting every 12 m, centred 2 m after
// the portal sample. The two rows sit at +/-1.8 m, 5.2 m above the road.
const vec3 TUBE_WARM = vec3(1.0, 0.68, 0.36);
const vec3 TUBE_COOL = vec3(0.18, 0.53, 0.87);
float tube_spill(float metres) {
	return 0.62 + 0.38 * cos((metres - 2.0) * (TAU / 12.0));
}

float tube_strip(float metres) {
	float d = abs(mod(metres + 4.0, 12.0) - 6.0);
	return 1.0 - smoothstep(3.15, 4.85, d);
}
