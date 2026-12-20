shader_type spatial;
render_mode cull_disabled;
// Painted concrete modules on the street circuit. UV.x repeats every two metres.
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool wet = false;
void fragment() {
	float x = UV.x;
	float y = UV.y * 3.0;
	float aa = clamp(fwidth(x), 0.006, 0.32);
	float block = smoothstep(-aa, aa, sin(x * PI * 0.5));
	float joint = 1.0 - smoothstep(0.004, 0.016 + aa, abs(fract(x + 0.5) - 0.5));
	float stripe = smoothstep(0.23, 0.27, y) * (1.0 - smoothstep(0.8, 0.84, y));
	vec3 base = texture(concrete, vec2(x, y * 0.35)).rgb;
	vec3 pigment = mix(vec3(0.86, 0.025, 0.018), vec3(0.88, 0.9, 0.93), block);
	ALBEDO = mix(vec3(0.32, 0.36, 0.43), pigment, stripe) * (0.32 + base * 0.96);
	ALBEDO *= (1.0 - 0.52 * joint) * (0.65 + 0.35 * smoothstep(0.0, 0.42, y));
	ROUGHNESS = wet ? 0.38 : 0.72;
	SPECULAR = 0.32;
}
