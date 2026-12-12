shader_type sky;
// The same world-space direction drives the sky, light, canopy and sea. The sun stays
// behind the scenery, even with bloom and real-time shadows turned off on phones.
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun = vec3(0.0, 0.0, -1.0);
uniform float energy = 1.0;

void sky() {
	vec3 clouds = textureLod(panorama, SKY_COORDS, 0.0).rgb;
	float delta = length(EYEDIR - to_sun);
	float horizon = 1.0 - smoothstep(0.02, 0.56, abs(EYEDIR.y));
	float scatter = 1.0 / (1.0 + 6.0 * delta * delta);
	float halo = 1.0 / (1.0 + 155.0 * delta * delta);
	float disk = 1.0 - smoothstep(0.012, 0.016, delta);
	vec3 sky = mix(clouds * vec3(0.74, 0.78, 0.92), clouds * vec3(1.12, 0.84, 0.6), horizon);
	sky += vec3(1.0, 0.53, 0.19) * (0.18 + 0.82 * horizon) * scatter;
	sky += vec3(1.0, 0.72, 0.32) * halo * 1.45;
	// Keep the tiny disc out of the filtered sky lighting to avoid sparkling reflections.
	if (!AT_CUBEMAP_PASS) {
		sky += vec3(1.0, 0.91, 0.72) * disk * 5.0;
	}
	COLOR = sky * energy;
}
