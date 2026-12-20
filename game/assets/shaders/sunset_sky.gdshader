shader_type sky;
#include "horizon.gdshaderinc"
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun = vec3(0.0, 0.0, -1.0);
uniform float energy = 1.0;
uniform float twilight = 1.0;
uniform bool direct_sun = true;

void sky() {
	vec3 clouds = textureLod(panorama, SKY_COORDS, 0.0).rgb;
	vec3 sky = horizon_light(clouds, EYEDIR, to_sun, twilight);
	if (direct_sun) {
		float delta = length(EYEDIR - to_sun);
		sky += vec3(1.0, 0.62, 0.25) * 1.25 / (1.0 + 190.0 * delta * delta);
		// Keep the tiny disc out of the filtered cubemap to avoid sparkling reflections.
		if (!AT_CUBEMAP_PASS) {
			sky += vec3(1.0, 0.91, 0.72) * (1.0 - smoothstep(0.012, 0.016, delta)) * 5.0;
		}
	}
	COLOR = sky * energy;
}
