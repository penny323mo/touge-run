shader_type spatial;
render_mode cull_disabled;
// Metres along the cut and above grade. UV2 holds the cap distance and setback.
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform bool snow;
uniform bool rain;

void fragment() {
	vec2 uv = vec2(UV.x, UV.y + UV2.y * 0.21);
	float grain = texture(dapple, uv * vec2(0.048, 0.071)).r;
	float wash = texture(dapple, uv * vec2(0.14, 0.29)).r;
	vec2 q = vec2(UV.x + 0.49 * UV.y, UV.y - 0.49 * UV.x) * 1.61;
	q.x += floor(q.y) * 0.5;
	vec2 rim = min(fract(q), 1.0 - fract(q));
	float seam = min(rim.x, rim.y);
	float aa = clamp(length(fwidth(uv)), 0.008, 0.16);
	float joint = 1.0 - smoothstep(0.009, 0.032 + aa, seam);
	float block = fract(dot(floor(q), vec2(0.317, 0.789)));
	vec3 limestone = texture(stone, uv * 0.19).rgb * vec3(0.91, 0.9, 0.88);
	float cap = 1.0 - smoothstep(0.13, 0.16, UV2.x);
	float punch = length(vec2(mod(UV.x, 3.6) - 1.8, UV.y - 0.51));
	float drain = 1.0 - smoothstep(0.042, 0.067 + aa * 0.5, punch);
	vec3 wall = limestone * (0.55 + 0.29 * block + 0.36 * wash);
	float detail = 1.0 - smoothstep(0.049, 0.15, aa);
	wall *= 1.0 - detail * (0.39 * joint + 0.61 * drain);
	wall = mix(wall, limestone * (snow ? 1.66 : 1.01), cap);
	wall *= 1.0 - 0.27 * (1.0 - smoothstep(0.006, 0.063, abs(UV2.x - 0.16)));
	vec3 green = texture(moss, uv * vec2(0.23, 0.4)).rgb * vec3(0.48, 0.59, 0.33);
	float stain = smoothstep(0.53, 0.83, grain * 0.55 + wash * 0.45 - UV.y * 0.13);
	float bank = smoothstep(6.18, 6.54, UV2.y);
	if (snow) {
		green = vec3(0.64, 0.72, 0.85) * (0.81 + 0.31 * grain);
	}
	ALBEDO = mix(wall, green, max(bank, stain)) * (0.58 + 0.42 * smoothstep(0.0, 0.82, UV.y));
	ALBEDO *= rain ? 0.61 : 1.0;
	// Bounced skylight on the shaded face. Keep joints and drains dark.
	EMISSION = ALBEDO * (rain ? 0.04 : 0.26) * vec3(0.84, 0.96, 1.0);
	ROUGHNESS = rain ? 0.65 : 0.94;
	SPECULAR = 0.16;
}
