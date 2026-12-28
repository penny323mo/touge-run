shader_type spatial;
render_mode cull_disabled;
uniform sampler2D glass_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D glass_b : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D housing : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D lights_a : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D lights_b : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 to_sun;
uniform bool lit;
uniform bool landmark;
uniform bool night;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 reflected = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, n);
	float sky = smoothstep(-.1, .38, reflected.y);
	float edge = pow(1.0 - abs(dot(n,VIEW)), 3.0);
	float glint = pow(max(.0,dot(reflected,to_sun)), 70.0);
	vec3 finish = COLOR.rgb;
	float window = .0;
	vec3 lights = vec3(.0);
	if (landmark) {
		window = step(finish.r * 1.08, finish.b) * .6;
		if (COLOR.a < .5) lights = finish * 1.4;
	} else if (COLOR.a < .92) {
		vec2 uv = UV / vec2(23.0,25.6);
		bool tower = COLOR.a < .7;
		vec3 face;
		if (COLOR.a < .4) {
			face = texture(glass_a,uv).rgb;
			if (lit) lights = texture(lights_a,uv).rgb;
		} else if (tower) {
			face = texture(glass_b,uv).rgb;
			if (lit) lights = texture(lights_b,uv).rgb;
		} else {
			face = texture(housing,uv * 1.35).rgb;
			if (lit) lights = smoothstep(.47,.84,face) * vec3(.88,.59,.25);
		}
		window = clamp(.45 + 1.5*(face.b-face.r), .02, .92);
		finish = face * (.56 + finish*.72);
		finish *= .79+.21*smoothstep(.0, .32, UV.y);
	}
	ALBEDO = finish;
	ROUGHNESS = .76-.44*window;
	SPECULAR = .25+.28*window;
	EMISSION = finish * (night ? .049 : .18);
	if (lit) EMISSION += lights * (night ? .69 : .35);
	if (!night) EMISSION += window*(vec3(.24,.38,.52)*sky*(.12+edge*.45)+vec3(1,.78,.44)*glint*.45);
}
