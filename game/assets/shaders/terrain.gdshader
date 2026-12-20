shader_type spatial;
// Scanned ground (CC0 Poly Haven "leafy_grass" + "forrest_ground_01"), world-projected.
// Vertex colour: rgb = bare ground tint, a = grass weight.
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dapple : filter_linear_mipmap, repeat_enable;
uniform sampler2D crown_map : filter_linear_mipmap, repeat_disable;
uniform vec3 crown_uv = vec3(0.0);  // world XZ origin, then inverse size in metres
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float shade_strength = 0.0;
uniform vec3 green_tint = vec3(0.5, 0.74, 0.36);
uniform float snow = 0.0;               // 1 = snowfield: drift shading, cold shadows, glints
uniform float dry = 0.4;                // 0..1 sun-bleached patches in the grass (0 on snow / paving)
uniform float cloud_shadow = 0.0;
uniform bool wet = false;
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
	if (crown_uv.z > 0.0) {
		// Occlusion at the foot of the canopy. Preserve open grass on the
		// seaward side and keep distant facets from turning pale lime.
		float canopy = texture(crown_map, (wp.xz - crown_uv.xy) * crown_uv.z).r;
		col *= 1.0 - vec3(0.44, 0.39, 0.29) * canopy;
	}
	// Desaturate distant ridges towards the sky before the atmospheric fog takes over.
	float far_bank = smoothstep(60.0, 330.0, length(wp - CAMERA_POSITION_WORLD));
	float foothill = smoothstep(42.0, 162.0, length(wp - CAMERA_POSITION_WORLD));
	float cover = mix(0.32, 0.65, patch);
	vec3 pine = vec3(0.39, 0.62, 0.65) * dot(col, vec3(0.3, 0.59, 0.11)) * cover;
	col = mix(col, pine, foothill * 0.88 * (1.0 - snow) * step(0.001, crown_uv.z));
	float shade = texture(dapple, wp.xz * 0.03).r;
	if (crown_uv.z > 0.0 && shade_strength > 0.0) {
		vec2 hit = wp.xz + to_sun.xz * (7.5 / max(to_sun.y, 0.24));
		float cover = texture(crown_map, (hit - crown_uv.xy) * crown_uv.z).r;
		shade = smoothstep(0.07, 0.84, cover) * (0.72 + 0.96 * shade);
	}
	col *= 1.0 - vec3(1.08, 0.94, 0.68) * shade * shade_strength;
	// Road and bank share a world-space cloud layer, independent of the chase camera.
	if (cloud_shadow > 0.0) {
		float cloud = texture(dapple, wp.xz * 0.0038 + TIME * vec2(0.002, -0.001)).r;
		col *= 1.0 - vec3(1.0, 0.91, 0.74) * smoothstep(0.34, 0.68, cloud) * cloud_shadow;
	}
	ALBEDO = wet ? col * 0.78 : col;
	ROUGHNESS = wet ? mix(0.42, 0.84, COLOR.a) : 1.0;
	SPECULAR = wet ? 0.32 : 0.08;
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
