shader_type spatial;
// Scanned ground (CC0 Poly Haven "leafy_grass" + "forrest_ground_01"), world-projected.
// Vertex colour: rgb = bare ground tint, a = grass weight.
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform float shade_strength = 0.0;
uniform vec3 green_tint = vec3(0.5, 0.74, 0.36);
uniform float snow = 0.0;               // 1 = snowfield: drift shading, cold shadows, glints
uniform float dry = 0.4;                // 0..1 sun-bleached patches in the grass (0 on snow / paving)
varying vec3 wp;
void vertex() {
	wp = VERTEX;
}
void fragment() {
	vec3 g = texture(grass_tex, wp.xz * 0.19).rgb;
	vec3 f = texture(ground_tex, wp.xz * 0.14).rgb;
	float patch = texture(dapple, wp.xz * 0.011 + vec2(0.37, 0.11)).r;
	float broad = texture(grass_tex, wp.xz * 0.013).g;
	// Two scales of the same scan, so the grass never reads as one flat sheet of colour up close.
	vec3 g2 = texture(grass_tex, wp.xz * 0.047 + vec2(0.31, 0.73)).rgb;
	g = mix(g, g2, 0.4);
	vec3 green = mix(g, f, patch * 0.55) * green_tint * (0.7 + 0.75 * broad);
	// Real verges are not one green: straw-coloured dry patches, and darker growth in the hollows.
	float dryness = smoothstep(0.42, 0.78, texture(dapple, wp.xz * 0.0043 + vec2(0.71, 0.29)).r * 0.6 + texture(dapple, wp.xz * 0.037).r * 0.4) * dry;
	float lum = dot(green, vec3(0.3, 0.59, 0.11));
	green = mix(green, vec3(lum) * vec3(1.18, 1.02, 0.62), dryness * 0.7);
	green = mix(green, vec3(dot(green, vec3(0.3, 0.59, 0.11))), 0.14 * step(0.001, dry));
	green *= mix(1.0, 0.72, smoothstep(0.5, 0.9, texture(dapple, wp.xz * 0.0091 + vec2(0.17, 0.53)).r) * step(0.001, dry));
	vec3 bare = f * (COLOR.rgb * 1.38);
	vec3 col = mix(bare, green, COLOR.a);
	// Desaturate distant ridges towards the sky before the atmospheric fog takes over.
	float far_bank = smoothstep(60.0, 330.0, length(wp - CAMERA_POSITION_WORLD));
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * vec3(0.66, 0.79, 0.95), far_bank * 0.56);
	col *= 1.0 - texture(dapple, wp.xz * 0.03).r * shade_strength;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
	if (snow > 0.0) {
		// Wind-packed drifts: broad soft ridges, blue-grey in the hollows, and ice crystals that
		// catch the light as the camera moves.
		float drift = texture(dapple, wp.xz * vec2(0.012, 0.031) + vec2(0.4, 0.1)).r;
		float hollow = smoothstep(0.3, 0.62, drift) * COLOR.a;
		col = mix(col, col * vec3(0.66, 0.74, 0.86), hollow * 0.8 * snow);
		vec2 cell = floor(wp.xz * 9.0);
		float spark = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float facing = fract(spark * 7.31 + dot(normalize(VIEW), vec3(0.6, 0.2, 0.75)) * 3.0);
		float glint = step(0.985, spark) * smoothstep(0.75, 1.0, facing) * COLOR.a * snow;
		ALBEDO = col;
		EMISSION = vec3(0.9, 0.95, 1.0) * glint * 0.48 * (1.0 - far_bank);
		ROUGHNESS = mix(1.0, 0.62, COLOR.a * snow);
		SPECULAR = mix(0.08, 0.35, COLOR.a * snow);
	}
}
