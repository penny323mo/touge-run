shader_type spatial;
// One opaque surface per moving part. The constant UV.x tags come from
// commuters.cpp. Retain vertex AO and use the same sky as the player.
#include "horizon.gdshaderinc"
uniform vec3 paint : source_color = vec3(0.55);
uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun;
uniform vec3 surround : source_color;
uniform vec3 ground : source_color;
uniform float twilight;
uniform float energy;
uniform float sun_cover = 0.0;
uniform float open_sky = 1.0;
uniform float stop_light = 0.0;
uniform float lamps = 0.0;
uniform float runout_fade = 0.0;

void fragment() {
	// Opaque screen-door fade only on the last 16 m beyond the flag.
	// All five meshes use the same stable coverage, including the tyres.
	if (runout_fade > 0.0) {
		vec2 pixel = floor(FRAGCOORD.xy);
		float coverage = fract(52.982 * fract(dot(pixel, vec2(0.06711056, 0.00583715))));
		if (coverage < runout_fade) {
			discard;
		}
	}
	int tag = int(UV.x + 0.5);
	bool enamel = tag == 1;
	bool glass = tag == 2;
	vec3 pigment = COLOR.rgb;
	float reflectance = 0.22;
	float rough = 0.60;
	float metal = 0.08;
	vec3 radiance = vec3(0.0);
	if (enamel || glass) {
		pigment *= enamel ? paint : vec3(0.043, 0.065, 0.089);
		rough = glass ? 0.14 : 0.33;
		metal = glass ? 0.35 : 0.42;
		reflectance = 0.52;
		vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		vec3 ray = reflect(-v, n);
		vec3 cloud = textureLod(sky, sky_uv(ray, to_sun), glass ? 0.9 : 2.15).rgb;
		vec3 env = sky_radiance(cloud, ray, to_sun, twilight);
		vec3 local = mix(ground, surround, smoothstep(-0.28, 0.0, ray.y));
		env = mix(local, env * energy, smoothstep(0.03, 0.31, ray.y));
		float grazing = pow(1.0 - clamp(dot(v,n), 0.0, 1.0), 3.0);
		radiance = env * (glass ? 0.22 + 0.45 * grazing : 0.063 + 0.21 * grazing) * open_sky;
	} else if (tag == 3) {
		pigment = vec3(0.25,0.006,0.01);
		radiance = vec3(1.0,0.018,0.012) * (0.46 + lamps * 0.47 + stop_light * 2.1);
		radiance.gb += vec2(0.16,0.073) * stop_light;
		rough = 0.23;
	} else if (tag == 4) {
		radiance = vec3(1.0,0.96,0.85) * (0.23 + lamps);
		rough = 0.24;
	} else if (tag == 5) {
		rough = 0.29;
		metal = 0.72;
		reflectance = 0.58;
	} else if (tag == 6) {
		rough = 0.92;
	}
	ALBEDO = pigment * mix(vec3(1.0), vec3(0.56,0.68,0.85), sun_cover);
	METALLIC = metal;
	ROUGHNESS = rough + 0.11 * sun_cover * (1.0 - rough);
	SPECULAR = reflectance * (1.0 - 0.88 * sun_cover);
	EMISSION = radiance;
}
