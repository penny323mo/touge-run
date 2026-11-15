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
uniform float ground = 0.1;
uniform float blur = 1.0;        // mip level: 0 = mirror sharp (glass), higher = softer (paint)

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	vec3 r = reflect(-v, n);
	vec2 uv = vec2(atan(r.x, -r.z) / TAU + 0.5, acos(clamp(r.y, -1.0, 1.0)) / PI);
	vec3 env = textureLod(sky, uv, blur).rgb;
	// Lacquer shows what it mirrors in high contrast: bright sky above a crisp horizon line, dark
	// ground below. A flat, even reflection only washes the colour out (reads as plastic).
	env = pow(env, vec3(contrast));
	env *= mix(ground, 1.0, smoothstep(-0.03, 0.03, r.y));
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 5.0);
	ALBEDO = env * energy * strength * fres;
}
