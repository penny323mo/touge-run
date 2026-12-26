shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The mountain vertices are kilometres away. Keep their world-space view
// directions and true parallax, then compress depth behind the scenery.
uniform vec3 to_sun;
uniform vec3 haze : source_color;
uniform float mist;
uniform bool snow;
uniform bool coast;
uniform float twilight;
uniform bool night;
uniform sampler2D crags : filter_linear_mipmap, repeat_enable;
uniform sampler2D folds : filter_linear_mipmap, repeat_enable;
varying vec3 world;
varying vec3 face;

void vertex() {
	world = VERTEX;
	face = NORMAL;
	vec3 delta = VERTEX - CAMERA_POSITION_WORLD;
	float d = length(delta);
	VERTEX = CAMERA_POSITION_WORLD + delta * ((746.0 + 141.0 * d / (d + 1520.0)) / max(d, 1.0));
}

void fragment() {
	vec3 dir = normalize(world - CAMERA_POSITION_WORLD);
	vec3 n = normalize(face);
	// Height is the actual angular grade at the terrain sample. A covered
	// ridge will still be occluded when driving up or down the pass.
	float height = UV2.x;
	float depth = UV2.y;
	float distance_fade = smoothstep(0.8, 4.8, depth);
	float low = 1.0 - smoothstep(-0.015, 0.137, dir.y);
	float warmth = twilight * (1.0 - 0.84 * mist);
	// Surveyed drainage on the sloping surface between radial stations.
	// Sample the large buttresses and the shorter runnels in perpendicular
	// directions, in ground metres. Terrain data is static in world space.
	vec2 uv = (world.xz + vec2(0.47, -0.93) * world.y) / 1980.0;
	vec2 bank = texture(folds, uv).rg * 2.0 - 1.0;
	vec2 crease = texture(folds, vec2(uv.y, -uv.x) * 3.51).rg * 2.0 - 1.0;
	vec2 tilt = bank * 0.63 + vec2(-crease.y, crease.x) * 0.31;
	float weight = (snow ? 0.86 : 0.69) * (1.0 - 0.33 * distance_fade);
	n = normalize(vec3(n.x * 1.33 + tilt.x * weight, n.y, n.z * 1.33 + tilt.y * weight));
	float aspect = dot(n, to_sun);
	// The high-contrast leaf cutout belongs to the near canopy. Here,
	// use continuous height and drainage across each catchment instead.
	float corrie = clamp(0.48 + 0.48 * n.z - 0.27 * n.x + 0.41 * height, 0.0, 1.0);
	float sky = clamp(0.21 + 0.82 * n.y, 0.0, 1.0);
	float sun = smoothstep(0.045, 0.84, aspect) * (0.63 + 0.48 * corrie);
	vec3 mountain;
	if (snow) {
		// Exposed rock on steep faces. On gentler slopes separate the
		// snow line from the glacial shelf with actual strata and scree.
		vec2 cliff = vec2(world.x + 0.53 * world.z, -world.y + 0.21 * world.z - 0.09 * world.x);
		float strata = texture(crags, cliff * 0.0031).r;
		float rock = texture(crags, world.xz * 0.0061 + world.y * vec2(0.0042, -0.0037)).g;
		float grain = 0.46 * strata + 0.54 * rock - 0.5;
		float shelf = 0.68 * n.y + 0.70 * height + 0.46 * grain - 0.086 * corrie + 0.04 * n.z;
		// The bottom skirt is just the transition into the real near
		// terrain. Its steepness must not draw a vertical cliff of rock.
		float apron = 1.0 - smoothstep(0.0, 0.17, UV.y);
		float cover = mix(smoothstep(0.46, 0.662, shelf), 0.84, apron);
		vec3 ice = mix(vec3(0.486, 0.58, 0.70), vec3(0.856, 0.886, 0.951), clamp(n.y * 0.73 + 0.26 * corrie + 0.58 * grain, 0.0, 1.0));
		vec3 stone = vec3(0.271, 0.293, 0.335) * (0.88 + 1.15 * grain);
		mountain = mix(stone, ice, cover);
		sun = clamp(sun + grain * 0.24, 0.0, 1.0);
	} else {
		// A wooded skyline has no exposed snow, rock, or height-based
		// white tips. Lighter stands break up the north-facing conifers.
		vec2 slope_uv = vec2(world.z * 0.61 + world.x, -world.y * 1.25 - 0.19 * world.x + world.z * 0.23);
		float undergrowth = texture(crags, slope_uv * 0.00343).g;
		float crown = texture(crags, (world.xz - world.y * vec2(0.67, -1.36)) * 0.0027).g;
		float cover = 0.57 * corrie + 0.43 * crown - 0.25 * bank.y;
		vec3 pine = vec3(0.051, 0.079, 0.073);
		vec3 broadleaf = vec3(0.18, 0.216, 0.084);
		mountain = mix(pine, broadleaf, smoothstep(0.13, 0.855, cover));
		mountain *= 0.61 + 0.51 * undergrowth + 0.20 * sky;
	}
	vec3 ambient = mix(vec3(0.63, 0.707, 0.822), vec3(0.44, 0.465, 0.639), warmth);
	vec3 key = mix(vec3(0.683, 0.664, 0.595), vec3(1.10, 0.685, 0.382), warmth);
	mountain *= ambient * (0.74 + 0.26 * sky) + key * mix(sun, 0.25, mist);
	float basin = low * (1.0 - smoothstep(0.018, 0.13, height));
	// The engine applies the same near air as the terrain and the road.
	// Only the extra optical depth inside the ranges belongs here.
	float fog = 0.06 + distance_fade * 0.37 + 0.083 * UV.x + 0.071 * low + 0.061 * basin;
	if (coast) fog = mix(fog, 0.76, 0.39);
	vec3 air = mix(haze * vec3(0.785, 0.82, 0.91), haze, 0.32 + 0.68 * low);
	if (!snow && !night) {
		// Neutral air over the valley floor. Cool scatter separates
		// wooded depth planes without turning the far one turquoise.
		air = mix(air, vec3(dot(air, vec3(0.25, 0.6, 0.15))), 0.25 * (1.0 - warmth));
	}
	if (night) {
		mountain *= vec3(0.095, 0.15, 0.27);
	} else {
		float forward = max(dot(dir, to_sun), 0.0);
		float glow = pow(forward, 14.0);
		air += mix(vec3(0.026), vec3(0.358, 0.166, 0.091), warmth) * glow;
		fog = mix(fog, 0.932, glow * low * warmth * 0.83);
	}
	ALBEDO = mix(mountain, air, mix(fog, 0.94, mist));
}
