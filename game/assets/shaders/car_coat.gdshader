shader_type spatial;
// Clear coat over car paint and glass: a second, additive pass that mirrors the sky with a Fresnel
// falloff (faint face-on, strong at glancing angles). This is what makes paint read as lacquer
// rather than plastic; the base pass underneath keeps the colour and the sun's highlight.
render_mode blend_add, unshaded, depth_draw_never, cull_back;

uniform sampler2D sky : source_color, filter_linear_mipmap, repeat_enable;
uniform float energy = 1.0;      // sky brightness of the scene (night skies reflect almost nothing)
uniform float strength = 1.0;
uniform float f0 = 0.06;         // reflection looking straight at the surface
uniform float contrast = 1.7;
uniform vec3 surround : source_color = vec3(0.12, 0.16, 0.1);
uniform vec3 ground_col : source_color = vec3(0.05, 0.05, 0.055);
uniform float blur = 1.0;
uniform vec3 sun_dir = vec3(0.37, 0.77, 0.53);      // world space, towards the sun
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.86);      // sun colour x energy (near zero at night)        // mip level: 0 = mirror sharp (glass), higher = softer (paint)

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	vec3 r = reflect(-v, n);
	vec2 uv = vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI);
	vec3 env = pow(textureLod(sky, uv, blur).rgb, vec3(contrast));
	// The road runs between trees and banks: only the upward-facing panels see open sky. Towards the
	// horizon the paint mirrors the roadside (surround), below it the road surface (ground).
	env = mix(surround, env, smoothstep(0.08, 0.5, r.y));
	env = mix(ground_col, env, smoothstep(-0.12, 0.02, r.y));
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 5.0);
	// The sun on lacquered metal: a small hard glint with a wide soft bloom round it. This highlight,
	// sliding over the panels as the car turns, is what reads as "metal" more than anything else.
	float sd = max(dot(r, normalize(sun_dir)), 0.0);
	vec3 glint = sun_col * (pow(sd, 420.0) * 7.0 + pow(sd, 24.0) * 0.35);
	ALBEDO = (env * energy * fres + glint * (0.25 + 0.75 * fres)) * strength;
}
