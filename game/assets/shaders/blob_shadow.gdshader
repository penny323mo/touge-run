shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Soft contact shadow under the car (cheap stand-in for real-time shadows on mobile).
uniform vec2 wheel_centre = vec2(0.635, 0.535);
uniform vec2 footprint = vec2(0.16, 0.14);
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float cast_strength = 0.0;
uniform float car_cover = -1.0;
uniform float open_sky = 1.0;
uniform float runout_fade = 0.0;
uniform sampler2D crown_map : filter_linear_mipmap, repeat_disable;
uniform vec3 crown_uv = vec3(0.0);
varying vec2 local;
varying vec2 cast;
varying float sunlight;

void vertex() {
	// Project onto the car's own road plane. Expand only the down-sun edge;
	// the original wheel contact patches must stay registered with the tyres.
	vec2 extent = abs(VERTEX.xy);
	sunlight = cast_strength * open_sky;
	cast = vec2(0.0);
	if (sunlight > 0.0) {
		vec3 sun = to_sun * mat3(MODEL_MATRIX);
		vec2 offset = -sun.xy * (1.18 / max(0.22, sun.z));
		VERTEX.xy += step(vec2(0.0), VERTEX.xy * offset) * offset;
		cast = offset / extent;
		sunlight *= smoothstep(0.0, 0.16, sun.z);
		if (car_cover >= 0.0) {
			sunlight *= 1.0 - 0.92 * car_cover;
		} else if (crown_uv.z > 0.0) {
			vec2 hit = MODEL_MATRIX[3].xz + to_sun.xz * (7.5 / max(to_sun.y, 0.24));
			float cover = textureLod(crown_map, (hit - crown_uv.xy) * crown_uv.z, 0.5).r;
			sunlight *= 1.0 - 0.9 * smoothstep(0.07, 0.84, cover);
		}
	}
	local = VERTEX.xy / extent;
}

void fragment() {
	// Rounded box, not a disc: dark under the floor pan, fading out just past the body outline, so
	// the car sits on the road instead of hovering over a grey smudge.
	vec2 p = abs(local);
	vec2 q = max(p - vec2(0.42, 0.5), vec2(0.0)) / vec2(0.58, 0.5);
	float d = length(q);
	float soft = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	// Pair the soft floor shadow with a tighter footprint under each tyre.
	vec2 tyre = (p - wheel_centre) / footprint;
	float contact = 1.0 - smoothstep(0.36, 1.0, length(tyre));
	// Light admitted from the sides falls off under the flat floor and the
	// overhangs. Cover bright reflections behind the axle, not just the tyres.
	vec2 under = max(p - vec2(0.47, 0.61), vec2(0.0)) / vec2(0.34, 0.34);
	float floor_ao = 1.0 - smoothstep(0.0, 1.0, length(under));
	float ao = max(0.59 * soft + 0.34 * floor_ao, 0.97 * contact);
	float u = clamp(dot(local, cast) / max(dot(cast, cast), 0.0001), 0.0, 1.0);
	vec2 outline = mix(vec2(0.69, 0.79), vec2(0.53, 0.44), smoothstep(0.44, 1.0, u));
	vec2 corner = max(abs(local - cast * u) - outline + 0.16, vec2(0.0));
	float shadow = sunlight * (1.0 - smoothstep(0.075, 0.26 + 0.065 * u, length(corner)));
	ALBEDO = vec3(0.038, 0.055, 0.105) * (1.0 - ao);
	ALPHA = max(ao, shadow) * (1.0 - runout_fade);
}
