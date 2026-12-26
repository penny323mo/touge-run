shader_type sky;
#include "horizon.gdshaderinc"
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun = vec3(0.0, 0.0, -1.0);
uniform float energy = 1.0;
uniform float twilight = 1.0;
uniform bool direct_sun = true;

void sky() {
	vec3 clouds = textureLod(panorama, sky_uv(EYEDIR, to_sun), 0.0).rgb;
	vec3 sky = sky_radiance(clouds, EYEDIR, to_sun, twilight);
	// The hot centre belongs in the visible sky only. The directional
	// key already supplies the direct specular highlight on the car.
	if (direct_sun && !AT_CUBEMAP_PASS) {
		float radius = mix(0.007, 0.012, twilight);
		float disc = 1.0 - smoothstep(radius, radius + 0.003, length(EYEDIR - to_sun));
		sky += vec3(1.0, 0.91, 0.72) * disc * 5.0;
	}
	COLOR = sky * energy;
}
