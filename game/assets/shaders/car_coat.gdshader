shader_type spatial;
// Clear coat over car paint and glass: a second, additive pass that mirrors the sky with a Fresnel
// falloff (faint face-on, strong at glancing angles). This is what makes paint read as lacquer
// rather than plastic; the base pass underneath keeps the colour and the sun's highlight.
render_mode blend_add, unshaded, depth_draw_never, cull_back, fog_disabled;

uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D crown : filter_linear_mipmap, repeat_disable;
uniform float canopy = 0.0;
uniform float open_sky = 1.0;
uniform bool golden_hour = false;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float energy = 1.0;      // sky brightness of the scene (night skies reflect almost nothing)
uniform float strength = 1.0;
uniform float f0 = 0.06;         // reflection looking straight at the surface
uniform float contrast = 1.32;
uniform vec3 surround : source_color = vec3(0.12, 0.16, 0.1);
uniform vec3 ground_col : source_color = vec3(0.05, 0.05, 0.055);
uniform float blur = 1.0;

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	vec3 r = reflect(-v, n);
	vec2 uv = vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI);
	vec3 env = pow(textureLod(sky, uv, blur).rgb, vec3(contrast));
	// Approximate the roadside with the same crown silhouette as the scenery. Parallax
	// comes from world position, so it stops when parked. Mips soften the leaves on paint.
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float azimuth = uv.x * 10.0 + dot(world.xz, vec2(0.046, 0.061));
	float rim = smoothstep(0.015, 0.19, r.y);
	if (canopy > 0.0) {
		vec2 card = vec2(fract(azimuth), clamp(0.79 - r.y * 0.92, 0.0, 1.0));
		float leaves = textureLod(crown, card, 3.4 + blur).a;
		rim *= 1.0 - canopy * smoothstep(0.05, 0.78, leaves);
	} else {
		// City blocks cut a harder skyline than trees.
		float roof = 0.22 + 0.18 * cos(floor(azimuth) * 2.51327);
		rim *= smoothstep(roof, roof + 0.08, r.y);
	}
	if (golden_hour) {
		float horizon = 1.0 - smoothstep(0.02, 0.56, abs(r.y));
		env *= mix(vec3(0.74, 0.78, 0.92), vec3(1.12, 0.84, 0.6), horizon);
		env += vec3(1.0, 0.53, 0.19) * horizon / (1.0 + 12.0 * (1.0 - dot(r, to_sun)));
	}
	env = mix(surround * 0.7, env, rim);
	env = mix(ground_col, env, smoothstep(-0.16, -0.015, r.y));
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 3.5);
	// The shaded base material already gets the sun and lamps. An extra unshadowed
	// highlight here used to shine straight through trees and tunnel ceilings.
	// At low light the upper glass still catches a narrow, cool sky reflection.
	float skylight = rim * (1.0 - smoothstep(0.34, 0.78, energy));
	vec3 radiance = (env * energy + vec3(0.075, 0.115, 0.17) * skylight) * fres * strength;
	ALBEDO = open_sky * radiance / (vec3(1.0) + 1.4 * radiance);
}
